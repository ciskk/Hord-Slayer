-- Boss 5: Apófis, o Devorador das Dunas — Head Renderers (Phase 1 & Phase 2)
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
local PI = math.pi
local TAU = PI * 2

local P1 = mats.PALS.p1
local P2 = mats.PALS.p2
local PSTAG = mats.PALS.stagger
local PDEATH = mats.PALS.death
local GRADS = mats.GRADS

local POLY_QUAD  = mats.POLY.QUAD
local POLY_PENT  = mats.POLY.PENT
local POLY_TRI   = mats.POLY.TRI
local POLY_PTS16 = mats.POLY.PTS16

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local getAltPersp = mats.getAltPersp

local P2_MANDIBLE_LOBES = mats.P2_MANDIBLE_LOBES

-- Pre-allocated anatomy tables (zero per-frame allocations)
local DEFAULT_BODY_OPTS = { sensoryPulse = 0, hoodFlare = 1.0 }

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
  { sgn = -1, openX = 24, openY = -0.72, closeX = 18, closeY = -0.46, openAng = -0.18, closeAng =  0.34, len = 25, closeLen = 30, w = 12.5, major = false },
  { sgn =  1, openX = 24, openY =  0.72, closeX = 18, closeY =  0.46, openAng =  0.18, closeAng = -0.34, len = 25, closeLen = 30, w = 12.5, major = false },
  { sgn = -1, openX = 28, openY = -0.56, closeX = 22, closeY = -0.26, openAng = -0.06, closeAng =  0.165, len = 36, closeLen = 44, w = 13.5, major = true  },
  { sgn =  1, openX = 28, openY =  0.56, closeX = 22, closeY =  0.26, openAng =  0.06, closeAng = -0.165, len = 36, closeLen = 44, w = 13.5, major = true  },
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

-- Pre-allocated Phase 2 colossal ivory primary tusks (outer pair behind, saber pair in front)
local P2_TUSKS = {
  { sgn = -1, openX = 24, openY = -0.64, closeX = 18, closeY = -0.38, openAng = -0.18, closeAng =  0.28, len = 21, closeLen = 25, w = 10.5, major = false },
  { sgn =  1, openX = 24, openY =  0.64, closeX = 18, closeY =  0.38, openAng =  0.18, closeAng = -0.28, len = 21, closeLen = 25, w = 10.5, major = false },
  { sgn = -1, openX = 30, openY = -0.46, closeX = 22, closeY = -0.22, openAng = -0.05, closeAng =  0.15, len = 34, closeLen = 42, w = 13.0, major = true  },
  { sgn =  1, openX = 30, openY =  0.46, closeX = 22, closeY =  0.22, openAng =  0.05, closeAng = -0.15, len = 34, closeLen = 42, w = 13.0, major = true  },
}

-- Three overlapping obsidian chevron dorsal collar plates (rear -> front)
local P2_COLLAR_PLATES = {
  { x0 = -25, xMid = -16, xTip = -7, ry = 1.00, bristle = 0.70 },
  { x0 = -16, xMid =  -6, xTip =  3, ry = 1.07, bristle = 1.00 },
  { x0 =  -6, xMid =   4, xTip = 13, ry = 1.03, bristle = 0.85 },
}

-- ============================================================================
-- 1. Phase 1 Head: Blind Circular Fleshy Maw, Collar, Neck Spikes & 4 Tusks
--    (100% convex zero-GC polygons & ellipses; drill-cone rig at jawOpen = 0)
-- ============================================================================
local function drawPhase1NeckSpike(r, sp, hitFlash, rollU)
  local u = (rollU ~= nil) and clamp01(rollU) or 1.0
  local sgn = sp.sgn
  local ln = sp.len
  local lean = sp.lean
  if u < 0.999 then
    local symLen = (sp.baseX > -15) and 22.0 or 17.5
    local symLean = sgn * ((sp.baseX > -15) and 0.38 or 0.61)
    ln = lerp(symLen, ln, u)
    lean = lerp(symLean, lean, u)
  end
  local hw = sp.w * 0.5
  local baseY = sgn * r * 0.80

  vg.push()
  vg.translate(sp.baseX, baseY)
  vg.rotate(lean)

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

local function drawToothRing(ring, cavX, radX, radY, innerScale, fillCol, inkCol, flipSgn)
  local fs = (flipSgn == -1) and -1 or 1
  vg.setFillColor(fillCol)
  for t = 1, #ring do
    local td = ring[t]
    local bx = cavX + td.ca * radX
    local by = td.sa * radY * fs
    local py = td.py * fs
    POLY_TRI[1], POLY_TRI[2] = bx + td.px, by + py
    POLY_TRI[3], POLY_TRI[4] = bx - td.px, by - py
    POLY_TRI[5], POLY_TRI[6] = cavX + td.ca * (radX * innerScale), td.sa * (radY * innerScale) * fs
    tracePolyN(POLY_TRI, 6); vg.fill()
    vg.setStrokeColor(inkCol); vg.setLineWidth(1.05); vg.stroke()
    vg.setFillColor(fillCol)
  end
end

local function drawPhase1Tusk(r, tk, op, split, fc, hitFlash, detail)
  local sgn = tk.sgn
  local openMix = clamp01(op + split * 0.85)
  local baseX = lerp(tk.closeX, tk.openX, openMix) + split * 4
  local baseY = r * lerp(tk.closeY, tk.openY, openMix) + sgn * (split * 12)
  local rotAng = lerp(tk.closeAng, tk.openAng, openMix) + sgn * (split * 0.45)

  vg.push()
  vg.translate(baseX, baseY)
  vg.rotate(rotAng)

  local ln = lerp(tk.closeLen or tk.len, tk.len, openMix)
  local w = lerp(tk.w * 0.86, tk.w, openMix)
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
    if detail then
      vg.setStrokeColor(P1.collarSpec, 0.72)
      vg.setLineWidth(1.1)
      vg.beginPath()
      vg.moveTo(outB_x + 2, outB_y - sgn * 1.4)
      vg.lineTo(outM_x, outM_y - sgn * 1.0)
      vg.lineTo(tipX, tipY)
      vg.stroke()
    end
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

