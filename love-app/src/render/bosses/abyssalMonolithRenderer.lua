-- Boss 2: Ignis Lithos, o Monólito Abissal — 1:1 GPU Vector Renderer
-- Faithful port of src/entities/bosses/abyssalMonolith/render.js (world-space; screen banner stays in bossRegistry for Fase V17)
-- and src/entities/bosses/abyssalMonolith/charge.js.

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")

local M = {}

local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt
local abs = math.abs
local max = math.max
local min = math.min
local random = math.random
local PI = math.pi
local TAU = PI * 2

local ORBITAL_DIST_DEFAULT = 114
local CROSS_NODES_PER_ARM = 5
local CROSS_NODE_SPACING = 52
local CROSS_NODE_RADIUS = 32
local CHARGE_RADIUS = 58
local CALDERA_Y = 50

-- Read-only defaults for minimal callers (Bestiary, unit tests)
local DEFAULT_PLATES = {
  { angleOffset = 0.78, dist = 84, baseDist = 84, size = 26, wobblePhase = 0 },
  { angleOffset = 2.35, dist = 84, baseDist = 84, size = 24, wobblePhase = 1.5 },
  { angleOffset = 3.92, dist = 84, baseDist = 84, size = 27, wobblePhase = 3.0 },
  { angleOffset = 5.49, dist = 84, baseDist = 84, size = 24, wobblePhase = 4.5 },
}

local DEFAULT_GAUNTLETS = {
  left  = { x = -62, y = -8, lift = 0, rot = -0.15, grip = 0.15 },
  right = { x = 62,  y = -8, lift = 0, rot = 0.15,  grip = 0.15 },
}

local GAUNTLETS_RISE = {
  left  = { x = -62, y = 18, lift = 0, rot = -0.35, grip = 0.15 },
  right = { x = 62,  y = 18, lift = 0, rot = 0.35,  grip = 0.15 },
}

local GAUNTLETS_READY = {
  left  = { x = -62, y = -6, lift = 0, rot = -0.15, grip = 0.15 },
  right = { x = 62,  y = -6, lift = 0, rot = 0.15,  grip = 0.15 },
}

local GAUNTLETS_SLAM = {
  left  = { x = -62, y = -6, lift = 0, rot = -0.15, grip = 0.90 },
  right = { x = 62,  y = -6, lift = 0, rot = 0.15,  grip = 0.90 },
}

local SUB_ROCKS = {
  { x = -28, yOff = 34, r = 4.5, wob = 0.0 },
  { x = 0,   yOff = 42, r = 6.0, wob = 1.5 },
  { x = 28,  yOff = 32, r = 4.0, wob = 3.0 },
}

local STALACTITES = {
  { x = -36, len = 16, w = 5 },
  { x = -22, len = 24, w = 6 },
  { x = -8,  len = 32, w = 7 },
  { x = 8,   len = 30, w = 7 },
  { x = 22,  len = 22, w = 6 },
  { x = 36,  len = 15, w = 5 },
}

local FINGER_DEFS = {
  { baseX = 14,  baseY = 11, baseAng = 0.65,  p1Len = 8,  p2Len = 7,  thick = 3.8, sign = 1 },
  { baseX = 6,   baseY = 15, baseAng = 0.18,  p1Len = 10, p2Len = 9,  thick = 3.5, sign = 1 },
  { baseX = -2,  baseY = 15, baseAng = -0.05, p1Len = 11, p2Len = 10, thick = 3.7, sign = 1 },
  { baseX = -10, baseY = 13, baseAng = -0.32, p1Len = 9,  p2Len = 8,  thick = 3.3, sign = 1 },
}

local DASH_VENT = { 6, 5 }
local DASH_SAFE = { 8, 6 }
local DASH_WHIRL = { 10, 6 }
local DASH_SALVO = { 8, 5 }
local DASH_CROSS = { 12, 6 }
local DASH_CHARGE = { 12, 8 }
local DASH_TETHER = { 4, 4 }

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

-- ============================================================================
-- Pre-compiled gradient palettes & reusable descriptors (zero per-frame alloc)
-- ============================================================================
local function makeLinDesc(compiled)
  return {
    type = 1, x0 = 0, y0 = 0, x1 = 1, y1 = 0, r0 = 0, r1 = 0,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId
  }
end

local function makeRadDesc(compiled)
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId
  }
end

local function makeDynRadDesc(compiled)
  local colorsCopy = {}
  for i = 1, 8 do
    local c = compiled.colors[i]
    if c then
      colorsCopy[i] = { c[1], c[2], c[3], c[4] }
    else
      colorsCopy[i] = { 0, 0, 0, 0 }
    end
  end
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = colorsCopy, stopsId = nil -- always re-upload mutated stop alphas
  }
end

local function setLin(g, x0, y0, x1, y1)
  g.x0, g.y0, g.x1, g.y1 = x0, y0, x1, y1
  return g
end

local function setRad(g, x0, y0, r0, x1, y1, r1)
  g.x0, g.y0, g.r0, g.x1, g.y1, g.r1 = x0, y0, max(0, r0), x1, y1, max(0.001, r1)
  return g
end

-- Shadow gradients
local G_SHADOW_PENUMBRA = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(12, 6, 4, 0.75)" },
  { 0.55, "rgba(20, 10, 6, 0.38)" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))
local G_SHADOW_CONTACT = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(0, 0, 0, 0.90)" },
  { 0.80, "rgba(10, 4, 2, 0.45)" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))
local G_SHADOW_HEAT_P2 = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(230, 126, 34, 0.25)" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))
local G_SHADOW_HEAT_P3 = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 23, 68, 0.35)" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))

-- Thermal vent & zone gradients
local G_THERMAL_VENT = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(241, 196, 15, 0.40)" },
  { 0.50, "rgba(230, 126, 34, 0.20)" },
  { 1.00, "rgba(211, 84, 0, 0)" },
}))
local G_SURGE_SAFE = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(46, 204, 113, 0.22)" },
  { 0.75, "rgba(46, 204, 113, 0.10)" },
  { 1.00, "rgba(46, 204, 113, 0)" },
}))
local G_SALVO_BEAM = makeLinDesc(vg.compileStops({
  { 0.00, "rgba(255, 71, 87, 0.85)" },
  { 0.70, "rgba(230, 126, 34, 0.55)" },
  { 1.00, "rgba(241, 196, 15, 0.05)" },
}))
local G_EJECT_TRAIL = makeLinDesc(vg.compileStops({
  { 0.00, "rgba(230, 126, 34, 0)" },
  { 1.00, "rgba(243, 156, 18, 0.85)" },
}))

-- Dynamic gradients (individual stop alphas vary non-uniformly)
local G_INTRO_CALDERA_DYN = makeDynRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 245, 200, 0.90)" },
  { 0.25, "rgba(243, 156, 18, 0.85)" },
  { 0.65, "rgba(211, 84, 0, 0.65)" },
  { 0.92, "rgba(39, 12, 6, 0.80)" },
  { 1.00, "rgba(10, 4, 2, 0)" },
}))
local G_EPICENTER_DYN = makeDynRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 23, 68, 0.25)" },
  { 0.70, "rgba(230, 126, 34, 0.15)" },
  { 1.00, "rgba(211, 84, 0, 0)" },
}))

-- Caldera lake gradients (P1/P2/P3)
local G_CALDERA_P1 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.35, "#f39c12" },
  { 0.85, "#d35400" },
  { 1.00, "#1b0508" },
}))
local G_CALDERA_P2 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.35, "#f39c12" },
  { 0.85, "#e74c3c" },
  { 1.00, "#1b0508" },
}))
local G_CALDERA_P3 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.35, "#ff7675" },
  { 0.85, "#ff1744" },
  { 1.00, "#1b0508" },
}))

-- Core eye gradients (vuln / P1 / P2 or channeling / P3)
local G_CORE_VULN = makeRadDesc(vg.compileStops({
  { 0.00, "#57606f" },
  { 0.70, "#1e272e" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))
local G_CORE_P1 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.35, "#f1c40f" },
  { 0.80, "#d35400" },
  { 1.00, "rgba(211, 84, 0, 0)" },
}))
local G_CORE_P2 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.30, "#ff9f43" },
  { 0.80, "#c0392b" },
  { 1.00, "rgba(192, 57, 43, 0)" },
}))
local G_CORE_P3 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.25, "#ff4757" },
  { 0.75, "#8b0000" },
  { 1.00, "rgba(139, 0, 0, 0)" },
}))

-- Litocisto magma interior gradients (P1 / P2 / P3)
local G_ORB_P1 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.45, "#f1c40f" },
  { 1.00, "#d35400" },
}))
local G_ORB_P2 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.45, "#ff6b81" },
  { 1.00, "#c0392b" },
}))
local G_ORB_P3 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.45, "#ff4d4d" },
  { 1.00, "#8b0000" },
}))

