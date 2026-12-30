-- Boss 5: Apófis, o Devorador das Dunas — World-Space 4-Act Death Renderer (Phase 2)
-- Zero-GC module, strictly convex geometry (tri=0), wind-aligned with SANDWORM (-0.22 rad).
-- Handles:
--   drawWorldBack : creeping sand tongues, impact trough, anatomical fossil ribs, burial veil & glowing ash cleft
--   drawWorldFront: tail->throat agony arcs & chips, skull impact plumes/chunks, directional sand pulverization
--                   ribbons (skull yields last with breath jet), and rising ash/ember motes.

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local mats = require("src.render.bosses.apophisMaterials")
local theme = require("src.ui.theme")

local M = {}

local sin = math.sin
local cos = math.cos
local abs = math.abs
local max = math.max
local min = math.min
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

local SEG_COUNT = mats.SEG_COUNT
local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSTAG = mats.PALS.stagger
local PDEATH = mats.PALS.death
local PSAND = mats.PALS.sand
local GRADS = mats.GRADS

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local getSegDeath = mats.getSegDeath
local getSegPulverize = mats.getSegPulverize
local getDeathAgonyGlow = mats.getDeathAgonyGlow

-- Shared SANDWORM diagonal wind vector (blowing up-right)
local WIND_ANG = -0.22
local WX = cos(WIND_ANG)
local WY = sin(WIND_ANG)
local WNX = -WY
local WNY = WX

-- Pre-allocated strictly convex scratch buffers (zero GC per frame)
local QUAD = { 0, 0, 0, 0, 0, 0, 0, 0 }
local PENT = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local TRI  = { 0, 0, 0, 0, 0, 0 }

-- 10 ground-skimming sand tongues accelerating across the arena in Acts 1-2
local GROUND_SAND_TONGUES = {
  { ox = -260, oy = -105, len = 135, w = 14, phase = 0.04, speed = 0.017 },
  { ox = -190, oy =  -62, len = 165, w = 18, phase = 0.31, speed = 0.021 },
  { ox = -230, oy =  -18, len = 148, w = 16, phase = 0.58, speed = 0.019 },
  { ox = -150, oy =   26, len = 182, w = 20, phase = 0.14, speed = 0.023 },
  { ox = -210, oy =   74, len = 140, w = 15, phase = 0.72, speed = 0.018 },
  { ox =  -80, oy =  116, len = 155, w = 17, phase = 0.42, speed = 0.020 },
  { ox =  -40, oy =  -92, len = 172, w = 19, phase = 0.85, speed = 0.022 },
  { ox =   40, oy =  -44, len = 150, w = 16, phase = 0.22, speed = 0.019 },
  { ox =   15, oy =   52, len = 160, w = 18, phase = 0.65, speed = 0.021 },
  { ox = -110, oy =   -6, len = 190, w = 22, phase = 0.49, speed = 0.024 },
}

-- 12 chitin/crystal chips flung outward during the 4 tail->throat discharges (segs 14, 10, 5, 1)
local AGONY_CHIPS = {
  { seg = 14, t0 = 0.041, ang = -2.35, dist = 42, sz = 5.6, rot = -2.8, isCrystal = false },
  { seg = 14, t0 = 0.041, ang = -0.82, dist = 38, sz = 4.8, rot =  2.4, isCrystal = true  },
  { seg = 14, t0 = 0.041, ang =  2.55, dist = 34, sz = 5.0, rot = -2.1, isCrystal = false },
  { seg = 10, t0 = 0.087, ang = -2.62, dist = 48, sz = 6.2, rot = -3.1, isCrystal = true  },
  { seg = 10, t0 = 0.087, ang = -0.58, dist = 44, sz = 5.8, rot =  2.6, isCrystal = false },
  { seg = 10, t0 = 0.087, ang =  0.42, dist = 38, sz = 5.2, rot =  2.2, isCrystal = false },
  { seg =  5, t0 = 0.133, ang = -2.42, dist = 58, sz = 7.0, rot = -3.2, isCrystal = false },
  { seg =  5, t0 = 0.133, ang = -0.95, dist = 54, sz = 6.4, rot =  2.9, isCrystal = true  },
  { seg =  5, t0 = 0.133, ang =  2.72, dist = 46, sz = 6.0, rot = -2.4, isCrystal = false },
  { seg =  1, t0 = 0.179, ang = -2.15, dist = 68, sz = 7.8, rot = -3.5, isCrystal = true  },
  { seg =  1, t0 = 0.179, ang = -1.08, dist = 64, sz = 7.2, rot =  3.1, isCrystal = false },
  { seg =  1, t0 = 0.179, ang =  0.18, dist = 56, sz = 6.6, rot =  2.7, isCrystal = true  },
}

-- 8 radial dust plumes bursting around skull slam impact (dp = 0.25..0.46)
local IMPACT_PLUMES = {
  { ang =  0.08, r0 = 18, r1 =  96, rx = 38, ry = 18, lift = 14, delay = 0.00 },
  { ang =  0.76, r0 = 16, r1 =  82, rx = 34, ry = 16, lift = 10, delay = 0.02 },
  { ang =  1.52, r0 = 14, r1 =  66, rx = 42, ry = 18, lift =  8, delay = 0.01 },
  { ang =  2.36, r0 = 18, r1 =  86, rx = 36, ry = 17, lift = 11, delay = 0.03 },
  { ang =  3.04, r0 = 20, r1 = 104, rx = 40, ry = 19, lift = 14, delay = 0.00 },
  { ang = -2.42, r0 = 18, r1 =  92, rx = 34, ry = 16, lift = 18, delay = 0.02 },
  { ang = -1.56, r0 = 16, r1 =  78, rx = 38, ry = 17, lift = 22, delay = 0.01 },
  { ang = -0.72, r0 = 18, r1 =  90, rx = 36, ry = 17, lift = 17, delay = 0.03 },
}

-- 10 beveled sandstone chunks leaping parabolically from skull slam (dp = 0.25..0.45)
local IMPACT_CHUNKS = {
  { ang = -2.74, dist =  92, h = 42, w = 11.5, ht = 6.2, rot = -2.4, dark = false },
  { ang = -2.28, dist =  76, h = 58, w = 10.0, ht = 5.6, rot = -1.8, dark = true  },
  { ang = -1.86, dist =  58, h = 66, w =  8.8, ht = 5.0, rot =  2.3, dark = false },
  { ang = -1.24, dist =  62, h = 64, w =  9.4, ht = 5.2, rot = -2.1, dark = true  },
  { ang = -0.76, dist =  84, h = 52, w = 11.0, ht = 6.0, rot =  2.6, dark = false },
  { ang = -0.32, dist = 106, h = 38, w =  9.6, ht = 5.4, rot =  1.9, dark = true  },
  { ang =  2.76, dist =  86, h = 32, w =  8.4, ht = 4.8, rot = -2.2, dark = true  },
  { ang =  0.44, dist =  82, h = 34, w =  8.2, ht = 4.6, rot =  2.0, dark = false },
  { ang =  2.24, dist =  64, h = 28, w =  7.4, ht = 4.4, rot = -1.6, dark = false },
  { ang =  0.96, dist =  68, h = 26, w =  7.8, ht = 4.5, rot =  2.5, dark = true  },
}

-- 3 wind-swept sand ribbon offsets per segment (zero GC)
local PULV_RIBBONS = {
  { lat = -0.48, len = 62, w = 7.2, wavePhase = 0.2, rate = 1.00 },
  { lat =  0.04, len = 84, w = 9.8, wavePhase = 1.9, rate = 1.24 },
  { lat =  0.52, len = 56, w = 6.6, wavePhase = 3.6, rate = 0.92 },
}

-- 10 final dust/spark jets exhaled by the skull before yielding (dp = 0.45..0.68)
local SKULL_LAST_BREATH = {
  { lat = -16, dist =  92, len = 22, sz = 3.6, delay = 0.00, isSpark = true  },
  { lat =  -8, dist = 128, len = 28, sz = 4.2, delay = 0.02, isSpark = false },
  { lat =   0, dist = 148, len = 34, sz = 4.6, delay = 0.01, isSpark = true  },
  { lat =   9, dist = 122, len = 26, sz = 4.0, delay = 0.04, isSpark = false },
  { lat =  18, dist =  88, len = 20, sz = 3.4, delay = 0.06, isSpark = true  },
  { lat = -22, dist =  78, len = 18, sz = 3.0, delay = 0.09, isSpark = false },
  { lat =  -4, dist = 160, len = 30, sz = 3.2, delay = 0.08, isSpark = true  },
  { lat =  12, dist = 136, len = 24, sz = 3.4, delay = 0.11, isSpark = true  },
  { lat =  -14, dist = 110, len = 22, sz = 2.8, delay = 0.14, isSpark = false },
  { lat =  24, dist =  72, len = 16, sz = 2.6, delay = 0.15, isSpark = false },
}

-- 6 irregular tapered radial cracks tucked organically inside the scorched ash basin
local ASH_CRACKS = {
  { a = 0.24, r0 = 6, mx = 20, my =  3.5, r1 = 38, fx = 30, fy = -6.5, lw = 2.0 },
  { a = 1.28, r0 = 5, mx = 16, my = -3.8, r1 = 32, fx = 24, fy =  5.2, lw = 1.7 },
  { a = 2.18, r0 = 6, mx = 19, my =  4.0, r1 = 36, fx = 28, fy = -5.8, lw = 1.8 },
  { a = 3.24, r0 = 6, mx = 22, my = -3.2, r1 = 42, fx = 32, fy =  6.2, lw = 2.1 },
  { a = 4.32, r0 = 5, mx = 17, my =  3.4, r1 = 33, fx = 25, fy = -4.8, lw = 1.7 },
  { a = 5.38, r0 = 6, mx = 19, my = -4.2, r1 = 36, fx = 28, fy =  5.6, lw = 1.8 },
}

