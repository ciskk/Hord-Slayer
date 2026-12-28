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
local apophisPropsRenderer = require("src.render.bosses.apophisPropsRenderer")

local M = {}

local sin = math.sin
local cos = math.cos
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor
local sqrt = math.sqrt
local atan2 = math.atan2
local PI = math.pi
local TAU = PI * 2

local SEG_COUNT = mats.SEG_COUNT
local SEG_RADII = mats.SEG_RADII
local SEG_SPACINGS = mats.SEG_SPACINGS
local CRATER_CHUNKS = mats.CRATER_CHUNKS
local CRATER_SLUMP_STREAKS = mats.CRATER_SLUMP_STREAKS
local CRATER_DUST_PUFFS = mats.CRATER_DUST_PUFFS
local CRATER_BERM_MOUNDS = mats.CRATER_BERM_MOUNDS
local CRATER_LIP_THICK = mats.CRATER_LIP_THICK
local SUB_CLODS = mats.SUB_CLODS
local SUB_DUST_PUFFS = mats.SUB_DUST_PUFFS
local CREST_DEBRIS = mats.CREST_DEBRIS
local LIP_JITTER = mats.CRATER_LIP_JITTER

local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSTAG = mats.PALS.stagger
local PDEATH = mats.PALS.death
local PSAND = mats.PALS.sand
local COLS = mats.COLS
local GRADS = mats.GRADS

local POLY_QUAD = mats.POLY.QUAD
local POLY_PENT = mats.POLY.PENT
local POLY_TRI  = mats.POLY.TRI

local SCRATCH = mats.SCRATCH
local CRATER_SLOTS = SCRATCH.craters
local SAND_COLS = SCRATCH.sandCols

local clamp01 = mats.clamp01
local lerp = mats.lerp
local lerpColor = mats.lerpColor
local smoothstep = mats.smoothstep
local setLin = mats.setLin
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local drawBeveledPlate = mats.drawBeveledPlate
local drawEmeraldVeinStroke = mats.drawEmeraldVeinStroke
local getSegDeath = mats.getSegDeath
local getDeathBodyAlpha = mats.getDeathBodyAlpha
local getDeathAgonyGlow = mats.getDeathAgonyGlow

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

local function fillTrailTri(x1, y1, x2, y2, x3, y3)
  local area2 = (x2 - x1) * (y3 - y1) - (y2 - y1) * (x3 - x1)
  if abs(area2) <= 1e-2 then return end
  POLY_TRI[1], POLY_TRI[2] = x1, y1
  POLY_TRI[3], POLY_TRI[4] = x2, y2
  POLY_TRI[5], POLY_TRI[6] = x3, y3
  tracePolyN(POLY_TRI, 6)
  vg.fill()
end

local function fillTrailQuad(x1, y1, x2, y2, x3, y3, x4, y4)
  local c1 = (x2 - x1) * (y3 - y2) - (y2 - y1) * (x3 - x2)
  local c2 = (x3 - x2) * (y4 - y3) - (y3 - y2) * (x4 - x3)
  local c3 = (x4 - x3) * (y1 - y4) - (y4 - y3) * (x1 - x4)
  local c4 = (x1 - x4) * (y2 - y1) - (y1 - y4) * (x2 - x1)
  if (c1 > 1e-2 and c2 > 1e-2 and c3 > 1e-2 and c4 > 1e-2)
    or (c1 < -1e-2 and c2 < -1e-2 and c3 < -1e-2 and c4 < -1e-2) then
    POLY_QUAD[1], POLY_QUAD[2] = x1, y1
    POLY_QUAD[3], POLY_QUAD[4] = x2, y2
    POLY_QUAD[5], POLY_QUAD[6] = x3, y3
    POLY_QUAD[7], POLY_QUAD[8] = x4, y4
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
  else
    fillTrailTri(x1, y1, x2, y2, x3, y3)
    fillTrailTri(x1, y1, x3, y3, x4, y4)
  end
end

-- ============================================================================
-- 2. Organic Sand Craters (Dynamic Aperture, Back Pit, Stencil Mask & Front Berm)
-- ============================================================================
function M.computeCraterTargetAperture(segs, crater, defaultMaxRx)
  if not segs or #segs < SEG_COUNT or not crater then
    return 0, 0, 0
  end
  local cx = crater.x or 0
  local cy = crater.y or 0
  local maxRx = defaultMaxRx or crater.rx or 68
  local maxHoriz = maxRx * 1.45
  local maxHorizSq = maxHoriz * maxHoriz
  local closingOnly = (crater.targetOpen ~= nil and crater.targetOpen <= 0.01)
  if closingOnly and (crater.open or 0) <= 0.05 then
    return 0, 0, 0
  end

  local bestEffR = 0
  local bestCrossR = 0

  -- Pass 1: exact z = 0 crossing between adjacent segments
  for i = 1, SEG_COUNT - 1 do
    local a = segs[i]
    local b = segs[i + 1]
    if a and b then
      local zA = a.z or 0
      local zB = b.z or 0
      local crosses
      if closingOnly then
        crosses = (zA > 0 and zB < -2) or (zA < -2 and zB > 0)
      else
        crosses = (zA > 0 and zB <= 0) or (zA <= 0 and zB > 0)
      end
      if crosses then
        local denom = zA - zB
        local tCross = (abs(denom) > 1e-6) and clamp01(zA / denom) or 0.5
        local ix = a.x + (b.x - a.x) * tCross
        local iy = a.y + (b.y - a.y) * tCross
        local dx = ix - cx
        local dy = iy - cy
        if (dx * dx + dy * dy) <= maxHorizSq then
          local crossR = lerp(a.radius or SEG_RADII[i] or 16, b.radius or SEG_RADII[i + 1] or 16, tCross)
          local effR = max(crossR * 1.15, crossR * 1.08 + abs(dx) * 0.92)
          if effR > bestEffR then
            bestEffR = effR
            bestCrossR = crossR
          end
        end
      end
    end
  end

  -- Pass 2: fallback nearest segment close to ground plane (|z| < 26)
  if bestEffR <= 0 and not closingOnly then
    local bestAbsZ = 1e9
    local bestNearEff = 0
    local bestNearR = 0
    for i = 1, SEG_COUNT do
      local s = segs[i]
      if s then
        local az = abs(s.z or 0)
        if az < 26 then
          local dx = s.x - cx
          local dy = s.y - cy
          if (dx * dx + dy * dy) <= maxHorizSq and az < bestAbsZ then
            bestAbsZ = az
            local surfScale = max(0.55, clamp01(1.0 - max(0, az - 8) / 22))
            local cR = (s.radius or SEG_RADII[i] or 16) * surfScale
            bestNearR = cR
            bestNearEff = max(cR * 1.15, cR * 1.08 + abs(dx) * 0.80)
          end
        end
      end
    end
    if bestNearEff > 0 then
      bestEffR = bestNearEff
      bestCrossR = bestNearR
    end
  end

  if bestEffR <= 0 then
    return 0, 0, 0
  end
  local burstE = clamp01(crater.burstEnergy or 0)
  local targetPitRx = min(maxRx * 0.86, max(0, bestEffR + burstE * 14))
  local targetPitRy = targetPitRx * 0.42
  return targetPitRx, targetPitRy, bestCrossR
end

local function prepareCraterSlot(slot, cx, cy, rx, ry, pocketBot, slumpRx)
  slot.x = cx
  slot.y = cy
  slot.rx = rx
  slot.ry = ry
  slot.slumpRx = slumpRx or rx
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

local function traceCraterClipMask(slot)
  local xL = slot.x - slot.rx
  local xR = slot.x + slot.rx
  local maskRx = max(slot.rx, (slot.slumpRx or slot.rx) * 1.08)
  local maskL = slot.x - maskRx
  local maskR = slot.x + maskRx
  local botY = slot.pocketBot
  local topBox = slot.y - 460
  local padL = slot.x - 1200
  local padR = slot.x + 1200
  local padB = botY + 420
  local lx, ly = slot.lipX, slot.lipY

  vg.beginPath()
  vg.moveTo(padL, topBox); vg.lineTo(maskL, topBox); vg.lineTo(maskL, padB); vg.lineTo(padL, padB); vg.closePath()
  vg.moveTo(maskR, topBox); vg.lineTo(padR, topBox); vg.lineTo(padR, padB); vg.lineTo(maskR, padB); vg.closePath()
  if maskRx > slot.rx + 0.5 then
    vg.moveTo(maskL, topBox); vg.lineTo(xL, topBox); vg.lineTo(xL, slot.y); vg.lineTo(maskL, slot.y); vg.closePath()
    vg.moveTo(xR, topBox); vg.lineTo(maskR, topBox); vg.lineTo(maskR, slot.y); vg.lineTo(xR, slot.y); vg.closePath()
  end
  vg.moveTo(maskL, botY); vg.lineTo(maskR, botY); vg.lineTo(maskR, padB); vg.lineTo(maskL, padB); vg.closePath()
  for k = 1, 9 do
    vg.moveTo(lx[k], topBox)
    vg.lineTo(lx[k + 1], topBox)
    vg.lineTo(lx[k + 1], ly[k + 1])
    vg.lineTo(lx[k], ly[k])
    vg.closePath()
  end
end

local function clipMaskCrater1()
  traceCraterClipMask(CRATER_SLOTS[1])
end

local function clipMaskCrater2()
  traceCraterClipMask(CRATER_SLOTS[2])
end

local function resolveSandColors(m)
  if m <= 0.01 then
    SAND_COLS.lipLit   = COLS.p1SandLipLit
    SAND_COLS.lipMid   = COLS.p1SandLipMid
    SAND_COLS.lipShade = COLS.p1SandLipShade
    SAND_COLS.lipDark  = COLS.p1SandLipDark
    SAND_COLS.pitWall  = COLS.p1SandPitWall
    SAND_COLS.dust     = COLS.p1SandDust
    SAND_COLS.crack    = COLS.p1SandCrack
  elseif m >= 0.99 then
    SAND_COLS.lipLit   = COLS.p2SandLipLit
    SAND_COLS.lipMid   = COLS.p2SandLipMid
    SAND_COLS.lipShade = COLS.p2SandLipShade
    SAND_COLS.lipDark  = COLS.p2SandLipDark
    SAND_COLS.pitWall  = COLS.p2SandPitWall
    SAND_COLS.dust     = COLS.p2SandDust
    SAND_COLS.crack    = COLS.p2SandCrack
  else
    -- Ensure distinct scratch tables before lerping (never mutate COLS!)
    if SAND_COLS.lipLit == COLS.p1SandLipLit or SAND_COLS.lipLit == COLS.p2SandLipLit then
      SAND_COLS.lipLit = SAND_COLS._lipLit
      SAND_COLS.lipMid = SAND_COLS._lipMid
      SAND_COLS.lipShade = SAND_COLS._lipShade
      SAND_COLS.lipDark = SAND_COLS._lipDark
      SAND_COLS.pitWall = SAND_COLS._pitWall
      SAND_COLS.dust = SAND_COLS._dust
      SAND_COLS.crack = SAND_COLS._crack
    end
    lerpColor(SAND_COLS.lipLit,   COLS.p1SandLipLit,   COLS.p2SandLipLit,   m)
    lerpColor(SAND_COLS.lipMid,   COLS.p1SandLipMid,   COLS.p2SandLipMid,   m)
    lerpColor(SAND_COLS.lipShade, COLS.p1SandLipShade, COLS.p2SandLipShade, m)
    lerpColor(SAND_COLS.lipDark,  COLS.p1SandLipDark,  COLS.p2SandLipDark,  m)
    lerpColor(SAND_COLS.pitWall,  COLS.p1SandPitWall,  COLS.p2SandPitWall,  m)
    lerpColor(SAND_COLS.dust,     COLS.p1SandDust,     COLS.p2SandDust,     m)
    lerpColor(SAND_COLS.crack,    COLS.p1SandCrack,    COLS.p2SandCrack,    m)
  end
  return SAND_COLS
end

-- Pre-save writable scratch backing tables inside SAND_COLS (zero runtime alloc)
SAND_COLS._lipLit   = SAND_COLS.lipLit
SAND_COLS._lipMid   = SAND_COLS.lipMid
SAND_COLS._lipShade = SAND_COLS.lipShade
SAND_COLS._lipDark  = SAND_COLS.lipDark
SAND_COLS._pitWall  = SAND_COLS.pitWall
SAND_COLS._dust     = SAND_COLS.dust
SAND_COLS._crack    = SAND_COLS.crack

local function fillSandGrad(gradF1, gradF2, m, cx, cy, r0, r1, rx, ry, segs)
  if m <= 0.05 then
    vg.setFillGradient(setRad(gradF1, cx, cy, r0, cx, cy, r1))
    vg.fillEllipse(cx, cy, rx, ry, 0, segs)
  elseif m >= 0.95 then
    vg.setFillGradient(setRad(gradF2, cx, cy, r0, cx, cy, r1))
    vg.fillEllipse(cx, cy, rx, ry, 0, segs)
  else
    vg.setFillGradient(setRad(gradF1, cx, cy, r0, cx, cy, r1))
    vg.fillEllipse(cx, cy, rx, ry, 0, segs)
    vg.push()
    vg.mulAlpha(m)
    vg.setFillGradient(setRad(gradF2, cx, cy, r0, cx, cy, r1))
    vg.fillEllipse(cx, cy, rx, ry, 0, segs)
    vg.pop()
  end
  vg.setFillGradient(nil)
end

local function isCraterVisible(c)
  if not c then return false end
  return (c.open or 1) > 0.02 or (c.pitRx or 0) > 1.2 or (c.slumpRx or 0) > 2.0
end

local function isCraterHoleOpen(c)
  if not c then return false end
  if c.pitRx ~= nil then
    return c.pitRx > 1.5
  end
  return (c.open or 1) > 0.02
end

local function syncCraterRenderSlot(slot, crater, segs, allowDynFallback, m)
  local maxRx = crater.rx or 68
  local maxRy = crater.ry or 28
  local op = clamp01(crater.open or 1.0)
  local pitRx, pitRy, slumpRx, slumpRy, burstE, collapseV
  if crater.pitRx ~= nil then
    pitRx = max(0, crater.pitRx)
    pitRy = max(0, (crater.pitRy ~= nil) and crater.pitRy or (pitRx * 0.42))
    slumpRx = max(pitRx, crater.slumpRx or 0)
    slumpRy = max(pitRy, (crater.slumpRy ~= nil) and crater.slumpRy or (slumpRx * 0.44))
    burstE = clamp01(crater.burstEnergy or 0)
    collapseV = clamp01(crater.collapseVel or 0)
  elseif allowDynFallback and segs then
    local tPitRx = M.computeCraterTargetAperture(segs, crater, maxRx)
    if tPitRx > 0 then
      pitRx = tPitRx
    else
      pitRx = maxRx * 0.72 * op
    end
    pitRy = pitRx * 0.42
    slumpRx = (pitRx > 0.5) and min(maxRx * 1.55, pitRx * 1.48 + 10) or 0
    slumpRy = slumpRx * 0.44
    burstE = 0.22 * op
    collapseV = 0.14 * op
  else
    pitRx = maxRx * (0.45 + 0.55 * op)
    pitRy = maxRy * (0.45 + 0.55 * op)
    slumpRx = pitRx * 1.48
    slumpRy = pitRy * 1.56
    burstE = 0.22 * op
    collapseV = 0.14 * op
  end
  slot.pitRx = pitRx
  slot.pitRy = pitRy
  slot.slumpRx = slumpRx
  slot.slumpRy = slumpRy
  slot.burstEnergy = burstE
  slot.collapseVel = collapseV
  slot.open = op
  slot.morph = m or 0
  prepareCraterSlot(slot, crater.x or 0, crater.y or 0, pitRx, pitRy, crater.pocketBot, slumpRx)
  return slot
end

local function drawCraterBermMound(cx, cy, w, h, peakOff, rot, isBack, pal)
  local hw = w * 0.5
  vg.push()
  vg.translate(cx, cy)
  vg.rotate(rot)
  POLY_PENT[1], POLY_PENT[2] = -hw, 0
  POLY_PENT[3], POLY_PENT[4] = -hw * 0.62, -h * 0.72
  POLY_PENT[5], POLY_PENT[6] =  hw * peakOff, -h
  POLY_PENT[7], POLY_PENT[8] =  hw * 0.64, -h * 0.70
  POLY_PENT[9], POLY_PENT[10] = hw, 0
  vg.setFillColor(isBack and pal.lipShade or pal.lipMid, isBack and 0.88 or 0.94)
  tracePolyN(POLY_PENT, 10)
  vg.fill()

  -- Soft shadow right facet (strictly convex triangle — zero dark 360° sticker rim!)
  POLY_TRI[1], POLY_TRI[2] = hw * peakOff, -h
  POLY_TRI[3], POLY_TRI[4] = hw * 0.64, -h * 0.70
  POLY_TRI[5], POLY_TRI[6] = hw, 0
  vg.setFillColor(pal.lipDark, isBack and 0.42 or 0.36)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  -- Sunlit ridge highlight on left-top slope only
  vg.setStrokeColor(pal.lipLit, isBack and 0.54 or 0.78)
  vg.setLineWidth(isBack and 1.2 or 1.6)
  vg.beginPath()
  vg.moveTo(-hw * 0.62, -h * 0.72)
  vg.lineTo(hw * peakOff, -h)
  vg.stroke()
  vg.pop()
end

local function drawCraterRockSlab(cx, cy, w, h, rot, isBack, pal, scale, m)
  local sc = scale or 1.0
  local sw, sh = w * sc, h * sc
  if sw < 2.2 then return end
  vg.push()
  vg.translate(cx, cy)
  vg.rotate(rot)
  local hw, hh = sw * 0.5, sh * 0.5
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
    isBack and pal.lipShade or pal.lipMid,
    POLY_TRI, 6, pal.lipDark, 0.56,
    (m >= 0.5) and P2.ink or P1.ink, max(0.8, 1.35 * sc),
    pal.lipLit, 3, 5
  )
  vg.pop()
end

local function resolveCraterDrawParams(rx, ry, open, craterOpts)
  local op = clamp01(open or ((craterOpts and craterOpts.open) or 1.0))
  if craterOpts ~= nil then
    local pitRx = max(0, craterOpts.pitRx or 0)
    local pitRy = max(0, (craterOpts.pitRy ~= nil) and craterOpts.pitRy or (pitRx * 0.42))
    local slumpRx = max(pitRx, craterOpts.slumpRx or 0)
    local slumpRy = max(pitRy, (craterOpts.slumpRy ~= nil) and craterOpts.slumpRy or (slumpRx * 0.44))
    local burstE = clamp01(craterOpts.burstEnergy or 0)
    local collapseV = clamp01(craterOpts.collapseVel or 0)
    local alphaBase = clamp01(max(pitRx / 12, slumpRx / 24, burstE * 1.2, op * 1.15))
    return pitRx, pitRy, slumpRx, slumpRy, burstE, collapseV, alphaBase, op
  end
  if op <= 0.02 then
    return 0, 0, 0, 0, 0, 0, 0, op
  end
  local sc = 0.45 + 0.55 * op
  local pitRx = rx * sc
  local pitRy = ry * sc
  return pitRx, pitRy, pitRx * 1.48, pitRy * 1.56, 0.22 * op, 0.14 * op, min(1, op * 1.15), op
end

