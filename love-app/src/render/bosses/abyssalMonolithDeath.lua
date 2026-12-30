-- Boss 3 (Campaign) / bossId=2: Ignis Lithos, o Monólito Abissal — "Colapso do Relicário"
-- Zero-GC 4-act DEATH_COLLAPSE renderer (360f / 6.0s), strictly convex geometry (tri=0).
-- Phase 2 implements Acts 1 & 2 (plus grounded hold for p > 0.50 until Phase 3 adds Acts 3 & 4):
--   Act 1 (0.00..0.22): magnetic palette flicker, eye flash, levitation cut, Litocistos fall,
--                       hairline porcelain mask crack, twin gold diamond chains snap & scatter.
--   Act 2 (0.22..0.50): porcelain hands cool/slam/twitch LIMP, staggered 6-wing tip-planted plunge,
--                       spine cascade misalignment + mineral cooling steam.

local vg = require("src.render.vg")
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

function M.bindParts(parts)
  BODY_PARTS = parts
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
local function drawBiconePlumb(cx, cy, rot, pal, alpha)
  if alpha <= 0.02 then return end
  vg.push()
  vg.mulAlpha(alpha)
  vg.translate(cx, cy)
  vg.rotate(rot)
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

-- Falling & cracking Litocistos snapshotted from live orbitals
local function drawFallingLitocistos(e, p, fc, hotPal, vulnPal)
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
      -- Split cracked Litocisto resting quietly on basalt (two convex trapezoid halves)
      local uSet = seg(p, dropEnd + delay, dropEnd + delay + 0.08)
      local split = 3.5 + 4.5 * easeOutCubic(uSet)
      local dustA = sin(uSet * PI) * 0.55
      if dustA > 0.02 then
        vg.setFillGradient(setRad(G_DUST_PUFF, landX, landY + 4, 2, landX, landY + 4, 26))
        vg.fillCircle(landX, landY + 4, 26, 14)
        vg.setFillGradient(nil)
      end
      vg.setFillColor(0.03, 0.02, 0.04, 0.36)
      vg.fillEllipse(landX, landY + 6, 17, 5, 0, 12)
      for side = -1, 1, 2 do
        vg.push()
        vg.translate(landX + side * split, landY + 2)
        vg.rotate(side * (0.28 + 0.20 * easeOutCubic(uSet)))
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

-- Snap burst & scattered gold links + twin heavy 3D bicone plumb weights
local function drawBrokenChains(p, fc, hotPal, vulnPal)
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
  -- 14 scattered diamond links with single damped basalt bounce
  for i = 1, #CHAIN_LINKS do
    local lk = CHAIN_LINKS[i]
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
    if u >= 0.99 then
      vg.setFillColor(0.03, 0.02, 0.04, 0.26)
      vg.fillEllipse(cx, cy + 2.5, lk.sz * 1.4, lk.sz * 0.65, 0, 8)
    end
    drawSingleGoldLink(cx, cy, rot, lk.sz, pal, 0.96)
  end

  -- Twin heavy 3D bicone plumb weights landing cleanly on basalt
  for i = 1, #PLUMB_SPECS do
    local pb = PLUMB_SPECS[i]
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
    vg.setFillColor(0.03, 0.02, 0.04, 0.14 + 0.26 * ux)
    vg.fillEllipse(cx, pb.ly + 4, 7.5, 2.8, 0, 10)
    drawBiconePlumb(cx, cy, rot, pal, 1.0)
  end
end

