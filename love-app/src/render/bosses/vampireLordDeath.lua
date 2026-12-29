-- Boss 1: Lorde Vampírico — Morte de 5s (300f): Grande Nuvem Negra de 96 Morcegos & Dispersão em 360°
-- Zero-GC module: pre-allocated bat table, pre-compiled radial mist descriptors, strictly convex geometry (tri=0).

local vg = require("src.render.vg")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local floor = math.floor
local PI = math.pi
local TAU = PI * 2
local GOLDEN_ANGLE = 2.399963229728653

M.BAT_COUNT = 96

local BODY_PARTS = nil

function M.bindParts(parts)
  BODY_PARTS = parts
end

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

local function smoothstep(t)
  local c = clamp01(t)
  return c * c * (3 - 2 * c)
end

local function seg(p, a, b)
  return clamp01((p - a) / max(1e-5, b - a))
end

local function hashUnit(n)
  local s = sin(n * 12.9898 + 78.233) * 43758.5453
  return s - floor(s)
end

-- Reusable radial gradient descriptors (zero per-frame allocations)
local function makeRadDesc(compiled)
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId,
  }
end

local function setRad(g, x0, y0, r0, x1, y1, r1)
  g.x0, g.y0, g.r0, g.x1, g.y1, g.r1 = x0, y0, max(0, r0), x1, y1, max(0.001, r1)
  return g
end

-- Dense opaque-core obsidian smoke puffs (reads strongly over dark vampire stone)
local G_BLACK_MIST_SOFT = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(4, 1, 7, 0.92)" },
  { 0.45, "rgba(8, 2, 13, 0.68)" },
  { 0.78, "rgba(18, 4, 22, 0.28)" },
  { 1.00, "rgba(18, 4, 22, 0.00)" },
}))

local G_CRIMSON_CORE_MIST = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(108, 8, 28, 0.44)" },
  { 0.50, "rgba(44, 3, 14, 0.20)" },
  { 1.00, "rgba(12, 2, 10, 0.00)" },
}))

-- High-contrast gothic palette across 3 depth tiers
local TIER_BODY = { "#0d0209", "#17040d", "#210510" }
local TIER_EYE  = { "#ff2952", "#ff3b60", "#ff5c7c" }
local TIER_RIM  = {
  "rgba(210, 48, 82, 0.62)",
  "rgba(255, 96, 126, 0.84)",
  "rgba(255, 198, 118, 0.92)",
}

-- Dedicated vortex palettes so bat wings read clearly against dense Act 2 obsidian smoke
local VORTEX_BODY = { "#200612", "#2e0a1a", "#3e0e22" }
local VORTEX_RIM  = {
  "rgba(185, 42, 72, 0.48)",
  "rgba(220, 64, 92, 0.62)",
  "rgba(242, 162, 114, 0.74)",
}

-- Pre-allocated table of 96 articulated bats (zero per-frame allocations)
-- Tier 1: 36 distant | Tier 2: 36 mid | Tier 3: 24 foreground
local BATS = {}
for i = 1, M.BAT_COUNT do
  local h1 = hashUnit(i * 1.37 + 0.13)
  local h2 = hashUnit(i * 2.91 + 0.47)
  local h3 = hashUnit(i * 4.19 + 0.81)
  local h4 = hashUnit(i * 6.07 + 0.29)
  local h5 = hashUnit(i * 7.83 + 0.61)

  local tier
  if i <= 36 then
    tier = 1
  elseif i <= 72 then
    tier = 2
  else
    tier = 3
  end

  local baseSpan, maxDist
  if tier == 1 then
    baseSpan = 5.8 + h2 * 2.4
    maxDist = 460 + h3 * 220
  elseif tier == 2 then
    baseSpan = 8.4 + h2 * 2.8
    maxDist = 360 + h3 * 210
  else
    baseSpan = 11.2 + h2 * 3.6
    maxDist = 290 + h3 * 200
  end

  -- Staggered early emergence so all 96 bats are already swarming clearly at p=0.34
  local spawnP
  if i <= 12 then
    spawnP = 0.08 + (i - 1) * (0.10 / 12) + h4 * 0.012
  elseif i <= 64 then
    spawnP = 0.16 + h4 * 0.12
  else
    spawnP = 0.24 + h4 * 0.08
  end

  local escapeAng = ((i - 1) * GOLDEN_ANGLE + (h1 - 0.5) * 0.34) % TAU
  local swirlDir = (i % 2 == 0) and 1 or -1
  local orbitR = 32 + h2 * 82 + (tier - 1) * 20
  if i % 3 == 0 then orbitR = orbitR * 1.32 end
  BATS[i] = {
    tier = tier,
    escapeAng = escapeAng,
    spawnP = spawnP,
    scatterDelay = h5 * 0.08,
    hs = baseSpan,
    maxDist = maxDist,
    orbitR = orbitR,
    orbitSpeed = swirlDir * (4.6 + h3 * 3.2),
    orbitPhase = escapeAng - swirlDir * (0.55 + h1 * 1.3),
    swirlDir = swirlDir,
    curveAmp = (h1 - 0.5) * 90,
    bobAmp = 6 + h2 * 14,
    bobFreq = 4.5 + h3 * 4.5,
    flapFreq = 0.48 + h4 * 0.34,
    flapPhase = h5 * TAU,
    yLift = 12 + h3 * 26,
  }
