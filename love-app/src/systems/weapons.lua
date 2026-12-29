-- Active Weapons, Synergies, Spinning Axes, Aura & Orbitals simulation
-- Faithful to src/entities/player/weapons.js and src/systems/weapons.js

local groundCracks = require("src.render.groundCracks")
local kragdorUlt = require("src.render.kragdorUlt")
local ignisUlt = require("src.render.ignisUlt")
local arenaObstacles = require("src.world.arenaObstacles")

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

local function distToSegment(px, py, x1, y1, x2, y2)
  local vx = x2 - x1
  local vy = y2 - y1
  local l2 = vx * vx + vy * vy
  if l2 <= 0.0001 then
    local dx = px - x1
    local dy = py - y1
    return sqrt(dx * dx + dy * dy), 0
  end
  local t = ((px - x1) * vx + (py - y1) * vy) / l2
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  local projX = x1 + t * vx
  local projY = y1 + t * vy
  local dx = px - projX
  local dy = py - projY
  return sqrt(dx * dx + dy * dy), t
end

local function rollCrit(player, baseDmg)
  if (player.kaelCritBuffTimer or 0) > 0 or (player.invisTimer or 0) > 0 or random() < (player.critChance or 0.1) then
    return baseDmg * (player.critMult or 1.5), true
  end
  return baseDmg * (player.nonCritDamageMult or 1.0), false
end

local function isValidTarget(e)
  if not e or e.dead or (e.hp or 0) <= 0 or e.isTargetable == false or (e.emergeTimer or 0) > 0 then
    return false
  end
  if e.isBoss and (e.actionState == "SPAWN_INTRO" or e.actionState == "DEATH_COLLAPSE" or e.mistState == "DASHING" or e.isTargetable == false) then
    return false
  end
  if e.isBossSubTarget then
    local pb = e.parentBoss
    if e.active == false or e.isTargetable == false or (pb and (pb.actionState == "SPAWN_INTRO" or pb.actionState == "DEATH_COLLAPSE" or pb.isTargetable == false)) then
      return false
    end
  end
  return true
end

local function findNearestEnemyInRange(world, px, py, maxRange, cam, preferLOS)
  local enemies = world and world.enemies
  if not enemies or #enemies == 0 then return nil end

  local rangeSq = maxRange * maxRange
  local halfW = ((cam and cam.camViewW) or 960) * 0.5
  local halfH = ((cam and cam.camViewH) or 640) * 0.5
  local screenMargin = 20
  local maxOffX = halfW - screenMargin
  local maxOffY = halfH - screenMargin

  local theme = preferLOS and world.arenaTheme or nil
  local useLOS = preferLOS and arenaObstacles.isThemeEnabled(theme)

  local bestEnemy, bestLosEnemy = nil, nil
  local bestSubTarget, bestLosSub = nil, nil
  local bestDistSq, bestLosDistSq = rangeSq, rangeSq
  local bestSubDistSq, bestLosSubDistSq = rangeSq, rangeSq

  local grid = world.grid
  local buf, n
  if grid and grid.getNeighborIndices then
    buf, n = grid:getNeighborIndices(px, py, maxRange)
  else
    n = #enemies
  end

  for k = 1, n do
    local e = buf and enemies[buf[k]] or enemies[k]
    if isValidTarget(e) then
      local inView = true
      if not e.isBoss and not e.isMiniBoss and not e.isBossSubTarget then
        if abs(e.x - px) > maxOffX or abs(e.y - py) > maxOffY then
          inView = false
        end
      end
      if inView then
        local dx = e.x - px
        local dy = e.y - py
        local dSq = dx * dx + dy * dy
        if dSq <= rangeSq then
          if e.isBossSubTarget and not e.isBossBodyNode then
            if useLOS and arenaObstacles.hasLineOfSight(theme, px, py, e.x, e.y) then
              if not bestLosSub or dSq < bestLosSubDistSq then
                bestLosSubDistSq = dSq
                bestLosSub = e
              end
            elseif not bestSubTarget or dSq < bestSubDistSq then
              bestSubDistSq = dSq
              bestSubTarget = e
            end
          else
            if useLOS and arenaObstacles.hasLineOfSight(theme, px, py, e.x, e.y) then
              if not bestLosEnemy or dSq < bestLosDistSq then
                bestLosDistSq = dSq
                bestLosEnemy = e
              end
            elseif not bestEnemy or dSq < bestDistSq then
              bestDistSq = dSq
              bestEnemy = e
            end
          end
        end
      end
    end
  end

  if bestLosSub then return bestLosSub, sqrt(bestLosSubDistSq) end
  if bestSubTarget then return bestSubTarget, sqrt(bestSubDistSq) end
  if bestLosEnemy then return bestLosEnemy, sqrt(bestLosDistSq) end
  if bestEnemy then return bestEnemy, sqrt(bestDistSq) end
  return nil
