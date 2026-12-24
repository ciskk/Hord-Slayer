-- 3-Phase Dramatic Player Death Choreography (1:1 parity with src/render/deathAnimation.js)
-- Phase 1 (0..52f): COLLAPSE - 2.38x smoothstep camera zoom (80f) & pan, letterbox, ^1.85 fall, impact at t>=44, weapon drop
-- Phase 2 (52..135f): EVAPORATE - Spectral crimson evaporation particles & dark haze, horde fadeout (0..115f)
-- Phase 3 (135..165f): TRANSITION - Soul Nova dual shockwaves (8->160, 4->110), 28 nova sparks, 4-stop radial flash -> Game Over

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")

local M = {
  HERO_SOUL_PALETTES = {
    KNIGHT = { primary = "#e74c3c", secondary = "#ff4757", core = "#ff7675" },
    BARBARIAN = { primary = "#c0392b", secondary = "#ff4757", core = "#ff7675" },
    MAGE = { primary = "#e74c3c", secondary = "#ff5252", core = "#ff7979" },
    ALCHEMIST = { primary = "#d63031", secondary = "#ff4757", core = "#ff7675" },
    ROGUE = { primary = "#e74c3c", secondary = "#ff3838", core = "#ff7675" },
  }
}

local max = math.max
local min = math.min
local floor = math.floor
local cos = math.cos
local sin = math.sin
local random = math.random
local PI = math.pi
local TAU = PI * 2

-- Pre-compiled radial gradients (zero allocation during draw)
local SPOTLIGHT_STOPS = vg.compileStops({
  { 0.0,  "rgba(4, 2, 6, 0)" },
  { 0.45, "rgba(8, 3, 10, 0.55)" },
  { 1.0,  "rgba(2, 1, 4, 1.0)" },
})

local NOVA_FLASH_STOPS = vg.compileStops({
  { 0.0,  "rgba(255, 235, 235, 0.95)" },
  { 0.35, "rgba(231, 76, 60, 0.75)" },
  { 0.75, "rgba(18, 4, 8, 0.85)" },
  { 1.0,  "rgba(5, 1, 3, 0.95)" },
})

local function smoothstep(x)
  local p = min(1, max(0, x))
  return p * p * (3 - 2 * p)
end

local function ensureSeq(world)
  if not world then return nil end
  if not world.deathSeq then
    world.deathSeq = {
      active = false,
      phase = "NONE",
      timer = 0,
      duration = 165,
      startZoom = 1.25,
      targetZoom = 1.25 * 2.38,
      fallProgress = 0,
      evaporateProgress = 0,
      mobFadeAlpha = 1.0,
      projectileFadeAlpha = 1.0,
      isBossBattle = false,
      transitionFlash = 0,
      particles = {},
      shockwaves = {},
      droppedWeapon = nil,
      hasTriggeredImpact = false,
      hasTriggeredNova = false,
      heroKey = "KNIGHT",
      palette = M.HERO_SOUL_PALETTES.KNIGHT,
      onComplete = nil,
    }
  end
  return world.deathSeq
end

function M.isActive(world)
  return world ~= nil and world.deathSeq ~= nil and world.deathSeq.active == true
end

function M.reset(world, cam)
  if world and world.deathSeq then
    local seq = world.deathSeq
    seq.active = false
    seq.phase = "NONE"
    seq.timer = 0
    seq.fallProgress = 0
    seq.evaporateProgress = 0
    seq.mobFadeAlpha = 1.0
    seq.projectileFadeAlpha = 1.0
    seq.isBossBattle = false
    seq.transitionFlash = 0
    seq.particles = {}
    seq.shockwaves = {}
    seq.droppedWeapon = nil
    seq.hasTriggeredImpact = false
    seq.hasTriggeredNova = false
    seq.onComplete = nil
  end
  if cam then
    cam.cinematic.isCinematic = false
    cam.cinematic.letterboxProgress = 0
    cam.resetZoom()
  end
end

