-- Boss 5: Apófis, o Devorador das Dunas — Shared Constants, Palettes, Pre-compiled Gradients & Scratch Buffers
-- Zero-GC module supporting Phase 1 (Ocre-Dourado / Umber / Carmesim), Ecdise (50%),
-- Phase 2 (Obsidiana-Violeta / Ouro Antigo / Esmeralda Neon / Carne-Ameixa), sand craters (stencil)
-- and seismic burrow crest (~110px).

local vg = require("src.render.vg")

local M = {}

local max = math.max
local min = math.min
local sin = math.sin
local PI = math.pi

-- ============================================================================
-- 1. Anatomy & Geometry Constants (16-segment colossal sand leviathan)
-- ============================================================================
M.SEG_COUNT = 16
-- Cylindrical 3/4 taper recalibrated from Phase 1 / Phase 2 reference art (head -> rear)
M.SEG_RADII = {
  37, 39, 41, 40, 39, 37, 35, 32,
  29, 26, 23, 20, 17, 14, 11, 8.5
}
M.SEG_SPACINGS = {
  21, 22, 22, 21, 21, 20, 19, 18,
  17, 17, 16, 15, 14, 13, 12
}
-- Obsidian cervical collar spacing reference is kept in apophisHead.lua

-- Embedded ancient spears/harpoons stuck in Phase 1 armor plates.
-- Convention: base at (def.offX or 0, r * def.offY * def.side);
-- shaft extends from (0, +4.5) to (0, -def.len) before rotation by def.tilt.
--   side =  1, offY < 0 => dorsal (-Y) side;   side = -1, offY < 0 => ventral (+Y) side.
--   tilt < 0 rotates shaft backward/up-left;   tilt > 0 rotates shaft forward (or down-right when > PI/2).
--   bannerSide = +1 / -1 picks which side of the shaft the forked banner streams toward clear space.
M.LANCE_SEG_ORDER = { 11, 8, 5, 3 }
M.LANCE_DEFS = {
  [3]  = { side =  1, tilt = -0.96, len = 36, offX = 10, offY = -0.44, hasBanner = true, bannerLen = 18, bannerSide =  1, hasCollar = false, woundAng = -0.35, bannerFork = true },
  [5]  = { side =  1, tilt =  0.28, len = 46, offX = -4, offY = -0.26, hasBanner = true, bannerLen = 27, bannerSide = -1, hasCollar = true,  woundAng =  0.22, bannerFork = true },
  [8]  = { side = -1, tilt = -2.38, len = 41, offX =  2, offY = -0.42, hasBanner = true, bannerLen = 21, bannerSide = -1, hasCollar = false, woundAng =  0.48, bannerFork = true },
  [11] = { side =  1, tilt = -0.68, len = 37, offX =  2, offY = -0.34, hasBanner = true, bannerLen = 19, bannerSide =  1, hasCollar = true,  woundAng = -0.18, bannerFork = true },
}

-- Deterministic micro-cracks & edge chips per body segment (segs 2..15) for Phase 2 wear
M.SEG_CRACKS = {
  [2]  = { { x0 = -0.38, y0 = -0.78, mx = -0.20, my = -0.52, x1 = -0.06, y1 = -0.34 }, { x0 = 0.42, y0 = -0.20, mx = 0.26, my = -0.08, x1 = 0.14, y1 =  0.04 } },
  [3]  = { { x0 = -0.52, y0 = -0.30, mx = -0.28, my = -0.24, x1 = -0.12, y1 = -0.12 }, { x0 = 0.30, y0 = -0.82, mx = 0.22, my = -0.60, x1 = 0.34, y1 = -0.44 } },
  [4]  = { { x0 = -0.18, y0 = -0.86, mx = -0.10, my = -0.62, x1 = -0.24, y1 = -0.44 }, { x0 = 0.48, y0 =  0.26, mx = 0.28, my =  0.34, x1 = 0.12, y1 =  0.48 } },
  [5]  = { { x0 = -0.46, y0 = -0.58, mx = -0.26, my = -0.46, x1 = -0.10, y1 = -0.52 }, { x0 = 0.36, y0 = -0.34, mx = 0.20, my = -0.18, x1 = 0.28, y1 = -0.02 } },
  [6]  = { { x0 = -0.32, y0 =  0.22, mx = -0.14, my =  0.36, x1 = -0.04, y1 =  0.54 }, { x0 = 0.50, y0 = -0.68, mx = 0.34, my = -0.48, x1 = 0.18, y1 = -0.38 } },
  [7]  = { { x0 = -0.56, y0 = -0.42, mx = -0.30, my = -0.30, x1 = -0.16, y1 = -0.18 }, { x0 = 0.22, y0 = -0.78, mx = 0.14, my = -0.58, x1 = 0.02, y1 = -0.42 } },
  [8]  = { { x0 = -0.24, y0 = -0.82, mx = -0.08, my = -0.60, x1 = -0.18, y1 = -0.40 }, { x0 = 0.44, y0 = -0.16, mx = 0.24, my = -0.04, x1 = 0.08, y1 =  0.08 } },
  [9]  = { { x0 = -0.48, y0 = -0.26, mx = -0.26, my = -0.18, x1 = -0.08, y1 = -0.30 }, { x0 = 0.34, y0 =  0.20, mx = 0.18, my =  0.34, x1 = 0.04, y1 =  0.46 } },
  [10] = { { x0 = -0.36, y0 = -0.74, mx = -0.18, my = -0.54, x1 = -0.02, y1 = -0.40 }, { x0 = 0.46, y0 = -0.54, mx = 0.28, my = -0.38, x1 = 0.16, y1 = -0.22 } },
  [11] = { { x0 = -0.50, y0 =  0.18, mx = -0.28, my =  0.28, x1 = -0.12, y1 =  0.42 }, { x0 = 0.26, y0 = -0.72, mx = 0.16, my = -0.52, x1 = 0.26, y1 = -0.34 } },
  [12] = { { x0 = -0.30, y0 = -0.68, mx = -0.14, my = -0.48, x1 = -0.02, y1 = -0.34 } },
  [13] = { { x0 =  0.32, y0 = -0.52, mx =  0.16, my = -0.36, x1 =  0.04, y1 = -0.22 } },
  [14] = { { x0 = -0.34, y0 = -0.46, mx = -0.16, my = -0.32, x1 = -0.02, y1 = -0.18 } },
  [15] = { { x0 =  0.28, y0 = -0.40, mx =  0.14, my = -0.26, x1 =  0.02, y1 = -0.14 } },
}

