-- Boss 2: Ignis Lithos, o Monólito Abissal — Tectonic Fissure & Stencil Clipping System (Fase 2)
-- Zero-GC module: angular main fracture splitting into jagged back/front lips, 8 asymmetric radial
-- tectonic branches, inner basalt cliff wall with contained magma vein (no circular halo leak),
-- 6 tilted basalt slabs, hand-impact sub-cracks, deterministic stone chips/sparks, and serrated vg.clip.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.abyssalMonolithMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local floor = math.floor

local clamp01 = mats.clamp01
local setLin = mats.setLin
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local FISSURE_PAL = mats.FISSURE_PAL
local SHARED = mats.SHARED

M.FISSURE_Y = 56

local BODY_PARTS = nil

function M.bindParts(parts)
  BODY_PARTS = parts
end

function M.getParts()
  return BODY_PARTS
end

-- Strictly X-ordered 8 fissure mouth nodes (-96..+96) guaranteeing simple non-self-intersecting polygons
local NODE_COUNT = 8
local FISSURE_NODES = {
  { x = -96, baseY =  2.0, backD =  -1.5, frontD =  1.5, flank = -1.00 },
  { x = -70, baseY = -3.0, backD =  -9.5, frontD =  8.0, flank = -0.90 },
  { x = -42, baseY =  2.5, backD = -17.0, frontD = 14.5, flank = -0.50 },
  { x = -14, baseY = -2.0, backD = -21.5, frontD = 18.5, flank = -0.15 },
  { x =  12, baseY =  3.0, backD = -22.0, frontD = 19.5, flank =  0.15 },
  { x =  40, baseY = -1.5, backD = -17.5, frontD = 15.0, flank =  0.50 },
  { x =  68, baseY =  2.0, backD = -10.5, frontD =  9.0, flank =  0.90 },
  { x =  96, baseY = -1.5, backD =  -1.5, frontD =  1.5, flank =  1.00 },
}

-- 8 asymmetric radial tectonic crack branches (4 back, 4 front), non-uniform angles & lengths
-- startTear values match drawClosedTearCrack arrival times (node 4/5: 0.12, 3/6: 0.36, 2/7: 0.60, 1/8: 0.83)
local RADIAL_CRACKS = {
  -- Back branches
  { anchorIdx = 1, isFront = false, startTear = 0.85, w0 = 2.6, glowFrac = 0.45,
    pts = { -22, -7, -44, -2, -62, -14, -82, -10 }, bIdx = 2, bPts = { -16, -15, -30, -24 } },
  { anchorIdx = 2, isFront = false, startTear = 0.62, w0 = 3.1, glowFrac = 0.62,
    pts = { -14, -13, -32, -22, -45, -39, -63, -48 }, bIdx = 2, bPts = { 10, -14, 16, -28 } },
  { anchorIdx = 6, isFront = false, startTear = 0.40, w0 = 3.2, glowFrac = 0.64,
    pts = { 16, -14, 28, -29, 49, -37, 64, -52 }, bIdx = 2, bPts = { -11, -13, -15, -27 } },
  { anchorIdx = 8, isFront = false, startTear = 0.84, w0 = 2.5, glowFrac = 0.42,
    pts = { 21, -5, 43, -13, 63, -8, 84, -19 }, bIdx = 2, bPts = { 12, 11, 28, 16 } },
  -- Front branches
  { anchorIdx = 2, isFront = true,  startTear = 0.64, w0 = 3.0, glowFrac = 0.58,
    pts = { -17, 11, -39, 17, -56, 31, -78, 37 }, bIdx = 2, bPts = { -4, 16, -12, 29 } },
  { anchorIdx = 4, isFront = true,  startTear = 0.18, w0 = 3.4, glowFrac = 0.68,
    pts = { -9, 15, -21, 29, -14, 46, -28, 62 }, bIdx = 2, bPts = { -16, 8, -32, 15 } },
  { anchorIdx = 5, isFront = true,  startTear = 0.20, w0 = 3.3, glowFrac = 0.66,
    pts = { 13, 12, 22, 30, 36, 42, 46, 59 }, bIdx = 2, bPts = { 17, 4, 33, 12 } },
  { anchorIdx = 7, isFront = true,  startTear = 0.65, w0 = 2.8, glowFrac = 0.56,
    pts = { 19, 10, 36, 23, 58, 28, 76, 41 }, bIdx = 2, bPts = { 15, -4, 31, -1 } },
}

-- 4 short broken ground-impact sub-cracks radiating tightly under each planted hand's claws
local HAND_CRACKS_L = {
  { -10, 2, -22, 6, -33, 4 },
  {  -3, 4, -11, 13, -18, 20 },
  {   4, 4,   9, 14,  16, 20 },
  {  10, 2,  21,  7,  28,  5 },
}
local HAND_CRACKS_R = {
  {  10, 2,  22,  7,  33,  5 },
  {   4, 4,  12, 13,  19, 19 },
  {  -4, 4,  -9, 13, -16, 19 },
  { -10, 2, -21,  7, -28,  9 },
}