-- Phase morph aura gradients
local G_MORPH_P2 = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 159, 67, 0.45)" },
  { 0.65, "rgba(255, 159, 67, 0.18)" },
  { 1.00, "rgba(255, 159, 67, 0)" },
}))
local G_MORPH_P3 = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 71, 87, 0.45)" },
  { 0.65, "rgba(255, 71, 87, 0.18)" },
  { 1.00, "rgba(255, 71, 87, 0)" },
}))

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
    local v1 = annulusVerts[i * 2 + 1]
    local v2 = annulusVerts[i * 2 + 2]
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

-- ============================================================================
-- 1. Shadow (render.js:740-777)
-- ============================================================================
local function drawShadow(e, bob, isVuln)
  local shadowY = 56 + (isVuln and 12 or 0)
  local shadowRadius = max(4, (e.radius or 48) * 0.94 - (isVuln and 0 or bob * 0.35))

  -- 1. Outer soft penumbra
  vg.setFillGradient(setRad(G_SHADOW_PENUMBRA, 0, shadowY, 6, 0, shadowY, shadowRadius))
  vg.fillEllipse(0, shadowY, shadowRadius, shadowRadius * 0.42, 0, 28)
  vg.setFillGradient(nil)

  -- 2. Deep central contact AO
  local contactR = max(3, shadowRadius * 0.42)
  vg.setFillGradient(setRad(G_SHADOW_CONTACT, 0, shadowY, 2, 0, shadowY, contactR))
  vg.fillEllipse(0, shadowY, contactR, contactR * 0.45, 0, 22)
  vg.setFillGradient(nil)

  -- 3. Thermal ground glow (P2/P3)
  if e.isEnraged or e.isPhase3 then
    local heatR = max(5, shadowRadius * 0.7)
    local hGrad = e.isPhase3 and G_SHADOW_HEAT_P3 or G_SHADOW_HEAT_P2
    vg.setFillGradient(setRad(hGrad, 0, shadowY, 4, 0, shadowY, heatR))
    vg.fillEllipse(0, shadowY, heatR, heatR * 0.42, 0, 24)
    vg.setFillGradient(nil)
  end
end

-- ============================================================================
-- 2. Thermal Vents (render.js:785-832)
-- ============================================================================
local function drawThermalVents(e, fc)
  local vents = e.thermalVents
  if not vents or #vents == 0 then return end
  local ex, ey = e.x or 0, e.y or 0

  for i = 1, #vents do
    local vent = vents[i]
    if vent and vent.active then
      local relX = (vent.x or ex) - ex
      local relY = (vent.y or ey) - ey
      local pulse = sin(fc * 0.08 + (vent.pulsePhase or 0)) * 3
      local curR = max(4, (vent.radius or 32) + pulse)

      vg.setFillGradient(setRad(G_THERMAL_VENT, relX, relY, 4, relX, relY, curR))
      vg.fillCircle(relX, relY, curR, 28)
      vg.setFillGradient(nil)

      local ringAlpha = max(0.1, min(1, 0.45 + pulse * 0.08))
      vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, ringAlpha)
      vg.setLineWidth(2.0)
      vg.setLineDash(DASH_VENT)
      vg.strokeCircle(relX, relY, curR * 0.85, 28)
      vg.setLineDash(nil)

      vg.setFillColor("#2c3e50")
      vg.setStrokeColor("#f1c40f")
      vg.setLineWidth(1.6)
      vg.beginPath()
      vg.moveTo(relX, relY - 12)
      vg.lineTo(relX + 7, relY - 2)
      vg.lineTo(relX, relY + 10)
      vg.lineTo(relX - 7, relY - 2)
      vg.closePath()
      vg.fill()
      vg.stroke()

      vg.setFillColor("#f1c40f")
      vg.fillCircle(relX, relY - 2, 3, 12)
    end
  end
end

-- ============================================================================
-- 3. Telegraphs & Combat Zones (render.js:840-1164)
-- ============================================================================
local function drawTelegraphsAndZones(e, fc)
  local st = e.actionState
  local ex, ey = e.x or 0, e.y or 0

  -- 1. WINDUP_SLAM cone with fracture spines & lock-in reticle
  if st == "WINDUP_SLAM" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local aim = e.aimAngle or 0
    local arcHalf = e.slamArc or (PI * 0.31)
    local r = e.slamRadius or 185

    vg.setFillColor(231 / 255, 76 / 255, 60 / 255, 0.12 + progress * 0.35)
    vg.beginPath()
    vg.moveTo(0, 0)
    vg.arc(0, 0, r, aim - arcHalf, aim + arcHalf, false, 32)
    vg.closePath()
    vg.fill()

    if e.aimLocked then
      local lockPulse = (sin(fc * 0.4) + 1) * 0.5
      vg.setStrokeColor(lockPulse > 0.5 and "#ffffff" or "#ff1744")
      vg.setLineWidth(3.6)
    else
      vg.setStrokeColor(progress > 0.80 and "#ffffff" or "#f39c12")
      vg.setLineWidth(2.4)
    end
    vg.beginPath()
    vg.arc(0, 0, r, aim - arcHalf, aim + arcHalf, false, 32)
    vg.stroke()

    local spineCount = 5
    vg.setStrokeColor(1, 234 / 255, 167 / 255, 0.3 + progress * 0.6)
    vg.setLineWidth(1.8)
    for s = 0, spineCount - 1 do
      local fracAng = aim - arcHalf + (s / (spineCount - 1)) * (arcHalf * 2)
      vg.beginPath()
      vg.moveTo(0, 0)
      vg.lineTo(cos(fracAng) * (r * progress), sin(fracAng) * (r * progress))
      vg.stroke()
    end

    if e.aimLocked then
      vg.setStrokeColor("#ffffff")
      vg.setLineWidth(2.0)
      vg.beginPath()
      vg.moveTo(0, 0)
      vg.lineTo(cos(aim) * r, sin(aim) * r)
      vg.stroke()

      local targetX = cos(aim) * (r * 0.65)
      local targetY = sin(aim) * (r * 0.65)
      vg.setStrokeColor("#ff1744")
      vg.setLineWidth(2.2)
      vg.strokeCircle(targetX, targetY, 14, 24)

      vg.setFillColor("#ffffff")
      vg.fillCircle(targetX, targetY, 3.5, 12)

      vg.setStrokeColor("#ff1744")
      vg.setLineWidth(2.2)
      vg.beginPath()
      vg.moveTo(targetX - 18, targetY); vg.lineTo(targetX + 18, targetY)
      vg.moveTo(targetX, targetY - 18); vg.lineTo(targetX, targetY + 18)
      vg.stroke()
    end
  end

  -- 2. WINDUP_EPICENTER
  if st == "WINDUP_EPICENTER" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local coreR = 115

    G_EPICENTER_DYN.colors[1][4] = 0.25 + progress * 0.45
    G_EPICENTER_DYN.colors[2][4] = 0.15 + progress * 0.35
    G_EPICENTER_DYN.colors[3][4] = 0
    vg.setFillGradient(setRad(G_EPICENTER_DYN, 0, 0, 10, 0, 0, coreR))
    vg.fillCircle(0, 0, coreR, 40)
    vg.setFillGradient(nil)

    local crackCount = 8
    vg.setStrokeColor(progress > 0.80 and "#ffffff" or "#ff4757")
    vg.setLineWidth(2.4)
    for c = 0, crackCount - 1 do
      local ca = (c * TAU) / crackCount
      local cDist = coreR * (0.3 + progress * 0.7)
      local j = (c % 2 == 0) and 5 or -5
      vg.beginPath()
      vg.moveTo(0, 0)
      vg.lineTo(cos(ca) * (cDist * 0.5) + j, sin(ca) * (cDist * 0.5))
      vg.lineTo(cos(ca) * cDist, sin(ca) * cDist)
      vg.stroke()
    end

    local contractR = coreR + (coreR * 0.6) * (1 - progress)
    vg.setStrokeColor(progress > 0.80 and "#ffffff" or "#f39c12")
    vg.setLineWidth(progress > 0.80 and 3.5 or 2.2)
    vg.strokeCircle(0, 0, contractR, 40)
  end

  -- 3. PROPAGATING_SURGE (Safe green inner disk + outer danger annulus + 12 basalt spikes)
  if st == "PROPAGATING_SURGE" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 32 or (e.isEnraged and 41 or 49))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))

    vg.setFillGradient(setRad(G_SURGE_SAFE, 0, 0, 10, 0, 0, 118))
    vg.fillCircle(0, 0, 118, 44)
    vg.setFillGradient(nil)

    vg.setStrokeColor("rgba(46, 204, 113, 0.85)")
    vg.setLineWidth(2.4)
    vg.setLineDash(DASH_SAFE)
    vg.strokeCircle(0, 0, 118, 44)
    vg.setLineDash(nil)

    drawAnnulus(0, 0, 140, 245, 230 / 255, 126 / 255, 34 / 255, 0.10 + progress * 0.30)

    vg.setStrokeColor(progress > 0.80 and "#ffffff" or "#ff4757")
    vg.setLineWidth(progress > 0.80 and 3.5 or 2.5)
    vg.strokeCircle(0, 0, 140 + (245 - 140) * progress, 56)

    local spikeCount = 12
    for sp = 0, spikeCount - 1 do
      local sa = (sp * TAU) / spikeCount + (fc * 0.01)
      local sx = cos(sa) * 190
      local sy = sin(sa) * 190
      local spikeH = 14 * progress
      vg.setFillColor("#2c3e50")
      vg.setStrokeColor("#e67e22")
      vg.setLineWidth(1.5)
      vg.beginPath()
      vg.moveTo(sx - 6, sy)
      vg.lineTo(sx, sy - spikeH)
      vg.lineTo(sx + 6, sy)
      vg.closePath()
      vg.fill()
      vg.stroke()
    end
  end

  -- 4. WINDUP_WHIRL
  if st == "WINDUP_WHIRL" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local whirlR = 110

    vg.setStrokeColor(progress > 0.80 and "#ffffff" or "#ff1744")
    vg.setLineWidth(progress > 0.80 and 3.5 or 2.2)
    vg.setLineDash(DASH_WHIRL)
    vg.strokeCircle(0, 0, whirlR, 40)
    vg.setLineDash(nil)

    vg.setFillColor(1, 23 / 255, 68 / 255, 0.12 + progress * 0.28)
    vg.fillCircle(0, 0, whirlR * progress, 40)

    local bladeRot = fc * 0.22
    vg.setStrokeColor("rgba(255, 118, 117, 0.7)")
    vg.setLineWidth(2.4)
    for b = 0, 3 do
      local bAng = bladeRot + (b * TAU / 4)
      local bx1 = cos(bAng) * (whirlR * 0.75)
      local by1 = sin(bAng) * (whirlR * 0.75)
      local bx2 = cos(bAng + 0.35) * whirlR
      local by2 = sin(bAng + 0.35) * whirlR
      vg.beginPath()
      vg.moveTo(bx1, by1)
      vg.quadraticCurveTo(bx1 * 1.1, by1 * 1.1, bx2, by2)
      vg.stroke()
    end
  end

  -- 5. WINDUP_SALVO (twin gauntlet guide beams + target reticle)
  if st == "WINDUP_SALVO" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local aim = e.aimAngle or 0
    local beamLength = 650

    for sIdx = -1, 1, 2 do
      local startX = sIdx * 52
      local startY = 6
      local endX = startX + cos(aim) * (beamLength * progress)
      local endY = startY + sin(aim) * (beamLength * progress)

      vg.setStrokeGradient(setLin(G_SALVO_BEAM, startX, startY, endX, endY))
      vg.setLineWidth(2.0 + sin(fc * 0.3) * 0.5)
      vg.setLineDash(DASH_SALVO)
      vg.beginPath()
      vg.moveTo(startX, startY)
      vg.lineTo(endX, endY)
      vg.stroke()
      vg.setLineDash(nil)
      vg.setStrokeGradient(nil)

      vg.setFillColor(progress > 0.80 and "#ffffff" or "#ff4757")
      vg.fillCircle(startX, startY, 4 + progress * 3, 14)
    end

    local targetDist = min(400, beamLength * progress)
    local tarX = cos(aim) * targetDist
    local tarY = sin(aim) * targetDist
    vg.setStrokeColor(progress > 0.85 and "#ffffff" or "rgba(255, 71, 87, 0.85)")
    vg.setLineWidth(2.0)
    vg.strokeCircle(tarX, tarY, max(2, 16 * (1 - progress * 0.25)), 24)
  end

  -- 6. WINDUP_CROSS_FISSURE (21 collision nodes in X formation)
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
      local x1, y1 = ca * -crossSpan, sa * -crossSpan
      local x2, y2 = ca * crossSpan, sa * crossSpan

      vg.setStrokeColor(230 / 255, 126 / 255, 34 / 255, 0.15 + progress * 0.35)
      vg.setLineWidth(2.0)
      vg.beginPath()
      vg.moveTo(x1, y1)
      vg.lineTo(x2, y2)
      vg.stroke()

      vg.setStrokeColor(progress > 0.85 and "#ffffff" or "#ff4757")
      vg.setLineWidth(2.4)
      vg.setLineDash(DASH_CROSS)
      vg.beginPath()
      vg.moveTo(x1, y1)
      vg.lineTo(x2, y2)
      vg.stroke()
      vg.setLineDash(nil)

      for step = -CROSS_NODES_PER_ARM, CROSS_NODES_PER_ARM do
        if not (lineIdx == 1 and step == 0) then
          local nx = ca * step * CROSS_NODE_SPACING
          local ny = sa * step * CROSS_NODE_SPACING
          vg.setFillColor(230 / 255, 126 / 255, 34 / 255, 0.15 + progress * 0.35)
          vg.fillCircle(nx, ny, CROSS_NODE_RADIUS, 32)
          vg.setStrokeColor(progress > 0.85 and "#ffffff" or "#ff4757")
          vg.setLineWidth(2.4)
          vg.strokeCircle(nx, ny, CROSS_NODE_RADIUS, 32)
        end
      end
    end

    if progress > 0.01 then
      vg.setFillColor(progress > 0.85 and "#ffffff" or "#f39c12")
      vg.fillCircle(0, 0, max(1, 8 * progress), 16)
    end
    vg.pop()
  end
