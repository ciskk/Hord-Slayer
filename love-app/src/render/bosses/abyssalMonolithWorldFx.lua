-- Boss 2: Ignis Lithos, o Monólito Abissal — World-Space FX, Telegraphs, Litocistos & Basalt Pillars
-- Zero-GC module extracted from abyssalMonolithRenderer.lua (Fase 0).

local vg = require("src.render.vg")
local mats = require("src.render.bosses.abyssalMonolithMaterials")
local hands = require("src.render.bosses.abyssalMonolithHands")

local M = {}

local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt
local abs = math.abs
local max = math.max
local min = math.min
local atan2 = math.atan2
local PI = math.pi
local TAU = PI * 2

local ORBITAL_DIST_DEFAULT = mats.ORBITAL_DIST_DEFAULT
local CROSS_NODES_PER_ARM = mats.CROSS_NODES_PER_ARM
local CROSS_NODE_SPACING = mats.CROSS_NODE_SPACING
local CROSS_NODE_RADIUS = mats.CROSS_NODE_RADIUS
local CHARGE_RADIUS = mats.CHARGE_RADIUS
local SWEEP_ARC_HALF = PI * (75 / 180)
local SWEEP_RADIUS = 215
local SWEEP_INNER_R = 54
local SWEEP_HAND_RADIUS = 185
local SWEEP_TRACK_RADII = { 132, 172, 210 }
local SWEEP_CLAW_OFFSETS = { -22, -11, 0, 11, 22 }
local DASH_VENT = mats.DASH_VENT
local DASH_SAFE = mats.DASH_SAFE
local DASH_WHIRL = mats.DASH_WHIRL
local DASH_SALVO = mats.DASH_SALVO
local DASH_CROSS = mats.DASH_CROSS
local DASH_CHARGE = mats.DASH_CHARGE
local DASH_TETHER = mats.DASH_TETHER
local DASH_CLAP_SAFE = mats.DASH_CLAP_SAFE
local DASH_CATACLYSM = mats.DASH_CATACLYSM
local DASH_PILLAR_RES = mats.DASH_PILLAR_RES
local SHARED = mats.SHARED
local clamp01 = mats.clamp01
local setLin = mats.setLin
local setRad = mats.setRad
local selectPalette = mats.selectPalette
local drawBeveledObsidianSlab = mats.drawBeveledObsidianSlab
local drawGoldPyramidStud = mats.drawGoldPyramidStud
local drawCircuitPolyline = mats.drawCircuitPolyline
local drawFacetedDiamondGem = mats.drawFacetedDiamondGem
local POLY_PIL_L = mats.POLY.PIL_L
local POLY_PIL_R = mats.POLY.PIL_R
local POLY_PIL_CAP = mats.POLY.PIL_CAP

local POLY_ORB_HEX = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_ORB_FACET = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_PIL_FACET = { 0, 0, 0, 0, 0, 0, 0, 0 }
local CIRC_PIL_L = { 0, 0, 0, 0, 0, 0, 0, 0 }
local CIRC_PIL_R = { 0, 0, 0, 0, 0, 0, 0, 0 }

local SURGE_SPIKES = {}
for i = 0, 9 do
  SURGE_SPIKES[i + 1] = {
    ang = (i / 10) * TAU + ((i % 2 == 0) and 0.08 or -0.07),
    r = 176 + ((i * 37) % 36),
    w = 9 + (i % 3) * 2.5,
    h = 20 + ((i * 19) % 10),
    tilt = ((i % 2 == 0) and 1 or -1) * 0.12,
  }
end

local SURGE_CRACKS = {}
for i = 0, 15 do
  local a = (i / 16) * TAU + ((i % 3) - 1) * 0.05
  SURGE_CRACKS[i + 1] = {
    ang = a,
    j1 = ((i % 2 == 0) and 1 or -1) * (0.045 + (i % 3) * 0.015),
    j2 = ((i % 2 == 0) and -1 or 1) * (0.035 + ((i + 1) % 3) * 0.015),
    lenMult = 0.62 + ((i * 29) % 11) * 0.055,
  }
end

local LIVE_ORBS_DRAW = {}

-- ============================================================================
-- Reusable Annulus Mesh for PROPAGATING_SURGE (zero per-frame alloc)
-- ============================================================================
local ANNULUS_SEGS = 64
local annulusMesh = nil
local annulusVerts = {}
for i = 1, (ANNULUS_SEGS + 1) * 2 do
  annulusVerts[i] = { 0, 0 }
end

local function drawAnnulus(cx, cy, rInner, rOuter, r, g, b, a)
  if not annulusMesh then
    annulusMesh = love.graphics.newMesh((ANNULUS_SEGS + 1) * 2, "strip", "stream")
  end
  for i = 0, ANNULUS_SEGS do
    local ang = (i / ANNULUS_SEGS) * TAU
    local ca, sa = cos(ang), sin(ang)
    local ox, oy = vg.transformPoint(cx + ca * rOuter, cy + sa * rOuter)
    local ix, iy = vg.transformPoint(cx + ca * rInner, cy + sa * rInner)
    local v1, v2 = annulusVerts[i * 2 + 1], annulusVerts[i * 2 + 2]
    v1[1], v1[2] = ox, oy
    v2[1], v2[2] = ix, iy
  end
  annulusMesh:setVertices(annulusVerts)
  local prevShader = love.graphics.getShader()
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha")
  love.graphics.setColor(r, g, b, a * vg.getAlpha())
  love.graphics.draw(annulusMesh)
  if prevShader then love.graphics.setShader(prevShader) end
end

local ARC_BAND_SEGS = 32
local arcBandMesh = nil
local arcBandVerts = {}
for i = 1, (ARC_BAND_SEGS + 1) * 2 do
  arcBandVerts[i] = { 0, 0 }
end

local function drawArcBand(cx, cy, rInner, rOuter, a0, a1, r, g, b, a)
  if a0 > a1 then a0, a1 = a1, a0 end
  local span = a1 - a0
  if span < 0.008 or a <= 0.002 then return end
  if not arcBandMesh then
    arcBandMesh = love.graphics.newMesh((ARC_BAND_SEGS + 1) * 2, "strip", "stream")
  end
  for i = 0, ARC_BAND_SEGS do
    local ang = a0 + span * (i / ARC_BAND_SEGS)
    local ca, sa = cos(ang), sin(ang)
    local ox, oy = vg.transformPoint(cx + ca * rOuter, cy + sa * rOuter)
    local ix, iy = vg.transformPoint(cx + ca * rInner, cy + sa * rInner)
    local v1, v2 = arcBandVerts[i * 2 + 1], arcBandVerts[i * 2 + 2]
    v1[1], v1[2] = ox, oy
    v2[1], v2[2] = ix, iy
  end
  arcBandMesh:setVertices(arcBandVerts)
  local prevShader = love.graphics.getShader()
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha")
  love.graphics.setColor(r, g, b, a * vg.getAlpha())
  love.graphics.draw(arcBandMesh)
  if prevShader then love.graphics.setShader(prevShader) end
end

local function strokeSafeArc(cx, cy, r, a0, a1, segs)
  local lo, hi = a0, a1
  if lo > hi then lo, hi = hi, lo end
  if (hi - lo) < 0.01 then return end
  vg.beginPath()
  vg.arc(cx, cy, r, lo, hi, false, segs or 24)
  vg.stroke()
end

-- ============================================================================
-- 1. Ground Shadow, Melt Trail & Thermal Vents
-- ============================================================================
function M.drawShadow(e, bob, isVuln, isEnraged, isP3)
  local shadowY = 66 + (isVuln and 8 or 0)
  local shadowRadius = max(4, (e.radius or 48) * 1.15 - (isVuln and 0 or bob * 0.22))

  vg.setFillGradient(setRad(SHARED.shadowPenumbra, 0, shadowY, 6, 0, shadowY, shadowRadius))
  vg.fillEllipse(0, shadowY, shadowRadius, shadowRadius * 0.36, 0, 28)
  vg.setFillGradient(nil)

  local contactR = max(3, shadowRadius * 0.44)
  vg.setFillGradient(setRad(SHARED.shadowContact, 0, shadowY, 2, 0, shadowY, contactR))
  vg.fillEllipse(0, shadowY, contactR, contactR * 0.40, 0, 22)
  vg.setFillGradient(nil)

  if not isVuln and (isEnraged or isP3) then
    local heatR = max(6, shadowRadius * 0.80)
    local hGrad = isP3 and SHARED.shadowHeatP3 or SHARED.shadowHeatP2
    vg.setFillGradient(setRad(hGrad, 0, shadowY, 4, 0, shadowY, heatR))
    vg.fillEllipse(0, shadowY, heatR, heatR * 0.38, 0, 24)
    vg.setFillGradient(nil)
  end
