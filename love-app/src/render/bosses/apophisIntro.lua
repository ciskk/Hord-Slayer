-- Boss 5: Apófis, o Devorador das Dunas — 5-Act Sand Breach SPAWN_INTRO (540 frames / 9.0s)
-- Zero-GC module choreographing:
--   Act 0 (0.000..0.320): Aproximação Subterrânea Discreta (câmera aberta herói+rastro, 1->2 ondas, barbatana breve)
--   Act 1 (0.320..0.470): Espiral Sísmica Curta -> Funil de Colapso -> Domo de Pressão Rachado
--   Act 2 (0.470..0.675): Irrupção em Dois Tempos com Peso, Cascata de Areia, Lanças & Pedregulhos c/ Pouso
--   Act 3 (0.675..0.890): Destravar Presas -> Recuo + Banner -> Rugido Sísmico (arcos crescentes + bafo)
--   Act 4 (0.890..1.000): Desenrolar de Combate & Convergência Exata para CHASE (coil_s, cratera fecha)

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local mats = require("src.render.bosses.apophisMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local abs = math.abs
local max = math.max
local min = math.min
local sqrt = math.sqrt
local atan2 = math.atan2
local PI = math.pi
local TAU = PI * 2

local SEG_COUNT = mats.SEG_COUNT
local SEG_RADII = mats.SEG_RADII
local SEG_SPACINGS = mats.SEG_SPACINGS
local P1 = mats.PALS.p1
local PSAND = mats.PALS.sand
local GRADS = mats.GRADS
local POLY_PENT = mats.POLY.PENT
local POLY_TRI = mats.POLY.TRI

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local setRad = mats.setRad
local drawBeveledPlate = mats.drawBeveledPlate

M.CRATER_Y = 58
M.INTRO_DURATION = 540
M.ACT0_END = 0.320
M.ACT1_END = 0.470
M.ACT2_END = 0.675
M.ACT3_END = 0.890
M.DOME_START = 0.430
M.JAW_UNLOCK_START = 0.625
M.ROAR_START = 0.745

local BODY_PARTS = nil

function M.bindParts(parts)
  BODY_PARTS = parts
end

function M.getParts()
  return BODY_PARTS
end

local function seg(p, a, b)
  if b <= a then return (p >= b) and 1 or 0 end
  return clamp01((p - a) / (b - a))
end

-- Pre-allocated zero-GC scratch buffers
local INTRO_SEGS = {}
local TARGET_COIL_SEGS = {}
for i = 1, SEG_COUNT do
  INTRO_SEGS[i] = {
    x = 0, y = 0, z = 0, angle = 0,
    radius = SEG_RADII[i] or 16, spacing = SEG_SPACINGS[i] or 18,
    submerged = false, sx = 0, sy = 0, tx = 1, ty = 0, nx = 0, ny = 1, segDist = 18, depth = 0,
  }
  TARGET_COIL_SEGS[i] = {
    x = 0, y = 0, z = 0, angle = 0,
    radius = SEG_RADII[i] or 16, spacing = SEG_SPACINGS[i] or 18,
    submerged = false, sx = 0, sy = 0, tx = 1, ty = 0, nx = 0, ny = 1, segDist = 18, depth = 0,
  }
end

local SPIRAL_TRAIL = {}
for i = 1, 12 do
  SPIRAL_TRAIL[i] = { x = 0, y = 0, r = 24 }
end

local APPROACH_TRAIL = {}
for i = 1, 18 do
  APPROACH_TRAIL[i] = { x = 0, y = 0, r = 18, age = 0 }
end

local DOME_SLABS = {
  { ox = -18, oy =  2, w = 24, h = 11, tilt = -0.58, lift = 14 },
  { ox =   2, oy = -4, w = 26, h = 12, tilt =  0.14, lift = 18 },
  { ox =  20, oy =  3, w = 22, h = 10, tilt =  0.62, lift = 13 },
}

local DOME_JETS = {
  { ox = -18, h = 38, vx = -10, phase = 0.05, rate = 0.09, w = 2.0 },
  { ox =  -9, h = 54, vx =  -5, phase = 0.36, rate = 0.11, w = 2.2 },
  { ox =  -1, h = 62, vx =   1, phase = 0.68, rate = 0.10, w = 2.4 },
  { ox =   7, h = 50, vx =   6, phase = 0.18, rate = 0.12, w = 2.1 },
  { ox =  15, h = 42, vx =  10, phase = 0.52, rate = 0.09, w = 1.9 },
  { ox =  22, h = 34, vx =  13, phase = 0.84, rate = 0.10, w = 1.8 },
}

local MAW_SAND_GRAINS = {
  { ox = -11, oy =  6, vx =  -8, drop = 34, sz = 2.1, phase = 0.08, rate = 0.070 },
  { ox =  -5, oy =  8, vx =  -3, drop = 42, sz = 2.4, phase = 0.42, rate = 0.062 },
  { ox =   0, oy = 10, vx =   1, drop = 48, sz = 2.2, phase = 0.74, rate = 0.076 },
  { ox =   5, oy =  8, vx =   4, drop = 40, sz = 2.5, phase = 0.21, rate = 0.065 },
  { ox =  10, oy =  6, vx =   9, drop = 32, sz = 1.9, phase = 0.56, rate = 0.074 },
  { ox =   2, oy =  4, vx =  -5, drop = 36, sz = 1.8, phase = 0.89, rate = 0.068 },
}

local LANCE_DUST_SEGS = { 3, 5, 8, 11 }

local INTRO_CRATER = {
  x = 0, y = 0, rx = 72, ry = 30,
  open = 0, targetOpen = 0,
  pitRx = 0, pitRy = 0,
  slumpRx = 0, slumpRy = 0,
  burstEnergy = 0, collapseVel = 0,
  morph = 0,
}

local CRATER_SLOT = {
  x = 0, y = 0, rx = 44, ry = 18, pocketBot = 200, slumpRx = 64,
  lipX = {0,0,0,0,0,0,0,0,0,0}, lipY = {0,0,0,0,0,0,0,0,0,0},
}
local INTRO_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0, lanceGust = 0 }
local COIL_OPTS = { x = 0, y = 0, facing = 1, phase = 0 }
local INTRO_CTX = { jawOpen = 0, fc = 0, faceSign = 1 }

local function introCraterMaskCb()
  BODY_PARTS.traceCraterClipMask(CRATER_SLOT)
end

local function renderIntroWormCb()
  BODY_PARTS.drawWormBody(INTRO_SEGS, 0.0, INTRO_CTX.jawOpen, INTRO_CTX.fc, false, false, 0.0, INTRO_CTX.faceSign, INTRO_BODY_OPTS)
end

-- 14 deterministic sandstone boulders & splinters blasted upward in Act 2
local BREACH_BOULDERS = {
  { ang = -2.76, dist = 126, h = 110, sz = 12.0, rot = -2.3, delay = 0.00 },
  { ang = -2.36, dist = 102, h = 142, sz = 13.8, rot = -1.7, delay = 0.03 },
  { ang = -1.98, dist =  78, h = 158, sz = 10.5, rot =  2.4, delay = 0.06 },
  { ang = -1.20, dist =  80, h = 154, sz = 12.4, rot = -1.9, delay = 0.02 },
  { ang = -0.80, dist = 108, h = 138, sz = 14.2, rot =  2.1, delay = 0.05 },
  { ang = -0.36, dist = 132, h = 104, sz = 10.8, rot =  1.8, delay = 0.09 },
  { ang = -2.54, dist =  86, h =  84, sz =  7.6, rot =  3.0, delay = 0.13 },
  { ang = -0.60, dist =  90, h =  90, sz =  8.2, rot = -2.8, delay = 0.11 },
  { ang = -1.60, dist =  48, h = 166, sz =  8.8, rot =  2.5, delay = 0.04 },
  { ang = -2.92, dist = 118, h =  76, sz =  9.2, rot = -1.5, delay = 0.15 },
  { ang = -2.14, dist = 136, h =  96, sz =  6.8, rot = -3.4, delay = 0.08 },
  { ang = -1.00, dist = 138, h =  94, sz =  6.4, rot =  3.2, delay = 0.10 },
  { ang = -0.22, dist = 104, h =  68, sz =  7.0, rot =  2.6, delay = 0.16 },
  { ang = -2.84, dist =  68, h = 122, sz =  7.2, rot = -2.7, delay = 0.07 },
}

