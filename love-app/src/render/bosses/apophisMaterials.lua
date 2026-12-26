-- Boss 5: Apófis, o Devorador das Dunas — Shared Constants, Palettes, Pre-compiled Gradients & Scratch Buffers
-- Zero-GC module mirroring abyssalMonolithMaterials.lua for Phase 1 (Leviatã Couraçado), Ecdise (50%),
-- Phase 2 (Apófis, a Serpente do Caos), sand craters (stencil) and seismic burrow crest (~70px).

local vg = require("src.render.vg")

local M = {}

local max = math.max
local min = math.min

-- ============================================================================
-- 1. Anatomy & Geometry Constants (16-segment colossal sand leviathan)
-- ============================================================================
M.SEG_COUNT = 16
M.SEG_RADII = {
  35, 36, 38, 37, 36, 34, 32, 30,
  28, 26, 23, 20, 17, 15, 12, 9
}
M.SEG_SPACINGS = {
  22, 22, 22, 21, 21, 20, 20, 19,
  18, 18, 17, 16, 15, 14, 13
}
-- Cobra hood expansion on segments 2..5 (~1.85x peak width in Phase 2)
M.HOOD_WIDTH_MULT = {
  [2] = 1.62,
  [3] = 2.02,
  [4] = 1.88,
  [5] = 1.42,
}

-- Embedded ancient spears/harpoons stuck in Phase 1 armor plates
M.LANCE_DEFS = {
  [4]  = { side = -1, tilt = -0.62, len = 46, offY = -0.40, hasBanner = true,  bannerLen = 23 },
  [7]  = { side =  1, tilt =  0.48, len = 38, offY = -0.42, hasBanner = false, bannerLen = 0 },
  [10] = { side = -1, tilt = -0.78, len = 34, offY = -0.35, hasBanner = true,  bannerLen = 17 },
}

-- Deterministic Ecdysis carapace shatter splinters (flung OUTWARD into air around body)
M.ECDISE_SHARDS = {
  { seg = 1,  side = -1, ang = -2.45, dist = 78, len = 18, w = 7.0, rot = -2.1, vy = -28 },
  { seg = 1,  side =  1, ang = -0.55, dist = 84, len = 16, w = 6.5, rot =  2.3, vy = -22 },
  { seg = 2,  side = -1, ang = -2.90, dist = 92, len = 22, w = 8.0, rot = -2.8, vy = -16 },
  { seg = 3,  side =  1, ang = -0.25, dist = 96, len = 21, w = 7.5, rot =  2.5, vy = -20 },
  { seg = 4,  side = -1, ang =  2.85, dist = 82, len = 19, w = 7.0, rot = -1.7, vy = -10 },
  { seg = 5,  side =  1, ang =  0.42, dist = 86, len = 17, w = 6.2, rot =  2.0, vy = -12 },
  { seg = 6,  side = -1, ang = -2.18, dist = 74, len = 15, w = 5.8, rot = -2.4, vy = -18 },
  { seg = 7,  side =  1, ang =  0.18, dist = 76, len = 16, w = 5.5, rot =  1.8, vy = -14 },
  { seg = 8,  side = -1, ang =  2.62, dist = 68, len = 14, w = 5.2, rot = -1.5, vy =  -8 },
  { seg = 9,  side =  1, ang = -0.40, dist = 70, len = 15, w = 5.4, rot =  2.2, vy = -10 },
  { seg = 10, side = -1, ang = -2.75, dist = 62, len = 13, w = 4.8, rot = -2.0, vy =  -6 },
  { seg = 11, side =  1, ang =  0.58, dist = 58, len = 12, w = 4.5, rot =  1.6, vy =  -8 },
}

-- Asymmetric organic sandstone slabs clustered around crater edges (not evenly spaced dice!)
M.CRATER_CHUNKS = {
  { a = 0.28, rm = 1.09, w = 18, h = 8.5, r =  0.22, back = false },
  { a = 0.62, rm = 1.16, w = 11, h = 6.0, r =  0.48, back = false },
  { a = 1.44, rm = 1.11, w = 22, h = 9.5, r = -0.14, back = false },
  { a = 1.78, rm = 1.21, w = 10, h = 5.5, r =  0.34, back = false },
  { a = 2.52, rm = 1.10, w = 19, h = 8.8, r = -0.32, back = false },
  { a = 3.74, rm = 1.09, w = 17, h = 8.2, r =  0.26, back = true },
  { a = 4.38, rm = 1.13, w = 21, h = 9.0, r = -0.10, back = true },
  { a = 5.36, rm = 1.10, w = 15, h = 7.4, r =  0.30, back = true },
}

