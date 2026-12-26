-- Boss 5: Apófis, o Devorador das Dunas — 16-Segment Procedural Gothic-Ink 2.5D Renderer
-- Zero-GC renderer supporting Phase 1 (Leviatã Couraçado), Ecdise (50% carapace shatter morph),
-- Phase 2 (Apófis, a Serpente do Caos — cobra hood, 6 eyes, 4 hooked jaws + 2 chelicerae, chitin legs,
-- curved sickle dorsal spines, pulsing acid-gold vertebrae, bifid stinger tail), parabolic leap with
-- dual simultaneous stencil sand craters (vg.clip), ~70px seismic burrow crest & cascade death.

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")
local graphicsQuality = require("src.core.graphicsQuality")
local worldPipeline = require("src.render.worldPipeline")
local mats = require("src.render.bosses.apophisMaterials")
local apophisIntro = require("src.render.bosses.apophisIntro")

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
local HOOD_MULT = mats.HOOD_WIDTH_MULT
local LANCE_DEFS = mats.LANCE_DEFS
local ECDISE_SHARDS = mats.ECDISE_SHARDS
local CRATER_CHUNKS = mats.CRATER_CHUNKS
local CREST_DEBRIS = mats.CREST_DEBRIS
local LIP_JITTER = mats.CRATER_LIP_JITTER

local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSTAG = mats.PALS.stagger
local PSAND = mats.PALS.sand
local GRADS = mats.GRADS
local COLS = mats.COLS

local POLY_QUAD  = mats.POLY.QUAD
local POLY_PENT  = mats.POLY.PENT
local POLY_HEX   = mats.POLY.HEX
local POLY_TRI   = mats.POLY.TRI
local POLY_SHARD = mats.POLY.SHARD
local TMP_C      = mats.POLY.TMP_C

local SCRATCH = mats.SCRATCH
local HOOD_LX, HOOD_LY = SCRATCH.hoodLX, SCRATCH.hoodLY
local HOOD_RX, HOOD_RY = SCRATCH.hoodRX, SCRATCH.hoodRY
local HOOD_BLX, HOOD_BLY = SCRATCH.hoodBLX, SCRATCH.hoodBLY
local HOOD_BRX, HOOD_BRY = SCRATCH.hoodBRX, SCRATCH.hoodBRY
local CRATER_SLOTS = SCRATCH.craters

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local lerpColor = mats.lerpColor
local setLin = mats.setLin
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local drawBeveledPlate = mats.drawBeveledPlate
local drawAcidVeinStroke = mats.drawAcidVeinStroke

-- ============================================================================
-- 1. Arc-Length Cohesive 16-Segment Chain Generator
-- ============================================================================
local function recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    local s = segs[i]
    s.sx = s.x
    s.sy = s.y - (s.z or 0)
  end
  for i = 1, SEG_COUNT do
    local s = segs[i]
    local dx, dy
    if i == 1 then
      dx = s.sx - segs[2].sx
      dy = s.sy - segs[2].sy
    elseif i == SEG_COUNT then
      dx = segs[SEG_COUNT - 1].sx - s.sx
      dy = segs[SEG_COUNT - 1].sy - s.sy
    else
      dx = segs[i - 1].sx - segs[i + 1].sx
      dy = segs[i - 1].sy - segs[i + 1].sy
    end
    local len = sqrt(dx * dx + dy * dy)
    if len > 1e-4 then
      s.tx, s.ty = dx / len, dy / len
    else
      s.tx, s.ty = cos(s.angle or 0), sin(s.angle or 0)
    end
    s.nx, s.ny = -s.ty, s.tx

    if i < SEG_COUNT then
      local n = segs[i + 1]
      local ddx, ddy = s.sx - n.sx, s.sy - n.sy
      s.segDist = sqrt(ddx * ddx + ddy * ddy)
    else
      s.segDist = segs[i - 1].segDist
    end
  end
end

function M.buildPoseChain(outSegs, poseKind, opts)
  local segs = outSegs or SCRATCH.segs
  local cx = (opts and opts.x) or 0
  local cy = (opts and opts.y) or 0
  local facing = (opts and opts.facing) or 1
  local phase = (opts and opts.phase) or 0
  local scale = (opts and opts.scale) or 1.0

  if poseKind == "breach_upright" then
    -- Dramatic cobra-reared 3/4 vertical emergence from a single sand crater
    local crY = cy + 68 * scale
    for i = 1, SEG_COUNT do
      local s = segs[i]
      local u = (i - 1) / (SEG_COUNT - 1)
      local lx = sin(u * 3.0 + 0.5) * 32 * facing * (1 - u * 0.35) + (1 - u) * 18 * facing
      local baseY = crY - 12 + u * 22
      local zVal
      if u <= 0.68 then
        local v = u / 0.68
        zVal = lerp(128, 12, v * 0.85 + v * v * 0.15)
      else
        local v = (u - 0.68) / 0.32
        zVal = lerp(12, -72, v)
      end
      s.x = cx + lx * scale
      s.y = baseY * scale
      s.z = zVal * scale
      s.radius = SEG_RADII[i] * scale
      s.spacing = (SEG_SPACINGS[i] or 16) * scale
      s.submerged = (u > 0.80)
    end
  elseif poseKind == "dune_leap" then
    -- Solid parabolic breach-and-dive spanning Crater A (left) to Crater B (right), zMax = 140px
    -- Positioned so tail rises through Crater A lip and closed drill-cone head dives nose-first into Crater B!
    local xA = cx - ((opts and opts.spanHalf) or 164) * scale
    local xB = cx + ((opts and opts.spanHalf) or 164) * scale
    local yGround = cy + 68 * scale
    local zMax = ((opts and opts.zMax) or 140) * scale
    for i = 1, SEG_COUNT do
      local s = segs[i]
      local u = 1.0 - (i - 1) / (SEG_COUNT - 1) -- 0 = tail at A, 1 = head diving at B
      local p = lerp(-0.02, 0.94, u)
      local xVal = lerp(xA, xB, p)
      local yVal = yGround + sin(p * PI) * (-6 * scale)
      local zVal = (1.0 - (2 * p - 1) * (2 * p - 1)) * zMax
      s.x = xVal
      s.y = yVal
      s.z = zVal
      s.radius = SEG_RADII[i] * scale
      s.spacing = (SEG_SPACINGS[i] or 16) * scale
      s.submerged = (zVal < -10 * scale)
    end
  elseif poseKind == "subterranean_crest" then
    local x0 = cx - 95 * scale
    local x1 = cx + 65 * scale
    for i = 1, SEG_COUNT do
      local s = segs[i]
      local u = 1 - (i - 1) / (SEG_COUNT - 1)
      s.x = lerp(x0, x1, u)
      s.y = cy + sin(u * 4.2 + phase) * 26 * scale
      s.z = -18 * scale
      s.radius = SEG_RADII[i] * scale
      s.spacing = (SEG_SPACINGS[i] or 16) * scale
      s.submerged = true
    end
  elseif poseKind == "stagger_coil" then
    for i = 1, SEG_COUNT do
      local s = segs[i]
      local u = (i - 1) / (SEG_COUNT - 1)
      local xVal = (112 - u * 238) * facing
      local yVal = sin(u * PI * 2.0 + 0.3) * 34 + u * 16
      local zVal = (i == 1) and 8 or ((i <= 3) and lerp(7, 2, (i - 1) / 2) or 0)
      s.x = cx + xVal * scale
      s.y = cy + yVal * scale
      s.z = zVal * scale
      s.radius = SEG_RADII[i] * scale
      s.spacing = (SEG_SPACINGS[i] or 16) * scale
      s.submerged = false
    end
  else
    -- Cohesive muscular S-coil: tight spacing so all 16 segments lock together as ONE colossal serpent!
    for i = 1, SEG_COUNT do
      local s = segs[i]
      local u = (i - 1) / (SEG_COUNT - 1)
      local lx = lerp(112, -138, u) + sin(u * PI * 2.0) * 16
      local ly = -sin(u * PI * 1.95 + 0.65) * 46 + lerp(-18, 22, u) + sin(phase + u * 3.4) * 2.5
      local lz = 0
      if i <= 6 then
        local hu = 1 - (i - 1) / 6
        lz = hu * hu * 32
      elseif i >= 14 then
        lz = (i - 13) * 3.5
      end
      s.x = cx + lx * facing * scale
      s.y = cy + ly * scale
      s.z = lz * scale
      s.radius = SEG_RADII[i] * scale
      s.spacing = (SEG_SPACINGS[i] or 16) * scale
      s.submerged = false
    end
  end

  recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    local s = segs[i]
    s.angle = atan2(s.ty, s.tx)
  end
  return segs
end

-- ============================================================================
-- 2. Organic Sand Craters (Back Pit, Convex Stencil Mask & Front Berm)
-- ============================================================================
local function prepareCraterSlot(slot, cx, cy, rx, ry, pocketBot)
  slot.x = cx
  slot.y = cy
  slot.rx = rx
  slot.ry = ry
  slot.pocketBot = pocketBot or (cy + ry + 185)
  local lx, ly = slot.lipX, slot.lipY
  for k = 1, 10 do
    local u = (k - 1) / 9
    local ang = lerp(PI, 0, u)
    lx[k] = cx + cos(ang) * rx
    ly[k] = cy + sin(ang) * ry + (LIP_JITTER[k] or 0) * ry
  end
  return slot
end

local function makeCraterClipMaskFn(slot)
  return function()
    local xL = slot.x - slot.rx
    local xR = slot.x + slot.rx
    local botY = slot.pocketBot
    local topBox = slot.y - 460
    local padL = slot.x - 1200
    local padR = slot.x + 1200
    local padB = botY + 420
    local lx, ly = slot.lipX, slot.lipY

    vg.beginPath()
    vg.moveTo(padL, topBox); vg.lineTo(xL, topBox); vg.lineTo(xL, padB); vg.lineTo(padL, padB); vg.closePath()
    vg.moveTo(xR, topBox); vg.lineTo(padR, topBox); vg.lineTo(padR, padB); vg.lineTo(xR, padB); vg.closePath()
    vg.moveTo(xL, botY); vg.lineTo(xR, botY); vg.lineTo(xR, padB); vg.lineTo(xL, padB); vg.closePath()
    for k = 1, 9 do
      vg.moveTo(lx[k], topBox)
      vg.lineTo(lx[k + 1], topBox)
      vg.lineTo(lx[k + 1], ly[k + 1])
      vg.lineTo(lx[k], ly[k])
      vg.closePath()
    end
  end
end

local function drawCraterRockSlab(cx, cy, w, h, rot, isBack)
  vg.push()
  vg.translate(cx, cy)
  vg.rotate(rot)
  local hw, hh = w * 0.5, h * 0.5
  POLY_PENT[1], POLY_PENT[2] = -hw, hh * 0.85
  POLY_PENT[3], POLY_PENT[4] = -hw * 0.82, -hh * 0.55
  POLY_PENT[5], POLY_PENT[6] = -hw * 0.08, -hh * 1.10
  POLY_PENT[7], POLY_PENT[8] = hw * 0.88, -hh * 0.25
  POLY_PENT[9], POLY_PENT[10] = hw, hh * 0.78
  POLY_TRI[1], POLY_TRI[2] = -hw * 0.08, -hh * 1.10
  POLY_TRI[3], POLY_TRI[4] = hw * 0.88, -hh * 0.25
  POLY_TRI[5], POLY_TRI[6] = hw, hh * 0.78
  drawBeveledPlate(
    POLY_PENT, 10,
    isBack and PSAND.lipShade or PSAND.lipMid,
    POLY_TRI, 6, PSAND.lipDark, 0.55,
    P1.ink, 1.5,
    PSAND.lipLit, 3, 5
  )
  vg.pop()
end

