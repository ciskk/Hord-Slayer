-- Ignis Passo Igneo (ULT): bounded, reusable world-space cosmetics. Times are 60 Hz frames.
local vg = require("src.render.vg")

local math_sin = math.sin
local math_cos = math.cos
local math_atan2 = math.atan2
local math_sqrt = math.sqrt
local math_floor = math.floor
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local TRAIL_LIFE = 68
local SPACING = 16

local crackShapes = {}
for variant = 0, 7 do
  local nodes = {}
  for i = 0, 5 do
    nodes[#nodes + 1] = -12 + i * 5
    nodes[#nodes + 1] = math_sin(i * 7.13 + variant * 2.7) * 3
  end
  crackShapes[variant + 1] = nodes
end

local trail = {}
for i = 1, 28 do
  trail[i] = { x = 0, y = 0, angle = 0, life = 0, variant = 0 }
end

local bursts = {}
for i = 1, 6 do
  bursts[i] = { x = 0, y = 0, facing = 1, arrival = false, life = 0, maxLife = 0 }
end

local trailCursor = 1
local burstCursor = 1
local lastX, lastY, carry = 0, 0, 0
local tracking = false

local function addBurst(x, y, facing, arrival)
  local b = bursts[burstCursor]
  burstCursor = (burstCursor % #bursts) + 1
  b.x = x
  b.y = y
  b.facing = facing or 1
  b.arrival = arrival or false
  local life = arrival and 54 or 42
  b.life = life
  b.maxLife = life
end

function M.beginIgnisStep(x, y, facing)
  lastX = x
  lastY = y
  carry = 0
  tracking = true
  addBurst(x, y, facing or 1, false)
end

function M.traceIgnisStep(x, y, finished, facing)
  if not tracking then return end
  local dx = x - lastX
  local dy = y - lastY
  local distance = math_sqrt(dx * dx + dy * dy)
  if distance > 0.001 then
    local angle = math_atan2(dy, dx)
    local offset = SPACING - carry
    local n = 0
    while offset <= distance and n < #trail do
      local mark = trail[trailCursor]
      trailCursor = (trailCursor % #trail) + 1
      mark.x = lastX + dx * offset / distance
      mark.y = lastY + dy * offset / distance + 12
      mark.angle = angle
      mark.life = TRAIL_LIFE
      mark.variant = math_abs(math_floor(mark.x * 0.31 + mark.y * 0.17)) % #crackShapes
      n = n + 1
      offset = offset + SPACING
    end
    carry = (carry + distance) % SPACING
  end
  lastX = x
  lastY = y
  if finished then
    addBurst(x, y, facing or 1, true)
    tracking = false
  end
end

function M.clearIgnisStepEffects()
  for i = 1, #trail do trail[i].life = 0 end
  for i = 1, #bursts do bursts[i].life = 0 end
  trailCursor = 1
  burstCursor = 1
  carry = 0
  tracking = false
end

function M.updateIgnisStepEffects(dt60)
  for i = 1, #trail do
    local l = trail[i].life - dt60
    trail[i].life = l > 0 and l or 0
  end
  for i = 1, #bursts do
    local l = bursts[i].life - dt60
    bursts[i].life = l > 0 and l or 0
  end
end

local function isVisible(effect, left, right, top, bottom, margin)
  if effect.life <= 0 then return false end
  if left == nil then return true end
  return not (effect.x + margin < left or effect.x - margin > right or effect.y + margin < top or effect.y - margin > bottom)
end

function M.drawIgnisHeatRing(x, y, age, arrival)
  if age < 0 or age >= 20 then return end
  local p = age / 20
  local radius = 8 + math_sin(p * math_pi / 2) * (arrival and 70 or 46)
  vg.push()
  vg.translate(x, y)
  vg.mulAlpha((1 - p) * (1 - p))
  vg.setFillColor("#ff682a33")
  vg.fillEllipse(0, 0, radius, radius * 0.62, 0)
  vg.setStrokeColor("#bf3924")
  vg.setLineWidth(7 * (1 - p) + 1)
  vg.strokeEllipse(0, 0, radius, radius * 0.62, 0)
  vg.setStrokeColor("#ffc06a")
  vg.setLineWidth(2.5 * (1 - p) + 0.5)
  vg.strokeEllipse(0, 0, radius, radius * 0.62, 0)
  vg.pop()
end

function M.drawIgnisStepGround(left, right, top, bottom)
  for i = 1, #trail do
    local mark = trail[i]
    if isVisible(mark, left, right, top, bottom, 40) then
      local age = TRAIL_LIFE - mark.life
      local fade = math_min(1, mark.life / 30)
      vg.push()
      vg.translate(mark.x, mark.y)
      vg.rotate(mark.angle)
      vg.mulAlpha(fade)
      vg.setFillColor("#23171599")
      vg.fillEllipse(0, 0, 17, 9, 0)
      vg.setLineJoin("round")
      vg.setLineCap("round")
      local nodes = crackShapes[mark.variant + 1]
      local sign = (mark.variant % 2 == 1) and 1 or -1

      local function strokeCrack(color, lw)
        vg.setStrokeColor(color)
        vg.setLineWidth(lw)
        vg.beginPath()
        vg.moveTo(nodes[1], nodes[2])
        for n = 3, #nodes, 2 do
          vg.lineTo(nodes[n], nodes[n + 1])
        end
        vg.moveTo(nodes[5], nodes[6])
        vg.lineTo(nodes[5] + 3, sign * (6 + mark.variant * 0.4))
        vg.lineTo(nodes[5] + 1, sign * (9 + mark.variant * 0.5))
        if mark.variant % 3 == 0 then
          vg.moveTo(nodes[9], nodes[10])
          vg.lineTo(nodes[9] - 3, -sign * 6)
        end
        vg.stroke()
      end

      strokeCrack("#160f13", 4)
      strokeCrack("#ab3624", 2.6)
      vg.mulAlpha(0.75 + math_sin(age * 0.19) * 0.15)
      strokeCrack("#ff963e", 1.2)
      vg.mulAlpha(math_max(0.15, 1 - age / TRAIL_LIFE))
      strokeCrack("#ffe8ab", 0.45)
      vg.pop()
    end
  end
  for i = 1, #bursts do
    local b = bursts[i]
    if isVisible(b, left, right, top, bottom, 100) then
      M.drawIgnisHeatRing(b.x, b.y + 12, b.maxLife - b.life, b.arrival)
    end
  end
end

function M.drawIgnisFlame(x, y, width, height, sway, color)
  vg.setFillColor(color)
  vg.beginPath()
  vg.moveTo(x - width, y)
  vg.bezierCurveTo(x - width, y - height * 0.45, x + sway - width * 0.5, y - height * 0.6, x + sway, y - height)
  vg.bezierCurveTo(x + sway + width * 0.3, y - height * 0.55, x + width, y - height * 0.3, x + width, y)
  vg.quadraticCurveTo(x, y + width * 0.4, x - width, y)
  vg.fill()
end

function M.drawIgnisResidualFire(x, y, radius, fade, t)
  vg.push()
  vg.translate(x, y)
  vg.mulAlpha(fade * 0.65)
  vg.setFillColor("#261619")
  vg.fillEllipse(0, 0, radius, radius * 0.65, 0)
  vg.setStrokeColor("#b64b2b")
  vg.setLineWidth(1.2)
  vg.beginPath()
  for i = 0, 4 do
    local a = i * TAU / 5 + x * 0.01
    vg.moveTo(math_cos(a) * radius * 0.3, math_sin(a) * radius * 0.2)
    vg.lineTo(math_cos(a + 0.2) * radius * 0.55, math_sin(a + 0.2) * radius * 0.38)
    vg.lineTo(math_cos(a) * radius * 0.88, math_sin(a) * radius * 0.58)
  end
  vg.stroke()
  for i = 0, 1 do
    local fx = (i == 1 and 1 or -1) * radius * 0.4
    local fy = math_sin(x + i) * radius * 0.22
    local sway = math_sin(t * 0.17 + x + i * 2) * 3
    local h = (8 + math_sin(t * 0.23 + y + i) * 2) * fade
    M.drawIgnisFlame(fx, fy, 3.5, h, sway, "#ee692f")
    M.drawIgnisFlame(fx, fy, 1.5, h * 0.6, sway * 0.5, "#ffca79")
  end
  vg.pop()
end

local function drawThermalAfterimage(age, facing)
  vg.push()
  vg.scale(facing, 1)
  vg.mulAlpha(math_max(0, 1 - age / 36) * 0.65)
  vg.translate(math_sin(age * 0.31) * 0.7, -age * 0.045)
  vg.setFillColor("#ff883c")
  vg.setStrokeColor("#ffd090")
  vg.setLineWidth(0.8)
  vg.beginPath()
  vg.moveTo(-5, -5)
  vg.lineTo(-16, 17)
  vg.lineTo(-8, 13)
  vg.lineTo(-10, 19)
  vg.lineTo(4, 14)
  vg.lineTo(8, 1)
  vg.lineTo(5, -6)
  vg.closePath()
  vg.fill()
  vg.stroke()
  vg.fillEllipse(0, -10, 6.8, 8, -0.15)
  vg.beginPath()
  vg.moveTo(-7, 16)
  vg.lineTo(-2, -10)
  vg.lineTo(-12, -23)
  vg.stroke()
  vg.fillCircle(-12, -25, 3.5)
  vg.pop()
end

function M.drawIgnisStepBurst(x, y, age, arrival, facing)
  local life = arrival and 54 or 42
  if age < 0 or age >= life then return end
  vg.push()
  vg.translate(x, y)
  if not arrival then
    drawThermalAfterimage(age, facing or 1)
  end
  if arrival then
    for ring = 0, 2 do
      local p = (age - ring * 4) / (life - ring * 4)
      if p >= 0 and p < 1 then
        vg.push()
        vg.mulAlpha(math_sin(math_pi * p) * 0.55)
        vg.setStrokeColor("#171319")
        vg.setLineWidth(6 * (1 - p) + 2)
        vg.beginPath()
        for arc = 0, 4 do
          local a = arc * TAU / 5 + ring * 0.5 + p * 0.25
          local rx = 13 + p * (48 + ring * 4)
          local ry = rx * 0.36
          vg.moveTo(math_cos(a) * rx, 10 - p * 30 + math_sin(a) * ry)
          vg.ellipse(0, 10 - p * 30, rx, ry, 0, a, a + 0.87)
        end
        vg.stroke()
        vg.pop()
      end
    end
  end
  vg.mulAlpha(math_min(1, (life - age) / 20))
  vg.setStrokeColor("#ffbb66")
  vg.setLineWidth(1.1)
  vg.beginPath()
  local count = arrival and 18 or 16
  for i = 0, count - 1 do
    local a = i * 2.39996
    local speed = 1.1 + (i % 4) * 0.3
    local distance = 6 + speed * age * (1 - age / (life * 1.6))
    local px = math_cos(a) * distance
    local py = 10 + math_sin(a) * distance * 0.55 - (arrival and (age * (0.45 + (i % 3) * 0.14)) or 0)
    vg.moveTo(px, py)
    vg.lineTo(px - math_cos(a) * 3, py + (arrival and 2.5 or (-math_sin(a) * 2)))
  end
  vg.stroke()
  vg.pop()
end

function M.drawIgnisStepAir(left, right, top, bottom)
  for i = 1, #trail do
    local mark = trail[i]
    if isVisible(mark, left, right, top, bottom, 40) then
      local age = TRAIL_LIFE - mark.life
      vg.push()
      vg.translate(mark.x, mark.y)
      vg.mulAlpha(math_min(1, mark.life / 36) * 0.8)
      local sway = math_sin(age * 0.24 + (i - 1) * 2.1) * 3
      local height = (9 + math_sin(age * 0.33 + (i - 1)) * 3) * math_min(1, mark.life / 35)
      M.drawIgnisFlame(0, 0, 5, height, sway, "#ed582b")
      M.drawIgnisFlame(0, 0, 2.5, height * 0.65, sway * 0.6, "#ffd17c")
      vg.setFillColor("#ffd9a0")
      local p = ((age + (i - 1) * 7) % 30) / 30
      vg.mulAlpha(math_sin(p * math_pi))
      vg.fillRect(sway * 2, -p * 25, 1.2, 1.8)
      vg.pop()
    end
  end
  for i = 1, #bursts do
    local b = bursts[i]
    if isVisible(b, left, right, top, bottom, 100) then
      M.drawIgnisStepBurst(b.x, b.y, b.maxLife - b.life, b.arrival, b.facing)
    end
  end
end

return M
