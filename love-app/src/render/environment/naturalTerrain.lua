-- Procedural 7-biome natural terrain with GPU soil.glsl + vector scenery chunks (388x388 with 2px gutter).
local json = require("src.core.json")
local mathCore = require("src.core.math")
local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local arenaObstacles = require("src.world.arenaObstacles")

local math_floor = math.floor
local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2
local terrainHash = mathCore.terrainHash

local naturalTerrain = {}

local CHUNK = 384
local GUTTER = 2
local CHUNK_PX = CHUNK + GUTTER * 2 -- 388
local CACHE_LIMIT = 128

local MATERIAL_ID = {
  grass = 0,
  scree = 0,
  sand = 1,
  basalt = 2,
  paving = 3,
  ruins = 3,
  ash = 4
}

local arenasData = {}
local aliases = {}
local soilShader = nil
local whitePixel = nil
local chunkQuad = nil

-- O(1) stamp-based LRU Cache + Canvas Pool (zero string alloc, zero VRAM churn/leaks)
local cacheByTheme = {}
local cacheEntries = {}
local lruStamp = 0
local canvasPool = {}
local prefetchQueue = {}
local prefetchQueued = {}
local budgetUnlimited = false
local frameBuiltCount = 0
local activeFrameBudget = 2
local beginFrameCalled = false
local originVec = { 0, 0 }

local DESERT_DUNE_STOPS = vg.compileStops({
  { 0.0, "rgba(243,216,158,0)" },
  { 0.34, "rgba(235,198,131,0.1)" },
  { 0.39, "rgba(96,65,30,0.08)" },
  { 1.0, "rgba(117,84,39,0)" },
})
local SANDWORM_DUNE_STOPS = vg.compileStops({
  { 0.0, "rgba(232,188,118,0)" },
  { 0.34, "rgba(218,168,96,0.14)" },
  { 0.42, "rgba(74,44,18,0.13)" },
  { 1.0, "rgba(92,58,26,0)" },
})
local ASHLANDS_OUTCROP_STOPS = vg.compileStops({
  { 0.0, "rgba(136,124,118,0.16)" },
  { 1.0, "rgba(22,19,24,0.18)" },
})
local MONOLITH_OUTCROP_STOPS = vg.compileStops({
  { 0, "rgba(196,206,218,0.11)" },
  { 1, "rgba(36,44,58,0.08)" },
})
local HIGHLANDS_OUTCROP_STOPS = vg.compileStops({
  { 0, "rgba(171,180,168,0.15)" },
  { 1, "rgba(24,31,28,0.12)" },
})
local reusableGrad = {
  type = 1, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 0,
  stopCount = 0, stops = nil, colors = nil, stopsId = 0,
}

local function setReusableLinearGrad(x0, y0, x1, y1, compiled)
  reusableGrad.type = 1
  reusableGrad.x0, reusableGrad.y0 = x0, y0
  reusableGrad.x1, reusableGrad.y1 = x1, y1
  reusableGrad.stopCount = compiled.stopCount
  reusableGrad.stops = compiled.stops
  reusableGrad.colors = compiled.colors
  reusableGrad.stopsId = compiled.stopsId
  return reusableGrad
end

local function isPrefetchQueued(theme, cx, cy)
  local t = prefetchQueued[theme]
  if not t then return false end
  local col = t[cx]
  return col ~= nil and col[cy] == true
end

local function markPrefetchQueued(theme, cx, cy, val)
  if val then
    local t = prefetchQueued[theme]
    if not t then t = {}; prefetchQueued[theme] = t end
    local col = t[cx]
    if not col then col = {}; t[cx] = col end
    col[cy] = true
  else
    local t = prefetchQueued[theme]
    if t and t[cx] then t[cx][cy] = nil end
  end
end

local function getCachedEntry(theme, cx, cy)
  local t = cacheByTheme[theme]
  if not t then return nil end
  local col = t[cx]
  if not col then return nil end
  return col[cy]
end

local function enqueuePrefetch(theme, cx, cy, distSq, maxPriority)
  if getCachedEntry(theme, cx, cy) or isPrefetchQueued(theme, cx, cy) then
    return
  end
  prefetchQueue[#prefetchQueue + 1] = {
    theme = theme, cx = cx, cy = cy, distSq = maxPriority and -1 or (distSq or 0)
  }
  markPrefetchQueued(theme, cx, cy, true)
end

local function mod(n, d)
  return ((n % d) + d) % d
end

local function noise(x, y, scale, seed)
  local gx = math_floor(x / scale)
  local gy = math_floor(y / scale)
  local u = x / scale - gx
  local v = y / scale - gy
  u = u * u * (3 - 2 * u)
  v = v * v * (3 - 2 * v)
  local a = terrainHash(gx, gy, seed)
  local b = terrainHash(gx + 1, gy, seed)
  local c = terrainHash(gx, gy + 1, seed)
  local d = terrainHash(gx + 1, gy + 1, seed)
  return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
end

local function pathDistance(x, y)
  return arenaObstacles.pathDistance(x, y)
end

function naturalTerrain.init(shader, whiteImg)
  soilShader = shader
  whitePixel = whiteImg
  if not chunkQuad then
    chunkQuad = love.graphics.newQuad(GUTTER, GUTTER, CHUNK, CHUNK, CHUNK_PX, CHUNK_PX)
  end
  local raw = assert(love.filesystem.read("assets/data/arenas.json"))
  local parsed = json.decode(raw)
  aliases = parsed.aliases or {}
  arenasData = {}
  for k, a in pairs(parsed.arenas or {}) do
    arenasData[k] = {
      name = a.name,
      seed = a.seed or 11,
      material = a.material or "grass",
      materialId = MATERIAL_ID[a.material] or 0,
      low = { a.low[1] / 255, a.low[2] / 255, a.low[3] / 255 },
      high = { a.high[1] / 255, a.high[2] / 255, a.high[3] / 255 },
      soil = { a.soil[1] / 255, a.soil[2] / 255, a.soil[3] / 255 },
      stone = a.stone,
      shade = a.shade,
      light = a.light,
      vegetation = a.vegetation,
      dust = a.dust,
      mist = a.mist,
      stoneStops = vg.compileStops({
        { 0.0, a.light },
        { 0.3, a.stone },
        { 1.0, a.shade },
      })
    }
  end
end

function naturalTerrain.resolveTheme(theme)
  return aliases[theme] or theme
end

function naturalTerrain.getArenaDef(theme)
  return arenasData[naturalTerrain.resolveTheme(theme)]
end

function naturalTerrain.getAllArenas()
  return arenasData
end

-- Vector drawing helpers matching naturalTerrain.js
local function ellipse(x, y, rx, ry, color, angle)
  vg.setFillColor(color)
  vg.fillEllipse(x, y, rx, ry, angle or 0, 16)
end

local function polygon(points, color)
  vg.setFillColor(color)
  vg.fillPolygon(points)
end

local function line(points, color, width)
  vg.setStrokeColor(color)
  vg.setLineWidth(width or 1)
  vg.polyline(points)
end

local function shadow(x, y, w, h)
  vg.setFillColor(22/255, 26/255, 22/255, 0.13)
  vg.fillEllipse(x + w * 0.16, y + 5, w, h, 0, 14)
  vg.setFillColor(18/255, 23/255, 20/255, 0.16)
  vg.fillEllipse(x + 2, y + 2, w * 0.72, h * 0.66, 0, 14)
end

