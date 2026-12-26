-- Boss 5: Apófis, o Devorador das Dunas — Segments, Continuous Core, Lances, Tail & Ecdysis Shards
-- Zero-GC module extracted from apophisRenderer.lua (Phase 1 modularization).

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

local SEG_COUNT = mats.SEG_COUNT
local HOOD_MULT = mats.HOOD_WIDTH_MULT
local LANCE_SEG_ORDER = mats.LANCE_SEG_ORDER
local LANCE_DEFS = mats.LANCE_DEFS
local P1_TAIL_THORNS = mats.P1_TAIL_THORNS
local ECDISE_SHARDS = mats.ECDISE_SHARDS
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
local COLS = mats.COLS

local POLY_QUAD  = mats.POLY.QUAD
local POLY_PENT  = mats.POLY.PENT
local POLY_HEX   = mats.POLY.HEX
local POLY_TRI   = mats.POLY.TRI
local POLY_SHARD = mats.POLY.SHARD
local POLY_PTS16 = mats.POLY.PTS16
local TMP_C      = mats.POLY.TMP_C

local SCRATCH  = mats.SCRATCH
local HOOD_LX, HOOD_LY = SCRATCH.hoodLX, SCRATCH.hoodLY
local HOOD_RX, HOOD_RY = SCRATCH.hoodRX, SCRATCH.hoodRY
local HOOD_BLX, HOOD_BLY = SCRATCH.hoodBLX, SCRATCH.hoodBLY
local HOOD_BRX, HOOD_BRY = SCRATCH.hoodBRX, SCRATCH.hoodBRY

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local lerpColor = mats.lerpColor
local tracePolyN = mats.tracePolyN
local drawAcidVeinStroke = mats.drawAcidVeinStroke
local getAltPersp = mats.getAltPersp
local getSegDeath = mats.getSegDeath

-- ============================================================================
-- 1. Continuous Muscular/Chitin Connector Sleeve (Eliminates ALL gaps!)
-- ============================================================================
function M.drawContinuousBodyCore(segs, m, hitFlash, deathProg)
  local dp = clamp01(deathProg or 0)
  local ink = hitFlash and "#ffffff" or ((m > 0.5) and P2.ink or P1.ink)
  local col = lerpColor(TMP_C, COLS.p1Flesh, COLS.p2Flesh, m)

  for i = SEG_COUNT, 2, -1 do
    local segDeath = getSegDeath(dp, i)
    if segDeath < 0.90 then
      local a = segs[i]
      local b = segs[i - 1]
      local ra = a.radius * lerp(0.84, 0.72, m) * getAltPersp(a)
      local rb = b.radius * lerp(0.84, 0.72, m) * getAltPersp(b)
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

        -- Ecdysis emerald fire pulsing right through the cracked under-spine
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
-- 2. LEGACY Phase 2: Chitinous Articulated Legs (segs 3..11) — removido na Fase 5
-- ============================================================================
function M.drawChitinLegPair(s, i, m, fc, hitFlash)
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
-- 3. LEGACY Phase 2: Flared Naja Cobra Hood (segs 2..5) — removido na Fase 5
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

function M.drawCobraHood(segs, m, fc, hitFlash, hoodFlare)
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

    for i = 1, 5 do
      POLY_QUAD[1], POLY_QUAD[2] = bx[i], by[i]
      POLY_QUAD[3], POLY_QUAD[4] = ox[i], oy[i]
      POLY_QUAD[5], POLY_QUAD[6] = ox[i + 1], oy[i + 1]
      POLY_QUAD[7], POLY_QUAD[8] = bx[i + 1], by[i + 1]
      vg.setFillColor(hitFlash and "#ffffff" or ((side == -1) and P2.memMid or P2.memDark))
      tracePolyN(POLY_QUAD, 8); vg.fill()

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

      if not hitFlash and i >= 2 and i <= 4 then
        local vx0 = lerp(bx[i], ox[i], 0.50)
        local vy0 = lerp(by[i], oy[i], 0.50)
        local vx1 = lerp(bx[i + 1], ox[i + 1], 0.54)
        local vy1 = lerp(by[i + 1], oy[i + 1], 0.54)
        vg.beginPath(); vg.moveTo(vx0, vy0); vg.lineTo(vx1, vy1)
        drawAcidVeinStroke(2.2, ext * pulse * 0.92, i == 3)
      end
    end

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
-- 4. Phase 1 Cylindrical Armor Helpers (100% Convex Zero-GC Sub-Polygons)
-- ============================================================================
local function drawPhase1DorsalSpine(hw, r, i, hitFlash)
  local spH
  if i == 2 then
    spH = r * 0.30
  elseif i >= 3 and i <= 5 then
    spH = r * (0.60 - (i - 3) * 0.03)
  else
    spH = r * lerp(0.50, 0.38, (i - 6) / 9)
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

    vg.setFillColor(P1.spineShade, 0.80)
    POLY_TRI[1], POLY_TRI[2] = tipX, tipY
    POLY_TRI[3], POLY_TRI[4] = mbX, mbY
    POLY_TRI[5], POLY_TRI[6] = bx1, by1
    tracePolyN(POLY_TRI, 6); vg.fill()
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

