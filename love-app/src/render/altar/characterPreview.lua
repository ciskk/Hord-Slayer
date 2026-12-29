-- Altar dos Condenados 3D Stage Controller & Renderer (1:1 port of src/render/characterPreview.js).
-- Manages true monumental hero scale, 2.5D micro-parallax, 2-layer anatomical contact shadows,
-- per-hero shaped atmospheric particles, real ATAQUE weapon previews, real PODER skill previews,
-- and the 4-act 500ms heroTransition choreography.

local vg = require("src.render.vg")
local audio = require("src.core.audio")
local heroIndex = require("src.render.heroes.index")
local groundCracks = require("src.render.groundCracks")
local ignisUlt = require("src.render.ignisUlt")
local kaelUlt = require("src.render.kaelUlt")
local kragdorAxes = require("src.render.kragdorAxes")
local kragdorUlt = require("src.render.kragdorUlt")
local valeriaUlt = require("src.render.valeriaUlt")
local desktopHeroStage = require("src.render.altar.desktopHeroStage")
local heroTransition = require("src.render.altar.heroTransition")

local math_cos = math.cos
local math_sin = math.sin
local math_abs = math.abs
local math_floor = math.floor
local math_ceil = math.ceil
local math_max = math.max
local math_min = math.min
local math_random = math.random
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local THEME_COLORS = {
  KNIGHT    = { primary = "#f1c40f", secondary = "#f39c12", glow = "rgba(241, 196, 15, 0.35)", accent = "#ffffff" },
  MAGE      = { primary = "#ff7675", secondary = "#d35400", glow = "rgba(231, 76, 60, 0.40)", accent = "#f1c40f" },
  ROGUE     = { primary = "#a855f7", secondary = "#7c3aed", glow = "rgba(168, 85, 247, 0.42)", accent = "#c084fc" },
  BARBARIAN = { primary = "#e74c3c", secondary = "#c0392b", glow = "rgba(231, 76, 60, 0.45)", accent = "#f39c12" },
  ALCHEMIST = { primary = "#9b59b6", secondary = "#8e44ad", glow = "rgba(155, 89, 182, 0.40)", accent = "#a29bfe" }
}
M.THEME_COLORS = THEME_COLORS

-- Anatomical boot metrics mapped from hero renderers (characterPreview.js:772-778)
local HERO_FOOT_METRICS = {
  KNIGHT    = { soleY = 16.0, leftX = -2.8, rightX = 4.0, bootRx = 3.2, bootRy = 0.85 },
  MAGE      = { soleY = 15.5, leftX = -3.5, rightX = 3.1, bootRx = 2.7, bootRy = 0.78 },
  ROGUE     = { soleY = 15.2, leftX = -3.1, rightX = 4.0, bootRx = 2.8, bootRy = 0.75 },
  BARBARIAN = { soleY = 16.5, leftX = -5.0, rightX = 4.5, bootRx = 3.6, bootRy = 0.95 },
  ALCHEMIST = { soleY = 16.0, leftX = -3.7, rightX = 3.7, bootRx = 2.8, bootRy = 0.80 }
}

local ATTACK_CYCLE_FRAMES = 74
local KNIGHT_SWING_FRAMES = 52
local MAX_SURGE_TIMER = 30
local AXE_SPIN_DIRECTION = -1
local AXE_BASE_SPIN_SPEED = 0.08
local AXE_BERSERK_SPIN_SPEED = 0.14

local SHADOW_BODY_STOPS = vg.compileStops({
  { 0.0, "rgba(2, 4, 10, 0.74)" },
  { 0.28, "rgba(4, 7, 16, 0.52)" },
  { 0.58, "rgba(6, 10, 22, 0.24)" },
  { 0.84, "rgba(8, 12, 26, 0.07)" },
  { 1.0, "rgba(0, 0, 0, 0)" }
})
local SHADOW_BRIDGE_STOPS = vg.compileStops({
  { 0.0, "rgba(0, 0, 0, 0.58)" },
  { 0.5, "rgba(0, 0, 0, 0.28)" },
  { 1.0, "rgba(0, 0, 0, 0)" }
})
local SHADOW_CREASE_STOPS = vg.compileStops({
  { 0.0, "rgba(0, 0, 0, 0.92)" },
  { 0.55, "rgba(0, 0, 0, 0.82)" },
  { 0.85, "rgba(0, 0, 0, 0.32)" },
  { 1.0, "rgba(0, 0, 0, 0)" }
})

-- Lazy monochrome isolation shader & canvas for locked heroes
local grayscaleShader = nil
local lockedHeroCanvas = nil

local function ensureGrayscaleShader()
  if not grayscaleShader and love and love.graphics and love.graphics.newShader then
    grayscaleShader = love.graphics.newShader("src/render/shaders/grayscale.glsl")
  end
  return grayscaleShader
end

local function drawInMonochrome(x, y, w, h, drawFn)
  local cw = math_max(1, math_ceil(w))
  local ch = math_max(1, math_ceil(h))
  if not lockedHeroCanvas or lockedHeroCanvas:getWidth() ~= cw or lockedHeroCanvas:getHeight() ~= ch then
    if lockedHeroCanvas then lockedHeroCanvas:release() end
    lockedHeroCanvas = love.graphics.newCanvas(cw, ch, { msaa = 0, dpiscale = 1 })
    lockedHeroCanvas:setFilter("linear", "linear")
  end

  local prevCanvas = love.graphics.getCanvas()
  local prevSx, prevSy, prevSw, prevSh = love.graphics.getScissor()
  local prevShader = love.graphics.getShader()

  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setCanvas({ lockedHeroCanvas, stencil = true })
  love.graphics.clear(0, 0, 0, 0)
  vg.push()
  vg.setIdentity()
  vg.setAlpha(1)
  vg.setFillGradient(nil)
  vg.setStrokeGradient(nil)
  vg.setLineDash(nil)
  drawFn()
  vg.setFillGradient(nil)
  vg.setStrokeGradient(nil)
  vg.setLineDash(nil)
  vg.pop()
  love.graphics.setCanvas(prevCanvas and { prevCanvas, stencil = true } or nil)
  love.graphics.pop()

  if prevSx then
    love.graphics.setScissor(prevSx, prevSy, prevSw, prevSh)
  else
    love.graphics.setScissor()
  end

  local sh = ensureGrayscaleShader()
  if sh then
    sh:send("u_desat", 1.0)
    sh:send("u_contrast", 1.08)
    sh:send("u_brightness", 0.92)
    love.graphics.setShader(sh)
  else
    love.graphics.setShader()
  end
  love.graphics.setBlendMode("alpha", "premultiplied")
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(lockedHeroCanvas, x, y)
  love.graphics.setShader(prevShader)
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setColor(1, 1, 1, 1)
end

-- Stage state
local currentHeroKey = "KNIGHT"
local currentFacing = 1
local currentPose = "idle" -- "idle" | "combat" | "skill"
local previewTime = 0
local atmosphereTime = 0
local attackTimer = 0
local cometQuadPts = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local previewAxeAngle = 0
local previewSkillAge = 0
local surgeTimer = 0
local knightCrackData = nil
local knightCrackScale = 0
local temporaryAttackTimer = 0
local barbarianThrowTimer = 0
local BARBARIAN_THROW_FRAMES = 58
local BARBARIAN_RELEASE_P = 0.60
local barbarianThrowOverrideP = nil
local barbarianPoseZoom = 1.0
local barbarianPoseZoomTarget = 1.0
local snapBarbarianZoom = false

-- 2.5D Micro-Parallax
local targetParallaxX, targetParallaxY = 0, 0
local currentParallaxX, currentParallaxY = 0, 0

-- Preallocated pools
local MAX_PARTICLES = 36
local particles = {}
for i = 1, MAX_PARTICLES do
  particles[i] = {
    x = (((i * 73) % 340) - 170),
    y = 40 + ((i * 41) % 120),
    vy = 0.35 + ((i * 17) % 85) * 0.01,
    vx = (((i * 29) % 100) - 50) * 0.01,
    size = 1.8 + ((i * 13) % 32) * 0.1,
    alpha = 0.2 + ((i * 23) % 80) * 0.01,
    life = (i * 11) % 100,
    maxLife = 0,
    seed = (i * 3.7) % 10,
    color = nil
  }
end

local MAX_SHOCKWAVES = 4
local shockwaves = {}
for i = 1, MAX_SHOCKWAVES do
  shockwaves[i] = { active = false, radius = 20, maxRadius = 220, alpha = 0.9, speed = 5.5 }
end

  -- Exact iconic preview frame defaults for instant pose visual clarity
