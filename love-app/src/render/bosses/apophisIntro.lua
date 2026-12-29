-- Boss 5: Apófis, o Devorador das Dunas — 4-Act Sand Breach SPAWN_INTRO (360 frames / 6.0s)
-- Zero-GC module choreographing:
--   Act 1 (0.00..0.25): Sismo & Espiral das Dunas (seismic crest spiraling inward -> granular collapse funnel)
--   Act 2 (0.25..0.54): Irrupção em Curva-S de Cobra-Rei (dynamic crater aperture, 14 boulders, dust plume)
--   Act 3 (0.54..0.84): Recuo + Bocarra Escancarada -> Rugido Sísmico (open crescent arcs + sand breath, zero banner bleed)
--   Act 4 (0.84..1.00): Desenrolar de Combate & Convergência Exata para CHASE (coil_s, crater closes cleanly)

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local mats = require("src.render.bosses.apophisMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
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
local tracePolyN = mats.tracePolyN

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local setRad = mats.setRad
local drawBeveledPlate = mats.drawBeveledPlate

M.CRATER_Y = 58
M.APPROACH_DURATION = 180
M.CLASSIC_DURATION = 360
M.INTRO_DURATION = M.APPROACH_DURATION + M.CLASSIC_DURATION
M.APPROACH_START_DIST = 950
M.BREACH_DIST = 380
M.PAN_OUT_END = 0.34
M.TRAVEL_START = 0.44

local SPIRAL_START_ANG = -2.35
local SPIRAL_END_ANG = 2.05
local SPIRAL_START_RAD = 148
local SPIRAL_END_RAD = 12
local SPIRAL_ENTRY_COS = cos(SPIRAL_START_ANG)
local SPIRAL_ENTRY_SIN = sin(SPIRAL_START_ANG)
local SPIRAL_DRAD_DANG = (SPIRAL_END_RAD - SPIRAL_START_RAD) / (SPIRAL_END_ANG - SPIRAL_START_ANG)
local SPIRAL_ENTRY_RAW_TX = -SPIRAL_ENTRY_SIN * SPIRAL_START_RAD + SPIRAL_ENTRY_COS * SPIRAL_DRAD_DANG
local SPIRAL_ENTRY_RAW_TY = (SPIRAL_ENTRY_COS * SPIRAL_START_RAD + SPIRAL_ENTRY_SIN * SPIRAL_DRAD_DANG) * 0.44
local SPIRAL_ENTRY_LEN = sqrt(SPIRAL_ENTRY_RAW_TX * SPIRAL_ENTRY_RAW_TX + SPIRAL_ENTRY_RAW_TY * SPIRAL_ENTRY_RAW_TY)
local SPIRAL_ENTRY_TX = SPIRAL_ENTRY_RAW_TX / SPIRAL_ENTRY_LEN
local SPIRAL_ENTRY_TY = SPIRAL_ENTRY_RAW_TY / SPIRAL_ENTRY_LEN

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

local APPROACH_N = 18
local AP_BUF = {
  px = {}, py = {}, u = {}, dist = {},
  lx = {}, ly = {}, rx = {}, ry = {},
  blx = {}, bly = {}, brx = {}, bry = {},
  olx = {}, oly = {}, orx = {}, ory = {},
}
for i = 1, APPROACH_N do
  AP_BUF.px[i], AP_BUF.py[i], AP_BUF.u[i], AP_BUF.dist[i] = 0, 0, 0, 0
  AP_BUF.lx[i], AP_BUF.ly[i], AP_BUF.rx[i], AP_BUF.ry[i] = 0, 0, 0, 0
  AP_BUF.blx[i], AP_BUF.bly[i], AP_BUF.brx[i], AP_BUF.bry[i] = 0, 0, 0, 0
  AP_BUF.olx[i], AP_BUF.oly[i], AP_BUF.orx[i], AP_BUF.ory[i] = 0, 0, 0, 0
end
local AP_QUAD = { 0, 0, 0, 0, 0, 0, 0, 0 }
local SW_DISTS = { 0, 22, 44, 68, 94 }
local SW_X = { 0, 0, 0, 0, 0 }
local SW_Y = { 0, 0, 0, 0, 0 }
local SW_ANG = { 0, 0, 0, 0, 0 }
local SW_RX = { 0, 0, 0, 0, 0 }
local SW_RY = { 0, 0, 0, 0, 0 }
local SW_LIFT = { 0, 0, 0, 0, 0 }
local SW_A = { 0, 0, 0, 0, 0 }

-- 6 low ground-hugging ochre dust puffs trailing the discreet Act 0 approach
local APPROACH_DUST_PUFFS = {
  { fwd =  18, side =  0, lat =  0, rx = 24, ry = 12, lift = 5, phase = 0.08, rate = 0.025, a = 0.34 },
  { fwd =   2, side = -1, lat = 15, rx = 22, ry = 11, lift = 6, phase = 0.34, rate = 0.028, a = 0.32 },
  { fwd =  -2, side =  1, lat = 16, rx = 20, ry = 10, lift = 4, phase = 0.62, rate = 0.024, a = 0.30 },
  { fwd = -30, side = -1, lat = 14, rx = 28, ry = 14, lift = 7, phase = 0.20, rate = 0.022, a = 0.36 },
  { fwd = -46, side =  1, lat = 12, rx = 26, ry = 13, lift = 5, phase = 0.78, rate = 0.026, a = 0.30 },
  { fwd = -74, side =  0, lat =  4, rx = 30, ry = 15, lift = 3, phase = 0.50, rate = 0.030, a = 0.28 },
}

-- 10 fine sandstone grains/pebbles rolling along the flanks (no dark sticker outline)
local APPROACH_GRAINS = {
  { fwd =  16, side = -1, spread = 24, h =  9, sz = 1.9, phase = 0.05, rate = 0.034, lit = true  },
  { fwd =  12, side =  1, spread = 26, h = 11, sz = 2.2, phase = 0.32, rate = 0.032, lit = false },
  { fwd =   2, side = -1, spread = 28, h =  8, sz = 1.6, phase = 0.66, rate = 0.038, lit = false },
  { fwd =  -6, side =  1, spread = 22, h = 13, sz = 2.4, phase = 0.18, rate = 0.030, lit = true  },
  { fwd = -18, side = -1, spread = 20, h =  7, sz = 1.5, phase = 0.51, rate = 0.036, lit = true  },
  { fwd = -28, side =  1, spread = 24, h = 10, sz = 2.0, phase = 0.84, rate = 0.033, lit = false },
  { fwd = -42, side = -1, spread = 22, h =  6, sz = 1.7, phase = 0.27, rate = 0.039, lit = false },
  { fwd = -54, side =  1, spread = 18, h =  8, sz = 1.4, phase = 0.72, rate = 0.035, lit = true  },
  { fwd = -68, side = -1, spread = 16, h =  5, sz = 1.3, phase = 0.44, rate = 0.031, lit = true  },
  { fwd = -80, side =  1, spread = 18, h =  6, sz = 1.6, phase = 0.93, rate = 0.029, lit = false },
}

-- 6 fine grains sliding inward into the Act 1B collapse funnel (zero-GC)
local FUNNEL_GRAINS = {
  { a = 0.38, r0 = 52, r1 = 10, sz = 1.7, phase = 0.08, lit = true  },
  { a = 1.32, r0 = 46, r1 =  8, sz = 2.1, phase = 0.42, lit = false },
  { a = 2.28, r0 = 58, r1 = 11, sz = 1.5, phase = 0.74, lit = true  },
  { a = 3.34, r0 = 48, r1 =  9, sz = 1.9, phase = 0.25, lit = false },
  { a = 4.52, r0 = 54, r1 = 10, sz = 2.2, phase = 0.61, lit = true  },
  { a = 5.46, r0 = 44, r1 =  8, sz = 1.4, phase = 0.89, lit = false },
}

local LANCE_SHED_SEGS = { 3, 5, 8 }

local function fillApproachQuad(x1, y1, x2, y2, x3, y3, x4, y4)
  local c1 = (x2 - x1) * (y3 - y2) - (y2 - y1) * (x3 - x2)
  local c2 = (x3 - x2) * (y4 - y3) - (y3 - y2) * (x4 - x3)
  local c3 = (x4 - x3) * (y1 - y4) - (y4 - y3) * (x1 - x4)
  local c4 = (x1 - x4) * (y2 - y1) - (y1 - y4) * (x2 - x1)
  if (c1 > 1e-2 and c2 > 1e-2 and c3 > 1e-2 and c4 > 1e-2)
    or (c1 < -1e-2 and c2 < -1e-2 and c3 < -1e-2 and c4 < -1e-2) then
    AP_QUAD[1], AP_QUAD[2] = x1, y1
    AP_QUAD[3], AP_QUAD[4] = x2, y2
    AP_QUAD[5], AP_QUAD[6] = x3, y3
    AP_QUAD[7], AP_QUAD[8] = x4, y4
    tracePolyN(AP_QUAD, 8)
    vg.fill()
  end
end

local function sampleApproachTrailBack(bpx, bpy, bdist, n, targetDist, cx, cy, ca, sa)
  if n < 2 or targetDist <= 0.1 then
    return cx - ca * targetDist, cy - sa * targetDist, ca, sa
  end
  for i = n - 1, 1, -1 do
    local dPrev = bdist[i + 1]
    local dCur = bdist[i]
    if dCur >= targetDist then
      local span = max(1e-4, dCur - dPrev)
      local t = clamp01((targetDist - dPrev) / span)
      local wx = lerp(bpx[i + 1], bpx[i], t)
      local wy = lerp(bpy[i + 1], bpy[i], t)
      local dx = bpx[i + 1] - bpx[i]
      local dy = bpy[i + 1] - bpy[i]
      local dlen = sqrt(dx * dx + dy * dy)
      if dlen > 1e-4 then
        return wx, wy, dx / dlen, dy / dlen
      end
      return wx, wy, ca, sa
    end
  end
  local dx = bpx[2] - bpx[1]
  local dy = bpy[2] - bpy[1]
  local dlen = sqrt(dx * dx + dy * dy)
  local tx, ty = ca, sa
  if dlen > 1e-4 then
    tx, ty = dx / dlen, dy / dlen
  end
  local extra = targetDist - bdist[1]
  return bpx[1] - tx * extra, bpy[1] - ty * extra, tx, ty
end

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
local INTRO_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0 }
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

