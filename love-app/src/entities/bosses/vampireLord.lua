-- Boss 1: Lorde Vampírico (src/entities/bosses/vampireLord/*)
-- 10 FSM states, 8 skills, Phase 2 Enrage (<45% after cinematic), Mist Dash, Spirit Spiral, procedural gothic render.

local bossPhaseCinematic = require("src.systems.bossPhaseCinematic")
local vampireLordRenderer = require("src.render.bosses.vampireLordRenderer")
local vampireLordIntro = require("src.render.bosses.vampireLordIntro")
local environment = require("src.render.environment")
local enemyDeaths = require("src.render.enemyDeaths")

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

local function emitIntroLightFlash(x, y, radius, r, g, b, intensity, duration)
  local lsMod = package.loaded["src.render.lightingSystem"]
  if lsMod and lsMod.addImpactFlash then
    lsMod.addImpactFlash(x, y, radius, r, g, b, intensity, duration)
  end
end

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

local function mistDashSpeedMult(p)
  local c = clamp01(p)
  local inv = 1 - c
  return 0.44 + 0.56 * sin(PI * c) + 0.42 * inv * inv
end

-- Pre-allocated SFX option tables for MIST_DASH (zero per-trigger allocation)
local SFX_WINDUP_SMOKE = { pitch = 1.15 }
local SFX_DASH_SMOKE = { pitch = 0.88 }
local SFX_DASH_WARP_P1 = { pitch = 1.05 }
local SFX_DASH_WARP_P2 = { pitch = 1.18 }
local SFX_PIVOT_FORCE = { pitch = 1.16 }
local SFX_PIVOT_WARP = { pitch = 1.32 }
local SFX_BRAKE_BLOOD = { pitch = 0.96 }
local SFX_BRAKE_SLICE = { pitch = 1.04 }
local SFX_BRAKE_SHOOT = { pitch = 0.92 }
local SFX_WAVE2_SLICE = { pitch = 1.18 }
local SFX_INTRO_SEAL = { pitch = 0.98, noJitter = true }
local SFX_INTRO_BELL = { pitch = 0.86, noJitter = true }
local SFX_INTRO_SWARM = { pitch = 1.06, noJitter = true }
local SFX_INTRO_COCOON_SEAL = { pitch = 1.14, noJitter = true }
local SFX_INTRO_COCOON_BLOOD = { pitch = 0.90, noJitter = true }
local SFX_INTRO_EYES = { pitch = 1.28 }
local SFX_INTRO_HEART = { pitch = 0.96, noJitter = true }
local SFX_INTRO_HEART_BLOOD = { pitch = 1.04, noJitter = true }
local SFX_INTRO_TITLE_BELL = { pitch = 1.06, noJitter = true }
local SFX_INTRO_WINGS_SWARM = { pitch = 0.86, noJitter = true }
local SFX_INTRO_WINGS_SMOKE = { pitch = 0.82 }
local SFX_INTRO_SCYTHE_DRAW = { pitch = 1.02, noJitter = true }
local SFX_INTRO_SCYTHE_SHATTER = { pitch = 1.22 }
local SFX_INTRO_SCYTHE_SLASH = { pitch = 0.92 }
local SFX_INTRO_ROAR = { pitch = 1.00, noJitter = true }
local SFX_INTRO_ROAR_SHATTER = { pitch = 0.78 }
local SFX_INTRO_CHASE_LOCK = { pitch = 1.12, noJitter = true }
local SFX_DEATH_ROAR = { pitch = 0.84, noJitter = true }
local SFX_DEATH_SHATTER = { pitch = 0.72 }
local SFX_DEATH_CLOUD = { pitch = 0.84, noJitter = true }
local SFX_DEATH_SMOKE = { pitch = 0.76 }
local SFX_DEATH_SCATTER = { pitch = 1.14, noJitter = true }
local SFX_DEATH_SEAL = { pitch = 0.90, noJitter = true }

M.CONFIG = {
  bossId = 1,
  name = "Lorde Vampírico",
  title = "LORDE VAMPÍRICO",
  subtitle = "SOBERANO DA ESTIRPE CARMESIM",
  hp = 30000,
  radius = 38,
  speed = 1.85,
  damage = 49,
  xp = 450,
  color = "#8e44ad",
  introDuration = 360,
  deathDuration = 300,
}

-- Zero-GC arterial blood pools laid around the drained Blood Mirror at p >= 0.91 (single source shared with qa.lua)
M.INTRO_BLOOD_POOLS = {
  { dx = -10, dy = 26, scale = 1.15, arch = 0, angle = 0.15, jitter = 4 },
  { dx = math.cos( 2.68) * 92,  dy = math.sin( 2.68) * 92  * vampireLordIntro.MIRROR_ASPECT_Y, scale = 0.85, arch = 1, angle =  2.68, jitter = 6 },
  { dx = math.cos( 0.56) * 96,  dy = math.sin( 0.56) * 96  * vampireLordIntro.MIRROR_ASPECT_Y, scale = 0.92, arch = 0, angle =  0.56, jitter = 6 },
  { dx = math.cos(-0.34) * 104, dy = math.sin(-0.34) * 104 * vampireLordIntro.MIRROR_ASPECT_Y, scale = 0.78, arch = 1, angle = -0.34, jitter = 6 },
  { dx = math.cos( 1.24) * 86,  dy = math.sin( 1.24) * 86  * vampireLordIntro.MIRROR_ASPECT_Y, scale = 0.84, arch = 0, angle =  1.24, jitter = 6 },
}

local INTRO_BLOOD_OPTS = {
  bloodType = "CRIMSON",
  baseType = "BOSS_1",
  bossId = 1,
  isBoss = true,
  radius = 26,
  scale = 1.0,
  archetype = 0,
  angle = 0,
  jitter = 4,
}

local function hexRgb(hex)
  local h = hex:gsub("#", "")
  return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
end

local function selectNextSkill(e, dist, player)
  if (e.meleeContactTimer or 0) >= 100 and (e.repulsionCooldown or 0) <= 0 and dist < 155 then
    return "REPULSION"
  end

  local w = {}
  if dist < 150 then
    w.CLEAVE = 55
    if (e.repulsionCooldown or 0) <= 0 then w.REPULSION = 25 end
    if e.isEnraged then w.BLOOD_BURST = 35 end
    w.PINCER_SHOT = 15
  elseif dist <= 300 then
    w.MIST_DASH = 45
    w.PINCER_SHOT = 40
    w.SPIRAL_BARRAGE = 30
    w.SWARM = 25
    w.TELEPORT = 25
    if (e.cageCooldown or 0) <= 0 and not e.crimsonCage then
      w.CRIMSON_CAGE = e.isEnraged and 42 or 32
    end
    if e.isEnraged then w.BLOOD_BURST = 30 end
  else
    w.MIST_DASH = 55
    w.TELEPORT = 45
    w.SWARM = 25
    w.PINCER_SHOT = 15
    if dist <= 360 and (e.cageCooldown or 0) <= 0 and not e.crimsonCage then
      w.CRIMSON_CAGE = e.isEnraged and 38 or 28
    end
  end

  if player and player.isMoving then
    if dist >= 140 and dist <= 380 and w.PINCER_SHOT then
      w.PINCER_SHOT = w.PINCER_SHOT * 1.35
    end
    local dot = (player.vx or 0) * (player.x - e.x) + (player.vy or 0) * (player.y - e.y)
    if dot > 0 and dist > 260 then
      if w.MIST_DASH then w.MIST_DASH = w.MIST_DASH * 1.4 end
      if w.TELEPORT then w.TELEPORT = w.TELEPORT * 1.3 end
    end
  end

  if e.lastUsedSkill and w[e.lastUsedSkill] then
    w[e.lastUsedSkill] = w[e.lastUsedSkill] * 0.20
  end

  local total = 0
  for _, v in pairs(w) do total = total + v end
  if total <= 0 then return "CLEAVE" end
  local roll = random() * total
  local acc = 0
  for k, v in pairs(w) do
    acc = acc + v
    if roll <= acc then return k end
  end
  return "CLEAVE"
end

function M.init(e, _world)
  e.bossId = 1
  e.name = M.CONFIG.name
  e.bannerTitle = M.CONFIG.title
  e.bannerSubtitle = M.CONFIG.subtitle
  e.actionState = "SPAWN_INTRO"
  e.introDuration = M.CONFIG.introDuration
  e.introTimer = M.CONFIG.introDuration
  e.introAct = 1
  e.isTargetable = false
  e.isVulnerable = false
  e.isEnraged = false
  e.hasEnraged = false
  e.cinematicCompletedPhase = 1
  e.transformationProgress = 0
  e.mistState = "IDLE"
  e.isTeleporting = false
  e.isWingPrepping = false
  e.isCleaving = false
  e.cleaveSlashTimer = 0
  e.cleaveProgress = 0
  e.titleTimer = 0
  e.titleMaxTimer = 180
  e.hasTriggeredTitle = false
  e.skillCooldown = 40
  e.repulsionCooldown = 0
  e.meleeContactTimer = 0
  e.afterimages = {}
  e.afterImages = e.afterimages
  e.afterimageAcc = 0
  e.introParticleAcc = 0
  e.hasRoared = false
  e.introBeatBell = false
  e.introBeatSwarm = false
  e.introBeatCocoon = false
  e.introBeatEyes = false
  e.introBeatHeart = false
  e.introBeatTitle = false
  e.introBeatWings = false
  e.introBeatScythe = false
  e.introBeatScytheSlash = false
  e.introBeatRoar = false
  e.introBeatBloodPools = false
  e.fxAcc = 0
  e.knockbackMult = 0.20
  e.floatBob = 0
  -- Enhanced Boss 1 complexity, gargoyle summon & fluid animation fields
  e.gargoyleSummonUnlocked = false
  e.gargoyleSummonTimer = 0
  e.gargoyleSpawnSeq = 0
  e.summonFlashTimer = 0
  e.cageCooldown = 140
  e.crimsonCage = nil
  e.pincerSecondVolleyTimer = 0
  e.pincerSecondVolleyAim = 0
  e.mistBrakeSecondWave = 0
  e.mistBrakeWaveAngle = 0
  e.slashArcs = {}
  e.animLean = 0
  e.armSpread = 0
  e.wingBurstTimer = 0
  e.mistAngle = 0
  e.mistWindupDuration = 32
  e.mistWindupProgress = 0
  e.mistDashDuration = 28
  e.mistDashProgress = 0
  e.mistPauseDuration = 16
  e.mistPauseProgress = 0
  e.mistBrakeDuration = 20
  e.mistBrakeProgress = 0
  e.mistSpeedFrac = 0
  e.mistBrakeBurstTimer = 0
  e.mistParticleAcc = 0
  e.enrageTransitionDuration = 55
  e.enrageTransitionProgress = 0
  -- Articulated lop-ear spring-damper physics (zero-GC flat scalars)
  e.earPrevX = e.x or 0
  e.earPrevY = e.y or 0
  e.earPrevBob = 0
  e.earPrevFacing = e.facing or 1
  e.earLagX = 0
  e.earVelX = 0
  e.earLagY = 0
  e.earVelY = 0
  e.earTipLagX = 0
  e.earTipVelX = 0
  e.earTipLagY = 0
  e.earTipVelY = 0
  e.earImpulseFlare = 0
end

-- Two-stage spring-damper ear physics (zero-GC flat scalars)
local function updateEarPhysics(e, dt60)
  local step = min(2.0, max(0.05, dt60 or 1.0))
  local ex, ey = e.x or 0, e.y or 0
  local curBob = e.floatBob or 0
  local curFacing = (e.facing == -1) and -1 or 1

  local rawDx = ex - (e.earPrevX or ex)
  local rawDy = ey - (e.earPrevY or ey)
  if rawDx > 16 then rawDx = 16 elseif rawDx < -16 then rawDx = -16 end
  if rawDy > 16 then rawDy = 16 elseif rawDy < -16 then rawDy = -16 end
  local dBob = curBob - (e.earPrevBob or curBob)

  if e.earPrevFacing and curFacing ~= e.earPrevFacing then
    e.earLagX = -(e.earLagX or 0) * 0.6
    e.earTipLagX = -(e.earTipLagX or 0) * 0.6
    e.earVelX = (e.earVelX or 0) - 0.22
    e.earTipVelX = (e.earTipVelX or 0) - 0.14
  end

  local localVx = (rawDx / step) * curFacing
  local localVy = (rawDy + dBob) / step

  local isV = (e.isVulnerable == true)
  local k1 = isV and 0.052 or 0.088
  local damp1 = (isV and 0.87 or 0.83) ^ step
  local targetX = max(-0.85, min(0.85, -localVx * 0.14))
  local targetY = max(-0.75, min(0.75, -localVy * 0.18))
  e.earVelX = ((e.earVelX or 0) + (targetX - (e.earLagX or 0)) * k1 * step) * damp1
  e.earLagX = max(-1.0, min(1.0, (e.earLagX or 0) + e.earVelX * step))
  e.earVelY = ((e.earVelY or 0) + (targetY - (e.earLagY or 0)) * k1 * step) * damp1
  e.earLagY = max(-1.0, min(1.0, (e.earLagY or 0) + e.earVelY * step))

  local k2 = isV and 0.038 or 0.062
  local damp2 = (isV and 0.85 or 0.81) ^ step
  e.earTipVelX = ((e.earTipVelX or 0) + (e.earLagX - (e.earTipLagX or 0)) * k2 * step) * damp2
  e.earTipLagX = max(-1.15, min(1.15, (e.earTipLagX or 0) + e.earTipVelX * step))
  e.earTipVelY = ((e.earTipVelY or 0) + (e.earLagY - (e.earTipLagY or 0)) * k2 * step) * damp2
  e.earTipLagY = max(-1.15, min(1.15, (e.earTipLagY or 0) + e.earTipVelY * step))

  e.earImpulseFlare = (e.earImpulseFlare or 0) * (0.86 ^ step)
  e.earPrevX = ex
  e.earPrevY = ey
  e.earPrevBob = curBob
  e.earPrevFacing = curFacing
end

local function spawnFlankPincerVolley(world, e, aim, dmg, count)
  local flankDist = 65
  local leftX = e.x + cos(aim - PI * 0.5) * flankDist
  local leftY = e.y + sin(aim - PI * 0.5) * flankDist
  local rightX = e.x + cos(aim + PI * 0.5) * flankDist
  local rightY = e.y + sin(aim + PI * 0.5) * flankDist
  for k = 0, count - 1 do
    local prog = k / max(1, count - 1)
    local spd = 4.4 + prog * 1.2
    local aLeft = (aim + 0.55) - prog * 0.4
    local aRight = (aim - 0.55) + prog * 0.4
    world.enemyBullets[#world.enemyBullets + 1] = {
      x = leftX, y = leftY, vx = cos(aLeft) * spd, vy = sin(aLeft) * spd, angle = aLeft,
      radius = 7.5, dmg = dmg, life = 165,
      color = "#ff4757", kind = "BLOOD_CLAW", isBoss = true, bossId = 1, owner = e, knockback = 10.5
    }
    world.enemyBullets[#world.enemyBullets + 1] = {
      x = rightX, y = rightY, vx = cos(aRight) * spd, vy = sin(aRight) * spd, angle = aRight,
      radius = 7.5, dmg = dmg, life = 165,
      color = "#ff4757", kind = "BLOOD_CLAW", isBoss = true, bossId = 1, owner = e, knockback = 10.5
    }
  end
  return leftX, leftY, rightX, rightY
end

local function countLiveVampireGargoyles(world)
  local cnt = 0
  local list = world and world.enemies
  if not list then return 0 end
  for i = 1, #list do
    local m = list[i]
    if m and not m.dead and (m.hp or 0) > 0 and m.baseType == "VAMPIRE_GARGOYLE" then
      cnt = cnt + 1
    end
  end
  return cnt
end

local function executePreparedSkill(world, player, e, combat, bossHazards, audioMod, cam)
  local baseDmg = e.dmg or M.CONFIG.damage
  local aim = e.aimAngle or atan2(player.y - e.y, player.x - e.x)
  local enr = e.isEnraged
  local sk = e.currentSkill

  if sk == "REPULSION" then
    bossHazards.addShockwave(world, {
      x = e.x, y = e.y, radius = 16, maxRadius = 210, speed = 8.0,
      damage = floor(baseDmg * 0.18 + 0.5), knockback = 54, color = "#ff1744", colorRgb = "255, 23, 68"
    })
    local dx, dy = player.x - e.x, player.y - e.y
    local dist = sqrt(dx * dx + dy * dy)
    if dist <= 160 and (player.bossIFrames or 0) <= 0 then
      bossHazards.applyHazardDamage(world, player, max(2, floor(baseDmg * 0.055 + 0.5)), {
        source = "VAMPIRE_REPULSION", attacker = e, bossIFrames = 20, knockback = 108, audioMod = audioMod, cam = cam
      }, combat)
    end
    e.isWingPrepping = false
    e.wingBurstTimer = 20
    e.earImpulseFlare = 0.34
    e.earVelY = (e.earVelY or 0) - 0.14
    e.repulsionCooldown = 180
    e.meleeContactTimer = 0
    if audioMod and audioMod.play then audioMod.play("boss") end
    e.actionState = "CHASE"
    e.skillCooldown = enr and 25 or 40

  elseif sk == "CLEAVE" then
    -- Smooth lunge impulse (~22px glide via integrateEnemyKnockback, no instant teleport snap)
    e.pushVx = (e.pushVx or 0) + cos(aim) * 4.0
    e.pushVy = (e.pushVy or 0) + sin(aim) * 4.0
    e.earVelX = (e.earVelX or 0) - 0.18
    e.earImpulseFlare = 0.22
    e.isCleaving = true
    e.cleaveSlashTimer = 22
    e.cleaveProgress = 1
    -- Persistent world-space crimson cleave arc trail
    if not e.slashArcs then e.slashArcs = {} end
    e.slashArcs[#e.slashArcs + 1] = {
      x = e.x, y = e.y, angle = aim, radius = 132, arcHalf = PI * 0.42, life = 24, maxLife = 24
    }
    local spd = 6.4
    world.enemyBullets[#world.enemyBullets + 1] = {
      x = e.x + cos(aim) * 28, y = e.y + sin(aim) * 28,
      vx = cos(aim) * spd, vy = sin(aim) * spd, angle = aim,
      radius = 11.5, dmg = floor(baseDmg * 0.32 + 0.5), life = 80,
      color = "#ff1744", kind = "BLOOD_CLAW", isBoss = true, bossId = 1, owner = e, knockback = 10.5
    }
    combat.addHitParticles(world, e.x + cos(aim) * 48, e.y + sin(aim) * 48, "#ff1744", 16)
    e.actionState = "RECOVERY"
    e.recoveryTimer = enr and 60 or 80
    e.isVulnerable = true

  elseif sk == "SWARM" then
    local n = enr and 12 or 8
    local span = enr and (PI * 0.70) or (PI * 0.55)
    for k = 0, n - 1 do
      local off = (k / max(1, n - 1) - 0.5) * span
      local a = aim + off
      local spd = 4.2 + abs(k - (n - 1) * 0.5) * 0.25
      world.enemyBullets[#world.enemyBullets + 1] = {
        x = e.x + cos(a) * 20, y = e.y + sin(a) * 20,
        vx = cos(a) * spd, vy = sin(a) * spd, angle = a,
        radius = 8.5, dmg = floor(baseDmg * 0.24 + 0.5), life = 180,
        color = "#ff1744", kind = "VAMPIRE_BAT", isBoss = true, bossId = 1, owner = e, knockback = 10.5
      }
    end
    if audioMod and audioMod.play then audioMod.play("shoot") end
    e.actionState = "CHASE"
    e.skillCooldown = enr and 40 or 65

  elseif sk == "SPIRAL_BARRAGE" then
    e.actionState = "CHANNELING_SPIRAL"
    e.spiralWavesLeft = enr and 8 or 6
    e.spiralInterval = enr and 4.5 or 6.0
    e.spiralWaveAcc = 0
    e.spiralAngle = aim

  elseif sk == "PINCER_SHOT" then
    e.isWingPrepping = false
    local count = enr and 8 or 6
    local dmg = floor(baseDmg * 0.23 + 0.5)
    local lx, ly, rx, ry = spawnFlankPincerVolley(world, e, aim, dmg, count)
    combat.addHitParticles(world, lx, ly, "#ff1744", 6)
    combat.addHitParticles(world, rx, ry, "#ff1744", 6)
    -- Combo 3: Phase 2 enraged fires a second converging flank salvo 16 frames later
    if enr then
      e.pincerSecondVolleyTimer = 16
      e.pincerSecondVolleyAim = aim
    end
    if audioMod and audioMod.play then audioMod.play("shoot") end
    e.actionState = "CHASE"
    e.skillCooldown = enr and 45 or 70

  elseif sk == "CRIMSON_CAGE" then
    e.isWingPrepping = false
    e.cageCooldown = 260
    e.crimsonCage = {
      x = player.x, y = player.y,
      radius = 190, minRadius = 128,
      life = 92, maxLife = 92,
      gapAngle = atan2(player.y - e.y, player.x - e.x),
      gapHalf = 0.64,
      rotSpeed = 0.012,
      batCount = 14,
      hitCd = 0,
    }
    combat.addHitParticles(world, player.x, player.y, "#ff1744", 16)
    -- Chain directly into a readable MIST_DASH crossing the cage
    e.currentSkill = "MIST_DASH"
    e.lastUsedSkill = "CRIMSON_CAGE"
    e.aimAngle = atan2(player.y - e.y, player.x - e.x)
    e.facing = (cos(e.aimAngle) >= 0) and 1 or -1
    e.actionState = "WINDUP"
    e.actionTimer = enr and 26 or 34
    e.mistWindupDuration = e.actionTimer
    e.mistWindupProgress = 0
    local dashSpd = (e.speed or 1.85) * (enr and 4.2 or 3.6)
    bossHazards.addTelegraph(world, {
      type = "MIST_DASH_LANE", x = e.x, y = e.y, angle = e.aimAngle,
      length = dashSpd * 28, width = e.radius * 1.8, timer = e.actionTimer, maxTimer = e.actionTimer,
      boss = e, followBoss = true
    })
    if audioMod and audioMod.play then
      audioMod.play("boss")
      audioMod.play("smoke_bomb", 0.48, SFX_WINDUP_SMOKE)
    end

  elseif sk == "MIST_DASH" then
    e.actionState = "MIST_DASH"
    e.mistState = "DASHING"
    e.isTargetable = false
    e.pushVx, e.pushVy = 0, 0
    e.mistAngle = aim
    e.facing = (cos(aim) >= 0) and 1 or -1
    e.mistDashesLeft = enr and 2 or 1
    e.mistDashDuration = 28
    e.actionTimer = 28
    e.mistDashProgress = 0
    e.mistWindupProgress = 0
    e.mistPauseProgress = 0
    e.mistBrakeProgress = 0
    e.mistParticleAcc = 0
    e.mistSpeedFrac = mistDashSpeedMult(0)
    e.dashHitDone = false
    if audioMod and audioMod.play then
      audioMod.play("smoke_bomb", 0.86, SFX_DASH_SMOKE)
      audioMod.play("warp", 0.78, enr and SFX_DASH_WARP_P2 or SFX_DASH_WARP_P1)
    end
    if cam and cam.triggerShake then cam.triggerShake(enr and 6.5 or 5.0) end
    if combat and combat.addHitParticles then
      combat.addHitParticles(world, e.x, e.y, "#16030a", 8)
      combat.addHitParticles(world, e.x, e.y, "#ff1744", 5)
    end
    emitIntroLightFlash(e.x, e.y, 175, 0.96, 0.14, 0.28, 0.62, 14)

  elseif sk == "TELEPORT" then
    e.actionState = "TELEPORTING"
    e.mistState = "DASHING"
    e.isTeleporting = true
    e.isTargetable = false
    e.pushVx, e.pushVy = 0, 0
    e.teleportOriginX = e.x
    e.teleportOriginY = e.y
    e.teleportTargetX = player.x
    e.teleportTargetY = player.y
    e.teleportMaxTimer = 50
    e.teleportResolveTimer = 50
    e.teleportSeed = floor(random() * 10000)
    bossHazards.addTelegraph(world, {
      type = "VAMPIRE_TELEPORT",
      x = player.x, y = player.y, originX = e.x, originY = e.y, seed = e.teleportSeed,
      radius = 72, timer = 50, maxTimer = 50,
      damage = floor(baseDmg * 0.70 + 0.5), boss = e, color = "#140610"
    })
    combat.addHitParticles(world, e.x, e.y, "#140610", 10)
    combat.addHitParticles(world, e.x, e.y, "#7a0a1e", 6)
    if audioMod and audioMod.play then audioMod.play("boss") end

  elseif sk == "BLOOD_BURST" then
    local geysers = enr and 4 or 3
    for k = 0, geysers - 1 do
      local ang = k * (TAU / geysers) + random() * 0.6
      local d = 60 + random() * 120
      bossHazards.addTelegraph(world, {
        type = "BLOOD_BURST_GEYSER",
        x = player.x + cos(ang) * d, y = player.y + sin(ang) * d,
        radius = 42, timer = 45, maxTimer = 45,
        damage = floor(baseDmg * 0.35 + 0.5), color = "#ff1744", boss = e
      })
    end
    if audioMod and audioMod.play then audioMod.play("acid") end
    e.actionState = "CHASE"
    e.skillCooldown = 80
  end
end

local function syncIntroEndPoseToChase(e, fc)
  e.floatBob = sin((fc or 0) * 0.08) * 4
  e.animLean = 0.11
  e.armSpread = 0.15
  e.isWingPrepping = false
  e.isCleaving = false
  e.cleaveProgress = 0
  e.cleaveSlashTimer = 0
  e.wingBurstTimer = 0
  e.summonFlashTimer = 0
  e.mistState = "IDLE"
  e.isTeleporting = false
  e.currentSkill = nil
  e.mistWindupProgress = 0
  e.mistDashProgress = 0
  e.mistPauseProgress = 0
  e.mistBrakeProgress = 0
  e.mistSpeedFrac = 0
  e.mistBrakeBurstTimer = 0
  e.mistParticleAcc = 0
  e.enrageTransitionDuration = 55
  e.enrageTransitionProgress = 0
  e.earPrevX = e.x or 0
  e.earPrevY = e.y or 0
  e.earPrevBob = e.floatBob or 0
  e.earPrevFacing = e.facing or 1
  e.earLagX = 0
  e.earLagY = 0
  e.earTipLagX = 0
  e.earTipLagY = 0
  e.earVelX = 0
  e.earVelY = 0
  e.earTipVelX = 0
  e.earTipVelY = 0
  e.earImpulseFlare = 0
end

function M.skipIntro(world, player, e, audioMod, _cam)
  if not e or e.dead or e.actionState ~= "SPAWN_INTRO" then return false end
  local alreadyPools = not not e.introBeatBloodPools
  e.introBeatBell = true
  e.introBeatSwarm = true
  e.introBeatCocoon = true
  e.introBeatEyes = true
  e.introBeatHeart = true
  e.introBeatTitle = true
  e.introBeatWings = true
  e.introBeatScythe = true
  e.introBeatScytheSlash = true
  e.introBeatRoar = true
  e.introBeatBloodPools = true
  e.hasRoared = true
  e.hasTriggeredTitle = true

  if not alreadyPools and environment and environment.addBloodSplat then
    local ex = e.x or 0
    local mirrorY = (e.y or 0) + vampireLordIntro.MIRROR_Y
    for i = 1, #M.INTRO_BLOOD_POOLS do
      local pool = M.INTRO_BLOOD_POOLS[i]
      INTRO_BLOOD_OPTS.scale = pool.scale
      INTRO_BLOOD_OPTS.archetype = pool.arch
      INTRO_BLOOD_OPTS.angle = pool.angle
      INTRO_BLOOD_OPTS.jitter = pool.jitter
      environment.addBloodSplat(ex + pool.dx, mirrorY + pool.dy, nil, e, INTRO_BLOOD_OPTS)
    end
  end

  if environment and environment.setTransitionProgress then
    environment.setTransitionProgress(1.0, world and world.frameCount or 0)
  end

  e.introTimer = 0
  e.titleTimer = 0
  e.introAct = 5
  syncIntroEndPoseToChase(e, world and world.frameCount or 0)
  e.actionState = "CHASE"
  e.isTargetable = true
  e.isVulnerable = false
  e.skillCooldown = 50

  if player then
    player.iFrames = max(player.iFrames or 0, 75)
    player.bossIFrames = max(player.bossIFrames or 0, 75)
  end
  if audioMod and audioMod.play then
    audioMod.play("blood_ready", 0.65, SFX_INTRO_CHASE_LOCK)
  end
  return true
end

function M.cleanupEntities(world, e, combat)
  if not e then return end
  e.crimsonCage = nil
  e.slashArcs = {}
  e.afterimages = {}
  e.afterImages = e.afterimages
  e.pincerSecondVolleyTimer = 0
  e.mistBrakeSecondWave = 0
  if world and world.bossTelegraphs then
    for j = #world.bossTelegraphs, 1, -1 do
      local t = world.bossTelegraphs[j]
      if t and t.boss == e then
        table.remove(world.bossTelegraphs, j)
      end
    end
  end
  if world and world.enemyBullets then
    for j = #world.enemyBullets, 1, -1 do
      local eb = world.enemyBullets[j]
      if eb and (eb.owner == e or (eb.isBoss and eb.bossId == 1)) then
        table.remove(world.enemyBullets, j)
      end
    end
  end
  local enemies = world and world.enemies
  if not enemies then return end
  for j = 1, #enemies do
    local m = enemies[j]
    if m and m ~= e and not m.dead and m.baseType == "VAMPIRE_GARGOYLE" then
      m.hp = 0
      m.dead = true
      m.deathProcessed = true
      enemyDeaths.addDyingEnemy(world, m, 0)
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, m.x, m.y, "#ff1744", 6)
      end
    end
  end
end

function M.update(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if not e or e.dead then return end

  -- 0. DEATH_COLLAPSE (300f / 5.0s: 4 acts -> collapse, bat cloud, 360 scatter, night fade -> DEAD)
  if (e.hp or 0) <= 0 and e.actionState ~= "DEATH_COLLAPSE" then
    e.hp = 0
    e.actionState = "DEATH_COLLAPSE"
    e.deathMaxTimer = M.CONFIG.deathDuration or 300
    e.deathTimer = e.deathMaxTimer
    e.deathProgress = 0
    e.defeatProgress = 0
    e.deathAct = 1
    e.deathSeed = floor(random() * 10000)
    e.deathBeatCloud = false
    e.deathBeatScatter = false
    e.deathBeatFade = false
    e.deathPoolsLaid = false
    e.deathParticleAcc = 0
    e.isTargetable = false
    e.isVulnerable = false
    e.isTeleporting = false
    e.mistState = "IDLE"
    e.titleTimer = 0
    e.isCleaving = false
    e.cleaveProgress = 0
    e.isWingPrepping = false
    e.pushVx = 0
    e.pushVy = 0
    e.damageMitigation = 0
    M.cleanupEntities(world, e, combat)
    if player then
      player.iFrames = max(player.iFrames or 0, 90)
      player.bossIFrames = max(player.bossIFrames or 0, 90)
    end
    if audioMod and audioMod.play then
      audioMod.play("shatter", 0.90, SFX_DEATH_SHATTER)
      audioMod.play("vamp_sovereign_roar", 0.94, SFX_DEATH_ROAR)
    end
    if cam and cam.triggerShake then cam.triggerShake(14) end
    if combat and combat.addHitParticles then
      combat.addHitParticles(world, e.x, e.y, "#ff1744", 12)
      combat.addHitParticles(world, e.x, e.y, "#140208", 10)
    end
    emitIntroLightFlash(e.x, e.y, 260, 1.0, 0.16, 0.30, 0.85, 22)
    return
  elseif e.actionState == "DEATH_COLLAPSE" then
    e.isTargetable = false
    e.isVulnerable = false
    if player then
      player.iFrames = max(player.iFrames or 0, 45)
      player.bossIFrames = max(player.bossIFrames or 0, 45)
    end
    e.deathTimer = max(0, (e.deathTimer or 300) - dt60)
    local maxT = max(1, e.deathMaxTimer or 300)
    local p = clamp01(1 - (e.deathTimer / maxT))
    e.deathProgress = p
    e.defeatProgress = p
    if p < 0.20 then
      e.deathAct = 1
      if cam and cam.triggerShake then cam.triggerShake(1.6 + 2.4 * (p / 0.20)) end
      e.deathParticleAcc = (e.deathParticleAcc or 0) + dt60
      if e.deathParticleAcc >= 6 then
        e.deathParticleAcc = e.deathParticleAcc - 6
        if combat and combat.addHitParticles then
          combat.addHitParticles(world, e.x + (random() - 0.5) * 44, e.y + (random() - 0.5) * 38, "#140208", 1)
          combat.addHitParticles(world, e.x + (random() - 0.5) * 44, e.y + (random() - 0.5) * 38, "#ff1744", 1)
        end
      end
    elseif p < 0.45 then
      e.deathAct = 2
    elseif p < 0.85 then
      e.deathAct = 3
    else
      e.deathAct = 4
    end

    if p >= 0.20 and not e.deathBeatCloud then
      e.deathBeatCloud = true
      if audioMod and audioMod.play then
        audioMod.play("vamp_bat_swarm", 0.94, SFX_DEATH_CLOUD)
        audioMod.play("smoke_bomb", 0.72, SFX_DEATH_SMOKE)
      end
      if cam and cam.triggerShake then cam.triggerShake(10) end
      emitIntroLightFlash(e.x, e.y, 210, 0.86, 0.08, 0.22, 0.65, 18)
    end
    if p >= 0.45 and not e.deathBeatScatter then
      e.deathBeatScatter = true
      if not e.deathPoolsLaid and environment and environment.addBloodSplat then
        local by = e.y + 14
        INTRO_BLOOD_OPTS.radius = 28
        INTRO_BLOOD_OPTS.scale = 1.00
        INTRO_BLOOD_OPTS.archetype = 0
        INTRO_BLOOD_OPTS.angle = 0.2
        INTRO_BLOOD_OPTS.jitter = 5
        environment.addBloodSplat(e.x, by, nil, e, INTRO_BLOOD_OPTS)
        INTRO_BLOOD_OPTS.radius = 24
        INTRO_BLOOD_OPTS.scale = 0.78
        INTRO_BLOOD_OPTS.archetype = 1
        INTRO_BLOOD_OPTS.angle = 1.15
        INTRO_BLOOD_OPTS.jitter = 8
        environment.addBloodSplat(e.x + 28, by + 10, nil, e, INTRO_BLOOD_OPTS)
        INTRO_BLOOD_OPTS.radius = 22
        INTRO_BLOOD_OPTS.scale = 0.74
        INTRO_BLOOD_OPTS.archetype = 0
        INTRO_BLOOD_OPTS.angle = -0.75
        INTRO_BLOOD_OPTS.jitter = 8
        environment.addBloodSplat(e.x - 26, by + 8, nil, e, INTRO_BLOOD_OPTS)
        INTRO_BLOOD_OPTS.radius = 26
        e.deathPoolsLaid = true
      end
      if audioMod and audioMod.play then
        audioMod.play("vamp_bat_swarm", 0.98, SFX_DEATH_SCATTER)
        audioMod.play("vamp_blood_seal", 0.70, SFX_DEATH_SEAL)
      end
      if cam and cam.triggerShake then cam.triggerShake(15) end
      emitIntroLightFlash(e.x, e.y, 280, 0.96, 0.14, 0.28, 0.78, 20)
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = e.x, y = e.y, radius = 20, maxRadius = 290, speed = 7.5,
          damage = 0, knockback = 0, color = "#a80d29", colorRgb = "168, 13, 41",
          aspectY = 0.56, visualHidden = true,
        })
      end
    end
    if p >= 0.85 and not e.deathBeatFade then
      e.deathBeatFade = true
    end

    if e.deathTimer <= 0 then
      e.deathProgress = 1.0
      e.defeatProgress = 1.0
      e.actionState = "DEAD"
      e.dead = true
      M.cleanupEntities(world, e, combat)
    end
    return
  end

  e.floatBob = sin((world.frameCount or 0) * 0.08) * 4
  updateEarPhysics(e, dt60)
  if (e.titleTimer or 0) > 0 then e.titleTimer = max(0, e.titleTimer - dt60) end
  if (e.repulsionCooldown or 0) > 0 then e.repulsionCooldown = max(0, e.repulsionCooldown - dt60) end
  if (e.cageCooldown or 0) > 0 then e.cageCooldown = max(0, e.cageCooldown - dt60) end
  if (e.summonFlashTimer or 0) > 0 then e.summonFlashTimer = max(0, e.summonFlashTimer - dt60) end
  if (e.wingBurstTimer or 0) > 0 then e.wingBurstTimer = max(0, e.wingBurstTimer - dt60) end
  if (e.mistBrakeBurstTimer or 0) > 0 then e.mistBrakeBurstTimer = max(0, e.mistBrakeBurstTimer - dt60) end
  if (e.cleaveSlashTimer or 0) > 0 then
    e.cleaveSlashTimer = max(0, e.cleaveSlashTimer - dt60)
    e.cleaveProgress = max(0, e.cleaveSlashTimer / 22)
    if e.cleaveSlashTimer <= 0 then
      e.isCleaving = false
      e.cleaveProgress = 0
    end
  end

  -- Tick persistent cleave slash arcs
  if e.slashArcs then
    for i = #e.slashArcs, 1, -1 do
      e.slashArcs[i].life = (e.slashArcs[i].life or 0) - dt60
      if e.slashArcs[i].life <= 0 then table.remove(e.slashArcs, i) end
    end
  end

  -- Tick second pincer salvo (Phase 2 enraged combo)
  if (e.pincerSecondVolleyTimer or 0) > 0 then
    e.pincerSecondVolleyTimer = e.pincerSecondVolleyTimer - dt60
    if e.pincerSecondVolleyTimer <= 0 then
      local dmg = floor((e.dmg or M.CONFIG.damage) * 0.23 + 0.5)
      spawnFlankPincerVolley(world, e, e.pincerSecondVolleyAim or atan2(player.y - e.y, player.x - e.x), dmg, 8)
      if audioMod and audioMod.play then audioMod.play("shoot") end
    end
  end

  -- Tick MIST_BRAKE staggered alternating dagger fan (Phase 2 combo)
  if (e.mistBrakeSecondWave or 0) > 0 then
    e.mistBrakeSecondWave = e.mistBrakeSecondWave - dt60
    if e.mistBrakeSecondWave <= 0 then
      local count = 12
      local dmg = floor((e.dmg or M.CONFIG.damage) * 0.24 + 0.5)
      local off = (PI / count)
      for k = 0, count - 1 do
        local a = k * (TAU / count) + off
        world.enemyBullets[#world.enemyBullets + 1] = {
          x = e.x, y = e.y, vx = cos(a) * 4.5, vy = sin(a) * 4.5, angle = a,
          radius = 7.0, dmg = dmg, life = 110, color = "#ff4757", kind = "BLOOD_DAGGER", isBoss = true, bossId = 1, owner = e, knockback = 10.5
        }
      end
      if audioMod and audioMod.play then
        audioMod.play("shoot")
        audioMod.play("parry_slice", 0.72, SFX_WAVE2_SLICE)
      end
      emitIntroLightFlash(e.x, e.y, 175, 1.00, 0.72, 0.24, 0.56, 12)
    end
  end

  -- Tick active Crimson Bat Cage
  if e.crimsonCage then
    local cage = e.crimsonCage
    cage.life = (cage.life or 0) - dt60
    cage.gapAngle = (cage.gapAngle or 0) + (cage.rotSpeed or 0.012) * dt60
    if (cage.hitCd or 0) > 0 then cage.hitCd = max(0, cage.hitCd - dt60) end
    local prog = 1 - max(0, cage.life / max(1, cage.maxLife or 92))
    cage.radius = 190 + (cage.minRadius - 190) * prog
    local cdx, cdy = player.x - cage.x, player.y - cage.y
    local cDist = sqrt(cdx * cdx + cdy * cdy)
    if cage.hitCd <= 0 and abs(cDist - cage.radius) < 16 then
      local pAng = atan2(cdy, cdx)
      local diff = (pAng - cage.gapAngle + PI) % TAU - PI
      if abs(diff) > (cage.gapHalf or 0.64) then
        cage.hitCd = 24
        bossHazards.applyHazardDamage(world, player, floor((e.dmg or M.CONFIG.damage) * 0.28 + 0.5), {
          source = "CRIMSON_CAGE", attacker = { x = cage.x, y = cage.y }, bossIFrames = 20, knockback = 15, audioMod = audioMod, cam = cam
        }, combat)
      end
    end
    if cage.life <= 0 then
      combat.addHitParticles(world, cage.x, cage.y, "#ff1744", 12)
      e.crimsonCage = nil
    end
  end

  -- Smooth torso lean & arm spread animation targets
  local targetLean = 0
  local targetSpread = 0
  if e.actionState == "CHASE" then
    targetLean = 0.11
    targetSpread = 0.15
  elseif e.actionState == "WINDUP" then
    if e.currentSkill == "CLEAVE" then targetLean = -0.22; targetSpread = 0.45
    elseif e.currentSkill == "REPULSION" then targetLean = -0.10; targetSpread = -0.55
    elseif e.currentSkill == "MIST_DASH" then targetLean = -0.20; targetSpread = -0.45
    else targetLean = -0.14; targetSpread = 0.95 end
  elseif e.actionState == "MIST_DASH_PAUSE" then
    targetLean = 0.16
    targetSpread = -0.25
  elseif e.actionState == "MIST_BRAKE" then
    if (e.mistBrakeProgress or 0) < 0.65 then
      targetLean = 0.24
      targetSpread = -0.35
    else
      targetLean = -0.14
      targetSpread = 0.95
    end
  elseif e.actionState == "RECOVERY" then
    targetLean = e.isCleaving and 0.24 or 0.18
    targetSpread = e.isCleaving and 0.35 or -0.35
  elseif e.actionState == "CHANNELING_SPIRAL" then
    targetLean = -0.08
    targetSpread = 0.90
  elseif e.actionState == "ENRAGE_TRANSITION" then
    local etp = e.enrageTransitionProgress or 0
    targetLean = -0.14 * (1 - etp)
    targetSpread = 0.85 * sin(clamp01(etp / 0.78) * PI)
  end
  e.animLean = (e.animLean or 0) + (targetLean - (e.animLean or 0)) * min(1, 0.16 * dt60)
  e.armSpread = (e.armSpread or 0) + (targetSpread - (e.armSpread or 0)) * min(1, 0.18 * dt60)

  -- Exclusive Boss 1 Gargoyle Summoning (< 50% HP: 300f / 5s for gargoyles 1-3, tripled to 900f / 15s starting once the 3rd gargoyle is born; cycling 5 skins, cap 5)
  if e.actionState ~= "SPAWN_INTRO" and (e.hp / max(1, e.maxHp)) <= 0.50 then
    if not e.gargoyleSummonUnlocked then
      e.gargoyleSummonUnlocked = true
      e.gargoyleSummonTimer = 60
    end
    e.gargoyleSummonTimer = (e.gargoyleSummonTimer or 300) - dt60
    if e.gargoyleSummonTimer <= 0 then
      if countLiveVampireGargoyles(world) < 5 then
        local spawner = require("src.entities.spawner")
        e.gargoyleSpawnSeq = (e.gargoyleSpawnSeq or 0) + 1
        local variant = ((e.gargoyleSpawnSeq - 1) % 5) + 1
        local flankAng = atan2(player.y - e.y, player.x - e.x) + ((e.gargoyleSpawnSeq % 2 == 0) and 1.2 or -1.2)
        local sx = e.x + cos(flankAng) * 125
        local sy = e.y + sin(flankAng) * 125
        spawner.spawnEnemy(world, { ENEMIES = {} }, "VAMPIRE_GARGOYLE", sx, sy, {
          variant = variant, emergeTimer = 42, emergeDuration = 42
        })
        if world.grid and world.grid.rebuild then world.grid:rebuild(world.enemies) end
        e.summonFlashTimer = 24
        combat.addHitParticles(world, sx, sy, "#ff1744", 14)
        combat.addHitParticles(world, e.x, e.y - 18, "#ff4757", 8)
        if audioMod and audioMod.play then audioMod.play("warp") end
      end
      local nextInterval = ((e.gargoyleSpawnSeq or 0) >= 3) and 900 or 300
      e.gargoyleSummonTimer = nextInterval
    end
  end

  -- Tick afterimages
  if not e.afterimages then e.afterimages = {} end
  e.afterImages = e.afterimages
  for i = #e.afterimages, 1, -1 do
    e.afterimages[i].life = e.afterimages[i].life - dt60
    if e.afterimages[i].life <= 0 then table.remove(e.afterimages, i) end
  end

  -- Phase 2 Enrage check (< 45% HP after phase cinematic)
  if e.actionState ~= "SPAWN_INTRO" and not e.hasEnraged and (e.hp / max(1, e.maxHp)) < 0.45 and bossPhaseCinematic.isBossPhaseReady(e, 2) then
    e.hasEnraged = true
    e.isEnraged = true
    e.speed = M.CONFIG.speed * 1.28
    e.actionState = "ENRAGE_TRANSITION"
    e.actionTimer = 55
    e.enrageTransitionDuration = 55
    e.enrageTransitionProgress = 0
    e.earImpulseFlare = 0.30
    e.earVelY = (e.earVelY or 0) - 0.16
    e.mistState = "IDLE"
    e.mistWindupProgress = 0
    e.mistDashProgress = 0
    e.mistPauseProgress = 0
    e.mistBrakeProgress = 0
    e.mistSpeedFrac = 0
    e.mistBrakeBurstTimer = 0
    e.mistParticleAcc = 0
    e.isTeleporting = false
    e.isWingPrepping = false
    e.isVulnerable = false
    e.isTargetable = true
    bossHazards.addShockwave(world, {
      x = e.x, y = e.y, radius = 16, maxRadius = 240, speed = 5.5,
      damage = floor((e.dmg or M.CONFIG.damage) * 0.35 + 0.5), knockback = 36, color = "#e74c3c"
    })
    combat.addHitParticles(world, e.x, e.y, "#e74c3c", 22)
    if cam and cam.triggerShake then cam.triggerShake(16) end
    if audioMod and audioMod.play then audioMod.play("boss") end
    return
  end

  local dx = player.x - e.x
  local dy = player.y - e.y
  local dist = max(1, sqrt(dx * dx + dy * dy))

  if e.isEnraged and e.actionState ~= "SPAWN_INTRO" then
    e.fxAcc = (e.fxAcc or 0) + dt60
    if e.fxAcc >= 4 then
      e.fxAcc = e.fxAcc - 4
      combat.addHitParticles(world, e.x + (random() - 0.5) * 44, e.y + (random() - 0.5) * 44, "#e74c3c", 1)
    end
  end

  local st = e.actionState
  if st == "SPAWN_INTRO" then
    e.isTargetable = false
    e.introTimer = max(0, (e.introTimer or 0) - dt60)
    local introMax = max(1, e.introDuration or M.CONFIG.introDuration)
    local p = clamp01(1 - (e.introTimer / introMax))
    local ex, ey = e.x or 0, e.y or 0
    local mirrorY = ey + vampireLordIntro.MIRROR_Y
    local hasAudio = (audioMod ~= nil and audioMod.play ~= nil)
    local hasParticles = (combat ~= nil and combat.addHitParticles ~= nil)

    if p < 0.18 then
      e.introAct = 1
    elseif p < 0.38 then
      e.introAct = 2
    elseif p < 0.56 then
      e.introAct = 3
    elseif p < 0.78 then
      e.introAct = 4
    else
      e.introAct = 5
    end

    -- Beat 1 (0.00): Sino fúnebre & abertura das veias arteriais no espelho
    if not e.introBeatBell then
      e.introBeatBell = true
      if hasAudio then
        audioMod.play("vamp_blood_seal", 0.95, SFX_INTRO_SEAL)
        audioMod.play("bell_toll", 0.78, SFX_INTRO_BELL)
      end
      if cam and cam.triggerShake then cam.triggerShake(3.5) end
      if hasParticles then
        combat.addHitParticles(world, ex, mirrorY, "#4a0413", 6)
        combat.addHitParticles(world, ex, mirrorY, "#a80d29", 4)
      end
      emitIntroLightFlash(ex, mirrorY, 115, 0.78, 0.06, 0.18, 0.44, 16)
    end

    -- Continuous Act 1 vein tremor & mist droplets
    if p < 0.18 then
      if cam and cam.triggerShake then cam.triggerShake(1.0 + 1.8 * (p / 0.18)) end
      e.introParticleAcc = (e.introParticleAcc or 0) + dt60
      if e.introParticleAcc >= 8 then
        e.introParticleAcc = e.introParticleAcc - 8
        if hasParticles then
          local sx = ex + (random() - 0.5) * 2 * (24 + 72 * (p / 0.18))
          combat.addHitParticles(world, sx, mirrorY, "#4a0413", 1)
          combat.addHitParticles(world, sx, mirrorY, "#a80d29", 1)
        end
      end
    end

    -- Beat 2 (0.12): Enxame de 18 morcegos emerge das sombras distantes
    if p >= 0.12 and not e.introBeatSwarm then
      e.introBeatSwarm = true
      if hasAudio then
        audioMod.play("vamp_bat_swarm", 0.84, SFX_INTRO_SWARM)
      end
      if cam and cam.triggerShake then cam.triggerShake(2.8) end
      if hasParticles then
        combat.addHitParticles(world, ex, mirrorY - 12, "#1a030a", 8)
        combat.addHitParticles(world, ex, mirrorY - 12, "#7a0a20", 4)
      end
    end

    -- Beat 3 (0.22): Casulo draculiano irrompe pelo menisco do espelho
    if p >= 0.22 and not e.introBeatCocoon then
      e.introBeatCocoon = true
      if hasAudio then
        audioMod.play("vamp_blood_seal", 0.80, SFX_INTRO_COCOON_SEAL)
        audioMod.play("blood_ready", 0.64, SFX_INTRO_COCOON_BLOOD)
      end
      if cam and cam.triggerShake then cam.triggerShake(4.8) end
      if hasParticles then
        combat.addHitParticles(world, ex, mirrorY, "#7a0a20", 8)
        combat.addHitParticles(world, ex, mirrorY, "#ff1744", 5)
      end
      emitIntroLightFlash(ex, mirrorY - 8, 145, 0.92, 0.12, 0.26, 0.52, 16)
    end

    -- Continuous mirror rim crimson droplets during cocoon rise (0.22 -> 0.60)
    if p >= 0.22 and p < 0.60 then
      e.introParticleAcc = (e.introParticleAcc or 0) + dt60
      if e.introParticleAcc >= 7 then
        e.introParticleAcc = e.introParticleAcc - 7
        if hasParticles then
          local sx = ex + (random() - 0.5) * 112
          combat.addHitParticles(world, sx, mirrorY, "#a80d29", 1)
          combat.addHitParticles(world, sx, mirrorY, "#ff1744", 1)
        end
      end
    end

    -- Beat 4 (0.405): Ignição ocular carmesim com brilhos 4 pontas
    if p >= 0.405 and not e.introBeatEyes then
      e.introBeatEyes = true
      if hasAudio then
        audioMod.play("retaliation_clang", 0.76, SFX_INTRO_EYES)
      end
      if cam and cam.triggerShake then cam.triggerShake(5.5) end
      if hasParticles then
        combat.addHitParticles(world, ex, ey - 10, "#ff1744", 7)
        combat.addHitParticles(world, ex, ey - 10, "#f1c40f", 4)
      end
      emitIntroLightFlash(ex, ey - 10, 165, 1.00, 0.18, 0.34, 0.72, 18)
    end

    -- Beat 5 (0.465): Relicário do Coração Lub-Dub
    if p >= 0.465 and not e.introBeatHeart then
      e.introBeatHeart = true
      if hasAudio then
        audioMod.play("death_heartbeat", 0.96, SFX_INTRO_HEART)
        audioMod.play("blood_ready", 0.74, SFX_INTRO_HEART_BLOOD)
      end
      if cam and cam.triggerShake then cam.triggerShake(7.5) end
      if hasParticles then
        combat.addHitParticles(world, ex, ey - 2, "#ff1744", 10)
        combat.addHitParticles(world, ex, ey - 2, "#f1c40f", 5)
      end
      emitIntroLightFlash(ex, ey - 2, 195, 1.00, 0.14, 0.28, 0.76, 18)
    end

    -- Beat 6 (0.50): Banner aristocrático sincronizado exatamente com o frame 360 (180f)
    if p >= 0.50 and not e.introBeatTitle then
      e.introBeatTitle = true
      e.hasTriggeredTitle = true
      e.titleTimer = e.titleMaxTimer or 180
      if hasAudio then
        audioMod.play("bell_toll", 0.60, SFX_INTRO_TITLE_BELL)
      end
    end

    -- Beat 7 (0.60): Saída do stencil, abertura da capa e explosão das asas
    if p >= 0.60 and not e.introBeatWings then
      e.introBeatWings = true
      if hasAudio then
        audioMod.play("vamp_bat_swarm", 0.94, SFX_INTRO_WINGS_SWARM)
        audioMod.play("smoke_bomb", 0.58, SFX_INTRO_WINGS_SMOKE)
      end
      if cam and cam.triggerShake then cam.triggerShake(10.5) end
      if hasParticles then
        combat.addHitParticles(world, ex, ey - 6, "#ff1744", 12)
        combat.addHitParticles(world, ex, ey - 6, "#1a030a", 8)
        combat.addHitParticles(world, ex, ey - 6, "#f1c40f", 4)
      end
      emitIntroLightFlash(ex, ey - 6, 235, 1.00, 0.16, 0.30, 0.74, 20)
    end

    -- Continuous scythe condensation sparks (0.68 -> 0.78)
    if p >= 0.68 and p < 0.78 then
      e.introParticleAcc = (e.introParticleAcc or 0) + dt60
      if e.introParticleAcc >= 6 then
        e.introParticleAcc = e.introParticleAcc - 6
        if hasParticles then
          local sxSide = (e.facing == -1) and -34 or 34
          local frac = random()
          local sx = ex + sxSide * (0.65 + 0.35 * frac)
          local sy = mirrorY + (ey - mirrorY) * frac
          combat.addHitParticles(world, sx, sy, "#ff1744", 1)
          combat.addHitParticles(world, sx, sy, "#f1c40f", 1)
        end
      end
    end

    -- Beat 8 (0.69): Condensação cristalina da Foice de Sangue
    if p >= 0.69 and not e.introBeatScythe then
      e.introBeatScythe = true
      local sxScythe = ex + ((e.facing == -1) and -44 or 44)
      if hasAudio then
        audioMod.play("vamp_scythe_draw", 0.92, SFX_INTRO_SCYTHE_DRAW)
        audioMod.play("shatter", 0.50, SFX_INTRO_SCYTHE_SHATTER)
      end
      if cam and cam.triggerShake then cam.triggerShake(6.5) end
      if hasParticles then
        combat.addHitParticles(world, sxScythe, ey, "#ff1744", 10)
        combat.addHitParticles(world, sxScythe, ey, "#ffd6de", 5)
      end
      emitIntroLightFlash(sxScythe, ey, 165, 1.00, 0.24, 0.40, 0.66, 16)
    end

    -- Sub-beat 8b (0.722): Ápice do floreio/corte da Foice de Sangue (sem alterar os 10 beats/SFX principais)
    if p >= 0.722 and not e.introBeatScytheSlash then
      e.introBeatScytheSlash = true
      local side = (e.facing == -1) and -1 or 1
      if hasAudio then
        audioMod.play("parry_slice", 0.86, SFX_INTRO_SCYTHE_SLASH)
      end
      if cam and cam.triggerShake then cam.triggerShake(7.8) end
      if hasParticles then
        combat.addHitParticles(world, ex + side * 64, ey - 10, "#ff1744", 12)
        combat.addHitParticles(world, ex + side * 64, ey - 10, "#f1c40f", 5)
        combat.addHitParticles(world, ex + side * 64, ey - 10, "#ffd6de", 4)
      end
      emitIntroLightFlash(ex + side * 56, ey - 12, 185, 1.00, 0.22, 0.34, 0.72, 14)
    end

    -- Beat 9 (0.85): Rugido predatório, onda isométrica e dispersão dos 18 morcegos
    if p >= 0.85 and not e.introBeatRoar then
      e.introBeatRoar = true
      e.hasRoared = true
      if hasAudio then
        audioMod.play("vamp_sovereign_roar", 1.00, SFX_INTRO_ROAR)
        audioMod.play("shatter", 0.68, SFX_INTRO_ROAR_SHATTER)
      end
      if cam and cam.triggerShake then cam.triggerShake(20) end
      emitIntroLightFlash(ex, ey, 330, 1.00, 0.18, 0.34, 0.92, 26)
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = ex, y = mirrorY, radius = 24, maxRadius = 310, speed = 8.8, damage = 0, knockback = 24,
          color = "#ff1744", colorRgb = "255, 23, 68",
          aspectY = vampireLordIntro.MIRROR_ASPECT_Y, thickness = 3.8,
          visualHidden = true,
        })
      end
      if hasParticles then
        combat.addHitParticles(world, ex, ey, "#ff1744", 22)
        combat.addHitParticles(world, ex, mirrorY, "#f1c40f", 8)
        combat.addHitParticles(world, ex, mirrorY, "#4a0413", 10)
      end
    end

    -- Beat 10 (0.91): 5 poças arteriais deixadas pela drenagem do espelho
    if p >= 0.91 and not e.introBeatBloodPools then
      e.introBeatBloodPools = true
      if environment and environment.addBloodSplat then
        for i = 1, #M.INTRO_BLOOD_POOLS do
          local pool = M.INTRO_BLOOD_POOLS[i]
          INTRO_BLOOD_OPTS.scale = pool.scale
          INTRO_BLOOD_OPTS.archetype = pool.arch
          INTRO_BLOOD_OPTS.angle = pool.angle
          INTRO_BLOOD_OPTS.jitter = pool.jitter
          environment.addBloodSplat(ex + pool.dx, mirrorY + pool.dy, nil, e, INTRO_BLOOD_OPTS)
        end
      end
    end

    if e.introTimer <= 0 then
      syncIntroEndPoseToChase(e, world and world.frameCount or 0)
      e.actionState = "CHASE"
      e.isTargetable = true
      e.isVulnerable = false
      e.skillCooldown = 40
      if hasAudio then audioMod.play("blood_ready", 0.68, SFX_INTRO_CHASE_LOCK) end
      if cam and cam.triggerShake then cam.triggerShake(6) end
    end
    return

  elseif st == "ENRAGE_TRANSITION" then
    e.actionTimer = e.actionTimer - dt60
    e.enrageTransitionProgress = clamp01(1 - max(0, e.actionTimer) / max(1, e.enrageTransitionDuration or 55))
    if cam and cam.triggerShake then cam.triggerShake(2.2) end
    if e.actionTimer <= 0 then
      e.enrageTransitionProgress = 0
      e.actionState = "CHASE"
      e.skillCooldown = 25
    end
    return

  elseif st == "WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    if e.currentSkill == "CLEAVE" then
      local cleaveMax = e.isEnraged and 52 or 68
      e.cleaveProgress = min(1.0, max(0, 1 - (e.actionTimer / cleaveMax)))
    elseif e.currentSkill == "MIST_DASH" then
      local mwDur = max(1, e.mistWindupDuration or (e.isEnraged and 22 or 32))
      e.mistWindupProgress = clamp01(1 - max(0, e.actionTimer or 0) / mwDur)
    end
    if e.actionTimer <= 0 then
      executePreparedSkill(world, player, e, combat, bossHazards, audioMod, cam)
    end
    return

  elseif st == "RECOVERY" then
    e.isVulnerable = true
    e.isTargetable = true
    e.recoveryTimer = e.recoveryTimer - dt60
    if dist <= 140 then
      e.meleeContactTimer = (e.meleeContactTimer or 0) + dt60
    else
      e.meleeContactTimer = max(0, (e.meleeContactTimer or 0) - 2 * dt60)
    end
    if e.recoveryTimer <= 0 then
      e.isVulnerable = false
      e.actionState = "CHASE"
      e.skillCooldown = e.isEnraged and 40 or 65
    end
    return

  elseif st == "MIST_DASH" then
    e.mistState = "DASHING"
    e.isTargetable = false
    local dashSpd = (e.speed or 1.85) * (e.isEnraged and 4.2 or 3.6)
    local dur = max(1, e.mistDashDuration or 28)
    local pBefore = clamp01(1 - max(0, e.actionTimer or 0) / dur)
    local pAfter = clamp01(1 - max(0, (e.actionTimer or 0) - dt60) / dur)
    local pMid = (pBefore + pAfter) * 0.5
    local speedMult = mistDashSpeedMult(pMid)
    e.mistSpeedFrac = speedMult
    local mAng = e.mistAngle or 0
    e.x = e.x + cos(mAng) * (dashSpd * speedMult) * dt60
    e.y = e.y + sin(mAng) * (dashSpd * speedMult) * dt60
    e.actionTimer = e.actionTimer - dt60
    e.mistDashProgress = clamp01(1 - max(0, e.actionTimer) / dur)
    e.mistParticleAcc = (e.mistParticleAcc or 0) + dt60
    if e.mistParticleAcc >= 3 then
      e.mistParticleAcc = e.mistParticleAcc - 3
      if combat and combat.addHitParticles then
        local perpX, perpY = -sin(mAng), cos(mAng)
        local lat = (random() - 0.5) * 28
        combat.addHitParticles(world, e.x + perpX * lat, e.y + perpY * lat, "#140208", 1)
        combat.addHitParticles(world, e.x - perpX * lat * 0.6, e.y - perpY * lat * 0.6, e.isEnraged and "#ff4757" or "#a80d29", 1)
      end
    end
    e.afterimageAcc = (e.afterimageAcc or 0) + dt60
    if e.afterimageAcc >= 2 then
      e.afterimageAcc = e.afterimageAcc - 2
      e.afterimages[#e.afterimages + 1] = {
        x = e.x, y = e.y, facing = e.facing or 1,
        angle = mAng, speedFrac = speedMult, isEnraged = not not e.isEnraged,
        life = 16, maxLife = 16,
      }
    end
    if not e.dashHitDone and dist < (player.radius or 14) + e.radius * 0.75 and (player.iFrames or 0) <= 0 then
      e.dashHitDone = true
      bossHazards.applyHazardDamage(world, player, floor((e.dmg or M.CONFIG.damage) * 0.6 + 0.5), {
        source = "VAMPIRE_MIST_DASH", attacker = e, iFrames = 25, bossIFrames = 25, knockback = 24, audioMod = audioMod, cam = cam
      }, combat)
    end
    if e.actionTimer <= 0 then
      e.mistDashesLeft = (e.mistDashesLeft or 1) - 1
      if e.mistDashesLeft > 0 then
        e.actionState = "MIST_DASH_PAUSE"
        e.mistState = "PIVOT"
        e.isTargetable = false
        e.mistPauseDuration = 16
        e.actionTimer = 16
        e.mistPauseProgress = 0
        e.aimAngle = atan2(player.y - e.y, player.x - e.x)
        e.facing = (cos(e.aimAngle) >= 0) and 1 or -1
        bossHazards.addTelegraph(world, {
          type = "MIST_DASH_LANE", x = e.x, y = e.y, angle = e.aimAngle,
          length = dashSpd * 26, width = e.radius * 1.8, timer = 16, maxTimer = 16,
          boss = e, followBoss = true
        })
        if audioMod and audioMod.play then
          audioMod.play("forcefield", 0.68, SFX_PIVOT_FORCE)
          audioMod.play("warp", 0.54, SFX_PIVOT_WARP)
        end
        if cam and cam.triggerShake then cam.triggerShake(4.0) end
        if combat and combat.addHitParticles then
          combat.addHitParticles(world, e.x, e.y, "#4a0413", 6)
          combat.addHitParticles(world, e.x, e.y, "#ff4757", 4)
        end
        emitIntroLightFlash(e.x, e.y, 155, 1.00, 0.24, 0.34, 0.56, 12)
      else
        e.mistState = "IDLE"
        e.isTargetable = true
        e.actionState = "MIST_BRAKE"
        e.mistBrakeDuration = 20
        e.actionTimer = 20
        e.mistBrakeProgress = 0
        if audioMod and audioMod.play then audioMod.play("blood_ready", 0.76, SFX_BRAKE_BLOOD) end
        if combat and combat.addHitParticles then
          combat.addHitParticles(world, e.x + cos(mAng) * 28, e.y + sin(mAng) * 28, "#18030a", 7)
          combat.addHitParticles(world, e.x + cos(mAng) * 24, e.y + sin(mAng) * 24, "#a80d29", 4)
        end
      end
    end
    return

  elseif st == "MIST_DASH_PAUSE" then
    e.mistState = "PIVOT"
    e.isTargetable = false
    local dashSpd = (e.speed or 1.85) * (e.isEnraged and 4.2 or 3.6)
    local pDur = max(1, e.mistPauseDuration or 16)
    local pBefore = clamp01(1 - max(0, e.actionTimer or 0) / pDur)
    local pAfter = clamp01(1 - max(0, (e.actionTimer or 0) - dt60) / pDur)
    local pMid = (pBefore + pAfter) * 0.5
    local skidSpan = 5 / pDur
    if pMid < skidSpan then
      local g = clamp01(pMid / skidSpan)
      local skidMult = 0.44 * (1 - g) * (1 - g)
      e.mistSpeedFrac = skidMult
      local mAng = e.mistAngle or 0
      e.x = e.x + cos(mAng) * (dashSpd * skidMult) * dt60
      e.y = e.y + sin(mAng) * (dashSpd * skidMult) * dt60
    else
      e.mistSpeedFrac = 0
    end
    e.actionTimer = e.actionTimer - dt60
    e.mistPauseProgress = clamp01(1 - max(0, e.actionTimer) / pDur)
    e.facing = (cos(e.aimAngle or 0) >= 0) and 1 or -1
    if e.actionTimer <= 0 then
      e.actionState = "MIST_DASH"
      e.mistState = "DASHING"
      e.isTargetable = false
      e.mistAngle = e.aimAngle
      e.facing = (cos(e.mistAngle) >= 0) and 1 or -1
      e.mistDashDuration = 26
      e.actionTimer = 26
      e.mistDashProgress = 0
      e.mistPauseProgress = 0
      e.mistParticleAcc = 0
      e.mistSpeedFrac = mistDashSpeedMult(0)
      e.dashHitDone = false
      if audioMod and audioMod.play then
        audioMod.play("smoke_bomb", 0.86, SFX_DASH_SMOKE)
        audioMod.play("warp", 0.78, e.isEnraged and SFX_DASH_WARP_P2 or SFX_DASH_WARP_P1)
      end
      if cam and cam.triggerShake then cam.triggerShake(e.isEnraged and 6.5 or 5.0) end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, e.x, e.y, "#16030a", 8)
        combat.addHitParticles(world, e.x, e.y, "#ff1744", 5)
      end
      emitIntroLightFlash(e.x, e.y, 175, 0.96, 0.14, 0.28, 0.62, 14)
    end
    return

  elseif st == "MIST_BRAKE" then
    local dashSpd = (e.speed or 1.85) * (e.isEnraged and 4.2 or 3.6)
    local bDur = max(1, e.mistBrakeDuration or 20)
    local bBefore = clamp01(1 - max(0, e.actionTimer or 0) / bDur)
    local bAfter = clamp01(1 - max(0, (e.actionTimer or 0) - dt60) / bDur)
    local bMid = (bBefore + bAfter) * 0.5
    if bMid < 0.5 then
      local g = clamp01(bMid / 0.5)
      local skidMult = 0.44 * (1 - g) * (1 - g)
      e.mistSpeedFrac = skidMult
      local mAng = e.mistAngle or 0
      e.x = e.x + cos(mAng) * (dashSpd * skidMult) * dt60
      e.y = e.y + sin(mAng) * (dashSpd * skidMult) * dt60
    else
      e.mistSpeedFrac = 0
    end
    e.actionTimer = e.actionTimer - dt60
    e.mistBrakeProgress = clamp01(1 - max(0, e.actionTimer) / bDur)
    if e.actionTimer <= 0 then
      local count = 12
      local dmg = floor((e.dmg or M.CONFIG.damage) * 0.24 + 0.5)
      for k = 0, count - 1 do
        local a = k * (TAU / count)
        world.enemyBullets[#world.enemyBullets + 1] = {
          x = e.x, y = e.y, vx = cos(a) * 4.2, vy = sin(a) * 4.2, angle = a,
          radius = 7.0, dmg = dmg, life = 110, color = "#ff1744", kind = "BLOOD_DAGGER", isBoss = true, bossId = 1, owner = e, knockback = 10.5
        }
      end
      -- Combo 2: Phase 2 enraged fires a second alternating fan 10 frames later
      if e.isEnraged then
        e.mistBrakeSecondWave = 10
      end
      if audioMod and audioMod.play then
        audioMod.play("parry_slice", 0.88, SFX_BRAKE_SLICE)
        audioMod.play("shoot", 0.82, SFX_BRAKE_SHOOT)
      end
      if cam and cam.triggerShake then cam.triggerShake(e.isEnraged and 8.5 or 6.5) end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, e.x, e.y, "#ff1744", 12)
        if e.isEnraged then
          combat.addHitParticles(world, e.x, e.y, "#f1c40f", 6)
        end
      end
      emitIntroLightFlash(e.x, e.y, 240, 1.00, 0.28, 0.32, 0.86, 18)
      e.mistSpeedFrac = 0
      e.mistBrakeProgress = 0
      e.mistBrakeBurstTimer = 14
      e.earVelX = (e.earVelX or 0) + 0.20
      e.earImpulseFlare = 0.28
      e.actionState = "RECOVERY"
      e.recoveryTimer = e.isEnraged and 70 or 90
      e.isVulnerable = true
    end
    return

  elseif st == "CHANNELING_SPIRAL" then
    e.spiralWaveAcc = (e.spiralWaveAcc or 0) + dt60
    local interval = e.spiralInterval or 6.0
    if e.spiralWaveAcc >= interval then
      e.spiralWaveAcc = e.spiralWaveAcc - interval
      e.spiralAngle = (e.spiralAngle or 0) + (e.isEnraged and 0.36 or 0.28)
      local count = e.isEnraged and 5 or 4
      local spd = e.isEnraged and 4.6 or 3.8
      local dmg = floor((e.dmg or M.CONFIG.damage) * 0.22 + 0.5)
      for k = 0, count - 1 do
        local a = e.spiralAngle + k * (TAU / count)
        world.enemyBullets[#world.enemyBullets + 1] = {
          x = e.x, y = e.y, vx = cos(a) * spd, vy = sin(a) * spd, angle = a,
          radius = 7.5, dmg = dmg, life = 125, color = "#ff0037", kind = "BLOOD_ORB", isBoss = true, bossId = 1, owner = e, knockback = 10.5
        }
      end
      if audioMod and audioMod.play then audioMod.play("shoot") end
      e.spiralWavesLeft = (e.spiralWavesLeft or 1) - 1
      if e.spiralWavesLeft <= 0 then
        e.actionState = "CHASE"
        e.skillCooldown = e.isEnraged and 40 or 60
      end
    end
    return

  elseif st == "TELEPORTING" then
    e.teleportResolveTimer = (e.teleportResolveTimer or 50) - dt60
    if e.teleportResolveTimer <= 0 then
      e.mistState = "IDLE"
      e.isTeleporting = false
      e.isTargetable = true
      e.actionState = "CHASE"
      e.skillCooldown = e.isEnraged and 55 or 85
    end
    return
  end

  -- CHASE
  e.isTargetable = true
  e.isVulnerable = false
  if dist <= 140 then
    e.meleeContactTimer = (e.meleeContactTimer or 0) + dt60
  else
    e.meleeContactTimer = max(0, (e.meleeContactTimer or 0) - 2 * dt60)
  end
  if e.meleeContactTimer >= 120 and (e.repulsionCooldown or 0) <= 0 then
    e.skillCooldown = 0
  end

  local slowMult = ((e.slowTimer or 0) > 0) and 0.82 or 1.0
  local curSpd = (e.speed or 1.85) * slowMult
  if dist > 60 then
    e.x = e.x + (dx / dist) * curSpd * dt60
    e.y = e.y + (dy / dist) * curSpd * dt60
  end
  if abs(dx) > 2 then e.facing = (dx >= 0) and 1 or -1 end

  e.skillCooldown = (e.skillCooldown or 40) - dt60
  if e.skillCooldown <= 0 then
    local sk = selectNextSkill(e, dist, player)
    e.currentSkill = sk
    e.lastUsedSkill = sk
    e.aimAngle = atan2(dy, dx)
    e.facing = cos(e.aimAngle) >= 0 and 1 or -1
    e.actionState = "WINDUP"
    local enr = e.isEnraged
    local dmg = e.dmg or M.CONFIG.damage

    if sk == "REPULSION" then
      e.actionTimer = enr and 18 or 23
      e.isWingPrepping = true
      bossHazards.addTelegraph(world, { type = "REPULSION", x = e.x, y = e.y, radius = 155, timer = e.actionTimer, maxTimer = e.actionTimer, damage = 0, color = "#ff1744", boss = e, followBoss = true })
    elseif sk == "CLEAVE" then
      e.actionTimer = enr and 52 or 68
      bossHazards.addTelegraph(world, {
        type = "SCYTHE_CLEAVE", x = e.x, y = e.y, angle = e.aimAngle,
        radius = 135, arcHalf = PI * 0.38, timer = e.actionTimer, maxTimer = e.actionTimer,
        damage = floor(dmg * 0.55 + 0.5), color = "#ff4757", boss = e, followBoss = true,
        knockback = 22
      })
    elseif sk == "CRIMSON_CAGE" then
      e.actionTimer = enr and 20 or 26
      e.isWingPrepping = true
    elseif sk == "SWARM" then
      e.actionTimer = enr and 20 or 28
    elseif sk == "SPIRAL_BARRAGE" then
      e.actionTimer = enr and 24 or 34
    elseif sk == "PINCER_SHOT" then
      e.actionTimer = enr and 22 or 32
      e.isWingPrepping = true
    elseif sk == "MIST_DASH" then
      e.actionTimer = enr and 22 or 32
      e.mistWindupDuration = e.actionTimer
      e.mistWindupProgress = 0
      local dashSpd = (e.speed or 1.85) * (enr and 4.2 or 3.6)
      bossHazards.addTelegraph(world, {
        type = "MIST_DASH_LANE", x = e.x, y = e.y, angle = e.aimAngle,
        length = dashSpd * 28, width = e.radius * 1.8, timer = e.actionTimer, maxTimer = e.actionTimer,
        boss = e, followBoss = true
      })
      if audioMod and audioMod.play then audioMod.play("smoke_bomb", 0.52, SFX_WINDUP_SMOKE) end
      if combat and combat.addHitParticles then combat.addHitParticles(world, e.x, e.y, "#1a030a", 6) end
    elseif sk == "TELEPORT" then
      e.actionTimer = enr and 20 or 30
    elseif sk == "BLOOD_BURST" then
      e.actionTimer = 36
    end
  end
end

function M.draw(e, frameCount, world)
  return vampireLordRenderer.draw(e, frameCount, world)
end

return M
