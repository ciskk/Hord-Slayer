-- Boss 2: Ignis Lithos, o Monólito Abissal — Tectonic Fissure, Stencil Clipping & 5-Act SPAWN_INTRO (Fases 2-3)
-- Zero-GC module: angular main fracture splitting into jagged back/front lips, 8 asymmetric radial
-- tectonic branches, inner basalt cliff wall with contained magma vein (no circular halo leak),
-- 6 tilted basalt slabs, hand-impact sub-cracks, deterministic stone chips/sparks, serrated vg.clip,
-- and full 5-act hand-gripped tectonic emergence choreographed straight into CHASE.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.abyssalMonolithMaterials")
local worldFx = require("src.render.bosses.abyssalMonolithWorldFx")
local hands = require("src.render.bosses.abyssalMonolithHands")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil
local abs = math.abs
local PI = math.pi
local TAU = PI * 2

local clamp01 = mats.clamp01
local setLin = mats.setLin
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local FISSURE_PAL = mats.FISSURE_PAL
local SHARED = mats.SHARED
local PALS = mats.PALS
local GRADS = mats.GRADS
local ORBITAL_DIST_DEFAULT = mats.ORBITAL_DIST_DEFAULT
local DASH_TETHER = mats.DASH_TETHER

M.FISSURE_Y = 56
local WAIST_PIVOT_Y = -12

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
local WALL_Y  = { 0, 0, 0, 0, 0, 0, 0, 0 }
local VEIN_T  = { 0, 0, 0, 0, 0, 0, 0, 0 }
local VEIN_B  = { 0, 0, 0, 0, 0, 0, 0, 0 }
local VEIN_M  = { 0, 0, 0, 0, 0, 0, 0, 0 }
local CORE_X  = { 0, 0, 0, 0, 0, 0, 0, 0 }
local CORE_BT = { 0, 0, 0, 0, 0, 0, 0, 0 }
local CORE_FB = { 0, 0, 0, 0, 0, 0, 0, 0 }
local BATCH_X   = { 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0 }
local BATCH_Y   = { 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0 }
local BATCH_LP  = { 0, 0, 0, 0 }
local BATCH_GF  = { 0, 0, 0, 0 }
local BATCH_IDX = { 0, 0, 0, 0 }
local FISSURE_POLY = mats.POLY.FISSURE_POLY
local ROCK_SLAB = mats.POLY.ROCK_SLAB

-- Emits strictly convex vertical-sided trapezoids so vg.lua skips pcall(love.math.triangulate)
local function traceFissureTrapezoids(xArr, yTopArr, yBotArr, iStart, iEnd)
  vg.beginPath()
  for i = iStart, iEnd - 1 do
    local x0, x1 = xArr[i], xArr[i + 1]
    vg.moveTo(x0, yTopArr[i])
    vg.lineTo(x1, yTopArr[i + 1])
    vg.lineTo(x1, yBotArr[i + 1])
    vg.lineTo(x0, yBotArr[i])
    vg.closePath()
  end
end

local function clipMaskFn()
  -- 9 strictly convex vertical strips matching sky box above serrated FRONT_Y[1..8] lip
  vg.beginPath()
  vg.moveTo(-260, -380); vg.lineTo(FRONT_X[1], -380); vg.lineTo(FRONT_X[1], FRONT_Y[1]); vg.lineTo(-260, FRONT_Y[1]); vg.closePath()
  for i = 1, NODE_COUNT - 1 do
    local x0, x1 = FRONT_X[i], FRONT_X[i + 1]
    vg.moveTo(x0, -380); vg.lineTo(x1, -380); vg.lineTo(x1, FRONT_Y[i + 1]); vg.lineTo(x0, FRONT_Y[i]); vg.closePath()
  end
  vg.moveTo(FRONT_X[NODE_COUNT], -380); vg.lineTo(260, -380); vg.lineTo(260, FRONT_Y[NODE_COUNT]); vg.lineTo(FRONT_X[NODE_COUNT], FRONT_Y[NODE_COUNT]); vg.closePath()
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

local function drawRadialCracksBatch(idxFrom, idxTo, tear, heat)
  local nAct = 0
  for i = idxFrom, idxTo do
    local c = RADIAL_CRACKS[i]
    local localP = clamp01((tear - c.startTear) / max(0.05, 1.0 - c.startTear))
    if localP > 0.02 then
      nAct = nAct + 1
      BATCH_IDX[nAct] = i
      BATCH_LP[nAct] = localP
      BATCH_GF[nAct] = c.glowFrac
      local ai = c.anchorIdx
      local ax = c.isFront and FRONT_X[ai] or BACK_X[ai]
      local ay = c.isFront and FRONT_Y[ai] or BACK_Y[ai]
      local pts = c.pts
      local base = (nAct - 1) * 5
      BATCH_X[base + 1], BATCH_Y[base + 1] = ax, ay
      for s = 1, 4 do
        BATCH_X[base + s + 1] = ax + pts[(s - 1) * 2 + 1]
        BATCH_Y[base + s + 1] = ay + pts[(s - 1) * 2 + 2]
      end
    end
  end
  if nAct == 0 then return end

  vg.setLineCap("butt")
  vg.setLineJoin("miter")

  -- 1. Batched tapered main trunks (outer crust + inner abyss reusing path for s <= 2)
  for s = 1, 4 do
    local anySeg = false
    vg.beginPath()
    for a = 1, nAct do
      local sf = BATCH_LP[a] * 4.0
      if sf > (s - 1) + 0.02 then
        anySeg = true
        local base = (a - 1) * 5
        local x0, y0 = BATCH_X[base + s], BATCH_Y[base + s]
        local x1, y1 = BATCH_X[base + s + 1], BATCH_Y[base + s + 1]
        if sf < s then
          local rm = sf - (s - 1)
          x1 = x0 + (x1 - x0) * rm
          y1 = y0 + (y1 - y0) * rm
        end
        vg.moveTo(x0, y0)
        vg.lineTo(x1, y1)
      end
    end
    if anySeg then
      local taper = 1.0 - (s - 1) * 0.24
      vg.setStrokeColor(FISSURE_PAL.crackOuter)
      vg.setLineWidth(max(0.55, 3.35 * taper))
      vg.stroke()
      if s <= 2 then
        vg.setStrokeColor(FISSURE_PAL.abyssDeep)
        vg.setLineWidth(max(0.85, 1.50 * taper))
        vg.stroke()
      end
    end
  end

  -- 2. Batched sub-branches sprouting from bIdx vertex
  local anyB1, anyB2 = false, false
  vg.beginPath()
  for a = 1, nAct do
    local c = RADIAL_CRACKS[BATCH_IDX[a]]
    local segFloat = BATCH_LP[a] * 4.0
    local bi = c.bIdx
    if segFloat >= bi - 0.08 then
      local bp = clamp01((segFloat - bi) / max(0.25, 4.0 - bi))
      if bp > 0.04 then
        anyB1 = true
        if bp > 0.5 then anyB2 = true end
        local base = (a - 1) * 5
        local ox, oy = BATCH_X[base + bi + 1], BATCH_Y[base + bi + 1]
        local bx1, by1 = ox + c.bPts[1], oy + c.bPts[2]
        local u1 = min(1.0, bp * 2.0)
        vg.moveTo(ox, oy)
        vg.lineTo(ox + (bx1 - ox) * u1, oy + (by1 - oy) * u1)
      end
    end
  end
  if anyB1 then
    vg.setStrokeColor(FISSURE_PAL.crackOuter)
    vg.setLineWidth(1.55)
    vg.stroke()
    vg.setStrokeColor(FISSURE_PAL.abyssDeep)
    vg.setLineWidth(0.80)
    vg.stroke()
  end
  if anyB2 then
    vg.beginPath()
    for a = 1, nAct do
      local c = RADIAL_CRACKS[BATCH_IDX[a]]
      local segFloat = BATCH_LP[a] * 4.0
      local bi = c.bIdx
      if segFloat >= bi - 0.08 then
        local bp = clamp01((segFloat - bi) / max(0.25, 4.0 - bi))
        if bp > 0.5 then
          local base = (a - 1) * 5
          local ox, oy = BATCH_X[base + bi + 1], BATCH_Y[base + bi + 1]
          local bx1, by1 = ox + c.bPts[1], oy + c.bPts[2]
          local bx2, by2 = ox + c.bPts[3], oy + c.bPts[4]
          local u2 = (bp - 0.5) * 2.0
          vg.moveTo(bx1, by1)
          vg.lineTo(bx1 + (bx2 - bx1) * u2, by1 + (by2 - by1) * u2)
        end
      end
    end
    vg.setStrokeColor(FISSURE_PAL.crackOuter)
    vg.setLineWidth(0.85)
    vg.stroke()
  end

  -- 3. Batched contained ember glow tapering along proximal segments
  if heat > 0.06 then
    local midAlpha = clamp01(heat * 0.88)
    for s = 1, 2 do
      local anyG = false
      vg.beginPath()
      for a = 1, nAct do
        local sf = min(4.0, BATCH_LP[a] * 4.0 * BATCH_GF[a])
        if sf > (s - 1) + 0.02 then
          anyG = true
          local base = (a - 1) * 5
          local x0, y0 = BATCH_X[base + s], BATCH_Y[base + s]
          local x1, y1 = BATCH_X[base + s + 1], BATCH_Y[base + s + 1]
          if sf < s then
            local rm = sf - (s - 1)
            x1 = x0 + (x1 - x0) * rm
            y1 = y0 + (y1 - y0) * rm
          end
          vg.moveTo(x0, y0)
          vg.lineTo(x1, y1)
        end
      end
      if anyG then
        local taper = 1.0 - (s - 1) * 0.24
        vg.setStrokeColor(FISSURE_PAL.magmaMid, midAlpha)
        vg.setLineWidth(max(0.75, 1.08 * taper))
        vg.stroke()
      end
    end

    if heat > 0.45 then
      local anyH = false
      vg.beginPath()
      for a = 1, nAct do
        local sf = min(4.0, BATCH_LP[a] * 4.0 * BATCH_GF[a] * 0.65)
        if sf > 0.02 then
          anyH = true
          local base = (a - 1) * 5
          local x0, y0 = BATCH_X[base + 1], BATCH_Y[base + 1]
          local x1, y1 = BATCH_X[base + 2], BATCH_Y[base + 2]
          if sf < 1.0 then
            x1 = x0 + (x1 - x0) * sf
            y1 = y0 + (y1 - y0) * sf
          end
          vg.moveTo(x0, y0)
          vg.lineTo(x1, y1)
        end
      end
      if anyH then
        vg.setStrokeColor(FISSURE_PAL.magmaHot, clamp01(heat * 0.90))
        vg.setLineWidth(0.60)
        vg.stroke()
      end
    end
  end