-- 6 tilted angular basalt slabs heaved upward as crust splits (2 back, 4 front/flank)
-- Each slab uses 5 convex local vertices centered near its hinge edge
local BASALT_SLABS = {
  -- Back slabs (push upward -Y)
  { nodeIdx = 3, isFront = false, ox = -6, oy = -1, liftMax = -6.5, tiltMax = -0.22, glowEdge = true,
    v = { -16, 2, -13, -10, -2, -14, 15, -9, 17, 3 } },
  { nodeIdx = 6, isFront = false, ox =  4, oy = -1, liftMax = -7.5, tiltMax =  0.24, glowEdge = true,
    v = { -18, 2, -15, -11, 4, -15, 16, -8, 18, 3 } },
  -- Front / flank slabs (push slightly forward +Y and tilt away from fissure)
  { nodeIdx = 2, isFront = true,  ox = -10, oy = 3, liftMax = 2.8, tiltMax = -0.18, glowEdge = true,
    v = { -14, -2, 11, -3, 15, 6, 3, 11, -13, 7 } },
  { nodeIdx = 4, isFront = true,  ox =  -4, oy = 2, liftMax = 3.6, tiltMax =  0.14, glowEdge = true,
    v = { -15, -2, 13, -3, 17, 7, -1, 12, -16, 6 } },
  { nodeIdx = 6, isFront = true,  ox =  -2, oy = 2, liftMax = 3.4, tiltMax = -0.15, glowEdge = true,
    v = { -14, -3, 14, -2, 16, 6, 2, 11, -15, 7 } },
  { nodeIdx = 7, isFront = true,  ox =   8, oy = 3, liftMax = 2.6, tiltMax =  0.20, glowEdge = false,
    v = { -12, -2, 12, -3, 15, 5, 1, 9, -11, 6 } },
}

-- 8 deterministic vapor/chip/ember seeds (zero allocations)
local DEBRIS_SEEDS = {
  { x = -66, rate = 0.022, phase = 0.04, drift = -14, h = 58, sz = 4.2, kind = 1, rot = 0.6 },
  { x = -42, rate = 0.027, phase = 0.31, drift =  -8, h = 72, sz = 3.5, kind = 2, rot = 1.4 },
  { x = -18, rate = 0.019, phase = 0.58, drift =   5, h = 86, sz = 5.0, kind = 0, rot = 0.2 },
  { x =   4, rate = 0.025, phase = 0.14, drift =  -4, h = 80, sz = 3.8, kind = 1, rot = 2.1 },
  { x =  26, rate = 0.031, phase = 0.72, drift =  10, h = 74, sz = 3.2, kind = 2, rot = 0.9 },
  { x =  48, rate = 0.020, phase = 0.44, drift =  14, h = 62, sz = 4.6, kind = 0, rot = 1.7 },
  { x =  68, rate = 0.028, phase = 0.85, drift =  18, h = 52, sz = 3.6, kind = 1, rot = 2.5 },
  { x =  -6, rate = 0.034, phase = 0.62, drift =  -9, h = 68, sz = 2.8, kind = 2, rot = 0.4 },
}

-- Pre-allocated scratch coordinate buffers (zero per-frame alloc)
local BACK_X  = { 0, 0, 0, 0, 0, 0, 0, 0 }
local BACK_Y  = { 0, 0, 0, 0, 0, 0, 0, 0 }
local FRONT_X = { 0, 0, 0, 0, 0, 0, 0, 0 }
local FRONT_Y = { 0, 0, 0, 0, 0, 0, 0, 0 }
local NODE_OPEN = { 0, 0, 0, 0, 0, 0, 0, 0 }
local CLIP_POLY = { 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0 }
local WALL_POLY = { 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0 }
local VEIN_POLY = { 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0 }
local CRACK_FX  = { 0, 0, 0, 0, 0 }
local CRACK_FY  = { 0, 0, 0, 0, 0 }
local FISSURE_POLY = mats.POLY.FISSURE_POLY
local ROCK_SLAB = mats.POLY.ROCK_SLAB

-- Shared state for pre-allocated clip closures (zero closure allocations per frame)
local clipGlowHeat = 0
local clipGlowPulse = 1
local clipGlowMinY = M.FISSURE_Y - 22
local clipGlowMaxY = M.FISSURE_Y + 22
local clipGlowOpen = 0

local function clipMaskFn()
  tracePolyN(CLIP_POLY, 24)
end

local function fissureClipMaskFn()
  tracePolyN(FISSURE_POLY, 32)
end

