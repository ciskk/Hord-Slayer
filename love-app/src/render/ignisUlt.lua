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

M.CFG = {
  totalDuration = 144,   -- 2.4s at 60Hz
  ignitionFrames = 14,   -- 0.23s wings unfurl + 360 push + charge
  fadeFrames = 10,       -- 0.17s beam pinch & ash dissolve
  beamLength = 540,
  beamHalfWidth = 30,
  pushRadius = 115,
  tickInterval = 9,      -- ~13 ticks across 120 beam frames
  moveSpeedMult = 0.40,  -- 60% slower during ULT
  cooldownMax = 450,     -- 7.5s base cooldown
}

local TRAIL_LIFE = 68
local SPACING = 16
local beamQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local plumeQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }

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

function M.triggerPhoenixIgnition(x, y, facing)
  addBurst(x, y, facing or 1, true)
end

function M.addBeamScorchMark(x, y, angle)
  local mark = trail[trailCursor]
  trailCursor = (trailCursor % #trail) + 1
  mark.x = x
  mark.y = y + 10
  mark.angle = angle or 0
  mark.life = 54
  mark.variant = math_abs(math_floor(x * 0.31 + y * 0.17)) % #crackShapes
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

-- Convex tapered feather plume helper (zero allocations, zero push/pop churn)
local function drawFlamePlume(ox, oy, ang, len, halfW, r, g, b, a)
  local ca, sa = math_cos(ang), math_sin(ang)
  local nx, ny = -sa, ca
  local mx = ox + ca * (len * 0.48)
  local my = oy + sa * (len * 0.48)
  local tx = ox + ca * len
  local ty = oy + sa * len
  plumeQuad[1][1], plumeQuad[1][2] = ox + nx * (halfW * 0.45), oy + ny * (halfW * 0.45)
  plumeQuad[2][1], plumeQuad[2][2] = mx + nx * halfW, my + ny * halfW
  plumeQuad[3][1], plumeQuad[3][2] = tx, ty
  plumeQuad[4][1], plumeQuad[4][2] = mx - nx * (halfW * 0.65), my - ny * (halfW * 0.65)
  vg.setFillColor(r, g, b, a)
  vg.fillPolygon(plumeQuad)
end

local WING_ANGLES = { -0.95, -0.56, -0.18, 0.22 }
local WING_LENGTHS = { 29.0, 26.5, 21.5, 15.0 }
local WING_WIDTHS = { 4.2, 4.0, 3.4, 2.7 }

-- Layered Phoenix flame wings unfurling behind Ignis during Julgamento Solar (local hero space)
function M.drawPhoenixWings(age, totalDuration, bob, tFrame)
  local total = totalDuration or M.CFG.totalDuration
  if age < 0 or age >= total then return end
  bob = bob or 0
  tFrame = tFrame or 0

  local openP
  local alphaMul = 1.0
  if age < M.CFG.ignitionFrames then
    local p = age / M.CFG.ignitionFrames
    local e = 1 - (1 - p) ^ 3
    openP = e * 1.10 - (p > 0.72 and ((p - 0.72) / 0.28) * 0.10 or 0)
    alphaMul = math_min(1, p * 2.2)
  elseif age > total - M.CFG.fadeFrames then
    local f = math_max(0, (total - age) / M.CFG.fadeFrames)
    openP = 0.85 + f * 0.15
    alphaMul = f
  else
    openP = 1.0 + math_sin(tFrame * 0.22) * 0.055
  end

  local flap = math_sin(tFrame * 0.24) * 0.065
  vg.push()
  vg.translate(-1.5, -2.5 + bob)
  vg.mulAlpha(alphaMul)

  for sideIdx = 1, 2 do
    local side = (sideIdx == 1) and -1 or 1
    local sx = (side == -1) and 1.12 or 0.90
    local ox = side * 2.8
    local oy = 0

    for pIdx = 1, 4 do
      local baseAng = WING_ANGLES[pIdx] + flap * (1 + (pIdx - 1) * 0.15)
      local ang = (side == 1) and baseAng or (math_pi - baseAng)
      local len = WING_LENGTHS[pIdx] * openP * sx
      local hw = WING_WIDTHS[pIdx] * (0.6 + openP * 0.4)

      drawFlamePlume(ox, oy, ang, len, hw * 1.15, 143/255, 17/255, 30/255, 0.78)
      drawFlamePlume(ox, oy, ang, len * 0.86, hw * 0.88, 230/255, 92/255, 30/255, 0.88)
      drawFlamePlume(ox, oy, ang, len * 0.68, hw * 0.56, 245/255, 188/255, 56/255, 0.94)
      drawFlamePlume(ox, oy, ang, len * 0.44, hw * 0.25, 1.0, 245/255, 204/255, 0.96)
    end

    -- Subtle diamond ash sparks drifting off wingtips
    for e = 0, 2 do
      local ep = ((tFrame * 0.45 + e * 7 + sideIdx * 5) % 24) / 24
      local refAng = (side == 1) and WING_ANGLES[e + 1] or (math_pi - WING_ANGLES[e + 1])
      local dist = (WING_LENGTHS[e + 1] * 0.78 + ep * 9.0) * openP * sx
      local ex = ox + math_cos(refAng) * dist
      local ey = oy + math_sin(refAng) * dist - ep * 6.0
      local sAlpha = math_sin(ep * math_pi) * 0.9
      if e == 0 then
        vg.setFillColor(1.0, 243/255, 196/255, sAlpha)
      else
        vg.setFillColor(1.0, 174/255, 66/255, sAlpha)
      end
      vg.beginPath()
      vg.moveTo(ex, ey - 1.1); vg.lineTo(ex + 0.65, ey); vg.lineTo(ex, ey + 1.1); vg.lineTo(ex - 0.65, ey)
      vg.closePath()
      vg.fill()
    end
  end
  vg.pop()
end

-- Continuous Solar Plasma Beam (world or preview space, zero per-frame allocations)
function M.drawSolarBeam(originX, originY, angle, length, halfWidth, openScale, tFrame, isEvolved)
  if openScale <= 0.02 or length <= 4 then return end
  tFrame = tFrame or 0
  local wScale = math_max(0.05, math_min(1.25, openScale))
  local hw = halfWidth * wScale
  local segs = 5
  local segLen = length / segs

  vg.push()
  vg.translate(originX, originY)
  vg.rotate(angle)

  -- Muzzle back-bloom
  vg.setFillColor(isEvolved and "#ff4d2e44" or "#ff7a2240")
  vg.fillEllipse(2, 0, hw * 1.15, hw * 1.38, 0, 18)

  -- Layer 1: Outer thermal corona (segmented convex quads with sinusoidal shimmer)
  for s = 0, segs - 1 do
    local x0 = s * segLen
    local x1 = x0 + segLen + 1
    local f0 = s / segs
    local f1 = (s + 1) / segs
    local tip0 = (f0 > 0.88) and (1 - (f0 - 0.88) / 0.12 * 0.45) or 1.0
    local tip1 = (f1 > 0.88) and (1 - (f1 - 0.88) / 0.12 * 0.45) or 1.0
    local w0 = hw * (1.16 + math_sin(tFrame * 0.55 - s * 1.1) * 0.10) * tip0
    local w1 = hw * (1.16 + math_sin(tFrame * 0.55 - (s + 1) * 1.1) * 0.10) * tip1

    beamQuad[1][1], beamQuad[1][2] = x0, -w0
    beamQuad[2][1], beamQuad[2][2] = x1, -w1
    beamQuad[3][1], beamQuad[3][2] = x1, w1
    beamQuad[4][1], beamQuad[4][2] = x0, w0
    vg.setFillColor(isEvolved and 214/255 or 230/255, isEvolved and 48/255 or 92/255, isEvolved and 49/255 or 30/255, 0.36)
    vg.fillPolygon(beamQuad)

    -- Layer 2: Molten solar plasma mantle
    local m0 = hw * (0.68 + math_sin(tFrame * 0.65 - s * 1.4) * 0.08) * tip0
    local m1 = hw * (0.68 + math_sin(tFrame * 0.65 - (s + 1) * 1.4) * 0.08) * tip1
    beamQuad[1][2], beamQuad[2][2], beamQuad[3][2], beamQuad[4][2] = -m0, -m1, m1, m0
    vg.setFillColor(isEvolved and 255/255 or 243/255, isEvolved and 122/255 or 156/255, isEvolved and 51/255 or 18/255, 0.82)
    vg.fillPolygon(beamQuad)

    -- Layer 3: Incandescent white-gold fusion core
    local c0 = hw * (0.31 + math_sin(tFrame * 0.8 - s * 1.8) * 0.04) * tip0
    local c1 = hw * (0.31 + math_sin(tFrame * 0.8 - (s + 1) * 1.8) * 0.04) * tip1
    beamQuad[1][2], beamQuad[2][2], beamQuad[3][2], beamQuad[4][2] = -c0, -c1, c1, c0
    vg.setFillColor(1, 244/255, 196/255, 0.94)
    vg.fillPolygon(beamQuad)

    local i0 = hw * 0.14 * tip0
    local i1 = hw * 0.14 * tip1
    beamQuad[1][2], beamQuad[2][2], beamQuad[3][2], beamQuad[4][2] = -i0, -i1, i1, i0
    vg.setFillColor(1, 1, 1, 0.98)
    vg.fillPolygon(beamQuad)
  end

  -- Rounded radiant tip flare
  vg.setFillColor(1, 159/255, 67/255, 0.55)
  vg.fillEllipse(length, 0, hw * 0.72, hw * 0.62, 0, 14)
  vg.setFillColor(1, 1, 232/255, 0.9)
  vg.fillEllipse(length - 2, 0, hw * 0.35, hw * 0.28, 0, 12)

  -- Layer 4: Solar Ignition Seal at muzzle + 5 sliding elliptical shock rings + streaking sparks
  vg.setFillColor("#fff6d4")
  vg.fillEllipse(4, 0, hw * 0.52, hw * 0.72, 0, 14)
  vg.setStrokeColor(1, 235/255, 150/255, 0.92)
  vg.setLineWidth(math_max(1.2, hw * 0.09))
  vg.strokeEllipse(2, 0, hw * 0.38, hw * 1.15, 0, 20)
  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(math_max(0.8, hw * 0.05))
  vg.strokeEllipse(2, 0, hw * 0.22, hw * 0.85, 0, 18)

  -- 4 rotating cross-rays at muzzle
  local rayRot = tFrame * 0.14
  vg.setStrokeColor(1, 245/255, 200/255, 0.85)
  vg.setLineWidth(math_max(0.9, hw * 0.06))
  vg.beginPath()
  for r = 0, 3 do
    local ra = rayRot + r * (math_pi * 0.5)
    local r0 = hw * 0.35
    local r1 = hw * 1.25
    vg.moveTo(2 + math_cos(ra) * r0 * 0.35, math_sin(ra) * r0)
    vg.lineTo(2 + math_cos(ra) * r1 * 0.35, math_sin(ra) * r1)
  end
  vg.stroke()

  local ringTravel = math_max(20, length - 30)
  for k = 0, 4 do
    local dist = (tFrame * 14 + k * (ringTravel / 5)) % ringTravel
    local rx = 12 + dist
    local prog = dist / ringTravel
    local ringFade = math_sin((1 - prog * 0.7) * math_pi * 0.5) * (1 - prog * 0.45)
    vg.setStrokeColor(1, 232/255, 148/255, ringFade * 0.85)
    vg.setLineWidth(math_max(1.0, hw * 0.085 * (1 - prog * 0.3)))
    vg.strokeEllipse(rx, 0, hw * 0.26, hw * (0.95 + prog * 0.28), 0, 18)
  end

  -- 6 streaking bright diamond sparks along beam flanks
  for k = 0, 5 do
    local sp = ((tFrame * 0.065 + k * 0.17) % 1)
    local sx = 10 + sp * (length - 18)
    local side = (k % 2 == 0) and 1 or -1
    local sy = side * hw * (0.55 + (k % 3) * 0.24) + math_sin(tFrame * 0.3 + k * 2.1) * (hw * 0.14)
    local sFade = math_sin(sp * math_pi)
    vg.setFillColor(1, 248/255, 210/255, sFade * 0.92)
    vg.beginPath()
    vg.moveTo(sx + hw * 0.28, sy)
    vg.lineTo(sx, sy + hw * 0.10)
    vg.lineTo(sx - hw * 0.22, sy)
    vg.lineTo(sx, sy - hw * 0.10)
    vg.closePath()
    vg.fill()
  end

  vg.pop()
end

function M.drawActiveSolarBeam(player, tFrame)
  if not player or (player.ignisBeamTimer or 0) <= 0 then return end
  local maxT = player.ignisBeamMax or M.CFG.totalDuration
  local age = maxT - player.ignisBeamTimer
  local ang = player.ignisBeamAngle or 0
  local sc = player.scale or 1
  local ox = player.x + math_cos(ang) * 16 * sc
  local oy = player.y - 16 * sc + math_sin(ang) * 12 * sc

  if age < M.CFG.ignitionFrames then
    local p = age / M.CFG.ignitionFrames
    local r = (10 + p * 18) * (1 - (p > 0.78 and (p - 0.78) / 0.22 * 0.35 or 0))
    vg.push()
    vg.translate(ox, oy)
    vg.setFillColor(1, 130/255, 40/255, 0.35 + p * 0.3)
    vg.fillCircle(0, 0, r * 1.35, 16)
    vg.setFillColor(1, 224/255, 110/255, 0.85)
    vg.fillCircle(0, 0, r * 0.65, 14)
    vg.setFillColor("#ffffff")
    vg.fillCircle(0, 0, r * 0.30, 10)
    vg.setStrokeColor(1, 240/255, 175/255, 0.8)
    vg.setLineWidth(1.4)
    vg.strokeCircle(0, 0, r * (1.8 - p * 0.9), 20)
    vg.pop()
    return
  end

  local fireAge = age - M.CFG.ignitionFrames
  local openScale = 1.0
  if fireAge < 5 then
    local fp = fireAge / 5
    openScale = 0.2 + fp * 0.95
  elseif age > maxT - M.CFG.fadeFrames then
    openScale = math_max(0, (maxT - age) / M.CFG.fadeFrames)
  end
  M.drawSolarBeam(ox, oy, ang, M.CFG.beamLength, M.CFG.beamHalfWidth, openScale, tFrame, not not player.evolvedStaff)
end

return M