end

local function fireHammer(world, player, w, aimAng, audioMod, cam, combat, onDeathFn)
  local evolved = not not player.evolvedHammer
  local cnt = w.count or 1
  local radius = (evolved and 96 or 76) + (cnt - 1) * 12 + (w.impactCount or 0) * 6
  local fissureReach = (evolved and 128 or (78 + (cnt - 1) * 12))
  local slamDist = 42 + (cnt - 1) * 6
  local cx = player.x + cos(aimAng) * slamDist
  local cy = player.y + sin(aimAng) * slamDist

  -- Visual slam arc + ground crater
  world.bullets[#world.bullets + 1] = {
    type = "HAMMER_SLAM",
    x = cx,
    y = cy,
    angle = aimAng,
    radius = radius,
    isEvolved = evolved,
    life = 22,
    maxLife = 22,
  }
  local swingDur = max(18, min(32, floor((w.cooldown or 48) * 0.78)))
  player.hammerAttackMax = swingDur
  player.hammerAttackTimer = swingDur
  groundCracks.addGroundCrater(cx, cy, aimAng, fissureReach, cnt, evolved, player.damage)
  if audioMod and audioMod.play then audioMod.play("hammer_slam") end
  if cam and cam.triggerShake then cam.triggerShake(evolved and 7 or 4.5) end

  -- Instant AoE impact + shield stagger + bullet cancel
  local dmgMult = (w.damageMult or 1.0) * (evolved and 2.8 or 2.0)
  local hitCount = 0
  local stamp = combat.nextAoeHitStamp()
  local hBuf, hN = world.grid:getNeighborIndices(cx, cy, radius + 35)
  for k = 1, hN do
    local e = world.enemies[hBuf[k]]
    if isValidTarget(e) then
      local root = combat.getDamageTarget(e)
      if root._aoeHitStamp ~= stamp then
        local dx = e.x - cx
        local dy = e.y - cy
        local dist = sqrt(dx * dx + dy * dy)
        local er = e.radius or 12
        if dist <= radius + er then
          root._aoeHitStamp = stamp
          local sweetSpot = (dist <= radius * 0.45) and 1.35 or 1.0
          local typeMult = (e.baseType == "GOLEM" or e.baseType == "BASALT_GARGOYLE" or (e.isBossSubTarget and not e.isBossBodyNode)) and 2.0 or 1.0
          local bossAdr = (root.isBoss and sqrt((player.x - e.x)^2 + (player.y - e.y)^2) <= 130) and 1.25 or 1.0
          local dmg, isCrit = rollCrit(player, player.damage * dmgMult * sweetSpot * typeMult * bossAdr)
          local d = max(1, dist)
          -- Stagger frontal shields
          if (root.shieldHp or 0) > 0 then
            root.shieldStaggerTimer = max(root.shieldStaggerTimer or 0, 45)
          end
          combat.applyEnemyDamage(world, player, e, dmg, 14.0, dx / d, dy / d, isCrit, audioMod, "HAMMER", onDeathFn)
          hitCount = hitCount + 1
        end
      end
    end
  end

  -- Cancel non-boss enemy bullets within radius + 15
  local cancelR2 = (radius + 15) * (radius + 15)
  local ebList = world.enemyBullets
  for i = #ebList, 1, -1 do
    local b = ebList[i]
    if b and not b.isBoss then
      local dx = b.x - cx
      local dy = b.y - cy
      if dx * dx + dy * dy <= cancelR2 then
        combat.addHitParticles(world, b.x, b.y, "#f1c40f", 3)
        table.remove(ebList, i)
      end
    end
  end

  if hitCount > 0 and audioMod and audioMod.play then
    audioMod.play("hammer_hit")
  end
end