function M.drawCraterBack(cx, cy, rx, ry, open, morph, fc)
  local op = clamp01(open or 1.0)
  if op <= 0.02 then return end
  local exRx = rx * (0.45 + 0.55 * op)
  local exRy = ry * (0.45 + 0.55 * op)

  vg.push()
  vg.mulAlpha(min(1, op * 1.15))

  -- 1. Wide displaced sand apron
  vg.setFillGradient(setRad(GRADS.craterApron, cx, cy, exRy * 0.55, cx, cy, exRx * 1.72))
  vg.fillEllipse(cx, cy + 4, exRx * 1.72, exRy * 1.92, 0, 24)
  vg.setFillGradient(nil)

  -- 2. Radial tension cracks tearing through surrounding sand
  vg.setStrokeColor(PSAND.crack, 0.76)
  vg.setLineWidth(1.9)
  vg.beginPath()
  for i = 0, 7 do
    local a = (i / 8) * TAU + 0.24
    local ca, sa = cos(a), sin(a)
    local r0 = exRx * 0.96
    local r1 = exRx * (1.30 + (i % 3) * 0.16)
    local mid = (r0 + r1) * 0.52
    local j = ((i % 2 == 0) and 1 or -1) * 0.15
    vg.moveTo(cx + ca * r0, cy + sa * exRy * 0.98)
    vg.lineTo(cx + cos(a + j) * mid, cy + sin(a + j) * exRy * 1.25)
    vg.lineTo(cx + ca * r1, cy + sa * exRy * 1.50)
  end
  vg.stroke()

  -- 3. Continuous organic raised rear sand berm
  for k = 1, 9 do
    local u0 = (k - 1) / 9
    local u1 = k / 9
    local a0 = lerp(PI, TAU, u0)
    local a1 = lerp(PI, TAU, u1)
    local w0 = (9 + sin(u0 * PI) * 8) * op
    local w1 = (9 + sin(u1 * PI) * 8) * op
    local ix0, iy0 = cx + cos(a0) * exRx, cy + sin(a0) * exRy
    local ix1, iy1 = cx + cos(a1) * exRx, cy + sin(a1) * exRy
    local ox0, oy0 = cx + cos(a0) * (exRx + w0 * 1.2), cy + sin(a0) * (exRy + w0 * 0.7) - 3
    local ox1, oy1 = cx + cos(a1) * (exRx + w1 * 1.2), cy + sin(a1) * (exRy + w1 * 0.7) - 3
    POLY_QUAD[1], POLY_QUAD[2] = ix0, iy0
    POLY_QUAD[3], POLY_QUAD[4] = ox0, oy0
    POLY_QUAD[5], POLY_QUAD[6] = ox1, oy1
    POLY_QUAD[7], POLY_QUAD[8] = ix1, iy1
    vg.setFillColor((k <= 5) and PSAND.lipMid or PSAND.lipShade)
    tracePolyN(POLY_QUAD, 8); vg.fill()
    vg.setStrokeColor(PSAND.lipLit, (k <= 6) and 0.85 or 0.45)
    vg.setLineWidth(1.8)
    vg.beginPath(); vg.moveTo(ox0, oy0); vg.lineTo(ox1, oy1); vg.stroke()
  end

  -- 4. Deep abyssal pit interior + subtle sedimentary wall strata
  vg.setFillGradient(setRad(GRADS.craterPit, cx, cy + exRy * 0.14, exRy * 0.10, cx, cy, exRx * 1.02))
  vg.fillEllipse(cx, cy, exRx * 1.01, exRy * 0.98, 0, 24)
  vg.setFillGradient(nil)
  vg.setStrokeColor(PSAND.pitWall, 0.55); vg.setLineWidth(1.3)
  vg.beginPath()
  vg.ellipse(cx, cy - 3, exRx * 0.88, exRy * 0.76, 0, PI * 1.12, PI * 1.88, false, 14)
  vg.stroke()

  -- Faint acid-gold glow creeping from pit during Ecdise / Phase 2
  local m = clamp01(morph or 0)
  if m > 0.15 then
    vg.push()
    vg.mulAlpha((0.18 + 0.16 * sin(fc * 0.14)) * m)
    vg.setFillGradient(setRad(GRADS.acidCore, cx, cy + exRy * 0.2, 2, cx, cy + exRy * 0.2, exRx * 0.65))
    vg.fillEllipse(cx, cy + exRy * 0.2, exRx * 0.65, exRy * 0.52, 0, 16)
    vg.setFillGradient(nil)
    vg.pop()
  end

  for i = 1, #CRATER_CHUNKS do
    local ck = CRATER_CHUNKS[i]
    if ck.back then
      drawCraterRockSlab(cx + cos(ck.a) * exRx * ck.rm, cy + sin(ck.a) * exRy * ck.rm, ck.w, ck.h, ck.r, true)
    end
  end

  vg.pop()
end

function M.drawCraterFront(cx, cy, rx, ry, open, morph, fc)
  local op = clamp01(open or 1.0)
  if op <= 0.02 then return end
  local exRx = rx * (0.45 + 0.55 * op)
  local exRy = ry * (0.45 + 0.55 * op)

  vg.push()
  vg.mulAlpha(min(1, op * 1.15))

  -- Soft spilled contact shadow in front of raised lip
  vg.setFillColor(PSAND.lipDark, 0.44)
  vg.beginPath()
  vg.ellipse(cx + 5, cy + 13, exRx * 1.24, exRy * 1.18, 0, 0.08, PI - 0.08, false, 20)
  vg.closePath()
  vg.fill()

  -- Front sculpted sand berm (covers stencil seam smoothly!)
  local lx, ly = mats.POLY.LIP_X, mats.POLY.LIP_Y
  for k = 1, 10 do
    local u = (k - 1) / 9
    local ang = lerp(PI, 0, u)
    lx[k] = cx + cos(ang) * exRx
    ly[k] = cy + sin(ang) * exRy + (LIP_JITTER[k] or 0) * exRy
  end
  for k = 1, 9 do
    local u0 = (k - 1) / 9
    local u1 = k / 9
    local a0 = lerp(PI, 0, u0)
    local a1 = lerp(PI, 0, u1)
    local thick0 = (10 + sin(u0 * PI) * 10) * op
    local thick1 = (10 + sin(u1 * PI) * 10) * op
    local ox0 = cx + cos(a0) * (exRx * 1.18)
    local oy0 = ly[k] + thick0
    local ox1 = cx + cos(a1) * (exRx * 1.18)
    local oy1 = ly[k + 1] + thick1

    POLY_QUAD[1], POLY_QUAD[2] = lx[k], ly[k] - 1.5
    POLY_QUAD[3], POLY_QUAD[4] = lx[k + 1], ly[k + 1] - 1.5
    POLY_QUAD[5], POLY_QUAD[6] = ox1, oy1
    POLY_QUAD[7], POLY_QUAD[8] = ox0, oy0
    vg.setFillColor((k <= 5) and PSAND.lipMid or PSAND.lipShade)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- Crisp sunlit crest edge
    vg.setStrokeColor(PSAND.lipLit, (k <= 6) and 0.94 or 0.56)
    vg.setLineWidth(2.4)
    vg.beginPath(); vg.moveTo(lx[k], ly[k] - 0.2); vg.lineTo(lx[k + 1], ly[k + 1] - 0.2); vg.stroke()
    -- Deep inner pit rim
    vg.setStrokeColor(P1.ink, 0.94)
    vg.setLineWidth(2.0)
    vg.beginPath(); vg.moveTo(lx[k], ly[k] - 2.0); vg.lineTo(lx[k + 1], ly[k + 1] - 2.0); vg.stroke()
    -- Soft dark ground toe
    vg.setStrokeColor(PSAND.crack, 0.65)
    vg.setLineWidth(1.3)
    vg.beginPath(); vg.moveTo(ox0, oy0); vg.lineTo(ox1, oy1); vg.stroke()
  end

  -- Clustered asymmetric sandstone rock slabs
  for i = 1, #CRATER_CHUNKS do
    local ck = CRATER_CHUNKS[i]
    if not ck.back then
      drawCraterRockSlab(cx + cos(ck.a) * exRx * ck.rm, cy + sin(ck.a) * exRy * ck.rm + 3, ck.w, ck.h, ck.r, false)
    end
  end

  -- Spraying sand grains / acid sparks around erupting mouth
  local m = clamp01(morph or 0)
  for i = 1, #CREST_DEBRIS do
    local d = CREST_DEBRIS[i]
    local age = ((fc * d.rate + d.phase) % 1)
    local px = cx + (d.x / 30) * exRx * 0.92 + d.drift * age
    local py = cy + exRy * 0.3 - sin(age * PI) * (d.h * 1.12)
    local sz = d.sz * (1.15 - age * 0.55)
    if m > 0.25 and i % 3 == 0 then
      vg.setFillColor(P2.acidBright, (1 - age) * 0.85)
    else
      vg.setFillColor(d.dark and PSAND.lipShade or PSAND.dustLit, (1 - age * 0.72) * 0.92)
    end
    vg.fillCircle(px, py, max(1.0, sz), 6)
  end

  vg.pop()
end

-- ============================================================================
-- 3. Seismic Subterranean Burrow Crest (~70px wide)
-- ============================================================================
function M.drawSubterraneanCrest(cx, cy, angle, morph, fc, trailPts, trailCount)
  local m = clamp01(morph or 0)
  local sa = sin(angle or 0)
  local nx = -sa

  if trailPts and trailCount and trailCount >= 2 then
    for i = 2, trailCount do
      local p0, p1 = trailPts[i - 1], trailPts[i]
      local u = i / trailCount
      local halfW = (p1.r or 34) * (0.58 + 0.42 * u)
      local dx, dy = p1.x - p0.x, p1.y - p0.y
      local dlen = sqrt(dx * dx + dy * dy)
      if dlen > 1 then
        local tnx, tny = -dy / dlen, dx / dlen
        vg.setFillColor(PSAND.lipDark, 0.38 * u)
        POLY_QUAD[1], POLY_QUAD[2] = p0.x + tnx * (halfW * 1.14), p0.y + tny * (halfW * 1.14)
        POLY_QUAD[3], POLY_QUAD[4] = p1.x + tnx * (halfW * 1.14), p1.y + tny * (halfW * 1.14)
        POLY_QUAD[5], POLY_QUAD[6] = p1.x - tnx * (halfW * 1.14), p1.y - tny * (halfW * 1.14)
        POLY_QUAD[7], POLY_QUAD[8] = p0.x - tnx * (halfW * 1.14), p0.y - tny * (halfW * 1.14)
        tracePolyN(POLY_QUAD, 8); vg.fill()

        vg.setStrokeColor(PSAND.lipLit, 0.78 * u); vg.setLineWidth(5.0)
        vg.beginPath()
        vg.moveTo(p0.x + tnx * (halfW * 0.76), p0.y + tny * (halfW * 0.76))
        vg.lineTo(p1.x + tnx * (halfW * 0.76), p1.y + tny * (halfW * 0.76))
        vg.stroke()

        vg.setStrokeColor(PSAND.lipShade, 0.85 * u); vg.setLineWidth(5.6)
        vg.beginPath()
        vg.moveTo(p0.x - tnx * (halfW * 0.76), p0.y - tny * (halfW * 0.76))
        vg.lineTo(p1.x - tnx * (halfW * 0.76), p1.y - tny * (halfW * 0.76))
        vg.stroke()

        vg.setStrokeColor(PSAND.crack, 0.86 * u); vg.setLineWidth(3.8 + u * 1.8)
        vg.beginPath(); vg.moveTo(p0.x, p0.y); vg.lineTo(p1.x, p1.y); vg.stroke()
        if m > 0.2 then
          vg.setStrokeColor(PSAND.crestAcid, 0.58 * m * u); vg.setLineWidth(1.6); vg.stroke()
        end
      end
    end
  end

  local shakeX = sin(fc * 1.9) * 2.0
  local shakeY = cos(fc * 2.3) * 1.2
  local mx, my = cx + shakeX, cy + shakeY
  local rip = (fc * 0.055) % 1
  vg.setStrokeColor(PSAND.dustLit, (1 - rip) * 0.52); vg.setLineWidth(1.9)
  vg.strokeEllipse(cx, cy + 2, 36 + rip * 26, 19 + rip * 15, (angle or 0) * 0.25, 22)

  vg.setFillGradient(setRad(GRADS.crestShadow, cx + 6, cy + 10, 6, cx + 6, cy + 10, 50))
  vg.fillEllipse(cx + 6, cy + 10, 50, 24, (angle or 0) * 0.15, 20)
  vg.setFillGradient(nil)

  vg.push()
  vg.translate(mx, my)
  vg.rotate((angle or 0) * 0.18)

  vg.setFillGradient(setLin(GRADS.crestRidge, 0, -24, 0, 22))
  vg.beginPath()
  vg.moveTo(-36, 7); vg.lineTo(-26, -15); vg.lineTo(-4, -23); vg.lineTo(22, -16)
  vg.lineTo(37, 4); vg.lineTo(27, 19); vg.lineTo(-10, 21); vg.lineTo(-31, 15)
  vg.closePath(); vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(P1.ink, 0.92); vg.setLineWidth(2.1); vg.stroke()

  vg.setStrokeColor(PSAND.lipLit, 0.90); vg.setLineWidth(2.0)
  vg.beginPath(); vg.moveTo(-29, 0); vg.lineTo(-21, -13); vg.lineTo(-4, -20); vg.lineTo(18, -14); vg.stroke()

  vg.setStrokeColor(PSAND.crack, 0.95); vg.setLineWidth(2.3)
  vg.beginPath()
  vg.moveTo(-23, -4); vg.lineTo(0, -10); vg.lineTo(23, -2)
  vg.moveTo(0, -10); vg.lineTo(-9, 11)
  vg.moveTo(2, -9); vg.lineTo(13, 10)
  vg.moveTo(-4, -20); vg.lineTo(0, -10)
  vg.stroke()
  if m > 0.2 then drawAcidVeinStroke(1.5, m * 0.72, true) end

  for k = -1, 1 do
    local px = k * 14
    local py = -12 + abs(k) * 3
    if m < 0.5 then
      POLY_TRI[1], POLY_TRI[2] = px - 6, py + 2
      POLY_TRI[3], POLY_TRI[4] = px, py - 9 + abs(k) * 2
      POLY_TRI[5], POLY_TRI[6] = px + 6, py + 2
      vg.setFillColor(P1.mid); tracePolyN(POLY_TRI, 6); vg.fill()
      vg.setStrokeColor(P1.ink); vg.setLineWidth(1.5); vg.stroke()
    else
      POLY_TRI[1], POLY_TRI[2] = px - 4, py + 2
      POLY_TRI[3], POLY_TRI[4] = px + 2, py - 12 + abs(k) * 2
      POLY_TRI[5], POLY_TRI[6] = px + 5, py + 2
      vg.setFillColor(P2.boneLit); tracePolyN(POLY_TRI, 6); vg.fill()
      vg.setStrokeColor(P2.ink); vg.setLineWidth(1.4); vg.stroke()
    end
  end
  vg.pop()

  for i = 1, #CREST_DEBRIS do
    local d = CREST_DEBRIS[i]
    local age = ((fc * d.rate + d.phase) % 1)
    vg.setFillColor(d.dark and PSAND.lipShade or PSAND.dustLit, (1 - age * 0.72) * 0.92)
    vg.fillCircle(mx + d.x + nx * 3 + d.drift * age, my - 6 - sin(age * PI) * d.h, max(1.0, d.sz * (1.1 - age * 0.45)), 6)
  end
