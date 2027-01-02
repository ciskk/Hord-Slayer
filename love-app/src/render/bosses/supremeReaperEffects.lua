-- love-app/src/render/bosses/supremeReaperEffects.lua
-- 1:1 GPU vector port of Thanatos's ranged attacks & sub-mechanics:
--   rangedEffects.js (371L)
--   render.js sub-mechanics: lines 668-694, 2218-3191, 3398-3512

local vg = require("src.render.vg")
local theme = require("src.ui.theme")

local M = {}

local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_floor = math.floor
local math_sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

local function clamp01(v)
  if v < 0 then return 0 elseif v > 1 then return 1 end
  return v
end

-- Reusable dashes
local D_3_10 = { 3, 10 }
local D_4_14 = { 4, 14 }
local D_4_4 = { 4, 4 }
local D_5_5 = { 5, 5 }
local D_5_8 = { 5, 8 }
local D_6_4 = { 6, 4 }
local D_6_6 = { 6, 6 }
local D_6_10 = { 6, 10 }
local D_8_6 = { 8, 6 }
local D_8_8 = { 8, 8 }
local D_10_6 = { 10, 6 }

-- Pre-compiled static gradients
local G = {
  effigyMetal = vg.compileStops({
    { 0, "#73518e" }, { 0.4, "#241a3e" }, { 0.5, "#e7dafa" }, { 0.6, "#493260" }, { 1, "#b593d2" },
  }),
  bellHalo = vg.compileStops({
    { 0, "rgba(255, 234, 167, 0.55)" },
    { 0.5, "rgba(241, 196, 15, 0.25)" },
    { 1, "rgba(241, 196, 15, 0)" },
  }),
  shardAura = vg.compileStops({
    { 0, "#ffffff" },
    { 0.35, "#81ecec" },
    { 0.75, "rgba(0, 206, 201, 0.45)" },
    { 1, "rgba(0, 206, 201, 0)" },
  }),
  wellPool = vg.compileStops({
    { 0, "rgba(0, 206, 201, 0.40)" },
    { 0.65, "rgba(5, 20, 28, 0.60)" },
    { 1, "rgba(2, 6, 12, 0)" },
  }),
  wellPoolP2 = vg.compileStops({
    { 0, "rgba(196, 36, 56, 0.42)" },
    { 0.65, "rgba(28, 6, 12, 0.62)" },
    { 1, "rgba(6, 2, 4, 0)" },
  }),
  wellPoolP3 = vg.compileStops({
    { 0, "rgba(217, 168, 76, 0.42)" },
    { 0.65, "rgba(42, 10, 16, 0.64)" },
    { 1, "rgba(8, 2, 4, 0)" },
  }),
  wallDanger = vg.compileStops({
    { 0, "rgba(10, 0, 8, 0)" },
    { 0.25, "rgba(180, 20, 40, 0.70)" },
    { 0.65, "rgba(255, 71, 87, 0.92)" },
    { 0.95, "rgba(255, 255, 255, 0.95)" },
    { 1, "rgba(255, 71, 87, 0)" },
  }),
  wallSafe = vg.compileStops({
    { 0, "rgba(46, 204, 113, 0)" },
    { 0.2, "rgba(46, 204, 113, 0.18)" },
    { 0.5, "rgba(129, 236, 236, 0.32)" },
    { 0.8, "rgba(46, 204, 113, 0.18)" },
    { 1, "rgba(46, 204, 113, 0)" },
  }),
  shadowBody = vg.compileStops({
    { 0, "rgba(142, 68, 173, 0.65)" },
    { 0.6, "rgba(44, 12, 54, 0.40)" },
    { 1, "rgba(0, 0, 0, 0)" },
  }),
}

-- Reusable descriptors (zero GC)
local descLin = vg.linearGradientCompiled(0, 0, 1, 0, G.effigyMetal)
local descRad = vg.radialGradientCompiled(0, 0, 0, 0, 0, 1, G.bellHalo)

-- Dynamic-alpha descriptors (stopsId = nil guarantees shader re-upload when alphas vary per frame)
local dynGlowRad = vg.radialGradient(0, 0, 0, 0, 0, 1, { { 0, "#ffffff" }, { 1, "rgba(255, 255, 255, 0)" } })
dynGlowRad.stopsId = nil

local dynTrailLin = vg.linearGradient(-80, 0, 12, 0, {
  { 0, "rgba(0, 255, 255, 0)" },
  { 0.75, "rgba(0, 255, 255, 0.53)" },
  { 1, "#f4fff2" },
})
dynTrailLin.stopsId = nil

local dynMiasmaRad = vg.radialGradient(0, 0, 4, 0, 0, 44, {
  { 0, "rgba(0, 206, 201, 0.45)" },
  { 0.5, "rgba(6, 32, 40, 0.35)" },
  { 1, "rgba(0, 0, 0, 0)" },
})
dynMiasmaRad.stopsId = nil

local dynShadowTrailRad = vg.radialGradient(0, 0, 2, 0, 0, 16, {
  { 0, "rgba(255, 255, 255, 0.75)" },
  { 0.35, "rgba(142, 68, 173, 0.65)" },
  { 0.75, "rgba(108, 92, 231, 0.35)" },
  { 1, "rgba(142, 68, 173, 0)" },
})
dynShadowTrailRad.stopsId = nil

local function useLin(x0, y0, x1, y1, c)
  descLin.x0, descLin.y0, descLin.x1, descLin.y1 = x0, y0, x1, y1
  descLin.stopCount, descLin.stops, descLin.colors, descLin.stopsId = c.stopCount, c.stops, c.colors, c.stopsId
  vg.setFillGradient(descLin)
end

local function useRad(x0, y0, r0, x1, y1, r1, c)
  descRad.x0, descRad.y0, descRad.r0 = x0, y0, math_max(0, r0 or 0)
  descRad.x1, descRad.y1, descRad.r1 = x1, y1, math_max(0.001, r1 or 0.001)
  descRad.stopCount, descRad.stops, descRad.colors, descRad.stopsId = c.stopCount, c.stops, c.colors, c.stopsId
  vg.setFillGradient(descRad)
end

local function drawGlow(x, y, radius, colorHex, alpha)
  local r, g, b = vg.hex(colorHex)
  vg.push()
  vg.mulAlpha(alpha)
  dynGlowRad.x0, dynGlowRad.y0, dynGlowRad.r0 = x, y, 0
  dynGlowRad.x1, dynGlowRad.y1, dynGlowRad.r1 = x, y, math_max(0.001, radius)
  dynGlowRad.colors[1][1], dynGlowRad.colors[1][2], dynGlowRad.colors[1][3], dynGlowRad.colors[1][4] = r, g, b, 1
  for i = 2, 8 do
    dynGlowRad.colors[i][1], dynGlowRad.colors[i][2], dynGlowRad.colors[i][3], dynGlowRad.colors[i][4] = r, g, b, 0
  end
  vg.setFillGradient(dynGlowRad)
  vg.fillCircle(x, y, radius, 20)
  vg.setFillGradient(nil)
  vg.pop()
end

-- =========================================================================
-- RANGED ATTACKS (rangedEffects.js)
-- =========================================================================
local function drawRune(x, y, size, variant)
  vg.beginPath()
  vg.moveTo(x, y - size); vg.lineTo(x, y + size)
  vg.moveTo(x - size * 0.65, y); vg.lineTo(x, y - size * 0.6); vg.lineTo(x + size * 0.65, y)
  if variant % 2 == 0 then
    vg.moveTo(x - size * 0.5, y + size * 0.4); vg.lineTo(x + size * 0.5, y + size * 0.4)
  else
    vg.moveTo(x - size * 0.6, y + size * 0.7); vg.lineTo(x + size * 0.6, y - size * 0.7)
  end
  vg.stroke()
end

local function drawSeal(radius, time, color, progress, count)
  count = count or 12
  progress = progress or 1
  vg.push()
  vg.setStrokeColor(color)
  vg.setLineWidth(1)
  vg.strokeCircle(0, 0, radius, 32)
  vg.strokeCircle(0, 0, radius * 0.79, 28)
  vg.rotate(time * 0.006)
  local p = clamp01(progress)
  if p > 0.005 then
    vg.setStrokeColor("#fff2d6")
    vg.setLineWidth(2)
    vg.beginPath()
    vg.arc(0, 0, radius * 1.06, -PI * 0.5, -PI * 0.5 + TAU * p, false, 32)
    vg.stroke()
  end
  vg.setStrokeColor(color)
  vg.setLineWidth(1.2)
  for i = 0, count - 1 do
    vg.push()
    vg.rotate(i * TAU / count)
    drawRune(0, -radius * 0.9, 3.6, i)
    vg.beginPath()
    vg.moveTo(0, -radius * 1.09); vg.lineTo(0, -radius * 1.17)
    vg.stroke()
    vg.pop()
  end
  vg.rotate(-time * 0.014)
  vg.beginPath()
  for i = 0, 6 do
    local a = i * TAU / 6
    local x, y = math_cos(a) * radius * 0.66, math_sin(a) * radius * 0.66
    if i == 0 then vg.moveTo(x, y) else vg.lineTo(x, y) end
  end
  vg.stroke()
  vg.pop()
end

local function drawSkull(size, color, time)
  vg.push()
  vg.scale(size / 10, size / 10)
  vg.setFillColor(color)
  vg.beginPath()
  vg.moveTo(-8, 1); vg.bezierCurveTo(-13, -15, 13, -15, 8, 1)
  vg.lineTo(5, 5); vg.lineTo(4, 11); vg.lineTo(-4, 11); vg.lineTo(-5, 5); vg.closePath()
  vg.fill()
  vg.setFillColor("#151022")
  vg.fillEllipse(-4.5, -1.5, 2.7, 3.4, -0.28, 12)
  vg.fillEllipse(4.5, -1.5, 2.7, 3.4, 0.28, 12)
  vg.beginPath()
  vg.moveTo(0, 1); vg.lineTo(-1.8, 5); vg.lineTo(1.8, 5); vg.closePath()
  vg.fill()
  vg.setStrokeColor("#382e43")
  vg.setLineWidth(0.8)
  vg.beginPath()
  for i = -2, 2, 2 do
    vg.moveTo(i, 7); vg.lineTo(i, 11)
  end
  vg.stroke()
  local er = 0.7 + math_sin(time * 0.1) * 0.2
  vg.setFillColor("#ffffff")
  vg.fillCircle(-4.5, -1.5, er, 8)
  vg.fillCircle(4.5, -1.5, er, 8)
  vg.pop()
