-- Sir Roland (KNIGHT) procedural GPU vector renderer + Holy Hammer model.
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local rolandUlt = require("src.render.rolandUlt")

local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_sqrt = math.sqrt
local math_atan2 = math.atan2
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local function drawConsecratedPlate(bob, t)
  vg.push()
  vg.translate(0, bob)
  for i = 0, 2 do
    local x = -5 + i * 1.5
    mat.skinLine({ { x, -13.5 }, { x - 0.5, -11 }, { x + 0.5, -8 } }, "#253040", 0.75)
    mat.skinLine({ { x + 0.45, -13.5 }, { x, -11 }, { x + 1, -8 } }, "#d9c8a2", 0.35)
    mat.skinLine({ { 5.5, -3 + i * 1.7 }, { 11.7 - i * 0.4, -1.5 + i * 1.7 } }, "#364251", 0.75)
    mat.skinLine({ { 5.5, -3.4 + i * 1.7 }, { 11.7 - i * 0.4, -1.9 + i * 1.7 } }, "#ffe1a1", 0.4)
  end
  for _, side in ipairs({ -1, 1 }) do
    mat.skinLine({ { side * 7, -3 }, { side * 6, 0 }, { side * 6, 3 } }, "#e5ba60", 0.7)
    mat.skinLine({ { side * 8, -2 }, { side * 7, 1 }, { side * 7, 3 } }, "#fff0ca", 0.35)
    mat.skinLine({ { side * 9, -3 }, { side * 10, -1 }, { side * 11, -3 } }, "#fff0bc", 0.7)
  end
  mat.skinLine({ { -1, -14 }, { 0, -12 }, { 1, -14 }, { 2, -12 }, { 3, -14 }, { 4, -12 }, { 5, -13 } }, "#ffdf85", 0.65)
  mat.skinLine({ { -1, -11.3 }, { 6, -11.3 } }, "#f5d07b", 0.7)
  vg.mulAlpha(0.5 + math_sin(t * 0.23) * 0.2)
  mat.skinLine({ { -5, -14.5 }, { 0, -15 }, { 6, -13.8 } }, "#fff9e3", 0.85)
  mat.skinLine({ { 6, -5.7 }, { 12, -4 } }, "#fff9e3", 1)
  vg.setFillColor("#fff0b9")
  vg.fillRect(-0.6, -3, 1.2, 5)
  vg.fillRect(-2, -1.7, 4, 1)
  vg.pop()
end

local GRIP_UPPER_Y = 10.6
local GRIP_LOWER_Y = 16.1
local GRIP_MID_Y = 13.5
local HEAD_CENTER_Y = -7.75
local HOLSTER_X = -3.5
local HOLSTER_Y = -5.5
local HOLSTER_ANGLE = -0.58
local HOLSTER_SCALE = 0.92
local SMEAR_STEPS = 12
local ARM_L1 = 4.8
local ARM_L2 = 4.6
local ARM_MAX_REACH = ARM_L1 + ARM_L2 - 0.005
local ARM_MIN_REACH = math_abs(ARM_L1 - ARM_L2) + 0.35
local LIGHT_X = 0.28
local LIGHT_Y = -0.96

-- Preallocated scratch buffers (zero per-frame allocations).
local smearOuterX = {}
local smearOuterY = {}
local smearInnerX = {}
local smearInnerY = {}
local smearCoreX = {}
local smearCoreY = {}
local smearQuadPts = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local atkOut = {}
local smearSample = {}
local armSegPts = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local armColsScratch = {}

local function localToWorld(tx, ty, rot, sc, lx, ly)
  local c = math_cos(rot)
  local s = math_sin(rot)
  local x = lx * sc
  local y = ly * sc
  return tx + x * c - y * s, ty + x * s + y * c
end

local function torsoToWorld(shiftX, shiftY, tilt, lx, ly)
  local dx = lx
  local dy = ly - 6
  local c = math_cos(tilt)
  local s = math_sin(tilt)
  return shiftX + dx * c - dy * s, 6 + shiftY + dx * s + dy * c
end

local function hammerLocalToWorld(gripX, gripY, hAngle, hScale, lx, ly)
  return localToWorld(gripX, gripY, hAngle, hScale, lx, ly - GRIP_MID_Y)
end

local function lerp(a, b, t)
  return a + (b - a) * t
end

local function smooth(t)
  return 0.5 - 0.5 * math_cos(t * math_pi)
end

local function clamp(v, lo, hi)
  if v < lo then return lo elseif v > hi then return hi else return v end
end

local HOLSTER_GRIP_X, HOLSTER_GRIP_Y = localToWorld(HOLSTER_X, HOLSTER_Y, HOLSTER_ANGLE, HOLSTER_SCALE, 0, GRIP_MID_Y)

-- Analytic 2-bone IK solver with pole target and explicit hand clamping.
-- Returns: elbowX, elbowY, clampedHandX, clampedHandY, forearmUx, forearmUy
local function solveArmIK(sx, sy, hx, hy, l1, l2, poleX, poleY)
  local dx = hx - sx
  local dy = hy - sy
  local dRaw = math_sqrt(dx * dx + dy * dy)
  local maxReach = l1 + l2 - 0.08
  local minReach = math_abs(l1 - l2) + 0.35

  local ux, uy
  if dRaw < 1e-4 then
    local pdx = (poleX or sx) - sx
    local pdy = (poleY or (sy + 1)) - sy
    local pLen = math_sqrt(pdx * pdx + pdy * pdy)
    if pLen > 1e-4 then
      ux, uy = pdx / pLen, pdy / pLen
    else
      ux, uy = 0, 1
    end
  else
    ux = dx / dRaw
    uy = dy / dRaw
  end

  local d = dRaw
  local chx, chy = hx, hy
  if d > maxReach then
    d = maxReach
    chx = sx + ux * d
    chy = sy + uy * d
  elseif d < minReach then
    d = minReach
    chx = sx + ux * d
    chy = sy + uy * d
  end

  local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
  local hSq = l1 * l1 - a * a
  local h = hSq > 0 and math_sqrt(hSq) or 0

  local e1x = sx + ux * a - uy * h
  local e1y = sy + uy * a + ux * h
  local e2x = sx + ux * a + uy * h
  local e2y = sy + uy * a - ux * h

  local ex, ey
  if poleX and poleY then
    local d1 = (e1x - poleX) * (e1x - poleX) + (e1y - poleY) * (e1y - poleY)
    local d2 = (e2x - poleX) * (e2x - poleX) + (e2y - poleY) * (e2y - poleY)
    if d1 <= d2 then ex, ey = e1x, e1y else ex, ey = e2x, e2y end
  else
    ex, ey = e1x, e1y
  end

  local fx = chx - ex
  local fy = chy - ey
  local fLen = math_sqrt(fx * fx + fy * fy)
  local ux2, uy2
  if fLen > 1e-4 then
    ux2, uy2 = fx / fLen, fy / fLen
  else
    ux2, uy2 = ux, uy
  end

  return ex, ey, chx, chy, ux2, uy2
end

M.solveArmIK = solveArmIK

local function segLitNormal(x0, y0, x1, y1)
  local dx = x1 - x0
  local dy = y1 - y0
  local len = math_sqrt(dx * dx + dy * dy)
  if len < 0.25 then return 0, 0, 0, 0, 0 end
  local ux, uy = dx / len, dy / len
  local nx, ny = -uy, ux
  if (nx * LIGHT_X + ny * LIGHT_Y) < 0 then
    nx, ny = -nx, -ny
  end
  return ux, uy, nx, ny, len
end

local function fillOrientedSeg(x0, y0, x1, y1, w0, w1, nx, ny)
  armSegPts[1][1], armSegPts[1][2] = x0 + nx * w0, y0 + ny * w0
  armSegPts[2][1], armSegPts[2][2] = x1 + nx * w1, y1 + ny * w1
  armSegPts[3][1], armSegPts[3][2] = x1 - nx * w1, y1 - ny * w1
  armSegPts[4][1], armSegPts[4][2] = x0 - nx * w0, y0 - ny * w0
  vg.fillPolygon(armSegPts)
end

local function drawArmSegment(x0, y0, x1, y1, w0, w1, fillCol, lightCol, darkCol, hiCol)
  local _, _, nx, ny, len = segLitNormal(x0, y0, x1, y1)
  if len < 0.25 then return end

  -- 1. Dark armor silhouette backing
  vg.setFillColor(darkCol)
  fillOrientedSeg(x0, y0, x1, y1, w0 + 0.42, w1 + 0.42, nx, ny)

  -- 2. Main steel plate
  vg.setFillColor(fillCol)
  fillOrientedSeg(x0, y0, x1, y1, w0, w1, nx, ny)

  -- 3. Fixed-light bevel strip facing (LIGHT_X, LIGHT_Y)
  armSegPts[1][1], armSegPts[1][2] = x0 + nx * w0, y0 + ny * w0
  armSegPts[2][1], armSegPts[2][2] = x1 + nx * w1, y1 + ny * w1
  armSegPts[3][1], armSegPts[3][2] = x1 + nx * (w1 * 0.12), y1 + ny * (w1 * 0.12)
  armSegPts[4][1], armSegPts[4][2] = x0 + nx * (w0 * 0.12), y0 + ny * (w0 * 0.12)
  vg.setFillColor(lightCol)
  vg.fillPolygon(armSegPts)

  -- 4. Subtle cylindrical shadow opposite the global light direction
  armSegPts[1][1], armSegPts[1][2] = x0 - nx * (w0 * 0.58), y0 - ny * (w0 * 0.58)
  armSegPts[2][1], armSegPts[2][2] = x1 - nx * (w1 * 0.58), y1 - ny * (w1 * 0.58)
  armSegPts[3][1], armSegPts[3][2] = x1 - nx * w1, y1 - ny * w1
  armSegPts[4][1], armSegPts[4][2] = x0 - nx * w0, y0 - ny * w0
  vg.push()
  vg.mulAlpha(0.35)
  vg.setFillColor(darkCol)
  vg.fillPolygon(armSegPts)
  vg.pop()

  -- 5. Specular highlight line on lit facet
  if hiCol then
    vg.setStrokeColor(hiCol)
    vg.setLineWidth(0.5)
    vg.beginPath()
    vg.moveTo(x0 + nx * (w0 * 0.58), y0 + ny * (w0 * 0.58))
    vg.lineTo(x1 + nx * (w1 * 0.58), y1 + ny * (w1 * 0.58))
    vg.stroke()
  end
end

