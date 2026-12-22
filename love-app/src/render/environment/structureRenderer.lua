-- HiDPI 2x Cached Vector Structure Renderer (Gothic-ink contour matching heroes & mobs)
-- Single unified sprite per structure (zero trunk-to-canopy seam!), smooth lerped occlusion fade,
-- dedicated ground-shadow pass, and optional W+5 live hitbox debug overlay.

local arenaObstacles = require("src.world.arenaObstacles")
local naturalTerrain = require("src.render.environment.naturalTerrain")
local vg = require("src.render.vg")
local mathCore = require("src.core.math")

local M = {}

local math_floor = math.floor
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_sin = math.sin
local math_cos = math.cos
local math_pi = math.pi
local terrainHash = mathCore.terrainHash

local SPRITE_DPI = 2
local CACHE_LIMIT = 160
local MAX_BAKES_PER_FRAME = 2
local INK_COLOR = "#161c19"

local spriteCache = {}
local spriteEntries = {}
local lruStamp = 0
local cacheGen = 1
local bakesThisFrame = 0
local budgetUnlimited = false
local stoneStopsByTheme = {}
local reusableStoneGrad = {
  type = 1, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 0,
  stopCount = 0, stops = nil, colors = nil, stopsId = 0,
}
local fadeMap = {}
local fadeCount = 0

local function q(v, step)
  return math_floor(v / step + 0.5) * step
end

local function ellipse(x, y, rx, ry, color, angle)
  vg.setFillColor(color)
  vg.fillEllipse(x, y, rx, ry, angle or 0, 16)
end

local function polygon(points, fillCol, strokeCol, strokeW)
  vg.setFillColor(fillCol)
  vg.fillPolygon(points)
  if strokeCol then
    vg.setStrokeColor(strokeCol)
    vg.setLineWidth(strokeW or 1.4)
    vg.beginPath()
    for i = 1, #points do
      local pt = points[i]
      if i == 1 then vg.moveTo(pt[1], pt[2]) else vg.lineTo(pt[1], pt[2]) end
    end
    vg.closePath()
    vg.stroke()
  end
end

local function line(points, color, width)
  vg.setStrokeColor(color)
  vg.setLineWidth(width or 1)
  vg.polyline(points)
end

local function stoneGrad(x, y, size, p)
  local key = (p and p.stone) or "#777777"
  local stops = stoneStopsByTheme[key]
  if not stops then
    stops = vg.compileStops({
      { 0.0, p.light },
      { 0.35, p.stone },
      { 1.0, p.shade },
    })
    stoneStopsByTheme[key] = stops
  end
  reusableStoneGrad.x0, reusableStoneGrad.y0 = x - size, y - size
  reusableStoneGrad.x1, reusableStoneGrad.y1 = x + size, y + size * 0.4
  reusableStoneGrad.stopCount = stops.stopCount
  reusableStoneGrad.stops = stops.stops
  reusableStoneGrad.colors = stops.colors
  reusableStoneGrad.stopsId = stops.stopsId
  return reusableStoneGrad
end

local function drawBlock(x, y, w, h, p, seed)
  seed = seed or 0
  -- Front beveled drop face
  vg.setFillColor(p.shade)
  vg.fillRect(x, y, w, h + 8)
  -- Top stone face gradient
  vg.setFillGradient(stoneGrad(x + w * 0.5, y, math_max(w, h), p))
  vg.fillRect(x, y - 3, w - 1, h + 1)
  vg.setFillGradient(nil)
  -- Crisp dark ink contour
  vg.setStrokeColor(INK_COLOR)
  vg.setLineWidth(1.3)
  vg.strokeRect(x, y - 3, w, h + 11)
  -- Top-left light bevel + fracture + surface pitting
  line({ { x + 1.5, y + h - 4 }, { x + 1.5, y - 1.5 }, { x + w - 2.5, y - 1.5 } }, p.light, 1.2)
  line({ { x + w * 0.56, y - 1 }, { x + w * 0.48, y + 5 }, { x + w * 0.65, y + 9 } }, "rgba(22,28,25,0.34)", 1.0)
  for i = 0, 3 do
    local t = terrainHash(math_floor(x + seed * 17) + i, math_floor(y), 23)
    ellipse(x + 4 + t * math_max(4, w - 9), y + 2 + (i % 3) * h * 0.22, 1.2, 0.7, "rgba(30,36,30,0.22)")
  end
end

