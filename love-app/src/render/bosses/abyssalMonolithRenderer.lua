-- Boss 2: Ignis Lithos, o Monólito Abissal — Orchestrator Renderer
-- Modularized zero-GC architecture (Fase 0):
--   abyssalMonolithMaterials.lua (constants, palettes, pre-compiled gradients, scratch polygons)
--   abyssalMonolithWorldFx.lua   (shadow, melt trail, vents, telegraphs, charge, Litocistos, pillars)
--   abyssalMonolithHands.lua     (arms, pauldrons & hands)
--   abyssalMonolithRenderer.lua  (core body, floating plates, intro cinematic & M.draw orchestrator)

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")
local mats = require("src.render.bosses.abyssalMonolithMaterials")
local worldFx = require("src.render.bosses.abyssalMonolithWorldFx")
local hands = require("src.render.bosses.abyssalMonolithHands")

local M = {}

local sin = math.sin
local cos = math.cos
local abs = math.abs
local max = math.max
local min = math.min
local PI = math.pi
local TAU = PI * 2

local ORBITAL_DIST_DEFAULT = mats.ORBITAL_DIST_DEFAULT
local CALDERA_Y = mats.CALDERA_Y
local WAIST_Y = mats.WAIST_Y
local DASH_PILLAR_RES = mats.DASH_PILLAR_RES
local PALS = mats.PALS
local GRADS = mats.GRADS
local SHARED = mats.SHARED
local clamp01 = mats.clamp01
local setLin = mats.setLin
local setRad = mats.setRad
local selectPalette = mats.selectPalette
local drawSculptedSlab = mats.drawSculptedSlab
local POLY_PELVIS_TOP = mats.POLY.PELVIS_TOP
local POLY_PELVIS_MID = mats.POLY.PELVIS_MID
local POLY_PELVIS_TIP = mats.POLY.PELVIS_TIP
local POLY_SLAB = mats.POLY.SLAB
local POLY_QUAD = mats.POLY.QUAD
local POLY_HEAD_L = mats.POLY.HEAD_L
local POLY_HEAD_R = mats.POLY.HEAD_R

-- Read-only defaults for minimal callers (Bestiary, unit tests, shadow buffer)
local DEFAULT_PLATES = {
  { angleOffset = 0.78, dist = 108, baseDist = 108, size = 19, wobblePhase = 0 },
  { angleOffset = 2.35, dist = 108, baseDist = 108, size = 18, wobblePhase = 1.5 },
  { angleOffset = 3.92, dist = 108, baseDist = 108, size = 20, wobblePhase = 3.0 },
  { angleOffset = 5.49, dist = 108, baseDist = 108, size = 18, wobblePhase = 4.5 },
}

local DEFAULT_SHARDS = { 0.35, 1.92, 3.49, 5.06 }

local ORBIT_ROCKS = {
  { off = 0.35, dist = 34, yBase = 58, r = 4.4, speed = 0.022 },
  { off = 2.10, dist = 42, yBase = 62, r = 3.6, speed = -0.019 },
  { off = 3.85, dist = 30, yBase = 66, r = 5.0, speed = 0.020 },
  { off = 5.30, dist = 44, yBase = 54, r = 3.2, speed = 0.025 },
}