end

local function drawHandImpactCracks(ax, ay, cracks, amt, heat)
  if amt <= 0.02 then return end
  local u1 = min(1.0, amt * 2.0)
  vg.setLineCap("butt")
  vg.setLineJoin("miter")

  vg.beginPath()
  for i = 1, #cracks do
    local cr = cracks[i]
    local ox, oy = ax + cr[1], ay + cr[2]
    local mx, my = ax + cr[3], ay + cr[4]
    vg.moveTo(ox, oy)
    vg.lineTo(ox + (mx - ox) * u1, oy + (my - oy) * u1)
  end
  vg.setStrokeColor(FISSURE_PAL.crackOuter)
  vg.setLineWidth(1.9)
  vg.stroke()
  if heat > 0.12 then
    vg.setStrokeColor(FISSURE_PAL.magmaMid, clamp01(heat * 0.78 * amt))
    vg.setLineWidth(0.95)
    vg.stroke()
  end

  if amt > 0.5 then
    local u2 = (amt - 0.5) * 2.0
    vg.beginPath()
    for i = 1, #cracks do
      local cr = cracks[i]
      local mx, my = ax + cr[3], ay + cr[4]
      local ex, ey = ax + cr[5], ay + cr[6]
      vg.moveTo(mx, my)
      vg.lineTo(mx + (ex - mx) * u2, my + (ey - my) * u2)
    end
    vg.setStrokeColor(FISSURE_PAL.crackOuter)
    vg.setLineWidth(1.0)
    vg.stroke()
  end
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

  -- Ground contact shadow underneath heaved slab (direct offset, zero nested push/pop)
  local sy = slab.isFront and 3.8 or 2.8
  vg.setFillColor(0.03, 0.03, 0.05, 0.46 * min(1, heave * 1.4))
  vg.beginPath()
  vg.moveTo(v[1] + 2.5, v[2] + sy)
  vg.lineTo(v[3] + 2.5, v[4] + sy)
  vg.lineTo(v[5] + 2.5, v[6] + sy)
  vg.lineTo(v[7] + 2.5, v[8] + sy)
  vg.lineTo(v[9] + 2.5, v[10] + sy)
  vg.closePath()
  vg.fill()

  -- Main faceted basalt body (crisp flat-lit plane avoids 6 shader binds per fissure)
  vg.setFillColor(FISSURE_PAL.crustMid)
  tracePolyN(ROCK_SLAB, 10)
  vg.fill()

  -- Shaded right chisel plane for solid 3D rock thickness (direct alpha, zero push/pop)
  vg.setFillColor(27 / 255, 31 / 255, 38 / 255, 0.58)
  vg.beginPath()
  vg.moveTo(v[5], v[6])
  vg.lineTo(v[7], v[8])
  vg.lineTo(v[9], v[10])
  vg.lineTo((v[1] + v[9]) * 0.5, (v[2] + v[10]) * 0.5)
  vg.closePath()
  vg.fill()

  -- Lit top-left basalt bevel rim
  vg.setStrokeColor(FISSURE_PAL.crustLit)
  vg.setLineWidth(1.15)
  vg.beginPath()
  vg.moveTo(v[1], v[2])
  vg.lineTo(v[3], v[4])
  vg.lineTo(v[5], v[6])
  vg.stroke()

  -- Subtle warm rim light on the edge facing the fissure when hot (direct alpha, zero push/pop)
  if slab.glowEdge and heat > 0.25 then
    vg.setStrokeColor(1.0, 184 / 255, 77 / 255, clamp01((heat - 0.20) * 0.72 * locOpen))
    vg.setLineWidth(1.1)
    vg.beginPath()
    if slab.isFront then
      vg.moveTo(v[1], v[2]); vg.lineTo(v[3], v[4])
    else
      vg.moveTo(v[9], v[10]); vg.lineTo(v[1], v[2])
    end
    vg.stroke()
  end

  -- Crisp dark ink border
  vg.setStrokeColor(FISSURE_PAL.crustInk)
  vg.setLineWidth(1.3)
  tracePolyN(ROCK_SLAB, 10)
  vg.stroke()

  vg.pop()
end

local function traceTearArm(midX, midY, tear, isLeft, fracMax)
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

local function drawClosedTearCrack(tear, heat, fc)
  if tear <= 0.01 then return end
  local midX = (BACK_X[4] + BACK_X[5]) * 0.5
  local midY = (BACK_Y[4] + BACK_Y[5]) * 0.5
  local pulse = 0.86 + 0.14 * sin((fc or 0) * 0.16)

  vg.setLineCap("butt")
  vg.setLineJoin("miter")
  for sIdx = 1, 2 do
    local isLeft = (sIdx == 1)
    traceTearArm(midX, midY, tear, isLeft, 1.0)
    vg.setStrokeColor(FISSURE_PAL.crackOuter)
    vg.setLineWidth(4.4)
    vg.stroke()
    vg.setStrokeColor(FISSURE_PAL.abyssDeep)
    vg.setLineWidth(2.1)
    vg.stroke()

    if heat > 0.05 then
      traceTearArm(midX, midY, tear, isLeft, 0.72)
      local glowA = clamp01(heat * 0.90 * pulse)
      vg.setStrokeColor(FISSURE_PAL.magmaMid, glowA)
      vg.setLineWidth(1.9)
      vg.stroke()
      vg.setStrokeColor(FISSURE_PAL.magmaHot, glowA)
      vg.setLineWidth(1.1)
      vg.stroke()

      if heat > 0.35 then
        traceTearArm(midX, midY, tear, isLeft, 0.36)
        vg.setStrokeColor(FISSURE_PAL.magmaCore, clamp01((heat - 0.25) * 1.1 * pulse))
        vg.setLineWidth(0.75)
        vg.stroke()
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
      vg.setFillColor((p < 0.35) and FISSURE_PAL.magmaCore or FISSURE_PAL.magmaHot, clamp01(inv * 0.95 * debris * heat))
      vg.beginPath()
      vg.moveTo(px, py - r * 1.6); vg.lineTo(px + r, py)
      vg.lineTo(px, py + r * 1.6); vg.lineTo(px - r, py)
      vg.closePath(); vg.fill()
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

  -- 1. Four rear asymmetric radial crack branches (batched, butt caps)
  drawRadialCracksBatch(1, 4, tear, heat)

  -- 2. Two rear tilted basalt slabs behind the crack mouth
  for i = 1, 2 do
    drawBasaltSlab(BASALT_SLABS[i], open, tear, heat)
  end

  -- 3. Closed tearing fracture vs. opened multi-layered abyss mouth
  if open <= 0.025 then
    drawClosedTearCrack(tear, heat, fc)
    return
  end

  -- Build 16-vert outline polygon in FISSURE_POLY (used strictly for crisp outer stroke)
  local k = 1
  for i = 1, NODE_COUNT do
    FISSURE_POLY[k], FISSURE_POLY[k + 1] = BACK_X[i], BACK_Y[i]
    k = k + 2
  end
  for i = NODE_COUNT, 1, -1 do
    FISSURE_POLY[k], FISSURE_POLY[k + 1] = FRONT_X[i], FRONT_Y[i]
    k = k + 2
  end

  -- Deep abyss fill decomposed into 7 convex trapezoids (zero triangulation)
  vg.setFillColor(FISSURE_PAL.abyssDeep)
  traceFissureTrapezoids(BACK_X, BACK_Y, FRONT_Y, 1, NODE_COUNT)
  vg.fill()

  -- 3D inner basalt cliff wall thickness along rear lip (7 convex trapezoids, clamped inside FRONT_Y)
  for i = 1, NODE_COUNT do
    local wallDepth = 4.0 + 7.5 * NODE_OPEN[i]
    local wy = min(FRONT_Y[i] - 1.5, BACK_Y[i] + wallDepth)
    if wy < BACK_Y[i] then wy = BACK_Y[i] end
    WALL_Y[i] = wy
  end
  vg.setFillColor(FISSURE_PAL.crustShade)
  traceFissureTrapezoids(BACK_X, BACK_Y, WALL_Y, 1, NODE_COUNT)
  vg.fill()

  -- Subtle vertical cliff fracture striations
  vg.setStrokeColor(FISSURE_PAL.crustInk)
  vg.setLineWidth(0.95)
  vg.beginPath()
  for i = 2, NODE_COUNT - 1 do
    local wy = WALL_Y[i]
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
  vg.moveTo(BACK_X[NODE_COUNT], WALL_Y[NODE_COUNT])
  for i = NODE_COUNT - 1, 1, -1 do
    vg.lineTo(BACK_X[i], WALL_Y[i])
  end
  vg.stroke()

  -- Contained magma vein + flat concentric inner ember glow (all convex trapezoids, zero shader binds/triangulation)
  if heat > 0.04 then
    local pulse = 0.84 + 0.16 * sin((fc or 0) * 0.14)
    local hp = clamp01(heat * pulse)
    for i = 2, 7 do
      local wallY = WALL_Y[i]
      local span = max(0.8, FRONT_Y[i] - wallY)
      local midY = wallY + span * (0.56 + ((i % 2 == 0) and -0.05 or 0.06))
      local halfH = max(0.8, min(4.2, span * 0.24) * (0.5 + 0.5 * heat))
      VEIN_M[i] = midY
      VEIN_T[i] = midY - halfH
      VEIN_B[i] = midY + halfH
    end

    vg.setFillColor(FISSURE_PAL.magmaMid, hp)
    traceFissureTrapezoids(BACK_X, VEIN_T, VEIN_B, 2, 7)
    vg.fill()

    vg.setStrokeColor(heat > 0.55 and FISSURE_PAL.magmaCore or FISSURE_PAL.magmaHot, hp)
    vg.setLineWidth(1.15)
    vg.beginPath()
    vg.moveTo(BACK_X[2], VEIN_M[2])
    for i = 3, 7 do vg.lineTo(BACK_X[i], VEIN_M[i]) end
    vg.stroke()

    local cy = (minBackY + maxFrontY) * 0.5 + 2.5
    local a = clamp01(heat * (0.42 + 0.58 * open) * pulse)
    vg.setFillColor(0.92, 0.36, 0.08, 0.30 * a)
    traceFissureTrapezoids(BACK_X, BACK_Y, FRONT_Y, 1, NODE_COUNT)
    vg.fill()

    for i = 2, 7 do
      CORE_X[i] = BACK_X[i] * 0.62
      CORE_BT[i] = cy + (BACK_Y[i] - cy) * 0.62
      CORE_FB[i] = cy + (FRONT_Y[i] - cy) * 0.62
    end
    vg.setFillColor(1.0, 0.74, 0.28, 0.34 * a)
    traceFissureTrapezoids(CORE_X, CORE_BT, CORE_FB, 2, 7)
    vg.fill()
  end

  -- Crisp dark seam outline around entire mouth
  vg.setStrokeColor(FISSURE_PAL.crustInk)
  vg.setLineWidth(1.8)
  tracePolyN(FISSURE_POLY, 32)
  vg.stroke()