local ICONIC_COMBAT_FRAME = {
  KNIGHT = 27,
  MAGE = 26,
  ROGUE = 16,
  BARBARIAN = 18,
  ALCHEMIST = 22
}
local ICONIC_SKILL_AGE = {
  KNIGHT = 12,
  MAGE = 36,
  ROGUE = 28,
  BARBARIAN = 18,
  ALCHEMIST = 22
}

-- Reusable hero anim state table (zero GC)
local heroAnimState = {}

local function getAxeSpinSpeed(berserkTimer)
  return (berserkTimer and berserkTimer > 0) and AXE_BERSERK_SPIN_SPEED or AXE_BASE_SPIN_SPEED
end

local function getSkillDuration(hk)
  if hk == "ALCHEMIST" then return valeriaUlt.VALERIA_ULT_VISUAL_DURATION + 36 end
  if hk == "ROGUE" then return kaelUlt.KAEL_ULT.duration + 36 end
  if hk == "MAGE" then return ignisUlt.CFG.totalDuration + 24 end
  if hk == "BARBARIAN" then return kragdorUlt.CFG.duration end
  return kragdorUlt.CFG.duration + 36
end

function M.computeHeroScale(width, height, isDesktop)
  local isCompact = height < 250 or width < 250
  local isTall = height >= 310
  local targetScale = isCompact and 4.8 or (isTall and 6.6 or 5.8)

  local maxSafeScaleH = (height * 0.72) / 44
  local maxSafeScaleW = isDesktop and ((width * 0.82) / 70) or ((width * 0.92) / 62)
  local safeScale = math_min(targetScale, math_max(3.4, math_min(maxSafeScaleH, maxSafeScaleW)))

  local heroScale
  if isDesktop then
    heroScale = math_min(
      safeScale * 1.25 * math_max(1, height / 700),
      (width * 0.96) / 70,
      (height * 0.60) / 44
    )
  else
    heroScale = math_min(
      safeScale * 1.15,
      (width * 0.86) / 56,
      (height * 0.54) / 44
    )
  end
  return heroScale, isCompact, isTall
end

function M.computeStageMetrics(width, height, isMobile, bottomReserve, topReserve)
  local desktop = not isMobile
  local topR = (not desktop and topReserve) or 0
  local botR = bottomReserve or 0
  local availH = desktop and math_max(120, height - botR) or math_max(120, height - topR - botR)
  local stageInset = desktop and math_min(26, availH * 0.055) or 0
  local heroHeight = desktop and math_max(80, availH - math_min(64, availH * 0.16)) or availH
  local heroScale, isCompact, isTall = M.computeHeroScale(width, heroHeight, desktop)
  local centerX = width * 0.5
  local centerY
  if desktop then
    centerY = stageInset + (isCompact and (heroHeight * 0.52) or (isTall and (heroHeight * 0.45) or (heroHeight * 0.47)))
  else
    centerY = topR + math_floor(availH * 0.49 + 0.5)
  end
  local footY = centerY + math_floor(13.2 * heroScale + 0.5)
  local rx = math_floor(heroScale * 24.2 + 0.5)
  local ry = math_floor(rx * 0.275 + 0.5)
  local rosetteR = desktop
    and math_floor(math_max(60, math_min(width * 0.22, height * 0.26, heroScale * 17.0)) + 0.5)
    or math_floor(math_max(54, math_min(width * 0.34, availH * 0.30, heroScale * 16.5)) + 0.5)
  local rosetteCY = centerY - math_floor(heroScale * 2.2 + 0.5)
  return {
    desktop = desktop,
    heroScale = heroScale,
    isCompact = isCompact,
    isTall = isTall,
    centerX = centerX,
    centerY = centerY,
    footY = footY,
    rx = rx,
    ry = ry,
    rosetteR = rosetteR,
    rosetteCY = rosetteCY
  }
end

local function triggerSurge(heroKey, noAudio)
  for i = 1, MAX_SHOCKWAVES do
    local sw = shockwaves[i]
    if not sw.active then
      sw.active = true
      sw.radius = 20
      sw.maxRadius = 220
      sw.alpha = 0.9
      sw.speed = 5.5
      break
    end
  end
  local cols = THEME_COLORS[heroKey or currentHeroKey] or THEME_COLORS.KNIGHT
  local spawned = 0
  for i = MAX_PARTICLES, 1, -1 do
    local p = particles[i]
    if p.maxLife == 0 then
      local a = (spawned / 16) * TAU + math_random() * 0.3
      local spd = 3.5 + math_random() * 5.0
      p.x = 0
      p.y = 70
      p.vx = math_cos(a) * spd
      p.vy = -(math_sin(a) * spd * 0.6 - 1.8)
      p.size = 3.0 + math_random() * 3.5
      p.alpha = 1.0
      p.life = 0
      p.maxLife = 40 + math_random() * 25
      p.color = (math_random() > 0.4) and cols.primary or cols.secondary
      spawned = spawned + 1
      if spawned >= 16 then break end
    end
  end
  surgeTimer = MAX_SURGE_TIMER
  if not noAudio then
    audio.play("charge", 0.55)
  end
end

function M.init()
  heroTransition.cancel()
end

function M.reset(heroKey)
  currentHeroKey = THEME_COLORS[heroKey] and heroKey or "KNIGHT"
  currentPose = "idle"
  currentFacing = 1
  attackTimer = 0
  previewAxeAngle = 0
  previewSkillAge = 0
  surgeTimer = 0
  temporaryAttackTimer = 0
  barbarianThrowTimer = 0
  barbarianThrowOverrideP = nil
  barbarianPoseZoom = 1.0
  barbarianPoseZoomTarget = 1.0
  snapBarbarianZoom = false
  knightCrackData = nil
  knightCrackScale = 0
  targetParallaxX, targetParallaxY = 0, 0
  currentParallaxX, currentParallaxY = 0, 0
  heroTransition.cancel()
end

function M.setHero(heroKey, opts)
  opts = opts or {}
  if not THEME_COLORS[heroKey] then heroKey = "KNIGHT" end
  if opts.silent then
    heroTransition.cancel()
    currentHeroKey = heroKey
    attackTimer = 0
    previewAxeAngle = 0
    previewSkillAge = 0
    knightCrackData = nil
    knightCrackScale = 0
    temporaryAttackTimer = 0
    barbarianThrowTimer = 0
    barbarianThrowOverrideP = nil
    barbarianPoseZoom = 1.0
    barbarianPoseZoomTarget = 1.0
    snapBarbarianZoom = false
    return
  end
  if currentHeroKey ~= heroKey or (heroTransition.isTransitionActive() and heroTransition.getToHeroKey() ~= heroKey) then
    attackTimer = 0
    previewAxeAngle = 0
    previewSkillAge = 0
    knightCrackData = nil
    knightCrackScale = 0
    temporaryAttackTimer = 0
    barbarianThrowTimer = 0
    barbarianThrowOverrideP = nil
    barbarianPoseZoom = 1.0
    barbarianPoseZoomTarget = 1.0
    snapBarbarianZoom = false
    local prev = currentHeroKey
    heroTransition.startTransition(prev, heroKey, {
      noAudio = opts.noAudio,
      onSwap = function(newHk)
        currentHeroKey = newHk
        triggerSurge(newHk, opts.noAudio)
      end
    })
  end
end

function M.getHero() return currentHeroKey end
function M.getPose() return currentPose end
function M.getFacing() return currentFacing end
function M.getParallax() return currentParallaxX, currentParallaxY end

function M.setFacing(dir)
  currentFacing = (dir and dir < 0) and -1 or 1
end

function M.flipFacing()
  currentFacing = -currentFacing
  return currentFacing
end

function M.triggerAttack(noAudio)
  attackTimer = 0
  previewAxeAngle = 0
  surgeTimer = MAX_SURGE_TIMER
  if currentPose == "idle" then
    temporaryAttackTimer = ATTACK_CYCLE_FRAMES
  end
  if currentHeroKey == "BARBARIAN" then
    barbarianThrowTimer = BARBARIAN_THROW_FRAMES
    barbarianThrowOverrideP = nil
    previewAxeAngle = 0
  end
  if not noAudio then
    local sfxMap = {
      KNIGHT = "hammer_slam", MAGE = "fire_cast", ROGUE = "blade_throw",
      BARBARIAN = "axe_cleave", ALCHEMIST = "potion_throw"
    }
    audio.play(sfxMap[currentHeroKey] or "click", 0.75)
  end
end