end

-- ============================================================================
-- 4. Tectonic Charge Lane (charge.js:61-89)
-- ============================================================================
local function drawTectonicCharge(e, fc)
  local st = e.actionState
  local c = e.charge
  if not c or (st ~= "WINDUP_CHARGE" and st ~= "CHARGING") then return end
  local winding = (st == "WINDUP_CHARGE")
  local sx = c.startX or c.sx or e.x or 0
  local sy = c.startY or c.sy or e.y or 0
  local ex = c.endX or c.ex or sx
  local ey = c.endY or c.ey or sy
  local dx, dy = ex - sx, ey - sy
  local length = sqrt(dx * dx + dy * dy)
  if length < 1 then return end
  local ang = e.aimAngle or c.angle or math.atan2(dy, dx)

  vg.push()
  vg.translate(sx - (e.x or 0), sy - (e.y or 0))
  vg.rotate(ang)
  vg.setLineCap("round")

  vg.setStrokeColor(winding and "rgba(255, 100, 35, 0.19)" or "rgba(255, 160, 40, 0.12)")
  vg.setLineWidth(CHARGE_RADIUS * 2)
  vg.beginPath()
  vg.moveTo(0, 0)
  vg.lineTo(length, 0)
  vg.stroke()

  vg.setStrokeColor(winding and "#ffb74d" or "#ffe0a0")
  vg.setLineWidth(2.0)
  vg.setLineDash(winding and DASH_CHARGE or nil)
  for side = -1, 1, 2 do
    vg.beginPath()
    vg.moveTo(0, side * CHARGE_RADIUS)
    vg.lineTo(length, side * CHARGE_RADIUS)
    vg.stroke()
  end
  vg.setLineDash(nil)

  local offset = (fc * 2) % 65
  local x = 30 + offset
  while x < length - 15 do
    vg.beginPath()
    vg.moveTo(x - 12, -12)
    vg.lineTo(x, 0)
    vg.lineTo(x - 12, 12)
    vg.stroke()
    x = x + 65
  end

  vg.strokeCircle(length, 0, CHARGE_RADIUS, 32)
  vg.setLineCap("butt")
  vg.pop()
end

-- ============================================================================
-- 5. Litocisto Orbitals (render.js:1850-1936)
-- ============================================================================
local function drawLitocistos(e, bob, _fc, isEnraged, isP3)
  local orbitals = e.orbitals
  if not orbitals or #orbitals == 0 then return end
  local coreY = -4 + bob
  local orbGrad = isP3 and G_ORB_P3 or (isEnraged and G_ORB_P2 or G_ORB_P1)
  local shellCol = isP3 and "#30050a" or (isEnraged and "#240a0e" or "#1e272e")
  local trimCol = isP3 and "#ff1744" or (isEnraged and "#ff4757" or "#e67e22")
  local crackCol = isP3 and "#ffffff" or "#f1c40f"
  local tetherCol = isP3 and "rgba(255, 23, 68, 0.45)"
    or (isEnraged and "rgba(255, 71, 87, 0.40)" or "rgba(230, 126, 34, 0.35)")

  for i = 1, #orbitals do
    local o = orbitals[i]
    if o and o.active and (o.hp or 0) > 0 then
      local ang = o.angle or o.orbitAngle or 0
      local dist = o.dist or ORBITAL_DIST_DEFAULT
      local orad = o.radius or 17
      local ox = cos(ang) * dist
      local oy = sin(ang) * dist + bob

      -- 1. Dashed plasma tether to core
      vg.setStrokeColor(tetherCol)
      vg.setLineWidth(1.6)
      vg.setLineDash(DASH_TETHER)
      vg.beginPath()
      vg.moveTo(0, coreY)
      vg.lineTo(ox, oy)
      vg.stroke()
      vg.setLineDash(nil)

      -- 2. Comet tail embers
      for t = 1, 3 do
        local tailAng = ang - (t * 0.12)
        local tx = cos(tailAng) * dist
        local ty = sin(tailAng) * dist + bob
        local tAlpha = (1 - t / 3.5) * 0.55
        if isP3 then
          vg.setFillColor(1, 23 / 255, 68 / 255, tAlpha)
        else
          vg.setFillColor(243 / 255, 156 / 255, 18 / 255, tAlpha)
        end
        vg.fillCircle(tx, ty, max(1, orad * (1 - t * 0.25)), 14)
      end

      -- 3. Volcanic geode orb
      vg.push()
      vg.translate(ox, oy)
      if (o.hitFlash or 0) > 0 then
        vg.setFillColor("#ffffff")
        vg.fillCircle(0, 0, orad + 2, 20)
      else
        vg.setFillColor(shellCol)
        vg.fillCircle(0, 0, orad, 20)
        vg.setStrokeColor(trimCol)
        vg.setLineWidth(2.0)
        vg.strokeCircle(0, 0, orad, 20)

        local coreR = orad * 0.68
        vg.setFillGradient(setRad(orbGrad, 0, 0, 1, 0, 0, coreR))
        vg.fillCircle(0, 0, coreR, 18)
        vg.setFillGradient(nil)

        vg.setStrokeColor(crackCol)
        vg.setLineWidth(1.0)
        vg.beginPath()
        vg.moveTo(-orad * 0.4, -orad * 0.3)
        vg.lineTo(0, 0)
        vg.lineTo(orad * 0.3, orad * 0.4)
        vg.moveTo(0, 0)
        vg.lineTo(orad * 0.4, -orad * 0.2)
        vg.stroke()

        local hpPct = clamp01((o.hp or 0) / max(1, o.maxHp or 1))
        if hpPct > 0.005 then
          vg.setStrokeColor("#2ecc71")
          vg.setLineWidth(2.4)
          vg.beginPath()
          vg.arc(0, 0, orad + 4, -PI * 0.5, -PI * 0.5 + TAU * hpPct, false, 28)
          vg.stroke()
        end
      end
      vg.pop()
    end
  end
