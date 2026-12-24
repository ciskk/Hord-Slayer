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
local poseOut = {}
local axeOptsScratch = {}
local armColsScratch = {}

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function torsoToWorld(shiftX, shiftY, tilt, lx, ly)
  local dx = lx
  local dy = ly - 6
  local c = math_cos(tilt)
  local s = math_sin(tilt)
  return shiftX + dx * c - dy * s, 6 + shiftY + dx * s + dy * c
end

-- Analytic 2-bone IK solver returning elbow position (ex, ey).
local function solveElbow(sx, sy, hx, hy, l1, l2, bendSign)
  local dx = hx - sx
  local dy = hy - sy
  local dSq = dx * dx + dy * dy
  local maxReach = l1 + l2 - 0.1
  local minReach = math_abs(l1 - l2) + 0.1
  local dRaw = math_sqrt(dSq)
  if dRaw < 1e-4 then
    return sx + l1 * 0.5, sy + l1 * 0.5
  end
  local d = dRaw
  if d > maxReach then d = maxReach end
  if d < minReach then d = minReach end
  local ux = dx / dRaw
  local uy = dy / dRaw
  local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
  local hSq = l1 * l1 - a * a
  local h = hSq > 0 and math_sqrt(hSq) or 0
  return sx + ux * a - uy * h * bendSign, sy + uy * a + ux * h * bendSign
end

local function drawTaperedSeg(x0, y0, x1, y1, w0, w1, fillCol, hiCol, shadowCol)
  local dx = x1 - x0
  local dy = y1 - y0
  local len = math_sqrt(dx * dx + dy * dy)
  if len < 0.25 then return end
  local nx = -dy / len
  local ny = dx / len

  -- Outer contour/shadow backing
  if shadowCol then
    armSegPts[1][1], armSegPts[1][2] = x0 + nx * (w0 + 0.4), y0 + ny * (w0 + 0.4)
    armSegPts[2][1], armSegPts[2][2] = x1 + nx * (w1 + 0.4), y1 + ny * (w1 + 0.4)
    armSegPts[3][1], armSegPts[3][2] = x1 - nx * (w1 + 0.4), y1 - ny * (w1 + 0.4)
    armSegPts[4][1], armSegPts[4][2] = x0 - nx * (w0 + 0.4), y0 - ny * (w0 + 0.4)
    vg.setFillColor(shadowCol)
    vg.fillPolygon(armSegPts)
  end

  -- Main volume
  armSegPts[1][1], armSegPts[1][2] = x0 + nx * w0, y0 + ny * w0
  armSegPts[2][1], armSegPts[2][2] = x1 + nx * w1, y1 + ny * w1
  armSegPts[3][1], armSegPts[3][2] = x1 - nx * w1, y1 - ny * w1
  armSegPts[4][1], armSegPts[4][2] = x0 - nx * w0, y0 - ny * w0
  vg.setFillColor(fillCol)
  vg.fillPolygon(armSegPts)

  -- Top-side muscle highlight strip
  if hiCol then
    armSegPts[1][1], armSegPts[1][2] = x0 - nx * w0, y0 - ny * w0
    armSegPts[2][1], armSegPts[2][2] = x1 - nx * w1, y1 - ny * w1
    armSegPts[3][1], armSegPts[3][2] = x1 - nx * (w1 * 0.12), y1 - ny * (w1 * 0.12)
    armSegPts[4][1], armSegPts[4][2] = x0 - nx * (w0 * 0.12), y0 - ny * (w0 * 0.12)
    vg.setFillColor(hiCol)
    vg.fillPolygon(armSegPts)
  end
end

