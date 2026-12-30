-- Boss 2: Ignis Lithos, o Monólito Abissal — World-Space FX, Telegraphs, Litocistos & Basalt Pillars
-- Zero-GC module extracted from abyssalMonolithRenderer.lua (Fase 0).

local vg = require("src.render.vg")
local mats = require("src.render.bosses.abyssalMonolithMaterials")
local hands = require("src.render.bosses.abyssalMonolithHands")
local propsRenderer = require("src.render.bosses.abyssalMonolithPropsRenderer")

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
local DASH_WHIRL = mats.DASH_WHIRL
local DASH_SALVO = mats.DASH_SALVO
local DASH_CROSS = mats.DASH_CROSS
local DASH_CHARGE = mats.DASH_CHARGE
local DASH_CATACLYSM = mats.DASH_CATACLYSM
local SHARED = mats.SHARED
local clamp01 = mats.clamp01
local setLin = mats.setLin
local setRad = mats.setRad
local selectPalette = mats.selectPalette
local drawBeveledObsidianSlab = mats.drawBeveledObsidianSlab
local drawFacetedDiamondGem = mats.drawFacetedDiamondGem

local POLY_ORB_HEX = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_ORB_FACET = { 0, 0, 0, 0, 0, 0, 0, 0 }

local function strokeDashedSeg(x0, y0, x1, y1, dashLen, gapLen)
  local dx, dy = x1 - x0, y1 - y0
  local dist = sqrt(dx * dx + dy * dy)
  if dist < 1 then return end
  local ux, uy = dx / dist, dy / dist
  local step = dashLen + gapLen
  local pos = 0
  vg.beginPath()
  while pos < dist do
    local ePos = min(dist, pos + dashLen)
    vg.moveTo(x0 + ux * pos, y0 + uy * pos)
    vg.lineTo(x0 + ux * ePos, y0 + uy * ePos)
    pos = pos + step
  end
  vg.stroke()
end

local function strokeDashedCircle(cx, cy, r, dashCount, duty)
  local step = TAU / dashCount
  local span = step * (duty or 0.56)
  vg.beginPath()
  for i = 0, dashCount - 1 do
    local a0 = i * step
    local am = a0 + span * 0.5
    local a1 = a0 + span
    vg.moveTo(cx + cos(a0) * r, cy + sin(a0) * r)
    vg.lineTo(cx + cos(am) * r, cy + sin(am) * r)
    vg.lineTo(cx + cos(a1) * r, cy + sin(a1) * r)
  end
  vg.stroke()
end