end

-- ============================================================================
-- 6. Floating Tectonic Plates (render.js:1176-1319)
-- ============================================================================
local function drawFloatingPlates(e, bob, fc, isVuln, isEnraged, isP3, isWindup, extraDist)
  local plates = e.floatingPlates or DEFAULT_PLATES
  local st = e.actionState
  local plateColDark  = isVuln and "#121619" or (isP3 and "#30050a" or (isEnraged and "#240a0e" or "#161d22"))
  local plateColMid   = isVuln and "#1e252a" or (isP3 and "#4d0b13" or (isEnraged and "#391117" or "#26303a"))
  local plateColLight = isVuln and "#303a42" or (isP3 and "#781520" or (isEnraged and "#541c23" or "#3d4c5c"))
  local trimCol       = isVuln and "#4b5760" or (isP3 and "#ff1744" or (isEnraged and "#ff4757" or "#e67e22"))
  local glowCol       = isP3 and "#ff7675" or (isEnraged and "#ff9f43" or "#f1c40f")
  local addDist = extraDist or 0

  for i = 1, #plates do
    local p = plates[i]
    local i0 = i - 1
    local px, py, rot = 0, 0, 0

    if st == "WINDUP_SLAM" then
      local lift = sin(fc * 0.3) * 4
      local spread = (i0 - 1.5) * 24
      px = spread
      py = -84 + bob + lift + abs(spread) * 0.25
      rot = spread / 42
    elseif st == "WINDUP_EPICENTER" then
      local pAng = p.angleOffset + fc * 0.02
      px = cos(pAng) * 74
      py = 34 + bob + sin(pAng) * 20
      rot = pAng
    elseif st == "WINDUP_WHIRL" then
      local spinAng = p.angleOffset + fc * 0.25
      px = cos(spinAng) * 98
      py = sin(spinAng) * 58 + bob
      rot = spinAng + PI * 0.5
    elseif st == "WINDUP_SALVO" then
      local spread = (i0 - 1.5) * 28
      px = spread
      py = -30 + bob
      rot = spread / 50
    elseif st == "WINDUP_CROSS_FISSURE" then
      local pAng = p.angleOffset + fc * 0.04
      px = cos(pAng) * 92
      py = (sin(pAng) * 44) + bob
      rot = pAng + PI * 0.5
    elseif st == "CHANNELING_SIPHON" then
      local fastAng = p.angleOffset - fc * 0.14
      px = cos(fastAng) * 68
      py = sin(fastAng) * 38 + bob
      rot = fastAng + PI * 0.5
    elseif isVuln then
      local fallOffset = (i0 - 1.5) * 36
      px = fallOffset
      py = 48 + bob + ((i0 % 2 == 0) and 8 or -4)
      rot = (i0 - 1.5) * 0.35
    else
      local rate = isP3 and 0.032 or (isEnraged and 0.024 or 0.016)
      local pAng = p.angleOffset + fc * rate
      local wobble = sin(fc * 0.08 + (p.wobblePhase or 0)) * 4.5
      local currentDist = (p.baseDist or 84) + addDist + wobble
      px = cos(pAng) * currentDist
      py = (sin(pAng) * (currentDist * 0.45)) + bob
      rot = pAng + PI * 0.5
    end

    if (not isVuln) and (isEnraged or isP3 or isWindup) then
      vg.setStrokeColor(isP3 and "rgba(255, 23, 68, 0.45)" or "rgba(243, 156, 18, 0.35)")
      vg.setLineWidth(1.3)
      local midJitter = sin(fc * 0.35 + i0 * 2) * 8
      vg.beginPath()
      vg.moveTo(0, bob)
      vg.quadraticCurveTo(px * 0.45 + midJitter, py * 0.45 - 6, px, py)
      vg.stroke()
    end

    local sz = p.size or 25
    vg.push()
    vg.translate(px, py)
    vg.rotate(rot)

    -- Left shaded facet
    vg.setFillColor(plateColDark)
    vg.beginPath()
    vg.moveTo(0, -sz * 0.65)
    vg.lineTo(-sz * 0.55, -sz * 0.2)
    vg.lineTo(-sz * 0.45, sz * 0.45)
    vg.lineTo(0, sz * 0.65)
    vg.closePath()
    vg.fill()

    -- Right lit facet
    vg.setFillColor(plateColLight)
    vg.beginPath()
    vg.moveTo(0, -sz * 0.65)
    vg.lineTo(sz * 0.55, -sz * 0.2)
    vg.lineTo(sz * 0.45, sz * 0.45)
    vg.lineTo(0, sz * 0.65)
    vg.closePath()
    vg.fill()

    -- Central ridge facet
    vg.setFillColor(plateColMid)
    vg.beginPath()
    vg.moveTo(0, -sz * 0.65)
    vg.lineTo(-sz * 0.25, -sz * 0.15)
    vg.lineTo(0, sz * 0.45)
    vg.lineTo(sz * 0.25, -sz * 0.15)
    vg.closePath()
    vg.fill()

    -- Chiseled perimeter
    vg.setStrokeColor(trimCol)
    vg.setLineWidth(1.8)
    vg.beginPath()
    vg.moveTo(0, -sz * 0.65)
    vg.lineTo(-sz * 0.55, -sz * 0.2)
    vg.lineTo(-sz * 0.45, sz * 0.45)
    vg.lineTo(0, sz * 0.65)
    vg.lineTo(sz * 0.45, sz * 0.45)
    vg.lineTo(sz * 0.55, -sz * 0.2)
    vg.closePath()
    vg.stroke()

    -- Engraved shield rune
    if not isVuln then
      vg.setStrokeColor(glowCol)
      vg.setLineWidth(1.2)
      vg.beginPath()
      vg.moveTo(-sz * 0.2, -sz * 0.1)
      vg.lineTo(0, -sz * 0.3)
      vg.lineTo(sz * 0.2, -sz * 0.1)
      vg.moveTo(0, -sz * 0.3)
      vg.lineTo(0, sz * 0.3)
      vg.stroke()
    end

    vg.pop()
  end
end

-- ============================================================================
-- 7. Dendritic Magma Veins (render.js:1330-1411)
-- ============================================================================
local function traceVeinPaths(bob, isEnraged, isP3)
  vg.beginPath()
  -- Left upper clavicle & flank
  vg.moveTo(-8, -48 + bob)
  vg.lineTo(-22, -34 + bob)
  vg.lineTo(-34, -16 + bob)
  vg.lineTo(-22, 4 + bob)
  vg.lineTo(-14, 26 + bob)
  vg.moveTo(-22, -34 + bob)
  vg.lineTo(-12, -20 + bob)

  -- Right upper clavicle & flank
  vg.moveTo(8, -48 + bob)
  vg.lineTo(22, -34 + bob)
  vg.lineTo(34, -16 + bob)
  vg.lineTo(22, 4 + bob)
  vg.lineTo(14, 26 + bob)
  vg.moveTo(22, -34 + bob)
  vg.lineTo(12, -20 + bob)

  -- Descending abdominal fissures
  vg.moveTo(-10, 30 + bob)
  vg.lineTo(0, 42 + bob)
  vg.lineTo(10, 30 + bob)
  vg.moveTo(0, 14 + bob)
  vg.lineTo(0, 34 + bob)

  -- Extra enraged / P3 micro-branches
  if isEnraged or isP3 then
    vg.moveTo(-34, -16 + bob)
    vg.lineTo(-44, -10 + bob)
    vg.moveTo(34, -16 + bob)
    vg.lineTo(44, -10 + bob)
    vg.moveTo(-6, -56 + bob)
    vg.lineTo(0, -48 + bob)
    vg.lineTo(6, -56 + bob)
  end