-- ============================================================================
-- Upgraded Gothic-Vector Structure Art (rendered once into 2x HiDPI Canvas)
-- ============================================================================
local function drawOakArt(sz, _p)
  -- 1. Sturdy rooted trunk (matches foot circle r = 10..12.5px at (0, 1))
  local tw = 11 + math_max(0, sz - 43) * 0.12
  -- Spreading surface roots
  polygon({
    { -tw * 1.45, 5 }, { -tw * 0.75, -6 }, { tw * 0.75, -6 }, { tw * 1.50, 4 },
    { tw * 0.90, 9 }, { 0, 6 }, { -tw * 0.95, 9 },
  }, "#3b3528", INK_COLOR, 1.5)
  -- Tapered gnarled trunk + main upper fork (single unified shape -> ZERO seam!)
  polygon({
    { -tw * 0.92, 4 }, { -tw * 0.68, -sz * 0.34 }, { -sz * 0.20, -sz * 0.72 },
    { -sz * 0.06, -sz * 0.78 }, { 0, -sz * 0.52 }, { sz * 0.26, -sz * 0.68 },
    { tw * 0.70, -sz * 0.34 }, { tw * 0.90, 4 },
  }, "#4d4330", INK_COLOR, 1.6)
  -- Shaded right trunk face
  polygon({
    { 1, 4 }, { 2, -sz * 0.36 }, { sz * 0.24, -sz * 0.66 }, { tw * 0.68, -sz * 0.34 }, { tw * 0.88, 4 }
  }, "rgba(28,24,18,0.42)")
  -- Warm bark ridges
  line({ { -tw * 0.45, 2 }, { -tw * 0.34, -sz * 0.28 }, { -sz * 0.12, -sz * 0.58 } }, "#756548", 1.3)
  line({ { -1, 3 }, { 0, -sz * 0.22 } }, "rgba(22,20,14,0.45)", 1.0)
  line({ { tw * 0.36, 1 }, { tw * 0.26, -sz * 0.24 } }, "rgba(22,20,14,0.40)", 1.0)
  -- Small moss tuft at trunk base
  ellipse(-tw * 0.55, 3, 4.5, 2.2, "#596c3b")

  -- 2. Lush 3-layer shaded oak crown with subtle dark silhouette halo
  local cy = -sz * 0.84
  for i = 0, 16 do
    local a = i * 2.4
    local rad = sz * (0.14 + terrainHash(i, 7, 62) * 0.46)
    local lx = math_cos(a) * rad
    local ly = cy + math_sin(a) * rad * 0.62
    local lr = sz * (0.18 + terrainHash(i, 9, 62) * 0.13)
    vg.setFillColor("#1a2618")
    vg.fillEllipse(lx, ly + 1, lr + 1.8, lr * 0.77 + 1.6, 0, 14)
  end
  for i = 0, 22 do
    local a = i * 2.4
    local rad = sz * (0.12 + terrainHash(i, 7, 62) * 0.48)
    local lx = math_cos(a) * rad
    local ly = cy + math_sin(a) * rad * 0.62
    local lr = sz * (0.165 + terrainHash(i, 9, 62) * 0.135)
    vg.setFillGradient(vg.radialGradient(lx - lr * 0.32, ly - lr * 0.42, 1, lx, ly, lr, {
      { 0.0, (i % 3 ~= 0) and "#7f8a50" or "#999d62" },
      { 0.65, "#4f653b" },
      { 1.0, "#314528" },
    }))
    vg.fillEllipse(lx, ly, lr, lr * 0.77, 0, 14)
    vg.setFillGradient(nil)
    for j = 0, 3 do
      ellipse(lx + math_cos(j * 2.4) * lr * 0.56, ly + math_sin(j * 2.4) * lr * 0.38, 2.3, 1.15, "rgba(195,196,128,0.22)", j)
    end
  end
end

