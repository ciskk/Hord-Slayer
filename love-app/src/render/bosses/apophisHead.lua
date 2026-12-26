-- Boss 5: Apófis, o Devorador das Dunas — Head Renderers (Phase 1 & Phase 2)
-- Zero-GC module extracted from apophisRenderer.lua (Phase 1 modularization).

local vg = require("src.render.vg")
local mats = require("src.render.bosses.apophisMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local PI = math.pi
local TAU = PI * 2

local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSTAG = mats.PALS.stagger
local GRADS = mats.GRADS

local POLY_QUAD  = mats.POLY.QUAD
local POLY_PENT  = mats.POLY.PENT
local POLY_HEX   = mats.POLY.HEX
local POLY_TRI   = mats.POLY.TRI
local POLY_PTS16 = mats.POLY.PTS16

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local drawAcidVeinStroke = mats.drawAcidVeinStroke
local getAltPersp = mats.getAltPersp

-- Pre-allocated anatomy tables (zero per-frame allocations)
local DEFAULT_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0, eyeLookX = 0.35, eyeLookY = 0.0 }

-- Pre-allocated Phase 1 cervical spikes (drawn behind the dark bronze neck band)
local P1_NECK_SPIKES = {
  { baseX = -10, sgn = -1, len = 26, w = 12.0, lean = -0.34 }, -- anterior dorsal
  { baseX = -22, sgn = -1, len = 21, w = 10.0, lean = -0.58 }, -- posterior dorsal
  { baseX = -10, sgn =  1, len = 18, w = 10.0, lean =  0.42 }, -- anterior ventral
  { baseX = -21, sgn =  1, len = 14, w =  8.5, lean =  0.65 }, -- posterior ventral
}

-- Pre-allocated Phase 1 sensory notch vertical positions on neck band (fraction of r)
local P1_NECK_NOTCHES = { -0.48, 0.0, 0.44 }

-- Pre-allocated Phase 1 colossal curved ivory outer tusks (back -> front draw order)
local P1_TUSKS = {
  { sgn = -1, openX = 24, openY = -0.72, closeX = 20, closeY = -0.36, openAng = -0.18, closeAng =  0.60, len = 25, w = 12.5, major = false },
  { sgn =  1, openX = 24, openY =  0.72, closeX = 20, closeY =  0.36, openAng =  0.18, closeAng = -0.60, len = 25, w = 12.5, major = false },
  { sgn = -1, openX = 28, openY = -0.56, closeX = 24, closeY = -0.24, openAng = -0.06, closeAng =  0.22, len = 36, w = 13.5, major = true  },
  { sgn =  1, openX = 28, openY =  0.56, closeX = 24, closeY =  0.24, openAng =  0.06, closeAng = -0.22, len = 36, w = 13.5, major = true  },
}

-- Precomputed unit-circle tooth directions (zero cos/sin per tooth per frame!)
local function buildToothRing(count, phase, halfW)
  local ring = {}
  for t = 1, count do
    local a = (t / count) * TAU + phase
    local ca, sa = cos(a), sin(a)
    ring[t] = { ca = ca, sa = sa, px = -sa * halfW, py = ca * halfW }
  end
  return ring
end

local TOOTH_RING_1 = buildToothRing(9, 0.18, 3.6)
local TOOTH_RING_2 = buildToothRing(6, 0.56, 2.8)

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
-- 1. Phase 1 Head: Blind Circular Fleshy Maw, Collar, Neck Spikes & 4 Tusks
--    (100% convex zero-GC polygons & ellipses; drill-cone rig at jawOpen = 0)
-- ============================================================================
local function drawPhase1NeckSpike(r, sp, hitFlash)
  local sgn = sp.sgn
  local ln = sp.len
  local hw = sp.w * 0.5
  local baseY = sgn * r * 0.80

  vg.push()
  vg.translate(sp.baseX, baseY)
  vg.rotate(sp.lean)

  local bx0, by0 =  hw, -sgn * 3
  local bx1, by1 = -hw, -sgn * 3
  local mfX, mfY =  hw * 0.52, sgn * ln * 0.50
  local mbX, mbY = -hw * 0.44, sgn * ln * 0.42
  local tipX, tipY = -hw * 0.85, sgn * ln

  vg.setFillColor(hitFlash and "#ffffff" or P1.neckSpike)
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
    vg.setStrokeColor(P1.neckSpikeLit, 0.90)
    vg.setLineWidth(1.25)
    vg.beginPath()
    vg.moveTo(bx0 * 0.82, by0 + sgn * 2)
    vg.lineTo(mfX, mfY)
    vg.lineTo(tipX, tipY)
    vg.stroke()
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(1.8)
  vg.beginPath()
  vg.moveTo(bx0, by0)
  vg.lineTo(mfX, mfY)
  vg.lineTo(tipX, tipY)
  vg.lineTo(mbX, mbY)
  vg.lineTo(bx1, by1)
  vg.stroke()

  vg.pop()
