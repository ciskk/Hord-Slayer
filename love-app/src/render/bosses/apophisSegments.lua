-- Boss 5: Apófis, o Devorador das Dunas — Segments, Continuous Core, Lances, Tail & Ecdysis Shards
-- Zero-GC module extracted from apophisRenderer.lua (Phase 1 modularization).

local vg = require("src.render.vg")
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
local LANCE_DEFS = mats.LANCE_DEFS
local ECDISE_SHARDS = mats.ECDISE_SHARDS

local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSTAG = mats.PALS.stagger
local COLS = mats.COLS

local POLY_QUAD  = mats.POLY.QUAD
local POLY_PENT  = mats.POLY.PENT
local POLY_HEX   = mats.POLY.HEX
local POLY_TRI   = mats.POLY.TRI
local POLY_SHARD = mats.POLY.SHARD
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
-- 4. Embedded Lances & Body Segments
-- ============================================================================
function M.drawEmbeddedLance(r, def, fc, hitFlash)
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

function M.drawBodySegment(s, i, m, fc, hitFlash, isExposed, flipY)
  local r = s.radius
  local hw = max(s.spacing * 0.62, (s.segDist or 18) * 0.68)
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

  -- 2. Phase 1 overlapping cylindrical ochre-gold armor scutes
  if m < 0.94 then
    local p1A = (m <= 0.12) and 1.0 or clamp01(1.0 - (m - 0.12) / 0.82)
    local split = (m <= 0.05) and 0.0 or smoothstep((m - 0.05) / 0.85)
    local sepY = split * (r * 0.62 + 8)
    local peelAng = split * 0.42

    vg.push()
    vg.mulAlpha(p1A)

    for half = -1, 1, 2 do
      vg.push()
      if split > 0.01 then
        vg.translate(0, half * sepY)
        vg.rotate(half * peelAng)
      end
      local yOut = half * r * 1.00
      local yIn = (split > 0.02) and (half * 2.0) or 0
      POLY_PENT[1], POLY_PENT[2] = -hw * 0.98, yIn
      POLY_PENT[3], POLY_PENT[4] = -hw * 0.78, yOut * 0.90
      POLY_PENT[5], POLY_PENT[6] = hw * 0.24, yOut * 1.04
      POLY_PENT[7], POLY_PENT[8] = hw * 0.86, yOut * 0.82
      POLY_PENT[9], POLY_PENT[10] = hw * 0.96, yIn

      if hitFlash then
        vg.setFillColor("#ffffff")
        tracePolyN(POLY_PENT, 10); vg.fill()
      elseif half == -1 then
        vg.setFillColor(P1.mid); tracePolyN(POLY_PENT, 10); vg.fill()
        POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.74, yOut * 0.88
        POLY_QUAD[3], POLY_QUAD[4] = hw * 0.24, yOut * 1.02
        POLY_QUAD[5], POLY_QUAD[6] = hw * 0.74, yOut * 0.42
        POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.86, yOut * 0.36
        vg.setFillColor(P1.lit); tracePolyN(POLY_QUAD, 8); vg.fill()
      else
        vg.setFillColor(P1.shade); tracePolyN(POLY_PENT, 10); vg.fill()
        POLY_QUAD[1], POLY_QUAD[2] = -hw * 0.92, yOut * 0.48
        POLY_QUAD[3], POLY_QUAD[4] = hw * 0.78, yOut * 0.50
        POLY_QUAD[5], POLY_QUAD[6] = hw * 0.24, yOut * 1.02
        POLY_QUAD[7], POLY_QUAD[8] = -hw * 0.76, yOut * 0.88
        vg.setFillColor(P1.dark); tracePolyN(POLY_QUAD, 8); vg.fill()
      end

      if not hitFlash then
        if half == -1 then
          vg.setStrokeColor(P1.ridge, 0.90); vg.setLineWidth(1.6)
          vg.beginPath(); vg.moveTo(-hw * 0.68, yOut * 0.78); vg.lineTo(hw * 0.24, yOut * 0.92); vg.stroke()
        end
        vg.setStrokeColor(P1.seam, 0.62); vg.setLineWidth(1.2)
        vg.beginPath(); vg.moveTo(-hw * 0.42, yOut * 0.44); vg.lineTo(hw * 0.48, yOut * 0.38); vg.stroke()
        vg.setFillColor(P1.dark, 0.85)
        vg.fillCircle(hw * 0.56, yOut * 0.62, max(1.2, r * 0.055), 5)
      end

      vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink); vg.setLineWidth(2.15)
      tracePolyN(POLY_PENT, 10); vg.stroke()

      if isExposed and not hitFlash then
        vg.setStrokeColor(PSTAG.crack, 0.90); vg.setLineWidth(1.6)
        vg.beginPath(); vg.moveTo(-hw * 0.25, yIn); vg.lineTo(hw * 0.08, yOut * 0.52); vg.lineTo(-hw * 0.12, yOut * 0.86); vg.stroke()
      end
      vg.pop()
    end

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
      M.drawEmbeddedLance(r, lDef, fc, hitFlash)
      vg.pop()
    end

    vg.pop()
  end

  vg.pop()
end

-- ============================================================================
-- 5. Tail: Phase 1 Blunt Armored Cone <-> Phase 2 Bifid Venom Stinger
-- ============================================================================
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
