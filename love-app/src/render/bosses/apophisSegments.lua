-- Boss 5: Apófis, o Devorador das Dunas — Segments, Continuous Core, Lances, Tail & Ecdysis Shards
-- Zero-GC module extracted from apophisRenderer.lua (Phase 1 modularization).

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

local SEG_COUNT = mats.SEG_COUNT
local LANCE_SEG_ORDER = mats.LANCE_SEG_ORDER
local LANCE_DEFS = mats.LANCE_DEFS
local P1_TAIL_THORNS = mats.P1_TAIL_THORNS
local ECDISE_SHARDS = mats.ECDISE_SHARDS
local DEATH_SHARDS = mats.DEATH_SHARDS
local SEG_CRACKS = mats.SEG_CRACKS

-- Deterministic radial impact cracks around lance entry wounds (zero-GC)
local WOUND_CRACKS = {
  { ang = -2.42, r0 = 2.6, r1 = 10.5, kink =  0.22 },
  { ang = -0.68, r0 = 2.5, r1 = 11.4, kink =  0.18 },
  { ang =  1.65, r0 = 2.5, r1 =  9.6, kink = -0.22 },
}

-- Subtle ventral bone spurs on Phase 1 segments (fraction of segment radius)
local P1_VENTRAL_SPURS = {
  [4] = 0.24,
  [7] = 0.22,
  [10] = 0.19,
}

local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSTAG = mats.PALS.stagger
local PDEATH = mats.PALS.death
local COLS = mats.COLS

local POLY_QUAD  = mats.POLY.QUAD
local POLY_PENT  = mats.POLY.PENT
local POLY_TRI   = mats.POLY.TRI
local POLY_PTS16 = mats.POLY.PTS16
local TMP_C      = mats.POLY.TMP_C

local SCRATCH  = mats.SCRATCH
local SPINE_CX, SPINE_CY = SCRATCH.spineCX, SCRATCH.spineCY

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local lerpColor = mats.lerpColor
local tracePolyN = mats.tracePolyN
local drawEmeraldVeinStroke = mats.drawEmeraldVeinStroke
local getAltPersp = mats.getAltPersp
local getSegDeath = mats.getSegDeath
local getSegPulverize = mats.getSegPulverize
local WIND_DX = cos(-0.22)
local WIND_DY = sin(-0.22)

local function getEcdiseSegM(m, i)
  if m <= 0 then return 0 end
  if m >= 1 then return 1 end
  local segU = (SEG_COUNT - i) / (SEG_COUNT - 1)
  return clamp01((m - segU * 0.42) / 0.58)
end
M.getEcdiseSegM = getEcdiseSegM

-- ============================================================================
-- 1. Continuous Muscular/Chitin Connector Sleeve (Eliminates ALL gaps!)
-- ============================================================================
function M.drawContinuousBodyCore(segs, m, hitFlash, deathProg, bucketArr, bucketFilter)
  local dp = clamp01(deathProg or 0)
  local ink = hitFlash and "#ffffff" or ((m > 0.5) and P2.ink or P1.ink)
  local col = lerpColor(TMP_C, COLS.p1Flesh, COLS.p2Flesh, m)

  for i = SEG_COUNT, 2, -1 do
    local okBucket = true
    if bucketArr and bucketFilter ~= nil then
      local ba, bb = bucketArr[i], bucketArr[i - 1]
      local connBucket = (ba ~= 0) and ba or bb
      okBucket = (connBucket == bucketFilter)
    end
    local segDeath = okBucket and max(getSegDeath(dp, i), getSegDeath(dp, i - 1)) or 0.0
    local segPulv = (okBucket and dp > 0.01) and max(getSegPulverize(dp, i), getSegPulverize(dp, i - 1)) or 0.0
    if okBucket and segPulv < 0.72 then
      local a = segs[i]
      local b = segs[i - 1]
      local coreAlpha = (dp > 0.01 and segPulv > 0.01) and (1.0 - smoothstep(segPulv)) or 1.0
      local ra = a.radius * lerp(0.84, 0.80, m) * getAltPersp(a)
      local rb = b.radius * lerp(0.84, 0.80, m) * getAltPersp(b)
      local dx, dy = b.sx - a.sx, b.sy - a.sy
      local dlen = sqrt(dx * dx + dy * dy)
      if dlen > 0.5 and coreAlpha > 0.02 then
        local px, py = -dy / dlen, dx / dlen
        POLY_QUAD[1], POLY_QUAD[2] = a.sx + px * ra, a.sy + py * ra
        POLY_QUAD[3], POLY_QUAD[4] = b.sx + px * rb, b.sy + py * rb
        POLY_QUAD[5], POLY_QUAD[6] = b.sx - px * rb, b.sy - py * rb
        POLY_QUAD[7], POLY_QUAD[8] = a.sx - px * ra, a.sy - py * ra
        if hitFlash then
          vg.setFillColor(1, 1, 1, coreAlpha)
          tracePolyN(POLY_QUAD, 8); vg.fill()
        else
          vg.setFillColor(col[1], col[2], col[3], coreAlpha)
          tracePolyN(POLY_QUAD, 8); vg.fill()
          if dp > 0.01 and segDeath > 0.02 then
            vg.setFillColor(PDEATH.charInk, segDeath * 0.45 * coreAlpha)
            tracePolyN(POLY_QUAD, 8); vg.fill()
          end
        end
        vg.setStrokeColor(ink, coreAlpha); vg.setLineWidth(2.0)
        vg.beginPath()
        vg.moveTo(POLY_QUAD[1], POLY_QUAD[2]); vg.lineTo(POLY_QUAD[3], POLY_QUAD[4])
        vg.moveTo(POLY_QUAD[7], POLY_QUAD[8]); vg.lineTo(POLY_QUAD[5], POLY_QUAD[6])
        vg.stroke()

        -- Ecdysis emerald fire pulsing right through the cracked under-spine
        if m > 0.08 and m < 0.92 and not hitFlash then
          local eGlow = sin(((m - 0.08) / 0.84) * PI)
          vg.setStrokeColor(P2.emeraldBright, eGlow * 0.88)
          vg.setLineWidth(max(2.0, min(ra, rb) * 0.34))
          vg.beginPath(); vg.moveTo(a.sx, a.sy); vg.lineTo(b.sx, b.sy); vg.stroke()
          vg.setStrokeColor(P2.emeraldCore, eGlow * 0.82)
          vg.setLineWidth(max(1.0, min(ra, rb) * 0.14)); vg.stroke()
        end
      end
    end
  end
end

-- ============================================================================
-- 2. Phase 2 Obsidian-Violet Carapace, Gold Trim & Ivory Spines (100% Convex)
-- ============================================================================
local function drawPhase2DorsalSpine(hw, r, i, hitFlash, detail, rollU)
  local ru = (rollU ~= nil) and clamp01(rollU) or 1.0
  local spH
  if i == 2 then
    spH = r * 0.38
  elseif i >= 3 and i <= 5 then
    spH = r * (0.56 - (i - 3) * 0.03)
  else
    spH = r * lerp(0.46, 0.34, (i - 6) / 9)
  end
  if ru < 0.999 then
    spH = spH * lerp(0.22, 1.0, smoothstep(ru))
  end
  local bx0, by0 =  hw * 0.40, -r * 0.76
  local mfX, mfY =  hw * 0.06, -r * 0.90 - spH * 0.48
  local tipX, tipY = -hw * 0.92, -r * 0.92 - spH
  local mbX, mbY = -hw * 0.36, -r * 0.86 - spH * 0.36
  local bx1, by1 = -hw * 0.32, -r * 0.74

  vg.setFillColor(hitFlash and "#ffffff" or P2.boneLit)
  POLY_QUAD[1], POLY_QUAD[2] = bx0, by0
  POLY_QUAD[3], POLY_QUAD[4] = mfX, mfY
  POLY_QUAD[5], POLY_QUAD[6] = mbX, mbY
  POLY_QUAD[7], POLY_QUAD[8] = bx1, by1
  tracePolyN(POLY_QUAD, 8); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = mfX, mfY
  POLY_TRI[3], POLY_TRI[4] = tipX, tipY
  POLY_TRI[5], POLY_TRI[6] = mbX, mbY
  tracePolyN(POLY_TRI, 6); vg.fill()

  if not hitFlash then
    vg.setFillColor(P2.boneMid)
    POLY_TRI[1], POLY_TRI[2] = tipX, tipY
    POLY_TRI[3], POLY_TRI[4] = mbX, mbY
    POLY_TRI[5], POLY_TRI[6] = bx0 * 0.2 + bx1 * 0.8, by1
    tracePolyN(POLY_TRI, 6); vg.fill()

    if detail then
      vg.setFillColor(P2.boneShade, 0.78)
      POLY_TRI[1], POLY_TRI[2] = tipX, tipY
      POLY_TRI[3], POLY_TRI[4] = mbX, mbY
      POLY_TRI[5], POLY_TRI[6] = bx1, by1
      tracePolyN(POLY_TRI, 6); vg.fill()
    end
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
  vg.setLineWidth(1.75)
  vg.beginPath()
  vg.moveTo(bx0, by0)
  vg.lineTo(mfX, mfY)
  vg.lineTo(tipX, tipY)
  vg.lineTo(mbX, mbY)
  vg.lineTo(bx1, by1)
  vg.stroke()
end

local function drawPhase2VentralBelly(hw, r, i, hitFlash, isExposed, segDeath)
  -- Strictly convex CW heptagon matching cylindrical belly profile
  POLY_PTS16[1],  POLY_PTS16[2]  = -hw * 0.90, 0
  POLY_PTS16[3],  POLY_PTS16[4]  =  hw * 0.90, 0
  POLY_PTS16[5],  POLY_PTS16[6]  =  hw * 0.96, r * 0.50
  POLY_PTS16[7],  POLY_PTS16[8]  =  hw * 0.72, r * 0.92
  POLY_PTS16[9],  POLY_PTS16[10] =  0,         r * 1.03
  POLY_PTS16[11], POLY_PTS16[12] = -hw * 0.68, r * 0.93
  POLY_PTS16[13], POLY_PTS16[14] = -hw * 0.96, r * 0.50

  vg.setFillColor(hitFlash and "#ffffff" or P2.bellyMid)
  tracePolyN(POLY_PTS16, 14); vg.fill()

  if not hitFlash then
    -- Upper lateral lit plum band
    POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.90, r * 0.06
    POLY_QUAD[3], POLY_QUAD[4] =  hw * 0.90, r * 0.06
    POLY_QUAD[5], POLY_QUAD[6] =  hw * 0.92, r * 0.42
    POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.92, r * 0.42
    vg.setFillColor(P2.bellyLit)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- Deep underside shadow pentagon
    POLY_PENT[1], POLY_PENT[2] = -hw * 0.88, r * 0.58
    POLY_PENT[3], POLY_PENT[4] =  hw * 0.88, r * 0.58
    POLY_PENT[5], POLY_PENT[6] =  hw * 0.72, r * 0.92
    POLY_PENT[7], POLY_PENT[8] =  0,         r * 1.03
    POLY_PENT[9], POLY_PENT[10] = -hw * 0.68, r * 0.93
    vg.setFillColor(P2.bellyDark)
    tracePolyN(POLY_PENT, 10); vg.fill()

    -- Contact shadow cast by the overhanging dorsal carapace edge
    POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.86, r * 0.04
    POLY_QUAD[3], POLY_QUAD[4] =  hw * 0.84, r * 0.04
    POLY_QUAD[5], POLY_QUAD[6] =  hw * 0.80, r * 0.22
    POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.84, r * 0.20
    vg.setFillColor(P2.ink, 0.52)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    if isExposed then
      local sgn = (i % 2 == 0) and 1 or -1
      vg.beginPath()
      vg.moveTo(-hw * 0.48 * sgn, r * 0.12)
      vg.lineTo( hw * 0.06 * sgn, r * 0.48)
      vg.lineTo(-hw * 0.22 * sgn, r * 0.90)
      vg.moveTo( hw * 0.06 * sgn, r * 0.48)
      vg.lineTo( hw * 0.42 * sgn, r * 0.68)
      vg.setStrokeColor(PSTAG.ink, 0.88);   vg.setLineWidth(3.0);  vg.stroke()
      vg.setStrokeColor(PSTAG.crack, 0.96); vg.setLineWidth(1.85); vg.stroke()
      if r >= 16 then
        vg.setStrokeColor(PSTAG.crackCore, 0.92); vg.setLineWidth(0.8); vg.stroke()
      end
    end

    if (segDeath or 0) > 0.02 then
      vg.setFillColor(PDEATH.charInk, (segDeath or 0) * 0.28)
      tracePolyN(POLY_PTS16, 14); vg.fill()
    end
  end

  tracePolyN(POLY_PTS16, 14)
  vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
  vg.setLineWidth(2.1)
  vg.stroke()
end

