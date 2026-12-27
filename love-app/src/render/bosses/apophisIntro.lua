-- Boss 5: Apófis, o Devorador das Dunas — 4-Act Sand Breach SPAWN_INTRO (360 frames / 6.0s)
-- Zero-GC module choreographing:
--   Act 1 (0.00..0.25): Sismo & Espiral das Dunas (~70px seismic crest spiraling inward + collapse funnel)
--   Act 2 (0.25..0.56): Irrupção Vertical em Cone-Broca & Torre do Leviatã (vg.clip crater + flying boulders)
--   Act 3 (0.56..0.84): Recuo & Rugido Circular das Dunas (circular maw opens 0->1 + 3 sand-sonic rings + dust streaks)
--   Act 4 (0.84..1.00): Enrolar de Combate & Convergência Exata para CHASE (coil_s, crater closes cleanly)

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
local POLY_PENT = mats.POLY.PENT
local POLY_TRI = mats.POLY.TRI

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local drawBeveledPlate = mats.drawBeveledPlate

M.CRATER_Y = 58
M.INTRO_DURATION = 360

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

local CRATER_SLOT = {
  x = 0, y = 0, rx = 78, ry = 31, pocketBot = 200,
  lipX = {0,0,0,0,0,0,0,0,0,0}, lipY = {0,0,0,0,0,0,0,0,0,0},
}
local INTRO_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0, eyeLookX = 0.35, eyeLookY = 0.0 }
local COIL_OPTS = { x = 0, y = 0, facing = 1, phase = 0 }
local INTRO_CTX = { jawOpen = 0, fc = 0, faceSign = 1 }

local function introCraterMaskCb()
  BODY_PARTS.traceCraterClipMask(CRATER_SLOT)
end

local function renderIntroWormCb()
  BODY_PARTS.drawWormBody(INTRO_SEGS, 0.0, INTRO_CTX.jawOpen, INTRO_CTX.fc, false, false, 0.0, INTRO_CTX.faceSign, INTRO_BODY_OPTS)
end

-- 10 deterministic sandstone boulders blasted upward in Act 2
local BREACH_BOULDERS = {
  { ang = -2.72, dist = 122, h = 112, sz = 11.5, rot = -2.2, delay = 0.00 },
  { ang = -2.30, dist =  96, h = 148, sz = 13.5, rot = -1.6, delay = 0.04 },
  { ang = -1.92, dist =  72, h = 166, sz = 10.0, rot =  2.4, delay = 0.08 },
  { ang = -1.24, dist =  76, h = 162, sz = 12.0, rot = -1.9, delay = 0.02 },
  { ang = -0.82, dist = 104, h = 142, sz = 14.0, rot =  2.1, delay = 0.06 },
  { ang = -0.40, dist = 128, h = 108, sz = 10.5, rot =  1.7, delay = 0.10 },
  { ang = -2.50, dist =  84, h =  86, sz =  7.5, rot =  3.0, delay = 0.14 },
  { ang = -0.62, dist =  88, h =  92, sz =  8.0, rot = -2.8, delay = 0.12 },
  { ang = -1.58, dist =  44, h = 180, sz =  8.8, rot =  2.5, delay = 0.05 },
  { ang = -2.92, dist = 112, h =  78, sz =  9.0, rot = -1.4, delay = 0.16 },
}

-- 12 deterministic sand/wind roar streaks radiating from maw in Act 3
local ROAR_DUST_STREAKS = {
  { ang = -0.58, r0 = 28, len = 76, w = 2.6, delay = 0.00, lit = true },
  { ang = -0.34, r0 = 32, len = 98, w = 3.2, delay = 0.08, lit = false },
  { ang = -0.14, r0 = 30, len = 112, w = 2.8, delay = 0.04, lit = true },
  { ang =  0.06, r0 = 34, len = 118, w = 3.4, delay = 0.12, lit = true },
  { ang =  0.24, r0 = 28, len = 104, w = 2.8, delay = 0.06, lit = false },
  { ang =  0.44, r0 = 32, len = 84, w = 2.5, delay = 0.16, lit = true },
  { ang = -0.78, r0 = 26, len = 64, w = 2.0, delay = 0.18, lit = false },
  { ang =  0.66, r0 = 26, len = 66, w = 2.1, delay = 0.20, lit = false },
  { ang = -0.22, r0 = 40, len = 90, w = 2.2, delay = 0.24, lit = true },
  { ang =  0.14, r0 = 38, len = 94, w = 2.4, delay = 0.26, lit = true },
  { ang = -0.46, r0 = 36, len = 72, w = 1.9, delay = 0.30, lit = false },
  { ang =  0.34, r0 = 36, len = 74, w = 2.0, delay = 0.32, lit = false },
}

