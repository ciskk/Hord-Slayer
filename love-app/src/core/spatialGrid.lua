-- Spatial hash grid matching src/core/spatialGrid.js
-- Uses integer hashes with pooled tables so GC allocation stays near zero at 120-240 FPS.

local M = {}

local CELL_SIZE = 75
local GRID_OFFSET = 16384
local GRID_STRIDE = 32768

local floor = math.floor

M.CELL_SIZE = CELL_SIZE
M.GRID_OFFSET = GRID_OFFSET
M.GRID_STRIDE = GRID_STRIDE

function M.new()
  local g = {
    buckets = {},
    activeKeys = {},
    arrayPool = {},
    neighborIndicesBuffer = {},
    neighborCellsBuffer = {},
    totalItems = 0,
  }
  return setmetatable(g, { __index = M })
end

local function hashCell(cx, cy)
  return (cx + GRID_OFFSET) * GRID_STRIDE + (cy + GRID_OFFSET)
end

function M:clear()
  local buckets = self.buckets
  local activeKeys = self.activeKeys
  local pool = self.arrayPool
  local poolLen = #pool
  for i = 1, #activeKeys do
    local key = activeKeys[i]
    local list = buckets[key]
    if list then
      for j = 1, #list do
        list[j] = nil
      end
      poolLen = poolLen + 1
      pool[poolLen] = list
      buckets[key] = nil
    end
    activeKeys[i] = nil
  end
  self.totalItems = 0
end

function M:insert(x, y, idx)
  local cx = floor(x / CELL_SIZE)
  local cy = floor(y / CELL_SIZE)
  local key = hashCell(cx, cy)
  local buckets = self.buckets
  local list = buckets[key]
  if not list then
    local pool = self.arrayPool
    local poolLen = #pool
    if poolLen > 0 then
      list = pool[poolLen]
      pool[poolLen] = nil
    else
      list = {}
    end
    buckets[key] = list
    self.activeKeys[#self.activeKeys + 1] = key
  end
  list[#list + 1] = idx
end

-- Always rebuild after any enemy array mutation to prevent stale indices.
function M:rebuild(enemies)
  self:clear()
  if not enemies then return end
  local count = #enemies
  self.totalItems = count
  for i = 1, count do
    local e = enemies[i]
    if e and not e.dead and e.hp > 0 then
      self:insert(e.x, e.y, i)
    end
  end
end

function M:getNeighborIndices(x, y, radius)
  local buf = self.neighborIndicesBuffer
  local prevN = self.lastNeighborN or 0
  local n = 0
  local r = (radius and radius > 0) and radius or CELL_SIZE
  local minCx = floor((x - r) / CELL_SIZE)
  local maxCx = floor((x + r) / CELL_SIZE)
  local minCy = floor((y - r) / CELL_SIZE)
  local maxCy = floor((y + r) / CELL_SIZE)
  local buckets = self.buckets
  for cx = minCx, maxCx do
    local rowOff = (cx + GRID_OFFSET) * GRID_STRIDE
    for cy = minCy, maxCy do
      local list = buckets[rowOff + (cy + GRID_OFFSET)]
      if list then
        for i = 1, #list do
          n = n + 1
          buf[n] = list[i]
        end
      end
    end
  end
  if n < prevN then
    for i = n + 1, prevN do buf[i] = nil end
  end
  self.lastNeighborN = n
  return buf, n
end

function M:forEachNeighborIndex(x, y, radius, callback)
  local r = (radius and radius > 0) and radius or CELL_SIZE
  local minCx = floor((x - r) / CELL_SIZE)
  local maxCx = floor((x + r) / CELL_SIZE)
  local minCy = floor((y - r) / CELL_SIZE)
  local maxCy = floor((y + r) / CELL_SIZE)
  local buckets = self.buckets
  for cx = minCx, maxCx do
    for cy = minCy, maxCy do
      local list = buckets[hashCell(cx, cy)]
      if list then
        for i = 1, #list do
          if callback(list[i]) == true then
            return true
          end
        end
      end
    end
  end
  return false
end

function M:forEachNeighborCell(x, y, radius, callback)
  local r = (radius and radius > 0) and radius or CELL_SIZE
  local minCx = floor((x - r) / CELL_SIZE)
  local maxCx = floor((x + r) / CELL_SIZE)
  local minCy = floor((y - r) / CELL_SIZE)
  local maxCy = floor((y + r) / CELL_SIZE)
  local buckets = self.buckets
  for cx = minCx, maxCx do
    for cy = minCy, maxCy do
      local list = buckets[hashCell(cx, cy)]
      if list then
        if callback(list) == true then
          return true
        end
      end
    end
  end
  return false
end

return M
