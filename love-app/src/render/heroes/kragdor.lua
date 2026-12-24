-- Kragdor (BARBARIAN) procedural GPU vector renderer — Norse Berserker with 2-bone IK arms,
-- unified Skeggöx axe (holster & throw), organic wolf-fur mantle, readable skull pauldron,
-- and multi-phase Ancestral Roar choreography.
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local kragdorUlt = require("src.render.kragdorUlt")
local kragdorAxe = require("src.render.heroes.kragdorAxe")

local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_sqrt = math.sqrt
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

-- Dorsal holster anchored so blade rises above back shoulder and pommel stays well above boots/dais.
local HOLSTER_X = -3.0
local HOLSTER_Y = -7.2
local HOLSTER_ANGLE = -0.52
local HOLSTER_SCALE = 0.84

-- Preallocated scratch buffers (zero per-frame allocations)
local armSegPts = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local throwSmearQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local poseOut = {}
local axeOptsScratch = {}
local armColsScratch = {}

local ARM_L1 = 4.6
local ARM_L2 = 4.4
local LIGHT_X = 0.28
local LIGHT_Y = -0.96
local RELEASE_P = 0.60

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

-- Analytic 2-bone IK solver with pole target: picks the elbow candidate closest to (poleX, poleY)
-- so elbows never invert ("chicken wing") or snap across poses.
local function solveElbowToward(sx, sy, hx, hy, l1, l2, poleX, poleY)
  local dx = hx - sx
  local dy = hy - sy
  local dSq = dx * dx + dy * dy
  local dRaw = math_sqrt(dSq)
  if dRaw < 1e-4 then
    return sx + l1 * 0.5, sy + l1 * 0.5
  end
  local maxReach = l1 + l2 - 0.1
  local minReach = math_abs(l1 - l2) + 0.1
  local d = dRaw
  if d > maxReach then d = maxReach end
  if d < minReach then d = minReach end
  local ux = dx / dRaw
  local uy = dy / dRaw
  local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
  local hSq = l1 * l1 - a * a
  local h = hSq > 0 and math_sqrt(hSq) or 0
  local e1x = sx + ux * a - uy * h
  local e1y = sy + uy * a + ux * h
  local e2x = sx + ux * a + uy * h
  local e2y = sy + uy * a - ux * h
  local d1 = (e1x - poleX) * (e1x - poleX) + (e1y - poleY) * (e1y - poleY)
  local d2 = (e2x - poleX) * (e2x - poleX) + (e2y - poleY) * (e2y - poleY)
  if d1 <= d2 then return e1x, e1y end
  return e2x, e2y
end

local function fillOrientedSeg(x0, y0, x1, y1, w0, w1, nx, ny)
  armSegPts[1][1], armSegPts[1][2] = x0 + nx * w0, y0 + ny * w0
  armSegPts[2][1], armSegPts[2][2] = x1 + nx * w1, y1 + ny * w1
  armSegPts[3][1], armSegPts[3][2] = x1 - nx * w1, y1 - ny * w1
  armSegPts[4][1], armSegPts[4][2] = x0 - nx * w0, y0 - ny * w0
  vg.fillPolygon(armSegPts)
end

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

local function drawBarbarianFist(hx, hy, ux, uy, isFront, cols, isDetailed)
  local skinFill = isFront and cols.skin or cols.skinShadow
  local skinHi = isFront and cols.skinHigh or cols.skin
  local skinSh = "#522510"
  local nx, ny = -uy, ux
  if (nx * LIGHT_X + ny * LIGHT_Y) < 0 then
    nx, ny = -nx, -ny
  end
  local rFist = isFront and 1.78 or 1.62

  -- Contoured fist silhouette
  vg.setFillColor(skinSh)
  vg.fillCircle(hx, hy, rFist + 0.36, 12)
  vg.setFillColor(skinFill)
  vg.fillCircle(hx, hy, rFist, 12)

  -- Tucked thumb volume along inner wrist edge (aligned to forearm axis)
  local tx = hx - ux * 0.45 - nx * (rFist * 0.58)
  local ty = hy - uy * 0.45 - ny * (rFist * 0.58)
  vg.setFillColor(skinSh)
  vg.fillCircle(tx, ty, rFist * 0.52, 8)
  vg.setFillColor(skinFill)
  vg.fillCircle(tx, ty, rFist * 0.40, 8)

  -- Soft knuckle highlight facing fixed global light
  vg.setFillColor(skinHi)
  vg.fillCircle(hx + ux * 0.38 + nx * 0.42, hy + uy * 0.38 + ny * 0.42, rFist * 0.46, 8)
  if isDetailed then
    vg.setStrokeColor(skinSh)
    vg.setLineWidth(0.32)
    vg.setLineCap("round")
    vg.beginPath()
    vg.moveTo(hx + ux * 0.35 - nx * 0.55, hy + uy * 0.35 - ny * 0.55)
    vg.lineTo(hx + ux * 0.35 + nx * 0.55, hy + uy * 0.35 + ny * 0.55)
    vg.stroke()
  end
end

-- Seamless 4-pass muscular barbarian arm with Pole-Target 2-bone IK, directional shading,
-- riveted Nordic bracer, and forearm-aligned fist.
local function drawBarbarianArm(sx, sy, hx, hy, poleX, poleY, isFront, cols, isBerserk, isDetailed, tFrame, deferFist)
  local ex, ey = solveElbowToward(sx, sy, hx, hy, ARM_L1, ARM_L2, poleX, poleY)
  local skinFill = isFront and cols.skin or cols.skinShadow
  local skinHi = isFront and cols.skinHigh or cols.skin
  local skinSh = "#522510"
  local skinMidSh = "#7d3d1e"

  local ux1, uy1, nx1, ny1, len1 = segLitNormal(sx, sy, ex, ey)
  local ux2, uy2, nx2, ny2, len2 = segLitNormal(ex, ey, hx, hy)
  local rSh = isFront and 2.55 or 2.35
  local wBicep = isFront and 2.25 or 2.05
  local wElbow = isFront and 1.85 or 1.70
  local wWrist = isFront and 1.55 or 1.42
  local outline = 0.40

  -- PASS 1: Unified outer contour (zero internal seams!)
  vg.setFillColor(skinSh)
  vg.fillCircle(sx, sy, rSh + outline, 12)
  if len1 > 0.25 then
    fillOrientedSeg(sx, sy, ex, ey, wBicep + outline, wElbow + outline, nx1, ny1)
  end
  vg.fillCircle(ex, ey, wElbow + outline, 10)
  if len2 > 0.25 then
    fillOrientedSeg(ex, ey, hx, hy, wElbow + outline, wWrist + outline, nx2, ny2)
  end

  -- PASS 2: Seamless muscle fill across shoulder, bicep, elbow & forearm
  vg.setFillColor(skinFill)
  vg.fillCircle(sx, sy, rSh, 12)
  if len1 > 0.25 then
    fillOrientedSeg(sx, sy, ex, ey, wBicep, wElbow, nx1, ny1)
  end
  vg.fillCircle(ex, ey, wElbow, 10)
  if len2 > 0.25 then
    fillOrientedSeg(ex, ey, hx, hy, wElbow, wWrist, nx2, ny2)
  end

  -- PASS 3: Fixed directional light & shadow (consistent across all arm angles!)
  vg.setFillColor(skinHi)
  vg.fillEllipse(sx + LIGHT_X * 0.72, sy + LIGHT_Y * 0.72, rSh * 0.56, rSh * 0.36, -0.25, 10)
  if len1 > 0.25 then
    vg.setFillColor(skinHi)
    armSegPts[1][1], armSegPts[1][2] = sx + nx1 * wBicep, sy + ny1 * wBicep
    armSegPts[2][1], armSegPts[2][2] = ex + nx1 * wElbow, ey + ny1 * wElbow
    armSegPts[3][1], armSegPts[3][2] = ex + nx1 * (wElbow * 0.14), ey + ny1 * (wElbow * 0.14)
    armSegPts[4][1], armSegPts[4][2] = sx + nx1 * (wBicep * 0.14), sy + ny1 * (wBicep * 0.14)
    vg.fillPolygon(armSegPts)

    vg.setFillColor(skinMidSh)
    armSegPts[1][1], armSegPts[1][2] = sx - nx1 * (wBicep * 0.45), sy - ny1 * (wBicep * 0.45)
    armSegPts[2][1], armSegPts[2][2] = ex - nx1 * (wElbow * 0.45), ey - ny1 * (wElbow * 0.45)
    armSegPts[3][1], armSegPts[3][2] = ex - nx1 * wElbow, ey - ny1 * wElbow
    armSegPts[4][1], armSegPts[4][2] = sx - nx1 * wBicep, sy - ny1 * wBicep
    vg.fillPolygon(armSegPts)
  end
  if len2 > 0.25 then
    vg.setFillColor(skinHi)
    armSegPts[1][1], armSegPts[1][2] = ex + nx2 * wElbow, ey + ny2 * wElbow
    armSegPts[2][1], armSegPts[2][2] = hx + nx2 * wWrist, hy + ny2 * wWrist
    armSegPts[3][1], armSegPts[3][2] = hx + nx2 * (wWrist * 0.2), hy + ny2 * (wWrist * 0.2)
    armSegPts[4][1], armSegPts[4][2] = ex + nx2 * (wElbow * 0.2), ey + ny2 * (wElbow * 0.2)
    vg.fillPolygon(armSegPts)
  end

  -- Berserk glowing vein / rune mark along bicep
  if isBerserk and len1 > 0.5 then
    local pulse = 0.65 + 0.3 * math_sin(tFrame * 0.22)
    vg.setStrokeColor(1.0, 210 / 255, 145 / 255, pulse)
    vg.setLineWidth(0.70)
    vg.setLineCap("round")
    vg.beginPath()
    vg.moveTo(sx + ux1 * (len1 * 0.24), sy + uy1 * (len1 * 0.24))
    vg.lineTo(sx + ux1 * (len1 * 0.56) + nx1 * 0.42, sy + uy1 * (len1 * 0.56) + ny1 * 0.42)
    vg.lineTo(sx + ux1 * (len1 * 0.84), sy + uy1 * (len1 * 0.84))
    vg.stroke()
  end

  -- PASS 4: Nordic riveted leather & iron bracer (26%..82% of forearm) + sculpted fist
  if len2 > 0.8 then
    local bx0, by0 = ex + ux2 * (len2 * 0.26), ey + uy2 * (len2 * 0.26)
    local bx1, by1 = ex + ux2 * (len2 * 0.82), ey + uy2 * (len2 * 0.82)
    vg.setFillColor("#0f0906")
    fillOrientedSeg(bx0, by0, bx1, by1, 2.28, 2.18, nx2, ny2)
    vg.setFillColor(cols.leatherDark)
    fillOrientedSeg(bx0, by0, bx1, by1, 1.98, 1.88, nx2, ny2)
    -- Leather lit strip
    vg.setFillColor(cols.leatherLight)
    armSegPts[1][1], armSegPts[1][2] = bx0 + nx2 * 1.92, by0 + ny2 * 1.92
    armSegPts[2][1], armSegPts[2][2] = bx1 + nx2 * 1.82, by1 + ny2 * 1.82
    armSegPts[3][1], armSegPts[3][2] = bx1 + nx2 * 0.45, by1 + ny2 * 0.45
    armSegPts[4][1], armSegPts[4][2] = bx0 + nx2 * 0.45, by0 + ny2 * 0.45
    vg.fillPolygon(armSegPts)

    -- Beveled iron reinforcement plate
    local px0, py0 = ex + ux2 * (len2 * 0.36), ey + uy2 * (len2 * 0.36)
    local px1, py1 = ex + ux2 * (len2 * 0.72), ey + uy2 * (len2 * 0.72)
    vg.setFillColor(cols.iron)
    fillOrientedSeg(px0, py0, px1, py1, 1.12, 1.06, nx2, ny2)
    vg.setFillColor(cols.axeSteelLight)
    armSegPts[1][1], armSegPts[1][2] = px0 + nx2 * 1.08, py0 + ny2 * 1.08
    armSegPts[2][1], armSegPts[2][2] = px1 + nx2 * 1.02, py1 + ny2 * 1.02
    armSegPts[3][1], armSegPts[3][2] = px1 + nx2 * 0.12, py1 + ny2 * 0.12
    armSegPts[4][1], armSegPts[4][2] = px0 + nx2 * 0.12, py0 + ny2 * 0.12
    vg.fillPolygon(armSegPts)

    -- Twin bronze rivets
    vg.setFillColor(cols.brass)
    vg.fillCircle(px0 + (px1 - px0) * 0.22, py0 + (py1 - py0) * 0.22, 0.38, 6)
    vg.fillCircle(px1 - (px1 - px0) * 0.22, py1 - (py1 - py0) * 0.22, 0.38, 6)
  end

  if not deferFist then
    drawBarbarianFist(hx, hy, ux2, uy2, isFront, cols, isDetailed)
  end
  return ux2, uy2
