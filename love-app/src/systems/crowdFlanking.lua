-- Collective Horde Intelligence: Zero-GC port of src/systems/enemyLifecycle/crowdFlanking.js
-- + Physical obstacle steering avoidance so mobs curve smoothly around trees, walls, and tombs.

local arenaObstacles = require("src.world.arenaObstacles")

local M = {}

local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor

local CELL_SIZE = 75
local GRID_OFFSET = 16384
local GRID_STRIDE = 32768

M.CONFIG = {
  probeDist = 40,
  probeRadius = 48,
  corridorHalfWidth = 26,
  minFrontAllies = 2,
  deflectionAngle = 0.68, -- ~39 deg
  durationFrames = 24,
  meleeDisengageDist = 45,
  maxSimDistSq = 650 * 650,
  checkInterval = 8,
}

local FLYING_TYPES = {
  BAT = true,
  VAMPIRE_GARGOYLE = true,
  BLOOD_GARGOYLE = true,
  MOBILE_HIVE = true,
}

local ALL_FLYING_TYPES = {
  BAT = true,
  VAMPIRE_GARGOYLE = true,
  BLOOD_GARGOYLE = true,
  MIRROR_BANSHEE = true,
  MOBILE_HIVE = true,
}

function M.isFlying(typeKey)
  return ALL_FLYING_TYPES[typeKey] == true
end

function M.evaluateCrowdFlanking(e, angleToPlayer, distToPlayer, frameCount, world, force)
  if not e or e.canFlank == false then return end
  if distToPlayer <= M.CONFIG.meleeDisengageDist then return end
  if distToPlayer * distToPlayer > M.CONFIG.maxSimDistSq then return end

  if not force and frameCount ~= nil then
    local interval = e.flankCheckInterval or M.CONFIG.checkInterval
    local offset = e.id or floor((e.phaseOffset or 0) * 100)
    if floor(frameCount + offset) % interval ~= 0 then
      return
    end
  end

  local enemies = world and world.enemies
  if not enemies or #enemies == 0 then return end

  local forwardX = cos(angleToPlayer)
  local forwardY = sin(angleToPlayer)
  local probeX = e.x + forwardX * M.CONFIG.probeDist
  local probeY = e.y + forwardY * M.CONFIG.probeDist

  local frontBlockedCount = 0
  local leftCrowdCount = 0
  local rightCrowdCount = 0
  local eIsBat = (e.baseType == "BAT")
  local corrHW = M.CONFIG.corridorHalfWidth

  local grid = world.grid
  local ex, ey = e.x, e.y
  if grid and grid.getNeighborIndices and (grid.totalItems or 0) > 0 then
    local buf, n = grid:getNeighborIndices(probeX, probeY, M.CONFIG.probeRadius)
    for k = 1, n do
      local other = enemies[buf[k]]
      if other and other ~= e and not other.dead and (other.hp or 0) > 0 and not other.isBossSubTarget then
        if eIsBat or not FLYING_TYPES[other.baseType] then
          local toOtherX = other.x - ex
          local toOtherY = other.y - ey
          local projForward = toOtherX * forwardX + toOtherY * forwardY
          if projForward > 12 and projForward < 85 then
            local cross = forwardX * toOtherY - forwardY * toOtherX
            if abs(cross) <= corrHW then
              frontBlockedCount = frontBlockedCount + 1
            end
            if cross > 1.5 then
              rightCrowdCount = rightCrowdCount + 1
            elseif cross < -1.5 then
              leftCrowdCount = leftCrowdCount + 1
            end
          end
        end
      end
    end
  else
    for i = 1, #enemies do
      local other = enemies[i]
      if other and other ~= e and not other.dead and (other.hp or 0) > 0 and not other.isBossSubTarget then
        if eIsBat or not FLYING_TYPES[other.baseType] then
          local toOtherX = other.x - ex
          local toOtherY = other.y - ey
          local projForward = toOtherX * forwardX + toOtherY * forwardY
          if projForward > 12 and projForward < 85 then
            local cross = forwardX * toOtherY - forwardY * toOtherX
            if abs(cross) <= corrHW then
              frontBlockedCount = frontBlockedCount + 1
            end
            if cross > 1.5 then
              rightCrowdCount = rightCrowdCount + 1
            elseif cross < -1.5 then
              leftCrowdCount = leftCrowdCount + 1
            end
          end
        end
      end
    end
  end

  if frontBlockedCount >= M.CONFIG.minFrontAllies then
    local chosenDir
    if leftCrowdCount < rightCrowdCount then
      chosenDir = -1
    elseif rightCrowdCount < leftCrowdCount then
      chosenDir = 1
    else
      chosenDir = (e.flankBias and e.flankBias ~= 0) and e.flankBias or 1
    end
    e.flankDir = chosenDir
    e.flankTimer = M.CONFIG.durationFrames
  end
