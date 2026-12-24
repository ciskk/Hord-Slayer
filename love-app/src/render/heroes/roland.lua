-- Sir Roland (KNIGHT) procedural GPU vector renderer + Holy Hammer model.
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local rolandUlt = require("src.render.rolandUlt")

local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_sqrt = math.sqrt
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

-- Analytic 2-bone IK solver returning elbow position (ex, ey).
local function solveElbow(sx, sy, hx, hy, l1, l2, bendSign)
  local dx = hx - sx
  local dy = hy - sy
  local dSq = dx * dx + dy * dy
  local maxReach = l1 + l2 - 0.1
  local minReach = math_abs(l1 - l2) + 0.1
  local d = math_sqrt(dSq)
  if d < 1e-4 then
    return sx + l1 * 0.5, sy + l1 * 0.5
  end
  if d > maxReach then d = maxReach end
  if d < minReach then d = minReach end
  local ux = dx / math_sqrt(dSq)
  local uy = dy / math_sqrt(dSq)
  local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
  local hSq = l1 * l1 - a * a
  local h = hSq > 0 and math_sqrt(hSq) or 0
  return sx + ux * a - uy * h * bendSign, sy + uy * a + ux * h * bendSign
end

local function drawArmSegment(x0, y0, x1, y1, w0, w1, fillCol, lightCol, darkCol, hiCol)
  local dx = x1 - x0
  local dy = y1 - y0
  local len = math_sqrt(dx * dx + dy * dy)
  if len < 0.25 then return end
  local nx = -dy / len
  local ny = dx / len

  -- Dark armor silhouette backing
  armSegPts[1][1], armSegPts[1][2] = x0 + nx * (w0 + 0.45), y0 + ny * (w0 + 0.45)
  armSegPts[2][1], armSegPts[2][2] = x1 + nx * (w1 + 0.45), y1 + ny * (w1 + 0.45)
  armSegPts[3][1], armSegPts[3][2] = x1 - nx * (w1 + 0.45), y1 - ny * (w1 + 0.45)
  armSegPts[4][1], armSegPts[4][2] = x0 - nx * (w0 + 0.45), y0 - ny * (w0 + 0.45)
  vg.setFillColor(darkCol)
  vg.fillPolygon(armSegPts)

  -- Main steel plate
  armSegPts[1][1], armSegPts[1][2] = x0 + nx * w0, y0 + ny * w0
  armSegPts[2][1], armSegPts[2][2] = x1 + nx * w1, y1 + ny * w1
  armSegPts[3][1], armSegPts[3][2] = x1 - nx * w1, y1 - ny * w1
  armSegPts[4][1], armSegPts[4][2] = x0 - nx * w0, y0 - ny * w0
  vg.setFillColor(fillCol)
  vg.fillPolygon(armSegPts)

  -- Lit upper bevel strip
  armSegPts[1][1], armSegPts[1][2] = x0 + nx * w0, y0 + ny * w0
  armSegPts[2][1], armSegPts[2][2] = x1 + nx * w1, y1 + ny * w1
  armSegPts[3][1], armSegPts[3][2] = x1 + nx * (w1 * 0.1), y1 + ny * (w1 * 0.1)
  armSegPts[4][1], armSegPts[4][2] = x0 + nx * (w0 * 0.1), y0 + ny * (w0 * 0.1)
  vg.setFillColor(lightCol)
  vg.fillPolygon(armSegPts)

  if hiCol then
    vg.setStrokeColor(hiCol)
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(x0 + nx * (w0 * 0.62), y0 + ny * (w0 * 0.62))
    vg.lineTo(x1 + nx * (w1 * 0.62), y1 + ny * (w1 * 0.62))
    vg.stroke()
  end
end