end

function M.drawMeltTrail(e, fc)
  local trail = e.meltTrail
  if not trail or #trail == 0 then return end
  local ex, ey = e.x or 0, e.y or 0
  for i = 1, #trail do
    local tr = trail[i]
    if tr and (tr.life or 0) > 0 then
      local frac = clamp01(tr.life / max(1, tr.maxLife or 78))
      local rx, ry = (tr.x or ex) - ex, (tr.y or ey) - ey
      local rr = (tr.r or 24) * (0.72 + 0.28 * frac)
      local pulse = 0.85 + 0.15 * sin(fc * 0.18 + i * 1.7)
      local m = SHARED.meltTrailDyn
      m.colors[1][4] = 0.58 * frac * pulse
      m.colors[2][4] = 0.52 * frac
      m.colors[3][4] = 0.36 * frac
      m.colors[4][4] = 0
      vg.setFillGradient(setRad(m, rx, ry, 2, rx, ry, rr))
      vg.fillEllipse(rx, ry, rr * 1.25, rr * 0.62, 0, 20)
      vg.setFillGradient(nil)
      vg.setStrokeColor(1.0, 212 / 255, 112 / 255, 0.55 * frac)
      vg.setLineWidth(1.2)
      vg.beginPath()
      vg.moveTo(rx - rr * 0.55, ry + 1); vg.lineTo(rx - rr * 0.12, ry - rr * 0.18); vg.lineTo(rx + rr * 0.42, ry + rr * 0.12)
      vg.stroke()
    end
  end
end

function M.drawThermalVents(e, fc)
  local vents = e.thermalVents
  if not vents or #vents == 0 then return end
  local ex, ey = e.x or 0, e.y or 0
  for i = 1, #vents do
    local vent = vents[i]
    if vent and vent.active then
      local relX, relY = (vent.x or ex) - ex, (vent.y or ey) - ey
      local pulse = sin(fc * 0.08 + (vent.pulsePhase or 0)) * 3
      local curR = max(4, (vent.radius or 32) + pulse)
      vg.setFillGradient(setRad(SHARED.thermalVent, relX, relY, 4, relX, relY, curR))
      vg.fillCircle(relX, relY, curR, 28)
      vg.setFillGradient(nil)
      vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, max(0.15, min(1, 0.50 + pulse * 0.08)))
      vg.setLineWidth(2.0); vg.setLineDash(DASH_VENT)
      vg.strokeCircle(relX, relY, curR * 0.85, 28); vg.setLineDash(nil)
      vg.setFillColor("#15111c"); vg.setStrokeColor("#0c0912"); vg.setLineWidth(2.6)
      vg.beginPath(); vg.moveTo(relX, relY - 12); vg.lineTo(relX + 7, relY - 2); vg.lineTo(relX, relY + 10); vg.lineTo(relX - 7, relY - 2); vg.closePath()
      vg.fill(); vg.stroke()
      vg.setStrokeColor("#cfb067"); vg.setLineWidth(1.4); vg.stroke()
      vg.setFillColor("#fff4b8"); vg.fillCircle(relX, relY - 2, 3, 12)
    end
  end
end