end

-- Upper-arm pass (deltoid -> bicep -> elbow) so shoulder armor/fur can cleanly drape OVER the deltoid.
local function drawBarbarianUpperArm(sx, sy, ex, ey, isFront, cols, isBerserk, tFrame)
  local skinFill = isFront and cols.skin or cols.skinShadow
  local skinHi = isFront and cols.skinHigh or cols.skin
  local skinSh = "#522510"
  local skinMidSh = "#7d3d1e"

  local ux1, uy1, nx1, ny1, len1 = segLitNormal(sx, sy, ex, ey)
  local rSh = isFront and 2.55 or 2.35
  local wBicep = isFront and 2.25 or 2.05
  local wElbow = isFront and 1.85 or 1.70
  local outline = 0.40

  -- Outer contour
  vg.setFillColor(skinSh)
  vg.fillCircle(sx, sy, rSh + outline, 12)
  if len1 > 0.25 then
    fillOrientedSeg(sx, sy, ex, ey, wBicep + outline, wElbow + outline, nx1, ny1)
  end
  vg.fillCircle(ex, ey, wElbow + outline, 10)

  -- Muscle fill
  vg.setFillColor(skinFill)
  vg.fillCircle(sx, sy, rSh, 12)
  if len1 > 0.25 then
    fillOrientedSeg(sx, sy, ex, ey, wBicep, wElbow, nx1, ny1)
  end
  vg.fillCircle(ex, ey, wElbow, 10)

  -- Fixed directional light & shadow
  vg.setFillColor(skinHi)
  vg.fillEllipse(sx + LIGHT_X * 0.72, sy + LIGHT_Y * 0.72, rSh * 0.56, rSh * 0.36, -0.25, 10)
  if len1 > 0.25 then
    vg.setFillColor(skinHi)
    armSegPts[1][1], armSegPts[1][2] = sx + nx1 * wBicep, sy + ny1 * wBicep
    armSegPts[2][1], armSegPts[2][2] = ex + nx1 * wElbow, ey + ny1 * wElbow
    armSegPts[3][1], armSegPts[3][2] = ex + nx1 * (wElbow * 0.14), ey + ny1 * (wElbow * 0.14)
    armSegPts[4][1], armSegPts[4][2] = sx + nx1 * (wBicep * 0.14), sy + ny1 * (wBicep * 0.14)
    vg.fillPolygon(armSegPts)

    vg.setFillColor(skinMidSh)
    armSegPts[1][1], armSegPts[1][2] = sx - nx1 * (wBicep * 0.45), sy - ny1 * (wBicep * 0.45)
    armSegPts[2][1], armSegPts[2][2] = ex - nx1 * (wElbow * 0.45), ey - ny1 * (wElbow * 0.45)
    armSegPts[3][1], armSegPts[3][2] = ex - nx1 * wElbow, ey - ny1 * wElbow
    armSegPts[4][1], armSegPts[4][2] = sx - nx1 * wBicep, sy - ny1 * wBicep
    vg.fillPolygon(armSegPts)
  end

  -- Berserk glowing vein / rune mark along bicep
  if isBerserk and len1 > 0.5 then
    local pulse = 0.65 + 0.3 * math_sin(tFrame * 0.22)
    vg.setStrokeColor(1.0, 210 / 255, 145 / 255, pulse)
    vg.setLineWidth(0.70)
    vg.setLineCap("round")
    vg.beginPath()
    vg.moveTo(sx + ux1 * (len1 * 0.24), sy + uy1 * (len1 * 0.24))
    vg.lineTo(sx + ux1 * (len1 * 0.56) + nx1 * 0.42, sy + uy1 * (len1 * 0.56) + ny1 * 0.42)
    vg.lineTo(sx + ux1 * (len1 * 0.84), sy + uy1 * (len1 * 0.84))
    vg.stroke()
  end
end

-- Forearm pass (seamless elbow join + riveted Nordic bracer + optional fist).
local function drawBarbarianForearm(ex, ey, hx, hy, isFront, cols, isDetailed, deferFist)
  local skinFill = isFront and cols.skin or cols.skinShadow
  local skinHi = isFront and cols.skinHigh or cols.skin
  local skinSh = "#522510"

  local ux2, uy2, nx2, ny2, len2 = segLitNormal(ex, ey, hx, hy)
  local wElbow = isFront and 1.85 or 1.70
  local wWrist = isFront and 1.55 or 1.42
  local outline = 0.40

  -- Start outline slightly past elbow center so no dark seam cuts across the joint
  if len2 > 0.6 then
    vg.setFillColor(skinSh)
    fillOrientedSeg(ex + ux2 * 0.55, ey + uy2 * 0.55, hx, hy, wElbow + outline, wWrist + outline, nx2, ny2)
  end

  -- Seamless elbow & forearm fill
  vg.setFillColor(skinFill)
  vg.fillCircle(ex, ey, wElbow, 10)
  if len2 > 0.25 then
    fillOrientedSeg(ex, ey, hx, hy, wElbow, wWrist, nx2, ny2)
  end

  -- Fixed directional highlight
  if len2 > 0.25 then
    vg.setFillColor(skinHi)
    armSegPts[1][1], armSegPts[1][2] = ex + nx2 * wElbow, ey + ny2 * wElbow
    armSegPts[2][1], armSegPts[2][2] = hx + nx2 * wWrist, hy + ny2 * wWrist
    armSegPts[3][1], armSegPts[3][2] = hx + nx2 * (wWrist * 0.2), hy + ny2 * (wWrist * 0.2)
    armSegPts[4][1], armSegPts[4][2] = ex + nx2 * (wElbow * 0.2), ey + ny2 * (wElbow * 0.2)
    vg.fillPolygon(armSegPts)
  end

  -- Nordic riveted leather & iron bracer (26%..82% of forearm)
  if len2 > 0.8 then
    local bx0, by0 = ex + ux2 * (len2 * 0.26), ey + uy2 * (len2 * 0.26)
    local bx1, by1 = ex + ux2 * (len2 * 0.82), ey + uy2 * (len2 * 0.82)
    vg.setFillColor("#0f0906")
    fillOrientedSeg(bx0, by0, bx1, by1, 2.28, 2.18, nx2, ny2)
    vg.setFillColor(cols.leatherDark)
    fillOrientedSeg(bx0, by0, bx1, by1, 1.98, 1.88, nx2, ny2)
    vg.setFillColor(cols.leatherLight)
    armSegPts[1][1], armSegPts[1][2] = bx0 + nx2 * 1.92, by0 + ny2 * 1.92
    armSegPts[2][1], armSegPts[2][2] = bx1 + nx2 * 1.82, by1 + ny2 * 1.82
    armSegPts[3][1], armSegPts[3][2] = bx1 + nx2 * 0.45, by1 + ny2 * 0.45
    armSegPts[4][1], armSegPts[4][2] = bx0 + nx2 * 0.45, by0 + ny2 * 0.45
    vg.fillPolygon(armSegPts)

    local px0, py0 = ex + ux2 * (len2 * 0.36), ey + uy2 * (len2 * 0.36)
    local px1, py1 = ex + ux2 * (len2 * 0.72), ey + uy2 * (len2 * 0.72)
    vg.setFillColor(cols.iron)
    fillOrientedSeg(px0, py0, px1, py1, 1.12, 1.06, nx2, ny2)
    vg.setFillColor(cols.axeSteelLight)
    armSegPts[1][1], armSegPts[1][2] = px0 + nx2 * 1.08, py0 + ny2 * 1.08
    armSegPts[2][1], armSegPts[2][2] = px1 + nx2 * 1.02, py1 + ny2 * 1.02
    armSegPts[3][1], armSegPts[3][2] = px1 + nx2 * 0.12, py1 + ny2 * 0.12
    armSegPts[4][1], armSegPts[4][2] = px0 + nx2 * 0.12, py0 + ny2 * 0.12
    vg.fillPolygon(armSegPts)

    vg.setFillColor(cols.brass)
    vg.fillCircle(px0 + (px1 - px0) * 0.22, py0 + (py1 - py0) * 0.22, 0.38, 6)
    vg.fillCircle(px1 - (px1 - px0) * 0.22, py1 - (py1 - py0) * 0.22, 0.38, 6)
  end

  if not deferFist then
    drawBarbarianFist(hx, hy, ux2, uy2, isFront, cols, isDetailed)
  end
  return ux2, uy2
