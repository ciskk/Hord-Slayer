-- Boss 5: Apófis, o Devorador das Dunas — 16-Segment Procedural Orchestrator Renderer
-- Zero-GC orchestrator coordinating poses, sand craters (vg.clip), seismic burrow crest (~70px),
-- ground/silhouette shadows, apophisSegments, apophisHead and apophisIntro.

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")
local graphicsQuality = require("src.core.graphicsQuality")
local worldPipeline = require("src.render.worldPipeline")
local mats = require("src.render.bosses.apophisMaterials")
local apophisSegments = require("src.render.bosses.apophisSegments")
local apophisHead = require("src.render.bosses.apophisHead")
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
local CRATER_CHUNKS = mats.CRATER_CHUNKS
local CREST_DEBRIS = mats.CREST_DEBRIS
local LIP_JITTER = mats.CRATER_LIP_JITTER

local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSAND = mats.PALS.sand
local GRADS = mats.GRADS

local POLY_QUAD = mats.POLY.QUAD
local POLY_PENT = mats.POLY.PENT
local POLY_TRI  = mats.POLY.TRI

local SCRATCH = mats.SCRATCH
local CRATER_SLOTS = SCRATCH.craters

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local setLin = mats.setLin
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local drawBeveledPlate = mats.drawBeveledPlate
local drawEmeraldVeinStroke = mats.drawEmeraldVeinStroke
local getSegDeath = mats.getSegDeath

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
    local spanHalf = ((opts and opts.spanHalf) or 164) * scale
    local xA = cx - spanHalf * facing
    local xB = cx + spanHalf * facing
    local yGround = cy + 68 * scale
    local zMax = ((opts and opts.zMax) or 140) * scale
    for i = 1, SEG_COUNT do
      local s = segs[i]
      local u = 1.0 - (i - 1) / (SEG_COUNT - 1)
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
    local x0 = cx - 95 * facing * scale
    local x1 = cx + 65 * facing * scale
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

  vg.setFillGradient(setRad(GRADS.craterApron, cx, cy, exRy * 0.55, cx, cy, exRx * 1.72))
  vg.fillEllipse(cx, cy + 4, exRx * 1.72, exRy * 1.92, 0, 24)
  vg.setFillGradient(nil)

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

  vg.setFillGradient(setRad(GRADS.craterPit, cx, cy + exRy * 0.14, exRy * 0.10, cx, cy, exRx * 1.02))
  vg.fillEllipse(cx, cy, exRx * 1.01, exRy * 0.98, 0, 24)
  vg.setFillGradient(nil)
  vg.setStrokeColor(PSAND.pitWall, 0.55); vg.setLineWidth(1.3)
  vg.beginPath()
  vg.ellipse(cx, cy - 3, exRx * 0.88, exRy * 0.76, 0, PI * 1.12, PI * 1.88, false, 14)
  vg.stroke()

  local m = clamp01(morph or 0)
  if m > 0.15 then
    vg.push()
    vg.mulAlpha((0.18 + 0.16 * sin(fc * 0.14)) * m)
    vg.setFillGradient(setRad(GRADS.emeraldCore, cx, cy + exRy * 0.2, 2, cx, cy + exRy * 0.2, exRx * 0.65))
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

  vg.setFillColor(PSAND.lipDark, 0.44)
  vg.beginPath()
  vg.ellipse(cx + 5, cy + 13, exRx * 1.24, exRy * 1.18, 0, 0.08, PI - 0.08, false, 20)
  vg.closePath()
  vg.fill()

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

    vg.setStrokeColor(PSAND.lipLit, (k <= 6) and 0.94 or 0.56)
    vg.setLineWidth(2.4)
    vg.beginPath(); vg.moveTo(lx[k], ly[k] - 0.2); vg.lineTo(lx[k + 1], ly[k + 1] - 0.2); vg.stroke()
    vg.setStrokeColor(P1.ink, 0.94)
    vg.setLineWidth(2.0)
    vg.beginPath(); vg.moveTo(lx[k], ly[k] - 2.0); vg.lineTo(lx[k + 1], ly[k + 1] - 2.0); vg.stroke()
    vg.setStrokeColor(PSAND.crack, 0.65)
    vg.setLineWidth(1.3)
    vg.beginPath(); vg.moveTo(ox0, oy0); vg.lineTo(ox1, oy1); vg.stroke()
  end

  for i = 1, #CRATER_CHUNKS do
    local ck = CRATER_CHUNKS[i]
    if not ck.back then
      drawCraterRockSlab(cx + cos(ck.a) * exRx * ck.rm, cy + sin(ck.a) * exRy * ck.rm + 3, ck.w, ck.h, ck.r, false)
    end
  end

  local m = clamp01(morph or 0)
  for i = 1, #CREST_DEBRIS do
    local d = CREST_DEBRIS[i]
    local age = ((fc * d.rate + d.phase) % 1)
    local px = cx + (d.x / 30) * exRx * 0.92 + d.drift * age
    local py = cy + exRy * 0.3 - sin(age * PI) * (d.h * 1.12)
    local sz = d.sz * (1.15 - age * 0.55)
    if m > 0.25 and i % 3 == 0 then
      vg.setFillColor(P2.emeraldBright, (1 - age) * 0.85)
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
          vg.setStrokeColor(P2.emeraldBright, 0.72 * m * u); vg.setLineWidth(2.0); vg.stroke()
          if m > 0.45 then
            vg.setStrokeColor(P2.emeraldCore, 0.65 * m * u); vg.setLineWidth(0.9); vg.stroke()
          end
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
  if m > 0.2 then drawEmeraldVeinStroke(1.6, m * 0.85, true) end

  for k = -1, 1 do
    local px = k * 14
    local py = -12 + abs(k) * 3
    if m < 0.5 then
      POLY_TRI[1], POLY_TRI[2] = px - 5.5, py + 2
      POLY_TRI[3], POLY_TRI[4] = px - 2.0, py - 11 + abs(k) * 2
      POLY_TRI[5], POLY_TRI[6] = px + 5.0, py + 2
      vg.setFillColor(P1.spineLit); tracePolyN(POLY_TRI, 6); vg.fill()
      POLY_TRI[1], POLY_TRI[2] = px - 2.0, py - 11 + abs(k) * 2
      POLY_TRI[3], POLY_TRI[4] = px + 5.0, py + 2
      POLY_TRI[5], POLY_TRI[6] = px + 0.5, py + 2
      vg.setFillColor(P1.spineMid); tracePolyN(POLY_TRI, 6); vg.fill()
      POLY_TRI[1], POLY_TRI[2] = px - 5.5, py + 2
      POLY_TRI[3], POLY_TRI[4] = px - 2.0, py - 11 + abs(k) * 2
      POLY_TRI[5], POLY_TRI[6] = px + 5.0, py + 2
      tracePolyN(POLY_TRI, 6)
      vg.setStrokeColor(P1.ink); vg.setLineWidth(1.5); vg.stroke()
    else
      POLY_TRI[1], POLY_TRI[2] = px - 4.8, py + 2
      POLY_TRI[3], POLY_TRI[4] = px - 2.5, py - 13 + abs(k) * 2
      POLY_TRI[5], POLY_TRI[6] = px + 5.0, py + 2
      vg.setFillColor(P2.boneLit); tracePolyN(POLY_TRI, 6); vg.fill()
      POLY_TRI[1], POLY_TRI[2] = px - 2.5, py - 13 + abs(k) * 2
      POLY_TRI[3], POLY_TRI[4] = px + 5.0, py + 2
      POLY_TRI[5], POLY_TRI[6] = px + 0.5, py + 2
      vg.setFillColor(P2.boneMid); tracePolyN(POLY_TRI, 6); vg.fill()
      POLY_TRI[1], POLY_TRI[2] = px - 4.8, py + 2
      POLY_TRI[3], POLY_TRI[4] = px - 2.5, py - 13 + abs(k) * 2
      POLY_TRI[5], POLY_TRI[6] = px + 5.0, py + 2
      tracePolyN(POLY_TRI, 6)
      vg.setStrokeColor(P2.ink); vg.setLineWidth(1.4); vg.stroke()
    end
  end
  vg.pop()

  for i = 1, #CREST_DEBRIS do
    local d = CREST_DEBRIS[i]
    local age = ((fc * d.rate + d.phase) % 1)
    if m > 0.25 and i % 3 == 0 then
      vg.setFillColor(P2.emeraldBright, (1 - age * 0.65) * 0.90)
    else
      vg.setFillColor(d.dark and PSAND.lipShade or PSAND.dustLit, (1 - age * 0.72) * 0.92)
    end
    vg.fillCircle(mx + d.x + nx * 3 + d.drift * age, my - 6 - sin(age * PI) * d.h, max(1.0, d.sz * (1.1 - age * 0.45)), 6)
  end
