-- Kael (ROGUE) procedural GPU vector renderer (11-layer 2.5D Shadow Phase Assassin).
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local kaelUlt = require("src.render.kaelUlt")

local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_max = math.max
local math_min = math.min
local math_sqrt = math.sqrt
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

-- Pre-allocated scratch buffers (zero per-frame allocations)
local armSegPts = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local slashQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local animOut = {}
local daggerOptsScratch = {}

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

-- Analytic 2-bone IK solver returning elbow position (ex, ey)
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

-- Tapered arm segment with top highlight (-normal) and lower shadow/trim (+normal)
local function drawArmSegment(x0, y0, x1, y1, w0, w1, fillCol, hiCol, trimCol)
  local dx = x1 - x0
  local dy = y1 - y0
  local len = math_sqrt(dx * dx + dy * dy)
  if len < 0.25 then return end
  local nx = -dy / len
  local ny = dx / len

  armSegPts[1][1], armSegPts[1][2] = x0 + nx * w0, y0 + ny * w0
  armSegPts[2][1], armSegPts[2][2] = x1 + nx * w1, y1 + ny * w1
  armSegPts[3][1], armSegPts[3][2] = x1 - nx * w1, y1 - ny * w1
  armSegPts[4][1], armSegPts[4][2] = x0 - nx * w0, y0 - ny * w0
  vg.setFillColor(fillCol)
  vg.fillPolygon(armSegPts)

  if hiCol then
    armSegPts[1][1], armSegPts[1][2] = x0 - nx * w0, y0 - ny * w0
    armSegPts[2][1], armSegPts[2][2] = x1 - nx * w1, y1 - ny * w1
    armSegPts[3][1], armSegPts[3][2] = x1 - nx * (w1 * 0.15), y1 - ny * (w1 * 0.15)
    armSegPts[4][1], armSegPts[4][2] = x0 - nx * (w0 * 0.15), y0 - ny * (w0 * 0.15)
    vg.setFillColor(hiCol)
    vg.fillPolygon(armSegPts)
  end

  if trimCol then
    vg.setStrokeColor(trimCol)
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(x0 + nx * w0, y0 + ny * w0)
    vg.lineTo(x1 + nx * w1, y1 + ny * w1)
    vg.stroke()
  end
end

local function drawKaelUpperArm(sx, sy, ex, ey, leatherCol, leatherHi, leatherDark)
  drawArmSegment(sx, sy, ex, ey, 1.65, 1.45, leatherCol, leatherHi, leatherDark)
end

local function drawKaelForearm(ex, ey, hx, hy, leatherCol, obsidianMetal, silverHigh, bootsCol)
  vg.setFillColor(leatherCol)
  vg.fillCircle(ex, ey, 1.45, 8)
  drawArmSegment(ex, ey, hx, hy, 1.5, 1.55, obsidianMetal, silverHigh, leatherCol)
  vg.setFillColor(bootsCol)
  vg.fillCircle(hx, hy, 1.35, 8)
end

local function drawKaelArm(sx, sy, hx, hy, l1, l2, bendSign, leatherCol, leatherHi, leatherDark, obsidianMetal, silverHigh, bootsCol)
  local ex, ey = solveElbow(sx, sy, hx, hy, l1, l2, bendSign)
  drawKaelUpperArm(sx, sy, ex, ey, leatherCol, leatherHi, leatherDark)
  drawKaelForearm(ex, ey, hx, hy, leatherCol, obsidianMetal, silverHigh, bootsCol)
end

-- Tapered crescent slash ribbon built from 8 convex quads (zero allocations)
local function drawTaperedSlashArc(cx, cy, rOuter, rInner, startAng, endAng, rO, gO, bO, rC, gC, bC, alpha)
  if alpha <= 0.02 then return end
  local segs = 8
  local midR = (rOuter + rInner) * 0.5
  local maxHalf = (rOuter - rInner) * 0.5
  local span = endAng - startAng

  for s = 0, segs - 1 do
    local f0 = s / segs
    local f1 = (s + 1) / segs
    local a0 = startAng + span * f0
    local a1 = startAng + span * f1
    local t0 = math_sin(f0 * math_pi)
    local t1 = math_sin(f1 * math_pi)
    local hw0 = maxHalf * t0
    local hw1 = maxHalf * t1
    local c0, s0 = math_cos(a0), math_sin(a0)
    local c1, s1 = math_cos(a1), math_sin(a1)

    slashQuad[1][1], slashQuad[1][2] = cx + c0 * (midR - hw0), cy + s0 * (midR - hw0)
    slashQuad[2][1], slashQuad[2][2] = cx + c0 * (midR + hw0), cy + s0 * (midR + hw0)
    slashQuad[3][1], slashQuad[3][2] = cx + c1 * (midR + hw1), cy + s1 * (midR + hw1)
    slashQuad[4][1], slashQuad[4][2] = cx + c1 * (midR - hw1), cy + s1 * (midR - hw1)
    vg.setFillColor(rO, gO, bO, alpha * 0.65)
    vg.fillPolygon(slashQuad)

    local cw0 = hw0 * 0.35
    local cw1 = hw1 * 0.35
    slashQuad[1][1], slashQuad[1][2] = cx + c0 * (midR - cw0), cy + s0 * (midR - cw0)
    slashQuad[2][1], slashQuad[2][2] = cx + c0 * (midR + cw0), cy + s0 * (midR + cw0)
    slashQuad[3][1], slashQuad[3][2] = cx + c1 * (midR + cw1), cy + s1 * (midR + cw1)
    slashQuad[4][1], slashQuad[4][2] = cx + c1 * (midR - cw1), cy + s1 * (midR - cw1)
    vg.setFillColor(rC, gC, bC, alpha * 0.95)
    vg.fillPolygon(slashQuad)
  end
end

local function pushHeadTransform(bob, bodyShiftX, bodyTilt, headTilt)
  vg.push()
  if bodyShiftX ~= 0 or bodyTilt ~= 0 then
    vg.translate(bodyShiftX, 6)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  vg.translate(0.5, -5.2 + bob)
  if headTilt ~= 0 then
    vg.rotate(headTilt)
  end
  vg.scale(0.85, 0.87)
  vg.translate(0, 3.8 - bob)
end