end

function M.clipAboveFissure(opts, drawContentFn)
  computeFissureGeometry(opts)
  vg.clip(clipMaskFn, drawContentFn)
end

function M.drawFissureFrontLip(opts, fc)
  local tear = clamp01((opts and opts.tear) or 1.0)
  local heat = clamp01((opts and opts.heat) or 0.0)
  local debris = clamp01((opts and opts.debris) or 0.0)
  local handCrackL = clamp01((opts and opts.handCrackL) or 0.0)
  local handCrackR = clamp01((opts and opts.handCrackR) or 0.0)
  local open = computeFissureGeometry(opts)

  -- 1. Four front asymmetric radial crack branches (batched, butt caps)
  drawRadialCracksBatch(5, 8, tear, heat)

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
      vg.setStrokeColor(heat > 0.55 and FISSURE_PAL.magmaHot or FISSURE_PAL.magmaMid, clamp01(heat * 0.78))
      vg.setLineWidth(1.1)
      vg.beginPath()
      vg.moveTo(FRONT_X[2], FRONT_Y[2] - 0.9)
      for i = 3, 7 do vg.lineTo(FRONT_X[i], FRONT_Y[i] - 0.9) end
      vg.stroke()
    end
  end

  -- 4. Four front/flank tilted basalt slabs
  for i = 3, 6 do
    drawBasaltSlab(BASALT_SLABS[i], open, tear, heat)
  end

  -- 5. Subtle deterministic steam wisps, angular basalt chips & pinpoint embers
  drawRisingDebrisAndSteam(open, debris, heat, fc)
end

-- ============================================================================
-- 5-Act Tectonic SPAWN_INTRO Choreography (Zero-GC, Fase 3)
-- ============================================================================

local function smoothstep(t)
  if t <= 0 then return 0 end
  if t >= 1 then return 1 end
  return t * t * (3 - 2 * t)
end

local function lerp(a, b, t)
  return a + (b - a) * t
end

local function seg(p, a, b)
  if b <= a then return (p >= b) and 1 or 0 end
  return clamp01((p - a) / (b - a))
end

-- Pre-allocated zero-GC scratch tables for the 5-act choreography
local FISSURE_OPTS = {
  tear = 0, open = 0, heat = 0,
  leftBias = 0, rightBias = 0,
  handCrackL = 0, handCrackR = 0,
  debris = 0,
}

local INTRO_WINGS = {
  { side = -1, tier = 1, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 0.0000, zDepth = 1.0, heat = 0.28, shudder = 0, alpha = 0, hidden = true },
  { side =  1, tier = 1, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 1.0472, zDepth = 1.0, heat = 0.28, shudder = 0, alpha = 0, hidden = true },
  { side = -1, tier = 2, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 2.0944, zDepth = 1.0, heat = 0.28, shudder = 0, alpha = 0, hidden = true },
  { side =  1, tier = 2, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 3.1416, zDepth = 1.0, heat = 0.28, shudder = 0, alpha = 0, hidden = true },
  { side = -1, tier = 3, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 4.1888, zDepth = 1.0, heat = 0.28, shudder = 0, alpha = 0, hidden = true },
  { side =  1, tier = 3, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 5.2360, zDepth = 1.0, heat = 0.28, shudder = 0, alpha = 0, hidden = true },
}

local INTRO_SPINE = { gap = 0, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0, cavityHeat = 0.35 }
local INTRO_CHAINS = {
  left  = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0, alpha = 0, hidden = true },
  right = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0, alpha = 0, hidden = true },
}
local INTRO_EYE = { slitOpen = 0.16, lookX = 0.0, lookY = 0.0, flare = 0.0, crackGlow = 0.0, lit = 0.0 }

local INTRO_GAUNTLETS = {
  left  = { x = -62, y = 62, lift = 0, rot =  0.11, grip = 0.90, heat = 0.85, pose = "GROUND_GRIP", spread = 0.68, curl = 0.88, palmScale =  1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0, grounded = false, alpha = 1.0, hidden = true },
  right = { x =  62, y = 62, lift = 0, rot = -0.11, grip = 0.90, heat = 0.85, pose = "GROUND_GRIP", spread = 0.68, curl = 0.88, palmScale = -1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0, grounded = false, alpha = 1.0, hidden = true },
}

local HIDDEN_HAND = { hidden = true }
local CLIP_GAUNTLETS  = { left = HIDDEN_HAND, right = HIDDEN_HAND }
local FRONT_GAUNTLETS = { left = HIDDEN_HAND, right = HIDDEN_HAND }

local CLIP_CTX = {
  e = nil, fc = 0, parts = nil, pal = nil, gr = nil,
  showBody = false, useBodyClip = true,
  bodyX = 0, riseY = 0, bob = 0,
  waistLean = 0, twistX = 0, hipSway = 0, headTilt = 0,
  sqX = 1.0, sqY = 1.0, rimFlash = 0,
  spineDim = true, chestDim = true, headDim = true, isHeadWindup = false,
  showWings = false, hasClipHand = false,
}

local function setHandState(g, x, y, lift, rot, grip, heat, pose, spread, curl, palmScale, scale, lagX, lagY, grounded, alpha, hidden)
  g.x = x; g.y = y; g.lift = lift; g.rot = rot; g.grip = grip; g.heat = heat
  g.pose = pose; g.spread = spread; g.curl = curl; g.palmScale = palmScale
  g.scale = scale; g.wristLagX = lagX; g.wristLagY = lagY
  g.worldOffX = 0; g.worldOffY = 0; g.rotWorld = nil; g.rotWorldMix = 0
  g.zDepth = 1.0; g.trailIntensity = 0
  g.grounded = grounded; g.alpha = alpha; g.hidden = hidden
end

local function hideAllWingsAndChains()
  for i = 1, 6 do
    local w = INTRO_WINGS[i]
    w.hidden = true; w.alpha = 0; w.flare = -0.52; w.dist = -16; w.elev = 12
    w.spinMix = 0; w.zDepth = 1.0; w.heat = 0.28; w.shudder = 0
  end
  local cl, cr = INTRO_CHAINS.left, INTRO_CHAINS.right
  cl.hidden = true; cl.alpha = 0; cl.ang1 = 0; cl.ang2 = 0; cl.slack = 0
  cr.hidden = true; cr.alpha = 0; cr.ang1 = 0; cr.ang2 = 0; cr.slack = 0
end