function M.setPose(mode, opts)
  opts = opts or {}
  if mode ~= "idle" and mode ~= "combat" and mode ~= "skill" then return end
  currentPose = mode
  temporaryAttackTimer = 0
  if mode == "combat" then
    attackTimer = opts.frame or (ICONIC_COMBAT_FRAME[currentHeroKey] or 0)
    knightCrackData = nil
    knightCrackScale = 0
    if currentHeroKey == "BARBARIAN" then
      barbarianThrowTimer = opts.frame and 0 or BARBARIAN_THROW_FRAMES
      barbarianThrowOverrideP = nil
    end
    if not opts.noAudio and not opts.silent then
      M.triggerAttack(false)
      attackTimer = opts.frame or 0
      if currentHeroKey == "BARBARIAN" then
        barbarianThrowTimer = BARBARIAN_THROW_FRAMES
      end
    end
  elseif mode == "skill" then
    previewSkillAge = opts.frame or (ICONIC_SKILL_AGE[currentHeroKey] or 0)
    if not opts.noAudio and not opts.silent then
      if currentHeroKey == "BARBARIAN" then
        audio.play("barbarian_roar", 0.75)
      else
        triggerSurge(currentHeroKey, false)
      end
    end
  else
    attackTimer = 0
    if not opts.noAudio and not opts.silent then
      triggerSurge(currentHeroKey, false)
    end
  end
end

function M.setParallax(nx, ny)
  targetParallaxX = math_max(-1, math_min(1, nx or 0))
  targetParallaxY = math_max(-1, math_min(1, ny or 0))
end

function M.setBarbarianThrowProgress(p)
  barbarianThrowOverrideP = p
  if p ~= nil and p < BARBARIAN_RELEASE_P then
    previewAxeAngle = 0
  end
end

function M.setDeterministicTime(timeSec, poseFrame)
  atmosphereTime = timeSec or 0
  previewTime = atmosphereTime * 60
  currentParallaxX, currentParallaxY = targetParallaxX, targetParallaxY
  snapBarbarianZoom = true
  if poseFrame ~= nil then
    attackTimer = math_max(0, math_min(ATTACK_CYCLE_FRAMES - 1, poseFrame))
    previewSkillAge = math_max(0, poseFrame) % getSkillDuration(currentHeroKey)
    local berserk = (currentHeroKey == "BARBARIAN" and currentPose == "skill") and math_max(0, kragdorUlt.CFG.duration - previewSkillAge) or 0
    previewAxeAngle = AXE_SPIN_DIRECTION * poseFrame * getAxeSpinSpeed(berserk)
    knightCrackData = nil
    knightCrackScale = 0
  end
end

function M.update(dt)
  if not dt or dt <= 0 then return end
  local dt60 = math_min(3, dt * 60)
  atmosphereTime = atmosphereTime + dt
  previewTime = previewTime + dt60

  -- Smooth 2.5D parallax lerp (0.07 per 60Hz tick)
  local lerp = 1 - (1 - 0.07) ^ dt60
  currentParallaxX = currentParallaxX + (targetParallaxX - currentParallaxX) * lerp
  currentParallaxY = currentParallaxY + (targetParallaxY - currentParallaxY) * lerp

  heroTransition.update(dt)
  if surgeTimer > 0 then surgeTimer = math_max(0, surgeTimer - dt60) end
  if temporaryAttackTimer > 0 then temporaryAttackTimer = math_max(0, temporaryAttackTimer - dt60) end
  if barbarianThrowTimer > 0 then barbarianThrowTimer = math_max(0, barbarianThrowTimer - dt60) end

  local zLerp = 1 - (1 - 0.14) ^ dt60
  barbarianPoseZoom = barbarianPoseZoom + (barbarianPoseZoomTarget - barbarianPoseZoom) * zLerp

  if currentPose == "skill" then
    previewSkillAge = (previewSkillAge + dt60) % getSkillDuration(currentHeroKey)
  end

  local isCombatActive = (currentPose == "combat" or temporaryAttackTimer > 0)
  if currentHeroKey == "BARBARIAN" and (isCombatActive or currentPose == "skill") then
    local holdForDraw = (currentPose == "combat") and (
      (barbarianThrowOverrideP ~= nil and barbarianThrowOverrideP < BARBARIAN_RELEASE_P)
      or (barbarianThrowTimer > 0 and (1 - barbarianThrowTimer / BARBARIAN_THROW_FRAMES) < BARBARIAN_RELEASE_P)
    )
    if holdForDraw then
      previewAxeAngle = 0
    else
      local berserk = (currentPose == "skill") and math_max(0, kragdorUlt.CFG.duration - previewSkillAge) or 0
      previewAxeAngle = (previewAxeAngle + AXE_SPIN_DIRECTION * getAxeSpinSpeed(berserk) * dt60) % TAU
    end
  end

  if isCombatActive then
    attackTimer = (attackTimer + dt60) % ATTACK_CYCLE_FRAMES
  else
    attackTimer = 0
  end

  -- Step shockwaves
  for i = 1, MAX_SHOCKWAVES do
    local sw = shockwaves[i]
    if sw.active then
      sw.radius = sw.radius + sw.speed * dt60
      sw.alpha = sw.alpha * (0.94 ^ dt60)
      if sw.radius >= sw.maxRadius or sw.alpha <= 0.02 then
        sw.active = false
      end
    end
  end

  -- Step atmospheric particles
  for i = 1, MAX_PARTICLES do
    local p = particles[i]
    p.y = p.y - p.vy * dt60
    p.x = p.x + (p.vx + math_sin(previewTime * 0.04 + p.seed) * 0.3) * dt60
    p.alpha = p.alpha - 0.008 * dt60
    if p.maxLife > 0 then
      p.life = p.life + dt60
      if p.life >= p.maxLife then p.alpha = 0 end
    end
    if p.alpha <= 0 or p.y < -220 then
      p.x = (((i * 73 + math_floor(previewTime * 3)) % 280) - 140)
      p.y = 25 + ((i * 29) % 45)
      p.alpha = 0.5 + ((i * 19) % 50) * 0.01
      p.vy = 0.45 + ((i * 13) % 95) * 0.01
      p.vx = (((i * 31) % 100) - 50) * 0.01
      p.color = nil
      p.maxLife = 0
      p.life = 0
    end
  end
end

-- ============================================================================
-- Weapon Preview Primitives (1:1 port of characterPreview.js:1617-1841)
-- ============================================================================

-- Pre-allocated scratch & gradients for unified Kael dagger preview
local rogueDaggerScratch = { isDetailed = true, inFlight = true }
local ROGUE_RIBBON_NORMAL = vg.compileStops({
  { 0.0, "rgba(192, 132, 252, 0.85)" },
  { 0.5, "rgba(124, 58, 237, 0.45)" },
  { 1.0, "rgba(88, 28, 135, 0)" },
})
local ROGUE_RIBBON_SPECTRAL = vg.compileStops({
  { 0.0, "rgba(243, 232, 255, 0.92)" },
  { 0.5, "rgba(56, 189, 248, 0.58)" },
  { 1.0, "rgba(124, 58, 237, 0)" },
})

local function drawPreviewThrownDagger(ox, oy, ang, flyP, alpha, scale, isSpectral)
  local dist = flyP * 48 * scale
  local ca, sa = math_cos(ang), math_sin(ang)
  local dx, dy = ox + ca * dist, oy + sa * dist
  local tailLen = math_min(dist + 8 * scale, 26 * scale)
  local tx, ty = dx - ca * tailLen, dy - sa * tailLen
  local nx, ny = -sa, ca
  local hw = 2.6 * scale

  vg.push()
  vg.mulAlpha(alpha)
  vg.beginPath()
  vg.moveTo(dx + nx * hw, dy + ny * hw)
  vg.lineTo(tx, ty)
  vg.lineTo(dx - nx * hw, dy - ny * hw)
  vg.closePath()
  vg.setFillGradient(vg.linearGradientCompiled(dx, dy, tx, ty, isSpectral and ROGUE_RIBBON_SPECTRAL or ROGUE_RIBBON_NORMAL))
  vg.fill()

  vg.setStrokeColor(1, 1, 1, 0.9)
  vg.setLineWidth(math_max(1.0, 0.95 * scale))
  vg.setLineCap("round")
  vg.beginPath()
  vg.moveTo(dx, dy)
  vg.lineTo(dx - ca * (tailLen * 0.55), dy - sa * (tailLen * 0.55))
  vg.stroke()

  rogueDaggerScratch.isSpectral = isSpectral
  rogueDaggerScratch.isEvolved = false
  rogueDaggerScratch.isDetailed = true
  rogueDaggerScratch.inFlight = true
  vg.push()
  vg.translate(dx, dy)
  vg.rotate(ang)
  vg.scale(scale * 0.72, scale * 0.72)
  heroIndex.kael.drawDagger(nil, rogueDaggerScratch)
  vg.pop()
  vg.pop()
end

local valeriaFlaskPreviewScratch = { isDetailed = true, inFlight = true, isVolatile = false, isEvolved = false }
local VALERIA_RIBBON_STOPS = vg.compileStops({
  { 0.0, "rgba(214, 162, 232, 0.80)" },
  { 0.5, "rgba(155, 89, 182, 0.42)" },
  { 1.0, "rgba(108, 52, 131, 0)" },
})

