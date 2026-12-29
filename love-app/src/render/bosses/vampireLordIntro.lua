-- Boss 1: Lorde Vampírico — Espelho de Sangue, Veias Arteriais, Roseta Gótica, Stencil & Enxame 2.5D (Fase 1)
-- Zero-GC module: asymmetric bleeding arterial veins, dark crimson blood mirror with engraved
-- cathedral rose window (zero blurry outer halos, zero debug squares), strictly convex vg.clip
-- stencil mask along the curved front meniscus, elliptical surface ripples, deterministic droplets,
-- and an 18-bat articulated 2.5D swarm split into behind/front zDepth passes.

local vg = require("src.render.vg")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local sqrt = math.sqrt
local abs = math.abs
local PI = math.pi
local TAU = PI * 2

M.MIRROR_Y = 42
M.MIRROR_RX = 88
M.MIRROR_ASPECT_Y = 0.44

local BODY_PARTS = nil

function M.bindParts(parts)
  BODY_PARTS = parts
end

function M.getParts()
  return BODY_PARTS
end

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

local function lerp(a, b, t)
  return a + (b - a) * t
end

-- Neo-Arcana Gothic palette (crisp, deep crimson, antique gold, wrought iron)
local PAL = {
  veinOuter      = "#120105",
  veinDeep       = "#4a0413",
  veinCore       = "#a80d29",
  veinHot        = "#ff1744",
  mirrorRimDark  = "#0a0104",
  mirrorMeniscus = "#7a0a20",
  mirrorSpec     = "#ff6b81",
  mirrorFlash    = "#ffd6de",
  ironDark       = "#180d14",
  goldDim        = "#7a5e14",
  goldMid        = "#c99e1a",
  goldLit        = "#f1c40f",
  goldHot        = "#ffe699",
  batBack        = "#060002",
  batFront       = "#1d040c",
  batFrontRim    = "rgba(255, 78, 96, 0.58)",
  batScatterRim  = "rgba(255, 96, 114, 0.78)",
  batEye         = "#ff1744",
}

-- Reusable radial gradient descriptor (zero per-frame allocations)
local function makeRadDesc(compiled)
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId,
  }
end

local function setRad(g, x0, y0, r0, x1, y1, r1)
  g.x0, g.y0, g.r0, g.x1, g.y1, g.r1 = x0, y0, max(0, r0), x1, y1, max(0.001, r1)
  return g
end

-- Strictly contained inside the blood mirror ellipse (zero outer radial halo leak)
local G_MIRROR_POOL = makeRadDesc(vg.compileStops({
  { 0.00, "#070003" },
  { 0.56, "#1b0208" },
  { 0.82, "#460513" },
  { 0.95, "#74091f" },
  { 1.00, "#240209" },
}))

-- 8 asymmetric arterial veins (4 rear: 1..4, 4 front: 5..8) radiating organically along stone joints
local ARTERIAL_VEINS = {
  -- Rear quadrant veins (drawn behind mirror body & boss)
  { ang = -2.96, startP = 0.08, w0 = 3.5, glowFrac = 0.54,
    pts = { -22, -4, -46, -15, -67, -9, -92, -20 }, bIdx = 2, bPts = { -14, -14, -29, -18 } },
  { ang = -2.02, startP = 0.00, w0 = 4.0, glowFrac = 0.66,
    pts = { -10, -14, -26, -24, -42, -39, -58, -49 }, bIdx = 2, bPts = { 12, -13, 19, -25 } },
  { ang = -1.16, startP = 0.04, w0 = 3.8, glowFrac = 0.62,
    pts = { 16, -11, 29, -26, 51, -31, 69, -46 }, bIdx = 2, bPts = { -11, -11, -17, -23 } },
  { ang = -0.18, startP = 0.10, w0 = 3.4, glowFrac = 0.50,
    pts = { 23, -3, 47, -11, 68, -6, 86, -14 }, bIdx = 2, bPts = { 12, -12, 24, -16 } },
  -- Front quadrant veins (drawn over floor after stencil clip)
  { ang =  0.24, startP = 0.09, w0 = 3.6, glowFrac = 0.56,
    pts = { 21, 9, 43, 18, 63, 22, 82, 33 }, bIdx = 2, bPts = { 13, -4, 27, 1 } },
  { ang =  0.98, startP = 0.01, w0 = 4.1, glowFrac = 0.68,
    pts = { 9, 15, 22, 31, 36, 40, 49, 55 }, bIdx = 2, bPts = { 18, 3, 33, 9 } },
  { ang =  2.22, startP = 0.03, w0 = 4.0, glowFrac = 0.66,
    pts = { -12, 13, -24, 26, -16, 44, -32, 56 }, bIdx = 2, bPts = { -16, 5, -31, 13 } },
  { ang =  2.76, startP = 0.06, w0 = 3.5, glowFrac = 0.54,
    pts = { -20, 8, -44, 15, -61, 29, -82, 36 }, bIdx = 2, bPts = { -5, 16, -13, 27 } },
}

-- Pre-allocated batch buffers for zero-GC arterial vein rendering
local BATCH_X   = { 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0 }
local BATCH_Y   = { 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0, 0,0,0,0,0 }
local BATCH_LP  = { 0, 0, 0, 0 }
local BATCH_GF  = { 0, 0, 0, 0 }
local BATCH_IDX = { 0, 0, 0, 0 }

-- 10 deterministic low-mist, crimson droplet & micro-spark seeds
local DROPLET_SEEDS = {
  { x = -66, rate = 0.018, phase = 0.06, drift = -10, h = 44, sz = 4.8, kind = 0, rot =  0.3 },
  { x = -46, rate = 0.026, phase = 0.34, drift =  -4, h = 58, sz = 3.5, kind = 1, rot =  0.0 },
  { x = -28, rate = 0.032, phase = 0.72, drift =  -6, h = 68, sz = 2.8, kind = 2, rot =  0.2 },
  { x = -14, rate = 0.021, phase = 0.18, drift =   3, h = 52, sz = 5.4, kind = 0, rot = -0.2 },
  { x =   2, rate = 0.028, phase = 0.52, drift =  -2, h = 72, sz = 3.9, kind = 1, rot =  0.0 },
  { x =  18, rate = 0.034, phase = 0.88, drift =   5, h = 64, sz = 2.6, kind = 2, rot =  0.5 },
  { x =  32, rate = 0.019, phase = 0.41, drift =   8, h = 48, sz = 5.0, kind = 0, rot =  0.4 },
  { x =  48, rate = 0.025, phase = 0.63, drift =   6, h = 60, sz = 3.4, kind = 1, rot =  0.0 },
  { x =  64, rate = 0.030, phase = 0.12, drift =  11, h = 50, sz = 2.5, kind = 2, rot = -0.4 },
  { x =  -4, rate = 0.023, phase = 0.81, drift =  -7, h = 56, sz = 3.2, kind = 1, rot =  0.0 },
}

-- 18 deterministic articulated swarm bats (radius 0.72..1.26, yOff -34..+30, size 7.0..13.2)
local SWARM_BATS = {
  { phase = 0.000, orbitMul = 0.78, yOff = -28, yBobAmp = 6.5, yBobFreq = 0.055, flapFreq = 0.46, flapPhase = 0.2, size =  7.6, tiltBias =  0.14, scatterAng = -0.18, scatterSpeed = 1.08 },
  { phase = 0.349, orbitMul = 1.12, yOff =   8, yBobAmp = 5.2, yBobFreq = 0.048, flapFreq = 0.41, flapPhase = 1.4, size = 11.4, tiltBias = -0.10, scatterAng =  0.34, scatterSpeed = 1.24 },
  { phase = 0.698, orbitMul = 0.88, yOff =  24, yBobAmp = 4.6, yBobFreq = 0.062, flapFreq = 0.52, flapPhase = 2.1, size =  9.2, tiltBias =  0.18, scatterAng =  0.71, scatterSpeed = 0.96 },
  { phase = 1.047, orbitMul = 1.24, yOff = -14, yBobAmp = 7.4, yBobFreq = 0.042, flapFreq = 0.38, flapPhase = 0.9, size = 12.8, tiltBias = -0.12, scatterAng =  1.09, scatterSpeed = 1.32 },
  { phase = 1.396, orbitMul = 0.74, yOff =  -4, yBobAmp = 5.8, yBobFreq = 0.068, flapFreq = 0.55, flapPhase = 3.2, size =  7.2, tiltBias =  0.16, scatterAng =  1.42, scatterSpeed = 0.92 },
  { phase = 1.745, orbitMul = 1.06, yOff = -34, yBobAmp = 6.0, yBobFreq = 0.051, flapFreq = 0.44, flapPhase = 4.0, size = 10.6, tiltBias = -0.14, scatterAng =  1.78, scatterSpeed = 1.18 },
  { phase = 2.094, orbitMul = 0.92, yOff =  18, yBobAmp = 5.4, yBobFreq = 0.058, flapFreq = 0.49, flapPhase = 1.7, size =  8.6, tiltBias =  0.10, scatterAng =  2.14, scatterSpeed = 1.04 },
  { phase = 2.443, orbitMul = 1.18, yOff = -22, yBobAmp = 6.8, yBobFreq = 0.044, flapFreq = 0.40, flapPhase = 5.1, size = 12.0, tiltBias = -0.16, scatterAng =  2.49, scatterSpeed = 1.28 },
  { phase = 2.793, orbitMul = 0.82, yOff =  28, yBobAmp = 4.8, yBobFreq = 0.064, flapFreq = 0.53, flapPhase = 2.8, size =  8.0, tiltBias =  0.12, scatterAng =  2.81, scatterSpeed = 0.98 },
  { phase = 3.142, orbitMul = 1.26, yOff =   2, yBobAmp = 7.2, yBobFreq = 0.040, flapFreq = 0.37, flapPhase = 0.5, size = 13.2, tiltBias = -0.09, scatterAng =  3.12, scatterSpeed = 1.35 },
  { phase = 3.491, orbitMul = 0.72, yOff = -18, yBobAmp = 6.2, yBobFreq = 0.066, flapFreq = 0.56, flapPhase = 3.9, size =  7.0, tiltBias =  0.19, scatterAng =  3.52, scatterSpeed = 0.94 },
  { phase = 3.840, orbitMul = 1.08, yOff =  14, yBobAmp = 5.6, yBobFreq = 0.049, flapFreq = 0.43, flapPhase = 1.1, size = 10.8, tiltBias = -0.13, scatterAng =  3.88, scatterSpeed = 1.21 },
  { phase = 4.189, orbitMul = 0.90, yOff = -30, yBobAmp = 6.6, yBobFreq = 0.056, flapFreq = 0.48, flapPhase = 4.5, size =  9.0, tiltBias =  0.11, scatterAng =  4.21, scatterSpeed = 1.06 },
  { phase = 4.538, orbitMul = 1.20, yOff =  22, yBobAmp = 5.0, yBobFreq = 0.045, flapFreq = 0.39, flapPhase = 2.4, size = 12.2, tiltBias = -0.15, scatterAng =  4.56, scatterSpeed = 1.29 },
  { phase = 4.887, orbitMul = 0.80, yOff =  -8, yBobAmp = 5.9, yBobFreq = 0.061, flapFreq = 0.51, flapPhase = 5.6, size =  7.8, tiltBias =  0.15, scatterAng =  4.91, scatterSpeed = 1.01 },
  { phase = 5.236, orbitMul = 1.14, yOff =  30, yBobAmp = 4.4, yBobFreq = 0.047, flapFreq = 0.42, flapPhase = 3.1, size = 11.2, tiltBias = -0.11, scatterAng =  5.27, scatterSpeed = 1.22 },
  { phase = 5.585, orbitMul = 0.86, yOff = -24, yBobAmp = 6.9, yBobFreq = 0.059, flapFreq = 0.50, flapPhase = 0.8, size =  9.4, tiltBias =  0.13, scatterAng =  5.62, scatterSpeed = 1.11 },
  { phase = 5.934, orbitMul = 1.02, yOff =  10, yBobAmp = 5.5, yBobFreq = 0.053, flapFreq = 0.45, flapPhase = 4.9, size = 10.2, tiltBias = -0.08, scatterAng =  5.96, scatterSpeed = 1.15 },
}