function M.getMobFadeAlpha(world)
  if not world then return 1.0 end
  local seq = world.deathSeq
  local isBossBattle = (seq and seq.isBossBattle) or (world.bossMode == true)
  if seq and seq.active then
    if isBossBattle then return 1.0 end
    return (seq.mobFadeAlpha ~= nil) and seq.mobFadeAlpha or 1.0
  end
  if world.isGameOver and not isBossBattle then
    return 0.0
  end
  return 1.0
end

function M.getProjectileFadeAlpha(world)
  if not world then return 1.0 end
  local seq = world.deathSeq
  if seq and seq.active then
    return (seq.projectileFadeAlpha ~= nil) and seq.projectileFadeAlpha or 1.0
  end
  if world.isGameOver then
    return 0.0
  end
  return 1.0
end

local function clearCombatProjectiles(world)
  if not world then return end
  if world.bullets and #world.bullets > 0 then world.bullets = {} end
  if world.enemyBullets and #world.enemyBullets > 0 then world.enemyBullets = {} end
  if world.bossProjectiles and #world.bossProjectiles > 0 then world.bossProjectiles = {} end
  if world.bossTelegraphs and #world.bossTelegraphs > 0 then world.bossTelegraphs = {} end
  if world.bossShockwaves and #world.bossShockwaves > 0 then world.bossShockwaves = {} end
end

local function finishDeathSequence(world)
  local seq = world and world.deathSeq
  if not seq then return end
  seq.active = false
  seq.phase = "DONE"
  world.isGameOver = true
  -- Deliberately preserve zoomed camera, letterbox, fallen weapon, spotlight & particles behind Game Over modal.
  if seq.onComplete then seq.onComplete() end
end

function M.start(world, player, cam, audioMod, onComplete)
  if not world or not player then return end
  local seq = ensureSeq(world)
  if seq.active then return end

  local baseZoom = (cam and (cam.baseZoom or cam.zoom)) or 1.25
  local heroKey = player.characterKey or "KNIGHT"
  local facing = player.facing or 1

  seq.active = true
  seq.phase = "COLLAPSE"
  seq.timer = 0
  seq.duration = 165
  seq.startZoom = baseZoom
  seq.targetZoom = baseZoom * 2.38
  seq.fallProgress = 0
  seq.evaporateProgress = 0
  seq.mobFadeAlpha = 1.0
  seq.projectileFadeAlpha = 1.0
  seq.isBossBattle = (world.bossMode == true) or (world.currentBoss ~= nil)
  seq.transitionFlash = 0
  seq.particles = {}
  seq.shockwaves = {}
  seq.hasTriggeredImpact = false
  seq.hasTriggeredNova = false
  seq.heroKey = heroKey
  seq.palette = M.HERO_SOUL_PALETTES[heroKey] or M.HERO_SOUL_PALETTES.KNIGHT
  seq.onComplete = onComplete

  -- Clear player active combat velocities cleanly
  player.vx, player.vy = 0, 0
  player.pushVx, player.pushVy = 0, 0
  player.isMoving = false
  player.iFrames = 0
  player.dashDuration = 0
  player.ignisDashDuration = 0
  player.ignisBeamTimer = 0
  player.isPhasing = false
  player.invisTimer = 0
  player.berserkTimer = 0
  player.staffCastTimer = 0
  player.potionThrowTimer = 0
  player.alchemistSkillTimer = 0
  player.alchemistSkillDisoriented = false

  local isEvolved = (heroKey == "KNIGHT" and not not player.evolvedHammer)
    or (heroKey == "BARBARIAN" and not not player.evolvedAxe)
    or (heroKey == "MAGE" and not not player.evolvedStaff)
    or (heroKey == "ALCHEMIST" and not not player.evolvedPotion)
    or (heroKey == "ROGUE" and not not player.evolvedSword)
  seq.droppedWeapon = {
    heroKey = heroKey,
    x = player.x + facing * 8,
    y = player.y + 6,
    angle = facing * 0.72,
    alpha = 1.0,
    evolved = isEvolved,
  }

  if cam then
    cam.cinematic.isCinematic = true
    cam.setZoom(seq.startZoom)
  end

  if audioMod then
    if audioMod.setFilterMode then audioMod.setFilterMode("death") end
    if audioMod.play then audioMod.play("death_heartbeat", 0.95, { noJitter = true }) end
  end
