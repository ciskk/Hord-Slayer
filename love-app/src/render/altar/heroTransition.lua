-- 4-Act Kinetic Elemental Hero Transition (1:1 port of src/render/heroTransition.js).
-- Choreography (500ms):
--   0 - 140ms:   dissolution (old hero dissolves w/ hero-specific elemental particles)
--   140 - 220ms: vacuum (gravitational suction rings, heat shimmer, mist pull)
--   220 - 340ms: descend (God Ray + elemental projectile; impact at 260ms triggers flash,
--                shockwaves, rosette spring recoil, mist expulsion, rune overload, shake & SFX)
--   340 - 500ms: materialization (landing squash & stretch + elemental apotheosis signature)

local vg = require("src.render.vg")
local audio = require("src.core.audio")

local math_cos = math.cos
local math_sin = math.sin
local math_abs = math.abs
local math_max = math.max
local math_min = math.min
local math_random = math.random
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local HERO_ELEMENTAL_THEMES = {
  KNIGHT    = { primary = "#f1c40f", secondary = "#f39c12", accent = "#ffffff", rgb = { 241/255, 196/255, 15/255 } },
  MAGE      = { primary = "#ff7675", secondary = "#e67e22", accent = "#ffa502", rgb = { 255/255, 118/255, 117/255 } },
  ROGUE     = { primary = "#a855f7", secondary = "#6c5ce7", accent = "#c084fc", rgb = { 168/255, 85/255, 247/255 } },
  BARBARIAN = { primary = "#e74c3c", secondary = "#c0392b", accent = "#f39c12", rgb = { 231/255, 76/255, 60/255 } },
  ALCHEMIST = { primary = "#9b59b6", secondary = "#2ecc71", accent = "#00f5d4", rgb = { 155/255, 89/255, 182/255 } }
}
M.HERO_ELEMENTAL_THEMES = HERO_ELEMENTAL_THEMES

local TIMING = {
  TOTAL = 500,
  DISSOLUTION_END = 140,
  VACUUM_END = 220,
  IMPACT_TRIGGER = 260,
  DESCEND_END = 340,
  MIST_RETURN_MS = 2000
}
M.TIMING = TIMING

-- Controller state
local active = false
local elapsedMs = 0
local fromHeroKey = "KNIGHT"
local toHeroKey = "KNIGHT"
local hasSwappedHero = false
local noAudio = false
local onSwapCb = nil

-- Diegetic altar reaction physics (continue decaying after 500ms!)
local mistDisplacement = 0
local rosetteRecoil = 0
local rosetteRecoilVel = 0
local screenShake = 0
local atmosphericFlashAlpha = 0
local runeOverloadProgress = 0

-- Zero-GC preallocated pools
local MAX_PARTICLES = 44
local particles = {}
for i = 1, MAX_PARTICLES do
  particles[i] = {
    active = false, ptype = "", x = 0, y = 0, vx = 0, vy = 0,
    rot = 0, rotSpeed = 0, size = 4, color = "#ffffff", alpha = 1,
    life = 0, maxLife = 30, angularVel = 0, radius = 12, angle = 0,
    wingPhase = 0, wobblePhase = 0
  }
end

local MAX_SHOCKWAVES = 4
local shockwaves = {}
for i = 1, MAX_SHOCKWAVES do
  shockwaves[i] = { active = false, radius = 10, maxRadius = 260, alpha = 1, speed = 12, color = "#ffffff" }
end

local MAX_BUBBLES = 24
local chemBubbles = {}
for i = 1, MAX_BUBBLES do
  chemBubbles[i] = { active = false, x = 0, y = 0, vx = 0, vy = 0, size = 8, color = "#2ecc71", alpha = 0.85, life = 0, maxLife = 50 }
end

-- Helper deterministic RNG for QA frames
local qaSeed = 42
local function nextRng(deterministic)
  if deterministic then
    qaSeed = (qaSeed * 1664525 + 1013904223) % 4294967296
    return qaSeed / 4294967296
  end
  return math_random()
end

local function clearPools()
  for i = 1, MAX_PARTICLES do particles[i].active = false end
  for i = 1, MAX_SHOCKWAVES do shockwaves[i].active = false end
  for i = 1, MAX_BUBBLES do chemBubbles[i].active = false end
end