end

-- ============================================================================
-- 4. Dynamic Ground Shadows (Separated cleanly by segment height z!)
-- ============================================================================
function M.drawGroundShadows(segs, morph, showSubmerged)
  local shR, shG, shB, shA = PSAND.shadowRgb[1], PSAND.shadowRgb[2], PSAND.shadowRgb[3], PSAND.shadowRgb[4]
  local m = clamp01(morph or 0)
  for i = 1, SEG_COUNT do
    local s = segs[i]
    local z = s.z or 0
    if showSubmerged or (not s.submerged and z >= -8) then
      local elev = max(0, z)
      local heightFade = max(0.28, 1.0 - elev / 220)
      local sc = max(0.62, 1.0 - elev / 340)
      local r = (s.radius or 24) * sc
      if m > 0.2 and i >= 2 and i <= 5 then
        r = r * lerp(1.0, HOOD_MULT[i] or 1.0, m * 0.60)
      end
      vg.setFillColor(shR, shG, shB, shA * heightFade)
      vg.fillEllipse(s.x + elev * 0.56 + 6, s.y + elev * 0.24 + (s.radius or 24) * 0.28, r * 1.24, r * 0.56, (s.angle or 0) * 0.12, 14)
    end
  end
end

-- ============================================================================
-- 5. Continuous Muscular/Chitin Connector Sleeve (Eliminates ALL gaps!)
-- ============================================================================
local function getAltPersp(s)
  local z = (s and s.z) or 0
  return (z > 0) and (1.0 + z * 0.0018) or 1.0
end

local function getSegDeath(dp, i)
  if dp <= 0.38 then return 0 end
  local cP = clamp01((dp - 0.38) / 0.43)
  local segStart = ((i - 1) / SEG_COUNT) * 0.78
  return clamp01((cP - segStart) / 0.22)
end

local DEFAULT_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0, eyeLookX = 0.35, eyeLookY = 0.0 }
local DRAW_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0, eyeLookX = 0.35, eyeLookY = 0.0 }

local function drawContinuousBodyCore(segs, m, hitFlash, deathProg)
  local dp = clamp01(deathProg or 0)
  local ink = hitFlash and "#ffffff" or ((m > 0.5) and P2.ink or P1.ink)
  local col = lerpColor(TMP_C, COLS.p1Flesh, COLS.p2Flesh, m)

  for i = SEG_COUNT, 2, -1 do
    local segDeath = getSegDeath(dp, i)
    if segDeath < 0.90 then
      local a = segs[i]
      local b = segs[i - 1]
      local ra = a.radius * lerp(0.86, 0.72, m) * getAltPersp(a)
      local rb = b.radius * lerp(0.86, 0.72, m) * getAltPersp(b)
      local dx, dy = b.sx - a.sx, b.sy - a.sy
      local dlen = sqrt(dx * dx + dy * dy)
      if dlen > 0.5 then
        local px, py = -dy / dlen, dx / dlen
        POLY_QUAD[1], POLY_QUAD[2] = a.sx + px * ra, a.sy + py * ra
        POLY_QUAD[3], POLY_QUAD[4] = b.sx + px * rb, b.sy + py * rb
        POLY_QUAD[5], POLY_QUAD[6] = b.sx - px * rb, b.sy - py * rb
        POLY_QUAD[7], POLY_QUAD[8] = a.sx - px * ra, a.sy - py * ra
        if hitFlash then
          vg.setFillColor("#ffffff")
        else
          vg.setFillColor(col[1], col[2], col[3], 1.0 - segDeath)
        end
        tracePolyN(POLY_QUAD, 8); vg.fill()
        vg.setStrokeColor(ink, 1.0 - segDeath); vg.setLineWidth(2.0)
        vg.beginPath()
        vg.moveTo(POLY_QUAD[1], POLY_QUAD[2]); vg.lineTo(POLY_QUAD[3], POLY_QUAD[4])
        vg.moveTo(POLY_QUAD[7], POLY_QUAD[8]); vg.lineTo(POLY_QUAD[5], POLY_QUAD[6])
        vg.stroke()

        -- Ecdysis acid-gold fire pulsing right through the cracked under-spine
        if m > 0.08 and m < 0.92 and not hitFlash then
          local eGlow = sin(((m - 0.08) / 0.84) * PI)
          vg.setStrokeColor(P2.acidBright, eGlow * 0.88)
          vg.setLineWidth(max(2.0, min(ra, rb) * 0.34))
          vg.beginPath(); vg.moveTo(a.sx, a.sy); vg.lineTo(b.sx, b.sy); vg.stroke()
          vg.setStrokeColor(P2.acidCore, eGlow * 0.82)
          vg.setLineWidth(max(1.0, min(ra, rb) * 0.14)); vg.stroke()
        end
      end
    end
  end
end

-- ============================================================================
-- 6. Phase 2 Chitinous Articulated Legs (segs 3..11)
-- ============================================================================
local function drawChitinLegPair(s, i, m, fc, hitFlash)
  if m <= 0.08 or i < 3 or i > 11 then return end
  local ext = smoothstep((m - 0.08) / 0.82)
  local persp = getAltPersp(s)
  local r = s.radius * persp
  local cycle = sin(fc * 0.16 + i * 0.92) * 0.24
  local ink = hitFlash and "#ffffff" or P2.ink
  local thighCol = hitFlash and "#ffffff" or P2.bodyLit
  local shinCol = hitFlash and "#ffffff" or P2.boneMid
  local clawCol = hitFlash and "#ffffff" or P2.boneLit

  for side = -1, 1, 2 do
    local baseX = s.sx + s.nx * (r * 0.62 * side)
    local baseY = s.sy + s.ny * (r * 0.62 * side)
    local legAng = atan2(s.ny * side, s.nx * side) - side * 0.28 + cycle * side
    local ca, sa = cos(legAng), sin(legAng)
    local pnx, pny = -sa, ca

    local l1 = (17 * persp + r * 0.38) * ext
    local kneeX = baseX + ca * l1
    local kneeY = baseY + sa * l1 - 5 * ext * persp

    local footAng = legAng + side * (0.76 - cycle * 0.35)
    local fca, fsa = cos(footAng), sin(footAng)
    local l2 = (20 * persp + r * 0.42) * ext
    local tipX = kneeX + fca * l2
    local tipY = kneeY + fsa * l2 + 8 * ext * persp

    -- Femur (thick muscular chitin base tapering to knee)
    local w1 = 5.4 * ext * persp
    POLY_QUAD[1], POLY_QUAD[2] = baseX + pnx * w1, baseY + pny * w1
    POLY_QUAD[3], POLY_QUAD[4] = baseX - pnx * w1, baseY - pny * w1
    POLY_QUAD[5], POLY_QUAD[6] = kneeX - pnx * (w1 * 0.56), kneeY - pny * (w1 * 0.56)
    POLY_QUAD[7], POLY_QUAD[8] = kneeX + pnx * (w1 * 0.56), kneeY + pny * (w1 * 0.56)
    vg.setFillColor(thighCol); tracePolyN(POLY_QUAD, 8); vg.fill()
    vg.setStrokeColor(ink); vg.setLineWidth(1.65); vg.stroke()

    -- Tibia-claw tapered curved scythe leg
    local fnx, fny = -fsa, fca
    local w2 = 3.5 * ext * persp
    POLY_TRI[1], POLY_TRI[2] = kneeX + fnx * w2, kneeY + fny * w2
    POLY_TRI[3], POLY_TRI[4] = kneeX - fnx * w2, kneeY - fny * w2
    POLY_TRI[5], POLY_TRI[6] = tipX, tipY
    vg.setFillColor(shinCol); tracePolyN(POLY_TRI, 6); vg.fill()
    vg.setStrokeColor(ink); vg.setLineWidth(1.55); vg.stroke()

    if not hitFlash then
      vg.setStrokeColor(clawCol); vg.setLineWidth(1.25)
      vg.beginPath(); vg.moveTo((kneeX + tipX) * 0.5, (kneeY + tipY) * 0.5); vg.lineTo(tipX, tipY); vg.stroke()
      vg.setFillColor(P2.acidMid); vg.fillCircle(kneeX, kneeY, max(1.6, 2.7 * ext), 6)
      vg.setFillColor(P2.acidCore); vg.fillCircle(kneeX - 0.5, kneeY - 0.5, max(0.8, 1.1 * ext), 5)
    end
  end
end

