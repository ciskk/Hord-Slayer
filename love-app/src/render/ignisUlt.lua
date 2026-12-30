-- Ignis Passo Igneo (ULT): bounded, reusable world-space cosmetics. Times are 60 Hz frames.
local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")

local math_sin = math.sin
local math_cos = math.cos
local math_atan2 = math.atan2
local math_sqrt = math.sqrt
local math_floor = math.floor
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

M.CFG = {
  totalDuration = 144,   -- 2.4s at 60Hz
  ignitionFrames = 14,   -- 0.23s wings unfurl + 360 push + charge
  fadeFrames = 10,       -- 0.17s beam pinch & ash dissolve
  beamLength = 540,
  beamHalfWidth = 30,
  pushRadius = 115,
  tickInterval = 9,      -- ~13 ticks across 120 beam frames
  moveSpeedMult = 0.40,  -- 60% slower during ULT
  cooldownMax = 450,     -- 7.5s base cooldown
  scorchPersistFrames = 300, -- 5.0s post-ULT arena scorch persistence
  scorchGroundOffsetY = 12,  -- 2.5D ground projection offset below beam origin
}

local TRAIL_LIFE = 68
local SPACING = 16
local beamQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local plumeQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }

-- Pre-allocated continuous beam scorch trail pool (2D SDF grid mesh, zero-GC, zero-triangulate)
local MAX_SCORCH_TRAILS = 3
local MAX_SCORCH_SAMPLES = 28
local SCORCH_SAMPLE_SPACING = 10

local GRID_NU = 28
local GRID_NV = 15
local GRID_VERTS = GRID_NU * GRID_NV -- 420

local GRID_INDEX_MAP = {}
do
  local idx = 1
  for j = 0, GRID_NV - 2 do
    local row0 = j * GRID_NU
    local row1 = (j + 1) * GRID_NU
    for i = 0, GRID_NU - 2 do
      local a = row0 + i + 1
      local b = row0 + i + 2
      local c = row1 + i + 1
      local d = row1 + i + 2
      GRID_INDEX_MAP[idx]     = a
      GRID_INDEX_MAP[idx + 1] = b
      GRID_INDEX_MAP[idx + 2] = c
      GRID_INDEX_MAP[idx + 3] = b
      GRID_INDEX_MAP[idx + 4] = d
      GRID_INDEX_MAP[idx + 5] = c
      idx = idx + 6
    end
  end
end

local scorchGridMesh = nil
local scorchGridVerts = {}
for i = 1, GRID_VERTS do
  scorchGridVerts[i] = { 0, 0, 0, 0, 1, 1, 1, 1 }
end

local SCORCH_BLOTCH_STOPS = vg.compileStops({
  { 0.00, "rgba(17, 9, 8, 0.44)" },
  { 0.45, "rgba(22, 12, 11, 0.28)" },
  { 0.78, "rgba(30, 16, 14, 0.10)" },
  { 1.00, "rgba(30, 16, 14, 0.0)" },
})
local scorchBlotchGrad = {
  type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1,
  stopCount = SCORCH_BLOTCH_STOPS.stopCount,
  stops = SCORCH_BLOTCH_STOPS.stops,
  colors = SCORCH_BLOTCH_STOPS.colors,
  stopsId = SCORCH_BLOTCH_STOPS.stopsId,
}
local SCORCH_HOTPOOL_STOPS = vg.compileStops({
  { 0.00, "rgba(255, 116, 30, 0.42)" },
  { 0.48, "rgba(210, 56, 16, 0.20)" },
  { 1.00, "rgba(180, 36, 12, 0.0)" },
})
local scorchHotPoolGrad = {
  type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1,
  stopCount = SCORCH_HOTPOOL_STOPS.stopCount,
  stops = SCORCH_HOTPOOL_STOPS.stops,
  colors = SCORCH_HOTPOOL_STOPS.colors,
  stopsId = SCORCH_HOTPOOL_STOPS.stopsId,
}
local SCORCH_HOTPOOL_EVO_STOPS = vg.compileStops({
  { 0.00, "rgba(255, 86, 36, 0.46)" },
  { 0.48, "rgba(196, 34, 30, 0.22)" },
  { 1.00, "rgba(148, 18, 22, 0.0)" },
})
local scorchHotPoolGradEvo = {
  type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1,
  stopCount = SCORCH_HOTPOOL_EVO_STOPS.stopCount,
  stops = SCORCH_HOTPOOL_EVO_STOPS.stops,
  colors = SCORCH_HOTPOOL_EVO_STOPS.colors,
  stopsId = SCORCH_HOTPOOL_EVO_STOPS.stopsId,
}

-- Pre-allocated Solar Beam mesh, spine buffers & compiled radial gradients (Fase 2, zero-GC)
local BEAM_SEGS = 18
local BEAM_STATIONS = BEAM_SEGS + 1
local BEAM_VERT_COUNT = BEAM_STATIONS * 2

local beamMesh = nil
local beamVerts = {}
for i = 1, BEAM_VERT_COUNT do
  beamVerts[i] = { 0, 0, 0, 0, 1, 1, 1, 1 }
end
local beamX = {}
local beamYC = {}
local beamProf = {}
local beamTipA = {}
for i = 1, BEAM_STATIONS do
  beamX[i] = 0
  beamYC[i] = 0
  beamProf[i] = 1
  beamTipA[i] = 1
end

local function makeRadGrad(rawStops)
  local compiled = vg.compileStops(rawStops)
  return {
    type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1,
    stopCount = compiled.stopCount,
    stops = compiled.stops,
    colors = compiled.colors,
    stopsId = compiled.stopsId,
  }
end

local function setRadGrad(grad, x, y, r0, r1)
  grad.x0 = x
  grad.y0 = y
  grad.r0 = r0
  grad.x1 = x
  grad.y1 = y
  grad.r1 = (r1 > 0.001) and r1 or 0.001
  return grad
end

local muzzleBloomGrad = makeRadGrad({
  { 0.00, "rgba(255, 246, 206, 0.72)" },
  { 0.34, "rgba(255, 168, 52, 0.42)" },
  { 0.70, "rgba(224, 62, 22, 0.16)" },
  { 1.00, "rgba(224, 62, 22, 0.0)" },
})
local muzzleBloomGradEvo = makeRadGrad({
  { 0.00, "rgba(255, 238, 196, 0.78)" },
  { 0.34, "rgba(255, 108, 42, 0.48)" },
  { 0.70, "rgba(212, 30, 42, 0.22)" },
  { 1.00, "rgba(212, 30, 42, 0.0)" },
})
local tipBloomGrad = makeRadGrad({
  { 0.00, "rgba(255, 250, 218, 0.85)" },
  { 0.38, "rgba(255, 152, 44, 0.46)" },
  { 0.74, "rgba(214, 54, 18, 0.15)" },
  { 1.00, "rgba(214, 54, 18, 0.0)" },
})
local tipBloomGradEvo = makeRadGrad({
  { 0.00, "rgba(255, 242, 206, 0.88)" },
  { 0.38, "rgba(255, 92, 44, 0.52)" },
  { 0.74, "rgba(196, 26, 40, 0.20)" },
  { 1.00, "rgba(196, 26, 40, 0.0)" },
})
local ignitionOrbGrad = makeRadGrad({
  { 0.00, "rgba(255, 252, 232, 0.94)" },
  { 0.28, "rgba(255, 206, 92, 0.72)" },
  { 0.62, "rgba(242, 92, 26, 0.34)" },
  { 1.00, "rgba(212, 44, 18, 0.0)" },
})
local heatRingGrad = makeRadGrad({
  { 0.00, "rgba(255, 138, 48, 0.36)" },
  { 0.48, "rgba(222, 74, 28, 0.22)" },
  { 0.82, "rgba(186, 46, 22, 0.08)" },
  { 1.00, "rgba(186, 46, 22, 0.0)" },
})

local function ensureBeamMesh()
  if beamMesh then return beamMesh end
  if not love or not love.graphics or not love.graphics.newMesh then return nil end
  beamMesh = love.graphics.newMesh(BEAM_VERT_COUNT, "strip", "stream")
  return beamMesh
end

local function drawBeamRibbonStrip(yOffTop, yOffBot, topR, topG, topB, topA, botR, botG, botB, botA, useAddBlend)
  local mesh = ensureBeamMesh()
  if not mesh then return end
  local vgAlpha = vg.getAlpha()
  if vgAlpha <= 0.002 then return end

  local vIdx = 1
  for i = 1, BEAM_STATIONS do
    local lx = beamX[i]
    local yc = beamYC[i]
    local prof = beamProf[i]
    local tipA = beamTipA[i]

    local tx, ty = vg.transformPoint(lx, yc + yOffTop * prof)
    local vt = beamVerts[vIdx]
    vt[1], vt[2] = tx, ty
    vt[5], vt[6], vt[7], vt[8] = topR, topG, topB, topA * tipA * vgAlpha
    vIdx = vIdx + 1

    local bx, by = vg.transformPoint(lx, yc + yOffBot * prof)
    local vb = beamVerts[vIdx]
    vb[1], vb[2] = bx, by
    vb[5], vb[6], vb[7], vb[8] = botR, botG, botB, botA * tipA * vgAlpha
    vIdx = vIdx + 1
  end

  mesh:setVertices(beamVerts)
  local lg = love.graphics
  local prevShader = lg.getShader()
  local prevBlend, prevAlphaBlend = lg.getBlendMode()
  if prevShader then lg.setShader() end
  if useAddBlend then
    lg.setBlendMode("add", "alphamultiply")
  else
    lg.setBlendMode("alpha", "alphamultiply")
  end
  lg.setColor(1, 1, 1, 1)
  lg.draw(mesh)
  if prevShader then lg.setShader(prevShader) end
  lg.setBlendMode(prevBlend, prevAlphaBlend)
end

local MAX_SCORCH_CRACKS = 16
local MAX_SCORCH_SHARDS = 20
local MAX_SCORCH_BLOTCHES = 24
local MAX_HOT_POOLS = 8
local MAX_SCORCH_EMBERS = 18
local MAX_RESIDUAL_FLAMES = 6
local RESIDUAL_FLAME_FRAMES = 40

local function pseudoRand(seed)
  local x = math_sin(seed) * 10000
  return x - math_floor(x)
end

local scorchTrails = {}
for i = 1, MAX_SCORCH_TRAILS do
  local su, sv, sl = {}, {}, {}
  for k = 1, MAX_SCORCH_SAMPLES do
    su[k] = 0
    sv[k] = 0
    sl[k] = 0
  end
  local gwx, gwy, guf, gsoot, gcar, gemb = {}, {}, {}, {}, {}, {}
  for k = 1, GRID_VERTS do
    gwx[k] = 0
    gwy[k] = 0
    guf[k] = 0
    gsoot[k] = 0
    gcar[k] = 0
    gemb[k] = 0
  end
  local blotches = {}
  for k = 1, MAX_SCORCH_BLOTCHES do
    blotches[k] = { x = 0, y = 0, rx = 20, ry = 12, rot = 0, alpha = 0.7, uFrac = 0 }
  end
  local hotPools = {}
  for k = 1, MAX_HOT_POOLS do
    hotPools[k] = { x = 0, y = 0, rx = 28, ry = 16, rot = 0, weight = 0.8, uFrac = 0, phase = 0 }
  end
  local cracks = {}
  for c = 1, MAX_SCORCH_CRACKS do
    cracks[c] = {
      x0 = 0, y0 = 0, x1 = 0, y1 = 0, x2 = 0, y2 = 0, x3 = 0, y3 = 0, x4 = 0, y4 = 0, x5 = 0, y5 = 0,
      bx = 0, by = 0, fx1 = 0, fy1 = 0, fx2 = 0, fy2 = 0,
      lw = 1.5, hasFork = false, isPrimary = (c <= 9), uFrac = 0, phase = 0,
    }
  end
  local shards = {}
  for k = 1, MAX_SCORCH_SHARDS do
    shards[k] = {
      x = 0, y = 0, rot = 0, sz = 4.0, uFrac = 0, isTop = (k % 2 == 1),
      p1x = 0, p1y = 0, p2x = 0, p2y = 0, p3x = 0, p3y = 0, p4x = 0, p4y = 0,
    }
  end
  local embers = {}
  for k = 1, MAX_SCORCH_EMBERS do
    embers[k] = {
      uFrac = 0, vBias = 0, phase = 0, speed = 0.014,
      drift = 1.0, sz = 1.8, isAsh = (k > 12),
    }
  end
  scorchTrails[i] = {
    active = false,
    recording = false,
    stamp = 0,
    seed = 0,
    originX = 0,
    originY = 0,
    angle = 0,
    ca = 1,
    sa = 0,
    length = 540,
    halfWidth = 30,
    isEvolved = false,
    activeAge = 0,
    postAge = 0,
    maxPostLife = M.CFG.scorchPersistFrames,
    reachFrac = 0,
    sampleCount = 0,
    samplesU = su,
    samplesV = sv,
    samplesLen = sl,
    liveU = 0,
    liveV = 0,
    liveLen = 540,
    hasLive = false,
    envelopeDirty = false,
    minU = 0,
    maxU = 540,
    minV = 0,
    maxV = 0,
    worldMinX = 0,
    worldMaxX = 0,
    worldMinY = 0,
    worldMaxY = 0,
    gridWX = gwx,
    gridWY = gwy,
    gridUFrac = guf,
    gridSoot = gsoot,
    gridChar = gcar,
    gridEmber = gemb,
    blotches = blotches,
    hotPools = hotPools,
    cracks = cracks,
    shards = shards,
    embers = embers,
  }