-- Deterministic spray debris for seismic crest & crater eruption
M.CREST_DEBRIS = {
  { x = -29, phase = 0.05, rate = 0.032, h = 22, drift = -10, sz = 3.0, dark = false },
  { x = -18, phase = 0.37, rate = 0.041, h = 30, drift =  -6, sz = 2.4, dark = true  },
  { x =  -8, phase = 0.68, rate = 0.036, h = 35, drift =  -2, sz = 3.4, dark = false },
  { x =   2, phase = 0.19, rate = 0.044, h = 32, drift =   4, sz = 2.6, dark = true  },
  { x =  12, phase = 0.52, rate = 0.033, h = 28, drift =   8, sz = 2.9, dark = false },
  { x =  22, phase = 0.81, rate = 0.039, h = 24, drift =  12, sz = 2.2, dark = true  },
  { x =  30, phase = 0.27, rate = 0.035, h = 18, drift =  14, sz = 2.7, dark = false },
  { x =   0, phase = 0.90, rate = 0.046, h = 38, drift =  -3, sz = 2.0, dark = false },
}

-- Deterministic serrated front lip offsets (10 nodes X-ordered across crater width)
M.CRATER_LIP_JITTER = {
  0.00, 0.08, -0.06, 0.10, -0.04, 0.09, -0.05, 0.07, -0.04, 0.00
}

-- ============================================================================
-- 2. Palettes (High Contrast vs SANDWORM ochre sand low=[132,92,52] high=[178,134,78])
-- ============================================================================
M.PALS = {
  -- Phase 1: Leviatã Couraçado (weathered sandstone-bone & deep gothic ink)
  p1 = {
    ink         = "#140b07",
    seam        = "#2c190f",
    fleshDark   = "#27140d",
    fleshMid    = "#3f2317",
    fleshRim    = "#573222",
    lit         = "#f0e3c6",
    mid         = "#c9b086",
    shade       = "#82643d",
    dark        = "#4c331e",
    ridge       = "#faf1da",
    toothLit    = "#f4ebd3",
    toothMid    = "#cab48d",
    toothShade  = "#7d6442",
    throatDeep  = "#100606",
    throatMid   = "#36120c",
    throatLip   = "#66281a",
    woodShaft   = "#3c2b22",
    ironDark    = "#4e5259",
    ironLit     = "#989fa8",
    bronze      = "#9c7840",
    bronzeHi    = "#d8b46c",
    banner      = "#8f2c22",
    bannerShade = "#501611",
    acid        = "#c8f560",
    acidCore    = "#f7ffcf",
  },
  -- Phase 2: Apófis, a Serpente do Caos (abyssal chitin, bone hood, acid-gold bile)
  p2 = {
    ink         = "#090407",
    seam        = "#14080e",
    bodyBase    = "#1f1419",
    bodyLit     = "#3a2530",
    bodyRidge   = "#5c3b4c",
    bodyShade   = "#11080c",
    boneLit     = "#e6dcc2",
    boneMid     = "#a49276",
    boneShade   = "#50403f",
    memDark     = "#240f1a",
    memMid      = "#461c2a",
    memLit      = "#612536",
    acidDark    = "#436910",
    acidMid     = "#8ec92c",
    acidBright  = "#c8f560",
    acidCore    = "#f7ffcf",
    throatDeep  = "#080406",
    throatBile  = "#2d4510",
    eyeSocket   = "#090504",
  },
  -- Exposed / Staggered vulnerability tint (amber-gold cracks)
  stagger = {
    ink         = "#0f0907",
    crack       = "#ffcf66",
    crackCore   = "#fff8d6",
    star        = "#ffd66b",
  },
  -- Arena-matched SANDWORM crater & seismic crest colors
  sand = {
    pitDeep     = "#0a0503",
    pitMid      = "#251309",
    pitWall     = "#3f2312",
    lipLit      = "#e8c588",
    lipMid      = "#bd8d4f",
    lipShade    = "#6e4724",
    lipDark     = "#3d2311",
    crack       = "#241208",
    dustLit     = "#f0d5a0",
    shadowRgb   = { 40 / 255, 19 / 255, 12 / 255, 0.46 },
    crestAcid   = "#9ed936",
  },
}