end

local function drawMistPuff(x, y, r, alpha, isCrimson)
  if alpha <= 0.008 or r <= 2 then return end
  vg.push()
  vg.mulAlpha(alpha)
  local g = isCrimson and G_CRIMSON_CORE_MIST or G_BLACK_MIST_SOFT
  vg.setFillGradient(setRad(g, x, y, max(2, r * 0.05), x, y, r))
  vg.fillCircle(x, y, r, 16)
  vg.setFillGradient(nil)
  vg.pop()
end

-- Exact vortex position helper (guarantees zero-pop handoff into 360 scatter at p == scatterP)
local function evalBatVortexPos(b, pNow, seed)
  local lifeU = seg(pNow, b.spawnP, 0.48)
  local rEase = smoothstep(min(1.0, lifeU * 1.35))
  local ang = b.orbitPhase + b.orbitSpeed * lifeU + sin(seed * 0.01 + pNow * 9.0) * 0.22
  local rx = b.orbitR * rEase * (1.0 + 0.22 * smoothstep(seg(pNow, 0.30, 0.48)))
  local ry = rx * 0.72
  local bx = cos(ang) * rx
  local by = -6 + sin(ang) * ry - b.yLift * 0.32 * sin(lifeU * PI * 0.85)
  local heading = ang + (b.swirlDir * PI * 0.5)
  return bx, by, heading
end

local function drawBatLayer(tierFilter, p, fc, seed, globalFade)
  local drawBat = BODY_PARTS and BODY_PARTS.drawArticulatedBat
  if not drawBat then return end
  local bodyCol = TIER_BODY[tierFilter]
  local eyeCol = TIER_EYE[tierFilter]
  local rimCol = TIER_RIM[tierFilter]
  local vBodyCol = VORTEX_BODY[tierFilter]
  local vRimCol = VORTEX_RIM[tierFilter]

  for i = 1, M.BAT_COUNT do
    local b = BATS[i]
    if b.tier == tierFilter and p >= b.spawnP then
      local scatterP = 0.44 + b.scatterDelay
      local inAlpha = clamp01((p - b.spawnP) / 0.05)
      local bx, by, heading, outAlpha
      local puffAlpha = 0
      local ptx, pty = 0, 0
      local useBody, useRim

      if p < scatterP then
        bx, by, heading = evalBatVortexPos(b, p, seed + i)
        outAlpha = 1.0
        useBody = vBodyCol
        useRim = vRimCol
      else
        local sx, sy = evalBatVortexPos(b, scatterP, seed + i)
        local uOut = seg(p, scatterP, 0.96 + (i % 5) * 0.008)
        local inv = 1.0 - uOut
        local travel = b.maxDist * (0.35 * uOut + 0.65 * (1.0 - inv * inv * inv * 0.4 - inv * inv * 0.6))
        local dirAng = b.escapeAng + (seed % 100) * 0.002
        local ca, sa = cos(dirAng), sin(dirAng)
        local perpX, perpY = -sa, ca
        local lat = sin(uOut * PI) * b.curveAmp + sin(uOut * b.bobFreq + b.flapPhase) * b.bobAmp
        bx = sx + ca * travel + perpX * lat
        by = sy + sa * travel + perpY * lat - sin(uOut * PI) * b.yLift

        local dLat = cos(uOut * PI) * b.curveAmp * 0.0055
        heading = dirAng + dLat
        outAlpha = 1.0 - smoothstep(seg(uOut, 0.72, 1.00))
        useBody = bodyCol
        useRim = rimCol
        if tierFilter == 3 then
          puffAlpha = sin(uOut * PI) * 0.36 * outAlpha
          ptx = bx - ca * (b.hs * 1.15)
          pty = by - sa * (b.hs * 1.15)
        end
      end

      local finalA = inAlpha * outAlpha * globalFade
      if finalA > 0.015 then
        local flap = sin(fc * b.flapFreq + b.flapPhase) * (b.hs * 0.44)
        -- Aerodynamic tilt preserving iconic upright open-winged bat silhouette (never inverted 180°)
        local rawTilt = sin(heading) * 0.28 + cos(heading) * 0.34
        local tilt = max(-0.55, min(0.55, rawTilt))
        if puffAlpha > 0.02 then
          drawMistPuff(ptx, pty, b.hs * 0.95, puffAlpha * globalFade, false)
        end
        drawBat(bx, by, b.hs, flap, tilt, finalA, useBody, eyeCol, useRim)
      end
    end
  end
