-- Archetype behaviors for all 25 common enemies + crawler locomotion

local worldEvents = require("src.systems.worldEvents")
local crowdFlanking = require("src.systems.crowdFlanking")
local arenaObstacles = require("src.world.arenaObstacles")
local waves = require("src.systems.waves")

local M = {}

local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local abs = math.abs
local max = math.max
local min = math.min
local random = math.random
local PI = math.pi
local TAU = PI * 2

local MAX_COMMON_ENEMY_BULLETS = 96

local function countActiveDecoys(world)
  local enemies = world and world.enemies
  if not enemies then return 0 end
  local cnt = 0
  for i = 1, #enemies do
    local en = enemies[i]
    if en and not en.dead and (en.hp or 0) > 0 and en.baseType == "MIRROR_BANSHEE" and en.isDecoy then
      cnt = cnt + 1
    end
  end
  return cnt
end

local function spawnEnemyBullet(world, x, y, ang, spd, dmg, color, radius, kind, extra)
  if not world or not world.enemyBullets then return end
  local isPriority = extra and (extra.isBoss or extra.isBossProjectile or extra.isMiniBoss or extra.showcaseFreeze)
  if not isPriority and #world.enemyBullets >= MAX_COMMON_ENEMY_BULLETS then
    return nil
  end
  local b = {
    x = x, y = y,
    vx = cos(ang) * spd, vy = sin(ang) * spd,
    radius = radius or 5, dmg = dmg or 10, life = 140,
    color = color or "#e84118", kind = kind or "DEFAULT",
    bulletType = kind or "DEFAULT",
  }
  if extra then
    for k, v in pairs(extra) do
      b[k] = v
    end
  end
  world.enemyBullets[#world.enemyBullets + 1] = b
  return b
end

function M.updateCommon(world, worldMod, player, e, dt60, combat, spawnerMod, audioMod, cam)
  if not e or e.dead or e.hp <= 0 or (world and (world.freezeTimer or 0) > 0) then return end

  if (e.landingSplashTimer or 0) > 0 then
    e.landingSplashTimer = max(0, e.landingSplashTimer - dt60)
  end

  local isPlayerVisible = not (player and ((player.invisTimer or 0) > 0 or player.isPhasing))
  local isConfused = ((not isPlayerVisible) or ((e.confusedTimer or 0) > 0)) and not e.isBoss

  if (e.emergeTimer or 0) > 0 then
    e.emergeTimer = max(0, e.emergeTimer - dt60)
    if e.emergeTimer <= 0 then
      local et = e.baseType
      if et == "SPLITTER" or et == "SPLITTER_MINI" or et == "TRAIL_CRAWLER" then
        if audioMod and audioMod.play then audioMod.play("acid") end
        combat.addHitParticles(world, e.x, e.y, "#00cec9", 8)
        if et == "SPLITTER_MINI" and isPlayerVisible then
          e.leapState = "windup"
          e.leapTimer = 0
          e.leapDuration = 8
          e.leapAngle = atan2(player.y - e.y, player.x - e.x)
          e.facing = (player.x >= e.x) and 1 or -1
        end
      end
    end
    return
  end

  if (e.freezeTimer or 0) > 0 or (e.stunTimer or 0) > 0 then
    if (e.stunTimer or 0) > 0 then
      if combat and combat.cancelEnemyMeleeAttack then
        combat.cancelEnemyMeleeAttack(e, 20)
      end
      if e.leapState == "windup" then
        e.leapState = "none"
        e.leapTimer = 0
      end
      if e.flameState == "aim" then
        e.flameState = "chase"
        e.flameTimer = 0
      end
      if e.lanceState == "aim" then
        e.lanceState = "chase"
        e.lanceTimer = 0
      end
      if e.baseType == "SNIPER_CULTIST" then
        e.sniperCharge = 0
      elseif e.baseType == "SHOOTER" then
        e.burstRemaining = 0
      elseif e.baseType == "CHAIN_FLAYER" then
        e.hookWindup = false
      end
    end
    return
  end

  if isConfused then
    combat.updateEnemyMeleeState(world, player, e, 99999, dt60, { audioMod = audioMod, cam = cam })
    if e.lanceState == "aim" then
      e.lanceState = "chase"
      e.lanceTimer = 0
    end
    if e.flameState == "aim" then
      e.flameState = "chase"
      e.flameTimer = 0
    end
    if e.baseType == "SNIPER_CULTIST" then
      e.sniperCharge = 0
    elseif e.baseType == "SHOOTER" then
      e.burstRemaining = 0
    elseif e.baseType == "SPLITTER_MINI" and e.leapState == "windup" then
      e.leapState = "none"
      e.leapTimer = 0
    end

    local fc = (world and world.frameCount) or 0
    local seedOff = ((e.seed or e.id or 0) * 0.37)
    local wanderAng = atan2(cos(fc * 0.05 + seedOff), sin(fc * 0.05 + seedOff))
    local slowMult = (e.slowTimer or 0) > 0 and 0.55 or 1.0
    local wanderSpd = (e.speed or 1.2) * slowMult * worldEvents.getEnemySpeedMult(world)
    local t = e.baseType

    if t == "EXPLODER" then
      if e.fuseState == "FUSE" then
        e.fuseTimer = (e.fuseTimer or 38) - dt60
        if e.fuseTimer <= 0 then
          local edx, edy = player.x - e.x, player.y - e.y
          if isPlayerVisible and (edx * edx + edy * edy) <= (92 + (player.radius or 14)) ^ 2 then
            combat.applyPlayerDamage(world, player, (e.dmg or 16) * 1.4, {
              source = "EXPLODER_BLAST", attacker = e, iFrames = 32, knockback = 9.0, audioMod = audioMod, cam = cam
            })
          end
          combat.addHitParticles(world, e.x, e.y, "#ff9f43", 12)
          e.explodedNaturally = true
          e.hp = 0
          e.dead = true
        end
        return
      end
    elseif t == "STALKER" then
      local dtStep = dt60 or 1
      local trail = e.burrowTrail
      if trail then
        for i = #trail, 1, -1 do
          local node = trail[i]
          node.life = (node.life or 0) - dtStep
          if node.life <= 0 then
            table.remove(trail, i)
          end
        end
      end
      local st = e.stalkerState or "EXPOSED"
      if st == "EMERGE_WINDUP" then
        e.stalkerState = "TUNNEL_CHASE"
        e.dashState = "burrowed"
        e.isTargetable = false
        e.stalkerTimer = 180
        e.combatState = "CHASE"
        st = "TUNNEL_CHASE"
      elseif st == "LUNGE" then
        e.stalkerState = "EXPOSED"
        e.dashState = "chase"
        e.isTargetable = true
        e.stalkerTimer = 120
        e.stalkerLungeHit = true
        e.combatState = "CHASE"
        st = "EXPOSED"
      end
      if st == "BURROW_SPAWN" then
        e.isTargetable = false
        e.dashState = "burrowed"
        e.combatState = "CHASE"
        e.stalkerTimer = max(0, (e.stalkerTimer or 24) - dtStep)
        return
      elseif st == "TUNNEL_TELEGRAPH" then
        e.isTargetable = false
        e.dashState = "burrowed"
        e.combatState = "CHASE"
        e.fissureAngle = wanderAng
        e.stalkerTimer = (e.stalkerTimer or 27) - dtStep
        if e.stalkerTimer <= 0 then
          e.stalkerState = "TUNNEL_CHASE"
          e.stalkerTimer = 180
        end
        return
      elseif st == "TUNNEL_CHASE" then
        e.isTargetable = false
        e.dashState = "burrowed"
        e.combatState = "CHASE"
        local bSpd = 1.65 * slowMult * worldEvents.getEnemySpeedMult(world)
        e.x = e.x + cos(wanderAng) * bSpd * dtStep
        e.y = e.y + sin(wanderAng) * bSpd * dtStep
        e.moveAngle = wanderAng
        e.aimAngle = wanderAng
        e.facing = (cos(wanderAng) >= 0) and 1 or -1
        e.burrowTrailTick = (e.burrowTrailTick or 0) + dtStep
        if trail and e.burrowTrailTick >= 2.5 then
          e.burrowTrailTick = e.burrowTrailTick - 2.5
          if #trail >= 36 then table.remove(trail, 1) end
          trail[#trail + 1] = {
            x = e.x, y = e.y,
            r = (e.radius or 13) * (0.78 + random() * 0.30),
            ang = wanderAng,
            life = 54, maxLife = 54,
          }
        end
        return
      elseif st == "BURROW_DOWN" then
        e.isTargetable = false
        e.dashState = "burrow_down"
        e.combatState = "CHASE"
        e.stalkerTimer = (e.stalkerTimer or 24) - dtStep
        if e.stalkerTimer <= 0 then
          e.stalkerState = "TUNNEL_CHASE"
          e.stalkerTimer = 180
          e.dashState = "burrowed"
        end
        return
      end
    elseif t == "CURSED_CHEST" then
      if not e.isAwakeMimic then
        if e.hp < e.maxHp then
          e.isAwakeMimic = true
        else
          return
        end
      end
    elseif t == "VAMPIRE_GARGOYLE" then
      local gs = e.gargoyleState or "ORBIT"
      if gs == "SWOOP_WINDUP" or gs == "SHARD_WINDUP" or gs == "SWOOP_DASH" then
        e.gargoyleState = "ORBIT"
        e.gargoyleCd = max(e.gargoyleCd or 0, 45)
        e.swoopHit = false
      end
      e.elevZ = 18 + sin(fc * 0.12 + (e.seed or 0)) * 3.5
      local gSpd = wanderSpd * 0.85
      e.x = e.x + cos(wanderAng) * gSpd * dt60
      e.y = e.y + sin(wanderAng) * gSpd * dt60
      e.moveAngle = wanderAng
      e.aimAngle = wanderAng
      e.facing = (cos(wanderAng) >= 0) and 1 or -1
      return
    elseif t == "MAGMA_SLAG" then
      e.slagState = "CHASE"
      e.slagFuse = 0
      local sSpd = wanderSpd * 0.75
      e.x = e.x + cos(wanderAng) * sSpd * dt60
      e.y = e.y + sin(wanderAng) * sSpd * dt60
      e.moveAngle = wanderAng
      e.aimAngle = wanderAng
      e.facing = (cos(wanderAng) >= 0) and 1 or -1
      return
    elseif t == "SPLITTER_MINI" then
      local ls = e.leapState or "none"
      if ls == "jumping" then
        e.leapTimer = (e.leapTimer or 0) + dt60
        local dur = max(1, e.leapDuration or 14)
        local lp = min(1, e.leapTimer / dur)
        e.jumpZ = sin(lp * PI) * (e.jumpMaxZ or 22)
        local lAng = e.leapAngle or wanderAng
        e.moveAngle = lAng
        e.x = e.x + cos(lAng) * (e.leapSpeed or 7.2) * dt60
        e.y = e.y + sin(lAng) * (e.leapSpeed or 7.2) * dt60
        if e.leapTimer >= dur then
          e.jumpZ = 0
          e.leapState = "landing"
          e.leapTimer = 0
          e.leapDuration = 8
          e.landingSplashTimer = 16
        end
        return
      elseif ls == "landing" then
        e.leapTimer = (e.leapTimer or 0) + dt60
        if e.leapTimer >= (e.leapDuration or 8) then
          e.leapState = "none"
          e.leapTimer = 0
          e.leapCooldown = 45 + random(0, 35)
        end
        return
      end
    elseif t == "FORGE_PYREGUARD" and e.flameState == "firing" then
      e.flameFireTimer = (e.flameFireTimer or 24) - dt60
      e.flameTimer = 0
      if e.flameFireTimer <= 0 then e.flameState = "chase" end
      return
    end

    local moveAng = wanderAng
    if not crowdFlanking.isFlying(t) then
      moveAng = crowdFlanking.applyObstacleAvoidance(e, moveAng, world, dt60)
    end
    local spdMult = e.noMelee and 0.35 or 0.85
    local effSpd = wanderSpd * spdMult
    e.x = e.x + cos(moveAng) * effSpd * dt60
    e.y = e.y + sin(moveAng) * effSpd * dt60
    e.moveAngle = moveAng
    e.aimAngle = moveAng
    e.facing = (cos(moveAng) >= 0) and 1 or -1
    return
  end

  local dx = player.x - e.x
  local dy = player.y - e.y
  local dist = max(1, sqrt(dx * dx + dy * dy))
  local nx, ny = dx / dist, dy / dist
  local slowMult = (e.slowTimer or 0) > 0 and 0.55 or 1.0
  local moveSpd = (e.speed or 1.4) * slowMult * worldEvents.getEnemySpeedMult(world)

  -- HTML5 micro hit-stun / stagger: dampen self-propulsion during strong knockback
  local pvx, pvy = e.pushVx or 0, e.pushVy or 0
  if (pvx * pvx + pvy * pvy) > (1.8 * 1.8) then
    moveSpd = moveSpd * 0.25
  end

  local t = e.baseType

  -- HTML5 30-frame turn inertia for heavy shielded bearers
  if t == "SHIELDED" then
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
  elseif abs(dx) > 1.5 and (e.combatState or "CHASE") == "CHASE" then
    e.facing = (dx >= 0) and 1 or -1
  end
  if e.combatState == "CHASE" then
    e.aimAngle = atan2(dy, dx)
  end

  -- Type-specific behaviors
  if t == "EXPLODER" then
    if e.fuseState == "FUSE" then
      e.fuseTimer = (e.fuseTimer or 38) - dt60
      if e.fuseTimer <= 0 then
        -- Detonate!
        if dist <= 92 + (player.radius or 14) then
          combat.applyPlayerDamage(world, player, (e.dmg or 16) * 1.4, {
            source = "EXPLODER_BLAST", attacker = e, iFrames = 32, knockback = 9.0, audioMod = audioMod, cam = cam
          })
        end
        combat.addHitParticles(world, e.x, e.y, "#ff9f43", 12)
        e.explodedNaturally = true
        e.hp = 0
        e.dead = true
        return
      end
      return
    elseif dist <= 62 then
      e.fuseState = "FUSE"
      e.fuseTimer = 38
      if world.telegraphZones then
        world.telegraphZones[#world.telegraphZones + 1] = {
          x = e.x, y = e.y, radius = 92, timer = 0, duration = 38,
          dmg = (e.dmg or 16) * 1.4, color = "#ff9f43", kind = "EXPLODER_FUSE", owner = e, followOwner = true
        }
      end
      return
    end

  elseif t == "STALKER" then
    local dtStep = dt60 or 1
    local isDesert = (world and (world.arenaTheme == "DESERT" or world.arenaTheme == "SANDWORM"))
    local dustColor = isDesert and "#dfb96e" or "#7c5230"

    -- Always tick down subterranean burrow trail nodes across all states
    local trail = e.burrowTrail
    if trail then
      for i = #trail, 1, -1 do
        local node = trail[i]
        node.life = (node.life or 0) - dtStep
        if node.life <= 0 then
          table.remove(trail, i)
        end
      end
    else
      trail = {}
      e.burrowTrail = trail
    end

    local st = e.stalkerState
    if not st then
      st = (e.dashState == "aim") and "EMERGE_WINDUP" or ((e.dashState == "dashing" or e.dashState == "dash") and "LUNGE" or "EXPOSED")
      e.stalkerState = st
    end

    if st == "BURROW_SPAWN" then
      e.isTargetable = false
      e.dashState = "burrowed"
      e.combatState = "CHASE"
      e.stalkerTimer = (e.stalkerTimer or 24) - dtStep
      if e.stalkerTimer <= 0 then
        e.stalkerState = "TUNNEL_TELEGRAPH"
        e.stalkerTelegraphMax = 27
        e.stalkerTimer = 27
        e.fissureAngle = atan2(dy, dx)
        e.fissureLen = min(220, max(90, dist * 0.65))
      end
      return

    elseif st == "TUNNEL_TELEGRAPH" then
      e.isTargetable = false
      e.dashState = "burrowed"
      e.combatState = "CHASE"
      -- Gently steer fissure tip toward player
      local targetAng = atan2(dy, dx)
      local fa = e.fissureAngle or targetAng
      local diff = (targetAng - fa + PI) % TAU - PI
      e.fissureAngle = fa + diff * min(1, 0.14 * dtStep)
      e.stalkerTimer = (e.stalkerTimer or 27) - dtStep
      if e.stalkerTimer <= 0 then
        e.stalkerState = "TUNNEL_CHASE"
        e.stalkerTimer = 270
        e.moveAngle = atan2(dy, dx)
        e.burrowTrailTick = 0
      end
      return

    elseif st == "TUNNEL_CHASE" then
      e.isTargetable = false
      e.dashState = "burrowed"
      e.combatState = "CHASE"
      e.stalkerWeavePhase = (e.stalkerWeavePhase or 0) + (e.stalkerWeaveFreq or 0.095) * dtStep
      local toPlayer = atan2(dy, dx)
      local weaveT = max(0, min(1, (dist - 90) / 140))
      local weaveAmp = 0.26 + weaveT * 0.36
      local weaveRad = sin(e.stalkerWeavePhase) * (e.stalkerWeaveSign or 1) * weaveAmp
      local moveAng = toPlayer + weaveRad

      -- Brisk far away (~3.35 px/f), slows down smoothly when closer (~1.80 px/f)
      local proxT = max(0, min(1, (dist - 85) / 145))
      local burrowSpd = (1.80 + proxT * 1.55) * slowMult * worldEvents.getEnemySpeedMult(world)
      e.x = e.x + cos(moveAng) * burrowSpd * dtStep
      e.y = e.y + sin(moveAng) * burrowSpd * dtStep
      e.moveAngle = moveAng
      e.facing = (cos(moveAng) >= 0) and 1 or -1

      -- Emit curved trembling dirt/sand trail nodes
      e.burrowTrailTick = (e.burrowTrailTick or 0) + dtStep
      if e.burrowTrailTick >= 2.5 then
        e.burrowTrailTick = e.burrowTrailTick - 2.5
        if #trail >= 36 then
          table.remove(trail, 1)
        end
        trail[#trail + 1] = {
          x = e.x, y = e.y,
          r = (e.radius or 13) * (0.78 + random() * 0.30),
          ang = moveAng,
          life = 54, maxLife = 54,
        }
        if random() < 0.45 then
          combat.addHitParticles(world, e.x, e.y, dustColor, 1)
        end
      end

      e.stalkerTimer = (e.stalkerTimer or 270) - dtStep
      local newDx = player.x - e.x
      local newDy = player.y - e.y
      local newDist = sqrt(newDx * newDx + newDy * newDy)
      if newDist <= 92 or (e.stalkerTimer <= 0 and newDist <= 200) then
        -- Ensure STALKER never emerges inside a solid physical obstacle
        if arenaObstacles.isThemeEnabled(world and world.arenaTheme) then
          local cx, cy, hit = arenaObstacles.resolveCircle(world.arenaTheme, e.x, e.y, (e.radius or 14) + 2)
          if hit then
            e.x, e.y = cx, cy
            e.stalkerTimer = 18
            return
          end
        end
        e.stalkerState = "EMERGE_WINDUP"
        e.stalkerWindupMax = 36 -- Exact 600ms at 60Hz
        e.stalkerTimer = 36
        e.dashWindupMax = 36
        e.dashState = "emerge"
        e.dashAngle = atan2(newDy, newDx)
        e.moveAngle = e.dashAngle
        e.facing = (cos(e.dashAngle) >= 0) and 1 or -1
        e.stalkerBurstDone = false
        e.stalkerLungeHit = false
      elseif e.stalkerTimer <= 0 then
        e.stalkerTimer = 180
      end
      return

    elseif st == "EMERGE_WINDUP" then
      e.isTargetable = false
      e.dashState = "emerge"
      e.combatState = "CHASE"
      local wMax = max(1, e.stalkerWindupMax or 36)
      e.stalkerTimer = (e.stalkerTimer or wMax) - dtStep
      local p = max(0, min(1, 1 - e.stalkerTimer / wMax))
      -- Track player during first 40%, lock aim for final 60% (360ms) so player can dodge
      if p < 0.40 then
        local targetAng = atan2(dy, dx)
        local curAng = e.dashAngle or targetAng
        local diff = (targetAng - curAng + PI) % TAU - PI
        e.dashAngle = curAng + diff * min(1, 0.25 * dtStep)
        e.moveAngle = e.dashAngle
        e.facing = (cos(e.dashAngle) >= 0) and 1 or -1
      end
      if p >= 0.22 and not e.stalkerBurstDone then
        e.stalkerBurstDone = true
        combat.addHitParticles(world, e.x, e.y, dustColor, 8)
      end
      if e.stalkerTimer <= 0 then
        e.stalkerState = "LUNGE"
        e.stalkerLungeMax = 14 -- Short dodgeable lunge (~103.6px at 7.4 px/f)
        e.stalkerTimer = 14
        e.dashState = "dashing"
        local ang = e.dashAngle or atan2(dy, dx)
        e.dashAngle = ang
        e.moveAngle = ang
        e.dashVx = cos(ang) * 7.4
        e.dashVy = sin(ang) * 7.4
        e.isTargetable = false -- Invincible throughout lunge
      end
      return

    elseif st == "LUNGE" then
      e.isTargetable = false -- Invincible throughout lunge
      e.dashState = "dashing"
      e.combatState = "CHASE"
      e.stalkerTimer = (e.stalkerTimer or 14) - dtStep
      e.x = e.x + (e.dashVx or 0) * dtStep
      e.y = e.y + (e.dashVy or 0) * dtStep
      if random() < 0.5 then
        combat.addHitParticles(world, e.x, e.y, dustColor, 1)
      end
      local ldx = player.x - e.x
      local ldy = player.y - e.y
      if not e.stalkerLungeHit and (ldx * ldx + ldy * ldy) <= ((e.radius or 14) + (player.radius or 14) + 5) ^ 2 then
        e.stalkerLungeHit = true
        combat.applyPlayerDamage(world, player, e.dmg or 12, {
          source = "STALKER_AMBUSH", attacker = e, iFrames = 26, knockback = 5.5, audioMod = audioMod, cam = cam
        })
      end
      if e.stalkerTimer <= 0 then
        e.stalkerState = "EXPOSED"
        e.stalkerTimer = 180 -- Exact 3.0s vulnerable window on surface
        e.dashState = "chase"
        e.isTargetable = true -- Now tangible & vulnerable!
        e.combatState = "CHASE"
      end
      return

    elseif st == "EXPOSED" then
      e.isTargetable = true
      e.dashState = "chase"
      e.combatState = "CHASE"
      local expSpd = moveSpd * 0.62
      e.x = e.x + nx * expSpd * dtStep
      e.y = e.y + ny * expSpd * dtStep
      e.moveAngle = atan2(dy, dx)
      if abs(dx) > 1.0 then e.facing = (dx >= 0) and 1 or -1 end
      e.stalkerTimer = (e.stalkerTimer or 180) - dtStep
      if e.stalkerTimer <= 0 then
        e.stalkerState = "BURROW_DOWN"
        e.stalkerBurrowDownMax = 24
        e.stalkerTimer = 24
        e.dashState = "burrow_down"
        e.isTargetable = false
        combat.addHitParticles(world, e.x, e.y, dustColor, 6)
      end
      return

    elseif st == "BURROW_DOWN" then
      e.isTargetable = false
      e.dashState = "burrow_down"
      e.combatState = "CHASE"
      e.stalkerTimer = (e.stalkerTimer or 24) - dtStep
      if e.stalkerTimer <= 0 then
        e.stalkerState = "TUNNEL_CHASE"
        e.stalkerTimer = 270
        e.dashState = "burrowed"
        e.stalkerWeaveSign = -(e.stalkerWeaveSign or 1)
        e.stalkerWeavePhase = random() * TAU
        e.burrowTrailTick = 0
      end
      return
    end

  elseif t == "CURSED_CHEST" then
    if not e.showcaseRole and (dist <= 340 or e.hp < e.maxHp) then
      e.isAwakeMimic = true
    end
    -- Flee away from player while within 340px!
    if dist <= 340 then
      nx, ny = -nx, -ny
      e.facing = (nx >= 0) and 1 or -1
    end

  elseif t == "MIRROR_BANSHEE" then
    if (e.hitFlash or 0) > 0 and not e.hasMirrored and not e.isDecoy and spawnerMod and spawnerMod.spawnEnemy then
      local wDef = waves.getWaveProgress(world.hordeSeconds or 0)
      local waveCap = (wDef and wDef.maxEnemies) or 110
      if #world.enemies < waveCap and countActiveDecoys(world) < 6 then
        e.hasMirrored = true
        local decoy = spawnerMod.spawnEnemy(world, worldMod, "MIRROR_BANSHEE", e.x + 28, e.y - 12, { isDecoy = true })
        if decoy then
          decoy.hp = math.max(1, math.floor((e.maxHp or 40) * 0.25))
          decoy.maxHp = decoy.hp
          decoy.hasMirrored = true
        end
      end
    end

  elseif t == "VAMPIRE_GARGOYLE" then
    local dtStep = dt60 or 1
    local st = e.gargoyleState or "ORBIT"
    local baseAng = atan2(dy, dx)
    e.aimAngle = baseAng

    if st == "ORBIT" then
      e.elevZ = 18 + sin((world.frameCount or 0) * 0.12 + (e.seed or 0)) * 3.5
      if abs(dx) > 1.5 then e.facing = (dx >= 0) and 1 or -1 end
      local tangAng = baseAng + (e.gargoyleOrbitSign or 1) * (PI * 0.5)
      local radBias = 0
      if dist > 225 then radBias = 0.72
      elseif dist < 145 then radBias = -0.68 end
      local moveX = cos(tangAng) + cos(baseAng) * radBias
      local moveY = sin(tangAng) + sin(baseAng) * radBias
      local mLen = max(0.001, sqrt(moveX * moveX + moveY * moveY))
      e.x = e.x + (moveX / mLen) * moveSpd * dtStep
      e.y = e.y + (moveY / mLen) * moveSpd * dtStep

      e.gargoyleCd = max(0, (e.gargoyleCd or 180) - dtStep)
      if e.gargoyleCd <= 0 and (world.gargoyleGlobalAttackCd or 0) <= 0 then
        if dist <= 260 and (random() < 0.55 or dist < 155) then
          e.gargoyleState = "SWOOP_WINDUP"
          e.swoopWindupMax = 38
          e.gargoyleTimer = 38
          e.swoopAngle = baseAng
          e.swoopHit = false
          world.gargoyleGlobalAttackCd = 150 -- 2.5s global flock cap (<= 0.40 attacks/s across all gargoyles)
        else
          e.gargoyleState = "SHARD_WINDUP"
          e.shardWindupMax = 36
          e.gargoyleTimer = 36
          e.shardAngle = baseAng
          world.gargoyleGlobalAttackCd = 180 -- 3.0s global flock cap after ranged shot (<= 0.33 shots/s total)
        end
      end
      return

    elseif st == "SWOOP_WINDUP" then
      local wMax = max(1, e.swoopWindupMax or 38)
      e.gargoyleTimer = (e.gargoyleTimer or wMax) - dtStep
      local p = max(0, min(1, 1 - e.gargoyleTimer / wMax))
      e.elevZ = 18 + p * 16 -- climb smoothly to 34
      -- Gentle aim tracking first 40%, lock last 60% so player can dodge
      if p < 0.40 then
        local curAng = e.swoopAngle or baseAng
        local diff = (baseAng - curAng + PI) % TAU - PI
        e.swoopAngle = curAng + diff * min(1, 0.25 * dtStep)
      end
      e.facing = (cos(e.swoopAngle or baseAng) >= 0) and 1 or -1
      if e.gargoyleTimer <= 0 then
        e.gargoyleState = "SWOOP_DASH"
        e.gargoyleTimer = 18
        e.swoopHit = false
        if audioMod and audioMod.play then audioMod.play("shoot") end
      end
      return

    elseif st == "SWOOP_DASH" then
      local ang = e.swoopAngle or baseAng
      e.elevZ = 8
      e.facing = (cos(ang) >= 0) and 1 or -1
      e.x = e.x + cos(ang) * 8.8 * dtStep
      e.y = e.y + sin(ang) * 8.8 * dtStep
      if random() < 0.55 then
        combat.addHitParticles(world, e.x, e.y, "#ff1744", 1)
      end
      if not e.swoopHit and dist <= (e.radius or 18) + (player.radius or 14) + 5 then
        e.swoopHit = true
        combat.applyPlayerDamage(world, player, e.dmg or 13, {
          source = "VAMPIRE_GARGOYLE_SWOOP", attacker = e, iFrames = 26, knockback = 12, audioMod = audioMod, cam = cam
        })
      end
      e.gargoyleTimer = (e.gargoyleTimer or 18) - dtStep
      if e.gargoyleTimer <= 0 then
        e.gargoyleState = "RECOVER"
        e.gargoyleTimer = 32
      end
      return

    elseif st == "SHARD_WINDUP" then
      e.elevZ = 22
      e.shardAngle = baseAng
      e.facing = (cos(baseAng) >= 0) and 1 or -1
      e.gargoyleTimer = (e.gargoyleTimer or 36) - dtStep
      if e.gargoyleTimer <= 0 then
        local dmg = max(1, math.floor((e.dmg or 13) * 0.85 + 0.5))
        local shotAng = e.shardAngle or baseAng
        spawnEnemyBullet(world, e.x, e.y, shotAng, 4.6, dmg, "#ff4757", 6.5, "BLOOD_DAGGER", { knockback = 7.5, angle = shotAng, owner = e })
        combat.addHitParticles(world, e.x, e.y, "#ff4757", 8)
        if audioMod and audioMod.play then audioMod.play("shoot") end
        e.gargoyleState = "RECOVER"
        e.gargoyleTimer = 36
      end
      return

    else -- "RECOVER"
      e.elevZ = (e.elevZ or 18) + (18 - (e.elevZ or 18)) * min(1, 0.14 * dtStep)
      e.gargoyleTimer = (e.gargoyleTimer or 28) - dtStep
      if e.gargoyleTimer <= 0 then
        e.gargoyleState = "ORBIT"
        e.gargoyleCd = 210 + random(0, 75)
        if random() < 0.5 then e.gargoyleOrbitSign = -(e.gargoyleOrbitSign or 1) end
      end
      return
    end

  elseif t == "MAGMA_SLAG" then
    local dtStep = dt60 or 1
    local baseAng = atan2(dy, dx)
    e.aimAngle = baseAng
    if abs(dx) > 1.0 then e.facing = (dx >= 0) and 1 or -1 end

    if e.slagState == "IGNITE" then
      e.x = e.x + nx * moveSpd * 0.32 * dtStep
      e.y = e.y + ny * moveSpd * 0.32 * dtStep
      e.slagFuse = (e.slagFuse or 28) - dtStep
      if random() < 0.35 then
        combat.addHitParticles(world, e.x, e.y, "#ff9f1a", 1)
      end
      if e.slagFuse <= 0 then
        if dist <= 68 then
          combat.applyPlayerDamage(world, player, 34, {
            source = "MAGMA_SLAG_BLAST", attacker = e, iFrames = 24, knockback = 14, audioMod = audioMod, cam = cam
          })
        end
        if world and world.bossShockwaves then
          world.bossShockwaves[#world.bossShockwaves + 1] = {
            x = e.x, y = e.y, radius = 12, maxRadius = 70, speed = 5.5,
            damage = 0, color = "#ff6b35", colorRgb = "255, 107, 53", hitPlayer = true,
          }
        end
        combat.addHitParticles(world, e.x, e.y, "#ff6b35", 16)
        combat.addHitParticles(world, e.x, e.y, "#ffd272", 8)
        if cam and cam.triggerShake then cam.triggerShake(6) end
        if audioMod and audioMod.play then audioMod.play("fire_hit"); audioMod.play("shatter") end
        e.explodedNaturally = true
        e.hp = 0
        e.dead = true
      end
      return
    else
      local wobble = sin((world.frameCount or 0) * 0.14 + (e.seed or 0)) * 0.18
      local effAng = crowdFlanking.applyObstacleAvoidance(e, baseAng + wobble, world, dtStep)
      e.moveAngle = effAng
      e.x = e.x + cos(effAng) * moveSpd * dtStep
      e.y = e.y + sin(effAng) * moveSpd * dtStep
      if dist <= 68 then
        e.slagState = "IGNITE"
        e.slagFuseMax = e.slagFuseMax or 28
        e.slagFuse = e.slagFuseMax
        combat.addHitParticles(world, e.x, e.y, "#ffd272", 6)
        if audioMod and audioMod.play then audioMod.play("charge") end
      end
      return
    end

  elseif t == "CHAIN_FLAYER" then
    local hookAlive = e.activeChainHook and (e.activeChainHook.life or 0) > 0
    if hookAlive then
      e.hookWindup = false
      local hdx = e.activeChainHook.x - e.x
      if abs(hdx) > 4 then e.facing = (hdx >= 0) and 1 or -1 end
    else
      e.activeChainHook = nil
      e.specialCd = (e.specialCd or 110) - dt60
      if e.specialCd > 0 and e.specialCd <= 20 and dist <= 280 then
        e.hookWindup = true
        if abs(dx) > 1 then e.facing = (dx >= 0) and 1 or -1 end
      else
        e.hookWindup = false
      end
      if e.specialCd <= 0 and dist <= 280 then
        e.specialCd = 150
        e.hookWindup = false
        if abs(dx) > 1 then e.facing = (dx >= 0) and 1 or -1 end
        local pR = e.radius or 16
        local hx = e.x + (e.facing or 1) * pR * 0.68
        local hy = e.y + pR * (-0.02)
        local b = spawnEnemyBullet(world, hx, hy, atan2(player.y - hy, player.x - hx), 5.8, e.dmg or 12, "#dfe4ea", 7, "CHAIN_HOOK", {
          parentEntity = e,
          owner = e,
          parentX = hx,
          parentY = hy,
          anchorLocalX = 0.68,
          anchorLocalY = -0.02,
        })
        e.activeChainHook = b
      end
    end

  elseif t == "CRYPT_WEAVER" then
    e.specialCd = (e.specialCd or 120) - dt60
    if e.specialCd <= 0 and dist <= 260 then
      e.specialCd = 165
      spawnEnemyBullet(world, e.x, e.y, atan2(dy, dx), 4.6, e.dmg or 10, "#b2bec3", 7, "WEB_COCOON", { owner = e })
    end

  elseif t == "SPLITTER_MINI" then
    local ls = e.leapState or "none"
    if ls == "windup" then
      e.leapTimer = (e.leapTimer or 0) + dt60
      if e.leapTimer >= (e.leapDuration or 12) then
        e.leapState = "jumping"
        e.leapTimer = 0
        e.leapDuration = 14
        e.leapSpeed = (e.speed or 2.2) * 3.4
        e.jumpMaxZ = 22
      end
      return
    elseif ls == "jumping" then
      e.leapTimer = (e.leapTimer or 0) + dt60
      local dur = max(1, e.leapDuration or 14)
      local lp = min(1, e.leapTimer / dur)
      e.jumpZ = sin(lp * PI) * (e.jumpMaxZ or 22)
      local lAng = e.leapAngle or atan2(dy, dx)
      e.moveAngle = lAng
      e.x = e.x + cos(lAng) * (e.leapSpeed or 7.2) * dt60
      e.y = e.y + sin(lAng) * (e.leapSpeed or 7.2) * dt60
      if e.leapTimer >= dur then
        e.jumpZ = 0
        e.leapState = "landing"
        e.leapTimer = 0
        e.leapDuration = 8
        e.landingSplashTimer = 16
      end
      return
    elseif ls == "landing" then
      e.leapTimer = (e.leapTimer or 0) + dt60
      if e.leapTimer >= (e.leapDuration or 8) then
        e.leapState = "none"
        e.leapTimer = 0
        e.leapCooldown = 45 + random(0, 35)
      end
      return
    else
      e.leapCooldown = (e.leapCooldown or 45) - dt60
      if e.leapCooldown <= 0 and dist <= 210 and dist > 48 then
        e.leapState = "windup"
        e.leapTimer = 0
        e.leapDuration = 12
        e.leapAngle = atan2(dy, dx)
        e.leapSpeed = (e.speed or 2.2) * 3.4
        return
      end
    end
  end

  -- HTML5 BAT Swarm IA: double-harmonic flutter, individual dive threshold (+35% spd) & aerial crowd flanking
  if t == "BAT" then
    local fc = (world and world.frameCount) or 0
    local baseAng = atan2(dy, dx)
    local threshold = e.diveThreshold or 135
    local isDive = (dx * dx + dy * dy) < (threshold * threshold)
    local diveBonus = isDive and 1.35 or 1.0
    local phase = e.phaseOffset or 0
    local freq = e.wobbleFreq or 0.12
    local amp = e.wobbleAmp or 0.35
    local flutter = sin(fc * freq + phase) * amp + sin(fc * 0.23 + phase * 2.3) * (amp * 0.32)
    local flankedAng = crowdFlanking.applyCrowdFlanking(e, baseAng, world, player, dt60)
    local flankOff = flankedAng - baseAng
    local swayWeight = isDive and 0.35 or 1.0
    local effAng = baseAng + (flutter + flankOff) * swayWeight
    e.moveAngle = effAng
    if abs(cos(effAng)) > 0.1 then e.facing = (cos(effAng) >= 0) and 1 or -1 end
    local inCombatLock = combat.updateEnemyMeleeState(world, player, e, dist, dt60, { audioMod = audioMod, cam = cam })
    if not inCombatLock then
      e.x = e.x + cos(effAng) * moveSpd * diveBonus * dt60
      e.y = e.y + sin(effAng) * moveSpd * diveBonus * dt60
    end
    return
  end

  -- Ranged shooters / casters
  if e.noMelee then
    local preferDist = ((t == "SNIPER_CULTIST") and 340 or 230) + (e.preferDistJitter or 0)
    e.rangedCd = (e.rangedCd or 75) - dt60
    local aimAng = atan2(dy, dx)

    if t == "SNIPER_CULTIST" and dist <= 460 then
      local sAng = e.showcaseAimAngle or aimAng
      e.sniperAimAngle = sAng
      e.aimAngle = sAng
      if abs(cos(sAng)) > 0.08 then
        e.facing = (cos(sAng) >= 0) and 1 or -1
      end
      if not e.showcaseRole then
        e.sniperCharge = max(0, min(1, 1 - e.rangedCd / 108))
      end
    elseif t == "FORGE_PYREGUARD" then
      local fAng = e.showcaseAimAngle or aimAng
      e.flameAngle = fAng
      e.aimAngle = fAng
      if abs(cos(fAng)) > 0.08 then
        e.facing = (cos(fAng) >= 0) and 1 or -1
      end
      if e.flameState == "firing" then
        e.flameFireTimer = (e.flameFireTimer or 24) - dt60
        e.flameTimer = 0
        if e.flameFireTimer <= 0 then e.flameState = "chase" end
      elseif dist <= 130 and e.rangedCd <= 23 then
        e.flameState = "aim"
        e.flameTimer = max(0, e.rangedCd)
      else
        e.flameState = "chase"
        e.flameTimer = 0
      end
    elseif t == "SHOOTER" then
      local fireAng = e.showcaseAimAngle or aimAng
      e.aimAngle = fireAng
      if abs(cos(fireAng)) > 0.08 then
        e.facing = (cos(fireAng) >= 0) and 1 or -1
      end
      e.shootTimer = (e.shootTimer or 0) + dt60
      if (e.burstRemaining or 0) > 0 then
        e.burstCd = (e.burstCd or 0) - dt60
        if e.burstCd <= 0 then
          e.burstCd = 8
          e.burstRemaining = e.burstRemaining - 1
          -- Spawn directly at the cannon's muzzle tip along fireAng (+2px past muzzle brake)
          local muzzleDist = (e.radius or 14) * 1.62 + 8
          local mx = e.x + cos(fireAng) * muzzleDist
          local my = e.y + sin(fireAng) * muzzleDist
          spawnEnemyBullet(world, mx, my, fireAng, 2.4, e.dmg or 10, e.color or "#ff5944", 5, "TECH", { owner = e, life = 260 })
          combat.addHitParticles(world, mx, my, "#ff7f50", 2)
          combat.addHitParticles(world, mx, my, "#ffffff", 1)
        end
      end
    elseif t == "NECRO" then
      e.aimAngle = aimAng
      if abs(dx) > 2 then e.facing = (dx >= 0) and 1 or -1 end
      e.shadowBoltTimer = (e.shadowBoltTimer or 0) + dt60
      e.summonTimer = (e.summonTimer or 0) + dt60
    end

    if e.rangedCd <= 0 and dist <= 460 then
      -- Never set combatState="WINDUP" on ranged mobs (noMelee skips melee reset and would stick forever)
      e.rangedCastTimer = 18
      e.rangedCd = (t == "SNIPER_CULTIST" and 130 or 95) + random(0, 30)
      if t == "SHOOTER" then
        e.shootTimer = 0
        e.burstRemaining = 3
        e.burstCd = 0
      elseif t == "TOLL_BELLRINGER" then
        if abs(dx) > 2 then e.facing = (dx >= 0) and 1 or -1 end
        e.bellTimer = 96
        local er = e.radius or 15
        local bx = e.x + (e.facing or 1) * 0.72 * er
        local by = e.y + 0.06 * er
        spawnEnemyBullet(world, bx, by, aimAng, 4.4, e.dmg or 10, "#ffd54f", 5.5, "BELL_WAVE", { owner = e })
      elseif t == "MIRROR_BANSHEE" then
        if not e.isDecoy then
          if abs(dx) > 2 then e.facing = (dx >= 0) and 1 or -1 end
          local er = e.radius or 13
          local mx = e.x + (e.facing or 1) * 0.78 * er
          local my = e.y - 0.14 * er
          spawnEnemyBullet(world, mx, my, aimAng, 4.4, e.dmg or 10, "#8be7ff", 5, "MIRROR_SHARD", { owner = e })
        end
      elseif t == "SNIPER_CULTIST" then
        local fireAng = e.sniperAimAngle or aimAng
        local er = e.radius or 14
        local pivY = e.y - 0.10 * er
        local tipDist = 1.40 * er
        local ax = e.x + cos(fireAng) * tipDist
        local ay = pivY + sin(fireAng) * tipDist
        e.sniperCharge = 0
        spawnEnemyBullet(world, ax, ay, fireAng, 7.2, (e.dmg or 14) * 1.25, "#a29bfe", 6, "SNIPER_ARROW", { owner = e })
      elseif t == "PLAGUE_APOTHECARY" or t == "FORGE_PYREGUARD" then
        if t == "FORGE_PYREGUARD" then
          e.flameState = "firing"
          e.flameFireTimer = 24
        end
        if world.telegraphZones then
          world.telegraphZones[#world.telegraphZones + 1] = {
            x = player.x, y = player.y, radius = 48, timer = 0, duration = 40,
            dmg = e.dmg or 12, color = (t == "PLAGUE_APOTHECARY") and "#2ecc71" or "#e67e22",
            spawnPuddle = true, puddleDmg = 7, owner = e
          }
        end
      elseif t == "NECRO" then
        local wDef = waves.getWaveProgress(world.hordeSeconds or 0)
        local waveCap = (wDef and wDef.maxEnemies) or 110
        if (e.summonTimer or 0) >= 125 and spawnerMod and spawnerMod.spawnEnemy and #world.enemies < waveCap then
          e.summonTimer = 0
          spawnerMod.spawnEnemy(world, worldMod, "ZOMBIE", e.x + cos(aimAng) * 28, e.y + sin(aimAng) * 28, { emergeTimer = 42, emergeDuration = 42 })
        else
          e.shadowBoltTimer = 0
          local er = e.radius or 15
          local pivY = e.y - 0.32 * er
          local tipDist = 1.44 * er
          local mx = e.x + cos(aimAng) * tipDist
          local my = pivY + sin(aimAng) * tipDist
          spawnEnemyBullet(world, mx, my, aimAng, 4.0, e.dmg or 10, "#9b59b6", 6.5, "SHADOW_ORB", { owner = e })
        end
      elseif t == "RUNE_SCRIBE" then
        if abs(dx) > 2 then e.facing = (dx >= 0) and 1 or -1 end
        local er = e.radius or 15
        local gx = e.x + (e.facing or 1) * 0.58 * er
        local gy = e.y + 0.02 * er
        for s = -1, 1 do
          spawnEnemyBullet(world, gx, gy, aimAng + s * 0.25, 3.8, e.dmg or 10, "#70a1ff", 5.5, "RUNE_BOLT", { owner = e })
        end
      end
    end

    -- Strafe / kite gently around individualized preferred distance with flankBias direction & obstacle avoidance
    local strafeSign = (e.flankBias and e.flankBias ~= 0) and e.flankBias or 1
    local moveAng = aimAng
    if dist < preferDist * 0.8 then
      moveAng = aimAng + PI
    elseif dist <= preferDist * 1.15 then
      moveAng = aimAng + strafeSign * (PI * 0.5)
    else
      moveAng = crowdFlanking.applyCrowdFlanking(e, aimAng, world, player, dt60)
    end
    moveAng = crowdFlanking.applyObstacleAvoidance(e, moveAng, world, dt60)
    local strafeScale = (dist >= preferDist * 0.8 and dist <= preferDist * 1.15) and 0.65 or ((dist < preferDist * 0.8) and 0.70 or 1.0)
    e.moveAngle = moveAng
    e.x = e.x + cos(moveAng) * moveSpd * strafeScale * dt60
    e.y = e.y + sin(moveAng) * moveSpd * strafeScale * dt60
    return
  end

  -- Crawler locomotion subtle weave + crowd flanking + obstacle steering + trail drop
  if e.isCrawler then
    local baseAng = atan2(dy, dx)
    local flankedAng = crowdFlanking.applyCrowdFlanking(e, baseAng, world, player, dt60)
    local weave = sin((world.frameCount or 0) * 0.18 + (e.crawlPhaseOffset or 0)) * 0.35
    local effAng = crowdFlanking.applyObstacleAvoidance(e, flankedAng + weave, world, dt60)
    nx, ny = cos(effAng), sin(effAng)
    e.moveAngle = effAng
    if t == "TRAIL_CRAWLER" then
      e.specialCd = (e.specialCd or 65) - dt60
      if e.specialCd <= 0 and world.acidPuddles then
        e.specialCd = 75
        world.acidPuddles[#world.acidPuddles + 1] = {
          x = e.x, y = e.y, radius = 26, life = 130, maxLife = 130,
          isEnemy = true, isCaustic = true, isFire = false, dmg = 6, tickTimer = 0, color = "#2ecc71"
        }
      end
    end
    local inCombatLock = combat.updateEnemyMeleeState(world, player, e, dist, dt60, { audioMod = audioMod, cam = cam })
    if not inCombatLock then
      e.x = e.x + nx * moveSpd * dt60
      e.y = e.y + ny * moveSpd * dt60
    end
    return
  end

  -- Melee state machine (windup / strike / recovery) + HTML5 organic sway, crowd flanking & obstacle avoidance
  local inCombatLock = combat.updateEnemyMeleeState(world, player, e, dist, dt60, { audioMod = audioMod, cam = cam })
  if not inCombatLock then
    local fc = (world and world.frameCount) or 0
    local baseAng = atan2(ny, nx)
    local flankedAng = crowdFlanking.applyCrowdFlanking(e, baseAng, world, player, dt60)
    local freq = (e.wobbleFreq or 0.08) * 0.45
    local ampMult = e.isFirmVanguard and 0.20 or 0.85
    local amp = (e.wobbleAmp or 0.14) * ampMult
    local sway = sin(fc * freq + (e.phaseOffset or 0)) * amp
    local effAng = flankedAng + sway
    if dist < 36 then
      local w = max(0, (dist - 14) / 22)
      effAng = baseAng + (effAng - baseAng) * w
    end
    effAng = crowdFlanking.applyObstacleAvoidance(e, effAng, world, dt60)
    e.moveAngle = effAng
    e.x = e.x + cos(effAng) * moveSpd * dt60
    e.y = e.y + sin(effAng) * moveSpd * dt60
  end
end

return M