local function drawStormStaff(x, y, angle, scale, alpha)
  vg.push()
  vg.translate(x, y)
  vg.rotate(angle)
  vg.mulAlpha(alpha or 1)
  vg.scale(scale, scale)
  heroIndex.ignis.drawStaff(heroIndex.getCharacter("MAGE").color, false, previewTime, 0, true)
  vg.pop()
end

-- 2-layer anatomical contact shadow
local function drawSimpleHeroShadow(cx, cy, heroKey, facing, heroScale, pose, skillAge, t)
  local isSkill = (pose == "skill")
  local isCombat = (pose == "combat")
  local bobFactor = isCombat and 1.2 or 1.0
  local breathBob = math_sin(t * 0.06) * 2.8 * bobFactor
  local bob = isCombat and 0 or (math_sin(t * 0.05) * 0.8)

  local originX = cx
  local originY = cy + breathBob

  local m = HERO_FOOT_METRICS[heroKey] or HERO_FOOT_METRICS.KNIGHT
  local soleY = originY + (m.soleY + bob) * heroScale
  local footLX = originX + facing * m.leftX * heroScale
  local footRX = originX + facing * m.rightX * heroScale

  local shadowAlpha = 1.0
  if isSkill and heroKey == "ROGUE" and skillAge < kaelUlt.KAEL_ULT.duration then
    shadowAlpha = math_max(0.20, 1 - (skillAge / 18) * 0.8)
  end

  vg.push()
  vg.setIdentity()
  vg.mulAlpha(shadowAlpha)

  -- Layer 1: Ambient penumbra + mid-leg bridge AO
  local penRx = math_floor(heroScale * 14.5 + 0.5)
  local penRy = math_floor(heroScale * 4.2 + 0.5)
  local penCY = soleY - math_floor(heroScale * 0.5 + 0.5)
  local bodyGrad = vg.radialGradientCompiled(0, 0, 0, 0, 0, 1, SHADOW_BODY_STOPS)
  vg.push()
  vg.translate(originX, penCY)
  vg.scale(penRx, penRy)
  vg.setFillGradient(bodyGrad)
  vg.fillCircle(0, 0, 1, 28)
  vg.setFillGradient(nil)
  vg.pop()

  local midX = (footLX + footRX) * 0.5
  local bridgeRx = math_max(math_abs(footRX - footLX) * 0.72, heroScale * 3.8)
  local bridgeRy = math_floor(heroScale * 1.6 + 0.5)
  local bridgeGrad = vg.radialGradientCompiled(0, 0, 0, 0, 0, 1, SHADOW_BRIDGE_STOPS)
  vg.push()
  vg.translate(midX, soleY - math_floor(heroScale * 0.3 + 0.5))
  vg.scale(bridgeRx, bridgeRy)
  vg.setFillGradient(bridgeGrad)
  vg.fillCircle(0, 0, 1, 20)
  vg.setFillGradient(nil)
  vg.pop()

  -- Layer 2: Direct Boot Contact AO
  local bootRx = math_floor(heroScale * m.bootRx + 0.5)
  local bootRy = math_max(1.8, math_floor(heroScale * m.bootRy + 0.5))
  local contactY = soleY - math_max(0.5, heroScale * 0.12)
  local creaseGrad = vg.radialGradientCompiled(0, 0, 0, 0, 0, 1, SHADOW_CREASE_STOPS)

  for f = 1, 2 do
    local fx = (f == 1) and footLX or footRX
    vg.push()
    vg.translate(fx, contactY)
    vg.scale(bootRx * 1.15, bootRy * 1.25)
    vg.setFillGradient(creaseGrad)
    vg.fillCircle(0, 0, 1, 18)
    vg.setFillGradient(nil)
    vg.pop()

    vg.setFillColor(0, 0, 0, 0.92)
    vg.fillEllipse(fx, contactY, bootRx * 0.88, bootRy * 0.72, 0, 16)

    vg.setStrokeColor(0, 0, 0, 0.94)
    vg.setLineWidth(math_max(1.0, heroScale * 0.28))
    vg.beginPath()
    vg.moveTo(fx - bootRx * 0.65, soleY)
    vg.lineTo(fx + bootRx * 0.65, soleY)
    vg.stroke()
  end

  vg.pop()
end

local function drawShockwaves(cx, footY, colors)
  local prim = colors.primary or "#f1c40f"
  for i = 1, MAX_SHOCKWAVES do
    local sw = shockwaves[i]
    if sw.active and sw.alpha > 0.02 then
      vg.push()
      vg.setIdentity()
      vg.translate(cx, footY)
      vg.scale(1, 0.35)
      vg.setStrokeColor(prim)
      vg.setAlpha(sw.alpha)
      vg.setLineWidth(math_max(0.5, 3.8 * sw.alpha))
      vg.strokeCircle(0, 0, sw.radius, 36)
      vg.pop()
    end
  end
end

-- Per-hero shaped atmospheric particles (convex decompositions for vg.fill safety)
local function drawAtmosphericParticles(x, y, heroKey, colors, ambientLimit, t)
  vg.push()
  vg.setIdentity()
  for i = 1, MAX_PARTICLES do
    local p = particles[i]
    if i <= ambientLimit or p.maxLife > 0 then
      local px, py = x + p.x, y + p.y
      local a = math_max(0, math_min(1, p.alpha * 0.8))
      if a > 0.01 then
        if heroKey == "ALCHEMIST" then
          local r = p.size * 1.25
          vg.setFillColor((i % 2 == 0) and colors.secondary or "#b967ff")
          vg.setAlpha(math_max(0, p.alpha * 0.38))
          vg.fillCircle(px, py, r, 12)
          vg.setStrokeColor((i % 2 == 0) and colors.primary or "#d6a2e8")
          vg.setLineWidth(1.0)
          vg.setAlpha(math_max(0, p.alpha * 0.85))
          vg.strokeCircle(px, py, r, 12)
        elseif heroKey == "MAGE" then
          vg.push()
          vg.translate(px, py)
          vg.rotate(t * 0.05 + p.seed)
          local fs = p.size * 1.15
          vg.setFillColor((i % 3 == 0) and "#ff4757" or ((i % 3 == 1) and "#e67e22" or "#f1c40f"))
          vg.setAlpha(a)
          vg.beginPath()
          vg.moveTo(0, -fs * 1.5)
          vg.quadraticCurveTo(fs * 0.9, -fs * 0.3, fs * 0.6, fs * 0.8)
          vg.quadraticCurveTo(0, fs * 1.2, -fs * 0.6, fs * 0.8)
          vg.quadraticCurveTo(-fs * 0.9, -fs * 0.3, 0, -fs * 1.5)
          vg.closePath()
          vg.fill()
          vg.pop()
        elseif heroKey == "BARBARIAN" then
          vg.push()
          vg.translate(px, py)
          vg.rotate(t * 0.06 + p.seed)
          vg.setFillColor((i % 3 == 0) and "#ff7675" or ((i % 3 == 1) and "#f39c12" or "#ffffff"))
          vg.setAlpha(a)
          vg.fillRect(-p.size * 0.7, -p.size * 0.7, p.size * 1.4, p.size * 1.4)
          vg.pop()
        elseif heroKey == "KNIGHT" then
          -- Convex decomposition: 2 crossed narrow diamonds = crisp 4-point star
          vg.push()
          vg.translate(px, py)
          vg.rotate(t * 0.04 + p.seed)
          local s = p.size * 1.05
          vg.setFillColor((i % 3 == 0) and "#ffeaa7" or ((i % 3 == 1) and "#fbc531" or "#ffffff"))
          vg.setAlpha(a)
          vg.beginPath()
          vg.moveTo(0, -s * 1.6); vg.lineTo(s * 0.4, 0); vg.lineTo(0, s * 1.6); vg.lineTo(-s * 0.4, 0)
          vg.closePath(); vg.fill()
          vg.beginPath()
          vg.moveTo(-s * 1.6, 0); vg.lineTo(0, -s * 0.4); vg.lineTo(s * 1.6, 0); vg.lineTo(0, s * 0.4)
          vg.closePath(); vg.fill()
          vg.pop()
        elseif heroKey == "ROGUE" then
          vg.push()
          vg.translate(px, py)
          vg.rotate(t * 0.08 + p.seed)
          local ls = p.size * 1.2
          vg.setFillColor((i % 4 == 0) and "#c084fc" or "#7c3aed")
          vg.setAlpha(a)
          vg.beginPath()
          vg.moveTo(0, -ls * 1.8); vg.lineTo(ls * 0.4, 0); vg.lineTo(0, ls * 1.8); vg.lineTo(-ls * 0.4, 0)
          vg.closePath(); vg.fill()
          vg.pop()
        else
          vg.setFillColor(p.color or colors.primary)
          vg.setAlpha(a)
          vg.fillCircle(px, py, p.size, 8)
        end
      end
    end
  end
  vg.pop()
