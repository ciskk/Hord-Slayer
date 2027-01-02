-- High-Quality Real Silhouette Cast Shadow System (Desktop 0.5x / Android 0.35x)
-- Renders exact animated silhouettes of structures, all 25 mobs, 16 minibosses, active hero,
-- vampire gargoyles and active bosses into a single offscreen shadowMapCanvas, then composites
-- once with a soft 5-tap penumbra & biome-tinted shadow color (zero double-darkening overlap).

local environment = require("src.render.environment")
local arenaObstacles = require("src.world.arenaObstacles")
local structureRenderer = require("src.render.environment.structureRenderer")
local hordeRenderer = require("src.render.hordeRenderer")
local playerRenderer = require("src.render.playerRenderer")
local bossRegistry = require("src.entities.bosses.bossRegistry")
local apophisRenderer = require("src.render.bosses.apophisRenderer")
local abyssalMonolithPropsRenderer = require("src.render.bosses.abyssalMonolithPropsRenderer")
local vampireGargoyleRenderer = require("src.render.bosses.vampireGargoyleRenderer")
local magmaSlagRenderer = require("src.render.bosses.magmaSlagRenderer")
local deathAnimation = require("src.render.deathAnimation")
local vg = require("src.render.vg")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor

local BIOME_PROFILES = {
  CEMETERY  = { skewX = 0.62, flatY = 0.36, color = { 0.04, 0.07, 0.13 }, alpha = 0.42 },
  VAMPIRE   = { skewX = 0.72, flatY = 0.34, color = { 0.07, 0.03, 0.10 }, alpha = 0.46 },
  DESERT    = { skewX = 0.82, flatY = 0.32, color = { 0.16, 0.08, 0.09 }, alpha = 0.44 },
  SANDWORM  = { skewX = 0.88, flatY = 0.30, color = { 0.17, 0.08, 0.07 }, alpha = 0.47 },
  ASHLANDS  = { skewX = 0.66, flatY = 0.35, color = { 0.08, 0.05, 0.07 }, alpha = 0.45 },
  MONOLITH  = { skewX = 0.54, flatY = 0.38, color = { 0.05, 0.06, 0.11 }, alpha = 0.46 },
  HIGHLANDS = { skewX = 0.56, flatY = 0.36, color = { 0.05, 0.08, 0.11 }, alpha = 0.38 },
  REAPER    = { skewX = 0.68, flatY = 0.35, color = { 0.03, 0.08, 0.10 }, alpha = 0.44 },
  SANCTUARY = { skewX = 0.64, flatY = 0.36, color = { 0.06, 0.05, 0.13 }, alpha = 0.42 },
  ABYSS     = { skewX = 0.42, flatY = 0.30, color = { 0.02, 0.01, 0.05 }, alpha = 0.34 },
}

local SANDWORM_P2_SHADOW = { skewX = 1.04, flatY = 0.27, color = { 0.10, 0.09, 0.08 }, alpha = 0.52 }
local REAPER_P2_SHADOW   = { skewX = 0.80, flatY = 0.32, color = { 0.06, 0.03, 0.06 }, alpha = 0.50 }
local REAPER_P3_SHADOW   = { skewX = 0.86, flatY = 0.30, color = { 0.07, 0.04, 0.05 }, alpha = 0.52 }

local silShader = nil
local compShader = nil
local ready = false

local shadowMapCanvas = nil
local shadowW, shadowH = 0, 0
local heroShadowBuf = nil
local bossShadowBuf = nil
local gargoyleShadowBuf = nil
local slagShadowBuf = nil

local texelVec = { 1 / 640, 1 / 360 }
local colorVec = { 0.04, 0.07, 0.13 }
local gargoyleMock = {
  x = 0, y = 0, elevZ = 0, emergeTimer = 0, emergeDuration = 42,
  gargoyleState = "ORBIT", facing = 1, seed = 0, gargoyleVariant = 1,
  hitFlash = 0, dead = false,
}
local slagMock = {
  x = 0, y = 0, radius = 16, facing = 1, seed = 0, slagVariant = 1,
  slagState = "CHASE", slagFuse = 0, slagFuseMax = 28, hitFlash = 0, dead = false,
}

local function getScale()
  return (love and love._os == "Android") and 0.35 or 0.50
end

local function releaseBuffers()
  if shadowMapCanvas then shadowMapCanvas:release(); shadowMapCanvas = nil end
  if heroShadowBuf then heroShadowBuf:release(); heroShadowBuf = nil end
  if bossShadowBuf then bossShadowBuf:release(); bossShadowBuf = nil end
  if gargoyleShadowBuf then gargoyleShadowBuf:release(); gargoyleShadowBuf = nil end
  if slagShadowBuf then slagShadowBuf:release(); slagShadowBuf = nil end
  shadowW, shadowH = 0, 0
end