local function drawArmoredUpperArm(sx, sy, ex, ey, isFront, cols)
  local rSh = isFront and 2.05 or 1.80
  local rEl = isFront and 1.75 or 1.55
  vg.setFillColor(cols.steelDark)
  vg.fillCircle(sx, sy, rSh, 10)
  vg.setFillColor(isFront and cols.steelMid or cols.steelDark)
  vg.fillCircle(sx, sy, rSh - 0.40, 10)

  if isFront then
    drawArmSegment(sx, sy, ex, ey, 2.05, 1.75, cols.steelMid, cols.steelLight, cols.steelDark, cols.steelHighlight)
  else
    drawArmSegment(sx, sy, ex, ey, 1.85, 1.60, cols.steelDark, cols.steelMid, cols.steelDark, nil)
  end

  vg.setFillColor(cols.steelDark)
  vg.fillCircle(ex, ey, rEl, 10)
  vg.setFillColor(isFront and cols.steelMid or cols.steelDark)
  vg.fillCircle(ex, ey, rEl - 0.35, 10)
end

local function drawArmoredForearm(ex, ey, hx, hy, isFront, cols, isDetailed)
  local ux, uy, nx, ny, len = segLitNormal(ex, ey, hx, hy)
  if isFront then
    drawArmSegment(ex, ey, hx, hy, 1.75, 1.62, cols.steelMid, cols.steelLight, cols.steelDark, cols.steelHighlight)
  else
    drawArmSegment(ex, ey, hx, hy, 1.60, 1.48, cols.steelDark, cols.steelMid, cols.steelDark, nil)
  end

  -- Wrist cuff band (72%..88% of forearm) aligned to segment normal
  if len > 0.8 then
    local wx0, wy0 = ex + ux * (len * 0.72), ey + uy * (len * 0.72)
    local wx1, wy1 = ex + ux * (len * 0.88), ey + uy * (len * 0.88)
    local cw0 = isFront and 1.86 or 1.68
    local cw1 = isFront and 1.78 or 1.62
    vg.setFillColor(isFront and cols.goldTrim or "#8f7136")
    fillOrientedSeg(wx0, wy0, wx1, wy1, cw0, cw1, nx, ny)
    if isFront then
      armSegPts[1][1], armSegPts[1][2] = wx0 + nx * cw0, wy0 + ny * cw0
      armSegPts[2][1], armSegPts[2][2] = wx1 + nx * cw1, wy1 + ny * cw1
      armSegPts[3][1], armSegPts[3][2] = wx1 + nx * (cw1 * 0.25), wy1 + ny * (cw1 * 0.25)
      armSegPts[4][1], armSegPts[4][2] = wx0 + nx * (cw0 * 0.25), wy0 + ny * (cw0 * 0.25)
      vg.setFillColor(cols.goldLight)
      vg.fillPolygon(armSegPts)
    end
  end

  -- Refined gothic elbow couter
  vg.setFillColor(cols.steelDark)
  vg.fillCircle(ex, ey, isFront and 1.75 or 1.50, 10)
  vg.setFillColor(isFront and cols.steelLight or cols.steelMid)
  vg.fillCircle(ex, ey, isFront and 1.25 or 1.05, 10)
  vg.setFillColor(isFront and cols.goldTrim or "#8f7136")
  vg.fillCircle(ex, ey, isFront and 0.68 or 0.55, 8)
  if isFront then
    vg.setFillColor(cols.goldLight)
    vg.fillCircle(ex + LIGHT_X * 0.45, ey + LIGHT_Y * 0.45, 0.30, 6)
    if isDetailed then
      vg.setStrokeColor(cols.steelDark)
      vg.setLineWidth(0.32)
      vg.beginPath()
      vg.moveTo(ex - 0.9, ey - 0.9)
      vg.lineTo(ex + 0.9, ey + 0.9)
      vg.stroke()
    end
  end
end

-- Wrist-oriented armored gauntlet aligned along forearm direction (ux, uy).
-- Local -X faces the forearm/wrist cuff; local +X faces fingers/knuckles.
local function drawArmoredGauntlet(hx, hy, ux, uy, isFront, cols, isDetailed, gripMode)
  local isGrip = (gripMode == nil or gripMode == "grip")
  local len, hw
  if isGrip then
    len = isFront and 4.3 or 3.9
    hw = isFront and 2.35 or 2.10
  else
    len = isFront and 3.8 or 3.4
    hw = isFront and 1.95 or 1.75
  end
  local x0 = -len * 0.45
  local cuffW = 1.05
  local litSign = ((-uy) * LIGHT_X + ux * LIGHT_Y >= 0) and 1 or -1

  vg.push()
  vg.translate(hx, hy)
  vg.rotate(math_atan2(uy, ux))

  -- Dark armor silhouette backing
  vg.setFillColor(cols.steelDark)
  vg.fillRect(x0, -hw, len, hw * 2)

  -- Backplate steel body
  local bodyX = x0 + cuffW
  local bodyW = len - cuffW - 0.35
  local innerHW = hw - 0.35
  vg.setFillColor(isFront and cols.steelMid or "#5e7082")
  vg.fillRect(bodyX, -innerHW, bodyW, innerHW * 2)

  -- Lit upper facet facing global light
  vg.setFillColor(isFront and cols.steelLight or "#8ea0b0")
  if litSign > 0 then
    vg.fillRect(bodyX, 0.15, bodyW, innerHW - 0.15)
  else
    vg.fillRect(bodyX, -innerHW, bodyW, innerHW - 0.15)
  end

  -- Chamfered gold wrist cuff on -X (connected directly to the forearm!)
  vg.setFillColor(isFront and cols.goldTrim or "#8f7136")
  vg.fillRect(x0, -hw, cuffW, hw * 2)
  vg.setFillColor(isFront and cols.goldLight or "#b59654")
  if litSign > 0 then
    vg.fillRect(x0, hw - 0.55, cuffW, 0.55)
  else
    vg.fillRect(x0, -hw, cuffW, 0.55)
  end

  -- Finger plate dividers
  local d1 = -innerHW * 0.34
  local d2 = innerHW * 0.34
  vg.setStrokeColor(cols.steelDark)
  vg.setLineWidth(0.45)
  vg.beginPath()
  vg.moveTo(bodyX + 0.15, d1); vg.lineTo(x0 + len - 0.2, d1)
  vg.moveTo(bodyX + 0.15, d2); vg.lineTo(x0 + len - 0.2, d2)
  vg.stroke()

  if isDetailed and isFront then
    local ky = litSign > 0 and (innerHW - 0.65) or (-innerHW + 0.20)
    vg.setFillColor("#ffffff")
    vg.fillRect(x0 + len - 1.15, ky, 0.65, 0.45)
  end

  vg.pop()
end

local function drawArmoredArm(sx, sy, hx, hy, poleX, poleY, isFront, cols, isDetailed, deferGauntlet, gripMode)
  local ex, ey, chx, chy, ux2, uy2 = solveArmIK(sx, sy, hx, hy, ARM_L1, ARM_L2, poleX, poleY)
  drawArmoredUpperArm(sx, sy, ex, ey, isFront, cols)
  drawArmoredForearm(ex, ey, chx, chy, isFront, cols, isDetailed)
  if not deferGauntlet then
    drawArmoredGauntlet(chx, chy, ux2, uy2, isFront, cols, isDetailed, gripMode or "grip")
  end
  return chx, chy, ux2, uy2, ex, ey
end

local function evalHammerAttack(p, tFrame, out)
  p = clamp(p or 0, 0, 1)
  out = out or atkOut

  local gripX, gripY, hAngle, hScale
  local bodyTilt, bodyShiftX, bodyShiftY, stanceSpread
  local rsxLocal, fsxLocal
  local frontAttach, rearAttach
  local runeGlow, smearIntensity, impactFlash = 1.0, 0, 0

  if p < 0.14 then
    -- Beat 1: Continuous Draw from Dorsal Holster
    -- Front hand reaches upper grip first & pulls shaft clear while rear hand rises to catch lower grip.
    local u = p / 0.14
    local e = smooth(u)
    local uLift = clamp((u - 0.38) / 0.62, 0, 1)
    local eLift = smooth(uLift)
    gripX = lerp(HOLSTER_GRIP_X, 1.3, eLift)
    gripY = lerp(HOLSTER_GRIP_Y, -1.2, eLift)
    hAngle = lerp(HOLSTER_ANGLE, -0.34, eLift)
    hScale = lerp(HOLSTER_SCALE, 0.98, eLift)
    frontAttach = smooth(clamp(u / 0.45, 0, 1))
    rearAttach = smooth(clamp((u - 0.38) / 0.62, 0, 1))
    bodyShiftX = lerp(0, -0.6, e)
    bodyShiftY = lerp(0, -0.5, e)
    bodyTilt = lerp(0, -0.05, e)
    stanceSpread = lerp(0, 0.3, e)
    rsxLocal = lerp(-8.6, -5.0, e)
    fsxLocal = lerp(8.4, 7.6, e)
    runeGlow = 0.70 + 0.35 * e
  elseif p < 0.34 then
    -- Beat 2: High Overhead Windup (open power posture, clear of helmet visor)
    local u = (p - 0.14) / 0.20
    local e = 1 - (1 - u) ^ 2.1
    gripX = lerp(1.3, 0.8, e)
    gripY = lerp(-1.2, -6.2, e)
    hAngle = lerp(-0.34, -0.58, e)
    hScale = lerp(0.98, 1.0, e)
    frontAttach, rearAttach = 1.0, 1.0
    bodyShiftX = lerp(-0.6, -1.2, e)
    bodyShiftY = lerp(-0.5, -1.2, e)
    bodyTilt = lerp(-0.05, -0.11, e)
    stanceSpread = lerp(0.3, 0.6, e)
    rsxLocal = lerp(-5.0, -4.5, e)
    fsxLocal = lerp(7.6, 6.8, e)
    runeGlow = 1.05 + 0.85 * e
  elseif p < 0.50 then
    -- Beat 3: Explosive Downswing (wide forward arc into full lever extension)
    local u = (p - 0.34) / 0.16
    local e = u ^ 1.75
    local eLead = 1 - (1 - u) ^ 1.45
    local arc = math_sin(u * math_pi)
    gripX = lerp(0.8, 11.0, e) + 2.2 * arc
    gripY = lerp(-6.2, 3.0, e) - 1.6 * arc
    hAngle = lerp(-0.58, 1.69, e)
    hScale = 1.0
    frontAttach, rearAttach = 1.0, 1.0
    bodyShiftX = lerp(-1.2, 3.2, eLead)
    bodyShiftY = lerp(-1.2, 2.0, e)
    bodyTilt = lerp(-0.11, 0.20, e)
    stanceSpread = lerp(0.6, 1.2, e)
    rsxLocal = lerp(-4.5, -4.2, eLead)
    fsxLocal = lerp(6.8, 6.2, eLead)
    runeGlow = 2.0
    smearIntensity = math_min(1.0, arc * 0.9 + u * 0.55)
  elseif p < 0.68 then
    -- Beat 4: Heavy Ground Impact & Hitstop Hold (extended lever arms, striking face at soleY ~= 16)
    local u = (p - 0.50) / 0.18
    local vib = (u < 0.45) and ((1 - u / 0.45) * 0.45) or 0
    gripX = lerp(11.0, 10.6, u) + math_sin(tFrame * 2.9) * vib
    gripY = lerp(3.0, 2.9, u) + math_cos(tFrame * 3.3) * (vib * 0.6)
    hAngle = lerp(1.69, 1.66, u)
    hScale = 1.0
    frontAttach, rearAttach = 1.0, 1.0
    bodyShiftX = lerp(3.2, 2.9, u)
    bodyShiftY = lerp(2.0, 1.6, u)
    bodyTilt = lerp(0.20, 0.16, u)
    stanceSpread = lerp(1.2, 1.05, u)
    rsxLocal = lerp(-4.2, -4.3, u)
    fsxLocal = lerp(6.2, 6.4, u)
    runeGlow = 1.9 - u * 0.7
    impactFlash = (u < 0.45) and (1 - u / 0.45) or 0
    smearIntensity = (u < 0.14) and ((1 - u / 0.14) * 0.42) or 0
  elseif p < 0.88 then
    -- Beat 5a: Weighty Lift & Re-holster into Dorsal Scabbard
    local u = (p - 0.68) / 0.20
    local e = smooth(u)
    local liftArc = math_sin(u * math_pi)
    gripX = lerp(10.6, HOLSTER_GRIP_X, e) + 1.6 * liftArc
    gripY = lerp(2.9, HOLSTER_GRIP_Y, e) - 5.2 * liftArc
    hAngle = lerp(1.66, HOLSTER_ANGLE, e)
    hScale = lerp(1.0, HOLSTER_SCALE, e)
    frontAttach = 1.0
    rearAttach = 1.0 - smooth(clamp((u - 0.42) / 0.40, 0, 1))
    bodyShiftX = lerp(2.9, 0.3, e)
    bodyShiftY = lerp(1.6, 0.2, e)
    bodyTilt = lerp(0.16, 0.02, e)
    stanceSpread = lerp(1.05, 0.2, e)
    local eRet = smooth(clamp((u - 0.38) / 0.62, 0, 1))
    rsxLocal = lerp(-4.3, -7.8, eRet)
    fsxLocal = lerp(6.4, 8.0, e)
    runeGlow = 1.2 - 0.45 * e
  else
    -- Beat 5b: Clean Detach & Glide Back to Idle (hammer seated at exact holster)
    local u = (p - 0.88) / 0.12
    local e = smooth(u)
    gripX = HOLSTER_GRIP_X
    gripY = HOLSTER_GRIP_Y
    hAngle = HOLSTER_ANGLE
    hScale = HOLSTER_SCALE
    frontAttach = 1.0 - e
    rearAttach = 0.0
    bodyShiftX = lerp(0.3, 0, e)
    bodyShiftY = lerp(0.2, 0, e)
    bodyTilt = lerp(0.02, 0, e)
    stanceSpread = lerp(0.2, 0, e)
    rsxLocal = lerp(-7.8, -8.6, e)
    fsxLocal = lerp(8.0, 8.4, e)
    runeGlow = 0.75 - 0.10 * e
  end

  out.gripX = gripX
  out.gripY = gripY
  out.hAngle = hAngle
  out.hScale = hScale
  out.bodyTilt = bodyTilt
  out.bodyShiftX = bodyShiftX
  out.bodyShiftY = bodyShiftY
  out.stanceSpread = stanceSpread
  out.rsxLocal = rsxLocal
  out.fsxLocal = fsxLocal
  out.frontAttach = frontAttach
  out.rearAttach = rearAttach
  out.handAttach = math_max(frontAttach, rearAttach)
  out.hammerInBack = (p < 0.055) or (p >= 0.85)
  out.runeGlow = runeGlow
  out.smearIntensity = smearIntensity
  out.impactFlash = impactFlash
  return out