-- ============================================================================
-- 1. Floating Orbital Runic Blades (sleek frame that NEVER blocks silhouette)
-- ============================================================================
local function drawFloatingPlatesPass(e, bob, fc, isVuln, isEnraged, isP3, isWindup, extraDist, passMode)
  local plates = e.floatingPlates or DEFAULT_PLATES
  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
  local st = e.actionState
  local addDist = extraDist or 0
  local rate = isP3 and 0.030 or (isEnraged and 0.022 or 0.015)
  local baseOrbit = (e.plateAngle and e.plateAngle ~= 0) and e.plateAngle or (fc * rate)

  for i = 1, #plates do
    local p = plates[i]
    local i0 = i - 1
    local px, py, rot, sinDepth = 0, 0, 0, 1.0

    if st == "WINDUP_SLAM" or st == "WINDUP_SLAM_FOLLOWUP" then
      local spread = (i0 - 1.5) * 34
      px = spread; py = -102 + bob + sin(fc * 0.3) * 3 + abs(spread) * 0.16; rot = spread / 52; sinDepth = -0.35
    elseif st == "WINDUP_CATACLYSM" or st == "CHANNELING_CATACLYSM" then
      local fastAng = p.angleOffset + baseOrbit * 1.9 + fc * 0.08; sinDepth = sin(fastAng)
      px = cos(fastAng) * 128; py = -12 + bob + sinDepth * 32; rot = fastAng + PI * 0.5
    elseif st == "WINDUP_EPICENTER" then
      local pAng = p.angleOffset + baseOrbit * 0.7; sinDepth = sin(pAng)
      px = cos(pAng) * 102; py = 30 + bob + sinDepth * 22; rot = pAng
    elseif st == "WINDUP_WHIRL" then
      local spinAng = p.angleOffset + fc * 0.25; sinDepth = sin(spinAng)
      px = cos(spinAng) * 116; py = sinDepth * 52 + bob; rot = spinAng + PI * 0.5
    elseif st == "WINDUP_SALVO" then
      local spread = (i0 - 1.5) * 36; px = spread; py = -42 + bob; rot = spread / 56; sinDepth = -0.3
    elseif st == "WINDUP_CROSS_FISSURE" then
      local pAng = p.angleOffset + baseOrbit; sinDepth = sin(pAng)
      px = cos(pAng) * 114; py = sinDepth * 42 + bob; rot = pAng + PI * 0.5
    elseif st == "CHANNELING_SIPHON" then
      local fastAng = p.angleOffset - fc * 0.14; sinDepth = sin(fastAng)
      px = cos(fastAng) * 98; py = sinDepth * 34 + bob; rot = fastAng + PI * 0.5
    elseif isVuln then
      px = (i0 - 1.5) * 44; py = 52 + bob + ((i0 % 2 == 0) and 8 or -3); rot = (i0 - 1.5) * 0.45; sinDepth = 0.8
    else
      local pAng = p.angleOffset + baseOrbit; sinDepth = sin(pAng)
      local currentDist = max(108, (p.baseDist or 108)) + addDist + sin(fc * 0.08 + (p.wobblePhase or 0)) * 3.5
      px = cos(pAng) * currentDist; py = 26 + sinDepth * (currentDist * 0.28) + bob; rot = pAng + PI * 0.5
    end

    local isBehind = (sinDepth < 0)
    if (passMode == "behind" and isBehind) or (passMode == "front" and not isBehind) then
      if (not isVuln) and (isEnraged or isP3 or isWindup) then
        vg.setStrokeColor(isP3 and "rgba(255, 82, 48, 0.38)" or "rgba(243, 156, 18, 0.28)")
        vg.setLineWidth(1.2)
        vg.beginPath(); vg.moveTo(0, bob); vg.quadraticCurveTo(px * 0.48, py * 0.45 - 6, px, py); vg.stroke()
      end
      local sz = min(21, p.size or 19)
      vg.push(); vg.translate(px, py); vg.rotate(rot)
      if isBehind then vg.scale(0.84, 0.84) end
      POLY_SLAB[1], POLY_SLAB[2] = 0, -sz * 0.78
      POLY_SLAB[3], POLY_SLAB[4] = sz * 0.46, -sz * 0.12
      POLY_SLAB[5], POLY_SLAB[6] = sz * 0.32, sz * 0.62
      POLY_SLAB[7], POLY_SLAB[8] = 0, sz * 0.80
      POLY_SLAB[9], POLY_SLAB[10] = -sz * 0.46, -sz * 0.08
      drawSculptedSlab(POLY_SLAB, isBehind and gr.shade or gr.mid, -sz * 0.4, -sz * 0.7, sz * 0.4, sz * 0.7, pal, 2.0, 9, 1, 0, 2)
      if not isVuln then
        vg.setStrokeColor(pal.glow); vg.setLineWidth(1.4)
        vg.beginPath(); vg.moveTo(0, -sz * 0.42); vg.lineTo(0, sz * 0.42); vg.stroke()
        vg.setStrokeColor(pal.core); vg.setLineWidth(0.75); vg.stroke()
      end
      vg.pop()
    end
  end

  if isP3 and not isVuln then
    for i = 1, #DEFAULT_SHARDS do
      local ang = DEFAULT_SHARDS[i] + fc * 0.068
      local sd = sin(ang)
      local isBehind = (sd < 0)
      if (passMode == "behind" and isBehind) or (passMode == "front" and not isBehind) then
        vg.push(); vg.translate(cos(ang) * 76, -8 + bob + sd * 24); vg.rotate(ang + 0.6)
        POLY_QUAD[1], POLY_QUAD[2] = 0, -8; POLY_QUAD[3], POLY_QUAD[4] = 5, -1
        POLY_QUAD[5], POLY_QUAD[6] = 1, 7;  POLY_QUAD[7], POLY_QUAD[8] = -4, 2
        drawSculptedSlab(POLY_QUAD, gr.mid, -4, -8, 5, 7, pal, 1.8, 7, 1)
        vg.setStrokeColor(pal.hot); vg.setLineWidth(0.9)
        vg.beginPath(); vg.moveTo(0, -5); vg.lineTo(0, 4); vg.stroke()
        vg.pop()
      end
    end
  end
end

-- ============================================================================
-- 2. Reference-Shaped Articulated Monolith Anatomy
-- ============================================================================
local function drawOrbitRocksPass(bob, fc, isVuln, pal, gr, passMode)
  for i = 1, #ORBIT_ROCKS do
    local sr = ORBIT_ROCKS[i]
    local ang = sr.off + fc * sr.speed
    local sd = sin(ang)
    local isBehind = (sd < 0)
    if (passMode == "behind" and isBehind) or (passMode == "front" and not isBehind) then
      local rx = cos(ang) * sr.dist
      local ry = sr.yBase + bob + sd * 9
      local r = sr.r * (isBehind and 0.84 or 1.0)
      POLY_SLAB[1], POLY_SLAB[2] = rx - r, ry
      POLY_SLAB[3], POLY_SLAB[4] = rx - r * 0.25, ry - r * 0.90
      POLY_SLAB[5], POLY_SLAB[6] = rx + r * 0.92, ry - r * 0.20
      POLY_SLAB[7], POLY_SLAB[8] = rx + r * 0.28, ry + r * 0.92
      POLY_SLAB[9], POLY_SLAB[10] = rx - r * 0.72, ry + r * 0.55
      drawSculptedSlab(POLY_SLAB, isBehind and gr.shade or gr.mid, rx - r, ry - r, rx + r, ry + r, pal, 1.7, 1, 3)
      if not isVuln and not isBehind then
        vg.setFillColor(pal.glow); vg.fillCircle(rx, ry, r * 0.30, 8)
      end
    end
  end
end

