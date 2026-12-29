-- HiDPI 2x Cached Vector Structure Renderer (Gothic-ink contour matching heroes & mobs)
-- Single unified sprite per structure (zero trunk-to-canopy seam!), smooth lerped occlusion fade,
-- dedicated ground-shadow pass, and optional W+5 live hitbox debug overlay.

local arenaObstacles = require("src.world.arenaObstacles")
local naturalTerrain = require("src.render.environment.naturalTerrain")
local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local worldPipeline = require("src.render.worldPipeline")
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

local function drawSpines(pts, color)
  local spineCol = color or "#f0e4c0"
  vg.setStrokeColor(spineCol)
  vg.setLineWidth(1.15)
  vg.beginPath()
  for i = 1, #pts do
    local sp = pts[i]
    vg.moveTo(sp[1], sp[2])
    vg.lineTo(sp[1] + sp[3], sp[2] + sp[4])
  end
  vg.stroke()
  vg.setFillColor("#2a2117")
  for i = 1, #pts do
    local sp = pts[i]
    vg.fillCircle(sp[1], sp[2], 0.9, 6)
  end
end

local function drawDesertBloom(cx, cy, r)
  for i = 0, 4 do
    local a = -math_pi * 0.5 + (i - 2) * 0.52
    local px = cx + math_cos(a) * r * 0.72
    local py = cy + math_sin(a) * r * 0.52
    ellipse(px, py, r * 0.62, r * 0.42, "#d9534f", a)
  end
  vg.setStrokeColor(INK_COLOR)
  vg.setLineWidth(0.9)
  vg.strokeCircle(cx, cy - r * 0.1, r * 0.95, 10)
  vg.setFillColor("#f6c453")
  vg.fillCircle(cx, cy - r * 0.05, r * 0.42, 8)
end

local function drawCactusArm(baseX, baseY, dir, reach, armH, w)
  -- Seamless curved saguaro arm (dir = 1 right, -1 left) with top-left lighting
  local elbowX = baseX + dir * reach
  local topY = baseY - armH
  local outerPts = {
    { baseX - dir * 1.5, baseY + w * 0.68 },
    { elbowX - dir * (w * 0.12), baseY + w * 0.62 },
    { elbowX + dir * (w * 0.72), baseY + w * 0.12 },
    { elbowX + dir * (w * 0.78), topY + w * 0.45 },
    { elbowX + dir * (w * 0.56), topY - w * 0.12 },
    { elbowX + dir * (w * 0.04), topY - w * 0.36 },
    { elbowX - dir * (w * 0.48), topY - w * 0.10 },
    { elbowX - dir * (w * 0.66), topY + w * 0.45 },
    { elbowX - dir * (w * 0.62), baseY - w * 0.46 },
    { baseX - dir * 1.5, baseY - w * 0.48 },
  }
  vg.setFillColor("#4c6e3b")
  vg.fillPolygon(outerPts)
  -- Sunlit left/upper rim vs shaded right/bottom facet
  if dir > 0 then
    polygon({
      { elbowX - w * 0.66, topY + w * 0.45 },
      { elbowX - w * 0.48, topY - w * 0.10 },
      { elbowX + w * 0.04, topY - w * 0.36 },
      { elbowX + w * 0.04, baseY + w * 0.08 },
      { elbowX - w * 0.62, baseY - w * 0.46 },
    }, "#6d8f4e")
    polygon({
      { elbowX + w * 0.12, topY - w * 0.32 },
      { elbowX + w * 0.56, topY - w * 0.12 },
      { elbowX + w * 0.78, topY + w * 0.45 },
      { elbowX + w * 0.72, baseY + w * 0.12 },
      { elbowX - w * 0.12, baseY + w * 0.62 },
      { baseX - 1.5, baseY + w * 0.68 },
      { baseX - 1.5, baseY + w * 0.18 },
      { elbowX + w * 0.12, baseY + w * 0.14 },
    }, "#2e4728")
  else
    polygon({
      { elbowX - w * 0.78, topY + w * 0.45 },
      { elbowX - w * 0.56, topY - w * 0.12 },
      { elbowX - w * 0.04, topY - w * 0.36 },
      { elbowX - w * 0.04, baseY + w * 0.10 },
      { elbowX - w * 0.72, baseY + w * 0.12 },
    }, "#6d8f4e")
    polygon({
      { elbowX + w * 0.10, topY - w * 0.32 },
      { elbowX + w * 0.48, topY - w * 0.10 },
      { elbowX + w * 0.66, topY + w * 0.45 },
      { elbowX + w * 0.62, baseY - w * 0.46 },
      { baseX + 1.5, baseY - w * 0.48 },
      { baseX + 1.5, baseY + w * 0.68 },
      { elbowX + w * 0.12, baseY + w * 0.62 },
    }, "#2e4728")
  end
  -- Crisp dark ink contour (skip inner trunk join edge)
  vg.setStrokeColor(INK_COLOR)
  vg.setLineWidth(1.4)
  vg.beginPath()
  for i = 1, #outerPts do
    local pt = outerPts[i]
    if i == 1 then vg.moveTo(pt[1], pt[2]) else vg.lineTo(pt[1], pt[2]) end
  end
  vg.stroke()
  -- Rib crease + highlight
  line({ { elbowX, topY - w * 0.18 }, { elbowX, baseY + w * 0.12 } }, "rgba(22,34,21,0.45)", 1.0)
  line({ { elbowX - w * 0.28, topY + w * 0.10 }, { elbowX - w * 0.28, baseY - w * 0.05 } }, "#8ead68", 0.95)
  -- Arm spines
  drawSpines({
    { elbowX + dir * (w * 0.74), topY + armH * 0.25, dir * 3.8, -0.8 },
    { elbowX + dir * (w * 0.72), topY + armH * 0.62, dir * 3.9, 0.2 },
    { elbowX - dir * (w * 0.62), topY + armH * 0.32, -dir * 3.4, -0.6 },
    { elbowX, topY - w * 0.32, dir * 0.8, -3.9 },
    { elbowX + dir * (w * 0.44), topY - w * 0.14, dir * 3.2, -2.6 },
    { elbowX - dir * (w * 0.44), topY - w * 0.14, -dir * 3.0, -2.4 },
    { (baseX + elbowX) * 0.5, baseY + w * 0.62, dir * 0.4, 3.6 },
  })