end

-- ============================================================================
-- 4. Dynamic Ground Shadows (Separated cleanly by segment height z!)
-- ============================================================================
function M.drawGroundShadows(segs, _morph, showSubmerged, deathProg)
  local shR, shG, shB, shA = PSAND.shadowRgb[1], PSAND.shadowRgb[2], PSAND.shadowRgb[3], PSAND.shadowRgb[4]
  local dp = clamp01(deathProg or 0)
  for i = 1, SEG_COUNT do
    local segDeath = getSegDeath(dp, i)
    if segDeath < 0.95 then
      local s = segs[i]
      local z = s.z or 0
      if showSubmerged or (not s.submerged and z >= -8) then
        local elev = max(0, z)
        local heightFade = max(0.28, 1.0 - elev / 220) * (1.0 - segDeath)
        local sc = max(0.62, 1.0 - elev / 340)
        local r = (s.radius or 24) * sc
        vg.setFillColor(shR, shG, shB, shA * heightFade)
        vg.fillEllipse(s.x + elev * 0.56 + 6, s.y + elev * 0.24 + (s.radius or 24) * 0.28, r * 1.20, r * 0.52, (s.angle or 0) * 0.12, 14)
      end
    end
  end
end

-- ============================================================================
-- 5. Complete Worm Body Pass (Tail -> Head overlap + Continuous Core Sleeve)
-- ============================================================================
local DEFAULT_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0, eyeLookX = 0.35, eyeLookY = 0.0 }
local DRAW_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0, eyeLookX = 0.35, eyeLookY = 0.0 }

