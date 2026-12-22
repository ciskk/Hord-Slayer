-- Boss 1: Lorde Vampírico (src/entities/bosses/vampireLord/*)
-- 10 FSM states, 8 skills, Phase 2 Enrage (<45% after cinematic), Mist Dash, Spirit Spiral, procedural gothic render.

local bossPhaseCinematic = require("src.systems.bossPhaseCinematic")
local vampireLordRenderer = require("src.render.bosses.vampireLordRenderer")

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
  bossId = 1,
  name = "Lorde Vampírico",
  title = "LORDE VAMPÍRICO",
  subtitle = "SOBERANO DA ESTIRPE CARMESIM",
  hp = 28000,
  radius = 38,
  speed = 1.85,
  damage = 81,
  xp = 450,
  color = "#8e44ad",
  introDuration = 300,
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
  e.introFxAcc = 0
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
    e.repulsionCooldown = 180
    e.meleeContactTimer = 0
    if audioMod and audioMod.play then audioMod.play("boss") end
    e.actionState = "CHASE"
    e.skillCooldown = enr and 25 or 40

  elseif sk == "CLEAVE" then
    -- Smooth lunge impulse (~22px glide via integrateEnemyKnockback, no instant teleport snap)
    e.pushVx = (e.pushVx or 0) + cos(aim) * 4.0
    e.pushVy = (e.pushVy or 0) + sin(aim) * 4.0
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
    local dashSpd = (e.speed or 1.85) * (enr and 4.2 or 3.6)
    bossHazards.addTelegraph(world, {
      type = "MIST_DASH_LANE", x = e.x, y = e.y, angle = e.aimAngle,
      length = dashSpd * 28, width = e.radius * 1.8, timer = e.actionTimer, maxTimer = e.actionTimer,
      boss = e, followBoss = true
    })
    if audioMod and audioMod.play then audioMod.play("boss") end

  elseif sk == "MIST_DASH" then
    e.actionState = "MIST_DASH"
    e.mistState = "DASHING"
    e.isTargetable = false
    e.pushVx, e.pushVy = 0, 0
    e.mistAngle = aim
    e.mistDashesLeft = enr and 2 or 1
    e.actionTimer = 28
    e.dashHitDone = false
    if audioMod and audioMod.play then audioMod.play("boss") end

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

function M.update(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if not e or e.dead or e.hp <= 0 then return end
  e.floatBob = sin((world.frameCount or 0) * 0.08) * 4
  if (e.titleTimer or 0) > 0 then e.titleTimer = max(0, e.titleTimer - dt60) end
  if (e.repulsionCooldown or 0) > 0 then e.repulsionCooldown = max(0, e.repulsionCooldown - dt60) end
  if (e.cageCooldown or 0) > 0 then e.cageCooldown = max(0, e.cageCooldown - dt60) end
  if (e.summonFlashTimer or 0) > 0 then e.summonFlashTimer = max(0, e.summonFlashTimer - dt60) end
  if (e.wingBurstTimer or 0) > 0 then e.wingBurstTimer = max(0, e.wingBurstTimer - dt60) end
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
      if audioMod and audioMod.play then audioMod.play("shoot") end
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
    else targetLean = -0.14; targetSpread = 0.95 end
  elseif e.actionState == "RECOVERY" then
    targetLean = e.isCleaving and 0.24 or 0.18
    targetSpread = e.isCleaving and 0.35 or -0.35
  elseif e.actionState == "CHANNELING_SPIRAL" then
    targetLean = -0.08
    targetSpread = 0.90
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
    e.mistState = "IDLE"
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
    local prevT = e.introTimer
    e.introTimer = max(0, e.introTimer - dt60)
    local p = 1 - (e.introTimer / e.introDuration)
    if p < 0.24 then
      e.introAct = 1
      if not e.sfxAct1 then e.sfxAct1 = true; if audioMod and audioMod.play then audioMod.play("charge") end end
    elseif p < 0.50 then
      e.introAct = 2
      if not e.sfxAct2 then e.sfxAct2 = true; if audioMod and audioMod.play then audioMod.play("warp") end end
    elseif p < 0.76 then
      e.introAct = 3
      if not e.sfxAct3 then
        e.sfxAct3 = true
        e.hasTriggeredTitle = true
        e.titleTimer = e.titleMaxTimer or 180
        if audioMod and audioMod.play then audioMod.play("forcefield") end
      end
    else
      e.introAct = 4
      if not e.hasRoared then
        e.hasRoared = true
        if audioMod and audioMod.play then audioMod.play("boss") end
        if cam and cam.triggerShake then cam.triggerShake(16) end
        bossHazards.addShockwave(world, {
          x = e.x, y = e.y, radius = 20, maxRadius = 280, speed = 8.5, damage = 0, knockback = 24,
          color = "#ff1744", colorRgb = "255, 23, 68"
        })
        combat.addHitParticles(world, e.x, e.y, "#ff1744", 24)
      end
    end
    if e.introTimer <= 0 then
      e.actionState = "CHASE"
      e.isTargetable = true
      e.isVulnerable = false
      e.skillCooldown = 40
      if audioMod and audioMod.play then audioMod.play("crit") end
      if cam and cam.triggerShake then cam.triggerShake(8) end
    end
    return

  elseif st == "ENRAGE_TRANSITION" then
    e.actionTimer = e.actionTimer - dt60
    if cam and cam.triggerShake then cam.triggerShake(2.2) end
    if e.actionTimer <= 0 then
      e.actionState = "CHASE"
      e.skillCooldown = 25
    end
    return

  elseif st == "WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    if e.currentSkill == "CLEAVE" then
      local cleaveMax = e.isEnraged and 52 or 68
      e.cleaveProgress = min(1.0, max(0, 1 - (e.actionTimer / cleaveMax)))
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
    e.x = e.x + cos(e.mistAngle) * dashSpd * dt60
    e.y = e.y + sin(e.mistAngle) * dashSpd * dt60
    e.actionTimer = e.actionTimer - dt60
    e.afterimageAcc = (e.afterimageAcc or 0) + dt60
    if e.afterimageAcc >= 2 then
      e.afterimageAcc = e.afterimageAcc - 2
      e.afterimages[#e.afterimages + 1] = { x = e.x, y = e.y, facing = e.facing or 1, life = 14, maxLife = 14 }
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
        e.actionTimer = 16
        e.aimAngle = atan2(player.y - e.y, player.x - e.x)
        bossHazards.addTelegraph(world, {
          type = "MIST_DASH_LANE", x = e.x, y = e.y, angle = e.aimAngle,
          length = dashSpd * 26, width = e.radius * 1.8, timer = 16, maxTimer = 16,
          boss = e, followBoss = true
        })
      else
        e.mistState = "IDLE"
        e.isTargetable = true
        e.actionState = "MIST_BRAKE"
        e.actionTimer = 20
      end
    end
    return

  elseif st == "MIST_DASH_PAUSE" then
    e.actionTimer = e.actionTimer - dt60
    if e.actionTimer <= 0 then
      e.actionState = "MIST_DASH"
      e.mistAngle = e.aimAngle
      e.actionTimer = 26
      e.dashHitDone = false
      if audioMod and audioMod.play then audioMod.play("boss") end
    end
    return

  elseif st == "MIST_BRAKE" then
    e.actionTimer = e.actionTimer - dt60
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
      if audioMod and audioMod.play then audioMod.play("shoot") end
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
      local dashSpd = (e.speed or 1.85) * (enr and 4.2 or 3.6)
      bossHazards.addTelegraph(world, {
        type = "MIST_DASH_LANE", x = e.x, y = e.y, angle = e.aimAngle,
        length = dashSpd * 28, width = e.radius * 1.8, timer = e.actionTimer, maxTimer = e.actionTimer,
        boss = e, followBoss = true
      })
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