-- Numeric RGBA arrays for zero-GC lerp between Phase 1 and Phase 2
M.COLS = {
  p1Flesh     = { 0x36 / 255, 0x1e / 255, 0x13 / 255, 1 },
  p2Flesh     = { 0x1a / 255, 0x0f / 255, 0x15 / 255, 1 },
  p1Lit       = { 0xf0 / 255, 0xe3 / 255, 0xc6 / 255, 1 },
  p2Lit       = { 0x3a / 255, 0x25 / 255, 0x30 / 255, 1 },
  p1Mid       = { 0xc9 / 255, 0xb0 / 255, 0x86 / 255, 1 },
  p2Mid       = { 0x1f / 255, 0x14 / 255, 0x19 / 255, 1 },
  p1Shade     = { 0x82 / 255, 0x64 / 255, 0x3d / 255, 1 },
  p2Shade     = { 0x11 / 255, 0x08 / 255, 0x0c / 255, 1 },
}

-- ============================================================================
-- 3. Pre-compiled Gradients (Reserved strictly for large focal fills = high FPS)
-- ============================================================================
local function makeLinDesc(compiled)
  return {
    type = 1, x0 = 0, y0 = 0, x1 = 1, y1 = 0, r0 = 0, r1 = 0,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId
  }
end

local function makeRadDesc(compiled)
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId
  }
end

local function setLin(g, x0, y0, x1, y1)
  g.x0, g.y0, g.x1, g.y1 = x0, y0, x1, y1
  return g
end

local function setRad(g, x0, y0, r0, x1, y1, r1)
  g.x0, g.y0, g.r0, g.x1, g.y1, g.r1 = x0, y0, max(0, r0), x1, y1, max(0.001, r1)
  return g
end

M.makeLinDesc = makeLinDesc
M.makeRadDesc = makeRadDesc
M.setLin = setLin
M.setRad = setRad

M.GRADS = {
  p1Throat = makeRadDesc(vg.compileStops({
    { 0.00, "#090303" },
    { 0.56, "#280d0a" },
    { 0.86, "#5a2117" },
    { 1.00, "#763622" },
  })),
  p2Throat = makeRadDesc(vg.compileStops({
    { 0.00, "#060305" },
    { 0.62, "#151f0a" },
    { 0.88, "#3e6612" },
    { 1.00, "#74ad1e" },
  })),
  acidCore = makeRadDesc(vg.compileStops({
    { 0.00, "#f7ffcf" },
    { 0.34, "#c8f560" },
    { 0.72, "#74b01e" },
    { 1.00, "rgba(67, 105, 16, 0)" },
  })),
  craterPit = makeRadDesc(vg.compileStops({
    { 0.00, "#060302" },
    { 0.56, "#190c06" },
    { 0.86, "#3a200f" },
    { 1.00, "#5e3819" },
  })),
  craterApron = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(96, 62, 30, 0.50)" },
    { 0.62, "rgba(176, 128, 68, 0.24)" },
    { 1.00, "rgba(176, 128, 68, 0)" },
  })),
  crestRidge = makeLinDesc(vg.compileStops({
    { 0.00, "#eac88a" },
    { 0.48, "#b38146" },
    { 1.00, "#4a2c14" },
  })),
  crestShadow = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(38, 19, 9, 0.48)" },
    { 0.65, "rgba(74, 42, 18, 0.22)" },
    { 1.00, "rgba(0, 0, 0, 0)" },
  })),
}

-- ============================================================================
-- 4. Zero-GC Helpers & Geometric Primitives
-- ============================================================================
local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

local function lerp(a, b, t)
  return a + (b - a) * t
end

local function smoothstep(t)
  local c = clamp01(t)
  return c * c * (3 - 2 * c)
end

local function lerpColor(out, a, b, t)
  out[1] = a[1] + (b[1] - a[1]) * t
  out[2] = a[2] + (b[2] - a[2]) * t
  out[3] = a[3] + (b[3] - a[3]) * t
  out[4] = a[4] + (b[4] - a[4]) * t
  return out
end

local function tracePolyN(pts, n)
  vg.beginPath()
  vg.moveTo(pts[1], pts[2])
  for i = 3, n, 2 do
    vg.lineTo(pts[i], pts[i + 1])
  end
  vg.closePath()
end

M.clamp01 = clamp01
M.lerp = lerp
M.smoothstep = smoothstep
M.lerpColor = lerpColor
M.tracePolyN = tracePolyN