-- ============================================================================
-- 7. Phase 2 Flared Naja Cobra Hood (segs 2..5, ~1.85x width, occult eye-spots)
-- ============================================================================
local function computeHoodAnchors(segs, m, hoodFlare)
  local ext = smoothstep((m - 0.05) / 0.85)
  local flare = hoodFlare or 1.0
  for i = 1, 6 do
    local s = segs[i]
    local persp = getAltPersp(s)
    local baseMult = HOOD_MULT[i] or 1.0
    local spread = lerp(s.radius * 0.80, s.radius * baseMult * ((i >= 2 and i <= 5) and flare or 1.0), ext) * persp
    local backShift = (i >= 2 and i <= 5) and (-10 * ext * persp * (0.85 + 0.15 * flare)) or 0
    HOOD_BLX[i] = s.sx + s.nx * (s.radius * 0.45 * persp)
    HOOD_BLY[i] = s.sy + s.ny * (s.radius * 0.45 * persp)
    HOOD_BRX[i] = s.sx - s.nx * (s.radius * 0.45 * persp)
    HOOD_BRY[i] = s.sy - s.ny * (s.radius * 0.45 * persp)
    HOOD_LX[i] = s.sx + s.nx * spread + s.tx * backShift
    HOOD_LY[i] = s.sy + s.ny * spread + s.ty * backShift
    HOOD_RX[i] = s.sx - s.nx * spread + s.tx * backShift
    HOOD_RY[i] = s.sy - s.ny * spread + s.ty * backShift
  end
end

local function drawCobraHood(segs, m, fc, hitFlash, hoodFlare)
  if m <= 0.05 then return end
  local ext = smoothstep((m - 0.05) / 0.85)
  local pulse = 0.72 + 0.28 * sin(fc * 0.14)
  computeHoodAnchors(segs, m, hoodFlare)

  vg.push()
  vg.mulAlpha(min(1, ext * 1.15))

  for side = -1, 1, 2 do
    local ox = (side == -1) and HOOD_LX or HOOD_RX
    local oy = (side == -1) and HOOD_LY or HOOD_RY
    local bx = (side == -1) and HOOD_BLX or HOOD_BRX
    local by = (side == -1) and HOOD_BLY or HOOD_BRY

    -- Scalloped dark crimson-plum membrane panels (fast flat+lit bevel = crisp + high FPS)
    for i = 1, 5 do
      POLY_QUAD[1], POLY_QUAD[2] = bx[i], by[i]
      POLY_QUAD[3], POLY_QUAD[4] = ox[i], oy[i]
      POLY_QUAD[5], POLY_QUAD[6] = ox[i + 1], oy[i + 1]
      POLY_QUAD[7], POLY_QUAD[8] = bx[i + 1], by[i + 1]
      vg.setFillColor(hitFlash and "#ffffff" or ((side == -1) and P2.memMid or P2.memDark))
      tracePolyN(POLY_QUAD, 8); vg.fill()

      -- Darker outer tattered hem wedge
      if not hitFlash then
        local mx0, my0 = lerp(bx[i], ox[i], 0.62), lerp(by[i], oy[i], 0.62)
        local mx1, my1 = lerp(bx[i + 1], ox[i + 1], 0.62), lerp(by[i + 1], oy[i + 1], 0.62)
        POLY_QUAD[1], POLY_QUAD[2] = mx0, my0
        POLY_QUAD[3], POLY_QUAD[4] = ox[i], oy[i]
        POLY_QUAD[5], POLY_QUAD[6] = ox[i + 1], oy[i + 1]
        POLY_QUAD[7], POLY_QUAD[8] = mx1, my1
        vg.setFillColor(P2.memDark, 0.72); tracePolyN(POLY_QUAD, 8); vg.fill()
      end

      vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(2.2)
      vg.beginPath(); vg.moveTo(ox[i], oy[i]); vg.lineTo(ox[i + 1], oy[i + 1]); vg.stroke()

      -- Glowing occult chevron mark running across peak hood flaps
      if not hitFlash and i >= 2 and i <= 4 then
        local vx0 = lerp(bx[i], ox[i], 0.50)
        local vy0 = lerp(by[i], oy[i], 0.50)
        local vx1 = lerp(bx[i + 1], ox[i + 1], 0.54)
        local vy1 = lerp(by[i + 1], oy[i + 1], 0.54)
        vg.beginPath(); vg.moveTo(vx0, vy0); vg.lineTo(vx1, vy1)
        drawAcidVeinStroke(2.2, ext * pulse * 0.92, i == 3)
      end
    end

    -- Bold sweeping cobra hood eye-spot ring at seg 3 flank
    if not hitFlash and ext > 0.35 then
      local p3 = getAltPersp(segs[3])
      local ex = lerp(bx[3], ox[3], 0.58)
      local ey = lerp(by[3], oy[3], 0.58)
      vg.setFillColor(P2.ink)
      vg.fillEllipse(ex, ey, 8.5 * ext * p3, 5.5 * ext * p3, segs[3].angle, 10)
      vg.setStrokeColor(P2.acidBright, ext * pulse); vg.setLineWidth(1.6)
      vg.strokeEllipse(ex, ey, 6.0 * ext * p3, 3.6 * ext * p3, segs[3].angle, 10)
      vg.setFillColor(P2.acidCore)
      vg.fillCircle(ex, ey, 1.8 * ext * p3, 6)
    end

    -- Sweeping curved bone ribs fanning across hood
    for i = 2, 5 do
      local pi = getAltPersp(segs[i])
      local rx0, ry0 = bx[i], by[i]
      local rx1, ry1 = ox[i], oy[i]
      local rdx, rdy = rx1 - rx0, ry1 - ry0
      local rlen = sqrt(rdx * rdx + rdy * rdy)
      if rlen > 2 then
        local px, py = -rdy / rlen, rdx / rlen
        local mx = (rx0 + rx1) * 0.5 + px * (2.6 * side * ext * pi)
        local my = (ry0 + ry1) * 0.5 + py * (2.6 * side * ext * pi)
        local tipX = rx1 + (rdx / rlen) * (11 * ext * pi)
        local tipY = ry1 + (rdy / rlen) * (11 * ext * pi)
        local bw = 4.6 * ext * pi

        POLY_QUAD[1], POLY_QUAD[2] = rx0 + px * bw, ry0 + py * bw
        POLY_QUAD[3], POLY_QUAD[4] = rx0 - px * bw, ry0 - py * bw
        POLY_QUAD[5], POLY_QUAD[6] = mx - px * (bw * 0.68), my - py * (bw * 0.68)
        POLY_QUAD[7], POLY_QUAD[8] = mx + px * (bw * 0.68), my + py * (bw * 0.68)
        vg.setFillColor(hitFlash and "#ffffff" or P2.boneMid); tracePolyN(POLY_QUAD, 8); vg.fill()
        vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(1.65); vg.stroke()

        POLY_TRI[1], POLY_TRI[2] = mx + px * (bw * 0.68), my + py * (bw * 0.68)
        POLY_TRI[3], POLY_TRI[4] = mx - px * (bw * 0.68), my - py * (bw * 0.68)
        POLY_TRI[5], POLY_TRI[6] = tipX, tipY
        vg.setFillColor(hitFlash and "#ffffff" or P2.boneLit); tracePolyN(POLY_TRI, 6); vg.fill()
        vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(1.55); vg.stroke()
      end
    end
  end

  vg.pop()
end

-- ============================================================================
-- 8. Body Segments: Overlapping Curved Armor Scutes | Ecdise Split | Chitin Spine
-- ============================================================================
local function drawEmbeddedLance(r, def, fc, hitFlash)
  vg.push()
  vg.translate(0, r * def.offY * def.side)
  vg.rotate(def.tilt)

  if def.hasBanner and not hitFlash then
    local wave = sin(fc * 0.12 + def.len) * 3.2
    local bTop = -def.len * 0.82
    POLY_QUAD[1], POLY_QUAD[2] = 1.5, bTop
    POLY_QUAD[3], POLY_QUAD[4] = def.bannerLen, bTop + 4 + wave
    POLY_QUAD[5], POLY_QUAD[6] = def.bannerLen * 0.72, bTop + 12 + wave * 0.8
    POLY_QUAD[7], POLY_QUAD[8] = 1.5, bTop + 11
    vg.setFillColor(P1.banner); tracePolyN(POLY_QUAD, 8); vg.fill()
    vg.setStrokeColor(P1.ink); vg.setLineWidth(1.25); vg.stroke()
    vg.setStrokeColor(P1.bannerShade); vg.setLineWidth(1.0)
    vg.beginPath(); vg.moveTo(3, bTop + 5); vg.lineTo(def.bannerLen * 0.64, bTop + 7 + wave * 0.5); vg.stroke()
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink); vg.setLineWidth(4.8)
  vg.beginPath(); vg.moveTo(0, 6); vg.lineTo(0, -def.len); vg.stroke()
  vg.setStrokeColor(hitFlash and "#ffffff" or P1.woodShaft); vg.setLineWidth(2.4)
  vg.beginPath(); vg.moveTo(0, 5); vg.lineTo(0, -def.len); vg.stroke()

  if not hitFlash then
    vg.setFillColor(P1.bronze); vg.fillRect(-3.8, -4.5, 7.6, 5.2)
    vg.setStrokeColor(P1.ink); vg.setLineWidth(1.2); vg.strokeRect(-3.8, -4.5, 7.6, 5.2)
  end

  POLY_TRI[1], POLY_TRI[2] = -3.8, -def.len + 2
  POLY_TRI[3], POLY_TRI[4] = 3.8, -def.len + 2
  POLY_TRI[5], POLY_TRI[6] = 0, -def.len - 9
  vg.setFillColor(hitFlash and "#ffffff" or P1.ironDark); tracePolyN(POLY_TRI, 6); vg.fill()
  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink); vg.setLineWidth(1.25); vg.stroke()
  if not hitFlash then
    vg.setStrokeColor(P1.ironLit); vg.setLineWidth(0.95)
    vg.beginPath(); vg.moveTo(-2, -def.len + 1); vg.lineTo(0, -def.len - 7); vg.stroke()
  end
  vg.pop()
end