end

M.evalHammerAttack = evalHammerAttack

local function drawHammerSmear(p, bob, smearIntensity, isEvolved, tFrame)
  if smearIntensity <= 0.02 then return end
  local pEnd = math_min(p, 0.50)
  local span = (p <= 0.50) and 0.115 or math_max(0.04, 0.115 - (p - 0.50) * 1.8)
  local pStart = math_max(0.34, pEnd - span)
  if pEnd <= pStart + 0.005 then return end

  for i = 0, SMEAR_STEPS do
    local frac = i / SMEAR_STEPS
    local ps = pStart + (pEnd - pStart) * frac
    evalHammerAttack(ps, tFrame, smearSample)
    local ox, oy = hammerLocalToWorld(smearSample.gripX, smearSample.gripY + bob, smearSample.hAngle, smearSample.hScale, 0, -14.2)
    local ixRaw, iyRaw = hammerLocalToWorld(smearSample.gripX, smearSample.gripY + bob, smearSample.hAngle, smearSample.hScale, 0, -2.0)
    local widthFrac = frac ^ 0.75
    local coreFrac = widthFrac * 0.42
    smearOuterX[i] = ox
    smearOuterY[i] = oy
    smearInnerX[i] = ox + (ixRaw - ox) * widthFrac
    smearInnerY[i] = oy + (iyRaw - oy) * widthFrac
    smearCoreX[i] = ox + (ixRaw - ox) * coreFrac
    smearCoreY[i] = oy + (iyRaw - oy) * coreFrac
  end

  local rOuter = 1.0
  local gOuter = isEvolved and 0.62 or 0.85
  local bOuter = isEvolved and 0.18 or 0.28
  for i = 0, SMEAR_STEPS - 1 do
    local segAlpha = (((i + 0.5) / SMEAR_STEPS) ^ 1.35) * smearIntensity
    -- Pass 1: Luminous consecrated gold crescent quad (always convex strip segment)
    smearQuadPts[1][1], smearQuadPts[1][2] = smearOuterX[i], smearOuterY[i]
    smearQuadPts[2][1], smearQuadPts[2][2] = smearOuterX[i + 1], smearOuterY[i + 1]
    smearQuadPts[3][1], smearQuadPts[3][2] = smearInnerX[i + 1], smearInnerY[i + 1]
    smearQuadPts[4][1], smearQuadPts[4][2] = smearInnerX[i], smearInnerY[i]
    vg.setFillColor(rOuter, gOuter, bOuter, math_min(0.88, segAlpha * 0.82))
    vg.fillPolygon(smearQuadPts)

    -- Pass 2: Crisp ivory-white outer edge core
    smearQuadPts[3][1], smearQuadPts[3][2] = smearCoreX[i + 1], smearCoreY[i + 1]
    smearQuadPts[4][1], smearQuadPts[4][2] = smearCoreX[i], smearCoreY[i]
    vg.setFillColor(1.0, 0.985, 0.90, math_min(0.98, segAlpha * 1.05))
    vg.fillPolygon(smearQuadPts)
  end
end

local function drawGroundImpactBurst(ix, iy, flash, isEvolved)
  if flash <= 0.02 then return end
  local f = math_min(1, flash)
  local inv = 1 - f
  local rx = 8.0 + inv * 11.5
  local ry = 2.6 + inv * 3.6
  local rCol, gCol, bCol = isEvolved and 255/255 or 247/255, isEvolved and 170/255 or 212/255, isEvolved and 96/255 or 96/255

  vg.setStrokeColor(rCol, gCol, bCol, f * 0.85)
  vg.setLineWidth(1.6)
  vg.strokeEllipse(ix, iy, rx, ry, 0, 20)

  vg.setStrokeColor(1, 250/255, 224/255, f * 0.95)
  vg.setLineWidth(0.9)
  vg.beginPath()
  for k = 0, 3 do
    local a = (k == 0 and -0.35) or (k == 1 and -0.95) or (k == 2 and -2.2) or -2.75
    local d0 = 2.5 + inv * 4.5
    local d1 = d0 + 4.0 + f * 3.5
    vg.moveTo(ix + math_cos(a) * d0, iy + math_sin(a) * d0 * 0.65)
    vg.lineTo(ix + math_cos(a) * d1, iy + math_sin(a) * d1 * 0.65)
  end
  vg.stroke()
end

local HAMMER_CANVAS_W = 28
local HAMMER_CANVAS_H = 48
local HAMMER_ANCHOR_X = 14
local HAMMER_ANCHOR_Y = 22
local DEFAULT_CCOL_KEY = {}
local hammerBodyCache = {}

function M.onLowMemory()
  for _, row in pairs(hammerBodyCache) do
    for k, c in pairs(row) do
      c:release()
      row[k] = nil
    end
  end
end