local function spawnDissolutionParticles(heroKey, deterministic)
  local theme = HERO_ELEMENTAL_THEMES[heroKey] or HERO_ELEMENTAL_THEMES.KNIGHT
  local count = 38
  if deterministic then qaSeed = 7771 end
  for i = 1, MAX_PARTICLES do particles[i].active = false end

  for i = 1, count do
    local p = particles[i]
    p.active = true
    local angle = ((i - 1) / count) * TAU + (nextRng(deterministic) - 0.5) * 0.4
    local speed = 1.2 + nextRng(deterministic) * 3.8
    p.life = 0

    if heroKey == "KNIGHT" then
      p.ptype = "prism_shard"
      p.x = (nextRng(deterministic) - 0.5) * 28
      p.y = (nextRng(deterministic) - 0.5) * 44 - 6
      p.vx = math_cos(angle) * speed * 0.9
      p.vy = -math_abs(math_sin(angle) * speed) - 1.8
      p.rot = nextRng(deterministic) * TAU
      p.rotSpeed = (nextRng(deterministic) - 0.5) * 0.18
      p.size = 3.5 + nextRng(deterministic) * 4.5
      p.color = nextRng(deterministic) > 0.35 and theme.primary or "#ffffff"
      p.alpha = 0.95
      p.maxLife = 28 + nextRng(deterministic) * 18
    elseif heroKey == "MAGE" then
      p.ptype = "fire_vortex"
      p.x = (nextRng(deterministic) - 0.5) * 24
      p.y = (nextRng(deterministic) - 0.5) * 40 - 4
      p.vx = (nextRng(deterministic) - 0.5) * 1.8
      p.vy = -2.2 - nextRng(deterministic) * 3.5
      p.angularVel = 0.08 + nextRng(deterministic) * 0.12
      p.radius = 12 + nextRng(deterministic) * 20
      p.angle = nextRng(deterministic) * TAU
      p.size = 3.0 + nextRng(deterministic) * 4.0
      p.color = nextRng(deterministic) > 0.4 and theme.primary or "#ffa502"
      p.alpha = 1.0
      p.maxLife = 26 + nextRng(deterministic) * 16
    elseif heroKey == "ROGUE" then
      local isRaven = (i <= 6)
      p.ptype = isRaven and "shadow_raven" or "ink_droplet"
      p.x = (nextRng(deterministic) - 0.5) * 24
      p.y = (nextRng(deterministic) - 0.5) * 36 - 6
      p.vx = isRaven and (((i % 2 == 0) and 1 or -1) * (2.0 + nextRng(deterministic) * 2.5)) or (nextRng(deterministic) - 0.5) * 2.2
      p.vy = isRaven and (-1.8 - nextRng(deterministic) * 2.0) or (-0.8 - nextRng(deterministic) * 2.0)
      p.size = isRaven and (8 + nextRng(deterministic) * 4) or (3.5 + nextRng(deterministic) * 4.5)
      p.color = isRaven and "#070913" or (nextRng(deterministic) > 0.4 and theme.primary or "#1e1b4b")
      p.alpha = 0.92
      p.wingPhase = nextRng(deterministic) * TAU
      p.maxLife = isRaven and (35 + nextRng(deterministic) * 15) or (24 + nextRng(deterministic) * 14)
    elseif heroKey == "BARBARIAN" then
      p.ptype = "iron_shard"
      p.x = (nextRng(deterministic) - 0.5) * 30
      p.y = (nextRng(deterministic) - 0.5) * 44 - 6
      p.vx = math_cos(angle) * (speed + 2.5)
      p.vy = math_sin(angle) * (speed + 1.5) - 1.2
      p.rot = nextRng(deterministic) * TAU
      p.rotSpeed = (nextRng(deterministic) - 0.5) * 0.28
      p.size = 3.0 + nextRng(deterministic) * 5.0
      local r = nextRng(deterministic)
      p.color = (r > 0.5) and "#e74c3c" or ((r > 0.25) and "#d35400" or "#4a4a4a")
      p.alpha = 1.0
      p.maxLife = 24 + nextRng(deterministic) * 16
    else -- ALCHEMIST
      p.ptype = "acid_bubble"
      p.x = (nextRng(deterministic) - 0.5) * 26
      p.y = (nextRng(deterministic) - 0.5) * 40 - 6
      p.vx = (nextRng(deterministic) - 0.5) * 1.6
      p.vy = -1.2 - nextRng(deterministic) * 2.6
      p.wobblePhase = nextRng(deterministic) * TAU
      p.size = 3.5 + nextRng(deterministic) * 5.5
      p.color = nextRng(deterministic) > 0.45 and "#2ecc71" or "#9b59b6"
      p.alpha = 0.88
      p.maxLife = 26 + nextRng(deterministic) * 18
    end
  end
end

local function spawnImpactEntities(heroKey, deterministic)
  local theme = HERO_ELEMENTAL_THEMES[heroKey] or HERO_ELEMENTAL_THEMES.KNIGHT
  for i = 1, MAX_SHOCKWAVES do
    if not shockwaves[i].active then
      local sw = shockwaves[i]
      sw.active = true
      sw.radius = 10
      sw.maxRadius = 260
      sw.alpha = 1.0
      sw.speed = 12.0
      sw.color = theme.primary
      break
    end
  end

  if heroKey == "ALCHEMIST" then
    if deterministic then qaSeed = 31337 end
    for i = 1, MAX_BUBBLES do
      local b = chemBubbles[i]
      b.active = true
      b.x = (nextRng(deterministic) - 0.5) * 70
      b.y = 6 + nextRng(deterministic) * 12
      b.vx = (nextRng(deterministic) - 0.5) * 3.8
      b.vy = -0.6 - nextRng(deterministic) * 1.5
      b.size = 6.0 + nextRng(deterministic) * 12.0
      b.color = nextRng(deterministic) > 0.5 and "#2ecc71" or "#a29bfe"
      b.alpha = 0.85
      b.life = 0
      b.maxLife = 42 + nextRng(deterministic) * 20
    end
  end
