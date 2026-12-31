-- GPU SpriteBatch Horde & Miniboss Renderer + Mipmaps + Live Procedural Layers + Decorators
-- Maximizes FPS by batching normal & hit-flash sprites into 2 mob atlases + 2 miniboss atlases with a single GLSL hitflash pass.

local json = require("src.core.json")
local vg = require("src.render.vg")
local bossRegistry = require("src.entities.bosses.bossRegistry")
local graphicsQuality = require("src.core.graphicsQuality")
local worldPipeline = require("src.render.worldPipeline")
local kragdorUlt = require("src.render.kragdorUlt")
local deathAnimation = require("src.render.deathAnimation")
local enemyDecorators = require("src.render.enemyDecorators")
local enemyDeaths = require("src.render.enemyDeaths")
local vampireGargoyleRenderer = require("src.render.bosses.vampireGargoyleRenderer")
local magmaSlagRenderer = require("src.render.bosses.magmaSlagRenderer")
local arenaObstacles = require("src.world.arenaObstacles")
local structureRenderer = require("src.render.environment.structureRenderer")
local apophisRenderer = require("src.render.bosses.apophisRenderer")
local apophisPropsRenderer = require("src.render.bosses.apophisPropsRenderer")
local abyssalMonolithPropsRenderer = require("src.render.bosses.abyssalMonolithPropsRenderer")
local abyssalMonolithWorldFx = require("src.render.bosses.abyssalMonolithWorldFx")
local mathCore = require("src.core.math")

local FLYING_SORT_TYPES = {
  BAT = true,
  VAMPIRE_GARGOYLE = true,
  BLOOD_GARGOYLE = true,
  MIRROR_BANSHEE = true,
  MOBILE_HIVE = true,
}

local interleaveScratch = {}
local inlineLiveScratch = {}
local qMinX, qMaxX, qMinY, qMaxY = {}, {}, {}, {}
local drawCtx = { world = nil, player = nil, fc = 0, mobAlpha = 1, teleState = nil }
local teleStateScratch = { count = 0, max = 6 }
local function sortDrawItems(a, b)
  if a.sortY ~= b.sortY then return a.sortY < b.sortY end
  return a.tie < b.tie
end

local function findActiveBoss5(world, visibleList)
  local cb = world and world.currentBoss
  if cb and cb.bossId == 5 and not cb.dead and cb.actionState ~= "SPAWN_INTRO" then
    return cb
  end
  if visibleList then
    for i = 1, #visibleList do
      local e = visibleList[i]
      if e and e.isBoss and e.bossId == 5 and not e.dead and e.actionState ~= "SPAWN_INTRO" then
        return e
      end
    end
  end
  return nil
end

local function findActiveBoss2(world, visibleList)
  local cb = world and world.currentBoss
  if cb and cb.bossId == 2 and not cb.dead and cb.actionState ~= "SPAWN_INTRO" and cb.actionState ~= "DEATH_COLLAPSE" then
    return cb
  end
  if visibleList then
    for i = 1, #visibleList do
      local e = visibleList[i]
      if e and e.isBoss and e.bossId == 2 and not e.dead and e.actionState ~= "SPAWN_INTRO" and e.actionState ~= "DEATH_COLLAPSE" then
        return e
      end
    end
  end
  return nil
end

local M = {}

local cos = math.cos
local sin = math.sin
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor
local sqrt = math.sqrt
local atan2 = math.atan2
local PI = math.pi
local TAU = PI * 2

local MAX_TELEGRAPH_RENDERS_PER_FRAME = 6
local getRelativeAimAngle = mathCore.getRelativeAimAngle

local function getEmergeAlpha(e)
  if (e.emergeTimer or 0) <= 0 then return 1.0 end
  local prog = max(0, min(1, 1 - (e.emergeTimer / max(1, e.emergeDuration or 42))))
  local aT = max(0, min(1, (prog - 0.10) / 0.72))
  return aT * aT * (3 - 2 * aT)
end

local initialized = false
local mobImg1, mobImg2, mbImg1, mbImg2
local mobMeta, mbMeta
local mobQuads = {}
local mobQuadIndex = {}
local mbQuads = {}
local mbQuadIndex = {}
local visibleScratch = {}
local mobBatch1, mobBatch1Flash
local mobBatch2, mobBatch2Flash
local mbBatch1, mbBatch1Flash
local mbBatch2, mbBatch2Flash
local mobShadowB1, mobShadowB2, mbShadowB1, mbShadowB2
local shadowCanvas, shadowBatch
local hitFlashShader = nil

local hexCache = {}
local function hexToRgb(hex)
  if type(hex) ~= "string" then return 1, 1, 1 end
  local cached = hexCache[hex]
  if cached then return cached[1], cached[2], cached[3] end
  local h = hex:gsub("#", "")
  local r, g, b = 1, 1, 1
  if #h == 6 then
    r = tonumber(h:sub(1, 2), 16) / 255
    g = tonumber(h:sub(3, 4), 16) / 255
    b = tonumber(h:sub(5, 6), 16) / 255
  end
  hexCache[hex] = { r, g, b }
  return r, g, b
end

local INK_R, INK_G, INK_B = 12 / 255, 16 / 255, 26 / 255           -- #0c101a
local BONE_R, BONE_G, BONE_B = 237 / 255, 241 / 255, 250 / 255     -- #edf1fa
local FSH_R, FSH_G, FSH_B = 200 / 255, 229 / 255, 1.0              -- #c8e5ff

local function getLivePalette(e, bodyHex, shadeHex, accentHex)
  if (e.hitFlash or 0) > 0 then
    return 1, 1, 1, FSH_R, FSH_G, FSH_B, 1, 1, 1, 1, 1, 1
  end
  local br, bg, bb = hexToRgb(bodyHex)
  local sr, sg, sb = hexToRgb(shadeHex)
  local ar, ag, ab = hexToRgb(accentHex)
  return br, bg, bb, sr, sg, sb, ar, ag, ab, BONE_R, BONE_G, BONE_B
end

local function drawDashedLine(x1, y1, x2, y2, dashLen, gapLen)
  local dx, dy = x2 - x1, y2 - y1
  local dist = sqrt(dx * dx + dy * dy)
  if dist <= 0.001 then return end
  local ux, uy = dx / dist, dy / dist
  local step = dashLen + gapLen
  local d = 0
  local lg = love.graphics
  while d < dist do
    local dEnd = min(dist, d + dashLen)
    lg.line(x1 + ux * d, y1 + uy * d, x1 + ux * dEnd, y1 + uy * dEnd)
    d = d + step
  end
end