end

function M.applyCrowdFlanking(e, angleToPlayer, world, player, dt60)
  if not e or e.canFlank == false or not player then
    return angleToPlayer
  end
  local dt = dt60 or 1
  local dx = player.x - e.x
  local dy = player.y - e.y
  local distToPlayer = sqrt(dx * dx + dy * dy)

  M.evaluateCrowdFlanking(e, angleToPlayer, distToPlayer, (world and world.frameCount) or 0, world, false)

  if (e.flankTimer or 0) > 0 then
    e.flankTimer = max(0, e.flankTimer - dt)
  end

  local targetOffset = 0
  if (e.flankTimer or 0) > 0 and e.flankDir and e.flankDir ~= 0 then
    targetOffset = e.flankDir * M.CONFIG.deflectionAngle
  end

  local curOffset = e.flankAngleOffset or 0
  local lerpSpd = min(1, 0.22 * dt)
  local newOffset = curOffset + (targetOffset - curOffset) * lerpSpd
  if abs(newOffset) < 0.005 then newOffset = 0 end
  e.flankAngleOffset = newOffset

  local effOffset = newOffset
  if distToPlayer < M.CONFIG.meleeDisengageDist then
    local meleeW = max(0, (distToPlayer - 18) / (M.CONFIG.meleeDisengageDist - 18))
    effOffset = effOffset * meleeW
  end

  return angleToPlayer + effOffset
end

function M.applyObstacleAvoidance(e, desiredAngle, world, dt60)
  if not e or not world or e.isBoss then return desiredAngle end
  if ALL_FLYING_TYPES[e.baseType] then return desiredAngle end
  local theme = world.arenaTheme
  if not arenaObstacles.isThemeEnabled(theme) then return desiredAngle end

  local dt = dt60 or 1
  local cd = e.obsSteerCheckCd
  local blocked = e.obsSteerBlocked == true
  local target = e.obsSteerTarget or 0

  if cd == nil or cd <= 0 then
    local dirX, dirY = cos(desiredAngle), sin(desiredAngle)
    local r = e.radius or 14
    local bias = ((e.obsSteerDir or 0) ~= 0) and e.obsSteerDir or (e.flankBias or 1)
    local avoidOff, side
    avoidOff, side, blocked = arenaObstacles.getSteeringAvoidance(theme, e.x, e.y, dirX, dirY, r, 36 + r, bias)
    e.obsSteerBlocked = blocked
    target = blocked and avoidOff or 0
    e.obsSteerTarget = target
    e.obsSteerCheckCd = blocked and 2 or (4 + ((e.id or 0) % 2))
    if blocked then
      if (e.obsSteerTimer or 0) <= 0 then
        e.obsSteerDir = side
      end
      e.obsSteerTimer = 18
    elseif (e.obsSteerTimer or 0) > 0 then
      e.obsSteerTimer = max(0, e.obsSteerTimer - dt)
      if e.obsSteerTimer <= 0 then e.obsSteerDir = 0 end
    end
  else
    e.obsSteerCheckCd = cd - dt
    if not blocked and (e.obsSteerTimer or 0) > 0 then
      e.obsSteerTimer = max(0, e.obsSteerTimer - dt)
      if e.obsSteerTimer <= 0 then e.obsSteerDir = 0 end
    end
  end

  local cur = e.obsSteerOffset or 0
  local nextOff = cur + (target - cur) * min(1, 0.26 * dt)
  if abs(nextOff) < 0.005 then nextOff = 0 end
  e.obsSteerOffset = nextOff
  return desiredAngle + nextOff
end

return M