local function drawArmoredArm(sx, sy, hx, hy, isFront, steelDark, steelMid, steelLight, steelHighlight, goldTrim, goldLight, isDetailed)
  local bendSign = isFront and 1 or -1
  local ex, ey = solveElbow(sx, sy, hx, hy, 6.2, 6.2, bendSign)
  if isFront then
    drawArmSegment(sx, sy, ex, ey, 2.2, 1.9, steelMid, steelLight, steelDark, steelHighlight)
    drawArmSegment(ex, ey, hx, hy, 1.9, 1.75, steelMid, steelLight, steelDark, steelHighlight)
  else
    drawArmSegment(sx, sy, ex, ey, 2.0, 1.75, steelDark, steelMid, steelDark, nil)
    drawArmSegment(ex, ey, hx, hy, 1.75, 1.6, steelDark, steelMid, steelDark, nil)
  end

  -- Elbow couter
  vg.setFillColor(steelDark)
  vg.fillCircle(ex, ey, isFront and 2.15 or 1.85, 10)
  vg.setFillColor(isFront and goldTrim or "#8f7136")
  vg.fillCircle(ex, ey, isFront and 1.35 or 1.1, 10)
  if isFront then
    vg.setFillColor(goldLight)
    vg.fillRect(ex - 0.5, ey - 0.5, 0.9, 0.9)
    if isDetailed then
      mat.skinLine({ { ex - 1.1, ey - 1.1 }, { ex + 1.1, ey + 1.1 } }, steelDark, 0.35)
    end
  end
end

-- Gauntlet drawn directly inside hammer local coordinates so hands stay 100% locked onto leather wraps.
local function drawHammerGauntlet(gripY, steelDark, steelLight, goldTrim, goldLight, isFront, isDetailed)
  local w = isFront and 7.2 or 6.6
  local h = 4.2
  local x0 = -w * 0.5
  local y0 = gripY - h * 0.5
  vg.setFillColor(steelDark)
  vg.fillRect(x0, y0, w, h)
  vg.setFillColor(isFront and steelLight or "#7c8d9e")
  vg.fillRect(x0 + 0.45, y0 + 0.4, w - 0.9, 1.85)
  vg.setFillColor(goldTrim)
  vg.fillRect(x0, y0 + h - 0.95, w, 0.95)
  vg.setFillColor(goldLight)
  vg.fillRect(x0 + 0.4, y0 + h - 0.95, w - 0.8, 0.4)
  vg.setStrokeColor(steelDark)
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.moveTo(-1.15, y0 + 0.35); vg.lineTo(-1.15, y0 + h - 1.0)
  vg.moveTo(1.15, y0 + 0.35); vg.lineTo(1.15, y0 + h - 1.0)
  vg.stroke()
  if isDetailed and isFront then
    vg.setFillColor("#ffffff")
    vg.fillRect(x0 + 0.7, y0 + 0.55, 1.2, 0.55)
  end
end

