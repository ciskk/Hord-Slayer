-- Enemy Lifecycle: Death handling, Splitter / Exploder / Chest / Miniboss drops, Death VFX & Grid Sync

local enemyBehaviors = require("src.systems.enemyBehaviors")
local minibossAI = require("src.entities.minibossAI")
local bossRegistry = require("src.entities.bosses.bossRegistry")
local bossHazards = require("src.systems.bossHazards")
local barks = require("src.systems.barks")
local pickups = require("src.systems.pickups")
local spawner = require("src.entities.spawner")
local progression = require("src.systems.progression")
local graphicsQuality = require("src.core.graphicsQuality")
local environment = require("src.render.environment")
local combat = require("src.systems.combat")
local enemyDeaths = require("src.render.enemyDeaths")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local random = math.random
local PI = math.pi
local TAU = PI * 2

local bloodOptsScratch = {}

local function spawnDeathBullet(world, x, y, ang, spd, dmg, radius, life, kind, color)
  if not world or not world.enemyBullets then return end
  if #world.enemyBullets >= 180 then return end
  world.enemyBullets[#world.enemyBullets + 1] = {
    x = x, y = y,
    vx = cos(ang) * spd, vy = sin(ang) * spd,
    radius = radius or 5, dmg = dmg or 10, life = life or 60, maxLife = life or 60,
    kind = kind or "DEFAULT", bulletType = kind or "DEFAULT",
    color = color or "#ff4757",
  }
end

local function cleanupBoss2Entities(world, e, combatMod)
  if not e or e.bossId ~= 2 then return end
  if e.orbitals then
    for j = 1, #e.orbitals do
      local o = e.orbitals[j]
      if o then
        o.active = false
        o.isTargetable = false
        o.hp = 0
        o.dead = true
        o.deathProcessed = true
      end
    end
  end
  e.orbitals = {}
  e.pillars = {}
  e.pendingPillars = {}
  if e.pillarRemains then
    for j = 1, #e.pillarRemains do
      local rem = e.pillarRemains[j]
      if rem then
        rem.active = false
        rem.life = 0
        rem.stamp = 0
      end
    end
  end
  e._pillarRemainStamp = 0
  e.thermalVents = {}
  e.delayedActions = {}
  e.charge = nil
  e.siphonBlockedByPillar = nil
  e.aimLocked = false
  e.sweepIsCombo = false
  e.sweepHitDone = false
  e.sweepProgress = 0
  e.sweepFurrowIdx = 0
  e.sweepSlashFade = 0
  if world and world.bossTelegraphs then
    for j = #world.bossTelegraphs, 1, -1 do
      local t = world.bossTelegraphs[j]
      if t and (t.boss == e or t.bossId == 2 or (world.currentBoss == e and t.type == "FALLING_ROCK")) then
        table.remove(world.bossTelegraphs, j)
      end
    end
  end
  if world and world.enemyBullets then
    for j = #world.enemyBullets, 1, -1 do
      local eb = world.enemyBullets[j]
      if eb and (eb.owner == e or eb.bossId == 2) then
        table.remove(world.enemyBullets, j)
      end
    end
  end
  if world and world.bossProjectiles then
    for j = #world.bossProjectiles, 1, -1 do
      local bp = world.bossProjectiles[j]
      if bp and (bp.owner == e or bp.bossId == 2 or bp.type == "MONOLITH_ORB") then
        table.remove(world.bossProjectiles, j)
      end
    end
  end
  if world and world.bossShockwaves then
    for j = #world.bossShockwaves, 1, -1 do
      local sw = world.bossShockwaves[j]
      if sw and (sw.owner == e or sw.bossId == 2 or (world.currentBoss == e and (sw.damage or 0) > 0)) then
        table.remove(world.bossShockwaves, j)
      end
    end
  end
  local enemies = world and world.enemies
  if not enemies then return end
  for j = 1, #enemies do
    local m = enemies[j]
    if m and m ~= e and not m.dead and (m.baseType == "LITOCISTO" or m.baseType == "MAGMA_SLAG") then
      m.hp = 0
      m.dead = true
      m.deathProcessed = true
      m.active = false
      m.isTargetable = false
      if m.baseType == "MAGMA_SLAG" then
        enemyDeaths.addDyingEnemy(world, m, 0)
      end
      if combatMod and combatMod.addHitParticles then
        combatMod.addHitParticles(world, m.x, m.y, m.baseType == "LITOCISTO" and "#ffd272" or "#ff6b35", 8)
      end
    end
  end
