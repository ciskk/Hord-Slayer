-- Unified Combat System:
--  1. applyPlayerDamage: routes ALL damage channels through a single safe helper fixing:
--     - flat player.armor across every damage channel
--     - phoenixRevives rescue BEFORE triggerDeath()
--  2. applyEnemyDamage: shields, stagger, vulnerability, acid stacks, hitFlash, particles, damageTexts, death
--  3. Status effects: fireBurn, slow, freeze, stun
--  4. Enemy melee state machine (WINDUP -> STRIKE -> RECOVERY)

local graphicsQuality = require("src.core.graphicsQuality")
local deathAnimation = require("src.render.deathAnimation")
local environment = require("src.render.environment")
local devTools = require("src.systems.devTools")

local M = {}

local sqrt = math.sqrt
local max = math.max
local min = math.min
local floor = math.floor
local abs = math.abs
local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local random = math.random

local aoeHitStampSeq = 0

function M.nextAoeHitStamp()
  aoeHitStampSeq = aoeHitStampSeq + 1
  return aoeHitStampSeq
end

function M.getDamageTarget(e)
  if e and e.isBossBodyNode and e.parentBoss then
    return e.parentBoss
  end
  return e
end

local function emitCombatLightFlash(x, y, radius, r, g, b, intensity, duration)
  if not graphicsQuality.isDynamicLightingEnabled() then return end
  local lsMod = package.loaded["src.render.lightingSystem"]
  if lsMod and lsMod.addImpactFlash then
    lsMod.addImpactFlash(x, y, radius, r, g, b, intensity, duration)
  end
end