function M.drawPhase1Head(r, jawOpen, m, fc, hitFlash, sensoryPulse, isExposed, detail, headDeath, headAgony, coilTension, rollU, flipSgn)
  local p1A = (m <= 0.12) and 1.0 or clamp01(1.0 - (m - 0.12) / 0.82)
  if p1A <= 0.02 then return end
  if detail == nil then detail = not graphicsQuality.isPerformance() end
  local u = (rollU ~= nil) and clamp01(rollU) or 1.0
  local fs = (flipSgn == -1) and -1 or 1
  local segLip = detail and 18 or 14
  local segCav = detail and 16 or 12
  local segFold = detail and 14 or 10
  local segCore = detail and 12 or 8
  local split = (m <= 0.22) and 0.0 or smoothstep((m - 0.22) / 0.56)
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
      drawPhase1NeckSpike(r, P1_NECK_SPIKES[i], hitFlash, u)
    end
    if split > 0.02 then vg.pop() end
  end

  -- 2. Posterior dark bronze-umber cervical band (strictly convex CW octagon, Y-symmetric at u=0)
  if split < 0.84 then
    if split > 0.02 then vg.push(); vg.translate(sepX, 0) end
    POLY_PTS16[1],  POLY_PTS16[2]  = -26, -r * 0.92
    POLY_PTS16[3],  POLY_PTS16[4]  = -14, -r * 1.04
    POLY_PTS16[5],  POLY_PTS16[6]  =  -1, -r * 1.00
    POLY_PTS16[7],  POLY_PTS16[8]  =   4, -r * 0.42
    POLY_PTS16[9],  POLY_PTS16[10] =   4,  r * 0.42
    POLY_PTS16[11], POLY_PTS16[12] =  -1,  r * 1.00
    POLY_PTS16[13], POLY_PTS16[14] = -14,  r * lerp(1.04, 1.02, u)
    POLY_PTS16[15], POLY_PTS16[16] = -26,  r * lerp(0.92, 0.90, u)

    vg.setFillColor(hitFlash and "#ffffff" or P1.neckMid)
    tracePolyN(POLY_PTS16, 16); vg.fill()

    if not hitFlash then
      -- Ventral neck shade pentagon (fades smoothly to 0 at u=0)
      if u > 0.02 then
        POLY_PENT[1], POLY_PENT[2] = -24,  r * 0.14
        POLY_PENT[3], POLY_PENT[4] =   3,  r * 0.16
        POLY_PENT[5], POLY_PENT[6] =  -1,  r * 0.98
        POLY_PENT[7], POLY_PENT[8] = -14,  r * lerp(1.02, 1.00, u)
        POLY_PENT[9], POLY_PENT[10] = -25, r * lerp(0.90, 0.88, u)
        vg.setFillColor(P1.neckDark, u)
        tracePolyN(POLY_PENT, 10); vg.fill()
      end

      -- Contact shadow cast by the overhanging cream collar
      POLY_QUAD[1], POLY_QUAD[2] = -12, -r * 0.94
      POLY_QUAD[3], POLY_QUAD[4] =   2, -r * 0.96
      POLY_QUAD[5], POLY_QUAD[6] =   2,  r * 0.94
      POLY_QUAD[7], POLY_QUAD[8] = -12,  r * 0.92
      vg.setFillColor(P1.ink, 0.36)
      tracePolyN(POLY_QUAD, 8); vg.fill()

      -- Three pale vertical sensory notches (pulse amber-gold on windups, neon emerald during Ecdise)
      local sp = clamp01(sensoryPulse or 0)
      local ct = clamp01(coilTension or 0)
      local ecGlow = (m > 0.02 and m < 0.78) and ((m < 0.30) and smoothstep((m - 0.02) / 0.28) or clamp01(1.0 - (m - 0.30) / 0.48)) or 0
      for nIdx = 1, 3 do
        local ny = P1_NECK_NOTCHES[nIdx] * r
        local nx = -14.5
        vg.setFillColor(P1.neckNotch, 0.88)
        vg.fillRect(nx - 2.6, ny - 1.7, 5.2, 3.4)
        if ecGlow > 0.02 then
          local eBeat = ecGlow * (0.72 + 0.28 * sin(fc * 0.30 + nIdx * 1.15))
          vg.setFillColor(P2.emeraldBright, 0.65 + 0.35 * eBeat)
          vg.fillCircle(nx, ny, 2.4 + 1.8 * eBeat, 8)
          vg.setFillColor(P2.emeraldCore, 0.85 + 0.15 * eBeat)
          vg.fillCircle(nx, ny, 1.2 + 0.8 * eBeat, 6)
        elseif sp > 0.02 or ct > 0.05 then
          local rate = (ct > 0.05) and 0.48 or 0.34
          local beat = max(sp, ct) * (0.65 + 0.35 * sin(fc * rate + nIdx * 1.15))
          vg.setFillColor("#f0a848", min(1.0, 0.58 + 0.42 * beat))
          vg.fillCircle(nx, ny, 2.2 + 1.4 * beat + 0.8 * ct, 8)
          vg.setFillColor((ct > 0.05) and "#fff2be" or "#ffe299", min(1.0, 0.80 + 0.20 * beat))
          vg.fillCircle(nx, ny, 1.1 + 0.7 * beat + 0.4 * ct, 6)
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
    POLY_PTS16[13], POLY_PTS16[14] =   2,  r * lerp(1.10, 1.06, u)
    POLY_PTS16[15], POLY_PTS16[16] =  -9,  r * lerp(0.96, 0.94, u)

    vg.setFillColor(hitFlash and "#ffffff" or P1.collarMid)
    tracePolyN(POLY_PTS16, 16); vg.fill()

    if not hitFlash then
      -- Upper sunlit band (centered at u=0)
      POLY_PENT[1], POLY_PENT[2] = -8, r * lerp(-0.46, -0.94, u)
      POLY_PENT[3], POLY_PENT[4] =  2, r * lerp(-0.48, -1.07, u)
      POLY_PENT[5], POLY_PENT[6] = 13, r * lerp(-0.46, -0.99, u)
      POLY_PENT[7], POLY_PENT[8] = 18, r * lerp( 0.47, -0.34, u)
      POLY_PENT[9], POLY_PENT[10] = -8, r * lerp( 0.47, -0.34, u)
      vg.setFillColor(P1.collarLit)
      tracePolyN(POLY_PENT, 10); vg.fill()

      -- Lower ventral shade band (fades cleanly to symmetric bands at u=0)
      if u > 0.02 then
        POLY_PENT[1], POLY_PENT[2] = -8,  r * 0.32
        POLY_PENT[3], POLY_PENT[4] = 18,  r * 0.32
        POLY_PENT[5], POLY_PENT[6] = 13,  r * 0.99
        POLY_PENT[7], POLY_PENT[8] =  2,  r * lerp(1.07, 1.03, u)
        POLY_PENT[9], POLY_PENT[10] = -8,  r * lerp(0.94, 0.92, u)
        vg.setFillColor(P1.collarShade, u)
        tracePolyN(POLY_PENT, 10); vg.fill()
      end

      if u < 0.98 then
        local symShadeA = (1.0 - u) * 0.55
        POLY_PENT[1], POLY_PENT[2] = -8, -r * 0.94
        POLY_PENT[3], POLY_PENT[4] =  2, -r * 1.07
        POLY_PENT[5], POLY_PENT[6] = 13, -r * 0.99
        POLY_PENT[7], POLY_PENT[8] = 18, -r * 0.56
        POLY_PENT[9], POLY_PENT[10] = -8, -r * 0.56
        vg.setFillColor(P1.collarShade, symShadeA)
        tracePolyN(POLY_PENT, 10); vg.fill()

        POLY_PENT[1], POLY_PENT[2] = -8,  r * 0.56
        POLY_PENT[3], POLY_PENT[4] = 18,  r * 0.56
        POLY_PENT[5], POLY_PENT[6] = 13,  r * 0.99
        POLY_PENT[7], POLY_PENT[8] =  2,  r * 1.07
        POLY_PENT[9], POLY_PENT[10] = -8,  r * 0.94
        vg.setFillColor(P1.collarShade, symShadeA)
        tracePolyN(POLY_PENT, 10); vg.fill()
      end

      -- Glossy dorsal specular band (centered smoothly at u=0)
      POLY_QUAD[1], POLY_QUAD[2] = -4, r * lerp(-0.24, -0.80, u)
      POLY_QUAD[3], POLY_QUAD[4] = 10, r * lerp(-0.24, -0.84, u)
      POLY_QUAD[5], POLY_QUAD[6] = 12, r * lerp( 0.24, -0.56, u)
      POLY_QUAD[7], POLY_QUAD[8] = -4, r * lerp( 0.24, -0.56, u)
      vg.setFillColor(P1.collarSpec, 0.82)
      tracePolyN(POLY_QUAD, 8); vg.fill()

      if isExposed and u > 0.05 then
        vg.beginPath()
        -- Upper dorsal bevel fracture
        vg.moveTo(2, -r * 1.04); vg.lineTo(6, -r * 0.62); vg.lineTo(14, -r * 0.36)
        vg.moveTo(6, -r * 0.62); vg.lineTo(-4, -r * 0.42)
        -- Lower anterior bevel fracture
        vg.moveTo(15, r * 0.56); vg.lineTo(6, r * 0.24); vg.lineTo(-6, r * 0.38)
        vg.setStrokeColor(PSTAG.ink, 0.92 * u);       vg.setLineWidth(3.0);  vg.stroke()
        vg.setStrokeColor(PSTAG.crack, 0.98 * u);     vg.setLineWidth(1.6);  vg.stroke()
        vg.setStrokeColor(PSTAG.crackCore, 0.94 * u); vg.setLineWidth(0.8);  vg.stroke()
      end

      local hd = headDeath or 0
      local ha = headAgony or 0
      if hd > 0.02 then
        vg.setFillColor(PDEATH.ashFill, hd * 0.44)
        tracePolyN(POLY_PTS16, 16); vg.fill()
        vg.beginPath()
        vg.moveTo(-2, -r * 1.00); vg.lineTo(4, -r * 0.44); vg.lineTo(12, -r * 0.14)
        vg.moveTo(4, -r * 0.44); vg.lineTo(-4, -r * 0.12)
        vg.setStrokeColor(PDEATH.charInk, min(0.95, 0.45 + hd * 0.50)); vg.setLineWidth(2.6); vg.stroke()
        vg.setStrokeColor(PDEATH.boneWash, hd * 0.86); vg.setLineWidth(1.15); vg.stroke()
      end
      if ha > 0.02 then
        vg.beginPath()
        vg.moveTo(0, -r * 1.02); vg.lineTo(6, -r * 0.54); vg.lineTo(13, -r * 0.24)
        vg.moveTo(14, r * 0.52); vg.lineTo(6, r * 0.18); vg.lineTo(-4, r * 0.34)
        vg.setStrokeColor(PSTAG.crack, ha * 0.92); vg.setLineWidth(2.1); vg.stroke()
        vg.setStrokeColor(PSTAG.crackCore, ha * 0.94); vg.setLineWidth(0.85); vg.stroke()
      end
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

  if lipMix < 0.35 then
    -- Elongated armored drill-cone snout bridge behind closed tusks (strictly convex CW pentagon)
    vg.push()
    if lipMix > 0.08 then vg.mulAlpha(1.0 - (lipMix - 0.08) / 0.27) end
    POLY_PENT[1], POLY_PENT[2] = 13, -r * 0.62
    POLY_PENT[3], POLY_PENT[4] = 27, -r * 0.44
    POLY_PENT[5], POLY_PENT[6] = 46,  0
    POLY_PENT[7], POLY_PENT[8] = 27,  r * 0.44
    POLY_PENT[9], POLY_PENT[10] = 13, r * 0.62
    vg.setFillColor(hitFlash and "#ffffff" or P1.oralLipMid)
    tracePolyN(POLY_PENT, 10); vg.fill()
    if not hitFlash then
      if u > 0.02 then
        POLY_QUAD[1], POLY_QUAD[2] = 13, -r * 0.62
        POLY_QUAD[3], POLY_QUAD[4] = 27, -r * 0.44
        POLY_QUAD[5], POLY_QUAD[6] = 46,  0
        POLY_QUAD[7], POLY_QUAD[8] = 13, -r * 0.06
        vg.setFillColor(P1.oralLipLit, u)
        tracePolyN(POLY_QUAD, 8); vg.fill()

        POLY_QUAD[1], POLY_QUAD[2] = 13,  r * 0.08
        POLY_QUAD[3], POLY_QUAD[4] = 46,  0
        POLY_QUAD[5], POLY_QUAD[6] = 27,  r * 0.44
        POLY_QUAD[7], POLY_QUAD[8] = 13,  r * 0.62
        vg.setFillColor(P1.oralLipShade, u)
        tracePolyN(POLY_QUAD, 8); vg.fill()

        if detail then
          vg.setStrokeColor(P1.collarSpec, 0.78 * u)
          vg.setLineWidth(1.15)
          vg.beginPath()
          vg.moveTo(15, -r * 0.50)
          vg.lineTo(27, -r * 0.34)
          vg.lineTo(43, -1.2)
          vg.stroke()
        end
      end
    end
    tracePolyN(POLY_PENT, 10)
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink); vg.setLineWidth(2.0); vg.stroke()
    vg.pop()
  end

  if lipMix > 0.08 then
    if hitFlash then
      vg.setFillColor("#ffffff")
      vg.fillEllipse(mawX, 0, rimRx, rimRy, 0, segLip)
      vg.setLineJoin("round")
      vg.setLineCap("round")
      vg.setStrokeColor("#ffffff"); vg.setLineWidth(2.4)
      vg.strokeEllipse(mawX, 0, rimRx, rimRy, 0, segLip)
      vg.setLineJoin("bevel")
      vg.setLineCap("butt")
    else
      vg.setFillColor(P1.oralLipMid)
      vg.fillEllipse(mawX, 0, rimRx, rimRy, 0, segLip)

      -- Upper lip sunlit crescent & lower lip shade (fade smoothly to symmetric base at u=0)
      if u > 0.02 then
        vg.setFillColor(P1.oralLipLit, 0.85 * u)
        vg.fillEllipse(mawX - 1.5, -rimRy * 0.42, rimRx * 0.72, rimRy * 0.42, 0, segCore)
        vg.setFillColor(P1.oralLipShade, 0.85 * u)
        vg.fillEllipse(mawX - 1.0,  rimRy * 0.44, rimRx * 0.72, rimRy * 0.40, 0, segCore)
      end

      -- Outer ink contour around oral lip
      vg.setLineJoin("round")
      vg.setLineCap("round")
      vg.setStrokeColor(P1.ink); vg.setLineWidth(2.4)
      vg.strokeEllipse(mawX, 0, rimRx, rimRy, 0, segLip)

      -- Subtle radial lip folds
      vg.setLineJoin("bevel")
      vg.setLineCap("butt")
      if detail then
        vg.setStrokeColor(P1.seam, 0.58)
        vg.setLineWidth(1.2)
        vg.beginPath()
        vg.moveTo(mawX - rimRx * 0.82, -rimRy * 0.36); vg.lineTo(mawX - rimRx * 0.50, -rimRy * 0.24)
        vg.moveTo(mawX - rimRx * 0.82,  rimRy * 0.36); vg.lineTo(mawX - rimRx * 0.50,  rimRy * 0.24)
        vg.moveTo(mawX - rimRx * 0.86, 0);             vg.lineTo(mawX - rimRx * 0.56, 0)
        vg.stroke()
      end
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
      vg.fillEllipse(cavX, 0, cavRx, cavRy, 0, segCav)
    else
      -- Fleshy crimson lip border framing the pit
      vg.setFillColor(P1.throatLip)
      vg.fillEllipse(cavX, 0, cavRx + 1.8, cavRy + 1.8, 0, segCav)

      vg.setFillGradient(setRad(GRADS.p1Throat, cavX + 2, 0, 2, cavX, 0, max(cavRx, cavRy) + 2))
      vg.fillEllipse(cavX, 0, cavRx, cavRy, 0, segCav)
      vg.setFillGradient(nil)

      -- Two concentric muscular folds inside throat (outer always, inner on detail)
      vg.setStrokeColor(P1.throatDeep, 0.55); vg.setLineWidth(2.0)
      vg.strokeEllipse(cavX, 0, cavRx * 0.82, cavRy * 0.84, 0, segFold)
      if detail then
        vg.setStrokeColor(P1.throatLip, 0.42); vg.setLineWidth(1.2)
        vg.strokeEllipse(cavX - 0.5, 0, cavRx * 0.64, cavRy * 0.66, 0, segCore)
      end

      -- Deep abyssal gullet core
      vg.setFillColor(P1.throatDeep)
      vg.fillEllipse(cavX - 1.0, 0, cavRx * 0.42, cavRy * 0.46, 0, segCore)

      local hd = headDeath or 0
      local ha = headAgony or 0
      if ha > 0.02 and op > 0.14 then
        vg.setFillColor(PSTAG.crack, ha * 0.48)
        vg.fillEllipse(cavX - 0.5, 0, cavRx * 0.54, cavRy * 0.56, 0, segCore)
        vg.setFillColor(PSTAG.crackCore, ha * 0.56)
        vg.fillEllipse(cavX - 0.5, 0, cavRx * 0.26, cavRy * 0.28, 0, segCore)
      end
      if hd > 0.02 then
        vg.setFillColor(PDEATH.charInk, hd * 0.55)
        vg.fillEllipse(cavX, 0, cavRx, cavRy, 0, segCav)
      end

      -- Two concentric rings of curved bone teeth pointing inward (unflipped vertically)
      if op > 0.14 then
        drawToothRing(TOOTH_RING_1, cavX, cavRx * 0.84, cavRy * 0.86, 0.56, P1.toothLit, P1.ink, fs)
        drawToothRing(TOOTH_RING_2, cavX, cavRx * 0.56, cavRy * 0.58, 0.54, P1.toothMid, P1.ink, fs)
      end
    end

    vg.setLineJoin("round")
    vg.setLineCap("round")
    vg.setStrokeColor(hitFlash and "#ffffff" or P1.ink)
    vg.setLineWidth(2.1)
    vg.strokeEllipse(cavX, 0, cavRx, cavRy, 0, segCav)
    vg.setLineJoin("bevel")
    vg.setLineCap("butt")
  end

  -- 6. Four colossal curved ivory outer tusks (outer pair behind, colossal saber pair in front)
  for idx = 1, #P1_TUSKS do
    drawPhase1Tusk(r, P1_TUSKS[idx], op, split, fc, hitFlash, detail)
  end

  vg.pop()