end

-- Soft ghostly silhouette dissolving cleanly inside the dense dark bat cloud (zero stiff vertical pipes)
local function drawDissolvingSilhouette(p, fc, globalFade)
  if p < 0.16 or p >= 0.42 then return end
  local dProg = seg(p, 0.18, 0.36)
  local bodyA = (1.0 - dProg) * (1.0 - dProg * 0.35) * globalFade * (p < 0.18 and seg(p, 0.16, 0.18) or 1.0)

  if p < 0.37 and bodyA > 0.01 then
    vg.push()
    vg.mulAlpha(bodyA * 0.72)
    vg.scale(1.26 * (1.0 - 0.36 * dProg), 1.26 * (1.0 + 0.24 * dProg))

    -- Ghostly cloak core (convex pentagon, no harsh outline)
    vg.setFillColor("#070105")
    vg.beginPath()
    vg.moveTo(-18, -16)
    vg.lineTo(18, -16)
    vg.lineTo(22, 42)
    vg.lineTo(0, 48)
    vg.lineTo(-22, 42)
    vg.closePath()
    vg.fill()

    local wingLift = -dProg * 18
    local wingS = 1.0 - dProg * 0.26
    for side = -1, 1, 2 do
      vg.push()
      vg.scale(side, 1)

      vg.setFillColor("#090106")
      vg.beginPath()
      vg.moveTo(10, -16)
      vg.lineTo(26, -40)
      vg.lineTo(20, -14)
      vg.lineTo(10, -8)
      vg.closePath()
      vg.fill()

      vg.beginPath()
      vg.moveTo(14, -14 + wingLift * 0.4)
      vg.lineTo(48 * wingS, -30 + wingLift)
      vg.lineTo(42 * wingS, 8 + wingLift * 0.7)
      vg.lineTo(16, 16 + wingLift * 0.3)
      vg.closePath()
      vg.fill()

      vg.beginPath()
      vg.moveTo(48 * wingS, -30 + wingLift)
      vg.lineTo(70 * wingS, -10 + wingLift * 1.15)
      vg.lineTo(42 * wingS, 8 + wingLift * 0.7)
      vg.closePath()
      vg.fill()

      vg.pop()
    end
    vg.pop()
  end

  -- Soft vertical smoke puffs drifting upward (replaces rigid crimson-bordered sticks)
  local wProg = seg(p, 0.16, 0.42)
  local wAlpha = sin(wProg * PI) * 0.78 * globalFade
  if wAlpha > 0.02 then
    for k = 1, 3 do
      local ox = (k - 2) * 26 + sin(fc * 0.11 + k * 2.1) * 10
      local oy = 14 - wProg * (36 + k * 14)
      drawMistPuff(ox, oy, 38 + wProg * 28 + (k % 2) * 10, wAlpha, (k == 2))
    end
  end
end

