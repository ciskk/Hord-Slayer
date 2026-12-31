-- 1:1 port of src/config/enemyDeaths.js, src/render/enemies/deathEffects.js,
-- src/render/creatureStyle.js:drawCreatureDeath, and corpse physics from src/systems/combat.js.

local graphicsQuality = require("src.core.graphicsQuality")

local M = {}

local cos = math.cos
local sin = math.sin
local max = math.max
local min = math.min
local floor = math.floor
local PI = math.pi

local function profile(duration, material, color, push, spin, kind)
  return {
    duration = duration,
    material = material,
    color = color,
    push = push or 1.8,
    spin = spin or 0.025,
    kind = kind or "fall",
  }
end

M.PROFILES = {
  ZOMBIE            = profile(52,  "dust",  "#7a8f6c", 1.8, 0.025, "fall"),
  BAT               = profile(42,  "mist",  "#d92544", 2.4, 0.05,  "fall"),
  GOLEM             = profile(72,  "stone", "#8a9299", 0.7, 0.005, "crumble"),
  STALKER           = profile(58,  "dust",  "#c99c66", 1.0, 0.0,   "fall"),
  EXPLODER          = profile(48,  "ember", "#ffb142", 0.5, 0.0,   "burst"),
  NECRO             = profile(66,  "rune",  "#7d44b5", 0.8, 0.0,   "crumble"),
  SHOOTER           = profile(60,  "metal", "#548bb8", 1.8, 0.025, "crumble"),
  SHIELDED          = profile(68,  "metal", "#7da4c2", 0.8, 0.01,  "fall"),
  SPLITTER          = profile(54,  "slime", "#1ec7b0", 1.8, 0.025, "burst"),
  SPLITTER_MINI     = profile(40,  "slime", "#32e0cc", 2.2, 0.04,  "burst"),
  TRAIL_CRAWLER     = profile(56,  "slime", "#229e7e", 1.8, 0.025, "fall"),
  CRYPT_WEAVER      = profile(60,  "dust",  "#9aa6b8", 1.8, 0.025, "fall"),
  CHAIN_FLAYER      = profile(64,  "metal", "#6b7a8c", 1.8, 0.025, "fall"),
  BASALT_GARGOYLE   = profile(72,  "stone", "#5c6573", 0.7, 0.008, "crumble"),
  VAMPIRE_GARGOYLE  = profile(68,  "stone", "#ff1744", 1.3, 0.018, "crumble"),
  MAGMA_SLAG        = profile(56,  "ember", "#ff6b35", 1.0, 0.015, "crumble"),
  TOLL_BELLRINGER   = profile(68,  "metal", "#c8962e", 1.8, 0.025, "fall"),
  PLAGUE_APOTHECARY = profile(60,  "slime", "#29c766", 1.8, 0.025, "fall"),
  RUNE_SCRIBE       = profile(66,  "rune",  "#74b9ff", 0.8, 0.0,   "dissolve"),
  FORGE_PYREGUARD   = profile(64,  "ember", "#f07c24", 1.0, 0.01,  "crumble"),
  MAIDEN_THORNS     = profile(68,  "metal", "#8d74a8", 1.8, 0.025, "fall"),
  MIRROR_BANSHEE    = profile(62,  "rune",  "#d6c8ff", 0.8, 0.0,   "dissolve"),
  DULLAHAN_VANGUARD = profile(70,  "metal", "#5d7fa3", 0.9, 0.015, "fall"),
  SNIPER_CULTIST    = profile(58,  "mist",  "#9c88ff", 1.8, 0.025, "fall"),
  VOID_SCAVENGER    = profile(54,  "rune",  "#00d2d3", 1.8, 0.025, "fall"),
  GRAVE_GORGON      = profile(64,  "dust",  "#5f6f85", 1.0, 0.02,  "fall"),
  CURSED_CHEST      = profile(72,  "rune",  "#e056fd", 0.6, 0.01,  "crumble"),
  ZOMBIE_ALPHA      = profile(94,  "dust",  "#497054", 0.8, 0.008, "fall"),
  PHALANX_LEADER    = profile(100, "metal", "#8a6d48", 0.6, 0.008, "fall"),
  SEISMIC_SMASHER   = profile(108, "stone", "#7f8a96", 0.5, 0.005, "crumble"),
  RUST_COLOSSUS     = profile(114, "metal", "#a64d24", 0.4, 0.005, "crumble"),
  BLOOD_GARGOYLE    = profile(102, "stone", "#d91e42", 0.8, 0.012, "crumble"),
  SPECTRAL_STALKER  = profile(90,  "mist",  "#a29bfe", 0.7, 0.0,   "dissolve"),
  QUANTUM_SLICER    = profile(96,  "rune",  "#81ecec", 0.4, 0.0,   "dissolve"),
  ARTILLERY_MECH    = profile(102, "metal", "#5c87b8", 0.6, 0.008, "crumble"),
  FIRE_INCINERATOR  = profile(96,  "ember", "#f58a27", 0.4, 0.0,   "burst"),
  SIEGE_CAPTAIN     = profile(100, "metal", "#9e2a44", 0.7, 0.01,  "crumble"),
  BROOD_MATRIARCH   = profile(98,  "slime", "#1ec4b0", 0.6, 0.008, "burst"),
  MOBILE_HIVE       = profile(106, "slime", "#1e8f77", 0.6, 0.008, "burst"),
  HIGH_OCCULTIST    = profile(108, "rune",  "#9c88ff", 0.4, 0.0,   "dissolve"),
  RUNIC_WARDEN      = profile(110, "rune",  "#0984e3", 0.4, 0.0,   "crumble"),
  VOID_PRECURSOR    = profile(120, "mist",  "#e056fd", 0.0, 0.0,   "dissolve"),
  CHAOS_HERALD      = profile(120, "ember", "#ff4757", 0.5, 0.008, "dissolve"),
}