end

-- ============================================================================
-- 2. Phase 2 Blind Head: 4 Fleshy Mandibular Lobes, Chevron Collar & Circular Maw
--    (100% convex zero-GC sub-polygons; drill-cone rig at jawOpen = 0)
-- ============================================================================
local function drawPhase2MandibleLobe(lb, op, flare, hitFlash, detail, emerge)
  local sgn = lb.side
  local em = emerge or 1.0
  local emScale = lerp(0.56, 1.0, em)
  local bx = lerp(lb.closeX, lb.openX, op)
  local by = lerp(lb.closeY, lb.openY, op) + sgn * (flare * 4.5)
  local rot = lerp(lb.closeAng, lb.openAng, op) + lb.flareAng * flare
  local closeRetract = lerp(0.76, 1.0, op)
  local ln = lb.armLen * emScale * closeRetract
  local hw = lb.w * 0.5

  vg.push()
  vg.translate(bx, by)
  vg.rotate(rot)

  -- Fleshy plum-purple mandibular arm (strictly convex trapezoid)
  POLY_QUAD[1], POLY_QUAD[2] = -4.0, -hw
  POLY_QUAD[3], POLY_QUAD[4] =   ln, -hw * 0.58
  POLY_QUAD[5], POLY_QUAD[6] =   ln,  hw * 0.58
  POLY_QUAD[7], POLY_QUAD[8] = -4.0,  hw
  vg.setFillColor(hitFlash and "#ffffff" or P2.lobeMid)
  tracePolyN(POLY_QUAD, 8); vg.fill()

  if not hitFlash then
    -- Outer sunlit band
    POLY_QUAD[1], POLY_QUAD[2] = -4.0, sgn * hw * 0.10
    POLY_QUAD[3], POLY_QUAD[4] =   ln, sgn * hw * 0.05
    POLY_QUAD[5], POLY_QUAD[6] =   ln, sgn * hw * 0.58
    POLY_QUAD[7], POLY_QUAD[8] = -4.0, sgn * hw
    vg.setFillColor(P2.lobeLit)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- Inner shade band
    POLY_QUAD[1], POLY_QUAD[2] = -4.0, -sgn * hw * 0.22
    POLY_QUAD[3], POLY_QUAD[4] =   ln, -sgn * hw * 0.16
    POLY_QUAD[5], POLY_QUAD[6] =   ln, -sgn * hw * 0.58
    POLY_QUAD[7], POLY_QUAD[8] = -4.0, -sgn * hw
    vg.setFillColor(P2.lobeShade, 0.78)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    if detail then
      vg.setStrokeColor(P2.lobeVein, 0.90)
      vg.setLineWidth(1.15)
      vg.beginPath()
      vg.moveTo(-1.0, sgn * hw * 0.42)
      vg.lineTo(ln * 0.78, sgn * hw * 0.26)
      vg.stroke()
    end
  end

  POLY_QUAD[1], POLY_QUAD[2] = -4.0, -hw
  POLY_QUAD[3], POLY_QUAD[4] =   ln, -hw * 0.58
  POLY_QUAD[5], POLY_QUAD[6] =   ln,  hw * 0.58
  POLY_QUAD[7], POLY_QUAD[8] = -4.0,  hw
  vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
  vg.setLineWidth(1.85)
  tracePolyN(POLY_QUAD, 8); vg.stroke()

  -- Knobby outward joint spur
  local sx = ln * lb.spurX
  POLY_TRI[1], POLY_TRI[2] = sx - 3.8, sgn * hw * 0.66
  POLY_TRI[3], POLY_TRI[4] = sx + 3.2, sgn * hw * 0.58
  POLY_TRI[5], POLY_TRI[6] = sx - 1.2, sgn * (hw * 0.80 + 6.8 * lerp(0.42, 1.0, op))
  vg.setFillColor(hitFlash and "#ffffff" or P2.lobeLit)
  tracePolyN(POLY_TRI, 6); vg.fill()
  vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
  vg.setLineWidth(1.45)
  tracePolyN(POLY_TRI, 6); vg.stroke()

  -- Curved ivory claw bent inward at the joint (2 strictly convex parts: base quad + tip triangle)
  vg.translate(ln - 2.0, 0)
  vg.rotate((lb.clawBend or (-sgn * 0.54)) * lerp(0.30, 1.0, op))
  local cl = lb.clawLen * emScale * lerp(0.74, 1.0, op)
  local cw = hw * 0.68
  local hook = -sgn * cl * 0.34
  local mX = cl * 0.48
  local mTopY = -cw * 0.56 + hook * 0.42
  local mBotY =  cw * 0.56 + hook * 0.42

  vg.setFillColor(hitFlash and "#ffffff" or P2.boneLit)
  POLY_QUAD[1], POLY_QUAD[2] = -2.0, -cw
  POLY_QUAD[3], POLY_QUAD[4] =   mX,  mTopY
  POLY_QUAD[5], POLY_QUAD[6] =   mX,  mBotY
  POLY_QUAD[7], POLY_QUAD[8] = -2.0,  cw
  tracePolyN(POLY_QUAD, 8); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = mX, mTopY
  POLY_TRI[3], POLY_TRI[4] = cl, hook
  POLY_TRI[5], POLY_TRI[6] = mX, mBotY
  tracePolyN(POLY_TRI, 6); vg.fill()

  if not hitFlash then
    local midInY = -sgn * cw * 0.56 + hook * 0.42
    vg.setFillColor(P2.boneMid)
    POLY_TRI[1], POLY_TRI[2] = -2.0, -sgn * cw
    POLY_TRI[3], POLY_TRI[4] =   mX,  midInY
    POLY_TRI[5], POLY_TRI[6] =   mX,  hook * 0.42
    tracePolyN(POLY_TRI, 6); vg.fill()

    vg.setFillColor(P2.boneMid, 0.85)
    POLY_TRI[1], POLY_TRI[2] = mX, midInY
    POLY_TRI[3], POLY_TRI[4] = cl, hook
    POLY_TRI[5], POLY_TRI[6] = mX, hook * 0.42
    tracePolyN(POLY_TRI, 6); vg.fill()
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
  vg.setLineWidth(1.75)
  vg.beginPath()
  vg.moveTo(-2.0, -cw)
  vg.lineTo(mX, mTopY)
  vg.lineTo(cl, hook)
  vg.lineTo(mX, mBotY)
  vg.lineTo(-2.0, cw)
  vg.closePath()
  vg.stroke()

  vg.pop()