end

local function drawLance(radius, color, time, warning)
  local tail = warning and 36 or 80
  local r, g, b = vg.hex(color)
  dynTrailLin.x0, dynTrailLin.y0, dynTrailLin.x1, dynTrailLin.y1 = -tail, 0, 12, 0
  dynTrailLin.stops[1], dynTrailLin.stops[2], dynTrailLin.stops[3] = 0, 0.75, 1
  dynTrailLin.colors[1][1], dynTrailLin.colors[1][2], dynTrailLin.colors[1][3], dynTrailLin.colors[1][4] = r, g, b, 0
  dynTrailLin.colors[2][1], dynTrailLin.colors[2][2], dynTrailLin.colors[2][3], dynTrailLin.colors[2][4] = r, g, b, 0x88 / 255
  dynTrailLin.colors[3][1], dynTrailLin.colors[3][2], dynTrailLin.colors[3][3], dynTrailLin.colors[3][4] = 0xf4 / 255, 1, 0xf2 / 255, 1
  vg.setFillGradient(dynTrailLin)
  for side = -1, 1, 2 do
    vg.beginPath()
    vg.moveTo(9, 0)
    vg.bezierCurveTo(-24, side * 16, -tail * 0.7, side * (7 + math_sin(time * 0.2) * 5), -tail, side * 3)
    vg.bezierCurveTo(-tail * 0.6, side * 2, -20, side * 4, 9, 0)
    vg.closePath()
    vg.fill()
  end
  vg.setFillGradient(nil)

  drawGlow(0, 0, 28, color, 0.35)
  vg.setFillColor("#192e36")
  vg.setStrokeColor(color)
  vg.setLineWidth(1)
  vg.beginPath()
  vg.moveTo(20, 0); vg.lineTo(-2, -radius)
  vg.lineTo(-13, -radius * 0.45); vg.lineTo(-8, 0); vg.lineTo(-13, radius * 0.45)
  vg.lineTo(-2, radius); vg.closePath()
  vg.fill(); vg.stroke()

  vg.setFillColor("#effff5")
  vg.beginPath()
  vg.moveTo(20, 0); vg.lineTo(-2, -radius); vg.lineTo(-6, 0); vg.closePath()
  vg.fill()

  vg.setStrokeColor(color); vg.setLineWidth(2.5)
  vg.beginPath(); vg.moveTo(-7, 0); vg.lineTo(-36, 0); vg.stroke()
  vg.setStrokeColor("#fff1ce"); vg.setLineWidth(1)
  for x = -15, -33, -8 do
    vg.strokeEllipse(x, 0, 2, 4, 0, 12)
  end
  for i = 0, 4 do
    local p = (time * 0.025 + i / 5) % 1
    vg.push()
    vg.mulAlpha((1 - p) * 0.65)
    vg.setFillColor(color)
    vg.fillCircle(-18 - p * tail, math_sin(time * 0.1 + i * 2) * (3 + p * 12), 1 + (1 - p), 8)
    vg.pop()
  end
end

local function drawLances(a, time)
  local warning = a.elapsed < 0
  local charge = clamp01(1 + a.elapsed / math_max(1, a.warning))
  vg.push()
  vg.translate(a.x, a.y)
  vg.mulAlpha(warning and (0.3 + charge * 0.4) or math_max(0, 0.7 - a.elapsed / 90))
  drawSeal(82, time, a.color, charge, 12)
  vg.pop()

  for i = 1, #(a.lines or {}) do
    local line = a.lines[i]
    vg.push()
    vg.translate(line.x, line.y)
    vg.rotate(line.angle)
    if warning then
      vg.push()
      vg.setFillColor(a.color)
      vg.mulAlpha(0.045 + charge * 0.035)
      vg.fillRect(38, -line.width * 0.5, line.length - 38, line.width)
      vg.pop()

      vg.push()
      vg.mulAlpha(0.32 + charge * 0.32)
      vg.setStrokeColor(a.color)
      vg.setLineWidth(1)
      vg.setLineDash(D_3_10)
      vg.setLineDashOffset(-time * 0.4)
      for side = -1, 1, 2 do
        vg.beginPath()
        vg.moveTo(38, side * line.width * 0.5); vg.lineTo(line.length, side * line.width * 0.5)
        vg.stroke()
      end
      vg.setLineDash(nil)
      vg.setLineDashOffset(0)
      vg.pop()

      for k = 0, 10 do
        local x = 120 + k * 86
        vg.push()
        vg.mulAlpha(0.2 + 0.35 * (0.5 + 0.5 * math_sin(k * 0.7 - time * 0.1)))
        vg.setStrokeColor(a.color)
        vg.setLineWidth(1)
        drawRune(x, 0, 5, k)
        vg.beginPath()
        vg.moveTo(x + 17, -4); vg.lineTo(x + 23, 0); vg.lineTo(x + 17, 4)
        vg.stroke()
        vg.pop()
      end
    end
    vg.translate(38, 0)
    vg.scale(0.38, 1)
    vg.mulAlpha(warning and 0.75 or clamp01(1 - a.elapsed / 105))
    drawSeal(22 + charge * 7, -time * 2, a.color, charge, 8)
    vg.pop()
  end

  local bolts = a.bolts or {}
  for i = 1, #bolts do
    local b = bolts[i]
    if not b.hit and not (warning and (b.delay or 0) > 0 or (not warning and a.elapsed < (b.delay or 0))) then
      local d = b.start + (warning and 0 or (a.elapsed - (b.delay or 0)) * b.speed)
      if d <= b.range then
        vg.push()
        vg.translate((b.ox or a.x) + math_cos(b.angle) * d, (b.oy or a.y) + math_sin(b.angle) * d)
        vg.rotate(b.angle)
        vg.mulAlpha(warning and (0.45 + charge * 0.5) or 1)
        drawLance(b.radius, a.color, time + (i - 1) * 4, warning)
        vg.pop()
      end
    end
  end
end

local function drawExecutionBlade(width, color, charge, time)
  vg.push()
  vg.translate(0, -12 - (1 - charge) * 42)
  drawGlow(0, 0, 38, color, 0.35)
  vg.setFillColor("#211b36")
  vg.setStrokeColor(color)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(-width, -27); vg.lineTo(width, -27)
  vg.lineTo(width * 0.75, 8); vg.lineTo(0, 25); vg.lineTo(-width * 0.75, 8); vg.closePath()
  vg.fill(); vg.stroke()
  vg.setFillColor("#eae0f4")
  vg.beginPath()
  vg.moveTo(-width * 0.75, 8); vg.lineTo(0, 25); vg.lineTo(width * 0.75, 8); vg.lineTo(0, 16); vg.closePath()
  vg.fill()
  vg.setStrokeColor("#fff0cc"); vg.setLineWidth(1.2)
  drawRune(0, -10, 8, 1)
  vg.setStrokeColor("#9383a7"); vg.setLineWidth(1)
  for side = -1, 1, 2 do
    for j = 0, 4 do
      vg.strokeEllipse(side * width * 0.7 + math_sin(time * 0.06 + j) * 1.5, -33 - j * 7, 2.5, 4, 0, 10)
    end
  end
  vg.pop()
end

local function drawJudgmentEffigy(a, charge, time)
  local age = (a.elapsed < 22) and a.elapsed or (a.elapsed - 22)
  local firing = (age >= 0 and age < 12)
  local alpha = (a.elapsed < 0) and (0.22 + charge * 0.35) or (firing and (0.95 - age * 0.035) or 0.15)
  vg.push()
  vg.mulAlpha(alpha)
  vg.translate(0, firing and 6 or (-26 - (1 - charge) * 75))
  drawGlow(0, -60, 72, a.color, firing and 0.5 or 0.25)

  useLin(-29, 0, 29, 0, G.effigyMetal)
  vg.setStrokeColor(a.color)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(0, 0); vg.lineTo(-27, -46); vg.lineTo(-20, -101)
  vg.lineTo(0, -119); vg.lineTo(20, -101); vg.lineTo(27, -46); vg.closePath()
  vg.fill(); vg.setFillGradient(nil); vg.stroke()

  vg.setFillColor("#f6edff")
  vg.beginPath()
  vg.moveTo(0, 0); vg.lineTo(-27, -46); vg.lineTo(-20, -42)
  vg.lineTo(0, -9); vg.lineTo(20, -42); vg.lineTo(27, -46); vg.closePath()
  vg.fill()

  for side = -1, 1, 2 do
    vg.push()
    vg.scale(side, 1)
    vg.setFillColor("#342546")
    vg.setStrokeColor(a.color)
    vg.setLineWidth(1.2)
    vg.beginPath()
    vg.moveTo(14, -89); vg.lineTo(42, -113); vg.lineTo(36, -81)
    vg.lineTo(55, -91); vg.lineTo(35, -62); vg.lineTo(20, -73); vg.closePath()
    vg.fill(); vg.stroke()
    vg.setStrokeColor("#dcc5ec"); vg.setLineWidth(1)
    vg.beginPath(); vg.moveTo(20, -86); vg.lineTo(36, -100); vg.lineTo(31, -79); vg.stroke()
    vg.setStrokeColor("#9981b1")
    for j = 0, 6 do
      vg.strokeEllipse(20 + math_sin(j * 0.6 + time * 0.025) * 3, -115 - j * 8, 3, 5, 0, 10)
    end
    vg.pop()
  end

  vg.push()
  vg.translate(0, -86)
  drawSkull(13, "#f5e5ff", time)
  vg.pop()

  vg.setStrokeColor(a.color); vg.setLineWidth(1.5)
  drawRune(0, -44, 9, 1)
  vg.pop()

  if firing then
    vg.push()
    vg.mulAlpha((1 - age / 12) * 0.8)
    vg.setStrokeColor(a.color)
    vg.setLineWidth(1.6)
    for i = 0, 3 do
      local rx, ry = 28 + age * 3, 13 + age * 1.4
      local a0 = i * PI * 0.5 + 0.15
      local a1 = i * PI * 0.5 + 0.85
      vg.beginPath()
      for s = 0, 8 do
        local ang = a0 + (a1 - a0) * (s / 8)
        local px, py = math_cos(ang) * rx, math_sin(ang) * ry
        if s == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
      end
      vg.stroke()
    end
    vg.pop()
  end