local function drawHammerChassis(cCol, isEvolved, isDetailed)
  local hammerSteel = isEvolved and "#4a2410" or (cCol.hammerSteel or "#536779")
  local hammerSteelLight = isEvolved and "#eb8e34" or (cCol.hammerSteelLight or "#98afbf")
  local hammerSteelDark = isEvolved and "#241108" or (cCol.hammerSteelDark or "#293849")
  local hammerGold = isEvolved and "#f39c12" or (cCol.hammerGold or "#c7a15d")
  local hammerGoldLight = isEvolved and "#ffeaa7" or (cCol.hammerGoldLight or "#f3db9e")
  local goldDark = isEvolved and "#8f4a0c" or (cCol.trimDark or "#76502d")
  local steelHighlight = cCol.armorHighlight or "#f2f8fc"

  local shaftDark = isEvolved and "#1d120c" or "#1a222d"
  local shaftMid = isEvolved and "#3d1e0d" or hammerSteelDark
  local shaftLight = isEvolved and "#8a4419" or hammerSteel
  local gripDark = isEvolved and "#260c0c" or (cCol.leatherDark or "#201510")
  local gripMid = isEvolved and "#5e1c1c" or (cCol.leather or "#332119")
  local gripLight = isEvolved and "#993428" or (cCol.leatherLight or "#785234")
  local gripHighlight = isEvolved and "#d46a4e" or "#a67c52"

  local forgedGold = mat.skinGradient(-7.6, -12.8, 15.2, 4, goldDark, hammerGold, hammerGoldLight)
  local headSteel = mat.skinGradient(-7.2, -12.6, 14.4, 9.8, hammerSteelDark, hammerSteel, hammerSteelLight)

  -- 1. Upper Dark-Steel Fluted Shaft (y = 0.0 -> 7.5)
  vg.setFillGradient(mat.skinGradient(-1.6, 0, 3.2, 0, shaftDark, shaftMid, shaftLight))
  vg.fillPolygon({ { -1.6, 0.0 }, { 1.6, 0.0 }, { 1.3, 7.5 }, { -1.3, 7.5 } })
  mat.skinLine({ { -1.45, 0.2 }, { -1.18, 7.3 } }, "#141b24", 0.45)
  mat.skinLine({ { 1.45, 0.2 }, { 1.18, 7.3 } }, "#141b24", 0.45)
  mat.skinLine({ { -0.35, 0.6 }, { -0.28, 7.1 } }, hammerSteelLight, isDetailed and 0.5 or 0.4)
  if isDetailed then
    mat.skinLine({ { 0.45, 1.0 }, { 0.35, 6.8 } }, shaftDark, 0.35)
  end

  -- 2. Twin Metallic Langets (reinforcement straps hugging upper shaft)
  for _, side in ipairs({ -1, 1 }) do
    mat.skinPolygon({
      { side * 1.15, 0.0 }, { side * 1.85, 0.0 }, { side * 1.62, 5.2 }, { side * 1.05, 5.6 }
    }, isEvolved and "#5e2a10" or hammerSteel, hammerGold, 0.45)
    vg.setFillColor(hammerGoldLight)
    vg.fillCircle(side * 1.45, 1.8, 0.36, 6)
    vg.fillCircle(side * 1.35, 4.4, 0.34, 6)
    if isDetailed then
      mat.skinLine({ { side * 1.52, 0.4 }, { side * 1.36, 5.0 } }, shaftDark, 0.28)
    end
  end

  -- 3. Two-Hand Wrapped Leather Grip (y = 7.5 -> 19.0)
  vg.setFillGradient(mat.skinGradient(-1.45, 8.4, 2.9, 0, gripDark, gripMid, gripLight))
  vg.fillPolygon({ { -1.45, 8.4 }, { 1.45, 8.4 }, { 1.4, 13.0 }, { -1.4, 13.0 } })
  for i = 0, 3 do
    local wy = 8.95 + i * 1.05
    mat.skinLine({ { -1.42, wy - 0.15 }, { 1.42, wy + 0.55 } }, gripDark, 0.65)
    mat.skinLine({ { -1.35, wy - 0.42 }, { 1.35, wy + 0.25 } }, gripHighlight, 0.38)
  end

  vg.setFillGradient(mat.skinGradient(-1.4, 14.0, 2.8, 0, gripDark, gripMid, gripLight))
  vg.fillPolygon({ { -1.4, 14.0 }, { 1.4, 14.0 }, { 1.35, 18.2 }, { -1.35, 18.2 } })
  for i = 0, 3 do
    local wy = 14.55 + i * 0.98
    mat.skinLine({ { -1.38, wy - 0.15 }, { 1.38, wy + 0.52 } }, gripDark, 0.62)
    mat.skinLine({ { -1.32, wy - 0.40 }, { 1.32, wy + 0.22 } }, gripHighlight, 0.35)
  end

  local function drawGoldRing(ry, rh, hw)
    vg.setFillGradient(mat.skinGradient(-hw, ry, hw * 2, rh, goldDark, hammerGold, hammerGoldLight))
    vg.fillRect(-hw, ry, hw * 2, rh)
    vg.setFillColor(hammerGoldLight)
    vg.fillRect(-hw + 0.2, ry, hw * 2 - 0.4, 0.32)
    vg.setFillColor(goldDark)
    vg.fillRect(-hw, ry + rh - 0.28, hw * 2, 0.28)
  end
  drawGoldRing(7.2, 1.2, 1.9)
  drawGoldRing(13.0, 1.0, 1.8)
  drawGoldRing(18.2, 1.0, 2.0)

  -- 4. Sculpted Faceted Gothic Pommel (y = 19.2 -> 23.2)
  mat.skinPolygon({
    { -1.9, 19.2 }, { 1.9, 19.2 }, { 2.5, 20.6 }, { -2.5, 20.6 }
  }, mat.skinGradient(-2.5, 19.2, 5.0, 1.4, hammerSteelDark, hammerSteel, hammerSteelLight), goldDark, 0.45)
  vg.setFillColor(hammerSteelLight)
  vg.fillPolygon({ { -2.5, 20.6 }, { 0, 20.6 }, { 0, 23.2 } })
  vg.setFillColor(hammerSteelDark)
  vg.fillPolygon({ { 0, 20.6 }, { 2.5, 20.6 }, { 0, 23.2 } })
  vg.setStrokeColor(hammerGold)
  vg.setLineWidth(0.45)
  vg.polyline({ { -2.5, 20.6 }, { 0, 23.2 }, { 2.5, 20.6 } })
  if isDetailed then
    mat.skinGem(0, 20.8, 1.15, isEvolved and "#9e2a2b" or "#7d5d22", hammerGoldLight, hammerGold)
  else
    vg.setFillColor(hammerGoldLight)
    vg.fillPolygon({ { 0, 20.0 }, { 0.85, 20.8 }, { 0, 21.6 }, { -0.85, 20.8 } })
  end

  -- 5. Stepped Beveled Socket Collar (y = -2.8 -> 0.4)
  mat.skinPolygon({
    { -4.0, -2.8 }, { 4.0, -2.8 }, { 2.4, 0.4 }, { -2.4, 0.4 }
  }, forgedGold, goldDark, 0.45)
  vg.setFillColor(hammerGoldLight)
  vg.fillPolygon({ { -3.8, -2.8 }, { 3.8, -2.8 }, { 3.3, -2.0 }, { -3.3, -2.0 } })

  -- 6. Chamfered Gothic Warhammer Head (y = -13.0 -> -2.5, center y = -7.75)
  vg.setFillGradient(headSteel)
  vg.fillPolygon({
    { -6.0, -12.6 }, { 6.0, -12.6 }, { 7.2, -11.4 },
    { 7.2, -4.0 }, { 6.0, -2.8 }, { -6.0, -2.8 },
    { -7.2, -4.0 }, { -7.2, -11.4 }
  })
  vg.setFillColor(hammerSteelLight)
  vg.fillPolygon({ { -6.0, -12.6 }, { 6.0, -12.6 }, { 6.8, -11.2 }, { -6.8, -11.2 } })
  vg.setFillColor(hammerSteelDark)
  vg.fillPolygon({ { -6.8, -4.2 }, { 6.8, -4.2 }, { 6.0, -2.8 }, { -6.0, -2.8 } })

  -- Twin Protruding Octagonal Striking Faces (+ evolved golden wing flanges)
  for _, side in ipairs({ -1, 1 }) do
    mat.skinPolygon({
      { side * 7.2, -12.0 }, { side * 10.2, -11.2 },
      { side * 10.2, -4.2 }, { side * 7.2, -3.4 }
    }, hammerSteel, hammerGold, 0.55)
    mat.skinPolygon({
      { side * 9.3, -11.35 }, { side * 10.2, -11.2 },
      { side * 10.2, -4.2 }, { side * 9.3, -4.05 }
    }, hammerSteelLight)
    mat.skinLine({ { side * 8.1, -11.4 }, { side * 8.1, -4.0 } }, hammerGold, 0.55)
    mat.skinLine({ { side * 9.9, -10.8 }, { side * 9.9, -4.6 } }, steelHighlight, 0.45)

    if isEvolved then
      mat.skinPolygon({
        { side * 9.6, -11.2 }, { side * 11.4, -12.7 }, { side * 10.4, -9.2 }
      }, forgedGold, hammerGoldLight, 0.4)
      mat.skinPolygon({
        { side * 9.6, -4.2 }, { side * 11.4, -2.7 }, { side * 10.4, -6.2 }
      }, forgedGold, hammerGoldLight, 0.4)
    end
  end

  -- Recessed dark-steel side panel bases
  for _, side in ipairs({ -1, 1 }) do
    local px = side > 0 and 2.3 or -6.8
    vg.setFillColor(hammerSteelDark)
    vg.fillRect(px, -10.5, 4.5, 5.6)
    vg.setStrokeColor(hammerSteel)
    vg.setLineWidth(0.35)
    vg.strokeRect(px, -10.5, 4.5, 5.6)
  end

  -- Stepped Forged Gold Architectural Frame
  vg.setFillGradient(forgedGold)
  vg.fillPolygon({ { -6.3, -12.8 }, { 6.3, -12.8 }, { 7.4, -11.4 }, { 7.4, -10.8 }, { -7.4, -10.8 }, { -7.4, -11.4 } })
  vg.fillPolygon({ { -7.4, -4.6 }, { 7.4, -4.6 }, { 7.4, -4.0 }, { 6.3, -2.8 }, { -6.3, -2.8 }, { -7.4, -4.0 } })
  vg.fillRect(-1.9, -12.6, 3.8, 9.8)
  vg.setFillColor(hammerGoldLight)
  vg.fillRect(-6.0, -12.8, 12.0, 0.65)
  vg.fillRect(-7.2, -4.6, 14.4, 0.55)
  vg.setStrokeColor(steelHighlight)
  vg.setLineWidth(0.55)
  vg.polyline({ { -5.8, -12.55 }, { 5.8, -12.55 } })

  -- 7. Gothic Top Spire / Lance Finial (y = -13.0 -> -18.0, evolved -19.5)
  local spireTipY = isEvolved and -19.5 or -18.0
  mat.skinPolygon({
    { -3.2, -12.8 }, { 3.2, -12.8 }, { 2.0, -14.2 }, { -2.0, -14.2 }
  }, forgedGold, goldDark, 0.4)
  vg.setFillColor(hammerSteelLight)
  vg.fillPolygon({ { -1.9, -14.2 }, { 0, -14.2 }, { 0, spireTipY } })
  vg.setFillColor(isEvolved and "#a64516" or hammerSteel)
  vg.fillPolygon({ { 0, -14.2 }, { 1.9, -14.2 }, { 0, spireTipY } })
  mat.skinLine({ { -0.5, -14.4 }, { 0, spireTipY + 0.5 } }, steelHighlight, 0.4)
end