function M.init()
  if initialized then return end
  local lg = love.graphics

  mobMeta = json.decode(assert(love.filesystem.read("assets/data/mobs_atlas.json")))
  mbMeta = json.decode(assert(love.filesystem.read("assets/data/minibosses_atlas.json")))

  mobImg1 = lg.newImage("assets/images/mobs_atlas_1.png", { mipmaps = true })
  mobImg2 = lg.newImage("assets/images/mobs_atlas_2.png", { mipmaps = true })
  mbImg1 = lg.newImage("assets/images/minibosses_atlas.png", { mipmaps = true })
  mbImg2 = lg.newImage("assets/images/minibosses_atlas_2.png", { mipmaps = true })

  mobImg1:setFilter("linear", "linear")
  mobImg2:setFilter("linear", "linear")
  mbImg1:setFilter("linear", "linear")
  mbImg2:setFilter("linear", "linear")
  mobImg1:setMipmapFilter("linear")
  mobImg2:setMipmapFilter("linear")
  mbImg1:setMipmapFilter("linear")
  mbImg2:setMipmapFilter("linear")

  for k, f in pairs(mobMeta.frames) do
    local img = (f.page == 1) and mobImg1 or mobImg2
    local entry = {
      quad = lg.newQuad(f.x, f.y, f.w, f.h, img:getDimensions()),
      page = f.page,
      ox = f.ox,
      oy = f.oy,
      baseRadius = f.baseRadius,
      scaleFactor = f.scaleFactor,
    }
    mobQuads[k] = entry
    local t, mid, rest = k:match("^([^:]+):([^:]+):(.+)$")
    if t then
      mobQuadIndex[t] = mobQuadIndex[t] or {}
      if t == "ZOMBIE" then
        local pose, st = rest:match("^([^:]+):(%d+)$")
        if pose and st then
          local vMap = mobQuadIndex[t][mid]
          if not vMap then
            vMap = {}
            mobQuadIndex[t][mid] = vMap
            local vNum = tonumber(mid:match("^v(%d+)$"))
            if vNum then mobQuadIndex[t][vNum] = vMap end
          end
          vMap[pose] = vMap[pose] or {}
          vMap[pose][tonumber(st)] = entry
        end
      else
        local st = tonumber(rest)
        if st ~= nil then
          mobQuadIndex[t][mid] = mobQuadIndex[t][mid] or {}
          mobQuadIndex[t][mid][st] = entry
        end
      end
    end
  end

  for k, f in pairs(mbMeta.frames) do
    local page = f.page or 1
    local img = (page == 1) and mbImg1 or mbImg2
    local entry = {
      quad = lg.newQuad(f.x, f.y, f.w, f.h, img:getDimensions()),
      page = page,
      ox = f.ox,
      oy = f.oy,
      baseRadius = f.baseRadius,
      scaleFactor = f.scaleFactor,
    }
    mbQuads[k] = entry
    local t, pose, st = k:match("^([^:]+):([^:]+):(%d+)$")
    if t and pose and st then
      mbQuadIndex[t] = mbQuadIndex[t] or {}
      mbQuadIndex[t][pose] = mbQuadIndex[t][pose] or {}
      mbQuadIndex[t][pose][tonumber(st)] = entry
    end
  end

  mobBatch1 = lg.newSpriteBatch(mobImg1, 2048, "stream")
  mobBatch1Flash = lg.newSpriteBatch(mobImg1, 512, "stream")
  mobBatch2 = lg.newSpriteBatch(mobImg2, 2048, "stream")
  mobBatch2Flash = lg.newSpriteBatch(mobImg2, 512, "stream")
  mbBatch1 = lg.newSpriteBatch(mbImg1, 256, "stream")
  mbBatch1Flash = lg.newSpriteBatch(mbImg1, 128, "stream")
  mbBatch2 = lg.newSpriteBatch(mbImg2, 256, "stream")
  mbBatch2Flash = lg.newSpriteBatch(mbImg2, 128, "stream")

  -- Pre-baked crisp white contact shadow ellipse + GPU SpriteBatch (1 draw call for 500 mobs)
  shadowCanvas = lg.newCanvas(64, 32, { msaa = 0 })
  shadowCanvas:setFilter("linear", "linear")
  local prevC = lg.getCanvas()
  local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
  local prevBlend, prevAlphaMode = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setCanvas({ shadowCanvas, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  lg.ellipse("fill", 32, 16, 30, 14, 24)
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
  lg.setBlendMode(prevBlend, prevAlphaMode)
  lg.setColor(pr, pg, pb, pa)
  shadowBatch = lg.newSpriteBatch(shadowCanvas, 1024, "stream")

  local shaderSrc = assert(love.filesystem.read("src/render/shaders/hitflash.glsl"))
  hitFlashShader = lg.newShader(shaderSrc)
  hitFlashShader:send("u_flashColor", { 1.0, 1.0, 1.0 })

  enemyDecorators.init()
  initialized = true
end

local function resolveMobFrame(e, frameCount, useBodySplit)
  local t = e.baseType or "ZOMBIE"
  local info = mobMeta.types[t]
  if not info then
    t = "ZOMBIE"
    info = mobMeta.types.ZOMBIE
  end

  local pose = "CHASE"
  local step = 0
  if t == "CURSED_CHEST" and not e.isAwakeMimic then
    pose = "SLEEP"
  elseif t == "EXPLODER" and e.fuseState == "FUSE" then
    pose = "FUSE"
  elseif t == "STALKER" and (e.dashState == "dashing" or e.dashState == "dash") then
    pose = "DASH"
  elseif t == "MAIDEN_THORNS" and (e.spikeBurstTimer or 0) > 0 then
    pose = "BURST"
  elseif t == "MAIDEN_THORNS" and (e.spikeHits or 0) >= 3 then
    pose = "WARNING"
  elseif t == "CHAIN_FLAYER" and ((e.activeChainHook and (e.activeChainHook.life or 0) > 0) or e.showcaseRole == "THROW") then
    pose = "THROW"
  elseif t == "CHAIN_FLAYER" and e.hookWindup then
    pose = "WINDUP"
  elseif t == "DULLAHAN_VANGUARD" and e.lanceState == "charging" then
    pose = "STRIKE"
  elseif t == "DULLAHAN_VANGUARD" and e.lanceState == "aim" then
    pose = "WINDUP"
  elseif useBodySplit and (t == "SHOOTER" or t == "NECRO" or t == "FORGE_PYREGUARD" or t == "SNIPER_CULTIST") then
    pose = "BODY"
    local steps = info.chaseSteps or 6
    local speedShift = ((e.freezeTimer or 0) > 0) and 0 or 0.16
    local phase = (e.crawlPhaseOffset or (e.seed or 0) * 0.17) + (frameCount or 0) * speedShift
    step = floor((phase % TAU) / TAU * steps) % steps
  elseif t == "TOLL_BELLRINGER" and ((e.rangedCastTimer or 0) > 0 or (e.bellTimer or 0) > 88) then
    pose = "WINDUP"
  elseif t == "RUNE_SCRIBE" and (e.rangedCastTimer or 0) > 0 then
    pose = "WINDUP"
  elseif t == "MIRROR_BANSHEE" and (e.rangedCastTimer or 0) > 0 then
    pose = "WINDUP"
  elseif t == "BASALT_GARGOYLE" and e.isStoneForm then
    pose = "STONE"
  elseif e.combatState == "STRIKE" then
    pose = "STRIKE"
  elseif e.combatState == "WINDUP" then
    pose = "WINDUP"
  else
    pose = "CHASE"
    local steps = info.chaseSteps or 6
    local speedShift = ((e.freezeTimer or 0) > 0) and 0 or 0.16
    local phase = (e.crawlPhaseOffset or (e.seed or 0) * 0.17) + (frameCount or 0) * speedShift
    step = floor((phase % TAU) / TAU * steps) % steps
  end

  if t == "ZOMBIE" then
    local vIdx = mobQuadIndex.ZOMBIE
    local vTag = ((e.variant or 0) % 4)
    local varMap = vIdx and (vIdx[vTag] or vIdx[0] or vIdx.v0)
    if varMap then
      local pMap = varMap[pose] or (pose == "STRIKE" and varMap.WINDUP) or varMap.CHASE
      return (pMap and (pMap[step] or pMap[0])) or mobQuads["ZOMBIE:v0:CHASE:0"]
    end
  end
  local tIdx = mobQuadIndex[t]
  if tIdx then
    local pMap = tIdx[pose] or (pose == "STRIKE" and tIdx.WINDUP) or (pose == "BODY" and tIdx.CHASE) or tIdx.CHASE
    local q = pMap and (pMap[step] or pMap[0])
    if q then return q end
  end
  return mobQuads["ZOMBIE:v0:CHASE:0"]
end

local function resolveMinibossFrame(e, frameCount, useSplit)
  local t = e.baseType or "ZOMBIE_ALPHA"
  local tIdx = mbQuadIndex[t]
  local pose = "CHASE"
  local step = 0

  if useSplit and t == "ARTILLERY_MECH" then
    if e.isSiegeMode or e.actionState == "WINDUP" or e.actionState == "STRIKE" then
      pose = "BODY_SIEGE"
      step = 0
    else
      pose = "BODY"
      step = (e.actionState == "RECOVERY") and 0 or floor(((frameCount or 0) * 0.09) % 2)
    end
  elseif useSplit and t == "FIRE_INCINERATOR" then
    pose = "BODY"
    step = (e.actionState == "RECOVERY" or e.actionState == "WINDUP" or e.actionState == "STRIKE" or e.isFlamethrowing) and 0 or floor(((frameCount or 0) * 0.09) % 2)
  elseif t == "BLOOD_GARGOYLE" and e.isStoneForm then
    pose = "STONE"
  elseif t == "BLOOD_GARGOYLE" and (e.isAirborne or (e.elevZ or 0) > 0) then
    pose = "AIRBORNE"
  elseif t == "RUST_COLOSSUS" and e.actionState == "WINDUP" and (e.currentSkill == "BOULDER_TOSS" or e.currentSkill == "APOCALYPSE_SLAM") then
    pose = "BOULDER"
  elseif t == "CHAOS_HERALD" and e.currentSkill == "CHAOS_SPIRAL" and (e.actionState == "WINDUP" or e.actionState == "STRIKE") then
    pose = (e.enraged and tIdx and tIdx.SPIRAL_ENRAGED) and "SPIRAL_ENRAGED" or "SPIRAL"
  elseif e.actionState == "RECOVERY" then
    pose = "RECOVERY"
  elseif e.actionState == "STRIKE" then
    pose = (e.enraged and tIdx and tIdx.ENRAGED_STRIKE) and "ENRAGED_STRIKE" or "STRIKE"
  elseif e.actionState == "WINDUP" then
    pose = "WINDUP"
  elseif t == "FIRE_INCINERATOR" and e.isFlamethrowing and not e.enraged then
    pose = "FLAME"
  elseif t == "ARTILLERY_MECH" and e.isSiegeMode then
    pose = "SIEGE"
  else
    if e.enraged and tIdx and tIdx.ENRAGED then
      pose = "ENRAGED"
    else
      pose = "CHASE"
      step = floor(((frameCount or 0) * 0.09) % 2)
    end
  end

  if tIdx then
    local pMap = tIdx[pose] or tIdx.CHASE
    local q = pMap and (pMap[step] or pMap[0])
    if q then return q end
  end
  return mbQuads["ZOMBIE_ALPHA:CHASE:0"]
end

-- Terrain-adapted subterranean FX for STALKER (Verme Sepulcral):
-- CEMETERY earth palette vs DESERT golden sand palette.
local function drawStalkerSubterraneanFX(e, world, fc, mobAlpha)
  local lg = love.graphics
  local scMul = e.scale or 1.0
  local R = (e.radius or 13) * scMul
  local isDesert = (world and (world.arenaTheme == "DESERT" or world.arenaTheme == "SANDWORM"))

  -- Palette: { fillR, fillG, fillB }, { rimR, rimG, rimB }, { crackR, crackG, crackB }, { dustR, dustG, dustB }
  local fR, fG, fB, rR, rG, rB, cR, cG, cB, dR, dG, dB
  if isDesert then
    fR, fG, fB = 153 / 255, 113 / 255, 53 / 255   -- #997135
    rR, rG, rB = 198 / 255, 156 / 255, 88 / 255   -- #c69c58
    cR, cG, cB = 92 / 255, 64 / 255, 27 / 255     -- #5c401b
    dR, dG, dB = 237 / 255, 211 / 255, 149 / 255  -- #edd395
  else
    fR, fG, fB = 54 / 255, 34 / 255, 20 / 255     -- #362214
    rR, rG, rB = 89 / 255, 59 / 255, 36 / 255     -- #593b24
    cR, cG, cB = 28 / 255, 17 / 255, 9 / 255      -- #1c1109
    dR, dG, dB = 133 / 255, 97 / 255, 66 / 255    -- #856142
  end

  -- 1. Always render curved displaced dirt/sand burrow trail
  local trail = e.burrowTrail
  if trail and #trail > 0 then
    for i = 1, #trail do
      local n = trail[i]
      local a = max(0, min(1, (n.life or 0) / max(1, n.maxLife or 54)))
      local nr = (n.r or (e.radius or 13)) * scMul
      -- Displaced outer mound clump
      lg.setColor(rR, rG, rB, a * 0.62 * mobAlpha)
      lg.ellipse("fill", n.x, n.y + 1.5, nr * 1.12, nr * 0.62, 10)
      -- Inner dug trough
      lg.setColor(fR, fG, fB, a * 0.72 * mobAlpha)
      lg.ellipse("fill", n.x, n.y, nr * 0.68, nr * 0.38, 10)
      -- Center fracture spine connecting consecutive nodes (guard against long jumps)
      if i > 1 then
        local prev = trail[i - 1]
        local dxN, dyN = n.x - prev.x, n.y - prev.y
        if dxN * dxN + dyN * dyN <= 48 * 48 then
          lg.setColor(cR, cG, cB, a * 0.78 * mobAlpha)
          lg.setLineWidth(2.0)
          lg.line(prev.x, prev.y, n.x, n.y)
        end
      end
      -- Tiny pebble / sand clod highlight
      if i % 2 == 0 then
        local side = (i % 4 == 0) and 1 or -1
        local px = n.x + sin(n.ang or 0) * nr * 0.8 * side
        local py = n.y - cos(n.ang or 0) * nr * 0.45 * side
        lg.setColor(dR, dG, dB, a * 0.75 * mobAlpha)
        lg.circle("fill", px, py, 1.8, 6)
      end
    end
    lg.setLineWidth(1)
  end

  local st = e.stalkerState
  if not st then
    st = (e.dashState == "aim") and "EMERGE_WINDUP" or "EXPOSED"
  end

  if st == "BURROW_SPAWN" then
    return

  elseif st == "TUNNEL_TELEGRAPH" then
    -- Localized organic subterranean tremor mound rising smoothly into TUNNEL_CHASE (no long dark line)
    local maxT = max(1, e.stalkerTelegraphMax or 27)
    local p = max(0, min(1, 1 - (e.stalkerTimer or 0) / maxT))
    local ease = 1 - (1 - p) * (1 - p)
    local shakeX = sin(fc * 1.8 + (e.seed or 0)) * (2.2 * ease)
    local shakeY = cos(fc * 2.2 + (e.seed or 0)) * (1.5 * ease)
    local mx, my = e.x + shakeX, e.y + shakeY
    -- Subtle expanding ground tremor ring
    lg.setColor(dR, dG, dB, (0.15 + (1 - ease) * 0.35) * ease * mobAlpha)
    lg.setLineWidth(1.3)
    lg.ellipse("line", e.x, e.y + 1, R * (0.85 + ease * 1.15), R * (0.48 + ease * 0.65), 18)
    -- Rising outer & inner earth/sand mound (morphs into TUNNEL_CHASE mound at p = 1)
    local sc = 0.38 + 0.62 * ease
    local moundAlpha = (0.35 + 0.60 * ease) * mobAlpha
    lg.setColor(rR, rG, rB, moundAlpha)
    lg.ellipse("fill", mx, my, R * 1.48 * sc, R * 0.92 * sc, 14)
    lg.setColor(fR, fG, fB, moundAlpha)
    lg.ellipse("fill", mx, my - 1.5 * sc, R * 1.05 * sc, R * 0.64 * sc, 12)
    -- 4 tiny rising dust/sand specks
    for k = 0, 3 do
      local age = ((p * 1.4 + k * 0.25) % 1)
      local ka = k * 1.57 + fc * 0.05
      local px = mx + cos(ka) * (R * (0.35 + age * 0.72) * sc)
      local py = my + sin(ka) * (R * 0.28 * sc) - age * R * 0.95 * ease
      lg.setColor(dR, dG, dB, (1 - age * 0.7) * ease * 0.85 * mobAlpha)
      lg.circle("fill", px, py, 1.4 + (1 - age) * 0.8, 6)
    end
    lg.setLineWidth(1)

  elseif st == "TUNNEL_CHASE" then
    local shakeX = sin(fc * 1.7 + (e.seed or 0)) * 2.6
    local shakeY = cos(fc * 2.1 + (e.seed or 0)) * 1.8
    local mx, my = e.x + shakeX, e.y + shakeY
    -- Subtle pulsing ground tremor ring
    local ripP = (fc * 0.08 + (e.seed or 0) * 0.1) % 1
    lg.setColor(dR, dG, dB, (1 - ripP) * 0.42 * mobAlpha)
    lg.setLineWidth(1.4)
    lg.ellipse("line", e.x, e.y + 1, R * (1.2 + ripP * 1.35), R * (0.68 + ripP * 0.75), 18)

    -- Raised shaking soil/sand mound
    lg.setColor(rR, rG, rB, 0.95 * mobAlpha)
    lg.ellipse("fill", mx, my, R * 1.48, R * 0.92, 14)
    lg.setColor(fR, fG, fB, 0.95 * mobAlpha)
    lg.ellipse("fill", mx, my - 1.5, R * 1.05, R * 0.64, 12)
    -- Dark jagged fissure cracks across the mound
    lg.setColor(cR, cG, cB, 0.95 * mobAlpha)
    lg.setLineWidth(1.8)
    for i = 0, 4 do
      local a = (e.moveAngle or 0) + (i - 2) * 0.58 + sin(fc * 0.5 + i) * 0.08
      lg.line(mx, my, mx + cos(a) * R * 1.38, my + sin(a) * R * 0.85)
    end
    -- Flying gravel/sand specks above mound
    for k = 0, 4 do
      local age = ((fc * 0.11 + k * 0.2) % 1)
      local ka = k * 1.25 + fc * 0.04
      local px = mx + cos(ka) * (R * (0.45 + age * 0.95))
      local py = my + sin(ka) * (R * 0.35) - age * R * 1.25
      lg.setColor(dR, dG, dB, (1 - age * 0.75) * mobAlpha)
      lg.circle("fill", px, py, 1.6 + (1 - age) * 1.1, 6)
    end
    lg.setLineWidth(1)

  elseif st == "EMERGE_WINDUP" then
    local wMax = max(1, e.stalkerWindupMax or e.dashWindupMax or 36)
    local p = (e.dashProgressOverride ~= nil)
      and min(1, max(0, e.dashProgressOverride))
      or min(1, max(0, 1 - (e.stalkerTimer or e.dashTimer or 0) / wMax))
    local ang = e.dashAngle or e.moveAngle or 0
    local ca, sa = cos(ang), sin(ang)

    -- Short directional ground-tremor aim line (~104px, earthy/amber subtle indicator — NOT red cone!)
    local lineLen = 104 * scMul
    local dashCount = 7
    for s = 0, dashCount - 1 do
      local t0 = s / dashCount
      local t1 = (s + 0.62) / dashCount
      local fade = (1 - t0 * 0.45) * (0.45 + p * 0.5) * mobAlpha
      lg.setColor(dR, dG, dB, fade)
      lg.setLineWidth(3.0 * (1 - t0 * 0.35))
      lg.line(e.x + ca * (R * 0.8 + lineLen * t0), e.y + sa * (R * 0.8 + lineLen * t0),
              e.x + ca * (R * 0.8 + lineLen * t1), e.y + sa * (R * 0.8 + lineLen * t1))
    end
    -- Small earth chevron tip showing lunge endpoint
    local tipX = e.x + ca * (R * 0.8 + lineLen)
    local tipY = e.y + sa * (R * 0.8 + lineLen)
    lg.setColor(dR, dG, dB, (0.55 + p * 0.45) * mobAlpha)
    lg.setLineWidth(2.0)
    lg.line(tipX - cos(ang - 0.55) * 9, tipY - sin(ang - 0.55) * 9, tipX, tipY,
            tipX - cos(ang + 0.55) * 9, tipY - sin(ang + 0.55) * 9)

    -- Expanding crater hole & soil ring
    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(R, R)
    lg.setColor(rR, rG, rB, mobAlpha)
    lg.ellipse("fill", 0, 0, 2.0 + p * 0.35, 1.15 + p * 0.2, 22)
    lg.setColor(dR, dG, dB, 0.90 * mobAlpha)
    lg.setLineWidth(0.09)
    lg.ellipse("line", 0, 0, 2.0 + p * 0.35, 1.15 + p * 0.2, 22)
    lg.setColor(cR, cG, cB, mobAlpha)
    lg.ellipse("fill", 0, 0, 1.15 + p * 0.65, 0.62 + p * 0.36, 18)
    for i = 0, 9 do
      local a = i * TAU / 10
      local age = (p * 1.8 + i / 10) % 1
      local px = cos(a) * (0.95 + age * 1.35)
      local py = sin(a) * 0.55 - age * 1.75
      local pa = 0.85 * (1 - age * 0.65) * mobAlpha
      lg.setColor(dR, dG, dB, pa)
      lg.ellipse("fill", px, py, 0.28 + age * 0.32, 0.22 + age * 0.26, 10)
    end
    lg.pop()
    lg.setLineWidth(1)

  elseif st == "LUNGE" then
    local ang = e.dashAngle or e.moveAngle or 0
    -- Subtle golden-white invincible dash aura + dusty wake
    lg.setColor(dR, dG, dB, 0.42 * mobAlpha)
    lg.ellipse("fill", e.x - cos(ang) * R * 1.0, e.y - sin(ang) * R * 1.0, R * 0.95, R * 0.55, 12)
    lg.setColor(1, 240 / 255, 190 / 255, 0.55 * mobAlpha)
    lg.setLineWidth(1.8)
    lg.circle("line", e.x, e.y, R * 1.28, 18)
    lg.setLineWidth(1)

  elseif st == "BURROW_DOWN" then
    local bMax = max(1, e.stalkerBurrowDownMax or 24)
    local p = max(0, min(1, 1 - (e.stalkerTimer or 0) / bMax))
    lg.setColor(rR, rG, rB, mobAlpha * (1 - p * 0.2))
    lg.ellipse("fill", e.x, e.y + 2, R * (1.75 - p * 0.35), R * (0.98 - p * 0.2), 18)
    lg.setColor(cR, cG, cB, mobAlpha * (1 - p * 0.2))
    lg.ellipse("fill", e.x, e.y + 2, R * (1.18 - p * 0.35), R * (0.66 - p * 0.2), 16)
  end
end

-- Live procedural overlays for common mobs
local function drawCommonLiveLayer(e, player, frameCount, mobAlpha)
  local lg = love.graphics
  local t = e.baseType
  local R = e.radius or 14
  local facing = e.facing or 1
  local br, bg, bb, sr, sg, sb, ar, ag, ab, bnr, bng, bnb = nil

  if t == "SNIPER_CULTIST" then
    -- Unified 1:1 with love-app/tools/skins/enemies/sniperCultist.mjs (pivoted at (0, -0.10)!)
    local flash = (e.hitFlash or 0) > 0
    local charge = e.sniperCharge or 0
    if charge <= 0 and e.combatState == "WINDUP" then charge = 0.90 end
    charge = max(0, min(1, charge))
    local highCharge = charge > 0.75
    local braced = charge > 0.35
    local bob = braced and 0 or (-math.abs(cos(frameCount * 0.16)) * 0.04)
    local aim = e.sniperAimAngle or e.aimAngle or ((facing < 0) and PI or 0)
    local pull = 0.42 - charge * 0.44
    local tip = 1.30 - charge * 0.14

    local shLR, shLG, shLB = flash and 1 or 0.243, flash and 1 or 0.165, flash and 1 or 0.329
    local shMR, shMG, shMB = flash and 0.94 or 0.133, flash and 0.96 or 0.078, flash and 1 or 0.200
    local ldMR, ldMG, ldMB = flash and 0.92 or 0.169, flash and 0.95 or 0.118, flash and 1 or 0.161
    local bbLR, bbLG, bbLB = flash and 1 or 0.925, flash and 1 or 0.902, flash and 1 or 0.835
    local bbMR, bbMG, bbMB = flash and 0.96 or 0.769, flash and 0.98 or 0.729, flash and 1 or 0.639
    local bsLR, bsLG, bsLB = flash and 1 or 0.420, flash and 1 or 0.451, flash and 1 or 0.522
    local bsMR, bsMG, bsMB = flash and 0.92 or 0.204, flash and 0.95 or 0.227, flash and 1 or 0.278
    local etLR, etLG, etLB = flash and 1 or 1.0, flash and 1 or 0.949, flash and 1 or 1.0
    local etMR, etMG, etMB = flash and 1 or 0.878, flash and 1 or 0.400, flash and 1 or 1.0
    local etDR, etDG, etDB = flash and 0.95 or 0.561, flash and 0.97 or 0.141, flash and 1 or 0.800

    lg.push()
    lg.translate(e.x, e.y + (-0.10 + bob) * R)
    lg.rotate(aim)
    lg.scale(R, R)

    -- 1. Bow arm extending straight forward to riser grip (0.76, 0)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.19)
    lg.line(0.06, -0.02, 0.70, 0)
    lg.setColor(shMR, shMG, shMB, mobAlpha)
    lg.setLineWidth(0.11)
    lg.line(0.06, -0.02, 0.70, 0)
    if not flash then
      lg.setColor(shLR, shLG, shLB, mobAlpha)
      lg.setLineWidth(0.032)
      lg.line(0.10, -0.04, 0.64, -0.025)
      lg.setColor(bsMR, bsMG, bsMB, mobAlpha)
      lg.rectangle("fill", 0.48, -0.068, 0.16, 0.136)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.026)
      lg.rectangle("line", 0.48, -0.068, 0.16, 0.136)
    end
    lg.setColor(ldMR, ldMG, ldMB, mobAlpha)
    lg.polygon("fill", 0.66, -0.075, 0.82, -0.075, 0.83, 0.075, 0.66, 0.075)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.032)
    lg.polygon("line", 0.66, -0.075, 0.82, -0.075, 0.83, 0.075, 0.66, 0.075)

    -- 2. Dynamic tensioned ether bowstring
    if flash then
      lg.setColor(1, 1, 1, mobAlpha)
    elseif highCharge then
      lg.setColor(etLR, etLG, etLB, mobAlpha)
    else
      lg.setColor(etMR, etMG, etMB, mobAlpha)
    end
    lg.setLineWidth(highCharge and 0.056 or 0.042)
    lg.line(0.48, -0.92, pull, 0, 0.48, 0.92)

    -- 3. Carved pale-bone & obsidian-steel recurve longbow limbs
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.19)
    lg.line(0.48, -0.92, 0.66, -0.74, 0.72, -0.52, 0.76, -0.22, 0.76, 0, 0.76, 0.22, 0.72, 0.52, 0.66, 0.74, 0.48, 0.92)
    lg.setColor(bbMR, bbMG, bbMB, mobAlpha)
    lg.setLineWidth(0.105)
    lg.line(0.48, -0.92, 0.66, -0.74, 0.72, -0.52, 0.76, -0.22, 0.76, 0, 0.76, 0.22, 0.72, 0.52, 0.66, 0.74, 0.48, 0.92)
    if not flash then
      lg.setColor(bbLR, bbLG, bbLB, mobAlpha)
      lg.setLineWidth(0.040)
      lg.line(0.48, -0.92, 0.66, -0.74, 0.72, -0.52, 0.76, -0.22, 0.76, 0, 0.76, 0.22, 0.72, 0.52, 0.66, 0.74, 0.48, 0.92)
      for sIdx = 1, 2 do
        local s = (sIdx == 1) and -1 or 1
        lg.setColor(bsMR, bsMG, bsMB, mobAlpha)
        lg.polygon("fill", 0.44, s * 0.95, 0.54, s * 0.90, 0.58, s * 0.79, 0.49, s * 0.84)
        lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
        lg.setLineWidth(0.026)
        lg.polygon("line", 0.44, s * 0.95, 0.54, s * 0.90, 0.58, s * 0.79, 0.49, s * 0.84)
      end
      lg.setColor(bsLR, bsLG, bsLB, mobAlpha)
      lg.rectangle("fill", 0.70, -0.15, 0.12, 0.30)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.032)
      lg.rectangle("line", 0.70, -0.15, 0.12, 0.30)
    end

    -- 4. Faceted crystal ether arrow & drawing hand
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.095)
    lg.line(pull, 0, tip - 0.04, 0)
    if highCharge or flash then
      lg.setColor(etLR, etLG, etLB, mobAlpha)
    else
      lg.setColor(etMR, etMG, etMB, mobAlpha)
    end
    lg.setLineWidth(0.048)
    lg.line(pull, 0, tip - 0.04, 0)
    if not flash then
      lg.setColor(highCharge and etLR or etMR, highCharge and etLG or etMG, highCharge and etLB or etMB, mobAlpha)
      lg.polygon("fill", pull + 0.02, 0, pull + 0.16, -0.09, pull + 0.22, -0.02)
      lg.setColor(etDR, etDG, etDB, mobAlpha)
      lg.polygon("fill", pull + 0.02, 0, pull + 0.16, 0.09, pull + 0.22, 0.02)
    end
    lg.setColor(highCharge and etLR or etMR, highCharge and etLG or etMG, highCharge and etLB or etMB, mobAlpha)
    lg.polygon("fill", tip - 0.14, -0.14, tip + 0.24, 0, tip - 0.14, 0.14, tip - 0.04, 0)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.034)
    lg.polygon("line", tip - 0.14, -0.14, tip + 0.24, 0, tip - 0.14, 0.14, tip - 0.04, 0)
    lg.setColor(ldMR, ldMG, ldMB, mobAlpha)
    lg.polygon("fill", pull - 0.11, -0.06, pull + 0.04, -0.055, pull + 0.04, 0.055, pull - 0.11, 0.06)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.028)
    lg.polygon("line", pull - 0.11, -0.06, pull + 0.04, -0.055, pull + 0.04, 0.055, pull - 0.11, 0.06)

    -- 5. Aligned laser sight starting dead-center at arrowhead tip (pulses & blinks white > 0.75!)
    if charge > 0.35 and not flash then
      local blinkWhite = highCharge and ((floor(frameCount / 3) % 2) == 0)
      if blinkWhite then
        lg.setColor(1, 1, 1, (0.72 + charge * 0.25) * mobAlpha)
        lg.setLineWidth(1.9 / R)
      else
        lg.setColor(224 / 255, 102 / 255, 1, (0.35 + charge * 0.48) * mobAlpha)
        lg.setLineWidth((highCharge and 1.6 or 1.2) / R)
      end
      drawDashedLine(tip + 0.24, 0, 320 / R, 0, 8 / R, 4 / R)
      if highCharge then
        lg.setColor(etLR, etLG, etLB, mobAlpha)
        lg.polygon("fill", tip + 0.10, -0.23, tip + 0.135, -0.18, tip + 0.10, -0.13, tip + 0.065, -0.18)
        lg.polygon("fill", tip + 0.10, 0.13, tip + 0.135, 0.18, tip + 0.10, 0.23, tip + 0.065, 0.18)
      end
    end

    lg.pop()
    lg.setLineWidth(1)

  elseif t == "FORGE_PYREGUARD" then
    -- Unified 1:1 with love-app/tools/skins/enemies/forgePyreguard.mjs (pivoted at socket (0.14, 0.0)!)
    local flash = (e.hitFlash or 0) > 0
    local aiming = (e.flameState == "aim") or (e.combatState == "WINDUP")
    local firing = e.flameState == "firing"
    local aim = e.flameAngle or e.aimAngle or ((facing < 0) and PI or 0)
    local bob = aiming and 0.03 or 0
    local pulse = 0.5 + 0.5 * sin(frameCount * 0.32)
    local pivX = e.x + facing * 0.14 * R
    local pivY = e.y - bob * R

    local stLR, stLG, stLB = flash and 1 or 0.427, flash and 1 or 0.510, flash and 1 or 0.541
    local stSR, stSG, stSB = flash and 0.9 or 0.090, flash and 0.95 or 0.141, flash and 1 or 0.169
    local irR, irG, irB = flash and 0.95 or 0.137, flash and 0.97 or 0.173, flash and 1 or 0.200
    local brR, brG, brB = flash and 1 or 0.620, flash and 1 or 0.435, flash and 1 or 0.173
    local brLR, brLG, brLB = flash and 1 or 0.878, flash and 1 or 0.706, flash and 1 or 0.392

    lg.push()
    lg.translate(pivX, pivY)
    lg.rotate(aim)
    lg.scale(R, R)

    -- Symmetric barrel + heat shroud vents
    lg.setColor(stLR, stLG, stLB, mobAlpha)
    lg.polygon("fill", 0.10, -0.14, 0.92, -0.14, 0.92, 0, 0.10, 0)
    lg.setColor(stSR, stSG, stSB, mobAlpha)
    lg.polygon("fill", 0.10, 0, 0.92, 0, 0.92, 0.14, 0.10, 0.14)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.044)
    lg.polygon("line", 0.10, -0.14, 0.92, -0.14, 0.92, 0.14, 0.10, 0.14)
    if not flash then
      for vx = 0.36, 0.72, 0.18 do
        lg.setColor((aiming or firing) and 1 or 0.07, (aiming or firing) and 0.52 or 0.09, (aiming or firing) and 0.12 or 0.13, mobAlpha)
        lg.rectangle("fill", vx, -0.055, 0.09, 0.11)
      end
    end

    -- Flared forged BRONZE nozzle
    lg.setColor(brLR, brLG, brLB, mobAlpha)
    lg.polygon("fill", 0.84, -0.15, 1.14, -0.26, 1.14, 0, 0.84, 0)
    lg.setColor(brR, brG, brB, mobAlpha)
    lg.polygon("fill", 0.84, 0, 1.14, 0, 1.16, 0.26, 0.84, 0.15)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.048)
    lg.polygon("line", 0.84, -0.15, 1.14, -0.26, 1.16, 0.26, 0.84, 0.15)

    -- Soot-darkened muzzle ring
    lg.setColor(irR, irG, irB, mobAlpha)
    lg.polygon("fill", 1.08, -0.26, 1.18, -0.24, 1.18, 0.24, 1.08, 0.26)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.04)
    lg.polygon("line", 1.08, -0.26, 1.18, -0.24, 1.18, 0.24, 1.08, 0.26)

    -- Central ignition hub at pivot (0, 0)
    lg.setColor(stLR, stLG, stLB, mobAlpha)
    lg.circle("fill", 0, 0, 0.18, 14)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.042)
    lg.circle("line", 0, 0, 0.18, 14)
    if not flash then
      lg.setColor(brLR, brLG, brLB, mobAlpha)
      lg.circle("fill", 0, 0, 0.055, 8)
    end

    -- Pilot flame / pre-ignition / 3-layer sculpted flamethrower jet straight from nozzle tip!
    if not flash then
      if firing then
        local osc = sin(frameCount * 0.55) * 0.22
        local jetLen = 2.65 + osc
        -- Outer crimson-orange plume
        lg.setColor(0.84, 0.22, 0.06, 0.92 * mobAlpha)
        lg.polygon("fill", 1.18, -0.14, 1.72, -0.46 - osc * 0.2, 1.18 + jetLen, 0, 1.72, 0.46 + osc * 0.2, 1.18, 0.14)
        -- Mid amber-gold tongue
        lg.setColor(1.0, 0.56, 0.12, 0.96 * mobAlpha)
        lg.polygon("fill", 1.18, -0.10, 1.62, -0.28, 1.18 + jetLen * 0.78, 0, 1.62, 0.28, 1.18, 0.10)
        -- White-hot inner core
        lg.setColor(1.0, 0.96, 0.76, mobAlpha)
        lg.polygon("fill", 1.18, -0.06, 1.18 + jetLen * 0.46, 0, 1.18, 0.06)
      else
        local flameLen = aiming and (0.42 + pulse * 0.06) or (0.19 + pulse * 0.05)
        local flameH = aiming and 0.15 or 0.09
        lg.setColor(1.0, 0.52, 0.12, mobAlpha)
        lg.polygon("fill", 1.18, -flameH, 1.18 + flameLen, 0, 1.18, flameH)
        lg.setColor(1.0, 0.96, 0.80, mobAlpha)
        lg.polygon("fill", 1.18, -flameH * 0.52, 1.18 + flameLen * 0.62, 0, 1.18, flameH * 0.52)
      end
    end

    lg.pop()
    lg.setLineWidth(1)

  elseif t == "SHOOTER" then
    local flash = (e.hitFlash or 0) > 0
    local burst = (e.burstRemaining or 0) > 0
    local charging = not burst and (((e.shootTimer or 0) > 85) or e.combatState == "WINDUP")
    local aim = e.aimAngle or ((facing < 0) and PI or 0)
    local recoil = burst and (-0.12 - sin(frameCount * 1.25) * 0.05) or (charging and -0.05 or 0)
    local muzzle = 1.62 + recoil
    local crouch = charging and 0.04 or 0

    -- Colors synced 1:1 with love-app/tools/skins/enemies/shooter.mjs
    local stLR, stLG, stLB = flash and 1 or 0.404, flash and 1 or 0.620, flash and 1 or 0.788
    local stMR, stMG, stMB = flash and 1 or 0.220, flash and 1 or 0.388, flash and 1 or 0.541
    local stSR, stSG, stSB = flash and 0.9 or 0.094, flash and 0.95 or 0.176, flash and 1 or 0.278
    local irR, irG, irB = flash and 0.95 or 0.149, flash and 0.97 or 0.176, flash and 1 or 0.227
    local brR, brG, brB = flash and 1 or 0.588, flash and 1 or 0.443, flash and 1 or 0.188
    local plR, plG, plB = (charging or burst) and 1.0 or 0.271, (charging or burst) and 0.349 or 0.851, (charging or burst) and 0.267 or 1.0
    local plHR, plHG, plHB = (charging or burst) and 1.0 or 0.749, (charging or burst) and 0.941 or 0.965, (charging or burst) and 0.722 or 1.0
    if flash then plR, plG, plB = 1, 1, 1; plHR, plHG, plHB = 1, 1, 1 end

    lg.push()
    lg.translate(e.x, e.y + crouch * R)
    lg.rotate(aim)
    lg.scale(R, R)

    -- Symmetric dual-bevel precision barrel
    lg.setColor(stLR, stLG, stLB, mobAlpha)
    lg.polygon("fill", 0.18 + recoil, -0.21, muzzle - 0.16, -0.19, muzzle - 0.16, 0, 0.18 + recoil, 0)
    lg.setColor(stSR, stSG, stSB, mobAlpha)
    lg.polygon("fill", 0.18 + recoil, 0, muzzle - 0.16, 0, muzzle - 0.16, 0.19, 0.18 + recoil, 0.21)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.052)
    lg.polygon("line", 0.18 + recoil, -0.21, muzzle - 0.16, -0.19, muzzle - 0.16, 0.19, 0.18 + recoil, 0.21)

    -- Twin symmetric cooling plasma coils
    for s = -1, 1, 2 do
      lg.setColor(plR, plG, plB, mobAlpha)
      lg.polygon("fill", 0.36 + recoil, s * 0.24, 1.14 + recoil, s * 0.22, 1.14 + recoil, s * 0.13, 0.36 + recoil, s * 0.13)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.032)
      lg.polygon("line", 0.36 + recoil, s * 0.24, 1.14 + recoil, s * 0.22, 1.14 + recoil, s * 0.13, 0.36 + recoil, s * 0.13)
      if not flash then
        lg.line(0.56 + recoil, s * 0.13, 0.56 + recoil, s * 0.23)
        lg.line(0.78 + recoil, s * 0.13, 0.78 + recoil, s * 0.23)
        lg.line(0.98 + recoil, s * 0.13, 0.98 + recoil, s * 0.23)
      end
    end

    -- Bronze muzzle collar & flanged dark iron muzzle brake
    lg.setColor(brR, brG, brB, mobAlpha)
    lg.polygon("fill", muzzle - 0.24, -0.28, muzzle - 0.10, -0.28, muzzle - 0.10, 0.28, muzzle - 0.24, 0.28)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.044)
    lg.polygon("line", muzzle - 0.24, -0.28, muzzle - 0.10, -0.28, muzzle - 0.10, 0.28, muzzle - 0.24, 0.28)

    lg.setColor(irR, irG, irB, mobAlpha)
    lg.polygon("fill", muzzle - 0.12, -0.31, muzzle + 0.10, -0.25, muzzle + 0.10, 0.25, muzzle - 0.12, 0.31)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.048)
    lg.polygon("line", muzzle - 0.12, -0.31, muzzle + 0.10, -0.25, muzzle + 0.10, 0.25, muzzle - 0.12, 0.31)

    -- Bore opening
    if charging or burst then
      lg.setColor(plR, plG, plB, mobAlpha)
    else
      lg.setColor(flash and 1 or INK_R, flash and 1 or INK_G, flash and 1 or INK_B, mobAlpha)
    end
    lg.ellipse("fill", muzzle + 0.10, 0, 0.075, 0.18, 12)
    if (charging or burst) and not flash then
      lg.setColor(plHR, plHG, plHB, mobAlpha)
      lg.ellipse("fill", muzzle + 0.10, 0, 0.04, 0.10, 10)
    end

    -- Riveted octagonal turret cradle centered at (0, 0)
    lg.setColor(stMR, stMG, stMB, mobAlpha)
    lg.polygon("fill", -0.42, -0.20, -0.20, -0.40, 0.22, -0.38, 0.40, -0.18, 0.40, 0.18, 0.22, 0.38, -0.20, 0.40, -0.42, 0.20)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.052)
    lg.polygon("line", -0.42, -0.20, -0.20, -0.40, 0.22, -0.38, 0.40, -0.18, 0.40, 0.18, 0.22, 0.38, -0.20, 0.40, -0.42, 0.20)
    lg.setColor(stLR, stLG, stLB, mobAlpha)
    lg.polygon("fill", -0.28, -0.16, -0.14, -0.28, 0.16, -0.26, 0.26, 0, 0.16, 0.26, -0.14, 0.28, -0.28, 0.16)
    lg.setColor(brR, brG, brB, mobAlpha)
    lg.circle("fill", 0, 0, 0.14, 14)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.034)
    lg.circle("line", 0, 0, 0.14, 14)

    -- 220px red dashed laser while charging
    if charging and not flash then
      lg.setColor(1.0, 0.349, 0.267, (0.50 + sin(frameCount * 0.3) * 0.15) * mobAlpha)
      lg.setLineWidth(1.1 / R)
      drawDashedLine(muzzle + 0.16, 0, muzzle + 220 / R, 0, 5 / R, 5 / R)
    end

    -- Crisp geometric muzzle blast during burst
    if burst and not flash then
      lg.setColor(1.0, 0.349, 0.267, mobAlpha)
      lg.polygon("fill", muzzle + 0.11, -0.18, muzzle + 0.48, -0.32, muzzle + 0.34, -0.10, muzzle + 0.80, 0, muzzle + 0.34, 0.10, muzzle + 0.48, 0.32, muzzle + 0.11, 0.18)
      lg.setColor(1.0, 0.941, 0.722, mobAlpha)
      lg.polygon("fill", muzzle + 0.11, -0.10, muzzle + 0.50, 0, muzzle + 0.11, 0.10)
    end
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "NECRO" then
    -- Unified 1:1 with love-app/tools/skins/enemies/necro.mjs (pivoted horned skull staff at (0, -0.32)!)
    local flash = (e.hitFlash or 0) > 0
    local hover = sin(frameCount * 0.14) * 0.10
    local billow = cos(frameCount * 0.14) * 0.11
    local aimedStaffPose = ((e.shadowBoltTimer or 0) > 85) or (e.combatState == "WINDUP")
    local summoning = (e.summonTimer or 0) > 125
    local aim = e.aimAngle or ((facing < 0) and PI or 0)
    local handY = summoning and -0.62 or (aimedStaffPose and -0.12 or (0.16 + billow * 0.4))

    local rpLR, rpLG, rpLB = flash and 1 or 0.510, flash and 1 or 0.255, flash and 1 or 0.690
    local rpMR, rpMG, rpMB = flash and 0.92 or 0.282, flash and 0.95 or 0.114, flash and 1 or 0.431
    local gdLR, gdLG, gdLB = flash and 1 or 0.902, flash and 1 or 0.761, flash and 1 or 0.451
    local gdMR, gdMG, gdMB = flash and 0.94 or 0.620, flash and 0.97 or 0.463, flash and 1 or 0.176
    local wdMR, wdMG, wdMB = flash and 0.92 or 0.200, flash and 0.95 or 0.137, flash and 1 or 0.118
    local bnLR, bnLG, bnLB = flash and 1 or 0.890, flash and 1 or 0.875, flash and 1 or 0.816
    local bnMR, bnMG, bnMB = flash and 0.94 or 0.769, flash and 0.96 or 0.741, flash and 1 or 0.659
    local cyLR, cyLG, cyLB = 0.847, 1.0, 0.976
    local cyMR, cyMG, cyMB = 0.220, 0.910, 0.812
    local cySR, cySG, cySB = 0.059, 0.549, 0.510

    -- 1. Left draped sleeve & articulated skeletal hand (mirrored by facing)
    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(facing * R, R)
    lg.translate(0, hover)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.25)
    lg.line(-0.34, -0.24, -0.64, -0.02, -0.82, handY)
    lg.setColor(rpMR, rpMG, rpMB, mobAlpha)
    lg.setLineWidth(0.16)
    lg.line(-0.34, -0.24, -0.64, -0.02, -0.82, handY)
    if not flash then
      lg.setColor(rpLR, rpLG, rpLB, mobAlpha)
      lg.setLineWidth(0.055)
      lg.line(-0.36, -0.26, -0.64, -0.05, -0.80, handY - 0.02)
      lg.setColor(gdLR, gdLG, gdLB, mobAlpha)
      lg.setLineWidth(0.055)
      lg.line(-0.78, handY + 0.06, -0.88, handY - 0.02)
    end
    -- Carpals + 3 fanned bony phalanges + thumb
    lg.setColor(bnMR, bnMG, bnMB, mobAlpha)
    lg.polygon("fill", -0.90, handY + 0.08, -0.94, handY - 0.08, -0.74, handY - 0.08, -0.76, handY + 0.08)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.036)
    lg.polygon("line", -0.90, handY + 0.08, -0.94, handY - 0.08, -0.74, handY - 0.08, -0.76, handY + 0.08)
    for fIdx = 1, 3 do
      local dx = (fIdx == 1) and -0.14 or ((fIdx == 2) and -0.02 or 0.10)
      local dy = (fIdx == 1) and -0.22 or ((fIdx == 2) and -0.26 or -0.20)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.072)
      lg.line(-0.84 + dx * 0.4, handY - 0.06, -0.84 + dx, handY + dy)
      lg.setColor(bnLR, bnLG, bnLB, mobAlpha)
      lg.setLineWidth(0.034)
      lg.line(-0.84 + dx * 0.4, handY - 0.06, -0.84 + dx, handY + dy)
    end
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.065)
    lg.line(-0.76, handY - 0.02, -0.66, handY - 0.10)
    lg.setColor(bnMR, bnMG, bnMB, mobAlpha)
    lg.setLineWidth(0.03)
    lg.line(-0.76, handY - 0.02, -0.66, handY - 0.10)

    if summoning and not flash then
      local sy = handY - 0.42
      lg.setColor(cySR, cySG, cySB, mobAlpha)
      lg.polygon("fill", -0.84, sy - 0.22, -0.64, sy, -0.84, sy + 0.22, -1.04, sy)
      lg.setColor(cyLR, cyLG, cyLB, mobAlpha)
      lg.setLineWidth(0.032)
      lg.polygon("line", -0.84, sy - 0.22, -0.64, sy, -0.84, sy + 0.22, -1.04, sy)
      lg.setColor(cyMR, cyMG, cyMB, mobAlpha)
      lg.polygon("fill", -0.84, sy - 0.13, -0.72, sy, -0.84, sy + 0.13, -0.96, sy)
      lg.setColor(1, 1, 1, mobAlpha)
      lg.polygon("fill", -0.84, sy - 0.06, -0.78, sy, -0.84, sy + 0.06, -0.90, sy)
    end
    lg.pop()

    -- 2. Horned skull relic staff + charging violet orb
    lg.push()
    lg.translate(e.x, e.y)
    if aimedStaffPose then
      lg.translate(0, -0.32 * R)
      lg.rotate(aim)
      lg.scale(R, R)
    else
      lg.scale(facing * R, R)
      lg.translate(0.74, -0.78 + hover)
      lg.rotate(-PI * 0.5 + 0.08 + billow * 0.12)
    end
    local tip = aimedStaffPose and 1.16 or 0.28

    -- Twisted dark-wood relic shaft
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.175)
    lg.line(tip - 1.64, 0.02, tip - 0.96, -0.03, tip - 0.46, 0.02, tip - 0.14, 0)
    lg.setColor(wdMR, wdMG, wdMB, mobAlpha)
    lg.setLineWidth(0.088)
    lg.line(tip - 1.64, 0.02, tip - 0.96, -0.03, tip - 0.46, 0.02, tip - 0.14, 0)
    if not flash then
      lg.setColor(gdMR, gdMG, gdMB, mobAlpha)
      lg.rectangle("fill", tip - 0.34, -0.09, 0.08, 0.18)
      lg.setColor(gdLR, gdLG, gdLB, mobAlpha)
      lg.rectangle("fill", tip - 0.22, -0.10, 0.08, 0.20)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.026)
      lg.rectangle("line", tip - 0.34, -0.09, 0.08, 0.18)
      lg.rectangle("line", tip - 0.22, -0.10, 0.08, 0.20)
    end

    -- Twin curved aged-gold ritual crown horns
    for sIdx = 1, 2 do
      local s = (sIdx == 1) and -1 or 1
      lg.setColor(gdLR, gdLG, gdLB, mobAlpha)
      lg.polygon("fill", tip - 0.10, s * 0.14, tip - 0.30, s * 0.36, tip - 0.04, s * 0.30, tip + 0.04, s * 0.16)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.032)
      lg.polygon("line", tip - 0.10, s * 0.14, tip - 0.30, s * 0.36, tip - 0.04, s * 0.30, tip + 0.04, s * 0.16)
    end

    -- Sculpted horned relic skull
    lg.setColor(bnLR, bnLG, bnLB, mobAlpha)
    lg.polygon("fill", tip - 0.16, -0.16, tip + 0.06, -0.26, tip + 0.24, -0.16, tip + 0.26, 0, tip + 0.22, 0.16, tip + 0.14, 0.22, tip + 0.12, 0.32, tip - 0.08, 0.32, tip - 0.12, 0.20, tip - 0.20, 0.04)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.046)
    lg.polygon("line", tip - 0.16, -0.16, tip + 0.06, -0.26, tip + 0.24, -0.16, tip + 0.26, 0, tip + 0.22, 0.16, tip + 0.14, 0.22, tip + 0.12, 0.32, tip - 0.08, 0.32, tip - 0.12, 0.20, tip - 0.20, 0.04)
    if not flash then
      if aimedStaffPose then
        lg.setColor(cyMR, cyMG, cyMB, mobAlpha)
      else
        lg.setColor(0.071, 0.051, 0.090, mobAlpha)
      end
      lg.polygon("fill", tip - 0.12, -0.09, tip + 0.01, -0.04, tip - 0.05, 0.06, tip - 0.14, 0.01)
      lg.polygon("fill", tip + 0.06, -0.04, tip + 0.19, -0.09, tip + 0.21, 0.01, tip + 0.12, 0.06)
      lg.setColor(0.071, 0.051, 0.090, mobAlpha)
      lg.polygon("fill", tip + 0.02, 0.07, tip + 0.06, 0.14, tip - 0.01, 0.14)
      lg.setLineWidth(0.02)
      lg.line(tip - 0.04, 0.22, tip - 0.04, 0.30)
      lg.line(tip + 0.02, 0.22, tip + 0.02, 0.30)
      lg.line(tip + 0.08, 0.22, tip + 0.08, 0.30)
    end

    if aimedStaffPose and not flash then
      local charge = max(0, min(1, ((e.shadowBoltTimer or 110) - 85) / 46))
      local ox = tip + 0.28
      local orbR = 0.14 + charge * 0.08
      lg.setColor(0.710, 0.361, 1.0, mobAlpha)
      lg.circle("fill", ox, 0, orbR, 14)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.036)
      lg.circle("line", ox, 0, orbR, 14)
      lg.setColor(0.949, 0.839, 1.0, mobAlpha)
      lg.circle("fill", ox, 0, orbR * 0.56, 10)
      local oyS = sin(frameCount * 0.28) * 0.04
      lg.setColor(cyLR, cyLG, cyLB, mobAlpha)
      lg.polygon("fill", ox, -orbR - 0.10 + oyS, ox + 0.05, -orbR - 0.03 + oyS, ox, -orbR + 0.04 + oyS, ox - 0.05, -orbR - 0.03 + oyS)
    end
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "GOLEM" then
    local damage = max(0, 1 - (e.hp or 1) / max(1, e.maxHp or 1))
    if (e.hitFlash or 0) <= 0 and (damage > 0.45 or e.combatState == "WINDUP" or e.combatState == "STRIKE") then
      local swayY = (e.combatState == "STRIKE") and 0.08 or ((e.combatState == "WINDUP") and -0.05 or 0)
      local leanX = (e.combatState == "STRIKE") and 0.14 or ((e.combatState == "WINDUP") and -0.06 or 0)
      lg.push()
      lg.translate(e.x, e.y)
      lg.scale(facing * R, R)
      lg.translate(leanX, swayY)
      lg.setColor(1, 157 / 255, 38 / 255, mobAlpha)
      lg.setLineWidth(0.055 + damage * 0.025)
      lg.line(-0.22, -0.36, -0.04, -0.10, -0.16, 0.12, 0.04, 0.36)
      lg.setLineWidth(0.036 + damage * 0.015)
      lg.line(-0.04, -0.10, 0.18, -0.02, 0.28, 0.12)
      lg.line(-0.16, 0.12, -0.36, 0.18)
      lg.setColor(1, 244 / 255, 186 / 255, mobAlpha)
      lg.setLineWidth(0.026 + damage * 0.01)
      lg.line(-0.22, -0.36, -0.04, -0.10, -0.16, 0.12, 0.04, 0.36)
      lg.pop()
      lg.setLineWidth(1)
    end

  elseif t == "TOLL_BELLRINGER" then
    local tolling = (e.combatState == "WINDUP") or ((e.rangedCastTimer or 0) > 0) or ((e.bellTimer or 0) > 88)
    if tolling and (e.hitFlash or 0) <= 0 then
      local p = (frameCount * 0.14) % 1
      lg.push()
      lg.translate(e.x, e.y)
      lg.scale(facing * R, R)
      lg.setColor(1.0, 213 / 255, 79 / 255, (0.85 - 0.55 * p) * mobAlpha)
      lg.setLineWidth(0.055)
      lg.arc("line", "open", 0.76, 0.06, 0.42 + 0.52 * p, -0.88, 0.80, 14)
      local p2 = (p + 0.5) % 1
      lg.setColor(1.0, 246 / 255, 196 / 255, (0.78 - 0.55 * p2) * mobAlpha)
      lg.setLineWidth(0.036)
      lg.arc("line", "open", 0.76, 0.06, 0.42 + 0.52 * p2, -0.82, 0.72, 14)
      lg.pop()
      lg.setLineWidth(1)
    end
    if (e.bellTimer or 0) > 0 and not e.showcaseRole then
      e.bellTimer = max(0, e.bellTimer - 1)
    end

  elseif t == "RUNE_SCRIBE" then
    local casting = (e.combatState == "WINDUP") or ((e.rangedCastTimer or 0) > 0)
    if casting and (e.hitFlash or 0) <= 0 then
      local p = (frameCount * 0.12) % 1
      local sx = 0.60
      local sy = 0.02
      local r = 0.28 + 0.38 * p
      local a = (0.85 - 0.55 * p) * mobAlpha
      lg.push()
      lg.translate(e.x, e.y)
      lg.scale(facing * R, R)
      lg.setColor(76 / 255, 232 / 255, 1.0, a)
      lg.setLineWidth(0.048)
      lg.polygon("line", sx, sy - r * 1.18, sx + r * 0.86, sy, sx, sy + r * 1.18, sx - r * 0.86, sy)
      local p2 = (p + 0.5) % 1
      local r2 = 0.22 + 0.30 * p2
      lg.setColor(227 / 255, 252 / 255, 1.0, (0.78 - 0.55 * p2) * mobAlpha)
      lg.setLineWidth(0.032)
      lg.polygon("line", sx, sy - r2 * 1.18, sx + r2 * 0.86, sy, sx, sy + r2 * 1.18, sx - r2 * 0.86, sy)
      lg.pop()
      lg.setLineWidth(1)
    end

  elseif t == "MIRROR_BANSHEE" then
    local wailing = (e.combatState == "WINDUP") or ((e.rangedCastTimer or 0) > 0)
    if wailing and (e.hitFlash or 0) <= 0 then
      local decA = (e.isDecoy and 0.45 or 1.0) * mobAlpha
      local p = (frameCount * 0.14) % 1
      local mx, my = 0.84, -0.18
      lg.push()
      lg.translate(e.x, e.y)
      lg.scale(facing * R, R)
      -- Crisp prismatic mirror-wave arc radiating from enchanted hand mirror
      lg.setColor(123 / 255, 238 / 255, 1.0, (0.85 - 0.52 * p) * decA)
      lg.setLineWidth(0.048)
      lg.arc("line", "open", mx, my, 0.34 + 0.44 * p, -0.85, 0.78, 12)
      -- Pulsing ice-white diamond glint at center of glass
      local gr = 0.10 + 0.08 * sin(frameCount * 0.30)
      lg.setColor(235 / 255, 1.0, 1.0, (0.82 + 0.16 * sin(frameCount * 0.28)) * decA)
      lg.polygon("fill", mx, my - gr * 1.35, mx + gr * 0.85, my, mx, my + gr * 1.35, mx - gr * 0.85, my)
      lg.pop()
      lg.setLineWidth(1)
    end

  elseif t == "VOID_SCAVENGER" then
    local gems = e.eatenGemsCount or 0
    local showShimmer = (gems > 0) or (e.combatState == "WINDUP")
    if showShimmer and (e.hitFlash or 0) <= 0 then
      local load = min(5, max(1, gems))
      local p = (frameCount * 0.14) % 1
      local p2 = (p + 0.5) % 1
      local sx, sy = -0.62, -0.72
      local starR = 0.11 + load * 0.02 + 0.06 * sin(frameCount * 0.28)
      lg.push()
      lg.translate(e.x, e.y)
      lg.scale(facing * R, R)
      -- Crisp pulsing XP-gem diamond glint above dimensional sack mouth
      lg.setColor(227 / 255, 1.0, 1.0, (0.78 + 0.20 * sin(frameCount * 0.30)) * mobAlpha)
      lg.polygon("fill", sx, sy - starR * 1.35, sx + starR * 0.85, sy, sx, sy + starR * 1.35, sx - starR * 0.85, sy)
      -- 2 rising geometric XP-gem motes scaling with eatenGemsCount
      local m1y = sy - 0.16 - p * (0.48 + load * 0.05)
      local m2y = sy - 0.12 - p2 * (0.42 + load * 0.05)
      lg.setColor(43 / 255, 245 / 255, 236 / 255, (0.90 - 0.72 * p) * mobAlpha)
      lg.polygon("fill", sx - 0.18, m1y - 0.09, sx - 0.12, m1y, sx - 0.18, m1y + 0.09, sx - 0.24, m1y)
      lg.setColor(255 / 255, 228 / 255, 120 / 255, (0.88 - 0.70 * p2) * mobAlpha)
      lg.polygon("fill", sx + 0.14, m2y - 0.08, sx + 0.20, m2y, sx + 0.14, m2y + 0.08, sx + 0.08, m2y)
      lg.pop()
    end

  elseif t == "CURSED_CHEST" and (e.hitFlash or 0) <= 0 then
    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(facing * R, R)
    if not e.isAwakeMimic then
      -- Subtle suspicious cursed-violet glint along dormant lid seam
      local pulse = 0.5 + 0.5 * sin(frameCount * 0.14)
      lg.setColor(212 / 255, 82 / 255, 1.0, (0.28 + 0.45 * pulse) * mobAlpha)
      lg.setLineWidth(0.036)
      lg.line(-0.62, -0.04, 0.62, -0.04)
      local gr = 0.06 + 0.05 * pulse
      lg.setColor(242 / 255, 194 / 255, 1.0, (0.42 + 0.48 * pulse) * mobAlpha)
      lg.polygon("fill", 0, -0.06 - gr * 1.2, gr * 0.85, -0.06, 0, -0.06 + gr * 1.2, -gr * 0.85, -0.06)
    elseif e.combatState == "WINDUP" then
      -- Pulsing violet-amber jaw-snap glint around open maw
      local p = (frameCount * 0.16) % 1
      lg.setColor(212 / 255, 82 / 255, 1.0, (0.85 - 0.55 * p) * mobAlpha)
      lg.setLineWidth(0.046)
      lg.arc("line", "open", 0.52, -0.14, 0.40 + 0.42 * p, -0.85, 0.72, 12)
      local gr = 0.09 + 0.06 * sin(frameCount * 0.34)
      lg.setColor(1.0, 242 / 255, 166 / 255, (0.82 + 0.16 * sin(frameCount * 0.30)) * mobAlpha)
      lg.polygon("fill", 0.92, -0.22 - gr, 0.92 + gr * 0.78, -0.22, 0.92, -0.22 + gr, 0.92 - gr * 0.78, -0.22)
    end
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "EXPLODER" then
    local fuse = e.fuseState == "FUSE"
    local dist = player and sqrt((e.x - player.x) ^ 2 + (e.y - player.y) ^ 2) or 999
    if (e.hitFlash or 0) <= 0 and (fuse or dist < 260) then
      local urgency = max(0, 1 - dist / 260)
      local progress = fuse and max(0, min(1, 1 - (e.fuseTimer or 0) / 38)) or 0
      local pulse = sin(frameCount * (fuse and 0.6 or (0.12 + urgency * 0.3))) * (fuse and 0.05 or 0.02)
      local inflate = fuse and 0.12 or (e.combatState == "WINDUP" and 0.05 or 0)
      local lean = fuse and -0.08 or (e.combatState == "WINDUP" and 0.10 or 0.14)
      lg.push()
      lg.translate(e.x, e.y)
      lg.scale(facing * R, R)
      lg.rotate(lean)

      -- Translucent inner sulfur pulse (preserves dark ribs, leather strap & ink contour!)
      local pulseAlpha = (fuse and (0.24 + 0.18 * progress) or (0.14 + 0.16 * urgency)) * mobAlpha
      if fuse and progress > 0.66 then
        lg.setColor(1, 244 / 255, 198 / 255, pulseAlpha)
      elseif fuse then
        lg.setColor(1, 208 / 255, 92 / 255, pulseAlpha)
      else
        lg.setColor(1, 148 / 255, 42 / 255, pulseAlpha)
      end
      lg.ellipse("fill", -0.14, 0.06, 0.34 + inflate * 0.45 + pulse, 0.38 + inflate * 0.45 + pulse, 18)

      -- Crisp glowing fissure flickers during FUSE
      if fuse then
        local fAlpha = (0.55 + 0.38 * sin(frameCount * 0.72)) * mobAlpha
        lg.setColor(1, 246 / 255, 206 / 255, fAlpha)
        lg.setLineWidth(0.036)
        lg.line(-0.56 - inflate * 0.35, -0.30, -0.72 - inflate * 0.55, -0.43, -0.80 - inflate * 0.62, -0.29)
        lg.line(0.26 + inflate * 0.45, -0.24, 0.42 + inflate * 0.65, -0.37, 0.46 + inflate * 0.65, -0.21)
        lg.line(-0.22, -0.44, -0.26, -0.61, -0.13, -0.67)
      end

      -- Animated burning wick spark flecks aligned with new braided fuse tip
      local wickX = -0.28 - progress * 0.04
      local wickY = -1.04 + progress * 0.20
      local sway = sin(frameCount * 0.45) * (fuse and 0.08 or 0.04)
      local fSize = fuse and 1.25 or 0.92
      lg.setColor(1, fuse and 0.90 or 0.70, fuse and 0.42 or 0.16, (0.78 + 0.22 * sin(frameCount * 0.8)) * mobAlpha)
      lg.polygon("fill",
        wickX + sway * 0.5, wickY - 0.38 * fSize,
        wickX - 0.10 * fSize, wickY - 0.12 * fSize,
        wickX, wickY + 0.02,
        wickX + 0.10 * fSize, wickY - 0.12 * fSize)
      if fuse then
        local sp1 = (frameCount * 0.19) % 1
        local sp2 = (frameCount * 0.19 + 0.5) % 1
        lg.setColor(1, 0.94, 0.65, (1 - sp1) * mobAlpha)
        lg.circle("fill", wickX - 0.12 - sp1 * 0.22, wickY - 0.18 - sp1 * 0.26, 0.045 * (1 - sp1 * 0.4))
        lg.setColor(1, 0.74, 0.28, (1 - sp2) * mobAlpha)
        lg.circle("fill", wickX + 0.10 + sp2 * 0.24, wickY - 0.22 - sp2 * 0.22, 0.042 * (1 - sp2 * 0.4))
      end

      lg.pop()
      lg.setLineWidth(1)
    end

  elseif t == "SHIELDED" and (e.shieldBlockFlash or 0) > 0 then
    if (e.hitFlash or 0) <= 0 then
      local flashT = min(1, (e.shieldBlockFlash or 0) / 8)
      local sdx = e.combatState == "STRIKE" and 0.14 or (e.combatState == "WINDUP" and -0.08 or 0)
      local sdy = e.combatState == "WINDUP" and 0.02 or 0
      local srot = e.combatState == "STRIKE" and 0.05 or (e.combatState == "WINDUP" and -0.06 or 0)
      lg.push()
      lg.translate(e.x, e.y)
      lg.scale(facing * R, R)
      lg.translate(sdx, sdy)
      lg.rotate(srot)
      -- Outer metallic-gold impact flash hugging the Gothic tower shield's front bevel
      lg.setColor(0.98, 0.85, 0.48, 0.85 * flashT * mobAlpha)
      lg.setLineWidth(0.14)
      lg.line(0.56, -1.02, 1.03, -0.75, 0.97, 0.46, 0.54, 1.00)
      -- Crisp white-gold inner edge sheen
      lg.setColor(1.0, 0.97, 0.86, 0.95 * flashT * mobAlpha)
      lg.setLineWidth(0.06)
      lg.line(0.60, -0.96, 1.00, -0.72, 0.94, 0.43, 0.56, 0.94)
      lg.pop()
      lg.setLineWidth(1)
    end
    e.shieldBlockFlash = max(0, e.shieldBlockFlash - 1)

  elseif t == "DULLAHAN_VANGUARD" and (e.shieldBlockFlash or 0) > 0 then
    if (e.hitFlash or 0) <= 0 then
      local flashT = min(1, (e.shieldBlockFlash or 0) / 8)
      local bdx = e.lanceState == "charging" and 0.08 or (e.lanceState == "aim" and -0.06 or 0)
      local bdy = e.lanceState == "aim" and 0.04 or 0
      lg.push()
      lg.translate(e.x, e.y)
      lg.scale(facing * R, R)
      lg.translate(bdx, bdy)
      -- Crisp cold-steel & crimson deflection spark on the vamplate guard & front cuirass
      lg.setColor(0.72, 0.85, 0.96, 0.85 * flashT * mobAlpha)
      lg.setLineWidth(0.11)
      lg.line(0.16, -0.22, 0.44, -0.06, 0.44, 0.22, 0.16, 0.36)
      lg.setColor(1.0, 0.42, 0.42, 0.90 * flashT * mobAlpha)
      lg.setLineWidth(0.05)
      lg.line(0.20, -0.18, 0.42, -0.04, 0.42, 0.19, 0.20, 0.32)
      lg.pop()
      lg.setLineWidth(1)
    end
    e.shieldBlockFlash = max(0, e.shieldBlockFlash - 1)
  end