local function drawContainedMagmaGlow()
  local cy = (clipGlowMinY + clipGlowMaxY) * 0.5 + 2.5
  local ry = max(6, (clipGlowMaxY - clipGlowMinY) * 0.52)
  local em = SHARED.fissureEmberGlow
  local a = clamp01(clipGlowHeat * (0.42 + 0.58 * clipGlowOpen) * clipGlowPulse)
  em.colors[1][4] = 0.72 * a
  em.colors[2][4] = 0.44 * a
  em.colors[3][4] = 0.16 * a
  em.colors[4][4] = 0
  vg.setFillGradient(setRad(em, 0, cy, 4, 0, cy, 78))
  vg.fillEllipse(0, cy, 78, ry, 0, 20)
  vg.setFillGradient(nil)
end

local function computeFissureGeometry(opts)
  local open = clamp01((opts and opts.open) or 0.0)
  local leftBias = (opts and opts.leftBias) or 0
  local rightBias = (opts and opts.rightBias) or 0
  local minBackY = 9999
  local maxFrontY = -9999

  for i = 1, NODE_COUNT do
    local n = FISSURE_NODES[i]
    local bias = (n.flank < 0) and (leftBias * (-n.flank)) or (rightBias * n.flank)
    local locOpen = clamp01(open + bias)
    NODE_OPEN[i] = locOpen
    local by = M.FISSURE_Y + n.baseY + n.backD * locOpen
    local fy = M.FISSURE_Y + n.baseY + n.frontD * locOpen
    if by > fy then
      local mid = (by + fy) * 0.5
      by, fy = mid, mid
    end
    BACK_X[i], BACK_Y[i] = n.x, by
    FRONT_X[i], FRONT_Y[i] = n.x, fy
    if by < minBackY then minBackY = by end
    if fy > maxFrontY then maxFrontY = fy end
  end

  return open, minBackY, maxFrontY
end

function M.getHandAnchorPos(isLeft, opts)
  computeFissureGeometry(opts)
  if isLeft then
    local t = (-62 - FISSURE_NODES[2].x) / (FISSURE_NODES[3].x - FISSURE_NODES[2].x)
    return -62, FRONT_Y[2] + (FRONT_Y[3] - FRONT_Y[2]) * t - 2
  else
    local t = (62 - FISSURE_NODES[6].x) / (FISSURE_NODES[7].x - FISSURE_NODES[6].x)
    return 62, FRONT_Y[6] + (FRONT_Y[7] - FRONT_Y[6]) * t - 2
  end
end

local function drawSingleRadialCrack(c, tear, heat)
  local localP = clamp01((tear - c.startTear) / max(0.05, 1.0 - c.startTear))
  if localP <= 0.02 then return end

  local ai = c.anchorIdx
  local ax = c.isFront and FRONT_X[ai] or BACK_X[ai]
  local ay = c.isFront and FRONT_Y[ai] or BACK_Y[ai]
  local pts = c.pts
  CRACK_FX[1], CRACK_FY[1] = ax, ay
  for s = 1, 4 do
    CRACK_FX[s + 1] = ax + pts[(s - 1) * 2 + 1]
    CRACK_FY[s + 1] = ay + pts[(s - 1) * 2 + 2]
  end

  local segFloat = localP * 4.0
  local fullSegs = min(4, floor(segFloat))
  local rem = segFloat - fullSegs

  local function strokeTaperedSegments(fracMax, baseW, col, alphaMul)
    local sf = min(4.0, localP * 4.0 * fracMax)
    if sf <= 0.02 then return end
    local fs = min(4, floor(sf))
    local rm = sf - fs
    if alphaMul then vg.push(); vg.mulAlpha(alphaMul) end
    vg.setStrokeColor(col)
    for s = 1, fs do
      local taper = 1.0 - (s - 1) * 0.24
      vg.setLineWidth(max(0.55, baseW * taper))
      vg.beginPath()
      vg.moveTo(CRACK_FX[s], CRACK_FY[s])
      vg.lineTo(CRACK_FX[s + 1], CRACK_FY[s + 1])
      vg.stroke()
    end
    if fs < 4 and rm > 0.02 then
      local s = fs + 1
      local taper = 1.0 - (s - 1) * 0.24
      local px = CRACK_FX[s] + (CRACK_FX[s + 1] - CRACK_FX[s]) * rm
      local py = CRACK_FY[s] + (CRACK_FY[s + 1] - CRACK_FY[s]) * rm
      vg.setLineWidth(max(0.45, baseW * taper))
      vg.beginPath()
      vg.moveTo(CRACK_FX[s], CRACK_FY[s])
      vg.lineTo(px, py)
      vg.stroke()
    end
    if alphaMul then vg.pop() end
  end

  vg.setLineJoin("round")
  vg.setLineCap("round")

  -- Tapered outer fractured stone edge -> deep inner crack core
  strokeTaperedSegments(1.0, c.w0 + 0.35, FISSURE_PAL.crackOuter, nil)
  strokeTaperedSegments(1.0, max(0.85, c.w0 * 0.50), FISSURE_PAL.abyssDeep, nil)

  -- Tapered sub-branch sprouting from bIdx vertex
  local bi = c.bIdx
  if fullSegs >= bi or (fullSegs == bi - 1 and rem > 0.92) then
    local bp = clamp01((segFloat - bi) / max(0.25, 4.0 - bi))
    if bp > 0.04 then
      local ox, oy = CRACK_FX[bi + 1], CRACK_FY[bi + 1]
      local bx1, by1 = ox + c.bPts[1], oy + c.bPts[2]
      local bx2, by2 = ox + c.bPts[3], oy + c.bPts[4]
      local u1 = min(1.0, bp * 2.0)
      local mx, my = ox + (bx1 - ox) * u1, oy + (by1 - oy) * u1
      vg.setStrokeColor(FISSURE_PAL.crackOuter)
      vg.setLineWidth(max(0.75, c.w0 * 0.52))
      vg.beginPath(); vg.moveTo(ox, oy); vg.lineTo(mx, my); vg.stroke()
      vg.setStrokeColor(FISSURE_PAL.abyssDeep)
      vg.setLineWidth(max(0.45, c.w0 * 0.26))
      vg.stroke()
      if bp > 0.5 then
        local u2 = (bp - 0.5) * 2.0
        local ex, ey = bx1 + (bx2 - bx1) * u2, by1 + (by2 - by1) * u2
        vg.setStrokeColor(FISSURE_PAL.crackOuter)
        vg.setLineWidth(max(0.55, c.w0 * 0.28))
        vg.beginPath(); vg.moveTo(bx1, by1); vg.lineTo(ex, ey); vg.stroke()
      end
    end
  end

  -- Contained ember glow tapering cleanly along proximal ~60% of the trunk
  if heat > 0.06 then
    strokeTaperedSegments(c.glowFrac, max(0.75, c.w0 * 0.36), FISSURE_PAL.magmaMid, clamp01(heat * 0.88))
    if heat > 0.45 then
      strokeTaperedSegments(c.glowFrac * 0.65, max(0.50, c.w0 * 0.20), FISSURE_PAL.magmaHot, clamp01(heat * 0.90))
    end
  end

  vg.setLineCap("butt")