local function drawPineArt(sz, p)
  local tw = 7.5 + math_max(0, sz - 45) * 0.09
  -- Sturdy rooted trunk clearly extending below lowest boughs
  polygon({
    { -tw * 1.35, 5 }, { -tw * 0.72, -4 }, { tw * 0.72, -4 }, { tw * 1.35, 5 },
    { tw * 0.65, 8 }, { 0, 5 }, { -tw * 0.65, 8 },
  }, "#383125", INK_COLOR, 1.4)
  polygon({
    { -tw * 0.72, 4 }, { -tw * 0.52, -sz * 0.38 }, { tw * 0.52, -sz * 0.38 }, { tw * 0.72, 4 },
  }, "#524634", INK_COLOR, 1.5)
  line({ { -tw * 0.30, 2 }, { -tw * 0.22, -sz * 0.30 } }, "#756548", 1.2)
  ellipse(-tw * 0.5, 3, 3.8, 1.8, "#516147")

  -- 4 layered jagged conifer tiers starting clearly above trunk base (y - sz*0.18)
  for k = 0, 3 do
    local w = sz * (0.58 - k * 0.115)
    local base = -sz * (0.18 + k * 0.19)
    local tipY = base - sz * 0.56
    local pts = {
      { -w, base }, { -w * 0.72, base + 5 }, { -w * 0.42, base - 1 },
      { 0, base + 4 }, { w * 0.44, base - 1 }, { w * 0.74, base + 5 },
      { w, base + 1 }, { w * 0.48, base - sz * 0.24 }, { 0, tipY }, { -w * 0.48, base - sz * 0.24 },
    }
    polygon(pts, (k % 2 == 1) and "#3c5443" or "#324739", INK_COLOR, 1.5)
    -- Sunlit left slope highlight
    polygon({
      { -w * 0.96, base }, { -w * 0.46, base - sz * 0.24 }, { 0, tipY + 2 }, { -w * 0.10, base + 1 },
    }, (k >= 2) and "#66795c" or "#53674d")
    line({ { -w * 0.62, base - 6 }, { -w * 0.16, tipY + sz * 0.14 } }, p.vegetation, 1.1)
    line({ { w * 0.08, tipY + sz * 0.16 }, { w * 0.78, base - 2 } }, "rgba(18,32,24,0.32)", 1.3)
  end
end

local function drawGraveArt(seed, p)
  vg.push()
  vg.rotate((seed - 0.5) * 0.18)
  -- Ground dirt mound at foot
  ellipse(0, 4, 15, 5.5, "rgba(44,40,29,0.28)")
  -- Depth slab side + back
  vg.setFillColor(p.shade)
  vg.beginPath()
  vg.arc(0, -21, 11.5, math_pi, 0, false, 14)
  vg.lineTo(12, 4)
  vg.lineTo(-10, 4)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(INK_COLOR)
  vg.setLineWidth(1.4)
  vg.stroke()
  -- Main lit headstone front
  vg.setFillGradient(stoneGrad(-2, -12, 22, p))
  vg.beginPath()
  vg.arc(-2, -22, 11, math_pi, 0, false, 14)
  vg.lineTo(9, 3)
  vg.lineTo(-13, 3)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(INK_COLOR)
  vg.setLineWidth(1.5)
  vg.stroke()
  -- Bevel highlight + carved cross + cracks + moss
  line({ { -11, -3 }, { -11, -22 }, { -7, -29 } }, p.light, 1.4)
  vg.setStrokeColor(24/255, 32/255, 28/255, 0.58)
  vg.setLineWidth(1.6)
  vg.beginPath()
  vg.moveTo(-2, -24); vg.lineTo(-2, -11)
  vg.moveTo(-6, -20); vg.lineTo(2, -20)
  vg.stroke()
  line({ { -7, -7 }, { 4, -7 } }, p.shade, 1.0)
  line({ { 5, -26 }, { 1, -18 }, { 4, -14 } }, "rgba(22,28,25,0.34)", 1.0)
  ellipse(-7, 3, 8.5, 2.6, p.vegetation)
  vg.pop()
end

local function drawTombArt(p)
  drawBlock(-23, -10, 48, 51, p, 1)
  drawBlock(-26, -17, 50, 43, p, 2)
  line({ { -3, -10 }, { -3, 19 } }, p.light, 2.2)
  line({ { -13, -2 }, { 7, -2 } }, p.light, 2.2)
  line({ { -2, -9 }, { -2, 20 } }, "rgba(22,28,25,0.28)", 1.0)
  line({ { 12, -15 }, { 5, 1 }, { 15, 13 } }, "rgba(22,28,25,0.36)", 1.4)
  ellipse(-16, 40, 10, 3.2, p.vegetation)
  ellipse(18, 41, 7, 2.5, p.vegetation)
end