function M.drawCraterBack(cx, cy, rx, ry, open, morph, fc, craterOpts)
  local pitRx, pitRy, slumpRx, slumpRy, burstE, collapseV, alphaBase =
    resolveCraterDrawParams(rx, ry, open, craterOpts)
  if pitRx <= 1.2 and slumpRx <= 1.8 and burstE <= 0.02 then return end

  local m = clamp01(morph or ((craterOpts and craterOpts.morph) or 0))
  local pal = resolveSandColors(m)
  local detail = not graphicsQuality.isPerformance()
  local segOuter = detail and 24 or 16
  local segGlow = detail and 16 or 12
  local slabScale = clamp01(pitRx / 52) * 0.85 + 0.15

  vg.push()
  vg.mulAlpha(alphaBase)
  vg.setLineJoin("bevel")
  vg.setLineCap("round")

  -- Layer 1: Outer sand-slump funnel (fades seamlessly to alpha 0, zero hard border)
  if slumpRx > 1.8 then
    fillSandGrad(GRADS.craterSlumpF1, GRADS.craterSlumpF2, m, cx, cy + 2, slumpRy * 0.18, slumpRx * 1.18, slumpRx * 1.18, slumpRy * 1.22, segOuter)

    -- Radial sand-slump streaks sliding inward (stronger during collapseVel > 0.1)
    local streakAlpha = clamp01(0.28 + collapseV * 0.62 + (pitRx > 4 and 0.14 or 0))
    local step = detail and 1 or 2
    vg.setLineWidth(1.5)
    for i = 1, #CRATER_SLUMP_STREAKS, step do
      local st = CRATER_SLUMP_STREAKS[i]
      local slide = (collapseV > 0.05) and ((fc * (0.018 + collapseV * 0.028) + st.phase) % 1) or 0
      local fOuter = st.r1 - slide * 0.22
      local fInner = max(0.32, st.r0 - slide * 0.26)
      local ca, sa = cos(st.a), sin(st.a)
      local r0x = max(pitRx * 0.90, slumpRx * fInner * 0.56)
      local r1x = slumpRx * fOuter
      local mid = (r0x + r1x) * 0.52
      local aMid = st.a + st.jit
      vg.setStrokeColor(st.lit and pal.lipLit or pal.crack, streakAlpha * (st.lit and 0.42 or 0.52))
      vg.beginPath()
      vg.moveTo(cx + ca * r1x, cy + sa * slumpRy * fOuter)
      vg.lineTo(cx + cos(aMid) * mid, cy + sin(aMid) * slumpRy * (fInner + fOuter) * 0.52)
      vg.lineTo(cx + ca * r0x, cy + sa * slumpRy * fInner)
      vg.stroke()
    end
  end

  -- Layer 2: Short broken radial cracks only when pit is wide enough (> 14px)
  if pitRx > 14 then
    vg.setStrokeColor(pal.crack, 0.58 * clamp01((pitRx - 14) / 28))
    vg.setLineWidth(1.5)
    vg.beginPath()
    for i = 0, 4 do
      local a = i * 1.24 + 0.34
      local ca, sa = cos(a), sin(a)
      local r0 = pitRx * 1.02
      local r1 = pitRx * (1.26 + (i % 3) * 0.14)
      local mid = (r0 + r1) * 0.52
      local j = ((i % 2 == 0) and 1 or -1) * 0.16
      vg.moveTo(cx + ca * r0, cy + sa * pitRy * 1.02)
      vg.lineTo(cx + cos(a + j) * mid, cy + sin(a + j) * pitRy * 1.22)
      vg.lineTo(cx + ca * r1, cy + sa * pitRy * 1.44)
    end
    vg.stroke()
  end

  -- Layer 3: Rear irregular organic sand mounds (replaces 9 uniform trapezoids)
  if pitRx > 4 then
    local mScale = clamp01(pitRx / 46)
    for i = 1, #CRATER_BERM_MOUNDS do
      local bm = CRATER_BERM_MOUNDS[i]
      if bm.back then
        local mw = pitRx * bm.wf * (0.85 + burstE * 0.25)
        local mh = max(4.5, (pitRy * bm.hf + 6.5 * mScale) * (0.88 + burstE * 0.36))
        local bx = cx + cos(bm.a) * pitRx * bm.rm
        local by = cy + sin(bm.a) * pitRy * bm.rm + 1.5
        drawCraterBermMound(bx, by, mw, mh, bm.peakOff, cos(bm.a) * -0.18, true, pal)
      end
    end
  end

  -- Layer 4: Conical graded pit interior (sized directly by pitRx/pitRy)
  if pitRx > 1.5 then
    fillSandGrad(GRADS.craterPit, GRADS.craterPitP2, m, cx, cy + pitRy * 0.08, pitRy * 0.08, pitRx * 1.02, pitRx * 1.02, pitRy * 1.00, segOuter)

    -- Subtle inner slumped sand wall contour lines (depth cue, no sticker border)
    if detail and pitRx > 12 then
      vg.setStrokeColor(pal.pitWall, 0.52); vg.setLineWidth(1.2)
      vg.beginPath()
      vg.ellipse(cx, cy - 1.5, pitRx * 0.86, pitRy * 0.74, 0, PI * 1.14, PI * 1.86, false, 12)
      vg.stroke()
      vg.setStrokeColor(pal.lipDark, 0.44); vg.setLineWidth(1.1)
      vg.beginPath()
      vg.ellipse(cx, cy + 1.0, pitRx * 0.64, pitRy * 0.54, 0, PI * 1.22, PI * 1.78, false, 10)
      vg.stroke()
    end

    -- Subtle deep emerald inner abyssal glint in Phase 2
    if m > 0.15 and pitRx > 10 then
      vg.push()
      vg.mulAlpha((0.14 + 0.12 * sin(fc * 0.14)) * m)
      vg.setFillGradient(setRad(GRADS.emeraldCore, cx, cy + pitRy * 0.18, 2, cx, cy + pitRy * 0.18, pitRx * 0.58))
      vg.fillEllipse(cx, cy + pitRy * 0.18, pitRx * 0.58, pitRy * 0.46, 0, segGlow)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end

  -- Layer 5: Rear rock slabs scaled proportionally to pitRx
  if pitRx > 10 then
    for i = 1, #CRATER_CHUNKS do
      local ck = CRATER_CHUNKS[i]
      if ck.back then
        drawCraterRockSlab(cx + cos(ck.a) * pitRx * ck.rm, cy + sin(ck.a) * pitRy * ck.rm, ck.w, ck.h, ck.r, true, pal, slabScale, m)
      end
    end
  end

  vg.pop()
end