end

local function drawBarrelGlobe(cx, cy, rx, ry, spineCount, withBloom)
  local pts = {}
  local segs = 14
  for i = 0, segs - 1 do
    local a = (i / segs) * math_pi * 2
    pts[i + 1] = { cx + math_cos(a) * rx, cy + math_sin(a) * ry }
  end
  vg.setFillColor("#4c6e3b")
  vg.fillPolygon(pts)
  -- Sunlit left crescent
  vg.setFillColor("#6d8f4e")
  vg.fillEllipse(cx - rx * 0.28, cy - ry * 0.14, rx * 0.52, ry * 0.72, -0.18, 12)
  -- Shaded right crescent
  vg.setFillColor("#2e4728")
  vg.fillEllipse(cx + rx * 0.38, cy + ry * 0.08, rx * 0.42, ry * 0.70, 0.12, 12)
  -- Ribbed meridian lines
  line({ { cx - rx * 0.48, cy - ry * 0.74 }, { cx - rx * 0.60, cy }, { cx - rx * 0.38, cy + ry * 0.78 } }, "#8ead68", 0.95)
  line({ { cx - rx * 0.04, cy - ry * 0.92 }, { cx - rx * 0.08, cy }, { cx - rx * 0.02, cy + ry * 0.90 } }, "rgba(22,34,21,0.45)", 1.0)
  line({ { cx + rx * 0.42, cy - ry * 0.78 }, { cx + rx * 0.52, cy }, { cx + rx * 0.34, cy + ry * 0.80 } }, "rgba(22,34,21,0.48)", 1.0)
  -- Crisp dark ink contour
  vg.setStrokeColor(INK_COLOR)
  vg.setLineWidth(1.45)
  vg.beginPath()
  for i = 1, #pts do
    if i == 1 then vg.moveTo(pts[i][1], pts[i][2]) else vg.lineTo(pts[i][1], pts[i][2]) end
  end
  vg.closePath()
  vg.stroke()
  -- Starburst pale spines around perimeter
  local spts = {}
  local sc = spineCount or 8
  for i = 0, sc - 1 do
    local a = -math_pi * 0.95 + (i / (sc - 1)) * (math_pi * 1.15)
    local bx = cx + math_cos(a) * rx * 0.96
    local by = cy + math_sin(a) * ry * 0.94
    spts[#spts + 1] = { bx, by, math_cos(a) * 3.8, math_sin(a) * 3.8 }
  end
  drawSpines(spts)
  if withBloom then
    drawDesertBloom(cx, cy - ry * 0.92, math_max(3.6, rx * 0.30))
  end
end

local function drawCactusArt(sz, variant, flip, _p)
  local v = variant or 0
  local dir = (flip and flip < 0) and -1 or 1
  -- Sand collar + pebbles anchoring base into desert ground
  ellipse(0, 3, (v == 2) and (sz * 0.62) or 14, (v == 2) and 6.2 or 4.8, "rgba(117,90,60,0.34)")
  ellipse(-7, 4, 2.2, 1.2, "#8f6f47")
  ellipse(6, 5, 1.8, 1.0, "#755a3c")
  ellipse(2, 6, 1.5, 0.9, "#b08a57")

  if v == 2 then
    -- Variant 2: Thorny Barrel Cactus Cluster (3 overlapping ribbed globes)
    local cr = math_max(8.5, sz * 0.34)
    drawBarrelGlobe(dir * cr * 0.88, -cr * 0.56, cr * 0.68, cr * 0.64, 6, false)
    drawBarrelGlobe(-dir * cr * 0.82, -cr * 0.64, cr * 0.74, cr * 0.68, 7, false)
    drawBarrelGlobe(0, -cr * 0.92, cr * 1.02, cr * 0.94, 9, true)
    return
  end

  -- Variants 0 & 1: Gothic-ink ribbed Saguaro column
  local h = sz
  local hw = math_max(8.5, math_min(10.8, 7.6 + sz * 0.06))
  local topY = -h

  -- Draw rear/side arms first for seamless union
  if v == 0 then
    drawCactusArm(dir * (hw * 0.55), -h * 0.44, dir, hw * 1.85, h * 0.36, hw * 0.62)
    drawCactusArm(-dir * (hw * 0.55), -h * 0.28, -dir, hw * 1.58, h * 0.27, hw * 0.56)
  else
    drawCactusArm(dir * (hw * 0.55), -h * 0.38, dir, hw * 1.72, h * 0.32, hw * 0.60)
  end

  -- Main column body (slightly tapered rounded crown)
  local bodyPts = {
    { -hw * 0.94, 4 },
    { -hw * 1.04, -h * 0.32 },
    { -hw * 1.00, topY + hw * 0.90 },
    { -hw * 0.72, topY + hw * 0.22 },
    { -hw * 0.24, topY - hw * 0.06 },
    { hw * 0.24, topY - hw * 0.06 },
    { hw * 0.72, topY + hw * 0.22 },
    { hw * 1.00, topY + hw * 0.90 },
    { hw * 1.04, -h * 0.32 },
    { hw * 0.94, 4 },
  }
  vg.setFillColor("#4c6e3b")
  vg.fillPolygon(bodyPts)
  -- Sunlit left highlight plane
  polygon({
    { -hw * 0.94, 4 },
    { -hw * 1.04, -h * 0.32 },
    { -hw * 1.00, topY + hw * 0.90 },
    { -hw * 0.72, topY + hw * 0.22 },
    { -hw * 0.24, topY - hw * 0.06 },
    { -hw * 0.14, 4 },
  }, "#6d8f4e")
  -- Shaded right flank
  polygon({
    { hw * 0.18, topY - hw * 0.04 },
    { hw * 0.72, topY + hw * 0.22 },
    { hw * 1.00, topY + hw * 0.90 },
    { hw * 1.04, -h * 0.32 },
    { hw * 0.94, 4 },
    { hw * 0.22, 4 },
  }, "#2e4728")
  -- Vertical rib highlights & creases
  line({ { -hw * 0.48, topY + hw * 0.26 }, { -hw * 0.52, 3 } }, "#8ead68", 1.15)
  line({ { -hw * 0.04, topY + hw * 0.08 }, { -hw * 0.04, 3 } }, "rgba(22,34,21,0.46)", 1.1)
  line({ { hw * 0.46, topY + hw * 0.26 }, { hw * 0.50, 3 } }, "rgba(22,34,21,0.48)", 1.1)
  -- Crisp dark ink contour
  vg.setStrokeColor(INK_COLOR)
  vg.setLineWidth(1.5)
  vg.beginPath()
  for i = 1, #bodyPts do
    if i == 1 then vg.moveTo(bodyPts[i][1], bodyPts[i][2]) else vg.lineTo(bodyPts[i][1], bodyPts[i][2]) end
  end
  vg.closePath()
  vg.stroke()

  -- Pale golden-cream protruding thorns along outer edges and ribs
  drawSpines({
    { -hw * 1.02, -h * 0.16, -4.1, -0.4 },
    { -hw * 1.04, -h * 0.42, -4.2, -0.8 },
    { -hw * 1.00, -h * 0.68, -3.9, -1.2 },
    { -hw * 0.78, topY + hw * 0.32, -3.4, -2.5 },
    { hw * 1.02, -h * 0.18, 4.1, -0.2 },
    { hw * 1.04, -h * 0.46, 4.3, -0.8 },
    { hw * 1.00, -h * 0.72, 3.9, -1.3 },
    { hw * 0.78, topY + hw * 0.32, 3.4, -2.5 },
    { -hw * 0.48, -h * 0.30, -2.6, -2.0 },
    { -hw * 0.46, -h * 0.60, -2.4, -2.2 },
    { hw * 0.46, -h * 0.36, 2.5, -1.9 },
    { hw * 0.46, -h * 0.66, 2.4, -2.1 },
    { 0, topY - 0.5, 0.2, -4.0 },
  })

  if v == 0 then
    drawDesertBloom(-dir * 1.5, topY - 0.8, 3.8)
  else
    -- Basal cactus pup on the opposite side of the arm
    drawBarrelGlobe(-dir * (hw * 1.25), -3.5, hw * 0.62, hw * 0.72, 6, false)
  end
end

local function drawBasaltPrism(cx, baseY, hw, h, slant, p)
  local topY = baseY - h
  local topOff = slant or 0
  local tx = cx + topOff
  local capH = hw * 0.42
  -- Left lit vertical face
  polygon({
    { cx - hw, baseY },
    { cx - hw * 0.22, baseY + hw * 0.22 },
    { tx - hw * 0.22, topY + capH * 0.55 },
    { tx - hw, topY - capH * 0.15 },
  }, p.stone, INK_COLOR, 1.35)
  -- Right shaded vertical face
  polygon({
    { cx - hw * 0.22, baseY + hw * 0.22 },
    { cx + hw, baseY },
    { tx + hw, topY - capH * 0.12 },
    { tx - hw * 0.22, topY + capH * 0.55 },
  }, p.shade, INK_COLOR, 1.35)
  -- Beveled hexagonal cap (cracked volcanic top)
  polygon({
    { tx - hw, topY - capH * 0.15 },
    { tx - hw * 0.34, topY - capH * 0.92 },
    { tx + hw * 0.42, topY - capH * 0.78 },
    { tx + hw, topY - capH * 0.12 },
    { tx + hw * 0.22, topY + capH * 0.48 },
    { tx - hw * 0.22, topY + capH * 0.55 },
  }, p.light, INK_COLOR, 1.35)
  -- Subtle lit left ridge & vertical stress crack
  line({
    { tx - hw * 0.85, topY - capH * 0.16 },
    { tx - hw * 0.26, topY - capH * 0.72 },
    { tx + hw * 0.36, topY - capH * 0.62 },
  }, "#cfc4ba", 1.0)
  line({
    { tx - hw * 0.22, topY + capH * 0.55 },
    { cx - hw * 0.22, baseY + hw * 0.18 },
  }, "rgba(22,20,24,0.42)", 1.0)
end

local function drawBasaltClusterArt(sz, seed, p)
  local flip = ((seed or 0.5) >= 0.5) and 1 or -1
  -- Compact ash collar at cluster base
  ellipse(0, 6, sz * 0.74, sz * 0.22, "rgba(22,18,20,0.34)")
  ellipse(-sz * 0.36, 7, 3.2, 1.4, "#594f4d")
  ellipse(sz * 0.38, 7, 2.8, 1.2, "#463d3d")
  -- 3-4 stepped hexagonal basalt prisms (back tallest -> flanking stepped -> front shard)
  drawBasaltPrism(-flip * sz * 0.36, 5, sz * 0.23, sz * 0.88, -flip * 2.5, p)
  drawBasaltPrism(flip * sz * 0.34, 4, sz * 0.24, sz * 0.72, flip * 2.2, p)
  drawBasaltPrism(flip * sz * 0.02, 6, sz * 0.28, sz * 1.18, flip * 1.0, p)
  if (seed or 0.5) > 0.38 then
    drawBasaltPrism(-flip * sz * 0.16, 8, sz * 0.19, sz * 0.52, -flip * 1.8, p)
  end
end

local function drawAshBrazierArt(seed, p)
  -- Ash bed & dark base ring
  ellipse(0, 7, 21, 7.5, "rgba(20,14,16,0.38)")
  -- Stepped volcanic stone pedestal
  polygon({
    { -17, 10 }, { -14, -4 }, { 14, -4 }, { 17, 10 }, { 0, 13 },
  }, p.shade, INK_COLOR, 1.4)
  polygon({
    { -17, 10 }, { -14, -4 }, { 0, -2 }, { 0, 13 },
  }, p.stone)
  -- Iron waist column
  polygon({
    { -9, -4 }, { -7, -14 }, { 7, -14 }, { 9, -4 },
  }, "#342a2e", INK_COLOR, 1.4)
  line({ { -4, -13 }, { -5, -5 } }, "#63514f", 1.0)
  -- Octagonal iron fire-bowl
  polygon({
    { -15, -18 }, { -18, -26 }, { -11, -33 }, { 11, -33 },
    { 18, -26 }, { 15, -18 }, { 7, -14 }, { -7, -14 },
  }, "#2e272b", INK_COLOR, 1.55)
  polygon({
    { -15, -18 }, { -18, -26 }, { -11, -33 }, { -1, -33 }, { -2, -14 }, { -7, -14 },
  }, "#4a3d3c")
  -- 3 weathered iron rib guards wrapping the bowl
  for i = -1, 1 do
    local rx = i * 9.5
    line({ { rx * 0.65, -14 }, { rx, -27 }, { rx * 0.92, -35 } }, "#191417", 3.0)
    line({ { rx * 0.65, -14 }, { rx, -27 }, { rx * 0.92, -35 } }, "#63514f", 1.3)
  end
  -- Contained bed of glowing coals & low ember tongues (no radial neon halo)
  vg.setFillColor("#3a0e07")
  vg.fillEllipse(0, -26, 13.5, 6.2, 0, 14)
  vg.setFillColor("#7a1c0a")
  vg.fillEllipse(0, -26, 11.2, 4.8, 0, 14)
  vg.setFillColor("#d35400")
  vg.fillEllipse(-1, -26.4, 8.2, 3.4, 0, 12)
  vg.setFillColor("#f39c12")
  vg.fillEllipse(-2, -26.8, 4.8, 2.1, -0.1, 10)
  vg.setFillColor("#ffeaa7")
  vg.fillCircle(-3, -27.2, 1.6, 8)
  vg.fillCircle(2.6, -26.2, 1.3, 8)
  -- Subtle angular flame wisps licking slightly above the coals
  local fFlip = ((seed or 0.5) >= 0.5) and 1 or -1
  polygon({
    { -6, -27 }, { -2 * fFlip, -39 }, { 1, -32 }, { 4 * fFlip, -42 }, { 6, -27 },
  }, "rgba(211,84,0,0.82)")
  polygon({
    { -3.5, -27 }, { -1 * fFlip, -35 }, { 1.5, -30 }, { 2.8 * fFlip, -36 }, { 3.5, -27 },
  }, "rgba(243,156,18,0.92)")
  polygon({
    { -1.8, -27 }, { 0, -32.5 }, { 1.8, -27 },
  }, "#ffeaa7")
  -- Top bowl rim stroke to seat flames cleanly inside
  vg.setStrokeColor(INK_COLOR)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(-17, -25); vg.lineTo(-10, -20); vg.lineTo(10, -20); vg.lineTo(17, -25)
  vg.stroke()
  line({ { -15, -24 }, { -9, -20.5 }, { 2, -20.5 } }, "#7d6864", 1.1)
end

local function drawCharredTreeArt(sz, seed, _p)
  local flip = ((seed or 0.5) >= 0.5) and 1 or -1
  local tw = 8.5 + math_max(0, sz - 42) * 0.08
  -- Ash mound + clutching charred roots
  ellipse(0, 4, tw * 1.9, 5.2, "rgba(22,18,20,0.34)")
  polygon({
    { -tw * 1.65, 5 }, { -tw * 0.72, -5 }, { tw * 0.72, -5 }, { tw * 1.60, 5 },
    { tw * 0.85, 8 }, { 0, 5 }, { -tw * 0.90, 8 },
  }, "#242020", INK_COLOR, 1.45)
  -- Twisted leafless blackened trunk & jagged splintered branches
  local trunkPts = {
    { -tw * 0.92, 4 },
    { -tw * 0.76, -sz * 0.34 },
    { -flip * sz * 0.14, -sz * 0.62 },
    { -flip * sz * 0.42, -sz * 0.94 },
    { -flip * sz * 0.36, -sz * 0.98 },
    { -flip * sz * 0.06, -sz * 0.76 },
    { flip * sz * 0.06, -sz * 1.18 },
    { flip * sz * 0.13, -sz * 1.12 },
    { flip * sz * 0.11, -sz * 0.72 },
    { flip * sz * 0.44, -sz * 0.92 },
    { flip * sz * 0.48, -sz * 0.84 },
    { flip * sz * 0.16, -sz * 0.56 },
    { tw * 0.72, -sz * 0.30 },
    { tw * 0.90, 4 },
  }
  polygon(trunkPts, "#322c2b", INK_COLOR, 1.55)
  -- Secondary splintered left/right twigs
  polygon({
    { -flip * sz * 0.16, -sz * 0.48 },
    { -flip * sz * 0.46, -sz * 0.58 },
    { -flip * sz * 0.44, -sz * 0.52 },
    { -flip * sz * 0.12, -sz * 0.40 },
  }, "#282322", INK_COLOR, 1.25)
  polygon({
    { flip * sz * 0.10, -sz * 0.90 },
    { flip * sz * 0.30, -sz * 1.06 },
    { flip * sz * 0.28, -sz * 1.00 },
    { flip * sz * 0.11, -sz * 0.82 },
  }, "#282322", INK_COLOR, 1.2)
  -- Shaded right plane & cool ash bark highlight on left edge
  polygon({
    { 1, 4 }, { tw * 0.20, -sz * 0.32 }, { flip * sz * 0.11, -sz * 0.72 },
    { tw * 0.70, -sz * 0.30 }, { tw * 0.88, 4 },
  }, "#221e1f")
  line({ { -tw * 0.56, 2 }, { -tw * 0.46, -sz * 0.32 }, { -flip * sz * 0.10, -sz * 0.60 } }, "#766a65", 1.2)
  line({ { -flip * sz * 0.06, -sz * 0.76 }, { flip * sz * 0.05, -sz * 1.12 } }, "#5d524e", 1.0)
  -- Faint dying ember seams inside bark crevices near root base
  line({ { -2, -2 }, { 1, -sz * 0.16 }, { -1.5, -sz * 0.28 } }, "#c24e1c", 1.3)
  line({ { -1.8, -4 }, { 0.8, -sz * 0.15 } }, "#f09c3b", 0.7)
  line({ { tw * 0.34, 1 }, { tw * 0.20, -sz * 0.12 } }, "#9e3b14", 1.0)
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
  elseif k == "cactus" then
    local sz = q(s.size or 42, 4)
    local v = s.variant or 0
    local flip = ((s.seed or 0.5) >= 0.5) and 1 or -1
    if v == 2 then
      local hw = math_floor(sz * 0.98) + 14
      local top = math_floor(sz * 1.05) + 14
      local bot = 18
      return theme .. ":cactus:2:" .. sz .. ":" .. flip, hw * 2, top + bot, hw, top
    else
      local hw = math_floor(sz * 0.78) + 16
      local top = math_floor(sz * 1.24) + 16
      local bot = 18
      return theme .. ":cactus:" .. v .. ":" .. sz .. ":" .. flip, hw * 2, top + bot, hw, top
    end
  elseif k == "basalt_cluster" then
    local sz = q(s.size or 36, 4)
    local sb = ((s.seed or 0.5) >= 0.5) and 1 or 0
    local hw = math_floor(sz * 0.92) + 12
    local top = math_floor(sz * 1.44) + 14
    return theme .. ":basalt:" .. sz .. ":" .. sb, hw * 2, top + 18, hw, top
  elseif k == "ash_brazier" then
    local sb = ((s.seed or 0.5) >= 0.5) and 1 or 0
    return theme .. ":brazier:" .. sb, 64, 72, 32, 50
  elseif k == "charred_tree" then
    local sz = q(s.size or 52, 4)
    local sb = ((s.seed or 0.5) >= 0.5) and 1 or 0
    local hw = math_floor(sz * 0.72) + 14
    local top = math_floor(sz * 1.32) + 14
    return theme .. ":ctree:" .. sz .. ":" .. sb, hw * 2, top + 18, hw, top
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
  elseif k == "cactus" then
    drawCactusArt(q(s.size or 42, 4), s.variant or 0, ((s.seed or 0.5) >= 0.5) and 1 or -1, p)
  elseif k == "basalt_cluster" then
    drawBasaltClusterArt(q(s.size or 36, 4), s.seed or 0.5, p)
  elseif k == "ash_brazier" then
    drawAshBrazierArt(s.seed or 0.5, p)
  elseif k == "charred_tree" then
    drawCharredTreeArt(q(s.size or 52, 4), s.seed or 0.5, p)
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
  local dpi = graphicsQuality.isLowQuality() and 1 or SPRITE_DPI
  local canvas = love.graphics.newCanvas(cw, ch, { msaa = 0, dpiscale = dpi })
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
  local cacheLim = graphicsQuality.isLowQuality() and 80 or CACHE_LIMIT
  if #spriteEntries >= cacheLim then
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
function M.getCachedSprite(s, theme)
  if not s then return nil end
  return getSprite(s, theme, true)
end

function M.getFadeAlpha(s)
  return (s and fadeMap[s.id]) or 1.0
end

function M.drawGroundShadows(theme, cam, alphaMul)
  if not graphicsQuality.isStructureShadowsEnabled() then return end
  if graphicsQuality.getShadowMode() == "silhouette" and worldPipeline.hasGroundShadowsPass() then return end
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
    elseif k == "cactus" then
      if s.variant == 2 then
        sx, sy, rx, ry = s.x + 4, s.y + 5, (s.size or 28) * 0.72, (s.size or 28) * 0.26
      else
        sx, sy, rx, ry = s.x + (s.size or 44) * 0.18, s.y + 5, (s.size or 44) * 0.44, (s.size or 44) * 0.16
      end
    elseif k == "basalt_cluster" then
      local sz = s.size or 36
      sx, sy, rx, ry = s.x + sz * 0.16, s.y + 8, sz * 0.74, sz * 0.24
    elseif k == "ash_brazier" then
      sx, sy, rx, ry = s.x + 5, s.y + 11, 21, 7.5
    elseif k == "charred_tree" then
      local sz = s.size or 52
      sx, sy, rx, ry = s.x + sz * 0.18, s.y + 5, sz * 0.52, sz * 0.18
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
  love.graphics.setColor(1, 1, 1, 1)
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
    -- Foot hitbox (green filled + line; crimson-orange + outer trigger ring for hazards)
    if s.foot then
      local f = s.foot
      local isHaz = not not s.isHazard
      if isHaz then
        lg.setColor(1.0, 0.30, 0.22, 0.26)
      else
        lg.setColor(0.18, 0.95, 0.42, 0.22)
      end
      if f.shape == "circle" then
        lg.circle("fill", f.x, f.y, f.r)
        if isHaz then
          lg.setColor(1.0, 0.30, 0.22, 0.95)
          lg.setLineWidth(1.6)
          lg.circle("line", f.x, f.y, f.r)
          lg.setColor(1.0, 0.75, 0.30, 0.65)
          lg.setLineWidth(1.1)
          lg.circle("line", f.x, f.y, f.r + 2.5)
        else
          lg.setColor(0.18, 0.95, 0.42, 0.95)
          lg.setLineWidth(1.6)
          lg.circle("line", f.x, f.y, f.r)
        end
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