end

local function drawHandImpactCracks(ax, ay, cracks, amt, heat)
  if amt <= 0.02 then return end
  vg.setLineCap("round")
  vg.setLineJoin("round")
  for i = 1, #cracks do
    local cr = cracks[i]
    local ox, oy = ax + cr[1], ay + cr[2]
    local mx, my = ax + cr[3], ay + cr[4]
    local ex, ey = ax + cr[5], ay + cr[6]
    local u1 = min(1.0, amt * 2.0)
    local p1x, p1y = ox + (mx - ox) * u1, oy + (my - oy) * u1
    vg.setStrokeColor(FISSURE_PAL.crackOuter)
    vg.setLineWidth(1.9)
    vg.beginPath(); vg.moveTo(ox, oy); vg.lineTo(p1x, p1y); vg.stroke()
    if heat > 0.12 then
      vg.push(); vg.mulAlpha(clamp01(heat * 0.78 * amt))
      vg.setStrokeColor(FISSURE_PAL.magmaMid)
      vg.setLineWidth(0.95)
      vg.stroke()
      vg.pop()
    end
    if amt > 0.5 then
      local u2 = (amt - 0.5) * 2.0
      local p2x, p2y = mx + (ex - mx) * u2, my + (ey - my) * u2
      vg.setStrokeColor(FISSURE_PAL.crackOuter)
      vg.setLineWidth(1.0)
      vg.beginPath(); vg.moveTo(mx, my); vg.lineTo(p2x, p2y); vg.stroke()
    end
  end
  vg.setLineCap("butt")
end