end

local function drawPhase2ChevronCollar(r, flare, sensoryPulse, fc, hitFlash, isExposed, detail, headDeath, headAgony, coilTension, rollU)
  local u = (rollU ~= nil) and clamp01(rollU) or 1.0
  -- Cylindrical obsidian-plum neck base (strictly convex CW octagon, Y-symmetric at u=0)
  POLY_PTS16[1],  POLY_PTS16[2]  = -26, -r * 0.92
  POLY_PTS16[3],  POLY_PTS16[4]  = -10, -r * 1.04
  POLY_PTS16[5],  POLY_PTS16[6]  =  12, -r * 0.98
  POLY_PTS16[7],  POLY_PTS16[8]  =  18, -r * 0.42
  POLY_PTS16[9],  POLY_PTS16[10] =  18,  r * 0.42
  POLY_PTS16[11], POLY_PTS16[12] =  12,  r * 0.98
  POLY_PTS16[13], POLY_PTS16[14] = -10,  r * lerp(1.04, 1.02, u)
  POLY_PTS16[15], POLY_PTS16[16] = -26,  r * lerp(0.92, 0.90, u)

  vg.setFillColor(hitFlash and "#ffffff" or P2.bodyBase)
  tracePolyN(POLY_PTS16, 16); vg.fill()

  if not hitFlash then
    if u > 0.02 then
      POLY_PENT[1], POLY_PENT[2] = -25,  r * 0.18
      POLY_PENT[3], POLY_PENT[4] =  17,  r * 0.18
      POLY_PENT[5], POLY_PENT[6] =  12,  r * 0.96
      POLY_PENT[7], POLY_PENT[8] = -10,  r * 1.00
      POLY_PENT[9], POLY_PENT[10] = -25, r * 0.88
      vg.setFillColor(P2.bellyDark, u)
      tracePolyN(POLY_PENT, 10); vg.fill()
    end

    vg.setStrokeColor(P2.trimMid, 0.92)
    vg.setLineWidth(2.0)
    vg.beginPath()
    vg.moveTo(-24, -r * 0.76)
    vg.lineTo(-24,  r * lerp(0.76, 0.12, u))
    vg.stroke()

    if (headDeath or 0) > 0.02 then
      vg.setFillColor(PDEATH.ashFill, (headDeath or 0) * 0.44)
      tracePolyN(POLY_PTS16, 16); vg.fill()
    end
  end

  tracePolyN(POLY_PTS16, 16)
  vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
  vg.setLineWidth(2.2)
  vg.stroke()

  -- Three overlapping obsidian chevron dorsal collar plates (reactive to hoodFlare / sensoryPulse / coilTension)
  local sp = clamp01(sensoryPulse or 0)
  local ct = clamp01(coilTension or 0)
  local pulseActive = (not hitFlash) and (flare > 0.04 or sp > 0.04 or ct > 0.05)
  local slitA = pulseActive and clamp01((0.28 + flare * 0.65 + sp * 0.45) * (0.80 + 0.20 * sin(fc * (0.24 + 0.14 * ct))) + ct * 0.42) or 0

  for i = 1, #P2_COLLAR_PLATES do
    local cp = P2_COLLAR_PLATES[i]
    local br = flare * 5.2 * cp.bristle

    if pulseActive then
      vg.setStrokeColor(P2.emeraldBright, slitA)
      vg.setLineWidth(2.0 + 1.1 * ct)
      vg.beginPath()
      vg.moveTo(cp.x0 + 1.0, -r * cp.ry * 0.82 - br * 0.7)
      vg.lineTo(cp.x0 + 1.0,  r * lerp(cp.ry * 0.82 + br * 0.7 / r, 0.10, u))
      vg.stroke()
      if ct > 0.05 then
        vg.setStrokeColor("#8ef89f", slitA * ct * 0.78)
        vg.setLineWidth(0.85)
        vg.stroke()
      end
    end

    POLY_PENT[1], POLY_PENT[2] = cp.x0,                        -r * (cp.ry * 0.92) - br
    POLY_PENT[3], POLY_PENT[4] = cp.xMid,                      -r * (cp.ry * 0.86) - br
    POLY_PENT[5], POLY_PENT[6] = cp.xTip + 6,                  lerp(0, -r * 0.30 - br * 0.25, u)
    POLY_PENT[7], POLY_PENT[8] = lerp(cp.xMid, cp.xMid + 2, u), lerp(r * (cp.ry * 0.86) + br, r * 0.26, u)
    POLY_PENT[9], POLY_PENT[10] = lerp(cp.x0, cp.x0 - 2, u),    lerp(r * (cp.ry * 0.92) + br, r * 0.20, u)
    vg.setFillColor(hitFlash and "#ffffff" or P2.bodyBase)
    tracePolyN(POLY_PENT, 10); vg.fill()

    if not hitFlash then
      if u > 0.02 then
        POLY_QUAD[1], POLY_QUAD[2] = cp.x0,       -r * (cp.ry * 0.92) - br
        POLY_QUAD[3], POLY_QUAD[4] = cp.xMid,     -r * (cp.ry * 0.86) - br
        POLY_QUAD[5], POLY_QUAD[6] = cp.xTip + 6, -r * 0.30 - br * 0.25
        POLY_QUAD[7], POLY_QUAD[8] = cp.x0 - 1,   -r * 0.30 - br * 0.25
        vg.setFillColor(P2.bodyLit, u)
        tracePolyN(POLY_QUAD, 8); vg.fill()
      end

      if detail and u > 0.02 then
        vg.setStrokeColor(P2.bodyRidge, 0.92 * u)
        vg.setLineWidth(1.35)
        vg.beginPath()
        vg.moveTo(cp.x0 + 1.0,   -r * (cp.ry * 0.86) - br * 0.92)
        vg.lineTo(cp.xMid,       -r * (cp.ry * 0.82) - br * 0.92)
        vg.lineTo(cp.xTip + 4.5, -r * 0.32 - br * 0.22)
        vg.stroke()
      end

      if isExposed and u > 0.05 and (i == 2 or i == 3) then
        vg.beginPath()
        if i == 2 then
          vg.moveTo(cp.x0 + 1.5, -r * (cp.ry * 0.90) - br)
          vg.lineTo(cp.xMid + 1.5, -r * 0.36 - br * 0.30)
          vg.lineTo(cp.xTip + 3.5, -r * 0.16)
          vg.moveTo(cp.xMid + 1.5, -r * 0.36 - br * 0.30)
          vg.lineTo(cp.x0 + 3.0, r * 0.06)
        else
          vg.moveTo(cp.xMid, -r * (cp.ry * 0.84) - br)
          vg.lineTo(cp.xTip + 2.0, -r * 0.44 - br * 0.25)
          vg.lineTo(cp.xMid + 3.5, r * 0.08)
        end
        vg.setStrokeColor(PSTAG.ink, 0.92 * u);       vg.setLineWidth(3.2);  vg.stroke()
        vg.setStrokeColor(PSTAG.crack, 0.98 * u);     vg.setLineWidth(1.75); vg.stroke()
        vg.setStrokeColor(PSTAG.crackCore, 0.94 * u); vg.setLineWidth(0.85); vg.stroke()
      end

      local hd = headDeath or 0
      local ha = headAgony or 0
      if hd > 0.02 then
        vg.setFillColor(PDEATH.ashFill, hd * 0.44)
        tracePolyN(POLY_PENT, 10); vg.fill()
        if i == 2 or i == 3 then
          vg.beginPath()
          if i == 2 then
            vg.moveTo(cp.x0 + 1.5, -r * (cp.ry * 0.90) - br)
            vg.lineTo(cp.xMid + 1.5, -r * 0.36 - br * 0.30)
            vg.lineTo(cp.xTip + 3.5, -r * 0.16)
          else
            vg.moveTo(cp.xMid, -r * (cp.ry * 0.84) - br)
            vg.lineTo(cp.xTip + 2.0, -r * 0.44 - br * 0.25)
            vg.lineTo(cp.xMid + 3.5, r * 0.08)
          end
          vg.setStrokeColor(PDEATH.charInk, min(0.95, 0.45 + hd * 0.50)); vg.setLineWidth(2.6); vg.stroke()
          vg.setStrokeColor(PDEATH.boneWash, hd * 0.86); vg.setLineWidth(1.15); vg.stroke()
        end
      end
      if ha > 0.02 and (i == 2 or i == 3) then
        vg.beginPath()
        if i == 2 then
          vg.moveTo(cp.x0 + 1.5, -r * (cp.ry * 0.88) - br)
          vg.lineTo(cp.xMid + 1.5, -r * 0.34 - br * 0.30)
          vg.lineTo(cp.xTip + 3.0, -r * 0.14)
        else
          vg.moveTo(cp.xMid, -r * (cp.ry * 0.82) - br)
          vg.lineTo(cp.xTip + 2.0, -r * 0.42 - br * 0.25)
          vg.lineTo(cp.xMid + 3.2, r * 0.06)
        end
        vg.setStrokeColor(P2.emeraldBright, ha * 0.92); vg.setLineWidth(2.2); vg.stroke()
        vg.setStrokeColor(P2.emeraldCore, ha * 0.94); vg.setLineWidth(0.85); vg.stroke()
      end
    end

    tracePolyN(POLY_PENT, 10)
    vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
    vg.setLineWidth(2.0)
    vg.stroke()
  end
