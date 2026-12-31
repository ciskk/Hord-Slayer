-- love-app/src/render/ultButtonRenderer.lua
-- 1:1 GPU vector port of src/render/ultButtonRenderer.js + HERO_ULT_CHASSIS_SVG (src/config/heroProfiles.js)
-- 5 exclusive hero architectures: KNIGHT (Cathedral), MAGE (Volcano), ROGUE (Void Eclipse),
-- BARBARIAN (Primal Blood Totem w/ Lub-Dub heartbeat), ALCHEMIST (Caustic Crucible + Pressure Gauge + Steam).
-- Zero per-frame GC: pre-compiled gradients, reusable descriptors, and 36-slot static particle pool.

local vg = require("src.render.vg")
local vectorIcons = require("src.ui.vectorIcons")
local theme = require("src.ui.theme")
local i18n = require("src.core.i18n")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local cos = math.cos
local sin = math.sin
local rad = math.rad
local random = math.random
local PI = math.pi
local TAU = PI * 2

local BUTTON_RADIUS = 36
local MAX_PARTICLES = 36

local COL_EMB_LOCKED = { 100/255, 116/255, 139/255 }
local COL_BADGE_READY = { 1, 1, 1, 1 }
local COL_BADGE_CD = { 226/255, 232/255, 240/255, 1 }
local cachedSpaceLang, cachedSpaceLabel = nil, nil
local lastCdTenths, lastCdStr = nil, "0.0s"

-- Precomputed 12 solar monstrance rays for Sir Roland
local SOLAR_RAYS = {}
for i = 0, 11 do
  local a = (i * TAU) / 12
  SOLAR_RAYS[i + 1] = { cos = cos(a), sin = sin(a), isMajor = (i % 3 == 0) }
end

-- Hero key normalization
local function normalizeHero(heroKey)
  local k = tostring(heroKey or "KNIGHT"):upper()
  if k == "PALADIN" then return "KNIGHT"
  elseif k == "WARRIOR" then return "ROGUE"
  elseif k == "MAGE" or k == "ROGUE" or k == "BARBARIAN" or k == "ALCHEMIST" or k == "KNIGHT" then return k
  end
  return "KNIGHT"
end

-- Hero visual profiles (matches heroProfiles.js + hud.css)
local HERO_PROFILES = {
  KNIGHT = {
    theme      = { 241/255, 196/255,  15/255 },
    emblem     = { 241/255, 196/255,  15/255 },
    ring       = { 241/255, 196/255,  15/255 },
    halo       = { 241/255, 196/255,  15/255, 0.45 },
    flare      = { 1.00, 1.00, 1.00 },
    burst      = { 241/255, 196/255,  15/255 },
    burstType  = "spark",
    badgeTop   = {  28/255,  34/255,  48/255 },
    badgeBot   = {  12/255,  15/255,  23/255 },
    badgeBdr   = { 212/255, 175/255,  55/255, 0.55 },
  },
  MAGE = {
    theme      = { 255/255, 118/255, 117/255 },
    emblem     = { 255/255, 118/255, 117/255 },
    ring       = { 230/255, 126/255,  34/255 },
    halo       = { 230/255, 126/255,  34/255, 0.55 },
    flare      = { 255/255, 118/255, 117/255 },
    burst      = { 230/255, 126/255,  34/255 },
    burstType  = "ember",
    badgeTop   = {  43/255,  17/255,  21/255 },
    badgeBot   = {  16/255,   6/255,   8/255 },
    badgeBdr   = { 230/255, 126/255,  34/255, 0.55 },
  },
  ROGUE = {
    theme      = { 192/255, 132/255, 252/255 },
    emblem     = { 192/255, 132/255, 252/255 },
    ring       = { 192/255, 132/255, 252/255 },
    halo       = { 168/255,  85/255, 247/255, 0.50 },
    flare      = {  56/255, 189/255, 248/255 },
    burst      = { 168/255,  85/255, 247/255 },
    burstType  = "spark",
    badgeTop   = {  31/255,  21/255,  48/255 },
    badgeBot   = {  10/255,   6/255,  20/255 },
    badgeBdr   = { 192/255, 132/255, 252/255, 0.55 },
  },
  BARBARIAN = {
    theme      = { 231/255,  76/255,  60/255 },
    emblem     = { 231/255,  76/255,  60/255 },
    ring       = { 231/255,  76/255,  60/255 },
    halo       = { 231/255,  76/255,  60/255, 0.60 },
    flare      = { 255/255, 118/255, 117/255 },
    burst      = { 231/255,  76/255,  60/255 },
    burstType  = "spark",
    badgeTop   = {  45/255,  14/255,  17/255 },
    badgeBot   = {  18/255,   4/255,   6/255 },
    badgeBdr   = { 231/255,  76/255,  60/255, 0.55 },
  },
  ALCHEMIST = {
    theme      = { 155/255,  89/255, 182/255 },
    emblem     = { 0.76,    0.48,    0.90 }, -- brightened to match CSS brightness(1.25)
    ring       = { 155/255,  89/255, 182/255 },
    halo       = { 168/255,  85/255, 247/255, 0.55 },
    flare      = { 214/255, 162/255, 232/255 },
    burst      = { 155/255,  89/255, 182/255 },
    burstType  = "bubble",
    badgeTop   = {  36/255,  16/255,  44/255 },
    badgeBot   = {  12/255,   4/255,  16/255 },
    badgeBdr   = { 155/255,  89/255, 182/255, 0.55 },
  },
}

-- =========================================================================
-- PRE-COMPILED GRADIENTS (heroProfiles.js:136-441 + ultButtonRenderer.js)
-- =========================================================================

local G_GOLD_BEVEL = vg.linearGradientCompiled(-34, -34, 34, 34, vg.compileStops({
  { 0.00, "#fff0b3" }, { 0.25, "#d4af37" }, { 0.55, "#7a5416" }, { 0.80, "#b89330" }, { 1.00, "#2a1a05" },
}))
local G_STEEL_CHASSIS = vg.linearGradientCompiled(-34, -34, 34, 34, vg.compileStops({
  { 0.00, "#2c3345" }, { 0.50, "#141824" }, { 1.00, "#080a10" },
}))
local G_CORE_KNIGHT = vg.radialGradientCompiled(0, 0, 0, 0, 0, 22.6, vg.compileStops({
  { 0.00, "#1a2030" }, { 0.70, "#0c0f18" }, { 1.00, "#040609" },
}))

local G_MAGE_MAGMA = vg.linearGradientCompiled(-34, -34, 34, 34, vg.compileStops({
  { 0.00, "#fff275" }, { 0.30, "#ff7675" }, { 0.70, "#d63031" }, { 1.00, "#4a0e10" },
}))
local G_MAGE_OBS = vg.linearGradientCompiled(-34, -34, 34, 34, vg.compileStops({
  { 0.00, "#2c1417" }, { 0.50, "#14080a" }, { 1.00, "#080203" },
}))
local G_CORE_MAGE = vg.radialGradientCompiled(0, 0, 0, 0, 0, 22.6, vg.compileStops({
  { 0.00, "#3a0d11" }, { 0.70, "#190406" }, { 1.00, "#080102" },
}))

local G_ROGUE_SILVER = vg.linearGradientCompiled(-34, -34, 34, 34, vg.compileStops({
  { 0.00, "#f8fafc" }, { 0.40, "#94a3b8" }, { 0.80, "#475569" }, { 1.00, "#1e2230" },
}))
local G_ROGUE_VOID = vg.linearGradientCompiled(-34, -34, 34, 34, vg.compileStops({
  { 0.00, "#2a163d" }, { 0.50, "#120c1d" }, { 1.00, "#050308" },
}))
local G_CORE_ROGUE = vg.radialGradientCompiled(0, 0, 0, 0, 0, 22.6, vg.compileStops({
  { 0.00, "#241038" }, { 0.70, "#0e0618" }, { 1.00, "#040207" },
}))