local function ensureShadowMap(viewW, viewH)
  local sc = getScale()
  local rw = max(64, floor((viewW or 1280) * sc + 0.5))
  local rh = max(64, floor((viewH or 720) * sc + 0.5))
  if shadowMapCanvas and shadowW == rw and shadowH == rh then
    return rw, rh
  end
  if shadowMapCanvas then shadowMapCanvas:release() end
  shadowMapCanvas = love.graphics.newCanvas(rw, rh, { msaa = 0, dpiscale = 1 })
  shadowMapCanvas:setFilter("linear", "linear")
  shadowMapCanvas:setWrap("clamp", "clamp")
  shadowW, shadowH = rw, rh
  return rw, rh
end

local function ensureHeroBuf()
  if heroShadowBuf then return heroShadowBuf end
  heroShadowBuf = love.graphics.newCanvas(96, 96, { msaa = 0, dpiscale = 1 })
  heroShadowBuf:setFilter("linear", "linear")
  return heroShadowBuf
end

local function ensureBossBuf()
  if bossShadowBuf then return bossShadowBuf end
  bossShadowBuf = love.graphics.newCanvas(512, 512, { msaa = 0, dpiscale = 1 })
  bossShadowBuf:setFilter("linear", "linear")
  return bossShadowBuf
end

local function ensureGargoyleBuf()
  if gargoyleShadowBuf then return gargoyleShadowBuf end
  gargoyleShadowBuf = love.graphics.newCanvas(72, 72, { msaa = 0, dpiscale = 1 })
  gargoyleShadowBuf:setFilter("linear", "linear")
  return gargoyleShadowBuf
end

local function ensureSlagBuf()
  if slagShadowBuf then return slagShadowBuf end
  slagShadowBuf = love.graphics.newCanvas(48, 48, { msaa = 0, dpiscale = 1 })
  slagShadowBuf:setFilter("linear", "linear")
  return slagShadowBuf
end

function M.init()
  silShader = love.graphics.newShader("src/render/shaders/shadow_silhouette.glsl")
  compShader = love.graphics.newShader("src/render/shaders/shadow_composite.glsl")
  ready = (silShader ~= nil and compShader ~= nil)
  return ready
end

function M.isReady()
  return ready
end

function M.hasShadowCanvas()
  return shadowMapCanvas ~= nil
end

function M.getBiomeProfile(theme)
  return BIOME_PROFILES[theme] or BIOME_PROFILES.CEMETERY
end

function M.getActiveShadowParams(world)
  local prevTheme, curTheme, prog = environment.getTransitionState()
  local pA = BIOME_PROFILES[prevTheme] or BIOME_PROFILES.CEMETERY
  local pB = BIOME_PROFILES[curTheme] or BIOME_PROFILES.CEMETERY
  local t = (prog ~= nil) and max(0, min(1, prog)) or 1.0
  t = t * t * (3 - 2 * t)
  local skewX = pA.skewX + (pB.skewX - pA.skewX) * t
  local flatY = pA.flatY + (pB.flatY - pA.flatY) * t
  local r = pA.color[1] + (pB.color[1] - pA.color[1]) * t
  local g = pA.color[2] + (pB.color[2] - pA.color[2]) * t
  local b = pA.color[3] + (pB.color[3] - pA.color[3]) * t
  local a = pA.alpha + (pB.alpha - pA.alpha) * t

  local swWeight = 0.0
  if curTheme == "SANDWORM" and prevTheme == "SANDWORM" then
    swWeight = 1.0
  elseif curTheme == "SANDWORM" then
    swWeight = t
  elseif prevTheme == "SANDWORM" then
    swWeight = 1.0 - t
  end
  if swWeight > 0.001 and world then
    local boss = world.currentBoss
    if boss and not boss.dead and boss.bossId == 5 then
      local m = boss.morphProgress
      if m == nil then m = (boss.phase == 2 or boss.isEnraged) and 1.0 or 0.0 end
      m = max(0, min(1, m))
      if boss.actionState == "DEATH_COLLAPSE" then
        local dp = max(0, min(1, boss.deathProgress or 0))
        if dp > 0.72 then
          local u = min(1, (dp - 0.72) / 0.28)
          m = m * (1.0 - u * u * (3 - 2 * u))
        end
      end
      local pm = m * m * (3 - 2 * m) * swWeight
      if pm > 0.001 then
        local s2 = SANDWORM_P2_SHADOW
        skewX = skewX + (s2.skewX - skewX) * pm
        flatY = flatY + (s2.flatY - flatY) * pm
        r = r + (s2.color[1] - r) * pm
        g = g + (s2.color[2] - g) * pm
        b = b + (s2.color[3] - b) * pm
        a = a + (s2.alpha - a) * pm
      end
    end
  end

  local reaperWeight = 0.0
  if curTheme == "REAPER" and prevTheme == "REAPER" then
    reaperWeight = 1.0
  elseif curTheme == "REAPER" then
    reaperWeight = t
  elseif prevTheme == "REAPER" then
    reaperWeight = 1.0 - t
  end
  if reaperWeight > 0.001 and world then
    local boss = world.currentBoss
    if boss and not boss.dead and boss.bossId == 3 then
      local rw2, rw3 = 0.0, 0.0
      local pc = boss.phaseCinematic
      if boss.isPhase3 then
        rw3 = 1.0
      elseif pc and pc.phase == 3 then
        rw3 = max(0, min(1, pc.morphProgress or 0))
        rw2 = boss.isEnraged and (1.0 - rw3) or 0.0
      elseif boss.isEnraged then
        rw2 = 1.0
      elseif pc and pc.phase == 2 then
        rw2 = max(0, min(1, pc.morphProgress or 0))
      end
      if boss.actionState == "DEATH_COLLAPSE" then
        local dp = max(0, min(1, boss.deathProgress or 0))
        if dp > 0.65 then
          local u = min(1, (dp - 0.65) / 0.30)
          local fade = 1.0 - u * u * (3 - 2 * u)
          rw2 = rw2 * fade
          rw3 = rw3 * fade
        end
      end
      local pm2 = rw2 * rw2 * (3 - 2 * rw2) * reaperWeight
      local pm3 = rw3 * rw3 * (3 - 2 * rw3) * reaperWeight
      if pm2 > 0.001 then
        local s2 = REAPER_P2_SHADOW
        skewX = skewX + (s2.skewX - skewX) * pm2
        flatY = flatY + (s2.flatY - flatY) * pm2
        r = r + (s2.color[1] - r) * pm2
        g = g + (s2.color[2] - g) * pm2
        b = b + (s2.color[3] - b) * pm2
        a = a + (s2.alpha - a) * pm2
      end
      if pm3 > 0.001 then
        local s3 = REAPER_P3_SHADOW
        skewX = skewX + (s3.skewX - skewX) * pm3
        flatY = flatY + (s3.flatY - flatY) * pm3
        r = r + (s3.color[1] - r) * pm3
        g = g + (s3.color[2] - g) * pm3
        b = b + (s3.color[3] - b) * pm3
        a = a + (s3.alpha - a) * pm3
      end
    end
  end

  return skewX, flatY, r, g, b, a