-- 6 deterministic ochre dust plumes erupting around crater mouth in Act 2A
local BREACH_PLUME_PUFFS = {
  { ox = -38, oy =  6, vx = -34, h = 58, rx = 38, ry = 24, delay = 0.00 },
  { ox = -18, oy =  2, vx = -18, h = 84, rx = 44, ry = 28, delay = 0.04 },
  { ox =   2, oy =  0, vx =   4, h = 92, rx = 48, ry = 30, delay = 0.02 },
  { ox =  22, oy =  3, vx =  22, h = 78, rx = 42, ry = 26, delay = 0.06 },
  { ox =  40, oy =  7, vx =  36, h = 54, rx = 36, ry = 22, delay = 0.08 },
  { ox =   0, oy = 10, vx =  -6, h = 44, rx = 56, ry = 26, delay = 0.00 },
}

-- 8 soft sand/dust breath clouds expelled along headAng cone during Act 3B roar
local ROAR_BREATH_PUFFS = {
  { ang = -0.40, r0 = 26, dist = 112, rx = 28, ry = 18, drop = 18, delay = 0.02, a = 0.48 },
  { ang = -0.14, r0 = 28, dist = 148, rx = 34, ry = 22, drop = 20, delay = 0.00, a = 0.56 },
  { ang =  0.10, r0 = 26, dist = 156, rx = 36, ry = 22, drop = 24, delay = 0.06, a = 0.54 },
  { ang =  0.34, r0 = 24, dist = 122, rx = 28, ry = 18, drop = 26, delay = 0.10, a = 0.46 },
  { ang = -0.26, r0 = 36, dist = 132, rx = 24, ry = 16, drop = 14, delay = 0.16, a = 0.42 },
  { ang =  0.02, r0 = 38, dist = 168, rx = 32, ry = 20, drop = 22, delay = 0.18, a = 0.46 },
  { ang =  0.24, r0 = 34, dist = 136, rx = 26, ry = 16, drop = 26, delay = 0.22, a = 0.42 },
  { ang =  0.48, r0 = 24, dist = 102, rx = 22, ry = 14, drop = 28, delay = 0.14, a = 0.38 },
}

-- 10 short tapered grit streaks expelled inside ±34° cone along headAng (never straight rays into banner!)
local ROAR_GRIT_STREAKS = {
  { ang = -0.52, r0 = 28, len = 26, dist = 102, w = 2.0, delay = 0.02, drop = 14, lit = true  },
  { ang = -0.34, r0 = 30, len = 34, dist = 128, w = 2.4, delay = 0.08, drop = 16, lit = false },
  { ang = -0.18, r0 = 32, len = 38, dist = 148, w = 2.6, delay = 0.00, drop = 18, lit = true  },
  { ang = -0.04, r0 = 30, len = 40, dist = 158, w = 2.8, delay = 0.12, drop = 20, lit = true  },
  { ang =  0.10, r0 = 32, len = 36, dist = 152, w = 2.4, delay = 0.05, drop = 22, lit = false },
  { ang =  0.24, r0 = 28, len = 32, dist = 134, w = 2.2, delay = 0.16, drop = 24, lit = true  },
  { ang =  0.38, r0 = 26, len = 28, dist = 118, w = 2.0, delay = 0.10, drop = 26, lit = false },
  { ang =  0.54, r0 = 24, len = 22, dist =  98, w = 1.8, delay = 0.20, drop = 28, lit = true  },
  { ang = -0.24, r0 = 36, len = 24, dist = 124, w = 1.9, delay = 0.24, drop = 16, lit = true  },
  { ang =  0.16, r0 = 36, len = 26, dist = 130, w = 1.9, delay = 0.26, drop = 22, lit = false },
}

-- Returns act index (0..4), craterOpen, jawOpen, isSubmerged for tests & audio cues
function M.getActInfo(p)
  local u = clamp01(p or 0)
  if u < M.ACT0_END then
    return 0, 0.0, 0.0, true
  elseif u < M.ACT1_END then
    local cOpen = (u < 0.380) and 0 or smoothstep(seg(u, 0.380, M.ACT1_END)) * 0.28
    return 1, cOpen, 0.0, true
  elseif u < M.ACT2_END then
    local cOpen
    if u < 0.540 then
      local eu = seg(u, M.ACT1_END, 0.540)
      cOpen = lerp(0.28, 1.0, eu) + sin(eu * PI) * 0.12
    else
      cOpen = 1.0
    end
    local jaw = smoothstep(seg(u, M.JAW_UNLOCK_START, M.ACT2_END)) * 0.24
    return 2, cOpen, jaw, false
  elseif u < M.ACT3_END then
    local jaw
    if u < M.ROAR_START then
      jaw = lerp(0.24, 1.0, smoothstep(seg(u, M.ACT2_END, M.ROAR_START - 0.005)))
    else
      jaw = 1.0
    end
    return 3, 1.0, jaw, false
  else
    local closeU = seg(u, 0.905, 1.000)
    local cOpen = max(0, 1.0 - smoothstep(closeU))
    local jaw = lerp(1.0, 0.56, smoothstep(seg(u, M.ACT3_END, 1.000)))
    return 4, cOpen, jaw, false
  end
end

-- Helper resolving deterministic breach anchor (falls back to e.x/e.y for stateless mocks)
local function getBreachAnchor(e)
  local bx = (e and e.introBreachX ~= nil) and e.introBreachX or ((e and e.x) or 0)
  local by = (e and e.introBreachY ~= nil) and e.introBreachY or ((e and e.y) or 0)
  return bx, by
end

-- Deterministic curved subterranean approach path during Act 0 (zero-GC)
function M.evalApproachPosition(e, u0)
  local bx, by = getBreachAnchor(e)
  local faceSign = (e and e.facing == -1) and -1 or 1
  local sx = (e and e.introStartX ~= nil) and e.introStartX or (bx - faceSign * 260)
  local sy = (e and e.introStartY ~= nil) and e.introStartY or (by + 18)
  local cu = clamp01(u0 or 0)
  local travelU = smoothstep(clamp01(cu / 0.88))
  local dx = bx - sx
  local dy = by - sy
  local dist = max(1, sqrt(dx * dx + dy * dy))
  local px = -dy / dist
  local py = dx / dist
  local wAmp = min(34, dist * 0.12) * ((faceSign == -1) and 1 or -1)

  local weave = sin(travelU * PI * 1.55) * (1 - travelU) * wAmp
  local cx = lerp(sx, bx, travelU) + px * weave
  local cy = lerp(sy, by, travelU) + py * weave

  local tNext = min(1.0, travelU + 0.015)
  local weaveNext = sin(tNext * PI * 1.55) * (1 - tNext) * wAmp
  local nx = lerp(sx, bx, tNext) + px * weaveNext
  local ny = lerp(sy, by, tNext) + py * weaveNext
  local ang
  if (nx - cx) * (nx - cx) + (ny - cy) * (ny - cy) > 1e-4 then
    ang = atan2(ny - cy, nx - cx)
  else
    ang = atan2(dy, dx)
  end

  local intensity = smoothstep(clamp01(cu / 0.84))
  local sinkAlpha
  if cu <= 0.84 then
    sinkAlpha = clamp01(cu / 0.08)
  else
    sinkAlpha = 1.0 - smoothstep(seg(cu, 0.84, 0.98))
  end
  return cx, cy, ang, intensity, sinkAlpha