end

-- Real ATAQUE weapon previews (1:1 characterPreview.js:1347-1612)
local function drawHeroWeaponAttack(cx, cy, heroKey, facing, scale, t, crackCache)
  vg.push()
  vg.setIdentity()
  vg.translate(cx, cy)
  vg.scale(facing, 1)

  if heroKey == "KNIGHT" then
    local slamFrame = 26
    local impactProg = math_max(0, math_min(1, (t - slamFrame) / 30))
    if t < slamFrame then
      local windupT = t / slamFrame
      vg.push()
      vg.translate(30.5 * scale, 16 * scale)
      vg.scale(1, 0.45)
      vg.setStrokeColor(241/255, 196/255, 15/255, windupT * 0.75)
      vg.setLineWidth(2.2)
      vg.strokeCircle(0, 0, 26 * (1 - windupT * 0.35), 28)
      vg.pop()
    else
      local cd = crackCache or groundCracks.generateGroundCracks(0.15, 36 * scale, 2, false)
      local alpha = 1 - impactProg
      vg.push()
      vg.translate(30.5 * scale, 16 * scale)
      vg.scale(1, 0.55)
      groundCracks.drawDetailedGroundCracks(cd, impactProg, alpha, 0.65)
      vg.pop()
      -- Subtle golden impact pulse around epicenter
      if alpha > 0.05 then
        vg.push()
        vg.translate(30.5 * scale, 16 * scale)
        vg.scale(1, 0.45)
        vg.setStrokeColor(241/255, 196/255, 15/255, alpha * 0.8)
        vg.setLineWidth(2.2)
        vg.strokeCircle(0, 0, (12 + impactProg * 36) * (scale * 0.4), 28)
        vg.pop()
      end
    end
  elseif heroKey == "MAGE" then
    local castFrame = 16
    local fireballLife = 32
    local tipX, tipY = 18.5 * scale, -20.0 * scale

    if t < castFrame then
      local prepT = t / castFrame
      local flareR = (3.0 + prepT * 8.5) * (scale * 0.4)
      vg.setFillColor("rgba(243, 156, 18, 0.34)"); vg.fillCircle(tipX, tipY, flareR * 1.6, 18)
      vg.setFillColor("#f1c40f"); vg.fillCircle(tipX, tipY, flareR * 0.85, 16)
      vg.setFillColor("#ffffff"); vg.fillCircle(tipX, tipY, flareR * 0.40, 12)
      -- Converging golden charge sparks
      for k = 0, 3 do
        local a = k * (math_pi * 0.5) + t * 0.25
        local d = (1 - prepT) * 14 * (scale * 0.45) + 3
        vg.setFillColor(1, 232/255, 150/255, 0.55 + prepT * 0.4)
        vg.fillCircle(tipX + math_cos(a) * d, tipY + math_sin(a) * d, math_max(1.2, 1.6 * scale * 0.3), 8)
      end
    elseif t < castFrame + fireballLife then
      local flyP = (t - castFrame) / fireballLife
      local fbX = tipX + flyP * 36 * scale
      local fbY = tipY + math_sin(flyP * math_pi) * -2.0 * scale + flyP * 2.0 * scale
      local fbR = 8.5 * scale * 0.42

      -- Tapered flame comet ribbon (convex quad segments matching staffRenderer.lua)
      local segs = 8
      local tailLen = 28 * scale * 0.65
      local qPts = cometQuadPts
      for s = 0, segs - 1 do
        local f0 = s / segs
        local f1 = (s + 1) / segs
        local x0 = fbX - f0 * tailLen
        local x1 = fbX - f1 * tailLen
        local y0 = fbY + math_sin(t * 0.38 + f0 * 4.2) * (fbR * 0.22 * (1 - f0))
        local y1 = fbY + math_sin(t * 0.38 + f1 * 4.2) * (fbR * 0.22 * (1 - f1))
        local w0 = fbR * 1.15 * ((1 - f0) ^ 0.8)
        local w1 = fbR * 1.15 * ((1 - f1) ^ 0.8)
        local a0 = (1 - f0) * 0.72
        qPts[1][1], qPts[1][2] = x0, y0 - w0
        qPts[2][1], qPts[2][2] = x1, y1 - w1
        qPts[3][1], qPts[3][2] = x1, y1 + w1
        qPts[4][1], qPts[4][2] = x0, y0 + w0
        vg.setFillColor(230/255, 110/255, 30/255, a0)
        vg.fillPolygon(qPts)

        local gw0, gw1 = w0 * 0.62, w1 * 0.62
        qPts[1][2], qPts[2][2], qPts[3][2], qPts[4][2] = y0 - gw0, y1 - gw1, y1 + gw1, y0 + gw0
        vg.setFillColor(245/255, 198/255, 38/255, (1 - f0) * 0.86)
        vg.fillPolygon(qPts)

        if s < 4 then
          local cw0, cw1 = w0 * 0.26, w1 * 0.26
          qPts[1][2], qPts[2][2], qPts[3][2], qPts[4][2] = y0 - cw0, y1 - cw1, y1 + cw1, y0 + cw0
          vg.setFillColor(1, 1, 0.92, (1 - f0 * 1.8) * 0.9)
          vg.fillPolygon(qPts)
        end
      end

      -- Teardrop fiery orb + rotating plasma ring
      vg.setFillColor("rgba(243, 156, 18, 0.45)"); vg.fillCircle(fbX, fbY, fbR * 1.75, 18)
      vg.setFillColor("#e67e22")
      vg.beginPath()
      vg.moveTo(fbX + fbR * 1.45, fbY)
      vg.quadraticCurveTo(fbX + fbR * 0.2, fbY - fbR * 1.25, fbX - fbR * 1.4, fbY - fbR * 0.42)
      vg.lineTo(fbX - fbR * 1.8, fbY)
      vg.lineTo(fbX - fbR * 1.4, fbY + fbR * 0.42)
      vg.quadraticCurveTo(fbX + fbR * 0.2, fbY + fbR * 1.25, fbX + fbR * 1.45, fbY)
      vg.closePath()
      vg.fill()
      vg.setFillColor("#f1c40f"); vg.fillEllipse(fbX, fbY, fbR * 0.95, fbR * 0.72, 0, 14)
      vg.setFillColor("#ffffff"); vg.fillEllipse(fbX + fbR * 0.18, fbY, fbR * 0.50, fbR * 0.38, 0, 12)
      vg.setStrokeColor("rgba(255, 235, 120, 0.88)"); vg.setLineWidth(1.4)
      vg.strokeEllipse(fbX, fbY, fbR * 1.38, fbR * 0.48, t * 0.24, 18)
    elseif t < castFrame + fireballLife + 12 then
      local expP = (t - (castFrame + fireballLife)) / 12
      local expX, expY = tipX + 36 * scale, tipY + 2.0 * scale
      local expR = (10 + expP * 18) * (scale * 0.4)
      local alpha = 1 - expP
      vg.setFillColor(1, 235/255, 150/255, alpha * 0.38)
      vg.fillCircle(expX, expY, expR, 20)
      vg.setStrokeColor(243/255, 156/255, 18/255, alpha)
      vg.setLineWidth(2.2)
      vg.strokeCircle(expX, expY, expR, 24)
    end
  elseif heroKey == "ROGUE" then
    if t >= 13 and t <= 44 then
      local fly1 = (t - 13) / 31
      local alpha1 = 1 - (fly1 ^ 1.8)
      drawPreviewThrownDagger(12 * scale, -1.5 * scale, 0.08, fly1, alpha1, scale, false)
    end
    if t >= 43 and t <= 72 then
      local fly2 = (t - 43) / 29
      local alpha2 = 1 - (fly2 ^ 1.8)
      drawPreviewThrownDagger(11 * scale, -3.0 * scale, -0.10, fly2, alpha2, scale, true)
    end
  elseif heroKey == "ALCHEMIST" then
    local throwFrame = 16
    local landFrame = 38
    local startX, startY = 13.0 * scale, -3.2 * scale
    local landX, landY = 40 * scale, 22 * scale

    if t < throwFrame then
      -- Valéria herself holds the unified Erlenmeyer during windup (zero duplicate flask!)
      local prep = t / throwFrame
      vg.setFillColor(214 / 255, 162 / 255, 232 / 255, 0.55 + prep * 0.35)
      vg.fillCircle(9.5 * scale + math_sin(t * 0.35) * 1.5 * scale, -6.5 * scale - prep * 1.5 * scale, 1.3 * (scale * 0.45), 8)
      vg.setFillColor(1, 1, 1, 0.7)
      vg.fillCircle(7.0 * scale - math_cos(t * 0.3) * 1.4 * scale, -4.5 * scale - prep * 1.2 * scale, 0.9 * (scale * 0.45), 6)
    elseif t < landFrame then
      local flyT = (t - throwFrame) / (landFrame - throwFrame)
      local fX = startX + flyT * (landX - startX)
      local fY = startY + flyT * (landY - startY) - math_sin(flyT * math_pi) * (32 * scale)
      local prevT = math_max(0, flyT - 0.16)
      local pX = startX + prevT * (landX - startX)
      local pY = startY + prevT * (landY - startY) - math_sin(prevT * math_pi) * (32 * scale)
      local segAng = math.atan2(pY - fY, pX - fX)
      local nx, ny = -math_sin(segAng), math_cos(segAng)
      local hw = 2.6 * scale

      vg.beginPath()
      vg.moveTo(fX + nx * hw, fY + ny * hw)
      vg.lineTo(pX, pY)
      vg.lineTo(fX - nx * hw, fY - ny * hw)
      vg.closePath()
      vg.setFillGradient(vg.linearGradientCompiled(fX, fY, pX, pY, VALERIA_RIBBON_STOPS))
      vg.fill()

      local rot = flyT * math_pi * 3.2
      valeriaFlaskPreviewScratch.tFrame = t
      valeriaFlaskPreviewScratch.isEvolved = false
      valeriaFlaskPreviewScratch.isVolatile = false
      valeriaFlaskPreviewScratch.isDetailed = true
      valeriaFlaskPreviewScratch.inFlight = true
      vg.push()
      vg.translate(fX, fY)
      vg.rotate(rot)
      vg.scale(scale * 0.80, scale * 0.80)
      heroIndex.valeria.drawFlask(valeriaFlaskPreviewScratch)
      vg.pop()
    elseif t <= landFrame + 34 then
      local ageLand = t - landFrame
      local puddleLife = ageLand / 34
      local alpha = 1 - puddleLife
      local puddleR = (16 + puddleLife * 12) * scale * 0.4

      vg.push()
      vg.scale(1, 0.38)
      vg.setFillColor(155/255, 89/255, 182/255, alpha * 0.45)
      vg.fillEllipse(landX, landY * 2.6, puddleR * 1.5, puddleR, 0, 24)
      vg.setFillColor(162/255, 155/255, 254/255, alpha * 0.75)
      vg.fillEllipse(landX, landY * 2.6, puddleR, puddleR * 0.65, 0, 24)
      if ageLand < 6 then
        local sp = ageLand / 6
        vg.setStrokeColor(240 / 255, 210 / 255, 1.0, (1 - sp) * 0.85)
        vg.setLineWidth(2.0)
        vg.strokeEllipse(landX, landY * 2.6, puddleR * (0.9 + sp * 1.0), puddleR * (0.65 + sp * 0.7), 0, 24)
      end
      vg.pop()

      for b = 0, 3 do
        local bx = landX + math_sin(t * 0.2 + b * 2) * (puddleR * 0.8)
        local by = landY - ((t * 0.6 + b * 5) % 18)
        vg.setFillColor("#d6a2e8"); vg.fillCircle(bx, by, 2.0, 10)
        vg.setStrokeColor("#ffffff"); vg.setLineWidth(0.8); vg.strokeCircle(bx, by, 2.0, 10)
      end
    end
  end

  vg.pop()