local function drawWormBody(segs, m, jawOpen, fc, hitFlash, isExposed, deathProg, faceSign, opts)
  local o = opts or DEFAULT_BODY_OPTS
  local dp = clamp01(deathProg or 0)
  local flipY = ((faceSign or 1) < 0) and -1 or 1
  local detail = not graphicsQuality.isPerformance()

  apophisSegments.drawContinuousBodyCore(segs, m, hitFlash, dp)

  local tailDeath = getSegDeath(dp, SEG_COUNT)
  if tailDeath < 0.95 then
    if tailDeath > 0 then vg.push(); vg.mulAlpha(1.0 - tailDeath) end
    apophisSegments.drawTail(segs[SEG_COUNT], m, fc, hitFlash, flipY)
    if tailDeath > 0 then vg.pop() end
  end

  if m > 0.08 then
    local f2A = smoothstep((m - 0.08) / 0.78)
    for i = SEG_COUNT - 1, 2, -1 do
      local segDeath = getSegDeath(dp, i)
      if segDeath < 0.95 then
        local fade = (segDeath > 0) and (1.0 - segDeath) or 1.0
        if fade < 0.999 then vg.push(); vg.mulAlpha(fade) end
        apophisSegments.drawPhase2BodySegment(segs[i], i, f2A, fc, hitFlash, isExposed, flipY)
        if fade < 0.999 then vg.pop() end
      end
    end
    apophisSegments.drawPhase2EmeraldSpinePass(segs, f2A, m, fc, hitFlash, isExposed, dp, flipY, o, detail)
  end

  if m < 0.94 then
    for i = SEG_COUNT - 1, 2, -1 do
      local segDeath = getSegDeath(dp, i)
      if segDeath < 0.95 then
        local fade = (segDeath > 0) and (1.0 - segDeath) or 1.0
        if fade < 0.999 then vg.push(); vg.mulAlpha(fade) end
        apophisSegments.drawPhase1BodySegment(segs[i], i, m, fc, hitFlash, isExposed, flipY, detail)
        if fade < 0.999 then vg.pop() end
      end
    end
  end

  local headDeath = getSegDeath(dp, 1)
  if headDeath < 0.95 then
    if headDeath > 0 then vg.push(); vg.mulAlpha(1.0 - headDeath) end
    apophisHead.drawHead(segs[1], m, jawOpen, fc, hitFlash, isExposed, flipY, o)
    if headDeath > 0 then vg.pop() end
  end

  if m < 0.94 then
    apophisSegments.drawEmbeddedLancesPass(segs, m, fc, hitFlash, dp, flipY)
  end

  apophisSegments.drawEcdiseShards(segs, m, fc, dp, hitFlash)