end

-- Responsive dynamic camera framing across all 5 acts (Desktop 1280x720 & Mobile 390x844)
-- Act 0 pulls back to keep both the hero and the distant sand ripple in frame.
function M.getIntroFraming(boss, baseZoom, viewW, viewH, player)
  local bz = baseZoom or 1.0
  local vw = viewW or 1280
  local vh = viewH or 720
  local isPortrait = (vh > vw)
  local isCompactH = (not isPortrait) and (vh < 520)
  local introMax = max(1, (boss and boss.introDuration) or M.INTRO_DURATION)
  local p = clamp01(1.0 - (((boss and boss.introTimer) or 0) / introMax))
  local bx, by = getBreachAnchor(boss)
  local faceSign = (boss and boss.facing == -1) and -1 or 1
  local px = (player and player.x) or (boss and boss.introPlayerX) or (bx - faceSign * 185)
  local py = (player and player.y) or (boss and boss.introPlayerY) or (by + 30)

  local zAct0Start = isPortrait and 0.84 or (isCompactH and 0.78 or 0.84)
  local zAct0End   = isPortrait and 0.88 or (isCompactH and 0.82 or 0.89)
  local zAct1End   = isPortrait and 0.96 or (isCompactH and 0.94 or 1.04)
  local zAct2 = isPortrait and 0.90 or (isCompactH and 0.80 or 0.86)
  local zAct3 = isPortrait and 0.86 or (isCompactH and 0.76 or 0.82)
  local fAct2 = isPortrait and -40  or (isCompactH and -68  or -62)
  local fAct3 = isPortrait and -36  or (isCompactH and -62  or -58)
  local heroBias = isPortrait and 0.14 or 0.22

  if p < M.ACT0_END then
    local u0 = seg(p, 0.000, M.ACT0_END)
    local cx, cy = M.evalApproachPosition(boss, u0)
    local crestY = cy + M.CRATER_Y * 0.5
    local wCrest = lerp(0.36, 0.62, smoothstep(u0))
    local fx = lerp(px, cx, wCrest)
    local fy = lerp(py, crestY, wCrest) + 12
    local zBase0 = lerp(zAct0Start, zAct0End, u0)
    local spanX = abs(px - cx) + (isPortrait and 170 or 260)
    local spanY = abs(py - crestY) + (isPortrait and 240 or 210)
    local fitSpanW = max(0.55 * bz, (vw - 28) / max(320, spanX))
    local fitSpanH = max(0.55 * bz, (vh - 80) / max(300, spanY))
    local targetZoom = max(0.4, min(bz * zBase0, fitSpanW, fitSpanH))
    return targetZoom, fx, fy
  end

  local zoomMult
  local focusX
  local focusOffY
  local targetX1 = lerp(bx, px, heroBias)
  if p < M.ACT1_END then
    local u1 = smoothstep(seg(p, M.ACT0_END, M.ACT1_END))
    zoomMult = lerp(zAct0End, zAct1End, u1)
    local cxEnd, cyEnd = M.evalApproachPosition(boss, 1.0)
    local fx0 = lerp(px, cxEnd, 0.62)
    local fy0 = lerp(py, cyEnd + M.CRATER_Y * 0.5, 0.62) + 12
    focusX = lerp(fx0, targetX1, u1)
    return max(0.4, min(bz * zoomMult, max(0.4, (vw - 32) / 360), max(0.4, (vh - 48) / 330))),
      focusX, lerp(fy0, by + 34, u1)
  elseif p < M.ACT2_END then
    local u2 = smoothstep(seg(p, M.ACT1_END, M.ACT2_END))
    zoomMult = lerp(zAct1End, zAct2, u2)
    focusX = targetX1
    focusOffY = lerp(34, fAct2, u2)
  elseif p < M.ACT3_END then
    local u3 = smoothstep(seg(p, M.ACT2_END, M.ACT3_END))
    zoomMult = lerp(zAct2, zAct3, u3)
    focusX = targetX1
    focusOffY = lerp(fAct2, fAct3, u3)
  else
    local u4 = smoothstep(seg(p, M.ACT3_END, 1.000))
    zoomMult = lerp(zAct3, 1.00, u4)
    focusX = lerp(targetX1, bx, u4)
    focusOffY = lerp(fAct3, 0, u4)
  end

  local fitW = max(0.4, (vw - 32) / 360)
  local fitH = max(0.4, (vh - 48) / 330)
  local targetZoom = max(0.4, min(bz * zoomMult, fitW, fitH))
  return targetZoom, focusX, by + focusOffY
end

-- Two-stage heavy emergence curve:
--   drill tip breach -> brief crust friction pause -> colossal heave (+8% overshoot) -> heavy settle
local function evalTwoStageRise(u2)
  local u = clamp01(u2 or 0)
  if u < 0.24 then
    return smoothstep(u / 0.24) * 0.29
  elseif u < 0.32 then
    return lerp(0.29, 0.33, (u - 0.24) / 0.08)
  elseif u < 0.78 then
    local t = (u - 0.32) / 0.46
    return lerp(0.33, 1.08, 1.0 - (1.0 - t) ^ 2.6)
  else
    local t = (u - 0.78) / 0.22
    return lerp(1.08, 1.00, smoothstep(t))
  end
end

-- Computes the majestic king-cobra S-curve emergence pose for Acts 2 & 3
-- Anchors ground crossing at uGround=0.54 (seg 9, r=29 => pitRx ~39..48px) and leans head into 3/4 strike profile
local function buildTowerPose(outSegs, ex, crY, faceSign, riseFrac, neckArch, recoilAmt, roarReach, fc, isShaped)
  local rClamped = clamp01(riseFrac)
  local easeRise = isShaped and riseFrac or (1 - (1 - rClamped) * (1 - rClamped) * (1 - rClamped))
  local easeEnv = isShaped and rClamped or easeRise
  local punchLean = isShaped and clamp01(rClamped / 0.55) or 1.0
  local overWhip = (isShaped and riseFrac > 1.0) and ((riseFrac - 1.0) * 14.0) or 0.0
  local headZMax = lerp(-28, 142, easeRise) - recoilAmt * 14
  local sway = sin(fc * 0.08) * (4.0 * easeEnv)
  local sCurveAmp = (32 + recoilAmt * 8 + overWhip * 0.55) * lerp(0.28, 1.0, punchLean)
  local arch = neckArch or 0
  local reach = roarReach or 0
  local fwdAmt = arch * 18 + reach * 18
  local dropAmt = arch * 26 + reach * 28

  for i = 1, SEG_COUNT do
    local s = outSegs[i]
    local u = (i - 1) / (SEG_COUNT - 1)
    local neckT = max(0, 1.0 - u / 0.36)
    local neckHook = neckT * neckT
    local neckDropT = neckHook * (neckT ^ 0.3)

    local zVal
    if u <= 0.54 then
      local v = u / 0.54
      zVal = lerp(headZMax, 0, v * 0.86 + v * v * 0.14) - neckDropT * dropAmt * easeEnv
    else
      local v = (u - 0.54) / 0.46
      zVal = lerp(0, -74, v)
    end

    local sCurve = sin((u - 0.54) * 5.65) * sCurveAmp
    local backTaper = (u > 0.54) and max(0.32, 1.0 - ((u - 0.54) / 0.46) * 0.68) or 1.0
    local leanX = ((1 - u) * (14 - recoilAmt * 12 + overWhip * 0.65) + neckHook * fwdAmt * easeEnv) * lerp(0.25, 1.0, punchLean)
    local swayX = (1 - u) * sway

    s.x = ex + (sCurve * backTaper + leanX * backTaper + swayX * backTaper) * faceSign
    s.y = crY - 11 + u * 21
    s.z = zVal
    s.radius = SEG_RADII[i]
    s.spacing = SEG_SPACINGS[i] or 18
    s.submerged = (zVal < -12)
  end
  BODY_PARTS.recomputeProjectedChain(outSegs)
  for i = 1, SEG_COUNT do
    outSegs[i].angle = atan2(outSegs[i].ty, outSegs[i].tx)
  end