-- Returns act index (1..4), craterOpen, jawOpen, isSubmerged for classic 360f intro tests & cues
function M.getActInfo(p)
  local u = clamp01(p or 0)
  if u < 0.25 then
    local cOpen = (u < 0.19) and 0 or smoothstep(seg(u, 0.19, 0.25)) * 0.24
    return 1, cOpen, 0.0, true
  elseif u < 0.54 then
    local cOpen
    if u < 0.34 then
      local eu = seg(u, 0.25, 0.34)
      -- Elastic overshoot (0.24 -> 1.12 -> 1.0)
      cOpen = lerp(0.24, 1.0, eu) + sin(eu * PI) * 0.12
    else
      cOpen = 1.0
    end
    local jaw = smoothstep(seg(u, 0.48, 0.54)) * 0.22
    return 2, cOpen, jaw, false
  elseif u < 0.84 then
    local jaw
    if u < 0.64 then
      -- Act 3A: open maw fully BEFORE roar erupts at p=0.64
      jaw = lerp(0.22, 1.0, smoothstep(seg(u, 0.54, 0.63)))
    else
      jaw = 1.0
    end
    return 3, 1.0, jaw, false
  else
    local closeU = seg(u, 0.86, 1.00)
    local cOpen = max(0, 1.0 - smoothstep(closeU))
    local jaw = lerp(1.0, 0.56, smoothstep(seg(u, 0.84, 1.00)))
    return 4, cOpen, jaw, false
  end
end

local function resolveIntroTiming(boss)
  local totalDur = max(1, (boss and boss.introDuration) or M.INTRO_DURATION)
  local approachDur = (boss and boss.introApproachDuration) or 0
  if totalDur <= M.CLASSIC_DURATION then
    approachDur = 0
  elseif approachDur <= 0 then
    approachDur = totalDur - M.CLASSIC_DURATION
  elseif approachDur >= totalDur then
    approachDur = 0
  end
  local classicDur = max(1, totalDur - approachDur)
  local elapsed = max(0, min(totalDur, totalDur - ((boss and boss.introTimer) or 0)))
  return totalDur, approachDur, classicDur, elapsed
end

-- Returns act (0..4), classicP, approachP, craterOpen, jawOpen, isSubmerged (zero-GC)
function M.getBossActInfo(boss)
  local _, approachDur, classicDur, elapsed = resolveIntroTiming(boss)
  if approachDur > 0 and elapsed < approachDur then
    local approachP = clamp01(elapsed / approachDur)
    return 0, 0.0, approachP, 0.0, 0.0, true
  end
  local classicP = clamp01((elapsed - approachDur) / classicDur)
  local act, cOpen, jaw, isSub = M.getActInfo(classicP)
  return act, classicP, 1.0, cOpen, jaw, isSub
end

function M.isBossBarHidden(boss)
  if not boss then return false end
  local act = M.getBossActInfo(boss)
  return act == 0
end

local function resolveAnchors(boss, player)
  local _, approachDur = resolveIntroTiming(boss)
  local faceSign = (boss and boss.facing == -1) and -1 or 1
  local bx, by
  if approachDur > 0 and boss and boss.introBreachX ~= nil then
    bx, by = boss.introBreachX, boss.introBreachY
  else
    bx, by = (boss and boss.x) or 0, (boss and boss.y) or 0
  end
  local sx = (boss and boss.introStartX) or (bx - faceSign * (M.APPROACH_START_DIST - M.BREACH_DIST))
  local sy = (boss and boss.introStartY) or by
  local px = (boss and boss.introPlayerX) or (player and player.x) or (bx + faceSign * M.BREACH_DIST)
  local py = (boss and boss.introPlayerY) or (player and player.y) or by
  return bx, by, sx, sy, px, py, faceSign, approachDur
end

local function approachEase(t)
  local u = clamp01(t)
  local a = 0.28
  local v = 1 / (1 - 0.5 * a)
  local cruise = (u < a) and (0.5 * (v / a) * u * u) or (0.5 * a * v + v * (u - a))
  return lerp(cruise, smoothstep(u), 0.30)
end

local function evalApproachPoint(sx, sy, bx, by, faceSign, s)
  local crY = by + M.CRATER_Y
  local entryX = bx + SPIRAL_ENTRY_COS * SPIRAL_START_RAD * faceSign
  local entryY = crY + SPIRAL_ENTRY_SIN * SPIRAL_START_RAD * 0.44
  local dx = entryX - sx
  local dy = entryY - sy
  local dist = sqrt(dx * dx + dy * dy)
  if dist < 1e-3 then
    return entryX, entryY
  end
  local cx, cy = dx / dist, dy / dist
  local nx, ny = -cy, cx
  local m0Len = dist * 0.85
  local m0x, m0y = cx * m0Len, cy * m0Len
  local m1Len = min(dist * 0.55, 220)
  local m1x, m1y = (SPIRAL_ENTRY_TX * faceSign) * m1Len, SPIRAL_ENTRY_TY * m1Len

  local t = clamp01(s)
  local t2 = t * t
  local t3 = t2 * t
  local h00 = 2 * t3 - 3 * t2 + 1
  local h10 = t3 - 2 * t2 + t
  local h01 = -2 * t3 + 3 * t2
  local h11 = t3 - t2

  local env = sin(t * PI)
  local weave = (env * env) * sin(t * TAU * 1.25) * 24

  local x = h00 * sx + h10 * m0x + h01 * entryX + h11 * m1x + nx * weave
  local y = h00 * sy + h10 * m0y + h01 * entryY + h11 * m1y + ny * weave
  return x, y