-- A. Floating Diamond Pelvis (3 stacked chiseled stone tiers + glowing waist socket)
local function drawFloatingPelvis(bob, fc, isVuln, pal, gr, hipSway, waistLean)
  drawOrbitRocksPass(bob, fc, isVuln, pal, gr, "behind")

  vg.push()
  vg.translate(hipSway * 0.65, WAIST_Y + bob)
  vg.rotate(-waistLean * 0.28)

  -- Molten waist socket glowing between pelvis & articulated torso
  if not isVuln then
    vg.setFillGradient(setRad(gr.bounce, 0, -2, 2, 0, -2, 28))
    vg.fillEllipse(0, -2, 28, 13, 0, 20)
    vg.setFillGradient(nil)
    vg.setFillColor(pal.glow); vg.fillEllipse(0, -1, 18, 6.5, 0, 16)
    vg.setFillColor(pal.core); vg.fillEllipse(0, -1, 9, 3.2, 0, 12)
  end

  -- Tier 3 (lowest sharp diamond tip)
  POLY_PELVIS_TIP[1], POLY_PELVIS_TIP[2] = -14, 24
  POLY_PELVIS_TIP[3], POLY_PELVIS_TIP[4] = 14, 24
  POLY_PELVIS_TIP[5], POLY_PELVIS_TIP[6] = 0, 50
  POLY_PELVIS_TIP[7], POLY_PELVIS_TIP[8] = -2, 48
  drawSculptedSlab(POLY_PELVIS_TIP, gr.shade, -14, 24, 14, 50, pal, 2.5, nil, nil, 0, 2.5)
  -- Left lit ridge on diamond tip
  vg.setStrokeColor(pal.rim); vg.setLineWidth(1.2)
  vg.beginPath(); vg.moveTo(-12, 26); vg.lineTo(-1, 47); vg.stroke()
  if not isVuln then
    vg.setStrokeColor(pal.glow); vg.setLineWidth(1.4)
    vg.beginPath(); vg.moveTo(0, 25); vg.lineTo(0, 42); vg.stroke()
  end

  -- Tier 2 (diagonal overlapping mid-block)
  POLY_PELVIS_MID[1], POLY_PELVIS_MID[2] = -21, 11
  POLY_PELVIS_MID[3], POLY_PELVIS_MID[4] = 19, 8
  POLY_PELVIS_MID[5], POLY_PELVIS_MID[6] = 22, 22
  POLY_PELVIS_MID[7], POLY_PELVIS_MID[8] = -4, 33
  POLY_PELVIS_MID[9], POLY_PELVIS_MID[10] = -22, 22
  drawSculptedSlab(POLY_PELVIS_MID, gr.mid, -22, 8, 22, 33, pal, 2.5, 1, 3, 0, 3.0)
  if not isVuln then
    vg.setStrokeColor(pal.hot); vg.setLineWidth(1.3)
    vg.beginPath(); vg.moveTo(-18, 21); vg.lineTo(-3, 29); vg.lineTo(18, 20); vg.stroke()
  end

  -- Tier 1 (upper hip belt wedge locking beneath waist)
  POLY_PELVIS_TOP[1], POLY_PELVIS_TOP[2] = -26, 2
  POLY_PELVIS_TOP[3], POLY_PELVIS_TOP[4] = 0, -2
  POLY_PELVIS_TOP[5], POLY_PELVIS_TOP[6] = 26, 3
  POLY_PELVIS_TOP[7], POLY_PELVIS_TOP[8] = 22, 16
  POLY_PELVIS_TOP[9], POLY_PELVIS_TOP[10] = 2, 19
  POLY_PELVIS_TOP[11], POLY_PELVIS_TOP[12] = -23, 14
  drawSculptedSlab(POLY_PELVIS_TOP, gr.lit, -26, -2, 26, 19, pal, 2.5, 1, 3, 0, 2.5)
  -- Subtle magma seam down hip center
  if not isVuln then
    vg.setStrokeColor(pal.seam); vg.setLineWidth(2.4)
    vg.beginPath(); vg.moveTo(0, -1); vg.lineTo(2, 18); vg.stroke()
    vg.setStrokeColor(pal.core); vg.setLineWidth(1.0); vg.stroke()
  end

  vg.pop()
  drawOrbitRocksPass(bob, fc, isVuln, pal, gr, "front")
end