local function drawMausoleumArt(p)
  -- Coordinates relative to (lx + 108, ly - 42)
  drawBlock(-28, 0, 58, 43, p, 3)
  -- Dark arched crypt doorway + iron bars
  vg.setFillColor("#272d28")
  vg.fillRect(-10, 10, 19, 32)
  vg.setStrokeColor(INK_COLOR)
  vg.setLineWidth(1.3)
  vg.strokeRect(-10, 10, 19, 32)
  for bx = -6, 6, 4 do
    line({ { bx, 10 }, { bx, 42 } }, "#454d47", 1.1)
  end
  -- Gabled stone roof
  polygon({ { -39, 0 }, { 0, -37 }, { 40, 0 } }, p.shade, INK_COLOR, 1.7)
  polygon({ { -38, 0 }, { 0, -36 }, { 0, 0 } }, p.stone)
  line({ { -34, -2 }, { 0, -34 } }, p.light, 1.5)
  -- Carved cross on gable
  line({ { -2, -24 }, { -2, -6 } }, p.light, 2.2)
  line({ { -8, -18 }, { 4, -18 } }, p.light, 2.2)
  ellipse(-22, 42, 9, 2.8, p.vegetation)
  ellipse(22, 42, 8, 2.4, p.vegetation)
end

local function drawWallArt(length, seed, p)
  for row = 0, 1 do
    for col = 0, length - 1 do
      if not (row == 1 and terrainHash(col, length, seed) < 0.25) then
        drawBlock(col * 30 + row * 9, -row * 12, 29, 13, p, col * 3 + row)
      end
    end
  end
end

local function drawIronFenceArt(length)
  line({ { 0, -10 }, { length, -10 } }, "#1d2420", 3.4)
  line({ { 0, -10 }, { length, -10 } }, "#3e4840", 1.6)
  line({ { 0, -24 }, { length, -24 } }, "#1d2420", 3.4)
  line({ { 0, -24 }, { length, -24 } }, "#555e50", 1.6)
  for i = 0, length, 13 do
    line({ { i, 1 }, { i, -34 } }, "#181f1b", 3.4)
    line({ { i, 0 }, { i, -33 } }, "#3b453e", 1.5)
    polygon({ { i - 3.2, -30 }, { i, -40 }, { i + 3.2, -30 } }, "#757c62", INK_COLOR, 1.2)
  end
end

local function drawArchLeftArt(p)
  for i = 0, 3 do
    drawBlock(-55, -i * 18, 24, 17, p, i)
  end
end

local function drawArchRightArt(broken, p)
  local rows = broken and 2 or 4
  for i = 0, rows - 1 do
    drawBlock(31, -i * 18, 24, 17, p, i + 10)
  end
end

local function drawArchLintelArt(broken, p)
  local count = broken and 4 or 9
  for i = 0, count - 1 do
    local angle = math_pi + i * math_pi / 9
    local nxt = angle + math_pi / 9 - 0.025
    polygon({
      { math_cos(angle) * 55, -53 + math_sin(angle) * 52 },
      { math_cos(nxt) * 55, -53 + math_sin(nxt) * 52 },
      { math_cos(nxt) * 31, -53 + math_sin(nxt) * 31 },
      { math_cos(angle) * 31, -53 + math_sin(angle) * 31 },
    }, (i % 2 ~= 0) and p.stone or p.light, INK_COLOR, 1.3)
  end
end

local function drawColumnArt(colCount, p)
  drawBlock(-21, -22, 44, 31, p, 1)
  for k = 0, colCount - 1 do
    drawBlock(-12, -31 - k * 17, 27, 17, p, k + 2)
  end
  ellipse(-16, 12, 8, 2.5, p.vegetation)
end

local function drawRockArt(sz, seed, p)
  local skew = (seed - 0.5) * sz * 0.28
  local pts = {
    { -sz, -2 }, { -sz * 0.68, -sz * 0.64 }, { skew, -sz * 0.96 },
    { sz * 0.78, -sz * 0.62 }, { sz, 0 }, { sz * 0.30, sz * 0.28 }, { -sz * 0.48, sz * 0.24 },
  }
  vg.setFillGradient(stoneGrad(0, 0, sz, p))
  vg.fillPolygon(pts)
  vg.setFillGradient(nil)
  -- Right shade facet
  polygon({
    { skew, -sz * 0.96 }, { sz * 0.78, -sz * 0.62 }, { sz, 0 },
    { sz * 0.30, sz * 0.28 }, { sz * 0.16, -sz * 0.34 },
  }, p.shade)
  -- Crisp dark ink contour
  vg.setStrokeColor(INK_COLOR)
  vg.setLineWidth(1.5)
  vg.beginPath()
  for i = 1, #pts do
    if i == 1 then vg.moveTo(pts[i][1], pts[i][2]) else vg.lineTo(pts[i][1], pts[i][2]) end
  end
  vg.closePath()
  vg.stroke()
  -- Lit rim + fracture + lichen speckles
  line({ { -sz * 0.85, -sz * 0.08 }, { -sz * 0.62, -sz * 0.60 }, { skew, -sz * 0.90 }, { sz * 0.50, -sz * 0.70 } }, p.light, 1.3)
  line({ { -sz * 0.22, -sz * 0.64 }, { -sz * 0.08, -sz * 0.24 }, { sz * 0.15, -sz * 0.12 } }, "rgba(22,28,25,0.28)", 1.0)
  for i = 0, 10 do
    local h1 = terrainHash(i, math_floor(seed * 997), 31)
    local h2 = terrainHash(i, 8, 51)
    ellipse((h1 - 0.5) * sz, -sz * (0.14 + h2 * 0.56), 0.6 + h1 * 1.4, 0.5 + h2 * 0.7,
      (i % 3 ~= 0) and "rgba(224,218,186,0.16)" or "rgba(18,24,22,0.20)")
  end
