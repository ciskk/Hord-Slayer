-- Valéria Volatile Reagent (ULT) local deterministic visual effects.
local vg = require("src.render.vg")

local math_sin = math.sin
local math_cos = math.cos
local math_max = math.max
local math_min = math.min
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

M.VALERIA_ULT_VISUAL_DURATION = 300

function M.getValeriaPressure(timer, active)
  if not (timer and timer > 0) then
    return active and 1 or 0
  end
  local age = math_max(0, M.VALERIA_ULT_VISUAL_DURATION - timer)
  return math_min(1, timer / 30) * (0.65 + 0.35 * math_min(1, age / 12))
end

local function distillationMark(x, y, size, color)
  vg.push()
  vg.translate(x, y)
  vg.scale(size, size)
  vg.setStrokeColor(color)
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(0, -4)
  vg.bezierCurveTo(-1, -2, -3, 0, -2, 1.5)
  vg.quadraticCurveTo(0, 4, 2, 1.5)
  vg.quadraticCurveTo(3, 0, 0, -4)
  vg.moveTo(-2.5, 4)
  vg.lineTo(2.5, 4)
  vg.moveTo(0, 2.5)
  vg.lineTo(0, 5.5)
  vg.stroke()
  vg.pop()
end

function M.drawValeriaSeal(t, pressure, detailed)
  if not (pressure > 0) then return end
  vg.push()
  vg.translate(0, 15)
  vg.scale(1, 0.38)
  vg.mulAlpha(pressure)
  local r = 26 + math_sin(t * 0.07) * 0.6
  local glow = vg.radialGradient(0, 0, 7, 0, 0, 31, {
    { 0.0, "#33134600" },
    { 0.72, "#ac57d12c" },
    { 1.0, "#9c59d000" }
  })
  vg.setFillGradient(glow)
  vg.fillCircle(0, 0, 31)

  vg.setStrokeColor("#b88bc3aa")
  vg.setLineWidth(0.8)
  vg.strokeCircle(0, 0, r)

  vg.rotate(t * 0.007)
  for i = 0, 4 do
    local a = i * TAU / 5
    vg.push()
    vg.rotate(a)
    vg.setStrokeColor("#e3b87aa8")
    vg.setLineWidth(0.65)
    vg.beginPath()
    vg.arc(0, 0, r - 3, -0.4, 0.4)
    vg.stroke()

    vg.setStrokeColor("#c587e4bb")
    vg.beginPath()
    vg.moveTo(8, 0)
    vg.lineTo(17, 0)
    vg.arc(20, 0, 3, math_pi, math_pi * 3)
    vg.stroke()

    vg.setFillColor("#e8c9ff")
    vg.fillCircle(20, 0, 0.8)

    if detailed then
      vg.setStrokeColor("#c587e4bb")
      vg.setLineWidth(0.65)
      for n = -2, 2 do
        vg.push()
        vg.rotate(n * 0.1)
        vg.beginPath()
        vg.moveTo(r - 1, 0)
        vg.lineTo(r - (n == 0 and 2.5 or 1.7), 0)
        vg.stroke()
        vg.pop()
      end
    end
    vg.pop()
  end

  vg.rotate(-t * 0.018)
  vg.setStrokeColor("#dbaae599")
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.arc(0, 0, 11, 0.3, 2.9)
  vg.moveTo(-11, 0)
  vg.arc(0, 0, 11, math_pi, 5.9)
  vg.stroke()

  distillationMark(0, -1, 1.4, "#f0d8bcb3")
  vg.pop()
end