end

function M.skip(world, cam)
  local seq = world and world.deathSeq
  if not seq or not seq.active or (seq.timer or 0) <= 15 then return false end

  seq.mobFadeAlpha = 0
  seq.projectileFadeAlpha = 0
  seq.fallProgress = 1.0
  seq.evaporateProgress = 1.0
  if seq.droppedWeapon then
    seq.droppedWeapon.alpha = 1.0
  end

  clearCombatProjectiles(world)
  if not seq.isBossBattle and world.enemies then
    world.enemies = {}
    world.dyingEnemies = {}
    if world.grid then world.grid:rebuild(world.enemies) end
  end

  finishDeathSequence(world)
  return true
end

function M.update(world, player, cam, dt60, audioMod)
  local seq = world and world.deathSeq
  if not seq or not seq.active then return false end

  dt60 = dt60 or 1.0
  seq.timer = seq.timer + dt60
  local t = seq.timer

  -- Camera zoom + smooth exponential pan toward fallen hero + exponential letterbox
  if cam then
    local zoomP = smoothstep(t / 80)
    local curZoom = seq.startZoom + (seq.targetZoom - seq.startZoom) * zoomP
    cam.setZoom(curZoom)

    local curViewW = cam.viewW / cam.zoom
    local curViewH = cam.viewH / cam.zoom
    local targetCamX = player.x - curViewW * 0.5
    local targetCamY = player.y - curViewH * 0.5
    local camPanSpeed = 1 - (1 - 0.14) ^ dt60
    cam.x = cam.x + (targetCamX - cam.x) * camPanSpeed
    cam.y = cam.y + (targetCamY - cam.y) * camPanSpeed

    local lbSpeed = 1 - (1 - 0.10) ^ dt60
    local lb = cam.cinematic.letterboxProgress or 0
    cam.cinematic.letterboxProgress = lb + (1.0 - lb) * lbSpeed
    cam.decayShake(dt60)
  end

  -- Projectiles & FX smoothstep fade out over 45 frames
  local projFade = smoothstep(t / 45)
  seq.projectileFadeAlpha = max(0, 1.0 - projFade)
  if t >= 45 then
    clearCombatProjectiles(world)
  end

  -- Non-boss mobs smoothstep fade out over 0..115 frames
  if not seq.isBossBattle then
    local mobFade = smoothstep(t / 115)
    seq.mobFadeAlpha = max(0, 1.0 - mobFade)
    if t >= 115 and world.enemies and #world.enemies > 0 then
      world.enemies = {}
      world.dyingEnemies = {}
      if world.grid then world.grid:rebuild(world.enemies) end
    end
  else
    seq.mobFadeAlpha = 1.0
  end

  local isPerf = graphicsQuality.isPerformance()

  if t < 52 then
    -- Phase 1: COLLAPSE (0..52f)
    seq.phase = "COLLAPSE"
    local fallRatio = min(1.0, t / 46)
    seq.fallProgress = fallRatio ^ 1.85
    if seq.droppedWeapon then
      seq.droppedWeapon.alpha = 1.0
    end
    if t >= 44 and not seq.hasTriggeredImpact then
      seq.hasTriggeredImpact = true
      if audioMod and audioMod.play then audioMod.play("death_collapse", 0.95, { noJitter = true }) end
      if cam and cam.triggerShake then cam.triggerShake(6) end
      seq.shockwaves[#seq.shockwaves + 1] = {
        x = player.x, y = player.y + 14,
        startRadius = 8, radius = 8, maxRadius = 42,
        color = "rgba(255, 255, 255, 0.65)",
        lineWidth = 2.0,
        life = 24, maxLife = 24,
      }
      local dustCount = isPerf and 8 or 14
      for i = 0, dustCount - 1 do
        local ang = (i / dustCount) * TAU + (random() - 0.5) * 0.4
        local spd = 1.2 + random() * 2.2
        seq.particles[#seq.particles + 1] = {
          kind = "dust",
          x = player.x + cos(ang) * 4,
          y = player.y + 14 + sin(ang) * 2,
          vx = cos(ang) * spd,
          vy = sin(ang) * spd * 0.5,
          drag = 0.92,
          color = "rgba(180, 160, 140, 0.65)",
          size = 2.2 + random() * 2.5,
          life = 25 + random() * 15,
          maxLife = 40,
        }
      end
    end
  elseif t < 135 then
    -- Phase 2: EVAPORATE (52..135f)
    seq.phase = "EVAPORATE"
    seq.fallProgress = 1.0
    if seq.droppedWeapon then seq.droppedWeapon.alpha = 1.0 end
    seq.evaporateProgress = min(1.0, (t - 50) / 80)

    if t >= 56 and t < 58 and audioMod and audioMod.play then
      audioMod.play("death_evaporate", 0.9, { noJitter = true })
    end

    local spawnCount = floor((isPerf and 1.0 or 2.0) * dt60) + ((random() < 0.4) and 1 or 0)
    for _ = 1, spawnCount do
      local isCoreSpark = random() < 0.3
      seq.particles[#seq.particles + 1] = {
        kind = "soul",
        x = player.x + (random() - 0.5) * 22,
        y = player.y + 6 + (random() - 0.5) * 12,
        vx = (random() - 0.5) * 0.5,
        vy = -(0.9 + random() * 1.8),
        swayPhase = random() * TAU,
        swaySpeed = 0.07 + random() * 0.05,
        swayAmp = 0.4 + random() * 0.6,
        size = isCoreSpark and (1.2 + random() * 0.6) or (0.7 + random() * 0.6),
        color = isCoreSpark and "#ff4757" or "#c0392b",
        coreColor = "#ff6b81",
        life = 40 + random() * 30,
        maxLife = 70,
      }
    end

    if random() < (isPerf and 0.12 or 0.25) * dt60 then
      seq.particles[#seq.particles + 1] = {
        kind = "smoke",
        x = player.x + (random() - 0.5) * 16,
        y = player.y + 6,
        vx = (random() - 0.5) * 0.3,
        vy = -(0.6 + random() * 0.8),
        growRate = 0.2,
        color = "rgba(150, 20, 25, 0.16)",
        size = 5 + random() * 6,
        life = 45,
        maxLife = 45,
      }
    end
  else
    -- Phase 3: TRANSITION (Soul Nova, t >= 135)
    seq.phase = "TRANSITION"
    seq.fallProgress = 1.0
    seq.evaporateProgress = 1.0
    if seq.droppedWeapon then seq.droppedWeapon.alpha = 1.0 end

    if not seq.hasTriggeredNova then
      seq.hasTriggeredNova = true
      if audioMod and audioMod.play then
        audioMod.play("death_nova", 0.95, { noJitter = true })
        audioMod.play("tombstone_slam", 0.8, { noJitter = true })
        audioMod.play("bell_toll", 0.85, { noJitter = true })
      end
      if cam and cam.triggerShake then cam.triggerShake(11) end
      seq.transitionFlash = 1.0

      seq.shockwaves[#seq.shockwaves + 1] = {
        x = player.x, y = player.y + 4,
        startRadius = 8, radius = 8, maxRadius = 160,
        color = "#e74c3c",
        lineWidth = 2.5,
        life = 28, maxLife = 28,
      }
      seq.shockwaves[#seq.shockwaves + 1] = {
        x = player.x, y = player.y + 4,
        startRadius = 4, radius = 4, maxRadius = 110,
        color = "#ff4757",
        lineWidth = 1.6,
        life = 22, maxLife = 22,
      }

      for i = 0, 27 do
        local ang = (i / 28) * TAU + (random() - 0.5) * 0.2
        local spd = 2.4 + random() * 3.6
        seq.particles[#seq.particles + 1] = {
          kind = "nova_spark",
          x = player.x, y = player.y + 4,
          vx = cos(ang) * spd,
          vy = sin(ang) * spd,
          drag = 0.93,
          size = 0.9 + random() * 0.9,
          color = (i % 2 == 0) and "#ff3838" or "#c0392b",
          coreColor = "#ff6b81",
          life = 28 + random() * 16,
          maxLife = 44,
        }
      end
    end

    seq.transitionFlash = max(0, (seq.transitionFlash or 0) - 0.032 * dt60)
  end

  -- Tick sequence particles
  for i = #seq.particles, 1, -1 do
    local p = seq.particles[i]
    p.life = p.life - dt60
    if p.kind == "soul" then
      p.swayPhase = (p.swayPhase or 0) + (p.swaySpeed or 0) * dt60
      p.x = p.x + sin(p.swayPhase) * (p.swayAmp or 0) * dt60
      p.y = p.y + p.vy * dt60
      p.vy = p.vy - 0.02 * dt60
    elseif p.kind == "smoke" then
      p.x = p.x + p.vx * dt60
      p.y = p.y + p.vy * dt60
      p.size = p.size + (p.growRate or 0.2) * dt60
    else
      local dFactor = (p.drag or 0.93) ^ dt60
      p.vx = p.vx * dFactor
      p.vy = p.vy * dFactor
      p.x = p.x + p.vx * dt60
      p.y = p.y + p.vy * dt60
    end
    if p.life <= 0 then
      table.remove(seq.particles, i)
    end
  end

  -- Tick sequence shockwaves
  for i = #seq.shockwaves, 1, -1 do
    local sw = seq.shockwaves[i]
    sw.life = sw.life - dt60
    local p = 1 - max(0, sw.life / max(1, sw.maxLife))
    local startR = sw.startRadius or 10
    sw.radius = startR + (sw.maxRadius - startR) * p
    if sw.life <= 0 then
      table.remove(seq.shockwaves, i)
    end
  end

  if t >= (seq.duration or 165) then
    finishDeathSequence(world)
    return false
  end

  return true