local function stoneGradient(x, y, size, p)
  if p.stoneStops then
    return setReusableLinearGrad(x - size, y - size, x + size, y + size * 0.4, p.stoneStops)
  end
  return vg.linearGradient(x - size, y - size, x + size, y + size * 0.4, {
    { 0.0, p.light },
    { 0.3, p.stone },
    { 1.0, p.shade }
  })
end

local function rock(x, y, size, p, seed)
  local skew = (seed - 0.5) * size * 0.3
  shadow(x, y, size * 0.9, size * 0.36)
  vg.setFillGradient(stoneGradient(x, y, size, p))
  vg.fillPolygon({
    { x - size, y - 2 }, { x - size * 0.67, y - size * 0.66 },
    { x + skew, y - size }, { x + size * 0.78, y - size * 0.63 },
    { x + size, y }, { x + size * 0.28, y + size * 0.3 }
  })
  polygon({
    { x + skew, y - size }, { x + size * 0.78, y - size * 0.63 },
    { x + size, y }, { x + size * 0.28, y + size * 0.3 }, { x + size * 0.17, y - size * 0.36 }
  }, p.shade)
  line({
    { x - size * 0.86, y - size * 0.1 }, { x - size * 0.63, y - size * 0.62 },
    { x + skew, y - size * 0.94 }, { x + size * 0.5, y - size * 0.73 }
  }, p.light, 1.2)
  line({
    { x - size * 0.22, y - size * 0.67 }, { x - size * 0.09, y - size * 0.28 },
    { x + size * 0.14, y - size * 0.15 }
  }, "rgba(30,35,30,0.2)", 1)
  for i = 0, 13 do
    local h = terrainHash(i, math_floor(seed * 997), 31)
    local h2 = terrainHash(i, 8, 51)
    ellipse(
      x + (h - 0.5) * size, y - size * (0.14 + h2 * 0.59),
      0.5 + h * 1.5, 0.4 + h2 * 0.7,
      (i % 3 ~= 0) and "rgba(219,214,180,0.12)" or "rgba(20,28,25,0.17)"
    )
  end
end

local function grass(x, y, size, color, seed)
  vg.setStrokeColor(color)
  vg.setLineWidth(0.9)
  vg.beginPath()
  for i = 0, 4 do
    local dx = (i - 2) * size * 0.18
    vg.moveTo(x + dx, y)
    vg.quadraticCurveTo(
      x + dx * 1.5, y - size * 0.55,
      x + dx * 2 + seed * 2, y - size * (0.4 + ((i + seed) % 3) * 0.2),
      5
    )
  end
  vg.stroke()
end

local function grave(x, y, p, seed)
  vg.push()
  vg.translate(x, y)
  vg.rotate((seed - 0.5) * 0.2)
  ellipse(0, 13, 16, 27, "rgba(44,40,29,0.17)")
  shadow(4, 0, 18, 7)
  vg.setFillColor(p.shade)
  vg.fillRect(-12, -21, 25, 27)
  vg.setFillGradient(stoneGradient(0, -12, 22, p))
  vg.beginPath()
  vg.arc(-2, -23, 11, math_pi, 0, false, 14)
  vg.lineTo(9, 2)
  vg.lineTo(-13, 2)
  vg.closePath()
  vg.fill()
  line({ { -11, -5 }, { -11, -23 }, { -7, -30 } }, p.light, 1.5)
  vg.setStrokeColor(30/255, 39/255, 35/255, 0.46)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(-2, -25); vg.lineTo(-2, -13)
  vg.moveTo(-6, -21); vg.lineTo(2, -21)
  vg.stroke()
  line({ { -7, -8 }, { 4, -8 } }, p.shade, 1)
  line({ { -5, -5 }, { 2, -5 } }, p.shade, 1)
  ellipse(-8, 3, 9, 2.5, p.vegetation)
  line({ { 5, -28 }, { 1, -20 }, { 4, -16 } }, "rgba(29,38,30,0.26)", 1)
  for i = 0, 5 do
    ellipse(-10 + i * 3, -2 - terrainHash(i, 8, 13) * 8, 1.6, 1, "rgba(118,130,82,0.45)")
  end
  vg.pop()
end

local function block(x, y, w, h, p)
  shadow(x + w * 0.5, y + h, w * 0.55, 6)
  vg.setFillColor(p.shade)
  vg.fillRect(x, y, w, h + 8)
  vg.setFillGradient(stoneGradient(x + w * 0.5, y, w, p))
  vg.fillRect(x, y - 3, w - 3, h)
  line({ { x + 1, y + h - 4 }, { x + 1, y - 3 }, { x + w - 4, y - 3 } }, p.light, 1.2)
  line({ { x + w * 0.55, y - 2 }, { x + w * 0.49, y + 5 }, { x + w * 0.66, y + 8 } }, p.shade, 1)
  for i = 0, 4 do
    local t = terrainHash(math_floor(x) + i, math_floor(y), 23)
    ellipse(x + 3 + t * (w - 8), y + 2 + (i % 3) * h * 0.2, 1.1, 0.65, "rgba(36,39,32,0.16)")
  end
end

local function wall(x, y, length, p, seed)
  for row = 0, 1 do
    for col = 0, length - 1 do
      if not (row == 1 and terrainHash(col, length, seed) < 0.25) then
        block(x + col * 30 + row * 9, y - row * 12, 29, 13, p)
      end
    end
  end
end

local function pineBase(x, y, size)
  shadow(x + size * 0.24, y + 4, size * 0.65, size * 0.22)
  vg.setFillColor("#5d5341")
  vg.fillRect(x - 3, y - size * 0.28, 6, size * 0.38)
end

local function pineCanopy(x, y, size, p)
  vg.setFillColor("#5d5341")
  vg.fillRect(x - 3, y - size * 0.55, 6, size * 0.30)
  for k = 0, 2 do
    local w = size * (0.58 - k * 0.12)
    local base = y - k * size * 0.23
    polygon({
      { x - w, base }, { x - w * 0.65, base - 6 },
      { x, base - size * 0.78 }, { x + w * 0.8, base - 6 }, { x + w, base + 2 }
    }, k == 1 and "#435b49" or "#3c5142")
    polygon({
      { x - w, base }, { x, base - size * 0.78 }, { x - w * 0.13, base - 3 }
    }, k == 2 and "#66775b" or "#596c52")
    line({ { x - w * 0.67, base - 8 }, { x - w * 0.2, base - size * 0.43 } }, p.vegetation, 1)
    for branch = 0, 6 do
      local by = base - branch * size * 0.075
      local bw = w * (1 - branch * 0.11)
      line({ { x - bw, by }, { x - bw * 0.25, by - 5 }, { x, by - 8 } }, "rgba(161,171,118,0.16)", 1.2)
      line({ { x + 1, by - 9 }, { x + bw * 0.86, by + 1 } }, "rgba(20,40,29,0.2)", 1.4)
    end
  end
end

local function oakBase(x, y, size)
  shadow(x + size * 0.3, y + 8, size * 0.85, size * 0.32)
  line({ { x - 6, y + 4 }, { x, y - size * 0.42 } }, "#514c37", 9)
  line({ { x + 1, y - 10 }, { x + size * 0.16, y - size * 0.36 } }, "#665b3d", 5)
end