function M.drawValeriaVapor(t, bob, pressure, front, headroom)
  if not (pressure > 0) then return end
  headroom = headroom or math.huge
  vg.push()
  vg.mulAlpha(pressure)
  vg.setLineCap("round")

  if not front then
    for i = 0, 3 do
      local p = (t * 0.012 + i * 0.25) % 1
      local x = -9 - p * 8 + math_sin(t * 0.04 + i * 2) * 3
      local y = math_max(-13 + bob - p * 19, -headroom + 3)
      vg.push()
      vg.mulAlpha(math_sin(p * math_pi) * 0.5)
      vg.setStrokeColor((i % 2 == 1) and "#dfb3ef" or "#8752b5")
      vg.setLineWidth(1 + p * 3)
      vg.beginPath()
      vg.moveTo(x + 3, y + 6)
      vg.bezierCurveTo(x - 6, y + 4, x + 5, y - 5, x - 2, y - 2)
      vg.stroke()
      vg.pop()
    end
  end

  for i = 0, 7 do
    local p = (t * 0.006 + i / 8) % 1
    local a = t * 0.026 + i * 2.39996
    local isFront = math_sin(a) > 0
    if isFront == (front and true or false) then
      local x = math_cos(a) * (19 + p * 5)
      local y = 15 - p * 32 + math_sin(a) * 4
      vg.push()
      vg.mulAlpha(math_sin(p * math_pi) * 0.7)
      vg.setStrokeColor("#d7a7e8")
      vg.setLineWidth(0.6)
      vg.strokeCircle(x, y, 0.7 + p * 0.8)
      vg.setFillColor("#f9e7db")
      vg.fillRect(x - 0.3, y - 0.7, 0.6, 0.6)
      vg.pop()
    end
  end

  vg.pop()
end

function M.drawValeriaReactiveCloth(clipFn, t, pressure, detailed, bob, sway)
  if not (pressure > 0) then return end
  vg.clip(clipFn, function()
    vg.push()
    vg.mulAlpha(pressure)
    local fold = vg.linearGradient(-14, 0, 4, 8, {
      { 0.0, "#614b8066" },
      { 0.45, "#94cbb633" },
      { 0.65, "#101b2544" },
      { 1.0, "#c78be466" }
    })
    vg.setFillGradient(fold)
    vg.fillRect(-20, bob, 25, 20)

    vg.setStrokeColor("#bea67f")
    vg.setLineWidth(detailed and 0.3 or 0.5)
    vg.beginPath()
    for i = 0, 2 do
      local x = -5 + i * 2
      vg.moveTo(x, 3 + bob)
      vg.lineTo(x - 3 - sway * 0.3, 9 + bob)
      vg.lineTo(x - 2 - sway * 0.4, 11 + bob)
      vg.lineTo(x - 5 - sway * 0.5, 16 + bob)
    end
    vg.stroke()

    if detailed then
      vg.setStrokeColor("#99b9a644")
      vg.setLineWidth(0.22)
      vg.beginPath()
      for i = 0, 15 do
        vg.moveTo(-18, 2 + bob + i)
        vg.lineTo(2, 4 + bob + i)
      end
      vg.stroke()
    end

    vg.setFillColor("#eed1fb")
    for i = 0, 2 do
      local p = (t * 0.015 + i / 3) % 1
      vg.fillRect(-5 + i * 2 - p * 5 - sway * 0.3, 3 + bob + p * 13, 0.6, 1)
    end
    vg.pop()
  end)
end

function M.drawValeriaPressureRig(t, pressure, detailed)
  if not (pressure > 0) then return end
  vg.push()
  vg.mulAlpha(pressure)

  local metal = vg.linearGradient(-4, 0, 3, 1, {
    { 0.0, "#75483f" },
    { 0.35, "#c79269" },
    { 0.5, "#ffe0b2" },
    { 0.7, "#967257" },
    { 1.0, "#533b45" }
  })
  vg.setFillGradient(metal)
  for i = 0, 2 do
    vg.fillRect(-3.8, -5.8 + i * 6.3, 6.8, 1.1)
  end

  vg.setStrokeColor("#ecb0ea")
  vg.setLineWidth(0.6)
  vg.beginPath()
  vg.moveTo(-2.8, -4.3)
  vg.lineTo(-2.8, 6.3)
  vg.stroke()

  local function buildHose()
    vg.beginPath()
    vg.moveTo(1.5, -8.5)
    vg.bezierCurveTo(7, -10, 8, -4, 5.5, -2)
    vg.lineTo(5.5, 4)
  end

  vg.setStrokeColor("#201725")
  vg.setLineWidth(2.4)
  buildHose()
  vg.stroke()

  vg.setStrokeGradient(metal)
  vg.setLineWidth(1.2)
  vg.stroke()

  vg.setStrokeGradient(nil)
  vg.setStrokeColor("#eed0f6")
  vg.setLineWidth(0.35)
  vg.stroke()

  if detailed then
    vg.setStrokeColor("#664351")
    vg.setLineWidth(0.35)
    vg.beginPath()
    for i = 0, 4 do
      vg.moveTo(4.5, -0.8 + i)
      vg.lineTo(6.5, -0.8 + i)
    end
    vg.stroke()
  end

  local lift = 0.4 + (math_sin(t * 0.19) * 0.5 + 0.5) * 1.2
  vg.setFillColor("#e9b5ef")
  vg.fillRect(-2, -10 - lift, 2.8, lift)
  vg.setFillGradient(metal)
  vg.fillRect(-2.8, -11 - lift, 4.5, 1)

  vg.pop()