local function drawPhase2DorsalCarapace(hw, r, i, hitFlash, isExposed, detail, segDeath, agonyGlow, rollU)
  local u = (rollU ~= nil) and clamp01(rollU) or 1.0
  -- Strictly convex CW octagon with arched dorsal crest & shingled rear edge (Y-symmetric at u=0)
  POLY_PTS16[1],  POLY_PTS16[2]  = -hw * 0.90, -r * 0.86
  POLY_PTS16[3],  POLY_PTS16[4]  =  hw * 0.04, -r * 1.02
  POLY_PTS16[5],  POLY_PTS16[6]  =  hw * 0.92, -r * 0.84
  POLY_PTS16[7],  POLY_PTS16[8]  =  hw * 1.02,  r * lerp( 0.00, -0.34, u)
  POLY_PTS16[9],  POLY_PTS16[10] =  hw * lerp( 0.92,  0.84, u), r * lerp( 0.84,  0.14, u)
  POLY_PTS16[11], POLY_PTS16[12] =  hw * 0.04,  r * lerp( 1.02,  0.28, u)
  POLY_PTS16[13], POLY_PTS16[14] =  hw * lerp(-0.90, -0.88, u), r * lerp( 0.86,  0.12, u)
  POLY_PTS16[15], POLY_PTS16[16] = -hw * 1.06,  r * lerp( 0.00, -0.36, u)

  vg.setFillColor(hitFlash and "#ffffff" or P2.bodyBase)
  tracePolyN(POLY_PTS16, 16); vg.fill()

  if not hitFlash then
    -- 1. Upper sunlit obsidian-violet band (convex pentagon, centered at u=0)
    POLY_PENT[1], POLY_PENT[2] = -hw * 0.88, r * lerp(-0.48, -0.84, u)
    POLY_PENT[3], POLY_PENT[4] =  hw * 0.04, r * lerp(-0.50, -0.99, u)
    POLY_PENT[5], POLY_PENT[6] =  hw * 0.89, r * lerp(-0.48, -0.82, u)
    POLY_PENT[7], POLY_PENT[8] =  hw * 0.96, r * lerp( 0.49, -0.36, u)
    POLY_PENT[9], POLY_PENT[10] = -hw * 0.98, r * lerp( 0.49, -0.38, u)
    vg.setFillColor(P2.bodyLit)
    tracePolyN(POLY_PENT, 10); vg.fill()

    -- 2. Lower shade band right above golden filigree (convex pentagon)
    POLY_PENT[1], POLY_PENT[2] = -hw * 0.94, r * lerp( 0.54, -0.06, u)
    POLY_PENT[3], POLY_PENT[4] =  hw * 0.90, r * lerp( 0.54, -0.06, u)
    POLY_PENT[5], POLY_PENT[6] =  hw * lerp( 0.89,  0.82, u), r * lerp( 0.82,  0.13, u)
    POLY_PENT[7], POLY_PENT[8] =  hw * 0.04, r * lerp( 0.99,  0.26, u)
    POLY_PENT[9], POLY_PENT[10] = -hw * lerp( 0.88,  0.86, u), r * lerp( 0.84,  0.11, u)
    vg.setFillColor(P2.bodyShade)
    tracePolyN(POLY_PENT, 10); vg.fill()

    -- 2b. Upper symmetric shade band (only while rolling toward dorsal view)
    if u < 0.98 then
      POLY_PENT[1], POLY_PENT[2] = -hw * 0.88, -r * 0.84
      POLY_PENT[3], POLY_PENT[4] =  hw * 0.04, -r * 0.99
      POLY_PENT[5], POLY_PENT[6] =  hw * 0.89, -r * 0.82
      POLY_PENT[7], POLY_PENT[8] =  hw * 0.90, -r * 0.54
      POLY_PENT[9], POLY_PENT[10] = -hw * 0.94, -r * 0.54
      vg.setFillColor(P2.bodyShade, 1.0 - u)
      tracePolyN(POLY_PENT, 10); vg.fill()
    end

    -- 3. Crisp violet ridge specular highlight
    if detail and u > 0.05 then
      vg.setStrokeColor(P2.bodyRidge, 0.90 * u)
      vg.setLineWidth(1.45)
      vg.beginPath()
      vg.moveTo(-hw * 0.66, -r * 0.80 * u)
      vg.lineTo( hw * 0.04, -r * 0.92 * u)
      vg.lineTo( hw * 0.62, -r * 0.78 * u)
      vg.stroke()
    end

    -- 4. Scalloped antique gold filigree hugging rear & lower shield border
    vg.setLineJoin("bevel")
    vg.setLineCap("butt")
    if u >= 0.999 then
      vg.beginPath()
      vg.moveTo(-hw * 0.82, -r * 0.80)
      vg.lineTo(-hw * 0.96, -r * 0.36)
      vg.lineTo(-hw * 0.80,  r * 0.08)
      vg.lineTo( hw * 0.04,  r * 0.21)
      vg.lineTo( hw * 0.78,  r * 0.09)
      vg.setStrokeColor(P2.seam, 0.95)
      vg.setLineWidth(max(3.6, r * 0.15))
      vg.stroke()

      vg.setStrokeColor(P2.trimMid)
      vg.setLineWidth(max(2.4, r * 0.105))
      vg.stroke()

      vg.beginPath()
      vg.moveTo(-hw * 0.76, r * 0.06)
      vg.lineTo( hw * 0.04, r * 0.19)
      vg.lineTo( hw * 0.74, r * 0.07)
      vg.setStrokeColor(P2.trimLit)
      vg.setLineWidth(max(1.3, r * 0.055))
      vg.stroke()
    else
      local rearMidY = r * lerp(0.00, -0.36, u)
      local rearBotY = r * lerp(0.80,  0.08, u)
      vg.beginPath()
      vg.moveTo(-hw * 0.82, -r * 0.80)
      vg.lineTo(-hw * 0.96, rearMidY)
      vg.lineTo(-hw * 0.82, rearBotY)
      vg.setStrokeColor(P2.seam, 0.95)
      vg.setLineWidth(max(3.6, r * 0.15))
      vg.stroke()
      vg.setStrokeColor(P2.trimMid)
      vg.setLineWidth(max(2.4, r * 0.105))
      vg.stroke()

      local hemA = smoothstep(clamp01((u - 0.08) / 0.92))
      if hemA > 0.02 then
        local hemMidY = r * lerp(0.95, 0.21, u)
        local hemEndY = r * lerp(0.80, 0.09, u)
        vg.beginPath()
        vg.moveTo(-hw * 0.82, rearBotY)
        vg.lineTo( hw * 0.04, hemMidY)
        vg.lineTo( hw * 0.78, hemEndY)
        vg.setStrokeColor(P2.seam, 0.95 * hemA)
        vg.setLineWidth(max(3.6, r * 0.15))
        vg.stroke()
        vg.setStrokeColor(P2.trimMid, hemA)
        vg.setLineWidth(max(2.4, r * 0.105))
        vg.stroke()

        vg.beginPath()
        vg.moveTo(-hw * 0.76, rearBotY - r * 0.02)
        vg.lineTo( hw * 0.04, hemMidY - r * 0.02)
        vg.lineTo( hw * 0.74, hemEndY - r * 0.02)
        vg.setStrokeColor(P2.trimLit, hemA)
        vg.setLineWidth(max(1.3, r * 0.055))
        vg.stroke()
      end
    end

    -- 5. Pale gold corner stud dot (segs 2..14)
    if i >= 2 and i <= 14 and r >= 13 then
      local studA = (u < 0.999) and smoothstep(clamp01((u - 0.15) / 0.85)) or 1.0
      if studA > 0.02 then
        local sx, sy = hw * 0.34, r * lerp(0.55, 0.01, u)
        local sz = max(1.7, r * 0.072)
        if detail and r >= 18 then
          local rz = sz * 1.42
          POLY_QUAD[1], POLY_QUAD[2] = sx,      sy - rz
          POLY_QUAD[3], POLY_QUAD[4] = sx + rz, sy
          POLY_QUAD[5], POLY_QUAD[6] = sx,      sy + rz
          POLY_QUAD[7], POLY_QUAD[8] = sx - rz, sy
          vg.setFillColor(P2.trimMid, studA)
          tracePolyN(POLY_QUAD, 8); vg.fill()
        end
        POLY_QUAD[1], POLY_QUAD[2] = sx,      sy - sz
        POLY_QUAD[3], POLY_QUAD[4] = sx + sz, sy
        POLY_QUAD[5], POLY_QUAD[6] = sx,      sy + sz
        POLY_QUAD[7], POLY_QUAD[8] = sx - sz, sy
        vg.setFillColor(P2.studCorner, studA)
        tracePolyN(POLY_QUAD, 8); vg.fill()
      end
    end

    if isExposed and u > 0.05 then
      local alt = (i % 2 == 0) and 1 or -1
      vg.beginPath()
      -- Dorsal bevel fracture routed outside the central emerald crystal band
      vg.moveTo(-hw * 0.68 * alt, -r * 0.86)
      vg.lineTo(-hw * 0.38 * alt, -r * 0.56)
      vg.lineTo(-hw * 0.72 * alt, -r * 0.24)
      vg.moveTo(-hw * 0.38 * alt, -r * 0.56)
      vg.lineTo(-hw * 0.18 * alt, -r * 0.42)
      -- Lower anterior filigree bevel fracture
      vg.moveTo(hw * 0.72 * alt,  r * 0.08)
      vg.lineTo(hw * 0.38 * alt, -r * 0.12)
      vg.lineTo(hw * 0.58 * alt, -r * 0.40)
      vg.setStrokeColor(PSTAG.ink, 0.92 * u);   vg.setLineWidth(3.2);  vg.stroke()
      vg.setStrokeColor(PSTAG.crack, 0.98 * u); vg.setLineWidth(1.85); vg.stroke()
      if r >= 15 then
        vg.setStrokeColor(PSTAG.crackCore, 0.94 * u); vg.setLineWidth(0.85); vg.stroke()
      end
      if i <= 6 then
        vg.beginPath()
        vg.moveTo(-hw * 0.82, -r * 0.76)
        vg.lineTo(-hw * 0.94, -r * 0.36)
        vg.setStrokeColor(PSTAG.crack, 0.62 * u); vg.setLineWidth(1.2); vg.stroke()
      end
    end

    local sd = segDeath or 0
    local ag = agonyGlow or 0
    if sd > 0.02 then
      vg.setFillColor(PDEATH.ashFill, sd * 0.46)
      tracePolyN(POLY_PTS16, 16); vg.fill()
      if r >= 13 and u > 0.05 then
        local fAlt = (i % 2 == 0) and 1 or -1
        vg.beginPath()
        vg.moveTo(-hw * 0.72 * fAlt, -r * 0.80)
        vg.lineTo(-hw * 0.34 * fAlt, -r * 0.44)
        vg.lineTo(-hw * 0.60 * fAlt, -r * 0.02)
        vg.moveTo( hw * 0.62 * fAlt, -r * 0.62)
        vg.lineTo( hw * 0.30 * fAlt, -r * 0.24)
        vg.lineTo( hw * 0.56 * fAlt,  r * 0.10)
        vg.setStrokeColor(PDEATH.charInk, min(0.95, 0.45 + sd * 0.50) * u); vg.setLineWidth(2.6); vg.stroke()
        vg.setStrokeColor(PDEATH.boneWash, sd * 0.86 * u); vg.setLineWidth(1.15); vg.stroke()
      end
    end
    if ag > 0.02 and r >= 12 and u > 0.05 then
      local aAlt = (i % 2 == 0) and -1 or 1
      vg.beginPath()
      vg.moveTo(-hw * 0.58 * aAlt, -r * 0.82)
      vg.lineTo(-hw * 0.28 * aAlt, -r * 0.48)
      vg.lineTo(-hw * 0.52 * aAlt, -r * 0.12)
      vg.moveTo( hw * 0.44 * aAlt, -r * 0.66)
      vg.lineTo( hw * 0.24 * aAlt, -r * 0.26)
      vg.lineTo( hw * 0.48 * aAlt,  r * 0.06)
      vg.setStrokeColor(P2.emeraldBright, ag * 0.92 * u); vg.setLineWidth(2.1); vg.stroke()
      vg.setStrokeColor(P2.emeraldCore, ag * 0.94 * u); vg.setLineWidth(0.85); vg.stroke()
    end
  end

  -- Final crisp comic-ink outer silhouette (POLY_PTS16 preserved untouched)
  tracePolyN(POLY_PTS16, 16)
  vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
  vg.setLineWidth(2.2)
  vg.stroke()
end

