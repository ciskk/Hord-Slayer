-- Persistent Areas, Puddles (Acid, Fire, Poison, Frost, Consecrated Ground), Telegraphs, Shockwaves & Void Vortices
-- All enemy-owned hazard damage channels route through combat.applyPlayerDamage.

local M = {}

local sqrt = math.sqrt
local max = math.max
local min = math.min

function M.syncFollowingZones(world)
  local zones = world and world.telegraphZones
  if not zones then return end
  for i = #zones, 1, -1 do
    local z = zones[i]
    if z and z.followOwner and z.owner then
      if z.owner.dead or (z.owner.hp or 0) <= 0 then
        table.remove(zones, i)
      else
        z.x = z.owner.x or z.x
        z.y = z.owner.y or z.y
      end
    end
  end
end

function M.update(world, player, dt60, combat, onDeathFn, audioMod, cam)
  if not world or not player then return end

  -- 1. Acid / Ignis / Enemy Puddles
  local puddles = world.acidPuddles
  if puddles then
    for i = #puddles, 1, -1 do
      local p = puddles[i]
      p.life = p.life - dt60
      p.tickTimer = (p.tickTimer or 0) + dt60

      if p.isEnemy then
        if p.tickTimer >= 24 then
          p.tickTimer = p.tickTimer - 24
          local dx = player.x - p.x
          local dy = player.y - p.y
          local r = p.radius or 44
          if dx * dx + dy * dy <= (r + (player.radius or 14))^2 then
            combat.applyPlayerDamage(world, player, p.dmg or 10, {
              source = "ENEMY_PUDDLE",
              attacker = p.owner,
              iFrames = 26,
              noKnockback = true,
              audioMod = audioMod,
              cam = cam
            })
          end
        end
      else
        -- Player puddle (Acid or Ignis Fire step)
        local pr = p.radius or 46
        local pdx, pdy = player.x - p.x, player.y - p.y
        if not p.isFire and (pdx * pdx + pdy * pdy) <= pr * pr then
          if player.characterKey == "ALCHEMIST" then
            player.alchemistPuddleBuffTimer = 20
            p.healAcc = (p.healAcc or 0) + dt60
            if p.healAcc >= 36 then
              p.healAcc = p.healAcc - 36
              player.hp = min(player.maxHp, player.hp + max(1, math.floor((player.healingMultiplier or 1.0) + 0.5)))
            end
          end
        end

        -- Dissolve non-boss enemy projectiles crossing Valéria acid puddles
        if not p.isFire and world.enemyBullets and #world.enemyBullets > 0 then
          local ebList = world.enemyBullets
          local disR2 = pr * pr
          for bIdx = #ebList, 1, -1 do
            local eb = ebList[bIdx]
            if eb and not eb.isBoss then
              local bx, by = eb.x - p.x, eb.y - p.y
              if (bx * bx + by * by) <= disR2 then
                combat.addHitParticles(world, eb.x, eb.y, p.isAlchemist and (p.isEvolved and "#d6a2e8" or "#9b59b6") or "#2ecc71", 2)
                table.remove(ebList, bIdx)
              end
            end
          end
        end

        local tickInterval = p.isFire and 18 or 20
        if p.tickTimer >= tickInterval then
          p.tickTimer = p.tickTimer - tickInterval
          local puddleDmg = p.damage or max(8, player.damage * 0.40)
          local stamp = combat.nextAoeHitStamp()
          local buf, n = world.grid:getNeighborIndices(p.x, p.y, pr + 28)
          for k = 1, n do
            local e = world.enemies[buf[k]]
            if e and not e.dead and e.hp > 0 and e.isTargetable ~= false then
              local root = combat.getDamageTarget(e)
              if root._aoeHitStamp ~= stamp then
                local dx = e.x - p.x
                local dy = e.y - p.y
                local er = e.radius or 12
                if dx * dx + dy * dy <= (pr + er) * (pr + er) then
                  root._aoeHitStamp = stamp
                  if p.isFire then
                    combat.applyFireBurn(root, 140, puddleDmg * 0.7, false)
                  else
                    root.acidStacks = min(5, (root.acidStacks or 0) + 1)
                    root.acidStackTimer = 180
                    root.acidBurnTimer = max(root.acidBurnTimer or 0, 160)
                    root.acidBurnDps = max(root.acidBurnDps or 0, puddleDmg)
                    root.inAcidPuddle = true
                    root.inAcidPuddleTimer = 24
                    combat.applySlow(root, player, 45)
                  end
                  local potMult = (root.baseType == "LITOCISTO" and not p.isFire) and 4.0 or 1.0
                  combat.applyEnemyDamage(world, player, e, puddleDmg * 0.55 * potMult, 0, 0, 0, false, audioMod, "DOT", onDeathFn)
                end
              end
            end
          end
        end
      end

      if p.life <= 0 then
        table.remove(puddles, i)
      end
    end
  end

  -- 2. Persistent enemy areas (Poison clouds, Frost zones, Consecrated hazards)
  local areas = world.persistentAreas
  if areas then
    for i = #areas, 1, -1 do
      local a = areas[i]
      a.life = a.life - dt60
      a.tickTimer = (a.tickTimer or 0) + dt60
      if a.tickTimer >= 22 then
        a.tickTimer = a.tickTimer - 22
        local dx = player.x - a.x
        local dy = player.y - a.y
        local r = a.radius or 52
        if dx * dx + dy * dy <= (r + (player.radius or 14))^2 and (player.invisTimer or 0) <= 0 and not player.isPhasing then
          if a.kind == "FROST" then
            player.slowTimer = max(player.slowTimer or 0, 35)
          end
          combat.applyPlayerDamage(world, player, a.dmg or 9, {
            source = "PERSISTENT_AREA",
            attacker = a.owner,
            iFrames = 26,
            noKnockback = true,
            audioMod = audioMod,
            cam = cam
          })
        end
      end
      if a.life <= 0 then
        table.remove(areas, i)
      end
    end
  end

  -- 3. Telegraph Zones (countdown -> burst hazard / explosion / strike)
  M.syncFollowingZones(world)
  local zones = world.telegraphZones
  if zones then
    for i = #zones, 1, -1 do
      local z = zones[i]
      z.timer = (z.timer or 0) + dt60
      local dur = z.duration or 45
      if z.timer >= dur then
        local dx = player.x - z.x
        local dy = player.y - z.y
        local r = z.radius or 55
        if dx * dx + dy * dy <= (r + (player.radius or 14) - 4)^2 then
          combat.applyPlayerDamage(world, player, z.dmg or 16, {
            source = z.kind or "TELEGRAPH_BLAST",
            attacker = z.owner,
            iFrames = 32,
            knockback = 7.0,
            audioMod = audioMod,
            cam = cam
          })
        end
        if z.spawnPuddle and world.acidPuddles then
          world.acidPuddles[#world.acidPuddles + 1] = {
            x = z.x, y = z.y,
            radius = z.radius * 0.75,
            life = 180, maxLife = 180,
            isEnemy = true, dmg = z.puddleDmg or 8, tickTimer = 0,
            color = z.color or "#ff5252",
            owner = z.owner,
          }
        end
        combat.addHitParticles(world, z.x, z.y, z.color or "#ff4757", 10)
        table.remove(zones, i)
      end
    end
  end

  -- 4. Expanding Shockwaves
  local waves = world.shockwaves
  if waves then
    for i = #waves, 1, -1 do
      local w = waves[i]
      local prevR = w.curRadius or (w.startRadius or 10)
      w.life = (w.life or 0) - dt60
      local maxL = w.maxLife or 40
      local prog = 1 - max(0, w.life / maxL)
      w.curRadius = (w.startRadius or 10) + ((w.maxRadius or 180) - (w.startRadius or 10)) * prog
      if not w.hitPlayer and (player.invisTimer or 0) <= 0 and not player.isPhasing then
        local dx = player.x - w.x
        local dy = player.y - w.y
        local dist = sqrt(dx * dx + dy * dy)
        local band = w.bandWidth or 18
        if dist >= max(0, prevR - band) and dist <= w.curRadius + band then
          w.hitPlayer = true
          combat.applyPlayerDamage(world, player, w.dmg or 14, {
            source = "SHOCKWAVE",
            attacker = w.owner or w,
            iFrames = 30,
            knockback = 8.0,
            audioMod = audioMod,
            cam = cam
          })
        end
      end
      if w.life <= 0 then
        table.remove(waves, i)
      end
    end
  end

  -- 5. Void Vortices (pull + center damage)
  local vortices = world.voidVortices
  if vortices then
    for i = #vortices, 1, -1 do
      local v = vortices[i]
      v.life = (v.life or 0) - dt60
      v.tickTimer = (v.tickTimer or 0) + dt60
      local dx = v.x - player.x
      local dy = v.y - player.y
      local dist = max(1, sqrt(dx * dx + dy * dy))
      local pullR = v.pullRadius or 210
      if dist <= pullR and (player.dashDuration or 0) <= 0 and (player.ignisDashDuration or 0) <= 0 and (player.invisTimer or 0) <= 0 and not player.isPhasing then
        local pullStrength = (v.pullStrength or 1.85) * (1 - dist / (pullR * 1.15))
        player.x = player.x + (dx / dist) * pullStrength * dt60
        player.y = player.y + (dy / dist) * pullStrength * dt60
      end
      if dist <= (v.coreRadius or 34) and v.tickTimer >= 22 then
        v.tickTimer = 0
        combat.applyPlayerDamage(world, player, v.dmg or 12, {
          source = "VOID_VORTEX",
          attacker = v.owner,
          iFrames = 26,
          noKnockback = true,
          audioMod = audioMod,
          cam = cam
        })
      end
      if v.life <= 0 then
        table.remove(vortices, i)
      end
    end
  end
end

return M
