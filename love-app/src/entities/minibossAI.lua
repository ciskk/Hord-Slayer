-- AI behaviors & special mechanics for all 16 Minibosses
-- Always calls M.initEntity(e) on spawn (fixes upstream CHAOS_HERALD cycleIndex = undefined bug).

local crowdFlanking = require("src.systems.crowdFlanking")
local arenaObstacles = require("src.world.arenaObstacles")
local worldState = nil

local M = {}

local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local max = math.max
local min = math.min
local floor = math.floor
local abs = math.abs
local random = math.random
local PI = math.pi
local TAU = PI * 2

local function fireRadial(world, x, y, count, spd, dmg, color, radius, offsetAng, kind, maxLife, owner)
  if not world or not world.enemyBullets then return end
  offsetAng = offsetAng or 0
  local bKind = kind or "DEFAULT"
  for i = 0, count - 1 do
    local a = offsetAng + i * (TAU / count)
    world.enemyBullets[#world.enemyBullets + 1] = {
      x = x, y = y,
      vx = cos(a) * spd, vy = sin(a) * spd,
      radius = radius or 6, dmg = dmg, life = maxLife or 140,
      maxLife = maxLife or 140,
      color = color or "#ff4757", kind = bKind, bulletType = bKind,
      owner = owner, isMiniBoss = true,
    }
  end
end

local function spawnTelegraph(world, owner, x, y, radius, duration, dmg, color, spawnPuddle, followOwner)
  if not world or not world.telegraphZones then return end
  world.telegraphZones[#world.telegraphZones + 1] = {
    x = x, y = y,
    radius = radius or 65,
    timer = 0,
    duration = duration or 45,
    dmg = dmg or 16,
    color = color or "#ff4757",
    kind = "MINIBOSS_TELEGRAPH",
    owner = owner,
    followOwner = not not followOwner,
    spawnPuddle = spawnPuddle,
    puddleDmg = (dmg or 16) * 0.55
  }
end

function M.initEntity(e)
  if not e then return end
  e.actionState = "CHASE"
  e.stateTimer = 0
  e.skillCd = 110
  e.cycleIndex = 0
  e.currentSkill = nil
  e.enraged = false
  e.dashVx = 0
  e.dashVy = 0
  e.jumpZ = 0
  e.dashChargesLeft = 0
  e.roarUsed = false
  e.armorUsed = false
end

