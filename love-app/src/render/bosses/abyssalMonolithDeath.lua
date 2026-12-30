-- Boss 3 (Campaign) / bossId=2: Ignis Lithos, o Monólito Abissal — "Colapso do Relicário"
-- Zero-GC 4-act DEATH_COLLAPSE renderer (450f / 7.5s), strictly convex geometry (tri=0).
--   Act 1 (0..79f):    magnetic palette flicker, eye flash, levitation cut, Litocistos fall,
--                      hairline porcelain mask crack, twin gold diamond chains snap & scatter.
--   Act 2 (79..180f):  porcelain hands cool/slam/twitch LIMP, staggered 6-wing tip-planted plunge,
--                      spine cascade misalignment + mineral cooling steam.
--   Act 3 (180..281f): reliquary slam reopening intro hexagonal fissure, mask shatters into 3 ivory
--                      shards, torso sinks tilted into basalt, solitary last eye pulse (bell_toll).
--   Act 4 (281..450f): full physical burial — torso drops deep, 6 wings retract in reverse cascade
--                      (Tier 3->2->1), chains/plumbs/mask shards pull into chasm, Litocistos & hands
--                      sink/dissolve in mineral dust, fissure clamps shut, cold mist bridges to HIGHLANDS.

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local mats = require("src.render.bosses.abyssalMonolithMaterials")
local hands = require("src.render.bosses.abyssalMonolithHands")
local theme = require("src.ui.theme")

local M = {}

local sin = math.sin
local cos = math.cos
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor
local PI = math.pi
local TAU = PI * 2

local clamp01 = mats.clamp01
local setRad = mats.setRad
local selectPalette = mats.selectPalette
local tracePolyN = mats.tracePolyN
local PALS = mats.PALS
local GRADS = mats.GRADS
local SHARED = mats.SHARED

local BODY_PARTS = nil
local INTRO_MOD = nil

function M.bindParts(parts, introMod)
  BODY_PARTS = parts
  if introMod then INTRO_MOD = introMod end
end

local function getIntroMod()
  if not INTRO_MOD then
    INTRO_MOD = package.loaded["src.render.bosses.abyssalMonolithIntro"]
  end
  return INTRO_MOD
end

local function smoothstep(t)
  local u = clamp01(t)
  return u * u * (3 - 2 * u)
end

local function lerp(a, b, t)
  return a + (b - a) * t
end

local function seg(p, a, b)
  return clamp01((p - a) / max(1e-5, b - a))
end

local function easeOutCubic(t)
  local u = 1 - clamp01(t)
  return 1 - u * u * u
end

local function easeInQuad(t)
  local u = clamp01(t)
  return u * u
end

local function makeRadDesc(compiled)
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId,
  }
end

-- Pre-compiled gradients (zero per-frame alloc)
local G_EYE_GLINT = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 250, 230, 0.96)" },
  { 0.34, "rgba(255, 198, 98, 0.62)" },
  { 0.72, "rgba(230, 118, 32, 0.18)" },
  { 1.00, "rgba(230, 118, 32, 0.00)" },
}))

local G_COOL_STEAM = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(232, 240, 248, 0.56)" },
  { 0.45, "rgba(182, 196, 212, 0.30)" },
  { 1.00, "rgba(116, 130, 148, 0.00)" },
}))

local G_SOFT_SHADOW = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(8, 6, 10, 0.58)" },
  { 0.55, "rgba(12, 9, 14, 0.28)" },
  { 1.00, "rgba(12, 9, 14, 0.00)" },
}))

local G_SLAM_GLOW = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 224, 152, 0.72)" },
  { 0.38, "rgba(232, 126, 46, 0.36)" },
  { 0.78, "rgba(130, 82, 58, 0.12)" },
  { 1.00, "rgba(88, 96, 110, 0.00)" },
}))

-- Reusable fissure opts & zero-allocation clip contexts (zero GC per frame)
local FISSURE_OPTS = { open = 0, tear = 0, heat = 0, debris = 0, leftBias = 0, rightBias = 0 }
local SEALED_SCAR_OPTS = { open = 0, tear = 1, heat = 0, debris = 0, leftBias = 0, rightBias = 0 }
local CLIP_CTX = {
  e = nil, bob = 0, fc = 0, isVuln = true, isP2 = false, isP3 = false,
  pal = nil, gr = nil, splitPx = 0, waistLean = 0, headTilt = 0,
  rimFlash = 0, p = 0, hotPal = nil, showBrokenMask = false,
  drawIntactWings = false,
}
local WING_CLIP_CTX = {
  fn = nil, x0 = 0, y0 = 0, x1 = 0, y1 = 0,
  rx = 0, ry = 0, rot = 0, side = 1, tier = 1, def = nil,
  pal = nil, gr = nil, fc = 0, idx = 1, isVuln = true, rimFlash = 0,
}
local function wingClipMaskFn()
  local c = WING_CLIP_CTX
  vg.beginPath()
  vg.moveTo(c.x0, c.y0)
  vg.lineTo(c.x1, c.y0)
  vg.lineTo(c.x1, c.y1)
  vg.lineTo(c.x0, c.y1)
  vg.closePath()
end
local function drawClippedSinkingWing()
  local c = WING_CLIP_CTX
  c.fn(c.rx, c.ry, c.rot, c.side, c.tier, c.def, c.pal, c.gr, c.fc, c.idx, c.isVuln, false, false, 0.0, c.rimFlash, false)
end

-- 3 shattered ivory porcelain mask shards popping outward at p = 0.55 (elapsed = 198f)
local MASK_SNAP_P = 198 / 360
local MASK_SHARDS = {
  -- Large fractured right-upper porcelain plate
  { sx = 5.5, sy = 16, lx = 34, ly = 68, arcH = 26, rot0 = 0.08, spin = 3.2,
    v = { -3.5, -9.5, 4.8, -11.2, 6.2, 2.2, 1.4, 7.6, -3.2, 3.8 } },
  -- Medium left-cheek ivory wedge
  { sx = -5.0, sy = 24, lx = -29, ly = 72, arcH = 20, rot0 = -0.14, spin = -2.8,
    v = { -4.6, -5.8, 1.8, -4.2, 2.4, 5.4, -3.0, 6.2 } },
  -- Small sharp chin splinter
  { sx = -1.5, sy = 32, lx = -11, ly = 78, arcH = 14, rot0 = 0.25, spin = 4.6,
    v = { -3.4, -2.0, 3.2, -2.4, 1.2, 3.8, -2.2, 2.6 } },
}
local SHARD_POLY = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }

local G_CHAIN_BURST = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 245, 200, 0.95)" },
  { 0.40, "rgba(242, 192, 92, 0.52)" },
  { 1.00, "rgba(200, 120, 24, 0.00)" },
}))

local G_DUST_PUFF = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(148, 156, 168, 0.50)" },
  { 0.55, "rgba(92, 98, 110, 0.24)" },
  { 1.00, "rgba(48, 52, 62, 0.00)" },
}))

-- Reusable skip hitbox (zero GC)
local SKIP_HIT_RECT = { active = false, x = 0, y = 0, w = 0, h = 0 }

-- Pre-allocated scratch buffers (strictly convex quads, tri=0)
local POLY_QUAD = { 0, 0, 0, 0, 0, 0, 0, 0 }
local FALL_SPINE = { gap = 0, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0, cavityHeat = 0 }
local FALL_EYE = { slitOpen = 0.72, lookX = 0, lookY = 0, flare = 0, crackGlow = 0, lit = 1 }
local FALL_CHAINS_LIVE = {
  left  = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0, hidden = false, alpha = 1 },
  right = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0, hidden = false, alpha = 1 },
}
local FALL_WINGS_LIVE = {}
for i = 1, 6 do
  FALL_WINGS_LIVE[i] = {
    side = (i % 2 == 1) and -1 or 1,
    tier = floor((i + 1) / 2),
    baseAng = 0, ang = 0, dist = 0, flare = 0, elev = 0,
    spinMix = 0, orbitAng = 0, zDepth = 1.0, heat = 0.25, shudder = 0,
    hidden = false, alpha = 1.0,
  }
end
local FALL_GAUNTLETS = {
  left = {
    x = -76, y = 30, lift = 0, rot = 0.12, grip = 0.18, heat = 0.25,
    pose = "LIMP", spread = 0.44, curl = 0.46, palmScale = 1.0,
    wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0,
    rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0,
    trailIntensity = 0, grounded = false, alpha = 1.0, hidden = false,
  },
  right = {
    x = 84, y = 22, lift = 0, rot = -0.18, grip = 0.18, heat = 0.25,
    pose = "LIMP", spread = 0.44, curl = 0.46, palmScale = -1.0,
    wristLagX = 0, wristLagY = 0, worldOffX = 0, worldOffY = 0,
    rotWorld = nil, rotWorldMix = 0, scale = 1.0, zDepth = 1.0,
    trailIntensity = 0, grounded = false, alpha = 1.0, hidden = false,
  },
}

-- 6 staggered wing detach & tip-planted landing specs (Tier 1 -> Tier 2 -> Tier 3)
-- rotWorld points the blade tip downward into the basalt at (tipX, tipY)
local WING_FALL_SPECS = {
  { idx = 1, side = -1, tier = 1, t0 = 0.265, dur = 0.068, startX = -27, startY = -36, startRot = -2.40, tipX = -124, tipY = 44, landRot = 2.22, arcH = 34 },
  { idx = 2, side =  1, tier = 1, t0 = 0.285, dur = 0.068, startX =  27, startY = -36, startRot = -0.74, tipX =  130, tipY = 48, landRot = 0.92, arcH = 38 },
  { idx = 3, side = -1, tier = 2, t0 = 0.330, dur = 0.066, startX = -39, startY = -20, startRot = -2.75, tipX =  -88, tipY = 56, landRot = 1.92, arcH = 26 },
  { idx = 4, side =  1, tier = 2, t0 = 0.350, dur = 0.066, startX =  39, startY = -20, startRot = -0.39, tipX =   94, tipY = 54, landRot = 1.24, arcH = 28 },
  { idx = 5, side = -1, tier = 3, t0 = 0.395, dur = 0.060, startX = -38, startY =  -8, startRot =  1.66, tipX =  -56, tipY = 64, landRot = 1.72, arcH = 18 },
  { idx = 6, side =  1, tier = 3, t0 = 0.412, dur = 0.060, startX =  38, startY =  -8, startRot =  1.48, tipX =   62, tipY = 62, landRot = 1.42, arcH = 20 },
}

-- 14 scattered gold diamond chain links + 2 bicone plumb weights bursting at p = 0.061 (elapsed = 22f)
local CHAIN_SNAP_P = 22 / 360
local CHAIN_LINKS = {
  -- Left chain (7 links from ~(-46, 22))
  { sx = -44, sy = 20, dx = -34, dy = 40, h = 16, rot0 = 0.2, spin = -8.4, sz = 3.2 },
  { sx = -46, sy = 25, dx = -54, dy = 36, h = 24, rot0 = 0.8, spin =  9.2, sz = 3.4 },
  { sx = -48, sy = 30, dx = -74, dy = 32, h = 20, rot0 = 1.4, spin = -7.6, sz = 3.3 },
  { sx = -50, sy = 35, dx = -44, dy = 26, h = 14, rot0 = 2.1, spin =  6.8, sz = 3.1 },
  { sx = -52, sy = 40, dx = -84, dy = 24, h = 28, rot0 = 0.5, spin = -10.2, sz = 3.2 },
  { sx = -53, sy = 45, dx = -58, dy = 18, h = 18, rot0 = 1.1, spin =  8.0, sz = 3.0 },
  { sx = -54, sy = 49, dx = -92, dy = 14, h = 22, rot0 = 2.6, spin = -9.6, sz = 3.2 },
  -- Right chain (7 links from ~(46, 22))
  { sx =  44, sy = 20, dx =  36, dy = 42, h = 18, rot0 = 0.4, spin =  8.8, sz = 3.2 },
  { sx =  46, sy = 25, dx =  56, dy = 36, h = 25, rot0 = 1.2, spin = -9.4, sz = 3.4 },
  { sx =  48, sy = 30, dx =  76, dy = 30, h = 21, rot0 = 2.0, spin =  7.8, sz = 3.3 },
  { sx =  50, sy = 35, dx =  46, dy = 24, h = 15, rot0 = 0.7, spin = -7.0, sz = 3.1 },
  { sx =  52, sy = 40, dx =  86, dy = 22, h = 26, rot0 = 1.8, spin =  9.8, sz = 3.2 },
  { sx =  53, sy = 45, dx =  60, dy = 16, h = 17, rot0 = 2.4, spin = -8.2, sz = 3.0 },
  { sx =  54, sy = 49, dx =  96, dy = 12, h = 20, rot0 = 0.9, spin =  9.2, sz = 3.2 },
}
local PLUMB_SPECS = {
  { sx = -54, sy = 50, lx = -104, ly = 64, arcH = 26, spin = -7.2 },
  { sx =  54, sy = 50, lx =  108, ly = 62, arcH = 24, spin =  7.6 },
}