-- Unified Astral Dagger model (grip at (0,0), blade tip at +X = +17.5).
-- Reused across Kael's hands, Altar combat preview, and in-game SWORD projectiles.
function M.drawDagger(cCol, opts)
  opts = opts or {}
  local isEvolved = not not opts.isEvolved
  local isSpectral = not not opts.isSpectral
  local isDetailed = not not opts.isDetailed
  local inFlight = not not opts.inFlight

  local guardCol = isSpectral and (isEvolved and "#d4a028" or "#94a3b8") or (isEvolved and "#d4a028" or ((cCol and cCol.silverPlate) or "#64748b"))
  local guardHi = isEvolved and "#fef08a" or ((cCol and cCol.silverHighlight) or "#cbd5e1")
  local gemCol = isSpectral and "#f3e8ff" or (isEvolved and "#fef08a" or ((cCol and cCol.gemPurple) or "#a855f7"))
  local edgeCol = isSpectral and "#38bdf8" or (isEvolved and "#f1c40f" or ((cCol and cCol.bladeEdgeGlow) or "#c084fc"))
  local hiltCol = (cCol and cCol.leatherDark) or "#0c0f17"

  -- Translucent astral halo around blade
  local haloAlpha = inFlight and (isSpectral and 0.42 or 0.30) or (isSpectral and 0.32 or 0.16)
  if isSpectral then
    vg.setFillColor(192 / 255, 132 / 255, 252 / 255, haloAlpha)
  elseif isEvolved then
    vg.setFillColor(241 / 255, 196 / 255, 15 / 255, haloAlpha)
  else
    vg.setFillColor(168 / 255, 85 / 255, 247 / 255, haloAlpha)
  end
  vg.beginPath()
  vg.moveTo(1.2, -3.5)
  vg.lineTo(19.0, 0)
  vg.lineTo(1.2, 3.5)
  vg.closePath()
  vg.fill()

  -- Diamond pommel at (-6.8, 0)
  vg.push()
  vg.translate(-6.8, 0)
  vg.rotate(math_pi * 0.25)
  vg.setFillColor(guardCol)
  vg.fillRect(-1.7, -1.7, 3.4, 3.4)
  vg.setFillColor(gemCol)
  vg.fillRect(-0.95, -0.95, 1.9, 1.9)
  vg.setFillColor("#ffffff")
  vg.fillRect(-0.4, -0.4, 0.8, 0.8)
  vg.pop()

  -- Wrapped leather hilt (-5.6 to -0.6)
  vg.setFillColor(hiltCol)
  vg.fillRect(-5.6, -1.1, 5.0, 2.2)
  vg.setStrokeColor(guardHi)
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.moveTo(-4.6, -1.05); vg.lineTo(-3.6, 1.05)
  vg.moveTo(-2.6, -1.05); vg.lineTo(-1.6, 1.05)
  vg.stroke()

  -- Forward-swept beveled crossguard
  vg.setFillColor(guardCol)
  vg.beginPath()
  vg.moveTo(-0.8, -3.4)
  vg.lineTo(2.0, -2.5)
  vg.lineTo(1.4, 0)
  vg.lineTo(2.0, 2.5)
  vg.lineTo(-0.8, 3.4)
  vg.closePath()
  vg.fill()
  vg.setFillColor(guardHi)
  vg.beginPath()
  vg.moveTo(-0.5, -3.0)
  vg.lineTo(1.6, -2.2)
  vg.lineTo(1.1, -0.4)
  vg.lineTo(-0.5, -0.8)
  vg.closePath()
  vg.fill()

  -- Beveled starsteel blade (1.2 to 17.5, convex top & bottom facets)
  vg.setFillColor(isEvolved and not isSpectral and "#b45309" or "#475569")
  vg.beginPath()
  vg.moveTo(1.2, 0)
  vg.lineTo(1.2, 2.3)
  vg.lineTo(17.5, 0)
  vg.closePath()
  vg.fill()

  vg.setFillColor(isEvolved and not isSpectral and "#fde047" or "#cbd5e1")
  vg.beginPath()
  vg.moveTo(1.2, -2.3)
  vg.lineTo(1.2, 0)
  vg.lineTo(17.5, 0)
  vg.closePath()
  vg.fill()

  -- Luminous astral edge stroke
  vg.setStrokeColor(edgeCol)
  vg.setLineWidth(isDetailed and 0.95 or 0.85)
  vg.beginPath()
  vg.moveTo(1.2, -2.3)
  vg.lineTo(17.5, 0)
  vg.lineTo(1.2, 2.3)
  vg.stroke()

  if isSpectral then
    vg.setStrokeColor("#f3e8ff")
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(1.4, -2.0)
    vg.lineTo(16.8, 0)
    vg.stroke()
  end

  -- Incandescent white inner core
  vg.setFillColor("#ffffff")
  vg.beginPath()
  vg.moveTo(2.2, -0.65)
  vg.lineTo(14.8, 0)
  vg.lineTo(2.2, 0.65)
  vg.closePath()
  vg.fill()
end

-- Dual-hand alternating combo state evaluator (zero allocations)
local function evalKaelAttack(opts, state, isAttacking, isMoving, walkCycle, tFrame, out)
  out = out or animOut
  local atkP = -1
  if opts.swordProgress ~= nil and opts.swordProgress >= 0 then
    atkP = clamp(opts.swordProgress, 0, 1)
  elseif state and state.swordProgress ~= nil and state.swordProgress >= 0 then
    atkP = clamp(state.swordProgress, 0, 1)
  elseif isAttacking then
    atkP = 0.24
  end

  local bodyShiftX = 0
  local bodyTilt = isMoving and 0.06 or 0
  local headTilt = isMoving and -0.04 or 0
  local drawR, drawL = false, false
  local rhx = 7.4 + (isMoving and math_sin(walkCycle) * 1.4 or 0)
  local rhy = 2.6 + (isMoving and math_cos(walkCycle) * 0.5 or 0)
  local rAng = 0.2
  local lhx = -7.6 - (isMoving and math_sin(walkCycle) * 1.4 or 0)
  local lhy = 2.8 - (isMoving and math_cos(walkCycle) * 0.5 or 0)
  local lAng = 2.6
  local rsxLocal = -6.0
  local fsxLocal = 5.2
  local slash1Alpha, slash1Prog = 0, 0
  local slash2Alpha, slash2Prog = 0, 0
  local sheathing = false

  if atkP >= 0 then
    if atkP < 0.50 then
      drawR, drawL = true, true
      if atkP < 0.14 then
        local u = atkP / 0.14
        local e = 1 - (1 - u) ^ 2
        bodyShiftX = -1.2 * e
        bodyTilt = -0.10 * e
        headTilt = 0.06 * e
        rhx = 7.4 + (6.2 - 7.4) * e
        rhy = 2.6 + (-6.2 - 2.6) * e
        rAng = 0.3 + (-1.85 - 0.3) * e
        lhx = -7.6 + (-8.6 - (-7.6)) * e
        lhy = 2.8 + (1.4 - 2.8) * e
        lAng = 2.6
      elseif atkP < 0.34 then
        local u = (atkP - 0.14) / 0.20
        local e = 1 - (1 - u) ^ 2.4
        bodyShiftX = -1.2 + (2.0 - (-1.2)) * e
        bodyTilt = -0.10 + (0.12 - (-0.10)) * e
        headTilt = 0.06 + (-0.07 - 0.06) * e
        rhx = 6.2 + (12.0 - 6.2) * e + math_sin(u * math_pi) * 1.4
        rhy = -6.2 + (1.4 - (-6.2)) * e
        rAng = -1.85 + (0.62 - (-1.85)) * e
        slash1Alpha = math_sin(u * math_pi)
        slash1Prog = e
        lhx = -8.6
        lhy = 1.4 + (0.4 - 1.4) * e
        lAng = 2.5 + (1.9 - 2.5) * e
      else
        local u = (atkP - 0.34) / 0.16
        local e = 0.5 - 0.5 * math_cos(u * math_pi)
        bodyShiftX = 2.0 + (-0.6 - 2.0) * e
        bodyTilt = 0.12 + (-0.06 - 0.12) * e
        headTilt = -0.07 + (0.04 - (-0.07)) * e
        rhx = 12.0 + (6.8 - 12.0) * e
        rhy = 1.4 + (2.8 - 1.4) * e
        rAng = 0.62 + (0.42 - 0.62) * e
        slash1Alpha = (1 - u) * 0.45
        slash1Prog = 1.0
        lhx = -8.6 + (-8.8 - (-8.6)) * e
        lhy = 0.4 + (1.2 - 0.4) * e
        lAng = 1.9 + (1.1 - 1.9) * e
      end
    else
      if atkP < 0.62 then
        drawR, drawL = true, true
        local u = (atkP - 0.50) / 0.12
        local e = 1 - (1 - u) ^ 2
        bodyShiftX = -0.6 + (-1.1 - (-0.6)) * e
        bodyTilt = -0.06 + (-0.09 - (-0.06)) * e
        headTilt = 0.04 + (0.06 - 0.04) * e
        rsxLocal = -6.0 + (-3.4 - (-6.0)) * e
        lhx = -8.8 + (-5.8 - (-8.8)) * e
        lhy = 1.2 + (3.0 - 1.2) * e
        lAng = 1.1 + (0.85 - 1.1) * e
        rhx = 6.8 + (5.8 - 6.8) * e
        rhy = 2.8 + (3.2 - 2.8) * e
        rAng = 0.42 + (0.32 - 0.42) * e
      elseif atkP < 0.82 then
        drawR, drawL = true, true
        local u = (atkP - 0.62) / 0.20
        local e = 1 - (1 - u) ^ 2.4
        bodyShiftX = -1.1 + (1.8 - (-1.1)) * e
        bodyTilt = -0.09 + (0.11 - (-0.09)) * e
        headTilt = 0.06 + (-0.07 - 0.06) * e
        rsxLocal = -3.4 + (3.4 - (-3.4)) * e
        lhx = -5.8 + (11.2 - (-5.8)) * e
        lhy = 3.0 + (-4.2 - 3.0) * e
        lAng = 0.85 + (-0.55 - 0.85) * e
        slash2Alpha = math_sin(u * math_pi)
        slash2Prog = e
        rhx = 5.8 + (4.6 - 5.8) * e
        rhy = 3.2 + (3.0 - 3.2) * e
        rAng = 0.32 + (0.22 - 0.32) * e
      else
        local u = (atkP - 0.82) / 0.18
        local e = 0.5 - 0.5 * math_cos(u * math_pi)
        sheathing = (u > 0.72)
        drawR, drawL = not sheathing, not sheathing
        bodyShiftX = 1.8 * (1 - e)
        bodyTilt = 0.11 * (1 - e)
        headTilt = -0.07 * (1 - e)
        rsxLocal = 3.4 + (-6.0 - 3.4) * e
        lhx = 11.2 + (-7.6 - 11.2) * e
        lhy = -4.2 + (2.8 - (-4.2)) * e
        lAng = -0.55 + (0.2 - (-0.55)) * e
        rhx = 4.6 + (7.4 - 4.6) * e
        rhy = 3.0 + (2.6 - 3.0) * e
        rAng = 0.22 + (0.15 - 0.22) * e
        slash2Alpha = (1 - u) * 0.45
        slash2Prog = 1.0
      end
    end
  end

  out.atkP = atkP
  out.bodyShiftX = bodyShiftX
  out.bodyTilt = bodyTilt
  out.headTilt = headTilt
  out.drawR = drawR
  out.drawL = drawL
  out.sheathing = sheathing
  out.rhx = rhx
  out.rhy = rhy
  out.rAng = rAng
  out.lhx = lhx
  out.lhy = lhy
  out.lAng = lAng
  out.rsxLocal = rsxLocal
  out.fsxLocal = fsxLocal
  out.slash1Alpha = slash1Alpha
  out.slash1Prog = slash1Prog
  out.slash2Alpha = slash2Alpha
  out.slash2Prog = slash2Prog
  return out
