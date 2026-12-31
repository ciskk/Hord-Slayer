-- Enemy-vs-enemy soft separation and Player-vs-enemy collision physics
-- Faithful to src/systems/physics.js

local arenaObstacles = require("src.world.arenaObstacles")
local i18n = require("src.core.i18n")

local M = {}

local sqrt = math.sqrt
local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil

local cactusAttacker = {
  x = 0,
  y = 0,
  sourceName = "Cacto do Deserto",
  color = "#5f8d4e",
}
local lastMobCactusSfxTime = 0

local CELL_SIZE = 75
local GRID_OFFSET = 16384
local GRID_STRIDE = 32768
local sepFrameParity = 0

local FLYING_TYPES = {
  BAT = true,
  VAMPIRE_GARGOYLE = true,
  BLOOD_GARGOYLE = true,
  MIRROR_BANSHEE = true,
  MOBILE_HIVE = true,
}

local function isBossIntangible(b)
  if not b or b.dead or (b.hp or 0) <= 0 then return true end
  local st = b.actionState
  local stAlt = b.state
  return b.mistState == "DASHING"
    or st == "TELEPORTING" or st == "SPAWN_INTRO" or st == "DEATH_COLLAPSE"
    or stAlt == "DASH" or stAlt == "DASH_STRIKE" or stAlt == "TELEPORT"
    or b.isSubmerged
    or st == "DUNE_LEAP" or st == "BURROW_DIVE" or st == "BURROW_CHASE" or st == "BREACH_WINDUP"
    or st == "CATACLYSM_LEAP" or st == "CATACLYSM_BREACH_WINDUP" or st == "CATACLYSM_DIVE"
    or st == "CATACLYSM_BURROW_REPOSITION" or st == "SUBTERRANEAN"
end