function M.drawCraterFront(cx, cy, rx, ry, open, morph, fc, craterOpts)
  local pitRx, pitRy, slumpRx, slumpRy, burstE, collapseV, alphaBase =
    resolveCraterDrawParams(rx, ry, open, craterOpts)
  if pitRx <= 1.2 and slumpRx <= 1.8 and burstE <= 0.02 then return end

  local m = clamp01(morph or ((craterOpts and craterOpts.morph) or 0))
  local pal = resolveSandColors(m)
  local detail = not graphicsQuality.isPerformance()
  local slabScale = clamp01(pitRx / 52) * 0.85 + 0.15
  local segDust = detail and 16 or 12

  vg.push()
  vg.mulAlpha(alphaBase)
  vg.setLineJoin("bevel")
  vg.setLineCap("round")

  if pitRx > 1.5 then
    -- Soft outer berm contact shadow (blends smoothly without harsh edge)
    vg.setFillColor(pal.lipDark, 0.34)
    vg.beginPath()
    vg.ellipse(cx + 3, cy + 7 * slabScale + 2, pitRx * 1.18, pitRy * 1.08, 0, 0.08, PI - 0.08, false, detail and 18 or 12)
    vg.closePath()
    vg.fill()

    -- Continuous irregular front lip skirt sealing stencil seam cleanly (convex fillTrailQuad => tri == 0)
    local lx, ly = mats.POLY.LIP_X, mats.POLY.LIP_Y
    for k = 1, 10 do
      local u = (k - 1) / 9
      local ang = lerp(PI, 0, u)
      lx[k] = cx + cos(ang) * pitRx
      ly[k] = cy + sin(ang) * pitRy + (LIP_JITTER[k] or 0) * pitRy
    end
    local skirtScale = clamp01(pitRx / 44) * 0.82 + 0.18 + burstE * 0.28
    for k = 1, 9 do
      local u0 = (k - 1) / 9
      local u1 = k / 9
      local a0 = lerp(PI, 0, u0)
      local a1 = lerp(PI, 0, u1)
      local thick0 = (7.5 + sin(u0 * PI) * 8.5) * (CRATER_LIP_THICK[k] or 1.0) * skirtScale
      local thick1 = (7.5 + sin(u1 * PI) * 8.5) * (CRATER_LIP_THICK[k + 1] or 1.0) * skirtScale
      local ox0 = cx + cos(a0) * (pitRx * 1.16)
      local oy0 = ly[k] + thick0
      local ox1 = cx + cos(a1) * (pitRx * 1.16)
      local oy1 = ly[k + 1] + thick1
      vg.setFillColor((k <= 5) and pal.lipMid or pal.lipShade, 0.94)
      fillTrailQuad(lx[k], ly[k] - 1.4, lx[k + 1], ly[k + 1] - 1.4, ox1, oy1, ox0, oy0)
    end

    -- Irregular organic front sand mounds (zero uniform rim or closed black sticker outline)
    if pitRx > 4 then
      local mScale = clamp01(pitRx / 46)
      for i = 1, #CRATER_BERM_MOUNDS do
        local bm = CRATER_BERM_MOUNDS[i]
        if not bm.back then
          local mw = pitRx * bm.wf * (0.85 + burstE * 0.25)
          local mh = max(4.0, (pitRy * bm.hf + 5.5 * mScale) * (0.88 + burstE * 0.34))
          local bx = cx + cos(bm.a) * pitRx * bm.rm
          local by = cy + sin(bm.a) * pitRy * bm.rm + mh * 0.52 + 1.5
          drawCraterBermMound(bx, by, mw, mh, bm.peakOff, cos(bm.a) * 0.14, false, pal)
        end
      end
    end

    -- Broken subtle inner lip highlight + soft inner pit edge (no continuous black "manhole" ring!)
    vg.setStrokeColor(pal.pitWall, 0.68); vg.setLineWidth(1.5)
    vg.beginPath()
    vg.moveTo(lx[1], ly[1] - 1.2)
    for k = 2, 10 do vg.lineTo(lx[k], ly[k] - 1.2) end
    vg.stroke()

    vg.setStrokeColor(pal.lipLit, 0.72); vg.setLineWidth(1.9)
    vg.beginPath()
    vg.moveTo(lx[2], ly[2] - 0.1)
    for k = 3, 6 do vg.lineTo(lx[k], ly[k] - 0.1) end
    vg.stroke()

    if detail then
      vg.setStrokeColor(pal.lipLit, 0.36); vg.setLineWidth(1.4)
      vg.beginPath()
      vg.moveTo(lx[7], ly[7] + 0.3)
      vg.lineTo(lx[8], ly[8] + 0.3)
      vg.stroke()
    end

    -- Front sandstone slabs scaled proportionally to pitRx
    if pitRx > 10 then
      for i = 1, #CRATER_CHUNKS do
        local ck = CRATER_CHUNKS[i]
        if not ck.back then
          drawCraterRockSlab(cx + cos(ck.a) * pitRx * ck.rm, cy + sin(ck.a) * pitRy * ck.rm + 2.5, ck.w, ck.h, ck.r, false, pal, slabScale, m)
        end
      end
    end
  end

  -- Layer 2: Soft radial dust plumes hiding stencil seam on rupture & collapse
  local plumePower = clamp01(burstE * 0.95 + collapseV * 0.72 + clamp01(pitRx / 64) * 0.22)
  if plumePower > 0.06 then
    local baseRx = max(14, max(pitRx, slumpRx * 0.62))
    local baseRy = max(6, baseRx * 0.44)
    local puffScale = max(0.45, min(1.35, baseRx / 52 + burstE * 0.35))
    local puffStep = detail and 1 or 2
    for i = 1, #CRATER_DUST_PUFFS, puffStep do
      local pf = CRATER_DUST_PUFFS[i]
      local age = ((fc * pf.rate + pf.phase) % 1)
      local env = sin(age * PI)
      if env > 0.04 then
        local px = cx + cos(pf.a) * baseRx * pf.rm * (0.94 + age * 0.20)
        local py = cy + sin(pf.a) * baseRy * pf.rm - (pf.lift + age * 14 * (0.5 + burstE)) * puffScale
        local prx = pf.rx * puffScale * (0.84 + age * 0.36)
        local pry = pf.ry * puffScale * (0.80 + age * 0.32)
        vg.push()
        vg.mulAlpha(plumePower * env * (pf.front and 0.62 or 0.42))
        fillSandGrad(GRADS.craterDustPlumeF1, GRADS.craterDustPlumeF2, m, px, py, 2, prx, prx, pry, segDust)
        vg.pop()
      end
    end
  end

  -- Layer 3: Dynamic sand grains (parabolic spray on burst, inward slide on collapse)
  local grainActive = (burstE > 0.06 or collapseV > 0.06 or pitRx > 10)
  if grainActive then
    local grainStep = detail and 1 or 2
    if burstE >= collapseV then
      local sprayScale = max(0.35, min(1.30, (pitRx / 50) * 0.72 + burstE * 0.62))
      local gAlpha = clamp01(0.35 + burstE * 0.65)
      for i = 1, #CREST_DEBRIS, grainStep do
        local d = CREST_DEBRIS[i]
        local age = ((fc * d.rate + d.phase) % 1)
        local px = cx + (d.x / 30) * max(12, pitRx * 0.92) + d.drift * age * sprayScale
        local py = cy + pitRy * 0.25 - sin(age * PI) * (d.h * 0.95 * sprayScale)
        local sz = d.sz * (1.05 - age * 0.50) * max(0.55, sprayScale)
        if m > 0.25 and i % 4 == 0 then
          vg.setFillColor(P2.emeraldBright, (1 - age) * 0.68 * m)
        else
          vg.setFillColor(d.dark and pal.lipShade or pal.dust, (1 - age * 0.72) * 0.88 * gAlpha)
        end
        vg.fillCircle(px, py, max(0.9, sz), 6)
      end
    else
      local slideAlpha = clamp01(0.34 + collapseV * 0.62)
      local outerR = max(pitRx + 12, slumpRx * 0.96)
      local innerR = max(2, pitRx * 0.45)
      for i = 1, #CREST_DEBRIS, grainStep do
        local d = CREST_DEBRIS[i]
        local age = ((fc * d.rate * 0.85 + d.phase) % 1)
        local ang = ((i - 1) / #CREST_DEBRIS) * TAU + 0.18
        local rNow = lerp(outerR, innerR, age * age)
        local px = cx + cos(ang) * rNow
        local py = cy + sin(ang) * (rNow * 0.44) + age * 2.5
        local sz = max(0.9, d.sz * 0.72 * (1.0 - age * 0.35))
        vg.setFillColor(d.dark and pal.lipShade or pal.dust, (1 - age * 0.65) * 0.84 * slideAlpha)
        vg.fillCircle(px, py, sz, 6)
      end
    end
  end

  vg.pop()
end

-- ============================================================================
-- 3. Seismic Subterranean Burrow Crest (3-Wave Dune Cascade & Curved Sand Trench)
-- ============================================================================
local function tiltFromAngle(ang, maxTilt)
  return sin(ang or 0) * maxTilt
end
M.tiltFromAngle = tiltFromAngle

local TRAIL_CAP = 28
local TRAIL_BUF = {
  px = {}, py = {}, r = {}, u = {}, dist = {}, age = {},
  lx = {}, ly = {}, rx = {}, ry = {},
  blx = {}, bly = {}, brx = {}, bry = {},
  olx = {}, oly = {}, orx = {}, ory = {},
}
for i = 1, TRAIL_CAP do
  TRAIL_BUF.px[i], TRAIL_BUF.py[i], TRAIL_BUF.r[i], TRAIL_BUF.u[i] = 0, 0, 24, 0
  TRAIL_BUF.dist[i], TRAIL_BUF.age[i] = 0, 0
  TRAIL_BUF.lx[i], TRAIL_BUF.ly[i], TRAIL_BUF.rx[i], TRAIL_BUF.ry[i] = 0, 0, 0, 0
  TRAIL_BUF.blx[i], TRAIL_BUF.bly[i], TRAIL_BUF.brx[i], TRAIL_BUF.bry[i] = 0, 0, 0, 0
  TRAIL_BUF.olx[i], TRAIL_BUF.oly[i], TRAIL_BUF.orx[i], TRAIL_BUF.ory[i] = 0, 0, 0, 0
end

local function sampleTrailBack(bpx, bpy, bdist, n, targetDist, cx, cy, ca, sa)
  if n < 2 or targetDist <= 0.1 then
    return cx - ca * targetDist, cy - sa * targetDist * 0.74, ca, sa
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
  -- Smooth extrapolation along oldest recorded segment if trail shorter than targetDist
  local dx = bpx[2] - bpx[1]
  local dy = bpy[2] - bpy[1]
  local dlen = sqrt(dx * dx + dy * dy)
  local tx, ty
  if dlen > 1e-4 then
    tx, ty = dx / dlen, dy / dlen
  else
    tx, ty = ca, sa
  end
  local extra = targetDist - bdist[1]
  return bpx[1] - tx * extra, bpy[1] - ty * extra, tx, ty
end

-- Strictly convex sculpted sand crest ridge (zero floating black tent lines!)
local function drawDuneCrestFacet(cx, cy, w, h, peakOff, rot, pal, m, detail)
  local hw = w * 0.5
  vg.push()
  vg.translate(cx, cy)
  vg.rotate(rot)
  POLY_PENT[1], POLY_PENT[2] = -hw, h * 0.32
  POLY_PENT[3], POLY_PENT[4] = -hw * 0.62, -h * 0.48
  POLY_PENT[5], POLY_PENT[6] =  hw * peakOff, -h
  POLY_PENT[7], POLY_PENT[8] =  hw * 0.66, -h * 0.42
  POLY_PENT[9], POLY_PENT[10] = hw, h * 0.30
  vg.setFillColor(pal.lipMid, 0.94)
  tracePolyN(POLY_PENT, 10)
  vg.fill()

  -- Broad sunlit left slope catching desert sun
  POLY_TRI[1], POLY_TRI[2] = -hw, h * 0.32
  POLY_TRI[3], POLY_TRI[4] = -hw * 0.62, -h * 0.48
  POLY_TRI[5], POLY_TRI[6] =  hw * peakOff, -h
  vg.setFillColor(pal.lipLit, 0.88)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  -- Deep umber shaded right slope carving 3D dune volume against floor
  POLY_TRI[1], POLY_TRI[2] = hw * peakOff, -h
  POLY_TRI[3], POLY_TRI[4] = hw * 0.66, -h * 0.42
  POLY_TRI[5], POLY_TRI[6] = hw, h * 0.30
  vg.setFillColor(pal.lipDark, 0.68)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  -- Soft sand-shadow ridge line (NOT harsh black sticker ink!)
  vg.setStrokeColor(pal.lipDark, 0.52)
  vg.setLineWidth(detail and 1.4 or 1.1)
  vg.beginPath()
  vg.moveTo(-hw * 0.58, -h * 0.44)
  vg.lineTo(hw * peakOff, -h)
  vg.lineTo(hw * 0.62, -h * 0.38)
  vg.stroke()

  -- Warm sunlit sand rim highlight on windward slope
  vg.setStrokeColor(pal.dust, 0.78)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(-hw * 0.70, -h * 0.28)
  vg.lineTo(-hw * 0.54, -h * 0.48)
  vg.lineTo(hw * peakOff, -h + 0.8)
  vg.stroke()

  -- Subtle emerald fracture tucked inside crest on Phase 2
  if m > 0.20 then
    vg.setStrokeColor(P2.emeraldBright, 0.64 * m)
    vg.setLineWidth(1.2)
    vg.beginPath()
    vg.moveTo(hw * peakOff * 0.4, -h * 0.14)
    vg.lineTo(hw * peakOff, -h * 0.82)
    vg.stroke()
  end
  vg.pop()
end

local function drawDuneWave(wx, wy, wtx, wty, wLen, wWid, lift, pulse, waveIdx, pal, m, detail)
  local wAng = atan2(wty, wtx)
  local wnx, wny = -wty, wtx
  local ySc = 0.74
  local segE = detail and 20 or 12
  local effLift = lift + pulse * 2.8
  local effRx = wLen * 0.56
  local effRy = wWid * 0.58

  -- 1. Rich talus shadow dissolving cleanly to alpha 0 into arena sand
  vg.push()
  vg.mulAlpha(waveIdx == 1 and 0.96 or (waveIdx == 2 and 0.84 or 0.70))
  fillSandGrad(GRADS.duneWaveShadeF1, GRADS.duneWaveShadeF2, m, wx + 4, wy + 8, 4, max(effRx, effRy) * 1.22, effRx * 1.22, effRy * 1.16, segE)
  vg.pop()

  -- 2. Raised sculpted sandy mound displaced upward in -Y (2.5D) — zero closed border!
  local mx = wx + wtx * 3.0
  local my = wy + wty * 3.0 * ySc - effLift * 0.50
  vg.push()
  vg.mulAlpha(waveIdx == 1 and 0.98 or (waveIdx == 2 and 0.90 or 0.78))
  fillSandGrad(GRADS.duneWaveLitF1, GRADS.duneWaveLitF2, m, mx, my, 3, effRx * 0.98, effRx * 0.98, effRy * 0.94, segE)
  vg.pop()

  -- 3. Soft broad sculpted crest mounds crowning the dune wave (zero floating roofs!)
  local facetCount = (waveIdx == 1) and 3 or 2
  for k = 1, facetCount do
    local offN = (facetCount == 3) and ((k - 2) * (wWid * 0.23)) or ((k == 1 and -1 or 1) * (wWid * 0.17))
    local offF = (waveIdx == 1) and ((k == 2) and 6 or -6) or ((k == 1) and 4 or -5)
    local fx = mx + wtx * offF + wnx * offN
    local fy = my + (wty * offF + wny * offN) * ySc + 1.5
    local fw = (waveIdx == 1) and ((k == 2) and 46 or 34) or ((waveIdx == 2) and 38 or 28)
    local fh = (waveIdx == 1) and ((k == 2) and 17 or 12) or ((waveIdx == 2) and 13 or 9)
    local peakOff = ((k + waveIdx) % 2 == 0) and -0.18 or 0.16
    local fRot = tiltFromAngle(wAng, 0.16) + (k - 1.5) * 0.06
    drawDuneCrestFacet(fx, fy, fw, fh, peakOff, fRot, pal, m, detail)
  end

  -- 4. Subtle internal sand fracture tucked across the dune brow (+ restrained P2 emerald glint)
  local c0x = mx - wnx * (wWid * 0.28)
  local c0y = my - wny * (wWid * 0.28) * ySc + 3
  local c1x = mx + wtx * 5
  local c1y = my + wty * 5 * ySc - 1
  local c2x = mx + wnx * (wWid * 0.24)
  local c2y = my + wny * (wWid * 0.24) * ySc + 4
  vg.setStrokeColor(pal.crack, 0.46); vg.setLineWidth(1.6)
  vg.beginPath(); vg.moveTo(c0x, c0y); vg.lineTo(c1x, c1y); vg.lineTo(c2x, c2y); vg.stroke()
  if m > 0.20 then
    vg.setStrokeColor(P2.emeraldBright, 0.62 * m); vg.setLineWidth(1.1)
    vg.beginPath(); vg.moveTo(c0x, c0y); vg.lineTo(c1x, c1y); vg.lineTo(c2x, c2y); vg.stroke()
  end
end

local function drawBurrowSpine(sx, sy, wtx, wty, h, hw, popAmt, m, inkCol, pal)
  local curH = h * (0.48 + 0.52 * popAmt)
  if curH < 5 then return end
  local tipX = sx - wtx * (curH * 0.44)
  local tipY = sy - curH - wty * 2.5

  -- Recessed dark sand pocket + curved displaced sand collar embedding the spine firmly
  vg.setFillColor(pal.lipDark, 0.58)
  vg.fillEllipse(sx, sy + 2.0, hw * 1.48, max(2.6, hw * 0.54), 0, 10)
  vg.setFillColor(pal.crack, 0.72)
  vg.fillEllipse(sx, sy + 1.4, hw * 1.15, max(2.0, hw * 0.36), 0, 8)

  -- Bone spine blade swept backward like a sand-leviathan dorsal fin (strictly convex triangle)
  POLY_TRI[1], POLY_TRI[2] = sx - hw, sy + 1.5
  POLY_TRI[3], POLY_TRI[4] = tipX, tipY
  POLY_TRI[5], POLY_TRI[6] = sx + hw, sy + 1.5
  vg.setFillColor((m >= 0.5) and P2.boneLit or P1.spineLit)
  tracePolyN(POLY_TRI, 6); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = tipX, tipY
  POLY_TRI[3], POLY_TRI[4] = sx + hw, sy + 1.5
  POLY_TRI[5], POLY_TRI[6] = sx + 0.6, sy + 1.5
  vg.setFillColor((m >= 0.5) and P2.boneShade or P1.spineShade)
  tracePolyN(POLY_TRI, 6); vg.fill()

  -- Crisp ink on protruding fin edges only (base stays buried in sand collar)
  vg.setStrokeColor(inkCol, 0.86); vg.setLineWidth(1.4)
  vg.beginPath()
  vg.moveTo(sx - hw, sy + 1.0)
  vg.lineTo(tipX, tipY)
  vg.lineTo(sx + hw, sy + 1.0)
  vg.stroke()

  -- Small displaced sand lip overlapping spine base (grounds it physically into dune!)
  vg.setFillColor(pal.lipMid, 0.92)
  vg.fillEllipse(sx + 1, sy + 3.0, hw * 1.38, max(2.2, hw * 0.42), 0, 8)
  vg.setStrokeColor(pal.lipLit, 0.74); vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(sx - hw * 1.1, sy + 2.2)
  vg.lineTo(sx + hw * 0.55, sy + 1.8)
  vg.stroke()

  if m > 0.25 then
    local fTipX = lerp(sx, tipX, 0.64)
    local fTipY = lerp(sy, tipY, 0.64)
    vg.setStrokeColor(P2.emeraldBright, 0.88 * m); vg.setLineWidth(1.4)
    vg.beginPath(); vg.moveTo(sx, sy + 0.6); vg.lineTo(fTipX, fTipY); vg.stroke()
    vg.setStrokeColor(P2.emeraldCore, 0.80 * m); vg.setLineWidth(0.6)
    vg.beginPath(); vg.moveTo(sx, sy + 0.4); vg.lineTo(fTipX, fTipY); vg.stroke()
  end
end

function M.drawSubterraneanCrest(cx, cy, angle, morph, fc, trailPts, trailCount)
  local m = clamp01(morph or 0)
  local pal = resolveSandColors(m)
  local inkCol = (m >= 0.5) and P2.ink or P1.ink
  local detail = not graphicsQuality.isPerformance()
  local ang = angle or 0
  local ca, sa = cos(ang), sin(ang)
  local nx, ny = -sa, ca
  local ySc = 0.74

  local bpx, bpy, br, bu, bdist, bage =
    TRAIL_BUF.px, TRAIL_BUF.py, TRAIL_BUF.r, TRAIL_BUF.u, TRAIL_BUF.dist, TRAIL_BUF.age
  local n = 0

  -- Build cleaned curved trail polyline up to prow
  if trailPts and trailCount and trailCount >= 2 then
    local endX = cx - ca * 10
    local endY = cy - sa * 7
    local rawCount = min(trailCount, TRAIL_CAP - 1)
    local lastKept = rawCount
    for i = rawCount, 1, -1 do
      local pt = trailPts[i]
      if pt then
        local dcx = pt.x - cx
        local dcy = pt.y - cy
        if (dcx * dcx + dcy * dcy) < 1296 then -- 36^2
          local fwd = (pt.x - endX) * ca + (pt.y - endY) * sa
          if fwd >= -1.5 then
            lastKept = i - 1
          else
            break
          end
        else
          break
        end
      else
        lastKept = i - 1
      end
    end

    for i = 1, lastKept do
      local pt = trailPts[i]
      if pt then
        if n == 0 then
          n = 1
          bpx[1], bpy[1], br[1], bage[1] = pt.x, pt.y, pt.r or 0, pt.age or 0
        else
          local dx = pt.x - bpx[n]
          local dy = pt.y - bpy[n]
          if (dx * dx + dy * dy) >= 2.25 then
            n = n + 1
            bpx[n], bpy[n], br[n], bage[n] = pt.x, pt.y, pt.r or 0, pt.age or 0
          end
        end
      end
    end
    if n >= 1 then
      local ex = endX - bpx[n]
      local ey = endY - bpy[n]
      if (ex * ex + ey * ey) > 2.25 then
        n = n + 1
      end
      bpx[n], bpy[n], br[n], bage[n] = endX, endY, 46, 0
    end
  end

  if n >= 2 then
    bdist[n] = 0
    for i = n - 1, 1, -1 do
      local dx = bpx[i + 1] - bpx[i]
      local dy = bpy[i + 1] - bpy[i]
      bdist[i] = bdist[i + 1] + sqrt(dx * dx + dy * dy)
    end
  end

  -- ==========================================================================
  -- LAYER 1: Wide Organic Sand Trench (zero closed dark outline!)
  -- ==========================================================================
  if n >= 2 then
    local lx, ly, rx, ry = TRAIL_BUF.lx, TRAIL_BUF.ly, TRAIL_BUF.rx, TRAIL_BUF.ry
    local blx, bly, brx, bry = TRAIL_BUF.blx, TRAIL_BUF.bly, TRAIL_BUF.brx, TRAIL_BUF.bry
    local olx, oly, orx, ory = TRAIL_BUF.olx, TRAIL_BUF.oly, TRAIL_BUF.orx, TRAIL_BUF.ory
    local invDen = 1 / (n - 1)
    local sumL, sumR = 0, 0
    for i = 1, n do
      local u = (i - 1) * invDen
      bu[i] = u
      local dx, dy
      if i == 1 then
        dx, dy = bpx[2] - bpx[1], bpy[2] - bpy[1]
      elseif i == n then
        dx = (bpx[n] - bpx[n - 1]) * 0.65 + ca * 12
        dy = (bpy[n] - bpy[n - 1]) * 0.65 + sa * 12
      else
        dx, dy = bpx[i + 1] - bpx[i - 1], bpy[i + 1] - bpy[i - 1]
      end
      local dlen = sqrt(dx * dx + dy * dy)
      local tx, ty
      if dlen > 1e-4 then
        tx, ty = dx / dlen, dy / dlen
      else
        tx, ty = ca, sa
      end
      local tnx, tny = -ty, tx
      local baseR = (br[i] > 0) and max(br[i], lerp(16, 46, u)) or lerp(16, 46, u)
      local halfW = baseR * (0.68 + 0.32 * u)
      local bumpL = 1.0 + 0.14 * sin(i * 1.7 + 1.1)
      local bumpR = 1.0 + 0.14 * sin(i * 1.7 - 1.1)
      local outWL = halfW * 1.32 * bumpL
      local outWR = halfW * 1.32 * bumpR
      local rimWL = halfW * 0.94 * bumpL
      local rimWR = halfW * 0.94 * bumpR
      local bedW  = halfW * 0.56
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
    local litX, litY = litIsL and lx or rx, litIsL and ly or ry
    local shX, shY   = litIsL and rx or lx, litIsL and ry or ly
    local oLitX, oLitY = litIsL and olx or orx, litIsL and oly or ory
    local oShX, oShY   = litIsL and orx or olx, litIsL and ory or oly

    vg.push()
    vg.setLineJoin("round")
    vg.setLineCap("round")

    -- Outer diffuse disturbed sand shoulders (zero black border!)
    for i = 1, n - 1 do
      local uMid = (bu[i] + bu[i + 1]) * 0.5
      local ageFade = clamp01(1.0 - max(0, (bage[i] or 0) - 24) / 85)
      local fade = (0.24 + 0.76 * uMid) * ageFade
      vg.setFillColor(pal.lipMid, 0.34 * fade)
      fillTrailQuad(oLitX[i], oLitY[i], oLitX[i + 1], oLitY[i + 1], litX[i + 1], litY[i + 1], litX[i], litY[i])
      vg.setFillColor(pal.lipShade, 0.38 * fade)
      fillTrailQuad(shX[i], shY[i], shX[i + 1], shY[i + 1], oShX[i + 1], oShY[i + 1], oShX[i], oShY[i])
    end

    -- Inner sloped trench walls & deeper central bed depression
    for i = 1, n - 1 do
      local uMid = (bu[i] + bu[i + 1]) * 0.5
      local ageFade = clamp01(1.0 - max(0, (bage[i] or 0) - 24) / 85)
      local fade = (0.26 + 0.74 * uMid) * ageFade
      vg.setFillColor(pal.lipLit, 0.50 * fade)
      fillTrailQuad(litX[i], litY[i], litX[i + 1], litY[i + 1], blx[i + 1], bly[i + 1], blx[i], bly[i])
      vg.setFillColor(pal.lipShade, 0.52 * fade)
      fillTrailQuad(brx[i], bry[i], brx[i + 1], bry[i + 1], shX[i + 1], shY[i + 1], shX[i], shY[i])
      vg.setFillColor(pal.lipDark, 0.56 * fade)
      fillTrailQuad(blx[i], bly[i], blx[i + 1], bly[i + 1], brx[i + 1], bry[i + 1], brx[i], bry[i])
    end

    -- Scattered loose sand mounds & pebbles breaking up side rims
    local stepRim = detail and 2 or 3
    for i = 2, n - 1, stepRim do
      local u = bu[i]
      local ageFade = clamp01(1.0 - max(0, (bage[i] or 0) - 24) / 85)
      local fade = (0.25 + 0.75 * u) * ageFade
      local rDot = 2.6 + u * 3.8
      vg.setFillColor(pal.dust, 0.44 * fade)
      vg.fillCircle(litX[i], litY[i] - 1.2, rDot, 6)
      vg.setFillColor(pal.lipDark, 0.42 * fade)
      vg.fillCircle(shX[i], shY[i] + 1.0, rDot * 0.92, 6)
    end

    -- Discontinuous central seismic fractures (+ restrained P2 emerald glints)
    for i = 1, n - 1 do
      if (i % 3 ~= 0) or i == n - 1 then
        local uMid = (bu[i] + bu[i + 1]) * 0.5
        local ageFade = clamp01(1.0 - max(0, (bage[i] or 0) - 24) / 85)
        local fade = (0.26 + 0.74 * uMid) * ageFade
        local jit0 = sin(i * 2.3) * 2.8
        local jit1 = sin((i + 1) * 2.3) * 2.8
        vg.setStrokeColor(pal.crack, 0.68 * fade)
        vg.setLineWidth(1.6 + uMid * 2.4)
        vg.beginPath()
        vg.moveTo(bpx[i] + jit0, bpy[i])
        vg.lineTo(bpx[i + 1] + jit1, bpy[i + 1])
        vg.stroke()

        if m > 0.20 and (i % 2 == 1) then
          vg.setStrokeColor(P2.emeraldBright, 0.56 * m * fade)
          vg.setLineWidth(0.9 + uMid * 1.1)
          vg.beginPath()
          vg.moveTo(bpx[i] + jit0, bpy[i])
          vg.lineTo(bpx[i + 1] + jit1, bpy[i + 1])
          vg.stroke()
        end
      end
    end

    vg.pop()
  end

  -- ==========================================================================
  -- LAYER 2: 3 Cascading Dune Waves Following the Real Curve (~190-230px total)
  -- ==========================================================================
  local shakeX = sin(fc * 1.9) * 1.8
  local shakeY = cos(fc * 2.3) * 1.2
  local mx, my = cx + shakeX, cy + shakeY

  local w3x, w3y, w3tx, w3ty = sampleTrailBack(bpx, bpy, bdist, n, 104, cx, cy, ca, sa)
  local w2x, w2y, w2tx, w2ty = sampleTrailBack(bpx, bpy, bdist, n, 54, cx, cy, ca, sa)

  local pulse3 = sin(fc * 0.24 - 2.2)
  local pulse2 = sin(fc * 0.24 - 1.1)
  local pulse1 = sin(fc * 0.24)

  drawDuneWave(w3x, w3y, w3tx, w3ty, 58, 50, 15, pulse3, 3, pal, m, detail)
  drawDuneWave(w2x, w2y, w2tx, w2ty, 78, 68, 22, pulse2, 2, pal, m, detail)
  drawDuneWave(mx,  my,  ca,   sa,   96, 84, 28, pulse1, 1, pal, m, detail)

  -- ==========================================================================
  -- LAYER 3: 5 Dorsal Spines Distributed Across All 3 Dune Waves (1 + 2 + 2)
  -- ==========================================================================
  -- Wave 3 rear spine (unmistakable colossal segmented body beneath sand!)
  do
    local pop3 = 0.45 + 0.55 * sin(fc * 0.26 - 4.2)
    drawBurrowSpine(w3x, w3y - 6, w3tx, w3ty, 16, 4.8, pop3, m, inkCol, pal)
  end
  -- Wave 2 mid spines
  for sIdx = 1, 2 do
    local fwd = (sIdx == 1) and -12 or 12
    local lat = (sIdx == 1) and -2 or 2
    local sx = w2x + w2tx * fwd - w2ty * lat
    local sy = w2y + (w2ty * fwd + w2tx * lat) * ySc - 9
    local pop = 0.55 + 0.45 * sin(fc * 0.26 - (4.0 - sIdx * 0.85))
    drawBurrowSpine(sx, sy, w2tx, w2ty, (sIdx == 1) and 19 or 22, (sIdx == 1) and 5.4 or 6.0, pop, m, inkCol, pal)
  end
  -- Wave 1 prow spines
  for sIdx = 1, 2 do
    local fwd = (sIdx == 1) and -10 or 14
    local lat = (sIdx == 1) and 2 or -2
    local sx = mx + ca * fwd + nx * lat
    local sy = my + (sa * fwd + ny * lat) * ySc - 12
    local pop = 0.55 + 0.45 * sin(fc * 0.26 - (1.8 - sIdx * 0.85))
    local spH = (sIdx == 1) and 25 or 21
    local spW = (sIdx == 1) and 6.8 or 5.8
    drawBurrowSpine(sx, sy, ca, sa, spH, spW, pop, m, inkCol, pal)
  end

  -- ==========================================================================
  -- LAYER 4: Subtle Open Seismic Arcs, Prow Dust Curtain & 14 Flank Clods
  -- ==========================================================================
  local arcSteps = detail and 10 or 6
  vg.push()
  vg.setLineCap("round")
  for aIdx = 0, 1 do
    local rip = (fc * 0.048 + aIdx * 0.5) % 1
    local rArc = 38 + rip * 44
    local ax = cx + ca * (14 + rip * 18)
    local ay = cy + sa * (10 + rip * 14)
    local alpha = (1 - rip) * 0.48
    vg.setStrokeColor(pal.dust, alpha)
    vg.setLineWidth(lerp(2.2, 0.8, rip))
    vg.beginPath()
    for stp = 0, arcSteps do
      local a = ang - 0.90 + (stp / arcSteps) * 1.80
      local px = ax + cos(a) * rArc
      local py = ay + sin(a) * rArc * ySc
      if stp == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.stroke()
    if m > 0.25 then
      vg.setStrokeColor(P2.emeraldBright, alpha * 0.44 * m)
      vg.setLineWidth(1.0)
      vg.stroke()
    end
  end
  vg.pop()

  -- Soft prow & flank dust clouds (zero hard edges)
  local segDust = detail and 14 or 10
  for i = 1, #SUB_DUST_PUFFS, detail and 1 or 2 do
    local pf = SUB_DUST_PUFFS[i]
    local age = ((fc * pf.rate + pf.phase) % 1)
    local env = sin(age * PI)
    if env > 0.05 then
      local lat = pf.side * (pf.lat + age * 14)
      local px = mx + ca * pf.fwd + nx * lat
      local py = my + (sa * pf.fwd + ny * lat) * ySc - (pf.lift + age * 12)
      local prx = pf.rx * (0.78 + age * 0.36)
      local pry = pf.ry * (0.78 + age * 0.30)
      vg.push()
      vg.mulAlpha(env * 0.56)
      fillSandGrad(GRADS.duneDustCloudF1, GRADS.duneDustCloudF2, m, px, py, 2, prx, prx, pry, segDust)
      vg.pop()
    end
  end

  -- 14 leaping/rolling earthy sandstone clods spraying outward along flanks (±perp, no sticker stroke!)
  for i = 1, #SUB_CLODS, detail and 1 or 2 do
    local c = SUB_CLODS[i]
    local age = ((fc * c.rate + c.phase) % 1)
    local lat = c.side * (16 + c.spread * age)
    local px = mx + ca * (c.fwd - age * 14) + nx * lat
    local py = my + (sa * (c.fwd - age * 14) + ny * lat) * ySc - sin(age * PI) * c.h
    local sz = c.sz * (1.05 - age * 0.42)
    local alpha = (1 - age * 0.65) * 0.88
    if m > 0.25 and i % 4 == 0 then
      vg.setFillColor(P2.emeraldBright, alpha * 0.82 * m)
      vg.fillCircle(px, py, max(1.1, sz * 0.64), 6)
    else
      vg.push()
      vg.translate(px, py)
      vg.rotate(c.rot * age * 2.2)
      POLY_TRI[1], POLY_TRI[2] = -sz, sz * 0.62
      POLY_TRI[3], POLY_TRI[4] = -sz * 0.2, -sz * 0.80
      POLY_TRI[5], POLY_TRI[6] = sz * 0.90, sz * 0.40
      vg.setFillColor(c.dark and pal.lipDark or pal.lipMid, alpha)
      tracePolyN(POLY_TRI, 6); vg.fill()
      vg.setStrokeColor(pal.lipLit, alpha * 0.48); vg.setLineWidth(0.75)
      vg.beginPath()
      vg.moveTo(-sz * 0.9, sz * 0.55)
      vg.lineTo(-sz * 0.2, -sz * 0.78)
      vg.stroke()
      vg.pop()
    end
  end
end

-- Discreet subterranean approach ripple used in Apophis SPAWN_INTRO Act 0 (zero-GC, zero triangulate).
-- Scales progressively from a shallow sand furrow with zero spines to a 2-wave wake with brief fin peeks.
function M.drawSubtleApproachCrest(cx, cy, angle, intensity, fc, trailPts, trailCount, sinkAlpha)
  local sAlpha = (sinkAlpha == nil) and 1.0 or clamp01(sinkAlpha)
  if sAlpha <= 0.01 then return end
  local inten = clamp01(intensity or 0)
  local pal = resolveSandColors(0)
  local inkCol = P1.ink
  local detail = not graphicsQuality.isPerformance()
  local ang = angle or 0
  local ca, sa = cos(ang), sin(ang)
  local nx, ny = -sa, ca
  local ySc = 0.74

  local bpx, bpy, br, bu, bdist, bage =
    TRAIL_BUF.px, TRAIL_BUF.py, TRAIL_BUF.r, TRAIL_BUF.u, TRAIL_BUF.dist, TRAIL_BUF.age
  local n = 0

  if trailPts and trailCount and trailCount >= 2 then
    local endX = cx - ca * 6
    local endY = cy - sa * 4
    local rawCount = min(trailCount, TRAIL_CAP - 1)
    local lastKept = rawCount
    for i = rawCount, 1, -1 do
      local pt = trailPts[i]
      if pt then
        local dcx = pt.x - cx
        local dcy = pt.y - cy
        if (dcx * dcx + dcy * dcy) < 1296 then
          local fwd = (pt.x - endX) * ca + (pt.y - endY) * sa
          if fwd >= -1.5 then
            lastKept = i - 1
          else
            break
          end
        else
          break
        end
      else
        lastKept = i - 1
      end
    end
    for i = 1, lastKept do
      local pt = trailPts[i]
      if pt then
        if n == 0 then
          n = 1
          bpx[1], bpy[1], br[1], bage[1] = pt.x, pt.y, pt.r or 0, pt.age or 0
        else
          local dx = pt.x - bpx[n]
          local dy = pt.y - bpy[n]
          if (dx * dx + dy * dy) >= 2.25 then
            n = n + 1
            bpx[n], bpy[n], br[n], bage[n] = pt.x, pt.y, pt.r or 0, pt.age or 0
          end
        end
      end
    end
    if n >= 1 then
      local ex = endX - bpx[n]
      local ey = endY - bpy[n]
      if (ex * ex + ey * ey) > 2.25 then
        n = n + 1
      end
      bpx[n], bpy[n], br[n], bage[n] = endX, endY, lerp(14, 32, inten), 0
    end
  end

  if n >= 2 then
    bdist[n] = 0
    for i = n - 1, 1, -1 do
      local dx = bpx[i + 1] - bpx[i]
      local dy = bpy[i + 1] - bpy[i]
      bdist[i] = bdist[i + 1] + sqrt(dx * dx + dy * dy)
    end
  end

  vg.push()
  if sAlpha < 0.999 then vg.mulAlpha(sAlpha) end

  -- Layer 1: Shallow progressive sand furrow (subtle wide-soft shoulders, zero harsh black border)
  if n >= 2 then
    local lx, ly, rx, ry = TRAIL_BUF.lx, TRAIL_BUF.ly, TRAIL_BUF.rx, TRAIL_BUF.ry
    local blx, bly, brx, bry = TRAIL_BUF.blx, TRAIL_BUF.bly, TRAIL_BUF.brx, TRAIL_BUF.bry
    local olx, oly, orx, ory = TRAIL_BUF.olx, TRAIL_BUF.oly, TRAIL_BUF.orx, TRAIL_BUF.ory
    local invDen = 1 / (n - 1)
    local sumL, sumR = 0, 0
    local maxW = lerp(12, 34, inten)
    for i = 1, n do
      local u = (i - 1) * invDen
      bu[i] = u
      local dx, dy
      if i == 1 then
        dx, dy = bpx[2] - bpx[1], bpy[2] - bpy[1]
      elseif i == n then
        dx = (bpx[n] - bpx[n - 1]) * 0.65 + ca * 10
        dy = (bpy[n] - bpy[n - 1]) * 0.65 + sa * 10
      else
        dx, dy = bpx[i + 1] - bpx[i - 1], bpy[i + 1] - bpy[i - 1]
      end
      local dlen = sqrt(dx * dx + dy * dy)
      local tx, ty = (dlen > 1e-4) and (dx / dlen) or ca, (dlen > 1e-4) and (dy / dlen) or sa
      local tnx, tny = -ty, tx
      local halfW = maxW * (0.55 + 0.45 * u)
      local bumpL = 1.0 + 0.12 * sin(i * 1.9 + 0.8)
      local bumpR = 1.0 + 0.12 * sin(i * 1.9 - 0.8)
      local outWL = halfW * 1.30 * bumpL
      local outWR = halfW * 1.30 * bumpR
      local rimWL = halfW * 0.90 * bumpL
      local rimWR = halfW * 0.90 * bumpR
      local bedW = halfW * 0.52
      olx[i] = bpx[i] + tnx * outWL; oly[i] = bpy[i] + tny * outWL
      orx[i] = bpx[i] - tnx * outWR; ory[i] = bpy[i] - tny * outWR
      lx[i]  = bpx[i] + tnx * rimWL; ly[i]  = bpy[i] + tny * rimWL
      rx[i]  = bpx[i] - tnx * rimWR; ry[i]  = bpy[i] - tny * rimWR
      blx[i] = bpx[i] + tnx * bedW;  bly[i] = bpy[i] + tny * bedW
      brx[i] = bpx[i] - tnx * bedW;  bry[i] = bpy[i] - tny * bedW
      sumL = sumL + (lx[i] + ly[i])
      sumR = sumR + (rx[i] + ry[i])
    end

    local litIsL = (sumL <= sumR)
    local litX, litY = litIsL and lx or rx, litIsL and ly or ry
    local shX, shY   = litIsL and rx or lx, litIsL and ry or ly
    local oLitX, oLitY = litIsL and olx or orx, litIsL and oly or ory
    local oShX, oShY   = litIsL and orx or olx, litIsL and ory or oly
    local shAlpha = lerp(0.18, 0.36, inten)
    local bedAlpha = lerp(0.22, 0.44, inten)

    vg.setLineJoin("round")
    vg.setLineCap("round")
    for i = 1, n - 1 do
      local uMid = (bu[i] + bu[i + 1]) * 0.5
      local fade = 0.22 + 0.78 * uMid
      vg.setFillColor(pal.lipMid, shAlpha * fade)
      fillTrailQuad(oLitX[i], oLitY[i], oLitX[i + 1], oLitY[i + 1], litX[i + 1], litY[i + 1], litX[i], litY[i])
      vg.setFillColor(pal.lipShade, shAlpha * 1.06 * fade)
      fillTrailQuad(shX[i], shY[i], shX[i + 1], shY[i + 1], oShX[i + 1], oShY[i + 1], oShX[i], oShY[i])
      vg.setFillColor(pal.lipLit, lerp(0.20, 0.40, inten) * fade)
      fillTrailQuad(litX[i], litY[i], litX[i + 1], litY[i + 1], blx[i + 1], bly[i + 1], blx[i], bly[i])
      vg.setFillColor(pal.lipDark, bedAlpha * fade)
      fillTrailQuad(blx[i], bly[i], blx[i + 1], bly[i + 1], brx[i + 1], bry[i + 1], brx[i], bry[i])
    end

    if inten >= 0.42 then
      local crA = lerp(0.25, 0.52, clamp01((inten - 0.42) / 0.58))
      for i = 1, n - 1 do
        if i % 3 ~= 0 then
          local uMid = (bu[i] + bu[i + 1]) * 0.5
          local jit0 = sin(i * 2.1) * 1.8
          local jit1 = sin((i + 1) * 2.1) * 1.8
          vg.setStrokeColor(pal.crack, crA * (0.25 + 0.75 * uMid))
          vg.setLineWidth(1.1 + uMid * 1.2)
          vg.beginPath()
          vg.moveTo(bpx[i] + jit0, bpy[i])
          vg.lineTo(bpx[i + 1] + jit1, bpy[i + 1])
          vg.stroke()
        end
      end
    end
  end

  -- Layer 2: Progressive 1 -> 2 dune ripples (zero 3rd wave, zero seismic arcs)
  local shakeMag = lerp(0.45, 1.45, inten)
  local mx = cx + sin(fc * 1.7) * shakeMag
  local my = cy + cos(fc * 2.1) * (shakeMag * 0.72)

  if inten > 0.40 then
    local w2Alpha = clamp01((inten - 0.40) / 0.35)
    local w2x, w2y, w2tx, w2ty = sampleTrailBack(bpx, bpy, bdist, n, 46, cx, cy, ca, sa)
    vg.push()
    vg.mulAlpha(w2Alpha)
    drawDuneWave(w2x, w2y, w2tx, w2ty, lerp(36, 62, inten), lerp(32, 54, inten), lerp(9, 17, inten), sin(fc * 0.22 - 1.1), 2, pal, 0, detail)
    vg.pop()

    if inten >= 0.65 then
      local peek2 = clamp01((sin(fc * 0.16 + 2.4) - 0.28) / 0.72) * clamp01((inten - 0.65) / 0.30)
      if peek2 > 0.08 then
        drawBurrowSpine(w2x, w2y - 6, w2tx, w2ty, lerp(7, 13, peek2), lerp(2.8, 4.1, peek2), peek2, 0, inkCol, pal)
      end
    end
  end

  drawDuneWave(mx, my, ca, sa, lerp(44, 78, inten), lerp(38, 66, inten), lerp(10, 22, inten), sin(fc * 0.22), 2, pal, 0, detail)

  -- Layer 3: Brief dorsal "fin" peek only once threat closes in (inten >= 0.46)
  if inten >= 0.46 then
    local peek1 = clamp01((sin(fc * 0.16 + 0.4) - 0.22) / 0.78) * clamp01((inten - 0.46) / 0.34)
    if peek1 > 0.08 then
      drawBurrowSpine(mx + ca * 4, my + sa * 4 * ySc - 8, ca, sa, lerp(8, 17, peek1), lerp(3.0, 4.8, peek1), peek1, 0, inkCol, pal)
    end
  end

  -- Layer 4: Low drifting dust & sparse sand clods
  local segDust = detail and 12 or 8
  local dustStep = (inten < 0.50) and 3 or 2
  local dustBaseA = lerp(0.18, 0.42, inten)
  for i = 1, #SUB_DUST_PUFFS, dustStep do
    local pf = SUB_DUST_PUFFS[i]
    local age = ((fc * pf.rate * 0.85 + pf.phase) % 1)
    local env = sin(age * PI)
    if env > 0.08 then
      local lat = pf.side * (pf.lat * 0.68 + age * 9)
      local px = mx + ca * (pf.fwd * 0.65) + nx * lat
      local py = my + (sa * (pf.fwd * 0.65) + ny * lat) * ySc - (pf.lift * 0.62 + age * 8)
      local prx = pf.rx * lerp(0.55, 0.86, inten) * (0.78 + age * 0.30)
      local pry = pf.ry * lerp(0.55, 0.84, inten) * (0.78 + age * 0.28)
      vg.push()
      vg.mulAlpha(env * dustBaseA)
      fillSandGrad(GRADS.duneDustCloudF1, GRADS.duneDustCloudF2, 0, px, py, 2, prx, prx, pry, segDust)
      vg.pop()
    end
  end

  local clodStep = (inten < 0.50) and 3 or 2
  local clodScale = lerp(0.45, 0.80, inten)
  for i = 1, #SUB_CLODS, clodStep do
    local c = SUB_CLODS[i]
    local age = ((fc * c.rate * 0.88 + c.phase) % 1)
    local lat = c.side * (10 + c.spread * 0.58 * age * clodScale)
    local px = mx + ca * (c.fwd * 0.65 - age * 10) + nx * lat
    local py = my + (sa * (c.fwd * 0.65 - age * 10) + ny * lat) * ySc - sin(age * PI) * c.h * clodScale
    local sz = c.sz * clodScale * (1.0 - age * 0.38)
    local alpha = (1 - age * 0.68) * lerp(0.42, 0.78, inten)
    vg.push()
    vg.translate(px, py)
    vg.rotate(c.rot * age * 2.0)
    POLY_TRI[1], POLY_TRI[2] = -sz, sz * 0.62
    POLY_TRI[3], POLY_TRI[4] = -sz * 0.2, -sz * 0.80
    POLY_TRI[5], POLY_TRI[6] = sz * 0.90, sz * 0.40
    vg.setFillColor(c.dark and pal.lipDark or pal.lipMid, alpha)
    tracePolyN(POLY_TRI, 6); vg.fill()
    vg.pop()
  end

  vg.pop()
end

-- ============================================================================
-- 4. Dynamic Ground Shadows (Separated cleanly by segment height z!)
-- ============================================================================
local G_SH_X   = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local G_SH_Y   = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local G_SH_RX  = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local G_SH_RY  = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local G_SH_A   = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local G_SH_ANG = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local G_SH_VIS = { false,false,false,false,false,false,false,false,false,false,false,false,false,false,false,false }
local G_SH_DEG = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }

