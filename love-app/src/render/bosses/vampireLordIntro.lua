-- Boss 1: Lorde Vampírico — Espelho de Sangue, Veias Arteriais Orgânicas, Roseta Gótica, Stencil 2.5D & Enxame (Fase 2)
-- Zero-GC module: strongly asymmetric curved arterial fissures with stone seep pools, deep crimson blood mirror
-- with engraved cathedral rose window (zero blurry outer halos), strictly convex vg.clip stencil mask emerging
-- from the center plane with a liquid meniscus collar & zero-pop unclip, and an 18-bat articulated 2.5D swarm.

local vg = require("src.render.vg")
local theme = require("src.ui.theme")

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
M.EMERGE_BOW_RATIO = 0.22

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
  batBack        = "#18040d",
  batBackRim     = "rgba(190, 32, 62, 0.52)",
  batFront       = "#2c0614",
  batFrontRim    = "rgba(255, 92, 118, 0.86)",
  batScatterRim  = "rgba(255, 198, 112, 0.92)",
  batEye         = "#ff2952",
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

-- Strictly contained inside the blood mirror ellipse (deep abyssal center, zero outer halo leak)
local G_MIRROR_POOL = makeRadDesc(vg.compileStops({
  { 0.00, "#050002" },
  { 0.42, "#140106" },
  { 0.78, "#3e0411" },
  { 0.94, "#6e081d" },
  { 1.00, "#1a0106" },
}))

-- 10 strongly asymmetric organic arterial fissures (5 rear: 1..5, 5 front: 6..10)
-- Mixes dominant sinuous rivers (102..136px), medium meandering cracks (56..82px), and short capillaries (26..44px)
local ARTERIAL_VEINS = {
  -- Rear fissures (drawn behind mirror pool & emerging boss)
  -- 1. Long dominant river sweeping WNW along stone joints
  { ang = -2.86, startP = 0.00, w0 = 4.6, glowFrac = 0.74,
    pts = { -26, -7, -54, -2, -82, -16, -108, -11, -132, -24 },
    bends = { -6.5, 8.0, -7.2, 6.4, -5.0 },
    b1Idx = 2, b1Pts = { -16, -18, -36, -24 },
    b2Idx = 3, b2Pts = { -18, 12, -33, 21 } },
  -- 2. Short capillary rootlet NW
  { ang = -2.38, startP = 0.14, w0 = 2.2, glowFrac = 0.42,
    pts = { -8, -6, -15, -15, -24, -19, -31, -26, -37, -28 },
    bends = { 3.4, -2.8, 3.0, -2.2, 1.5 },
    b1Idx = 2, b1Pts = { -11, -3, -18, -8 } },
  -- 3. Medium meandering fissure NNW
  { ang = -1.78, startP = 0.06, w0 = 3.3, glowFrac = 0.60,
    pts = { -4, -14, -16, -27, -11, -43, -24, -56, -19, -68 },
    bends = { -5.2, 6.5, -5.8, 4.8, -3.5 },
    b1Idx = 2, b1Pts = { 13, -10, 22, -18 } },
  -- 4. Long dominant river curving NE
  { ang = -0.92, startP = 0.02, w0 = 4.3, glowFrac = 0.70,
    pts = { 16, -15, 38, -22, 54, -39, 80, -45, 104, -58 },
    bends = { 5.8, -7.4, 6.2, -5.6, 4.0 },
    b1Idx = 1, b1Pts = { 12, -13, 24, -22 },
    b2Idx = 3, b2Pts = { 18, 8, 31, 5 } },
  -- 5. Short capillary hugging E-NE rim
  { ang = -0.26, startP = 0.18, w0 = 2.1, glowFrac = 0.40,
    pts = { 9, -2, 18, -8, 25, -5, 32, -11, 38, -9 },
    bends = { -2.6, 3.2, -2.1, 2.0, -1.2 },
    b1Idx = 2, b1Pts = { 8, -9, 14, -14 } },
  -- Front fissures (drawn over floor after stencil clip)
  -- 6. Long dominant river snaking E-SE
  { ang =  0.22, startP = 0.03, w0 = 4.9, glowFrac = 0.76,
    pts = { 24, 5, 52, 16, 78, 9, 106, 23, 136, 18 },
    bends = { 6.2, -7.8, 7.0, -6.2, 4.8 },
    b1Idx = 2, b1Pts = { 16, -12, 31, -15 },
    b2Idx = 4, b2Pts = { 14, 14, 24, 21 } },
  -- 7. Medium fissure meandering SE
  { ang =  0.96, startP = 0.08, w0 = 3.5, glowFrac = 0.62,
    pts = { 12, 14, 29, 24, 24, 41, 41, 55, 38, 69 },
    bends = { -5.4, 6.8, -5.0, 5.2, -3.4 },
    b1Idx = 2, b1Pts = { 15, 7, 26, 16 } },
  -- 8. Short capillary S near front meniscus
  { ang =  1.66, startP = 0.16, w0 = 2.5, glowFrac = 0.46,
    pts = { -3, 9, 4, 18, -2, 27, 3, 35, 1, 43 },
    bends = { 3.5, -3.8, 3.0, -2.6, 1.8 },
    b1Idx = 1, b1Pts = { -11, 7, -19, 12 } },
  -- 9. Medium fissure curving SSW
  { ang =  2.14, startP = 0.07, w0 = 3.2, glowFrac = 0.58,
    pts = { -14, 13, -24, 29, -39, 34, -47, 52, -61, 61 },
    bends = { 5.0, -6.4, 5.5, -4.6, 3.2 },
    b1Idx = 3, b1Pts = { 14, 11, 20, 22 } },
  -- 10. Long dominant river sweeping WSW
  { ang =  2.68, startP = 0.01, w0 = 4.4, glowFrac = 0.72,
    pts = { -23, 8, -49, 21, -74, 14, -98, 29, -124, 24 },
    bends = { -6.0, 7.6, -6.8, 5.8, -4.4 },
    b1Idx = 1, b1Pts = { -14, 13, -26, 23 },
    b2Idx = 3, b2Pts = { -12, -13, -23, -18 } },
}

-- 8 asymmetric seep stains pooled along mirror edge & main stone junctions (convex ellipses, tri=0)
local VEIN_SEEP_POOLS = {
  { ang = -2.86, distMul = 1.02, dx = -16, dy =  -4, rx = 11.5, ry = 4.8, rot = -0.18, rear = true,  startP = 0.14 },
  { ang = -1.78, distMul = 1.04, dx =  -8, dy = -12, rx =  8.2, ry = 3.8, rot =  0.34, rear = true,  startP = 0.22 },
  { ang = -0.92, distMul = 1.01, dx =  24, dy = -12, rx = 10.8, ry = 4.6, rot = -0.32, rear = true,  startP = 0.18 },
  { ang = -0.26, distMul = 1.00, dx =  11, dy =  -3, rx =  6.8, ry = 2.9, rot =  0.14, rear = true,  startP = 0.30 },
  { ang =  0.22, distMul = 1.02, dx =  28, dy =   7, rx = 12.6, ry = 5.1, rot =  0.16, rear = false, startP = 0.16 },
  { ang =  0.96, distMul = 1.03, dx =  18, dy =  15, rx =  9.4, ry = 4.2, rot =  0.42, rear = false, startP = 0.24 },
  { ang =  2.14, distMul = 1.02, dx = -19, dy =  16, rx =  8.6, ry = 3.9, rot = -0.38, rear = false, startP = 0.22 },
  { ang =  2.68, distMul = 1.01, dx = -30, dy =  11, rx = 11.8, ry = 4.9, rot = -0.14, rear = false, startP = 0.15 },
}

-- Pre-allocated batch buffers for zero-GC organic arterial vein rendering (up to 5 veins x 6 nodes)
local BATCH_X   = {
  0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0,
}
local BATCH_Y   = {
  0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0,
}
local BATCH_LP  = { 0, 0, 0, 0, 0 }
local BATCH_GF  = { 0, 0, 0, 0, 0 }
local BATCH_IDX = { 0, 0, 0, 0, 0 }
local BATCH_W0  = { 0, 0, 0, 0, 0 }

-- 4 deterministic runoff streaks sliding from cloak hem back into the liquid emergence collar
local COLLAR_DRIPS = {
  { frac = -0.68, rate = 0.022, phase = 0.12, h = 14, r = 1.7 },
  { frac = -0.24, rate = 0.027, phase = 0.54, h = 11, r = 1.5 },
  { frac =  0.22, rate = 0.025, phase = 0.81, h = 13, r = 1.6 },
  { frac =  0.64, rate = 0.020, phase = 0.36, h = 15, r = 1.8 },
}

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
  local bow = (opts and opts.clipBow ~= nil) and clamp01(opts.clipBow) or M.EMERGE_BOW_RATIO
  local rx = M.MIRROR_RX * open
  local ry = rx * M.MIRROR_ASPECT_Y
  return rx, ry, open, bow
end

local function computeMirrorRim(opts)
  local rx, ry, open, bow = getMirrorRadii(opts)
  local ryClip = ry * bow
  for i = 1, RIM_COUNT do
    local frac = (i - 1) / (RIM_COUNT - 1)
    local theta = PI * (1 - frac) -- PI (left -rx) -> 0 (right +rx)
    RIM_X[i] = cos(theta) * rx
    RIM_Y[i] = M.MIRROR_Y + sin(theta) * ryClip
  end
  return rx, ry, open, bow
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

-- Exact analytical emergence meniscus Y coordinate at local x (respects clipBow center plane)
function M.getMirrorSurfaceY(x, opts)
  local rx, ry, _, bow = getMirrorRadii(opts)
  if rx <= 0.001 or abs(x) >= rx then return M.MIRROR_Y end
  local u = x / rx
  return M.MIRROR_Y + sqrt(max(0, 1 - u * u)) * (ry * bow)