end

local function renderFallenWeapon(w)
  if not w or (w.alpha or 0) <= 0.01 then return end
  vg.push()
  vg.translate(w.x, w.y)
  vg.rotate(w.angle or 0)
  vg.mulAlpha(w.alpha or 1.0)

  local hk = w.heroKey
  local evolved = not not w.evolved
  if hk == "KNIGHT" then
    vg.setFillColor("#3d271d")
    vg.fillRect(-2, -10, 4, 22)
    vg.setFillColor(evolved and "#7f1d1d" or "#475569")
    vg.fillRect(-7, -18, 14, 9)
    vg.setFillColor(evolved and "#ff4757" or "#c0392b")
    vg.fillRect(-2, -16, 4, 5)
  elseif hk == "BARBARIAN" then
    vg.setFillColor("#3d271d")
    vg.fillRect(-2, -12, 4, 24)
    vg.setFillColor(evolved and "#d35400" or "#7f8c8d")
    vg.beginPath()
    vg.arc(6, -8, 10, -PI * 0.4, PI * 0.4, false, 14)
    vg.lineTo(0, -8)
    vg.closePath()
    vg.fill()
  elseif hk == "MAGE" then
    vg.setFillColor("#2c1e14")
    vg.fillRect(-1.5, -14, 3, 28)
    vg.setFillColor(evolved and "#e74c3c" or "#e67e22")
    vg.beginPath()
    vg.arc(0, -16, 4.5, 0, TAU, false, 16)
    vg.closePath()
    vg.fill()
  elseif hk == "ALCHEMIST" then
    vg.setFillColor("rgba(235, 255, 248, 0.7)")
    vg.beginPath()
    vg.arc(0, 0, 5, 0, TAU, false, 16)
    vg.closePath()
    vg.fill()
    vg.setFillColor("#d4a373")
    vg.fillRect(-1.5, -7, 3, 3)
  else -- ROGUE
    vg.setFillColor("#2c3e50")
    vg.fillRect(-1.5, 2, 3, 8)
    vg.setFillColor(evolved and "#f1c40f" or "#bdc3c7")
    vg.beginPath()
    vg.moveTo(-3, 2)
    vg.lineTo(3, 2)
    vg.lineTo(0, -12)
    vg.closePath()
    vg.fill()
  end

  vg.pop()
