-- Enemy-vs-enemy soft separation and Player-vs-enemy collision physics
-- Faithful to src/systems/physics.js

local arenaObstacles = require("src.world.arenaObstacles")
local i18n = require("src.core.i18n")

local M = {}

local sqrt = math.sqrt
local max = math.max
local min = math.min
local floor = math.floor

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

local FLYING_TYPES = {
  BAT = true,
  VAMPIRE_GARGOYLE = true,
  BLOOD_GARGOYLE = true,
  MIRROR_BANSHEE = true,
  MOBILE_HIVE = true,
}

function M.update(world, player, dt60, combat, onDeathFn, audioMod, cam)
  if not world or not player then return end
  local enemies = world.enemies
  local grid = world.grid
  local buckets = grid.buckets
  local count = #enemies
  local px, py = player.x, player.y

  -- 1. Soft separation between nearby enemies (direct SpatialGrid bucket iteration, zero buffer copy)
  for i = 1, count do
    local a = enemies[i]
    if a and not a.dead and a.hp > 0 then
      local ax, ay = a.x, a.y
      local dxP = ax - px
      local dyP = ay - py
      if dxP * dxP + dyP * dyP <= 750 * 750 then
        local skipA = (a.baseType == "BAT")
          or a.isBossSubTarget
          or (a.baseType == "STALKER" and a.isTargetable == false)
          or (a.emergeTimer or 0) > 0
          or (a.isBoss and (a.mistState == "DASHING" or a.actionState == "TELEPORTING" or a.actionState == "SPAWN_INTRO" or a.actionState == "DEATH_COLLAPSE" or a.state == "DASH" or a.state == "DASH_STRIKE" or a.state == "TELEPORT" or a.isSubmerged or a.actionState == "DUNE_LEAP" or a.actionState == "BURROW_DIVE" or a.actionState == "BURROW_CHASE" or a.actionState == "BREACH_WINDUP" or a.actionState == "CATACLYSM_LEAP" or a.actionState == "CATACLYSM_BREACH_WINDUP" or a.actionState == "CATACLYSM_DIVE" or a.actionState == "CATACLYSM_BURROW_REPOSITION" or a.actionState == "SUBTERRANEAN"))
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
                      and not (b.isBoss and (b.mistState == "DASHING" or b.actionState == "TELEPORTING" or b.actionState == "SPAWN_INTRO" or b.actionState == "DEATH_COLLAPSE" or b.state == "DASH" or b.state == "DASH_STRIKE" or b.state == "TELEPORT" or b.isSubmerged or b.actionState == "DUNE_LEAP" or b.actionState == "BURROW_DIVE" or b.actionState == "BURROW_CHASE" or b.actionState == "BREACH_WINDUP" or b.actionState == "CATACLYSM_LEAP" or b.actionState == "CATACLYSM_BREACH_WINDUP" or b.actionState == "CATACLYSM_DIVE" or b.actionState == "CATACLYSM_BURROW_REPOSITION" or b.actionState == "SUBTERRANEAN")) then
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

  local pBuf, pCount = grid:getNeighborIndices(px, py, 95)
  for k = 1, pCount do
    local e = enemies[pBuf[k]]
    if e and not e.dead and e.hp > 0 and (e.emergeTimer or 0) <= 0 and not e.isBossSubTarget and not (e.baseType == "STALKER" and e.isTargetable == false)
      and not (e.isBoss and (e.mistState == "DASHING" or e.actionState == "TELEPORTING" or e.actionState == "SPAWN_INTRO" or e.actionState == "DEATH_COLLAPSE" or e.isSubmerged or e.actionState == "DUNE_LEAP" or e.actionState == "BURROW_DIVE" or e.actionState == "BURROW_CHASE" or e.actionState == "BREACH_WINDUP" or e.actionState == "CATACLYSM_LEAP" or e.actionState == "CATACLYSM_BREACH_WINDUP" or e.actionState == "CATACLYSM_DIVE" or e.actionState == "CATACLYSM_BURROW_REPOSITION" or e.actionState == "SUBTERRANEAN")) then
      local er = e.radius or 14
      local dx = px - e.x
      local dy = py - e.y
      local minDist = pr + er
      local d2 = dx * dx + dy * dy
      if d2 < minDist * minDist then
        local d = sqrt(max(0.0001, d2))
        local overlap = minDist - d
        local nx = (d > 0.0001) and (dx / d) or 1
        local ny = (d > 0.0001) and (dy / d) or 0

        if isPhasing and not e.isBoss and not e.isMiniBoss then
          -- Rogue Phantom Veil phasing shove + stun (never displace bosses/minibosses)
          local push = overlap + pSpd * 3.2 * dt60
          e.x = e.x - nx * push
          e.y = e.y - ny * push
          e.stunTimer = max(e.stunTimer or 0, 22)
          if combat and combat.cancelEnemyMeleeAttack then
            combat.cancelEnemyMeleeAttack(e, 20)
          end
        else
          if isShieldBash and not e.isBoss then
            e.x = e.x - nx * (overlap + 14 * dt60)
            e.y = e.y - ny * (overlap + 14 * dt60)
            e.stunTimer = max(e.stunTimer or 0, 35)
          elseif e.isBoss or e.isMiniBoss then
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
        if dxP * dxP + dyP * dyP <= 950 * 950 then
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
              if audioMod and audioMod.play and love and love.timer and dxP * dxP + dyP * dyP <= 560 * 560 then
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