end

local function triggerImpact(deterministic)
  if not hasSwappedHero then
    hasSwappedHero = true
    if onSwapCb then onSwapCb(toHeroKey) end
  end

  if not noAudio and not deterministic then
    audio.play("altar_stone_thud", 0.75, { noJitter = true })
    audio.playAltarMaterialize(toHeroKey)
  end

  screenShake = (toHeroKey == "BARBARIAN") and 10.5 or 5.8
  mistDisplacement = 1.0
  rosetteRecoil = -0.16
  rosetteRecoilVel = 1.8
  atmosphericFlashAlpha = 0.52
  runeOverloadProgress = 0.01

  spawnImpactEntities(toHeroKey, deterministic)
end

local function stepParticles(dtSec)
  local dt = dtSec * 60
  for i = 1, MAX_PARTICLES do
    local p = particles[i]
    if p.active then
      p.life = p.life + dt
      if p.life >= p.maxLife then
        p.active = false
      else
        local lifeProg = p.life / p.maxLife
        if p.ptype == "prism_shard" then
          p.x = p.x + p.vx * dt
          p.y = p.y + p.vy * dt
          p.rot = p.rot + p.rotSpeed * dt
          p.alpha = math_max(0, 1 - lifeProg)
        elseif p.ptype == "fire_vortex" then
          p.angle = p.angle + p.angularVel * dt
          p.radius = math_max(2, p.radius - 0.25 * dt)
          p.x = math_cos(p.angle) * p.radius
          p.y = p.y + p.vy * dt
          p.alpha = math_max(0, 1 - lifeProg)
        elseif p.ptype == "shadow_raven" then
          p.x = p.x + p.vx * dt
          p.y = p.y + p.vy * dt
          p.wingPhase = p.wingPhase + 0.35 * dt
          p.alpha = math_max(0, 1 - lifeProg)
        elseif p.ptype == "ink_droplet" then
          p.x = p.x + p.vx * dt
          p.y = p.y + p.vy * dt
          p.size = p.size + 0.15 * dt
          p.alpha = math_max(0, 1 - lifeProg)
        elseif p.ptype == "iron_shard" then
          p.x = p.x + p.vx * dt
          p.y = p.y + p.vy * dt
          p.vy = p.vy + 0.18 * dt
          p.rot = p.rot + p.rotSpeed * dt
          p.alpha = math_max(0, 1 - lifeProg)
        elseif p.ptype == "acid_bubble" then
          p.wobblePhase = p.wobblePhase + 0.15 * dt
          p.x = p.x + (p.vx + math_sin(p.wobblePhase) * 0.5) * dt
          p.y = p.y + p.vy * dt
          p.alpha = math_max(0, 1 - lifeProg)
        end
      end
    end
  end

  for i = 1, MAX_SHOCKWAVES do
    local sw = shockwaves[i]
    if sw.active then
      sw.radius = sw.radius + sw.speed * dt
      sw.alpha = math_max(0, 1 - sw.radius / sw.maxRadius)
      if sw.alpha <= 0 then sw.active = false end
    end
  end

  for i = 1, MAX_BUBBLES do
    local b = chemBubbles[i]
    if b.active then
      b.life = b.life + dt
      b.x = b.x + b.vx * dt
      b.y = b.y + b.vy * dt
      b.size = b.size + 0.25 * dt
      b.alpha = math_max(0, (1 - b.life / b.maxLife) * 0.75)
      if b.life >= b.maxLife then b.active = false end
    end
  end
end

function M.startTransition(fromKey, toKey, opts)
  opts = opts or {}
  if not HERO_ELEMENTAL_THEMES[toKey] then return end
  noAudio = not not opts.noAudio
  if opts.onSwap then onSwapCb = opts.onSwap end

  -- Smart fast-switching when already transitioning
  if active then
    toHeroKey = toKey
    for i = 1, MAX_PARTICLES do
      local p = particles[i]
      if p.active then
        p.vx = -p.x * 0.25
        p.vy = -p.y * 0.25
        p.life = math_min(p.life, p.maxLife * 0.3)
      end
    end
    elapsedMs = TIMING.VACUUM_END + 20 -- 240ms
    hasSwappedHero = false
    return
  end

  if fromKey == toKey then return end
  active = true
  elapsedMs = 0
  fromHeroKey = HERO_ELEMENTAL_THEMES[fromKey] and fromKey or "KNIGHT"
  toHeroKey = toKey
  hasSwappedHero = false
  clearPools()

  if not noAudio then
    audio.playAltarDissolve(fromHeroKey)
  end
  spawnDissolutionParticles(fromHeroKey, false)