-- 8 dark volcanic char/obsidian rubble shards framing the sunken ash crater lip
local ASH_CRATER_RUBBLE = {
  { a = 0.48, r = 34, sz = 4.8, rot =  0.4 },
  { a = 1.12, r = 30, sz = 3.8, rot = -0.6 },
  { a = 1.82, r = 38, sz = 5.2, rot =  0.9 },
  { a = 2.58, r = 42, sz = 4.4, rot = -0.3 },
  { a = 3.44, r = 36, sz = 4.6, rot =  0.7 },
  { a = 4.02, r = 28, sz = 3.6, rot = -0.8 },
  { a = 4.86, r = 32, sz = 4.2, rot =  0.5 },
  { a = 5.74, r = 40, sz = 5.0, rot = -0.5 },
}

-- 14 glowing embers & ash flakes rising gently from the skull cleft (dp = 0.54..1.00)
local ASH_CLEFT_EMBERS = {
  { ox = -26, oy =   4, h = 54, sz = 2.2, phase = 0.06, rate = 0.013, isAsh = false },
  { ox = -14, oy =  -6, h = 72, sz = 1.9, phase = 0.28, rate = 0.011, isAsh = true  },
  { ox =  -4, oy =   8, h = 84, sz = 2.5, phase = 0.51, rate = 0.014, isAsh = false },
  { ox =   8, oy =  -4, h = 68, sz = 2.1, phase = 0.74, rate = 0.012, isAsh = false },
  { ox =  22, oy =   5, h = 58, sz = 2.4, phase = 0.16, rate = 0.010, isAsh = true  },
  { ox =  30, oy =  -3, h = 48, sz = 1.8, phase = 0.89, rate = 0.015, isAsh = false },
  { ox = -32, oy =  -2, h = 44, sz = 2.0, phase = 0.41, rate = 0.012, isAsh = true  },
  { ox =  -9, oy =  12, h = 62, sz = 1.7, phase = 0.63, rate = 0.013, isAsh = false },
  { ox =  15, oy =  10, h = 76, sz = 2.3, phase = 0.09, rate = 0.011, isAsh = false },
  { ox =   2, oy = -10, h = 90, sz = 2.0, phase = 0.36, rate = 0.014, isAsh = true  },
  { ox = -19, oy =   9, h = 56, sz = 1.6, phase = 0.81, rate = 0.012, isAsh = false },
  { ox =  25, oy = -11, h = 64, sz = 1.9, phase = 0.55, rate = 0.013, isAsh = true  },
  { ox = -38, oy =   7, h = 40, sz = 1.8, phase = 0.21, rate = 0.011, isAsh = false },
  { ox =  11, oy =   2, h = 78, sz = 2.6, phase = 0.68, rate = 0.010, isAsh = false },
}

local function fillConvexQuad(x1, y1, x2, y2, x3, y3, x4, y4)
  local c1 = (x2 - x1) * (y3 - y2) - (y2 - y1) * (x3 - x2)
  local c2 = (x3 - x2) * (y4 - y3) - (y3 - y2) * (x4 - x3)
  local c3 = (x4 - x3) * (y1 - y4) - (y4 - y3) * (x1 - x4)
  local c4 = (x1 - x4) * (y2 - y1) - (y1 - y4) * (x2 - x1)
  if (c1 > 1e-2 and c2 > 1e-2 and c3 > 1e-2 and c4 > 1e-2)
    or (c1 < -1e-2 and c2 < -1e-2 and c3 < -1e-2 and c4 < -1e-2) then
    QUAD[1], QUAD[2] = x1, y1
    QUAD[3], QUAD[4] = x2, y2
    QUAD[5], QUAD[6] = x3, y3
    QUAD[7], QUAD[8] = x4, y4
    tracePolyN(QUAD, 8)
    vg.fill()
  else
    local a1 = (x2 - x1) * (y3 - y1) - (y2 - y1) * (x3 - x1)
    if abs(a1) > 1e-2 then
      TRI[1], TRI[2] = x1, y1
      TRI[3], TRI[4] = x2, y2
      TRI[5], TRI[6] = x3, y3
      tracePolyN(TRI, 6)
      vg.fill()
    end
    local a2 = (x3 - x1) * (y4 - y1) - (y3 - y1) * (x4 - x1)
    if abs(a2) > 1e-2 then
      TRI[1], TRI[2] = x1, y1
      TRI[3], TRI[4] = x3, y3
      TRI[5], TRI[6] = x4, y4
      tracePolyN(TRI, 6)
      vg.fill()
    end
  end
end

-- Creeping organic ground sand tongues accelerating along SANDWORM wind vector (Acts 1-2)
local function drawGroundSandTongues(segs, dp, fc, detail)
  if dp <= 0.01 or dp >= 0.54 then return end
  local intensity = smoothstep(clamp01(dp / 0.28))
  if dp > 0.42 then
    intensity = intensity * (1.0 - smoothstep(clamp01((dp - 0.42) / 0.12)))
  end
  if intensity <= 0.02 then return end

  local cx = (segs and segs[5] and segs[5].x) or (segs and segs[1] and segs[1].x) or 0
  local cy = (segs and segs[5] and segs[5].y) or (segs and segs[1] and segs[1].y) or 0
  local step = detail and 1 or 2
  local speedBoost = 0.65 + 1.85 * clamp01(dp / 0.42)
  local ellSegs = detail and 14 or 8

  for i = 1, #GROUND_SAND_TONGUES, step do
    local t = GROUND_SAND_TONGUES[i]
    local age = (fc * t.speed * speedBoost + t.phase) % 1
    local env = sin(age * PI) * intensity
    if env > 0.04 then
      local travel = (age - 0.5) * 320
      local bx = cx + t.ox + WX * travel
      local by = cy + t.oy + WY * travel + sin(age * TAU + i) * 7
      local halfL = t.len * 0.5 * (0.80 + 0.34 * intensity)
      local wMid = t.w * (0.76 + 0.32 * intensity)
      local sway = sin(fc * 0.09 + i * 1.7) * 5.0

      -- Layered soft radial sand clouds (zero sharp polygon diamond edges)
      vg.push()
      vg.mulAlpha(env * 0.52)
      vg.setFillGradient(setRad(GRADS.sandRibbonPuff, bx, by, 4, bx, by, halfL * 0.92))
      vg.fillEllipse(bx, by, halfL * 0.88, wMid * 1.05, WIND_ANG, ellSegs)
      vg.setFillGradient(setRad(GRADS.sandBurialVeil, bx - WX * halfL * 0.28, by - WY * halfL * 0.28, 2, bx - WX * halfL * 0.28, by - WY * halfL * 0.28, halfL * 0.56))
      vg.fillEllipse(bx - WX * halfL * 0.28, by - WY * halfL * 0.28, halfL * 0.52, wMid * 0.68, WIND_ANG, ellSegs)
      vg.setFillGradient(nil)
      vg.pop()

      -- Thin sinuous wind-skimming sand wisps
      vg.setStrokeColor(PDEATH.sandLit, 0.22 * env)
      vg.setLineWidth(1.8)
      vg.beginPath()
      vg.moveTo(bx - WX * halfL * 0.78 + WNX * sway * 0.4, by - WY * halfL * 0.78 + WNY * sway * 0.4)
      vg.lineTo(bx - WX * halfL * 0.18 - WNX * sway * 0.3, by - WY * halfL * 0.18 - WNY * sway * 0.3)
      vg.lineTo(bx + WX * halfL * 0.42 + WNX * sway * 0.5, by + WY * halfL * 0.42 + WNY * sway * 0.5)
      vg.lineTo(bx + WX * halfL * 0.84, by + WY * halfL * 0.84)
      vg.stroke()

      if detail then
        vg.setStrokeColor(PDEATH.sandVeil, 0.16 * env)
        vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(bx - WX * halfL * 0.62 - WNX * wMid * 0.38, by - WY * halfL * 0.62 - WNY * wMid * 0.38)
        vg.lineTo(bx + WX * halfL * 0.10 - WNX * (wMid * 0.22 - sway * 0.4), by + WY * halfL * 0.10 - WNY * (wMid * 0.22 - sway * 0.4))
        vg.lineTo(bx + WX * halfL * 0.70 - WNX * wMid * 0.12, by + WY * halfL * 0.70 - WNY * wMid * 0.12)
        vg.stroke()
      end
    end
  end
end

-- Two-quad curved tapered fossil rib (100% convex, bone wash + umber shade + crisp char ink)
local function drawCurvedRib(bx, by, nx, ny, tx, ty, side, ribLen, ribW, boneCol, shadeCol, alpha)
  local sx = nx * side
  local sy = ny * side
  -- Flatten Y slightly for 2.5D top-down perspective
  local syF = sy * 0.52
  local mx = bx + sx * (ribLen * 0.54) - tx * (ribLen * 0.14)
  local my = by + syF * (ribLen * 0.54) - ty * (ribLen * 0.08)
  local ex = bx + sx * (ribLen * 0.92) - tx * (ribLen * 0.36)
  local ey = by + syF * (ribLen * 0.92) - ty * (ribLen * 0.20)
  local hw0 = ribW * 0.52
  local hw1 = ribW * 0.34
  local hw2 = ribW * 0.10

  vg.setFillColor(boneCol, alpha)
  fillConvexQuad(
    bx + tx * hw0, by + ty * hw0 * 0.55,
    mx + tx * hw1, my + ty * hw1 * 0.55,
    mx - tx * hw1, my - ty * hw1 * 0.55,
    bx - tx * hw0, by - ty * hw0 * 0.55
  )
  fillConvexQuad(
    mx + tx * hw1, my + ty * hw1 * 0.55,
    ex + tx * hw2, ey + ty * hw2 * 0.55,
    ex - tx * hw2, ey - ty * hw2 * 0.55,
    mx - tx * hw1, my - ty * hw1 * 0.55
  )

  -- Umber lower shadow edge
  vg.setStrokeColor(shadeCol, alpha * 0.85)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(bx - tx * hw0, by - ty * hw0 * 0.55 + 1.0)
  vg.lineTo(mx - tx * hw1, my - ty * hw1 * 0.55 + 1.0)
  vg.lineTo(ex, ey + 1.0)
  vg.stroke()

  -- Crisp ink outer curve
  vg.setStrokeColor(PDEATH.charInk, alpha * 0.66)
  vg.setLineWidth(1.25)
  vg.beginPath()
  vg.moveTo(bx + tx * hw0, by + ty * hw0 * 0.55)
  vg.lineTo(mx + tx * hw1, my + ty * hw1 * 0.55)
  vg.lineTo(ex, ey)
  vg.stroke()