-- Pre-allocated airborne sand cascade streams falling off elevated leap segments (zero-GC)
local AIRBORNE_SAND_STREAMS = {
  { seg =  2, xOff = -0.18, rate = 0.044, phase = 0.06, w = 2.1, gSz = 2.2, drift = -5 },
  { seg =  3, xOff =  0.22, rate = 0.039, phase = 0.31, w = 2.4, gSz = 2.5, drift =  4 },
  { seg =  4, xOff = -0.10, rate = 0.048, phase = 0.57, w = 2.6, gSz = 2.6, drift = -3 },
  { seg =  5, xOff =  0.16, rate = 0.041, phase = 0.82, w = 2.2, gSz = 2.1, drift =  6 },
  { seg =  6, xOff = -0.24, rate = 0.052, phase = 0.19, w = 2.5, gSz = 2.4, drift = -6 },
  { seg =  7, xOff =  0.08, rate = 0.045, phase = 0.44, w = 2.3, gSz = 2.3, drift =  2 },
  { seg =  8, xOff = -0.14, rate = 0.037, phase = 0.71, w = 2.0, gSz = 2.0, drift = -4 },
  { seg =  9, xOff =  0.20, rate = 0.049, phase = 0.13, w = 1.9, gSz = 1.9, drift =  5 },
  { seg = 11, xOff = -0.12, rate = 0.042, phase = 0.62, w = 1.7, gSz = 1.8, drift = -3 },
  { seg = 13, xOff =  0.10, rate = 0.046, phase = 0.90, w = 1.5, gSz = 1.6, drift =  3 },
}

function M.drawAirborneSandCascade(segs, morph, fc, alphaMult)
  if not segs or #segs < SEG_COUNT then return end
  local aMult = (alphaMult == nil) and 1.0 or clamp01(alphaMult)
  if aMult <= 0.01 then return end
  local m = clamp01(morph or 0)
  local pal = resolveSandColors(m)
  local detail = not graphicsQuality.isPerformance()
  local step = detail and 1 or 2
  local tfc = fc or 0

  if aMult < 0.999 then vg.push(); vg.mulAlpha(aMult) end
  vg.setLineCap("round")
  for i = 1, #AIRBORNE_SAND_STREAMS, step do
    local st = AIRBORNE_SAND_STREAMS[i]
    local s = segs[st.seg]
    if s and (not s.submerged) and (s.z or 0) > 24 then
      local z = s.z or 0
      local altFade = clamp01((z - 24) / 36)
      local r = s.radius or 24
      local topX = s.sx + st.xOff * r
      local topY = s.sy + r * 0.42
      local botY = s.y + r * 0.16
      local dropH = botY - topY
      if dropH >= 10 then
        local u1 = (tfc * st.rate + st.phase) % 1
        local g1 = u1 * u1
        local u0 = max(0, u1 - 0.34)
        local g0 = u0 * u0
        local gm = (g0 + g1) * 0.5
        local wind = st.drift * (0.4 + 0.6 * sin(tfc * 0.09 + i * 1.4))
        local x0 = topX + wind * g0
        local y0 = topY + dropH * g0
        local xm = topX + wind * gm + sin(tfc * 0.18 + i) * 1.8
        local ym = topY + dropH * gm
        local x1 = topX + wind * g1
        local y1 = topY + dropH * g1
        local env1 = sin(u1 * PI) * altFade

        if env1 > 0.04 then
          vg.setStrokeColor(pal.lipDark, 0.28 * env1)
          vg.setLineWidth(st.w * 1.55 * (1.0 - u1 * 0.34))
          vg.beginPath()
          vg.moveTo(x0 + 1.2, y0)
          vg.lineTo(xm + 1.2, ym)
          vg.lineTo(x1 + 1.2, y1)
          vg.stroke()

          vg.setStrokeColor(pal.lipLit or pal.dust, 0.72 * env1)
          vg.setLineWidth(st.w * 1.15 * (1.0 - u1 * 0.34))
          vg.beginPath()
          vg.moveTo(x0, y0)
          vg.lineTo(xm, ym)
          vg.lineTo(x1, y1)
          vg.stroke()

          vg.setFillColor(pal.dust, 0.84 * env1)
          vg.fillCircle(x1, y1, st.gSz * (0.85 + 0.30 * altFade), 5)
        end

        local u2 = (u1 + 0.5) % 1
        local g2 = u2 * u2
        local env2 = sin(u2 * PI) * altFade
        if env2 > 0.05 then
          local gx2 = topX + wind * g2 + 2.8 * ((i % 2 == 0) and 1 or -1)
          local gy2 = topY + dropH * g2
          if m > 0.35 and (i % 3 == 0) then
            vg.setFillColor(pal.lipShade, 0.74 * env2)
            vg.fillCircle(gx2, gy2, st.gSz * 0.86, 5)
            vg.setFillColor(P2.emeraldBright, 0.56 * env2 * m)
            vg.fillCircle(gx2, gy2, max(1.0, st.gSz * 0.46), 5)
          else
            vg.setFillColor(pal.lipMid, 0.74 * env2)
            vg.fillCircle(gx2, gy2, st.gSz * (0.78 + 0.25 * altFade), 5)
          end
        end

        if detail and u1 > 0.74 then
          local puffU = (u1 - 0.74) / 0.26
          local puffA = sin(puffU * PI) * 0.46 * altFade
          vg.setFillColor(pal.dust, puffA)
          vg.fillEllipse(topX + st.drift, botY, 7 + puffU * 10, 3.2 + puffU * 3.0, 0, 8)
        end
      end
    end
  end
  if aMult < 0.999 then vg.pop() end
end

function M.drawGroundShadows(segs, _morph, showSubmerged, deathProg, coilTension)
  if not segs or #segs < SEG_COUNT then return end
  local dp = clamp01(deathProg or 0)
  local bodyAlpha = getDeathBodyAlpha(dp)
  if bodyAlpha <= 0.01 then return end
  local ct = clamp01(coilTension or 0)
  local cRx = (ct > 0.01) and lerp(1.0, 0.92, ct) or 1.0
  local cRy = (ct > 0.01) and lerp(1.0, 0.86, ct) or 1.0
  local shR, shG, shB, shA = PSAND.shadowRgb[1], PSAND.shadowRgb[2], PSAND.shadowRgb[3], min(0.85, PSAND.shadowRgb[4] * (1.0 + 0.14 * ct))
  local detail = not graphicsQuality.isPerformance()
  local ellSegs = detail and 14 or 10
  local minZ = (dp > 0) and -18 or -8
  local anyVisible = false
  for i = 1, SEG_COUNT do
    G_SH_DEG[i] = 0
    local s = segs[i]
    local z = s.z or 0
    if showSubmerged or (not s.submerged and z >= minZ) then
      local elev = max(0, z)
      local sinkFade = (z < 0) and clamp01(1.0 + z / 16) or 1.0
      local airBoost = (elev > 24) and clamp01((elev - 24) / 90) or 0
      local heightFade = min(1.0, max(0.54, 1.0 - elev / 420) * (1.0 + 0.18 * airBoost)) * bodyAlpha * sinkFade
      local sc = max(0.70, 1.0 - elev / 400)
      local r = (s.radius or 24) * sc
      G_SH_X[i] = s.x + elev * 0.44 + 6
      G_SH_Y[i] = s.y + elev * 0.16 + (s.radius or 24) * 0.26
      G_SH_RX[i] = r * 1.10 * cRx
      G_SH_RY[i] = r * 0.48 * cRy
      G_SH_A[i] = heightFade
      G_SH_ANG[i] = tiltFromAngle(s.angle, 0.14)
      G_SH_VIS[i] = true
      anyVisible = true
    else
      G_SH_VIS[i] = false
    end
  end
  if not anyVisible then return end

  for i = SEG_COUNT, 2, -1 do
    if G_SH_VIS[i] and G_SH_VIS[i - 1] then
      local x0, y0, rx0, ry0 = G_SH_X[i], G_SH_Y[i], G_SH_RX[i], G_SH_RY[i]
      local x1, y1, rx1, ry1 = G_SH_X[i - 1], G_SH_Y[i - 1], G_SH_RX[i - 1], G_SH_RY[i - 1]
      local dx, dy = x1 - x0, y1 - y0
      local dlen = sqrt(dx * dx + dy * dy)
      if dlen > 0.5 then
        local px, py = -dy / dlen, dx / dlen
        vg.setFillColor(shR, shG, shB, shA * min(G_SH_A[i], G_SH_A[i - 1]) * 0.84)
        fillTrailQuad(
          x0 + px * rx0, y0 + py * ry0,
          x1 + px * rx1, y1 + py * ry1,
          x1 - px * rx1, y1 - py * ry1,
          x0 - px * rx0, y0 - py * ry0
        )
        G_SH_DEG[i] = G_SH_DEG[i] + 1
        G_SH_DEG[i - 1] = G_SH_DEG[i - 1] + 1
      end
    end
  end

  for i = SEG_COUNT, 1, -1 do
    if G_SH_VIS[i] then
      local deg = G_SH_DEG[i]
      local ellMult = (deg == 0) and 0.86 or ((deg == 1) and 0.56 or 0.22)
      vg.setFillColor(shR, shG, shB, shA * G_SH_A[i] * ellMult)
      vg.fillEllipse(G_SH_X[i], G_SH_Y[i], G_SH_RX[i], G_SH_RY[i], G_SH_ANG[i], ellSegs)
    end
  end
end

-- ============================================================================
-- 5. Complete Worm Body Pass (Tail -> Head overlap + Continuous Core Sleeve)
-- ============================================================================
local DEFAULT_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0, headDeath = 0, headAgony = 0, tailTension = 0, coilTension = 0 }
local DRAW_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0, headDeath = 0, headAgony = 0, tailTension = 0, coilTension = 0 }
local POSE_OPTS = { x = 0, y = 0, facing = 1, phase = 0, scale = 1.0 }
local DRAW_CTX = {
  segs = nil, m = 0, jawOpen = 0, fc = 0,
  hitFlash = false, isExposed = false, deathProg = 0, faceSign = 1,
  bucketFilter = nil, segFlips = nil,
}