-- ============================================================================
-- 2. Organic Volcanic Telegraphs, Charge Lane & Litocistos
-- ============================================================================
function M.drawTelegraphsAndZones(e, fc)
  local st = e.actionState
  local ex, ey = e.x or 0, e.y or 0

  if st == "WINDUP_SWEEP" then
    local maxTimer = e.maxActionTimer or (e.sweepIsCombo and 22 or (e.isPhase3 and 34 or (e.isEnraged and 38 or 42)))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local aim = e.aimAngle or 0
    local dir = (e.sweepDir == -1) and -1 or 1
    local aStart = e.sweepStartAng or (aim - dir * SWEEP_ARC_HALF)
    local aEnd = e.sweepEndAng or (aim + dir * SWEEP_ARC_HALF)
    local aMin, aMax = min(aStart, aEnd), max(aStart, aEnd)
    local aFill = aStart + (aEnd - aStart) * progress
    local isCombo = not not e.sweepIsCombo
    local locked = not not e.aimLocked
    local pulse = (sin(fc * 0.42) + 1) * 0.5

    -- 1. Volcanic dark base arc band (150 deg, r = 54..215)
    drawArcBand(0, 0, SWEEP_INNER_R, SWEEP_RADIUS, aMin, aMax, 18 / 255, 8 / 255, 6 / 255, 0.36 + progress * 0.14)
    -- 2. Directional fill sweep growing from aStart -> aEnd
    if isCombo then
      drawArcBand(0, 0, SWEEP_INNER_R, SWEEP_RADIUS, aStart, aFill, 245 / 255, 92 / 255, 22 / 255, 0.18 + progress * 0.28)
    else
      drawArcBand(0, 0, SWEEP_INNER_R, SWEEP_RADIUS, aStart, aFill, 214 / 255, 72 / 255, 22 / 255, 0.13 + progress * 0.24)
    end

    -- 3. Three parallel curved claw grooves (r = 132, 172, 210)
    for tIdx = 1, 3 do
      local rad = SWEEP_TRACK_RADII[tIdx]
      vg.setStrokeColor(16 / 255, 8 / 255, 6 / 255, 0.72)
      vg.setLineWidth(5.2)
      strokeSafeArc(0, 0, rad, aMin, aMax, 30)

      vg.setStrokeColor(locked and (pulse > 0.5 and "#fff6cc" or "#ff7a2b") or (isCombo and "#ffaa44" or "#f38c26"))
      vg.setLineWidth(2.0 + progress * 1.4)
      strokeSafeArc(0, 0, rad, aStart, aFill, 28)

      vg.setStrokeColor(1.0, 206 / 255, 112 / 255, 0.45)
      vg.setLineWidth(1.5)
      vg.setLineDash(DASH_SALVO)
      strokeSafeArc(0, 0, rad, aFill, aEnd, 24)
      vg.setLineDash(nil)
    end

    -- 4. Directional chevron on center track pointing along sweep dir
    local arrowAng = aStart + (aEnd - aStart) * max(0.22, min(0.86, progress))
    local ax, ay = cos(arrowAng) * SWEEP_TRACK_RADII[2], sin(arrowAng) * SWEEP_TRACK_RADII[2]
    local tx, ty = -sin(arrowAng) * dir, cos(arrowAng) * dir
    local nx, ny = cos(arrowAng), sin(arrowAng)
    vg.setFillColor(locked and "#fff6cc" or "#ffd272")
    vg.beginPath()
    vg.moveTo(ax + tx * 11, ay + ty * 11)
    vg.lineTo(ax - tx * 6 + nx * 7, ay - ty * 6 + ny * 7)
    vg.lineTo(ax - tx * 6 - nx * 7, ay - ty * 6 - ny * 7)
    vg.closePath(); vg.fill()

    -- 5. Outer/inner rims & radial borders
    vg.setStrokeColor(locked and (pulse > 0.5 and "#fff6cc" or "#ff6b35") or (progress > 0.80 and "#fff6cc" or "#d9751c"))
    vg.setLineWidth(locked and 3.4 or 2.4)
    strokeSafeArc(0, 0, SWEEP_RADIUS, aMin, aMax, 34)
    vg.setStrokeColor(214 / 255, 120 / 255, 42 / 255, 0.55)
    vg.setLineWidth(1.6)
    strokeSafeArc(0, 0, SWEEP_INNER_R, aMin, aMax, 20)
    vg.setStrokeColor(11 / 255, 13 / 255, 18 / 255, 0.68)
    vg.setLineWidth(2.8)
    vg.beginPath()
    vg.moveTo(cos(aMin) * SWEEP_INNER_R, sin(aMin) * SWEEP_INNER_R)
    vg.lineTo(cos(aMin) * SWEEP_RADIUS, sin(aMin) * SWEEP_RADIUS)
    vg.moveTo(cos(aMax) * SWEEP_INNER_R, sin(aMax) * SWEEP_INNER_R)
    vg.lineTo(cos(aMax) * SWEEP_RADIUS, sin(aMax) * SWEEP_RADIUS)
    vg.stroke()

    if locked then
      local sx, sy = cos(aStart) * SWEEP_HAND_RADIUS, sin(aStart) * SWEEP_HAND_RADIUS
      vg.setStrokeColor("#ff6b35"); vg.setLineWidth(2.2)
      vg.strokeCircle(sx, sy, 13 + sin(fc * 0.35) * 2.5, 20)
      vg.setFillColor("#fff6cc"); vg.fillCircle(sx, sy, 4.5, 10)
    end
  end

  if st == "SWEEPING_CLAW" then
    local aim = e.aimAngle or 0
    local dir = (e.sweepDir == -1) and -1 or 1
    local aStart = e.sweepStartAng or (aim - dir * SWEEP_ARC_HALF)
    local aCur = e.sweepCurAng or aStart
    drawArcBand(0, 0, 118, SWEEP_RADIUS, aStart, aCur, 34 / 255, 12 / 255, 8 / 255, 0.24)
    drawArcBand(0, 0, 118, SWEEP_RADIUS, aStart, aCur, 230 / 255, 84 / 255, 20 / 255, 0.14)
  end

  if st == "WINDUP_SLAM" or st == "WINDUP_SLAM_FOLLOWUP" then
    local isFollow = (st == "WINDUP_SLAM_FOLLOWUP")
    local maxTimer = e.maxActionTimer or (isFollow and 24 or (e.isPhase3 and 38 or (e.isEnraged and 42 or 46)))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local aim = e.aimAngle or 0
    local arcHalf = isFollow and (PI * 0.28) or (e.slamArc or (PI * 0.31))
    local r = e.slamRadius or 185

    vg.setFillColor(18 / 255, 8 / 255, 6 / 255, 0.36 + progress * 0.14)
    vg.beginPath(); vg.moveTo(0, 0); vg.arc(0, 0, r, aim - arcHalf, aim + arcHalf, false, 32); vg.closePath(); vg.fill()
    vg.setFillColor(214 / 255, 72 / 255, 22 / 255, 0.14 + progress * 0.30)
    vg.beginPath(); vg.moveTo(0, 0); vg.arc(0, 0, max(2, r * progress), aim - arcHalf, aim + arcHalf, false, 32); vg.closePath(); vg.fill()
    if e.aimLocked then
      vg.setStrokeColor(((sin(fc * 0.42) + 1) * 0.5) > 0.5 and "#fff6cc" or "#ff6b35"); vg.setLineWidth(3.4)
    else
      vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#d9751c"); vg.setLineWidth(2.4)
    end
    vg.beginPath(); vg.arc(0, 0, r, aim - arcHalf, aim + arcHalf, false, 32); vg.stroke()
    vg.setStrokeColor(11 / 255, 13 / 255, 18 / 255, 0.65); vg.setLineWidth(3.0)
    vg.beginPath()
    vg.moveTo(0, 0); vg.lineTo(cos(aim - arcHalf) * r, sin(aim - arcHalf) * r)
    vg.moveTo(0, 0); vg.lineTo(cos(aim + arcHalf) * r, sin(aim + arcHalf) * r)
    vg.stroke()

    for s = 0, 4 do
      local fracAng = aim - arcHalf + (s / 4) * (arcHalf * 2)
      local len = r * progress
      local midAng = fracAng + ((s % 2 == 0) and 0.05 or -0.05)
      vg.setStrokeColor(22 / 255, 10 / 255, 6 / 255, 0.72); vg.setLineWidth(3.2)
      vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(cos(midAng) * len * 0.52, sin(midAng) * len * 0.52); vg.lineTo(cos(fracAng) * len, sin(fracAng) * len); vg.stroke()
      vg.setStrokeColor(1.0, 206 / 255, 112 / 255, 0.35 + progress * 0.58); vg.setLineWidth(1.5); vg.stroke()
    end

    if isFollow then
      local ca, sa = cos(aim), sin(aim)
      vg.setStrokeColor(1.0, 198 / 255, 92 / 255, 0.75); vg.setLineWidth(2.0)
      vg.setLineDash(DASH_SALVO)
      vg.beginPath(); vg.moveTo(ca * 76, sa * 76); vg.lineTo(ca * 218, sa * 218); vg.stroke()
      vg.setLineDash(nil)
      for n = 1, 3 do
        local nd = 90 + (n - 1) * 60
        local nx, ny = ca * nd, sa * nd
        vg.setFillColor(230 / 255, 96 / 255, 22 / 255, 0.16 + progress * 0.24)
        vg.fillCircle(nx, ny, 28, 22)
        vg.setStrokeColor(progress > 0.78 and "#fff6cc" or "#ff8833")
        vg.setLineWidth(1.8); vg.strokeCircle(nx, ny, 28, 22)
      end
    end

    if e.aimLocked then
      local exT, eyT = cos(aim) * (r * 0.68), sin(aim) * (r * 0.68)
      vg.setStrokeColor(1.0, 240 / 255, 190 / 255, 0.90); vg.setLineWidth(2.4)
      vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(cos(aim) * r, sin(aim) * r); vg.stroke()
      vg.setStrokeColor("#ff6b35"); vg.setLineWidth(2.0); vg.strokeCircle(exT, eyT, 14 + sin(fc * 0.35) * 2, 20)
      vg.setFillColor("#fff6cc"); vg.fillCircle(exT, eyT, 4.0, 10)
    end
  end

  if st == "WINDUP_CLAP" then
    local maxTimer = e.maxActionTimer or 44
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    local px, py = -sa, ca
    -- Central safe corridor dashed amber guide
    vg.setStrokeColor("rgba(255, 232, 168, 0.52)"); vg.setLineWidth(2.0)
    vg.setLineDash(DASH_CLAP_SAFE)
    vg.beginPath(); vg.moveTo(ca * 54, sa * 54); vg.lineTo(ca * 440, sa * 440); vg.stroke()
    vg.setLineDash(nil)
    -- Twin parallel volcanic fissure lanes (offset ±78, length 420, width 56)
    for side = -1, 1, 2 do
      local offX, offY = px * side * 78, py * side * 78
      local x0, y0 = offX + ca * 48, offY + sa * 48
      local x1, y1 = offX + ca * 468, offY + sa * 468
      vg.setLineCap("round")
      vg.setStrokeColor(18 / 255, 8 / 255, 6 / 255, 0.42 + progress * 0.16); vg.setLineWidth(56)
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      vg.setStrokeColor(218 / 255, 78 / 255, 22 / 255, 0.14 + progress * 0.26); vg.setLineWidth(max(4, 52 * progress))
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      vg.setLineCap("butt")
      vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#ff7a2b"); vg.setLineWidth(2.2)
      vg.beginPath()
      vg.moveTo(x0 + px * 28, y0 + py * 28); vg.lineTo(x1 + px * 28, y1 + py * 28)
      vg.moveTo(x0 - px * 28, y0 - py * 28); vg.lineTo(x1 - px * 28, y1 - py * 28)
      vg.stroke()
      for n = 1, 6 do
        local nd = 75 + (n - 1) * 68
        local nx, ny = offX + ca * nd, offY + sa * nd
        vg.setFillColor(243 / 255, 130 / 255, 28 / 255, 0.18 + progress * 0.30)
        vg.fillCircle(nx, ny, max(2, 26 * progress), 20)
        vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#f39c12"); vg.setLineWidth(1.6)
        vg.strokeCircle(nx, ny, 26, 20)
      end
    end
  end

  if st == "CHANNELING_SIPHON" then
    local bob = (e.isVulnerable and 0 or (e.floatBob or 0)) + (e.bodyDropY or 0)
    for k = 0, 5 do
      local frac = (fc * 0.04 + k / 6) % 1
      local rOut = 210 - frac * 165
      local rIn = max(40, rOut - 28)
      local a = (k / 6) * TAU + frac * 0.45
      local aAlpha = sin(frac * PI) * 0.72
      vg.setStrokeColor(1.0, 152 / 255, 58 / 255, aAlpha)
      vg.setLineWidth(2.4)
      vg.beginPath()
      vg.moveTo(cos(a) * rOut, sin(a) * rOut)
      vg.lineTo(cos(a + 0.12) * rIn, sin(a + 0.12) * rIn)
      vg.stroke()
    end
    -- 4 incandescent siphon streams converging straight into the live porcelain palms (2 per hand)
    for sIdx = 1, 2 do
      local isLeft = (sIdx == 1)
      local hx, hy = hands.getHandWorldPos(e, isLeft, bob)
      local pxH, pyH = hx - ex, hy - ey
      local baseA = atan2(pyH, pxH)
      for stIdx = 0, 1 do
        local frac = (fc * 0.055 + stIdx * 0.5 + sIdx * 0.25) % 1
        local offA = baseA + ((stIdx == 0) and -0.28 or 0.28)
        local dist = 128 * (1 - frac) + 12
        local sx = pxH + cos(offA) * dist
        local sy = pyH + sin(offA) * dist
        local tx = pxH + cos(offA) * max(6, dist - 26)
        local ty = pyH + sin(offA) * max(6, dist - 26)
        vg.setStrokeColor(1.0, 206 / 255, 112 / 255, sin(frac * PI) * 0.85)
        vg.setLineWidth(2.0)
        vg.beginPath(); vg.moveTo(sx, sy); vg.lineTo(tx, ty); vg.stroke()
      end
    end
    vg.setStrokeColor(1.0, 186 / 255, 92 / 255, 0.35 + 0.15 * sin(fc * 0.22))
    vg.setLineWidth(2.0); vg.setLineDash(DASH_SALVO)
    vg.strokeCircle(0, 0, 155, 44); vg.setLineDash(nil)
    local bp = e.siphonBlockedByPillar
    if bp then
      local bx, by = (bp.x or ex) - ex, (bp.y or ey) - ey
      local bAng = atan2(by, bx)
      vg.setStrokeColor(1.0, 214 / 255, 98 / 255, 0.85); vg.setLineWidth(3.0)
      vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(bx, by); vg.stroke()
      vg.setStrokeColor("#fff6cc"); vg.setLineWidth(1.3); vg.stroke()
      vg.setStrokeColor(1.0, 214 / 255, 98 / 255, 0.92); vg.setLineWidth(4.0)
      vg.beginPath(); vg.arc(bx, by, (bp.radius or 28) + 8, bAng + PI - 0.95, bAng + PI + 0.95, false, 18); vg.stroke()
    end
  end

  if st == "WINDUP_CATACLYSM" then
    local maxTimer = e.maxActionTimer or 52
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local nBeams = e.cataclysmBeams or 2
    local bLen = e.cataclysmLen or 460
    local baseAng = e.cataclysmAngle or 0
    local dir = e.cataclysmDir or 1
    local bob = (e.isVulnerable and 0 or (e.floatBob or 0)) + (e.bodyDropY or 0)
    vg.setFillGradient(setRad(SHARED.cataclysmHalo, 0, 0, 8, 0, 0, 74 + progress * 16))
    vg.fillCircle(0, 0, 74 + progress * 16, 36); vg.setFillGradient(nil)
    for b = 0, nBeams - 1 do
      local ang = baseAng + b * (TAU / nBeams)
      local ca, sa = cos(ang), sin(ang)
      local ox, oy = ca * 32, sa * 32
      if b <= 1 then
        local hx, hy = hands.getHandWorldPos(e, b == 1, bob)
        ox, oy = (hx - ex) + ca * 14, (hy - ey) + sa * 14
        vg.setFillColor(progress > 0.78 and "#fff9dc" or "#ff8c2b")
        vg.fillCircle(ox, oy, 5.5 + progress * 3.5, 14)
      end
      vg.setStrokeColor(18 / 255, 6 / 255, 6 / 255, 0.62); vg.setLineWidth(38)
      vg.beginPath(); vg.moveTo(ox, oy); vg.lineTo(ca * bLen, sa * bLen); vg.stroke()
      vg.setStrokeColor(1.0, 118 / 255, 42 / 255, 0.28 + progress * 0.45); vg.setLineWidth(max(4, 30 * progress))
      vg.beginPath(); vg.moveTo(ox, oy); vg.lineTo(ca * bLen, sa * bLen); vg.stroke()
      vg.setStrokeColor(progress > 0.78 and "#fff9dc" or "#ffb347"); vg.setLineWidth(2.2)
      vg.setLineDash(DASH_CATACLYSM)
      vg.beginPath(); vg.moveTo(ox, oy); vg.lineTo(ca * bLen, sa * bLen); vg.stroke()
      vg.setLineDash(nil)
    end
    -- Rotation direction indicator arc + arrowhead
    local arcR = 135
    local aStart = baseAng + dir * 0.18
    local aEnd = baseAng + dir * 0.88
    vg.setStrokeColor(1.0, 224 / 255, 130 / 255, 0.85); vg.setLineWidth(2.8)
    vg.beginPath(); vg.arc(0, 0, arcR, aStart, aEnd, dir < 0, 18); vg.stroke()
    local tipX, tipY = cos(aEnd) * arcR, sin(aEnd) * arcR
    local tx, ty = -sin(aEnd) * dir, cos(aEnd) * dir
    local nx, ny = cos(aEnd), sin(aEnd)
    vg.setFillColor("#fff6cc")
    vg.beginPath()
    vg.moveTo(tipX + tx * 9, tipY + ty * 9)
    vg.lineTo(tipX - tx * 5 + nx * 6, tipY - ty * 5 + ny * 6)
    vg.lineTo(tipX - tx * 5 - nx * 6, tipY - ty * 5 - ny * 6)
    vg.closePath(); vg.fill()
  end

  if st == "CHANNELING_CATACLYSM" then
    local nBeams = e.cataclysmBeams or 2
    local bLen = e.cataclysmLen or 460
    local baseAng = e.cataclysmAngle or 0
    local bob = (e.isVulnerable and 0 or (e.floatBob or 0)) + (e.bodyDropY or 0)
    local haloR = 84 + sin(fc * 0.25) * 6
    vg.setFillGradient(setRad(SHARED.cataclysmHalo, 0, 0, 10, 0, 0, haloR))
    vg.fillCircle(0, 0, haloR, 40); vg.setFillGradient(nil)
    vg.setStrokeColor(1.0, 212 / 255, 102 / 255, 0.78); vg.setLineWidth(1.8)
    vg.setLineDash(DASH_VENT); vg.strokeCircle(0, 0, 68 + sin(fc * 0.22) * 3, 40); vg.setLineDash(nil)
    local coreW = 5 + sin(fc * 0.45) * 1.4
    vg.setLineCap("round")
    for b = 0, nBeams - 1 do
      local ang = baseAng + b * (TAU / nBeams)
      local ca, sa = cos(ang), sin(ang)
      local x0, y0 = ca * 30, sa * 30
      local isHandBeam = (b <= 1)
      if isHandBeam then
        local hx, hy = hands.getHandWorldPos(e, b == 1, bob)
        local pxH, pyH = hx - ex, hy - ey
        x0, y0 = pxH + ca * 14, pyH + sa * 14
        -- Thin luminous conduit from chest core to channeling palm
        vg.setStrokeColor(1.0, 138 / 255, 42 / 255, 0.48); vg.setLineWidth(6.5)
        vg.beginPath(); vg.moveTo(0, -22); vg.lineTo(pxH, pyH); vg.stroke()
        vg.setStrokeColor("#fff6cc"); vg.setLineWidth(2.0); vg.stroke()
      end
      local x1, y1 = ca * bLen, sa * bLen
      vg.setStrokeColor(255 / 255, 62 / 255, 24 / 255, 0.30); vg.setLineWidth(44)
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      vg.setStrokeColor("#ff4d24"); vg.setLineWidth(24)
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      vg.setStrokeColor("#ffb347"); vg.setLineWidth(12)
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      vg.setStrokeColor("#fff9dc"); vg.setLineWidth(coreW)
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      if isHandBeam then
        -- Palm-tip focal burst where beam shoots out of the porcelain hand
        local pR = 18 + sin(fc * 0.4 + b) * 3
        vg.setFillGradient(setRad(SHARED.impactFlashDyn, x0, y0, 2, x0, y0, pR))
        vg.fillCircle(x0, y0, pR, 16); vg.setFillGradient(nil)
        vg.setFillColor("#fffbe6"); vg.fillCircle(x0, y0, 5.5, 10)
      end
      -- Sliding magma sparks along beam
      for s = 0, 2 do
        local sf = (fc * 0.065 + s * 0.33 + b * 0.17) % 1
        local sd = 42 + sf * (bLen - 52)
        if not isHandBeam or sd >= 96 then
          vg.setFillColor("#fffbe6")
          vg.fillCircle(ca * sd - sa * sin(fc * 0.5 + s * 2) * 5, sa * sd + ca * sin(fc * 0.5 + s * 2) * 5, 3.2, 8)
        end
      end
      -- Eruptive flare at tip
      vg.setFillGradient(setRad(SHARED.impactFlashDyn, x1, y1, 2, x1, y1, 32 + sin(fc * 0.35 + b) * 4))
      vg.fillCircle(x1, y1, 32 + sin(fc * 0.35 + b) * 4, 20); vg.setFillGradient(nil)
      vg.setFillColor("#fffbe6"); vg.fillCircle(x1, y1, 8, 12)
    end
    vg.setLineCap("butt")
  end

  if st == "WINDUP_EPICENTER" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local coreR = 115
    local ep = SHARED.epicenterDyn
    ep.colors[1][4] = 0.28 + progress * 0.42; ep.colors[2][4] = 0.22 + progress * 0.30; ep.colors[3][4] = 0.16; ep.colors[4][4] = 0
    vg.setFillGradient(setRad(ep, 0, 0, 8, 0, 0, coreR)); vg.fillCircle(0, 0, coreR, 40); vg.setFillGradient(nil)
    for c = 0, 7 do
      local ca = (c * TAU) / 8 + 0.12
      local cDist = coreR * (0.30 + progress * 0.70)
      local j = (c % 2 == 0) and 0.08 or -0.08
      vg.setStrokeColor(16 / 255, 8 / 255, 6 / 255, 0.75); vg.setLineWidth(4.0)
      vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(cos(ca + j) * cDist * 0.54, sin(ca + j) * cDist * 0.54); vg.lineTo(cos(ca) * cDist, sin(ca) * cDist); vg.stroke()
      vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#f37c22"); vg.setLineWidth(1.8); vg.stroke()
    end
    local contractR = coreR + (coreR * 0.55) * (1 - progress)
    vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#f39c12"); vg.setLineWidth(progress > 0.80 and 3.4 or 2.2)
    vg.strokeCircle(0, 0, contractR, 40)
  end

  if st == "PROPAGATING_SURGE" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 32 or (e.isEnraged and 41 or 49))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    vg.setFillGradient(setRad(SHARED.surgeSafe, 0, 0, 12, 0, 0, 118)); vg.fillCircle(0, 0, 118, 44); vg.setFillGradient(nil)
    vg.setStrokeColor("rgba(244, 226, 178, 0.88)"); vg.setLineWidth(2.2); vg.setLineDash(DASH_SAFE)
    vg.strokeCircle(0, 0, 118, 44); vg.setLineDash(nil)

    drawAnnulus(0, 0, 140, 245, 34 / 255, 13 / 255, 9 / 255, 0.44 + progress * 0.16)
    drawAnnulus(0, 0, 140, 245, 212 / 255, 78 / 255, 20 / 255, 0.10 + progress * 0.24)

    local crackEnd = 140 + (245 - 140) * progress
    local span = crackEnd - 140
    for i = 1, #SURGE_CRACKS do
      local cr = SURGE_CRACKS[i]
      local a0 = cr.ang
      local rEnd = min(244, 140 + span * cr.lenMult)
      local r1 = 140 + (rEnd - 140) * 0.48
      vg.setStrokeColor(12 / 255, 6 / 255, 4 / 255, 0.72); vg.setLineWidth(3.4)
      vg.beginPath(); vg.moveTo(cos(a0) * 140, sin(a0) * 140); vg.lineTo(cos(a0 + cr.j1) * r1, sin(a0 + cr.j1) * r1); vg.lineTo(cos(a0 + cr.j2) * rEnd, sin(a0 + cr.j2) * rEnd); vg.stroke()
      vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#f38c26"); vg.setLineWidth(1.5); vg.stroke()
    end

    vg.setStrokeColor("rgba(230, 126, 34, 0.65)"); vg.setLineWidth(2.0); vg.strokeCircle(0, 0, 140, 48)
    vg.setStrokeColor("rgba(255, 130, 56, 0.55)"); vg.setLineWidth(2.0); vg.strokeCircle(0, 0, 245, 56)
    vg.setStrokeColor(progress > 0.82 and "#fff8dc" or "#ff7a2b"); vg.setLineWidth(progress > 0.82 and 3.8 or 2.8); vg.strokeCircle(0, 0, crackEnd, 56)

    local spikeGrow = clamp01(progress * 1.15)
    for i = 1, #SURGE_SPIKES do
      local sp = SURGE_SPIKES[i]
      local sx, sy = cos(sp.ang) * sp.r, sin(sp.ang) * sp.r
      local sh, sw = sp.h * spikeGrow, sp.w * 0.5
      vg.push(); vg.translate(sx, sy); vg.rotate(sp.tilt)
      vg.setFillColor(243 / 255, 118 / 255, 24 / 255, 0.35 + progress * 0.45); vg.fillEllipse(0, 1, sw * 1.8, 3.6, 0, 12)
      vg.setFillColor("#171c22"); vg.beginPath(); vg.moveTo(-sw, 1); vg.lineTo(0, -sh); vg.lineTo(0, 2); vg.closePath(); vg.fill()
      vg.setFillColor("#465463"); vg.beginPath(); vg.moveTo(0, -sh); vg.lineTo(sw, 1); vg.lineTo(0, 2); vg.closePath(); vg.fill()
      vg.setStrokeColor("#0b0d12"); vg.setLineWidth(2.0); vg.beginPath(); vg.moveTo(-sw, 1); vg.lineTo(0, -sh); vg.lineTo(sw, 1); vg.closePath(); vg.stroke()
      vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#f39c12"); vg.setLineWidth(1.1); vg.beginPath(); vg.moveTo(0, 1); vg.lineTo(0, -sh * 0.72); vg.stroke()
      vg.pop()
    end
  end

  if st == "WINDUP_WHIRL" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local whirlR = 110
    vg.setFillColor(20 / 255, 8 / 255, 6 / 255, 0.32 + progress * 0.14); vg.fillCircle(0, 0, whirlR, 40)
    vg.setFillColor(230 / 255, 88 / 255, 22 / 255, 0.12 + progress * 0.24); vg.fillCircle(0, 0, max(2, whirlR * progress), 40)
    vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#ff6b35"); vg.setLineWidth(progress > 0.80 and 3.4 or 2.2)
    vg.setLineDash(DASH_WHIRL); vg.strokeCircle(0, 0, whirlR, 40); vg.setLineDash(nil)
    local bladeRot = fc * 0.22
    vg.setStrokeColor("rgba(255, 196, 102, 0.78)"); vg.setLineWidth(2.6)
    for b = 0, 3 do
      local ba = bladeRot + b * (TAU / 4)
      local x1, y1 = cos(ba) * whirlR * 0.72, sin(ba) * whirlR * 0.72
      vg.beginPath(); vg.moveTo(x1, y1); vg.quadraticCurveTo(x1 * 1.12, y1 * 1.12, cos(ba + 0.38) * whirlR, sin(ba + 0.38) * whirlR); vg.stroke()
    end
  end

  if st == "WINDUP_SALVO" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local aim = e.aimAngle or 0
    local beamLength = 650
    local bob = (e.isVulnerable and 0 or (e.floatBob or 0)) + (e.bodyDropY or 0)
    for sIdx = 1, 2 do
      local isLeft = (sIdx == 1)
      local hx, hy = hands.getHandWorldPos(e, isLeft, bob)
      local sx, sy = (hx - ex) + cos(aim) * 18, (hy - ey) + sin(aim) * 18
      local exB, eyB = sx + cos(aim) * beamLength * progress, sy + sin(aim) * beamLength * progress
      vg.setStrokeColor(14 / 255, 8 / 255, 6 / 255, 0.55); vg.setLineWidth(4.0)
      vg.beginPath(); vg.moveTo(sx, sy); vg.lineTo(exB, eyB); vg.stroke()
      vg.setStrokeGradient(setLin(SHARED.salvoBeam, sx, sy, exB, eyB))
      vg.setLineWidth(2.0 + sin(fc * 0.3) * 0.5); vg.setLineDash(DASH_SALVO)
      vg.beginPath(); vg.moveTo(sx, sy); vg.lineTo(exB, eyB); vg.stroke()
      vg.setLineDash(nil); vg.setStrokeGradient(nil)
      vg.setFillColor(progress > 0.80 and "#fff6cc" or "#ff7a2b"); vg.fillCircle(sx, sy, 4.5 + progress * 3, 14)
    end
    local td = min(400, beamLength * progress)
    vg.setStrokeColor(progress > 0.85 and "#fff6cc" or "rgba(255, 132, 56, 0.85)"); vg.setLineWidth(2.0)
    vg.strokeCircle(cos(aim) * td, sin(aim) * td, max(2, 16 * (1 - progress * 0.25)), 24)
  end

  if st == "WINDUP_CROSS_FISSURE" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local aim = e.aimAngle or 0
    local crossSpan = CROSS_NODES_PER_ARM * CROSS_NODE_SPACING
    vg.push()
    vg.translate((e.crossTargetX or ex) - ex, (e.crossTargetY or ey) - ey)
    for lineIdx = 0, 1 do
      local ang = (lineIdx == 0) and (aim + PI * 0.25) or (aim - PI * 0.25)
      local ca, sa = cos(ang), sin(ang)
      local x1, y1, x2, y2 = ca * -crossSpan, sa * -crossSpan, ca * crossSpan, sa * crossSpan
      vg.setStrokeColor(16 / 255, 8 / 255, 6 / 255, 0.65); vg.setLineWidth(6.0)
      vg.beginPath(); vg.moveTo(x1, y1); vg.lineTo(x2, y2); vg.stroke()
      vg.setStrokeColor(progress > 0.85 and "#fff6cc" or "#f38c26"); vg.setLineWidth(2.2)
      vg.setLineDash(DASH_CROSS); vg.beginPath(); vg.moveTo(x1, y1); vg.lineTo(x2, y2); vg.stroke(); vg.setLineDash(nil)
      for step = -CROSS_NODES_PER_ARM, CROSS_NODES_PER_ARM do
        if not (lineIdx == 1 and step == 0) then
          local nx, ny = ca * step * CROSS_NODE_SPACING, sa * step * CROSS_NODE_SPACING
          vg.setFillColor(18 / 255, 8 / 255, 6 / 255, 0.34); vg.fillCircle(nx, ny, CROSS_NODE_RADIUS, 24)
          vg.setFillColor(230 / 255, 110 / 255, 24 / 255, 0.14 + progress * 0.26); vg.fillCircle(nx, ny, CROSS_NODE_RADIUS * progress, 24)
          vg.setStrokeColor(progress > 0.85 and "#fff6cc" or "#ff7a2b"); vg.setLineWidth(2.0); vg.strokeCircle(nx, ny, CROSS_NODE_RADIUS, 24)
        end
      end
    end
    if progress > 0.01 then
      vg.setFillColor(progress > 0.85 and "#fff6cc" or "#f39c12"); vg.fillCircle(0, 0, max(1, 8 * progress), 16)
    end
    vg.pop()
  end