-- Asymmetric jagged ivory bone-crown thorns for Phase 1 tail (outer -> mid -> primary central spur)
M.P1_TAIL_THORNS = {
  { baseX = 2.0, baseY = -5.8, len = 16, w =  5.4, ang = -0.78, bend = -1.2, primary = false },
  { baseX = 2.0, baseY =  5.6, len = 15, w =  5.0, ang =  0.76, bend =  1.1, primary = false },
  { baseX = 5.5, baseY = -4.2, len = 23, w =  6.8, ang = -0.34, bend = -1.6, primary = false },
  { baseX = 5.5, baseY =  4.0, len = 20, w =  6.2, ang =  0.40, bend =  1.4, primary = false },
  { baseX = 4.5, baseY = -0.4, len = 37, w = 10.6, ang = -0.05, bend = -1.8, primary = true  },
}

-- Four fleshy clawed mandibular lobes for blind Phase 2 head (front/far pair drawn behind maw, rear/near pair on top)
M.P2_MANDIBLE_LOBES = {
  { side = -1, rear = false, openX = 36, openY = -26, closeX = 18, closeY = -14, openAng = -0.62, closeAng =  0.06, flareAng = -0.26, armLen = 22, w = 11.5, clawLen = 20, clawBend =  0.48, spurX = 0.50 },
  { side =  1, rear = false, openX = 36, openY =  26, closeX = 18, closeY =  14, openAng =  0.62, closeAng = -0.06, flareAng =  0.26, armLen = 22, w = 11.5, clawLen = 20, clawBend = -0.48, spurX = 0.50 },
  { side = -1, rear = true,  openX =  4, openY = -27, closeX =  3, closeY = -19, openAng = -1.04, closeAng =  0.14, flareAng = -0.32, armLen = 24, w = 14.5, clawLen = 25, clawBend =  0.56, spurX = 0.44 },
  { side =  1, rear = true,  openX =  4, openY =  27, closeX =  3, closeY =  19, openAng =  1.04, closeAng = -0.14, flareAng =  0.32, armLen = 24, w = 14.5, clawLen = 25, clawBend = -0.56, spurX = 0.44 },
}

-- Deterministic Ecdysis carapace shatter splinters (flung OUTWARD into air along full tail->head wave)
M.ECDISE_SHARDS = {
  { seg = 1,  side = -1, ang = -2.45, dist = 78, len = 18, w = 7.0, rot = -2.1, vy = -30 },
  { seg = 1,  side =  1, ang = -0.55, dist = 84, len = 16, w = 6.5, rot =  2.3, vy = -26 },
  { seg = 2,  side = -1, ang = -2.90, dist = 92, len = 22, w = 8.0, rot = -2.8, vy = -24 },
  { seg = 3,  side =  1, ang = -0.25, dist = 94, len = 21, w = 7.5, rot =  2.5, vy = -28 },
  { seg = 4,  side = -1, ang =  2.85, dist = 82, len = 19, w = 7.0, rot = -1.7, vy = -22 },
  { seg = 5,  side =  1, ang =  0.42, dist = 86, len = 17, w = 6.2, rot =  2.0, vy = -26 },
  { seg = 6,  side = -1, ang = -2.18, dist = 74, len = 15, w = 5.8, rot = -2.4, vy = -32 },
  { seg = 6,  side =  1, ang = -0.92, dist = 72, len = 15, w = 5.6, rot =  2.1, vy = -30 },
  { seg = 7,  side =  1, ang =  0.18, dist = 76, len = 16, w = 5.5, rot =  1.8, vy = -24 },
  { seg = 8,  side = -1, ang =  2.62, dist = 68, len = 14, w = 5.2, rot = -1.5, vy = -20 },
  { seg = 9,  side =  1, ang = -0.40, dist = 70, len = 15, w = 5.4, rot =  2.2, vy = -26 },
  { seg = 10, side = -1, ang = -2.75, dist = 62, len = 13, w = 4.8, rot = -2.0, vy = -22 },
  { seg = 11, side =  1, ang =  0.58, dist = 58, len = 12, w = 4.5, rot =  1.6, vy = -20 },
  { seg = 12, side =  1, ang = -1.10, dist = 60, len = 13, w = 4.8, rot =  1.9, vy = -28 },
  { seg = 13, side = -1, ang = -2.35, dist = 56, len = 12, w = 4.6, rot = -2.2, vy = -24 },
  { seg = 14, side =  1, ang = -0.68, dist = 52, len = 11, w = 4.4, rot =  1.7, vy = -18 },
}