end

local function drawMagmaVeins(bob, fc, isVuln, isEnraged, isP3)
  if isVuln then
    vg.setStrokeColor("#273c75")
    vg.setLineWidth(1.4)
    vg.beginPath()
    vg.moveTo(-10, -36 + bob)
    vg.lineTo(-24, -12 + bob)
    vg.lineTo(-12, 18 + bob)
    vg.moveTo(10, -36 + bob)
    vg.lineTo(24, -12 + bob)
    vg.lineTo(12, 18 + bob)
    vg.stroke()
    return
  end

  local pulse = sin(fc * (isP3 and 0.24 or (isEnraged and 0.18 or 0.09)))
  local veinColPrimary = isP3 and "#ff1744" or (isEnraged and "#e74c3c" or "#d35400")
  local veinColGlow    = isP3 and "#ff9f43" or (isEnraged and "#f1c40f" or "#f39c12")
  local veinColCore    = isP3 and "#ffffff" or (isEnraged and "#ffeaa7" or "#fffbc7")

  -- Pass 1: Broad heat halo
  vg.setStrokeColor(veinColPrimary)
  vg.setLineWidth(3.6 + pulse * 1.2)
  traceVeinPaths(bob, isEnraged, isP3)
  vg.stroke()

  -- Pass 2: Incandescent mid glow
  vg.setStrokeColor(veinColGlow)
  vg.setLineWidth(2.0 + pulse * 0.6)
  traceVeinPaths(bob, isEnraged, isP3)
  vg.stroke()

  -- Pass 3: White-gold superheated core
  vg.setStrokeColor(veinColCore)
  vg.setLineWidth(1.1)
  traceVeinPaths(bob, isEnraged, isP3)
  vg.stroke()
end

-- ============================================================================
-- 8. Megalith Body 2.5D + Stalactites + Caldera Plume (render.js:1424-1705)
-- ============================================================================
local function drawMegalithBody(_e, bob, fc, isVuln, isEnraged, isP3)
  local basaltShadow = isVuln and "#0d1215" or (isP3 and "#1a0306" or (isEnraged and "#1b0508" or "#12171c"))
  local basaltMid    = isVuln and "#1a2126" or (isP3 and "#2e070c" or (isEnraged and "#2c080d" or "#202932"))
  local basaltLight  = isVuln and "#28333b" or (isP3 and "#4a0d14" or (isEnraged and "#420f15" or "#303d4a"))
  local edgeTrim     = isVuln and "#4b5760" or (isP3 and "#ff3838" or (isEnraged and "#ff4757" or "#718093"))
  local lavaGlow     = isVuln and "#273c75" or (isP3 and "#ff1744" or (isEnraged and "#e74c3c" or "#d35400"))

  local topY   = -68 + bob
  local waistY = -6 + bob
  local botY   = 50 + bob

  -- TIER 1: Levitating sub-rocks
  for i = 1, #SUB_ROCKS do
    local sr = SUB_ROCKS[i]
    local sBob = sin(fc * 0.08 + sr.wob) * 3
    local ry = botY + sr.yOff + sBob
    vg.setFillColor(basaltShadow)
    vg.fillCircle(sr.x, ry, sr.r, 12)
    vg.setStrokeColor(edgeTrim)
    vg.setLineWidth(1.2)
    vg.strokeCircle(sr.x, ry, sr.r, 12)
    if not isVuln then
      vg.setFillColor(lavaGlow)
      vg.fillCircle(sr.x, ry, sr.r * 0.45, 10)
    end
  end

  -- TIER 1: 6 Hanging stalactites & lava drips
  for i = 1, #STALACTITES do
    local st = STALACTITES[i]
    local stTipY = botY + 12 + st.len
    vg.setFillColor(basaltShadow)
    vg.beginPath()
    vg.moveTo(st.x - st.w, botY + 10)
    vg.lineTo(st.x + st.w, botY + 10)
    vg.lineTo(st.x, stTipY)
    vg.closePath()
    vg.fill()

    vg.setStrokeColor(edgeTrim)
    vg.setLineWidth(1.2)
    vg.stroke()

    if not isVuln then
      local dropPulse = (sin(fc * 0.12 + st.x) + 1) * 0.5
      vg.setFillColor(dropPulse > 0.65 and "#ffffff" or lavaGlow)
      vg.fillCircle(st.x, stTipY + 1, 1.8 + dropPulse * 0.8, 10)
    end
  end

  -- TIER 1: Stepped hexagonal lower plinth
  vg.setFillColor(basaltShadow)
  vg.beginPath()
  vg.moveTo(-34, botY)
  vg.lineTo(-46, botY + 12)
  vg.lineTo(0, botY + 22)
  vg.lineTo(0, botY + 8)
  vg.closePath()
  vg.fill()

  vg.setFillColor(basaltMid)
  vg.beginPath()
  vg.moveTo(34, botY)
  vg.lineTo(46, botY + 12)
  vg.lineTo(0, botY + 22)
  vg.lineTo(0, botY + 8)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(edgeTrim)
  vg.setLineWidth(2.0)
  vg.beginPath()
  vg.moveTo(-46, botY + 12)
  vg.lineTo(0, botY + 22)
  vg.lineTo(46, botY + 12)
  vg.stroke()

  -- TIER 2: Exposed subterranean lava seam
  if not isVuln then
    vg.setFillColor(lavaGlow)
    vg.fillEllipse(0, waistY, 46, 22, 0, 28)
  end

  -- Lower abdomen plates
  vg.setFillColor(basaltShadow)
  vg.beginPath()
  vg.moveTo(0, waistY)
  vg.lineTo(-38, waistY + 16)
  vg.lineTo(-24, botY)
  vg.lineTo(0, botY + 6)
  vg.closePath()
  vg.fill()

  vg.setFillColor(basaltLight)
  vg.beginPath()
  vg.moveTo(0, waistY)
  vg.lineTo(38, waistY + 16)
  vg.lineTo(24, botY)
  vg.lineTo(0, botY + 6)
  vg.closePath()
  vg.fill()

  -- Upper faceted breastplate
  vg.setFillColor(basaltShadow)
  vg.beginPath()
  vg.moveTo(0, topY + 4)
  vg.lineTo(-50, waistY - 4)
  vg.lineTo(-26, botY)
  vg.lineTo(0, botY + 6)
  vg.lineTo(0, waistY)
  vg.closePath()
  vg.fill()

  vg.setFillColor(basaltLight)
  vg.beginPath()
  vg.moveTo(0, topY + 4)
  vg.lineTo(50, waistY - 4)
  vg.lineTo(26, botY)
  vg.lineTo(0, botY + 6)
  vg.lineTo(0, waistY)
  vg.closePath()
  vg.fill()

  vg.setFillColor(basaltMid)
  vg.beginPath()
  vg.moveTo(0, topY + 4)
  vg.lineTo(-22, waistY + 4)
  vg.lineTo(0, botY + 6)
  vg.lineTo(22, waistY + 4)
  vg.closePath()
  vg.fill()

  -- Beveled outer perimeter & keel ribs
  vg.setStrokeColor(edgeTrim)
  vg.setLineWidth(2.4)
  vg.beginPath()
  vg.moveTo(0, topY + 4)
  vg.lineTo(-50, waistY - 4)
  vg.lineTo(-26, botY)
  vg.lineTo(0, botY + 6)
  vg.lineTo(26, botY)
  vg.lineTo(50, waistY - 4)
  vg.closePath()
  vg.stroke()

  vg.beginPath()
  vg.moveTo(0, topY + 4)
  vg.lineTo(0, botY + 6)
  vg.moveTo(0, topY + 4)
  vg.lineTo(-22, waistY + 4)
  vg.lineTo(0, botY + 6)
  vg.moveTo(0, topY + 4)
  vg.lineTo(22, waistY + 4)
  vg.lineTo(0, botY + 6)
  vg.stroke()

  -- TIER 3: Curved obsidian horns
  for side = -1, 1, 2 do
    local tipX, tipY = side * 36, topY - 30
    vg.setFillColor(side == -1 and basaltShadow or basaltLight)
    vg.beginPath()
    vg.moveTo(side * 12, topY)
    vg.lineTo(side * 22, topY)
    vg.quadraticCurveTo(side * 32, topY - 14, tipX, tipY)
    vg.quadraticCurveTo(side * 22, topY - 8, side * 12, topY)
    vg.closePath()
    vg.fill()

    vg.setStrokeColor(edgeTrim)
    vg.setLineWidth(1.8)
    vg.stroke()

    if not isVuln then
      vg.setFillColor((isP3 or isEnraged) and "#ffffff" or lavaGlow)
      vg.fillCircle(tipX, tipY, 2.4, 10)
    end
  end

  -- Volcanic caldera outer rim
  vg.setFillColor(basaltShadow)
  vg.fillEllipse(0, topY - 2, 26, 12, 0, 28)
  vg.setStrokeColor(edgeTrim)
  vg.setLineWidth(2.2)
  vg.strokeEllipse(0, topY - 2, 26, 12, 0, 28)

  -- Boiling magma lake inside caldera
  if not isVuln then
    local cGrad = isP3 and G_CALDERA_P3 or (isEnraged and G_CALDERA_P2 or G_CALDERA_P1)
    vg.setFillGradient(setRad(cGrad, 0, topY - 2, 2, 0, topY - 2, 22))
    vg.fillEllipse(0, topY - 2, 22, 9, 0, 24)
    vg.setFillGradient(nil)

    local bProg = (fc * 0.08) % 1
    local bX = sin(fc * 0.15) * 8
    local bY = topY - 2 + cos(fc * 0.15) * 3
    vg.setFillColor("#ffffff")
    vg.fillCircle(bX, bY, max(1, 3.5 * (1 - bProg)), 10)
  end

  -- Volcanic plume: rising smoke & embers
  if not isVuln then
    for s = 0, 4 do
      local sProg = (fc * 0.035 + s * 0.2) % 1
      local sX = sin(fc * 0.08 + s * 2) * (14 + s * 4)
      local sY = topY - 6 - sProg * 48
      local sR = 5 + sProg * 14
      vg.setFillColor(24 / 255, 14 / 255, 10 / 255, max(0, (1 - sProg) * 0.45))
      vg.fillCircle(sX, sY, sR, 14)
    end

    vg.setFillColor(isP3 and "#ff7675" or "#f39c12")
    for c = 0, 5 do
      local cProg = (fc * 0.06 + c * 0.16) % 1
      local cx = sin(fc * 0.12 + c * 1.5) * 18
      local cy = topY - 12 - cProg * 50
      local cR = max(0.6, 2.4 * (1 - cProg))
      vg.fillCircle(cx, cy, cR, 8)
    end
  end

  drawMagmaVeins(bob, fc, isVuln, isEnraged, isP3)