local function drawMonolithBody(ctx)
  local parts = ctx.parts
  if not parts then return end
  local pal, gr, fc, bob = ctx.pal, ctx.gr, ctx.fc, ctx.bob
  local wl, rf = ctx.waistLean, ctx.rimFlash

  vg.push()
  vg.translate(ctx.bodyX, ctx.riseY)
  if ctx.sqX ~= 1.0 or ctx.sqY ~= 1.0 then
    vg.translate(0, 42); vg.scale(ctx.sqX, ctx.sqY); vg.translate(0, -42)
  end

  if ctx.showWings then
    local hasBehindWing = false
    for i = 1, 6 do
      local zd = INTRO_WINGS[i].zDepth
      if zd ~= nil and zd < 0 then hasBehindWing = true; break end
    end
    if hasBehindWing then
      parts.drawWingsAndChainsPass(bob, fc, false, false, false, false, pal, gr, INTRO_WINGS, INTRO_CHAINS, wl, 0, rf, "behind")
    end
  end

  local drawSpine = (not ctx.useBodyClip) or (ctx.riseY < 95)
  local drawChest = (not ctx.useBodyClip) or (ctx.riseY < 125)

  if drawSpine then
    parts.drawLowerSpineAndObelisk(bob, fc, ctx.spineDim, false, false, pal, gr, INTRO_SPINE, ctx.hipSway, wl, rf)
  end

  vg.push()
  vg.translate(0, WAIST_PIVOT_Y + bob)
  vg.rotate(wl)
  vg.translate(ctx.twistX * 0.45, -(WAIST_PIVOT_Y + bob))

  if drawChest then
    parts.drawHexChestTorso(bob, fc, ctx.chestDim, false, false, pal, gr, 0, rf)
  end
  parts.drawReliquaryHead(ctx.e, bob, fc, ctx.headDim, false, false, ctx.isHeadWindup, false, pal, gr, ctx.headTilt, INTRO_EYE, rf)

  if ctx.showWings then
    parts.drawWingsAndChainsPass(bob, fc, false, false, false, false, pal, gr, INTRO_WINGS, INTRO_CHAINS, wl, 0, rf, "front")
  end

  vg.pop()
  vg.pop()
end

-- Static closure passed to vg.clip (zero per-frame closure allocation)
local function drawClippedInsideChasm()
  local ctx = CLIP_CTX
  if ctx.useBodyClip and ctx.showBody then
    drawMonolithBody(ctx)
  end
  if ctx.hasClipHand then
    hands.drawFloatingPorcelainHands(ctx.e, ctx.bob, ctx.fc, false, false, false, false, ctx.rimFlash, CLIP_GAUNTLETS, nil, false)
  end
end

-- Subtle gold levitation tension filaments linking planted wrist cuffs to clavicles during hoist
local function drawTensionFilaments(lx, ly, rx, ry, ctx, strength, fc, pal)
  local s = clamp01(strength)
  if s <= 0.02 then return end
  local cw, sw = cos(ctx.waistLean), sin(ctx.waistLean)
  local pivY = WAIST_PIVOT_Y + ctx.bob
  local tw = ctx.twistX * 0.45

  for sIdx = 1, 2 do
    local isLeft = (sIdx == 1)
    local side = isLeft and -1 or 1
    local hx = isLeft and (lx + 2) or (rx - 2)
    local hy = isLeft and (ly - 15) or (ry - 15)
    local px, py = side * 24 + tw, -24
    local cx = ctx.bodyX + px * cw - py * sw
    local cy = ctx.riseY + pivY + px * sw + py * cw
    local mx = (hx + cx) * 0.5 - side * 5
    local my = (hy + cy) * 0.5 - 3

    vg.beginPath()
    vg.moveTo(hx, hy)
    vg.quadraticCurveTo(mx, my, cx, cy)

    vg.setStrokeColor(pal.goldShadow, 0.36 * s)
    vg.setLineWidth(2.2)
    vg.stroke()

    vg.setStrokeColor(pal.goldLit, 0.80 * s)
    vg.setLineWidth(1.1)
    vg.stroke()

    vg.setStrokeColor(pal.circuitCore, 0.58 * s)
    vg.setLineWidth(0.55)
    vg.stroke()

    -- Two tiny diamond sparks ascending along the taut gold filament
    for k = 0, 1 do
      local u = ((fc or 0) * 0.032 + k * 0.5 + (isLeft and 0.12 or 0.37)) % 1.0
      local inv = 1.0 - u
      local sx = inv * inv * hx + 2 * inv * u * mx + u * u * cx
      local sy = inv * inv * hy + 2 * inv * u * my + u * u * cy
      local su = sin(u * PI)
      local r = 1.5 * su
      if r > 0.35 then
        vg.setFillColor(pal.circuitCore, 0.88 * s * su)
        vg.beginPath()
        vg.moveTo(sx, sy - r * 1.4); vg.lineTo(sx + r, sy)
        vg.lineTo(sx, sy + r * 1.4); vg.lineTo(sx - r, sy)
        vg.closePath(); vg.fill()
      end
    end
  end
end

-- Crisp 4-point geometric diamond glint matching the reliquary eye silhouette (zero blurry halo)
local function drawEyeIgnitionGlint(ctx, glintAmt, pal)
  local g = clamp01(glintAmt)
  if g <= 0.02 then return end
  local ht = ctx.headTilt or 0
  local ch, sh = cos(ht), sin(ht)
  local ex1 = ctx.twistX * 0.45 + 21.5 * sh
  local ey1 = -36 - 21.5 * ch
  local cw, sw = cos(ctx.waistLean), sin(ctx.waistLean)
  local ex = ctx.bodyX + ex1 * cw - ey1 * sw
  local ey = ctx.riseY + (WAIST_PIVOT_Y + ctx.bob) + ex1 * sw + ey1 * cw
  if ctx.sqX ~= 1.0 or ctx.sqY ~= 1.0 then
    ex = ex * ctx.sqX
    ey = 42 + (ey - 42) * ctx.sqY
  end

  local hw = 20 * g
  local hh = 13 * g
  local ga = 0.94 * g
  vg.setFillColor(pal.eyeHot, ga)
  vg.beginPath()
  vg.moveTo(ex, ey - hh); vg.lineTo(ex + hw * 0.10, ey)
  vg.lineTo(ex, ey + hh); vg.lineTo(ex - hw * 0.10, ey)
  vg.closePath()
  vg.moveTo(ex - hw, ey); vg.lineTo(ex, ey - hh * 0.12)
  vg.lineTo(ex + hw, ey); vg.lineTo(ex, ey + hh * 0.12)
  vg.closePath()
  vg.fill()

  vg.setFillColor(pal.eyeCore, ga)
  vg.beginPath()
  vg.moveTo(ex, ey - hh * 0.68); vg.lineTo(ex + hw * 0.055, ey)
  vg.lineTo(ex, ey + hh * 0.68); vg.lineTo(ex - hw * 0.055, ey)
  vg.closePath()
  vg.moveTo(ex - hw * 0.72, ey); vg.lineTo(ex, ey - hh * 0.075)
  vg.lineTo(ex + hw * 0.72, ey); vg.lineTo(ex, ey + hh * 0.075)
  vg.closePath()
  vg.fill()
end

-- Tight isometric shock crackle where each porcelain hand slams into the basalt lip
local function drawHandSlamCrackle(hx, hy, flashAmt, pal)
  local a = clamp01(flashAmt)
  if a <= 0.02 then return end
  local u = 1.0 - a
  local rx = 16 + u * 22
  vg.push()
  vg.translate(hx, hy)
  vg.scale(1, 0.42)
  vg.mulAlpha(0.88 * a)
  vg.setStrokeColor(pal.goldHi)
  vg.setLineWidth(1.0 + a * 1.4)
  vg.strokeCircle(0, 0, rx, 20)
  vg.setStrokeColor(FISSURE_PAL.magmaHot)
  vg.setLineWidth(1.1)
  vg.beginPath()
  for k = 0, 3 do
    local ang = 0.42 + k * (PI * 0.5) + ((k % 2 == 0) and 0.10 or -0.14)
    local r0 = rx * 0.72
    local r1 = rx * 1.24
    vg.moveTo(cos(ang) * r0, sin(ang) * r0)
    vg.lineTo(cos(ang) * r1, sin(ang) * r1)
  end
  vg.stroke()
  vg.pop()
end

-- Crisp seismic ground wave on roar (zero filled circle!)
local function drawRoarSeismicWave(waveU, pal)
  local u = clamp01(waveU)
  if u <= 0.005 or u >= 0.995 then return end
  local ez = 1.0 - (1.0 - u) * (1.0 - u)
  local a = 1.0 - u
  local r1 = 34 + ez * 261
  local r2 = 20 + ez * 190
  vg.push()
  vg.translate(0, M.FISSURE_Y)
  vg.scale(1, 0.42)

  vg.setStrokeColor(pal.circuitGlow, 0.75 * a)
  vg.setLineWidth(max(1.0, 4.4 * a))
  vg.strokeCircle(0, 0, r1, 48)

  vg.setStrokeColor(pal.goldHi, 0.92 * a)
  vg.setLineWidth(max(0.8, 1.8 * a))
  vg.strokeCircle(0, 0, r1, 48)

  if r2 > 22 then
    vg.setStrokeColor(pal.goldMid, 0.52 * a)
    vg.setLineWidth(max(0.7, 1.6 * a))
    vg.strokeCircle(0, 0, r2, 40)
  end

  vg.setStrokeColor(pal.goldHi, 0.68 * a)
  vg.setLineWidth(max(0.8, 1.5 * a))
  vg.beginPath()
  for k = 0, 7 do
    local ang = (k / 8) * TAU + 0.19
    local rr0 = max(14, r1 - 14)
    local rr1 = r1 + 10 + (k % 2) * 8
    vg.moveTo(cos(ang) * rr0, sin(ang) * rr0)
    vg.lineTo(cos(ang) * rr1, sin(ang) * rr1)
  end
  vg.stroke()

  vg.pop()