-- Fallback Litocisto positions when QA scene doesn't snapshot live orbitals
local DEFAULT_LITOCISTOS = {
  { relX =    0, relY = -114 },
  { relX =  -99, relY =   56 },
  { relX =   99, relY =   56 },
}

-- 10 pre-allocated mineral cooling steam puff descriptors (Act 2+)
local STEAM_PUFFS = {
  { ox = -24, oy =  12, h = 44, r0 = 10, r1 = 26, phase = 0.08, rate = 0.55 },
  { ox =  -6, oy =   2, h = 58, r0 = 12, r1 = 30, phase = 0.24, rate = 0.62 },
  { ox =  18, oy =  10, h = 48, r0 = 11, r1 = 28, phase = 0.42, rate = 0.50 },
  { ox = -36, oy =  30, h = 38, r0 =  9, r1 = 22, phase = 0.58, rate = 0.48 },
  { ox =  32, oy =  28, h = 42, r0 = 10, r1 = 24, phase = 0.72, rate = 0.52 },
  { ox =   4, oy =  26, h = 50, r0 = 13, r1 = 32, phase = 0.86, rate = 0.58 },
  { ox = -14, oy =  38, h = 34, r0 = 10, r1 = 22, phase = 0.16, rate = 0.46 },
  { ox =  16, oy =  40, h = 36, r0 =  9, r1 = 24, phase = 0.64, rate = 0.50 },
  { ox = -48, oy =  44, h = 28, r0 =  8, r1 = 18, phase = 0.34, rate = 0.42 },
  { ox =  48, oy =  42, h = 30, r0 =  8, r1 = 19, phase = 0.92, rate = 0.44 },
}

local function resolveStartPalette(startPhase)
  if startPhase == 3 then return selectPalette(false, true, true)
  elseif startPhase == 2 then return selectPalette(false, true, false)
  else return selectPalette(false, false, false) end
end

-- Crisp magnetic-fault strobe switching between live phase palette and cooled ash 'vuln'
-- Biased warm across the chain-snap surge (p = 0.045..0.095) so hot gold/crimson contrasts cool basalt
local function isFlickeringHot(p, fc, startPhase)
  if p >= 0.24 then return false end
  if p < 0.095 then return true end
  local beat = floor(p * 115 + sin((fc or 0) * 0.7) * 0.35)
  local hotBias = (startPhase == 3) and 2 or 1
  if p < 0.155 then
    return (beat % 3) ~= 0 or (hotBias == 2 and (beat % 5) == 0)
  end
  return (beat % 4) == 0
end

-- Convex diamond chain link (tri=0)
local function drawSingleGoldLink(cx, cy, rot, sz, pal, alpha)
  if alpha <= 0.02 then return end
  local cr, sr = cos(rot), sin(rot)
  local hw, hh = sz, sz * 1.45
  POLY_QUAD[1], POLY_QUAD[2] = cx - sr * hh, cy + cr * hh
  POLY_QUAD[3], POLY_QUAD[4] = cx + cr * hw, cy + sr * hw
  POLY_QUAD[5], POLY_QUAD[6] = cx + sr * hh, cy - cr * hh
  POLY_QUAD[7], POLY_QUAD[8] = cx - cr * hw, cy - sr * hw
  vg.setFillColor(pal.goldLit, alpha)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setStrokeColor(pal.obsInk, alpha)
  vg.setLineWidth(0.95)
  vg.stroke()
  vg.setFillColor(pal.goldHi, alpha * 0.90)
  vg.fillCircle(cx - cr * 0.6 - sr * 0.8, cy - sr * 0.6 + cr * 0.8, max(0.7, sz * 0.28), 5)
end

-- 3D bicone plumb weight from the bottom of the gold diamond chain (tri=0)
local function drawBiconePlumb(cx, cy, rot, pal, alpha, scale)
  if alpha <= 0.02 then return end
  local sc = scale or 1.0
  vg.push()
  vg.mulAlpha(alpha)
  vg.translate(cx, cy)
  vg.rotate(rot)
  if sc ~= 1.0 then vg.scale(sc, sc) end
  -- Top lit/mid diamond halves (convex triangles)
  vg.setFillColor(pal.goldHi)
  vg.beginPath(); vg.moveTo(0, -6.2); vg.lineTo(-4.8, -1.2); vg.lineTo(0, -0.4); vg.closePath(); vg.fill()
  vg.setFillColor(pal.goldMid)
  vg.beginPath(); vg.moveTo(0, -6.2); vg.lineTo(4.8, -1.2); vg.lineTo(0, -0.4); vg.closePath(); vg.fill()
  -- Bottom tapered halves
  vg.setFillColor(pal.goldLit)
  vg.beginPath(); vg.moveTo(-4.8, -1.2); vg.lineTo(0, -0.4); vg.lineTo(0, 6.8); vg.closePath(); vg.fill()
  vg.setFillColor(pal.goldShadow)
  vg.beginPath(); vg.moveTo(4.8, -1.2); vg.lineTo(0, 6.8); vg.lineTo(0, -0.4); vg.closePath(); vg.fill()
  -- Ink border
  vg.setStrokeColor(pal.obsInk); vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(0, -6.2); vg.lineTo(4.8, -1.2); vg.lineTo(0, 6.8); vg.lineTo(-4.8, -1.2)
  vg.closePath(); vg.stroke()
  vg.pop()
end

-- Thin surgical glint cross over the diamond eye slit (zero muddy circle halos)
local function drawEyeFaultFlash(yEye, p, pal)
  local u = seg(p, 0.00, 0.095)
  if u <= 0 or u >= 1 then return end
  local env = (1 - u) * (1 - u)
  local rx = 46 * (0.45 + 0.85 * easeOutCubic(u))
  local ry = 22 * (0.45 + 0.55 * easeOutCubic(u))
  vg.push()
  vg.mulAlpha(env)
  vg.setFillGradient(setRad(G_EYE_GLINT, 0, yEye, 2, 0, yEye, max(6, rx * 0.72)))
  vg.fillCircle(0, yEye, max(6, rx * 0.72), 20)
  vg.setFillGradient(nil)
  -- Horizontal stretched diamond needle
  POLY_QUAD[1], POLY_QUAD[2] = -rx, yEye
  POLY_QUAD[3], POLY_QUAD[4] = 0, yEye - 2.6 * env - 0.5
  POLY_QUAD[5], POLY_QUAD[6] = rx, yEye
  POLY_QUAD[7], POLY_QUAD[8] = 0, yEye + 2.6 * env + 0.5
  vg.setFillColor("#fff6dc")
  tracePolyN(POLY_QUAD, 8); vg.fill()
  -- Vertical needle echoing the diamond slit
  POLY_QUAD[1], POLY_QUAD[2] = 0, yEye - ry
  POLY_QUAD[3], POLY_QUAD[4] = 2.1 * env + 0.4, yEye
  POLY_QUAD[5], POLY_QUAD[6] = 0, yEye + ry
  POLY_QUAD[7], POLY_QUAD[8] = -2.1 * env - 0.4, yEye
  vg.setFillColor(pal.eyeHot)
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.pop()
end

-- Crisp hairline crack splitting the asymmetric ivory porcelain mask vertically from the diamond eye
local function drawMaskCrackOverlay(bob, p, headTilt, hotPal)
  if p < 0.144 then return end
  local grow = easeOutCubic(seg(p, 0.144, 0.21))
  local glowA = (1 - smoothstep(seg(p, 0.18, 0.44))) * 0.90
  vg.push()
  vg.translate(0, -48 + bob)
  vg.rotate(headTilt)
  -- Fine ceramic fracture seam (keeps mask cleanly readable instead of heavy black blob)
  vg.setLineCap("butt"); vg.setLineJoin("miter")
  vg.setStrokeColor(hotPal.porcelainInk, 0.92)
  vg.setLineWidth(1.20)
  vg.beginPath()
  vg.moveTo(0, -31.2)
  vg.lineTo(-1.6 * grow, -31.2 - 5.2 * grow)
  vg.moveTo(0, -11.8)
  vg.lineTo(1.5 * grow, -11.8 + 4.2 * grow)
  vg.lineTo(0.4 * grow, -11.8 + 7.0 * grow)
  -- Delicate diagonal cheek fractures
  if grow > 0.35 then
    local b = seg(grow, 0.35, 1.0)
    vg.moveTo(2.4, -24.5); vg.lineTo(2.4 + 4.8 * b, -24.5 - 3.0 * b)
    vg.moveTo(-2.4, -18.5); vg.lineTo(-2.4 - 5.0 * b, -18.5 + 3.2 * b)
  end
  vg.stroke()
  -- Subtle amber heat bleeding inside hairline fracture right after cracking
  if glowA > 0.04 then
    vg.setStrokeColor(hotPal.eyeHot, glowA)
    vg.setLineWidth(0.75)
    vg.stroke()
  end
  vg.pop()
end

-- Sputtering vertical levitation filament between chest and lower obelisk (cuts at p=0.18)
local function drawFailingLevitationFilament(bob, p, fc, hotPal)
  if p >= 0.19 then return end
  local fade = 1 - smoothstep(seg(p, 0.12, 0.19))
  if fade <= 0.04 then return end
  local jitter = sin(fc * 2.7 + p * 85) * 3.8
  vg.setStrokeColor(hotPal.circuitGlow, fade * 0.85)
  vg.setLineWidth(2.4)
  vg.beginPath()
  vg.moveTo(0, -21 + bob)
  vg.lineTo(jitter, -3 + bob)
  vg.lineTo(-jitter * 0.6, 14 + bob)
  vg.stroke()
  vg.setStrokeColor("#fff3cc", fade * 0.92)
  vg.setLineWidth(0.95)
  vg.stroke()
end