end

local function drawCenteredLabel(text, x, y, r, g, b, a)
  local sx, sy = vg.transformPoint(x, y)
  local prevFont = love.graphics.getFont()
  local prevShader = love.graphics.getShader()
  local pr, pg, pb, pa = love.graphics.getColor()
  local f = theme.font("cinzel", 17, 700)
  love.graphics.setShader()
  love.graphics.setFont(f)
  love.graphics.setColor(r, g, b, a)
  local tw = f:getWidth(text)
  local th = f:getHeight()
  love.graphics.print(text, sx - tw * 0.5, sy - th * 0.5)
  love.graphics.setFont(prevFont)
  love.graphics.setShader(prevShader)
  love.graphics.setColor(pr, pg, pb, pa)
end

local function drawCross(a, time)
  local charge = clamp01(1 + a.elapsed / math_max(1, a.warning))
  local first = a.lines and a.lines[1]
  if not first then return end
  local cx = first.x + math_cos(first.angle) * first.length * 0.5
  local cy = first.y + math_sin(first.angle) * first.length * 0.5

  vg.push()
  vg.translate(cx, cy)
  vg.mulAlpha((a.elapsed < 34) and 0.7 or (clamp01((a.duration - a.elapsed) / 14) * 0.5))
  drawGlow(0, 0, 105, a.color, 0.18)
  drawSeal(65, time, a.color, charge, 16)
  vg.setStrokeColor("#9177a9"); vg.setLineWidth(1)
  vg.strokeCircle(0, 0, 79, 36)
  drawSkull(17, "#ece0f5", time)
  vg.pop()

  for index = 1, #a.lines do
    local line = a.lines[index]
    local age = a.elapsed - (line.delay or 0)
    if age < 26 then
      local firing = (age >= 0 and age < 12)
      local after = (age >= 12)
      local fade = after and ((26 - age) / 14) or 1
      vg.push()
      vg.translate(line.x, line.y)
      vg.rotate(line.angle)

      vg.push()
      vg.mulAlpha((firing and 0.95 or (after and 0.18 or 0.55)) * fade)
      vg.setStrokeColor(a.color)
      vg.setLineWidth(firing and 1.6 or 1)
      local hw = line.width * 0.5
      for side = -1, 1, 2 do
        vg.beginPath()
        vg.moveTo(0, side * hw); vg.lineTo(line.length, side * hw)
        vg.stroke()
        vg.beginPath()
        vg.arc((side < 0) and 0 or line.length, 0, hw,
          (side < 0) and (PI * 0.5) or (-PI * 0.5),
          (side < 0) and (PI * 1.5) or (PI * 0.5), false, 16)
        vg.stroke()
      end
      vg.pop()

      if not firing and not after then
        vg.push()
        vg.setFillColor("#4c345e")
        vg.mulAlpha(0.15 + charge * 0.1)
        vg.fillRect(0, -hw, line.length, line.width)
        vg.pop()

        vg.push()
        vg.mulAlpha(0.65)
        vg.setStrokeColor(a.color)
        vg.setLineWidth(1.2)
        for j = 0, 26 do
          local x = 12 + j * 32
          local y = math_sin(j * 0.8 + time * 0.045) * (1 - charge * 0.6) * 7
          vg.strokeEllipse(x, y, 13, 4, math_sin(j) * 0.3, 14)
          if j % 3 == 0 then drawRune(x, -hw - 8, 4, j) end
        end
        vg.pop()

        for ex = 1, 2 do
          local bx = (ex == 1) and 28 or (line.length - 28)
          vg.push()
          vg.translate(bx, 0)
          vg.rotate(-line.angle)
          drawExecutionBlade(16, a.color, charge, time)
          vg.pop()
        end

        -- Roman numeral badge 'I' or 'II'
        vg.push()
        vg.translate(line.length * 0.5 + 88, 0)
        vg.rotate(-line.angle)
        vg.setFillColor("#120e20")
        vg.fillCircle(0, 0, 16, 20)
        vg.setStrokeColor(a.color)
        vg.setLineWidth(1.5)
        vg.strokeCircle(0, 0, 16, 20)
        drawCenteredLabel((index == 1) and "I" or "II", 0, 1, 1, 1, 1, vg.getAlpha())
        vg.pop()
      else
        vg.push()
        vg.mulAlpha(fade)
        vg.setFillColor("#100b1d")
        vg.beginPath()
        vg.moveTo(0, 0)
        for j = 0, 40 do
          vg.lineTo(j * line.length / 40, -line.width * (0.22 + 0.23 * math_abs(math_sin(j * 2.7))))
        end
        for j = 40, 0, -1 do
          vg.lineTo(j * line.length / 40, line.width * (0.22 + 0.23 * math_abs(math_cos(j * 2.3))))
        end
        vg.closePath()
        vg.fill()
        vg.setStrokeColor(after and "#694e81" or a.color)
        vg.setLineWidth(firing and 3 or 1)
        vg.stroke()

        vg.setStrokeColor(firing and "#ffffff" or "#745d8a")
        vg.setLineWidth(firing and 3.5 or 1)
        vg.beginPath()
        vg.moveTo(0, 0)
        for j = 1, 48 do
          vg.lineTo(j * line.length / 48, math_sin(j * 2.1 + time * 0.25) * line.width * 0.2)
        end
        vg.stroke()

        if firing then
          for j = 0, 17 do
            local x = j * line.length / 18 + 12
            drawGlow(x, 0, line.width, a.color, 0.18)
            local h = (5 + (j % 4) * 3) * math_sin((age + 1) / 13 * PI)
            vg.setFillColor("#f5e0ff")
            vg.beginPath()
            vg.moveTo(x, 4); vg.lineTo(x - 4, -h); vg.lineTo(x + 3, -h * 0.5); vg.closePath()
            vg.fill()
          end
        end
        vg.pop()
      end

      vg.pop()
    end
  end

  vg.push()
  vg.translate(cx, cy)
  drawJudgmentEffigy(a, charge, time)
  vg.pop()
end

local function drawSoul(b, color, time, warning)
  local length = warning and 26 or 58
  local r, g, bl = vg.hex(color)
  dynTrailLin.x0, dynTrailLin.y0, dynTrailLin.x1, dynTrailLin.y1 = -length, 0, 6, 0
  dynTrailLin.stops[1], dynTrailLin.stops[2], dynTrailLin.stops[3] = 0, 0.65, 1
  dynTrailLin.colors[1][1], dynTrailLin.colors[1][2], dynTrailLin.colors[1][3], dynTrailLin.colors[1][4] = r, g, bl, 0
  dynTrailLin.colors[2][1], dynTrailLin.colors[2][2], dynTrailLin.colors[2][3], dynTrailLin.colors[2][4] = r, g, bl, 0x88 / 255
  dynTrailLin.colors[3][1], dynTrailLin.colors[3][2], dynTrailLin.colors[3][3], dynTrailLin.colors[3][4] = 1, 0xf2 / 255, 0xd0 / 255, 1
  vg.setFillGradient(dynTrailLin)
  for side = -1, 1, 2 do
    vg.beginPath()
    vg.moveTo(3, side * 7)
    vg.bezierCurveTo(-20, side * 20, -30, math_sin(time * 0.13) * 10, -length, side * 14)
    vg.bezierCurveTo(-30, side * 3, -15, -side * 4, 3, -side * 2)
    vg.closePath()
    vg.fill()
  end
  vg.setFillGradient(nil)

  drawGlow(0, 0, b.radius * 2.4, color, 0.35)
  vg.push()
  vg.rotate(PI * 0.5)
  drawSkull(b.radius * 0.8, "#fff1ce", time)
  vg.pop()

  vg.setStrokeColor(color)
  vg.setLineWidth(1)
  for side = -1, 1, 2 do
    vg.beginPath()
    vg.moveTo(-3, side * 6); vg.quadraticCurveTo(-14, side * 17, -24, side * 10)
    vg.stroke()
    vg.beginPath()
    for f = 0, 2 do
      vg.moveTo(-24, side * 10); vg.lineTo(-29 - f * 2, side * (8 + f * 3))
    end
    vg.stroke()
  end
end