-- B. V-Shaped Layered Torso (crossed diagonal stone chest bands wrapping over glowing furnace)
local function drawLayeredTorso(bob, fc, isVuln, isEnraged, isP3, pal, gr, splitPx)
  local shY = -28 + bob
  local waistY = 14 + bob
  local sHalf = 46 + splitPx * 0.55

  -- Internal living furnace cavity behind armor bands (expands cleanly P1 -> P2 -> P3!)
  if not isVuln then
    vg.setFillGradient(setLin(gr.cavity, 0, shY - 4, 0, waistY + 2))
    vg.beginPath()
    vg.moveTo(-26 - splitPx, shY); vg.lineTo(26 + splitPx, shY)
    vg.lineTo(18 + splitPx * 0.5, waistY + 2); vg.lineTo(-18 - splitPx * 0.5, waistY + 2)
    vg.closePath(); vg.fill(); vg.setFillGradient(nil)
    if splitPx > 0.5 then
      vg.setFillColor(pal.core)
      vg.fillEllipse(0, -8 + bob, max(4, splitPx * 1.15), 22, 0, 14)
    end
  else
    vg.setFillColor(pal.seam)
    vg.beginPath()
    vg.moveTo(-26, shY); vg.lineTo(26, shY); vg.lineTo(18, waistY); vg.lineTo(-18, waistY); vg.closePath(); vg.fill()
  end

  -- 1. Lower Left & Right V-rib abdominal plates
  local lOff = -splitPx * 0.55
  POLY_QUAD[1], POLY_QUAD[2] = lOff - 32, -8 + bob
  POLY_QUAD[3], POLY_QUAD[4] = lOff - 2, 2 + bob
  POLY_QUAD[5], POLY_QUAD[6] = lOff - 4, waistY + 2
  POLY_QUAD[7], POLY_QUAD[8] = lOff - 24, waistY - 2
  drawSculptedSlab(POLY_QUAD, gr.shade, lOff - 32, -8 + bob, lOff - 2, waistY, pal, 2.4, 1, 3, 0, 2.5)

  local rOff = splitPx * 0.55
  POLY_QUAD[1], POLY_QUAD[2] = rOff + 2, 2 + bob
  POLY_QUAD[3], POLY_QUAD[4] = rOff + 32, -8 + bob
  POLY_QUAD[5], POLY_QUAD[6] = rOff + 24, waistY - 2
  POLY_QUAD[7], POLY_QUAD[8] = rOff + 4, waistY + 2
  drawSculptedSlab(POLY_QUAD, gr.mid, rOff + 2, -8 + bob, rOff + 32, waistY, pal, 2.4, 1, 3, 0, 2.5)

  -- Internal furnace glow leaking strictly from beneath the overlapping diagonal chest bands!
  local pulse = sin(fc * (isP3 and 0.24 or (isEnraged and 0.17 or 0.10)))
  if not isVuln then
    vg.setFillGradient(setRad(gr.bounce, 0, 2 + bob, 2, 0, 2 + bob, 38 + splitPx))
    vg.fillEllipse(0, 2 + bob, 38 + splitPx, 20, 0, 20)
    vg.setFillGradient(nil)
    vg.setStrokeColor(pal.seam); vg.setLineWidth(4.4 + pulse * 1.0)
    vg.beginPath()
    vg.moveTo(lOff - 28, -5 + bob); vg.lineTo(0, 4 + bob); vg.lineTo(rOff + 28, -5 + bob)
    vg.stroke()
    vg.setStrokeColor(pal.glow); vg.setLineWidth(2.4 + pulse * 0.5); vg.stroke()
    vg.setStrokeColor(pal.core); vg.setLineWidth(1.0); vg.stroke()
  end

  -- 2. Right Upper Diagonal Chest Band (underlap side of the iconic crossed-stone X!)
  POLY_SLAB[1], POLY_SLAB[2] = rOff + 6, shY - 2
  POLY_SLAB[3], POLY_SLAB[4] = rOff + sHalf, shY + 5
  POLY_SLAB[5], POLY_SLAB[6] = rOff + 36, 4 + bob
  POLY_SLAB[7], POLY_SLAB[8] = rOff - 10, 6 + bob
  POLY_SLAB[9], POLY_SLAB[10] = rOff - 14, -10 + bob
  drawSculptedSlab(POLY_SLAB, gr.mid, rOff - 14, shY, rOff + sHalf, 6 + bob, pal, 2.6, 1, 3, 0, 3.2)

  -- Subtle glowing ember seam along the LEFT/BOTTOM overlap edge where the foreground slab crosses over!
  if not isVuln then
    vg.setStrokeColor(pal.seam); vg.setLineWidth(3.4 + pulse * 0.6)
    vg.beginPath()
    vg.moveTo(lOff + 20, -6 + bob); vg.lineTo(lOff + 10, 8 + bob); vg.lineTo(lOff - 26, 4 + bob)
    vg.stroke()
    vg.setStrokeColor(pal.glow); vg.setLineWidth(1.6 + pulse * 0.4); vg.stroke()
  end

  -- 3. Left Upper Diagonal Chest Band (dominant foreground band wrapping across chest!)
  POLY_SLAB[1], POLY_SLAB[2] = lOff - sHalf, shY + 4
  POLY_SLAB[3], POLY_SLAB[4] = lOff - 6, shY - 2
  POLY_SLAB[5], POLY_SLAB[6] = lOff + 22, -6 + bob
  POLY_SLAB[7], POLY_SLAB[8] = lOff + 8, 8 + bob
  POLY_SLAB[9], POLY_SLAB[10] = lOff - 36, 2 + bob
  drawSculptedSlab(POLY_SLAB, gr.lit, lOff - sHalf, shY, lOff + 22, 8 + bob, pal, 2.7, 1, 3, 1.5, 3.6)

  -- Carved basalt bevel ridge inside dominant band (no neon sticker X!)
  vg.setStrokeColor(pal.rim); vg.setLineWidth(1.0)
  vg.beginPath(); vg.moveTo(lOff - sHalf + 6, shY + 6); vg.lineTo(lOff + 16, -4 + bob); vg.stroke()
  if not isVuln and (isEnraged or isP3) then
    -- Deep fissure peeking tightly along the center split edge only in P2/P3
    vg.setStrokeColor(pal.glow); vg.setLineWidth(1.6 + pulse * 0.4)
    vg.beginPath(); vg.moveTo(lOff + 20, -6 + bob); vg.lineTo(lOff + 8, 8 + bob); vg.stroke()
    vg.setStrokeColor(pal.core); vg.setLineWidth(0.75); vg.stroke()
  end

  -- 4. Central Clavicular Collar Wedge anchoring the obelisk neck
  POLY_QUAD[1], POLY_QUAD[2] = -18, shY - 7
  POLY_QUAD[3], POLY_QUAD[4] = 18, shY - 7
  POLY_QUAD[5], POLY_QUAD[6] = 12, shY + 12
  POLY_QUAD[7], POLY_QUAD[8] = -12, shY + 12
  drawSculptedSlab(POLY_QUAD, gr.mid, -18, shY - 7, 18, shY + 12, pal, 2.4, 1, 3, 0, 2.5)

  -- 5. Subtle warm core glow reflected on inner chest bevel (or white steam when vulnerable)
  if not isVuln then
    -- Warm ember glint tucked neatly inside the collar notch beneath the obelisk chin
    vg.setFillColor(pal.glow); vg.fillEllipse(0, shY + 12, 8 + splitPx * 0.4, 2.6, 0, 12)
    vg.setFillColor(pal.core); vg.fillEllipse(0, shY + 12, 4 + splitPx * 0.25, 1.3, 0, 10)
  else
    -- Cooling white steam escaping cracks while vulnerable
    for s = 0, 3 do
      local sp = (fc * 0.045 + s * 0.25) % 1
      vg.setFillColor(218 / 255, 228 / 255, 236 / 255, max(0, (1 - sp) * 0.38))
      vg.fillCircle(sin(fc * 0.1 + s * 2) * 18, -14 + bob - sp * 46, 5 + sp * 11, 12)
    end
  end