end

-- ============================================================================
-- 9. Tectonic Abyssal Eye Core (render.js:1720-1839)
-- ============================================================================
local function drawAbyssalCore(_e, bob, fc, isVuln, isEnraged, isP3, isChanneling, isWindup)
  local coreY = -6 + bob
  local coreBaseRadius = isVuln and 11 or (isChanneling and 28 or 19)
  if isWindup then coreBaseRadius = coreBaseRadius + 5 end

  local pulse = isVuln and 0 or sin(fc * (isP3 and 0.28 or (isEnraged and 0.20 or 0.12))) * 2.8
  local currentR = max(8, coreBaseRadius + pulse)

  -- 1. Sculpted rock socket with 8 interlocking teeth
  vg.setFillColor("#0f1417")
  vg.fillCircle(0, coreY, currentR + 9, 28)
  vg.setStrokeColor(isVuln and "#242b30" or (isChanneling and "#e67e22" or (isP3 and "#ff1744" or (isEnraged and "#ff4757" or "#f39c12"))))
  vg.setLineWidth(2.8)
  vg.strokeCircle(0, coreY, currentR + 9, 28)

  local toothCount = 8
  for t = 0, toothCount - 1 do
    local ta = (t * TAU) / toothCount
    local tox = cos(ta) * (currentR + 9)
    local toy = coreY + sin(ta) * (currentR + 9)
    local tix = cos(ta) * (currentR + 2)
    local tiy = coreY + sin(ta) * (currentR + 2)

    vg.setFillColor("#202932")
    vg.fillCircle(tox, toy, 2.2, 10)

    vg.setStrokeColor(isVuln and "#4b5760" or "#e67e22")
    vg.setLineWidth(1.2)
    vg.beginPath()
    vg.moveTo(tox, toy)
    vg.lineTo(tix, tiy)
    vg.stroke()
  end

  -- 2. Rotating concentric geological runes
  if not isVuln then
    local runeRadius = currentR + 5
    local rotSpeed = fc * 0.02
    vg.setFillColor(isP3 and "#ff7675" or "#f1c40f")
    for rn = 0, 5 do
      local rAng = -rotSpeed + (rn * TAU) / 6
      local rx = cos(rAng) * runeRadius
      local ry = coreY + sin(rAng) * runeRadius
      vg.fillRect(rx - 1.2, ry - 1.2, 2.4, 2.4)
    end
  end

  -- 3. Coronal plasma flares (quadratic Bézier arcs)
  if not isVuln then
    vg.setStrokeColor(isP3 and "rgba(255, 23, 68, 0.65)" or "rgba(243, 156, 18, 0.55)")
    vg.setLineWidth(1.8)
    for f = 0, 5 do
      local baseAng = (f * TAU) / 6 + fc * 0.025
      local flareLen = currentR + 10 + sin(fc * 0.18 + f * 2) * 5
      local x1 = cos(baseAng - 0.25) * currentR
      local y1 = coreY + sin(baseAng - 0.25) * currentR
      local x2 = cos(baseAng + 0.25) * currentR
      local y2 = coreY + sin(baseAng + 0.25) * currentR
      local cx = cos(baseAng) * flareLen
      local cy = coreY + sin(baseAng) * flareLen

      vg.beginPath()
      vg.moveTo(x1, y1)
      vg.quadraticCurveTo(cx, cy, x2, y2)
      vg.stroke()
    end
  end

  -- 4. Incandescent magma iris disk
  local coreGrad = isVuln and G_CORE_VULN or (isP3 and G_CORE_P3 or ((isEnraged or isChanneling) and G_CORE_P2 or G_CORE_P1))
  vg.setFillGradient(setRad(coreGrad, 0, coreY, 2, 0, coreY, currentR))
  vg.fillCircle(0, coreY, currentR, 28)
  vg.setFillGradient(nil)

  -- 5. Vertical obsidian slit pupil + glassy specular glint
  if not isVuln then
    local slitW = isWindup and 1.5 or (isChanneling and 4.5 or 2.6)
    local slitH = currentR * 0.76
    vg.setFillColor("#140205")
    vg.fillEllipse(0, coreY, slitW, slitH, 0, 20)

    vg.setFillColor("#ffffff")
    vg.fillCircle(slitW + 1.2, coreY - slitH * 0.32, 2.0, 10)
  end
end