end

-- Live procedural parts for all 16 Minibosses (eye tracking, spiral arms, lasers, jets, flashes)
local function drawMinibossLiveLayer(e, frameCount, mobAlpha)
  local lg = love.graphics
  local t = e.baseType
  local R = e.radius or 24
  local facing = e.facing or 1
  local wind = e.actionState == "WINDUP"
  local strike = e.actionState == "STRIKE"
  local cast = wind or strike
  local aim = e.aimAngle or ((facing < 0) and PI or 0)
  local localAim = getRelativeAimAngle(aim, facing)

  if t == "CHAOS_HERALD" then
    local flash = (e.hitFlash or 0) > 0
    local enraged = e.enraged == true
    local rec = (e.actionState == "RECOVERY")
    local spiral = cast and (e.currentSkill == "CHAOS_SPIRAL")
    local slam = cast and (e.currentSkill == "APOCALYPSE_SLAM")
    local mgLR, mgLG, mgLB = hexToRgb(enraged and "#ffffff" or "#fff2c2")
    local mgMR, mgMG, mgMB = hexToRgb(enraged and "#ffae42" or "#ff7b29")
    local mgDR, mgDG, mgDB = hexToRgb(enraged and "#ff2e3d" or "#b81d18")
    local obLR, obLG, obLB = hexToRgb("#565363")
    local obSR, obSG, obSB = hexToRgb("#272530")
    local brMR, brMG, brMB = hexToRgb("#a86f28")

    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(facing * R, R)
    if spiral then
      -- 4/6 spinning obsidian & magma plasma-claw arms synced to e.spiralAngle
      local count = enraged and 6 or 4
      local spin = e.spiralAngle or (frameCount * 0.15)
      for i = 0, count - 1 do
        lg.push()
        lg.rotate(getRelativeAimAngle(spin + i * TAU / count, facing))
        if flash then
          lg.setColor(1, 1, 1, mobAlpha)
          lg.polygon("fill", 0.72, -0.14, 1.08, -0.26, 1.48, -0.06, 1.54, 0.08, 1.14, 0.10, 0.74, 0.14)
        else
          lg.setColor(obSR, obSG, obSB, mobAlpha)
          lg.polygon("fill", 0.72, -0.14, 1.04, -0.26, 1.28, -0.12, 1.12, 0.08, 0.74, 0.14)
          lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
          lg.setLineWidth(0.048)
          lg.polygon("line", 0.72, -0.14, 1.04, -0.26, 1.28, -0.12, 1.12, 0.08, 0.74, 0.14)
          lg.setColor(brMR, brMG, brMB, mobAlpha)
          lg.setLineWidth(0.028)
          lg.line(0.84, -0.14, 0.85, 0.10)
          -- Glowing plasma claw tip aligned to spiral projectile launch radius (1.28-1.54R)
          lg.setColor(mgDR, mgDG, mgDB, mobAlpha)
          lg.polygon("fill", 1.10, -0.18, 1.54, -0.02, 1.16, 0.18, 1.02, 0.00)
          lg.setColor(mgMR, mgMG, mgMB, mobAlpha)
          lg.polygon("fill", 1.14, -0.11, 1.46, -0.01, 1.16, 0.10)
          lg.setColor(mgLR, mgLG, mgLB, mobAlpha)
          lg.polygon("fill", 1.20, -0.04, 1.36, -0.01, 1.20, 0.04)
          lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
          lg.setLineWidth(0.036)
          lg.polygon("line", 1.10, -0.18, 1.54, -0.02, 1.16, 0.18, 1.02, 0.00)
        end
        lg.pop()
      end
    end
    -- Live 360° tracking vertical pupil ONLY when not flashing and not in RECOVERY
    if not flash and not rec then
      local eyeY = wind and -0.22 or (strike and -0.14 or -0.18)
      local px = cos(localAim) * 0.12
      local py = eyeY + sin(localAim) * 0.055
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.polygon("fill", px, py - 0.17, px + 0.068, py, px, py + 0.17, px - 0.068, py)
      lg.setColor(mgLR, mgLG, mgLB, 0.92 * mobAlpha)
      lg.ellipse("fill", px - 0.065, py - 0.075, 0.032, 0.032, 8)
      if slam and wind then
        local pulse = 0.65 + 0.30 * sin(frameCount * 0.28)
        lg.setColor(mgLR, mgLG, mgLB, 0.86 * pulse * mobAlpha)
        lg.setLineWidth(0.046)
        lg.line(-0.92, -0.96, -0.45, -1.22, 0, -1.30, 0.45, -1.22, 0.92, -0.96)
      end
    end
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "ARTILLERY_MECH" then
    -- Unified 1:1 with love-app/tools/skins/minibosses/artilleryMech.mjs (360° live turret!)
    local flash = (e.hitFlash or 0) > 0
    local recovery = (e.actionState == "RECOVERY")
    local enraged = e.enraged == true
    local turretAim = (cast and e.windupAngle) or aim
    local activeBarrel = e.lastFiredBarrel or "UPPER"
    local pulse = 0.5 + 0.5 * sin(frameCount * 0.1745)
    local drumSpin = (frameCount * 0.14) % 1

    local stLR, stLG, stLB = flash and 1 or 0.404, flash and 1 or 0.620, flash and 1 or 0.788
    local stMR, stMG, stMB = flash and 0.93 or 0.220, flash and 0.96 or 0.388, flash and 1 or 0.541
    local stSR, stSG, stSB = flash and 0.80 or 0.094, flash and 0.90 or 0.176, flash and 1 or 0.278
    local irLR, irLG, irLB = flash and 1 or 0.294, flash and 1 or 0.333, flash and 1 or 0.400
    local irMR, irMG, irMB = flash and 0.92 or 0.149, flash and 0.95 or 0.176, flash and 1 or 0.227
    local brLR, brLG, brLB = flash and 1 or 0.851, flash and 1 or 0.706, flash and 1 or 0.408
    local brMR, brMG, brMB = flash and 0.95 or 0.588, flash and 0.97 or 0.443, flash and 1 or 0.188
    local plLR, plLG, plLB = enraged and 1.0 or 0.839, enraged and 0.839 or 0.980, enraged and 0.871 or 1.0
    local plMR, plMG, plMB = enraged and 1.0 or 0.271, enraged and 0.278 or 0.851, enraged and 0.341 or 1.0
    local plSR, plSG, plSB = enraged and 0.561 or 0.055, enraged and 0.039 or 0.490, enraged and 0.125 or 0.659

    lg.push()
    lg.translate(e.x, e.y)
    lg.rotate(turretAim)
    lg.scale(R, R)

    -- 1. Rear counterweight bustle & twin cooling vents
    lg.setColor(irLR, irLG, irLB, mobAlpha)
    lg.polygon("fill", -0.72, -0.34, -0.52, -0.46, -0.22, -0.46, -0.22, 0, -0.72, 0)
    lg.setColor(irMR, irMG, irMB, mobAlpha)
    lg.polygon("fill", -0.72, 0, -0.22, 0, -0.22, 0.46, -0.52, 0.46, -0.72, 0.34)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.044)
    lg.polygon("line", -0.72, -0.34, -0.52, -0.46, -0.22, -0.46, -0.22, 0.46, -0.52, 0.46, -0.72, 0.34)
    if not flash then
      lg.setColor(brMR, brMG, brMB, mobAlpha)
      lg.rectangle("fill", -0.66, -0.30, 0.08, 0.60)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.028)
      lg.rectangle("line", -0.66, -0.30, 0.08, 0.60)
      lg.setLineWidth(0.032)
      lg.line(-0.50, -0.24, -0.30, -0.24)
      lg.line(-0.50, -0.08, -0.30, -0.08)
      lg.line(-0.50, 0.08, -0.30, 0.08)
      lg.line(-0.50, 0.24, -0.30, 0.24)
    end

    -- Cooling smoke puffs drifting from rear vents on RECOVERY
    if recovery and not flash then
      local drift = sin(frameCount * 0.14) * 0.04
      lg.setColor(0.32, 0.35, 0.42, 0.92 * mobAlpha)
      lg.circle("fill", -0.88 - drift, -0.34, 0.13, 12)
      lg.circle("fill", -1.10 + drift, -0.48, 0.16, 12)
      lg.circle("fill", -0.86 + drift, 0.34, 0.11, 10)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.034)
      lg.circle("line", -0.88 - drift, -0.34, 0.13, 12)
      lg.circle("line", -1.10 + drift, -0.48, 0.16, 12)
      lg.circle("line", -0.86 + drift, 0.34, 0.11, 10)
    end

    -- 2. Twin rotary-drum artillery barrels at y = -0.26 (UPPER) and y = +0.26 (LOWER)
    for bIdx = 1, 2 do
      local by = (bIdx == 1) and -0.26 or 0.26
      local barrel = (bIdx == 1) and "UPPER" or "LOWER"
      local isFired = strike and (activeBarrel == barrel)
      local recoil = isFired and -0.14 or (wind and -0.04 or 0)

      -- Fluted rotary drum housing
      lg.setColor(irLR, irLG, irLB, mobAlpha)
      lg.rectangle("fill", 0.10 + recoil, by - 0.145, 0.54, 0.145)
      lg.setColor(irMR, irMG, irMB, mobAlpha)
      lg.rectangle("fill", 0.10 + recoil, by, 0.54, 0.145)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.042)
      lg.rectangle("line", 0.10 + recoil, by - 0.145, 0.54, 0.29)
      if not flash then
        lg.setLineWidth(0.026)
        for r = 0, 2 do
          local off = (((r / 3) + drumSpin) % 1) * 2 - 1
          local ry = by + off * 0.105
          if off < 0 then
            lg.setColor(0.471, 0.533, 0.627, mobAlpha)
          else
            lg.setColor(0.055, 0.071, 0.102, mobAlpha)
          end
          lg.line(0.14 + recoil, ry, 0.60 + recoil, ry)
        end
        -- Bronze clamping band
        lg.setColor(brMR, brMG, brMB, mobAlpha)
        lg.rectangle("fill", 0.52 + recoil, by - 0.155, 0.12, 0.31)
        lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
        lg.setLineWidth(0.034)
        lg.rectangle("line", 0.52 + recoil, by - 0.155, 0.12, 0.31)
        lg.setColor(brLR, brLG, brLB, mobAlpha)
        lg.setLineWidth(0.022)
        lg.line(0.54 + recoil, by - 0.125, 0.62 + recoil, by - 0.125)
      end

      -- Cobalt-steel barrel jacket + thermal plasma rail
      lg.setColor(stLR, stLG, stLB, mobAlpha)
      lg.rectangle("fill", 0.60 + recoil, by - 0.115, 0.64, 0.115)
      lg.setColor(stSR, stSG, stSB, mobAlpha)
      lg.rectangle("fill", 0.60 + recoil, by, 0.64, 0.115)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.042)
      lg.rectangle("line", 0.60 + recoil, by - 0.115, 0.64, 0.23)
      if not flash then
        if recovery then
          lg.setColor(0.165, 0.212, 0.290, mobAlpha)
        else
          lg.setColor(plSR, plSG, plSB, mobAlpha)
        end
        lg.rectangle("fill", 0.68 + recoil, by - 0.036, 0.46, 0.072)
        lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
        lg.setLineWidth(0.022)
        lg.rectangle("line", 0.68 + recoil, by - 0.036, 0.46, 0.072)
        if recovery then
          lg.setColor(0.165, 0.212, 0.290, mobAlpha)
        elseif wind or strike or enraged then
          lg.setColor(plLR, plLG, plLB, mobAlpha)
        else
          lg.setColor(plMR, plMG, plMB, mobAlpha)
        end
        lg.setLineWidth((wind or strike) and 0.044 or 0.030)
        lg.line(0.71 + recoil, by, 1.11 + recoil, by)
      end

      -- Flanged bronze + dark-iron muzzle brake
      lg.setColor(brLR, brLG, brLB, mobAlpha)
      lg.polygon("fill", 1.18 + recoil, by - 0.145, 1.48 + recoil, by - 0.155, 1.48 + recoil, by, 1.18 + recoil, by)
      lg.setColor(brMR, brMG, brMB, mobAlpha)
      lg.polygon("fill", 1.18 + recoil, by, 1.48 + recoil, by, 1.48 + recoil, by + 0.155, 1.18 + recoil, by + 0.145)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.042)
      lg.polygon("line", 1.18 + recoil, by - 0.145, 1.48 + recoil, by - 0.155, 1.48 + recoil, by + 0.155, 1.18 + recoil, by + 0.145)
      lg.setColor(irMR, irMG, irMB, mobAlpha)
      lg.polygon("fill", 1.36 + recoil, by - 0.15, 1.48 + recoil, by - 0.155, 1.48 + recoil, by + 0.155, 1.36 + recoil, by + 0.15)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.038)
      lg.polygon("line", 1.36 + recoil, by - 0.15, 1.48 + recoil, by - 0.155, 1.48 + recoil, by + 0.155, 1.36 + recoil, by + 0.15)
      if not flash then
        lg.setLineWidth(0.03)
        lg.line(1.26 + recoil, by - 0.11, 1.26 + recoil, by + 0.11)
        if recovery then
          lg.setColor(0.035, 0.043, 0.063, mobAlpha)
        else
          lg.setColor(plMR, plMG, plMB, mobAlpha)
        end
        lg.setLineWidth(0.04)
        lg.line(1.45 + recoil, by - 0.08, 1.45 + recoil, by + 0.08)

        -- Muzzle charge sparks on WINDUP & crisp 2-layer blast on STRIKE
        if wind then
          lg.setColor(plMR, plMG, plMB, mobAlpha)
          lg.polygon("fill", 1.46 + recoil, by - 0.07, 1.68 + recoil, by, 1.46 + recoil, by + 0.07)
          lg.setColor(plLR, plLG, plLB, mobAlpha)
          lg.polygon("fill", 1.46 + recoil, by - 0.035, 1.59 + recoil, by, 1.46 + recoil, by + 0.035)
        elseif isFired then
          local bx = 1.44 + recoil
          lg.setColor(plMR, plMG, plMB, mobAlpha)
          lg.polygon("fill", bx, by - 0.09, bx + 0.28, by - 0.20, bx + 0.20, by - 0.06, bx + 0.62, by, bx + 0.20, by + 0.06, bx + 0.28, by + 0.20, bx, by + 0.09)
          lg.setColor(1, 1, 1, mobAlpha)
          lg.polygon("fill", bx, by - 0.05, bx + 0.38, by, bx, by + 0.05)
        elseif strike then
          lg.setColor(plMR, plMG, plMB, 0.75 * mobAlpha)
          lg.polygon("fill", 1.46 + recoil, by - 0.05, 1.64 + recoil, by, 1.46 + recoil, by + 0.05)
        end
      end
    end

    -- 3. Beveled cobalt-steel turret mantlet
    lg.setColor(stLR, stLG, stLB, mobAlpha)
    lg.polygon("fill", -0.54, -0.30, -0.34, -0.52, 0.28, -0.52, 0.48, -0.28, 0.48, 0.08, -0.54, 0.08)
    lg.setColor(stMR, stMG, stMB, mobAlpha)
    lg.polygon("fill", -0.54, 0.08, 0.48, 0.08, 0.48, 0.28, 0.28, 0.52, -0.34, 0.52, -0.54, 0.30)
    if not flash then
      -- Cool lower shadow band
      lg.setColor(0.039, 0.071, 0.133, 0.40 * mobAlpha)
      lg.polygon("fill", -0.54, 0.10, 0.48, 0.10, 0.48, 0.28, 0.28, 0.52, -0.34, 0.52, -0.54, 0.30)
      -- Top-left specular bevel
      lg.setColor(0.729, 0.871, 0.973, 0.30 * mobAlpha)
      lg.polygon("fill", -0.52, -0.29, -0.33, -0.50, 0.27, -0.50, 0.32, -0.38, -0.28, -0.38, -0.42, -0.22)
      -- Riveted bronze cheek plates
      lg.setColor(brMR, brMG, brMB, mobAlpha)
      lg.rectangle("fill", 0.14, -0.40, 0.32, 0.14)
      lg.rectangle("fill", 0.14, 0.26, 0.32, 0.14)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.028)
      lg.rectangle("line", 0.14, -0.40, 0.32, 0.14)
      lg.rectangle("line", 0.14, 0.26, 0.32, 0.14)
      if enraged then
        lg.setColor(plMR, plMG, plMB, mobAlpha)
        lg.setLineWidth(0.038)
        lg.line(-0.44, -0.18, -0.24, -0.30)
        lg.line(-0.44, 0.18, -0.24, 0.30)
      end
    end
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.05)
    lg.polygon("line", -0.54, -0.30, -0.34, -0.52, 0.28, -0.52, 0.48, -0.28, 0.48, 0.28, 0.28, 0.52, -0.34, 0.52, -0.54, 0.30)

    -- 4. Central armored optical sensor dome at (-0.08, 0)
    lg.setColor(brLR, brLG, brLB, mobAlpha)
    lg.circle("fill", -0.08, 0, 0.21, 16)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.042)
    lg.circle("line", -0.08, 0, 0.21, 16)

    lg.setColor(flash and 0.93 or 0.063, flash and 0.96 or 0.086, flash and 1 or 0.133, mobAlpha)
    lg.circle("fill", -0.08, 0, 0.14, 14)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.028)
    lg.circle("line", -0.08, 0, 0.14, 14)

    if not flash then
      local lensR = recovery and 0.08 or ((wind or strike) and 0.115 or (0.095 + pulse * 0.012))
      if recovery then
        lg.setColor(0.231, 0.290, 0.369, mobAlpha)
      elseif wind or strike then
        lg.setColor(1, 1, 1, mobAlpha)
      else
        lg.setColor(plMR, plMG, plMB, mobAlpha)
      end
      lg.circle("fill", -0.08, 0, lensR, 12)
      if not recovery then
        if wind or strike then
          lg.setColor(plLR, plLG, plLB, mobAlpha)
        else
          lg.setColor(plMR, plMG, plMB, mobAlpha)
        end
        lg.circle("fill", -0.08, 0, lensR * 0.65, 10)
        lg.setColor(1, 1, 1, mobAlpha)
        lg.circle("fill", -0.11, -0.03, 0.028, 8)
      end

      -- 5. Dashed targeting sightline emerging straight along turret centerline on WINDUP
      if wind then
        lg.setColor(plMR, plMG, plMB, 0.92 * mobAlpha)
        lg.setLineWidth(0.055)
        drawDashedLine(1.50, 0, 2.55, 0, 0.20, 0.12)
        lg.setColor(plLR, plLG, plLB, 0.95 * mobAlpha)
        lg.setLineWidth(0.025)
        drawDashedLine(1.50, 0, 2.55, 0, 0.20, 0.12)
      end
    end

    lg.pop()
    lg.setLineWidth(1)

  elseif t == "FIRE_INCINERATOR" then
    -- Unified 1:1 with love-app/tools/skins/minibosses/fireIncinerator.mjs (360° nozzle + chimney/furnace FX!)
    local flash = (e.hitFlash or 0) > 0
    local recovery = (e.actionState == "RECOVERY")
    local enraged = e.enraged == true
    local firing = (e.isFlamethrowing == true) or strike
    local nozzleAim = (cast and e.windupAngle) or aim
    local pulse = 0.5 + 0.5 * sin(frameCount * 0.1745)
    local recoil = firing and (-0.08 - 0.04 * sin(frameCount * 0.55)) or (wind and -0.04 or 0)

    local irLR, irLG, irLB = flash and 1 or 0.306, flash and 1 or 0.337, flash and 1 or 0.380
    local irMR, irMG, irMB = flash and 0.92 or 0.153, flash and 0.95 or 0.176, flash and 1 or 0.212
    local irSR, irSG, irSB = flash and 0.80 or 0.063, flash and 0.90 or 0.078, flash and 1 or 0.102
    local brLR, brLG, brLB = flash and 1 or 0.878, flash and 1 or 0.706, flash and 1 or 0.392
    local brMR, brMG, brMB = flash and 0.95 or 0.620, flash and 0.97 or 0.435, flash and 1 or 0.173
    local fLR, fLG, fLB = enraged and 1.0 or 1.0, enraged and 0.878 or 0.965, enraged and 0.902 or 0.769
    local fMR, fMG, fMB = enraged and 1.0 or 1.0, enraged and 0.231 or 0.557, enraged and 0.322 or 0.122
    local fSR, fSG, fSB = enraged and 0.561 or 0.741, enraged and 0.039 or 0.169, enraged and 0.125 or 0.047

    -- Part A: Body-space live furnace core & chimney purge/smoke FX
    if not flash then
      lg.push()
      lg.translate(e.x, e.y)
      lg.scale(facing * R, R)

      if enraged then
        -- Glowing crimson overpressure fissures & furnace grate ember overlay on shared BODY chassis
        lg.setColor(fMR, fMG, fMB, 0.82 * mobAlpha)
        lg.setLineWidth(0.046)
        lg.line(-0.58, -0.36, -0.40, -0.14, -0.48, 0.14, -0.30, 0.34)
        lg.line(0.36, -0.72, 0.48, -0.48, 0.62, -0.30)
        lg.line(0.42, 0.18, 0.58, 0.34, 0.52, 0.56)
        lg.setColor(fLR, fLG, fLB, 0.9 * mobAlpha)
        lg.setLineWidth(0.018)
        lg.line(-0.58, -0.36, -0.40, -0.14, -0.48, 0.14, -0.30, 0.34)
        -- Crimson visor slit & furnace belly glow
        lg.setColor(fMR, fMG, fMB, 0.85 * mobAlpha)
        lg.setLineWidth(0.06)
        lg.line(0.06, -0.71, 0.36, -0.70)
        lg.setColor(fMR, fMG, fMB, 0.46 * mobAlpha)
        lg.rectangle("fill", -0.18, -0.22, 0.56, 0.46)
      end

      if recovery then
        -- Crisp inked cooling smoke puffs drifting from chimney collar
        local drift = sin(frameCount * 0.14) * 0.04
        lg.setColor(0.294, 0.322, 0.376, 0.92 * mobAlpha)
        lg.circle("fill", -0.62 + drift, -1.72, 0.14, 12)
        lg.circle("fill", -0.84 - drift, -1.86, 0.16, 12)
        lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
        lg.setLineWidth(0.034)
        lg.circle("line", -0.62 + drift, -1.72, 0.14, 12)
        lg.circle("line", -0.84 - drift, -1.86, 0.16, 12)
      elseif wind or firing or enraged then
        -- Rising 2-layer chimney purge flame
        local purgeBoost = (e.currentSkill == "STEAM_PURGE" and wind) and (0.20 + 0.34 * (e.castProgress or 0.5)) or 0
        local h = (wind and 0.42 or 0.32) + purgeBoost + pulse * 0.09
        lg.setColor(fSR, fSG, fSB, mobAlpha)
        lg.polygon("fill", -0.62, -1.56, -0.54, -1.56 - h * 0.72, -0.47, -1.56 - h, -0.38, -1.56 - h * 0.65, -0.32, -1.56)
        lg.setColor(fMR, fMG, fMB, mobAlpha)
        lg.polygon("fill", -0.56, -1.56, -0.47, -1.56 - h * 0.85, -0.38, -1.56)
        lg.setColor(fLR, fLG, fLB, mobAlpha)
        lg.polygon("fill", -0.52, -1.56, -0.47, -1.56 - h * 0.48, -0.42, -1.56)
      end

      lg.pop()
      lg.setLineWidth(1)
    end

    -- Part B: Rotating 360° forged bronze incinerator nozzle pivoted at (facing * 0.22 * R, 0.04 * R)
    local pivX = e.x + facing * 0.22 * R
    local pivY = e.y + 0.04 * R
    lg.push()
    lg.translate(pivX, pivY)
    lg.rotate(nozzleAim)
    lg.scale(R, R)

    -- 1. Ribbed iron barrel jacket + thermal vent slots
    lg.setColor(irLR, irLG, irLB, mobAlpha)
    lg.rectangle("fill", 0.10 + recoil, -0.18, 0.74, 0.18)
    lg.setColor(irMR, irMG, irMB, mobAlpha)
    lg.rectangle("fill", 0.10 + recoil, 0, 0.74, 0.18)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.046)
    lg.rectangle("line", 0.10 + recoil, -0.18, 0.74, 0.36)
    if not flash then
      for bIdx = 1, 2 do
        local bx = (bIdx == 1) and 0.22 or 0.62
        lg.setColor(brLR, brLG, brLB, mobAlpha)
        lg.rectangle("fill", bx + recoil, -0.20, 0.09, 0.20)
        lg.setColor(brMR, brMG, brMB, mobAlpha)
        lg.rectangle("fill", bx + recoil, 0, 0.09, 0.20)
        lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
        lg.setLineWidth(0.032)
        lg.rectangle("line", bx + recoil, -0.20, 0.09, 0.40)
      end
      if recovery then
        lg.setColor(0.110, 0.125, 0.157, mobAlpha)
      elseif wind or firing or enraged then
        lg.setColor(fMR, fMG, fMB, mobAlpha)
      else
        lg.setColor(0.561, 0.247, 0.094, mobAlpha)
      end
      lg.rectangle("fill", 0.36 + recoil, -0.065, 0.08, 0.13)
      lg.rectangle("fill", 0.48 + recoil, -0.065, 0.08, 0.13)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.022)
      lg.rectangle("line", 0.36 + recoil, -0.065, 0.08, 0.13)
      lg.rectangle("line", 0.48 + recoil, -0.065, 0.08, 0.13)
    end

    -- 2. Flared forged bronze incinerator cone
    lg.setColor(brLR, brLG, brLB, mobAlpha)
    lg.polygon("fill", 0.76 + recoil, -0.19, 1.14 + recoil, -0.31, 1.14 + recoil, 0, 0.76 + recoil, 0)
    lg.setColor(brMR, brMG, brMB, mobAlpha)
    lg.polygon("fill", 0.76 + recoil, 0, 1.14 + recoil, 0, 1.14 + recoil, 0.31, 0.76 + recoil, 0.19)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.048)
    lg.polygon("line", 0.76 + recoil, -0.19, 1.14 + recoil, -0.31, 1.14 + recoil, 0.31, 0.76 + recoil, 0.19)

    -- Soot-darkened muzzle ring
    lg.setColor(irLR, irLG, irLB, mobAlpha)
    lg.polygon("fill", 1.06 + recoil, -0.31, 1.16 + recoil, -0.29, 1.16 + recoil, 0, 1.06 + recoil, 0)
    lg.setColor(irSR, irSG, irSB, mobAlpha)
    lg.polygon("fill", 1.06 + recoil, 0, 1.16 + recoil, 0, 1.16 + recoil, 0.29, 1.06 + recoil, 0.31)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.042)
    lg.polygon("line", 1.06 + recoil, -0.31, 1.16 + recoil, -0.29, 1.16 + recoil, 0.29, 1.06 + recoil, 0.31)
    if not flash then
      if recovery then
        lg.setColor(0.035, 0.043, 0.059, mobAlpha)
      else
        lg.setColor(fMR, fMG, fMB, mobAlpha)
      end
      lg.setLineWidth(0.048)
      lg.line(1.14 + recoil, -0.20, 1.14 + recoil, 0.20)
    end

    -- 3. Swivel hub at (0, 0)
    lg.setColor(irLR, irLG, irLB, mobAlpha)
    lg.circle("fill", 0, 0, 0.21, 16)
    lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
    lg.setLineWidth(0.044)
    lg.circle("line", 0, 0, 0.21, 16)
    if not flash then
      lg.setColor(brLR, brLG, brLB, mobAlpha)
      lg.circle("fill", 0, 0, 0.095, 12)
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.03)
      lg.circle("line", 0, 0, 0.095, 12)
    end

    -- 4. Pilot flame / pre-ignition / 3-layer sculpted napalm jet straight from nozzle tip!
    if not flash and not recovery then
      local mx = 1.16 + recoil
      if firing then
        local osc = sin(frameCount * 0.55) * 0.16
        local jetLen = 1.35 + osc
        lg.setColor(fSR, fSG, fSB, 0.94 * mobAlpha)
        lg.polygon("fill", mx, -0.18, mx + 0.36, -0.44 - osc * 0.25, mx + jetLen, 0, mx + 0.36, 0.44 + osc * 0.25, mx, 0.18)
        lg.setColor(fMR, fMG, fMB, 0.97 * mobAlpha)
        lg.polygon("fill", mx, -0.12, mx + 0.28, -0.27, mx + jetLen * 0.78, 0, mx + 0.28, 0.27, mx, 0.12)
        lg.setColor(fLR, fLG, fLB, mobAlpha)
        lg.polygon("fill", mx, -0.07, mx + jetLen * 0.46, 0, mx, 0.07)
      elseif wind then
        local wLen = 0.46 + pulse * 0.08
        lg.setColor(fMR, fMG, fMB, mobAlpha)
        lg.polygon("fill", mx, -0.16, mx + wLen, 0, mx, 0.16)
        lg.setColor(fLR, fLG, fLB, mobAlpha)
        lg.polygon("fill", mx, -0.09, mx + wLen * 0.62, 0, mx, 0.09)
      else
        local pLen = 0.22 + pulse * 0.05
        lg.setColor(fMR, fMG, fMB, mobAlpha)
        lg.polygon("fill", mx, -0.10, mx + pLen, 0, mx, 0.10)
        lg.setColor(fLR, fLG, fLB, mobAlpha)
        lg.polygon("fill", mx, -0.05, mx + pLen * 0.62, 0, mx, 0.05)
      end
    end

    lg.pop()
    lg.setLineWidth(1)

  elseif t == "BLOOD_GARGOYLE" and not e.isStoneForm and cast and e.currentSkill == "BLOOD_VOLLEY" and (e.hitFlash or 0) <= 0 then
    local _, _, _, _, _, _, ar, ag, ab = getLivePalette(e, "#53677c", "#202d42", e.enraged and "#ff3d60" or "#eb2a4e")
    lg.push()
    lg.translate(e.x, e.y - (e.elevZ or 0))
    lg.rotate(aim)
    lg.scale(R, R)
    local prog = e.castProgress or 0.5
    if wind then
      local orbR = 0.14 + 0.14 * prog
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.ellipse("fill", 0.62, 0, orbR + 0.045, orbR + 0.045, 14)
      lg.setColor(ar, ag, ab, mobAlpha)
      lg.ellipse("fill", 0.62, 0, orbR, orbR, 14)
      local coreR = orbR * 0.52
      lg.setColor(1.0, 0.84, 0.86, mobAlpha)
      lg.polygon("fill", 0.62 - coreR * 0.8, 0, 0.62, -coreR, 0.62 + coreR * 0.8, 0, 0.62, coreR)
    else
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.polygon("fill", 0.44, -0.17, 1.06, 0, 0.44, 0.17, 0.34, 0)
      lg.setColor(ar, ag, ab, mobAlpha)
      lg.polygon("fill", 0.49, -0.115, 0.96, 0, 0.49, 0.115, 0.41, 0)
      lg.setColor(1.0, 0.84, 0.86, mobAlpha)
      lg.polygon("fill", 0.54, -0.055, 0.80, 0, 0.54, 0.055, 0.49, 0)
    end
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "VOID_PRECURSOR" and (cast or e.currentSkill == "VORTEX" or e.currentSkill == "EVENT_HORIZON") and (e.hitFlash or 0) <= 0 then
    local enraged = not not e.enraged
    local ar, ag, ab = hexToRgb(enraged and "#ff3658" or "#eb6bff")
    local cr, cg, cb = hexToRgb(enraged and "#ffdbe0" or "#8ee6ff")
    local pulse = 0.62 + 0.30 * sin(frameCount * 0.24)
    local sx = strike and 0.96 or (wind and 0.86 or 0.92)
    local sy = strike and -0.10 or (wind and -0.06 or -0.16)
    local ringR = (strike and 0.56 or (wind and (0.34 + 0.14 * (e.castProgress or 0.6)) or 0.38)) + 0.05 * sin(frameCount * 0.20)
    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(facing * R, R)
    -- Pulsing gravitational halo ring aligned to the miniature black hole above the open palm
    lg.setColor(ar, ag, ab, (strike and 0.80 or 0.68) * pulse * mobAlpha)
    lg.setLineWidth(strike and 0.044 or 0.036)
    lg.ellipse("line", sx, sy, ringR, ringR, 20)
    if wind then
      -- Discrete converging pull ticks signaling imminent Void Vortex
      lg.setColor(cr, cg, cb, 0.78 * pulse * mobAlpha)
      lg.setLineWidth(0.030)
      local d1 = ringR + 0.26
      local d2 = ringR + 0.06
      lg.line(sx + d1, sy, sx + d2, sy)
      lg.line(sx, sy - d1, sx, sy - d2)
      lg.line(sx, sy + d1, sx, sy + d2)
    elseif strike then
      -- Expanding event-horizon cross flare
      lg.setColor(cr, cg, cb, 0.74 * pulse * mobAlpha)
      lg.setLineWidth(0.032)
      local d = ringR + 0.24
      lg.line(sx + ringR * 0.72, sy, sx + d, sy)
      lg.line(sx, sy - ringR * 0.72, sx, sy - d)
      lg.line(sx, sy + ringR * 0.72, sx, sy + d)
    end
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "SIEGE_CAPTAIN" and strike and (e.hitFlash or 0) <= 0 then
    local enraged = not not e.enraged
    local _, _, _, _, _, _, ar, ag, ab = getLivePalette(e, "#7c122e", "#360717", enraged and "#ff3652" or "#f5b832")
    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(facing * R, R)
    lg.translate(0.04, -0.02)
    lg.rotate(-0.04)
    -- Crisp Neo-Arcane mortar shock arc & sharp muzzle flare synced to barrel mouth
    lg.setColor(ar, ag, ab, 0.72 * mobAlpha)
    lg.setLineWidth(0.055)
    lg.arc("line", "open", 1.00, 0, 0.42, -0.78, 0.78, 12)
    lg.setColor(1.0, enraged and 0.84 or 0.96, enraged and 0.88 or 0.78, 0.92 * mobAlpha)
    lg.polygon("fill", 0.98, -0.14, 1.48, 0, 0.98, 0.14)
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "HIGH_OCCULTIST" and cast and (e.hitFlash or 0) <= 0 then
    local enraged = not not e.enraged
    local ar, ag, ab = enraged and 1.0 or 0.878, enraged and 0.278 or 0.337, enraged and 0.341 or 0.992
    local lr, lgc, lb = enraged and 1.0 or 1.0, enraged and 0.839 or 0.831, enraged and 0.863 or 1.0
    local p = (frameCount * 0.12) % 1
    local spin = frameCount * 0.08
    local hover = wind and -0.06 or (sin(frameCount * 0.09) * 0.055)
    lg.push()
    lg.translate(e.x, e.y + hover * R)
    lg.scale(facing * R, R)
    -- Pulsing geometric gravity diamond & orbit around left singularity hand (-0.90, -0.74)
    local gx, gy = -0.90, -0.74
    local gr = (strike and 0.34 or 0.24) + 0.14 * p
    lg.setColor(ar, ag, ab, (0.86 - 0.50 * p) * mobAlpha)
    lg.setLineWidth(0.044)
    lg.push()
    lg.translate(gx, gy)
    lg.rotate(spin)
    lg.polygon("line", 0, -gr, gr, 0, 0, gr, -gr, 0)
    lg.pop()
    -- Pulsing prism cross at forward crozier crystal tip (1.26, 0.04)
    local cx, cy = 1.26, wind and -0.02 or 0.13
    local cr = (strike and 0.22 or 0.15) + 0.10 * sin(frameCount * 0.24)
    lg.setColor(lr, lgc, lb, (0.78 + 0.18 * sin(frameCount * 0.28)) * mobAlpha)
    lg.setLineWidth(0.036)
    lg.line(cx - cr, cy, cx + cr, cy)
    lg.line(cx, cy - cr * 1.15, cx, cy + cr * 1.15)
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "PHALANX_LEADER" and ((e.shieldBlockFlash or 0) > 0 or (wind and e.currentSkill ~= "SPEAR_THRUST")) then
    if (e.hitFlash or 0) <= 0 then
      local enraged = not not e.enraged
      local _, _, _, _, _, _, ar, ag, ab = getLivePalette(e, "#495b75", "#1d2738", enraged and "#ff334b" or "#f1c40f")
      local flashT = (e.shieldBlockFlash or 0) > 0 and min(1, e.shieldBlockFlash / 8) or 0.9
      local sdx = strike and 0.16 or (wind and -0.06 or (e.actionState == "RECOVERY" and 0.10 or 0))
      local sdy = e.actionState == "RECOVERY" and 0.22 or (wind and -0.02 or 0)
      local srot = e.actionState == "RECOVERY" and 0.24 or (strike and 0.06 or (wind and -0.05 or 0))
      lg.push()
      lg.translate(e.x, e.y)
      lg.scale(facing * R, R)
      lg.translate(sdx, sdy)
      lg.rotate(srot)
      -- Outer metallic rim flash hugging the dark-bronze tower shield bevel
      lg.setColor(ar, ag, ab, 0.88 * flashT * mobAlpha)
      lg.setLineWidth(0.11)
      lg.line(0.84, -0.78, 0.98, -0.60, 0.95, 0.62, 0.54, 0.96)
      -- Crisp white-hot inner edge
      lg.setColor(1.0, enraged and 0.84 or 0.96, enraged and 0.88 or 0.80, 0.95 * flashT * mobAlpha)
      lg.setLineWidth(0.048)
      lg.line(0.86, -0.72, 0.95, -0.56, 0.92, 0.58, 0.56, 0.90)
      lg.pop()
      lg.setLineWidth(1)
    end
    if (e.shieldBlockFlash or 0) > 0 then e.shieldBlockFlash = max(0, e.shieldBlockFlash - 1) end

  elseif t == "ZOMBIE_ALPHA" and cast and e.currentSkill == "HOWL" and (e.hitFlash or 0) <= 0 then
    local _, _, _, _, _, _, ar, ag, ab = getLivePalette(e, "#3c6348", "#193026", e.enraged and "#ff3b52" or "#5cf29a")
    local cp = e.castProgress or 0.5
    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(facing * R, R)
    lg.setColor(ar, ag, ab, 0.92 * mobAlpha)
    lg.setLineWidth(0.068)
    lg.arc("line", "open", 0.48, -0.26, 0.34 + 0.14 * cp, -0.62, 0.62, 16)
    lg.setColor(ar, ag, ab, 0.48 * mobAlpha)
    lg.setLineWidth(0.044)
    lg.arc("line", "open", 0.48, -0.26, 0.54 + 0.22 * cp, -0.68, 0.68, 18)
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "SEISMIC_SMASHER" and strike and (e.hitFlash or 0) <= 0 then
    local enraged = e.enraged == true
    local mMR, mMG, mMB = enraged and 1.0 or 1.0, enraged and 0.231 or 0.580, enraged and 0.322 or 0.122
    local mLR, mLG, mLB = enraged and 1.0 or 1.0, enraged and 0.859 or 0.957, enraged and 0.886 or 0.729
    local p = 0.5 + 0.5 * sin(frameCount * 0.45)
    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(facing * R, R)
    -- Concentric seismic shockwave arcs radiating from hammer impact crater (0.96, 0.94)
    lg.setColor(mMR, mMG, mMB, (0.78 - 0.18 * p) * mobAlpha)
    lg.setLineWidth(0.068)
    lg.arc("line", "open", 0.96, 0.94, 0.46 + 0.22 * p, -PI * 0.92, -PI * 0.08, 16)
    lg.setColor(mMR, mMG, mMB, (0.42 - 0.12 * p) * mobAlpha)
    lg.setLineWidth(0.042)
    lg.arc("line", "open", 0.96, 0.94, 0.76 + 0.26 * p, -PI * 0.88, -PI * 0.12, 18)
    -- Crisp pulsing hot fissure core along the crater floor
    lg.setColor(mLR, mLG, mLB, 0.94 * mobAlpha)
    lg.setLineWidth(0.036)
    lg.line(0.38, 0.98, 0.66, 0.90, 1.04, 0.98, 1.42, 0.90, 1.68, 0.98)
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "SPECTRAL_STALKER" and (strike or (wind and e.isStealthed)) and (e.hitFlash or 0) <= 0 then
    local acHex = e.enraged and "#ff3658" or "#22f2df"
    local ar, ag, ab = hexToRgb(acHex)
    local lr, lgc, lb = hexToRgb(e.enraged and "#ffd6dc" or "#ccfff8")
    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(facing * R, R)
    if strike then
      -- Outer trailing rift-wake arc complementing the baked kukri crescent (no doubled fill!)
      local pulse = 0.62 + 0.25 * sin(frameCount * 0.28)
      lg.setColor(ar, ag, ab, (e.enraged and 0.85 or 0.72) * pulse * mobAlpha)
      lg.setLineWidth(e.enraged and 0.052 or 0.042)
      lg.line(0.84, -1.04, 1.38, -0.72, 1.66, -0.14, 1.56, 0.44, 1.16, 0.86)
      lg.setColor(lr, lgc, lb, 0.78 * pulse * mobAlpha)
      lg.setLineWidth(0.022)
      lg.line(0.96, -0.96, 1.44, -0.64, 1.68, -0.12, 1.58, 0.38)
      if e.enraged then
        lg.setColor(ar, ag, ab, 0.70 * pulse * mobAlpha)
        lg.setLineWidth(0.034)
        lg.line(0.56, -1.26, 1.24, -1.02, 1.72, -0.44)
      end
    elseif wind and e.isStealthed then
      -- Discrete geometric rift-distortion chevrons signaling stealth dash windup
      local pulse = 0.55 + 0.35 * sin(frameCount * 0.24)
      lg.setColor(ar, ag, ab, 0.72 * pulse * mobAlpha)
      lg.setLineWidth(0.048)
      lg.line(-1.02, -0.34, -1.26, 0.0, -1.02, 0.34)
      lg.line(1.02, -0.34, 1.26, 0.0, 1.02, 0.34)
      lg.setColor(lr, lgc, lb, 0.62 * pulse * mobAlpha)
      lg.setLineWidth(0.024)
      lg.line(-0.84, -0.22, -1.02, 0.0, -0.84, 0.22)
      lg.line(0.84, -0.22, 1.02, 0.0, 0.84, 0.22)
    end
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "QUANTUM_SLICER" and strike and (e.hitFlash or 0) <= 0 then
    local enraged = not not e.enraged
    local ar, ag, ab = hexToRgb(enraged and "#ff3b5c" or "#ed65ff")
    local cr, cg, cb = hexToRgb(enraged and "#ffd8de" or "#81ecec")
    local pulse = 0.62 + 0.25 * sin(frameCount * 0.30)
    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(facing * R, R)
    -- Outer echoing dimensional X-cut trail complementing baked crossed arcs
    lg.setColor(ar, ag, ab, (enraged and 0.85 or 0.72) * pulse * mobAlpha)
    lg.setLineWidth(enraged and 0.048 or 0.038)
    lg.line(-1.42, -0.96, 0.0, -0.44, 1.48, 0.44)
    lg.setColor(cr, cg, cb, (enraged and 0.82 or 0.76) * pulse * mobAlpha)
    lg.setLineWidth(enraged and 0.042 or 0.034)
    lg.line(1.42, -0.98, 0.0, -0.44, -1.46, 0.46)
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "BROOD_MATRIARCH" and cast and e.currentSkill == "ACID_SPIT" and (e.hitFlash or 0) <= 0 then
    local _, _, _, _, _, _, ar, ag, ab = getLivePalette(e, "#008e91", "#003c45", e.enraged and "#ff3658" or "#3de0c4")
    lg.push()
    lg.translate(e.x, e.y)
    lg.rotate(aim)
    lg.scale(R, R)
    local prog = e.castProgress or 0.5
    if wind then
      local orbR = 0.14 + 0.11 * prog
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.ellipse("fill", 1.10, 0, orbR + 0.045, orbR + 0.045, 14)
      lg.setColor(ar, ag, ab, mobAlpha)
      lg.ellipse("fill", 1.10, 0, orbR, orbR, 14)
      lg.setColor(0.92, 1.0, 0.96, mobAlpha)
      lg.ellipse("fill", 1.07, -0.03, orbR * 0.42, orbR * 0.42, 10)
    else
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.polygon("fill", 0.96, -0.18, 1.62, 0, 0.96, 0.18, 0.84, 0)
      lg.setColor(ar, ag, ab, mobAlpha)
      lg.polygon("fill", 1.00, -0.12, 1.50, 0, 1.00, 0.12, 0.90, 0)
      lg.setColor(0.92, 1.0, 0.96, mobAlpha)
      lg.polygon("fill", 1.06, -0.055, 1.32, 0, 1.06, 0.055, 0.98, 0)
    end
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "MOBILE_HIVE" and cast and (e.hitFlash or 0) <= 0 then
    local _, _, _, _, _, _, ar, ag, ab = getLivePalette(e, "#16a085", "#06483e", e.enraged and "#ff2e50" or "#baff36")
    lg.push()
    lg.translate(e.x, e.y)
    lg.scale(facing * R, R)
    if e.currentSkill == "SMOG_CLOUD" then
      local pulse = 0.06 * sin((frameCount or 0) * 0.25)
      -- 3 organic inked toxic/crimson smog plumes under the lower gland
      local plumes = {
        { -0.22, 0.96 + pulse, 0.17 },
        {  0.04, 1.06 - pulse, 0.21 },
        {  0.26, 0.94 + pulse, 0.16 },
      }
      for _, pl in ipairs(plumes) do
        lg.setColor(INK_R, INK_G, INK_B, mobAlpha * 0.9)
        lg.ellipse("fill", pl[1], pl[2], pl[3] + 0.045, pl[3] * 0.85 + 0.04, 10)
      end
      for _, pl in ipairs(plumes) do
        lg.setColor(ar, ag, ab, mobAlpha * 0.85)
        lg.ellipse("fill", pl[1], pl[2], pl[3], pl[3] * 0.8, 10)
      end
    elseif strike then
      -- Inked double aerodynamic expulsion chevron ahead of the womb aperture
      lg.setColor(INK_R, INK_G, INK_B, mobAlpha)
      lg.setLineWidth(0.11)
      lg.line(1.06, -0.28, 1.34, 0, 1.06, 0.28)
      lg.setColor(ar, ag, ab, mobAlpha)
      lg.setLineWidth(0.058)
      lg.line(1.06, -0.28, 1.34, 0, 1.06, 0.28)
      lg.setColor(1.0, 0.96, 0.84, mobAlpha)
      lg.setLineWidth(0.032)
      lg.line(1.22, -0.18, 1.42, 0, 1.22, 0.18)
    end
    lg.pop()
    lg.setLineWidth(1)

  elseif t == "RUNIC_WARDEN" and cast and (e.hitFlash or 0) <= 0 then
    local enraged = not not e.enraged
    local ar, ag, ab = enraged and 1.0 or 0.180, enraged and 0.278 or 0.933, enraged and 0.341 or 1.0
    local lr, lgc, lb = enraged and 1.0 or 0.890, enraged and 0.839 or 1.0, enraged and 0.863 or 1.0
    local p = (frameCount * 0.10) % 1
    local breath = cos(frameCount * 0.09) * 0.045
    lg.push()
    lg.translate(e.x, e.y + breath * R)
    lg.scale(facing * R, R)
    -- Pulsing geometric protective shield-dome crest expanding from bastion core
    local s = (strike and 1.12 or 0.96) + 0.30 * p
    lg.setColor(ar, ag, ab, (0.84 - 0.54 * p) * mobAlpha)
    lg.setLineWidth(strike and 0.056 or 0.038)
    lg.polygon("line", -0.46 * s, -0.50 * s, 0.46 * s, -0.50 * s, 0.54 * s, 0.18 * s, 0, 0.54 * s, -0.54 * s, 0.18 * s)
    -- Crisp twin shoulder-pillar rune arcs
    local lift = wind and -0.18 or -0.04
    local spread = wind and 0.08 or -0.04
    lg.setColor(lr, lgc, lb, (0.76 + 0.18 * sin(frameCount * 0.24)) * mobAlpha)
    lg.setLineWidth(0.036)
    lg.line(-(1.22 + spread), -0.56 + lift, -(1.32 + spread), -0.18 + lift, -(1.24 + spread), 0.26 + lift)
    lg.line( (1.22 + spread), -0.56 + lift,  (1.32 + spread), -0.18 + lift,  (1.24 + spread), 0.26 + lift)
    lg.pop()
    lg.setLineWidth(1)
  end