end

-- C. Tall Pointed Obelisk Head (3D wedge planes, glowing vertical slit & cyclopean furnace eye)
local function drawObeliskHead(e, bob, fc, isVuln, isEnraged, isP3, isWindup, isChanneling, pal, gr, headTilt)
  vg.push()
  vg.translate(0, -30 + bob)
  vg.rotate(headTilt)

  -- Ambient rising heat smoke / sparks from upper head slit (P2 & P3)
  if not isVuln and (isEnraged or isP3) then
    local nS = isP3 and 5 or 3
    for s = 0, nS - 1 do
      local sp = (fc * 0.042 + s / nS) % 1
      vg.setFillColor(isP3 and 1.0 or 0.96, isP3 and 0.65 or 0.62, 0.25, max(0, (1 - sp) * 0.72))
      vg.fillCircle(sin(fc * 0.15 + s * 1.9) * 10, -56 - sp * 34, max(0.8, 2.2 * (1 - sp)), 8)
    end
  end

  -- Left sunlit obelisk wedge face (3/4 perspective facing +x)
  local ridgeX = 3.5
  POLY_HEAD_L[1], POLY_HEAD_L[2] = 2.0, -56
  POLY_HEAD_L[3], POLY_HEAD_L[4] = -18, -36
  POLY_HEAD_L[5], POLY_HEAD_L[6] = -17, -6
  POLY_HEAD_L[7], POLY_HEAD_L[8] = -4, 4
  POLY_HEAD_L[9], POLY_HEAD_L[10] = ridgeX, 4
  drawSculptedSlab(POLY_HEAD_L, gr.headL, -18, -56, ridgeX, 4, pal, 2.4, 1, 3, -1, 2.2)

  -- Right shadowed obelisk wedge face (foreshortened)
  POLY_HEAD_R[1], POLY_HEAD_R[2] = 2.0, -56
  POLY_HEAD_R[3], POLY_HEAD_R[4] = 16.5, -35
  POLY_HEAD_R[5], POLY_HEAD_R[6] = 15.8, -6
  POLY_HEAD_R[7], POLY_HEAD_R[8] = 7, 4
  POLY_HEAD_R[9], POLY_HEAD_R[10] = ridgeX, 4
  drawSculptedSlab(POLY_HEAD_R, gr.headR, 2.0, -56, 16.5, 4, pal, 2.4, nil, nil, 1, 2.2)

  -- Sharp upper crown highlight rim
  vg.setStrokeColor(pal.rim); vg.setLineWidth(1.5)
  vg.beginPath(); vg.moveTo(-16, -36); vg.lineTo(2.0, -54); vg.stroke()

  -- P2/P3 angled cheek heat cracks
  if not isVuln and (isEnraged or isP3) then
    vg.setStrokeColor(pal.glow); vg.setLineWidth(1.4)
    vg.beginPath()
    vg.moveTo(-14, -20); vg.lineTo(-4, -14)
    vg.moveTo(14, -20); vg.lineTo(9, -14)
    if isP3 then
      vg.moveTo(-13, -34); vg.lineTo(-4, -28)
      vg.moveTo(13, -34); vg.lineTo(9, -28)
    end
    vg.stroke()
  end

  -- Iconic vertical glowing magma slit running full length of obelisk head
  if not isVuln then
    local slitPulse = sin(fc * (isP3 and 0.25 or 0.14))
    vg.setStrokeColor(pal.seam); vg.setLineWidth(4.8 + slitPulse * 0.9)
    vg.beginPath(); vg.moveTo(2.3, -51); vg.lineTo(ridgeX, 2); vg.stroke()
    vg.setStrokeColor(pal.glow); vg.setLineWidth(2.6 + slitPulse * 0.5); vg.stroke()
    vg.setStrokeColor(pal.core); vg.setLineWidth(1.2); vg.stroke()
  else
    vg.setStrokeColor(pal.seam); vg.setLineWidth(2.0)
    vg.beginPath(); vg.moveTo(2.3, -50); vg.lineTo(ridgeX, 1); vg.stroke()
  end

  -- Cyclopean Furnace Eye centered on obelisk slit (3/4 shifted toward facing)
  local eyeX = 3.2
  local eyeY = -27
  local openAmt = clamp01(e.coreOpen or (isVuln and 1.0 or (isP3 and 0.95 or ((isWindup or isChanneling) and 0.92 or 0.72))))
  local eyeR = (isWindup or isChanneling) and 8.8 or (isP3 and 8.5 or 7.6)
  local lookX = (e.eyeLookX or 0) * 2.5
  local lookY = (e.eyeLookY or 0) * 2.0

  -- Excavated dark obsidian ring socket
  vg.setFillColor(pal.ink); vg.fillCircle(eyeX, eyeY, eyeR + 2.8, 18)
  vg.setStrokeColor(pal.rim); vg.setLineWidth(1.0); vg.strokeCircle(eyeX, eyeY, eyeR + 1.8, 18)

  -- Molten iris glow
  vg.setFillGradient(setRad(gr.eye, eyeX + lookX * 0.4, eyeY + lookY * 0.4, 1, eyeX, eyeY, eyeR))
  vg.fillCircle(eyeX, eyeY, eyeR, 18); vg.setFillGradient(nil)

  -- Sharp vertical pupil tracking player + crisp glint
  if not isVuln then
    local pH = max(2.5, eyeR * (0.45 + openAmt * 0.35))
    vg.setFillColor("#140406"); vg.fillEllipse(eyeX + lookX, eyeY + lookY, 1.5, pH, 0, 10)
    vg.setFillColor("#fffbe6"); vg.fillCircle(eyeX + lookX + 1.9, eyeY + lookY - eyeR * 0.32, 1.45, 8)
  end

  -- Subtle curved top brow stone ridge (never covers eye)
  local lidDrop = (1.0 - openAmt) * 2.8
  vg.setFillColor(pal.dark)
  vg.beginPath()
  vg.moveTo(eyeX - eyeR - 2, eyeY - eyeR + 1.2 + lidDrop)
  vg.quadraticCurveTo(eyeX, eyeY - eyeR - 2.6, eyeX + eyeR + 2, eyeY - eyeR + 1.2 + lidDrop)
  vg.quadraticCurveTo(eyeX, eyeY - eyeR + 2.4 + lidDrop, eyeX - eyeR - 2, eyeY - eyeR + 1.2 + lidDrop)
  vg.closePath(); vg.fill()
  vg.setStrokeColor(pal.ink); vg.setLineWidth(1.2); vg.stroke()

  vg.pop()
