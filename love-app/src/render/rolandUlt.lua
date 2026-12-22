-- Sir Roland ULT visuals: Holy Charge Barrier & Shockwaves.
local vg = require("src.render.vg")

local math_cos = math.cos
local math_sin = math.sin
local math_abs = math.abs
local math_atan2 = math.atan2
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

function M.drawRolandBarrier(dx, dy, age, bob)
  bob = bob or 0
  local pulse = math_sin(age * 0.32) * 0.5 + 0.5
  vg.push()
  vg.translate(dx * 23, dy * 20 - 3 + bob * 0.25)
  vg.scale(0.55 + math_abs(dy) * 0.45, 1)
  vg.setLineJoin("round")

  vg.beginPath()
  vg.moveTo(0, -21); vg.lineTo(15, -15); vg.lineTo(13, 6)
  vg.quadraticCurveTo(10, 15, 0, 22, 10)
  vg.quadraticCurveTo(-10, 15, -13, 6, 10)
  vg.lineTo(-15, -15)
  vg.closePath()

  vg.setFillColor(240/255, 181/255, 48/255, 0.16)
  vg.fill()
  vg.setStrokeColor(249/255, 190/255, 61/255, 0.18)
  vg.setLineWidth(7)
  vg.stroke()
  vg.setStrokeColor("#eabd59")
  vg.setLineWidth(1.8)
  vg.stroke()
  vg.setStrokeColor(1, 248/255, 213/255, 0.65 + pulse * 0.3)
  vg.setLineWidth(0.65)
  vg.stroke()

  vg.beginPath()
  vg.moveTo(0, -17); vg.lineTo(11, -12); vg.lineTo(9, 5)
  vg.lineTo(0, 16); vg.lineTo(-9, 5); vg.lineTo(-11, -12)
  vg.closePath()
  vg.setStrokeColor(1, 224/255, 141/255, 0.65)
  vg.setLineWidth(0.7)
  vg.stroke()

  -- Raised cross, sun boss and paired oath runes
  vg.beginPath()
  vg.moveTo(0, -12); vg.lineTo(0, 11)
  vg.moveTo(-7, -5); vg.lineTo(7, -5)
  vg.setStrokeColor("#f4c862")
  vg.setLineWidth(3)
  vg.stroke()
  vg.setStrokeColor("#fff5ce")
  vg.setLineWidth(0.9)
  vg.stroke()

  vg.setStrokeColor("#fff5ce")
  vg.setLineWidth(0.7)
  vg.strokeCircle(0, -5, 3.8, 16)

  vg.beginPath()
  for _, side in ipairs({ -1, 1 }) do
    for i = 0, 2 do
      local x = side * (10 - i)
      local y = -7 + i * 6
      vg.moveTo(x, y - 1.8); vg.lineTo(x, y + 1.8)
      vg.moveTo(x - 1.5, y - 1); vg.lineTo(x, y); vg.lineTo(x + 1.5, y - 1)
    end
  end
  vg.setStrokeColor("#ffe3a0")
  vg.setLineWidth(0.6)
  vg.stroke()
  vg.pop()

  -- Compressed radiant air
  vg.push()
  vg.translate(dx * 8, dy * 8)
  vg.rotate(math_atan2(dy, dx))
  vg.setStrokeColor(1, 223/255, 148/255, 0.45)
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.ellipse(0, 0, 31 + pulse, 25, 0, -1.1, 1.1, false, 18)
  vg.stroke()
  vg.pop()
end

function M.drawRolandShockwave(x, y, age, radius)
  radius = radius or 76
  if age < 0 or age >= 26 then return end
  local p = age / 26
  local fade = (1 - p) ^ 2
  vg.push()
  vg.translate(x, y)
  vg.setLineJoin("round")

  for wave = 0, 1 do
    local r = (12 + radius * (1 - (1 - p) ^ 2)) * (1 - wave * 0.13)
    vg.beginPath()
    for i = 0, 48 do
      local a = i * TAU / 48
      local ripple = math_sin(a * 9 - age * 0.5 + wave) * 3 * (1 - p)
      local px = math_cos(a) * (r + ripple)
      local py = math_sin(a) * (r + ripple) * 0.8
      if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.closePath()
    vg.setStrokeColor(249/255, 186/255, 59/255, fade * 0.18)
    vg.setLineWidth(7 * (1 - p) + 1)
    vg.stroke()
    vg.setStrokeColor(1, 241/255, 194/255, fade * (wave == 1 and 0.45 or 0.9))
    vg.setLineWidth(1.3)
    vg.stroke()
  end

  vg.beginPath()
  for i = 0, 15 do
    local a = i * TAU / 16 + 0.17
    local d = 8 + p * radius * (0.65 + (i % 3) * 0.12)
    local sx = math_cos(a) * d
    local sy = math_sin(a) * d * 0.8 - math_sin(p * math_pi) * (8 + (i % 4) * 3)
    vg.moveTo(sx, sy)
    vg.lineTo(sx - math_cos(a) * (4 - p * 3), sy - math_sin(a) * 3)
  end
  vg.setStrokeColor(1, 216/255, 120/255, 1 - p)
  vg.setLineWidth(1.5)
  vg.stroke()
  vg.pop()
end

return M