-- ============================================================================
-- 4. Phase 1 Cylindrical Armor Helpers (100% Convex Zero-GC Sub-Polygons)
-- ============================================================================
local function drawPhase1DorsalSpine(hw, r, i, hitFlash, detail, rollU)
  local ru = (rollU ~= nil) and clamp01(rollU) or 1.0
  local spH
  if i == 2 then
    spH = r * 0.30
  elseif i >= 3 and i <= 5 then
    spH = r * (0.60 - (i - 3) * 0.03)
  else
    spH = r * lerp(0.50, 0.38, (i - 6) / 9)
  end
  if ru < 0.999 then
    spH = spH * lerp(0.22, 1.0, smoothstep(ru))
  end
  local bx0, by0 =  hw * 0.42, -r * 0.76
  local mfX, mfY =  hw * 0.08, -r * 0.90 - spH * 0.48
  local tipX, tipY = -hw * 0.88, -r * 0.92 - spH
  local mbX, mbY = -hw * 0.36, -r * 0.86 - spH * 0.36
  local bx1, by1 = -hw * 0.32, -r * 0.74

  local baseCol = hitFlash and "#ffffff" or P1.spineLit
  vg.setFillColor(baseCol)
  POLY_QUAD[1], POLY_QUAD[2] = bx0, by0
  POLY_QUAD[3], POLY_QUAD[4] = mfX, mfY
  POLY_QUAD[5], POLY_QUAD[6] = mbX, mbY
  POLY_QUAD[7], POLY_QUAD[8] = bx1, by1
  tracePolyN(POLY_QUAD, 8); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = mfX, mfY
  POLY_TRI[3], POLY_TRI[4] = tipX, tipY
  POLY_TRI[5], POLY_TRI[6] = mbX, mbY
  tracePolyN(POLY_TRI, 6); vg.fill()

  if not hitFlash then
    vg.setFillColor(P1.spineMid)
    POLY_TRI[1], POLY_TRI[2] = tipX, tipY
    POLY_TRI[3], POLY_TRI[4] = mbX, mbY
    POLY_TRI[5], POLY_TRI[6] = bx0 * 0.15 + bx1 * 0.85, by1
    tracePolyN(POLY_TRI, 6); vg.fill()

    if detail then
      vg.setFillColor(P1.spineShade, 0.80)
      POLY_TRI[1], POLY_TRI[2] = tipX, tipY
      POLY_TRI[3], POLY_TRI[4] = mbX, mbY
      POLY_TRI[5], POLY_TRI[6] = bx1, by1
      tracePolyN(POLY_TRI, 6); vg.fill()
    end
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(1.75)
  vg.beginPath()
  vg.moveTo(bx0, by0)
  vg.lineTo(mfX, mfY)
  vg.lineTo(tipX, tipY)
  vg.lineTo(mbX, mbY)
  vg.lineTo(bx1, by1)
  vg.stroke()
end

local function drawPhase1VentralSpur(hw, r, frac, hitFlash, rollU)
  local ru = (rollU ~= nil) and clamp01(rollU) or 1.0
  local spH = r * frac
  if ru < 0.999 then
    spH = spH * lerp(0.22, 1.0, smoothstep(ru))
  end
  local bx0, by0 =  hw * 0.26, r * 0.78
  local mfX, mfY =  hw * 0.04, r * 0.90 + spH * 0.46
  local tipX, tipY = -hw * 0.54, r * 0.92 + spH
  local mbX, mbY = -hw * 0.24, r * 0.86 + spH * 0.34
  local bx1, by1 = -hw * 0.22, r * 0.76

  vg.setFillColor(hitFlash and "#ffffff" or P1.spineMid)
  POLY_QUAD[1], POLY_QUAD[2] = bx0, by0
  POLY_QUAD[3], POLY_QUAD[4] = mfX, mfY
  POLY_QUAD[5], POLY_QUAD[6] = mbX, mbY
  POLY_QUAD[7], POLY_QUAD[8] = bx1, by1
  tracePolyN(POLY_QUAD, 8); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = mfX, mfY
  POLY_TRI[3], POLY_TRI[4] = tipX, tipY
  POLY_TRI[5], POLY_TRI[6] = mbX, mbY
  tracePolyN(POLY_TRI, 6); vg.fill()

  if not hitFlash then
    vg.setStrokeColor(P1.spineLit, 0.85)
    vg.setLineWidth(1.05)
    vg.beginPath()
    vg.moveTo(bx0 * 0.85, by0 + 1.0)
    vg.lineTo(mfX, mfY)
    vg.lineTo(tipX, tipY)
    vg.stroke()
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(1.55)
  vg.beginPath()
  vg.moveTo(bx0, by0)
  vg.lineTo(mfX, mfY)
  vg.lineTo(tipX, tipY)
  vg.lineTo(mbX, mbY)
  vg.lineTo(bx1, by1)
  vg.stroke()
end

local function drawPhase1VentralBelly(hw, r, i, split, segM, hitFlash, isExposed, detail, segDeath)
  -- Strictly convex CW heptagon matching cylindrical belly profile
  POLY_PTS16[1],  POLY_PTS16[2]  = -hw * 0.90, 0
  POLY_PTS16[3],  POLY_PTS16[4]  =  hw * 0.90, 0
  POLY_PTS16[5],  POLY_PTS16[6]  =  hw * 0.96, r * 0.50
  POLY_PTS16[7],  POLY_PTS16[8]  =  hw * 0.72, r * 0.92
  POLY_PTS16[9],  POLY_PTS16[10] =  0,         r * 1.03
  POLY_PTS16[11], POLY_PTS16[12] = -hw * 0.68, r * 0.93
  POLY_PTS16[13], POLY_PTS16[14] = -hw * 0.96, r * 0.50

  vg.setFillColor(hitFlash and "#ffffff" or P1.bellyMid)
  tracePolyN(POLY_PTS16, 14); vg.fill()

  if not hitFlash then
    -- Upper lateral lit band
    POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.90, r * 0.06
    POLY_QUAD[3], POLY_QUAD[4] =  hw * 0.90, r * 0.06
    POLY_QUAD[5], POLY_QUAD[6] =  hw * 0.92, r * 0.44
    POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.92, r * 0.44
    vg.setFillColor(P1.bellyLit)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- Deep underside shadow pentagon
    POLY_PENT[1], POLY_PENT[2] = -hw * 0.88, r * 0.58
    POLY_PENT[3], POLY_PENT[4] =  hw * 0.88, r * 0.58
    POLY_PENT[5], POLY_PENT[6] =  hw * 0.72, r * 0.92
    POLY_PENT[7], POLY_PENT[8] =  0,         r * 1.03
    POLY_PENT[9], POLY_PENT[10] = -hw * 0.68, r * 0.93
    vg.setFillColor(P1.bellyDark)
    tracePolyN(POLY_PENT, 10); vg.fill()

    -- Contact shadow cast by the overhanging dorsal saddle edge
    if split < 0.35 then
      POLY_PENT[1], POLY_PENT[2] = -hw * 0.88, r * 0.04
      POLY_PENT[3], POLY_PENT[4] =  hw * 0.86, r * 0.04
      POLY_PENT[5], POLY_PENT[6] =  hw * 0.84, r * 0.17
      POLY_PENT[7], POLY_PENT[8] =  hw * 0.04, r * 0.34
      POLY_PENT[9], POLY_PENT[10] = -hw * 0.88, r * 0.16
      vg.setFillColor(P1.ink, 0.48 * (1.0 - split / 0.35))
      tracePolyN(POLY_PENT, 10); vg.fill()
    end

    -- Subtle weathered ventral cracks (skip on small rear segments & low quality)
    if detail and r >= 22 then
      local cracks = SEG_CRACKS[i]
      if cracks then
        local hasCrack = false
        vg.beginPath()
        for cIdx = 1, #cracks do
          local c = cracks[cIdx]
          if c.y0 >= 0.15 then
            hasCrack = true
            vg.moveTo(c.x0 * hw, c.y0 * r)
            vg.lineTo(c.mx * hw, c.my * r)
            vg.lineTo(c.x1 * hw, c.y1 * r)
          end
        end
        if hasCrack then
          vg.setStrokeColor(P1.crack, 0.78)
          vg.setLineWidth(1.05)
          vg.stroke()
        end
      end
    end

    if isExposed then
      local sgn = (i % 2 == 0) and 1 or -1
      vg.beginPath()
      vg.moveTo(-hw * 0.44 * sgn, r * 0.14)
      vg.lineTo( hw * 0.08 * sgn, r * 0.50)
      vg.lineTo(-hw * 0.18 * sgn, r * 0.88)
      vg.moveTo( hw * 0.08 * sgn, r * 0.50)
      vg.lineTo( hw * 0.40 * sgn, r * 0.66)
      vg.setStrokeColor(PSTAG.ink, 0.88);   vg.setLineWidth(2.8);  vg.stroke()
      vg.setStrokeColor(PSTAG.crack, 0.96); vg.setLineWidth(1.75); vg.stroke()
      if r >= 16 then
        vg.setStrokeColor(PSTAG.crackCore, 0.92); vg.setLineWidth(0.8); vg.stroke()
      end
    end

    if segM > 0.06 then
      local ecV = (segM < 0.34) and smoothstep((segM - 0.06) / 0.28) or clamp01(1.0 - (segM - 0.34) / 0.46)
      if ecV > 0.02 then
        local vs = (i % 2 == 0) and 1 or -1
        vg.beginPath()
        vg.moveTo(-hw * 0.28 * vs, r * 0.04)
        vg.lineTo( hw * 0.08 * vs, r * 0.42)
        vg.lineTo(-hw * 0.10 * vs, r * 0.80)
        if detail and r >= 18 then
          vg.moveTo(hw * 0.36 * vs, r * 0.06)
          vg.lineTo(hw * 0.16 * vs, r * 0.38)
        end
        vg.setStrokeColor(P2.emeraldBright, ecV * 0.94); vg.setLineWidth(1.5); vg.stroke()
        vg.setStrokeColor(P2.emeraldCore, ecV * 0.86);   vg.setLineWidth(0.7); vg.stroke()
      end
    end

    if (segDeath or 0) > 0.02 then
      vg.setFillColor(PDEATH.charInk, (segDeath or 0) * 0.28)
      tracePolyN(POLY_PTS16, 14); vg.fill()
    end
  end

  tracePolyN(POLY_PTS16, 14)
  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(2.1)
  vg.stroke()
end