function M.update(world, player, dt60, combat, onDeathFn, audioMod, cam)
  if not world or not player then return end
  local enemies = world.enemies
  local grid = world.grid
  local buckets = grid.buckets
  local count = #enemies
  local px, py = player.x, player.y

  -- 1. Soft separation between nearby enemies (direct SpatialGrid bucket iteration, zero buffer copy)
  sepFrameParity = 1 - sepFrameParity
  for i = 1, count do
    local a = enemies[i]
    if a and not a.dead and a.hp > 0 then
      local ax, ay = a.x, a.y
      local dxP = ax - px
      local dyP = ay - py
      local d2P = dxP * dxP + dyP * dyP
      if d2P <= 750 * 750 and (d2P <= 380 * 380 or ((i + sepFrameParity) % 2 == 0)) then
        local skipA = (a.baseType == "BAT")
          or a.isBossSubTarget
          or (a.baseType == "STALKER" and a.isTargetable == false)
          or (a.emergeTimer or 0) > 0
          or (a.isBoss and isBossIntangible(a))
        if not skipA then
          local ar = a.radius or 14
          local rQuery = ar + 36
          local minCx = floor((ax - rQuery) / CELL_SIZE)
          local maxCx = floor((ax + rQuery) / CELL_SIZE)
          local minCy = floor((ay - rQuery) / CELL_SIZE)
          local maxCy = floor((ay + rQuery) / CELL_SIZE)
          for cx = minCx, maxCx do
            local rowOff = (cx + GRID_OFFSET) * GRID_STRIDE
            for cy = minCy, maxCy do
              local list = buckets[rowOff + (cy + GRID_OFFSET)]
              if list then
                for k = 1, #list do
                  local j = list[k]
                  if j > i then
                    local b = enemies[j]
                    if b and not b.dead and b.hp > 0 and b.baseType ~= "BAT" and not b.isBossSubTarget and not (b.baseType == "STALKER" and b.isTargetable == false) and (b.emergeTimer or 0) <= 0
                      and not (b.isBoss and isBossIntangible(b)) then
                      local dx = b.x - a.x
                      local dy = b.y - a.y
                      local br = b.radius or 14
                      local minDist = ar + br
                      local d2 = dx * dx + dy * dy
                      if d2 > 0.0001 and d2 < minDist * minDist then
                        local d = sqrt(d2)
                        local push = (minDist - d) * 0.5
                        local nx = dx / d
                        local ny = dy / d
                        if a.isBoss then
                          b.x = b.x + nx * push * 2
                          b.y = b.y + ny * push * 2
                        elseif b.isBoss then
                          a.x = a.x - nx * push * 2
                          a.y = a.y - ny * push * 2
                        else
                          a.x = a.x - nx * push
                          a.y = a.y - ny * push
                          b.x = b.x + nx * push
                          b.y = b.y + ny * push
                        end
                      elseif d2 <= 0.0001 then
                        a.x = a.x - 0.5
                        b.x = b.x + 0.5
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  -- 2. Player vs Enemy collision + body contact damage
  local pr = player.radius or 14
  local pSpd = player.speed or 3.5
  local isPhasing = not not (player.isPhasing or ((player.invisTimer or 0) > 0))
  local isShieldBash = (player.knightShieldBashTimer or 0) > 0
  local isBerserk = (player.berserkTimer or 0) > 0

  -- Resolve Apophis sandstone outcrop & Monolith basalt pillar collisions before boss/bodyNode solid push
  local cb = world.currentBoss
  if cb and cb.bossId == 5 and not cb.dead and cb.outcrops and #cb.outcrops > 0 then
    local apophisMod = package.loaded["src.entities.bosses.apophis"]
    if apophisMod and apophisMod.resolveOutcropPlayerCollision then
      apophisMod.resolveOutcropPlayerCollision(world, player, cb)
      if world.frameCount ~= nil then
        world._outcropPushFrame = world.frameCount
      end
    end
  elseif cb and cb.bossId == 2 and not cb.dead and cb.pillars and #cb.pillars > 0 then
    local monolithMod = package.loaded["src.entities.bosses.abyssalMonolith"]
    if monolithMod and monolithMod.resolvePillarPlayerCollision then
      monolithMod.resolvePillarPlayerCollision(world, player, cb)
      if world.frameCount ~= nil then
        world._pillarPushFrame = world.frameCount
      end
    end
  end

  local stepDx = player.lastStepX or 0
  local stepDy = player.lastStepY or 0
  player.lastStepX = 0
  player.lastStepY = 0
  local stepLenSq = stepDx * stepDx + stepDy * stepDy
  if stepLenSq > 100 and stepLenSq <= 4096 then
    local stepLen = sqrt(stepLenSq)
    local subSteps = max(2, ceil(stepLen / 7.5))
    local curX = player.x - stepDx
    local curY = player.y - stepDy
    local incX = stepDx / subSteps
    local incY = stepDy / subSteps
    for _ = 1, subSteps do
      curX = curX + incX
      curY = curY + incY
      local sBuf, sCount = grid:getNeighborIndices(curX, curY, 96)
      for sk = 1, sCount do
        local se = enemies[sBuf[sk]]
        if se and not se.dead and (se.hp or 0) > 0 and (se.emergeTimer or 0) <= 0 then
          local solidBoss = se.isBoss and not isBossIntangible(se)
          local solidNode = se.isBossBodyNode == true and se.isTargetable ~= false and not se.isElevated and not isBossIntangible(se.parentBoss)
          if solidBoss or solidNode then
            local er = se.radius or 14
            local dx = curX - se.x
            local dy = curY - se.y
            local minDist = pr + er
            local d2 = dx * dx + dy * dy
            if d2 < minDist * minDist then
              local d = sqrt(max(0.0001, d2))
              local overlap = minDist - d
              local nx = (d > 0.0001) and (dx / d) or 1
              local ny = (d > 0.0001) and (dy / d) or 0
              curX = curX + nx * overlap
              curY = curY + ny * overlap
            end
          end
        end
      end
    end
    player.x = curX
    player.y = curY
  end

  local pBuf, pCount = grid:getNeighborIndices(player.x, player.y, 96)
  for k = 1, pCount do
    local e = enemies[pBuf[k]]
    if e and not e.dead and e.hp > 0 and (e.emergeTimer or 0) <= 0
      and not (e.baseType == "STALKER" and e.isTargetable == false)
      and not (e.isBoss and isBossIntangible(e)) then
      local isSolidBodyNode = (e.isBossBodyNode == true and e.isTargetable ~= false and not e.isElevated and not isBossIntangible(e.parentBoss))
      if (not e.isBossSubTarget) or isSolidBodyNode then
        local er = e.radius or 14
        local dx = player.x - e.x
        local dy = player.y - e.y
        local minDist = pr + er
        local d2 = dx * dx + dy * dy
        if d2 < minDist * minDist then
          local d = sqrt(max(0.0001, d2))
          local overlap = minDist - d
          local nx = (d > 0.0001) and (dx / d) or 1
          local ny = (d > 0.0001) and (dy / d) or 0

          if isPhasing and not e.isBoss and not e.isMiniBoss and not isSolidBodyNode then
            -- Rogue Phantom Veil phasing shove + stun (never displace bosses/minibosses)
            local push = overlap + pSpd * 3.2 * dt60
            e.x = e.x - nx * push
            e.y = e.y - ny * push
            e.stunTimer = max(e.stunTimer or 0, 22)
            if combat and combat.cancelEnemyMeleeAttack then
              combat.cancelEnemyMeleeAttack(e, 20)
            end
          else
            if isShieldBash and not e.isBoss and not isSolidBodyNode then
              e.x = e.x - nx * (overlap + 14 * dt60)
              e.y = e.y - ny * (overlap + 14 * dt60)
              e.stunTimer = max(e.stunTimer or 0, 35)
            elseif e.isBoss or e.isMiniBoss or isSolidBodyNode then
              -- Heavy boss/miniboss pushes player 100% (no passive BOSS_TOUCH damage; attacks deal damage explicitly)
              player.x = player.x + nx * overlap
              player.y = player.y + ny * overlap
            elseif e.combatState == "WINDUP" or e.combatState == "STRIKE" then
              -- Attacking enemies get pushed aside without slowing player
              e.x = e.x - nx * overlap
              e.y = e.y - ny * overlap
            else
              local eliteWeight = e.isElite and 0.55 or 1.0
              local berserkMult = isBerserk and 1.75 or 1.0
              local slideMult = 1.30 * berserkMult * eliteWeight
              e.x = e.x - nx * overlap * 0.72 * slideMult
              e.y = e.y - ny * overlap * 0.72 * slideMult
              player.x = player.x + nx * overlap * 0.28 / berserkMult
              player.y = player.y + ny * overlap * 0.28 / berserkMult
            end
          end
        end
      end
    end
  end

  -- 3. Physical solid obstacles (active ONLY in horde arenas: CEMETERY, DESERT, HIGHLANDS, SANCTUARY)
  local theme = world.arenaTheme
  if arenaObstacles.isThemeEnabled(theme) then
    local hasHazards = arenaObstacles.hasThemeHazards(theme)
    if not isPhasing then
      local nx, ny, hit, nvx, nvy = arenaObstacles.resolveCircle(theme, player.x, player.y, pr, player.vx, player.vy)
      if hit then
        player.x, player.y = nx, ny
        if nvx and nvy then player.vx, player.vy = nvx, nvy end
      end
      if hasHazards and combat and combat.applyPlayerDamage then
        local haz, hnx, hny = arenaObstacles.findTouchingHazard(theme, player.x, player.y, pr, 2.5)
        if haz and haz.foot then
          local cName = i18n.t("match.death.cactus")
          if cName == "match.death.cactus" then cName = "Cacto do Deserto" end
          local cSrc = i18n.t("match.death.cactusThorns")
          if cSrc == "match.death.cactusThorns" then cSrc = "CACTUS" end
          cactusAttacker.x = haz.foot.x
          cactusAttacker.y = haz.foot.y
          cactusAttacker.sourceName = cName
          local prevIf = player.iFrames or 0
          combat.applyPlayerDamage(world, player, 10, {
            source = cSrc,
            attacker = cactusAttacker,
            iFrames = 34,
            knockback = 4.2,
            noReflect = true,
            shake = 4,
            sfx = "hit",
            audioMod = audioMod,
            cam = cam,
          })
          if (player.iFrames or 0) > prevIf or world.isGameOver then
            local cx = haz.foot.x + hnx * haz.foot.r
            local cy = haz.foot.y + hny * haz.foot.r
            combat.addHitParticles(world, cx, cy, "#8cb369", 3)
            combat.addHitParticles(world, cx, cy, "#f0e4c0", 3)
          end
        end
      end
    end
    for i = 1, count do
      local e = enemies[i]
      if e and not e.dead and e.hp > 0 and not e.isBoss and not e.isBossSubTarget
        and not FLYING_TYPES[e.baseType]
        and not (e.baseType == "STALKER" and e.isTargetable == false)
        and e.leapState ~= "jumping" then
        if hasHazards and (e.cactusHitCd or 0) > 0 then
          e.cactusHitCd = max(0, e.cactusHitCd - dt60)
        end
        local dxP, dyP = e.x - player.x, e.y - player.y
        local dSqP = dxP * dxP + dyP * dyP
        local nearResolveSq = hasHazards and (720 * 720) or (560 * 560)
        local shouldResolve = (dSqP <= nearResolveSq)
          or ((not hasHazards) and dSqP <= 860 * 860 and (((world.frameCount or 0) + (e.id or i)) % 2 == 0))
        if shouldResolve then
          local er = e.radius or 14
          local ex, ey, eHit = arenaObstacles.resolveCircle(theme, e.x, e.y, er)
          if eHit then e.x, e.y = ex, ey end
          if hasHazards and combat and combat.applyEnemyDamage
            and (e.cactusHitCd or 0) <= 0
            and (e.emergeTimer or 0) <= 0
            and not e.isAirborne
            and e.currentSkill ~= "POUNCE" then
            local haz, hnx, hny = arenaObstacles.findTouchingHazard(theme, e.x, e.y, er, 2.5)
            if haz and haz.foot then
              e.cactusHitCd = 32
              local mobDmg = min(e.isMiniBoss and 75 or 55, max(18, floor((e.maxHp or 120) * 0.12 + 0.5)))
              local side = ((e.flankBias or 1) >= 0) and 1 or -1
              local rx = hnx - hny * side * 0.35
              local ry = hny + hnx * side * 0.35
              local rlen = sqrt(rx * rx + ry * ry)
              if rlen > 1e-4 then rx, ry = rx / rlen, ry / rlen end
              combat.applyEnemyDamage(world, player, e, mobDmg, 3.8, rx, ry, false, audioMod, "CACTUS", onDeathFn)
              combat.addHitParticles(world, haz.foot.x + hnx * haz.foot.r, haz.foot.y + hny * haz.foot.r, "#f0e4c0", 3)
              if audioMod and audioMod.play and love and love.timer and dSqP <= 560 * 560 then
                local now = love.timer.getTime()
                if (now - lastMobCactusSfxTime) >= 0.09 then
                  lastMobCactusSfxTime = now
                  audioMod.play("hit", 0.24)
                end
              end
            end
          end
        end
      end
    end
  end

  -- Clamp player inside active arena bounds if boss arena active
  if world.arenaBounds then
    local ab = world.arenaBounds
    local margin = (player.radius or 14) + 6
    if ab.type == "circle" then
      local dx = player.x - ab.cx
      local dy = player.y - ab.cy
      local maxR = ab.radius - margin
      local dist = sqrt(dx * dx + dy * dy)
      if dist > maxR and dist > 0.001 then
        player.x = ab.cx + (dx / dist) * maxR
        player.y = ab.cy + (dy / dist) * maxR
      end
    elseif ab.minX then
      player.x = max(ab.minX + margin, min(ab.maxX - margin, player.x))
      player.y = max(ab.minY + margin, min(ab.maxY - margin, player.y))
    end
  end
end

return M