end

local function makeSpriteKeyAndMetrics(s, theme)
  local k = s.kind
  if k == "oak" then
    local sz = q(s.size or 56, 4)
    local hw = math_floor(sz * 0.95) + 12
    local top = math_floor(sz * 1.56) + 12
    return theme .. ":oak:" .. sz, hw * 2, top + 18, hw, top
  elseif k == "pine" then
    local sz = q(s.size or 60, 4)
    local hw = math_floor(sz * 0.72) + 12
    local top = math_floor(sz * 1.42) + 12
    return theme .. ":pine:" .. sz, hw * 2, top + 18, hw, top
  elseif k == "grave" then
    local sb = math_floor((s.seed or 0.5) * 4 + 0.5) * 0.25
    return theme .. ":grave:" .. sb, 48, 58, 24, 42
  elseif k == "tomb" then
    return theme .. ":tomb", 76, 84, 38, 28
  elseif k == "mausoleum" then
    return theme .. ":maus", 104, 104, 52, 48
  elseif k == "wall" then
    local len = s.length or 4
    local w = len * 30 + 28
    return theme .. ":wall:" .. len .. ":" .. (s.seed or 11), w, 58, 8, 24
  elseif k == "iron_fence" then
    local len = s.length or 100
    return theme .. ":fence:" .. len, len + 20, 56, 10, 46
  elseif k == "arch_left" then
    return theme .. ":archL", 44, 100, 62, 66
  elseif k == "arch_right" then
    local br = s.broken and 1 or 0
    return theme .. ":archR:" .. br, 44, 100, -22, 66
  elseif k == "arch_lintel" then
    local br = s.broken and 1 or 0
    return theme .. ":archT:" .. br, 128, 72, 64, 114
  elseif k == "column" then
    local cc = s.colCount or 4
    return theme .. ":col:" .. cc, 64, 128, 32, 108
  elseif k == "rock" then
    local sz = q(s.size or 20, 4)
    local sb = math_floor((s.seed or 0.5) * 2 + 0.5) * 0.5
    local hw = math_floor(sz * 1.18) + 8
    local top = math_floor(sz * 1.08) + 8
    local bot = math_floor(sz * 0.42) + 8
    return theme .. ":rock:" .. sz .. ":" .. sb, hw * 2, top + bot, hw, top
  else -- block
    local bw = q(s.w or 26, 4)
    local bh = q(s.h or 16, 4)
    return theme .. ":blk:" .. bw .. ":" .. bh, bw + 16, bh + 28, 8, 10
  end
end

local function drawSpriteSpec(s, p)
  local k = s.kind
  if k == "oak" then
    drawOakArt(q(s.size or 56, 4), p)
  elseif k == "pine" then
    drawPineArt(q(s.size or 60, 4), p)
  elseif k == "grave" then
    drawGraveArt(math_floor((s.seed or 0.5) * 4 + 0.5) * 0.25, p)
  elseif k == "tomb" then
    drawTombArt(p)
  elseif k == "mausoleum" then
    drawMausoleumArt(p)
  elseif k == "wall" then
    drawWallArt(s.length or 4, s.seed or 11, p)
  elseif k == "iron_fence" then
    drawIronFenceArt(s.length or 100)
  elseif k == "arch_left" then
    drawArchLeftArt(p)
  elseif k == "arch_right" then
    drawArchRightArt(s.broken, p)
  elseif k == "arch_lintel" then
    drawArchLintelArt(s.broken, p)
  elseif k == "column" then
    drawColumnArt(s.colCount or 4, p)
  elseif k == "rock" then
    drawRockArt(q(s.size or 20, 4), math_floor((s.seed or 0.5) * 2 + 0.5) * 0.5, p)
  else
    drawBlock(0, 0, q(s.w or 26, 4), q(s.h or 16, 4), p, 0)
  end