end

-- Unmirrored Litocistos spiraling out of the fissure, converging 1:1 with worldFx.drawLitocistos
local function drawIntroLitocistos(e, progress, bob, fc, pal, gr)
  local orbitals = e and e.orbitals
  if not orbitals or #orbitals == 0 then return end
  local nOrbs = #orbitals
  local u = seg(progress, 0.74, 0.87)
  local tetherAlpha = smoothstep(seg(progress, 0.85, 0.96))

  for k = 1, nOrbs do
    local o = orbitals[k]
    if o and o.active and (o.hp == nil or o.hp > 0) then
      local orbU = clamp01(u * 1.28 - (k - 1) * 0.11)
      if orbU > 0.02 then
        local ez = smoothstep(orbU)
        local ang = o.angle or o.orbitAngle or (((k - 1) / max(1, nOrbs)) * TAU)
        local dist = o.dist or ORBITAL_DIST_DEFAULT
        local curDist = dist * ez
        local curAng = ang - (1.0 - ez) * PI * 1.15
        local ox = cos(curAng) * curDist
        local oy = M.FISSURE_Y * (1.0 - ez) + (sin(curAng) * curDist + bob) * ez - sin(ez * PI) * 44

        if orbU < 0.96 then
          vg.push()
          vg.mulAlpha((1.0 - orbU) * 0.75)
          vg.setStrokeGradient(setLin(SHARED.ejectTrail, 0, M.FISSURE_Y, ox, oy))
          vg.setLineWidth(2.6)
          vg.beginPath()
          vg.moveTo(0, M.FISSURE_Y)
          vg.quadraticCurveTo(ox * 0.45, oy + 14, ox, oy)
          vg.stroke()
          vg.setStrokeGradient(nil)
          vg.pop()
        end

        if tetherAlpha > 0.02 then
          vg.setStrokeColor(pal.goldMid, 0.42 * tetherAlpha)
          vg.setLineWidth(1.6)
          vg.setLineDash(DASH_TETHER)
          vg.beginPath()
          vg.moveTo(0, WAIST_PIVOT_Y + bob)
          vg.lineTo(ox, oy)
          vg.stroke()
          vg.setLineDash(nil)
        end

        local sc = 0.45 + 0.55 * clamp01(orbU / 0.35)
        local hpPct = (o.maxHp and o.maxHp > 0) and clamp01((o.hp or 0) / o.maxHp) or 1.0
        local cg = o.chargeGlow or 0
        vg.push()
        vg.translate(ox, oy)
        if sc < 0.999 then vg.scale(sc, sc) end
        worldFx.drawSingleLitocistoBody(0, 0, o.radius or 17, hpPct, cg, o.hitFlash or 0, pal, gr, false, false)
        vg.pop()
      end
    end
  end
end

-- Update Act 1..3 state into CLIP_CTX, FISSURE_OPTS, INTRO_GAUNTLETS
local function evalActs1to3(p, ctx, fo, gl, grh)
  local lxA, lyA, rxA, ryA
  local slamFlashL, slamFlashR, glintAmt = 0, 0, 0

  if p < 0.18 then
    -- Act 1 (0.00 -> 0.18): Closed fracture tears outward across basalt
    local t1 = seg(p, 0.00, 0.18)
    fo.tear = smoothstep(clamp01(t1 * 1.08))
    fo.open = 0.10 * smoothstep(seg(p, 0.11, 0.18))
    fo.heat = lerp(0.18, 0.72, t1)
    fo.leftBias = 0; fo.rightBias = 0
    fo.handCrackL = 0; fo.handCrackR = 0
    fo.debris = lerp(0.08, 0.45, t1)
    ctx.showBody = false
    gl.hidden = true; grh.hidden = true
    return 0, 0, 0, 0, 0, 0, 0, 0
  end

  if p < 0.36 then
    -- Act 2 (0.18 -> 0.36): Left flank widens, left hand climbs out & slams GROUND_GRIP, hood peeks
    local t2 = seg(p, 0.18, 0.36)
    fo.tear = 1.0
    fo.open = lerp(0.10, 0.34, smoothstep(t2))
    fo.leftBias = 0.44 * sin(min(1.0, t2 * 1.15) * PI * 0.5)
    fo.rightBias = 0
    fo.heat = lerp(0.72, 0.86, t2)
    fo.handCrackL = smoothstep(seg(p, 0.275, 0.315))
    fo.handCrackR = 0
    fo.debris = lerp(0.45, 0.72, t2)
    lxA, lyA = M.getHandAnchorPos(true, fo)
    rxA, ryA = M.getHandAnchorPos(false, fo)

    if p < 0.24 then
      local u = smoothstep(seg(p, 0.18, 0.24))
      setHandState(gl, lerp(lxA + 14, lxA + 2, u), lerp(lyA + 26, lyA - 14, u), 0,
        lerp(-0.22, 0.06, u), 0.72, lerp(0.55, 0.80, u), "CLAW_RAKE", 0.78, 0.48, 1.0,
        0.96, 0, 2.2 * (1 - u), false, clamp01(seg(p, 0.18, 0.205)), false)
      CLIP_GAUNTLETS.left = gl; CLIP_GAUNTLETS.right = HIDDEN_HAND
      FRONT_GAUNTLETS.left = HIDDEN_HAND; FRONT_GAUNTLETS.right = HIDDEN_HAND
      ctx.hasClipHand = true
    elseif p < 0.28 then
      local u = seg(p, 0.24, 0.28)
      local ez = u * u
      local sc = (u < 0.875) and lerp(0.96, 1.09, u / 0.875) or lerp(1.09, 1.06, (u - 0.875) / 0.125)
      setHandState(gl, lerp(lxA + 2, lxA, ez), lerp(lyA - 14, lyA, ez), 0,
        lerp(0.06, 0.11, ez), lerp(0.72, 0.90, ez), lerp(0.80, 0.86, ez), "GROUND_GRIP", 0.68,
        lerp(0.55, 0.88, ez), 1.0, sc, 0, -2.6 * sin(u * PI), p >= 0.27, 1.0, false)
      CLIP_GAUNTLETS.left = HIDDEN_HAND; CLIP_GAUNTLETS.right = HIDDEN_HAND
      FRONT_GAUNTLETS.left = gl; FRONT_GAUNTLETS.right = HIDDEN_HAND
    else
      setHandState(gl, lxA, lyA, 0, 0.11, 0.90, 0.84, "GROUND_GRIP", 0.68, 0.88, 1.0, 1.06, 0, 0, true, 1.0, false)
      CLIP_GAUNTLETS.left = HIDDEN_HAND; CLIP_GAUNTLETS.right = HIDDEN_HAND
      FRONT_GAUNTLETS.left = gl; FRONT_GAUNTLETS.right = HIDDEN_HAND
    end
    grh.hidden = true
    if p >= 0.275 and p <= 0.325 then
      slamFlashL = 1.0 - seg(p, 0.275, 0.325)
    end

    local pull = smoothstep(seg(p, 0.275, 0.36))
    ctx.showBody = (pull > 0.005)
    ctx.useBodyClip = true
    ctx.riseY = lerp(156, 118, pull)
    ctx.bodyX = -4 * pull
    ctx.waistLean = 0.06 * pull
    ctx.headTilt = -0.07 * pull
    ctx.spineDim = true; ctx.chestDim = true; ctx.headDim = true
    INTRO_EYE.lit = 0.0; INTRO_EYE.slitOpen = 0.16; INTRO_EYE.flare = 0.0
    return lxA, lyA, rxA, ryA, slamFlashL, 0, 0, 0
  end

  -- Act 3 (0.36 -> 0.50): Right hand slams, head/upper chest emerge, eye ignites, weight compression
  local t3 = seg(p, 0.36, 0.50)
  fo.tear = 1.0
  fo.open = lerp(0.34, 0.72, smoothstep(t3))
  fo.leftBias = lerp(0.44, 0.28, t3)
  fo.rightBias = 0.38 * smoothstep(seg(p, 0.36, 0.45))
  fo.heat = lerp(0.86, 0.94, t3)
  fo.handCrackL = 1.0
  fo.handCrackR = smoothstep(seg(p, 0.435, 0.475))
  fo.debris = lerp(0.72, 0.86, t3)
  lxA, lyA = M.getHandAnchorPos(true, fo)
  rxA, ryA = M.getHandAnchorPos(false, fo)

  local curlComp = lerp(0.88, 0.94, smoothstep(seg(p, 0.46, 0.50)))
  setHandState(gl, lxA, lyA, 0, 0.11, 0.92, 0.88, "GROUND_GRIP", 0.68, curlComp, 1.0, 1.06, 0, 0, true, 1.0, false)
  FRONT_GAUNTLETS.left = gl

  if p < 0.41 then
    local u = smoothstep(seg(p, 0.36, 0.41))
    setHandState(grh, lerp(rxA - 14, rxA - 2, u), lerp(ryA + 26, ryA - 14, u), 0,
      lerp(0.22, -0.06, u), 0.72, lerp(0.55, 0.82, u), "CLAW_RAKE", 0.78, 0.48, 1.0,
      0.96, 0, 2.2 * (1 - u), false, clamp01(seg(p, 0.36, 0.385)), false)
    CLIP_GAUNTLETS.left = HIDDEN_HAND; CLIP_GAUNTLETS.right = grh
    FRONT_GAUNTLETS.right = HIDDEN_HAND
    ctx.hasClipHand = true
  elseif p < 0.445 then
    local u = seg(p, 0.41, 0.445)
    local ez = u * u
    local sc = (u < 0.714) and lerp(0.96, 1.09, u / 0.714) or lerp(1.09, 1.06, (u - 0.714) / 0.286)
    setHandState(grh, lerp(rxA - 2, rxA, ez), lerp(ryA - 14, ryA, ez), 0,
      lerp(-0.06, -0.11, ez), lerp(0.72, 0.90, ez), lerp(0.82, 0.88, ez), "GROUND_GRIP", 0.68,
      lerp(0.55, 0.88, ez), 1.0, sc, 0, -2.6 * sin(u * PI), p >= 0.435, 1.0, false)
    CLIP_GAUNTLETS.left = HIDDEN_HAND; CLIP_GAUNTLETS.right = HIDDEN_HAND
    FRONT_GAUNTLETS.right = grh
  else
    setHandState(grh, rxA, ryA, 0, -0.11, 0.92, 0.88, "GROUND_GRIP", 0.68, curlComp, 1.0, 1.06, 0, 0, true, 1.0, false)
    CLIP_GAUNTLETS.left = HIDDEN_HAND; CLIP_GAUNTLETS.right = HIDDEN_HAND
    FRONT_GAUNTLETS.right = grh
  end
  if p >= 0.435 and p <= 0.485 then
    slamFlashR = 1.0 - seg(p, 0.435, 0.485)
  end

  ctx.showBody = true
  ctx.useBodyClip = true
  if p < 0.46 then
    ctx.riseY = lerp(118, 100, smoothstep(seg(p, 0.36, 0.46)))
  else
    ctx.riseY = lerp(100, 108, smoothstep(seg(p, 0.46, 0.50)))
  end
  if p < 0.44 then
    ctx.bodyX = lerp(-4, 2, smoothstep(seg(p, 0.36, 0.44)))
    ctx.headTilt = lerp(-0.07, 0.05, smoothstep(seg(p, 0.36, 0.44)))
  else
    ctx.bodyX = lerp(2, 0, smoothstep(seg(p, 0.44, 0.50)))
    ctx.headTilt = lerp(0.05, 0.08, smoothstep(seg(p, 0.44, 0.50)))
  end
  ctx.waistLean = lerp(0.06, 0.14, smoothstep(seg(p, 0.44, 0.50)))
  local ig = smoothstep(seg(p, 0.41, 0.46))
  INTRO_EYE.lit = ig
  INTRO_EYE.slitOpen = lerp(0.16, 0.92, ig)
  INTRO_EYE.flare = sin(ig * PI) * 0.85 + 0.45 * ig
  ctx.headDim = (p < 0.415)
  ctx.chestDim = true; ctx.spineDim = true
  if p >= 0.415 and p <= 0.485 then
    glintAmt = sin(seg(p, 0.415, 0.485) * PI)
  end
  return lxA, lyA, rxA, ryA, 0, slamFlashR, glintAmt, 0