local G_BARB_IRON = vg.linearGradientCompiled(-34, -34, 34, 34, vg.compileStops({
  { 0.00, "#47535e" }, { 0.50, "#241a16" }, { 1.00, "#0f0907" },
}))
local G_BARB_BONE = vg.linearGradientCompiled(-36, -36, 36, 36, vg.compileStops({
  { 0.00, "#f5eee1" }, { 0.45, "#dfd3b7" }, { 0.85, "#8a735c" }, { 1.00, "#3d2a1d" },
}))
local G_CORE_BARB = vg.radialGradientCompiled(0, 0, 0, 0, 0, 22.6, vg.compileStops({
  { 0.00, "#3d0a0d" }, { 0.70, "#1c0406" }, { 1.00, "#080102" },
}))

local G_ALCH_BRASS = vg.linearGradientCompiled(-34, -34, 34, 34, vg.compileStops({
  { 0.00, "#ead0a1" }, { 0.40, "#bc966a" }, { 0.80, "#8a5d3b" }, { 1.00, "#3d2616" },
}))
local G_ALCH_IRON = vg.linearGradientCompiled(-34, -34, 34, 34, vg.compileStops({
  { 0.00, "#2a1835" }, { 0.50, "#140b1a" }, { 1.00, "#08030b" },
}))
local G_CORE_ALCH = vg.radialGradientCompiled(0, 0, 0, 0, 0, 22.6, vg.compileStops({
  { 0.00, "#2c0c38" }, { 0.70, "#15041c" }, { 1.00, "#07010a" },
}))