end

local function drawPhase1ToothRing(ring, cavX, radX, radY, innerScale, fillCol)
  vg.setFillColor(fillCol)
  for t = 1, #ring do
    local td = ring[t]
    local bx = cavX + td.ca * radX
    local by = td.sa * radY
    POLY_TRI[1], POLY_TRI[2] = bx + td.px, by + td.py
    POLY_TRI[3], POLY_TRI[4] = bx - td.px, by - td.py
    POLY_TRI[5], POLY_TRI[6] = cavX + td.ca * (radX * innerScale), td.sa * (radY * innerScale)
    tracePolyN(POLY_TRI, 6); vg.fill()
    vg.setStrokeColor(P1.ink); vg.setLineWidth(1.05); vg.stroke()
    vg.setFillColor(fillCol)
  end
end

local function drawPhase1Tusk(r, tk, op, split, fc, hitFlash)
  local sgn = tk.sgn
  local openMix = clamp01(op + split * 0.85)
  local baseX = lerp(tk.closeX, tk.openX, openMix) + split * 4
  local baseY = r * lerp(tk.closeY, tk.openY, openMix) + sgn * (split * 12)
  local rotAng = lerp(tk.closeAng, tk.openAng, openMix) + sgn * (split * 0.45)

  vg.push()
  vg.translate(baseX, baseY)
  vg.rotate(rotAng)

  local ln = tk.len
  local w = tk.w
  local outB_x, outB_y = -3, sgn * w * 0.52
  local inB_x,  inB_y  = -3, -sgn * w * 0.46
  local outM_x, outM_y = ln * 0.54, sgn * w * 0.30
  local inM_x,  inM_y  = ln * 0.50, -sgn * w * 0.26
  local tipX,   tipY   = ln, -sgn * w * lerp(tk.major and 0.14 or 0.12, tk.major and 0.46 or 0.36, openMix)

  -- Subtle fleshy crimson root socket when maw opens
  if not hitFlash and op > 0.20 then
    vg.setFillColor(P1.throatFold, min(0.88, op * 0.92))
    vg.fillEllipse(-1.5, 0, 5.2, w * 0.62, 0, 8)
  end

  local mainFill = hitFlash and "#ffffff" or P1.toothLit
  vg.setFillColor(mainFill)
  POLY_QUAD[1], POLY_QUAD[2] = outB_x, outB_y
  POLY_QUAD[3], POLY_QUAD[4] = outM_x, outM_y
  POLY_QUAD[5], POLY_QUAD[6] = inM_x,  inM_y
  POLY_QUAD[7], POLY_QUAD[8] = inB_x,  inB_y
  tracePolyN(POLY_QUAD, 8); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = outM_x, outM_y
  POLY_TRI[3], POLY_TRI[4] = tipX,   tipY
  POLY_TRI[5], POLY_TRI[6] = inM_x,  inM_y
  tracePolyN(POLY_TRI, 6); vg.fill()

  if not hitFlash then
    -- Ivory cylindrical mid-tone & deeper underside shade
    vg.setFillColor(P1.toothMid, 0.86)
    POLY_TRI[1], POLY_TRI[2] = inB_x, inB_y
    POLY_TRI[3], POLY_TRI[4] = inM_x, inM_y
    POLY_TRI[5], POLY_TRI[6] = ln * 0.30, sgn * w * 0.08
    tracePolyN(POLY_TRI, 6); vg.fill()

    vg.setFillColor(P1.toothShade, 0.62)
    POLY_TRI[1], POLY_TRI[2] = inB_x, inB_y
    POLY_TRI[3], POLY_TRI[4] = inM_x, inM_y
    POLY_TRI[5], POLY_TRI[6] = tipX, tipY
    tracePolyN(POLY_TRI, 6); vg.fill()

    -- Crisp sunlit leading tusk bevel
    vg.setStrokeColor(P1.collarSpec, 0.72)
    vg.setLineWidth(1.1)
    vg.beginPath()
    vg.moveTo(outB_x + 2, outB_y - sgn * 1.4)
    vg.lineTo(outM_x, outM_y - sgn * 1.0)
    vg.lineTo(tipX, tipY)
    vg.stroke()
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
  vg.setLineWidth(1.95)
  vg.beginPath()
  vg.moveTo(outB_x, outB_y)
  vg.lineTo(outM_x, outM_y)
  vg.lineTo(tipX, tipY)
  vg.lineTo(inM_x, inM_y)
  vg.lineTo(inB_x, inB_y)
  vg.closePath()
  vg.stroke()

  vg.pop()