end

-- Update Act 4 (heavy 2-pull hoist w/ gold tension filaments -> full unclipped exposure)
local function evalAct4(p, fc, ctx, fo, gl, grh)
  local t4 = seg(p, 0.50, 0.74)
  fo.tear = 1.0
  fo.open = lerp(0.72, 1.00, smoothstep(seg(p, 0.50, 0.62)))
  fo.leftBias = lerp(0.28, 0.08, t4)
  fo.rightBias = lerp(0.38, 0.08, t4)
  fo.heat = (p < 0.68) and lerp(0.94, 1.00, seg(p, 0.50, 0.68)) or lerp(1.00, 0.96, seg(p, 0.68, 0.74))
  fo.handCrackL = 1.0; fo.handCrackR = 1.0
  fo.debris = (p < 0.62) and lerp(0.86, 1.00, seg(p, 0.50, 0.62)) or lerp(1.00, 0.88, seg(p, 0.62, 0.74))
  local lxA, lyA = M.getHandAnchorPos(true, fo)
  local rxA, ryA = M.getHandAnchorPos(false, fo)

  local strain = (p < 0.70) and (sin(fc * 1.6) * 0.5) or 0
  local curl4 = lerp(0.94, 0.92, seg(p, 0.68, 0.74))
  setHandState(gl, lxA + strain, lyA, 0, 0.11, 0.94, 0.92, "GROUND_GRIP", 0.68, curl4, 1.0, 1.06, 0, 0, true, 1.0, false)
  setHandState(grh, rxA - strain, ryA, 0, -0.11, 0.94, 0.92, "GROUND_GRIP", 0.68, curl4, 1.0, 1.06, 0, 0, true, 1.0, false)
  FRONT_GAUNTLETS.left = gl; FRONT_GAUNTLETS.right = grh

  ctx.showBody = true
  ctx.useBodyClip = (p < 0.70)
  ctx.headDim = false
  ctx.chestDim = (p < 0.56)
  ctx.spineDim = (p < 0.63)
  INTRO_EYE.lit = 1.0; INTRO_EYE.slitOpen = 0.92; INTRO_EYE.flare = 0.45

  if p < 0.585 then
    local u = smoothstep(seg(p, 0.50, 0.585))
    ctx.riseY = lerp(108, 62, u)
    ctx.bodyX = -5.5 * sin(seg(p, 0.50, 0.585) * PI)
    ctx.waistLean = lerp(0.14, 0.10, u)
    ctx.headTilt = lerp(0.08, -0.04, u)
  elseif p < 0.605 then
    local u = smoothstep(seg(p, 0.585, 0.605))
    ctx.riseY = lerp(62, 60, u)
    ctx.bodyX = lerp(0, 4.5, u)
    ctx.waistLean = 0.10
    ctx.headTilt = -0.04
  elseif p < 0.65 then
    local u = smoothstep(seg(p, 0.605, 0.65))
    ctx.riseY = lerp(60, 26, u)
    ctx.bodyX = lerp(4.5, 1.0, u)
    ctx.waistLean = lerp(0.10, 0.07, u)
    ctx.headTilt = lerp(-0.04, 0.02, u)
  elseif p < 0.70 then
    local u = smoothstep(seg(p, 0.65, 0.70))
    ctx.riseY = lerp(26, -4, u)
    ctx.bodyX = lerp(1.0, 0.0, u)
    ctx.waistLean = lerp(0.07, 0.01, u)
    ctx.headTilt = lerp(0.02, 0.0, u)
  else
    local u = smoothstep(seg(p, 0.70, 0.74))
    ctx.riseY = lerp(-4, -6, u)
    ctx.bodyX = 0
    ctx.waistLean = lerp(0.01, -0.04, u)
    ctx.headTilt = 0
    INTRO_SPINE.gap = lerp(0, 3.4, u)
    ctx.rimFlash = 0.25 * sin(u * PI)
    return lxA, lyA, rxA, ryA, 0.35 * u, 1.0
  end
  return lxA, lyA, rxA, ryA, 0.0, smoothstep(seg(p, 0.50, 0.54))
end