local function fireSword(world, player, w, aimAng, audioMod)
  local evolved = not not player.evolvedSword
  local volley = evolved and 6 or (w.count or 1)
  local spread = 0.22
  local spd = (evolved and 12.0 or 9.2) * (w.flightSpeedBonus or 1.0)
  local r = evolved and 9 or 5
  local life = evolved and 68 or 52
  local pierce = evolved and 4 or 2
  local spectral = (player.invisTimer or 0) > 0
  local dmg = player.damage * (w.damageMult or 1.0) * (evolved and 1.6 or 1.1)

  for i = 1, volley do
    local offset = (i - (volley + 1) * 0.5) * spread
    local ang = aimAng + offset
    world.bullets[#world.bullets + 1] = {
      type = "SWORD",
      x = player.x + cos(ang) * 16,
      y = player.y + sin(ang) * 16,
      vx = cos(ang) * spd,
      vy = sin(ang) * spd,
      angle = ang,
      radius = r,
      damage = dmg,
      pierce = pierce,
      hitIds = {},
      isEvolved = evolved,
      isSpectral = spectral,
      knockback = 4.5,
      life = life,
      maxLife = life,
      trail = {},
      trailAcc = 0,
    }
  end
  player.swordAttackTimer = 22
  player.swordAttackMax = 22
  player.swordComboHand = ((player.swordComboHand or 0) + 1) % 2
  if audioMod and audioMod.play then audioMod.play("blade_throw") end
end

local function fireStaff(world, player, w, aimAng, audioMod)
  local evolved = not not player.evolvedStaff
  local volley = evolved and max(w.count or 1, 4) or (w.count or 1)
  local spread = 0.18
  local spd = evolved and 12.0 or 10.2
  local r = evolved and 12 or 9
  local life = 55
  local pierce = (player.staffPierceBonus or 0) + (evolved and 5 or 2)
  local dmg = player.damage * (w.damageMult or 1.0) * (evolved and 1.7 or 1.25)

  for i = 1, volley do
    local offset = (i - (volley + 1) * 0.5) * spread
    local ang = aimAng + offset
    world.bullets[#world.bullets + 1] = {
      type = "STAFF",
      x = player.x + cos(ang) * 14,
      y = player.y - 4 + sin(ang) * 14,
      vx = cos(ang) * spd,
      vy = sin(ang) * spd,
      angle = ang,
      radius = r,
      damage = dmg,
      pierce = pierce,
      hitIds = {},
      isEvolved = evolved,
      knockback = 4.5,
      life = life,
      maxLife = life,
      trail = {},
      trailAcc = 0,
    }
  end
  player.staffCastTimer = 11
  if audioMod and audioMod.play then audioMod.play("fire_cast") end
end

local function firePotion(world, player, w, aimAng, target, audioMod)
  local evolved = not not player.evolvedPotion
  local cnt = w.count or 1
  local gravity = 0.24
  local puddleR = 42 * (1 + (w.potencyCount or 0) * 0.05) * (evolved and 1.45 or 1.0)
  local puddleDur = evolved and 340 or 280
  local baseDmg = player.damage * (w.damageMult or 1.0) * (evolved and 1.0 or 0.65)

  for f = 1, cnt do
    local tx, ty
    if f == 1 and target then
      local dx = target.x - player.x
      local dy = target.y - player.y
      local dist = max(1, sqrt(dx * dx + dy * dy))
      local flight = max(18, min(42, floor(dist / 7.2)))
      -- Velocity leading for non-bosses
      if not target.isBoss then
        local leadDist = min(sqrt((target.vx or 0)^2 + (target.vy or 0)^2) * flight * 0.88, dist * 0.75)
        local moveAng = atan2(target.vy or 0, target.vx or 0)
        tx = target.x + cos(moveAng) * leadDist
        ty = target.y + sin(moveAng) * leadDist
      else
        tx, ty = target.x, target.y
      end
    else
      local spreadAng = aimAng + (f - (cnt + 1) * 0.5) * 0.55 + (random() - 0.5) * 0.25
      local dist = 135 + random() * 85
      tx = player.x + cos(spreadAng) * dist
      ty = player.y + sin(spreadAng) * dist
    end

    local dx = tx - player.x
    local dy = ty - player.y
    local dist = sqrt(dx * dx + dy * dy)
    local flight = max(18, min(42, floor(dist / 7.2)))
    local flaskDmg = (f == 1) and baseDmg or (baseDmg * 0.40)

    world.bullets[#world.bullets + 1] = {
      type = "POTION",
      x = player.x,
      y = player.y,
      vx = dx / flight,
      vy = (dy / flight) - (0.5 * gravity * flight),
      gravity = gravity,
      targetX = tx,
      targetY = ty,
      radius = 8,
      damage = flaskDmg,
      puddleRadius = puddleR,
      puddleDuration = puddleDur,
      isEvolved = evolved,
      life = flight,
      maxLife = flight,
      angle = 0,
      trail = {},
      trailAcc = 0,
    }
  end
  player.potionThrowTimer = 24
  player.potionThrowMax = 24
  if audioMod and audioMod.play then audioMod.play("potion_throw") end
