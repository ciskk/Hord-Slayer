-- Shared deterministic Canvas ornaments for the five hero skins.
local vg = require("src.render.vg")

local math_sin = math.sin
local math_cos = math.cos

local M = {}

local paletteCache = {}
local gradPool = {}
local gradPoolIdx = 0
local GRAD_POOL_SIZE = 32
for i = 1, GRAD_POOL_SIZE do
  gradPool[i] = {
    type = 1, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 0,
    stopCount = 0, stops = nil, colors = nil, stopsId = 0,
  }
end

function M.skinGradient(x, y, width, height, dark, mid, light)
  local dk = dark or "#000000"
  local md = mid or "#ffffff"
  local lt = light or "#ffffff"
  local t1 = paletteCache[dk]
  if not t1 then
    t1 = {}
    paletteCache[dk] = t1
  end
  local t2 = t1[md]
  if not t2 then
    t2 = {}
    t1[md] = t2
  end
  local compiled = t2[lt]
  if not compiled then
    compiled = vg.compileStops({
      { 0.0, dk },
      { 0.42, md },
      { 0.62, lt },
      { 1.0, md }
    })
    t2[lt] = compiled
  end
  gradPoolIdx = (gradPoolIdx % GRAD_POOL_SIZE) + 1
  local g = gradPool[gradPoolIdx]
  g.x0, g.y0 = x, y
  g.x1, g.y1 = x + width, y + height
  g.stopCount = compiled.stopCount
  g.stops = compiled.stops
  g.colors = compiled.colors
  g.stopsId = compiled.stopsId
  return g
end

function M.skinPolygon(points, fill, edge, width)
  vg.push()
  if type(fill) == "table" and fill.type then
    vg.setFillGradient(fill)
  else
    vg.setFillColor(fill)
  end
  vg.beginPath()
  vg.moveTo(points[1][1], points[1][2])
  for i = 2, #points do
    vg.lineTo(points[i][1], points[i][2])
  end
  vg.closePath()
  vg.fill()
  if edge then
    vg.setStrokeColor(edge)
    vg.setLineWidth(width or 0.5)
    vg.stroke()
  end
  vg.pop()
end

function M.skinLine(points, color, width)
  vg.push()
  vg.setStrokeColor(color)
  vg.setLineWidth(width or 0.45)
  vg.setLineJoin("round")
  vg.setLineCap("round")
  vg.beginPath()
  vg.moveTo(points[1][1], points[1][2])
  for i = 2, #points do
    vg.lineTo(points[i][1], points[i][2])
  end
  vg.stroke()
  vg.pop()
end

function M.skinGem(x, y, radius, dark, light, metal)
  M.skinPolygon({
    { x, y - radius },
    { x + radius * 0.8, y },
    { x, y + radius },
    { x - radius * 0.8, y }
  }, dark, metal, 0.5)
  M.skinPolygon({
    { x, y - radius * 0.68 },
    { x + radius * 0.55, y },
    { x, y + radius * 0.2 }
  }, light)
  M.skinPolygon({
    { x, y - radius * 0.68 },
    { x, y + radius * 0.2 },
    { x - radius * 0.55, y }
  }, "#ffffff88")
end

function M.skinSprig(x, y, length, angle, color, detailed)
  vg.push()
  vg.translate(x, y)
  vg.rotate(angle)
  M.skinLine({ { 0, 0 }, { 0.3, -length * 0.45 }, { 0, -length } }, color, detailed and 0.32 or 0.5)
  local count = detailed and 4 or 2
  for i = 1, count do
    local py = -length * i / (count + 1)
    for _, side in ipairs({ -1, 1 }) do
      M.skinPolygon({
        { 0.15, py + 0.7 },
        { side * 1.3, py - 0.6 },
        { side * 0.7, py - 1.1 },
        { 0, py }
      }, color)
    end
  end
  vg.pop()
end

return M