end

-- Excavated impact trough + anatomical exposed vertebra/rib fossil (Acts 2-3)
local function drawImpactTroughAndFossil(segs, dp, m, fc, detail)
  if dp <= 0.24 or dp >= 0.72 or not segs or #segs < SEG_COUNT then return end
  local troughFade = smoothstep(clamp01((dp - 0.24) / 0.10))
  local burialFade = (dp > 0.52) and (1.0 - smoothstep(clamp01((dp - 0.52) / 0.18))) or 1.0
  local a = troughFade * burialFade
  if a <= 0.02 then return end
  local isP2 = (m >= 0.5)

  -- 1. Sand trough carved beneath the collapsed spine
  for i = SEG_COUNT, 2, -1 do
    local s0, s1 = segs[i], segs[i - 1]
    if s0 and s1 then
      local dx, dy = s1.x - s0.x, s1.y - s0.y
      local dlen = sqrt(dx * dx + dy * dy)
      if dlen > 0.5 then
        local px, py = -dy / dlen, dx / dlen
        local w0 = (s0.radius or 20) * 1.18
        local w1 = (s1.radius or 20) * 1.18
        vg.setFillColor(PSAND.pitMid, 0.36 * a)
        fillConvexQuad(
          s0.x + px * w0, s0.y + py * w0 * 0.48 + 4,
          s1.x + px * w1, s1.y + py * w1 * 0.48 + 4,
          s1.x - px * w1, s1.y - py * w1 * 0.48 + 4,
          s0.x - px * w0, s0.y - py * w0 * 0.48 + 4
        )
      end
    end
  end

  -- Sunlit displaced ridge along southern trough edge
  vg.setStrokeColor(PSAND.lipLit, 0.34 * a)
  vg.setLineWidth(1.5)
  vg.beginPath()
  for i = 1, SEG_COUNT do
    local s = segs[i]
    if s then
      local oy = (s.radius or 20) * 0.48 + 4
      if i == 1 then vg.moveTo(s.x, s.y + oy) else vg.lineTo(s.x, s.y + oy) end
    end
  end
  vg.stroke()

  -- Short broken sand cracks radiating from skull slam
  local hSeg = segs[1]
  if hSeg and detail then
    vg.setStrokeColor(PSAND.crack, 0.48 * a)
    vg.setLineWidth(1.5)
    vg.beginPath()
    for k = 0, 4 do
      local ang = k * 1.26 + 0.35
      local ca, sa = cos(ang), sin(ang)
      vg.moveTo(hSeg.x + ca * 26, hSeg.y + 4 + sa * 12)
      vg.lineTo(hSeg.x + ca * 44 + sa * 4, hSeg.y + 4 + sa * 21)
      vg.lineTo(hSeg.x + ca * 64, hSeg.y + 4 + sa * 29)
    end
    vg.stroke()
  end

  -- 2. Exposed anatomical fossil skeleton (vertebrae + paired curved ribs per segment 2..15)
  local ribStep = detail and 1 or 2
  for i = 2, SEG_COUNT - 1, ribStep do
    local sd = getSegDeath(dp, i)
    local s = segs[i]
    if s and sd > 0.32 then
      local boneIn = smoothstep(clamp01((sd - 0.32) / 0.28))
      local boneA = boneIn * burialFade * 0.90
      if boneA > 0.03 then
        local r = s.radius or 22
        local tx, ty = s.tx or 1, s.ty or 0
        local nx, ny = s.nx or -ty, s.ny or tx
        local cx, cy = s.x, s.y + 4
        local ribLen = r * 0.96
        local ribW = max(2.6, r * 0.19)
        local boneCol = isP2 and P2.boneMid or PDEATH.boneWash
        local shadeCol = isP2 and P2.boneShade or P1.toothShade

        drawCurvedRib(cx, cy, nx, ny, tx, ty, -1, ribLen, ribW, boneCol, shadeCol, boneA)
        drawCurvedRib(cx, cy, nx, ny, tx, ty,  1, ribLen, ribW, boneCol, shadeCol, boneA)

        -- Central vertebral diamond (convex quad)
        local vL = max(4.2, r * 0.28)
        local vW = max(3.6, r * 0.24)
        vg.setFillColor(PDEATH.boneWash, boneA)
        fillConvexQuad(
          cx + tx * vL, cy + ty * vL * 0.55,
          cx + nx * vW, cy + ny * vW * 0.55,
          cx - tx * vL, cy - ty * vL * 0.55,
          cx - nx * vW, cy - ny * vW * 0.55
        )
        vg.setStrokeColor(PDEATH.charInk, boneA * 0.72)
        vg.setLineWidth(1.2)
        tracePolyN(QUAD, 8)
        vg.stroke()

        -- Faint dying emerald trace along spine in Phase 2
        if isP2 and detail and i <= 10 then
          vg.setFillColor(P2.emeraldDark, boneA * 0.34)
          vg.fillCircle(cx, cy, max(1.6, r * 0.10), 6)
        end
      end
    end
  end

  -- 3. Soft sweeping sand burial veil covering tail->head (dp = 0.52..0.70)
  if dp > 0.52 then
    local vP = clamp01((dp - 0.52) / 0.18)
    local env = sin(vP * PI)
    if env > 0.02 then
      local ellSegs = detail and 12 or 8
      vg.push()
      vg.mulAlpha(env * 0.85)
      for idx = 2, SEG_COUNT, detail and 3 or 5 do
        local s = segs[idx]
        if s then
          local rx = (s.radius or 22) * (1.55 + 0.45 * vP)
          local ry = rx * 0.45
          local bx = s.x + WX * (vP * 18 - 9) + sin(fc * 0.09 + idx) * 5
          local by = s.y + 5 + WY * (vP * 18 - 9)
          vg.setFillGradient(setRad(GRADS.sandBurialVeil, bx, by, 4, bx, by, rx))
          vg.fillEllipse(bx, by, rx, ry, WIND_ANG, ellSegs)
        end
      end
      vg.setFillGradient(nil)
      vg.pop()
    end
  end
end

-- Smoldering volcanic ash cleft left at the skull anchor (Acts 3-4, clean stage for Boss Chest)
local function drawAshCleft(ax, ay, dp, fc, detail, alphaMul)
  if dp <= 0.52 then return end
  local inA = smoothstep(clamp01((dp - 0.52) / 0.16)) * (alphaMul or 1.0)
  if inA <= 0.01 then return end
  local cool = (dp > 0.86) and lerp(1.0, 0.38, smoothstep(clamp01((dp - 0.86) / 0.14))) or 1.0
  local pulse = 0.84 + 0.16 * sin(fc * 0.09)
  local ellSegs = detail and 18 or 12

  -- Dark volcanic ash bed
  vg.push()
  vg.mulAlpha(inA)
  vg.setFillGradient(setRad(GRADS.ashCleftBed, ax, ay + 4, 6, ax, ay + 4, 92))
  vg.fillEllipse(ax, ay + 4, 90, 42, -0.06, ellSegs)
  vg.setFillGradient(nil)
  vg.pop()

  -- Subtle sunken crater rim ellipse framing the scorched basin
  vg.setFillColor(PDEATH.ashDark, 0.34 * inA)
  vg.fillEllipse(ax, ay + 4, 48, 22, -0.06, ellSegs)

  -- Pulsing warm ember core glow
  vg.push()
  vg.mulAlpha(inA * cool * pulse)
  vg.setFillGradient(setRad(GRADS.ashEmberGlow, ax, ay + 4, 4, ax, ay + 4, 52))
  vg.fillEllipse(ax, ay + 4, 50, 23, -0.06, ellSegs)
  vg.setFillGradient(nil)
  vg.pop()

  -- 6 tapered two-stage radial fissures with delicate forked tips tucked inside the ash bed
  local crackCount = detail and #ASH_CRACKS or 4
  for pass = 1, 2 do
    if pass == 1 then
      vg.setStrokeColor(PDEATH.charInk, 0.86 * inA)
    else
      vg.setStrokeColor(PDEATH.emberMid, 0.84 * inA * cool * pulse)
    end
    for k = 1, crackCount do
      local ck = ASH_CRACKS[k]
      local ca, sa = cos(ck.a), sin(ck.a)
      local tx, ty = -sa, ca
      local x0 = ax + ca * ck.r0
      local y0 = ay + 4 + sa * ck.r0 * 0.48
      local xm = ax + ca * ck.mx + tx * ck.my
      local ym = ay + 4 + (sa * ck.mx + ty * ck.my) * 0.48
      local x1 = ax + ca * ck.r1
      local y1 = ay + 4 + sa * ck.r1 * 0.48

      -- Root segment (wider)
      vg.setLineWidth((pass == 1) and (ck.lw * 1.95) or (ck.lw * 0.86))
      vg.beginPath()
      vg.moveTo(x0, y0)
      vg.lineTo(xm, ym)
      vg.stroke()

      -- Tapered tip segment (finer)
      vg.setLineWidth((pass == 1) and (ck.lw * 1.05) or (ck.lw * 0.44))
      vg.beginPath()
      vg.moveTo(xm, ym)
      vg.lineTo(x1, y1)
      vg.stroke()

      -- Delicate forked spur
      if detail then
        local xf = ax + ca * ck.fx + tx * ck.fy
        local yf = ay + 4 + (sa * ck.fx + ty * ck.fy) * 0.48
        vg.setLineWidth((pass == 1) and (ck.lw * 0.82) or (ck.lw * 0.34))
        vg.beginPath()
        vg.moveTo(xm, ym)
        vg.lineTo(xf, yf)
        vg.stroke()
      end
    end
  end

  if detail and cool > 0.25 then
    vg.setStrokeColor(PDEATH.emberHot, 0.72 * inA * cool * pulse)
    vg.setLineWidth(0.95)
    vg.beginPath()
    for k = 1, 4 do
      local ck = ASH_CRACKS[k]
      local ca, sa = cos(ck.a), sin(ck.a)
      local tx, ty = -sa, ca
      vg.moveTo(ax + ca * (ck.r0 * 0.75), ay + 4 + sa * (ck.r0 * 0.75) * 0.48)
      vg.lineTo(ax + ca * (ck.mx * 0.78) + tx * (ck.my * 0.78), ay + 4 + (sa * (ck.mx * 0.78) + ty * (ck.my * 0.78)) * 0.48)
    end
    vg.stroke()
  end

  -- 8 volcanic char/obsidian rubble shards around the crater lip (convex quads)
  local rubStep = detail and 1 or 2
  for ri = 1, #ASH_CRATER_RUBBLE, rubStep do
    local rb = ASH_CRATER_RUBBLE[ri]
    local rx = ax + cos(rb.a) * rb.r
    local ry = ay + 4 + sin(rb.a) * rb.r * 0.48
    local sz = rb.sz
    vg.push()
    vg.translate(rx, ry)
    vg.rotate(rb.rot)
    QUAD[1], QUAD[2] = -sz * 0.72, -sz * 0.36
    QUAD[3], QUAD[4] =  sz * 0.56, -sz * 0.48
    QUAD[5], QUAD[6] =  sz * 0.78,  sz * 0.34
    QUAD[7], QUAD[8] = -sz * 0.52,  sz * 0.46
    vg.setFillColor(PDEATH.ashDark, 0.88 * inA)
    tracePolyN(QUAD, 8)
    vg.fill()
    if detail and cool > 0.25 then
      vg.setStrokeColor(PDEATH.emberDeep, 0.38 * inA * cool * pulse)
      vg.setLineWidth(0.9)
      vg.beginPath()
      vg.moveTo(QUAD[1], QUAD[2])
      vg.lineTo(QUAD[3], QUAD[4])
      vg.stroke()
    end
    vg.pop()
  end