-- Glowing ruby eyes (+ subtle imperial crown glint) rendered in front of dense Act 2 smoke puffs
local function drawLingeringEyes(p, _fc, globalFade)
  if p < 0.16 or p >= 0.44 then return end
  local inA = (p < 0.18) and seg(p, 0.16, 0.18) or 1.0
  local eyeA = inA * (1.0 - smoothstep(seg(p, 0.28, 0.43))) * globalFade
  if eyeA <= 0.02 then return end
  local eyeY = -28 - seg(p, 0.18, 0.43) * 18

  -- Subtle imperial crown glint hovering over the fading gaze
  local crownA = eyeA * 0.42
  if crownA > 0.02 then
    local cy = eyeY - 12
    vg.setFillColor(212 / 255, 175 / 255, 55 / 255, crownA)
    vg.beginPath()
    vg.moveTo(-10, cy + 4)
    vg.lineTo(-12, cy - 5)
    vg.lineTo(-4, cy)
    vg.closePath()
    vg.fill()
    vg.beginPath()
    vg.moveTo(-4, cy + 4)
    vg.lineTo(0, cy - 8)
    vg.lineTo(4, cy + 4)
    vg.closePath()
    vg.fill()
    vg.beginPath()
    vg.moveTo(4, cy)
    vg.lineTo(12, cy - 5)
    vg.lineTo(10, cy + 4)
    vg.closePath()
    vg.fill()
  end

  vg.setFillColor(1, 23 / 255, 68 / 255, eyeA * 0.98)
  vg.fillEllipse(-7, eyeY, 4.6, 2.1, 0.2, 10)
  vg.fillEllipse(7, eyeY, 4.6, 2.1, -0.2, 10)
  vg.setFillColor(1, 214 / 255, 222 / 255, eyeA * 0.90)
  vg.fillEllipse(-7, eyeY, 1.9, 0.95, 0.2, 8)
  vg.fillEllipse(7, eyeY, 1.9, 0.95, -0.2, 8)
end

-- Act 1 (p < 0.24): billowing dark mist behind the convulsing Vampire Lord body
function M.drawAgonyBack(_e, fc, p)
  local u = smoothstep(seg(p, 0.00, 0.24))
  if u <= 0.01 then return end
  drawMistPuff(0, 4, 58 + u * 62, 0.56 * u, true)
  for m = 1, 7 do
    local ang = fc * 0.048 + m * (TAU / 7)
    local dist = 16 + u * (34 + (m % 3) * 16)
    local mx = cos(ang) * dist
    local my = sin(ang) * dist * 0.72 - u * 10
    local mr = 46 + u * 48 + (m % 3) * 14
    drawMistPuff(mx, my, mr, (0.55 + 0.30 * u), false)
  end
end

-- Act 1 (p < 0.24): soft rising mist + vanguard bats emerging ahead of Act 2 takeover
function M.drawAgonyFront(e, fc, p)
  local u = smoothstep(seg(p, 0.04, 0.24))
  if u <= 0.01 then return end
  local seed = (e and e.deathSeed) or 1337
  for k = 1, 3 do
    local ox = (k - 2) * 20 + sin(fc * 0.14 + k * 2.2) * 8
    local oy = 18 - u * (24 + k * 8)
    drawMistPuff(ox, oy, 30 + u * 28, 0.62 * u, false)
  end
  drawBatLayer(2, p, fc, seed, 1.0)
  drawBatLayer(3, p, fc, seed, 1.0)
  local veilA = smoothstep(seg(p, 0.14, 0.24)) * 0.78
  if veilA > 0.02 then
    drawMistPuff(0, -4, 72 + u * 44, veilA, false)
  end
  vg.setFillGradient(nil)
end