local UNIFORM_FLIP_STATES = {
  SPAWN_INTRO = true,
  AMBUSH_BREACH = true,
  CATACLYSM_BREACH_STRIKE = true,
  CATACLYSM_DIVE = true,
  BURROW_DIVE = true,
  CATACLYSM_WINDUP = true,
  DUNE_LEAP = true,
  CATACLYSM_LEAP = true,
  TAIL_WHIP_WINDUP = true,
  TAIL_WHIP = true,
}

local SEG_FLIP_SCRATCH = { 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1 }

local function computeSegFlips(segs, faceSign, stateFlipArr, st)
  if st ~= nil and UNIFORM_FLIP_STATES[st] == true then
    for i = 1, SEG_COUNT do
      SEG_FLIP_SCRATCH[i] = faceSign
      if stateFlipArr then stateFlipArr[i] = faceSign end
    end
    return SEG_FLIP_SCRATCH
  end
  for i = 1, SEG_COUNT do
    local tx = segs[i].tx or faceSign
    local prev = (stateFlipArr and (stateFlipArr[i] == 1 or stateFlipArr[i] == -1)) and stateFlipArr[i] or faceSign
    local fl
    if tx > 0.18 then
      fl = 1
    elseif tx < -0.18 then
      fl = -1
    else
      fl = prev
    end
    SEG_FLIP_SCRATCH[i] = fl
    if stateFlipArr then stateFlipArr[i] = fl end
  end
  return SEG_FLIP_SCRATCH
end
M.computeSegFlips = computeSegFlips

local CRATER_CLIP_STATES = {
  SPAWN_INTRO = true,
  BURROW_DIVE = true,
  AMBUSH_BREACH = true,
  DUNE_LEAP = true,
  LEAP_EXIT = true,
  CATACLYSM_WINDUP = true,
  CATACLYSM_BREACH_STRIKE = true,
  CATACLYSM_DIVE = true,
  CATACLYSM_LEAP = true,
}

local function shouldClipCraterForState(e)
  if not e then return false end
  local st = e.actionState
  if st == nil then return true end -- preserves static showcase/unit-test mocks with explicit craters
  return CRATER_CLIP_STATES[st] == true
end
M.shouldClipCraterForState = shouldClipCraterForState

local SEG_CLIP_BUCKET = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }

local function assignClipBuckets(segs, st, hasA, craterA, hasB, craterB)
  local hasB0, hasB1, hasB2 = false, false, false
  local b1Min, b1Max = SEG_COUNT + 1, 0
  local b2Min, b2Max = SEG_COUNT + 1, 0
  local isLeapExit = (st == "LEAP_EXIT")
  local closingA = isLeapExit
    or (st == "AMBUSH_BREACH" and craterA ~= nil and craterA.targetOpen ~= nil and craterA.targetOpen < 0.05)
  local sA = hasA and CRATER_SLOTS[1] or nil
  local sB = hasB and CRATER_SLOTS[2] or nil
  for i = 1, SEG_COUNT do
    local s = segs[i]
    local z = s.z or 0
    local sub = (s.submerged == true)
    local d1, d2 = 1e9, 1e9
    local eligA, eligB = false, false
    if hasA then
      local dx1 = (s.x - sA.x) / max(36, sA.rx * 1.45)
      local dy1 = (s.y - sA.y) / max(44, sA.ry * 2.40)
      d1 = dx1 * dx1 + dy1 * dy1
      eligA = (sub or (closingA and z < 0) or (not closingA and z < 18)) and (sub or d1 <= 1.0)
    end
    if hasB then
      local dx2 = (s.x - sB.x) / max(36, sB.rx * 1.45)
      local dy2 = (s.y - sB.y) / max(44, sB.ry * 2.40)
      d2 = dx2 * dx2 + dy2 * dy2
      eligB = (sub or (isLeapExit and z < 0 and s.y <= sB.y + 4) or (not isLeapExit and z < 18)) and (sub or d2 <= 1.0)
    end
    local b = 0
    if eligA and eligB then
      b = (d1 <= d2) and 1 or 2
    elseif eligA then
      b = 1
    elseif eligB then
      b = 2
    end
    SEG_CLIP_BUCKET[i] = b
    if b == 0 then
      hasB0 = true
    elseif b == 1 then
      hasB1 = true
      if i < b1Min then b1Min = i end
      if i > b1Max then b1Max = i end
    else
      hasB2 = true
      if i < b2Min then b2Min = i end
      if i > b2Max then b2Max = i end
    end
  end
  return hasB0, hasB1, hasB2, b1Min, b1Max, b2Min, b2Max
end

local function drawWormBody(segs, m, jawOpen, fc, hitFlash, isExposed, deathProg, faceSign, opts, bucketFilter, segFlips)
  local o = opts or DEFAULT_BODY_OPTS
  local dp = clamp01(deathProg or 0)
  local bodyAlpha = getDeathBodyAlpha(dp)
  if bodyAlpha <= 0.01 then return end
  local flipY = ((faceSign or 1) < 0) and -1 or 1
  local detail = not graphicsQuality.isPerformance()
  local bArr = (bucketFilter ~= nil) and SEG_CLIP_BUCKET or nil
  local hasDeath = (dp > 0)

  if bodyAlpha < 0.999 then vg.push(); vg.mulAlpha(bodyAlpha) end

  apophisSegments.drawContinuousBodyCore(segs, m, hitFlash, dp, bArr, bucketFilter)

  if bucketFilter == nil or SEG_CLIP_BUCKET[SEG_COUNT] == bucketFilter then
    local tailD = hasDeath and getSegDeath(dp, SEG_COUNT) or 0
    local tailA = hasDeath and getDeathAgonyGlow(dp, SEG_COUNT) or 0
    apophisSegments.drawTail(segs[SEG_COUNT], m, fc, hitFlash, (segFlips and segFlips[SEG_COUNT]) or flipY, detail, tailD, tailA, o.tailTension or 0)
  end

  if m > 0.015 then
    local f2A = smoothstep((m - 0.015) / 0.78)
    for i = SEG_COUNT - 1, 2, -1 do
      if bucketFilter == nil or SEG_CLIP_BUCKET[i] == bucketFilter then
        local segM = apophisSegments.getEcdiseSegM(m, i)
        local segF2A = smoothstep((segM - 0.04) / 0.32)
        if segF2A > 0.015 then
          if segF2A < 0.999 then vg.push(); vg.mulAlpha(segF2A) end
          local sd = hasDeath and getSegDeath(dp, i) or 0
          local ag = hasDeath and getDeathAgonyGlow(dp, i) or 0
          apophisSegments.drawPhase2BodySegment(segs[i], i, 1.0, fc, hitFlash, isExposed, (segFlips and segFlips[i]) or flipY, detail, sd, ag)
          if segF2A < 0.999 then vg.pop() end
        end
      end
    end
    apophisSegments.drawPhase2EmeraldSpinePass(segs, f2A, m, fc, hitFlash, isExposed, dp, flipY, o, detail, bArr, bucketFilter, segFlips)
  end

  if m < 0.99 then
    for i = SEG_COUNT - 1, 2, -1 do
      if bucketFilter == nil or SEG_CLIP_BUCKET[i] == bucketFilter then
        local sd = hasDeath and getSegDeath(dp, i) or 0
        local ag = hasDeath and getDeathAgonyGlow(dp, i) or 0
        apophisSegments.drawPhase1BodySegment(segs[i], i, m, fc, hitFlash, isExposed, (segFlips and segFlips[i]) or flipY, detail, sd, ag, o.coilTension or 0)
      end
    end
  end

  if bucketFilter == nil or SEG_CLIP_BUCKET[1] == bucketFilter then
    o.headDeath = hasDeath and getSegDeath(dp, 1) or 0
    o.headAgony = hasDeath and getDeathAgonyGlow(dp, 1) or 0
    apophisHead.drawHead(segs[1], m, jawOpen, fc, hitFlash, isExposed, (segFlips and segFlips[1]) or flipY, o, detail)
  end

  if m < 0.99 then
    apophisSegments.drawEmbeddedLancesPass(segs, m, fc, hitFlash, dp, flipY, detail, bArr, bucketFilter, segFlips, o.lanceGust or 0)
  end

  apophisSegments.drawEcdiseShards(segs, m, fc, dp, hitFlash, detail, bArr, bucketFilter)
  if hasDeath then
    apophisSegments.drawDeathSplinters(segs, m, fc, dp, hitFlash, detail, bArr, bucketFilter)
  end

  if bodyAlpha < 0.999 then vg.pop() end
end

local function renderWormCb()
  drawWormBody(
    DRAW_CTX.segs, DRAW_CTX.m, DRAW_CTX.jawOpen, DRAW_CTX.fc,
    DRAW_CTX.hitFlash, DRAW_CTX.isExposed, DRAW_CTX.deathProg,
    DRAW_CTX.faceSign, DRAW_BODY_OPTS, DRAW_CTX.bucketFilter, DRAW_CTX.segFlips
  )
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
  computeCraterTargetAperture = M.computeCraterTargetAperture,
  drawCraterBack = M.drawCraterBack,
  drawCraterFront = M.drawCraterFront,
  drawSubterraneanCrest = M.drawSubterraneanCrest,
  drawSubtleApproachCrest = M.drawSubtleApproachCrest,
  drawAirborneSandCascade = M.drawAirborneSandCascade,
  drawGroundShadows = M.drawGroundShadows,
  prepareCraterSlot = prepareCraterSlot,
  traceCraterClipMask = traceCraterClipMask,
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
local SIL_DEG = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
local SIL_QUAD = { 0, 0, 0, 0, 0, 0, 0, 0 }

function M.drawShadowMapSilhouettes(boss, skewX, flatY, mobAlpha)
  if not boss then return end
  local segs = boss.segments
  if not segs or #segs < SEG_COUNT then
    POSE_OPTS.x = boss.x or 0
    POSE_OPTS.y = boss.y or 0
    POSE_OPTS.facing = boss.facing or 1
    POSE_OPTS.phase = 0
    POSE_OPTS.scale = 1.0
    segs = M.buildPoseChain(SCRATCH.segs, boss.poseKind or "coil_s", POSE_OPTS)
  end
  local dp = (boss.actionState == "DEATH_COLLAPSE") and clamp01(boss.deathProgress or 0) or 0
  local bodyAlpha = getDeathBodyAlpha(dp)
  if bodyAlpha <= 0.01 then return end
  local sk = skewX or 0.88
  local fy = flatY or 0.30
  local ryMult = max(0.36, fy * 1.45)
  local mAlpha = mobAlpha or 1.0
  local ct = clamp01(boss.coilTension or 0)
  local cRx = (ct > 0.01) and lerp(1.0, 0.92, ct) or 1.0
  local cRy = (ct > 0.01) and lerp(1.0, 0.86, ct) or 1.0
  local minZ = (dp > 0) and -18 or -6
  local lg = love.graphics
  local anyVisible = false

  for i = 1, SEG_COUNT do
    SIL_DEG[i] = 0
    local s = segs[i]
    local z = s.z or 0
    if (not s.submerged) and z >= minZ then
      local elev = max(0, z)
      local sinkFade = (z < 0) and clamp01(1.0 + z / 16) or 1.0
      local airBoost = (elev > 24) and clamp01((elev - 24) / 90) or 0
      local sc = max(0.70, 1.0 - elev / 400)
      local rx = (s.radius or 24) * sc
      SIL_GX[i] = s.x + elev * sk * 0.56
      SIL_GY[i] = s.y + elev * fy * 0.56 + (s.radius or 24) * 0.25
      SIL_RX[i] = rx * cRx
      SIL_RY[i] = rx * ryMult * cRy
      SIL_A[i]  = min(1.0, max(0.54, 1.0 - elev / 420) * (1.0 + 0.14 * ct + 0.16 * airBoost)) * mAlpha * bodyAlpha * sinkFade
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
        lg.setColor(1, 1, 1, min(a0, a1) * 0.88)
        lg.polygon("fill", SIL_QUAD)
        SIL_DEG[i] = SIL_DEG[i] + 1
        SIL_DEG[i - 1] = SIL_DEG[i - 1] + 1
      end
    end
  end

  for i = SEG_COUNT, 1, -1 do
    if SIL_VIS[i] then
      local deg = SIL_DEG[i]
      local ellMult = (deg == 0) and 0.88 or ((deg == 1) and 0.74 or 0.44)
      lg.setColor(1, 1, 1, SIL_A[i] * ellMult)
      lg.ellipse("fill", SIL_GX[i], SIL_GY[i], SIL_RX[i] * 1.10, SIL_RY[i], 14)
    end
  end
  lg.setColor(1, 1, 1, 1)
end

-- Dynamic 2.5D Y-sort key for hordeRenderer interleaving (zero-GC)
function M.getSortY(e, player)
  if not e then return 0 end
  local st = e.actionState
  if e.isSubmerged == true
    or st == "SUBTERRANEAN" or st == "BURROW_CHASE" or st == "BREACH_WINDUP"
    or st == "CATACLYSM_BREACH_WINDUP" or st == "CATACLYSM_BURROW_REPOSITION" then
    return -1e9
  end
  local segs = e.segments
  local py = (player and player.y) or (e.y or 0)
  if st == "DUNE_LEAP" or st == "CATACLYSM_LEAP" then
    if segs and #segs >= SEG_COUNT then
      for i = 3, 13 do
        local s = segs[i]
        if s and (s.z or 0) > 28 and (((s.sy or s.y or 0) <= py + 42) or ((s.y or 0) >= py - 24)) then
          return py + 400
        end
      end
    else
      return py + 400
    end
  end
  if st == "SPAWN_INTRO" or st == "AMBUSH_BREACH" or st == "CATACLYSM_BREACH_STRIKE"
    or st == "CATACLYSM_DIVE" or st == "BROOD_SPAWN" then
    local craterY = (e.craterA and (e.craterA.open or 0) > 0.05 and e.craterA.y) or ((e.y or 0) + 18)
    return craterY + 7.7
  end
  if segs and #segs >= 6 then
    local sumY = 0
    for i = 1, 6 do
      sumY = sumY + ((segs[i] and segs[i].y) or e.y or 0)
    end
    return (sumY / 6) + 7.7
  end
  return (e.y or 0) + 7.7
end

-- Subtle readability marker when the hero is occluded behind an airborne Apophis arch (z > 28)
function M.drawHeroUnderArchMarker(e, player, fc)
  if not e or not player or e.dead or e.isSubmerged then return false end
  local st = e.actionState
  if st ~= "DUNE_LEAP" and st ~= "CATACLYSM_LEAP" then return false end
  local segs = e.segments
  if not segs or #segs < SEG_COUNT then return false end
  local px = player.x or 0
  local py = player.y or 0
  local pr = player.radius or 14
  local occluded = false
  for i = 1, SEG_COUNT do
    local s = segs[i]
    if s and (s.z or 0) > 28 then
      local r = (s.radius or 28) + pr * 0.65
      local dx = px - (s.sx or s.x or 0)
      local dy = py - (s.sy or s.y or 0)
      if dx * dx + dy * dy <= r * r then
        occluded = true
        break
      end
    end
  end
  if not occluded then return false end
  local pulse = 0.60 + 0.20 * sin((fc or 0) * 0.14)
  local mr = pr + 4.5
  vg.push()
  vg.setIdentity()
  vg.setLineJoin("miter")
  vg.setStrokeColor(0.06, 0.04, 0.02, 0.78)
  vg.setLineWidth(3.4)
  vg.strokeCircle(px, py, mr, 20)
  vg.setStrokeColor(0.96, 0.87, 0.62, pulse)
  vg.setLineWidth(1.6)
  vg.strokeCircle(px, py, mr, 20)
  vg.beginPath()
  vg.moveTo(px, py - mr - 4.5)
  vg.lineTo(px + 4.0, py - mr + 0.5)
  vg.lineTo(px, py - mr + 3.5)
  vg.lineTo(px - 4.0, py - mr + 0.5)
  vg.closePath()
  vg.setFillColor(0.96, 0.87, 0.62, min(1, pulse + 0.18))
  vg.fill()
  vg.setStrokeColor(0.06, 0.04, 0.02, 0.82)
  vg.setLineWidth(1.1)
  vg.stroke()
  vg.pop()
  return true
end

local function drawExposedGroundFracture(segs, fc)
  if not segs or #segs < 4 then return end
  local s1, s2, s3, s4 = segs[1], segs[2], segs[3], segs[4]
  local gx = (s1.x + s2.x + s3.x + s4.x) * 0.25
  local gy = (s1.y + s2.y + s3.y + s4.y) * 0.25 + 10
  local ang = atan2(s1.y - s4.y, s1.x - s4.x)
  local tilt = tiltFromAngle(ang, 0.22)
  local rx, ry = 74, 34
  local breath = 0.5 + 0.5 * sin(fc * 0.09)
  local pulse = 0.68 + 0.32 * breath
  local detail = not graphicsQuality.isPerformance()
  local arcSteps = detail and 7 or 5

  vg.push()
  vg.translate(gx, gy)
  vg.rotate(tilt)
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  -- 1. Fractured elliptical ring in 4 broken arcs (no plastic halo)
  for pass = 1, 3 do
    if pass == 1 then
      vg.setStrokeColor(PSTAG.ink, 0.72); vg.setLineWidth(3.6)
    elseif pass == 2 then
      vg.setStrokeColor(PSTAG.crack, 0.74 * pulse); vg.setLineWidth(1.6)
    else
      vg.setStrokeColor(PSTAG.crackCore, 0.58 * pulse); vg.setLineWidth(0.75)
    end
    vg.beginPath()
    for arcIdx = 0, 3 do
      local a0 = arcIdx * (PI * 0.5) + 0.16
      local a1 = (arcIdx + 1) * (PI * 0.5) - 0.16
      for stp = 0, arcSteps do
        local a = a0 + (a1 - a0) * (stp / arcSteps)
        local px, py = cos(a) * rx, sin(a) * ry
        if stp == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
      end
    end
    vg.stroke()
  end

  -- 2. Six jagged radial ground cracks extending into the sand
  for pass = 1, 2 do
    if pass == 1 then
      vg.setStrokeColor(PSTAG.ink, 0.72); vg.setLineWidth(2.2)
    else
      vg.setStrokeColor(PSTAG.crack, 0.68 * pulse); vg.setLineWidth(1.0)
    end
    vg.beginPath()
    for k = 0, 5 do
      local a = k * (TAU / 6) + 0.34
      local rOut = 1.18 + (k % 2) * 0.10
      local rMid = (0.94 + rOut) * 0.5
      local jog = ((k % 2 == 0) and 1 or -1) * 0.09
      vg.moveTo(cos(a) * rx * 0.94, sin(a) * ry * 0.94)
      vg.lineTo(cos(a + jog) * rx * rMid, sin(a + jog) * ry * rMid)
      vg.lineTo(cos(a) * rx * rOut, sin(a) * ry * rOut)
    end
    vg.stroke()
  end

  -- 3. Four beveled cardinal inward markers indicating vulnerability (+35%)
  for pass = 1, 2 do
    if pass == 1 then
      vg.setStrokeColor(PSTAG.ink, 0.82); vg.setLineWidth(2.6)
    else
      vg.setStrokeColor(PSTAG.crackCore, 0.86 * pulse); vg.setLineWidth(1.3)
    end
    vg.beginPath()
    for k = 0, 3 do
      local a = k * (PI * 0.5)
      local ca, sa = cos(a), sin(a)
      local tx, ty = -sa, ca
      local ix, iy = ca * rx * 0.84, sa * ry * 0.84
      local ox, oy = ca * rx * 1.05, sa * ry * 1.05
      vg.moveTo(ox + tx * 5.0, oy + ty * 3.5)
      vg.lineTo(ix, iy)
      vg.lineTo(ox - tx * 5.0, oy - ty * 3.5)
    end
    vg.stroke()
  end

  vg.pop()
end

local BURIAL_SEGS = { 2, 6, 10, 14 }