end

function M.getApproachPos(boss, approachP)
  local bx, by, sx, sy, _, _, faceSign = resolveAnchors(boss, nil)
  local travelU = seg(approachP or 0, M.TRAVEL_START, 1.0)
  local s = approachEase(travelU)
  local ax, ay = evalApproachPoint(sx, sy, bx, by, faceSign, s)
  local ang
  if s <= 0.005 then
    local crY = by + M.CRATER_Y
    local entryX = bx + SPIRAL_ENTRY_COS * SPIRAL_START_RAD * faceSign
    local entryY = crY + SPIRAL_ENTRY_SIN * SPIRAL_START_RAD * 0.44
    ang = atan2(entryY - sy, entryX - sx)
  else
    local px0, py0 = evalApproachPoint(sx, sy, bx, by, faceSign, max(0, s - 0.015))
    ang = atan2(ay - py0, ax - px0)
  end
  return ax, ay, ang
end

-- Responsive dynamic camera framing across Act 0 (approach) + Acts 1..4 (Desktop 1280x720 & Mobile 390x844)
function M.getIntroFraming(boss, baseZoom, viewW, viewH, player)
  local bz = baseZoom or 1.0
  local vw = viewW or 1280
  local vh = viewH or 720
  local isPortrait = (vh > vw)
  local isCompactH = (not isPortrait) and (vh < 520)
  local act, classicP, approachP = M.getBossActInfo(boss)
  local bx, by, sx, sy, px, py = resolveAnchors(boss, player)
  local fitW = max(0.4, (vw - 32) / 360)
  local fitH = max(0.4, (vh - 48) / 330)

  if act == 0 then
    local fx, fy, zoomMult, panDecay
    if approachP < M.PAN_OUT_END then
      local panU = smoothstep(seg(approachP, 0.0, M.PAN_OUT_END))
      fx = lerp(px, sx, panU)
      fy = lerp(py, sy, panU)
      zoomMult = lerp(1.00, 1.04, panU)
      panDecay = 0.88
    elseif approachP < M.TRAVEL_START then
      fx, fy = sx, sy
      zoomMult = 1.04
      panDecay = 0.88
    else
      local travelU = seg(approachP, M.TRAVEL_START, 1.0)
      local ax, ay = M.getApproachPos(boss, approachP)
      local leadT = smoothstep(seg(travelU, 0.65, 1.0))
      fx = lerp(ax, bx, leadT)
      fy = lerp(ay, by + 38, leadT)
      zoomMult = lerp(1.04, 1.10, smoothstep(travelU))
      panDecay = lerp(0.88, 0.93, leadT)
    end
    local targetZoom = max(0.4, min(bz * zoomMult, fitW, fitH))
    return targetZoom, fx, fy, panDecay
  end

  local p = classicP
  local zAct2 = isPortrait and 0.90 or (isCompactH and 0.80 or 0.86)
  local zAct3 = isPortrait and 0.86 or (isCompactH and 0.76 or 0.82)
  local fAct2 = isPortrait and -40  or (isCompactH and -68  or -62)
  local fAct3 = isPortrait and -36  or (isCompactH and -62  or -58)

  local zoomMult
  if p < 0.25 then
    zoomMult = lerp(1.10, 1.24, smoothstep(seg(p, 0.00, 0.25)))
  elseif p < 0.54 then
    zoomMult = lerp(1.24, zAct2, smoothstep(seg(p, 0.25, 0.54)))
  elseif p < 0.84 then
    zoomMult = lerp(zAct2, zAct3, smoothstep(seg(p, 0.54, 0.84)))
  else
    zoomMult = lerp(zAct3, 1.00, smoothstep(seg(p, 0.84, 1.00)))
  end

  local focusOffY
  if p < 0.25 then
    focusOffY = 38
  elseif p < 0.54 then
    focusOffY = lerp(38, fAct2, smoothstep(seg(p, 0.25, 0.54)))
  elseif p < 0.84 then
    focusOffY = lerp(fAct2, fAct3, smoothstep(seg(p, 0.54, 0.84)))
  else
    focusOffY = lerp(fAct3, 0, smoothstep(seg(p, 0.84, 1.00)))
  end

  local targetZoom = max(0.4, min(bz * zoomMult, fitW, fitH))
  return targetZoom, bx, by + focusOffY, 0.93
end