-- Update Act 5 (release hands, tiered 6-wing unfurl, Litocistos spiral, roar, zero-pop CHASE converge)
local function evalAct5(p, fc, ctx, fo, gl, grh)
  ctx.showBody = true
  ctx.useBodyClip = false
  ctx.spineDim = false; ctx.chestDim = false; ctx.headDim = false
  ctx.showWings = true
  INTRO_EYE.lit = 1.0
  FRONT_GAUNTLETS.left = gl; FRONT_GAUNTLETS.right = grh

  local lxA, lyA, rxA, ryA
  local shadowAlpha, tensionAmt, glintAmt, fissureAlpha = 0.35, 0, 0, 1.0

  if p < 0.87 then
    -- 5a (0.74 -> 0.87): Release ground grip, staggered tier 1->2->3 wings & chains, Litocistos spiral
    local u = seg(p, 0.74, 0.87)
    local ez = smoothstep(u)
    tensionAmt = 1.0 - smoothstep(seg(p, 0.74, 0.78))
    fo.tear = 1.0; fo.open = 1.0
    fo.leftBias = 0.08 * (1 - ez); fo.rightBias = 0.08 * (1 - ez)
    fo.heat = lerp(0.96, 0.90, u)
    fo.handCrackL = 1.0; fo.handCrackR = 1.0
    fo.debris = lerp(0.88, 0.68, u)
    lxA, lyA = M.getHandAnchorPos(true, fo)
    rxA, ryA = M.getHandAnchorPos(false, fo)

    local hPose = (u < 0.16) and "GROUND_GRIP" or ((u < 0.56) and "CLAW_RAKE" or "CHANNEL")
    local hGrd = (u < 0.08)
    local hLagY = 4.2 * sin(u * PI)
    local hY = lerp(lyA, 16, ez) + sin(u * PI) * 4
    local hYR = lerp(ryA, 16, ez) + sin(u * PI) * 4
    setHandState(gl, lerp(lxA, -102, ez), hY, lerp(0, 18, ez), lerp(0.11, -0.22, ez),
      lerp(0.92, 0.22, ez), lerp(0.92, 0.96, ez), hPose, lerp(0.68, 0.92, ez), lerp(0.92, 0.14, ez),
      lerp(1.0, -1.0, ez), lerp(1.06, 1.02, ez), 0, hLagY, hGrd, 1.0, false)
    setHandState(grh, lerp(rxA, 102, ez), hYR, lerp(0, 18, ez), lerp(-0.11, 0.22, ez),
      lerp(0.92, 0.22, ez), lerp(0.92, 0.96, ez), hPose, lerp(0.68, 0.92, ez), lerp(0.92, 0.14, ez),
      lerp(1.0, -1.0, ez), lerp(1.06, 1.02, ez), 0, hLagY, hGrd, 1.0, false)

    for i = 1, 6 do
      local w = INTRO_WINGS[i]
      local tier = ceil(i / 2)
      local wu = seg(p, 0.74 + (tier - 1) * 0.030, 0.74 + (tier - 1) * 0.030 + 0.072)
      local ws = smoothstep(wu)
      w.hidden = (wu <= 0.01)
      w.alpha = clamp01(wu * 2.4)
      w.zDepth = (wu < 0.25) and -1.0 or 1.0
      w.flare = lerp(-0.52, 0.44, ws)
      w.dist = lerp(-16, 10, ws)
      w.elev = lerp(12, -3, ws)
      w.heat = lerp(0.40, 0.90, ws)
      w.shudder = 0.25 * sin(wu * PI)
    end
    local cu = seg(p, 0.80, 0.87)
    local cA = clamp01(cu * 2.2)
    local cAng = 0.34 * sin(cu * PI)
    INTRO_CHAINS.left.hidden = (cu <= 0.01); INTRO_CHAINS.left.alpha = cA; INTRO_CHAINS.left.ang1 = -cAng; INTRO_CHAINS.left.ang2 = -cAng * 1.29
    INTRO_CHAINS.right.hidden = (cu <= 0.01); INTRO_CHAINS.right.alpha = cA; INTRO_CHAINS.right.ang1 = cAng; INTRO_CHAINS.right.ang2 = cAng * 1.29

    ctx.riseY = lerp(-6, -5, ez)
    ctx.waistLean = lerp(-0.04, -0.06, ez)
    INTRO_SPINE.gap = 3.4
    INTRO_EYE.slitOpen = 0.92; INTRO_EYE.flare = lerp(0.45, 0.70, ez)
    shadowAlpha = lerp(0.35, 0.85, ez)
    return lxA, lyA, rxA, ryA, shadowAlpha, tensionAmt, 0, fissureAlpha
  end

  if p < 0.93 then
    -- 5b (0.87 -> 0.93): Roar flare, crisp seismic wave & cooling tectonic fissure
    local u = seg(p, 0.87, 0.93)
    local rEnv = sin(u * PI)
    fo.tear = 1.0
    fo.open = lerp(1.00, 0.48, smoothstep(u))
    fo.leftBias = 0; fo.rightBias = 0
    fo.heat = lerp(0.90, 0.14, smoothstep(u))
    fo.handCrackL = lerp(1.0, 0.45, u); fo.handCrackR = lerp(1.0, 0.45, u)
    fo.debris = lerp(0.68, 0.10, u)
    lxA, lyA = M.getHandAnchorPos(true, fo)
    rxA, ryA = M.getHandAnchorPos(false, fo)

    setHandState(gl, -(102 + 12 * rEnv), 16 - 5 * rEnv, 18 + 8 * rEnv, -(0.22 + 0.08 * rEnv),
      0.20, lerp(0.95, 1.0, rEnv), "CHANNEL", 0.95, 0.10, -1.0, 1.02 + 0.04 * rEnv, 0, 0, false, 1.0, false)
    setHandState(grh, 102 + 12 * rEnv, 16 - 5 * rEnv, 18 + 8 * rEnv, 0.22 + 0.08 * rEnv,
      0.20, lerp(0.95, 1.0, rEnv), "CHANNEL", 0.95, 0.10, -1.0, 1.02 + 0.04 * rEnv, 0, 0, false, 1.0, false)

    for i = 1, 6 do
      local w = INTRO_WINGS[i]
      w.hidden = false; w.alpha = 1.0; w.zDepth = 1.0
      w.flare = lerp(0.44, 0.30, u) + 0.18 * rEnv
      w.dist = lerp(10, 7, u) + 6 * rEnv
      w.elev = lerp(-3, 0, u)
      w.heat = 0.95; w.shudder = 0.65 * rEnv
    end
    local cAng = 0.28 * rEnv + 0.08 * (1 - u)
    INTRO_CHAINS.left.hidden = false; INTRO_CHAINS.left.alpha = 1.0; INTRO_CHAINS.left.ang1 = -cAng; INTRO_CHAINS.left.ang2 = -cAng * 1.25
    INTRO_CHAINS.right.hidden = false; INTRO_CHAINS.right.alpha = 1.0; INTRO_CHAINS.right.ang1 = cAng; INTRO_CHAINS.right.ang2 = cAng * 1.25

    ctx.riseY = lerp(-5, -4, u) - 4.5 * rEnv
    ctx.sqX = 1.0 + 0.06 * rEnv; ctx.sqY = 1.0 - 0.05 * rEnv
    ctx.waistLean = -0.06 - 0.05 * rEnv
    ctx.headTilt = -0.06 * rEnv
    ctx.rimFlash = 0.45 * rEnv
    ctx.isHeadWindup = true
    INTRO_SPINE.gap = lerp(3.4, 2.4, u) + 2.4 * rEnv
    INTRO_EYE.slitOpen = 1.0; INTRO_EYE.flare = 0.70 + 0.30 * rEnv
    glintAmt = rEnv * 0.95
    shadowAlpha = lerp(0.85, 0.95, u)
    return lxA, lyA, rxA, ryA, shadowAlpha, 0, glintAmt, fissureAlpha
  end

  -- 5c (0.93 -> 1.00): Zero-pop convergence to exact CHASE idle pose
  local u = seg(p, 0.93, 1.00)
  local ez = smoothstep(u)
  fo.tear = 1.0
  fo.open = lerp(0.48, 0.36, ez)
  fo.leftBias = 0; fo.rightBias = 0
  fo.heat = lerp(0.14, 0.06, ez)
  fo.handCrackL = lerp(0.45, 0.25, ez); fo.handCrackR = lerp(0.45, 0.25, ez)
  fo.debris = 0
  fissureAlpha = 1.0 - smoothstep(seg(p, 0.94, 1.00))
  lxA, lyA = M.getHandAnchorPos(true, fo)
  rxA, ryA = M.getHandAnchorPos(false, fo)

  setHandState(gl, lerp(-102, -76, ez), lerp(16, 30, ez), lerp(18, -4, ez), lerp(-0.22, 0.12, ez),
    lerp(0.20, 0.16, ez), lerp(0.95, 0.28, ez), (ez > 0.35) and "DORSAL" or "CHANNEL",
    lerp(0.92, 0.68, ez), lerp(0.12, 0.22, ez), lerp(-1.0, 1.0, ez), lerp(1.02, 1.0, ez), 0, 0, false, 1.0, false)
  setHandState(grh, lerp(102, 84, ez), lerp(16, 22, ez), lerp(18, 6, ez), lerp(0.22, -0.18, ez),
    lerp(0.20, 0.42, ez), lerp(0.95, 0.42, ez), (ez > 0.35) and "PALM_UP" or "CHANNEL",
    lerp(0.92, 0.56, ez), lerp(0.12, 0.34, ez), -1.0, lerp(1.02, 1.0, ez), 0, 0, false, 1.0, false)

  for i = 1, 6 do
    local w = INTRO_WINGS[i]
    w.hidden = false; w.alpha = 1.0; w.zDepth = 1.0
    w.flare = lerp(0.30, 0.0, ez)
    w.dist = lerp(7, 0, ez)
    w.elev = 0
    w.heat = lerp(0.95, 0.28, ez)
    w.shudder = 0
  end
  local cAng = 0.08 * (1 - ez)
  INTRO_CHAINS.left.hidden = false; INTRO_CHAINS.left.alpha = 1.0; INTRO_CHAINS.left.ang1 = -cAng; INTRO_CHAINS.left.ang2 = -cAng * 1.15
  INTRO_CHAINS.right.hidden = false; INTRO_CHAINS.right.alpha = 1.0; INTRO_CHAINS.right.ang1 = cAng; INTRO_CHAINS.right.ang2 = cAng * 1.15

  ctx.riseY = lerp(-4, 0, ez)
  ctx.bob = sin(fc * 0.05) * 5 * ez
  ctx.waistLean = lerp(-0.06, 0.11, ez)
  ctx.twistX = lerp(0, 3.0, ez)
  ctx.hipSway = lerp(0, -1.8, ez)
  ctx.headTilt = lerp(0, 0.05, ez)
  INTRO_SPINE.gap = lerp(2.4, 0.0, ez)
  INTRO_EYE.slitOpen = lerp(1.0, 0.72, ez)
  INTRO_EYE.flare = lerp(0.70, 0.15, ez)
  INTRO_EYE.lookX = lerp(0, 0.82, ez)
  INTRO_EYE.lookY = lerp(0, 0.10, ez)
  shadowAlpha = lerp(0.95, 1.0, ez)
  return lxA, lyA, rxA, ryA, shadowAlpha, 0, 0, fissureAlpha