local function drawPhase1DorsalSaddle(hw, r, i, split, m, hitFlash, isExposed, detail, segDeath, agonyGlow, coilTension, fc, rollU)
  local u = (rollU ~= nil) and clamp01(rollU) or 1.0
  -- Strictly convex CW octagon with arched dorsal crest, shield lappet & shingled rear edge (Y-symmetric at u=0)
  POLY_PTS16[1],  POLY_PTS16[2]  = -hw * 0.90, -r * 0.86
  POLY_PTS16[3],  POLY_PTS16[4]  =  hw * 0.04, -r * 1.02
  POLY_PTS16[5],  POLY_PTS16[6]  =  hw * 0.92, -r * 0.84
  POLY_PTS16[7],  POLY_PTS16[8]  =  hw * 1.02,  r * lerp( 0.00, -0.34, u)
  POLY_PTS16[9],  POLY_PTS16[10] =  hw * lerp( 0.92,  0.84, u), r * lerp( 0.84,  0.14, u)
  POLY_PTS16[11], POLY_PTS16[12] =  hw * 0.04,  r * lerp( 1.02,  0.28, u)
  POLY_PTS16[13], POLY_PTS16[14] =  hw * lerp(-0.90, -0.88, u), r * lerp( 0.86,  0.12, u)
  POLY_PTS16[15], POLY_PTS16[16] = -hw * 1.06,  r * lerp( 0.00, -0.36, u)

  vg.setFillColor(hitFlash and "#ffffff" or P1.mid)
  tracePolyN(POLY_PTS16, 16); vg.fill()

  if not hitFlash then
    -- 1. Upper sunlit dorsal band (convex pentagon, centered at u=0)
    POLY_PENT[1], POLY_PENT[2] = -hw * 0.88, r * lerp(-0.48, -0.84, u)
    POLY_PENT[3], POLY_PENT[4] =  hw * 0.04, r * lerp(-0.50, -0.99, u)
    POLY_PENT[5], POLY_PENT[6] =  hw * 0.89, r * lerp(-0.48, -0.82, u)
    POLY_PENT[7], POLY_PENT[8] =  hw * 0.96, r * lerp( 0.49, -0.36, u)
    POLY_PENT[9], POLY_PENT[10] = -hw * 0.98, r * lerp( 0.49, -0.38, u)
    vg.setFillColor(P1.lit)
    tracePolyN(POLY_PENT, 10); vg.fill()

    -- 2. Lower cylindrical shade band right above golden trim (convex pentagon)
    POLY_PENT[1], POLY_PENT[2] = -hw * 0.94, r * lerp( 0.54, -0.06, u)
    POLY_PENT[3], POLY_PENT[4] =  hw * 0.90, r * lerp( 0.54, -0.06, u)
    POLY_PENT[5], POLY_PENT[6] =  hw * lerp( 0.89,  0.82, u), r * lerp( 0.82,  0.13, u)
    POLY_PENT[7], POLY_PENT[8] =  hw * 0.04, r * lerp( 0.99,  0.26, u)
    POLY_PENT[9], POLY_PENT[10] = -hw * lerp( 0.88,  0.86, u), r * lerp( 0.84,  0.11, u)
    vg.setFillColor(P1.shade)
    tracePolyN(POLY_PENT, 10); vg.fill()

    -- 2b. Upper symmetric shade band (only while rolling toward dorsal view)
    if u < 0.98 then
      POLY_PENT[1], POLY_PENT[2] = -hw * 0.88, -r * 0.84
      POLY_PENT[3], POLY_PENT[4] =  hw * 0.04, -r * 0.99
      POLY_PENT[5], POLY_PENT[6] =  hw * 0.89, -r * 0.82
      POLY_PENT[7], POLY_PENT[8] =  hw * 0.90, -r * 0.54
      POLY_PENT[9], POLY_PENT[10] = -hw * 0.94, -r * 0.54
      vg.setFillColor(P1.shade, 1.0 - u)
      tracePolyN(POLY_PENT, 10); vg.fill()
    end

    -- 3. Crisp dorsal ridge specular highlight (2 segments)
    if detail and u > 0.05 then
      vg.setStrokeColor(P1.ridge, 0.85 * u)
      vg.setLineWidth(1.4)
      vg.beginPath()
      vg.moveTo(-hw * 0.66, -r * 0.80 * u)
      vg.lineTo( hw * 0.04, -r * 0.92 * u)
      vg.lineTo( hw * 0.62, -r * 0.78 * u)
      vg.stroke()
    end

    -- 4. Scalloped golden trim hugging overlapping rear & lower shield border
    vg.setLineJoin("bevel")
    vg.setLineCap("butt")
    if u >= 0.999 then
      vg.beginPath()
      vg.moveTo(-hw * 0.82, -r * 0.80)
      vg.lineTo(-hw * 0.96, -r * 0.36)
      vg.lineTo(-hw * 0.80,  r * 0.08)
      vg.lineTo( hw * 0.04,  r * 0.21)
      vg.lineTo( hw * 0.78,  r * 0.09)
      vg.setStrokeColor(P1.seam, 0.92)
      vg.setLineWidth(max(3.4, r * 0.14))
      vg.stroke()

      vg.setStrokeColor(P1.trimLit)
      vg.setLineWidth(max(2.1, r * 0.09))
      vg.stroke()
    else
      local rearMidY = r * lerp(0.00, -0.36, u)
      local rearBotY = r * lerp(0.80,  0.08, u)
      vg.beginPath()
      vg.moveTo(-hw * 0.82, -r * 0.80)
      vg.lineTo(-hw * 0.96, rearMidY)
      vg.lineTo(-hw * 0.82, rearBotY)
      vg.setStrokeColor(P1.seam, 0.92)
      vg.setLineWidth(max(3.4, r * 0.14))
      vg.stroke()
      vg.setStrokeColor(P1.trimLit)
      vg.setLineWidth(max(2.1, r * 0.09))
      vg.stroke()

      local hemA = smoothstep(clamp01((u - 0.08) / 0.92))
      if hemA > 0.02 then
        local hemMidY = r * lerp(0.95, 0.21, u)
        local hemEndY = r * lerp(0.80, 0.09, u)
        vg.beginPath()
        vg.moveTo(-hw * 0.82, rearBotY)
        vg.lineTo( hw * 0.04, hemMidY)
        vg.lineTo( hw * 0.78, hemEndY)
        vg.setStrokeColor(P1.seam, 0.92 * hemA)
        vg.setLineWidth(max(3.4, r * 0.14))
        vg.stroke()
        vg.setStrokeColor(P1.trimLit, hemA)
        vg.setLineWidth(max(2.1, r * 0.09))
        vg.stroke()
      end
    end

    -- 5. Central diamond stud (segs 3..15, glides cleanly through 0)
    if i >= 3 and i <= 15 then
      local cx = hw * 0.02
      local cy = -r * 0.44 * u
      local stX = max((i >= 13) and 1.8 or 2.6, r * 0.13)
      local stY = max((i >= 13) and 1.8 or 2.4, r * 0.12)

      if detail and r >= 16 then
        local rx, ry = stX * 1.28, stY * 1.28
        POLY_QUAD[1], POLY_QUAD[2] = cx, cy - ry
        POLY_QUAD[3], POLY_QUAD[4] = cx + rx, cy
        POLY_QUAD[5], POLY_QUAD[6] = cx, cy + ry
        POLY_QUAD[7], POLY_QUAD[8] = cx - rx, cy
        vg.setFillColor(P1.studRim)
        tracePolyN(POLY_QUAD, 8); vg.fill()
      end

      POLY_QUAD[1], POLY_QUAD[2] = cx, cy - stY
      POLY_QUAD[3], POLY_QUAD[4] = cx + stX, cy
      POLY_QUAD[5], POLY_QUAD[6] = cx, cy + stY
      POLY_QUAD[7], POLY_QUAD[8] = cx - stX, cy
      vg.setFillColor(P1.studGold)
      tracePolyN(POLY_QUAD, 8); vg.fill()

      local kx, ky = stX * 0.56, stY * 0.56
      local ctStud = clamp01(coilTension or 0)
      if ctStud > 0.35 and i <= 10 then
        local pulseStud = 1.0 + 0.16 * ctStud * (0.65 + 0.35 * sin((fc or 0) * 0.30 + i * 0.75))
        kx, ky = kx * pulseStud, ky * pulseStud
      end
      POLY_QUAD[1], POLY_QUAD[2] = cx, cy - ky
      POLY_QUAD[3], POLY_QUAD[4] = cx + kx, cy
      POLY_QUAD[5], POLY_QUAD[6] = cx, cy + ky
      POLY_QUAD[7], POLY_QUAD[8] = cx - kx, cy
      vg.setFillColor((ctStud > 0.35 and i <= 10) and "#fff8dc" or P1.studCore)
      tracePolyN(POLY_QUAD, 8); vg.fill()

      -- Stage 1 Ecdysis: golden diamond stud cracks with neon emerald energy bursting out
      local morph = m or 0
      if morph > 0.02 then
        local ecGlow = (morph < 0.28) and smoothstep((morph - 0.02) / 0.26) or clamp01(1.0 - (morph - 0.28) / 0.44)
        local peakBoost = (morph >= 0.06 and morph <= 0.46) and (1.0 + 0.18 * sin(((morph - 0.06) / 0.40) * PI)) or 1.0
        ecGlow = min(1.0, ecGlow * peakBoost)
        if ecGlow > 0.02 then
          local gx, gy = stX * 0.92, stY * 0.92
          POLY_QUAD[1], POLY_QUAD[2] = cx, cy - gy
          POLY_QUAD[3], POLY_QUAD[4] = cx + gx, cy
          POLY_QUAD[5], POLY_QUAD[6] = cx, cy + gy
          POLY_QUAD[7], POLY_QUAD[8] = cx - gx, cy
          vg.setFillColor(P2.emeraldBright, ecGlow * 0.94)
          tracePolyN(POLY_QUAD, 8); vg.fill()

          POLY_QUAD[1], POLY_QUAD[2] = cx, cy - ky
          POLY_QUAD[3], POLY_QUAD[4] = cx + kx, cy
          POLY_QUAD[5], POLY_QUAD[6] = cx, cy + ky
          POLY_QUAD[7], POLY_QUAD[8] = cx - kx, cy
          vg.setFillColor(P2.emeraldCore, ecGlow * 0.92)
          tracePolyN(POLY_QUAD, 8); vg.fill()

          if detail and r >= 16 then
            vg.setStrokeColor(P2.emeraldBright, ecGlow * 0.92)
            vg.setLineWidth(1.35)
            vg.beginPath()
            vg.moveTo(cx, cy); vg.lineTo(cx - hw * 0.48, cy - r * 0.22)
            vg.moveTo(cx, cy); vg.lineTo(cx + hw * 0.46, cy - r * 0.16)
            vg.moveTo(cx, cy); vg.lineTo(cx + hw * 0.12, cy + r * 0.32)
            vg.stroke()
          end
        end
      end
    end

    -- 6. Refined single-pass wear cracks on anterior/mid segments only (fade out smoothly near u=0)
    if detail and r >= 22 and u >= 0.25 then
      local cracks = SEG_CRACKS[i]
      if cracks then
        local hasCrack = false
        vg.beginPath()
        for cIdx = 1, #cracks do
          local c = cracks[cIdx]
          if c.y0 < 0.15 then
            hasCrack = true
            vg.moveTo(c.x0 * hw, c.y0 * r)
            vg.lineTo(c.mx * hw, c.my * r)
            vg.lineTo(c.x1 * hw, c.y1 * r)
          end
        end
        if hasCrack then
          local cA = (u < 0.999) and clamp01((u - 0.25) / 0.75) or 1.0
          vg.setStrokeColor(P1.crack, 0.78 * cA)
          vg.setLineWidth(1.05)
          vg.stroke()
        end
      end
    end

    if isExposed and r >= 13 and u > 0.05 then
      local alt = (i % 2 == 0) and 1 or -1
      vg.beginPath()
      vg.moveTo(-hw * 0.68 * alt, -r * 0.86)
      vg.lineTo(-hw * 0.38 * alt, -r * 0.52)
      vg.lineTo(-hw * 0.66 * alt, -r * 0.14)
      vg.moveTo(-hw * 0.38 * alt, -r * 0.52)
      vg.lineTo(-hw * 0.18 * alt, -r * 0.28)
      if r >= 20 then
        vg.moveTo(hw * 0.68 * alt,  r * 0.09)
        vg.lineTo(hw * 0.36 * alt, -r * 0.14)
        vg.lineTo(hw * 0.54 * alt, -r * 0.42)
      end
      vg.setStrokeColor(PSTAG.ink, 0.92 * u);   vg.setLineWidth(3.2);  vg.stroke()
      vg.setStrokeColor(PSTAG.crack, 0.98 * u); vg.setLineWidth(1.65); vg.stroke()
      if r >= 16 then
        vg.setStrokeColor(PSTAG.crackCore, 0.94 * u); vg.setLineWidth(0.80); vg.stroke()
      end
    end

    local sd = segDeath or 0
    local ag = agonyGlow or 0
    if sd > 0.02 then
      vg.setFillColor(PDEATH.ashFill, sd * 0.42)
      tracePolyN(POLY_PTS16, 16); vg.fill()
      if r >= 13 and u > 0.05 then
        local fAlt = (i % 2 == 0) and 1 or -1
        vg.beginPath()
        vg.moveTo(-hw * 0.72 * fAlt, -r * 0.80)
        vg.lineTo(-hw * 0.34 * fAlt, -r * 0.44)
        vg.lineTo(-hw * 0.60 * fAlt, -r * 0.02)
        vg.moveTo( hw * 0.62 * fAlt, -r * 0.62)
        vg.lineTo( hw * 0.30 * fAlt, -r * 0.24)
        vg.lineTo( hw * 0.56 * fAlt,  r * 0.10)
        vg.setStrokeColor(PDEATH.charInk, min(0.95, 0.45 + sd * 0.50) * u); vg.setLineWidth(2.6); vg.stroke()
        vg.setStrokeColor(PDEATH.boneWash, sd * 0.86 * u); vg.setLineWidth(1.15); vg.stroke()
      end
    end
    if ag > 0.02 and r >= 12 and u > 0.05 then
      local aAlt = (i % 2 == 0) and -1 or 1
      vg.beginPath()
      vg.moveTo(-hw * 0.58 * aAlt, -r * 0.82)
      vg.lineTo(-hw * 0.28 * aAlt, -r * 0.48)
      vg.lineTo(-hw * 0.52 * aAlt, -r * 0.12)
      vg.moveTo( hw * 0.44 * aAlt, -r * 0.66)
      vg.lineTo( hw * 0.24 * aAlt, -r * 0.26)
      vg.lineTo( hw * 0.48 * aAlt,  r * 0.06)
      vg.setStrokeColor(PSTAG.crack, ag * 0.92 * u); vg.setLineWidth(2.1); vg.stroke()
      vg.setStrokeColor(PSTAG.crackCore, ag * 0.94 * u); vg.setLineWidth(0.85); vg.stroke()
    end
  end

  -- Final crisp comic-ink outer silhouette (POLY_PTS16 preserved untouched)
  tracePolyN(POLY_PTS16, 16)
  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(2.2)
  vg.stroke()
end

