-- Boss 5: Apófis, o Devorador das Dunas — Head Renderers (Phase 1 & Phase 2)
-- Zero-GC module extracted from apophisRenderer.lua (Phase 1 modularization).

local vg = require("src.render.vg")
local mats = require("src.render.bosses.apophisMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local PI = math.pi
local TAU = PI * 2

local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSTAG = mats.PALS.stagger
local GRADS = mats.GRADS

local POLY_QUAD = mats.POLY.QUAD
local POLY_PENT = mats.POLY.PENT
local POLY_HEX  = mats.POLY.HEX
local POLY_TRI  = mats.POLY.TRI

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local drawBeveledPlate = mats.drawBeveledPlate
local drawAcidVeinStroke = mats.drawAcidVeinStroke
local getAltPersp = mats.getAltPersp

-- Pre-allocated anatomy tables (zero per-frame allocations)
local DEFAULT_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0, eyeLookX = 0.35, eyeLookY = 0.0 }

local P1_PLATES = {
  { sgn = -1, yBaseFrac = -0.54, len = 52, w = 24, outer = true },
  { sgn =  1, yBaseFrac =  0.54, len = 52, w = 24, outer = true },
  { sgn = -1, yBaseFrac = -0.22, len = 46, w = 16, outer = false },
  { sgn =  1, yBaseFrac =  0.22, len = 46, w = 16, outer = false },
}

local P2_HOOKS = {
  { side = -1, outer = true,  baseX = 12, baseY = -17, angBase = -0.34, angMult = -0.28, len = 56, w = 11.5 },
  { side =  1, outer = true,  baseX = 12, baseY =  17, angBase =  0.34, angMult =  0.28, len = 56, w = 11.5 },
  { side = -1, outer = false, baseX = 20, baseY = -10, angBase = -0.14, angMult = -0.20, len = 42, w = 8.0 },
  { side =  1, outer = false, baseX = 20, baseY =  10, angBase =  0.14, angMult =  0.20, len = 42, w = 8.0 },
}

-- LEGACY Phase 2 eye pairs (removido na Fase 6)
local P2_EYE_PAIRS = {
  { x =  16, y =  11.0, rx = 5.4, ry = 2.4, ang =  0.40 },
  { x =   0, y =  18.5, rx = 7.2, ry = 3.0, ang =  0.22 },
  { x = -16, y =  21.5, rx = 5.2, ry = 2.2, ang = -0.18 },
}

-- ============================================================================
-- 1. Phase 1 Head (refactored to circular fleshy maw in Phase 3)
-- ============================================================================
function M.drawPhase1Head(r, jawOpen, m, fc, hitFlash, sensoryPulse)
  local p1A = (m <= 0.12) and 1.0 or clamp01(1.0 - (m - 0.12) / 0.82)
  if p1A <= 0.02 then return end
  local split = (m <= 0.05) and 0.0 or smoothstep((m - 0.05) / 0.85)
  local op = clamp01(jawOpen or 0.0)

  vg.push()
  vg.mulAlpha(p1A)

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

  for idx = 4, 1, -1 do
    local pl = P1_PLATES[idx]
    local sgn = pl.sgn
    local coneAng = pl.outer and (-sgn * 0.30) or (-sgn * 0.14)
    local openAng = pl.outer and (sgn * (op * 0.72 + split * 0.56)) or (sgn * (op * 0.36 + split * 0.44))
    local finalAng = lerp(coneAng, openAng, clamp01(op + split * 0.85))
    local sep = split * 14
    local baseX = pl.outer and 8 or 12
    local baseY = (r * pl.yBaseFrac) * (1.0 - (1 - op) * 0.28) + sgn * (op * 8 + sep)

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

-- ============================================================================
-- 2. Phase 2 Head (LEGACY 6-eye skull — refactored to blind 4-lobe head in Phase 6)
-- ============================================================================
function M.drawPhase2Head(r, jawOpen, m, fc, hitFlash, eyeLookX, eyeLookY)
  if m <= 0.12 then return end
  local f2A = smoothstep((m - 0.12) / 0.78)
  local op = max(0.24, clamp01(jawOpen or 0.58))
  local pulse = 0.76 + 0.24 * sin(fc * 0.20)
  local throatX = 24 + op * 18
  local mawRx = 15 + op * 12
  local mawRy = 10 + op * 11

  vg.push()
  vg.mulAlpha(f2A)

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

  for idx = 4, 1, -1 do
    local hk = P2_HOOKS[idx]
    local sgn = hk.side
    vg.push()
    vg.translate(hk.baseX, hk.baseY)
    vg.rotate(hk.angBase + op * hk.angMult)

    local ln, w = hk.len, hk.w
    POLY_QUAD[1], POLY_QUAD[2] = -6, -w * 0.56
    POLY_QUAD[3], POLY_QUAD[4] = ln * 0.60, -w * 0.42
    POLY_QUAD[5], POLY_QUAD[6] = ln * 0.56,  w * 0.46
    POLY_QUAD[7], POLY_QUAD[8] = -6, w * 0.62
    vg.setFillColor(hitFlash and "#ffffff" or (hk.outer and P2.bodyLit or P2.boneShade))
    tracePolyN(POLY_QUAD, 8); vg.fill()
    vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(1.9); vg.stroke()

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

  POLY_HEX[1], POLY_HEX[2] = -36, -r * 0.62
  POLY_HEX[3], POLY_HEX[4] = -6,  -r * 0.96
  POLY_HEX[5], POLY_HEX[6] = 36,  -r * 0.24
  POLY_HEX[7], POLY_HEX[8] = 36,   r * 0.24
  POLY_HEX[9], POLY_HEX[10] = -6,  r * 0.96
  POLY_HEX[11], POLY_HEX[12] = -36, r * 0.62
  vg.setFillColor(hitFlash and "#ffffff" or P2.bodyBase)
  tracePolyN(POLY_HEX, 12); vg.fill()

  if not hitFlash then
    POLY_TRI[1], POLY_TRI[2] = -34, -r * 0.58
    POLY_TRI[3], POLY_TRI[4] = -6, -r * 0.92
    POLY_TRI[5], POLY_TRI[6] = 34, 0
    vg.setFillColor(P2.bodyLit); tracePolyN(POLY_TRI, 6); vg.fill()
    POLY_TRI[1], POLY_TRI[2] = -34, r * 0.58
    POLY_TRI[3], POLY_TRI[4] = -6, r * 0.92
    POLY_TRI[5], POLY_TRI[6] = 34, 0
    vg.setFillColor(P2.bodyShade); tracePolyN(POLY_TRI, 6); vg.fill()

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

  if not hitFlash then
    local lkX = eyeLookX or 0.35
    local lkY = eyeLookY or 0.0
    for side = -1, 1, 2 do
      for pIdx = 1, 3 do
        local ep = P2_EYE_PAIRS[pIdx]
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

-- ============================================================================
-- 3. Combined Head Dispatch
-- ============================================================================
function M.drawHead(s, m, jawOpen, fc, hitFlash, isExposed, flipY, opts)
  local o = opts or DEFAULT_BODY_OPTS
  vg.push()
  vg.translate(s.sx, s.sy)
  vg.rotate(s.angle)
  local persp = getAltPersp(s)
  vg.scale(persp, ((flipY or 1) < 0) and -persp or persp)

  if m > 0.12 then M.drawPhase2Head(s.radius, jawOpen, m, fc, hitFlash, o.eyeLookX, o.eyeLookY) end
  if m < 0.94 then M.drawPhase1Head(s.radius, jawOpen, m, fc, hitFlash, o.sensoryPulse) end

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

return M