-- Computes the majestic king-cobra S-curve emergence pose for Acts 2 & 3
-- Rigid spine slide preserves full head/segment proportions (zero vertical squashing) + subtle inertial overshoot
local function buildTowerPose(outSegs, ex, crY, faceSign, riseFrac, neckArch, recoilAmt, roarReach, fc)
  local r = clamp01(riseFrac)
  local inv = 1.0 - r
  local baseRise = 1.0 - inv * inv * inv
  local overshoot = sin(r * PI) * (r * r) * 0.085
  local riseVal = baseRise + overshoot
  local slideDown = (1.0 - riseVal) * 162
  local riseClamp = min(1.0, riseVal)
  local curveFactor = lerp(0.18, 1.00, smoothstep(seg(r, 0.14, 0.85)))
  local leanFactor = lerp(0.35, 1.00, smoothstep(seg(r, 0.10, 0.72)))
  local ySpread = smoothstep(seg(r, 0.08, 0.78))

  local headZFull = 142 - recoilAmt * 14
  local sway = sin(fc * 0.08) * (4.0 * riseClamp)
  local sCurveAmp = 32 + recoilAmt * 8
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

    local zFull
    if u <= 0.54 then
      local v = u / 0.54
      zFull = lerp(headZFull, 0, v * 0.86 + v * v * 0.14) - neckDropT * dropAmt * riseClamp
    else
      local v = (u - 0.54) / 0.46
      zFull = lerp(0, -74, v)
    end
    local zVal = zFull - slideDown

    local sCurve = sin((u - 0.54) * 5.65) * sCurveAmp * curveFactor
    local backTaper = (u > 0.54) and max(0.32, 1.0 - ((u - 0.54) / 0.46) * 0.68) or 1.0
    local leanX = (1 - u) * (14 * leanFactor - recoilAmt * 12) + neckHook * fwdAmt * riseClamp
    local swayX = (1 - u) * sway

    s.x = ex + (sCurve * backTaper + leanX * backTaper + swayX * backTaper) * faceSign
    s.y = lerp(crY, crY - 11 + u * 21, ySpread)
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
  INTRO_CRATER.targetOpen = (act < 4 or p < 0.92) and 1.0 or 0.0
  INTRO_CRATER.morph = 0

  local tgtPitRx = BODY_PARTS.computeCraterTargetAperture(INTRO_SEGS, INTRO_CRATER, 72)
  local burstE = 0
  local collapseV = 0
  local pitRx = 0
  local slumpRx = 0

  if act == 2 then
    if p < 0.36 then
      local eu = smoothstep(seg(p, 0.25, 0.35))
      burstE = 1.0 - smoothstep(seg(p, 0.27, 0.42))
      local eruptR = lerp(14, 48, eu)
      pitRx = min(62, max(eruptR, tgtPitRx))
      collapseV = 0.14
    else
      burstE = max(0, 1.0 - smoothstep(seg(p, 0.27, 0.42)))
      pitRx = (tgtPitRx > 0) and tgtPitRx or 44
      collapseV = 0.24 + 0.12 * sin(fCount * 0.08)
    end
    slumpRx = min(98, max(pitRx * 1.48 + burstE * 14, pitRx + 18))
  elseif act == 3 then
    if p >= 0.64 and p <= 0.76 then
      burstE = 0.34 * (1.0 - seg(p, 0.64, 0.76))
    end
    pitRx = (tgtPitRx > 0) and tgtPitRx or 44
    collapseV = 0.28 + 0.14 * sin(fCount * 0.08)
    slumpRx = min(98, max(pitRx * 1.48 + burstE * 14, pitRx + 18))
  else
    local closeFade = 1.0 - smoothstep(seg(p, 0.90, 0.96))
    local rawPit = (tgtPitRx > 0) and tgtPitRx or (34 * closeFade)
    pitRx = rawPit * closeFade
    if p < 0.96 then
      collapseV = lerp(0.32, 0.85, seg(p, 0.84, 0.94))
      slumpRx = min(98, max(pitRx * 1.48 + 10, pitRx + 16))
    else
      local settleU = smoothstep(seg(p, 0.96, 1.00))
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
local function drawDiscreetDuneApproach(ex, ey, sx, sy, faceSign, approachP, fadeMul, fCount, detail)
  local fadeIn = smoothstep(seg(approachP, 0.28, M.TRAVEL_START))
  local alphaMaster = fadeIn * (fadeMul or 1.0)
  if alphaMaster <= 0.01 then return end

  local travelU = seg(approachP, M.TRAVEL_START, 1.0)
  local sHead = approachEase(travelU)
  local intensity = lerp(0.55, 1.00, smoothstep(travelU))
  local crY = ey + M.CRATER_Y
  local entryX = ex + SPIRAL_ENTRY_COS * SPIRAL_START_RAD * faceSign
  local entryY = crY + SPIRAL_ENTRY_SIN * SPIRAL_START_RAD * 0.44
  local dx0 = entryX - sx
  local dy0 = entryY - sy
  local d0 = max(1, sqrt(dx0 * dx0 + dy0 * dy0))
  local ux0, uy0 = dx0 / d0, dy0 / d0

  local extBack = 0.15 * (1.0 - smoothstep(seg(sHead, 0.0, 0.22)))
  local sMin = max(-extBack, sHead - 0.46)
  local bpx, bpy, bu, bdist = AP_BUF.px, AP_BUF.py, AP_BUF.u, AP_BUF.dist
  local invDen = 1 / (APPROACH_N - 1)
  for i = 1, APPROACH_N do
    local frac = (i - 1) * invDen
    local si = lerp(sMin, sHead, frac)
    bu[i] = frac
    if si >= 0 then
      bpx[i], bpy[i] = evalApproachPoint(sx, sy, ex, ey, faceSign, si)
    else
      local backDist = -si * 460
      bpx[i] = sx - ux0 * backDist
      bpy[i] = sy - uy0 * backDist
    end
  end

  bdist[APPROACH_N] = 0
  for i = APPROACH_N - 1, 1, -1 do
    local ddx = bpx[i + 1] - bpx[i]
    local ddy = bpy[i + 1] - bpy[i]
    bdist[i] = bdist[i + 1] + sqrt(ddx * ddx + ddy * ddy)
  end

  local hx, hy = bpx[APPROACH_N], bpy[APPROACH_N]
  local hdx = bpx[APPROACH_N] - bpx[APPROACH_N - 1]
  local hdy = bpy[APPROACH_N] - bpy[APPROACH_N - 1]
  local hLen = sqrt(hdx * hdx + hdy * hdy)
  local ca, sa = ux0, uy0
  if hLen > 1e-4 then
    ca, sa = hdx / hLen, hdy / hLen
  end
  local nx, ny = -sa, ca

  -- Layer 1: Continuous tapered dune trench integrated into sand (zero black outline)
  local lx, ly, rx, ry = AP_BUF.lx, AP_BUF.ly, AP_BUF.rx, AP_BUF.ry
  local blx, bly, brx, bry = AP_BUF.blx, AP_BUF.bly, AP_BUF.brx, AP_BUF.bry
  local olx, oly, orx, ory = AP_BUF.olx, AP_BUF.oly, AP_BUF.orx, AP_BUF.ory
  local sumL, sumR = 0, 0
  for i = 1, APPROACH_N do
    local u = bu[i]
    local tx, ty
    if i == 1 then
      tx, ty = bpx[2] - bpx[1], bpy[2] - bpy[1]
    elseif i == APPROACH_N then
      tx, ty = bpx[APPROACH_N] - bpx[APPROACH_N - 1], bpy[APPROACH_N] - bpy[APPROACH_N - 1]
    else
      tx, ty = bpx[i + 1] - bpx[i - 1], bpy[i + 1] - bpy[i - 1]
    end
    local dlen = sqrt(tx * tx + ty * ty)
    if dlen > 1e-4 then
      tx, ty = tx / dlen, ty / dlen
    else
      tx, ty = ca, sa
    end
    local tnx, tny = -ty, tx
    local tailEnv = smoothstep(seg(u, 0.0, 0.26))
    local noseEnv = 1.0 - 0.32 * smoothstep(seg(u, 0.88, 1.0))
    local halfW = (11 + 17 * intensity) * (0.38 + 0.62 * (u ^ 0.7)) * (0.45 + 0.55 * tailEnv) * noseEnv
    local bumpL = 1.0 + 0.11 * sin(i * 1.9 + 0.8)
    local bumpR = 1.0 + 0.11 * sin(i * 1.9 - 1.3)
    local outWL = halfW * 1.75 * bumpL
    local outWR = halfW * 1.75 * bumpR
    local rimWL = halfW * bumpL
    local rimWR = halfW * bumpR
    local bedW = halfW * 0.42
    olx[i] = bpx[i] + tnx * outWL
    oly[i] = bpy[i] + tny * outWL
    orx[i] = bpx[i] - tnx * outWR
    ory[i] = bpy[i] - tny * outWR
    lx[i]  = bpx[i] + tnx * rimWL
    ly[i]  = bpy[i] + tny * rimWL
    rx[i]  = bpx[i] - tnx * rimWR
    ry[i]  = bpy[i] - tny * rimWR
    blx[i] = bpx[i] + tnx * bedW
    bly[i] = bpy[i] + tny * bedW
    brx[i] = bpx[i] - tnx * bedW
    bry[i] = bpy[i] - tny * bedW
    sumL = sumL + (lx[i] + ly[i])
    sumR = sumR + (rx[i] + ry[i])
  end

  local litIsL = (sumL <= sumR)
  local litX, litY   = litIsL and lx or rx,   litIsL and ly or ry
  local shX,  shY    = litIsL and rx or lx,   litIsL and ry or ly
  local bLitX, bLitY = litIsL and blx or brx, litIsL and bly or bry
  local bShX,  bShY  = litIsL and brx or blx, litIsL and bry or bly
  local oLitX, oLitY = litIsL and olx or orx, litIsL and oly or ory
  local oShX,  oShY  = litIsL and orx or olx, litIsL and ory or oly

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")

  -- Outer diffuse sand shoulders
  for i = 1, APPROACH_N - 1 do
    local uMid = (bu[i] + bu[i + 1]) * 0.5
    local fade = (uMid ^ 1.85) * alphaMaster
    if fade > 0.004 then
      vg.setFillColor(PSAND.lipMid, 0.16 * fade)
      fillApproachQuad(oLitX[i], oLitY[i], oLitX[i + 1], oLitY[i + 1], litX[i + 1], litY[i + 1], litX[i], litY[i])
      vg.setFillColor(PSAND.lipShade, 0.22 * fade)
      fillApproachQuad(shX[i], shY[i], shX[i + 1], shY[i + 1], oShX[i + 1], oShY[i + 1], oShX[i], oShY[i])
    end
  end

  -- Sculpted trench rims & concave central bed (matched lit/shaded inner edges)
  for i = 1, APPROACH_N - 1 do
    local uMid = (bu[i] + bu[i + 1]) * 0.5
    local fade = (uMid ^ 1.85) * alphaMaster
    if fade > 0.004 then
      vg.setFillColor(PSAND.lipLit, 0.24 * fade)
      fillApproachQuad(litX[i], litY[i], litX[i + 1], litY[i + 1], bLitX[i + 1], bLitY[i + 1], bLitX[i], bLitY[i])
      vg.setFillColor(PSAND.lipDark, 0.42 * fade)
      fillApproachQuad(bLitX[i], bLitY[i], bLitX[i + 1], bLitY[i + 1], bShX[i + 1], bShY[i + 1], bShX[i], bShY[i])
      vg.setFillColor(PSAND.lipShade, 0.38 * fade)
      fillApproachQuad(bShX[i], bShY[i], bShX[i + 1], bShY[i + 1], shX[i + 1], shY[i + 1], shX[i], shY[i])
    end
  end

  -- Scattered soft sand crumbs/mounds breaking up rim silhouettes naturally
  local stepRim = detail and 2 or 3
  local segVeil = detail and 10 or 8
  for i = 3, APPROACH_N - 2, stepRim do
    local u = bu[i]
    local fade = (u ^ 1.85) * alphaMaster
    if fade > 0.015 then
      local rDot = 2.0 + u * 2.6
      if detail then
        vg.push()
        vg.mulAlpha(0.24 * fade)
        vg.setFillGradient(setRad(GRADS.sandBurialVeil, bpx[i], bpy[i], 2, bpx[i], bpy[i], rDot * 5.2))
        vg.fillCircle(bpx[i], bpy[i], rDot * 5.2, segVeil)
        vg.setFillGradient(nil)
        vg.pop()
      end
      vg.setFillColor(PSAND.lipLit, 0.26 * fade)
      vg.fillCircle(litX[i], litY[i], rDot, 6)
      vg.setFillColor(PSAND.lipDark, 0.26 * fade)
      vg.fillCircle(shX[i], shY[i], rDot * 0.92, 6)
    end
  end

  -- Discontinuous soft sand-slide creases along trench bed (no hard black cracks)
  vg.setLineWidth(1.3)
  for i = 2, APPROACH_N - 1 do
    if i % 3 ~= 0 then
      local uMid = (bu[i] + bu[i + 1]) * 0.5
      local fade = (uMid ^ 1.85) * alphaMaster
      if fade > 0.02 then
        local jit0 = sin(i * 2.1 + 0.4) * 1.8
        local jit1 = sin((i + 1) * 2.1 + 0.4) * 1.8
        vg.setStrokeColor(PSAND.lipDark, 0.30 * fade)
        vg.beginPath()
        vg.moveTo(bpx[i] + nx * jit0, bpy[i] + ny * jit0)
        vg.lineTo(bpx[i + 1] + nx * jit1, bpy[i + 1] + ny * jit1)
        vg.stroke()
      end
    end
  end

  -- Layer 2: Continuous sinuous dune ridge (2 separated passes over 5 overlapping nodes, zero spikes!)
  local segE = detail and 16 or 10
  for k = 1, 5 do
    local wx, wy, wtx, wty = sampleApproachTrailBack(bpx, bpy, bdist, APPROACH_N, SW_DISTS[k], hx, hy, ca, sa)
    local uK = (k - 1) / 4
    SW_X[k] = wx
    SW_Y[k] = wy
    SW_ANG[k] = atan2(wty, wtx)
    SW_RX[k] = lerp(lerp(36, 48, intensity), lerp(18, 26, intensity), uK)
    SW_RY[k] = lerp(lerp(16, 21, intensity), lerp(8, 11, intensity), uK)
    local baseLift = lerp(lerp(3.2, 6.2, intensity), lerp(1.2, 2.4, intensity), uK)
    local heave = sin(fCount * 0.16 - (k - 1) * 0.65) * lerp(1.3, 0.6, uK)
    SW_LIFT[k] = max(0.5, baseLift + heave)
    SW_A[k] = lerp(0.86, 0.40, uK) * alphaMaster
  end

  -- Pass A: all 5 valley shadows first so nodes merge into one continuous dune ridge
  for k = 5, 1, -1 do
    local wRx = SW_RX[k] * 1.20
    local yRatio = SW_RY[k] / max(1, SW_RX[k])
    vg.push()
    vg.translate(SW_X[k] + 2.5, SW_Y[k] + 4.0)
    vg.rotate(SW_ANG[k])
    vg.scale(1.0, yRatio)
    vg.mulAlpha(SW_A[k] * 0.48)
    vg.setFillGradient(setRad(GRADS.duneWaveShadeF1, 0, 0, 2, 0, 0, wRx))
    vg.fillCircle(0, 0, wRx, segE)
    vg.setFillGradient(nil)
    vg.pop()
  end

  -- Pass B: all 5 sunlit crests on top (integrated sand tone, zero harsh ovals)
  for k = 5, 1, -1 do
    local wRx = SW_RX[k]
    local yRatio = SW_RY[k] / max(1, wRx)
    vg.push()
    vg.translate(SW_X[k], SW_Y[k] - SW_LIFT[k] * 0.45)
    vg.rotate(SW_ANG[k])
    vg.scale(1.0, yRatio)
    vg.mulAlpha(SW_A[k] * 0.62)
    vg.setFillGradient(setRad(GRADS.duneWaveLitF1, 0, 0, 2, 0, 0, wRx))
    vg.fillCircle(0, 0, wRx, segE)
    vg.setFillGradient(nil)
    vg.pop()
  end

  -- Pass C: subtle low convex sand crest mound only on prow nodes k=1,2 (zero dark outline)
  for k = 2, 1, -1 do
    local cw = (k == 1) and lerp(22, 32, intensity) or lerp(18, 25, intensity)
    local ch = (k == 1) and lerp(5.5, 8.8, intensity) or lerp(4.2, 6.8, intensity)
    local hw = cw * 0.5
    vg.push()
    vg.translate(SW_X[k], SW_Y[k] - SW_LIFT[k] * 0.55)
    vg.rotate(SW_ANG[k])
    vg.mulAlpha(0.36 * SW_A[k])
    POLY_PENT[1], POLY_PENT[2] = -hw, ch * 0.25
    POLY_PENT[3], POLY_PENT[4] = -hw * 0.52, -ch * 0.50
    POLY_PENT[5], POLY_PENT[6] = 0, -ch
    POLY_PENT[7], POLY_PENT[8] = hw * 0.56, -ch * 0.44
    POLY_PENT[9], POLY_PENT[10] = hw, ch * 0.24
    vg.setFillColor(PSAND.lipMid, 1.0)
    tracePolyN(POLY_PENT, 10)
    vg.fill()

    POLY_TRI[1], POLY_TRI[2] = -hw, ch * 0.25
    POLY_TRI[3], POLY_TRI[4] = -hw * 0.52, -ch * 0.50
    POLY_TRI[5], POLY_TRI[6] = 0, -ch
    vg.setFillColor(PSAND.lipLit, 0.90)
    tracePolyN(POLY_TRI, 6)
    vg.fill()

    POLY_TRI[1], POLY_TRI[2] = 0, -ch
    POLY_TRI[3], POLY_TRI[4] = hw * 0.56, -ch * 0.44
    POLY_TRI[5], POLY_TRI[6] = hw, ch * 0.24
    vg.setFillColor(PSAND.lipShade, 0.72)
    tracePolyN(POLY_TRI, 6)
    vg.fill()
    vg.pop()
  end

  -- Layer 3: Subtle leading sand slip arcs, low dust puffs & rolling grains
  local headAng = atan2(sa, ca)
  local arcSteps = detail and 8 or 5
  for aIdx = 0, 1 do
    local rip = (fCount * 0.036 + aIdx * 0.5) % 1
    local rArc = 22 + rip * 26
    local ax = hx + ca * (8 + rip * 14)
    local ay = hy + sa * (6 + rip * 10)
    vg.setStrokeColor(PSAND.dustLit, (1 - rip) * 0.30 * alphaMaster * intensity)
    vg.setLineWidth(lerp(1.6, 1.2, rip))
    vg.beginPath()
    for stp = 0, arcSteps do
      local a = headAng - 0.72 + (stp / arcSteps) * 1.44
      local px = ax + cos(a) * rArc
      local py = ay + sin(a) * rArc * 0.62
      if stp == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.stroke()
  end

  local segDust = detail and 12 or 8
  for i = 1, #APPROACH_DUST_PUFFS, detail and 1 or 2 do
    local pf = APPROACH_DUST_PUFFS[i]
    local age = (fCount * pf.rate + pf.phase) % 1
    local env = sin(age * PI)
    if env > 0.05 then
      local lat = pf.side * (pf.lat + age * 8)
      local px = hx + ca * (pf.fwd - age * 10) + nx * lat
      local py = hy + sa * (pf.fwd - age * 10) + ny * lat - (pf.lift + age * 5)
      local prx = pf.rx * (0.76 + age * 0.34)
      local pry = pf.ry * (0.76 + age * 0.28)
      vg.push()
      vg.translate(px, py)
      vg.scale(1.0, pry / max(1, prx))
      vg.mulAlpha(env * pf.a * alphaMaster)
      vg.setFillGradient(setRad(GRADS.duneDustCloudF1, 0, 0, 2, 0, 0, prx))
      vg.fillCircle(0, 0, prx, segDust)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end

  for i = 1, #APPROACH_GRAINS, detail and 1 or 2 do
    local g = APPROACH_GRAINS[i]
    local age = (fCount * g.rate + g.phase) % 1
    local lat = g.side * (8 + g.spread * age)
    local px = hx + ca * (g.fwd - age * 10) + nx * lat
    local py = hy + sa * (g.fwd - age * 10) + ny * lat - sin(age * PI) * g.h
    local sz = max(1.0, g.sz * (1.05 - age * 0.38))
    vg.setFillColor(g.lit and PSAND.dustLit or PSAND.lipShade, (1 - age * 0.65) * 0.66 * alphaMaster * intensity)
    vg.fillCircle(px, py, sz, 5)
  end

  vg.pop()