-- Core fluid gradients (mutable coords, stopsId preserved since stops don't change)
local G_LAVA_FLUID = vg.linearGradientCompiled(0, -22, 0, 22, vg.compileStops({
  { 0.00, "#ffffff" }, { 0.15, "#f1c40f" }, { 0.55, "#e67e22" }, { 1.00, "#962d1d" },
}))
local G_BLOOD_FLUID = vg.linearGradientCompiled(0, -22, 0, 22, vg.compileStops({
  { 0.00, "#ff7675" }, { 0.30, "#d63031" }, { 1.00, "#4a080a" },
}))
local G_ACID_FLUID = vg.linearGradientCompiled(0, -22, 0, 22, vg.compileStops({
  { 0.00, "#f3e8ff" }, { 0.20, "#d6a2e8" }, { 0.55, "#9b59b6" }, { 0.85, "#6c218a" }, { 1.00, "#2c0b38" },
}))

-- Glass sheen 3D lens overlay
local G_GLASS_SHEEN = vg.linearGradientCompiled(-20, -20, 14, 14, vg.compileStops({
  { 0.00, { 1, 1, 1, 0.26 } }, { 0.38, { 1, 1, 1, 0.06 } }, { 0.62, { 1, 1, 1, 0.0 } },
}))

-- Dynamic radial halo descriptor (mutated in place, stopsId = nil)
local G_HALO_DYN = vg.radialGradient(0, 0, 26, 0, 0, 56, {
  { 0.00, { 1, 1, 1, 0.45 } },
  { 0.55, { 1, 1, 1, 0.18 } },
  { 1.00, { 0, 0, 0, 0.00 } },
})
G_HALO_DYN.stopsId = nil

-- Dynamic ready flare pop descriptor
local G_FLARE_POP = vg.radialGradient(0, 0, 2, 0, 0, 48, {
  { 0.00, { 1, 1, 1, 0.95 } },
  { 0.35, { 1, 1, 1, 0.65 } },
  { 1.00, { 1, 1, 1, 0.00 } },
})
G_FLARE_POP.stopsId = nil

-- Reusable key badge gradient descriptor
local G_BADGE_BG = vg.linearGradient(0, 0, 0, 16, {
  { 0.00, { 0.11, 0.13, 0.19, 0.96 } },
  { 1.00, { 0.05, 0.06, 0.09, 0.96 } },
})
G_BADGE_BG.stopsId = nil

-- Reusable outer shadow halo
local G_SOFT_SHADOW = vg.radialGradientCompiled(0, 0, 24, 0, 0, 50, vg.compileStops({
  { 0.00, { 0, 0, 0, 0.52 } },
  { 0.70, { 0, 0, 0, 0.22 } },
  { 1.00, { 0, 0, 0, 0.00 } },
}))

-- =========================================================================
-- STATIC 36-SLOT PARTICLE POOL + STATE (Zero GC)
-- =========================================================================

local currentHeroKey = "KNIGHT"
local activeParticleCount = 0
local smoothGaugeAngle = 0
local simFrame = 0
local particlePool = {}
for i = 1, MAX_PARTICLES do
  particlePool[i] = {
    active = false,
    x = 0, y = 0,
    vx = 0, vy = 0,
    size = 2,
    life = 0, maxLife = 1,
    r = 1, g = 1, b = 1,
    alpha = 1,
    ptype = "spark",
  }
end

local triggerFlare = {
  active = false,
  radius = 0,
  maxRadius = 75,
  alpha = 0,
  r = 1, g = 1, b = 1,
}

local function spawnParticle(x, y, vx, vy, size, life, r, g, b, ptype)
  for i = 1, MAX_PARTICLES do
    local p = particlePool[i]
    if not p.active then
      p.active = true
      activeParticleCount = activeParticleCount + 1
      p.x = x; p.y = y
      p.vx = vx; p.vy = vy
      p.size = size
      p.life = life; p.maxLife = life
      p.r = r; p.g = g; p.b = b
      p.alpha = 1
      p.ptype = ptype or "spark"
      return p
    end
  end
  return nil
end

function M.setHero(heroKey)
  currentHeroKey = normalizeHero(heroKey)
  for i = 1, MAX_PARTICLES do
    particlePool[i].active = false
  end
  activeParticleCount = 0
  smoothGaugeAngle = 0
  triggerFlare.active = false
end

function M.triggerBurst(heroKey)
  local hk = normalizeHero(heroKey or currentHeroKey)
  local prof = HERO_PROFILES[hk] or HERO_PROFILES.KNIGHT
  triggerFlare.active = true
  triggerFlare.radius = 12
  triggerFlare.maxRadius = 75
  triggerFlare.alpha = 1.0
  triggerFlare.r, triggerFlare.g, triggerFlare.b = prof.flare[1], prof.flare[2], prof.flare[3]

  local br, bg, bb = prof.burst[1], prof.burst[2], prof.burst[3]
  local pType = prof.burstType
  local count = 18
  for i = 0, count - 1 do
    local ang = (i * TAU) / count + (random() * 0.3 - 0.15)
    local spd = 2.2 + random() * 3.5
    spawnParticle(
      cos(ang) * (BUTTON_RADIUS - 4),
      sin(ang) * (BUTTON_RADIUS - 4),
      cos(ang) * spd,
      sin(ang) * spd,
      2.0 + random() * 2.5,
      0.8 + random() * 0.4,
      br, bg, bb, pType
    )
  end
end

function M.update(dt, player)
  local dtFactor = min(3.0, max(0.0, (dt or 0.016) * 60))
  simFrame = simFrame + 1

  if player and player.characterKey then
    local hk = normalizeHero(player.characterKey)
    if hk ~= currentHeroKey then
      M.setHero(hk)
    end
  end

  local cdCur = player and max(0, player.skillCd or 0) or 0
  local cdMax = player and max(1, player.skillMaxCd or 420) or 420
  local isReady = (cdCur <= 0)
  local progress = max(0, min(1, 1 - (cdCur / cdMax)))

  -- Update existing particles
  if activeParticleCount > 0 then
    for i = 1, MAX_PARTICLES do
      local p = particlePool[i]
      if p.active then
        p.x = p.x + p.vx * dtFactor
        p.y = p.y + p.vy * dtFactor
        p.life = p.life - 0.025 * dtFactor
        if p.ptype == "bubble" then
          p.vx = p.vx + sin(p.life * 12) * 0.1 * dtFactor
          p.vy = p.vy * (0.98 ^ dtFactor)
        elseif p.ptype == "steam" then
          p.size = p.size + 0.15 * dtFactor
          local d = 0.94 ^ dtFactor
          p.vx = p.vx * d; p.vy = p.vy * d
        elseif p.ptype == "ember" then
          p.vx = p.vx + (random() - 0.5) * 0.15 * dtFactor
          p.vy = p.vy - 0.04 * dtFactor
        else
          local d = 0.95 ^ dtFactor
          p.vx = p.vx * d; p.vy = p.vy * d
        end
        p.alpha = max(0, p.life / max(0.001, p.maxLife))
        if p.life <= 0 then
          p.active = false
          activeParticleCount = max(0, activeParticleCount - 1)
        end
      end
    end
  end

  -- Trigger flare shockwave
  if triggerFlare.active then
    triggerFlare.radius = triggerFlare.radius + 3.8 * dtFactor
    triggerFlare.alpha = triggerFlare.alpha * (0.90 ^ dtFactor)
    if triggerFlare.alpha < 0.02 or triggerFlare.radius >= triggerFlare.maxRadius then
      triggerFlare.active = false
    end
  end

  -- Alchemist analog pressure gauge lerp
  local targetAngle = progress * 240
  smoothGaugeAngle = smoothGaugeAngle + (targetAngle - smoothGaugeAngle) * min(1, 0.15 * dtFactor)
  if isReady and currentHeroKey == "ALCHEMIST" then
    smoothGaugeAngle = smoothGaugeAngle + (random() - 0.5) * 5
  end

  -- Ambient hero particles (matches ultButtonRenderer.js cadences)
  local coreR = BUTTON_RADIUS - 10
  if currentHeroKey == "KNIGHT" then
    if isReady and simFrame % 6 == 0 then
      local ang = random() * TAU
      local dist = (BUTTON_RADIUS - 6) + random() * 14
      local gold = random() > 0.4
      spawnParticle(cos(ang) * dist, sin(ang) * dist, (random() - 0.5) * 0.5, -0.6 - random() * 0.8, 1.5 + random() * 1.5, 0.9,
        gold and 1.0 or 241/255, gold and 241/255 or 196/255, gold and 207/255 or 15/255, "spark")
    end
  elseif currentHeroKey == "MAGE" then
    local rate = isReady and 3 or 8
    if simFrame % rate == 0 then
      local ang = random() * TAU
      local dist = coreR * random()
      local lavaY = coreR - (progress * coreR * 2)
      local warm = random() > 0.5
      spawnParticle(cos(ang) * dist, lavaY + (random() * 8 - 4), (random() - 0.5) * 1.2, -1.2 - random() * 1.5, 1.8 + random() * 1.6, 0.75 + random() * 0.3,
        warm and 243/255 or 1.0, warm and 156/255 or 71/255, warm and 18/255 or 87/255, "ember")
    end
  elseif currentHeroKey == "ROGUE" then
    if simFrame % 4 == 0 then
      local ang = random() * TAU
      local startD = coreR + 6 + random() * 12
      local spd = 1.4 + random() * 1.2
      local viol = random() > 0.4
      spawnParticle(cos(ang) * startD, sin(ang) * startD, -cos(ang) * spd, -sin(ang) * spd, 1.6 + random() * 1.4, 0.65,
        viol and 192/255 or 56/255, viol and 132/255 or 189/255, viol and 252/255 or 248/255, "spark")
    end
  elseif currentHeroKey == "BARBARIAN" then
    if isReady and (simFrame % 60 == 2 or simFrame % 60 == 13) then
      for _ = 1, 4 do
        local ang = random() * TAU
        local spd = 1.8 + random() * 2.2
        local red = random() > 0.3
        spawnParticle(cos(ang) * coreR, sin(ang) * coreR, cos(ang) * spd, sin(ang) * spd, 2.0 + random() * 1.5, 0.6,
          red and 1.0 or 241/255, red and 118/255 or 196/255, red and 117/255 or 15/255, "spark")
      end
    end
  elseif currentHeroKey == "ALCHEMIST" then
    if simFrame % 4 == 0 then
      local bx = (random() * (coreR * 1.4)) - coreR * 0.7
      local by = coreR - 2
      local purp = random() > 0.4
      spawnParticle(bx, by, (random() - 0.5) * 0.3, -1.1 - random() * 0.9, 1.8 + random() * 1.8, 0.8,
        purp and 214/255 or 162/255, purp and 162/255 or 155/255, purp and 232/255 or 254/255, "bubble")
    end
    if isReady and simFrame % 6 == 0 then
      spawnParticle(-BUTTON_RADIUS + 2, 0, -1.6 - random() * 1.2, (random() - 0.5) * 0.6, 2.5, 0.65, 245/255, 230/255, 1.0, "steam")
      spawnParticle(BUTTON_RADIUS - 2, 0, 1.6 + random() * 1.2, (random() - 0.5) * 0.6, 2.5, 0.65, 245/255, 230/255, 1.0, "steam")
    end
  end
end

-- =========================================================================
-- CHASSIS GEOMETRY HELPERS (local -36..+36 coordinates, origin = center)
-- =========================================================================

local function drawPolygonPts(pts, mode)
  vg.beginPath()
  vg.moveTo(pts[1], pts[2])
  for i = 3, #pts, 2 do
    vg.lineTo(pts[i], pts[i + 1])
  end
  vg.closePath()
  if mode == "fill" then vg.fill()
  elseif mode == "line" then vg.stroke()
  else vg.fill(); vg.stroke() end
end

local OCT_OUTER = { -14,-34, 14,-34, 34,-14, 34,14, 14,34, -14,34, -34,14, -34,-14 }
local OCT_INNER = { -13,-32, 13,-32, 32,-13, 32,13, 13,32, -13,32, -32,13, -32,-13 }

local function drawGothicCrossCardinal(rotAngle, isReady, prof)
  vg.push()
  vg.rotate(rotAngle)
  vg.setFillGradient(G_GOLD_BEVEL)
  -- Vertical stem rect + crossbar rect + pointed outer tip triangle (all convex!)
  vg.fillRect(-2.5, -31, 5, 7)
  vg.fillRect(-7.5, -31, 15, 2)
  vg.beginPath()
  vg.moveTo(0, -35.5); vg.lineTo(2.6, -31); vg.lineTo(-2.6, -31)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)

  if isReady then
    vg.setStrokeColor(prof.theme[1], prof.theme[2], prof.theme[3], 0.9)
    vg.setLineWidth(0.95)
  else
    vg.setStrokeColor(26/255, 15/255, 2/255, 0.72)
    vg.setLineWidth(0.75)
  end
  vg.beginPath()
  vg.moveTo(0, -35.5); vg.lineTo(2.5, -31); vg.lineTo(7.5, -31); vg.lineTo(7.5, -29)
  vg.lineTo(2.5, -29); vg.lineTo(2.5, -24); vg.lineTo(-2.5, -24); vg.lineTo(-2.5, -29)
  vg.lineTo(-7.5, -29); vg.lineTo(-7.5, -31); vg.lineTo(-2.5, -31); vg.closePath()
  vg.stroke()
  vg.pop()
end

local chassisCache = {}

-- Zero-shader GPU caches & Meshes for smooth 140+ FPS steady HUD
local glassSheenCanvas = nil
local haloTex = nil
local badgeMesh = nil
local badgeVerts = {
  { 0, 0, 0, 0, 1, 1, 1, 1 },
  { 0, 0, 0, 0, 1, 1, 1, 1 },
  { 0, 0, 0, 0, 1, 1, 1, 1 },
  { 0, 0, 0, 0, 1, 1, 1, 1 },
}
local CORE_COLS = 16
local CORE_VERT_COUNT = (CORE_COLS + 1) * 2
local coreLiquidMesh = nil
local coreLiquidVerts = {}
for i = 1, CORE_VERT_COUNT do
  coreLiquidVerts[i] = { 0, 0, 0, 0, 1, 1, 1, 1 }