-- ============================================================================
-- 10. Floating Articulated Gauntlets (render.js:498-731)
-- ============================================================================
local function drawFloatingGauntlets(e, bob, fc, isVuln, isEnraged, isP3, isWindup, overrideGauntlets)
  local gauntlets = overrideGauntlets or e.gauntlets or DEFAULT_GAUNTLETS

  local basaltDark  = isVuln and "#121619" or (isP3 and "#30050a" or (isEnraged and "#240a0e" or "#161d22"))
  local basaltMid   = isVuln and "#1e252a" or (isP3 and "#4d0b13" or (isEnraged and "#391117" or "#26303a"))
  local basaltLight = isVuln and "#303a42" or (isP3 and "#781520" or (isEnraged and "#541c23" or "#3d4c5c"))
  local trimCol     = isVuln and "#4b5760" or (isP3 and "#ff1744" or (isEnraged and "#ff4757" or "#e67e22"))
  local glowCol     = isP3 and "#ff7675" or (isEnraged and "#ff9f43" or "#f1c40f")
  local coreGlow    = isP3 and "#ffffff" or (isEnraged and "#ffeaa7" or "#fff9d2")

  for sIdx = 1, 2 do
    local isLeft = (sIdx == 1)
    local g = isLeft and gauntlets.left or gauntlets.right
    if g then
      local sign = isLeft and -1 or 1
      local liftY = g.lift or 0
      local grip = clamp01((g.grip ~= nil) and g.grip or (isWindup and 0.9 or 0.15))

      vg.push()
      vg.translate(g.x or (sign * 62), (g.y or -8) + bob - liftY)
      vg.rotate(g.rot or 0)

      -- 1. 3D orbiting wrist pebbles
      if not isVuln then
        local phaseOff = isLeft and 0 or PI
        for p = 0, 4 do
          local pAng = fc * 0.05 + (p * TAU / 5) + phaseOff
          local px = cos(pAng) * 20 * sign
          local py = -24 + sin(pAng) * 9
          local pZ = sin(pAng)
          local pR = max(1.5, 2.2 + pZ * 1.0)

          vg.setFillColor(pZ > 0 and basaltLight or basaltDark)
          vg.fillCircle(px, py, pR, 10)
          vg.setStrokeColor(pZ > 0 and trimCol or "rgba(0, 0, 0, 0.5)")
          vg.setLineWidth(1.0)
          vg.strokeCircle(px, py, pR, 10)

          if pZ > 0.4 and (isEnraged or isP3 or isWindup) then
            vg.setFillColor(glowCol)
            vg.fillCircle(px, py, pR * 0.45, 8)
          end
        end
      end

      -- 2. Sculpted layered basalt forearm
      vg.setFillColor(basaltDark)
      vg.beginPath()
      vg.moveTo(0, -32)
      vg.lineTo(sign * -20, -22)
      vg.lineTo(sign * -18, 8)
      vg.lineTo(0, 14)
      vg.closePath()
      vg.fill()

      vg.setFillColor(basaltLight)
      vg.beginPath()
      vg.moveTo(0, -32)
      vg.lineTo(sign * 20, -22)
      vg.lineTo(sign * 18, 8)
      vg.lineTo(0, 14)
      vg.closePath()
      vg.fill()

      -- Protective elbow spike
      vg.setFillColor(basaltMid)
      vg.beginPath()
      vg.moveTo(sign * -6, -34)
      vg.lineTo(sign * -24, -26)
      vg.lineTo(sign * -12, -20)
      vg.closePath()
      vg.fill()
      vg.setStrokeColor(trimCol)
      vg.setLineWidth(1.2)
      vg.stroke()

      -- Central chamfer keel
      vg.setFillColor(basaltMid)
      vg.beginPath()
      vg.moveTo(0, -32)
      vg.lineTo(sign * -9, -12)
      vg.lineTo(0, 14)
      vg.lineTo(sign * 9, -12)
      vg.closePath()
      vg.fill()

      -- Chiseled outer contour + vertical groove
      vg.setStrokeColor(trimCol)
      vg.setLineWidth(2.0)
      vg.beginPath()
      vg.moveTo(0, -32)
      vg.lineTo(sign * -20, -22)
      vg.lineTo(sign * -18, 8)
      vg.lineTo(0, 14)
      vg.lineTo(sign * 18, 8)
      vg.lineTo(sign * 20, -22)
      vg.closePath()
      vg.stroke()

      vg.beginPath()
      vg.moveTo(0, -32)
      vg.lineTo(0, 14)
      vg.stroke()

      -- Forearm thermal vein
      if not isVuln then
        local armPulse = sin(fc * 0.15 + (isLeft and 0 or 2)) * 0.6
        vg.setStrokeColor(glowCol)
        vg.setLineWidth(1.8 + armPulse * 0.5)
        vg.beginPath()
        vg.moveTo(0, -24)
        vg.lineTo(sign * 6, -14)
        vg.lineTo(sign * 2, 4)
        vg.stroke()

        vg.setStrokeColor(coreGlow)
        vg.setLineWidth(1.0)
        vg.stroke()
      end

      -- 3. Runic palm & knuckle fracture
      vg.setFillColor(basaltDark)
      vg.fillEllipse(0, 12, 13, 7, 0, 20)
      vg.setStrokeColor(trimCol)
      vg.setLineWidth(1.5)
      vg.strokeEllipse(0, 12, 13, 7, 0, 20)

      if not isVuln then
        vg.setStrokeColor(glowCol)
        vg.setLineWidth(1.4)
        vg.beginPath()
        vg.moveTo(-4 * sign, 9)
        vg.lineTo(0, 15)
        vg.lineTo(4 * sign, 9)
        vg.moveTo(0, 9)
        vg.lineTo(0, 15)
        vg.stroke()

        vg.setStrokeColor(grip > 0.6 and coreGlow or glowCol)
        vg.setLineWidth(grip > 0.6 and 3.0 or 1.8)
        vg.beginPath()
        vg.moveTo(sign * -13, 11)
        vg.lineTo(sign * -5, 14)
        vg.lineTo(sign * 4, 13)
        vg.lineTo(sign * 13, 11)
        vg.stroke()
      end

      -- 4. Four articulated 2-phalanx fingers (thumb, index, middle, ring)
      for fi = 1, #FINGER_DEFS do
        local f = FINGER_DEFS[fi]
        local fBaseX = sign * f.baseX
        local fBaseY = f.baseY
        local fBaseAng = sign * f.baseAng
        local splay = (1 - grip) * (fBaseAng * 0.8)
        local curlP1 = grip * 0.55
        local curlP2 = grip * 1.35

        local angP1 = fBaseAng + splay + curlP1
        local jx = fBaseX + sin(angP1) * f.p1Len
        local jy = fBaseY + cos(angP1) * f.p1Len

        local angP2 = angP1 + (sign * 0.15) + curlP2
        local distLen = f.p2Len * (1 - grip * 0.35)
        local tipX = jx + sin(angP2) * distLen
        local tipY = jy + cos(angP2) * distLen

        -- Proximal phalanx
        vg.setFillColor(basaltMid)
        vg.setStrokeColor(trimCol)
        vg.setLineWidth(1.2)
        vg.beginPath()
        vg.moveTo(fBaseX - f.thick * 0.5, fBaseY)
        vg.lineTo(fBaseX + f.thick * 0.5, fBaseY)
        vg.lineTo(jx + f.thick * 0.4, jy)
        vg.lineTo(jx - f.thick * 0.4, jy)
        vg.closePath()
        vg.fill()
        vg.stroke()

        if (not isVuln) and (isEnraged or isP3 or isWindup) then
          vg.setFillColor(glowCol)
          vg.fillCircle(jx, jy, 1.4, 8)
        end

        -- Distal obsidian claw
        vg.setFillColor(basaltDark)
        vg.setStrokeColor(trimCol)
        vg.setLineWidth(1.2)
        vg.beginPath()
        vg.moveTo(jx - f.thick * 0.35, jy)
        vg.lineTo(jx + f.thick * 0.35, jy)
        vg.lineTo(tipX, tipY)
        vg.closePath()
        vg.fill()
        vg.stroke()

        if (not isVuln) and (isEnraged or isP3 or isWindup or grip > 0.6) then
          vg.setFillColor((isP3 or grip > 0.8) and coreGlow or glowCol)
          vg.fillCircle(tipX, tipY, 1.8, 8)
        end
      end

      vg.pop()
    end
  end
end