end

-- Public world back pass (after ground shadows, before worm body)
function M.drawWorldBack(e, segs, dp, m, fc)
  if not dp or dp <= 0.005 then return end
  local detail = not graphicsQuality.isPerformance()
  local anchorX = (e and e.deathAnchorX) or (segs and segs[1] and segs[1].x) or 0
  local anchorY = (e and e.deathAnchorY) or (segs and segs[1] and segs[1].y) or 0

  vg.setLineCap("round")
  vg.setLineJoin("round")
  drawGroundSandTongues(segs, dp, fc, detail)
  drawImpactTroughAndFossil(segs, dp, m, fc, detail)
  drawAshCleft(anchorX, anchorY, dp, fc, detail)
end

-- Continuous cooling volcanic ash cleft drawn beneath the Boss Chest during post-death wind fade
function M.drawPostDeathAshCleft(postStorm, fc)
  if not postStorm or not postStorm.x or not postStorm.y then return end
  local fade = clamp01((postStorm.timer or 0) / max(1, postStorm.maxTimer or 36))
  if fade <= 0.01 then return end
  local detail = not graphicsQuality.isPerformance()
  vg.push()
  drawAshCleft(postStorm.x, postStorm.y, 1.0, fc or 0, detail, fade)
  vg.setFillGradient(nil)
  vg.setLineDash(nil)
  vg.pop()
end

-- Act 1: luminous reflux fissure arcs running tail->throat + 12 flying chitin/crystal chips
local function drawAgonyArcsAndChips(segs, dp, isP2, fc, detail)
  if dp <= 0.01 or dp >= 0.30 or not segs or #segs < SEG_COUNT then return end
  local outerCol = isP2 and P2.emeraldBright or PSTAG.crack
  local coreCol = isP2 and P2.emeraldCore or PSTAG.crackCore
  local fadeOut = (dp > 0.24) and (1.0 - smoothstep(clamp01((dp - 0.24) / 0.06))) or 1.0

  -- Spine reflux arcs across segments
  vg.setLineCap("round")
  for i = SEG_COUNT - 1, 1, -1 do
    local s = segs[i]
    local ag = getDeathAgonyGlow(dp, i) * fadeOut
    if s and ag > 0.16 then
      local r = (s.radius or 24) * 0.62
      local nx, ny = s.nx or 0, s.ny or -1
      local sx, sy = s.sx or s.x, s.sy or s.y
      local flick = 0.72 + 0.28 * sin(fc * 0.9 + i * 1.4)
      vg.setStrokeColor(outerCol, ag * flick * 0.88)
      vg.setLineWidth(detail and 2.6 or 2.0)
      vg.beginPath()
      vg.moveTo(sx - nx * r, sy - ny * r * 0.55)
      vg.lineTo(sx + nx * (r * 0.15) - (s.tx or 1) * 5, sy + ny * (r * 0.08) - 4)
      vg.lineTo(sx + nx * r * 0.85, sy + ny * r * 0.45)
      vg.stroke()

      if detail then
        vg.setStrokeColor(coreCol, ag * flick * 0.92)
        vg.setLineWidth(1.0)
        vg.stroke()
      end
    end
  end

  -- 12 flying chitin/crystal chips at discharge moments (14 -> 10 -> 5 -> 1)
  local step = detail and 1 or 2
  for k = 1, #AGONY_CHIPS, step do
    local ch = AGONY_CHIPS[k]
    local u = (dp - ch.t0) / 0.10
    local s = segs[ch.seg]
    if s and u > 0.01 and u < 0.99 then
      local easeOut = 1.0 - (1.0 - u) * (1.0 - u)
      local px = (s.sx or s.x) + cos(ch.ang) * (ch.dist * easeOut) + WX * (u * 14)
      local py = (s.sy or s.y) + sin(ch.ang) * (ch.dist * 0.62 * easeOut) - 18 * sin(u * PI) + WY * (u * 14)
      local env = (u < 0.15) and (u / 0.15) or (1.0 - smoothstep((u - 0.55) / 0.45))
      local sz = ch.sz * (1.0 - 0.25 * u)
      if env > 0.03 then
        vg.push()
        vg.translate(px, py)
        vg.rotate(ch.rot * easeOut * 1.8)
        vg.mulAlpha(env)
        PENT[1], PENT[2] = -sz * 0.65,  sz * 0.30
        PENT[3], PENT[4] = -sz * 0.15, -sz * 0.62
        PENT[5], PENT[6] =  sz * 0.58, -sz * 0.28
        PENT[7], PENT[8] =  sz * 0.46,  sz * 0.44
        PENT[9], PENT[10] = -sz * 0.22, sz * 0.52
        if ch.isCrystal then
          vg.setFillColor(outerCol)
        else
          vg.setFillColor(isP2 and P2.bodyLit or P1.lit)
        end
        tracePolyN(PENT, 10)
        vg.fill()
        vg.setStrokeColor(isP2 and P2.ink or P1.ink, 0.92)
        vg.setLineWidth(1.2)
        tracePolyN(PENT, 10)
        vg.stroke()
        vg.pop()
      end
    end
  end
end

-- Act 2: skull slam radial dust plumes + beveled sandstone chunks (dp = 0.25..0.46)
local function drawImpactPlumesAndChunks(anchorX, anchorY, dp, isP2, detail)
  if dp <= 0.24 or dp >= 0.48 then return end
  local u = clamp01((dp - 0.25) / 0.21)
  if u <= 0.01 or u >= 0.99 then return end
  local easeOut = 1.0 - (1.0 - u) * (1.0 - u)
  local ellSegs = detail and 12 or 8
  local pGrad = isP2 and GRADS.craterDustPlumeF2 or GRADS.craterDustPlumeF1

  -- Radial plumes pushed gently along wind
  for i = 1, #IMPACT_PLUMES, detail and 1 or 2 do
    local pl = IMPACT_PLUMES[i]
    local pu = clamp01((u - pl.delay) / max(0.2, 1.0 - pl.delay))
    if pu > 0.02 and pu < 0.98 then
      local pe = 1.0 - (1.0 - pu) * (1.0 - pu)
      local env = sin(pu * PI)
      local rDist = lerp(pl.r0, pl.r1, pe)
      local px = anchorX + cos(pl.ang) * rDist + WX * (pu * 34)
      local py = anchorY + 6 + sin(pl.ang) * (rDist * 0.48) - pl.lift * pe + WY * (pu * 34)
      local rx = pl.rx * (0.70 + 0.55 * pe)
      local ry = pl.ry * (0.70 + 0.48 * pe)
      vg.push()
      vg.mulAlpha(env * 0.72)
      vg.setFillGradient(setRad(pGrad, px, py, 3, px, py, rx))
      vg.fillEllipse(px, py, rx, ry, pl.ang * 0.25, ellSegs)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end

  -- 10 beveled sandstone chunks leaping parabolically
  for i = 1, #IMPACT_CHUNKS, detail and 1 or 2 do
    local ck = IMPACT_CHUNKS[i]
    local env = (u < 0.14) and (u / 0.14) or (1.0 - smoothstep((u - 0.62) / 0.38))
    if env > 0.03 then
      local px = anchorX + cos(ck.ang) * (ck.dist * easeOut) + WX * (u * 26)
      local py = anchorY + 6 + sin(ck.ang) * (ck.dist * 0.48 * easeOut) - ck.h * sin(u * PI) + WY * (u * 26)
      local hw, hh = ck.w * 0.5, ck.ht * 0.5
      vg.push()
      vg.translate(px, py)
      vg.rotate(ck.rot * easeOut * 1.9)
      vg.mulAlpha(env)
      PENT[1], PENT[2] = -hw, hh * 0.75
      PENT[3], PENT[4] = -hw * 0.72, -hh * 0.62
      PENT[5], PENT[6] =  hw * 0.08, -hh
      PENT[7], PENT[8] =  hw * 0.86, -hh * 0.24
      PENT[9], PENT[10] = hw * 0.92, hh * 0.72
      vg.setFillColor(ck.dark and PSAND.lipShade or PSAND.lipMid)
      tracePolyN(PENT, 10)
      vg.fill()
      vg.setStrokeColor(PSAND.lipLit, 0.70)
      vg.setLineWidth(1.2)
      vg.beginPath()
      vg.moveTo(PENT[3], PENT[4]); vg.lineTo(PENT[5], PENT[6])
      vg.stroke()
      vg.setStrokeColor(P1.ink, 0.88)
      vg.setLineWidth(1.1)
      tracePolyN(PENT, 10)
      vg.stroke()
      vg.pop()
    end
  end