end

-- Right wolf-fur shoulder mantle draping strictly over +X deltoid (starts at x=7.6, clear of beard max x=7.4)
local function drawRightFurShoulderCap(bob, hideMaterial, furHigh, furLight)
  vg.setFillGradient(hideMaterial)
  vg.beginPath()
  vg.moveTo(7.6, -7.8 + bob)
  vg.lineTo(9.2, -8.6 + bob)
  vg.lineTo(12.6, -6.2 + bob)
  vg.lineTo(13.3, -3.4 + bob)
  vg.lineTo(11.9, -2.0 + bob)
  vg.lineTo(10.3, -3.1 + bob)
  vg.lineTo(8.7, -2.5 + bob)
  vg.lineTo(7.6, -4.1 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#211612")
  vg.setLineWidth(0.55)
  vg.stroke()

  vg.setFillColor(furHigh)
  vg.beginPath()
  vg.moveTo(7.8, -7.4 + bob)
  vg.lineTo(9.2, -8.0 + bob)
  vg.lineTo(11.8, -6.0 + bob)
  vg.lineTo(12.2, -3.8 + bob)
  vg.lineTo(10.6, -4.7 + bob)
  vg.lineTo(8.8, -4.0 + bob)
  vg.lineTo(7.8, -5.4 + bob)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(furLight)
  vg.setLineWidth(0.42)
  vg.beginPath()
  vg.moveTo(8.6, -6.4 + bob); vg.lineTo(9.2, -3.8 + bob)
  vg.moveTo(10.2, -6.2 + bob); vg.lineTo(11.0, -3.4 + bob)
  vg.moveTo(11.6, -5.6 + bob); vg.lineTo(12.4, -3.3 + bob)
  vg.stroke()
end

-- Golden-ivory throw smear arc behind the swinging Skeggöx cutting edge (zero allocations)
local function drawThrowSmear(rHandX, rHandY, currentAxeAng, progress, isEvolved, isBerserk)
  if progress < 0.48 or progress > 0.66 then return end
  local intensity = math_sin(clamp((progress - 0.48) / 0.18, 0, 1) * math_pi)
  if intensity <= 0.04 then return end
  local segs = 8
  local span = 1.65 * clamp((progress - 0.46) / 0.12, 0.35, 1.0)
  local outerR = 23.0
  local bandW = 9.5
  local coreW = 2.6

  local rOut, gOut, bOut = isBerserk and 231/255 or 241/255, isBerserk and 88/255 or 196/255, isBerserk and 64/255 or 92/255
  if isEvolved then rOut, gOut, bOut = 243/255, 130/255, 24/255 end

  local leadA = currentAxeAng - math_pi * 0.5
  for s = 0, segs - 1 do
    local f0 = s / segs
    local f1 = (s + 1) / segs
    local a0 = leadA - span * (1 - f0)
    local a1 = leadA - span * (1 - f1)
    local c0, s0 = math_cos(a0), math_sin(a0)
    local c1, s1 = math_cos(a1), math_sin(a1)
    local w0 = bandW * (f0 ^ 0.85)
    local w1 = bandW * (f1 ^ 0.85)
    local segA = intensity * 0.62 * (f1 ^ 1.35)

    throwSmearQuad[1][1], throwSmearQuad[1][2] = rHandX + c0 * outerR, rHandY + s0 * outerR
    throwSmearQuad[2][1], throwSmearQuad[2][2] = rHandX + c1 * outerR, rHandY + s1 * outerR
    throwSmearQuad[3][1], throwSmearQuad[3][2] = rHandX + c1 * (outerR - w1), rHandY + s1 * (outerR - w1)
    throwSmearQuad[4][1], throwSmearQuad[4][2] = rHandX + c0 * (outerR - w0), rHandY + s0 * (outerR - w0)
    vg.setFillColor(rOut, gOut, bOut, segA)
    vg.fillPolygon(throwSmearQuad)

    local cw0 = coreW * (f0 ^ 0.75)
    local cw1 = coreW * (f1 ^ 0.75)
    throwSmearQuad[3][1], throwSmearQuad[3][2] = rHandX + c1 * (outerR - cw1), rHandY + s1 * (outerR - cw1)
    throwSmearQuad[4][1], throwSmearQuad[4][2] = rHandX + c0 * (outerR - cw0), rHandY + s0 * (outerR - cw0)
    vg.setFillColor(1.0, 248 / 255, 220 / 255, math_min(0.95, segA * 1.35))
    vg.fillPolygon(throwSmearQuad)
  end
end

-- Unified pose evaluator covering Idle, Walk, 5-beat Cinematic Draw/Throw, Orbit Guard, and 3-phase Ancestral Roar.
local function evalKragdorPose(opts, isMoving, walkCycle, tFrame, isBerserk, berserkTimer, out)
  out = out or poseOut
  local throwP = opts.axeThrowProgress
  local isOrbiting = opts.isAxeOrbiting == true
  local axeAngle = opts.axeAngle or 0

  -- Base natural grounded warrior stance (elbows clearly outward, zero "chicken wing")
  local bodyShiftX = 0
  local bodyShiftY = 0
  local bodyTilt = isMoving and 0.06 or 0
  local headTilt = 0
  local stanceSpread = 0
  local roarMouth = 0
  local roarLift = 0

  local lhx = -10.8
  local lhy = 5.0 + math_sin(tFrame * 0.05) * 0.35
  local rhx = 10.8
  local rhy = 5.0 + math_sin(tFrame * 0.05 + 0.6) * 0.35
  local lpx, lpy = -20.0, 3.0
  local rpx, rpy = 20.0, 3.0

  local holdAxeInHand = false
  local heldAxeAngle = HOLSTER_ANGLE
  local heldAxeScale = HOLSTER_SCALE
  local heldAxeGripY = 9.5
  local showGlint = 0
  local activeThrowP = -1

  -- Heavy walking gait
  if isMoving and not (throwP ~= nil and throwP >= 0) then
    local sw = math_sin(walkCycle)
    lhx = -10.8 + sw * 1.8
    lhy = 4.8 - math_abs(sw) * 1.2
    rhx = 10.8 - sw * 1.8
    rhy = 4.8 - math_abs(sw) * 1.2
    stanceSpread = math_abs(sw) * 0.4
  end

  -- 5-beat cinematic draw & throw choreography (0..1, total ~0.97s at 60Hz):
  -- Beat 1 (0.00..0.22): Reach to dorsal holster (holster stays visible!)
  -- Beat 2 (0.22..0.48): Heavy draw & high overhead windup (exact pixel match at p=0.22!)
  -- Beat 3 (0.48..0.64): Explosive forward whip, smear arc, release at p=0.60
  -- Beat 4 (0.64..1.00): Weighty follow-through & settle into combat guard
  if throwP ~= nil and throwP >= 0 then
    local p = clamp(throwP, 0, 1)
    activeThrowP = p
    if p < 0.22 then
      local u = p / 0.22
      local e = 0.5 - 0.5 * math_cos(u * math_pi)
      bodyShiftX = -0.9 * e
      bodyShiftY = 0.6 * e
      bodyTilt = -0.08 * e
      headTilt = 0.04 * e
      stanceSpread = 0.45 * e
      -- Right arm rises naturally toward the dorsal holster grip at (+1.0, -0.3)
      rhx = 10.8 + (1.0 - 10.8) * e
      rhy = 5.0 + (-0.3 - 5.0) * e
      rpx = 20.0 + (16.0 - 20.0) * e
      rpy = 3.0 + (-6.0 - 3.0) * e
      lhx = -10.8 + (-13.0 - (-10.8)) * e
      lhy = 5.0 + (2.8 - 5.0) * e
      lpx, lpy = -20.0, 2.5
      holdAxeInHand = false
    elseif p < 0.48 then
      local u = (p - 0.22) / 0.26
      local e = 1 - (1 - u) ^ 2.1
      local arcLift = math_sin(u * math_pi) * 2.2
      bodyShiftX = -0.9 + (-2.0 - (-0.9)) * e
      bodyShiftY = 0.6 + (-0.4 - 0.6) * e
      bodyTilt = -0.08 + (-0.15 - (-0.08)) * e
      headTilt = 0.04 + (0.06 - 0.04) * e
      stanceSpread = 0.45 + (0.75 - 0.45) * e
      rhx = 1.0 + (13.2 - 1.0) * e
      rhy = -0.3 + (-6.2 - (-0.3)) * e - arcLift
      rpx = 16.0 + (22.0 - 16.0) * e
      rpy = -6.0 + (1.0 - (-6.0)) * e
      lhx = -13.0 + (-14.2 - (-13.0)) * e
      lhy = 2.8 + (-1.2 - 2.8) * e
      lpx, lpy = -22.0, 2.0
      holdAxeInHand = true
      -- Continuous clockwise sweep up and outside right shoulder (face/horns 100% clear!)
      heldAxeAngle = HOLSTER_ANGLE + (0.92 - HOLSTER_ANGLE) * e
      heldAxeScale = HOLSTER_SCALE + (0.90 - HOLSTER_SCALE) * e
      heldAxeGripY = 9.5 + (14.5 - 9.5) * e
      if p >= 0.38 then
        showGlint = math_sin(clamp((p - 0.38) / 0.14, 0, 1) * math_pi)
      end
    elseif p < 0.64 then
      local u = (p - 0.48) / 0.16
      local e = u ^ 1.75
      bodyShiftX = -2.0 + (2.4 - (-2.0)) * e
      bodyShiftY = -0.4 + (0.9 - (-0.4)) * e
      bodyTilt = -0.15 + (0.20 - (-0.15)) * e
      headTilt = 0.06 + (-0.08 - 0.06) * e
      stanceSpread = 0.75 + (1.35 - 0.75) * e
      rhx = 13.2 + (15.2 - 13.2) * e
      rhy = -6.2 + (-1.6 - (-6.2)) * e
      rpx = 22.0 + (16.0 - 22.0) * e
      rpy = 1.0 + (9.0 - 1.0) * e
      lhx = -14.2 + (-13.2 - (-14.2)) * e
      lhy = -1.2 + (4.2 - (-1.2)) * e
      lpx, lpy = -22.0, 3.0
      holdAxeInHand = (p < RELEASE_P)
      local releaseU = clamp((p - 0.48) / (RELEASE_P - 0.48), 0, 1)
      heldAxeAngle = 0.92 + (1.57 - 0.92) * (releaseU ^ 1.5)
      heldAxeScale = 0.90 + (0.92 - 0.90) * releaseU
      heldAxeGripY = 14.5
      if p <= 0.52 then
        showGlint = math_sin(clamp((p - 0.38) / 0.14, 0, 1) * math_pi)
      end
    else
      local u = (p - 0.64) / 0.36
      local e = 0.5 - 0.5 * math_cos(u * math_pi)
      bodyShiftX = 2.4 * (1 - e)
      bodyShiftY = 0.9 * (1 - e) + 0.3 * e
      bodyTilt = 0.20 * (1 - e) + 0.04 * e
      headTilt = -0.08 * (1 - e)
      stanceSpread = 1.35 + (0.85 - 1.35) * e
      rhx = 15.2 + (12.4 - 15.2) * e
      rhy = -1.6 + (3.6 - (-1.6)) * e
      rpx = 16.0 + (22.0 - 16.0) * e
      rpy = 9.0 + (2.0 - 9.0) * e
      lhx = -13.2 + (-11.8 - (-13.2)) * e
      lhy = 4.2 + (3.9 - 4.2) * e
      lpx, lpy = -22.0, 2.0
      holdAxeInHand = false
    end
  elseif isOrbiting then
    -- Grounded athletic combat guard with subtle heavy breathing synced to orbit
    local ca = math_cos(axeAngle)
    local sa = math_sin(axeAngle)
    stanceSpread = math_max(stanceSpread, 0.85)
    bodyShiftX = ca * 0.40
    bodyShiftY = 0.3
    bodyTilt = 0.03 + sa * 0.025
    lhx = -11.8 - ca * 0.38
    lhy = 3.9 - sa * 0.32
    rhx = 12.4 + ca * 0.38
    rhy = 3.6 + sa * 0.32
    lpx, lpy = -22.0, 2.0
    rpx, rpy = 22.0, 2.0
  end

  -- 3-phase Ancestral Roar choreography (both arms 100% visible with outward flexed elbows!)
  if isBerserk and berserkTimer and berserkTimer > 0 then
    local age = kragdorUlt.CFG.duration - berserkTimer
    local poseDur = kragdorUlt.CFG.poseDuration or 36
    if age >= 0 and age < poseDur then
      local p = age / poseDur
      if p < 0.20 then
        -- Phase 1: Breath / crouch coil (elbows flare out, fists pull tight toward chest)
        local u = p / 0.20
        local e = 1 - (1 - u) ^ 2
        bodyShiftY = 1.4 * e
        bodyTilt = 0.07 * e
        headTilt = 0.08 * e
        stanceSpread = math_max(stanceSpread, 0.8 * e)
        lhx = -10.8 + (-8.4 - (-10.8)) * e
        lhy = 5.0 + (2.6 - 5.0) * e
        lpx, lpy = -20.0, 4.0
        rhx = 10.8 + (8.4 - 10.8) * e
        rhy = 5.0 + (2.6 - 5.0) * e
        rpx, rpy = 20.0, 4.0
        roarMouth = 0.25 * e
        roarLift = 0
      elseif p < 0.72 then
        -- Phase 2: Symmetrical double-arm Berserker war roar (both fists wide & 100% visible!)
        local u = (p - 0.20) / 0.52
        local e = math_min(1, u / 0.22)
        local tremor = math_sin(tFrame * 0.9) * 0.28
        bodyShiftY = 1.4 + (-0.8 - 1.4) * e
        bodyTilt = 0.07 + (-0.12 - 0.07) * e
        headTilt = 0.08 + (-0.13 - 0.08) * e
        stanceSpread = math_max(stanceSpread, 1.25)
        lhx = -8.4 + (-14.8 - (-8.4)) * e + tremor
        lhy = 2.6 + (-9.4 - 2.6) * e
        lpx, lpy = -24.0, 1.0
        rhx = 8.4 + (14.8 - 8.4) * e - tremor
        rhy = 2.6 + (-9.4 - 2.6) * e
        rpx, rpy = 24.0, 1.0
        roarMouth = 1.0
        roarLift = e
      else
        -- Phase 3: Drop smoothly into aggressive frenzy guard
        local u = (p - 0.72) / 0.28
        local e = 0.5 - 0.5 * math_cos(u * math_pi)
        bodyShiftY = -0.8 * (1 - e) + 0.6 * e
        bodyTilt = -0.12 * (1 - e) + 0.05 * e
        headTilt = -0.13 * (1 - e)
        stanceSpread = math_max(stanceSpread, 1.1)
        lhx = -14.8 + (-12.2 - (-14.8)) * e
        lhy = -9.4 + (2.8 - (-9.4)) * e
        lpx, lpy = -24.0 + (2.0 * e), 1.0 + (1.0 * e)
        rhx = 14.8 + (12.4 - 14.8) * e
        rhy = -9.4 + (2.8 - (-9.4)) * e
        rpx, rpy = 24.0 - (2.0 * e), 1.0 + (1.0 * e)
        roarMouth = 1.0 - e
        roarLift = 1.0 - e
      end
    else
      -- Sustained Berserk frenzy guard while berserkTimer > 0
      local pulse = math_sin(tFrame * 0.14) * 0.40
      bodyShiftY = 0.5 + pulse * 0.22
      bodyTilt = 0.05
      stanceSpread = math_max(stanceSpread, 1.05)
      lhx = -12.2 + pulse * 0.35
      lhy = 2.8 - math_abs(pulse) * 0.35
      lpx, lpy = -22.0, 2.0
      rhx = 12.4 - pulse * 0.35
      rhy = 2.8 - math_abs(pulse) * 0.35
      rpx, rpy = 22.0, 2.0
      roarMouth = 0.0
      roarLift = 0.0
    end
  end

  out.bodyShiftX = bodyShiftX
  out.bodyShiftY = bodyShiftY
  out.bodyTilt = bodyTilt
  out.headTilt = headTilt
  out.stanceSpread = stanceSpread
  out.roarMouth = roarMouth
  out.roarLift = roarLift
  out.lhx = lhx
  out.lhy = lhy
  out.lpx = lpx
  out.lpy = lpy
  out.rhx = rhx
  out.rhy = rhy
  out.rpx = rpx
  out.rpy = rpy
  out.holdAxeInHand = holdAxeInHand
  out.heldAxeAngle = heldAxeAngle
  out.heldAxeScale = heldAxeScale
  out.heldAxeGripY = heldAxeGripY
  out.showGlint = showGlint
  out.activeThrowP = activeThrowP
  return out
end

local function drawSkullPauldron(bob, roarLift, leatherDark, boneDark, boneCol, boneLight, isDetailed)
  vg.push()
  if roarLift > 0.01 then
    vg.translate(-10.6, -4.5 + bob)
    vg.rotate(-0.22 * roarLift)
    vg.translate(10.6, 4.5 - bob)
  end
  vg.setFillColor(leatherDark)
  vg.fillPolygon({ { -10.4, -7.2 + bob }, { -14.8, -5.6 + bob }, { -14.2, 0.2 + bob }, { -8.8, -1.6 + bob } })
  -- Curved fang emerging outward from skull
  vg.setFillGradient(mat.skinGradient(-19.0, -8.5 + bob, 7.2, 5.2, boneDark, boneCol, boneLight))
  vg.beginPath()
  vg.moveTo(-13.8, -3.6 + bob)
  vg.quadraticCurveTo(-17.8, -5.2 + bob, -18.8, -8.4 + bob)
  vg.quadraticCurveTo(-14.6, -7.2 + bob, -12.0, -6.2 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(boneDark)
  vg.setLineWidth(0.65)
  vg.stroke()
  -- Curved ivory sheen along fang
  vg.setStrokeColor("#fffaf0")
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.moveTo(-14.6, -4.7 + bob)
  vg.quadraticCurveTo(-16.8, -6.0 + bob, -18.0, -7.8 + bob)
  vg.stroke()

  -- Sculpted skull dome
  vg.setFillGradient(mat.skinGradient(-15.5, -7.2 + bob, 7.6, 7.6, boneDark, boneCol, boneLight))
  vg.beginPath()
  vg.moveTo(-10.8, -7.2 + bob)
  vg.quadraticCurveTo(-15.8, -6.4 + bob, -15.6, -2.0 + bob)
  vg.lineTo(-14.2, 0.4 + bob)
  vg.lineTo(-9.2, -1.2 + bob)
  vg.lineTo(-9.8, -4.6 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(boneDark)
  vg.setLineWidth(0.65)
  vg.stroke()
  -- Supraorbital ridge & hollow dark eye socket
  vg.setFillColor("#15100c")
  vg.fillEllipse(-12.6, -3.4 + bob, 1.55, 1.25, -0.25, 10)
  vg.setFillColor("#0d0907")
  vg.fillCircle(-14.3, -1.5 + bob, 0.65, 8)
  if isDetailed then
    mat.skinLine({ { -12.4, -6.2 + bob }, { -11.5, -5.0 + bob }, { -12.2, -4.5 + bob } }, boneDark, 0.35)
    mat.skinLine({ { -13.6, -1.8 + bob }, { -12.7, -0.8 + bob } }, boneDark, 0.32)
  end
  vg.pop()
end

function M.draw(charDef, state, opts)
  opts = opts or {}
  state = state or {}
  local bob = opts.bob or 0
  local legSwing = opts.legSwing or 0
  local capeWave = opts.capeWave or 0
  local tFrame = opts.tFrame or 0
  local isMoving = opts.isMoving or false
  local walkCycle = opts.walkCycle or 0
  local scale = opts.scale or 1
  local isBerserk = opts.isBerserk or false
  local berserkTimer = opts.berserkTimer or 0

  local pose = evalKragdorPose(opts, isMoving, walkCycle, tFrame, isBerserk, berserkTimer, poseOut)
  local bodyShiftX = pose.bodyShiftX
  local bodyShiftY = pose.bodyShiftY
  local bodyTilt = pose.bodyTilt
  local headTilt = pose.headTilt
  local stanceSpread = pose.stanceSpread
  local roarMouth = pose.roarMouth
  local useUpperTransform = (bodyShiftX ~= 0 or bodyShiftY ~= 0 or bodyTilt ~= 0)

  bob = bob + roarMouth * 0.8
  capeWave = capeWave + roarMouth * 3.2 + (bodyTilt * -14)

  local cCol = (charDef and charDef.color) or {}
  local skinCol = cCol.skin or "#c67846"
  local skinShadow = cCol.skinShadow or "#8e4823"
  local skinHigh = cCol.skinHighlight or "#e0955f"
  local scarCol = cCol.scar or "#a6452e"
  local runeCol = isBerserk and "#ffe5ae" or "#b58652"
  local runeGlow = isBerserk and (cCol.tattooGlow or "#ff7675") or "rgba(243, 156, 18, 0.45)"
  local hairCol = cCol.hair or "#d35400"
  local hairDark = cCol.hairDark or "#962d1d"
  local hairHigh = cCol.hairHighlight or "#e67e22"
  local capeCol = cCol.cape or "#7f1d1d"
  local capeInner = cCol.capeInner or "#1e110c"
  local furBase = cCol.furBase or "#36211a"
  local furHigh = cCol.furHighlight or "#5d3a2d"
  local furLight = "#8f7560"
  local boneCol = cCol.bone or "#e2d7c5"
  local boneLight = cCol.boneLight or "#f5eee1"
  local boneDark = cCol.boneDark or "#9c8e7a"
  local hornTip = cCol.hornTip or "#2b221a"
  local leatherDark = cCol.leatherDark or "#1a120e"
  local leatherMid = cCol.armor or "#2c1e18"
  local leatherLight = cCol.leatherLight or "#5a3a2a"
  local axeSteelLight = cCol.axeSteelLight or "#b2bec3"
  local ironCol = cCol.iron or "#47535e"
  local ironDark = "#222930"
  local brassCol = cCol.brass or "#d4a04a"
  local brassLight = "#f5d796"
  local isDetailed = scale >= 1.5
  local isEvolvedAxe = state.evolvedAxe == true
  local runePulse = isBerserk and (0.65 + 0.35 * math_sin(tFrame * 0.24)) or (0.5 + 0.2 * math_sin(tFrame * 0.08))

  local armCols = armColsScratch
  armCols.skin = skinCol
  armCols.skinShadow = skinShadow
  armCols.skinHigh = skinHigh
  armCols.leatherDark = leatherDark
  armCols.leatherLight = leatherLight
  armCols.iron = ironCol
  armCols.axeSteelLight = axeSteelLight
  armCols.brass = brassCol

  local hideMaterial = mat.skinGradient(-14, bob, 24, 13, "#1c1514", furBase, "#7d6452")

  if isBerserk then
    kragdorUlt.drawFury(berserkTimer, tFrame, bob, state.effectHeadroom)
  end

  -- 1. Heavy beast hide cape (inside upper transform so it whips with torso lean/roar)
  if useUpperTransform then
    vg.push()
    vg.translate(bodyShiftX, 6 + bodyShiftY)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end

  vg.setFillColor(capeInner)
  vg.beginPath()
  vg.moveTo(-6, -1 + bob)
  vg.lineTo(-16.5 - math_abs(capeWave * 1.2), 16.5 + bob)
  vg.lineTo(-8.5 - math_abs(capeWave * 0.7), 18.2 + bob)
  vg.lineTo(-1, 16.2 + bob)
  vg.lineTo(4, -1 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillGradient(mat.skinGradient(-16, bob, 19, 16, capeInner, capeCol, "#9b4d47"))
  vg.beginPath()
  vg.moveTo(-6, -2 + bob)
  vg.lineTo(-15.5 - math_abs(capeWave * 1.1), 14.5 + bob)
  vg.lineTo(-11.2 - math_abs(capeWave * 0.8), 11.8 + bob)
  vg.lineTo(-13.2 - math_abs(capeWave * 1.0), 17.5 + bob)
  vg.lineTo(-7.2 - math_abs(capeWave * 0.6), 15.2 + bob)
  vg.lineTo(-9.0 - math_abs(capeWave * 0.7), 18.0 + bob)
  vg.lineTo(-2, 16.0 + bob)
  vg.lineTo(4, -2 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#3b0e0e")
  vg.setLineWidth(1.0)
  vg.stroke()

  vg.setStrokeColor(isBerserk and "rgba(255, 118, 117, 0.78)" or "rgba(231, 76, 60, 0.34)")
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(-15.5 - math_abs(capeWave * 1.1), 13.8 + bob)
  vg.lineTo(-13.2 - math_abs(capeWave * 1.0), 17.5 + bob)
  vg.lineTo(-9.0 - math_abs(capeWave * 0.7), 18.0 + bob)
  vg.stroke()

  -- Subtle organic fur trim along bottom cape edge
  vg.setFillGradient(hideMaterial)
  vg.beginPath()
  vg.moveTo(-14.5 - math_abs(capeWave * 1.0), 11.2 + bob)
  vg.lineTo(-15.2 - math_abs(capeWave * 1.1), 14.4 + bob)
  vg.quadraticCurveTo(-11.5 - math_abs(capeWave * 0.8), 13.0 + bob, -8.8 - math_abs(capeWave * 0.7), 15.2 + bob)
  vg.quadraticCurveTo(-5.5 - math_abs(capeWave * 0.3), 13.8 + bob, -2.5, 15.2 + bob)
  vg.lineTo(-2.5, 12.2 + bob)
  vg.closePath()
  vg.fill()

  -- 2. Dorsal holstered Skeggöx axe (hidden while orbiting OR held in hand during throw windup)
  local showBackAxe
  if state.showDorsalAxe ~= nil then
    showBackAxe = state.showDorsalAxe
  else
    showBackAxe = not (state.isAxeOrbiting or opts.isAxeOrbiting)
  end
  if pose.holdAxeInHand then
    showBackAxe = false
  end
  if showBackAxe then
    local holsterSway = isMoving and (legSwing * 0.012) or (math_sin(tFrame * 0.05) * 0.008)
    axeOptsScratch.isEvolved = isEvolvedAxe
    axeOptsScratch.isBerserk = isBerserk
    axeOptsScratch.isDetailed = isDetailed
    axeOptsScratch.runePulse = runePulse
    vg.push()
    vg.translate(HOLSTER_X, HOLSTER_Y + bob)
    vg.rotate(HOLSTER_ANGLE + holsterSway)
    vg.scale(HOLSTER_SCALE, HOLSTER_SCALE)
    kragdorAxe.draw(cCol, axeOptsScratch)
    vg.pop()
  end

  if useUpperTransform then
    vg.pop()
  end

  -- 3. Tapered athletic legs, leather cross-wraps, Nordic fur boots (soleY = 16.5 exact!)
  local legLeftX = -8.4 - legSwing * 0.45 - stanceSpread * 1.05
  local legRightX = 2.4 + legSwing * 0.45 + stanceSpread * 1.25

  for idx, lx in ipairs({ legLeftX, legRightX }) do
    local isRight = (idx == 2)
    local shinTopW = 6.0
    local shinBotW = 4.9

    -- Tapered muscular leg wrapped in leather leggings
    vg.setFillGradient(mat.skinGradient(lx, 6.2 + bob, shinTopW, 6.5, leatherDark, leatherMid, leatherLight))
    vg.beginPath()
    vg.moveTo(lx, 6.2 + bob)
    vg.lineTo(lx + shinTopW, 6.2 + bob)
    vg.lineTo(lx + shinTopW - 0.4, 12.2 + bob)
    vg.lineTo(lx + 0.4, 12.2 + bob)
    vg.closePath()
    vg.fill()

    -- Crossed leather leg bindings
    vg.setStrokeColor("#8a572c")
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(lx + 0.4, 7.6 + bob); vg.lineTo(lx + shinTopW - 0.5, 9.8 + bob)
    vg.moveTo(lx + shinTopW - 0.5, 7.6 + bob); vg.lineTo(lx + 0.4, 9.8 + bob)
    vg.moveTo(lx + 0.5, 9.8 + bob); vg.lineTo(lx + shinTopW - 0.6, 11.6 + bob)
    vg.moveTo(lx + shinTopW - 0.6, 9.8 + bob); vg.lineTo(lx + 0.5, 11.6 + bob)
    vg.stroke()

    -- Heavy Viking bear-fur boot cuff (y = 11.0 .. 12.8)
    vg.setFillColor(furBase)
    vg.beginPath()
    vg.moveTo(lx - 0.7, 11.0 + bob)
    vg.lineTo(lx + shinTopW + 0.5, 11.0 + bob)
    vg.lineTo(lx + shinTopW + 0.2, 12.9 + bob)
    vg.lineTo(lx + shinTopW * 0.62, 12.4 + bob)
    vg.lineTo(lx + shinTopW * 0.32, 13.0 + bob)
    vg.lineTo(lx - 0.4, 12.5 + bob)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor(furLight)
    vg.setLineWidth(0.45)
    vg.beginPath()
    vg.moveTo(lx + 0.3, 11.4 + bob); vg.lineTo(lx + 0.6, 12.4 + bob)
    vg.moveTo(lx + 2.6, 11.4 + bob); vg.lineTo(lx + 2.5, 12.4 + bob)
    vg.moveTo(lx + 4.6, 11.4 + bob); vg.lineTo(lx + 4.8, 12.3 + bob)
    vg.stroke()

    -- Sculpted boot body (soleY = 16.5 exact!)
    local toeDir = isRight and 1 or -0.3
    vg.setFillGradient(mat.skinGradient(lx - 0.8, 12.5 + bob, 7.6, 4.0, "#100c0a", "#261b15", leatherLight))
    vg.beginPath()
    vg.moveTo(lx - 0.2, 12.5 + bob)
    vg.lineTo(lx + shinBotW + 0.7, 12.5 + bob)
    vg.lineTo(lx + shinBotW + 1.5 + (isRight and 0.6 or 0), 15.1 + bob)
    vg.lineTo(lx + shinBotW + 1.6 + (isRight and 0.6 or 0), 16.5 + bob)
    vg.lineTo(lx - 0.8 + toeDir * 0.3, 16.5 + bob)
    vg.lineTo(lx - 0.8, 14.8 + bob)
    vg.closePath()
    vg.fill()

    -- Beveled iron toe/shin plate with thin specular sheen (no white square!)
    vg.setFillGradient(mat.skinGradient(lx + 0.4, 14.0 + bob, 5.4, 2.0, ironDark, ironCol, axeSteelLight))
    vg.beginPath()
    vg.moveTo(lx + 0.4, 14.2 + bob)
    vg.lineTo(lx + shinBotW + 0.5, 14.2 + bob)
    vg.lineTo(lx + shinBotW + 1.2 + (isRight and 0.5 or 0), 15.6 + bob)
    vg.lineTo(lx + 0.2, 15.6 + bob)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("#dce6ed")
    vg.setLineWidth(0.45)
    vg.beginPath()
    vg.moveTo(lx + 0.8, 14.4 + bob); vg.lineTo(lx + shinBotW + 0.2, 14.4 + bob)
    vg.stroke()

    if isDetailed then
      vg.setFillColor(brassCol)
      vg.fillCircle(lx + 1.0, 14.9 + bob, 0.32, 6)
      vg.fillCircle(lx + shinBotW - 0.1, 14.9 + bob, 0.32, 6)
    end
  end

  -- Upper body transform wrapper
  if useUpperTransform then
    vg.push()
    vg.translate(bodyShiftX, 6 + bodyShiftY)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end

  -- 4a. Flowing wild hair drawn behind torso, collar, skull pauldron & raised left arm
  if headTilt ~= 0 then
    vg.push()
    vg.translate(0, -6.5 + bob)
    vg.rotate(headTilt)
    vg.translate(0, 6.5 - bob)
  end
  local hairWave = isMoving and (math_sin(walkCycle) * 3.8) or (math_sin(tFrame * 0.08) * 1.8)
  vg.setFillColor(hairDark)
  vg.beginPath()
  vg.moveTo(-1.8, -12.6 + bob)
  vg.quadraticCurveTo(-9.2 - hairWave * 0.75, -13.4 + bob, -15.2 - math_abs(hairWave * 1.05), -6.2 + bob + hairWave * 0.55)
  vg.quadraticCurveTo(-8.2, -7.2 + bob, -4.0, -8.2 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(hairCol)
  vg.beginPath()
  vg.moveTo(-1.8, -12.1 + bob)
  vg.quadraticCurveTo(-8.2 - hairWave * 0.65, -12.5 + bob, -13.4 - math_abs(hairWave * 0.85), -5.6 + bob + hairWave * 0.45)
  vg.quadraticCurveTo(-7.2, -6.8 + bob, -3.5, -8.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(hairHigh)
  vg.setLineWidth(0.95)
  vg.beginPath()
  vg.moveTo(-3.4, -11.4 + bob)
  vg.quadraticCurveTo(-7.6 - hairWave * 0.5, -11.2 + bob, -11.0 - math_abs(hairWave * 0.55), -7.4 + bob + hairWave * 0.25)
  vg.stroke()
  if headTilt ~= 0 then
    vg.pop()
  end

  -- 4b. Nordic wolf-pelt tasset / war skirt hanging between thighs (y = 6.2..11.6)
  vg.setFillGradient(hideMaterial)
  vg.beginPath()
  vg.moveTo(-6.2, 6.2 + bob)
  vg.lineTo(6.2, 6.2 + bob)
  vg.lineTo(5.6, 10.6 + bob)
  vg.lineTo(2.8, 9.6 + bob)
  vg.lineTo(1.2, 11.4 + bob)
  vg.lineTo(-1.0, 10.0 + bob)
  vg.lineTo(-3.2, 11.5 + bob)
  vg.lineTo(-5.6, 10.0 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#211612")
  vg.setLineWidth(0.6)
  vg.stroke()
  -- Subtle vertical leather front strap & brass rivet
  vg.setFillColor(leatherDark)
  vg.fillRect(-1.2, 6.2 + bob, 2.4, 4.0)
  vg.setFillColor(brassCol)
  vg.fillCircle(0, 9.0 + bob, 0.48, 6)

  -- 5. Muscular V-Taper torso (arms drawn cleanly IN FRONT so both stay 100% visible & connected!)
  vg.setFillGradient(mat.skinGradient(-11.8, -5.2 + bob, 23.6, 11.8, skinShadow, skinCol, skinHigh))
  vg.beginPath()
  vg.moveTo(-11.8, -5.2 + bob)
  vg.lineTo(11.8, -5.2 + bob)
  vg.lineTo(7.0, 6.8 + bob)
  vg.lineTo(-7.0, 6.8 + bob)
  vg.closePath()
  vg.fill()

  -- Sculpted pectorals & linea alba shadow
  vg.setFillColor(skinShadow)
  vg.beginPath()
  vg.moveTo(-9.0, 0.4 + bob)
  vg.quadraticCurveTo(-4.8, 2.4 + bob, -0.6, 0.6 + bob)
  vg.lineTo(-0.6, 1.8 + bob)
  vg.quadraticCurveTo(-4.8, 3.4 + bob, -9.0, 1.4 + bob)
  vg.closePath()
  vg.fill()

  vg.beginPath()
  vg.moveTo(0.6, 0.6 + bob)
  vg.quadraticCurveTo(4.8, 2.4 + bob, 9.0, 0.4 + bob)
  vg.lineTo(9.0, 1.4 + bob)
  vg.quadraticCurveTo(4.8, 3.4 + bob, 0.6, 1.8 + bob)
  vg.closePath()
  vg.fill()

  vg.fillRect(-0.45, -3.6 + bob, 0.9, 8.2)
  -- Soft clavicle/upper chest highlight
  vg.setFillColor(skinHigh)
  vg.fillEllipse(-4.8, -3.3 + bob, 3.2, 0.9, -0.08, 10)
  vg.fillEllipse(4.8, -3.3 + bob, 3.2, 0.9, 0.08, 10)

  -- Diagonal chest war scar + sutures
  vg.setStrokeColor(scarCol)
  vg.setLineWidth(1.15)
  vg.setLineCap("round")
  vg.beginPath()
  vg.moveTo(-7.4, -3.6 + bob)
  vg.lineTo(-2.2, 1.8 + bob)
  vg.stroke()
  mat.skinLine({ { -6.3, -3.1 + bob }, { -5.3, -2.0 + bob } }, "#efe5d1", 0.55)
  mat.skinLine({ { -4.4, -1.1 + bob }, { -3.4, 0.0 + bob } }, "#efe5d1", 0.55)

  -- Runic tattoos across torso
  local runeW = isBerserk and 1.35 or 0.85
  mat.skinLine({ { -7.2, -2.0 + bob }, { -3.6, 0.1 + bob }, { -5.2, 3.1 + bob }, { -1.6, 4.9 + bob } }, runeCol, runeW)
  mat.skinLine({ { 1.4, -3.0 + bob }, { 5.2, -1.0 + bob }, { 3.4, 2.2 + bob } }, runeCol, runeW)
  if isBerserk then
    vg.setFillColor(runeGlow)
    vg.fillCircle(-3.6, 0.1 + bob, 1.9, 10)
    vg.fillCircle(4.4, -0.6 + bob, 1.7, 10)
    vg.setFillColor("#fff3cf")
    vg.fillCircle(-3.6, 0.1 + bob, 0.75, 8)
    vg.fillCircle(4.4, -0.6 + bob, 0.65, 8)
  end
  if isDetailed or isBerserk then
    local intensity = isBerserk and (0.65 + math_sin(tFrame * 0.14) * 0.25) or 0.50
    local ink = isBerserk and { 1, 215 / 255, 154 / 255, intensity } or "#835b3b"
    mat.skinLine({ { -7.2, -2.0 + bob }, { -8.2, -0.2 + bob }, { -6.4, 1.0 + bob } }, ink, 0.48)
    mat.skinLine({ { 5.2, -1.0 + bob }, { 7.4, -2.5 + bob }, { 7.8, -0.4 + bob } }, ink, 0.48)
  end

  -- Cross leather X-harness with stitched highlight
  mat.skinLine({ { -9.8, -4.4 + bob }, { 6.6, 6.2 + bob } }, leatherDark, 2.3)
  mat.skinLine({ { 9.8, -4.4 + bob }, { -6.6, 6.2 + bob } }, leatherDark, 2.3)
  mat.skinLine({ { -9.3, -4.7 + bob }, { 6.2, 5.8 + bob } }, leatherLight, 0.75)
  mat.skinLine({ { 9.3, -4.7 + bob }, { -6.2, 5.8 + bob } }, leatherLight, 0.60)

  -- Faceted amber bronze chest brooch (replaces flat yellow/white square!)
  vg.setFillColor(brassDark)
  vg.fillCircle(0, 1.1 + bob, 3.05, 16)
  vg.setFillColor(brassCol)
  vg.fillCircle(0, 1.1 + bob, 2.55, 16)
  vg.setStrokeColor(brassLight)
  vg.setLineWidth(0.55)
  vg.strokeCircle(0, 1.1 + bob, 2.55, 16)
  mat.skinGem(0, 1.1 + bob, 1.85, isBerserk and "#9e1c14" or "#a84300", isBerserk and "#fff3cf" or "#f9d66e", brassLight)

  -- War belt & forged iron buckle
  vg.setFillColor(leatherDark)
  vg.fillRect(-7.8, 4.6 + bob, 15.6, 3.0)
  vg.setFillColor(leatherMid)
  vg.fillRect(-7.3, 5.1 + bob, 14.6, 1.0)
  vg.setFillGradient(mat.skinGradient(-3.1, 4.0 + bob, 6.2, 4.2, ironDark, ironCol, axeSteelLight))
  vg.fillPolygon({
    { -3.1, 4.0 + bob }, { 3.1, 4.0 + bob },
    { 3.5, 6.1 + bob }, { 3.1, 8.2 + bob },
    { -3.1, 8.2 + bob }, { -3.5, 6.1 + bob }
  })
  vg.setStrokeColor(brassCol)
  vg.setLineWidth(0.55)
  vg.stroke()
  mat.skinGem(0, 6.1 + bob, 1.45, "#69402a", "#f0d394", brassCol)

  -- 7 & 8. Left arm & beast-skull pauldron (skull pauldron always drapes OVER the -X deltoid)
  drawBarbarianArm(-10.2, -3.2 + bob, pose.lhx, pose.lhy + bob, pose.lpx, pose.lpy + bob, false, armCols, isBerserk, isDetailed, tFrame, false)
  drawSkullPauldron(bob, pose.roarLift, leatherDark, boneDark, boneCol, boneLight, isDetailed)

  -- 9. Organic savage wolf-fur collar hugging trapezius & shoulders
  vg.setFillGradient(hideMaterial)
  vg.beginPath()
  vg.moveTo(-12.6, -6.0 + bob)
  vg.lineTo(-11.2, -3.2 + bob)
  vg.lineTo(-8.8, -4.2 + bob)
  vg.lineTo(-6.4, -2.2 + bob)
  vg.lineTo(-3.8, -3.8 + bob)
  vg.lineTo(0.0, -1.8 + bob)
  vg.lineTo(3.6, -3.7 + bob)
  vg.lineTo(6.4, -2.2 + bob)
  vg.lineTo(8.8, -4.2 + bob)
  vg.lineTo(12.0, -3.1 + bob)
  vg.lineTo(12.6, -5.8 + bob)
  vg.lineTo(9.0, -8.8 + bob)
  vg.quadraticCurveTo(0, -6.4 + bob, -9.2, -8.8 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#211612")
  vg.setLineWidth(0.55)
  vg.stroke()

  -- Layered lighter fur crest (organic asymmetry, no repeating metal-card tufts!)
  vg.setFillColor(furHigh)
  vg.beginPath()
  vg.moveTo(-10.6, -6.6 + bob)
  vg.lineTo(-8.2, -4.6 + bob)
  vg.lineTo(-6.0, -6.0 + bob)
  vg.lineTo(-3.2, -3.8 + bob)
  vg.lineTo(-0.4, -5.5 + bob)
  vg.lineTo(2.4, -3.6 + bob)
  vg.lineTo(5.6, -5.7 + bob)
  vg.lineTo(8.4, -4.3 + bob)
  vg.lineTo(10.6, -6.2 + bob)
  vg.lineTo(8.2, -8.0 + bob)
  vg.quadraticCurveTo(0, -5.8 + bob, -8.2, -8.0 + bob)
  vg.closePath()
  vg.fill()

  -- Fine directional fur strokes
  vg.setStrokeColor(furLight)
  vg.setLineWidth(0.42)
  vg.beginPath()
  vg.moveTo(-9.6, -6.4 + bob); vg.lineTo(-10.4, -4.0 + bob)
  vg.moveTo(-7.0, -6.2 + bob); vg.lineTo(-6.4, -3.4 + bob)
  vg.moveTo(-4.0, -6.0 + bob); vg.lineTo(-3.6, -3.6 + bob)
  vg.moveTo(4.0, -5.8 + bob); vg.lineTo(4.6, -3.4 + bob)
  vg.moveTo(7.2, -6.2 + bob); vg.lineTo(8.0, -3.8 + bob)
  vg.moveTo(9.4, -6.0 + bob); vg.lineTo(10.5, -3.9 + bob)
  vg.stroke()

  -- Twin small beast fangs tied at collar center
  vg.setFillColor(boneLight)
  vg.beginPath(); vg.moveTo(-4.2, -4.6 + bob); vg.lineTo(-2.8, -4.6 + bob); vg.lineTo(-3.5, -2.5 + bob); vg.closePath(); vg.fill()
  vg.beginPath(); vg.moveTo(2.8, -4.6 + bob); vg.lineTo(4.2, -4.6 + bob); vg.lineTo(3.5, -2.5 + bob); vg.closePath(); vg.fill()

  -- Head / Hair / Beard / Diadem / Horns transform group
  if headTilt ~= 0 then
    vg.push()
    vg.translate(0, -6.5 + bob)
    vg.rotate(headTilt)
    vg.translate(0, 6.5 - bob)
  end

  -- 10. Sculpted head, fierce eye & cold breath (wild hair moved behind torso/left arm above)
  vg.setFillGradient(mat.skinGradient(-5.5, -15.5 + bob, 12.2, 11.5, skinShadow, skinCol, skinHigh))
  vg.fillCircle(0.5, -9.5 + bob, 6.2, 24)

  -- Subtle curved temple shading (replaces blocky brown rectangle!)
  vg.setFillColor("rgba(110, 48, 22, 0.28)")
  vg.fillEllipse(-2.6, -11.4 + bob, 2.8, 1.3, -0.25, 10)

  if isBerserk then
    -- Incandescent fierce Berserk eye with flowing ember trail
    vg.setFillColor("#fff3cf")
    vg.beginPath()
    vg.moveTo(1.9, -10.3 + bob)
    vg.lineTo(5.5, -10.6 + bob)
    vg.lineTo(5.1, -8.9 + bob)
    vg.lineTo(2.3, -9.2 + bob)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("#ff3838")
    vg.setLineWidth(0.8)
    vg.stroke()

    local eyeSmoke = math_sin(tFrame * 0.30) * 1.4
    vg.setStrokeColor("rgba(255, 84, 70, 0.80)")
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(5.5, -9.8 + bob)
    vg.quadraticCurveTo(7.4, -11.4 + bob, 9.2 + eyeSmoke, -12.6 + bob)
    vg.stroke()
  else
    -- Expressive fierce Nordic eye (angled dark brow, glowing amber iris, crisp glint)
    vg.setFillColor("#1e140d")
    vg.fillEllipse(3.5, -9.7 + bob, 1.85, 1.28, -0.10, 12)
    vg.setFillColor("#f39c12")
    vg.fillCircle(3.75, -9.65 + bob, 0.92, 10)
    vg.setFillColor("#fff3c4")
    vg.fillCircle(4.0, -9.95 + bob, 0.38, 8)
  end

  -- Sculpted furrowed brow
  vg.setStrokeColor("#4a2410")
  vg.setLineWidth(1.45)
  vg.setLineCap("round")
  vg.beginPath()
  vg.moveTo(0.8, -11.7 + bob)
  vg.quadraticCurveTo(3.4, -11.2 + bob, 5.7, -10.4 + bob)
  vg.stroke()

  -- Subtle cold mountain breath puff
  local breathCycle = (tFrame * 0.08) % 1
  if breathCycle < 0.5 then
    local bProg = breathCycle * 2
    local alpha = (1 - bProg) * (isBerserk and 0.60 or 0.32)
    vg.setFillColor({ 245 / 255, 238 / 255, 225 / 255, alpha })
    vg.fillCircle(5.4 + bProg * 5.0, -5.6 + bob - bProg * 3.0, 0.9 + bProg * 2.0, 10)
  end

  -- 12. Organic braided red beard (slightly trimmer y=+5.0 so amber brooch & scar breathe)
  vg.setFillColor(hairDark)
  vg.beginPath()
  vg.moveTo(-2.4, -8.5 + bob)
  vg.lineTo(5.8, -8.5 + bob)
  vg.quadraticCurveTo(8.8, -3.5 + bob, 6.2, 0.6 + bob)
  vg.lineTo(1.5, 1.8 + bob)
  vg.quadraticCurveTo(-0.2, -3.5 + bob, -2.4, -8.5 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillGradient(mat.skinGradient(-1.5, -8.2 + bob, 8.2, 9.8, hairDark, hairCol, hairHigh))
  vg.beginPath()
  vg.moveTo(-1.7, -8.0 + bob)
  vg.lineTo(5.0, -8.0 + bob)
  vg.quadraticCurveTo(7.8, -3.5 + bob, 5.3, 0.2 + bob)
  vg.lineTo(1.9, 1.3 + bob)
  vg.quadraticCurveTo(0.4, -3.5 + bob, -1.7, -8.0 + bob)
  vg.closePath()
  vg.fill()

  -- Braided tip hanging below carved clasp
  vg.setFillColor(hairDark)
  vg.fillPolygon({ { 1.9, 0.8 + bob }, { 5.2, 0.8 + bob }, { 3.55, 5.2 + bob } })
  vg.setFillColor(hairCol)
  vg.fillPolygon({ { 2.2, 1.0 + bob }, { 4.8, 1.0 + bob }, { 3.55, 4.7 + bob } })

  -- Carved bone & bronze beard clasp
  vg.setFillGradient(mat.skinGradient(1.85, 0.8 + bob, 3.4, 2.0, boneDark, boneCol, boneLight))
  vg.fillRect(1.85, 0.8 + bob, 3.4, 1.9)
  vg.setFillColor(brassCol)
  vg.fillRect(2.1, 1.2 + bob, 2.9, 0.35)
  vg.fillRect(2.1, 2.0 + bob, 2.9, 0.35)
  if isDetailed then
    mat.skinLine({ { 3.0, 1.2 + bob }, { 3.55, 2.2 + bob }, { 4.1, 1.2 + bob } }, "#6e5c48", 0.3)
  end

  -- Layered organic braid curves (no mechanical zipper chevrons)
  for braid = 0, 2 do
    local by = -4.6 + bob + braid * 1.85
    vg.setStrokeColor(hairDark)
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.moveTo(1.5, by + 0.3)
    vg.quadraticCurveTo(3.6, by + 1.4, 5.5, by - 0.1)
    vg.stroke()
    vg.setStrokeColor("#f0ae6d")
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(1.7, by - 0.1)
    vg.quadraticCurveTo(3.6, by + 0.8, 5.3, by - 0.5)
    vg.stroke()
  end

  -- Sculpted mustache (no flat orange block)
  vg.setFillColor(hairDark)
  vg.beginPath()
  vg.moveTo(0.2, -7.2 + bob)
  vg.quadraticCurveTo(3.6, -7.5 + bob, 6.8, -5.6 + bob)
  vg.quadraticCurveTo(4.0, -5.2 + bob, 1.4, -5.2 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(hairHigh)
  vg.setLineWidth(0.7)
  vg.beginPath()
  vg.moveTo(1.2, -6.9 + bob)
  vg.quadraticCurveTo(3.6, -6.8 + bob, 5.8, -5.8 + bob)
  vg.stroke()

  -- Open roaring mouth & fangs (appears dynamically during Ancestral Roar!)
  if roarMouth > 0.05 then
    vg.setFillColor("#28120f")
    vg.fillEllipse(2.8, -5.8 + bob, 2.0, 1.0 + roarMouth * 1.25, -0.15, 12)
    vg.setFillColor("#f7e8c8")
    vg.fillPolygon({ { 1.4, -6.6 + bob }, { 2.0, -6.6 + bob }, { 1.7, -5.7 + bob } })
    vg.fillPolygon({ { 3.5, -6.6 + bob }, { 4.1, -6.6 + bob }, { 3.8, -5.7 + bob } })
    vg.fillRect(2.0, -6.6 + bob, 1.5, 0.55)
  end

  -- 13. Forged iron diadem, side rivets, mounting rings & sculpted ivory horns (y = -23.0 preserved!)
  vg.setFillGradient(mat.skinGradient(-5.6, -15.2 + bob, 11.4, 3.6, ironDark, ironCol, axeSteelLight))
  vg.beginPath()
  vg.moveTo(-5.6, -15.0 + bob)
  vg.lineTo(5.6, -15.0 + bob)
  vg.lineTo(5.4, -11.7 + bob)
  vg.lineTo(-5.4, -11.7 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(axeSteelLight)
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.moveTo(-5.4, -14.7 + bob); vg.lineTo(5.4, -14.7 + bob)
  vg.stroke()

  -- Side rivets + central faceted brass/amber jewel
  vg.setFillColor(brassCol)
  vg.fillCircle(-3.4, -13.3 + bob, 0.42, 6)
  vg.fillCircle(3.4, -13.3 + bob, 0.42, 6)
  mat.skinGem(0.1, -13.4 + bob, 1.5, isBerserk and "#a61c14" or "#8a4600", isBerserk and "#fff6db" or "#f9d66e", brassLight)

  -- Left Horn
  vg.setFillGradient(mat.skinGradient(-12.0, -23.0 + bob, 8.8, 9.2, boneDark, boneCol, boneLight))
  vg.setStrokeColor(boneDark)
  vg.setLineWidth(0.95)
  vg.beginPath()
  vg.moveTo(-5.0, -13.8 + bob)
  vg.quadraticCurveTo(-12.0, -17.0 + bob, -11.5, -23.0 + bob)
  vg.quadraticCurveTo(-7.5, -18.0 + bob, -3.2, -14.8 + bob)
  vg.closePath()
  vg.fill()
  vg.stroke()

  -- Right Horn
  vg.setFillGradient(mat.skinGradient(3.2, -23.0 + bob, 8.8, 9.2, boneDark, boneCol, boneLight))
  vg.beginPath()
  vg.moveTo(3.2, -14.8 + bob)
  vg.quadraticCurveTo(7.5, -18.0 + bob, 11.5, -23.0 + bob)
  vg.quadraticCurveTo(12.0, -17.0 + bob, 5.0, -13.8 + bob)
  vg.closePath()
  vg.fill()
  vg.stroke()

  -- Horn dark tips
  vg.setFillColor(hornTip)
  vg.beginPath()
  vg.moveTo(-10.5, -20.5 + bob); vg.lineTo(-11.5, -23.0 + bob); vg.lineTo(-9.5, -20.0 + bob); vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(9.5, -20.0 + bob); vg.lineTo(11.5, -23.0 + bob); vg.lineTo(10.5, -20.5 + bob); vg.closePath(); vg.fill()

  -- Forged iron mounting rings clasping horn bases
  vg.setStrokeColor(ironDark)
  vg.setLineWidth(1.55)
  vg.beginPath()
  vg.moveTo(-5.6, -13.6 + bob); vg.lineTo(-3.2, -15.3 + bob)
  vg.moveTo(5.6, -13.6 + bob); vg.lineTo(3.2, -15.3 + bob)
  vg.stroke()
  vg.setStrokeColor(brassCol)
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(-5.5, -13.7 + bob); vg.lineTo(-3.3, -15.2 + bob)
  vg.moveTo(5.5, -13.7 + bob); vg.lineTo(3.3, -15.2 + bob)
  vg.stroke()

  -- Horn growth ridges
  mat.skinLine({ { -8.0, -16.5 + bob }, { -5.5, -15.5 + bob } }, boneDark, 0.7)
  mat.skinLine({ { -9.5, -18.5 + bob }, { -7.5, -17.5 + bob } }, boneDark, 0.7)
  mat.skinLine({ { 5.5, -15.5 + bob }, { 8.0, -16.5 + bob } }, boneDark, 0.7)
  mat.skinLine({ { 7.5, -17.5 + bob }, { 9.5, -18.5 + bob } }, boneDark, 0.7)

  -- Curved ivory specular highlights (replaces white square blocks!)
  vg.setStrokeColor("#fffaf0")
  vg.setLineWidth(isDetailed and 0.65 or 0.75)
  vg.setLineCap("round")
  vg.beginPath()
  vg.moveTo(-6.6, -15.6 + bob)
  vg.quadraticCurveTo(-10.1, -18.0 + bob, -10.8, -21.2 + bob)
  vg.moveTo(6.6, -15.6 + bob)
  vg.quadraticCurveTo(10.1, -18.0 + bob, 10.8, -21.2 + bob)
  vg.stroke()

  if headTilt ~= 0 then
    vg.pop()
  end

  -- 14. Right (front) articulated IK arm split around wolf-fur shoulder cap + held Skeggöx + smear + wind ring + fist!
  local rHandX = pose.rhx
  local rHandY = pose.rhy + bob
  local rEx, rEy = solveElbowToward(10.2, -3.2 + bob, rHandX, rHandY, ARM_L1, ARM_L2, pose.rpx, pose.rpy + bob)
  drawBarbarianUpperArm(10.2, -3.2 + bob, rEx, rEy, true, armCols, isBerserk, tFrame)
  drawRightFurShoulderCap(bob, hideMaterial, furHigh, furLight)
  local rUx, rUy = drawBarbarianForearm(rEx, rEy, rHandX, rHandY, true, armCols, isDetailed, pose.holdAxeInHand)
  if pose.activeThrowP >= 0.48 and pose.activeThrowP <= 0.66 then
    drawThrowSmear(rHandX, rHandY, pose.heldAxeAngle, pose.activeThrowP, isEvolvedAxe, isBerserk)
  end
  if pose.holdAxeInHand then
    axeOptsScratch.isEvolved = isEvolvedAxe
    axeOptsScratch.isBerserk = isBerserk
    axeOptsScratch.isDetailed = isDetailed
    axeOptsScratch.runePulse = runePulse
    vg.push()
    vg.translate(rHandX, rHandY)
    vg.rotate(pose.heldAxeAngle)
    vg.scale(pose.heldAxeScale, pose.heldAxeScale)
    vg.translate(0, -pose.heldAxeGripY)
    kragdorAxe.draw(cCol, axeOptsScratch)
    if pose.showGlint > 0.05 then
      local ga = pose.showGlint * 0.92
      local gx, gy = -14.2, -11.5
      local gs = 2.6 + pose.showGlint * 2.2
      vg.setFillColor(1.0, 232 / 255, 160 / 255, ga * 0.55)
      vg.fillCircle(gx, gy, gs * 0.85, 12)
      vg.setFillColor(1.0, 1.0, 242 / 255, ga)
      vg.fillPolygon({ { gx, gy - gs * 1.4 }, { gx + gs * 0.32, gy }, { gx, gy + gs * 1.4 }, { gx - gs * 0.32, gy } })
      vg.fillPolygon({ { gx - gs * 1.4, gy }, { gx, gy - gs * 0.32 }, { gx + gs * 1.4, gy }, { gx, gy + gs * 0.32 } })
    end
    vg.pop()
    -- Clenched fist drawn OVER the leather shaft wrap so hand genuinely grips the axe!
    drawBarbarianFist(rHandX, rHandY, rUx, rUy, true, armCols, isDetailed)
  end
  if pose.activeThrowP >= 0.58 and pose.activeThrowP <= 0.74 then
    local rp = (pose.activeThrowP - 0.58) / 0.16
    local ra = (1 - rp) * 0.85
    vg.setStrokeColor(1.0, 236 / 255, 178 / 255, ra)
    vg.setLineWidth(1.25 * (1 - rp * 0.5))
    vg.strokeEllipse(23.7, -1.8 + bob, 4.0 + rp * 9.5, 2.2 + rp * 4.5, -0.25, 18)
    vg.setStrokeColor(1.0, 1.0, 1.0, ra * 0.9)
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.moveTo(18.5 + rp * 4.0, -4.6 + bob); vg.lineTo(23.0 + rp * 9.0, -5.6 + bob)
    vg.moveTo(19.0 + rp * 4.0, 1.0 + bob); vg.lineTo(24.0 + rp * 8.5, 1.8 + bob)
    vg.stroke()
  end

  if useUpperTransform then
    vg.pop()
  end
end

return M