function M.update(world, player, e, dt60, combat, spawnerMod, audioMod, cam, worldMod)
  if not world or not player or not e or e.dead or e.hp <= 0 or (world.freezeTimer or 0) > 0 then return end
  if e.cycleIndex == nil then M.initEntity(e) end
  if (e.emergeTimer or 0) > 0 then
    e.emergeTimer = max(0, e.emergeTimer - dt60)
    return
  end

  local t = e.baseType
  local isPlayerVisible = not (player and ((player.invisTimer or 0) > 0 or player.isPhasing))
  local isDisoriented = (not isPlayerVisible) or ((e.confusedTimer or 0) > 0)

  if isDisoriented then
    if e.actionState == "WINDUP" then
      e.actionState = "CHASE"
      e.currentSkill = nil
      e.stateTimer = 0
      e.castProgress = 0
      e.isStealthed = false
      e.isSiegeMode = false
      e.isFlamethrowing = false
      if world.telegraphZones then
        for zi = #world.telegraphZones, 1, -1 do
          local z = world.telegraphZones[zi]
          if z and z.owner == e and z.kind == "MINIBOSS_TELEGRAPH" then
            table.remove(world.telegraphZones, zi)
          end
        end
      end
    end
    if not isPlayerVisible and e.actionState == "STRIKE" and t == "FIRE_INCINERATOR" then
      e.isFlamethrowing = false
      e.actionState = "CHASE"
      e.currentSkill = nil
      e.stateTimer = 0
    end
    e.skillCd = max(e.skillCd or 0, 30)
  end

  local dx, dy, dist
  if isDisoriented then
    local fc = (world and world.frameCount) or 0
    local seed = (e.seed or e.id or 0) * 0.37
    dx = sin(fc * 0.05 + seed) * 120
    dy = cos(fc * 0.05 + seed) * 120
    dist = 99999
  else
    dx = player.x - e.x
    dy = player.y - e.y
    dist = max(1, sqrt(dx * dx + dy * dy))
  end
  local dirLen = max(1, sqrt(dx * dx + dy * dy))
  local nx, ny = dx / dirLen, dy / dirLen
  e.aimAngle = atan2(dy, dx)
  if t == "PHALANX_LEADER" then
    local desiredFacing = (dx >= 0) and 1 or -1
    if e.facing == nil then e.facing = desiredFacing end
    if desiredFacing ~= e.facing then
      if (e.turnDelayTimer or 0) <= 0 then
        e.turnDelayTimer = 30
      else
        e.turnDelayTimer = e.turnDelayTimer - dt60
        if e.turnDelayTimer <= 0 then
          e.facing = desiredFacing
        end
      end
    else
      e.turnDelayTimer = 0
    end
  elseif abs(dx) > 2 and (e.actionState == "CHASE") then
    e.facing = (dx >= 0) and 1 or -1
  end

  -- Enrage under 45% HP
  if not e.enraged and e.hp <= e.maxHp * 0.45 then
    e.enraged = true
    if audioMod and audioMod.play then audioMod.play("barbarian_roar") end
  end

  local speedMult = 1.0
  if (e.freezeTimer or 0) > 0 then speedMult = 0
  elseif (e.slowTimer or 0) > 0 then speedMult = 0.55 end
  if e.enraged then speedMult = speedMult * 1.18 end

  local cdMult = e.enraged and 0.78 or 1.0

  -- State transitions
  if e.actionState == "WINDUP" then
    e.stateTimer = e.stateTimer - dt60
    e.castProgress = max(0, min(1, 1 - e.stateTimer / max(1, e.windupDuration or 30)))
    if t == "CHAOS_HERALD" and e.currentSkill == "CHAOS_SPIRAL" then
      e.spiralAngle = (e.spiralAngle or 0) + 0.12 * dt60
    elseif t == "VOID_PRECURSOR" then
      e.beamAngle = e.windupAngle or e.aimAngle
    end
    if e.stateTimer <= 0 then
      e.actionState = "STRIKE"
      if e.currentSkill == "DASH" or e.currentSkill == "POUNCE" or e.currentSkill == "CHARGE" or e.currentSkill == "HELLFIRE_CHARGE" then
        e.stateTimer = 22
        local spd = (t == "BLOOD_GARGOYLE" or t == "SPECTRAL_STALKER") and 11.5 or 9.2
        e.dashVx = cos(e.windupAngle or e.aimAngle) * spd
        e.dashVy = sin(e.windupAngle or e.aimAngle) * spd
        e.isStealthed = false
        if e.currentSkill == "POUNCE" then
          e.jumpZ = 24
          if t == "BLOOD_GARGOYLE" then e.isAirborne = true; e.elevZ = 24 end
        end
      elseif e.currentSkill == "BARRAGE" or e.currentSkill == "APOCALYPSE_SLAM" or e.currentSkill == "RADIAL" or e.currentSkill == "CHAOS_SPIRAL" or e.currentSkill == "VORTEX" or e.currentSkill == "EVENT_HORIZON" then
        e.stateTimer = 18
        if t == "SEISMIC_SMASHER" or (e.currentSkill == "APOCALYPSE_SLAM") then
          if world.shockwaves then
            world.shockwaves[#world.shockwaves + 1] = {
              x = e.x, y = e.y, startRadius = e.radius, maxRadius = 230,
              life = 36, maxLife = 36, dmg = (e.dmg or 16) * 1.15, color = e.color or "#ff6348",
              owner = e,
            }
          end
          if t == "CHAOS_HERALD" then
            fireRadial(world, e.x, e.y, 12, 4.8, e.dmg or 16, "#ff4757", 7, e.cycleIndex * 0.25, "CHAOS", nil, e)
          end
        elseif t == "RUST_COLOSSUS" then
          if world.shockwaves then
            world.shockwaves[#world.shockwaves + 1] = {
              x = e.x, y = e.y, startRadius = e.radius, maxRadius = 230,
              life = 36, maxLife = 36, dmg = (e.dmg or 16) * 1.15, color = e.color or "#ff6348",
              owner = e,
            }
          end
          fireRadial(world, e.x, e.y, 4, 4.2, e.dmg or 18, "#d35400", 12, e.windupAngle or e.aimAngle, "BOULDER", 120, e)
        elseif t == "CHAOS_HERALD" and e.currentSkill == "CHAOS_SPIRAL" then
          local arms = e.enraged and 6 or 4
          fireRadial(world, e.x, e.y, arms, 4.8, e.dmg or 16, "#ff4757", 7, e.spiralAngle or 0, "CHAOS", nil, e)
        elseif t == "VOID_PRECURSOR" or (e.currentSkill == "VORTEX") then
          if world.voidVortices then
            world.voidVortices[#world.voidVortices + 1] = {
              x = e.targetX or player.x, y = e.targetY or player.y,
              pullRadius = 210, coreRadius = 36, life = 220, maxLife = 220,
              dmg = (e.dmg or 14) * 0.85, pullStrength = 1.95,
              owner = e,
            }
          end
        elseif t == "PHALANX_LEADER" or t == "SIEGE_CAPTAIN" or t == "ARTILLERY_MECH" then
          local fan = (t == "ARTILLERY_MECH") and 7 or 5
          local spread = 0.24
          local bKind = (t == "ARTILLERY_MECH") and "TECH" or ((t == "SIEGE_CAPTAIN") and "FIRE_SHRAPNEL" or "PHALANX_JAVELIN")
          local bSpd = (bKind == "TECH") and 2.8 or 5.6
          local bLife = (bKind == "TECH") and 260 or 140
          local baseAng = e.windupAngle or e.aimAngle
          if t == "ARTILLERY_MECH" then
            e.lastFiredBarrel = (e.lastFiredBarrel == "UPPER") and "LOWER" or "UPPER"
            e.facing = (cos(baseAng) >= 0) and 1 or -1
            local ca, sa = cos(baseAng), sin(baseAng)
            local er = e.radius or 25
            local muzzleFwd = er * 1.48 + 4
            local activeSide = (e.lastFiredBarrel == "LOWER") and 0.26 or -0.26
            local muzzleColor = e.enraged and "#ff4757" or "#45d9ff"
            local fx = e.x + ca * muzzleFwd - sa * (activeSide * er)
            local fy = e.y + sa * muzzleFwd + ca * (activeSide * er)
            if combat and combat.addHitParticles then
              combat.addHitParticles(world, fx, fy, muzzleColor, 3)
            end
            for i = 1, fan do
              local a = baseAng + (i - (fan + 1) * 0.5) * spread
              local sideOff = (i < 4) and (-0.26 * er) or ((i > 4) and (0.26 * er) or (activeSide * er))
              local sx = e.x + ca * muzzleFwd - sa * sideOff
              local sy = e.y + sa * muzzleFwd + ca * sideOff
              world.enemyBullets[#world.enemyBullets + 1] = {
                x = sx, y = sy, vx = cos(a) * bSpd, vy = sin(a) * bSpd,
                radius = 6, dmg = e.dmg or 14, life = bLife, color = muzzleColor,
                kind = bKind, bulletType = bKind, owner = e, isMiniBoss = true,
              }
            end
          else
            for i = 1, fan do
              local a = baseAng + (i - (fan + 1) * 0.5) * spread
              world.enemyBullets[#world.enemyBullets + 1] = {
                x = e.x, y = e.y, vx = cos(a) * bSpd, vy = sin(a) * bSpd,
                radius = 6, dmg = e.dmg or 14, life = bLife, color = e.color or "#74b9ff",
                kind = bKind, bulletType = bKind, owner = e, isMiniBoss = true,
              }
            end
          end
        elseif t == "FIRE_INCINERATOR" or t == "HIGH_OCCULTIST" or t == "RUNIC_WARDEN" then
          if t == "FIRE_INCINERATOR" then
            e.isFlamethrowing = true
            e.facing = (cos(e.windupAngle or e.aimAngle) >= 0) and 1 or -1
          end
          spawnTelegraph(world, e, player.x, player.y, 72, 42, (e.dmg or 15) * 1.1, e.color or "#ff9f43", true)
          local bKind = (t == "FIRE_INCINERATOR") and "FIRE_SHRAPNEL" or ((t == "HIGH_OCCULTIST") and "SHADOW_ORB" or "RUNE_BOLT")
          local bCol = (t == "RUNIC_WARDEN") and (e.color or "#00e5ed") or (e.color or "#ff9f43")
          fireRadial(world, e.x, e.y, 8, 4.4, e.dmg or 14, bCol, 6, random() * TAU, bKind, nil, e)
        elseif t == "BROOD_MATRIARCH" or t == "MOBILE_HIVE" then
          if spawnerMod and spawnerMod.spawnEnemy and #world.enemies < 165 then
            local childType = (t == "BROOD_MATRIARCH") and "SPLITTER_MINI" or "TRAIL_CRAWLER"
            local wMod = worldMod
            if not wMod then
              worldState = worldState or require("src.state.world")
              wMod = worldState
            end
            for c = 1, 2 do
              local ang = c * PI + random() * 0.8
              spawnerMod.spawnEnemy(world, wMod, childType, e.x + cos(ang) * 30, e.y + sin(ang) * 30)
            end
          end
          local bKind = (t == "BROOD_MATRIARCH") and "CHITIN_SPIKE" or "SWARM_HORNET"
          fireRadial(world, e.x, e.y, 6, 4.0, e.dmg or 12, "#00cec9", 6, 0, bKind, nil, e)
        elseif t == "BLOOD_GARGOYLE" then
          fireRadial(world, e.x, e.y, 8, 4.8, e.dmg or 14, "#ff1744", 6.5, e.windupAngle or 0, "BLOOD", nil, e)
        elseif t == "QUANTUM_SLICER" then
          e.x = player.x + cos(e.aimAngle + PI) * 88
          e.y = player.y + sin(e.aimAngle + PI) * 88
          fireRadial(world, e.x, e.y, 4, 6.2, e.dmg or 15, "#81ecec", 7, PI * 0.25, "QUANTUM_SHARD", nil, e)
        else
          fireRadial(world, e.x, e.y, 8, 4.5, e.dmg or 14, e.color or "#ff4757", 6, 0, "DEFAULT", nil, e)
        end
      end
    end
    return
  elseif e.actionState == "STRIKE" then
    e.stateTimer = e.stateTimer - dt60
    if t == "CHAOS_HERALD" and e.currentSkill == "CHAOS_SPIRAL" then
      e.spiralAngle = (e.spiralAngle or 0) + 0.15 * dt60
    end
    if e.currentSkill == "DASH" or e.currentSkill == "POUNCE" or e.currentSkill == "CHARGE" or e.currentSkill == "HELLFIRE_CHARGE" then
      e.x = e.x + (e.dashVx or 0) * dt60
      e.y = e.y + (e.dashVy or 0) * dt60
      if not crowdFlanking.isFlying(t) and e.currentSkill ~= "POUNCE" and arenaObstacles.isThemeEnabled(world.arenaTheme) then
        local ox, oy, oHit = arenaObstacles.resolveCircle(world.arenaTheme, e.x, e.y, e.radius or 24)
        if oHit then e.x, e.y = ox, oy end
      end
      if e.currentSkill == "POUNCE" then
        e.jumpZ = max(0, sin((e.stateTimer / 22) * PI) * 28)
        if t == "BLOOD_GARGOYLE" then e.elevZ = e.jumpZ end
      end
      if t == "FIRE_INCINERATOR" and world.acidPuddles and random() < 0.35 then
        world.acidPuddles[#world.acidPuddles + 1] = {
          x = e.x, y = e.y, radius = 32, life = 160, maxLife = 160, isEnemy = true, dmg = 8, tickTimer = 0, owner = e
        }
      end
      if isPlayerVisible and dist <= (e.radius or 26) + (player.radius or 14) + 6 then
        combat.applyPlayerDamage(world, player, (e.dmg or 15) * 1.15, {
          source = "MINIBOSS_DASH", attacker = e, iFrames = 32, knockback = 7.5, audioMod = audioMod, cam = cam
        })
      end
    end
    if e.stateTimer <= 0 then
      e.jumpZ = 0
      e.elevZ = 0
      e.isAirborne = false
      e.isFlamethrowing = false
      e.isSiegeMode = false
      e.actionState = "RECOVERY"
      e.stateTimer = 28
      if t == "BLOOD_GARGOYLE" and e.hp <= e.maxHp * 0.65 then
        e.isStoneForm = true
      end
    end
    return
  elseif e.actionState == "RECOVERY" then
    e.stateTimer = e.stateTimer - dt60
    if e.stateTimer <= 0 then
      e.isStoneForm = false
      e.actionState = "CHASE"
      e.skillCd = floor(95 * cdMult)
    end
    return
  end

  -- CHASE behavior & skill trigger
  local baseSpd = (e.speed or 1.8) * speedMult
  if dist > (e.radius or 24) + 12 then
    local moveAng = atan2(ny, nx)
    moveAng = crowdFlanking.applyObstacleAvoidance(e, moveAng, world, dt60)
    e.x = e.x + cos(moveAng) * baseSpd * dt60
    e.y = e.y + sin(moveAng) * baseSpd * dt60
  end

  -- Close melee body contact damage for minibosses
  if isPlayerVisible and dist <= (e.radius or 24) + (player.radius or 14) + 4 then
    combat.applyPlayerDamage(world, player, e.dmg or 14, {
      source = "MINIBOSS_CONTACT", attacker = e, iFrames = 30, knockback = 6.0, audioMod = audioMod, cam = cam
    })
  end

  if not isDisoriented then
    e.skillCd = (e.skillCd or 90) - dt60
  end
  if isPlayerVisible and e.skillCd <= 0 and speedMult > 0 then
    e.windupAngle = e.aimAngle
    e.targetX = player.x
    e.targetY = player.y

    if t == "CHAOS_HERALD" then
      local skills = { "CHAOS_SPIRAL", "APOCALYPSE_SLAM", "HELLFIRE_CHARGE" }
      e.currentSkill = skills[(e.cycleIndex % 3) + 1]
      e.cycleIndex = (e.cycleIndex + 1) % 3
      e.actionState = "WINDUP"
      e.windupDuration = 36
      e.stateTimer = 36
    elseif t == "ARTILLERY_MECH" then
      e.isSiegeMode = true
      e.currentSkill = "BARRAGE"
      e.actionState = "WINDUP"
      e.windupDuration = 32
      e.stateTimer = 32
    elseif t == "ZOMBIE_ALPHA" or t == "BLOOD_GARGOYLE" then
      e.currentSkill = "POUNCE"
      e.actionState = "WINDUP"
      e.windupDuration = 30
      e.stateTimer = 30
    elseif t == "SPECTRAL_STALKER" or t == "SIEGE_CAPTAIN" or t == "PHALANX_LEADER" then
      e.currentSkill = (dist > 140) and "DASH" or "BARRAGE"
      if t == "SPECTRAL_STALKER" and e.currentSkill == "DASH" then
        e.isStealthed = true
      end
      e.actionState = "WINDUP"
      e.windupDuration = 32
      e.stateTimer = 32
    elseif t == "VOID_PRECURSOR" then
      e.currentSkill = "VORTEX"
      e.beamAngle = e.aimAngle
      e.actionState = "WINDUP"
      e.windupDuration = 34
      e.stateTimer = 34
      spawnTelegraph(world, e, player.x, player.y, 70, 34, e.dmg or 14, "#a29bfe", false)
    elseif t == "SEISMIC_SMASHER" or t == "RUST_COLOSSUS" then
      e.currentSkill = "APOCALYPSE_SLAM"
      e.actionState = "WINDUP"
      e.windupDuration = 38
      e.stateTimer = 38
      spawnTelegraph(world, e, e.x, e.y, 120, 38, (e.dmg or 16), "#e67e22", false, true)
    else
      e.currentSkill = "BARRAGE"
      e.actionState = "WINDUP"
      e.windupDuration = 30
      e.stateTimer = 30
    end
  end
end

return M