end

local function populateAndDrawHero(heroKey, x, y, facing, heroScale, pose, atkT, skillAge, t, alpha, scaleX, scaleY, offsetY, barbThrowP, axeAngleVal)
  local isSkill = (pose == "skill")
  local isCombat = (pose == "combat")
  local breathBob = math_sin(t * 0.06) * 2.8 * (isCombat and 1.2 or 1.0)
  local berserk = (heroKey == "BARBARIAN" and isSkill) and math_max(1, kragdorUlt.CFG.duration - skillAge) or 0
  local isKnightSwing = (isCombat and heroKey == "KNIGHT")
  local knightProg = isKnightSwing and math_max(0, math_min(1, atkT / KNIGHT_SWING_FRAMES)) or -1

  local hx = x
  local hy = y + breathBob + (offsetY or 0) * heroScale

  heroAnimState.x = 0
  heroAnimState.y = 0
  heroAnimState.facing = facing
  heroAnimState.scale = heroScale
  heroAnimState.effectHeadroom = math_max(23, y / math_max(0.5, heroScale) - 10)
  heroAnimState.isMoving = false
  heroAnimState.walkCycle = 0
  heroAnimState.tFrame = t
  heroAnimState.frameCount = t
  heroAnimState.radius = math_floor(heroScale * 4.2 + 0.5)
  heroAnimState.showShadow = false

  heroAnimState.isDashing = isSkill and (heroKey == "KNIGHT")
  heroAnimState.isRetaliating = isSkill and (heroKey == "KNIGHT")
  heroAnimState.dashDuration = (isSkill and heroKey == "KNIGHT") and 12 or 0
  heroAnimState.ignisDashDuration = 0
  heroAnimState.ignisDashVx = facing * 15.5
  heroAnimState.ignisDashVy = 0
  heroAnimState.ignisBeamTimer = (isSkill and heroKey == "MAGE" and skillAge < ignisUlt.CFG.totalDuration) and (ignisUlt.CFG.totalDuration - skillAge) or 0
  heroAnimState.ignisBeamMax = ignisUlt.CFG.totalDuration
  heroAnimState.ignisBeamAngle = (facing >= 0) and 0 or math_pi
  heroAnimState.isHammerAttacking = isKnightSwing
  heroAnimState.hammerProgress = knightProg
  heroAnimState.isBerserk = (berserk > 0)
  heroAnimState.berserkTimer = berserk
  heroAnimState.isAxeOrbiting = (heroKey == "BARBARIAN" and pose ~= "idle")
  heroAnimState.axeThrowProgress = (heroKey == "BARBARIAN" and isCombat) and barbThrowP or nil
  heroAnimState.axeAngle = axeAngleVal or 0
  heroAnimState.showDorsalAxe = (heroKey == "BARBARIAN" and pose == "idle")
  heroAnimState.isPhasing = isSkill and (heroKey == "ROGUE" and skillAge < kaelUlt.KAEL_ULT.duration)
  heroAnimState.invisTimer = (isSkill and heroKey == "ROGUE") and math_max(0, kaelUlt.KAEL_ULT.duration - skillAge) or 0
  local isRogueAttack = (isCombat and heroKey == "ROGUE" and atkT < 62)
  heroAnimState.isSwordAttacking = isRogueAttack
  heroAnimState.swordProgress = isRogueAttack and (atkT / 62) or nil
  heroAnimState.showDorsalBlades = true
  local isMageCast = (isCombat and heroKey == "MAGE" and atkT < 48)
  heroAnimState.isCasting = isMageCast
  heroAnimState.castProgress = isMageCast and (atkT / 48) or nil
  heroAnimState.staffCastTimer = (isSkill and heroKey == "MAGE") and 0 or (isMageCast and 30 or 0)
  local isAlcThrow = (isCombat and heroKey == "ALCHEMIST" and atkT < 46)
  heroAnimState.isThrowing = isAlcThrow
  heroAnimState.throwProgress = isAlcThrow and (atkT / 46) or nil
  heroAnimState.isAlchemistSkill = isSkill and (heroKey == "ALCHEMIST" and skillAge < valeriaUlt.VALERIA_ULT_VISUAL_DURATION)
  heroAnimState.isAlchemistCombat = (isCombat and heroKey == "ALCHEMIST")
  heroAnimState.alchemistSkillTimer = (isSkill and heroKey == "ALCHEMIST") and math_max(0, valeriaUlt.VALERIA_ULT_VISUAL_DURATION - skillAge) or 0
  heroAnimState.fluidColor = isSkill and "#a29bfe" or "#9b59b6"
  heroAnimState.evolvedPotion = isSkill

  vg.push()
  vg.setIdentity()
  vg.translate(hx, hy)
  if scaleX and scaleY and (scaleX ~= 1 or scaleY ~= 1) then
    vg.scale(scaleX, scaleY)
  end
  vg.mulAlpha(alpha or 1)
  heroIndex.renderHeroModel(heroKey, heroAnimState)
  vg.pop()
end

