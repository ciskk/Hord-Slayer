-- Zero-allocation math utilities + deterministic 32-bit terrainHash matching JS Math.imul.
local bit = require("bit")
local math_floor = math.floor
local math_sqrt = math.sqrt
local math_max = math.max
local math_min = math.min
local bxor = bit.bxor
local rshift = bit.rshift
local band = bit.band

local M = {}

function M.clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

function M.lerp(a, b, t)
  return a + (b - a) * t
end

function M.smoothstep(edge0, edge1, x)
  local t = M.clamp((x - edge0) / (edge1 - edge0), 0, 1)
  return t * t * (3 - 2 * t)
end

function M.distSq(x1, y1, x2, y2)
  local dx = x2 - x1
  local dy = y2 - y1
  return dx * dx + dy * dy
end

function M.dist(x1, y1, x2, y2)
  local dx = x2 - x1
  local dy = y2 - y1
  return math_sqrt(dx * dx + dy * dy)
end

function M.normalize(x, y)
  local len = math_sqrt(x * x + y * y)
  if len < 1e-8 then return 0, 0, 0 end
  return x / len, y / len, len
end

function M.dot(ax, ay, bx, by)
  return ax * bx + ay * by
end

-- Returns multiple values (dist, closestX, closestY, t) with zero heap allocation.
function M.distToSegment(px, py, x1, y1, x2, y2)
  local dx = x2 - x1
  local dy = y2 - y1
  local lenSq = dx * dx + dy * dy
  if lenSq < 1e-8 then
    local ex = px - x1
    local ey = py - y1
    return math_sqrt(ex * ex + ey * ey), x1, y1, 0
  end
  local t = ((px - x1) * dx + (py - y1) * dy) / lenSq
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  local cx = x1 + t * dx
  local cy = y1 + t * dy
  local ex = px - cx
  local ey = py - cy
  return math_sqrt(ex * ex + ey * ey), cx, cy, t
end

-- Exact 32-bit signed integer multiplication matching JS Math.imul(a, b).
local function imul32(a, b)
  a = band(a, 0xFFFFFFFF)
  b = band(b, 0xFFFFFFFF)
  local ah = rshift(a, 16)
  local al = band(a, 0xFFFF)
  local bh = rshift(b, 16)
  local bl = band(b, 0xFFFF)
  local lo = al * bl
  local mid = band(ah * bl + al * bh, 0xFFFF)
  return band(lo + bit.lshift(mid, 16), 0xFFFFFFFF)
end

M.imul32 = imul32

-- Exact match to naturalTerrain.js terrainHash(x, y, seed).
function M.terrainHash(x, y, seed)
  seed = seed or 0
  local n = bxor(imul32(x, 374761393), imul32(y, 668265263), imul32(seed, 144269))
  n = imul32(bxor(n, rshift(n, 13)), 1274126177)
  local u = bxor(n, rshift(n, 16))
  if u < 0 then u = u + 4294967296 end
  return u / 4294967296
end

function M.getRelativeAimAngle(aimAngle, facing)
  if facing < 0 then
    return math.pi - aimAngle
  end
  return aimAngle
end

function M.wrapAngle(a)
  local tau = math.pi * 2
  a = (a + math.pi) % tau
  if a < 0 then a = a + tau end
  return a - math.pi
end

return M