-- Detached obsidian-and-gold wings plunging & planting blade-tip-first into the basalt
local function drawPlungingAndPlantedWings(p, fc, hotPal, hotGr, vulnPal, vulnGr, rimFlash)
  local drawSingleWing = BODY_PARTS and BODY_PARTS.drawSingleWing
  local wingDefs = BODY_PARTS and BODY_PARTS.WING_DEFS
  if not drawSingleWing or not wingDefs then return end

  for i = 1, #WING_FALL_SPECS do
    local sp = WING_FALL_SPECS[i]
    if p >= sp.t0 then
      local def = wingDefs[sp.tier]
      local u = seg(p, sp.t0, sp.t0 + sp.dur)
      local useHot = (u < 0.35 and p < 0.32 and ((floor(fc * 0.4 + i) % 2) == 0))
      local pal = useHot and hotPal or vulnPal
      local gr = useHot and hotGr or vulnGr

      -- Compute exact root coordinates from tip anchor so planted blade pierces basalt cleanly
      local startTipX = sp.startX + cos(sp.startRot) * def.len
      local startTipY = sp.startY + sin(sp.startRot) * def.len
      local curTipX, curTipY, rot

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
        curTipX, curTipY = sp.tipX, sp.tipY
        rot = sp.landRot + wobble
        -- Dust puff right at blade-tip impact point
        if uSet < 0.99 then
          local puffA = sin(uSet * PI) * 0.58
          local puffR = 14 + 28 * easeOutCubic(uSet)
          vg.setFillGradient(setRad(G_DUST_PUFF, sp.tipX, sp.tipY + 2, 2, sp.tipX, sp.tipY + 2, puffR))
          vg.fillCircle(sp.tipX, sp.tipY + 2, puffR, 14)
          vg.setFillGradient(nil)
          -- Tiny chipped basalt wedges popping beside planted blade
          local chipH = sin(uSet * PI) * 14
          for k = -1, 1, 2 do
            local cx = sp.tipX + k * (8 + 18 * uSet)
            local cy = sp.tipY + 2 - chipH
            vg.setFillColor("#343a44", puffA)
            vg.fillEllipse(cx, cy, 3.2, 2.0, k * uSet * 2.1, 6)
          end
        end
        -- Soft radial oblique basalt contact shadow anchored tightly to the blade tip
        vg.push()
        vg.translate(sp.tipX + sp.side * 10, sp.tipY + 2)
        vg.scale(1.0, 0.30)
        vg.setFillGradient(setRad(G_SOFT_SHADOW, 0, 0, 2, 0, 0, 26))
        vg.fillCircle(0, 0, 26, 14)
        vg.setFillGradient(nil)
        vg.pop()
      end

      local rx = curTipX - cos(rot) * def.len
      local ry = curTipY - sin(rot) * def.len
      drawSingleWing(rx, ry, rot, sp.side, sp.tier, def, pal, gr, fc, sp.idx, not useHot, false, false, 0.0, rimFlash * 0.4, false)
    end
  end
end

-- Soft mineral cooling steam rising slowly from cracked spine joints & fallen plates
local function drawMineralCoolingSteam(p, fc, alphaMult)
  if p < 0.24 or alphaMult <= 0.02 then return end
  local env = smoothstep(seg(p, 0.24, 0.40)) * alphaMult
  for i = 1, #STEAM_PUFFS do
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