local function evalHammerAttack(p, tFrame, out)
  p = math_max(0, math_min(1, p or 0))
  out = out or atkOut
  local hScale = 1.0
  local gripX, gripY, hAngle
  local bodyTilt, bodyShiftX, bodyShiftY, stanceSpread
  local runeGlow, smearIntensity, impactFlash, handAttach = 1.0, 0, 0, 1.0

  if p < 0.30 then
    -- Phase 1: Anticipation / Windup
    local tW = p / 0.30
    local eW = 1 - (1 - tW) ^ 2.4
    gripX = 3.5 + (2.0 - 3.5) * eW
    gripY = 1.5 + (-9.5 - 1.5) * eW
    hAngle = -0.68 + (-1.02 - (-0.68)) * eW
    bodyTilt = -0.11 * eW
    bodyShiftX = -1.5 * eW
    bodyShiftY = -1.4 * eW
    stanceSpread = 0.5 * eW
    runeGlow = 0.8 + eW * 1.1
  elseif p < 0.48 then
    -- Phase 2: Explosive Downswing
    local tS = (p - 0.30) / 0.18
    local eS = tS ^ 1.85
    local arc = math_sin(tS * math_pi)
    gripX = 2.0 + 6.2 * eS + 3.4 * arc
    gripY = -9.5 + 11.3 * eS - 2.6 * arc
    hAngle = -1.02 + 2.80 * eS
    bodyTilt = -0.11 + (0.16 - (-0.11)) * eS
    bodyShiftX = -1.5 + (2.2 - (-1.5)) * eS
    bodyShiftY = -1.4 + (1.8 - (-1.4)) * eS
    stanceSpread = 0.5 + 0.5 * eS
    runeGlow = 2.0
    smearIntensity = math_min(1.0, arc * 0.9 + tS * 0.55)
  elseif p < 0.70 then
    -- Phase 3: Heavy Ground Impact & Hitstop Hold
    local tH = (p - 0.48) / 0.22
    local vib = (tH < 0.45) and ((1 - tH / 0.45) * 0.85) or 0
    gripX = 8.2 + math_sin(tFrame * 2.9) * vib
    gripY = 1.8 + math_cos(tFrame * 3.3) * vib
    hAngle = 1.78 + 0.03 * (1 - tH)
    bodyTilt = 0.16 - 0.04 * tH
    bodyShiftX = 2.2 - 0.4 * tH
    bodyShiftY = 1.8 - 0.5 * tH
    stanceSpread = 1.0
    runeGlow = 1.9 - tH * 0.7
    impactFlash = (tH < 0.45) and (1 - tH / 0.45) or 0
    smearIntensity = (tH < 0.12) and ((1 - tH / 0.12) * 0.42) or 0
  else
    -- Phase 4: Weighty Recovery into Dorsal Holster
    local tR = (p - 0.70) / 0.30
    local eR = 0.5 - 0.5 * math_cos(tR * math_pi)
    local hx0, hy0 = localToWorld(HOLSTER_X, HOLSTER_Y, HOLSTER_ANGLE, HOLSTER_SCALE, 0, GRIP_MID_Y)
    if tR < 0.75 then
      local tLift = tR / 0.75
      local eLift = 0.5 - 0.5 * math_cos(tLift * math_pi)
      gripX = 8.2 + (3.0 - 8.2) * eLift
      gripY = 1.8 + (4.9 - 1.8) * eLift - 7.5 * math_sin(tLift * math_pi)
      hAngle = 1.78 + (-0.58 - 1.78) * eLift
      handAttach = 1.0
      hScale = 1.0
    else
      local tSet = (tR - 0.75) / 0.25
      local eSet = 0.5 - 0.5 * math_cos(tSet * math_pi)
      gripX = 3.0 + (hx0 - 3.0) * eSet
      gripY = 4.9 + (hy0 - 4.9) * eSet
      hAngle = HOLSTER_ANGLE
      hScale = 1.0 + (HOLSTER_SCALE - 1.0) * eSet
      handAttach = 1.0 - eSet
    end
    bodyTilt = 0.12 * (1 - eR)
    bodyShiftX = 1.8 * (1 - eR)
    bodyShiftY = 1.3 * (1 - eR)
    stanceSpread = 1.0 * (1 - eR)
    runeGlow = 1.2 - 0.55 * eR
  end

  out.gripX = gripX
  out.gripY = gripY
  out.hAngle = hAngle
  out.hScale = hScale
  out.bodyTilt = bodyTilt
  out.bodyShiftX = bodyShiftX
  out.bodyShiftY = bodyShiftY
  out.stanceSpread = stanceSpread
  out.runeGlow = runeGlow
  out.smearIntensity = smearIntensity
  out.impactFlash = impactFlash
  out.handAttach = handAttach
  return out
end

local function drawHammerSmear(p, bob, smearIntensity, isEvolved, tFrame)
  if smearIntensity <= 0.02 then return end
  local pEnd = math_min(p, 0.48)
  local span = (p <= 0.48) and 0.105 or math_max(0.04, 0.105 - (p - 0.48) * 1.8)
  local pStart = math_max(0.30, pEnd - span)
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