end

local function drawPhase2Tusk(r, tk, op, fc, hitFlash)
  local sgn = tk.sgn
  local baseX = lerp(tk.closeX, tk.openX, op)
  local baseY = r * lerp(tk.closeY, tk.openY, op)
  local rotAng = lerp(tk.closeAng, tk.openAng, op)
  local ln = lerp(tk.closeLen or tk.len, tk.len, op)
  local w = lerp(tk.w * 0.86, tk.w, op)
  local outB_x, outB_y = -3,  sgn * w * 0.52
  local inB_x,  inB_y  = -3, -sgn * w * 0.46
  local outM_x, outM_y = ln * 0.54,  sgn * w * 0.30
  local inM_x,  inM_y  = ln * 0.50, -sgn * w * 0.26
  local tipX,   tipY   = ln, -sgn * w * lerp(tk.major and 0.14 or 0.12, tk.major and 0.46 or 0.36, op)

  vg.push()
  vg.translate(baseX, baseY)
  vg.rotate(rotAng)

  if not hitFlash and op > 0.20 then
    vg.setFillColor(P2.throatFold, min(0.88, op * 0.92))
    vg.fillEllipse(-1.5, 0, 5.2, w * 0.62, 0, 8)
  end

  vg.setFillColor(hitFlash and "#ffffff" or P2.boneLit)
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
    vg.setFillColor(P2.boneMid, 0.86)
    POLY_TRI[1], POLY_TRI[2] = inB_x, inB_y
    POLY_TRI[3], POLY_TRI[4] = inM_x, inM_y
    POLY_TRI[5], POLY_TRI[6] = ln * 0.30, sgn * w * 0.08
    tracePolyN(POLY_TRI, 6); vg.fill()

    vg.setFillColor(P2.boneShade, 0.62)
    POLY_TRI[1], POLY_TRI[2] = inB_x, inB_y
    POLY_TRI[3], POLY_TRI[4] = inM_x, inM_y
    POLY_TRI[5], POLY_TRI[6] = tipX, tipY
    tracePolyN(POLY_TRI, 6); vg.fill()
  end

  vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
  vg.setLineWidth(1.95)
  vg.beginPath()
  vg.moveTo(outB_x, outB_y)
  vg.lineTo(outM_x, outM_y)
  vg.lineTo(tipX, tipY)
  vg.lineTo(inM_x, inM_y)
  vg.lineTo(inB_x, inB_y)
  vg.closePath()
  vg.stroke()

  -- Subtle pulsing emerald venom droplet near tip of primary saber tusks
  if tk.major and not hitFlash and op > 0.25 then
    local pulse = 0.72 + 0.28 * sin(fc * 0.20)
    vg.setFillColor(P2.emeraldBright, 0.90)
    vg.fillCircle(ln * 0.84, sgn * 1.4, 2.0 * pulse, 6)
    vg.setFillColor(P2.emeraldCore, 0.95)
    vg.fillCircle(ln * 0.82, sgn * 1.1, 0.9, 5)
  end

  vg.pop()