local FALLBACK_DEATH = profile(54, "dust", "#a4b0be", 1.8, 0.025, "fall")

local HEAVY_CORPSES = {
  GOLEM = true,
  SHIELDED = true,
  MAIDEN_THORNS = true,
  BASALT_GARGOYLE = true,
  VAMPIRE_GARGOYLE = true,
  MAGMA_SLAG = true,
  DULLAHAN_VANGUARD = true,
}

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

function M.getProfile(e)
  local key = e and e.baseType
  return (key and M.PROFILES[key]) or FALLBACK_DEATH
end

function M.getProgress(de)
  local maxT = max(1, de.maxTimer or de.duration or 54)
  local curT = de.timer ~= nil and de.timer or max(0, maxT - (de.t or 0))
  local elapsed = max(0, min(1, 1 - curT / maxT))
  local t
  if elapsed < 0.18 then
    t = (elapsed / 0.18) * 0.35
  elseif elapsed < 0.68 then
    t = 0.35 + ((elapsed - 0.18) / 0.5) * 0.4
  else
    t = 0.75 + ((elapsed - 0.68) / 0.32) * 0.25
  end
  if de.explodedNaturally then
    return 0.35 + t * 0.65
  end
  return t
end

function M.addDyingEnemy(world, e, hitAngle)
  if not world or not world.dyingEnemies or not e or e.isBoss or e.isBossSubTarget then
    return nil
  end
  hitAngle = hitAngle or 0

  local list = world.dyingEnemies
  local isMini = not not e.isMiniBoss
  local prof = M.getProfile(e)
  local duration = e.explodedNaturally and floor(prof.duration * 0.8 + 0.5) or prof.duration
  local baseType = e.baseType or "ZOMBIE"
  local heavyCorpse = HEAVY_CORPSES[baseType] == true
  local corpseTimer
  if e.explodedNaturally then
    corpseTimer = 0
  elseif isMini then
    corpseTimer = 54
  elseif heavyCorpse then
    corpseTimer = 36
  elseif baseType == "SPLITTER_MINI" then
    corpseTimer = 20
  else
    corpseTimer = 28
  end

  local maxCap = min(24, graphicsQuality.getMaxDying())
  if #list >= maxCap then
    local removeIdx = nil
    for k = 1, #list do
      if not list[k].isMiniBoss then
        removeIdx = k
        break
      end
    end
    -- A common mob death never interrupts a miniboss death animation.
    if not removeIdx and not isMini then
      return nil
    end
    table.remove(list, removeIdx or 1)
  end

  local pushSpeed = prof.push
  local rotSign = sin(hitAngle) >= 0 and 1 or -1
  local initialVRot = prof.spin * rotSign

  local de = {
    x = e.x,
    y = e.y,
    vx = cos(hitAngle) * pushSpeed,
    vy = sin(hitAngle) * pushSpeed,
    rot = 0,
    vRot = initialVRot,
    facing = e.facing or 1,
    radius = e.radius or 14,
    baseType = baseType,
    variant = e.variant or 0,
    gargoyleVariant = e.gargoyleVariant,
    seed = e.seed or 0,
    color = e.color or prof.color,
    isElite = not not e.isElite,
    isMiniBoss = isMini,
    isCrawler = not not e.isCrawler,
    name = e.name or "",
    enraged = not not e.enraged,
    moveAngle = e.moveAngle,
    leapAngle = e.leapAngle,
    dashAngle = e.dashAngle,
    aimAngle = e.aimAngle,
    isAwakeMimic = (baseType == "CURSED_CHEST") or not not e.isAwakeMimic,
    isStoneForm = not not e.isStoneForm,
    hitAngle = hitAngle,
    deathJumpZ = max(0, (e.jumpZ or 0) + ((baseType == "VAMPIRE_GARGOYLE" or baseType == "BLOOD_GARGOYLE") and (e.elevZ or 0) or 0)),
    explodedNaturally = not not e.explodedNaturally,
    corpseTimer = corpseTimer,
    timer = duration,
    maxTimer = duration,
  }
  list[#list + 1] = de
  return de
end

function M.updateDyingEnemies(world, dt60)
  if not world or not world.dyingEnemies then return end
  local list = world.dyingEnemies
  local n = #list
  if n == 0 then return end

  local corpseDrag = 0.86 ^ dt60
  local corpseSpinDrag = 0.92 ^ dt60
  local massDecayMult = (n > 20) and 2.5 or ((n > 12) and 1.75 or 1.0)

  local write = 1
  for i = 1, n do
    local de = list[i]
    de.x = de.x + (de.vx or 0) * dt60
    de.y = de.y + (de.vy or 0) * dt60
    de.vx = (de.vx or 0) * corpseDrag
    de.vy = (de.vy or 0) * corpseDrag
    de.rot = (de.rot or 0) + (de.vRot or 0) * dt60
    de.vRot = (de.vRot or 0) * corpseSpinDrag
    local decayDt = (de.isMiniBoss or de.banishMode) and dt60 or (dt60 * massDecayMult)
    de.timer = (de.timer or 0) - decayDt
    de.corpseTimer = max(0, (de.corpseTimer or 0) - decayDt)
    if de.timer > 0 then
      list[write] = de
      write = write + 1
    end
  end
  for i = write, n do
    list[i] = nil
  end
end

-- Exact 1:1 port of src/render/enemies/deathEffects.js:drawDeathResidue
local deathResAtlas = nil
local deathResCircleQuad = nil
local deathResSquareQuad = nil
local deathResRuneQuad = nil
local deathResBatch = nil
local deathResBatchActive = false

local function ensureDeathResBatch()
  if deathResBatch then return deathResBatch end
  local lg = love.graphics
  local c = lg.newCanvas(48, 16, { msaa = 0, dpiscale = 2 })
  c:setFilter("linear", "linear")
  local prevC = lg.getCanvas()
  local prevSh = lg.getShader()
  local prevB, prevA = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setShader()
  lg.setCanvas(c)
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  lg.circle("fill", 8, 8, 6, 14)
  lg.rectangle("fill", 18, 2, 12, 12)
  lg.setLineWidth(1.4)
  lg.polygon("line", 40, 2, 44.5, 8, 40, 14, 35.5, 8)
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  deathResAtlas = c
  deathResCircleQuad = lg.newQuad(0, 0, 16, 16, 48, 16)
  deathResSquareQuad = lg.newQuad(16, 0, 16, 16, 48, 16)
  deathResRuneQuad = lg.newQuad(32, 0, 16, 16, 48, 16)
  deathResBatch = lg.newSpriteBatch(deathResAtlas, 384, "stream")
  return deathResBatch
end

function M.beginDeathResidueBatch()
  local b = ensureDeathResBatch()
  b:clear()
  deathResBatchActive = true
end

function M.flushDeathResidueBatch()
  if not deathResBatchActive then return end
  deathResBatchActive = false
  if deathResBatch and deathResBatch:getCount() > 0 then
    local lg = love.graphics
    local prevSh = lg.getShader()
    local prevB, prevA = lg.getBlendMode()
    if prevSh then lg.setShader() end
    lg.setBlendMode("alpha", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    lg.draw(deathResBatch)
    lg.setBlendMode(prevB, prevA)
    if prevSh then lg.setShader(prevSh) end
  end
end

function M.drawDeathResidue(de, t, mobAlpha)
  if not graphicsQuality.isDeathResidueEnabled() then return end
  local lg = love.graphics
  local aMul = mobAlpha or 1.0
  local prof = M.getProfile(de)
  local material = prof.material
  local R = de.radius or 12
  local count = de.isMiniBoss and 10 or 5
  local spread = max(0, (t - 0.18) / 0.82)
  local fade = max(0, 1 - max(0, (t - 0.65) / 0.35))

  -- Ground shadow spreading beneath the collapsing body (#080a10)
  local shA = 0.22 * (1 - t) * aMul
  local shRx = R * (0.8 + t * 0.6)
  local shRy = R * 0.25
  if deathResBatchActive and deathResBatch then
    deathResBatch:setColor((8 / 255) * shA, (10 / 255) * shA, (16 / 255) * shA, shA)
    deathResBatch:add(deathResCircleQuad, de.x, de.y + R * 0.8, 0, shRx / 6, shRy / 6, 8, 8)
  else
    lg.setColor(8 / 255, 10 / 255, 16 / 255, shA)
    lg.ellipse("fill", de.x, de.y + R * 0.8, shRx, shRy)
  end

  if spread <= 0 or fade <= 0 then return end

  local r, g, b = hexToRgb(prof.color)
  local fa = fade * 0.75 * aMul
  local hitAng = de.hitAngle or 0
  local airborne = (material == "ember" or material == "mist" or material == "rune")

  if deathResBatchActive and deathResBatch then
    deathResBatch:setColor(r * fa, g * fa, b * fa, fa)
    for i = 0, count - 1 do
      local angle = i * 2.39996 + hitAng
      local distance = R * (0.5 + spread * (1.1 + (i % 3) * 0.4))
      local fx = de.x + cos(angle) * distance
      local fy = de.y + sin(angle) * distance * 0.45
        + (airborne and (-spread * R * 1.6) or (R * (spread * spread - spread * 0.7)))
      local size = (de.isMiniBoss and 3.0 or 1.8) * (1 - spread * 0.55)
      if material == "rune" then
        deathResBatch:add(deathResRuneQuad, fx, fy, 0, (size * 2) / 9, (size * 3.6) / 12, 8, 8)
      elseif material == "metal" or material == "stone" then
        deathResBatch:add(deathResSquareQuad, fx, fy, angle + spread * 4, (size * 2) / 12, size / 12, 8, 8)
      else
        local circR = max(0.4, (material == "mist" or material == "dust") and (size * (1 + spread * 2)) or size)
        deathResBatch:add(deathResCircleQuad, fx, fy, 0, circR / 6, circR / 6, 8, 8)
      end
    end
    return
  end

  lg.setColor(r, g, b, fa)
  lg.setLineWidth(1.2)
  for i = 0, count - 1 do
    local angle = i * 2.39996 + hitAng
    local distance = R * (0.5 + spread * (1.1 + (i % 3) * 0.4))
    local fx = de.x + cos(angle) * distance
    local fy = de.y + sin(angle) * distance * 0.45
      + (airborne and (-spread * R * 1.6) or (R * (spread * spread - spread * 0.7)))
    local size = (de.isMiniBoss and 3.0 or 1.8) * (1 - spread * 0.55)

    if material == "rune" then
      lg.polygon("line",
        fx, fy - size * 1.8,
        fx + size, fy,
        fx, fy + size * 1.8,
        fx - size, fy)
    elseif material == "metal" or material == "stone" then
      local rot = angle + spread * 4
      local cosA, sinA = cos(rot), sin(rot)
      local hw, hh = size, size * 0.5
      lg.polygon("fill",
        fx - hw * cosA + hh * sinA, fy - hw * sinA - hh * cosA,
        fx + hw * cosA + hh * sinA, fy + hw * sinA - hh * cosA,
        fx + hw * cosA - hh * sinA, fy + hw * sinA + hh * cosA,
        fx - hw * cosA - hh * sinA, fy - hw * sinA + hh * cosA)
    else
      local circR = (material == "mist" or material == "dust") and (size * (1 + spread * 2)) or size
      lg.circle("fill", fx, fy, max(0.4, circR))
    end
  end
  lg.setLineWidth(1)
end

-- Exact 1:1 port of src/render/creatureStyle.js:drawCreatureDeath (plus BAT spin)
-- Assumes caller already translated to corpse center, scaled facing, rotated de.rot, and oriented crawler.
-- Returns bodyAlphaFactor (0..1), useHitFlash (boolean).
function M.applyCollapseTransform(de, t)
  local lg = love.graphics
  local tc = max(0, min(1, t))
  local collapse = max(0, min(1, (tc - 0.14) / 0.64))
  local radius = de.radius or 12
  local prof = M.getProfile(de)
  local kind = prof.kind

  if de.baseType == "BAT" then
    lg.rotate(tc * 0.85)
  end

  local bodyAlpha = 1.0
  if kind == "dissolve" then
    lg.translate(0, -radius * collapse * 0.35)
    lg.scale(1 - collapse * 0.25, 1 + collapse * 0.12)
    bodyAlpha = 1 - collapse * 0.7
  elseif kind == "burst" then
    lg.translate(0, radius * collapse * 0.48)
    lg.scale(1 + sin(tc * PI) * 0.16, max(0.15, 1 - collapse * 0.82))
  elseif kind == "crumble" then
    lg.translate(0, radius * collapse * 0.65)
    lg.scale(1 + collapse * 0.15, max(0.16, 1 - collapse * 0.78))
  else -- "fall"
    lg.translate(-radius * sin(tc * PI) * 0.12, radius * collapse * 0.42)
    lg.rotate(-collapse * 1.25)
    lg.scale(1, 1 - collapse * 0.2)
  end

  local useHitFlash = (tc < 0.1)
  return max(0, bodyAlpha), useHitFlash
end

return M