end

local function resolveDyingFrame(de)
  local t = de.baseType or "ZOMBIE"
  if de.isMiniBoss then
    local tIdx = mbQuadIndex[t]
    local pose = (t == "BLOOD_GARGOYLE" and de.isStoneForm) and "STONE" or "CHASE"
    local pMap = tIdx and (tIdx[pose] or tIdx.CHASE)
    local f = (pMap and pMap[0]) or mbQuads["ZOMBIE_ALPHA:CHASE:0"]
    return f, f and ((f.page == 1) and mbImg1 or mbImg2) or nil
  end
  if t == "CURSED_CHEST" then
    local f = mobQuads["CURSED_CHEST:CHASE:0"] or mobQuads["CURSED_CHEST:SLEEP:0"]
    return f, f and ((f.page == 1) and mobImg1 or mobImg2) or nil
  end
  if t == "ZOMBIE" then
    local vIdx = mobQuadIndex.ZOMBIE
    local vTag = (de.variant or 0) % 4
    local varMap = vIdx and (vIdx["v" .. vTag] or vIdx.v0)
    local f = (varMap and varMap.CHASE and varMap.CHASE[0]) or mobQuads["ZOMBIE:v0:CHASE:0"]
    return f, f and ((f.page == 1) and mobImg1 or mobImg2) or nil
  end
  local tIdx = mobQuadIndex[t]
  local pMap = (t == "BASALT_GARGOYLE" and de.isStoneForm and tIdx and tIdx.STONE) or (tIdx and tIdx.CHASE)
  local f = (pMap and pMap[0]) or mobQuads["ZOMBIE:v0:CHASE:0"]
  return f, f and ((f.page == 1) and mobImg1 or mobImg2) or nil
