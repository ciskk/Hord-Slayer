-- Player & Enemy Projectiles system with SpatialGrid collision checks
local graphicsQuality = require("src.core.graphicsQuality")
local kaelUlt = require("src.render.kaelUlt")
local arenaObstacles = require("src.world.arenaObstacles")

local M = {}

local sqrt = math.sqrt
local max = math.max
local min = math.min

local lastObstacleSfxTime = 0
local MOB_FADE_FRAMES = 18
local BOSS_MAX_SAFETY_AGE = 1800

local function isBossOrMinibossBullet(eb)
  if not eb then return false end
  if eb.isBoss or eb.isBossProjectile or eb.isMiniBoss or eb.isReaperProjectile or eb.bossId then
    return true
  end
  local own = eb.owner or eb.parentEntity
  if own and (own.isBoss or own.isMiniBoss) then
    return true
  end
  return false
end

local function spawnEnemyBulletEndVfx(world, eb, combat, isHit)
  if not combat or not combat.addHitParticles or not eb or eb.showcaseFreeze then return end
  local kind = eb.bulletType or eb.kind or "DEFAULT"
  if kind == "TECH" then
    combat.addHitParticles(world, eb.x, eb.y, eb.color or "#ff5944", isHit and 3 or 2)
    combat.addHitParticles(world, eb.x, eb.y, "#ffffff", 1)
  elseif kind == "ACID_SPIT" then
    combat.addHitParticles(world, eb.x, eb.y, "#2ecc71", isHit and 4 or 3)
  elseif kind == "FIRE_SHRAPNEL" then
    combat.addHitParticles(world, eb.x, eb.y, "#f39c12", isHit and 3 or 2)
  elseif kind == "CHAOS" then
    combat.addHitParticles(world, eb.x, eb.y, "#e74c3c", isHit and 3 or 2)
  elseif kind == "MAGMA_ORB" then
    combat.addHitParticles(world, eb.x, eb.y, "#f39c12", isHit and 3 or 2)
    if isHit then
      combat.addHitParticles(world, eb.x, eb.y, "#fff176", 1)
    end
  elseif kind == "COSMIC_BOLT" then
    combat.addHitParticles(world, eb.x, eb.y, "#e84393", 2)
    combat.addHitParticles(world, eb.x, eb.y, "#81ecec", 1)
  elseif kind == "PHALANX_JAVELIN" then
    if isHit or (#(world.particles or {}) < (graphicsQuality.getMaxParticles() * 0.75)) then
      combat.addHitParticles(world, eb.x, eb.y, eb.color or "#74b9ff", 2)
    end
  elseif kind == "QUANTUM_SHARD" then
    combat.addHitParticles(world, eb.x, eb.y, "#81ecec", isHit and 3 or 2)
  elseif kind == "CHITIN_SPIKE" or kind == "SHADOW_ORB" or kind == "BELL_WAVE" or kind == "MIRROR_SHARD" or kind == "RUNE_BOLT" then
    if isHit or (#(world.particles or {}) < (graphicsQuality.getMaxParticles() * 0.75)) then
      combat.addHitParticles(world, eb.x, eb.y, eb.color or "#a29bfe", 2)
    end
  end
end

local function handleObstacleImpact(world, player, combat, audioMod, hx, hy, mat, nx, ny)
  if combat then
    if combat.addObstacleImpactParticles then
      combat.addObstacleImpactParticles(world, hx, hy, mat, nx, ny)
    elseif combat.addHitParticles then
      combat.addHitParticles(world, hx, hy, (mat == "wood") and "#6d5839" or ((mat == "iron") and "#ffd166" or "#b7b2a3"), 4)
    end
  end
  if audioMod and audioMod.play and player and love and love.timer then
    local now = love.timer.getTime()
    if (now - lastObstacleSfxTime) >= 0.07 then
      local dx, dy = hx - (player.x or 0), hy - (player.y or 0)
      if dx * dx + dy * dy <= 520 * 520 then
        lastObstacleSfxTime = now
        audioMod.play((mat == "iron") and "blade_hit" or "hit", 0.24)
      end
    end
  end
end

local function pushTrailPoint(b, maxLen)
  if maxLen <= 0 then
    if b.trail then
      for k = #b.trail, 1, -1 do b.trail[k] = nil end
    end
    return
  end
  if not b.trail then b.trail = {} end
  while #b.trail > maxLen do table.remove(b.trail) end
  local pt
  if #b.trail >= maxLen then
    pt = table.remove(b.trail)
  else
    pt = {}
  end
  pt.x = b.x
  pt.y = b.y
  table.insert(b.trail, 1, pt)
end

function M.update(world, player, dt60, combat, onDeathFn, audioMod, cam)
  if not world or not player then return end
  local grid = world.grid
  local enemies = world.enemies

  local theme = world.arenaTheme
  local checkObs = arenaObstacles.isThemeEnabled(theme)

  -- 1. Player bullets (STAFF, SWORD, POTION, HAMMER_SLAM visual)
  local bullets = world.bullets
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    b.life = (b.life or 0) - dt60

    if b.type == "STAFF" then
      local maxTrail = graphicsQuality.isPerformance() and 4 or (b.isEvolved and 12 or 9)
      b.trailAcc = (b.trailAcc or 0) + dt60
      if b.trailAcc >= 1.0 then
        b.trailAcc = b.trailAcc - 1.0
        pushTrailPoint(b, maxTrail)
      end
      local prevX, prevY = b.x, b.y
      b.x = b.x + (b.vx or 0) * dt60
      b.y = b.y + (b.vy or 0) * dt60

      local br = b.radius or 9
      if checkObs then
        local hitObs, hx, hy, mat, nx, ny = arenaObstacles.testBulletHit(theme, b.x, b.y, prevX, prevY, br * 0.65)
        if hitObs then
          handleObstacleImpact(world, player, combat, audioMod, hx, hy, mat, nx, ny)
          b.life = 0
        end
      end
      if b.life > 0 then
      local buf, n = grid:getNeighborIndices(b.x, b.y, br + 32)
      for k = 1, n do
        local e = enemies[buf[k]]
        local hitKey = e and (e.id or e) or nil
        if e and not e.dead and e.hp > 0 and (not b.hitIds or not b.hitIds[hitKey]) and e.isTargetable ~= false then
          local dx = e.x - b.x
          local dy = e.y - b.y
          local rSum = br + (e.radius or 12)
          if dx * dx + dy * dy <= rSum * rSum then
            if b.hitIds then b.hitIds[hitKey] = true end
            local dmg = b.damage or (player.damage * 1.25)
            local isCrit = false
            if (player.kaelCritBuffTimer or 0) > 0 or (player.invisTimer or 0) > 0 or math.random() < (player.critChance or 0.1) then
              isCrit = true
              dmg = dmg * (player.critMult or 1.5)
            else
              dmg = dmg * (player.nonCritDamageMult or 1.0)
            end
            local d = max(1, sqrt((b.vx or 1)^2 + (b.vy or 0)^2))
            combat.applyFireBurn(e, 180, (player.damage or 45) * (b.isEvolved and 0.50 or 0.35), isCrit)
            combat.applyEnemyDamage(world, player, e, dmg, b.knockback or 4.5, (b.vx or 0) / d, (b.vy or 0) / d, isCrit, audioMod, "STAFF", onDeathFn)
            if audioMod and audioMod.play then audioMod.play("fire_hit") end
            b.pierce = (b.pierce or 1) - 1
            if b.pierce <= 0 then
              b.life = 0
              break
            end
          end
        end
      end
      end

    elseif b.type == "SWORD" then
      b.trailAcc = (b.trailAcc or 0) + dt60
      if b.trailAcc >= 1.0 then
        b.trailAcc = b.trailAcc - 1.0
        pushTrailPoint(b, 5)
      end
      local prevX, prevY = b.x, b.y
      b.x = b.x + (b.vx or 0) * dt60
      b.y = b.y + (b.vy or 0) * dt60
      local br = b.radius or 7
      if checkObs then
        local hitObs, hx, hy, mat, nx, ny = arenaObstacles.testBulletHit(theme, b.x, b.y, prevX, prevY, br * 0.65)
        if hitObs then
          handleObstacleImpact(world, player, combat, audioMod, hx, hy, mat, nx, ny)
          b.life = 0
        end
      end
      if b.life > 0 then
      local buf, n = grid:getNeighborIndices(b.x, b.y, br + 32)
      for k = 1, n do
        local e = enemies[buf[k]]
        local hitKey = e and (e.id or e) or nil
        if e and not e.dead and e.hp > 0 and (not b.hitIds or not b.hitIds[hitKey]) and e.isTargetable ~= false then
          local dx = e.x - b.x
          local dy = e.y - b.y
          local rSum = br + (e.radius or 12)
          if dx * dx + dy * dy <= rSum * rSum then
            if b.hitIds then b.hitIds[hitKey] = true end
            local dmg = b.damage or (player.damage * 1.1)
            local isCrit = false
            if (player.kaelCritBuffTimer or 0) > 0 or (player.invisTimer or 0) > 0 or math.random() < (player.critChance or 0.1) then
              isCrit = true
              dmg = dmg * (player.critMult or 1.5)
            else
              dmg = dmg * (player.nonCritDamageMult or 1.0)
            end
            local d = max(1, sqrt((b.vx or 1)^2 + (b.vy or 0)^2))
            combat.applyEnemyDamage(world, player, e, dmg, b.knockback or 4.5, (b.vx or 0) / d, (b.vy or 0) / d, isCrit, audioMod, "SWORD", onDeathFn)
            if b.isSpectral or (player.invisTimer or 0) > 0 then
              kaelUlt.addKaelHitFissure(e.x, e.y, b.angle or 0)
              combat.addHitParticles(world, b.x, b.y, "#f3e8ff", 3)
              combat.addHitParticles(world, b.x, b.y, "#38bdf8", 3)
            end
            if audioMod and audioMod.play then audioMod.play("blade_hit") end
            b.pierce = (b.pierce or 1) - 1
            if b.pierce <= 0 then
              b.life = 0
              break
            end
          end
        end
      end
      end

    elseif b.type == "POTION" then
      b.trailAcc = (b.trailAcc or 0) + dt60
      if b.trailAcc >= 1.0 then
        b.trailAcc = b.trailAcc - 1.0
        pushTrailPoint(b, 5)
      end
      b.x = b.x + (b.vx or 0) * dt60
      b.y = b.y + (b.vy or 0) * dt60
      b.vy = (b.vy or 0) + (b.gravity or 0.24) * dt60
      b.angle = (b.angle or 0) + 0.18 * dt60
      if b.life <= 0 then
        local sx = b.targetX or b.x
        local sy = b.targetY or b.y
        local pr = b.puddleRadius or 52
        local pdur = b.puddleDuration or 280
        local dmg = b.damage or (player.damage * 0.65)
        -- Initial shatter AoE
        local stamp = combat.nextAoeHitStamp()
        local buf, n = grid:getNeighborIndices(sx, sy, pr + 25)
        for k = 1, n do
          local e = enemies[buf[k]]
          if e and not e.dead and e.hp > 0 and e.isTargetable ~= false then
            local root = combat.getDamageTarget(e)
            if root._aoeHitStamp ~= stamp then
              local dx = e.x - sx
              local dy = e.y - sy
              if dx * dx + dy * dy <= (pr + (e.radius or 12))^2 then
                root._aoeHitStamp = stamp
                root.acidStacks = min(5, (root.acidStacks or 0) + 1)
                root.acidStackTimer = 200
                root.acidBurnTimer = max(root.acidBurnTimer or 0, 180)
                root.acidBurnDps = max(root.acidBurnDps or 0, dmg * 0.6)
                combat.applySlow(root, player, 75)
                local potMult = (root.baseType == "LITOCISTO") and 4.0 or 1.0
                combat.applyEnemyDamage(world, player, e, dmg * potMult, 1.5, 0, 0, nil, audioMod, "POTION", onDeathFn)
              end
            end
          end
        end
        if world.acidPuddles then
          world.acidPuddles[#world.acidPuddles + 1] = {
            x = sx,
            y = sy,
            radius = pr,
            life = pdur,
            maxLife = pdur,
            damage = dmg * 0.40,
            tickTimer = 0,
            isFire = false,
            isAlchemist = true,
            isEvolved = b.isEvolved,
          }
        end
        combat.addHitParticles(world, sx, sy, b.isEvolved and "#d6a2e8" or "#9b59b6", 7)
        if audioMod and audioMod.play then audioMod.play("potion_shatter") end
      end
    end

    if b.life <= 0 then
      table.remove(bullets, i)
    end
  end

  -- 2. Enemy / Miniboss / Boss bullets -> routed through combat.applyPlayerDamage!
  local ebList = world.enemyBullets
  local pr = player.radius or 14
  local hasCamRect = cam and (type(cam.x) == "number") and (type(cam.y) == "number")
    and (type(cam.camViewW or cam.viewW) == "number") and (type(cam.camViewH or cam.viewH) == "number")
  local viewW = hasCamRect and (cam.camViewW or cam.viewW) or 1024
  local viewH = hasCamRect and (cam.camViewH or cam.viewH) or 576
  local viewL = hasCamRect and cam.x or ((player and player.x or 0) - viewW * 0.5)
  local viewT = hasCamRect and cam.y or ((player and player.y or 0) - viewH * 0.5)
  local viewR = viewL + viewW
  local viewB = viewT + viewH
  for i = #ebList, 1, -1 do
    local eb = ebList[i]
    if not eb.showcaseFreeze then
      local keepUntilOffscreen = isBossOrMinibossBullet(eb)
      if not keepUntilOffscreen and not eb._fadeWindow then
        eb._fadeWindow = min(MOB_FADE_FRAMES, max(6, (eb.life or 120) * 0.35))
      end

      local prevX, prevY = eb.x, eb.y
      eb.x = eb.x + (eb.vx or 0) * dt60
      eb.y = eb.y + (eb.vy or 0) * dt60
      eb.life = (eb.life or 120) - dt60
      eb._age = (eb._age or 0) + dt60

      if not keepUntilOffscreen then
        if eb.life < eb._fadeWindow then
          local t = max(0, min(1, eb.life / max(1, eb._fadeWindow)))
          eb.fadeAlpha = t * sqrt(t)
        else
          eb.fadeAlpha = nil
        end
      else
        eb.fadeAlpha = nil
      end

      local destroyed = false
      if checkObs and (keepUntilOffscreen or eb.life > 0) then
        local hitObs, hx, hy, mat, nx, ny = arenaObstacles.testBulletHit(theme, eb.x, eb.y, prevX, prevY, (eb.radius or 5) * 0.7)
        if hitObs then
          handleObstacleImpact(world, player, combat, audioMod, hx, hy, mat, nx, ny)
          spawnEnemyBulletEndVfx(world, eb, combat, true)
          eb._vfxDone = true
          destroyed = true
        end
      end

      if not destroyed and (player.invisTimer or 0) <= 0 and not player.isPhasing
        and (keepUntilOffscreen or (eb.life > 0 and (eb.fadeAlpha or 1) >= 0.25)) then
        local dx = player.x - eb.x
        local dy = player.y - eb.y
        local hitR = pr + (eb.radius or 5)
        if dx * dx + dy * dy <= hitR * hitR then
          combat.applyPlayerDamage(world, player, eb.dmg or 10, {
            source = eb.kind or "ENEMY_BULLET",
            attacker = eb.owner or eb.parentEntity or eb,
            iFrames = 24,
            knockback = eb.knockback or 3.5,
            audioMod = audioMod,
            cam = cam
          })
          spawnEnemyBulletEndVfx(world, eb, combat, true)
          eb._vfxDone = true
          destroyed = true
        end
      end

      local shouldRemove
      if destroyed then
        shouldRemove = true
      elseif keepUntilOffscreen then
        local offMargin = max(60, (eb.radius or 6) * 4.5)
        local onScreen = (eb.x >= viewL - offMargin) and (eb.x <= viewR + offMargin)
          and (eb.y >= viewT - offMargin) and (eb.y <= viewB + offMargin)
        if onScreen then
          eb._seenOnScreen = true
        end
        local vx, vy = eb.vx or 0, eb.vy or 0
        local stalled = (vx * vx + vy * vy) < 0.0025
        shouldRemove = (not onScreen and (eb._seenOnScreen or eb.life <= 0))
          or (stalled and eb.life <= 0)
          or (eb._age >= BOSS_MAX_SAFETY_AGE)
      else
        shouldRemove = (eb.life <= 0)
      end

      if shouldRemove then
        if eb.parentEntity and eb.parentEntity.activeChainHook == eb then
          eb.parentEntity.activeChainHook = nil
        end
        table.remove(ebList, i)
      end
    end
  end
end

return M