local function drawPhase1VentralSpur(hw, r, frac, hitFlash)
  local spH = r * frac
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

local function drawPhase1VentralBelly(hw, r, i, split, hitFlash, isExposed, detail)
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
        vg.setStrokeColor(P1.crack, 0.78)
        vg.setLineWidth(1.05)
        for cIdx = 1, #cracks do
          local c = cracks[cIdx]
          if c.y0 >= 0.15 then
            vg.beginPath()
            vg.moveTo(c.x0 * hw, c.y0 * r)
            vg.lineTo(c.mx * hw, c.my * r)
            vg.lineTo(c.x1 * hw, c.y1 * r)
            vg.stroke()
          end
        end
      end
    end

    if isExposed then
      vg.setStrokeColor(PSTAG.crack, 0.90)
      vg.setLineWidth(1.5)
      vg.beginPath()
      vg.moveTo(-hw * 0.28, r * 0.24)
      vg.lineTo(hw * 0.06, r * 0.56)
      vg.lineTo(-hw * 0.12, r * 0.86)
      vg.stroke()
    end
  end

  tracePolyN(POLY_PTS16, 14)
  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(2.1)
  vg.stroke()
end

local function drawPhase1DorsalSaddle(hw, r, i, split, hitFlash, isExposed, detail)
  -- Strictly convex CW octagon with arched dorsal crest, shield lappet & shingled rear edge
  POLY_PTS16[1],  POLY_PTS16[2]  = -hw * 0.90, -r * 0.86
  POLY_PTS16[3],  POLY_PTS16[4]  =  hw * 0.04, -r * 1.02
  POLY_PTS16[5],  POLY_PTS16[6]  =  hw * 0.92, -r * 0.84
  POLY_PTS16[7],  POLY_PTS16[8]  =  hw * 1.02, -r * 0.34
  POLY_PTS16[9],  POLY_PTS16[10] =  hw * 0.84,  r * 0.14
  POLY_PTS16[11], POLY_PTS16[12] =  hw * 0.04,  r * 0.28
  POLY_PTS16[13], POLY_PTS16[14] = -hw * 0.88,  r * 0.12
  POLY_PTS16[15], POLY_PTS16[16] = -hw * 1.06, -r * 0.36

  vg.setFillColor(hitFlash and "#ffffff" or P1.mid)
  tracePolyN(POLY_PTS16, 16); vg.fill()

  if not hitFlash then
    -- 1. Upper sunlit dorsal band (convex pentagon)
    POLY_PENT[1], POLY_PENT[2] = -hw * 0.88, -r * 0.84
    POLY_PENT[3], POLY_PENT[4] =  hw * 0.04, -r * 0.99
    POLY_PENT[5], POLY_PENT[6] =  hw * 0.89, -r * 0.82
    POLY_PENT[7], POLY_PENT[8] =  hw * 0.96, -r * 0.36
    POLY_PENT[9], POLY_PENT[10] = -hw * 0.98, -r * 0.38
    vg.setFillColor(P1.lit)
    tracePolyN(POLY_PENT, 10); vg.fill()

    -- 2. Lower cylindrical shade band right above golden trim (convex pentagon)
    POLY_PENT[1], POLY_PENT[2] = -hw * 0.94, -r * 0.06
    POLY_PENT[3], POLY_PENT[4] =  hw * 0.90, -r * 0.06
    POLY_PENT[5], POLY_PENT[6] =  hw * 0.82,  r * 0.13
    POLY_PENT[7], POLY_PENT[8] =  hw * 0.04,  r * 0.26
    POLY_PENT[9], POLY_PENT[10] = -hw * 0.86,  r * 0.11
    vg.setFillColor(P1.shade)
    tracePolyN(POLY_PENT, 10); vg.fill()

    -- 3. Crisp dorsal ridge specular highlight (2 segments)
    vg.setStrokeColor(P1.ridge, 0.85)
    vg.setLineWidth(1.4)
    vg.beginPath()
    vg.moveTo(-hw * 0.66, -r * 0.80)
    vg.lineTo(hw * 0.04, -r * 0.92)
    vg.lineTo(hw * 0.62, -r * 0.78)
    vg.stroke()

    -- 4. Scalloped golden trim hugging overlapping rear & lower shield border (4 segments, 2 passes)
    vg.setLineJoin("bevel")
    vg.setLineCap("butt")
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

    -- 5. Central diamond stud (segs 3..15, cleaner taper near tail)
    if i >= 3 and i <= 15 then
      local cx = hw * 0.02
      local cy = -r * 0.44
      local stX = max((i >= 13) and 1.8 or 2.6, r * 0.13)
      local stY = max((i >= 13) and 1.8 or 2.4, r * 0.12)

      if r >= 16 then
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
      POLY_QUAD[1], POLY_QUAD[2] = cx, cy - ky
      POLY_QUAD[3], POLY_QUAD[4] = cx + kx, cy
      POLY_QUAD[5], POLY_QUAD[6] = cx, cy + ky
      POLY_QUAD[7], POLY_QUAD[8] = cx - kx, cy
      vg.setFillColor(P1.studCore)
      tracePolyN(POLY_QUAD, 8); vg.fill()
    end

    -- 6. Refined single-pass wear cracks on anterior/mid segments only
    if detail and r >= 22 then
      local cracks = SEG_CRACKS[i]
      if cracks then
        vg.setStrokeColor(P1.crack, 0.78)
        vg.setLineWidth(1.05)
        for cIdx = 1, #cracks do
          local c = cracks[cIdx]
          if c.y0 < 0.15 then
            vg.beginPath()
            vg.moveTo(c.x0 * hw, c.y0 * r)
            vg.lineTo(c.mx * hw, c.my * r)
            vg.lineTo(c.x1 * hw, c.y1 * r)
            vg.stroke()
          end
        end
      end
    end

    if isExposed then
      vg.setStrokeColor(PSTAG.crack, 0.92)
      vg.setLineWidth(1.7)
      vg.beginPath()
      vg.moveTo(-hw * 0.34, -r * 0.72)
      vg.lineTo(hw * 0.08, -r * 0.30)
      vg.lineTo(-hw * 0.14, r * 0.08)
      vg.stroke()
    end
  end

  -- Final crisp comic-ink outer silhouette (POLY_PTS16 preserved untouched)
  vg.setLineJoin("round")
  vg.setLineCap("round")
  tracePolyN(POLY_PTS16, 16)
  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(2.2)
  vg.stroke()