-- Returns act index (1..4), craterOpen, jawOpen, isSubmerged for tests & future audio cues
function M.getActInfo(p)
  local u = clamp01(p or 0)
  if u < 0.25 then
    local cOpen = (u < 0.20) and 0 or smoothstep(seg(u, 0.20, 0.25)) * 0.24
    return 1, cOpen, 0.0, true
  elseif u < 0.56 then
    local cOpen
    if u < 0.34 then
      local eu = seg(u, 0.25, 0.34)
      -- Elastic overshoot (0.24 -> 1.12 -> 1.0)
      cOpen = lerp(0.24, 1.0, eu) + sin(eu * PI) * 0.12
    else
      cOpen = 1.0
    end
    return 2, cOpen, 0.0, false
  elseif u < 0.84 then
    local jaw
    if u < 0.64 then
      jaw = 0.0
    else
      jaw = smoothstep(seg(u, 0.64, 0.72))
    end
    return 3, 1.0, jaw, false
  else
    local closeU = seg(u, 0.86, 1.00)
    local cOpen = max(0, 1.0 - smoothstep(closeU))
    local jaw = lerp(1.0, 0.72, smoothstep(seg(u, 0.84, 1.00)))
    return 4, cOpen, jaw, false
  end
end

-- Responsive dynamic camera framing across all 4 acts (Desktop 1280x720 & Mobile 390x844)
function M.getIntroFraming(boss, baseZoom, viewW, viewH)
  local bz = baseZoom or 1.0
  local vw = viewW or 1280
  local vh = viewH or 720
  local isPortrait = (vh > vw)
  local isCompactH = (not isPortrait) and (vh < 520)
  local introMax = max(1, (boss and boss.introDuration) or M.INTRO_DURATION)
  local p = clamp01(1.0 - (((boss and boss.introTimer) or 0) / introMax))

  local zAct2 = isPortrait and 0.90 or (isCompactH and 0.80 or 0.86)
  local zAct3 = isPortrait and 0.86 or (isCompactH and 0.76 or 0.82)
  local fAct2 = isPortrait and -52  or (isCompactH and -84  or -76)
  local fAct3 = isPortrait and -44  or (isCompactH and -76  or -68)

  local zoomMult
  if p < 0.25 then
    zoomMult = lerp(1.10, 1.24, smoothstep(seg(p, 0.00, 0.25)))
  elseif p < 0.56 then
    zoomMult = lerp(1.24, zAct2, smoothstep(seg(p, 0.25, 0.56)))
  elseif p < 0.84 then
    zoomMult = lerp(zAct2, zAct3, smoothstep(seg(p, 0.56, 0.84)))
  else
    zoomMult = lerp(zAct3, 1.00, smoothstep(seg(p, 0.84, 1.00)))
  end

  local focusOffY
  if p < 0.25 then
    focusOffY = 38
  elseif p < 0.56 then
    focusOffY = lerp(38, fAct2, smoothstep(seg(p, 0.25, 0.56)))
  elseif p < 0.84 then
    focusOffY = lerp(fAct2, fAct3, smoothstep(seg(p, 0.56, 0.84)))
  else
    focusOffY = lerp(fAct3, 0, smoothstep(seg(p, 0.84, 1.00)))
  end

  local fitW = max(0.4, (vw - 32) / 360)
  local fitH = max(0.4, (vh - 48) / 330)
  local targetZoom = max(0.4, min(bz * zoomMult, fitW, fitH))
  return targetZoom, (boss and boss.x) or 0, ((boss and boss.y) or 0) + focusOffY
end