end

function M.fireWeapons(world, player, playerMod, dt60, audioMod, cam, combat, onDeathFn, inputState)
  if not world or not player or world.isGameOver then return end
  local weapons = player.weapons or {}
  local enemies = world.enemies
  local hasEnemies = enemies and #enemies > 0

  for i = 1, #weapons do
    local w = weapons[i]
    w.timer = (w.timer or 0) + dt60
    local cd = w.cooldown or 30
    -- Haste cap guard + Knight Berserk / Alchemist frenzy
    if (player.alchemistBuffTimer or 0) > 0 and w.type == "POTION" then
      cd = cd * 0.78
    end

    if w.timer >= cd then
      if w.type == "AXE" or not hasEnemies or (w.type == "STAFF" and (player.ignisBeamTimer or 0) > 0) then
        w.timer = cd
      else
        local range = 320
        if w.type == "POTION" then
          range = 312
        elseif w.type == "HAMMER" then
          range = player.evolvedHammer and 140 or (90 + ((w.count or 1) - 1) * 12)
        elseif w.type == "SWORD" then
          range = 300
        elseif w.type == "STAFF" then
          range = 340
        end

        local preferLOS = (w.type == "STAFF" or w.type == "SWORD")
        local target = findNearestEnemyInRange(world, player.x, player.y, range, cam, preferLOS)
        if target then
          w.timer = 0
          local aimAng = atan2(target.y - player.y, target.x - player.x)

          if (w.type == "HAMMER" or w.type == "STAFF") and (player.dashDuration or 0) <= 0 and (player.ignisBeamTimer or 0) <= 0 then
            player.facing = (target.x >= player.x) and 1 or -1
          end

          if w.type == "HAMMER" then
            player.hammerAngle = aimAng
            fireHammer(world, player, w, aimAng, audioMod, cam, combat, onDeathFn)
          elseif w.type == "SWORD" then
            fireSword(world, player, w, aimAng, audioMod)
          elseif w.type == "STAFF" then
            fireStaff(world, player, w, aimAng, audioMod)
          elseif w.type == "POTION" then
            firePotion(world, player, w, aimAng, target, audioMod)
          end
        else
          w.timer = cd -- Hold ready until a valid target enters range
        end
      end
    end
  end
end

