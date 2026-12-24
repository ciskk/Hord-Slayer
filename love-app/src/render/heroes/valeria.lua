-- Valéria (ALCHEMIST) procedural GPU vector renderer — Alquimista Arcano-Steampunk Refinada.
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local valeriaUlt = require("src.render.valeriaUlt")

local math_sin = math.sin
local math_cos = math.cos
local math_atan2 = math.atan2
local math_abs = math.abs
local math_sqrt = math.sqrt
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

-- Pre-allocated scratch buffers (zero per-frame allocations)
local armSegPts = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local braidPts = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local animOut = {}
local flaskOptsScratch = {}

-- Pre-compiled gradients for unified Erlenmeyer flask & materials
local FLASK_GLASS_STOPS = vg.compileStops({
  { 0.0, "#30414c" },
  { 0.2, "#c6dce3" },
  { 0.38, "#3d3852" },
  { 0.78, "#27263d" },
  { 1.0, "#cbe6e0" }
})
local FLASK_BRASS_STOPS = vg.compileStops({
  { 0.0, "#7c5145" },
  { 0.4, "#f5cd79" },
  { 1.0, "#9e6b48" }
})
local FLASK_LIQ_NORMAL = vg.compileStops({
  { 0.0, "#ebb4f7" },
  { 0.3, "#9b59b6" },
  { 1.0, "#4a1d5c" }
})
local FLASK_LIQ_EVOLVED = vg.compileStops({
  { 0.0, "#e6d6ff" },
  { 0.3, "#8b7cf6" },
  { 1.0, "#3e2a7a" }
})
local FLASK_LIQ_VOLATILE = vg.compileStops({
  { 0.0, "#f7caff" },
  { 0.28, "#d946ef" },
  { 1.0, "#5b1a75" }
})
local FLASK_HALO_NORMAL = vg.compileStops({
  { 0.0, "rgba(155, 89, 182, 0.45)" },
  { 1.0, "rgba(155, 89, 182, 0)" }
})
local FLASK_HALO_EVOLVED = vg.compileStops({
  { 0.0, "rgba(162, 155, 254, 0.52)" },
  { 1.0, "rgba(162, 155, 254, 0)" }
})
local FLASK_HALO_VOLATILE = vg.compileStops({
  { 0.0, "rgba(224, 86, 253, 0.58)" },
  { 1.0, "rgba(133, 61, 181, 0)" }
})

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

-- Tapered arm segment with lit top edge (-normal) and lower shadow/trim (+normal)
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

local function drawValeriaUpperArm(sx, sy, ex, ey, coatCol, coatHigh, coatDark)
  drawArmSegment(sx, sy, ex, ey, 1.75, 1.55, coatCol, coatHigh, coatDark)
end

local function drawValeriaForearm(ex, ey, hx, hy, coatCol, leatherCol, leatherDark, brassCol, brassBright)
  vg.setFillColor(coatCol)
  vg.fillCircle(ex, ey, 1.55, 8)
  local dx = hx - ex
  local dy = hy - ey
  local len = math_sqrt(dx * dx + dy * dy)
  if len > 1.0 then
    local ux, uy = dx / len, dy / len
    local wx, wy = hx - ux * 0.8, hy - uy * 0.8
    drawArmSegment(ex, ey, wx, wy, 1.55, 1.75, leatherCol, "#4a3525", leatherDark)
    local cx0, cy0 = ex + ux * (len * 0.25), ey + uy * (len * 0.25)
    local cx1, cy1 = ex + ux * (len * 0.45), ey + uy * (len * 0.45)
    drawArmSegment(cx0, cy0, cx1, cy1, 1.85, 1.85, brassCol, brassBright, leatherDark)
  else
    drawArmSegment(ex, ey, hx, hy, 1.55, 1.75, leatherCol, "#4a3525", leatherDark)
  end
  vg.setFillColor(leatherCol)
  vg.fillCircle(hx, hy, 1.4, 8)
  vg.setFillColor(brassBright)
  vg.fillCircle(hx + 0.3, hy - 0.3, 0.35, 6)
end

local function drawDistillationMark(x, y, size, color)
  vg.push()
  vg.translate(x, y)
  vg.scale(size, size)
  vg.setStrokeColor(color)
  vg.setLineWidth(0.75)
  vg.beginPath()
  vg.moveTo(0, -3.5)
  vg.lineTo(2.7, 2.2)
  vg.lineTo(-2.7, 2.2)
  vg.closePath()
  vg.moveTo(0, 2.2)
  vg.lineTo(0, 4.4)
  vg.stroke()
  vg.pop()
end