function M.drawHammer(cCol, isEvolved, runeGlowMult, isDetailed)
  runeGlowMult = runeGlowMult or 1.0
  local hammerSteel = isEvolved and "#4a2410" or (cCol.hammerSteel or "#536779")
  local hammerSteelLight = isEvolved and "#eb8e34" or (cCol.hammerSteelLight or "#98afbf")
  local hammerSteelDark = isEvolved and "#241108" or (cCol.hammerSteelDark or "#293849")
  local hammerGold = isEvolved and "#f39c12" or (cCol.hammerGold or "#c7a15d")
  local hammerGoldLight = isEvolved and "#ffeaa7" or (cCol.hammerGoldLight or "#f3db9e")
  local goldDark = isEvolved and "#8f4a0c" or (cCol.trimDark or "#76502d")
  local hammerRune = isEvolved and "#ff7675" or (cCol.hammerRune or "#f5d26b")
  local hammerRuneGlow = isEvolved and "#fff5e6" or (cCol.hammerRuneGlow or "#fff5d6")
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
  -- Upper grip wrap (hand 1 center y = 10.6)
  vg.setFillGradient(mat.skinGradient(-1.45, 8.4, 2.9, 0, gripDark, gripMid, gripLight))
  vg.fillPolygon({ { -1.45, 8.4 }, { 1.45, 8.4 }, { 1.4, 13.0 }, { -1.4, 13.0 } })
  for i = 0, 3 do
    local wy = 8.95 + i * 1.05
    mat.skinLine({ { -1.42, wy - 0.15 }, { 1.42, wy + 0.55 } }, gripDark, 0.65)
    mat.skinLine({ { -1.35, wy - 0.42 }, { 1.35, wy + 0.25 } }, gripHighlight, 0.38)
  end

  -- Lower grip wrap (hand 2 center y = 16.1)
  vg.setFillGradient(mat.skinGradient(-1.4, 14.0, 2.8, 0, gripDark, gripMid, gripLight))
  vg.fillPolygon({ { -1.4, 14.0 }, { 1.4, 14.0 }, { 1.35, 18.2 }, { -1.35, 18.2 } })
  for i = 0, 3 do
    local wy = 14.55 + i * 0.98
    mat.skinLine({ { -1.38, wy - 0.15 }, { 1.38, wy + 0.52 } }, gripDark, 0.62)
    mat.skinLine({ { -1.32, wy - 0.40 }, { 1.32, wy + 0.22 } }, gripHighlight, 0.35)
  end

  -- Three Burnished Gold Collar Rings delimiting grip zones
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
  -- Left bright bevel triangle & right shadow bevel triangle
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
  -- Central octagonal beveled steel block
  vg.setFillGradient(headSteel)
  vg.fillPolygon({
    { -6.0, -12.6 }, { 6.0, -12.6 }, { 7.2, -11.4 },
    { 7.2, -4.0 }, { 6.0, -2.8 }, { -6.0, -2.8 },
    { -7.2, -4.0 }, { -7.2, -11.4 }
  })
  -- Top bevel highlight & bottom shadow band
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
    -- Hammered outer face bevel
    mat.skinPolygon({
      { side * 9.3, -11.35 }, { side * 10.2, -11.2 },
      { side * 10.2, -4.2 }, { side * 9.3, -4.05 }
    }, hammerSteelLight)
    mat.skinLine({ { side * 8.1, -11.4 }, { side * 8.1, -4.0 } }, hammerGold, 0.55)
    mat.skinLine({ { side * 9.9, -10.8 }, { side * 9.9, -4.6 } }, steelHighlight, 0.45)

    if isEvolved then
      -- Consecrated upper & lower wing flanges on evolved warhammer
      mat.skinPolygon({
        { side * 9.6, -11.2 }, { side * 11.4, -12.7 }, { side * 10.4, -9.2 }
      }, forgedGold, hammerGoldLight, 0.4)
      mat.skinPolygon({
        { side * 9.6, -4.2 }, { side * 11.4, -2.7 }, { side * 10.4, -6.2 }
      }, forgedGold, hammerGoldLight, 0.4)
    end
  end

  -- Recessed dark-steel side panels with subtle rune rivets
  for _, side in ipairs({ -1, 1 }) do
    local px = side > 0 and 2.3 or -6.8
    vg.setFillColor(hammerSteelDark)
    vg.fillRect(px, -10.5, 4.5, 5.6)
    vg.setStrokeColor(hammerSteel)
    vg.setLineWidth(0.35)
    vg.strokeRect(px, -10.5, 4.5, 5.6)
    if isEvolved then
      vg.setFillColor(1, 118/255, 117/255, 0.35 + math_min(0.45, runeGlowMult * 0.18))
      vg.fillRect(px + 0.9, -9.3, 2.7, 3.2)
    end
    if isDetailed then
      mat.skinLine({ { side * 3.1, -8.5 }, { side * 4.55, -7.75 }, { side * 6.0, -8.5 } }, isEvolved and "#ffd28a" or hammerGoldLight, 0.35)
      mat.skinLine({ { side * 4.55, -9.4 }, { side * 4.55, -6.1 } }, isEvolved and "#ff9f7f" or hammerSteelLight, 0.3)
      vg.setFillColor(hammerGoldLight)
      vg.fillRect(side * 6.2 - 0.3, -10.0, 0.6, 0.6)
      vg.fillRect(side * 6.2 - 0.3, -5.9, 0.6, 0.6)
    end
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