-- ============================================================================
-- 5. Embedded Lances (100% Convex Sub-Polygons + Dedicated Pass) & Body Segments
-- ============================================================================
function M.drawEmbeddedLance(r, def, fc, hitFlash, detail, eject, airTuck, rollU)
  if detail == nil then
    detail = not graphicsQuality.isPerformance()
  end
  local tuck = clamp01(airTuck or 0)
  local u = (rollU ~= nil) and clamp01(rollU) or 1.0
  local effTilt = def.tilt + ((def.side == -1) and (0.58 * tuck) or 0)
  local effLen = def.len * lerp(1.0, 0.72, tuck) * lerp(0.60, 1.0, u)

  vg.push()
  vg.translate(def.offX or 0, r * def.offY * def.side * lerp(0.35, 1.0, u))
  vg.rotate(effTilt)

  -- 1. Entry wound diamond & 3 radial impact cracks on armor plate (hidden once ejected mid-air)
  if not hitFlash and (eject or 0) <= 0.08 then
    if detail then
      local wAng = def.woundAng or 0
      vg.setStrokeColor(P1.crack, 0.88)
      vg.setLineWidth(1.25)
      vg.beginPath()
      for k = 1, #WOUND_CRACKS do
        local ck = WOUND_CRACKS[k]
        local a = ck.ang + wAng
        local ca, sa = cos(a), sin(a)
        local rm = (ck.r0 + ck.r1) * 0.52
        local ka = a + ck.kink
        vg.moveTo(ca * ck.r0, 3.8 + sa * ck.r0 * 0.72)
        vg.lineTo(cos(ka) * rm, 3.8 + sin(ka) * rm * 0.72)
        vg.lineTo(ca * ck.r1, 3.8 + sa * ck.r1 * 0.72)
      end
      vg.stroke()
    end

    POLY_QUAD[1], POLY_QUAD[2] =  0.0, 1.8
    POLY_QUAD[3], POLY_QUAD[4] =  4.0, 3.8
    POLY_QUAD[5], POLY_QUAD[6] =  0.0, 5.8
    POLY_QUAD[7], POLY_QUAD[8] = -4.0, 3.8
    vg.setFillColor(P1.ink, 0.92)
    tracePolyN(POLY_QUAD, 8); vg.fill()
  end

  -- 2. Tattered forked crimson banner (2 strictly convex quads + 1 continuous outline)
  if def.hasBanner then
    local bDir = def.bannerSide or 1
    local bLen = (def.bannerLen or 20) * lerp(1.0, 0.82, tuck)
    local bTop = -effLen + 4.5
    local bH = (bLen >= 25) and 11.8 or 10.2
    local midY = bTop + bH * 0.49
    local bBot = bTop + bH
    local wave = sin(fc * lerp(0.12, 0.24, tuck) + def.len * 0.7) * lerp(2.6, 1.5, tuck)
    local x0 = 1.2 * bDir
    local forkX = bLen * 0.56 * bDir
    local tip1X, tip1Y = bLen * bDir, bTop + 1.0 + wave
    local cleftY = midY + wave * 0.45
    local tip2X, tip2Y = bLen * 0.88 * bDir, bBot + 1.6 + wave * 0.76

    -- Upper streamer (lit crimson face)
    vg.setFillColor(hitFlash and "#ffffff" or P1.bannerLit)
    POLY_QUAD[1], POLY_QUAD[2] = x0, bTop
    POLY_QUAD[3], POLY_QUAD[4] = tip1X, tip1Y
    POLY_QUAD[5], POLY_QUAD[6] = forkX, cleftY
    POLY_QUAD[7], POLY_QUAD[8] = x0, midY
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- Lower streamer (rich crimson face)
    vg.setFillColor(hitFlash and "#ffffff" or P1.banner)
    POLY_QUAD[1], POLY_QUAD[2] = x0, midY
    POLY_QUAD[3], POLY_QUAD[4] = forkX, cleftY
    POLY_QUAD[5], POLY_QUAD[6] = tip2X, tip2Y
    POLY_QUAD[7], POLY_QUAD[8] = x0, bBot
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- Single continuous outer ink contour (stroke never triangulates)
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(x0, bTop)
    vg.lineTo(tip1X, tip1Y)
    vg.lineTo(forkX, cleftY)
    vg.lineTo(tip2X, tip2Y)
    vg.lineTo(x0, bBot)
    vg.closePath()
    vg.stroke()
  end

  -- 3. Tapered wooden shaft with grain highlight
  POLY_QUAD[1], POLY_QUAD[2] = -2.25,  4.5
  POLY_QUAD[3], POLY_QUAD[4] =  2.25,  4.5
  POLY_QUAD[5], POLY_QUAD[6] =  1.75, -effLen + 2.0
  POLY_QUAD[7], POLY_QUAD[8] = -1.75, -effLen + 2.0
  vg.setFillColor(hitFlash and "#ffffff" or P1.woodShaft)
  tracePolyN(POLY_QUAD, 8); vg.fill()

  if not hitFlash and detail then
    vg.setStrokeColor(P1.woodLit, 0.92)
    vg.setLineWidth(1.15)
    vg.beginPath()
    vg.moveTo(-1.05, 3.6)
    vg.lineTo(-0.75, -effLen + 2.8)
    vg.stroke()
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(1.55)
  tracePolyN(POLY_QUAD, 8); vg.stroke()

  -- 4. Double bronze/wood reinforcement collar (segs 5 & 11) in 3 batched draw calls
  if def.hasCollar then
    vg.setFillColor(hitFlash and "#ffffff" or P1.bronze)
    vg.fillRect(-5.0, -11.6, 10.0, 8.2)
    if not hitFlash then
      vg.setFillColor(P1.bronzeHi, 0.88)
      vg.fillRect(-5.0, -11.6, 10.0, 2.2)
    end
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
    vg.setLineWidth(1.3)
    vg.beginPath()
    vg.rect(-5.0, -11.6, 10.0, 8.2)
    vg.moveTo(-5.0, -7.5)
    vg.lineTo(5.0, -7.5)
    vg.stroke()
  end

  -- 5. Faceted kite iron spearhead (strictly convex quad)
  POLY_QUAD[1], POLY_QUAD[2] =  0.0, -effLen + 2.2
  POLY_QUAD[3], POLY_QUAD[4] = -4.6, -effLen - 1.4
  POLY_QUAD[5], POLY_QUAD[6] =  0.0, -effLen - 13.5
  POLY_QUAD[7], POLY_QUAD[8] =  4.6, -effLen - 1.4
  vg.setFillColor(hitFlash and "#ffffff" or P1.ironDark)
  tracePolyN(POLY_QUAD, 8); vg.fill()

  -- 6. Iron spearhead highlight facet
  if not hitFlash then
    vg.setFillColor(P1.ironLit)
    POLY_TRI[1], POLY_TRI[2] =  0.0, -effLen + 2.2
    POLY_TRI[3], POLY_TRI[4] = -4.6, -effLen - 1.4
    POLY_TRI[5], POLY_TRI[6] =  0.0, -effLen - 13.5
    tracePolyN(POLY_TRI, 6); vg.fill()
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(1.45)
  tracePolyN(POLY_QUAD, 8); vg.stroke()

  vg.pop()
end

function M.getLanceSubmergeFade(s)
  if not s then return 0 end
  local z = s.z or 0
  if s.submerged and z >= -8 then return 0 end
  if s.submerged or z < -8 then
    return clamp01((z + 28) / 20)
  end
  return 1.0
end

local function drawSingleEmbeddedLance(s, def, fc, hitFlash, detail, eject, segDeath, flipScale, effAlpha, rollU)
  vg.push()
  if effAlpha < 0.999 then vg.mulAlpha(effAlpha) end
  vg.translate(s.sx, s.sy)
  vg.rotate(s.angle + segDeath * 0.22 * def.side)
  local persp = getAltPersp(s)
  vg.scale(persp, persp * flipScale)
  if eject > 0.01 then
    vg.translate(sin(def.tilt) * eject * 46, -cos(def.tilt) * eject * 46)
    vg.rotate(eject * def.side * 0.85)
  end
  local airTuck = (def.side == -1 and (s.z or 0) > 24) and smoothstep(clamp01(((s.z or 0) - 24) / 56)) or 0
  M.drawEmbeddedLance(s.radius, def, fc, hitFlash, detail, eject, airTuck, rollU)
  vg.pop()
end

function M.drawEmbeddedLancesPass(segs, m, fc, hitFlash, deathProg, flipY, detail, bucketArr, bucketFilter, flipArr, flipFromArr, flipProgArr)
  if m >= 0.99 then return end
  if detail == nil then detail = not graphicsQuality.isPerformance() end
  local dp = clamp01(deathProg or 0)
  local baseFlip = ((flipY or 1) < 0) and -1 or 1

  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  for idx = 1, #LANCE_SEG_ORDER do
    local segIdx = LANCE_SEG_ORDER[idx]
    local def = LANCE_DEFS[segIdx]
    local s = segs[segIdx]
    if s and def and (not bucketArr or bucketFilter == nil or bucketArr[segIdx] == bucketFilter) then
      local segM = getEcdiseSegM(m, segIdx)
      local p1A = (segM <= 0.30) and 1.0 or clamp01(1.0 - (segM - 0.30) / 0.54)
      local eject = (segM <= 0.24) and 0.0 or smoothstep((segM - 0.24) / 0.56)
      local lanceAlpha = p1A * (1.0 - eject * eject)
      local segDeath = getSegDeath(dp, segIdx)
      local subFade = M.getLanceSubmergeFade(s)
      local effAlpha = subFade * lanceAlpha
      if eject < 0.98 and effAlpha > 0.02 then
        local flipScale = (flipArr and flipArr[segIdx]) or baseFlip
        local fromF = (flipFromArr and flipFromArr[segIdx]) or flipScale
        local fProg = (flipProgArr and flipProgArr[segIdx]) or 1.0
        local smoothFs = (fromF ~= flipScale and fProg < 0.999) and lerp(fromF, flipScale, smoothstep(fProg)) or flipScale
        local u = min(1.0, abs(smoothFs))
        local sgn = (smoothFs < 0) and -1 or 1
        local rollA = (u < 0.999) and smoothstep(clamp01((u - 0.12) / 0.88)) or 1.0
        local finalA = effAlpha * rollA * ((dp > 0.01) and (1.0 - smoothstep(getSegPulverize(dp, segIdx))) or 1.0)
        if finalA > 0.02 then
          drawSingleEmbeddedLance(s, def, fc, hitFlash, detail, eject, segDeath, sgn, finalA, u)
        end
      end
    end
  end
end

function M.drawPhase2BodySegment(s, i, f2A, fc, hitFlash, isExposed, flipY, detail, segDeath, agonyGlow)
  if detail == nil then detail = not graphicsQuality.isPerformance() end
  local r = s.radius
  local hw = max(s.spacing * 0.66, (s.segDist or 18) * 0.72)
  local sf = flipY or 1
  local sgn = (sf < 0) and -1 or 1
  local u = min(1.0, abs(sf))
  local persp = getAltPersp(s)

  vg.push()
  vg.translate(s.sx, s.sy)
  vg.rotate(s.angle)
  vg.scale(persp, sgn * persp)
  if f2A < 0.999 then vg.mulAlpha(f2A) end
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  if i >= 2 and i <= 15 then
    local spAlpha = (u < 0.999) and smoothstep(clamp01((u - 0.14) / 0.86)) or 1.0
    if spAlpha > 0.015 then
      if spAlpha < 0.999 then
        vg.push()
        vg.mulAlpha(spAlpha)
        drawPhase2DorsalSpine(hw, r, i, hitFlash, detail, u)
        vg.pop()
      else
        drawPhase2DorsalSpine(hw, r, i, hitFlash, detail, u)
      end
    end
  end

  if u > 0.06 then
    if u < 0.25 then
      local bT = clamp01((u - 0.06) / 0.19)
      vg.push()
      vg.mulAlpha(bT)
      vg.scale(1.0, lerp(0.94, 1.0, bT))
      drawPhase2VentralBelly(hw, r, i, hitFlash, isExposed, segDeath)
      vg.pop()
    else
      drawPhase2VentralBelly(hw, r, i, hitFlash, isExposed, segDeath)
    end
  end

  drawPhase2DorsalCarapace(hw, r, i, hitFlash, isExposed, detail, segDeath, agonyGlow, u)

  vg.pop()
end

local function drawPhase1SegAppendages(hw, r, i, split, peeling, sepY, peelAng, shrink, hitFlash, detail, rollU)
  local u = (rollU ~= nil) and clamp01(rollU) or 1.0
  local spAlpha = (u < 0.999) and smoothstep(clamp01((u - 0.14) / 0.86)) or 1.0
  if spAlpha <= 0.015 then return end

  if spAlpha < 0.999 then vg.push(); vg.mulAlpha(spAlpha) end

  -- 2A. Curved dorsal ivory bone spine (drawn BEFORE saddle so base sits tucked under shell)
  if i >= 2 and i <= 15 and split < 0.62 then
    if peeling then
      vg.push()
      vg.mulAlpha(1.0 - split / 0.62)
      vg.translate(0, -sepY)
      vg.rotate(-peelAng)
      vg.scale(shrink, shrink)
      drawPhase1DorsalSpine(hw, r, i, hitFlash, detail, u)
      vg.pop()
    else
      drawPhase1DorsalSpine(hw, r, i, hitFlash, detail, u)
    end
  end

  -- 2B. Subtle ventral bone spurs on segments 4, 7 & 10
  local vSpur = P1_VENTRAL_SPURS[i]
  if vSpur and split < 0.62 then
    if peeling then
      vg.push()
      vg.mulAlpha(1.0 - split / 0.62)
      vg.translate(0, sepY)
      vg.rotate(peelAng)
      vg.scale(shrink, shrink)
      drawPhase1VentralSpur(hw, r, vSpur, hitFlash, u)
      vg.pop()
    else
      drawPhase1VentralSpur(hw, r, vSpur, hitFlash, u)
    end
  end

  if spAlpha < 0.999 then vg.pop() end
end

local function drawPhase1SegShell(hw, r, i, split, segM, peeling, sepY, peelAng, shrink, hitFlash, isExposed, detail, segDeath, agonyGlow, coilTension, fc, rollU)
  local u = (rollU ~= nil) and clamp01(rollU) or 1.0
  -- 2C. Cylindrical deep umber belly block (tucks behind dorsal saddle before u=0)
  if u > 0.06 then
    local tuckBelly = (u < 0.25)
    local bT = tuckBelly and clamp01((u - 0.06) / 0.19) or 1.0
    if tuckBelly then
      vg.push()
      vg.mulAlpha(bT)
      vg.scale(1.0, lerp(0.94, 1.0, bT))
    end
    if peeling then
      vg.push()
      vg.translate(0, sepY)
      vg.rotate(peelAng)
      vg.scale(shrink, shrink)
      drawPhase1VentralBelly(hw, r, i, split, segM, hitFlash, isExposed, detail, segDeath)
      vg.pop()
    else
      drawPhase1VentralBelly(hw, r, i, split, segM, hitFlash, isExposed, detail, segDeath)
    end
    if tuckBelly then vg.pop() end
  end

  -- 2D. Arched ochre-gold dorsal saddle with scalloped trim, diamond stud & wear cracks
  if peeling then
    vg.push()
    vg.translate(0, -sepY)
    vg.rotate(-peelAng)
    vg.scale(shrink, shrink)
    drawPhase1DorsalSaddle(hw, r, i, split, segM, hitFlash, isExposed, detail, segDeath, agonyGlow, coilTension, fc, u)
    vg.pop()
  else
    drawPhase1DorsalSaddle(hw, r, i, split, segM, hitFlash, isExposed, detail, segDeath, agonyGlow, coilTension, fc, u)
  end
end