function M.updateSpinningAxes(world, player, dt60, audioMod, combat, onDeathFn)
  if not world or not player or (player.axeCount or 0) <= 0 then return end
  if (player.axeBossHealCd or 0) > 0 then
    player.axeBossHealCd = max(0, player.axeBossHealCd - dt60)
  end

  local count = player.evolvedAxe and 4 or (player.axeCount or 1)
  local effectiveRadius = player.axeRadius or 56
  if (player.axeDrawTimer or 0) > 0 then
    local drawMax = max(1, player.axeDrawMax or 58)
    local drawP = 1 - (player.axeDrawTimer / drawMax)
    if drawP < 0.60 then
      return
    elseif drawP < 0.86 then
      local spU = (drawP - 0.60) / (0.86 - 0.60)
      local spE = 1 - (1 - spU) ^ 3
      local handR = min(effectiveRadius, 26.5)
      effectiveRadius = handR + (effectiveRadius - handR) * spE
    end
  end
  local hitRadius = player.evolvedAxe and 28 or 22
  local ebList = world.enemyBullets
  local enemies = world.enemies

  for i = 0, count - 1 do
    local ang = (player.axeAngle or 0) + (i * (TAU / count))
    local ax = player.x + cos(ang) * effectiveRadius
    local ay = player.y + sin(ang) * effectiveRadius

    -- Parry non-boss/non-massive bullets at the axe head
    for bIdx = #ebList, 1, -1 do
      local eb = ebList[bIdx]
      if eb then
        local dx = eb.x - ax
        local dy = eb.y - ay
        local cutR = hitRadius + (eb.radius or 6)
        if dx * dx + dy * dy < cutR * cutR then
          combat.addHitParticles(world, eb.x, eb.y, "#f1c40f", 5)
          if audioMod and audioMod.play then audioMod.play("parry_slice") end
          table.remove(ebList, bIdx)
        end
      end
    end

    -- Check segment (player -> axe head)
    local aBuf, aN = world.grid:getNeighborIndices(player.x, player.y, effectiveRadius + hitRadius + 45)
    for k = 1, aN do
      local e = enemies[aBuf[k]]
      local root = combat.getDamageTarget(e)
      if e and not e.dead and e.hp > 0 and (root.axeHitCd or 0) <= 0 and e.isTargetable ~= false and (e.emergeTimer or 0) <= 0 then
        local dSeg, t = distToSegment(e.x, e.y, player.x, player.y, ax, ay)
        if dSeg < (e.radius or 14) + hitRadius then
          local outer = (t > 0.65) and 1.0 or 0.5
          local rawDmg = player.damage * (player.axeDamageMult or 1.0) * (player.evolvedAxe and 1.6 or 1.2) * outer
          if (player.berserkTimer or 0) > 0 then rawDmg = rawDmg * 1.35 end
          if root.isBoss and sqrt((player.x - e.x)^2 + (player.y - e.y)^2) <= 130 then
            rawDmg = rawDmg * 1.25
          end
          local dmg, isCrit = rollCrit(player, rawDmg)
          local rx, ry = e.x - player.x, e.y - player.y
          local rd = max(1, sqrt(rx * rx + ry * ry))
          root.axeHitCd = player.evolvedAxe and 10 or 14
          combat.applyEnemyDamage(world, player, e, dmg, 4.0, rx / rd, ry / rd, isCrit, audioMod, "AXE", onDeathFn)
          if audioMod and audioMod.play then audioMod.play("axe_cleave") end

          -- Kragdor Bloodthirst heal
          if root.isBoss then
            if (player.axeBossHealCd or 0) <= 0 then
              player.axeBossHealCd = 36
              player.hp = min(player.maxHp, player.hp + max(1, floor(player.maxHp * 0.005)))
            end
          else
            player.axeHitCount = (player.axeHitCount or 0) + 1
            if player.axeHitCount >= 18 then
              player.axeHitCount = 0
              player.hp = min(player.maxHp, player.hp + 1)
            end
          end
        end
      end
    end
  end
end

function M.updateAuraAndOrbitals(world, player, dt60, audioMod, combat, onDeathFn)
  if not world or not player or world.isGameOver then return end

  -- Aura tick damage + evolved vampiric heal
  if (player.auraLvl or 0) > 0 or player.evolvedAura then
    local interval = player.evolvedAura and 18 or 26
    player.auraTimer = (player.auraTimer or 0) + dt60
    if player.auraTimer >= interval then
      player.auraTimer = player.auraTimer - interval
      player.auraTickFlash = 1.0
      local lvl = max(1, player.auraLvl or 1)
      local auraR = (player.evolvedAura and 150 or 65) + lvl * 18
      local baseDmg = player.damage * (player.evolvedAura and 0.85 or (0.45 * lvl))
      local hitAny = false
      local stamp = combat.nextAoeHitStamp()
      local auBuf, auN = world.grid:getNeighborIndices(player.x, player.y, auraR + 25)
      for k = 1, auN do
        local e = world.enemies[auBuf[k]]
        if e and not e.dead and e.hp > 0 and e.isTargetable ~= false then
          local root = combat.getDamageTarget(e)
          if root._aoeHitStamp ~= stamp then
            local dx = e.x - player.x
            local dy = e.y - player.y
            local er = e.radius or 12
            if dx * dx + dy * dy <= (auraR + er) * (auraR + er) then
              root._aoeHitStamp = stamp
              local dmg, isCrit = rollCrit(player, baseDmg)
              combat.applyEnemyDamage(world, player, e, dmg, 1.5, 0, 0, isCrit, audioMod, "AURA", onDeathFn)
              hitAny = true
            end
          end
        end
      end
      if hitAny and player.evolvedAura and random() < 0.15 then
        player.hp = min(player.maxHp, player.hp + 2)
      end
    end
  end

  -- Orbitals (Arcane Tomes)
  local orbCount = player.orbitals or 0
  if orbCount > 0 then
    local distR = player.evolvedOrbitals and 88 or (player.orbitalRadius or 72)
    local bookR = player.evolvedOrbitals and 26 or 20
    local cd = player.evolvedOrbitals and 8 or 12
    local baseDmg = player.damage * (player.orbitalDamageMult or 1.0) * (player.evolvedOrbitals and 2.3 or 1.45)
    local kb = player.evolvedOrbitals and 1.36 or 0.96

    for b = 0, orbCount - 1 do
      local ang = (player.orbitalAngle or 0) + b * (TAU / orbCount)
      local bx = player.x + cos(ang) * distR
      local by = player.y + sin(ang) * distR
      local oBuf, oN = world.grid:getNeighborIndices(bx, by, bookR + 30)
      for k = 1, oN do
        local e = world.enemies[oBuf[k]]
        local root = combat.getDamageTarget(e)
        if e and not e.dead and e.hp > 0 and (root.orbitalHitCd or 0) <= 0 and e.isTargetable ~= false then
          local dx = e.x - bx
          local dy = e.y - by
          local er = e.radius or 12
          if dx * dx + dy * dy <= (bookR + er) * (bookR + er) then
            root.orbitalHitCd = cd
            local dmg, isCrit = rollCrit(player, baseDmg)
            local d = max(1, sqrt(dx * dx + dy * dy))
            combat.applyEnemyDamage(world, player, e, dmg, kb, dx / d, dy / d, isCrit, audioMod, "ORBITAL", onDeathFn)
            if audioMod and audioMod.play then audioMod.play("tome_impact") end
          end
        end
      end
    end
  end