end

local function allowInlineShadow(e, world)
  if e and e.drawShadows == false then return false end
  if world ~= nil then
    if not graphicsQuality.isMobShadowsEnabled() then return false end
    if graphicsQuality.getShadowMode() == "silhouette" and worldPipeline.hasGroundShadowsPass() then
      local st = e and e.actionState
      return st == "SPAWN_INTRO" or st == "DEATH_COLLAPSE" or st == "BURROW_DIVE"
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
  local dp = (boss.actionState == "DEATH_COLLAPSE") and clamp01(boss.deathProgress or 0) or 0
  local sk = skewX or 0.88
  local fy = flatY or 0.30
  local ryMult = max(0.36, fy * 1.45)
  local mAlpha = mobAlpha or 1.0
  local lg = love.graphics
  local anyVisible = false

  for i = 1, SEG_COUNT do
    local segDeath = getSegDeath(dp, i)
    local s = segs[i]
    local z = s.z or 0
    if segDeath < 0.95 and (not s.submerged) and z >= -6 then
      local elev = max(0, z)
      local sc = max(0.56, 1.0 - elev / 280)
      local rx = (s.radius or 24) * sc
      SIL_GX[i] = s.x + elev * sk * 0.72
      SIL_GY[i] = s.y + elev * fy * 0.72 + (s.radius or 24) * 0.25
      SIL_RX[i] = rx
      SIL_RY[i] = rx * ryMult
      SIL_A[i]  = max(0.36, 1.0 - elev / 250) * mAlpha * (1.0 - segDeath)
      SIL_VIS[i] = true
      anyVisible = true
    else
      SIL_VIS[i] = false
    end
  end
  if not anyVisible then return end

  for i = SEG_COUNT, 2, -1 do
    if SIL_VIS[i] and SIL_VIS[i - 1] then
      local x0, y0, r0, ry0 = SIL_GX[i], SIL_GY[i], SIL_RX[i], SIL_RY[i]
      local x1, y1, r1, ry1 = SIL_GX[i - 1], SIL_GY[i - 1], SIL_RX[i - 1], SIL_RY[i - 1]
      local dx, dy = x1 - x0, y1 - y0
      local dlen = sqrt(dx * dx + dy * dy)
      if dlen > 0.5 then
        local px, py = -dy / dlen, dx / dlen
        local a0 = SIL_A[i]
        local a1 = SIL_A[i - 1]
        SIL_QUAD[1], SIL_QUAD[2] = x0 + px * r0, y0 + py * ry0
        SIL_QUAD[3], SIL_QUAD[4] = x1 + px * r1, y1 + py * ry1
        SIL_QUAD[5], SIL_QUAD[6] = x1 - px * r1, y1 - py * ry1
        SIL_QUAD[7], SIL_QUAD[8] = x0 - px * r0, y0 - py * ry0
        lg.setColor(1, 1, 1, min(a0, a1) * 0.72)
        lg.polygon("fill", SIL_QUAD)
      end
    end
  end

  for i = SEG_COUNT, 1, -1 do
    if SIL_VIS[i] then
      lg.setColor(1, 1, 1, SIL_A[i] * 0.78)
      lg.ellipse("fill", SIL_GX[i], SIL_GY[i], SIL_RX[i] * 1.10, SIL_RY[i], 14)
    end
  end
  lg.setColor(1, 1, 1, 1)
end

-- ============================================================================
-- 6. Master Public Entry Point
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
    local opA = clamp01(craterA.open or 1)
    local scA = 0.45 + 0.55 * opA
    cCount = cCount + 1
    prepareCraterSlot(CRATER_SLOTS[1], craterA.x, craterA.y, (craterA.rx or 66) * scA, (craterA.ry or 28) * scA, craterA.pocketBot)
  end
  if craterB and (craterB.open or 1) > 0.02 then
    local opB = clamp01(craterB.open or 1)
    local scB = 0.45 + 0.55 * opB
    cCount = cCount + 1
    prepareCraterSlot(CRATER_SLOTS[cCount], craterB.x, craterB.y, (craterB.rx or 66) * scB, (craterB.ry or 28) * scB, craterB.pocketBot)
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
    M.drawGroundShadows(segs, m, false, deathProg)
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