function M.drawPhase1BodySegment(s, i, m, fc, hitFlash, isExposed, flipY, detail, segDeath, agonyGlow, coilTension)
  local segM = getEcdiseSegM(m, i)
  local p1A = (segM <= 0.32) and 1.0 or clamp01(1.0 - (segM - 0.32) / 0.56)
  if p1A <= 0.015 then return end
  local r = s.radius
  local hw = max(s.spacing * 0.66, (s.segDist or 18) * 0.72)
  local split = (segM <= 0.24) and 0.0 or smoothstep((segM - 0.24) / 0.62)
  local peeling = (split > 0.01)
  local sepY = split * (r * 0.14)
  local peelAng = split * 0.16
  local shrink = 1.0 - split * 0.18
  if detail == nil then detail = not graphicsQuality.isPerformance() end
  local sf = flipY or 1
  local sgn = (sf < 0) and -1 or 1
  local u = min(1.0, abs(sf))
  local persp = getAltPersp(s)

  vg.push()
  vg.translate(s.sx, s.sy)
  vg.rotate(s.angle)
  vg.scale(persp, sgn * persp)
  if p1A < 0.999 then vg.mulAlpha(p1A) end
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  drawPhase1SegAppendages(hw, r, i, split, peeling, sepY, peelAng, shrink, hitFlash, detail, u)
  drawPhase1SegShell(hw, r, i, split, segM, peeling, sepY, peelAng, shrink, hitFlash, isExposed, detail, segDeath, agonyGlow, coilTension, fc, u)

  vg.pop()
end

local function drawPhase2SegEmeraldGem(s, smoothFs, fade, live, sd, inten, cL, cW, r, detail)
  local fSign = (smoothFs < 0) and -1 or 1
  local u = min(1.0, abs(smoothFs))
  local persp = getAltPersp(s)
  local ly = -s.radius * 0.36 * persp * smoothFs
  local cx = s.sx + s.nx * ly
  local cy = s.sy + s.ny * ly
  local tx, ty = s.tx, s.ty
  local nx, ny = s.nx * fSign, s.ny * fSign

  if detail and r >= 18 and live > 0.04 then
    vg.setStrokeColor(P2.emeraldDark, 0.46 * inten * fade * live)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(cx - nx * (cW * 0.85), cy - ny * (cW * 0.85))
    vg.lineTo(cx + tx * (cL * 0.32) - nx * (cW * 1.68), cy + ty * (cL * 0.32) - ny * (cW * 1.68))
    vg.moveTo(cx + nx * (cW * 0.85), cy + ny * (cW * 0.85))
    vg.lineTo(cx + tx * (cL * 0.32) + nx * (cW * 1.62), cy + ty * (cL * 0.32) + ny * (cW * 1.62))
    vg.stroke()

    vg.setStrokeColor(P2.emeraldMid, 0.46 * inten * fade * live)
    vg.setLineWidth(0.85)
    vg.stroke()
  end

  -- Obsidian socket diamond (always cohesive)
  local oL, oW = cL * 1.28, cW * 1.32
  POLY_QUAD[1], POLY_QUAD[2] = cx + tx * oL, cy + ty * oL
  POLY_QUAD[3], POLY_QUAD[4] = cx + nx * oW, cy + ny * oW
  POLY_QUAD[5], POLY_QUAD[6] = cx - tx * oL, cy - ty * oL
  POLY_QUAD[7], POLY_QUAD[8] = cx - nx * oW, cy - ny * oW
  vg.setFillColor(P2.ink, 0.96 * fade)
  tracePolyN(POLY_QUAD, 8); vg.fill()

  -- Dead slate crystal core once emerald energy extinguishes
  POLY_QUAD[1], POLY_QUAD[2] = cx + tx * cL, cy + ty * cL
  POLY_QUAD[3], POLY_QUAD[4] = cx + nx * cW, cy + ny * cW
  POLY_QUAD[5], POLY_QUAD[6] = cx - tx * cL, cy - ty * cL
  POLY_QUAD[7], POLY_QUAD[8] = cx - nx * cW, cy - ny * cW
  if sd > 0.02 then
    vg.setFillColor("#2a362e", sd * 0.88 * fade)
    tracePolyN(POLY_QUAD, 8); vg.fill()
  end

  -- Faceted lapidary emerald gem inlaid in obsidian (100% symmetric at smoothFs=0)
  if live > 0.02 then
    local fxP, fyP = cx + tx * cL, cy + ty * cL
    local bxP, byP = cx - tx * cL, cy - ty * cL
    local uxP, uyP = cx - nx * cW, cy - ny * cW
    local dxP, dyP = cx + nx * cW, cy + ny * cW

    -- 1. Deep emerald base diamond
    vg.setFillColor(P2.emeraldDark, 0.95 * fade * live)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- 2. Shaded lower-rear & lower-front facets (fade cleanly to 0 at u=0)
    if u > 0.02 then
      vg.setFillColor("#073b14", 0.72 * u * fade * live)
      POLY_TRI[1], POLY_TRI[2] = bxP, byP
      POLY_TRI[3], POLY_TRI[4] = dxP, dyP
      POLY_TRI[5], POLY_TRI[6] = cx,  cy
      tracePolyN(POLY_TRI, 6); vg.fill()

      POLY_TRI[1], POLY_TRI[2] = fxP, fyP
      POLY_TRI[3], POLY_TRI[4] = dxP, dyP
      POLY_TRI[5], POLY_TRI[6] = cx,  cy
      tracePolyN(POLY_TRI, 6); vg.fill()
    end

    -- 3. Sunlit upper-front facet (symmetrizes smoothly at u=0)
    vg.setFillColor(P2.emeraldMid, lerp(0.50, 0.80 + 0.20 * inten, u) * fade * live)
    POLY_TRI[1], POLY_TRI[2] = fxP, fyP
    POLY_TRI[3], POLY_TRI[4] = uxP, uyP
    POLY_TRI[5], POLY_TRI[6] = cx,  cy
    tracePolyN(POLY_TRI, 6); vg.fill()

    if u < 0.98 then
      vg.setFillColor(P2.emeraldMid, (1.0 - u) * 0.50 * fade * live)
      POLY_TRI[1], POLY_TRI[2] = fxP, fyP
      POLY_TRI[3], POLY_TRI[4] = dxP, dyP
      POLY_TRI[5], POLY_TRI[6] = cx,  cy
      tracePolyN(POLY_TRI, 6); vg.fill()
    end

    -- 4. Bright ridge glint gliding smoothly across gem center with smoothFs
    local gx = cx + tx * (cL * 0.16) - s.nx * (cW * 0.16 * smoothFs)
    local gy = cy + ty * (cL * 0.16) - s.ny * (cW * 0.16 * smoothFs)
    local gL, gW = cL * 0.36, cW * 0.32
    POLY_QUAD[1], POLY_QUAD[2] = gx + tx * gL, gy + ty * gL
    POLY_QUAD[3], POLY_QUAD[4] = gx + nx * gW, gy + ny * gW
    POLY_QUAD[5], POLY_QUAD[6] = gx - tx * gL, gy - ty * gL
    POLY_QUAD[7], POLY_QUAD[8] = gx - nx * gW, gy - ny * gW
    vg.setFillColor(P2.emeraldBright, (0.74 + 0.26 * inten) * fade * live)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- 5. Sharp specular crest pinpoint
    local px = cx + tx * (cL * 0.24) - s.nx * (cW * 0.24 * smoothFs)
    local py = cy + ty * (cL * 0.24) - s.ny * (cW * 0.24 * smoothFs)
    local pL, pW = cL * 0.17, cW * 0.15
    POLY_QUAD[1], POLY_QUAD[2] = px + tx * pL, py + ty * pL
    POLY_QUAD[3], POLY_QUAD[4] = px + nx * pW, py + ny * pW
    POLY_QUAD[5], POLY_QUAD[6] = px - tx * pL, py - ty * pL
    POLY_QUAD[7], POLY_QUAD[8] = px - nx * pW, py - ny * pW
    vg.setFillColor(P2.emeraldCore, (0.70 + 0.30 * inten) * fade * live)
    tracePolyN(POLY_QUAD, 8); vg.fill()
  end
end

function M.drawPhase2EmeraldSpinePass(segs, f2A, m, fc, hitFlash, isExposed, deathProg, flipY, opts, detail, bucketArr, bucketFilter, flipArr, flipFromArr, flipProgArr)
  if hitFlash or f2A <= 0.02 then return end
  if detail == nil then detail = not graphicsQuality.isPerformance() end

  local dp = clamp01(deathProg or 0)
  local baseFlip = ((flipY or 1) < 0) and -1 or 1
  local flareBoost = clamp01(((opts and opts.hoodFlare) or 1.0) - 1.0) * 1.4
  local sensBoost = clamp01((opts and opts.sensoryPulse) or 0)
  local coilBoost = clamp01((opts and opts.coilTension) or 0)
  local settlePulse = (m and m > 0.75 and m < 0.995) and sin(((m - 0.75) / 0.245) * PI) or 0
  local energyAmp = min(1.65, 1.0 + flareBoost * 0.30 + sensBoost * 0.28 + coilBoost * 0.35 + settlePulse * 0.42)
  local spineFreq = 0.18 + 0.14 * coilBoost

  -- Step A: Precompute continuous dorsal spine center chain (segs 1..15)
  for i = 2, 15 do
    local s = segs[i]
    local persp = getAltPersp(s)
    local fs = (flipArr and flipArr[i]) or baseFlip
    local fromF = (flipFromArr and flipFromArr[i]) or fs
    local fProg = (flipProgArr and flipProgArr[i]) or 1.0
    local smoothFs = (fromF ~= fs and fProg < 0.999) and lerp(fromF, fs, smoothstep(fProg)) or fs
    local ly = -s.radius * 0.36 * persp * smoothFs
    SPINE_CX[i] = s.sx + s.nx * ly
    SPINE_CY[i] = s.sy + s.ny * ly
  end
  local s1 = segs[1]
  local p1 = getAltPersp(s1)
  local fs1 = (flipArr and flipArr[1]) or baseFlip
  local fromF1 = (flipFromArr and flipFromArr[1]) or fs1
  local fProg1 = (flipProgArr and flipProgArr[1]) or 1.0
  local smoothFs1 = (fromF1 ~= fs1 and fProg1 < 0.999) and lerp(fromF1, fs1, smoothstep(fProg1)) or fs1
  local ly1 = -s1.radius * 0.34 * p1 * smoothFs1
  local lx1 = -14 * p1
  SPINE_CX[1] = s1.sx + s1.tx * lx1 + s1.nx * ly1
  SPINE_CY[1] = s1.sy + s1.ty * lx1 + s1.ny * ly1

  vg.push()
  if f2A < 0.999 then vg.mulAlpha(f2A) end

  -- Step B: Continuous glowing emerald vein channel linking only live segments (bucket & DEATH_COLLAPSE safe)
  vg.setLineJoin("round")
  vg.setLineCap("round")
  local inRun = false
  local hasRun = false
  for i = 15, 2, -1 do
    local okLink = getSegDeath(dp, i) < 0.70 and getSegDeath(dp, i - 1) < 0.70
      and (dp <= 0.01 or (getSegPulverize(dp, i) < 0.55 and getSegPulverize(dp, i - 1) < 0.55))
    if okLink and m < 0.99 then
      local sFA = smoothstep((getEcdiseSegM(m, i) - 0.10) / 0.36)
      local sFB = smoothstep((getEcdiseSegM(m, i - 1) - 0.10) / 0.36)
      okLink = (sFA > 0.12 and sFB > 0.12)
    end
    if okLink and bucketArr and bucketFilter ~= nil then
      local ba, bb = bucketArr[i], bucketArr[i - 1]
      okLink = (((ba ~= 0) and ba or bb) == bucketFilter)
    end
    if okLink then
      if not hasRun then
        vg.beginPath()
        hasRun = true
      end
      if not inRun then
        vg.moveTo(SPINE_CX[i], SPINE_CY[i])
        inRun = true
      end
      vg.lineTo(SPINE_CX[i - 1], SPINE_CY[i - 1])
    else
      inRun = false
    end
  end
  if hasRun then
    local spinePulse = clamp01((0.84 + 0.16 * sin(fc * 0.18)) * energyAmp)
    drawEmeraldVeinStroke(2.5 + settlePulse * 1.4, spinePulse, false)
  end

  -- Step C: Faceted diamond emerald crystals & subtle lateral micro-veins (single crystal gliding via smoothFs)
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")
  for i = 15, 2, -1 do
    local segF2 = (m >= 0.99) and 1.0 or smoothstep((getEcdiseSegM(m, i) - 0.10) / 0.36)
    local inPass = (segF2 > 0.02 and (not bucketArr or bucketFilter == nil or bucketArr[i] == bucketFilter))
    if inPass then
      local sd = getSegDeath(dp, i)
      local sp = (dp > 0.01) and getSegPulverize(dp, i) or 0
      local ag = (dp > 0) and mats.getDeathAgonyGlow(dp, i) or 0
      local live = clamp01(1.0 - sd * 1.25) * (1.0 - sp)
      local s = segs[i]
      local persp = getAltPersp(s)
      local r = s.radius * persp
      local hw = max(s.spacing * 0.66, (s.segDist or 18) * 0.72) * persp
      local wave = 0.68 + 0.32 * sin(fc * spineFreq + i * 0.52)
      local inten = clamp01(wave * energyAmp * (isExposed and 1.15 or 1.0) * (1.0 + ag * 0.65))
      local cSc = 0.72 + 0.28 * segF2
      local cL = max(4.2, min(hw * 0.76, r * 0.42)) * cSc
      local cW = max(2.6, r * 0.24) * cSc
      local fs = (flipArr and flipArr[i]) or baseFlip
      local fromF = (flipFromArr and flipFromArr[i]) or fs
      local fProg = (flipProgArr and flipProgArr[i]) or 1.0
      local smoothFs = (fromF ~= fs and fProg < 0.999) and lerp(fromF, fs, smoothstep(fProg)) or fs

      drawPhase2SegEmeraldGem(s, smoothFs, segF2, live, sd, inten, cL, cW, r, detail)
    end
  end

  vg.pop()