local function drawBodySegment(s, i, m, fc, hitFlash, isExposed, flipY)
  local r = s.radius
  -- Scale axial width dynamically to actual distance so overlapping scutes NEVER detach!
  local hw = max(s.spacing * 0.62, (s.segDist or 18) * 0.68)
  local wave = 0.65 + 0.35 * sin(fc * 0.16 - i * 0.52)

  vg.push()
  vg.translate(s.sx, s.sy)
  vg.rotate(s.angle)
  local persp = getAltPersp(s)
  vg.scale(persp, ((flipY or 1) < 0) and -persp or persp)

  -- 1. Phase 2 sculpted chitinous scale-plate + acid-gold vertebra + sickle dorsal spine
  if m > 0.08 then
    local f2A = smoothstep((m - 0.08) / 0.78)
    vg.push()
    vg.mulAlpha(f2A)
    local bR = r * 0.86

    -- Pointed overlapping obsidian-chitin scale chevron (convex hexagon pointing forward)
    POLY_HEX[1], POLY_HEX[2] = -hw * 0.96, -bR * 0.78
    POLY_HEX[3], POLY_HEX[4] = hw * 0.25, -bR * 0.96
    POLY_HEX[5], POLY_HEX[6] = hw * 0.98, 0
    POLY_HEX[7], POLY_HEX[8] = hw * 0.25,  bR * 0.96
    POLY_HEX[9], POLY_HEX[10] = -hw * 0.96, bR * 0.78
    POLY_HEX[11], POLY_HEX[12] = -hw * 0.58, 0
    vg.setFillColor(hitFlash and "#ffffff" or P2.bodyBase)
    tracePolyN(POLY_HEX, 12); vg.fill()

    -- Upper lit chitin facet (fast two-tone 3D bevel, zero shader switch!)
    if not hitFlash then
      POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.92, -bR * 0.74
      POLY_QUAD[3], POLY_QUAD[4] = hw * 0.24, -bR * 0.92
      POLY_QUAD[5], POLY_QUAD[6] = hw * 0.86, 0
      POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.54, 0
      vg.setFillColor(P2.bodyLit); tracePolyN(POLY_QUAD, 8); vg.fill()
      -- Deep ventral shadow strip
      POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.88, bR * 0.32
      POLY_QUAD[3], POLY_QUAD[4] = hw * 0.62, bR * 0.22
      POLY_QUAD[5], POLY_QUAD[6] = hw * 0.24, bR * 0.92
      POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.92, bR * 0.74
      vg.setFillColor(P2.bodyShade); tracePolyN(POLY_QUAD, 8); vg.fill()
    end

    vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(2.1)
    tracePolyN(POLY_HEX, 12); vg.stroke()

    if not hitFlash then
      vg.setStrokeColor(P2.bodyRidge, 0.88); vg.setLineWidth(1.3)
      vg.beginPath(); vg.moveTo(-hw * 0.82, -bR * 0.66); vg.lineTo(hw * 0.22, -bR * 0.82); vg.stroke()

      -- Lateral acid-gold gill slit
      vg.beginPath()
      vg.moveTo(-hw * 0.12, -bR * 0.56); vg.lineTo(hw * 0.34, -bR * 0.44)
      vg.moveTo(-hw * 0.12,  bR * 0.56); vg.lineTo(hw * 0.34,  bR * 0.44)
      drawAcidVeinStroke(1.3, wave * (isExposed and 1.15 or 0.85), isExposed)

      -- Central pulsing vertebra / spinal rift in acid-gold (#c8f560)
      local vLen = max(6.5, hw * 0.56)
      local vWid = max(2.6, bR * 0.19)
      POLY_QUAD[1], POLY_QUAD[2] = -vLen, 0
      POLY_QUAD[3], POLY_QUAD[4] = 0, -vWid
      POLY_QUAD[5], POLY_QUAD[6] = vLen, 0
      POLY_QUAD[7], POLY_QUAD[8] = 0, vWid
      vg.setFillColor(P2.acidBright, 0.82 * wave + 0.18); tracePolyN(POLY_QUAD, 8); vg.fill()
      vg.setFillColor(P2.acidCore, 0.90 * wave)
      vg.fillEllipse(0, 0, vLen * 0.52, vWid * 0.46, 0, 8)
    end

    -- Razor-sharp curved dorsal sickle spine (segs 2..14)
    if i >= 2 and i <= 14 then
      local spH = (19 + r * 0.56) * smoothstep((m - 0.15) / 0.85)
      -- Tapered sickle spine sweeping sharply backward (narrow base -> crisp curved tip)
      POLY_QUAD[1], POLY_QUAD[2] =  hw * 0.18, -2.5
      POLY_QUAD[3], POLY_QUAD[4] = -hw * 0.16, -spH * 0.56
      POLY_QUAD[5], POLY_QUAD[6] = -hw * 1.15, -spH
      POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.42, -2.5
      vg.setFillColor(hitFlash and "#ffffff" or P2.boneShade); tracePolyN(POLY_QUAD, 8); vg.fill()
      if not hitFlash then
        -- Bright ivory outer cutting edge along leading curve
        POLY_TRI[1], POLY_TRI[2] =  hw * 0.16, -2.5
        POLY_TRI[3], POLY_TRI[4] = -hw * 0.16, -spH * 0.56
        POLY_TRI[5], POLY_TRI[6] = -hw * 1.15, -spH
        vg.setFillColor(P2.boneLit); tracePolyN(POLY_TRI, 6); vg.fill()
        vg.setStrokeColor(P2.acidBright, 0.72 * wave); vg.setLineWidth(1.0)
        vg.beginPath(); vg.moveTo(-hw * 0.10, -3.5); vg.lineTo(-hw * 0.34, -spH * 0.34); vg.stroke()
      end
      vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(1.6)
      tracePolyN(POLY_QUAD, 8); vg.stroke()
    end

    vg.pop()
  end

  -- 2. Phase 1 overlapping cylindrical sandstone-bone armor scutes (fast 3-band flat cel-shading!)
  if m < 0.94 then
    local p1A = (m <= 0.12) and 1.0 or clamp01(1.0 - (m - 0.12) / 0.82)
    local split = (m <= 0.05) and 0.0 or smoothstep((m - 0.05) / 0.85)
    local sepY = split * (r * 0.62 + 8)
    local peelAng = split * 0.42

    vg.push()
    vg.mulAlpha(p1A)

    -- Rounded armored barrel-plate (upper & lower halves peel radially outward during Ecdise)
    for half = -1, 1, 2 do
      vg.push()
      if split > 0.01 then
        vg.translate(0, half * sepY)
        vg.rotate(half * peelAng)
      end
      local yOut = half * r * 1.00
      local yIn = (split > 0.02) and (half * 2.0) or 0
      -- Slightly domed convex trapezoid mimicking a thick interlocking sandworm scute
      POLY_PENT[1], POLY_PENT[2] = -hw * 0.98, yIn
      POLY_PENT[3], POLY_PENT[4] = -hw * 0.78, yOut * 0.90
      POLY_PENT[5], POLY_PENT[6] = hw * 0.24, yOut * 1.04
      POLY_PENT[7], POLY_PENT[8] = hw * 0.86, yOut * 0.82
      POLY_PENT[9], POLY_PENT[10] = hw * 0.96, yIn

      if hitFlash then
        vg.setFillColor("#ffffff")
        tracePolyN(POLY_PENT, 10); vg.fill()
      elseif half == -1 then
        -- Upper lit sandstone band + sunlit dorsal highlight strip
        vg.setFillColor(P1.mid); tracePolyN(POLY_PENT, 10); vg.fill()
        POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.74, yOut * 0.88
        POLY_QUAD[3], POLY_QUAD[4] = hw * 0.24, yOut * 1.02
        POLY_QUAD[5], POLY_QUAD[6] = hw * 0.74, yOut * 0.42
        POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.86, yOut * 0.36
        vg.setFillColor(P1.lit); tracePolyN(POLY_QUAD, 8); vg.fill()
      else
        -- Lower shaded sandstone band + deep ventral dark shadow
        vg.setFillColor(P1.shade); tracePolyN(POLY_PENT, 10); vg.fill()
        POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.92, yOut * 0.48
        POLY_QUAD[3], POLY_QUAD[4] = hw * 0.78, yOut * 0.50
        POLY_QUAD[5], POLY_QUAD[6] = hw * 0.24, yOut * 1.02
        POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.76, yOut * 0.88
        vg.setFillColor(P1.dark); tracePolyN(POLY_QUAD, 8); vg.fill()
      end

      -- Subtle weathered crack/seam line + armor latch rivet
      if not hitFlash then
        if half == -1 then
          vg.setStrokeColor(P1.ridge, 0.90); vg.setLineWidth(1.6)
          vg.beginPath(); vg.moveTo(-hw * 0.68, yOut * 0.78); vg.lineTo(hw * 0.24, yOut * 0.92); vg.stroke()
        end
        vg.setStrokeColor(P1.seam, 0.62); vg.setLineWidth(1.2)
        vg.beginPath(); vg.moveTo(-hw * 0.42, yOut * 0.44); vg.lineTo(hw * 0.48, yOut * 0.38); vg.stroke()
        -- Tiny bronze-dark armor rivet near leading seam
        vg.setFillColor(P1.dark, 0.85)
        vg.fillCircle(hw * 0.56, yOut * 0.62, max(1.2, r * 0.055), 5)
      end

      -- Crisp Gothic-Ink plate outline
      vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink); vg.setLineWidth(2.15)
      tracePolyN(POLY_PENT, 10); vg.stroke()

      if isExposed and not hitFlash then
        vg.setStrokeColor(PSTAG.crack, 0.90); vg.setLineWidth(1.6)
        vg.beginPath(); vg.moveTo(-hw * 0.25, yIn); vg.lineTo(hw * 0.08, yOut * 0.52); vg.lineTo(-hw * 0.12, yOut * 0.86); vg.stroke()
      end
      vg.pop()
    end

    -- Subtle overlapping dorsal armor ridge crest (low, angular, heavy — NOT P2 scythes!)
    if split < 0.60 then
      vg.push(); vg.mulAlpha(1.0 - split / 0.60)
      POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.72, -r * 0.84
      POLY_QUAD[3], POLY_QUAD[4] = hw * 0.42, -r * 0.92
      POLY_QUAD[5], POLY_QUAD[6] = hw * 0.16, -r * 1.15
      POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.58, -r * 1.12
      vg.setFillColor(hitFlash and "#ffffff" or P1.lit); tracePolyN(POLY_QUAD, 8); vg.fill()
      vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink); vg.setLineWidth(1.85); vg.stroke()
      vg.pop()
    end

    local lDef = LANCE_DEFS[i]
    if lDef and split < 0.68 then
      vg.push(); vg.mulAlpha(1.0 - split / 0.68)
      drawEmbeddedLance(r, lDef, fc, hitFlash)
      vg.pop()
    end

    vg.pop()
  end

  vg.pop()
end