-- Deterministic DEATH_COLLAPSE ballistic carapace/bone splinters (one per segment 1..16)
M.DEATH_SHARDS = {
  { seg = 1,  side = -1, ang = -2.52, dist = 84, len = 19, w = 7.4, rot = -2.6, vy = -32, isBone = false },
  { seg = 2,  side =  1, ang = -0.48, dist = 86, len = 18, w = 7.2, rot =  2.4, vy = -30, isBone = false },
  { seg = 3,  side = -1, ang = -2.86, dist = 78, len = 17, w = 6.6, rot = -2.2, vy = -28, isBone = true  },
  { seg = 4,  side =  1, ang = -0.22, dist = 82, len = 18, w = 7.0, rot =  2.7, vy = -29, isBone = false },
  { seg = 5,  side = -1, ang =  2.78, dist = 74, len = 16, w = 6.4, rot = -1.9, vy = -26, isBone = false },
  { seg = 6,  side =  1, ang =  0.38, dist = 76, len = 16, w = 6.2, rot =  2.1, vy = -27, isBone = true  },
  { seg = 7,  side = -1, ang = -2.14, dist = 72, len = 15, w = 6.0, rot = -2.5, vy = -31, isBone = false },
  { seg = 8,  side =  1, ang = -0.88, dist = 68, len = 15, w = 5.8, rot =  2.0, vy = -25, isBone = false },
  { seg = 9,  side = -1, ang =  2.54, dist = 66, len = 14, w = 5.6, rot = -1.8, vy = -24, isBone = true  },
  { seg = 10, side =  1, ang =  0.26, dist = 64, len = 14, w = 5.5, rot =  2.3, vy = -26, isBone = false },
  { seg = 11, side = -1, ang = -2.68, dist = 60, len = 13, w = 5.2, rot = -2.1, vy = -23, isBone = false },
  { seg = 12, side =  1, ang = -0.62, dist = 58, len = 13, w = 5.0, rot =  1.9, vy = -25, isBone = true  },
  { seg = 13, side = -1, ang =  2.92, dist = 54, len = 12, w = 4.9, rot = -1.7, vy = -22, isBone = false },
  { seg = 14, side =  1, ang =  0.54, dist = 52, len = 12, w = 4.8, rot =  2.0, vy = -21, isBone = false },
  { seg = 15, side = -1, ang = -2.28, dist = 48, len = 11, w = 4.6, rot = -2.4, vy = -22, isBone = true  },
  { seg = 16, side =  1, ang = -0.96, dist = 46, len = 11, w = 4.5, rot =  1.8, vy = -20, isBone = false },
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
  { x = -30, phase = 0.05, rate = 0.032, h = 24, drift = -12, sz = 3.2, dark = false },
  { x = -24, phase = 0.44, rate = 0.038, h = 28, drift =  -9, sz = 2.6, dark = true  },
  { x = -18, phase = 0.37, rate = 0.041, h = 32, drift =  -7, sz = 2.5, dark = true  },
  { x = -12, phase = 0.78, rate = 0.034, h = 36, drift =  -4, sz = 3.1, dark = false },
  { x =  -6, phase = 0.68, rate = 0.036, h = 38, drift =  -2, sz = 3.5, dark = false },
  { x =   0, phase = 0.90, rate = 0.046, h = 40, drift =  -1, sz = 2.4, dark = false },
  { x =   4, phase = 0.19, rate = 0.044, h = 34, drift =   4, sz = 2.7, dark = true  },
  { x =  10, phase = 0.61, rate = 0.037, h = 35, drift =   6, sz = 3.0, dark = false },
  { x =  15, phase = 0.52, rate = 0.033, h = 30, drift =   9, sz = 2.9, dark = false },
  { x =  21, phase = 0.81, rate = 0.039, h = 26, drift =  12, sz = 2.3, dark = true  },
  { x =  26, phase = 0.14, rate = 0.042, h = 22, drift =  14, sz = 2.6, dark = true  },
  { x =  30, phase = 0.27, rate = 0.035, h = 20, drift =  15, sz = 2.8, dark = false },
}

-- Deterministic sandstone clods leaping/rolling outward off subterranean dune prow & flanks (14 clods)
M.SUB_CLODS = {
  { fwd =  22, side = -1, spread = 54, h = 28, sz = 4.6, phase = 0.04, rate = 0.036, rot = -2.4, dark = false },
  { fwd =  18, side =  1, spread = 58, h = 32, sz = 5.2, phase = 0.31, rate = 0.034, rot =  2.1, dark = true  },
  { fwd =  10, side = -1, spread = 66, h = 22, sz = 3.8, phase = 0.62, rate = 0.040, rot = -1.9, dark = true  },
  { fwd =   6, side =  1, spread = 62, h = 26, sz = 4.2, phase = 0.17, rate = 0.038, rot =  2.8, dark = false },
  { fwd =  -6, side = -1, spread = 52, h = 18, sz = 4.8, phase = 0.48, rate = 0.032, rot = -2.2, dark = false },
  { fwd = -12, side =  1, spread = 56, h = 20, sz = 4.0, phase = 0.83, rate = 0.037, rot =  1.7, dark = true  },
  { fwd = -24, side = -1, spread = 48, h = 15, sz = 3.6, phase = 0.22, rate = 0.042, rot = -2.6, dark = true  },
  { fwd = -32, side =  1, spread = 50, h = 16, sz = 4.4, phase = 0.55, rate = 0.035, rot =  2.3, dark = false },
  { fwd = -46, side = -1, spread = 44, h = 14, sz = 3.4, phase = 0.76, rate = 0.039, rot = -1.8, dark = false },
  { fwd = -54, side =  1, spread = 42, h = 12, sz = 3.6, phase = 0.09, rate = 0.044, rot =  2.5, dark = true  },
  { fwd =  28, side =  1, spread = 38, h = 36, sz = 3.2, phase = 0.41, rate = 0.046, rot =  3.1, dark = false },
  { fwd =  26, side = -1, spread = 40, h = 34, sz = 3.4, phase = 0.69, rate = 0.043, rot = -2.9, dark = true  },
  { fwd = -68, side = -1, spread = 38, h = 11, sz = 3.0, phase = 0.27, rate = 0.036, rot = -1.5, dark = true  },
  { fwd = -78, side =  1, spread = 36, h = 10, sz = 3.2, phase = 0.91, rate = 0.033, rot =  1.9, dark = false },
}