end

-- Helper: emit a smooth quadratic segment (with exact de Casteljau clipping when rm < 1)
local function appendQuadSeg(x0, y0, x1, y1, bend, rm, yShift)
  local dx, dy = x1 - x0, y1 - y0
  local d = sqrt(dx * dx + dy * dy)
  local cpx, cpy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
  if d > 0.001 then
    local invD = 1.0 / d
    cpx = cpx + (-dy * invD) * bend
    cpy = cpy + (dx * invD) * bend
  end
  if rm < 0.999 then
    local q0x = x0 + (cpx - x0) * rm
    local q0y = y0 + (cpy - y0) * rm
    local q1x = cpx + (x1 - cpx) * rm
    local q1y = cpy + (y1 - cpy) * rm
    local ex = q0x + (q1x - q0x) * rm
    local ey = q0y + (q1y - q0y) * rm
    vg.moveTo(x0, y0 + yShift)
    vg.quadraticCurveTo(q0x, q0y + yShift, ex, ey + yShift, 4)
  else
    vg.moveTo(x0, y0 + yShift)
    vg.quadraticCurveTo(cpx, cpy + yShift, x1, y1 + yShift, 4)
  end
end

-- Helper: draw convex blood seep stains pooled along stone joints & mirror rim
local function drawVeinSeepPools(isRear, rx, ry, spread, heat)
  local sp = clamp01(spread or 0)
  if sp <= 0.14 then return end
  local h = clamp01(heat or 0)
  local baseRx = max(3.5, rx * 0.96)
  local baseRy = max(1.5, ry * 0.96)
  for i = 1, #VEIN_SEEP_POOLS do
    local s = VEIN_SEEP_POOLS[i]
    if s.rear == isRear then
      local p = clamp01((sp - s.startP) / 0.34)
      if p > 0.02 then
        local ez = 1.0 - (1.0 - p) * (1.0 - p)
        local cx = cos(s.ang) * baseRx * s.distMul + s.dx * ez
        local cy = M.MIRROR_Y + sin(s.ang) * baseRy * s.distMul + s.dy * ez
        local erx = s.rx * ez
        local ery = s.ry * ez
        -- Dark outer seep border
        vg.setFillColor(0.07, 0.006, 0.024, 0.82 * ez)
        vg.fillEllipse(cx, cy, erx, ery, s.rot, 12)
        -- Wet deep crimson interior
        vg.setFillColor(0.30 + 0.12 * h, 0.018, 0.075, 0.86 * ez)
        vg.fillEllipse(cx, cy, erx * 0.72, ery * 0.68, s.rot, 10)
        -- Fine upper specular glint
        if h > 0.15 and erx > 3.5 then
          vg.setStrokeColor(PAL.mirrorSpec, 0.30 * ez * h)
          vg.setLineWidth(0.75)
          vg.beginPath()
          vg.moveTo(cx - erx * 0.35, cy - ery * 0.25)
          vg.lineTo(cx + erx * 0.18, cy - ery * 0.32)
          vg.stroke()
        end
      end
    end
  end
end

-- Batched 4-layer organic curved arterial fissures radiating asymmetrically along stone joints
local function drawArterialVeinsBatch(idxFrom, idxTo, rx, ry, spread, heat, fc)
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
      BATCH_W0[nAct] = v.w0
      local ax = cos(v.ang) * baseRx
      local ay = M.MIRROR_Y + sin(v.ang) * baseRy
      local pts = v.pts
      local base = (nAct - 1) * 6
      BATCH_X[base + 1], BATCH_Y[base + 1] = ax, ay
      for s = 1, 5 do
        BATCH_X[base + s + 1] = ax + pts[(s - 1) * 2 + 1]
        BATCH_Y[base + s + 1] = ay + pts[(s - 1) * 2 + 2]
      end
    end
  end
  if nAct == 0 then return end

  vg.setLineCap("round")
  vg.setLineJoin("round")

  -- 1. Main curved trunks: recessed stone bed -> coagulated border -> deep venous body (true per-vein width)
  for a = 1, nAct do
    local v = ARTERIAL_VEINS[BATCH_IDX[a]]
    local base = (a - 1) * 6
    local lp5 = BATCH_LP[a] * 5.0
    local w0 = BATCH_W0[a]
    for s = 1, 5 do
      if lp5 > (s - 1) + 0.02 then
        local taper = max(0.24, 1.0 - (s - 1) * 0.185)
        local w = w0 * taper
        local rm = (lp5 < s) and (lp5 - (s - 1)) or 1.0
        local x0, y0 = BATCH_X[base + s], BATCH_Y[base + s]
        local x1, y1 = BATCH_X[base + s + 1], BATCH_Y[base + s + 1]
        local bend = v.bends[s]

        vg.beginPath()
        appendQuadSeg(x0, y0, x1, y1, bend, rm, 0.9)
        vg.setStrokeColor(0.035, 0.004, 0.015, 0.78)
        vg.setLineWidth(max(0.95, w * 1.38))
        vg.stroke()

        vg.beginPath()
        appendQuadSeg(x0, y0, x1, y1, bend, rm, 0.0)
        vg.setStrokeColor(PAL.veinOuter)
        vg.setLineWidth(max(0.65, w))
        vg.stroke()
        if s <= 4 then
          vg.setStrokeColor(PAL.veinDeep)
          vg.setLineWidth(max(0.50, w * 0.58))
          vg.stroke()
        end
      end
    end
  end

  -- 2. Curved secondary tributaries (b1 on all veins, asymmetric b2 on long rivers)
  for pass = 1, 2 do
    local anyB1, anyB2 = false, false
    vg.beginPath()
    for a = 1, nAct do
      local v = ARTERIAL_VEINS[BATCH_IDX[a]]
      local bi = (pass == 1) and v.b1Idx or v.b2Idx
      local bpTbl = (pass == 1) and v.b1Pts or v.b2Pts
      if bi and bpTbl then
        local segFloat = BATCH_LP[a] * 5.0
        if segFloat >= bi - 0.06 then
          local bp = clamp01((segFloat - bi) / max(0.35, 5.0 - bi))
          if bp > 0.04 then
            anyB1 = true
            if bp > 0.5 then anyB2 = true end
            local base = (a - 1) * 6
            local ox, oy = BATCH_X[base + bi + 1], BATCH_Y[base + bi + 1]
            local bx1, by1 = ox + bpTbl[1], oy + bpTbl[2]
            local u1 = min(1.0, bp * 2.0)
            appendQuadSeg(ox, oy, bx1, by1, (pass == 1) and 2.8 or -2.6, u1, 0.0)
          end
        end
      end
    end
    if anyB1 then
      local wMul = (pass == 1) and 1.0 or 0.85
      vg.setStrokeColor(PAL.veinOuter)
      vg.setLineWidth(1.95 * wMul)
      vg.stroke()
      vg.setStrokeColor(PAL.veinDeep)
      vg.setLineWidth(1.00 * wMul)
      vg.stroke()
    end
    if anyB2 then
      vg.beginPath()
      for a = 1, nAct do
        local v = ARTERIAL_VEINS[BATCH_IDX[a]]
        local bi = (pass == 1) and v.b1Idx or v.b2Idx
        local bpTbl = (pass == 1) and v.b1Pts or v.b2Pts
        if bi and bpTbl then
          local segFloat = BATCH_LP[a] * 5.0
          if segFloat >= bi - 0.06 then
            local bp = clamp01((segFloat - bi) / max(0.35, 5.0 - bi))
            if bp > 0.5 then
              local base = (a - 1) * 6
              local ox, oy = BATCH_X[base + bi + 1], BATCH_Y[base + bi + 1]
              local bx1, by1 = ox + bpTbl[1], oy + bpTbl[2]
              local bx2, by2 = ox + bpTbl[3], oy + bpTbl[4]
              local u2 = (bp - 0.5) * 2.0
              appendQuadSeg(bx1, by1, bx2, by2, (pass == 1) and -2.2 or 2.2, u2, 0.0)
            end
          end
        end
      end
      vg.setStrokeColor(PAL.veinOuter)
      vg.setLineWidth(1.05)
      vg.stroke()
    end
  end

  -- 3. Live arterial filament + traveling cardiac pulse strictly radiating outward along proximal segments
  local h = clamp01(heat or 0)
  if h > 0.15 then
    local pulse = 0.74 + 0.26 * sin((fc or 0) * 0.11)
    local coreA = clamp01(h * 0.88 * pulse)
    for s = 1, 3 do
      local anyG = false
      vg.beginPath()
      for a = 1, nAct do
        local sf = min(5.0, BATCH_LP[a] * 5.0 * BATCH_GF[a])
        if sf > (s - 1) + 0.02 then
          anyG = true
          local v = ARTERIAL_VEINS[BATCH_IDX[a]]
          local base = (a - 1) * 6
          local rm = (sf < s) and (sf - (s - 1)) or 1.0
          appendQuadSeg(BATCH_X[base + s], BATCH_Y[base + s], BATCH_X[base + s + 1], BATCH_Y[base + s + 1], v.bends[s], rm, 0.0)
        end
      end
      if anyG then
        local taper = 1.0 - (s - 1) * 0.24
        vg.setStrokeColor(PAL.veinCore, coreA)
        vg.setLineWidth(max(0.65, 1.35 * taper))
        vg.stroke()
      end
    end

    -- Hot traveling heartbeat crest moving smoothly along segments 1..2
    local beatPhase = ((fc or 0) * 0.028) % 1.0
    local beatAlpha = clamp01(h * 0.90 * sin(beatPhase * PI))
    if beatAlpha > 0.08 then
      for s = 1, 2 do
        local anyH = false
        vg.beginPath()
        for a = 1, nAct do
          local sf = min(2.0, BATCH_LP[a] * 5.0 * BATCH_GF[a] * 0.68)
          if sf > (s - 1) + 0.02 then
            anyH = true
            local v = ARTERIAL_VEINS[BATCH_IDX[a]]
            local base = (a - 1) * 6
            local rm = (sf < s) and (sf - (s - 1)) or 1.0
            appendQuadSeg(BATCH_X[base + s], BATCH_Y[base + s], BATCH_X[base + s + 1], BATCH_Y[base + s + 1], v.bends[s], rm, 0.0)
          end
        end
        if anyH then
          vg.setStrokeColor(PAL.veinHot, beatAlpha * (s == 1 and 1.0 or 0.65))
          vg.setLineWidth(s == 1 and 0.85 or 0.60)
          vg.stroke()
        end
      end
    end
  end

  vg.setLineCap("butt")
  vg.setLineJoin("miter")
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