end

-- Computes dynamic granular crater state directly from INTRO_SEGS (zero-GC)
local function syncIntroCrater(ex, crY, p, act, craterOpen, fCount)
  INTRO_CRATER.x = ex
  INTRO_CRATER.y = crY
  INTRO_CRATER.rx = 72
  INTRO_CRATER.ry = 30
  INTRO_CRATER.open = clamp01(craterOpen)
  INTRO_CRATER.targetOpen = (act < 4 or p < 0.945) and 1.0 or 0.0
  INTRO_CRATER.morph = 0

  local tgtPitRx = BODY_PARTS.computeCraterTargetAperture(INTRO_SEGS, INTRO_CRATER, 72)
  local burstE = 0
  local collapseV = 0
  local pitRx = 0
  local slumpRx = 0

  if act == 2 then
    if p < 0.555 then
      local eu = smoothstep(seg(p, M.ACT1_END, 0.550))
      burstE = 1.0 - smoothstep(seg(p, 0.485, 0.600))
      local eruptR = lerp(16, 48, eu)
      pitRx = min(62, max(eruptR, tgtPitRx))
      collapseV = 0.14
    else
      burstE = max(0, 1.0 - smoothstep(seg(p, 0.485, 0.600)))
      pitRx = (tgtPitRx > 0) and tgtPitRx or 44
      collapseV = 0.24 + 0.12 * sin(fCount * 0.08)
    end
    slumpRx = min(98, max(pitRx * 1.48 + burstE * 14, pitRx + 18))
  elseif act == 3 then
    if p >= M.ROAR_START and p <= 0.840 then
      burstE = 0.34 * (1.0 - seg(p, M.ROAR_START, 0.840))
    end
    pitRx = (tgtPitRx > 0) and tgtPitRx or 44
    collapseV = 0.28 + 0.14 * sin(fCount * 0.08)
    slumpRx = min(98, max(pitRx * 1.48 + burstE * 14, pitRx + 18))
  else
    local closeFade = 1.0 - smoothstep(seg(p, 0.930, 0.972))
    local rawPit = (tgtPitRx > 0) and tgtPitRx or (34 * closeFade)
    pitRx = rawPit * closeFade
    if p < 0.972 then
      collapseV = lerp(0.32, 0.85, seg(p, M.ACT3_END, 0.960))
      slumpRx = min(98, max(pitRx * 1.48 + 10, pitRx + 16))
    else
      local settleU = smoothstep(seg(p, 0.972, 1.000))
      collapseV = lerp(0.85, 0.0, settleU)
      slumpRx = lerp(38, 0, settleU)
    end
  end

  if pitRx < 1.2 then pitRx = 0 end
  if slumpRx < 1.8 then slumpRx = 0 end
  INTRO_CRATER.pitRx = pitRx
  INTRO_CRATER.pitRy = pitRx * 0.42
  INTRO_CRATER.slumpRx = slumpRx
  INTRO_CRATER.slumpRy = slumpRx * 0.44
  INTRO_CRATER.burstEnergy = burstE
  INTRO_CRATER.collapseVel = collapseV
end

-- Draws organic granular sand collapse funnel at end of Act 1 (zero concentric rings!)
local function drawCollapseFunnel(cx, cy, u, fc)
  local eu = smoothstep(u)
  local pitRx = lerp(0, 14, eu)
  INTRO_CRATER.x = cx
  INTRO_CRATER.y = cy
  INTRO_CRATER.rx = 72
  INTRO_CRATER.ry = 30
  INTRO_CRATER.open = max(0.05, eu * 0.42)
  INTRO_CRATER.targetOpen = 1.0
  INTRO_CRATER.pitRx = pitRx
  INTRO_CRATER.pitRy = pitRx * 0.42
  INTRO_CRATER.slumpRx = lerp(24, 62, eu)
  INTRO_CRATER.slumpRy = INTRO_CRATER.slumpRx * 0.44
  INTRO_CRATER.burstEnergy = 0
  INTRO_CRATER.collapseVel = lerp(0.35, 1.0, eu)
  INTRO_CRATER.morph = 0

  BODY_PARTS.drawCraterBack(cx, cy, 72, 30, INTRO_CRATER.open, 0.0, fc, INTRO_CRATER)
  BODY_PARTS.drawCraterFront(cx, cy, 72, 30, INTRO_CRATER.open, 0.0, fc, INTRO_CRATER)

  -- 5 short irregular radial tension fissures pulling toward epicenter
  vg.push()
  vg.setLineJoin("bevel")
  vg.setLineCap("round")
  vg.setStrokeColor(PSAND.crack, 0.56 + 0.30 * eu)
  vg.setLineWidth(1.6 + eu * 0.8)
  vg.beginPath()
  for i = 0, 4 do
    local a = i * 1.24 + 0.28
    local ca, sa = cos(a), sin(a)
    local r0 = max(6, pitRx * 0.90)
    local r1 = lerp(20, 56 + (i % 3) * 10, eu)
    local mid = (r0 + r1) * 0.52
    local jit = ((i % 2 == 0) and 1 or -1) * 0.14
    vg.moveTo(cx + ca * r0, cy + sa * r0 * 0.42)
    vg.lineTo(cx + cos(a + jit) * mid, cy + sin(a + jit) * mid * 0.44)
    vg.lineTo(cx + ca * r1, cy + sa * r1 * 0.46)
  end
  vg.stroke()
  vg.pop()
end

-- Draws volumetric ochre dust plume billowing upward during Act 2A breach (p = 0.25..0.44)
local function drawBreachDustPlume(cx, cy, du, detail)
  if du <= 0.01 or du >= 1.0 then return end
  local segDust = detail and 16 or 10
  vg.push()
  for i = 1, #BREACH_PLUME_PUFFS, detail and 1 or 2 do
    local pf = BREACH_PLUME_PUFFS[i]
    local lu = seg(du, pf.delay, min(1.0, pf.delay + 0.88))
    if lu > 0.01 and lu < 0.99 then
      local ease = 1 - (1 - lu) * (1 - lu)
      local env = sin(lu * PI)
      local px = cx + pf.ox + pf.vx * ease
      local py = cy + pf.oy - ease * pf.h
      local prx = pf.rx * (0.68 + 0.62 * ease)
      local pry = pf.ry * (0.66 + 0.54 * ease)
      vg.push()
      vg.mulAlpha(env * 0.72)
      vg.setFillGradient(setRad(GRADS.craterDustPlumeF1, px, py, 2, px, py, prx))
      vg.fillEllipse(px, py, prx, pry, 0, segDust)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end
  vg.pop()
end

