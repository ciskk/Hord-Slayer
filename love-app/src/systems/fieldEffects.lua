-- Per-frame Field Effects, Status DoT ticks, Visual Particles & Damage Text updates

local M = {}

local max = math.max
local min = math.min

function M.update(world, player, dt60, combat, onDeathFn, audioMod)
  if not world then return end

  -- Status DoT & Cooldown decay across enemies
  local enemies = world.enemies
  for i = 1, #enemies do
    local e = enemies[i]
    if e and not e.dead and e.hp > 0 then
      if (e.hitFlash or 0) > 0 then e.hitFlash = max(0, e.hitFlash - dt60) end
      if (e.axeHitCd or 0) > 0 then e.axeHitCd = max(0, e.axeHitCd - dt60) end
      if (e.orbitalHitCd or 0) > 0 then e.orbitalHitCd = max(0, e.orbitalHitCd - dt60) end
      if (e.shieldStaggerTimer or 0) > 0 then e.shieldStaggerTimer = max(0, e.shieldStaggerTimer - dt60) end
      if (e.slowTimer or 0) > 0 then e.slowTimer = max(0, e.slowTimer - dt60) end
      if (e.freezeTimer or 0) > 0 then e.freezeTimer = max(0, e.freezeTimer - dt60) end
      if (e.stunTimer or 0) > 0 then e.stunTimer = max(0, e.stunTimer - dt60) end
      if (e.confusedTimer or 0) > 0 then e.confusedTimer = max(0, e.confusedTimer - dt60) end
      if (e.vulnerableTimer or 0) > 0 then
        e.vulnerableTimer = max(0, e.vulnerableTimer - dt60)
        if e.vulnerableTimer <= 0 then e.isVulnerable = false end
      end
      if (e.roarMarkTimer or 0) > 0 then e.roarMarkTimer = max(0, e.roarMarkTimer - dt60) end
      if (e.inAcidPuddleTimer or 0) > 0 then
        e.inAcidPuddleTimer = max(0, e.inAcidPuddleTimer - dt60)
        if e.inAcidPuddleTimer <= 0 then e.inAcidPuddle = false end
      end
      if (e.spikeBurstTimer or 0) > 0 then e.spikeBurstTimer = max(0, e.spikeBurstTimer - dt60) end

      -- Acid Stack & DoT
      if (e.acidStackTimer or 0) > 0 then
        e.acidStackTimer = max(0, e.acidStackTimer - dt60)
        if e.acidStackTimer <= 0 then e.acidStacks = 0 end
      end
      if (e.acidBurnTimer or 0) > 0 then
        e.acidBurnTimer = max(0, e.acidBurnTimer - dt60)
        e.acidTickAcc = (e.acidTickAcc or 0) + dt60
        if e.acidTickAcc >= 20 then
          e.acidTickAcc = e.acidTickAcc - 20
          local dot = max(2, (e.acidBurnDps or 8) * (1 + 0.15 * (e.acidStacks or 1)) * 0.35)
          combat.applyEnemyDamage(world, player, e, dot, 0, 0, 0, false, audioMod, "DOT", onDeathFn)
        end
      end

      -- Fire Burn DoT (Staff / Ignis flame dash)
      if not e.dead and (e.fireBurnTimer or 0) > 0 then
        e.fireBurnTimer = max(0, e.fireBurnTimer - dt60)
        e.fireTickAcc = (e.fireTickAcc or 0) + dt60
        if e.fireTickAcc >= 24 then
          e.fireTickAcc = e.fireTickAcc - 24
          local dot = max(3, (e.fireBurnDps or 10) * 0.45)
          combat.applyEnemyDamage(world, player, e, dot, 0, 0, 0, e.fireBurnIsCrit, audioMod, "DOT", onDeathFn)
        end
      end
    end
  end

  -- Hero ULT continuous ambient particles (Kragdor fury sparks + Valeria backpack steam)
  if player and world.particles then
    local fcInt = math.floor(world.frameCount or player.tFrame or 0)
    local prevInt = math.floor(max(0, (world.frameCount or player.tFrame or 0) - dt60))
    if fcInt > prevInt then
      if (player.berserkTimer or 0) > 0 and (fcInt % 6 == 0) then
        combat.addHitParticles(world, player.x + (math.random() - 0.5) * 24, player.y + (math.random() - 0.5) * 24, "#e74c3c", 1)
      end
      if player.characterKey == "ALCHEMIST" then
        local activeUl = (player.alchemistSkillTimer or 0) > 0 or (player.alchemistBuffTimer or 0) > 0
        local ventFreq = activeUl and 3 or (player.isMoving and 14 or 34)
        if fcInt % ventFreq == 0 then
          local ventX = player.x - (player.facing or 1) * 9
          local ventY = player.y - 14
          local pCol = activeUl
            and (player.evolvedPotion and "#e056fd" or "#d6a2e8")
            or (player.evolvedPotion and "#a29bfe" or "#9b59b6")
          combat.addHitParticles(world, ventX, ventY, pCol, (player.alchemistSkillTimer or 0) > 0 and 3 or 1)
        end
        if (player.alchemistBuffTimer or 0) > 0 and (fcInt % 6 == 0) then
          combat.addHitParticles(world, player.x + (math.random() - 0.5) * 14, player.y + 6, "#d6a2e8", 1)
        end
      end
    end
  end

  -- Particles (linear velocity, O(1) swap-remove)
  local parts = world.particles
  if parts then
    local n = #parts
    local i = 1
    while i <= n do
      local p = parts[i]
      if p.drag then
        local d = p.drag ^ dt60
        p.vx = (p.vx or 0) * d
        p.vy = (p.vy or 0) * d
      end
      if p.vyAccel then
        p.vy = (p.vy or 0) + p.vyAccel * dt60
      end
      p.x = p.x + (p.vx or 0) * dt60
      p.y = p.y + (p.vy or 0) * dt60
      p.life = p.life - dt60
      if p.life <= 0 then
        parts[i] = parts[n]
        parts[n] = nil
        n = n - 1
      else
        i = i + 1
      end
    end
  end

  -- Damage texts (parabolic gravity +0.16, O(1) swap-remove)
  local texts = world.damageTexts
  if texts then
    local n = #texts
    local i = 1
    while i <= n do
      local t = texts[i]
      t.x = t.x + (t.vx or 0) * dt60
      t.y = t.y + (t.vy or -2.8) * dt60
      t.vy = (t.vy or -2.8) + 0.16 * dt60
      t.life = t.life - dt60
      if t.life <= 0 then
        texts[i] = texts[n]
        texts[n] = nil
        n = n - 1
      else
        i = i + 1
      end
    end
  end

  -- Combo decay
  if (world.comboTimer or 0) > 0 then
    world.comboTimer = max(0, world.comboTimer - dt60)
    if world.comboTimer <= 0 then
      world.comboKills = 0
    end
  end

  -- Announcement toast decay
  if world.announcement then
    world.announcement.timer = world.announcement.timer - dt60 / 60
    if world.announcement.timer <= 0 then
      world.announcement = nil
    end
  end
end

return M