-- Sculpted muscular barbarian arm with 2-bone IK, leather/iron bracer & clenched fist.
local function drawBarbarianArm(sx, sy, hx, hy, isFront, bendSign, cols, isBerserk, isDetailed, tFrame)
  local ex, ey = solveElbow(sx, sy, hx, hy, 5.4, 5.4, bendSign)
  local skinFill = isFront and cols.skin or cols.skinShadow
  local skinHi = isFront and cols.skinHigh or cols.skin
  local skinSh = "#5e2d15"

  -- Muscular deltoid shoulder cap
  vg.setFillColor(skinSh)
  vg.fillCircle(sx, sy, isFront and 3.05 or 2.75, 12)
  vg.setFillColor(skinFill)
  vg.fillCircle(sx, sy, isFront and 2.65 or 2.35, 12)
  if isFront then
    vg.setFillColor(skinHi)
    vg.fillEllipse(sx - 0.35, sy - 0.85, 1.55, 0.9, -0.25, 10)
  end

  -- Upper arm (deltoid -> elbow biceps taper)
  drawTaperedSeg(sx, sy, ex, ey, isFront and 2.45 or 2.15, isFront and 2.05 or 1.85, skinFill, skinHi, skinSh)
  -- Continuous elbow joint
  vg.setFillColor(skinSh)
  vg.fillCircle(ex, ey, isFront and 2.2 or 1.95, 10)
  vg.setFillColor(skinFill)
  vg.fillCircle(ex, ey, isFront and 1.9 or 1.68, 10)

  -- Berserk glowing vein / rune mark along bicep
  if isBerserk then
    local pulse = 0.65 + 0.3 * math_sin(tFrame * 0.22)
    vg.setStrokeColor(1.0, 210 / 255, 145 / 255, pulse)
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.moveTo(sx + (ex - sx) * 0.22, sy + (ey - sy) * 0.22)
    vg.lineTo(sx + (ex - sx) * 0.56 + (isFront and 0.45 or -0.35), sy + (ey - sy) * 0.56)
    vg.lineTo(sx + (ex - sx) * 0.84, sy + (ey - sy) * 0.84)
    vg.stroke()
  end

  -- Forearm base + Nordic leather/iron riveted bracer
  local dx = hx - ex
  local dy = hy - ey
  local len = math_sqrt(dx * dx + dy * dy)
  if len > 0.8 then
    local ux, uy = dx / len, dy / len
    local wx, wy = hx - ux * 1.1, hy - uy * 1.1
    drawTaperedSeg(ex, ey, wx, wy, isFront and 2.05 or 1.85, isFront and 1.85 or 1.68, skinFill, skinHi, skinSh)

    -- Wrapped dark-leather bracer covering middle/distal forearm
    local bx0, by0 = ex + ux * (len * 0.20), ey + uy * (len * 0.20)
    local bx1, by1 = ex + ux * (len * 0.82), ey + uy * (len * 0.82)
    drawTaperedSeg(bx0, by0, bx1, by1, isFront and 2.25 or 2.0, isFront and 2.05 or 1.85, cols.leatherDark, cols.leatherLight, "#0f0906")

    -- Beveled iron reinforcement plate across bracer outer face
    local px0, py0 = ex + ux * (len * 0.34), ey + uy * (len * 0.34)
    local px1, py1 = ex + ux * (len * 0.68), ey + uy * (len * 0.68)
    drawTaperedSeg(px0, py0, px1, py1, isFront and 1.25 or 1.05, isFront and 1.20 or 1.0, cols.iron, cols.axeSteelLight, cols.leatherDark)

    -- Bronze rivets (tiny circles — zero white squares!)
    local mx, my = (px0 + px1) * 0.5, (py0 + py1) * 0.5
    vg.setFillColor(cols.brass)
    vg.fillCircle(px0 + (px1 - px0) * 0.18, py0 + (py1 - py0) * 0.18, 0.42, 6)
    vg.fillCircle(px1 - (px1 - px0) * 0.18, py1 - (py1 - py0) * 0.18, 0.42, 6)
    if isDetailed and isFront then
      vg.setFillColor("#fff0c9")
      vg.fillCircle(mx, my, 0.28, 6)
    end
  else
    drawTaperedSeg(ex, ey, hx, hy, 2.0, 1.85, cols.leatherDark, cols.leatherLight, "#0f0906")
  end

  -- Clenched sculpted fist (replaces blocky black rectangle)
  vg.setFillColor(skinSh)
  vg.fillCircle(hx, hy, isFront and 2.15 or 1.9, 10)
  vg.setFillColor(skinFill)
  vg.fillCircle(hx, hy, isFront and 1.85 or 1.62, 10)
  if isFront then
    vg.setFillColor(skinHi)
    vg.fillEllipse(hx - 0.3, hy - 0.55, 1.05, 0.62, -0.2, 8)
    if isDetailed then
      vg.setStrokeColor(skinSh)
      vg.setLineWidth(0.32)
      vg.beginPath()
      vg.arc(hx + 0.05, hy + 0.15, 1.0, 0.25, math_pi - 0.35, false, 8)
      vg.stroke()
    end
  end