end

local function drawEnemyDecorAndQueueBatch(e)
  if e.isBoss or e.isBossPlaceholder then return end
  local world = drawCtx.world
  local player = drawCtx.player
  local fc = drawCtx.fc
  local mobAlpha = drawCtx.mobAlpha
  local teleState = drawCtx.teleState
  local lg = love.graphics
  local er = e.radius or 14

  -- Exact enemyDecorators attack telegraph (suppressed during player death cinematic for clean framing)
  if not drawCtx.inDeathCine then
    enemyDecorators.drawEnemyAttackTelegraph(e, player, fc, mobAlpha, teleState)
  end

  -- Miniboss subtle ground elliptical threatGlyph
  local emergeAlpha = getEmergeAlpha(e)
  if e.isMiniBoss and emergeAlpha > 0.05 then
    enemyDecorators.drawThreatGlyph(e.x, e.y, er, e.enraged, mobAlpha * emergeAlpha)
  end

  -- Stalker subterranean ambush FX (curved dirt/sand trail, tremor mound, 600ms emerge, invincible lunge)
  local isStalker = (e.baseType == "STALKER")
  local stalkerHidden = false
  local stalkerScaleX, stalkerScaleY, stalkerOffX, stalkerOffY = 1, 1, 0, 0
  if isStalker then
    if (e.landingSplashTimer or 0) > 0 or e.leapState == "windup" or (e.emergeTimer or 0) > 0 or (e.isCharging and (e.chargeWindupTimer or 0) > 0) then
      enemyDecorators.drawCommonEnemyGroundDecorations(e, fc, mobAlpha)
    end
    drawStalkerSubterraneanFX(e, world, fc, mobAlpha)
    local st = e.stalkerState
    if not st then
      if e.dashState == "aim" then stalkerHidden = true end
    elseif st == "BURROW_SPAWN" or st == "TUNNEL_TELEGRAPH" or st == "TUNNEL_CHASE" then
      stalkerHidden = true
    elseif st == "EMERGE_WINDUP" then
      local wMax = max(1, e.stalkerWindupMax or 36)
      local p = min(1, max(0, 1 - (e.stalkerTimer or 0) / wMax))
      local sc = 0.35 + 0.72 * p
      stalkerScaleX, stalkerScaleY = sc, sc
      stalkerOffX = sin(fc * 1.6) * 2.2
      stalkerOffY = (1 - p) * 9
    elseif st == "LUNGE" then
      stalkerScaleX, stalkerScaleY = 1.24, 0.84
    elseif st == "BURROW_DOWN" then
      local sc = max(0.15, min(1, (e.stalkerTimer or 0) / max(1, e.stalkerBurrowDownMax or 24)))
      stalkerScaleX, stalkerScaleY = sc, sc
      stalkerOffY = (1 - sc) * 6
    end
    local scMul = e.scale or 1.0
    stalkerScaleX = stalkerScaleX * scMul
    stalkerScaleY = stalkerScaleY * scMul
    stalkerOffY = stalkerOffY * scMul
  end

  if not stalkerHidden then
    if not isStalker and ((e.emergeTimer or 0) > 0 or (not e.isMiniBoss and ((e.landingSplashTimer or 0) > 0 or e.leapState == "windup" or (e.isCharging and (e.chargeWindupTimer or 0) > 0)))) then
      enemyDecorators.drawCommonEnemyGroundDecorations(e, fc, mobAlpha)
    end

    -- Forge Pyreguard 115px flame cone indicator anchored to the rotating bronze nozzle pivot
    if e.baseType == "FORGE_PYREGUARD" and (e.flameState == "aim" or e.flameState == "firing") then
      local aim = e.flameAngle or e.aimAngle or (((e.facing or 1) < 0) and PI or 0)
      local aiming = e.flameState == "aim"
      local pivX = e.x + (e.facing or 1) * 0.14 * er
      local pivY = e.y - (aiming and 0.03 * er or 0)
      local tipX = pivX + cos(aim) * (1.18 * er)
      local tipY = pivY + sin(aim) * (1.18 * er)
      lg.setColor(1, 133 / 255, 31 / 255, (aiming and 0.16 or 0.38) * mobAlpha)
      lg.arc("fill", tipX, tipY, 115 - 1.18 * er, aim - 0.52, aim + 0.52, 20)
      if aiming then
        lg.setColor(1, 133 / 255, 31 / 255, 0.85 * mobAlpha)
        lg.setLineWidth(0.065 * er)
        lg.arc("line", tipX, tipY, 115 - 1.18 * er, aim - 0.52, aim + 0.52, 20)
        lg.setLineWidth(1)
      end
    end

    local skipBatch = (e.baseType == "VAMPIRE_GARGOYLE" or e.baseType == "MAGMA_SLAG")

    if not skipBatch then
      local isFlash = (e.hitFlash or 0) > 0
      local facing = e.facing or 1
      local rot = 0
      local xOff, yOff, kRot, stretchX, stretchY = enemyDecorators.computeKinematicDeformation(e, kragdorUlt.CFG)
      rot = kRot
      if isStalker then
        xOff = xOff + stalkerOffX
        yOff = yOff + stalkerOffY
        stretchX = stretchX * stalkerScaleX
        stretchY = stretchY * stalkerScaleY
      end
      if e.baseType == "BLOOD_GARGOYLE" and (e.elevZ or 0) > 0 then
        yOff = yOff - e.elevZ
      end
      if e.isCrawler then
        rot = e.moveAngle or e.leapAngle or e.dashAngle or e.aimAngle or (facing < 0 and PI or 0)
        facing = 1
      end

      if e.baseType == "SPLITTER_MINI" and (e.jumpZ or 0) > 0 then
        enemyDecorators.drawSplitterMiniJumpTrail(e, mobAlpha)
      end

      local entityAlpha = emergeAlpha * (e._deathAlpha or 1.0)
      if e.baseType == "MIRROR_BANSHEE" and e.isDecoy then
        entityAlpha = entityAlpha * (0.42 / 0.92)
      elseif e.baseType == "SPECTRAL_STALKER" and e.isStealthed then
        entityAlpha = entityAlpha * 0.42
      end

      if entityAlpha > 0.005 then
        if e.isMiniBoss then
          local useSplit = (e.baseType == "ARTILLERY_MECH" or e.baseType == "FIRE_INCINERATOR")
          local f = resolveMinibossFrame(e, fc, useSplit)
          local baseScale = (er / f.baseRadius) / f.scaleFactor
          local batch
          if f.page == 1 then
            batch = isFlash and mbBatch1Flash or mbBatch1
          else
            batch = isFlash and mbBatch2Flash or mbBatch2
          end
          batch:setColor(1, 1, 1, entityAlpha)
          batch:add(f.quad, e.x + xOff, e.y + yOff, rot, baseScale * facing * stretchX, baseScale * stretchY, f.ox, f.oy)
        else
          local useSplit = (e.baseType == "SHOOTER" or e.baseType == "NECRO" or e.baseType == "FORGE_PYREGUARD" or e.baseType == "SNIPER_CULTIST")
          local f = resolveMobFrame(e, fc, useSplit)
          local baseScale = (er / f.baseRadius) / f.scaleFactor
          local batch
          if f.page == 1 then
            batch = isFlash and mobBatch1Flash or mobBatch1
          else
            batch = isFlash and mobBatch2Flash or mobBatch2
          end
          batch:setColor(1, 1, 1, entityAlpha)
          batch:add(f.quad, e.x + xOff, e.y + yOff, rot, baseScale * facing * stretchX, baseScale * stretchY, f.ox, f.oy)
        end
      end
    end
  end
end

local function enemyNeedsLiveBody(e)
  if e.isBoss or e.isMiniBoss then return true end
  local t = e.baseType
  if t == "VAMPIRE_GARGOYLE" or t == "MAGMA_SLAG"
    or t == "FORGE_PYREGUARD" or t == "SHOOTER" or t == "NECRO"
    or t == "CURSED_CHEST" or t == "EXPLODER" then
    return true
  end
  if t == "SHIELDED" or t == "DULLAHAN_VANGUARD" then
    return (e.shieldBlockFlash or 0) > 0
  end
  if t == "GOLEM" then
    return (1 - (e.hp or 1) / max(1, e.maxHp or 1)) > 0.45
      or e.combatState == "WINDUP" or e.combatState == "STRIKE"
  end
  if t == "TOLL_BELLRINGER" then
    return (e.combatState == "WINDUP") or ((e.rangedCastTimer or 0) > 0) or ((e.bellTimer or 0) > 0)
  end
  if t == "RUNE_SCRIBE" or t == "MIRROR_BANSHEE" then
    return (e.combatState == "WINDUP") or ((e.rangedCastTimer or 0) > 0)
  end
  if t == "VOID_SCAVENGER" then
    return (e.eatenGemsCount or 0) > 0 or e.combatState == "WINDUP"
  end
  return false
end

local function drawEnemyLiveBody(e)
  local world = drawCtx.world
  local player = drawCtx.player
  local fc = drawCtx.fc
  local mobAlpha = drawCtx.mobAlpha
  if e.isBoss then
    local bossFc = (e.actionState == "SPAWN_INTRO" and e.introAnimFrame) or fc
    bossRegistry.drawBoss(e, bossFc, world)
    return
  end
  local emergeAlpha = getEmergeAlpha(e)
  local deathMul = e._deathAlpha or 1.0
  if emergeAlpha > 0.05 and deathMul > 0.005 then
    local liveAlpha = mobAlpha * emergeAlpha * deathMul
    if e.isMiniBoss then
      drawMinibossLiveLayer(e, fc, liveAlpha)
    elseif e.baseType == "VAMPIRE_GARGOYLE" then
      vampireGargoyleRenderer.draw(e, fc, liveAlpha)
    elseif e.baseType == "MAGMA_SLAG" then
      magmaSlagRenderer.draw(e, fc, liveAlpha)
    elseif not (e.baseType == "STALKER" and e.dashState == "aim") then
      drawCommonLiveLayer(e, player, fc, liveAlpha)
    end
  end
end

local function drawAllStatusOverlaysPass(visibleList, fc, mobAlpha, inDeathCine)
  if inDeathCine or #visibleList == 0 then return end
  enemyDecorators.beginStatusBatch()
  for i = 1, #visibleList do
    local e = visibleList[i]
    if not e.isBoss then
      local emergeAlpha = getEmergeAlpha(e)
      local deathMul = e._deathAlpha or 1.0
      if emergeAlpha > 0.05 and deathMul > 0.005 then
        local liveAlpha = mobAlpha * emergeAlpha * deathMul
        enemyDecorators.drawEnemyStatusOverlays(e, fc, liveAlpha)
        if e.isMiniBoss and not e.isBossPlaceholder then
          enemyDecorators.drawMiniBossHpOverlay(e, liveAlpha)
        end
      end
    end
  end
  enemyDecorators.flushStatusBatch()
end