end

function M.drawTectonicCharge(e, fc)
  local st, c = e.actionState, e.charge
  if not c or (st ~= "WINDUP_CHARGE" and st ~= "CHARGING" and st ~= "SKID_TURN") then return end
  local winding = (st == "WINDUP_CHARGE" or st == "SKID_TURN")
  local isSkid = (st == "SKID_TURN")
  local sx, sy = c.startX or c.sx or e.x or 0, c.startY or c.sy or e.y or 0
  local ex, ey = c.endX or c.ex or sx, c.endY or c.ey or sy
  local dx, dy = ex - sx, ey - sy
  local length = sqrt(dx * dx + dy * dy)
  if length < 1 then return end
  local ang = e.aimAngle or c.angle or atan2(dy, dx)

  vg.push(); vg.translate(sx - (e.x or 0), sy - (e.y or 0)); vg.rotate(ang); vg.setLineCap("round")
  vg.setStrokeColor(winding and "rgba(18, 8, 6, 0.38)" or "rgba(18, 8, 6, 0.24)"); vg.setLineWidth(CHARGE_RADIUS * 2)
  vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(length, 0); vg.stroke()
  vg.setStrokeColor(isSkid and "rgba(255, 198, 72, 0.28)" or (winding and "rgba(230, 96, 26, 0.22)" or "rgba(248, 178, 72, 0.16)")); vg.setLineWidth(CHARGE_RADIUS * 1.45)
  vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(length, 0); vg.stroke()
  vg.setStrokeColor(isSkid and "#ffd272" or (winding and "#f39c12" or "#ffe8a8")); vg.setLineWidth(2.2)
  vg.setLineDash(winding and DASH_CHARGE or nil)
  for side = -1, 1, 2 do
    vg.beginPath(); vg.moveTo(0, side * CHARGE_RADIUS); vg.lineTo(length, side * CHARGE_RADIUS); vg.stroke()
  end
  vg.setLineDash(nil)
  local x = 30 + (fc * 2.2) % 68
  while x < length - 15 do
    vg.beginPath(); vg.moveTo(x - 14, -14); vg.lineTo(x, 0); vg.lineTo(x - 14, 14); vg.stroke()
    x = x + 68
  end
  vg.strokeCircle(length, 0, CHARGE_RADIUS, 32); vg.setLineCap("butt"); vg.pop()
  if isSkid then
    for s = -2, 2 do
      local off = s * 9 + sin(fc * 0.4 + s) * 3
      vg.setFillColor(1.0, 224 / 255, 128 / 255, 0.85)
      vg.fillCircle(off, 38 + abs(s) * 2, 2.8, 8)
    end
  end