end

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

  -- Shallow inward sand mist & 6 fine grains sliding toward funnel center (no spiked dome)
  local segMist = (not graphicsQuality.isPerformance()) and 14 or 10
  local mRx = lerp(18, 42, eu)
  local mRy = mRx * 0.44
  vg.push()
  vg.translate(cx, cy + 1)
  vg.scale(1.0, mRy / max(1, mRx))
  vg.mulAlpha(0.24 * eu)
  vg.setFillGradient(setRad(GRADS.craterDustPlumeF1, 0, 0, 2, 0, 0, mRx))
  vg.fillCircle(0, 0, mRx, segMist)
  vg.setFillGradient(nil)
  vg.pop()

  for i = 1, #FUNNEL_GRAINS do
    local g = FUNNEL_GRAINS[i]
    local gu = (fc * 0.045 + g.phase) % 1
    local gr = lerp(g.r0, g.r1, gu * gu)
    local gx = cx + cos(g.a) * gr
    local gy = cy + sin(g.a) * gr * 0.44
    vg.setFillColor(g.lit and PSAND.dustLit or PSAND.lipMid, sin(gu * PI) * 0.62 * eu)
    vg.fillCircle(gx, gy, g.sz, 5)
  end
end

-- Draws volumetric ochre dust plume billowing upward + lateral rim clouds during Act 2A breach (p = 0.25..0.44)
local function drawBreachDustPlume(cx, cy, du, detail)
  if du <= 0.01 or du >= 1.0 then return end
  local segDust = detail and 16 or 10
  local easeAll = 1 - (1 - du) * (1 - du)
  local envAll = sin(du * PI)
  vg.push()
  for side = -1, 1, 2 do
    local lx = cx + side * lerp(34, 78, easeAll)
    local ly = cy + 6
    local lrx = lerp(24, 42, easeAll)
    local lry = lrx * 0.44
    vg.push()
    vg.mulAlpha(envAll * 0.40)
    vg.setFillGradient(setRad(GRADS.craterDustPlumeF1, lx, ly, 2, lx, ly, lrx))
    vg.fillEllipse(lx, ly, lrx, lry, 0, segDust)
    vg.setFillGradient(nil)
    vg.pop()
  end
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