end

function M.drawPhase2Head(r, jawOpen, m, fc, hitFlash, hoodFlare, sensoryPulse, isExposed, detail, headDeath, headAgony, coilTension, rollU, flipSgn)
  if m <= 0.12 then return end
  if detail == nil then detail = not graphicsQuality.isPerformance() end
  local u = (rollU ~= nil) and clamp01(rollU) or 1.0
  local fs = (flipSgn == -1) and -1 or 1
  local segLip = detail and 18 or 14
  local segCav = detail and 16 or 12
  local segFold = detail and 14 or 10
  local segCore = detail and 12 or 8
  local f2A = smoothstep((m - 0.12) / 0.78)
  local op = clamp01(jawOpen or 0.60)
  local emerge = (m >= 0.75) and 1.0 or smoothstep((m - 0.25) / 0.50)
  local settlePulse = (m > 0.75 and m < 0.995) and sin(((m - 0.75) / 0.245) * PI) or 0
  local flare = clamp01(((hoodFlare or 1.0) - 1.0) * 2.2 + sin(emerge * PI) * 0.42)
  local collarPulse = max(sensoryPulse or 0, settlePulse * 0.85 + sin(emerge * PI) * 0.65)

  vg.push()
  if f2A < 0.999 then vg.mulAlpha(f2A) end
  vg.setLineJoin("bevel")
  vg.setLineCap("butt")

  -- 1. Front/far fleshy mandibular lobe pair (behind collar & maw)
  drawPhase2MandibleLobe(P2_MANDIBLE_LOBES[1], op, flare, hitFlash, detail, emerge)
  drawPhase2MandibleLobe(P2_MANDIBLE_LOBES[2], op, flare, hitFlash, detail, emerge)

  -- 2. Three overlapping obsidian chevron dorsal collar plates
  drawPhase2ChevronCollar(r, flare, collarPulse, fc, hitFlash, isExposed, detail, headDeath, headAgony, coilTension, u)

  -- 3. Closed drill-cone snout bridge (DUNE_LEAP / BURROW_DIVE)
  local mawX = lerp(18, 29, op)
  local rimRx = lerp(14, 24, op)
  local rimRy = lerp(r * 0.56, r * 1.02, op)

  if op < 0.35 then
    -- Elongated 3-tone obsidian drill-cone snout bridge (strictly convex CW pentagon)
    vg.push()
    if op > 0.08 then vg.mulAlpha(1.0 - (op - 0.08) / 0.27) end
    POLY_PENT[1], POLY_PENT[2] = 13, -r * 0.60
    POLY_PENT[3], POLY_PENT[4] = 27, -r * 0.42
    POLY_PENT[5], POLY_PENT[6] = 46,  0
    POLY_PENT[7], POLY_PENT[8] = 27,  r * 0.42
    POLY_PENT[9], POLY_PENT[10] = 13, r * 0.60
    vg.setFillColor(hitFlash and "#ffffff" or P2.bodyBase)
    tracePolyN(POLY_PENT, 10); vg.fill()
    if not hitFlash and u > 0.02 then
      POLY_QUAD[1], POLY_QUAD[2] = 13, -r * 0.60
      POLY_QUAD[3], POLY_QUAD[4] = 27, -r * 0.42
      POLY_QUAD[5], POLY_QUAD[6] = 46,  0
      POLY_QUAD[7], POLY_QUAD[8] = 13, -r * 0.06
      vg.setFillColor(P2.bodyLit, u)
      tracePolyN(POLY_QUAD, 8); vg.fill()

      POLY_QUAD[1], POLY_QUAD[2] = 13,  r * 0.08
      POLY_QUAD[3], POLY_QUAD[4] = 46,  0
      POLY_QUAD[5], POLY_QUAD[6] = 27,  r * 0.42
      POLY_QUAD[7], POLY_QUAD[8] = 13,  r * 0.60
      vg.setFillColor(P2.bodyShade, u)
      tracePolyN(POLY_QUAD, 8); vg.fill()

      if detail then
        vg.setStrokeColor(P2.bodyRidge, 0.90 * u)
        vg.setLineWidth(1.25)
        vg.beginPath()
        vg.moveTo(15, -r * 0.48)
        vg.lineTo(27, -r * 0.32)
        vg.lineTo(43, -1.2)
        vg.stroke()

        vg.setStrokeColor(P2.trimMid, 0.65 * u)
        vg.setLineWidth(1.0)
        vg.beginPath()
        vg.moveTo(14, -r * 0.56)
        vg.lineTo(27, -r * 0.39)
        vg.lineTo(44, -0.4)
        vg.stroke()
      end
    end
    tracePolyN(POLY_PENT, 10)
    vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink); vg.setLineWidth(2.0); vg.stroke()
    vg.pop()
  end

  -- 4. Obsidian-violet outer oral ring
  if op > 0.08 then
    if hitFlash then
      vg.setFillColor("#ffffff")
      vg.fillEllipse(mawX, 0, rimRx, rimRy, 0, segLip)
      vg.setLineJoin("round")
      vg.setLineCap("round")
      vg.setStrokeColor("#ffffff"); vg.setLineWidth(2.4)
      vg.strokeEllipse(mawX, 0, rimRx, rimRy, 0, segLip)
      vg.setLineJoin("bevel")
      vg.setLineCap("butt")
    else
      vg.setFillColor(P2.bodyBase)
      vg.fillEllipse(mawX, 0, rimRx, rimRy, 0, segLip)
      if u > 0.02 then
        vg.setFillColor(P2.bodyLit, 0.85 * u)
        vg.fillEllipse(mawX - 1.5, -rimRy * 0.42, rimRx * 0.72, rimRy * 0.42, 0, segCore)
        vg.setFillColor(P2.bodyShade, 0.88 * u)
        vg.fillEllipse(mawX - 1.0,  rimRy * 0.44, rimRx * 0.72, rimRy * 0.40, 0, segCore)
      end

      vg.setLineJoin("round")
      vg.setLineCap("round")
      vg.setStrokeColor(P2.ink); vg.setLineWidth(2.4)
      vg.strokeEllipse(mawX, 0, rimRx, rimRy, 0, segLip)
      vg.setLineJoin("bevel")
      vg.setLineCap("butt")
    end
  end

  -- 5. Circular crimson maw with concentric folds & 2 precomputed tooth rings
  if op > 0.10 then
    local cavX = mawX + 4
    local cavRx = rimRx * (0.60 + 0.14 * op)
    local cavRy = rimRy * (0.66 + 0.14 * op)

    if hitFlash then
      vg.setFillColor("#ffffff")
      vg.fillEllipse(cavX, 0, cavRx, cavRy, 0, segCav)
    else
      vg.setFillColor(P2.throatLip)
      vg.fillEllipse(cavX, 0, cavRx + 1.8, cavRy + 1.8, 0, segCav)

      vg.setFillGradient(setRad(GRADS.p2Throat, cavX + 2, 0, 2, cavX, 0, max(cavRx, cavRy) + 2))
      vg.fillEllipse(cavX, 0, cavRx, cavRy, 0, segCav)
      vg.setFillGradient(nil)

      vg.setStrokeColor(P2.throatDeep, 0.58); vg.setLineWidth(2.0)
      vg.strokeEllipse(cavX, 0, cavRx * 0.82, cavRy * 0.84, 0, segFold)
      if detail then
        vg.setStrokeColor(P2.throatLip, 0.45); vg.setLineWidth(1.2)
        vg.strokeEllipse(cavX - 0.5, 0, cavRx * 0.64, cavRy * 0.66, 0, segCore)
      end

      vg.setFillColor(P2.throatDeep)
      vg.fillEllipse(cavX - 1.0, 0, cavRx * 0.42, cavRy * 0.46, 0, segCore)

      local hd = headDeath or 0
      local ha = headAgony or 0
      if ha > 0.02 and op > 0.14 then
        vg.push()
        vg.mulAlpha(ha * 0.85)
        vg.setFillGradient(setRad(GRADS.emeraldCore, cavX - 0.5, 0, 1.5, cavX - 0.5, 0, max(cavRx, cavRy) * 0.72))
        vg.fillEllipse(cavX - 0.5, 0, cavRx * 0.68, cavRy * 0.68, 0, segCore)
        vg.setFillGradient(nil)
        vg.pop()
      end
      if hd > 0.02 then
        vg.setFillColor(PDEATH.charInk, hd * 0.55)
        vg.fillEllipse(cavX, 0, cavRx, cavRy, 0, segCav)
      end

      if op > 0.14 then
        drawToothRing(TOOTH_RING_1, cavX, cavRx * 0.84, cavRy * 0.86, 0.56, P2.boneLit, P2.ink, fs)
        drawToothRing(TOOTH_RING_2, cavX, cavRx * 0.56, cavRy * 0.58, 0.54, P2.boneMid, P2.ink, fs)
      end
    end

    vg.setLineJoin("round")
    vg.setLineCap("round")
    vg.setStrokeColor(hitFlash and "#ffffff" or P2.ink)
    vg.setLineWidth(2.1)
    vg.strokeEllipse(cavX, 0, cavRx, cavRy, 0, segCav)
    vg.setLineJoin("bevel")
    vg.setLineCap("butt")
  end

  -- 6. Four colossal curved ivory tusks (with subtle emerald venom droplets on major pair)
  for idx = 1, #P2_TUSKS do
    drawPhase2Tusk(r, P2_TUSKS[idx], op, fc, hitFlash)
  end

  -- 7. Rear/near fleshy mandibular lobe pair (overlapping collar/maw rim)
  drawPhase2MandibleLobe(P2_MANDIBLE_LOBES[3], op, flare, hitFlash, detail, emerge)
  drawPhase2MandibleLobe(P2_MANDIBLE_LOBES[4], op, flare, hitFlash, detail, emerge)

  vg.pop()