local function drawDeathFossilImprint(segs, dp, m, _fc)
  if dp <= 0.34 or not segs or #segs < SEG_COUNT then return end
  local troughFade = smoothstep((dp - 0.34) / 0.16)
  local tailFade = (dp > 0.90) and (1.0 - 0.55 * smoothstep((dp - 0.90) / 0.10)) or 1.0
  local a = troughFade * tailFade
  if a <= 0.02 then return end
  local isP2 = (m >= 0.5)

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")

  for i = SEG_COUNT, 2, -1 do
    local s0, s1 = segs[i], segs[i - 1]
    if s0 and s1 then
      local dx, dy = s1.x - s0.x, s1.y - s0.y
      local dlen = sqrt(dx * dx + dy * dy)
      if dlen > 0.5 then
        local px, py = -dy / dlen, dx / dlen
        local w0 = (s0.radius or 20) * 1.18
        local w1 = (s1.radius or 20) * 1.18
        vg.setFillColor(PSAND.pitMid, 0.34 * a)
        fillTrailQuad(
          s0.x + px * w0, s0.y + py * w0 * 0.48 + 4,
          s1.x + px * w1, s1.y + py * w1 * 0.48 + 4,
          s1.x - px * w1, s1.y - py * w1 * 0.48 + 4,
          s0.x - px * w0, s0.y - py * w0 * 0.48 + 4
        )
      end
    end
  end

  vg.setStrokeColor(PSAND.lipLit, 0.32 * a)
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

  if dp > 0.64 then
    local fA = smoothstep((dp - 0.64) / 0.16) * tailFade
    for pass = 1, 2 do
      if pass == 1 then
        vg.setStrokeColor(PDEATH.charInk, 0.42 * fA); vg.setLineWidth(2.6)
      else
        vg.setStrokeColor(PSAND.lipLit, 0.50 * fA); vg.setLineWidth(1.0)
      end
      vg.beginPath()
      for i = 1, SEG_COUNT do
        local s = segs[i]
        if s then
          if i == 1 then vg.moveTo(s.x, s.y + 4) else vg.lineTo(s.x, s.y + 4) end
        end
      end
      for i = 2, SEG_COUNT - 2, 2 do
        local s = segs[i]
        if s then
          local rw = (s.radius or 20) * 0.72
          local nx, ny = s.nx or 0, s.ny or 1
          vg.moveTo(s.x - nx * rw, s.y + 4 - ny * rw * 0.42)
          vg.lineTo(s.x + nx * rw, s.y + 4 + ny * rw * 0.42)
        end
      end
      vg.stroke()
    end
    if isP2 and fA > 0.05 then
      vg.setStrokeColor(P2.emeraldDark, 0.24 * fA); vg.setLineWidth(1.2)
      vg.beginPath()
      for i = 1, 8 do
        local s = segs[i]
        if s then
          if i == 1 then vg.moveTo(s.x, s.y + 4) else vg.lineTo(s.x, s.y + 4) end
        end
      end
      vg.stroke()
    end
  end

  vg.pop()
end

local function drawDeathSandBurial(segs, dp, _m, fc)
  if dp <= 0.70 or not segs or #segs < SEG_COUNT then return end
  local b3 = clamp01((dp - 0.70) / 0.30)
  local env = sin(b3 * PI)
  if env <= 0.02 then return end
  local detail = not graphicsQuality.isPerformance()
  local ellSegs = detail and 14 or 10

  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")

  -- Soft diffused radial sand drifts creeping over the sinking fossil (zero hard oval edges)
  vg.push()
  vg.mulAlpha(env)
  for idx = 1, #BURIAL_SEGS do
    local s = segs[BURIAL_SEGS[idx]]
    if s then
      local r = (s.radius or 24) * (1.15 + 0.35 * b3)
      local bx = s.x + sin(fc * 0.08 + idx) * 6
      local by = s.y + 6 - b3 * 4
      local rx = r * 1.45
      local ry = r * 0.62
      vg.setFillGradient(setRad(GRADS.sandBurialVeil, bx, by, 4, bx, by, rx))
      vg.fillEllipse(bx, by, rx, ry, tiltFromAngle(s.angle, 0.18), ellSegs)
    end
  end
  vg.setFillGradient(nil)
  vg.pop()

  -- Fine swirling wind ribbons sweeping across the sinking fossil
  local bandCount = detail and 9 or 5
  for k = 1, bandCount do
    local segIdx = min(SEG_COUNT, max(1, floor(1 + (k - 1) * (SEG_COUNT - 1) / max(1, bandCount - 1))))
    local s = segs[segIdx]
    if s then
      local phase = (fc * 0.065 + k * 0.78)
      local sweep = sin(phase) * 34
      local span = 58 + (k % 3) * 18
      local sy = s.y + ((k % 2 == 0) and -6 or 8) + cos(phase * 1.1) * 5
      vg.setStrokeColor((k % 2 == 0) and PDEATH.sandLit or PDEATH.sandVeil, (0.24 + 0.18 * (k % 2)) * env)
      vg.setLineWidth(1.4 + (k % 2) * 0.8)
      vg.beginPath()
      vg.moveTo(s.x + sweep - span * 0.5, sy + 5)
      vg.lineTo(s.x + sweep - span * 0.14, sy - 4)
      vg.lineTo(s.x + sweep + span * 0.22, sy - 2)
      vg.lineTo(s.x + sweep + span * 0.5, sy + 6)
      vg.stroke()
    end
  end

  -- Fine sand grains drifting across the fossil
  for i = 1, #CREST_DEBRIS, detail and 1 or 2 do
    local d = CREST_DEBRIS[i]
    local s = segs[1 + ((i - 1) % SEG_COUNT)]
    if s then
      local age = ((fc * d.rate + d.phase) % 1)
      local gx = s.x + d.x * 1.2 + age * 28 - 14
      local gy = s.y + 4 - sin(age * PI) * 16
      vg.setFillColor(d.dark and PDEATH.sandDark or PDEATH.sandLit, (1 - age * 0.6) * 0.72 * env)
      vg.fillCircle(gx, gy, max(1.0, d.sz * 0.72), 5)
    end
  end

  vg.pop()
end

-- ============================================================================
-- 6. Master Public Entry Point
-- ============================================================================
local COIL_ANCHOR_JETS = {
  { seg =  4, side =  1, rx = 22, ry = 11, lift = 3, phase = 0.12, rate = 0.044, grain = 2.0 },
  { seg =  9, side = -1, rx = 24, ry = 12, lift = 4, phase = 0.36, rate = 0.042, grain = 2.1 },
  { seg = 12, side =  1, rx = 20, ry = 10, lift = 4, phase = 0.58, rate = 0.048, grain = 1.8 },
  { seg = 13, side = -1, rx = 22, ry = 11, lift = 5, phase = 0.74, rate = 0.046, grain = 2.2 },
  { seg = 14, side =  1, rx = 24, ry = 12, lift = 5, phase = 0.22, rate = 0.050, grain = 2.3 },
  { seg = 15, side = -1, rx = 26, ry = 13, lift = 6, phase = 0.48, rate = 0.054, grain = 2.0 },
  { seg = 15, side =  1, rx = 25, ry = 12, lift = 5, phase = 0.86, rate = 0.048, grain = 1.9 },
  { seg = 16, side =  0, rx = 28, ry = 14, lift = 4, phase = 0.64, rate = 0.052, grain = 2.4 },
}

local function drawTailWhipSlashArc(e, segs, m, fc)
  local p = e.tailWhipSweepProg or 0
  if e.actionState ~= "TAIL_WHIP" or p <= 0.06 or p >= 0.92 or not segs or #segs < SEG_COUNT then return end
  local piv = segs[10]
  local pivX, pivY = piv.sx or piv.x or 0, piv.sy or piv.y or 0
  local isP2 = (e.phase == 2) or (m >= 0.5)
  local rad = e.tailWhipRadius or (isP2 and 168 or 152)
  local sweepDir = (e.tailWhipDir == -1) and -1 or 1
  local centerAng = e.tailWhipCenterAng or 0
  local arcHalf = e.tailWhipArcHalf or (PI * 0.40)
  local startA = e.tailWhipStartAng or (centerAng - sweepDir * arcHalf)
  local maxSpan = arcHalf * 2.0
  local relTip = (e.tailWhipTipAng or centerAng) - startA
  while relTip > PI do relTip = relTip - TAU end
  while relTip < -PI do relTip = relTip + TAU end
  local swept = max(0.0, min(maxSpan, relTip * sweepDir))
  if swept < 0.08 then return end

  local leadAng = startA + sweepDir * swept
  local trailMax = lerp(0.55, 1.15, clamp01(p / 0.55))
  local trailLen = min(swept, trailMax)
  if trailLen < 0.06 then return end
  local trailStart = leadAng - sweepDir * trailLen
  local fade
  if p < 0.16 then
    fade = clamp01((p - 0.06) / 0.10)
  elseif p > 0.64 then
    fade = clamp01((0.92 - p) / 0.28)
  else
    fade = 1.0
  end
  if fade <= 0.01 then return end

  local detail = not graphicsQuality.isPerformance()
  local segsN = detail and 10 or 6
  local spanDir = sweepDir * trailLen

  vg.push()
  vg.translate(pivX, pivY)

  -- 1. Wide tapered crescent body (strictly convex radial quads, zero triangulation)
  local veilCol = isP2 and "#14261a" or "#6e461d"
  local bandCol = isP2 and "#44f05c" or "#f0c46c"
  local rimCol  = isP2 and "#c8ffcb" or "#fff4c6"
  local u0 = 0
  local a0 = trailStart
  local c0, s0 = cos(a0), sin(a0)
  local rOut0 = rad * 0.94
  local rIn0 = rad * 0.94
  for k = 1, segsN do
    local u1 = k / segsN
    local a1 = trailStart + spanDir * u1
    local c1, s1 = cos(a1), sin(a1)
    local rOut1 = rad * (0.94 + 0.06 * sin(u1 * PI * 0.5))
    local rIn1 = rad * lerp(0.94, 0.48, u1 * 0.85 + 0.15 * u1 * u1)
    local qA = (0.14 + 0.22 * u1) * fade

    vg.setFillColor(veilCol, qA)
    POLY_QUAD[1], POLY_QUAD[2] = c0 * rIn0, s0 * rIn0
    POLY_QUAD[3], POLY_QUAD[4] = c0 * rOut0, s0 * rOut0
    POLY_QUAD[5], POLY_QUAD[6] = c1 * rOut1, s1 * rOut1
    POLY_QUAD[7], POLY_QUAD[8] = c1 * rIn1, s1 * rIn1
    tracePolyN(POLY_QUAD, 8); vg.fill()

    local mIn0 = lerp(rOut0, rIn0, isP2 and 0.36 or 0.44)
    local mIn1 = lerp(rOut1, rIn1, isP2 and 0.36 or 0.44)
    vg.setFillColor(bandCol, (isP2 and (0.16 + 0.22 * u1) or (0.20 + 0.30 * u1)) * fade)
    POLY_QUAD[1], POLY_QUAD[2] = c0 * mIn0, s0 * mIn0
    POLY_QUAD[3], POLY_QUAD[4] = c0 * rOut0, s0 * rOut0
    POLY_QUAD[5], POLY_QUAD[6] = c1 * rOut1, s1 * rOut1
    POLY_QUAD[7], POLY_QUAD[8] = c1 * mIn1, s1 * mIn1
    tracePolyN(POLY_QUAD, 8); vg.fill()

    u0, c0, s0, rOut0, rIn0 = u1, c1, s1, rOut1, rIn1
  end

  -- 2. Crisp leading cutting rim reaching exact hitbox radius
  vg.setLineCap("round")
  vg.setLineJoin("round")
  vg.beginPath()
  for k = 0, segsN do
    local uk = k / segsN
    local ak = trailStart + spanDir * uk
    local rok = rad * (0.94 + 0.06 * sin(uk * PI * 0.5))
    local px, py = cos(ak) * rok, sin(ak) * rok
    if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  vg.setStrokeColor(bandCol, 0.86 * fade)
  vg.setLineWidth(4.2)
  vg.stroke()
  vg.setStrokeColor(rimCol, 0.96 * fade)
  vg.setLineWidth(2.0)
  vg.stroke()

  -- 3. Internal speed-line arc
  vg.beginPath()
  local spStart = detail and 2 or 1
  for k = spStart, segsN do
    local uk = (k / segsN) * 0.95
    local ak = trailStart + spanDir * uk
    local px, py = cos(ak) * (rad * 0.76), sin(ak) * (rad * 0.76)
    if k == spStart then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  vg.setStrokeColor(isP2 and bandCol or rimCol, 0.54 * fade)
  vg.setLineWidth(1.6)
  vg.stroke()

  -- 4. Rim sparks (emerald in Phase 2, ochre-ivory dust motes in Phase 1)
  local sparkCount = detail and 4 or 2
  for sIdx = 1, sparkCount do
    local su = (sIdx / (sparkCount + 1)) * 0.85 + 0.12
    local sa = trailStart + spanDir * su
    local sr = rad * (0.96 + ((sIdx % 2 == 0) and 0.03 or -0.02))
    local sCol = (isP2 and sIdx % 2 == 0) and "#44f05c" or rimCol
    vg.setFillColor(sCol, sin(su * PI) * 0.88 * fade)
    vg.fillCircle(cos(sa) * sr, sin(sa) * sr, (sIdx % 2 == 0) and 2.8 or 2.0, 6)
  end

  vg.pop()
end

local function drawCoilAnchorDust(segs, m, fc, coilTension, aimAng)
  local ct = clamp01(coilTension or 0)
  if ct <= 0.40 or not segs or #segs < SEG_COUNT then return end
  local intensity = clamp01((ct - 0.40) / 0.60)
  local detail = not graphicsQuality.isPerformance()
  local step = detail and 1 or 2
  local ellSegs = detail and 12 or 8
  local backX = -cos(aimAng or 0)
  local backY = -sin(aimAng or 0)
  local perpX = -backY
  local perpY = backX
  local grad = (m >= 0.5) and GRADS.craterDustPlumeF2 or GRADS.craterDustPlumeF1
  local grainCol = (m >= 0.5) and PSAND.p2Dust or PSAND.dustLit

  vg.push()
  for i = 1, #COIL_ANCHOR_JETS, step do
    local jet = COIL_ANCHOR_JETS[i]
    local s = segs[jet.seg]
    if s and (s.z or 0) < 22 then
      local age = (fc * jet.rate + jet.phase) % 1
      local env = sin(age * PI) * intensity
      if env > 0.05 then
        local offLat = jet.side * ((s.radius or 18) * 0.72 + age * 14)
        local offBack = age * (14 + 10 * intensity)
        local px = s.x + perpX * offLat + backX * offBack
        local py = s.y + perpY * offLat + backY * offBack - age * jet.lift + 4
        local rx = jet.rx * 1.15 * (0.68 + 0.52 * age) * (0.78 + 0.28 * intensity)
        local ry = jet.ry * 1.15 * (0.68 + 0.48 * age) * (0.78 + 0.28 * intensity)
        vg.push()
        vg.mulAlpha(env * 0.72)
        vg.setFillGradient(setRad(grad, px, py, 2, px, py, rx))
        vg.fillEllipse(px, py, rx, ry, 0, ellSegs)
        vg.setFillGradient(nil)
        vg.pop()

        vg.setFillColor(grainCol, env * 0.80)
        vg.fillCircle(px + backX * (5 + age * 8), py + backY * (4 + age * 6) - age * 5, jet.grain + 0.4, 5)
      end
    end
  end
  vg.pop()
end

local AIM_HEAD_STATES = {
  BILE_WINDUP = true,
  ACID_BILE_BARRAGE = true,
  QUICKSAND_WINDUP = true,
  QUICKSAND_MAW = true,
  BROOD_SPAWN = true,
  COIL_DASH_WINDUP = true,
}

local function wrapAngleDiff(a)
  while a > PI do a = a - TAU end
  while a < -PI do a = a + TAU end
  return a
end

function M.applyHeadAimBlend(segs, st, aimAngle)
  if not segs or #segs < 2 or not AIM_HEAD_STATES[st] or aimAngle == nil then return end
  local s1 = segs[1]
  local s2 = segs[2]
  if s1 then
    local a1 = s1.angle or atan2(s1.ty or 0, s1.tx or 1)
    s1.angle = a1 + wrapAngleDiff(aimAngle - a1) * 0.78
  end
  if s2 then
    local a2 = s2.angle or atan2(s2.ty or 0, s2.tx or 1)
    s2.angle = a2 + wrapAngleDiff(aimAngle - a2) * 0.32
  end
end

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
    or st == "SUBTERRANEAN" or st == "BURROW_CHASE" or st == "BREACH_WINDUP"
    or st == "CATACLYSM_BREACH_WINDUP" or st == "CATACLYSM_BURROW_REPOSITION"

  local segs = e.segments
  if not segs or #segs < SEG_COUNT then
    POSE_OPTS.x = e.x or 0
    POSE_OPTS.y = e.y or 0
    POSE_OPTS.facing = faceSign
    POSE_OPTS.phase = fc * 0.05
    POSE_OPTS.scale = 1.0
    segs = M.buildPoseChain(SCRATCH.segs, e.poseKind or "coil_s", POSE_OPTS)
  else
    recomputeProjectedChain(segs)
    for i = 1, SEG_COUNT do
      segs[i].angle = atan2(segs[i].ty, segs[i].tx)
    end
  end
  M.applyHeadAimBlend(segs, st, e.angle)

  local craterA = e.craterA
  local craterB = e.craterB
  local hasA = isCraterVisible(craterA)
  local hasB = isCraterVisible(craterB)
  local slotA = hasA and syncCraterRenderSlot(CRATER_SLOTS[1], craterA, segs, not isSubmergedView, m) or nil
  local slotB = hasB and syncCraterRenderSlot(CRATER_SLOTS[2], craterB, segs, not isSubmergedView, m) or nil
  local hasHoleA = hasA and isCraterHoleOpen(craterA)
  local hasHoleB = hasB and isCraterHoleOpen(craterB)
  local clipEnabled = shouldClipCraterForState(e) and (hasHoleA or hasHoleB)

  vg.push()
  vg.setIdentity()
  vg.setAlpha(mobAlpha)
  vg.setLineCap("round")
  vg.setLineJoin("round")

  if e.outcrops and #e.outcrops > 0 and not hitFlash then
    apophisPropsRenderer.drawOutcrops(e, fc, mobAlpha)
  end
  if e.activeEggs and #e.activeEggs > 0 and not hitFlash then
    apophisPropsRenderer.drawEggs(e, fc, mobAlpha)
  end

  if isSubmergedView then
    local hideCrestInCrater = false
    if hasA then
      M.drawCraterBack(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 0, m, fc, slotA)
      M.drawCraterFront(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 0, m, fc, slotA)
      if hasHoleA and (craterA.targetOpen or 0) < 0.05 then
        local erx = max(1, (slotA.pitRx > 1.5) and slotA.pitRx or slotA.slumpRx)
        local ery = max(1, (slotA.pitRx > 1.5) and slotA.pitRy or slotA.slumpRy)
        local dxC = ((e.x or 0) - craterA.x) / erx
        local dyC = ((e.y or 0) - craterA.y) / (ery * 1.45)
        if (dxC * dxC + dyC * dyC) < 0.72 then
          hideCrestInCrater = true
        end
      end
    end
    if not hideCrestInCrater then
      M.drawSubterraneanCrest(e.x or 0, e.y or 0, e.angle or 0, m, fc, e.crestTrail, e.crestTrailCount)
    end
    vg.pop()
    love.graphics.setColor(1, 1, 1, 1)
    return
  end

  local coilT = clamp01(e.coilTension or 0)
  if allowInlineShadow(e, world) then
    M.drawGroundShadows(segs, m, false, deathProg, coilT)
  end

  if isExposed and not hitFlash and deathProg <= 0.02 then
    drawExposedGroundFracture(segs, fc)
  end

  if deathProg > 0.34 and not hitFlash then
    drawDeathFossilImprint(segs, deathProg, m, fc)
  end

  DRAW_BODY_OPTS.sensoryPulse = e.sensoryPulse or 0
  DRAW_BODY_OPTS.tailTension = e.tailWhipTension or 0
  DRAW_BODY_OPTS.coilTension = coilT
  local hFlare = e.hoodFlare or 1.0
  if e.phaseCinematic ~= nil then
    hFlare = max(hFlare, 1.0 + 0.22 * sin(clamp01(m) * PI))
  end
  DRAW_BODY_OPTS.hoodFlare = hFlare
  DRAW_CTX.segs = segs
  DRAW_CTX.m = m
  DRAW_CTX.jawOpen = jawOpen
  DRAW_CTX.fc = fc
  DRAW_CTX.hitFlash = hitFlash
  DRAW_CTX.isExposed = isExposed
  DRAW_CTX.deathProg = deathProg
  DRAW_CTX.faceSign = faceSign
  DRAW_CTX.segFlips = computeSegFlips(segs, faceSign, e.segFlip, st)

  local showAirCascade = (st == "DUNE_LEAP" or st == "CATACLYSM_LEAP") and not hitFlash and deathProg <= 0.02

  if not clipEnabled then
    if hasA then
      M.drawCraterBack(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 1, m, fc, slotA)
      M.drawCraterFront(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 1, m, fc, slotA)
    end
    if hasB then
      M.drawCraterBack(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc, slotB)
      M.drawCraterFront(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc, slotB)
    end
    if showAirCascade then M.drawAirborneSandCascade(segs, m, fc) end
    DRAW_CTX.bucketFilter = nil
    renderWormCb()
  else
    local hasB0, hasB1, hasB2, b1Min, b1Max, b2Min, b2Max = assignClipBuckets(segs, st, hasHoleA, craterA, hasHoleB, craterB)
    local bucket1IsHead = (st == "BURROW_DIVE" or st == "CATACLYSM_WINDUP")
      or (hasB1 and b1Min == 1 and b1Max < SEG_COUNT)
    local bucket2IsTail = (hasB2 and b2Max == SEG_COUNT and b2Min > 1)

    if hasA then
      M.drawCraterBack(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 1, m, fc, slotA)
    end
    if hasB then
      M.drawCraterBack(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc, slotB)
    end

    if not bucket1IsHead then
      if hasB1 then
        DRAW_CTX.bucketFilter = 1
        vg.clip(clipMaskCrater1, renderWormCb)
      end
      if hasA then
        M.drawCraterFront(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 1, m, fc, slotA)
      end
      if bucket2IsTail then
        DRAW_CTX.bucketFilter = 2
        vg.clip(clipMaskCrater2, renderWormCb)
        if hasB then
          M.drawCraterFront(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc, slotB)
        end
      elseif hasB and not hasB2 then
        M.drawCraterFront(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc, slotB)
      end
      if hasB0 then
        if showAirCascade then M.drawAirborneSandCascade(segs, m, fc) end
        DRAW_CTX.bucketFilter = 0
        renderWormCb()
      end
      if hasB2 and not bucket2IsTail then
        DRAW_CTX.bucketFilter = 2
        vg.clip(clipMaskCrater2, renderWormCb)
        if hasB then
          M.drawCraterFront(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc, slotB)
        end
      end
    else
      if bucket2IsTail then
        DRAW_CTX.bucketFilter = 2
        vg.clip(clipMaskCrater2, renderWormCb)
        if hasB then
          M.drawCraterFront(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc, slotB)
        end
      elseif hasB and not hasB2 then
        M.drawCraterFront(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc, slotB)
      end
      if hasB0 then
        if showAirCascade then M.drawAirborneSandCascade(segs, m, fc) end
        DRAW_CTX.bucketFilter = 0
        renderWormCb()
      end
      if hasB1 then
        DRAW_CTX.bucketFilter = 1
        vg.clip(clipMaskCrater1, renderWormCb)
      end
      if hasA then
        M.drawCraterFront(craterA.x, craterA.y, craterA.rx or 66, craterA.ry or 28, craterA.open or 1, m, fc, slotA)
      end
      if hasB2 and not bucket2IsTail then
        DRAW_CTX.bucketFilter = 2
        vg.clip(clipMaskCrater2, renderWormCb)
        if hasB then
          M.drawCraterFront(craterB.x, craterB.y, craterB.rx or 66, craterB.ry or 28, craterB.open or 1, m, fc, slotB)
        end
      end
    end
    DRAW_CTX.bucketFilter = nil
  end
  if e.actionState == "TAIL_WHIP" and not hitFlash and deathProg <= 0.02 then
    drawTailWhipSlashArc(e, segs, m, fc)
  end
  if coilT > 0.40 and not hitFlash and deathProg <= 0.02 then
    drawCoilAnchorDust(segs, m, fc, coilT, e.coilDashAngle or e.angle or 0)
  end
  if deathProg > 0.70 and not hitFlash then
    drawDeathSandBurial(segs, deathProg, m, fc)
  end
  DRAW_CTX.segFlips = nil

  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