end

-- Reusable single Litocisto hexagonal reliquary body (used in world loop and intro emergence)
function M.drawSingleLitocistoBody(ox, oy, orad, hpPct, chargeGlow, hitFlash, pal, gr, isP3, showHpRing)
  local r = orad or 17
  local hp = clamp01(hpPct == nil and 1.0 or hpPct)
  local cg = chargeGlow or 0
  vg.push()
  vg.translate(ox, oy)
  if (hitFlash or 0) > 0 then
    vg.setFillColor("#fff8dc"); vg.fillCircle(0, 0, r + 2, 16)
  else
    POLY_ORB_HEX[1],  POLY_ORB_HEX[2]  = 0,         -r - 1
    POLY_ORB_HEX[3],  POLY_ORB_HEX[4]  = r * 0.88,  -r * 0.42
    POLY_ORB_HEX[5],  POLY_ORB_HEX[6]  = r * 0.96,  r * 0.46
    POLY_ORB_HEX[7],  POLY_ORB_HEX[8]  = 0,         r + 1
    POLY_ORB_HEX[9],  POLY_ORB_HEX[10] = -r * 0.92, r * 0.50
    POLY_ORB_HEX[11], POLY_ORB_HEX[12] = -r * 0.84, -r * 0.48
    POLY_ORB_FACET[1], POLY_ORB_FACET[2] = -r * 0.84, -r * 0.48
    POLY_ORB_FACET[3], POLY_ORB_FACET[4] = 0,         -r - 1
    POLY_ORB_FACET[5], POLY_ORB_FACET[6] = 0,         0
    POLY_ORB_FACET[7], POLY_ORB_FACET[8] = -r * 0.92, r * 0.50
    drawBeveledObsidianSlab(POLY_ORB_HEX, 12, pal.obsDark, 0, 0, 0, 0, pal, 1.35, POLY_ORB_FACET, 8, 11, 1, nil, nil, cg)

    -- Reliquary gold crown/base ticks
    vg.setStrokeColor(pal.goldLit); vg.setLineWidth(1.5)
    vg.beginPath()
    vg.moveTo(0, -r - 1.2); vg.lineTo(0, -r * 0.66)
    vg.moveTo(0, r * 0.66); vg.lineTo(0, r + 1.2)
    vg.stroke()

    -- Faceted crystalline diamond core (zero gradShader bind)
    drawFacetedDiamondGem(0, 0, r * 0.44, r * 0.58, pal, gr, cg + (isP3 and 0.4 or 0))

    -- Progressive geometric damage fractures (45/90 deg)
    if hp < 0.72 then
      vg.setStrokeColor(pal.circuitCore); vg.setLineWidth(1.15)
      vg.beginPath()
      vg.moveTo(0, 0); vg.lineTo(r * 0.36, -r * 0.36); vg.lineTo(r * 0.68, -r * 0.36)
      if hp < 0.42 then
        vg.moveTo(0, 0); vg.lineTo(-r * 0.42, r * 0.42); vg.lineTo(-r * 0.72, r * 0.42)
        vg.moveTo(-r * 0.14, -r * 0.14); vg.lineTo(-r * 0.14, -r * 0.70)
      end
      vg.stroke()
    end

    if showHpRing ~= false then
      vg.setStrokeColor("rgba(12, 10, 14, 0.72)"); vg.setLineWidth(3.0); vg.strokeCircle(0, 0, r + 4.5, 24)
      if hp > 0.005 then
        vg.setStrokeColor((hp > 0.50) and "#f1c40f" or ((hp > 0.25) and "#ff9f43" or "#ff4757"))
        vg.setLineWidth(2.0); vg.beginPath(); vg.arc(0, 0, r + 4.5, -PI * 0.5, -PI * 0.5 + TAU * hp, false, 28); vg.stroke()
      end
    end
  end
  vg.pop()