-- ============================================================================
-- 9. Head: P1 Blind 4-Plate Drill/Star Maw <-> P2 Fierce Viper Skull + 6 Eyes
-- ============================================================================
local function drawPhase1Head(r, jawOpen, m, fc, hitFlash, sensoryPulse)
  local p1A = (m <= 0.12) and 1.0 or clamp01(1.0 - (m - 0.12) / 0.82)
  if p1A <= 0.02 then return end
  local split = (m <= 0.05) and 0.0 or smoothstep((m - 0.05) / 0.85)
  local op = clamp01(jawOpen or 0.0) -- 0 = tight aerodynamic drill-cone, 1 = 4-point star maw

  vg.push()
  vg.mulAlpha(p1A)

  -- Dark inner circular maw + 2 concentric rings of bone grinding teeth
  if op > 0.08 or split > 0.08 then
    local gR = r * (0.28 + 0.56 * max(op, split * 0.72))
    if hitFlash then
      vg.setFillColor("#ffffff")
    else
      vg.setFillGradient(setRad(GRADS.p1Throat, 10, 0, 2, 8, 0, gR))
    end
    vg.fillEllipse(10, 0, gR * 0.88, gR * 1.06, 0, 18)
    if not hitFlash then vg.setFillGradient(nil) end
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink); vg.setLineWidth(2.3); vg.stroke()

    if not hitFlash then
      for ring = 1, 2 do
        local cnt = (ring == 1) and 10 or 6
        local rad = gR * ((ring == 1) and 0.80 or 0.45)
        for t = 1, cnt do
          local a = (t / cnt) * TAU + ring * 0.3 + sin(fc * 0.05) * 0.02
          local tx = 10 + cos(a) * rad * 0.72
          local ty = sin(a) * rad * 0.96
          local ix = 10 + cos(a) * (rad * 0.46)
          local iy = sin(a) * (rad * 0.62)
          local px, py = -sin(a) * 3.8, cos(a) * 4.2
          POLY_TRI[1], POLY_TRI[2] = tx + px, ty + py
          POLY_TRI[3], POLY_TRI[4] = tx - px, ty - py
          POLY_TRI[5], POLY_TRI[6] = ix, iy
          vg.setFillColor((ring == 1) and P1.toothLit or P1.toothMid)
          tracePolyN(POLY_TRI, 6); vg.fill()
          vg.setStrokeColor(P1.ink); vg.setLineWidth(1.05); vg.stroke()
        end
      end
    end
  end

  -- Blind heavy sandstone cranial collar shield (NO eyes — sensory grooves only!)
  if split < 0.80 then
    POLY_HEX[1], POLY_HEX[2] = -28, -r * 0.96
    POLY_HEX[3], POLY_HEX[4] = 4, -r * 1.02
    POLY_HEX[5], POLY_HEX[6] = 16, -r * 0.74
    POLY_HEX[7], POLY_HEX[8] = 16,  r * 0.74
    POLY_HEX[9], POLY_HEX[10] = 4,  r * 1.02
    POLY_HEX[11], POLY_HEX[12] = -28, r * 0.96
    vg.setFillColor(hitFlash and "#ffffff" or P1.mid)
    tracePolyN(POLY_HEX, 12); vg.fill()
    if not hitFlash then
      POLY_QUAD[1], POLY_QUAD[2] = -26, -r * 0.92
      POLY_QUAD[3], POLY_QUAD[4] = 4, -r * 0.98
      POLY_QUAD[5], POLY_QUAD[6] = 14, -r * 0.14
      POLY_QUAD[7], POLY_QUAD[8] = -26, -r * 0.12
      vg.setFillColor(P1.lit); tracePolyN(POLY_QUAD, 8); vg.fill()
      POLY_QUAD[1], POLY_QUAD[2] = -26, r * 0.25
      POLY_QUAD[3], POLY_QUAD[4] = 14, r * 0.28
      POLY_QUAD[5], POLY_QUAD[6] = 4, r * 0.98
      POLY_QUAD[7], POLY_QUAD[8] = -26, r * 0.92
      vg.setFillColor(P1.shade); tracePolyN(POLY_QUAD, 8); vg.fill()
    end
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink); vg.setLineWidth(2.4)
    tracePolyN(POLY_HEX, 12); vg.stroke()
    if not hitFlash then
      vg.setStrokeColor(P1.ridge, 0.90); vg.setLineWidth(1.6)
      vg.beginPath(); vg.moveTo(-22, -r * 0.84); vg.lineTo(4, -r * 0.90); vg.stroke()
      vg.setStrokeColor(P1.seam, 0.82); vg.setLineWidth(1.5)
      vg.beginPath()
      vg.moveTo(-14, -r * 0.44); vg.lineTo(4, -r * 0.34)
      vg.moveTo(-16, 0); vg.lineTo(6, 0)
      vg.moveTo(-14,  r * 0.44); vg.lineTo(4,  r * 0.34)
      vg.stroke()

      -- Four symmetrical seismic sensory pores (pulse amber-ochre during windups/target lock)
      local sp = clamp01(sensoryPulse or 0)
      for pIdx = 1, 4 do
        local px = (pIdx <= 2) and 6 or -12
        local py = (pIdx <= 2) and ((pIdx == 1) and -r * 0.56 or r * 0.56) or ((pIdx == 3) and -r * 0.72 or r * 0.72)
        local pr = (pIdx <= 2) and 2.7 or 2.4
        vg.setFillColor(P1.ink)
        vg.fillCircle(px, py, pr + 0.8, 8)
        vg.setStrokeColor(P1.seam, 0.75); vg.setLineWidth(1.0)
        vg.strokeCircle(px, py, pr + 0.6, 8)
        if sp > 0.02 then
          local beat = sp * (0.65 + 0.35 * sin(fc * 0.34 + pIdx * 1.15))
          vg.setFillColor("#f0a848", 0.55 + 0.45 * beat)
          vg.fillCircle(px, py, pr * (0.42 + 0.40 * beat), 8)
          vg.setFillColor("#ffe299", 0.75 + 0.25 * beat)
          vg.fillCircle(px, py, pr * (0.20 + 0.20 * beat), 6)
          vg.setStrokeColor("#f0c068", 0.52 * beat); vg.setLineWidth(1.0)
          vg.strokeCircle(px, py, pr + 1.4 + beat * 1.6, 10)
        end
      end
    end
  end

  -- 4 Heavy Mandibular Plates: tight razor-sharp cone-drill (op=0) or wide 4-point star (op=1)
  local plates = {
    { sgn = -1, yBase = -r * 0.54, len = 52, w = 24, outer = true },
    { sgn =  1, yBase =  r * 0.54, len = 52, w = 24, outer = true },
    { sgn = -1, yBase = -r * 0.22, len = 46, w = 16, outer = false },
    { sgn =  1, yBase =  r * 0.22, len = 46, w = 16, outer = false },
  }
  for idx = 4, 1, -1 do
    local pl = plates[idx]
    local sgn = pl.sgn
    -- When closed (op=0, split=0), plates angle tightly INWARD to converge into a drill-cone apex!
    local coneAng = pl.outer and (-sgn * 0.30) or (-sgn * 0.14)
    local openAng = pl.outer and (sgn * (op * 0.72 + split * 0.56)) or (sgn * (op * 0.36 + split * 0.44))
    local finalAng = lerp(coneAng, openAng, clamp01(op + split * 0.85))
    local sep = split * 14
    local baseX = pl.outer and 8 or 12
    local baseY = pl.yBase * (1.0 - (1 - op) * 0.28) + sgn * (op * 8 + sep)

    vg.push()
    vg.translate(baseX, baseY)
    vg.rotate(finalAng)

    local ln = pl.len
    local bw = pl.w * 0.5
    POLY_PENT[1], POLY_PENT[2] = -8, -bw
    POLY_PENT[3], POLY_PENT[4] = ln * 0.56, -bw * 0.74
    POLY_PENT[5], POLY_PENT[6] = ln, 0
    POLY_PENT[7], POLY_PENT[8] = ln * 0.56, bw * 0.74
    POLY_PENT[9], POLY_PENT[10] = -8, bw
    POLY_TRI[1], POLY_TRI[2] = -8, bw * 0.12
    POLY_TRI[3], POLY_TRI[4] = ln, 0
    POLY_TRI[5], POLY_TRI[6] = -8, bw
    drawBeveledPlate(
      POLY_PENT, 10,
      hitFlash and "#ffffff" or (sgn == 1 and P1.mid or P1.lit),
      hitFlash and nil or POLY_TRI, 6, P1.shade, 0.52,
      hitFlash and "#ffffff" or P1.ink, 2.2,
      hitFlash and nil or P1.ridge, 1, 3
    )

    if not hitFlash and op > 0.20 then
      vg.setFillColor(P1.toothLit)
      POLY_TRI[1], POLY_TRI[2] = ln * 0.34, -sgn * bw * 0.65
      POLY_TRI[3], POLY_TRI[4] = ln * 0.64, -sgn * bw * 0.48
      POLY_TRI[5], POLY_TRI[6] = ln * 0.50, -sgn * (bw * 0.68 + 8.0)
      tracePolyN(POLY_TRI, 6); vg.fill()
      vg.setStrokeColor(P1.ink); vg.setLineWidth(1.1); vg.stroke()
    end

    vg.pop()
  end

  vg.pop()
end

local function drawPhase2Head(r, jawOpen, m, fc, hitFlash, eyeLookX, eyeLookY)
  if m <= 0.12 then return end
  local f2A = smoothstep((m - 0.12) / 0.78)
  local op = max(0.24, clamp01(jawOpen or 0.58))
  local pulse = 0.76 + 0.24 * sin(fc * 0.20)
  local throatX = 24 + op * 18
  local mawRx = 15 + op * 12
  local mawRy = 10 + op * 11

  vg.push()
  vg.mulAlpha(f2A)

  -- 1. Dark cavernous serpent maw nestled cleanly behind fangs + 3 spiral tooth rings
  if hitFlash then
    vg.setFillColor("#ffffff")
  else
    vg.setFillGradient(setRad(GRADS.p2Throat, throatX, 0, 2, throatX, 0, mawRx + 4))
  end
  vg.fillEllipse(throatX, 0, mawRx, mawRy, 0, 16)
  if not hitFlash then vg.setFillGradient(nil) end
  vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(2.0); vg.stroke()

  if not hitFlash and (jawOpen or 0.58) > 0.42 then
    for ring = 1, 3 do
      local cnt = (ring == 1) and 9 or ((ring == 2) and 7 or 5)
      local radScale = (ring == 1) and 0.84 or ((ring == 2) and 0.56 or 0.30)
      local tCol = (ring == 1) and P2.boneLit or ((ring == 2) and P2.boneMid or P2.acidBright)
      local tw = (ring == 1) and 2.6 or ((ring == 2) and 2.1 or 1.6)
      local twist = ring * 0.52 + fc * 0.025
      for t = 1, cnt do
        local a = (t / cnt) * TAU + twist
        local bx = throatX + cos(a) * mawRx * radScale
        local by = sin(a) * mawRy * radScale
        local ia = a + 0.24
        local ix = throatX + cos(ia) * mawRx * (radScale * 0.58)
        local iy = sin(ia) * mawRy * (radScale * 0.58)
        local px, py = -sin(a) * tw, cos(a) * tw
        POLY_TRI[1], POLY_TRI[2] = bx + px, by + py
        POLY_TRI[3], POLY_TRI[4] = bx - px, by - py
        POLY_TRI[5], POLY_TRI[6] = ix, iy
        vg.setFillColor(tCol); tracePolyN(POLY_TRI, 6); vg.fill()
        vg.setStrokeColor(P2.ink); vg.setLineWidth(1.0); vg.stroke()
      end
    end
  end

  -- 2. Two lower venomous chelicerae curving tightly inward with tiny dripping venom bead
  for side = -1, 1, 2 do
    vg.push()
    vg.translate(22, side * (8 + op * 4))
    vg.rotate(side * (0.08 + op * 0.14))
    POLY_QUAD[1], POLY_QUAD[2] = -2, -side * 3.5
    POLY_QUAD[3], POLY_QUAD[4] = 17, -side * 1.2
    POLY_QUAD[5], POLY_QUAD[6] = 25, side * 5.2
    POLY_QUAD[7], POLY_QUAD[8] = -2, side * 3.0
    vg.setFillColor(hitFlash and "#ffffff" or P2.boneMid); tracePolyN(POLY_QUAD, 8); vg.fill()
    vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(1.65); vg.stroke()
    if not hitFlash then
      vg.setFillColor(P2.acidBright); vg.fillCircle(23, side * 4.8, 2.2 * pulse, 6)
      vg.setFillColor(P2.acidCore); vg.fillCircle(22.5, side * 4.4, 0.9, 5)
    end
    vg.pop()
  end

  -- 3. Four Swept Hooked Serrated Mandibles framing the elongated viper snout
  local hooks = {
    { side = -1, outer = true,  baseX = 12, baseY = -17, ang = -0.34 - op * 0.28, len = 56, w = 11.5 },
    { side =  1, outer = true,  baseX = 12, baseY =  17, ang =  0.34 + op * 0.28, len = 56, w = 11.5 },
    { side = -1, outer = false, baseX = 20, baseY = -10, ang = -0.14 - op * 0.20, len = 42, w = 8.0 },
    { side =  1, outer = false, baseX = 20, baseY =  10, ang =  0.14 + op * 0.20, len = 42, w = 8.0 },
  }
  for idx = 4, 1, -1 do
    local hk = hooks[idx]
    local sgn = hk.side
    vg.push()
    vg.translate(hk.baseX, hk.baseY)
    vg.rotate(hk.ang)

    local ln, w = hk.len, hk.w
    POLY_QUAD[1], POLY_QUAD[2] = -6, -w * 0.56
    POLY_QUAD[3], POLY_QUAD[4] = ln * 0.60, -w * 0.42
    POLY_QUAD[5], POLY_QUAD[6] = ln * 0.56,  w * 0.46
    POLY_QUAD[7], POLY_QUAD[8] = -6, w * 0.62
    vg.setFillColor(hitFlash and "#ffffff" or (hk.outer and P2.bodyLit or P2.boneShade))
    tracePolyN(POLY_QUAD, 8); vg.fill()
    vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(1.9); vg.stroke()

    -- Razor hooked inward bone fang tip
    POLY_TRI[1], POLY_TRI[2] = ln * 0.50, -sgn * w * 0.40
    POLY_TRI[3], POLY_TRI[4] = ln * 0.62,  sgn * w * 0.46
    POLY_TRI[5], POLY_TRI[6] = ln + 2, -sgn * (w * 1.28)
    vg.setFillColor(hitFlash and "#ffffff" or P2.boneLit)
    tracePolyN(POLY_TRI, 6); vg.fill()
    vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(1.7); vg.stroke()

    if hk.outer and not hitFlash then
      for st = 1, 2 do
        local sx = ln * (0.20 + st * 0.16)
        POLY_TRI[1], POLY_TRI[2] = sx - 3, -sgn * w * 0.36
        POLY_TRI[3], POLY_TRI[4] = sx + 3, -sgn * w * 0.32
        POLY_TRI[5], POLY_TRI[6] = sx + 1, -sgn * (w * 0.36 + 7.2)
        vg.setFillColor(P2.boneLit); tracePolyN(POLY_TRI, 6); vg.fill()
        vg.setStrokeColor(P2.ink); vg.setLineWidth(1.0); vg.stroke()
      end
    end
    vg.pop()
  end

  -- 4. Swept Temporal Chaos Horns (curved dagger blades framing occipital skull)
  for side = -1, 1, 2 do
    POLY_QUAD[1], POLY_QUAD[2] = -18, side * (r * 0.48)
    POLY_QUAD[3], POLY_QUAD[4] = -58, side * (r * 1.20)
    POLY_QUAD[5], POLY_QUAD[6] = -40, side * (r * 0.58)
    POLY_QUAD[7], POLY_QUAD[8] = -6,  side * (r * 0.36)
    vg.setFillColor(hitFlash and "#ffffff" or P2.boneMid); tracePolyN(POLY_QUAD, 8); vg.fill()
    vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(1.9); vg.stroke()
    if not hitFlash then
      vg.setStrokeColor(P2.boneLit); vg.setLineWidth(1.25)
      vg.beginPath(); vg.moveTo(-18, side * r * 0.48); vg.lineTo(-55, side * r * 1.15); vg.stroke()
    end
  end

  -- 5. Elongated Diamond-Wedge Viper Skull (NOT a rectangular box!)
  POLY_HEX[1], POLY_HEX[2] = -36, -r * 0.62
  POLY_HEX[3], POLY_HEX[4] = -6,  -r * 0.96
  POLY_HEX[5], POLY_HEX[6] = 36,  -r * 0.24
  POLY_HEX[7], POLY_HEX[8] = 36,   r * 0.24
  POLY_HEX[9], POLY_HEX[10] = -6,  r * 0.96
  POLY_HEX[11], POLY_HEX[12] = -36, r * 0.62
  vg.setFillColor(hitFlash and "#ffffff" or P2.bodyBase)
  tracePolyN(POLY_HEX, 12); vg.fill()

  -- Sculpted upper & cheek armored bone plates along the diamond cranium
  if not hitFlash then
    POLY_TRI[1], POLY_TRI[2] = -34, -r * 0.58
    POLY_TRI[3], POLY_TRI[4] = -6, -r * 0.92
    POLY_TRI[5], POLY_TRI[6] = 34, 0
    vg.setFillColor(P2.bodyLit); tracePolyN(POLY_TRI, 6); vg.fill()
    POLY_TRI[1], POLY_TRI[2] = -34, r * 0.58
    POLY_TRI[3], POLY_TRI[4] = -6, r * 0.92
    POLY_TRI[5], POLY_TRI[6] = 34, 0
    vg.setFillColor(P2.bodyShade); tracePolyN(POLY_TRI, 6); vg.fill()

    -- Tapered ivory nasal bone ridge & glowing crown rune seam
    POLY_TRI[1], POLY_TRI[2] = -30, -7
    POLY_TRI[3], POLY_TRI[4] = -30,  7
    POLY_TRI[5], POLY_TRI[6] = 31,   0
    vg.setFillColor(P2.boneMid); tracePolyN(POLY_TRI, 6); vg.fill()
    vg.setStrokeColor(P2.ink); vg.setLineWidth(1.5); vg.stroke()
    vg.beginPath(); vg.moveTo(-24, 0); vg.lineTo(18, 0)
    drawAcidVeinStroke(1.8, pulse, true)
  end
  vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(2.4)
  tracePolyN(POLY_HEX, 12); vg.stroke()

  -- 6. SIX Fierce Angled Acid-Gold Eye Slits tracking hero direction!
  if not hitFlash then
    local lkX = eyeLookX or 0.35
    local lkY = eyeLookY or 0.0
    local eyePairs = {
      { x =  16, y =  11.0, rx = 5.4, ry = 2.4, ang =  0.40 }, -- anterior predatory pair
      { x =   0, y =  18.5, rx = 7.2, ry = 3.0, ang =  0.22 }, -- large main brow pair
      { x = -16, y =  21.5, rx = 5.2, ry = 2.2, ang = -0.18 }, -- outer temporal pair
    }
    for side = -1, 1, 2 do
      for pIdx = 1, 3 do
        local ep = eyePairs[pIdx]
        local eAng = ep.ang * side
        local eca, esa = cos(eAng), sin(eAng)
        local elx = lkX * eca + lkY * esa
        local ely = -lkX * esa + lkY * eca
        vg.push()
        vg.translate(ep.x, ep.y * side)
        vg.rotate(eAng)
        vg.setFillColor(P2.eyeSocket)
        vg.fillEllipse(0, 0, ep.rx + 2.2, ep.ry + 1.8, 0, 10)
        vg.setFillColor(P2.acidBright, 0.96)
        vg.fillEllipse(0, 0, ep.rx, ep.ry, 0, 10)
        vg.setFillColor(P2.acidCore)
        vg.fillEllipse(elx * ep.rx * 0.24, ely * ep.ry * 0.22, ep.rx * 0.56, ep.ry * 0.48, 0, 8)
        vg.setFillColor(P2.ink)
        vg.fillEllipse(elx * ep.rx * 0.50, ely * ep.ry * 0.34, 1.15, ep.ry * 0.90, 0, 6)
        vg.pop()
      end
    end
  end

  vg.pop()
