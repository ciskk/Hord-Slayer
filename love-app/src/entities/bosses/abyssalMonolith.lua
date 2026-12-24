-- Boss 2: Ignis Lithos, o Monólito Abissal (src/entities/bosses/abyssalMonolith/*)
-- 3 Phases (100% -> <60% -> <25%), Litocisto Orbitals + Thermal Vents + 150f Seismic Collapse, 9 Skills.

local bossPhaseCinematic = require("src.systems.bossPhaseCinematic")
local abyssalMonolithRenderer = require("src.render.bosses.abyssalMonolithRenderer")
local groundCracks = require("src.render.groundCracks")

local M = {}

local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor
local random = math.random
local PI = math.pi
local TAU = PI * 2

M.CONFIG = {
  bossId = 2,
  name = "Monólito Abissal",
  title = "MONÓLITO ABISSAL",
  subtitle = "IGNIS LITHOS, O TITÃ DE BASALTO",
  hp = 98000,
  radius = 48,
  speed = 1.35,
  damage = 135,
  xp = 1200,
  color = "#c0392b",
  introDuration = 300,
}

local ORBITAL_DIST = 114

local function spawnOrbitals(e, world, count, hp)
  e.orbitals = {}
  local isIntro = (e.actionState == "SPAWN_INTRO")
  for i = 1, count do
    local ang = ((i - 1) / count) * TAU
    local o = {
      id = (e.id or 2000) * 100 + i,
      baseType = "LITOCISTO",
      type = "LITOCISTO",
      isBossSubTarget = true,
      parentBoss = e,
      active = true,
      isTargetable = not isIntro,
      angle = ang,
      orbitAngle = ang,
      dist = ORBITAL_DIST,
      pulseOffset = (i - 1) * 1.5,
      x = (e.x or 0) + cos(ang) * ORBITAL_DIST,
      y = (e.y or 0) + sin(ang) * ORBITAL_DIST,
      vx = 0, vy = 0,
      radius = 17,
      hp = hp,
      maxHp = hp,
      color = "#e67e22",
      facing = 1,
      hitFlash = 0,
      knockbackMult = 0,
      dead = false,
      xp = 0,
    }
    e.orbitals[i] = o
    if world and world.enemies then
      world.enemies[#world.enemies + 1] = o
    end
  end
  if world and world.grid and world.grid.rebuild then
    world.grid:rebuild(world.enemies)
  end
end

local function cleanupOrbitals(e, world)
  if not e.orbitals then return end
  for i = 1, #e.orbitals do
    local o = e.orbitals[i]
    if o then
      o.active = false
      o.hp = 0
      o.dead = true
    end
  end
  e.orbitals = {}
end

local function selectNextSkill(e, dist, player)
  if e.comboNext == "TECTONIC_SLAM" and dist <= 220 then
    e.comboNext = nil
    return "TECTONIC_SLAM"
  end
  if (e.meleeContactTimer or 0) >= 60 and (e.repulsionCooldown or 0) <= 0 and dist < 140 then
    e.meleeContactTimer = 0
    e.repulsionCooldown = 120
    return "PLATE_WHIRL"
  end

  local w = {}
  if dist < 125 then
    w.PLATE_WHIRL = 50; w.TECTONIC_SLAM = 35; w.EPICENTER_SURGE = 25
  elseif dist <= 220 then
    w.TECTONIC_SLAM = 50; w.EPICENTER_SURGE = 28; w.VOLCANIC_FISSURE = 14
    w.MOLTEN_SALVO = 12; w.TECTONIC_CROSS_SURGE = 10; w.BASALT_BARRAGE = 8
  elseif dist <= 420 then
    w.MOLTEN_SALVO = 42; w.TECTONIC_CROSS_SURGE = 38; w.VOLCANIC_FISSURE = 34
    w.BASALT_BARRAGE = 30
    if dist >= 280 then w.MAGMA_SIPHON = 28 end
  else
    w.MOLTEN_SALVO = 48; w.MAGMA_SIPHON = 42; w.TECTONIC_CROSS_SURGE = 38
    w.BASALT_BARRAGE = 32; w.VOLCANIC_FISSURE = 26
  end

  if player and player.isMoving then
    local pSpd = sqrt((player.vx or 0)^2 + (player.vy or 0)^2)
    local nx, ny = (player.x - e.x) / max(1, dist), (player.y - e.y) / max(1, dist)
    local radVel = (player.vx or 0) * nx + (player.vy or 0) * ny
    local tanVel = abs(-(player.vx or 0) * ny + (player.vy or 0) * nx)
    if pSpd > 0.3 and tanVel > abs(radVel) * 0.75 and w.TECTONIC_CROSS_SURGE then
      w.TECTONIC_CROSS_SURGE = w.TECTONIC_CROSS_SURGE * 1.5
    end
    if radVel > 0 and dist > 260 then
      if w.MAGMA_SIPHON then w.MAGMA_SIPHON = w.MAGMA_SIPHON * 1.4 end
      if w.MOLTEN_SALVO then w.MOLTEN_SALVO = w.MOLTEN_SALVO * 1.35 end
      if w.VOLCANIC_FISSURE then w.VOLCANIC_FISSURE = w.VOLCANIC_FISSURE * 1.15 end
    end
  end

  if e.lastUsedSkill and w[e.lastUsedSkill] then
    w[e.lastUsedSkill] = w[e.lastUsedSkill] * 0.18
  end
  if e.lastUsedSkill == "TECTONIC_SLAM" then
    w.VOLCANIC_FISSURE = nil
  end

  local total = 0
  for _, v in pairs(w) do total = total + v end
  if total <= 0 then return "TECTONIC_SLAM" end
  local roll, acc = random() * total, 0
  for k, v in pairs(w) do
    acc = acc + v
    if roll <= acc then return k end
  end
  return "TECTONIC_SLAM"
end

function M.init(e, world)
  e.bossId = 2
  e.name = M.CONFIG.name
  e.bannerTitle = M.CONFIG.title
  e.bannerSubtitle = M.CONFIG.subtitle
  e.speed = M.CONFIG.speed
  e.actionState = "SPAWN_INTRO"
  e.introDuration = M.CONFIG.introDuration
  e.introTimer = M.CONFIG.introDuration
  e.isTargetable = false
  e.isVulnerable = false
  e.isEnraged = false
  e.hasTransitionedP2 = false
  e.isPhase3 = false
  e.phase = 1
  e.cinematicCompletedPhase = 1
  e.transformationProgress = 0
  e.orbitalAngularVelocity = 0.026
  e.chargeCooldown = 120
  e.skillCooldown = 25
  e.repulsionCooldown = 0
  e.meleeContactTimer = 0
  e.titleTimer = 0
  e.titleMaxTimer = 180
  e.hasTriggeredTitle = false
  e.hasStartedIntro = false
  e.hasEmergedSfx = false
  e.hasRoared = false
  e.thermalVents = {}
  e.delayedActions = {}
  e.knockbackMult = 0.10
  e.floatBob = 0
  e.magmaPulse = 0
  e.heatIntensity = 0.3
  e.aimAngle = 0
  e.aimLocked = false
  e.slamArc = PI * 0.31
  e.slamRadius = 185
  e.maxActionTimer = 0
  e.pullTimer = 0
  e.pullMaxTimer = 0
  e.gauntlets = {
    left  = { x = -76, y = 30, lift = -4, rot = 0.12,  grip = 0.16, heat = 0.25 },
    right = { x =  84, y = 22, lift =  6, rot = -0.18, grip = 0.44, heat = 0.42 },
  }
  e.floatingPlates = {
    { angleOffset = 0.78, dist = 108, baseDist = 108, size = 19, wobblePhase = 0 },
    { angleOffset = 2.35, dist = 108, baseDist = 108, size = 18, wobblePhase = 1.5 },
    { angleOffset = 3.92, dist = 108, baseDist = 108, size = 20, wobblePhase = 3.0 },
    { angleOffset = 5.49, dist = 108, baseDist = 108, size = 18, wobblePhase = 4.5 },
  }
  e.gauntletGrip = 0.18
  e.gauntletLift = 0
  e.plateAngle = 0
  e.plateSpinBoost = 0
  e.bodyLean = 0.11
  e.waistLean = 0.11
  e.waistTwistX = 3.2
  e.hipSway = -2.0
  e.shoulderShrug = 0
  e.headTilt = 0.055
  e.bodySquashX = 1.0
  e.bodySquashY = 1.0
  e.bodyDropY = 0
  e.bodyDropVel = 0
  e.prevVulnerable = false
  e.coreOpen = 0.72
  e.eyeLookX = 0.82
  e.eyeLookY = 0.10
  e.chestSplit = 0
  e.impactTimer = 0
  e.impactMaxTimer = 18
  e.impactSkill = nil
  e.impactAngle = 0
  e.impactHand = 1
  e.meltTrail = {}
  e.meltTrailAcc = 0
  e.siphonHeatAcc = 0
  spawnOrbitals(e, world, 3, 4800)
end

local function updateOrbitalsAndVents(world, player, e, dt60, combat, audioMod, cam)
  local activeRemaining = 0
  local orbitals = e.orbitals or {}
  local isVuln = not not e.isVulnerable
  local bob = isVuln and 24 or (e.floatBob or 0)
  local angVel = e.orbitalAngularVelocity or 0.026

  for i = #orbitals, 1, -1 do
    local o = orbitals[i]
    if (o.hitFlash or 0) > 0 then
      o.hitFlash = max(0, o.hitFlash - dt60)
    end
    if o.active and not o.dead and o.hp > 0 then
      activeRemaining = activeRemaining + 1
      local nextAng = (o.angle or o.orbitAngle or 0) + angVel * dt60
      o.angle = nextAng
      o.orbitAngle = nextAng
      o.dist = o.dist or ORBITAL_DIST
      o.x = e.x + cos(nextAng) * o.dist
      o.y = e.y + sin(nextAng) * o.dist + bob
    elseif o.active and (o.dead or o.hp <= 0) then
      o.active = false
      -- Backlash 5% maxHp (4900) to Monolith + Thermal Vent spawn!
      local backlash = floor(e.maxHp * 0.05 + 0.5)
      e.hp = max(1, e.hp - backlash)
      e.hitFlash = 6
      combat.addDamageText(world, e.x, e.y - e.radius - 12, tostring(backlash), "#f1c40f", true)
      combat.addHitParticles(world, o.x, o.y, "#f1c40f", 16)
      if cam and cam.triggerShake then cam.triggerShake(12) end
      if audioMod and audioMod.play then audioMod.play("shatter") end
      e.thermalVents[#e.thermalVents + 1] = {
        x = o.x, y = o.y, radius = 32, life = 660, maxLife = 660,
        active = true, pulsePhase = random() * TAU,
      }
    end
  end

  if activeRemaining == 0 and #orbitals > 0 and e.actionState ~= "RECOVERY" and e.actionState ~= "OVERHEAT_TRANSITION" then
    e.orbitals = {}
    if e.actionState == "SPAWN_INTRO" then
      e.pendingCollapse = true
    else
      e.actionState = "RECOVERY"
      e.recoveryTimer = 150
      e.isVulnerable = true
      e.charge = nil
      e.aimLocked = false
      if cam and cam.triggerShake then cam.triggerShake(16) end
      if audioMod and audioMod.play then audioMod.play("boss") end
      combat.addDamageText(world, e.x, e.y - e.radius - 28, "COLAPSO SÍSMICO!", "#f1c40f", true)
    end
  end

  -- Thermal Vents pickup
  local vents = e.thermalVents
  for i = #vents, 1, -1 do
    local v = vents[i]
    v.life = v.life - dt60
    if v.life <= 0 or v.active == false then
      table.remove(vents, i)
    else
      local dx = player.x - v.x
      local dy = player.y - v.y
      if dx * dx + dy * dy < ((v.radius or 32) + (player.radius or 14))^2 then
        v.active = false
        player.skillCd = 0
        player.hp = min(player.maxHp, player.hp + 25)
        player.iFrames = max(player.iFrames or 0, 24)
        combat.addDamageText(world, player.x, player.y - 24, "+25 HP & ULT PRONTA!", "#2ecc71", true)
        combat.addHitParticles(world, v.x, v.y, "#f1c40f", 16)
        if audioMod and audioMod.play then audioMod.play("heal") end
        table.remove(vents, i)
      end
    end
  end
  return activeRemaining
end

local function pIdx(e)
  return e.isPhase3 and 3 or (e.hasTransitionedP2 and 2 or 1)
end

local function executeSkill(world, player, e, combat, bossHazards, audioMod, cam)
  local p = pIdx(e)
  local sk = e.currentSkill
  local aim = e.aimAngle or atan2(player.y - e.y, player.x - e.x)
  local dx, dy = player.x - e.x, player.y - e.y
  local dist = sqrt(dx * dx + dy * dy)
  local recov = ({ 24, 20, 16 })[p]

  if sk == "TECTONIC_SLAM" then
    -- Smooth lunge impulse (~20px glide via integrateEnemyKnockback, no instant teleport snap)
    e.pushVx = (e.pushVx or 0) + cos(aim) * 3.65
    e.pushVy = (e.pushVy or 0) + sin(aim) * 3.65
    e.impactSkill = "TECTONIC_SLAM"
    e.impactTimer = 18
    e.impactMaxTimer = 18
    e.impactAngle = aim
    e.impactHand = -(e.impactHand or 1)
    e.bodySquashX = 1.15
    e.bodySquashY = 0.85
    e.bodyLean = 0.24
    e.waistLean = 0.24
    e.waistTwistX = (e.impactHand >= 0) and 8 or -8
    e.shoulderShrug = 6
    groundCracks.addGroundCrater(e.x + cos(aim) * 76, e.y + sin(aim) * 76, aim, 76, 3, e.isPhase3, 0)
    dx, dy = player.x - e.x, player.y - e.y
    dist = sqrt(dx * dx + dy * dy)
    local dmg = ({ 136, 150, 161 })[p]
    if dist <= 185 then
      local diff = atan2(dy, dx) - aim
      while diff > PI do diff = diff - TAU end
      while diff < -PI do diff = diff + TAU end
      if abs(diff) <= 0.31 * PI then
        bossHazards.applyHazardDamage(world, player, dmg, { source = "TECTONIC_SLAM", attacker = e, bossIFrames = 24, audioMod = audioMod, cam = cam }, combat)
        local d = max(1, dist)
        player.x = player.x + (dx / d) * 28
        player.y = player.y + (dy / d) * 28
      end
    end
    combat.addHitParticles(world, e.x + cos(aim) * 75, e.y + sin(aim) * 75, "#e67e22", 18)
    if audioMod and audioMod.play then audioMod.play("boss") end
    if cam and cam.triggerShake then cam.triggerShake(12) end
    recov = ({ 26, 22, 18 })[p]

  elseif sk == "EPICENTER_SURGE" then
    e.impactSkill = "EPICENTER_SURGE"
    e.impactTimer = 18
    e.impactMaxTimer = 18
    e.bodySquashX = 1.18
    e.bodySquashY = 0.82
    e.bodyDropY = 14
    e.waistLean = 0.18
    e.bodyLean = 0.18
    e.shoulderShrug = 8
    groundCracks.addGroundCrater(e.x, e.y + 38, aim, 92, 4, true, 0)
    local dmg = ({ 178, 189, 205 })[p]
    if dist < 115 then
      bossHazards.applyHazardDamage(world, player, dmg, { source = "EPICENTER_S1", attacker = e, bossIFrames = 20, audioMod = audioMod, cam = cam }, combat)
    end
    combat.addHitParticles(world, e.x, e.y, "#e74c3c", 20)
    if audioMod and audioMod.play then audioMod.play("boss") end
    e.actionState = "PROPAGATING_SURGE"
    e.actionTimer = ({ 49, 41, 32 })[p]
    e.surgeMaxTimer = e.actionTimer
    e.maxActionTimer = e.actionTimer
    return

  elseif sk == "PLATE_WHIRL" then
    e.impactSkill = "PLATE_WHIRL"
    e.impactTimer = 16
    e.impactMaxTimer = 16
    e.plateSpinBoost = 0.22
    e.bodySquashX = 1.10
    e.bodySquashY = 0.90
    local dmg = ({ 78, 88, 98 })[p]
    if dist <= 110 then
      bossHazards.applyHazardDamage(world, player, dmg, { source = "PLATE_WHIRL", attacker = e, bossIFrames = 22, audioMod = audioMod, cam = cam }, combat)
      local d = max(1, dist)
      player.x = player.x + (dx / d) * 42
      player.y = player.y + (dy / d) * 42
    end
    if audioMod and audioMod.play then audioMod.play("hit") end
    recov = 20

  elseif sk == "VOLCANIC_FISSURE" then
    e.impactSkill = "FISSURE_SLAM"
    e.impactTimer = 18
    e.impactMaxTimer = 18
    e.bodySquashX = 1.12
    e.bodySquashY = 0.88
    e.waistLean = 0.18
    e.bodyLean = 0.18
    e.shoulderShrug = 8
    groundCracks.addGroundCrater(e.x, e.y + 36, aim, 68, 2, e.isPhase3, 0)
    local lines = ({ 3, 4, 5 })[p]
    local arc = (p == 3) and (0.55 * PI) or (0.40 * PI)
    local baseWarn = ({ 60, 52, 45 })[p]
    for l = 1, lines do
      local off = (l - (lines + 1) * 0.5) * (arc / max(1, lines - 1))
      local la = aim + off
      local ox, oy = e.x, e.y
      for n = 1, 13 do
        local nd = 35 + (n - 1) * 75
        local nx, ny = e.x + cos(la) * nd, e.y + sin(la) * nd
        bossHazards.addTelegraph(world, {
          type = "FISSURE_NODE", x = nx, y = ny, originX = ox, originY = oy,
          radius = 30, timer = baseWarn + n * 3, maxTimer = baseWarn + n * 3,
          damage = 57, nodeIndex = n, color = "#e67e22"
        })
        ox, oy = nx, ny
      end
    end
    if audioMod and audioMod.play then audioMod.play("boss") end
    recov = ({ 28, 24, 20 })[p]

  elseif sk == "BASALT_BARRAGE" then
    e.impactSkill = "BARRAGE_CAST"
    e.impactTimer = 15
    e.impactMaxTimer = 15
    e.bodySquashX = 0.92
    e.bodySquashY = 1.10
    local cnt = ({ 5, 6, 7 })[p]
    local baseWarn = ({ 60, 52, 45 })[p]
    for m = 0, cnt - 1 do
      local tx, ty
      if m == 0 then tx, ty = player.x, player.y
      else
        local a = m * (TAU / cnt) + random() * 0.4
        local d = 50 + random() * 300
        tx, ty = player.x + cos(a) * d, player.y + sin(a) * d
      end
      bossHazards.addTelegraph(world, {
        type = "FALLING_ROCK", x = tx, y = ty, radius = 44,
        timer = baseWarn + m * 3, maxTimer = baseWarn + m * 3, damage = 65, color = "#e67e22"
      })
    end
    if audioMod and audioMod.play then audioMod.play("shoot") end
    recov = 22

  elseif sk == "MOLTEN_SALVO" then
    e.impactSkill = "SALVO_FIRE"
    e.impactTimer = 24
    e.impactMaxTimer = 24
    local shots = ({ 6, 7, 8 })[p]
    local dmg = ({ 34, 38, 42 })[p]
    local spd = ({ 5.2, 5.8, 6.5 })[p]
    if audioMod and audioMod.play then audioMod.play("boss") end
    for s = 0, shots - 1 do
      local side = (s % 2 == 0) and -1 or 1
      e.delayedActions[#e.delayedActions + 1] = {
        timer = s * 4,
        fn = function()
          if e.gauntlets then
            local fg = (side < 0) and e.gauntlets.left or e.gauntlets.right
            if fg then
              fg.x = (fg.x or (side * 86)) - side * 9
              fg.heat = 1.0
            end
          end
          e.waistTwistX = -side * 5
          local sx, sy = e.x + side * 52, e.y + 6
          local tx = player.x + (player.vx or 0) * 10
          local ty = player.y + (player.vy or 0) * 10
          local a = atan2(ty - sy, tx - sx) + (random() - 0.5) * 0.16
          world.enemyBullets[#world.enemyBullets + 1] = {
            x = sx, y = sy, vx = cos(a) * spd, vy = sin(a) * spd, angle = a,
            radius = 7.5, dmg = dmg, damage = dmg, life = 280, color = "#e74c3c",
            bulletType = "BASALT_LANCE", kind = "BASALT_LANCE",
            isBoss = true, isBossProjectile = true, bossId = 2, owner = e, sourceName = "Salva de Basalto",
          }
          if audioMod and audioMod.play then audioMod.play("shoot") end
        end
      }
    end
    recov = ({ 28, 24, 20 })[p]

  elseif sk == "TECTONIC_CROSS_SURGE" then
    e.impactSkill = "FISSURE_SLAM"
    e.impactTimer = 18
    e.impactMaxTimer = 18
    e.bodySquashX = 1.12
    e.bodySquashY = 0.88
    e.waistLean = 0.18
    e.bodyLean = 0.18
    e.shoulderShrug = 8
    groundCracks.addGroundCrater(e.x, e.y + 36, aim, 68, 2, e.isPhase3, 0)
    local dmg = ({ 45, 50, 55 })[p]
    local baseWarn = ({ 60, 52, 45 })[p]
    local cx, cy = e.crossTargetX or player.x, e.crossTargetY or player.y
    local armAngles = { aim + PI * 0.25, aim - PI * 0.25 }
    local centerDone = false
    for _, aa in ipairs(armAngles) do
      for step = -5, 5 do
        if step ~= 0 or not centerDone then
          if step == 0 then centerDone = true end
          local nx, ny = cx + cos(aa) * (step * 52), cy + sin(aa) * (step * 52)
          bossHazards.addTelegraph(world, {
            type = "FISSURE_NODE", x = nx, y = ny, originX = cx, originY = cy,
            radius = 32, timer = baseWarn + abs(step) * 2, maxTimer = baseWarn + abs(step) * 2,
            damage = dmg, nodeIndex = abs(step) + 1, color = "#e67e22"
          })
        end
      end
    end
    if audioMod and audioMod.play then audioMod.play("boss") end
    recov = ({ 28, 24, 20 })[p]

  elseif sk == "MAGMA_SIPHON" then
    e.impactSkill = "SIPHON_BURST"
    e.impactTimer = 18
    e.impactMaxTimer = 18
    e.bodySquashX = 1.16
    e.bodySquashY = 0.85
    for w = 0, 2 do
      e.delayedActions[#e.delayedActions + 1] = {
        timer = w * 8,
        fn = function()
          local spd = 4.5 + w * 0.45
          local aOff = w * (PI / 8)
          for k = 0, 7 do
            local a = aOff + k * (TAU / 8)
            world.enemyBullets[#world.enemyBullets + 1] = {
              x = e.x + cos(a) * 65, y = e.y + sin(a) * 65,
              vx = cos(a) * spd, vy = sin(a) * spd, angle = a,
              radius = 6.5, dmg = 35, damage = 35, life = 360, color = "#e67e22",
              kind = "MAGMA_ORB", bulletType = "MAGMA_ORB",
              isBoss = true, isBossProjectile = true, bossId = 2, owner = e,
            }
          end
          if audioMod and audioMod.play then audioMod.play("shoot") end
        end
      }
    end
    if audioMod and audioMod.play then audioMod.play("boss") end
    recov = 22
  end

  e.actionState = "POST_ATTACK_RECOVERY"
  e.actionTimer = recov
end

function M.update(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if not e or e.dead or e.hp <= 0 then return end
  local fc = world.frameCount or 0
  e.floatBob = sin(fc * 0.05) * 5
  e.magmaPulse = (sin(fc * (e.isEnraged and 0.18 or 0.09)) + 1) * 0.5
  e.heatIntensity = e.isPhase3 and 1.0 or (e.isEnraged and 0.70 or 0.35)
  local basePlateRate = ({ 0.016, 0.024, 0.032 })[pIdx(e)]
  local curSt = e.actionState
  if curSt == "WINDUP_WHIRL" then
    e.plateSpinBoost = max(e.plateSpinBoost or 0, 0.18)
  end
  e.plateAngle = (e.plateAngle or 0) + (basePlateRate + (e.plateSpinBoost or 0)) * dt60
  e.plateSpinBoost = (e.plateSpinBoost or 0) * (0.88 ^ dt60)
  if (e.impactTimer or 0) > 0 then e.impactTimer = max(0, e.impactTimer - dt60) end
  if (e.titleTimer or 0) > 0 then e.titleTimer = max(0, e.titleTimer - dt60) end
  if (e.chargeCooldown or 0) > 0 then e.chargeCooldown = max(0, e.chargeCooldown - dt60) end
  if (e.repulsionCooldown or 0) > 0 then e.repulsionCooldown = max(0, e.repulsionCooldown - dt60) end

  -- Smooth interpolated procedural rig: waist articulation, gauntlets, squash/stretch, chest split & gaze
  if not e.gauntlets then
    e.gauntlets = {
      left  = { x = -80, y = 26, lift = 0, rot = 0.08,  grip = 0.18, heat = 0.25 },
      right = { x = 80,  y = 26, lift = 0, rot = -0.08, grip = 0.18, heat = 0.25 },
    }
  end
  local gl, gr = e.gauntlets.left, e.gauntlets.right
  local isVulnNow = not not e.isVulnerable
  local isWindupNow = (curSt and curSt:sub(1, 7) == "WINDUP_")
  local isImpact = (e.impactTimer or 0) > 0
  local impSkill = e.impactSkill

  -- Physical gravity drop + damped double bounce when entering RECOVERY (vulnerable)
  if isVulnNow and not e.prevVulnerable then
    e.bodyDropVel = 3.2
  end
  if isVulnNow then
    e.bodyDropVel = (e.bodyDropVel or 0) + 0.55 * dt60
    e.bodyDropY = (e.bodyDropY or 0) + e.bodyDropVel * dt60
    if e.bodyDropY >= 26 then
      e.bodyDropY = 26
      if abs(e.bodyDropVel) > 0.6 then
        e.bodyDropVel = -abs(e.bodyDropVel) * 0.36
      else
        e.bodyDropVel = 0
      end
    end
  else
    e.bodyDropVel = 0
    e.bodyDropY = (e.bodyDropY or 0) + (0 - (e.bodyDropY or 0)) * min(1, 0.14 * dt60)
  end
  e.prevVulnerable = isVulnNow

  -- Chest split (phase metamorphosis), core eyelid aperture & gaze tracking toward player
  local targetChestSplit = e.isPhase3 and 1.8 or (e.hasTransitionedP2 and 1.0 or 0.0)
  e.chestSplit = (e.chestSplit or 0) + (targetChestSplit - (e.chestSplit or 0)) * min(1, 0.06 * dt60)

  local targetCoreOpen
  if isVulnNow then targetCoreOpen = 1.0
  elseif e.isPhase3 then targetCoreOpen = 0.95
  elseif curSt == "CHANNELING_SIPHON" or isWindupNow then targetCoreOpen = 0.92
  elseif e.isEnraged then targetCoreOpen = 0.68
  else targetCoreOpen = 0.42 end
  e.coreOpen = (e.coreOpen or 0.45) + (targetCoreOpen - (e.coreOpen or 0.45)) * min(1, 0.14 * dt60)

  local lookAng = atan2(player.y - e.y, player.x - e.x)
  local faceSign = (e.facing == -1) and -1 or 1
  local targetLookX = cos(lookAng) * faceSign
  local targetLookY = sin(lookAng)
  local lookLerp = min(1, 0.16 * dt60)
  e.eyeLookX = (e.eyeLookX or 0) + (targetLookX - (e.eyeLookX or 0)) * lookLerp
  e.eyeLookY = (e.eyeLookY or 0) + (targetLookY - (e.eyeLookY or 0)) * lookLerp

  -- Wide-set hand targets (generous negative space beside waist!) + expressive waist/shoulder kinematics
  local baseHeat = e.isPhase3 and 0.90 or (e.isEnraged and 0.60 or 0.28)
  local idleBobL = sin(fc * 0.07) * 4
  local tlx, tly, tll, tlr, tlg, tlh = -76, 30, -4 + idleBobL,  0.12, 0.16, baseHeat
  local trx, try, trl, trr, trg, trh =  84, 22,  6 - idleBobL, -0.18, 0.42, min(1, baseHeat + 0.14)
  local targetLean = 0.11 + sin(fc * 0.06) * 0.035
  local targetTwist = 3.0 + sin(fc * 0.06) * 2.2
  local targetShrug = sin(fc * 0.07) * 2.0
  local targetHipSway = isVulnNow and 0 or (-1.8 + sin(fc * 0.06) * 2.4)

  if isImpact and (impSkill == "TECTONIC_SLAM") then
    local rightAtk = (e.impactHand or 1) >= 0
    if rightAtk then
      trx, try, trl, trr, trg, trh =  86, 40, -12, -0.28, 1.0, 1.0
      tlx, tly, tll, tlr, tlg, tlh = -76, 14,  18,  0.22, 0.55, 0.45
      targetTwist = 8
    else
      tlx, tly, tll, tlr, tlg, tlh = -86, 40, -12,  0.28, 1.0, 1.0
      trx, try, trl, trr, trg, trh =  76, 14,  18, -0.22, 0.55, 0.45
      targetTwist = -8
    end
    targetLean = 0.22
    targetShrug = 5
  elseif isImpact and (impSkill == "EPICENTER_SURGE" or impSkill == "FISSURE_SLAM") then
    tlx, tly, tll, tlr, tlg, tlh = -76, 42, -14,  0.22, 1.0, 1.0
    trx, try, trl, trr, trg, trh =  76, 42, -14, -0.22, 1.0, 1.0
    targetLean = 0.22
    targetTwist = 0
    targetShrug = 7
  elseif isImpact and impSkill == "CHARGE_STOP" then
    tlx, tly, tll, tlr, tlg, tlh = -74, 34, -10,  0.34, 1.0, 0.95
    trx, try, trl, trr, trg, trh =  74, 34, -10, -0.34, 1.0, 0.95
    targetLean = 0.22
    targetTwist = 0
    targetShrug = 6
  elseif curSt == "WINDUP_CHARGE" or curSt == "CHARGING" then
    local cMax = max(1, e.maxActionTimer or 60)
    local tension = (curSt == "CHARGING") and 1 or (1 - (e.actionTimer or 0) / cMax)
    tlx, tly, tll, tlr, tlg, tlh = -72, 18, 16 + tension * 16,  0.52, 1.0, 0.95
    trx, try, trl, trr, trg, trh =  72, 18, 16 + tension * 16, -0.52, 1.0, 0.95
    targetLean = (curSt == "CHARGING") and 0.22 or -0.15
    targetTwist = 0
    targetShrug = (curSt == "CHARGING") and 3 or -6
  elseif curSt == "WINDUP_SLAM" then
    local atkRight = (-(e.impactHand or 1)) >= 0
    if atkRight then
      trx, try, trl, trr, trg, trh =  94, -8, 52, -0.42, 0.95, 0.95
      tlx, tly, tll, tlr, tlg, tlh = -74, 20,  8,  0.28, 0.78, 0.55
      targetTwist = -8
    else
      tlx, tly, tll, tlr, tlg, tlh = -94, -8, 52,  0.42, 0.95, 0.95
      trx, try, trl, trr, trg, trh =  74, 20,  8, -0.28, 0.78, 0.55
      targetTwist = 8
    end
    targetLean = -0.20
    targetShrug = -8
  elseif curSt == "WINDUP_EPICENTER" then
    tlx, tly, tll, tlr, tlg, tlh = -82, -12, 54,  0.28, 1.0, 0.95
    trx, try, trl, trr, trg, trh =  82, -12, 54, -0.28, 1.0, 0.95
    targetLean = -0.14
    targetTwist = 0
    targetShrug = -10
  elseif curSt == "WINDUP_FISSURE" or curSt == "WINDUP_CROSS_FISSURE" then
    tlx, tly, tll, tlr, tlg, tlh = -92, 4, 42, -0.50, 0.85, 0.92
    trx, try, trl, trr, trg, trh =  92, 4, 42,  0.50, 0.85, 0.92
    targetLean = -0.12
    targetTwist = 0
    targetShrug = -8
  elseif curSt == "WINDUP_BARRAGE" then
    tlx, tly, tll, tlr, tlg, tlh = -92, 4, 42, -0.36, 0.05, 0.85
    trx, try, trl, trr, trg, trh =  92, 4, 42,  0.36, 0.05, 0.85
    targetLean = -0.12
    targetTwist = 0
    targetShrug = -8
  elseif curSt == "WINDUP_WHIRL" then
    local osc = sin(fc * 0.25) * 14
    tlx, tly, tll, tlr, tlg, tlh = -96, 10,  osc, (gl.rot or 0) + 0.25, 0.0, 0.88
    trx, try, trl, trr, trg, trh =  96, 10, -osc, (gr.rot or 0) + 0.25, 0.0, 0.88
    targetLean = sin(fc * 0.25) * 0.08
    targetTwist = sin(fc * 0.25) * 7
    targetShrug = -4
  elseif curSt == "WINDUP_SALVO" or (isImpact and impSkill == "SALVO_FIRE") then
    local shudder = sin(fc * 0.45) * 2.5
    tlx, tly, tll, tlr, tlg, tlh = -86, 14, 4 + shudder, -0.05, 0.45, 0.90
    trx, try, trl, trr, trg, trh =  86, 14, 4 - shudder,  0.05, 0.45, 0.90
    targetLean = 0.06
    targetTwist = 0
    targetShrug = -3
  elseif curSt == "CHANNELING_SIPHON" then
    tlx, tly, tll, tlr, tlg, tlh = -94, 12, 0, -0.28, 0.25, 0.90
    trx, try, trl, trr, trg, trh =  94, 12, 0,  0.28, 0.25, 0.90
    targetLean = -0.10
    targetTwist = 0
    targetShrug = -6
  elseif curSt == "RECOVERY" then
    tlx, tly, tll, tlr, tlg, tlh = -86, 40, -16, -0.38, 0.48, 0.0
    trx, try, trl, trr, trg, trh =  86, 40, -16,  0.38, 0.48, 0.0
    targetLean = 0.18
    targetTwist = 0
    targetShrug = 9
  end

  local rigSpeed = isImpact and min(1.0, 0.44 * dt60) or min(1.0, 0.16 * dt60)
  gl.x    = (gl.x or -80) + (tlx - (gl.x or -80)) * rigSpeed
  gl.y    = (gl.y or 26)  + (tly - (gl.y or 26))  * rigSpeed
  gl.lift = (gl.lift or 0) + (tll - (gl.lift or 0)) * rigSpeed
  gl.rot  = (curSt == "WINDUP_WHIRL") and tlr or ((gl.rot or 0.08) + (tlr - (gl.rot or 0.08)) * rigSpeed)
  gl.grip = (gl.grip or 0.18) + (tlg - (gl.grip or 0.18)) * rigSpeed
  gl.heat = (gl.heat or 0.25) + (tlh - (gl.heat or 0.25)) * rigSpeed

  gr.x    = (gr.x or 80)  + (trx - (gr.x or 80))  * rigSpeed
  gr.y    = (gr.y or 26)  + (try - (gr.y or 26))  * rigSpeed
  gr.lift = (gr.lift or 0) + (trl - (gr.lift or 0)) * rigSpeed
  gr.rot  = (curSt == "WINDUP_WHIRL") and trr or ((gr.rot or -0.08) + (trr - (gr.rot or -0.08)) * rigSpeed)
  gr.grip = (gr.grip or 0.18) + (trg - (gr.grip or 0.18)) * rigSpeed
  gr.heat = (gr.heat or 0.25) + (trh - (gr.heat or 0.25)) * rigSpeed

  e.gauntletGrip = gl.grip
  e.gauntletLift = gl.lift

  local sqLerp = min(1.0, 0.16 * dt60)
  e.bodySquashX   = (e.bodySquashX or 1.0) + (1.0 - (e.bodySquashX or 1.0)) * sqLerp
  e.bodySquashY   = (e.bodySquashY or 1.0) + (1.0 - (e.bodySquashY or 1.0)) * sqLerp
  e.waistLean     = (e.waistLean or 0)     + (targetLean - (e.waistLean or 0)) * min(1.0, 0.15 * dt60)
  e.bodyLean      = e.waistLean
  e.waistTwistX   = (e.waistTwistX or 0)   + (targetTwist - (e.waistTwistX or 0)) * min(1.0, 0.16 * dt60)
  e.shoulderShrug = (e.shoulderShrug or 0) + (targetShrug - (e.shoulderShrug or 0)) * min(1.0, 0.14 * dt60)
  e.hipSway       = (e.hipSway or 0)       + (targetHipSway - (e.hipSway or 0)) * min(1.0, 0.12 * dt60)
  local targetHeadTilt = isVulnNow and 0.22 or (e.waistLean * 0.55)
  e.headTilt      = (e.headTilt or 0)      + (targetHeadTilt - (e.headTilt or 0)) * min(1.0, 0.11 * dt60)

  -- Phase 3 molten ground trail (visual only, capped at 8 entries)
  local trail = e.meltTrail
  if trail then
    for i = #trail, 1, -1 do
      trail[i].life = (trail[i].life or 0) - dt60
      if trail[i].life <= 0 then table.remove(trail, i) end
    end
  else
    trail = {}
    e.meltTrail = trail
  end
  if e.isPhase3 and (curSt == "CHASE" or curSt == "CHARGING") then
    e.meltTrailAcc = (e.meltTrailAcc or 0) + dt60
    if e.meltTrailAcc >= 14 then
      e.meltTrailAcc = e.meltTrailAcc - 14
      if #trail >= 8 then table.remove(trail, 1) end
      trail[#trail + 1] = { x = e.x, y = e.y + 42, r = 24, life = 78, maxLife = 78 }
    end
  end

  -- Delayed actions
  for i = #e.delayedActions, 1, -1 do
    local d = e.delayedActions[i]
    d.timer = d.timer - dt60
    if d.timer <= 0 then
      d.fn()
      table.remove(e.delayedActions, i)
    end
  end

  local activeOrbitals = updateOrbitalsAndVents(world, player, e, dt60, combat, audioMod, cam)
  local ratio = e.hp / max(1, e.maxHp)

  -- Phase 2 (<60%) & Phase 3 (<25%) transitions
  if e.actionState ~= "SPAWN_INTRO" then
    if ratio < 0.60 and not e.hasTransitionedP2 and bossPhaseCinematic.isBossPhaseReady(e, 2) then
      e.hasTransitionedP2 = true
      e.isEnraged = true
      e.phase = 2
      e.speed = 1.70
      e.orbitalAngularVelocity = 0.026 * 1.35
      e.actionState = "OVERHEAT_TRANSITION"
      e.actionTimer = 55
      e.charge = nil
      e.aimLocked = false
      e.isVulnerable = false
      cleanupOrbitals(e, world)
      spawnOrbitals(e, world, 4, 6200)
      if cam and cam.triggerShake then cam.triggerShake(18) end
      if audioMod and audioMod.play then audioMod.play("boss") end
      combat.addHitParticles(world, e.x, e.y, "#e74c3c", 28)
      return
    elseif ratio < 0.25 and not e.isPhase3 and bossPhaseCinematic.isBossPhaseReady(e, 3) then
      e.isPhase3 = true
      e.phase = 3
      e.speed = 2.05
      if cam and cam.triggerShake then cam.triggerShake(15) end
      if audioMod and audioMod.play then audioMod.play("boss") end
      combat.addDamageText(world, e.x, e.y - e.radius - 20, "FUSÃO CRÍTICA!", "#ff1744", true)
    end
  end

  local dx, dy = player.x - e.x, player.y - e.y
  local dist = max(1, sqrt(dx * dx + dy * dy))
  local st = e.actionState

  if st == "SPAWN_INTRO" then
    e.isTargetable = false
    e.introTimer = max(0, e.introTimer - dt60)
    local p = 1 - (e.introTimer / e.introDuration)
    if p < 0.25 then
      if not e.sfx1 then e.sfx1 = true; e.hasStartedIntro = true; if audioMod and audioMod.play then audioMod.play("charge") end end
    elseif p < 0.55 then
      if not e.sfx2 then e.sfx2 = true; e.hasEmergedSfx = true; if audioMod and audioMod.play then audioMod.play("warp") end end
    elseif p < 0.80 then
      if p >= 0.58 and not e.sfx3 then e.sfx3 = true; e.hasTriggeredTitle = true; e.titleTimer = e.titleMaxTimer or 180; if audioMod and audioMod.play then audioMod.play("forcefield") end end
    else
      if p >= 0.93 and not e.hasRoared then
        e.hasRoared = true
        if audioMod and audioMod.play then audioMod.play("boss") end
        if cam and cam.triggerShake then cam.triggerShake(24) end
        bossHazards.addShockwave(world, { x = e.x, y = e.y + 28, radius = 20, maxRadius = 360, speed = 9.5, damage = 0, color = "#e67e22", colorRgb = "230, 126, 34" })
        combat.addHitParticles(world, e.x, e.y, "#f39c12", 26)
      end
    end
    if e.introTimer <= 0 then
      for i = 1, #e.orbitals do e.orbitals[i].isTargetable = true end
      e.isTargetable = true
      if e.pendingCollapse or activeOrbitals == 0 then
        e.pendingCollapse = false
        e.actionState = "RECOVERY"
        e.recoveryTimer = 150
        e.isVulnerable = true
      else
        e.actionState = "CHASE"
        e.skillCooldown = 25
      end
      if audioMod and audioMod.play then audioMod.play("crit") end
    end
    return

  elseif st == "OVERHEAT_TRANSITION" then
    e.actionTimer = e.actionTimer - dt60
    if cam and cam.triggerShake then cam.triggerShake(3.2) end
    if e.actionTimer <= 0 then e.actionState = "CHASE"; e.skillCooldown = 20 end
    return

  elseif st == "RECOVERY" then
    e.isVulnerable = true
    e.recoveryTimer = e.recoveryTimer - dt60
    if e.recoveryTimer <= 0 then
      e.isVulnerable = false
      e.actionState = "CHASE"
      e.skillCooldown = e.isEnraged and 20 or 25
      if audioMod and audioMod.play then audioMod.play("boss") end
    end
    return

  elseif st == "POST_ATTACK_RECOVERY" then
    e.actionTimer = e.actionTimer - dt60
    if e.actionTimer <= 0 then
      e.actionState = "CHASE"
      e.aimLocked = false
      local p = pIdx(e)
      e.skillCooldown = (e.lastUsedSkill == "TECTONIC_SLAM") and ({ 28, 24, 20 })[p] or ({ 22, 18, 14 })[p]
    end
    return

  elseif st == "WINDUP_CHARGE" then
    if e.charge then
      local ch = e.charge
      local sx = ch.startX or ch.sx or e.x
      local sy = ch.startY or ch.sy or e.y
      local shiftX, shiftY = e.x - sx, e.y - sy
      if shiftX ~= 0 or shiftY ~= 0 then
        ch.startX = sx + shiftX; ch.startY = sy + shiftY
        ch.sx = ch.startX; ch.sy = ch.startY
        ch.endX = (ch.endX or ch.ex or sx) + shiftX
        ch.endY = (ch.endY or ch.ey or sy) + shiftY
        ch.ex = ch.endX; ch.ey = ch.endY
      end
    end
    e.actionTimer = e.actionTimer - dt60
    if e.actionTimer <= 0 then
      e.actionState = "CHARGING"
      e.chargeElapsed = 0
      if e.charge then e.charge.elapsed = 0 end
      if audioMod and audioMod.play then audioMod.play("charge") end
      if cam and cam.triggerShake then cam.triggerShake(7) end
    end
    return

  elseif st == "CHARGING" and e.charge then
    local ch = e.charge
    local oldX, oldY = e.x, e.y
    e.chargeElapsed = min(ch.duration, (ch.elapsed or e.chargeElapsed or 0) + dt60)
    ch.elapsed = e.chargeElapsed
    local sx, sy = ch.startX or ch.sx, ch.startY or ch.sy
    local ex, ey = ch.endX or ch.ex, ch.endY or ch.ey
    local t = min(1, e.chargeElapsed / max(1, ch.duration))
    local prog = t * t * (3 - 2 * t)
    local nx, ny = sx + (ex - sx) * prog, sy + (ey - sy) * prog
    e.x, e.y = nx, ny
    local moveDx, moveDy = nx - oldX, ny - oldY
    if e.orbitals then
      for i = 1, #e.orbitals do
        local o = e.orbitals[i]
        if o and o.active then o.x = o.x + moveDx; o.y = o.y + moveDy end
      end
    end
    local cAng = ch.angle or e.aimAngle or 0
    combat.addHitParticles(world, e.x - cos(cAng) * 26, e.y - sin(cAng) * 26, "#e67e22", 2)
    local hitAlready = ch.hit or ch.hitDone
    if not hitAlready and dist <= 58 + (player.radius or 14) then
      ch.hit = true; ch.hitDone = true
      local dmg = ({ 82, 96, 110 })[pIdx(e)]
      bossHazards.applyHazardDamage(world, player, dmg, { source = "TECTONIC_CHARGE", attacker = e, bossIFrames = 30, audioMod = audioMod, cam = cam }, combat)
    end
    if t >= 1 then
      e.charge = nil
      e.aimLocked = false
      e.impactSkill = "CHARGE_STOP"
      e.impactTimer = 20
      e.impactMaxTimer = 20
      e.bodySquashX = 1.14
      e.bodySquashY = 0.86
      groundCracks.addGroundCrater(e.x, e.y + 34, e.aimAngle or 0, 80, 3, e.isPhase3, 0)
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = 42
      if cam and cam.triggerShake then cam.triggerShake(10) end
      if audioMod and audioMod.play then audioMod.play("boss") end
    end
    return

  elseif st == "PROPAGATING_SURGE" then
    e.actionTimer = e.actionTimer - dt60
    if e.actionTimer <= 0 then
      local dmg = ({ 140, 157, 167 })[pIdx(e)]
      if dist >= 140 and dist <= 245 then
        bossHazards.applyHazardDamage(world, player, dmg, { source = "EPICENTER_S2", attacker = e, bossIFrames = 25, audioMod = audioMod, cam = cam }, combat)
      end
      if audioMod and audioMod.play then audioMod.play("boss") end
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = ({ 24, 20, 16 })[pIdx(e)]
    end
    return

  elseif st == "CHANNELING_SIPHON" then
    e.actionTimer = e.actionTimer - dt60
    e.pullTimer = e.actionTimer
    if dist > 45 and dist < 1500 then
      local pull = e.isEnraged and 0.95 or 0.80
      player.x = player.x - (dx / dist) * pull * dt60
      player.y = player.y - (dy / dist) * pull * dt60
    end
    if dist < 90 then
      e.siphonHeatAcc = (e.siphonHeatAcc or 0) + dt60
      if e.siphonHeatAcc >= 15 then
        e.siphonHeatAcc = 0
        bossHazards.applyHazardDamage(world, player, ({ 15, 18, 22 })[pIdx(e)], { source = "MAGMA_SIPHON", attacker = e, bossIFrames = 12, audioMod = audioMod, cam = cam }, combat)
      end
    end
    if e.actionTimer <= 0 then
      executeSkill(world, player, e, combat, bossHazards, audioMod, cam)
    end
    return

  elseif st:sub(1, 7) == "WINDUP_" then
    e.actionTimer = e.actionTimer - dt60
    local sk = e.currentSkill
    if sk == "TECTONIC_SLAM" and not e.aimLocked then
      local lockAt = ({ 36, 32, 28 })[pIdx(e)]
      if e.actionTimer <= lockAt then
        e.aimLocked = true
      else
        local targetAng = atan2(dy, dx)
        local diff = targetAng - (e.aimAngle or targetAng)
        while diff > PI do diff = diff - TAU end
        while diff < -PI do diff = diff + TAU end
        local maxRate = ({ 0.034, 0.042, 0.052 })[pIdx(e)] * dt60
        e.aimAngle = (e.aimAngle or targetAng) + max(-maxRate, min(maxRate, diff))
      end
    elseif sk == "VOLCANIC_FISSURE" and e.actionTimer > 12 then
      e.aimAngle = atan2(dy, dx)
    elseif sk == "MOLTEN_SALVO" and e.actionTimer > 10 then
      e.aimAngle = atan2((player.y + (player.vy or 0) * 6) - e.y, (player.x + (player.vx or 0) * 6) - e.x)
    elseif sk == "TECTONIC_CROSS_SURGE" and e.actionTimer > 12 then
      e.crossTargetX, e.crossTargetY = player.x, player.y
      e.aimAngle = atan2(dy, dx)
    end
    if e.actionTimer <= 0 then
      executeSkill(world, player, e, combat, bossHazards, audioMod, cam)
    end
    return
  end

  -- CHASE
  e.isTargetable = true
  e.isVulnerable = false
  if dist < 140 then e.meleeContactTimer = (e.meleeContactTimer or 0) + dt60
  else e.meleeContactTimer = max(0, (e.meleeContactTimer or 0) - 1.5 * dt60) end

  local curSpd = (e.speed or 1.35) * (((e.slowTimer or 0) > 0) and 0.82 or 1.0)
  if dist > 75 then
    e.x = e.x + (dx / dist) * curSpd * dt60
    e.y = e.y + (dy / dist) * curSpd * dt60
  end
  if abs(dx) > 2 then e.facing = (dx >= 0) and 1 or -1 end

  e.skillCooldown = (e.skillCooldown or 25) - dt60 * (1 + 0.10 * activeOrbitals)
  if e.skillCooldown <= 0 then
    if dist >= 300 and (e.chargeCooldown or 0) <= 0 then
      -- TECTONIC_CHARGE priority (charge.js:4-26)
      e.currentSkill = "TECTONIC_CHARGE"
      e.lastUsedSkill = "TECTONIC_CHARGE"
      e.chargeCooldown = 420
      local p = pIdx(e)
      local leadX = (player.vx or 0) * 12
      local leadY = (player.vy or 0) * 12
      local leadScale = min(1, 60 / max(1, sqrt(leadX * leadX + leadY * leadY)))
      local cdx = player.x + leadX * leadScale - e.x
      local cdy = player.y + leadY * leadScale - e.y
      local ang = atan2(cdy, cdx)
      local cDist = min(620, sqrt(cdx * cdx + cdy * cdy))
      local cSpd = ({ 9, 11, 13 })[p]
      local endX, endY = e.x + cos(ang) * cDist, e.y + sin(ang) * cDist
      e.aimAngle = ang
      e.aimLocked = true
      e.facing = (cdx >= 0) and 1 or -1
      e.charge = {
        startX = e.x, startY = e.y, endX = endX, endY = endY,
        sx = e.x, sy = e.y, ex = endX, ey = endY,
        angle = ang, elapsed = 0, duration = max(24, cDist / cSpd),
        hit = false, hitDone = false,
      }
      e.actionState = "WINDUP_CHARGE"
      e.actionTimer = (p == 3) and 48 or 60
      e.maxActionTimer = e.actionTimer
      e.chargeMaxWarn = e.actionTimer
      if audioMod and audioMod.play then audioMod.play("charge") end
      return
    end

    local sk = selectNextSkill(e, dist, player)
    e.currentSkill = sk
    e.lastUsedSkill = sk
    e.aimAngle = atan2(dy, dx)
    e.facing = cos(e.aimAngle) >= 0 and 1 or -1
    e.aimLocked = false
    local p = pIdx(e)
    local warn = ({ 60, 52, 45 })[p]
    e.actionTimer = warn
    e.maxActionTimer = warn
    e.windupMax = warn
    if sk == "TECTONIC_SLAM" then e.actionState = "WINDUP_SLAM"
    elseif sk == "EPICENTER_SURGE" then e.actionState = "WINDUP_EPICENTER"
    elseif sk == "PLATE_WHIRL" then e.actionState = "WINDUP_WHIRL"
    elseif sk == "VOLCANIC_FISSURE" then e.actionState = "WINDUP_FISSURE"
    elseif sk == "BASALT_BARRAGE" then e.actionState = "WINDUP_BARRAGE"
    elseif sk == "MOLTEN_SALVO" then e.actionState = "WINDUP_SALVO"
    elseif sk == "TECTONIC_CROSS_SURGE" then
      e.actionState = "WINDUP_CROSS_FISSURE"
      e.crossTargetX, e.crossTargetY = player.x, player.y
    elseif sk == "MAGMA_SIPHON" then
      e.actionState = "CHANNELING_SIPHON"
      e.pullTimer = warn
      e.pullMaxTimer = warn
      e.siphonHeatAcc = 0
    end
  end
end

function M.draw(e, frameCount, world)
  return abyssalMonolithRenderer.draw(e, frameCount, world)
end

return M