-- Computes the coiled-tower upright emergence pose for Acts 2 & 3
local function buildTowerPose(outSegs, ex, crY, faceSign, riseFrac, recoilAmt, roarReach, fc)
  local easeRise = 1 - (1 - riseFrac) * (1 - riseFrac) * (1 - riseFrac)
  local headZMax = lerp(-24, 152, easeRise) - recoilAmt * 14
  local sway = sin(fc * 0.08) * (4.5 * easeRise)
  for i = 1, SEG_COUNT do
    local s = outSegs[i]
    local u = (i - 1) / (SEG_COUNT - 1)
    -- Strong vertical cobra tower for segs 1..10, plunging below front lip for segs 11..16;
    -- subtle cervical forward arch on top segments during Act 3 roar (roarReach > 0)
    local neckT = max(0, 1.0 - u / 0.30)
    local neckHook = neckT * neckT
    local zVal
    if u <= 0.66 then
      local v = u / 0.66
      zVal = lerp(headZMax, 8, v * 0.88 + v * v * 0.12) - neckHook * roarReach * 22
    else
      local v = (u - 0.66) / 0.34
      zVal = lerp(8, -76, v)
    end
    local arcX = sin(u * 3.05 + 0.42) * 32 * (1 - u * 0.42)
    local leanX = (1 - u) * (18 + roarReach * 10 - recoilAmt * 20) + neckHook * roarReach * 42
    local swayX = (1 - u) * sway
    s.x = ex + (arcX + leanX + swayX) * faceSign
    s.y = crY - 12 + u * 22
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

-- Draws inward suction funnel + radial sand tension fissures at end of Act 1
local function drawCollapseFunnel(cx, cy, u, fc, detail)
  local eu = smoothstep(u)
  local rx = lerp(86, 48, eu)
  local ry = lerp(36, 20, eu)

  vg.push()
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  vg.setFillColor(PSAND.lipDark, 0.34 + 0.36 * eu)
  vg.fillEllipse(cx, cy + 2, rx * 1.15, ry * 1.18, 0, detail and 22 or 14)

  -- Concentric collapsing sand rings spiraling inward
  for rIdx = 0, 2 do
    local ph = (fc * 0.04 + rIdx / 3) % 1
    local rr = 1.0 - ph * 0.72
    vg.setStrokeColor(PSAND.lipLit, (1 - ph) * (0.45 + 0.45 * eu))
    vg.setLineWidth(1.8 + eu * 1.0)
    vg.strokeEllipse(cx, cy, rx * rr * 1.32, ry * rr * 1.32, 0, detail and 20 or 14)
  end

  -- Sharp radial fissures radiating from the collapsing epicenter
  vg.setStrokeColor(PSAND.crack, 0.72 + 0.25 * eu)
  vg.setLineWidth(2.0 + eu * 1.2)
  vg.beginPath()
  for i = 0, 7 do
    local a = (i / 8) * TAU + 0.22
    local ca, sa = cos(a), sin(a)
    local r0 = rx * 0.32
    local r1 = rx * (1.12 + (i % 3) * 0.16) * (0.65 + 0.35 * eu)
    local mid = (r0 + r1) * 0.5
    local jit = ((i % 2 == 0) and 1 or -1) * 0.14
    vg.moveTo(cx + ca * r0, cy + sa * ry * 0.32)
    vg.lineTo(cx + cos(a + jit) * mid, cy + sin(a + jit) * ry * 0.92)
    vg.lineTo(cx + ca * r1, cy + sa * ry * 1.38)
  end
  vg.stroke()

  vg.pop()
end

-- Draws sandstone boulder shards arcing skyward during Act 2 eruption
local function drawBreachBoulders(cx, cy, bu)
  if bu <= 0.01 or bu >= 1.0 then return end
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
  end
  vg.pop()
end