-- Strictly X-ordered 9-point lower rim stencil mask buffers (zero triangulation)
local RIM_COUNT = 9
local RIM_X = { 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local RIM_Y = { 0, 0, 0, 0, 0, 0, 0, 0, 0 }

local function getMirrorRadii(opts)
  local open = clamp01((opts and opts.mirrorOpen) or 0)
  local rx = M.MIRROR_RX * open
  local ry = rx * M.MIRROR_ASPECT_Y
  return rx, ry, open
end

local function computeMirrorRim(opts)
  local rx, ry, open = getMirrorRadii(opts)
  for i = 1, RIM_COUNT do
    local frac = (i - 1) / (RIM_COUNT - 1)
    local theta = PI * (1 - frac) -- PI (left -rx) -> 0 (right +rx)
    RIM_X[i] = cos(theta) * rx
    RIM_Y[i] = M.MIRROR_Y + sin(theta) * ry
  end
  return rx, ry, open
end

-- Static closure for vg.clip (10 strictly convex vertical strips above the curved front meniscus)
local function clipMaskFn()
  vg.beginPath()
  vg.moveTo(-260, -380); vg.lineTo(RIM_X[1], -380); vg.lineTo(RIM_X[1], M.MIRROR_Y); vg.lineTo(-260, M.MIRROR_Y); vg.closePath()
  for i = 1, RIM_COUNT - 1 do
    local x0, x1 = RIM_X[i], RIM_X[i + 1]
    if x1 - x0 > 0.001 then
      vg.moveTo(x0, -380); vg.lineTo(x1, -380); vg.lineTo(x1, RIM_Y[i + 1]); vg.lineTo(x0, RIM_Y[i]); vg.closePath()
    end
  end
  vg.moveTo(RIM_X[RIM_COUNT], -380); vg.lineTo(260, -380); vg.lineTo(260, M.MIRROR_Y); vg.lineTo(RIM_X[RIM_COUNT], M.MIRROR_Y); vg.closePath()
end

-- Exact analytical lower front meniscus Y coordinate at local x
function M.getMirrorSurfaceY(x, opts)
  local rx, ry = getMirrorRadii(opts)
  if rx <= 0.001 or abs(x) >= rx then return M.MIRROR_Y end
  local u = x / rx
  return M.MIRROR_Y + sqrt(max(0, 1 - u * u)) * ry
end

-- Batched 3-layer arterial veins radiating from mirror edge (dark coagulated -> deep venous -> live crimson core)
local function drawArterialVeinsBatch(idxFrom, idxTo, rx, ry, spread, heat)
  local sp = clamp01(spread or 0)
  if sp <= 0.01 then return end

  local nAct = 0
  local baseRx = max(3.5, rx * 0.96)
  local baseRy = max(1.5, ry * 0.96)

  for i = idxFrom, idxTo do
    local v = ARTERIAL_VEINS[i]
    local localP = clamp01((sp - v.startP) / max(0.05, 1.0 - v.startP))
    if localP > 0.02 then
      nAct = nAct + 1
      BATCH_IDX[nAct] = i
      BATCH_LP[nAct] = localP
      BATCH_GF[nAct] = v.glowFrac
      local ax = cos(v.ang) * baseRx
      local ay = M.MIRROR_Y + sin(v.ang) * baseRy
      local pts = v.pts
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

  -- 1. Main trunks: outer coagulated border + deep venous body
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
      vg.setStrokeColor(PAL.veinOuter)
      vg.setLineWidth(max(0.65, 3.8 * taper))
      vg.stroke()
      if s <= 3 then
        vg.setStrokeColor(PAL.veinDeep)
        vg.setLineWidth(max(0.60, 2.1 * taper))
        vg.stroke()
      end
    end
  end

  -- 2. Fine tributary sub-branches
  local anyB1, anyB2 = false, false
  vg.beginPath()
  for a = 1, nAct do
    local v = ARTERIAL_VEINS[BATCH_IDX[a]]
    local segFloat = BATCH_LP[a] * 4.0
    local bi = v.bIdx
    if segFloat >= bi - 0.08 then
      local bp = clamp01((segFloat - bi) / max(0.25, 4.0 - bi))
      if bp > 0.04 then
        anyB1 = true
        if bp > 0.5 then anyB2 = true end
        local base = (a - 1) * 5
        local ox, oy = BATCH_X[base + bi + 1], BATCH_Y[base + bi + 1]
        local bx1, by1 = ox + v.bPts[1], oy + v.bPts[2]
        local u1 = min(1.0, bp * 2.0)
        vg.moveTo(ox, oy)
        vg.lineTo(ox + (bx1 - ox) * u1, oy + (by1 - oy) * u1)
      end
    end
  end
  if anyB1 then
    vg.setStrokeColor(PAL.veinOuter)
    vg.setLineWidth(1.75)
    vg.stroke()
    vg.setStrokeColor(PAL.veinDeep)
    vg.setLineWidth(0.95)
    vg.stroke()
  end
  if anyB2 then
    vg.beginPath()
    for a = 1, nAct do
      local v = ARTERIAL_VEINS[BATCH_IDX[a]]
      local segFloat = BATCH_LP[a] * 4.0
      local bi = v.bIdx
      if segFloat >= bi - 0.08 then
        local bp = clamp01((segFloat - bi) / max(0.25, 4.0 - bi))
        if bp > 0.5 then
          local base = (a - 1) * 5
          local ox, oy = BATCH_X[base + bi + 1], BATCH_Y[base + bi + 1]
          local bx1, by1 = ox + v.bPts[1], oy + v.bPts[2]
          local bx2, by2 = ox + v.bPts[3], oy + v.bPts[4]
          local u2 = (bp - 0.5) * 2.0
          vg.moveTo(bx1, by1)
          vg.lineTo(bx1 + (bx2 - bx1) * u2, by1 + (by2 - by1) * u2)
        end
      end
    end
    vg.setStrokeColor(PAL.veinOuter)
    vg.setLineWidth(0.95)
    vg.stroke()
  end

  -- 3. Contained wet arterial specular filament strictly on proximal segments 1..2
  local h = clamp01(heat or 0)
  if h > 0.06 then
    local coreA = clamp01(h * 0.90)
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
        local taper = 1.0 - (s - 1) * 0.25
        vg.setStrokeColor(PAL.veinCore, coreA)
        vg.setLineWidth(max(0.70, 1.15 * taper))
        vg.stroke()
      end
    end

    if h > 0.42 then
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
        vg.setStrokeColor(PAL.veinHot, clamp01(h * 0.88))
        vg.setLineWidth(0.65)
        vg.stroke()
      end
    end
  end
end

-- Engraved Gothic Cathedral Rose Window (drawn inside flat isometric plane)
local function drawGothicRosette(rx, sealEtch, heat, fc)
  local etch = clamp01(sealEtch or 0)
  if etch <= 0.02 or rx < 6 then return end

  local h = clamp01(heat or 0)
  local rotMain = (fc or 0) * 0.005
  local rotTick = -rotMain * 1.4
  local gr = lerp(122, 241, h) / 255
  local gg = lerp(94, 196, h) / 255
  local gb = lerp(20, 15, h) / 255
  local goldA = clamp01(0.42 + etch * 0.50 + h * 0.08)

  vg.push()
  vg.mulAlpha(min(1, etch * 1.15))

  -- 1. Outer wrought-iron bezel & fine antique gold hairline ring
  vg.setStrokeColor(PAL.ironDark)
  vg.setLineWidth(2.4)
  vg.strokeCircle(0, 0, rx * 1.03, 32)

  vg.setStrokeColor(gr, gg, gb, goldA)
  vg.setLineWidth(1.45)
  vg.strokeCircle(0, 0, rx * 0.99, 32)

  -- 2. Inner concentric architectural rings
  local innerR = rx * 0.72
  local hubR = rx * 0.28
  vg.setStrokeColor(gr, gg, gb, goldA * 0.78)
  vg.setLineWidth(1.15)
  vg.strokeCircle(0, 0, innerR, 28)
  vg.strokeCircle(0, 0, hubR, 20)

  -- 3. 16 counter-rotating thin architectural radial ticks (zero white debug squares)
  vg.push()
  vg.rotate(rotTick)
  vg.setStrokeColor(gr, gg, gb, goldA * 0.68)
  vg.setLineWidth(1.0)
  vg.beginPath()
  for k = 0, 15 do
    local a = (k * TAU) / 16
    local r0 = innerR
    local r1 = (k % 2 == 0) and (rx * 0.95) or (rx * 0.85)
    vg.moveTo(cos(a) * r0, sin(a) * r0)
    vg.lineTo(cos(a) * r1, sin(a) * r1)
  end
  vg.stroke()
  vg.pop()

  -- 4. 8 pointed ogival gothic rose petals growing cleanly from hub outward
  vg.push()
  vg.rotate(rotMain)
  local rIn = rx * 0.36
  local rTip = rx * (0.36 + 0.60 * etch)
  local rMid = (rIn + rTip) * 0.56
  local halfW = 0.26 * (0.45 + 0.55 * etch)
  vg.setStrokeColor(gr, gg, gb, goldA * 0.92)
  vg.setLineWidth(1.35)
  vg.beginPath()
  for p = 0, 7 do
    local a = (p * TAU) / 8
    local bx, by = cos(a) * rIn, sin(a) * rIn
    local tx, ty = cos(a) * rTip, sin(a) * rTip
    local c1x, c1y = cos(a - halfW) * rMid, sin(a - halfW) * rMid
    local c2x, c2y = cos(a + halfW) * rMid, sin(a + halfW) * rMid
    vg.moveTo(bx, by)
    vg.quadraticCurveTo(c1x, c1y, tx, ty, 3)
    vg.moveTo(bx, by)
    vg.quadraticCurveTo(c2x, c2y, tx, ty, 3)
  end
  vg.stroke()

  -- Subtle inner crimson tracing on cardinal ribs when heated
  if h > 0.25 then
    vg.setStrokeColor(PAL.veinHot, clamp01((h - 0.20) * 0.65 * etch))
    vg.setLineWidth(0.95)
    vg.beginPath()
    for p = 0, 3 do
      local a = p * (PI * 0.5)
      vg.moveTo(cos(a) * hubR, sin(a) * hubR)
      vg.lineTo(cos(a) * (rTip * 0.92), sin(a) * (rTip * 0.92))
    end
    vg.stroke()
  end

  -- 5. 4 cardinal heraldic diamond clasps (obsidian + gold outline + ruby dot)
  local claspR = rx * 1.01
  local dr = max(3.0, rx * 0.068)
  for q = 0, 3 do
    local a = q * (PI * 0.5)
    local cx, cy = cos(a) * claspR, sin(a) * claspR
    local nx, ny = cos(a), sin(a)
    local px, py = -ny, nx
    vg.setFillColor(PAL.mirrorRimDark)
    vg.beginPath()
    vg.moveTo(cx + nx * dr, cy + ny * dr)
    vg.lineTo(cx + px * dr, cy + py * dr)
    vg.lineTo(cx - nx * dr, cy - ny * dr)
    vg.lineTo(cx - px * dr, cy - py * dr)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor(gr, gg, gb, min(1, goldA * 1.05))
    vg.setLineWidth(1.25)
    vg.stroke()

    vg.setFillColor(h > 0.25 and PAL.veinHot or PAL.veinCore)
    vg.fillCircle(cx, cy, max(1.4, dr * 0.36), 8)
  end

  vg.pop()
  vg.pop()
end

-- Half-arc concentric elliptical liquid ripples (isometric space)
local function drawMirrorRipples(rx, ripple, heat, fc, a0, a1, count)
  local rip = clamp01(ripple or 0)
  if rip <= 0.02 or rx < 6 then return end
  local h = clamp01(heat or 0)
  for k = 0, count - 1 do
    local phase = ((fc or 0) * 0.024 + k / count) % 1.0
    local rr = rx * (0.20 + phase * 0.72)
    local ra = (1.0 - phase) * rip * (0.36 + 0.30 * h)
    if ra > 0.015 and rr > 3 then
      vg.setStrokeColor(h > 0.45 and PAL.mirrorSpec or PAL.mirrorMeniscus, ra)
      vg.setLineWidth(max(0.9, 2.0 * (1 - phase * 0.55)))
      vg.beginPath()
      vg.arc(0, 0, rr, a0, a1, false, 24)
      vg.stroke()
    end
  end
end

-- Deterministic low wine mist, vertical crimson droplets & 4-point ruby micro-sparks
local function drawRisingDroplets(rx, droplets, heat, fc)
  local dAmt = clamp01(droplets or 0)
  if dAmt <= 0.02 then return end
  local h = clamp01(heat or 0)
  local fCount = fc or 0
  local spread = max(0.25, rx / M.MIRROR_RX)

  for i = 1, #DROPLET_SEEDS do
    local d = DROPLET_SEEDS[i]
    local p = (fCount * d.rate + d.phase) % 1.0
    local inv = 1.0 - p
    local px = d.x * spread + d.drift * p
    local py = M.MIRROR_Y + 1 - p * d.h * (0.45 + 0.55 * dAmt)

    if d.kind == 0 then
      -- Subtle low wine-dark mist puff hugging the mirror surface (alpha <= 0.18)
      local r = d.sz * (1.0 + p * 1.45)
      vg.setFillColor(0.22, 0.02, 0.07, max(0, inv * 0.18 * dAmt))
      vg.fillEllipse(px, py, r * 1.65, r * 0.62, d.rot, 10)
    elseif d.kind == 1 then
      -- Vertical rising crimson blood droplet with pinpoint specular glint
      local sz = d.sz * (0.70 + 0.45 * inv)
      local da = clamp01(inv * 1.15 * dAmt)
      vg.setFillColor(h > 0.45 and PAL.veinHot or PAL.veinCore, da)
      vg.beginPath()
      vg.moveTo(px, py - sz * 1.95)
      vg.quadraticCurveTo(px + sz * 1.05, py + sz * 0.15, px, py + sz * 0.95)
      vg.quadraticCurveTo(px - sz * 1.05, py + sz * 0.15, px, py - sz * 1.95)
      vg.closePath()
      vg.fill()
      vg.setFillColor(PAL.mirrorFlash, da * 0.85)
      vg.fillRect(px - sz * 0.25, py - sz * 0.15, max(0.8, sz * 0.36), max(0.8, sz * 0.46))
    elseif h > 0.25 then
      -- Crisp 4-point diamond ruby micro-spark
      local r = max(0.9, d.sz * 0.72 * inv)
      local sa = clamp01(inv * 0.95 * dAmt * h)
      vg.setFillColor(p < 0.35 and PAL.mirrorFlash or PAL.veinHot, sa)
      vg.beginPath()
      vg.moveTo(px, py - r * 1.7); vg.lineTo(px + r * 0.78, py)
      vg.lineTo(px, py + r * 1.7); vg.lineTo(px - r * 0.78, py)
      vg.closePath()
      vg.fill()
    end
  end
end

-- ============================================================================
-- Public Stage API (Back -> clipAboveMirror(body) -> Front Rim + Swarm 2.5D)
-- ============================================================================

function M.drawMirrorBack(opts, fc)
  local alpha = (opts and opts.alpha ~= nil) and opts.alpha or 1.0
  if alpha <= 0.005 then return end

  local veinSpread = clamp01((opts and opts.veinSpread) or 0)
  local sealEtch = clamp01((opts and opts.sealEtch) or 0)
  local heat = clamp01((opts and opts.heat) or 0)
  local ripple = clamp01((opts and opts.ripple) or 0)
  local rx, ry, open = getMirrorRadii(opts)
  local faded = alpha < 0.999

  if faded then
    vg.push()
    vg.mulAlpha(alpha)
  end

  -- 1. Four rear asymmetric arterial veins
  drawArterialVeinsBatch(1, 4, rx, ry, veinSpread, heat)

  -- 2. Blood Mirror surface + liquid sheen + Gothic Rose Window + rear ripple half
  if open > 0.02 and rx > 1.5 then
    vg.push()
    vg.translate(0, M.MIRROR_Y)
    vg.scale(1, M.MIRROR_ASPECT_Y)

    -- Contained dark arterial blood pool gradient (strictly clipped to rx)
    vg.setFillGradient(setRad(G_MIRROR_POOL, 0, -rx * 0.10, rx * 0.06, 0, 0, rx))
    vg.fillCircle(0, 0, rx, 32)
    vg.setFillGradient(nil)

    -- 3 subtle liquid specular crescent glints shifting slowly inside the mirror
    local sheenA = clamp01(0.16 + 0.18 * heat)
    vg.setStrokeColor(PAL.mirrorSpec, sheenA)
    vg.setLineWidth(1.25)
    for k = 0, 2 do
      local ph = (fc or 0) * 0.08 + k * 2.094
      local rr = rx * (0.28 + k * 0.18)
      local a0 = ph * 0.25 + k * 1.15
      vg.beginPath()
      vg.arc(0, 0, rr, a0, a0 + 0.85 + sin(ph) * 0.22, false, 12)
      vg.stroke()
    end

    -- Engraved Cathedral Rose Window
    if sealEtch > 0.02 then
      drawGothicRosette(rx, sealEtch, heat, fc)
    end

    -- Rear half (PI -> TAU) of concentric elliptical ripples
    if ripple > 0.02 then
      drawMirrorRipples(rx, ripple, heat, fc, PI, TAU, 2)
    end

    vg.pop()
  end

  if faded then
    vg.pop()
  end
end

function M.clipAboveMirror(opts, drawContentFn)
  computeMirrorRim(opts)
  vg.clip(clipMaskFn, drawContentFn)
end

function M.drawMirrorFrontRim(opts, fc)
  local alpha = (opts and opts.alpha ~= nil) and opts.alpha or 1.0
  if alpha <= 0.005 then return end

  local veinSpread = clamp01((opts and opts.veinSpread) or 0)
  local heat = clamp01((opts and opts.heat) or 0)
  local ripple = clamp01((opts and opts.ripple) or 0)
  local droplets = clamp01((opts and opts.droplets) or 0)
  local rx, ry, open = getMirrorRadii(opts)
  local faded = alpha < 0.999

  if faded then
    vg.push()
    vg.mulAlpha(alpha)
  end

  -- 1. Four front asymmetric arterial veins
  drawArterialVeinsBatch(5, 8, rx, ry, veinSpread, heat)

  -- 2. Crisp 3-layer curved front meniscus & front ripple arcs overlapping emerging body seam
  if open > 0.02 and rx > 1.5 then
    vg.push()
    vg.translate(0, M.MIRROR_Y)
    vg.scale(1, M.MIRROR_ASPECT_Y)

    -- Outer coagulated dark border
    vg.setStrokeColor(PAL.mirrorRimDark)
    vg.setLineWidth(3.4)
    vg.beginPath()
    vg.arc(0, 0, rx, 0, PI, false, 32)
    vg.stroke()

    -- Arterial meniscus rim shifting warmer as heat climbs
    vg.setStrokeColor(heat > 0.45 and PAL.veinHot or PAL.mirrorMeniscus, clamp01(0.72 + heat * 0.25))
    vg.setLineWidth(1.65)
    vg.beginPath()
    vg.arc(0, 0, rx * 0.99, 0.04, PI - 0.04, false, 32)
    vg.stroke()

    -- Central wet specular lip highlight + crisp bright crest
    vg.setStrokeColor(PAL.mirrorSpec, clamp01(0.48 + heat * 0.42))
    vg.setLineWidth(1.25)
    vg.beginPath()
    vg.arc(0, 0, rx * 0.985, PI * 0.22, PI * 0.78, false, 20)
    vg.stroke()

    vg.setStrokeColor(PAL.mirrorFlash, clamp01(0.28 + heat * 0.52))
    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.arc(0, 0, rx * 0.98, PI * 0.36, PI * 0.64, false, 12)
    vg.stroke()

    -- Front half (0 -> PI) of 2..3 concentric ripples
    if ripple > 0.02 then
      drawMirrorRipples(rx, ripple, heat, fc, 0, PI, 3)
    end

    vg.pop()
  end

  -- 3. Rising deterministic crimson droplets, low wine mist & micro-sparks
  if droplets > 0.02 then
    drawRisingDroplets(rx, droplets, heat, fc)
  end

  if faded then
    vg.pop()
  end
end

-- 18-bat articulated 2.5D swarm pass ("behind" zDepth < 0, "front" zDepth >= 0)
function M.drawSwarmPass(opts, fc, layer)
  if not BODY_PARTS or not BODY_PARTS.drawArticulatedBat then return end
  local swarmAlpha = clamp01((opts and opts.swarmAlpha) or 0)
  if swarmAlpha <= 0.01 then return end

  local fCount = fc or 0
  local baseR = (opts and opts.swarmRadius) or 84
  local centerY = (opts and opts.swarmCenterY) or (M.MIRROR_Y - 26)
  local height = (opts and opts.swarmHeight) or 46
  local spin = (opts and opts.swarmSpin) or (fCount * 0.055)
  local radialOut = clamp01((opts and opts.swarmRadialOut) or 0)
  local eyeGlow = clamp01((opts and opts.swarmEyeGlow) or 0)
  local isBehind = (layer == "behind")
  local drawBat = BODY_PARTS.drawArticulatedBat
  local bodyCol = isBehind and PAL.batBack or PAL.batFront
  local rimCol = (not isBehind) and PAL.batFrontRim or nil
  local eyeCol = (eyeGlow > 0.25) and PAL.batEye or nil
  local hScale = height / 46

  for i = 1, #SWARM_BATS do
    local b = SWARM_BATS[i]
    local speedVar = 0.85 + 0.30 * ((i % 3) * 0.5)
    local orbitAng = b.phase + spin * speedVar
    local zDepth = sin(orbitAng)

    if (isBehind and zDepth < 0) or ((not isBehind) and zDepth >= 0) then
      local orbR = baseR * b.orbitMul
      local ox = cos(orbitAng) * orbR
      local oy = centerY + b.yOff * hScale + sin(fCount * b.yBobFreq + b.phase) * b.yBobAmp * hScale + zDepth * (18 * hScale)

      local bx, by, tilt
      if radialOut > 0.005 then
        local scDist = orbR + (95 + 155 * b.scatterSpeed) * radialOut
        local sx = cos(b.scatterAng) * scDist
        local sy = centerY + sin(b.scatterAng) * scDist * 0.58 - radialOut * 24
        local mix = min(1.0, radialOut * 1.15)
        bx = lerp(ox, sx, mix)
        by = lerp(oy, sy, mix)
        local orbTilt = sin(orbitAng) * -0.26 + b.tiltBias
        local scTilt = cos(b.scatterAng) * 0.42
        tilt = lerp(orbTilt, scTilt, mix)
      else
        bx = ox
        by = oy
        tilt = sin(orbitAng) * -0.26 + b.tiltBias
      end

      local persp = 0.78 + 0.34 * ((zDepth + 1) * 0.5)
      local flap = sin(fCount * b.flapFreq + b.flapPhase) * (b.size * 0.55)
      local fadeOut = (radialOut > 0.76) and (1.0 - (radialOut - 0.76) / 0.24) or 1.0
      local batAlpha = swarmAlpha * (isBehind and 0.82 or 1.0) * fadeOut
      if batAlpha > 0.01 then
        local activeRim = (radialOut > 0.05) and PAL.batScatterRim or rimCol
        drawBat(bx, by, b.size * persp, flap, tilt, batAlpha, bodyCol, eyeCol, activeRim)
      end
    end
  end
end

-- ============================================================================
-- 5-Act Ritual SPAWN_INTRO Choreography ("O Ritual do Trono Carmesim", Zero-GC)
-- ============================================================================

local function smoothstep(t)
  if t <= 0 then return 0 end
  if t >= 1 then return 1 end
  return t * t * (3 - 2 * t)
end

local function seg(p, a, b)
  if b <= a then return (p >= b) and 1 or 0 end
  return clamp01((p - a) / (b - a))
end

-- Pre-allocated reusable option & context tables (zero per-frame allocations)
local STAGE_OPTS = {
  veinSpread = 0, mirrorOpen = 0, sealEtch = 0, heat = 0, ripple = 0, droplets = 0, alpha = 1,
  swarmAlpha = 0, swarmRadius = 84, swarmCenterY = M.MIRROR_Y - 26, swarmHeight = 46,
  swarmSpin = 0, swarmRadialOut = 0, swarmEyeGlow = 0,
}
local CAPE_OPTS   = { dim = false, capeOpen = 1.0, hideOrbitBats = true }
local WING_OPTS   = { dim = false, veinGlow = 0.0 }
local ARMOR_OPTS  = { dim = false, heartGlow = 0.0, heartPulse = 0.0, trimGlow = 0.0 }
local JABOT_OPTS  = { dim = false }
local HEAD_OPTS   = {
  dim = false, headTilt = 0.0, eyeLit = 0.0, eyeFlare = 0.0, fangDrop = 0.0, rubyFlare = 0.0,
  earFlare = 0.0, wingFlap = 0.0,
}
local ARMS_OPTS   = {
  dim = false, spread = 0.0, reach = nil, liftY = 0.0, rightLiftY = 0.0, rightReachX = 0.0,
  clawGlow = 0.0, reveal = 0.0, leftReveal = 0.0, rightReveal = 0.0,
  rightGrip = nil, cleaveProg = 0.0,
}
local SCYTHE_OPTS = {
  progress = 0.0, alpha = 0.0, rotOffset = 0.0, scaleMult = 1.0,
  gripX = nil, gripY = nil, drawGripFingers = false, gripAlpha = 1.0,
  isEnraged = false, dim = false, isCleaving = false, isFollowThrough = false,
}
local SHADOW_OPTS = { alpha = 0.0 }

local CLIP_CTX = {
  e = nil, fc = 0,
  showBody = false, useBodyClip = true,
  showWings = false, showArms = false, showScythe = false,
  cocoonDim = true,
  riseY = 0, bob = 0, lean = 0, sqX = 1.0, sqY = 1.0,
  wingSpan = 0.22, wingFlap = 0,
  eyeGlint = 0, heartWave = 0, scytheFilament = 0, roarWaveU = 0,
}

local function drawVampireBody(ctx)
  local parts = BODY_PARTS
  if not parts then return end
  local bob = ctx.bob
  local fc = ctx.fc

  vg.push()
  vg.translate(0, ctx.riseY)
  if ctx.sqX ~= 1.0 or ctx.sqY ~= 1.0 then
    vg.translate(0, 42)
    vg.scale(ctx.sqX, ctx.sqY)
    vg.translate(0, -42)
  end
  if ctx.lean ~= 0 then
    vg.translate(0, 12)
    vg.rotate(ctx.lean)
    vg.translate(0, -12)
  end

  if ctx.showWings then
    parts.drawSingleWing(-1, ctx.wingFlap, ctx.wingSpan, false, false, fc, WING_OPTS)
    parts.drawSingleWing(1, ctx.wingFlap, ctx.wingSpan, false, false, fc, WING_OPTS)
  end

  parts.drawFluidCape(bob, fc, false, false, CAPE_OPTS)
  parts.drawGothicArmor(bob, fc, false, false, ARMOR_OPTS)
  parts.drawAristocraticJabot(bob, fc, false, false, JABOT_OPTS)
  if CAPE_OPTS.capeOpen < 0.98 then
    parts.drawCocoonFrontWrap(bob, fc, CAPE_OPTS.capeOpen, ctx.cocoonDim)
  end
  parts.drawHeadAndFace(bob, fc, false, false, HEAD_OPTS)
  if ctx.showArms then
    parts.drawClawsAndArms(bob, fc, false, false, false, false, nil, ARMS_OPTS)
  end
  if ctx.showScythe and SCYTHE_OPTS.alpha > 0.01 then
    parts.drawBloodScythe(ctx.e, bob, fc, SCYTHE_OPTS)
  end

  vg.pop()
end

-- Static closure passed to M.clipAboveMirror (zero per-frame closure alloc)
local function drawClippedVampireBody()
  drawVampireBody(CLIP_CTX)
end

-- Crisp 4-point geometric crimson-white star glints synced to headTilt & torso transforms
local function drawEyeIgnitionGlints(ctx, glintAmt)
  local g = clamp01(glintAmt)
  if g <= 0.02 then return end
  local headY = -35 + ctx.bob
  local ht = HEAD_OPTS.headTilt or 0
  local hw = 13.5 * g
  local hh = 8.5 * g
  local ga = 0.95 * g

  vg.push()
  vg.translate(0, ctx.riseY)
  if ctx.sqX ~= 1.0 or ctx.sqY ~= 1.0 then
    vg.translate(0, 42)
    vg.scale(ctx.sqX, ctx.sqY)
    vg.translate(0, -42)
  end
  if ctx.lean ~= 0 then
    vg.translate(0, 12)
    vg.rotate(ctx.lean)
    vg.translate(0, -12)
  end
  if ht ~= 0 then
    vg.translate(0, headY + 14)
    vg.rotate(ht)
    vg.translate(0, -(headY + 14))
  end

  for side = -1, 1, 2 do
    local ex = side * 5.5
    local ey = headY - 1
    vg.setFillColor(1, 23 / 255, 68 / 255, ga)
    vg.beginPath()
    vg.moveTo(ex, ey - hh); vg.lineTo(ex + hw * 0.12, ey)
    vg.lineTo(ex, ey + hh); vg.lineTo(ex - hw * 0.12, ey)
    vg.closePath()
    vg.moveTo(ex - hw, ey); vg.lineTo(ex, ey - hh * 0.14)
    vg.lineTo(ex + hw, ey); vg.lineTo(ex, ey + hh * 0.14)
    vg.closePath()
    vg.fill()

    vg.setFillColor(1, 1, 1, ga)
    vg.beginPath()
    vg.moveTo(ex, ey - hh * 0.65); vg.lineTo(ex + hw * 0.06, ey)
    vg.lineTo(ex, ey + hh * 0.65); vg.lineTo(ex - hw * 0.06, ey)
    vg.closePath()
    vg.moveTo(ex - hw * 0.72, ey); vg.lineTo(ex, ey - hh * 0.08)
    vg.lineTo(ex + hw * 0.72, ey); vg.lineTo(ex, ey + hh * 0.08)
    vg.closePath()
    vg.fill()
  end

  vg.pop()
end

-- Sharp double ring emanating from Heart Reliquary during Act 3 Lub-Dub beat
local function drawHeartPulseRing(ctx, waveU)
  local u = clamp01(waveU)
  if u <= 0.01 or u >= 0.99 then return end
  local a = 1.0 - u * 0.65
  local r1 = 14 + u * 44
  local r2 = 8 + u * 28
  local cx = 0
  local cy = 2 + ctx.bob + ctx.riseY

  vg.setStrokeColor(PAL.veinHot, 0.95 * a)
  vg.setLineWidth(max(1.0, 2.8 * a))
  vg.strokeCircle(cx, cy, r1, 24)

  vg.setStrokeColor(PAL.goldLit, 0.88 * a)
  vg.setLineWidth(max(0.8, 1.6 * a))
  vg.strokeCircle(cx, cy, r2, 20)
end

-- Two arterial blood filaments pulling up from the Blood Mirror into the condensing Blood Scythe (Act 4b)
local function drawScytheBloodFilaments(ctx, amt, fc)
  local s = clamp01(amt)
  if s <= 0.02 then return end
  local baseX = SCYTHE_OPTS.gripX or 46
  local baseY = (SCYTHE_OPTS.gripY or (2 + ctx.bob)) + ctx.riseY
  local fCount = fc or 0

  for k = 0, 1 do
    local x0 = (k == 0) and 22 or 40
    local y0 = M.MIRROR_Y + ((k == 0) and -4 or 2)
    local tx = (k == 0) and baseX or (baseX + 6)
    local ty = (k == 0) and baseY or (baseY - 54)
    local mx = (k == 0) and (x0 + 18) or (tx + 22)
    local my = (y0 + ty) * 0.5 - ((k == 0) and 6 or -8)

    vg.beginPath()
    vg.moveTo(x0, y0)
    vg.quadraticCurveTo(mx, my, tx, ty)
    vg.setStrokeColor(PAL.veinOuter, 0.55 * s)
    vg.setLineWidth(3.0)
    vg.stroke()
    vg.setStrokeColor(PAL.veinHot, 0.90 * s)
    vg.setLineWidth(1.45)
    vg.stroke()
    vg.setStrokeColor(PAL.goldHot, 0.72 * s)
    vg.setLineWidth(0.65)
    vg.stroke()

    local u = (fCount * 0.045 + k * 0.5) % 1.0
    local inv = 1.0 - u
    local sx = inv * inv * x0 + 2 * inv * u * mx + u * u * tx
    local sy = inv * inv * y0 + 2 * inv * u * my + u * u * ty
    local r = 2.6 * sin(u * PI)
    if r > 0.4 then
      vg.setFillColor(PAL.mirrorFlash, 0.92 * s)
      vg.beginPath()
      vg.moveTo(sx, sy - r * 1.4); vg.lineTo(sx + r, sy)
      vg.lineTo(sx, sy + r * 1.4); vg.lineTo(sx - r, sy)
      vg.closePath()
      vg.fill()
    end
  end
end

-- Crisp isometric crimson-gold ground shockwave on Act 5b roar (zero blurred filled circle)
local function drawRoarCrimsonWave(waveU)
  local u = clamp01(waveU)
  if u <= 0.005 or u >= 0.995 then return end
  local ez = 1.0 - (1.0 - u) * (1.0 - u)
  local a = 1.0 - u
  local r1 = 30 + ez * 230
  local r2 = 18 + ez * 167

  vg.push()
  vg.translate(0, M.MIRROR_Y)
  vg.scale(1, M.MIRROR_ASPECT_Y)

  vg.setStrokeColor(PAL.veinHot, 0.84 * a)
  vg.setLineWidth(max(1.0, 4.6 * a))
  vg.strokeCircle(0, 0, r1, 48)

  vg.setStrokeColor(PAL.goldLit, 0.90 * a)
  vg.setLineWidth(max(0.8, 1.8 * a))
  vg.strokeCircle(0, 0, r1 * 0.985, 48)

  if r2 > 20 then
    vg.setStrokeColor(PAL.mirrorSpec, 0.62 * a)
    vg.setLineWidth(max(0.7, 1.7 * a))
    vg.strokeCircle(0, 0, r2, 40)
  end

  vg.setStrokeColor(PAL.goldLit, 0.72 * a)
  vg.setLineWidth(max(0.8, 1.6 * a))
  vg.beginPath()
  for k = 0, 7 do
    local ang = (k / 8) * TAU + 0.24
    local rr0 = max(14, r1 - 16)
    local rr1 = r1 + 10 + (k % 2) * 8
    vg.moveTo(cos(ang) * rr0, sin(ang) * rr0)
    vg.lineTo(cos(ang) * rr1, sin(ang) * rr1)
  end
  vg.stroke()

  vg.pop()
end

local function evalActs1to3(p, fc, ctx, so)
  if p < 0.18 then
    -- Act 1 (0.00 -> 0.18): Bleeding arterial veins, mirror pool opens, rose window starts etching
    local t1 = seg(p, 0.00, 0.18)
    so.veinSpread = smoothstep(t1)
    so.mirrorOpen = 0.56 * smoothstep(seg(p, 0.05, 0.18))
    so.sealEtch = 0.42 * smoothstep(seg(p, 0.08, 0.18))
    so.heat = lerp(0.18, 0.58, t1)
    so.ripple = 0.28 * smoothstep(seg(p, 0.05, 0.18))
    so.droplets = lerp(0.08, 0.40, t1)
    if p >= 0.12 then
      local s1 = smoothstep(seg(p, 0.12, 0.18))
      so.swarmAlpha = 0.35 * s1
      so.swarmRadius = lerp(240, 195, s1)
      so.swarmCenterY = M.MIRROR_Y - 6
    else
      so.swarmAlpha = 0
    end
    so.swarmSpin = fc * 0.055
    ctx.showBody = false
    return
  end

  if p < 0.38 then
    -- Act 2 (0.18 -> 0.38): Swarm converges, draped cocoon rises cleanly through stencil mask
    local t2 = seg(p, 0.18, 0.38)
    so.veinSpread = 1.0
    so.mirrorOpen = lerp(0.56, 1.00, smoothstep(seg(p, 0.18, 0.32)))
    so.sealEtch = lerp(0.42, 0.92, smoothstep(t2))
    so.heat = lerp(0.58, 0.78, t2)
    so.ripple = lerp(0.28, 0.82, smoothstep(t2))
    so.droplets = lerp(0.40, 0.72, t2)
    so.swarmAlpha = lerp(0.35, 0.95, smoothstep(t2))
    so.swarmRadius = lerp(195, 76, smoothstep(t2))
    so.swarmCenterY = lerp(M.MIRROR_Y - 6, M.MIRROR_Y - 26, smoothstep(t2))
    so.swarmSpin = fc * 0.068

    if p >= 0.22 then
      local u = smoothstep(seg(p, 0.22, 0.38))
      ctx.showBody = true
      ctx.useBodyClip = true
      ctx.riseY = lerp(136, 46, u)
      ctx.cocoonDim = true
      CAPE_OPTS.dim = true; CAPE_OPTS.capeOpen = 0.04; CAPE_OPTS.hideOrbitBats = true
      ARMOR_OPTS.dim = true; ARMOR_OPTS.heartGlow = 0.0; ARMOR_OPTS.heartPulse = 0.0; ARMOR_OPTS.trimGlow = 0.0
      JABOT_OPTS.dim = true
      HEAD_OPTS.dim = true; HEAD_OPTS.headTilt = lerp(0.14, 0.10, u); HEAD_OPTS.eyeLit = 0.0; HEAD_OPTS.eyeFlare = 0.0; HEAD_OPTS.fangDrop = 0.0; HEAD_OPTS.rubyFlare = 0.0; HEAD_OPTS.earFlare = 0.0; HEAD_OPTS.wingFlap = 0.0
    else
      ctx.showBody = false
    end
    return
  end

  -- Act 3 (0.38 -> 0.56): Head rises, eyes ignite with 4-point glints, Heart Reliquary Lub-Dub
  local t3 = seg(p, 0.38, 0.56)
  so.veinSpread = 1.0
  so.mirrorOpen = 1.00
  so.sealEtch = lerp(0.92, 1.00, smoothstep(seg(p, 0.38, 0.46)))
  so.heat = lerp(0.78, 0.94, t3)
  so.ripple = lerp(0.82, 0.86, t3)
  so.droplets = lerp(0.72, 0.80, t3)
  so.swarmAlpha = 0.95
  so.swarmRadius = lerp(76, 86, smoothstep(seg(p, 0.46, 0.56)))
  so.swarmCenterY = M.MIRROR_Y - 26
  so.swarmSpin = fc * 0.068

  ctx.showBody = true
  ctx.useBodyClip = true
  ctx.riseY = lerp(46, 12, smoothstep(t3))
  CAPE_OPTS.capeOpen = lerp(0.04, 0.16, smoothstep(seg(p, 0.46, 0.56)))
  CAPE_OPTS.hideOrbitBats = true
  ctx.cocoonDim = (p < 0.50)
  CAPE_OPTS.dim = (p < 0.50)
  ARMOR_OPTS.dim = (p < 0.48)
  JABOT_OPTS.dim = (p < 0.48)
  HEAD_OPTS.dim = (p < 0.415)

  -- Eye ignition & crown flare (0.405 -> 0.455)
  local eyeU = smoothstep(seg(p, 0.405, 0.455))
  HEAD_OPTS.headTilt = lerp(0.10, -0.04, eyeU)
  HEAD_OPTS.eyeLit = eyeU
  HEAD_OPTS.eyeFlare = lerp(0.0, 0.25, eyeU) + sin(eyeU * PI) * 0.80
  HEAD_OPTS.rubyFlare = lerp(0.0, 0.22, eyeU) + sin(eyeU * PI) * 0.72
  HEAD_OPTS.fangDrop = 0.0
  so.swarmEyeGlow = eyeU
  if p >= 0.41 and p <= 0.485 then
    ctx.eyeGlint = sin(seg(p, 0.41, 0.485) * PI)
  end

  -- Heart Reliquary double Lub-Dub beat (0.465 -> 0.55)
  local hU = seg(p, 0.465, 0.55)
  local hEnv = smoothstep(hU)
  local beat1 = sin(clamp01(hU / 0.45) * PI)
  local beat2 = (hU >= 0.45) and sin(clamp01((hU - 0.45) / 0.55) * PI) or 0
  ARMOR_OPTS.heartGlow = hEnv
  ARMOR_OPTS.heartPulse = (beat1 * 2.6 + beat2 * 1.9) * (1.0 - max(0, (p - 0.54) / 0.02))
  ARMOR_OPTS.trimGlow = lerp(0.0, 0.85, hEnv) + beat1 * 0.35
  if p >= 0.47 and p <= 0.55 then
    ctx.heartWave = seg(p, 0.47, 0.55)
  end

  -- Show tucked wings/arms subtly right at p=0.56 boundary for zero-pop into Act 4a
  if p >= 0.545 then
    local wIn = smoothstep(seg(p, 0.545, 0.56))
    ctx.showWings = true
    ctx.wingSpan = 0.22 * wIn
    ctx.wingFlap = 12
    WING_OPTS.dim = false
    WING_OPTS.veinGlow = 0.25 * wIn
    ctx.showArms = true
    ARMS_OPTS.dim = false
    ARMS_OPTS.spread = -0.35
    ARMS_OPTS.liftY = 8
    ARMS_OPTS.rightLiftY = 0
    ARMS_OPTS.rightReachX = 0
    ARMS_OPTS.clawGlow = 0
    ARMS_OPTS.reveal = 0
    ARMS_OPTS.leftReveal = 0
    ARMS_OPTS.rightReveal = 0
  end
end

local function evalAct4(p, fc, ctx, so)
  so.veinSpread = 1.0
  so.mirrorOpen = 1.00
  so.sealEtch = 1.00
  so.heat = lerp(0.94, 0.98, seg(p, 0.56, 0.78))
  so.ripple = lerp(0.86, 0.92, seg(p, 0.56, 0.78))
  so.droplets = lerp(0.80, 0.92, seg(p, 0.56, 0.78))
  so.swarmAlpha = 0.95
  so.swarmCenterY = M.MIRROR_Y - 26
  so.swarmEyeGlow = 1.0
  so.swarmSpin = fc * 0.068

  ctx.showBody = true
  ctx.showWings = true
  ctx.showArms = true
  ctx.cocoonDim = false
  CAPE_OPTS.dim = false; CAPE_OPTS.hideOrbitBats = true
  ARMOR_OPTS.dim = false; ARMOR_OPTS.heartGlow = 1.0; ARMOR_OPTS.heartPulse = 0.0
  JABOT_OPTS.dim = false
  WING_OPTS.dim = false
  HEAD_OPTS.dim = false; HEAD_OPTS.headTilt = -0.04; HEAD_OPTS.eyeLit = 1.0; HEAD_OPTS.eyeFlare = 0.25; HEAD_OPTS.fangDrop = 0.0; HEAD_OPTS.rubyFlare = 0.22; HEAD_OPTS.earFlare = 0.0; HEAD_OPTS.wingFlap = 0.0
  ARMS_OPTS.dim = false

  if p < 0.68 then
    -- Act 4a (0.56 -> 0.68): Unclip body, whip cocoon cape wide open, wings burst with overshoot
    local u4a = seg(p, 0.56, 0.68)
    ctx.useBodyClip = (p < 0.60)
    ctx.riseY = lerp(12, -5, smoothstep(u4a))
    CAPE_OPTS.capeOpen = lerp(0.16, 1.00, smoothstep(seg(p, 0.565, 0.645)))
    ARMOR_OPTS.trimGlow = lerp(0.85, 0.65, u4a)
    so.swarmRadius = lerp(86, 134, smoothstep(u4a))
    SHADOW_OPTS.alpha = lerp(0.0, 0.25, smoothstep(seg(p, 0.60, 0.68)))

    if p < 0.60 then
      local aU = smoothstep(seg(p, 0.56, 0.60))
      ctx.wingSpan = lerp(0.22, 0.36, aU)
      ctx.wingFlap = lerp(12, 18, aU)
      WING_OPTS.veinGlow = lerp(0.25, 0.40, aU)
      ARMS_OPTS.spread = lerp(-0.35, -0.42, aU)
      ARMS_OPTS.liftY = lerp(8, 10, aU)
      ARMS_OPTS.reveal = 0.0
      ARMS_OPTS.leftReveal = 0.0
      ARMS_OPTS.rightReveal = 0.0
    else
      local bU = seg(p, 0.60, 0.68)
      local ez = smoothstep(bU)
      ctx.wingSpan = lerp(0.36, 1.48, ez) + sin(bU * PI) * 0.14
      ctx.wingFlap = lerp(18, -6, ez)
      HEAD_OPTS.earFlare = sin(bU * PI) * 0.26
      HEAD_OPTS.wingFlap = ctx.wingFlap
      WING_OPTS.veinGlow = lerp(0.40, 0.92, ez)
      ARMS_OPTS.spread = lerp(-0.42, 0.55, ez)
      ARMS_OPTS.liftY = lerp(10, -4, ez)
      ARMS_OPTS.reveal = 0.0
      ARMS_OPTS.leftReveal = 0.0
      ARMS_OPTS.rightReveal = 0.0
    end
    return
  end

  -- Act 4b (0.68 -> 0.78): Condense crystalline Blood Scythe with arterial mirror filaments
  local u4b = seg(p, 0.68, 0.78)
  local scEnv = sin(u4b * PI)
  local scProg = lerp(0.18, 0.88, smoothstep(u4b))
  ctx.useBodyClip = false
  ctx.riseY = -5
  ctx.lean = lerp(0.0, -0.06, smoothstep(u4b))
  CAPE_OPTS.capeOpen = 1.00
  ARMOR_OPTS.trimGlow = lerp(0.65, 0.55, u4b)
  so.swarmRadius = 134
  SHADOW_OPTS.alpha = lerp(0.25, 0.45, smoothstep(u4b))

  ctx.wingSpan = 1.48
  ctx.wingFlap = -6
  WING_OPTS.veinGlow = 0.92

  local spread4b = lerp(0.55, 0.42, smoothstep(u4b))
  local reach4b = spread4b * 12
  ARMS_OPTS.spread = spread4b
  ARMS_OPTS.reach = reach4b
  ARMS_OPTS.liftY = -4
  ARMS_OPTS.rightLiftY = -14 * scEnv
  ARMS_OPTS.rightReachX = 10 * scEnv
  ARMS_OPTS.clawGlow = 0.0
  ARMS_OPTS.reveal = 0.0
  ARMS_OPTS.leftReveal = 0.0
  ARMS_OPTS.rightReveal = scEnv
  ARMS_OPTS.rightGrip = "SCYTHE"
  ARMS_OPTS.cleaveProg = scProg

  local _, _, gx, gy = BODY_PARTS.computeScytheGrip(ctx.bob, scEnv, reach4b, ARMS_OPTS.liftY, ARMS_OPTS.rightReachX, ARMS_OPTS.rightLiftY, scProg)

  ctx.showScythe = true
  local scAlpha = 1.0
  if p < 0.715 then
    scAlpha = smoothstep(seg(p, 0.68, 0.715))
  elseif p > 0.75 then
    scAlpha = 1.0 - smoothstep(seg(p, 0.75, 0.78))
  end
  SCYTHE_OPTS.alpha = scAlpha
  SCYTHE_OPTS.progress = scProg
  SCYTHE_OPTS.rotOffset = lerp(-0.35, 0.15, smoothstep(u4b))
  SCYTHE_OPTS.scaleMult = lerp(0.86, 1.06, scEnv)
  SCYTHE_OPTS.gripX = gx
  SCYTHE_OPTS.gripY = gy
  SCYTHE_OPTS.drawGripFingers = (scEnv > 0.05)
  SCYTHE_OPTS.gripAlpha = min(1, scEnv * 1.35)
  SCYTHE_OPTS.isEnraged = false
  SCYTHE_OPTS.dim = false
  SCYTHE_OPTS.isCleaving = false
  SCYTHE_OPTS.isFollowThrough = false
  ctx.scytheFilament = scEnv
end

local function evalAct5(p, fc, ctx, so)
  ctx.showBody = true
  ctx.useBodyClip = false
  ctx.showWings = true
  ctx.showArms = true
  ctx.cocoonDim = false
  CAPE_OPTS.dim = false; CAPE_OPTS.capeOpen = 1.0
  ARMOR_OPTS.dim = false; ARMOR_OPTS.heartGlow = 1.0
  JABOT_OPTS.dim = false
  WING_OPTS.dim = false
  HEAD_OPTS.dim = false; HEAD_OPTS.eyeLit = 1.0
  ARMS_OPTS.dim = false
  so.veinSpread = 1.0
  so.sealEtch = 1.0
  so.swarmCenterY = M.MIRROR_Y - 26
  so.swarmEyeGlow = 1.0
  so.swarmSpin = fc * 0.068

  if p < 0.85 then
    -- Act 5a (0.78 -> 0.85): Coiled anticipation before the predatory roar
    local u = smoothstep(seg(p, 0.78, 0.85))
    so.mirrorOpen = 1.0
    so.heat = lerp(0.98, 0.96, u)
    so.ripple = lerp(0.92, 0.85, u)
    so.droplets = lerp(0.92, 0.88, u)
    so.swarmAlpha = lerp(0.95, 1.00, u)
    so.swarmRadius = lerp(134, 108, u)
    so.swarmRadialOut = 0.0

    ctx.wingSpan = lerp(1.48, 1.16, u)
    ctx.wingFlap = lerp(-6, 16, u)
    WING_OPTS.veinGlow = lerp(0.92, 0.85, u)
    ARMS_OPTS.spread = lerp(0.42, -0.32, u)
    ARMS_OPTS.liftY = lerp(-4, 4, u)
    ARMS_OPTS.reveal = 0.0
    ARMS_OPTS.leftReveal = 0.0
    ARMS_OPTS.rightReveal = 0.0
    ctx.lean = lerp(-0.06, -0.18, u)
    ctx.sqX = lerp(1.0, 0.95, u)
    ctx.sqY = lerp(1.0, 1.05, u)
    ctx.riseY = lerp(-5, -8, u)
    HEAD_OPTS.headTilt = lerp(-0.04, 0.06, u)
    HEAD_OPTS.eyeFlare = lerp(0.25, 0.45, u)
    HEAD_OPTS.rubyFlare = lerp(0.22, 0.85, u)
    HEAD_OPTS.earFlare = 0.0
    HEAD_OPTS.wingFlap = ctx.wingFlap
    ARMOR_OPTS.heartPulse = lerp(0.0, 2.4, u)
    ARMOR_OPTS.trimGlow = lerp(0.55, 0.80, u)
    CAPE_OPTS.hideOrbitBats = true
    SHADOW_OPTS.alpha = lerp(0.45, 0.62, u)
    return
  end

  if p < 0.93 then
    -- Act 5b (0.85 -> 0.93): Predatory roar, isometric crimson wave & radial 18-bat burst
    local u = seg(p, 0.85, 0.93)
    local ez = smoothstep(u)
    local rEnv = sin(u * PI)
    so.mirrorOpen = lerp(1.00, 0.72, ez)
    so.heat = lerp(0.96, 0.28, ez)
    so.ripple = lerp(0.85, 0.45, ez)
    so.droplets = lerp(0.88, 0.22, ez)
    so.swarmAlpha = 1.00
    so.swarmRadius = 108
    so.swarmRadialOut = ez

    ctx.wingSpan = lerp(1.16, 1.44, ez) + 0.22 * rEnv
    ctx.wingFlap = lerp(16, -12, ez)
    WING_OPTS.veinGlow = lerp(0.85, 0.95, ez)
    ARMS_OPTS.spread = lerp(-0.32, 0.88, ez) + 0.12 * rEnv
    ARMS_OPTS.liftY = lerp(4, 0, ez)
    ARMS_OPTS.clawGlow = 0.65 * rEnv
    ARMS_OPTS.reveal = rEnv
    ARMS_OPTS.leftReveal = rEnv
    ARMS_OPTS.rightReveal = rEnv
    ctx.lean = lerp(-0.18, 0.08, ez)
    ctx.sqX = 1.0 + 0.07 * rEnv
    ctx.sqY = 1.0 - 0.06 * rEnv
    ctx.riseY = lerp(-8, -4, ez)
    HEAD_OPTS.headTilt = -0.10 * rEnv + lerp(0.06, 0.0, ez) * (1 - rEnv)
    HEAD_OPTS.eyeFlare = lerp(0.45, 0.55, ez) + 0.45 * rEnv
    HEAD_OPTS.fangDrop = 2.5 * rEnv
    HEAD_OPTS.rubyFlare = lerp(0.85, 0.35, ez)
    HEAD_OPTS.earFlare = 0.34 * rEnv
    HEAD_OPTS.wingFlap = ctx.wingFlap
    ARMOR_OPTS.heartPulse = lerp(2.4, 0.6, ez)
    ARMOR_OPTS.trimGlow = lerp(0.80, 0.45, ez)
    ctx.eyeGlint = 0.92 * rEnv
    ctx.roarWaveU = u
    CAPE_OPTS.hideOrbitBats = true
    SHADOW_OPTS.alpha = lerp(0.62, 0.88, ez)
    return
  end

  -- Act 5c (0.93 -> 1.00): Mirror drains & exact zero-pop convergence into CHASE pose
  local u = seg(p, 0.93, 1.00)
  local ez = smoothstep(u)
  so.alpha = 1.0 - smoothstep(seg(p, 0.935, 1.00))
  so.mirrorOpen = lerp(0.72, 0.40, ez)
  so.heat = lerp(0.28, 0.04, ez)
  so.ripple = lerp(0.45, 0.0, ez)
  so.droplets = lerp(0.22, 0.0, ez)
  so.swarmAlpha = 1.0 - ez
  so.swarmRadius = 108
  so.swarmRadialOut = 1.0

  ctx.riseY = lerp(-4, 0, ez)
  ctx.bob = sin(fc * 0.08) * 4 * ez
  ctx.lean = lerp(0.08, 0.11, ez)
  ctx.sqX = 1.0
  ctx.sqY = 1.0
  ctx.wingSpan = lerp(1.44, 1.00, ez)
  ctx.wingFlap = lerp(-12, sin(fc * 0.16) * 14, ez)
  WING_OPTS.veinGlow = lerp(0.95, 0.0, ez)
  ARMS_OPTS.spread = lerp(0.88, 0.15, ez)
  ARMS_OPTS.liftY = lerp(0.0, 0.15 * -8, ez)
  ARMS_OPTS.clawGlow = 0.0
  ARMS_OPTS.reveal = 0.0
  ARMS_OPTS.leftReveal = 0.0
  ARMS_OPTS.rightReveal = 0.0
  HEAD_OPTS.headTilt = 0.0
  HEAD_OPTS.eyeFlare = lerp(0.55, 0.0, ez)
  HEAD_OPTS.fangDrop = 0.0
  HEAD_OPTS.rubyFlare = lerp(0.35, 0.0, ez)
  HEAD_OPTS.earFlare = 0.0
  HEAD_OPTS.wingFlap = ctx.wingFlap
  ARMOR_OPTS.heartPulse = lerp(0.6, 0.0, ez)
  ARMOR_OPTS.trimGlow = lerp(0.45, 0.0, ez)
  CAPE_OPTS.hideOrbitBats = (ez < 0.70)
  SHADOW_OPTS.alpha = lerp(0.88, 1.00, ez)
end

-- Dynamic responsive camera framing for the 5-act crimson ritual SPAWN_INTRO (zero-GC)
function M.getIntroFraming(boss, baseZoom, viewW, viewH)
  local bz = baseZoom or 1.0
  local vw = viewW or 1280
  local vh = viewH or 720
  local introMax = max(1, (boss and boss.introDuration) or 360)
  local p = clamp01(1.0 - (((boss and boss.introTimer) or 0) / introMax))

  local zoomMult
  if p < 0.18 then
    zoomMult = lerp(1.16, 1.24, smoothstep(seg(p, 0.00, 0.18)))
  elseif p < 0.38 then
    zoomMult = lerp(1.24, 1.28, smoothstep(seg(p, 0.18, 0.38)))
  elseif p < 0.56 then
    zoomMult = lerp(1.28, 1.08, smoothstep(seg(p, 0.38, 0.56)))
  elseif p < 0.78 then
    zoomMult = lerp(1.08, 0.96, smoothstep(seg(p, 0.56, 0.78)))
  elseif p < 0.93 then
    zoomMult = lerp(0.96, 0.92, smoothstep(seg(p, 0.78, 0.93)))
  else
    zoomMult = lerp(0.92, 1.00, smoothstep(seg(p, 0.93, 1.00)))
  end

  local focusOffY
  if p < 0.18 then
    focusOffY = 32
  elseif p < 0.38 then
    focusOffY = lerp(32, 18, smoothstep(seg(p, 0.18, 0.38)))
  elseif p < 0.56 then
    focusOffY = lerp(18, -10, smoothstep(seg(p, 0.38, 0.56)))
  elseif p < 0.78 then
    focusOffY = lerp(-10, -16, smoothstep(seg(p, 0.56, 0.78)))
  elseif p < 0.93 then
    focusOffY = -16
  else
    focusOffY = lerp(-16, 0, smoothstep(seg(p, 0.93, 1.00)))
  end

  local fitW = max(0.4, (vw - 32) / 310)
  local fitH = max(0.4, (vh - 48) / 290)
  local targetZoom = max(0.4, min(bz * zoomMult, fitW, fitH))
  return targetZoom, (boss and boss.x) or 0, ((boss and boss.y) or 0) + focusOffY
end

-- Master 5-act crimson ritual entrance renderer
function M.draw(e, fc)
  if not e or not BODY_PARTS then return end
  local fCount = fc or 0
  local introMax = max(1, e.introDuration or 360)
  local p = clamp01(1.0 - ((e.introTimer or 0) / introMax))
  local faceSign = (e.facing == -1) and -1 or 1
  local ctx = CLIP_CTX
  local so = STAGE_OPTS

  -- Reset reusable scratch tables
  so.veinSpread = 0; so.mirrorOpen = 0; so.sealEtch = 0; so.heat = 0; so.ripple = 0; so.droplets = 0; so.alpha = 1
  so.swarmAlpha = 0; so.swarmRadius = 84; so.swarmCenterY = M.MIRROR_Y - 26; so.swarmHeight = 46
  so.swarmSpin = fCount * 0.055; so.swarmRadialOut = 0; so.swarmEyeGlow = 0
  CAPE_OPTS.dim = false; CAPE_OPTS.capeOpen = 1.0; CAPE_OPTS.hideOrbitBats = true
  WING_OPTS.dim = false; WING_OPTS.veinGlow = 0.0
  ARMOR_OPTS.dim = false; ARMOR_OPTS.heartGlow = 0.0; ARMOR_OPTS.heartPulse = 0.0; ARMOR_OPTS.trimGlow = 0.0
  JABOT_OPTS.dim = false
  HEAD_OPTS.dim = false; HEAD_OPTS.headTilt = 0.0; HEAD_OPTS.eyeLit = 0.0; HEAD_OPTS.eyeFlare = 0.0; HEAD_OPTS.fangDrop = 0.0; HEAD_OPTS.rubyFlare = 0.0
  ARMS_OPTS.dim = false; ARMS_OPTS.spread = 0.0; ARMS_OPTS.reach = nil; ARMS_OPTS.liftY = 0.0; ARMS_OPTS.rightLiftY = 0.0; ARMS_OPTS.rightReachX = 0.0; ARMS_OPTS.clawGlow = 0.0; ARMS_OPTS.reveal = 0.0; ARMS_OPTS.leftReveal = 0.0; ARMS_OPTS.rightReveal = 0.0; ARMS_OPTS.rightGrip = nil; ARMS_OPTS.cleaveProg = 0.0
  SCYTHE_OPTS.progress = 0.0; SCYTHE_OPTS.alpha = 0.0; SCYTHE_OPTS.rotOffset = 0.0; SCYTHE_OPTS.scaleMult = 1.0; SCYTHE_OPTS.gripX = nil; SCYTHE_OPTS.gripY = nil; SCYTHE_OPTS.drawGripFingers = false; SCYTHE_OPTS.gripAlpha = 1.0; SCYTHE_OPTS.isEnraged = false; SCYTHE_OPTS.dim = false; SCYTHE_OPTS.isCleaving = false; SCYTHE_OPTS.isFollowThrough = false
  SHADOW_OPTS.alpha = 0.0

  ctx.e = e; ctx.fc = fCount
  ctx.showBody = false; ctx.useBodyClip = true
  ctx.showWings = false; ctx.showArms = false; ctx.showScythe = false
  ctx.cocoonDim = true
  ctx.riseY = 0; ctx.bob = 0; ctx.lean = 0; ctx.sqX = 1.0; ctx.sqY = 1.0
  ctx.wingSpan = 0.22; ctx.wingFlap = 0
  ctx.eyeGlint = 0; ctx.heartWave = 0; ctx.scytheFilament = 0; ctx.roarWaveU = 0

  if p < 0.56 then
    evalActs1to3(p, fCount, ctx, so)
  elseif p < 0.78 then
    evalAct4(p, fCount, ctx, so)
  else
    evalAct5(p, fCount, ctx, so)
  end

  vg.push()
  vg.scale(faceSign, 1)

  if so.alpha > 0.005 then
    M.drawMirrorBack(so, fCount)
  end

  if SHADOW_OPTS.alpha > 0.005 then
    BODY_PARTS.drawGroundMistAndShadow(e.radius or 38, ctx.bob, fCount, false, SHADOW_OPTS)
  end

  M.drawSwarmPass(so, fCount, "behind")

  if ctx.showBody and ctx.useBodyClip then
    M.clipAboveMirror(so, drawClippedVampireBody)
  end

  if so.alpha > 0.005 then
    M.drawMirrorFrontRim(so, fCount)
  end

  if ctx.roarWaveU > 0.005 then
    drawRoarCrimsonWave(ctx.roarWaveU)
  end

  if ctx.showBody and not ctx.useBodyClip then
    drawVampireBody(ctx)
  end

  if ctx.scytheFilament > 0.02 then
    drawScytheBloodFilaments(ctx, ctx.scytheFilament, fCount)
  end

  if ctx.heartWave > 0.01 then
    drawHeartPulseRing(ctx, ctx.heartWave)
  end

  if ctx.eyeGlint > 0.02 then
    drawEyeIgnitionGlints(ctx, ctx.eyeGlint)
  end

  M.drawSwarmPass(so, fCount, "front")

  vg.pop()
end

-- ============================================================================
-- Phase 1 Cinema HUD, Focus Attenuation & Eclipse Vignette Helpers (Zero-GC)
-- ============================================================================

local G_ECLIPSE_VIG = makeRadDesc(vg.compileStops({
  { 0.00, { 0.03, 0.004, 0.02, 0.00 } },
  { 0.48, { 0.03, 0.005, 0.025, 0.16 } },
  { 0.80, { 0.03, 0.004, 0.02, 0.56 } },
  { 1.00, { 0.015, 0.002, 0.012, 0.82 } },
}))

function M.getIntroProgress(boss)
  local introMax = max(1, (boss and boss.introDuration) or 360)
  return clamp01(1.0 - (((boss and boss.introTimer) or 0) / introMax))
end

function M.isBossBarHidden(boss)
  if boss and boss.bossId == 1 and boss.actionState == "SPAWN_INTRO" then
    return M.getIntroProgress(boss) < 0.93
  end
  return false
end

function M.getHeroFocusAttenuation(boss)
  if not (boss and boss.bossId == 1 and boss.actionState == "SPAWN_INTRO") then
    return 1.0
  end
  local p = M.getIntroProgress(boss)
  if p < 0.08 then
    return lerp(1.0, 0.28, smoothstep(seg(p, 0.00, 0.08)))
  elseif p <= 0.90 then
    return 0.28
  end
  return lerp(0.28, 1.0, smoothstep(seg(p, 0.90, 1.00)))
end

function M.drawEclipseOverlay(boss, cam, viewW, viewH)
  if not (boss and boss.bossId == 1 and boss.actionState == "SPAWN_INTRO") then
    return
  end
  local vw = max(1, viewW or 1280)
  local vh = max(1, viewH or 720)
  local p = M.getIntroProgress(boss)
  local alpha
  if p < 0.08 then
    alpha = 0.78 * smoothstep(seg(p, 0.00, 0.08))
  elseif p < 0.56 then
    alpha = 0.78
  elseif p < 0.68 then
    alpha = lerp(0.78, 0.68, smoothstep(seg(p, 0.56, 0.68)))
  elseif p < 0.85 then
    alpha = 0.68
  elseif p < 0.92 then
    alpha = lerp(0.68, 0.55, sin(seg(p, 0.85, 0.92) * PI))
  else
    alpha = 0.68 * (1.0 - smoothstep(seg(p, 0.92, 1.00)))
  end
  if alpha <= 0.005 then return end

  local sx, sy = vw * 0.5, vh * 0.5
  if cam and cam.worldToScreen then
    sx, sy = cam.worldToScreen(boss.x or 0, (boss.y or 0) + (p < 0.38 and 24 or -6))
  end
  sx = max(vw * 0.15, min(vw * 0.85, sx))
  sy = max(vh * 0.20, min(vh * 0.80, sy))

  local minDim = min(vw, vh)
  local r0 = max(90, minDim * lerp(0.16, 0.26, smoothstep(seg(p, 0.45, 0.72))))
  local r1 = max(vw, vh) * 0.78

  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)
  vg.setFillGradient(setRad(G_ECLIPSE_VIG, sx, sy, r0, sx, sy, r1))
  vg.fillRect(0, 0, vw, vh)
  vg.setFillGradient(nil)
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

return M