end

local function drawVoidSeal(x, y, size, color)
  mat.skinLine({
    { x, y - size },
    { x + size * 0.65, y },
    { x, y + size },
    { x - size * 0.65, y },
    { x, y - size }
  }, color, 0.35)
  mat.skinLine({ { x, y - size * 0.45 }, { x, y + size * 0.45 } }, color, 0.3)
end

local function drawRoundedRectPath(x, y, w, h, r)
  vg.beginPath()
  vg.roundRectPath(x, y, w, h, r)
end

function M.draw(charDef, state, opts)
  opts = opts or {}
  state = state or {}

  local bob = opts.bob or 0
  local legSwing = opts.legSwing or 0
  local capeWave = opts.capeWave or 0
  local tFrame = opts.tFrame or 0
  local isPhasing = opts.isPhasing or false
  local isAttacking = opts.isAttacking or false
  local isMoving = opts.isMoving or false
  local walkCycle = opts.walkCycle or 0
  local invisTimer = opts.invisTimer or 0

  local anim = evalKaelAttack(opts, state, isAttacking, isMoving, walkCycle, tFrame, animOut)
  local bodyShiftX = anim.bodyShiftX
  local bodyTilt = anim.bodyTilt
  local headTilt = anim.headTilt
  local useUpperTransform = (bodyShiftX ~= 0 or bodyTilt ~= 0)
  local bladesDrawn = (anim.atkP >= 0 and not anim.sheathing)

  local effectiveInvis = (invisTimer > 0 and invisTimer) or (state.invisTimer and state.invisTimer > 0 and state.invisTimer) or (isPhasing and 180 or 0)
  local phase = kaelUlt.getPhaseProgress(effectiveInvis)
  local isPhaseActive = isPhasing or phase.active

  local cCol = (charDef and charDef.color) or {}
  local scale = opts.scale or state.scale or 1
  local isDetailed = scale >= 1.5

  local cowlBase = cCol.cowlBase or "#1a1429"
  local cowlShadow = cCol.cowlShadow or "#0a0713"
  local cowlHigh = cCol.cowlHighlight or "#3f3358"
  local cowlFold = cCol.cowlFold or "#221936"

  local maskBase = cCol.maskBase or "#11121c"
  local maskFacetLight = cCol.maskFacetLight or "#282a3d"
  local maskSilver = cCol.maskSilver or "#cbd5e1"
  local maskSilverBright = cCol.maskSilverBright or "#f8fafc"

  local eyeGlow = isPhaseActive and "#f3e8ff" or (cCol.eyeGlowCyan or "#38bdf8")
  local eyeGlowCyan = isPhaseActive and "#bae6fd" or (cCol.eyeGlowCyan or "#38bdf8")
  local eyeCore = "#ffffff"
  local eyeMist = isPhaseActive and "rgba(243, 232, 255, 0.90)" or (cCol.eyeMist or "rgba(168, 85, 247, 0.45)")
  local eyeMistCyan = isPhaseActive and "rgba(186, 230, 253, 0.85)" or (cCol.eyeMistCyan or "rgba(56, 189, 248, 0.40)")

  local leatherDark = cCol.leatherDark or "#0c0f17"
  local leatherMid = cCol.leatherMid or "#1a1e29"
  local leatherLight = cCol.leatherLight or "#2c3345"
  local leatherEdgeWear = cCol.leatherEdgeWear or "#475569"
  local leatherStitch = cCol.leatherStitch or "#818cf8"

  local silverPlate = cCol.silverPlate or "#64748b"
  local silverHigh = cCol.silverHighlight or "#cbd5e1"
  local silverGlint = cCol.silverGlint or "#ffffff"
  local obsidianMetal = cCol.obsidianMetal or "#1e2230"

  local gemPurple = cCol.gemPurple or "#a855f7"
  local gemPurpleBright = cCol.gemPurpleBright or "#f3e8ff"
  local vacuumCyan = cCol.vacuumCyan or "#38bdf8"
  local vacuumCyanBright = cCol.vacuumCyanBright or "#bae6fd"
  local rimLightAstral = cCol.rimLightAstral or "rgba(56, 189, 248, 0.40)"

  local flaskGlass = cCol.flaskGlass or "rgba(186, 230, 253, 0.55)"
  local flaskLiquid = cCol.flaskLiquid or "#9333ea"

  local kunaiSteel = cCol.kunaiSteel or "#64748b"
  local kunaiSteelLight = cCol.kunaiSteelLight or "#cbd5e1"
  local kunaiRing = cCol.kunaiRing or "#38bdf8"
  local kunaiHilt = cCol.kunaiHilt or "#1a1429"

  local bladeEdgeGlow = state.evolvedSword and "#f1c40f" or (isPhaseActive and "#f3e8ff" or (cCol.bladeEdgeGlow or "#c084fc"))
  local bladeGlint = "#ffffff"

  local pantsCol = cCol.pants or "#1c182b"
  local bootsCol = cCol.boots or "#0c0f17"
  local bootsDark = cCol.bootsDark or "#06070a"

  local capeBase = cCol.capeBase or "#141021"
  local capeInner = cCol.capeInner or "#080a12"
  local capeEthereal = cCol.capeEthereal or "#6b21a8"
  local capeGlow = isPhaseActive and "rgba(243, 232, 255, 0.85)" or (cCol.capeGlow or "rgba(168, 85, 247, 0.45)")

  -- 0. Vacuum & Shadow Phase Phenomena (ground rift + rising embers)
  if isPhaseActive then
    vg.push()
    local intensity = phase.phaseIntensity
    local runePulse = math_sin(tFrame * 0.2) * 2.0 * intensity
    local riftRx = (17.0 + runePulse) * intensity
    local riftRy = (4.5 + runePulse * 0.25) * intensity

    if riftRx > 0.5 then
      local groundGlow = vg.radialGradient(0, 15.0, 1, 0, 15.0, riftRx + 6, {
        { 0.0, "#0d0b16dd" },
        { 0.6, "#3b126388" },
        { 0.9, "#38bdf833" },
        { 1.0, "#00000000" }
      })
      vg.setFillGradient(groundGlow)
      vg.fillEllipse(0, 15.0, riftRx + 6, riftRy + 3, 0)

      vg.setStrokeColor(vacuumCyan)
      vg.setLineWidth(1.3)
      vg.strokeEllipse(0, 15.0, riftRx, riftRy, 0)

      vg.setStrokeColor(gemPurpleBright)
      vg.setLineWidth(0.8)
      vg.setLineDash({ 3, 5 })
      vg.strokeEllipse(0, 15.0, riftRx * 0.75, riftRy * 0.75, tFrame * 0.04)
      vg.setLineDash(nil)

      drawVoidSeal(0, 15.0, 3.2 * intensity, "#f3e8ff")
    end

    for p = 0, 4 do
      local pPhase = (tFrame * 0.08 + p * 1.3) % 4
      local px = -9 + (p * 4.5) + math_sin(tFrame * 0.12 + p) * 3
      local py = 14 - pPhase * 7.5
      vg.setFillColor((p % 2 == 0) and vacuumCyanBright or gemPurpleBright)
      vg.fillRect(px, py, 1.2, 1.2)
    end
    vg.pop()
  end

  -- 1. Flowing Spectral Mantle (smooth layered tails anchored high at shoulders)
  vg.push()
  if useUpperTransform then
    vg.translate(bodyShiftX, 6)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  local cWave = math_abs(capeWave * 0.72)
  local fragmentStretch = isPhaseActive and (phase.phaseIntensity * 6.0) or 0
  local fragmentDrift = isPhaseActive and (math_sin(tFrame * 0.18) * 2.5 * phase.phaseIntensity) or 0

  -- Inner dark shadow lining
  vg.setFillColor(capeInner)
  vg.beginPath()
  vg.moveTo(-4.4, -4.6 + bob)
  vg.lineTo(0.8, -4.6 + bob)
  vg.quadraticCurveTo(-2.6, 5.2 + bob, -5.8 - cWave * 0.4 - fragmentDrift * 0.4, 15.8 + bob + fragmentStretch * 0.75)
  vg.quadraticCurveTo(-9.6 - cWave * 0.85, 16.4 + bob + fragmentStretch * 0.65, -13.6 - cWave * 1.0 - fragmentDrift, 12.6 + bob + fragmentStretch * 0.5)
  vg.quadraticCurveTo(-10.2 - cWave * 0.4, 4.0 + bob, -6.2, -3.2 + bob)
  vg.closePath()
  vg.fill()

  -- Outer spectral gradient mantle (2 flowing asymmetric tails)
  local capeGrad = vg.linearGradient(-4, -4.6 + bob, -11, 17.5 + bob + fragmentStretch, {
    { 0.0, capeBase },
    { 0.36, "#24163f" },
    { 0.74, "#4a1b78" },
    { 1.0, isPhaseActive and "#9333ea" or capeEthereal }
  })
  vg.setFillGradient(capeGrad)
  vg.beginPath()
  vg.moveTo(-3.8, -4.6 + bob)
  vg.lineTo(0.2, -4.6 + bob)
  vg.quadraticCurveTo(-2.4, 5.6 + bob, -4.8 - cWave * 0.35 - fragmentDrift * 0.4, 16.4 + bob + fragmentStretch * 0.85)
  vg.quadraticCurveTo(-7.2 - cWave * 0.5, 12.8 + bob, -8.8 - cWave * 0.65 - fragmentDrift * 0.6, 15.6 + bob + fragmentStretch * 0.65)
  vg.quadraticCurveTo(-11.4 - cWave * 0.85, 14.0 + bob, -13.4 - cWave * 0.95 - fragmentDrift * 0.8, 11.4 + bob + fragmentStretch * 0.45)
  vg.quadraticCurveTo(-9.6 - cWave * 0.4, 2.8 + bob, -6.0, -3.4 + bob)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(capeGlow)
  vg.setLineWidth(isPhaseActive and 1.25 or 0.85)
  vg.stroke()

  if isPhaseActive and phase.phaseIntensity > 0.2 then
    local fAlpha = phase.phaseIntensity * 0.75
    vg.setFillColor({ 168 / 255, 85 / 255, 247 / 255, fAlpha })
    vg.fillRect(-9.2 - cWave * 0.65 - fragmentDrift, 17.5 + bob + fragmentStretch * 0.7, 1.6, 2.8)
    vg.setFillColor({ 56 / 255, 189 / 255, 248 / 255, fAlpha * 0.9 })
    vg.fillRect(-13.0 - cWave * 0.9 - fragmentDrift * 1.1, 13.5 + bob + fragmentStretch * 0.5, 1.3, 2.3)
  end

  local ashY1 = 15.5 + bob + fragmentStretch * 0.5 - ((tFrame * 0.4) % 9)
  local ashY2 = 13.0 + bob + fragmentStretch * 0.4 - ((tFrame * 0.35 + 4) % 8)
  vg.setFillColor(isPhaseActive and vacuumCyanBright or "rgba(216, 180, 254, 0.80)")
  vg.fillRect(-8.2 - cWave * 0.55, ashY1, 1.1, 1.1)
  vg.setFillColor(isPhaseActive and vacuumCyan or "rgba(56, 189, 248, 0.70)")
  vg.fillRect(-11.8 - cWave * 0.8, ashY2, 0.95, 0.95)
  vg.pop()

  -- 2. Twin Crossed Dorsal Astral Blades ('X' Scabbards raised to match taller torso)
  local showDorsalBlades = true
  if state.showDorsalBlades ~= nil then
    showDorsalBlades = state.showDorsalBlades
  end
  if showDorsalBlades then
    vg.push()
    if useUpperTransform then
      vg.translate(bodyShiftX, 6)
      vg.rotate(bodyTilt)
      vg.translate(0, -6)
    end
    local bladeConfigs = {
      { ang = -0.65, xOff = -4.8, yOff = -5.4, isFront = false },
      { ang =  0.55, xOff = -2.8, yOff = -5.4, isFront = true }
    }
    for _, cfg in ipairs(bladeConfigs) do
      if bladesDrawn then
        vg.push()
        vg.translate(cfg.xOff, cfg.yOff + bob)
        vg.rotate(cfg.ang)
        vg.setFillColor(leatherDark)
        vg.fillRect(-1.5, -4, 3.0, 12)
        vg.setStrokeColor(silverPlate)
        vg.setLineWidth(0.7)
        vg.strokeRect(-1.5, -4, 3.0, 12)
        vg.setFillColor(state.evolvedSword and bladeEdgeGlow or gemPurple)
        vg.fillRect(-0.5, 0, 1.0, 4)
        vg.pop()
      else
        vg.push()
        vg.translate(cfg.xOff, cfg.yOff + bob)
        vg.rotate(cfg.ang)

        vg.setFillColor(state.evolvedSword and "#715017" or leatherDark)
        vg.fillRect(-1.6, -2.5, 3.2, 14)
        vg.setFillColor(silverPlate)
        vg.fillRect(-1.8, 8.5, 3.6, 2.5)
        vg.fillRect(-1.8, -2.5, 3.6, 1.2)

        vg.setFillColor(state.evolvedSword and bladeEdgeGlow or gemPurple)
        vg.fillRect(-0.6, 0.5, 1.2, 5.5)
        vg.setFillColor(gemPurpleBright)
        vg.fillRect(-0.3, 2.0, 0.6, 2.0)

        if isDetailed then
          drawVoidSeal(0, 5.5, 1.4, "#b9a4d0")
        end

        vg.setFillColor(silverPlate)
        vg.beginPath()
        vg.moveTo(-3.8, -2.8)
        vg.lineTo(3.8, -2.8)
        vg.lineTo(2.2, -4.0)
        vg.lineTo(-2.2, -4.0)
        vg.closePath()
        vg.fill()
        vg.setFillColor(silverHigh)
        vg.fillRect(-3.0, -3.4, 6.0, 0.7)

        vg.setFillColor(leatherDark)
        vg.fillRect(-1.2, -8.8, 2.4, 4.8)
        vg.setStrokeColor(silverHigh)
        vg.setLineWidth(0.6)
        vg.beginPath()
        vg.moveTo(-1.2, -7.6)
        vg.lineTo(1.2, -6.6)
        vg.moveTo(-1.2, -5.6)
        vg.lineTo(1.2, -4.6)
        vg.stroke()

        vg.push()
        vg.translate(0, -9.6)
        vg.rotate(math_pi / 4)
        vg.setFillColor(silverPlate)
        vg.fillRect(-1.6, -1.6, 3.2, 3.2)
        vg.setFillColor(gemPurple)
        vg.fillRect(-0.9, -0.9, 1.8, 1.8)
        vg.setFillColor("#ffffff")
        vg.fillRect(-0.4, -0.4, 0.8, 0.8)
        vg.pop()

        vg.pop()
      end
    end
    vg.pop()
  end

  -- Translucent spectral body pass (mask & eyes rendered afterwards at high contrast)
  vg.push()
  if isPhaseActive then
    vg.mulAlpha(phase.bodyAlpha)
  end

  -- 3. Longer Tapered Athletic Legs & Pointed Shinobi Tabi Boots (y = 5.4 to 15.2)
  local lSwing = legSwing * 0.34
  local legLeftX = -5.0 - lSwing
  local legRightX = 0.9 + lSwing

  for iLeg = 1, 2 do
    local lx = (iLeg == 1) and legLeftX or legRightX
    local isRightLeg = (iLeg == 2)
    -- Tapered shinobi trousers (4.0px top -> 3.0px ankle)
    vg.setFillColor(pantsCol)
    vg.fillPolygon({
      { lx, 5.4 + bob }, { lx + 4.0, 5.4 + bob },
      { lx + 3.5, 11.6 + bob }, { lx + 0.5, 11.6 + bob }
    })
    -- Subtle inner shadow facet
    vg.setFillColor(leatherDark)
    if isRightLeg then
      vg.fillPolygon({
        { lx + 2.7, 5.4 + bob }, { lx + 4.0, 5.4 + bob },
        { lx + 3.5, 11.6 + bob }, { lx + 2.5, 11.6 + bob }
      })
    else
      vg.fillPolygon({
        { lx, 5.4 + bob }, { lx + 1.3, 5.4 + bob },
        { lx + 1.5, 11.6 + bob }, { lx + 0.5, 11.6 + bob }
      })
    end
    -- Chamfered obsidian knee pad
    vg.setFillColor(obsidianMetal)
    vg.fillPolygon({
      { lx + 0.4, 8.4 + bob }, { lx + 3.6, 8.4 + bob },
      { lx + 3.3, 10.2 + bob }, { lx + 0.7, 10.2 + bob }
    })
    vg.setStrokeColor(silverPlate)
    vg.setLineWidth(0.5)
    vg.polyline({ { lx + 0.5, 8.5 + bob }, { lx + 3.5, 8.5 + bob } })
    -- Two subtle diagonal shin wraps
    vg.setStrokeColor("#5b67a8")
    vg.setLineWidth(0.65)
    vg.beginPath()
    vg.moveTo(lx + 0.5, 10.4 + bob); vg.lineTo(lx + 3.5, 11.1 + bob)
    vg.moveTo(lx + 0.6, 11.4 + bob); vg.lineTo(lx + 3.4, 10.6 + bob)
    vg.stroke()
    -- Pointed Shinobi Tabi boot (y = 11.2 to 15.2 exact!)
    vg.setFillGradient(mat.skinGradient(lx - 0.5, 11.2 + bob, 5.8, 4.0, "#080a10", "#161b28", "#2c3548"))
    vg.fillPolygon({
      { lx + 0.4, 11.2 + bob }, { lx + 3.6, 11.2 + bob },
      { lx + 4.7, 14.0 + bob }, { lx + 4.8, 15.2 + bob }, { lx - 0.4, 15.2 + bob }
    })
    -- Thin cuff collar & beveled silver toe cap
    vg.setFillColor(leatherMid)
    vg.fillRect(lx + 0.2, 11.1 + bob, 3.6, 0.8)
    vg.setFillColor(silverPlate)
    vg.fillPolygon({
      { lx + 2.8, 13.7 + bob }, { lx + 4.7, 14.0 + bob },
      { lx + 4.8, 15.2 + bob }, { lx + 2.6, 15.2 + bob }
    })
    vg.setFillColor(silverGlint)
    vg.fillRect(lx + 3.3, 14.0 + bob, 0.8, 0.45)
    -- Discreet tabi split toe notch
    vg.setFillColor(bootsDark)
    vg.fillRect(lx + 3.9, 14.5 + bob, 0.85, 0.7)
  end

  -- Rear Left Articulated Arm + Left Astral Dagger (behind torso, raised shoulder y = -3.8)
  local lsx, lsy = torsoToWorld(bodyShiftX, 0, bodyTilt, anim.rsxLocal, -3.8 + bob)
  local lhx, lhy = anim.lhx, anim.lhy + bob
  local lBend = (lhx > lsx) and 1 or -1
  drawKaelArm(lsx, lsy, lhx, lhy, 3.8, 3.9, lBend, leatherDark, leatherLight, bootsDark, obsidianMetal, silverPlate, bootsCol)
  if anim.drawL then
    daggerOptsScratch.isEvolved = not not state.evolvedSword
    daggerOptsScratch.isSpectral = isPhaseActive
    daggerOptsScratch.isDetailed = isDetailed
    daggerOptsScratch.inFlight = false
    vg.push()
    vg.translate(lhx, lhy)
    vg.rotate(anim.lAng)
    vg.scale(0.86, 0.86)
    M.drawDagger(cCol, daggerOptsScratch)
    vg.pop()
  end

  -- Upper body transform wrapper for torso, belt, rear pauldron & collar
  if useUpperTransform then
    vg.push()
    vg.translate(bodyShiftX, 6)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end

  -- 4. Sleek V-Taper Tactical Torso & 3 Refined Obsidian Chest Plates (y = -5.2 to 4.6)
  vg.setFillGradient(mat.skinGradient(-6.6, -5.2 + bob, 13.0, 9.8, leatherDark, leatherMid, "#343e52"))
  vg.fillPolygon({
    { -6.6, -5.2 + bob }, { 6.4, -5.2 + bob },
    { 4.6, 4.6 + bob }, { -4.8, 4.6 + bob }
  })
  -- Left shadow side for strong 2.5D volume
  vg.setFillColor(leatherDark)
  vg.fillPolygon({
    { -6.6, -5.2 + bob }, { -2.8, -5.2 + bob },
    { -2.4, 4.6 + bob }, { -4.8, 4.6 + bob }
  })
  mat.skinLine({ { 6.4, -5.2 + bob }, { 4.6, 4.6 + bob } }, leatherEdgeWear, 0.55)

  -- 3 clean slim V-chevron plates (convex left+right halves, well spaced)
  local chevrons = {
    { y = -3.4, h = 1.45, wLeft = 4.6, wRight = 4.0, apexX = 0.4, indent = 0.75 },
    { y = -1.1, h = 1.45, wLeft = 4.1, wRight = 3.6, apexX = 0.4, indent = 0.70 },
    { y =  1.2, h = 1.45, wLeft = 3.6, wRight = 3.1, apexX = 0.4, indent = 0.65 }
  }
  local plateGrad
  for _, chv in ipairs(chevrons) do
    plateGrad = mat.skinGradient(-4.5, chv.y + bob, 9.0, 1.5, "#0e101a", obsidianMetal, "#3a4659")
    vg.setFillGradient(plateGrad)
    vg.fillPolygon({
      { chv.apexX - chv.wLeft, chv.y + bob },
      { chv.apexX, chv.y + chv.indent + bob },
      { chv.apexX, chv.y + chv.indent + chv.h + bob },
      { chv.apexX - chv.wLeft, chv.y + chv.h + bob }
    })
    vg.setFillGradient(plateGrad)
    vg.fillPolygon({
      { chv.apexX, chv.y + chv.indent + bob },
      { chv.apexX + chv.wRight, chv.y + bob },
      { chv.apexX + chv.wRight, chv.y + chv.h + bob },
      { chv.apexX, chv.y + chv.indent + chv.h + bob }
    })
    -- Thin silver bevel on lit top-right edge + tiny central glint
    mat.skinLine({
      { chv.apexX, chv.y + chv.indent + bob },
      { chv.apexX + chv.wRight, chv.y + bob }
    }, silverPlate, 0.6)
    vg.setFillColor(silverGlint)
    vg.fillRect(chv.apexX - 0.35, chv.y + chv.indent + bob - 0.3, 0.7, 0.65)
  end

  -- Clean central violet energy seam + tiny sternum crystal
  mat.skinLine({ { 0.4, -3.6 + bob }, { 0.4, 3.6 + bob } }, gemPurple, 0.85)
  vg.setFillColor(vacuumCyan)
  vg.fillPolygon({
    { 0.4, -3.85 + bob }, { 1.1, -3.0 + bob },
    { 0.4, -2.15 + bob }, { -0.3, -3.0 + bob }
  })
  vg.setFillColor(gemPurpleBright)
  vg.fillRect(0.2, -3.2 + bob, 0.4, 0.4)

  -- 5. Clean Organized Tactical Belt, Short Tasset, Flask, 2 Diagonal Kunais & Slim Pouch
  -- Short left tactical tasset tying belt cleanly to thigh
  vg.setFillColor(leatherDark)
  vg.fillPolygon({
    { -5.2, 5.4 + bob }, { -1.6, 5.4 + bob },
    { -2.0, 8.4 + bob }, { -5.0, 8.0 + bob }
  })
  mat.skinLine({ { -5.0, 8.0 + bob }, { -2.0, 8.4 + bob } }, capeEthereal, 0.7)

  -- Sleek belt strap (y = 3.8..5.6, width -5.2..+5.0)
  vg.setFillColor(leatherDark)
  vg.fillRect(-5.2, 3.8 + bob, 10.2, 1.8)
  vg.setFillColor(silverPlate)
  vg.fillRect(-5.2, 3.8 + bob, 10.2, 0.4)

  -- Compact chamfered central buckle
  vg.setFillColor(obsidianMetal)
  vg.fillRect(-1.4, 3.6 + bob, 3.4, 2.2)
  vg.setStrokeColor(silverHigh)
  vg.setLineWidth(0.55)
  vg.strokeRect(-1.4, 3.6 + bob, 3.4, 2.2)
  vg.setFillColor(leatherDark)
  vg.fillRect(-0.5, 4.2 + bob, 1.6, 1.0)

  -- Compact Spectral Essence Flask at rear hip
  vg.push()
  vg.setFillColor(flaskGlass)
  drawRoundedRectPath(-5.9, 4.2 + bob, 2.2, 3.6, 0.65)
  vg.fill()
  vg.setStrokeColor(silverPlate)
  vg.setLineWidth(0.45)
  vg.stroke()
  local liquidPulse = math_sin(tFrame * 0.15) * 0.3
  vg.setFillColor(flaskLiquid)
  vg.fillRect(-5.55, 5.3 + bob + liquidPulse, 1.5, 2.15 - liquidPulse)
  vg.setFillColor(gemPurpleBright)
  vg.fillRect(-5.0, 5.8 + bob, 0.45, 0.45)
  vg.setFillColor(silverHigh)
  vg.fillRect(-5.5, 3.9 + bob, 1.4, 0.45)
  vg.pop()

  -- Two organized diagonal tactical kunais over left hip/thigh
  for _, kx in ipairs({ -3.4, -2.0 }) do
    vg.push()
    vg.translate(kx, 4.8 + bob)
    vg.rotate(0.14)
    vg.setStrokeColor(kunaiRing)
    vg.setLineWidth(0.6)
    vg.strokeCircle(0, 0, 0.52)
    vg.setFillColor(kunaiHilt)
    vg.fillRect(-0.28, 0.5, 0.56, 1.1)
    vg.setFillColor(obsidianMetal)
    vg.fillRect(-0.65, 1.6, 1.3, 0.38)
    vg.setFillColor(kunaiSteel)
    vg.fillPolygon({ { -0.65, 1.98 }, { 0.65, 1.98 }, { 0, 4.8 } })
    vg.setFillColor(kunaiSteelLight)
    vg.fillPolygon({ { 0, 1.98 }, { 0.65, 1.98 }, { 0, 4.8 } })
    vg.pop()
  end

  -- Slim dark tactical pouch on right hip
  vg.setFillColor(leatherDark)
  vg.fillRect(2.4, 4.4 + bob, 2.2, 2.4)
  vg.setFillColor(leatherMid)
  vg.fillPolygon({ { 2.4, 4.4 + bob }, { 4.6, 4.4 + bob }, { 3.5, 5.6 + bob } })
  vg.setFillColor(silverHigh)
  vg.fillRect(3.25, 5.1 + bob, 0.5, 0.5)

  -- 6. Refined Rear Raven Wing Pauldron (raised to y = -5.2)
  for feather = 0, 2 do
    local fx = -6.0 - feather * 1.55
    local fy = -4.2 + bob + feather * 0.72
    mat.skinPolygon({
      { fx + 1.0, fy - 1.2 },
      { fx - 1.6, fy - 0.5 },
      { fx - 1.2, fy + 2.7 },
      { fx + 0.6, fy + 0.8 }
    }, "#273040", "#7c8ba4", 0.45)
    mat.skinLine({ { fx - 0.1, fy - 0.2 }, { fx - 0.45, fy + 1.9 } }, "#b9c3d0", 0.35)
  end

  vg.setFillColor(obsidianMetal)
  vg.fillPolygon({
    { -5.2, -5.4 + bob }, { -8.8, -4.0 + bob },
    { -7.6, -2.4 + bob }, { -5.2, -3.1 + bob }
  })
  vg.setStrokeColor(silverPlate)
  vg.setLineWidth(0.75)
  vg.polyline({
    { -5.2, -5.4 + bob }, { -8.8, -4.0 + bob },
    { -7.6, -2.4 + bob }, { -5.2, -3.1 + bob }, { -5.2, -5.4 + bob }
  })
  vg.setFillColor(gemPurple)
  vg.fillCircle(-7.0, -3.7 + bob, 0.8)

  -- 7. Compact High Draped Collar (wraps neck without covering V-chest plates)
  vg.setFillColor(cowlFold)
  vg.beginPath()
  vg.moveTo(-5.2, -5.6 + bob)
  vg.quadraticCurveTo(-0.2, -4.2 + bob, 5.0, -5.4 + bob)
  vg.lineTo(4.2, -3.8 + bob)
  vg.quadraticCurveTo(0.0, -3.4 + bob, -4.2, -4.0 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(cowlShadow)
  vg.setLineWidth(0.8)
  vg.stroke()

  vg.setStrokeColor(cowlHigh)
  vg.setLineWidth(0.6)
  vg.beginPath()
  vg.moveTo(-3.6, -4.6 + bob)
  vg.quadraticCurveTo(0.4, -3.9 + bob, 4.0, -4.4 + bob)
  vg.stroke()

  if useUpperTransform then
    vg.pop()
  end

  -- 8. Anatomical 3/4 Predator-Beak Cowl & Shadow Cave (sculpted 0.85x0.87 scale)
  pushHeadTransform(bob, bodyShiftX, bodyTilt, headTilt)
  vg.setFillGradient(mat.skinGradient(-8, -16 + bob, 15, 10, cowlShadow, cowlBase, "#50445e"))
  vg.beginPath()
  vg.moveTo(-7.6, -4.2 + bob)
  vg.quadraticCurveTo(-9.6, -11.5 + bob, -6.5, -17.2 + bob)
  vg.quadraticCurveTo(-2.0, -19.6 + bob, 1.8, -18.8 + bob)
  vg.quadraticCurveTo(5.2, -17.8 + bob, 7.2, -13.2 + bob)
  vg.lineTo(5.2, -12.4 + bob)
  vg.quadraticCurveTo(6.6, -7.5 + bob, 5.2, -3.4 + bob)
  vg.lineTo(4.0, -1.8 + bob)
  vg.lineTo(-2.0, -1.8 + bob)
  vg.lineTo(-6.8, -2.2 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(cowlShadow)
  vg.beginPath()
  vg.moveTo(-7.6, -4.2 + bob)
  vg.quadraticCurveTo(-9.6, -11.5 + bob, -6.5, -17.2 + bob)
  vg.lineTo(-3.2, -16.0 + bob)
  vg.quadraticCurveTo(-5.5, -10.5 + bob, -4.5, -3.5 + bob)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(cowlShadow)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(-4.5, -16.5 + bob)
  vg.quadraticCurveTo(-1.0, -13.0 + bob, 0.5, -7.5 + bob)
  vg.stroke()

  vg.setStrokeColor(cowlHigh)
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(-3.5, -18.2 + bob)
  vg.quadraticCurveTo(1.5, -18.6 + bob, 6.8, -13.6 + bob)
  vg.stroke()

  vg.setStrokeColor(rimLightAstral)
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(-7.2, -4.8 + bob)
  vg.quadraticCurveTo(-9.2, -11.5 + bob, -6.2, -17.0 + bob)
  vg.stroke()

  mat.skinLine({ { -5.4, -16.3 + bob }, { -2.6, -17.1 + bob }, { 0.6, -15.3 + bob } }, "#857894", 0.45)
  if isDetailed then
    for stitch = 0, 4 do
      mat.skinLine({
        { -6.8 + stitch * 0.27, -13.8 + bob + stitch * 1.5 },
        { -6.2 + stitch * 0.27, -13.6 + bob + stitch * 1.5 }
      }, "#9c90ad88", 0.3)
    end
  end

  vg.setFillColor(cowlShadow)
  vg.beginPath()
  vg.moveTo(5.8, -12.8 + bob)
  vg.quadraticCurveTo(0.2, -15.5 + bob, -2.8, -10.5 + bob)
  vg.quadraticCurveTo(-1.8, -5.5 + bob, 1.8, -4.2 + bob)
  vg.quadraticCurveTo(4.8, -5.0 + bob, 5.6, -8.5 + bob)
  vg.closePath()
  vg.fill()
  vg.pop() -- end head cowl transform
  vg.pop() -- end spectral body alpha pass

  -- 9. Obsidian Phantom Half-Mask (high independent opacity during ULT)
  pushHeadTransform(bob, bodyShiftX, bodyTilt, headTilt)
  if isPhaseActive then
    vg.setAlpha(math_max(0.86, 1.0 - phase.phaseIntensity * 0.14))
  end

  vg.setFillGradient(mat.skinGradient(-1, -9 + bob, 6, 4, "#202233", maskFacetLight, "#687c91"))
  vg.beginPath()
  vg.moveTo(1.2, -9.2 + bob)
  vg.lineTo(4.8, -7.0 + bob)
  vg.lineTo(3.2, -5.4 + bob)
  vg.lineTo(-0.8, -7.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(maskBase)
  vg.beginPath()
  vg.moveTo(4.8, -7.0 + bob)
  vg.lineTo(3.6, -3.8 + bob)
  vg.lineTo(0.6, -4.4 + bob)
  vg.lineTo(-1.6, -5.8 + bob)
  vg.lineTo(-0.8, -7.0 + bob)
  vg.lineTo(3.2, -5.4 + bob)
  vg.closePath()
  vg.fill()

  mat.skinLine({ { 1.2, -9.2 + bob }, { 4.8, -7.0 + bob }, { 3.6, -3.8 + bob } }, leatherDark, 0.8)
  mat.skinLine({ { 1.8, -7.8 + bob }, { 3.8, -6.5 + bob }, { 2.4, -5.2 + bob } }, maskSilver, 0.7)

  if isDetailed then
    drawVoidSeal(0.6, -6.1 + bob, 0.85, "#c4d4e3")
  end
  mat.skinGem(3.1, -5.4 + bob, 0.6, "#44345b", "#afa4cd", "#8a97a8")

  vg.setFillColor(maskSilverBright)
  vg.fillRect(4.5, -7.2 + bob, 0.7, 0.7)
  vg.fillRect(3.4, -4.2 + bob, 0.8, 0.8)
  vg.pop() -- end half-mask head transform

  -- 10. Spectral Ember Eyes & Smoke Trail (100% alpha readability)
  pushHeadTransform(bob, bodyShiftX, bodyTilt, headTilt)
  if isPhaseActive then
    vg.setAlpha(1.0)
  end

  -- Rear shaded eye
  vg.setFillColor(eyeMist)
  vg.fillEllipse(-1.2, -10.2 + bob, 1.4, 1.0, -0.2)

  vg.setFillColor(eyeGlow)
  vg.beginPath()
  vg.moveTo(-2.0, -9.8 + bob)
  vg.lineTo(-0.6, -10.5 + bob)
  vg.lineTo(-0.8, -10.1 + bob)
  vg.lineTo(-1.8, -9.4 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(eyeGlowCyan)
  vg.fillRect(-1.4, -10.2 + bob, 0.7, 0.7)

  -- Dominant front eye
  vg.setFillColor(eyeMist)
  vg.fillEllipse(3.2, -10.2 + bob, 3.2, 2.2, 0.15)

  vg.setFillColor(eyeMistCyan)
  vg.fillEllipse(3.4, -10.1 + bob, 2.0, 1.3, 0.12)

  vg.setFillColor(eyeGlow)
  vg.beginPath()
  vg.moveTo(1.4, -10.8 + bob)
  vg.lineTo(4.8, -9.6 + bob)
  vg.lineTo(4.4, -9.0 + bob)
  vg.lineTo(1.8, -10.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(eyeGlowCyan)
  vg.beginPath()
  vg.moveTo(1.8, -10.5 + bob)
  vg.lineTo(4.2, -9.6 + bob)
  vg.lineTo(3.8, -9.2 + bob)
  vg.lineTo(2.0, -9.9 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(eyeCore)
  vg.beginPath()
  vg.moveTo(2.2, -10.4 + bob)
  vg.lineTo(3.8, -9.7 + bob)
  vg.lineTo(3.4, -9.4 + bob)
  vg.lineTo(2.4, -10.0 + bob)
  vg.closePath()
  vg.fill()

  -- Waving backward smoke ribbon
  local smokeSway = math_sin(tFrame * 0.16) * 1.5
  local smokeSway2 = math_cos(tFrame * 0.2) * 1.2

  vg.setStrokeColor(eyeMist)
  vg.setLineWidth(1.4)
  vg.beginPath()
  vg.moveTo(3.6, -9.6 + bob)
  vg.quadraticCurveTo(0.0, -11.5 + bob + smokeSway, -5.5, -13.0 + bob - smokeSway * 0.6)
  vg.quadraticCurveTo(-8.5, -14.2 + bob, -12.5, -15.5 + bob + smokeSway2)
  vg.stroke()

  vg.setStrokeColor(eyeMistCyan)
  vg.setLineWidth(0.8)
  vg.beginPath()
  vg.moveTo(3.2, -9.8 + bob)
  vg.quadraticCurveTo(0.2, -11.2 + bob + smokeSway * 0.7, -4.8, -12.5 + bob - smokeSway * 0.4)
  vg.stroke()

  local spkProg = ((tFrame * 0.35) % 8) / 8
  local spkX = -3.0 - spkProg * 9.0
  local spkY = -11.5 + bob - spkProg * 4.5 + math_sin(tFrame * 0.2) * 1.2
  vg.setFillColor((spkProg < 0.5) and vacuumCyanBright or gemPurpleBright)
  vg.fillRect(spkX, spkY, 1.1, 1.1)
  vg.pop()

  -- 11. Cold Vacuum Breath Puff (head space)
  local breathCycle = (tFrame * 0.075) % 1
  if breathCycle < 0.45 then
    pushHeadTransform(bob, bodyShiftX, bodyTilt, headTilt)
    local bProg = breathCycle / 0.45
    local bAlpha = (1 - bProg) * (isPhasing and 0.70 or 0.40)
    vg.setFillColor({ 216 / 255, 180 / 255, 254 / 255, bAlpha })
    vg.fillCircle(4.8 + bProg * 5.2, -6.2 + bob - bProg * 2.2, 0.8 + bProg * 1.8)

    vg.setFillColor({ 186 / 255, 230 / 255, 253 / 255, bAlpha * 0.8 })
    vg.fillCircle(4.6 + bProg * 4.0, -6.2 + bob - bProg * 1.8, 0.5 + bProg * 1.1)
    vg.pop()
  end

  -- 12. Front Right Articulated Arm -> Front Pauldron -> Forearm/Glove -> Right Astral Dagger
  vg.push()
  if isPhaseActive then
    vg.mulAlpha(phase.bodyAlpha)
  end
  local fsx, fsy = torsoToWorld(bodyShiftX, 0, bodyTilt, anim.fsxLocal, -3.8 + bob)
  local rhx, rhy = anim.rhx, anim.rhy + bob
  local rex, rey = solveElbow(fsx, fsy, rhx, rhy, 3.8, 3.9, 1)
  drawKaelUpperArm(fsx, fsy, rex, rey, leatherMid, leatherLight, leatherDark)

  vg.push()
  if useUpperTransform then
    vg.translate(bodyShiftX, 6)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  -- Slimmer refined front pauldron (doesn't overshadow the sculpted head)
  vg.setFillColor(obsidianMetal)
  vg.fillPolygon({
    { 3.2, -5.2 + bob }, { 7.6, -3.8 + bob },
    { 6.4, -1.2 + bob }, { 2.8, -2.6 + bob }
  })
  vg.setStrokeColor(silverPlate)
  vg.setLineWidth(0.8)
  vg.polyline({
    { 3.2, -5.2 + bob }, { 7.6, -3.8 + bob },
    { 6.4, -1.2 + bob }, { 2.8, -2.6 + bob }, { 3.2, -5.2 + bob }
  })
  mat.skinLine({ { 3.2, -5.2 + bob }, { 7.6, -3.8 + bob } }, silverHigh, 0.7)
  vg.setFillColor(gemPurple)
  vg.fillCircle(5.1, -3.1 + bob, 0.95)
  vg.setFillColor(gemPurpleBright)
  vg.fillRect(4.7, -3.45 + bob, 0.6, 0.6)
  vg.setFillColor("#ffffff")
  vg.fillRect(5.25, -3.6 + bob, 0.35, 0.35)
  vg.pop()

  drawKaelForearm(rex, rey, rhx, rhy, leatherMid, obsidianMetal, silverPlate, bootsCol)

  if anim.drawR then
    daggerOptsScratch.isEvolved = not not state.evolvedSword
    daggerOptsScratch.isSpectral = isPhaseActive
    daggerOptsScratch.isDetailed = isDetailed
    daggerOptsScratch.inFlight = false
    vg.push()
    vg.translate(rhx, rhy)
    vg.rotate(anim.rAng)
    vg.scale(0.86, 0.86)
    M.drawDagger(cCol, daggerOptsScratch)
    vg.pop()
  end
  vg.pop()

  -- 13. Tapered Curved Slash Ribbons (Beat 1 downward, Beat 2 upward)
  if anim.slash1Alpha > 0.02 then
    local sweep1 = -1.15 + (0.85 - (-1.15)) * clamp(anim.slash1Prog, 0.15, 1.0)
    if state.evolvedSword and not isPhaseActive then
      drawTaperedSlashArc(4, -2.0 + bob, 17.5, 11.5, -1.15, sweep1, 241 / 255, 196 / 255, 15 / 255, 1.0, 0.99, 0.85, anim.slash1Alpha)
    else
      drawTaperedSlashArc(4, -2.0 + bob, 17.5, 11.5, -1.15, sweep1, 168 / 255, 85 / 255, 247 / 255, 1.0, 0.96, 1.0, anim.slash1Alpha)
    end
  end
  if anim.slash2Alpha > 0.02 then
    local sweep2 = 0.95 + (-1.05 - 0.95) * clamp(anim.slash2Prog, 0.15, 1.0)
    if state.evolvedSword and not isPhaseActive then
      drawTaperedSlashArc(5, -2.0 + bob, 17.0, 11.2, 0.95, sweep2, 241 / 255, 196 / 255, 15 / 255, 1.0, 0.99, 0.85, anim.slash2Alpha)
    else
      drawTaperedSlashArc(5, -2.0 + bob, 17.0, 11.2, 0.95, sweep2, 56 / 255, 189 / 255, 248 / 255, 0.96, 0.92, 1.0, anim.slash2Alpha)
    end
  end
end

return M