local function drawChoir(a, time)
  local warning = a.elapsed < 0
  local charge = clamp01(1 + a.elapsed / math_max(1, a.warning))
  local gapHalf = PI / 12 -- 30 degrees total safe corridor
  local gap = a.gap or 0
  local bolts = a.bolts or {}

  vg.push()
  vg.translate(a.x, a.y)
  if warning then
    for layer = 0, 2 do
      local r = 72 + layer * 18
      vg.push()
      vg.mulAlpha(0.3 + charge * 0.4)
      vg.setStrokeColor(a.color)
      vg.setLineWidth((layer == 1) and 2 or 1)
      vg.beginPath()
      vg.arc(0, 0, r, gap + gapHalf, gap + TAU - gapHalf, false, 36)
      vg.stroke()
      for i = 0, 21 do
        local ang = gap + gapHalf + 0.08 + i * (TAU - 2 * gapHalf - 0.16) / 21
        vg.push()
        vg.rotate(ang)
        vg.translate(r, 0)
        vg.rotate(PI * 0.5)
        if layer == 2 then drawRune(0, 0, 4, i)
        else
          vg.beginPath(); vg.moveTo(-2, -3); vg.lineTo(2, 3); vg.stroke()
        end
        vg.pop()
      end
      vg.pop()
    end
    for i = 0, 19 do
      local p = (time * 0.004 + i / 20) % 1
      local ang = gap + gapHalf + 0.08 + p * (TAU - 2 * gapHalf - 0.16)
      local r = 130 - charge * 30 + math_sin(i * 2 + time * 0.04) * 5
      drawGlow(math_cos(ang) * r, math_sin(ang) * r, 5, a.color, 0.65)
    end
  end

  local speed0 = (bolts[1] and bolts[1].speed) or 4.33
  local distance = warning and 100 or (70 + a.elapsed * speed0)
  if distance <= 1100 then
    for side = -1, 1, 2 do
      vg.push()
      vg.rotate(gap + side * gapHalf)
      vg.setStrokeColor(a.color)
      vg.setLineWidth(1)
      vg.mulAlpha(warning and 0.55 or 0.28)
      vg.setLineDash(D_4_14, 0)
      vg.beginPath(); vg.moveTo(70, 0); vg.lineTo(1100, 0); vg.stroke()
      vg.setLineDash(nil)
      vg.translate(distance + 12, 0)
      vg.rotate(PI * 0.25)
      vg.strokeRect(-5, -5, 10, 10)
      vg.pop()
    end
  end

  if warning then
    vg.push()
    vg.rotate(gap)
    vg.mulAlpha(0.65)
    vg.setStrokeColor("#b8f5d4")
    vg.setLineWidth(2)
    for i = 0, 2 do
      local x = 142 + i * 22 + (time * 0.4) % 22
      vg.beginPath(); vg.moveTo(x - 6, -7); vg.lineTo(x, 0); vg.lineTo(x - 6, 7); vg.stroke()
    end
    vg.pop()
  end
  vg.pop()

  for i = 1, #bolts do
    local b = bolts[i]
    if not b.hit then
      local d = b.start + (warning and 0 or a.elapsed * b.speed)
      if d <= b.range then
        vg.push()
        vg.translate((b.ox or a.x) + math_cos(b.angle) * d, (b.oy or a.y) + math_sin(b.angle) * d)
        vg.rotate(b.angle)
        vg.mulAlpha(warning and (0.4 + charge * 0.6) or 1)
        drawSoul(b, a.color, time + (i - 1) * 3, warning)
        if not warning then
          vg.mulAlpha(0.45)
          vg.setStrokeColor(a.color)
          vg.setLineWidth(1)
          vg.strokeEllipse(0, 0, 5, b.radius + 3, 0, 16)
        end
        vg.pop()
      end
    end
  end
end

function M.drawReaperRanged(e, frameCount)
  local a = e and e.rangedAttack
  if not a then return end
  local fc = frameCount or 0
  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")
  if a.skill == "SOUL_LANCES" then
    drawLances(a, fc)
  elseif a.skill == "GRAVE_CROSS" then
    drawCross(a, fc)
  elseif a.skill == "WAILING_RING" then
    drawChoir(a, fc)
  end
  vg.pop()
end

-- =========================================================================
-- BOSS-CENTERED TELEGRAPHS & TETHER (render.js:668-694, 2218-2483)
-- =========================================================================
function M.drawRecoveryGliph(e, frameCount)
  local fc = frameCount or 0
  local gy = 133.2 -- FOOT_LOCAL_Y (74.0) * BODY_SCALE (1.80): ancorado no solo real
  local R = (e.radius or 52) * 1.28 + math_sin(fc * 0.14) * 2.5
  local rot = fc * 0.018

  vg.push()
  vg.translate(0, gy)
  vg.scale(1.0, 0.42)

  -- Sombra sutil de base + disco suave
  vg.setFillColor(12 / 255, 16 / 255, 22 / 255, 0.24)
  vg.fillCircle(0, 0, R, 28)

  -- 4 arcos quebrados rotativos em aço-ouro apagado + filete ciano suave
  vg.setLineCap("round")
  for k = 0, 3 do
    local a0 = rot + k * (PI * 0.5) + 0.14
    local a1 = a0 + 1.18
    vg.setStrokeColor(14 / 255, 16 / 255, 20 / 255, 0.72)
    vg.setLineWidth(5.4)
    vg.beginPath(); vg.arc(0, 0, R, a0, a1, false, 12); vg.stroke()

    vg.setStrokeColor(141 / 255, 148 / 255, 156 / 255, 0.85)
    vg.setLineWidth(2.6)
    vg.beginPath(); vg.arc(0, 0, R, a0, a1, false, 12); vg.stroke()

    vg.setStrokeColor(129 / 255, 236 / 255, 236 / 255, 0.48)
    vg.setLineWidth(1.2)
    vg.beginPath(); vg.arc(0, 0, R * 0.76, a0 + 0.08, a1 - 0.12, false, 10); vg.stroke()

    -- Losango pequeno na quebra de cada arco
    local bx = math_cos(a0 - 0.07) * R
    local by = math_sin(a0 - 0.07) * R
    vg.setFillColor(129 / 255, 236 / 255, 236 / 255, 0.75)
    vg.beginPath()
    vg.moveTo(bx, by - 5.0); vg.lineTo(bx + 3.5, by); vg.lineTo(bx, by + 5.0); vg.lineTo(bx - 3.5, by)
    vg.closePath(); vg.fill()
  end

  vg.pop()
end

function M.drawBlinkAimIndicator(e, frameCount)
  if not e or e.actionState ~= "BLINK_AIM" or not e.blinkTarget then return end
  local fc = frameCount or 0
  local bt = e.blinkTarget
  local dx, dy = bt.x - e.x, bt.y - e.y
  local isDark = (e.isEnraged == true) or (e.isPhase3 == true)
  local lineCol = isDark and "rgba(196, 43, 60, 0.62)" or "rgba(0, 206, 201, 0.55)"
  local mainCol = isDark and "#c42b3c" or "#00cec9"
  local hiCol = isDark and "#ff6b7a" or "#81ecec"
  local fillRing = isDark and "rgba(18, 6, 10, 0.58)" or "rgba(3, 7, 13, 0.55)"
  local coneFill = isDark and "rgba(196, 43, 60, 0.18)" or "rgba(0, 206, 201, 0.18)"
  local coneEdge = isDark and "rgba(255, 107, 122, 0.68)" or "rgba(0, 206, 201, 0.65)"

  vg.push()
  vg.setStrokeColor(lineCol)
  vg.setLineWidth(2.2)
  vg.setLineDash(D_8_6)
  vg.setLineDashOffset(-fc * 1.8)
  vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(dx, dy); vg.stroke()
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)

  vg.translate(dx, dy)
  local ringR = 44 + math_sin(fc * 0.22) * 5
  vg.setFillColor(fillRing)
  vg.fillEllipse(0, 0, ringR, ringR * 0.52, 0, 28)
  vg.setStrokeColor(mainCol); vg.setLineWidth(2.8)
  vg.strokeEllipse(0, 0, ringR, ringR * 0.52, 0, 28)
  vg.setStrokeColor(hiCol, 0.62); vg.setLineWidth(1.6)
  vg.strokeEllipse(0, 0, ringR * 0.65, ringR * 0.32, 0, 24)

  -- Projeção Gothic-Ink afiada (capuz ogival + ombros rasgados + lâmina crescente)
  vg.push()
  vg.mulAlpha(0.46 + math_sin(fc * 0.25) * 0.14)
  -- Ombros e manto rasgado
  vg.setFillColor(isDark and "#16070c" or "#062126")
  vg.setStrokeColor(mainCol)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(-26, 20); vg.lineTo(-22, -16); vg.lineTo(0, -56); vg.lineTo(22, -16)
  vg.lineTo(26, 20); vg.lineTo(14, 8); vg.lineTo(0, 24); vg.lineTo(-14, 8)
  vg.closePath(); vg.fill(); vg.stroke()
  -- Capuz ogival interno
  vg.setFillColor(isDark and "#080305" or "#030c10")
  vg.beginPath()
  vg.moveTo(0, -48); vg.lineTo(9, -32); vg.lineTo(7, -18); vg.lineTo(0, -14); vg.lineTo(-7, -18); vg.lineTo(-9, -32)
  vg.closePath(); vg.fill()
  -- Órbitas afiadas com brasa
  vg.setFillColor(hiCol)
  vg.fillCircle(-3.2, -31, 1.5, 8)
  vg.fillCircle( 3.2, -31, 1.5, 8)

  -- Lâmina crescente afiada estilo foice atual
  vg.push()
  vg.translate(16, -2); vg.rotate(-0.92)
  vg.setStrokeColor(mainCol); vg.setLineWidth(2.6)
  vg.beginPath(); vg.moveTo(0, -42); vg.lineTo(0, 32); vg.stroke()
  vg.setFillColor(mainCol, 0.52)
  vg.setStrokeColor(hiCol); vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(-3, -44); vg.quadraticCurveTo(-28, -46, -54, -8)
  vg.quadraticCurveTo(-28, -28, -3, -32)
  vg.closePath(); vg.fill(); vg.stroke()
  vg.pop()
  vg.pop()

  -- 170px cleave cone telegraph
  if bt.cleaveAngle ~= nil then
    local arc = PI * 0.52
    local a0, a1 = bt.cleaveAngle - arc, bt.cleaveAngle + arc
    vg.setFillColor(coneFill)
    vg.setStrokeColor(coneEdge)
    vg.setLineWidth(2.2)
    vg.beginPath(); vg.moveTo(0, 0); vg.arc(0, 0, 170, a0, a1, false, 28); vg.closePath()
    vg.fill(); vg.stroke()
    vg.setStrokeColor(hiCol); vg.setLineWidth(2.8)
    vg.beginPath(); vg.arc(0, 0, 170, a0, a1, false, 28); vg.stroke()
  end

  vg.pop()
end

function M.drawSoulScytheAimLines(e, frameCount)
  if not e or e.actionState ~= "WINDUP" or e.currentSkill ~= "SOUL_SCYTHES" then return end
  local fc = frameCount or 0
  local blades = e.isPhase3 and 7 or (e.isEnraged and 5 or 3)
  local arc = PI * (e.isEnraged and 0.65 or 0.45)
  local startAngle = (e.aimAngle or 0) - arc * 0.5
  local step = arc / (blades - 1)

  vg.setStrokeColor(e.isEnraged and "rgba(255, 71, 87, 0.55)" or "rgba(0, 206, 201, 0.55)")
  vg.setLineWidth(2.0)
  vg.setLineDash(D_8_6)
  vg.setLineDashOffset(-fc * 1.8)
  vg.beginPath()
  for i = 0, blades - 1 do
    local bAng = startAngle + i * step
    vg.moveTo(0, 0)
    vg.lineTo(math_cos(bAng) * 350, math_sin(bAng) * 350)
  end
  vg.stroke()
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)
end