end

-- Acts 2-3: organic swirling sand pulverization puffs & wind streaks + skull last breath jet
local function drawPulverizationStreams(segs, dp, isP2, fc, detail)
  if dp <= 0.32 or dp >= 0.72 or not segs or #segs < SEG_COUNT then return end
  local segStep = detail and 1 or 2
  local ribCount = detail and 3 or 2
  local dustLit = isP2 and P2.boneLit or PDEATH.sandLit
  local dustMid = isP2 and PSAND.p2Dust or PDEATH.sandVeil
  local sparkCol = isP2 and P2.emeraldBright or PSTAG.crack
  local pGrad = isP2 and GRADS.craterDustPlumeF2 or GRADS.sandRibbonPuff
  local ellSegs = detail and 10 or 7

  for i = SEG_COUNT, 1, -segStep do
    local s = segs[i]
    local pulv = getSegPulverize(dp, i)
    if s and pulv > 0.02 and pulv < 0.98 then
      local env = sin(pulv * PI)
      if env > 0.04 then
        local r = (s.radius or 22) * 0.72
        local sx = s.sx or s.x
        local sy = (s.sy or s.y) + 2
        local drift = pulv * (44 + r * 1.45)

        -- Soft volumetric dust puff peeling off each dissolving segment
        local puffX = sx + WX * (drift * 0.62)
        local puffY = sy + WY * (drift * 0.62) + sin(fc * 0.14 + i) * 4
        local puffRx = r * (1.05 + 0.95 * pulv)
        local puffRy = r * (0.48 + 0.32 * pulv)
        vg.push()
        vg.mulAlpha(env * 0.52)
        vg.setFillGradient(setRad(pGrad, puffX, puffY, 2, puffX, puffY, puffRx))
        vg.fillEllipse(puffX, puffY, puffRx, puffRy, WIND_ANG, ellSegs)
        vg.setFillGradient(nil)
        vg.pop()

        -- Curved tapering wind streaks & grit (zero flat rigid bars)
        for ri = 1, ribCount do
          local rb = PULV_RIBBONS[ri]
          local lat = rb.lat * r
          local d = drift * rb.rate
          local len = rb.len * (0.62 + 0.68 * pulv)
          local sway = sin(fc * 0.16 + i * 0.7 + rb.wavePhase) * (6.5 + 4.0 * pulv)
          local x0 = sx + WNX * (lat + sway * 0.35) + WX * (d * 0.32)
          local y0 = sy + WNY * (lat + sway * 0.35) + WY * (d * 0.32)
          local xm = x0 + WX * (len * 0.46) + WNX * sway
          local ym = y0 + WY * (len * 0.46) + WNY * sway
          local x1 = x0 + WX * len + WNX * (sway * 1.35)
          local y1 = y0 + WY * len + WNY * (sway * 1.35)

          vg.setStrokeColor((ri == 2) and dustLit or dustMid, env * (ri == 2 and 0.52 or 0.36))
          vg.setLineWidth(rb.w * (ri == 2 and 0.42 or 0.30) * (1.0 - pulv * 0.30))
          vg.beginPath()
          vg.moveTo(x0, y0)
          vg.lineTo(xm, ym)
          vg.lineTo(x1, y1)
          vg.stroke()
        end

        -- Wind-borne sand/bone grains racing ahead of the dissolving segment
        local gx = sx + WX * (drift + 24 + (i % 3) * 14) + WNX * sin(fc * 0.22 + i) * 10
        local gy = sy + WY * (drift + 24 + (i % 3) * 14) + WNY * sin(fc * 0.22 + i) * 10
        vg.setFillColor((i % 3 == 0) and sparkCol or dustLit, env * 0.80)
        vg.fillCircle(gx, gy, 1.8 + (i % 2) * 0.8, 6)
        if detail then
          local g2x = sx + WX * (drift + 10 + (i % 2) * 18) - WNX * (r * 0.45)
          local g2y = sy + WY * (drift + 10 + (i % 2) * 18) - WNY * (r * 0.45)
          vg.setFillColor(dustMid, env * 0.65)
          vg.fillCircle(g2x, g2y, 1.4, 5)
        end
      end
    end
  end

  -- Skull last breath: dense dust & glowing spark jet before the head gives way
  if dp > 0.45 and dp < 0.68 then
    local hs = segs[1]
    if hs then
      local bu = clamp01((dp - 0.45) / 0.23)
      local hx, hy = hs.sx or hs.x, (hs.sy or hs.y) - 2
      for k = 1, #SKULL_LAST_BREATH, detail and 1 or 2 do
        local jb = SKULL_LAST_BREATH[k]
        local ju = clamp01((bu - jb.delay) / max(0.2, 1.0 - jb.delay))
        if ju > 0.02 and ju < 0.98 then
          local env = sin(ju * PI)
          local d = ju * jb.dist
          local px = hx + WX * d + WNX * (jb.lat * (0.5 + 0.8 * ju))
          local py = hy + WY * d + WNY * (jb.lat * (0.5 + 0.8 * ju))
          local lx = px + WX * jb.len * (0.6 + 0.5 * ju)
          local ly = py + WY * jb.len * (0.6 + 0.5 * ju)
          vg.setStrokeColor(jb.isSpark and sparkCol or dustLit, env * (jb.isSpark and 0.92 or 0.64))
          vg.setLineWidth(jb.isSpark and 2.1 or 3.6)
          vg.beginPath()
          vg.moveTo(px, py)
          vg.lineTo(lx, ly)
          vg.stroke()
          if jb.isSpark and detail then
            vg.setFillColor(isP2 and P2.emeraldCore or PSTAG.crackCore, env * 0.90)
            vg.fillCircle(lx, ly, jb.sz * 0.52, 6)
          end
        end
      end
    end
  end
end

-- Acts 3-4: glowing embers & ash flakes drifting up from the skull cleft
local function drawAshCleftEmbers(anchorX, anchorY, dp, fc, detail)
  if dp <= 0.54 then return end
  local envAll = smoothstep(clamp01((dp - 0.54) / 0.14))
  local step = detail and 1 or 2

  for i = 1, #ASH_CLEFT_EMBERS, step do
    local em = ASH_CLEFT_EMBERS[i]
    local age = (fc * em.rate + em.phase) % 1
    local env = sin(age * PI) * envAll
    if env > 0.04 then
      local sway = sin(age * TAU * 1.4 + i) * 7.0
      local px = anchorX + em.ox + sway + WX * (age * 24)
      local py = anchorY + 4 + em.oy - age * em.h + WY * (age * 16)
      if em.isAsh then
        vg.setFillColor(PDEATH.ashLit, env * 0.62)
        vg.fillEllipse(px, py, em.sz * 1.15, em.sz * 0.65, age * 2.2, 6)
      else
        vg.setFillColor(PDEATH.emberMid, env * 0.85)
        vg.fillCircle(px, py, em.sz, 6)
        if detail then
          vg.setFillColor(PDEATH.emberHot, env * 0.92)
          vg.fillCircle(px, py, em.sz * 0.45, 5)
        end
      end
    end
  end
end

-- Public world front pass (after worm body, runs even when bodyAlpha == 0 in Act 4)
function M.drawWorldFront(e, segs, dp, m, fc)
  if not dp or dp <= 0.005 then return end
  local detail = not graphicsQuality.isPerformance()
  local isP2 = ((m or 0) >= 0.5)
  local anchorX = (e and e.deathAnchorX) or (segs and segs[1] and segs[1].x) or 0
  local anchorY = (e and e.deathAnchorY) or (segs and segs[1] and segs[1].y) or 0

  vg.setLineCap("round")
  vg.setLineJoin("round")
  drawAgonyArcsAndChips(segs, dp, isP2, fc, detail)
  drawImpactPlumesAndChunks(anchorX, anchorY, dp, isP2, detail)
  drawPulverizationStreams(segs, dp, isP2, fc, detail)
  drawAshCleftEmbers(anchorX, anchorY, dp, fc, detail)
end

-- ============================================================================
-- Screen-Space 3-Layer Haboob Sandstorm -> Volcanic Ash & Skip Hint (Phase 3)
-- ============================================================================
local floor = math.floor
local COLS = mats.COLS
local lerpColor = mats.lerpColor
local TMP_COL_A = { 0, 0, 0, 1 }
local TMP_COL_B = { 0, 0, 0, 1 }
local SKIP_HIT_RECT = { x = 0, y = 0, w = 0, h = 0, active = false }