-- Deterministic soft dust puffs kicked up around prow & flanks of subterranean dune wave (8 puffs)
M.SUB_DUST_PUFFS = {
  { fwd =  30, side =  0, lat =  0, rx = 34, ry = 18, lift = 10, phase = 0.05, rate = 0.030 },
  { fwd =  18, side = -1, lat = 26, rx = 28, ry = 15, lift = 12, phase = 0.28, rate = 0.032 },
  { fwd =  16, side =  1, lat = 26, rx = 28, ry = 15, lift = 11, phase = 0.54, rate = 0.029 },
  { fwd =   0, side = -1, lat = 36, rx = 32, ry = 16, lift =  9, phase = 0.78, rate = 0.027 },
  { fwd =  -2, side =  1, lat = 34, rx = 30, ry = 16, lift = 10, phase = 0.16, rate = 0.031 },
  { fwd = -30, side = -1, lat = 28, rx = 26, ry = 14, lift =  8, phase = 0.42, rate = 0.028 },
  { fwd = -34, side =  1, lat = 28, rx = 26, ry = 14, lift =  8, phase = 0.68, rate = 0.026 },
  { fwd = -62, side =  0, lat =  6, rx = 28, ry = 14, lift =  6, phase = 0.88, rate = 0.025 },
}

-- Deterministic radial sand-slump streaks (12 asymmetric grain-slide streaks converging into pit)
M.CRATER_SLUMP_STREAKS = {
  { a = 0.19, r0 = 0.72, r1 = 1.04, jit =  0.07, w = 1.8, phase = 0.12, lit = true  },
  { a = 0.58, r0 = 0.68, r1 = 1.08, jit = -0.06, w = 1.4, phase = 0.41, lit = false },
  { a = 1.04, r0 = 0.70, r1 = 1.02, jit =  0.08, w = 1.6, phase = 0.73, lit = false },
  { a = 1.49, r0 = 0.66, r1 = 1.10, jit = -0.05, w = 2.0, phase = 0.28, lit = false },
  { a = 2.06, r0 = 0.71, r1 = 1.06, jit =  0.06, w = 1.5, phase = 0.64, lit = false },
  { a = 2.61, r0 = 0.69, r1 = 1.09, jit = -0.07, w = 1.7, phase = 0.89, lit = true  },
  { a = 3.04, r0 = 0.73, r1 = 1.05, jit =  0.05, w = 1.5, phase = 0.19, lit = true  },
  { a = 3.55, r0 = 0.67, r1 = 1.07, jit = -0.08, w = 1.9, phase = 0.52, lit = true  },
  { a = 4.08, r0 = 0.70, r1 = 1.12, jit =  0.06, w = 1.6, phase = 0.84, lit = true  },
  { a = 4.62, r0 = 0.66, r1 = 1.05, jit = -0.06, w = 1.8, phase = 0.36, lit = false },
  { a = 5.21, r0 = 0.72, r1 = 1.09, jit =  0.07, w = 1.4, phase = 0.68, lit = false },
  { a = 5.83, r0 = 0.69, r1 = 1.04, jit = -0.05, w = 1.7, phase = 0.05, lit = true  },
}

-- Deterministic soft radial dust puffs (7 front/flank puffs hiding stencil seam + 3 rear)
M.CRATER_DUST_PUFFS = {
  { a = 0.14, rm = 0.94, lift = 5.0, rx = 24, ry = 13, phase = 0.06, rate = 0.032, front = true  },
  { a = 0.62, rm = 0.86, lift = 7.5, rx = 28, ry = 14, phase = 0.34, rate = 0.028, front = true  },
  { a = 1.16, rm = 0.78, lift = 6.0, rx = 26, ry = 13, phase = 0.62, rate = 0.036, front = true  },
  { a = 1.62, rm = 0.80, lift = 8.5, rx = 31, ry = 15, phase = 0.18, rate = 0.030, front = true  },
  { a = 2.08, rm = 0.84, lift = 6.5, rx = 25, ry = 13, phase = 0.80, rate = 0.034, front = true  },
  { a = 2.58, rm = 0.90, lift = 7.0, rx = 27, ry = 14, phase = 0.48, rate = 0.029, front = true  },
  { a = 2.98, rm = 0.96, lift = 5.5, rx = 22, ry = 12, phase = 0.92, rate = 0.038, front = true  },
  { a = 3.58, rm = 0.94, lift = 9.0, rx = 26, ry = 14, phase = 0.25, rate = 0.026, front = false },
  { a = 4.66, rm = 0.92, lift = 10.5, rx = 30, ry = 15, phase = 0.56, rate = 0.024, front = false },
  { a = 5.64, rm = 0.95, lift = 8.0, rx = 25, ry = 13, phase = 0.74, rate = 0.031, front = false },
}