end

M.cleanupBoss2Entities = cleanupBoss2Entities

local function cleanupBoss1Entities(world, e, combatMod)
  if not e or e.bossId ~= 1 then return end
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
      if combatMod and combatMod.addHitParticles then
        combatMod.addHitParticles(world, m.x, m.y, "#ff1744", 6)
      end
    end
  end
end

M.cleanupBoss1Entities = cleanupBoss1Entities

local function hasDeathCollapse(e)
  return e ~= nil and e.isBoss and (e.isFinalBoss or e.bossId == 1 or e.bossId == 2 or e.bossId == 3 or e.bossId == 5)
end

local function cleanupBoss3Entities(world, e, combatMod)
  if not e or e.bossId ~= 3 then return end
  if e.lanterns then
    for j = 1, #e.lanterns do
      local l = e.lanterns[j]
      if l then
        l.active = false
        l.isTargetable = false
        l.hp = 0
        l.dead = true
        l.deathProcessed = true
      end
    end
  end
  e.lanterns = {}
  if e.purgatoryChains and e.purgatoryChains.anchors then
    for j = 1, #e.purgatoryChains.anchors do
      local a = e.purgatoryChains.anchors[j]
      if a then
        a.active = false
        a.isTargetable = false
        a.hp = 0
        a.dead = true
        a.deathProcessed = true
      end
    end
  end
  e.purgatoryChains = nil
  e.sinnerShadow = nil
  e.soulTether = nil
  e.tetherActive = false
  e.tetherTension = 0
  e.boomerangScythe = nil
  e.deathToll = nil
  e.wallOfRestless = nil
  e.rangedAttack = nil
  e.blinkTarget = nil
  e.soulWells = {}
  e.triadClones = {}
  e.soulShards = {}
  e.veilCleaves = {}
  e.delayedActions = {}
  e.ghostTrail = {}
  e.afterImages = {}
  e.afterimages = e.afterImages
  e.eyeTrails = {}

  if world then
    if world.enemyBullets then
      for j = #world.enemyBullets, 1, -1 do
        local b = world.enemyBullets[j]
        if b and (b.owner == e or b.bossId == 3) then table.remove(world.enemyBullets, j) end
      end
    end
    if world.bossProjectiles then
      for j = #world.bossProjectiles, 1, -1 do
        local bp = world.bossProjectiles[j]
        if bp and (bp.owner == e or bp.bossId == 3 or bp.type == "SOUL_SCYTHE") then table.remove(world.bossProjectiles, j) end
      end
    end
    if world.bossTelegraphs then
      for j = #world.bossTelegraphs, 1, -1 do
        local t = world.bossTelegraphs[j]
        if t and t.boss == e then table.remove(world.bossTelegraphs, j) end
      end
    end
    if world.bossShockwaves then
      for j = #world.bossShockwaves, 1, -1 do
        local sw = world.bossShockwaves[j]
        if sw and sw.isReaperWave then table.remove(world.bossShockwaves, j) end
      end
    end
    local enemies = world.enemies
    if enemies then
      for j = 1, #enemies do
        local m = enemies[j]
        if m and m ~= e and not m.dead and (m.parentBoss == e or m.baseType == "LANTERNA" or m.baseType == "PURGATORY_ANCHOR") then
          m.active = false
          m.isTargetable = false
          m.hp = 0
          m.dead = true
          m.deathProcessed = true
          if combatMod and combatMod.addHitParticles then
            combatMod.addHitParticles(world, m.x or e.x, m.y or e.y, "#00cec9", 5)
          end
        end
      end
    end
  end
end

M.cleanupBoss3Entities = cleanupBoss3Entities