end

local function ensureHaloTex()
  if haloTex then return haloTex end
  local sz = 64
  local id = love.image.newImageData(sz, sz)
  local c = (sz - 1) * 0.5
  local invR = 1 / c
  id:mapPixel(function(x, y)
    local dx = (x - c) * invR
    local dy = (y - c) * invR
    local d = math.sqrt(dx * dx + dy * dy)
    if d >= 1.0 then return 1, 1, 1, 0 end
    local a
    if d < 0.55 then
      a = 1.0 - (d / 0.55) * 0.62
    else
      a = 0.38 * (1.0 - (d - 0.55) / 0.45)
    end
    return 1, 1, 1, a
  end)
  haloTex = love.graphics.newImage(id)
  haloTex:setFilter("linear", "linear")
  haloTex:setWrap("clamp", "clamp")
  id:release()
  return haloTex
end

local function ensureBadgeMesh()
  if badgeMesh then return badgeMesh end
  badgeMesh = love.graphics.newMesh(4, "fan", "stream")
  return badgeMesh
end

local function ensureCoreLiquidMesh()
  if coreLiquidMesh then return coreLiquidMesh end
  coreLiquidMesh = love.graphics.newMesh(CORE_VERT_COUNT, "strip", "stream")
  return coreLiquidMesh
end