end

-- ============================================================================
-- 3. Combined Head Dispatch
-- ============================================================================
function M.drawHead(s, m, jawOpen, fc, hitFlash, isExposed, flipY, opts, detail)
  local o = opts or DEFAULT_BODY_OPTS
  if detail == nil then detail = not graphicsQuality.isPerformance() end
  local persp = getAltPersp(s)
  local sf = flipY or 1
  local sgn = (sf < 0) and -1 or 1
  local u = min(1.0, abs(sf))
  local hd = o.headDeath or 0
  local ha = o.headAgony or 0
  local ct = clamp01(o.coilTension or 0)
  local effSens = clamp01((o.sensoryPulse or 0) + ct * 0.45)
  local effFlare = (o.hoodFlare or 1.0) + ct * 0.10

  vg.push()
  vg.translate(s.sx, s.sy)
  vg.rotate(s.angle)
  vg.scale(persp, sgn * persp)
  if m > 0.12 then M.drawPhase2Head(s.radius, jawOpen, m, fc, hitFlash, effFlare, effSens, isExposed, detail, hd, ha, ct, u, sgn) end
  if m < 0.94 then M.drawPhase1Head(s.radius, jawOpen, m, fc, hitFlash, effSens, isExposed, detail, hd, ha, ct, u, sgn) end
  vg.pop()
end

return M