-- Unified Alchemical Erlenmeyer Flask with Brass Harness (center at (0,0), neck top at y=-6.0, base y=+5.5).
-- Fast stencil-free rendering reused across Valéria's hand, ULT, Altar preview, and POTION projectiles.
function M.drawFlask(opts)
  opts = opts or {}
  local tFrame = opts.tFrame or 0
  local isEvolved = not not opts.isEvolved
  local isVolatile = not not opts.isVolatile
  local pressure = opts.pressure or (isVolatile and 1 or 0)
  local isDetailed = not not opts.isDetailed
  local inFlight = not not opts.inFlight

  -- Soft halo glow for volatile ULT or in-flight projectile
  if isVolatile or inFlight then
    local haloStops = isVolatile and FLASK_HALO_VOLATILE or (isEvolved and FLASK_HALO_EVOLVED or FLASK_HALO_NORMAL)
    local haloR = isVolatile and 10.0 or 8.5
    vg.push()
    if isVolatile then
      vg.mulAlpha(math_max(0.35, pressure))
    end
    vg.setFillGradient(vg.radialGradientCompiled(0, 1.0, 1.0, 0, 1.0, haloR, haloStops))
    vg.fillCircle(0, 1.0, haloR, 14)
    vg.pop()
  end

  -- Conical Erlenmeyer glass body (convex decomposition: neck + body trapezoid)
  local glassGrad = vg.linearGradientCompiled(-5.4, -2.0, 5.4, 3.0, FLASK_GLASS_STOPS)
  vg.setFillGradient(glassGrad)
  vg.fillPolygon({ { -1.8, -6.0 }, { 1.8, -6.0 }, { 1.8, -3.5 }, { -1.8, -3.5 } })
  vg.setFillGradient(glassGrad)
  vg.fillPolygon({
    { -1.8, -3.5 }, { 1.8, -3.5 },
    { 5.4, 3.8 }, { 4.0, 5.5 }, { -4.0, 5.5 }, { -5.4, 3.8 }
  })

  -- Inner reagent liquid conforming tightly to conical wall (zero stencil clip overhead)
  local slosh = math_sin(tFrame * (isVolatile and 0.19 or 0.13)) * (isVolatile and 0.55 or 0.35)
  local liqStops = isVolatile and FLASK_LIQ_VOLATILE or (isEvolved and FLASK_LIQ_EVOLVED or FLASK_LIQ_NORMAL)
  vg.setFillGradient(vg.linearGradientCompiled(0, -1.0, 0, 5.2, liqStops))
  vg.fillPolygon({
    { -3.15, -0.4 + slosh }, { 3.15, -0.4 - slosh },
    { 4.7, 3.7 }, { 3.6, 4.9 }, { -3.6, 4.9 }, { -4.7, 3.7 }
  })

  -- Luminous meniscus & rising bubbles
  vg.setStrokeColor(isVolatile and "#f7d4ff" or (isEvolved and "#ece6ff" or "#f0cfff"))
  vg.setLineWidth(0.6)
  vg.beginPath()
  vg.moveTo(-3.0, -0.4 + slosh)
  vg.lineTo(3.0, -0.4 - slosh)
  vg.stroke()

  if isDetailed or isVolatile then
    local bCount = isVolatile and 4 or 2
    vg.setFillColor(1, 1, 1, 0.85)
    for bi = 0, bCount - 1 do
      local bp = ((tFrame * 0.025 + bi * 0.27) % 1)
      local bx = math_sin(bi * 2.3 + 0.6) * (2.2 * (1 - bp * 0.35))
      local by = 4.3 - bp * 4.2
      vg.fillCircle(bx, by, 0.32 + (bi % 2) * 0.16, 6)
    end
  end

  -- Left glass specular highlight + rim outline
  vg.setStrokeColor("#dce8ef")
  vg.setLineWidth(0.62)
  vg.beginPath()
  vg.moveTo(-1.8, -6.0); vg.lineTo(1.8, -6.0); vg.lineTo(1.8, -3.5)
  vg.lineTo(5.4, 3.8); vg.lineTo(4.0, 5.5); vg.lineTo(-4.0, 5.5)
  vg.lineTo(-5.4, 3.8); vg.lineTo(-1.8, -3.5); vg.closePath()
  vg.stroke()

  vg.setStrokeColor(1, 1, 1, 0.88)
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(-2.8, -1.6); vg.lineTo(-4.4, 3.4)
  vg.moveTo(4.6, 3.7); vg.lineTo(4.1, 4.5)
  vg.stroke()

  -- Brass neck collar, cork stopper & side harness bands
  local brassGrad = vg.linearGradientCompiled(-4.5, 0, 4.5, 1.0, FLASK_BRASS_STOPS)
  vg.setFillColor("#8b5a2b")
  vg.fillRect(-1.6, -7.8, 3.2, 2.0)
  vg.setFillColor("#a97441")
  vg.fillRect(-1.2, -7.5, 1.0, 1.5)
  vg.setFillGradient(brassGrad)
  vg.fillRect(-2.4, -5.8, 4.8, 1.2)
  vg.setStrokeColor("#d4a373")
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(-2.0, -3.8); vg.lineTo(-4.7, 3.8); vg.lineTo(-3.7, 5.4)
  vg.lineTo(3.7, 5.4); vg.lineTo(4.7, 3.8); vg.lineTo(2.0, -3.8)
  vg.stroke()

  -- Discrete alchemical distillation mark & right graduation ticks
  if isDetailed or isVolatile then
    drawDistillationMark(0.2, 1.7, 0.44, "#f9dfba")
  end
  if isDetailed then
    vg.setStrokeColor(0.95, 0.88, 0.78, 0.65)
    vg.setLineWidth(0.3)
    vg.beginPath()
    for ti = 0, 2 do
      local ty = 0.4 + ti * 1.35
      local tx = 2.4 + ti * 0.35
      vg.moveTo(tx, ty); vg.lineTo(tx + 0.85, ty)
    end
    vg.stroke()
  end
end

-- 3-phase IK flask throw evaluator (zero allocations)
local function evalValeriaThrow(opts, state, isThrowing, isOvercharged, isMoving, walkCycle, tFrame, out)
  out = out or animOut
  local throwP = -1
  if opts.throwProgress ~= nil and opts.throwProgress >= 0 then
    throwP = clamp(opts.throwProgress, 0, 1)
  elseif state and state.throwProgress ~= nil and state.throwProgress >= 0 then
    throwP = clamp(state.throwProgress, 0, 1)
  elseif isThrowing then
    throwP = 0.30
  end

  local bodyShiftX = 0
  local bodyTilt = isMoving and 0.04 or 0
  local rhx = 8.6 + (isMoving and math_sin(walkCycle) * 1.0 or 0)
  local rhy = 2.4 + (isMoving and math_abs(math_cos(walkCycle)) * 0.5 or math_sin(tFrame * 0.06) * 0.35)
  local lhx = -7.6 - (isMoving and math_sin(walkCycle) * 1.0 or 0)
  local lhy = 3.2
  local holdFlask = true
  local flaskScale = 0.86
  local flaskAngle = 0.06 + math_sin(tFrame * 0.06) * 0.04
  local releaseDroplets = 0

  if throwP >= 0 then
    if throwP < 0.32 then
      -- Phase 1: Windup
      local u = throwP / 0.32
      local e = 1 - (1 - u) ^ 2
      bodyShiftX = -1.1 * e
      bodyTilt = -0.08 * e
      rhx = 8.6 + (7.6 - 8.6) * e
      rhy = 2.4 + (-4.8 - 2.4) * e
      lhx = -7.6 + (-6.6 - (-7.6)) * e
      lhy = 3.2 + (0.8 - 3.2) * e
      holdFlask = true
      flaskScale = 0.88
      flaskAngle = 0.06 + (-0.52 - 0.06) * e
    elseif throwP < 0.62 then
      -- Phase 2: Whip & Release (hand empties at throwP >= 0.36)
      local u = (throwP - 0.32) / 0.30
      local e = 1 - (1 - u) ^ 2.4
      bodyShiftX = -1.1 + (1.6 - (-1.1)) * e
      bodyTilt = -0.08 + (0.10 - (-0.08)) * e
      rhx = 7.6 + (13.0 - 7.6) * e
      rhy = -4.8 + (-3.0 - (-4.8)) * e
      lhx = -6.6 + (-8.8 - (-6.6)) * e
      lhy = 0.8 + (3.6 - 0.8) * e
      holdFlask = (throwP < 0.36)
      flaskScale = 0.88
      flaskAngle = -0.52 + (0.45 - (-0.52)) * e
      releaseDroplets = (throwP >= 0.36) and math_sin(clamp((throwP - 0.36) / 0.26, 0, 1) * math_pi) or 0
    else
      -- Phase 3: Follow-through & Draw Fresh Flask
      local u = (throwP - 0.62) / 0.38
      local e = 0.5 - 0.5 * math_cos(u * math_pi)
      bodyShiftX = 1.6 * (1 - e)
      bodyTilt = 0.10 * (1 - e)
      rhx = 13.0 + (8.6 - 13.0) * e
      rhy = -3.0 + (2.4 - (-3.0)) * e + 1.4 * math_sin(u * math_pi)
      lhx = -8.8 + (-7.6 - (-8.8)) * e
      lhy = 3.6 + (3.2 - 3.6) * e
      holdFlask = (throwP >= 0.80)
      flaskScale = holdFlask and (0.35 + 0.51 * clamp((throwP - 0.80) / 0.20, 0, 1)) or 0
      flaskAngle = 0.06
    end
  elseif isOvercharged then
    bodyShiftX = -0.6
    bodyTilt = -0.06
    rhx = 11.4
    rhy = -4.6 + math_sin(tFrame * 0.08) * 0.5
    lhx = -8.6
    lhy = -0.6 + math_cos(tFrame * 0.07) * 0.4
    holdFlask = true
    flaskScale = 0.96
    flaskAngle = -0.14 + math_sin(tFrame * 0.06) * 0.04
  end

  out.throwP = throwP
  out.bodyShiftX = bodyShiftX
  out.bodyTilt = bodyTilt
  out.rhx = rhx
  out.rhy = rhy
  out.lhx = lhx
  out.lhy = lhy
  out.holdFlask = holdFlask
  out.flaskScale = flaskScale
  out.flaskAngle = flaskAngle
  out.releaseDroplets = releaseDroplets
  return out
