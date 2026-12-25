-- Boss 2: Ignis Lithos, o Monólito Abissal — Reliquary Seraphic Renderer (Fase 5)
-- Faithful 4-material geometry: obsidian-plum faceted slabs, aged gold bevel trim & pyramid studs,
-- 45°/90° incandescent circuits, asymmetric ivory porcelain mask w/ diamond slit eye,
-- 2 floating waist blocks w/ 3D bronze-mahogany tops, tapered obelisk w/ diamond gem & detached finial,
-- 6 floating geometric wings, 2 double-pendulum diamond chains w/ 3D bicone plumb weights,
-- disconnected floating articulated porcelain hands w/ 6 poses, 4-act SPAWN_INTRO hand slam,
-- and full-rig bossPhaseCinematic metamorphosis.

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")
local mats = require("src.render.bosses.abyssalMonolithMaterials")
local worldFx = require("src.render.bosses.abyssalMonolithWorldFx")
local hands = require("src.render.bosses.abyssalMonolithHands")
local intro = require("src.render.bosses.abyssalMonolithIntro")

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
local WAIST_PIVOT_Y = -12
local DASH_PILLAR_RES = mats.DASH_PILLAR_RES
local PALS = mats.PALS
local GRADS = mats.GRADS
local SHARED = mats.SHARED
local clamp01 = mats.clamp01
local setLin = mats.setLin
local setRad = mats.setRad
local selectPalette = mats.selectPalette
local tracePolyN = mats.tracePolyN
local drawBeveledObsidianSlab = mats.drawBeveledObsidianSlab
local drawGoldPyramidStud = mats.drawGoldPyramidStud
local drawCircuitPolyline = mats.drawCircuitPolyline
local drawFacetedDiamondGem = mats.drawFacetedDiamondGem
local drawDiamondChain = mats.drawDiamondChain
local drawPorcelainSegment = mats.drawPorcelainSegment

-- Pre-allocated scratch buffers from materials module (zero per-frame alloc)
local POLY_WING   = mats.POLY.WING       -- 10 floats (5 verts)
local POLY_CHEST  = mats.POLY.CHEST_TOP  -- 12 floats (6 verts)
local POLY_CHEST7 = mats.POLY.CIRC       -- 16 floats (up to 8 verts; trace chest before circuits)
local POLY_TIER   = mats.POLY.TIER       -- 10 floats (5 verts)
local POLY_FINIAL = mats.POLY.FINIAL     -- 8 floats (4 verts)
local POLY_MASK   = mats.POLY.MASK       -- 12 floats (6 verts)
local POLY_QUAD   = mats.POLY.QUAD       -- 8 floats (4 verts)
local POLY_SEG    = mats.POLY.SEG        -- 8 floats (4 pts)
local POLY_TRI    = mats.POLY.TRI        -- 6 floats (3 verts)
local POLY_CIRC10 = mats.POLY.SLAB       -- 10 floats (5 pts)

-- Wing tier definitions (local blade coords extending along +X from root)
local WING_DEFS = {
  [1] = { px = 27, py = -40, anatAng = -0.74, flareMul = 0.55, len = 76,
          s1x = 12, s1y = -1.2, s1z = 3.1, s2x = 59, s2y = -0.2, s2z = 2.8,
          tipX = 76, tipY = -1.8 },
  [2] = { px = 39, py = -27, anatAng = -0.39, flareMul = 0.45, len = 64,
          s1x = 11, s1y = -0.8, s1z = 2.9, s2x = 49, s2y = -0.6, s2z = 2.6,
          tipX = 64, tipY = -1.5 },
  [3] = { px = 38, py = -18, anatAng =  1.66, flareMul = 0.55, len = 39,
          s1x = 10, s1y = -1.2, s1z = 2.7, s2x = 29, s2y = 0.2, s2z = 2.8,
          tipX = 39, tipY = 0.0 },
}

-- Read-only fallbacks for minimal callers (Bestiary dummy, unit tests, shadow buffer)
local DEFAULT_WINGS = {
  { side = -1, tier = 1, baseAng = -0.75, ang = -0.75, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 0.0000, zDepth = 1.0, heat = 0.28, shudder = 0 },
  { side =  1, tier = 1, baseAng =  0.75, ang =  0.75, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 1.0472, zDepth = 1.0, heat = 0.28, shudder = 0 },
  { side = -1, tier = 2, baseAng = -0.40, ang = -0.40, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 2.0944, zDepth = 1.0, heat = 0.28, shudder = 0 },
  { side =  1, tier = 2, baseAng =  0.40, ang =  0.40, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 3.1416, zDepth = 1.0, heat = 0.28, shudder = 0 },
  { side = -1, tier = 3, baseAng =  0.22, ang =  0.22, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 4.1888, zDepth = 1.0, heat = 0.28, shudder = 0 },
  { side =  1, tier = 3, baseAng = -0.22, ang = -0.22, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 5.2360, zDepth = 1.0, heat = 0.28, shudder = 0 },
}

local DEFAULT_SPINE = { gap = 0, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0, cavityHeat = 0.30 }
local DEFAULT_CHAINS = {
  left  = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0 },
  right = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0 },
}
local DEFAULT_EYE = { slitOpen = 0.72, lookX = 0.0, lookY = 0.0, flare = 0.12, crackGlow = 0.0 }