function M.addHitParticles(world, x, y, color, count)
  if not world or not world.particles then return end
  local list = world.particles
  local maxP = graphicsQuality.getMaxParticles()
  if #list >= maxP then return end
  local n = min(count or 4, maxP - #list)
  for _ = 1, n do
    list[#list + 1] = {
      x = x,
      y = y,
      vx = (random() - 0.5) * 5.5,
      vy = (random() - 0.5) * 5.5,
      life = 18,
      maxLife = 18,
      size = 3,
      color = color or "#ff6b6b"
    }
  end
end

function M.addObstacleImpactParticles(world, x, y, material, nx, ny)
  if not world or not world.particles then return end
  local list = world.particles
  local maxP = graphicsQuality.getMaxParticles()
  if #list >= maxP then return end
  local n = min(5, maxP - #list)
  local baseAng = atan2(ny or -1, nx or 0)
  local c1, c2
  if material == "wood" then
    c1, c2 = "#8c6840", "#5e4326"
  elseif material == "iron" then
    c1, c2 = "#ffffff", "#ffd166"
  elseif material == "cactus" then
    c1, c2 = "#7cb342", "#f0e4c0"
  else
    c1, c2 = "#cbc7b8", "#7c8279"
  end
  for i = 1, n do
    local ang = baseAng + (random() - 0.5) * 1.45
    local spd = 2.0 + random() * 3.4
    list[#list + 1] = {
      x = x,
      y = y,
      vx = cos(ang) * spd,
      vy = sin(ang) * spd,
      life = 13 + random(0, 6),
      maxLife = 19,
      size = (material == "iron") and 2.3 or 2.8,
      color = (i % 2 == 0) and c2 or c1
    }
  end
end

function M.addDamageText(world, x, y, text, color, isCrit)
  if not world or not world.damageTexts then return end
  local list = world.damageTexts
  if #list >= graphicsQuality.getMaxDamageTexts() then
    local last = #list
    list[1] = list[last]
    list[last] = nil
  end
  local formatted = (type(text) == "number") and (tostring(floor(text + 0.5)) .. (isCrit and "!" or "")) or tostring(text)
  local life = isCrit and 38 or 30
  list[#list + 1] = {
    x = x + (random() - 0.5) * 8,
    y = y - 6,
    vx = (random() - 0.5) * 2.8,
    vy = isCrit and -4.2 or -2.8,
    text = formatted,
    color = color or (isCrit and "#f1c40f" or "#ffffff"),
    isCrit = not not isCrit,
    life = life,
    maxLife = life
  }
end

function M.applyFireBurn(e, duration, dps, isCrit)
  e = M.getDamageTarget(e)
  if not e or e.dead then return end
  e.fireBurnTimer = max(e.fireBurnTimer or 0, duration or 180)
  e.fireBurnDps = max(e.fireBurnDps or 0, dps or 10)
  e.fireBurnIsCrit = isCrit or e.fireBurnIsCrit
end

function M.applySlow(e, player, duration)
  e = M.getDamageTarget(e)
  if not e or e.dead or (e.isBoss and e.bossId ~= 5) then return end
  local mult = 1 + (player and player.slowDurationBonus or 0)
  e.slowTimer = max(e.slowTimer or 0, floor((duration or 90) * mult))
end

function M.applyFreeze(e, duration)
  e = M.getDamageTarget(e)
  if not e or e.dead then return end
  if e.isBoss then
    e.slowTimer = max(e.slowTimer or 0, floor((duration or 60) * 0.4))
    return
  end
  e.freezeTimer = max(e.freezeTimer or 0, duration or 70)
end

-- Unified Player Damage Channel (fixes upstream armor channel gap + phoenixRevives dead code)
function M.applyPlayerDamage(world, player, rawAmount, opts)
  if not world or not player or world.isGameOver then return 0, false end
  opts = opts or {}

  if devTools.isGodMode() and not opts.ignoreGodMode then
    player.hp = player.maxHp or player.hp
    return 0, false
  end

  if not opts.ignoreIFrames then
    if (player.iFrames or 0) > 0 or (player.bossIFrames or 0) > 0 or (player.invisTimer or 0) > 0 or player.isPhasing then
      return 0, false
    end
  end

  local dmg = max(0, rawAmount or 0)
  if dmg <= 0 then return 0, false end

  -- Knight passive 20% damage mitigation
  if player.characterKey == "KNIGHT" and not opts.ignoreMitigation then
    dmg = dmg * 0.80
  end

  dmg = dmg * (player.damageTakenMultiplier or 1.0)

  -- Fixed upstream JS bug: flat armor now applies across ALL damage channels (bullets, puddles, melee, vortices, bosses)
  local armor = player.armor or 0
  dmg = max(1, dmg - armor)

  local finalDmg = floor(dmg + 0.5)
  local absorbedByShield = 0
  if (player.tempShield or 0) > 0 then
    absorbedByShield = min(player.tempShield, finalDmg)
    player.tempShield = player.tempShield - absorbedByShield
    finalDmg = finalDmg - absorbedByShield
  end

  -- Conditional One-Shot Protection: >= 90% HP survives lethal hit losing up to 80% maxHp (~20% HP floor)
  if not opts.ignoreOsp and (player.hp / max(1, player.maxHp)) >= 0.90 and finalDmg >= player.hp then
    finalDmg = max(1, min(player.hp - 1, floor(player.maxHp * 0.80)))
  end

  if finalDmg > 0 then
    player.hp = player.hp - finalDmg
    if player.hp > 0 then
      emitCombatLightFlash(player.x, player.y, 145, 1.0, 0.22, 0.26, 0.50, 12)
    end
  end

  -- Apply hit iFrames
  local mult = player.iFramesDurationMult or 1.0
  player.iFrames = max(player.iFrames or 0, floor((opts.iFrames or 28) * mult))
  if opts.bossIFrames then
    player.bossIFrames = max(player.bossIFrames or 0, floor(opts.bossIFrames * mult))
  end

  -- Push knockback if attacker or explicit origin given
  local kbOx = opts.knockbackOriginX or (opts.attacker and opts.attacker.x)
  local kbOy = opts.knockbackOriginY or (opts.attacker and opts.attacker.y)
  if kbOx and kbOy and not opts.noKnockback then
    local dx = player.x - kbOx
    local dy = player.y - kbOy
    local d = max(1, sqrt(dx * dx + dy * dy))
    local kb = (opts.knockback or 4.5) * (player.knockbackReceived or 1.0)
    player.pushVx = (player.pushVx or 0) + (dx / d) * kb
    player.pushVy = (player.pushVy or 0) + (dy / d) * kb
  end

  M.addDamageText(world, player.x, player.y - 16, "-" .. tostring(finalDmg + absorbedByShield), "#ff4757", false)
  M.addHitParticles(world, player.x, player.y, "#ff4757", 6)
  if opts.audioMod and opts.audioMod.play then
    opts.audioMod.play(opts.sfx or "hit")
  end
  if opts.cam and opts.cam.triggerShake then
    opts.cam.triggerShake(opts.shake or 6)
  end

  -- Roland (KNIGHT) 50% Reflect Retaliation on melee/close hits (+25% if within 130px)
  if player.characterKey == "KNIGHT" and opts.attacker and not opts.noReflect and opts.attacker.hp and opts.attacker.hp > 0 then
    local atk = opts.attacker
    local rOx = kbOx or atk.x
    local rOy = kbOy or atk.y
    local adx, ady = rOx - player.x, rOy - player.y
    local dist = sqrt(adx * adx + ady * ady)
    local reflect = max(1, (rawAmount or 10) * 0.50)
    local isAdrenaline = dist <= 130
    if isAdrenaline then reflect = reflect * 1.25 end
    M.applyEnemyDamage(world, player, atk, reflect, 3.0, adx / max(1, dist), ady / max(1, dist), isAdrenaline, opts.audioMod, "REFLECT")
    if opts.audioMod and opts.audioMod.play then opts.audioMod.play("retaliation_clang") end
  end

  world.lastPlayerDamageBreakdown = {
    source = opts.source or "GENERIC",
    raw = rawAmount,
    armor = armor,
    finalHpLoss = finalDmg,
    absorbedByShield = absorbedByShield,
    phoenixTriggered = false
  }

  -- Fixed upstream JS bug: check phoenixRevives BEFORE calling triggerDeath!
  if player.hp <= 0 then
    if (player.phoenixRevives or 0) > 0 then
      player.phoenixRevives = player.phoenixRevives - 1
      player.hp = max(1, floor(player.maxHp * 0.35 + 0.5))
      player.iFrames = max(player.iFrames or 0, 90)
      player.bossIFrames = max(player.bossIFrames or 0, 90)
      world.lastPlayerDamageBreakdown.phoenixTriggered = true

      if world.pulseRings then
        world.pulseRings[#world.pulseRings + 1] = {
          x = player.x,
          y = player.y,
          radius = 240,
          life = 36,
          maxLife = 36,
          color = "#ff9f43"
        }
      end

      -- Blast knockback + 40 dmg to nearby mobs in 240px
      if world.enemies then
        local stamp = M.nextAoeHitStamp()
        for i = 1, #world.enemies do
          local e = world.enemies[i]
          if e and not e.dead and e.hp > 0 then
            local root = M.getDamageTarget(e)
            if root._aoeHitStamp ~= stamp then
              local dx = e.x - player.x
              local dy = e.y - player.y
              local d2 = dx * dx + dy * dy
              if d2 <= 240 * 240 then
                root._aoeHitStamp = stamp
                local d = max(1, sqrt(d2))
                M.applyEnemyDamage(world, player, e, 40, 16, dx / d, dy / d, true, opts.audioMod, "PHOENIX_REVIVE")
              end
            end
          end
        end
      end

      if opts.audioMod and opts.audioMod.play then
        opts.audioMod.play("warp")
      end
      return finalDmg, true
    else
      player.hp = 0
      local atk = opts.attacker
      if atk and (atk.owner or atk.parentEntity) then
        atk = atk.owner or atk.parentEntity
      end
      local rawAtk = opts.attacker
      local killerId = "HAZARD"
      local killerName = "Criatura das Profundezas"
      local killerCat = "HAZARD"
      local killerColor = "#ff4757"
      local killerIsElite = false
      local killerVariant = nil
      local killerGargoyleVariant = nil
      if atk then
        killerIsElite = not not atk.isElite
        if atk.isBoss then
          killerId = "BOSS_" .. tostring(atk.bossId or 1)
          killerName = atk.name or atk.title or killerId
          killerCat = "BOSS"
          killerColor = atk.color or "#8e44ad"
        elseif atk.isMiniBoss then
          killerId = atk.baseType or "MINIBOSS"
          killerName = atk.name or atk.label or atk.baseType or "MINIBOSS"
          killerCat = "MINIBOSS"
          killerColor = atk.color or "#e67e22"
        elseif atk.baseType then
          killerId = atk.baseType
          killerName = atk.name or atk.baseType or "HORDE"
          killerCat = "HORDE"
          killerColor = atk.color or "#ff4757"
          killerVariant = atk.variant
          killerGargoyleVariant = atk.gargoyleVariant
        elseif atk.isBossProjectile or atk.isBoss then
          killerId = "BOSS_" .. tostring(atk.bossId or 1)
          killerName = atk.sourceName or tostring(opts.source or "PROJECTILE")
          killerCat = "BOSS"
          killerColor = atk.color or "#8e44ad"
        else
          killerId = (rawAtk and (rawAtk.bulletType or rawAtk.kind)) and "PROJECTILE" or "HAZARD"
          killerName = (rawAtk and rawAtk.sourceName) or tostring(opts.source or "HAZARD")
          killerCat = (killerId == "PROJECTILE") and "PROJECTILE" or "HAZARD"
          killerColor = (rawAtk and rawAtk.color) or "#e74c3c"
        end
      elseif opts.source then
        killerName = tostring(opts.source)
        killerCat = "HAZARD"
      end
      world.killerInfo = {
        id = killerId,
        name = killerName,
        isElite = killerIsElite,
        category = killerCat,
        attackSource = opts.source or "MELEE",
        damage = finalDmg,
        pctHp = min(100, floor((finalDmg / max(1, player.maxHp)) * 100 + 0.5)),
        color = killerColor,
        variant = killerVariant,
        gargoyleVariant = killerGargoyleVariant,
      }
      if opts.instantDeath or world.sandboxMode then
        world.isGameOver = true
        if opts.audioMod and opts.audioMod.play then
          opts.audioMod.play("death_collapse")
        end
      else
        deathAnimation.start(world, player, opts.cam, opts.audioMod)
      end
      return finalDmg, false
    end
  end

  return finalDmg, false
end

function M.killEnemy(world, player, e, onDeathFn, audioMod)
  if not e or e.dead then return end
  e.hp = 0
  -- Bosses with dedicated DEATH_COLLAPSE cinematics (Boss 1, Boss 2, Boss 3, Boss 4 & Boss 5) stay alive at hp=0
  -- until their update() completes DEATH_COLLAPSE and sets e.dead = true.
  if e.isBoss and (e.isFinalBoss or e.bossId == 1 or e.bossId == 2 or e.bossId == 3 or e.bossId == 5) then
    return
  end
  e.dead = true
  if onDeathFn and not e.isBoss and not e.isBossSubTarget then
    onDeathFn(world, player, e, audioMod)
  end
end

function M.applyEnemyDamage(world, player, e, amount, kb, dirX, dirY, isCrit, audioMod, source, onDeathFn)
  local hitX = (e and e.x) or 0
  local hitY = (e and e.y) or 0
  local hitR = (e and e.radius) or 12
  if e and e.isBossBodyNode and e.parentBoss then
    e = e.parentBoss
  end
  if not world or not e or e.dead or e.hp <= 0 then return 0 end
  if e.isTargetable == false or (e.emergeTimer or 0) > 0 then return 0 end

  local dmg = max(1, amount or 1)
  local oneHitBoost = devTools.isOneHitBossPhase() and devTools.getBossPhaseDefeatDamage(e, dmg) or dmg
  local bypassMit = (oneHitBoost > dmg)

  -- Apply Sovereign Anchor 65% mitigation or boss sub-target immunity/multipliers
  if not bypassMit and (e.damageMitigation or 0) > 0 then
    dmg = max(1, dmg * (1 - e.damageMitigation))
  end

  -- Apply vulnerability & acid multipliers
  local vulnMult = ((e.vulnerableTimer or 0) > 0 or e.isVulnerable) and 1.25 or 1.0
  if e.damageTakenMult and e.damageTakenMult > vulnMult then
    vulnMult = e.damageTakenMult
  end
  if vulnMult ~= 1.0 then
    dmg = dmg * vulnMult
  end
  if (e.acidStacks or 0) > 0 then
    dmg = dmg * (1 + 0.06 * e.acidStacks)
  end

  -- Kael Shadow Execute bonus (+50% dmg vs low-HP bosses/sub-targets < 35% HP)
  if player and player.characterKey == "ROGUE" and (e.isBoss or e.isBossSubTarget) and (e.hp / max(1, e.maxHp)) < 0.35 then
    dmg = dmg * 1.50
  end

  -- Astrolabe Execute bonus (< 30% HP)
  if player and source ~= "CACTUS" and (player.executeBonus or 0) > 0 and e.maxHp and e.maxHp > 0 and (e.hp / e.maxHp) < 0.30 then
    dmg = dmg * (1 + player.executeBonus)
  end

  -- Apply player crit non-crit balance & Executioner penalty if not already pre-rolled
  if isCrit == nil and player then
    if random() < (player.critChance or 0.1) then
      isCrit = true
      dmg = dmg * (player.critMult or 1.5)
    else
      isCrit = false
      dmg = dmg * (player.nonCritDamageMult or 1.0)
    end
  end

  -- Frontal shield mechanic for SHIELDED / DULLAHAN_VANGUARD / PHALANX_LEADER
  local hasShield = (e.shieldHp or 0) > 0 and (e.shieldStaggerTimer or 0) <= 0
  if not bypassMit and hasShield and source ~= "HAMMER" and source ~= "DOT" and source ~= "CACTUS" then
    local ex, ey = dirX or 0, dirY or 0
    -- Incoming hit vector opposite enemy facing means hitting frontal shield
    local ef = e.facing or 1
    if (ef > 0 and ex < -0.25) or (ef < 0 and ex > 0.25) then
      local absorb = min(e.shieldHp, floor(dmg * 0.75))
      e.shieldHp = e.shieldHp - absorb
      dmg = max(1, dmg - absorb)
      e.shieldBlockFlash = 8
      M.addHitParticles(world, e.x, e.y, "#74b9ff", 3)
    end
  end

  if bypassMit then
    dmg = max(dmg, devTools.getBossPhaseDefeatDamage(e, dmg))
  end

  dmg = floor(dmg + 0.5)
  e.hp = e.hp - dmg
  e.hitFlash = 7

  -- Frost passive card proc (sub-targets & bosses stay free of mob freeze)
  if player and (player.slowChance or 0) > 0 and source ~= "DOT" and source ~= "THORNS" and source ~= "CACTUS" and not e.isBossSubTarget then
    if random() < player.slowChance then
      if (player.frostCardCount or 0) >= 3 and random() < 0.25 then
        M.applyFreeze(e, 55)
      else
        M.applySlow(e, player, 90)
      end
    end
  end

  -- Knockback (HTML5 parity: applies to all enemies except sub-targets and Boss 4 hyperarmor)
  if kb and kb > 0 and not e.isBossSubTarget and not e.isFinalBoss then
    local entityKbMult = e.knockbackMult
    if entityKbMult == nil then
      if e.bossId == 2 or e.bossId == 3 then
        entityKbMult = 0.10
      elseif e.isBoss or e.isMiniBoss then
        entityKbMult = 0.20
      elseif e.baseType == "GOLEM" then
        entityKbMult = 0.25
      elseif e.isElite then
        entityKbMult = 0.50
      else
        entityKbMult = 1.0
      end
    end
    if entityKbMult > 0 then
      local kbMult = (player and player.knockbackDealt or 1.0) * entityKbMult
      if (e.shieldHp or 0) > 0 and (e.shieldStaggerTimer or 0) <= 0 then
        kbMult = kbMult * 0.35
      end
      local dx = dirX or 0
      local dy = dirY or 0
      if dx == 0 and dy == 0 and player then
        local rx, ry = e.x - player.x, e.y - player.y
        local d = max(1, sqrt(rx * rx + ry * ry))
        dx, dy = rx / d, ry / d
      end
      e.pushVx = (e.pushVx or 0) + dx * kb * kbMult
      e.pushVy = (e.pushVy or 0) + dy * kb * kbMult
    end
  end

  -- Maiden of Thorns retaliation counter
  if e.baseType == "MAIDEN_THORNS" and source ~= "DOT" and source ~= "THORNS" and source ~= "CACTUS" and e.hp > 0 then
    e.spikeHits = (e.spikeHits or 0) + 1
    if e.spikeHits >= 6 and (e.spikeBurstTimer or 0) <= 0 then
      e.spikeHits = 0
      e.spikeBurstTimer = 45
      if world.enemyBullets and #world.enemyBullets <= 92 then
        for b = 0, 7 do
          local ang = b * (math.pi / 4)
          world.enemyBullets[#world.enemyBullets + 1] = {
            x = e.x, y = e.y,
            vx = cos(ang) * 4.5, vy = sin(ang) * 4.5,
            radius = 5, dmg = e.dmg or 12, life = 110,
            color = "#a55eea", kind = "THORN_SPIKE"
          }
        end
      end
    end
  end

  local dmgColor = (source == "CACTUS") and "#a3e635" or (isCrit and "#ffd32a" or "#ffffff")
  M.addDamageText(world, hitX, hitY - hitR, dmg, dmgColor, isCrit)
  if source ~= "DOT" then
    local pColor = (source == "CACTUS") and "#7cb342" or (isCrit and "#ffd32a" or (e.color or "#ff6b6b"))
    M.addHitParticles(world, hitX, hitY, pColor, isCrit and 5 or 3)
    if isCrit then
      emitCombatLightFlash(hitX, hitY, 105, 1.0, 0.84, 0.34, 0.45, 9)
    end
  end

  if e.hp <= 0 then
    if e.isBoss or e.isMiniBoss or e.isElite then
      local fRad = e.isBoss and 280 or (e.isMiniBoss and 175 or 130)
      local fInt = e.isBoss and 0.85 or 0.56
      local fDur = e.isBoss and 24 or 14
      emitCombatLightFlash(hitX, hitY, fRad, 1.0, e.isBoss and 0.36 or 0.78, e.isBoss and 0.28 or 0.26, fInt, fDur)
    end
    M.killEnemy(world, player, e, onDeathFn, audioMod)
  end

  return dmg
end

function M.cancelEnemyMeleeAttack(e, cooldown)
  if not e then return end
  if e.combatState == "WINDUP" or e.combatState == "STRIKE" then
    e.combatState = "CHASE"
    e.stateTimer = 0
    e.strikeProgress = 0
    e.strikeHitDone = false
  end
  if cooldown and cooldown > 0 then
    e.attackCooldown = max(e.attackCooldown or 0, cooldown)
  end
end

-- Telegraphed melee state machine for common enemies
function M.updateEnemyMeleeState(world, player, e, distToPlayer, dt60, combatOpts)
  if e.isBoss or e.isMiniBoss or e.noMelee then return false end
  if (e.stunTimer or 0) > 0 then
    M.cancelEnemyMeleeAttack(e, 20)
    return false
  end
  if (e.freezeTimer or 0) > 0 or (e.emergeTimer or 0) > 0 then
    return false
  end

  local isKaelIntangible = player and ((player.invisTimer or 0) > 0 or player.isPhasing)
  if isKaelIntangible or (e.confusedTimer or 0) > 0 then
    if e.combatState == "WINDUP" or e.combatState == "STRIKE" then
      M.cancelEnemyMeleeAttack(e, 0)
    elseif e.combatState == "RECOVERY" then
      e.stateTimer = (e.stateTimer or 0) - dt60
      if e.stateTimer <= 0 then
        e.combatState = "CHASE"
        e.attackCooldown = e.baseAttackCd or 30
        e.stateTimer = 0
      end
    end
    if (e.attackCooldown or 0) > 0 then
      e.attackCooldown = max(0, e.attackCooldown - dt60)
    end
    return false
  end

  local attackRange = e.attackRange or ((e.radius or 12) + (player.radius or 14) + 12)
  local state = e.combatState or "CHASE"

  if state == "CHASE" then
    if (e.attackCooldown or 0) > 0 then
      e.attackCooldown = max(0, e.attackCooldown - dt60)
    elseif distToPlayer <= attackRange then
      e.combatState = "WINDUP"
      e.windupDuration = e.windupDuration or 24
      e.stateTimer = e.windupDuration
      e.aimAngle = atan2(player.y - e.y, player.x - e.x)
      e.facing = cos(e.aimAngle) >= 0 and 1 or -1
      e.strikeHitDone = false
      return true
    end
  elseif state == "WINDUP" then
    e.stateTimer = (e.stateTimer or 0) - dt60
    if e.stateTimer <= 0 then
      e.combatState = "STRIKE"
      e.stateTimer = e.strikeDuration or 12
      e.strikeProgress = 0
      e.strikeHitDone = false
    end
    return true
  elseif state == "STRIKE" then
    local dur = e.strikeDuration or 12
    e.stateTimer = (e.stateTimer or 0) - dt60
    e.strikeProgress = 1 - max(0, e.stateTimer / dur)
    if not e.strikeHitDone and not isKaelIntangible and (player.iFrames or 0) <= 0 and e.strikeProgress >= 0.35 then
      e.strikeHitDone = true
      -- Hit check within attack cone (arcHalf = 0.42 * PI)
      if distToPlayer <= attackRange + 14 then
        local angToP = atan2(player.y - e.y, player.x - e.x)
        local diff = angToP - (e.aimAngle or 0)
        while diff > math.pi do diff = diff - math.pi * 2 end
        while diff < -math.pi do diff = diff + math.pi * 2 end
        if abs(diff) <= math.pi * 0.45 then
          M.applyPlayerDamage(world, player, e.dmg or 10, {
            source = "MELEE",
            attacker = e,
            iFrames = 26,
            knockback = e.elite and 6.5 or 4.0,
            audioMod = combatOpts and combatOpts.audioMod,
            cam = combatOpts and combatOpts.cam
          })
        end
      end
    end
    if e.stateTimer <= 0 then
      e.combatState = "RECOVERY"
      e.stateTimer = e.recoveryDuration or 18
    end
    return true
  elseif state == "RECOVERY" then
    e.stateTimer = (e.stateTimer or 0) - dt60
    if e.stateTimer <= 0 then
      e.combatState = "CHASE"
      e.attackCooldown = e.baseAttackCd or 30
    end
    return true
  end

  return false
end

local MAX_PUSH_SPEED = 8.0
local PUSH_FRICTION = 0.82

-- Smooth exponential knockback integration (1:1 port of src/systems/enemyLifecycle/knockback.js)
-- Also keeps boss-anchored charge trajectories, orbitals, Death Toll rings, and ranged lances synced.
function M.integrateEnemyKnockback(e, dt60)
  if not e or e.dead or (e.hp or 0) <= 0 or e.isBossSubTarget or not (dt60 and dt60 > 0) then
    return 0, 0
  end
  local intangible = (e.emergeTimer or 0) > 0
    or (e.isBoss and (
      e.mistState == "DASHING"
      or e.actionState == "TELEPORTING"
      or e.actionState == "SPAWN_INTRO"
      or e.actionState == "DEATH_COLLAPSE"
      or e.actionState == "ENRAGE_TRANSITION"
      or e.actionState == "OVERHEAT_TRANSITION"
      or e.actionState == "PHASE_TRANSITION"
      or e.actionState == "WARPING"
      or e.actionState == "WARP_STRIKE"
      or e.isSubmerged
      or e.actionState == "DUNE_LEAP"
      or e.actionState == "BURROW_DIVE"
      or e.actionState == "BURROW_CHASE"
      or e.actionState == "BREACH_WINDUP"
      or e.actionState == "CATACLYSM_LEAP"
      or e.actionState == "CATACLYSM_BREACH_WINDUP"
      or e.actionState == "CATACLYSM_DIVE"
      or e.actionState == "CATACLYSM_BURROW_REPOSITION"
      or e.actionState == "SUBTERRANEAN"
    ))
  if intangible then
    e.pushVx, e.pushVy = 0, 0
    e.vx, e.vy = 0, 0
    return 0, 0
  end

  local vx = e.pushVx or 0
  local vy = e.pushVy or 0
  if vx == 0 and vy == 0 then
    return 0, 0
  end

  local speed = sqrt(vx * vx + vy * vy)
  if speed > MAX_PUSH_SPEED then
    local scale = MAX_PUSH_SPEED / speed
    vx = vx * scale
    vy = vy * scale
  end

  local friction = PUSH_FRICTION ^ dt60
  local travel = (1 - friction) / (1 - PUSH_FRICTION)

  local oldX, oldY = e.x, e.y
  e.x = e.x + vx * travel
  e.y = e.y + vy * travel

  if e.isBoss and e.arenaRadius and e.arenaCenterX and e.arenaCenterY then
    local maxR = e.arenaRadius - (e.radius or 40) - 8
    local adx = e.x - e.arenaCenterX
    local ady = e.y - e.arenaCenterY
    local ad = sqrt(adx * adx + ady * ady)
    if ad > maxR and ad > 0.001 then
      e.x = e.arenaCenterX + (adx / ad) * maxR
      e.y = e.arenaCenterY + (ady / ad) * maxR
    end
  end

  local dx, dy = e.x - oldX, e.y - oldY
  if dx ~= 0 or dy ~= 0 then
    if e.charge then
      local ch = e.charge
      if ch.startX ~= nil then ch.startX = ch.startX + dx end
      if ch.startY ~= nil then ch.startY = ch.startY + dy end
      if ch.sx ~= nil then ch.sx = ch.sx + dx end
      if ch.sy ~= nil then ch.sy = ch.sy + dy end
      if ch.endX ~= nil then ch.endX = ch.endX + dx end
      if ch.endY ~= nil then ch.endY = ch.endY + dy end
      if ch.ex ~= nil then ch.ex = ch.ex + dx end
      if ch.ey ~= nil then ch.ey = ch.ey + dy end
    end
    if e.orbitals then
      for i = 1, #e.orbitals do
        local o = e.orbitals[i]
        if o and o.active then
          o.x = o.x + dx
          o.y = o.y + dy
        end
      end
    end
    if e.deathToll then
      local dtObj = e.deathToll
      if dtObj.active then
        dtObj.x = e.x
        dtObj.y = e.y - 70
      end
      if dtObj.rings then
        for i = 1, #dtObj.rings do
          local rg = dtObj.rings[i]
          if rg then
            rg.x = e.x
            rg.y = e.y
          end
        end
      end
    end
    if e.rangedAttack then
      local a = e.rangedAttack
      if a.skill == "SOUL_LANCES" or (a.skill == "WAILING_RING" and (a.elapsed or 0) < 0) then
        a.x = e.x
        a.y = e.y
        if a.lines then
          for i = 1, #a.lines do
            a.lines[i].x = e.x
            a.lines[i].y = e.y
          end
        end
      end
    end
  end

  local nVx = vx * friction
  local nVy = vy * friction
  if sqrt(nVx * nVx + nVy * nVy) < 0.05 then
    e.pushVx, e.pushVy = 0, 0
  else
    e.pushVx, e.pushVy = nVx, nVy
  end
  return dx, dy
end

function M.addBloodSplat(world, x, y, color, opts)
  environment.addBloodSplat(x, y, color, world and world.currentBoss or nil, opts)
end

function M.clearCombatVisuals(world)
  environment.clearBloodSplats()
  if world and world.dyingEnemies then
    world.dyingEnemies = {}
  end
end

return M