-- Self-contained 600-frame Zero-GC, Zero-Triangulation & low/medium/high quality test
function M.runZeroGcUnitTest()
  local lg = love.graphics
  local barks = require("src.systems.barks")
  local prevVis = graphicsQuality.getVisualQuality()
  local prevC = lg.getCanvas()
  local prevJit = jit and jit.status and jit.status()
  local origTri = love.math.triangulate
  local testC = nil
  local triCalls = 0
  local memDelta600 = 0
  local lowDelta, medDelta, highDelta = 0, 0, 0

  local function clonePose(poseKind, opts)
    local tmp = M.buildPoseChain(SCRATCH.segs, poseKind, opts)
    local out = {}
    for i = 1, #tmp do
      local s = tmp[i]
      out[i] = {
        x = s.x, y = s.y, z = s.z, angle = s.angle,
        radius = s.radius, spacing = s.spacing, submerged = s.submerged,
        sx = s.sx, sy = s.sy, tx = s.tx, ty = s.ty, nx = s.nx, ny = s.ny,
        segDist = s.segDist, depth = s.depth,
      }
    end
    return out
  end

  local function triHook(...)
    triCalls = triCalls + 1
    return origTri(...)
  end

  local ok, err = pcall(function()
    testC = lg.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })

    assert(shouldClipCraterForState({ actionState = nil }) == true, "nil actionState keeps static clip")

    -- Phase 01: Dynamic crater cross-section aperture assertions
    assert(M.BODY_PARTS.computeCraterTargetAperture == M.computeCraterTargetAperture,
      "computeCraterTargetAperture must be exposed on M.BODY_PARTS")
    local apSegs = clonePose("coil_s", { x = 0, y = 0, facing = 1, phase = 0 })
    for i = 1, SEG_COUNT do
      apSegs[i].x = 500; apSegs[i].y = 500; apSegs[i].z = 40; apSegs[i].radius = SEG_RADII[i]
    end
    -- Head (r=39) crossing z=0
    apSegs[2].x = 0; apSegs[2].y = 0; apSegs[2].z = 12; apSegs[2].radius = 39
    apSegs[3].x = 0; apSegs[3].y = 0; apSegs[3].z = -12; apSegs[3].radius = 39
    local headPitRx0, headPitRy0 = M.computeCraterTargetAperture(apSegs, { x = 0, y = 0, rx = 68, open = 1, targetOpen = 1, burstEnergy = 0 }, 68)
    local headPitRx1 = M.computeCraterTargetAperture(apSegs, { x = 0, y = 0, rx = 68, open = 1, targetOpen = 1, burstEnergy = 1.0 }, 68)
    assert(headPitRx0 >= 42 and headPitRx0 <= 60, string.format("head pitRx out of range [42..60]: %.2f", headPitRx0))
    assert(headPitRx1 > headPitRx0 and headPitRx1 <= 60, string.format("head burst pitRx invalid: %.2f (base=%.2f)", headPitRx1, headPitRx0))
    assert(abs(headPitRy0 - headPitRx0 * 0.42) < 1e-3, "pitRy must equal pitRx * 0.42")
    -- Pre-tail (r=14) crossing z=0
    apSegs[2].x = 500; apSegs[2].z = 40
    apSegs[3].x = 500; apSegs[3].z = 40
    apSegs[14].x = 0; apSegs[14].y = 0; apSegs[14].z = 10; apSegs[14].radius = 14
    apSegs[15].x = 0; apSegs[15].y = 0; apSegs[15].z = -10; apSegs[15].radius = 14
    local tailPitRx = M.computeCraterTargetAperture(apSegs, { x = 0, y = 0, rx = 68, open = 1, targetOpen = 1, burstEnergy = 0 }, 68)
    assert(tailPitRx >= 15 and tailPitRx <= 24 and tailPitRx < headPitRx0 * 0.50,
      string.format("tail pitRx invalid: %.2f (head=%.2f)", tailPitRx, headPitRx0))
    -- closingOnly with surface segments (z=0) must return 0
    apSegs[14].z = 0; apSegs[15].z = 0
    local closedPitRx = M.computeCraterTargetAperture(apSegs, { x = 0, y = 0, rx = 68, open = 0.8, targetOpen = 0, burstEnergy = 0 }, 68)
    assert(closedPitRx == 0, "closing crater must ignore ground-crawling z=0 segments, got " .. tostring(closedPitRx))

    -- Phase 02 / 5-Act SPAWN_INTRO (540f): jaw/act synchronization asserts
    local act15, _, jaw15, sub15 = apophisIntro.getActInfo(0.15)
    assert(act15 == 0 and jaw15 == 0 and sub15 == true,
      string.format("SPAWN_INTRO p=0.15 must be act 0 submerged jaw=0, got act=%s jaw=%.3f sub=%s", tostring(act15), jaw15, tostring(sub15)))
    local act40, _, jaw40, sub40 = apophisIntro.getActInfo(0.40)
    assert(act40 == 1 and jaw40 == 0 and sub40 == true,
      string.format("SPAWN_INTRO p=0.40 must be act 1 submerged jaw=0, got act=%s jaw=%.3f sub=%s", tostring(act40), jaw40, tostring(sub40)))
    local act66, _, jaw66 = apophisIntro.getActInfo(0.66)
    assert(act66 == 2 and jaw66 > 0.05 and jaw66 <= 0.25,
      string.format("SPAWN_INTRO p=0.66 must be act 2 with jaw in (0.05,0.25], got act=%s jaw=%.3f", tostring(act66), jaw66))
    local act745, _, jaw745 = apophisIntro.getActInfo(0.745)
    assert(act745 == 3 and jaw745 >= 0.95,
      string.format("SPAWN_INTRO p=0.745 must be act 3 with maw open >=0.95 before roar, got act=%s jaw=%.3f", tostring(act745), jaw745))
    local act80, _, jaw80 = apophisIntro.getActInfo(0.80)
    assert(act80 == 3 and jaw80 >= 0.98,
      string.format("SPAWN_INTRO p=0.80 must be act 3 with maw >=0.98, got act=%s jaw=%.3f", tostring(act80), jaw80))
    local act99, _, jaw99 = apophisIntro.getActInfo(0.99)
    assert(act99 == 4 and jaw99 >= 0.54 and jaw99 <= 0.62,
      string.format("SPAWN_INTRO p=0.99 must be act 4 with jaw in [0.54,0.62], got act=%s jaw=%.3f", tostring(act99), jaw99))
    for _, stOff in ipairs({
      "LEAP_WINDUP", "RECOVERY", "CHASE", "DEATH_COLLAPSE", "STAGGERED_EXPOSED",
      "PHASE_TRANSITION", "ACID_BILE_BARRAGE", "QUICKSAND_MAW", "BROOD_SPAWN", "SERPENT_COIL_DASH",
    }) do
      assert(shouldClipCraterForState({ actionState = stOff }) == false, "crater clip must be off in " .. stOff)
    end
    for _, stOn in ipairs({
      "SPAWN_INTRO", "BURROW_DIVE", "AMBUSH_BREACH", "DUNE_LEAP", "LEAP_EXIT",
      "CATACLYSM_WINDUP", "CATACLYSM_BREACH_STRIKE", "CATACLYSM_DIVE", "CATACLYSM_LEAP",
    }) do
      assert(shouldClipCraterForState({ actionState = stOn }) == true, "crater clip must be on in " .. stOn)
    end

    local segsP1       = clonePose("coil_s",         { x = 256, y = 128, facing = 1, phase = 0.2 })
    local segsEc       = clonePose("breach_upright", { x = 256, y = 128, facing = 1, phase = 0.0 })
    local segsLeap     = clonePose("dune_leap",      { x = 256, y = 128, facing = 1, spanHalf = 164, zMax = 140 })
    local segsLeapLand = clonePose("dune_leap",      { x = 256, y = 128, facing = 1, spanHalf = 164, zMax = 140 })
    segsLeapLand[1].z = -24; segsLeapLand[1].submerged = true
    segsLeapLand[2].z = -6;  segsLeapLand[2].submerged = false
    local segsP2       = clonePose("coil_s",         { x = 256, y = 128, facing = 1, phase = 0.2 })
    local crestTrail = {}
    for i = 1, 8 do
      local u = (i - 1) / 7
      crestTrail[i] = { x = 100 + u * 96, y = 150 - sin(u * 2.2) * 10, r = 20 + u * 13 }
    end
    local crestTrail14 = {}
    for k = 1, 14 do
      crestTrail14[k] = { x = 160 + (14 - k) * 14, y = 152 + sin(k * 0.55) * 10 }
    end
    assert(abs(tiltFromAngle(0, 0.22)) < 1e-6, "tiltFromAngle(0) must be 0")
    assert(abs(tiltFromAngle(PI, 0.22)) < 1e-6, "tiltFromAngle(PI) must be 0")
    assert(abs(tiltFromAngle(-PI, 0.22)) < 1e-6, "tiltFromAngle(-PI) must be 0")
    assert(abs(tiltFromAngle(PI - 0.01, 0.22) - tiltFromAngle(-PI + 0.01, 0.22)) < 0.01,
      "tiltFromAngle must be continuous across +-PI")

    local eP1 = {
      bossId = 5, x = 256, y = 128, facing = 1, segments = segsP1,
      morphProgress = 0.0, jawOpen = 0.85, sensoryPulse = 0.0, hoodFlare = 1.0,
      isExposed = false, hitFlash = 0, drawShadows = true,
    }
    local eEc = {
      bossId = 5, x = 256, y = 128, facing = 1, segments = segsEc,
      morphProgress = 0.5, jawOpen = 0.78, sensoryPulse = 0.5, hoodFlare = 1.15,
      isExposed = false, hitFlash = 0, drawShadows = true,
      craterA = { x = 256, y = 196, rx = 76, ry = 30, open = 1.0 },
    }
    local eLeap = {
      bossId = 5, x = 256, y = 128, facing = 1, segments = segsLeap,
      morphProgress = 0.0, jawOpen = 0.0, sensoryPulse = 0.0, hoodFlare = 1.0,
      isExposed = false, hitFlash = 0, drawShadows = true,
      craterA = { x = 92, y = 196, rx = 68, ry = 28, open = 1.0 },
      craterB = { x = 420, y = 196, rx = 68, ry = 28, open = 1.0 },
    }
    local eLeapLand = {
      bossId = 5, x = 256, y = 128, facing = 1, actionState = "DUNE_LEAP", segments = segsLeapLand,
      morphProgress = 1.0, jawOpen = 0.0, sensoryPulse = 0.0, hoodFlare = 1.0,
      isExposed = false, hitFlash = 0, drawShadows = true,
      craterA = { x = 92, y = 196, rx = 68, ry = 28, open = 1.0 },
      craterB = { x = 420, y = 196, rx = 68, ry = 28, open = 1.0 },
    }
    local segsLeapExit = clonePose("dune_leap", { x = 256, y = 128, facing = 1, spanHalf = 164, zMax = 140 })
    local eLeapDyn = {
      bossId = 5, x = 256, y = 128, facing = 1, actionState = "DUNE_LEAP", segments = segsLeap,
      morphProgress = 0.0, jawOpen = 0.0, sensoryPulse = 0.0, hoodFlare = 1.0,
      isExposed = false, hitFlash = 0, drawShadows = true,
      craterA = { x = 92, y = 196, rx = 68, ry = 28, open = 0.72, targetOpen = 0.0, pitRx = 18, pitRy = 7.6, slumpRx = 38, slumpRy = 16.7, burstEnergy = 0.0, collapseVel = 0.82 },
      craterB = { x = 420, y = 196, rx = 70, ry = 29, open = 0.0, targetOpen = 0.0, pitRx = 0, pitRy = 0, slumpRx = 32, slumpRy = 14.1, burstEnergy = 0.0, collapseVel = 0.30 },
    }
    local eLeapDynBurst = {
      bossId = 5, x = 256, y = 128, facing = 1, actionState = "DUNE_LEAP", segments = segsLeapLand,
      morphProgress = 0.5, jawOpen = 0.0, sensoryPulse = 0.0, hoodFlare = 1.0,
      isExposed = false, hitFlash = 0, drawShadows = true,
      craterA = { x = 92, y = 196, rx = 68, ry = 28, open = 0.25, targetOpen = 0.0, pitRx = 0, pitRy = 0, slumpRx = 26, slumpRy = 11.4, burstEnergy = 0.0, collapseVel = 0.22 },
      craterB = { x = 420, y = 196, rx = 70, ry = 29, open = 1.0, targetOpen = 1.0, pitRx = 52, pitRy = 21.8, slumpRx = 82, slumpRy = 36.1, burstEnergy = 0.92, collapseVel = 0.0 },
    }
    local eLeapExit = {
      bossId = 5, x = 256, y = 128, facing = 1, actionState = "LEAP_EXIT", segments = segsLeapExit,
      morphProgress = 0.0, jawOpen = 0.25, sensoryPulse = 0.0, hoodFlare = 1.0,
      isExposed = false, hitFlash = 0, drawShadows = true,
      craterA = { x = 92, y = 196, rx = 68, ry = 28, open = 0.45, targetOpen = 0.0 },
      craterB = { x = 420, y = 196, rx = 68, ry = 28, open = 0.90, targetOpen = 0.0 },
    }
    local eCatDive = {
      bossId = 5, x = 256, y = 128, facing = 1, actionState = "CATACLYSM_DIVE", segments = segsEc,
      morphProgress = 1.0, jawOpen = 0.0, sensoryPulse = 0.0, hoodFlare = 1.15,
      isExposed = false, hitFlash = 0, drawShadows = true,
      craterA = { x = 256, y = 196, rx = 76, ry = 30, open = 1.0, targetOpen = 1.0 },
    }
    local eCatRepos = {
      bossId = 5, x = 256, y = 168, angle = -0.22,
      actionState = "CATACLYSM_BURROW_REPOSITION", isSubmerged = true, morphProgress = 1.0,
      crestTrail = crestTrail, crestTrailCount = 8, drawShadows = false,
      craterA = { x = 256, y = 196, rx = 76, ry = 30, open = 0.85, targetOpen = 0.0 },
    }
    local eRec = {
      bossId = 5, x = 256, y = 128, facing = 1, actionState = "RECOVERY", segments = segsP1,
      morphProgress = 0.0, jawOpen = 0.34, sensoryPulse = 0.0, hoodFlare = 1.0,
      isExposed = false, hitFlash = 0, drawShadows = true,
      craterA = { x = 256, y = 160, rx = 76, ry = 30, open = 0.8 },
    }
    local eP2 = {
      bossId = 5, x = 256, y = 128, facing = 1, segments = segsP2,
      morphProgress = 1.0, jawOpen = 0.65, sensoryPulse = 0.4, hoodFlare = 1.18,
      isExposed = false, hitFlash = 0, drawShadows = true,
    }
    local eSub = {
      bossId = 5, x = 210, y = 152, angle = -0.14,
      actionState = "SUBTERRANEAN", morphProgress = 0.0,
      crestTrail = crestTrail, crestTrailCount = 8, drawShadows = false,
    }
    local eSub14 = {
      bossId = 5, x = 160, y = 152, angle = 3.09,
      actionState = "SUBTERRANEAN", morphProgress = 0.0,
      crestTrail = crestTrail14, crestTrailCount = 14, drawShadows = false,
    }
    local eIntro = {
      bossId = 5, x = 256, y = 128, facing = 1,
      actionState = "SPAWN_INTRO", introDuration = 540, introTimer = 270,
      introBreachX = 256, introBreachY = 128, introStartX = -4, introStartY = 146,
      drawShadows = true,
    }
    local eDeath = {
      bossId = 5, x = 256, y = 128, facing = 1, segments = segsP2,
      actionState = "DEATH_COLLAPSE", deathProgress = 0.5, morphProgress = 1.0,
      jawOpen = 0.5, drawShadows = true,
    }
    local spCol = { 0.85, 0.66, 0.34 }
    local mockPlayer = { x = segsLeap[6].sx, y = segsLeap[6].sy, radius = 14 }
    assert(M.getSortY(eSub, mockPlayer) == -1e9, "submerged Apophis must sort at -1e9")
    assert(M.getSortY({ actionState = "DUNE_LEAP", segments = segsLeap }, mockPlayer) > mockPlayer.y + 7.7,
      "airborne DUNE_LEAP must sort above player")
    local towerMock = { actionState = "AMBUSH_BREACH", y = 100, craterA = { open = 1.0, y = 128 } }
    local towerSort = M.getSortY(towerMock, { x = 0, y = 100 })
    assert(towerSort > 100 + 7.7 and towerSort < 150 + 7.7, "tower sortY must split at craterA.y")
    local chaseSort = M.getSortY({ actionState = "CHASE", y = 128, segments = segsP1 }, mockPlayer)
    assert(chaseSort == chaseSort, "ground crawl sortY must be finite")

    -- Fase 11: head aim blend pulls s1 (78%) & s2 (32%) toward target even when headZ > 0
    local aimSegs = { { angle = -0.80, tx = 0.70, ty = -0.71 }, { angle = -0.50, tx = 0.88, ty = -0.48 } }
    M.applyHeadAimBlend(aimSegs, "ACID_BILE_BARRAGE", 2.46)
    local expA1 = -0.80 + wrapAngleDiff(2.46 - (-0.80)) * 0.78
    local expA2 = -0.50 + wrapAngleDiff(2.46 - (-0.50)) * 0.32
    assert(abs(wrapAngleDiff(aimSegs[1].angle - expA1)) < 1e-4
      and abs(wrapAngleDiff(aimSegs[2].angle - expA2)) < 1e-4,
      "applyHeadAimBlend must blend s1=78% and s2=32% toward aimAngle")
    local noAimSegs = { { angle = -0.80, tx = 0.70, ty = -0.71 }, { angle = -0.50, tx = 0.88, ty = -0.48 } }
    M.applyHeadAimBlend(noAimSegs, "CHASE", 2.46)
    assert(abs(noAimSegs[1].angle - (-0.80)) < 1e-6, "applyHeadAimBlend must not alter CHASE")

    local segsBurrowDive = clonePose("breach_upright", { x = 256, y = 128, facing = 1, phase = 0.0 })
    for i = 1, SEG_COUNT do
      local u = (i - 1) / (SEG_COUNT - 1)
      local zVal = lerp(12, -60, u)
      segsBurrowDive[i].z = zVal
      segsBurrowDive[i].submerged = (zVal < -12)
    end
    local eBurrowDive = {
      bossId = 5, x = 256, y = 128, facing = 1, actionState = "BURROW_DIVE", segments = segsBurrowDive,
      morphProgress = 0.0, jawOpen = 0.0, sensoryPulse = 0.0, hoodFlare = 1.0,
      isExposed = false, hitFlash = 0, drawShadows = true,
      craterA = { x = 256, y = 196, rx = 68, ry = 28, open = 1.0, targetOpen = 1.0 },
    }

    -- Fase 13: asymmetric lance placement & submerged fade-out assertions
    assert(#mats.LANCE_SEG_ORDER == 4, "LANCE_SEG_ORDER must contain 4 lances")
    local expectedLanceOrder = { 11, 8, 5, 3 }
    for li = 1, 4 do
      local sIdx = mats.LANCE_SEG_ORDER[li]
      assert(sIdx == expectedLanceOrder[li] and mats.LANCE_DEFS[sIdx] ~= nil,
        "LANCE_SEG_ORDER/LANCE_DEFS mismatch at index " .. tostring(li))
    end
    for aIdx = 1, 4 do
      for bIdx = aIdx + 1, 4 do
        local sa, sb = mats.LANCE_SEG_ORDER[aIdx], mats.LANCE_SEG_ORDER[bIdx]
        if abs(sa - sb) <= 2 then
          local dAng = abs(wrapAngleDiff(mats.LANCE_DEFS[sa].tilt - mats.LANCE_DEFS[sb].tilt))
          assert(dAng < 2.6, string.format("Lances %d and %d must not be antiparallel (dAng=%.2f)", sa, sb, dAng))
        end
      end
    end
    assert(abs(apophisSegments.getLanceSubmergeFade({ z = 0, submerged = false }) - 1.0) < 1e-4, "lance fade at z=0 surfaced")
    assert(abs(apophisSegments.getLanceSubmergeFade({ z = -18, submerged = true }) - 0.5) < 1e-4, "lance fade at z=-18 submerged")
    assert(abs(apophisSegments.getLanceSubmergeFade({ z = -28, submerged = true }) - 0.0) < 1e-4, "lance fade at z=-28 submerged")
    assert(abs(apophisSegments.getLanceSubmergeFade({ z = -60, submerged = true }) - 0.0) < 1e-4, "lance fade at z=-60 submerged")
    assert(abs(apophisSegments.getLanceSubmergeFade({ z = 0, submerged = true }) - 0.0) < 1e-4, "lance fade at z=0 submerged")

    -- Fase 22: death curves (cohesive body alpha in Beat 3, head->tail fracture, agony glow)
    assert(abs(getDeathBodyAlpha(0.0) - 1.0) < 1e-4, "death body alpha at 0.0 must be 1.0")
    assert(abs(getDeathBodyAlpha(0.59) - 1.0) < 1e-4, "death body alpha at 0.59 must stay 1.0")
    assert(abs(getDeathBodyAlpha(0.72) - 1.0) < 1e-4, "death body alpha at 0.72 must stay 1.0")
    assert(getDeathBodyAlpha(0.86) > 0.1 and getDeathBodyAlpha(0.86) < 0.8, "death body alpha at 0.86 must fade smoothly")
    assert(abs(getDeathBodyAlpha(1.0) - 0.0) < 1e-4, "death body alpha at 1.0 must reach 0.0")
    assert(getSegDeath(0.38, 1) == 0 and getSegDeath(0.59, 1) > getSegDeath(0.59, 16), "getSegDeath must sweep head->tail")
    assert(getDeathAgonyGlow(0.20, 1) > 0.5 and getDeathAgonyGlow(0.90, 1) == 0, "getDeathAgonyGlow curve mismatch")

    local function drawAllRegimes(f)
      eP1.facing = ((f % 2) == 0) and 1 or -1
      eP1.jawOpen = (f % 3 == 0) and 0.0 or 0.85
      eP1.isExposed = (f % 5 == 0)
      eP1.hitFlash = (f % 7 == 0) and 5 or 0
      eP1.actionState = "ACID_BILE_BARRAGE"
      eP1.angle = 2.46
      eP1.coilTension = (f % 2 == 0) and 0.85 or 0.0
      M.draw(eP1, f, nil)
      eP1.coilTension = 0.0
      eP1.actionState = nil
      eP1.angle = nil

      eSub.morphProgress = (f % 2 == 0) and 0.0 or 0.85
      M.draw(eSub, f, nil)
      eSub14.angle = (f % 2 == 0) and 3.09 or -3.02
      eSub14.morphProgress = (f % 2 == 0) and 0.0 or 1.0
      M.draw(eSub14, f, nil)

      local ip = ((f - 1) % 20) / 19
      eIntro.introTimer = 540 * (1.0 - ip)
      eIntro.facing = (f % 2 == 0) and 1 or -1
      M.draw(eIntro, f, nil)

      eEc.morphProgress = ((f - 1) % 20) / 19
      eEc.hoodFlare = 1.0 + 0.22 * sin(eEc.morphProgress * PI)
      eEc.hitFlash = (f % 7 == 0) and 5 or 0
      M.draw(eEc, f, nil)

      eLeap.morphProgress = (f % 2 == 0) and 0.0 or 1.0
      eLeap.hitFlash = (f % 7 == 0) and 5 or 0
      M.draw(eLeap, f, nil)
      M.drawShadowMapSilhouettes(eLeap, 0.88, 0.30, 1.0)
      eLeap.actionState = "DUNE_LEAP"
      M.drawHeroUnderArchMarker(eLeap, mockPlayer, f)
      eLeap.actionState = nil
      eLeapLand.morphProgress = (f % 2 == 0) and 0.0 or 1.0
      M.draw(eLeapLand, f, nil)
      eLeapDyn.morphProgress = (f % 3 == 0) and 1.0 or ((f % 3 == 1) and 0.5 or 0.0)
      M.draw(eLeapDyn, f, nil)
      eLeapDynBurst.morphProgress = (f % 3 == 0) and 1.0 or ((f % 3 == 1) and 0.5 or 0.0)
      M.draw(eLeapDynBurst, f, nil)
      if f % 2 == 0 then
        segsLeapExit[1].x = 420; segsLeapExit[1].y = 196; segsLeapExit[1].z = -5; segsLeapExit[1].submerged = false
      else
        segsLeapExit[1].x = 445; segsLeapExit[1].y = 196; segsLeapExit[1].z = 14; segsLeapExit[1].submerged = false
      end
      eLeapExit.morphProgress = (f % 2 == 0) and 0.0 or 1.0
      M.draw(eLeapExit, f, nil)
      M.draw(eCatDive, f, nil)
      M.draw(eBurrowDive, f, nil)
      M.draw(eCatRepos, f, nil)
      M.draw(eRec, f, nil)

      eP2.facing = (f % 2 == 0) and 1 or -1
      eP2.jawOpen = (f % 3 == 0) and 0.0 or 0.65
      eP2.isExposed = (f % 5 == 0)
      eP2.hitFlash = (f % 7 == 0) and 5 or 0
      eP2.coilTension = (f % 2 == 0) and 0.85 or 0.0
      M.draw(eP2, f, nil)
      eP2.coilTension = 0.0

      eDeath.deathProgress = ((f - 1) % 10) / 9
      M.draw(eDeath, f, nil)
      M.drawShadowMapSilhouettes(eDeath, 0.88, 0.30, 1.0)

      vg.push()
      barks.drawAnimatedBossHead("BOSS_5", 80, 80, 20, f * 0.05, false, spCol)
      barks.drawAnimatedBossHead("BOSS_5", 140, 80, 20, f * 0.05, true, spCol)
      vg.pop()
    end

    -- Phase A: Warmup across low/medium/high (caches colors, subPaths & LuaJIT traces)
    local modes = { "low", "medium", "high" }
    for mIdx = 1, 3 do
      graphicsQuality.setVisualQuality(modes[mIdx])
      lg.setCanvas({ testC, stencil = true })
      lg.clear(0, 0, 0, 1)
      vg.reset()
      for f = 1, 20 do
        drawAllRegimes(f)
      end
      vg.reset()
    end

    -- Phase B: 600 continuous frames in "high" with GC stopped & JIT disabled/flushed
    -- so collectgarbage("count") measures pure runtime Lua allocations without JIT/side-trace heap noise.
    graphicsQuality.setVisualQuality("high")
    lg.setCanvas({ testC, stencil = true })
    lg.clear(0, 0, 0, 1)
    vg.reset()

    -- Fase 14: smoke check continuous ground shadow ribbon + isolated segment (zero triangulation)
    triCalls = 0
    love.math.triangulate = triHook
    M.drawGroundShadows(segsLeap, 0.0, false, 0.0, 0.85)
    local segsIso = clonePose("coil_s", { x = 256, y = 128, facing = 1, phase = 0.0 })
    for i = 2, SEG_COUNT do segsIso[i].submerged = true; segsIso[i].z = -24 end
    M.drawGroundShadows(segsIso, 0.0, false, 0.0, 0.0)
    eLeap.coilTension = 0.85
    M.drawShadowMapSilhouettes(eLeap, 0.88, 0.30, 1.0)
    eLeap.coilTension = 0.0
    local crestTrail22 = {}
    for k = 1, 22 do
      local u = (k - 1) / 21
      crestTrail22[k] = {
        x = 160 + (22 - k) * 12,
        y = 152 + sin(u * PI * 1.85) * 26,
        r = lerp(16, 46, u),
        age = (22 - k) * 1.6,
      }
    end
    -- Fase 19/Phase 03: smoke check 3-wave seismic crest across 6 angles x F1/F2 + nil trail
    local crestAngles = { 0, 0.7, PI * 0.5, 3.09, -3.02, -PI * 0.5 }
    for ai = 1, #crestAngles do
      M.drawSubterraneanCrest(256, 128, crestAngles[ai], 0.0, 45, crestTrail22, 22)
      M.drawSubterraneanCrest(256, 128, crestAngles[ai], 1.0, 45, crestTrail22, 22)
    end
    M.drawSubterraneanCrest(256, 128, 3.09, 0.0, 45, nil, 0)
    M.drawSubterraneanCrest(256, 128, -3.02, 1.0, 45, nil, 0)
    -- Fase 22: smoke check DEATH_COLLAPSE across Beats 1/2/3 with hitFlash=7 (zero triangulation)
    local prevDeathHit = eDeath.hitFlash
    local prevDeathProg = eDeath.deathProgress
    eDeath.hitFlash = 7
    for _, dpTest in ipairs({ 0.20, 0.59, 0.86 }) do
      eDeath.deathProgress = dpTest
      M.draw(eDeath, 45, nil)
    end
    eDeath.hitFlash = prevDeathHit
    eDeath.deathProgress = prevDeathProg
    -- Phase 06: smoke check SAND_LEAP_LAND organic telegraph (F1 p=0.45 & F2 p=0.85, zero triangulation)
    local hazRen = require("src.render.hazardsRenderer")
    local leapTelWorld = {
      bossTelegraphs = {
        { type = "SAND_LEAP_LAND", startX = 92, startY = 186, x = 420, y = 186, radius = 104, timer = 44, maxTimer = 80, isPhase2 = false, morph = 0.0 },
        { type = "SAND_LEAP_LAND", startX = 92, startY = 186, x = 320, y = 260, radius = 104, timer = 12, maxTimer = 80, isPhase2 = true,  morph = 1.0 },
      },
    }
    hazRen.drawBossTelegraphsForTest(leapTelWorld, 45, 1.0)
    -- Phase 07: smoke check multi-lobed obsidian-green isApophisBile puddles (high & low, zero triangulation)
    local bileWorld = {
      acidPuddles = {
        { x = 140, y = 160, radius = 38, life = 220, maxLife = 240, isApophisBile = true, seed = 11.4 },
        { x = 250, y = 210, radius = 46, life = 230, maxLife = 240, isApophisBile = true, seed = 29.7 },
        { x = 350, y = 180, radius = 35, life = 190, maxLife = 240, isApophisBile = true, seed = 47.2 },
      },
    }
    graphicsQuality.setVisualQuality("high")
    hazRen.drawGroundHazards(bileWorld, 45, nil)
    graphicsQuality.setVisualQuality("low")
    hazRen.drawGroundHazards(bileWorld, 45, nil)
    graphicsQuality.setVisualQuality("high")
    -- TAIL_WHIP crescent slash VFX smoke check (F1 & F2, zero triangulation & balanced vg stack)
    local spTw0, sdTw0 = vg.getStackDepth()
    eP1.actionState = "TAIL_WHIP"; eP1.phase = 1; eP1.tailWhipSweepProg = 0.46
    eP1.tailWhipRadius = 152; eP1.tailWhipDir = 1; eP1.tailWhipCenterAng = 0
    eP1.tailWhipArcHalf = PI * 0.40; eP1.tailWhipStartAng = -PI * 0.40; eP1.tailWhipTipAng = 0.05
    M.draw(eP1, 45, nil)
    eP1.actionState = "CHASE"; eP1.tailWhipSweepProg = 0
    eP2.actionState = "TAIL_WHIP"; eP2.phase = 2; eP2.tailWhipSweepProg = 0.46
    eP2.tailWhipRadius = 168; eP2.tailWhipDir = -1; eP2.tailWhipCenterAng = PI
    eP2.tailWhipArcHalf = PI * 0.40; eP2.tailWhipStartAng = PI + PI * 0.40; eP2.tailWhipTipAng = PI - 0.05
    M.draw(eP2, 45, nil)
    eP2.actionState = "CHASE"; eP2.tailWhipSweepProg = 0
    local spTw1, sdTw1 = vg.getStackDepth()
    assert(spTw1 == spTw0 and sdTw1 == sdTw0, "vg stack leak drawing TAIL_WHIP crescent slash")
    love.math.triangulate = origTri
    assert(triCalls == 0, "drawGroundShadows/drawSubterraneanCrest/SAND_LEAP_LAND/isApophisBile/TAIL_WHIP smoke check triggered triangulate " .. tostring(triCalls) .. " times")

    vg.push()
    vg.translate(256, 128)
    vg.setAlpha(0.85)
    local sp0, sd0 = vg.getStackDepth()
    local a0 = vg.getAlpha()
    local tx0, ty0 = vg.transformPoint(10, 20)

    triCalls = 0
    love.math.triangulate = triHook
    if jit and jit.off then
      jit.off()
      jit.flush()
    end
    collectgarbage("collect")
    collectgarbage("collect")
    collectgarbage("stop")
    local memBefore = collectgarbage("count")

    for f = 1, 600 do
      if f <= 150 then
        eP1.facing = (f % 2 == 0) and 1 or -1
        eP1.jawOpen = ((f % 30) < 10) and 0.0 or 0.85
        eP1.isExposed = ((f % 15) < 5)
        eP1.hitFlash = (f % 25 == 0) and 5 or 0
        eP1.coilTension = (f % 2 == 0) and 0.85 or 0.0
        M.draw(eP1, f, nil)
        eP1.coilTension = 0.0
        eSub.morphProgress = 0.0
        M.draw(eSub, f, nil)
        eSub14.angle = (f % 2 == 0) and 3.09 or -3.02
        eSub14.morphProgress = (f % 3 == 0) and 1.0 or 0.0
        M.draw(eSub14, f, nil)
        eIntro.introTimer = 540 * (1.0 - ((f - 1) / 149))
        eIntro.facing = (f % 2 == 0) and 1 or -1
        M.draw(eIntro, f, nil)
      elseif f <= 300 then
        local mp = (f - 151) / 149
        eEc.morphProgress = mp
        eEc.jawOpen = 0.78
        eEc.hoodFlare = 1.0 + 0.22 * sin(mp * PI)
        eEc.hitFlash = (f % 30 == 0) and 5 or 0
        M.draw(eEc, f, nil)
      elseif f <= 450 then
        eLeap.morphProgress = (f % 2 == 0) and 0.0 or 1.0
        eLeap.jawOpen = 0.0
        eLeap.hitFlash = (f % 35 == 0) and 5 or 0
        M.draw(eLeap, f, nil)
        eLeapDyn.morphProgress = (f % 3 == 0) and 1.0 or ((f % 3 == 1) and 0.5 or 0.0)
        M.draw(eLeapDyn, f, nil)
        eLeapDynBurst.morphProgress = (f % 3 == 0) and 1.0 or ((f % 3 == 1) and 0.5 or 0.0)
        M.draw(eLeapDynBurst, f, nil)
        M.drawShadowMapSilhouettes(eLeap, 0.88, 0.30, 1.0)
      else
        local u = (f - 451) / 149
        eP2.facing = (f % 2 == 0) and 1 or -1
        eP2.jawOpen = ((f % 30) < 10) and 0.0 or 0.65
        eP2.hoodFlare = 1.0 + 0.24 * sin(f * 0.1)
        eP2.sensoryPulse = 0.5 + 0.5 * sin(f * 0.12)
        eP2.isExposed = ((f % 15) < 5)
        eP2.hitFlash = (f % 25 == 0) and 5 or 0
        eP2.coilTension = (f % 2 == 0) and 0.85 or 0.0
        M.draw(eP2, f, nil)
        eP2.coilTension = 0.0
        eDeath.deathProgress = u
        M.draw(eDeath, f, nil)
        M.drawShadowMapSilhouettes(eDeath, 0.88, 0.30, 1.0)
        vg.push()
        barks.drawAnimatedBossHead("BOSS_5", 80, 80, 20, f * 0.05, false, spCol)
        barks.drawAnimatedBossHead("BOSS_5", 140, 80, 20, f * 0.05, true, spCol)
        vg.pop()
      end

      if (f % 60) == 0 or f == 600 then
        local spNow, sdNow = vg.getStackDepth()
        local aNow = vg.getAlpha()
        local txNow, tyNow = vg.transformPoint(10, 20)
        if spNow ~= sp0 or sdNow ~= sd0 then error("vg stack/stencil depth leak at frame " .. tostring(f)) end
        if abs(aNow - a0) >= 1e-4 then error("vg alpha leak at frame " .. tostring(f)) end
        if abs(txNow - tx0) >= 1e-2 or abs(tyNow - ty0) >= 1e-2 then error("vg transform leak at frame " .. tostring(f)) end
        if lg.getShader() ~= nil then error("shader leak at frame " .. tostring(f)) end
        local bm = lg.getBlendMode()
        if bm ~= "alpha" then error("blendMode leak at frame " .. tostring(f) .. ": " .. tostring(bm)) end
      end
    end

    memDelta600 = collectgarbage("count") - memBefore
    collectgarbage("restart")
    love.math.triangulate = origTri
    vg.pop()

    assert(triCalls == 0, "Apophis zero-GC 600f triggered love.math.triangulate " .. tostring(triCalls) .. " times")
    assert(memDelta600 < 0.5, string.format("Apophis zero-GC 600f memory drift too high: %.2f KB", memDelta600))

    -- Phase C: Separate 60-frame verification for low, medium and high (setVisualQuality outside GC stop)
    for mIdx = 1, 3 do
      local qm = modes[mIdx]
      graphicsQuality.setVisualQuality(qm)
      lg.setCanvas({ testC, stencil = true })
      lg.clear(0, 0, 0, 1)
      vg.reset()
      for f = 1, 2 do
        drawAllRegimes(f)
      end
      local spC0, sdC0 = vg.getStackDepth()
      triCalls = 0
      love.math.triangulate = triHook
      collectgarbage("collect")
      collectgarbage("collect")
      collectgarbage("stop")
      local mb = collectgarbage("count")
      for f = 1, 60 do
        drawAllRegimes(f)
      end
      local delta = collectgarbage("count") - mb
      collectgarbage("restart")
      love.math.triangulate = origTri
      local spC1, sdC1 = vg.getStackDepth()
      assert(spC1 == spC0 and sdC1 == sdC0, "vg stack/stencil leak in mode " .. qm)
      assert(triCalls == 0, "triangulate called in mode " .. qm .. ": " .. tostring(triCalls))
      assert(delta < 0.5, string.format("mode %s memory drift too high: %.2f KB", qm, delta))
      if mIdx == 1 then lowDelta = delta elseif mIdx == 2 then medDelta = delta else highDelta = delta end
      vg.reset()
    end
    if prevJit and jit and jit.on then
      jit.on()
      -- Re-warm hot LuaJIT traces after jit.flush() so startup QA frames stay >= 120 FPS
      graphicsQuality.setVisualQuality("high")
      lg.setCanvas({ testC, stencil = true })
      lg.clear(0, 0, 0, 1)
      vg.reset()
      for f = 1, 12 do
        drawAllRegimes(f)
      end
      vg.reset()
    end
  end)

  love.math.triangulate = origTri
  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
  lg.setShader()
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  vg.reset()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  if testC then testC:release() end
  graphicsQuality.setVisualQuality(prevVis)
  collectgarbage("collect")

  if not ok then
    print("[UNIT APOPHIS ZERO-GC ERR]", tostring(err))
    return false
  end
  print(string.format("[UNIT APOPHIS ZERO-GC] 600f delta=%.2fKB tri=%d low=%.2fKB med=%.2fKB high=%.2fKB", memDelta600, triCalls, lowDelta, medDelta, highDelta))
  return true
end

return M