-- Master 4-act DEATH_COLLAPSE renderer (Zero-GC, tri=0)
function M.draw(e, fc)
  if not e then return end
  local fCount = fc or 0
  local maxT = max(1, e.deathMaxTimer or 300)
  local p = clamp01((e.deathProgress ~= nil) and e.deathProgress or (1.0 - ((e.deathTimer or 0) / maxT)))
  if p >= 0.999 then return end

  local seed = e.deathSeed or 1337
  local globalFade = 1.0 - smoothstep(seg(p, 0.92, 1.00))
  if globalFade <= 0.005 then return end

  -- 1. Layer 0: Dense turbulent black smoke cloud back puffs (10 puffs spanning ~240x175px, asymmetric lobes)
  local cloudEnv = smoothstep(seg(p, 0.15, 0.26)) * (1.0 - smoothstep(seg(p, 0.44, 0.62)))
  if cloudEnv > 0.01 then
    local spread = seg(p, 0.20, 0.48)
    for m = 1, 10 do
      local ang = fCount * 0.042 + m * (TAU / 10) + seed * 0.003
      local rxOrb = (28 + (m % 3) * 26 + 24 * spread) * (0.72 + 0.56 * hashUnit(m * 5.3 + seed * 0.01))
      local ryOrb = rxOrb * 0.72
      local mx = cos(ang) * rxOrb
      local my = -6 + sin(ang) * ryOrb
      local mr = 58 + (m % 4) * 22 + 16 * sin(fCount * 0.07 + m)
      drawMistPuff(mx, my, mr, (0.86 - (m % 3) * 0.08) * cloudEnv * globalFade, false)
    end
  end

  -- Distant tier 1 bats
  drawBatLayer(1, p, fCount, seed, globalFade)

  -- 2. Layer 1: Boiling crimson core mist + soft dissolving ghostly silhouette
  if cloudEnv > 0.01 then
    for m = 1, 4 do
      local ang = -fCount * 0.058 + m * (TAU / 4)
      local radOrb = 12 + (m % 2) * 20
      local mx = cos(ang) * radOrb
      local my = -6 + sin(ang) * radOrb * 0.68
      local mr = 48 + (m % 3) * 18 + 10 * sin(fCount * 0.11 + m * 1.4)
      drawMistPuff(mx, my, mr, 0.72 * cloudEnv * globalFade, true)
    end
  end

  drawDissolvingSilhouette(p, fCount, globalFade)

  -- 3. Layer 2: Front boiling black mist puffs (8 puffs), lingering ruby gaze & mid-depth bats
  if cloudEnv > 0.01 then
    local spread = seg(p, 0.22, 0.48)
    for m = 1, 8 do
      local ang = -fCount * 0.062 + m * (TAU / 8) + 0.35
      local rxOrb = (16 + (m % 3) * 22 + 28 * spread)
      local ryOrb = rxOrb * 0.70
      local mx = cos(ang) * rxOrb
      local my = -6 + sin(ang) * ryOrb
      local mr = 44 + (m % 3) * 20 + 12 * cos(fCount * 0.09 + m)
      drawMistPuff(mx, my, mr, 0.54 * cloudEnv * globalFade, false)
    end
  end

  drawLingeringEyes(p, fCount, globalFade)
  drawBatLayer(2, p, fCount, seed, globalFade)

  -- Act 3 subtle expanding dark smoke wave + 16 radial torn dark mist wisps drifting with the swarm
  if p >= 0.44 and p < 0.92 then
    local waveU = seg(p, 0.45, 0.62)
    if waveU > 0.005 and waveU < 0.995 then
      local wr = 40 + waveU * 230
      local wa = (1.0 - waveU) * (1.0 - waveU) * 0.34 * globalFade
      vg.push()
      vg.translate(0, -6)
      vg.scale(1, 0.72)
      vg.setStrokeColor(10 / 255, 2 / 255, 14 / 255, wa)
      vg.setLineWidth(max(4.0, 26.0 * (1.0 - waveU * 0.65)))
      vg.beginPath()
      vg.arc(0, 0, wr, 0, TAU, false, 36)
      vg.stroke()
      vg.pop()
    end

    local scU = seg(p, 0.44, 0.88)
    local scFade = (1.0 - smoothstep(seg(scU, 0.14, 1.00))) * globalFade
    if scFade > 0.015 then
      for w = 1, 16 do
        local ang = (w - 1) * (TAU / 16) + hashUnit(w * 3.7 + seed * 0.01) * 0.32
        local dist = 40 + (220 + (w % 4) * 28) * (1.0 - (1.0 - scU) * (1.0 - scU))
        local wx = cos(ang) * dist
        local wy = -6 + sin(ang) * dist * 0.80
        local wr = 44 + scU * 54 + (w % 3) * 14
        drawMistPuff(wx, wy, wr, scFade * (0.76 - (w % 3) * 0.10), (w % 5 == 0))
      end
    end
  end

  -- 4. Layer 3: Foreground bats with crimson/antique-gold rim-light & soft vapor puff trail
  drawBatLayer(3, p, fCount, seed, globalFade)

  vg.setFillGradient(nil)
  vg.setLineCap("butt")
  vg.setLineJoin("miter")
end

return M