local function oakCanopy(x, y, size)
  line({ { x, y - size * 0.40 }, { x - size * 0.2, y - size } }, "#514c37", 8)
  line({ { x + size * 0.14, y - size * 0.34 }, { x + size * 0.31, y - size * 0.71 } }, "#665b3d", 5)
  for i = 0, 22 do
    local a = i * 2.4
    local rad = size * (0.12 + terrainHash(i, 7, 62) * 0.5)
    local px = x + math_cos(a) * rad
    local py = y - size * 0.86 + math_sin(a) * rad * 0.64
    local r = size * (0.17 + terrainHash(i, 9, 62) * 0.14)
    vg.setFillGradient(vg.radialGradient(px - r * 0.3, py - r * 0.4, 1, px, py, r, {
      { 0, (i % 3 ~= 0) and "#75804b" or "#92945b" },
      { 1, "#3e5433" }
    }))
    vg.fillEllipse(px, py, r, r * 0.77, 0, 14)
    for j = 0, 5 do
      ellipse(
        px + math_cos(j * 2.4) * r * 0.62,
        py + math_sin(j * 2.4) * r * 0.4,
        2.4, 1.2, "rgba(177,178,112,0.22)", j
      )
    end
  end
end

local function shrub(x, y, size, p)
  shadow(x, y, size, size * 0.4)
  for i = 0, 6 do
    local angle = i * 2.4
    local r = size * (0.3 + (i % 3) * 0.14)
    local sx = x + math_cos(angle) * r
    local sy = y - 6 + math_sin(angle) * r * 0.55
    vg.setFillGradient(vg.radialGradient(sx - 3, sy - 4, 1, sx, sy, size * 0.6, {
      { 0, p.vegetation },
      { 1, "#3d5035" }
    }))
    vg.fillEllipse(sx, sy, size * 0.55, size * 0.4, 0, 14)
    ellipse(sx - 2, sy - 3, size * 0.3, size * 0.15, "rgba(186,193,121,0.13)")
  end
end

local function archBase(x, y, p, broken)
  shadow(x, y, 63, 17)
  for i = 0, 3 do
    block(x - 55, y - i * 18, 24, 17, p)
    if not broken or i < 2 then
      block(x + 31, y - i * 18, 24, 17, p)
    end
  end
  if broken then
    rock(x + 52, y + 25, 16, p, 0.3)
    block(x + 67, y + 10, 25, 15, p)
  end
end

local function archLintel(x, y, p, broken)
  local count = broken and 4 or 9
  for i = 0, count - 1 do
    local angle = math_pi + i * math_pi / 9
    local nxt = angle + math_pi / 9 - 0.025
    polygon({
      { x + math_cos(angle) * 55, y - 53 + math_sin(angle) * 52 },
      { x + math_cos(nxt) * 55, y - 53 + math_sin(nxt) * 52 },
      { x + math_cos(nxt) * 31, y - 53 + math_sin(nxt) * 31 },
      { x + math_cos(angle) * 31, y - 53 + math_sin(angle) * 31 }
    }, (i % 2 ~= 0) and p.stone or p.light)
  end
end

local function mausoleumRoof(x, y, p)
  polygon({ { x - 39, y }, { x, y - 37 }, { x + 40, y } }, p.shade)
  polygon({ { x - 39, y }, { x, y - 37 }, { x, y } }, p.stone)
  line({ { x - 2, y - 24 }, { x - 2, y - 6 } }, p.light, 2)
  line({ { x - 7, y - 18 }, { x + 3, y - 18 } }, p.light, 2)
end

local function ironFence(x, y, length)
  line({ { x, y - 10 }, { x + length, y - 10 } }, "#343d35", 2)
  line({ { x, y - 24 }, { x + length, y - 24 } }, "#484f40", 2)
  for i = 0, length, 13 do
    line({ { x + i, y }, { x + i, y - 34 } }, "#303a32", 2)
    polygon({ { x + i - 3, y - 31 }, { x + i, y - 39 }, { x + i + 3, y - 31 } }, "#696f55")
  end
end

local function tomb(x, y, p)
  block(x - 23, y - 10, 48, 51, p)
  block(x - 26, y - 17, 50, 43, p)
  line({ { x - 3, y - 11 }, { x - 3, y + 17 } }, p.light, 2)
  line({ { x - 12, y - 3 }, { x + 6, y - 3 } }, p.light, 2)
  line({ { x + 12, y - 16 }, { x + 5, y }, { x + 14, y + 12 } }, p.shade, 1.5)
end

local function landmark(x, y, theme, p, variant)
  -- ONLY flat ground decorations remain on chunks; all solid 3D structures render via structureRenderer (HiDPI 2x + Y-sort)
  vg.push()
  vg.translate(x, y)
  for i = 0, 31 do
    local h = terrainHash(i, p.seed, 92)
    local h2 = terrainHash(i, p.seed, 93)
    ellipse(
      (h - 0.5) * 320, (h2 - 0.5) * 170, 12 + h2 * 19, 5 + h * 7,
      theme == "DESERT" and "rgba(123,88,44,0.045)" or "rgba(28,39,29,0.055)",
      h * 3
    )
  end

  if theme == "CEMETERY" then
    shrub(139, 15, 21, p)
  elseif theme == "DESERT" then
    ellipse(16, 15, 137, 39, "rgba(224,187,124,0.25)", -0.12)
    for i = 0, 5 do
      rock(-97 + i * 39, 23 + math_sin(i * 2) * 19, 9 + (i % 3) * 3, p, variant)
    end
    ellipse(27, 43, 127, 13, "rgba(201,162,103,0.7)", -0.1)
    grass(122, 29, 20, p.vegetation, variant)
  elseif theme == "HIGHLANDS" then
    rock(35, 4, 13, p, variant)
    rock(34, -8, 8, p, variant)
    grass(-55, 57, 18, p.vegetation, variant)
  elseif theme == "ASHLANDS" then
    ellipse(0, 6, 138, 62, "rgba(20,16,18,0.22)", -0.06)
    ellipse(2, 8, 88, 38, "rgba(148,136,128,0.09)", 0.04)
    for i = 0, 4 do
      local ang = i * 1.28 + variant * 1.4
      local rr = 58 + (i % 3) * 26
      rock(math_cos(ang) * rr, math_sin(ang) * rr * 0.58 + 10, 6 + (i % 3) * 2.2, p, variant)
    end
  else
    -- Walkable flat stone sanctuary dais steps & floor crack
    for i = 0, 3 do
      block(-91 + i * 6, 56 - i * 13, 182 - i * 12, 18, p)
    end
    line({ { -27, 30 }, { -12, 22 }, { -5, 9 }, { 12, 2 } }, "#646073", 2)
    grass(-111, 71, 13, p.vegetation, variant)
  end
  vg.pop()
end

local function drawPaving(ox, oy, p)
  local ruins = p.material == "ruins"
  local stepX = ruins and 114 or (p.seed == 71 and 67 or 89)
  local stepY = ruins and 76 or (p.seed == 71 and 65 or 49)
  local minRow = math_floor(oy / stepY) - 1
  local maxRow = math_floor((oy + CHUNK) / stepY) + 1
  local minCol = math_floor(ox / stepX) - 1
  local maxCol = math_floor((ox + CHUNK) / stepX) + 1

  for row = minRow, maxRow do
    for col = minCol, maxCol do
      local h = terrainHash(col, row, p.seed)
      local x = col * stepX + mod(row, 2) * stepX * 0.5
      local y = row * stepY
      if h >= (ruins and 0.22 or 0.06) and noise(x, y, 200, p.seed + 1) <= 0.68 then
        local w = stepX - 8 + h * 4
        local ht = stepY - 8 + h * 3
        polygon({
          { x + 3, y }, { x + w, y + 2 }, { x + w - 1, y + ht - 3 },
          { x + w - 6, y + ht }, { x, y + ht - 2 }, { x + 1, y + 5 }
        }, h > 0.55 and "rgba(205,206,186,0.09)" or "rgba(29,40,36,0.075)")
        line({ { x + 2, y + ht - 3 }, { x, y + 4 }, { x + 4, y }, { x + w, y + 1 } }, "rgba(203,207,186,0.13)", 1)
        line({ { x + w, y + 3 }, { x + w - 1, y + ht - 2 }, { x + 2, y + ht } }, "rgba(25,34,31,0.24)", 1)
        if h > 0.8 then
          line({ { x + 29, y }, { x + 38, y + 15 }, { x + 34, y + 26 }, { x + 51, y + ht } }, "rgba(31,38,34,0.25)", 1)
        end
        if h < 0.22 then
          grass(x + w, y + ht, 6, p.vegetation, h)
        end
      end
    end
  end