-- Draws cracked pressure dome with outward-tilting sandstone slabs & thin vertical sand jets (p=0.430..0.470)
local function drawPressureDome(cx, cy, du, fc, detail)
  local eu = smoothstep(clamp01(du))
  if eu <= 0.01 then return end
  local domeRx = lerp(18, 44, eu)
  local domeRy = lerp(8, 22, eu)
  local domeLift = lerp(2, 16, eu)
  local jitX = sin(fc * 2.4) * (1.2 + eu * 1.8)
  local jitY = cos(fc * 2.9) * (0.8 + eu * 1.0)
  local dx = cx + jitX
  local dy = cy - domeLift * 0.45 + jitY

  vg.push()
  vg.setLineJoin("bevel")
  vg.setLineCap("round")

  -- 1. Soft dark shadow ring beneath swollen crust + sandy dome body
  vg.setFillColor(PSAND.lipDark, 0.50 * eu)
  vg.fillEllipse(dx, cy + 4, domeRx * 1.22, domeRy * 0.68 + 6, 0, detail and 18 or 12)
  vg.setFillColor(PSAND.lipShade, 0.94)
  vg.fillEllipse(dx, dy, domeRx, domeRy * 0.86, 0, detail and 18 or 12)
  vg.setFillColor(PSAND.lipMid, 0.88)
  vg.fillEllipse(dx - 3, dy - 2.5, domeRx * 0.78, domeRy * 0.62, 0, detail and 14 or 10)

  -- 2. Three outward-tilting sandstone slabs cracking apart at the apex
  for i = 1, #DOME_SLABS do
    local sl = DOME_SLABS[i]
    local sx = dx + sl.ox * (0.72 + 0.42 * eu)
    local sy = cy + sl.oy - sl.lift * eu
    local hw, hh = sl.w * 0.5, sl.h * 0.5
    vg.push()
    vg.translate(sx, sy)
    vg.rotate(sl.tilt * eu)
    POLY_PENT[1], POLY_PENT[2] = -hw, hh
    POLY_PENT[3], POLY_PENT[4] = -hw * 0.82, -hh * 0.75
    POLY_PENT[5], POLY_PENT[6] = -hw * 0.08, -hh * 1.15
    POLY_PENT[7], POLY_PENT[8] =  hw * 0.88, -hh * 0.30
    POLY_PENT[9], POLY_PENT[10] = hw * 0.94, hh * 0.82
    POLY_TRI[1], POLY_TRI[2] = -hw * 0.08, -hh * 1.15
    POLY_TRI[3], POLY_TRI[4] =  hw * 0.88, -hh * 0.30
    POLY_TRI[5], POLY_TRI[6] =  hw * 0.94, hh * 0.82
    drawBeveledPlate(POLY_PENT, 10, (i == 2) and P1.mid or PSAND.lipMid, POLY_TRI, 6, PSAND.lipDark, 0.58, P1.ink, 1.5, PSAND.lipLit, 3, 5)
    vg.pop()
  end

  -- 3. Dark branching apex pressure cracks glowing warm ochre inside
  vg.setStrokeColor(PSAND.crack, 0.78 * eu)
  vg.setLineWidth(1.8 + eu * 1.1)
  vg.beginPath()
  vg.moveTo(dx - 22 * eu, dy + 4); vg.lineTo(dx - 5, dy - 7 * eu); vg.lineTo(dx + 12 * eu, dy + 2)
  vg.moveTo(dx - 5, dy - 7 * eu); vg.lineTo(dx + 3, dy - 16 * eu)
  vg.moveTo(dx - 11 * eu, dy - 1); vg.lineTo(dx - 16 * eu, dy - 11 * eu)
  vg.stroke()

  -- 4. Thin vertical sand/dust jets spurting upward through the pressure cracks
  local jetStep = detail and 1 or 2
  for i = 1, #DOME_JETS, jetStep do
    local jt = DOME_JETS[i]
    local age = ((fc * jt.rate + jt.phase) % 1)
    local env = sin(age * PI) * eu
    if env > 0.06 then
      local jx0 = dx + jt.ox * (0.65 + 0.35 * eu)
      local jy0 = dy - 4
      local jx1 = jx0 + jt.vx * age
      local jy1 = jy0 - jt.h * age * (0.65 + 0.35 * eu)
      vg.setStrokeColor(PSAND.dustLit, 0.72 * env)
      vg.setLineWidth(jt.w * (1.0 - age * 0.45))
      vg.beginPath()
      vg.moveTo(lerp(jx0, jx1, max(0, age - 0.32)), lerp(jy0, jy1, max(0, age - 0.32)))
      vg.lineTo(jx1, jy1)
      vg.stroke()
      vg.setFillColor(PSAND.lipLit, 0.85 * env)
      vg.fillCircle(jx1, jy1, max(1.0, jt.w * 0.85), 5)
    end
  end

  vg.pop()
end

-- Draws 14 sandstone boulder shards arcing skyward + landing dust puffs for the 6 largest slabs
local function drawBreachBoulders(cx, cy, bu, detail)
  if bu <= 0.01 or bu >= 1.0 then return end
  local segDust = detail and 10 or 7
  vg.push()
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")
  for i = 1, #BREACH_BOULDERS do
    local b = BREACH_BOULDERS[i]
    local lu = clamp01((bu - b.delay) / max(0.25, 1.0 - b.delay))
    if lu > 0.02 and lu < 0.98 then
      local px = cx + cos(b.ang) * (b.dist * lu)
      local py = cy + sin(b.ang) * (b.dist * 0.32 * lu) - sin(lu * PI) * b.h
      local sz = b.sz * (1.0 - lu * 0.22)
      local alpha = min(1.0, (1.0 - lu * 0.85) * 1.4)
      vg.push()
      vg.translate(px, py)
      vg.rotate(b.rot * lu * 2.1)
      vg.mulAlpha(alpha)
      local hw, hh = sz * 0.65, sz * 0.48
      POLY_PENT[1], POLY_PENT[2] = -hw, hh
      POLY_PENT[3], POLY_PENT[4] = -hw * 0.8, -hh * 0.72
      POLY_PENT[5], POLY_PENT[6] = -hw * 0.1, -hh * 1.15
      POLY_PENT[7], POLY_PENT[8] =  hw * 0.88, -hh * 0.22
      POLY_PENT[9], POLY_PENT[10] = hw * 0.92, hh * 0.82
      POLY_TRI[1], POLY_TRI[2] = -hw * 0.1, -hh * 1.15
      POLY_TRI[3], POLY_TRI[4] =  hw * 0.88, -hh * 0.22
      POLY_TRI[5], POLY_TRI[6] =  hw * 0.92, hh * 0.82
      drawBeveledPlate(POLY_PENT, 10, (i % 2 == 0) and P1.mid or PSAND.lipMid, POLY_TRI, 6, PSAND.lipDark, 0.56, P1.ink, 1.6, PSAND.lipLit, 3, 5)
      vg.pop()
    end

    -- Low sand puff + 2 tiny hopping grains where the 6 heaviest boulders hit the ground
    if b.sz >= 10.5 and lu >= 0.82 and lu <= 1.0 then
      local pu = (lu - 0.82) / 0.18
      local lx = cx + cos(b.ang) * b.dist
      local ly = cy + sin(b.ang) * (b.dist * 0.32) + 2
      local env = sin(pu * PI)
      if env > 0.04 then
        vg.setFillColor(PSAND.dustLit, env * 0.56)
        vg.fillEllipse(lx, ly, lerp(6, 18, pu), lerp(3, 7, pu), 0, segDust)
        vg.setFillColor(PSAND.lipShade, env * 0.72)
        vg.fillCircle(lx - lerp(4, 12, pu), ly - sin(pu * PI) * 8, 1.8, 5)
        vg.fillCircle(lx + lerp(5, 13, pu), ly - sin(pu * PI) * 6, 1.6, 5)
      end
    end
  end
  vg.pop()
end

-- Micro dust puffs & loose grit released as the 4 ancient lance-bearing segments break out of the crater
local function drawLanceCrossingDust(segs, fc, detail)
  local segDust = detail and 10 or 7
  for idx = 1, #LANCE_DUST_SEGS do
    local s = segs[LANCE_DUST_SEGS[idx]]
    if s and (not s.submerged) then
      local z = s.z or 0
      if z >= -4 and z <= 42 then
        local env = sin(clamp01((z + 4) / 46) * PI)
        if env > 0.06 then
          local px = s.sx + ((idx % 2 == 0) and 12 or -12)
          local py = s.sy - 6
          vg.push()
          vg.mulAlpha(env * 0.58)
          vg.setFillGradient(setRad(GRADS.craterDustPlumeF1, px, py, 2, px, py, 20))
          vg.fillEllipse(px, py, 20, 11, 0, segDust)
          vg.setFillGradient(nil)
          vg.pop()
          local hop = ((fc * 0.06 + idx * 0.27) % 1)
          vg.setFillColor(PSAND.dustLit, env * (1 - hop * 0.6) * 0.85)
          vg.fillCircle(px + (idx % 2 == 0 and 1 or -1) * (4 + hop * 12), py - sin(hop * PI) * 14, 1.9, 5)
          vg.setFillColor(PSAND.lipShade, env * (1 - hop * 0.6) * 0.78)
          vg.fillCircle(px - (idx % 2 == 0 and 1 or -1) * (3 + hop * 9), py - sin(hop * PI) * 9, 1.6, 5)
        end
      end
    end
  end