end

local function drawHead(s, m, jawOpen, fc, hitFlash, isExposed, flipY, opts)
  local o = opts or DEFAULT_BODY_OPTS
  vg.push()
  vg.translate(s.sx, s.sy)
  vg.rotate(s.angle)
  local persp = getAltPersp(s)
  vg.scale(persp, ((flipY or 1) < 0) and -persp or persp)

  if m > 0.12 then drawPhase2Head(s.radius, jawOpen, m, fc, hitFlash, o.eyeLookX, o.eyeLookY) end
  if m < 0.94 then drawPhase1Head(s.radius, jawOpen, m, fc, hitFlash, o.sensoryPulse) end

  if isExposed and not hitFlash then
    vg.setStrokeColor(PSTAG.star, 0.85); vg.setLineWidth(1.5)
    vg.strokeEllipse(-6, -s.radius * 1.15, 22, 7.5, 0, 18)
    for k = 0, 2 do
      local sa = fc * 0.16 + k * (TAU / 3)
      vg.setFillColor(PSTAG.crackCore)
      vg.fillCircle(-6 + cos(sa) * 22, -s.radius * 1.15 + sin(sa) * 7.5, 2.8, 6)
    end
  end
  vg.pop()
end

-- ============================================================================
-- 10. Tail: Phase 1 Blunt Armored Cone <-> Phase 2 Bifid Venom Stinger
-- ============================================================================
local function drawTail(s, m, fc, hitFlash, flipY)
  local r = s.radius
  local pulse = 0.72 + 0.28 * sin(fc * 0.20)
  vg.push()
  vg.translate(s.sx, s.sy)
  vg.rotate(atan2(-s.ty, -s.tx))
  local persp = getAltPersp(s)
  vg.scale(persp, (-(flipY or 1) < 0) and -persp or persp)

  if m > 0.08 then
    local ext = smoothstep((m - 0.08) / 0.84)
    vg.push()
    vg.mulAlpha(ext)

    for side = -1, 1, 2 do
      local spread = (11 + 8 * ext) * side
      local bladeLen = 44 * (0.45 + 0.55 * ext)
      POLY_QUAD[1], POLY_QUAD[2] = -6, side * 5.0
      POLY_QUAD[3], POLY_QUAD[4] = bladeLen * 0.54, spread * 1.15
      POLY_QUAD[5], POLY_QUAD[6] = bladeLen * 0.44, spread * 0.52
      POLY_QUAD[7], POLY_QUAD[8] = -6, side * 1.2
      vg.setFillColor(hitFlash and "#ffffff" or P2.bodyLit); tracePolyN(POLY_QUAD, 8); vg.fill()
      vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(1.85); vg.stroke()

      POLY_TRI[1], POLY_TRI[2] = bladeLen * 0.44, spread * 0.52
      POLY_TRI[3], POLY_TRI[4] = bladeLen * 0.54, spread * 1.15
      POLY_TRI[5], POLY_TRI[6] = bladeLen, spread * 0.26
      vg.setFillColor(hitFlash and "#ffffff" or P2.boneLit); tracePolyN(POLY_TRI, 6); vg.fill()
      vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(1.65); vg.stroke()

      if not hitFlash then
        vg.setStrokeColor(P2.acidBright, 0.90); vg.setLineWidth(1.25)
        vg.beginPath(); vg.moveTo(bladeLen * 0.52, spread * 0.84); vg.lineTo(bladeLen - 2, spread * 0.30); vg.stroke()
      end
    end

    if not hitFlash then
      vg.setFillColor(P2.acidMid, 0.94)
      vg.fillEllipse(8, 0, 11 * (0.85 + 0.15 * pulse), 8.2 * (0.85 + 0.15 * pulse), 0, 12)
      vg.setStrokeColor(P2.ink); vg.setLineWidth(1.55); vg.stroke()
      vg.setFillColor(P2.acidCore); vg.fillCircle(6.5, -1.8, 3.0 * pulse, 6)
    end
    vg.pop()
  end

  if m < 0.92 then
    local p1A = (m <= 0.12) and 1.0 or clamp01(1.0 - (m - 0.12) / 0.80)
    local split = (m <= 0.05) and 0.0 or smoothstep((m - 0.05) / 0.85)
    vg.push()
    vg.mulAlpha(p1A)
    for half = -1, 1, 2 do
      vg.push()
      if split > 0.01 then
        vg.translate(0, half * split * 12)
        vg.rotate(half * split * 0.42)
      end
      POLY_QUAD[1], POLY_QUAD[2] = -8, half * (r * 0.96)
      POLY_QUAD[3], POLY_QUAD[4] = 22, half * (r * 0.54)
      POLY_QUAD[5], POLY_QUAD[6] = 26, 0
      POLY_QUAD[7], POLY_QUAD[8] = -8, 0
      vg.setFillColor(hitFlash and "#ffffff" or (half == -1 and P1.lit or P1.shade))
      tracePolyN(POLY_QUAD, 8); vg.fill()
      vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink); vg.setLineWidth(2.05); vg.stroke()
      vg.pop()
    end
    if split < 0.55 and not hitFlash then
      vg.setFillColor(P1.bronze)
      vg.fillEllipse(22, 0, 5.2, r * 0.52, 0, 10)
      vg.setStrokeColor(P1.ink); vg.setLineWidth(1.5); vg.stroke()
    end
    vg.pop()
  end
  vg.pop()
end

-- ============================================================================
-- 11. Ecdysis Outward-Flung Carapace Splinters
-- ============================================================================
local function drawEcdiseShards(segs, morph, fc)
  if morph <= 0.05 or morph >= 0.95 then return end
  local env = sin(((morph - 0.05) / 0.90) * PI)
  local burst = (morph - 0.05) / 0.90

  for k = 1, #ECDISE_SHARDS do
    local sh = ECDISE_SHARDS[k]
    local s = segs[sh.seg]
    if s and not s.submerged then
      local px = s.sx + cos(sh.ang) * (sh.dist * burst + 18)
      local py = s.sy + sin(sh.ang) * (sh.dist * 0.68 * burst) + sh.vy * burst
      local ln = sh.len * (0.8 + 0.3 * (1 - burst))
      local wd = sh.w * (0.8 + 0.25 * (1 - burst))
      vg.push()
      vg.translate(px, py)
      vg.rotate(sh.rot * burst * 2.0 + fc * 0.02 * sh.side)
      vg.mulAlpha(min(1, env * 1.15))

      -- Elongated jagged armor splinter (NOT flat square!)
      POLY_SHARD[1], POLY_SHARD[2] = -ln * 0.62,  wd * 0.42
      POLY_SHARD[3], POLY_SHARD[4] = -ln * 0.10, -wd * 0.72
      POLY_SHARD[5], POLY_SHARD[6] =  ln * 0.68, -wd * 0.12
      POLY_SHARD[7], POLY_SHARD[8] =  ln * 0.12,  wd * 0.68
      vg.setFillColor((k % 2 == 0) and P1.mid or P1.lit)
      tracePolyN(POLY_SHARD, 8); vg.fill()
      vg.setStrokeColor(P1.ink); vg.setLineWidth(1.45); vg.stroke()
      vg.setStrokeColor(P2.acidBright, env * 0.92); vg.setLineWidth(1.15)
      vg.beginPath(); vg.moveTo(POLY_SHARD[5], POLY_SHARD[6]); vg.lineTo(POLY_SHARD[7], POLY_SHARD[8]); vg.stroke()
      vg.pop()
    end
  end