-- Falling & cracking Litocistos snapshotted from live orbitals; sink into scree in Act 4 (ef=294..358f)
local function drawFallingLitocistos(e, p, ef, fc, hotPal, vulnPal, isLow)
  local list = e.deathLitocistos
  if not list or #list == 0 then
    list = DEFAULT_LITOCISTOS
  end
  local dropEnd = 0.29
  for i = 1, #list do
    local o = list[i]
    local delay = (i - 1) * 0.025
    local startX = o.relX or 0
    local startY = o.relY or -90
    local landX = startX * 1.18
    local landY = max(46, min(68, startY * 0.16 + 56))
    local uFall = seg(p, 0.02 + delay, dropEnd + delay)
    local hot = (uFall < 0.35) and ((floor(fc * 0.6 + i) % 2) == 0)
    local pal = hot and hotPal or vulnPal

    if uFall < 1.0 then
      local g = uFall * uFall
      local cx = lerp(startX, landX, uFall) + sin(fc * 1.1 + i * 2) * (1 - uFall) * 2.5
      local cy = lerp(startY, landY, g)
      -- Ground shadow growing as orb approaches basalt
      local shA = 0.12 + 0.34 * g
      vg.setFillColor(0.03, 0.02, 0.04, shA)
      vg.fillEllipse(cx, landY + 6, 8 + 7 * g, 3 + 2.5 * g, 0, 12)
      -- Hexagonal obsidian shell
      vg.push()
      vg.translate(cx, cy)
      vg.rotate(uFall * ((i % 2 == 0) and 1.4 or -1.4))
      local r = 13.5
      vg.setFillColor(pal.obsMid)
      vg.beginPath()
      for k = 0, 5 do
        local a = (k / 6) * TAU + PI / 6
        local px, py = cos(a) * r, sin(a) * r
        if k == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
      end
      vg.closePath(); vg.fill()
      vg.setStrokeColor(pal.goldMid); vg.setLineWidth(1.2); vg.stroke()
      -- Inner cooling gem diamond
      local gR = 6.2 * (1 - uFall * 0.25)
      vg.setFillColor(hot and hotPal.eyeHot or vulnPal.gemDark)
      vg.beginPath()
      vg.moveTo(0, -gR); vg.lineTo(gR * 0.78, 0); vg.lineTo(0, gR); vg.lineTo(-gR * 0.78, 0)
      vg.closePath(); vg.fill()
      vg.pop()
    else
      -- Act 4 burial into HIGHLANDS scree (staggered per Litocisto, ef = 294..358f)
      local burStart = 294 + (i - 1) * 5
      local uBur = seg(ef, burStart, burStart + 50)
      if uBur < 0.999 then
        local burFade = 1.0 - smoothstep(uBur)
        local burSink = easeInQuad(uBur) * 9.0
        local burSpread = easeOutCubic(uBur) * 3.5
        -- Split cracked Litocisto resting quietly on basalt (two convex trapezoid halves)
        local uSet = seg(p, dropEnd + delay, dropEnd + delay + 0.08)
        local split = 3.5 + 4.5 * easeOutCubic(uSet) + burSpread
        local dustA = sin(uSet * PI) * 0.55
        if dustA > 0.02 then
          vg.setFillGradient(setRad(G_DUST_PUFF, landX, landY + 4, 2, landX, landY + 4, 26))
          vg.fillCircle(landX, landY + 4, 26, 14)
          vg.setFillGradient(nil)
        end
        if not isLow and uBur > 0.05 and uBur < 0.95 then
          local bpA = sin(uBur * PI) * 0.44
          local bpR = 14 + 18 * uBur
          vg.push()
          vg.mulAlpha(bpA)
          vg.setFillGradient(setRad(G_DUST_PUFF, landX, landY + 4, 2, landX, landY + 4, bpR))
          vg.fillCircle(landX, landY + 4, bpR, 12)
          vg.setFillGradient(nil)
          vg.pop()
        end
        vg.setFillColor(0.03, 0.02, 0.04, 0.36 * burFade)
        vg.fillEllipse(landX, landY + 6 + burSink * 0.25, 17 * (1 - uBur * 0.25), 5 * (1 - uBur * 0.25), 0, 12)
        for side = -1, 1, 2 do
          vg.push()
          vg.mulAlpha(burFade)
          vg.translate(landX + side * split, landY + 2 + burSink)
          vg.rotate(side * (0.28 + 0.20 * easeOutCubic(uSet) + 0.24 * uBur))
          POLY_QUAD[1], POLY_QUAD[2] = 0, -9.5
          POLY_QUAD[3], POLY_QUAD[4] = side * 11, -5.0
          POLY_QUAD[5], POLY_QUAD[6] = side * 10, 6.2
          POLY_QUAD[7], POLY_QUAD[8] = 0, 8.0
          vg.setFillColor(vulnPal.obsMid)
          tracePolyN(POLY_QUAD, 8); vg.fill()
          vg.setStrokeColor(vulnPal.goldMid); vg.setLineWidth(1.0); vg.stroke()
          vg.pop()
        end
      end
    end
  end
end

-- Snap burst & scattered gold links + twin heavy 3D bicone plumb weights; pulled into chasm in Act 4 (ef=292..354f)
local function drawBrokenChains(p, ef, fc, hotPal, vulnPal)
  if p < CHAIN_SNAP_P then return end
  -- Initial gold snap spark crosses at W3 tips
  local burstU = seg(p, CHAIN_SNAP_P, CHAIN_SNAP_P + 0.085)
  if burstU > 0 and burstU < 1 then
    local bA = (1 - burstU) * (1 - burstU)
    local bR = 14 + 26 * easeOutCubic(burstU)
    for side = -1, 1, 2 do
      local bx, by = side * 44, 20
      vg.push()
      vg.mulAlpha(bA)
      vg.setFillGradient(setRad(G_CHAIN_BURST, bx, by, 2, bx, by, bR))
      vg.fillCircle(bx, by, bR, 14)
      vg.setFillGradient(nil)
      vg.setStrokeColor("#fff2c2"); vg.setLineWidth(1.6 * bA + 0.4)
      vg.beginPath()
      vg.moveTo(bx - bR * 0.85, by); vg.lineTo(bx + bR * 0.85, by)
      vg.moveTo(bx, by - bR * 0.65); vg.lineTo(bx, by + bR * 0.65)
      vg.stroke()
      vg.pop()
    end
  end

  local pal = (p < 0.24 and (floor(fc * 0.5) % 2 == 0)) and hotPal or vulnPal
  -- 14 scattered diamond links with single damped basalt bounce, pulled back into open fissure before shut
  for i = 1, #CHAIN_LINKS do
    local lk = CHAIN_LINKS[i]
    local pullStart = 292 + (i % 5) * 3
    local uPull = seg(ef, pullStart, pullStart + 42)
    if uPull < 0.999 then
      local u = seg(p, CHAIN_SNAP_P, CHAIN_SNAP_P + 0.16)
      local ux = easeOutCubic(u)
      local arcY
      if u < 0.68 then
        local t = u / 0.68
        arcY = -sin(t * PI) * lk.h + lk.dy * (t * t)
      else
        local tb = (u - 0.68) / 0.32
        arcY = lk.dy - sin(tb * PI) * (lk.h * 0.22)
      end
      local cx = lk.sx + lk.dx * ux
      local cy = lk.sy + arcY
      local rot = lk.rot0 + lk.spin * (u * (1.2 - 0.2 * u))
      local sz = lk.sz
      local alpha = 0.96
      local shAlpha = 0.26
      if uPull > 0 then
        local pu = easeInQuad(uPull)
        cx = lerp(cx, 0, pu)
        cy = lerp(cy, 56, pu) + sin(uPull * PI) * -3.5
        rot = rot + ((lk.spin > 0) and 1 or -1) * uPull * 3.2
        sz = sz * (1.0 - 0.35 * uPull)
        alpha = 0.96 * (1.0 - smoothstep(seg(uPull, 0.72, 1.0)))
        shAlpha = 0.26 * (1.0 - smoothstep(uPull))
      end
      if u >= 0.99 and shAlpha > 0.02 then
        vg.setFillColor(0.03, 0.02, 0.04, shAlpha)
        vg.fillEllipse(cx, cy + 2.5, sz * 1.4, sz * 0.65, 0, 8)
      end
      drawSingleGoldLink(cx, cy, rot, sz, pal, alpha)
    end
  end

  -- Twin heavy 3D bicone plumb weights landing cleanly on basalt, then drawn into the chasm
  for i = 1, #PLUMB_SPECS do
    local pb = PLUMB_SPECS[i]
    local pullStart = 302 + (i - 1) * 4
    local uPull = seg(ef, pullStart, pullStart + 46)
    if uPull < 0.999 then
      local u = seg(p, CHAIN_SNAP_P, CHAIN_SNAP_P + 0.15)
      local ux = easeOutCubic(u)
      local cy
      if u < 0.72 then
        local t = u / 0.72
        cy = lerp(pb.sy, pb.ly, t * t) - sin(t * PI) * pb.arcH
      else
        local tb = (u - 0.72) / 0.28
        cy = pb.ly - sin(tb * PI) * 8.0
      end
      local cx = lerp(pb.sx, pb.lx, ux)
      local rot = (u < 0.98) and (pb.spin * u) or (pb.spin > 0 and 1.28 or -1.28)
      local shBase = 0.14 + 0.26 * ux
      local shY = pb.ly + 4
      local scale = 1.0
      local alpha = 1.0
      if uPull > 0 then
        local pu = easeInQuad(uPull)
        cx = lerp(cx, 0, pu)
        cy = lerp(cy, 56, pu) + sin(uPull * PI) * -3.0
        shY = lerp(shY, 58, pu)
        rot = rot + ((pb.spin > 0) and 1 or -1) * uPull * 2.8
        scale = 1.0 - 0.28 * uPull
        shBase = shBase * (1.0 - smoothstep(uPull))
        alpha = 1.0 - smoothstep(seg(uPull, 0.70, 1.0))
      end
      if shBase > 0.02 then
        vg.setFillColor(0.03, 0.02, 0.04, shBase)
        vg.fillEllipse(cx, shY, 7.5 * scale, 2.8 * scale, 0, 10)
      end
      drawBiconePlumb(cx, cy, rot, pal, alpha, scale)
    end
  end
end

-- Detached obsidian-and-gold wings plunging blade-tip-first, then retracting in reverse cascade (T3->T2->T1)
local function drawPlungingAndPlantedWings(p, ef, fc, hotPal, hotGr, vulnPal, vulnGr, rimFlash, isLow)
  local drawSingleWing = BODY_PARTS and BODY_PARTS.drawSingleWing
  local wingDefs = BODY_PARTS and BODY_PARTS.WING_DEFS
  if not drawSingleWing or not wingDefs then return end

  -- Subtle outward recoil shudder when the central reliquary slams at p = 0.55
  local slamU = seg(p, MASK_SNAP_P, MASK_SNAP_P + 0.09)
  local slamSpread = smoothstep(seg(p, MASK_SNAP_P, MASK_SNAP_P + 0.04)) * 7.0
  local slamRock = (slamU > 0 and slamU < 1) and (sin(slamU * PI * 3.0) * (1 - slamU) * 0.055) or 0

  for i = 1, #WING_FALL_SPECS do
    local sp = WING_FALL_SPECS[i]
    if p >= sp.t0 then
      local def = wingDefs[sp.tier]
      -- Reverse cascade burial: Tier 3 (282..320f) -> Tier 2 (300..338f) -> Tier 1 (318..356f)
      local sinkStart = 282 + (3 - sp.tier) * 18
      local uSink = seg(ef, sinkStart, sinkStart + 38)
      if uSink < 0.999 then
        local u = seg(p, sp.t0, sp.t0 + sp.dur)
        local useHot = (u < 0.35 and p < 0.32 and ((floor(fc * 0.4 + i) % 2) == 0))
        local pal = useHot and hotPal or vulnPal
        local gr = useHot and hotGr or vulnGr

        -- Compute exact root coordinates from tip anchor so planted blade pierces basalt cleanly
        local startTipX = sp.startX + cos(sp.startRot) * def.len
        local startTipY = sp.startY + sin(sp.startRot) * def.len
        local curTipX, curTipY, rot
        local groundY = sp.tipY

        if u < 1.0 then
          local ux = easeOutCubic(u)
          curTipX = lerp(startTipX, sp.tipX, ux)
          curTipY = lerp(startTipY, sp.tipY, easeInQuad(u)) - sin(u * PI) * sp.arcH
          local rotDiff = sp.landRot - sp.startRot
          while rotDiff > PI do rotDiff = rotDiff - TAU end
          while rotDiff < -PI do rotDiff = rotDiff + TAU end
          rot = sp.startRot + rotDiff * smoothstep(u)
        else
          -- Planted impact recoil wobble settling quickly into cold obsidian tombstone
          local uSet = seg(p, sp.t0 + sp.dur, sp.t0 + sp.dur + 0.085)
          local wobble = sin(uSet * PI * 3.0) * (1 - uSet) * 0.085 * sp.side
          curTipX = sp.tipX + sp.side * slamSpread
          curTipY = groundY + easeInQuad(uSink) * (def.len * 1.25)
          rot = sp.landRot + wobble + sp.side * slamRock
          -- Dust puff right at blade-tip impact point (skipped on low quality)
          if not isLow and uSet < 0.99 then
            local puffA = sin(uSet * PI) * 0.58
            local puffR = 14 + 28 * easeOutCubic(uSet)
            vg.setFillGradient(setRad(G_DUST_PUFF, curTipX, groundY + 2, 2, curTipX, groundY + 2, puffR))
            vg.fillCircle(curTipX, groundY + 2, puffR, 14)
            vg.setFillGradient(nil)
            local chipH = sin(uSet * PI) * 14
            for k = -1, 1, 2 do
              local cx = curTipX + k * (8 + 18 * uSet)
              local cy = groundY + 2 - chipH
              vg.setFillColor("#343a44", puffA)
              vg.fillEllipse(cx, cy, 3.2, 2.0, k * uSet * 2.1, 6)
            end
          end
          -- Act 4 burial dust puff rising at ground contact line as blade sinks
          if not isLow and uSink > 0.06 and uSink < 0.94 then
            local bPuffA = sin(uSink * PI) * 0.48
            local bPuffR = 12 + 22 * uSink
            vg.push()
            vg.mulAlpha(bPuffA)
            vg.setFillGradient(setRad(G_DUST_PUFF, curTipX, groundY + 2, 2, curTipX, groundY + 2, bPuffR))
            vg.fillCircle(curTipX, groundY + 2, bPuffR, 12)
            vg.setFillGradient(nil)
            vg.pop()
          end
          -- Soft radial oblique basalt contact shadow fading out as wing sinks beneath stone
          local shFade = 1.0 - smoothstep(uSink)
          if shFade > 0.03 then
            vg.push()
            vg.translate(curTipX + sp.side * 10, groundY + 2)
            vg.scale(1.0, 0.30)
            vg.mulAlpha(shFade)
            vg.setFillGradient(setRad(G_SOFT_SHADOW, 0, 0, 2, 0, 0, 26))
            vg.fillCircle(0, 0, 26, 14)
            vg.setFillGradient(nil)
            vg.pop()
          end
        end

        local rx = curTipX - cos(rot) * def.len
        local ry = curTipY - sin(rot) * def.len
        if uSink > 0.001 then
          WING_CLIP_CTX.fn = drawSingleWing
          WING_CLIP_CTX.x0 = curTipX - 130
          WING_CLIP_CTX.x1 = curTipX + 130
          WING_CLIP_CTX.y0 = groundY - 140
          WING_CLIP_CTX.y1 = groundY + 3
          WING_CLIP_CTX.rx = rx
          WING_CLIP_CTX.ry = ry
          WING_CLIP_CTX.rot = rot
          WING_CLIP_CTX.side = sp.side
          WING_CLIP_CTX.tier = sp.tier
          WING_CLIP_CTX.def = def
          WING_CLIP_CTX.pal = pal
          WING_CLIP_CTX.gr = gr
          WING_CLIP_CTX.fc = fc
          WING_CLIP_CTX.idx = sp.idx
          WING_CLIP_CTX.isVuln = not useHot
          WING_CLIP_CTX.rimFlash = rimFlash * 0.4
          vg.clip(wingClipMaskFn, drawClippedSinkingWing)
        else
          drawSingleWing(rx, ry, rot, sp.side, sp.tier, def, pal, gr, fc, sp.idx, not useHot, false, false, 0.0, rimFlash * 0.4, false)
        end
      end
    end
  end