end

-- ============================================================================
-- 5. Embedded Lances (100% Convex Sub-Polygons + Dedicated Pass) & Body Segments
-- ============================================================================
function M.drawEmbeddedLance(r, def, fc, hitFlash, detail)
  if detail == nil then
    detail = not graphicsQuality.isPerformance()
  end

  vg.push()
  vg.translate(def.offX or 0, r * def.offY * def.side)
  vg.rotate(def.tilt)

  -- 1. Entry wound diamond & 3 radial impact cracks on armor plate
  if not hitFlash then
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
    local bLen = def.bannerLen or 20
    local bTop = -def.len + 4.5
    local bH = (bLen >= 25) and 11.8 or 10.2
    local midY = bTop + bH * 0.49
    local bBot = bTop + bH
    local wave = sin(fc * 0.12 + def.len * 0.7) * 2.6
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
  POLY_QUAD[5], POLY_QUAD[6] =  1.75, -def.len + 2.0
  POLY_QUAD[7], POLY_QUAD[8] = -1.75, -def.len + 2.0
  vg.setFillColor(hitFlash and "#ffffff" or P1.woodShaft)
  tracePolyN(POLY_QUAD, 8); vg.fill()

  if not hitFlash and detail then
    vg.setStrokeColor(P1.woodLit, 0.92)
    vg.setLineWidth(1.15)
    vg.beginPath()
    vg.moveTo(-1.05, 3.6)
    vg.lineTo(-0.75, -def.len + 2.8)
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
  POLY_QUAD[1], POLY_QUAD[2] =  0.0, -def.len + 2.2
  POLY_QUAD[3], POLY_QUAD[4] = -4.6, -def.len - 1.4
  POLY_QUAD[5], POLY_QUAD[6] =  0.0, -def.len - 13.5
  POLY_QUAD[7], POLY_QUAD[8] =  4.6, -def.len - 1.4
  vg.setFillColor(hitFlash and "#ffffff" or P1.ironDark)
  tracePolyN(POLY_QUAD, 8); vg.fill()

  if not hitFlash then
    vg.setFillColor(P1.ironLit)
    POLY_TRI[1], POLY_TRI[2] =  0.0, -def.len + 2.2
    POLY_TRI[3], POLY_TRI[4] = -4.6, -def.len - 1.4
    POLY_TRI[5], POLY_TRI[6] =  0.0, -def.len - 13.5
    tracePolyN(POLY_TRI, 6); vg.fill()
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(1.45)
  tracePolyN(POLY_QUAD, 8); vg.stroke()

  vg.pop()