end

local function drawBraidSegment(x0, y0, x1, y1, w0, w1, hairBase, hairMid, hairHigh)
  local dx, dy = x1 - x0, y1 - y0
  local len = math_sqrt(dx * dx + dy * dy)
  if len < 0.25 then return end
  local nx, ny = -dy / len, dx / len
  armSegPts[1][1], armSegPts[1][2] = x0 + nx * w0, y0 + ny * w0
  armSegPts[2][1], armSegPts[2][2] = x1 + nx * w1, y1 + ny * w1
  armSegPts[3][1], armSegPts[3][2] = x1 - nx * w1, y1 - ny * w1
  armSegPts[4][1], armSegPts[4][2] = x0 - nx * w0, y0 - ny * w0
  vg.setFillColor(hairBase)
  vg.fillPolygon(armSegPts)

  armSegPts[1][1], armSegPts[1][2] = x0 - nx * (w0 * 0.85), y0 - ny * (w0 * 0.85)
  armSegPts[2][1], armSegPts[2][2] = x1 - nx * (w1 * 0.85), y1 - ny * (w1 * 0.85)
  armSegPts[3][1], armSegPts[3][2] = x1 + nx * (w1 * 0.1), y1 + ny * (w1 * 0.1)
  armSegPts[4][1], armSegPts[4][2] = x0 + nx * (w0 * 0.1), y0 + ny * (w0 * 0.1)
  vg.setFillColor(hairMid)
  vg.fillPolygon(armSegPts)

  vg.setStrokeColor(hairHigh)
  vg.setLineWidth(0.45)
  vg.beginPath()
  vg.moveTo(x0 - nx * (w0 * 0.35), y0 - ny * (w0 * 0.35))
  vg.lineTo(x1 - nx * (w1 * 0.35), y1 - ny * (w1 * 0.35))
  vg.stroke()
end

local function drawBrassBraidRing(cx, cy, ang, halfW, brassCol, brassBright, brassDark)
  vg.push()
  vg.translate(cx, cy)
  vg.rotate(ang)
  vg.setFillColor(brassCol)
  vg.fillRect(-0.85, -halfW, 1.7, halfW * 2)
  vg.setFillColor(brassBright)
  vg.fillRect(-0.55, -halfW * 0.78, 0.85, halfW * 0.9)
  vg.setStrokeColor(brassDark)
  vg.setLineWidth(0.35)
  vg.strokeRect(-0.85, -halfW, 1.7, halfW * 2)
  vg.pop()
end