end

function M.resize(_w, _h)
  if shadowMapCanvas then
    shadowMapCanvas:release()
    shadowMapCanvas = nil
    shadowW, shadowH = 0, 0
  end
end

function M.onLowMemory()
  releaseBuffers()
end

local function findActiveShadowBoss(world)
  local boss = world and world.currentBoss
  if not boss and world and world.enemies then
    local list = world.enemies
    for i = 1, #list do
      if list[i] and list[i].isBoss then
        boss = list[i]
        break
      end
    end
  end
  if not boss or boss.dead or (boss.hp or 0) <= 0 then return nil end
  local st = boss.actionState
  if st == "SPAWN_INTRO" or st == "DEATH_COLLAPSE" or st == "TELEPORTING" then return nil end
  if boss.bossId == 5 then
    if boss.isSubmerged or st == "SUBTERRANEAN" or st == "BURROW_CHASE" or st == "BURROW_DIVE" or st == "BREACH_WINDUP"
      or st == "CATACLYSM_BREACH_WINDUP" or st == "CATACLYSM_DIVE" or st == "CATACLYSM_BURROW_REPOSITION" then
      return nil
    end
    return boss
  end
  if boss.bossId == 1 and (st == "MIST_DASH" or st == "MIST_DASH_PAUSE" or boss.mistState == "DASHING" or boss.mistState == "PIVOT") then
    return boss
  end
  if boss.isTargetable == false then return nil end
  if boss.bossId == 4 then return nil end
  return boss
end

function M.isBossShadowActive(world)
  return findActiveShadowBoss(world) ~= nil
end