end

function M.drawEmbeddedLancesPass(segs, m, fc, hitFlash, deathProg, flipY)
  if m >= 0.94 then return end
  local p1A = (m <= 0.12) and 1.0 or clamp01(1.0 - (m - 0.12) / 0.82)
  local split = (m <= 0.05) and 0.0 or smoothstep((m - 0.05) / 0.85)
  if split >= 0.68 or p1A <= 0.02 then return end

  local lanceAlpha = p1A * (1.0 - split / 0.68)
  local peeling = (split > 0.01)
  local detail = not graphicsQuality.isPerformance()
  local dp = clamp01(deathProg or 0)
  local flipScale = ((flipY or 1) < 0) and -1 or 1

  vg.push()
  vg.mulAlpha(lanceAlpha)
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  for idx = 1, #LANCE_SEG_ORDER do
    local segIdx = LANCE_SEG_ORDER[idx]
    local def = LANCE_DEFS[segIdx]
    local s = segs[segIdx]
    if s and def then
      local segDeath = getSegDeath(dp, segIdx)
      if segDeath < 0.95 then
        vg.push()
        if segDeath > 0 then vg.mulAlpha(1.0 - segDeath) end
        vg.translate(s.sx, s.sy)
        vg.rotate(s.angle)
        local persp = getAltPersp(s)
        vg.scale(persp, persp * flipScale)
        if peeling then
          local sepY = split * (s.radius * 0.56 + 7)
          local peelAng = split * 0.38
          local sgn = (def.side == 1) and -1 or 1
          vg.translate(0, sgn * sepY)
          vg.rotate(sgn * peelAng)
        end
        M.drawEmbeddedLance(s.radius, def, fc, hitFlash, detail)
        vg.pop()
      end
    end
  end

  vg.pop()
end