end

-- Active ULT contact / Roar / Charge impacts against enemies
function M.updateUltCombatEffects(world, player, dt60, audioMod, combat, onDeathFn)
  if not world or not player then return end

  -- Roland Consecrated Charge dash impact
  if (player.dashDuration or 0) > 0 and (player.rolandImpactCooldown or 0) <= 0 then
    local hit = false
    local stamp = combat.nextAoeHitStamp()
    local rBuf, rN = world.grid:getNeighborIndices(player.x, player.y, 96)
    for k = 1, rN do
      local e = world.enemies[rBuf[k]]
      if isValidTarget(e) then
        local root = combat.getDamageTarget(e)
        if root._aoeHitStamp ~= stamp then
          local dx = e.x - player.x
          local dy = e.y - player.y
          if dx * dx + dy * dy <= (42 + (e.radius or 14))^2 then
            root._aoeHitStamp = stamp
            local d = max(1, sqrt(dx * dx + dy * dy))
            combat.applyEnemyDamage(world, player, e, player.damage * 2.2, 16, dx / d, dy / d, true, audioMod, "ULT", onDeathFn)
            if not root.isBoss then
              root.stunTimer = max(root.stunTimer or 0, 35)
            end
            hit = true
          end
        end
      end
    end
    if hit then
      player.rolandImpactCooldown = 4
    end
  end

  -- Kragdor Bloodthirst Roar initial shockwave burst + bullet vaporization (220px)
  if player.kragdorRoarPending then
    player.kragdorRoarPending = false
    local roarR = kragdorUlt.CFG.radius
    local rx, ry = player.roarOriginX or player.x, player.roarOriginY or player.y
    combat.addHitParticles(world, rx, ry, "#e74c3c", 24)
    local stamp = combat.nextAoeHitStamp()
    for i = 1, #world.enemies do
      local e = world.enemies[i]
      if e and not e.dead and e.hp > 0 and e.isTargetable ~= false then
        local root = combat.getDamageTarget(e)
        if root._aoeHitStamp ~= stamp then
          local dx = e.x - rx
          local dy = e.y - ry
          if dx * dx + dy * dy <= roarR * roarR then
            root._aoeHitStamp = stamp
            local d = max(1, sqrt(dx * dx + dy * dy))
            if not root.isBoss then
              root.stunTimer = max(root.stunTimer or 0, kragdorUlt.CFG.stunDuration)
              root.isVulnerable = true
              root.vulnerableTimer = max(root.vulnerableTimer or 0, kragdorUlt.CFG.vulnerableDuration)
              root.roarMarkTimer = kragdorUlt.CFG.vulnerableDuration
              root.hitFlash = max(root.hitFlash or 0, 8)
            end
            combat.applyEnemyDamage(world, player, e, player.damage * 1.8, 18, dx / d, dy / d, true, audioMod, "ULT", onDeathFn)
          end
        end
      end
    end
    local ebList = world.enemyBullets
    if ebList then
      for i = #ebList, 1, -1 do
        local b = ebList[i]
        if b and not b.isBoss then
          local dx, dy = b.x - rx, b.y - ry
          if dx * dx + dy * dy <= roarR * roarR then
            combat.addHitParticles(world, b.x, b.y, "#f39c12", 5)
            table.remove(ebList, i)
          end
        end
      end
    end
    if world.pulseRings then
      world.pulseRings[#world.pulseRings + 1] = { x = rx, y = ry, radius = roarR, life = 26, maxLife = 26, color = "#e74c3c" }
    end
  end

  -- Ignis Julgamento Solar: 360° Phoenix Push on activation
  if player.ignisPhoenixPushPending then
    player.ignisPhoenixPushPending = false
    local pushR = ignisUlt.CFG.pushRadius
    local stamp = combat.nextAoeHitStamp()
    local iBuf, iN = world.grid:getNeighborIndices(player.x, player.y, pushR + 30)
    for k = 1, iN do
      local e = world.enemies[iBuf[k]]
      if isValidTarget(e) then
        local root = combat.getDamageTarget(e)
        if root._aoeHitStamp ~= stamp then
          local dx = e.x - player.x
          local dy = e.y - player.y
          local er = e.radius or 12
          if dx * dx + dy * dy <= (pushR + er) * (pushR + er) then
            root._aoeHitStamp = stamp
            local d = max(1, sqrt(dx * dx + dy * dy))
            combat.applyFireBurn(root, 180, player.damage * 0.50, true)
            if not root.isBoss then
              root.stunTimer = max(root.stunTimer or 0, 18)
            end
            combat.applyEnemyDamage(world, player, e, player.damage * 1.2, root.isBoss and 0 or 18, dx / d, dy / d, true, audioMod, "ULT", onDeathFn)
          end
        end
      end
    end
    local ebList = world.enemyBullets
    if ebList then
      local prSq = pushR * pushR
      for i = #ebList, 1, -1 do
        local b = ebList[i]
        if b and not b.isBoss then
          local dx, dy = b.x - player.x, b.y - player.y
          if dx * dx + dy * dy <= prSq then
            combat.addHitParticles(world, b.x, b.y, "#ffad54", 4)
            table.remove(ebList, i)
          end
        end
      end
    end
    combat.addHitParticles(world, player.x, player.y, "#ff7f50", 14)
    combat.addHitParticles(world, player.x, player.y, "#ffd166", 10)
    if world.pulseRings then
      world.pulseRings[#world.pulseRings + 1] = { x = player.x, y = player.y, radius = pushR, life = 22, maxLife = 22, color = "#ff7f50" }
    end
  end

  -- Ignis Julgamento Solar: sustained continuous Solar Plasma Beam
  if (player.ignisBeamTimer or 0) > 0 then
    local cfg = ignisUlt.CFG
    local maxT = player.ignisBeamMax or cfg.totalDuration
    local age = maxT - player.ignisBeamTimer
    if age >= cfg.ignitionFrames and age < (maxT - cfg.fadeFrames) then
      if player.ignisBeamFireSfxPending then
        player.ignisBeamFireSfxPending = false
        if audioMod and audioMod.play then audioMod.play("boss") end
      end

      local ang = player.ignisBeamAngle or 0
      local ca, sa = cos(ang), sin(ang)
      local bx0 = player.x + ca * 16
      local by0 = player.y - 16 + sa * 12
      local bx1 = bx0 + ca * cfg.beamLength
      local by1 = by0 + sa * cfg.beamLength
      local halfW = cfg.beamHalfWidth

      -- Continuous enemy bullet vaporization inside beam corridor
      local ebList = world.enemyBullets
      if ebList then
        for i = #ebList, 1, -1 do
          local b = ebList[i]
          if b and not b.isBoss then
            local dSeg = distToSegment(b.x, b.y, bx0, by0, bx1, by1)
            if dSeg <= halfW + (b.radius or 6) then
              combat.addHitParticles(world, b.x, b.y, "#ffd166", 3)
              table.remove(ebList, i)
            end
          end
        end
      end

      -- Ground scorch embers deposited periodically along the beam
      player.ignisBeamTrailTimer = (player.ignisBeamTrailTimer or 0) - dt60
      if player.ignisBeamTrailTimer <= 0 then
        player.ignisBeamTrailTimer = 18
        ignisUlt.addBeamScorchMark(bx0 + ca * (cfg.beamLength * 0.22), by0 + sa * (cfg.beamLength * 0.22), ang)
        ignisUlt.addBeamScorchMark(bx0 + ca * (cfg.beamLength * 0.52), by0 + sa * (cfg.beamLength * 0.52), ang)
        ignisUlt.addBeamScorchMark(bx0 + ca * (cfg.beamLength * 0.80), by0 + sa * (cfg.beamLength * 0.80), ang)
      end

      -- Rapid damage & burn ticks
      player.ignisBeamTickTimer = (player.ignisBeamTickTimer or 0) - dt60
      if player.ignisBeamTickTimer <= 0 then
        player.ignisBeamTickTimer = cfg.tickInterval
        local hitAny = false
        local stamp = combat.nextAoeHitStamp()
        local critChance = min(1, (player.critChance or 0.28) + 0.25)
        local enemies = world.enemies
        for i = 1, #enemies do
          local e = enemies[i]
          if isValidTarget(e) then
            local root = combat.getDamageTarget(e)
            if root._aoeHitStamp ~= stamp then
              local dSeg = distToSegment(e.x, e.y, bx0, by0, bx1, by1)
              if dSeg <= halfW + (e.radius or 12) then
                root._aoeHitStamp = stamp
                local burnMult = ((root.fireBurnTimer or 0) > 0) and 1.20 or 1.0
                local isCrit = (player.kaelCritBuffTimer or 0) > 0 or random() < critChance
                local dmg = player.damage * 0.72 * burnMult * (isCrit and (player.critMult or 1.5) or (player.nonCritDamageMult or 1.0))
                combat.applyFireBurn(root, 180, player.damage * 0.55, isCrit)
                combat.applyEnemyDamage(world, player, e, dmg, root.isBoss and 0 or 5.5, ca, sa, isCrit, audioMod, "ULT", onDeathFn)
                hitAny = true
              end
            end
          end
        end
        if hitAny and audioMod and audioMod.play then
          audioMod.play("fire_hit")
        end
      end
    end
  end

  -- Kael Phantom Veil 46 activation smoke/astral particles (global invisibility is handled by invisTimer)
  if player.kaelConfusePending then
    player.kaelConfusePending = false
    combat.addHitParticles(world, player.x, player.y, "#171324", 16)
    combat.addHitParticles(world, player.x, player.y, "#7c3aed", 18)
    combat.addHitParticles(world, player.x, player.y, "#38bdf8", 12)
  end

  -- Alchemist Volatile Elixir activation particles + 120px acid/confusion burst
  if player.alchemistSkillParticlesPending then
    player.alchemistSkillParticlesPending = false
    combat.addHitParticles(world, player.x, player.y, "#a29bfe", 22)
  end
  if world.pulseRings and #world.pulseRings > 0 then
    for i = 1, #world.pulseRings do
      local r = world.pulseRings[i]
      if r and not r.didDamage and r.color == "#a55eea" then
        r.didDamage = true
        combat.addHitParticles(world, r.x, r.y, "#a55eea", 16)
        combat.addHitParticles(world, r.x, r.y, "#55efc4", 12)
        local stamp = combat.nextAoeHitStamp()
        local alBuf, alN = world.grid:getNeighborIndices(r.x, r.y, (r.radius or 120) + 25)
        for k = 1, alN do
          local e = world.enemies[alBuf[k]]
          if e and not e.dead and e.hp > 0 and e.isTargetable ~= false then
            local root = combat.getDamageTarget(e)
            if root._aoeHitStamp ~= stamp then
              local dx = e.x - r.x
              local dy = e.y - r.y
              if dx * dx + dy * dy <= (r.radius or 120)^2 then
                root._aoeHitStamp = stamp
                if root.isBoss or root.isMiniBoss then
                  root.acidStacks = 5
                  root.acidStackTimer = 240
                  root.acidBurnTimer = max(root.acidBurnTimer or 0, 240)
                  root.acidBurnDps = max(root.acidBurnDps or 0, player.damage * 0.5)
                  root.isVulnerable = true
                  root.vulnerableTimer = max(root.vulnerableTimer or 0, 180)
                  combat.addHitParticles(world, e.x, e.y, "#a55eea", 8)
                else
                  root.acidStacks = min(5, (root.acidStacks or 0) + 2)
                  root.acidStackTimer = 220
                  root.acidBurnTimer = max(root.acidBurnTimer or 0, 200)
                  root.acidBurnDps = max(root.acidBurnDps or 0, player.damage * 0.5)
                  root.confusedTimer = max(root.confusedTimer or 0, 110)
                  combat.addHitParticles(world, e.x, e.y, "#9b59b6", 5)
                end
                local d = max(1, sqrt(dx * dx + dy * dy))
                combat.applyEnemyDamage(world, player, e, player.damage * 1.4, 12, dx / d, dy / d, false, audioMod, "ULT", onDeathFn)
              end
            end
          end
        end
      end
    end
  end
end

return M