end

-- Soft mineral cooling steam rising slowly from cracked spine joints & fallen plates
local function drawMineralCoolingSteam(p, fc, alphaMult, isLow)
  if p < 0.24 or alphaMult <= 0.02 then return end
  local env = smoothstep(seg(p, 0.24, 0.40)) * alphaMult
  local step = isLow and 2 or 1
  for i = 1, #STEAM_PUFFS, step do
    local s = STEAM_PUFFS[i]
    local life = (s.phase + (fc * 0.014 + p * 1.4) * s.rate) % 1.0
    local sx = s.ox + sin(fc * 0.04 + i * 1.7) * 8.0
    local sy = s.oy - life * s.h
    local sr = lerp(s.r0, s.r1, life)
    local a = sin(life * PI) * env * 0.65
    if a > 0.02 then
      vg.push()
      vg.mulAlpha(a)
      vg.setFillGradient(setRad(G_COOL_STEAM, sx, sy, 2, sx, sy, sr))
      vg.fillCircle(sx, sy, sr, 12)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end
end

-- Recessed dark void carved across the right/upper half of the mask once it shatters at p >= 0.55
local function drawBrokenMaskCavity(bob, headTilt, vulnPal)
  vg.push()
  vg.translate(0, -48 + bob)
  vg.rotate(headTilt)
  -- Right upper fracture recess (matches large shard leaving the mask)
  vg.setFillColor(vulnPal.obsInk, 0.94)
  vg.beginPath()
  vg.moveTo(1.8, -33.2)
  vg.lineTo(6.9, -37.2)
  vg.lineTo(10.5, -21.2)
  vg.lineTo(7.2, -14.8)
  vg.lineTo(2.4, -18.0)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(vulnPal.porcelainShade, 0.85)
  vg.setLineWidth(1.05)
  vg.beginPath()
  vg.moveTo(1.8, -33.2)
  vg.lineTo(2.4, -18.0)
  vg.lineTo(7.2, -14.8)
  vg.stroke()
  -- Left cheek missing notch
  vg.setFillColor(vulnPal.obsInk, 0.90)
  vg.beginPath()
  vg.moveTo(-7.8, -14.2)
  vg.lineTo(-2.6, -12.6)
  vg.lineTo(-4.0, -7.0)
  vg.lineTo(-6.2, -8.8)
  vg.closePath()
  vg.fill()
  vg.pop()
end

-- Zero-GC callback invoked by intro.clipAboveFissure so sinking body clips cleanly inside basalt mouth
local function drawClippedReliquary()
  local c = CLIP_CTX
  if not c.e then return end
  BODY_PARTS.drawLowerSpineAndObelisk(c.bob, c.fc, c.isVuln, c.isP2, c.isP3, c.pal, c.gr, FALL_SPINE, 0, c.waistLean, c.rimFlash)
  vg.push()
  vg.translate(0, -12 + c.bob)
  vg.rotate(c.waistLean)
  vg.translate(0, -(-12 + c.bob))
  BODY_PARTS.drawHexChestTorso(c.bob, c.fc, c.isVuln, c.isP2, c.isP3, c.pal, c.gr, c.splitPx, c.rimFlash)
  BODY_PARTS.drawReliquaryHead(c.e, c.bob, c.fc, c.isVuln, c.isP2, c.isP3, false, false, c.pal, c.gr, c.headTilt, FALL_EYE, c.rimFlash)
  drawMaskCrackOverlay(c.bob, c.p, c.headTilt, c.hotPal)
  if c.showBrokenMask then
    drawBrokenMaskCavity(c.bob, c.headTilt, c.pal)
  end
  if c.drawIntactWings then
    BODY_PARTS.drawWingsAndChainsPass(c.bob, c.fc, c.isVuln, c.isP2, c.isP3, false, c.pal, c.gr, FALL_WINGS_LIVE, FALL_CHAINS_LIVE, c.waistLean, 0, c.rimFlash, "front")
  end
  vg.pop()
end

-- Three convex ivory porcelain mask shards bouncing off the front basalt lip, then pulled into the fissure in Act 4 (ef=306..354f)
local function drawShatteredMaskShards(p, ef, vulnPal)
  if p < MASK_SNAP_P then return end
  for i = 1, #MASK_SHARDS do
    local sh = MASK_SHARDS[i]
    local pullStart = 306 + (i - 1) * 4
    local uPull = seg(ef, pullStart, pullStart + 40)
    if uPull < 0.999 then
      local u = seg(p, MASK_SNAP_P, MASK_SNAP_P + 0.14)
      local ux = easeOutCubic(u)
      local cy
      if u < 0.72 then
        local t = u / 0.72
        cy = lerp(sh.sy, sh.ly, t * t) - sin(t * PI) * sh.arcH
      else
        local tb = (u - 0.72) / 0.28
        cy = sh.ly - sin(tb * PI) * (sh.arcH * 0.20)
      end
      local cx = lerp(sh.sx, sh.lx, ux)
      local rot = sh.rot0 + sh.spin * ux
      local pts = sh.v
      local cnt = #pts
      local shBase = (u >= 0.90) and 0.30 or 0.0
      local shY = sh.ly + 2.5
      local scale = 1.0
      local alpha = 1.0
      if uPull > 0 then
        local pu = easeInQuad(uPull)
        cx = lerp(cx, 0, pu)
        cy = lerp(cy, 56, pu) + sin(uPull * PI) * -2.8
        shY = lerp(shY, 58, pu)
        rot = rot + ((sh.spin > 0) and 1 or -1) * uPull * 2.2
        scale = 1.0 - 0.24 * uPull
        shBase = shBase * (1.0 - smoothstep(uPull))
        alpha = 1.0 - smoothstep(seg(uPull, 0.72, 1.0))
      end
      if shBase > 0.02 then
        vg.setFillColor(0.03, 0.02, 0.04, shBase)
        vg.fillEllipse(cx, shY, 6.2 * scale, 2.2 * scale, 0, 10)
      end
      vg.push()
      vg.mulAlpha(alpha)
      vg.translate(cx, cy)
      vg.rotate(rot)
      if scale ~= 1.0 then vg.scale(scale, scale) end
      for k = 1, cnt do SHARD_POLY[k] = pts[k] end
      vg.setFillColor(vulnPal.porcelainLit)
      tracePolyN(SHARD_POLY, cnt)
      vg.fill()
      vg.setStrokeColor(vulnPal.porcelainInk)
      vg.setLineWidth(1.05)
      vg.stroke()
      vg.setStrokeColor(vulnPal.porcelainShade)
      vg.setLineWidth(0.75)
      vg.beginPath(); vg.moveTo(pts[1], pts[2]); vg.lineTo(pts[3], pts[4]); vg.stroke()
      vg.pop()
    end
  end
end

-- Solitary last pulse of the diamond eye synchronized with bell_toll (p = 0.661)
-- Mirrors the exact waistLean + headTilt transform stack used by drawClippedReliquary
local function drawLastEyePulse(bob, waistLean, headTilt, p, hotPal)
  if p < 0.61 or p >= 0.77 then return end
  local bellP = 238 / 360
  local env
  if p < bellP then
    env = easeOutCubic(seg(p, 0.61, bellP))
  else
    env = 1 - smoothstep(seg(p, bellP, 0.77))
  end
  if env <= 0.02 then return end
  vg.push()
  vg.translate(0, -12 + bob)
  vg.rotate(waistLean)
  vg.translate(0, -(-12 + bob))
  vg.translate(0, -48 + bob)
  vg.rotate(headTilt)
  vg.translate(0, -21.5)
  vg.mulAlpha(env)
  local rGlow = 14 + 18 * env
  vg.setFillGradient(setRad(G_EYE_GLINT, 0, 0, 1.5, 0, 0, rGlow))
  vg.fillCircle(0, 0, rGlow, 16)
  vg.setFillGradient(nil)
  -- Razor horizontal dying needle
  local rx = 24 * env
  local ry = 1.6 * env + 0.4
  POLY_QUAD[1], POLY_QUAD[2] = -rx, 0
  POLY_QUAD[3], POLY_QUAD[4] = 0, -ry
  POLY_QUAD[5], POLY_QUAD[6] = rx, 0
  POLY_QUAD[7], POLY_QUAD[8] = 0, ry
  vg.setFillColor("#fff4d4")
  tracePolyN(POLY_QUAD, 8); vg.fill()
  -- Dim amber diamond iris core
  local drx = 2.6 * env
  local dry = 7.4 * env
  POLY_QUAD[1], POLY_QUAD[2] = 0, -dry
  POLY_QUAD[3], POLY_QUAD[4] = drx, 0
  POLY_QUAD[5], POLY_QUAD[6] = 0, dry
  POLY_QUAD[7], POLY_QUAD[8] = -drx, 0
  vg.setFillColor(hotPal.eyeHot)
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.pop()
end