local function getGlassSheenCanvas()
  if glassSheenCanvas then return glassSheenCanvas end
  local lg = love.graphics
  glassSheenCanvas = lg.newCanvas(96, 96, { msaa = 0 })
  glassSheenCanvas:setFilter("linear", "linear")
  local prevC = lg.getCanvas()
  local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
  local prevBlend, prevAlphaMode = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setCanvas({ glassSheenCanvas, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  vg.push()
  vg.setIdentity()
  vg.translate(48, 48)
  vg.scale(2, 2)
  vg.setFillGradient(G_GLASS_SHEEN)
  vg.fillCircle(0, 0, 22.0, 26)
  vg.setFillGradient(nil)
  vg.setStrokeColor(1, 1, 1, 0.24)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.arc(0, 0, 20.6, -PI * 0.88, -PI * 0.22, false, 16)
  vg.stroke()
  vg.setStrokeColor(0, 0, 0, 0.45)
  vg.setLineWidth(1.6)
  vg.beginPath()
  vg.arc(0, 0, 20.8, PI * 0.18, PI * 0.82, false, 16)
  vg.stroke()
  vg.pop()
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
  lg.setBlendMode(prevBlend, prevAlphaMode)
  lg.setColor(pr, pg, pb, pa)
  return glassSheenCanvas
end

function M.clearChassisCache()
  for k, c in pairs(chassisCache) do
    if c then c:release() end
    chassisCache[k] = nil
  end
  if glassSheenCanvas then
    glassSheenCanvas:release()
    glassSheenCanvas = nil
  end
end

local function getCachedChassis(hk, isReady, prof)
  local key = hk .. ":" .. (isReady and "1" or "0")
  local cached = chassisCache[key]
  if cached then return cached end

  local lg = love.graphics
  local canvas = lg.newCanvas(208, 208, { msaa = 0 })
  canvas:setFilter("linear", "linear")

  local prevC = lg.getCanvas()
  local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
  local prevBlend, prevAlphaMode = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()

  lg.push("all")
  lg.setScissor()
  lg.setCanvas({ canvas, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")

  vg.push()
  vg.setIdentity()
  vg.translate(104, 104)
  vg.scale(2, 2)

  -- Bake soft drop shadow once into chassis (zero per-frame gradient!)
  vg.setFillGradient(G_SOFT_SHADOW)
  vg.fillCircle(0, 4, 48, 28)
  vg.setFillGradient(nil)

  if hk == "KNIGHT" then
    vg.setFillGradient(G_STEEL_CHASSIS)
    drawPolygonPts(OCT_OUTER, "fill")
    vg.setFillGradient(nil)
    vg.setStrokeColor(6/255, 7/255, 10/255, 1)
    vg.setLineWidth(1.4)
    drawPolygonPts(OCT_OUTER, "line")

    vg.setStrokeGradient(G_GOLD_BEVEL)
    vg.setLineWidth(1.2)
    vg.setAlpha(0.9)
    drawPolygonPts(OCT_INNER, "line")
    vg.setStrokeGradient(nil)
    vg.setAlpha(1.0)

    for k = 0, 3 do
      drawGothicCrossCardinal(k * PI * 0.5, isReady, prof)
    end
    for _, sx in ipairs({ -1, 1 }) do
      for _, sy in ipairs({ -1, 1 }) do
        vg.setFillGradient(G_GOLD_BEVEL)
        vg.fillCircle(sx * 20.5, sy * 20.5, 1.6, 10)
        vg.setFillGradient(nil)
        vg.setStrokeColor(26/255, 15/255, 2/255, 0.9)
        vg.setLineWidth(0.5)
        vg.strokeCircle(sx * 20.5, sy * 20.5, 1.6, 10)
      end
    end
  elseif hk == "MAGE" then
    vg.setFillGradient(G_MAGE_OBS)
    vg.fillCircle(0, 0, 34, 36)
    vg.setFillGradient(nil)
    vg.setStrokeColor(8/255, 2/255, 3/255, 1)
    vg.setLineWidth(1.5)
    vg.strokeCircle(0, 0, 34, 36)

    vg.setStrokeGradient(G_MAGE_MAGMA)
    vg.setLineWidth(1.2)
    vg.setAlpha(0.85)
    vg.strokeCircle(0, 0, 31.5, 36)
    vg.setStrokeGradient(nil)
    vg.setAlpha(1.0)

    for k = 0, 5 do
      vg.push()
      vg.rotate(k * TAU / 6)
      vg.setFillGradient(G_MAGE_MAGMA)
      vg.beginPath()
      vg.moveTo(0, -35.8)
      vg.quadraticCurveTo(5.2, -30.5, 4.8, -25.0, 6)
      vg.quadraticCurveTo(1.8, -27.5, 0, -26.5, 5)
      vg.quadraticCurveTo(-1.8, -27.5, -4.8, -25.0, 5)
      vg.quadraticCurveTo(-5.2, -30.5, 0, -35.8, 6)
      vg.closePath()
      vg.fill()
      vg.setFillGradient(nil)
      vg.setStrokeColor(isReady and prof.ring[1] or 28/255, isReady and prof.ring[2] or 5/255, isReady and prof.ring[3] or 6/255, isReady and 0.9 or 0.75)
      vg.setLineWidth(isReady and 0.9 or 0.7)
      vg.stroke()
      vg.pop()
    end

    vg.setStrokeColor(230/255, 126/255, 34/255, 0.85)
    vg.setLineWidth(1.2)
    vg.beginPath(); vg.moveTo(-22, -10); vg.lineTo(-17, -6); vg.lineTo(-11, -9); vg.stroke()
    vg.beginPath(); vg.moveTo(22, -10); vg.lineTo(17, -6); vg.lineTo(11, -9); vg.stroke()
    vg.setStrokeColor(1, 118/255, 117/255, 0.80)
    vg.beginPath(); vg.moveTo(-16, 17); vg.lineTo(-10, 14); vg.stroke()
    vg.beginPath(); vg.moveTo(16, 17); vg.lineTo(10, 14); vg.stroke()
  elseif hk == "ROGUE" then
    vg.setFillGradient(G_ROGUE_VOID)
    vg.fillCircle(0, 0, 34, 36)
    vg.setFillGradient(nil)
    vg.setStrokeColor(5/255, 3/255, 8/255, 1)
    vg.setLineWidth(1.5)
    vg.strokeCircle(0, 0, 34, 36)

    for k = 0, 3 do
      vg.push()
      vg.rotate(k * PI * 0.5)
      vg.setFillGradient(G_ROGUE_SILVER)
      vg.beginPath()
      vg.moveTo(0, -35)
      vg.bezierCurveTo(10, -35, 26, -24, 30, -10, 8)
      vg.bezierCurveTo(25, -13, 18, -15, 12, -13, 6)
      vg.bezierCurveTo(17, -21, 9, -31, 0, -35, 8)
      vg.closePath()
      vg.fill()
      vg.setFillGradient(nil)
      vg.setStrokeColor(isReady and prof.theme[1] or 9/255, isReady and prof.theme[2] or 10/255, isReady and prof.theme[3] or 18/255, isReady and 0.85 or 0.8)
      vg.setLineWidth(isReady and 0.9 or 0.7)
      vg.stroke()
      vg.pop()
    end

    for _, sx in ipairs({ -1, 1 }) do
      for _, sy in ipairs({ -1, 1 }) do
        local gx, gy = sx * 19, sy * 19
        vg.setFillColor(168/255, 85/255, 247/255, 1)
        vg.beginPath()
        vg.moveTo(gx, gy - 3); vg.lineTo(gx + 3, gy); vg.lineTo(gx, gy + 3); vg.lineTo(gx - 3, gy)
        vg.closePath(); vg.fill()
        vg.setStrokeColor(203/255, 213/255, 225/255, 0.9)
        vg.setLineWidth(0.6); vg.stroke()
      end
    end
  elseif hk == "BARBARIAN" then
    vg.setFillGradient(G_BARB_IRON)
    vg.fillCircle(0, 0, 34, 36)
    vg.setFillGradient(nil)
    vg.setStrokeColor(10/255, 5/255, 4/255, 1)
    vg.setLineWidth(1.8)
    vg.strokeCircle(0, 0, 34, 36)

    for _, sx in ipairs({ -1, 1 }) do
      for _, sy in ipairs({ -1, 1 }) do
        vg.push()
        vg.scale(sx, sy)
        vg.setFillGradient(G_BARB_BONE)
        vg.beginPath()
        vg.moveTo(-22, -22)
        vg.bezierCurveTo(-28, -30, -34, -32, -36.5, -34.5, 6)
        vg.bezierCurveTo(-33.5, -28, -31, -22, -25, -18, 6)
        vg.closePath()
        vg.fill()
        vg.setFillGradient(nil)
        vg.setStrokeColor(43/255, 26/255, 17/255, 0.9)
        vg.setLineWidth(0.8); vg.stroke()
        vg.pop()
      end
    end

    vg.setFillColor(188/255, 146/255, 90/255, 1)
    vg.setStrokeColor(26/255, 15/255, 10/255, 0.9)
    vg.setLineWidth(0.6)
    for _, pos in ipairs({ { 0, -31.5 }, { 0, 31.5 }, { -31.5, 0 }, { 31.5, 0 } }) do
      vg.fillCircle(pos[1], pos[2], 2.0, 10)
      vg.strokeCircle(pos[1], pos[2], 2.0, 10)
    end
    vg.setStrokeColor(10/255, 5/255, 4/255, 0.95)
    vg.setLineWidth(1.2)
    vg.beginPath(); vg.moveTo(-9, -31); vg.lineTo(-3, -26); vg.stroke()
    vg.beginPath(); vg.moveTo(7, 26); vg.lineTo(2, 31); vg.stroke()
  elseif hk == "ALCHEMIST" then
    vg.setFillGradient(G_ALCH_IRON)
    vg.fillCircle(0, 0, 34, 36)
    vg.setFillGradient(nil)
    vg.setStrokeColor(8/255, 3/255, 11/255, 1)
    vg.setLineWidth(1.5)
    vg.strokeCircle(0, 0, 34, 36)

    vg.setStrokeGradient(G_ALCH_BRASS)
    vg.setLineWidth(1.4)
    vg.setAlpha(0.9)
    vg.strokeCircle(0, 0, 32, 36)
    vg.setStrokeGradient(nil)
    vg.setAlpha(1.0)

    for k = 0, 7 do
      local ba = k * TAU / 8
      local bx, by = cos(ba) * 31, sin(ba) * 31
      vg.setFillGradient(G_ALCH_BRASS)
      vg.fillCircle(bx, by, 1.7, 6)
      vg.setFillGradient(nil)
      vg.setStrokeColor(26/255, 18/255, 11/255, 0.9)
      vg.setLineWidth(0.5)
      vg.strokeCircle(bx, by, 1.7, 6)
    end

    vg.setLineCap("round")
    vg.setStrokeColor(214/255, 162/255, 232/255, 0.45)
    vg.setLineWidth(2.4)
    vg.beginPath()
    vg.moveTo(-22, -12)
    vg.bezierCurveTo(-20, -22, -11, -29, 0, -29, 8)
    vg.bezierCurveTo(11, -29, 20, -22, 22, -12, 8)
    vg.stroke()
    vg.setStrokeColor(1, 1, 1, 0.65)
    vg.setLineWidth(0.8)
    vg.stroke()

    vg.setFillColor(184/255, 115/255, 51/255, 1)
    vg.roundRect("fill", -36, -2.5, 4, 5, 1)
    vg.roundRect("fill", 32, -2.5, 4, 5, 1)
    vg.setStrokeColor(26/255, 18/255, 11/255, 0.9)
    vg.setLineWidth(0.55)
    vg.roundRect("line", -36, -2.5, 4, 5, 1)
    vg.roundRect("line", 32, -2.5, 4, 5, 1)
  end

  -- Static Cooldown Track (r = 26.5)
  local trackR = 26.5
  vg.setStrokeColor(10/255, 13/255, 20/255, 0.95)
  vg.setLineWidth(hk == "BARBARIAN" and 3.6 or 3.4)
  vg.strokeCircle(0, 0, trackR, 36)

  -- Inner Bevel Rim (r = 23.8)
  if hk == "ROGUE" then
    vg.setStrokeColor(56/255, 189/255, 248/255, 0.80)
  elseif hk == "BARBARIAN" then
    vg.setStrokeColor(211/255, 84/255, 0, 0.85)
  elseif hk == "MAGE" then
    vg.setStrokeGradient(G_MAGE_MAGMA)
  elseif hk == "ALCHEMIST" then
    vg.setStrokeGradient(G_ALCH_BRASS)
  else
    vg.setStrokeGradient(G_GOLD_BEVEL)
  end
  vg.setLineWidth(1.2)
  vg.strokeCircle(0, 0, 23.8, 32)
  vg.setStrokeGradient(nil)

  -- Core Chamber Depth (r = 22.6)
  if hk == "MAGE" then vg.setFillGradient(G_CORE_MAGE)
  elseif hk == "ROGUE" then vg.setFillGradient(G_CORE_ROGUE)
  elseif hk == "BARBARIAN" then vg.setFillGradient(G_CORE_BARB)
  elseif hk == "ALCHEMIST" then vg.setFillGradient(G_CORE_ALCH)
  else vg.setFillGradient(G_CORE_KNIGHT) end
  vg.fillCircle(0, 0, 22.6, 30)
  vg.setFillGradient(nil)

  vg.pop()
  lg.pop()

  if prevC then
    lg.setCanvas({ prevC, stencil = true })
  else
    lg.setCanvas()
  end
  if prevSx then
    lg.setScissor(prevSx, prevSy, prevSw, prevSh)
  else
    lg.setScissor()
  end
  lg.setBlendMode(prevBlend, prevAlphaMode)
  lg.setColor(pr, pg, pb, pa)

  chassisCache[key] = canvas
  return canvas
end

local function drawChassis(hk, isReady, prof, progress, pulse, cx, cy, totalScale)
  -- Blit 2x supersampled cached outer chassis (zero per-frame gradient/bezier overhead)
  local lg = love.graphics
  local canvas = getCachedChassis(hk, isReady, prof)
  local prevBlend, prevAlphaMode = lg.getBlendMode()
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(1, 1, 1, 1)
  lg.draw(canvas, cx, cy, 0, 0.5 * totalScale, 0.5 * totalScale, 104, 104)
  lg.setBlendMode(prevBlend, prevAlphaMode)

  -- Live Progress Arc (clockwise from -PI/2)
  local trackR = 26.5
  if progress > 0.004 then
    local arcW = isReady and (3.4 + pulse * 1.0) or (hk == "BARBARIAN" and 3.6 or 3.4)
    vg.setStrokeColor(prof.ring[1], prof.ring[2], prof.ring[3], isReady and (0.92 + pulse * 0.08) or 0.95)
    vg.setLineWidth(arcW)
    vg.setLineCap("round")
    vg.beginPath()
    if progress >= 0.999 then
      vg.arc(0, 0, trackR, 0, TAU, false, 40)
      vg.closePath()
    else
      vg.arc(0, 0, trackR, -PI * 0.5, -PI * 0.5 + TAU * progress, false, 36)
    end
    vg.stroke()
  end
end

-- Helper: zero-stencil, zero-triangulate, zero-shader vertical gradient liquid column strip clipped to circle radius r
local function drawCoreLiquidStrip(coreR, topMode, levelY, t, waveAmp, vgAlpha, hk)
  local mesh = ensureCoreLiquidMesh()
  if not mesh or vgAlpha <= 0.002 then return end
  local vIdx = 1
  local invSpan = 1 / max(1, coreR - levelY)
  for i = 0, CORE_COLS do
    local x = -coreR + (i / CORE_COLS) * (coreR * 2)
    local maxY = math.sqrt(max(0, coreR * coreR - x * x))
    local rawTop = topMode and (levelY + sin(x * 0.15 + t) * waveAmp) or levelY
    local y0 = max(-maxY, min(maxY, rawTop))
    local y1 = maxY
    if y1 < y0 then y0 = y1 end

    local fTop = max(0, min(1, (y0 - levelY) * invSpan))
    local r0, g0, b0, r1, g1, b1
    if hk == "MAGE" then
      -- #ffffff -> #f1c40f -> #e67e22 -> #962d1d
      if fTop < 0.25 then
        local u = fTop / 0.25
        r0 = 1.0 + (241/255 - 1.0) * u; g0 = 1.0 + (196/255 - 1.0) * u; b0 = 1.0 + (15/255 - 1.0) * u
      else
        local u = (fTop - 0.25) / 0.75
        r0 = 241/255 + (230/255 - 241/255) * u; g0 = 196/255 + (126/255 - 196/255) * u; b0 = 15/255 + (34/255 - 15/255) * u
      end
      r1, g1, b1 = 150/255, 45/255, 29/255
    elseif hk == "BARBARIAN" then
      r0, g0, b0 = 255/255, 118/255, 117/255
      r1, g1, b1 = 74/255, 8/255, 10/255
    else -- ALCHEMIST
      r0, g0, b0 = 214/255, 162/255, 232/255
      r1, g1, b1 = 44/255, 11/255, 56/255
    end
    local x0s, y0s = vg.transformPoint(x, y0)
    local x1s, y1s = vg.transformPoint(x, y1)
    local vt = coreLiquidVerts[vIdx]
    vt[1], vt[2] = x0s, y0s
    vt[5], vt[6], vt[7], vt[8] = r0, g0, b0, vgAlpha
    vIdx = vIdx + 1
    local vb = coreLiquidVerts[vIdx]
    vb[1], vb[2] = x1s, y1s
    vb[5], vb[6], vb[7], vb[8] = r1, g1, b1, vgAlpha
    vIdx = vIdx + 1
  end
  mesh:setVertices(coreLiquidVerts, 1, CORE_VERT_COUNT)
  mesh:setDrawRange(1, CORE_VERT_COUNT)
  local lg = love.graphics
  local prevShader = lg.getShader()
  local prevBlend, prevAlpha = lg.getBlendMode()
  if prevShader then lg.setShader() end
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  lg.draw(mesh)
  if prevShader then lg.setShader(prevShader) end
  lg.setBlendMode(prevBlend, prevAlpha)
end

-- Animated inner core (zero stencil clip, zero triangulate, zero gradient.glsl!)
local function drawAnimatedCore(hk, progress, isReady, fc)
  local coreR = 22.0
  if hk == "MAGE" then
    vg.setFillColor(20/255, 8/255, 10/255, 1)
    vg.fillCircle(0, 0, coreR, 24)
    local lavaY = coreR - (progress * coreR * 2)
    local waveAmp = isReady and 2.8 or 1.6
    drawCoreLiquidStrip(coreR, true, lavaY, fc * 0.18, waveAmp, vg.getAlpha(), "MAGE")

  elseif hk == "ROGUE" then
    vg.push()
    vg.rotate(-fc * 0.025)
    for a = 0, 2 do
      local baseA = a * TAU / 3
      if a % 2 == 0 then
        vg.setStrokeColor(192/255, 132/255, 252/255, 0.58)
      else
        vg.setStrokeColor(56/255, 189/255, 248/255, 0.62)
      end
      vg.setLineWidth(1.4)
      vg.beginPath()
      local first = true
      for rr = 4, coreR, 3 do
        local theta = baseA + (rr / coreR) * (max(0.25, progress) * 2.5)
        local px, py = cos(theta) * rr, sin(theta) * rr
        if first then vg.moveTo(px, py); first = false else vg.lineTo(px, py) end
      end
      vg.stroke()
    end
    vg.pop()

  elseif hk == "BARBARIAN" then
    vg.setFillColor(28/255, 7/255, 9/255, 1)
    vg.fillCircle(0, 0, coreR, 24)
    local bloodY = coreR - (progress * coreR * 2)
    drawCoreLiquidStrip(coreR, false, bloodY, 0, 0, vg.getAlpha(), "BARBARIAN")
    if progress > 0.4 then
      vg.setStrokeColor(isReady and 1 or 241/255, isReady and 234/255 or 196/255, isReady and 167/255 or 15/255, isReady and 0.68 or 0.36)
      vg.setLineWidth(1.2)
      vg.beginPath()
      vg.moveTo(-10, 11); vg.lineTo(0, -4); vg.lineTo(11, 7)
      vg.stroke()
    end

  elseif hk == "ALCHEMIST" then
    vg.setFillColor(20/255, 8/255, 28/255, 1)
    vg.fillCircle(0, 0, coreR, 24)
    local fluidY = coreR - (progress * coreR * 1.9)
    drawCoreLiquidStrip(coreR, false, fluidY, 0, 0, vg.getAlpha(), "ALCHEMIST")
  end
end

-- Conic cooldown sector wedge split into at most 2 convex halves (<= PI each)
local function drawConicCooldownMask(ratio)
  if ratio <= 0.004 then return end
  local maskR = 22.0
  local startA = -PI * 0.5
  local sweep = TAU * min(1, ratio)
  vg.setFillColor(8/255, 10/255, 16/255, 0.82)
  if sweep <= PI then
    vg.beginPath()
    vg.moveTo(0, 0)
    vg.arc(0, 0, maskR, startA, startA + sweep, false, max(12, floor(sweep * 6)))
    vg.closePath()
    vg.fill()
  else
    local seg1 = max(12, floor(PI * 6))
    vg.beginPath()
    vg.moveTo(0, 0)
    vg.arc(0, 0, maskR, startA, startA + PI, false, seg1)
    vg.closePath()
    vg.fill()
    local rem = sweep - PI
    vg.beginPath()
    vg.moveTo(0, 0)
    vg.arc(0, 0, maskR, startA + PI, startA + sweep, false, max(10, floor(rem * 6)))
    vg.closePath()
    vg.fill()
  end
end

local function drawGlassLensSheen()
  local lg = love.graphics
  local sc = getGlassSheenCanvas()
  local tx, ty = vg.transformPoint(0, 0)
  local rx, ry = vg.transformPoint(1, 0)
  local wScale = math.sqrt((rx - tx) * (rx - tx) + (ry - ty) * (ry - ty))
  local effA = vg.getAlpha()
  local prevShader = lg.getShader()
  local prevBlend, prevAlpha = lg.getBlendMode()
  if prevShader then lg.setShader() end
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(effA, effA, effA, effA)
  lg.draw(sc, tx, ty, 0, 0.5 * wScale, 0.5 * wScale, 48, 48)
  lg.setBlendMode(prevBlend, prevAlpha)
  if prevShader then lg.setShader(prevShader) end
  lg.setColor(1, 1, 1, 1)
end

local ultParticleAtlas = nil
local ultParticleDotQuad = nil
local ultParticleBubbleQuad = nil
local ultParticleBatch = nil

local function ensureUltParticleBatch()
  if ultParticleBatch then return ultParticleBatch end
  local lg = love.graphics
  local c = lg.newCanvas(32, 16, { msaa = 0, dpiscale = 2 })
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
  lg.setLineWidth(1.5)
  lg.circle("line", 24, 8, 5.5, 16)
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  ultParticleAtlas = c
  ultParticleDotQuad = lg.newQuad(0, 0, 16, 16, 32, 16)
  ultParticleBubbleQuad = lg.newQuad(16, 0, 16, 16, 32, 16)
  ultParticleBatch = lg.newSpriteBatch(ultParticleAtlas, 64, "stream")
  return ultParticleBatch
end

local function drawParticlesPool(alphaMul)
  if activeParticleCount <= 0 then return end
  local lg = love.graphics
  local batch = ensureUltParticleBatch()
  batch:clear()
  local effA = vg.getAlpha() * alphaMul
  local rx, ry = vg.transformPoint(1, 0)
  local ox, oy = vg.transformPoint(0, 0)
  local wScale = math.sqrt((rx - ox) * (rx - ox) + (ry - oy) * (ry - oy))
  for i = 1, MAX_PARTICLES do
    local p = particlePool[i]
    if p.active then
      local a = p.alpha * effA
      local tx, ty = vg.transformPoint(p.x, p.y)
      if p.ptype == "bubble" then
        local sc = (p.size * wScale) / 5.5
        batch:setColor(p.r * a, p.g * a, p.b * a, a)
        batch:add(ultParticleBubbleQuad, tx, ty, 0, sc, sc, 8, 8)
        local sc2 = (p.size * 0.35 * wScale) / 6
        batch:setColor(a, a, a, a)
        batch:add(ultParticleDotQuad, tx - p.size * 0.3 * wScale, ty - p.size * 0.3 * wScale, 0, sc2, sc2, 8, 8)
      else
        local sc = (p.size * wScale) / 6
        batch:setColor(p.r * a, p.g * a, p.b * a, a)
        batch:add(ultParticleDotQuad, tx, ty, 0, sc, sc, 8, 8)
      end
    end
  end
  if batch:getCount() > 0 then
    local prevSh = lg.getShader()
    local prevB, prevA = lg.getBlendMode()
    if prevSh then lg.setShader() end
    lg.setBlendMode("alpha", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    lg.draw(batch)
    lg.setBlendMode(prevB, prevA)
    if prevSh then lg.setShader(prevSh) end
  end
end

local function drawBurstPreviewFx(prof)
  vg.setStrokeColor(prof.flare[1], prof.flare[2], prof.flare[3], 0.85)
  vg.setLineWidth(3.0)
  vg.strokeCircle(0, 0, 44, 36)
  for i = 0, 17 do
    local ang = i * TAU / 18
    local d = 38 + (i % 3) * 6.5
    local px, py = cos(ang) * d, sin(ang) * d
    local sz = (i % 2 == 0) and 3.1 or 2.2
    if prof.burstType == "bubble" then
      vg.setStrokeColor(prof.burst[1], prof.burst[2], prof.burst[3], 0.92)
      vg.setLineWidth(1.2)
      vg.strokeCircle(px, py, sz, 10)
      vg.setFillColor(1, 1, 1, 0.92)
      vg.fillCircle(px - sz * 0.3, py - sz * 0.3, sz * 0.35, 6)
    else
      vg.setFillColor(prof.burst[1], prof.burst[2], prof.burst[3], 0.92)
      vg.fillCircle(px, py, sz, 8)
    end
  end
end

-- Main Draw API
function M.draw(cx, cy, r, player, layoutMode, clock, flareTimer, burstTimer, opts)
  opts = opts or {}
  local mode = layoutMode
  if type(mode) == "boolean" then
    mode = mode and "portrait" or "desktop"
  elseif not mode then
    mode = "desktop"
  end

  local hk = normalizeHero(opts.heroKey or (player and player.characterKey) or "KNIGHT")
  local prof = HERO_PROFILES[hk] or HERO_PROFILES.KNIGHT
  local cdMax = max(1, (player and player.skillMaxCd) or 420)
  local cdCur = max(0, (player and player.skillCd) or 0)
  local isReady = (opts.isReady ~= nil) and opts.isReady or (cdCur <= 0)
  local progress = opts.progress
  if progress == nil then
    progress = isReady and 1.0 or max(0, min(1, 1 - cdCur / cdMax))
  end
  local ratio = max(0, min(1, 1 - progress))
  local cdSec = opts.cdSec or (cdCur / 60)
  local fc = opts.frameCount or floor((clock or 0) * 60)
  local sc = (r or BUTTON_RADIUS) / BUTTON_RADIUS
  local pulse = opts.static and 0.5 or (0.5 + 0.5 * sin((clock or 0) * 2.6))

  -- Barbarian visceral double Lub-Dub heartbeat when ready
  local heartScale = 1.0
  if hk == "BARBARIAN" and isReady and not opts.static then
    local cycle = (fc % 60) / 60
    if cycle < 0.12 then
      heartScale = 1.0 + sin((cycle / 0.12) * PI) * 0.10
    elseif cycle > 0.18 and cycle < 0.34 then
      heartScale = 1.0 + sin(((cycle - 0.18) / 0.16) * PI) * 0.18
    end
  end

  vg.push()
  vg.setIdentity()
  vg.translate(cx, cy)
  vg.scale(sc * heartScale, sc * heartScale)

  -- Layer 1: Peripheral Hero Radial Halo (pre-baked 64x64 sprite, zero gradient.glsl toggle!)
  local haloR = isReady and (BUTTON_RADIUS + 18 + sin(fc * 0.08) * 3) or (BUTTON_RADIUS + 6)
  local hA = isReady and (0.48 + pulse * 0.14) or 0.16
  do
    local lg = love.graphics
    local ht = ensureHaloTex()
    local prevShader = lg.getShader()
    if prevShader then lg.setShader() end
    lg.setColor(prof.halo[1], prof.halo[2], prof.halo[3], hA * vg.getAlpha())
    local hs = (haloR * sc * heartScale) / 32
    lg.draw(ht, cx, cy, 0, hs, hs, 32, 32)
    lg.setColor(1, 1, 1, 1)
    if prevShader then lg.setShader(prevShader) end
  end

  if hk == "KNIGHT" then
    local rayMaxL = isReady and (BUTTON_RADIUS + 18) or (BUTTON_RADIUS * progress + 2)
    vg.push()
    vg.rotate(fc * 0.012)
    for i = 1, 12 do
      local sr = SOLAR_RAYS[i]
      local len = sr.isMajor and rayMaxL or (rayMaxL * 0.72)
      local alpha = isReady and (sr.isMajor and 0.65 or 0.35) or (progress * 0.25)
      if sr.isMajor then
        vg.setStrokeColor(1, 240/255, 179/255, alpha)
        vg.setLineWidth(1.8)
      else
        vg.setStrokeColor(212/255, 175/255, 55/255, alpha)
        vg.setLineWidth(1.0)
      end
      vg.beginPath()
      vg.moveTo(sr.cos * (BUTTON_RADIUS - 12), sr.sin * (BUTTON_RADIUS - 12))
      vg.lineTo(sr.cos * len, sr.sin * len)
      vg.stroke()
    end
    vg.pop()
  end

  -- Layer 2: Exclusive Hero Chassis (2x cached outer + live progress arc)
  drawChassis(hk, isReady, prof, progress, pulse, cx, cy, sc * heartScale)

  -- Layer 3: Animated Hero Core (softened slightly so the hero emblem pops crisply)
  vg.setAlpha(0.76)
  drawAnimatedCore(hk, progress, isReady, fc)
  vg.setAlpha(1.0)

  -- Layer 4: Hero Heraldic Emblem (vectorIcons with subtle dark contrast halo when ready)
  local embScale = isReady and (1.0 + pulse * 0.08) or 1.0
  if isReady then
    if hk == "MAGE" or hk == "ALCHEMIST" or hk == "BARBARIAN" then
      vg.setFillColor(0.06, 0.02, 0.04, 0.42)
      vg.fillCircle(0, 0, 15.5 * embScale, 20)
    end
    vectorIcons.drawHeroEmblem(hk, 0, 0, 32 * embScale, prof.emblem, 1.0)
  else
    vectorIcons.drawHeroEmblem(hk, 0, 0, 30, COL_EMB_LOCKED, 0.38)
  end

  -- Layer 5: Conic Cooldown Mask
  if not isReady then
    drawConicCooldownMask(ratio)
  end

  -- Layer 6: 3D Convex Glass Lens Sheen
  drawGlassLensSheen()

  -- Alchemist analog mechanical pressure gauge needle (above glass)
  if hk == "ALCHEMIST" then
    local gAng = opts.static and (progress * 240) or smoothGaugeAngle
    local needleRad = rad(gAng - 120)
    local nx, ny = cos(needleRad) * (BUTTON_RADIUS - 2), sin(needleRad) * (BUTTON_RADIUS - 2)
    vg.setStrokeColor(isReady and 1 or 230/255, isReady and 56/255 or 126/255, isReady and 56/255 or 34/255, 0.85)
    vg.setLineWidth(1.4)
    vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(nx, ny); vg.stroke()
    vg.setFillColor(isReady and 1 or 241/255, isReady and 1 or 196/255, isReady and 1 or 15/255, 0.95)
    vg.fillCircle(nx, ny, 2.0, 10)
  end

  -- Layer 7: Particles + Trigger Flare + Ready Flare Pop
  if opts.showBurstPreview then
    drawBurstPreviewFx(prof)
  elseif not opts.static then
    drawParticlesPool(1.0)
    if triggerFlare.active then
      vg.setStrokeColor(triggerFlare.r, triggerFlare.g, triggerFlare.b, triggerFlare.alpha)
      vg.setLineWidth(3.0)
      vg.strokeCircle(0, 0, triggerFlare.radius, 36)
    end
  end

  if (flareTimer or 0) > 0 and not opts.static then
    local f = min(1, flareTimer / 0.70)
    local popR = 14 + (1 - f) * 58
    G_FLARE_POP.r1 = popR
    G_FLARE_POP.colors[2][1], G_FLARE_POP.colors[2][2], G_FLARE_POP.colors[2][3] = prof.theme[1], prof.theme[2], prof.theme[3]
    G_FLARE_POP.colors[2][4] = f * 0.65
    G_FLARE_POP.colors[1][4] = f * 0.92
    vg.setFillGradient(G_FLARE_POP)
    vg.fillCircle(0, 0, popR, 30)
    vg.setFillGradient(nil)
  end

  -- Optional desktop key badge drawn BEFORE popping vg (in screen coords)
  vg.pop()

  -- Layer 8: Cooldown Numeric Readout & Desktop Key Badge
  local lg = love.graphics
  if not isReady then
    local fSize = (mode == "portrait") and 14 or ((mode == "landscape_short") and 13 or 13.5)
    local tf = theme.font("cinzel", fSize, 900)
    local cdTenths = floor(max(0, cdSec) * 10 + 0.5)
    if cdTenths ~= lastCdTenths then
      lastCdTenths = cdTenths
      lastCdStr = string.format("%.1fs", cdTenths * 0.1)
    end
    local txt = lastCdStr
    local ty = cy - tf:getHeight() * 0.5
    lg.setFont(tf)
    lg.setColor(0, 0, 0, 0.95)
    lg.printf(txt, cx - r, ty + 1.5, r * 2, "center")
    lg.setColor(prof.theme[1], prof.theme[2], prof.theme[3], 0.45)
    lg.printf(txt, cx - r, ty, r * 2, "center")
    lg.setColor(1, 1, 1, 1)
    lg.printf(txt, cx - r, ty, r * 2, "center")
  end

  if mode == "desktop" then
    local lang = i18n.getLanguage and i18n.getLanguage() or "pt-BR"
    if cachedSpaceLang ~= lang then
      cachedSpaceLang = lang
      cachedSpaceLabel = i18n.t("controls.space"):upper()
    end
    local label = cachedSpaceLabel
    local kf = theme.font("cinzel", 8.5, 800)
    local tw = theme.measureTrackedText(label, kf, 0.9)
    local bw = max(50, tw + 16)
    local bh = 15
    local bx = cx - bw * 0.5
    local by = cy + r - 3

    vg.push()
    vg.setIdentity()
    if isReady then
      vg.setFillColor(prof.theme[1], prof.theme[2], prof.theme[3], 0.25)
      vg.roundRect("fill", bx - 2, by - 2, bw + 4, bh + 4, 6)
    end
    local bm = ensureBadgeMesh()
    local bt, bb = prof.badgeTop, prof.badgeBot
    badgeVerts[1][1], badgeVerts[1][2] = bx, by
    badgeVerts[1][5], badgeVerts[1][6], badgeVerts[1][7], badgeVerts[1][8] = bt[1], bt[2], bt[3], 0.96
    badgeVerts[2][1], badgeVerts[2][2] = bx + bw, by
    badgeVerts[2][5], badgeVerts[2][6], badgeVerts[2][7], badgeVerts[2][8] = bt[1], bt[2], bt[3], 0.96
    badgeVerts[3][1], badgeVerts[3][2] = bx + bw, by + bh
    badgeVerts[3][5], badgeVerts[3][6], badgeVerts[3][7], badgeVerts[3][8] = bb[1], bb[2], bb[3], 0.96
    badgeVerts[4][1], badgeVerts[4][2] = bx, by + bh
    badgeVerts[4][5], badgeVerts[4][6], badgeVerts[4][7], badgeVerts[4][8] = bb[1], bb[2], bb[3], 0.96
    bm:setVertices(badgeVerts)
    lg.setShader()
    lg.setColor(1, 1, 1, 1)
    lg.draw(bm)
    if isReady then
      lg.setColor(prof.theme[1], prof.theme[2], prof.theme[3], 0.95)
    else
      lg.setColor(prof.badgeBdr[1], prof.badgeBdr[2], prof.badgeBdr[3], prof.badgeBdr[4])
    end
    lg.setLineWidth(1.0)
    lg.rectangle("line", bx, by, bw, bh, 4, 4)
    vg.pop()

    theme.drawTrackedText(label, bx, by + (bh - kf:getHeight()) * 0.5 + 0.5, bw, kf, isReady and COL_BADGE_READY or COL_BADGE_CD, "center", 0.9)
  end

  lg.setColor(1, 1, 1, 1)
end

return M