end

function M.drawFallenWeaponPreview(heroKey, x, y, angle, alpha, scale)
  vg.reset()
  vg.push()
  vg.translate(x or 0, y or 0)
  if scale and scale ~= 1 then
    vg.scale(scale, scale)
  end
  renderFallenWeapon({
    heroKey = heroKey or "KNIGHT",
    x = 0,
    y = 0,
    angle = angle or 0.72,
    alpha = alpha or 1.0,
  })
  vg.pop()
  vg.reset()
end

function M.drawWorld(world)
  local seq = world and world.deathSeq
  if not seq then return end
  if not seq.active and not world.isGameOver then return end

  vg.reset()

  -- 1. Shockwaves (2.5D ellipse aspect 0.65)
  local shockwaves = seq.shockwaves or {}
  for i = 1, #shockwaves do
    local sw = shockwaves[i]
    local frac = max(0, sw.life / max(1, sw.maxLife))
    if frac > 0.005 then
      vg.push()
      vg.setAlpha(frac)
      vg.setStrokeColor(sw.color or "#e74c3c")
      vg.setLineWidth((sw.lineWidth or 2.0) * frac)
      vg.strokeEllipse(sw.x, sw.y, sw.radius, sw.radius * 0.65, 0, 32)
      vg.pop()
    end
  end

  -- 2. Fallen hero weapon
  if seq.droppedWeapon then
    renderFallenWeapon(seq.droppedWeapon)
  end

  -- 3. Particles: Dust & Smoke lower layer, then Soul & Nova Sparks (matching deathAnimation.js)
  local particles = seq.particles or {}
  for i = 1, #particles do
    local p = particles[i]
    if p.kind == "dust" or p.kind == "smoke" then
      local frac = max(0, min(1, p.life / max(1, p.maxLife)))
      if frac > 0.005 then
        vg.push()
        vg.setAlpha(frac)
        vg.setFillColor(p.color or "rgba(150, 20, 25, 0.16)")
        vg.fillCircle(p.x, p.y, p.size, p.kind == "smoke" and 14 or 10)
        vg.pop()
      end
    end
  end
  for i = 1, #particles do
    local p = particles[i]
    if p.kind == "soul" or p.kind == "nova_spark" then
      local frac = max(0, min(1, p.life / max(1, p.maxLife)))
      if frac > 0.005 then
        vg.push()
        vg.setAlpha(frac)
        vg.setFillColor(p.color or "#ff4757")
        vg.fillCircle(p.x, p.y, p.size, 10)
        if p.size > 1.3 then
          vg.setFillColor(p.coreColor or "#ff7675")
          vg.fillCircle(p.x, p.y, p.size * 0.45, 8)
        end
        vg.pop()
      end
    end
  end

  vg.reset()