-- Brief impact glow & low cold slate-white mineral mist waves (Acts 3 & 4 -> HIGHLANDS omen)
local function drawSlamGlowAndColdMist(pBase, ef, fc, isLow)
  -- Short slam heat flare right on basalt mouth at ef = 198f (pBase = 0.55)
  if pBase >= MASK_SNAP_P and pBase < 0.70 then
    local u = seg(pBase, MASK_SNAP_P, 0.70)
    local a = (1 - u) * (1 - u) * 0.78
    if a > 0.02 then
      local r = 56 + 115 * easeOutCubic(u)
      vg.push()
      vg.translate(0, 56)
      vg.scale(1.0, 0.42)
      vg.mulAlpha(a)
      vg.setFillGradient(setRad(G_SLAM_GLOW, 0, 0, 6, 0, 0, r))
      vg.fillCircle(0, 0, r, 22)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end
  -- Concentric low cold mineral mist rings drifting out as the fissure clamps shut (338..450f)
  if ef < 338 then return end
  local ringCount = isLow and 1 or 3
  for k = 1, ringCount do
    local startF = 338 + (k - 1) * 24
    local u = seg(ef, startF, min(450, startF + 72))
    if u > 0.01 and u < 0.99 then
      local r = 44 + 210 * easeOutCubic(u)
      local a = sin(u * PI) * (isLow and 0.24 or (0.34 - (k - 1) * 0.06))
      vg.setStrokeColor(0.84, 0.90, 0.95, a)
      vg.setLineWidth(max(1.0, (3.2 - u * 1.8)))
      vg.strokeEllipse(0, 56, r, r * 0.40, 0, 32)
    end
  end
  -- Subtle cold haze cushion settling over the sealed scar (softly fades in final reveal 410..450f)
  if not isLow and ef >= 352 then
    local hzIn = smoothstep(seg(ef, 352, 396))
    local hzOut = 1.0 - smoothstep(seg(ef, 412, 450)) * 0.45
    local hzA = hzIn * hzOut * (0.30 + 0.06 * sin((fc or 0) * 0.04))
    vg.push()
    vg.translate(0, 56)
    vg.scale(1.0, 0.36)
    vg.mulAlpha(hzA)
    vg.setFillGradient(setRad(G_COOL_STEAM, 0, 0, 10, 0, 0, 152))
    vg.fillCircle(0, 0, 152, 22)
    vg.setFillGradient(nil)
    vg.pop()
  end
end

-- Soft ivory/slate dust plumes masking porcelain hands as they sink & dissolve in Act 4 (ef=296..356f)
local function drawHandDissolvePuffs(ef, isLow)
  if ef < 296 or ef > 356 then return end
  local u = seg(ef, 296, 356)
  local a = sin(u * PI) * (isLow and 0.28 or 0.50)
  if a <= 0.02 then return end
  local r = 20 + 24 * easeOutCubic(u)
  local liftY = u * 14
  for s = -1, 1, 2 do
    local hx = (s == -1) and lerp(-94, -82, u) or lerp(100, 88, u)
    local hy = ((s == -1) and 56 or 52) + 8 - liftY
    vg.push()
    vg.mulAlpha(a)
    vg.setFillGradient(setRad(G_COOL_STEAM, hx, hy, 2, hx, hy, r))
    vg.fillCircle(hx, hy, r, isLow and 10 or 14)
    vg.setFillGradient(nil)
    vg.pop()
  end
end

-- Compute Act 1/2 gauntlet state (LIMP drop, bounce, weak right-hand ground twitch -> Act 4 sink & mineral dissolve)
local function updateFallGauntlets(p, ef, hotHeat)
  local gl, gr = FALL_GAUNTLETS.left, FALL_GAUNTLETS.right
  if p < 0.22 then
    -- Act 1: hands tremble, slowly losing lift and cooling
    local t1 = seg(p, 0.00, 0.22)
    local shake = sin(p * 190) * (1 - t1 * 0.3) * 2.2
    gl.x = -76 + shake; gl.y = 30 + t1 * 8; gl.lift = -4 - t1 * 6; gl.rot = 0.14 + t1 * 0.14
    gl.pose = (p < 0.10) and "DORSAL" or "LIMP"
    gl.spread = lerp(0.68, 0.42, t1); gl.curl = lerp(0.22, 0.48, t1)
    gl.heat = hotHeat * (1 - t1 * 0.55)
    gl.grounded = false; gl.palmScale = 1.0
    gl.alpha = 1.0; gl.hidden = false

    gr.x = 84 - shake; gr.y = 22 + t1 * 12; gr.lift = 8 - t1 * 12; gr.rot = -0.18 - t1 * 0.18
    gr.pose = (p < 0.10) and "PALM_UP" or "LIMP"
    gr.spread = lerp(0.56, 0.40, t1); gr.curl = lerp(0.34, 0.50, t1)
    gr.heat = hotHeat * (1 - t1 * 0.55)
    gr.grounded = false; gr.palmScale = -1.0
    gr.alpha = 1.0; gr.hidden = false
  else
    -- Act 2+: drop by gravity onto basalt at p = 0.26, bounce dryly, right hand weak twitch
    local uDrop = seg(p, 0.22, 0.265)
    local uBounce = seg(p, 0.265, 0.31)
    local bounceY = (uBounce > 0 and uBounce < 1) and (-sin(uBounce * PI) * 8.5) or 0
    local uCool = seg(p, 0.22, 0.30)
    local handHeat = lerp(hotHeat * 0.45, 0.0, uCool)

    -- Act 4 burial: draw hands slightly inward, sink into mineral dust & dissolve cleanly (ef=296..348f)
    local uSink = seg(ef, 296, 348)
    local sinkDrop = easeInQuad(uSink) * 14.0
    local sinkFade = 1.0 - smoothstep(seg(ef, 310, 348))
    local sinkHide = (ef >= 348)
    if uSink > 0 then handHeat = handHeat * (1.0 - uSink) end

    gl.pose = "LIMP"
    gl.x = lerp(-76, -94, easeOutCubic(seg(p, 0.22, 0.31))) + uSink * 12.0
    gl.y = lerp(38, 56, easeInQuad(uDrop)) + bounceY + sinkDrop
    gl.lift = 0
    gl.rot = lerp(0.28, 0.62, easeOutCubic(seg(p, 0.22, 0.31)))
    gl.spread = lerp(0.42, 0.72, easeOutCubic(seg(p, 0.29, 0.45)))
    gl.curl = lerp(0.48, 0.18, easeOutCubic(seg(p, 0.29, 0.45)))
    gl.heat = handHeat; gl.grounded = (uDrop >= 0.99); gl.palmScale = 1.0
    gl.alpha = sinkFade; gl.hidden = sinkHide

    -- Right hand: lands slightly ahead, twitches clawing outward at p=0.33..0.44, then relaxes open
    local twitch = sin(seg(p, 0.33, 0.44) * PI)
    local twitchCurl = (p >= 0.33 and p <= 0.44) and (0.28 * twitch) or 0
    gr.pose = "LIMP"
    gr.x = lerp(84, 100, easeOutCubic(seg(p, 0.22, 0.31))) + twitch * 4.5 - uSink * 12.0
    gr.y = lerp(34, 52, easeInQuad(uDrop)) + bounceY * 0.85 + sinkDrop
    gr.lift = 0
    gr.rot = lerp(-0.36, -0.74, easeOutCubic(seg(p, 0.22, 0.31))) - twitch * 0.16
    gr.spread = lerp(0.40, 0.74, easeOutCubic(seg(p, 0.31, 0.46))) - twitch * 0.20
    gr.curl = max(0.14, lerp(0.50, 0.18, easeOutCubic(seg(p, 0.31, 0.46))) + twitchCurl)
    gr.heat = handHeat; gr.grounded = (uDrop >= 0.99); gr.palmScale = -1.0
    gr.alpha = sinkFade; gr.hidden = sinkHide
  end
  gl.worldOffX, gl.worldOffY = 0, 0
  gr.worldOffX, gr.worldOffY = 0, 0
  gl.rotWorld, gr.rotWorldMix = nil, 0
  gr.rotWorld, gr.rotWorldMix = nil, 0
end