-- Subtle sand veil & fine grains shedding off embedded lances as segs 3, 5, 8 emerge
local function drawLanceSandShed(segs, p, fCount, detail)
  if p < 0.28 or p > 0.48 then return end
  local fadeOut = 1.0 - seg(p, 0.42, 0.48)
  if fadeOut <= 0.01 then return end
  local segVeil = detail and 12 or 8
  local gCount = detail and 3 or 2
  vg.push()
  for k = 1, #LANCE_SHED_SEGS do
    local s = segs[LANCE_SHED_SEGS[k]]
    if s and (not s.submerged) and s.z > 2 and s.z < 88 then
      local shedEnv = sin(clamp01((s.z - 2) / 86) * PI) * fadeOut
      if shedEnv > 0.04 then
        local vx = s.sx + ((k % 2 == 0) and 4 or -4)
        local vy = s.sy + 4
        vg.push()
        vg.mulAlpha(0.30 * shedEnv)
        vg.setFillGradient(setRad(GRADS.craterDustPlumeF1, vx, vy, 2, vx, vy, 16))
        vg.fillEllipse(vx, vy, 16, 10, 0, segVeil)
        vg.setFillGradient(nil)
        vg.pop()

        for g = 1, gCount do
          local gu = (fCount * 0.065 + k * 0.31 + g * 0.33) % 1
          local gx = s.sx + ((g == 2) and 1 or -1) * (3 + gu * 9)
          local gy = s.sy - 2 + gu * gu * 22
          local sz = 1.3 + (g % 2) * 0.7
          vg.setFillColor((g % 2 == 1) and PSAND.dustLit or PSAND.lipMid, (1 - gu * 0.65) * 0.70 * shedEnv)
          vg.fillCircle(gx, gy, sz, 5)
        end
      end
    end
  end
  vg.pop()
end

-- Draws 14 sandstone boulder shards arcing skyward with ground contact shadows, bounce & impact puffs
local function drawBreachBoulders(cx, cy, bu, detail)
  if bu <= 0.01 or bu >= 1.0 then return end
  local segPuff = detail and 10 or 7
  vg.push()
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")
  for i = 1, #BREACH_BOULDERS do
    local b = BREACH_BOULDERS[i]
    local lu = clamp01((bu - b.delay) / max(0.25, 1.0 - b.delay))
    if lu > 0.02 and lu < 0.99 then
      local ca = cos(b.ang)
      local sa = sin(b.ang)
      local gx, gy, zArc, rotAng, alpha, puffU
      if lu <= 0.72 then
        local au = lu / 0.72
        gx = cx + ca * (b.dist * au)
        gy = cy + sa * (b.dist * 0.34 * au)
        zArc = 4 * au * (1 - au) * b.h
        rotAng = b.rot * au * 2.2
        alpha = 1.0
        puffU = -1
      else
        local su = (lu - 0.72) / 0.28
        local slide = 6 * min(1.0, su * 1.8)
        gx = cx + ca * (b.dist + slide)
        gy = cy + sa * ((b.dist + slide) * 0.34)
        if su < 0.38 then
          local hopU = seg(su, 0.00, 0.38)
          zArc = sin(hopU * PI) * (b.sz * 0.85)
        else
          zArc = 0
        end
        rotAng = b.rot * (2.2 + su * 0.45)
        alpha = 1.0 - smoothstep(seg(su, 0.48, 1.00))
        puffU = (su <= 0.52) and (su / 0.52) or -1
      end

      -- Soft elliptical contact shadow on desert floor
      local shScale = max(0.25, 1.0 - zArc / 220)
      vg.setFillColor(PSAND.lipDark, 0.26 * shScale * alpha)
      vg.fillEllipse(gx, gy + 2, b.sz * (0.72 + 0.22 * shScale), b.sz * 0.32, 0, 8)

      -- Subtle sand puff on boulder impact
      if puffU >= 0 and puffU < 1.0 then
        local prx = b.sz * (1.1 + puffU * 1.4)
        local pry = prx * 0.46
        vg.push()
        vg.mulAlpha(sin(puffU * PI) * 0.42)
        vg.setFillGradient(setRad(GRADS.craterDustPlumeF1, gx, gy, 2, gx, gy, prx))
        vg.fillEllipse(gx, gy, prx, pry, 0, segPuff)
        vg.setFillGradient(nil)
        vg.pop()
      end

      if alpha > 0.02 then
        local py = gy - zArc
        local sz = b.sz * (1.0 - lu * 0.14)
        vg.push()
        vg.translate(gx, py)
        vg.rotate(rotAng)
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
    end
  end
  vg.pop()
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