end

local activeScorchSlot = nil
local scorchStamp = 0

local function smoothstep01(t)
  if t <= 0 then return 0 end
  if t >= 1 then return 1 end
  return t * t * (3 - 2 * t)
end

local function clampVal(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

-- Exact distance to union of swept horizontal beam segments (rounded capsule ends, zero 90° corners)
local function distToSweptBeam(s, u, v)
  local sc = s.sampleCount
  local useLive = s.recording and s.hasLive
  local total = sc + (useLive and 1 or 0)
  if total <= 0 then return 9999 end

  local su = s.samplesU
  local sv = s.samplesV
  local sl = s.samplesLen
  local minD2 = math.huge

  for k = 1, total do
    local uk, vk, lk
    if k <= sc then
      uk, vk, lk = su[k], sv[k], sl[k]
    else
      uk, vk, lk = s.liveU, s.liveV, s.liveLen
    end
    local du = 0
    if u < uk then du = uk - u
    elseif u > uk + lk then du = u - (uk + lk) end
    local dv = v - vk
    local d2 = du * du + dv * dv
    if d2 < minD2 then minD2 = d2 end

    -- Exact interior fill between consecutive segments (zero gaps on fast/diagonal strafes)
    if k < total then
      local uB, vB, lB
      if (k + 1) <= sc then
        uB, vB, lB = su[k + 1], sv[k + 1], sl[k + 1]
      else
        uB, vB, lB = s.liveU, s.liveV, s.liveLen
      end
      local dvk = vB - vk
      if math_abs(dvk) > 0.001 then
        local t = (v - vk) / dvk
        if t >= 0 and t <= 1 then
          local u0 = uk + (uB - uk) * t
          local u1 = u0 + lk + (lB - lk) * t
          if u >= u0 and u <= u1 then
            return 0
          elseif u < u0 then
            local e = u0 - u
            if e * e < minD2 then minD2 = e * e end
          else
            local e = u - u1
            if e * e < minD2 then minD2 = e * e end
          end
        end
      end
      -- Also test midpoint segment for near-horizontal overlapping sweeps
      local um = (uk + uB) * 0.5
      local vm = (vk + vB) * 0.5
      local lm = (lk + lB) * 0.5
      local dmU = 0
      if u < um then dmU = um - u
      elseif u > um + lm then dmU = u - (um + lm) end
      local dmV = v - vm
      local dm2 = dmU * dmU + dmV * dmV
      if dm2 < minD2 then minD2 = dm2 end
    end
  end

  return math_sqrt(minD2)
end

-- World-space 3-octave inharmonic noise (never stretches or aligns with beam/strafe axis)
local function worldNoise2D(wx, wy, seed)
  local n1 = math_sin(wx * 0.029 + wy * 0.021 + seed * 1.73) * math_cos(wx * 0.017 - wy * 0.031 + seed * 3.11)
  local n2 = math_sin(wx * 0.061 - wy * 0.047 + seed * 4.37 + 1.2) * 0.65 + math_cos(wx * 0.043 + wy * 0.067 + seed * 2.19) * 0.35
  local n3 = math_sin(wx * 0.113 + wy * 0.097 + seed * 6.07 + 2.5)
  return n1 * 0.50 + n2 * 0.34 + n3 * 0.16
end

local function worldNoise2DInner(wx, wy, seed)
  local n1 = math_sin(wx * 0.037 - wy * 0.027 + seed * 2.81 + 0.9) * math_cos(wx * 0.023 + wy * 0.035 + seed * 5.03)
  local n2 = math_cos(wx * 0.071 + wy * 0.053 + seed * 1.49 + 2.1) * 0.65 + math_sin(wx * 0.051 - wy * 0.073 + seed * 3.89) * 0.35
  local n3 = math_cos(wx * 0.127 - wy * 0.103 + seed * 4.71 + 1.3)
  return n1 * 0.50 + n2 * 0.34 + n3 * 0.16
end

local function getSampleAt(s, k, sc)
  if k <= sc then
    return s.samplesU[k], s.samplesV[k], s.samplesLen[k]
  end
  return s.liveU, s.liveV, s.liveLen
end

local function rebuildScorchEnvelope(s)
  local sc = s.sampleCount
  local useLive = s.recording and s.hasLive
  local total = sc + (useLive and 1 or 0)
  if total <= 0 then
    s.envelopeDirty = false
    return
  end

  local minU, maxU = math.huge, -math.huge
  local gMinV, gMaxV = math.huge, -math.huge
  for k = 1, total do
    local uk, vk, lk = getSampleAt(s, k, sc)
    if uk < minU then minU = uk end
    if uk + lk > maxU then maxU = uk + lk end
    if vk < gMinV then gMinV = vk end
    if vk > gMaxV then gMaxV = vk end
  end
  if maxU <= minU then maxU = minU + math_max(10, s.length) end

  s.minU = minU
  s.maxU = maxU
  s.minV = gMinV
  s.maxV = gMaxV

  local hw = s.halfWidth
  local seed = s.seed
  local ox, oy = s.originX, s.originY
  local ca, sa = s.ca, s.sa
  local spanU = math_max(20, maxU - minU)

  -- Generous outer margin guarantees soot always hits 0 alpha well before mesh border
  local pad = hw * 2.65
  local gMinU = minU - pad
  local gMaxU = maxU + pad
  local gMinVB = gMinV - pad
  local gMaxVB = gMaxV + pad

  local x1 = ox + ca * gMinU - sa * gMinVB
  local y1 = oy + sa * gMinU + ca * gMinVB
  local x2 = ox + ca * gMaxU - sa * gMinVB
  local y2 = oy + sa * gMaxU + ca * gMinVB
  local x3 = ox + ca * gMaxU - sa * gMaxVB
  local y3 = oy + sa * gMaxU + ca * gMaxVB
  local x4 = ox + ca * gMinU - sa * gMaxVB
  local y4 = oy + sa * gMinU + ca * gMaxVB
  s.worldMinX = math_min(x1, x2, x3, x4)
  s.worldMaxX = math_max(x1, x2, x3, x4)
  s.worldMinY = math_min(y1, y2, y3, y4)
  s.worldMaxY = math_max(y1, y2, y3, y4)

  -- 1. Evaluate 2D SDF + multi-octave world-space noise across 28 x 15 grid
  local gwx, gwy, guf = s.gridWX, s.gridWY, s.gridUFrac
  local gsoot, gcar, gemb = s.gridSoot, s.gridChar, s.gridEmber
  local gridSpanU = gMaxU - gMinU
  local gridSpanV = gMaxVB - gMinVB
  local idx = 1

  for j = 0, GRID_NV - 1 do
    local fv = j / (GRID_NV - 1)
    local v = gMinVB + gridSpanV * fv
    local isEdgeJ = (j == 0 or j == GRID_NV - 1)
    for i = 0, GRID_NU - 1 do
      local fu = i / (GRID_NU - 1)
      local u = gMinU + gridSpanU * fu
      local wx = ox + ca * u - sa * v
      local wy = oy + sa * u + ca * v
      gwx[idx] = wx
      gwy[idx] = wy
      guf[idx] = clampVal((u - minU) / spanU, 0, 1)

      if isEdgeJ or i == 0 or i == GRID_NU - 1 then
        gsoot[idx] = 0
        gcar[idx] = 0
        gemb[idx] = 0
      else
        local d = distToSweptBeam(s, u, v)
        local nOuter = worldNoise2D(wx, wy, seed)
        local nInner = worldNoise2DInner(wx, wy, seed)
        local nFine = math_sin(wx * 0.145 - wy * 0.127 + seed * 6.3) * 0.5
          + math_cos(wx * 0.119 + wy * 0.153 + seed * 2.9) * 0.5

        -- Strong isotropic organic breakup on EVERY edge (including origin wall next to player!)
        local dSoot = d + nOuter * (hw * 0.98) + nFine * (hw * 0.22)
        local sootV = (1.0 - smoothstep01((dSoot - hw * 0.42) / (hw * 1.18)))
          * clampVal(0.76 + 0.30 * (nInner * 0.5 + 0.5), 0.62, 1.06)

        local dChar = d + nInner * (hw * 0.78) - nOuter * (hw * 0.22)
        local charV = (1.0 - smoothstep01((dChar - hw * 0.10) / (hw * 0.88)))
          * clampVal(0.68 + 0.38 * (nFine * 0.5 + 0.5), 0.55, 1.05)

        local dEmber = d + nInner * (hw * 0.68) + nFine * (hw * 0.26)
        local emberV = (1.0 - smoothstep01(dEmber / (hw * 0.82)))
          * clampVal(0.55 + 0.55 * (nOuter * 0.5 + 0.5), 0.25, 1.0)

        gsoot[idx] = sootV
        gcar[idx] = charV
        gemb[idx] = emberV
      end
      idx = idx + 1
    end
  end

  -- 2. 24 organic soot blotches distributed along ALL swept edges (heavy breakup on origin wall!)
  local blotches = s.blotches
  for k = 1, MAX_SCORCH_BLOTCHES do
    local b = blotches[k]
    local r1 = pseudoRand(seed * 3.17 + k * 7.41)
    local r2 = pseudoRand(seed * 8.53 + k * 2.93)
    local r3 = pseudoRand(seed * 5.19 + k * 4.67)
    local r4 = pseudoRand(seed * 11.71 + k * 1.83)
    local uLocal, vLocal
    if k <= 8 then
      -- Swept origin wall near the player (breaks up horizontal/diagonal strafe edge completely!)
      local sIdx = 1 + math_floor(((k - 0.5) / 8) * total)
      if sIdx > total then sIdx = total end
      local uk, vk = getSampleAt(s, sIdx, sc)
      local backOff = hw * (0.25 + r1 * 0.85)
      local latOff = (r2 - 0.5) * hw * 1.65
      uLocal = uk - backOff
      vLocal = vk + latOff
      b.rx = hw * (0.65 + r3 * 0.80)
      b.ry = hw * (0.35 + r4 * 0.50)
      b.rot = s.angle + (r2 - 0.5) * 1.65
      b.alpha = 0.55 + r3 * 0.36
      b.uFrac = 0.02
    elseif k <= 20 then
      -- Swept lateral margins around real sample positions
      local sIdx = (r1 < 0.5) and 1 or total
      local uk, vk, lk = getSampleAt(s, sIdx, sc)
      local uFrac = clampVal(0.06 + r2 * 0.86, 0.05, 0.92)
      uLocal = uk + lk * uFrac
      local side = (sIdx == 1) and ((gMinV < gMaxV and vk <= (gMinV + gMaxV) * 0.5) and -1 or 1)
        or ((gMinV < gMaxV and vk >= (gMinV + gMaxV) * 0.5) and 1 or -1)
      if math_abs(gMaxV - gMinV) < 8 then side = (r3 < 0.5) and -1 or 1 end
      vLocal = vk + side * hw * (0.72 + r4 * 0.72)
      b.rx = hw * (0.60 + r3 * 0.82)
      b.ry = hw * (0.30 + r4 * 0.44)
      b.rot = s.angle + (r4 - 0.5) * 1.35
      b.alpha = 0.46 + r2 * 0.40
      b.uFrac = uFrac
    else
      -- Frayed irregular tip wisps across the swept far edge
      local sIdx = 1 + math_floor(((k - 20.5) / 4) * total)
      if sIdx > total then sIdx = total end
      local uk, vk, lk = getSampleAt(s, sIdx, sc)
      uLocal = uk + lk + hw * ((r1 - 0.2) * 0.85)
      vLocal = vk + (r2 - 0.5) * hw * 1.50
      b.rx = hw * (0.62 + r3 * 0.78)
      b.ry = hw * (0.28 + r4 * 0.38)
      b.rot = s.angle + (r3 - 0.5) * 0.95
      b.alpha = 0.42 + r4 * 0.36
      b.uFrac = 0.96
    end
    b.x = ox + ca * uLocal - sa * vLocal
    b.y = oy + sa * uLocal + ca * vLocal
  end

  -- 3. 8 organic concentrated hot ember pools spread across the full swept interior
  local hotPools = s.hotPools
  for k = 1, MAX_HOT_POOLS do
    local hp = hotPools[k]
    local r1 = pseudoRand(seed * 6.31 + k * 5.13)
    local r2 = pseudoRand(seed * 9.89 + k * 2.47)
    local r3 = pseudoRand(seed * 4.03 + k * 6.71)
    local sIdx = 1 + math_floor(r2 * total)
    if sIdx > total then sIdx = total end
    local uk, vk, lk = getSampleAt(s, sIdx, sc)
    local uFrac = clampVal(0.06 + r1 * 0.82, 0.06, 0.88)
    local uq = uk + lk * uFrac
    local vLocal = vk + (r3 - 0.5) * hw * 0.85
    hp.x = ox + ca * uq - sa * vLocal
    hp.y = oy + sa * uq + ca * vLocal
    hp.rx = hw * (0.78 + r3 * 0.72)
    hp.ry = hw * (0.38 + r1 * 0.40)
    hp.rot = s.angle + (r2 - 0.5) * 0.85
    hp.weight = 0.62 + r1 * 0.38
    hp.uFrac = clampVal((uq - minU) / spanU, 0.04, 0.92)
    hp.phase = r2 * TAU
  end

  -- 4. 16 short jagged 6-vertex volcanic fractures (anchored on real samples & clamped inside burn!)
  local cracks = s.cracks
  local maxCrackDist = hw * 0.90
  for c = 1, MAX_SCORCH_CRACKS do
    local ck = cracks[c]
    local isPrim = (c <= 9)
    ck.isPrimary = isPrim
    local rA = pseudoRand(seed * 5.31 + c * 3.17)
    local rB = pseudoRand(seed * 7.43 + c * 2.11)
    local rC = pseudoRand(seed * 3.91 + c * 4.73)
    local rD = pseudoRand(seed * 11.13 + c * 1.97)

    local sIdx = 1 + math_floor(rA * total)
    if sIdx > total then sIdx = total end
    local uk, vk, lk = getSampleAt(s, sIdx, sc)
    local uFrac = clampVal(0.06 + rB * 0.82, 0.05, 0.88)
    local u0 = uk + lk * uFrac
    local v0 = vk + (rC - 0.5) * hw * 0.68
    ck.uFrac = clampVal((u0 - minU) / spanU, 0.04, 0.92)
    ck.phase = rD * TAU

    local baseAng = (rD - 0.5) * TAU
    local stepLen = isPrim and (6.5 + rC * 6.5) or (5.0 + rA * 4.8)
    ck.lw = isPrim and (1.25 + rD * 0.62) or (0.95 + rA * 0.42)

    local a1 = baseAng + (pseudoRand(seed * 4.19 + c * 5.09) - 0.5) * 1.6
    local u1, v1 = u0 + math_cos(a1) * stepLen, v0 + math_sin(a1) * stepLen
    if distToSweptBeam(s, u1, v1) > maxCrackDist then
      u1 = u0 + (u1 - u0) * 0.30; v1 = v0 + (v1 - v0) * 0.30
    end

    local a2 = a1 + (pseudoRand(seed * 6.47 + c * 3.71) - 0.5) * 1.9
    local s2 = stepLen * (0.72 + pseudoRand(seed * 2.71 + c * 6.13) * 0.52)
    local u2, v2 = u1 + math_cos(a2) * s2, v1 + math_sin(a2) * s2
    if distToSweptBeam(s, u2, v2) > maxCrackDist then
      u2 = u1 + (u2 - u1) * 0.30; v2 = v1 + (v2 - v1) * 0.30
    end

    local a3 = a2 + (pseudoRand(seed * 8.27 + c * 2.53) - 0.5) * 2.0
    local s3 = stepLen * (0.68 + pseudoRand(seed * 9.73 + c * 1.67) * 0.48)
    local u3, v3 = u2 + math_cos(a3) * s3, v2 + math_sin(a3) * s3
    if distToSweptBeam(s, u3, v3) > maxCrackDist then
      u3 = u2 + (u3 - u2) * 0.30; v3 = v2 + (v3 - v2) * 0.30
    end

    local a4 = a3 + (pseudoRand(seed * 13.03 + c * 4.29) - 0.5) * 2.0
    local s4 = stepLen * (0.60 + pseudoRand(seed * 5.09 + c * 7.81) * 0.42)
    local u4, v4 = u3 + math_cos(a4) * s4, v3 + math_sin(a4) * s4
    if distToSweptBeam(s, u4, v4) > maxCrackDist then
      u4 = u3 + (u4 - u3) * 0.30; v4 = v3 + (v4 - v3) * 0.30
    end

    local a5 = a4 + (pseudoRand(seed * 3.11 + c * 6.77) - 0.5) * 1.9
    local s5 = stepLen * (0.52 + pseudoRand(seed * 7.89 + c * 1.37) * 0.36)
    local u5, v5 = u4 + math_cos(a5) * s5, v4 + math_sin(a5) * s5
    if distToSweptBeam(s, u5, v5) > maxCrackDist then
      u5 = u4 + (u5 - u4) * 0.30; v5 = v4 + (v5 - v4) * 0.30
    end

    local hasFork = (pseudoRand(seed * 12.11 + c * 3.83) < 0.55)
    ck.hasFork = hasFork
    local bu, bv, fAng
    if pseudoRand(seed * 3.37 + c * 5.47) < 0.5 then
      bu, bv, fAng = u2, v2, a2
    else
      bu, bv, fAng = u3, v3, a3
    end
    local fSide = (pseudoRand(seed * 6.89 + c * 2.91) < 0.5) and -1 or 1
    local fa1 = fAng + fSide * (0.70 + pseudoRand(seed * 4.57 + c * 3.31) * 0.70)
    local fs1 = 5.0 + pseudoRand(seed * 1.93 + c * 4.41) * 5.0
    local fu1, fv1 = bu + math_cos(fa1) * fs1, bv + math_sin(fa1) * fs1
    if distToSweptBeam(s, fu1, fv1) > maxCrackDist then
      fu1 = bu + (fu1 - bu) * 0.30; fv1 = bv + (fv1 - bv) * 0.30
    end
    local fa2 = fa1 + (pseudoRand(seed * 10.17 + c * 2.27) - 0.5) * 1.4
    local fs2 = fs1 * (0.58 + pseudoRand(seed * 7.11 + c * 1.49) * 0.32)
    local fu2, fv2 = fu1 + math_cos(fa2) * fs2, fv1 + math_sin(fa2) * fs2
    if distToSweptBeam(s, fu2, fv2) > maxCrackDist then
      fu2 = fu1 + (fu2 - fu1) * 0.30; fv2 = fv1 + (fv2 - fv1) * 0.30
    end

    ck.x0, ck.y0 = ox + ca * u0 - sa * v0, oy + sa * u0 + ca * v0
    ck.x1, ck.y1 = ox + ca * u1 - sa * v1, oy + sa * u1 + ca * v1
    ck.x2, ck.y2 = ox + ca * u2 - sa * v2, oy + sa * u2 + ca * v2
    ck.x3, ck.y3 = ox + ca * u3 - sa * v3, oy + sa * u3 + ca * v3
    ck.x4, ck.y4 = ox + ca * u4 - sa * v4, oy + sa * u4 + ca * v4
    ck.x5, ck.y5 = ox + ca * u5 - sa * v5, oy + sa * u5 + ca * v5
    ck.bx, ck.by = ox + ca * bu - sa * bv, oy + sa * bu + ca * bv
    ck.fx1, ck.fy1 = ox + ca * fu1 - sa * fv1, oy + sa * fu1 + ca * fv1
    ck.fx2, ck.fy2 = ox + ca * fu2 - sa * fv2, oy + sa * fu2 + ca * fv2
  end

  -- 5. 20 asymmetric charred basalt shards along real swept samples & interior
  local shards = s.shards
  for k = 1, MAX_SCORCH_SHARDS do
    local sh = shards[k]
    local r1 = pseudoRand(seed * 14.37 + k * 3.13)
    local r2 = pseudoRand(seed * 8.63 + k * 5.71)
    local r3 = pseudoRand(seed * 11.89 + k * 2.57)
    local r4 = pseudoRand(seed * 4.71 + k * 6.43)
    local sIdx = 1 + math_floor(r1 * total)
    if sIdx > total then sIdx = total end
    local uk, vk, lk = getSampleAt(s, sIdx, sc)
    local uLocal, vLocal
    local isInterior = (k % 3 == 0)
    if k <= 5 then
      -- Scattered near swept origin border
      uLocal = uk - hw * (0.05 + r2 * 0.55)
      vLocal = vk + (r3 - 0.5) * hw * 1.4
    elseif isInterior then
      uLocal = uk + lk * (0.06 + r2 * 0.88)
      vLocal = vk + (r3 - 0.5) * hw * 0.90
    else
      local side = (r2 < 0.5) and -1 or 1
      uLocal = uk + lk * (0.06 + r3 * 0.88)
      vLocal = vk + side * hw * (0.58 + r4 * 0.45)
    end
    sh.uFrac = clampVal((uLocal - minU) / spanU, 0.02, 0.96)
    sh.isTop = (r2 < 0.5)

    local sx = ox + ca * uLocal - sa * vLocal
    local sy = oy + sa * uLocal + ca * vLocal
    local rot = s.angle + r4 * TAU
    local sz = isInterior and (2.0 + r3 * 2.2) or (2.4 + r3 * 3.6)
    sh.x, sh.y, sh.rot, sh.sz = sx, sy, rot, sz

    local cr, sr = math_cos(rot), math_sin(rot)
    local lx1 = -sz * (0.55 + r1 * 0.45)
    local ly1 = -sz * (0.28 + r2 * 0.34)
    local lx2 =  sz * (0.45 + r3 * 0.48)
    local ly2 = -sz * (0.32 + r4 * 0.38)
    local lx3 =  sz * (0.48 + r2 * 0.48)
    local ly3 =  sz * (0.28 + r1 * 0.36)
    local lx4 = -sz * (0.42 + r4 * 0.42)
    local ly4 =  sz * (0.30 + r3 * 0.38)
    sh.p1x, sh.p1y = sx + lx1 * cr - ly1 * sr, sy + lx1 * sr + ly1 * cr
    sh.p2x, sh.p2y = sx + lx2 * cr - ly2 * sr, sy + lx2 * sr + ly2 * cr
    sh.p3x, sh.p3y = sx + lx3 * cr - ly3 * sr, sy + lx3 * sr + ly3 * cr
    sh.p4x, sh.p4y = sx + lx4 * cr - ly4 * sr, sy + lx4 * sr + ly4 * cr
  end

  s.envelopeDirty = false
end

local function ensureScorchGridMesh()
  if scorchGridMesh then return scorchGridMesh end
  if not love or not love.graphics or not love.graphics.newMesh then return nil end
  scorchGridMesh = love.graphics.newMesh(GRID_VERTS, "triangles", "stream")
  scorchGridMesh:setVertexMap(GRID_INDEX_MAP)
  return scorchGridMesh
end

local function drawScorchGridPass(s, reach, baseFade, isEmber, heat, pulse, er, eg, eb)
  local mesh = ensureScorchGridMesh()
  if not mesh then return end
  local vgAlpha = vg.getAlpha()
  if vgAlpha <= 0.002 then return end

  local gwx, gwy, guf = s.gridWX, s.gridWY, s.gridUFrac
  local gsoot, gcar, gemb = s.gridSoot, s.gridChar, s.gridEmber
  local doClip = s.recording and reach < 0.999
  local fadeBase = baseFade * vgAlpha

  if isEmber then
    local eScale = (s.recording and 0.62 or 0.50) * heat * pulse * fadeBase
    for i = 1, GRID_VERTS do
      local tx, ty = vg.transformPoint(gwx[i], gwy[i])
      local v = scorchGridVerts[i]
      v[1], v[2] = tx, ty
      local a = gemb[i] * eScale
      if doClip and a > 0 then
        a = a * smoothstep01((reach - (guf[i] - 0.10)) / 0.16)
      end
      v[5], v[6], v[7], v[8] = er, eg, eb, a
    end
  else
    for i = 1, GRID_VERTS do
      local tx, ty = vg.transformPoint(gwx[i], gwy[i])
      local v = scorchGridVerts[i]
      v[1], v[2] = tx, ty
      local sv = gsoot[i]
      local cv = gcar[i]
      local a = (sv * 0.56 + cv * 0.42)
      if a > 0.84 then a = 0.84 end
      a = a * fadeBase
      if doClip and a > 0 then
        a = a * smoothstep01((reach - (guf[i] - 0.10)) / 0.16)
      end
      local t = (cv > 1) and 1 or cv
      v[5] = 0.092 + (0.032 - 0.092) * t
      v[6] = 0.052 + (0.016 - 0.052) * t
      v[7] = 0.044 + (0.018 - 0.044) * t
      v[8] = a
    end
  end

  mesh:setVertices(scorchGridVerts)
  local lg = love.graphics
  local prevShader = lg.getShader()
  local prevBlend, prevAlphaBlend = lg.getBlendMode()
  if prevShader then lg.setShader() end
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  lg.draw(mesh)
  if prevShader then lg.setShader(prevShader) end
  lg.setBlendMode(prevBlend, prevAlphaBlend)
end

function M.beginBeamScorch(bx0, by0, angle, length, halfWidth, isEvolved)
  if activeScorchSlot and activeScorchSlot.recording then
    activeScorchSlot.recording = false
    activeScorchSlot.hasLive = false
    activeScorchSlot.postAge = 0
    activeScorchSlot.reachFrac = 1.0
    activeScorchSlot.envelopeDirty = true
  end

  local slot = nil
  local oldestStamp = math.huge
  local oldestSlot = scorchTrails[1]
  for i = 1, MAX_SCORCH_TRAILS do
    local s = scorchTrails[i]
    if not s.active then
      slot = s
      break
    end
    if s.stamp < oldestStamp then
      oldestStamp = s.stamp
      oldestSlot = s
    end
  end
  if not slot then slot = oldestSlot end

  scorchStamp = scorchStamp + 1
  local ang = angle or 0
  local len = length or M.CFG.beamLength
  local hw = halfWidth or M.CFG.beamHalfWidth
  local oy = (by0 or 0) + M.CFG.scorchGroundOffsetY

  slot.active = true
  slot.recording = true
  slot.stamp = scorchStamp
  slot.originX = bx0 or 0
  slot.originY = oy
  slot.angle = ang
  slot.ca = math_cos(ang)
  slot.sa = math_sin(ang)
  slot.length = len
  slot.halfWidth = hw
  slot.isEvolved = not not isEvolved
  slot.activeAge = 0
  slot.postAge = 0
  slot.maxPostLife = M.CFG.scorchPersistFrames
  slot.reachFrac = 0.08
  slot.sampleCount = 1
  slot.samplesU[1] = 0
  slot.samplesV[1] = 0
  slot.samplesLen[1] = len
  slot.liveU = 0
  slot.liveV = 0
  slot.liveLen = len
  slot.hasLive = false
  slot.seed = scorchStamp * 1.6180339 + slot.originX * 0.037 + slot.originY * 0.053
  slot.envelopeDirty = true

  -- Pre-seed rising embers & volcanic ash flakes for this scorch trail (zero-GC)
  local sd = slot.seed
  local embers = slot.embers
  for k = 1, MAX_SCORCH_EMBERS do
    local em = embers[k]
    local isAsh = (k > 12)
    em.isAsh = isAsh
    em.uFrac = 0.06 + pseudoRand(sd * 5.71 + k * 2.93) * 0.88
    em.vBias = (pseudoRand(sd * 8.13 + k * 4.37) - 0.5) * 1.30
    em.phase = pseudoRand(sd * 3.47 + k * 6.19)
    em.speed = 0.011 + pseudoRand(sd * 11.29 + k * 1.81) * 0.011
    em.drift = 0.70 + pseudoRand(sd * 6.07 + k * 3.53) * 0.80
    em.sz = isAsh and (1.6 + pseudoRand(sd * 4.63 + k * 2.11) * 1.3) or (1.3 + pseudoRand(sd * 9.83 + k * 1.67) * 1.2)
  end

  activeScorchSlot = slot
  rebuildScorchEnvelope(slot)
  return slot
end

function M.updateBeamScorch(bx0, by0, length)
  local s = activeScorchSlot
  if not s or not s.active or not s.recording then return end
  local len = length or s.length or M.CFG.beamLength
  local dx = (bx0 or s.originX) - s.originX
  local dy = ((by0 or (s.originY - M.CFG.scorchGroundOffsetY)) + M.CFG.scorchGroundOffsetY) - s.originY
  local u = dx * s.ca + dy * s.sa
  local v = -dx * s.sa + dy * s.ca

  local sc = s.sampleCount
  local lu = s.samplesU[sc]
  local lv = s.samplesV[sc]
  local ddu = u - lu
  local ddv = v - lv
  local distSq = ddu * ddu + ddv * ddv

  if distSq >= SCORCH_SAMPLE_SPACING * SCORCH_SAMPLE_SPACING then
    if sc < MAX_SCORCH_SAMPLES then
      sc = sc + 1
      s.sampleCount = sc
    end
    s.samplesU[sc] = u
    s.samplesV[sc] = v
    s.samplesLen[sc] = len
    s.liveU = u
    s.liveV = v
    s.liveLen = len
    s.hasLive = false
    s.envelopeDirty = true
  else
    local ldu = u - s.liveU
    local ldv = v - s.liveV
    if (ldu * ldu + ldv * ldv) > (1.5 * 1.5) or math_abs(len - s.liveLen) > 0.5 then
      s.liveU = u
      s.liveV = v
      s.liveLen = len
      s.hasLive = true
      s.envelopeDirty = true
    end
  end
end

function M.endBeamScorch()
  local s = activeScorchSlot
  if not s then return end
  if s.recording then
    if s.hasLive then
      local sc = s.sampleCount
      local ldu = s.liveU - s.samplesU[sc]
      local ldv = s.liveV - s.samplesV[sc]
      if (ldu * ldu + ldv * ldv) > (1.5 * 1.5) then
        if sc < MAX_SCORCH_SAMPLES then
          sc = sc + 1
          s.sampleCount = sc
        end
        s.samplesU[sc] = s.liveU
        s.samplesV[sc] = s.liveV
        s.samplesLen[sc] = s.liveLen
      end
    end
    s.recording = false
    s.hasLive = false
    s.postAge = 0
    s.reachFrac = 1.0
    s.envelopeDirty = true
    rebuildScorchEnvelope(s)
  end
  activeScorchSlot = nil
end

function M.clearBeamScorchTrails()
  for i = 1, MAX_SCORCH_TRAILS do
    local s = scorchTrails[i]
    s.active = false
    s.recording = false
    s.hasLive = false
    s.sampleCount = 0
    s.activeAge = 0
    s.postAge = 0
    s.reachFrac = 0
    s.envelopeDirty = false
    s.stamp = 0
  end
  activeScorchSlot = nil
  scorchStamp = 0
end

function M.getActiveScorchTrailCount()
  local cnt = 0
  for i = 1, MAX_SCORCH_TRAILS do
    if scorchTrails[i].active then
      cnt = cnt + 1
    end
  end
  return cnt
end

function M.getScorchTrail(index)
  return scorchTrails[index]
end

function M.getMaxScorchTrails()
  return MAX_SCORCH_TRAILS
end

local function sampleScorchAnchorWorld(s, frac, vBias)
  local sc = s.sampleCount
  local useLive = s.recording and s.hasLive
  local total = sc + (useLive and 1 or 0)
  if total <= 0 then
    return s.originX, s.originY
  end
  local sPos = clampVal(frac, 0.0, 1.0) * (total - 1) + 1
  local sIdx = math_floor(sPos + 0.5)
  if sIdx < 1 then sIdx = 1 elseif sIdx > total then sIdx = total end
  local uk, vk, lk = getSampleAt(s, sIdx, sc)
  local uq = uk + lk * clampVal(frac, 0.04, 0.94)
  local vq = vk + (vBias or 0) * s.halfWidth
  return s.originX + s.ca * uq - s.sa * vq, s.originY + s.sa * uq + s.ca * vq
end

-- Zero-GC scalar light sampler for lightingSystem.lua (returns ok, x, y, radius, r, g, b, intensity)
function M.sampleScorchLight(slotIndex, frac, fc)
  local s = scorchTrails[slotIndex]
  if not s or not s.active or s.recording then
    return false, 0, 0, 0, 0, 0, 0, 0
  end
  local postFrac = math_min(1.0, s.postAge / math_max(1, s.maxPostLife))
  local baseFade = (postFrac <= 0.56) and 1.0 or (1.0 - smoothstep01((postFrac - 0.56) / 0.44))
  if baseFade <= 0.02 then
    return false, 0, 0, 0, 0, 0, 0, 0
  end
  local heat = 1.0 - smoothstep01(postFrac / 0.72)
  if heat <= 0.04 then
    return false, 0, 0, 0, 0, 0, 0, 0
  end
  if s.envelopeDirty then
    rebuildScorchEnvelope(s)
  end
  local wx, wy = sampleScorchAnchorWorld(s, frac, 0)
  local rad = 82 + 42 * heat
  local r = 0.88 + (1.00 - 0.88) * heat
  local g = 0.22 + (0.52 - 0.22) * heat
  local b = 0.07 + (0.16 - 0.07) * heat
  local flick = 0.88 + 0.12 * math_sin((fc or 0) * 0.14 + slotIndex * 2.1 + frac * 5.0)
  local intensity = 0.38 * heat * baseFade * flick
  return true, wx, wy, rad, r, g, b, intensity
end

local crackShapes = {}
for variant = 0, 7 do
  local nodes = {}
  for i = 0, 5 do
    nodes[#nodes + 1] = -12 + i * 5
    nodes[#nodes + 1] = math_sin(i * 7.13 + variant * 2.7) * 3
  end
  crackShapes[variant + 1] = nodes
end

local trail = {}
for i = 1, 28 do
  trail[i] = { x = 0, y = 0, angle = 0, life = 0, variant = 0 }
end

local bursts = {}
for i = 1, 6 do
  bursts[i] = { x = 0, y = 0, facing = 1, arrival = false, life = 0, maxLife = 0 }
end

local trailCursor = 1
local burstCursor = 1
local lastX, lastY, carry = 0, 0, 0
local tracking = false

local function addBurst(x, y, facing, arrival)
  local b = bursts[burstCursor]
  burstCursor = (burstCursor % #bursts) + 1
  b.x = x
  b.y = y
  b.facing = facing or 1
  b.arrival = arrival or false
  local life = arrival and 54 or 42
  b.life = life
  b.maxLife = life
end

function M.beginIgnisStep(x, y, facing)
  lastX = x
  lastY = y
  carry = 0
  tracking = true
  addBurst(x, y, facing or 1, false)
end

function M.triggerPhoenixIgnition(x, y, facing)
  addBurst(x, y, facing or 1, true)
end

function M.addBeamScorchMark(x, y, angle)
  local mark = trail[trailCursor]
  trailCursor = (trailCursor % #trail) + 1
  mark.x = x
  mark.y = y + 10
  mark.angle = angle or 0
  mark.life = 54
  mark.variant = math_abs(math_floor(x * 0.31 + y * 0.17)) % #crackShapes
end

function M.traceIgnisStep(x, y, finished, facing)
  if not tracking then return end
  local dx = x - lastX
  local dy = y - lastY
  local distance = math_sqrt(dx * dx + dy * dy)
  if distance > 0.001 then
    local angle = math_atan2(dy, dx)
    local offset = SPACING - carry
    local n = 0
    while offset <= distance and n < #trail do
      local mark = trail[trailCursor]
      trailCursor = (trailCursor % #trail) + 1
      mark.x = lastX + dx * offset / distance
      mark.y = lastY + dy * offset / distance + 12
      mark.angle = angle
      mark.life = TRAIL_LIFE
      mark.variant = math_abs(math_floor(mark.x * 0.31 + mark.y * 0.17)) % #crackShapes
      n = n + 1
      offset = offset + SPACING
    end
    carry = (carry + distance) % SPACING
  end
  lastX = x
  lastY = y
  if finished then
    addBurst(x, y, facing or 1, true)
    tracking = false
  end
end

function M.clearIgnisStepEffects()
  for i = 1, #trail do trail[i].life = 0 end
  for i = 1, #bursts do bursts[i].life = 0 end
  trailCursor = 1
  burstCursor = 1
  carry = 0
  tracking = false
  M.clearBeamScorchTrails()
end

function M.updateIgnisStepEffects(dt60)
  for i = 1, #trail do
    local l = trail[i].life - dt60
    trail[i].life = l > 0 and l or 0
  end
  for i = 1, #bursts do
    local l = bursts[i].life - dt60
    bursts[i].life = l > 0 and l or 0
  end
  for i = 1, MAX_SCORCH_TRAILS do
    local s = scorchTrails[i]
    if s.active then
      if s.recording then
        s.activeAge = s.activeAge + dt60
        local rf = s.activeAge / 6
        if rf < 0.08 then rf = 0.08 elseif rf > 1.0 then rf = 1.0 end
        s.reachFrac = rf
      else
        s.reachFrac = 1.0
        s.postAge = s.postAge + dt60
        if s.postAge >= s.maxPostLife then
          s.active = false
          s.postAge = 0
        end
      end
    end
  end
end

local function isVisible(effect, left, right, top, bottom, margin)
  if effect.life <= 0 then return false end
  if left == nil then return true end
  return not (effect.x + margin < left or effect.x - margin > right or effect.y + margin < top or effect.y - margin > bottom)
end

function M.drawIgnisHeatRing(x, y, age, arrival)
  local maxAge = arrival and 26 or 20
  if age < 0 or age >= maxAge then return end
  local p = age / maxAge
  local fade = (1 - p) * (1 - p)
  local radius = 10 + math_sin(p * math_pi * 0.5) * (arrival and 74 or 46)
  local ry = radius * 0.56
  vg.push()
  vg.translate(x, y)
  vg.mulAlpha(fade)

  -- Soft radial solar heat wash
  vg.setFillGradient(setRadGrad(heatRingGrad, 0, 0, 2, radius))
  vg.fillEllipse(0, 0, radius, ry, 0, 24)
  vg.setFillGradient(nil)

  -- Soft outer thermal ring + crisp inner golden ring
  vg.setStrokeColor(217/255, 68/255, 30/255, 0.62)
  vg.setLineWidth(4.2 * (1 - p) + 0.8)
  vg.strokeEllipse(0, 0, radius, ry, 0, 28)
  vg.setStrokeColor(255/255, 231/255, 168/255, 0.90)
  vg.setLineWidth(1.6 * (1 - p) + 0.4)
  vg.strokeEllipse(0, 0, radius * 0.94, ry * 0.94, 0, 26)

  -- 8 subtle radial ember streaks expanding with the ring edge
  vg.setLineCap("round")
  vg.setStrokeColor(255/255, 198/255, 102/255, 0.78)
  vg.setLineWidth(1.2 * (1 - p) + 0.35)
  vg.beginPath()
  local tickLen = (arrival and 11 or 7) * (1 - p * 0.55)
  for k = 0, 7 do
    local a = k * (TAU / 8) + 0.21
    local ca, sa = math_cos(a), math_sin(a)
    local r0 = radius * 0.86
    local r1 = radius + tickLen
    vg.moveTo(ca * r0, sa * r0 * 0.56)
    vg.lineTo(ca * r1, sa * r1 * 0.56)
  end
  vg.stroke()

  vg.pop()
end

local function drawScorchTrails(left, right, top, bottom)
  local isLow = graphicsQuality.isLowQuality()
  local isHigh = graphicsQuality.isHighQuality()
  for i = 1, MAX_SCORCH_TRAILS do
    local s = scorchTrails[i]
    if s.active then
      if s.envelopeDirty then
        rebuildScorchEnvelope(s)
      end
      local visible = true
      if left ~= nil then
        visible = not (s.worldMaxX < left or s.worldMinX > right or s.worldMaxY < top or s.worldMinY > bottom)
      end
      if visible then
        local postFrac = s.recording and 0.0 or math_min(1.0, s.postAge / math_max(1, s.maxPostLife))
        local baseFade = (postFrac <= 0.56) and 1.0 or (1.0 - smoothstep01((postFrac - 0.56) / 0.44))
        if baseFade > 0.004 then
          local heat = s.recording and 1.0 or (1.0 - smoothstep01(postFrac / 0.72))
          local reach = s.reachFrac
          local hw = s.halfWidth
          local tSim = s.activeAge + s.postAge

          -- Layer 0: 2D SDF organic soot + charred trough (single indexed triangle Mesh pass, zero 90° corners!)
          drawScorchGridPass(s, reach, baseFade, false, heat, 1.0, 0, 0, 0)

          -- Layer 1: Soft organic soot blotches along origin wall, margins & frayed tip
          local blotches = s.blotches
          local blotchStep = isLow and 3 or (isHigh and 1 or 2)
          local blotchSegs = isLow and 10 or 14
          for k = 1, MAX_SCORCH_BLOTCHES, blotchStep do
            local b = blotches[k]
            if (not s.recording or b.uFrac <= reach) and b.rx > 1 then
              vg.push()
              vg.translate(b.x, b.y)
              vg.rotate(b.rot)
              vg.scale(1.0, b.ry / b.rx)
              vg.mulAlpha(baseFade * b.alpha)
              vg.setFillGradient(setRadGrad(scorchBlotchGrad, 0, 0, 1, b.rx))
              vg.fillCircle(0, 0, b.rx, blotchSegs)
              vg.setFillGradient(nil)
              vg.pop()
            end
          end

          -- Layer 2: Cooling incandescent ember islands (single Mesh pass) + hot pools
          if heat > 0.01 then
            local pulse = 0.88 + 0.12 * math_sin(tSim * 0.13)
            local er, eg, eb
            if heat >= 0.45 then
              local t = (heat - 0.45) / 0.55
              if s.isEvolved then
                er = 0.96 + (1.00 - 0.96) * t
                eg = 0.24 + (0.50 - 0.24) * t
                eb = 0.12 + (0.20 - 0.12) * t
              else
                er = 0.95 + (1.00 - 0.95) * t
                eg = 0.36 + (0.62 - 0.36) * t
                eb = 0.10 + (0.22 - 0.10) * t
              end
            else
              local t = heat / 0.45
              if s.isEvolved then
                er = 0.52 + (0.96 - 0.52) * t
                eg = 0.07 + (0.24 - 0.07) * t
                eb = 0.06 + (0.12 - 0.06) * t
              else
                er = 0.48 + (0.95 - 0.48) * t
                eg = 0.10 + (0.36 - 0.10) * t
                eb = 0.04 + (0.10 - 0.04) * t
              end
            end
            drawScorchGridPass(s, reach, baseFade, true, heat, pulse, er, eg, eb)

            if (not isLow) and heat > 0.04 then
              local hpGrad = s.isEvolved and scorchHotPoolGradEvo or scorchHotPoolGrad
              local hotPools = s.hotPools
              for k = 1, MAX_HOT_POOLS do
                local hp = hotPools[k]
                if (not s.recording or hp.uFrac <= reach) and hp.rx > 1 then
                  local hPulse = 0.78 + 0.22 * math_sin(tSim * 0.12 + hp.phase)
                  vg.push()
                  vg.translate(hp.x, hp.y)
                  vg.rotate(hp.rot)
                  vg.scale(1.0, hp.ry / hp.rx)
                  vg.mulAlpha(baseFade * heat * hp.weight * hPulse)
                  vg.setFillGradient(setRadGrad(hpGrad, 0, 0, 1, hp.rx))
                  vg.fillCircle(0, 0, hp.rx, 12)
                  vg.setFillGradient(nil)
                  vg.pop()
                end
              end
            end
          end

          -- Layer 3: Organic 6-vertex volcanic fractures (clamped strictly inside burn!)
          local cracks = s.cracks
          local crackLimit = isLow and 6 or MAX_SCORCH_CRACKS
          vg.setLineCap("round")
          vg.setLineJoin("round")

          -- Pass 1: Soft charred dark fissure bed
          vg.setStrokeColor(0.068, 0.030, 0.032, 0.56 * baseFade)
          for c = 1, crackLimit do
            local ck = cracks[c]
            if not s.recording or ck.uFrac <= reach then
              vg.setLineWidth(ck.lw * 1.30)
              vg.beginPath(); vg.moveTo(ck.x0, ck.y0); vg.lineTo(ck.x1, ck.y1); vg.stroke()
              vg.setLineWidth(ck.lw * 1.02)
              vg.beginPath(); vg.moveTo(ck.x1, ck.y1); vg.lineTo(ck.x2, ck.y2); vg.stroke()
              vg.setLineWidth(ck.lw * 0.76)
              vg.beginPath(); vg.moveTo(ck.x2, ck.y2); vg.lineTo(ck.x3, ck.y3); vg.stroke()
              vg.setLineWidth(ck.lw * 0.50)
              vg.beginPath(); vg.moveTo(ck.x3, ck.y3); vg.lineTo(ck.x4, ck.y4); vg.stroke()
              vg.setLineWidth(ck.lw * 0.28)
              vg.beginPath(); vg.moveTo(ck.x4, ck.y4); vg.lineTo(ck.x5, ck.y5); vg.stroke()
              if (not isLow) and ck.hasFork then
                vg.setLineWidth(ck.lw * 0.70)
                vg.beginPath(); vg.moveTo(ck.bx, ck.by); vg.lineTo(ck.fx1, ck.fy1); vg.stroke()
                vg.setLineWidth(ck.lw * 0.34)
                vg.beginPath(); vg.moveTo(ck.fx1, ck.fy1); vg.lineTo(ck.fx2, ck.fy2); vg.stroke()
              end
            end
          end

          -- Pass 2: Soft magma ember glow recessed inside irregular fractures
          if heat > 0.02 then
            local mr, mg, mb
            if heat > 0.65 then
              local t = (heat - 0.65) / 0.35
              mr = 0.92 + (1.00 - 0.92) * t
              mg = 0.25 + (0.58 - 0.25) * t
              mb = 0.07 + (0.16 - 0.07) * t
            elseif heat > 0.25 then
              local t = (heat - 0.25) / 0.40
              mr = 0.48 + (0.92 - 0.48) * t
              mg = 0.08 + (0.25 - 0.08) * t
              mb = 0.04 + (0.07 - 0.04) * t
            else
              mr, mg, mb = 0.48, 0.08, 0.04
            end
            local heatScale = (heat > 0.25) and 1.0 or (heat / 0.25)
            for c = 1, crackLimit do
              local ck = cracks[c]
              if not s.recording or ck.uFrac <= reach then
                local cPulse = 0.78 + 0.22 * math_sin(tSim * 0.11 + ck.phase)
                local ma = 0.84 * heatScale * cPulse * baseFade
                vg.setStrokeColor(mr, mg, mb, ma * 0.32)
                vg.setLineWidth(ck.lw * 2.00)
                vg.beginPath()
                vg.moveTo(ck.x0, ck.y0); vg.lineTo(ck.x1, ck.y1); vg.lineTo(ck.x2, ck.y2)
                vg.stroke()

                vg.setStrokeColor(mr, mg, mb, ma)
                vg.setLineWidth(ck.lw * 1.00)
                vg.beginPath(); vg.moveTo(ck.x0, ck.y0); vg.lineTo(ck.x1, ck.y1); vg.stroke()
                vg.setLineWidth(ck.lw * 0.78)
                vg.beginPath(); vg.moveTo(ck.x1, ck.y1); vg.lineTo(ck.x2, ck.y2); vg.stroke()
                vg.setLineWidth(ck.lw * 0.54)
                vg.beginPath(); vg.moveTo(ck.x2, ck.y2); vg.lineTo(ck.x3, ck.y3); vg.stroke()
                vg.setLineWidth(ck.lw * 0.34)
                vg.beginPath(); vg.moveTo(ck.x3, ck.y3); vg.lineTo(ck.x4, ck.y4); vg.stroke()
                vg.setLineWidth(ck.lw * 0.20)
                vg.beginPath(); vg.moveTo(ck.x4, ck.y4); vg.lineTo(ck.x5, ck.y5); vg.stroke()
                if (not isLow) and ck.hasFork then
                  vg.setLineWidth(ck.lw * 0.50)
                  vg.beginPath(); vg.moveTo(ck.bx, ck.by); vg.lineTo(ck.fx1, ck.fy1); vg.stroke()
                  vg.setLineWidth(ck.lw * 0.22)
                  vg.beginPath(); vg.moveTo(ck.fx1, ck.fy1); vg.lineTo(ck.fx2, ck.fy2); vg.stroke()
                end
              end
            end

            -- Pass 3: Recessed incandescent core restricted to first 2 segments of primary veins
            if (not isLow) and heat > 0.42 then
              local coreA = 0.52 * ((heat - 0.42) / 0.58) * baseFade
              vg.setStrokeColor(1.0, 0.90, 0.58, coreA)
              for c = 1, 9 do
                local ck = cracks[c]
                if not s.recording or ck.uFrac <= reach then
                  vg.setLineWidth(ck.lw * 0.32)
                  vg.beginPath(); vg.moveTo(ck.x0, ck.y0); vg.lineTo(ck.x1, ck.y1); vg.stroke()
                  vg.setLineWidth(ck.lw * 0.20)
                  vg.beginPath(); vg.moveTo(ck.x1, ck.y1); vg.lineTo(ck.x2, ck.y2); vg.stroke()
                end
              end
            end
          end

          -- Layer 4: Asymmetric charred basalt shards (pre-computed unique shapes)
          if not isLow then
            local shards = s.shards
            local shardStep = isHigh and 1 or 2
            local showRim = heat > 0.15
            local rimA = showRim and (0.38 * heat * baseFade) or 0
            for k = 1, MAX_SCORCH_SHARDS, shardStep do
              local sh = shards[k]
              if not s.recording or sh.uFrac <= reach then
                beamQuad[1][1], beamQuad[1][2] = sh.p1x, sh.p1y
                beamQuad[2][1], beamQuad[2][2] = sh.p2x, sh.p2y
                beamQuad[3][1], beamQuad[3][2] = sh.p3x, sh.p3y
                beamQuad[4][1], beamQuad[4][2] = sh.p4x, sh.p4y
                vg.setFillColor(0.085, 0.050, 0.052, 0.84 * baseFade)
                vg.fillPolygon(beamQuad)
                if showRim then
                  vg.setStrokeColor(0.90, 0.30, 0.08, rimA)
                  vg.setLineWidth(0.90)
                  vg.beginPath()
                  if sh.isTop then
                    vg.moveTo(sh.p4x, sh.p4y)
                    vg.lineTo(sh.p3x, sh.p3y)
                  else
                    vg.moveTo(sh.p1x, sh.p1y)
                    vg.lineTo(sh.p2x, sh.p2y)
                  end
                  vg.stroke()
                end
              end
            end
          end
        end
      end
    end
  end
end

function M.drawIgnisStepGround(left, right, top, bottom)
  drawScorchTrails(left, right, top, bottom)
  for i = 1, #trail do
    local mark = trail[i]
    if isVisible(mark, left, right, top, bottom, 40) then
      local age = TRAIL_LIFE - mark.life
      local fade = math_min(1, mark.life / 30)
      vg.push()
      vg.translate(mark.x, mark.y)
      vg.rotate(mark.angle)
      vg.mulAlpha(fade)
      vg.setFillColor("#23171599")
      vg.fillEllipse(0, 0, 17, 9, 0)
      vg.setLineJoin("round")
      vg.setLineCap("round")
      local nodes = crackShapes[mark.variant + 1]
      local sign = (mark.variant % 2 == 1) and 1 or -1

      local function strokeCrack(color, lw)
        vg.setStrokeColor(color)
        vg.setLineWidth(lw)
        vg.beginPath()
        vg.moveTo(nodes[1], nodes[2])
        for n = 3, #nodes, 2 do
          vg.lineTo(nodes[n], nodes[n + 1])
        end
        vg.moveTo(nodes[5], nodes[6])
        vg.lineTo(nodes[5] + 3, sign * (6 + mark.variant * 0.4))
        vg.lineTo(nodes[5] + 1, sign * (9 + mark.variant * 0.5))
        if mark.variant % 3 == 0 then
          vg.moveTo(nodes[9], nodes[10])
          vg.lineTo(nodes[9] - 3, -sign * 6)
        end
        vg.stroke()
      end

      strokeCrack("#160f13", 4)
      strokeCrack("#ab3624", 2.6)
      vg.mulAlpha(0.75 + math_sin(age * 0.19) * 0.15)
      strokeCrack("#ff963e", 1.2)
      vg.mulAlpha(math_max(0.15, 1 - age / TRAIL_LIFE))
      strokeCrack("#ffe8ab", 0.45)
      vg.pop()
    end
  end
  for i = 1, #bursts do
    local b = bursts[i]
    if isVisible(b, left, right, top, bottom, 100) then
      M.drawIgnisHeatRing(b.x, b.y + 12, b.maxLife - b.life, b.arrival)
    end
  end
end

function M.drawIgnisFlame(x, y, width, height, sway, color)
  vg.setFillColor(color)
  vg.beginPath()
  vg.moveTo(x - width, y)
  vg.bezierCurveTo(x - width, y - height * 0.45, x + sway - width * 0.5, y - height * 0.6, x + sway, y - height)
  vg.bezierCurveTo(x + sway + width * 0.3, y - height * 0.55, x + width, y - height * 0.3, x + width, y)
  vg.quadraticCurveTo(x, y + width * 0.4, x - width, y)
  vg.fill()
end

function M.drawIgnisResidualFire(x, y, radius, fade, t)
  vg.push()
  vg.translate(x, y)
  vg.mulAlpha(fade * 0.65)
  vg.setFillColor("#261619")
  vg.fillEllipse(0, 0, radius, radius * 0.65, 0)
  vg.setStrokeColor("#b64b2b")
  vg.setLineWidth(1.2)
  vg.beginPath()
  for i = 0, 4 do
    local a = i * TAU / 5 + x * 0.01
    vg.moveTo(math_cos(a) * radius * 0.3, math_sin(a) * radius * 0.2)
    vg.lineTo(math_cos(a + 0.2) * radius * 0.55, math_sin(a + 0.2) * radius * 0.38)
    vg.lineTo(math_cos(a) * radius * 0.88, math_sin(a) * radius * 0.58)
  end
  vg.stroke()
  for i = 0, 1 do
    local fx = (i == 1 and 1 or -1) * radius * 0.4
    local fy = math_sin(x + i) * radius * 0.22
    local sway = math_sin(t * 0.17 + x + i * 2) * 3
    local h = (8 + math_sin(t * 0.23 + y + i) * 2) * fade
    M.drawIgnisFlame(fx, fy, 3.5, h, sway, "#ee692f")
    M.drawIgnisFlame(fx, fy, 1.5, h * 0.6, sway * 0.5, "#ffca79")
  end
  vg.pop()
end

local function drawThermalAfterimage(age, facing)
  vg.push()
  vg.scale(facing, 1)
  vg.mulAlpha(math_max(0, 1 - age / 36) * 0.65)
  vg.translate(math_sin(age * 0.31) * 0.7, -age * 0.045)
  vg.setFillColor("#ff883c")
  vg.setStrokeColor("#ffd090")
  vg.setLineWidth(0.8)
  vg.beginPath()
  vg.moveTo(-5, -5)
  vg.lineTo(-16, 17)
  vg.lineTo(-8, 13)
  vg.lineTo(-10, 19)
  vg.lineTo(4, 14)
  vg.lineTo(8, 1)
  vg.lineTo(5, -6)
  vg.closePath()
  vg.fill()
  vg.stroke()
  vg.fillEllipse(0, -10, 6.8, 8, -0.15)
  vg.beginPath()
  vg.moveTo(-7, 16)
  vg.lineTo(-2, -10)
  vg.lineTo(-12, -23)
  vg.stroke()
  vg.fillCircle(-12, -25, 3.5)
  vg.pop()
end

function M.drawIgnisStepBurst(x, y, age, arrival, facing)
  local life = arrival and 54 or 42
  if age < 0 or age >= life then return end
  vg.push()
  vg.translate(x, y)
  if not arrival then
    drawThermalAfterimage(age, facing or 1)
  end
  if arrival and age < 28 then
    -- Two clean golden-crimson thermal arcs expanding low across the ground (zero dark dashed rings)
    local p = age / 28
    local arcAlpha = math_sin(math_pi * p) * (1 - p)
    local groundY = 10 - p * 6
    vg.setLineCap("round")
    for wave = 0, 1 do
      local wp = p - wave * 0.14
      if wp > 0 and wp < 1 then
        local rx = 16 + wp * (wave == 0 and 68 or 50)
        local ry = rx * 0.48
        local wAlpha = arcAlpha * (wave == 0 and 0.85 or 0.62)
        vg.setStrokeColor(wave == 0 and 232/255 or 255/255, wave == 0 and 86/255 or 214/255, wave == 0 and 28/255 or 116/255, wAlpha)
        vg.setLineWidth((wave == 0 and 3.4 or 1.6) * (1 - wp) + 0.5)
        for arc = 0, 2 do
          local a0 = arc * (TAU / 3) + wp * 0.42 + wave * 0.55
          vg.beginPath()
          vg.ellipse(0, groundY, rx, ry, 0, a0, a0 + 1.05, false, 14)
          vg.stroke()
        end
      end
    end
    -- Perspective inner sheen ellipse (drawn cleanly without dark outline)
    vg.setStrokeColor(255/255, 224/255, 138/255, arcAlpha * 0.48)
    vg.setLineWidth(1.2)
    vg.strokeEllipse(0, groundY, 16 + p * 62, (16 + p * 62) * 0.48, 0, 26)
  end

  local sparkFade = math_min(1, (life - age) / 22)
  local count = arrival and 22 or 16
  local tailScale = sparkFade
  vg.setLineCap("round")
  vg.setLineWidth(1.25)
  for i = 0, count - 1 do
    local a = i * 2.39996
    local speed = 1.05 + (i % 4) * 0.32
    local distance = 6 + speed * age * (1 - age / (life * 1.62))
    local px = math_cos(a) * distance
    local py = 10 + math_sin(a) * distance * 0.55 - (arrival and (age * (0.48 + (i % 3) * 0.16)) or 0)
    local isGold = (i % 2 == 0)
    if isGold then
      vg.setStrokeColor(255/255, 233/255, 170/255, sparkFade * 0.92)
    else
      vg.setStrokeColor(255/255, 138/255, 54/255, sparkFade * 0.86)
    end
    vg.beginPath()
    vg.moveTo(px, py)
    vg.lineTo(px - math_cos(a) * (4.2 * tailScale), py + (arrival and (3.0 * tailScale) or (-math_sin(a) * 2.2 * tailScale)))
    vg.stroke()
  end
  vg.pop()
end

local drawFlamePlume

local function drawScorchAirEffects(left, right, top, bottom)
  local isLow = graphicsQuality.isLowQuality()
  local isHigh = graphicsQuality.isHighQuality()
  for i = 1, MAX_SCORCH_TRAILS do
    local s = scorchTrails[i]
    if s.active then
      if s.envelopeDirty then
        rebuildScorchEnvelope(s)
      end
      local visible = true
      if left ~= nil then
        visible = not (s.worldMaxX < left or s.worldMinX > right or s.worldMaxY < top or s.worldMinY > bottom)
      end
      if visible then
        local postFrac = s.recording and 0.0 or math_min(1.0, s.postAge / math_max(1, s.maxPostLife))
        local baseFade = (postFrac <= 0.56) and 1.0 or (1.0 - smoothstep01((postFrac - 0.56) / 0.44))
        if baseFade > 0.01 then
          local heat = s.recording and 1.0 or (1.0 - smoothstep01(postFrac / 0.72))
          local tSim = s.activeAge + s.postAge

          -- Residual low flames flickering along the corridor immediately after ULT ends (0..0.67s)
          if (not isLow) and (not s.recording) and s.postAge < RESIDUAL_FLAME_FRAMES then
            local flameFade = 1.0 - smoothstep01(s.postAge / RESIDUAL_FLAME_FRAMES)
            for k = 1, MAX_RESIDUAL_FLAMES do
              local uFrac = 0.09 + ((k - 1) / (MAX_RESIDUAL_FLAMES - 1)) * 0.78
              local vBias = (pseudoRand(s.seed * 4.21 + k * 2.77) - 0.5) * 0.56
              local fx, fy = sampleScorchAnchorWorld(s, uFrac, vBias)
              local sway = math_sin(tSim * 0.24 + k * 1.9 + s.seed) * 0.24
              local flen = (11 + (k % 3) * 4) * flameFade * (0.85 + 0.15 * math_sin(tSim * 0.37 + k))
              local fhw = (3.4 + (k % 2) * 0.8) * (0.45 + 0.55 * flameFade)
              drawFlamePlume(fx, fy, -math_pi * 0.5 + sway, flen, fhw, 0.94, 0.32, 0.09, 0.74 * flameFade)
              drawFlamePlume(fx, fy, -math_pi * 0.5 + sway * 0.65, flen * 0.64, fhw * 0.50, 1.0, 0.82, 0.32, 0.86 * flameFade)
            end
          end

          -- Rising incandescent embers & drifting volcanic ash flakes
          local emberStep = isLow and 3 or (isHigh and 1 or 2)
          local embers = s.embers
          local ashAllowed = (not isLow) and (postFrac >= 0.06 and postFrac <= 0.85)
          local ashEnv = ashAllowed and math_sin(((postFrac - 0.06) / 0.79) * math_pi) or 0.0
          for k = 1, MAX_SCORCH_EMBERS, emberStep do
            local em = embers[k]
            if em.uFrac <= s.reachFrac then
              local prog = (tSim * em.speed + em.phase) % 1
              local lifeEnv = math_sin(prog * math_pi)
              if em.isAsh then
                if ashEnv > 0.02 then
                  local wx, wy = sampleScorchAnchorWorld(s, em.uFrac, em.vBias)
                  local px = wx + math_sin(prog * TAU + em.phase * 7.0) * 6.5
                  local py = wy - prog * (22 + em.drift * 16)
                  local shade = (k % 2 == 0) and 0.44 or 0.26
                  vg.setFillColor(shade, shade * 0.82, shade * 0.76, 0.58 * lifeEnv * ashEnv * baseFade)
                  vg.fillEllipse(px, py, em.sz * 1.35, em.sz * 0.62, prog * 2.4 + em.phase, 6)
                end
              elseif s.recording or heat > 0.04 then
                local wx, wy = sampleScorchAnchorWorld(s, em.uFrac, em.vBias)
                local px = wx + math_sin(prog * TAU + em.phase * 7.0) * 5.0
                local py = wy - prog * (20 + em.drift * 14)
                local eAlpha = lifeEnv * heat * baseFade
                if not isLow then
                  vg.setFillColor(0.95, 0.32, 0.08, 0.28 * eAlpha)
                  vg.fillCircle(px, py, em.sz * 2.1, 6)
                end
                local eg = 0.36 + (0.84 - 0.36) * heat
                local eb = 0.10 + (0.42 - 0.10) * heat
                vg.setFillColor(1.0, eg, eb, 0.90 * eAlpha)
                vg.fillCircle(px, py, em.sz * 0.92, 6)
              end
            end
          end
        end
      end
    end
  end
end

function M.drawIgnisStepAir(left, right, top, bottom)
  drawScorchAirEffects(left, right, top, bottom)
  for i = 1, #trail do
    local mark = trail[i]
    if isVisible(mark, left, right, top, bottom, 40) then
      local age = TRAIL_LIFE - mark.life
      vg.push()
      vg.translate(mark.x, mark.y)
      vg.mulAlpha(math_min(1, mark.life / 36) * 0.8)
      local sway = math_sin(age * 0.24 + (i - 1) * 2.1) * 3
      local height = (9 + math_sin(age * 0.33 + (i - 1)) * 3) * math_min(1, mark.life / 35)
      M.drawIgnisFlame(0, 0, 5, height, sway, "#ed582b")
      M.drawIgnisFlame(0, 0, 2.5, height * 0.65, sway * 0.6, "#ffd17c")
      vg.setFillColor("#ffd9a0")
      local p = ((age + (i - 1) * 7) % 30) / 30
      vg.mulAlpha(math_sin(p * math_pi))
      vg.fillRect(sway * 2, -p * 25, 1.2, 1.8)
      vg.pop()
    end
  end
  for i = 1, #bursts do
    local b = bursts[i]
    if isVisible(b, left, right, top, bottom, 100) then
      M.drawIgnisStepBurst(b.x, b.y, b.maxLife - b.life, b.arrival, b.facing)
    end
  end
end

-- Convex tapered feather plume helper (zero allocations, zero push/pop churn)
drawFlamePlume = function(ox, oy, ang, len, halfW, r, g, b, a)
  local ca, sa = math_cos(ang), math_sin(ang)
  local nx, ny = -sa, ca
  local mx = ox + ca * (len * 0.48)
  local my = oy + sa * (len * 0.48)
  local tx = ox + ca * len
  local ty = oy + sa * len
  plumeQuad[1][1], plumeQuad[1][2] = ox + nx * (halfW * 0.45), oy + ny * (halfW * 0.45)
  plumeQuad[2][1], plumeQuad[2][2] = mx + nx * halfW, my + ny * halfW
  plumeQuad[3][1], plumeQuad[3][2] = tx, ty
  plumeQuad[4][1], plumeQuad[4][2] = mx - nx * (halfW * 0.65), my - ny * (halfW * 0.65)
  vg.setFillColor(r, g, b, a)
  vg.fillPolygon(plumeQuad)
end

local WING_ANGLES = { -0.95, -0.56, -0.18, 0.22 }
local WING_LENGTHS = { 29.0, 26.5, 21.5, 15.0 }
local WING_WIDTHS = { 4.2, 4.0, 3.4, 2.7 }

-- Layered Phoenix flame wings unfurling behind Ignis during Julgamento Solar (local hero space)
function M.drawPhoenixWings(age, totalDuration, bob, tFrame)
  local total = totalDuration or M.CFG.totalDuration
  if age < 0 or age >= total then return end
  bob = bob or 0
  tFrame = tFrame or 0

  local openP
  local alphaMul = 1.0
  if age < M.CFG.ignitionFrames then
    local p = age / M.CFG.ignitionFrames
    local e = 1 - (1 - p) ^ 3
    openP = e * 1.10 - (p > 0.72 and ((p - 0.72) / 0.28) * 0.10 or 0)
    alphaMul = math_min(1, p * 2.2)
  elseif age > total - M.CFG.fadeFrames then
    local f = math_max(0, (total - age) / M.CFG.fadeFrames)
    openP = 0.85 + f * 0.15
    alphaMul = f
  else
    openP = 1.0 + math_sin(tFrame * 0.22) * 0.055
  end

  local flap = math_sin(tFrame * 0.24) * 0.065
  vg.push()
  vg.translate(-1.5, -2.5 + bob)
  vg.mulAlpha(alphaMul)

  for sideIdx = 1, 2 do
    local side = (sideIdx == 1) and -1 or 1
    local sx = (side == -1) and 1.12 or 0.90
    local ox = side * 2.8
    local oy = 0

    for pIdx = 1, 4 do
      local baseAng = WING_ANGLES[pIdx] + flap * (1 + (pIdx - 1) * 0.15)
      local ang = (side == 1) and baseAng or (math_pi - baseAng)
      local len = WING_LENGTHS[pIdx] * openP * sx
      local hw = WING_WIDTHS[pIdx] * (0.6 + openP * 0.4)

      drawFlamePlume(ox, oy, ang, len, hw * 1.15, 143/255, 17/255, 30/255, 0.78)
      drawFlamePlume(ox, oy, ang, len * 0.86, hw * 0.88, 230/255, 92/255, 30/255, 0.88)
      drawFlamePlume(ox, oy, ang, len * 0.68, hw * 0.56, 245/255, 188/255, 56/255, 0.94)
      drawFlamePlume(ox, oy, ang, len * 0.44, hw * 0.25, 1.0, 245/255, 204/255, 0.96)
    end

    -- Subtle diamond ash sparks drifting off wingtips
    for e = 0, 2 do
      local ep = ((tFrame * 0.45 + e * 7 + sideIdx * 5) % 24) / 24
      local refAng = (side == 1) and WING_ANGLES[e + 1] or (math_pi - WING_ANGLES[e + 1])
      local dist = (WING_LENGTHS[e + 1] * 0.78 + ep * 9.0) * openP * sx
      local ex = ox + math_cos(refAng) * dist
      local ey = oy + math_sin(refAng) * dist - ep * 6.0
      local sAlpha = math_sin(ep * math_pi) * 0.9
      if e == 0 then
        vg.setFillColor(1.0, 243/255, 196/255, sAlpha)
      else
        vg.setFillColor(1.0, 174/255, 66/255, sAlpha)
      end
      vg.beginPath()
      vg.moveTo(ex, ey - 1.1); vg.lineTo(ex + 0.65, ey); vg.lineTo(ex, ey + 1.1); vg.lineTo(ex - 0.65, ey)
      vg.closePath()
      vg.fill()
    end
  end
  vg.pop()
end

-- Sample beam centerline & width profile at fractional position f in [0, 1]
local function sampleBeamSpine(f)
  local pos = f * BEAM_SEGS
  local idx = math_floor(pos) + 1
  if idx < 1 then idx = 1 elseif idx >= BEAM_STATIONS then idx = BEAM_STATIONS - 1 end
  local t = pos - (idx - 1)
  local yc = beamYC[idx] + (beamYC[idx + 1] - beamYC[idx]) * t
  local pr = beamProf[idx] + (beamProf[idx + 1] - beamProf[idx]) * t
  return yc, pr
end

-- Continuous Solar Plasma Beam (world or preview space, smooth Mesh gradient, zero-GC)
function M.drawSolarBeam(originX, originY, angle, length, halfWidth, openScale, tFrame, isEvolved)
  if openScale <= 0.02 or length <= 4 then return end
  tFrame = tFrame or 0
  local wScale = clampVal(openScale, 0.05, 1.25)
  local hw = halfWidth * wScale

  -- Populate 19 undulating longitudinal stations shared by every ribbon layer
  for i = 1, BEAM_STATIONS do
    local f = (i - 1) / BEAM_SEGS
    beamX[i] = f * length
    local envSin = math_sin(f * math_pi)
    beamYC[i] = (math_sin(tFrame * 0.42 - f * 8.5) * 0.55 + math_sin(tFrame * 0.71 - f * 15.0) * 0.45) * (hw * 0.085) * envSin

    local prof
    if f < 0.08 then
      prof = 0.72 + (f / 0.08) * 0.32
    elseif f > 0.84 then
      local tf = (f - 0.84) / 0.16
      prof = 1.0 - (1.0 - 0.18) * smoothstep01(tf)
    else
      prof = 1.0 + math_sin(tFrame * 0.52 - f * 11.0) * 0.08 + math_sin(tFrame * 0.88 - f * 19.0) * 0.04
    end
    beamProf[i] = prof

    if f > 0.86 then
      beamTipA[i] = 1.0 - smoothstep01((f - 0.86) / 0.14)
    else
      beamTipA[i] = 1.0
    end
  end

  vg.push()
  vg.translate(originX, originY)
  vg.rotate(angle)

  -- 1. Soft radial back-bloom at staff muzzle
  local mGrad = isEvolved and muzzleBloomGradEvo or muzzleBloomGrad
  vg.setFillGradient(setRadGrad(mGrad, 4, 0, 2, hw * 1.72))
  vg.fillEllipse(4, 0, hw * 1.48, hw * 1.72, 0, 20)
  vg.setFillGradient(nil)

  -- 2. Outer smoky thermal corona (smooth transverse Mesh gradient, alpha blend)
  local cR = isEvolved and 0.84 or 0.92
  local cG = isEvolved and 0.11 or 0.24
  local cB = isEvolved and 0.16 or 0.07
  local cA = isEvolved and 0.44 or 0.38
  drawBeamRibbonStrip(-hw * 1.62, 0,         cR, cG, cB, 0.0, cR, cG, cB, cA,  false)
  drawBeamRibbonStrip(0,          hw * 1.62, cR, cG, cB, cA,  cR, cG, cB, 0.0, false)

  -- 3. Molten solar plasma mantle (smooth Mesh gradient, alpha blend)
  local mInG = isEvolved and 0.38 or 0.62
  drawBeamRibbonStrip(-hw * 1.06, 0,         0.94, 0.34, 0.08, 0.0,  1.0, mInG, 0.14, 0.86, false)
  drawBeamRibbonStrip(0,          hw * 1.06, 1.0,  mInG, 0.14, 0.86, 0.94, 0.34, 0.08, 0.0, false)

  -- 4. 10 asymmetric licking flame tongues along outer flanks (2 convex passes each)
  for k = 0, 9 do
    local sp = (tFrame * 0.056 + k * 0.103) % 1
    local f = 0.06 + sp * 0.84
    local side = (k % 2 == 0) and 1 or -1
    local fade = math_sin(sp * math_pi)
    if fade > 0.05 then
      local yc, pr = sampleBeamSpine(f)
      local fx = f * length
      local fy = yc + side * hw * 0.62 * pr
      local fang = side * (0.24 + (k % 3) * 0.06)
      local flen = hw * (0.95 + (k % 3) * 0.28) * fade
      local fhw = hw * 0.26 * fade
      drawFlamePlume(fx, fy, fang, flen, fhw, isEvolved and 0.88 or 0.94, isEvolved and 0.18 or 0.30, isEvolved and 0.14 or 0.08, 0.62 * fade)
      drawFlamePlume(fx, fy, fang, flen * 0.68, fhw * 0.54, 1.0, 0.78, 0.28, 0.74 * fade)
    end
  end

  -- 5. Incandescent white-gold fusion core (additive halo + crisp alpha hot core)
  local hG = isEvolved and 0.68 or 0.82
  local hB = isEvolved and 0.42 or 0.36
  drawBeamRibbonStrip(-hw * 0.56, 0,         1.0, hG, hB, 0.0,  1.0, hG, hB, 0.68, true)
  drawBeamRibbonStrip(0,          hw * 0.56, 1.0, hG, hB, 0.68, 1.0, hG, hB, 0.0,  true)

  drawBeamRibbonStrip(-hw * 0.22, 0,         1.0, 0.99, 0.92, 0.0,  1.0, 0.99, 0.92, 0.96, false)
  drawBeamRibbonStrip(0,          hw * 0.22, 1.0, 0.99, 0.92, 0.96, 1.0, 0.99, 0.92, 0.0,  false)

  -- 6. Two intertwined helical plasma filaments + 3 soft directional surge chevrons
  vg.setLineCap("round")
  vg.setLineJoin("round")
  for strand = 0, 1 do
    local phase = strand * math_pi
    for pass = 1, 2 do
      if pass == 1 then
        vg.setStrokeColor(isEvolved and 1.0 or 1.0, isEvolved and 0.46 or 0.68, isEvolved and 0.24 or 0.22, 0.30)
        vg.setLineWidth(math_max(2.2, hw * 0.17))
      else
        vg.setStrokeColor(1.0, 244/255, 200/255, 0.86)
        vg.setLineWidth(math_max(0.95, hw * 0.062))
      end
      vg.beginPath()
      for i = 1, BEAM_STATIONS do
        local f = (i - 1) / BEAM_SEGS
        local taperEnds = math_sin(f * math_pi)
        local hy = beamYC[i] + math_sin(f * 13.5 - tFrame * 0.52 + phase) * (hw * 0.54) * beamProf[i] * taperEnds
        if i == 1 then vg.moveTo(beamX[i], hy) else vg.lineTo(beamX[i], hy) end
      end
      vg.stroke()
    end
  end

  for k = 0, 2 do
    local prog = (tFrame * 0.024 + k * 0.333) % 1
    local f = 0.07 + prog * 0.82
    local yc, pr = sampleBeamSpine(f)
    local sx = f * length
    local surgeFade = math_sin(prog * math_pi)
    local sHw = hw * pr

    -- Soft translucent luminous collar
    vg.setFillColor(1.0, 238/255, 178/255, 0.18 * surgeFade)
    vg.fillEllipse(sx, yc, hw * 0.38, sHw * 0.88, 0, 14)

    -- Upper & lower swept directional chevron arcs (replaces hard wireframe rings)
    local chevLen = hw * 0.58
    vg.setStrokeColor(1.0, 240/255, 176/255, 0.72 * surgeFade)
    vg.setLineWidth(math_max(1.0, hw * 0.07 * (1 - prog * 0.25)))
    vg.beginPath()
    vg.moveTo(sx + chevLen * 0.32, yc)
    vg.quadraticCurveTo(sx - chevLen * 0.10, yc - sHw * 0.78, sx - chevLen, yc - sHw * 1.06, 6)
    vg.moveTo(sx + chevLen * 0.32, yc)
    vg.quadraticCurveTo(sx - chevLen * 0.10, yc + sHw * 0.78, sx - chevLen, yc + sHw * 1.06, 6)
    vg.stroke()
  end

  -- 7. Solar Ignition Seal at muzzle (incandescent throat, amber halo, fine gold ring, 6 diamond rays)
  vg.setFillColor(1.0, 246/255, 214/255, 0.90)
  vg.fillEllipse(6, 0, hw * 0.56, hw * 0.44, 0, 14)
  vg.setFillColor(1.0, 1.0, 1.0, 0.98)
  vg.fillEllipse(5, 0, hw * 0.30, hw * 0.24, 0, 12)

  vg.setStrokeColor(1.0, 194/255, 84/255, 0.36)
  vg.setLineWidth(math_max(2.4, hw * 0.16))
  vg.strokeEllipse(3, 0, hw * 0.32, hw * 1.04, 0, 22)
  vg.setStrokeColor(1.0, 242/255, 186/255, 0.90)
  vg.setLineWidth(math_max(1.0, hw * 0.055))
  vg.strokeEllipse(3, 0, hw * 0.32, hw * 1.04, 0, 22)

  -- 6 rotating diamond sun rays around seal
  local rayRot = tFrame * 0.11
  vg.setFillColor(1.0, 244/255, 194/255, 0.88)
  for r = 0, 5 do
    local ra = rayRot + r * (TAU / 6)
    local ca, sa = math_cos(ra), math_sin(ra)
    local nx, ny = -sa, ca
    local rIn = hw * 0.34
    local rMid = hw * 0.78
    local rOut = hw * (r % 2 == 0 and 1.38 or 1.12)
    local rw = hw * 0.075
    beamQuad[1][1], beamQuad[1][2] = 3 + ca * rIn * 0.35, sa * rIn
    beamQuad[2][1], beamQuad[2][2] = 3 + ca * rMid * 0.35 + nx * rw * 0.55, sa * rMid + ny * rw
    beamQuad[3][1], beamQuad[3][2] = 3 + ca * rOut * 0.35, sa * rOut
    beamQuad[4][1], beamQuad[4][2] = 3 + ca * rMid * 0.35 - nx * rw * 0.55, sa * rMid - ny * rw
    vg.fillPolygon(beamQuad)
  end

  -- 8. Lance-tip bloom + 3 short tip flame plumes + 14 directional diamond sparks
  local tipGrad = isEvolved and tipBloomGradEvo or tipBloomGrad
  vg.setFillGradient(setRadGrad(tipGrad, length - hw * 0.15, 0, 1, hw * 0.92))
  vg.fillEllipse(length - hw * 0.15, 0, hw * 0.96, hw * 0.72, 0, 14)
  vg.setFillGradient(nil)

  local tipBaseX = length - hw * 0.45
  local tipFlick = 0.86 + 0.18 * math_sin(tFrame * 0.62)
  drawFlamePlume(tipBaseX, 0, 0.0, hw * 1.15 * tipFlick, hw * 0.24, 1.0, 0.78, 0.28, 0.76)
  drawFlamePlume(tipBaseX, 0, -0.26, hw * 0.82 * tipFlick, hw * 0.18, isEvolved and 0.92 or 0.98, 0.38, 0.14, 0.62)
  drawFlamePlume(tipBaseX, 0, 0.26, hw * 0.82 * tipFlick, hw * 0.18, isEvolved and 0.92 or 0.98, 0.38, 0.14, 0.62)

  for k = 0, 13 do
    local sp = (tFrame * (0.052 + (k % 3) * 0.011) + k * 0.0714) % 1
    local f = 0.04 + sp * 0.94
    local yc, pr = sampleBeamSpine(f)
    local side = (k % 2 == 0) and 1 or -1
    local spread = (0.48 + (k % 4) * 0.22 + sp * 0.28)
    local sx = f * length
    local sy = yc + side * hw * spread * pr + math_sin(tFrame * 0.28 + k * 2.1) * (hw * 0.12)
    local sFade = math_sin(sp * math_pi)
    if sFade > 0.04 then
      local sLen = hw * (0.24 + (k % 3) * 0.09)
      local sWid = hw * (0.055 + (k % 2) * 0.025)
      if k % 3 == 0 then
        vg.setFillColor(1.0, 245/255, 204/255, sFade * 0.94)
      else
        vg.setFillColor(1.0, 158/255, 51/255, sFade * 0.88)
      end
      beamQuad[1][1], beamQuad[1][2] = sx + sLen, sy
      beamQuad[2][1], beamQuad[2][2] = sx, sy + sWid
      beamQuad[3][1], beamQuad[3][2] = sx - sLen * 0.85, sy
      beamQuad[4][1], beamQuad[4][2] = sx, sy - sWid
      vg.fillPolygon(beamQuad)
    end
  end

  vg.pop()
end

function M.drawActiveSolarBeam(player, tFrame)
  if not player or (player.ignisBeamTimer or 0) <= 0 then return end
  local maxT = player.ignisBeamMax or M.CFG.totalDuration
  local age = maxT - player.ignisBeamTimer
  local ang = player.ignisBeamAngle or 0
  local sc = player.scale or 1
  local ox = player.x + math_cos(ang) * 16 * sc
  local oy = player.y - 16 * sc + math_sin(ang) * 12 * sc

  if age < M.CFG.ignitionFrames then
    local p = age / M.CFG.ignitionFrames
    local r = (9 + p * 17) * (1 - (p > 0.78 and (p - 0.78) / 0.22 * 0.30 or 0))
    vg.push()
    vg.translate(ox, oy)

    -- Soft radial solar charge bloom
    vg.setFillGradient(setRadGrad(ignitionOrbGrad, 0, 0, 1, r * 1.85))
    vg.fillCircle(0, 0, r * 1.85, 20)
    vg.setFillGradient(nil)

    -- 6 inward suction streaks pulling fire into the staff tip
    local spin = (tFrame or 0) * 0.12 + p * 1.4
    vg.setLineCap("round")
    vg.setStrokeColor(1.0, 232/255, 148/255, 0.82 * (0.35 + 0.65 * p))
    vg.setLineWidth(1.4)
    vg.beginPath()
    local rIn = r * (0.45 + (1 - p) * 0.65)
    local rOut = r * (2.5 - p * 1.25)
    for k = 0, 5 do
      local a = spin + k * (TAU / 6)
      local ca, sa = math_cos(a), math_sin(a)
      vg.moveTo(ca * rOut, sa * rOut)
      vg.lineTo(ca * rIn, sa * rIn)
    end
    vg.stroke()

    -- Contracting fine solar seal ring + vibrant white-gold core
    vg.setStrokeColor(1.0, 240/255, 178/255, 0.88)
    vg.setLineWidth(1.3)
    vg.strokeCircle(0, 0, r * (1.85 - p * 1.05), 22)
    vg.setFillColor(1.0, 252/255, 234/255, 0.98)
    vg.fillCircle(0, 0, r * 0.36, 12)
    vg.pop()
    return
  end

  local fireAge = age - M.CFG.ignitionFrames
  local openScale = 1.0
  if fireAge < 5 then
    local fp = fireAge / 5
    openScale = 0.2 + fp * 0.95
  elseif age > maxT - M.CFG.fadeFrames then
    openScale = math_max(0, (maxT - age) / M.CFG.fadeFrames)
  end
  M.drawSolarBeam(ox, oy, ang, M.CFG.beamLength, M.CFG.beamHalfWidth, openScale, tFrame, not not player.evolvedStaff)
end

return M