local function drawBasaltSlab(slab, open, _tear, heat)
  local ni = slab.nodeIdx
  local locOpen = NODE_OPEN[ni]
  -- Slabs only heave once the rock at their own node actually splits open (zero floating rocks on intact ground)
  if open <= 0.04 or locOpen <= 0.06 then return end
  local heave = locOpen
  local anchorX = (slab.isFront and FRONT_X[ni] or BACK_X[ni]) + slab.ox
  local anchorY = (slab.isFront and FRONT_Y[ni] or BACK_Y[ni]) + slab.oy + slab.liftMax * locOpen
  local v = slab.v
  for k = 1, 10 do ROCK_SLAB[k] = v[k] end

  vg.push()
  vg.translate(anchorX, anchorY)
  vg.rotate(slab.tiltMax * locOpen)

  -- Ground contact shadow underneath heaved slab
  vg.push()
  vg.translate(2.5, slab.isFront and 3.8 or 2.8)
  vg.setFillColor(0.03, 0.03, 0.05, 0.46 * min(1, heave * 1.4))
  tracePolyN(ROCK_SLAB, 10)
  vg.fill()
  vg.pop()

  -- Main faceted basalt body using MONOLITH lip gradient
  vg.setFillGradient(setLin(SHARED.fissureBasaltLip, -16, -12, 16, 12))
  tracePolyN(ROCK_SLAB, 10)
  vg.fill()
  vg.setFillGradient(nil)

  -- Shaded right chisel plane for solid 3D rock thickness
  vg.push()
  vg.mulAlpha(0.32)
  vg.setFillColor(FISSURE_PAL.crustDark)
  vg.beginPath()
  vg.moveTo(v[5], v[6])
  vg.lineTo(v[7], v[8])
  vg.lineTo(v[9], v[10])
  vg.lineTo((v[1] + v[9]) * 0.5, (v[2] + v[10]) * 0.5)
  vg.closePath()
  vg.fill()
  vg.pop()

  -- Lit top-left basalt bevel rim
  vg.setStrokeColor(FISSURE_PAL.crustLit)
  vg.setLineWidth(1.15)
  vg.beginPath()
  vg.moveTo(v[1], v[2])
  vg.lineTo(v[3], v[4])
  vg.lineTo(v[5], v[6])
  vg.stroke()

  -- Subtle warm rim light on the edge facing the fissure when hot
  if slab.glowEdge and heat > 0.25 then
    vg.push()
    vg.mulAlpha(clamp01((heat - 0.20) * 0.72 * locOpen))
    vg.setStrokeColor(FISSURE_PAL.magmaHot)
    vg.setLineWidth(1.1)
    vg.beginPath()
    if slab.isFront then
      vg.moveTo(v[1], v[2]); vg.lineTo(v[3], v[4])
    else
      vg.moveTo(v[9], v[10]); vg.lineTo(v[1], v[2])
    end
    vg.stroke()
    vg.pop()
  end

  -- Crisp dark ink border
  vg.setStrokeColor(FISSURE_PAL.crustInk)
  vg.setLineWidth(1.3)
  tracePolyN(ROCK_SLAB, 10)
  vg.stroke()

  vg.pop()
end

local function drawClosedTearCrack(tear, heat, fc)
  if tear <= 0.01 then return end
  local midX = (BACK_X[4] + BACK_X[5]) * 0.5
  local midY = (BACK_Y[4] + BACK_Y[5]) * 0.5
  local pulse = 0.86 + 0.14 * sin((fc or 0) * 0.16)

  local function traceArm(isLeft, fracMax)
    local prog = clamp01(tear * fracMax)
    if prog <= 0.01 then return end
    local sf = min(3.5, prog * 4.2)
    vg.beginPath()
    vg.moveTo(midX, midY)
    if isLeft then
      local curX, curY = midX, midY
      local nIdx = 4
      local remain = sf
      while nIdx >= 1 and remain > 0 do
        local nx, ny = BACK_X[nIdx], BACK_Y[nIdx]
        if remain >= 1.0 or nIdx == 4 then
          local u = (nIdx == 4) and min(1.0, remain * 2.0) or min(1.0, remain)
          vg.lineTo(curX + (nx - curX) * u, curY + (ny - curY) * u)
          remain = remain - ((nIdx == 4) and 0.5 or 1.0)
          curX, curY = nx, ny
          nIdx = nIdx - 1
        else
          vg.lineTo(curX + (nx - curX) * remain, curY + (ny - curY) * remain)
          break
        end
      end
    else
      local curX, curY = midX, midY
      local nIdx = 5
      local remain = sf
      while nIdx <= NODE_COUNT and remain > 0 do
        local nx, ny = BACK_X[nIdx], BACK_Y[nIdx]
        if remain >= 1.0 or nIdx == 5 then
          local u = (nIdx == 5) and min(1.0, remain * 2.0) or min(1.0, remain)
          vg.lineTo(curX + (nx - curX) * u, curY + (ny - curY) * u)
          remain = remain - ((nIdx == 5) and 0.5 or 1.0)
          curX, curY = nx, ny
          nIdx = nIdx + 1
        else
          vg.lineTo(curX + (nx - curX) * remain, curY + (ny - curY) * remain)
          break
        end
      end
    end
  end

  vg.setLineCap("round")
  vg.setLineJoin("miter")
  for sIdx = 1, 2 do
    local isLeft = (sIdx == 1)
    traceArm(isLeft, 1.0)
    vg.setStrokeColor(FISSURE_PAL.crackOuter)
    vg.setLineWidth(4.4)
    vg.stroke()
    vg.setStrokeColor(FISSURE_PAL.abyssDeep)
    vg.setLineWidth(2.1)
    vg.stroke()

    if heat > 0.05 then
      traceArm(isLeft, 0.72)
      vg.push()
      vg.mulAlpha(clamp01(heat * 0.90 * pulse))
      vg.setStrokeColor(FISSURE_PAL.magmaMid)
      vg.setLineWidth(1.9)
      vg.stroke()
      vg.setStrokeColor(FISSURE_PAL.magmaHot)
      vg.setLineWidth(1.1)
      vg.stroke()
      vg.pop()

      if heat > 0.35 then
        traceArm(isLeft, 0.36)
        vg.push()
        vg.mulAlpha(clamp01((heat - 0.25) * 1.1 * pulse))
        vg.setStrokeColor(FISSURE_PAL.magmaCore)
        vg.setLineWidth(0.75)
        vg.stroke()
        vg.pop()
      end
    end
  end
  vg.setLineCap("butt")