end

-- Fine sand grains trickling out of the unlocking jaws before the roar erupts (p=0.625..0.745)
local function drawMawSandTrickle(head, u, fc)
  if not head or u <= 0.01 or u >= 1.0 then return end
  local env = sin(clamp01(u) * PI)
  if env <= 0.04 then return end
  local hx, hy = head.sx or 0, head.sy or 0
  local caH, saH = cos(head.angle or 0), sin(head.angle or 0)
  local mx = hx + caH * 22
  local my = hy + saH * 22
  for i = 1, #MAW_SAND_GRAINS do
    local g = MAW_SAND_GRAINS[i]
    local age = ((fc * g.rate + g.phase) % 1)
    local ga = sin(age * PI) * env * 0.88
    if ga > 0.04 then
      local gx = mx + g.ox + g.vx * age
      local gy = my + g.oy + g.drop * age * age
      vg.setFillColor((i % 2 == 0) and PSAND.dustLit or PSAND.lipLit, ga)
      vg.fillCircle(gx, gy, g.sz * (1.0 - age * 0.32), 5)
    end
  end
end

-- Helper: traces an open polyline circular arc centered at (ax, ay) with radius r (zero triangulation)
local function traceOpenArc(ax, ay, r, aStart, aEnd, steps)
  vg.beginPath()
  for k = 0, steps do
    local a = lerp(aStart, aEnd, k / steps)
    local px = ax + cos(a) * r
    local py = ay + sin(a) * r
    if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
end

-- Helper: traces an open elliptical arc centered at (ax, ay)
local function traceOpenEllipseArc(ax, ay, rx, ry, aStart, aEnd, steps)
  vg.beginPath()
  for k = 0, steps do
    local a = lerp(aStart, aEnd, k / steps)
    local px = ax + cos(a) * rx
    local py = ay + sin(a) * ry
    if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
end

-- Draws 3 open crescent sonic roar arcs + conical sand breath + outer broken ground dust waves
-- Triggered STRICTLY when jawOpen >= 0.90 (never clips into banner, zero halo / zero hula-hoop ring)
local function drawRoarShockwavesAndDust(mx, my, headAng, cx, cy, slumpRx, ru, detail)
  if ru <= 0.01 or ru >= 1.0 then return end
  local caH, saH = cos(headAng), sin(headAng)
  local arcStepsOuter = detail and 14 or 10
  local arcStepsCore = detail and 10 or 7
  local groundSteps = detail and 8 or 5
  local segDust = detail and 14 or 10
  local gRxStart = max(72, (slumpRx or 64) * 1.15)

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")

  -- 1. Two staggered broken ground seismic waves starting OUTSIDE the crater slump rim
  for wIdx = 0, 1 do
    local wu = seg(ru, wIdx * 0.22, min(1.0, wIdx * 0.22 + 0.72))
    if wu > 0.02 and wu < 0.98 then
      local ease = 1 - (1 - wu) * (1 - wu)
      local alpha = (1.0 - wu) * (wIdx == 0 and 0.68 or 0.48)
      local gRx = lerp(gRxStart, 285 - wIdx * 20, ease)
      local gRy = gRx * 0.42

      for arcIdx = 0, 3 do
        local aBase = arcIdx * (PI * 0.5) + 0.22 + wIdx * 0.16
        local a0 = aBase
        local a1 = aBase + 1.08 -- ~62° discontinuous arc segments

        vg.setStrokeColor(PSAND.lipDark, alpha * 0.65)
        vg.setLineWidth(lerp(5.2, 1.8, ease))
        traceOpenEllipseArc(cx, cy, gRx, gRy, a0, a1, groundSteps)
        vg.stroke()

        vg.setStrokeColor(PSAND.lipLit, alpha * 0.80)
        vg.setLineWidth(lerp(2.4, 0.9, ease))
        traceOpenEllipseArc(cx, cy - 1.2, gRx * 0.99, gRy * 0.98, a0 + 0.06, a1 - 0.06, groundSteps)
        vg.stroke()
      end

      -- 6 soft dust puffs lifted along outer wave crest
      if detail or wIdx == 0 then
        local puffCount = detail and 6 or 4
        for pIdx = 0, puffCount - 1 do
          local pa = (pIdx / puffCount) * TAU + 0.35 + wIdx * 0.52
          local px = cx + cos(pa) * gRx
          local py = cy + sin(pa) * gRy - 4 - ease * 8
          local prx = lerp(22, 34, ease)
          local pry = prx * 0.48
          vg.push()
          vg.mulAlpha(alpha * 0.56)
          vg.setFillGradient(setRad(GRADS.craterDustPlumeF1, px, py, 2, px, py, prx))
          vg.fillEllipse(px, py, prx, pry, 0, segDust)
          vg.setFillGradient(nil)
          vg.pop()
        end
      end
    end
  end

  -- 2. Conical sand/dust breath clouds blasting from the open maw along headAng
  for i = 1, #ROAR_BREATH_PUFFS, detail and 1 or 2 do
    local pf = ROAR_BREATH_PUFFS[i]
    local pu = seg(ru, pf.delay, min(1.0, pf.delay + 0.66))
    if pu > 0.02 and pu < 0.98 then
      local ease = 1 - (1 - pu) * (1 - pu)
      local env = sin(pu * PI)
      local a = headAng + pf.ang
      local dist = pf.r0 + pf.dist * ease
      local px = mx + cos(a) * dist
      local py = my + sin(a) * dist + pf.drop * ease
      local prx = pf.rx * (0.65 + 0.58 * ease)
      local pry = pf.ry * (0.65 + 0.52 * ease)
      vg.push()
      vg.mulAlpha(env * pf.a)
      vg.setFillGradient(setRad(GRADS.craterDustPlumeF1, px, py, 2, px, py, prx))
      vg.fillEllipse(px, py, prx, pry, 0, segDust)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end

  -- 3. Three open crescent sonic roar arcs (±48° around headAng, tapered ends, zero closed halo!)
  for wIdx = 0, 2 do
    local wu = seg(ru, wIdx * 0.16, min(1.0, wIdx * 0.16 + 0.68))
    if wu > 0.02 and wu < 0.98 then
      local ease = 1 - (1 - wu) * (1 - wu)
      local alpha = (1.0 - wu) * (wIdx == 0 and 0.92 or 0.66)
      local arcCx = mx + caH * (16 + ease * 34)
      local arcCy = my + saH * (16 + ease * 34) + ease * 6
      local sR = lerp(22, 118 + wIdx * 20, ease)

      -- Soft umber shadow backing
      vg.setStrokeColor(PSAND.lipDark, alpha * 0.34)
      vg.setLineWidth(lerp(6.8, 2.2, ease))
      traceOpenArc(arcCx + 1.5, arcCy + 2.5, sR, headAng - 0.84, headAng + 0.84, arcStepsOuter)
      vg.stroke()

      -- Outer tapered golden-dust crescent (±48°)
      vg.setStrokeColor((wIdx == 0) and PSAND.dustLit or PSAND.lipLit, alpha * 0.78)
      vg.setLineWidth(lerp(3.8, 1.1, ease))
      traceOpenArc(arcCx, arcCy, sR, headAng - 0.84, headAng + 0.84, arcStepsOuter)
      vg.stroke()

      -- Bright thick core crescent (±27°)
      vg.setStrokeColor((wIdx == 0) and "#fff1c9" or PSAND.dustLit, alpha * 0.94)
      vg.setLineWidth(lerp(5.4, 1.6, ease))
      traceOpenArc(arcCx, arcCy, sR, headAng - 0.48, headAng + 0.48, arcStepsCore)
      vg.stroke()
    end
  end

  -- 4. Short tapered grit streaks & sand grains expelled in ±34° forward cone (never reaching banner!)
  for i = 1, #ROAR_GRIT_STREAKS, detail and 1 or 2 do
    local st = ROAR_GRIT_STREAKS[i]
    local su = seg(ru, st.delay, min(1.0, st.delay + 0.58))
    if su > 0.02 and su < 0.98 then
      local ease = 1 - (1 - su) * (1 - su)
      local a = headAng + st.ang
      local rStart = st.r0 + ease * st.dist
      local curLen = st.len * (0.55 + 0.45 * (1 - su))
      local caS, saS = cos(a), sin(a)
      local x0 = mx + caS * rStart
      local y0 = my + saS * rStart + st.drop * ease
      local x1 = x0 + caS * curLen
      local y1 = y0 + saS * curLen + 2.5 * ease
      local alpha = (1 - su) * 0.84

      vg.setStrokeColor(st.lit and PSAND.dustLit or PSAND.lipMid, alpha)
      vg.setLineWidth(st.w * (1.05 - su * 0.55))
      vg.beginPath()
      vg.moveTo(x0, y0)
      vg.lineTo(x1, y1)
      vg.stroke()

      -- Leading grit grain
      vg.setFillColor(st.lit and PSAND.dustLit or PSAND.lipShade, alpha * 0.92)
      vg.fillCircle(x1 + caS * 3.0, y1 + saS * 3.0, max(1.0, st.w * (0.85 - su * 0.35)), 5)
    end
  end

  vg.pop()