end

local function drawBasaltHexFloor(ox, oy, p)
  local R = 54
  local RY = 46
  local stepX = R * 1.7320508
  local stepY = RY * 1.5
  local rx = R - 2.6
  local ry = RY - 2.2
  local hx = rx * 0.8660254
  local hy = ry * 0.5
  local minRow = math_floor((oy - RY) / stepY) - 1
  local maxRow = math_floor((oy + CHUNK + RY) / stepY) + 1
  local minCol = math_floor((ox - R) / stepX) - 1
  local maxCol = math_floor((ox + CHUNK + R) / stepX) + 1

  for row = minRow, maxRow do
    local xShift = mod(row, 2) * (stepX * 0.5)
    local cy = row * stepY
    for col = minCol, maxCol do
      local cx = col * stepX + xShift
      local h = terrainHash(col, row, p.seed)
      if h >= 0.14 and noise(cx, cy, 240, p.seed + 1) <= 0.66 then
        local v1x, v1y = cx, cy - ry
        local v2x, v2y = cx + hx, cy - hy
        local v3x, v3y = cx + hx, cy + hy
        local v4x, v4y = cx, cy + ry
        local v5x, v5y = cx - hx, cy + hy
        local v6x, v6y = cx - hx, cy - hy

        if h > 0.62 then
          vg.setFillColor(214 / 255, 222 / 255, 232 / 255, 0.09)
        elseif h > 0.32 then
          vg.setFillColor(170 / 255, 180 / 255, 194 / 255, 0.04)
        else
          vg.setFillColor(34 / 255, 40 / 255, 52 / 255, 0.095)
        end
        vg.beginPath()
        vg.moveTo(v1x, v1y)
        vg.lineTo(v2x, v2y)
        vg.lineTo(v3x, v3y)
        vg.lineTo(v4x, v4y)
        vg.lineTo(v5x, v5y)
        vg.lineTo(v6x, v6y)
        vg.closePath()
        vg.fill()

        -- Top-left key-light bevel
        vg.setStrokeColor(220 / 255, 228 / 255, 238 / 255, 0.17)
        vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(v5x, v5y)
        vg.lineTo(v6x, v6y)
        vg.lineTo(v1x, v1y)
        vg.lineTo(v2x, v2y)
        vg.stroke()

        -- Bottom-right joint shadow bevel
        vg.setStrokeColor(26 / 255, 32 / 255, 42 / 255, 0.28)
        vg.setLineWidth(1.35)
        vg.beginPath()
        vg.moveTo(v2x, v2y)
        vg.lineTo(v3x, v3y)
        vg.lineTo(v4x, v4y)
        vg.lineTo(v5x, v5y)
        vg.stroke()

        -- Occasional clean mineral fracture (~15% of tiles)
        if h > 0.85 then
          local h2 = terrainHash(col, row, p.seed + 7)
          local fx = cx + (h2 - 0.5) * hx * 0.65
          local fy = cy + (h - 0.92) * ry * 2.0
          vg.setStrokeColor(28 / 255, 34 / 255, 46 / 255, 0.24)
          vg.setLineWidth(1.0)
          vg.beginPath()
          vg.moveTo(cx + (h2 > 0.5 and -hx * 0.45 or hx * 0.45), cy - hy * 0.72)
          vg.lineTo(fx, fy)
          vg.lineTo(cx + (h2 > 0.5 and hx * 0.28 or -hx * 0.28), cy + hy * 0.78)
          vg.stroke()
        end
      end
    end
  end
end