function M.draw(charDef, state, opts)
  opts = opts or {}
  state = state or {}

  local bob = opts.bob or 0
  local legSwing = opts.legSwing or 0
  local tFrame = opts.tFrame or 0
  local isMoving = opts.isMoving or false
  local walkCycle = opts.walkCycle or 0
  local scale = opts.scale or 1
  local isThrowing = opts.isThrowing or false
  local isAlchemistSkill = opts.isAlchemistSkill or false
  local alchemistSkillTimer = opts.alchemistSkillTimer or 0

  local cCol = (charDef and charDef.color) or {}
  local coatCol = cCol.coat or "#112920"
  local coatDark = cCol.coatDark or "#081611"
  local coatLight = cCol.coatLight or "#165b45"
  local coatHigh = cCol.coatHighlight or "#1d6f54"
  local trimGold = cCol.trimGold or "#f39c12"
  local brassCol = cCol.brass or "#d4a373"
  local brassBright = cCol.brassBright or "#f5cd79"
  local brassDark = cCol.brassDark or "#8a5d3b"
  local brassGlint = cCol.brassGlint or "#ffffff"
  local copperCol = cCol.copper or "#b87333"
  local copperLight = cCol.copperLight or "#d98845"
  local leatherCol = cCol.leather or "#2c1e18"
  local leatherDark = cCol.leatherDark or "#17100d"
  local leatherStitch = cCol.leatherStitch or "#4a3525"
  local hairBase = cCol.hair or "#3a134a"
  local hairMid = cCol.hairMid or "#6a258a"
  local hairHigh = cCol.hairHighlight or "#a55eea"
  local skinTone = cCol.skin or "#fae1cb"
  local skinShadow = cCol.skinShadow or "#e0b08a"
  local eyeCol = cCol.eyeGlow or "#00ffcc"
  local lensCol = cCol.lens or "#00ffcc"
  local acidBase = state.evolvedPotion and (cCol.acidEvolved or "#a29bfe") or (cCol.acid or "#9b59b6")
  local acidGlow = state.evolvedPotion and (cCol.acidEvolvedGlow or "#e056fd") or (cCol.acidGlow or "#d6a2e8")
  local reagentPurple = cCol.reagentPurple or "#8e44ad"
  local reagentAmber = cCol.reagentAmber or "#f39c12"

  local hairSway = isMoving and (math_sin(walkCycle) * 3.8) or (math_sin(tFrame * 0.08) * 1.4)
  local coatSway = isMoving and (math_sin(walkCycle * 1.1) * 3.0) or (math_sin(tFrame * 0.07) * 1.2)
  local isOvercharged = isAlchemistSkill or (alchemistSkillTimer > 0)
  local pressure = valeriaUlt.getValeriaPressure(alchemistSkillTimer, isAlchemistSkill)
  local isDetailed = scale >= 1.5
  local velvetMaterial = mat.skinGradient(-12, bob, 21, 10, coatDark, coatLight, "#4c8a6f")
  local agedBrass = mat.skinGradient(-8, -5 + bob, 16, 8, brassDark, brassCol, "#e4c997")

  local anim = evalValeriaThrow(opts, state, isThrowing, isOvercharged, isMoving, walkCycle, tFrame, animOut)
  local bodyShiftX = anim.bodyShiftX
  local bodyTilt = anim.bodyTilt
  local useUpperTransform = (bodyShiftX ~= 0 or bodyTilt ~= 0)

  -- 0. Caustic Rim Light
  vg.push()
  vg.setStrokeColor(isOvercharged and "rgba(224, 86, 253, 0.65)" or "rgba(155, 89, 182, 0.36)")
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(-6, 2 + bob)
  vg.lineTo(-13.5 - math_abs(coatSway * 0.9), 15.5 + bob)
  vg.lineTo(-7.5 - math_abs(coatSway * 0.5), 17.5 + bob)
  vg.stroke()
  vg.pop()

  -- 1. Volatile Reagent ULT ground seal + rear vapor
  if isOvercharged then
    valeriaUlt.drawValeriaSeal(tFrame, pressure, isDetailed)
    valeriaUlt.drawValeriaVapor(tFrame, bob, pressure, false, state.effectHeadroom)
  end

  -- 2. Posterior viridian tailcoat
  if useUpperTransform then
    vg.push()
    vg.translate(bodyShiftX, 6)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  vg.setFillColor(coatDark)
  vg.beginPath()
  vg.moveTo(-5, 2 + bob)
  vg.lineTo(-13.5 - math_abs(coatSway * 0.9), 15.5 + bob)
  vg.lineTo(-7.5 - math_abs(coatSway * 0.5), 17.5 + bob)
  vg.lineTo(-2, 15.5 + bob)
  vg.lineTo(3, 2 + bob)
  vg.closePath()
  vg.fill()

  local function buildOuterCoatPath()
    vg.beginPath()
    vg.moveTo(-5, 1 + bob)
    vg.lineTo(-11.8 - math_abs(coatSway * 0.85), 14.5 + bob)
    vg.lineTo(-6.8 - math_abs(coatSway * 0.5), 16.5 + bob)
    vg.lineTo(-2, 14.5 + bob)
    vg.lineTo(3, 1 + bob)
    vg.closePath()
  end

  vg.setFillGradient(velvetMaterial)
  buildOuterCoatPath()
  vg.fill()

  valeriaUlt.drawValeriaReactiveCloth(function()
    buildOuterCoatPath()
    vg.fill()
  end, tFrame, pressure, isDetailed, bob, coatSway)

  vg.setFillColor(coatHigh)
  vg.beginPath()
  vg.moveTo(-4, 2 + bob)
  vg.lineTo(-9.8 - math_abs(coatSway * 0.75), 13.5 + bob)
  vg.lineTo(-5.8 - math_abs(coatSway * 0.4), 14.6 + bob)
  vg.lineTo(-2, 12.6 + bob)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(brassCol)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.moveTo(-11.8 - math_abs(coatSway * 0.85), 14.5 + bob)
  vg.lineTo(-6.8 - math_abs(coatSway * 0.5), 16.5 + bob)
  vg.lineTo(-2, 14.5 + bob)
  vg.stroke()

  mat.skinSprig(-7.8 - math_abs(coatSway * 0.5), 13.6 + bob, 7.2, 0.24, "#cbb986", isDetailed)
  vg.setFillColor(brassGlint)
  vg.fillRect(-7.2 - math_abs(coatSway * 0.5), 15.8 + bob, 1.0, 1.0)

  -- 3. Dorsal Alembic Tank, Copper Coil & Manometer (shifted slightly out for crisp readability)
  vg.push()
  vg.translate(-8.0, -2.5 + bob)

  vg.setFillColor(leatherDark)
  vg.fillRect(-2.2, -5.5, 4.4, 15.0)
  vg.setFillColor(brassCol)
  vg.fillRect(-1.8, -4.5, 1.0, 1.0)
  vg.fillRect(-1.8, 7.5, 1.0, 1.0)

  vg.setFillColor("rgba(12, 25, 20, 0.94)")
  vg.beginPath()
  vg.roundRectPath(-3.5, -6.5, 6.2, 16.0, 2)
  vg.fill()
  vg.setStrokeColor(brassCol)
  vg.setLineWidth(1.1)
  vg.stroke()

  local slosh = math_sin(tFrame * 0.15) * 1.0
  vg.clip(function()
    vg.beginPath()
    vg.roundRectPath(-3.0, -1.5, 5.2, 10.5, { 0, 0, 1.5, 1.5 })
    vg.fill()
  end, function()
    vg.setFillColor(acidBase)
    vg.fillRect(-3.5, -1.2 + slosh, 6.2, 11.5)

    vg.setStrokeColor(acidGlow)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(-3.5, -1.2 + slosh)
    vg.lineTo(2.7, -1.2 - slosh * 0.6)
    vg.stroke()

    local b1Y = 8.0 - ((tFrame * 0.32) % 9.5)
    local b2Y = 8.5 - (((tFrame + 14) * 0.24) % 9.5)
    local b3Y = 7.5 - (((tFrame + 28) * 0.38) % 9.5)
    vg.setFillColor("#ffffff")
    vg.fillCircle(-1.2, b1Y, 0.8)
    vg.fillCircle(0.8, b2Y, 0.6)
    vg.fillCircle(-0.2, b3Y, 0.5)
  end)

  vg.setStrokeColor("rgba(255, 255, 255, 0.75)")
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(-2.6, -5.2)
  vg.lineTo(-2.6, 8.2)
  vg.stroke()

  vg.setStrokeColor(copperCol)
  vg.setLineWidth(1.3)
  vg.beginPath()
  vg.moveTo(-3.2, -3.5); vg.lineTo(-4.5, -2.5); vg.lineTo(-3.2, -1.5)
  vg.moveTo(-3.2, 0.5);  vg.lineTo(-4.5, 1.5);  vg.lineTo(-3.2, 2.5)
  vg.moveTo(-3.2, 4.5);  vg.lineTo(-4.5, 5.5);  vg.lineTo(-3.2, 6.5)
  vg.stroke()

  for _, jointY in ipairs({ -3.5, 0.5, 4.5 }) do
    mat.skinLine({ { -3.4, jointY - 0.3 }, { -2.8, jointY + 0.3 } }, "#6d9c85", 0.75)
    mat.skinLine({ { -4.5, jointY + 1 }, { -4, jointY + 1.5 } }, "#f0c393", 0.35)
  end
  if isDetailed then
    for tick = 0, 4 do
      mat.skinLine({ { 0.8, -4 + tick * 2 }, { 1.6, -4 + tick * 2 } }, "#e2dace99", 0.3)
    end
  end

  -- Brass Pressure Gauge (Manometer)
  vg.setFillColor(brassCol)
  vg.beginPath(); vg.arc(3.0, 1.0, 2.8, 0, TAU); vg.fill()
  vg.setStrokeColor(brassDark); vg.setLineWidth(0.8); vg.stroke()
  vg.setFillColor("#ffffff"); vg.fillCircle(3.0, 1.0, 2.0)
  vg.setStrokeColor("#e74c3c"); vg.setLineWidth(0.6)
  vg.beginPath(); vg.arc(3.0, 1.0, 1.5, -math_pi * 0.4, 0); vg.stroke()
  local needleVibe = math_sin(tFrame * 0.4) * 0.15
  local needleAng = isOvercharged and (-math_pi * 0.2 + needleVibe * 2.5) or (-math_pi * 0.75 + math_sin(tFrame * 0.1) * 0.5 + needleVibe)
  vg.setStrokeColor(isOvercharged and "#c0392b" or "#2c1e18"); vg.setLineWidth(0.8)
  vg.beginPath(); vg.moveTo(3.0, 1.0); vg.lineTo(3.0 + math_cos(needleAng) * 1.6, 1.0 + math_sin(needleAng) * 1.6); vg.stroke()
  vg.setFillColor(brassCol); vg.fillRect(2.7, 0.7, 0.6, 0.6)

  -- Exhaust Chimney
  vg.setFillColor(brassCol); vg.fillRect(-2.0, -9.0, 2.8, 3.0)
  vg.setFillColor(brassBright); vg.fillRect(-2.6, -10.0, 4.0, 1.3)
  vg.setFillColor(brassGlint); vg.fillRect(-2.0, -9.8, 2.8, 0.6)

  valeriaUlt.drawValeriaPressureRig(tFrame, pressure, isDetailed)

  if not isOvercharged then
    for st = 1, 2 do
      local stProg = (tFrame * 0.09 + st * 0.45) % 1
      local stX = -1.2 - (stProg * 6.5)
      local stY = -10.5 - (stProg * 8.5)
      vg.setFillColor({ 155 / 255, 89 / 255, 182 / 255, (1 - stProg) * 0.38 })
      vg.fillCircle(stX, stY, 1.5 + stProg * 3.0)
    end
  end
  vg.pop()
  if useUpperTransform then
    vg.pop()
  end

  -- 4. Tapered Legs & Sculpted Expedition Boots (soleY = 16.0 exact!)
  local legLeftX = -5.4 - legSwing * 0.34
  local legRightX = 1.2 + legSwing * 0.34
  for _, lx in ipairs({ legLeftX, legRightX }) do
    -- Tapered dark viridian trousers (4.0 -> 3.2)
    vg.setFillColor(coatDark)
    vg.fillPolygon({
      { lx, 6.0 + bob }, { lx + 4.0, 6.0 + bob },
      { lx + 3.6, 11.8 + bob }, { lx + 0.4, 11.8 + bob }
    })
    -- Sculpted leather expedition boot (y = 11.4..16.0)
    vg.setFillGradient(mat.skinGradient(lx - 0.5, 11.4 + bob, 6.0, 4.6, leatherDark, leatherCol, "#4a3525"))
    vg.fillPolygon({
      { lx + 0.2, 11.4 + bob }, { lx + 3.8, 11.4 + bob },
      { lx + 5.0, 14.5 + bob }, { lx + 5.1, 16.0 + bob }, { lx - 0.4, 16.0 + bob }
    })
    -- Turn-down brass boot cuff & buckle
    vg.setFillColor(brassCol)
    vg.fillRect(lx, 11.2 + bob, 4.0, 1.0)
    vg.setFillColor(brassBright)
    vg.fillRect(lx + 0.6, 11.35 + bob, 1.6, 0.45)
    vg.setFillColor(leatherDark)
    vg.fillRect(lx + 0.1, 12.2 + bob, 3.8, 0.7)
    -- Pointed brass toe cap & glint
    vg.setFillColor(brassCol)
    vg.fillPolygon({
      { lx + 3.2, 14.3 + bob }, { lx + 5.0, 14.5 + bob },
      { lx + 5.1, 16.0 + bob }, { lx + 2.9, 16.0 + bob }
    })
    vg.setFillColor(brassGlint)
    vg.fillRect(lx + 3.6, 14.6 + bob, 0.9, 0.45)
  end

  -- 5. Rear Articulated Left Arm (IK behind torso)
  local lsx, lsy = torsoToWorld(bodyShiftX, 0, bodyTilt, -6.2, -2.6 + bob)
  local lex, ley = solveElbow(lsx, lsy, anim.lhx, anim.lhy + bob, 3.55, 3.65, -1)
  drawValeriaUpperArm(lsx, lsy, lex, ley, coatCol, coatHigh, coatDark)
  drawValeriaForearm(lex, ley, anim.lhx, anim.lhy + bob, coatCol, leatherCol, leatherDark, brassCol, brassBright)

  -- Upper body transform wrapper for Torso, Bandolier/Belt, Head, Hair & Goggles
  if useUpperTransform then
    vg.push()
    vg.translate(bodyShiftX, 6)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end

  -- 6. Elegant V-Taper Coat Torso, Split Side Flaps & Laced Corset
  vg.setFillGradient(velvetMaterial)
  vg.fillPolygon({
    { -7.2, -5.0 + bob }, { 7.2, -5.0 + bob },
    { 5.0, 5.8 + bob }, { -5.0, 5.8 + bob }
  })
  mat.skinLine({ { -6.0, -4.4 + bob }, { -4.4, 5.2 + bob } }, leatherStitch, 0.65)
  mat.skinLine({ { 6.0, -4.4 + bob }, { 4.4, 5.2 + bob } }, leatherStitch, 0.65)

  -- Split side coat flaps framing thighs without hiding expedition boots
  for _, side in ipairs({ -1, 1 }) do
    local fSway = coatSway * 0.14
    vg.setFillGradient(velvetMaterial)
    vg.fillPolygon({
      { side * 2.2, 5.4 + bob }, { side * 5.2, 5.4 + bob },
      { side * 6.5 + fSway, 12.2 + bob }, { side * 4.1 + fSway, 13.2 + bob },
      { side * 2.4, 9.6 + bob }
    })
    vg.setStrokeColor(brassCol)
    vg.setLineWidth(0.6)
    vg.beginPath()
    vg.moveTo(side * 5.2, 5.4 + bob)
    vg.lineTo(side * 6.5 + fSway, 12.2 + bob)
    vg.lineTo(side * 4.1 + fSway, 13.2 + bob)
    vg.stroke()
  end

  -- Leather shoulder mantle + left emerald lapel (right lapel drawn over front arm shoulder in Step 11)
  vg.setFillColor(leatherCol)
  vg.fillPolygon({
    { -7.6, -5.4 + bob }, { 7.6, -5.4 + bob },
    { 6.4, -1.6 + bob }, { -6.4, -1.6 + bob }
  })
  mat.skinPolygon({
    { -2.3, -5.2 + bob }, { -7.0, -4.9 + bob },
    { -5.8, -0.8 + bob }, { -3.0, 0.6 + bob }
  }, velvetMaterial, "#b6aa7e", 0.5)
  if isDetailed then
    mat.skinSprig(-5.0, -0.6 + bob, 3.2, -0.2, "#d7c694", true)
  end

  -- Brass mantle clasps
  vg.setFillColor(brassBright)
  vg.fillCircle(-5.0, -3.4 + bob, 0.9)
  vg.fillCircle(0, -3.4 + bob, 0.9)
  vg.setFillColor(brassGlint)
  vg.fillRect(-5.25, -3.65 + bob, 0.45, 0.45)
  vg.fillRect(-0.25, -3.65 + bob, 0.45, 0.45)

  -- Fitted dark leather corset & fine brass lacing
  vg.setFillColor(leatherDark)
  vg.fillPolygon({
    { -4.5, -2.0 + bob }, { 4.5, -2.0 + bob },
    { 3.6, 4.8 + bob }, { -3.6, 4.8 + bob }
  })
  mat.skinPolygon({ { -4.0, -1.6 + bob }, { -3.0, -1.2 + bob }, { -2.6, 4.4 + bob }, { -3.4, 4.4 + bob } }, "#674632")
  mat.skinPolygon({ { 3.0, -1.2 + bob }, { 4.0, -1.6 + bob }, { 3.4, 4.4 + bob }, { 2.6, 4.4 + bob } }, "#674632")
  vg.setStrokeColor(brassCol)
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(-2.1, -1.2 + bob); vg.lineTo(2.1, 0.6 + bob)
  vg.moveTo(2.1, -1.2 + bob);  vg.lineTo(-2.1, 0.6 + bob)
  vg.moveTo(-2.1, 1.5 + bob);  vg.lineTo(2.1, 3.3 + bob)
  vg.moveTo(2.1, 1.5 + bob);   vg.lineTo(-2.1, 3.3 + bob)
  vg.stroke()

  -- 7. Slim Bandolier, 3 Faceted Vials, Compact Belt & Rear-Hip Mini Flask
  mat.skinLine({ { -5.6, -4.4 + bob }, { 4.8, 4.4 + bob } }, "#3d271d", 2.0)
  mat.skinLine({ { -5.4, -4.6 + bob }, { 4.6, 4.2 + bob } }, leatherStitch, 0.65)
  local vials = {
    { x = -4.2, y = -3.4, h = 3.2, col = acidBase },
    { x = -1.4, y = -1.1, h = 3.2, col = reagentPurple },
    { x =  1.4, y =  1.2, h = 3.0, col = reagentAmber }
  }
  for _, v in ipairs(vials) do
    vg.setFillColor(v.col)
    vg.fillRect(v.x, v.y + bob, 1.9, v.h)
    vg.setFillColor("#ffffff")
    vg.fillRect(v.x + 0.35, v.y + 0.35 + bob, 0.5, v.h - 0.9)
    vg.setFillColor("#8b5a2b")
    vg.fillRect(v.x - 0.15, v.y - 0.8 + bob, 2.2, 0.95)
    vg.setStrokeColor(brassCol)
    vg.setLineWidth(0.65)
    vg.strokeRect(v.x, v.y + bob, 1.9, v.h)
  end

  -- Compact utility belt (y = 4.6..6.8)
  vg.setFillColor(leatherDark)
  vg.fillRect(-5.4, 4.6 + bob, 10.8, 2.2)
  vg.setFillGradient(agedBrass)
  vg.fillRect(-1.9, 4.4 + bob, 3.8, 2.6)
  vg.setFillColor(trimGold)
  vg.fillRect(-0.9, 5.0 + bob, 1.8, 1.4)
  vg.setFillColor(brassGlint)
  vg.fillRect(-1.5, 4.55 + bob, 0.75, 0.65)

  -- Rear-left hip round mini flask (clear of front arm)
  vg.setFillColor(acidBase)
  vg.fillCircle(-5.2, 6.2 + bob, 2.0, 12)
  vg.setStrokeColor(1, 1, 1, 0.85)
  vg.setLineWidth(0.65)
  vg.beginPath(); vg.arc(-5.6, 5.8 + bob, 1.0, -math_pi * 0.75, 0); vg.stroke()
  vg.setFillColor(brassCol); vg.fillRect(-6.0, 4.0 + bob, 1.6, 1.0)
  vg.setFillColor("#8b5a2b"); vg.fillRect(-5.8, 3.2 + bob, 1.2, 0.9)

  -- 8. Respirator Collar, Sculpted Face, Expressive Almond Emerald Eye & Subtle Lips
  vg.setFillColor("#242d34")
  vg.fillPolygon({
    { -4.2, -4.6 + bob }, { 4.2, -4.6 + bob },
    { 3.3, -2.0 + bob }, { -3.3, -2.0 + bob }
  })
  vg.setStrokeColor(brassCol); vg.setLineWidth(0.9); vg.stroke()
  vg.setFillColor(brassCol); vg.fillRect(-4.8, -4.2 + bob, 1.6, 2.1)
  vg.setFillColor(brassBright); vg.fillRect(-4.6, -3.6 + bob, 1.2, 0.7)
  vg.setFillColor(copperCol); vg.fillRect(-4.8, -2.9 + bob, 1.6, 0.45)

  -- Sculpted head silhouette
  vg.setFillColor(skinTone)
  vg.fillCircle(0.5, -9.6 + bob, 5.5, 22)
  vg.setFillColor(skinShadow)
  vg.beginPath(); vg.arc(0.5, -9.6 + bob, 5.5, math_pi * 0.34, math_pi * 0.78, false, 14); vg.fill()
  -- Soft warm cheek blush
  vg.setFillColor("rgba(225, 112, 110, 0.18)")
  vg.fillEllipse(3.2, -8.4 + bob, 1.25, 0.65, 0, 10)
  -- Ear + brass/amethyst drop earring
  vg.setFillColor(skinTone)
  vg.fillEllipse(-2.8, -9.2 + bob, 1.05, 1.35, -0.15, 10)
  vg.setFillColor(brassCol); vg.fillRect(-3.05, -7.8 + bob, 0.65, 0.9)
  vg.setFillColor(reagentPurple)
  vg.fillPolygon({ { -2.72, -6.9 + bob }, { -2.1, -6.0 + bob }, { -2.72, -5.1 + bob }, { -3.35, -6.0 + bob } })

  -- Expressive almond emerald eye (Ignis-tier polish)
  vg.setFillColor("#f8fffc")
  vg.fillEllipse(3.45, -9.65 + bob, 1.9, 1.36, -0.06, 14)
  vg.setFillColor("#0d9488")
  vg.fillCircle(3.8, -9.65 + bob, 1.2, 12)
  vg.setFillColor(eyeCol)
  vg.fillCircle(3.98, -9.65 + bob, 0.72, 10)
  vg.setFillColor("#092420")
  vg.fillCircle(4.1, -9.65 + bob, 0.34, 8)
  vg.setStrokeColor("#141b1a")
  vg.setLineWidth(1.05)
  vg.beginPath()
  vg.moveTo(1.5, -9.9 + bob)
  vg.quadraticCurveTo(3.5, -11.3 + bob, 5.55, -9.55 + bob)
  vg.stroke()
  vg.setFillColor("#ffffff")
  vg.fillCircle(4.25, -10.15 + bob, 0.4, 8)
  vg.fillCircle(3.3, -9.35 + bob, 0.22, 6)
  -- Arched violet brow
  vg.setStrokeColor(hairBase)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(1.7, -11.65 + bob)
  vg.quadraticCurveTo(3.6, -12.55 + bob, 5.3, -11.15 + bob)
  vg.stroke()
  -- Confident subtle lips
  vg.setFillColor("#b85d66")
  vg.fillEllipse(3.8, -7.0 + bob, 0.95, 0.34, 0.04, 8)
  vg.setFillColor("#f2a6ac")
  vg.fillRect(3.5, -7.1 + bob, 0.55, 0.18)

  -- 9. Violet Hair, Sculpted Bangs & Parametric Braid (DRAWN BEFORE GOGGLES!)
  vg.setFillColor(hairBase)
  vg.beginPath()
  vg.arc(0.2, -11.4 + bob, 5.9, math_pi * 0.92, math_pi * 1.98, false, 18)
  vg.closePath()
  vg.fill()

  -- Cheek-framing lock
  vg.setFillColor(hairMid)
  vg.beginPath()
  vg.moveTo(-4.1, -12.0 + bob)
  vg.quadraticCurveTo(-2.9, -8.2 + bob, -4.1, -5.0 + bob)
  vg.lineTo(-2.3, -5.2 + bob)
  vg.quadraticCurveTo(-1.3, -8.2 + bob, -2.3, -12.0 + bob)
  vg.closePath()
  vg.fill()

  -- Sculpted convex triangular bangs
  vg.setFillColor(hairBase)
  vg.fillPolygon({ { -1.6, -14.8 + bob }, { 1.4, -14.0 + bob }, { 0.1, -11.6 + bob } })
  vg.setFillColor(hairMid)
  vg.fillPolygon({ { 0.4, -15.0 + bob }, { 3.5, -14.2 + bob }, { 2.2, -11.6 + bob } })
  vg.setFillColor(hairHigh)
  vg.fillPolygon({ { 2.5, -14.5 + bob }, { 5.2, -13.0 + bob }, { 4.1, -11.4 + bob } })

  -- Parametric braid anchored directly on hairline with rings locked on vertices (zero floating squares!)
  braidPts[1][1], braidPts[1][2] = -5.0, -12.0 + bob
  braidPts[2][1], braidPts[2][2] = -9.6 - hairSway * 0.45, -8.4 + bob + hairSway * 0.28
  braidPts[3][1], braidPts[3][2] = -13.4 - hairSway * 0.85, -2.0 + bob + hairSway * 0.52
  braidPts[4][1], braidPts[4][2] = -15.8 - hairSway * 1.15, 4.6 + bob + hairSway * 0.82

  drawBraidSegment(braidPts[1][1], braidPts[1][2], braidPts[2][1], braidPts[2][2], 2.35, 1.95, hairBase, hairMid, hairHigh)
  drawBraidSegment(braidPts[2][1], braidPts[2][2], braidPts[3][1], braidPts[3][2], 1.95, 1.55, hairBase, hairMid, hairHigh)
  drawBraidSegment(braidPts[3][1], braidPts[3][2], braidPts[4][1], braidPts[4][2], 1.55, 0.72, hairBase, hairMid, hairHigh)

  -- Hair clasp at nape + perpendicular brass rings locked directly on (bx1,by1), (bx2,by2) + finial at (bx3,by3)
  drawBrassBraidRing(braidPts[1][1], braidPts[1][2], 0.65, 2.2, brassCol, brassBright, brassDark)
  local ang1 = math_atan2(braidPts[3][2] - braidPts[1][2], braidPts[3][1] - braidPts[1][1])
  drawBrassBraidRing(braidPts[2][1], braidPts[2][2], ang1, 1.95, brassCol, brassBright, brassDark)
  local ang2 = math_atan2(braidPts[4][2] - braidPts[2][2], braidPts[4][1] - braidPts[2][1])
  drawBrassBraidRing(braidPts[3][1], braidPts[3][2], ang2, 1.55, brassCol, brassBright, brassDark)
  -- Pointed brass braid finial
  local tipAng = math_atan2(braidPts[4][2] - braidPts[3][2], braidPts[4][1] - braidPts[3][1])
  vg.push()
  vg.translate(braidPts[4][1], braidPts[4][2])
  vg.rotate(tipAng)
  vg.setFillColor(brassBright)
  vg.fillPolygon({ { -0.8, -0.95 }, { 1.6, 0 }, { -0.8, 0.95 } })
  vg.pop()

  -- 10. Iconic Steampunk Alchemist Goggles (DRAWN ON TOP OF HAIR — 100% visible!)
  mat.skinLine({ { -5.3, -12.6 + bob }, { 2.8, -13.6 + bob } }, "#3d271d", 1.55)
  vg.setFillColor(brassBright)
  vg.fillRect(-4.6, -13.5 + bob, 1.15, 1.45)

  -- Rear goggle cylinder
  vg.setFillColor(brassCol)
  vg.fillCircle(-1.4, -13.8 + bob, 2.35, 14)
  vg.setStrokeColor(brassDark); vg.setLineWidth(0.75); vg.strokeCircle(-1.4, -13.8 + bob, 2.35, 14)
  vg.setFillColor("#0b4d46"); vg.fillCircle(-1.4, -13.8 + bob, 1.65, 12)
  vg.setFillColor(lensCol)
  vg.beginPath(); vg.arc(-1.4, -13.8 + bob, 1.5, -0.2, math_pi * 1.15, false, 10); vg.fill()

  -- Nose bridge
  vg.setFillColor(brassBright)
  vg.fillRect(0.25, -14.4 + bob, 1.55, 1.25)

  -- Front goggle cylinder
  vg.setFillColor(brassCol)
  vg.fillCircle(2.8, -13.6 + bob, 2.65, 16)
  vg.setStrokeColor(brassDark); vg.setLineWidth(0.8); vg.strokeCircle(2.8, -13.6 + bob, 2.65, 16)
  vg.setFillColor("#0b4d46"); vg.fillCircle(2.8, -13.6 + bob, 1.9, 14)
  vg.setFillColor(lensCol)
  vg.beginPath(); vg.arc(2.8, -13.6 + bob, 1.75, -0.25, math_pi * 1.18, false, 12); vg.fill()

  -- Crisp diagonal glass reflections
  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(2.0, -14.6 + bob); vg.lineTo(3.4, -13.1 + bob)
  vg.moveTo(-2.0, -14.7 + bob); vg.lineTo(-0.8, -13.4 + bob)
  vg.stroke()
  vg.setFillColor("#ffffff")
  vg.fillRect(3.2, -14.2 + bob, 0.65, 0.65)
  vg.fillRect(-1.1, -14.4 + bob, 0.55, 0.55)

  valeriaUlt.drawValeriaRespirator(bob, pressure, isDetailed)

  if useUpperTransform then
    vg.pop()
  end

  -- 11. Front Right Articulated Arm (IK) -> Right Shoulder Lapel -> Forearm/Glove -> Unified Erlenmeyer Flask
  local fsx, fsy = torsoToWorld(bodyShiftX, 0, bodyTilt, 5.6, -2.8 + bob)
  local rhx, rhy = anim.rhx, anim.rhy + bob
  local rex, rey = solveElbow(fsx, fsy, rhx, rhy, 3.55, 3.65, 1)
  drawValeriaUpperArm(fsx, fsy, rex, rey, coatCol, coatHigh, coatDark)

  -- Front emerald shoulder lapel sitting cleanly over the upper arm shoulder joint
  if useUpperTransform then
    vg.push()
    vg.translate(bodyShiftX, 6)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  mat.skinPolygon({
    { 2.3, -5.2 + bob }, { 7.0, -4.9 + bob },
    { 5.8, -0.8 + bob }, { 3.0, 0.6 + bob }
  }, velvetMaterial, "#b6aa7e", 0.5)
  if isDetailed then
    mat.skinSprig(5.0, -0.6 + bob, 3.2, 0.2, "#d7c694", true)
  end
  vg.setFillColor(brassBright); vg.fillCircle(5.0, -3.4 + bob, 0.9)
  vg.setFillColor(brassGlint); vg.fillRect(4.75, -3.65 + bob, 0.45, 0.45)
  if useUpperTransform then
    vg.pop()
  end

  drawValeriaForearm(rex, rey, rhx, rhy, coatCol, leatherCol, leatherDark, brassCol, brassBright)

  if anim.holdFlask and anim.flaskScale > 0.05 then
    flaskOptsScratch.tFrame = tFrame
    flaskOptsScratch.isEvolved = not not state.evolvedPotion
    flaskOptsScratch.isVolatile = isOvercharged
    flaskOptsScratch.pressure = pressure
    flaskOptsScratch.isDetailed = isDetailed
    flaskOptsScratch.inFlight = false
    vg.push()
    vg.translate(rhx + math_cos(anim.flaskAngle) * 1.2, rhy + 1.8)
    vg.rotate(anim.flaskAngle)
    vg.scale(anim.flaskScale, anim.flaskScale)
    M.drawFlask(flaskOptsScratch)
    vg.pop()
  elseif anim.releaseDroplets > 0.05 then
    local da = anim.releaseDroplets
    vg.setFillColor(214 / 255, 162 / 255, 232 / 255, da * 0.9)
    vg.fillCircle(rhx + 2.8, rhy - 2.6, 1.15 * da, 8)
    vg.fillCircle(rhx + 4.4, rhy - 0.2, 0.85 * da, 8)
    vg.setFillColor(1, 1, 1, da * 0.85)
    vg.fillCircle(rhx + 2.2, rhy + 1.6, 0.7 * da, 6)
  end

  -- 12. Overcharged ULT front highlights & vapor
  if isOvercharged then
    vg.push()
    vg.mulAlpha(pressure)
    mat.skinLine({ { 7.6, -5 + bob }, { 6.8, -1 + bob }, { 4.8, 5 + bob } }, "#dca9e7", 0.55)
    mat.skinLine({ { -10 - coatSway * 0.3, 13 + bob }, { -7 - coatSway * 0.3, 16 + bob }, { -3, 14 + bob } }, "#be94d0", 0.6)
    mat.skinLine({ { -4, -15.7 + bob }, { -2.4, -16.1 + bob } }, "#ead3ed", 0.45)
    vg.pop()
    valeriaUlt.drawValeriaVapor(tFrame, bob, pressure, true)
  end
end

return M