-- Asymmetric organic sand mounds replacing uniform 9-trapezoid rim (5 back, 7 front)
M.CRATER_BERM_MOUNDS = {
  -- Back rim (PI..TAU)
  { a = 3.42, rm = 1.00, wf = 0.42, hf = 0.36, peakOff = -0.22, back = true  },
  { a = 3.96, rm = 1.03, wf = 0.50, hf = 0.46, peakOff =  0.14, back = true  },
  { a = 4.60, rm = 0.99, wf = 0.56, hf = 0.52, peakOff = -0.10, back = true  },
  { a = 5.26, rm = 1.02, wf = 0.48, hf = 0.44, peakOff =  0.20, back = true  },
  { a = 5.86, rm = 1.00, wf = 0.38, hf = 0.32, peakOff = -0.16, back = true  },
  -- Front rim (0..PI)
  { a = 0.22, rm = 1.02, wf = 0.36, hf = 0.30, peakOff =  0.18, back = false },
  { a = 0.66, rm = 1.04, wf = 0.46, hf = 0.40, peakOff = -0.14, back = false },
  { a = 1.12, rm = 1.01, wf = 0.52, hf = 0.46, peakOff =  0.12, back = false },
  { a = 1.54, rm = 1.03, wf = 0.58, hf = 0.50, peakOff = -0.20, back = false },
  { a = 1.98, rm = 1.00, wf = 0.50, hf = 0.42, peakOff =  0.22, back = false },
  { a = 2.46, rm = 1.03, wf = 0.44, hf = 0.38, peakOff = -0.12, back = false },
  { a = 2.90, rm = 1.01, wf = 0.34, hf = 0.28, peakOff = -0.24, back = false },
}

-- Irregular front lip skirt thickness multipliers (breaks geometric symmetry)
M.CRATER_LIP_THICK = {
  0.55, 0.92, 0.74, 1.15, 0.88, 1.18, 0.82, 1.04, 0.72, 0.50
}

-- Deterministic serrated front lip offsets (10 nodes X-ordered across crater width)
M.CRATER_LIP_JITTER = {
  0.00, 0.08, -0.06, 0.10, -0.04, 0.09, -0.05, 0.07, -0.04, 0.00
}

-- ============================================================================
-- 2. Palettes (High Contrast vs SANDWORM ochre sand low=[132,92,52] high=[178,134,78])
-- ============================================================================
M.PALS = {
  -- Phase 1: Leviatã Couraçado (warm ochre-gold armor, deep umber belly, crimson maw & tattered banners)
  p1 = {
    ink          = "#1c0f08",
    seam         = "#3b2110",
    crack        = "#2d180c",
    bellyDark    = "#2f180b",
    bellyMid     = "#4d2c15",
    bellyLit     = "#6d4323",
    lit          = "#e8c482",
    mid          = "#c5914b",
    shade        = "#9a6a35",
    ridge        = "#f7e0ad",
    trimLit      = "#f4cb66",
    studCore     = "#fff4c6",
    studGold     = "#e2ad42",
    studRim      = "#3b2110",
    collarLit    = "#efd29c",
    collarMid    = "#cfa061",
    collarShade  = "#9c6c39",
    collarSpec   = "#fbf0d4",
    neckDark     = "#4e2f18",
    neckMid      = "#754c2a",
    neckNotch    = "#d9b47c",
    neckSpike    = "#61381b",
    neckSpikeLit = "#8f5930",
    oralLipLit   = "#e8c78b",
    oralLipMid   = "#c99858",
    oralLipShade = "#8c5c2d",
    throatDeep   = "#170909",
    throatFold   = "#7a3134",
    throatLip    = "#a84f53",
    toothLit     = "#f6efd9",
    toothMid     = "#cbb794",
    toothShade   = "#826d52",
    spineLit     = "#f2ebd4",
    spineMid     = "#cbb997",
    spineShade   = "#857254",
    woodShaft    = "#4a2f1d",
    woodLit      = "#6e4930",
    ironDark     = "#5d6673",
    ironLit      = "#9aa5b1",
    bronze       = "#9c7438",
    bronzeHi     = "#dbb668",
    banner       = "#961e26",
    bannerLit    = "#ba2b34",
  },
  -- Phase 2: Apófis, a Serpente do Caos (obsidian-violet carapace, antique gold trim, neon emerald core, plum lobes)
  p2 = {
    ink           = "#0d0712",
    seam          = "#170d20",
    bodyBase      = "#2d1e38",
    bodyLit       = "#422d52",
    bodyRidge     = "#5a3f6e",
    bodyShade     = "#1e1326",
    bellyLit      = "#281a33",
    bellyMid      = "#1a1122",
    bellyDark     = "#110a17",
    trimLit       = "#f2bc41",
    trimMid       = "#d99b29",
    studCorner    = "#fff0b8",
    boneLit       = "#efe7d1",
    boneMid       = "#c4b496",
    boneShade     = "#7d6f5c",
    lobeLit       = "#663646",
    lobeMid       = "#4a2433",
    lobeShade     = "#2d121d",
    lobeVein      = "#87485c",
    emeraldDark   = "#12852a",
    emeraldMid    = "#2cd646",
    emeraldBright = "#44f05c",
    emeraldCore   = "#c8ffcb",
    throatDeep    = "#140608",
    throatFold    = "#6e222c",
    throatLip     = "#8f323b",
  },
  -- Exposed / Staggered vulnerability tint (amber-gold cracks)
  stagger = {
    ink       = "#0f0907",
    crack     = "#ffcf66",
    crackCore = "#fff8d6",
    star      = "#ffd66b",
  },
  -- Ossified / fossil collapse palette (DEATH_COLLAPSE)
  death = {
    ashFill   = "#7d6f62",
    boneWash  = "#dfd1b5",
    charInk   = "#140b08",
    sandVeil  = "#d9b578",
    sandLit   = "#f0d5a0",
    sandDark  = "#6e4724",
    ashDark   = "#221e21",
    ashMid    = "#564f4d",
    ashLit    = "#8d837d",
    emberHot  = "#ffd28a",
    emberMid  = "#ff8f38",
    emberDeep = "#b84319",
  },
  -- Arena-matched SANDWORM crater & seismic crest colors (with Phase 2 vitrified subpalette)
  sand = {
    pitDeep    = "#0a0503",
    pitMid     = "#251309",
    pitWall    = "#3f2312",
    lipLit     = "#e8c588",
    lipMid     = "#bd8d4f",
    lipShade   = "#6e4724",
    lipDark    = "#3d2311",
    crack      = "#241208",
    dustLit    = "#f0d5a0",
    p2LipLit   = "#8d7964",
    p2LipMid   = "#5b483d",
    p2LipShade = "#322325",
    p2LipDark  = "#191015",
    p2PitWall  = "#221626",
    p2Dust     = "#7b6c5e",
    p2Crack    = "#110914",
    shadowRgb  = { 40 / 255, 19 / 255, 12 / 255, 0.46 },
    crestAcid  = "#44f05c",
  },
}