local function drawGroundFeatures(ox, oy, theme, p)
  local minGy = math_floor((oy - 210) / 350)
  local maxGy = math_floor((oy + CHUNK + 210) / 350)
  local minGx = math_floor((ox - 210) / 350)
  local maxGx = math_floor((ox + CHUNK + 210) / 350)

  for gy = minGy, maxGy do
    for gx = minGx, maxGx do
      local h = terrainHash(gx, gy, p.seed + 32)
      local h2 = terrainHash(gx, gy, p.seed + 33)
      local x = gx * 350 + 80 + h * 180
      local y = gy * 350 + 80 + h2 * 180
      if theme == "DESERT" then
        local spread = 85 + h * 100
        vg.push()
        vg.translate(x, y)
        vg.rotate(-0.18)
        vg.setFillGradient(setReusableLinearGrad(0, -18, 0, 38, DESERT_DUNE_STOPS))
        vg.beginPath()
        vg.moveTo(-spread, 12)
        vg.bezierCurveTo(-spread * 0.5, -17, spread * 0.22, -26, spread, 5, 14)
        vg.bezierCurveTo(spread * 0.35, 35, -spread * 0.5, 46, -spread, 12, 14)
        vg.closePath()
        vg.fill()
        vg.setFillGradient(nil)
        vg.pop()
      elseif theme == "SANDWORM" then
        local spread = 104 + h * 116
        vg.push()
        vg.translate(x, y)
        vg.rotate(-0.22)
        vg.setFillGradient(setReusableLinearGrad(0, -24, 0, 46, SANDWORM_DUNE_STOPS))
        vg.beginPath()
        vg.moveTo(-spread, 14)
        vg.bezierCurveTo(-spread * 0.5, -22, spread * 0.20, -32, spread, 6, 14)
        vg.bezierCurveTo(spread * 0.38, 42, -spread * 0.52, 54, -spread, 14, 14)
        vg.closePath()
        vg.fill()
        vg.setFillGradient(nil)
        vg.pop()
        if h > 0.62 then
          -- Flat half-buried colossal leviathan ribcage (zero collision, boss arena stays fully open)
          local ribCount = (h > 0.80) and 5 or 4
          local halfSpan = (ribCount - 1) * 14
          local flip = (h2 >= 0.5) and 1 or -1
          vg.push()
          vg.translate(x, y)
          vg.rotate((h2 - 0.5) * 0.65)
          -- Shallow dark sand hollow cradling the buried spine
          ellipse(0, 6, halfSpan + 34, 22, "rgba(74,44,18,0.20)")
          -- Subtle broken fossil spine vertebrae peeking along the axis
          for v = 0, ribCount - 2 do
            local vx = -halfSpan + v * 28 + 14
            ellipse(vx, 8 + math_sin(v * 0.9) * 1.5, 9.5, 5.2, "rgba(82,59,35,0.72)")
            ellipse(vx - 0.5, 7 + math_sin(v * 0.9) * 1.5, 7.2, 3.6, "#b49f7b")
          end
          -- Helper to draw a single tapered curved bone rib polygon
          local function drawBoneRib(bx, by, len, bendX, baseW, archDir)
            local mx = bx + bendX * 0.55
            local my = by - len * 0.58 * archDir
            local tx = bx + bendX
            local ty = by - len * archDir
            local nx = 0.92
            local ny = 0.25 * archDir
            -- Sand shadow underneath rib
            polygon({
              { bx - baseW * 0.9 + 3, by + 3 },
              { mx - baseW * 0.55 + 4, my + 4 },
              { tx + 4, ty + 4 },
              { mx + baseW * 0.55 + 4, my + 4 },
              { bx + baseW * 0.9 + 3, by + 3 },
            }, "rgba(68,38,14,0.24)")
            -- Dark ink outer bone silhouette (thick base tapering cleanly to bone tip)
            local pPts = {
              { bx - baseW * nx, by - baseW * ny * 0.2 },
              { mx - baseW * 0.58, my - 1.5 * archDir },
              { tx, ty },
              { mx + baseW * 0.52, my + 1.5 * archDir },
              { bx + baseW * nx, by + baseW * ny * 0.2 },
            }
            vg.setFillColor("#c9b897")
            vg.fillPolygon(pPts)
            -- Shaded underside/right plane of rib
            polygon({
              { bx + 0.5, by + baseW * ny * 0.1 },
              { mx + 0.6, my + 0.6 * archDir },
              { tx, ty },
              { mx + baseW * 0.52, my + 1.5 * archDir },
              { bx + baseW * nx, by + baseW * ny * 0.2 },
            }, "#9b835c")
            -- Crisp dark brown outline
            vg.setStrokeColor("#4c341d")
            vg.setLineWidth(1.35)
            vg.beginPath()
            for pi = 1, #pPts do
              if pi == 1 then vg.moveTo(pPts[pi][1], pPts[pi][2]) else vg.lineTo(pPts[pi][1], pPts[pi][2]) end
            end
            vg.closePath()
            vg.stroke()
            -- Sun-bleached upper bone highlight ridge
            line({
              { bx - baseW * 0.42, by - 1.0 * archDir },
              { mx - baseW * 0.22, my - 0.5 * archDir },
              { tx * 0.72 + bx * 0.28, ty * 0.72 + by * 0.28 },
            }, "rgba(246,236,210,0.62)", 1.2)
          end
          -- Draw parallel sweeping back-ribs (all curving uniformly, zero crossing!)
          for r = 0, ribCount - 1 do
            local rx = -halfSpan + r * 28
            local belly = 1.0 - math_abs((r - (ribCount - 1) * 0.5) / math_max(1, (ribCount - 1) * 0.5))
            local ribLen = 28 + belly * 24
            local bend = flip * (10 + belly * 8)
            drawBoneRib(rx, 6, ribLen, bend, 4.6 + belly * 1.4, 1)
          end
          -- Shorter stub ribs peeking from opposite side of the buried sand ridge
          for r = 0, ribCount - 1 do
            if (r + math_floor(h * 10)) % 2 == 0 then
              local rx = -halfSpan + r * 28 + 3
              local belly = 1.0 - math_abs((r - (ribCount - 1) * 0.5) / math_max(1, (ribCount - 1) * 0.5))
              local stubLen = 10 + belly * 11
              drawBoneRib(rx, 11, stubLen, flip * (5 + belly * 4), 4.2 + belly * 1.0, -1)
            end
          end
          -- Half-buried ochre sand drift smoothly overlapping the spine root
          ellipse(0, 10, halfSpan + 24, 9.0, "rgba(154,108,58,0.52)")
          vg.pop()
        elseif h < 0.16 then
          -- Eroded collapsed burrow ring
          vg.push()
          vg.translate(x, y)
          vg.rotate((h2 - 0.5) * 0.4)
          ellipse(0, 2, 42 + h2 * 18, 20 + h2 * 8, "rgba(92,58,26,0.24)")
          ellipse(0, 1, 24 + h2 * 10, 11 + h2 * 5, "rgba(62,38,18,0.26)")
          vg.setStrokeColor("rgba(207,168,114,0.28)")
          vg.setLineWidth(1.4)
          vg.strokeEllipse(0, 0, 39 + h2 * 16, 18 + h2 * 7, 0, 18)
          vg.pop()
        end
      elseif theme == "ASHLANDS" and h > 0.40 and pathDistance(x, y) > 115 then
        local pts = {}
        for i = 0, 7 do
          local a = i / 8 * TAU
          local rad = 56 + terrainHash(gx + i, gy, 79) * 44
          pts[i + 1] = { x + math_cos(a) * rad, y + math_sin(a) * rad * 0.56 }
        end
        vg.setFillGradient(setReusableLinearGrad(x - 68, y - 48, x + 68, y + 48, ASHLANDS_OUTCROP_STOPS))
        vg.fillPolygon(pts)
        vg.setFillGradient(nil)
        line({ pts[1], pts[2], pts[3], pts[4], pts[5] }, "rgba(18,15,19,0.28)", 1.5)
        local cMidX, cMidY = x + (h2 - 0.5) * 28, y + (h - 0.65) * 18
        local crPts = {
          pts[2],
          { cMidX, cMidY },
          { x + (h2 > 0.5 and 18 or -16), y + 10 },
          pts[6],
        }
        line(crPts, "rgba(16,13,17,0.52)", 2.2)
        if h > 0.78 then
          -- Very restrained deep ember filament tucked inside dark volcanic crack (zero neon halo)
          line({ crPts[2], crPts[3] }, "rgba(198,88,30,0.34)", 1.2)
        end
        line({ { cMidX, cMidY }, pts[4] }, "rgba(18,15,19,0.38)", 1.2)
      elseif theme == "MONOLITH" then
        if h > 0.42 then
          vg.push()
          vg.translate(x, y)
          vg.rotate((h2 - 0.5) * 0.5)
          vg.setFillGradient(setReusableLinearGrad(-90, -45, 90, 45, MONOLITH_OUTCROP_STOPS))
          vg.fillEllipse(0, 0, 88 + h * 58, 42 + h2 * 26, 0, 20)
          vg.setFillGradient(nil)
          vg.pop()
        end
      elseif theme == "HIGHLANDS" and h > 0.45 and pathDistance(x, y) > 130 then
        local pts = {}
        for i = 0, 8 do
          local a = i / 9 * TAU
          local rad = 66 + terrainHash(gx + i, gy, 78) * 52
          pts[i + 1] = { x + math_cos(a) * rad, y + math_sin(a) * rad * 0.55 }
        end
        vg.setFillGradient(setReusableLinearGrad(x - 80, y - 60, x + 60, y + 60, HIGHLANDS_OUTCROP_STOPS))
        vg.fillPolygon(pts)
        vg.setFillGradient(nil)
        line({ pts[1], pts[2], pts[3], pts[4], pts[5] }, "rgba(25,29,27,0.2)", 1.5)
        for i = 0, 2 do
          local st = pts[((i * 3) % #pts) + 1]
          line({ st, { x + (i - 1) * 21, y + 3 + i * 7 }, { x + 10, y - 18 } }, "rgba(22,28,25,0.26)", 1.1)
        end
      elseif theme == "SANCTUARY" and h > 0.52 then
        vg.push()
        vg.translate(x, y)
        vg.scale(1, 0.7)
        polygon({ { 0, -71 }, { 95, 0 }, { 0, 71 }, { -95, 0 } }, "rgba(173,170,148,0.08)")
        line({ { -89, 0 }, { 0, -66 }, { 89, 0 }, { 0, 66 }, { -89, 0 } }, "rgba(186,180,155,0.19)", 3)
        line({ { -65, 0 }, { 0, -47 }, { 65, 0 }, { 0, 47 }, { -65, 0 } }, "rgba(27,34,34,0.23)", 2)
        line({ { -19, -40 }, { 4, -12 }, { -8, 4 }, { 30, 35 } }, "rgba(29,33,33,0.44)", 2)
        vg.pop()
      end
    end
  end
end

local function drawSurfaceDetails(ox, oy, p)
  local minGy = math_floor(oy / 24) - 1
  local maxGy = math_floor((oy + CHUNK) / 24) + 1
  local minGx = math_floor(ox / 24) - 1
  local maxGx = math_floor((ox + CHUNK) / 24) + 1

  if p.material == "sand" then
    local lg = love.graphics
    local dxOff = GUTTER - ox
    local dyOff = GUTTER - oy
    lg.setShader()
    lg.setLineWidth(1)
    for gy = minGy, maxGy do
      for gx = minGx, maxGx do
        local h = terrainHash(gx, gy, p.seed + 5)
        local h2 = terrainHash(gx, gy, p.seed + 6)
        local x = gx * 24 + h * 22
        local y = gy * 24 + h2 * 22
        if h > 0.34 and noise(x, y, 130, p.seed) > 0.37 then
          local lx = x + dxOff
          local ly = y + dyOff
          local x0, y0 = lx - 10, ly
          local x1, y1 = lx, ly - 4
          local x2, y2 = lx + 15 + h * 17, ly - 2
          -- 4-segment direct quadratic Bezier sample (zero vg/shader overhead)
          local px1 = 0.5625 * x0 + 0.375 * x1 + 0.0625 * x2
          local py1 = 0.5625 * y0 + 0.375 * y1 + 0.0625 * y2
          local px2 = 0.25 * x0 + 0.5 * x1 + 0.25 * x2
          local py2 = 0.25 * y0 + 0.5 * y1 + 0.25 * y2
          local px3 = 0.0625 * x0 + 0.375 * x1 + 0.5625 * x2
          local py3 = 0.0625 * y0 + 0.375 * y1 + 0.5625 * y2
          lg.setColor(229/255, 196/255, 138/255, 0.18)
          lg.line(x0, y0, px1, py1, px2, py2, px3, py3, x2, y2)
        end
        if h < 0.08 then
          lg.setColor(88/255, 67/255, 45/255, 0.3)
          lg.ellipse("fill", x + dxOff, y + dyOff, 1 + h2 * 2, 0.8, 8)
        end
      end
    end
    lg.setColor(1, 1, 1, 1)
    return
  end

  for gy = minGy, maxGy do
    for gx = minGx, maxGx do
      local h = terrainHash(gx, gy, p.seed + 5)
      local h2 = terrainHash(gx, gy, p.seed + 6)
      local x = gx * 24 + h * 22
      local y = gy * 24 + h2 * 22
      local dist = pathDistance(x, y)
      if p.material == "grass" and dist > 60 then
        if h >= 0.2 + noise(x, y, 140, p.seed) * 0.28 then
          grass(x, y, 3 + h * 5, h2 > 0.45 and "rgba(161,170,102,0.28)" or "rgba(31,52,28,0.29)", h)
          if h > 0.96 then
            ellipse(x, y - 4, 1.1, 0.8, "#b4b294")
          end
        end
      else
        if p.material == "basalt" then
          if h < 0.32 then
            ellipse(x + 1, y + 1, 1 + h * 4, 1 + h2, "rgba(24,30,40,0.20)")
            ellipse(x, y, 1 + h * 4, 0.8, "rgba(202,210,222,0.20)")
          end
        elseif p.material == "ash" then
          if h < 0.38 then
            ellipse(x + 1, y + 1, 1.2 + h * 3.8, 0.9 + h2 * 1.1, "rgba(18,16,20,0.26)")
            ellipse(x, y, 1.1 + h * 3.2, 0.7 + h2 * 0.8, "rgba(148,138,132,0.20)")
          end
          if h > 0.76 and dist > 70 then
            grass(x, y, 4 + h2 * 4, "rgba(116,96,80,0.42)", h)
          end
        elseif h < 0.45 then
          ellipse(x + 1, y + 1, 1 + h * 4, 1 + h2, "rgba(23,33,29,0.2)")
          ellipse(x, y, 1 + h * 4, 0.8, "rgba(191,185,158,0.22)")
        end
        if p.material == "scree" and h > 0.64 and dist > 68 then
          grass(x, y, 5 + h2 * 5, p.vegetation, h)
        end
        if (p.material == "paving" or p.material == "ruins") and h > 0.87 then
          ellipse(x, y, 2.5, 1, "rgba(146,118,71,0.48)", h * TAU)
        end
      end
    end
  end
end

local function drawScenery(ox, oy, theme, p)
  -- Boss arenas (VAMPIRE, MONOLITH, REAPER) have ZERO scenery structures or landmarks (clean & open!)
  if not arenaObstacles.isThemeEnabled(theme) then
    return
  end

  local margin = 230
  local minGy = math_floor((oy - margin) / 133)
  local maxGy = math_floor((oy + CHUNK + margin) / 133)
  local minGx = math_floor((ox - margin) / 133)
  local maxGx = math_floor((ox + CHUNK + margin) / 133)

  for gy = minGy, maxGy do
    for gx = minGx, maxGx do
      local h = terrainHash(gx, gy, p.seed + 8)
      local h2 = terrainHash(gx, gy, p.seed + 9)
      local x = gx * 133 + h * 105
      local y = gy * 133 + h2 * 105
      if pathDistance(x, y) >= 85 and h <= 0.48
        and not arenaObstacles.isInsideSpawnClearing(x, y, false)
        and not arenaObstacles.isInsideLandmarkExclusion(theme, x, y) then
        if theme == "CEMETERY" then
          if h < 0.14 then shrub(x, y, 13 + h2 * 13, p)
          elseif h >= 0.32 then rock(x, y, 6 + h2 * 7, p, h2)
          end
        elseif theme == "DESERT" then
          if h < 0.19 then
            local sz = 14 + h2 * 23
            if sz < 16 then rock(x, y, sz, p, h2) end
          elseif h >= 0.40 then
            grass(x, y, 11 + h2 * 13, p.vegetation, h2)
          end
        elseif theme == "HIGHLANDS" then
          if h >= 0.14 then
            local sz = 12 + h2 * 29
            if sz < 16 then rock(x, y, sz, p, h2) end
          end
        elseif theme == "ASHLANDS" then
          if h >= 0.30 and h < 0.42 then
            local sz = 14 + h2 * 20
            if sz < 16 then rock(x, y, sz, p, h2) end
          elseif h >= 0.42 then
            grass(x, y, 8 + h2 * 10, p.vegetation, h2)
          end
        else
          if h < 0.1 then shrub(x, y, 13 + h2 * 8, p)
          elseif h >= 0.26 and h < 0.36 then
            local sz = 7 + h2 * 10
            if sz < 14 then rock(x, y, sz, p, h2) end
          end
        end
      end
    end
  end

  local lMinGy = math_floor((oy - 340) / 800)
  local lMaxGy = math_floor((oy + CHUNK + 340) / 800)
  local lMinGx = math_floor((ox - 340) / 960)
  local lMaxGx = math_floor((ox + CHUNK + 340) / 960)
  for gy = lMinGy, lMaxGy do
    for gx = lMinGx, lMaxGx do
      local h = terrainHash(gx, gy, p.seed + 10)
      local x = gx * 960 + 350 + h * 130
      local y = gy * 800 + 170 + terrainHash(gx, gy, p.seed + 11) * 100
      if not arenaObstacles.isInsideSpawnClearing(x, y, true) then
        landmark(x, y, theme, p, h)
      end
    end
  end
end

local function acquireChunkCanvas()
  local c = table.remove(canvasPool)
  if not c then
    c = love.graphics.newCanvas(CHUNK_PX, CHUNK_PX, { msaa = 0, dpiscale = graphicsQuality.getChunkDpi() })
    c:setFilter("linear", "linear")
  end
  return c
end

local function releaseChunkCanvas(c)
  local limit = graphicsQuality.config().cacheLimit or CACHE_LIMIT
  if #canvasPool < limit + 16 then
    canvasPool[#canvasPool + 1] = c
  else
    c:release()
  end
end

local function buildChunk(theme, cx, cy)
  local p = arenasData[theme] or arenasData.CEMETERY
  local canvas = acquireChunkCanvas()
  local ox, oy = cx * CHUNK, cy * CHUNK

  -- Save current LÖVE graphics state (camera transform, active canvas, shader)
  local prevCanvas = love.graphics.getCanvas()
  local prevShader = love.graphics.getShader()
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 1)
  love.graphics.setBlendMode("alpha", "alphamultiply")

  -- 1. Soil pass via GPU shader
  originVec[1], originVec[2] = ox - GUTTER, oy - GUTTER
  soilShader:send("u_worldOrigin", originVec)
  soilShader:send("u_chunkSize", CHUNK_PX)
  soilShader:send("u_low", p.low)
  soilShader:send("u_high", p.high)
  soilShader:send("u_soil", p.soil)
  soilShader:send("u_seed", p.seed)
  soilShader:send("u_material", p.materialId)
  love.graphics.setShader(soilShader)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(whitePixel, 0, 0, 0, CHUNK_PX, CHUNK_PX)
  love.graphics.setShader()

  -- 2. Vector layers in world coordinates offset into chunk canvas
  vg.reset()
  vg.push()
  vg.translate(GUTTER - ox, GUTTER - oy)
  if p.material == "paving" or p.material == "ruins" then
    drawPaving(ox, oy, p)
  elseif p.material == "basalt" then
    drawBasaltHexFloor(ox, oy, p)
  end
  drawGroundFeatures(ox, oy, theme, p)
  if graphicsQuality.isSurfaceDetailsEnabled() then
    drawSurfaceDetails(ox, oy, p)
  end
  drawScenery(ox, oy, theme, p)
  vg.pop()
  vg.reset()

  love.graphics.setCanvas(prevCanvas)
  love.graphics.pop()
  love.graphics.setShader(prevShader)
  return canvas
end

local function storeChunk(theme, cx, cy, canvas, limit)
  lruStamp = lruStamp + 1
  local t = cacheByTheme[theme]
  if not t then t = {}; cacheByTheme[theme] = t end
  local col = t[cx]
  if not col then col = {}; t[cx] = col end
  local existing = col[cy]
  if existing then
    if existing.canvas and existing.canvas ~= canvas then
      releaseChunkCanvas(existing.canvas)
    end
    existing.canvas = canvas
    existing.lastUsed = lruStamp
    return existing
  end

  if #cacheEntries >= limit then
    local evictIdx = 1
    local oldest = cacheEntries[1].lastUsed
    for i = 2, #cacheEntries do
      local lu = cacheEntries[i].lastUsed
      if lu < oldest then
        oldest = lu
        evictIdx = i
      end
    end
    local old = cacheEntries[evictIdx]
    local ot = cacheByTheme[old.theme]
    if ot and ot[old.cx] then ot[old.cx][old.cy] = nil end
    if old.canvas then releaseChunkCanvas(old.canvas) end
    local entry = { theme = theme, cx = cx, cy = cy, canvas = canvas, lastUsed = lruStamp }
    cacheEntries[evictIdx] = entry
    col[cy] = entry
    return entry
  end

  local entry = { theme = theme, cx = cx, cy = cy, canvas = canvas, lastUsed = lruStamp }
  cacheEntries[#cacheEntries + 1] = entry
  col[cy] = entry
  return entry
end

local function getChunk(theme, cx, cy, limit)
  lruStamp = lruStamp + 1
  local entry = getCachedEntry(theme, cx, cy)
  if entry then
    entry.lastUsed = lruStamp
    return entry.canvas
  end
  local canvas = buildChunk(theme, cx, cy)
  storeChunk(theme, cx, cy, canvas, limit)
  return canvas
end

function naturalTerrain.setBudgetUnlimited(flag)
  budgetUnlimited = not not flag
end

function naturalTerrain.clearCache(preserveTheme, releasePool)
  if preserveTheme then
    local keepEntries = {}
    local keptByTheme = {}
    for i = 1, #cacheEntries do
      local e = cacheEntries[i]
      if e.theme == preserveTheme then
        keepEntries[#keepEntries + 1] = e
        local kt = keptByTheme[e.theme]
        if not kt then kt = {}; keptByTheme[e.theme] = kt end
        local kc = kt[e.cx]
        if not kc then kc = {}; kt[e.cx] = kc end
        kc[e.cy] = e
      else
        if e.canvas then
          if releasePool then e.canvas:release() else releaseChunkCanvas(e.canvas) end
        end
      end
    end
    cacheEntries = keepEntries
    cacheByTheme = keptByTheme
  else
    for i = 1, #cacheEntries do
      local c = cacheEntries[i].canvas
      if c then
        if releasePool then c:release() else releaseChunkCanvas(c) end
      end
    end
    cacheEntries = {}
    cacheByTheme = {}
    if releasePool then
      for i = 1, #canvasPool do
        canvasPool[i]:release()
      end
      canvasPool = {}
    end
  end
  lruStamp = 0
  prefetchQueue = {}
  prefetchQueued = {}
end

function naturalTerrain.warmup(targetTheme, cam)
  local theme = naturalTerrain.resolveTheme(targetTheme or "CEMETERY")
  if not arenasData[theme] then theme = "CEMETERY" end
  local zoom = (cam and cam.baseZoom) or 1.25
  local w = ((cam and cam.viewW) or 1280) / zoom
  local h = ((cam and cam.viewH) or 720) / zoom
  local halfW, halfH = w * 0.5, h * 0.5
  local left = math_floor(-halfW / CHUNK) - 1
  local top = math_floor(-halfH / CHUNK) - 1
  local right = math_floor(halfW / CHUNK) + 1
  local bottom = math_floor(halfH / CHUNK) + 1
  local baseLimit = graphicsQuality.config().cacheLimit or CACHE_LIMIT
  local limit = math_max(baseLimit, (right - left + 1) * (bottom - top + 1) * 2 + 16)

  for y = -1, 0 do
    for x = -1, 0 do
      if not getCachedEntry(theme, x, y) then
        storeChunk(theme, x, y, buildChunk(theme, x, y), limit)
      end
    end
  end

  for y = top, bottom do
    for x = left, right do
      enqueuePrefetch(theme, x, y, x * x + y * y, false)
    end
  end
end

function naturalTerrain.prefetchTheme(theme, camX, camY, width, height)
  local resolved = naturalTerrain.resolveTheme(theme)
  if not arenasData[resolved] then return end
  local left = math_floor(camX / CHUNK)
  local top = math_floor(camY / CHUNK)
  local right = math_floor((camX + width) / CHUNK)
  local bottom = math_floor((camY + height) / CHUNK)
  local ccx = (left + right) * 0.5
  local ccy = (top + bottom) * 0.5
  for y = top, bottom do
    for x = left, right do
      local d2 = (x - ccx) * (x - ccx) + (y - ccy) * (y - ccy)
      enqueuePrefetch(resolved, x, y, d2, true)
    end
  end
end

local function drainPrefetchQueue(budget, limit)
  if budget <= 0 or #prefetchQueue == 0 then return end
  for _ = 1, budget do
    local qn = #prefetchQueue
    if qn == 0 then break end
    local bestIdx = 1
    local bestD = prefetchQueue[1].distSq or 0
    for i = 2, qn do
      local d = prefetchQueue[i].distSq or 0
      if d < bestD then
        bestD = d
        bestIdx = i
      end
    end
    local nxt = prefetchQueue[bestIdx]
    prefetchQueue[bestIdx] = prefetchQueue[qn]
    prefetchQueue[qn] = nil
    markPrefetchQueued(nxt.theme, nxt.cx, nxt.cy, false)
    if not getCachedEntry(nxt.theme, nxt.cx, nxt.cy) then
      storeChunk(nxt.theme, nxt.cx, nxt.cy, buildChunk(nxt.theme, nxt.cx, nxt.cy), limit)
      frameBuiltCount = frameBuiltCount + 1
    end
  end
end

function naturalTerrain.prewarmNextThemeStep(theme, cam, budget)
  if not cam then return end
  local resolved = naturalTerrain.resolveTheme(theme)
  if not arenasData[resolved] then return end
  local camX, camY = cam.x or 0, cam.y or 0
  local width, height = cam.camViewW or 1280, cam.camViewH or 720
  local left = math_floor(camX / CHUNK)
  local top = math_floor(camY / CHUNK)
  local right = math_floor((camX + width) / CHUNK)
  local bottom = math_floor((camY + height) / CHUNK)
  local baseLimit = graphicsQuality.config().cacheLimit or CACHE_LIMIT
  local limit = math_max(baseLimit, (right - left + 1) * (bottom - top + 1) * 2 + 24)
  local built = 0
  local maxBuild = budget or 1
  for y = top, bottom do
    for x = left, right do
      if not getCachedEntry(resolved, x, y) then
        storeChunk(resolved, x, y, buildChunk(resolved, x, y), limit)
        built = built + 1
        if built >= maxBuild then return end
      end
    end
  end
end

local function updatePrefetch(theme, cam, width, height, limit, builtThisFrame)
  local isIntro = cam.matchIntro and cam.matchIntro.active
  local baseZoom = cam.baseZoom or 1.25
  local effW = isIntro and (cam.viewW / baseZoom) or width
  local effH = isIntro and (cam.viewH / baseZoom) or height
  local cx0 = isIntro and (cam.x - (effW - width) * 0.5) or cam.x
  local cy0 = isIntro and (cam.y - (effH - height) * 0.5) or cam.y

  local left = math_floor(cx0 / CHUNK)
  local top = math_floor(cy0 / CHUNK)
  local right = math_floor((cx0 + effW) / CHUNK)
  local bottom = math_floor((cy0 + effH) / CHUNK)

  local curLeft = math_floor(cam.x / CHUNK)
  local curTop = math_floor(cam.y / CHUNK)
  local curRight = math_floor((cam.x + width) / CHUNK)
  local curBottom = math_floor((cam.y + height) / CHUNK)

  local ccx = (left + right) * 0.5
  local ccy = (top + bottom) * 0.5

  for y = top - 1, bottom + 1 do
    for x = left - 1, right + 1 do
      if not (x >= curLeft and x <= curRight and y >= curTop and y <= curBottom) then
        local d2 = (x - ccx) * (x - ccx) + (y - ccy) * (y - ccy)
        enqueuePrefetch(theme, x, y, d2, false)
      end
    end
  end

  if #prefetchQueue > 40 then
    table.sort(prefetchQueue, function(a, b) return (a.distSq or 0) < (b.distSq or 0) end)
    while #prefetchQueue > 28 do
      local rem = table.remove(prefetchQueue)
      markPrefetchQueued(rem.theme, rem.cx, rem.cy, false)
    end
  end

  local desired = (isIntro and cam.matchIntro.timer < cam.matchIntro.holdDuration) and 2 or 1
  local remBudget = (builtThisFrame > 0) and 0 or math_max(0, desired - builtThisFrame)
  drainPrefetchQueue(remBudget, limit)
end

function naturalTerrain.beginFrame(budget)
  frameBuiltCount = 0
  activeFrameBudget = budget or 2
  beginFrameCalled = true
end

function naturalTerrain.endFrame()
  beginFrameCalled = false
end

function naturalTerrain.render(theme, cam, opts)
  theme = naturalTerrain.resolveTheme(theme)
  if not arenasData[theme] then theme = "CEMETERY" end
  local p = arenasData[theme]
  local camX, camY = cam.x, cam.y
  local width, height = cam.camViewW, cam.camViewH
  local noBuild = opts and opts.noBuild

  if not beginFrameCalled then
    frameBuiltCount = 0
    activeFrameBudget = 2
  end

  local left = math_floor(camX / CHUNK)
  local top = math_floor(camY / CHUNK)
  local right = math_floor((camX + width) / CHUNK)
  local bottom = math_floor((camY + height) / CHUNK)
  local baseLimit = graphicsQuality.config().cacheLimit or CACHE_LIMIT
  local limit = math_max(baseLimit, (right - left + 1) * (bottom - top + 1) * 2 + 16)
  local frameBudget = budgetUnlimited and 1e9 or activeFrameBudget
  local ccx = (left + right) * 0.5
  local ccy = (top + bottom) * 0.5

  love.graphics.setColor(1, 1, 1, 1)
  for y = top, bottom do
    for x = left, right do
      local entry = getCachedEntry(theme, x, y)
      if entry then
        lruStamp = lruStamp + 1
        entry.lastUsed = lruStamp
        love.graphics.draw(entry.canvas, chunkQuad, x * CHUNK, y * CHUNK)
      elseif (not noBuild) and (frameBuiltCount < frameBudget) then
        local chunkCanvas = buildChunk(theme, x, y)
        storeChunk(theme, x, y, chunkCanvas, limit)
        frameBuiltCount = frameBuiltCount + 1
        love.graphics.draw(chunkCanvas, chunkQuad, x * CHUNK, y * CHUNK)
      else
        -- Instant seamless GPU soilShader fallback until budgeted bake finishes next frame
        originVec[1], originVec[2] = x * CHUNK, y * CHUNK
        soilShader:send("u_worldOrigin", originVec)
        soilShader:send("u_chunkSize", CHUNK)
        soilShader:send("u_low", p.low)
        soilShader:send("u_high", p.high)
        soilShader:send("u_soil", p.soil)
        soilShader:send("u_seed", p.seed)
        soilShader:send("u_material", p.materialId)
        love.graphics.setShader(soilShader)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(whitePixel, x * CHUNK, y * CHUNK, 0, CHUNK, CHUNK)
        love.graphics.setShader()
        love.graphics.setColor(1, 1, 1, 1)
        if not noBuild then
          local d2 = (x - ccx) * (x - ccx) + (y - ccy) * (y - ccy)
          enqueuePrefetch(theme, x, y, d2, true)
        end
      end
    end
  end

  if not noBuild then
    updatePrefetch(theme, cam, width, height, limit, frameBuiltCount)
  end
end

-- Canopies & tall structures now render in interleaved 2.5D Y-sort via structureRenderer.lua
function naturalTerrain.drawForegroundCanopies(_theme, _cam, _player, _opacity)
end

function naturalTerrain.getChunkQuad()
  return chunkQuad
end

-- Build/get a single chunk directly (used for QA biome mosaic)
function naturalTerrain.getSingleChunk(theme, cx, cy)
  theme = naturalTerrain.resolveTheme(theme)
  return getChunk(theme, cx or 0, cy or 0, graphicsQuality.config().cacheLimit or CACHE_LIMIT)
end

return naturalTerrain