end

local function drawRisingDebrisAndSteam(open, debris, heat, fc)
  if debris <= 0.02 then return end
  local fCount = fc or 0
  local spreadOpen = 0.25 + 0.75 * open

  for i = 1, #DEBRIS_SEEDS do
    local d = DEBRIS_SEEDS[i]
    local p = (fCount * d.rate + d.phase) % 1.0
    local inv = 1.0 - p
    local px = d.x * spreadOpen + d.drift * p
    local py = M.FISSURE_Y - 2 - p * d.h * (0.45 + 0.55 * debris)

    if d.kind == 0 then
      -- Subtle cool basalt dust puff (strictly low alpha, zero giant smoke cloud)
      local r = d.sz * (0.9 + p * 1.7)
      vg.setFillColor(0.24, 0.26, 0.30, max(0, inv * 0.22 * debris))
      vg.fillEllipse(px, py, r * 1.35, r * 0.85, d.rot, 10)
    elseif d.kind == 1 then
      -- Sharp angular basalt chip tumbling upward
      local sz = d.sz * (0.75 + 0.35 * inv)
      vg.push()
      vg.translate(px, py)
      vg.rotate(d.rot + p * 3.8)
      vg.mulAlpha(clamp01(inv * 1.15 * debris))
      vg.setFillColor((i % 2 == 0) and FISSURE_PAL.crustLit or FISSURE_PAL.crustMid)
      vg.beginPath()
      vg.moveTo(-sz, 0); vg.lineTo(-sz * 0.2, -sz * 0.72)
      vg.lineTo(sz * 0.9, -sz * 0.15); vg.lineTo(sz * 0.15, sz * 0.65)
      vg.closePath(); vg.fill()
      vg.setStrokeColor(FISSURE_PAL.crustInk)
      vg.setLineWidth(0.9)
      vg.stroke()
      vg.pop()
    elseif heat > 0.15 then
      -- Pinpoint angular ember spark drifting out of the crack
      local r = max(0.8, d.sz * 0.42 * inv)
      vg.push()
      vg.mulAlpha(clamp01(inv * 0.95 * debris * heat))
      vg.setFillColor((p < 0.35) and FISSURE_PAL.magmaCore or FISSURE_PAL.magmaHot)
      vg.beginPath()
      vg.moveTo(px, py - r * 1.6); vg.lineTo(px + r, py)
      vg.lineTo(px, py + r * 1.6); vg.lineTo(px - r, py)
      vg.closePath(); vg.fill()
      vg.pop()
    end
  end
end

-- ============================================================================
-- Public Fissure Layer API (Back -> clipAboveFissure(body) -> Front Lip)
-- ============================================================================