function M.drawHarvestField(e, frameCount)
  local fc = frameCount or 0
  local maxR = 330
  local maxTime = e.isEnraged and 75 or 95
  local progress = clamp01(1 - ((e.actionTimer or maxTime) / maxTime))
  local isDark = (e.isEnraged == true) or (e.isPhase3 == true)
  local fillCol = isDark and "rgba(184, 24, 42, 0.08)" or "rgba(0, 206, 201, 0.07)"
  local ringCol = isDark and "rgba(212, 48, 66, 0.42)" or "rgba(0, 206, 201, 0.35)"
  local spR, spG, spB = isDark and 1 or (129 / 255), isDark and (90 / 255) or (236 / 255), isDark and (104 / 255) or (236 / 255)
  local shrinkCol = isDark and "#ff4f66" or "#00cec9"

  vg.setFillColor(fillCol)
  vg.fillCircle(0, 0, maxR, 44)
  vg.setStrokeColor(ringCol)
  vg.setLineWidth(2)
  vg.setLineDash(D_8_8, 0)
  vg.strokeCircle(0, 0, maxR, 44)
  vg.setLineDash(nil)

  local spin = -fc * 0.05
  vg.setLineWidth(2)
  for a = 0, 2 do
    local baseAng = spin + (a * TAU / 3)
    vg.setStrokeColor(spR, spG, spB, 0.2 + ((a % 2 == 0) and 0.25 or 0.1))
    vg.beginPath()
    for step = 0, 15 do
      local sr = maxR * (1 - step / 16)
      local sa = baseAng + step * 0.22
      local sx, sy = math_cos(sa) * sr, math_sin(sa) * sr
      if step == 0 then vg.moveTo(sx, sy) else vg.lineTo(sx, sy) end
    end
    vg.stroke()
  end

  local shrinkR = math_max(24, maxR * (1 - progress))
  vg.setStrokeColor((progress > 0.82) and "#ffffff" or shrinkCol)
  vg.setLineWidth((progress > 0.82) and 3.5 or 2.4)
  vg.strokeCircle(0, 0, shrinkR, 36)
end

function M.drawSoulTetherBeam(e, bob, world, frameCount)
  if not e or not e.tetherActive then return end
  local p = world and world.player or nil
  local ptx = p and p.x or e.tetherTargetX
  local pty = p and p.y or e.tetherTargetY
  if ptx == nil or pty == nil then return end

  local fc = frameCount or 0
  local targetX, targetY = ptx - e.x, pty - e.y
  local originX = e._tetherOriginX or 0
  local originY = e._tetherOriginY or (-12 + (bob or 0))
  local tension = e.tetherTension or 0
  local isHigh = tension > 0.45
  local maxR = e.tetherMaxDist or 310

  vg.setStrokeColor(isHigh and { 1, 71 / 255, 87 / 255, 0.40 + tension * 0.40 } or "rgba(0, 206, 201, 0.40)")
  vg.setLineWidth(2.2 + tension * 1.5)
  vg.setLineDash(D_8_8)
  vg.setLineDashOffset(-fc * (0.35 + tension * 0.65))
  vg.strokeCircle(0, 0, maxR, 44)
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)

  vg.setFillColor(isHigh and "#ff7675" or "#81ecec")
  for k = 0, 3 do
    local ma = k * (PI * 0.5)
    vg.fillCircle(math_cos(ma) * maxR, math_sin(ma) * maxR, 3.5 + tension * 2.5, 10)
  end

  local jx = isHigh and (math_sin(fc * 2.13) * tension * 2.75) or 0
  local jy = isHigh and (math_cos(fc * 2.97) * tension * 2.75) or 0

  vg.setStrokeColor(isHigh and { 1, 71 / 255, 87 / 255, 0.85 + tension * 0.15 } or "rgba(0, 206, 201, 0.85)")
  vg.setLineWidth(3.5 + tension * 2.2)
  vg.setLineDash(D_10_6)
  vg.setLineDashOffset(-fc * (0.7 + tension * 1.4))
  vg.beginPath(); vg.moveTo(originX, originY); vg.lineTo(targetX + jx, targetY + jy); vg.stroke()

  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(1.6 + tension * 0.8)
  vg.setLineDash(D_6_10)
  vg.setLineDashOffset(fc * 0.85)
  vg.beginPath(); vg.moveTo(originX, originY); vg.lineTo(targetX + jx, targetY + jy); vg.stroke()
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)

  vg.setFillColor(isHigh and "rgba(255, 71, 87, 0.35)" or "rgba(0, 206, 201, 0.22)")
  vg.fillCircle(targetX, targetY, 22 + tension * 5, 20)
  vg.setStrokeColor(isHigh and "#ff4757" or "#00cec9")
  vg.setLineWidth(2.2 + tension * 1.5)
  vg.strokeCircle(targetX, targetY, 22 + tension * 5, 20)
  vg.setFillColor("#ffffff")
  vg.fillCircle(targetX, targetY, 4.5, 12)
end

-- =========================================================================
-- WORLD-SPACE SUB-MECHANICS (render.js:2488-3191, 3398-3512)
-- =========================================================================
function M.drawSoulShards(e, frameCount)
  local list = e and e.soulShards
  if not list or #list == 0 then return end
  local fc = frameCount or 0
  for i = 1, #list do
    local s = list[i]
    local bo = s.bobOffset or 0
    local sy = s.y + math_sin(fc * 0.08 + bo) * 5
    local r = s.radius or 10
    local pulse = (math_sin(fc * 0.15 + bo) + 1) * 0.5
    local auraR = r * (1.2 + pulse * 0.4)

    vg.push()
    vg.translate(s.x, sy)
    useRad(0, 0, 2, 0, 0, auraR, G.shardAura)
    vg.fillCircle(0, 0, auraR, 18)
    vg.setFillGradient(nil)

    vg.setStrokeColor("#00cec9"); vg.setLineWidth(1.4)
    vg.setLineDash(D_4_4)
    vg.setLineDashOffset(-fc * 0.05)
    vg.strokeCircle(0, 0, r * 1.35, 18)
    vg.setLineDash(nil)
    vg.setLineDashOffset(0)

    vg.setFillColor("#ffffff")
    vg.fillCircle(0, 0, r * 0.55, 12)

    vg.setFillColor("rgba(129, 236, 236, 0.85)")
    vg.beginPath()
    vg.moveTo(-4, -2); vg.quadraticCurveTo(0, -r * 1.8 - pulse * 4, 4, -2); vg.closePath()
    vg.fill()
    vg.pop()
  end
end

function M.drawSoulWells(e, frameCount)
  local list = e and e.soulWells
  if not list or #list == 0 then return end
  local fc = frameCount or 0
  local isP3 = (e and e.isPhase3) == true
  local isP2 = (not isP3) and ((e and e.isEnraged) == true)
  local poolGrad = isP3 and G.wellPoolP3 or (isP2 and G.wellPoolP2 or G.wellPool)
  local ringCol = isP3 and "#d9a84c" or (isP2 and "#ff4757" or "#00cec9")
  local runeCol = isP3 and "#ffe09c" or (isP2 and "#ff9aa6" or "#81ecec")
  local coreCol = isP3 and "#ff4757" or (isP2 and "#ff4757" or "#00cec9")
  local wR0, wG0, wB0 = isP3 and (240 / 255) or (isP2 and 1 or (129 / 255)), isP3 and (207 / 255) or (isP2 and (140 / 255) or (236 / 255)), isP3 and (130 / 255) or (isP2 and (154 / 255) or (236 / 255))
  local mR0, mG0, mB0 = isP3 and (217 / 255) or (isP2 and (196 / 255) or 0), isP3 and (168 / 255) or (isP2 and (36 / 255) or (206 / 255)), isP3 and (76 / 255) or (isP2 and (56 / 255) or (201 / 255))
  local mR1, mG1, mB1 = isP3 and (42 / 255) or (isP2 and (28 / 255) or (6 / 255)), isP3 and (10 / 255) or (isP2 and (6 / 255) or (32 / 255)), isP3 and (16 / 255) or (isP2 and (12 / 255) or (40 / 255))

  for i = 1, #list do
    local well = list[i]
    local wellR = well.radius or 44
    vg.push()
    vg.translate(well.x, well.y)

    if not well.detonated then
      -- Match JS NaN behavior when well.timer/maxTimer are omitted (capture_original.mjs parity!)
      local hasTimer = (well.timer ~= nil and well.maxTimer ~= nil and well.maxTimer > 0)
      local chargeProg = hasTimer and clamp01(1 - (well.timer / well.maxTimer)) or nil
      local isCrit = (chargeProg ~= nil and chargeProg > 0.80)
      local pulse = math_sin(fc * 0.25) * 3

      vg.push()
      vg.scale(1, 0.48)
      useRad(0, 0, 4, 0, 0, wellR, poolGrad)
      vg.fillCircle(0, 0, wellR, 28)
      vg.setFillGradient(nil)

      vg.setStrokeColor(isCrit and "#ffffff" or ringCol)
      vg.setLineWidth(isCrit and 3.0 or 2.0)
      vg.strokeCircle(0, 0, wellR, 28)

      local rAng = fc * 0.04
      vg.setStrokeColor(runeCol); vg.setLineWidth(1.4)
      vg.beginPath()
      for k = 0, 7 do
        local a = rAng + (k * TAU / 8)
        local ca, sa = math_cos(a), math_sin(a)
        vg.moveTo(ca * (wellR - 5), sa * (wellR - 5))
        vg.lineTo(ca * (wellR + 4), sa * (wellR + 4))
      end
      vg.stroke()

      if hasTimer then
        local shrinkR = math_max(4, wellR * (1 - chargeProg))
        vg.setStrokeColor(isCrit and "#ffffff" or runeCol)
        vg.setLineWidth(isCrit and 3.2 or 1.8)
        vg.strokeCircle(0, 0, shrinkR, 24)
      end

      vg.setFillColor(isCrit and "#ffffff" or coreCol)
      vg.fillCircle(0, 0, math_max(1, 4 + pulse * 0.5), 14)
      vg.pop()

      for w = 0, 3 do
        local wPhase = (fc * 0.06 + w * 0.25) % 1
        local wX = math_sin(fc * 0.1 + w * 1.5) * (wellR * 0.55)
        local wY = -wPhase * 45
        vg.setFillColor(wR0, wG0, wB0, math_sin(wPhase * PI) * 0.8)
        vg.fillCircle(wX, wY, 2.5 * (1 - wPhase * 0.4), 8)
      end
    else
      local miasmaProg = clamp01((well.miasmaTimer or 0) / 140)
      vg.push()
      vg.scale(1, 0.48)
      dynMiasmaRad.r1 = math_max(0.001, wellR)
      dynMiasmaRad.colors[1][1], dynMiasmaRad.colors[1][2], dynMiasmaRad.colors[1][3], dynMiasmaRad.colors[1][4] = mR0, mG0, mB0, 0.45 * miasmaProg
      dynMiasmaRad.colors[2][1], dynMiasmaRad.colors[2][2], dynMiasmaRad.colors[2][3], dynMiasmaRad.colors[2][4] = mR1, mG1, mB1, 0.35 * miasmaProg
      vg.setFillGradient(dynMiasmaRad)
      vg.fillCircle(0, 0, wellR, 24)
      vg.setFillGradient(nil)

      vg.setStrokeColor(mR0, mG0, mB0, 0.35 * miasmaProg)
      vg.setLineWidth(1.6)
      vg.setLineDash(D_6_6, 0)
      vg.strokeCircle(0, 0, wellR, 24)
      vg.setLineDash(nil)
      vg.pop()

      for b = 0, 2 do
        local bPhase = (fc * 0.04 + b * 0.33) % 1
        vg.setFillColor(mR0, mG0, mB0, 0.35 * miasmaProg * (1 - bPhase))
        vg.fillCircle(math_cos(b * 2.1) * (wellR * 0.4), -bPhase * 30, 3 * (1 - bPhase * 0.5), 8)
      end
    end

    vg.pop()
  end