end

-- ============================================================================
-- 6. Tail: Phase 1 Bone-Crown Thorns <-> Phase 2 Bifid Ivory Pincer
-- ============================================================================
local function drawPhase1TailThorn(th, split, hitFlash, detail, rollU)
  local u = (rollU ~= nil) and clamp01(rollU) or 1.0
  local bx, by, rot = th.baseX, th.baseY, th.ang
  local ln = th.len
  local bd = th.bend or 0
  if th.primary then
    by = by * u
    rot = rot * u
    bd = bd * u
  elseif u < 0.999 then
    local symLen = (ln < 18) and 15.5 or 21.5
    ln = lerp(symLen, ln, u)
  end
  if split > 0.01 then
    bx = bx + split * 9
    by = by + split * by * 1.15
    rot = rot + split * ((by < 0) and -0.35 or 0.35)
  end

  local hw = th.w * 0.5
  local mX = ln * 0.50
  local mTopY = -hw * 0.62 + bd * 0.65
  local mBotY =  hw * 0.62 + bd * 0.35
  local tipY = bd

  vg.push()
  vg.translate(bx, by)
  vg.rotate(rot)

  -- Single strictly convex pentagon body
  POLY_PENT[1], POLY_PENT[2] = -2.5, -hw
  POLY_PENT[3], POLY_PENT[4] =   mX,  mTopY
  POLY_PENT[5], POLY_PENT[6] =   ln,  tipY
  POLY_PENT[7], POLY_PENT[8] =   mX,  mBotY
  POLY_PENT[9], POLY_PENT[10] = -2.5,  hw
  vg.setFillColor(hitFlash and "#ffffff" or P1.spineLit)
  tracePolyN(POLY_PENT, 10); vg.fill()

  if not hitFlash then
    -- Single ventral mid-tone facet (strictly convex quad inside pentagon)
    vg.setFillColor(P1.spineMid)
    POLY_QUAD[1], POLY_QUAD[2] = -2.5,  hw * 0.20
    POLY_QUAD[3], POLY_QUAD[4] =   ln,  tipY
    POLY_QUAD[5], POLY_QUAD[6] =   mX,  mBotY
    POLY_QUAD[7], POLY_QUAD[8] = -2.5,  hw
    tracePolyN(POLY_QUAD, 8); vg.fill()

    if th.primary and detail then
      vg.setStrokeColor(P1.collarSpec, 0.78)
      vg.setLineWidth(1.1)
      vg.beginPath()
      vg.moveTo(-1.0, -hw * 0.72)
      vg.lineTo(mX, mTopY + 0.8)
      vg.lineTo(ln * 0.86, tipY - 0.2)
      vg.stroke()
    end
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(th.primary and 1.85 or 1.55)
  tracePolyN(POLY_PENT, 10); vg.stroke()

  vg.pop()
end

function M.drawTail(s, m, fc, hitFlash, flipY, detail, segDeath, agonyGlow, tailTension)
  if detail == nil then detail = not graphicsQuality.isPerformance() end
  local sd = segDeath or 0
  local ag = agonyGlow or 0
  local tt = clamp01(tailTension or 0)
  local sf = flipY or 1
  local sgn = (sf < 0) and -1 or 1
  local u = min(1.0, abs(sf))
  local r = s.radius

  vg.push()
  vg.translate(s.sx, s.sy)
  vg.rotate(atan2(-s.ty, -s.tx))
  local persp = getAltPersp(s)
  vg.scale(persp, (-sgn < 0) and -persp or persp)

  local tailM = getEcdiseSegM(m, SEG_COUNT)
  if tailM > 0.04 then
    local f2A = smoothstep((tailM - 0.04) / 0.38)
    local ext = smoothstep((tailM - 0.16) / 0.48)
    local sc = 0.55 + 0.45 * ext
    local emergeOpen = sin(ext * PI) * 5.2
    local pinch = sin(fc * 0.12) * 1.4 * ext - emergeOpen

    vg.push()
    if f2A < 0.999 then vg.mulAlpha(f2A) end
    vg.setLineJoin("bevel")
    vg.setLineCap("butt")

    -- 1. Symmetric bifid pincer arms (obsidian-violet chitin base + curved ivory bone blade, NO green orb)
    for side = -1, 1, 2 do
      local kx, ky   = 20.0 * sc, side * (15.8 * sc - pinch * 0.4)
      local ikx, iky = 16.5 * sc, side * (10.4 * sc - pinch * 0.4)

      POLY_QUAD[1], POLY_QUAD[2] = 2.0, side * 2.0
      POLY_QUAD[3], POLY_QUAD[4] = 3.0, side * 7.4
      POLY_QUAD[5], POLY_QUAD[6] = kx,  ky
      POLY_QUAD[7], POLY_QUAD[8] = ikx, iky
      vg.setFillColor(hitFlash and "#ffffff" or P2.bodyBase)
      tracePolyN(POLY_QUAD, 8); vg.fill()
      if not hitFlash then
        vg.setFillColor(P2.bodyLit)
        POLY_TRI[1], POLY_TRI[2] = 3.0, side * 7.4
        POLY_TRI[3], POLY_TRI[4] = kx,  ky
        POLY_TRI[5], POLY_TRI[6] = ikx, iky
        tracePolyN(POLY_TRI, 6); vg.fill()
      end
      vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
      vg.setLineWidth(1.85)
      tracePolyN(POLY_QUAD, 8); vg.stroke()

      -- Curved ivory bone blade (base quad + tip triangle, strictly convex)
      local mxOut, myOut = 31.5 * sc, side * (13.6 * sc - pinch * 0.7)
      local mxIn,  myIn  = 27.0 * sc, side * (9.8  * sc - pinch * 0.7)
      local tipX,  tipY  = 40.5 * (0.52 + 0.48 * ext), side * (3.6 * (0.60 + 0.40 * ext) - pinch)

      vg.setFillColor(hitFlash and "#ffffff" or P2.boneLit)
      POLY_QUAD[1], POLY_QUAD[2] = ikx,   iky
      POLY_QUAD[3], POLY_QUAD[4] = kx,    ky
      POLY_QUAD[5], POLY_QUAD[6] = mxOut, myOut
      POLY_QUAD[7], POLY_QUAD[8] = mxIn,  myIn
      tracePolyN(POLY_QUAD, 8); vg.fill()

      POLY_TRI[1], POLY_TRI[2] = mxIn,  myIn
      POLY_TRI[3], POLY_TRI[4] = mxOut, myOut
      POLY_TRI[5], POLY_TRI[6] = tipX,  tipY
      tracePolyN(POLY_TRI, 6); vg.fill()

      if not hitFlash then
        vg.setFillColor(P2.boneMid)
        POLY_TRI[1], POLY_TRI[2] = ikx,  iky
        POLY_TRI[3], POLY_TRI[4] = kx,   ky
        POLY_TRI[5], POLY_TRI[6] = mxIn, myIn
        tracePolyN(POLY_TRI, 6); vg.fill()
      end

      vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
      vg.setLineWidth(1.75)
      vg.beginPath()
      vg.moveTo(ikx, iky)
      vg.lineTo(kx, ky)
      vg.lineTo(mxOut, myOut)
      vg.lineTo(tipX, tipY)
      vg.lineTo(mxIn, myIn)
      vg.closePath()
      vg.stroke()

      if not hitFlash and tt > 0.02 then
        vg.beginPath()
        vg.moveTo(kx, ky)
        vg.lineTo(mxOut, myOut)
        vg.lineTo(tipX, tipY)
        vg.lineTo(mxIn, myIn)
        vg.setStrokeColor(P2.emeraldBright, tt * 0.86)
        vg.setLineWidth(2.2 + tt * 0.9)
        vg.stroke()
        vg.setStrokeColor(P2.emeraldCore, tt * 0.92)
        vg.setLineWidth(0.95)
        vg.stroke()
      end
    end

    -- 2. Obsidian-violet terminal socket (drawn over pincer roots for seamless join with seg 15)
    POLY_PENT[1], POLY_PENT[2] = -8.0, -r * 0.92
    POLY_PENT[3], POLY_PENT[4] =  2.0, -r * 0.90
    POLY_PENT[5], POLY_PENT[6] = 11.5,  0.0
    POLY_PENT[7], POLY_PENT[8] =  2.0,  r * 0.90
    POLY_PENT[9], POLY_PENT[10] = -8.0, r * 0.92
    vg.setFillColor(hitFlash and "#ffffff" or P2.bodyBase)
    tracePolyN(POLY_PENT, 10); vg.fill()
    if not hitFlash then
      if u > 0.02 then
        vg.setFillColor(P2.bodyLit, u)
        POLY_TRI[1], POLY_TRI[2] = -8.0, -r * 0.90
        POLY_TRI[3], POLY_TRI[4] =  2.0, -r * 0.88
        POLY_TRI[5], POLY_TRI[6] = 10.5,  0.0
        tracePolyN(POLY_TRI, 6); vg.fill()

        vg.setFillColor(P2.bellyDark, u)
        POLY_TRI[1], POLY_TRI[2] = -8.0,  r * 0.90
        POLY_TRI[3], POLY_TRI[4] =  2.0,  r * 0.88
        POLY_TRI[5], POLY_TRI[6] = 10.5,  0.0
        tracePolyN(POLY_TRI, 6); vg.fill()
      end

      vg.setStrokeColor(P2.trimMid, 0.92)
      vg.setLineWidth(2.0)
      vg.beginPath()
      vg.moveTo(-6.5, -r * 0.76)
      vg.lineTo(-6.5,  r * lerp(0.76, 0.18, u))
      vg.stroke()

      if sd > 0.02 then
        vg.setFillColor(PDEATH.ashFill, sd * 0.44)
        tracePolyN(POLY_PENT, 10); vg.fill()
      end
      if ag > 0.02 then
        vg.setStrokeColor(P2.emeraldBright, ag * 0.90); vg.setLineWidth(1.6)
        vg.beginPath(); vg.moveTo(-5.0, -r * 0.50); vg.lineTo(4.0, 0); vg.lineTo(-4.0, r * 0.45); vg.stroke()
      end
      if tt > 0.02 then
        vg.setStrokeColor(P2.emeraldBright, tt * 0.78); vg.setLineWidth(1.8)
        vg.beginPath(); vg.moveTo(-4.0, -r * 0.58); vg.lineTo(6.5, 0); vg.lineTo(-4.0, r * 0.58); vg.stroke()
      end
    end
    vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
    vg.setLineWidth(2.0)
    tracePolyN(POLY_PENT, 10); vg.stroke()

    vg.pop()
  end

  if tailM < 0.94 then
    local p1A = (tailM <= 0.28) and 1.0 or clamp01(1.0 - (tailM - 0.28) / 0.56)
    local split = (tailM <= 0.22) and 0.0 or smoothstep((tailM - 0.22) / 0.58)
    local peeling = (split > 0.01)

    vg.push()
    vg.mulAlpha(p1A)
    vg.setLineJoin("bevel")
    vg.setLineCap("butt")

    -- 1. Outer lateral crown thorns (behind terminal armored cup)
    drawPhase1TailThorn(P1_TAIL_THORNS[1], split, hitFlash, detail, u)
    drawPhase1TailThorn(P1_TAIL_THORNS[2], split, hitFlash, detail, u)

    -- 2. Terminal armored ochre/umber cup with golden front trim
    -- Ventral umber half (tucks behind dorsal cup before u=0)
    if u > 0.06 then
      local tuckV = (u < 0.25)
      if tuckV then vg.push(); vg.mulAlpha(clamp01((u - 0.06) / 0.19)) end
      if peeling then vg.push(); vg.translate(0, split * 5); vg.rotate(split * 0.20) end
      POLY_PENT[1], POLY_PENT[2] = -8.0,  0.0
      POLY_PENT[3], POLY_PENT[4] =  8.0,  0.0
      POLY_PENT[5], POLY_PENT[6] =  6.5,  r * 0.76
      POLY_PENT[7], POLY_PENT[8] = -1.0,  r * 1.02
      POLY_PENT[9], POLY_PENT[10] = -8.0, r * 0.92
      vg.setFillColor(hitFlash and "#ffffff" or P1.bellyMid)
      tracePolyN(POLY_PENT, 10); vg.fill()
      if not hitFlash then
        POLY_QUAD[1], POLY_QUAD[2] = -8.0,  r * 0.52
        POLY_QUAD[3], POLY_QUAD[4] =  6.8,  r * 0.52
        POLY_QUAD[5], POLY_QUAD[6] =  6.0,  r * 0.78
        POLY_QUAD[7], POLY_QUAD[8] = -7.5,  r * 0.92
        vg.setFillColor(P1.bellyDark)
        tracePolyN(POLY_QUAD, 8); vg.fill()
        if sd > 0.02 then
          vg.setFillColor(PDEATH.charInk, sd * 0.28)
          tracePolyN(POLY_PENT, 10); vg.fill()
        end
      end
      vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
      vg.setLineWidth(1.9)
      tracePolyN(POLY_PENT, 10); vg.stroke()
      if peeling then vg.pop() end
      if tuckV then vg.pop() end
    end

    -- Dorsal ochre-gold half (expands symmetrically at u=0)
    if peeling then vg.push(); vg.translate(0, -split * 5); vg.rotate(-split * 0.20) end
    POLY_PENT[1], POLY_PENT[2] = -8.0, -r * 0.94
    POLY_PENT[3], POLY_PENT[4] = -1.0, -r * 1.06
    POLY_PENT[5], POLY_PENT[6] =  7.5, -r * 0.76
    POLY_PENT[7], POLY_PENT[8] =  lerp(7.5, 9.0, u),  r * lerp(0.76, 0.18, u)
    POLY_PENT[9], POLY_PENT[10] = -8.0, r * lerp(0.94, 0.16, u)
    vg.setFillColor(hitFlash and "#ffffff" or P1.mid)
    tracePolyN(POLY_PENT, 10); vg.fill()
    if not hitFlash then
      if u > 0.02 then
        POLY_QUAD[1], POLY_QUAD[2] = -8.0, -r * 0.90
        POLY_QUAD[3], POLY_QUAD[4] = -1.0, -r * 1.01
        POLY_QUAD[5], POLY_QUAD[6] =  7.2, -r * 0.72
        POLY_QUAD[7], POLY_QUAD[8] = -8.0, -r * 0.30
        vg.setFillColor(P1.lit, u)
        tracePolyN(POLY_QUAD, 8); vg.fill()
      end

      -- Golden scalloped front trim hugging terminal rim (symmetric front band at u=0)
      local rimBotX = lerp(7.0, 8.4, u)
      local rimBotY = r * lerp(0.72, 0.14, u)
      vg.beginPath()
      vg.moveTo(-0.5, -r * 0.98)
      vg.lineTo( 7.0, -r * 0.72)
      vg.lineTo(rimBotX, rimBotY)
      vg.setStrokeColor(P1.seam, 0.92)
      vg.setLineWidth(3.0)
      vg.stroke()
      vg.setStrokeColor(P1.trimLit)
      vg.setLineWidth(1.8)
      vg.stroke()

      if u > 0.02 then
        vg.beginPath()
        vg.moveTo(rimBotX, rimBotY)
        vg.lineTo(-6.5, r * 0.12)
        vg.setStrokeColor(P1.seam, 0.92 * u)
        vg.setLineWidth(3.0)
        vg.stroke()
        vg.setStrokeColor(P1.trimLit, u)
        vg.setLineWidth(1.8)
        vg.stroke()
      end

      if sd > 0.02 then
        vg.setFillColor(PDEATH.ashFill, sd * 0.42)
        tracePolyN(POLY_PENT, 10); vg.fill()
      end
      if ag > 0.02 and u > 0.05 then
        vg.setStrokeColor(PSTAG.crack, ag * 0.90 * u); vg.setLineWidth(1.5)
        vg.beginPath(); vg.moveTo(-5.0, -r * 0.52); vg.lineTo(3.5, -r * 0.14); vg.lineTo(-4.0, r * 0.10); vg.stroke()
      end
      if tt > 0.02 then
        vg.beginPath()
        vg.moveTo(-0.5, -r * 0.98)
        vg.lineTo( 7.0, -r * 0.72)
        vg.lineTo(rimBotX, rimBotY)
        vg.setStrokeColor(PSTAG.crack, tt * 0.85); vg.setLineWidth(2.2); vg.stroke()
        vg.setStrokeColor(PSTAG.crackCore, tt * 0.90); vg.setLineWidth(0.9); vg.stroke()
      end
    end
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
    vg.setLineWidth(2.0)
    tracePolyN(POLY_PENT, 10); vg.stroke()
    if peeling then vg.pop() end

    -- 3. Intermediate lateral thorns & colossal primary central bone spur
    drawPhase1TailThorn(P1_TAIL_THORNS[3], split, hitFlash, detail, u)
    drawPhase1TailThorn(P1_TAIL_THORNS[4], split, hitFlash, detail, u)
    drawPhase1TailThorn(P1_TAIL_THORNS[5], split, hitFlash, detail, u)

    vg.pop()
  end
  vg.pop()