end

function M.drawLitocistos(e, bob, fc, isEnraged, isP3)
  local orbitals = e.orbitals
  if not orbitals or #orbitals == 0 then return end
  local pal, gr = selectPalette(false, isEnraged, isP3)
  local coreY = -12 + bob
  local tetherCol = isP3 and "rgba(255, 72, 48, 0.54)"
    or (isEnraged and "rgba(255, 148, 56, 0.48)" or "rgba(207, 176, 103, 0.42)")

  local nLive = 0
  for i = 1, #orbitals do
    local o = orbitals[i]
    if o and o.active and (o.hp or 0) > 0 then
      nLive = nLive + 1
      LIVE_ORBS_DRAW[nLive] = o
    end
  end
  for k = nLive + 1, #LIVE_ORBS_DRAW do LIVE_ORBS_DRAW[k] = nil end

  -- P2+ fiery thermal tethers between adjacent active Litocistos
  if (isEnraged or isP3) and nLive >= 2 then
    local pairsCount = (nLive >= 3) and nLive or 1
    local pulse = 0.8 + 0.2 * sin(fc * 0.22)
    for idx = 1, pairsCount do
      local a = LIVE_ORBS_DRAW[idx]
      local b = LIVE_ORBS_DRAW[(idx % nLive) + 1]
      local aa, ad = a.angle or a.orbitAngle or 0, a.dist or ORBITAL_DIST_DEFAULT
      local ba, bd = b.angle or b.orbitAngle or 0, b.dist or ORBITAL_DIST_DEFAULT
      local ax, ay = cos(aa) * ad, sin(aa) * ad + bob
      local bx, by = cos(ba) * bd, sin(ba) * bd + bob
      vg.setStrokeColor(isP3 and 1.0 or 1.0, isP3 and 0.22 or 0.46, isP3 and 0.16 or 0.12, 0.45 * pulse)
      vg.setLineWidth(5.5)
      vg.beginPath(); vg.moveTo(ax, ay); vg.lineTo(bx, by); vg.stroke()
      vg.setStrokeColor("#ffd272"); vg.setLineWidth(2.0); vg.stroke()
      local sf = (fc * 0.045 + idx * 0.33) % 1
      vg.setFillColor("#fffbe6")
      vg.fillCircle(ax + (bx - ax) * sf, ay + (by - ay) * sf, 2.8, 8)
    end
  end

  for i = 1, #orbitals do
    local o = orbitals[i]
    if o and o.active and (o.hp or 0) > 0 then
      local ang = o.angle or o.orbitAngle or 0
      local dist = o.dist or ORBITAL_DIST_DEFAULT
      local orad = o.radius or 17
      local ox, oy = cos(ang) * dist, sin(ang) * dist + bob
      local hpPct = clamp01((o.hp or 0) / max(1, o.maxHp or 1))

      vg.setStrokeColor(tetherCol); vg.setLineWidth(1.6); vg.setLineDash(DASH_TETHER)
      vg.beginPath(); vg.moveTo(0, coreY); vg.lineTo(ox, oy); vg.stroke(); vg.setLineDash(nil)

      -- Firing charge-up halo
      local cg = o.chargeGlow or 0
      if cg > 0.05 then
        local cR = orad + 6 + cg * 12
        vg.setStrokeColor(1.0, 214 / 255, 98 / 255, 0.35 + cg * 0.55)
        vg.setLineWidth(1.8 + cg * 1.4)
        vg.strokeCircle(ox, oy, cR, 20)
      end

      for t = 1, 3 do
        local ta = ang - t * 0.12
        local tAlpha = (1 - t / 3.5) * 0.50
        if isP3 then vg.setFillColor(1, 59 / 255, 47 / 255, tAlpha)
        else vg.setFillColor(243 / 255, 146 / 255, 24 / 255, tAlpha) end
        vg.fillCircle(cos(ta) * dist, sin(ta) * dist + bob, max(1, orad * (0.95 - t * 0.25)), 12)
      end

      M.drawSingleLitocistoBody(ox, oy, orad, hpPct, cg, o.hitFlash or 0, pal, gr, isP3, true)
    end
  end