end

function M.drawDeathTollBell(e, frameCount)
  local S = e and e.deathToll
  if not S or not S.active then return end
  local fc = frameCount or 0
  local bx = S.x or e.x
  local by = S.y or (e.y - 70)

  vg.push()
  vg.translate(bx, by)

  vg.setStrokeColor("rgba(241, 196, 15, 0.45)")
  vg.setLineWidth(2.5)
  vg.setLineDash(D_5_5)
  vg.setLineDashOffset(-fc * 0.1)
  vg.beginPath(); vg.moveTo(0, 20); vg.lineTo(e.x - bx, (e.y - 15) - by); vg.stroke()
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)

  local haloR = 34 + math_sin(fc * 0.15) * 4
  useRad(0, 0, 8, 0, 0, haloR, G.bellHalo)
  vg.fillCircle(0, 0, haloR, 24)
  vg.setFillGradient(nil)

  vg.rotate(math_sin(fc * 0.25) * 0.12)
  vg.setStrokeColor("#ffeaa7"); vg.setLineWidth(3.5)
  vg.strokeCircle(0, -22, 6, 14)

  vg.setFillColor("#2d3436"); vg.setStrokeColor("#f1c40f"); vg.setLineWidth(3)
  vg.beginPath()
  vg.moveTo(-7, -18); vg.bezierCurveTo(-14, -6, -20, 8, -26, 16)
  vg.quadraticCurveTo(0, 21, 26, 16); vg.bezierCurveTo(20, 8, 14, -6, 7, -18); vg.closePath()
  vg.fill(); vg.stroke()

  vg.setStrokeColor("#ffeaa7"); vg.setLineWidth(2)
  vg.beginPath(); vg.moveTo(-24, 13); vg.quadraticCurveTo(0, 17, 24, 13); vg.stroke()

  local clapperX = math_sin(fc * 0.35) * 10
  vg.setStrokeColor("#f39c12"); vg.setLineWidth(3)
  vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(clapperX, 22); vg.stroke()
  vg.setFillColor("#ffeaa7")
  vg.fillCircle(clapperX, 22, 4.5, 12)
  vg.pop()
end

function M.drawDeathTollRings(e, frameCount)
  local S = e and e.deathToll
  if not S or not S.rings or #S.rings == 0 then return end
  local fc = frameCount or 0
  local bx, by = e.x, e.y

  for i = 1, #S.rings do
    local ring = S.rings[i]
    -- Exact JS check: skip rings without ring.radius (e.g. capture_original.mjs uses `r`)
    local r = ring.radius
    if r and r > 5 then
      local maxR = ring.maxRadius or 680
      local ringAlpha = clamp01((maxR - r) / (maxR * 0.25))
      local gapCount = ring.gapCount or 3
      local gapHalf = ring.gapHalfWidth or 0.585
      local baseGap = ring.baseGapAngle or 0
      local step = TAU / gapCount

      for g = 0, gapCount - 1 do
        local gc = baseGap + g * step
        local startSafe = gc - gapHalf
        local endSafe = gc + gapHalf
        local nextStartSafe = (gc + step) - gapHalf

        -- Lethal golden/crimson arc (2-pass luminous stroke, zero vg.setShadow)
        local ar, ag, ab = ring.hitPlayer and 1 or (241 / 255), ring.hitPlayer and (71 / 255) or (196 / 255), ring.hitPlayer and (87 / 255) or (15 / 255)
        local aa = ring.hitPlayer and (ringAlpha * 0.85) or (ringAlpha * 0.90)
        vg.beginPath(); vg.arc(bx, by, r, endSafe, nextStartSafe, false, 24)
        vg.setStrokeColor(ar, ag, ab, aa * 0.34); vg.setLineWidth(11.0); vg.stroke()
        vg.setStrokeColor(ar, ag, ab, aa); vg.setLineWidth(5.5); vg.stroke()

        vg.setStrokeColor(1, 1, 1, ringAlpha)
        vg.setLineWidth(1.8)
        vg.beginPath(); vg.arc(bx, by, r, endSafe, nextStartSafe, false, 24); vg.stroke()

        -- Emerald safe gap + boundary pips
        vg.setStrokeColor(46 / 255, 204 / 255, 113 / 255, ringAlpha * 0.80)
        vg.setLineWidth(3.5)
        vg.setLineDash(D_6_6)
        vg.setLineDashOffset(-fc * 0.08)
        vg.beginPath(); vg.arc(bx, by, r, startSafe, endSafe, false, 16); vg.stroke()
        vg.setLineDash(nil)
        vg.setLineDashOffset(0)

        vg.setFillColor(46 / 255, 204 / 255, 113 / 255, ringAlpha)
        vg.fillCircle(bx + math_cos(startSafe) * r, by + math_sin(startSafe) * r, 3.5, 10)
        vg.fillCircle(bx + math_cos(endSafe) * r, by + math_sin(endSafe) * r, 3.5, 10)
      end
    end
  end
end

function M.drawVeilCleaves(e, frameCount)
  local list = e and e.veilCleaves
  if not list or #list == 0 then return end
  local fc = frameCount or 0

  for i = 1, #list do
    local vc = list[i]
    local ang = vc.angle or 0
    local cosA, sinA = math_cos(ang), math_sin(ang)
    local halfL = (vc.length or 580) * 0.5
    local x1, y1 = vc.x - cosA * halfL, vc.y - sinA * halfL
    local x2, y2 = vc.x + cosA * halfL, vc.y + sinA * halfL
    local baseColor = vc.isEnraged and "#ff4757" or "#00cec9"
    local cr, cg, cb = vc.isEnraged and 1 or 0, vc.isEnraged and (71 / 255) or (206 / 255), vc.isEnraged and (87 / 255) or (201 / 255)

    if not vc.exploded then
      local progress = 1 - math_max(0, (vc.timer or 0) / math_max(1, vc.maxTimer or 68))
      local pulse = math_sin(fc * 0.35) * 0.25 + 0.75
      local w = math_max(4, (vc.width or 114) * progress)
      local perpX, perpY = -sinA * (w * 0.5), cosA * (w * 0.5)

      vg.setFillColor(cr, cg, cb, 0.12 + progress * 0.18)
      vg.beginPath()
      vg.moveTo(x1 + perpX, y1 + perpY); vg.lineTo(x2 + perpX, y2 + perpY)
      vg.lineTo(x2 - perpX, y2 - perpY); vg.lineTo(x1 - perpX, y1 - perpY)
      vg.closePath(); vg.fill()

      vg.setStrokeColor(cr, cg, cb, 0.45 + progress * 0.45)
      vg.setLineWidth(1.8)
      vg.setLineDash(D_8_6)
      vg.setLineDashOffset(-fc * 0.1)
      vg.beginPath()
      vg.moveTo(x1 + perpX, y1 + perpY); vg.lineTo(x2 + perpX, y2 + perpY)
      vg.moveTo(x1 - perpX, y1 - perpY); vg.lineTo(x2 - perpX, y2 - perpY)
      vg.stroke()
      vg.setLineDash(nil)
      vg.setLineDashOffset(0)

      vg.beginPath(); vg.moveTo(x1, y1); vg.lineTo(x2, y2)
      vg.setStrokeColor(cr, cg, cb, 0.34); vg.setLineWidth((3 + pulse * 2.5) * 2.1); vg.stroke()
      vg.setStrokeColor(baseColor); vg.setLineWidth(3 + pulse * 2.5); vg.stroke()

      vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.5)
      vg.beginPath(); vg.moveTo(x1, y1); vg.lineTo(x2, y2); vg.stroke()

      if progress > 0.3 then
        vg.setStrokeColor(cr, cg, cb, 0.5 + pulse * 0.3)
        vg.setLineWidth(1.5)
        local arrowDist = (1 - ((fc * 0.05) % 1)) * (w * 0.6 + 10)
        vg.beginPath()
        for s = -halfL + 40, halfL - 20, 70 do
          local cx, cy = vc.x + cosA * s, vc.y + sinA * s
          vg.moveTo(cx - sinA * arrowDist, cy + cosA * arrowDist)
          vg.lineTo(cx - sinA * (arrowDist * 0.3), cy + cosA * (arrowDist * 0.3))
          vg.moveTo(cx + sinA * arrowDist, cy - cosA * arrowDist)
          vg.lineTo(cx + sinA * (arrowDist * 0.3), cy - cosA * (arrowDist * 0.3))
        end
        vg.stroke()
      end
    else
      local fadeAlpha = math_max(0, (vc.fadeTimer or 0) / 24)
      vg.beginPath(); vg.moveTo(x1, y1); vg.lineTo(x2, y2)
      vg.setStrokeColor(cr, cg, cb, fadeAlpha * 0.32)
      vg.setLineWidth(math_max(2, (vc.width or 114) * fadeAlpha * 1.65))
      vg.stroke()
      vg.setStrokeColor(1, 1, 1, fadeAlpha)
      vg.setLineWidth(math_max(1, (vc.width or 114) * fadeAlpha * 1.2))
      vg.stroke()

      vg.setStrokeColor(cr, cg, cb, fadeAlpha * 0.8)
      vg.setLineWidth(math_max(1, (vc.width or 114) * fadeAlpha * 0.6))
      vg.beginPath(); vg.moveTo(x1, y1); vg.lineTo(x2, y2); vg.stroke()
    end
  end