end

function M.copyFinalPose(outSegs, e, fc)
  if not outSegs or not BODY_PARTS then return false end
  local bx, by = getBreachAnchor(e)
  COIL_OPTS.x = bx
  COIL_OPTS.y = by
  COIL_OPTS.facing = (e and e.facing == -1) and -1 or 1
  COIL_OPTS.phase = (fc or (e and e.introAnimFrame) or 0) * 0.05
  BODY_PARTS.buildPoseChain(outSegs, "coil_s", COIL_OPTS)
  return true
end

function M.copyPoseAtProgress(outSegs, e, p, fc)
  if not outSegs or not BODY_PARTS then return false end
  local prog = clamp01(p or 1.0)
  if prog >= 1.0 then
    return M.copyFinalPose(outSegs, e, fc)
  end
  local bx, by = getBreachAnchor(e)
  local faceSign = (e and e.facing == -1) and -1 or 1
  local fCount = fc or (e and e.introAnimFrame) or 0
  local crY = by + M.CRATER_Y

  if prog < M.ACT0_END then
    local ax, ay = M.evalApproachPosition(e, prog / M.ACT0_END)
    COIL_OPTS.x = ax
    COIL_OPTS.y = ay + M.CRATER_Y
    COIL_OPTS.facing = faceSign
    COIL_OPTS.phase = fCount * 0.05
    BODY_PARTS.buildPoseChain(outSegs, "subterranean_crest", COIL_OPTS)
  elseif prog < M.ACT1_END then
    COIL_OPTS.x = bx
    COIL_OPTS.y = crY
    COIL_OPTS.facing = faceSign
    COIL_OPTS.phase = fCount * 0.05
    BODY_PARTS.buildPoseChain(outSegs, "subterranean_crest", COIL_OPTS)
  elseif prog < M.ACT2_END then
    local riseFrac = evalTwoStageRise(seg(prog, M.ACT1_END, 0.655))
    local neckArch = smoothstep(seg(prog, 0.595, M.ACT2_END)) * 0.65
    buildTowerPose(outSegs, bx, crY, faceSign, riseFrac, neckArch, 0, 0, fCount, true)
  elseif prog < M.ACT3_END then
    local neckArch, recoilAmt, roarReach
    if prog < M.ROAR_START then
      local uA = smoothstep(seg(prog, M.ACT2_END, M.ROAR_START))
      neckArch = lerp(0.65, 0.85, uA)
      recoilAmt = uA
      roarReach = 0
    else
      local burst = smoothstep(seg(prog, M.ROAR_START, 0.805))
      neckArch = 0.85
      recoilAmt = 1.0 - burst
      roarReach = burst * (1.0 - 0.18 * seg(prog, 0.835, M.ACT3_END))
    end
    buildTowerPose(outSegs, bx, crY, faceSign, 1.0, neckArch, recoilAmt, roarReach, fCount, false)
  else
    local blend = smoothstep(seg(prog, M.ACT3_END, 1.000))
    buildTowerPose(outSegs, bx, crY, faceSign, 1.0, 0.85 * (1 - blend), 0, 0.82 * (1 - blend), fCount, false)
    COIL_OPTS.x = bx
    COIL_OPTS.y = by
    COIL_OPTS.facing = faceSign
    COIL_OPTS.phase = fCount * 0.05
    BODY_PARTS.buildPoseChain(TARGET_COIL_SEGS, "coil_s", COIL_OPTS)
    for i = 1, SEG_COUNT do
      local a, b = outSegs[i], TARGET_COIL_SEGS[i]
      a.x = lerp(a.x, b.x, blend)
      a.y = lerp(a.y, b.y, blend)
      a.z = lerp(a.z, b.z, blend)
      a.submerged = (prog < 0.945) and (a.z < -8) or false
    end
    BODY_PARTS.recomputeProjectedChain(outSegs)
    for i = 1, SEG_COUNT do
      outSegs[i].angle = atan2(outSegs[i].ty, outSegs[i].tx)
    end
  end
  return true
end