-- Liquid meniscus collar hugging the boss silhouette along the center emergence plane (Zero-GC)
local function drawEmergenceCollar(rx, ry, bow, halfW, collarAlpha, heat, fc)
  local ca = clamp01(collarAlpha or 0)
  if ca <= 0.01 or not halfW or halfW <= 3 or rx <= 6 then return end
  local h = clamp01(heat or 0)
  local hw = min(halfW, rx * 0.88)
  local fCount = fc or 0
  local wave = sin(fCount * 0.14) * 0.7
  local edgeY = M.MIRROR_Y + ry * bow * 0.12
  local midY = M.MIRROR_Y + ry * bow + wave
  local ctrlY = M.MIRROR_Y + ry * bow * 1.38 + wave * 1.2

  -- 1. Tight concentric elliptical disturbance rings radiating from emerging silhouette
  vg.push()
  vg.translate(0, M.MIRROR_Y + ry * bow * 0.75)
  vg.scale(1, M.MIRROR_ASPECT_Y)
  for k = 0, 1 do
    local ph = (fCount * 0.032 + k * 0.5) % 1.0
    local rr = min(rx * 0.94, hw * (1.02 + ph * 0.73))
    local ra = (1.0 - ph) * ca * (0.42 + 0.30 * h)
    if ra > 0.02 and rr > 4 then
      vg.setStrokeColor(h > 0.40 and PAL.mirrorSpec or PAL.mirrorMeniscus, ra)
      vg.setLineWidth(max(0.85, 1.85 * (1.0 - ph * 0.45)))
      vg.beginPath()
      vg.arc(0, 0, rr, 0.08, PI - 0.08, false, 18)
      vg.stroke()
    end
  end
  vg.pop()

  -- 2. Curved meniscus lip hugging the cloak seam (wet shadow -> crimson lip -> specular crest)
  vg.setLineCap("round")
  vg.setLineJoin("round")

  vg.beginPath()
  vg.moveTo(-hw - 3, edgeY + 1.5)
  vg.quadraticCurveTo(0, ctrlY + 1.8, hw + 3, edgeY + 1.5)
  vg.setStrokeColor(0.025, 0.002, 0.01, 0.84 * ca)
  vg.setLineWidth(4.8)
  vg.stroke()

  vg.beginPath()
  vg.moveTo(-hw, edgeY)
  vg.quadraticCurveTo(0, ctrlY, hw, edgeY)
  vg.setStrokeColor(h > 0.45 and PAL.veinCore or PAL.mirrorMeniscus, 0.94 * ca)
  vg.setLineWidth(2.6)
  vg.stroke()

  vg.beginPath()
  vg.moveTo(-hw * 0.78, edgeY + (midY - edgeY) * 0.36)
  vg.quadraticCurveTo(0, ctrlY - 0.5, hw * 0.78, edgeY + (midY - edgeY) * 0.36)
  vg.setStrokeColor(PAL.mirrorSpec, (0.58 + 0.34 * h) * ca)
  vg.setLineWidth(1.15)
  vg.stroke()

  vg.beginPath()
  vg.moveTo(-hw * 0.40, edgeY + (midY - edgeY) * 0.72)
  vg.quadraticCurveTo(0, ctrlY - 0.8, hw * 0.40, edgeY + (midY - edgeY) * 0.72)
  vg.setStrokeColor(PAL.mirrorFlash, (0.42 + 0.46 * h) * ca)
  vg.setLineWidth(0.75)
  vg.stroke()

  -- 3. Deterministic crimson blood droplets running down cloak hem back into collar
  for i = 1, #COLLAR_DRIPS do
    local d = COLLAR_DRIPS[i]
    local p = (fCount * d.rate + d.phase) % 1.0
    local dx = d.frac * hw
    local u = dx / max(1, hw)
    local seamY = edgeY + (midY - edgeY) * max(0, 1.0 - u * u)
    local topY = seamY - d.h * (1.0 - p * 0.4)
    local curY = lerp(topY, seamY + 0.5, p)
    local da = ca * sin(p * PI)
    if da > 0.04 then
      vg.setStrokeColor(PAL.veinCore, 0.70 * da)
      vg.setLineWidth(0.95)
      vg.beginPath()
      vg.moveTo(dx, topY)
      vg.lineTo(dx, curY)
      vg.stroke()
      vg.setFillColor(h > 0.40 and PAL.veinHot or PAL.veinCore, 0.92 * da)
      vg.fillEllipse(dx, curY, d.r * 0.78, d.r * 1.25, 0, 8)
    end
  end

  vg.setLineCap("butt")
  vg.setLineJoin("miter")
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

  -- 1. Five rear asymmetric organic arterial fissures + stone seep pools
  drawArterialVeinsBatch(1, 5, rx, ry, veinSpread, heat, fc)
  drawVeinSeepPools(true, rx, ry, veinSpread, heat)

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
  local collarAlpha = clamp01((opts and opts.collarAlpha) or 0)
  local collarHalfW = (opts and opts.collarHalfW) or 0
  local rx, ry, open, bow = getMirrorRadii(opts)
  local faded = alpha < 0.999

  if faded then
    vg.push()
    vg.mulAlpha(alpha)
  end

  -- 1. Liquid meniscus collar hugging the boss along the center emergence plane (before front veins/ripples)
  if collarAlpha > 0.01 and collarHalfW > 3 and open > 0.02 then
    drawEmergenceCollar(rx, ry, bow, collarHalfW, collarAlpha, heat, fc)
  end

  -- 2. Five front asymmetric organic arterial fissures + stone seep pools
  drawArterialVeinsBatch(6, 10, rx, ry, veinSpread, heat, fc)
  drawVeinSeepPools(false, rx, ry, veinSpread, heat)

  -- 3. Crisp 3-layer curved front meniscus & translucent front-half mirror ripples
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

  -- 4. Rising deterministic crimson droplets, low wine mist & micro-sparks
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
  local rimCol = isBehind and PAL.batBackRim or PAL.batFrontRim
  local eyeCol = (eyeGlow > 0.15) and PAL.batEye or nil
  local hScale = height / 46
  local sizeMul = lerp(1.28, 1.42, radialOut)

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
        local burstU = 1.0 - (1.0 - radialOut) * (1.0 - radialOut)
        local scDist = max(orbR, 132) + (55 + 78 * b.scatterSpeed) * burstU
        local sx = cos(b.scatterAng) * scDist
        local sy = centerY + sin(b.scatterAng) * scDist * 0.64 - burstU * 18
        local mix = min(1.0, burstU * 1.45)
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
      local batAlpha = swarmAlpha * (isBehind and 0.86 or 1.0) * fadeOut
      if batAlpha > 0.01 then
        if radialOut > 0.05 and batAlpha > 0.03 then
          local tLen = 12 + 18 * b.scatterSpeed * radialOut
          local tx0 = bx - cos(b.scatterAng) * tLen
          local ty0 = by - sin(b.scatterAng) * tLen * 0.58
          vg.setLineCap("round")
          vg.beginPath()
          vg.moveTo(tx0, ty0)
          vg.lineTo(bx, by)
          vg.setStrokeColor(PAL.veinHot, 0.72 * batAlpha)
          vg.setLineWidth(1.8)
          vg.stroke()
          vg.setStrokeColor(PAL.goldHot, 0.78 * batAlpha)
          vg.setLineWidth(0.85)
          vg.stroke()
          vg.setLineCap("butt")
        end
        local activeRim = (radialOut > 0.05) and PAL.batScatterRim or rimCol
        drawBat(bx, by, b.size * persp * sizeMul, flap, tilt, batAlpha, bodyCol, eyeCol, activeRim)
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
  clipBow = M.EMERGE_BOW_RATIO, collarAlpha = 0, collarHalfW = 0,
  swarmAlpha = 0, swarmRadius = 84, swarmCenterY = M.MIRROR_Y - 26, swarmHeight = 46,
  swarmSpin = 0, swarmRadialOut = 0, swarmEyeGlow = 0,
}
local CAPE_OPTS   = { dim = false, dimAmount = 0.0, capeOpen = 1.0, hideOrbitBats = true, orbitBatsAlpha = 1.0 }
local WING_OPTS   = { dim = false, veinGlow = 0.0 }
local ARMOR_OPTS  = { dim = false, dimAmount = 0.0, pauldronScale = 1.0, heartGlow = 0.0, heartPulse = 0.0, trimGlow = 0.0 }
local JABOT_OPTS  = { dim = false, dimAmount = 0.0 }
local HEAD_OPTS   = {
  dim = false, dimAmount = 0.0, headTilt = 0.0, eyeLit = 0.0, eyeFlare = 0.0, fangDrop = 0.0, rubyFlare = 0.0,
  earFlare = 0.0, wingFlap = 0.0,
}
local ARMS_OPTS   = {
  dim = false, spread = 0.0, reach = nil, liftY = 0.0, rightLiftY = 0.0, rightReachX = 0.0,
  clawGlow = 0.0, reveal = 0.0, leftReveal = 0.0, rightReveal = 0.0,
  rightGrip = nil, cleaveProg = 0.0,
}
-- Contained heart-chest radial glow for Act 3B Lub-Dub (r <= 28px, zero blurry global halo)
local G_HEART_PULSE_GLOW = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 28, 72, 0.34)" },
  { 0.52, "rgba(168, 13, 41, 0.16)" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))