end

-- ============================================================================
-- 7. Ecdysis Outward-Flung Curved Ochre Carapace Shards with Gold Trim
-- ============================================================================
function M.drawEcdiseShards(segs, morph, fc, deathProg, hitFlash, detail, bucketArr, bucketFilter)
  if (deathProg or 0) > 0.01 or morph <= 0.08 or morph >= 0.995 then return end
  if detail == nil then detail = not graphicsQuality.isPerformance() end

  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  for k = 1, #ECDISE_SHARDS do
    local sh = ECDISE_SHARDS[k]
    local segM = getEcdiseSegM(morph, sh.seg)
    local s = segs[sh.seg]
    if s and segM > 0.20 and segM < 0.99 and not s.submerged and (not bucketArr or bucketFilter == nil or bucketArr[sh.seg] == bucketFilter) then
      local u = clamp01((segM - 0.20) / 0.78)
      local easeOut = 1.0 - (1.0 - u) * (1.0 - u)
      local px = s.sx + cos(sh.ang) * (sh.dist * easeOut + 10)
      local py = s.sy + sin(sh.ang) * (sh.dist * 0.58 * easeOut) + (sh.vy or -24) * easeOut + 42.0 * u * u
      local env = (u < 0.12) and (u / 0.12) or ((u > 0.68) and (1.0 - smoothstep((u - 0.68) / 0.32)) or 1.0)
      local sc = 0.96 - 0.24 * u
      local ln = sh.len * sc
      local wd = sh.w * sc
      if env > 0.02 then
        vg.push()
        vg.translate(px, py)
        vg.rotate(sh.rot * easeOut * 2.6 + fc * 0.03 * sh.side)
        vg.mulAlpha(env)

        -- Curved convex ochre carapace shard pentagon
        POLY_PENT[1], POLY_PENT[2] = -ln * 0.62,  wd * 0.36
        POLY_PENT[3], POLY_PENT[4] = -ln * 0.24, -wd * 0.68
        POLY_PENT[5], POLY_PENT[6] =  ln * 0.34, -wd * 0.74
        POLY_PENT[7], POLY_PENT[8] =  ln * 0.68,  wd * 0.02
        POLY_PENT[9], POLY_PENT[10] = ln * 0.08,  wd * 0.66
        vg.setFillColor(hitFlash and "#ffffff" or ((k % 2 == 0) and P1.mid or P1.lit))
        tracePolyN(POLY_PENT, 10); vg.fill()

        if not hitFlash then
          -- Lower shaded bevel facet
          POLY_TRI[1], POLY_TRI[2] = -ln * 0.62, wd * 0.36
          POLY_TRI[3], POLY_TRI[4] =  ln * 0.68, wd * 0.02
          POLY_TRI[5], POLY_TRI[6] =  ln * 0.08, wd * 0.66
          vg.setFillColor(P1.shade, 0.80)
          tracePolyN(POLY_TRI, 6); vg.fill()

          -- Golden scalloped trim on outer shard arc
          vg.beginPath()
          vg.moveTo(POLY_PENT[3], POLY_PENT[4])
          vg.lineTo(POLY_PENT[5], POLY_PENT[6])
          vg.lineTo(POLY_PENT[7], POLY_PENT[8])
          if detail then
            vg.setStrokeColor(P1.seam, 0.90); vg.setLineWidth(2.6); vg.stroke()
          end
          vg.setStrokeColor(P1.trimLit); vg.setLineWidth(1.5); vg.stroke()
        end

        -- Crisp ink contour around shard
        vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink); vg.setLineWidth(1.4)
        tracePolyN(POLY_PENT, 10); vg.stroke()

        if not hitFlash then
          -- Cooling neon emerald fracture edge on inner torn side
          local cool = 1.0 - u * 0.65
          vg.beginPath()
          vg.moveTo(POLY_PENT[7], POLY_PENT[8])
          vg.lineTo(POLY_PENT[9], POLY_PENT[10])
          vg.lineTo(POLY_PENT[1], POLY_PENT[2])
          vg.setStrokeColor(P2.emeraldBright, env * cool * 0.95); vg.setLineWidth(1.5); vg.stroke()
          if detail then
            vg.setStrokeColor(P2.emeraldCore, env * cool * 0.85); vg.setLineWidth(0.75); vg.stroke()
          end
        end
        vg.pop()
      end
    end
  end

  vg.setLineJoin("round")
  vg.setLineCap("round")
end

-- ============================================================================
-- 8. DEATH_COLLAPSE Ballistic Carapace & Bone Splinters (Zero-GC, 100% Convex)
-- ============================================================================
function M.drawDeathSplinters(segs, morph, fc, deathProg, hitFlash, detail, bucketArr, bucketFilter)
  local dp = deathProg or 0
  if dp <= 0.24 or dp >= 0.70 then return end
  if detail == nil then detail = not graphicsQuality.isPerformance() end
  local isP2 = ((morph or 0) >= 0.5)

  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  for k = 1, #DEATH_SHARDS do
    local sh = DEATH_SHARDS[k]
    local s = segs[sh.seg]
    local startDp = 0.26 + ((sh.seg - 1) / SEG_COUNT) * 0.22
    local u = (dp - startDp) / 0.18
    if s and u > 0.01 and u < 0.99 and (not bucketArr or bucketFilter == nil or bucketArr[sh.seg] == bucketFilter) then
      local easeOut = 1.0 - (1.0 - u) * (1.0 - u)
      local px = s.sx + cos(sh.ang) * (sh.dist * easeOut + 10) + WIND_DX * (28 * u * u)
      local py = s.sy + sin(sh.ang) * (sh.dist * 0.56 * easeOut) + (sh.vy or -26) * easeOut + 40.0 * u * u + WIND_DY * (28 * u * u)
      local env = (u < 0.12) and (u / 0.12) or ((u > 0.66) and (1.0 - smoothstep((u - 0.66) / 0.34)) or 1.0)
      local sc = 1.12 - 0.30 * u
      local ln = sh.len * sc
      local wd = sh.w * sc
      if env > 0.02 then
        vg.push()
        vg.translate(px, py)
        vg.rotate(sh.rot * easeOut * 2.5 + fc * 0.025 * sh.side)
        vg.mulAlpha(env)

        POLY_PENT[1], POLY_PENT[2] = -ln * 0.62,  wd * 0.36
        POLY_PENT[3], POLY_PENT[4] = -ln * 0.24, -wd * 0.68
        POLY_PENT[5], POLY_PENT[6] =  ln * 0.34, -wd * 0.74
        POLY_PENT[7], POLY_PENT[8] =  ln * 0.68,  wd * 0.02
        POLY_PENT[9], POLY_PENT[10] = ln * 0.08,  wd * 0.66
        if hitFlash then
          vg.setFillColor("#ffffff")
        elseif sh.isBone then
          vg.setFillColor(P2.boneLit)
        elseif isP2 then
          vg.setFillColor((k % 2 == 0) and P2.bodyBase or P2.bodyLit)
        else
          vg.setFillColor((k % 2 == 0) and P1.mid or P1.lit)
        end
        tracePolyN(POLY_PENT, 10); vg.fill()

        if not hitFlash then
          POLY_TRI[1], POLY_TRI[2] = -ln * 0.62, wd * 0.36
          POLY_TRI[3], POLY_TRI[4] =  ln * 0.68, wd * 0.02
          POLY_TRI[5], POLY_TRI[6] =  ln * 0.08, wd * 0.66
          if sh.isBone then
            vg.setFillColor(P2.boneMid, 0.85)
          else
            vg.setFillColor(isP2 and P2.bodyShade or P1.shade, 0.84)
          end
          tracePolyN(POLY_TRI, 6); vg.fill()

          if not sh.isBone then
            vg.beginPath()
            vg.moveTo(POLY_PENT[3], POLY_PENT[4])
            vg.lineTo(POLY_PENT[5], POLY_PENT[6])
            vg.lineTo(POLY_PENT[7], POLY_PENT[8])
            vg.setStrokeColor(isP2 and P2.trimMid or P1.trimLit); vg.setLineWidth(1.4); vg.stroke()
          end
        end

        vg.setStrokeColor(hitFlash and "#ffffff" or (isP2 and P2.ink or P1.ink)); vg.setLineWidth(1.4)
        tracePolyN(POLY_PENT, 10); vg.stroke()

        if not hitFlash then
          local cool = 1.0 - u * 0.72
          vg.beginPath()
          vg.moveTo(POLY_PENT[7], POLY_PENT[8])
          vg.lineTo(POLY_PENT[9], POLY_PENT[10])
          vg.lineTo(POLY_PENT[1], POLY_PENT[2])
          vg.setStrokeColor(isP2 and P2.emeraldBright or PSTAG.crack, env * cool * 0.90); vg.setLineWidth(1.4); vg.stroke()
          if detail then
            vg.setStrokeColor(isP2 and P2.emeraldCore or PSTAG.crackCore, env * cool * 0.80); vg.setLineWidth(0.7); vg.stroke()
          end
        end
        vg.pop()
      end
    end
  end

  vg.setLineJoin("round")
  vg.setLineCap("round")
end

return M