local function flushQueuedBatches(liveCount)
  local lg = love.graphics
  local mobAlpha = drawCtx.mobAlpha
  lg.setShader()
  lg.setColor(1, 1, 1, mobAlpha)
  if mobBatch1:getCount() > 0 then lg.draw(mobBatch1); mobBatch1:clear() end
  if mobBatch2:getCount() > 0 then lg.draw(mobBatch2); mobBatch2:clear() end
  if mbBatch1:getCount() > 0 then lg.draw(mbBatch1); mbBatch1:clear() end
  if mbBatch2:getCount() > 0 then lg.draw(mbBatch2); mbBatch2:clear() end
  if mobBatch1Flash:getCount() + mobBatch2Flash:getCount() + mbBatch1Flash:getCount() + mbBatch2Flash:getCount() > 0 then
    lg.setShader(hitFlashShader)
    hitFlashShader:send("u_flash", 1.0)
    lg.setColor(1, 1, 1, mobAlpha)
    if mobBatch1Flash:getCount() > 0 then lg.draw(mobBatch1Flash); mobBatch1Flash:clear() end
    if mobBatch2Flash:getCount() > 0 then lg.draw(mobBatch2Flash); mobBatch2Flash:clear() end
    if mbBatch1Flash:getCount() > 0 then lg.draw(mbBatch1Flash); mbBatch1Flash:clear() end
    if mbBatch2Flash:getCount() > 0 then lg.draw(mbBatch2Flash); mbBatch2Flash:clear() end
    lg.setShader()
  end
  if liveCount and liveCount > 0 then
    for li = 1, liveCount do
      drawEnemyLiveBody(inlineLiveScratch[li])
      inlineLiveScratch[li] = nil
    end
    lg.setShader()
  end
  lg.setColor(1, 1, 1, 1)
end