-- Numeric RGBA arrays for zero-GC lerp between Phase 1 and Phase 2
M.COLS = {
  p1Flesh        = { 0x4d / 255, 0x2c / 255, 0x15 / 255, 1 },
  p2Flesh        = { 0x1a / 255, 0x11 / 255, 0x22 / 255, 1 },
  p1SandLipLit   = { 0xe8 / 255, 0xc5 / 255, 0x88 / 255, 1 },
  p1SandLipMid   = { 0xbd / 255, 0x8d / 255, 0x4f / 255, 1 },
  p1SandLipShade = { 0x6e / 255, 0x47 / 255, 0x24 / 255, 1 },
  p1SandLipDark  = { 0x3d / 255, 0x23 / 255, 0x11 / 255, 1 },
  p1SandPitWall  = { 0x3f / 255, 0x23 / 255, 0x12 / 255, 1 },
  p1SandDust     = { 0xf0 / 255, 0xd5 / 255, 0xa0 / 255, 1 },
  p1SandCrack    = { 0x24 / 255, 0x12 / 255, 0x08 / 255, 1 },
  p2SandLipLit   = { 0x8d / 255, 0x79 / 255, 0x64 / 255, 1 },
  p2SandLipMid   = { 0x5b / 255, 0x48 / 255, 0x3d / 255, 1 },
  p2SandLipShade = { 0x32 / 255, 0x23 / 255, 0x25 / 255, 1 },
  p2SandLipDark  = { 0x19 / 255, 0x10 / 255, 0x15 / 255, 1 },
  p2SandPitWall  = { 0x22 / 255, 0x16 / 255, 0x26 / 255, 1 },
  p2SandDust     = { 0x7b / 255, 0x6c / 255, 0x5e / 255, 1 },
  p2SandCrack    = { 0x11 / 255, 0x09 / 255, 0x14 / 255, 1 },
  stormRibbonSandLit = { 0xf0 / 255, 0xd5 / 255, 0xa0 / 255, 1 },
  stormRibbonSandMid = { 0xc8 / 255, 0x94 / 255, 0x52 / 255, 1 },
  stormRibbonAshLit  = { 0x9a / 255, 0x90 / 255, 0x8a / 255, 1 },
  stormRibbonAshMid  = { 0x54 / 255, 0x4c / 255, 0x4d / 255, 1 },
  stormPebbleSand    = { 0x6e / 255, 0x47 / 255, 0x24 / 255, 1 },
  stormPebbleAsh     = { 0x2a / 255, 0x24 / 255, 0x28 / 255, 1 },
  boltOuterP1        = { 1.00, 0.81, 0.40, 1 },
  boltCoreP1         = { 1.00, 0.96, 0.82, 1 },
  boltOuterP2        = { 0.27, 0.94, 0.36, 1 },
  boltCoreP2         = { 0.82, 1.00, 0.86, 1 },
  boltOuterAsh       = { 1.00, 0.62, 0.24, 1 },
  boltCoreAsh        = { 1.00, 0.91, 0.74, 1 },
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
    { 0.00, "#120607" },
    { 0.48, "#381214" },
    { 0.80, "#7a3134" },
    { 1.00, "#a84f53" },
  })),
  p2Throat = makeRadDesc(vg.compileStops({
    { 0.00, "#100507" },
    { 0.50, "#3d1118" },
    { 0.82, "#6e222c" },
    { 1.00, "#8f323b" },
  })),
  emeraldCore = makeRadDesc(vg.compileStops({
    { 0.00, "#c8ffcb" },
    { 0.34, "#44f05c" },
    { 0.72, "#18a836" },
    { 1.00, "rgba(18, 133, 42, 0)" },
  })),
  craterPit = makeRadDesc(vg.compileStops({
    { 0.00, "#070302" },
    { 0.42, "#160a05" },
    { 0.76, "#381e0e" },
    { 0.94, "#5f391b" },
    { 1.00, "#7a4c25" },
  })),
  craterPitP2 = makeRadDesc(vg.compileStops({
    { 0.00, "#060306" },
    { 0.42, "#120a16" },
    { 0.76, "#261824" },
    { 0.94, "#3e2b2f" },
    { 1.00, "#543e3b" },
  })),
  craterSlumpF1 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(42, 22, 10, 0.56)" },
    { 0.42, "rgba(86, 52, 24, 0.36)" },
    { 0.74, "rgba(136, 92, 46, 0.16)" },
    { 1.00, "rgba(154, 108, 56, 0)" },
  })),
  craterSlumpF2 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(22, 12, 20, 0.62)" },
    { 0.42, "rgba(48, 33, 36, 0.42)" },
    { 0.74, "rgba(84, 66, 58, 0.18)" },
    { 1.00, "rgba(91, 72, 61, 0)" },
  })),
  craterDustPlumeF1 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(236, 204, 146, 0.56)" },
    { 0.46, "rgba(198, 152, 92, 0.30)" },
    { 0.78, "rgba(162, 114, 62, 0.10)" },
    { 1.00, "rgba(154, 108, 56, 0)" },
  })),
  craterDustPlumeF2 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(134, 116, 102, 0.52)" },
    { 0.46, "rgba(88, 72, 66, 0.28)" },
    { 0.78, "rgba(54, 40, 44, 0.10)" },
    { 1.00, "rgba(40, 28, 34, 0)" },
  })),
  craterApron = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(96, 62, 30, 0.50)" },
    { 0.62, "rgba(176, 128, 68, 0.24)" },
    { 1.00, "rgba(176, 128, 68, 0)" },
  })),
  duneWaveShadeF1 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(38, 20, 8, 0.68)" },
    { 0.48, "rgba(74, 42, 18, 0.42)" },
    { 0.80, "rgba(118, 76, 36, 0.14)" },
    { 1.00, "rgba(154, 108, 56, 0)" },
  })),
  duneWaveShadeF2 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(16, 8, 18, 0.74)" },
    { 0.48, "rgba(42, 28, 34, 0.46)" },
    { 0.80, "rgba(72, 56, 52, 0.16)" },
    { 1.00, "rgba(91, 72, 61, 0)" },
  })),
  duneWaveLitF1 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(242, 210, 146, 0.96)" },
    { 0.44, "rgba(196, 142, 74, 0.86)" },
    { 0.76, "rgba(138, 90, 42, 0.36)" },
    { 1.00, "rgba(154, 108, 56, 0)" },
  })),
  duneWaveLitF2 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(158, 138, 114, 0.94)" },
    { 0.44, "rgba(102, 80, 70, 0.82)" },
    { 0.76, "rgba(52, 36, 42, 0.36)" },
    { 1.00, "rgba(44, 30, 36, 0)" },
  })),
  trenchBed = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(38, 20, 10, 0.52)" },
    { 0.64, "rgba(72, 42, 20, 0.24)" },
    { 1.00, "rgba(110, 71, 36, 0)" },
  })),
  duneDustCloudF1 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(240, 210, 152, 0.52)" },
    { 0.48, "rgba(202, 156, 94, 0.26)" },
    { 0.80, "rgba(164, 118, 64, 0.08)" },
    { 1.00, "rgba(154, 108, 56, 0)" },
  })),
  duneDustCloudF2 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(140, 122, 108, 0.48)" },
    { 0.48, "rgba(92, 76, 70, 0.24)" },
    { 0.80, "rgba(54, 40, 44, 0.08)" },
    { 1.00, "rgba(40, 28, 34, 0)" },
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
  sandBurialVeil = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(218, 182, 122, 0.44)" },
    { 0.48, "rgba(189, 141, 79, 0.24)" },
    { 0.80, "rgba(154, 108, 56, 0.08)" },
    { 1.00, "rgba(154, 108, 56, 0)" },
  })),
  ashCleftBed = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(18, 14, 18, 0.78)" },
    { 0.42, "rgba(44, 36, 38, 0.52)" },
    { 0.74, "rgba(74, 60, 56, 0.20)" },
    { 1.00, "rgba(74, 60, 56, 0)" },
  })),
  ashEmberGlow = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 210, 138, 0.48)" },
    { 0.36, "rgba(255, 143, 56, 0.26)" },
    { 0.72, "rgba(184, 67, 25, 0.10)" },
    { 1.00, "rgba(184, 67, 25, 0)" },
  })),
  sandRibbonPuff = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(232, 197, 136, 0.44)" },
    { 0.50, "rgba(189, 141, 79, 0.22)" },
    { 1.00, "rgba(154, 108, 56, 0)" },
  })),
  stormHazeSand = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(164, 118, 62, 0.56)" },
    { 0.36, "rgba(142, 98, 48, 0.84)" },
    { 0.72, "rgba(88, 54, 24, 0.94)" },
    { 1.00, "rgba(46, 26, 12, 0.97)" },
  })),
  stormHazeAsh = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(54, 48, 50, 0.54)" },
    { 0.36, "rgba(40, 35, 38, 0.82)" },
    { 0.72, "rgba(24, 20, 24, 0.94)" },
    { 1.00, "rgba(14, 11, 15, 0.98)" },
  })),
  stormCloudSand = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(206, 156, 90, 0.88)" },
    { 0.46, "rgba(154, 106, 52, 0.66)" },
    { 0.78, "rgba(96, 62, 28, 0.26)" },
    { 1.00, "rgba(96, 62, 28, 0)" },
  })),
  stormCloudAsh = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(68, 60, 62, 0.90)" },
    { 0.46, "rgba(44, 38, 42, 0.68)" },
    { 0.78, "rgba(26, 22, 26, 0.28)" },
    { 1.00, "rgba(26, 22, 26, 0)" },
  })),
  stormLightningF1 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 242, 198, 0.64)" },
    { 0.40, "rgba(255, 194, 92, 0.30)" },
    { 1.00, "rgba(232, 148, 48, 0)" },
  })),
  stormLightningF2 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(210, 255, 218, 0.64)" },
    { 0.40, "rgba(68, 240, 92, 0.30)" },
    { 1.00, "rgba(18, 133, 42, 0)" },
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