local function drawChargeGrip(cCol, evolved, bob, t, isDetailed)
  local weight = math_sin(t * 0.38)
  vg.push()
  vg.translate(2 + weight * 0.35, 4 + bob)
  vg.rotate(0.95 + weight * 0.045)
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
  for _, y in ipairs({ GRIP_UPPER_Y, GRIP_LOWER_Y }) do
    vg.setFillColor("#354151"); vg.fillRect(-3.8, y - 2.1, 7.6, 4.2)
    vg.setFillColor("#b6c4cd"); vg.fillRect(-3.3, y - 1.7, 6.6, 1.9)
    vg.setFillColor("#edc776"); vg.fillRect(-3.8, y + 1.2, 7.6, 0.9)
    vg.setStrokeColor("#526174"); vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(-1, y - 1.8); vg.lineTo(-1, y + 0.9)
    vg.moveTo(1, y - 1.8); vg.lineTo(1, y + 0.9)
    vg.stroke()
  end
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

  local atk = isHammerAttacking and evalHammerAttack(hammerProgress, tFrame, atkOut) or nil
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

  vg.clip(function() capeOuterPath(); vg.fill() end, function()
    mat.skinLine({ { -4, -1 + bob }, { -10 - math_abs(capeWave * 0.8), 13.8 + bob } }, capeHighlight, 0.7)
    mat.skinLine({ { -6, 1 + bob }, { -13 - math_abs(capeWave), 14 + bob } }, capeShadow, 1.4)
    if isDetailed then
      mat.skinLine({ { -5.5, 3 + bob }, { -8 - math_abs(capeWave * 0.6), 13.8 + bob } }, "#c39bd52e", 0.35)
      for i = 0, 4 do
        local x = -12.6 + i * 1.7 - math_abs(capeWave * (0.8 - i * 0.1))
        mat.skinLine({ { x, 14.5 + bob }, { x + 0.4, 14.1 + bob } }, goldLight, 0.3)
      end
    end
  end)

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

  -- 2. Dorsal Holstered Hammer / Rear Attack Arm
  if not isHammerAttacking and not isDashing then
    local holsterSway = isMoving and (legSwing * 0.012) or (math_sin(tFrame * 0.05) * 0.008)
    vg.push()
    vg.translate(HOLSTER_X, HOLSTER_Y + bob)
    vg.rotate(HOLSTER_ANGLE + holsterSway)
    vg.scale(HOLSTER_SCALE, HOLSTER_SCALE)
    M.drawHammer(cCol, evolvedHammer, math_sin(tFrame * 0.1) * 0.25 + 0.65, isDetailed)
    vg.pop()
  elseif atk and atk.handAttach > 0.05 then
    local rsx, rsy = torsoToWorld(bodyShiftX, bodyShiftY, bodyTilt, -8.5, -2.5 + bob)
    local rhx, rhy = hammerLocalToWorld(atk.gripX, atk.gripY + bob, atk.hAngle, atk.hScale, 0, GRIP_LOWER_Y)
    drawArmoredArm(rsx, rsy, rhx, rhy, false, steelDark, steelMid, steelLight, steelHighlight, goldTrim, goldLight, isDetailed)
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

  -- Belt, Diagonal Baldric, Buckle & Oath Parchment
  vg.setFillGradient(mat.skinGradient(-7, 4.5 + bob, 0, 3.2, leatherLight, leather, leatherDark))
  vg.fillRect(-7, 4.5 + bob, 14, 3.2)
  vg.setStrokeColor(leather); vg.setLineWidth(2.4)
  vg.polyline({ { -6, -4 + bob }, { 5, 5 + bob } })
  mat.skinLine({ { -5.9, -4.5 + bob }, { 5.3, 4.6 + bob } }, leatherLight, 0.45)
  if isDetailed then
    mat.skinLine({ { -6.3, 5 + bob }, { -3.3, 5 + bob } }, leatherLight, 0.3)
    mat.skinLine({ { 3.3, 5 + bob }, { 6.3, 5 + bob } }, leatherLight, 0.3)
    for i = 0, 3 do
      local x = -4.8 + i * 2.4
      local y = -3 + i * 1.96 + bob
      mat.skinLine({ { x, y }, { x + 0.3, y - 0.35 } }, "#d3b57b", 0.25)
    end
  end
  vg.setFillColor(steelLight)
  vg.fillRect(-3, -1.8 + bob, 1.2, 1.2)
  vg.fillRect(1, 1.6 + bob, 1.2, 1.2)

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

  -- 5. Rear Arm & Pauldron
  vg.setFillColor(steelDark); vg.fillRect(-11, -3 + bob, 4, 8)
  vg.setFillColor(steelMid); vg.fillRect(-10.5, -2 + bob, 3.5, 6)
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

  -- 6. Greathelm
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

  vg.clip(function() helmPath(); vg.fill() end, function()
    mat.skinPolygon({ { -4.3, -14.8 + bob }, { 6.7, -13.5 + bob }, { 6.2, -12.4 + bob }, { -4.8, -13.7 + bob } }, "#edf6ff28")
    if isDetailed then
      mat.skinLine({ { -3.3, -14.5 + bob }, { 5.6, -13.4 + bob } }, steelLight, 0.35)
      mat.skinLine({ { -3, -7 + bob }, { 0.6, -7 + bob } }, steelLight, 0.35)
    end
  end)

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

  -- 7. Front Pauldron
  if atk then
    local pauldronLift = (hammerProgress < 0.30 and (hammerProgress / 0.30) * -0.22)
      or (hammerProgress < 0.48 and (-0.22 + ((hammerProgress - 0.30) / 0.18) * 0.36))
      or (hammerProgress < 0.70 and 0.14)
      or (0.14 * (1 - (hammerProgress - 0.70) / 0.30))
    vg.push()
    vg.translate(8, -3 + bob)
    vg.rotate(bodyTilt * 0.4 + pauldronLift)
    vg.translate(-8, 3 - bob)
  end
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
  if atk then
    vg.pop()
    vg.pop()
  end

  -- 8. Arms & Hammer Grip
  if isDashing then
    drawConsecratedPlate(bob, tFrame)
    mat.skinLine({ { -9, 0 + bob }, { -6, 5 + bob }, { 2, 7 + bob } }, steelDark, 4.5)
    mat.skinLine({ { 9, 0 + bob }, { 7, 3 + bob }, { 4, 4 + bob } }, steelLight, 4)
    drawChargeGrip(cCol, evolvedHammer, bob, tFrame, isDetailed)
  elseif atk then
    local p = math_max(0, math_min(1, hammerProgress))
    drawHammerSmear(p, bob, atk.smearIntensity, evolvedHammer, tFrame)

    if atk.impactFlash > 0.02 then
      local ix, iy = hammerLocalToWorld(atk.gripX, atk.gripY + bob, atk.hAngle, atk.hScale, 10.2, HEAD_CENTER_Y)
      drawGroundImpactBurst(ix, iy + 0.4, atk.impactFlash, evolvedHammer)
    end

    vg.push()
    vg.translate(atk.gripX, atk.gripY + bob)
    vg.rotate(atk.hAngle)
    vg.scale(atk.hScale, atk.hScale)
    vg.translate(0, -GRIP_MID_Y)
    M.drawHammer(cCol, evolvedHammer, atk.runeGlow, isDetailed)
    if atk.handAttach > 0.05 then
      drawHammerGauntlet(GRIP_LOWER_Y, steelDark, steelLight, goldTrim, goldLight, false, isDetailed)
    end
    vg.pop()

    -- Front articulated IK arm (drawn beneath front gauntlet knuckles so hand wraps seamlessly around leather grip)
    local fsx, fsy = torsoToWorld(bodyShiftX, bodyShiftY, bodyTilt, 8.5, -2.5 + bob)
    local fhxGrip, fhyGrip = hammerLocalToWorld(atk.gripX, atk.gripY + bob, atk.hAngle, atk.hScale, 0, GRIP_UPPER_Y)
    local idleHandX, idleHandY = 8.6, 4.8 + bob
    local attach = atk.handAttach
    local fhx = idleHandX + (fhxGrip - idleHandX) * attach
    local fhy = idleHandY + (fhyGrip - idleHandY) * attach
    if attach > 0.05 then
      drawArmoredArm(fsx, fsy, fhx, fhy, true, steelDark, steelMid, steelLight, steelHighlight, goldTrim, goldLight, isDetailed)
      vg.push()
      vg.translate(atk.gripX, atk.gripY + bob)
      vg.rotate(atk.hAngle)
      vg.scale(atk.hScale, atk.hScale)
      vg.translate(0, -GRIP_MID_Y)
      drawHammerGauntlet(GRIP_UPPER_Y, steelDark, steelLight, goldTrim, goldLight, true, isDetailed)
      vg.pop()
    else
      vg.setFillColor(steelMid); vg.fillRect(6, -2 + bob, 4.5, 7.5)
      vg.setFillColor(steelLight); vg.fillRect(7, -1.5 + bob, 1.8, 6.5)
      vg.setFillColor(steelHighlight); vg.fillRect(7.5, -1.0 + bob, 0.7, 5.0)
      vg.setFillColor(steelDark); vg.fillRect(6.5, 3 + bob, 4.5, 3.5)
      vg.setFillColor(goldTrim); vg.fillRect(7.5, 4 + bob, 2.2, 2.0)
      vg.setFillColor(goldLight); vg.fillRect(8.0, 4.2 + bob, 1.0, 1.0)
    end
  else
    vg.setFillColor(steelMid); vg.fillRect(6, -2 + bob, 4.5, 7.5)
    vg.setFillColor(steelLight); vg.fillRect(7, -1.5 + bob, 1.8, 6.5)
    vg.setFillColor(steelHighlight); vg.fillRect(7.5, -1.0 + bob, 0.7, 5.0)
    vg.setFillColor(steelDark); vg.fillRect(6.5, 3 + bob, 4.5, 3.5)
    vg.setFillColor(goldTrim); vg.fillRect(7.5, 4 + bob, 2.2, 2.0)
    vg.setFillColor(goldLight); vg.fillRect(8.0, 4.2 + bob, 1.0, 1.0)
    if isDetailed then
      mat.skinLine({ { 6.7, 0.4 + bob }, { 9.9, 0.4 + bob } }, steelDark, 0.4)
      mat.skinLine({ { 6.9, 0.8 + bob }, { 9.8, 0.8 + bob } }, steelLight, 0.3)
      mat.skinLine({ { 9.3, 3.4 + bob }, { 9.3, 5.9 + bob } }, steelMid, 0.35)
      mat.skinLine({ { 10.1, 3.4 + bob }, { 10.1, 5.9 + bob } }, steelMid, 0.35)
    end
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