-- Main render call (supports stage bounds (x, y, w, h) & QA overrides!)
function M.draw(x, y, w, h, opts)
  if w <= 0 or h <= 0 then return end
  opts = opts or {}
  local isMobile = not not opts.isMobile
  local metrics = M.computeStageMetrics(w, h, isMobile, opts.bottomReserve, opts.topReserve)
  local heroScale = opts.scaleOverride or metrics.heroScale
  local centerX = x + metrics.centerX
  local centerY = y + metrics.centerY
  local footY = y + metrics.footY
  local rosetteCY = y + metrics.rosetteCY

  local isForcedTrans = opts.transitionOverride ~= nil
  local isTrans = (not opts.heroKeyOverride) and heroTransition.isTransitionActive()
  local transPhase = isForcedTrans and opts.transitionOverride or (isTrans and heroTransition.getPhase() or "none")
  local activeHero = opts.heroKeyOverride or ((isTrans and (transPhase == "descend" or transPhase == "materialization")) and heroTransition.getToHeroKey() or currentHeroKey)
  local pose = opts.poseOverride or currentPose
  local facing = opts.facingOverride or currentFacing
  local atkT = (opts.attackFrameOverride ~= nil) and opts.attackFrameOverride or attackTimer
  local skillAge = (opts.skillAgeOverride ~= nil) and opts.skillAgeOverride or previewSkillAge
  local t = (opts.timeFramesOverride ~= nil) and opts.timeFramesOverride or previewTime
  local isCombatActive = (pose == "combat") or (not opts.poseOverride and temporaryAttackTimer > 0)
  local effectivePose = isCombatActive and "combat" or pose
  local colors = THEME_COLORS[activeHero] or THEME_COLORS.KNIGHT

  -- Parallax offsets (disabled when rendering forced mini-tiles)
  local px = opts.disableParallax and 0 or currentParallaxX
  local py = opts.disableParallax and 0 or currentParallaxY
  local bgOffX, bgOffY = -px * 3.2, -py * 2.0
  local rosOffX, rosOffY = -px * 6.5, -py * 4.0
  local fgOffX, fgOffY = px * 1.6, py * 1.0

  local shakeX, shakeY = 0, 0
  if (isTrans or not opts.heroKeyOverride) and not opts.disableShake then
    shakeX, shakeY = heroTransition.getShakeOffset()
  end

  local fgCX = centerX + fgOffX + shakeX
  local fgCY = centerY + fgOffY + shakeY
  local fgFootY = footY + fgOffY + shakeY

  local activeThrowP = nil
  if activeHero == "BARBARIAN" and effectivePose == "combat" then
    if opts.attackFrameOverride ~= nil then
      activeThrowP = math_min(1, atkT / 42)
    elseif barbarianThrowOverrideP ~= nil then
      activeThrowP = barbarianThrowOverrideP
    elseif barbarianThrowTimer > 0 then
      activeThrowP = 1 - (barbarianThrowTimer / BARBARIAN_THROW_FRAMES)
    end
  end

  local availStageH = math_max(120, h - (opts.bottomReserve or 0) - (isMobile and (opts.topReserve or 0) or 0))
  local isOverrideDraw = (opts.heroKeyOverride ~= nil or opts.poseOverride ~= nil)
  local poseZoom = 1.0
  local waitForZoom = (activeHero == "BARBARIAN" and effectivePose == "combat" and activeThrowP ~= nil and activeThrowP < 0.36)
  if activeHero == "BARBARIAN" and effectivePose ~= "idle" and not waitForZoom then
    local baseScale = heroScale * (opts.cameraScale or 1.0)
    local fitScale = math_min((w * 0.47) / 52.5, (availStageH * 0.46) / 52.5)
    local targetZoom = math_min(1.0, math_max(0.42, fitScale / math_max(0.5, baseScale)))
    if isOverrideDraw then
      poseZoom = targetZoom
    else
      barbarianPoseZoomTarget = targetZoom
      if snapBarbarianZoom then
        barbarianPoseZoom = targetZoom
        snapBarbarianZoom = false
      end
      poseZoom = barbarianPoseZoom
    end
  elseif activeHero == "KNIGHT" and effectivePose == "combat" then
    local baseScale = heroScale * (opts.cameraScale or 1.0)
    local fitScale = math_min((w * 0.48) / 48.5, (availStageH * 0.48) / 30.0)
    local targetZoom = math_min(1.0, math_max(0.55, fitScale / math_max(0.5, baseScale)))
    if isOverrideDraw then
      poseZoom = targetZoom
    else
      barbarianPoseZoomTarget = targetZoom
      if snapBarbarianZoom then
        barbarianPoseZoom = targetZoom
        snapBarbarianZoom = false
      end
      poseZoom = barbarianPoseZoom
    end
  elseif not isOverrideDraw then
    barbarianPoseZoomTarget = 1.0
    if snapBarbarianZoom then
      barbarianPoseZoom = 1.0
      snapBarbarianZoom = false
    end
    poseZoom = barbarianPoseZoom
  end

  local camScale = (opts.cameraScale or 1.0) * poseZoom
  local camLiftY = opts.cameraLiftY or 0.0
  local wideDais = opts.wideDais == true
  local scaledHero = heroScale * camScale
  local scaledRx = metrics.rx * camScale
  local scaledRy = metrics.ry * camScale
  local dstCY = fgCY + camLiftY
  local dstFootY = dstCY + (fgFootY - fgCY) * camScale
  local dstRosetteY = dstCY - (fgCY - rosetteCY) * camScale
  local bgLiftY = math_max(-12, math_min(12, camLiftY * 0.085))

  local prevSx, prevSy, prevSw, prevSh = love.graphics.getScissor()
  love.graphics.intersectScissor(math_floor(x), math_floor(y), math_ceil(w), math_ceil(h))

  -- 1. Cosmic Backdrop (constellations, gothic arches, basalt pillars)
  local flashA = (not opts.heroKeyOverride) and heroTransition.getAtmosphericFlashAlpha() or 0
  desktopHeroStage.drawDesktopStageBackground(x, y, w, h, colors, atmosphereTime, activeHero, bgOffX, bgOffY + bgLiftY, flashA)

  -- 2. Counter-Rotating 3-Layer Arcane Rosette
  local recoil = (not opts.heroKeyOverride) and heroTransition.getRosetteRecoil() or 0
  desktopHeroStage.drawArcaneRosette(centerX + rosOffX + shakeX, dstRosetteY + rosOffY + shakeY, metrics.rosetteR, colors, atmosphereTime, activeHero, recoil, camScale)

  -- 3. Sculpted 4-Step Stone Dais + Breathing Floor Runes & Ley-Lines
  local surgeProg = (not opts.heroKeyOverride and surgeTimer > 0) and (1 - surgeTimer / MAX_SURGE_TIMER) or 0
  local runeOverload = (not opts.heroKeyOverride) and heroTransition.getRuneOverloadProgress() or 0
  desktopHeroStage.drawDesktopDais(x, y, w, h, fgCX, fgFootY, metrics.rx, metrics.ry, colors, activeHero, camScale, wideDais, dstFootY)
  desktopHeroStage.drawDesktopFloorRunes(fgCX, dstFootY, scaledRx, scaledRy, colors, atmosphereTime, activeHero, surgeProg, runeOverload, w * camScale, (y + h - fgFootY) * camScale, dstFootY, camScale)

  -- 4. Reactive Ground Mist
  local mistDisp = (not opts.heroKeyOverride) and heroTransition.getMistDisplacement() or 0
  desktopHeroStage.drawDesktopGroundMist(x, y, w, h, dstFootY, colors, atmosphereTime, mistDisp)

  -- 5. Surge Shockwaves
  if not opts.heroKeyOverride then
    drawShockwaves(fgCX, dstFootY, colors)
  end

  -- 6. Anatomical 2-Layer Contact Shadow
  local showShadow = (not isTrans) or transPhase == "dissolution" or transPhase == "materialization"
  if showShadow then
    local shAlpha = 1
    if isTrans then
      local ht = heroTransition.getHeroTransform()
      shAlpha = (transPhase == "dissolution") and ht.oldAlpha or ht.newAlpha
    end
    vg.push()
    vg.setIdentity()
    vg.setAlpha(shAlpha)
    drawSimpleHeroShadow(fgCX, dstCY, activeHero, facing, scaledHero, effectivePose, skillAge, t)
    vg.pop()
  end

  -- 7. Transition vs Normal Hero Render (full monochrome pass when locked)
  local function isHeroLocked(hk)
    if opts.isHeroLocked then return opts.isHeroLocked(hk) end
    return opts.locked == true
  end

  if isTrans and not opts.heroKeyOverride then
    local ht = heroTransition.getHeroTransform()
    local oldKey = heroTransition.getOldHeroKey()
    local newKey = heroTransition.getToHeroKey()
    local phaseLocked = ((transPhase == "dissolution" or transPhase == "vacuum") and isHeroLocked(oldKey))
      or ((transPhase ~= "dissolution" and transPhase ~= "vacuum") and isHeroLocked(newKey))

    local function drawTransitionLayers(dx, dy, dFootY, dTopY)
      heroTransition.drawBackLayer(dx, dy, dFootY, scaledHero, w, h, dTopY)
      if ht.showOld then
        populateAndDrawHero(oldKey, dx, dy, facing, scaledHero, "idle", 0, 0, t, ht.oldAlpha, ht.scaleX, ht.scaleY, ht.offsetY)
      end
      if ht.showNew then
        populateAndDrawHero(newKey, dx, dy, facing, scaledHero, "idle", 0, 0, t, ht.newAlpha, ht.scaleX, ht.scaleY, ht.offsetY)
      end
      heroTransition.drawFrontLayer(dx, dy, dFootY, scaledHero, w, h, dTopY)
    end

    if phaseLocked then
      drawInMonochrome(x, y, w, h, function()
        drawTransitionLayers(fgCX - x, dstCY - y, dstFootY - y, 0)
      end)
    else
      drawTransitionLayers(fgCX, dstCY, dstFootY, y)
    end
  else
    -- Combined PODER (Skill) back-layer, Hero model & front-layer weapons so monochrome covers 100% of hero/ult colors
    local function drawHeroStageLayers(drawX, drawY)
      -- PODER (Skill) back-layer previews
      if effectivePose == "skill" then
        if activeHero == "BARBARIAN" then
          local roarR = math_min(kragdorUlt.CFG.radius * scaledHero, w * 0.46, h * 0.40)
          vg.push()
          vg.setIdentity()
          kragdorUlt.drawRoar(drawX, drawY, skillAge, roarR)
          vg.pop()
        elseif activeHero == "MAGE" then
          local age = skillAge
          vg.push()
          vg.setIdentity()
          vg.translate(drawX, drawY)
          vg.scale(scaledHero, scaledHero)
          vg.push(); vg.translate(0, 13); vg.scale(0.62, 0.62); ignisUlt.drawIgnisHeatRing(0, 0, age, true); vg.pop()
          if age < 54 then
            vg.mulAlpha(math_min(1, (54 - age) / 18) * 0.65)
            vg.setStrokeColor("#ff9d4d")
            vg.setLineWidth(1.0)
            vg.strokeEllipse(0, 13, 18 + age * 0.35, 6.2 + age * 0.12, 0, 26)
          end
          vg.pop()
        elseif activeHero == "ROGUE" then
          vg.push()
          vg.setIdentity()
          kaelUlt.drawKaelPreviewStage(drawX, drawY, scaledHero, skillAge, facing)
          vg.pop()
        elseif activeHero == "KNIGHT" or (not opts.heroKeyOverride and surgeTimer > 0) then
          local pulseR = math_floor(scaledHero * 11.5 + 0.5) + math_sin(t * 0.2) * 8
          vg.push()
          vg.setIdentity()
          vg.setFillColor(colors.glow)
          vg.fillCircle(drawX, drawY - 4 + math_sin(t * 0.06) * 2.8, pulseR, 36)
          vg.setStrokeColor(colors.primary)
          vg.setLineWidth(3.2)
          vg.strokeCircle(drawX, drawY - 4 + math_sin(t * 0.06) * 2.8, pulseR, 36)
          vg.pop()
        end
      elseif not opts.heroKeyOverride and surgeTimer > 0 then
        local pulseR = math_floor(scaledHero * 11.5 + 0.5) + math_sin(t * 0.2) * 8
        vg.push()
        vg.setIdentity()
        vg.setFillColor(colors.glow)
        vg.fillCircle(drawX, drawY - 4 + math_sin(t * 0.06) * 2.8, pulseR, 36)
        vg.setStrokeColor(colors.primary)
        vg.setLineWidth(3.2)
        vg.strokeCircle(drawX, drawY - 4 + math_sin(t * 0.06) * 2.8, pulseR, 36)
        vg.pop()
      end

      local barbThrowP = activeThrowP
      local barbAxeAngle = (opts.axeAngleOverride ~= nil) and opts.axeAngleOverride or previewAxeAngle

      populateAndDrawHero(activeHero, drawX, drawY, facing, scaledHero, effectivePose, atkT, skillAge, t, 1.0, 1, 1, 0, barbThrowP, barbAxeAngle)

      -- Weapon / Orbital Axe front-layer previews
      if activeHero == "MAGE" and effectivePose == "skill" and skillAge >= ignisUlt.CFG.ignitionFrames and skillAge < ignisUlt.CFG.totalDuration then
        local fireAge = skillAge - ignisUlt.CFG.ignitionFrames
        local openScale = (fireAge < 5) and (0.2 + (fireAge / 5) * 0.95)
          or ((skillAge > ignisUlt.CFG.totalDuration - ignisUlt.CFG.fadeFrames) and math_max(0, (ignisUlt.CFG.totalDuration - skillAge) / ignisUlt.CFG.fadeFrames) or 1.0)
        local breathBob = math_sin(t * 0.06) * 2.8
        local bx = drawX + facing * 17.2 * scaledHero
        local by = drawY + breathBob - 18.8 * scaledHero
        local beamLen = math_max(w * 0.60, 48 * scaledHero)
        local beamHW = math_max(10, 6.2 * scaledHero)
        vg.push()
        vg.setIdentity()
        ignisUlt.drawSolarBeam(bx, by, (facing >= 0) and 0 or math_pi, beamLen, beamHW, openScale, t, false)
        vg.pop()
      elseif activeHero == "BARBARIAN" and effectivePose ~= "idle" and not (barbThrowP ~= nil and barbThrowP < BARBARIAN_RELEASE_P) then
        -- 1:1 gameplay-proportioned Skeggöx in crisp direct-vector mode (spirals smoothly from hand on release!)
        local bobFactor = (effectivePose == "combat") and 1.2 or 1.0
        local breathBob = math_sin(t * 0.06) * 2.8 * bobFactor
        local orbitCY = drawY + breathBob - math_floor(2 * scaledHero + 0.5)
        local berserk = (effectivePose == "skill") and math_max(1, kragdorUlt.CFG.duration - skillAge) or 0
        local charDef = heroIndex.getCharacter("BARBARIAN")
        local axeScl = scaledHero * 0.92
        local fullOrbitR = math_min(w * 0.48 - axeScl * 13.5, math_max(28, scaledHero * 38.5))
        local orbitR = fullOrbitR
        if barbThrowP ~= nil and barbThrowP >= BARBARIAN_RELEASE_P and barbThrowP < 0.86 then
          local spU = (barbThrowP - BARBARIAN_RELEASE_P) / (0.86 - BARBARIAN_RELEASE_P)
          local spE = 1 - (1 - spU) ^ 3
          local handR = math_min(fullOrbitR, scaledHero * 26.5)
          orbitR = handR + (fullOrbitR - handR) * spE
        end
        vg.push()
        vg.setIdentity()
        kragdorAxes.draw({
          x = drawX,
          y = orbitCY,
          axeCount = 1,
          axeRadius = orbitR,
          axeScale = axeScl,
          axeAngle = barbAxeAngle,
          berserkTimer = berserk,
          directVector = true,
          tFrame = t
        }, charDef and charDef.color or nil)
        vg.pop()
      elseif effectivePose == "combat" then
        local crackCache = nil
        if activeHero == "KNIGHT" and atkT >= 25 then
          if not isOverrideDraw then
            if not knightCrackData or math_abs(knightCrackScale - scaledHero) > 0.25 then
              knightCrackData = groundCracks.generateGroundCracks(0.15, 36 * scaledHero, 2, false)
              knightCrackScale = scaledHero
            end
            crackCache = knightCrackData
          end
        elseif activeHero == "KNIGHT" and not isOverrideDraw then
          knightCrackData = nil
          knightCrackScale = 0
        end
        drawHeroWeaponAttack(drawX, drawY, activeHero, facing, scaledHero, atkT, crackCache)
      end
    end

    if isHeroLocked(activeHero) then
      drawInMonochrome(x, y, w, h, function()
        drawHeroStageLayers(fgCX - x, dstCY - y)
      end)
    else
      drawHeroStageLayers(fgCX, dstCY)
    end
  end

  -- 8. Shaped Elemental Atmospheric Particles
  drawAtmosphericParticles(fgCX, dstCY + math_floor(10 * scaledHero + 0.5), activeHero, colors, metrics.desktop and 10 or 16, t)

  if prevSx then
    love.graphics.setScissor(prevSx, prevSy, prevSw, prevSh)
  else
    love.graphics.setScissor()
  end
end

-- Exposes isolated weapon/skill preview helpers for Q2/Q3 QA sheets
M.drawHeroWeaponAttack = drawHeroWeaponAttack
M.drawSimpleHeroShadow = drawSimpleHeroShadow
M.drawSpiritDagger = drawSpiritDagger
M.drawStormStaff = drawStormStaff
M.drawCausticPotionFlask = drawCausticPotionFlask
M.populateAndDrawHero = populateAndDrawHero

return M