-- 14 volumetric parallax cloud banks sweeping along WIND_ANG (-0.22 rad)
local STORM_CLOUDS = {
  { u = 0.08, v = 0.14, rx = 0.42, ry = 0.28, speed = 0.0062, phase = 0.04, layer = 1, alpha = 0.78 },
  { u = 0.34, v = 0.08, rx = 0.48, ry = 0.32, speed = 0.0054, phase = 0.28, layer = 1, alpha = 0.84 },
  { u = 0.68, v = 0.18, rx = 0.46, ry = 0.30, speed = 0.0058, phase = 0.56, layer = 1, alpha = 0.80 },
  { u = 0.94, v = 0.34, rx = 0.44, ry = 0.30, speed = 0.0066, phase = 0.82, layer = 1, alpha = 0.76 },
  { u = 0.16, v = 0.54, rx = 0.50, ry = 0.34, speed = 0.0056, phase = 0.18, layer = 1, alpha = 0.82 },
  { u = 0.54, v = 0.62, rx = 0.52, ry = 0.35, speed = 0.0052, phase = 0.44, layer = 1, alpha = 0.86 },
  { u = 0.86, v = 0.78, rx = 0.46, ry = 0.32, speed = 0.0060, phase = 0.71, layer = 1, alpha = 0.82 },
  { u = 0.22, v = 0.86, rx = 0.48, ry = 0.32, speed = 0.0057, phase = 0.91, layer = 1, alpha = 0.78 },
  { u = 0.10, v = 0.30, rx = 0.36, ry = 0.22, speed = 0.0098, phase = 0.12, layer = 2, alpha = 0.68 },
  { u = 0.42, v = 0.26, rx = 0.38, ry = 0.24, speed = 0.0108, phase = 0.39, layer = 2, alpha = 0.72 },
  { u = 0.76, v = 0.44, rx = 0.40, ry = 0.24, speed = 0.0102, phase = 0.63, layer = 2, alpha = 0.70 },
  { u = 0.30, v = 0.70, rx = 0.42, ry = 0.26, speed = 0.0094, phase = 0.84, layer = 2, alpha = 0.68 },
  { u = 0.64, v = 0.88, rx = 0.38, ry = 0.24, speed = 0.0112, phase = 0.24, layer = 2, alpha = 0.66 },
  { u = 0.92, v = 0.12, rx = 0.36, ry = 0.22, speed = 0.0104, phase = 0.51, layer = 2, alpha = 0.64 },
}

-- 12 sinuous mid-layer wind ribbons
local STORM_RIBBONS = {
  { u = 0.12, v = 0.12, len = 240, w = 3.2, amp = 16, speed = 0.016, phase = 0.05, lit = true  },
  { u = 0.56, v = 0.18, len = 280, w = 4.0, amp = 20, speed = 0.014, phase = 0.32, lit = false },
  { u = 0.30, v = 0.30, len = 210, w = 2.6, amp = 14, speed = 0.019, phase = 0.61, lit = true  },
  { u = 0.78, v = 0.36, len = 290, w = 4.2, amp = 22, speed = 0.015, phase = 0.84, lit = false },
  { u = 0.18, v = 0.48, len = 260, w = 3.6, amp = 18, speed = 0.017, phase = 0.19, lit = true  },
  { u = 0.64, v = 0.54, len = 230, w = 3.0, amp = 15, speed = 0.020, phase = 0.47, lit = true  },
  { u = 0.40, v = 0.66, len = 300, w = 4.4, amp = 24, speed = 0.013, phase = 0.73, lit = false },
  { u = 0.84, v = 0.72, len = 220, w = 2.8, amp = 13, speed = 0.018, phase = 0.09, lit = true  },
  { u = 0.24, v = 0.82, len = 270, w = 3.8, amp = 19, speed = 0.015, phase = 0.38, lit = false },
  { u = 0.52, v = 0.90, len = 240, w = 3.2, amp = 16, speed = 0.017, phase = 0.67, lit = true  },
  { u = 0.06, v = 0.62, len = 210, w = 2.5, amp = 12, speed = 0.021, phase = 0.52, lit = true  },
  { u = 0.90, v = 0.24, len = 250, w = 3.4, amp = 17, speed = 0.016, phase = 0.93, lit = false },
}

-- 10 spinning pebbles & chips whipping diagonally across the storm
local STORM_PEBBLES = {
  { u = 0.08, v = 0.20, sz = 4.8, speed = 0.022, rotSpd = 0.16, phase = 0.04 },
  { u = 0.36, v = 0.14, sz = 3.6, speed = 0.026, rotSpd = -0.22, phase = 0.29 },
  { u = 0.62, v = 0.32, sz = 5.6, speed = 0.020, rotSpd = 0.14, phase = 0.54 },
  { u = 0.88, v = 0.26, sz = 4.0, speed = 0.024, rotSpd = -0.18, phase = 0.78 },
  { u = 0.20, v = 0.58, sz = 5.2, speed = 0.021, rotSpd = 0.19, phase = 0.16 },
  { u = 0.48, v = 0.48, sz = 3.8, speed = 0.027, rotSpd = -0.24, phase = 0.42 },
  { u = 0.74, v = 0.68, sz = 6.0, speed = 0.019, rotSpd = 0.12, phase = 0.69 },
  { u = 0.14, v = 0.80, sz = 4.4, speed = 0.023, rotSpd = -0.17, phase = 0.89 },
  { u = 0.58, v = 0.84, sz = 3.4, speed = 0.028, rotSpd = 0.25, phase = 0.34 },
  { u = 0.92, v = 0.54, sz = 4.6, speed = 0.022, rotSpd = -0.20, phase = 0.61 },
}

-- 16 high-speed foreground streaks & close sand grains
local STORM_FG_STREAKS = {
  { u = 0.05, v = 0.10, len = 110, w = 2.0, speed = 0.032, phase = 0.02, isGrain = false },
  { u = 0.28, v = 0.18, len =  78, w = 1.6, speed = 0.038, phase = 0.19, isGrain = true  },
  { u = 0.54, v = 0.08, len = 135, w = 2.4, speed = 0.030, phase = 0.37, isGrain = false },
  { u = 0.82, v = 0.22, len =  92, w = 1.8, speed = 0.036, phase = 0.53, isGrain = true  },
  { u = 0.16, v = 0.38, len = 148, w = 2.6, speed = 0.029, phase = 0.69, isGrain = false },
  { u = 0.44, v = 0.32, len =  84, w = 1.6, speed = 0.041, phase = 0.84, isGrain = true  },
  { u = 0.72, v = 0.44, len = 122, w = 2.2, speed = 0.033, phase = 0.11, isGrain = false },
  { u = 0.94, v = 0.50, len =  96, w = 1.9, speed = 0.035, phase = 0.28, isGrain = true  },
  { u = 0.08, v = 0.60, len = 130, w = 2.3, speed = 0.031, phase = 0.46, isGrain = false },
  { u = 0.34, v = 0.66, len =  88, w = 1.7, speed = 0.039, phase = 0.62, isGrain = true  },
  { u = 0.62, v = 0.62, len = 152, w = 2.6, speed = 0.028, phase = 0.78, isGrain = false },
  { u = 0.88, v = 0.74, len =  80, w = 1.5, speed = 0.042, phase = 0.94, isGrain = true  },
  { u = 0.22, v = 0.86, len = 118, w = 2.1, speed = 0.034, phase = 0.24, isGrain = false },
  { u = 0.50, v = 0.82, len =  98, w = 1.8, speed = 0.037, phase = 0.49, isGrain = true  },
  { u = 0.76, v = 0.90, len = 138, w = 2.4, speed = 0.030, phase = 0.73, isGrain = false },
  { u = 0.38, v = 0.52, len = 104, w = 2.0, speed = 0.035, phase = 0.57, isGrain = true  },
}

-- 18 incandescent embers & ash flakes awakening as ashBlend rises
local STORM_ASH_EMBERS = {
  { u = 0.06, v = 0.78, sz = 2.4, speed = 0.011, phase = 0.03, sway = 14, isAsh = false },
  { u = 0.14, v = 0.24, sz = 2.8, speed = 0.008, phase = 0.18, sway = 18, isAsh = true  },
  { u = 0.22, v = 0.64, sz = 2.0, speed = 0.013, phase = 0.31, sway = 12, isAsh = false },
  { u = 0.30, v = 0.42, sz = 2.6, speed = 0.009, phase = 0.46, sway = 16, isAsh = true  },
  { u = 0.38, v = 0.88, sz = 2.8, speed = 0.012, phase = 0.59, sway = 15, isAsh = false },
  { u = 0.46, v = 0.16, sz = 2.2, speed = 0.007, phase = 0.74, sway = 20, isAsh = true  },
  { u = 0.52, v = 0.72, sz = 2.5, speed = 0.014, phase = 0.86, sway = 13, isAsh = false },
  { u = 0.60, v = 0.34, sz = 3.0, speed = 0.008, phase = 0.09, sway = 17, isAsh = true  },
  { u = 0.68, v = 0.82, sz = 2.1, speed = 0.012, phase = 0.27, sway = 14, isAsh = false },
  { u = 0.76, v = 0.52, sz = 2.4, speed = 0.009, phase = 0.41, sway = 19, isAsh = true  },
  { u = 0.84, v = 0.92, sz = 2.7, speed = 0.013, phase = 0.55, sway = 12, isAsh = false },
  { u = 0.92, v = 0.28, sz = 2.3, speed = 0.008, phase = 0.68, sway = 16, isAsh = true  },
  { u = 0.18, v = 0.94, sz = 2.2, speed = 0.011, phase = 0.81, sway = 15, isAsh = false },
  { u = 0.42, v = 0.58, sz = 2.9, speed = 0.010, phase = 0.93, sway = 18, isAsh = true  },
  { u = 0.64, v = 0.12, sz = 2.0, speed = 0.013, phase = 0.15, sway = 11, isAsh = false },
  { u = 0.78, v = 0.76, sz = 2.6, speed = 0.012, phase = 0.37, sway = 14, isAsh = false },
  { u = 0.26, v = 0.46, sz = 2.3, speed = 0.009, phase = 0.62, sway = 17, isAsh = true  },
  { u = 0.88, v = 0.62, sz = 2.8, speed = 0.014, phase = 0.77, sway = 13, isAsh = false },
}