local function cleanupBoss5Entities(world, e, combatMod)
  if not e or e.bossId ~= 5 then return end
  if e.bodyHitNodes then
    for j = 1, #e.bodyHitNodes do
      local node = e.bodyHitNodes[j]
      if node then
        node.active = false
        node.isTargetable = false
        node.hp = 0
        node.dead = true
        node.deathProcessed = true
      end
    end
  end
  e.bodyHitNodes = {}
  e.quicksandMaw = nil
  e.desertCataclysm = nil
  e.isCataclysmActive = false
  e.delayedActions = {}
  e.crestTrailCount = 0

  if world and world.bossTelegraphs then
    for j = #world.bossTelegraphs, 1, -1 do
      local t = world.bossTelegraphs[j]
      if t and t.boss == e then
        table.remove(world.bossTelegraphs, j)
      end
    end
  end
  if world and world.bossProjectiles then
    for j = #world.bossProjectiles, 1, -1 do
      local bp = world.bossProjectiles[j]
      if bp and bp.owner == e then
        table.remove(world.bossProjectiles, j)
      end
    end
  end
  local enemies = world and world.enemies
  if not enemies then return end
  for j = 1, #enemies do
    local m = enemies[j]
    if m and m ~= e and not m.dead and (m.isApophisBrood == true or m.isApophisEgg == true) then
      m.hp = 0
      m.dead = true
      m.deathProcessed = true
      if m.isApophisBrood then
        enemyDeaths.addDyingEnemy(world, m, 0)
      end
      if combatMod and combatMod.addHitParticles then
        combatMod.addHitParticles(world, m.x, m.y, m.isApophisEgg and "#efe2c4" or "#e8c588", 6)
      end
    end
  end
  if e.activeEggs then
    for j = #e.activeEggs, 1, -1 do
      local egg = e.activeEggs[j]
      if egg then
        egg.hp = 0; egg.dead = true; egg.active = false; egg.isTargetable = false
        egg.deathProcessed = true; egg.eggResolved = true
      end
      e.activeEggs[j] = nil
    end
  end
  if e.outcrops then
    for j = #e.outcrops, 1, -1 do
      local oc = e.outcrops[j]
      if oc then oc.dead = true end
      e.outcrops[j] = nil
    end
  end
end

M.cleanupBoss5Entities = cleanupBoss5Entities