function M.drawBeveledPlate(pts, count, fillCol, shadePts, shadeCount, shadeCol, shadeAlpha, inkCol, lw, rimCol, rimIdxA, rimIdxB)
  if type(fillCol) == "string" then
    vg.setFillColor(fillCol)
  else
    vg.setFillColor(fillCol[1], fillCol[2], fillCol[3], fillCol[4] or 1)
  end
  tracePolyN(pts, count)
  vg.fill()

  if shadePts and shadeCount and shadeCount >= 6 then
    vg.setFillColor(shadeCol, shadeAlpha or 0.42)
    tracePolyN(shadePts, shadeCount)
    vg.fill()
    tracePolyN(pts, count)
  end

  if rimCol and rimIdxA and rimIdxB then
    vg.setStrokeColor(rimCol)
    vg.setLineWidth(max(0.8, (lw or 1.8) * 0.60))
    vg.beginPath()
    vg.moveTo(pts[rimIdxA], pts[rimIdxA + 1])
    vg.lineTo(pts[rimIdxB], pts[rimIdxB + 1])
    vg.stroke()
    tracePolyN(pts, count)
  end

  vg.setStrokeColor(inkCol)
  vg.setLineWidth(lw or 1.8)
  vg.stroke()
end

function M.drawAcidVeinStroke(w, intensity, isBright)
  local inten = clamp01(intensity or 1.0)
  if inten <= 0.02 then return end
  vg.setStrokeColor(M.PALS.p2.acidDark, 0.72 * inten)
  vg.setLineWidth(w + 1.8)
  vg.stroke()

  vg.setStrokeColor(isBright and M.PALS.p2.acidBright or M.PALS.p2.acidMid, 0.94 * inten)
  vg.setLineWidth(w)
  vg.stroke()

  if inten > 0.35 then
    vg.setStrokeColor(M.PALS.p2.acidCore, 0.88 * inten)
    vg.setLineWidth(max(0.7, w * 0.42))
    vg.stroke()
  end
end

-- ============================================================================
-- 5. Pre-allocated Scratch Buffers (Zero per-frame allocations)
-- ============================================================================
M.POLY = {
  QUAD   = { 0, 0, 0, 0, 0, 0, 0, 0 },
  QUAD2  = { 0, 0, 0, 0, 0, 0, 0, 0 },
  PENT   = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  HEX    = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  TRI    = { 0, 0, 0, 0, 0, 0 },
  SHARD  = { 0, 0, 0, 0, 0, 0, 0, 0 },
  LIP_X  = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  LIP_Y  = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  TMP_C  = { 0, 0, 0, 1 },
}

local function makeSegTable(n)
  local t = {}
  for i = 1, n do
    t[i] = {
      x = 0, y = 0, z = 0,
      angle = 0,
      radius = M.SEG_RADII[i] or 16,
      spacing = M.SEG_SPACINGS[i] or 18,
      submerged = false,
      sx = 0, sy = 0,
      tx = 1, ty = 0,
      nx = 0, ny = 1,
      segDist = 18,
      depth = 0,
    }
  end
  return t
end

M.SCRATCH = {
  segs     = makeSegTable(M.SEG_COUNT),
  sortIdx  = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 },
  hoodLX   = { 0, 0, 0, 0, 0, 0 },
  hoodLY   = { 0, 0, 0, 0, 0, 0 },
  hoodRX   = { 0, 0, 0, 0, 0, 0 },
  hoodRY   = { 0, 0, 0, 0, 0, 0 },
  hoodBLX  = { 0, 0, 0, 0, 0, 0 },
  hoodBLY  = { 0, 0, 0, 0, 0, 0 },
  hoodBRX  = { 0, 0, 0, 0, 0, 0 },
  hoodBRY  = { 0, 0, 0, 0, 0, 0 },
  craters  = {
    { x = 0, y = 0, rx = 64, ry = 28, pocketBot = 160, lipX = {0,0,0,0,0,0,0,0,0,0}, lipY = {0,0,0,0,0,0,0,0,0,0} },
    { x = 0, y = 0, rx = 64, ry = 28, pocketBot = 160, lipX = {0,0,0,0,0,0,0,0,0,0}, lipY = {0,0,0,0,0,0,0,0,0,0} },
  },
  crestPts = {},
}
for i = 1, 12 do
  M.SCRATCH.crestPts[i] = { x = 0, y = 0, r = 34 }
end

return M