end

function M.drawValeriaRespirator(bob, pressure, detailed)
  if not (pressure > 0) then return end
  vg.push()
  vg.translate(0, bob)
  vg.mulAlpha(pressure)

  local brass = vg.linearGradient(-4, -9, 5, -5, {
    { 0.0, "#835443" },
    { 0.45, "#efd0a2" },
    { 0.65, "#b78a68" },
    { 1.0, "#68453d" }
  })

  vg.setStrokeColor("#624b40")
  vg.setLineWidth(1)
  vg.beginPath()
  vg.moveTo(-4.5, -9.4)
  vg.lineTo(1, -7)
  vg.stroke()

  vg.setFillColor("#253630")
  vg.setStrokeGradient(brass)
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(-1, -8.1)
  vg.lineTo(5.5, -8.1)
  vg.lineTo(5.5, -5.4)
  vg.lineTo(1.4, -4.5)
  vg.lineTo(-1.5, -6)
  vg.closePath()
  vg.fill()
  vg.stroke()

  vg.setStrokeGradient(nil)
  vg.setFillGradient(brass)
  vg.fillEllipse(-0.6, -6.7, 2.1, 1.8, -0.25)

  vg.setFillColor("#30282f")
  vg.fillEllipse(-0.6, -6.7, 1.4, 1.2, -0.25)

  vg.setStrokeColor("#ceabb1")
  vg.setLineWidth(0.4)
  vg.beginPath()
  for i = 0, 2 do
    vg.moveTo(-1.4 + i * 0.7, -7.2)
    vg.lineTo(-1.6 + i * 0.7, -6.1)
  end
  vg.stroke()

  vg.setStrokeGradient(brass)
  vg.setLineWidth(0.65)
  vg.strokeEllipse(3.5, -9.8, 2.7, 2.1, -0.1)

  vg.setStrokeGradient(nil)
  vg.setStrokeColor("#d2f3e699")
  vg.setLineWidth(0.35)
  vg.beginPath()
  vg.ellipse(3.5, -9.8, 2.2, 1.6, -0.1, math_pi, math_pi * 1.6)
  vg.stroke()

  vg.setFillColor("#a2c8bb")
  vg.fillRect(3.6, -6.5, 1.1, 0.6)

  if detailed then
    vg.setFillColor("#f9e3c2")
    vg.fillRect(5.3, -9.2, 0.35, 0.4)
    vg.fillRect(2.1, -5.4, 0.4, 0.35)
    vg.setStrokeColor("#a2826e")
    vg.setLineWidth(0.25)
    vg.beginPath()
    vg.moveTo(1.8, -7.3)
    vg.lineTo(3.9, -7.5)
    vg.moveTo(1.8, -6.6)
    vg.lineTo(3, -6.7)
    vg.stroke()
  end

  vg.pop()
end

local function flaskPath()
  vg.beginPath()
  vg.moveTo(-1.8, -6)
  vg.lineTo(1.8, -6)
  vg.lineTo(1.8, -3.5)
  vg.lineTo(5.5, 3.8)
  vg.quadraticCurveTo(6, 5.4, 4, 5.6)
  vg.lineTo(-4, 5.6)
  vg.quadraticCurveTo(-6, 5.4, -5.5, 3.8)
  vg.lineTo(-1.8, -3.5)
  vg.closePath()