-- Compute Act 1/2 gauntlet state (LIMP drop, bounce, weak right-hand ground twitch -> open rest)
local function updateFallGauntlets(p, hotHeat)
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

    gr.x = 84 - shake; gr.y = 22 + t1 * 12; gr.lift = 8 - t1 * 12; gr.rot = -0.18 - t1 * 0.18
    gr.pose = (p < 0.10) and "PALM_UP" or "LIMP"
    gr.spread = lerp(0.56, 0.40, t1); gr.curl = lerp(0.34, 0.50, t1)
    gr.heat = hotHeat * (1 - t1 * 0.55)
    gr.grounded = false; gr.palmScale = -1.0
  else
    -- Act 2+: drop by gravity onto basalt at p = 0.26, bounce dryly, right hand weak twitch
    local uDrop = seg(p, 0.22, 0.265)
    local uBounce = seg(p, 0.265, 0.31)
    local bounceY = (uBounce > 0 and uBounce < 1) and (-sin(uBounce * PI) * 8.5) or 0
    local uCool = seg(p, 0.22, 0.30)
    local handHeat = lerp(hotHeat * 0.45, 0.0, uCool)

    gl.pose = "LIMP"
    gl.x = lerp(-76, -94, easeOutCubic(seg(p, 0.22, 0.31)))
    gl.y = lerp(38, 56, easeInQuad(uDrop)) + bounceY
    gl.lift = 0
    gl.rot = lerp(0.28, 0.62, easeOutCubic(seg(p, 0.22, 0.31)))
    gl.spread = lerp(0.42, 0.72, easeOutCubic(seg(p, 0.29, 0.45)))
    gl.curl = lerp(0.48, 0.18, easeOutCubic(seg(p, 0.29, 0.45)))
    gl.heat = handHeat; gl.grounded = (uDrop >= 0.99); gl.palmScale = 1.0

    -- Right hand: lands slightly ahead, twitches clawing outward at p=0.33..0.44, then relaxes open
    local twitch = sin(seg(p, 0.33, 0.44) * PI)
    local twitchCurl = (p >= 0.33 and p <= 0.44) and (0.28 * twitch) or 0
    gr.pose = "LIMP"
    gr.x = lerp(84, 100, easeOutCubic(seg(p, 0.22, 0.31))) + twitch * 4.5
    gr.y = lerp(34, 52, easeInQuad(uDrop)) + bounceY * 0.85
    gr.lift = 0
    gr.rot = lerp(-0.36, -0.74, easeOutCubic(seg(p, 0.22, 0.31))) - twitch * 0.16
    gr.spread = lerp(0.40, 0.74, easeOutCubic(seg(p, 0.31, 0.46))) - twitch * 0.20
    gr.curl = max(0.14, lerp(0.50, 0.18, easeOutCubic(seg(p, 0.31, 0.46))) + twitchCurl)
    gr.heat = handHeat; gr.grounded = (uDrop >= 0.99); gr.palmScale = -1.0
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
  local maxT = max(1, e.deathMaxTimer or 360)
  local p = clamp01((e.deathProgress ~= nil) and e.deathProgress or (1.0 - ((e.deathTimer or 0) / maxT)))
  if p >= 0.999 then return end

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
  local tremorAmp = (p < 0.22) and (4.2 * (1 - p * 1.4)) or ((p < 0.50) and (1.4 * (1 - seg(p, 0.22, 0.50))) or 0)
  local tx = sin(fCount * 2.1 + p * 60) * tremorAmp
  local ty = cos(fCount * 2.6 + p * 45) * tremorAmp * 0.55

  -- Lower spine cascade & body slump through Acts 1-2 (holds cleanly for p > 0.50 until Phase 3)
  local act1U = smoothstep(seg(p, 0.00, 0.22))
  local act2U = smoothstep(seg(p, 0.22, 0.50))
  local bob = act1U * 8.0 + act2U * 24.0
  local waistLean = 0.04 * act1U + 0.14 * act2U
  local headTilt = 0.06 * act1U + 0.18 * act2U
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

  FALL_EYE.slitOpen = lerp(0.85, 0.38, smoothstep(seg(p, 0.14, 0.48)))
  FALL_EYE.lookX = 0
  FALL_EYE.lookY = 0.25 * act2U
  FALL_EYE.flare = (p < 0.09) and (1 - p / 0.09) or 0
  FALL_EYE.crackGlow = (p >= 0.144 and p < 0.34) and (1 - seg(p, 0.144, 0.34)) or 0
  FALL_EYE.lit = (p < 0.24) and 1.0 or lerp(0.90, 0.50, seg(p, 0.24, 0.50))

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

  updateFallGauntlets(p, isHot and 0.85 or 0.12)

  -- Unmirrored falling Litocistos (world-relative snapshot matches live orbit space)
  if world ~= nil or e.deathLitocistos then
    drawFallingLitocistos(e, p, fCount, hotPal, vulnPal)
  end

  vg.push()
  vg.scale(faceSign, 1)
  vg.translate(tx, ty)

  -- Soft feathered ground shadow spreading gently as monolith slumps downward
  vg.push()
  vg.translate(0, 56)
  vg.scale(1.0, 0.27)
  local shR = 72 + 28 * act2U
  vg.setFillGradient(setRad(G_SOFT_SHADOW, 0, 0, 8, 0, 0, shR))
  vg.fillCircle(0, 0, shR, 20)
  vg.setFillGradient(nil)
  vg.pop()

  -- Fallen/planted hand shadows & hands
  hands.drawHandGroundShadows(e, 0, true, false, false, FALL_GAUNTLETS)

  -- Rear detached wings (planted obsidian blades behind body)
  drawPlungingAndPlantedWings(p, fCount, hotPal, hotGr, vulnPal, vulnGr, rimFlash)

  -- Falling spine, obelisk, waist blocks & detached finial
  BODY_PARTS.drawLowerSpineAndObelisk(bob, fCount, isVuln, isP2, isP3, pal, gr, FALL_SPINE, 0, waistLean, rimFlash)

  -- Sputtering vertical levitation filament (snaps at p=0.19)
  if isHot then
    drawFailingLevitationFilament(bob, p, fCount, hotPal)
  end

  -- Upper body articulated around WAIST_PIVOT_Y (-12 + bob)
  vg.push()
  vg.translate(0, -12 + bob)
  vg.rotate(waistLean)
  vg.translate(0, -(-12 + bob))

  BODY_PARTS.drawHexChestTorso(bob, fCount, isVuln, isP2, isP3, pal, gr, splitPx, rimFlash)
  BODY_PARTS.drawReliquaryHead(e, bob, fCount, isVuln, isP2, isP3, false, false, pal, gr, headTilt, FALL_EYE, rimFlash)
  drawMaskCrackOverlay(bob, p, headTilt, hotPal)

  -- Intact Act 1 wings & taut pre-snap diamond chains
  BODY_PARTS.drawWingsAndChainsPass(bob, fCount, isVuln, isP2, isP3, false, pal, gr, FALL_WINGS_LIVE, FALL_CHAINS_LIVE, waistLean, 0, rimFlash, "front")
  vg.pop()

  -- Surgical eye glint cross in Act 1 entry
  drawEyeFaultFlash(-70 + bob, p, hotPal)

  -- Shattered gold links & twin bicone plumb weights (p >= 0.061)
  drawBrokenChains(p, fCount, hotPal, vulnPal)

  -- Mineral cooling steam rising softly from collapsed blocks (Act 2+)
  drawMineralCoolingSteam(p, fCount, 1.0)

  -- Disconnected porcelain hands (cooling, falling, dry bounce & right-hand weak twitch)
  hands.drawFloatingPorcelainHands(e, 0, fCount, isVuln, isP2, isP3, false, rimFlash * 0.6, FALL_GAUNTLETS, "front", false)

  vg.pop()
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
  local maxT = max(1, boss.deathMaxTimer or 360)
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
    deathMaxTimer = 360, deathTimer = 360, deathProgress = 0,
    deathStartPhase = 3, deathSeed = 2026,
    deathLitocistos = {
      { relX = 0, relY = -114 },
      { relX = -102, relY = 48 },
      { relX = 104, relY = 44 },
    },
  }
  local scratchCanvas = love.graphics.newCanvas(256, 256)
  local prevCanvas = love.graphics.getCanvas()
  local function step(i)
    local p = ((i - 1) % 240) / 240
    dummyBoss.deathProgress = p
    dummyBoss.deathTimer = 360 * (1 - p)
    love.graphics.setCanvas(scratchCanvas)
    love.graphics.clear(0, 0, 0, 0)
    vg.setIdentity()
    vg.setAlpha(0.8)
    vg.translate(128, 128)
    M.draw(dummyBoss, i, dummyWorld)
    love.graphics.setCanvas(prevCanvas)
  end

  -- Warmup
  for i = 1, 12 do step(i) end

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
    collectgarbage("collect")
    collectgarbage("collect")
    collectgarbage("stop")
    local memBefore = collectgarbage("count")
    for i = 1, 240 do
      step(20 + i)
    end
    local deltaKb = collectgarbage("count") - memBefore
    collectgarbage("restart")
    love.math.triangulate = origTri
    if prevJit and jit and jit.on then jit.on() end
    print(string.format("[UNIT BOSS2 DEATH FASE2 ZERO-GC] 240f delta=%.2fKB tri=%d", deltaKb, triCalls))
    assert(triCalls == 0, string.format("Boss 2 death zero-GC triggered triangulate %d times", triCalls))
    assert(deltaKb <= 0.5, string.format("Boss 2 death zero-GC exceeded 0.5KB: %.2fKB", deltaKb))
    assert(abs(vg.getAlpha() - 0.8) < 1e-4, "vg alpha leaked during Boss 2 death render")
  end)
  collectgarbage("restart")
  love.math.triangulate = origTri
  if prevJit and jit and jit.on then jit.on() end
  scratchCanvas:release()
  love.graphics.setColor(1, 1, 1, 1)
  if not ok then error(err) end
  return true
end

return M