-- Draws 3 organic ochre-gold sonic sand shockwave rings + dust streaks aligned to the open circular maw in Act 3
local function drawRoarShockwavesAndDust(mx, my, headAng, cx, cy, ru, _faceSign, detail)
  if ru <= 0.01 or ru >= 1.0 then return end
  local caH, saH = cos(headAng), sin(headAng)
  local segGround = detail and 28 or 18
  local segSonic = detail and 24 or 16

  vg.push()
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  -- 3 staggered expanding ground + sonic waves
  for wIdx = 0, 2 do
    local wu = seg(ru, wIdx * 0.16, min(1.0, wIdx * 0.16 + 0.68))
    if wu > 0.02 and wu < 0.98 then
      local ease = 1 - (1 - wu) * (1 - wu)
      local alpha = (1.0 - wu) * (wIdx == 0 and 0.90 or 0.68)
      local gRx = lerp(42, 235 + wIdx * 24, ease)
      local gRy = gRx * 0.42
      vg.setStrokeColor(PSAND.lipDark, alpha * 0.72)
      vg.setLineWidth(lerp(8.5, 2.2, ease))
      vg.strokeEllipse(cx, cy, gRx, gRy, 0, segGround)

      vg.setStrokeColor((wIdx == 0) and P1.ridge or PSAND.lipLit, alpha)
      vg.setLineWidth(lerp(4.0, 1.2, ease))
      vg.strokeEllipse(cx, cy, gRx, gRy, 0, segGround)

      -- Crisp sonic roar ring fanning straight out along headAng from the circular maw
      local sR = lerp(18, 128 + wIdx * 18, ease)
      vg.setStrokeColor((wIdx == 0) and "#fff1c9" or PSAND.dustLit, alpha * 0.85)
      vg.setLineWidth(lerp(3.6, 1.0, ease))
      vg.strokeEllipse(mx + caH * (24 + ease * 42), my + saH * (24 + ease * 42), sR * 0.44, sR * 0.84, headAng, segSonic)
    end
  end

  -- Directional sand/wind roar streaks blasting out from the maw along headAng
  for i = 1, #ROAR_DUST_STREAKS, detail and 1 or 2 do
    local st = ROAR_DUST_STREAKS[i]
    local su = seg(ru, st.delay, min(1.0, st.delay + 0.62))
    if su > 0.02 and su < 0.98 then
      local ea = 1 - (1 - su) * (1 - su)
      local a = headAng + st.ang
      local rStart = st.r0 + ea * 92
      local rEnd = rStart + st.len * (0.45 + 0.55 * (1 - su))
      vg.setStrokeColor(st.lit and PSAND.dustLit or PSAND.lipMid, (1 - su) * 0.86)
      vg.setLineWidth(st.w * (1.1 - su * 0.5))
      vg.beginPath()
      vg.moveTo(mx + cos(a) * rStart, my + sin(a) * rStart)
      vg.lineTo(mx + cos(a) * rEnd, my + sin(a) * rEnd)
      vg.stroke()
    end
  end

  vg.pop()
end