function M.drawFissureBack(opts, fc)
  local tear = clamp01((opts and opts.tear) or 1.0)
  local heat = clamp01((opts and opts.heat) or 0.0)
  local open, minBackY, maxFrontY = computeFissureGeometry(opts)

  -- 1. Four rear asymmetric radial crack branches
  for i = 1, 4 do
    drawSingleRadialCrack(RADIAL_CRACKS[i], tear, heat)
  end

  -- 2. Two rear tilted basalt slabs behind the crack mouth
  for i = 1, 2 do
    drawBasaltSlab(BASALT_SLABS[i], open, tear, heat)
  end

  -- 3. Closed tearing fracture vs. opened multi-layered abyss mouth
  if open <= 0.025 then
    drawClosedTearCrack(tear, heat, fc)
    return
  end

  -- Build 16-vert simple mouth polygon in FISSURE_POLY (BACK 1..8 -> FRONT 8..1)
  local k = 1
  for i = 1, NODE_COUNT do
    FISSURE_POLY[k], FISSURE_POLY[k + 1] = BACK_X[i], BACK_Y[i]
    k = k + 2
  end
  for i = NODE_COUNT, 1, -1 do
    FISSURE_POLY[k], FISSURE_POLY[k + 1] = FRONT_X[i], FRONT_Y[i]
    k = k + 2
  end

  -- Deep abyss fill
  vg.setFillGradient(setLin(SHARED.fissureAbyss, 0, minBackY, 0, maxFrontY))
  tracePolyN(FISSURE_POLY, 32)
  vg.fill()
  vg.setFillGradient(nil)

  -- 3D inner basalt cliff wall thickness along rear lip (clamped cleanly inside FRONT_Y)
  local wk = 1
  for i = 1, NODE_COUNT do
    WALL_POLY[wk], WALL_POLY[wk + 1] = BACK_X[i], BACK_Y[i]
    wk = wk + 2
  end
  for i = NODE_COUNT, 1, -1 do
    local wallDepth = 4.0 + 7.5 * NODE_OPEN[i]
    local wy = min(FRONT_Y[i] - 1.5, BACK_Y[i] + wallDepth)
    if wy < BACK_Y[i] then wy = BACK_Y[i] end
    WALL_POLY[wk], WALL_POLY[wk + 1] = BACK_X[i], wy
    wk = wk + 2
  end
  vg.setFillGradient(setLin(SHARED.fissureBasaltLip, 0, minBackY, 0, minBackY + 14))
  tracePolyN(WALL_POLY, 32)
  vg.fill()
  vg.setFillGradient(nil)

  -- Subtle vertical cliff fracture striations
  vg.setStrokeColor(FISSURE_PAL.crustInk)
  vg.setLineWidth(0.95)
  vg.beginPath()
  for i = 2, NODE_COUNT - 1 do
    local wy = min(FRONT_Y[i] - 1.5, BACK_Y[i] + 4.0 + 7.5 * NODE_OPEN[i])
    if wy - BACK_Y[i] > 2.2 then
      local sx = BACK_X[i] + ((i % 2 == 0) and 4 or -3)
      vg.moveTo(sx, BACK_Y[i] + 0.8)
      vg.lineTo(sx + ((i % 2 == 0) and -1.8 or 1.4), wy - 0.5)
    end
  end
  vg.stroke()

  -- Crisp cool rock top rim & lower step shadow on rear lip
  vg.setStrokeColor(FISSURE_PAL.crustLit)
  vg.setLineWidth(1.15)
  vg.beginPath()
  vg.moveTo(BACK_X[1], BACK_Y[1])
  for i = 2, NODE_COUNT do vg.lineTo(BACK_X[i], BACK_Y[i]) end
  vg.stroke()

  vg.setStrokeColor(FISSURE_PAL.crustInk)
  vg.setLineWidth(1.0)
  vg.beginPath()
  local iLast = NODE_COUNT
  vg.moveTo(WALL_POLY[iLast * 2 + 1], WALL_POLY[iLast * 2 + 2])
  for i = NODE_COUNT - 1, 1, -1 do
    vg.lineTo(WALL_POLY[(NODE_COUNT * 2 - i) * 2 + 1], WALL_POLY[(NODE_COUNT * 2 - i) * 2 + 2])
  end
  vg.stroke()

  -- Contained magma vein + clipped inner ember glow (zero circular leak onto stone)
  if heat > 0.04 then
    local pulse = 0.84 + 0.16 * sin((fc or 0) * 0.14)
    local vk = 1
    for i = 2, 7 do
      local wallY = min(FRONT_Y[i] - 1.5, BACK_Y[i] + 4.0 + 7.5 * NODE_OPEN[i])
      local span = max(0.8, FRONT_Y[i] - wallY)
      local midY = wallY + span * (0.56 + ((i % 2 == 0) and -0.05 or 0.06))
      local halfH = max(0.8, min(4.2, span * 0.24) * (0.5 + 0.5 * heat))
      VEIN_POLY[vk], VEIN_POLY[vk + 1] = BACK_X[i], midY - halfH
      vk = vk + 2
    end
    for i = 7, 2, -1 do
      local wallY = min(FRONT_Y[i] - 1.5, BACK_Y[i] + 4.0 + 7.5 * NODE_OPEN[i])
      local span = max(0.8, FRONT_Y[i] - wallY)
      local midY = wallY + span * (0.56 + ((i % 2 == 0) and -0.05 or 0.06))
      local halfH = max(0.8, min(4.2, span * 0.24) * (0.5 + 0.5 * heat))
      VEIN_POLY[vk], VEIN_POLY[vk + 1] = BACK_X[i], midY + halfH
      vk = vk + 2
    end

    vg.push()
    vg.mulAlpha(clamp01(heat * pulse))
    vg.setFillGradient(setLin(SHARED.fissureMagmaVeins, -72, M.FISSURE_Y + 4, 72, M.FISSURE_Y + 12))
    tracePolyN(VEIN_POLY, 24)
    vg.fill()
    vg.setFillGradient(nil)

    vg.setStrokeColor(heat > 0.55 and FISSURE_PAL.magmaCore or FISSURE_PAL.magmaHot)
    vg.setLineWidth(1.15)
    vg.beginPath()
    for i = 2, 7 do
      local wallY = min(FRONT_Y[i] - 1.5, BACK_Y[i] + 4.0 + 7.5 * NODE_OPEN[i])
      local span = max(0.8, FRONT_Y[i] - wallY)
      local midY = wallY + span * (0.56 + ((i % 2 == 0) and -0.05 or 0.06))
      if i == 2 then vg.moveTo(BACK_X[i], midY) else vg.lineTo(BACK_X[i], midY) end
    end
    vg.stroke()
    vg.pop()

    clipGlowHeat = heat
    clipGlowPulse = pulse
    clipGlowMinY = minBackY
    clipGlowMaxY = maxFrontY
    clipGlowOpen = open
    vg.clip(fissureClipMaskFn, drawContainedMagmaGlow)
  end

  -- Crisp dark seam outline around entire mouth
  vg.setStrokeColor(FISSURE_PAL.crustInk)
  vg.setLineWidth(1.8)
  tracePolyN(FISSURE_POLY, 32)
  vg.stroke()