function M.drawBodySegment(s, i, m, fc, hitFlash, isExposed, flipY)
  local r = s.radius
  local hw = max(s.spacing * 0.66, (s.segDist or 18) * 0.72)
  local wave = 0.65 + 0.35 * sin(fc * 0.16 - i * 0.52)

  vg.push()
  vg.translate(s.sx, s.sy)
  vg.rotate(s.angle)
  local persp = getAltPersp(s)
  vg.scale(persp, ((flipY or 1) < 0) and -persp or persp)

  -- 1. Phase 2 sculpted chitinous scale-plate + emerald vertebra + sickle dorsal spine
  if m > 0.08 then
    local f2A = smoothstep((m - 0.08) / 0.78)
    vg.push()
    vg.mulAlpha(f2A)
    local bR = r * 0.86

    POLY_HEX[1], POLY_HEX[2] = -hw * 0.96, -bR * 0.78
    POLY_HEX[3], POLY_HEX[4] = hw * 0.25, -bR * 0.96
    POLY_HEX[5], POLY_HEX[6] = hw * 0.98, 0
    POLY_HEX[7], POLY_HEX[8] = hw * 0.25,  bR * 0.96
    POLY_HEX[9], POLY_HEX[10] = -hw * 0.96, bR * 0.78
    POLY_HEX[11], POLY_HEX[12] = -hw * 0.58, 0
    vg.setFillColor(hitFlash and "#ffffff" or P2.bodyBase)
    tracePolyN(POLY_HEX, 12); vg.fill()

    if not hitFlash then
      POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.92, -bR * 0.74
      POLY_QUAD[3], POLY_QUAD[4] = hw * 0.24, -bR * 0.92
      POLY_QUAD[5], POLY_QUAD[6] = hw * 0.86, 0
      POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.54, 0
      vg.setFillColor(P2.bodyLit); tracePolyN(POLY_QUAD, 8); vg.fill()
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

      vg.beginPath()
      vg.moveTo(-hw * 0.12, -bR * 0.56); vg.lineTo(hw * 0.34, -bR * 0.44)
      vg.moveTo(-hw * 0.12,  bR * 0.56); vg.lineTo(hw * 0.34,  bR * 0.44)
      drawAcidVeinStroke(1.3, wave * (isExposed and 1.15 or 0.85), isExposed)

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

    if i >= 2 and i <= 14 then
      local spH = (19 + r * 0.56) * smoothstep((m - 0.15) / 0.85)
      POLY_QUAD[1], POLY_QUAD[2] =  hw * 0.18, -2.5
      POLY_QUAD[3], POLY_QUAD[4] = -hw * 0.16, -spH * 0.56
      POLY_QUAD[5], POLY_QUAD[6] = -hw * 1.15, -spH
      POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.42, -2.5
      vg.setFillColor(hitFlash and "#ffffff" or P2.boneShade); tracePolyN(POLY_QUAD, 8); vg.fill()
      if not hitFlash then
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

  -- 2. Phase 1 overlapping cylindrical ochre-gold saddle, scalloped trim, diamond stud & dark umber belly
  if m < 0.94 then
    local p1A = (m <= 0.12) and 1.0 or clamp01(1.0 - (m - 0.12) / 0.82)
    local split = (m <= 0.05) and 0.0 or smoothstep((m - 0.05) / 0.85)
    local peeling = (split > 0.01)
    local sepY = split * (r * 0.56 + 7)
    local peelAng = split * 0.38
    local detail = not graphicsQuality.isPerformance()

    vg.push()
    vg.mulAlpha(p1A)
    vg.setLineJoin("bevel")
    vg.setLineCap("butt")

    -- 2A. Curved dorsal ivory bone spine (drawn BEFORE saddle so base sits tucked under shell)
    if i >= 2 and i <= 15 and split < 0.72 then
      if peeling then
        vg.push()
        vg.mulAlpha(1.0 - split / 0.72)
        vg.translate(0, -sepY)
        vg.rotate(-peelAng)
        drawPhase1DorsalSpine(hw, r, i, hitFlash)
        vg.pop()
      else
        drawPhase1DorsalSpine(hw, r, i, hitFlash)
      end
    end

    -- 2B. Subtle ventral bone spurs on segments 4, 7 & 10
    local vSpur = P1_VENTRAL_SPURS[i]
    if vSpur and split < 0.72 then
      if peeling then
        vg.push()
        vg.mulAlpha(1.0 - split / 0.72)
        vg.translate(0, sepY)
        vg.rotate(peelAng)
        drawPhase1VentralSpur(hw, r, vSpur, hitFlash)
        vg.pop()
      else
        drawPhase1VentralSpur(hw, r, vSpur, hitFlash)
      end
    end

    -- 2C. Cylindrical deep umber belly block (lower ~45%)
    if peeling then
      vg.push()
      vg.translate(0, sepY)
      vg.rotate(peelAng)
      drawPhase1VentralBelly(hw, r, i, split, hitFlash, isExposed, detail)
      vg.pop()
    else
      drawPhase1VentralBelly(hw, r, i, split, hitFlash, isExposed, detail)
    end

    -- 2D. Arched ochre-gold dorsal saddle with scalloped trim, diamond stud & wear cracks
    if peeling then
      vg.push()
      vg.translate(0, -sepY)
      vg.rotate(-peelAng)
      drawPhase1DorsalSaddle(hw, r, i, split, hitFlash, isExposed, detail)
      vg.pop()
    else
      drawPhase1DorsalSaddle(hw, r, i, split, hitFlash, isExposed, detail)
    end

    vg.pop()
  end

  vg.pop()