function M.copyFinalPose(outSegs, e, fc)
  if not outSegs or not BODY_PARTS then return false end
  COIL_OPTS.x = (e and e.x) or 0
  COIL_OPTS.y = (e and e.y) or 0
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
  local ex = (e and e.x) or 0
  local ey = (e and e.y) or 0
  local faceSign = (e and e.facing == -1) and -1 or 1
  local fCount = fc or (e and e.introAnimFrame) or 0
  local crY = ey + M.CRATER_Y

  if prog < 0.25 then
    COIL_OPTS.x = ex
    COIL_OPTS.y = crY
    COIL_OPTS.facing = faceSign
    COIL_OPTS.phase = fCount * 0.05
    BODY_PARTS.buildPoseChain(outSegs, "subterranean_crest", COIL_OPTS)
  elseif prog < 0.56 then
    buildTowerPose(outSegs, ex, crY, faceSign, seg(prog, 0.25, 0.46), 0, 0, fCount)
  elseif prog < 0.84 then
    local recoilAmt, roarReach = 0, 0
    if prog < 0.64 then
      recoilAmt = smoothstep(seg(prog, 0.56, 0.64))
    else
      local burst = seg(prog, 0.64, 0.74)
      recoilAmt = 1.0 - smoothstep(burst)
      roarReach = smoothstep(burst) * (1.0 - 0.22 * seg(prog, 0.76, 0.84))
    end
    buildTowerPose(outSegs, ex, crY, faceSign, 1.0, recoilAmt, roarReach, fCount)
  else
    local blend = smoothstep(seg(prog, 0.84, 1.00))
    buildTowerPose(outSegs, ex, crY, faceSign, 1.0, 0, 0.78 * (1 - blend), fCount)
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
  local introMax = max(1, e.introDuration or M.INTRO_DURATION)
  local p = clamp01(1.0 - ((e.introTimer or 0) / introMax))
  local ex = e.x or 0
  local ey = e.y or 0
  local faceSign = (e.facing == -1) and -1 or 1
  local crY = ey + M.CRATER_Y
  local act, craterOpen, jawOpen = M.getActInfo(p)

  -- ACT 1 (0.00..0.25): Seismic crest spiraling inward -> collapse funnel
  if act == 1 then
    local spiralU = smoothstep(seg(p, 0.00, 0.21))
    local endAng = lerp(-2.35, 2.05, spiralU)
    local startAng = max(-2.35, endAng - 1.95)
    for i = 1, 12 do
      local frac = (i - 1) / 11
      local ang = lerp(startAng, endAng, frac)
      local rad = lerp(148, 12, seg(ang, -2.35, 2.05))
      SPIRAL_TRAIL[i].x = ex + cos(ang) * rad * faceSign
      SPIRAL_TRAIL[i].y = crY + sin(ang) * rad * 0.44
      SPIRAL_TRAIL[i].r = 22 + frac * 12
    end
    local headPt = SPIRAL_TRAIL[12]
    local prevPt = SPIRAL_TRAIL[11]
    local headAng = atan2(headPt.y - prevPt.y, headPt.x - prevPt.x)
    BODY_PARTS.drawSubterraneanCrest(headPt.x, headPt.y, headAng, 0.0, fCount, SPIRAL_TRAIL, 12)

    if p >= 0.19 then
      drawCollapseFunnel(ex, crY, seg(p, 0.19, 0.25), fCount, detail)
    end
    return
  end

  -- ACTS 2, 3, 4: Compute skeletal pose
  local useClip = true
  local shAlpha = 0.0
  local shakeX, shakeY = 0, 0
  local recoilAmt, roarReach = 0, 0
  local riseFrac = 1.0

  if act == 2 then
    riseFrac = seg(p, 0.25, 0.46)
    buildTowerPose(INTRO_SEGS, ex, crY, faceSign, riseFrac, 0, 0, fCount)
    shAlpha = smoothstep(seg(p, 0.30, 0.56)) * 0.72
  elseif act == 3 then
    if p < 0.64 then
      -- Anticipation recoil before roar burst
      recoilAmt = smoothstep(seg(p, 0.56, 0.64))
      shakeX = sin(fCount * 2.1) * 1.6 * recoilAmt
      shakeY = cos(fCount * 2.5) * 1.2 * recoilAmt
    else
      local burst = seg(p, 0.64, 0.74)
      recoilAmt = 1.0 - smoothstep(burst)
      roarReach = smoothstep(burst) * (1.0 - 0.22 * seg(p, 0.76, 0.84))
      local roarShake = (1.0 - seg(p, 0.64, 0.82)) * 2.2
      shakeX = sin(fCount * 2.7) * roarShake
      shakeY = cos(fCount * 3.1) * roarShake * 0.7
    end
    buildTowerPose(INTRO_SEGS, ex + shakeX, crY + shakeY, faceSign, 1.0, recoilAmt, roarReach, fCount)
    shAlpha = 0.72
  else
    -- Act 4 (0.84..1.00): smooth blend from reared tower straight into combat coil_s
    local blend = smoothstep(seg(p, 0.84, 1.00))
    M.copyPoseAtProgress(INTRO_SEGS, e, p, fCount)
    useClip = (p < 0.94 and craterOpen > 0.04)
    shAlpha = lerp(0.72, 1.00, blend)
  end

  -- 1. Ground shadow behind worm (soft fade-in matching body height)
  if shAlpha > 0.02 and BODY_PARTS.allowInlineShadow(e) then
    vg.push()
    vg.mulAlpha(shAlpha)
    BODY_PARTS.drawGroundShadows(INTRO_SEGS, 0.0, false)
    vg.pop()
  end

  -- 2. Back pit & rear sand berm of crater
  if craterOpen > 0.02 then
    BODY_PARTS.drawCraterBack(ex, crY, 78, 31, craterOpen, 0.0, fCount)
  end

  -- 3. Worm body clipped cleanly beneath the crater front lip (zero bleed!)
  INTRO_BODY_OPTS.sensoryPulse = (act == 3) and ((p >= 0.64) and 0.95 or 0.65) or ((act == 2) and 0.45 or 0.15)
  INTRO_CTX.jawOpen = jawOpen
  INTRO_CTX.fc = fCount
  INTRO_CTX.faceSign = faceSign

  if useClip and craterOpen > 0.02 then
    local cOp = clamp01(craterOpen)
    BODY_PARTS.prepareCraterSlot(CRATER_SLOT, ex, crY, 78 * (0.45 + 0.55 * cOp), 31 * (0.45 + 0.55 * cOp), crY + 215)
    vg.clip(introCraterMaskCb, renderIntroWormCb)
  else
    renderIntroWormCb()
  end

  -- 4. Crater front berm & flying sandstone chunks layered OVER clip seam
  if craterOpen > 0.02 then
    BODY_PARTS.drawCraterFront(ex, crY, 78, 31, craterOpen, 0.0, fCount)
  end

  -- 5. Act 2 vertical eruption boulders
  if act == 2 then
    drawBreachBoulders(ex, crY, seg(p, 0.25, 0.55))
  end

  -- 6. Act 3 seismic roar rings + wind-sand streaks blasting from open circular maw
  if act == 3 and p >= 0.64 then
    local head = INTRO_SEGS[1]
    drawRoarShockwavesAndDust(head.sx, head.sy, head.angle, ex, crY, seg(p, 0.64, 0.84), faceSign, detail)
  end
end

return M