end

function M.update(dtSec)
  dtSec = dtSec or 0
  if dtSec < 0 then dtSec = 0 end
  local dtMs = dtSec * 1000

  -- 2-second mist return decay
  if mistDisplacement > 0 then
    mistDisplacement = math_max(0, mistDisplacement - dtSec / (TIMING.MIST_RETURN_MS / 1000))
  elseif mistDisplacement < 0 and not active then
    mistDisplacement = math_min(0, mistDisplacement + dtSec * 2.0)
  end

  -- Rosette inertial spring-damper recoil
  if math_abs(rosetteRecoil) > 0.001 or math_abs(rosetteRecoilVel) > 0.001 then
    local accel = -32.0 * rosetteRecoil - 7.5 * rosetteRecoilVel
    rosetteRecoilVel = rosetteRecoilVel + accel * dtSec
    rosetteRecoil = rosetteRecoil + rosetteRecoilVel * dtSec
    if math_abs(rosetteRecoil) < 0.0005 and math_abs(rosetteRecoilVel) < 0.0005 then
      rosetteRecoil = 0
      rosetteRecoilVel = 0
    end
  end

  if screenShake > 0 then
    screenShake = math_max(0, screenShake - dtSec * 34)
  end
  if atmosphericFlashAlpha > 0 then
    atmosphericFlashAlpha = math_max(0, atmosphericFlashAlpha - dtSec * 3.2)
  end
  if runeOverloadProgress > 0 then
    runeOverloadProgress = runeOverloadProgress + dtSec * 2.4
    if runeOverloadProgress >= 1.0 then
      runeOverloadProgress = 0
    end
  end

  stepParticles(dtSec)

  if not active then return end
  local prevMs = elapsedMs
  elapsedMs = elapsedMs + dtMs

  -- 140ms: vacuum suction
  if prevMs < TIMING.DISSOLUTION_END and elapsedMs >= TIMING.DISSOLUTION_END then
    mistDisplacement = -0.22
    if not noAudio then
      audio.triggerVacuum(0.08)
    end
  end

  -- 260ms: vertical impact
  if prevMs < TIMING.IMPACT_TRIGGER and elapsedMs >= TIMING.IMPACT_TRIGGER then
    triggerImpact(false)
  end

  -- 500ms: end transition
  if elapsedMs >= TIMING.TOTAL then
    active = false
    elapsedMs = TIMING.TOTAL
  end
end

-- Deterministic scrubber for QA sheet Q4 and unit tests
function M.setDeterministicElapsed(targetMs, fromKey, toKey)
  active = true
  noAudio = true
  onSwapCb = nil
  fromHeroKey = HERO_ELEMENTAL_THEMES[fromKey] and fromKey or "KNIGHT"
  toHeroKey = HERO_ELEMENTAL_THEMES[toKey] and toKey or "MAGE"
  elapsedMs = 0
  hasSwappedHero = false
  mistDisplacement = 0
  rosetteRecoil = 0
  rosetteRecoilVel = 0
  screenShake = 0
  atmosphericFlashAlpha = 0
  runeOverloadProgress = 0
  clearPools()
  spawnDissolutionParticles(fromHeroKey, true)

  local clamped = math_max(0, math_min(TIMING.TOTAL, targetMs or 0))
  local step = 1 / 60
  local accum = 0
  while accum + 16.6667 <= clamped do
    local prev = elapsedMs
    elapsedMs = elapsedMs + 16.6667
    if prev < TIMING.DISSOLUTION_END and elapsedMs >= TIMING.DISSOLUTION_END then
      mistDisplacement = -0.22
    end
    if prev < TIMING.IMPACT_TRIGGER and elapsedMs >= TIMING.IMPACT_TRIGGER then
      triggerImpact(true)
    end
    stepParticles(step)
    accum = accum + 16.6667
    if mistDisplacement > 0 then
      mistDisplacement = math_max(0, mistDisplacement - step / (TIMING.MIST_RETURN_MS / 1000))
    end
    if atmosphericFlashAlpha > 0 then
      atmosphericFlashAlpha = math_max(0, atmosphericFlashAlpha - step * 3.2)
    end
    if runeOverloadProgress > 0 then
      runeOverloadProgress = runeOverloadProgress + step * 2.4
      if runeOverloadProgress >= 1.0 then runeOverloadProgress = 0 end
    end
  end
  elapsedMs = clamped
  if clamped >= TIMING.TOTAL then
    active = false
  end
end