end

-- ============================================================================
-- 12. Complete Worm Body Pass (Tail -> Head overlap + Continuous Core Sleeve)
-- ============================================================================
local function drawWormBody(segs, m, jawOpen, fc, hitFlash, isExposed, deathProg, faceSign, opts)
  local o = opts or DEFAULT_BODY_OPTS
  local dp = clamp01(deathProg or 0)
  local showP2 = (m > 0.05)
  local flipY = ((faceSign or 1) < 0) and -1 or 1

  -- 1. Continuous muscular/chitin sleeve bridging every segment pair
  drawContinuousBodyCore(segs, m, hitFlash, dp)

  -- 2. Phase 2 legs & cobra hood underlaying neck/body plates
  if showP2 then
    for i = SEG_COUNT, 3, -1 do
      if i <= 11 then
        if getSegDeath(dp, i) < 0.92 then drawChitinLegPair(segs[i], i, m, fc, hitFlash) end
      end
    end
    if getSegDeath(dp, 3) < 0.85 then drawCobraHood(segs, m, fc, hitFlash, o.hoodFlare) end
  end

  -- 3. Tail (16) -> Body scutes (15..2) -> Head (1) for crisp natural imbricated overlap!
  for i = SEG_COUNT, 1, -1 do
    local s = segs[i]
    local segDeath = getSegDeath(dp, i)
    if segDeath < 0.95 then
      local fade = (segDeath > 0) and (1.0 - segDeath) or 1.0
      if fade < 0.999 then vg.push(); vg.mulAlpha(fade) end
      if i == SEG_COUNT then
        drawTail(s, m, fc, hitFlash, flipY)
      elseif i == 1 then
        drawHead(s, m, jawOpen, fc, hitFlash, isExposed, flipY, o)
      else
        drawBodySegment(s, i, m, fc, hitFlash, isExposed, flipY)
      end
      if fade < 0.999 then vg.pop() end
    end
  end

  -- 4. Flying Ecdysis carapace splinters flung outward around the monster
  drawEcdiseShards(segs, m, fc)
end

-- Helper deciding whether inline ground shadows run (suppressed when High silhouette pass owns shadows)
local function allowInlineShadow(e, world)
  if e and e.drawShadows == false then return false end
  if world ~= nil then
    if not graphicsQuality.isMobShadowsEnabled() then return false end
    if graphicsQuality.getShadowMode() == "silhouette" and worldPipeline.hasGroundShadowsPass() then
      return false
    end
  end
  return true
end

-- Expose shared parts to apophisIntro.lua (zero cyclic require)
M.BODY_PARTS = {
  buildPoseChain = M.buildPoseChain,
  recomputeProjectedChain = recomputeProjectedChain,
  drawCraterBack = M.drawCraterBack,
  drawCraterFront = M.drawCraterFront,
  drawSubterraneanCrest = M.drawSubterraneanCrest,
  drawGroundShadows = M.drawGroundShadows,
  prepareCraterSlot = prepareCraterSlot,
  makeCraterClipMaskFn = makeCraterClipMaskFn,
  drawWormBody = drawWormBody,
  allowInlineShadow = function(e)
    return allowInlineShadow(e, e and e._renderWorld or nil)
  end,
}
apophisIntro.bindParts(M.BODY_PARTS)

-- Zero-GC continuous dynamic shadow ribbon for shadowSystem.lua (High quality shadowMapCanvas)
local SIL_GX = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local SIL_GY = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local SIL_RX = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local SIL_RY = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local SIL_A  = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local SIL_VIS = { false,false,false,false,false,false,false,false,false,false,false,false,false,false,false,false }
local SIL_QUAD = { 0, 0, 0, 0, 0, 0, 0, 0 }

function M.drawShadowMapSilhouettes(boss, skewX, flatY, mobAlpha)
  if not boss then return end
  local segs = boss.segments
  if not segs or #segs < SEG_COUNT then
    segs = M.buildPoseChain(SCRATCH.segs, boss.poseKind or "coil_s", {
      x = boss.x or 0, y = boss.y or 0, facing = boss.facing or 1, phase = 0,
    })
  end
  local m = clamp01(boss.morphProgress or ((boss.phase == 2) and 1.0 or 0.0))
  local sk = skewX or 0.88
  local fy = flatY or 0.30
  local mAlpha = mobAlpha or 1.0
  local lg = love.graphics
  local anyVisible = false

  for i = 1, SEG_COUNT do
    local s = segs[i]
    local z = s.z or 0
    if (not s.submerged) and z >= -6 then
      local elev = max(0, z)
      local sc = max(0.56, 1.0 - elev / 280)
      local rx = (s.radius or 24) * sc
      if m > 0.15 and i >= 2 and i <= 5 then
        rx = rx * lerp(1.0, HOOD_MULT[i] or 1.0, m * 0.58)
      end
      SIL_GX[i] = s.x + elev * sk * 0.72
      SIL_GY[i] = s.y + elev * fy * 0.72 + (s.radius or 24) * 0.25
      SIL_RX[i] = rx
      SIL_RY[i] = rx * max(0.36, fy * 1.45)
      SIL_A[i]  = max(0.36, 1.0 - elev / 250) * mAlpha
      SIL_VIS[i] = true
      anyVisible = true
    else
      SIL_VIS[i] = false
    end
  end
  if not anyVisible then return end

  -- Continuous connecting quads between visible consecutive segments (zero gaps during leap/coil)
  for i = SEG_COUNT, 2, -1 do
    if SIL_VIS[i] and SIL_VIS[i - 1] then
      local x0, y0, r0 = SIL_GX[i], SIL_GY[i], SIL_RX[i]
      local x1, y1, r1 = SIL_GX[i - 1], SIL_GY[i - 1], SIL_RX[i - 1]
      local dx, dy = x1 - x0, y1 - y0
      local dlen = sqrt(dx * dx + dy * dy)
      if dlen > 0.5 then
        local px, py = -dy / dlen, dx / dlen
        local a0 = SIL_A[i]
        local a1 = SIL_A[i - 1]
        SIL_QUAD[1], SIL_QUAD[2] = x0 + px * r0, y0 + py * r0 * 0.55
        SIL_QUAD[3], SIL_QUAD[4] = x1 + px * r1, y1 + py * r1 * 0.55
        SIL_QUAD[5], SIL_QUAD[6] = x1 - px * r1, y1 - py * r1 * 0.55
        SIL_QUAD[7], SIL_QUAD[8] = x0 - px * r0, y0 - py * r0 * 0.55
        lg.setColor(1, 1, 1, (a0 + a1) * 0.5 * 0.72)
        lg.polygon("fill", SIL_QUAD)
      end
    end
  end

  -- Soft rounded body segment disks (solid white mask; shadowMapCanvas fuses overlap without darkening)
  for i = SEG_COUNT, 1, -1 do
    if SIL_VIS[i] then
      lg.setColor(1, 1, 1, SIL_A[i] * 0.78)
      lg.ellipse("fill", SIL_GX[i], SIL_GY[i], SIL_RX[i] * 1.12, SIL_RY[i], 14)
    end
  end
  lg.setColor(1, 1, 1, 1)
end

-- ============================================================================
-- 13. Master Public Entry Point
-- ============================================================================
function M.draw(e, frameCount, world)
  if not e then return end
  local mobAlpha = world and deathAnimation.getMobFadeAlpha(world) or 1.0
  if mobAlpha <= 0.005 then return end

  local fc = frameCount or 0
  if e.actionState == "SPAWN_INTRO" then
    vg.push()
    vg.setIdentity()
    vg.setAlpha(mobAlpha)
    vg.setLineCap("round")
    vg.setLineJoin("round")
    local prevW = e._renderWorld
    e._renderWorld = world
    apophisIntro.draw(e, fc)
    e._renderWorld = prevW
    vg.pop()
    love.graphics.setColor(1, 1, 1, 1)
    return
  end

  if e.phaseCinematic and e.phaseCinematic.morphProgress ~= nil then
    e.morphProgress = e.phaseCinematic.morphProgress
  end
  local m = clamp01(e.morphProgress or ((e.phase == 2) and 1.0 or 0.0))
  local jawOpen = (e.jawOpen ~= nil) and e.jawOpen or ((m >= 0.5) and 0.60 or 0.72)
  local hitFlash = (e.hitFlash or 0) > 0
  local isExposed = (not not e.isExposed) or (e.actionState == "STAGGERED_EXPOSED")
  local deathProg = (e.actionState == "DEATH_COLLAPSE") and clamp01(e.deathProgress or 0) or 0
  local faceSign = (e.facing == -1) and -1 or 1
  local st = e.actionState
  local isSubmergedView = (e.isSubmerged == true)
    or st == "SUBTERRANEAN" or st == "BURROW_CHASE" or st == "BREACH_WINDUP" or st == "CATACLYSM_BREACH_WINDUP"

  local segs = e.segments
  if not segs or #segs < SEG_COUNT then
    segs = M.buildPoseChain(SCRATCH.segs, e.poseKind or "coil_s", {
      x = e.x or 0,
      y = e.y or 0,
      facing = faceSign,
      phase = fc * 0.05,
    })
  else
    recomputeProjectedChain(segs)
    for i = 1, SEG_COUNT do
      segs[i].angle = atan2(segs[i].ty, segs[i].tx)
    end
  end

  local craterA = e.craterA
  local craterB = e.craterB
  local cCount = 0
  if craterA and (craterA.open or 1) > 0.02 then
    cCount = cCount + 1
    prepareCraterSlot(CRATER_SLOTS[1], craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.pocketBot)
  end
  if craterB and (craterB.open or 1) > 0.02 then
    cCount = cCount + 1
    prepareCraterSlot(CRATER_SLOTS[cCount], craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.pocketBot)
  end

  vg.push()
  vg.setIdentity()
  vg.setAlpha(mobAlpha)
  vg.setLineCap("round")
  vg.setLineJoin("round")

  if isSubmergedView then
    if craterA and (craterA.open or 0) > 0.02 then
      M.drawCraterBack(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 0, m, fc)
      M.drawCraterFront(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 0, m, fc)
    end
    M.drawSubterraneanCrest(e.x or 0, e.y or 0, e.angle or 0, m, fc, e.crestTrail, e.crestTrailCount)
    vg.pop()
    love.graphics.setColor(1, 1, 1, 1)
    return
  end

  if allowInlineShadow(e, world) then
    M.drawGroundShadows(segs, m, false)
  end

  if craterA and (craterA.open or 1) > 0.02 then
    M.drawCraterBack(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 1, m, fc)
  end
  if craterB and (craterB.open or 1) > 0.02 then
    M.drawCraterBack(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc)
  end

  local function renderWorm()
    DRAW_BODY_OPTS.sensoryPulse = e.sensoryPulse or 0
    local hFlare = e.hoodFlare or 1.0
    if e.phaseCinematic ~= nil then
      hFlare = max(hFlare, 1.0 + 0.22 * sin(clamp01(m) * PI))
    end
    DRAW_BODY_OPTS.hoodFlare = hFlare
    DRAW_BODY_OPTS.eyeLookX = (e.eyeLookX ~= nil) and e.eyeLookX or 0.35
    DRAW_BODY_OPTS.eyeLookY = (e.eyeLookY ~= nil) and e.eyeLookY or 0.0
    drawWormBody(segs, m, jawOpen, fc, hitFlash, isExposed, deathProg, faceSign, DRAW_BODY_OPTS)
  end

  if cCount == 2 then
    vg.clip(makeCraterClipMaskFn(CRATER_SLOTS[1]), function()
      vg.clip(makeCraterClipMaskFn(CRATER_SLOTS[2]), renderWorm)
    end)
  elseif cCount == 1 then
    vg.clip(makeCraterClipMaskFn(CRATER_SLOTS[1]), renderWorm)
  else
    renderWorm()
  end

  if craterA and (craterA.open or 1) > 0.02 then
    M.drawCraterFront(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 1, m, fc)
  end
  if craterB and (craterB.open or 1) > 0.02 then
    M.drawCraterFront(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc)
  end

  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

return M