local BOLT_JITTER = { 0.0, 0.24, -0.34, 0.42, -0.26, 0.30, -0.18, 0.12, 0.0 }
local function drawStaticBoltPath(x0, y0, x1, y1, jitterAmp, oR, oG, oB, cR, cG, cB, alpha, widthMul)
  local dx, dy = x1 - x0, y1 - y0
  local len = max(1, sqrt(dx * dx + dy * dy))
  local nx, ny = -dy / len, dx / len
  local segs = 8

  vg.beginPath()
  for k = 0, segs do
    local u = k / segs
    local j = BOLT_JITTER[k + 1] or 0
    local px = x0 + dx * u + nx * (j * jitterAmp)
    local py = y0 + dy * u + ny * (j * jitterAmp)
    if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  vg.setStrokeColor(oR, oG, oB, alpha * 0.22)
  vg.setLineWidth(12.0 * widthMul)
  vg.stroke()
  vg.setStrokeColor(oR, oG, oB, alpha * 0.56)
  vg.setLineWidth(4.4 * widthMul)
  vg.stroke()
  vg.setStrokeColor(cR, cG, cB, alpha * 0.90)
  vg.setLineWidth(1.3 * widthMul)
  vg.stroke()
end

local function drawStaticBolt(x0, y0, x1, y1, oR, oG, oB, cR, cG, cB, alpha, widthMul)
  drawStaticBoltPath(x0, y0, x1, y1, 46 * widthMul, oR, oG, oB, cR, cG, cB, alpha, widthMul)
  -- Two delicate forked sub-branches fading out into the storm clouds
  local dx, dy = x1 - x0, y1 - y0
  local bx1, by1 = x0 + dx * 0.36 + 10, y0 + dy * 0.36
  drawStaticBoltPath(bx1, by1, bx1 + 64 * widthMul, by1 + 78 * widthMul, 20 * widthMul, oR, oG, oB, cR, cG, cB, alpha * 0.55, widthMul * 0.58)
  local bx2, by2 = x0 + dx * 0.62 - 8, y0 + dy * 0.62
  drawStaticBoltPath(bx2, by2, bx2 - 52 * widthMul, by2 + 66 * widthMul, 18 * widthMul, oR, oG, oB, cR, cG, cB, alpha * 0.45, widthMul * 0.48)
end