end

-- ============================================================================
-- 3. 4-Act Spawn Intro Cinematic (adapted to articulated monolith)
-- ============================================================================
local function drawMonolithSpawnIntro(e, fc)
  local introMax = e.introDuration or 300
  local progress = clamp01(1 - ((e.introTimer or 0) / max(1, introMax)))
  local R = e.radius or 48
  local pal, gr = PALS.p1, GRADS.p1

  if progress < 0.85 then
    local heatAlpha = (progress < 0.55) and 1.0 or max(0, 1.0 - (progress - 0.55) / 0.30)
    local calderaR = R * 2.2 * ((progress < 0.25) and (0.6 + (progress / 0.25) * 0.4) or 1.0)
    vg.push(); vg.translate(0, CALDERA_Y); vg.scale(1, 0.44)
    local cal = SHARED.introCalderaDyn
    cal.colors[1][4] = 0.90 * heatAlpha; cal.colors[2][4] = 0.85 * heatAlpha
    cal.colors[3][4] = 0.65 * heatAlpha; cal.colors[4][4] = 0.45 * heatAlpha + 0.35; cal.colors[5][4] = 0
    vg.setFillGradient(setRad(cal, 0, 0, 8, 0, 0, calderaR)); vg.fillCircle(0, 0, calderaR, 40); vg.setFillGradient(nil)
    vg.setStrokeColor(243 / 255, 156 / 255, 18 / 255, 0.4 + heatAlpha * 0.5); vg.setLineWidth(2.4)
    for c = 0, 9 do
      local ca = (c * TAU) / 10
      vg.beginPath(); vg.moveTo(cos(ca) * calderaR * 0.5, sin(ca) * calderaR * 0.5)
      vg.lineTo(cos(ca) * calderaR * 0.78 + ((c % 2 == 0) and 6 or -6), sin(ca) * calderaR * 0.78)
      vg.lineTo(cos(ca) * calderaR * 0.95, sin(ca) * calderaR * 0.95); vg.stroke()
    end
    vg.pop()
  end

  if progress < 0.25 then
    local act1Prog = progress / 0.25
    for s = 0, 7 do
      local sProg = (fc * 0.025 + s / 8) % 1
      vg.setFillColor(35 / 255, 20 / 255, 14 / 255, max(0, (1 - sProg) * 0.5 * act1Prog))
      vg.fillCircle(sin(s * 1.8 + fc * 0.04) * (20 + s * 5), CALDERA_Y - sProg * 130, 8 + sProg * 26, 16)
    end
    return
  end

  if progress < 0.55 then
    local act2Prog = (progress - 0.25) / 0.30
    local riseY = (1 - sin(act2Prog * PI * 0.5)) * 165
    vg.clip(function()
      vg.fillRect(-300, -380, 600, 380 + CALDERA_Y)
      vg.fillEllipse(0, CALDERA_Y, R * 1.95, (R * 1.95) * 0.42, 0, 32)
    end, function()
      vg.push(); vg.translate(0, riseY)
      drawFloatingPelvis(0, fc, false, pal, gr, 0, 0)
      drawLayeredTorso(0, fc, false, false, false, pal, gr, 0)
      drawObeliskHead(e, 0, fc, false, false, false, false, false, pal, gr, 0)
      hands.drawLayeredIKArms(e, 0, fc, false, false, false, false, 0, 0, 0, hands.GAUNTLETS_RISE)
      vg.pop()
    end)
    vg.push(); vg.translate(0, CALDERA_Y); vg.scale(1, 0.44)
    vg.setStrokeColor(1, 234 / 255, 167 / 255, 0.75 * (1 - act2Prog * 0.4)); vg.setLineWidth(4.0)
    vg.beginPath(); vg.arc(0, 0, R * 1.7, 0.15, PI - 0.15, false, 32); vg.stroke(); vg.pop()
    return
  end

  if progress < 0.80 then
    local act3Prog = (progress - 0.55) / 0.25
    local bob = sin(fc * 0.08) * 3.5
    worldFx.drawShadow(e, bob, false, false, false)
    drawFloatingPlatesPass(e, bob, fc, false, false, false, false, (1 - act3Prog) * 65, "behind")
    local orbitals = e.orbitals
    if orbitals then
      for k = 1, #orbitals do
        local o = orbitals[k]
        if o and o.active then
          local orbEase = clamp01(act3Prog * 1.25 - (k - 1) * 0.08)
          local curDist = (o.dist or ORBITAL_DIST_DEFAULT) * orbEase
          local curAngle = (o.angle or o.orbitAngle or 0) - (1 - orbEase) * PI * 1.2
          local ox, oy = cos(curAngle) * curDist, sin(curAngle) * curDist * 0.45 + bob - sin(orbEase * PI) * 65
          vg.push(); vg.mulAlpha(1 - orbEase * 0.4)
          vg.setStrokeGradient(setLin(SHARED.ejectTrail, 0, CALDERA_Y, ox, oy)); vg.setLineWidth(3.5)
          vg.beginPath(); vg.moveTo(0, CALDERA_Y); vg.quadraticCurveTo(ox * 0.5, oy - 25, ox, oy); vg.stroke()
          vg.setStrokeGradient(nil); vg.pop()
          vg.setFillColor("#141920"); vg.fillCircle(ox, oy, o.radius or 17, 18)
          vg.setStrokeColor("#090b0f"); vg.setLineWidth(2.4); vg.strokeCircle(ox, oy, o.radius or 17, 18)
          vg.setFillColor("#f39c12"); vg.fillCircle(ox, oy, (o.radius or 17) * 0.48, 14)
        end
      end
    end
    drawFloatingPelvis(bob, fc, false, pal, gr, 0, 0)
    drawLayeredTorso(bob, fc, false, false, false, pal, gr, 0)
    drawObeliskHead(e, bob, fc, false, false, false, false, true, pal, gr, 0)
    hands.drawLayeredIKArms(e, bob, fc, false, false, false, false, 0, 0, 0, hands.GAUNTLETS_READY)
    drawFloatingPlatesPass(e, bob, fc, false, false, false, false, (1 - act3Prog) * 65, "front")
    return
  end

  local act4Prog = (progress - 0.80) / 0.20
  local bob = sin(fc * 0.08) * 3
  worldFx.drawShadow(e, bob, false, false, false)
  drawFloatingPlatesPass(e, bob, fc, false, false, false, false, 0, "behind")
  worldFx.drawLitocistos(e, bob, fc, false, false)
  drawFloatingPelvis(bob, fc, false, pal, gr, 0, 0)
  drawLayeredTorso(bob, fc, false, false, false, pal, gr, 0)
  drawObeliskHead(e, bob, fc, false, false, false, act4Prog < 0.65, false, pal, gr, 0)
  local gY, gRot = 26, 0.14
  if act4Prog < 0.65 then
    local s = sin((act4Prog / 0.65) * PI * 0.5); gY = 26 - s * 64; gRot = 0.14 + s * 0.35
  elseif act4Prog < 0.85 then
    local s = ((act4Prog - 0.65) / 0.20) ^ 2; gY = -38 + s * 84; gRot = 0.49 - s * 0.65
  else
    local s = sin(((act4Prog - 0.85) / 0.15) * PI * 0.5); gY = 46 - s * 20; gRot = -0.16 + s * 0.30
  end
  hands.GAUNTLETS_SLAM.left.y, hands.GAUNTLETS_SLAM.left.rot = gY, gRot
  hands.GAUNTLETS_SLAM.right.y, hands.GAUNTLETS_SLAM.right.rot = gY, -gRot
  hands.drawLayeredIKArms(e, bob, fc, false, false, false, false, 0, 0, 0, hands.GAUNTLETS_SLAM)
  drawFloatingPlatesPass(e, bob, fc, false, false, false, false, 0, "front")
  if act4Prog >= 0.70 then
    local sp = (act4Prog - 0.70) / 0.30
    vg.push(); vg.translate(0, CALDERA_Y); vg.scale(1, 0.42)
    vg.setStrokeColor(1, 234 / 255, 167 / 255, max(0, 1 - sp) * 0.95); vg.setLineWidth(max(1, 7 * (1 - sp * 0.5)))
    vg.strokeCircle(0, 0, sp * 350, 48); vg.pop()
  end