end

local function getSprite(s, theme, allowBake)
  local rTheme = arenaObstacles.resolveTheme(theme) or "CEMETERY"
  -- O(1) zero-allocation fast-path on cached struct instance
  local cached = s._spriteEntry
  if cached and s._spriteGen == cacheGen and s._spriteTheme == rTheme and not cached.released then
    lruStamp = lruStamp + 1
    cached.lastUsed = lruStamp
    return cached
  end

  local key, cw, ch, ox, oy = makeSpriteKeyAndMetrics(s, rTheme)
  local entry = spriteCache[key]
  if entry and not entry.released then
    lruStamp = lruStamp + 1
    entry.lastUsed = lruStamp
    s._spriteEntry = entry
    s._spriteGen = cacheGen
    s._spriteTheme = rTheme
    return entry
  end

  if allowBake == false then return nil end
  if not budgetUnlimited and bakesThisFrame >= MAX_BAKES_PER_FRAME then
    return nil
  end
  bakesThisFrame = bakesThisFrame + 1

  local p = naturalTerrain.getArenaDef(rTheme) or naturalTerrain.getArenaDef("CEMETERY")
  local canvas = love.graphics.newCanvas(cw, ch, { msaa = 0, dpiscale = SPRITE_DPI })
  canvas:setFilter("linear", "linear")

  local prevCanvas = love.graphics.getCanvas()
  local prevShader = love.graphics.getShader()
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setBlendMode("alpha", "alphamultiply")

  vg.reset()
  vg.push()
  vg.translate(ox, oy)
  drawSpriteSpec(s, p)
  vg.pop()
  vg.reset()

  love.graphics.setCanvas(prevCanvas)
  love.graphics.pop()
  love.graphics.setShader(prevShader)

  lruStamp = lruStamp + 1
  entry = { key = key, canvas = canvas, ox = ox, oy = oy, w = cw, h = ch, lastUsed = lruStamp, released = false }
  if #spriteEntries >= CACHE_LIMIT then
    local evictIdx = 1
    local oldest = spriteEntries[1].lastUsed
    for i = 2, #spriteEntries do
      local lu = spriteEntries[i].lastUsed
      if lu < oldest then
        oldest = lu
        evictIdx = i
      end
    end
    local old = spriteEntries[evictIdx]
    old.released = true
    spriteCache[old.key] = nil
    if old.canvas then old.canvas:release() end
    spriteEntries[evictIdx] = entry
  else
    spriteEntries[#spriteEntries + 1] = entry
  end
  spriteCache[key] = entry
  s._spriteEntry = entry
  s._spriteGen = cacheGen
  s._spriteTheme = rTheme
  return entry
end

function M.beginFrame()
  bakesThisFrame = 0
end

function M.setBudgetUnlimited(flag)
  budgetUnlimited = not not flag
end

function M.getSpriteBounds(s, theme)
  local rTheme = arenaObstacles.resolveTheme(theme) or "CEMETERY"
  local cached = s._spriteEntry
  if cached and s._spriteGen == cacheGen and s._spriteTheme == rTheme and not cached.released then
    local x0 = s.x - cached.ox
    local y0 = s.y - cached.oy
    return x0, y0, x0 + cached.w, y0 + cached.h
  end
  local _, cw, ch, ox, oy = makeSpriteKeyAndMetrics(s, rTheme)
  local x0 = s.x - ox
  local y0 = s.y - oy
  return x0, y0, x0 + cw, y0 + ch
end

function M.prewarmThemeStep(theme, cam, budget)
  if not cam or not arenaObstacles.isThemeEnabled(theme) then return end
  local structs, count = arenaObstacles.getVisibleStructures(theme, cam)
  local built = 0
  local maxBuild = budget or 2
  local savedUnlimited = budgetUnlimited
  budgetUnlimited = true
  for i = 1, count do
    local s = structs[i]
    local rTheme = arenaObstacles.resolveTheme(theme) or "CEMETERY"
    local cached = s._spriteEntry
    if not (cached and s._spriteGen == cacheGen and s._spriteTheme == rTheme and not cached.released) then
      local key = makeSpriteKeyAndMetrics(s, rTheme)
      if not spriteCache[key] then
        getSprite(s, rTheme, true)
        built = built + 1
        if built >= maxBuild then break end
      else
        getSprite(s, rTheme, false)
      end
    end
  end
  budgetUnlimited = savedUnlimited
end

function M.clearCache()
  for i = 1, #spriteEntries do
    local e = spriteEntries[i]
    e.released = true
    if e.canvas then e.canvas:release() end
  end
  spriteCache = {}
  spriteEntries = {}
  cacheGen = cacheGen + 1
  lruStamp = 0
  fadeMap = {}
  fadeCount = 0
end

-- ============================================================================
-- Ground Contact Shadow Pass (drawn BEFORE blood splats / craters / entities)
-- ============================================================================
function M.drawGroundShadows(theme, cam, alphaMul)
  if not arenaObstacles.isThemeEnabled(theme) then return end
  local structs, count = arenaObstacles.getVisibleStructures(theme, cam)
  if count <= 0 then return end
  local aMul = alphaMul or 1.0
  local lg = love.graphics
  lg.setShader()
  for i = 1, count do
    local s = structs[i]
    local k = s.kind
    local sx, sy, rx, ry = nil, nil, 0, 0
    if k == "oak" then
      local sz = s.size or 56
      sx, sy, rx, ry = s.x + sz * 0.24, s.y + 6, sz * 0.78, sz * 0.28
    elseif k == "pine" then
      local sz = s.size or 60
      sx, sy, rx, ry = s.x + sz * 0.20, s.y + 5, sz * 0.60, sz * 0.21
    elseif k == "grave" then
      sx, sy, rx, ry = s.x + 4, s.y + 4, 16, 6.5
    elseif k == "tomb" then
      sx, sy, rx, ry = s.x + 6, s.y + 44, 30, 10
    elseif k == "mausoleum" then
      sx, sy, rx, ry = s.x + 6, s.y + 50, 40, 12
    elseif k == "wall" then
      local w = (s.length or 4) * 30
      sx, sy, rx, ry = s.x + w * 0.5 + 4, s.y + 18, w * 0.52, 8
    elseif k == "arch_left" then
      sx, sy, rx, ry = s.x - 42, s.y + 21, 18, 7
    elseif k == "arch_right" then
      sx, sy, rx, ry = s.x + 42, s.y + 21, 18, 7
    elseif k == "column" then
      sx, sy, rx, ry = s.x + 4, s.y + 14, 28, 9
    elseif k == "rock" then
      local sz = s.size or 20
      sx, sy, rx, ry = s.x + sz * 0.14, s.y + 4, sz * 0.92, sz * 0.36
    elseif k == "block" then
      local bw = s.w or 26
      sx, sy, rx, ry = s.x + bw * 0.5 + 3, s.y + (s.h or 16) + 6, bw * 0.58, 6.5
    end
    if sx then
      lg.setColor(0.06, 0.08, 0.07, 0.22 * aMul)
      lg.ellipse("fill", sx, sy, rx, ry)
      lg.setColor(0.05, 0.07, 0.06, 0.16 * aMul)
      lg.ellipse("fill", sx - rx * 0.08, sy - 1, rx * 0.68, ry * 0.64)
    end
  end
  lg.setColor(1, 1, 1, 1)
end

-- Smooth ~140ms fade lerp (1.0 <-> 0.42) when player walks behind tall structures
function M.updateFades(dt60, theme, cam, player)
  if not player or not arenaObstacles.isThemeEnabled(theme) then return end
  local structs, count = arenaObstacles.getVisibleStructures(theme, cam)
  local plx, ply = player.x or 0, player.y or 0
  local lerpT = math_min(1, 0.18 * (dt60 or 1))
  for i = 1, count do
    local s = structs[i]
    if s.tall and s.occludeRect then
      local r = s.occludeRect
      local behind = (ply < s.baseY - 2)
        and (plx >= r.minX - 10 and plx <= r.maxX + 10)
        and (ply >= r.minY - 12 and ply <= r.maxY + 6)
      local target = behind and 0.42 or 1.0
      local cur = fadeMap[s.id]
      if cur == nil then
        cur = target
        fadeCount = fadeCount + 1
      else
        cur = cur + (target - cur) * lerpT
        if math_abs(cur - target) < 0.006 then cur = target end
      end
      fadeMap[s.id] = cur
    end
  end
  if fadeCount > 256 then
    fadeMap = {}
    fadeCount = 0
  end
end

function M.drawStructure(s, theme, alphaMul)
  if not s then return end
  local sp = getSprite(s, theme, true)
  local a = (fadeMap[s.id] or 1.0) * (alphaMul or 1.0)
  if sp then
    love.graphics.setColor(1, 1, 1, a)
    love.graphics.draw(sp.canvas, s.x - sp.ox, s.y - sp.oy)
  else
    -- Subtle silhouette fallback when cold-bake budget is exhausted for this frame
    love.graphics.setColor(0.28, 0.24, 0.19, 0.45 * a)
    local r = s.size or ((s.w or 26) * 0.5)
    love.graphics.ellipse("fill", s.x, s.y - r * 0.3, r * 0.72, r * 0.42)
  end
end

-- Optional W+5 live hitbox debug overlay
-- Green: foot (movement collider) | Cyan: body (projectile/LOS collider) | Gold: occludeRect & baseY
function M.drawDebugHitboxes(theme, cam)
  if not arenaObstacles.isThemeEnabled(theme) then return end
  local structs, count = arenaObstacles.getVisibleStructures(theme, cam)
  local lg = love.graphics
  lg.setShader()
  for i = 1, count do
    local s = structs[i]
    -- Occlude rect (gold)
    if s.occludeRect then
      local r = s.occludeRect
      lg.setColor(1.0, 0.84, 0.25, 0.45)
      lg.setLineWidth(1.0)
      lg.rectangle("line", r.minX, r.minY, r.maxX - r.minX, r.maxY - r.minY)
    end
    -- Body hitbox (cyan)
    if s.body then
      local b = s.body
      lg.setColor(0.20, 0.90, 1.0, 0.72)
      lg.setLineWidth(1.2)
      if b.shape == "circle" then
        lg.circle("line", b.x, b.y, b.r)
      elseif b.shape == "capsule" then
        lg.circle("line", b.x1, b.y1, b.r)
        lg.circle("line", b.x2, b.y2, b.r)
        lg.line(b.x1, b.y1 - b.r, b.x2, b.y2 - b.r)
        lg.line(b.x1, b.y1 + b.r, b.x2, b.y2 + b.r)
      else
        lg.rectangle("line", b.minX, b.minY, b.maxX - b.minX, b.maxY - b.minY, b.cornerR or 0, b.cornerR or 0)
      end
    end
    -- Foot hitbox (green filled + line)
    if s.foot then
      local f = s.foot
      lg.setColor(0.18, 0.95, 0.42, 0.22)
      if f.shape == "circle" then
        lg.circle("fill", f.x, f.y, f.r)
        lg.setColor(0.18, 0.95, 0.42, 0.95)
        lg.setLineWidth(1.6)
        lg.circle("line", f.x, f.y, f.r)
      elseif f.shape == "capsule" then
        lg.rectangle("fill", f.x1, f.y1 - f.r, f.x2 - f.x1, f.r * 2)
        lg.circle("fill", f.x1, f.y1, f.r)
        lg.circle("fill", f.x2, f.y2, f.r)
        lg.setColor(0.18, 0.95, 0.42, 0.95)
        lg.setLineWidth(1.6)
        lg.line(f.x1, f.y1 - f.r, f.x2, f.y2 - f.r)
        lg.line(f.x1, f.y1 + f.r, f.x2, f.y2 + f.r)
        lg.arc("line", "open", f.x1, f.y1, f.r, math_pi * 0.5, math_pi * 1.5)
        lg.arc("line", "open", f.x2, f.y2, f.r, -math_pi * 0.5, math_pi * 0.5)
      else
        lg.rectangle("fill", f.minX, f.minY, f.maxX - f.minX, f.maxY - f.minY, f.cornerR or 0, f.cornerR or 0)
        lg.setColor(0.18, 0.95, 0.42, 0.95)
        lg.setLineWidth(1.6)
        lg.rectangle("line", f.minX, f.minY, f.maxX - f.minX, f.maxY - f.minY, f.cornerR or 0, f.cornerR or 0)
      end
    end
    -- baseY Y-sort baseline tick (gold)
    lg.setColor(1.0, 0.84, 0.25, 0.95)
    lg.setLineWidth(1.4)
    lg.line(s.x - 10, s.baseY, s.x + 10, s.baseY)
  end
  lg.setColor(1, 1, 1, 1)
end

return M