end

-- Pre-allocated query scratch table (zero per-frame alloc)
local QUERY_OPTS = { open = 0, leftBias = 0, rightBias = 0 }

-- World-space coordinates of the planted hand anchor on the fissure lip (zero-GC)
function M.getIntroHandWorldPos(e, isLeft)
  if not e then return 0, M.FISSURE_Y end
  local introMax = max(1, e.introDuration or 360)
  local p = clamp01(1.0 - ((e.introTimer or 0) / introMax))
  local qo = QUERY_OPTS
  if p < 0.18 then
    qo.open = 0.10 * smoothstep(seg(p, 0.11, 0.18))
    qo.leftBias = 0
    qo.rightBias = 0
  elseif p < 0.36 then
    local t2 = seg(p, 0.18, 0.36)
    qo.open = lerp(0.10, 0.34, smoothstep(t2))
    qo.leftBias = 0.44 * sin(min(1.0, t2 * 1.15) * PI * 0.5)
    qo.rightBias = 0
  elseif p < 0.50 then
    local t3 = seg(p, 0.36, 0.50)
    qo.open = lerp(0.34, 0.72, smoothstep(t3))
    qo.leftBias = lerp(0.44, 0.28, t3)
    qo.rightBias = 0.38 * smoothstep(seg(p, 0.36, 0.45))
  elseif p < 0.74 then
    local t4 = seg(p, 0.50, 0.74)
    qo.open = lerp(0.72, 1.00, smoothstep(seg(p, 0.50, 0.62)))
    qo.leftBias = lerp(0.28, 0.08, t4)
    qo.rightBias = lerp(0.38, 0.08, t4)
  else
    qo.open = 1.0
    qo.leftBias = 0
    qo.rightBias = 0
  end
  local hx, hy = M.getHandAnchorPos(isLeft, qo)
  local faceSign = (e.facing == -1) and -1 or 1
  return (e.x or 0) + hx * faceSign, (e.y or 0) + hy
end

-- Dynamic camera framing during the 5-act tectonic SPAWN_INTRO (zero-GC)
function M.getIntroFraming(boss, baseZoom, viewW, viewH)
  local bz = baseZoom or 1.0
  local vw = viewW or 1280
  local vh = viewH or 720
  local introMax = max(1, (boss and boss.introDuration) or 360)
  local p = clamp01(1.0 - (((boss and boss.introTimer) or 0) / introMax))

  local zoomMult
  if p < 0.18 then
    zoomMult = lerp(1.18, 1.22, smoothstep(seg(p, 0.00, 0.18)))
  elseif p < 0.48 then
    zoomMult = lerp(1.22, 1.26, smoothstep(seg(p, 0.18, 0.48)))
  elseif p < 0.76 then
    zoomMult = lerp(1.26, 0.98, smoothstep(seg(p, 0.48, 0.76)))
  elseif p < 0.91 then
    zoomMult = lerp(0.98, 0.94, smoothstep(seg(p, 0.76, 0.91)))
  else
    zoomMult = lerp(0.94, 1.00, smoothstep(seg(p, 0.91, 1.00)))
  end

  local focusOffY
  if p < 0.18 then
    focusOffY = 40
  elseif p < 0.48 then
    focusOffY = lerp(40, 34, smoothstep(seg(p, 0.18, 0.48)))
  elseif p < 0.74 then
    focusOffY = lerp(34, -22, smoothstep(seg(p, 0.48, 0.74)))
  elseif p < 0.91 then
    focusOffY = -22
  else
    focusOffY = lerp(-22, 0, smoothstep(seg(p, 0.91, 1.00)))
  end

  local fitW = max(0.4, (vw - 32) / 310)
  local fitH = max(0.4, (vh - 48) / 290)
  local targetZoom = max(0.4, min(bz * zoomMult, fitW, fitH))
  return targetZoom, (boss and boss.x) or 0, ((boss and boss.y) or 0) + focusOffY
end

-- Master 5-act tectonic emergence entry point (replaces legacy drawMonolithSpawnIntro)
function M.draw(e, fc)
  if not e then return end
  local fCount = fc or 0
  local introMax = max(1, e.introDuration or 360)
  local p = clamp01(1.0 - ((e.introTimer or 0) / introMax))
  local pal, gr = PALS.p1, GRADS.p1
  local faceSign = (e.facing == -1) and -1 or 1
  local ctx = CLIP_CTX
  local fo = FISSURE_OPTS
  local gl, grh = INTRO_GAUNTLETS.left, INTRO_GAUNTLETS.right

  -- Reset reusable scratch state
  ctx.e = e; ctx.fc = fCount; ctx.parts = BODY_PARTS; ctx.pal = pal; ctx.gr = gr
  ctx.showBody = false; ctx.useBodyClip = true
  ctx.bodyX = 0; ctx.riseY = 0; ctx.bob = 0
  ctx.waistLean = 0; ctx.twistX = 0; ctx.hipSway = 0; ctx.headTilt = 0
  ctx.sqX = 1.0; ctx.sqY = 1.0; ctx.rimFlash = 0
  ctx.spineDim = true; ctx.chestDim = true; ctx.headDim = true; ctx.isHeadWindup = false
  ctx.showWings = false; ctx.hasClipHand = false
  INTRO_SPINE.gap = 0; INTRO_SPINE.tier1X = 0; INTRO_SPINE.tier2X = 0; INTRO_SPINE.spireX = 0; INTRO_SPINE.finialLagY = 0
  INTRO_SPINE.cavityHeat = 0.35
  INTRO_EYE.lookX = 0; INTRO_EYE.lookY = 0; INTRO_EYE.crackGlow = 0; INTRO_EYE.lit = 1.0
  CLIP_GAUNTLETS.left = HIDDEN_HAND; CLIP_GAUNTLETS.right = HIDDEN_HAND
  FRONT_GAUNTLETS.left = HIDDEN_HAND; FRONT_GAUNTLETS.right = HIDDEN_HAND
  hideAllWingsAndChains()

  local lxA, lyA, rxA, ryA = 0, 0, 0, 0
  local slamFlashL, slamFlashR, glintAmt = 0, 0, 0
  local shadowAlpha, tensionAmt, fissureAlpha = 0, 0, 1.0

  if p < 0.50 then
    lxA, lyA, rxA, ryA, slamFlashL, slamFlashR, glintAmt, shadowAlpha = evalActs1to3(p, ctx, fo, gl, grh)
  elseif p < 0.74 then
    lxA, lyA, rxA, ryA, shadowAlpha, tensionAmt = evalAct4(p, fCount, ctx, fo, gl, grh)
  else
    lxA, lyA, rxA, ryA, shadowAlpha, tensionAmt, glintAmt, fissureAlpha = evalAct5(p, fCount, ctx, fo, gl, grh)
  end

  local hasFrontHand = (not FRONT_GAUNTLETS.left.hidden) or (not FRONT_GAUNTLETS.right.hidden)

  -- Mirrored boss + fissure stage
  vg.push()
  vg.scale(faceSign, 1)

  if fissureAlpha > 0.01 then
    local fadeF = (fissureAlpha < 0.999)
    if fadeF then vg.push(); vg.mulAlpha(fissureAlpha) end
    M.drawFissureBack(fo, fCount)
    if fadeF then vg.pop() end
  end

  if shadowAlpha > 0.01 then
    local fadeS = (shadowAlpha < 0.999)
    if fadeS then vg.push(); vg.mulAlpha(shadowAlpha) end
    worldFx.drawShadow(e, ctx.bob, false, false, false)
    if fadeS then vg.pop() end
  end

  if (ctx.useBodyClip and ctx.showBody) or ctx.hasClipHand then
    M.clipAboveFissure(fo, drawClippedInsideChasm)
  end

  if fissureAlpha > 0.01 then
    local fadeF = (fissureAlpha < 0.999)
    if fadeF then vg.push(); vg.mulAlpha(fissureAlpha) end
    M.drawFissureFrontLip(fo, fCount)
    if fadeF then vg.pop() end
  end

  if p >= 0.87 and p <= 0.965 then
    drawRoarSeismicWave(seg(p, 0.87, 0.965), pal)
  end

  if (not ctx.useBodyClip) and ctx.showBody then
    drawMonolithBody(ctx)
  end

  if glintAmt > 0.02 then
    drawEyeIgnitionGlint(ctx, glintAmt, pal)
  end

  if tensionAmt > 0.02 then
    drawTensionFilaments(lxA, lyA, rxA, ryA, ctx, tensionAmt, fCount, pal)
  end

  if slamFlashL > 0.02 then
    drawHandSlamCrackle(lxA, lyA + 8, slamFlashL, pal)
  end
  if slamFlashR > 0.02 then
    drawHandSlamCrackle(rxA, ryA + 8, slamFlashR, pal)
  end

  if hasFrontHand then
    hands.drawHandGroundShadows(e, ctx.bob, false, false, false, FRONT_GAUNTLETS)
    hands.drawFloatingPorcelainHands(e, ctx.bob, fCount, false, false, false, false, ctx.rimFlash, FRONT_GAUNTLETS, nil, false)
  end

  vg.pop()

  -- Unmirrored Litocistos spiral (matches worldFx.drawLitocistos 1:1 regardless of facing = ±1)
  if p >= 0.74 then
    drawIntroLitocistos(e, p, ctx.bob, fCount, pal, gr)
  end
end

return M