function M.cancel()
  active = false
  elapsedMs = 0
  hasSwappedHero = false
  mistDisplacement = 0
  rosetteRecoil = 0
  rosetteRecoilVel = 0
  screenShake = 0
  atmosphericFlashAlpha = 0
  runeOverloadProgress = 0
  clearPools()
end

function M.isTransitionActive() return active end
function M.getElapsedMs() return elapsedMs end
function M.getOldHeroKey() return fromHeroKey end
function M.getToHeroKey() return toHeroKey end

function M.getPhase()
  if not active then return "none" end
  if elapsedMs < TIMING.DISSOLUTION_END then return "dissolution" end
  if elapsedMs < TIMING.VACUUM_END then return "vacuum" end
  if elapsedMs < TIMING.DESCEND_END then return "descend" end
  return "materialization"
end

function M.getHeroTransform()
  local phase = M.getPhase()
  if phase == "dissolution" then
    local prog = math_max(0, math_min(1, elapsedMs / TIMING.DISSOLUTION_END))
    return {
      phase = phase, showOld = true, showNew = false,
      oldAlpha = 1 - prog, newAlpha = 0,
      scaleX = 1, scaleY = 1, offsetY = -prog * 2.4
    }
  elseif phase == "vacuum" or phase == "descend" then
    return {
      phase = phase, showOld = false, showNew = false,
      oldAlpha = 0, newAlpha = 0,
      scaleX = 1, scaleY = 1, offsetY = 0
    }
  elseif phase == "materialization" then
    local matProg = math_max(0, math_min(1, (elapsedMs - TIMING.DESCEND_END) / (TIMING.TOTAL - TIMING.DESCEND_END)))
    local landingSquash = math_sin((1 - matProg) * math_pi * 0.5) * 0.16
    return {
      phase = phase, showOld = false, showNew = true,
      oldAlpha = 0, newAlpha = math_min(1.0, 0.4 + matProg * 0.6),
      scaleX = 1 + landingSquash * 0.8, scaleY = 1 - landingSquash,
      offsetY = (1 - matProg) * 1.8
    }
  end
  return {
    phase = "none", showOld = false, showNew = true,
    oldAlpha = 0, newAlpha = 1,
    scaleX = 1, scaleY = 1, offsetY = 0
  }
end

function M.getMistDisplacement() return mistDisplacement end
function M.getRosetteRecoil() return rosetteRecoil end
function M.getRuneOverloadProgress() return runeOverloadProgress end
function M.getAtmosphericFlashAlpha() return atmosphericFlashAlpha end
function M.getShakeOffset()
  if screenShake <= 0 then return 0, 0 end
  return (math_random() - 0.5) * screenShake, (math_random() - 0.5) * screenShake
end

-- Rendering helpers
local function drawParticlePool(cx, cy)
  vg.push()
  vg.setIdentity()
  vg.translate(cx, cy)
  for i = 1, MAX_PARTICLES do
    local p = particles[i]
    if p.active and p.alpha > 0.01 then
      vg.push()
      vg.setAlpha(p.alpha)
      vg.setFillColor(p.color)
      vg.setStrokeColor(p.color)

      if p.ptype == "prism_shard" then
        vg.translate(p.x, p.y)
        vg.rotate(p.rot)
        vg.beginPath()
        vg.moveTo(0, -p.size)
        vg.lineTo(p.size * 0.7, p.size * 0.6)
        vg.lineTo(-p.size * 0.7, p.size * 0.6)
        vg.closePath()
        vg.fill()
        vg.setLineWidth(1.0)
        vg.stroke()
      elseif p.ptype == "fire_vortex" then
        local r = math_max(0.5, p.size * (1 - p.life / p.maxLife))
        vg.fillCircle(p.x, p.y, r, 10)
      elseif p.ptype == "shadow_raven" then
        vg.translate(p.x, p.y)
        local flap = math_sin(p.wingPhase) * 4.5
        -- Two convex triangles for wings (safe triangulation)
        vg.beginPath()
        vg.moveTo(-p.size, flap); vg.lineTo(0, -2); vg.lineTo(0, 3); vg.closePath(); vg.fill()
        vg.beginPath()
        vg.moveTo(p.size, flap); vg.lineTo(0, -2); vg.lineTo(0, 3); vg.closePath(); vg.fill()
      elseif p.ptype == "ink_droplet" then
        vg.fillCircle(p.x, p.y, p.size, 10)
      elseif p.ptype == "iron_shard" then
        vg.translate(p.x, p.y)
        vg.rotate(p.rot)
        vg.fillRect(-p.size * 0.5, -p.size * 0.5, p.size, p.size * 1.5)
      elseif p.ptype == "acid_bubble" then
        vg.fillCircle(p.x, p.y, p.size, 12)
        vg.setStrokeColor(1, 1, 1, 1)
        vg.setLineWidth(0.8)
        vg.strokeCircle(p.x, p.y, p.size, 12)
      end
      vg.pop()
    end
  end
  vg.pop()
end