end

function M.drawScreenOverlay(world, viewW, viewH)
  local seq = world and world.deathSeq
  if not world then return end
  if not (seq and seq.active) and not world.isGameOver then return end

  local cx = viewW * 0.5
  local cy = viewH * 0.5
  local maxDim = max(viewW, viewH)

  vg.reset()

  -- 1. Radial spotlight vignette centered on hero
  local spotAlpha = world.isGameOver and 0.85 or min(0.85, ((seq and seq.timer or 0) / 30) * 0.85)
  if spotAlpha > 0.005 then
    local innerR = max(45, maxDim * 0.08)
    local outerR = maxDim * 0.62
    vg.push()
    vg.setAlpha(spotAlpha)
    vg.setFillGradient(vg.radialGradientCompiled(cx, cy, innerR, cx, cy, outerR, SPOTLIGHT_STOPS))
    vg.fillRect(0, 0, viewW, viewH)
    vg.pop()
  end

  -- 2. 4-stop radial Necrotic Nova Flash
  local flashAlpha = (seq and seq.transitionFlash) or 0
  if flashAlpha > 0.005 then
    vg.push()
    vg.setAlpha(flashAlpha)
    vg.setFillGradient(vg.radialGradientCompiled(cx, cy, 30, cx, cy, maxDim * 0.7, NOVA_FLASH_STOPS))
    vg.fillRect(0, 0, viewW, viewH)
    vg.pop()
  end

  vg.reset()
  love.graphics.setShader()
  love.graphics.setColor(1, 1, 1, 1)
end

M.drawScreenFlash = M.drawScreenOverlay

return M