function M.onEnemyDeath(world, player, e, audioMod, worldMod, cam)
  if not world or not e then return end
  if e.isBossSubTarget then return end
  if e.isBoss and e.bossId == 1 then
    cleanupBoss1Entities(world, e, combat)
  elseif e.isBoss and e.bossId == 2 then
    cleanupBoss2Entities(world, e, combat)
  elseif e.isBoss and e.bossId == 3 then
    cleanupBoss3Entities(world, e, combat)
  elseif e.isBoss and e.bossId == 5 then
    cleanupBoss5Entities(world, e, combat)
  end

  world.kills = (world.kills or 0) + 1
  world.comboKills = (world.comboKills or 0) + 1
  world.comboTimer = 150
  if e.isElite then world.eliteKills = (world.eliteKills or 0) + 1 end
  if e.isMiniBoss and not e.isBoss then world.miniBossKills = (world.miniBossKills or 0) + 1 end

  combat.addHitParticles(world, e.x, e.y, e.color or "#ff4757", 6)

  -- Queue real procedural corpse collapse animation (41 profiles + physics)
  local hitAng = player and atan2(e.y - player.y, e.x - player.x) or 0
  enemyDeaths.addDyingEnemy(world, e, hitAng)

  -- Elite death modifiers (TOXIC caustic puddle / FROST shockwave)
  if e.eliteMod == "TOXIC" then
    if world.acidPuddles and #world.acidPuddles < 60 then
      world.acidPuddles[#world.acidPuddles + 1] = {
        x = e.x, y = e.y, radius = 32, life = 340, maxLife = 340,
        isFire = false, isCaustic = true, isEnemy = true, dmg = 8, tickTimer = 0,
      }
    end
  elseif e.eliteMod == "FROST" then
    if cam and cam.triggerShake then cam.triggerShake(4) end
    if audioMod and audioMod.play then audioMod.play("freeze") end
    combat.addHitParticles(world, e.x, e.y, "#74b9ff", 14)
    if world.bossShockwaves then
      world.bossShockwaves[#world.bossShockwaves + 1] = {
        x = e.x, y = e.y, radius = 8, maxRadius = 75, speed = 4.0,
        damage = 0, knockback = 5.0, color = "#74b9ff", hitPlayer = false,
      }
    end
  end

  -- Kamikaze Exploder special death (natural blast vs player-triggered combustion chain)
  if e.behavior == "kamikaze" or e.baseType == "EXPLODER" then
    if e.explodedNaturally then
      if cam and cam.triggerShake then cam.triggerShake(9) end
      combat.addHitParticles(world, e.x, e.y, "#e67e22", 16)
      for s = 0, 3 do
        local sAng = s * (PI * 0.5) + random() * 0.3
        spawnDeathBullet(world, e.x, e.y, sAng, 2.55, max(1, floor((e.dmg or 16) * 0.35 + 0.5)), 4.5, 65, "FIRE_SHRAPNEL", "#e74c3c")
      end
      if world.acidPuddles and #world.acidPuddles < 60 then
        world.acidPuddles[#world.acidPuddles + 1] = {
          x = e.x, y = e.y, radius = 24, life = 160, maxLife = 160,
          isFire = true, isEnemy = true, dmg = 8, tickTimer = 0,
        }
      end
    else
      if cam and cam.triggerShake then cam.triggerShake(10) end
      combat.addHitParticles(world, e.x, e.y, "#e67e22", 18)
      combat.addHitParticles(world, e.x, e.y, "#f39c12", 10)
      combat.addDamageText(world, e.x, e.y, "COMBUSTÃO!", "#e67e22", true)
      local enemies = world.enemies or {}
      for j = 1, #enemies do
        local ally = enemies[j]
        if ally and ally ~= e and not ally.dead and not ally.isBossBodyNode and (ally.hp or 0) > 0 then
          local adx, ady = ally.x - e.x, ally.y - e.y
          local aDistSq = adx * adx + ady * ady
          if aDistSq <= 65 * 65 then
            local aDist = max(1, sqrt(aDistSq))
            ally.hp = ally.hp - 45
            ally.hitFlash = 4
            combat.addDamageText(world, ally.x, ally.y, 45, "#e67e22", false)
            local kbMult = (ally.isBossSubTarget or ally.isFinalBoss) and 0 or (ally.knockbackMult or 1.0)
            if kbMult > 0 then
              local impulse = 5.0 * kbMult
              ally.pushVx = (ally.pushVx or 0) + (adx / aDist) * impulse
              ally.pushVy = (ally.pushVy or 0) + (ady / aDist) * impulse
            end
            combat.addHitParticles(world, ally.x, ally.y, "#d35400", 3)
          end
        end
      end
    end
  end

  -- Kamikaze Spread (Fire Incinerator)
  if e.behavior == "kamikaze_spread" or e.baseType == "FIRE_INCINERATOR" then
    if e.explodedNaturally then
      if cam and cam.triggerShake then cam.triggerShake(12) end
      combat.addHitParticles(world, e.x, e.y, "#e67e22", 16)
      for bIdx = 0, 7 do
        local bAng = (bIdx * TAU) / 8
        spawnDeathBullet(world, e.x, e.y, bAng, 3.0, max(1, floor((e.dmg or 20) * 0.35 + 0.5)), 5, 80, "FIRE_SHRAPNEL", "#e74c3c")
      end
    else
      if cam and cam.triggerShake then cam.triggerShake(11) end
      combat.addHitParticles(world, e.x, e.y, "#e67e22", 20)
      combat.addHitParticles(world, e.x, e.y, "#d35400", 12)
      combat.addDamageText(world, e.x, e.y, "COMBUSTÃO!", "#e67e22", true)
      local enemies = world.enemies or {}
      for j = 1, #enemies do
        local ally = enemies[j]
        if ally and ally ~= e and not ally.dead and not ally.isBossBodyNode and (ally.hp or 0) > 0 then
          local adx, ady = ally.x - e.x, ally.y - e.y
          local aDistSq = adx * adx + ady * ady
          if aDistSq <= 80 * 80 then
            local aDist = max(1, sqrt(aDistSq))
            ally.hp = ally.hp - 60
            ally.hitFlash = 4
            combat.addDamageText(world, ally.x, ally.y, 60, "#e67e22", false)
            local kbMult = (ally.isBossSubTarget or ally.isFinalBoss) and 0 or (ally.knockbackMult or 1.0)
            if kbMult > 0 then
              local impulse = 5.0 * kbMult
              ally.pushVx = (ally.pushVx or 0) + (adx / aDist) * impulse
              ally.pushVy = (ally.pushVy or 0) + (ady / aDist) * impulse
            end
            combat.addHitParticles(world, ally.x, ally.y, "#d35400", 4)
          end
        end
      end
    end
    if world.acidPuddles and #world.acidPuddles < 60 then
      world.acidPuddles[#world.acidPuddles + 1] = {
        x = e.x, y = e.y, radius = 30, life = 200, maxLife = 200,
        isFire = true, isEnemy = true, dmg = 10, tickTimer = 0,
      }
    end
  end

  -- Exclusive Boss 2 Summon (MAGMA_SLAG / Escória Telúrica): leaves a 2.5s (150f) magma puddle on death or detonation
  if e.baseType == "MAGMA_SLAG" then
    if not e.explodedNaturally then
      combat.addHitParticles(world, e.x, e.y, "#ff6b35", 12)
      combat.addHitParticles(world, e.x, e.y, "#475464", 8)
      if audioMod and audioMod.play then audioMod.play("shatter") end
    end
    if world.acidPuddles and #world.acidPuddles < 60 then
      local nat = not not e.explodedNaturally
      world.acidPuddles[#world.acidPuddles + 1] = {
        x = e.x, y = e.y,
        radius = nat and 34 or 30,
        life = 150, maxLife = 150,
        isFire = true, isEnemy = true,
        dmg = nat and 11 or 10,
        tickTimer = 0,
      }
    end
  end

  -- Splitter death: caustic puddle + 4 diagonal ACID_SPIT + 2 leaping SPLITTER_MINI
  if e.behavior == "splitter" or e.baseType == "SPLITTER" then
    if world.acidPuddles and #world.acidPuddles < 60 then
      world.acidPuddles[#world.acidPuddles + 1] = {
        x = e.x, y = e.y, radius = 36, life = 180, maxLife = 180,
        isCaustic = true, isFire = false, isEnemy = true, dmg = 7, tickTimer = 0,
      }
    end
    if audioMod and audioMod.play then audioMod.play("acid") end
    combat.addHitParticles(world, e.x, e.y, "#2ecc71", 10)
    for aIdx = 0, 3 do
      local aAng = aIdx * (PI * 0.5) + PI * 0.25
      spawnDeathBullet(world, e.x, e.y, aAng, 2.625, max(1, floor((e.dmg or 14) * 0.45 + 0.5)), 5, 60, "ACID_SPIT", "#2ecc71")
    end
    if worldMod and #world.enemies < 180 and not (player and (player.invisTimer or 0) > 0) then
      for k = 0, 1 do
        local ejectAng = hitAng + (k == 0 and -1 or 1) * (PI * 0.38)
        local mini = spawner.spawnEnemy(world, worldMod, "SPLITTER_MINI", e.x, e.y, {
          leapState = "jumping",
          leapTimer = 0,
          leapDuration = 14,
          leapAngle = ejectAng,
          leapSpeed = 2.2 * 3.4,
          jumpZ = 15,
          jumpMaxZ = 22,
        })
        if mini then
          mini.facing = cos(ejectAng) >= 0 and 1 or -1
          mini.moveAngle = ejectAng
        end
      end
    end
  end

  -- Miniboss special spawns
  if e.baseType == "BROOD_MATRIARCH" or e.behavior == "splitter_queen" then
    if worldMod and #world.enemies < 180 then
      for k = 1, 3 do
        local a = (k / 3) * TAU + random() * 0.4
        spawner.spawnEnemy(world, worldMod, "SPLITTER", e.x + cos(a) * 24, e.y + sin(a) * 24, { emergeTimer = 42, emergeDuration = 42 })
      end
    end
    if world.acidPuddles and #world.acidPuddles < 60 then
      world.acidPuddles[#world.acidPuddles + 1] = {
        x = e.x, y = e.y, radius = 32, life = 240, maxLife = 240,
        isCaustic = true, isFire = false, isEnemy = true, dmg = 8, tickTimer = 0,
      }
    end
  elseif e.baseType == "MOBILE_HIVE" and worldMod and #world.enemies < 180 then
    for k = 1, 3 do
      local a = (k / 3) * TAU + random() * 0.4
      spawner.spawnEnemy(world, worldMod, "BAT", e.x + cos(a) * 20, e.y + sin(a) * 20, { emergeTimer = 42, emergeDuration = 42 })
    end
  end

  -- Drops
  if e.baseType == "VOID_SCAVENGER" then
    local eaten = e.eatenGemsCount or 0
    local totalVal = floor(((e.xp or 3) + eaten * 6) * 1.5 + 0.5)
    if world.gems then
      world.gems[#world.gems + 1] = {
        x = e.x, y = e.y, radius = 9.5, color = "#00d2d3", value = totalVal,
        tier = 3, isSuper = true, isSuperOrb = true, forcedPull = true, magnetized = true, speed = 3.5,
      }
    end
    local bonusGold = 2 + eaten
    world.goldEarned = (world.goldEarned or 0) + floor(bonusGold * ((player and player.goldMultiplier) or 1.0) + 0.5)
    combat.addDamageText(world, e.x, e.y - 12, "+" .. tostring(bonusGold) .. " OURO", "#f1c40f", false)
  elseif e.baseType == "CURSED_CHEST" then
    pickups.spawnChest(world, e.x, e.y, true)
  elseif e.baseType == "TRAIL_CRAWLER" then
    local merged = false
    local puddles = world.acidPuddles or {}
    for pIdx = #puddles, 1, -1 do
      local p = puddles[pIdx]
      if p.isCaustic and not p.isAlchemist and not p.isFire and not p.isWeb then
        local pdx, pdy = p.x - e.x, p.y - e.y
        if pdx * pdx + pdy * pdy < 20 * 20 then
          p.life = max(p.life or 0, 160)
          p.radius = min(28, (p.radius or 24) + 4)
          merged = true
          break
        end
      end
    end
    if not merged and world.acidPuddles and #world.acidPuddles < 50 then
      world.acidPuddles[#world.acidPuddles + 1] = {
        x = e.x, y = e.y, radius = 24, life = 160, maxLife = 160,
        isCaustic = true, isFire = false, isEnemy = true, dmg = 6, tickTimer = 0,
      }
    end
  elseif e.isMiniBoss and not e.isBoss then
    pickups.spawnGem(world, e.x, e.y, max(12, e.xp or 18))
    pickups.spawnDrop(world, e.x + 14, e.y, "GOLD", 18)
    pickups.spawnChest(world, e.x - 14, e.y, false)
  elseif e.baseType == "MAGMA_SLAG" or e.isApophisBrood then
    -- Boss summon: no XP/gold/HP farm drops
  else
    pickups.spawnGem(world, e.x, e.y, e.xp or 2)
    local r = random()
    if r < 0.045 then
      pickups.spawnDrop(world, e.x, e.y, "GOLD", 4)
    elseif r < 0.055 then
      pickups.spawnDrop(world, e.x, e.y, "HP", 1)
    end
  end

  -- Mirror Banshee real death shatters all active decoys
  if e.baseType == "MIRROR_BANSHEE" and not e.isDecoy then
    local enemies = world.enemies or {}
    for j = 1, #enemies do
      local rem = enemies[j]
      if rem and rem.isDecoy and rem.baseType == "MIRROR_BANSHEE" then
        rem.hp = 0
        rem.dead = true
      end
    end
  end

  if e.baseType then
    progression.recordCreatureKill(e.baseType)
  end

  if audioMod and audioMod.play then
    audioMod.play(e.isMiniBoss and "death_nova" or "kill")
  end
  local R = e.radius or 14
  local activeBoss = world and world.currentBoss or nil
  bloodOptsScratch.baseType = e.baseType
  bloodOptsScratch.gargoyleVariant = e.gargoyleVariant
  bloodOptsScratch.bossId = nil
  bloodOptsScratch.bloodType = nil
  bloodOptsScratch.archetype = nil
  bloodOptsScratch.variant = nil
  bloodOptsScratch.angle = hitAng
  bloodOptsScratch.radius = R
  bloodOptsScratch.isElite = e.isElite
  bloodOptsScratch.isMiniBoss = e.isMiniBoss
  bloodOptsScratch.isBoss = false
  bloodOptsScratch.scale = nil
  bloodOptsScratch.initialAge = 0
  bloodOptsScratch.jitter = 6
  local bx = e.x + cos(hitAng) * (R * 0.28)
  local by = e.y + R * 0.42 + sin(hitAng) * (R * 0.20)
  environment.addBloodSplat(bx, by, nil, activeBoss, bloodOptsScratch)
  if e.isMiniBoss then
    bloodOptsScratch.scale = 0.70
    bloodOptsScratch.archetype = 1
    bloodOptsScratch.jitter = 8
    environment.addBloodSplat(bx + cos(hitAng) * (R * 0.95), by + sin(hitAng) * (R * 0.65), nil, activeBoss, bloodOptsScratch)
    bloodOptsScratch.scale = nil
    bloodOptsScratch.archetype = nil
  elseif (e.isElite or random() < 0.32) and environment.getBloodSplatCount() < 85 then
    local spreadAng = hitAng + (random() - 0.5) * 0.7
    local dist = R * (0.9 + random() * 0.7)
    bloodOptsScratch.angle = spreadAng
    bloodOptsScratch.scale = 0.44 + random() * 0.22
    bloodOptsScratch.archetype = (random() < 0.6) and 1 or 2
    bloodOptsScratch.jitter = 6
    environment.addBloodSplat(bx + cos(spreadAng) * dist, by + sin(spreadAng) * dist * 0.72, nil, activeBoss, bloodOptsScratch)
    bloodOptsScratch.scale = nil
    bloodOptsScratch.archetype = nil
  end

  -- Necrotic Effervescence (Valeria passive): corroded enemies leave secondary purple puddle on death
  if player and player.characterKey == "ALCHEMIST" and ((e.acidStacks and e.acidStacks > 0) or e.inAcidPuddle or (e.inAcidPuddleTimer or 0) > 0) then
    if world.acidPuddles and #world.acidPuddles < 60 then
      world.acidPuddles[#world.acidPuddles + 1] = {
        x = e.x,
        y = e.y,
        radius = 24,
        life = 120,
        maxLife = 120,
        damage = max(6, (player.damage or 30) * 0.35),
        tickTimer = 0,
        isFire = false,
        isAlchemist = true,
        isEvolved = not not player.evolvedPotion,
      }
    end
    if audioMod and audioMod.play then audioMod.play("acid") end
    combat.addHitParticles(world, e.x, e.y, "#a29bfe", 8)
  end