function M.drawScreenStorm(world, player, cam, viewW, viewH, tFrame)
  if not world then return end
  local intensity, wallProg, ashBlend, lightningFrac, isP2, postFade = 0, 0, 0, 0, false, false
  local boss = world.currentBoss
  if boss and not boss.dead and boss.bossId == 5 and boss.actionState == "DEATH_COLLAPSE" and boss.deathStorm and boss.deathStorm.active then
    local ds = boss.deathStorm
    intensity = clamp01(ds.intensity or 0)
    wallProg = clamp01(ds.wallProgress or 0)
    ashBlend = clamp01(ds.ashBlend or 0)
    lightningFrac = clamp01(ds.lightningFrac or 0)
    isP2 = (boss.phase == 2 or (boss.morphProgress or 0) >= 0.5 or boss.isEnraged)
  elseif world.boss5PostDeathStorm and (world.boss5PostDeathStorm.timer or 0) > 0 then
    local ps = world.boss5PostDeathStorm
    local u = clamp01((ps.timer or 0) / max(1, ps.maxTimer or 36))
    intensity = 0.24 * u * u
    wallProg = 1.0
    ashBlend = 1.0
    lightningFrac = 0
    isP2 = not not ps.isP2
    postFade = true
  else
    return
  end
  if intensity <= 0.008 then return end

  local vw = max(1, viewW or 1280)
  local vh = max(1, viewH or 720)
  local fc = tFrame or 0
  local detail = not graphicsQuality.isPerformance()
  local minDim = min(vw, vh)
  local maxDim = max(vw, vh)
  local diagSpan = maxDim * 1.38
  local sandW = 1.0 - ashBlend

  -- Screen-space soft eye centered on hero so player silhouette stays readable in the gale
  local heroSx, heroSy = vw * 0.5, vh * 0.5
  if player and cam and cam.zoom and cam.zoom > 0 then
    heroSx = (player.x - (cam.x or 0)) * cam.zoom
    heroSy = (player.y - (cam.y or 0)) * cam.zoom
  end
  if heroSx < vw * 0.18 then heroSx = vw * 0.18 elseif heroSx > vw * 0.82 then heroSx = vw * 0.82 end
  if heroSy < vh * 0.20 then heroSy = vh * 0.20 elseif heroSy > vh * 0.80 then heroSy = vh * 0.80 end

  vg.push()
  vg.setIdentity()
  vg.setAlpha(1.0)
  vg.setLineCap("round")
  vg.setLineJoin("round")

  -- Layer 1: Radial haze with soft eye centered on hero (never a flat solid fill)
  if not postFade then
    local hazeA = min(0.96, clamp01(intensity * (0.32 + 0.66 * smoothstep(clamp01((wallProg - 0.10) / 0.48)))))
    local r0 = minDim * 0.07
    local r1 = maxDim * 0.76
    if sandW > 0.01 then
      vg.push()
      vg.mulAlpha(hazeA * sandW)
      vg.setFillGradient(setRad(GRADS.stormHazeSand, heroSx, heroSy, r0, heroSx, heroSy, r1))
      vg.fillRect(0, 0, vw, vh)
      vg.setFillGradient(nil)
      vg.pop()
    end
    if ashBlend > 0.01 then
      vg.push()
      vg.mulAlpha(hazeA * ashBlend)
      vg.setFillGradient(setRad(GRADS.stormHazeAsh, heroSx, heroSy, r0, heroSx, heroSy, r1))
      vg.fillRect(0, 0, vw, vh)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end

  -- Layer 2: Volumetric parallax clouds (elliptically scaled radial gradient => zero hard clipped seams!)
  local cloudCount = detail and #STORM_CLOUDS or 10
  local cloudEllSegs = detail and 28 or 20
  local wallEnv = postFade and 1.0 or smoothstep(clamp01(wallProg / 0.42))
  local cloudScale = postFade and (intensity * 1.15) or (intensity * (0.38 + 0.62 * wallEnv))
  for i = 1, cloudCount do
    local cl = STORM_CLOUDS[i]
    local wrapU = ((cl.u + fc * cl.speed + cl.phase) % 1.44) - 0.22
    local frontMask = 1.0
    if not postFade and wallProg < 0.78 then
      local distFront = abs(wrapU - (wallProg * 1.24 - 0.12))
      frontMask = 0.45 + 0.55 * clamp01(1.0 - distFront * 0.95)
    end
    local cx = wrapU * vw
    local cy = cl.v * vh + sin(fc * 0.03 + i * 1.3) * (vh * 0.025)
    local rx = max(8, cl.rx * maxDim * (cl.layer == 1 and 1.05 or 0.94))
    local ry = max(8, cl.ry * minDim * (cl.layer == 1 and 1.18 or 1.06))
    local cA = cl.alpha * cloudScale * frontMask
    if not detail then
      cA = min(0.96, cA * 1.18)
    end
    if cA > 0.015 then
      local squashY = ry / rx
      vg.push()
      vg.translate(cx, cy)
      vg.rotate(WIND_ANG)
      vg.scale(1.0, squashY)
      if sandW > 0.02 then
        vg.push()
        vg.mulAlpha(cA * sandW)
        vg.setFillGradient(setRad(GRADS.stormCloudSand, 0, 0, rx * 0.06, 0, 0, rx))
        vg.fillCircle(0, 0, rx, cloudEllSegs)
        vg.setFillGradient(nil)
        vg.pop()
      end
      if ashBlend > 0.02 then
        vg.push()
        vg.mulAlpha(cA * ashBlend)
        vg.setFillGradient(setRad(GRADS.stormCloudAsh, 0, 0, rx * 0.06, 0, 0, rx))
        vg.fillCircle(0, 0, rx, cloudEllSegs)
        vg.setFillGradient(nil)
        vg.pop()
      end
      vg.pop()
    end
  end

  -- Dry static lightning flashes & jagged atmospheric arcs shifting toward ember-amber in Act 3
  if lightningFrac > 0.01 then
    local lA = lightningFrac * lightningFrac
    local lGrad = isP2 and GRADS.stormLightningF2 or GRADS.stormLightningF1
    local lMix = smoothstep(clamp01((ashBlend - 0.35) / 0.55))
    lerpColor(TMP_COL_A, isP2 and COLS.boltOuterP2 or COLS.boltOuterP1, COLS.boltOuterAsh, lMix)
    lerpColor(TMP_COL_B, isP2 and COLS.boltCoreP2 or COLS.boltCoreP1, COLS.boltCoreAsh, lMix)
    local flashX = vw * 0.58
    local flashY = vh * 0.22
    vg.push()
    vg.mulAlpha(lA * 0.85)
    vg.setFillGradient(setRad(lGrad, flashX, flashY, 12, flashX, flashY, maxDim * 0.52))
    vg.fillRect(0, 0, vw, vh)
    vg.setFillGradient(nil)
    vg.pop()
    drawStaticBolt(vw * 0.66, -12, vw * 0.44, vh * 0.48, TMP_COL_A[1], TMP_COL_A[2], TMP_COL_A[3], TMP_COL_B[1], TMP_COL_B[2], TMP_COL_B[3], lA * 0.90, 1.0)
    if detail then
      drawStaticBolt(vw * 0.28, -10, vw * 0.16, vh * 0.36, TMP_COL_A[1], TMP_COL_A[2], TMP_COL_A[3], TMP_COL_B[1], TMP_COL_B[2], TMP_COL_B[3], lA * 0.68, 0.72)
    end
  end

  -- Mid-layer smooth sinuous wind wisps (soft atmospheric bands, zero harsh wire lines)
  lerpColor(TMP_COL_A, COLS.stormRibbonSandLit, COLS.stormRibbonAshLit, ashBlend)
  lerpColor(TMP_COL_B, COLS.stormRibbonSandMid, COLS.stormRibbonAshMid, ashBlend)
  local ribStep = detail and 1 or 2
  local ribScale = min(1.0, intensity * (postFade and 1.25 or 0.95))
  for i = 1, #STORM_RIBBONS, ribStep do
    local rb = STORM_RIBBONS[i]
    local prog = (rb.u + fc * rb.speed + rb.phase) % 1
    local cx = (prog * 1.44 - 0.22) * vw
    local cy = rb.v * vh + WY * ((prog - 0.5) * 140)
    local halfL = rb.len * 0.58 * (vw < vh and 0.65 or 1.0)
    local phase0 = fc * 0.065 + rb.phase * TAU
    local col = rb.lit and TMP_COL_A or TMP_COL_B
    local rA = ribScale * (rb.lit and 0.13 or 0.10)
    if rA > 0.010 then
      vg.beginPath()
      for k = 0, 6 do
        local u = k / 6
        local off = lerp(-halfL, halfL, u)
        local wv = sin(phase0 + u * TAU * 0.85) * rb.amp * (0.45 + 0.55 * sin(u * PI))
        local px = cx + WX * off + WNX * wv
        local py = cy + WY * off + WNY * wv
        if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
      end
      vg.setStrokeColor(col[1], col[2], col[3], rA * 0.36)
      vg.setLineWidth(rb.w * 3.2 * (0.7 + 0.3 * intensity))
      vg.stroke()
      vg.setStrokeColor(col[1], col[2], col[3], rA * 0.85)
      vg.setLineWidth(rb.w * 0.55 * (0.7 + 0.3 * intensity))
      vg.stroke()
    end
  end

  -- Spinning wind-borne pebbles (convex quads, zero-GC color blend)
  if not postFade and intensity > 0.14 then
    lerpColor(TMP_COL_A, COLS.stormPebbleSand, COLS.stormPebbleAsh, ashBlend)
    local pebStep = detail and 1 or 2
    local pA = clamp01((intensity - 0.14) / 0.50) * 0.80
    for i = 1, #STORM_PEBBLES, pebStep do
      local pb = STORM_PEBBLES[i]
      local prog = (pb.u + fc * pb.speed + pb.phase) % 1
      local px = (prog * 1.36 - 0.18) * vw
      local py = pb.v * vh + WY * ((prog - 0.5) * 180)
      local sz = pb.sz * (0.85 + 0.30 * intensity)
      vg.push()
      vg.translate(px, py)
      vg.rotate(fc * pb.rotSpd + pb.phase * TAU)
      vg.setFillColor(TMP_COL_A[1], TMP_COL_A[2], TMP_COL_A[3], pA)
      QUAD[1], QUAD[2] = -sz * 0.65, -sz * 0.42
      QUAD[3], QUAD[4] =  sz * 0.58, -sz * 0.52
      QUAD[5], QUAD[6] =  sz * 0.72,  sz * 0.38
      QUAD[7], QUAD[8] = -sz * 0.48,  sz * 0.54
      tracePolyN(QUAD, 8)
      vg.fill()
      vg.pop()
    end
  end

  -- Layer 3: Delicate high-speed foreground motion-blur streaks & close sand grains
  lerpColor(TMP_COL_B, COLS.stormRibbonSandLit, COLS.stormRibbonAshLit, ashBlend)
  local fgStep = detail and 1 or 2
  for i = 1, #STORM_FG_STREAKS, fgStep do
    local fg = STORM_FG_STREAKS[i]
    local prog = (fg.u + fc * fg.speed + fg.phase) % 1
    local sx = (prog * 1.38 - 0.19) * vw
    local sy = fg.v * vh + WY * ((prog - 0.5) * diagSpan * 0.18)
    if fg.isGrain then
      vg.setFillColor(TMP_COL_B[1], TMP_COL_B[2], TMP_COL_B[3], intensity * 0.26)
      vg.fillCircle(sx, sy, fg.w * (0.95 + 0.30 * intensity), 6)
    else
      local hl = fg.len * 0.52 * (vw < vh and 0.68 or 1.0)
      vg.setStrokeColor(TMP_COL_B[1], TMP_COL_B[2], TMP_COL_B[3], intensity * 0.13)
      vg.setLineWidth(max(0.9, fg.w * 0.62))
      vg.beginPath()
      vg.moveTo(sx - WX * hl, sy - WY * hl)
      vg.lineTo(sx + WX * hl, sy + WY * hl)
      vg.stroke()
    end
  end

  -- Incandescent embers & volcanic ash flakes awakening during the sand->ash turn & post-fade
  local emberVis = postFade and clamp01(intensity / 0.22) or clamp01((ashBlend - 0.15) / 0.60)
  if emberVis > 0.02 then
    local emStep = detail and 1 or 2
    local emEnv = emberVis * (postFade and 0.90 or min(1.0, intensity * 1.15))
    for i = 1, #STORM_ASH_EMBERS, emStep do
      local em = STORM_ASH_EMBERS[i]
      local prog = (em.phase + fc * em.speed) % 1
      local px = ((em.u + prog * 0.72) % 1.16 - 0.08) * vw
      local py = ((em.v - prog * 0.65) % 1.16 - 0.08) * vh + sin(prog * TAU + i) * em.sway
      local pulse = 0.72 + 0.28 * sin(fc * 0.18 + i * 1.9)
      if em.isAsh then
        vg.setFillColor(PDEATH.ashLit, emEnv * 0.64 * pulse)
        vg.fillEllipse(px, py, em.sz * 1.35, em.sz * 0.68, WIND_ANG + prog * 2.2, 6)
      else
        if detail then
          vg.setFillColor(PDEATH.emberDeep, emEnv * 0.34 * pulse)
          vg.fillCircle(px, py, em.sz * 2.55, 8)
        end
        vg.setFillColor(PDEATH.emberMid, emEnv * 0.92 * pulse)
        vg.fillCircle(px, py, em.sz * 1.15, 6)
        if detail then
          vg.setFillColor(PDEATH.emberHot, emEnv * 0.96 * pulse)
          vg.fillCircle(px, py, em.sz * 0.55, 5)
        end
      end
    end
  end

  vg.setFillGradient(nil)
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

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
  if not canSkip or not boss or boss.bossId ~= 5 or boss.actionState ~= "DEATH_COLLAPSE" or boss.deathSkipping then
    return nil
  end
  local maxT = max(1, boss.deathMaxTimer or 390)
  local elapsed = max(0, maxT - (boss.deathTimer or 0))
  local p = clamp01(boss.deathProgress or (elapsed / maxT))
  if elapsed < 90 or p >= 0.90 then return nil end

  local vw = max(1, viewW or 1280)
  local vh = max(1, viewH or 720)
  local lb = (cam and cam.cinematic and cam.cinematic.letterboxProgress) or 0
  local barH = floor(vh * 0.11 * lb)
  if barH < 24 then return nil end

  local fadeIn = smoothstep(clamp01((elapsed - 90) / 18))
  local fadeOut = 1.0 - smoothstep(clamp01((p - 0.85) / 0.05))
  local pulse = 0.74 + 0.18 * sin((tFrame or 0) * 0.07)
  local alpha = fadeIn * fadeOut * pulse
  if alpha <= 0.02 then return nil end

  local labelKey = isTouch and "match.bossIntro.skipTouch" or "match.bossIntro.skipDesktop"
  local label = (i18n and i18n.t) and i18n.t(labelKey) or (isTouch and "TOCAR PARA PULAR" or "[ESPAÇO] PULAR")
  local font = theme.font("cinzel", isTouch and 11 or 11.5, 700)
  local textW = font:getWidth(label)
  local pillH = min(barH - 10, isTouch and 30 or 28)
  local pillW = textW + 26
  local rightMargin = (vw < vh) and 14 or 22
  local px = floor(vw - rightMargin - pillW)
  local py = floor(vh - barH * 0.5 - pillH * 0.5)

  local lg = love.graphics
  local prevFont = lg.getFont()
  lg.setColor(0.07, 0.04, 0.07, 0.78 * alpha)
  theme.drawChamferRect("fill", px, py, pillW, pillH, 5)
  lg.setLineWidth(1.0)
  lg.setColor(0.85, 0.69, 0.42, 0.54 * alpha)
  theme.drawChamferRect("line", px, py, pillW, pillH, 5)
  lg.setFont(font)
  lg.setColor(0.93, 0.89, 0.80, 0.94 * alpha)
  lg.printf(label, px, py + (pillH - font:getHeight()) * 0.5, pillW, "center")
  if prevFont then lg.setFont(prevFont) end
  lg.setColor(1, 1, 1, 1)

  SKIP_HIT_RECT.x = px - 10
  SKIP_HIT_RECT.y = py - 10
  SKIP_HIT_RECT.w = pillW + 20
  SKIP_HIT_RECT.h = pillH + 20
  SKIP_HIT_RECT.active = true
  return SKIP_HIT_RECT
end

return M