end

-- ============================================================================
-- 3. Destructible Basalt Pillars & Pending Telegraphs (World-Space)
-- ============================================================================
function M.drawBasaltPillars(e, fc, isEnraged, isP3)
  local ex, ey = e.x or 0, e.y or 0
  local pal, gr = selectPalette(false, isEnraged, isP3)

  -- Pending pillar warning telegraphs during WINDUP_PILLARS
  if e.actionState == "WINDUP_PILLARS" and e.pendingPillars then
    local maxT = max(1, e.maxActionTimer or 42)
    local prog = clamp01(1 - ((e.actionTimer or 0) / maxT))
    for i = 1, #e.pendingPillars do
      local pt = e.pendingPillars[i]
      local px, py = (pt.x or ex) - ex, (pt.y or ey) - ey
      vg.setFillColor(20 / 255, 10 / 255, 8 / 255, 0.40)
      vg.fillCircle(px, py, 32, 24)
      vg.setFillColor(230 / 255, 108 / 255, 28 / 255, 0.16 + prog * 0.28)
      vg.fillCircle(px, py, max(4, 30 * prog), 24)
      vg.setStrokeColor(prog > 0.78 and "#fff6cc" or "#f39c12"); vg.setLineWidth(2.2)
      vg.setLineDash(DASH_PILLAR_RES); vg.strokeCircle(px, py, 32, 24); vg.setLineDash(nil)
      -- Emerging obsidian-gold tip
      local h = 16 * prog
      vg.setFillColor(pal.obsMid)
      vg.beginPath(); vg.moveTo(px - 10, py + 4); vg.lineTo(px, py - h); vg.lineTo(px, py + 4); vg.closePath(); vg.fill()
      vg.setFillColor(pal.obsDark)
      vg.beginPath(); vg.moveTo(px, py - h); vg.lineTo(px + 10, py + 4); vg.lineTo(px, py + 4); vg.closePath(); vg.fill()
      vg.beginPath(); vg.moveTo(px - 10, py + 4); vg.lineTo(px, py - h); vg.lineTo(px + 10, py + 4); vg.closePath()
      vg.setStrokeColor(pal.obsInk); vg.setLineWidth(2.0); vg.stroke()
      vg.setStrokeColor(pal.goldMid); vg.setLineWidth(1.2); vg.stroke()
    end
  end

  local pillars = e.pillars
  if not pillars or #pillars == 0 then return end

  for i = 1, #pillars do
    local pil = pillars[i]
    local px, py = (pil.x or ex) - ex, (pil.y or ey) - ey
    local r = pil.radius or 28
    local rise = clamp01(pil.riseProg or 1.0)
    local h = 54 * rise
    local resT = pil.resonateTimer or 0
    local hpPct = clamp01((pil.hp or 1800) / max(1, pil.maxHp or 1800))
    local lifeLeft = pil.life or 720
    local isFlashing = (pil.hitFlash or 0) > 0
    local warnBlink = (lifeLeft < 150) and (sin(fc * 0.42) > 0)

    -- Resonance danger ring during EPICENTER_SURGE P2/P3
    if resT > 0 then
      local pulse = 0.70 + 0.30 * sin(fc * 0.35 + i)
      vg.setFillColor(243 / 255, 118 / 255, 24 / 255, 0.14 * pulse)
      vg.fillCircle(px, py, 115, 36)
      vg.setStrokeColor(1.0, 212 / 255, 102 / 255, 0.85 * pulse); vg.setLineWidth(2.4)
      vg.setLineDash(DASH_PILLAR_RES); vg.strokeCircle(px, py, 115, 36); vg.setLineDash(nil)
    end

    -- Soft contact shadow
    vg.setFillColor(0, 0, 0, 0.62)
    vg.fillEllipse(px, py + 12, r * 1.15, r * 0.46, 0, 22)

    -- Durability ring on ground base
    if hpPct > 0.01 then
      vg.setStrokeColor(warnBlink and "#ff4757" or ((resT > 0) and "#fff6cc" or "#e3bc68"))
      vg.setLineWidth(2.2)
      vg.beginPath(); vg.arc(px, py + 6, r + 4, -PI * 0.5, -PI * 0.5 + TAU * hpPct, false, 24); vg.stroke()
    end

    -- Sculpted 3D obsidian-plum obelisk column with gold trim & 45/90 deg circuits
    if isFlashing then
      vg.setFillColor("#fff2c6"); vg.setStrokeColor("#ff9f43"); vg.setLineWidth(2.4)
      vg.beginPath()
      vg.moveTo(px - r * 0.76, py + 8); vg.lineTo(px - r * 0.68, py - h); vg.lineTo(px, py - h - 10)
      vg.lineTo(px + r * 0.68, py - h); vg.lineTo(px + r * 0.76, py + 8); vg.lineTo(px, py + 16)
      vg.closePath(); vg.fill(); vg.stroke()
    else
      local flashGold = (resT > 0) and 1 or 0
      -- Left sunlit face (solid obsidian-mid + lit bevel facet, zero gradShader bind)
      POLY_PIL_L[1], POLY_PIL_L[2] = px - r * 0.76, py + 6
      POLY_PIL_L[3], POLY_PIL_L[4] = px - r * 0.66, py - h
      POLY_PIL_L[5], POLY_PIL_L[6] = px + 2,        py - h + 6
      POLY_PIL_L[7], POLY_PIL_L[8] = px + 2,        py + 14
      POLY_PIL_FACET[1], POLY_PIL_FACET[2] = px - r * 0.76, py + 6
      POLY_PIL_FACET[3], POLY_PIL_FACET[4] = px - r * 0.66, py - h
      POLY_PIL_FACET[5], POLY_PIL_FACET[6] = px - r * 0.28, py - h + 3
      POLY_PIL_FACET[7], POLY_PIL_FACET[8] = px - r * 0.36, py + 9
      drawBeveledObsidianSlab(POLY_PIL_L, 8, pal.obsMid, 0, 0, 0, 0, pal, 1.45, POLY_PIL_FACET, 8, 1, 3, nil, nil, flashGold)

      -- Right shaded face (solid obsidian-dark)
      POLY_PIL_R[1], POLY_PIL_R[2] = px + 2,        py - h + 6
      POLY_PIL_R[3], POLY_PIL_R[4] = px + r * 0.68, py - h - 2
      POLY_PIL_R[5], POLY_PIL_R[6] = px + r * 0.76, py + 6
      POLY_PIL_R[7], POLY_PIL_R[8] = px + 2,        py + 14
      drawBeveledObsidianSlab(POLY_PIL_R, 8, pal.obsDark, 0, 0, 0, 0, pal, 1.35, nil, 0, nil, nil, nil, nil, flashGold)

      -- Chiseled geometric top cap
      POLY_PIL_CAP[1], POLY_PIL_CAP[2] = px - r * 0.66, py - h
      POLY_PIL_CAP[3], POLY_PIL_CAP[4] = px - r * 0.22, py - h - 10
      POLY_PIL_CAP[5], POLY_PIL_CAP[6] = px + r * 0.34, py - h - 9
      POLY_PIL_CAP[7], POLY_PIL_CAP[8] = px + r * 0.68, py - h - 2
      POLY_PIL_CAP[9], POLY_PIL_CAP[10] = px + 2,       py - h + 6
      drawBeveledObsidianSlab(POLY_PIL_CAP, 10, (resT > 0) and pal.cavityWarm or pal.obsLit, 0, 0, 0, 0, pal, 1.40, nil, 0, 1, 3, nil, nil, flashGold)

      -- Geometric 45/90 deg incandescent circuit polylines (flare strongly when resonating!)
      if rise > 0.25 then
        local isHot = (resT > 0) or isP3
        local circInt = (resT > 0) and 1.0 or (isP3 and 0.78 or (isEnraged and 0.62 or 0.42))
        local circW = (resT > 0) and (2.2 + sin(fc * 0.4) * 0.5) or 1.35
        CIRC_PIL_L[1], CIRC_PIL_L[2] = px - 5,  py + 8
        CIRC_PIL_L[3], CIRC_PIL_L[4] = px - 5,  py - h * 0.28
        CIRC_PIL_L[5], CIRC_PIL_L[6] = px - 10, py - h * 0.44
        CIRC_PIL_L[7], CIRC_PIL_L[8] = px - 10, py - h + 10
        drawCircuitPolyline(CIRC_PIL_L, 8, pal, circInt, circW, isHot)

        CIRC_PIL_R[1], CIRC_PIL_R[2] = px + 10, py + 7
        CIRC_PIL_R[3], CIRC_PIL_R[4] = px + 10, py - h * 0.34
        CIRC_PIL_R[5], CIRC_PIL_R[6] = px + 14, py - h * 0.50
        CIRC_PIL_R[7], CIRC_PIL_R[8] = px + 14, py - h + 11
        drawCircuitPolyline(CIRC_PIL_R, 8, pal, circInt, circW, isHot)
      end

      -- Crown gold pyramid stud
      if rise > 0.35 then
        drawGoldPyramidStud(px + 1, py - h - 2.5, 3.2, pal, (resT > 0) and 1.0 or (isP3 and 0.6 or 0.2))
      end
    end
  end