end

function M.drawPurgatoryChains(e, frameCount)
  local P = e and e.purgatoryChains
  if not P or not P.active or not P.anchors then return end
  local fc = frameCount or 0
  local n = #P.anchors
  if n < 4 then return end

  for k = 0, 3 do
    local a1 = P.anchors[k + 1]
    local a2 = P.anchors[((k + 1) % 4) + 1]
    if a1 and a2 and a1.active and a2.active then
      if k == (P.shatteredLinkIndex or 0) then
        local pulse = math_sin(fc * 0.25) * 0.35 + 0.65
        vg.setLineDash(D_8_6)
        vg.setLineDashOffset(-fc * 0.18)
        vg.beginPath(); vg.moveTo(a1.x, a1.y); vg.lineTo(a2.x, a2.y)
        vg.setStrokeColor(0, 206 / 255, 201 / 255, pulse * 0.36); vg.setLineWidth(9.5); vg.stroke()
        vg.setStrokeColor(129 / 255, 236 / 255, 236 / 255, pulse); vg.setLineWidth(4.5); vg.stroke()

        vg.setStrokeColor("#ffffff"); vg.setLineWidth(2.0)
        vg.beginPath(); vg.moveTo(a1.x, a1.y); vg.lineTo(a2.x, a2.y); vg.stroke()
        vg.setLineDash(nil)
        vg.setLineDashOffset(0)

        local midX, midY = (a1.x + a2.x) * 0.5, (a1.y + a2.y) * 0.5
        local dSize = 8 + math_sin(fc * 0.3) * 3
        vg.setFillColor("#00cec9")
        vg.beginPath()
        vg.moveTo(midX, midY - dSize); vg.lineTo(midX + dSize, midY)
        vg.lineTo(midX, midY + dSize); vg.lineTo(midX - dSize, midY); vg.closePath()
        vg.fill()
        vg.setFillColor("#ffffff")
        vg.fillCircle(midX, midY, 3, 10)
      else
        vg.beginPath(); vg.moveTo(a1.x, a1.y); vg.lineTo(a2.x, a2.y)
        vg.setStrokeColor(142 / 255, 68 / 255, 173 / 255, 0.30); vg.setLineWidth(10.0); vg.stroke()
        vg.setStrokeColor(142 / 255, 68 / 255, 173 / 255, 0.75); vg.setLineWidth(5.0); vg.stroke()

        vg.setStrokeColor("#a29bfe"); vg.setLineWidth(1.8)
        vg.setLineDash(D_5_8)
        vg.setLineDashOffset(fc * 0.08)
        vg.beginPath(); vg.moveTo(a1.x, a1.y); vg.lineTo(a2.x, a2.y); vg.stroke()
        vg.setLineDash(nil)
        vg.setLineDashOffset(0)
      end
    end
  end

  for i = 1, n do
    local a = P.anchors[i]
    if a then
      vg.push()
      vg.translate(a.x, a.y)
      if a.active then
        local ar = a.radius or 22
        local dist = math_sqrt((e.x - a.x) ^ 2 + (e.y - a.y) ^ 2)
        local near = (dist <= 180)
        vg.setFillColor(near and "rgba(255, 71, 87, 0.40)" or "rgba(142, 68, 173, 0.25)")
        vg.fillCircle(0, 0, ar * 1.5, 22)
        if near then
          vg.setStrokeColor("rgba(255, 71, 87, 0.85)"); vg.setLineWidth(2.5)
          vg.setLineDash(D_6_4)
          vg.setLineDashOffset(-fc * 0.15)
          vg.strokeCircle(0, 0, ar * 1.8, 22)
          vg.setLineDash(nil)
          vg.setLineDashOffset(0)
        end

        vg.setFillColor(((a.hitFlash or 0) > 0) and "#ffffff" or "#1e1e24")
        vg.setStrokeColor(near and "#ff4757" or "#8e44ad")
        vg.setLineWidth(3.2)
        vg.beginPath()
        vg.moveTo(-14, 18); vg.lineTo(-8, -16); vg.lineTo(0, -24)
        vg.lineTo(8, -16); vg.lineTo(14, 18); vg.lineTo(0, 24); vg.closePath()
        vg.fill(); vg.stroke()

        local hpRatio = clamp01((a.hp or 0) / math_max(1, a.maxHp or 1))
        local coreR = math_max(1.5, 5 + math_sin(fc * 0.18 + (a.id or i)) * 2)
        vg.setFillColor(near and "#ff4757" or (hpRatio < 0.4 and "#e74c3c" or "#00cec9"))
        vg.fillCircle(0, 0, coreR, 12)

        vg.setFillColor("rgba(10, 15, 20, 0.75)"); vg.fillRect(-17, -30, 34, 4)
        vg.setFillColor((hpRatio > 0.5) and "#00cec9" or "#e74c3c"); vg.fillRect(-17, -30, 34 * hpRatio, 4)
        vg.setStrokeColor("#ffffff"); vg.setLineWidth(1); vg.strokeRect(-17, -30, 34, 4)
      else
        vg.setFillColor("rgba(45, 52, 54, 0.65)")
        for s = 0, 3 do
          vg.fillRect(math_cos(s * 1.5) * 10 - 3, math_sin(s * 1.5) * 8 - 3, 6, 6)
        end
      end
      vg.pop()
    end
  end
end

function M.drawSinnerShadow(e, frameCount)
  local S = e and e.sinnerShadow
  if not S or not S.active then return end
  local fc = frameCount or 0

  if S.trail then
    for i = 1, #S.trail do
      local t = S.trail[i]
      local alpha = math_max(0, (t.life or 0) / math_max(1, t.maxLife or 1))
      local rad = 14 + math_sin(fc * 0.2 + t.x) * 3
      dynShadowTrailRad.x0, dynShadowTrailRad.y0 = t.x, t.y
      dynShadowTrailRad.x1, dynShadowTrailRad.y1, dynShadowTrailRad.r1 = t.x, t.y, math_max(0.001, rad)
      dynShadowTrailRad.colors[1][4] = alpha * 0.75
      dynShadowTrailRad.colors[2][4] = alpha * 0.65
      dynShadowTrailRad.colors[3][4] = alpha * 0.35
      vg.setFillGradient(dynShadowTrailRad)
      vg.fillCircle(t.x, t.y, rad, 16)
      vg.setFillGradient(nil)
    end
  end

  if S.shadowX ~= nil and S.shadowY ~= nil then
    vg.push()
    vg.translate(S.shadowX, S.shadowY)
    local sr = 20 + math_sin(fc * 0.2) * 2
    useRad(0, 0, 4, 0, 0, sr, G.shadowBody)
    vg.fillCircle(0, 0, sr, 20)
    vg.setFillGradient(nil)

    vg.setFillColor("rgba(20, 10, 28, 0.85)")
    vg.setStrokeColor("#8e44ad"); vg.setLineWidth(1.8)
    vg.fillCircle(0, -6, 9, 16); vg.strokeCircle(0, -6, 9, 16)
    vg.beginPath(); vg.moveTo(-10, 16); vg.lineTo(0, 2); vg.lineTo(10, 16); vg.closePath()
    vg.fill(); vg.stroke()

    vg.setFillColor("#ff4757")
    vg.fillCircle(-3, -7, 1.8, 8)
    vg.fillCircle(3, -7, 1.8, 8)
    vg.pop()
  end
end