function M.getAltPersp(s)
  local z = (s and s.z) or 0
  return (z > 0) and (1.0 + z * 0.0018) or 1.0
end

function M.getSegDeath(dp, i)
  if dp <= 0.25 then return 0 end
  local segStart = 0.25 + ((i - 1) / M.SEG_COUNT) * 0.21
  return clamp01((dp - segStart) / 0.14)
end

-- Directional sand pulverization per segment; skull (i == 1) yields last
function M.getSegPulverize(dp, i)
  if dp <= 0.34 then return 0 end
  if i == 1 then
    return clamp01((dp - 0.48) / 0.16)
  end
  local segStart = 0.34 + ((i - 2) / (M.SEG_COUNT - 2)) * 0.14
  return clamp01((dp - segStart) / 0.14)
end

function M.getDeathBodyAlpha(dp)
  if dp <= 0.48 then return 1.0 end
  if dp >= 0.66 then return 0.0 end
  return 1.0 - smoothstep((dp - 0.48) / 0.18)
end

function M.getDeathAgonyGlow(dp, i)
  if dp <= 0.01 or dp >= 0.68 then return 0 end
  if dp <= 0.24 then
    -- Act 1: tail -> throat reflux wave synced with discharges (14 -> 10 -> 5 -> 1)
    local b1 = dp / 0.24
    local revU = (M.SEG_COUNT - i) / (M.SEG_COUNT - 1)
    return clamp01((b1 * 1.45 - revU * 0.80) / 0.42)
  end
  local sd = M.getSegDeath(dp, i)
  if sd <= 0.01 then return 0.78 * (1.0 - clamp01((dp - 0.24) / 0.14)) end
  if sd < 0.88 then return sin((sd / 0.88) * PI) end
  return 0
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