local gargoyleShadowCtx = { fc = 0, skewX = 0.62, flatY = 0.36 }
local function drawGargoyleSilhouette(e, fc, alpha)
  local lg = love.graphics
  local gBuf = ensureGargoyleBuf()
  gargoyleMock.x = 0
  gargoyleMock.y = 0
  gargoyleMock.elevZ = 0
  gargoyleMock.emergeTimer = 0
  gargoyleMock.gargoyleState = "ORBIT"
  gargoyleMock.facing = e.facing or 1
  gargoyleMock.seed = e.seed or 0
  gargoyleMock.gargoyleVariant = e.gargoyleVariant or 1
  gargoyleMock.hitFlash = 0
  gargoyleMock.dead = false

  -- Capture clean gargoyle silhouette into dedicated scratch buffer
  local prevC = lg.getCanvas()
  local prevShader = lg.getShader()
  lg.push("all")
  lg.setShader()
  lg.setCanvas({ gBuf, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.translate(36, 42)
  lg.setBlendMode("alpha", "alphamultiply")
  vg.reset()
  vampireGargoyleRenderer.draw(gargoyleMock, fc, 1.0)
  vg.reset()
  lg.pop()
  lg.setCanvas(prevC and { prevC, stencil = true } or nil)
  lg.setShader(prevShader)

  local airH = max(0, e.elevZ or 18)
  local airScale = max(0.58, 1 - airH * 0.008)
  local skewX = gargoyleShadowCtx.skewX
  local flatY = gargoyleShadowCtx.flatY
  lg.setColor(1, 1, 1, max(0.50, alpha * airScale))
  lg.draw(gBuf, e.x + airH * skewX, e.y + 12 + airH * flatY, 0, airScale, -flatY * airScale, 36, 56, -skewX, 0)
end

local function drawSlagSilhouette(e, fc, alpha)
  local lg = love.graphics
  local sBuf = ensureSlagBuf()
  slagMock.x = 0
  slagMock.y = 0
  slagMock.radius = e.radius or 16
  slagMock.facing = e.facing or 1
  slagMock.seed = e.seed or 0
  slagMock.slagVariant = e.slagVariant or 1
  slagMock.slagState = "CHASE"
  slagMock.slagFuse = 0
  slagMock.hitFlash = 0
  slagMock.dead = false

  local prevC = lg.getCanvas()
  local prevShader = lg.getShader()
  lg.push("all")
  lg.setShader()
  lg.setCanvas({ sBuf, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.translate(24, 28)
  lg.setBlendMode("alpha", "alphamultiply")
  vg.reset()
  magmaSlagRenderer.draw(slagMock, fc, 1.0)
  vg.reset()
  lg.pop()
  lg.setCanvas(prevC and { prevC, stencil = true } or nil)
  lg.setShader(prevShader)

  local airH = 4
  local skewX = gargoyleShadowCtx.skewX
  local flatY = gargoyleShadowCtx.flatY
  lg.setColor(1, 1, 1, max(0.45, alpha))
  lg.draw(sBuf, e.x + airH * skewX, e.y + 12 + airH * flatY, 0, 1.0, -flatY, 24, 40, -skewX, 0)
end

function M.render(world, player, cam, frameCount, postfx)
  if not ready or not world or not cam then return end
  local lg = love.graphics
  local fc = frameCount or 0
  local skewX, flatY, sr, sg, sb, sa = M.getActiveShadowParams(world)
  local mobAlpha = deathAnimation.getMobFadeAlpha(world)
  local sw, sh = ensureShadowMap(cam.viewW, cam.viewH)
  local targetCanvas = lg.getCanvas()
  local theme = world.arenaTheme or environment.getTheme()

  local isDying = deathAnimation.isActive(world)
  local isDead = not not world.isGameOver
  local fallP = isDying and world.deathSeq.fallProgress or (isDead and 1.0 or 0)
  local evapP = isDying and world.deathSeq.evaporateProgress or 0
  local skelP = deathAnimation.getSkeletonProgress(world)
  local heroAlpha = max(0, min(1, (1 - evapP) * (1 - skelP)))
  local hasHero = (player ~= nil) and (heroAlpha > 0.02)

  -- Reuse shared 2x live hero sprite cache when alive; fall back to heroShadowBuf only while dying/dead
  local cachedHeroCanvas, cachedHeroAx, cachedHeroAy = nil, 0, 0
  if hasHero and not isDying and not isDead then
    cachedHeroCanvas, cachedHeroAx, cachedHeroAy = playerRenderer.getOrBakeHeroCanvas(
      player, player.characterKey or "KNIGHT", fc, world.bullets, false, false, false, 0, 0, false
    )
  end
  if hasHero and not cachedHeroCanvas then
    local hBuf = ensureHeroBuf()
    lg.push("all")
    lg.setShader()
    lg.setCanvas({ hBuf, stencil = true })
    lg.clear(0, 0, 0, 0)
    lg.origin()
    lg.translate(48 - player.x, 58 - player.y)
    lg.setBlendMode("alpha", "alphamultiply")
    vg.reset()
    playerRenderer.drawPlayerSilhouetteBody(player, player.characterKey or "KNIGHT", fc, world.bullets, false, isDying or isDead, isDead, fallP, evapP)
    vg.reset()
    lg.pop()
  end

  -- Pre-capture active procedural boss silhouette (only when alive & visible in world)
  local boss = findActiveShadowBoss(world)
  if boss and boss.bossId ~= 5 then
    local bBuf = ensureBossBuf()
    lg.push("all")
    lg.setShader()
    lg.setCanvas({ bBuf, stencil = true })
    lg.clear(0, 0, 0, 0)
    lg.origin()
    lg.translate(256 - boss.x, 288 - boss.y)
    lg.setBlendMode("alpha", "alphamultiply")
    vg.reset()
    boss._isShadowPass = true
    pcall(bossRegistry.drawBoss, boss, fc, nil)
    boss._isShadowPass = nil
    vg.reset()
    lg.pop()
  end

  -- Pass 1: Draw ALL cast silhouettes into half-res shadowMapCanvas (alpha fuses cleanly without overlap darkening)
  lg.push("all")
  lg.setCanvas(shadowMapCanvas)
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.scale(sw / max(1, cam.viewW), sh / max(1, cam.viewH))
  lg.scale(cam.zoom, cam.zoom)
  local rx, ry = cam.getLatchedRenderOffset()
  lg.translate(rx, ry)
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setShader(silShader)

  -- 1A. Solid world structures (cached HiDPI sprites, fading smoothly across arena transitions)
  local structTheme, structAlpha = environment.getActiveStructureDrawState(theme)
  if structTheme and structAlpha > 0.005 then
    local structs, count = arenaObstacles.getVisibleStructures(structTheme, cam)
    if count > 0 then
      silShader:send("u_alphaMin", 0.22 * structAlpha)
      silShader:send("u_alphaMax", 0.55 * structAlpha)
      for i = 1, count do
        local s = structs[i]
        local sp = structureRenderer.getCachedSprite(s, structTheme)
        if sp then
          local groundY = (s.kind == "arch_lintel") and (s.y + 20) or (s.baseY or s.y)
          local oyFoot = sp.oy + (groundY - s.y)
          local fadeA = max(0.55, structureRenderer.getFadeAlpha(s)) * structAlpha
          lg.setColor(1, 1, 1, fadeA)
          lg.draw(sp.canvas, s.x, groundY, 0, 1.0, -flatY, sp.ox, oyFoot, -skewX, 0)
        end
      end
    end
  end

  -- 1B. All 25 common mobs & 16 minibosses (GPU SpriteBatch) + Vampire Gargoyles
  if mobAlpha > 0.005 then
    gargoyleShadowCtx.fc = fc
    gargoyleShadowCtx.skewX = skewX
    gargoyleShadowCtx.flatY = flatY
    silShader:send("u_alphaMin", 0.20)
    silShader:send("u_alphaMax", 0.55)
    hordeRenderer.drawSilhouetteShadows(world, cam, fc, mobAlpha, skewX, flatY, drawGargoyleSilhouette, drawSlagSilhouette)
  end

  -- 1C. Active hero silhouette
  if hasHero then
    silShader:send("u_alphaMin", 0.42)
    silShader:send("u_alphaMax", 0.72)
    lg.setColor(1, 1, 1, heroAlpha)
    if cachedHeroCanvas then
      lg.draw(cachedHeroCanvas, player.x, player.y + 15, 0, 1.0, -flatY, cachedHeroAx, cachedHeroAy + 15, -skewX, 0)
    elseif heroShadowBuf then
      lg.draw(heroShadowBuf, player.x, player.y + 15, 0, 1.0, -flatY, 48, 73, -skewX, 0)
    end
  end

  -- 1D. Active boss silhouette
  if boss and mobAlpha > 0.005 then
    if boss.bossId == 5 then
      lg.setShader()
      apophisRenderer.drawShadowMapSilhouettes(boss, skewX, flatY, mobAlpha)
      lg.setShader(silShader)
    elseif bossShadowBuf then
      if boss.bossId == 2 and boss.pillars and #boss.pillars > 0 then
        lg.setShader()
        abyssalMonolithPropsRenderer.drawPillarShadowSilhouettes(boss, skewX, flatY, mobAlpha)
        lg.setShader(silShader)
      end
      silShader:send("u_alphaMin", 0.48)
      silShader:send("u_alphaMax", 0.78)
      local bId = boss.bossId or 1
      local bossFootOff = (bId == 2 and 68) or (bId == 3 and 133) or (bId == 4 and 46) or 44
      local airOff = (bId == 3 and 2) or ((bId == 4 or bId == 2) and 10) or 6
      local shadowMul = 1.0
      if bId == 1 then
        local st = boss.actionState
        if st == "MIST_DASH" or boss.mistState == "DASHING" then
          shadowMul = 0.68
          airOff = 12
        elseif st == "MIST_DASH_PAUSE" or boss.mistState == "PIVOT" then
          shadowMul = 0.72
          airOff = 9
        elseif st == "MIST_BRAKE" then
          local bp = (boss.mistBrakeProgress ~= nil) and max(0, min(1, boss.mistBrakeProgress))
            or max(0, min(1, 1 - (boss.actionTimer or 0) / max(1, boss.mistBrakeDuration or 20)))
          local rf = min(1, bp / 0.68)
          rf = rf * rf * (3 - 2 * rf)
          shadowMul = 0.64 + 0.36 * rf
          airOff = 10 - 4 * rf
        end
      end
      lg.setColor(1, 1, 1, mobAlpha * shadowMul)
      lg.draw(bossShadowBuf, boss.x + airOff * skewX, boss.y + bossFootOff + airOff * flatY, 0, 1.0, -flatY, 256, 288 + bossFootOff, -skewX, 0)
    end
  end
  lg.pop()

  -- Pass 2: Composite shadowMapCanvas ONCE onto targetCanvas with 5-tap soft penumbra & biome color
  lg.setCanvas(targetCanvas and { targetCanvas, stencil = true } or nil)
  lg.push("all")
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  lg.setShader(compShader)
  texelVec[1], texelVec[2] = 1 / sw, 1 / sh
  compShader:send("u_texelSize", texelVec)
  colorVec[1], colorVec[2], colorVec[3] = sr, sg, sb
  compShader:send("u_shadowColor", colorVec)
  compShader:send("u_shadowAlpha", sa)

  if postfx and postfx.isCapturingWorld and postfx.isCapturingWorld() then
    local csx, csy = postfx.getCaptureScale()
    local lw, lh = postfx.getCaptureLogicalDimensions()
    lg.origin()
    lg.scale(csx, csy)
    lg.draw(shadowMapCanvas, 0, 0, 0, lw / sw, lh / sh)
  else
    lg.origin()
    lg.draw(shadowMapCanvas, 0, 0, 0, cam.viewW / sw, cam.viewH / sh)
  end
  lg.setShader()
  lg.pop()

  -- Tight ground Contact AO beneath hero boots so character stays firmly anchored to the ground
  if hasHero then
    cam.applyLatchedWorldTransform()
    local stretch = isDying and (1.0 + fallP * 0.55) or 1.0
    lg.setColor(sr, sg, sb, 0.28 * heroAlpha)
    lg.ellipse("fill", player.x, player.y + 15 + (isDying and fallP * 2 or 0), 10 * stretch, 4.2, 18)
    lg.setColor(1, 1, 1, 1)
    cam.popWorldTransform()
  end
end

-- Self-contained unit smoke test (avoids adding LuaJIT upvalues to main.lua)
function M.runUnitTest(worldPipeline, graphicsQuality)
  local lg = love.graphics
  local worldMod = require("src.state.world")
  local playerMod = require("src.entities.player")
  local spawner = require("src.entities.spawner")
  local combat = require("src.systems.combat")
  local prevC = lg.getCanvas()
  local testC = nil
  local ok, err = pcall(function()
    assert(ready == true, "shadowSystem must be initialized and ready")
    local expected = { "CEMETERY", "VAMPIRE", "DESERT", "SANDWORM", "ASHLANDS", "MONOLITH", "HIGHLANDS", "REAPER", "SANCTUARY", "ABYSS" }
    for _, t in ipairs(expected) do
      local prof = BIOME_PROFILES[t]
      assert(prof and prof.skewX and prof.flatY and prof.color and prof.alpha, "Missing shadow profile for biome " .. t)
    end
    testC = lg.newCanvas(640, 360, { msaa = 0, dpiscale = 1 })
    local qCam = {
      x = -320, y = -180, viewW = 640, viewH = 360, camViewW = 640, camViewH = 360, zoom = 1.0, baseZoom = 1.0,
      getLatchedRenderOffset = function() return 320, 180 end,
      applyLatchedWorldTransform = function() lg.push(); lg.translate(320, 180) end,
      popWorldTransform = function() lg.pop() end,
    }
    graphicsQuality.setVisualQuality("high")

    local sw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    playerMod.reset("KNIGHT")
    sw.enemies = {
      spawner.spawnEnemy(sw, worldMod, "ZOMBIE", -40, 10),
      spawner.spawnEnemy(sw, worldMod, "BAT", 60, -25),
      spawner.spawnEnemy(sw, worldMod, "ZOMBIE_ALPHA", 95, 25),
    }
    sw.enemies[1].facing = -1
    environment.setThemeImmediate("CEMETERY")
    lg.setCanvas({ testC, stencil = true })
    lg.clear(0, 0, 0, 1)
    lg.setShader()
    lg.setBlendMode("alpha", "alphamultiply")
    vg.reset()
    assert(worldPipeline.runGroundShadowsPass(sw, playerMod.player, qCam, 30) == true, "CEMETERY shadow pass must execute")
    assert(shadowMapCanvas ~= nil, "shadowMapCanvas must be allocated after High shadow pass")
    local bm1 = lg.getBlendMode()
    assert(lg.getShader() == nil and bm1 == "alpha" and math.abs(vg.getAlpha() - 1) < 1e-4, "State leak after CEMETERY shadow pass")

    local bw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local b1 = spawner.spawnBoss(bw, playerMod.player, 1, nil, qCam, combat)
    b1.actionState = "CHASE"
    b1.isTargetable = true
    local garg = spawner.spawnEnemy(bw, worldMod, "VAMPIRE_GARGOYLE", 80, -30)
    if garg then garg.elevZ = 18; garg.emergeTimer = 0 end
    environment.setThemeImmediate("VAMPIRE")
    lg.setCanvas({ testC, stencil = true })
    lg.clear(0, 0, 0, 1)
    assert(worldPipeline.runGroundShadowsPass(bw, playerMod.player, qCam, 45) == true, "VAMPIRE boss shadow pass must execute")
    assert(lg.getShader() == nil, "Shader leak after VAMPIRE boss shadow pass")

    -- Boss 1 MIST_DASH transition shadow states (clean silhouettes, no distant afterimages or flag leak)
    local b1MistCases = {
      { actionState = "WINDUP", currentSkill = "MIST_DASH", mistState = "IDLE", isTargetable = true, aimAngle = 0, mistWindupProgress = 0.72 },
      { actionState = "MIST_DASH", mistState = "DASHING", isTargetable = false, mistAngle = 0.35, mistDashProgress = 0.45, afterimages = { { x = b1.x - 160, y = b1.y, facing = 1, angle = 0.35, life = 10, maxLife = 16 } } },
      { actionState = "MIST_DASH_PAUSE", mistState = "PIVOT", isTargetable = false, mistAngle = 0, aimAngle = 2.45, mistPauseProgress = 0.50 },
      { actionState = "MIST_BRAKE", mistState = "IDLE", isTargetable = true, mistAngle = 0, mistBrakeProgress = 0.45 },
    }
    for _, mc in ipairs(b1MistCases) do
      b1.actionState = mc.actionState
      b1.currentSkill = mc.currentSkill
      b1.mistState = mc.mistState
      b1.isTargetable = mc.isTargetable
      b1.mistAngle = mc.mistAngle or 0
      b1.aimAngle = mc.aimAngle or 0
      b1.mistWindupProgress = mc.mistWindupProgress or 0
      b1.mistDashProgress = mc.mistDashProgress or 0
      b1.mistPauseProgress = mc.mistPauseProgress or 0
      b1.mistBrakeProgress = mc.mistBrakeProgress or 0
      b1.afterimages = mc.afterimages or {}
      b1.afterImages = b1.afterimages
      assert(M.isBossShadowActive(bw) == true, "Boss 1 " .. mc.actionState .. " must cast shadow")
      lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
      assert(worldPipeline.runGroundShadowsPass(bw, playerMod.player, qCam, 45) == true, "Boss 1 " .. mc.actionState .. " shadow pass failed")
      assert(b1._isShadowPass == nil, "Boss 1 _isShadowPass must be cleared after " .. mc.actionState)
      assert(lg.getShader() == nil, "Shader leak after Boss 1 " .. mc.actionState .. " shadow pass")
    end
    b1.actionState = "CHASE"; b1.mistState = "IDLE"; b1.isTargetable = true; b1.afterimages = {}; b1.afterImages = {}

    -- Boss 5 (Apófis) in SANDWORM: dynamic airborne shadow on DUNE_LEAP, hidden when submerged
    local w5 = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
    w5.currentBoss = { bossId = 5, x = 0, y = 0, hp = 46500, maxHp = 46500, actionState = "DUNE_LEAP", isTargetable = false, poseKind = "dune_leap" }
    assert(M.isBossShadowActive(w5) == true, "Boss 5 DUNE_LEAP must cast dynamic shadow")
    environment.setThemeImmediate("SANDWORM")
    local skN, _, _, _, _, alN = M.getActiveShadowParams()
    assert(math.abs(skN - 0.88) < 1e-3 and math.abs(alN - 0.47) < 1e-3, "SANDWORM getActiveShadowParams(nil) must return F1 base")
    w5.currentBoss.morphProgress = 0.0; w5.currentBoss.phase = 1; w5.currentBoss.isEnraged = false
    local sk0, _, _, _, _, al0 = M.getActiveShadowParams(w5)
    assert(math.abs(sk0 - 0.88) < 1e-3 and math.abs(al0 - 0.47) < 1e-3, "SANDWORM F1 shadow params mismatch")
    w5.currentBoss.morphProgress = 1.0; w5.currentBoss.phase = 2; w5.currentBoss.isEnraged = true
    local sk2, _, _, _, _, al2 = M.getActiveShadowParams(w5)
    assert(sk2 > 0.98 and al2 > 0.50, "SANDWORM F2 shadow must elongate and deepen contrast")
    w5.currentBoss.morphProgress = 0.0; w5.currentBoss.phase = 1; w5.currentBoss.isEnraged = false

    -- REAPER P1/P2/P3 shadow evolution check
    environment.setThemeImmediate("REAPER")
    local wRp = { currentBoss = { bossId = 3, isEnraged = false, isPhase3 = false, dead = false } }
    local rsk1, _, _, _, _, ral1 = M.getActiveShadowParams(wRp)
    wRp.currentBoss.isEnraged = true
    local rsk2, _, _, _, _, ral2 = M.getActiveShadowParams(wRp)
    wRp.currentBoss.isPhase3 = true
    local rsk3, _, _, _, _, ral3 = M.getActiveShadowParams(wRp)
    assert(rsk2 > rsk1 and ral2 > ral1 and rsk3 > rsk2 and ral3 > ral2, "REAPER shadow must elongate and deepen across P1 -> P2 -> P3")
    environment.setThemeImmediate("SANDWORM")
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    assert(worldPipeline.runGroundShadowsPass(w5, playerMod.player, qCam, 60) == true, "SANDWORM Boss 5 shadow pass must execute")
    assert(lg.getShader() == nil and (lg.getBlendMode()) == "alpha", "State leak after Boss 5 shadow pass")
    w5.currentBoss.actionState = "SUBTERRANEAN"; w5.currentBoss.isSubmerged = true
    assert(M.isBossShadowActive(w5) == false, "Submerged Boss 5 must hide shadow")
    w5.currentBoss.actionState = "CATACLYSM_DIVE"; w5.currentBoss.isSubmerged = false
    assert(M.isBossShadowActive(w5) == false, "Boss 5 CATACLYSM_DIVE must hide shadow")
    w5.currentBoss.actionState = "CATACLYSM_BURROW_REPOSITION"; w5.currentBoss.isSubmerged = true
    assert(M.isBossShadowActive(w5) == false, "Boss 5 CATACLYSM_BURROW_REPOSITION must hide shadow")

    -- Boss 5 Phase 2 cylindrical shadow (facing=-1 dune_leap & coil_s) + head->tail DEATH_COLLAPSE silhouette
    for _, pk in ipairs({ "dune_leap", "coil_s" }) do
      w5.currentBoss.isSubmerged = false
      w5.currentBoss.phase = 2
      w5.currentBoss.morphProgress = 1.0
      w5.currentBoss.facing = -1
      w5.currentBoss.actionState = (pk == "dune_leap") and "DUNE_LEAP" or "CHASE"
      w5.currentBoss.poseKind = pk
      w5.currentBoss.segments = nil
      assert(M.isBossShadowActive(w5) == true, "Boss 5 P2 " .. pk .. " must cast dynamic shadow")
      lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
      assert(worldPipeline.runGroundShadowsPass(w5, playerMod.player, qCam, 64) == true, "Boss 5 P2 " .. pk .. " shadow pass failed")
      assert(lg.getShader() == nil and (lg.getBlendMode()) == "alpha", "State leak after Boss 5 P2 " .. pk .. " shadow pass")
    end
    lg.setCanvas({ testC, stencil = true }); lg.clear(0, 0, 0, 1)
    lg.setShader(); lg.setBlendMode("alpha", "alphamultiply"); lg.setColor(1, 1, 1, 1)
    apophisRenderer.drawShadowMapSilhouettes({
      bossId = 5, x = 0, y = 0, facing = -1, phase = 2, morphProgress = 1.0,
      actionState = "DEATH_COLLAPSE", deathProgress = 0.60, poseKind = "coil_s",
    }, 0.88, 0.30, 1.0)
    assert(lg.getShader() == nil and (lg.getBlendMode()) == "alpha", "State leak after Boss 5 DEATH_COLLAPSE silhouette")

    -- Offscreen hitFlash pixel uniformity check (P1 open/closed, Ecdise, P2 open/closed)
    local flashC = lg.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })
    local flashOk, flashErr = pcall(function()
      local cases = {
        { lbl = "p1_open",   m = 0.0, jaw = 0.9, facing =  1 },
        { lbl = "p1_closed", m = 0.0, jaw = 0.0, facing = -1 },
        { lbl = "ecdise",    m = 0.5, jaw = 0.7, facing =  1 },
        { lbl = "p2_open",   m = 1.0, jaw = 0.8, facing =  1 },
        { lbl = "p2_closed", m = 1.0, jaw = 0.0, facing = -1 },
      }
      for _, c in ipairs(cases) do
        lg.setCanvas({ flashC, stencil = true })
        lg.clear(0, 0, 0, 0)
        lg.origin()
        lg.setShader()
        lg.setBlendMode("alpha", "alphamultiply")
        lg.setColor(1, 1, 1, 1)
        vg.reset()
        apophisRenderer.draw({
          bossId = 5, x = 256, y = 128, facing = c.facing,
          poseKind = "coil_s", morphProgress = c.m, jawOpen = c.jaw,
          hitFlash = 7, drawShadows = false,
        }, 45, nil)
        vg.reset()
        lg.setCanvas()
        local img = flashC:newImageData()
        local drawn, bad = 0, 0
        local badR, badG, badB, badA, badX, badY = 0, 0, 0, 0, -1, -1
        for py = 0, 255, 2 do
          for px = 0, 511, 2 do
            local r, g, b, a = img:getPixel(px, py)
            if a > 0.10 then
              drawn = drawn + 1
              if math.abs(r - g) >= 0.03 or math.abs(g - b) >= 0.03 or r < a * 0.90 then
                bad = bad + 1
                if bad == 1 then badR, badG, badB, badA, badX, badY = r, g, b, a, px, py end
              end
            end
          end
        end
        img:release()
        assert(drawn > 50, "hitFlash case " .. c.lbl .. " drew too few pixels: " .. tostring(drawn))
        assert(bad == 0, string.format("hitFlash case %s has %d non-white pixels (first @%d,%d rgba=%.3f,%.3f,%.3f,%.3f)", c.lbl, bad, badX, badY, badR, badG, badB, badA))
      end
    end)
    flashC:release()
    assert(flashOk, tostring(flashErr))
  end)
  lg.setShader()
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  vg.reset()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  if testC then testC:release() end
  graphicsQuality.setVisualQuality("medium")
  M.onLowMemory()
  environment.setThemeImmediate("CEMETERY")
  collectgarbage("collect")
  if not ok then print("[UNIT PHASE4 SHADOW ERR]", tostring(err)) end
  return ok
end

return M