-- Master DEATH_COLLAPSE renderer (invoked in boss local space inside abyssalMonolithRenderer.draw)
function M.draw(e, fc, world)
  if not e or not BODY_PARTS then return end
  local fCount = fc or 0
  local maxT = max(1, e.deathMaxTimer or 450)
  local pRaw = clamp01((e.deathProgress ~= nil) and e.deathProgress or (1.0 - ((e.deathTimer or 0) / maxT)))
  -- Preserve exact 0..281f Act 1-3 timing while dedicating 281..450f to full physical burial & HIGHLANDS reveal
  local ef = pRaw * maxT
  local p = min(0.7805, ef / 360)
  local isFullyBuried = (ef >= 354)
  local isLow = graphicsQuality.isLowQuality()
  local introMod = getIntroMod()

  local startPhase = e.deathStartPhase or (e.isPhase3 and 3 or (e.isEnraged and 2 or 1))
  local hotPal, hotGr = resolveStartPalette(startPhase)
  local vulnPal, vulnGr = selectPalette(true, false, false)
  local isHot = isFlickeringHot(p, fCount, startPhase)
  local pal = isHot and hotPal or vulnPal
  local gr = isHot and hotGr or vulnGr
  local isVuln = not isHot
  local isP2 = isHot and (startPhase >= 2)
  local isP3 = isHot and (startPhase == 3)

  local faceSign = (e.facing == -1) and -1 or 1
  local tremorAmp = 0
  if p < 0.22 then
    tremorAmp = 4.2 * (1 - p * 1.4)
  elseif p < 0.50 then
    tremorAmp = 1.4 * (1 - seg(p, 0.22, 0.50))
  elseif p >= MASK_SNAP_P and p < 0.60 then
    tremorAmp = 4.0 * (1 - seg(p, MASK_SNAP_P, 0.60))
  elseif ef >= 352 and ef < 394 then
    tremorAmp = 1.8 * (1 - seg(ef, 352, 394))
  end
  local tx = sin(fCount * 2.1 + ef * 0.16) * tremorAmp
  local ty = cos(fCount * 2.6 + ef * 0.12) * tremorAmp * 0.55

  -- Acts 1-3 slump & slam -> Act 4 heavy accelerating drop completely beneath basalt lip (bob: 106 -> 198)
  local act1U = smoothstep(seg(p, 0.00, 0.22))
  local act2U = smoothstep(seg(p, 0.22, 0.50))
  local slamU = easeInQuad(seg(p, 0.50, MASK_SNAP_P))
  local sinkU = smoothstep(seg(p, MASK_SNAP_P, 0.78))
  local sinkDeepU = easeInQuad(seg(ef, 281, 354))
  local bob = act1U * 8.0 + act2U * 24.0 + slamU * 28.0 + sinkU * 46.0 + sinkDeepU * 92.0
  local waistLean = 0.04 * act1U + 0.14 * act2U + 0.10 * slamU - 0.02 * sinkU + 0.06 * sinkDeepU
  local headTilt = 0.06 * act1U + 0.18 * act2U + 0.12 * slamU + 0.04 * sinkU + 0.08 * sinkDeepU
  local rimFlash = isHot and (0.35 * (1 - act1U)) or 0
  local splitPx = (startPhase == 3 and 4.0 or (startPhase == 2 and 2.2 or 0.0)) * (1 - act2U * 0.72)

  -- Spine magnetic misalignment + vertical pancake drop
  local cascadeU = smoothstep(seg(p, 0.30, 0.49))
  FALL_SPINE.gap = lerp(startPhase == 3 and 5.0 or (startPhase == 2 and 2.6 or 0.0), -2.4, cascadeU)
  FALL_SPINE.tier1X = sin(fCount * 1.4) * (1 - cascadeU) * 1.8 * act1U - 6.8 * cascadeU
  FALL_SPINE.tier2X = -sin(fCount * 1.8) * (1 - cascadeU) * 2.2 * act1U + 5.6 * cascadeU
  FALL_SPINE.spireX = -3.8 * cascadeU
  FALL_SPINE.finialLagY = -3.2 * cascadeU
  FALL_SPINE.cavityHeat = isHot and 0.65 or 0.0

  local eyeLit
  if p < 0.24 then
    eyeLit = 1.0
  elseif p < 0.55 then
    eyeLit = lerp(0.90, 0.50, seg(p, 0.24, 0.55))
  elseif p < 0.61 then
    eyeLit = lerp(0.50, 0.18, seg(p, 0.55, 0.61))
  else
    eyeLit = 0.0
  end
  FALL_EYE.slitOpen = lerp(0.85, 0.34, smoothstep(seg(p, 0.14, 0.60)))
  FALL_EYE.lookX = 0
  FALL_EYE.lookY = 0.25 * act2U
  FALL_EYE.flare = (p < 0.09) and (1 - p / 0.09) or 0
  FALL_EYE.crackGlow = (p >= 0.144 and p < 0.34) and (1 - seg(p, 0.144, 0.34)) or 0
  FALL_EYE.lit = eyeLit

  -- Intact Act 1 wings sag & shudder, then hide individually as each detached spec takes over
  for i = 1, 6 do
    local w = FALL_WINGS_LIVE[i]
    local sp = WING_FALL_SPECS[i]
    w.hidden = (p >= sp.t0)
    w.flare = lerp(0.18, -0.34, act1U) - (p >= 0.22 and seg(p, 0.22, sp.t0) * 0.26 or 0)
    w.dist = lerp(4, -2, act1U)
    w.elev = act1U * 8.0 + (p >= 0.22 and seg(p, 0.22, sp.t0) * 10.0 or 0)
    w.shudder = (p < sp.t0) and (0.4 + 0.6 * act1U) or 0
    w.heat = isHot and 0.8 or 0.0
    w.alpha = 1.0
  end

  -- Chains pull taut until exact snap beat p = 0.061 (elapsed = 22f)
  local snapped = (p >= CHAIN_SNAP_P)
  local taut = easeOutCubic(seg(p, 0.00, CHAIN_SNAP_P))
  FALL_CHAINS_LIVE.left.hidden = snapped
  FALL_CHAINS_LIVE.right.hidden = snapped
  FALL_CHAINS_LIVE.left.ang1 = -0.14 - 0.30 * taut
  FALL_CHAINS_LIVE.left.ang2 = -0.18 - 0.38 * taut
  FALL_CHAINS_LIVE.right.ang1 = 0.14 + 0.30 * taut
  FALL_CHAINS_LIVE.right.ang2 = 0.18 + 0.38 * taut
  FALL_CHAINS_LIVE.left.slack = 0
  FALL_CHAINS_LIVE.right.slack = 0

  updateFallGauntlets(p, ef, isHot and 0.85 or 0.12)

  -- Reopened hexagonal basalt fissure parameters (Acts 3 & 4 -> stays open while boss drops deep, then clamps shut)
  local useFissure = (introMod ~= nil and p >= 0.51)
  if useFissure then
    FISSURE_OPTS.tear = easeOutCubic(seg(p, 0.51, 0.58))
    if ef < 281 then
      FISSURE_OPTS.open = easeOutCubic(seg(p, 0.525, 0.60)) * 0.88
    elseif ef < 354 then
      FISSURE_OPTS.open = lerp(0.88, 0.58, smoothstep(seg(ef, 281, 354)))
    else
      FISSURE_OPTS.open = lerp(0.58, 0.0, smoothstep(seg(ef, 354, 394)))
    end
    if p < MASK_SNAP_P then
      FISSURE_OPTS.heat = lerp(0.0, 0.52, seg(p, 0.51, MASK_SNAP_P))
    elseif ef < 281 then
      FISSURE_OPTS.heat = lerp(0.52, 0.12, smoothstep(seg(p, MASK_SNAP_P, 0.78)))
    else
      FISSURE_OPTS.heat = lerp(0.12, 0.0, smoothstep(seg(ef, 281, 352)))
    end
    if isLow then
      FISSURE_OPTS.debris = 0
    elseif p < 0.68 then
      FISSURE_OPTS.debris = sin(seg(p, MASK_SNAP_P, 0.68) * PI)
    else
      FISSURE_OPTS.debris = 0
    end
  end

  -- Unmirrored falling Litocistos (world-relative snapshot matches live orbit space)
  if world ~= nil or e.deathLitocistos then
    drawFallingLitocistos(e, p, ef, fCount, hotPal, vulnPal, isLow)
  end

  vg.push()
  vg.scale(faceSign, 1)
  vg.translate(tx, ty)

  -- Reopened basalt chasm rear wall & radial cracks (beneath body & fallen props)
  if useFissure then
    introMod.drawFissureBack(FISSURE_OPTS, fCount)
  end

  -- Soft feathered ground shadow softening as the body enters the chasm
  local shadowEnv = useFissure and (1 - smoothstep(seg(p, MASK_SNAP_P, 0.72)) * 0.65) or 1.0
  if shadowEnv > 0.04 then
    vg.push()
    vg.translate(0, 56)
    vg.scale(1.0, 0.27)
    vg.mulAlpha(shadowEnv)
    local shR = 72 + 28 * act2U
    vg.setFillGradient(setRad(G_SOFT_SHADOW, 0, 0, 8, 0, 0, shR))
    vg.fillCircle(0, 0, shR, 20)
    vg.setFillGradient(nil)
    vg.pop()
  end

  -- Fallen/planted hand shadows & detached obsidian-and-gold wings
  hands.drawHandGroundShadows(e, 0, true, false, false, FALL_GAUNTLETS)
  drawPlungingAndPlantedWings(p, ef, fCount, hotPal, hotGr, vulnPal, vulnGr, rimFlash, isLow)

  -- Populate zero-GC clip context for body & mask
  CLIP_CTX.e = e; CLIP_CTX.bob = bob; CLIP_CTX.fc = fCount
  CLIP_CTX.isVuln = isVuln; CLIP_CTX.isP2 = isP2; CLIP_CTX.isP3 = isP3
  CLIP_CTX.pal = pal; CLIP_CTX.gr = gr; CLIP_CTX.splitPx = splitPx
  CLIP_CTX.waistLean = waistLean; CLIP_CTX.headTilt = headTilt
  CLIP_CTX.rimFlash = rimFlash; CLIP_CTX.p = p; CLIP_CTX.hotPal = hotPal
  CLIP_CTX.showBrokenMask = (p >= MASK_SNAP_P)
  CLIP_CTX.drawIntactWings = (p < 0.48)

  -- Sputtering vertical levitation filament (snaps at p=0.19)
  if isHot then
    drawFailingLevitationFilament(bob, p, fCount, hotPal)
  end

  if useFissure then
    -- Once completely underground (ef >= 354), skip clipped body draw so zero edge peeks past closed scar
    if not isFullyBuried then
      introMod.clipAboveFissure(FISSURE_OPTS, drawClippedReliquary)
    end
    introMod.drawFissureFrontLip(FISSURE_OPTS, fCount)
  else
    drawClippedReliquary()
  end

  -- Surgical eye glint cross in Act 1 entry & solitary bell-toll pulse in Act 3
  drawEyeFaultFlash(-70 + bob, p, hotPal)
  drawLastEyePulse(bob, waistLean, headTilt, p, hotPal)

  -- Shattered gold links & twin bicone plumb weights (p >= 0.061, pulled back in Act 4)
  drawBrokenChains(p, ef, fCount, hotPal, vulnPal)

  -- Shattered ivory porcelain mask shards bouncing off the front basalt lip, then pulled back in Act 4
  drawShatteredMaskShards(p, ef, vulnPal)

  -- Impact glow & concentric cold mineral mist waves (Acts 3 & 4 -> HIGHLANDS)
  drawSlamGlowAndColdMist(p, ef, fCount, isLow)

  -- Mineral cooling steam rising softly from collapsed blocks / sealed scar
  local steamAlpha = (ef < 281) and 1.0 or lerp(1.0, 0.35, seg(ef, 281, 450))
  drawMineralCoolingSteam(p, fCount, steamAlpha, isLow)

  -- Ivory/slate dust plumes over the dissolving porcelain hands (ef=296..356f)
  drawHandDissolvePuffs(ef, isLow)

  -- Disconnected porcelain hands resting open beside the buried relic, dissolving cleanly in Act 4
  hands.drawFloatingPorcelainHands(e, 0, fCount, isVuln, isP2, isP3, false, rimFlash * 0.6, FALL_GAUNTLETS, "front", false)

  vg.pop()
end

-- Continuous cooling sealed basalt/slate scar drawn beneath the post-death mist veil (zero GC)
function M.drawPostDeathSealedScar(postMist, fc)
  if not postMist or not postMist.x or not postMist.y then return end
  local fade = clamp01((postMist.timer or 0) / max(1, postMist.maxTimer or 45))
  if fade <= 0.01 then return end
  local fCount = fc or 0
  local isLow = graphicsQuality.isLowQuality()
  local introMod = getIntroMod()
  local faceSign = (postMist.facing == -1) and -1 or 1

  vg.push()
  vg.translate(postMist.x, postMist.y)
  vg.scale(faceSign, 1)
  vg.setLineCap("butt")
  vg.setLineJoin("miter")

  if introMod then
    vg.push()
    vg.mulAlpha(fade * 0.86)
    introMod.drawFissureBack(SEALED_SCAR_OPTS, fCount)
    introMod.drawFissureFrontLip(SEALED_SCAR_OPTS, fCount)
    vg.pop()
  end

  local hazeA = fade * (isLow and 0.16 or (0.30 + 0.05 * sin(fCount * 0.04)))
  if hazeA > 0.01 then
    vg.push()
    vg.translate(0, 56)
    vg.scale(1.0, 0.36)
    vg.mulAlpha(hazeA)
    vg.setFillGradient(setRad(G_COOL_STEAM, 0, 0, 12, 0, 0, isLow and 165 or 210))
    vg.fillCircle(0, 0, isLow and 165 or 210, isLow and 14 or 22)
    vg.setFillGradient(nil)
    vg.pop()
  end

  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

local G_MIST_HAZE_WARM = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(176, 184, 192, 0.18)" },
  { 0.30, "rgba(124, 134, 144, 0.72)" },
  { 0.66, "rgba(82, 92, 104, 0.95)" },
  { 1.00, "rgba(50, 58, 68, 0.99)" },
}))

local G_MIST_HAZE_COLD = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(182, 200, 212, 0.14)" },
  { 0.24, "rgba(142, 162, 176, 0.78)" },
  { 0.56, "rgba(96, 114, 128, 0.96)" },
  { 1.00, "rgba(58, 74, 86, 0.99)" },
}))

local G_MIST_BANK_DEEP = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(74, 92, 108, 0.86)" },
  { 0.48, "rgba(58, 74, 88, 0.54)" },
  { 1.00, "rgba(44, 58, 70, 0.00)" },
}))

local G_MIST_BANK_LIGHT = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(218, 232, 240, 0.68)" },
  { 0.46, "rgba(164, 184, 196, 0.38)" },
  { 1.00, "rgba(122, 142, 156, 0.00)" },
}))

local G_MIST_WISP_LIGHT = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(226, 238, 244, 0.26)" },
  { 0.48, "rgba(182, 200, 212, 0.14)" },
  { 1.00, "rgba(140, 160, 174, 0.00)" },
}))

local G_MIST_WISP_COOL = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(96, 118, 134, 0.28)" },
  { 0.50, "rgba(74, 94, 108, 0.14)" },
  { 1.00, "rgba(54, 70, 82, 0.00)" },
}))

local G_MIST_STEAM_CORE = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(224, 222, 216, 0.56)" },
  { 0.46, "rgba(162, 172, 180, 0.28)" },
  { 1.00, "rgba(104, 116, 128, 0.00)" },
}))