function M.draw(e, fc)
  if not e or not BODY_PARTS then return end
  local fCount = fc or 0
  local detail = not graphicsQuality.isPerformance()
  local introMax = max(1, e.introDuration or M.INTRO_DURATION)
  local p = clamp01(1.0 - ((e.introTimer or 0) / introMax))
  local bx, by = getBreachAnchor(e)
  local faceSign = (e.facing == -1) and -1 or 1
  local crY = by + M.CRATER_Y
  local act, craterOpen, jawOpen = M.getActInfo(p)

  -- ACT 0 (0.000..0.320): Discreet subterranean approach across open dunes toward hero
  if act == 0 then
    local u0 = seg(p, 0.000, M.ACT0_END)
    local cx, cy, ang, inten, sinkAlpha = M.evalApproachPosition(e, u0)
    local uTail0 = max(0.0, u0 - 0.56)
    for i = 1, 18 do
      local frac = (i - 1) / 17
      local ui = lerp(uTail0, u0, frac)
      local tx, ty = M.evalApproachPosition(e, ui)
      APPROACH_TRAIL[i].x = tx
      APPROACH_TRAIL[i].y = ty + M.CRATER_Y
      APPROACH_TRAIL[i].r = lerp(12, 32, inten) * (0.45 + 0.55 * frac)
      APPROACH_TRAIL[i].age = (1 - frac) * 18
    end
    BODY_PARTS.drawSubtleApproachCrest(cx, cy + M.CRATER_Y, ang, inten, fCount, APPROACH_TRAIL, 18, sinkAlpha)
    return
  end

  -- ACT 1 (0.320..0.470): Tight inward spiral -> granular collapse funnel -> cracked pressure dome
  if act == 1 then
    local spiralU = smoothstep(seg(p, M.ACT0_END, 0.425))
    local endAng = lerp(-2.35, 2.05, spiralU)
    local startAng = max(-2.35, endAng - 1.95)
    for i = 1, 12 do
      local frac = (i - 1) / 11
      local ang = lerp(startAng, endAng, frac)
      local rad = lerp(136, 12, seg(ang, -2.35, 2.05))
      SPIRAL_TRAIL[i].x = bx + cos(ang) * rad * faceSign
      SPIRAL_TRAIL[i].y = crY + sin(ang) * rad * 0.44
      SPIRAL_TRAIL[i].r = 22 + frac * 12
    end
    local spiralAlpha = (p < 0.385) and 1.0 or (1.0 - smoothstep(seg(p, 0.385, 0.435)))
    if spiralAlpha > 0.02 then
      local headPt = SPIRAL_TRAIL[12]
      local prevPt = SPIRAL_TRAIL[11]
      local headAng = atan2(headPt.y - prevPt.y, headPt.x - prevPt.x)
      vg.push()
      if spiralAlpha < 0.999 then vg.mulAlpha(spiralAlpha) end
      BODY_PARTS.drawSubterraneanCrest(headPt.x, headPt.y, headAng, 0.0, fCount, SPIRAL_TRAIL, 12)
      vg.pop()
    end

    if p >= 0.380 then
      local funnelU = (p < M.DOME_START) and seg(p, 0.380, M.DOME_START) or 1.0
      drawCollapseFunnel(bx, crY, funnelU, fCount)
    end
    if p >= M.DOME_START then
      drawPressureDome(bx, crY, seg(p, M.DOME_START, M.ACT1_END), fCount, detail)
    end
    return
  end

  -- ACTS 2, 3, 4: Compute skeletal pose anchored at breach spot
  local useClip = true
  local shAlpha = 0.0
  local shakeX, shakeY = 0, 0
  local neckArch, recoilAmt, roarReach = 0, 0, 0
  local riseFrac = 1.0
  local isShaped = false

  if act == 2 then
    riseFrac = evalTwoStageRise(seg(p, M.ACT1_END, 0.655))
    neckArch = smoothstep(seg(p, 0.595, M.ACT2_END)) * 0.65
    isShaped = true
    buildTowerPose(INTRO_SEGS, bx, crY, faceSign, riseFrac, neckArch, 0, 0, fCount, true)
    shAlpha = smoothstep(seg(p, 0.510, M.ACT2_END)) * 0.72
  elseif act == 3 then
    if p < M.ROAR_START then
      local uA = smoothstep(seg(p, M.ACT2_END, M.ROAR_START))
      neckArch = lerp(0.65, 0.85, uA)
      recoilAmt = uA
      shakeX = sin(fCount * 2.1) * 1.4 * uA
      shakeY = cos(fCount * 2.5) * 1.0 * uA
    else
      local burst = smoothstep(seg(p, M.ROAR_START, 0.805))
      neckArch = 0.85
      recoilAmt = 1.0 - burst
      roarReach = burst * (1.0 - 0.18 * seg(p, 0.835, M.ACT3_END))
      local roarShake = (1.0 - seg(p, M.ROAR_START, 0.875)) * 2.0
      shakeX = sin(fCount * 2.7) * roarShake
      shakeY = cos(fCount * 3.1) * roarShake * 0.7
    end
    buildTowerPose(INTRO_SEGS, bx + shakeX, crY + shakeY, faceSign, 1.0, neckArch, recoilAmt, roarReach, fCount, false)
    shAlpha = 0.72
  else
    local blend = smoothstep(seg(p, M.ACT3_END, 1.000))
    M.copyPoseAtProgress(INTRO_SEGS, e, p, fCount)
    useClip = (p < 0.955)
    shAlpha = lerp(0.72, 1.00, blend)
  end

  -- Sync dynamic granular crater directly against current INTRO_SEGS
  syncIntroCrater(bx, crY, p, act, craterOpen, fCount)
  local craterVisible = (INTRO_CRATER.pitRx > 1.2 or INTRO_CRATER.slumpRx > 1.8)

  -- 1. Ground shadow behind worm
  if shAlpha > 0.02 and BODY_PARTS.allowInlineShadow(e) then
    vg.push()
    vg.mulAlpha(shAlpha)
    BODY_PARTS.drawGroundShadows(INTRO_SEGS, 0.0, false)
    vg.pop()
  end

  -- 2. Back pit & rear organic sand mounds of crater
  if craterVisible then
    BODY_PARTS.drawCraterBack(bx, crY, INTRO_CRATER.rx, INTRO_CRATER.ry, INTRO_CRATER.open, 0.0, fCount, INTRO_CRATER)
  end

  -- 3. Worm body clipped cleanly beneath dynamic crater front lip (with lance gust during breach)
  local lanceGust = 0
  if p >= 0.500 and p <= 0.730 then
    if p <= 0.630 then
      lanceGust = smoothstep(seg(p, 0.500, 0.630))
    else
      lanceGust = 1.0 - smoothstep(seg(p, 0.630, 0.730))
    end
  end
  INTRO_BODY_OPTS.sensoryPulse = (act == 3) and ((p >= M.ROAR_START) and 0.95 or 0.65) or ((act == 2) and 0.45 or 0.15)
  INTRO_BODY_OPTS.lanceGust = lanceGust
  INTRO_CTX.jawOpen = jawOpen
  INTRO_CTX.fc = fCount
  INTRO_CTX.faceSign = faceSign

  if useClip and INTRO_CRATER.pitRx > 1.5 then
    BODY_PARTS.prepareCraterSlot(CRATER_SLOT, bx, crY, INTRO_CRATER.pitRx, INTRO_CRATER.pitRy, crY + 215, INTRO_CRATER.slumpRx)
    vg.clip(introCraterMaskCb, renderIntroWormCb)
  else
    renderIntroWormCb()
  end

  -- 4. Crater front berm, dust plumes & sliding/erupting sand grains OVER clip seam
  if craterVisible then
    BODY_PARTS.drawCraterFront(bx, crY, INTRO_CRATER.rx, INTRO_CRATER.ry, INTRO_CRATER.open, 0.0, fCount, INTRO_CRATER)
  end

  -- 5. Continuous sand cascade dripping down raised armor plates (Act 2 -> early Act 3A)
  local cascadeAlpha = 0
  if p >= 0.485 and p <= 0.740 then
    if p < 0.540 then
      cascadeAlpha = smoothstep(seg(p, 0.485, 0.540))
    elseif p <= 0.660 then
      cascadeAlpha = 1.0
    else
      cascadeAlpha = 1.0 - smoothstep(seg(p, 0.660, 0.740))
    end
  end
  if cascadeAlpha > 0.01 then
    BODY_PARTS.drawAirborneSandCascade(INTRO_SEGS, 0.0, fCount, cascadeAlpha)
  end

  -- 6. Act 2 volumetric eruption dust plume, lance-crossing dust puffs & 14 boulders w/ landing puffs
  if act == 2 then
    if p <= 0.600 then
      drawBreachDustPlume(bx, crY, seg(p, M.ACT1_END, 0.600), detail)
    end
    drawLanceCrossingDust(INTRO_SEGS, fCount, detail)
    drawBreachBoulders(bx, crY, seg(p, M.ACT1_END, M.ACT2_END), detail)
  end

  -- 7. Sand grains trickling from the unlocking maw (p=0.625..0.745)
  if p >= M.JAW_UNLOCK_START and p < M.ROAR_START then
    drawMawSandTrickle(INTRO_SEGS[1], seg(p, M.JAW_UNLOCK_START, M.ROAR_START), fCount)
  end

  -- 8. Act 3B roar VFX — fires STRICTLY once jawOpen >= 0.90!
  if act == 3 and p >= M.ROAR_START and jawOpen >= 0.90 then
    local head = INTRO_SEGS[1]
    drawRoarShockwavesAndDust(head.sx, head.sy, head.angle, bx, crY, INTRO_CRATER.slumpRx, seg(p, M.ROAR_START, M.ACT3_END), detail)
  end
end

return M