end

function M.drawSweepSlashOverlay(e, fc)
  local st = e.actionState
  local fade = (st == "SWEEPING_CLAW") and 1.0 or (e.sweepSlashFade or 0)
  if fade <= 0.02 then return end

  local dir = (e.sweepSlashDir == -1) and -1 or 1
  local aStart = e.sweepSlashStartAng or e.sweepStartAng or 0
  local aEnd
  if st == "SWEEPING_CLAW" then
    aEnd = e.sweepCurAng or e.sweepSlashEndAng or aStart
  else
    aEnd = e.sweepSlashEndAng or e.sweepEndAng or aStart
  end
  local span = (aEnd - aStart) * dir
  if span < 0.02 then return end

  local tailSpan = min(span, 1.85)
  local aTail = aEnd - dir * tailSpan
  local aMid = aEnd - dir * min(span, tailSpan * 0.58)
  local aEdge = aEnd - dir * min(span, tailSpan * 0.28)

  vg.push()
  vg.mulAlpha(fade)

  -- Two-tone translucent fiery ribbon behind the sweeping hand (r = 158..212)
  drawArcBand(0, 0, 158, 212, aTail, aEnd, 235 / 255, 76 / 255, 22 / 255, 0.20)
  drawArcBand(0, 0, 168, 208, aMid, aEnd, 255 / 255, 198 / 255, 84 / 255, 0.26)

  -- Five individual flaming claw arcs aligned around SWEEP_HAND_RADIUS (163..207 px)
  vg.setLineCap("round")
  for k = 1, 5 do
    local rad = SWEEP_HAND_RADIUS + SWEEP_CLAW_OFFSETS[k]
    local isEdge = (k == 1 or k == 5)
    local wOuter = isEdge and 3.8 or 4.8
    local wMid = isEdge and 2.1 or 2.6
    local wCore = isEdge and 1.0 or 1.25

    vg.setStrokeColor(255 / 255, 90 / 255, 31 / 255, 0.62)
    vg.setLineWidth(wOuter)
    strokeSafeArc(0, 0, rad, aTail, aEnd, 24)

    vg.setStrokeColor(255 / 255, 210 / 255, 114 / 255, 0.84)
    vg.setLineWidth(wMid)
    strokeSafeArc(0, 0, rad, aMid, aEnd, 18)

    vg.setStrokeColor(255 / 255, 249 / 255, 220 / 255, 0.94)
    vg.setLineWidth(wCore)
    strokeSafeArc(0, 0, rad, aEdge, aEnd, 12)
  end
  vg.setLineCap("butt")

  -- Bright tip sparks riding the leading edge of the 5 claws during active sweep
  if st == "SWEEPING_CLAW" then
    local ca, sa = cos(aEnd), sin(aEnd)
    for k = 1, 5 do
      local rad = SWEEP_HAND_RADIUS + SWEEP_CLAW_OFFSETS[k]
      local sx, sy = ca * rad, sa * rad
      local sR = (k == 3) and 4.4 or (3.0 + ((fc + k) % 2) * 0.6)
      vg.setFillColor("#fff9dc")
      vg.fillCircle(sx, sy, sR, 10)
    end
  end

  vg.pop()
end

return M