-- 14 slow, heavy radial/alpine mist banks (zero horizontal violence, distinct from Boss 2's haboob)
local MIST_BANKS = {
  { u = 0.12, v = 0.18, rx = 0.48, ry = 0.34, speed = 0.0014, phase = 0.06, layer = 1, alpha = 0.84 },
  { u = 0.46, v = 0.14, rx = 0.54, ry = 0.36, speed = 0.0012, phase = 0.31, layer = 1, alpha = 0.88 },
  { u = 0.82, v = 0.20, rx = 0.50, ry = 0.34, speed = 0.0015, phase = 0.58, layer = 1, alpha = 0.84 },
  { u = 0.16, v = 0.52, rx = 0.52, ry = 0.36, speed = 0.0013, phase = 0.22, layer = 1, alpha = 0.86 },
  { u = 0.52, v = 0.54, rx = 0.56, ry = 0.38, speed = 0.0010, phase = 0.47, layer = 1, alpha = 0.56 },
  { u = 0.86, v = 0.56, rx = 0.54, ry = 0.36, speed = 0.0014, phase = 0.73, layer = 1, alpha = 0.86 },
  { u = 0.24, v = 0.84, rx = 0.54, ry = 0.36, speed = 0.0012, phase = 0.89, layer = 1, alpha = 0.88 },
  { u = 0.72, v = 0.86, rx = 0.56, ry = 0.38, speed = 0.0013, phase = 0.15, layer = 1, alpha = 0.88 },
  { u = 0.10, v = 0.34, rx = 0.42, ry = 0.26, speed = 0.0024, phase = 0.18, layer = 2, alpha = 0.62 },
  { u = 0.44, v = 0.30, rx = 0.44, ry = 0.24, speed = 0.0022, phase = 0.44, layer = 2, alpha = 0.58 },
  { u = 0.78, v = 0.38, rx = 0.44, ry = 0.26, speed = 0.0026, phase = 0.69, layer = 2, alpha = 0.62 },
  { u = 0.28, v = 0.70, rx = 0.48, ry = 0.28, speed = 0.0021, phase = 0.83, layer = 2, alpha = 0.64 },
  { u = 0.62, v = 0.74, rx = 0.46, ry = 0.28, speed = 0.0023, phase = 0.35, layer = 2, alpha = 0.66 },
  { u = 0.90, v = 0.16, rx = 0.40, ry = 0.24, speed = 0.0025, phase = 0.56, layer = 2, alpha = 0.60 },
}

-- 8 soft elongated radial fog wisps (zero capsule/wire strokes, pure feathered mountain mist)
local MIST_STRATA = {
  { u = 0.12, v = 0.16, rx = 0.36, ry = 0.08, speed = 0.0030, phase = 0.08, light = true  },
  { u = 0.62, v = 0.24, rx = 0.42, ry = 0.09, speed = 0.0026, phase = 0.37, light = false },
  { u = 0.30, v = 0.38, rx = 0.34, ry = 0.07, speed = 0.0034, phase = 0.64, light = true  },
  { u = 0.78, v = 0.48, rx = 0.40, ry = 0.08, speed = 0.0028, phase = 0.89, light = false },
  { u = 0.16, v = 0.64, rx = 0.38, ry = 0.09, speed = 0.0032, phase = 0.21, light = true  },
  { u = 0.56, v = 0.74, rx = 0.44, ry = 0.10, speed = 0.0025, phase = 0.52, light = false },
  { u = 0.26, v = 0.86, rx = 0.36, ry = 0.08, speed = 0.0033, phase = 0.76, light = true  },
  { u = 0.84, v = 0.78, rx = 0.38, ry = 0.08, speed = 0.0029, phase = 0.43, light = true  },
}

-- 16 slow ascending mineral/frost motes drifting like cold mountain condensation
local MIST_MOTES = {
  { u = 0.08, v = 0.84, sz = 2.0, speed = 0.0034, phase = 0.05, sway = 14, bright = true  },
  { u = 0.16, v = 0.32, sz = 2.6, speed = 0.0026, phase = 0.21, sway = 18, bright = false },
  { u = 0.24, v = 0.68, sz = 1.8, speed = 0.0038, phase = 0.37, sway = 12, bright = true  },
  { u = 0.32, v = 0.48, sz = 2.4, speed = 0.0028, phase = 0.52, sway = 16, bright = false },
  { u = 0.40, v = 0.90, sz = 2.2, speed = 0.0032, phase = 0.68, sway = 15, bright = true  },
  { u = 0.48, v = 0.22, sz = 2.5, speed = 0.0025, phase = 0.81, sway = 19, bright = false },
  { u = 0.56, v = 0.74, sz = 1.9, speed = 0.0036, phase = 0.14, sway = 13, bright = true  },
  { u = 0.64, v = 0.38, sz = 2.8, speed = 0.0024, phase = 0.29, sway = 17, bright = false },
  { u = 0.72, v = 0.82, sz = 2.0, speed = 0.0033, phase = 0.44, sway = 14, bright = true  },
  { u = 0.80, v = 0.56, sz = 2.3, speed = 0.0029, phase = 0.59, sway = 18, bright = false },
  { u = 0.88, v = 0.92, sz = 2.1, speed = 0.0035, phase = 0.73, sway = 12, bright = true  },
  { u = 0.94, v = 0.30, sz = 2.4, speed = 0.0027, phase = 0.88, sway = 16, bright = false },
  { u = 0.20, v = 0.94, sz = 1.8, speed = 0.0037, phase = 0.11, sway = 15, bright = true  },
  { u = 0.44, v = 0.60, sz = 2.5, speed = 0.0028, phase = 0.41, sway = 18, bright = false },
  { u = 0.68, v = 0.16, sz = 1.9, speed = 0.0034, phase = 0.64, sway = 11, bright = true  },
  { u = 0.76, v = 0.70, sz = 2.3, speed = 0.0030, phase = 0.84, sway = 14, bright = true  },
}

-- Screen-space Thermal Steam -> Alpine Mineral Mist (distinct from Boss 2's diagonal haboob & lightning)
function M.drawScreenMist(world, player, cam, viewW, viewH, tFrame)
  if not world then return end
  local intensity, spread, coldBlend, postFade = 0, 0, 0, false
  local boss = world.currentBoss
  local anchorWx, anchorWy = 0, 56
  if boss and not boss.dead and boss.bossId == 2 and boss.actionState == "DEATH_COLLAPSE" and boss.deathMist and boss.deathMist.active then
    local dm = boss.deathMist
    intensity = clamp01(dm.intensity or 0)
    spread = clamp01(dm.spread or 0)
    coldBlend = clamp01(dm.coldBlend or 0)
    anchorWx = boss.deathAnchorX or boss.x or 0
    anchorWy = (boss.deathAnchorY or boss.y or 0) + 56
  elseif world.boss2PostDeathMist and (world.boss2PostDeathMist.timer or 0) > 0 then
    local pm = world.boss2PostDeathMist
    local u = clamp01((pm.timer or 0) / max(1, pm.maxTimer or 45))
    intensity = 0.24 * u * u
    spread = 1.0
    coldBlend = 1.0
    anchorWx = pm.x or 0
    anchorWy = (pm.y or 0) + 56
    postFade = true
  else
    return
  end
  if intensity <= 0.008 then return end

  local vw = max(1, viewW or 1280)
  local vh = max(1, viewH or 720)
  local fc = tFrame or 0
  local detail = not graphicsQuality.isPerformance()
  local minDim = min(vw, vh)
  local maxDim = max(vw, vh)
  local warmW = 1.0 - coldBlend

  -- Hero clarity eye & fissure origin in screen space
  local heroSx, heroSy = vw * 0.5, vh * 0.5
  local bossSx, bossSy = vw * 0.5, vh * 0.5
  if cam and cam.zoom and cam.zoom > 0 then
    if player then
      heroSx = (player.x - (cam.x or 0)) * cam.zoom
      heroSy = (player.y - (cam.y or 0)) * cam.zoom
    end
    bossSx = (anchorWx - (cam.x or 0)) * cam.zoom
    bossSy = (anchorWy - (cam.y or 0)) * cam.zoom
  end
  if heroSx < vw * 0.18 then heroSx = vw * 0.18 elseif heroSx > vw * 0.82 then heroSx = vw * 0.82 end
  if heroSy < vh * 0.20 then heroSy = vh * 0.20 elseif heroSy > vh * 0.80 then heroSy = vh * 0.80 end

  vg.push()
  vg.setIdentity()
  vg.setAlpha(1.0)
  vg.setLineCap("round")
  vg.setLineJoin("round")

  -- Layer 1: Radial mist veil with soft clarity eye centered on hero (masks crossfade cleanly)
  if not postFade then
    local spreadEnv = smoothstep(clamp01((spread - 0.12) / 0.56))
    local hazeA = min(0.99, intensity * (0.28 + 0.72 * spreadEnv))
    local r0 = minDim * 0.065
    local r1 = maxDim * 0.72
    if warmW > 0.01 then
      vg.push()
      vg.mulAlpha(hazeA * warmW)
      vg.setFillGradient(setRad(G_MIST_HAZE_WARM, heroSx, heroSy, r0, heroSx, heroSy, r1))
      vg.fillRect(0, 0, vw, vh)
      vg.setFillGradient(nil)
      vg.pop()
    end
    if coldBlend > 0.01 then
      vg.push()
      vg.mulAlpha(hazeA * coldBlend)
      vg.setFillGradient(setRad(G_MIST_HAZE_COLD, heroSx, heroSy, r0, heroSx, heroSy, r1))
      vg.fillRect(0, 0, vw, vh)
      vg.setFillGradient(nil)
      vg.pop()
    end

    -- Soft thermal steam bloom swelling directly out of the sealed fissure mouth
    local coreA = intensity * (0.48 + 0.36 * warmW)
    if coreA > 0.02 then
      local coreR = maxDim * (0.24 + 0.34 * spread)
      vg.push()
      vg.mulAlpha(coreA)
      vg.setFillGradient(setRad(G_MIST_STEAM_CORE, bossSx, bossSy, coreR * 0.05, bossSx, bossSy, coreR))
      vg.fillEllipse(bossSx, bossSy, coreR, coreR * 0.62, 0, detail and 24 or 16)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end

  -- Layer 2: Slow, heavy radial-blooming alpine mist banks (elliptical radial gradients, zero hard seams)
  local bankCount = detail and #MIST_BANKS or 10
  local bankSegs = detail and 26 or 18
  local spScale = postFade and 1.0 or smoothstep(clamp01(spread / 0.68))
  local bankScale = postFade and (intensity * 1.10) or (intensity * (0.34 + 0.66 * spScale))
  for i = 1, bankCount do
    local bk = MIST_BANKS[i]
    local wrapU = ((bk.u + fc * bk.speed + bk.phase) % 1.36) - 0.18
    local targetX = wrapU * vw
    local targetY = bk.v * vh + sin(fc * 0.018 + i * 1.7) * (vh * 0.024)
    local cx = postFade and targetX or lerp(bossSx, targetX, 0.35 + 0.65 * spScale)
    local cy = postFade and targetY or lerp(bossSy, targetY, 0.35 + 0.65 * spScale)
    local rx = max(10, bk.rx * maxDim * (0.72 + 0.36 * spScale))
    local ry = max(10, bk.ry * minDim * (0.78 + 0.30 * spScale))
    local cA = bk.alpha * bankScale
    if not detail then cA = min(0.98, cA * 1.16) end
    if cA > 0.015 then
      local squashY = ry / rx
      vg.push()
      vg.translate(cx, cy)
      vg.scale(1.0, squashY)
      if bk.layer == 1 then
        vg.push()
        vg.mulAlpha(cA)
        vg.setFillGradient(setRad(G_MIST_BANK_DEEP, 0, 0, rx * 0.06, 0, 0, rx))
        vg.fillCircle(0, 0, rx, bankSegs)
        vg.setFillGradient(nil)
        vg.pop()
      end
      if bk.layer == 2 or coldBlend > 0.25 then
        local litA = (bk.layer == 2) and (cA * 0.90) or (cA * 0.42 * coldBlend)
        vg.push()
        vg.mulAlpha(litA)
        vg.setFillGradient(setRad(G_MIST_BANK_LIGHT, 0, 0, rx * 0.05, 0, 0, rx))
        vg.fillCircle(0, 0, rx, bankSegs)
        vg.setFillGradient(nil)
        vg.pop()
      end
      vg.pop()
    end
  end

  -- Layer 3: Soft feathered elongated fog wisps (radial gradient ellipses, zero hard capsule edges)
  local strataStep = detail and 1 or 2
  local strataScale = min(1.0, intensity * (postFade and 1.15 or 0.90))
  local wispSegs = detail and 22 or 14
  for i = 1, #MIST_STRATA, strataStep do
    local st = MIST_STRATA[i]
    local prog = (st.u + fc * st.speed + st.phase) % 1
    local cx = (prog * 1.44 - 0.22) * vw
    local cy = st.v * vh + sin(fc * 0.016 + i) * 14
    local rx = max(24, st.rx * maxDim)
    local ry = max(10, st.ry * minDim)
    local wA = strataScale * (st.light and 0.72 or 0.68)
    if wA > 0.02 then
      vg.push()
      vg.translate(cx, cy)
      vg.scale(1.0, ry / rx)
      vg.mulAlpha(wA)
      vg.setFillGradient(setRad(st.light and G_MIST_WISP_LIGHT or G_MIST_WISP_COOL, 0, 0, rx * 0.04, 0, 0, rx))
      vg.fillCircle(0, 0, rx, wispSegs)
      vg.setFillGradient(nil)
      vg.pop()
    end
  end

  -- Layer 4: Slow ascending mineral/frost condensation motes
  local moteStep = detail and 1 or 2
  local moteEnv = postFade and clamp01(intensity / 0.22) or min(1.0, intensity * 1.15)
  for i = 1, #MIST_MOTES, moteStep do
    local mt = MIST_MOTES[i]
    local prog = (mt.phase + fc * mt.speed) % 1
    local px = mt.u * vw + sin(prog * TAU + i) * mt.sway
    local py = (1.08 - prog * 1.16) * vh
    local pulse = 0.70 + 0.30 * sin(fc * 0.08 + i * 1.9)
    local a = moteEnv * pulse * (mt.bright and 0.66 or 0.42)
    if a > 0.02 then
      if mt.bright then
        vg.setFillColor(0.90, 0.95, 0.98, a)
        vg.fillCircle(px, py, mt.sz, 6)
      else
        vg.setFillColor(0.68, 0.78, 0.84, a)
        vg.fillCircle(px, py, mt.sz * 1.15, 6)
      end
    end
  end

  vg.setFillGradient(nil)
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

-- Legacy compatibility proxy (renders clean sealed stone scar with decaying mist veil)
local SCAR_PROXY = { x = 0, y = 0, facing = 1, timer = 1, maxTimer = 1 }
function M.drawRelicRemains(rem, fc)
  if not rem or not rem.x or not rem.y then return end
  SCAR_PROXY.x = rem.x
  SCAR_PROXY.y = rem.y
  SCAR_PROXY.facing = rem.facing or 1
  local maxM = max(1, rem.mistMaxTimer or 180)
  SCAR_PROXY.timer = (rem.mistTimer ~= nil and rem.mistTimer > 0) and rem.mistTimer or (maxM * 0.5)
  SCAR_PROXY.maxTimer = maxM
  M.drawPostDeathSealedScar(SCAR_PROXY, fc)
end

-- Skip hint pill (mirrors apophisDeath.lua verbatim, tuned for bossId=2 / 360f / min=75f)
function M.clearSkipHint()
  SKIP_HIT_RECT.active = false
end

function M.isPointInSkipHint(x, y)
  if not SKIP_HIT_RECT.active or x == nil or y == nil then return false end
  return x >= SKIP_HIT_RECT.x and x <= SKIP_HIT_RECT.x + SKIP_HIT_RECT.w
    and y >= SKIP_HIT_RECT.y and y <= SKIP_HIT_RECT.y + SKIP_HIT_RECT.h
end

function M.drawSkipHint(boss, cam, viewW, viewH, _fonts, i18n, tFrame, isTouch, canSkip)
  SKIP_HIT_RECT.active = false
  if not canSkip or not boss or boss.bossId ~= 2 or boss.actionState ~= "DEATH_COLLAPSE" or boss.deathSkipping then
    return nil
  end
  local maxT = max(1, boss.deathMaxTimer or 450)
  local elapsed = max(0, maxT - (boss.deathTimer or 0))
  local p = clamp01(boss.deathProgress or (elapsed / maxT))
  if elapsed < 75 or p >= 0.90 then return nil end

  local vw = max(1, viewW or 1280)
  local vh = max(1, viewH or 720)
  local lb = (cam and cam.cinematic and cam.cinematic.letterboxProgress) or 0
  local barH = floor(vh * 0.11 * lb)
  if barH < 24 then return nil end

  local fadeIn = smoothstep(clamp01((elapsed - 75) / 18))
  local fadeOut = 1.0 - smoothstep(clamp01((p - 0.85) / 0.05))
  local pulse = 0.74 + 0.18 * sin((tFrame or 0) * 0.07)
  local alpha = fadeIn * fadeOut * pulse
  if alpha <= 0.02 then return nil end

  local labelKey = isTouch and "match.bossIntro.skipTouch" or "match.bossIntro.skipDesktop"
  local label = (i18n and i18n.t) and i18n.t(labelKey) or (isTouch and "TOCAR PARA PULAR" or "[ESPAÇO] PULAR")
  local font = theme.font("cinzel", isTouch and 11 or 11.5, 700)
  local textW = font:getWidth(label)
  local pillH = min(barH - 10, isTouch and 30 or 28)
  local pillW = textW + 26
  local rightMargin = (vw < vh) and 14 or 22
  local px = floor(vw - rightMargin - pillW)
  local py = floor(vh - barH * 0.5 - pillH * 0.5)

  local lg = love.graphics
  local prevFont = lg.getFont()
  lg.setColor(0.07, 0.05, 0.08, 0.78 * alpha)
  theme.drawChamferRect("fill", px, py, pillW, pillH, 5)
  lg.setLineWidth(1.0)
  lg.setColor(0.85, 0.69, 0.42, 0.54 * alpha)
  theme.drawChamferRect("line", px, py, pillW, pillH, 5)
  lg.setFont(font)
  lg.setColor(0.93, 0.89, 0.80, 0.94 * alpha)
  lg.printf(label, px, py + (pillH - font:getHeight()) * 0.5, pillW, "center")
  if prevFont then lg.setFont(prevFont) end
  lg.setColor(1, 1, 1, 1)

  SKIP_HIT_RECT.x = px - 10
  SKIP_HIT_RECT.y = py - 10
  SKIP_HIT_RECT.w = pillW + 20
  SKIP_HIT_RECT.h = pillH + 20
  SKIP_HIT_RECT.active = true
  return SKIP_HIT_RECT
end

function M.runZeroGcTest()
  assert(BODY_PARTS ~= nil, "abyssalMonolithDeath must be bound via bindParts")
  local dummyWorld = {}
  local dummyBoss = {
    x = 0, y = 0, facing = -1, actionState = "DEATH_COLLAPSE",
    deathMaxTimer = 450, deathTimer = 450, deathProgress = 0,
    deathStartPhase = 3, deathSeed = 2026,
    deathLitocistos = {
      { relX = 0, relY = -114 },
      { relX = -102, relY = 48 },
      { relX = 104, relY = 44 },
    },
  }
  local dummyWorld = { currentBoss = dummyBoss, boss2PostDeathMist = nil }
  local dummyPlayer = { x = 128, y = 128 }
  local dummyCam = { x = 0, y = 0, zoom = 1.0 }
  local dummyPostMist = { x = 128, y = 128, facing = -1, timer = 24, maxTimer = 45, coldBlend = 1.0, seed = 2026 }
  local dummyPostWorld = { currentBoss = nil, boss2PostDeathMist = dummyPostMist }
  local dummyMistState = { active = true, intensity = 0, spread = 0, coldBlend = 0, seed = 2026 }
  dummyBoss.deathMist = dummyMistState
  local scratchCanvas = love.graphics.newCanvas(256, 256)
  local canvasSpec = { scratchCanvas, stencil = true }
  local prevCanvas = love.graphics.getCanvas()
  local prevSpec = prevCanvas and { prevCanvas, stencil = true } or nil
  local prevVis = graphicsQuality.getVisualQuality()
  local function step(i)
    local p = ((i - 1) % 450) / 450
    local ef = p * 450
    dummyBoss.deathProgress = p
    dummyBoss.deathTimer = 450 * (1 - p)
    dummyMistState.intensity = (ef < 180) and (ef / 900) or ((ef < 356) and 0.85 or ((ef <= 404) and 1.0 or max(0, (450 - ef) / 46)))
    dummyMistState.spread = min(1.0, max(0, (ef - 79) / 277))
    dummyMistState.coldBlend = min(1.0, max(0, (ef - 79) / 325))
    love.graphics.setCanvas(canvasSpec)
    love.graphics.clear(0, 0, 0, 0)
    vg.setIdentity()
    vg.setAlpha(0.8)
    vg.translate(128, 128)
    M.draw(dummyBoss, i, dummyWorld)
    if ef >= 100 then
      M.drawScreenMist(dummyWorld, dummyPlayer, dummyCam, 256, 256, i)
    end
    if i >= 405 then
      vg.setIdentity()
      vg.setAlpha(0.8)
      dummyPostMist.timer = max(1, 450 - i)
      M.drawPostDeathSealedScar(dummyPostMist, i)
      M.drawScreenMist(dummyPostWorld, dummyPlayer, dummyCam, 256, 256, i)
    end
    if prevSpec then love.graphics.setCanvas(prevSpec) else love.graphics.setCanvas() end
  end

  -- Warmup (both high and low modes covering i=1..450 incl. p=0 eye flash, wing retraction & sealed scar)
  graphicsQuality.setVisualQuality("high")
  step(1)
  for i = 1, 24 do step(i * 19) end
  step(420)
  graphicsQuality.setVisualQuality("low")
  step(1)
  for i = 1, 9 do step(i * 50) end
  step(420)

  local origTri = love.math.triangulate
  local prevJit = jit and jit.status and jit.status()
  local triCalls = 0
  local function triHook(...)
    triCalls = triCalls + 1
    return origTri(...)
  end

  local ok, err = pcall(function()
    love.math.triangulate = triHook
    if jit and jit.off then jit.off(); jit.flush() end
    graphicsQuality.setVisualQuality("high")
    step(1)
    local deltas = {}
    for _, qMode in ipairs({ "high", "low" }) do
      graphicsQuality.setVisualQuality(qMode)
      -- Full unmeasured sweep ensures one-time shader/table caches are warm before strict 0.5KB check
      for i = 1, 12 do step(i) end
      collectgarbage("collect")
      collectgarbage("collect")
      collectgarbage("stop")
      local memBefore = collectgarbage("count")
      for i = 1, 450 do
        step(i)
      end
      deltas[qMode] = collectgarbage("count") - memBefore
      collectgarbage("restart")
    end
    -- Warm-path check (frames 2..450 with JIT still off): proves zero per-frame Lua allocs after frame 1
    graphicsQuality.setVisualQuality("high")
    collectgarbage("collect"); collectgarbage("collect"); collectgarbage("stop")
    step(1)
    local steadyBefore = collectgarbage("count")
    for i = 2, 450 do step(i) end
    local steadyHigh = collectgarbage("count") - steadyBefore
    collectgarbage("restart")
    love.math.triangulate = origTri
    if prevJit and jit and jit.on then jit.on() end
    print(string.format("[UNIT BOSS2 DEATH ZERO-GC] 450f high_cold=%.2fKB high_steady=%.2fKB low=%.2fKB tri=%d", deltas.high, steadyHigh, deltas.low, triCalls))
    assert(triCalls == 0, string.format("Boss 2 death zero-GC triggered triangulate %d times", triCalls))
    assert(steadyHigh <= 0.5 and deltas.low <= 0.5,
      string.format("Boss 2 death steady zero-GC exceeded 0.5KB: high=%.2fKB low=%.2fKB", steadyHigh, deltas.low))
    assert(abs(vg.getAlpha() - 0.8) < 1e-4, "vg alpha leaked during Boss 2 death render")
  end)
  graphicsQuality.setVisualQuality(prevVis)
  collectgarbage("restart")
  love.math.triangulate = origTri
  if prevJit and jit and jit.on then jit.on() end
  scratchCanvas:release()
  love.graphics.setColor(1, 1, 1, 1)
  if not ok then error(err) end
  return true
end

return M