end

function M.clipAboveFissure(opts, drawContentFn)
  computeFissureGeometry(opts)
  -- 12-vert simple mask: sky box above, serrated FRONT_Y[8..1] floor lip below
  CLIP_POLY[1],  CLIP_POLY[2]  = -260, -380
  CLIP_POLY[3],  CLIP_POLY[4]  =  260, -380
  CLIP_POLY[5],  CLIP_POLY[6]  =  260, FRONT_Y[NODE_COUNT]
  local k = 7
  for i = NODE_COUNT, 1, -1 do
    CLIP_POLY[k], CLIP_POLY[k + 1] = FRONT_X[i], FRONT_Y[i]
    k = k + 2
  end
  CLIP_POLY[23], CLIP_POLY[24] = -260, FRONT_Y[1]
  vg.clip(clipMaskFn, drawContentFn)
end

function M.drawFissureFrontLip(opts, fc)
  local tear = clamp01((opts and opts.tear) or 1.0)
  local heat = clamp01((opts and opts.heat) or 0.0)
  local debris = clamp01((opts and opts.debris) or 0.0)
  local handCrackL = clamp01((opts and opts.handCrackL) or 0.0)
  local handCrackR = clamp01((opts and opts.handCrackR) or 0.0)
  local open = computeFissureGeometry(opts)

  -- 1. Four front asymmetric radial crack branches
  for i = 5, 8 do
    drawSingleRadialCrack(RADIAL_CRACKS[i], tear, heat)
  end

  -- 2. Short impact sub-cracks radiating tightly under planted hands
  if handCrackL > 0.02 then
    local lx, ly = M.getHandAnchorPos(true, opts)
    drawHandImpactCracks(lx, ly + 6, HAND_CRACKS_L, handCrackL, heat)
  end
  if handCrackR > 0.02 then
    local rx, ry = M.getHandAnchorPos(false, opts)
    drawHandImpactCracks(rx, ry + 6, HAND_CRACKS_R, handCrackR, heat)
  end

  -- 3. Serrated broken front lip edge (crisp dark crust, cool outer highlight, subtle warm inner rim)
  if open > 0.025 then
    vg.setLineCap("butt")
    vg.setLineJoin("miter")

    -- Outer ground bevel highlight (+1.8px below crack lip)
    vg.setStrokeColor(FISSURE_PAL.crustLit)
    vg.setLineWidth(1.2)
    vg.beginPath()
    vg.moveTo(FRONT_X[1], FRONT_Y[1] + 1.8)
    for i = 2, NODE_COUNT do vg.lineTo(FRONT_X[i], FRONT_Y[i] + 1.8) end
    vg.stroke()

    -- Crisp dark fractured lip contour
    vg.setStrokeColor(FISSURE_PAL.crustInk)
    vg.setLineWidth(2.6)
    vg.beginPath()
    vg.moveTo(FRONT_X[1], FRONT_Y[1])
    for i = 2, NODE_COUNT do vg.lineTo(FRONT_X[i], FRONT_Y[i]) end
    vg.stroke()

    -- Subtle warm inner bounce light strictly along central lip edge
    if heat > 0.08 then
      vg.push()
      vg.mulAlpha(clamp01(heat * 0.78))
      vg.setStrokeColor(heat > 0.55 and FISSURE_PAL.magmaHot or FISSURE_PAL.magmaMid)
      vg.setLineWidth(1.1)
      vg.beginPath()
      vg.moveTo(FRONT_X[2], FRONT_Y[2] - 0.9)
      for i = 3, 7 do vg.lineTo(FRONT_X[i], FRONT_Y[i] - 0.9) end
      vg.stroke()
      vg.pop()
    end
  end

  -- 4. Four front/flank tilted basalt slabs
  for i = 3, 6 do
    drawBasaltSlab(BASALT_SLABS[i], open, tear, heat)
  end

  -- 5. Subtle deterministic steam wisps, angular basalt chips & pinpoint embers
  drawRisingDebrisAndSteam(open, debris, heat, fc)
end

return M