local function getHammerChassisCanvas(cCol, isEvolved, isDetailed)
  local ck = cCol or DEFAULT_CCOL_KEY
  local row = hammerBodyCache[ck]
  if not row then
    row = {}
    hammerBodyCache[ck] = row
  end
  local idx = (isEvolved and 2 or 0) + (isDetailed and 1 or 0) + 1
  if row[idx] then return row[idx] end

  local dpi = isDetailed and 6 or 4
  local c = love.graphics.newCanvas(HAMMER_CANVAS_W, HAMMER_CANVAS_H, { msaa = 0, dpiscale = dpi })
  c:setFilter("linear", "linear")
  local lg = love.graphics
  local prevC = lg.getCanvas()
  local prevSh = lg.getShader()
  local prevSx, prevSy, prevSw, prevSh2 = lg.getScissor()
  local prevB, prevA = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setShader()
  lg.setCanvas({ c, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  vg.push()
  vg.setIdentity()
  vg.translate(HAMMER_ANCHOR_X, HAMMER_ANCHOR_Y)
  drawHammerChassis(cCol or {}, isEvolved, isDetailed)
  vg.pop()
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh2) else lg.setScissor() end
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  vg.syncGraphicsState()
  row[idx] = c
  return c
end

function M.drawHammer(cCol, isEvolved, runeGlowMult, isDetailed)
  runeGlowMult = runeGlowMult or 1.0
  local hammerSteelLight = isEvolved and "#eb8e34" or (cCol.hammerSteelLight or "#98afbf")
  local hammerGoldLight = isEvolved and "#ffeaa7" or (cCol.hammerGoldLight or "#f3db9e")
  local hammerRune = isEvolved and "#ff7675" or (cCol.hammerRune or "#f5d26b")
  local hammerRuneGlow = isEvolved and "#fff5e6" or (cCol.hammerRuneGlow or "#fff5d6")

  -- 1-7. Pre-baked rigid Consecrated Warhammer chassis
  vg.drawCanvas(getHammerChassisCanvas(cCol, isEvolved, isDetailed), HAMMER_ANCHOR_X, HAMMER_ANCHOR_Y, 1, 1)

  -- Dynamic evolved side-panel glow & detailed chevron/rivets (zero shader, unrolled L/R)
  if isEvolved then
    local glowA = 0.35 + math_min(0.45, runeGlowMult * 0.18)
    vg.setFillColor(1, 118/255, 117/255, glowA)
    vg.fillRect(-5.9, -9.3, 2.7, 3.2)
    vg.fillRect(3.2, -9.3, 2.7, 3.2)
  end
  if isDetailed then
    local chevCol = isEvolved and "#ffd28a" or hammerGoldLight
    local vertCol = isEvolved and "#ff9f7f" or hammerSteelLight
    vg.setStrokeColor(chevCol)
    vg.setLineWidth(0.35)
    vg.setLineJoin("round")
    vg.setLineCap("round")
    vg.beginPath()
    vg.moveTo(-3.1, -8.5); vg.lineTo(-4.55, -7.75); vg.lineTo(-6.0, -8.5)
    vg.moveTo(3.1, -8.5);  vg.lineTo(4.55, -7.75);  vg.lineTo(6.0, -8.5)
    vg.stroke()
    vg.setStrokeColor(vertCol)
    vg.setLineWidth(0.3)
    vg.beginPath()
    vg.moveTo(-4.55, -9.4); vg.lineTo(-4.55, -6.1)
    vg.moveTo(4.55, -9.4);  vg.lineTo(4.55, -6.1)
    vg.stroke()
    vg.setFillColor(hammerGoldLight)
    vg.fillRect(-6.5, -10.0, 0.6, 0.6)
    vg.fillRect(-6.5, -5.9, 0.6, 0.6)
    vg.fillRect(5.9, -10.0, 0.6, 0.6)
    vg.fillRect(5.9, -5.9, 0.6, 0.6)
  end

  -- Inlaid Consecrated Cross Rune (contained glow, crisp recessed housing)
  vg.setFillColor(isEvolved and 255/255 or 241/255, isEvolved and 118/255 or 196/255, isEvolved and 96/255 or 15/255, math_min(0.24 * math_min(1.5, runeGlowMult), 0.38))
  vg.fillCircle(0, HEAD_CENTER_Y, 3.8, 16)
  vg.setFillColor(isEvolved and "#1d0c08" or "#1b2430")
  vg.fillRect(-1.05, HEAD_CENTER_Y - 2.65, 2.1, 5.3)
  vg.fillRect(-2.65, HEAD_CENTER_Y - 1.05, 5.3, 2.1)
  vg.setFillColor(hammerRune)
  vg.fillRect(-0.65, HEAD_CENTER_Y - 2.25, 1.3, 4.5)
  vg.fillRect(-2.25, HEAD_CENTER_Y - 0.65, 4.5, 1.3)
  vg.setFillColor(hammerRuneGlow)
  vg.fillRect(-0.32, HEAD_CENTER_Y - 0.9, 0.64, 1.8)
  vg.fillRect(-0.9, HEAD_CENTER_Y - 0.32, 1.8, 0.64)
end

local function evalChargeHammerTransform(bob, t)
  local weight = math_sin(t * 0.38)
  return 1.2 + weight * 0.35, 3.2 + bob, 0.95 + weight * 0.045
end

local function drawChargeGrip(cCol, evolved, bob, t, isDetailed)
  local cgTx, cgTy, cgAng = evalChargeHammerTransform(bob, t)
  vg.push()
  vg.translate(cgTx, cgTy)
  vg.rotate(cgAng)
  vg.translate(0, -12.5)
  M.drawHammer(cCol, evolved, 1.5 + math_sin(t * 0.25) * 0.35, isDetailed)
  vg.setStrokeColor(1, 217/255, 129/255, 0.25)
  vg.setLineWidth(3.6)
  vg.strokeRect(-10.2, -12.5, 20.4, 9.5)
  vg.setStrokeColor("#fff0c4")
  vg.setLineWidth(0.65)
  vg.beginPath()
  for i = 0, 2 do
    local x = -5 + i * 5
    vg.moveTo(x, -9.8); vg.lineTo(x, -5.8)
    vg.moveTo(x - 1.3, -8.8); vg.lineTo(x, -7.8); vg.lineTo(x + 1.3, -8.8)
  end
  vg.stroke()
  local glint = ((t * 0.7) % 16) - 8
  vg.setStrokeColor(1, 250/255, 226/255, 0.8)
  vg.polyline({ { glint, -12.2 }, { glint + 1.4, -3.2 } })
  vg.pop()
end

function M.draw(charDef, state, opts)
  local dashDuration = state.dashDuration or 0
  local dashAge = dashDuration > 0 and (24 - dashDuration) or ((opts.tFrame or 0) % 24)
  local dashVx = (state.dashVx ~= nil and state.dashVx or (state.facing or 1)) * (state.facing or 1)
  local dashVy = state.dashVy or 0
  local dashSpeed = math_sqrt(dashVx * dashVx + dashVy * dashVy)
  if dashSpeed < 1e-6 then dashSpeed = 1 end
  local dashX, dashY = dashVx / dashSpeed, dashVy / dashSpeed

  local cCol = charDef.color or {}
  local bob = opts.bob or 0
  local legSwing = opts.legSwing or 0
  local capeWave = opts.capeWave or 0
  local tFrame = opts.tFrame or 0
  local isMoving = opts.isMoving
  local walkCycle = opts.walkCycle or 0
  local scale = opts.scale or 1
  local isDashing = opts.isDashing
  local isRetaliating = opts.isRetaliating
  local isHammerAttacking = opts.isHammerAttacking
  local evolvedHammer = opts.evolvedHammer
  local hammerProgress = opts.hammerProgress or -1

  local steelMid = cCol.armor or "#718093"
  local steelLight = cCol.armorLight or "#dcdde1"
  local steelHighlight = cCol.armorHighlight or "#ffffff"
  local steelDark = cCol.armorDark or "#2f3640"
  local goldTrim = cCol.trim or "#fbc531"
  local goldLight = cCol.trimLight or "#ffeaa7"
  local goldDark = cCol.trimDark or "#c79810"
  local goldGlint = cCol.goldGlint or "#ffffff"
  local plumeCol = cCol.plume or "#8e44ad"
  local plumeHigh = cCol.plumeHigh or "#a55eea"
  local plumeGlint = cCol.plumeGlint or "#d9b7f0"
  local capeShadow = cCol.capeShadow or "#210f35"
  local capeHighlight = cCol.capeHighlight or "#73548d"
  local tabardCol = cCol.tabard or "#f5f6fa"
  local tabardShadow = cCol.tabardShadow or "#dcdde1"
  local tabardHighlight = cCol.tabardHighlight or "#fff4dd"
  local tabardCross = cCol.tabardCross or "#c23616"
  local tabardGold = cCol.tabardGold or "#f1c40f"
  local crossShadow = cCol.tabardCrossShadow or "#782b35"
  local crossLight = cCol.tabardCrossLight or "#d95d46"
  local leather = cCol.leather or "#231711"
  local leatherLight = cCol.leatherLight or "#785234"
  local leatherDark = cCol.leatherDark or "#1c130d"
  local eyeGlow = cCol.eyeGlow or "#00d2d3"
  local isDetailed = scale >= 1.5

  local polishedSteel = mat.skinGradient(-9, -15 + bob, 24, 12, steelDark, steelMid, steelLight)
  local polishedGold = mat.skinGradient(-6, -15 + bob, 18, 12, goldDark, goldTrim, goldLight)

  local armCols = armColsScratch
  armCols.steelDark = steelDark
  armCols.steelMid = steelMid
  armCols.steelLight = steelLight
  armCols.steelHighlight = steelHighlight
  armCols.goldTrim = goldTrim
  armCols.goldLight = goldLight
  armCols.goldDark = goldDark

  local atk = (isHammerAttacking and not isDashing) and evalHammerAttack(hammerProgress, tFrame, atkOut) or nil
  local bodyTilt = atk and atk.bodyTilt or 0
  local bodyShiftX = atk and atk.bodyShiftX or 0
  local bodyShiftY = atk and atk.bodyShiftY or 0
  local stanceSpread = atk and atk.stanceSpread or 0
  if atk then
    capeWave = capeWave + (atk.bodyTilt * -18) + (atk.smearIntensity * 3.5)
  end

  if isDashing then
    if dashY < -0.3 then rolandUlt.drawRolandBarrier(dashX, dashY, dashAge, bob) end
    vg.push()
    vg.translate(0, 2)
    vg.transform(1, 0, -0.13 * dashX, 0.96, 0, 0)
    bob = bob * 0.35
  end

  -- Unified dual-arm IK precomputation (zero allocations, shared by Idle, Walk, Charge & Attack)
  local armSwing = (isMoving and not atk and not isDashing) and math_sin(walkCycle) or 0
  local idleBreath = (not isMoving and not atk and not isDashing) and (math_sin(tFrame * 0.05) * 0.25) or 0
  local rsx, rsy, fsx, fsy
  local rearPauldronOffX, rearPauldronOffY = 0, 0
  local frontPauldronOffX, frontPauldronOffY = 0, 0
  if isDashing then
    rsx, rsy = -7.6, -1.4 + bob
    fsx, fsy = 8.8, -2.0 + bob
    rearPauldronOffX, rearPauldronOffY = 1.0, 0.4
  elseif atk then
    local shYLocal = lerp(-2.8, -2.2, math_max(atk.frontAttach, atk.rearAttach))
    rsx, rsy = torsoToWorld(bodyShiftX, bodyShiftY, bodyTilt, atk.rsxLocal, shYLocal + bob)
    fsx, fsy = torsoToWorld(bodyShiftX, bodyShiftY, bodyTilt, atk.fsxLocal, shYLocal + bob)
    rearPauldronOffX = clamp((atk.rsxLocal + 8.6) * 0.42, 0, 1.8)
    frontPauldronOffX = atk.fsxLocal - 8.4
  else
    rsx, rsy = -8.6, -2.8 + bob
    fsx, fsy = 8.4, -2.8 + bob
  end

  local rhx, rhy, rPoleX, rPoleY, rearArmInFront, rearGripMode
  local fhx, fhy, fPoleX, fPoleY, frontGripMode
  if isDashing then
    local cgTx, cgTy, cgAng = evalChargeHammerTransform(bob, tFrame)
    rhx, rhy = localToWorld(cgTx, cgTy, cgAng, 1.0, 0, GRIP_LOWER_Y - 12.5)
    fhx, fhy = localToWorld(cgTx, cgTy, cgAng, 1.0, 0, GRIP_UPPER_Y - 12.5)
    rPoleX, rPoleY = rsx - 4.0, rsy + 8.0
    fPoleX, fPoleY = fsx + 4.0, fsy + 8.0
    rearArmInFront = true
    rearGripMode, frontGripMode = "grip", "grip"
  elseif atk then
    local rhG, ryG = hammerLocalToWorld(atk.gripX, atk.gripY + bob, atk.hAngle, atk.hScale, 0, GRIP_LOWER_Y)
    local fhG, fyG = hammerLocalToWorld(atk.gripX, atk.gripY + bob, atk.hAngle, atk.hScale, 0, GRIP_UPPER_Y)
    rhx = lerp(-8.2, rhG, atk.rearAttach)
    rhy = lerp(6.58 + bob, ryG, atk.rearAttach)
    fhx = lerp(8.1, fhG, atk.frontAttach)
    fhy = lerp(6.59 + bob, fyG, atk.frontAttach)
    rPoleX, rPoleY = rsx - 6.0, rsy + 8.0
    local fdx, fdy = fhx - fsx, fhy - fsy
    local fLen = math_sqrt(fdx * fdx + fdy * fdy)
    local fux = (fLen > 1e-4) and (fdx / fLen) or 0
    local fuy = (fLen > 1e-4) and (fdy / fLen) or 1
    fPoleX, fPoleY = fsx + fuy * 8.0, fsy - fux * 8.0
    rearArmInFront = (atk.rearAttach > 0.08)
    rearGripMode = (atk.rearAttach > 0.5) and "grip" or "fist"
    frontGripMode = (atk.frontAttach > 0.5) and "grip" or "fist"
  else
    if isMoving then
      rhx = -8.2 + armSwing * 2.0
      rhy = 6.55 + bob - math_abs(armSwing) * 0.35
      rPoleX, rPoleY = rsx - 6.0, rsy + 5.0
      fhx = 8.1 - armSwing * 2.0
      fhy = 6.56 + bob - math_abs(armSwing) * 0.35
      fPoleX, fPoleY = fsx - 6.0, fsy + 5.0
    else
      local breathX = math_sin(tFrame * 0.05) * 0.10
      rhx = -8.2 + breathX
      rhy = 6.58 + bob
      rPoleX, rPoleY = rsx - 6.0, rsy + 5.0
      fhx = 8.1 - breathX
      fhy = 6.59 + bob
      fPoleX, fPoleY = fsx + 6.0, fsy + 5.0
    end
    rearArmInFront = false
    rearGripMode = "fist"
    frontGripMode = "fist"
  end

  local rex, rey, rchx, rchy, rux2, ruy2 = solveArmIK(rsx, rsy, rhx, rhy, ARM_L1, ARM_L2, rPoleX, rPoleY)
  local fex, fey, fchx, fchy, fux2, fuy2 = solveArmIK(fsx, fsy, fhx, fhy, ARM_L1, ARM_L2, fPoleX, fPoleY)

  local rearPauldronLift
  if atk or isDashing then
    local rearLiftRaw = ((rsy - rey) * 0.045) + ((rex - rsx + 2.4) * 0.025)
    rearPauldronLift = math_max(-0.24, math_min(0.24, rearLiftRaw))
  elseif isMoving then
    rearPauldronLift = armSwing * 0.07
  else
    rearPauldronLift = 0
  end
  local frontPauldronLift
  if atk then
    local p = clamp(hammerProgress, 0, 1)
    local pauldronLift
    if p < 0.34 then
      pauldronLift = smooth(p / 0.34) * -0.24
    elseif p < 0.50 then
      pauldronLift = lerp(-0.24, 0.16, (p - 0.34) / 0.16)
    elseif p < 0.68 then
      pauldronLift = lerp(0.16, 0.12, (p - 0.50) / 0.18)
    elseif p < 0.88 then
      pauldronLift = lerp(0.12, 0.0, smooth((p - 0.68) / 0.20))
    else
      pauldronLift = 0
    end
    frontPauldronLift = bodyTilt * 0.35 + pauldronLift
  elseif isDashing then
    frontPauldronLift = 0.10
  elseif isMoving then
    frontPauldronLift = -armSwing * 0.07
  else
    frontPauldronLift = 0
  end

  -- 1. Double Velvet Cape
  if atk then
    vg.push()
    vg.translate(bodyShiftX, 6 + bodyShiftY)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  vg.setFillColor(cCol.capeInner or "#2c1045")
  vg.fillPolygon({
    { -5, -2 + bob },
    { -17 - math_abs(capeWave * 1.2), 17 + bob },
    { -10 - math_abs(capeWave * 0.7), 19 + bob },
    { -3, 17 + bob },
    { 2, -2 + bob }
  })

  local function capeOuterPath()
    vg.beginPath()
    vg.moveTo(-5, -3 + bob)
    vg.lineTo(-15 - math_abs(capeWave * 1.1), 15 + bob)
    vg.lineTo(-9 - math_abs(capeWave * 0.6), 17 + bob)
    vg.lineTo(-2, 16 + bob)
    vg.lineTo(3, -3 + bob)
    vg.closePath()
  end

  vg.setFillGradient(mat.skinGradient(-17, bob, 18, 10, capeShadow, cCol.cape or "#481b6d", capeHighlight))
  capeOuterPath()
  vg.fill()

  if isDetailed then
    vg.clip(function() capeOuterPath(); vg.fill() end, function()
      mat.skinLine({ { -4, -1 + bob }, { -10 - math_abs(capeWave * 0.8), 13.8 + bob } }, capeHighlight, 0.7)
      mat.skinLine({ { -6, 1 + bob }, { -13 - math_abs(capeWave), 14 + bob } }, capeShadow, 1.4)
      mat.skinLine({ { -5.5, 3 + bob }, { -8 - math_abs(capeWave * 0.6), 13.8 + bob } }, "#c39bd52e", 0.35)
      for i = 0, 4 do
        local x = -12.6 + i * 1.7 - math_abs(capeWave * (0.8 - i * 0.1))
        mat.skinLine({ { x, 14.5 + bob }, { x + 0.4, 14.1 + bob } }, goldLight, 0.3)
      end
    end)
  else
    mat.skinLine({ { -4, -1 + bob }, { -10 - math_abs(capeWave * 0.8), 13.8 + bob } }, capeHighlight, 0.7)
    mat.skinLine({ { -6, 1 + bob }, { -13 - math_abs(capeWave), 14 + bob } }, capeShadow, 1.4)
  end

  vg.beginPath()
  vg.moveTo(-4, -1 + bob)
  vg.lineTo(-8 - math_abs(capeWave * 0.8), 16 + bob)
  vg.setStrokeColor(capeShadow); vg.setLineWidth(1.2); vg.stroke()
  vg.setStrokeColor(goldTrim); vg.setLineWidth(1.3); vg.stroke()

  vg.setStrokeColor(goldLight); vg.setLineWidth(0.6)
  vg.polyline({
    { -14 - math_abs(capeWave * 1.1), 14.5 + bob },
    { -9 - math_abs(capeWave * 0.6), 16.2 + bob },
    { -2.5, 15.2 + bob }
  })
  mat.skinSprig(-10 - math_abs(capeWave * 0.7), 14 + bob, 8, -0.32, "#bda275", isDetailed)
  if isDetailed then
    mat.skinLine({ { -13 - math_abs(capeWave), 13 + bob }, { -10 - math_abs(capeWave * 0.6), 15 + bob }, { -4, 14 + bob } }, "#e6cc91", 0.3)
  end
  if atk then
    vg.pop()
  end

  -- 2. Dorsal Holstered Hammer & Rear Arm (when behind cuirass)
  if not isHammerAttacking and not isDashing then
    local holsterSway = isMoving and (legSwing * 0.012) or (math_sin(tFrame * 0.05) * 0.008)
    vg.push()
    vg.translate(HOLSTER_X, HOLSTER_Y + bob)
    vg.rotate(HOLSTER_ANGLE + holsterSway)
    vg.scale(HOLSTER_SCALE, HOLSTER_SCALE)
    M.drawHammer(cCol, evolvedHammer, math_sin(tFrame * 0.1) * 0.25 + 0.65, isDetailed)
    vg.pop()
  elseif atk and atk.hammerInBack then
    vg.push()
    vg.translate(atk.gripX, atk.gripY + bob)
    vg.rotate(atk.hAngle)
    vg.scale(atk.hScale, atk.hScale)
    vg.translate(0, -GRIP_MID_Y)
    M.drawHammer(cCol, evolvedHammer, atk.runeGlow, isDetailed)
    vg.pop()
  end
  if not rearArmInFront then
    drawArmoredUpperArm(rsx, rsy, rex, rey, false, armCols)
    drawArmoredForearm(rex, rey, rchx, rchy, false, armCols, isDetailed)
    drawArmoredGauntlet(rchx, rchy, rux2, ruy2, false, armCols, isDetailed, rearGripMode)
  end

  -- 3. Armored Legs, Greaves, Poleyns, Sabatons
  local legLeftX = -7 - legSwing * 0.4 - stanceSpread * 1.0
  local legRightX = 1.5 + legSwing * 0.4 + stanceSpread * 1.4

  vg.setFillColor(steelDark)
  vg.fillRect(legLeftX, 6 + bob, 5, 8)
  vg.fillRect(legRightX, 6 + bob, 5, 8)
  vg.setFillGradient(polishedSteel)
  vg.fillRect(legLeftX + 0.5, 7 + bob, 4, 6.5)
  vg.fillRect(legRightX + 0.5, 7 + bob, 4, 6.5)
  vg.setFillColor(steelLight)
  vg.fillRect(legLeftX + 1.2, 7 + bob, 1.8, 6.5)
  vg.fillRect(legRightX + 1.2, 7 + bob, 1.8, 6.5)
  vg.setFillColor(steelHighlight)
  vg.fillRect(legLeftX + 1.6, 7.5 + bob, 0.7, 5.5)
  vg.fillRect(legRightX + 1.6, 7.5 + bob, 0.7, 5.5)

  for _, lx in ipairs({ legLeftX, legRightX }) do
    vg.setFillColor(steelDark)
    vg.fillPolygon({ { lx + 2.5, 5 + bob }, { lx + 5, 7.5 + bob }, { lx + 2.5, 10 + bob }, { lx, 7.5 + bob } })
    vg.setFillColor(goldTrim)
    vg.fillPolygon({ { lx + 2.5, 5.5 + bob }, { lx + 4.5, 7.5 + bob }, { lx + 2.5, 9.5 + bob }, { lx + 0.5, 7.5 + bob } })
    vg.setFillColor(goldLight)
    vg.fillRect(lx + 2, 7 + bob, 1.2, 1.2)

    vg.setFillColor(steelDark); vg.fillRect(lx - 1, 12.5 + bob, 6.5, 3.5)
    vg.setFillColor(steelLight); vg.fillRect(lx + 0.8, 13 + bob, 4.2, 1.8)
    vg.setFillColor(steelHighlight); vg.fillRect(lx + 3.2, 13.2 + bob, 1.8, 0.9)

    mat.skinLine({ { lx + 0.4, 14 + bob }, { lx + 4.7, 14 + bob } }, "#526174", 0.5)
    if isDetailed then
      mat.skinLine({ { lx + 1, 11 + bob }, { lx + 2.5, 10 + bob }, { lx + 3.5, 11 + bob } }, goldDark, 0.35)
      mat.skinLine({ { lx + 1, 15 + bob }, { lx + 1, 13 + bob } }, "#526174", 0.35)
      mat.skinLine({ { lx + 3.5, 10.5 + bob }, { lx + 3.5, 12 + bob } }, steelDark, 0.35)
      mat.skinLine({ { lx + 3.9, 10.5 + bob }, { lx + 3.9, 12 + bob } }, steelLight, 0.25)
      mat.skinLine({ { lx + 0.5, 15 + bob }, { lx + 4.7, 15 + bob } }, steelMid, 0.4)
    end
  end

  -- 4. Gothic Cuirass & Tabard
  if atk then
    vg.push()
    vg.translate(bodyShiftX, 6 + bodyShiftY)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  vg.setFillGradient(polishedSteel)
  vg.fillPolygon({ { -9, -5 + bob }, { 9, -5 + bob }, { 6.5, 7 + bob }, { -6.5, 7 + bob } })
  for _, side in ipairs({ -1, 1 }) do
    mat.skinLine({ { side * 7.8, -4 + bob }, { side * 6.3, 3.4 + bob } }, goldDark, 0.8)
    mat.skinLine({ { side * 7.4, -4 + bob }, { side * 6, 3.4 + bob } }, goldLight, 0.35)
    if isDetailed then
      vg.setFillColor(steelHighlight)
      vg.fillRect(side * 7.3 - 0.25, -3.2 + bob, 0.5, 0.5)
      vg.fillRect(side * 6.4 - 0.25, 2 + bob, 0.5, 0.5)
    end
  end
  vg.setFillColor(steelDark)
  vg.beginPath()
  vg.moveTo(-6.5, 4.5 + bob); vg.lineTo(6.5, 4.5 + bob); vg.lineTo(6.5, 7 + bob); vg.lineTo(-6.5, 7 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(steelDark); vg.setLineWidth(1.4); vg.stroke()

  -- Gorget
  vg.setFillColor(steelLight); vg.fillRect(-5, -6.5 + bob, 10, 2.2)
  vg.setStrokeColor(goldTrim); vg.setLineWidth(0.9); vg.strokeRect(-5, -6.5 + bob, 10, 2.2)

  -- Tabard
  vg.setFillGradient(mat.skinGradient(-5, bob, 10, 0, tabardShadow, tabardCol, tabardHighlight))
  vg.fillPolygon({ { -5.2, -5 + bob }, { 5.2, -5 + bob }, { 4.2, 8.5 + bob }, { -4.2, 8.5 + bob } })
  vg.setFillColor(tabardShadow)
  vg.fillPolygon({ { -5.2, -5 + bob }, { -3.8, -5 + bob }, { -3.0, 8.5 + bob }, { -4.2, 8.5 + bob } })
  vg.fillPolygon({ { 5.2, -5 + bob }, { 3.8, -5 + bob }, { 3.0, 8.5 + bob }, { 4.2, 8.5 + bob } })
  if isDetailed then
    for _, side in ipairs({ -1, 1 }) do
      mat.skinLine({ { side * 4.6, -4.5 + bob }, { side * 3.8, 7.8 + bob } }, "#8b775355", 0.3)
      mat.skinLine({ { side * 3.7, 1.8 + bob }, { side * 3.2, 7.8 + bob } }, tabardHighlight, 0.35)
    end
    mat.skinLine({ { -3.5, 8 + bob }, { 3.5, 8 + bob } }, goldTrim, 0.35)
  end

  -- Heraldic Cross & Shield
  vg.setFillGradient(mat.skinGradient(-4.3, -4.4 + bob, 8.6, 8, goldDark, tabardGold, goldLight))
  vg.fillRect(-1.7, -4.4 + bob, 3.4, 10.8)
  vg.fillRect(-4.3, -2.0 + bob, 8.6, 3.4)
  vg.setFillGradient(mat.skinGradient(-3.8, -4 + bob, 7.6, 8, crossShadow, tabardCross, crossLight))
  vg.fillRect(-1.2, -4.0 + bob, 2.4, 10)
  vg.fillRect(-3.8, -1.5 + bob, 7.6, 2.4)
  vg.setFillColor(goldLight); vg.fillRect(-0.5, -0.7 + bob, 1.0, 0.8)

  mat.skinPolygon(
    { { -3.4, -3.5 + bob }, { 3.4, -3.5 + bob }, { 2.7, 1.6 + bob }, { 0, 3.5 + bob }, { -2.7, 1.6 + bob } },
    mat.skinGradient(-3.4, -3.5 + bob, 6.8, 6, crossShadow, tabardCross, "#bb5a4b"),
    tabardGold, 0.55
  )
  mat.skinLine({ { 0, -2.6 + bob }, { 0, 2 + bob } }, "#f3dd9d", 0.85)
  mat.skinLine({ { -1.9, -1 + bob }, { 1.9, -1 + bob } }, "#f3dd9d", 0.85)
  if isDetailed then
    mat.skinLine({ { -2.8, -3 + bob }, { 2.8, -3 + bob }, { 2.2, 1.1 + bob } }, goldLight, 0.3)
    mat.skinSprig(-3.3, 3 + bob, 4.2, -0.18, "#ac8e54", true)
    mat.skinSprig(3.3, 3 + bob, 4.2, 0.18, "#ac8e54", true)
    vg.setStrokeColor("#acb6c1"); vg.setLineWidth(0.32)
    for _, sx in ipairs({ -7, 6 }) do
      for row = 0, 4 do
        vg.beginPath()
        vg.arc(sx + (row % 2) * 0.4, bob - 3 + row * 1.15, 0.55, 0, math_pi * 1.8, false, 10)
        vg.stroke()
      end
    end
  end

  -- Belt, Buckle & Oath Parchment
  vg.setFillGradient(mat.skinGradient(-7, 4.5 + bob, 0, 3.2, leatherLight, leather, leatherDark))
  vg.fillRect(-7, 4.5 + bob, 14, 3.2)
  if isDetailed then
    mat.skinLine({ { -6.3, 5 + bob }, { -3.3, 5 + bob } }, leatherLight, 0.3)
    mat.skinLine({ { 3.3, 5 + bob }, { 6.3, 5 + bob } }, leatherLight, 0.3)
  end

  vg.setFillGradient(polishedGold); vg.fillRect(-2.8, 4.0 + bob, 5.6, 4.2)
  vg.setFillColor(leatherDark); vg.fillRect(-1.5, 4.8 + bob, 3.0, 2.4)
  vg.setFillColor(goldLight); vg.fillRect(-0.5, 4.8 + bob, 1.0, 2.4)
  vg.setFillColor(goldGlint); vg.fillRect(-2.2, 4.2 + bob, 1.2, 1.0)

  mat.skinPolygon({ { -6, 6 + bob }, { -3.7, 6 + bob }, { -3.2, 11 + bob }, { -4.6, 10.4 + bob }, { -5.7, 11 + bob } }, "#d9c5a0", "#776448", 0.4)
  mat.skinGem(-5, 6 + bob, 1.35, "#712639", "#c8605c", goldDark)
  if isDetailed then
    mat.skinLine({ { -5, 8 + bob }, { -4, 8.2 + bob } }, "#806c52", 0.3)
    mat.skinLine({ { -4.8, 9 + bob }, { -3.9, 9.2 + bob } }, "#806c52", 0.3)
  end
  if atk then
    vg.pop()
  end

  -- 5. Rear Pauldron & Front-Crossing Rear Arm (UpperArm -> Pauldron -> Forearm)
  if rearArmInFront then
    drawArmoredUpperArm(rsx, rsy, rex, rey, false, armCols)
  end
  if atk then
    vg.push()
    vg.translate(bodyShiftX, 6 + bodyShiftY)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  vg.push()
  vg.translate(-8.8 + rearPauldronOffX, -2.5 + bob + rearPauldronOffY)
  vg.rotate(rearPauldronLift)
  vg.translate(8.8, 2.5 - bob)
  vg.setFillGradient(polishedGold)
  vg.beginPath()
  vg.moveTo(-7, -6 + bob); vg.lineTo(-14, -3 + bob); vg.lineTo(-13, 2 + bob); vg.lineTo(-8, 0 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(steelDark); vg.setLineWidth(1.2); vg.stroke()
  vg.setFillColor(goldLight); vg.fillRect(-12, -4.5 + bob, 4, 1)
  if isDetailed then
    mat.skinLine({ { -12.9, -2.5 + bob }, { -12.3, 0.7 + bob }, { -9, 0.2 + bob } }, goldDark, 0.45)
    mat.skinLine({ { -12.5, -2.5 + bob }, { -11.9, 0.1 + bob }, { -9, -0.3 + bob } }, goldLight, 0.3)
  end
  vg.pop()
  if atk then
    vg.pop()
  end
  if rearArmInFront then
    drawArmoredForearm(rex, rey, rchx, rchy, false, armCols, isDetailed)
  end

  -- 6. Greathelm
  if atk then
    vg.push()
    vg.translate(bodyShiftX, 6 + bodyShiftY)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  local function helmPath()
    vg.beginPath()
    vg.moveTo(-5.5, -6 + bob)
    vg.lineTo(6.5, -6 + bob)
    vg.lineTo(7.5, -14 + bob)
    vg.lineTo(-4.5, -15.5 + bob)
    vg.lineTo(-7.0, -9 + bob)
    vg.closePath()
  end
  vg.setFillGradient(polishedSteel)
  helmPath()
  vg.fill()
  vg.setStrokeColor(steelDark); vg.setLineWidth(1.4); vg.stroke()

  if isDetailed then
    vg.clip(function() helmPath(); vg.fill() end, function()
      mat.skinPolygon({ { -4.3, -14.8 + bob }, { 6.7, -13.5 + bob }, { 6.2, -12.4 + bob }, { -4.8, -13.7 + bob } }, "#edf6ff28")
      mat.skinLine({ { -3.3, -14.5 + bob }, { 5.6, -13.4 + bob } }, steelLight, 0.35)
      mat.skinLine({ { -3, -7 + bob }, { 0.6, -7 + bob } }, steelLight, 0.35)
    end)
  else
    mat.skinPolygon({ { -4.3, -14.8 + bob }, { 6.7, -13.5 + bob }, { 6.2, -12.4 + bob }, { -4.8, -13.7 + bob } }, "#edf6ff28")
  end

  vg.setFillGradient(mat.skinGradient(-7, -12 + bob, 5.5, 0, steelDark, "#425369", steelMid))
  vg.fillPolygon({ { -5.5, -6 + bob }, { -1.5, -6 + bob }, { -1.5, -14.5 + bob }, { -4.5, -15.5 + bob }, { -7.0, -9 + bob } })
  vg.setFillColor(steelLight)
  vg.fillPolygon({ { -1.2, -15.5 + bob }, { 2.8, -15 + bob }, { 2.2, -6 + bob }, { -0.8, -6 + bob } })
  vg.setStrokeColor(steelHighlight); vg.setLineWidth(0.8)
  vg.polyline({ { 0.5, -15.2 + bob }, { 0.5, -6.5 + bob } })

  -- Brass visor cross
  vg.setFillColor("#151b23"); vg.fillRect(0.5, -13.8 + bob, 6.2, 7.8)
  vg.setFillGradient(polishedGold); vg.fillRect(1.5, -13.5 + bob, 2.2, 7.5)
  vg.setFillColor(goldLight); vg.fillRect(1.8, -13.5 + bob, 0.9, 7.5)
  vg.setFillGradient(polishedGold); vg.fillRect(-2.5, -10.5 + bob, 9.2, 2.4)
  vg.setFillColor(goldLight); vg.fillRect(-2.5, -10.5 + bob, 9.2, 0.8)
  vg.setFillColor(goldGlint)
  vg.fillRect(2.0, -13.2 + bob, 1.0, 1.0)
  vg.fillRect(2.0, -6.8 + bob, 1.0, 1.0)
  vg.fillRect(-2.2, -10.0 + bob, 1.0, 1.0)

  if isDetailed then
    mat.skinLine({ { 2.9, -12.9 + bob }, { 2.9, -11.1 + bob } }, goldDark, 0.3)
    mat.skinLine({ { 2.9, -7.8 + bob }, { 2.9, -7.2 + bob } }, goldDark, 0.3)
    for _, y in ipairs({ -12.7, -8 }) do
      vg.setFillColor(steelDark); vg.fillRect(-3.5, y + bob, 0.85, 0.85)
      vg.setFillColor(steelLight); vg.fillRect(-3.4, y + bob, 0.4, 0.4)
    end
  end

  -- Eye slit
  local glowCol = isDashing and "#ffffff" or eyeGlow
  vg.setFillColor("#080d13"); vg.fillRect(2.6, -10.4 + bob, 4.0, 1.8)
  vg.setFillColor(glowCol); vg.fillRect(2.8, -10.1 + bob, 3.6, 1.2)
  vg.setFillColor("#ffffff"); vg.fillRect(4.6, -10.1 + bob, 1.5, 1.2)

  vg.setFillColor(steelDark)
  vg.fillRect(4.8, -7.8 + bob, 0.9, 0.9)
  vg.fillRect(6.0, -7.8 + bob, 0.9, 0.9)
  vg.fillRect(5.4, -6.5 + bob, 0.9, 0.9)

  -- Plume
  local plumeSway = (isMoving and math_sin(walkCycle) * 3.2 or math_sin(tFrame * 0.08) * 1.6) + (atk and (atk.bodyTilt * -14) or 0)
  vg.setFillGradient(mat.skinGradient(-15 - plumeSway, -19 + bob, 12, 5, cCol.capeInner or "#2c1045", plumeCol, plumeHigh))
  vg.beginPath()
  vg.moveTo(-3, -15 + bob)
  vg.quadraticCurveTo(-9 - plumeSway, -22 + bob, -17 - math_abs(plumeSway * 1.3), -15 + bob + plumeSway, 10)
  vg.quadraticCurveTo(-9 - plumeSway * 0.5, -13.5 + bob, -4, -13.5 + bob, 10)
  vg.closePath()
  vg.fill()

  local function upperPlumePath()
    vg.beginPath()
    vg.moveTo(-2.5, -15.5 + bob)
    vg.quadraticCurveTo(-7 - plumeSway * 0.9, -20.5 + bob, -14 - math_abs(plumeSway * 1.1), -17 + bob + plumeSway * 0.8, 10)
    vg.quadraticCurveTo(-6 - plumeSway * 0.4, -15 + bob, -3.5, -14.2 + bob, 10)
    vg.closePath()
  end
  vg.setFillGradient(mat.skinGradient(-13 - plumeSway, -19 + bob, 11, 4, plumeCol, plumeHigh, plumeGlint))
  upperPlumePath()
  vg.fill()

  if isDetailed then
    vg.clip(function() upperPlumePath(); vg.fill() end, function()
      mat.skinLine({ { -13 - math_abs(plumeSway * 1.1), -17.1 + bob + plumeSway * 0.8 }, { -7 - plumeSway * 0.5, -16.7 + bob }, { -3.4, -15 + bob } }, plumeGlint, 0.35)
      for i = 0, 4 do
        mat.skinLine({ { -4 - i * 1.5 - plumeSway * 0.4, -16 + bob }, { -5 - i * 1.7 - plumeSway * 0.6, -18 + bob + i * 0.25 } }, plumeGlint, 0.3)
        mat.skinLine({ { -4.3 - i * 1.5 - plumeSway * 0.4, -15.7 + bob }, { -5.4 - i * 1.7 - plumeSway * 0.6, -17.5 + bob + i * 0.25 } }, plumeCol, 0.25)
      end
    end)
  end

  vg.setFillColor(plumeGlint)
  vg.fillCircle(-2.8, -14.8 + bob, 1.0, 10)

  if isDetailed then
    for i = 0, 4 do
      mat.skinLine({ { -4 - i * 1.5 - plumeSway * 0.4, -16 + bob }, { -5 - i * 1.7 - plumeSway * 0.6, -18 + bob + i * 0.25 } }, plumeGlint, 0.35)
    end
    mat.skinLine({ { -4, -13 + bob }, { -5, -10 + bob }, { -3, -8 + bob } }, "#95a8b9", 0.4)
    mat.skinLine({ { -3.8, -12.7 + bob }, { -4.5, -10 + bob } }, "#182231", 0.35)
  end
  if atk then
    vg.pop()
  end

  -- 7. Front Upper Arm & Articulated Front Pauldron (deltoid always tucked beneath pauldron)
  drawArmoredUpperArm(fsx, fsy, fex, fey, true, armCols)
  if atk then
    vg.push()
    vg.translate(bodyShiftX, 6 + bodyShiftY)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  vg.push()
  vg.translate(8.5 + frontPauldronOffX, -2.8 + bob + frontPauldronOffY)
  vg.rotate(frontPauldronLift)
  vg.translate(-8.5, 2.8 - bob)
  vg.setFillGradient(polishedSteel)
  vg.fillPolygon({ { 5, -6 + bob }, { 13.5, -4 + bob }, { 11.5, 2.5 + bob }, { 4, 0 + bob } })
  vg.setFillGradient(mat.skinGradient(4.5, -6 + bob, 9, 3, steelMid, steelLight, steelHighlight))
  vg.beginPath()
  vg.moveTo(5, -6 + bob); vg.lineTo(13.5, -4 + bob); vg.lineTo(12.0, -1.5 + bob); vg.lineTo(4.5, -3.5 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim); vg.setLineWidth(1.6); vg.stroke()
  vg.setFillColor(steelHighlight); vg.fillRect(9, -4.5 + bob, 3, 1)

  mat.skinPolygon({ { 5, -1 + bob }, { 12, 0 + bob }, { 10.5, 3.3 + bob }, { 5.4, 1.5 + bob } }, polishedSteel, goldDark, 0.65)
  mat.skinGem(9, -2 + bob, 1.5, "#72521e", "#e6cd80", goldLight)
  if isDetailed then
    mat.skinLine({ { 5.8, -2.8 + bob }, { 11.8, -1.2 + bob } }, goldDark, 0.45)
    mat.skinLine({ { 6, -3.2 + bob }, { 12, -1.6 + bob } }, goldLight, 0.3)
    mat.skinLine({ { 6.3, -4.3 + bob }, { 7, -3.8 + bob }, { 7.8, -4 + bob } }, steelMid, 0.3)
    vg.setFillColor(goldGlint)
    vg.fillRect(5.6, -3.8 + bob, 0.55, 0.55)
    vg.fillRect(11.6, -2.3 + bob, 0.55, 0.55)
    mat.skinSprig(7, 0.8 + bob, 3, -0.65, "#e5ddc4", true)
    mat.skinLine({ { 10, 1 + bob }, { 11, 1.3 + bob } }, "#e9edf0", 0.4)
  end
  vg.pop()
  if atk then
    vg.pop()
  end

  -- 8. Hammer, Forearm & Gauntlets (unified IK rig across Idle, Walk, Charge & Attack)
  if isDashing then
    drawConsecratedPlate(bob, tFrame)
    drawChargeGrip(cCol, evolvedHammer, bob, tFrame, isDetailed)
    drawArmoredGauntlet(rchx, rchy, rux2, ruy2, false, armCols, isDetailed, "grip")
    drawArmoredForearm(fex, fey, fchx, fchy, true, armCols, isDetailed)
    drawArmoredGauntlet(fchx, fchy, fux2, fuy2, true, armCols, isDetailed, "grip")
  elseif atk then
    local p = math_max(0, math_min(1, hammerProgress))
    drawHammerSmear(p, bob, atk.smearIntensity, evolvedHammer, tFrame)

    if atk.impactFlash > 0.02 then
      local ix, iy = hammerLocalToWorld(atk.gripX, atk.gripY + bob, atk.hAngle, atk.hScale, 10.2, HEAD_CENTER_Y)
      drawGroundImpactBurst(ix, iy + 0.4, atk.impactFlash, evolvedHammer)
    end

    if not atk.hammerInBack then
      vg.push()
      vg.translate(atk.gripX, atk.gripY + bob)
      vg.rotate(atk.hAngle)
      vg.scale(atk.hScale, atk.hScale)
      vg.translate(0, -GRIP_MID_Y)
      M.drawHammer(cCol, evolvedHammer, atk.runeGlow, isDetailed)
      vg.pop()
    end

    if rearArmInFront then
      drawArmoredGauntlet(rchx, rchy, rux2, ruy2, false, armCols, isDetailed, rearGripMode)
    end
    drawArmoredForearm(fex, fey, fchx, fchy, true, armCols, isDetailed)
    drawArmoredGauntlet(fchx, fchy, fux2, fuy2, true, armCols, isDetailed, frontGripMode)
  else
    drawArmoredForearm(fex, fey, fchx, fchy, true, armCols, isDetailed)
    drawArmoredGauntlet(fchx, fchy, fux2, fuy2, true, armCols, isDetailed, "fist")
  end

  if isDashing then
    vg.pop()
    if dashY >= -0.3 then rolandUlt.drawRolandBarrier(dashX, dashY, dashAge, bob) end
  end

  if isRetaliating then
    if isDashing then
      vg.setStrokeColor(1, 220/255, 137/255, 0.65)
    else
      vg.setStrokeColor(0, 206/255, 201/255, 0.85)
    end
    vg.setLineWidth(2.2)
    vg.beginPath()
    for g = 0, 5 do
      local ga = (g * math_pi / 3) + tFrame * 0.05
      local gx = math_cos(ga) * 20
      local gy = math_sin(ga) * 20 + bob
      if g == 0 then vg.moveTo(gx, gy) else vg.lineTo(gx, gy) end
    end
    vg.closePath()
    vg.stroke()
  end
end

return M