-- ============================================================================
-- 11. 4-Act Spawn Intro Cinematic (render.js:189-485)
-- ============================================================================
local function drawMonolithSpawnIntro(e, fc)
  local introMax = e.introDuration or 300
  local progress = clamp01(1 - ((e.introTimer or 0) / max(1, introMax)))
  local R = e.radius or 48

  -- Base ground caldera (persists with cooling transition up to 0.85)
  if progress < 0.85 then
    local calderaMaxR = R * 2.2
    local heatAlpha = (progress < 0.55) and 1.0 or max(0, 1.0 - (progress - 0.55) / 0.30)
    local calderaR = calderaMaxR * ((progress < 0.25) and (0.6 + (progress / 0.25) * 0.4) or 1.0)

    vg.push()
    vg.translate(0, CALDERA_Y)
    vg.scale(1, 0.44)

    G_INTRO_CALDERA_DYN.colors[1][4] = 0.90 * heatAlpha
    G_INTRO_CALDERA_DYN.colors[2][4] = 0.85 * heatAlpha
    G_INTRO_CALDERA_DYN.colors[3][4] = 0.65 * heatAlpha
    G_INTRO_CALDERA_DYN.colors[4][4] = 0.45 * heatAlpha + 0.35
    G_INTRO_CALDERA_DYN.colors[5][4] = 0
    vg.setFillGradient(setRad(G_INTRO_CALDERA_DYN, 0, 0, 8, 0, 0, calderaR))
    vg.fillCircle(0, 0, calderaR, 40)
    vg.setFillGradient(nil)

    vg.setStrokeColor(243 / 255, 156 / 255, 18 / 255, 0.4 + heatAlpha * 0.5)
    vg.setLineWidth(2.4)
    for c = 0, 9 do
      local ca = (c * TAU) / 10
      local cDist = calderaR * 0.95
      vg.beginPath()
      vg.moveTo(cos(ca) * (calderaR * 0.5), sin(ca) * (calderaR * 0.5))
      vg.lineTo(cos(ca) * (cDist * 0.8) + ((c % 2 == 0) and 6 or -6), sin(ca) * (cDist * 0.8))
      vg.lineTo(cos(ca) * cDist, sin(ca) * cDist)
      vg.stroke()
    end

    if heatAlpha > 0.2 then
      for b = 0, 6 do
        local bProg = (fc * 0.05 + b / 7) % 1
        local bAng = b * 1.3 + fc * 0.02
        local bDist = (b * 16) % max(1, calderaR * 0.72)
        local bx = cos(bAng) * bDist
        local by = sin(bAng) * bDist
        local bR = max(1, 6 * (1 - bProg))
        vg.setFillColor(bProg > 0.65 and "#ffffff" or "#f39c12")
        vg.fillCircle(bx, by, bR, 12)
      end
    end

    vg.pop()
  end

  -- ACT 1: Preliminary seismic fissure & dense rising smoke
  if progress < 0.25 then
    local act1Prog = progress / 0.25
    for s = 0, 7 do
      local sProg = (fc * 0.025 + s / 8) % 1
      local sX = sin(s * 1.8 + fc * 0.04) * (20 + s * 5)
      local sY = CALDERA_Y - sProg * 130
      local sR = 8 + sProg * 26
      vg.setFillColor(35 / 255, 20 / 255, 14 / 255, max(0, (1 - sProg) * 0.5 * act1Prog))
      vg.fillCircle(sX, sY, sR, 16)
    end
    return
  end

  -- ACT 2: Clipped emergence out of caldera crater
  if progress < 0.55 then
    local act2Prog = (progress - 0.25) / 0.30
    local easeRise = sin(act2Prog * PI * 0.5)
    local riseY = (1 - easeRise) * 160

    -- Ejected basalt fragments
    for r = 0, 6 do
      local rProg = (fc * 0.045 + r / 7) % 1
      local rAng = r * 0.95 - 1.4
      local rDist = 30 + r * 14
      local rx = cos(rAng) * rDist
      local ry = CALDERA_Y - (sin(rProg * PI) * 95) + ((r % 2 == 0) and 8 or -8)
      local rr = max(1.5, 5.5 * (1 - rProg * 0.4))
      vg.setFillColor("#1e272e")
      vg.fillCircle(rx, ry, rr, 10)
      vg.setStrokeColor("#e67e22")
      vg.setLineWidth(1.4)
      vg.strokeCircle(rx, ry, rr, 10)
    end

    -- Real GPU stencil clip mask uniting upper rect + lower caldera ellipse
    vg.clip(function()
      vg.fillRect(-300, -380, 600, 380 + CALDERA_Y)
      vg.fillEllipse(0, CALDERA_Y, R * 1.85, (R * 1.85) * 0.42, 0, 32)
    end, function()
      vg.push()
      vg.translate(0, riseY)
      drawMegalithBody(e, 0, fc, false, false, false)
      drawAbyssalCore(e, 0, fc, false, false, false, false, false)
      drawFloatingGauntlets(e, 0, fc, false, false, false, false, GAUNTLETS_RISE)
      vg.pop()
    end)

    -- Front molten caldera lip overlapping emerging base
    vg.push()
    vg.translate(0, CALDERA_Y)
    vg.scale(1, 0.44)
    vg.setStrokeColor(1, 234 / 255, 167 / 255, 0.75 * (1 - act2Prog * 0.4))
    vg.setLineWidth(4.0)
    vg.beginPath()
    vg.arc(0, 0, R * 1.6, 0.15, PI - 0.15, false, 32)
    vg.stroke()
    vg.pop()
    return
  end

  -- ACT 3: Parabolic ejection of Litocistos & core ignition
  if progress < 0.80 then
    local act3Prog = (progress - 0.55) / 0.25
    local bob = sin(fc * 0.08) * 3.5

    drawShadow(e, bob, false)
    drawFloatingPlates(e, bob, fc, false, false, false, false, (1 - act3Prog) * 70)

    local orbitals = e.orbitals
    if orbitals then
      for k = 1, #orbitals do
        local o = orbitals[k]
        if o and o.active then
          local orbEase = clamp01(act3Prog * 1.25 - (k - 1) * 0.08)
          local curDist = (o.dist or ORBITAL_DIST_DEFAULT) * orbEase
          local curAngle = (o.angle or o.orbitAngle or 0) - (1 - orbEase) * PI * 1.2
          local arcHeight = sin(orbEase * PI) * 65
          local ox = cos(curAngle) * curDist
          local oy = sin(curAngle) * (curDist * 0.45) + bob - arcHeight
          local orad = o.radius or 17

          vg.push()
          vg.mulAlpha(1 - orbEase * 0.4)
          vg.setStrokeGradient(setLin(G_EJECT_TRAIL, 0, CALDERA_Y, ox, oy))
          vg.setLineWidth(3.5)
          vg.beginPath()
          vg.moveTo(0, CALDERA_Y)
          vg.quadraticCurveTo(ox * 0.5, oy - 25, ox, oy)
          vg.stroke()
          vg.setStrokeGradient(nil)
          vg.pop()

          vg.setFillColor("#1e272e")
          vg.fillCircle(ox, oy, orad, 18)
          vg.setStrokeColor("#f39c12")
          vg.setLineWidth(2.4)
          vg.strokeCircle(ox, oy, orad, 18)
          vg.setFillColor("#ff7675")
          vg.fillCircle(ox, oy, orad * 0.45, 14)
        end
      end
    end

    drawMegalithBody(e, bob, fc, false, false, false)
    drawAbyssalCore(e, bob, fc, false, false, false, true, false)

    local sway = sin(fc * 0.1) * 3
    GAUNTLETS_READY.left.y = -6 + sway
    GAUNTLETS_READY.right.y = -6 - sway
    drawFloatingGauntlets(e, bob, fc, false, false, false, false, GAUNTLETS_READY)
    return
  end

  -- ACT 4: Anticipation lift, telluric gauntlet slam & rebound shockwave
  local act4Prog = (progress - 0.80) / 0.20
  local bob = sin(fc * 0.08) * 3

  drawShadow(e, bob, false)
  drawFloatingPlates(e, bob, fc, false, false, false, false, 0)
  drawLitocistos(e, bob, fc, false, false)
  drawMegalithBody(e, bob, fc, false, false, false)
  drawAbyssalCore(e, bob, fc, false, false, false, false, act4Prog < 0.65)

  local gY, gRot = -6, 0.15
  if act4Prog < 0.65 then
    local liftProg = act4Prog / 0.65
    local smoothLift = sin(liftProg * PI * 0.5)
    gY = -6 - smoothLift * 75
    gRot = 0.15 + smoothLift * 0.45
  elseif act4Prog < 0.85 then
    local slamProg = (act4Prog - 0.65) / 0.20
    local accelSlam = slamProg * slamProg
    gY = -81 + accelSlam * 115
    gRot = 0.60 - slamProg * 0.75
  else
    local reboundProg = (act4Prog - 0.85) / 0.15
    local reboundEase = sin(reboundProg * PI * 0.5)
    gY = 34 - reboundEase * 40
    gRot = -0.15 + reboundEase * 0.30
  end

  GAUNTLETS_SLAM.left.y = gY
  GAUNTLETS_SLAM.left.rot = -gRot
  GAUNTLETS_SLAM.right.y = gY
  GAUNTLETS_SLAM.right.rot = gRot
  drawFloatingGauntlets(e, bob, fc, false, false, false, false, GAUNTLETS_SLAM)

  if act4Prog >= 0.70 then
    local shockProg = (act4Prog - 0.70) / 0.30
    local shockR = shockProg * 350
    local shockAlpha = max(0, 1 - shockProg)

    vg.push()
    vg.translate(0, CALDERA_Y)
    vg.scale(1, 0.42)

    vg.setStrokeColor(1, 234 / 255, 167 / 255, shockAlpha * 0.95)
    vg.setLineWidth(max(1, 7 * (1 - shockProg * 0.5)))
    vg.strokeCircle(0, 0, shockR, 48)

    vg.setStrokeColor(230 / 255, 126 / 255, 34 / 255, shockAlpha * 0.75)
    vg.setLineWidth(3.5)
    vg.strokeCircle(0, 0, shockR * 0.82, 44)

    vg.setFillColor("#ffffff")
    for sp = 0, 13 do
      local sa = sp * (TAU / 14) + fc * 0.08
      vg.fillRect(cos(sa) * shockR - 2, sin(sa) * shockR - 2, 4, 4)
    end
    vg.pop()
  end
end

-- ============================================================================
-- 12. Master Entry Point (render.js:1944-2033)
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

  -- 1. 4-Act Spawn Intro Cinematic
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
  local isWindup = (st:sub(1, 6) == "WINDUP")
  local isChanneling = (st == "CHANNELING_SIPHON")
  local bob = isVuln and 24 or (e.floatBob or 0)

  -- 2. World-relative unmirrored overlays (Vents, Telegraphs, Charge Lane, Litocistos)
  drawThermalVents(e, fc)
  drawTelegraphsAndZones(e, fc)
  drawTectonicCharge(e, fc)
  drawLitocistos(e, bob, fc, isEnraged, isP3)

  -- 3. Facing-oriented Colossus body
  vg.push()
  vg.scale(e.facing or 1, 1)

  if isWindup or isChanneling then
    vg.translate((random() - 0.5) * 3.0, (random() - 0.5) * 3.0)
  end

  if pc and morph > 0.1 and morph < 0.9 then
    local quake = sin(fc * 0.4) * 2.0 * (1 - abs(morph - 0.5) * 2)
    vg.translate(quake, 0)
  end

  drawShadow(e, bob, isVuln)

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

  -- Phase morph slow-motion thermal aura
  if pc and morph > 0.05 then
    local heatAlpha = sin(morph * PI) * 0.65
    local mGrad = (targetPhase == 3) and G_MORPH_P3 or G_MORPH_P2
    local mR = 120 * (0.8 + 0.5 * morph)
    vg.push()
    vg.mulAlpha(heatAlpha)
    vg.setFillGradient(setRad(mGrad, 0, -6 + bob, 15, 0, -6 + bob, mR))
    vg.fillCircle(0, -6 + bob, mR, 36)
    vg.setFillGradient(nil)
    vg.pop()
  end

  drawFloatingPlates(e, bob, fc, isVuln, isEnraged, isP3, isWindup, 0)
  drawMegalithBody(e, bob, fc, isVuln, isEnraged, isP3)
  drawAbyssalCore(e, bob, fc, isVuln, isEnraged, isP3, isChanneling, isWindup)
  drawFloatingGauntlets(e, bob, fc, isVuln, isEnraged, isP3, isWindup, nil)

  vg.pop()
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

return M