end

-- ============================================================================
-- 6. Tail: Phase 1 Bone-Crown Thorns <-> Phase 2 Bifid Venom Stinger (Phase 6)
-- ============================================================================
local function drawPhase1TailThorn(th, split, hitFlash, detail)
  local bx, by, rot = th.baseX, th.baseY, th.ang
  if split > 0.01 then
    bx = bx + split * 9
    by = by + split * th.baseY * 1.15
    rot = rot + split * ((th.baseY < 0) and -0.35 or 0.35)
  end

  local ln = th.len
  local hw = th.w * 0.5
  local bd = th.bend or 0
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

function M.drawTail(s, m, fc, hitFlash, flipY)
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
    local peeling = (split > 0.01)
    local detail = not graphicsQuality.isPerformance()

    vg.push()
    vg.mulAlpha(p1A)
    vg.setLineJoin("bevel")
    vg.setLineCap("butt")

    -- 1. Outer lateral crown thorns (behind terminal armored cup)
    drawPhase1TailThorn(P1_TAIL_THORNS[1], split, hitFlash, detail)
    drawPhase1TailThorn(P1_TAIL_THORNS[2], split, hitFlash, detail)

    -- 2. Terminal armored ochre/umber cup with golden front trim
    -- Ventral umber half
    if peeling then vg.push(); vg.translate(0, split * 10); vg.rotate(split * 0.35) end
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
    end
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
    vg.setLineWidth(1.9)
    tracePolyN(POLY_PENT, 10); vg.stroke()
    if peeling then vg.pop() end

    -- Dorsal ochre-gold half
    if peeling then vg.push(); vg.translate(0, -split * 10); vg.rotate(-split * 0.35) end
    POLY_PENT[1], POLY_PENT[2] = -8.0, -r * 0.94
    POLY_PENT[3], POLY_PENT[4] = -1.0, -r * 1.06
    POLY_PENT[5], POLY_PENT[6] =  7.5, -r * 0.76
    POLY_PENT[7], POLY_PENT[8] =  9.0,  r * 0.18
    POLY_PENT[9], POLY_PENT[10] = -8.0, r * 0.16
    vg.setFillColor(hitFlash and "#ffffff" or P1.mid)
    tracePolyN(POLY_PENT, 10); vg.fill()
    if not hitFlash then
      POLY_QUAD[1], POLY_QUAD[2] = -8.0, -r * 0.90
      POLY_QUAD[3], POLY_QUAD[4] = -1.0, -r * 1.01
      POLY_QUAD[5], POLY_QUAD[6] =  7.2, -r * 0.72
      POLY_QUAD[7], POLY_QUAD[8] = -8.0, -r * 0.30
      vg.setFillColor(P1.lit)
      tracePolyN(POLY_QUAD, 8); vg.fill()

      -- Golden scalloped front trim hugging terminal rim
      vg.beginPath()
      vg.moveTo(-0.5, -r * 0.98)
      vg.lineTo( 7.0, -r * 0.72)
      vg.lineTo( 8.4,  r * 0.14)
      vg.lineTo(-6.5,  r * 0.12)
      vg.setStrokeColor(P1.seam, 0.92)
      vg.setLineWidth(3.0)
      vg.stroke()
      vg.setStrokeColor(P1.trimLit)
      vg.setLineWidth(1.8)
      vg.stroke()
    end
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
    vg.setLineWidth(2.0)
    tracePolyN(POLY_PENT, 10); vg.stroke()
    if peeling then vg.pop() end

    -- 3. Intermediate lateral thorns & colossal primary central bone spur
    drawPhase1TailThorn(P1_TAIL_THORNS[3], split, hitFlash, detail)
    drawPhase1TailThorn(P1_TAIL_THORNS[4], split, hitFlash, detail)
    drawPhase1TailThorn(P1_TAIL_THORNS[5], split, hitFlash, detail)

    vg.pop()
  end
  vg.pop()
end

-- ============================================================================
-- 6. Ecdysis Outward-Flung Carapace Splinters
-- ============================================================================
function M.drawEcdiseShards(segs, morph, fc)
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

return M