end

-- Unified pose evaluator covering Idle, Walk, Combat/Throw (Altar), Orbit Guard, and 3-phase Ancestral Roar.
local function evalKragdorPose(opts, isMoving, walkCycle, tFrame, isBerserk, berserkTimer, out)
  out = out or poseOut
  local throwP = opts.axeThrowProgress
  local isOrbiting = opts.isAxeOrbiting == true
  local axeAngle = opts.axeAngle or 0

  -- Base natural grounded warrior stance (elbows bent outward, fists near hips/thighs)
  local bodyShiftX = 0
  local bodyShiftY = 0
  local bodyTilt = isMoving and 0.06 or 0
  local headTilt = 0
  local stanceSpread = 0
  local roarMouth = 0

  local lhx = -11.4
  local lhy = 4.6 + math_sin(tFrame * 0.05) * 0.45
  local rhx = 11.4
  local rhy = 4.6 + math_sin(tFrame * 0.05 + 0.6) * 0.45
  local lBend = -1
  local rBend = 1

  local holdAxeInHand = false
  local heldAxeAngle = -0.60
  local heldAxeScale = 0.90

  -- Heavy walking gait
  if isMoving and not (throwP ~= nil and throwP >= 0) then
    local sw = math_sin(walkCycle)
    lhx = -11.2 + sw * 3.6
    lhy = 4.0 - math_abs(sw) * 1.4
    rhx = 11.2 - sw * 3.6
    rhy = 4.0 - math_abs(sw) * 1.4
    stanceSpread = math_abs(sw) * 0.4
  end

  -- Altar throw choreography (0..1): Windup -> Explosive Throw -> Whirlwind Guard
  if throwP ~= nil and throwP >= 0 then
    local p = clamp(throwP, 0, 1)
    if p < 0.24 then
      local u = p / 0.24
      local e = 1 - (1 - u) ^ 2
      bodyShiftX = -1.6 * e
      bodyShiftY = 0.6 * e
      bodyTilt = -0.14 * e
      headTilt = 0.06 * e
      stanceSpread = 0.8 * e
      -- Right arm draws Skeggöx high behind right shoulder; left arm braces forward
      rhx = 11.4 + (3.2 - 11.4) * e
      rhy = 4.6 + (-11.8 - 4.6) * e
      lhx = -11.4 + (-13.6 - (-11.4)) * e
      lhy = 4.6 + (0.4 - 4.6) * e
      rBend = 1
      lBend = -1
      holdAxeInHand = true
      heldAxeAngle = -0.60 + (-1.18 - (-0.60)) * e
      heldAxeScale = 0.92
    elseif p < 0.38 then
      local u = (p - 0.24) / 0.14
      local e = 1 - (1 - u) ^ 2.4
      bodyShiftX = -1.6 + (2.0 - (-1.6)) * e
      bodyShiftY = 0.6 + (0.9 - 0.6) * e
      bodyTilt = -0.14 + (0.16 - (-0.14)) * e
      headTilt = 0.06 + (-0.08 - 0.06) * e
      stanceSpread = 0.8 + 0.5 * e
      rhx = 3.2 + (14.6 - 3.2) * e
      rhy = -11.8 + (-1.2 - (-11.8)) * e
      lhx = -13.6 + (-13.0 - (-13.6)) * e
      lhy = 0.4 + (3.6 - 0.4) * e
      rBend = 1
      lBend = -1
      holdAxeInHand = (p < 0.34)
      heldAxeAngle = -1.18 + (0.85 - (-1.18)) * e
      heldAxeScale = 0.92
    else
      local u = (p - 0.38) / 0.62
      local e = 0.5 - 0.5 * math_cos(u * math_pi)
      local cad = math_sin(axeAngle) * 0.65
      bodyShiftX = 2.0 * (1 - e) + math_cos(axeAngle) * 0.5 * e
      bodyShiftY = 0.9 * (1 - e) + 0.4 * e
      bodyTilt = 0.16 * (1 - e) + cad * 0.04 * e
      headTilt = -0.08 * (1 - e)
      stanceSpread = 1.3 - 0.3 * e
      rhx = 14.6 + (13.0 - 14.6) * e + cad * 0.7 * e
      rhy = -1.2 + (1.8 - (-1.2)) * e + math_abs(cad) * 0.5 * e
      lhx = -13.0 + (-12.8 - (-13.0)) * e - cad * 0.7 * e
      lhy = 3.6 + (1.6 - 3.6) * e
      rBend = 1
      lBend = -1
      holdAxeInHand = false
    end
  elseif isOrbiting then
    -- Subtle rhythmic shoulder/torso cadence tied to active orbiting axe(s)
    local ca = math_cos(axeAngle)
    local sa = math_sin(axeAngle)
    stanceSpread = math_max(stanceSpread, 0.85)
    bodyShiftX = bodyShiftX + ca * 0.55
    bodyTilt = bodyTilt + sa * 0.04
    lhx = -12.8 - ca * 0.7
    lhy = 1.8 - sa * 0.5
    rhx = 12.8 + ca * 0.7
    rhy = 1.8 + sa * 0.5
    lBend = -1
    rBend = 1
  end

  -- 3-phase Ancestral Roar choreography (overrides upper body cleanly during roar pose)
  if isBerserk and berserkTimer and berserkTimer > 0 then
    local age = kragdorUlt.CFG.duration - berserkTimer
    local poseDur = kragdorUlt.CFG.poseDuration or 36
    if age >= 0 and age < poseDur then
      local p = age / poseDur
      if p < 0.20 then
        -- Phase 1: Breath / crouch coil (fists drawn tight toward chest)
        local u = p / 0.20
        local e = 1 - (1 - u) ^ 2
        bodyShiftY = 1.4 * e
        bodyTilt = 0.07 * e
        headTilt = 0.08 * e
        stanceSpread = math_max(stanceSpread, 0.8 * e)
        lhx = -11.4 + (-6.8 - (-11.4)) * e
        lhy = 4.6 + (0.6 - 4.6) * e
        rhx = 11.4 + (7.2 - 11.4) * e
        rhy = 4.6 + (0.6 - 4.6) * e
        lBend = -1
        rBend = 1
        roarMouth = 0.25 * e
      elseif p < 0.72 then
        -- Phase 2: Classic Berserker war roar (chest pushed forward, arms bent high & flexed, zero T-pose!)
        local u = (p - 0.20) / 0.52
        local e = math_min(1, u / 0.22)
        local tremor = math_sin(tFrame * 0.9) * 0.35
        bodyShiftY = 1.4 + (-0.8 - 1.4) * e
        bodyTilt = 0.07 + (-0.13 - 0.07) * e
        headTilt = 0.08 + (-0.14 - 0.08) * e
        stanceSpread = math_max(stanceSpread, 1.25)
        lhx = -6.8 + (-13.8 - (-6.8)) * e + tremor
        lhy = 0.6 + (-9.8 - 0.6) * e
        rhx = 7.2 + (14.2 - 7.2) * e - tremor
        rhy = 0.6 + (-9.6 - 0.6) * e
        lBend = -1
        rBend = 1
        roarMouth = 1.0
      else
        -- Phase 3: Drop into aggressive frenzy guard
        local u = (p - 0.72) / 0.28
        local e = 0.5 - 0.5 * math_cos(u * math_pi)
        bodyShiftY = -0.8 * (1 - e) + 0.6 * e
        bodyTilt = -0.13 * (1 - e) + 0.06 * e
        headTilt = -0.14 * (1 - e)
        stanceSpread = math_max(stanceSpread, 1.1)
        lhx = -13.8 + (-13.0 - (-13.8)) * e
        lhy = -9.8 + (1.2 - (-9.8)) * e
        rhx = 14.2 + (13.2 - 14.2) * e
        rhy = -9.6 + (1.4 - (-9.6)) * e
        lBend = -1
        rBend = 1
        roarMouth = 1.0 - e
      end
    else
      -- Sustained Berserk frenzy guard while berserkTimer > 0
      local pulse = math_sin(tFrame * 0.14) * 0.5
      bodyShiftY = 0.5 + pulse * 0.25
      bodyTilt = 0.05
      stanceSpread = math_max(stanceSpread, 1.05)
      lhx = -13.0 + pulse * 0.4
      lhy = 1.2 - math_abs(pulse) * 0.4
      rhx = 13.2 - pulse * 0.4
      rhy = 1.4 - math_abs(pulse) * 0.4
      roarMouth = 0.0
    end
  end

  out.bodyShiftX = bodyShiftX
  out.bodyShiftY = bodyShiftY
  out.bodyTilt = bodyTilt
  out.headTilt = headTilt
  out.stanceSpread = stanceSpread
  out.roarMouth = roarMouth
  out.lhx = lhx
  out.lhy = lhy
  out.rhx = rhx
  out.rhy = rhy
  out.lBend = lBend
  out.rBend = rBend
  out.holdAxeInHand = holdAxeInHand
  out.heldAxeAngle = heldAxeAngle
  out.heldAxeScale = heldAxeScale
  return out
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

  -- 4. Nordic wolf-pelt tasset / war skirt hanging between thighs (y = 6.2..11.6)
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

  -- 5. Rear (left) articulated IK arm behind torso
  drawBarbarianArm(-10.2, -3.4 + bob, pose.lhx, pose.lhy + bob, false, pose.lBend, armCols, isBerserk, isDetailed, tFrame)

  -- 6. Muscular V-Taper torso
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

  -- 7. Front (right) articulated IK arm (+ held Skeggöx during throw windup)
  local rHandX = pose.rhx
  local rHandY = pose.rhy + bob
  drawBarbarianArm(10.2, -3.4 + bob, rHandX, rHandY, true, pose.rBend, armCols, isBerserk, isDetailed, tFrame)
  if pose.holdAxeInHand then
    axeOptsScratch.isEvolved = isEvolvedAxe
    axeOptsScratch.isBerserk = isBerserk
    axeOptsScratch.isDetailed = isDetailed
    axeOptsScratch.runePulse = runePulse
    vg.push()
    vg.translate(rHandX, rHandY)
    vg.rotate(pose.heldAxeAngle)
    vg.scale(pose.heldAxeScale, pose.heldAxeScale)
    vg.translate(0, -10.5)
    kragdorAxe.draw(cCol, axeOptsScratch)
    vg.pop()
  end

  -- 8. Readable beast-skull pauldron with curved ivory fang on rear shoulder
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
  vg.lineTo(11.6, -3.1 + bob)
  vg.lineTo(12.2, -5.8 + bob)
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

  -- 10. Flowing long wild hair (behind head, curving past collar)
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

  -- 11. Sculpted head, fierce eye & cold breath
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

  if useUpperTransform then
    vg.pop()
  end
end

return M