end

-- ============================================================================
-- 4. Master Entry Point (Articulated Waist Hierarchy!)
-- ============================================================================
function M.draw(e, frameCount, world)
  if not e then return end
  local mobAlpha = world and deathAnimation.getMobFadeAlpha(world) or 1.0
  if mobAlpha <= 0.005 then return end

  local fc = frameCount or 0
  local st = e.actionState or "CHASE"

  vg.push()
  vg.setIdentity()
  vg.setAlpha(mobAlpha)
  vg.setLineCap("butt")
  vg.setLineJoin("miter")
  vg.translate(e.x or 0, e.y or 0)

  if st == "SPAWN_INTRO" then
    vg.scale(e.facing or 1, 1)
    drawMonolithSpawnIntro(e, fc)
    vg.pop()
    love.graphics.setColor(1, 1, 1, 1)
    return
  end

  local pc = e.phaseCinematic
    or (world and world.phaseCinematic and world.phaseCinematic.boss == e and world.phaseCinematic or nil)
  local morph = pc and (pc.morphProgress or 0) or (e.transformationProgress or 0)
  local targetPhase = pc and (pc.phase or e.phase or 1) or (e.phase or 1)
  local isVuln = not not e.isVulnerable
  local isEnraged = (not not e.isEnraged) or (targetPhase >= 2 and morph > 0.05)
  local isP3 = (not not e.isPhase3) or (targetPhase == 3 and morph > 0.05)
  local isWindup = (st:sub(1, 6) == "WINDUP" or st == "SKID_TURN")
  local isChanneling = (st == "CHANNELING_SIPHON" or st == "CHANNELING_CATACLYSM")

  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
  local dropY = (e.bodyDropY ~= nil) and e.bodyDropY or (isVuln and 24 or 0)
  local bob = (isVuln and 0 or (e.floatBob or 0)) + dropY
  local splitVal = e.chestSplit
  if splitVal == nil then
    if isP3 then splitVal = 1.8
    elseif isEnraged then splitVal = pc and (morph * 1.0) or 1.0
    else splitVal = 0 end
  elseif pc and morph > 0.05 then
    local baseTarget = (targetPhase == 3) and 1.8 or 1.0
    local prevVal = (targetPhase == 3) and 1.0 or 0.0
    splitVal = prevVal + (baseTarget - prevVal) * morph
  end
  local splitPx = splitVal * 4.2
  local waistLean = (e.waistLean ~= nil) and e.waistLean or (e.bodyLean or 0)
  local twistX = e.waistTwistX or 0
  local hipSway = e.hipSway or 0
  local shrug = e.shoulderShrug or 0
  local headTilt = e.headTilt or (waistLean * 0.55)

  -- World-space overlays ONLY when rendering inside a real world (clean shadow buffer & dossier preview!)
  if world ~= nil then
    worldFx.drawMeltTrail(e, fc)
    worldFx.drawThermalVents(e, fc)
    worldFx.drawTelegraphsAndZones(e, fc)
    worldFx.drawTectonicCharge(e, fc)
    worldFx.drawBasaltPillars(e, fc, isEnraged, isP3)
    worldFx.drawLitocistos(e, bob, fc, isEnraged, isP3)
  end

  vg.push()
  vg.scale(e.facing or 1, 1)

  if isWindup or isChanneling then
    vg.translate(sin(fc * 1.7) * 1.1, cos(fc * 2.1) * 0.8)
  end
  if pc and morph > 0.1 and morph < 0.9 then
    vg.translate(sin(fc * 0.4) * 2.0 * (1 - abs(morph - 0.5) * 2), 0)
  end
  if world ~= nil then
    worldFx.drawShadow(e, bob, isVuln, isEnraged, isP3)
  end

  local sqX, sqY = e.bodySquashX or 1.0, e.bodySquashY or 1.0
  if sqX ~= 1.0 or sqY ~= 1.0 then
    vg.translate(0, 42); vg.scale(sqX, sqY); vg.translate(0, -42)
  end

  if e.charge and (st == "WINDUP_CHARGE" or st == "CHARGING") then
    local winding = (st == "WINDUP_CHARGE")
    local cDur = max(1, e.charge.duration or 30)
    local cEl = e.charge.elapsed or e.chargeElapsed or 0
    local maxT = max(1, e.maxActionTimer or 60)
    local tension = winding and clamp01(1 - (e.actionTimer or 0) / maxT) or sin(PI * clamp01(cEl / cDur))
    vg.translate((winding and -7 or 10) * tension, winding and (8 * tension) or (-5 * tension))
    vg.rotate((winding and -0.05 or 0.13) * tension)
    vg.scale(1 + 0.05 * tension, 1 - 0.07 * tension)
  end

  if pc and morph > 0.05 then
    local mGrad = (targetPhase == 3) and SHARED.morphP3 or SHARED.morphP2
    local mR = 126 * (0.8 + 0.5 * morph)
    vg.push(); vg.mulAlpha(sin(morph * PI) * 0.65)
    vg.setFillGradient(setRad(mGrad, 0, -10 + bob, 15, 0, -10 + bob, mR))
    vg.fillCircle(0, -10 + bob, mR, 36); vg.setFillGradient(nil); vg.pop()
  end

  -- 1. Rear orbital runic shards
  drawFloatingPlatesPass(e, bob, fc, isVuln, isEnraged, isP3, isWindup, 0, "behind")

  -- 2. Lower body: floating diamond pelvis (counter-swaying at waist!)
  drawFloatingPelvis(bob, fc, isVuln, pal, gr, hipSway, waistLean)

  -- 3. Upper body articulated around WAIST PIVOT (0, 14 + bob) — matches Boss 1 fluid waist lean!
  vg.push()
  vg.translate(0, WAIST_Y + bob)
  vg.rotate(waistLean)
  vg.translate(twistX * 0.5, -(WAIST_Y + bob))

  drawLayeredTorso(bob, fc, isVuln, isEnraged, isP3, pal, gr, splitPx)
  drawObeliskHead(e, bob, fc, isVuln, isEnraged, isP3, isWindup, isChanneling, pal, gr, headTilt)
  if st == "PILLAR_STAGGER" then
    vg.setStrokeColor(1.0, 214 / 255, 98 / 255, 0.85); vg.setLineWidth(1.8)
    vg.setLineDash(DASH_PILLAR_RES)
    vg.strokeEllipse(0, -96 + bob, 26, 9, 0, 24)
    vg.setLineDash(nil)
    for k = 0, 2 do
      local sa = fc * 0.14 + k * (TAU / 3)
      vg.setFillColor("#fff6cc")
      vg.fillCircle(cos(sa) * 26, -96 + bob + sin(sa) * 9, 3.0, 8)
    end
  end
  hands.drawLayeredIKArms(e, bob, fc, isVuln, isEnraged, isP3, isWindup, splitPx, shrug, twistX, nil)

  vg.pop()

  -- 4. Front orbital runic shards
  drawFloatingPlatesPass(e, bob, fc, isVuln, isEnraged, isP3, isWindup, 0, "front")

  vg.pop()
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

return M