function M.draw(world, player, cam, frameCount, interleaveOpts)
  if not initialized then M.init() end
  if not world then return end
  local mobAlpha = deathAnimation.getMobFadeAlpha(world)
  if mobAlpha <= 0.001 and not interleaveOpts then return end
  local inDeathCine = deathAnimation.isActive(world) or (world.isGameOver == true)
  local lg = love.graphics
  local fc = frameCount or 0
  local enemies = (mobAlpha > 0.001) and (world.enemies or {}) or {}

  local pad = 160
  local minX = (cam and cam.x or ((player and player.x or 0) - 640)) - pad
  local maxX = minX + (cam and cam.camViewW or 1280) + pad * 2
  local minY = (cam and cam.y or ((player and player.y or 0) - 360)) - pad
  local maxY = minY + (cam and cam.camViewH or 720) + pad * 2

  mobBatch1:clear()
  mobBatch1Flash:clear()
  mobBatch2:clear()
  mobBatch2Flash:clear()
  mbBatch1:clear()
  mbBatch1Flash:clear()
  mbBatch2:clear()
  mbBatch2Flash:clear()

  local qCfg = graphicsQuality.config()
  local visibleList = visibleScratch
  for vi = #visibleList, 1, -1 do visibleList[vi] = nil end
  teleStateScratch.count = 0
  teleStateScratch.max = qCfg.maxTelegraphs or MAX_TELEGRAPH_RENDERS_PER_FRAME
  drawCtx.world = world
  drawCtx.player = player
  drawCtx.fc = fc
  drawCtx.mobAlpha = mobAlpha
  drawCtx.inDeathCine = inDeathCine
  drawCtx.teleState = teleStateScratch

  -- Pass 1A: Gather visible entities & batch grounded contact shadows (1 GPU draw call)
  local drawShadows = graphicsQuality.isMobShadowsEnabled()
  local useSil = drawShadows and (graphicsQuality.getShadowMode() == "silhouette") and worldPipeline.hasGroundShadowsPass()
  shadowBatch:clear()
  for i = 1, #enemies do
    local e = enemies[i]
    if e and not e.dead and (e.hp > 0 or (e.isBoss and (e.isFinalBoss or e.bossId == 1 or e.bossId == 2 or e.bossId == 3 or e.bossId == 5) and e.actionState == "DEATH_COLLAPSE")) then
      if e.isBoss then
        visibleList[#visibleList + 1] = e
      elseif not e.isBossSubTarget and (e._deathAlpha or 1.0) > 0.005 and e.x >= minX and e.x <= maxX and e.y >= minY and e.y <= maxY then
        visibleList[#visibleList + 1] = e
        if drawShadows then
          local hideStalkerShadow = (e.baseType == "STALKER")
            and (e.stalkerState == "BURROW_SPAWN" or e.stalkerState == "TUNNEL_TELEGRAPH" or e.stalkerState == "TUNNEL_CHASE" or e.dashState == "aim")
          if not hideStalkerShadow then
            local er = (e.radius or 14) * ((e.baseType == "STALKER") and (e.scale or 1.0) or 1.0)
            local isFlying = (e.baseType == "BAT" or e.baseType == "NECRO" or e.baseType == "VAMPIRE_GARGOYLE")
            local jumpAlt = max(0, (e.jumpZ or 0) + (((e.baseType == "BLOOD_GARGOYLE" or e.baseType == "VAMPIRE_GARGOYLE") and (e.elevZ or 0) > 0) and e.elevZ or 0))
            local skipAirAo = useSil and (isFlying or (e.elevZ or 0) > 2 or (e.jumpZ or 0) > 2)
            if not skipAirAo then
              local shadowBob = (e.baseType == "BAT") and (sin(fc * 0.42) * 1.2) or 0
              local shadowR = (e.baseType == "ZOMBIE") and (er * 1.38) or er
              local shadowY = e.y + shadowR * (isFlying and 0.95 or (e.baseType == "MAIDEN_THORNS" and 1.28 or 0.8)) + shadowBob
              local altRatio = min(1, jumpAlt / 28)
              local shadowScale = max(0.45, 1 - altRatio * 0.38)
              local shadowRx = max(2.2, (shadowR * (isFlying and 0.7 or 0.85) - shadowBob * 0.5) * shadowScale)
              local shadowRy = shadowRx * 0.38
              if useSil then
                shadowRx = shadowRx * 0.62
                shadowRy = shadowRy * 0.56
              end
              shadowBatch:setColor(1, 1, 1, e._deathAlpha or 1.0)
              shadowBatch:add(e.x, shadowY, 0, shadowRx / 30, shadowRy / 14, 32, 16)
            end
          end
        end
      end
    end
  end
  if shadowBatch:getCount() > 0 then
    lg.setColor(0, 0, 0, (useSil and 0.20 or 0.32) * mobAlpha)
    lg.draw(shadowBatch)
  end

  -- Pass 1B: Render procedural dying enemies BELOW live enemies (renderer.js:1216)
  local dying = world.dyingEnemies or {}
  if #dying > 0 then
    local vLeft = (cam and cam.x) or minX
    local vTop = (cam and cam.y) or minY
    local vRight = vLeft + ((cam and cam.camViewW) or 1280)
    local vBottom = vTop + ((cam and cam.camViewH) or 720)
    local prevShader = nil
    -- Pass 1B-i: Batch all death residues below corpses in 1 premultiplied draw call
    enemyDeaths.beginDeathResidueBatch()
    for i = 1, #dying do
      local de = dying[i]
      if de and not de.banishMode then
        local er = de.radius or 14
        local margin = er * 6 + (de.deathJumpZ or 0) + 32
        if de.x + margin >= vLeft and de.x - margin <= vRight and de.y + margin >= vTop and de.y - margin <= vBottom then
          local t = enemyDeaths.getProgress(de)
          enemyDeaths.drawDeathResidue(de, t, mobAlpha)
        end
      end
    end
    enemyDeaths.flushDeathResidueBatch()
    -- Pass 1B-ii: Dying corpses
    for i = 1, #dying do
      local de = dying[i]
      if de then
        local er = de.radius or 14
        local margin = er * 6 + (de.deathJumpZ or 0) + 32
        if de.x + margin >= vLeft and de.x - margin <= vRight and de.y + margin >= vTop and de.y - margin <= vBottom then
          if de.banishMode then
            if prevShader ~= nil then
              lg.setShader()
              prevShader = nil
            end
            local maxT = max(1, de.maxTimer or 48)
            local u = 1 - max(0, min(1, (de.timer or 0) / maxT))
            local fadeOut = (1 - u) * (1 - u)
            local wispEnv = sin(u * PI)
            local floatY = u * 16
            local sx = 1 - u * 0.22
            local sy = 1 + u * 0.18
            local seed = de.seed or (i * 1.73)

            -- 1. Shrinking ground shadow + subtle ritual unravel ring
            lg.setColor(0.04, 0.02, 0.05, 0.18 * fadeOut * mobAlpha)
            lg.ellipse("fill", de.x, de.y + er * 0.75, er * (0.72 - u * 0.32), er * 0.22)
            if wispEnv > 0.02 then
              lg.setLineWidth(1.1)
              if de.banishCrimson then
                lg.setColor(0.78, 0.10, 0.22, 0.30 * wispEnv * mobAlpha)
              else
                lg.setColor(0.52, 0.44, 0.74, 0.26 * wispEnv * mobAlpha)
              end
              lg.ellipse("line", de.x, de.y + er * 0.72, er * (0.62 + u * 0.55), er * (0.20 + u * 0.14))
            end

            -- 2. Readable mob silhouette darkening into crimson-obsidian ash
            local f, img = resolveDyingFrame(de)
            if f and img and fadeOut > 0.01 then
              local facing = de.facing or 1
              lg.push()
              lg.translate(de.x, de.y - floatY)
              lg.scale(facing * sx, sy)
              if de.banishCrimson then
                lg.setColor(0.55 + 0.25 * (1 - u), 0.18 * (1 - u), 0.24 * (1 - u), fadeOut * 0.84 * mobAlpha)
              else
                lg.setColor(0.62, 0.58, 0.78, fadeOut * 0.80 * mobAlpha)
              end
              local baseScale = (er / f.baseRadius) / f.scaleFactor
              lg.draw(img, f.quad, 0, 0, 0, baseScale, baseScale, f.ox, f.oy)
              lg.pop()
            end

            -- 3. Slender vertical vapor wisps + fine rising embers (zero-GC, zero-triangulate)
            if wispEnv > 0.01 then
              lg.setLineWidth(1.0)
              for k = 1, 3 do
                local offX = (k - 2) * er * 0.36 + sin(seed + k * 2.1 + u * 4.5) * er * 0.16
                local rise = floatY * (0.55 + k * 0.35) + er * (0.12 + k * 0.18)
                local wrx = max(1.6, er * (0.14 + 0.04 * (k % 2)) * (1.0 - u * 0.35))
                local wry = max(3.5, er * (0.40 + 0.14 * (k % 2)) * (0.72 + u * 0.48))
                if de.banishCrimson then
                  lg.setColor(0.18, 0.02, 0.06, 0.24 * wispEnv * mobAlpha)
                  lg.ellipse("fill", de.x + offX, de.y - rise, wrx, wry)
                  lg.setColor(0.85, 0.10, 0.24, 0.32 * wispEnv * mobAlpha)
                else
                  lg.setColor(0.24, 0.18, 0.36, 0.22 * wispEnv * mobAlpha)
                  lg.ellipse("fill", de.x + offX, de.y - rise, wrx, wry)
                  lg.setColor(0.66, 0.58, 0.88, 0.28 * wispEnv * mobAlpha)
                end
                lg.line(de.x + offX, de.y - rise * 0.45, de.x + offX * 1.15, de.y - rise - wry * 0.75)
              end
              for k = 1, 2 do
                local mx = de.x + ((k == 1) and -1 or 1) * er * 0.34 + sin(seed * 1.9 + k * 3.1 + u * 6.0) * 4
                local my = de.y - floatY * (0.9 + k * 0.55) - er * (0.35 + k * 0.22)
                if de.banishCrimson then
                  lg.setColor(0.98, 0.22, 0.34, 0.55 * wispEnv * mobAlpha)
                else
                  lg.setColor(0.76, 0.68, 0.96, 0.48 * wispEnv * mobAlpha)
                end
                lg.circle("fill", mx, my, max(0.5, 1.45 - u * 0.55))
              end
            end
            lg.setLineWidth(1)
            lg.setColor(1, 1, 1, 1)
          else
            local t = enemyDeaths.getProgress(de)

            if de.baseType == "VAMPIRE_GARGOYLE" then
              if prevShader ~= nil then
                lg.setShader()
                prevShader = nil
              end
              vampireGargoyleRenderer.drawDying(de, t, mobAlpha)
            elseif de.baseType == "MAGMA_SLAG" then
              if prevShader ~= nil then
                lg.setShader()
                prevShader = nil
              end
              magmaSlagRenderer.drawDying(de, t, mobAlpha)
            else
              local f, img = resolveDyingFrame(de)
              if f and img then
                local bodyFade = max(0, 1 - max(0, (t - 0.75) / 0.25))
                local jumpFade = max(0, 1 - t / 0.35)
                local facing = de.facing or 1
                lg.push()
                lg.translate(de.x, de.y - (de.deathJumpZ or 0) * jumpFade)
                lg.scale(facing, 1)
                if de.rot and de.rot ~= 0 then lg.rotate(de.rot) end

                if de.isMiniBoss then
                  enemyDecorators.drawDyingThreatGlyph(0, 0, er, t, bodyFade * mobAlpha)
                end

                if de.isCrawler then
                  lg.scale(facing, 1)
                  lg.rotate(de.moveAngle or de.leapAngle or de.dashAngle or de.aimAngle or (facing < 0 and PI or 0))
                end

                local collapseAlpha, useFlash = enemyDeaths.applyCollapseTransform(de, t)
                local finalAlpha = bodyFade * collapseAlpha * mobAlpha
                if finalAlpha > 0.005 then
                  if useFlash and prevShader ~= hitFlashShader then
                    lg.setShader(hitFlashShader)
                    hitFlashShader:send("u_flash", 1.0)
                    prevShader = hitFlashShader
                  elseif not useFlash and prevShader ~= nil then
                    lg.setShader()
                    prevShader = nil
                  end
                  lg.setColor(1, 1, 1, finalAlpha)
                  local baseScale = (er / f.baseRadius) / f.scaleFactor
                  lg.draw(img, f.quad, 0, 0, 0, baseScale, baseScale, f.ox, f.oy)
                end
                lg.pop()
              end
            end
          end
        end
      end
    end
    if prevShader ~= nil then lg.setShader() end
  end

  local theme = (interleaveOpts and interleaveOpts.theme) or world.arenaTheme
  local structAlpha = (interleaveOpts and interleaveOpts.structAlpha) or 1.0
  local structs, structCount = nil, 0
  local hasStructures = (interleaveOpts ~= nil) and (structAlpha > 0.005) and arenaObstacles.isThemeEnabled(theme)
  if hasStructures then
    structureRenderer.beginFrame()
    structs, structCount = arenaObstacles.getVisibleStructures(theme, cam)
    if structCount <= 0 then
      hasStructures = false
    end
  end
  local boss5 = findActiveBoss5(world, visibleList)
  if boss5 and boss5.eggShells then
    vg.reset()
    apophisPropsRenderer.drawEggShells(boss5, fc, mobAlpha)
    vg.reset()
    lg.setColor(1, 1, 1, 1)
  end
  local boss2 = findActiveBoss2(world, visibleList)
  local useInterleave = (interleaveOpts ~= nil) and (hasStructures or interleaveOpts.playerOnly == true)

  if useInterleave then
    if boss2 then
      vg.reset()
      vg.setAlpha(mobAlpha)
      vg.push()
      vg.translate(boss2.x or 0, boss2.y or 0)
      abyssalMonolithWorldFx.drawMeltTrail(boss2, fc)
      vg.pop()
      abyssalMonolithPropsRenderer.drawThermalVents(boss2, fc, mobAlpha)
      vg.push()
      vg.translate(boss2.x or 0, boss2.y or 0)
      abyssalMonolithWorldFx.drawTelegraphsAndZones(boss2, fc)
      abyssalMonolithWorldFx.drawTectonicCharge(boss2, fc)
      vg.pop()
      abyssalMonolithPropsRenderer.drawPillarRemains(boss2, fc, mobAlpha)
      abyssalMonolithPropsRenderer.drawPendingPillars(boss2, fc, boss2.isEnraged, boss2.isPhase3, mobAlpha)
      abyssalMonolithPropsRenderer.drawPillarResonanceRings(boss2, fc, mobAlpha)
      vg.reset()
      lg.setColor(1, 1, 1, 1)
    end
    -- Pass 1C..4 Interleaved 2.5D Y-Sort: Player + ALL Mobs + Structures + Apophis/Monolith Props sorted by ground baseY
    -- Flying mobs and high airborne eggs sort at 1e9 so they render cleanly ABOVE trees, tombs & grounded units!
    local total = 0
    for i = 1, structCount do
      local s = structs[i]
      total = total + 1
      local slot = interleaveScratch[total]
      if not slot then slot = {}; interleaveScratch[total] = slot end
      slot.kind = 1 -- structure
      slot.sortY = s.baseY
      slot.tie = i
      slot.ref = s
    end
    for i = 1, #visibleList do
      local e = visibleList[i]
      total = total + 1
      local slot = interleaveScratch[total]
      if not slot then slot = {}; interleaveScratch[total] = slot end
      slot.kind = 2 -- enemy
      if e.isBoss and e.bossId == 5 then
        slot.sortY = apophisRenderer.getSortY(e, player)
      elseif e.isBoss and e.bossId == 2 then
        slot.sortY = (e.y or 0) + 52
      elseif FLYING_SORT_TYPES[e.baseType] or (e.leapState == "jumping") then
        slot.sortY = 1e9
      else
        slot.sortY = (e.y or 0) + (e.radius or 14) * 0.45
      end
      slot.tie = 100000 + i
      slot.ref = e
    end
    if boss2 and boss2.pillars and #boss2.pillars > 0 then
      local pillars = boss2.pillars
      for pi = 1, #pillars do
        local pil = pillars[pi]
        if pil then
          total = total + 1
          local slot = interleaveScratch[total]
          if not slot then slot = {}; interleaveScratch[total] = slot end
          slot.kind = 6 -- Monolith destructible basalt pillar
          slot.sortY = (pil.y or 0) + 12
          slot.tie = 155000 + pi
          slot.ref = pil
          slot.boss = boss2
        end
      end
    end
    if boss5 then
      local outcrops = boss5.outcrops
      if outcrops and #outcrops > 0 then
        for oi = 1, #outcrops do
          local oc = outcrops[oi]
          if oc and not oc.dead then
            total = total + 1
            local slot = interleaveScratch[total]
            if not slot then slot = {}; interleaveScratch[total] = slot end
            slot.kind = 4 -- Apophis sandstone outcrop
            slot.sortY = (oc.y or 0) + 8
            slot.tie = 150000 + oi
            slot.ref = oc
          end
        end
      end
      local eggs = boss5.activeEggs
      if eggs and #eggs > 0 then
        for ei = 1, #eggs do
          local egg = eggs[ei]
          if egg and not egg.dead and not egg.eggResolved then
            total = total + 1
            local slot = interleaveScratch[total]
            if not slot then slot = {}; interleaveScratch[total] = slot end
            slot.kind = 5 -- Apophis chitinous egg
            slot.sortY = ((egg.z or 0) > 28) and 1e9 or ((egg.y or 0) + 6)
            slot.tie = 160000 + ei
            slot.ref = egg
          end
        end
      end
    end
    if player and interleaveOpts.drawPlayerFn then
      total = total + 1
      local slot = interleaveScratch[total]
      if not slot then slot = {}; interleaveScratch[total] = slot end
      slot.kind = 3 -- player
      slot.sortY = interleaveOpts.playerSortY or ((player.y or 0) + (player.radius or 14) * 0.55)
      slot.tie = 200000
      slot.ref = player
    end
    for i = total + 1, #interleaveScratch do interleaveScratch[i] = nil end
    if total > 1 then table.sort(interleaveScratch, sortDrawItems) end

    if boss2 then boss2._worldInterleaved = true end
    local queuedN = 0
    local liveBodyN = 0
    local qHasBoss = false
    local uMinX, uMaxX, uMinY, uMaxY = 1e9, -1e9, 1e9, -1e9
    for i = 1, total do
      local item = interleaveScratch[i]
      if item.kind == 2 then
        local e = item.ref
        drawEnemyDecorAndQueueBatch(e)
        if enemyNeedsLiveBody(e) then
          liveBodyN = liveBodyN + 1
          inlineLiveScratch[liveBodyN] = e
        end
        queuedN = queuedN + 1
        if e.isBoss then
          qHasBoss = true
        else
          local er = e.radius or 14
          local padX = e.isMiniBoss and (er * 1.8 + 18) or (er * 1.45 + 6)
          local padTop = e.isMiniBoss and (er * 2.2 + 24) or (er * 1.9 + 10)
          local padBot = e.isMiniBoss and (er * 1.2 + 12) or (er * 1.05 + 6)
          local ex0 = e.x - padX
          local ex1 = e.x + padX
          local ey0 = e.y - padTop
          local ey1 = e.y + padBot
          qMinX[queuedN], qMaxX[queuedN], qMinY[queuedN], qMaxY[queuedN] = ex0, ex1, ey0, ey1
          if ex0 < uMinX then uMinX = ex0 end
          if ex1 > uMaxX then uMaxX = ex1 end
          if ey0 < uMinY then uMinY = ey0 end
          if ey1 > uMaxY then uMaxY = ey1 end
        end
      elseif item.kind == 1 then
        local s = item.ref
        if queuedN > 0 then
          local needFlush = qHasBoss
          if not needFlush then
            local sMinX, sMinY, sMaxX, sMaxY = structureRenderer.getSpriteBounds(s, theme)
            if sMaxX >= uMinX and sMinX <= uMaxX and sMaxY >= uMinY and sMinY <= uMaxY then
              for k = 1, queuedN do
                if sMaxX >= qMinX[k] and sMinX <= qMaxX[k] and sMaxY >= qMinY[k] and sMinY <= qMaxY[k] then
                  needFlush = true
                  break
                end
              end
            end
          end
          if needFlush then
            flushQueuedBatches(liveBodyN)
            queuedN = 0
            liveBodyN = 0
            qHasBoss = false
            uMinX, uMaxX, uMinY, uMaxY = 1e9, -1e9, 1e9, -1e9
          end
        end
        structureRenderer.drawStructure(s, theme, structAlpha)
      elseif item.kind == 4 then
        if queuedN > 0 then
          flushQueuedBatches(liveBodyN)
          queuedN = 0
          liveBodyN = 0
          qHasBoss = false
          uMinX, uMaxX, uMinY, uMaxY = 1e9, -1e9, 1e9, -1e9
        end
        vg.reset()
        apophisPropsRenderer.drawOutcrop(item.ref, fc, mobAlpha)
        vg.reset()
        lg.setColor(1, 1, 1, 1)
      elseif item.kind == 5 then
        if queuedN > 0 then
          flushQueuedBatches(liveBodyN)
          queuedN = 0
          liveBodyN = 0
          qHasBoss = false
          uMinX, uMaxX, uMinY, uMaxY = 1e9, -1e9, 1e9, -1e9
        end
        vg.reset()
        apophisPropsRenderer.drawEgg(item.ref, fc, mobAlpha)
        vg.reset()
        lg.setColor(1, 1, 1, 1)
      elseif item.kind == 6 then
        if queuedN > 0 then
          flushQueuedBatches(liveBodyN)
          queuedN = 0
          liveBodyN = 0
          qHasBoss = false
          uMinX, uMaxX, uMinY, uMaxY = 1e9, -1e9, 1e9, -1e9
        end
        vg.reset()
        abyssalMonolithPropsRenderer.drawBasaltPillar(item.ref, item.boss, fc, item.boss.isEnraged, item.boss.isPhase3, mobAlpha)
        vg.reset()
        lg.setColor(1, 1, 1, 1)
      else
        if queuedN > 0 then
          flushQueuedBatches(liveBodyN)
          queuedN = 0
          liveBodyN = 0
          qHasBoss = false
          uMinX, uMaxX, uMinY, uMaxY = 1e9, -1e9, 1e9, -1e9
        end
        interleaveOpts.drawPlayerFn()
      end
    end
    if queuedN > 0 then
      flushQueuedBatches(liveBodyN)
    end
    if boss2 then boss2._worldInterleaved = nil end
    drawAllStatusOverlaysPass(visibleList, fc, mobAlpha, inDeathCine)
    lg.setColor(1, 1, 1, 1)
    return
  end

  -- Fast single-flush path (Boss arenas / no visible structures)
  for i = 1, #visibleList do
    drawEnemyDecorAndQueueBatch(visibleList[i])
  end

  -- Pass 2: Draw normal SpriteBatches (NO shader switch between them!)
  lg.setShader()
  lg.setColor(1, 1, 1, mobAlpha)
  lg.draw(mobBatch1)
  lg.draw(mobBatch2)
  lg.draw(mbBatch1)
  lg.draw(mbBatch2)

  -- Pass 3: Single hitflash shader switch for ALL flashing enemies
  if mobBatch1Flash:getCount() + mobBatch2Flash:getCount() + mbBatch1Flash:getCount() + mbBatch2Flash:getCount() > 0 then
    lg.setShader(hitFlashShader)
    hitFlashShader:send("u_flash", 1.0)
    lg.setColor(1, 1, 1, mobAlpha)
    lg.draw(mobBatch1Flash)
    lg.draw(mobBatch2Flash)
    lg.draw(mbBatch1Flash)
    lg.draw(mbBatch2Flash)
    lg.setShader()
  end

  -- Pass 4: Procedural Bosses + Live Entity Body Layers
  for i = 1, #visibleList do
    local e = visibleList[i]
    if enemyNeedsLiveBody(e) then
      drawEnemyLiveBody(e)
    end
  end

  -- Pass 5: Batched status icons, crowns, alert bars & Miniboss HUD
  drawAllStatusOverlaysPass(visibleList, fc, mobAlpha, inDeathCine)

  if boss5 and ((boss5.outcrops and #boss5.outcrops > 0) or (boss5.activeEggs and #boss5.activeEggs > 0)) then
    vg.reset()
    if boss5.outcrops and #boss5.outcrops > 0 then
      apophisPropsRenderer.drawOutcrops(boss5, fc, mobAlpha)
    end
    if boss5.activeEggs and #boss5.activeEggs > 0 then
      apophisPropsRenderer.drawEggs(boss5, fc, mobAlpha)
    end
    vg.reset()
  end

  lg.setColor(1, 1, 1, 1)
end

-- Inspection sheet rendering all 25 common mobs + all 16 minibosses cleanly side-by-side
function M.drawAtlasInspectionSheet(screenW, screenH, frameCount)
  if not initialized then M.init() end
  local lg = love.graphics

  lg.setColor(0.05, 0.05, 0.08, 1)
  lg.rectangle("fill", 0, 0, screenW, screenH)

  local commonList = {
    "ZOMBIE", "BAT", "SHIELDED", "GOLEM", "EXPLODER",
    "NECRO", "SHOOTER", "STALKER", "SPLITTER", "SPLITTER_MINI",
    "TRAIL_CRAWLER", "CRYPT_WEAVER", "CHAIN_FLAYER", "BASALT_GARGOYLE", "TOLL_BELLRINGER",
    "PLAGUE_APOTHECARY", "RUNE_SCRIBE", "FORGE_PYREGUARD", "MAIDEN_THORNS", "MIRROR_BANSHEE",
    "DULLAHAN_VANGUARD", "SNIPER_CULTIST", "VOID_SCAVENGER", "GRAVE_GORGON", "CURSED_CHEST"
  }
  local mbList = {
    "ZOMBIE_ALPHA", "PHALANX_LEADER", "SEISMIC_SMASHER", "RUST_COLOSSUS",
    "BLOOD_GARGOYLE", "SPECTRAL_STALKER", "QUANTUM_SLICER", "ARTILLERY_MECH",
    "FIRE_INCINERATOR", "SIEGE_CAPTAIN", "BROOD_MATRIARCH", "MOBILE_HIVE",
    "HIGH_OCCULTIST", "RUNIC_WARDEN", "VOID_PRECURSOR", "CHAOS_HERALD"
  }

  local step = floor(((frameCount or 0) * 0.14) % 4)
  mobBatch1:clear()
  mobBatch2:clear()
  mbBatch1:clear()
  mbBatch2:clear()

  lg.setColor(0.96, 0.78, 0.25, 1)
  lg.print("25 COMMON ENEMY ARCHETYPES (GPU SPRITEBATCH + MIPMAPS)", 24, 14)
  lg.print("16 MINIBOSS ARCHETYPES (2-PAGE GPU SPRITEBATCH + THREAT GLYPH)", 24, floor(screenH * 0.56))

  local cols = 9
  local cellW = (screenW - 48) / cols
  local cellH = (screenH * 0.48) / 3
  for i, tKey in ipairs(commonList) do
    local col = (i - 1) % cols
    local row = floor((i - 1) / cols)
    local cx = 24 + col * cellW + cellW * 0.5
    local cy = 42 + row * cellH + cellH * 0.46

    lg.setColor(1, 1, 1, 0.08)
    lg.rectangle("line", 24 + col * cellW + 2, 40 + row * cellH + 2, cellW - 4, cellH - 4, 4, 4)

    local k = (tKey == "ZOMBIE") and ("ZOMBIE:v0:CHASE:" .. tostring(step)) or (tKey .. ":CHASE:" .. tostring(step % 4))
    local f = mobQuads[k] or mobQuads[tKey .. ":CHASE:0"]
    if f then
      local s = min(1.05, 42 / (f.baseRadius * f.scaleFactor))
      local b = (f.page == 1) and mobBatch1 or mobBatch2
      b:setColor(1, 1, 1, 1)
      b:add(f.quad, cx, cy, 0, s, s, f.ox, f.oy)
    end
    lg.setColor(0.85, 0.88, 0.94, 0.92)
    lg.printf(tKey:gsub("_", " "), 24 + col * cellW + 4, 40 + (row + 1) * cellH - 18, cellW - 8, "center")
  end

  local mbCols = 8
  local mbCellW = (screenW - 48) / mbCols
  local mbCellH = (screenH * 0.40) / 2
  local mbTopY = floor(screenH * 0.60)
  for i, mbKey in ipairs(mbList) do
    local col = (i - 1) % mbCols
    local row = floor((i - 1) / mbCols)
    local cx = 24 + col * mbCellW + mbCellW * 0.5
    local cy = mbTopY + row * mbCellH + mbCellH * 0.46

    lg.setColor(0.95, 0.65, 0.18, 0.12)
    lg.rectangle("line", 24 + col * mbCellW + 2, mbTopY + row * mbCellH + 2, mbCellW - 4, mbCellH - 4, 4, 4)
    enemyDecorators.drawThreatGlyph(cx, cy, 24, i % 3 == 0, 1.0)

    local f = mbQuads[mbKey .. ":CHASE:" .. tostring(step % 2)] or mbQuads[mbKey .. ":CHASE:0"]
    if f then
      local s = min(0.88, 50 / (f.baseRadius * f.scaleFactor))
      local b = (f.page == 1) and mbBatch1 or mbBatch2
      b:setColor(1, 1, 1, 1)
      b:add(f.quad, cx, cy, 0, s, s, f.ox, f.oy)
    end
    lg.setColor(1.0, 0.85, 0.55, 0.95)
    lg.printf(mbKey:gsub("_", " "), 24 + col * mbCellW + 4, mbTopY + (row + 1) * mbCellH - 18, mbCellW - 8, "center")
  end

  lg.setColor(1, 1, 1, 1)
  lg.draw(mobBatch1)
  lg.draw(mobBatch2)
  lg.draw(mbBatch1)
  lg.draw(mbBatch2)
end

-- Draw a single Horde mob or Miniboss frame directly for Bestiary / Game Over Dossier preview
function M.drawPreviewCreature(id, isMiniBoss, cx, cy, targetRadius, frameCount, silhouetteOnly)
  if not initialized then M.init() end
  local lg = love.graphics
  local key = tostring(id)
  local step = floor((frameCount or 0) * 0.08) % 2
  local f, img
  if isMiniBoss then
    f = mbQuads[key .. ":CHASE:" .. tostring(step)]
      or mbQuads[key .. ":CHASE:0"]
    if not f then
      local idx = mbQuadIndex and mbQuadIndex[key]
      if idx and idx.CHASE then f = idx.CHASE[0] end
      if not f and idx then
        for _, v in pairs(idx) do
          if type(v) == "table" and v.quad then f = v; break
          elseif type(v) == "table" and v[0] and v[0].quad then f = v[0]; break end
        end
      end
    end
    if f then img = (f.page == 1) and mbImg1 or mbImg2 end
  else
    if key == "ZOMBIE" then
      local vIdx = mobQuadIndex.ZOMBIE
      local varMap = vIdx and (vIdx.v0 or next(vIdx) and select(2, next(vIdx)))
      f = (varMap and varMap.CHASE and (varMap.CHASE[step] or varMap.CHASE[0]))
        or mobQuads["ZOMBIE:v0:CHASE:" .. tostring(step)]
        or mobQuads["ZOMBIE:v0:CHASE:0"]
    elseif key == "CURSED_CHEST" then
      -- Always display awake mimic in Bestiary (isAwakeMimic: true)
      f = mobQuads["CURSED_CHEST:CHASE:" .. tostring(step)]
        or mobQuads["CURSED_CHEST:CHASE:0"]
        or mobQuads["CURSED_CHEST:SLEEP:0"]
    elseif key == "SHOOTER" or key == "NECRO" then
      f = mobQuads[key .. ":CHASE:" .. tostring(step)]
        or mobQuads[key .. ":CHASE:0"]
        or mobQuads[key .. ":BODY:" .. tostring(step)]
        or mobQuads[key .. ":BODY:0"]
    else
      f = mobQuads[key .. ":CHASE:" .. tostring(step)]
        or mobQuads[key .. ":CHASE:0"]
    end
    if not f then
      local idx = mobQuadIndex[key]
      if idx then
        if idx.CHASE and (idx.CHASE[step] or idx.CHASE[0]) then
          f = idx.CHASE[step] or idx.CHASE[0]
        elseif idx.BODY and (idx.BODY[step] or idx.BODY[0]) then
          f = idx.BODY[step] or idx.BODY[0]
        else
          for _, v in pairs(idx) do
            if type(v) == "table" and v.quad then f = v; break
            elseif type(v) == "table" and v[0] and v[0].quad then f = v[0]; break
            elseif type(v) == "table" and v.CHASE and v.CHASE[0] then f = v.CHASE[0]; break end
          end
        end
      end
    end
    if f then img = (f.page == 1) and mobImg1 or mobImg2 end
  end
  if not f or not img then return false end

  local denom = max(1, (f.baseRadius or 14) * (f.scaleFactor or 1))
  local s = (targetRadius or 28) / denom
  if silhouetteOnly then
    lg.setColor(0.06, 0.07, 0.11, 0.92)
    lg.draw(img, f.quad, cx, cy, 0, s, s, f.ox, f.oy)
    lg.setColor(1.0, 0.16, 0.22, 0.95)
    lg.circle("fill", cx - 5, cy - 4, 2.5)
    lg.circle("fill", cx + 5, cy - 4, 2.5)
  else
    lg.setColor(1, 1, 1, 1)
    lg.draw(img, f.quad, cx, cy, 0, s, s, f.ox, f.oy)
  end
  return true
end

-- Module-level reusable scratch state for stationary attacking creature previews (zero per-frame GC)
local _attackMock = {}
local _bossAttackMocks = {}
local _bossFadeCanvas = nil
local _emptyTable = {}
local _bossGauntletsLeft = {
  x = -78, y = 30, lift = -4, rot = 0.10, grip = 0.18, heat = 0.28,
  pose = "DORSAL", spread = 0.68, curl = 0.20, palmScale = 1.0, wristLagX = 0, wristLagY = 0,
}
local _bossGauntletsRight = {
  x = 84, y = 22, lift = 10, rot = -0.14, grip = 0.36, heat = 0.36,
  pose = "PALM_UP", spread = 0.56, curl = 0.34, palmScale = -1.0, wristLagX = 0, wristLagY = 0,
}
local _bossGauntlets = { left = _bossGauntletsLeft, right = _bossGauntletsRight }

local MB_PREVIEW_SKILLS = {
  CHAOS_HERALD      = "CHAOS_SPIRAL",
  ARTILLERY_MECH    = "SIEGE_BURST",
  FIRE_INCINERATOR  = "STEAM_PURGE",
  BLOOD_GARGOYLE    = "BLOOD_VOLLEY",
  VOID_PRECURSOR    = "VORTEX",
  ZOMBIE_ALPHA      = "HOWL",
  BROOD_MATRIARCH   = "ACID_SPIT",
  RUNIC_WARDEN      = "RUNIC_CAGE",
  RUST_COLOSSUS     = "BOULDER_TOSS",
  PHALANX_LEADER    = "SHIELD_BASH",
  SEISMIC_SMASHER   = "SLAM",
  SIEGE_CAPTAIN     = "BARRAGE",
  HIGH_OCCULTIST    = "CAST",
  SPECTRAL_STALKER  = "SLASH",
  QUANTUM_SLICER    = "SLASH",
  MOBILE_HIVE       = "SMOG_CLOUD",
}

local RANGED_COMMON_TYPES = {
  SHOOTER = true,
  NECRO = true,
  SNIPER_CULTIST = true,
  FORGE_PYREGUARD = true,
  TOLL_BELLRINGER = true,
  MIRROR_BANSHEE = true,
  PLAGUE_APOTHECARY = true,
  RUNE_SCRIBE = true,
}

local function resetAttackMock(m)
  for k in pairs(m) do m[k] = nil end
end

local function getAttackBossMock(bId, colorHex)
  local cached = _bossAttackMocks[bId]
  if cached then
    cached.color = colorHex or cached.color
    return cached
  end
  local boss = {
    x = 0, y = 0, bossId = bId,
    name = "BOSS_" .. tostring(bId),
    radius = bId == 4 and 46 or (bId == 2 and 40 or (bId == 5 and 44 or (bId == 3 and 64 or 34))),
    facing = 1,
    color = colorHex or "#ff4757",
    hitFlash = 0, enraged = false, isEnraged = false, isVulnerable = false,
    attackTimer = 0, windupTimer = 0, actionState = "IDLE", currentSkill = nil,
    maxHp = 1000, hp = 1000, isBoss = true, isMiniBoss = false,
  }
  pcall(bossRegistry.initBoss, boss, nil)
  boss.introTimer = 0
  boss.titleTimer = 0
  boss.hasTriggeredTitle = true
  boss.isTargetable = true
  boss.enraged = false
  boss.isEnraged = false
  boss.isVulnerable = false
  boss.isPhase3 = false
  boss.phase = 1
  boss.floatBob = 0
  boss.portals = {}
  boss.orbitals = {}
  boss.lanterns = {}
  boss.anchors = {}
  boss.thermalVents = {}
  boss.healingZones = {}
  boss.fissureWaves = {}
  boss.triadClones = {}
  boss.introBats = {}
  boss.soulWells = {}
  boss.slashArcs = {}
  boss.activeAttacks = {}
  boss.supernovaOrbs = {}
  boss.veilCleaves = {}
  boss.rangedBeams = nil
  boss.arenaPattern = nil
  boss.cages = nil
  boss.mistState = "IDLE"
  boss.staggerGauge = 0
  boss.charge = nil
  boss.phaseCinematic = nil
  boss.crimsonCage = nil
  boss.boomerangScythe = nil
  boss.deathToll = nil
  boss.wallOfRestless = nil
  boss.afterImages = nil
  boss.afterimages = nil
  boss.ghostTrail = nil
  boss.eyeTrails = nil
  boss.cycloneAfterimages = nil
  boss.arenaCenterX, boss.arenaCenterY, boss.arenaRadius = 0, 0, 400
  if bId == 5 then
    boss.isSubmerged = false
    boss.morphProgress = 0
    boss.jawOpen = 0.55
    boss.quicksandMaw = nil
    boss.desertCataclysm = nil
    boss.isCataclysmActive = false
    boss.bodyHitNodes = {}
    if boss.craterA then boss.craterA.open = 0; boss.craterA.targetOpen = 0 end
    if boss.craterB then boss.craterB.open = 0; boss.craterB.targetOpen = 0 end
  end
  _bossAttackMocks[bId] = boss
  return boss
end

local function clearBossMockArenaFields(boss)
  boss.x, boss.y, boss.facing = 0, 0, 1
  boss.introTimer = 0
  boss.titleTimer = 0
  boss.hasTriggeredTitle = true
  boss.isTargetable = true
  boss.isVulnerable = false
  boss.hitFlash = 0
  boss.mistState = "IDLE"
  boss.isTeleporting = false
  boss.isWingPrepping = false
  boss.isCleaving = false
  boss.wingBurstTimer = 0
  boss.summonFlashTimer = 0
  boss.staggerGauge = 0
  boss.charge = nil
  boss.phaseCinematic = nil
  boss.crimsonCage = nil
  boss.boomerangScythe = nil
  boss.deathToll = nil
  boss.wallOfRestless = nil
  boss.rangedBeams = nil
  boss.arenaPattern = nil
  boss.cages = nil
  boss.isUnarmed = false
  boss.hasDualScythes = false
  boss.isPhase3 = false
  boss.isEnraged = false
  boss.enraged = false
  boss.collapseProgress = 0
  boss.transformationProgress = 0
  boss.bodySquashX = 1.0
  boss.bodySquashY = 1.0
  boss.bodyLean = 0
  boss.waistLean = 0
  boss.waistTwistX = 0
  boss.hipSway = 0
  boss.shoulderShrug = 0
  boss.headTilt = 0
  boss.bodyDropY = 0
  boss.bodyDropVel = 0
  boss.coreOpen = 0.45
  boss.chestSplit = 0
  boss.eyeLookX = 0
  boss.eyeLookY = 0
  boss.impactTimer = 0
  boss.impactMaxTimer = 18
  boss.impactSkill = nil
  boss.plateAngle = 0
  boss.plateSpinBoost = 0
  boss.rimFlash = 0
  boss.pillars = nil
  boss.pendingPillars = nil
  boss.cataclysmBeams = 0
  if boss.meltTrail and #boss.meltTrail > 0 then boss.meltTrail = {} end
  if boss.portals and #boss.portals > 0 then boss.portals = {} end
  if boss.orbitals and #boss.orbitals > 0 then boss.orbitals = {} end
  if boss.lanterns and #boss.lanterns > 0 then boss.lanterns = {} end
  if boss.anchors and #boss.anchors > 0 then boss.anchors = {} end
  if boss.thermalVents and #boss.thermalVents > 0 then boss.thermalVents = {} end
  if boss.healingZones and #boss.healingZones > 0 then boss.healingZones = {} end
  if boss.fissureWaves and #boss.fissureWaves > 0 then boss.fissureWaves = {} end
  if boss.triadClones and #boss.triadClones > 0 then boss.triadClones = {} end
  if boss.introBats and #boss.introBats > 0 then boss.introBats = {} end
  if boss.soulWells and #boss.soulWells > 0 then boss.soulWells = {} end
  if boss.slashArcs and #boss.slashArcs > 0 then boss.slashArcs = {} end
  if boss.activeAttacks and #boss.activeAttacks > 0 then boss.activeAttacks = {} end
  if boss.supernovaOrbs and #boss.supernovaOrbs > 0 then boss.supernovaOrbs = {} end
  if boss.veilCleaves and #boss.veilCleaves > 0 then boss.veilCleaves = {} end
  boss.afterImages = nil
  boss.afterimages = nil
  boss.ghostTrail = nil
  boss.eyeTrails = nil
  boss.cycloneAfterimages = nil
  if boss.bossId == 5 then
    boss.isSubmerged = false
    boss.morphProgress = 0
    boss.jawOpen = 0.50
    boss.quicksandMaw = nil
    boss.desertCataclysm = nil
    boss.isCataclysmActive = false
    if boss.craterA then boss.craterA.open = 0; boss.craterA.targetOpen = 0 end
    if boss.craterB then boss.craterB.open = 0; boss.craterB.targetOpen = 0 end
  end
end

local function drawPreviewSlashArc(cx, cy, radius, p, r, g, b, alpha)
  local lg = love.graphics
  local sweep = sin(p * PI)
  if sweep <= 0.02 then return end
  local startA = -1.25 + p * 0.70
  local endA = startA + 0.55 + sweep * 1.45
  local a = (1 - p * 0.55) * alpha
  lg.setColor(r, g, b, 0.42 * a)
  lg.setLineWidth(5.5)
  lg.arc("line", "open", cx, cy, radius, startA, endA, 18)
  lg.setColor(1, 1, 1, 0.92 * a)
  lg.setLineWidth(2.2)
  lg.arc("line", "open", cx, cy, radius + 1.5, startA + 0.12, endA - 0.04, 18)
  lg.setLineWidth(1)
end

local function drawPreviewSpellRing(cx, cy, radius, p, r, g, b, alpha)
  local lg = love.graphics
  local curR = radius * (0.45 + p * 0.95)
  local a = (1 - p) * alpha
  if a <= 0.02 then return end
  lg.setColor(r, g, b, 0.72 * a)
  lg.setLineWidth(2.4)
  lg.circle("line", cx, cy, curR, 20)
  lg.setColor(1, 1, 1, 0.85 * a)
  lg.setLineWidth(1.0)
  lg.circle("line", cx, cy, curR * 0.72, 16)
  lg.setLineWidth(1)
end

local function drawPreviewEliteCrown(cx, cy, alpha)
  local lg = love.graphics
  lg.setColor(234 / 255, 208 / 255, 125 / 255, alpha)
  lg.polygon("fill",
    cx - 6, cy + 3,
    cx - 7, cy - 3,
    cx - 2, cy,
    cx,     cy - 5,
    cx + 2, cy,
    cx + 7, cy - 3,
    cx + 6, cy + 3)
  lg.setColor(17 / 255, 21 / 255, 27 / 255, alpha)
  lg.setLineWidth(1.1)
  lg.polygon("line",
    cx - 6, cy + 3,
    cx - 7, cy - 3,
    cx - 2, cy,
    cx,     cy - 5,
    cx + 2, cy,
    cx + 7, cy - 3,
    cx + 6, cy + 3)
  lg.setLineWidth(1)
end

-- Live stationary attacking creature preview for Game Over Dossier square pedestal.
-- Covers ALL 5 Bosses, VAMPIRE_GARGOYLE (5 skins), ALL 16 Minibosses, and ALL 25 Common Mobs.
-- Returns true if a creature was drawn, false for unrecognized/non-creature IDs (e.g. HAZARD).
function M.drawAttackingPreviewCreature(id, opts, cx, cy, boxSize, tm, alpha)
  if not initialized then M.init() end
  local lg = love.graphics
  local a = (alpha ~= nil) and alpha or 1.0
  if a <= 0.005 then return true end
  local key = tostring(id or "")
  if key == "" or key == "HAZARD" or key == "UNKNOWN" or key == "PROJECTILE" then
    return false
  end
  local sz = max(24, boxSize or 96)
  local t = tm or 0
  local fc = t * 60
  local o = opts or _emptyTable
  local cat = o.category
  local ar, ag, ab = hexToRgb(o.color or "#ff4757")

  -- Check creature category strictly so non-creatures fall back to static glyphs
  local bossNum = tonumber(key:match("^BOSS_(%d+)$"))
  local isBoss = (bossNum ~= nil) or (cat == "BOSS")
  local isGargoyle = (key == "VAMPIRE_GARGOYLE")
  local isMiniBoss = (not isBoss and not isGargoyle) and (mbQuadIndex[key] ~= nil)
  local isCommon = (not isBoss and not isGargoyle and not isMiniBoss) and (mobQuadIndex[key] ~= nil)
  if not isBoss and not isGargoyle and not isMiniBoss and not isCommon then
    return false
  end

  local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
  local prevShader = lg.getShader()
  local prevCanvas = lg.getCanvas()
  local prevBlend, prevAlphaMode = lg.getBlendMode()
  local prevLw = lg.getLineWidth()
  local prevAlphaVg = vg.getAlpha()

  lg.push()
  lg.setShader()
  lg.setBlendMode("alpha", "alphamultiply")

  if isBoss then
    local bId = max(1, bossNum or 1)
    local boss = getAttackBossMock(bId, o.color)
    clearBossMockArenaFields(boss)
    local cycle = (t % 2.1) / 2.1
    local bScale, ox, oy
    local extraRingP, extraRingCol = nil, nil

    if bId == 1 then
      bScale = sz / 186
      ox, oy = -2 * bScale, 6 * bScale
      boss.floatBob = sin(t * 2.8) * 3.0
      if cycle < 0.24 then
        boss.actionState = "CHASE"
        boss.currentSkill = nil
        boss.animLean = 0
      elseif cycle < 0.58 then
        local p = (cycle - 0.24) / 0.34
        boss.actionState = "WINDUP"
        boss.currentSkill = "CLEAVE"
        boss.cleaveProgress = 0.08 + p * 0.25
        boss.animLean = -0.10 * p
        boss.isWingPrepping = true
      elseif cycle < 0.82 then
        local p = (cycle - 0.58) / 0.24
        boss.actionState = "STRIKE"
        boss.currentSkill = "CLEAVE"
        boss.isCleaving = true
        boss.cleaveProgress = 0.33 + p * 0.67
        boss.wingBurstTimer = 10
        boss.animLean = 0.14 * (1 - p)
        extraRingP = p
        extraRingCol = { 1, 23 / 255, 68 / 255 }
      else
        local p = (cycle - 0.82) / 0.18
        boss.actionState = "CHASE"
        boss.currentSkill = nil
        boss.isCleaving = false
        boss.animLean = 0.06 * (1 - p)
      end
    elseif bId == 2 then
      bScale = sz / 248
      ox, oy = 0, 12 * bScale
      boss.floatBob = sin(t * 2.6) * 2.5
      boss.plateAngle = t * 1.05
      boss.chestSplit = 0.32
      boss.eyeLookX = 0.36
      boss.eyeLookY = 0.10
      local sway = sin(t * 2.2)
      local breath = sin(t * 2.6)
      local glx, gly, gll, glrot, glgrip, glheat = -78, 30, -4 + breath * 2.8, 0.10 + sway * 0.04, 0.18, 0.30
      local grx, gry, grl, grrot, grgrip, grheat =  84, 22, 10 - breath * 2.8, -0.14 + sway * 0.04, 0.36, 0.38
      local glPose, grPose = "DORSAL", "PALM_UP"
      local glSpr, grSpr, glCurl, grCurl = 0.68, 0.56, 0.20, 0.34
      local glLagX, glLagY, grLagX, grLagY = 0, -cos(t * 2.6) * 1.2, 0, cos(t * 2.6) * 1.2
      local sqX, sqY, wLean, wTwist, shrug, coreOpen, impT = 1.0, 1.0, 0.05, sway * 1.4, breath * 1.2, 0.58, 0
      local wFlare, wHeat, spGap, finLag, cAng1, cAng2, eyeOpen, eyeFlare, rimFl = sin(t * 1.9) * 0.045, 0.30, 0.35 + breath * 0.3, sin(t * 2.6 - 0.8) * 1.4, sin(t * 2.1) * 0.08, sin(t * 2.1 - 0.5) * 0.12, 0.78, 0.18, 0

      if cycle < 0.26 then
        boss.actionState = "CHASE"
      elseif cycle < 0.58 then
        local p = (cycle - 0.26) / 0.32
        local ease = p * p
        boss.actionState = "WINDUP_EPICENTER"
        glx, gly, gll = -78 - 22 * ease, 30 - 22 * ease, -4 + 30 * ease
        grx, gry, grl =  84 + 16 * ease, 22 - 14 * ease, 10 + 16 * ease
        glrot, grrot = 0.10 + 0.34 * ease, -0.14 - 0.30 * ease
        glPose, grPose = "FIST", "FIST"
        glgrip, grgrip = 0.25 + 0.72 * p, 0.35 + 0.62 * p
        glSpr, grSpr, glCurl, grCurl = 0.18, 0.18, 0.85 * p, 0.85 * p
        glheat, grheat = 0.52 + 0.44 * p, 0.55 + 0.42 * p
        glLagY, grLagY = 2.0 * ease, 2.0 * ease
        wLean = -0.10 * ease
        shrug = -4.0 * ease
        sqX, sqY = 0.96, 1.04
        coreOpen = 0.86
        wFlare, wHeat = 0.46 * ease, 0.72
        spGap = 4.2 * ease
        finLag = -2.2 * ease
        cAng1, cAng2 = -0.22 * ease, -0.32 * ease
        eyeOpen, eyeFlare, rimFl = 0.95, 0.75 * ease, 0.35 * ease
      elseif cycle < 0.80 then
        local p = (cycle - 0.58) / 0.22
        local slam = min(1, p * 2.5)
        local dec = 1 - p
        boss.actionState = "CHASE"
        boss.impactSkill = "EPICENTER_SURGE"
        impT = floor(dec * 18)
        glx, gly, gll = -100 + 16 * slam, 8 + 34 * slam, 26 - 38 * slam
        grx, gry, grl =  100 - 16 * slam, 8 + 34 * slam, 26 - 38 * slam
        glrot, grrot = 0.44 - 0.64 * slam, -0.44 + 0.64 * slam
        glPose, grPose = "FIST", "FIST"
        glgrip, grgrip = 0.98, 0.98
        glSpr, grSpr, glCurl, grCurl = 0.16, 0.16, 0.92, 0.92
        glheat, grheat = 1.0, 1.0
        glLagY, grLagY = -3.2 * dec, -3.2 * dec
        wLean = 0.14 * dec
        shrug = 4.5 * dec
        sqX, sqY = 1.0 + 0.10 * dec, 1.0 - 0.09 * dec
        coreOpen = 0.95
        wFlare, wHeat = 0.46 - 0.52 * slam, 0.95 * dec + 0.35
        spGap = 4.2 * dec
        finLag = 3.0 * dec
        cAng1, cAng2 = 0.34 * dec, 0.48 * dec
        eyeOpen, eyeFlare, rimFl = 1.0, dec, dec * 0.75
        ox = sin(fc * 2.4) * dec * 2.2
        extraRingP = p
        extraRingCol = { 243 / 255, 156 / 255, 18 / 255 }
      else
        local p = (cycle - 0.80) / 0.20
        local inv = 1 - p
        boss.actionState = "CHASE"
        glx, gly, gll = -84 + 6 * p, 42 - 12 * p, -12 + 8 * p
        grx, gry, grl =  84,         42 - 20 * p, -12 + 22 * p
        glrot, grrot = -0.20 + 0.30 * p, 0.20 - 0.34 * p
        glgrip, grgrip = 0.98 - 0.80 * p, 0.98 - 0.62 * p
        glheat, grheat = 0.95 - 0.65 * p, 0.95 - 0.57 * p
        glPose = (p > 0.35) and "DORSAL" or "FIST"
        grPose = (p > 0.35) and "PALM_UP" or "FIST"
        glSpr, grSpr = 0.16 + 0.52 * p, 0.16 + 0.40 * p
        glCurl, grCurl = 0.92 - 0.72 * p, 0.92 - 0.58 * p
        wLean = 0.05 * p
        coreOpen = 0.74 - 0.16 * p
        wFlare = -0.06 * inv
        spGap = 0.35 * p
        cAng1, cAng2 = 0.08 * sin(t * 2.1) * p, 0.12 * sin(t * 2.1 - 0.5) * p
        eyeOpen, eyeFlare = 0.86 - 0.08 * p, 0.22 * inv
      end

      boss.bodySquashX, boss.bodySquashY = sqX, sqY
      boss.bodyLean, boss.waistLean, boss.waistTwistX = wLean, wLean, wTwist
      boss.hipSway = sway * 1.4
      boss.shoulderShrug, boss.headTilt = shrug, wLean * 0.45
      boss.coreOpen, boss.impactTimer, boss.impactMaxTimer = coreOpen, impT, 18
      boss.rimFlash = rimFl

      if boss.wings then
        for i = 1, 6 do
          local w = boss.wings[i]
          if w then
            local tier = ((i - 1) % 3) + 1
            w.flare = wFlare * (0.8 + tier * 0.15)
            w.heat = wHeat
            w.zDepth = 1.0
          end
        end
      end
      if boss.spine then
        boss.spine.tier1X = sway * 0.8
        boss.spine.tier2X = sway * 1.2
        boss.spine.spireX = sway * 1.6
        boss.spine.finialLagY = finLag
        boss.spine.gap = spGap
      end
      if boss.chains then
        local cl, cr = boss.chains.left, boss.chains.right
        if cl then cl.ang1 = -cAng1; cl.ang2 = -cAng2; cl.slack = 0 end
        if cr then cr.ang1 =  cAng1; cr.ang2 =  cAng2; cr.slack = 0 end
      end
      if boss.eye then
        boss.eye.slitOpen = eyeOpen
        boss.eye.lookX = 0.36
        boss.eye.lookY = 0.10
        boss.eye.flare = eyeFlare
        boss.eye.crackGlow = (cycle >= 0.58 and cycle < 0.80) and (1 - (cycle - 0.58) / 0.22) * 0.5 or 0
      end

      _bossGauntletsLeft.x, _bossGauntletsLeft.y, _bossGauntletsLeft.lift = glx, gly, gll
      _bossGauntletsLeft.rot, _bossGauntletsLeft.grip, _bossGauntletsLeft.heat = glrot, glgrip, glheat
      _bossGauntletsLeft.pose, _bossGauntletsLeft.spread, _bossGauntletsLeft.curl = glPose, glSpr, glCurl
      _bossGauntletsLeft.palmScale, _bossGauntletsLeft.wristLagX, _bossGauntletsLeft.wristLagY = 1.0, glLagX, glLagY
      _bossGauntletsRight.x, _bossGauntletsRight.y, _bossGauntletsRight.lift = grx, gry, grl
      _bossGauntletsRight.rot, _bossGauntletsRight.grip, _bossGauntletsRight.heat = grrot, grgrip, grheat
      _bossGauntletsRight.pose, _bossGauntletsRight.spread, _bossGauntletsRight.curl = grPose, grSpr, grCurl
      _bossGauntletsRight.palmScale, _bossGauntletsRight.wristLagX, _bossGauntletsRight.wristLagY = -1.0, grLagX, grLagY
      boss.gauntlets = _bossGauntlets
    elseif bId == 3 then
      bScale = sz / 325
      ox, oy = 0, 16 * bScale
      boss.floatBob = 0
      boss.walkPhase = 0
      boss.moveSpeedNorm = 0
      boss.jawDrop = 0
      boss.jawTarget = 0
      if boss.lanterns and #boss.lanterns > 0 then boss.lanterns = {} end
      if cycle < 0.25 then
        boss.actionState = "IDLE"
        boss.scytheAngle = 0.0
        boss.scytheGlow = 0.25
        boss.tilt = 0
      elseif cycle < 0.56 then
        local p = (cycle - 0.25) / 0.31
        boss.actionState = "WINDUP"
        boss.scytheAngle = -0.75 * p
        boss.scytheGlow = 0.65
        boss.tilt = -0.08 * p
      elseif cycle < 0.78 then
        local p = (cycle - 0.56) / 0.22
        local fast = 1 - (1 - p) * (1 - p)
        boss.actionState = "STRIKE"
        boss.scytheAngle = -0.75 + 2.00 * fast
        boss.scytheGlow = 0.85
        boss.tilt = 0.12 * (1 - p * 0.4)
        extraRingP = p
        extraRingCol = { 0, 206 / 255, 201 / 255 }
      else
        local p = (cycle - 0.78) / 0.22
        boss.actionState = "IDLE"
        boss.scytheAngle = 1.25 - 1.25 * p
        boss.scytheGlow = 0.85 - 0.60 * p
        boss.tilt = 0.07 * (1 - p)
      end
    elseif bId == 4 then
      bScale = sz / 216
      ox, oy = 0, 2 * bScale
      boss.phase = 2
      boss.idleBlend = 0
      boss.tentacleExtension = 1.0
      local pulseS = 1.0
      if cycle < 0.25 then
        boss.actionState = "IDLE"
      elseif cycle < 0.58 then
        local p = (cycle - 0.25) / 0.33
        boss.actionState = "WINDUP"
        pulseS = 1.0 - 0.08 * sin(p * PI * 0.5)
      elseif cycle < 0.82 then
        local p = (cycle - 0.58) / 0.24
        boss.actionState = "CASTING"
        boss.phase = 3
        pulseS = 0.92 + 0.15 * sin(p * PI)
        extraRingP = p
        extraRingCol = { 0, 245 / 255, 212 / 255 }
      else
        boss.actionState = "IDLE"
      end
      bScale = bScale * pulseS
    elseif bId == 5 then
      bScale = sz / 380
      ox, oy = 0, 12 * bScale
      boss.phase = 1
      boss.morphProgress = 0
      boss.isSubmerged = false
      local coilOff = 0
      if cycle < 0.25 then
        boss.actionState = "CHASE"
        boss.jawOpen = 0.42
        boss.sensoryPulse = 0.25
      elseif cycle < 0.58 then
        local p = (cycle - 0.25) / 0.33
        boss.actionState = "WINDUP"
        boss.jawOpen = 0.0
        boss.sensoryPulse = 0.55 + 0.45 * p
        coilOff = -10 * p
      elseif cycle < 0.82 then
        local p = (cycle - 0.58) / 0.24
        boss.actionState = "STRIKE"
        boss.jawOpen = 0.96
        boss.sensoryPulse = 1.0
        coilOff = 12 * sin(p * PI)
        extraRingP = p
        extraRingCol = { 232 / 255, 197 / 255, 136 / 255 }
      else
        local p = (cycle - 0.82) / 0.18
        boss.actionState = "CHASE"
        boss.jawOpen = 0.96 - 0.54 * p
        boss.sensoryPulse = 0.8 * (1 - p)
      end
      if boss.segments then
        apophisRenderer.buildPoseChain(boss.segments, "coil_s", {
          x = -10 + coilOff, y = 0, facing = 1, phase = t * 2.2, scale = 1.0,
        })
      end
    end

    -- Subtle grounded contact shadow inside square pedestal
    lg.setColor(0, 0, 0, 0.48 * a)
    lg.ellipse("fill", cx, cy + sz * 0.34, sz * 0.30, sz * 0.09, 20)

    if a >= 0.98 then
      lg.push()
      lg.translate(cx + ox, cy + oy)
      lg.scale(bScale, bScale)
      vg.push()
      pcall(bossRegistry.drawBoss, boss, fc, nil)
      vg.setFillGradient(nil); vg.setStrokeGradient(nil); vg.setLineDash(nil)
      vg.pop()
      lg.pop()
    else
      if not _bossFadeCanvas then
        _bossFadeCanvas = lg.newCanvas(224, 224, { msaa = 0, dpiscale = 1 })
        _bossFadeCanvas:setFilter("linear", "linear")
      end
      local fScale = bScale * (224 / max(1, sz))
      lg.push("all")
      lg.setScissor()
      lg.setCanvas({ _bossFadeCanvas, stencil = true })
      lg.clear(0, 0, 0, 0)
      lg.origin()
      lg.translate(112 + ox * (224 / max(1, sz)), 112 + oy * (224 / max(1, sz)))
      lg.scale(fScale, fScale)
      vg.push()
      pcall(bossRegistry.drawBoss, boss, fc, nil)
      vg.setFillGradient(nil); vg.setStrokeGradient(nil); vg.setLineDash(nil)
      vg.pop()
      lg.pop()
      if prevCanvas then lg.setCanvas({ prevCanvas, stencil = true }) else lg.setCanvas() end
      if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
      lg.setShader()
      lg.setBlendMode("alpha", "premultiplied")
      lg.setColor(a, a, a, a)
      local drawS = sz / 224
      lg.draw(_bossFadeCanvas, cx - sz * 0.5, cy - sz * 0.5, 0, drawS, drawS)
      lg.setBlendMode("alpha", "alphamultiply")
    end

    if extraRingP and extraRingCol then
      if bId == 1 or bId == 3 then
        drawPreviewSlashArc(cx + sz * 0.04, cy, sz * 0.36, extraRingP, extraRingCol[1], extraRingCol[2], extraRingCol[3], a)
      else
        drawPreviewSpellRing(cx, cy + (bId == 2 and sz * 0.24 or 0), sz * 0.34, extraRingP, extraRingCol[1], extraRingCol[2], extraRingCol[3], a)
      end
    end

  elseif isGargoyle then
    resetAttackMock(_attackMock)
    local cycle = (t % 1.65) / 1.65
    local lungeX = 0
    _attackMock.x, _attackMock.y, _attackMock.elevZ = 0, 0, 0
    _attackMock.emergeTimer = 0
    _attackMock.facing = 1
    _attackMock.seed = 1
    _attackMock.dead = false
    _attackMock.hitFlash = 0
    _attackMock.gargoyleVariant = ((tonumber(o.gargoyleVariant) or 1) - 1) % 5 + 1

    if cycle < 0.26 then
      _attackMock.gargoyleState = "ORBIT"
    elseif cycle < 0.58 then
      local p = (cycle - 0.26) / 0.32
      _attackMock.gargoyleState = "SHARD_WINDUP"
      _attackMock.shardWindupMax = 28
      _attackMock.gargoyleTimer = (1 - p) * 28
      lungeX = -3 * p
    elseif cycle < 0.82 then
      local p = (cycle - 0.58) / 0.24
      _attackMock.gargoyleState = "SWOOP_DASH"
      _attackMock.swoopAngle = 0
      lungeX = 6 * sin(p * PI)
    else
      _attackMock.gargoyleState = "ORBIT"
    end

    lg.setColor(0, 0, 0, 0.44 * a)
    lg.ellipse("fill", cx + lungeX * 0.5, cy + sz * 0.32, sz * 0.24, sz * 0.08, 18)

    local gScale = sz / 74
    vg.push()
    vg.setIdentity()
    vg.translate(cx + lungeX, cy + 3)
    vg.scale(gScale, gScale)
    vampireGargoyleRenderer.draw(_attackMock, fc, a)
    vg.pop()

  elseif isMiniBoss then
    resetAttackMock(_attackMock)
    local cycle = (t % 1.65) / 1.65
    local lungeX, sx, sy = 0, 1, 1
    local tRad = sz * 0.24
    local strikeP = nil
    local skill = MB_PREVIEW_SKILLS[key] or "BARRAGE"

    _attackMock.baseType = key
    _attackMock.isMiniBoss = true
    _attackMock.radius = tRad
    _attackMock.facing = 1
    _attackMock.aimAngle = 0
    _attackMock.hitFlash = 0
    _attackMock.enraged = false
    _attackMock.elevZ = 0
    _attackMock.x = cx - sz * 0.03
    _attackMock.y = cy + sz * 0.04

    if cycle < 0.22 then
      _attackMock.actionState = "CHASE"
      _attackMock.currentSkill = nil
      sy = 1 + sin(t * 5.0) * 0.03
      sx = 1 - sin(t * 5.0) * 0.02
    elseif cycle < 0.56 then
      local p = (cycle - 0.22) / 0.34
      _attackMock.actionState = "WINDUP"
      _attackMock.currentSkill = skill
      _attackMock.castProgress = p
      if key == "FIRE_INCINERATOR" then _attackMock.windupAngle = 0 end
      if key == "ARTILLERY_MECH" then
        _attackMock.isSiegeMode = true
        _attackMock.windupAngle = 0
        _attackMock.lastFiredBarrel = (floor(t * 2) % 2 == 0) and "UPPER" or "LOWER"
      end
      if key == "BLOOD_GARGOYLE" then _attackMock.isAirborne = true; _attackMock.elevZ = 5 * p end
      lungeX = -3 * p
      sx = 1 - 0.06 * p
      sy = 1 + 0.06 * p
    elseif cycle < 0.78 then
      local p = (cycle - 0.56) / 0.22
      local arc = sin(p * PI)
      _attackMock.actionState = "STRIKE"
      _attackMock.currentSkill = skill
      _attackMock.castProgress = p
      if key == "FIRE_INCINERATOR" then _attackMock.isFlamethrowing = true; _attackMock.windupAngle = 0 end
      if key == "FIRE_INCINERATOR" then _attackMock.windupAngle = 0 end
      if key == "ARTILLERY_MECH" then
        _attackMock.isSiegeMode = true
        _attackMock.windupAngle = 0
        _attackMock.lastFiredBarrel = (floor(t * 2) % 2 == 0) and "UPPER" or "LOWER"
      end
      if key == "BLOOD_GARGOYLE" then _attackMock.isAirborne = true; _attackMock.elevZ = 5 * (1 - p) end
      lungeX = 6 * arc
      sx = 1 + 0.14 * arc
      sy = 1 - 0.09 * arc
      strikeP = p
    else
      _attackMock.actionState = "RECOVERY"
      _attackMock.currentSkill = skill
    end
    _attackMock.x = _attackMock.x + lungeX

    enemyDecorators.drawThreatGlyph(_attackMock.x, _attackMock.y, tRad, false, a * 0.85)
    lg.setColor(0, 0, 0, 0.44 * a)
    lg.ellipse("fill", _attackMock.x, _attackMock.y + tRad * 0.82, tRad * 0.78, tRad * 0.26, 18)

    local skipBase = false
    if not skipBase then
      local useSplit = (key == "ARTILLERY_MECH" or key == "FIRE_INCINERATOR")
      local f = resolveMinibossFrame(_attackMock, fc, useSplit)
      local img = (f.page == 1) and mbImg1 or mbImg2
      if f and img then
        local baseScale = (tRad / max(1, f.baseRadius)) / max(0.01, f.scaleFactor)
        lg.setColor(1, 1, 1, a)
        lg.draw(img, f.quad, _attackMock.x, _attackMock.y - (_attackMock.elevZ or 0), 0, baseScale * sx, baseScale * sy, f.ox, f.oy)
      end
    end

    drawMinibossLiveLayer(_attackMock, fc, a)
    if strikeP then
      drawPreviewSlashArc(_attackMock.x + tRad * 0.35, _attackMock.y, tRad * 1.25, strikeP, ar, ag, ab, a)
    end

  else -- isCommon
    resetAttackMock(_attackMock)
    local cycle = (t % 1.45) / 1.45
    local lungeX, sx, sy = 0, 1, 1
    local tRad = sz * 0.27
    local strikeP = nil
    local useSpellRing = RANGED_COMMON_TYPES[key] or (key == "EXPLODER") or (key == "MAIDEN_THORNS")

    _attackMock.baseType = key
    _attackMock.isMiniBoss = false
    _attackMock.radius = tRad
    _attackMock.facing = 1
    _attackMock.aimAngle = 0
    _attackMock.hitFlash = 0
    _attackMock.variant = o.variant or 0
    _attackMock.seed = 1
    _attackMock.hp = 100
    _attackMock.maxHp = 100
    _attackMock.x = cx - sz * 0.04
    _attackMock.y = cy + sz * 0.05
    if key == "CURSED_CHEST" then _attackMock.isAwakeMimic = true end

    if cycle < 0.24 then
      _attackMock.combatState = "IDLE"
      sy = 1 + sin(t * 5.2) * 0.03
      sx = 1 - sin(t * 5.2) * 0.02
    elseif cycle < 0.56 then
      local p = (cycle - 0.24) / 0.32
      _attackMock.combatState = "WINDUP"
      lungeX = -3 * p
      sx = 1 - 0.07 * p
      sy = 1 + 0.07 * p
      if key == "EXPLODER" then
        _attackMock.fuseState = "FUSE"; _attackMock.fuseTimer = (1 - p) * 38
      elseif key == "MAIDEN_THORNS" then
        _attackMock.spikeHits = 3; _attackMock.spikeBurstTimer = 0
      elseif key == "SHOOTER" then
        _attackMock.shootTimer = 90 + p * 30; _attackMock.burstRemaining = 0
      elseif key == "NECRO" then
        _attackMock.shadowBoltTimer = 86 + p * 45; _attackMock.summonTimer = 0
      elseif key == "FORGE_PYREGUARD" then
        _attackMock.flameState = "aim"; _attackMock.flameAngle = 0
      elseif key == "SNIPER_CULTIST" then
        _attackMock.sniperCharge = 0.4 + p * 0.6; _attackMock.sniperAimAngle = 0
      elseif key == "GOLEM" then
        _attackMock.hp = 40; _attackMock.maxHp = 100
      end
    elseif cycle < 0.78 then
      local p = (cycle - 0.56) / 0.22
      local arc = sin(p * PI)
      _attackMock.combatState = "STRIKE"
      lungeX = 6.5 * arc
      sx = 1 + 0.16 * arc
      sy = 1 - 0.10 * arc
      strikeP = p
      if key == "STALKER" then
        _attackMock.dashState = "dashing"
      elseif key == "MAIDEN_THORNS" then
        _attackMock.spikeBurstTimer = 12
      elseif key == "EXPLODER" then
        _attackMock.fuseState = "FUSE"; _attackMock.fuseTimer = 4
      elseif key == "SHOOTER" then
        _attackMock.burstRemaining = 2
      elseif key == "FORGE_PYREGUARD" then
        _attackMock.flameState = "firing"; _attackMock.flameAngle = 0
      elseif key == "SHIELDED" then
        _attackMock.shieldBlockFlash = 4
      elseif key == "GOLEM" then
        _attackMock.hp = 40; _attackMock.maxHp = 100
      end
    else
      _attackMock.combatState = "IDLE"
    end
    _attackMock.x = _attackMock.x + lungeX

    lg.setColor(0, 0, 0, 0.44 * a)
    lg.ellipse("fill", _attackMock.x, _attackMock.y + tRad * 0.80, tRad * 0.76, tRad * 0.26, 18)

    local useSplit = (key == "SHOOTER" or key == "NECRO" or key == "FORGE_PYREGUARD" or key == "SNIPER_CULTIST")
    local f = resolveMobFrame(_attackMock, fc, useSplit)
    local img = (f.page == 1) and mobImg1 or mobImg2
    if f and img then
      local baseScale = (tRad / max(1, f.baseRadius)) / max(0.01, f.scaleFactor)
      lg.setColor(1, 1, 1, a)
      lg.draw(img, f.quad, _attackMock.x, _attackMock.y, 0, baseScale * sx, baseScale * sy, f.ox, f.oy)
    end

    drawCommonLiveLayer(_attackMock, nil, fc, a)
    if strikeP then
      if useSpellRing then
        local rR, rG, rB = ar, ag, ab
        if key == "EXPLODER" then rR, rG, rB = 1, 140 / 255, 36 / 255 end
        drawPreviewSpellRing(_attackMock.x + (key == "EXPLODER" and 0 or tRad * 0.35), _attackMock.y, tRad * 1.15, strikeP, rR, rG, rB, a)
      else
        drawPreviewSlashArc(_attackMock.x + tRad * 0.22, _attackMock.y, tRad * 1.18, strikeP, ar, ag, ab, a)
      end
    end

    if o.isElite then
      drawPreviewEliteCrown(_attackMock.x, _attackMock.y - tRad * 1.18, a)
    end
  end

  lg.pop()
  vg.setAlpha(prevAlphaVg)
  lg.setLineWidth(prevLw)
  lg.setShader(prevShader)
  lg.setBlendMode(prevBlend, prevAlphaMode)
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
  lg.setColor(1, 1, 1, 1)
  return true
end

local function ensureShadowBatches()
  if mobShadowB1 then return end
  local lg = love.graphics
  mobShadowB1 = lg.newSpriteBatch(mobImg1, 2048, "stream")
  mobShadowB2 = lg.newSpriteBatch(mobImg2, 2048, "stream")
  mbShadowB1 = lg.newSpriteBatch(mbImg1, 256, "stream")
  mbShadowB2 = lg.newSpriteBatch(mbImg2, 256, "stream")
end

-- Batched GPU silhouette shadows for all 25 common mobs & 16 minibosses (caller binds shadow_silhouette.glsl).
function M.drawSilhouetteShadows(world, cam, frameCount, mobAlpha, skewX, flatY, gargoyleShadowFn, slagShadowFn)
  if not initialized then M.init() end
  if not world or (mobAlpha or 1) <= 0.005 then return end
  ensureShadowBatches()

  local enemies = world.enemies
  if not enemies or #enemies == 0 then return end

  local fc = frameCount or 0
  local pad = 220
  local minX = (cam and cam.x or -640) - pad
  local maxX = minX + (cam and cam.camViewW or 1280) + pad * 2
  local minY = (cam and cam.y or -360) - pad
  local maxY = minY + (cam and cam.camViewH or 720) + pad * 2

  mobShadowB1:clear()
  mobShadowB2:clear()
  mbShadowB1:clear()
  mbShadowB2:clear()

  for i = 1, #enemies do
    local e = enemies[i]
    if e and not e.dead and not e.isBoss and not e.isBossSubTarget and (e.hp or 0) > 0 then
      if e.x >= minX and e.x <= maxX and e.y >= minY and e.y <= maxY then
        local t = e.baseType
        local hideStalker = (t == "STALKER")
          and (e.stalkerState == "BURROW_SPAWN" or e.stalkerState == "TUNNEL_TELEGRAPH" or e.stalkerState == "TUNNEL_CHASE" or e.dashState == "aim")
        if not hideStalker then
          local emergeAlpha = getEmergeAlpha(e)
          local deathMul = e._deathAlpha or 1.0
          if emergeAlpha > 0.05 and deathMul > 0.005 then
            if t == "VAMPIRE_GARGOYLE" then
              if gargoyleShadowFn then
                gargoyleShadowFn(e, fc, emergeAlpha * mobAlpha * deathMul)
              end
            elseif t == "MAGMA_SLAG" then
              if slagShadowFn then
                slagShadowFn(e, fc, emergeAlpha * mobAlpha * deathMul)
              end
            else
              local er = e.radius or 14
              local facing = e.facing or 1
              local xOff, yOff, _, stretchX, stretchY = enemyDecorators.computeKinematicDeformation(e, kragdorUlt.CFG)
              if t == "STALKER" then
                local st = e.stalkerState
                local scMul = e.scale or 1.0
                if st == "EMERGE_WINDUP" then
                  local wMax = max(1, e.stalkerWindupMax or 36)
                  local p = min(1, max(0, 1 - (e.stalkerTimer or 0) / wMax))
                  local sc = 0.35 + 0.72 * p
                  stretchX = stretchX * sc
                  stretchY = stretchY * sc
                  yOff = yOff + (1 - p) * 9 * scMul
                elseif st == "LUNGE" then
                  stretchX = stretchX * 1.24
                  stretchY = stretchY * 0.84
                elseif st == "BURROW_DOWN" then
                  local sc = max(0.15, min(1, (e.stalkerTimer or 0) / max(1, e.stalkerBurrowDownMax or 24)))
                  stretchX = stretchX * sc
                  stretchY = stretchY * sc
                  yOff = yOff + (1 - sc) * 6 * scMul
                end
                stretchX = stretchX * scMul
                stretchY = stretchY * scMul
              end

              local entityAlpha = emergeAlpha * mobAlpha * deathMul
              if t == "MIRROR_BANSHEE" and e.isDecoy then
                entityAlpha = entityAlpha * (0.42 / 0.92)
              elseif t == "SPECTRAL_STALKER" and e.isStealthed then
                entityAlpha = entityAlpha * 0.42
              end

              if entityAlpha > 0.005 then
                local f, batch
                if e.isMiniBoss then
                  local useSplit = (t == "ARTILLERY_MECH" or t == "FIRE_INCINERATOR")
                  f = resolveMinibossFrame(e, fc, useSplit)
                  batch = (f.page == 1) and mbShadowB1 or mbShadowB2
                else
                  local useSplit = (t == "SHOOTER" or t == "NECRO" or t == "FORGE_PYREGUARD" or t == "SNIPER_CULTIST")
                  f = resolveMobFrame(e, fc, useSplit)
                  batch = (f.page == 1) and mobShadowB1 or mobShadowB2
                end

                local baseScale = (er / max(1, f.baseRadius)) / max(0.01, f.scaleFactor)
                if e.isCrawler then
                  local rot = e.moveAngle or e.leapAngle or e.dashAngle or e.aimAngle or (facing < 0 and PI or 0)
                  batch:setColor(1, 1, 1, entityAlpha)
                  batch:add(f.quad, e.x + xOff + 4 * skewX, e.y + yOff + 4 * flatY, rot, baseScale * stretchX, baseScale * stretchY, f.ox, f.oy)
                else
                  local shadowR = (t == "ZOMBIE") and (er * 1.38) or er
                  local footOffWorld = shadowR * (t == "MAIDEN_THORNS" and 1.28 or 0.80)
                  local airH = max(0, (e.jumpZ or 0) + (e.elevZ or 0))
                  if t == "BAT" then
                    airH = airH + 14 + sin(fc * 0.42) * 2.0
                  elseif t == "NECRO" or t == "MIRROR_BANSHEE" or t == "MOBILE_HIVE" then
                    airH = airH + 9
                  end
                  local airScale = max(0.58, 1 - airH * 0.008)
                  local effSy = max(0.01, baseScale * stretchY)
                  local oyFoot = f.oy + footOffWorld / effSy
                  local sx = baseScale * facing * stretchX * airScale
                  local sy = -flatY * baseScale * stretchY * airScale
                  local kx = (-skewX * stretchY) / (facing * max(0.05, stretchX))
                  local gx = e.x + xOff + airH * skewX
                  local gy = e.y + yOff + footOffWorld + airH * flatY
                  local aOut = entityAlpha * (airH > 4 and max(0.55, 1 - airH * 0.008) or 1.0)
                  batch:setColor(1, 1, 1, aOut)
                  batch:add(f.quad, gx, gy, 0, sx, sy, f.ox, oyFoot, kx, 0)
                end
              end
            end
          end
        end
      end
    end
  end

  local lg = love.graphics
  lg.setColor(1, 1, 1, 1)
  if mobShadowB1:getCount() > 0 then lg.draw(mobShadowB1) end
  if mobShadowB2:getCount() > 0 then lg.draw(mobShadowB2) end
  if mbShadowB1:getCount() > 0 then lg.draw(mbShadowB1) end
  if mbShadowB2:getCount() > 0 then lg.draw(mbShadowB2) end
end

function M.getMeta()
  if not initialized then M.init() end
  return mobMeta, mbMeta
end

return M