end

function M.drawValeriaVolatileFlask(t, pressure, evolved, detailed)
  vg.push()
  vg.setLineJoin("round")
  local halo = vg.radialGradient(0, 1, 1, 0, 1, 10, {
    { 0.0, "#d293ee55" },
    { 1.0, "#853db500" }
  })
  vg.mulAlpha(pressure)
  vg.setFillGradient(halo)
  vg.fillCircle(0, 1, 10)
  vg.pop()

  vg.push()
  vg.setLineJoin("round")
  local glass = vg.linearGradient(-6, -2, 6, 3, {
    { 0.0, "#33424e" },
    { 0.18, "#a9bec9" },
    { 0.32, "#3c364f" },
    { 0.78, "#29273f" },
    { 1.0, "#b8dad4" }
  })
  flaskPath()
  vg.setFillGradient(glass)
  vg.fill()
  vg.setStrokeColor("#d4b4ca")
  vg.setLineWidth(0.65)
  vg.stroke()

  vg.clip(function()
    flaskPath()
    vg.fill()
  end, function()
    local liquid = vg.linearGradient(0, -1, 0, 6, {
      { 0.0, evolved and "#e0b8fb" or "#de9bea" },
      { 0.25, evolved and "#9e80ee" or "#ab4fc7" },
      { 1.0, "#532566" }
    })
    local slosh = math_sin(t * 0.14) * 0.6
    vg.setFillGradient(liquid)
    vg.beginPath()
    vg.moveTo(-6, -0.8 + slosh)
    vg.quadraticCurveTo(0, -1.5 - slosh, 6, -0.8 - slosh)
    vg.lineTo(6, 7)
    vg.lineTo(-6, 7)
    vg.closePath()
    vg.fill()

    vg.setStrokeColor("#f5d6ff")
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(-4, -0.8 + slosh)
    vg.quadraticCurveTo(0, -1.5 - slosh, 4, -0.8 - slosh)
    vg.stroke()

    vg.setStrokeColor("#efd3f1")
    vg.setLineWidth(0.4)
    local count = detailed and 6 or 3
    for i = 0, count - 1 do
      local p = (t * 0.018 + i * 0.173) % 1
      local x = math_sin(i * 2.4) * 3
      vg.strokeCircle(x, 4.8 - p * 5.2, 0.25 + p * 0.35)
    end

    vg.setFillColor("#f0e5ff33")
    vg.beginPath()
    vg.moveTo(-1.2, -5.5)
    vg.lineTo(-3, 5.7)
    vg.lineTo(-1.5, 5.7)
    vg.lineTo(0, -5.5)
    vg.closePath()
    vg.fill()
  end)

  vg.setStrokeColor("#f3eee2")
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(-2.9, -1.5)
  vg.lineTo(-4.7, 3.5)
  vg.moveTo(4.7, 3.8)
  vg.lineTo(4.2, 4.6)
  vg.stroke()

  local brass = vg.linearGradient(-5, 0, 5, 1, {
    { 0.0, "#7c5145" },
    { 0.4, "#f0cea1" },
    { 1.0, "#aa7557" }
  })
  vg.setFillGradient(brass)
  vg.fillRect(-2.4, -6.1, 4.8, 1.2)
  vg.fillRect(-1.7, -8, 3.4, 1.9)

  vg.setStrokeGradient(brass)
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(-2, -4)
  vg.lineTo(-4.7, 3.9)
  vg.lineTo(-3.8, 5.6)
  vg.lineTo(3.8, 5.6)
  vg.lineTo(4.7, 3.9)
  vg.lineTo(2, -4)
  vg.stroke()
  vg.setStrokeGradient(nil)

  distillationMark(0.6, 1.6, 0.43, "#f9dfba")

  if detailed then
    vg.setStrokeColor("#e4c5e9aa")
    vg.setLineWidth(0.25)
    vg.beginPath()
    for i = 0, 3 do
      vg.moveTo(2.4 + i * 0.3, i)
      vg.lineTo(3.1 + i * 0.3, i)
    end
    vg.stroke()
  end

  vg.pop()
end

return M