end

function M.drawPhase1Head(r, jawOpen, m, fc, hitFlash, sensoryPulse)
  local p1A = (m <= 0.12) and 1.0 or clamp01(1.0 - (m - 0.12) / 0.82)
  if p1A <= 0.02 then return end
  local split = (m <= 0.05) and 0.0 or smoothstep((m - 0.05) / 0.85)
  local op = clamp01(jawOpen or 0.0)
  local sepX = -split * 6

  vg.push()
  vg.mulAlpha(p1A)
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  -- 1. Posterior dark bronze cervical spikes (drawn BEFORE neck band so bases sit tucked underneath)
  if split < 0.76 then
    if split > 0.02 then vg.push(); vg.mulAlpha(1.0 - split / 0.76) end
    for i = 1, #P1_NECK_SPIKES do
      drawPhase1NeckSpike(r, P1_NECK_SPIKES[i], hitFlash)
    end
    if split > 0.02 then vg.pop() end
  end

  -- 2. Posterior dark bronze-umber cervical band (strictly convex CW octagon)
  if split < 0.84 then
    if split > 0.02 then vg.push(); vg.translate(sepX, 0) end
    POLY_PTS16[1],  POLY_PTS16[2]  = -26, -r * 0.92
    POLY_PTS16[3],  POLY_PTS16[4]  = -14, -r * 1.04
    POLY_PTS16[5],  POLY_PTS16[6]  =  -1, -r * 1.00
    POLY_PTS16[7],  POLY_PTS16[8]  =   4, -r * 0.42
    POLY_PTS16[9],  POLY_PTS16[10] =   4,  r * 0.42
    POLY_PTS16[11], POLY_PTS16[12] =  -1,  r * 1.00
    POLY_PTS16[13], POLY_PTS16[14] = -14,  r * 1.02
    POLY_PTS16[15], POLY_PTS16[16] = -26,  r * 0.90

    vg.setFillColor(hitFlash and "#ffffff" or P1.neckMid)
    tracePolyN(POLY_PTS16, 16); vg.fill()

    if not hitFlash then
      -- Ventral neck shade pentagon
      POLY_PENT[1], POLY_PENT[2] = -24,  r * 0.14
      POLY_PENT[3], POLY_PENT[4] =   3,  r * 0.16
      POLY_PENT[5], POLY_PENT[6] =  -1,  r * 0.98
      POLY_PENT[7], POLY_PENT[8] = -14,  r * 1.00
      POLY_PENT[9], POLY_PENT[10] = -25, r * 0.88
      vg.setFillColor(P1.neckDark)
      tracePolyN(POLY_PENT, 10); vg.fill()

      -- Contact shadow cast by the overhanging cream collar
      POLY_QUAD[1], POLY_QUAD[2] = -12, -r * 0.94
      POLY_QUAD[3], POLY_QUAD[4] =   2, -r * 0.96
      POLY_QUAD[5], POLY_QUAD[6] =   2,  r * 0.94
      POLY_QUAD[7], POLY_QUAD[8] = -12,  r * 0.92
      vg.setFillColor(P1.ink, 0.36)
      tracePolyN(POLY_QUAD, 8); vg.fill()

      -- Three pale vertical sensory notches (pulse amber-gold with sensoryPulse on windups)
      local sp = clamp01(sensoryPulse or 0)
      for nIdx = 1, 3 do
        local ny = P1_NECK_NOTCHES[nIdx] * r
        local nx = -14.5
        vg.setFillColor(P1.neckNotch, 0.88)
        vg.fillRect(nx - 2.6, ny - 1.7, 5.2, 3.4)
        if sp > 0.02 then
          local beat = sp * (0.65 + 0.35 * sin(fc * 0.34 + nIdx * 1.15))
          vg.setFillColor("#f0a848", 0.58 + 0.42 * beat)
          vg.fillCircle(nx, ny, 2.2 + 1.4 * beat, 8)
          vg.setFillColor("#ffe299", 0.80 + 0.20 * beat)
          vg.fillCircle(nx, ny, 1.1 + 0.7 * beat, 6)
        end
      end
    end

    tracePolyN(POLY_PTS16, 16)
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
    vg.setLineWidth(2.2)
    vg.stroke()
    if split > 0.02 then vg.pop() end
  end

  -- 3. Thick cream-ochre anterior collar overlapping the neck band (strictly convex CW octagon)
  if split < 0.82 then
    if split > 0.02 then vg.push(); vg.translate(split * 4, 0) end
    POLY_PTS16[1],  POLY_PTS16[2]  =  -9, -r * 0.96
    POLY_PTS16[3],  POLY_PTS16[4]  =   2, -r * 1.10
    POLY_PTS16[5],  POLY_PTS16[6]  =  14, -r * 1.02
    POLY_PTS16[7],  POLY_PTS16[8]  =  20, -r * 0.44
    POLY_PTS16[9],  POLY_PTS16[10] =  20,  r * 0.44
    POLY_PTS16[11], POLY_PTS16[12] =  14,  r * 1.02
    POLY_PTS16[13], POLY_PTS16[14] =   2,  r * 1.06
    POLY_PTS16[15], POLY_PTS16[16] =  -9,  r * 0.94

    vg.setFillColor(hitFlash and "#ffffff" or P1.collarMid)
    tracePolyN(POLY_PTS16, 16); vg.fill()

    if not hitFlash then
      -- Upper sunlit band
      POLY_PENT[1], POLY_PENT[2] = -8, -r * 0.94
      POLY_PENT[3], POLY_PENT[4] =  2, -r * 1.07
      POLY_PENT[5], POLY_PENT[6] = 13, -r * 0.99
      POLY_PENT[7], POLY_PENT[8] = 18, -r * 0.34
      POLY_PENT[9], POLY_PENT[10] = -8, -r * 0.34
      vg.setFillColor(P1.collarLit)
      tracePolyN(POLY_PENT, 10); vg.fill()

      -- Lower ventral shade band
      POLY_PENT[1], POLY_PENT[2] = -8,  r * 0.32
      POLY_PENT[3], POLY_PENT[4] = 18,  r * 0.32
      POLY_PENT[5], POLY_PENT[6] = 13,  r * 0.99
      POLY_PENT[7], POLY_PENT[8] =  2,  r * 1.03
      POLY_PENT[9], POLY_PENT[10] = -8,  r * 0.92
      vg.setFillColor(P1.collarShade)
      tracePolyN(POLY_PENT, 10); vg.fill()

      -- Glossy dorsal specular band matching reference highlight
      POLY_QUAD[1], POLY_QUAD[2] = -4, -r * 0.80
      POLY_QUAD[3], POLY_QUAD[4] = 10, -r * 0.84
      POLY_QUAD[5], POLY_QUAD[6] = 12, -r * 0.56
      POLY_QUAD[7], POLY_QUAD[8] = -4, -r * 0.56
      vg.setFillColor(P1.collarSpec, 0.82)
      tracePolyN(POLY_QUAD, 8); vg.fill()
    end

    tracePolyN(POLY_PTS16, 16)
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
    vg.setLineWidth(2.3)
    vg.stroke()
    if split > 0.02 then vg.pop() end
  end

  -- 4. Folded ochre outer oral lip (retracts into drill-cone snout when jawOpen = 0)
  local lipMix = clamp01(op + split * 0.65)
  local mawX = lerp(18, 28, lipMix)
  local rimRx = lerp(14, 24, lipMix)
  local rimRy = lerp(r * 0.56, r * 1.04, lipMix)

  if not hitFlash and lipMix < 0.25 then
    -- Retracted drill-cone snout bridge behind closed tusks
    POLY_TRI[1], POLY_TRI[2] = 12, -r * 0.56
    POLY_TRI[3], POLY_TRI[4] = 12,  r * 0.56
    POLY_TRI[5], POLY_TRI[6] = 38, 0
    vg.setFillColor(P1.oralLipShade)
    tracePolyN(POLY_TRI, 6); vg.fill()
    vg.setStrokeColor(P1.ink); vg.setLineWidth(2.0); vg.stroke()
  end

  if lipMix > 0.08 then
    if hitFlash then
      vg.setFillColor("#ffffff")
      vg.fillEllipse(mawX, 0, rimRx, rimRy, 0, 18)
      vg.setStrokeColor("#ffffff"); vg.setLineWidth(2.4); vg.stroke()
    else
      vg.setFillColor(P1.oralLipMid)
      vg.fillEllipse(mawX, 0, rimRx, rimRy, 0, 18)

      -- Upper lip sunlit crescent & lower lip shade
      vg.setFillColor(P1.oralLipLit, 0.85)
      vg.fillEllipse(mawX - 1.5, -rimRy * 0.42, rimRx * 0.72, rimRy * 0.42, 0, 12)
      vg.setFillColor(P1.oralLipShade, 0.85)
      vg.fillEllipse(mawX - 1.0,  rimRy * 0.44, rimRx * 0.72, rimRy * 0.40, 0, 12)

      -- Outer ink contour around oral lip
      vg.setLineJoin("round")
      vg.setLineCap("round")
      vg.setStrokeColor(P1.ink); vg.setLineWidth(2.4)
      vg.strokeEllipse(mawX, 0, rimRx, rimRy, 0, 18)

      -- Subtle radial lip folds
      vg.setLineJoin("bevel")
      vg.setLineCap("butt")
      vg.setStrokeColor(P1.seam, 0.58)
      vg.setLineWidth(1.2)
      vg.beginPath()
      vg.moveTo(mawX - rimRx * 0.82, -rimRy * 0.36); vg.lineTo(mawX - rimRx * 0.50, -rimRy * 0.24)
      vg.moveTo(mawX - rimRx * 0.82,  rimRy * 0.36); vg.lineTo(mawX - rimRx * 0.50,  rimRy * 0.24)
      vg.moveTo(mawX - rimRx * 0.86, 0);             vg.lineTo(mawX - rimRx * 0.56, 0)
      vg.stroke()
    end
  end

  -- 5. Circular crimson maw with concentric muscular folds & 2 precomputed tooth rings
  if op > 0.08 or split > 0.08 then
    local gMix = clamp01(max(op, split * 0.72))
    local cavX = mawX + 4
    local cavRx = rimRx * (0.58 + 0.14 * gMix)
    local cavRy = rimRy * (0.64 + 0.14 * gMix)

    if hitFlash then
      vg.setFillColor("#ffffff")
      vg.fillEllipse(cavX, 0, cavRx, cavRy, 0, 16)
    else
      -- Fleshy crimson lip border framing the pit
      vg.setFillColor(P1.throatLip)
      vg.fillEllipse(cavX, 0, cavRx + 1.8, cavRy + 1.8, 0, 16)

      vg.setFillGradient(setRad(GRADS.p1Throat, cavX + 2, 0, 2, cavX, 0, max(cavRx, cavRy) + 2))
      vg.fillEllipse(cavX, 0, cavRx, cavRy, 0, 16)
      vg.setFillGradient(nil)

      -- Two concentric muscular folds inside throat
      vg.setStrokeColor(P1.throatDeep, 0.55); vg.setLineWidth(2.0)
      vg.strokeEllipse(cavX, 0, cavRx * 0.82, cavRy * 0.84, 0, 14)
      vg.setStrokeColor(P1.throatLip, 0.42); vg.setLineWidth(1.2)
      vg.strokeEllipse(cavX - 0.5, 0, cavRx * 0.64, cavRy * 0.66, 0, 12)

      -- Deep abyssal gullet core
      vg.setFillColor(P1.throatDeep)
      vg.fillEllipse(cavX - 1.0, 0, cavRx * 0.42, cavRy * 0.46, 0, 12)

      -- Two concentric rings of curved bone teeth pointing inward
      if op > 0.14 then
        drawPhase1ToothRing(TOOTH_RING_1, cavX, cavRx * 0.84, cavRy * 0.86, 0.56, P1.toothLit)
        drawPhase1ToothRing(TOOTH_RING_2, cavX, cavRx * 0.56, cavRy * 0.58, 0.54, P1.toothMid)
      end
    end

    vg.setLineJoin("round")
    vg.setLineCap("round")
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
    vg.setLineWidth(2.1)
    vg.strokeEllipse(cavX, 0, cavRx, cavRy, 0, 16)
    vg.setLineJoin("bevel")
    vg.setLineCap("butt")
  end

  -- 6. Four colossal curved ivory outer tusks (outer pair behind, colossal saber pair in front)
  for idx = 1, #P1_TUSKS do
    drawPhase1Tusk(r, P1_TUSKS[idx], op, split, fc, hitFlash)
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