local function drawVeinStroke(w, intensity, isBright, darkCol, midCol, brightCol, coreCol)
  local inten = clamp01(intensity or 1.0)
  if inten <= 0.02 then return end
  vg.setStrokeColor(darkCol, 0.72 * inten)
  vg.setLineWidth(w + 1.8)
  vg.stroke()

  vg.setStrokeColor(isBright and brightCol or midCol, 0.94 * inten)
  vg.setLineWidth(w)
  vg.stroke()

  if inten > 0.35 then
    vg.setStrokeColor(coreCol, 0.88 * inten)
    vg.setLineWidth(max(0.7, w * 0.42))
    vg.stroke()
  end
end

function M.drawEmeraldVeinStroke(w, intensity, isBright)
  local p2 = M.PALS.p2
  drawVeinStroke(w, intensity, isBright, p2.emeraldDark, p2.emeraldMid, p2.emeraldBright, p2.emeraldCore)
end

-- ============================================================================
-- 5. Pre-allocated Scratch Buffers (Zero per-frame allocations)
-- ============================================================================
M.POLY = {
  QUAD  = { 0, 0, 0, 0, 0, 0, 0, 0 },
  PENT  = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  TRI   = { 0, 0, 0, 0, 0, 0 },
  PTS16 = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  LIP_X = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  LIP_Y = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  TMP_C = { 0, 0, 0, 1 },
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
  segs    = makeSegTable(M.SEG_COUNT),
  spineCX = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  spineCY = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  craters = {
    { x = 0, y = 0, rx = 64, ry = 28, pocketBot = 160, pitRx = 0, pitRy = 0, slumpRx = 0, slumpRy = 0, burstEnergy = 0, collapseVel = 0, open = 0, morph = 0, lipX = {0,0,0,0,0,0,0,0,0,0}, lipY = {0,0,0,0,0,0,0,0,0,0} },
    { x = 0, y = 0, rx = 64, ry = 28, pocketBot = 160, pitRx = 0, pitRy = 0, slumpRx = 0, slumpRy = 0, burstEnergy = 0, collapseVel = 0, open = 0, morph = 0, lipX = {0,0,0,0,0,0,0,0,0,0}, lipY = {0,0,0,0,0,0,0,0,0,0} },
  },
  sandCols = {
    lipLit   = { 0, 0, 0, 1 },
    lipMid   = { 0, 0, 0, 1 },
    lipShade = { 0, 0, 0, 1 },
    lipDark  = { 0, 0, 0, 1 },
    pitWall  = { 0, 0, 0, 1 },
    dust     = { 0, 0, 0, 1 },
    crack    = { 0, 0, 0, 1 },
  },
}

return M