-- Subtle single ground seismic wave (4 discontinuous ~55° open arcs + 4 flat dust puffs, zero ring/glow)
local function drawBreachGroundWave(cx, cy, wu, detail)
  if wu <= 0.01 or wu >= 0.99 then return end
  local ease = 1 - (1 - wu) * (1 - wu)
  local gRx = lerp(54, 178, ease)
  local gRy = gRx * 0.42
  local fade = 1.0 - wu
  local groundSteps = detail and 8 or 5
  local segDust = detail and 12 or 8

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")
  for arcIdx = 0, 3 do
    local a0 = arcIdx * (PI * 0.5) + 0.30
    local a1 = a0 + 0.96
    vg.setStrokeColor(PSAND.lipDark, fade * 0.42)
    vg.setLineWidth(lerp(3.6, 1.3, ease))
    traceOpenEllipseArc(cx, cy, gRx, gRy, a0, a1, groundSteps)
    vg.stroke()

    vg.setStrokeColor(PSAND.lipLit, fade * 0.50)
    vg.setLineWidth(lerp(1.8, 0.8, ease))
    traceOpenEllipseArc(cx, cy - 1.0, gRx * 0.99, gRy * 0.98, a0 + 0.05, a1 - 0.05, groundSteps)
    vg.stroke()
  end

  local puffCount = detail and 4 or 2
  for pIdx = 0, puffCount - 1 do
    local pa = (pIdx / puffCount) * TAU + 0.78
    local px = cx + cos(pa) * gRx
    local py = cy + sin(pa) * gRy - 2 - ease * 4
    local prx = lerp(18, 28, ease)
    local pry = prx * 0.44
    vg.push()
    vg.mulAlpha(fade * 0.34)
    vg.setFillGradient(setRad(GRADS.craterDustPlumeF1, px, py, 2, px, py, prx))
    vg.fillEllipse(px, py, prx, pry, 0, segDust)
    vg.setFillGradient(nil)
    vg.pop()
  end
  vg.pop()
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
  local bx, by, _, _, _, _, faceSign = resolveAnchors(e, nil)
  COIL_OPTS.x = bx
  COIL_OPTS.y = by
  COIL_OPTS.facing = faceSign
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
  local ex, ey, _, _, _, _, faceSign = resolveAnchors(e, nil)
  local fCount = fc or (e and e.introAnimFrame) or 0
  local crY = ey + M.CRATER_Y

  if prog < 0.25 then
    COIL_OPTS.x = ex
    COIL_OPTS.y = crY
    COIL_OPTS.facing = faceSign
    COIL_OPTS.phase = fCount * 0.05
    BODY_PARTS.buildPoseChain(outSegs, "subterranean_crest", COIL_OPTS)
  elseif prog < 0.54 then
    local neckArch = smoothstep(seg(prog, 0.42, 0.54)) * 0.65
    buildTowerPose(outSegs, ex, crY, faceSign, seg(prog, 0.25, 0.44), neckArch, 0, 0, fCount)
  elseif prog < 0.84 then
    local neckArch, recoilAmt, roarReach
    if prog < 0.64 then
      local uA = smoothstep(seg(prog, 0.54, 0.64))
      neckArch = lerp(0.65, 0.85, uA)
      recoilAmt = uA
      roarReach = 0
    else
      local burst = smoothstep(seg(prog, 0.64, 0.72))
      neckArch = 0.85
      recoilAmt = 1.0 - burst
      roarReach = burst * (1.0 - 0.18 * seg(prog, 0.76, 0.84))
    end
    buildTowerPose(outSegs, ex, crY, faceSign, 1.0, neckArch, recoilAmt, roarReach, fCount)
  else
    local blend = smoothstep(seg(prog, 0.84, 1.00))
    buildTowerPose(outSegs, ex, crY, faceSign, 1.0, 0.85 * (1 - blend), 0, 0.82 * (1 - blend), fCount)
    COIL_OPTS.x = ex
    COIL_OPTS.y = ey
    COIL_OPTS.facing = faceSign
    COIL_OPTS.phase = fCount * 0.05
    BODY_PARTS.buildPoseChain(TARGET_COIL_SEGS, "coil_s", COIL_OPTS)
    for i = 1, SEG_COUNT do
      local a, b = outSegs[i], TARGET_COIL_SEGS[i]
      a.x = lerp(a.x, b.x, blend)
      a.y = lerp(a.y, b.y, blend)
      a.z = lerp(a.z, b.z, blend)
      a.submerged = (prog < 0.92) and (a.z < -8) or false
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
  local act, classicP, approachP, craterOpen, jawOpen = M.getBossActInfo(e)
  local ex, ey, sx, sy, _, _, faceSign, approachDur = resolveAnchors(e, nil)
  local crY = ey + M.CRATER_Y

  -- ACT 0: calm desert pan out -> discreet elongated dune approach -> smooth crossfade into Act 1A crest
  if act == 0 then
    if approachP < 0.28 then return end
    local crestBlend = smoothstep(seg(approachP, 0.88, 1.00)) * 0.50
    local discreetMul = 1.0 - crestBlend * 0.55
    drawDiscreetDuneApproach(ex, ey, sx, sy, faceSign, approachP, discreetMul, fCount, detail)
    if crestBlend > 0.01 then
      local travelU = seg(approachP, M.TRAVEL_START, 1.0)
      local sHead = approachEase(travelU)
      local sTail = max(0, sHead - 0.30)
      for i = 1, 12 do
        local frac = (i - 1) / 11
        local si = lerp(sTail, sHead, frac)
        local ax, ay = evalApproachPoint(sx, sy, ex, ey, faceSign, si)
        SPIRAL_TRAIL[i].x = ax
        SPIRAL_TRAIL[i].y = ay
        SPIRAL_TRAIL[i].r = 22 + frac * 12
      end
      local headPt = SPIRAL_TRAIL[12]
      local prevPt = SPIRAL_TRAIL[11]
      local headAng = atan2(headPt.y - prevPt.y, headPt.x - prevPt.x)
      vg.push()
      vg.mulAlpha(crestBlend)
      BODY_PARTS.drawSubterraneanCrest(headPt.x, headPt.y, headAng, 0.0, fCount, SPIRAL_TRAIL, 12)
      vg.pop()
    end
    return
  end

  local p = classicP

  -- ACT 1 (0.00..0.25): Seismic crest spiraling inward -> organic collapse funnel
  if act == 1 then
    local spiralU = smoothstep(seg(p, 0.00, 0.21))
    local endAng = lerp(SPIRAL_START_ANG, SPIRAL_END_ANG, spiralU)
    local rawStartAng = endAng - 1.95
    if approachDur > 0 and rawStartAng < SPIRAL_START_ANG then
      for i = 1, 12 do
        local frac = (i - 1) / 11
        local ang = lerp(rawStartAng, endAng, frac)
        if ang >= SPIRAL_START_ANG then
          local rad = lerp(SPIRAL_START_RAD, SPIRAL_END_RAD, seg(ang, SPIRAL_START_ANG, SPIRAL_END_ANG))
          SPIRAL_TRAIL[i].x = ex + cos(ang) * rad * faceSign
          SPIRAL_TRAIL[i].y = crY + sin(ang) * rad * 0.44
          SPIRAL_TRAIL[i].r = 22 + frac * 12
        else
          local backFrac = (SPIRAL_START_ANG - ang) / 1.95
          local sBack = max(0, 1.0 - backFrac * 0.30)
          local ax, ay = evalApproachPoint(sx, sy, ex, ey, faceSign, sBack)
          SPIRAL_TRAIL[i].x = ax
          SPIRAL_TRAIL[i].y = ay
          SPIRAL_TRAIL[i].r = 22 + frac * 12
        end
      end
    else
      local startAng = max(SPIRAL_START_ANG, rawStartAng)
      for i = 1, 12 do
        local frac = (i - 1) / 11
        local ang = lerp(startAng, endAng, frac)
        local rad = lerp(SPIRAL_START_RAD, SPIRAL_END_RAD, seg(ang, SPIRAL_START_ANG, SPIRAL_END_ANG))
        SPIRAL_TRAIL[i].x = ex + cos(ang) * rad * faceSign
        SPIRAL_TRAIL[i].y = crY + sin(ang) * rad * 0.44
        SPIRAL_TRAIL[i].r = 22 + frac * 12
      end
    end
    local headPt = SPIRAL_TRAIL[12]
    local prevPt = SPIRAL_TRAIL[11]
    local headAng = atan2(headPt.y - prevPt.y, headPt.x - prevPt.x)
    if approachDur > 0 and p < 0.06 then
      local fadeT = smoothstep(seg(p, 0.00, 0.06))
      local discreetMul = (1.0 - fadeT) * 0.725
      local crestBlend = lerp(0.50, 1.00, fadeT)
      drawDiscreetDuneApproach(ex, ey, sx, sy, faceSign, 1.0, discreetMul, fCount, detail)
      vg.push()
      vg.mulAlpha(crestBlend)
      BODY_PARTS.drawSubterraneanCrest(headPt.x, headPt.y, headAng, 0.0, fCount, SPIRAL_TRAIL, 12)
      vg.pop()
    else
      BODY_PARTS.drawSubterraneanCrest(headPt.x, headPt.y, headAng, 0.0, fCount, SPIRAL_TRAIL, 12)
    end

    if p >= 0.19 then
      drawCollapseFunnel(ex, crY, seg(p, 0.19, 0.25), fCount)
    end
    return
  end

  -- ACTS 2, 3, 4: Compute skeletal pose
  local useClip = true
  local shAlpha = 0.0
  local shakeX, shakeY = 0, 0
  local neckArch, recoilAmt, roarReach = 0, 0, 0
  local riseFrac = 1.0

  if act == 2 then
    riseFrac = seg(p, 0.25, 0.44)
    neckArch = smoothstep(seg(p, 0.42, 0.54)) * 0.65
    buildTowerPose(INTRO_SEGS, ex, crY, faceSign, riseFrac, neckArch, 0, 0, fCount)
    shAlpha = smoothstep(seg(p, 0.30, 0.54)) * 0.72
  elseif act == 3 then
    if p < 0.64 then
      -- Act 3A: anticipation recoil while jaws open 0.22 -> 1.0
      local uA = smoothstep(seg(p, 0.54, 0.64))
      neckArch = lerp(0.65, 0.85, uA)
      recoilAmt = uA
      shakeX = sin(fCount * 2.1) * 1.4 * uA
      shakeY = cos(fCount * 2.5) * 1.0 * uA
    else
      -- Act 3B: seismic roar thrust with open maw aimed at battlefield (never banner)
      local burst = smoothstep(seg(p, 0.64, 0.72))
      neckArch = 0.85
      recoilAmt = 1.0 - burst
      roarReach = burst * (1.0 - 0.18 * seg(p, 0.76, 0.84))
      local roarShake = (1.0 - seg(p, 0.64, 0.82)) * 2.0
      shakeX = sin(fCount * 2.7) * roarShake
      shakeY = cos(fCount * 3.1) * roarShake * 0.7
    end
    buildTowerPose(INTRO_SEGS, ex + shakeX, crY + shakeY, faceSign, 1.0, neckArch, recoilAmt, roarReach, fCount)
    shAlpha = 0.72
  else
    -- Act 4 (0.84..1.00): smooth blend from king-cobra strike straight into combat coil_s
    local blend = smoothstep(seg(p, 0.84, 1.00))
    M.copyPoseAtProgress(INTRO_SEGS, e, p, fCount)
    useClip = (p < 0.94)
    shAlpha = lerp(0.72, 1.00, blend)
  end

  -- Sync dynamic granular crater directly against current INTRO_SEGS
  syncIntroCrater(ex, crY, p, act, craterOpen, fCount)
  local craterVisible = (INTRO_CRATER.pitRx > 1.2 or INTRO_CRATER.slumpRx > 1.8)

  -- 1. Ground shadow behind worm (soft fade-in matching body height)
  if shAlpha > 0.02 and BODY_PARTS.allowInlineShadow(e) then
    vg.push()
    vg.mulAlpha(shAlpha)
    BODY_PARTS.drawGroundShadows(INTRO_SEGS, 0.0, false)
    vg.pop()
  end

  -- 1B. Subtle single ground seismic wave expanding outside crater rim during Act 2A breach
  if act == 2 and p >= 0.25 and p <= 0.41 then
    drawBreachGroundWave(ex, crY, seg(p, 0.25, 0.41), detail)
  end

  -- 2. Back pit & rear organic sand mounds of crater
  if craterVisible then
    BODY_PARTS.drawCraterBack(ex, crY, INTRO_CRATER.rx, INTRO_CRATER.ry, INTRO_CRATER.open, 0.0, fCount, INTRO_CRATER)
  end

  -- 3. Worm body clipped cleanly beneath dynamic crater front lip (zero bleed!)
  INTRO_BODY_OPTS.sensoryPulse = (act == 3) and ((p >= 0.64) and 0.95 or 0.65) or ((act == 2) and 0.45 or 0.15)
  INTRO_CTX.jawOpen = jawOpen
  INTRO_CTX.fc = fCount
  INTRO_CTX.faceSign = faceSign

  if useClip and INTRO_CRATER.pitRx > 1.5 then
    BODY_PARTS.prepareCraterSlot(CRATER_SLOT, ex, crY, INTRO_CRATER.pitRx, INTRO_CRATER.pitRy, crY + 215, INTRO_CRATER.slumpRx)
    vg.clip(introCraterMaskCb, renderIntroWormCb)
  else
    renderIntroWormCb()
  end

  -- 3B. Subtle sand cascade falling off elevated plates & embedded lances during Act 2 -> early Act 3
  if p >= 0.27 and p <= 0.58 and BODY_PARTS.drawAirborneSandCascade then
    local cascadeA = smoothstep(seg(p, 0.27, 0.34)) * (1.0 - smoothstep(seg(p, 0.46, 0.58))) * 0.56
    if cascadeA > 0.01 then
      vg.push()
      vg.mulAlpha(cascadeA)
      BODY_PARTS.drawAirborneSandCascade(INTRO_SEGS, 0.0, fCount)
      vg.pop()
    end
  end
  if act == 2 and p >= 0.28 and p <= 0.48 then
    drawLanceSandShed(INTRO_SEGS, p, fCount, detail)
  end

  -- 4. Crater front berm, dust plumes & sliding/erupting sand grains OVER clip seam
  if craterVisible then
    BODY_PARTS.drawCraterFront(ex, crY, INTRO_CRATER.rx, INTRO_CRATER.ry, INTRO_CRATER.open, 0.0, fCount, INTRO_CRATER)
  end

  -- 5. Act 2 volumetric eruption dust plume + 14 flying sandstone boulders with bounce/settle
  if act == 2 then
    if p <= 0.44 then
      drawBreachDustPlume(ex, crY, seg(p, 0.25, 0.44), detail)
    end
    drawBreachBoulders(ex, crY, seg(p, 0.25, 0.54), detail)
  end

  -- 6. Act 3B roar VFX — fires STRICTLY once jawOpen >= 0.90!
  if act == 3 and p >= 0.64 and jawOpen >= 0.90 then
    local head = INTRO_SEGS[1]
    drawRoarShockwavesAndDust(head.sx, head.sy, head.angle, ex, crY, INTRO_CRATER.slumpRx, seg(p, 0.64, 0.84), detail)
  end
end

return M