-- Pre-allocated intro & phase-cinematic rig scratch tables (zero per-frame alloc)
local INTRO_WINGS = {
  { side = -1, tier = 1, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 0.0000, zDepth = 1.0, heat = 0.3, shudder = 0 },
  { side =  1, tier = 1, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 1.0472, zDepth = 1.0, heat = 0.3, shudder = 0 },
  { side = -1, tier = 2, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 2.0944, zDepth = 1.0, heat = 0.3, shudder = 0 },
  { side =  1, tier = 2, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 3.1416, zDepth = 1.0, heat = 0.3, shudder = 0 },
  { side = -1, tier = 3, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 4.1888, zDepth = 1.0, heat = 0.3, shudder = 0 },
  { side =  1, tier = 3, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 5.2360, zDepth = 1.0, heat = 0.3, shudder = 0 },
}
local INTRO_SPINE = { gap = 0, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0, cavityHeat = 0.35 }
local INTRO_CHAINS = {
  left  = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0 },
  right = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0 },
}
local INTRO_EYE = { slitOpen = 0.72, lookX = 0.0, lookY = 0.0, flare = 0.12, crackGlow = 0.0 }
local INTRO_GAUNTLETS = {
  left  = { x = -86, y = 20, lift = 4, rot =  0.18, grip = 0.25, heat = 0.6, pose = "CHANNEL", spread = 0.80, curl = 0.18, palmScale = -1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
  right = { x =  86, y = 20, lift = 4, rot = -0.18, grip = 0.25, heat = 0.6, pose = "CHANNEL", spread = 0.80, curl = 0.18, palmScale = -1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
}

local MORPH_WINGS = {
  { side = -1, tier = 1, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 0.0000, zDepth = 1.0, heat = 0.6, shudder = 0 },
  { side =  1, tier = 1, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 1.0472, zDepth = 1.0, heat = 0.6, shudder = 0 },
  { side = -1, tier = 2, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 2.0944, zDepth = 1.0, heat = 0.6, shudder = 0 },
  { side =  1, tier = 2, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 3.1416, zDepth = 1.0, heat = 0.6, shudder = 0 },
  { side = -1, tier = 3, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 4.1888, zDepth = 1.0, heat = 0.6, shudder = 0 },
  { side =  1, tier = 3, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 5.2360, zDepth = 1.0, heat = 0.6, shudder = 0 },
}
local MORPH_SPINE = { gap = 0, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0, cavityHeat = 0.8 }
local MORPH_CHAINS = {
  left  = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0 },
  right = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0 },
}
local MORPH_EYE = { slitOpen = 0.85, lookX = 0.0, lookY = 0.0, flare = 0.6, crackGlow = 0.0 }
local MORPH_GAUNTLETS = {
  left  = { x = -104, y = 14, lift = 12, rot =  0.24, grip = 0.08, heat = 0.95, pose = "CHANNEL", spread = 0.92, curl = 0.12, palmScale = -1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
  right = { x =  104, y = 14, lift = 12, rot = -0.24, grip = 0.08, heat = 0.95, pose = "CHANNEL", spread = 0.92, curl = 0.12, palmScale = -1.0, wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0, rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0, trailIntensity = 0 },
}

-- Reusable tip/chain anchor scratch (zero per-frame alloc)
local WING_TIPS_X = { 0, 0, 0, 0, 0, 0 }
local WING_TIPS_Y = { 0, 0, 0, 0, 0, 0 }

-- ============================================================================
-- 1. Lower Floating Spine (2 Blocks w/ 3D Tops), Tapered Obelisk & Finial
-- ============================================================================
local function drawCavityTop(xOff, yTop, halfW, backW, lipDrop, backRise, pal, gr)
  POLY_TIER[1], POLY_TIER[2] = xOff - halfW, yTop + 2.2
  POLY_TIER[3], POLY_TIER[4] = xOff - backW, yTop - backRise
  POLY_TIER[5], POLY_TIER[6] = xOff + backW, yTop - backRise
  POLY_TIER[7], POLY_TIER[8] = xOff + halfW, yTop + 2.2
  POLY_TIER[9], POLY_TIER[10] = xOff, yTop + lipDrop
  vg.setFillColor(pal.cavityWarm)
  tracePolyN(POLY_TIER, 10)
  vg.fill()
  vg.setStrokeColor(pal.goldDark)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(xOff - backW, yTop - backRise)
  vg.lineTo(xOff + backW, yTop - backRise)
  vg.stroke()
  vg.setStrokeColor(pal.cavityDark)
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(xOff - halfW, yTop + 2.2)
  vg.lineTo(xOff, yTop + lipDrop)
  vg.lineTo(xOff + halfW, yTop + 2.2)
  vg.stroke()
  vg.setStrokeColor(pal.obsInk)
  vg.setLineWidth(1.1)
  tracePolyN(POLY_TIER, 10)
  vg.stroke()
end

local function drawLowerSpineAndObelisk(bob, fc, isVuln, isP2, isP3, pal, gr, sp, hipSway, waistLean, rimFlash)
  local spGap = sp.gap or 0
  local pulse = (sin(fc * (isP3 and 0.22 or 0.12)) + 1) * 0.5
  local glowInt = isVuln and 0 or (isP3 and 1.0 or (isP2 and 0.90 or 0.78))

  vg.push()
  vg.translate(hipSway * 0.65, bob)
  vg.rotate(-waistLean * 0.22)

  -- Thin vertical levitation filament inside opened spine gaps (P2/P3/Cataclysm)
  if not isVuln and spGap > 1.2 then
    vg.push()
    vg.mulAlpha(min(0.85, 0.28 + spGap * 0.08))
    vg.setStrokeColor(pal.circuitGlow)
    vg.setLineWidth(2.6)
    vg.beginPath(); vg.moveTo(0, -21); vg.lineTo(0, 62 + spGap * 1.4); vg.stroke()
    vg.setStrokeColor(pal.circuitCore)
    vg.setLineWidth(1.0); vg.stroke()
    vg.pop()
  end

  -- 1. Detached Obelisk Finial (lowest floating spearhead)
  local finX = (sp.spireX or 0) * 0.5
  local finY = 58 + spGap * 1.4 + (sp.finialLagY or 0)
  POLY_FINIAL[1], POLY_FINIAL[2] = finX - 8.2, finY
  POLY_FINIAL[3], POLY_FINIAL[4] = finX,       finY + 2.8
  POLY_FINIAL[5], POLY_FINIAL[6] = finX + 8.2, finY
  POLY_FINIAL[7], POLY_FINIAL[8] = finX,       finY + 14.2
  POLY_TRI[1], POLY_TRI[2] = finX,       finY + 2.8
  POLY_TRI[3], POLY_TRI[4] = finX + 8.2, finY
  POLY_TRI[5], POLY_TRI[6] = finX,       finY + 14.2
  drawBeveledObsidianSlab(POLY_FINIAL, 8, pal.obsMid, finX - 8, finY, finX + 8, finY + 14, pal, 1.15, nil, nil, 1, 7, nil, nil, rimFlash)
  vg.setFillColor(pal.obsDark)
  tracePolyN(POLY_TRI, 6)
  vg.fill()
  vg.setStrokeColor(pal.goldMid)
  vg.setLineWidth(0.9)
  vg.beginPath(); vg.moveTo(finX, finY + 2.8); vg.lineTo(finX, finY + 13.5); vg.stroke()
  -- Re-stroke top left gold rim cleanly
  vg.setStrokeColor((rimFlash > 0.05) and pal.goldHi or pal.goldMid)
  vg.setLineWidth(1.1)
  tracePolyN(POLY_FINIAL, 8)
  vg.stroke()

  -- 2. Main Tapered Obelisk Body + Central Diamond Gem
  local obX = (sp.spireX or 0) * 0.30
  local obTop = 10 + spGap * 0.90
  local obBot = obTop + 46
  drawCavityTop(obX, obTop, 17.8, 11.2, 6.2, 2.2, pal, gr)

  POLY_CHEST[1], POLY_CHEST[2]   = obX - 20.5, obTop + 2.8
  POLY_CHEST[3], POLY_CHEST[4]   = obX,        obTop + 6.8
  POLY_CHEST[5], POLY_CHEST[6]   = obX + 20.5, obTop + 2.8
  POLY_CHEST[7], POLY_CHEST[8]   = obX + 8.2,  obBot - 2.5
  POLY_CHEST[9], POLY_CHEST[10]  = obX,        obBot
  POLY_CHEST[11], POLY_CHEST[12] = obX - 8.2,  obBot - 2.5
  drawBeveledObsidianSlab(POLY_CHEST, 12, pal.obsMid, obX - 20, obTop + 2, obX + 20, obBot, pal, 1.25, nil, nil, 1, 11, nil, nil, rimFlash)

  -- Right shadowed vertical obelisk facet
  POLY_QUAD[1], POLY_QUAD[2] = obX,        obTop + 7.2
  POLY_QUAD[3], POLY_QUAD[4] = obX + 19.6, obTop + 3.4
  POLY_QUAD[5], POLY_QUAD[6] = obX + 7.6,  obBot - 3.0
  POLY_QUAD[7], POLY_QUAD[8] = obX,        obBot - 0.8
  vg.setFillColor(pal.obsDark)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setStrokeColor(pal.goldDark)
  vg.setLineWidth(0.9)
  vg.beginPath(); vg.moveTo(obX, obTop + 7.2); vg.lineTo(obX, obBot - 1.0); vg.stroke()
  -- Re-stroke outer gold rim over right shadow facet
  vg.setStrokeColor((rimFlash > 0.05) and pal.goldHi or pal.goldMid)
  vg.setLineWidth(1.2)
  tracePolyN(POLY_CHEST, 12)
  vg.stroke()

  -- Symmetric 45°/90° incandescent circuits flanking the obelisk gem
  for sIdx = 1, 2 do
    local s = (sIdx == 1) and -1 or 1
    POLY_SEG[1], POLY_SEG[2] = obX + s * 15.5, obTop + 5.5
    POLY_SEG[3], POLY_SEG[4] = obX + s * 9.2,  obTop + 11.8
    POLY_SEG[5], POLY_SEG[6] = obX + s * 7.0,  obTop + 31.5
    drawCircuitPolyline(POLY_SEG, 6, pal, glowInt, 1.35, not isVuln)
    POLY_SEG[1], POLY_SEG[2] = obX + s * 13.0, obTop + 14.5
    POLY_SEG[3], POLY_SEG[4] = obX + s * 10.8, obTop + 24.5
    drawCircuitPolyline(POLY_SEG, 4, pal, glowInt * 0.82, 1.05, not isVuln)
  end

  -- Iconic faceted central diamond gem
  drawFacetedDiamondGem(obX, obTop + 10.2, 4.5, 7.2, pal, gr, pulse)

  -- 3. Floating Waist Block 2 (lower hexagonal prism)
  local t2X = sp.tier2X or 0
  local t2Y = -4 + spGap * 0.50
  drawCavityTop(t2X, t2Y, 15.5, 9.8, 4.8, 2.0, pal, gr)
  POLY_CHEST[1], POLY_CHEST[2]   = t2X - 15.5, t2Y + 1.5
  POLY_CHEST[3], POLY_CHEST[4]   = t2X,        t2Y + 4.8
  POLY_CHEST[5], POLY_CHEST[6]   = t2X + 15.5, t2Y + 1.5
  POLY_CHEST[7], POLY_CHEST[8]   = t2X + 19.0, t2Y + 8.0
  POLY_CHEST[9], POLY_CHEST[10]  = t2X,        t2Y + 12.6
  POLY_CHEST[11], POLY_CHEST[12] = t2X - 19.0, t2Y + 8.0
  drawBeveledObsidianSlab(POLY_CHEST, 12, pal.obsMid, t2X - 19, t2Y + 1, t2X + 19, t2Y + 13, pal, 1.2, nil, nil, 1, 11, nil, nil, rimFlash)
  -- Glowing central vertical notch + angled side circuits
  POLY_SEG[1], POLY_SEG[2] = t2X, t2Y + 5.2
  POLY_SEG[3], POLY_SEG[4] = t2X, t2Y + 11.6
  drawCircuitPolyline(POLY_SEG, 4, pal, glowInt, 1.35, not isVuln)
  for sIdx = 1, 2 do
    local s = (sIdx == 1) and -1 or 1
    POLY_SEG[1], POLY_SEG[2] = t2X + s * 14.5, t2Y + 7.2
    POLY_SEG[3], POLY_SEG[4] = t2X + s * 9.5,  t2Y + 5.0
    POLY_SEG[5], POLY_SEG[6] = t2X + s * 5.2,  t2Y + 9.2
    drawCircuitPolyline(POLY_SEG, 6, pal, glowInt * 0.85, 1.1, not isVuln)
  end

  -- 4. Floating Waist Block 1 (upper trapezoid prism)
  local t1X = sp.tier1X or 0
  local t1Y = -18 + spGap * 0.20
  drawCavityTop(t1X, t1Y, 19.5, 12.6, 4.4, 2.0, pal, gr)
  POLY_CHEST[1], POLY_CHEST[2]   = t1X - 22.0, t1Y + 1.2
  POLY_CHEST[3], POLY_CHEST[4]   = t1X,        t1Y + 4.2
  POLY_CHEST[5], POLY_CHEST[6]   = t1X + 22.0, t1Y + 1.2
  POLY_CHEST[7], POLY_CHEST[8]   = t1X + 18.5, t1Y + 10.0
  POLY_CHEST[9], POLY_CHEST[10]  = t1X,        t1Y + 13.5
  POLY_CHEST[11], POLY_CHEST[12] = t1X - 18.5, t1Y + 10.0
  drawBeveledObsidianSlab(POLY_CHEST, 12, pal.obsLit, t1X - 22, t1Y + 1, t1X + 22, t1Y + 14, pal, 1.2, nil, nil, 1, 11, nil, nil, rimFlash)
  -- Continuous V/U glowing band echoing reference waist block
  POLY_CIRC10[1], POLY_CIRC10[2] = t1X - 16.5, t1Y + 4.2
  POLY_CIRC10[3], POLY_CIRC10[4] = t1X - 13.0, t1Y + 7.8
  POLY_CIRC10[5], POLY_CIRC10[6] = t1X,        t1Y + 10.8
  POLY_CIRC10[7], POLY_CIRC10[8] = t1X + 13.0, t1Y + 7.8
  POLY_CIRC10[9], POLY_CIRC10[10] = t1X + 16.5, t1Y + 4.2
  drawCircuitPolyline(POLY_CIRC10, 10, pal, glowInt, 1.35, not isVuln)

  -- Subtle cooling steam rising between collapsed blocks when vulnerable
  if isVuln then
    for s = 0, 3 do
      local spf = (fc * 0.045 + s * 0.25) % 1
      vg.setFillColor(218 / 255, 228 / 255, 236 / 255, max(0, (1 - spf) * 0.34))
      vg.fillCircle(sin(fc * 0.1 + s * 2.1) * 14, -4 - spf * 36, 4 + spf * 9, 10)
    end
  end

  vg.pop()
end

-- ============================================================================
-- 2. Hexagonal Chest Torso w/ Glowing V-Chevron & 45° Circuits
-- ============================================================================
local function drawHexChestTorso(bob, fc, isVuln, isP2, isP3, pal, gr, splitPx, rimFlash)
  local y0 = bob
  local sx = splitPx * 0.35
  local glowInt = isVuln and 0 or (isP3 and 1.0 or (isP2 and 0.92 or 0.78))
  local pulse = (sin(fc * (isP3 and 0.22 or 0.12)) + 1) * 0.5

  -- 1. Lower shadowed abdominal chest plane
  POLY_CHEST[1], POLY_CHEST[2]   = -28.5 - sx, -32.0 + y0
  POLY_CHEST[3], POLY_CHEST[4]   = 0,          -24.0 + y0
  POLY_CHEST[5], POLY_CHEST[6]   =  28.5 + sx, -32.0 + y0
  POLY_CHEST[7], POLY_CHEST[8]   =  21.0 + sx * 0.6, -23.5 + y0
  POLY_CHEST[9], POLY_CHEST[10]  = 0,          -19.5 + y0
  POLY_CHEST[11], POLY_CHEST[12] = -21.0 - sx * 0.6, -23.5 + y0
  drawBeveledObsidianSlab(POLY_CHEST, 12, pal.obsDark, -29, -32 + y0, 29, -19 + y0, pal, 1.2, nil, nil, 1, 11, 0, 2.5, rimFlash)

  -- Subtle lower bounce glow only in P2/P3 (no artificial halo in P1)
  if not isVuln and (isP2 or isP3) then
    vg.setFillGradient(setRad(gr.bounce, 0, -25 + y0, 2, 0, -25 + y0, 28 + sx))
    vg.fillEllipse(0, -25 + y0, 28 + sx, 11, 0, 16)
    vg.setFillGradient(nil)
  end

  -- 2. Upper lit hexagonal chest plate (7 verts inside 16-float buffer)
  POLY_CHEST7[1], POLY_CHEST7[2]   = -11.0,      -47.0 + y0
  POLY_CHEST7[3], POLY_CHEST7[4]   =  11.0,      -47.0 + y0
  POLY_CHEST7[5], POLY_CHEST7[6]   =  31.5 + sx, -37.2 + y0
  POLY_CHEST7[7], POLY_CHEST7[8]   =  28.5 + sx, -32.0 + y0
  POLY_CHEST7[9], POLY_CHEST7[10]  =  0,         -24.0 + y0
  POLY_CHEST7[11], POLY_CHEST7[12] = -28.5 - sx, -32.0 + y0
  POLY_CHEST7[13], POLY_CHEST7[14] = -31.5 - sx, -37.2 + y0
  POLY_TRI[1], POLY_TRI[2] = -11.0, -47.0 + y0
  POLY_TRI[3], POLY_TRI[4] = -31.5 - sx, -37.2 + y0
  POLY_TRI[5], POLY_TRI[6] = 0, -33.5 + y0
  drawBeveledObsidianSlab(POLY_CHEST7, 14, pal.obsLit, -32, -47 + y0, 32, -24 + y0, pal, 1.25, POLY_TRI, 6, 13, 1, 0, 2.2, rimFlash)

  -- Right lower chest facet darkening for crisp geometric 3D fold
  POLY_QUAD[1], POLY_QUAD[2] = 0, -33.5 + y0
  POLY_QUAD[3], POLY_QUAD[4] = 30.8 + sx, -36.8 + y0
  POLY_QUAD[5], POLY_QUAD[6] = 28.0 + sx, -32.2 + y0
  POLY_QUAD[7], POLY_QUAD[8] = 0, -24.5 + y0
  vg.push(); vg.mulAlpha(0.32)
  vg.setFillColor(pal.obsInk)
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.pop()

  -- 3. Clavicular neck collar anchoring the obelisk hood
  POLY_QUAD[1], POLY_QUAD[2] = -12.5, -50.2 + y0
  POLY_QUAD[3], POLY_QUAD[4] =  12.5, -50.2 + y0
  POLY_QUAD[5], POLY_QUAD[6] =  10.2, -42.5 + y0
  POLY_QUAD[7], POLY_QUAD[8] = -10.2, -42.5 + y0
  drawBeveledObsidianSlab(POLY_QUAD, 8, pal.obsMid, -13, -50 + y0, 13, -42 + y0, pal, 1.15, nil, nil, 1, 3, 0, 1.5, rimFlash)

  -- 4. Chest 45°/90° incandescent circuits (done AFTER POLY_CHEST7 draw!)
  -- Central V-Chevron
  POLY_CIRC10[1], POLY_CIRC10[2]  = -26.0 - sx, -34.2 + y0
  POLY_CIRC10[3], POLY_CIRC10[4]  = -10.0,      -31.8 + y0
  POLY_CIRC10[5], POLY_CIRC10[6]  =  0,         -24.8 + y0
  POLY_CIRC10[7], POLY_CIRC10[8]  =  10.0,      -31.8 + y0
  POLY_CIRC10[9], POLY_CIRC10[10] =  26.0 + sx, -34.2 + y0
  drawCircuitPolyline(POLY_CIRC10, 10, pal, glowInt + pulse * 0.12, 1.5, not isVuln)

  -- Symmetrical upper shoulder branches + lower rib bars
  for sIdx = 1, 2 do
    local s = (sIdx == 1) and -1 or 1
    POLY_SEG[1], POLY_SEG[2] = s * 6.0,         -45.8 + y0
    POLY_SEG[3], POLY_SEG[4] = s * 6.0,         -41.0 + y0
    POLY_SEG[5], POLY_SEG[6] = s * 15.5,        -36.5 + y0
    POLY_SEG[7], POLY_SEG[8] = s * (24.5 + sx), -37.0 + y0
    drawCircuitPolyline(POLY_SEG, 8, pal, isVuln and 0 or (isP3 and 0.95 or (isP2 and 0.72 or 0.42)), 1.05, isP2 or isP3)

    POLY_SEG[1], POLY_SEG[2] = s * 19.2, -25.2 + y0
    POLY_SEG[3], POLY_SEG[4] = s * 8.5,  -22.2 + y0
    drawCircuitPolyline(POLY_SEG, 4, pal, glowInt * 0.85, 1.15, not isVuln)
  end
  -- Central lower gold ridge
  vg.setStrokeColor(pal.goldDark); vg.setLineWidth(1.0)
  vg.beginPath(); vg.moveTo(0, -24.2 + y0); vg.lineTo(0, -19.8 + y0); vg.stroke()
end

-- ============================================================================
-- 3. Obelisk Hood + Asymmetric Porcelain Mask + Diamond Slit Eye
-- ============================================================================
local function drawReliquaryHead(_e, bob, fc, isVuln, isP2, isP3, isWindup, isChanneling, pal, gr, headTilt, eye, rimFlash)
  vg.push()
  vg.translate(0, -48 + bob)
  vg.rotate(headTilt)

  -- Subtle rising sparks above crown in P2/P3
  if not isVuln and (isP2 or isP3) then
    local nS = isP3 and 4 or 2
    for s = 0, nS - 1 do
      local spf = (fc * 0.042 + s / nS) % 1
      vg.setFillColor(isP3 and pal.circuitCore or pal.circuitHot)
      vg.push(); vg.mulAlpha(max(0, (1 - spf) * 0.65))
      vg.fillCircle(sin(fc * 0.14 + s * 1.9) * 8, -51 - spf * 26, max(0.7, 1.9 * (1 - spf)), 6)
      vg.pop()
    end
  end

  -- 1. Two-plane obsidian obelisk hood (solid faceted planes sharpen crease & save 26 shader binds/frame)
  POLY_TIER[1], POLY_TIER[2]   = 0.0,   -50.0
  POLY_TIER[3], POLY_TIER[4]   = -10.5, -39.0
  POLY_TIER[5], POLY_TIER[6]   = -17.5,  -8.5
  POLY_TIER[7], POLY_TIER[8]   =  -7.5,  -3.0
  POLY_TIER[9], POLY_TIER[10]  = 0.0,     2.0
  drawBeveledObsidianSlab(POLY_TIER, 10, pal.obsLit, -18, -50, 0, 2, pal, 1.3, nil, nil, 3, 1, -0.8, 2.0, rimFlash)

  POLY_TIER[1], POLY_TIER[2]   = 0.0,   -50.0
  POLY_TIER[3], POLY_TIER[4]   =  10.5, -39.0
  POLY_TIER[5], POLY_TIER[6]   =  17.5,  -8.5
  POLY_TIER[7], POLY_TIER[8]   =   7.5,  -3.0
  POLY_TIER[9], POLY_TIER[10]  = 0.0,     2.0
  drawBeveledObsidianSlab(POLY_TIER, 10, pal.obsDark, 0, -50, 18, 2, pal, 1.3, nil, nil, nil, nil, 0.8, 2.0, rimFlash)

  -- Central vertical crown ridge & chin notch + flared collar gold filigree
  vg.setStrokeColor(pal.goldLit); vg.setLineWidth(1.25)
  vg.beginPath(); vg.moveTo(0, -49.5); vg.lineTo(0, -33.0); vg.stroke()
  vg.beginPath(); vg.moveTo(0, -4.5);  vg.lineTo(0,   1.8); vg.stroke()
  for sIdx = 1, 2 do
    local s = (sIdx == 1) and -1 or 1
    POLY_SEG[1], POLY_SEG[2] = s * 14.5, -9.2
    POLY_SEG[3], POLY_SEG[4] = s * 10.5, -12.2
    POLY_SEG[5], POLY_SEG[6] = s *  8.5, -6.4
    POLY_SEG[7], POLY_SEG[8] = s *  2.5, -2.4
    drawCircuitPolyline(POLY_SEG, 8, pal, isVuln and 0 or (isP3 and 0.90 or (isP2 and 0.65 or 0.35)), 1.0, isP3)
  end

  -- 2. Iconic Asymmetric Ivory Porcelain Mask (top diagonal slopes higher on right!)
  POLY_MASK[1], POLY_MASK[2]   =   6.6, -37.0
  POLY_MASK[3], POLY_MASK[4]   =  10.2, -21.5
  POLY_MASK[5], POLY_MASK[6]   =   5.8,  -8.5
  POLY_MASK[7], POLY_MASK[8]   =   0.0,  -4.5
  POLY_MASK[9], POLY_MASK[10]  =  -6.0,  -8.8
  POLY_MASK[11], POLY_MASK[12] = -10.0, -22.5
  drawPorcelainSegment(POLY_MASK, 12, gr, -10, -37, 10, -4.5, pal, 1.35, 11, 1, rimFlash)

  -- Subtle right-side sculpted shade bevel on mask
  POLY_QUAD[1], POLY_QUAD[2] = 1.6, -33.5
  POLY_QUAD[3], POLY_QUAD[4] = 6.6, -37.0
  POLY_QUAD[5], POLY_QUAD[6] = 10.2, -21.5
  POLY_QUAD[7], POLY_QUAD[8] = 5.8, -8.5
  vg.push(); vg.mulAlpha(0.28)
  vg.setFillColor(pal.porcelainShade)
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.pop()
  -- Re-stroke clean sepia rim
  vg.setStrokeColor((rimFlash > 0.05) and pal.goldHi or pal.porcelainInk)
  vg.setLineWidth(1.3)
  tracePolyN(POLY_MASK, 12); vg.stroke()

  -- Two fine vertical cheek grooves (glow faintly in P3!)
  local crackG = eye.crackGlow or 0
  vg.setStrokeColor((not isVuln and crackG > 0.05) and pal.circuitGlow or pal.porcelainShade)
  vg.setLineWidth((not isVuln and crackG > 0.05) and 1.15 or 1.0)
  vg.beginPath()
  vg.moveTo(-4.6, -15.5); vg.lineTo(-3.8, -8.8)
  vg.moveTo( 4.8, -15.5); vg.lineTo( 4.0, -8.8)
  vg.stroke()

  -- 3. Vertical Diamond Eye Slit centered at (0, -21.5)
  local eyeX, eyeY = 0.0, -21.5
  local openAmt = clamp01(eye.slitOpen or (isVuln and 0.45 or 0.72))
  local fl = (isWindup or isChanneling) and max(0.55, eye.flare or 0) or (eye.flare or 0)
  local lx = max(-1, min(1, eye.lookX or 0)) * 1.1
  local ly = max(-1, min(1, eye.lookY or 0)) * 1.6

  -- Outer dark rust-crimson diamond socket
  vg.setFillColor(pal.eyeRim)
  vg.beginPath()
  vg.moveTo(eyeX, eyeY - 10.2); vg.lineTo(eyeX + 3.7, eyeY)
  vg.lineTo(eyeX, eyeY + 10.2); vg.lineTo(eyeX - 3.7, eyeY)
  vg.closePath(); vg.fill()
  vg.setStrokeColor(pal.porcelainInk); vg.setLineWidth(1.0); vg.stroke()

  -- Mid glowing amber iris diamond (solid high-contrast fill avoids tiny 2.75px radial shader bind)
  local irx = 2.75 * (0.85 + 0.15 * openAmt)
  local iry = 8.2
  vg.setFillColor((fl > 0.45) and pal.eyeHot or pal.eyeGlow)
  vg.beginPath()
  vg.moveTo(eyeX, eyeY - iry); vg.lineTo(eyeX + irx, eyeY)
  vg.lineTo(eyeX, eyeY + iry); vg.lineTo(eyeX - irx, eyeY)
  vg.closePath(); vg.fill()

  -- Sharp vertical cream-white core (analytically clamped inside diamond slit)
  if not isVuln then
    local crx = min(2.1, 1.15 + fl * 0.42)
    local cry = min(7.2, 5.0 + fl * 1.1)
    local cx, cy = eyeX + lx * 0.85, eyeY + ly * 0.85
    vg.setFillColor(pal.eyeCore)
    vg.beginPath()
    vg.moveTo(cx, cy - cry); vg.lineTo(cx + crx, cy)
    vg.lineTo(cx, cy + cry); vg.lineTo(cx - crx, cy)
    vg.closePath(); vg.fill()
  end

  vg.pop()
end

-- ============================================================================
-- 4. Six Geometric Floating Wings (12 Gold Pyramid Studs) + Double-Pendulum Chains
-- ============================================================================
local function drawSingleWing(wx, wy, rotWorld, sideScaleY, tier, def, pal, gr, fc, idx, isVuln, isP2, isP3, wHeat, rimFlash)
  -- Local blade geometry extends along +X from root (architectural trapezoidal silhouette)
  if tier == 1 then
    POLY_WING[1], POLY_WING[2]  = 2,  -8.5
    POLY_WING[3], POLY_WING[4]  = 14, -10.5
    POLY_WING[5], POLY_WING[6]  = 76, -1.8
    POLY_WING[7], POLY_WING[8]  = 58,  9.8
    POLY_WING[9], POLY_WING[10] = 6,   8.2
    POLY_TRI[1], POLY_TRI[2] = 2, -8.5; POLY_TRI[3], POLY_TRI[4] = 76, -1.8; POLY_TRI[5], POLY_TRI[6] = 28, 0.5
  elseif tier == 2 then
    POLY_WING[1], POLY_WING[2]  = 2,  -7.5
    POLY_WING[3], POLY_WING[4]  = 42, -9.2
    POLY_WING[5], POLY_WING[6]  = 64, -1.5
    POLY_WING[7], POLY_WING[8]  = 48,  8.6
    POLY_WING[9], POLY_WING[10] = 4,   7.2
    POLY_TRI[1], POLY_TRI[2] = 2, -7.5; POLY_TRI[3], POLY_TRI[4] = 64, -1.5; POLY_TRI[5], POLY_TRI[6] = 24, 0.5
  else
    POLY_WING[1], POLY_WING[2]  = 2,  -6.8
    POLY_WING[3], POLY_WING[4]  = 16, -8.2
    POLY_WING[5], POLY_WING[6]  = 39,  0.0
    POLY_WING[7], POLY_WING[8]  = 22,  8.0
    POLY_WING[9], POLY_WING[10] = 2,   6.2
    POLY_TRI[1], POLY_TRI[2] = 2, -6.8; POLY_TRI[3], POLY_TRI[4] = 39, 0.0; POLY_TRI[5], POLY_TRI[6] = 16, 0.5
  end

  local isHot = (not isVuln) and (isP2 or isP3 or wHeat > 0.62)
  local circInt = isVuln and 0 or (isP3 and 0.98 or (isP2 and 0.78 or 0.36))

  vg.push()
  vg.translate(wx, wy)
  vg.rotate(rotWorld)
  if sideScaleY < 0 then vg.scale(1, -1) end

  drawBeveledObsidianSlab(POLY_WING, 10, (tier == 3) and pal.obsDark or pal.obsMid,
    0, -10.5, def.len, 9.8, pal, 1.2, POLY_TRI, 6, 3, 5, nil, nil, rimFlash)

  -- Geometric 45°/90° internal filigree rails linking the 2 studs
  if tier == 1 then
    POLY_SEG[1], POLY_SEG[2] = 14, -1.5; POLY_SEG[3], POLY_SEG[4] = 24, -4.5
    POLY_SEG[5], POLY_SEG[6] = 44, -4.5; POLY_SEG[7], POLY_SEG[8] = 56, -0.2
    drawCircuitPolyline(POLY_SEG, 8, pal, circInt, 1.05, isHot)
    POLY_SEG[1], POLY_SEG[2] = 15,  2.2; POLY_SEG[3], POLY_SEG[4] = 28,  4.8
    POLY_SEG[5], POLY_SEG[6] = 46,  4.5; POLY_SEG[7], POLY_SEG[8] = 57,  1.2
    drawCircuitPolyline(POLY_SEG, 8, pal, circInt * 0.85, 0.95, isHot)
  elseif tier == 2 then
    POLY_SEG[1], POLY_SEG[2] = 13, -1.0; POLY_SEG[3], POLY_SEG[4] = 22, -3.8
    POLY_SEG[5], POLY_SEG[6] = 38, -3.5; POLY_SEG[7], POLY_SEG[8] = 46, -0.2
    drawCircuitPolyline(POLY_SEG, 8, pal, circInt, 1.0, isHot)
    POLY_SEG[1], POLY_SEG[2] = 14,  2.2; POLY_SEG[3], POLY_SEG[4] = 28,  4.2
    POLY_SEG[5], POLY_SEG[6] = 43,  1.5
    drawCircuitPolyline(POLY_SEG, 6, pal, circInt * 0.82, 0.95, isHot)
  else
    POLY_SEG[1], POLY_SEG[2] = 11, -1.8; POLY_SEG[3], POLY_SEG[4] = 17, -4.2
    POLY_SEG[5], POLY_SEG[6] = 28, -0.4
    drawCircuitPolyline(POLY_SEG, 6, pal, circInt, 1.0, isHot)
    POLY_SEG[1], POLY_SEG[2] = 11,  2.0; POLY_SEG[3], POLY_SEG[4] = 18,  4.0
    POLY_SEG[5], POLY_SEG[6] = 27,  0.8
    drawCircuitPolyline(POLY_SEG, 6, pal, circInt * 0.82, 0.95, isHot)
  end

  vg.pop()

  -- Draw the 2 gold pyramid studs in body space so top-left key light stays uniform across both sides!
  local cr, sr = cos(rotWorld), sin(rotWorld)
  local glowAmt = (isHot and (isP3 and 0.9 or (isP2 and 0.55 or 0))) or 0
  local s1x = wx + def.s1x * cr - (def.s1y * sideScaleY) * sr
  local s1y = wy + def.s1x * sr + (def.s1y * sideScaleY) * cr
  local s2x = wx + def.s2x * cr - (def.s2y * sideScaleY) * sr
  local s2y = wy + def.s2x * sr + (def.s2y * sideScaleY) * cr
  drawGoldPyramidStud(s1x, s1y, def.s1z, pal, glowAmt)
  drawGoldPyramidStud(s2x, s2y, def.s2z, pal, glowAmt)

  -- Store exact transformed blade tip (used for P3 arcs and W3 chain anchors)
  WING_TIPS_X[idx] = wx + def.tipX * cr - (def.tipY * sideScaleY) * sr
  WING_TIPS_Y[idx] = wy + def.tipX * sr + (def.tipY * sideScaleY) * cr
end

local function drawWingsAndChainsPass(bob, fc, isVuln, isP2, isP3, isCataclysm, pal, gr, wings, chains, waistLean, shrug, rimFlash, passMode)
  local wList = (wings and #wings == 6) and wings or DEFAULT_WINGS

  for i = 1, 6 do
    local w = wList[i]
    local side = w.side or ((i % 2 == 1) and -1 or 1)
    local tier = w.tier or (math.ceil(i / 2))
    local def = WING_DEFS[tier]
    local zD = w.zDepth
    if zD == nil then zD = 1.0 end
    local isBehind = (zD < 0)
    local spin = clamp01(w.spinMix or 0)
    local flare = w.flare or 0
    local dist = w.dist or 0
    local elev = w.elev or 0
    local shudder = w.shudder or 0

    -- Compute exact world-body anatomical root & rotation
    local rotLocal = def.anatAng - flare * def.flareMul
    if isCataclysm then
      local breath = sin(fc * 0.14 + tier * 0.8) * 0.05
      dist = dist + (tier == 2 and 14 or 10)
      local cOff = (tier == 1 and 0.16 or (tier == 2 and 0.08 or 0.28))
      rotLocal = def.anatAng - cOff + breath
    end
    local shX = side * def.px + side * cos(def.anatAng) * dist
    local shY = def.py + bob + shrug * (tier == 1 and 0.60 or (tier == 2 and 0.55 or 0.40)) + elev + sin(def.anatAng) * dist
    local rotWorld = (side == 1) and rotLocal or (PI - rotLocal)
    local scaleY = side
    if shudder > 0.02 then
      shX = shX + sin(fc * 1.9 + i * 1.3) * shudder * 1.3
      shY = shY + cos(fc * 2.3 + i * 1.7) * shudder * 1.1
    end

    -- Blend smoothly to radial pinwheel orbit during WINDUP_WHIRL (shortest angular delta!)
    if not isCataclysm and spin > 0.01 then
      local oAng = w.orbitAng or ((i - 1) * (TAU / 6))
      local orbR = 92 + dist
      local orbX = cos(oAng) * orbR
      local orbY = -8 + bob + sin(oAng) * (34 + dist * 0.35)
      local orbRot = oAng + PI * 0.5
      local diff = ((orbRot - rotWorld + PI) % TAU) - PI
      shX = shX + (orbX - shX) * spin
      shY = shY + (orbY - shY) * spin
      rotWorld = rotWorld + diff * spin
      if spin > 0.5 then scaleY = 1 end
    end

    local shouldDraw = (passMode == "behind" and isBehind) or (passMode == "front" and not isBehind)
    if shouldDraw then
      drawSingleWing(shX, shY, rotWorld, scaleY, tier, def, pal, gr, fc, i, isVuln, isP2, isP3, w.heat or 0.28, rimFlash)
    else
      -- Keep W3 tips accurate even if ever placed behind
      local cr, sr = cos(rotWorld), sin(rotWorld)
      WING_TIPS_X[i] = shX + def.tipX * cr - (def.tipY * scaleY) * sr
      WING_TIPS_Y[i] = shY + def.tipX * sr + (def.tipY * scaleY) * cr
    end
  end

  if passMode == "front" then
    -- Subtle curved seraphic halo arcs ONLY during CATACLYSM (keeps P3 free of competing triangles)
    if not isVuln and isCataclysm then
      local cyArc = -18 + bob
      local rArc = 96
      vg.push()
      vg.mulAlpha(0.38)
      vg.setStrokeColor(pal.circuitHot)
      vg.setLineWidth(1.25)
      vg.beginPath(); vg.arc(0, cyArc, rArc, -0.88, 0.36, false, 24); vg.stroke()
      vg.beginPath(); vg.arc(0, cyArc, rArc, PI - 0.36, PI + 0.88, false, 24); vg.stroke()
      vg.pop()
    end

    -- Exact-anchored gold diamond chains hanging from W3L (#5) & W3R (#6) tips!
    local chSet = (chains and chains.left and chains.right) and chains or DEFAULT_CHAINS
    local cl, cr = chSet.left, chSet.right
    drawDiamondChain(WING_TIPS_X[5], WING_TIPS_Y[5], (cl.ang1 or 0) - waistLean, (cl.ang2 or 0) - waistLean, 7, cl.slack or 0, pal, gr)
    drawDiamondChain(WING_TIPS_X[6], WING_TIPS_Y[6], (cr.ang1 or 0) - waistLean, (cr.ang2 or 0) - waistLean, 7, cr.slack or 0, pal, gr)
  end
end

M.BODY_PARTS = {
  drawLowerSpineAndObelisk = drawLowerSpineAndObelisk,
  drawHexChestTorso = drawHexChestTorso,
  drawReliquaryHead = drawReliquaryHead,
  drawWingsAndChainsPass = drawWingsAndChainsPass,
  DEFAULT_SPINE = DEFAULT_SPINE,
  DEFAULT_CHAINS = DEFAULT_CHAINS,
  DEFAULT_EYE = DEFAULT_EYE,
  DEFAULT_WINGS = DEFAULT_WINGS,
}
intro.bindParts(M.BODY_PARTS)

-- ============================================================================
-- 5. 4-Act Spawn Intro Cinematic (Reliquary Ascent + Wing Fanning)
-- ============================================================================
local function setIntroWings(flare, dist, elev, heat)
  for i = 1, 6 do
    local w = INTRO_WINGS[i]
    w.flare, w.dist, w.elev, w.spinMix, w.zDepth, w.heat, w.shudder = flare, dist, elev, 0, 1.0, heat, 0
  end
end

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
    vg.setStrokeColor(pal.goldLit); vg.setLineWidth(2.0)
    for c = 0, 7 do
      local ca = (c * TAU) / 8
      vg.beginPath(); vg.moveTo(cos(ca) * calderaR * 0.45, sin(ca) * calderaR * 0.45)
      vg.lineTo(cos(ca) * calderaR * 0.94, sin(ca) * calderaR * 0.94); vg.stroke()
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
    setIntroWings(-0.38, -6, 10, 0.25)
    vg.clip(function()
      vg.fillRect(-300, -380, 600, 380 + CALDERA_Y)
      vg.fillEllipse(0, CALDERA_Y, R * 1.95, (R * 1.95) * 0.42, 0, 32)
    end, function()
      vg.push(); vg.translate(0, riseY)
      drawLowerSpineAndObelisk(0, fc, act2Prog < 0.35, false, false, pal, gr, DEFAULT_SPINE, 0, 0, 0)
      drawHexChestTorso(0, fc, act2Prog < 0.35, false, false, pal, gr, 0, 0)
      drawReliquaryHead(e, 0, fc, act2Prog < 0.45, false, false, false, false, pal, gr, 0, DEFAULT_EYE, 0)
      drawWingsAndChainsPass(0, fc, act2Prog < 0.35, false, false, false, pal, gr, INTRO_WINGS, DEFAULT_CHAINS, 0, 0, 0, "front")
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
    local fanEase = sin(act3Prog * PI * 0.5)
    setIntroWings(-0.38 * (1 - fanEase), -6 * (1 - fanEase), 10 * (1 - fanEase), 0.35 + fanEase * 0.35)
    worldFx.drawShadow(e, bob, false, false, false)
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
          vg.setStrokeColor(pal.goldMid); vg.setLineWidth(2.0); vg.strokeCircle(ox, oy, o.radius or 17, 18)
          vg.setFillColor("#f39c12"); vg.fillCircle(ox, oy, (o.radius or 17) * 0.48, 14)
        end
      end
    end
    drawLowerSpineAndObelisk(bob, fc, false, false, false, pal, gr, DEFAULT_SPINE, 0, 0, 0)
    drawHexChestTorso(bob, fc, false, false, false, pal, gr, 0, 0)
    drawReliquaryHead(e, bob, fc, false, false, false, false, true, pal, gr, 0, DEFAULT_EYE, 0)
    drawWingsAndChainsPass(bob, fc, false, false, false, false, pal, gr, INTRO_WINGS, DEFAULT_CHAINS, 0, 0, 0, "front")
    -- Smoothly materialize floating porcelain hands in final 35% of Act 3
    if act3Prog > 0.65 then
      local handAlpha = clamp01((act3Prog - 0.65) / 0.35)
      local gl, grh = INTRO_GAUNTLETS.left, INTRO_GAUNTLETS.right
      gl.x, gl.y, gl.lift, gl.rot, gl.grip, gl.heat = -86, 20, 4,  0.18, 0.22, 0.55 + handAlpha * 0.15
      grh.x, grh.y, grh.lift, grh.rot, grh.grip, grh.heat = 86, 20, 4, -0.18, 0.22, 0.55 + handAlpha * 0.15
      gl.pose, gl.spread, gl.curl, gl.palmScale, gl.wristLagX, gl.wristLagY = "CHANNEL", 0.82, 0.18, -1.0, 2.5 * (1 - handAlpha), 0
      grh.pose, grh.spread, grh.curl, grh.palmScale, grh.wristLagX, grh.wristLagY = "CHANNEL", 0.82, 0.18, -1.0, -2.5 * (1 - handAlpha), 0
      vg.push()
      vg.mulAlpha(handAlpha)
      hands.drawFloatingPorcelainHands(e, bob, fc, false, false, false, false, handAlpha * 0.35, INTRO_GAUNTLETS)
      vg.pop()
    end
    return
  end

  -- Act 4 (0.80 .. 1.00): Raise porcelain fists -> rapid slam synced to roar (p = 0.93) -> hold w/ flash -> settle to reference pose
  local act4Prog = (progress - 0.80) / 0.20
  local bob = sin(fc * 0.08) * 3
  local gl, grh = INTRO_GAUNTLETS.left, INTRO_GAUNTLETS.right
  local flareAmt, spineGap, chainAng, sqX, sqY, flashAlpha, eyeFlare = 0, 0, 0, 1.0, 1.0, 0, 0.2

  if act4Prog < 0.55 then
    local u = sin((act4Prog / 0.55) * PI * 0.5)
    flareAmt = u * 0.48
    spineGap = u * 4.2
    chainAng = u * 0.12
    eyeFlare = 0.35 + u * 0.65
    gl.x, gl.y, gl.lift, gl.rot, gl.grip, gl.heat = -(86 + 18 * u), 20 - 16 * u, 4 + 26 * u,  (0.18 + 0.14 * u), 0.95, 0.85
    grh.x, grh.y, grh.lift, grh.rot, grh.grip, grh.heat = (86 + 18 * u), 20 - 16 * u, 4 + 26 * u, -(0.18 + 0.14 * u), 0.95, 0.85
    gl.pose, gl.spread, gl.curl, gl.palmScale, gl.wristLagX, gl.wristLagY = "FIST", 0.16, 0.90, 1.0, 0, 3.5 * (1 - u)
    grh.pose, grh.spread, grh.curl, grh.palmScale, grh.wristLagX, grh.wristLagY = "FIST", 0.16, 0.90, 1.0, 0, 3.5 * (1 - u)
  elseif act4Prog < 0.68 then
    local s = (act4Prog - 0.55) / 0.13
    local s2 = s * s
    flareAmt = 0.48 - s2 * 0.62
    spineGap = 4.2 * (1 - s2 * 0.7)
    chainAng = 0.38 * s2
    sqX, sqY = 1.0 + 0.14 * s2, 1.0 - 0.14 * s2
    eyeFlare = 1.0
    gl.x, gl.y, gl.lift, gl.rot, gl.grip, gl.heat = -(104 - 22 * s2), 4 + 38 * s2, 30 - 44 * s2,  (0.32 - 0.14 * s2), 1.0, 1.0
    grh.x, grh.y, grh.lift, grh.rot, grh.grip, grh.heat = (104 - 22 * s2), 4 + 38 * s2, 30 - 44 * s2, -(0.32 - 0.14 * s2), 1.0, 1.0
    gl.pose, gl.spread, gl.curl, gl.palmScale, gl.wristLagX, gl.wristLagY = "FIST", 0.14, 0.92, 1.0, 0, -5.0 * s
    grh.pose, grh.spread, grh.curl, grh.palmScale, grh.wristLagX, grh.wristLagY = "FIST", 0.14, 0.92, 1.0, 0, -5.0 * s
    flashAlpha = s2 * 0.65
  elseif act4Prog < 0.86 then
    local h = (act4Prog - 0.68) / 0.18
    flareAmt = -0.14 * (1 - h * 0.4)
    spineGap = 1.2 * (1 - h)
    chainAng = 0.38 * (1 - h * 0.65)
    sqX, sqY = 1.0 + 0.14 * (1 - h), 1.0 - 0.14 * (1 - h)
    eyeFlare = 1.0 - h * 0.35
    gl.x, gl.y, gl.lift, gl.rot, gl.grip, gl.heat = -82, 42, -14,  0.18, 1.0, 1.0
    grh.x, grh.y, grh.lift, grh.rot, grh.grip, grh.heat = 82, 42, -14, -0.18, 1.0, 1.0
    gl.pose, gl.spread, gl.curl, gl.palmScale, gl.wristLagX, gl.wristLagY = "FIST", 0.14, 0.92, 1.0, 0, -1.5 * (1 - h)
    grh.pose, grh.spread, grh.curl, grh.palmScale, grh.wristLagX, grh.wristLagY = "FIST", 0.14, 0.92, 1.0, 0, -1.5 * (1 - h)
    flashAlpha = 0.88 * (1 - h * 0.72)
  else
    local st = (act4Prog - 0.86) / 0.14
    local ease = st * st * (3 - 2 * st)
    flareAmt = -0.08 * (1 - ease)
    spineGap = 0
    chainAng = 0.13 * (1 - ease)
    eyeFlare = 0.65 * (1 - ease) + 0.15 * ease
    gl.x, gl.y, gl.lift, gl.rot, gl.grip, gl.heat = -82 + 6 * ease, 42 - 12 * ease, -14 + 10 * ease,  0.18 - 0.06 * ease, 1.0 - 0.84 * ease, 1.0 - 0.70 * ease
    grh.x, grh.y, grh.lift, grh.rot, grh.grip, grh.heat = 82 + 2 * ease, 42 - 20 * ease, -14 + 24 * ease, -0.18, 1.0 - 0.58 * ease, 1.0 - 0.58 * ease
    gl.pose, gl.spread, gl.curl, gl.palmScale, gl.wristLagX, gl.wristLagY = (ease > 0.35) and "DORSAL" or "FIST", 0.14 + 0.54 * ease, 0.92 - 0.70 * ease, 1.0, 0, 0
    grh.pose, grh.spread, grh.curl, grh.palmScale, grh.wristLagX, grh.wristLagY = (ease > 0.35) and "PALM_UP" or "FIST", 0.14 + 0.42 * ease, 0.92 - 0.58 * ease, -1.0, 0, 0
    flashAlpha = 0.24 * (1 - ease)
  end

  setIntroWings(flareAmt, max(0, flareAmt) * 12, 0, 0.72 + eyeFlare * 0.28)
  INTRO_SPINE.gap = spineGap
  INTRO_CHAINS.left.ang1, INTRO_CHAINS.left.ang2 = -chainAng, -chainAng * 1.15
  INTRO_CHAINS.right.ang1, INTRO_CHAINS.right.ang2 = chainAng, chainAng * 1.15
  INTRO_EYE.slitOpen = 0.72 + 0.28 * eyeFlare
  INTRO_EYE.flare = eyeFlare

  worldFx.drawShadow(e, bob, false, false, false)
  hands.drawHandGroundShadows(e, bob, false, false, false, INTRO_GAUNTLETS)
  worldFx.drawLitocistos(e, bob, fc, false, false)

  vg.push()
  if sqX ~= 1.0 or sqY ~= 1.0 then
    vg.translate(0, 42); vg.scale(sqX, sqY); vg.translate(0, -42)
  end
  drawLowerSpineAndObelisk(bob, fc, false, false, false, pal, gr, INTRO_SPINE, 0, 0, 0)
  drawHexChestTorso(bob, fc, false, false, false, pal, gr, 0, 0)
  drawReliquaryHead(e, bob, fc, false, false, false, act4Prog < 0.65, false, pal, gr, 0, INTRO_EYE, 0)
  drawWingsAndChainsPass(bob, fc, false, false, false, false, pal, gr, INTRO_WINGS, INTRO_CHAINS, 0, 0, 0, "front")
  vg.pop()

  if act4Prog >= 0.70 then
    local sp = (act4Prog - 0.70) / 0.30
    vg.push(); vg.translate(0, CALDERA_Y); vg.scale(1, 0.42)
    vg.setStrokeColor(1, 234 / 255, 167 / 255, max(0, 1 - sp) * 0.95); vg.setLineWidth(max(1, 7 * (1 - sp * 0.5)))
    vg.strokeCircle(0, 0, sp * 350, 48); vg.pop()
  end

  if flashAlpha > 0.05 then
    local fR = 26 + (1 - flashAlpha) * 24
    local fyL = gl.y + 12 + bob - gl.lift
    local fyR = grh.y + 12 + bob - grh.lift
    vg.push()
    vg.mulAlpha(flashAlpha * 0.42)
    vg.setFillColor(pal.circuitGlow)
    vg.fillEllipse(gl.x, fyL, fR, fR * 0.50, 0, 16)
    vg.fillEllipse(grh.x, fyR, fR, fR * 0.50, 0, 16)
    vg.pop()
    vg.push()
    vg.mulAlpha(flashAlpha * 0.78)
    vg.setFillColor(pal.circuitCore)
    vg.fillEllipse(gl.x, fyL, fR * 0.56, fR * 0.28, 0, 14)
    vg.fillEllipse(grh.x, fyR, fR * 0.56, fR * 0.28, 0, 14)
    vg.pop()
  end

  hands.drawFloatingPorcelainHands(e, bob, fc, false, false, false, act4Prog < 0.65, flashAlpha * 0.5, INTRO_GAUNTLETS)
end

-- ============================================================================
-- 7. Master Entry Point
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
  local isEnraged = (not not e.isEnraged) or (targetPhase >= 2 and morph > 0.35)
  local isP3 = (not not e.isPhase3) or (targetPhase == 3 and morph > 0.35)
  local isWindup = (st:sub(1, 6) == "WINDUP" or st == "SKID_TURN")
  local isCataclysm = (st == "WINDUP_CATACLYSM" or st == "CHANNELING_CATACLYSM")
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
  local headTilt = e.headTilt or (waistLean * 0.45)
  local rimFlash = e.rimFlash or 0
  local sp = e.spine or DEFAULT_SPINE
  local eye = e.eye or DEFAULT_EYE
  local rigWings = e.wings
  local rigChains = e.chains
  local overrideGauntlets = nil

  -- Full-rig bossPhaseCinematic metamorphosis (update() is paused during cinematic)
  if pc and morph > 0.01 then
    local swell = sin(morph * PI)
    bob = bob - 6.0 * swell
    rimFlash = max(rimFlash, swell * 0.75)
    local baseGap = (targetPhase == 3) and (3.4 + 2.6 * morph) or (3.4 * morph)
    MORPH_SPINE.gap = baseGap + swell * 4.2
    MORPH_SPINE.tier1X = sin(fc * 0.35) * swell * 1.8
    MORPH_SPINE.tier2X = -sin(fc * 0.35) * swell * 2.2
    MORPH_SPINE.spireX = 0
    MORPH_SPINE.finialLagY = -swell * 3.5
    MORPH_SPINE.cavityHeat = (targetPhase == 3) and 1.0 or (0.55 + 0.45 * morph)
    sp = MORPH_SPINE

    local cFlare = 0.36 * swell
    MORPH_CHAINS.left.ang1, MORPH_CHAINS.left.ang2 = -cFlare, -cFlare * 1.18
    MORPH_CHAINS.right.ang1, MORPH_CHAINS.right.ang2 = cFlare, cFlare * 1.18
    rigChains = MORPH_CHAINS

    MORPH_EYE.slitOpen = 0.72 + 0.28 * swell
    MORPH_EYE.lookX = max(-1, min(1, e.eyeLookX or 0))
    MORPH_EYE.lookY = max(-1, min(1, e.eyeLookY or 0))
    MORPH_EYE.flare = 0.25 + 0.75 * swell
    MORPH_EYE.crackGlow = (targetPhase == 3) and clamp01((morph - 0.25) / 0.55) or 0.0
    eye = MORPH_EYE

    local pFlare = (targetPhase == 3 and 0.34 or 0.16) * morph + swell * 0.42
    local pDist = (targetPhase == 3 and 7 or 3) * morph + swell * 12
    for i = 1, 6 do
      local mw = MORPH_WINGS[i]
      mw.flare = pFlare
      mw.dist = pDist
      mw.elev = -swell * 4
      mw.spinMix = 0
      mw.zDepth = 1.0
      mw.heat = 0.65 + 0.35 * morph
      mw.shudder = swell * 0.95
    end
    rigWings = MORPH_WINGS

    local ml, mr = MORPH_GAUNTLETS.left, MORPH_GAUNTLETS.right
    ml.x, ml.y, ml.lift, ml.rot, ml.heat = -(88 + 20 * swell), 22 - 10 * swell, 8 + 14 * swell,  (0.18 + 0.14 * swell), 0.75 + 0.25 * morph
    mr.x, mr.y, mr.lift, mr.rot, mr.heat =  (88 + 20 * swell), 22 - 10 * swell, 8 + 14 * swell, -(0.18 + 0.14 * swell), 0.75 + 0.25 * morph
    ml.wristLagX, ml.wristLagY = -3.0 * swell, 2.0 * swell
    mr.wristLagX, mr.wristLagY =  3.0 * swell, 2.0 * swell
    overrideGauntlets = MORPH_GAUNTLETS
    isWindup = isWindup or (swell > 0.15)
  end

  -- World-space overlays ONLY when rendering inside a real world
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
    hands.drawHandGroundShadows(e, bob, isVuln, isEnraged, isP3, overrideGauntlets)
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
    vg.setFillGradient(setRad(mGrad, 0, -18 + bob, 15, 0, -18 + bob, mR))
    vg.fillCircle(0, -18 + bob, mR, 36); vg.setFillGradient(nil); vg.pop()
  end

  -- 1. Rear spinning wings (active in WINDUP_WHIRL) & behind-torso porcelain hands
  drawWingsAndChainsPass(bob, fc, isVuln, isEnraged, isP3, isCataclysm, pal, gr, rigWings, rigChains, waistLean, shrug, rimFlash, "behind")
  hands.drawFloatingPorcelainHands(e, bob, fc, isVuln, isEnraged, isP3, isWindup, rimFlash, overrideGauntlets, "behind", world ~= nil)

  -- 2. Lower body: floating spine blocks + tapered obelisk + diamond gem + detached finial
  drawLowerSpineAndObelisk(bob, fc, isVuln, isEnraged, isP3, pal, gr, sp, hipSway, waistLean, rimFlash)

  -- 3. Upper body articulated around WAIST_PIVOT_Y (-12 + bob)
  vg.push()
  vg.translate(0, WAIST_PIVOT_Y + bob)
  vg.rotate(waistLean)
  vg.translate(twistX * 0.45, -(WAIST_PIVOT_Y + bob))

  drawHexChestTorso(bob, fc, isVuln, isEnraged, isP3, pal, gr, splitPx, rimFlash)
  drawReliquaryHead(e, bob, fc, isVuln, isEnraged, isP3, isWindup, isChanneling, pal, gr, headTilt, eye, rimFlash)

  if st == "PILLAR_STAGGER" then
    vg.setStrokeColor(1.0, 214 / 255, 98 / 255, 0.85); vg.setLineWidth(1.8)
    vg.setLineDash(DASH_PILLAR_RES)
    vg.strokeEllipse(0, -108 + bob, 26, 9, 0, 24)
    vg.setLineDash(nil)
    for k = 0, 2 do
      local sa = fc * 0.14 + k * (TAU / 3)
      vg.setFillColor("#fff6cc")
      vg.fillCircle(cos(sa) * 26, -108 + bob + sin(sa) * 9, 3.0, 8)
    end
  end

  -- 4. Front wings (with 12 gold pyramid studs) & exact-anchored double-pendulum chains
  drawWingsAndChainsPass(bob, fc, isVuln, isEnraged, isP3, isCataclysm, pal, gr, rigWings, rigChains, waistLean, shrug, rimFlash, "front")

  vg.pop()

  -- 5. Floating articulated porcelain hands & live hand-anchored impact flashes (front pass)
  hands.drawFloatingPorcelainHands(e, bob, fc, isVuln, isEnraged, isP3, isWindup, rimFlash, overrideGauntlets, "front", world ~= nil)

  vg.pop()
  if world ~= nil then
    worldFx.drawSweepSlashOverlay(e, fc)
  end
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

return M