local function drawShockwaves(cx, footY)
  for i = 1, MAX_SHOCKWAVES do
    local sw = shockwaves[i]
    if sw.active and sw.alpha > 0.01 then
      vg.push()
      vg.setIdentity()
      vg.translate(cx, footY)
      vg.scale(1, 0.38)
      vg.setStrokeColor(sw.color)
      vg.setLineWidth(math_max(0.5, 3.5 * sw.alpha))
      vg.setAlpha(sw.alpha * 0.75)
      vg.strokeCircle(0, 0, sw.radius, 40)

      vg.setStrokeColor(1, 1, 1, 1)
      vg.setLineWidth(math_max(0.4, 1.4 * sw.alpha))
      vg.setAlpha(sw.alpha * 0.95)
      vg.strokeCircle(0, 0, sw.radius, 40)
      vg.pop()
    end
  end
end

-- Back layer (drawn behind the hero model): dissolution edge glow, vacuum rings/heat shimmer, God Ray, phoenix wings
function M.drawBackLayer(cx, cy, footY, heroScale, width, height, stageTopY)
  if not active then return end
  local phase = M.getPhase()
  local topY = (stageTopY or 0) - 40
  local fromTheme = HERO_ELEMENTAL_THEMES[fromHeroKey] or HERO_ELEMENTAL_THEMES.KNIGHT
  local toTheme = HERO_ELEMENTAL_THEMES[toHeroKey] or HERO_ELEMENTAL_THEMES.KNIGHT

  if phase == "dissolution" then
    local prog = math_max(0, math_min(1, elapsedMs / TIMING.DISSOLUTION_END))
    local edgeOverload = math_sin(prog * math_pi) * 0.85
    if edgeOverload > 0.05 then
      local r = heroScale * 12
      local tr = fromTheme.rgb
      vg.push()
      vg.setIdentity()
      vg.setAlpha(edgeOverload * 0.75)
      local g = vg.radialGradient(cx, cy - heroScale * 2, 4, cx, cy - heroScale * 2, r, {
        { 0.0, { 1, 1, 1, 1 } },
        { 0.4, { tr[1], tr[2], tr[3], 1 } },
        { 1.0, { 0, 0, 0, 0 } }
      })
      vg.setFillGradient(g)
      vg.fillCircle(cx, cy - heroScale * 2, r, 32)
      vg.setFillGradient(nil)
      vg.pop()
    end
  elseif phase == "vacuum" then
    local vacT = (elapsedMs - TIMING.DISSOLUTION_END) / (TIMING.VACUUM_END - TIMING.DISSOLUTION_END)
    local breath = math_sin(vacT * math_pi)
    local vy = cy - heroScale * 2
    vg.push()
    vg.setIdentity()
    for ring = 0, 2 do
      local rPhase = (vacT * 1.8 + ring * 0.35) % 1.0
      local rRad = (heroScale * 3.5) + rPhase * heroScale * 9.0
      local rAlpha = (1 - rPhase) * 0.32 * breath
      vg.setStrokeColor(1, 1, 1, 1)
      vg.setLineWidth(1.2)
      vg.setAlpha(rAlpha * 0.7)
      vg.strokeEllipse(cx, vy, rRad, rRad * 0.45, 0, 32)
      vg.setStrokeColor(fromTheme.primary)
      vg.setLineWidth(2.4)
      vg.setAlpha(rAlpha * 0.5)
      vg.strokeEllipse(cx, vy, rRad, rRad * 0.45, 0, 32)
    end
    -- 7 heat shimmer vertical curves
    vg.setLineWidth(1.0)
    vg.setStrokeColor(fromTheme.primary)
    vg.setAlpha(0.28 * breath)
    for l = -3, 3 do
      local lx = cx + l * heroScale * 2.8
      local wob = math_sin(elapsedMs * 0.08 + l * 1.4) * 3.2
      vg.beginPath()
      vg.moveTo(lx, vy + heroScale * 10)
      vg.quadraticCurveTo(lx + wob, vy, lx - wob, vy - heroScale * 12)
      vg.stroke()
    end
    vg.pop()
  elseif phase == "descend" or phase == "materialization" then
    -- God Ray vertical focal column
    local beamW = math_min(260, math_max(70, heroScale * 16))
    local tr = toTheme.rgb
    local beamAlpha = 0.95
    if phase == "descend" then
      beamAlpha = math_max(0, math_min(1, (elapsedMs - TIMING.VACUUM_END) / 50)) * 0.95
    else
      local matProg = math_max(0, math_min(1, (elapsedMs - TIMING.DESCEND_END) / (TIMING.TOTAL - TIMING.DESCEND_END)))
      beamAlpha = math_max(0, 1 - matProg / 0.65) * 0.65
    end
    if beamAlpha > 0.01 then
      vg.push()
      vg.setIdentity()
      vg.setAlpha(beamAlpha)
      local godRay = vg.linearGradient(cx - beamW * 0.5, 0, cx + beamW * 0.5, 0, {
        { 0.0, { 0, 0, 0, 0 } },
        { 0.3, { tr[1], tr[2], tr[3], 0.15 } },
        { 0.46, { tr[1], tr[2], tr[3], 0.53 } },
        { 0.50, { 1, 1, 1, 1 } },
        { 0.54, { tr[1], tr[2], tr[3], 0.53 } },
        { 0.7, { tr[1], tr[2], tr[3], 0.15 } },
        { 1.0, { 0, 0, 0, 0 } }
      })
      vg.setFillGradient(godRay)
      vg.fillRect(cx - beamW * 0.5, topY, beamW, footY - topY)
      vg.setFillGradient(nil)
      vg.pop()
    end

    -- Ignis phoenix wings behind hero during materialization
    if phase == "materialization" and toHeroKey == "MAGE" then
      local matProg = math_max(0, math_min(1, (elapsedMs - TIMING.DESCEND_END) / (TIMING.TOTAL - TIMING.DESCEND_END)))
      local wingSpan = matProg * heroScale * 14
      local wingAlpha = math_sin(matProg * math_pi) * 0.90
      if wingSpan > 2 and wingAlpha > 0.01 then
        vg.push()
        vg.setIdentity()
        vg.translate(cx, cy)
        vg.setAlpha(wingAlpha)
        for side = -1, 1, 2 do
          vg.push()
          vg.scale(side, 1)
          local wg = vg.linearGradient(0, -heroScale * 2, wingSpan, -heroScale * 8, {
            { 0.0, "#ff7675" },
            { 0.5, "#ffa502" },
            { 1.0, "rgba(255, 118, 117, 0)" }
          })
          vg.setFillGradient(wg)
          vg.beginPath()
          vg.moveTo(0, -heroScale * 2)
          vg.quadraticCurveTo(wingSpan * 0.5, -heroScale * 10, wingSpan, -heroScale * 6)
          vg.quadraticCurveTo(wingSpan * 0.4, -heroScale * 2, 0, heroScale * 3)
          vg.closePath()
          vg.fill()
          vg.setFillGradient(nil)
          vg.pop()
        end
        vg.pop()
      end
    end
  end