local SURGE_SPIKES = {}
for i = 0, 9 do
  SURGE_SPIKES[i + 1] = {
    ang = (i / 10) * TAU + ((i % 2 == 0) and 0.08 or -0.07),
    r = 172 + ((i * 37) % 44),
    w = 12 + (i % 3) * 3.0,
    h = 26 + ((i * 19) % 14),
    tilt = ((i % 2 == 0) and 1 or -1) * 0.14,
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
      local rr = (tr.r or 24) * (0.76 + 0.24 * frac)
      local erx, ery = rr * 1.24, rr * 0.56
      local pulse = 0.86 + 0.14 * sin(fc * 0.18 + i * 1.7)
      local isHot = (frac > 0.65)
      local coolT = isHot and 1.0 or (frac / 0.65)

      -- 1. Cooled basalt slag crust base plate
      vg.setFillColor("#12090d", 0.56 * frac)
      vg.fillEllipse(rx, ry + 1.5, erx + 2.2, ery + 1.8, 0, 16)

      -- 2. Cooling magma core (hot gold-orange >0.65, cooling crimson-plum <=0.65)
      local m = isHot and SHARED.meltTrailDyn or SHARED.meltTrailCool
      m.colors[1][4] = (isHot and 0.68 or 0.62) * coolT * pulse
      m.colors[2][4] = (isHot and 0.56 or 0.52) * coolT
      m.colors[3][4] = (isHot and 0.38 or 0.42) * frac
      m.colors[4][4] = 0
      vg.setFillGradient(setRad(m, rx, ry, 2, rx, ry, erx))
      vg.fillEllipse(rx, ry, erx, ery, 0, 18)
      vg.setFillGradient(nil)

      -- 3. Subtle dark slag rim contour (melts cleanly into hex stone as plate cools)
      vg.setStrokeColor("#0c0912", 0.42 * frac)
      vg.setLineWidth(1.25)
      vg.strokeEllipse(rx, ry, erx, ery, 0, 16)

      -- 4. Two angular 45/90 deg basalt-hex cracks cooling from gold-orange to dim ember
      local crackCol = isHot and "#ffd272" or "#d95b22"
      local crackA = (isHot and 0.82 or (0.64 * coolT)) * pulse
      vg.setStrokeColor("#0c0912", 0.72 * frac)
      vg.setLineWidth(2.4)
      vg.beginPath()
      vg.moveTo(rx - rr * 0.62, ry + 1.0)
      vg.lineTo(rx - rr * 0.20, ry - rr * 0.18)
      vg.lineTo(rx + rr * 0.22, ry - rr * 0.18)
      vg.lineTo(rx + rr * 0.54, ry + rr * 0.12)
      vg.moveTo(rx - rr * 0.20, ry - rr * 0.18)
      vg.lineTo(rx - rr * 0.20, ry + rr * 0.24)
      vg.lineTo(rx + rr * 0.08, ry + rr * 0.24)
      vg.stroke()

      vg.setStrokeColor(crackCol, crackA)
      vg.setLineWidth(1.1)
      vg.stroke()
      if isHot then
        vg.setStrokeColor("#fff3cc", 0.65 * pulse)
        vg.setLineWidth(0.6)
        vg.stroke()
      end
    end
  end
end

function M.drawThermalVents(e, fc)
  if not e or not e.thermalVents or #e.thermalVents == 0 then return end
  local ex, ey = e.x or 0, e.y or 0
  if ex ~= 0 or ey ~= 0 then
    vg.push()
    vg.translate(-ex, -ey)
    propsRenderer.drawThermalVents(e, fc, 1.0)
    vg.pop()
  else
    propsRenderer.drawThermalVents(e, fc, 1.0)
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
    local hotEdge = (progress > 0.80) and "#fff6cc" or "#ff8a24"

    -- Central safe corridor dashed amber guide (zero-GC)
    vg.setStrokeColor("rgba(255, 236, 178, 0.56)"); vg.setLineWidth(2.0)
    strokeDashedSeg(ca * 54, sa * 54, ca * 440, sa * 440, 10, 8)

    -- Twin organic tectonic fissure lanes (offset ±78, length 420, soft translucent bed + zigzag fault)
    for side = -1, 1, 2 do
      local offX, offY = px * side * 78, py * side * 78
      local x0, y0 = offX + ca * 48, offY + sa * 48
      local x1, y1 = offX + ca * 468, offY + sa * 468

      -- Soft translucent volcanic scorch strip (keeps hex stone visible)
      vg.setLineCap("round")
      vg.setStrokeColor(16 / 255, 8 / 255, 12 / 255, 0.24 + progress * 0.12); vg.setLineWidth(54)
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      vg.setStrokeColor(218 / 255, 78 / 255, 22 / 255, 0.08 + progress * 0.18); vg.setLineWidth(max(6, 44 * progress))
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      vg.setLineCap("butt")

      -- Chiseled dark-ink + glowing outer fissure boundaries
      for edge = -1, 1, 2 do
        local ex0, ey0 = x0 + px * edge * 27, y0 + py * edge * 27
        local ex1, ey1 = x1 + px * edge * 27, y1 + py * edge * 27
        vg.setStrokeColor("#0c0912", 0.55); vg.setLineWidth(3.2)
        vg.beginPath(); vg.moveTo(ex0, ey0); vg.lineTo(ex1, ey1); vg.stroke()
        vg.setStrokeColor(hotEdge, 0.78 + progress * 0.20); vg.setLineWidth(1.55)
        strokeDashedSeg(ex0, ey0, ex1, ey1, 18, 7)
      end

      -- Longitudinal zigzag tectonic fault down lane centerline
      vg.beginPath()
      vg.moveTo(x0, y0)
      for n = 1, 6 do
        local nd = 75 + (n - 1) * 68
        local jOff = ((n % 2 == 0) and 1 or -1) * 7.5 * side
        vg.lineTo(offX + ca * nd + px * jOff, offY + sa * nd + py * jOff)
      end
      vg.lineTo(x1, y1)
      vg.setStrokeColor("#0c0912", 0.86); vg.setLineWidth(4.4); vg.stroke()
      vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#ff8a24", 0.55 + progress * 0.42); vg.setLineWidth(1.7); vg.stroke()

      -- 6 subtle 2.5D elliptical eruption nodes & directional heat streaks along the fault
      for n = 1, 6 do
        local nd = 75 + (n - 1) * 68
        local jOff = ((n % 2 == 0) and 1 or -1) * 5.0 * side
        local nx, ny = offX + ca * nd + px * jOff, offY + sa * nd + py * jOff
        local nrX = 22
        local nrY = 16
        vg.setFillColor("#150a0e", 0.34 + progress * 0.16)
        vg.fillEllipse(nx, ny, nrX, nrY, aim, 16)
        vg.setFillColor(243 / 255, 118 / 255, 24 / 255, 0.16 + progress * 0.30)
        vg.fillEllipse(nx, ny, max(3, nrX * progress), max(2, nrY * progress), aim, 16)
        vg.setStrokeColor(hotEdge, 0.58 + progress * 0.34); vg.setLineWidth(1.35)
        vg.strokeEllipse(nx, ny, nrX, nrY, aim, 16)
        local stDist = ((fc * 3.2 + n * 41) % 52) - 18
        local sx0, sy0 = nx + ca * stDist, ny + sa * stDist
        vg.setStrokeColor("#ffd272", 0.42 * progress); vg.setLineWidth(1.1)
        vg.beginPath(); vg.moveTo(sx0, sy0); vg.lineTo(sx0 + ca * 14, sy0 + sa * 14); vg.stroke()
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
    vg.setStrokeColor("rgba(244, 226, 178, 0.88)"); vg.setLineWidth(2.2)
    strokeDashedCircle(0, 0, 118, 28, 0.56)

    drawAnnulus(0, 0, 140, 245, 28 / 255, 12 / 255, 14 / 255, 0.22 + progress * 0.12)
    drawAnnulus(0, 0, 140, 245, 212 / 255, 78 / 255, 20 / 255, 0.07 + progress * 0.16)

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
      local sh, sw = sp.h * spikeGrow, sp.w * 0.52
      vg.push(); vg.translate(sx, sy); vg.rotate(sp.tilt)
      vg.setFillColor("#0c0912", 0.56); vg.fillEllipse(2, 2.5, sw * 1.65, 4.4, 0, 12)
      vg.setFillColor(243 / 255, 118 / 255, 24 / 255, 0.34 + progress * 0.42); vg.fillEllipse(0, 1.2, sw * 1.35, 3.0, 0, 10)
      if sh > 2 then
        vg.setFillColor("#3c324a"); vg.beginPath(); vg.moveTo(-sw, 1.5); vg.lineTo(-sw * 0.38, -sh * 0.52); vg.lineTo(0, -sh); vg.lineTo(0, 2.5); vg.closePath(); vg.fill()
        vg.setFillColor("#15111c"); vg.beginPath(); vg.moveTo(0, -sh); vg.lineTo(sw * 0.42, -sh * 0.48); vg.lineTo(sw, 1.5); vg.lineTo(0, 2.5); vg.closePath(); vg.fill()
        vg.setStrokeColor("#ecd18c", 0.85); vg.setLineWidth(1.0)
        vg.beginPath(); vg.moveTo(-sw, 1.5); vg.lineTo(-sw * 0.38, -sh * 0.52); vg.lineTo(0, -sh); vg.stroke()
        vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#ff9436", 0.92); vg.setLineWidth(1.25)
        vg.beginPath(); vg.moveTo(0, 2.0); vg.lineTo(0, -sh * 0.80); vg.stroke()
        vg.setStrokeColor("#0c0912"); vg.setLineWidth(1.9)
        vg.beginPath(); vg.moveTo(-sw, 1.5); vg.lineTo(-sw * 0.38, -sh * 0.52); vg.lineTo(0, -sh); vg.lineTo(sw * 0.42, -sh * 0.48); vg.lineTo(sw, 1.5); vg.lineTo(0, 2.5); vg.closePath(); vg.stroke()
      end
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
      if hp < 0.995 then
        vg.setStrokeColor("rgba(12, 10, 14, 0.76)"); vg.setLineWidth(3.0); vg.strokeCircle(0, 0, r + 4.5, 22)
        if hp > 0.005 then
          vg.setStrokeColor((hp > 0.50) and "#f1c40f" or ((hp > 0.25) and "#ff9f43" or "#ff4757"))
          vg.setLineWidth(2.0); vg.beginPath(); vg.arc(0, 0, r + 4.5, -PI * 0.5, -PI * 0.5 + TAU * hp, false, 24); vg.stroke()
        end
      else
        vg.setStrokeColor(pal.goldMid, 0.36); vg.setLineWidth(1.1); vg.strokeCircle(0, 0, r + 3.8, 20)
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

  -- Ground contact shadow beneath each active Litocisto for 3D float weight
  local altScale = max(0.75, min(1.15, 1.0 - bob * 0.006))
  for i = 1, nLive do
    local o = LIVE_ORBS_DRAW[i]
    local ang = o.angle or o.orbitAngle or 0
    local dist = o.dist or ORBITAL_DIST_DEFAULT
    local orad = o.radius or 17
    local ox = cos(ang) * dist
    local oy = sin(ang) * dist + 54
    vg.setFillColor("#09060e", 0.28)
    vg.fillEllipse(ox, oy, orad * 1.05 * altScale, orad * 0.42 * altScale, 0, 12)
  end

  -- P2+ oscillating 3-segment thermal tethers + golden diamond anchor nodes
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
      local dx, dy = bx - ax, by - ay
      local len = max(1, sqrt(dx * dx + dy * dy))
      local nx, ny = -dy / len, dx / len
      local sway = sin(fc * 0.22 + idx * 1.9) * 4.5
      local m1x = ax + dx * 0.33 + nx * sway
      local m1y = ay + dy * 0.33 + ny * sway
      local m2x = ax + dx * 0.67 - nx * sway
      local m2y = ay + dy * 0.67 - ny * sway

      vg.setStrokeColor(isP3 and 1.0 or 1.0, isP3 and 0.22 or 0.46, isP3 and 0.16 or 0.12, 0.44 * pulse)
      vg.setLineWidth(5.0)
      vg.beginPath(); vg.moveTo(ax, ay); vg.lineTo(m1x, m1y); vg.lineTo(m2x, m2y); vg.lineTo(bx, by); vg.stroke()
      vg.setStrokeColor("#ffd272", 0.90); vg.setLineWidth(1.8); vg.stroke()

      local sf = (fc * 0.045 + idx * 0.33) % 1
      local sx = ax + dx * sf + nx * sin(sf * TAU) * sway
      local sy = ay + dy * sf + ny * sin(sf * TAU) * sway
      vg.setFillColor("#fffbe6")
      vg.fillCircle(sx, sy, 2.7, 6)

      local anx, any = ax + (dx / len) * 20, ay + (dy / len) * 20
      vg.setFillColor(pal.goldLit)
      vg.beginPath()
      vg.moveTo(anx, any - 3.6); vg.lineTo(anx + 3.6, any); vg.lineTo(anx, any + 3.6); vg.lineTo(anx - 3.6, any)
      vg.closePath(); vg.fill()
      vg.setStrokeColor(pal.obsInk); vg.setLineWidth(1.0); vg.stroke()
    end
  end

  for i = 1, nLive do
    local o = LIVE_ORBS_DRAW[i]
    local ang = o.angle or o.orbitAngle or 0
    local dist = o.dist or ORBITAL_DIST_DEFAULT
    local orad = o.radius or 17
    local ox, oy = cos(ang) * dist, sin(ang) * dist + bob
    local hpPct = clamp01((o.hp or 0) / max(1, o.maxHp or 1))

    -- Zero-GC radial dashed tether from core to orbital
    vg.setStrokeColor(tetherCol); vg.setLineWidth(1.5)
    strokeDashedSeg(0, coreY, ox, oy, 5, 4)

    -- Angular faceted diamond orbital wake (replaces generic orange circles)
    for t = 1, 3 do
      local ta = ang - t * 0.11
      local tx, ty = cos(ta) * dist, sin(ta) * dist + bob
      local tang = ta + PI * 0.5
      local tAlpha = (1 - t / 3.6) * 0.62
      local dl = max(3.5, orad * (0.68 - t * 0.15))
      local dw = dl * 0.50
      vg.push()
      vg.translate(tx, ty)
      vg.rotate(tang)
      vg.setFillColor(pal.obsDark, tAlpha * 0.85)
      vg.beginPath()
      vg.moveTo(dl, 0); vg.lineTo(0, -dw); vg.lineTo(-dl * 1.15, 0); vg.lineTo(0, dw)
      vg.closePath(); vg.fill()
      vg.setFillColor(isP3 and "#ff3b2f" or "#ff9436", tAlpha)
      vg.beginPath()
      vg.moveTo(dl * 0.65, 0); vg.lineTo(0, -dw * 0.55); vg.lineTo(-dl * 0.72, 0); vg.lineTo(0, dw * 0.55)
      vg.closePath(); vg.fill()
      vg.pop()
    end

    M.drawSingleLitocistoBody(ox, oy, orad, hpPct, o.chargeGlow or 0, o.hitFlash or 0, pal, gr, isP3, true)

    -- Firing charge-up flare at hexagon vertices + 4 converging energy ticks
    local cg = o.chargeGlow or 0
    if cg > 0.05 then
      local rOut = orad + 12 * (1 - cg * 0.65)
      local rIn = orad + 2
      vg.setStrokeColor(isP3 and "#ff7a52" or "#ffd272", 0.45 + cg * 0.52)
      vg.setLineWidth(1.6 + cg * 0.9)
      vg.beginPath()
      for k = 0, 3 do
        local ca = k * (PI * 0.5) + PI * 0.25
        vg.moveTo(ox + cos(ca) * rOut, oy + sin(ca) * rOut)
        vg.lineTo(ox + cos(ca) * rIn, oy + sin(ca) * rIn)
      end
      vg.stroke()
      vg.setFillColor("#fff6cc", 0.60 + cg * 0.38)
      vg.fillCircle(ox, oy - orad - 1, 2.2 + cg * 1.6, 6)
      vg.fillCircle(ox, oy + orad + 1, 2.2 + cg * 1.6, 6)
    end
  end
end

-- ============================================================================
-- 3. Destructible Basalt Pillars & Pending Telegraphs (Retrocompat Wrapper)
-- ============================================================================
function M.drawBasaltPillars(e, fc, isEnraged, isP3)
  if not e then return end
  local ex, ey = e.x or 0, e.y or 0
  if ex ~= 0 or ey ~= 0 then
    vg.push()
    vg.translate(-ex, -ey)
    propsRenderer.drawBasaltPillars(e, fc, isEnraged, isP3, 1.0)
    vg.pop()
  else
    propsRenderer.drawBasaltPillars(e, fc, isEnraged, isP3, 1.0)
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