local SCYTHE_OPTS = {
  progress = 0.0, alpha = 0.0, rotOffset = 0.0, scaleMult = 1.0,
  gripX = nil, gripY = nil, drawGripFingers = false, gripAlpha = 1.0,
  isEnraged = false, dim = false, isCleaving = false, isFollowThrough = false,
  contrastRim = false,
}
local SHADOW_OPTS = { alpha = 0.0 }

local CLIP_CTX = {
  e = nil, fc = 0,
  showBody = false, useBodyClip = true,
  showWings = false, showArms = false, showScythe = false,
  cocoonDim = 1.0,
  riseY = 0, bob = 0, lean = 0, sqX = 1.0, sqY = 1.0,
  wingSpan = 0.22, wingFlap = 0,
  wingSpanL = 0.22, wingSpanR = 0.22, wingFlapL = 0, wingFlapR = 0,
  eyeGlint = 0, heartWave = 0, scytheFilament = 0,
  scytheSlashU = 0, scytheSlashAlpha = 0, roarWaveU = 0,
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
    parts.drawSingleWing(-1, ctx.wingFlapL, ctx.wingSpanL, false, false, fc, WING_OPTS)
    parts.drawSingleWing(1, ctx.wingFlapR, ctx.wingSpanR, false, false, fc, WING_OPTS)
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

-- Dual Lub-Dub ring burst + contained radial chest glow + 4 cardinal gold sparks (Act 3B, Zero-GC)
local function drawHeartPulseRing(ctx, waveU)
  local u = clamp01(waveU)
  if u <= 0.01 or u >= 0.99 then return end
  local cx = 0
  local cy = 2 + ctx.bob + ctx.riseY
  local glowEnv = sin(u * PI)

  -- Contained crimson glow warming armor & open V-lapel (r <= 28px)
  local glowR = min(28, 16 + glowEnv * 12)
  vg.push()
  vg.mulAlpha(0.95 * glowEnv)
  vg.setFillGradient(setRad(G_HEART_PULSE_GLOW, cx, cy, 2, cx, cy, glowR))
  vg.fillCircle(cx, cy, glowR, 20)
  vg.setFillGradient(nil)
  vg.pop()

  -- Beat 1 ("LUB"): expanding crimson + antique gold rings with 4 orbiting diamond sparks
  local u1 = clamp01(u / 0.68)
  if u1 < 0.99 then
    local a1 = 1.0 - u1 * 0.68
    local r1 = 10 + u1 * 42
    local rG = 7 + u1 * 28
    vg.setStrokeColor(PAL.veinHot, 0.94 * a1)
    vg.setLineWidth(max(1.0, 2.7 * a1))
    vg.strokeCircle(cx, cy, r1, 24)

    vg.setStrokeColor(PAL.goldLit, 0.88 * a1)
    vg.setLineWidth(max(0.8, 1.55 * a1))
    vg.strokeCircle(cx, cy, rG, 20)

    local spin = u1 * 0.65
    local dr = max(1.1, 2.8 * a1)
    vg.setFillColor(PAL.goldHot, 0.92 * a1)
    for q = 0, 3 do
      local ang = q * (PI * 0.5) + spin
      local sx = cx + cos(ang) * rG
      local sy = cy + sin(ang) * rG
      vg.beginPath()
      vg.moveTo(sx, sy - dr * 1.25); vg.lineTo(sx + dr * 0.85, sy)
      vg.lineTo(sx, sy + dr * 1.25); vg.lineTo(sx - dr * 0.85, sy)
      vg.closePath()
      vg.fill()
    end
  end

  -- Beat 2 ("DUB"): hot inner rose-white pulse + crisp 4-point star glint on heart ruby
  if u >= 0.36 then
    local u2 = clamp01((u - 0.36) / 0.64)
    local a2 = 1.0 - u2 * 0.72
    local r2 = 6 + u2 * 30
    vg.setStrokeColor(PAL.mirrorSpec, 0.92 * a2)
    vg.setLineWidth(max(0.9, 2.2 * a2))
    vg.strokeCircle(cx, cy, r2, 22)

    local stEnv = sin(u2 * PI)
    if stEnv > 0.04 then
      local hw = 10.5 * stEnv
      local hh = 10.5 * stEnv
      vg.setFillColor(PAL.mirrorFlash, 0.95 * stEnv)
      vg.beginPath()
      vg.moveTo(cx, cy - hh); vg.lineTo(cx + hw * 0.16, cy)
      vg.lineTo(cx, cy + hh); vg.lineTo(cx - hw * 0.16, cy)
      vg.closePath()
      vg.moveTo(cx - hw, cy); vg.lineTo(cx, cy - hh * 0.16)
      vg.lineTo(cx + hw, cy); vg.lineTo(cx, cy + hh * 0.16)
      vg.closePath()
      vg.fill()
    end
  end
end

-- Two arterial blood filaments curving up from right mirror rim into the forging Blood Scythe (Act 4b)
local function drawScytheBloodFilaments(ctx, amt, fc)
  local s = clamp01(amt)
  if s <= 0.02 then return end
  local baseX = SCYTHE_OPTS.gripX or 52
  local baseY = (SCYTHE_OPTS.gripY or (2 + ctx.bob)) + ctx.riseY
  local fCount = fc or 0

  for k = 0, 1 do
    local x0 = (k == 0) and 36 or 58
    local y0 = M.MIRROR_Y + ((k == 0) and -3 or 3)
    local tx = (k == 0) and baseX or (baseX + 12)
    local ty = (k == 0) and baseY or (baseY - 56)
    local mx = (k == 0) and (x0 + 26) or (max(x0, tx) + 28)
    local my = (y0 + ty) * 0.5 - ((k == 0) and 4 or -10)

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

    local u = (fCount * 0.048 + k * 0.5) % 1.0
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

-- Theatrical 3-layer sweeping crimson-gold scythe flourish crescent + tangential diamond sparks (Act 4b-2, Zero-GC)
local function drawScytheFlourishArc(ctx, slashU, slashAlpha, fc)
  local a = clamp01(slashAlpha or 0)
  if a <= 0.02 then return end
  local u = clamp01(slashU or 0)
  local cx = (SCYTHE_OPTS.gripX or 52) - 4
  local cy = (SCYTHE_OPTS.gripY or -8) + ctx.riseY
  local rMain = 84
  local headAng = lerp(-1.18, 0.42, u)
  local tailSpan = lerp(0.58, 1.42, sin(u * PI))
  local tailAng = headAng - tailSpan
  local leadTail = max(tailAng, headAng - 0.58)

  vg.setLineCap("round")
  vg.setLineJoin("round")

  -- 1. Obsidian contrast wake separating the slash cleanly from dark stone & crimson wing
  vg.setStrokeColor(0.04, 0.0, 0.015, 0.74 * a)
  vg.setLineWidth(11.5)
  vg.beginPath()
  vg.arc(cx, cy, rMain, tailAng, headAng, false, 24)
  vg.stroke()

  -- 2. Bright arterial crimson crescent body
  vg.setStrokeColor(PAL.veinHot, 0.86 * a)
  vg.setLineWidth(6.2)
  vg.beginPath()
  vg.arc(cx, cy, rMain, tailAng, headAng, false, 24)
  vg.stroke()

  -- 3. Inner antique gold streak & incandescent leading-edge rose-white core
  vg.setStrokeColor(PAL.goldLit, 0.90 * a)
  vg.setLineWidth(2.0)
  vg.beginPath()
  vg.arc(cx, cy, rMain - 3.6, tailAng + 0.12, headAng, false, 20)
  vg.stroke()

  vg.setStrokeColor(PAL.mirrorFlash, 0.96 * a)
  vg.setLineWidth(2.2)
  vg.beginPath()
  vg.arc(cx, cy, rMain + 0.6, leadTail, headAng, false, 14)
  vg.stroke()

  -- 4. Three deterministic diamond sparks shearing tangentially off the blade tip
  for k = 0, 2 do
    local spAng = headAng - k * 0.16
    local tangX, tangY = -sin(spAng), cos(spAng)
    local outR = rMain + (k == 1 and 8.0 or (k == 2 and -5.0 or 2.0))
    local travel = ((fc or 0) * 0.18 + k * 0.7) % 1.0
    local sx = cx + cos(spAng) * outR + tangX * (4.0 + travel * 9.0)
    local sy = cy + sin(spAng) * outR + tangY * (4.0 + travel * 9.0)
    local dr = (k == 0 and 3.1 or (k == 1 and 2.5 or 2.1)) * a
    vg.setFillColor(k == 1 and PAL.goldLit or "#fff0f3", 0.94 * a)
    vg.beginPath()
    vg.moveTo(sx, sy - dr * 1.35); vg.lineTo(sx + dr * 0.85, sy)
    vg.lineTo(sx, sy + dr * 1.35); vg.lineTo(sx - dr * 0.85, sy)
    vg.closePath()
    vg.fill()
  end

  vg.setLineCap("butt")
  vg.setLineJoin("miter")
end

-- Unified authoritative isometric crimson-gold ground shockwave on Act 5b roar (zero duplicate ring, Zero-GC)
local function drawRoarCrimsonWave(waveU)
  local u = clamp01(waveU)
  if u <= 0.005 or u >= 0.995 then return end
  local ez = 1.0 - (1.0 - u) * (1.0 - u)
  local a = 1.0 - u
  local r1 = 28 + ez * 270
  local r2 = 16 + ez * 190

  vg.push()
  vg.translate(0, M.MIRROR_Y)
  vg.scale(1, M.MIRROR_ASPECT_Y)

  -- Obsidian contrast track grounding the roar wave sharply on stone
  vg.setStrokeColor(0.04, 0.0, 0.015, 0.72 * a)
  vg.setLineWidth(max(1.6, 8.5 * a))
  vg.strokeCircle(0, 0, r1, 48)

  -- Primary crimson body
  vg.setStrokeColor(PAL.veinHot, 0.90 * a)
  vg.setLineWidth(max(1.2, 4.8 * a))
  vg.strokeCircle(0, 0, r1, 48)

  -- Inner antique-gold rim
  vg.setStrokeColor(PAL.goldLit, 0.92 * a)
  vg.setLineWidth(max(0.9, 2.0 * a))
  vg.strokeCircle(0, 0, r1 * 0.985, 48)

  -- Hot rose-white frontal crest
  vg.setStrokeColor(PAL.mirrorFlash, 0.88 * a)
  vg.setLineWidth(max(0.8, 1.2 * a))
  vg.beginPath()
  vg.arc(0, 0, r1 * 0.992, PI * 0.15, PI * 0.85, false, 24)
  vg.stroke()

  -- Secondary inner echo ring
  if r2 > 18 then
    vg.setStrokeColor(PAL.mirrorSpec, 0.68 * a)
    vg.setLineWidth(max(0.7, 1.8 * a))
    vg.strokeCircle(0, 0, r2, 40)
  end

  -- 12 alternating long/short radial impact needles
  vg.setLineCap("round")
  vg.setStrokeColor(PAL.goldLit, 0.78 * a)
  vg.setLineWidth(max(0.85, 1.65 * a))
  vg.beginPath()
  for k = 0, 11 do
    local ang = (k / 12) * TAU + 0.18
    local isLong = (k % 2 == 0)
    local rr0 = max(14, r1 - (isLong and 18 or 11))
    local rr1 = r1 + (isLong and 20 or 11)
    vg.moveTo(cos(ang) * rr0, sin(ang) * rr0)
    vg.lineTo(cos(ang) * rr1, sin(ang) * rr1)
  end
  vg.stroke()
  vg.setLineCap("butt")

  vg.pop()
end

-- Two staggered sonic roar arc pairs + compact 4-point mouth acoustic flash (Act 5b, Zero-GC)
local function drawRoarSonicArcs(ctx, waveU)
  local u = clamp01(waveU)
  if u <= 0.01 or u >= 0.99 then return end
  local env = sin(u * PI)
  if env <= 0.02 then return end
  local mx = 0
  local my = -26 + ctx.bob + ctx.riseY

  vg.push()
  if ctx.lean ~= 0 then
    vg.translate(0, 12)
    vg.rotate(ctx.lean)
    vg.translate(0, -12)
  end

  vg.setLineCap("round")
  for pair = 0, 1 do
    local uk = (u + pair * 0.24) % 1.0
    local a = sin(uk * PI) * env
    if a > 0.04 then
      local rLat = 18 + uk * 74
      local rTop = min(58, 16 + uk * 42)
      -- Obsidian contrast backing
      vg.setStrokeColor(0.04, 0.0, 0.015, 0.70 * a)
      vg.setLineWidth(4.8)
      vg.beginPath(); vg.arc(mx, my, rLat, PI * 0.72, PI * 1.28, false, 14); vg.stroke()
      vg.beginPath(); vg.arc(mx, my, rLat, -PI * 0.28, PI * 0.28, false, 14); vg.stroke()
      vg.beginPath(); vg.arc(mx, my, rTop, -PI * 0.72, -PI * 0.28, false, 12); vg.stroke()

      -- Arterial crimson core
      vg.setStrokeColor(PAL.veinHot, 0.88 * a)
      vg.setLineWidth(2.4)
      vg.beginPath(); vg.arc(mx, my, rLat, PI * 0.72, PI * 1.28, false, 14); vg.stroke()
      vg.beginPath(); vg.arc(mx, my, rLat, -PI * 0.28, PI * 0.28, false, 14); vg.stroke()
      vg.beginPath(); vg.arc(mx, my, rTop, -PI * 0.72, -PI * 0.28, false, 12); vg.stroke()

      -- Antique-gold / white inner highlight filament
      vg.setStrokeColor(pair == 0 and PAL.goldLit or PAL.mirrorFlash, 0.92 * a)
      vg.setLineWidth(1.0)
      vg.beginPath(); vg.arc(mx, my, rLat - 1.5, PI * 0.78, PI * 1.22, false, 12); vg.stroke()
      vg.beginPath(); vg.arc(mx, my, rLat - 1.5, -PI * 0.22, PI * 0.22, false, 12); vg.stroke()
      vg.beginPath(); vg.arc(mx, my, rTop - 1.5, -PI * 0.66, -PI * 0.34, false, 10); vg.stroke()
    end
  end
  vg.setLineCap("butt")

  -- Compact 4-point acoustic star burst at open fangs (<= 16px)
  local sh = 15.0 * env
  local sw = 9.5 * env
  vg.setFillColor(PAL.veinHot, 0.90 * env)
  vg.beginPath()
  vg.moveTo(mx, my - sh); vg.lineTo(mx + sw * 0.22, my)
  vg.lineTo(mx, my + sh); vg.lineTo(mx - sw * 0.22, my)
  vg.closePath()
  vg.moveTo(mx - sh, my); vg.lineTo(mx, my - sw * 0.22)
  vg.lineTo(mx + sh, my); vg.lineTo(mx, my + sw * 0.22)
  vg.closePath()
  vg.fill()

  vg.setFillColor(PAL.mirrorFlash, 0.96 * env)
  vg.beginPath()
  vg.moveTo(mx, my - sh * 0.62); vg.lineTo(mx + sw * 0.14, my)
  vg.lineTo(mx, my + sh * 0.62); vg.lineTo(mx - sw * 0.14, my)
  vg.closePath()
  vg.moveTo(mx - sh * 0.62, my); vg.lineTo(mx, my - sw * 0.14)
  vg.lineTo(mx + sh * 0.62, my); vg.lineTo(mx, my + sw * 0.14)
  vg.closePath()
  vg.fill()

  vg.pop()
end

local function evalActs1to3(p, fc, ctx, so)
  if p < 0.18 then
    -- Act 1 (0.00 -> 0.18): Bleeding organic arterial fissures, mirror pool opens earlier, rose window etches
    local t1 = seg(p, 0.00, 0.18)
    so.veinSpread = smoothstep(t1)
    so.mirrorOpen = 0.72 * smoothstep(seg(p, 0.02, 0.18))
    so.sealEtch = 0.46 * smoothstep(seg(p, 0.06, 0.18))
    so.heat = lerp(0.18, 0.58, t1)
    so.ripple = 0.28 * smoothstep(seg(p, 0.04, 0.18))
    so.droplets = lerp(0.08, 0.40, t1)
    so.clipBow = M.EMERGE_BOW_RATIO
    so.collarAlpha = 0
    so.collarHalfW = 0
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
    -- Act 2 (0.18 -> 0.38): Swarm converges, V-cone cocoon rises from center plane through liquid collar
    local t2 = seg(p, 0.18, 0.38)
    so.veinSpread = 1.0
    so.mirrorOpen = lerp(0.72, 1.00, smoothstep(seg(p, 0.18, 0.32)))
    so.sealEtch = lerp(0.46, 0.92, smoothstep(t2))
    so.heat = lerp(0.58, 0.78, t2)
    so.ripple = lerp(0.28, 0.82, smoothstep(t2))
    so.droplets = lerp(0.40, 0.72, t2)
    so.clipBow = M.EMERGE_BOW_RATIO
    so.swarmAlpha = lerp(0.35, 0.95, smoothstep(t2))
    so.swarmRadius = lerp(195, 76, smoothstep(t2))
    so.swarmCenterY = lerp(M.MIRROR_Y - 6, M.MIRROR_Y - 26, smoothstep(t2))
    so.swarmSpin = fc * 0.068

    if p >= 0.22 then
      local u = smoothstep(seg(p, 0.22, 0.38))
      ctx.showBody = true
      ctx.useBodyClip = true
      ctx.riseY = lerp(112, 34, u)
      so.collarAlpha = smoothstep(seg(p, 0.22, 0.28))
      so.collarHalfW = lerp(13, 22, u)
      ctx.cocoonDim = 1.0
      CAPE_OPTS.dim = false; CAPE_OPTS.dimAmount = 1.0; CAPE_OPTS.capeOpen = 0.04; CAPE_OPTS.hideOrbitBats = true
      ARMOR_OPTS.dim = false; ARMOR_OPTS.dimAmount = 1.0; ARMOR_OPTS.pauldronScale = 0.28; ARMOR_OPTS.heartGlow = 0.0; ARMOR_OPTS.heartPulse = 0.0; ARMOR_OPTS.trimGlow = 0.0
      JABOT_OPTS.dim = false; JABOT_OPTS.dimAmount = 1.0
      HEAD_OPTS.dim = false; HEAD_OPTS.dimAmount = lerp(1.0, 0.85, smoothstep(seg(p, 0.32, 0.38)))
      HEAD_OPTS.headTilt = lerp(0.14, 0.10, u); HEAD_OPTS.eyeLit = 0.0; HEAD_OPTS.eyeFlare = 0.0; HEAD_OPTS.fangDrop = 0.0; HEAD_OPTS.rubyFlare = 0.0; HEAD_OPTS.earFlare = 0.0; HEAD_OPTS.wingFlap = 0.0
    else
      so.collarAlpha = 0
      so.collarHalfW = 0
      ctx.showBody = false
    end
    return
  end

  -- Act 3 (0.38 -> 0.56): Head rises, eyes ignite, continuous dimAmount lighting cascade, Heart Reliquary Lub-Dub
  local t3 = seg(p, 0.38, 0.56)
  so.veinSpread = 1.0
  so.mirrorOpen = 1.00
  so.sealEtch = lerp(0.92, 1.00, smoothstep(seg(p, 0.38, 0.46)))
  so.heat = lerp(0.78, 0.94, t3)
  so.ripple = lerp(0.82, 0.86, t3)
  so.droplets = lerp(0.72, 0.80, t3)
  so.clipBow = M.EMERGE_BOW_RATIO
  so.collarAlpha = 1.0
  if p < 0.46 then
    so.collarHalfW = lerp(22, 17, smoothstep(seg(p, 0.38, 0.46)))
  else
    so.collarHalfW = lerp(17, 25, smoothstep(seg(p, 0.46, 0.56)))
  end
  so.swarmAlpha = 0.95
  so.swarmRadius = lerp(76, 86, smoothstep(seg(p, 0.46, 0.56)))
  so.swarmCenterY = M.MIRROR_Y - 26
  so.swarmSpin = fc * 0.068

  local headDim  = lerp(0.85, 0.0, smoothstep(seg(p, 0.38, 0.46)))
  local chestDim = 1.0 - smoothstep(seg(p, 0.44, 0.52))
  local cloakDim = 1.0 - smoothstep(seg(p, 0.46, 0.55))

  ctx.showBody = true
  ctx.useBodyClip = true
  ctx.riseY = lerp(34, 6, smoothstep(t3))
  if p < 0.455 then
    CAPE_OPTS.capeOpen = 0.04
    ARMOR_OPTS.pauldronScale = 0.28
  elseif p < 0.505 then
    CAPE_OPTS.capeOpen = lerp(0.04, 0.60, smoothstep(seg(p, 0.455, 0.505)))
    ARMOR_OPTS.pauldronScale = lerp(0.28, 0.64, smoothstep(seg(p, 0.455, 0.56)))
  else
    CAPE_OPTS.capeOpen = lerp(0.60, 0.68, smoothstep(seg(p, 0.505, 0.56)))
    ARMOR_OPTS.pauldronScale = lerp(0.28, 0.64, smoothstep(seg(p, 0.455, 0.56)))
  end
  CAPE_OPTS.hideOrbitBats = true
  ctx.cocoonDim = cloakDim
  CAPE_OPTS.dim = false; CAPE_OPTS.dimAmount = cloakDim
  ARMOR_OPTS.dim = false; ARMOR_OPTS.dimAmount = chestDim
  JABOT_OPTS.dim = false; JABOT_OPTS.dimAmount = chestDim
  HEAD_OPTS.dim = false; HEAD_OPTS.dimAmount = headDim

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
    ctx.wingSpanL = ctx.wingSpan
    ctx.wingSpanR = ctx.wingSpan
    ctx.wingFlapL = ctx.wingFlap
    ctx.wingFlapR = ctx.wingFlap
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
  so.clipBow = 1.00
  so.collarAlpha = 0.0
  so.collarHalfW = 0.0
  so.swarmAlpha = 0.95
  so.swarmCenterY = M.MIRROR_Y - 26
  so.swarmEyeGlow = 1.0
  so.swarmSpin = fc * 0.068

  ctx.showBody = true
  ctx.showWings = true
  ctx.showArms = true
  ctx.cocoonDim = 0.0
  CAPE_OPTS.dim = false; CAPE_OPTS.dimAmount = 0.0; CAPE_OPTS.hideOrbitBats = true
  ARMOR_OPTS.dim = false; ARMOR_OPTS.dimAmount = 0.0; ARMOR_OPTS.pauldronScale = 1.0; ARMOR_OPTS.heartGlow = 1.0; ARMOR_OPTS.heartPulse = 0.0
  JABOT_OPTS.dim = false; JABOT_OPTS.dimAmount = 0.0
  WING_OPTS.dim = false
  HEAD_OPTS.dim = false; HEAD_OPTS.dimAmount = 0.0; HEAD_OPTS.headTilt = -0.04; HEAD_OPTS.eyeLit = 1.0; HEAD_OPTS.eyeFlare = 0.25; HEAD_OPTS.fangDrop = 0.0; HEAD_OPTS.rubyFlare = 0.22; HEAD_OPTS.earFlare = 0.0; HEAD_OPTS.wingFlap = 0.0
  ARMS_OPTS.dim = false

  if p < 0.68 then
    -- Act 4a (0.56 -> 0.68): Zero-pop bow expansion to front rim, whip cocoon cape open, wings burst
    local u4a = seg(p, 0.56, 0.68)
    ctx.useBodyClip = (p < 0.62)
    so.clipBow = lerp(M.EMERGE_BOW_RATIO, 1.00, smoothstep(seg(p, 0.565, 0.615)))
    so.collarAlpha = 1.0 - smoothstep(seg(p, 0.56, 0.605))
    so.collarHalfW = lerp(25, 32, smoothstep(seg(p, 0.56, 0.605)))
    ctx.riseY = lerp(6, -5, smoothstep(u4a)) - sin(seg(p, 0.58, 0.68) * PI) * 2.5
    CAPE_OPTS.capeOpen = lerp(0.68, 1.00, smoothstep(seg(p, 0.56, 0.645)))
    ARMOR_OPTS.pauldronScale = lerp(0.64, 1.00, smoothstep(seg(p, 0.565, 0.645)))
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
    ctx.wingSpanL = ctx.wingSpan
    ctx.wingSpanR = ctx.wingSpan
    ctx.wingFlapL = ctx.wingFlap
    ctx.wingFlapR = ctx.wingFlap
    return
  end

  -- Act 4b (0.68 -> 0.78): 3-beat Blood Scythe choreography (Forge -> Flourish Slash -> Zero-Snap Dissolve)
  -- Right wing tucks smoothly away from blade so crimson-on-crimson camouflage is eliminated
  local u4b = seg(p, 0.68, 0.78)
  local tuckEnv = sin(u4b * PI)
  ctx.useBodyClip = false
  ctx.riseY = -5
  CAPE_OPTS.capeOpen = 1.00
  ARMOR_OPTS.trimGlow = lerp(0.65, 0.55, u4b)
  so.swarmRadius = 134
  SHADOW_OPTS.alpha = lerp(0.25, 0.45, smoothstep(u4b))

  ctx.wingSpan = 1.48
  ctx.wingFlap = -6
  ctx.wingSpanL = 1.48 + 0.06 * tuckEnv
  ctx.wingFlapL = -6 - 4 * tuckEnv
  ctx.wingSpanR = 1.48 - 0.42 * tuckEnv
  ctx.wingFlapR = -6 - 18 * tuckEnv
  WING_OPTS.veinGlow = 0.92

  local spread4b = lerp(0.55, 0.42, smoothstep(u4b))
  local reach4b = spread4b * 12
  local scAlpha, scProg, scRot, scScale
  local rRev, lRev, rReachX, rLiftY, liftY4b

  if p < 0.715 then
    -- 4b-1: Forge & cock back
    local fU = smoothstep(seg(p, 0.68, 0.715))
    scAlpha = fU
    scProg = lerp(0.12, 0.28, fU)
    scRot = lerp(-0.62, -0.45, fU)
    scScale = lerp(0.78, 1.16, fU)
    rRev = fU
    lRev = 0.0
    rReachX = lerp(0, 24, fU)
    rLiftY = lerp(0, -22, fU)
    liftY4b = -4
    ctx.lean = lerp(0.0, -0.14, fU)
    HEAD_OPTS.headTilt = -0.04
  elseif p < 0.755 then
    -- 4b-2: Theatrical sweeping flourish slash (~115 deg arc, peaking at p=0.73)
    local sU = smoothstep(seg(p, 0.715, 0.755))
    local sEnv = sin(sU * PI)
    scAlpha = 1.0
    scProg = lerp(0.28, 0.92, sU)
    scRot = lerp(-0.45, 0.42, sU)
    scScale = lerp(1.16, 1.12, sU)
    rRev = 1.0
    lRev = 0.35 * sEnv
    rReachX = 24 + 12 * sEnv
    rLiftY = lerp(-22, 6, sU)
    liftY4b = -4
    ctx.lean = lerp(-0.14, 0.08, sU)
    ctx.sqX = 1.0 + 0.03 * sEnv
    ctx.sqY = 1.0 - 0.025 * sEnv
    HEAD_OPTS.headTilt = lerp(-0.04, 0.04, sU)
    ctx.scytheSlashU = sU
    ctx.scytheSlashAlpha = sEnv ^ 0.7
  else
    -- 4b-3: Dissolve & exact zero-snap convergence into Act 5a (p=0.78)
    local dU = smoothstep(seg(p, 0.755, 0.78))
    scAlpha = 1.0 - dU
    scProg = lerp(0.92, 0.96, dU)
    scRot = lerp(0.42, 0.48, dU)
    scScale = lerp(1.12, 0.92, dU)
    rRev = 1.0 - dU
    lRev = 0.0
    rReachX = lerp(24, 0, dU)
    rLiftY = lerp(6, 0, dU)
    liftY4b = -4
    ctx.lean = lerp(0.08, -0.06, dU)
    HEAD_OPTS.headTilt = lerp(0.04, -0.04, dU)
  end

  ARMS_OPTS.spread = spread4b
  ARMS_OPTS.reach = reach4b
  ARMS_OPTS.liftY = liftY4b
  ARMS_OPTS.rightLiftY = rLiftY
  ARMS_OPTS.rightReachX = rReachX
  ARMS_OPTS.clawGlow = 0.0
  ARMS_OPTS.reveal = 0.0
  ARMS_OPTS.leftReveal = lRev
  ARMS_OPTS.rightReveal = rRev
  ARMS_OPTS.rightGrip = "SCYTHE"
  ARMS_OPTS.cleaveProg = scProg

  local _, _, gx, gy = BODY_PARTS.computeScytheGrip(ctx.bob, rRev, reach4b, liftY4b, rReachX, rLiftY, scProg)

  ctx.showScythe = true
  SCYTHE_OPTS.alpha = scAlpha
  SCYTHE_OPTS.progress = scProg
  SCYTHE_OPTS.rotOffset = scRot
  SCYTHE_OPTS.scaleMult = scScale
  SCYTHE_OPTS.gripX = gx
  SCYTHE_OPTS.gripY = gy
  SCYTHE_OPTS.drawGripFingers = (rRev > 0.05)
  SCYTHE_OPTS.gripAlpha = min(1, rRev * 1.35)
  SCYTHE_OPTS.isEnraged = false
  SCYTHE_OPTS.dim = false
  SCYTHE_OPTS.isCleaving = (p >= 0.715 and p <= 0.76)
  SCYTHE_OPTS.isFollowThrough = false
  SCYTHE_OPTS.contrastRim = true

  -- Peak arterial forge filaments during 0.68..0.725, fading cleanly by 0.745
  if p <= 0.725 then
    ctx.scytheFilament = smoothstep(seg(p, 0.68, 0.705))
  elseif p < 0.745 then
    ctx.scytheFilament = 1.0 - smoothstep(seg(p, 0.725, 0.745))
  else
    ctx.scytheFilament = 0.0
  end
end

local function evalAct5(p, fc, ctx, so)
  ctx.showBody = true
  ctx.useBodyClip = false
  ctx.showWings = true
  ctx.showArms = true
  ctx.cocoonDim = 0.0
  CAPE_OPTS.dim = false; CAPE_OPTS.dimAmount = 0.0; CAPE_OPTS.capeOpen = 1.0
  ARMOR_OPTS.dim = false; ARMOR_OPTS.dimAmount = 0.0; ARMOR_OPTS.pauldronScale = 1.0; ARMOR_OPTS.heartGlow = 1.0
  JABOT_OPTS.dim = false; JABOT_OPTS.dimAmount = 0.0
  WING_OPTS.dim = false
  HEAD_OPTS.dim = false; HEAD_OPTS.dimAmount = 0.0; HEAD_OPTS.eyeLit = 1.0
  ARMS_OPTS.dim = false
  so.clipBow = 1.0
  so.collarAlpha = 0.0
  so.collarHalfW = 0.0
  so.veinSpread = 1.0
  so.sealEtch = 1.0
  so.swarmCenterY = M.MIRROR_Y - 26
  so.swarmEyeGlow = 1.0
  so.swarmSpin = fc * 0.068

  if p < 0.85 then
    -- Act 5a (0.78 -> 0.85): Deeper predatory coil before roar
    local u = smoothstep(seg(p, 0.78, 0.85))
    so.mirrorOpen = 1.0
    so.heat = lerp(0.98, 0.96, u)
    so.ripple = lerp(0.92, 0.85, u)
    so.droplets = lerp(0.92, 0.88, u)
    so.swarmAlpha = lerp(0.95, 1.00, u)
    so.swarmRadius = lerp(134, 108, u)
    so.swarmRadialOut = 0.0

    ctx.wingSpan = lerp(1.48, 1.06, u)
    ctx.wingFlap = lerp(-6, 20, u)
    ctx.wingSpanL = ctx.wingSpan; ctx.wingSpanR = ctx.wingSpan
    ctx.wingFlapL = ctx.wingFlap; ctx.wingFlapR = ctx.wingFlap
    WING_OPTS.veinGlow = lerp(0.92, 0.85, u)
    ARMS_OPTS.spread = lerp(0.42, -0.32, u)
    ARMS_OPTS.liftY = lerp(-4, 6, u)
    ARMS_OPTS.reveal = 0.0
    ARMS_OPTS.leftReveal = 0.0
    ARMS_OPTS.rightReveal = 0.0
    ctx.lean = lerp(-0.06, -0.22, u)
    ctx.sqX = lerp(1.0, 0.92, u)
    ctx.sqY = lerp(1.0, 1.07, u)
    ctx.riseY = lerp(-5, -1, u)
    HEAD_OPTS.headTilt = lerp(-0.04, 0.10, u)
    HEAD_OPTS.eyeFlare = lerp(0.25, 0.45, u)
    HEAD_OPTS.rubyFlare = lerp(0.22, 0.85, u)
    HEAD_OPTS.earFlare = 0.0
    HEAD_OPTS.wingFlap = ctx.wingFlap
    ARMOR_OPTS.heartPulse = lerp(0.0, 2.4, u)
    ARMOR_OPTS.trimGlow = lerp(0.55, 0.80, u)
    CAPE_OPTS.hideOrbitBats = true
    CAPE_OPTS.orbitBatsAlpha = 0.0
    SHADOW_OPTS.alpha = lerp(0.45, 0.62, u)
    return
  end

  if p < 0.93 then
    -- Act 5b (0.85 -> 0.93): Explosive predatory roar, unified wave, sonic arcs & 18-bat burst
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

    ctx.wingSpan = lerp(1.06, 1.44, ez) + 0.30 * rEnv
    ctx.wingFlap = lerp(20, -16, ez)
    ctx.wingSpanL = ctx.wingSpan; ctx.wingSpanR = ctx.wingSpan
    ctx.wingFlapL = ctx.wingFlap; ctx.wingFlapR = ctx.wingFlap
    WING_OPTS.veinGlow = lerp(0.85, 0.95, ez)
    ARMS_OPTS.spread = lerp(-0.32, 0.98, ez) + 0.16 * rEnv
    ARMS_OPTS.liftY = lerp(6, 0, ez) - 18 * rEnv
    ARMS_OPTS.clawGlow = 0.95 * rEnv
    ARMS_OPTS.reveal = rEnv
    ARMS_OPTS.leftReveal = rEnv
    ARMS_OPTS.rightReveal = rEnv
    ctx.lean = lerp(-0.22, 0.08, ez) + 0.08 * rEnv
    ctx.sqX = 1.0 + 0.09 * rEnv
    ctx.sqY = 1.0 - 0.07 * rEnv
    ctx.riseY = lerp(-1, -4, ez) - 7 * rEnv
    HEAD_OPTS.headTilt = lerp(0.10, -0.02, ez) - 0.18 * rEnv
    HEAD_OPTS.eyeFlare = lerp(0.45, 0.55, ez) + 0.45 * rEnv
    HEAD_OPTS.fangDrop = 3.8 * rEnv
    HEAD_OPTS.rubyFlare = lerp(0.85, 0.35, ez)
    HEAD_OPTS.earFlare = 0.55 * rEnv
    HEAD_OPTS.wingFlap = ctx.wingFlap
    ARMOR_OPTS.heartPulse = lerp(2.4, 0.6, ez)
    ARMOR_OPTS.trimGlow = lerp(0.80, 0.45, ez)
    ctx.eyeGlint = 0.92 * rEnv
    ctx.roarWaveU = u
    CAPE_OPTS.hideOrbitBats = true
    CAPE_OPTS.orbitBatsAlpha = 0.0
    SHADOW_OPTS.alpha = lerp(0.62, 0.88, ez)
    return
  end

  -- Act 5c (0.93 -> 1.00): Mirror drains & exact zero-snap convergence into CHASE pose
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
  ctx.wingFlap = lerp(-16, sin(fc * 0.16) * 14, ez)
  ctx.wingSpanL = ctx.wingSpan; ctx.wingSpanR = ctx.wingSpan
  ctx.wingFlapL = ctx.wingFlap; ctx.wingFlapR = ctx.wingFlap
  WING_OPTS.veinGlow = lerp(0.95, 0.0, ez)
  ARMS_OPTS.spread = lerp(0.98, 0.15, ez)
  ARMS_OPTS.liftY = lerp(0.0, 0.15 * -8, ez)
  ARMS_OPTS.clawGlow = 0.0
  ARMS_OPTS.reveal = 0.0
  ARMS_OPTS.leftReveal = 0.0
  ARMS_OPTS.rightReveal = 0.0
  HEAD_OPTS.headTilt = lerp(-0.02, 0.0, ez)
  HEAD_OPTS.eyeFlare = lerp(0.55, 0.0, ez)
  HEAD_OPTS.fangDrop = 0.0
  HEAD_OPTS.rubyFlare = lerp(0.35, 0.0, ez)
  HEAD_OPTS.earFlare = 0.0
  HEAD_OPTS.wingFlap = ctx.wingFlap
  ARMOR_OPTS.heartPulse = lerp(0.6, 0.0, ez)
  ARMOR_OPTS.trimGlow = lerp(0.45, 0.0, ez)
  local capeBatA = smoothstep(seg(p, 0.945, 1.00))
  CAPE_OPTS.orbitBatsAlpha = capeBatA
  CAPE_OPTS.hideOrbitBats = (capeBatA <= 0.01)
  SHADOW_OPTS.alpha = lerp(0.88, 1.00, ez)
end

-- Dynamic responsive camera framing for the 5-act crimson ritual SPAWN_INTRO (zero-GC)
function M.getIntroFraming(boss, baseZoom, viewW, viewH, player)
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

  local bx = (boss and boss.x) or 0
  local by = (boss and boss.y) or 0
  local focusX, focusY = bx, by + focusOffY
  local spanW = 310

  if player ~= nil then
    local px, py = player.x or bx, player.y or by
    local dx, dy = px - bx, py - by
    local dist = sqrt(dx * dx + dy * dy)
    if dist > 1 and dist <= 340 then
      if vw < vh then
        local bossHalfSpan = (p >= 0.56) and 172 or 160
        local heroHalfSpan = 48
        local minX = min(px - heroHalfSpan, bx - bossHalfSpan)
        local maxX = max(px + heroHalfSpan, bx + bossHalfSpan)
        local boxMidX = (minX + maxX) * 0.5
        local retBlend = (p >= 0.93) and (smoothstep(seg(p, 0.93, 1.00)) * 0.25) or 0.0
        focusX = lerp(boxMidX, px, retBlend)
        focusY = by + focusOffY + dy * 0.26 * 0.28
        spanW = max(310, maxX - minX)
      else
        local heroBias
        if p < 0.18 then
          heroBias = lerp(0.32, 0.22, smoothstep(seg(p, 0.00, 0.18)))
        elseif p < 0.38 then
          heroBias = lerp(0.22, 0.18, smoothstep(seg(p, 0.18, 0.38)))
        elseif p < 0.56 then
          heroBias = lerp(0.18, 0.24, smoothstep(seg(p, 0.38, 0.56)))
        elseif p < 0.78 then
          heroBias = lerp(0.24, 0.28, smoothstep(seg(p, 0.56, 0.78)))
        elseif p < 0.93 then
          heroBias = 0.28
        else
          heroBias = lerp(0.28, 0.38, smoothstep(seg(p, 0.93, 1.00)))
        end
        focusX = bx + dx * heroBias
        focusY = by + focusOffY + dy * heroBias * 0.28
        local leftNeed = max(145, abs(focusX - px) + 46)
        local rightNeed = max(145, abs(bx - focusX) + 112)
        spanW = max(310, 2.0 * max(leftNeed, rightNeed))
      end
    end
  end

  local padW = (vw < vh) and 16 or 32
  local fitW = max(0.4, (vw - padW) / spanW)
  local fitH = max(0.4, (vh - 48) / 290)
  local targetZoom = max(0.4, min(bz * zoomMult, fitW, fitH))
  return targetZoom, focusX, focusY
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
  so.clipBow = M.EMERGE_BOW_RATIO; so.collarAlpha = 0; so.collarHalfW = 0
  so.swarmAlpha = 0; so.swarmRadius = 84; so.swarmCenterY = M.MIRROR_Y - 26; so.swarmHeight = 46
  so.swarmSpin = fCount * 0.055; so.swarmRadialOut = 0; so.swarmEyeGlow = 0
  CAPE_OPTS.dim = false; CAPE_OPTS.dimAmount = 0.0; CAPE_OPTS.capeOpen = 1.0; CAPE_OPTS.hideOrbitBats = true; CAPE_OPTS.orbitBatsAlpha = 0.0
  WING_OPTS.dim = false; WING_OPTS.veinGlow = 0.0
  ARMOR_OPTS.dim = false; ARMOR_OPTS.dimAmount = 0.0; ARMOR_OPTS.pauldronScale = 1.0; ARMOR_OPTS.heartGlow = 0.0; ARMOR_OPTS.heartPulse = 0.0; ARMOR_OPTS.trimGlow = 0.0
  JABOT_OPTS.dim = false; JABOT_OPTS.dimAmount = 0.0
  HEAD_OPTS.dim = false; HEAD_OPTS.dimAmount = 0.0; HEAD_OPTS.headTilt = 0.0; HEAD_OPTS.eyeLit = 0.0; HEAD_OPTS.eyeFlare = 0.0; HEAD_OPTS.fangDrop = 0.0; HEAD_OPTS.rubyFlare = 0.0
  ARMS_OPTS.dim = false; ARMS_OPTS.spread = 0.0; ARMS_OPTS.reach = nil; ARMS_OPTS.liftY = 0.0; ARMS_OPTS.rightLiftY = 0.0; ARMS_OPTS.rightReachX = 0.0; ARMS_OPTS.clawGlow = 0.0; ARMS_OPTS.reveal = 0.0; ARMS_OPTS.leftReveal = 0.0; ARMS_OPTS.rightReveal = 0.0; ARMS_OPTS.rightGrip = nil; ARMS_OPTS.cleaveProg = 0.0
  SCYTHE_OPTS.progress = 0.0; SCYTHE_OPTS.alpha = 0.0; SCYTHE_OPTS.rotOffset = 0.0; SCYTHE_OPTS.scaleMult = 1.0; SCYTHE_OPTS.gripX = nil; SCYTHE_OPTS.gripY = nil; SCYTHE_OPTS.drawGripFingers = false; SCYTHE_OPTS.gripAlpha = 1.0; SCYTHE_OPTS.isEnraged = false; SCYTHE_OPTS.dim = false; SCYTHE_OPTS.isCleaving = false; SCYTHE_OPTS.isFollowThrough = false; SCYTHE_OPTS.contrastRim = false
  SHADOW_OPTS.alpha = 0.0

  ctx.e = e; ctx.fc = fCount
  ctx.showBody = false; ctx.useBodyClip = true
  ctx.showWings = false; ctx.showArms = false; ctx.showScythe = false
  ctx.cocoonDim = 1.0
  ctx.riseY = 0; ctx.bob = 0; ctx.lean = 0; ctx.sqX = 1.0; ctx.sqY = 1.0
  ctx.wingSpan = 0.22; ctx.wingFlap = 0
  ctx.wingSpanL = 0.22; ctx.wingSpanR = 0.22; ctx.wingFlapL = 0; ctx.wingFlapR = 0
  ctx.eyeGlint = 0; ctx.heartWave = 0; ctx.scytheFilament = 0
  ctx.scytheSlashU = 0; ctx.scytheSlashAlpha = 0; ctx.roarWaveU = 0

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

  if ctx.roarWaveU > 0.005 then
    drawRoarSonicArcs(ctx, ctx.roarWaveU)
  end

  if ctx.scytheSlashAlpha > 0.02 then
    drawScytheFlourishArc(ctx, ctx.scytheSlashU, ctx.scytheSlashAlpha, fCount)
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

local SKIP_HIT_RECT = { x = 0, y = 0, w = 0, h = 0, active = false }

function M.clearSkipHint()
  SKIP_HIT_RECT.active = false
end

function M.isPointInSkipHint(x, y)
  if not SKIP_HIT_RECT.active or x == nil or y == nil then return false end
  return x >= SKIP_HIT_RECT.x and x <= SKIP_HIT_RECT.x + SKIP_HIT_RECT.w
    and y >= SKIP_HIT_RECT.y and y <= SKIP_HIT_RECT.y + SKIP_HIT_RECT.h
end

function M.drawSkipHint(boss, cam, viewW, viewH, _fonts, i18n, tFrame, isTouch, canSkip)
  SKIP_HIT_RECT.active = false
  if not canSkip or not boss or boss.bossId ~= 1 or boss.actionState ~= "SPAWN_INTRO" then
    return nil
  end
  local p = M.getIntroProgress(boss)
  if p < 0.08 or p >= 0.92 then return nil end

  local vw = max(1, viewW or 1280)
  local vh = max(1, viewH or 720)
  local lb = (cam and cam.cinematic and cam.cinematic.letterboxProgress) or 0
  local barH = math.floor(vh * 0.11 * lb)
  if barH < 24 then return nil end

  local fadeIn = smoothstep(seg(p, 0.08, 0.14))
  local fadeOut = 1.0 - smoothstep(seg(p, 0.86, 0.92))
  local pulse = 0.72 + 0.18 * sin((tFrame or 0) * 0.07)
  local alpha = fadeIn * fadeOut * pulse
  if alpha <= 0.02 then return nil end

  local labelKey = isTouch and "match.bossIntro.skipTouch" or "match.bossIntro.skipDesktop"
  local label = (i18n and i18n.t) and i18n.t(labelKey) or (isTouch and "TAP TO SKIP" or "[SPACE] SKIP")
  local font = theme.font("cinzel", isTouch and 11 or 11.5, 700)
  local textW = font:getWidth(label)
  local pillH = min(barH - 10, isTouch and 30 or 28)
  local pillW = textW + 26
  local rightMargin = (vw < vh) and 14 or 22
  local px = math.floor(vw - rightMargin - pillW)
  local py = math.floor(vh - barH * 0.5 - pillH * 0.5)

  local lg = love.graphics
  lg.setColor(0.07, 0.04, 0.07, 0.76 * alpha)
  theme.drawChamferRect("fill", px, py, pillW, pillH, 5)
  lg.setLineWidth(1.0)
  lg.setColor(0.85, 0.69, 0.42, 0.50 * alpha)
  theme.drawChamferRect("line", px, py, pillW, pillH, 5)
  lg.setFont(font)
  lg.setColor(0.93, 0.89, 0.80, 0.94 * alpha)
  lg.printf(label, px, py + (pillH - font:getHeight()) * 0.5, pillW, "center")
  lg.setColor(1, 1, 1, 1)

  SKIP_HIT_RECT.x = px - 8
  SKIP_HIT_RECT.y = py - 8
  SKIP_HIT_RECT.w = pillW + 16
  SKIP_HIT_RECT.h = pillH + 16
  SKIP_HIT_RECT.active = true
  return SKIP_HIT_RECT
end

M.drawHeartPulseRing = drawHeartPulseRing
M.drawScytheFlourishArc = drawScytheFlourishArc
M.drawRoarCrimsonWave = drawRoarCrimsonWave
M.drawRoarSonicArcs = drawRoarSonicArcs

return M