end

-- Integrate smooth knockback for all living enemies (common mobs, minibosses, Bosses 1–3)
function M.integrateAllKnockback(world, dt60)
  if not world or not world.enemies or (world.freezeTimer or 0) > 0 then return end
  local enemies = world.enemies
  for i = 1, #enemies do
    local e = enemies[i]
    if e and not e.dead and (e.hp or 0) > 0 then
      combat.integrateEnemyKnockback(e, dt60)
    end
  end
end

function M.updateAll(world, worldMod, player, dt60, combat, audioMod, cam)
  if not world or not player then return end

  if (world.gargoyleGlobalAttackCd or 0) > 0 then
    world.gargoyleGlobalAttackCd = max(0, world.gargoyleGlobalAttackCd - dt60)
  end

  local enemies = world.enemies
  for i = 1, #enemies do
    local e = enemies[i]
    if e then
      if not e.dead and (e.hp > 0 or (hasDeathCollapse(e) and e.actionState == "DEATH_COLLAPSE")) then
        if e.isBoss then
          bossRegistry.updateBoss(world, player, e, dt60, combat, bossHazards, audioMod, cam)
          if not e.enrageBarkSent and e.isEnraged then
            e.enrageBarkSent = true
            barks.trigger(world, e.bossId, "ENRAGE", audioMod, cam)
          end
        elseif e.isBossSubTarget then
          -- Parent boss updates sub-target orbital/anchor positioning and death backlash
        elseif e.isMiniBoss then
          minibossAI.update(world, player, e, dt60, combat, spawner, audioMod, cam, worldMod)
        else
          enemyBehaviors.updateCommon(world, worldMod, player, e, dt60, combat, spawner, audioMod, cam)
        end
      end

      if not (hasDeathCollapse(e) and not e.dead and (e.actionState == "DEATH_COLLAPSE" or (e.hp or 0) <= 0)) then
        if (e.dead or (e.hp or 0) <= 0) and not e.deathProcessed then
          e.dead = true
          e.deathProcessed = true
          if e.isBoss then
            local bid = e.bossId or 1
            world.goldEarned = (world.goldEarned or 0) + floor(50 * bid * (player.goldMultiplier or 1.0))
            world.bossesDefeatedThisRun = world.bossesDefeatedThisRun or {}
            world.bossesDefeatedThisRun[bid] = true
            progression.recordCreatureKill("BOSS_" .. tostring(bid))
            progression.recordRunProgress({ bossDefeated = bid }, audioMod)
            if bid ~= 1 and bid ~= 2 and bid ~= 3 and bid ~= 5 and audioMod and audioMod.play then audioMod.play("death_nova") end
            if not e.deathPoolsLaid then
              local bR = e.radius or 34
              local bHitAng = atan2(e.y - player.y, e.x - player.x)
              local activeBoss = world and world.currentBoss or nil
              bloodOptsScratch.baseType = "BOSS_" .. tostring(bid)
              bloodOptsScratch.gargoyleVariant = nil
              bloodOptsScratch.bossId = bid
              bloodOptsScratch.bloodType = nil
              bloodOptsScratch.archetype = 0
              bloodOptsScratch.variant = nil
              bloodOptsScratch.angle = bHitAng
              bloodOptsScratch.radius = bR
              bloodOptsScratch.isElite = false
              bloodOptsScratch.isMiniBoss = false
              bloodOptsScratch.isBoss = true
              bloodOptsScratch.scale = nil
              bloodOptsScratch.initialAge = 0
              bloodOptsScratch.jitter = 6
              local bbx = e.x
              local bby = e.y + bR * 0.36
              environment.addBloodSplat(bbx, bby, nil, activeBoss, bloodOptsScratch)
              bloodOptsScratch.scale = 0.78
              bloodOptsScratch.archetype = 1
              bloodOptsScratch.jitter = 10
              bloodOptsScratch.angle = bHitAng + 0.55
              environment.addBloodSplat(bbx + cos(bHitAng + 0.55) * (bR * 1.15), bby + sin(bHitAng + 0.55) * (bR * 0.78), nil, activeBoss, bloodOptsScratch)
              bloodOptsScratch.scale = 0.74
              bloodOptsScratch.archetype = 2
              bloodOptsScratch.angle = bHitAng - 0.62
              environment.addBloodSplat(bbx + cos(bHitAng - 0.62) * (bR * 1.05), bby + sin(bHitAng - 0.62) * (bR * 0.72), nil, activeBoss, bloodOptsScratch)
              bloodOptsScratch.scale = nil
              bloodOptsScratch.archetype = nil
              bloodOptsScratch.bossId = nil
            end
            cleanupBoss1Entities(world, e, combat)
            cleanupBoss2Entities(world, e, combat)
            cleanupBoss3Entities(world, e, combat)
            cleanupBoss5Entities(world, e, combat)
          elseif not e.isBossSubTarget then
            M.onEnemyDeath(world, player, e, audioMod, worldMod, cam)
          end
        elseif e.dead or (e.hp or 0) <= 0 then
          e.dead = true
        end
      elseif hasDeathCollapse(e) and not e.dead and (e.hp or 0) <= 0 and e.actionState ~= "DEATH_COLLAPSE" then
        -- Let Boss 1, Boss 2, Boss 4 & Boss 5 enter DEATH_COLLAPSE on next tick rather than splicing
        bossRegistry.updateBoss(world, player, e, dt60, combat, bossHazards, audioMod, cam)
      end
    end
  end

  -- Compact dead enemies cleanly (preserving bosses during DEATH_COLLAPSE) & immediately sync SpatialGrid
  local write = 1
  for i = 1, #enemies do
    local e = enemies[i]
    local keepAlive = e and not e.dead and (e.hp > 0 or (hasDeathCollapse(e) and e.actionState == "DEATH_COLLAPSE"))
    if keepAlive then
      enemies[write] = e
      write = write + 1
    end
  end
  for i = write, #enemies do
    enemies[i] = nil
  end
  world.grid:rebuild(enemies)

  -- Tick dying enemies (corpse slide, spin drag, mass decay acceleration)
  enemyDeaths.updateDyingEnemies(world, dt60)
end

return M