function M.drawWallOfRestless(e, frameCount)
  local W = e and e.wallOfRestless
  if not W or not W.active then return end
  local fc = frameCount or 0
  local length = W.length or 1400
  local thick = W.thickness or W.width or 52
  local halfLen = length * 0.5
  local halfThick = thick * 0.5

  vg.push()
  vg.translate(W.x, W.y)
  vg.rotate(W.dirAngle or W.angle or 0)

  local gates = {}
  local rawGates = W.safeGates or {}
  for i = 1, #rawGates do
    local g = rawGates[i]
    local gw = g.width or 90
    gates[#gates + 1] = {
      minY = g.centerOffset - gw * 0.5,
      maxY = g.centerOffset + gw * 0.5,
      center = g.centerOffset,
      width = gw,
    }
  end
  table.sort(gates, function(a, b) return a.minY < b.minY end)

  local segments = {}
  local curY = -halfLen
  for i = 1, #gates do
    local g = gates[i]
    if g.minY > curY then
      segments[#segments + 1] = { startY = curY, endY = g.minY }
    end
    curY = math_max(curY, g.maxY)
  end
  if curY < halfLen then
    segments[#segments + 1] = { startY = curY, endY = halfLen }
  end

  for i = 1, #segments do
    local seg = segments[i]
    local segH = seg.endY - seg.startY
    if segH > 0 then
      useLin(-halfThick, 0, halfThick, 0, G.wallDanger)
      vg.fillRect(-halfThick, seg.startY, thick, segH)
      vg.setFillGradient(nil)

      vg.setStrokeColor("#ffffff"); vg.setLineWidth(2.5)
      vg.beginPath(); vg.moveTo(halfThick, seg.startY); vg.lineTo(halfThick, seg.endY); vg.stroke()

      vg.setStrokeColor("rgba(255, 118, 117, 0.85)"); vg.setLineWidth(1.6)
      vg.beginPath()
      for py = seg.startY + 15, seg.endY - 10, 45 do
        local tp = math_sin(fc * 0.2 + py) * 6
        vg.moveTo(halfThick - 4, py)
        vg.lineTo(halfThick + 16 + tp, py + 12)
        vg.lineTo(halfThick - 6, py + 24)
      end
      vg.stroke()

      for sy = seg.startY + 25, seg.endY - 15, 60 do
        local fx = math_sin(fc * 0.15 + sy * 0.05) * 8
        local fy = sy + math_cos(fc * 0.12 + sy * 0.03) * 6
        vg.setFillColor("rgba(255, 255, 255, 0.75)")
        vg.fillCircle(fx, fy, 4.5, 10)
        vg.setFillColor("#ff4757")
        vg.fillRect(fx + 1.5, fy - 1.5, 1.5, 1.5)
        vg.fillRect(fx + 1.5, fy + 0.5, 1.5, 1.5)
      end
    end
  end

  for i = 1, #gates do
    local g = gates[i]
    local gH = g.maxY - g.minY
    useLin(-halfThick * 1.5, 0, halfThick * 1.5, 0, G.wallSafe)
    vg.fillRect(-halfThick * 1.5, g.minY, thick * 1.5, gH)
    vg.setFillGradient(nil)

    local pulse = math_sin(fc * 0.25 + g.center) * 0.3 + 0.7
    vg.setStrokeColor(46 / 255, 204 / 255, 113 / 255, pulse)
    vg.setLineWidth(3.0)
    vg.setLineDash(D_8_6)
    vg.setLineDashOffset(-fc * 0.2)
    vg.beginPath()
    vg.moveTo(-halfThick * 1.8, g.minY); vg.lineTo(halfThick * 1.8, g.minY)
    vg.moveTo(-halfThick * 1.8, g.maxY); vg.lineTo(halfThick * 1.8, g.maxY)
    vg.stroke()
    vg.setLineDash(nil)
    vg.setLineDashOffset(0)

    vg.setFillColor("#2ecc71")
    vg.fillCircle(-halfThick * 1.2, g.minY, 6, 12)
    vg.fillCircle(halfThick * 1.2, g.minY, 6, 12)
    vg.fillCircle(-halfThick * 1.2, g.maxY, 6, 12)
    vg.fillCircle(halfThick * 1.2, g.maxY, 6, 12)

    vg.setStrokeColor("rgba(129, 236, 236, 0.85)"); vg.setLineWidth(2.0)
    vg.strokeCircle(0, g.center, 12 + math_sin(fc * 0.18) * 3, 20)
    vg.setFillColor("#ffffff")
    vg.fillCircle(0, g.center, 4, 10)
  end

  vg.pop()
end

-- =========================================================================
-- PHASE 3 THRONE GRAVITY FIELD (Zero-GC, ZERO setLineDash, ZERO setShadow)
-- =========================================================================
local THRONE_GRAV_STREAMS = {}
local GRAV_TETHER_ANCHORS = { -56.0, 56.0 }
for i = 1, 20 do
  local h1 = math_sin(i * 12.9898 + 78.233) * 43758.5453
  h1 = h1 - math_floor(h1)
  local h2 = math_sin(i * 39.3468 + 11.135) * 24634.6345
  h2 = h2 - math_floor(h2)
  local h3 = math_sin(i * 73.1561 + 41.271) * 18457.2113
  h3 = h3 - math_floor(h3)
  local ang = ((i - 1) * (TAU / 20)) + (h1 - 0.5) * 0.22
  THRONE_GRAV_STREAMS[i] = {
    ca = math_cos(ang),
    sa = math_sin(ang),
    speed = 0.0085 + h2 * 0.0075,
    phase = h3,
    len = 22.0 + h1 * 18.0,
    isGold = (i % 2 == 0),
    width = 1.0 + h2 * 0.75,
  }
end

function M.drawThroneGravityField(e, world, frameCount)
  if not e then return end
  local fc = frameCount or 0
  local bx = e.throneX or e.x or 0
  local by = e.throneY or e.y or 0
  local intensity = clamp01(e.thronePullIntensity or 0.0)
  local phaseTime = e.throneFieldPhase or fc
  local pulse = (math_sin(fc * 0.09) + 1.0) * 0.5

  vg.push()
  vg.translate(bx, by)

  -- 1. Três anéis concêntricos no solo (130 zona morta, 240 órbita, 400 limite do Decreto)
  vg.setStrokeColor(92 / 255, 194 / 255, 199 / 255, 0.18)
  vg.setLineWidth(1.5)
  vg.strokeCircle(0, 0, 130, 40)

  vg.setStrokeColor(191 / 255, 147 / 255, 67 / 255, 0.26)
  vg.setLineWidth(1.8)
  vg.strokeCircle(0, 0, 240, 48)

  -- 8 marcadores discretos de astrolábio no anel de órbita ideal (r = 240)
  local tickRot = fc * 0.0035
  vg.setStrokeColor(227 / 255, 194 / 255, 120 / 255, 0.30)
  vg.setLineWidth(1.4)
  vg.beginPath()
  for k = 0, 7 do
    local a = tickRot + k * (TAU / 8)
    local ca, sa = math_cos(a), math_sin(a)
    vg.moveTo(ca * 233, sa * 233)
    vg.lineTo(ca * 247, sa * 247)
  end
  vg.stroke()

  -- Anel externo r = 400 (ouro envelhecido -> carmesim arterial conforme intensidade do puxão)
  local outR = 191 / 255 + (158 / 255 - 191 / 255) * intensity
  local outG = 147 / 255 + (28 / 255 - 147 / 255) * intensity
  local outB = 67 / 255 + (38 / 255 - 67 / 255) * intensity
  local outA = 0.38 + (0.30 * intensity * (0.65 + 0.35 * pulse))

  vg.setStrokeColor(9 / 255, 6 / 255, 3 / 255, outA * 0.72)
  vg.setLineWidth(5.2)
  vg.strokeCircle(0, 0, 400, 64)

  vg.setStrokeColor(outR, outG, outB, outA)
  vg.setLineWidth(2.4 + intensity * 0.9)
  vg.strokeCircle(0, 0, 400, 64)

  vg.setStrokeColor(227 / 255, 194 / 255, 120 / 255, outA * 0.55)
  vg.setLineWidth(1.0)
  vg.strokeCircle(0, 0, 396, 64)

  -- 2. 20 filetes determinísticos fluindo radialmente de r = 415 -> 95
  vg.push()
  vg.setLineCap("round")
  for i = 1, 20 do
    local st = THRONE_GRAV_STREAMS[i]
    local t = (phaseTime * st.speed + st.phase) % 1.0
    local rHead = 415.0 - t * 320.0
    local rTail = math_min(415.0, rHead + st.len * (0.85 + 0.65 * intensity))
    local env = math_sin(t * PI)
    local a = env * (0.20 + 0.30 * intensity)
    if a > 0.02 then
      if st.isGold then
        vg.setStrokeColor(217 / 255, 180 / 255, 100 / 255, a)
      else
        vg.setStrokeColor(110 / 255, 22 / 255, 32 / 255, a * 1.15)
      end
      vg.setLineWidth(st.width)
      vg.beginPath()
      vg.moveTo(st.ca * rTail, st.sa * rTail)
      vg.lineTo(st.ca * rHead, st.sa * rHead)
      vg.stroke()
    end
  end
  vg.pop()

  -- 3. 2 fios etéreos de sentença saindo dos braços do trono até o jogador quando dist > 150px
  local player = world and world.player or nil
  if player and (player.hp or 0) > 0 then
    local tx = (player.x or 0) - bx
    local ty = (player.y or 0) - by
    local dist = math_sqrt(tx * tx + ty * ty)
    if dist > 150.0 then
      local threadA = (0.22 + 0.56 * intensity) * clamp01((dist - 150.0) / 80.0)
      local vib = (1.2 + intensity * 3.2)
      vg.push()
      vg.setLineCap("round")
      vg.setLineJoin("round")
      for si = 1, 2 do
        local ax = GRAV_TETHER_ANCHORS[si]
        local ay = 14.0
        local sideSign = (si == 1) and -1.0 or 1.0
        local dx, dy = tx - ax, ty - ay
        local dlen = math_max(1.0, math_sqrt(dx * dx + dy * dy))
        local nx, ny = -dy / dlen, dx / dlen
        local bow = sideSign * (14.0 * (1.0 - intensity * 0.55))

        vg.beginPath()
        vg.moveTo(ax, ay)
        for segIdx = 1, 3 do
          local f = segIdx * 0.25
          local arc = math_sin(f * PI)
          local wave = math_sin(fc * 0.26 + segIdx * 2.1 + si * 1.7) * vib * arc
          local px = ax + dx * f + nx * (bow * arc + wave)
          local py = ay + dy * f + ny * (bow * arc + wave)
          vg.lineTo(px, py)
        end
        vg.lineTo(tx, ty)

        vg.setStrokeColor(158 / 255, 28 / 255, 38 / 255, threadA * 0.42)
        vg.setLineWidth(3.4 + intensity * 1.4)
        vg.stroke()

        vg.setStrokeColor(227 / 255, 194 / 255, 120 / 255, threadA)
        vg.setLineWidth(1.25 + intensity * 0.65)
        vg.stroke()
      end
      vg.pop()

      vg.setStrokeColor(217 / 255, 168 / 255, 76 / 255, threadA * 0.65)
      vg.setLineWidth(1.5)
      vg.strokeCircle(tx, ty, 19.0 + intensity * 4.0, 20)
    end
  end

  vg.pop()
end

return M