end

-- Front layer (drawn over hero model): particles, projectile, impact flash, shockwaves, apotheosis signatures
function M.drawFrontLayer(cx, cy, footY, heroScale, width, height, stageTopY)
  if not active then return end
  local phase = M.getPhase()
  local topY = (stageTopY or 0) - 40
  local toTheme = HERO_ELEMENTAL_THEMES[toHeroKey] or HERO_ELEMENTAL_THEMES.KNIGHT

  if phase == "dissolution" then
    drawParticlePool(cx, cy)
  elseif phase == "vacuum" then
    drawParticlePool(cx, cy - heroScale * 2)
  elseif phase == "descend" then
    -- Falling elemental projectile (220 - 260ms)
    if elapsedMs < TIMING.IMPACT_TRIGGER then
      local dropProg = (elapsedMs - TIMING.VACUUM_END) / (TIMING.IMPACT_TRIGGER - TIMING.VACUUM_END)
      local dropY = topY + (footY - topY) * dropProg
      vg.push()
      vg.setIdentity()
      vg.translate(cx, dropY)
      if toHeroKey == "KNIGHT" then
        local function bolt()
          vg.beginPath()
          vg.moveTo(0, -60); vg.lineTo(-6, -30); vg.lineTo(8, 0)
        end
        vg.setStrokeColor("rgba(241, 196, 15, 0.35)"); vg.setLineWidth(10); bolt(); vg.stroke()
        vg.setStrokeColor("rgba(241, 196, 15, 0.85)"); vg.setLineWidth(5); bolt(); vg.stroke()
        vg.setStrokeColor("#ffffff"); vg.setLineWidth(2.4); bolt(); vg.stroke()
      elseif toHeroKey == "MAGE" then
        local dg = vg.linearGradient(0, -50, 0, 10, {
          { 0.0, "rgba(255, 118, 117, 0)" },
          { 0.6, "#ff7675" },
          { 1.0, "#ffa502" }
        })
        vg.setFillGradient(dg)
        vg.fillEllipse(0, 0, 7, 26, 0, 20)
        vg.setFillGradient(nil)
      elseif toHeroKey == "ROGUE" then
        vg.setStrokeColor("#c084fc")
        vg.setLineWidth(3.5)
        vg.beginPath(); vg.moveTo(0, -70); vg.lineTo(0, 10); vg.stroke()
      elseif toHeroKey == "BARBARIAN" then
        vg.setFillColor("#f39c12"); vg.fillCircle(0, 0, 14, 18)
        vg.setFillColor("#ffffff"); vg.fillCircle(0, 0, 6, 14)
      else -- ALCHEMIST
        local cols = { "#2ecc71", "#9b59b6", "#f39c12" }
        for i = 1, 3 do
          vg.setFillColor(cols[i])
          vg.fillRect(-14 + (i - 1) * 14 - 3, -12, 6, 14)
        end
      end
      vg.pop()
    else
      -- Incandescent slab flash (260 - 340ms)
      local postImpact = (elapsedMs - TIMING.IMPACT_TRIGGER) / (TIMING.DESCEND_END - TIMING.IMPACT_TRIGGER)
      local flashA = math_max(0, (1 - postImpact) * 0.95)
      local tr = toTheme.rgb
      local rad = heroScale * 26
      vg.push()
      vg.setIdentity()
      vg.translate(cx, footY)
      vg.scale(1, 0.35)
      vg.setAlpha(flashA)
      local ig = vg.radialGradient(0, 0, 5, 0, 0, rad, {
        { 0.0, { 1, 1, 1, 1 } },
        { 0.3, { tr[1], tr[2], tr[3], 1 } },
        { 1.0, { 0, 0, 0, 0 } }
      })
      vg.setFillGradient(ig)
      vg.fillCircle(0, 0, rad, 32)
      vg.setFillGradient(nil)
      vg.pop()
    end
    drawShockwaves(cx, footY)
  elseif phase == "materialization" then
    local matProg = math_max(0, math_min(1, (elapsedMs - TIMING.DESCEND_END) / (TIMING.TOTAL - TIMING.DESCEND_END)))
    drawShockwaves(cx, footY)

    -- Collapsing beam core
    if matProg < 0.65 then
      local bc = 1 - matProg / 0.65
      local tr = toTheme.rgb
      vg.push()
      vg.setIdentity()
      vg.setFillColor(tr[1], tr[2], tr[3], 0.33)
      vg.fillRect(cx - heroScale * 2 * bc, cy - heroScale * 24, heroScale * 4 * bc, heroScale * 26)
      vg.pop()
    end

    -- Per-hero apotheosis signature
    vg.push()
    vg.setIdentity()
    vg.translate(cx, cy)
    if toHeroKey == "KNIGHT" then
      local sDist = math_sin(matProg * math_pi) * 58
      local sAlpha = math_sin(matProg * math_pi) * 0.85
      vg.setAlpha(sAlpha)
      for i = 0, 5 do
        local a = (i / 6) * TAU
        local sx = math_cos(a) * sDist
        local sy = math_sin(a) * sDist * 0.45 - heroScale * 2
        vg.push()
        vg.translate(sx, sy)
        vg.setFillColor("rgba(241, 196, 15, 0.18)")
        vg.setStrokeColor("#f1c40f")
        vg.setLineWidth(1.4)
        vg.beginPath()
        vg.moveTo(-6, -8); vg.lineTo(6, -8); vg.lineTo(6, 2); vg.lineTo(0, 9); vg.lineTo(-6, 2)
        vg.closePath()
        vg.fill(); vg.stroke()
        vg.pop()
      end
    elseif toHeroKey == "ROGUE" then
      local slashA = math_sin(matProg * math_pi) * 0.92
      if slashA > 0.1 then
        local function xSlash()
          vg.beginPath()
          vg.moveTo(-22, -heroScale * 5); vg.lineTo(22, heroScale * 2)
          vg.moveTo(22, -heroScale * 5); vg.lineTo(-22, heroScale * 2)
        end
        vg.setAlpha(slashA)
        vg.setStrokeColor("rgba(192, 132, 252, 0.40)"); vg.setLineWidth(8); xSlash(); vg.stroke()
        vg.setStrokeColor("rgba(192, 132, 252, 0.85)"); vg.setLineWidth(4); xSlash(); vg.stroke()
        vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.8); xSlash(); vg.stroke()
      end
    elseif toHeroKey == "BARBARIAN" then
      local spA = math_sin(matProg * math_pi) * 0.95
      vg.setAlpha(spA)
      vg.setStrokeColor("#e74c3c")
      vg.setLineWidth(1.8)
      for k = 0, 11 do
        local a = (k / 12) * TAU
        local r1 = heroScale * 8
        local r2 = heroScale * (11 + (k % 2) * 3)
        vg.beginPath()
        vg.moveTo(math_cos(a) * r1, math_sin(a) * r1 * 0.4 + heroScale * 4)
        vg.lineTo(math_cos(a) * r2, math_sin(a) * r2 * 0.4 + heroScale * 4)
        vg.stroke()
      end
    elseif toHeroKey == "ALCHEMIST" then
      for i = 1, MAX_BUBBLES do
        local b = chemBubbles[i]
        if b.active and b.alpha > 0.01 then
          vg.setAlpha(b.alpha)
          vg.setFillColor(b.color)
          vg.fillEllipse(b.x, b.y + heroScale * 5, b.size * 1.5, b.size * 0.6, 0, 16)
        end
      end
    end
    vg.pop()
  end
end

return M
