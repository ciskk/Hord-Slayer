-- Boss 2: Ignis Lithos, o Monólito Abissal — Neo-Arcana / Volcanic Basalt GPU Vector Renderer
-- Articulated magma-chained arms, split-plate torso revealing furnace core, asymmetric crater crown,
-- gaze-tracking furnace eye with stone eyelids, 2-pass 2.5D plates, organic volcanic telegraphs & P1->P2->P3 morph.

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")

local M = {}

local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt
local abs = math.abs
local max = math.max
local min = math.min
local atan2 = math.atan2
local floor = math.floor
local PI = math.pi
local TAU = PI * 2

local ORBITAL_DIST_DEFAULT = 114
local CROSS_NODES_PER_ARM = 5
local CROSS_NODE_SPACING = 52
local CROSS_NODE_RADIUS = 32
local CHARGE_RADIUS = 58
local CALDERA_Y = 50

-- Read-only defaults for minimal callers (Bestiary, unit tests, shadow buffer)
local DEFAULT_PLATES = {
  { angleOffset = 0.78, dist = 86, baseDist = 86, size = 25, wobblePhase = 0 },
  { angleOffset = 2.35, dist = 86, baseDist = 86, size = 23, wobblePhase = 1.5 },
  { angleOffset = 3.92, dist = 86, baseDist = 86, size = 26, wobblePhase = 3.0 },
  { angleOffset = 5.49, dist = 86, baseDist = 86, size = 23, wobblePhase = 4.5 },
}

local DEFAULT_SHARDS = { 0.35, 1.92, 3.49, 5.06 }

local DEFAULT_GAUNTLETS = {
  left  = { x = -66, y = 4, lift = 0, rot = 0.14,  grip = 0.18, heat = 0.3 },
  right = { x = 66,  y = 4, lift = 0, rot = -0.14, grip = 0.18, heat = 0.3 },
}

local GAUNTLETS_RISE = {
  left  = { x = -64, y = 18, lift = 0, rot = -0.35, grip = 0.25, heat = 0.7 },
  right = { x = 64,  y = 18, lift = 0, rot = 0.35,  grip = 0.25, heat = 0.7 },
}

local GAUNTLETS_READY = {
  left  = { x = -66, y = -2, lift = 0, rot = -0.15, grip = 0.22, heat = 0.6 },
  right = { x = 66,  y = -2, lift = 0, rot = 0.15,  grip = 0.22, heat = 0.6 },
}

local GAUNTLETS_SLAM = {
  left  = { x = -64, y = -2, lift = 0, rot = -0.15, grip = 0.92, heat = 0.95 },
  right = { x = 64,  y = -2, lift = 0, rot = 0.15,  grip = 0.92, heat = 0.95 },
}

-- Asymmetric 2.5D orbiting sub-rocks (depth sorted behind/front)
local ORBIT_ROCKS = {
  { off = 0.40, dist = 36, yBase = 58, r = 5.2, speed = 0.022 },
  { off = 2.05, dist = 42, yBase = 64, r = 4.2, speed = -0.018 },
  { off = 3.70, dist = 32, yBase = 68, r = 6.0, speed = 0.020 },
  { off = 5.15, dist = 45, yBase = 56, r = 3.6, speed = 0.026 },
}

-- Three asymmetric fractured basalt base blocks (replaces 6 symmetric triangles)
local BASE_BLOCKS = {
  { x0 = -36, x1 = -11, xTip = -27, tipY = 74, midY = 62, shade = -1 },
  { x0 = -15, x1 = 16,  xTip = -2,  tipY = 89, midY = 66, shade = 0  },
  { x0 = 10,  x1 = 38,  xTip = 28,  tipY = 79, midY = 60, shade = 1  },
}

-- 5 irregular broken crater crown columns
local CRATER_SPIRES = {
  { bx = -32, bw = 9,  tx = -39, th = 22, lean = -1 },
  { bx = -18, bw = 10, tx = -22, th = 31, lean = -1 },
  { bx = -2,  bw = 11, tx = 2,   th = 20, lean = 0  },
  { bx = 17,  bw = 10, tx = 24,  th = 34, lean = 1  },
  { bx = 31,  bw = 9,  tx = 38,  th = 24, lean = 1  },
}

local FINGER_DEFS = {
  { baseX = 14,  baseY = 11, baseAng = 0.65,  p1Len = 8,  p2Len = 7,  thick = 3.8 },
  { baseX = 6,   baseY = 15, baseAng = 0.18,  p1Len = 10, p2Len = 9,  thick = 3.6 },
  { baseX = -2,  baseY = 15, baseAng = -0.05, p1Len = 11, p2Len = 10, thick = 3.8 },
  { baseX = -10, baseY = 13, baseAng = -0.32, p1Len = 9,  p2Len = 8,  thick = 3.4 },
}

local DASH_VENT = { 6, 5 }
local DASH_SAFE = { 9, 6 }
local DASH_WHIRL = { 10, 6 }
local DASH_SALVO = { 8, 5 }
local DASH_CROSS = { 12, 6 }
local DASH_CHARGE = { 12, 8 }
local DASH_TETHER = { 5, 4 }

-- Reusable zero-alloc tables for surge basalt spikes / fracture directions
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

-- Phase color palettes (dark ink exterior, cool top bevels, glowing magma strictly inside fissures)
local PAL_VULN = {
  ink = "#0a0c10", dark = "#12171c", mid = "#1e262e", light = "#323d47", rim = "#505d68",
  seam = "#222b33", glow = "#4e6170", hot = "#9eb2c2", core = "#d6e4ee",
}
local PAL_P1 = {
  ink = "#0b0d12", dark = "#151a21", mid = "#232c36", light = "#4d5c6b", rim = "#647687",
  seam = "#c04b12", glow = "#e67e22", hot = "#f8c453", core = "#fff5cc",
}
local PAL_P2 = {
  ink = "#0d090b", dark = "#1b1416", mid = "#2f2022", light = "#694b4a", rim = "#87615e",
  seam = "#b82d14", glow = "#f36820", hot = "#ffb347", core = "#fff0bf",
}
local PAL_P3 = {
  ink = "#110709", dark = "#1f0c0f", mid = "#36161b", light = "#7b3c40", rim = "#a44b50",
  seam = "#d6182c", glow = "#ff3b2f", hot = "#ff9f43", core = "#fff8dc",
}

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
    colorsCopy[i] = c and { c[1], c[2], c[3], c[4] } or { 0, 0, 0, 0 }
  end
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = colorsCopy, stopsId = nil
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

local G_SHADOW_PENUMBRA = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(8, 5, 4, 0.78)" },
  { 0.55, "rgba(14, 8, 6, 0.40)" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))
local G_SHADOW_CONTACT = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(0, 0, 0, 0.90)" },
  { 0.80, "rgba(8, 4, 2, 0.45)" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))
local G_SHADOW_HEAT_P2 = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(230, 110, 26, 0.28)" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))
local G_SHADOW_HEAT_P3 = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 65, 36, 0.40)" },
  { 0.55, "rgba(200, 32, 18, 0.16)" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))

local G_MELT_TRAIL_DYN = makeDynRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 224, 130, 0.72)" },
  { 0.35, "rgba(243, 110, 24, 0.58)" },
  { 0.75, "rgba(90, 20, 12, 0.36)" },
  { 1.00, "rgba(18, 8, 6, 0)" },
}))

local G_THERMAL_VENT = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(241, 196, 15, 0.42)" },
  { 0.50, "rgba(230, 126, 34, 0.22)" },
  { 1.00, "rgba(180, 60, 0, 0)" },
}))
local G_SURGE_SAFE = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(220, 208, 184, 0.16)" },
  { 0.65, "rgba(170, 158, 140, 0.08)" },
  { 1.00, "rgba(90, 82, 74, 0)" },
}))
local G_SALVO_BEAM = makeLinDesc(vg.compileStops({
  { 0.00, "rgba(255, 118, 52, 0.85)" },
  { 0.65, "rgba(230, 126, 34, 0.50)" },
  { 1.00, "rgba(241, 196, 15, 0.06)" },
}))
local G_EJECT_TRAIL = makeLinDesc(vg.compileStops({
  { 0.00, "rgba(230, 126, 34, 0)" },
  { 1.00, "rgba(248, 196, 83, 0.88)" },
}))

local G_INTRO_CALDERA_DYN = makeDynRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 245, 200, 0.90)" },
  { 0.25, "rgba(243, 156, 18, 0.85)" },
  { 0.65, "rgba(211, 84, 0, 0.65)" },
  { 0.92, "rgba(39, 12, 6, 0.80)" },
  { 1.00, "rgba(10, 4, 2, 0)" },
}))
local G_EPICENTER_DYN = makeDynRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 92, 36, 0.36)" },
  { 0.55, "rgba(140, 32, 16, 0.26)" },
  { 0.88, "rgba(28, 10, 8, 0.18)" },
  { 1.00, "rgba(0, 0, 0, 0)" },
}))

local G_CALDERA_P1 = makeRadDesc(vg.compileStops({
  { 0.00, "#fff6cc" },
  { 0.36, "#f39c12" },
  { 0.82, "#b54206" },
  { 1.00, "#140806" },
}))
local G_CALDERA_P2 = makeRadDesc(vg.compileStops({
  { 0.00, "#fff2bd" },
  { 0.34, "#ff9f43" },
  { 0.82, "#c0392b" },
  { 1.00, "#180607" },
}))
local G_CALDERA_P3 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.30, "#ffbe76" },
  { 0.72, "#ff3b2f" },
  { 1.00, "#210508" },
}))

local G_CORE_VULN = makeRadDesc(vg.compileStops({
  { 0.00, "#627382" },
  { 0.65, "#262f37" },
  { 1.00, "rgba(10, 12, 16, 0)" },
}))
local G_CORE_P1 = makeRadDesc(vg.compileStops({
  { 0.00, "#fff9d6" },
  { 0.34, "#f5b041" },
  { 0.78, "#c04b12" },
  { 1.00, "rgba(180, 60, 10, 0)" },
}))
local G_CORE_P2 = makeRadDesc(vg.compileStops({
  { 0.00, "#fff6cc" },
  { 0.30, "#ff9f43" },
  { 0.78, "#c0392b" },
  { 1.00, "rgba(192, 57, 43, 0)" },
}))
local G_CORE_P3 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.25, "#ffd085" },
  { 0.68, "#ff3b2f" },
  { 1.00, "rgba(139, 10, 16, 0)" },
}))

local G_CAVITY_P2 = makeLinDesc(vg.compileStops({
  { 0.00, "#fff0b3" },
  { 0.50, "#f36820" },
  { 1.00, "#7a140e" },
}))
local G_CAVITY_P3 = makeLinDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.45, "#ffb347" },
  { 1.00, "#c81822" },
}))

local G_ORB_P1 = makeRadDesc(vg.compileStops({
  { 0.00, "#fff8d6" },
  { 0.42, "#f39c12" },
  { 1.00, "#a93d08" },
}))
local G_ORB_P2 = makeRadDesc(vg.compileStops({
  { 0.00, "#fff0c4" },
  { 0.42, "#ff793f" },
  { 1.00, "#a6221c" },
}))
local G_ORB_P3 = makeRadDesc(vg.compileStops({
  { 0.00, "#ffffff" },
  { 0.40, "#ff9f43" },
  { 1.00, "#8f0e1a" },
}))

local G_MORPH_P2 = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 159, 67, 0.45)" },
  { 0.65, "rgba(230, 110, 26, 0.18)" },
  { 1.00, "rgba(230, 110, 26, 0)" },
}))
local G_MORPH_P3 = makeRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 71, 48, 0.50)" },
  { 0.65, "rgba(214, 24, 44, 0.20)" },
  { 1.00, "rgba(214, 24, 44, 0)" },
}))

local G_IMPACT_FLASH_DYN = makeDynRadDesc(vg.compileStops({
  { 0.00, "rgba(255, 246, 204, 0.90)" },
  { 0.45, "rgba(243, 156, 18, 0.55)" },
  { 1.00, "rgba(180, 60, 12, 0)" },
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

local function selectPalette(isVuln, isEnraged, isP3)
  if isVuln then return PAL_VULN end
  if isP3 then return PAL_P3 end
  if isEnraged then return PAL_P2 end
  return PAL_P1
end

-- ============================================================================
-- 1. Shadow & Phase 3 Molten Trail
-- ============================================================================
local function drawShadow(e, bob, isVuln, isEnraged, isP3)
  local shadowY = 58 + (isVuln and 10 or 0)
  local shadowRadius = max(4, (e.radius or 48) * 1.02 - (isVuln and 0 or bob * 0.25))

  vg.setFillGradient(setRad(G_SHADOW_PENUMBRA, 0, shadowY, 6, 0, shadowY, shadowRadius))
  vg.fillEllipse(0, shadowY, shadowRadius, shadowRadius * 0.42, 0, 28)
  vg.setFillGradient(nil)

  local contactR = max(3, shadowRadius * 0.46)
  vg.setFillGradient(setRad(G_SHADOW_CONTACT, 0, shadowY, 2, 0, shadowY, contactR))
  vg.fillEllipse(0, shadowY, contactR, contactR * 0.45, 0, 22)
  vg.setFillGradient(nil)

  if not isVuln and (isEnraged or isP3) then
    local heatR = max(6, shadowRadius * 0.80)
    local hGrad = isP3 and G_SHADOW_HEAT_P3 or G_SHADOW_HEAT_P2
    vg.setFillGradient(setRad(hGrad, 0, shadowY, 4, 0, shadowY, heatR))
    vg.fillEllipse(0, shadowY, heatR, heatR * 0.42, 0, 24)
    vg.setFillGradient(nil)
  end
end

local function drawMeltTrail(e, fc)
  local trail = e.meltTrail
  if not trail or #trail == 0 then return end
  local ex, ey = e.x or 0, e.y or 0
  for i = 1, #trail do
    local tr = trail[i]
    if tr and (tr.life or 0) > 0 then
      local frac = clamp01(tr.life / max(1, tr.maxLife or 78))
      local rx = (tr.x or ex) - ex
      local ry = (tr.y or ey) - ey
      local rr = (tr.r or 24) * (0.72 + 0.28 * frac)
      local pulse = 0.85 + 0.15 * sin(fc * 0.18 + i * 1.7)

      G_MELT_TRAIL_DYN.colors[1][4] = 0.58 * frac * pulse
      G_MELT_TRAIL_DYN.colors[2][4] = 0.52 * frac
      G_MELT_TRAIL_DYN.colors[3][4] = 0.36 * frac
      G_MELT_TRAIL_DYN.colors[4][4] = 0
      vg.setFillGradient(setRad(G_MELT_TRAIL_DYN, rx, ry, 2, rx, ry, rr))
      vg.fillEllipse(rx, ry, rr * 1.25, rr * 0.62, 0, 20)
      vg.setFillGradient(nil)

      -- Scorched basalt crack inside cooling puddle
      vg.setStrokeColor(1.0, 212 / 255, 112 / 255, 0.55 * frac)
      vg.setLineWidth(1.2)
      vg.beginPath()
      vg.moveTo(rx - rr * 0.55, ry + 1)
      vg.lineTo(rx - rr * 0.12, ry - rr * 0.18)
      vg.lineTo(rx + rr * 0.42, ry + rr * 0.12)
      vg.stroke()
    end
  end
end

-- ============================================================================
-- 2. Thermal Vents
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

      local ringAlpha = max(0.15, min(1, 0.50 + pulse * 0.08))
      vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, ringAlpha)
      vg.setLineWidth(2.0)
      vg.setLineDash(DASH_VENT)
      vg.strokeCircle(relX, relY, curR * 0.85, 28)
      vg.setLineDash(nil)

      vg.setFillColor("#1a2026")
      vg.setStrokeColor("#0b0d12")
      vg.setLineWidth(2.6)
      vg.beginPath()
      vg.moveTo(relX, relY - 12)
      vg.lineTo(relX + 7, relY - 2)
      vg.lineTo(relX, relY + 10)
      vg.lineTo(relX - 7, relY - 2)
      vg.closePath()
      vg.fill()
      vg.stroke()

      vg.setStrokeColor("#f1c40f")
      vg.setLineWidth(1.4)
      vg.stroke()

      vg.setFillColor("#fff4b8")
      vg.fillCircle(relX, relY - 2, 3, 12)
    end
  end
end

-- ============================================================================
-- 3. Organic Volcanic Telegraphs & Combat Zones
-- ============================================================================
local function drawTelegraphsAndZones(e, fc)
  local st = e.actionState
  local ex, ey = e.x or 0, e.y or 0

  -- 1. WINDUP_SLAM scorched cone with branching magma veins & lock-in fault line
  if st == "WINDUP_SLAM" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local aim = e.aimAngle or 0
    local arcHalf = e.slamArc or (PI * 0.31)
    local r = e.slamRadius or 185

    -- Dark scorched bed
    vg.setFillColor(18 / 255, 8 / 255, 6 / 255, 0.36 + progress * 0.14)
    vg.beginPath()
    vg.moveTo(0, 0)
    vg.arc(0, 0, r, aim - arcHalf, aim + arcHalf, false, 32)
    vg.closePath()
    vg.fill()

    -- Advancing molten fill
    vg.setFillColor(214 / 255, 72 / 255, 22 / 255, 0.14 + progress * 0.30)
    vg.beginPath()
    vg.moveTo(0, 0)
    vg.arc(0, 0, max(2, r * progress), aim - arcHalf, aim + arcHalf, false, 32)
    vg.closePath()
    vg.fill()

    -- Outer fault rim
    if e.aimLocked then
      local lockPulse = (sin(fc * 0.42) + 1) * 0.5
      vg.setStrokeColor(lockPulse > 0.5 and "#fff6cc" or "#ff6b35")
      vg.setLineWidth(3.4)
    else
      vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#d9751c")
      vg.setLineWidth(2.4)
    end
    vg.beginPath()
    vg.arc(0, 0, r, aim - arcHalf, aim + arcHalf, false, 32)
    vg.stroke()

    -- Side fault walls
    vg.setStrokeColor(11 / 255, 13 / 255, 18 / 255, 0.65)
    vg.setLineWidth(3.0)
    vg.beginPath()
    vg.moveTo(0, 0); vg.lineTo(cos(aim - arcHalf) * r, sin(aim - arcHalf) * r)
    vg.moveTo(0, 0); vg.lineTo(cos(aim + arcHalf) * r, sin(aim + arcHalf) * r)
    vg.stroke()

    -- Branching volcanic fault spines growing outward
    local spineCount = 5
    for s = 0, spineCount - 1 do
      local fracAng = aim - arcHalf + (s / (spineCount - 1)) * (arcHalf * 2)
      local len = r * progress
      local midAng = fracAng + ((s % 2 == 0) and 0.05 or -0.05)
      local mx, my = cos(midAng) * (len * 0.52), sin(midAng) * (len * 0.52)
      local tx, ty = cos(fracAng) * len, sin(fracAng) * len
      vg.setStrokeColor(22 / 255, 10 / 255, 6 / 255, 0.72)
      vg.setLineWidth(3.2)
      vg.beginPath()
      vg.moveTo(0, 0); vg.lineTo(mx, my); vg.lineTo(tx, ty)
      vg.stroke()
      vg.setStrokeColor(1.0, 206 / 255, 112 / 255, 0.35 + progress * 0.58)
      vg.setLineWidth(1.5)
      vg.stroke()
    end

    -- Lock-in seismic epicenter crack line (organic replacement for arcade crosshair)
    if e.aimLocked then
      local exT, eyT = cos(aim) * (r * 0.68), sin(aim) * (r * 0.68)
      vg.setStrokeColor(255 / 255, 240 / 255, 190 / 255, 0.90)
      vg.setLineWidth(2.4)
      vg.beginPath()
      vg.moveTo(0, 0); vg.lineTo(cos(aim) * r, sin(aim) * r)
      vg.stroke()
      vg.setStrokeColor("#ff6b35")
      vg.setLineWidth(2.0)
      vg.strokeCircle(exT, eyT, 14 + sin(fc * 0.35) * 2, 20)
      vg.setFillColor("#fff6cc")
      vg.fillCircle(exT, eyT, 4.0, 10)
    end
  end

  -- 2. WINDUP_EPICENTER
  if st == "WINDUP_EPICENTER" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local coreR = 115

    G_EPICENTER_DYN.colors[1][4] = 0.28 + progress * 0.42
    G_EPICENTER_DYN.colors[2][4] = 0.22 + progress * 0.30
    G_EPICENTER_DYN.colors[3][4] = 0.16
    G_EPICENTER_DYN.colors[4][4] = 0
    vg.setFillGradient(setRad(G_EPICENTER_DYN, 0, 0, 8, 0, 0, coreR))
    vg.fillCircle(0, 0, coreR, 40)
    vg.setFillGradient(nil)

    for c = 0, 7 do
      local ca = (c * TAU) / 8 + 0.12
      local cDist = coreR * (0.30 + progress * 0.70)
      local j = (c % 2 == 0) and 0.08 or -0.08
      vg.setStrokeColor(16 / 255, 8 / 255, 6 / 255, 0.75)
      vg.setLineWidth(4.0)
      vg.beginPath()
      vg.moveTo(0, 0)
      vg.lineTo(cos(ca + j) * (cDist * 0.54), sin(ca + j) * (cDist * 0.54))
      vg.lineTo(cos(ca) * cDist, sin(ca) * cDist)
      vg.stroke()
      vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#f37c22")
      vg.setLineWidth(1.8)
      vg.stroke()
    end

    local contractR = coreR + (coreR * 0.55) * (1 - progress)
    vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#f39c12")
    vg.setLineWidth(progress > 0.80 and 3.4 or 2.2)
    vg.strokeCircle(0, 0, contractR, 40)
  end

  -- 3. PROPAGATING_SURGE (Volcanic ivory-gold safe eye + dark molten fracture annulus + rising basalt spikes)
  if st == "PROPAGATING_SURGE" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 32 or (e.isEnraged and 41 or 49))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))

    -- Calm cool ash safe eye (r = 118) — clear contrast without neon green
    vg.setFillGradient(setRad(G_SURGE_SAFE, 0, 0, 12, 0, 0, 118))
    vg.fillCircle(0, 0, 118, 44)
    vg.setFillGradient(nil)

    vg.setStrokeColor("rgba(244, 226, 178, 0.88)")
    vg.setLineWidth(2.2)
    vg.setLineDash(DASH_SAFE)
    vg.strokeCircle(0, 0, 118, 44)
    vg.setLineDash(nil)

    -- Scorched magma danger annulus (140..245 exact hitbox)
    drawAnnulus(0, 0, 140, 245, 34 / 255, 13 / 255, 9 / 255, 0.44 + progress * 0.16)
    drawAnnulus(0, 0, 140, 245, 212 / 255, 78 / 255, 20 / 255, 0.10 + progress * 0.24)

    -- 16 radial magma cracks propagating organically from 140 -> 245 (varied reach)
    local crackEnd = 140 + (245 - 140) * progress
    local span = crackEnd - 140
    for i = 1, #SURGE_CRACKS do
      local cr = SURGE_CRACKS[i]
      local a0 = cr.ang
      local rEnd = min(244, 140 + span * cr.lenMult)
      local r1 = 140 + (rEnd - 140) * 0.48
      local x0, y0 = cos(a0) * 140, sin(a0) * 140
      local x1, y1 = cos(a0 + cr.j1) * r1, sin(a0 + cr.j1) * r1
      local x2, y2 = cos(a0 + cr.j2) * rEnd, sin(a0 + cr.j2) * rEnd
      vg.setStrokeColor(12 / 255, 6 / 255, 4 / 255, 0.72)
      vg.setLineWidth(3.4)
      vg.beginPath()
      vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.lineTo(x2, y2)
      vg.stroke()
      vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#f38c26")
      vg.setLineWidth(1.5)
      vg.stroke()
    end

    -- Inner & outer crisp boundary rims
    vg.setStrokeColor("rgba(230, 126, 34, 0.65)")
    vg.setLineWidth(2.0)
    vg.strokeCircle(0, 0, 140, 48)
    vg.setStrokeColor("rgba(255, 130, 56, 0.55)")
    vg.setLineWidth(2.0)
    vg.strokeCircle(0, 0, 245, 56)

    -- Advancing molten crest ring
    vg.setStrokeColor(progress > 0.82 and "#fff8dc" or "#ff7a2b")
    vg.setLineWidth(progress > 0.82 and 3.8 or 2.8)
    vg.strokeCircle(0, 0, crackEnd, 56)

    -- 10 faceted basalt crystal spikes rising progressively from ground cracks
    local spikeGrow = clamp01(progress * 1.15)
    for i = 1, #SURGE_SPIKES do
      local sp = SURGE_SPIKES[i]
      local sx = cos(sp.ang) * sp.r
      local sy = sin(sp.ang) * sp.r
      local sh = sp.h * spikeGrow
      local sw = sp.w * 0.5

      vg.push()
      vg.translate(sx, sy)
      vg.rotate(sp.tilt)

      -- Ember pool under spike
      vg.setFillColor(243 / 255, 118 / 255, 24 / 255, 0.35 + progress * 0.45)
      vg.fillEllipse(0, 1, sw * 1.8, 3.6, 0, 12)

      -- Dark shaded left facet
      vg.setFillColor("#171c22")
      vg.beginPath()
      vg.moveTo(-sw, 1); vg.lineTo(0, -sh); vg.lineTo(0, 2); vg.closePath()
      vg.fill()
      -- Cool lit right facet
      vg.setFillColor("#465463")
      vg.beginPath()
      vg.moveTo(0, -sh); vg.lineTo(sw, 1); vg.lineTo(0, 2); vg.closePath()
      vg.fill()
      -- Dark ink perimeter
      vg.setStrokeColor("#0b0d12")
      vg.setLineWidth(2.0)
      vg.beginPath()
      vg.moveTo(-sw, 1); vg.lineTo(0, -sh); vg.lineTo(sw, 1); vg.closePath()
      vg.stroke()
      -- Inner magma seam along ridge
      vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#f39c12")
      vg.setLineWidth(1.1)
      vg.beginPath()
      vg.moveTo(0, 1); vg.lineTo(0, -sh * 0.72)
      vg.stroke()

      vg.pop()
    end
  end

  -- 4. WINDUP_WHIRL
  if st == "WINDUP_WHIRL" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local whirlR = 110

    vg.setFillColor(20 / 255, 8 / 255, 6 / 255, 0.32 + progress * 0.14)
    vg.fillCircle(0, 0, whirlR, 40)
    vg.setFillColor(230 / 255, 88 / 255, 22 / 255, 0.12 + progress * 0.24)
    vg.fillCircle(0, 0, max(2, whirlR * progress), 40)

    vg.setStrokeColor(progress > 0.80 and "#fff6cc" or "#ff6b35")
    vg.setLineWidth(progress > 0.80 and 3.4 or 2.2)
    vg.setLineDash(DASH_WHIRL)
    vg.strokeCircle(0, 0, whirlR, 40)
    vg.setLineDash(nil)

    local bladeRot = fc * 0.22
    vg.setStrokeColor("rgba(255, 196, 102, 0.78)")
    vg.setLineWidth(2.6)
    for b = 0, 3 do
      local bAng = bladeRot + (b * TAU / 4)
      local bx1 = cos(bAng) * (whirlR * 0.72)
      local by1 = sin(bAng) * (whirlR * 0.72)
      local bx2 = cos(bAng + 0.38) * whirlR
      local by2 = sin(bAng + 0.38) * whirlR
      vg.beginPath()
      vg.moveTo(bx1, by1)
      vg.quadraticCurveTo(bx1 * 1.12, by1 * 1.12, bx2, by2)
      vg.stroke()
    end
  end

  -- 5. WINDUP_SALVO (twin gauntlet molten sighting lines)
  if st == "WINDUP_SALVO" then
    local maxTimer = e.maxActionTimer or (e.isPhase3 and 45 or (e.isEnraged and 52 or 60))
    local progress = clamp01(1 - ((e.actionTimer or 0) / max(1, maxTimer)))
    local aim = e.aimAngle or 0
    local beamLength = 650

    for sIdx = -1, 1, 2 do
      local startX = sIdx * 66
      local startY = 2
      local endX = startX + cos(aim) * (beamLength * progress)
      local endY = startY + sin(aim) * (beamLength * progress)

      vg.setStrokeColor(14 / 255, 8 / 255, 6 / 255, 0.55)
      vg.setLineWidth(4.0)
      vg.beginPath()
      vg.moveTo(startX, startY); vg.lineTo(endX, endY)
      vg.stroke()

      vg.setStrokeGradient(setLin(G_SALVO_BEAM, startX, startY, endX, endY))
      vg.setLineWidth(2.0 + sin(fc * 0.3) * 0.5)
      vg.setLineDash(DASH_SALVO)
      vg.beginPath()
      vg.moveTo(startX, startY); vg.lineTo(endX, endY)
      vg.stroke()
      vg.setLineDash(nil)
      vg.setStrokeGradient(nil)

      vg.setFillColor(progress > 0.80 and "#fff6cc" or "#ff7a2b")
      vg.fillCircle(startX, startY, 4.5 + progress * 3, 14)
    end

    local targetDist = min(400, beamLength * progress)
    local tarX = cos(aim) * targetDist
    local tarY = sin(aim) * targetDist
    vg.setStrokeColor(progress > 0.85 and "#fff6cc" or "rgba(255, 132, 56, 0.85)")
    vg.setLineWidth(2.0)
    vg.strokeCircle(tarX, tarY, max(2, 16 * (1 - progress * 0.25)), 24)
  end

  -- 6. WINDUP_CROSS_FISSURE (21 organic fault nodes in X formation)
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

      vg.setStrokeColor(16 / 255, 8 / 255, 6 / 255, 0.65)
      vg.setLineWidth(6.0)
      vg.beginPath()
      vg.moveTo(x1, y1); vg.lineTo(x2, y2)
      vg.stroke()

      vg.setStrokeColor(progress > 0.85 and "#fff6cc" or "#f38c26")
      vg.setLineWidth(2.2)
      vg.setLineDash(DASH_CROSS)
      vg.beginPath()
      vg.moveTo(x1, y1); vg.lineTo(x2, y2)
      vg.stroke()
      vg.setLineDash(nil)

      for step = -CROSS_NODES_PER_ARM, CROSS_NODES_PER_ARM do
        if not (lineIdx == 1 and step == 0) then
          local nx = ca * step * CROSS_NODE_SPACING
          local ny = sa * step * CROSS_NODE_SPACING
          vg.setFillColor(18 / 255, 8 / 255, 6 / 255, 0.34)
          vg.fillCircle(nx, ny, CROSS_NODE_RADIUS, 24)
          vg.setFillColor(230 / 255, 110 / 255, 24 / 255, 0.14 + progress * 0.26)
          vg.fillCircle(nx, ny, CROSS_NODE_RADIUS * progress, 24)
          vg.setStrokeColor(progress > 0.85 and "#fff6cc" or "#ff7a2b")
          vg.setLineWidth(2.0)
          vg.strokeCircle(nx, ny, CROSS_NODE_RADIUS, 24)
        end
      end
    end

    if progress > 0.01 then
      vg.setFillColor(progress > 0.85 and "#fff6cc" or "#f39c12")
      vg.fillCircle(0, 0, max(1, 8 * progress), 16)
    end
    vg.pop()
  end
end

-- ============================================================================
-- 4. Tectonic Charge Lane (scorched volcanic furrow)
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
  local ang = e.aimAngle or c.angle or atan2(dy, dx)

  vg.push()
  vg.translate(sx - (e.x or 0), sy - (e.y or 0))
  vg.rotate(ang)
  vg.setLineCap("round")

  -- Dark scorched bed
  vg.setStrokeColor(winding and "rgba(18, 8, 6, 0.38)" or "rgba(18, 8, 6, 0.24)")
  vg.setLineWidth(CHARGE_RADIUS * 2)
  vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(length, 0); vg.stroke()

  -- Inner molten sheen
  vg.setStrokeColor(winding and "rgba(230, 96, 26, 0.22)" or "rgba(248, 178, 72, 0.16)")
  vg.setLineWidth(CHARGE_RADIUS * 1.45)
  vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(length, 0); vg.stroke()

  -- Jagged edge fault lines
  vg.setStrokeColor(winding and "#f39c12" or "#ffe8a8")
  vg.setLineWidth(2.2)
  vg.setLineDash(winding and DASH_CHARGE or nil)
  for side = -1, 1, 2 do
    vg.beginPath()
    vg.moveTo(0, side * CHARGE_RADIUS)
    vg.lineTo(length, side * CHARGE_RADIUS)
    vg.stroke()
  end
  vg.setLineDash(nil)

  -- Travelling magma chevron cracks along furrow
  local offset = (fc * 2.2) % 68
  local x = 30 + offset
  while x < length - 15 do
    vg.beginPath()
    vg.moveTo(x - 14, -14)
    vg.lineTo(x, 0)
    vg.lineTo(x - 14, 14)
    vg.stroke()
    x = x + 68
  end

  vg.strokeCircle(length, 0, CHARGE_RADIUS, 32)
  vg.setLineCap("butt")
  vg.pop()
end

-- ============================================================================
-- 5. Refined Litocisto Geodes (amber->orange->crimson runic HP ring, dark ink)
-- ============================================================================
local function drawLitocistos(e, bob, _fc, isEnraged, isP3)
  local orbitals = e.orbitals
  if not orbitals or #orbitals == 0 then return end
  local coreY = -6 + bob
  local orbGrad = isP3 and G_ORB_P3 or (isEnraged and G_ORB_P2 or G_ORB_P1)
  local pal = selectPalette(false, isEnraged, isP3)
  local tetherCol = isP3 and "rgba(255, 72, 48, 0.48)"
    or (isEnraged and "rgba(255, 138, 48, 0.42)" or "rgba(230, 126, 34, 0.36)")

  for i = 1, #orbitals do
    local o = orbitals[i]
    if o and o.active and (o.hp or 0) > 0 then
      local ang = o.angle or o.orbitAngle or 0
      local dist = o.dist or ORBITAL_DIST_DEFAULT
      local orad = o.radius or 17
      local ox = cos(ang) * dist
      local oy = sin(ang) * dist + bob
      local hpPct = clamp01((o.hp or 0) / max(1, o.maxHp or 1))

      -- Magma plasma tether to core
      vg.setStrokeColor(tetherCol)
      vg.setLineWidth(1.6)
      vg.setLineDash(DASH_TETHER)
      vg.beginPath(); vg.moveTo(0, coreY); vg.lineTo(ox, oy); vg.stroke()
      vg.setLineDash(nil)

      -- Ember comet tail
      for t = 1, 3 do
        local tailAng = ang - (t * 0.12)
        local tx = cos(tailAng) * dist
        local ty = sin(tailAng) * dist + bob
        local tAlpha = (1 - t / 3.5) * 0.50
        if isP3 then
          vg.setFillColor(1, 59 / 255, 47 / 255, tAlpha)
        else
          vg.setFillColor(243 / 255, 146 / 255, 24 / 255, tAlpha)
        end
        vg.fillCircle(tx, ty, max(1, orad * (0.95 - t * 0.25)), 12)
      end

      vg.push()
      vg.translate(ox, oy)
      if (o.hitFlash or 0) > 0 then
        vg.setFillColor("#fff8dc")
        vg.fillCircle(0, 0, orad + 2, 16)
      else
        -- Faceted dark basalt geode shell with heavy ink outline
        vg.setFillColor(pal.dark)
        vg.beginPath()
        vg.moveTo(0, -orad - 1)
        vg.lineTo(orad * 0.88, -orad * 0.42)
        vg.lineTo(orad * 0.96, orad * 0.46)
        vg.lineTo(0, orad + 1)
        vg.lineTo(-orad * 0.92, orad * 0.50)
        vg.lineTo(-orad * 0.84, -orad * 0.48)
        vg.closePath()
        vg.fill()
        vg.setStrokeColor(pal.ink)
        vg.setLineWidth(2.6)
        vg.stroke()

        -- Cool upper bevel rim
        vg.setStrokeColor(pal.light)
        vg.setLineWidth(1.2)
        vg.beginPath()
        vg.moveTo(-orad * 0.80, -orad * 0.44)
        vg.lineTo(0, -orad * 0.92)
        vg.lineTo(orad * 0.80, -orad * 0.40)
        vg.stroke()

        -- Glowing inner magma cavity
        local coreR = orad * 0.64
        vg.setFillGradient(setRad(orbGrad, 0, 0, 1, 0, 0, coreR))
        vg.fillCircle(0, 0, coreR, 16)
        vg.setFillGradient(nil)

        -- Progressive fracture cracks as HP drops
        vg.setStrokeColor(pal.core)
        vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(-orad * 0.36, -orad * 0.28); vg.lineTo(0, 0); vg.lineTo(orad * 0.32, orad * 0.36)
        if hpPct < 0.72 then
          vg.moveTo(0, 0); vg.lineTo(orad * 0.48, -orad * 0.26)
        end
        if hpPct < 0.42 then
          vg.moveTo(-orad * 0.10, 0); vg.lineTo(-orad * 0.58, orad * 0.24)
          vg.moveTo(orad * 0.10, -orad * 0.08); vg.lineTo(-orad * 0.18, -orad * 0.72)
        end
        vg.stroke()

        -- Dark track + amber/orange/crimson runic HP ring (no neon green!)
        vg.setStrokeColor("rgba(12, 10, 14, 0.72)")
        vg.setLineWidth(3.0)
        vg.strokeCircle(0, 0, orad + 4.5, 24)
        if hpPct > 0.005 then
          local ringCol = (hpPct > 0.50) and "#f1c40f" or ((hpPct > 0.25) and "#ff9f43" or "#ff4757")
          vg.setStrokeColor(ringCol)
          vg.setLineWidth(2.0)
          vg.beginPath()
          vg.arc(0, 0, orad + 4.5, -PI * 0.5, -PI * 0.5 + TAU * hpPct, false, 28)
          vg.stroke()
        end
      end
      vg.pop()
    end
  end
end

-- ============================================================================
-- 6. Floating Tectonic Plates (2-Pass 2.5D Depth + Phase 3 Carapace Shards)
-- ============================================================================
local function drawFloatingPlatesPass(e, bob, fc, isVuln, isEnraged, isP3, isWindup, extraDist, passMode)
  local plates = e.floatingPlates or DEFAULT_PLATES
  local pal = selectPalette(isVuln, isEnraged, isP3)
  local st = e.actionState
  local addDist = extraDist or 0
  local rate = isP3 and 0.032 or (isEnraged and 0.024 or 0.016)
  local baseOrbit = e.plateAngle or (fc * rate)

  for i = 1, #plates do
    local p = plates[i]
    local i0 = i - 1
    local px, py, rot = 0, 0, 0
    local sinDepth = 1.0

    if st == "WINDUP_SLAM" then
      local lift = sin(fc * 0.3) * 4
      local spread = (i0 - 1.5) * 32
      px = spread
      py = -104 + bob + lift + abs(spread) * 0.22
      rot = spread / 48
      sinDepth = -0.3
    elseif st == "WINDUP_EPICENTER" then
      local pAng = p.angleOffset + baseOrbit * 0.7
      sinDepth = sin(pAng)
      px = cos(pAng) * 76
      py = 28 + bob + sinDepth * 22
      rot = pAng
    elseif st == "WINDUP_WHIRL" then
      local spinAng = p.angleOffset + fc * 0.25
      sinDepth = sin(spinAng)
      px = cos(spinAng) * 98
      py = sinDepth * 56 + bob
      rot = spinAng + PI * 0.5
    elseif st == "WINDUP_SALVO" then
      local spread = (i0 - 1.5) * 30
      px = spread
      py = -34 + bob
      rot = spread / 50
      sinDepth = -0.2
    elseif st == "WINDUP_CROSS_FISSURE" then
      local pAng = p.angleOffset + baseOrbit
      sinDepth = sin(pAng)
      px = cos(pAng) * 94
      py = (sinDepth * 44) + bob
      rot = pAng + PI * 0.5
    elseif st == "CHANNELING_SIPHON" then
      local fastAng = p.angleOffset - fc * 0.14
      sinDepth = sin(fastAng)
      px = cos(fastAng) * 70
      py = sinDepth * 38 + bob
      rot = fastAng + PI * 0.5
    elseif isVuln then
      local fallOffset = (i0 - 1.5) * 38
      px = fallOffset
      py = 46 + bob + ((i0 % 2 == 0) and 8 or -4)
      rot = (i0 - 1.5) * 0.42
      sinDepth = 0.8
    else
      local pAng = p.angleOffset + baseOrbit
      sinDepth = sin(pAng)
      local wobble = sin(fc * 0.08 + (p.wobblePhase or 0)) * 4.0
      local currentDist = max(94, (p.baseDist or 86) + 10) + addDist + wobble
      px = cos(pAng) * currentDist
      py = 22 + (sinDepth * (currentDist * 0.34)) + bob
      rot = pAng + PI * 0.5
    end

    local isBehind = (sinDepth < 0)
    if (passMode == "behind" and isBehind) or (passMode == "front" and not isBehind) then
      if (not isVuln) and (isEnraged or isP3 or isWindup) then
        vg.setStrokeColor(isP3 and "rgba(255, 82, 48, 0.48)" or "rgba(243, 156, 18, 0.36)")
        vg.setLineWidth(1.4)
        local midJitter = sin(fc * 0.35 + i0 * 2) * 7
        vg.beginPath()
        vg.moveTo(0, bob)
        vg.quadraticCurveTo(px * 0.45 + midJitter, py * 0.45 - 6, px, py)
        vg.stroke()
      end

      local sz = p.size or 24
      vg.push()
      vg.translate(px, py)
      vg.rotate(rot)
      if isBehind then vg.scale(0.88, 0.88) end

      -- Shaded left facet
      vg.setFillColor(pal.dark)
      vg.beginPath()
      vg.moveTo(0, -sz * 0.66); vg.lineTo(-sz * 0.56, -sz * 0.18)
      vg.lineTo(-sz * 0.44, sz * 0.48); vg.lineTo(0, sz * 0.66)
      vg.closePath(); vg.fill()
      -- Lit right facet
      vg.setFillColor(pal.light)
      vg.beginPath()
      vg.moveTo(0, -sz * 0.66); vg.lineTo(sz * 0.56, -sz * 0.18)
      vg.lineTo(sz * 0.44, sz * 0.48); vg.lineTo(0, sz * 0.66)
      vg.closePath(); vg.fill()
      -- Central ridge
      vg.setFillColor(pal.mid)
      vg.beginPath()
      vg.moveTo(0, -sz * 0.66); vg.lineTo(-sz * 0.24, -sz * 0.14)
      vg.lineTo(0, sz * 0.48); vg.lineTo(sz * 0.24, -sz * 0.14)
      vg.closePath(); vg.fill()
      -- Dark ink outer perimeter
      vg.setStrokeColor(pal.ink)
      vg.setLineWidth(2.4)
      vg.beginPath()
      vg.moveTo(0, -sz * 0.66); vg.lineTo(-sz * 0.56, -sz * 0.18)
      vg.lineTo(-sz * 0.44, sz * 0.48); vg.lineTo(0, sz * 0.66)
      vg.lineTo(sz * 0.44, sz * 0.48); vg.lineTo(sz * 0.56, -sz * 0.18)
      vg.closePath(); vg.stroke()

      -- Internal glowing rune fissure (strictly inside basalt!)
      if not isVuln then
        vg.setStrokeColor(pal.glow)
        vg.setLineWidth(1.8)
        vg.beginPath()
        vg.moveTo(-sz * 0.18, -sz * 0.10); vg.lineTo(0, -sz * 0.30); vg.lineTo(sz * 0.18, -sz * 0.10)
        vg.moveTo(0, -sz * 0.30); vg.lineTo(0, sz * 0.32)
        vg.stroke()
        vg.setStrokeColor(pal.hot)
        vg.setLineWidth(0.9)
        vg.stroke()
      end
      vg.pop()
    end
  end

  -- Phase 3 exposed carapace shards orbiting swiftly around the molten core
  if isP3 and not isVuln then
    for i = 1, #DEFAULT_SHARDS do
      local ang = DEFAULT_SHARDS[i] + fc * 0.068
      local sd = sin(ang)
      local isBehind = (sd < 0)
      if (passMode == "behind" and isBehind) or (passMode == "front" and not isBehind) then
        local sx = cos(ang) * 66
        local sy = -6 + bob + sd * 24
        vg.push()
        vg.translate(sx, sy)
        vg.rotate(ang + 0.6)
        vg.setFillColor(pal.dark)
        vg.setStrokeColor(pal.ink)
        vg.setLineWidth(2.0)
        vg.beginPath()
        vg.moveTo(0, -9); vg.lineTo(6, -1); vg.lineTo(1, 8); vg.lineTo(-5, 2)
        vg.closePath(); vg.fill(); vg.stroke()
        vg.setStrokeColor(pal.hot)
        vg.setLineWidth(1.0)
        vg.beginPath(); vg.moveTo(0, -6); vg.lineTo(0, 5); vg.stroke()
        vg.pop()
      end
    end
  end
end

-- ============================================================================
-- 7. Dendritic Magma Veins (Strictly Inside Split Torso Halves)
-- ============================================================================
local function traceHalfVeins(side, splitPx, bob, isEnraged, isP3)
  local ox = side * splitPx
  vg.beginPath()
  vg.moveTo(ox + side * 12, -44 + bob)
  vg.lineTo(ox + side * 24, -30 + bob)
  vg.lineTo(ox + side * 34, -14 + bob)
  vg.lineTo(ox + side * 24, 6 + bob)
  vg.lineTo(ox + side * 16, 28 + bob)
  vg.moveTo(ox + side * 24, -30 + bob)
  vg.lineTo(ox + side * 14, -16 + bob)
  if isEnraged or isP3 then
    vg.moveTo(ox + side * 34, -14 + bob)
    vg.lineTo(ox + side * 43, -8 + bob)
    vg.moveTo(ox + side * 16, 28 + bob)
    vg.lineTo(ox + side * 26, 40 + bob)
  end
end

local function drawSplitMagmaVeins(splitPx, bob, fc, isVuln, isEnraged, isP3, pal)
  if isVuln then
    vg.setStrokeColor("#3c4b59")
    vg.setLineWidth(1.5)
    for side = -1, 1, 2 do
      local ox = side * splitPx
      vg.beginPath()
      vg.moveTo(ox + side * 12, -38 + bob)
      vg.lineTo(ox + side * 26, -12 + bob)
      vg.lineTo(ox + side * 16, 22 + bob)
      vg.stroke()
    end
    return
  end

  local pulse = sin(fc * (isP3 and 0.24 or (isEnraged and 0.18 or 0.09)))
  for side = -1, 1, 2 do
    vg.setStrokeColor(pal.seam)
    vg.setLineWidth(3.4 + pulse * 0.9)
    traceHalfVeins(side, splitPx, bob, isEnraged, isP3)
    vg.stroke()

    vg.setStrokeColor(pal.glow)
    vg.setLineWidth(1.8 + pulse * 0.5)
    traceHalfVeins(side, splitPx, bob, isEnraged, isP3)
    vg.stroke()

    vg.setStrokeColor(pal.core)
    vg.setLineWidth(0.95)
    traceHalfVeins(side, splitPx, bob, isEnraged, isP3)
    vg.stroke()
  end
end

-- ============================================================================
-- 8. Orbiting Sub-Rocks + Split-Torso Megalith + Asymmetric Crater Crown
-- ============================================================================
local function drawOrbitRocksPass(bob, fc, isVuln, pal, passMode)
  for i = 1, #ORBIT_ROCKS do
    local sr = ORBIT_ROCKS[i]
    local ang = sr.off + fc * sr.speed
    local sd = sin(ang)
    local isBehind = (sd < 0)
    if (passMode == "behind" and isBehind) or (passMode == "front" and not isBehind) then
      local rx = cos(ang) * sr.dist
      local ry = sr.yBase + bob + sd * 10
      local r = sr.r * (isBehind and 0.85 or 1.0)
      vg.setFillColor(isBehind and pal.dark or pal.mid)
      vg.setStrokeColor(pal.ink)
      vg.setLineWidth(1.8)
      vg.beginPath()
      vg.moveTo(rx - r, ry); vg.lineTo(rx - r * 0.3, ry - r * 0.85)
      vg.lineTo(rx + r * 0.9, ry - r * 0.25); vg.lineTo(rx + r * 0.3, ry + r * 0.9)
      vg.lineTo(rx - r * 0.75, ry + r * 0.6)
      vg.closePath(); vg.fill(); vg.stroke()
      if not isVuln and not isBehind then
        vg.setFillColor(pal.glow)
        vg.fillCircle(rx, ry, r * 0.32, 8)
      end
    end
  end
end

local function drawMegalithBody(e, bob, fc, isVuln, isEnraged, isP3, splitPx)
  local pal = selectPalette(isVuln, isEnraged, isP3)
  local topY   = -66 + bob
  local waistY = -6 + bob
  local botY   = 50 + bob

  -- Rear orbiting rubble
  drawOrbitRocksPass(bob, fc, isVuln, pal, "behind")

  -- 1. Three asymmetric fractured monolithic base blocks
  for i = 1, #BASE_BLOCKS do
    local b = BASE_BLOCKS[i]
    local fillC = (b.shade == -1) and pal.dark or ((b.shade == 0) and pal.mid or pal.light)
    vg.setFillColor(fillC)
    vg.beginPath()
    vg.moveTo(b.x0, botY - 2)
    vg.lineTo(b.x1, botY - 2)
    vg.lineTo(b.x1 - 2, botY + b.midY - 50)
    vg.lineTo(b.xTip, botY + b.tipY - 50)
    vg.lineTo(b.x0 + 3, botY + b.midY - 52)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor(pal.ink)
    vg.setLineWidth(2.6)
    vg.stroke()

    if not isVuln then
      local dripP = (sin(fc * 0.14 + i * 2.1) + 1) * 0.5
      vg.setFillColor(dripP > 0.72 and pal.core or pal.glow)
      vg.fillCircle(b.xTip, botY + b.tipY - 49, 1.8 + dripP * 0.9, 8)
    end
  end

  -- 2. Living molten inner cavity (exposed as chestSplit opens in P2 & P3!)
  if not isVuln then
    local cGrad = isP3 and G_CAVITY_P3 or G_CAVITY_P2
    local cavW = max(14, 18 + splitPx * 1.4)
    vg.setFillGradient(setLin(cGrad, 0, topY + 6, 0, botY + 4))
    vg.fillEllipse(0, waistY + 4, cavW, 44, 0, 24)
    vg.setFillGradient(nil)
    if splitPx > 0.6 then
      vg.setFillColor(pal.core)
      vg.fillEllipse(0, waistY + 4, max(4, splitPx * 1.05), 32, 0, 16)
    end
  else
    vg.setFillColor(pal.seam)
    vg.fillEllipse(0, waistY + 4, 20 + splitPx, 42, 0, 20)
  end

  -- 3. Split Left & Right Torso Plates (slight shoulder asymmetry gives crisp facing read)
  -- Left half (back/shaded side)
  local lx = -splitPx
  vg.setFillColor(pal.dark)
  vg.beginPath()
  vg.moveTo(lx - 2, topY + 4)
  vg.lineTo(lx - 32, topY + 8)
  vg.lineTo(lx - 50, waistY - 6)
  vg.lineTo(lx - 38, botY - 8)
  vg.lineTo(lx - 24, botY + 4)
  vg.lineTo(lx - 2, botY + 8)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(pal.ink)
  vg.setLineWidth(2.8)
  vg.stroke()

  -- Left inner glowing fracture bevel & cool top ridge
  if not isVuln and splitPx > 0.5 then
    vg.setStrokeColor(pal.glow)
    vg.setLineWidth(2.2)
    vg.beginPath(); vg.moveTo(lx - 2, topY + 6); vg.lineTo(lx - 2, botY + 6); vg.stroke()
  end
  vg.setStrokeColor(pal.light)
  vg.setLineWidth(1.6)
  vg.beginPath()
  vg.moveTo(lx - 4, topY + 6); vg.lineTo(lx - 31, topY + 10); vg.lineTo(lx - 47, waistY - 6)
  vg.stroke()

  -- Right half (front/lit side, slightly bolder shoulder crest for facing readability)
  local rx = splitPx
  vg.setFillColor(pal.light)
  vg.beginPath()
  vg.moveTo(rx + 2, topY + 2)
  vg.lineTo(rx + 36, topY + 4)
  vg.lineTo(rx + 54, waistY - 4)
  vg.lineTo(rx + 40, botY - 10)
  vg.lineTo(rx + 26, botY + 4)
  vg.lineTo(rx + 2, botY + 8)
  vg.closePath()
  vg.fill()

  -- Inner chiseled mid facet on right half
  vg.setFillColor(pal.mid)
  vg.beginPath()
  vg.moveTo(rx + 2, topY + 4)
  vg.lineTo(rx + 24, waistY + 2)
  vg.lineTo(rx + 2, botY + 6)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(pal.ink)
  vg.setLineWidth(2.8)
  vg.beginPath()
  vg.moveTo(rx + 2, topY + 2)
  vg.lineTo(rx + 36, topY + 4)
  vg.lineTo(rx + 54, waistY - 4)
  vg.lineTo(rx + 40, botY - 10)
  vg.lineTo(rx + 26, botY + 4)
  vg.lineTo(rx + 2, botY + 8)
  vg.closePath()
  vg.stroke()

  if not isVuln and splitPx > 0.5 then
    vg.setStrokeColor(pal.glow)
    vg.setLineWidth(2.2)
    vg.beginPath(); vg.moveTo(rx + 2, topY + 4); vg.lineTo(rx + 2, botY + 6); vg.stroke()
  end
  vg.setStrokeColor(pal.rim)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(rx + 4, topY + 4); vg.lineTo(rx + 34, topY + 6); vg.lineTo(rx + 51, waistY - 4)
  vg.stroke()

  -- 4. Dendritic magma veins inside torso halves
  drawSplitMagmaVeins(splitPx, bob, fc, isVuln, isEnraged, isP3, pal)

  -- 5. Jagged Broken Volcanic Crater Crown (replaces oval rim + thin horns)
  -- Boiling magma lake inside crater behind front spires
  if not isVuln then
    local cGrad = isP3 and G_CALDERA_P3 or (isEnraged and G_CALDERA_P2 or G_CALDERA_P1)
    vg.setFillGradient(setRad(cGrad, 0, topY + 1, 2, 0, topY + 1, 27))
    vg.fillEllipse(0, topY + 1, 27, 11, 0, 24)
    vg.setFillGradient(nil)

    local bProg = (fc * 0.08) % 1
    local bX = sin(fc * 0.15) * 9
    local bY = topY + 1 + cos(fc * 0.15) * 3
    vg.setFillColor(pal.core)
    vg.fillCircle(bX, bY, max(1, 3.4 * (1 - bProg)), 10)
  else
    vg.setFillColor(pal.seam)
    vg.fillEllipse(0, topY + 1, 24, 9, 0, 20)
  end

  -- 5 irregular jagged basalt crater spires
  for i = 1, #CRATER_SPIRES do
    local sp = CRATER_SPIRES[i]
    local baseX = sp.bx + sp.lean * splitPx * 0.35
    local tipX = sp.tx + sp.lean * splitPx * 0.50
    local tipY = topY + 4 - sp.th
    local hw = sp.bw * 0.5

    -- Dark shadow plane
    vg.setFillColor(pal.dark)
    vg.beginPath()
    vg.moveTo(baseX - hw, topY + 8)
    vg.lineTo(tipX, tipY)
    vg.lineTo(baseX, topY + 6)
    vg.closePath(); vg.fill()
    -- Lit plane
    vg.setFillColor(sp.lean >= 0 and pal.light or pal.mid)
    vg.beginPath()
    vg.moveTo(baseX, topY + 6)
    vg.lineTo(tipX, tipY)
    vg.lineTo(baseX + hw, topY + 8)
    vg.closePath(); vg.fill()
    -- Ink contour
    vg.setStrokeColor(pal.ink)
    vg.setLineWidth(2.4)
    vg.beginPath()
    vg.moveTo(baseX - hw, topY + 8)
    vg.lineTo(tipX, tipY)
    vg.lineTo(baseX + hw, topY + 8)
    vg.closePath(); vg.stroke()
    -- Warm inner under-lit glow facing the caldera
    if not isVuln then
      vg.setStrokeColor(pal.glow)
      vg.setLineWidth(1.2)
      vg.beginPath()
      local innerX = (sp.lean < 0) and (baseX + hw * 0.6) or (baseX - hw * 0.6)
      vg.moveTo(innerX, topY + 5); vg.lineTo(tipX, tipY + 4)
      vg.stroke()
    end
  end

  -- 6. Volcanic plume: dense smoke & embers (or white cooling steam when vulnerable!)
  if isVuln then
    for s = 0, 4 do
      local sProg = (fc * 0.045 + s * 0.2) % 1
      local sX = sin(fc * 0.10 + s * 1.9) * (16 + s * 5)
      local sY = topY - 4 - sProg * 54
      local sR = 6 + sProg * 14
      vg.setFillColor(218 / 255, 228 / 255, 236 / 255, max(0, (1 - sProg) * 0.42))
      vg.fillCircle(sX, sY, sR, 14)
    end
  else
    local smokeCount = isP3 and 6 or 4
    for s = 0, smokeCount - 1 do
      local sProg = (fc * (isP3 and 0.042 or 0.032) + s / smokeCount) % 1
      local sX = sin(fc * 0.08 + s * 2.1) * (15 + s * 4)
      local sY = topY - 12 - sProg * 52
      local sR = 6 + sProg * 15
      vg.setFillColor(22 / 255, 14 / 255, 12 / 255, max(0, (1 - sProg) * 0.46))
      vg.fillCircle(sX, sY, sR, 14)
    end

    local sparkCount = isP3 and 9 or (isEnraged and 6 or 4)
    vg.setFillColor(isP3 and "#ffd085" or "#f39c12")
    for c = 0, sparkCount - 1 do
      local cProg = (fc * (isP3 and 0.075 or 0.055) + c / sparkCount) % 1
      local cx = sin(fc * 0.13 + c * 1.6) * 20
      local cy = topY - 16 - cProg * 56
      local cR = max(0.7, 2.5 * (1 - cProg))
      vg.fillCircle(cx, cy, cR, 8)
    end
  end

  -- Front orbiting rubble
  drawOrbitRocksPass(bob, fc, isVuln, pal, "front")
end

-- ============================================================================
-- 9. Furnace Abyssal Eye Core with Beveled Basalt Eyelids & Gaze Tracking
-- ============================================================================
local function drawAbyssalCore(e, bob, fc, isVuln, isEnraged, isP3, isChanneling, isWindup)
  local pal = selectPalette(isVuln, isEnraged, isP3)
  local coreY = -6 + bob
  local baseR = isVuln and 17 or (isChanneling and 26 or 21)
  if isWindup then baseR = baseR + 3.5 end

  local pulse = isVuln and 0 or sin(fc * (isP3 and 0.28 or (isEnraged and 0.20 or 0.12))) * 2.2
  local currentR = max(10, baseR + pulse)
  local openAmt = clamp01(e.coreOpen or (isVuln and 1.0 or (isP3 and 0.95 or ((isWindup or isChanneling) and 0.92 or (isEnraged and 0.68 or 0.45)))))
  local lookX = (e.eyeLookX or 0) * 4.5
  local lookY = (e.eyeLookY or 0) * 3.5

  -- 1. Excavated heavy basalt socket (no gear teeth!)
  vg.setFillColor(pal.ink)
  vg.fillEllipse(0, coreY, currentR + 7, currentR + 5, 0, 24)
  vg.setStrokeColor(pal.dark)
  vg.setLineWidth(4.0)
  vg.strokeEllipse(0, coreY, currentR + 5.5, currentR + 3.5, 0, 24)
  vg.setStrokeColor(pal.ink)
  vg.setLineWidth(2.2)
  vg.strokeEllipse(0, coreY, currentR + 8, currentR + 6, 0, 24)

  -- 2. Soft incandescent glow arcs strictly inside windup/channeling/P3
  if not isVuln and (isWindup or isChanneling or isP3) then
    vg.setStrokeColor(isP3 and "rgba(255, 86, 48, 0.65)" or "rgba(248, 180, 68, 0.55)")
    vg.setLineWidth(1.6)
    for f = 0, 3 do
      local ba = (f * TAU) / 4 + fc * 0.032
      local fl = currentR + 6 + sin(fc * 0.20 + f * 1.9) * 4
      vg.beginPath()
      vg.moveTo(cos(ba - 0.25) * currentR, coreY + sin(ba - 0.25) * currentR)
      vg.quadraticCurveTo(cos(ba) * fl, coreY + sin(ba) * fl, cos(ba + 0.25) * currentR, coreY + sin(ba + 0.25) * currentR)
      vg.stroke()
    end
  end

  -- 3. Incandescent furnace iris disk + tracking vertical obsidian slit pupil
  local coreGrad = isVuln and G_CORE_VULN or (isP3 and G_CORE_P3 or ((isEnraged or isChanneling) and G_CORE_P2 or G_CORE_P1))
  vg.setFillGradient(setRad(coreGrad, lookX * 0.4, coreY + lookY * 0.4, 2, 0, coreY, currentR))
  vg.fillCircle(0, coreY, currentR, 26)
  vg.setFillGradient(nil)

  if not isVuln then
    local slitW = isWindup and 1.8 or (isChanneling and 4.4 or 2.8)
    local slitH = currentR * (0.58 + openAmt * 0.22)
    vg.setFillColor("#120305")
    vg.fillEllipse(lookX, coreY + lookY, slitW, slitH, 0, 18)
    vg.setFillColor("#fff8dc")
    vg.fillCircle(lookX + slitW + 1.0, coreY + lookY - slitH * 0.30, 1.8, 10)
  end

  -- 4. Sculpted crescent stone eyelids hugging the basalt socket (no self-intersection)
  local lidCover = (1.0 - openAmt) * (currentR * 0.56)
  local wLid = currentR + 3.0
  local upEdgeY = coreY - currentR + 3 + lidCover
  local upMidY  = upEdgeY + 2 + lidCover * 0.25
  -- Upper arched stone brow/lid
  vg.setFillColor(pal.mid)
  vg.beginPath()
  vg.moveTo(-wLid, upEdgeY)
  vg.quadraticCurveTo(-wLid * 0.55, coreY - currentR - 6, 0, coreY - currentR - 7)
  vg.quadraticCurveTo(wLid * 0.55, coreY - currentR - 6, wLid, upEdgeY)
  vg.quadraticCurveTo(0, upMidY, -wLid, upEdgeY)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(pal.ink)
  vg.setLineWidth(2.2)
  vg.stroke()
  if not isVuln then
    vg.setStrokeColor(pal.glow)
    vg.setLineWidth(1.2)
    vg.beginPath()
    vg.moveTo(-wLid + 3, upEdgeY)
    vg.quadraticCurveTo(0, upMidY, wLid - 3, upEdgeY)
    vg.stroke()
  end

  -- Lower arched stone jaw/lid
  local loEdgeY = coreY + currentR - 3 - lidCover * 0.72
  local loMidY  = loEdgeY - 2 - lidCover * 0.20
  vg.setFillColor(pal.dark)
  vg.beginPath()
  vg.moveTo(-wLid, loEdgeY)
  vg.quadraticCurveTo(-wLid * 0.55, coreY + currentR + 6, 0, coreY + currentR + 7)
  vg.quadraticCurveTo(wLid * 0.55, coreY + currentR + 6, wLid, loEdgeY)
  vg.quadraticCurveTo(0, loMidY, -wLid, loEdgeY)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(pal.ink)
  vg.setLineWidth(2.2)
  vg.stroke()
end

-- ============================================================================
-- 10. Articulated Tectonic Arms (Shoulder -> Magma Chain -> 2 Rock Segments -> Gauntlet)
-- ============================================================================
local function drawBoneSegment(x0, y0, x1, y1, wMid, pal, isVuln, heat)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 4 then return end
  local ang = atan2(dy, dx)
  local hw = len * 0.44
  local mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5

  vg.push()
  vg.translate(mx, my)
  vg.rotate(ang)

  -- Dark shaded underside
  vg.setFillColor(pal.dark)
  vg.beginPath()
  vg.moveTo(-hw, 0); vg.lineTo(-hw * 0.45, wMid); vg.lineTo(hw * 0.55, wMid * 0.85); vg.lineTo(hw, 0)
  vg.closePath(); vg.fill()
  -- Cool lit upper face
  vg.setFillColor(pal.light)
  vg.beginPath()
  vg.moveTo(-hw, 0); vg.lineTo(-hw * 0.35, -wMid); vg.lineTo(hw * 0.60, -wMid * 0.80); vg.lineTo(hw, 0)
  vg.closePath(); vg.fill()
  -- Ink border
  vg.setStrokeColor(pal.ink)
  vg.setLineWidth(2.3)
  vg.beginPath()
  vg.moveTo(-hw, 0); vg.lineTo(-hw * 0.35, -wMid); vg.lineTo(hw * 0.60, -wMid * 0.80)
  vg.lineTo(hw, 0); vg.lineTo(hw * 0.55, wMid * 0.85); vg.lineTo(-hw * 0.45, wMid)
  vg.closePath(); vg.stroke()

  if not isVuln and heat > 0.15 then
    vg.setStrokeColor(heat > 0.72 and pal.core or pal.glow)
    vg.setLineWidth(1.3)
    vg.beginPath(); vg.moveTo(-hw * 0.65, 0); vg.lineTo(hw * 0.65, 0); vg.stroke()
  end
  vg.pop()
end

local function drawArticulatedArms(e, bob, fc, isVuln, isEnraged, isP3, isWindup, splitPx, overrideGauntlets)
  local gauntlets = overrideGauntlets or e.gauntlets or DEFAULT_GAUNTLETS
  local pal = selectPalette(isVuln, isEnraged, isP3)
  local isImpacting = (overrideGauntlets == nil) and ((e.impactTimer or 0) > 0)
  local impSkill = e.impactSkill
  local impProg = isImpacting and clamp01((e.impactTimer or 0) / max(1, e.impactMaxTimer or 18)) or 0

  for sIdx = 1, 2 do
    local isLeft = (sIdx == 1)
    local g = isLeft and gauntlets.left or gauntlets.right
    if g then
      local sign = isLeft and -1 or 1
      local liftY = g.lift or 0
      local grip = clamp01((g.grip ~= nil) and g.grip or (isWindup and 0.9 or 0.18))
      local heat = clamp01((g.heat ~= nil) and g.heat or (isVuln and 0 or (isP3 and 0.9 or (isEnraged and 0.6 or 0.3))))

      local shX = sign * (38 + splitPx)
      local shY = -20 + bob
      local gx = g.x or (sign * 66)
      local gy = (g.y or 4) + bob - liftY
      local wristX = gx
      local wristY = gy - 26

      -- Elbow joint bent smoothly outward
      local elX = (shX + wristX) * 0.5 + sign * 18
      local elY = (shY + wristY) * 0.5 - 6

      -- 1. Incandescent magma tendon chains linking Shoulder -> Elbow -> Wrist
      if not isVuln then
        vg.setStrokeColor(pal.seam)
        vg.setLineWidth(4.0 + heat * 1.4)
        vg.beginPath()
        vg.moveTo(shX, shY); vg.lineTo(elX, elY); vg.lineTo(wristX, wristY)
        vg.stroke()

        vg.setStrokeColor(heat > 0.78 and pal.hot or pal.glow)
        vg.setLineWidth(2.0 + heat * 0.8)
        vg.beginPath()
        vg.moveTo(shX, shY); vg.lineTo(elX, elY); vg.lineTo(wristX, wristY)
        vg.stroke()
      else
        vg.setStrokeColor(pal.seam)
        vg.setLineWidth(2.4)
        vg.beginPath()
        vg.moveTo(shX, shY); vg.lineTo(elX, elY); vg.lineTo(wristX, wristY)
        vg.stroke()
      end

      -- 2. Two articulated floating basalt rock segments (humerus + forearm link)
      drawBoneSegment(shX, shY, elX, elY, 7.5, pal, isVuln, heat)
      drawBoneSegment(elX, elY, wristX, wristY, 6.2, pal, isVuln, heat)

      -- 3. Impact dust/flash burst around striking gauntlet during impact follow-through
      local strikeThis = isImpacting and (
        (impSkill == "EPICENTER_SURGE") or (impSkill == "FISSURE_SLAM") or (impSkill == "CHARGE_STOP")
        or (impSkill == "TECTONIC_SLAM" and ((e.impactHand or 1) >= 0) ~= isLeft)
      )
      if strikeThis and impProg > 0.08 then
        local flashR = 26 + (1 - impProg) * 34
        G_IMPACT_FLASH_DYN.colors[1][4] = 0.78 * impProg
        G_IMPACT_FLASH_DYN.colors[2][4] = 0.50 * impProg
        G_IMPACT_FLASH_DYN.colors[3][4] = 0
        vg.setFillGradient(setRad(G_IMPACT_FLASH_DYN, gx, gy + 18, 2, gx, gy + 18, flashR))
        vg.fillEllipse(gx, gy + 18, flashR, flashR * 0.52, 0, 20)
        vg.setFillGradient(nil)
      end

      -- 4. Sculpted Basalt Gauntlet & 4 articulated 2-phalanx fingers
      vg.push()
      vg.translate(gx, gy)
      vg.rotate(g.rot or 0)

      -- Forearm shaded left
      vg.setFillColor(pal.dark)
      vg.beginPath()
      vg.moveTo(0, -30); vg.lineTo(sign * -20, -20); vg.lineTo(sign * -18, 8); vg.lineTo(0, 14)
      vg.closePath(); vg.fill()
      -- Forearm lit right
      vg.setFillColor(pal.light)
      vg.beginPath()
      vg.moveTo(0, -30); vg.lineTo(sign * 20, -20); vg.lineTo(sign * 18, 8); vg.lineTo(0, 14)
      vg.closePath(); vg.fill()
      -- Outer elbow spur
      vg.setFillColor(pal.mid)
      vg.beginPath()
      vg.moveTo(sign * -6, -32); vg.lineTo(sign * -23, -24); vg.lineTo(sign * -12, -18)
      vg.closePath(); vg.fill()
      vg.setStrokeColor(pal.ink)
      vg.setLineWidth(2.2)
      vg.stroke()
      -- Central keel
      vg.setFillColor(pal.mid)
      vg.beginPath()
      vg.moveTo(0, -30); vg.lineTo(sign * -9, -12); vg.lineTo(0, 14); vg.lineTo(sign * 9, -12)
      vg.closePath(); vg.fill()
      -- Heavy dark ink perimeter
      vg.setStrokeColor(pal.ink)
      vg.setLineWidth(2.6)
      vg.beginPath()
      vg.moveTo(0, -30); vg.lineTo(sign * -20, -20); vg.lineTo(sign * -18, 8)
      vg.lineTo(0, 14); vg.lineTo(sign * 18, 8); vg.lineTo(sign * 20, -20)
      vg.closePath(); vg.stroke()

      -- Internal forearm magma vein
      if not isVuln then
        local armPulse = sin(fc * 0.15 + (isLeft and 0 or 2)) * 0.5
        vg.setStrokeColor(heat > 0.72 and pal.hot or pal.glow)
        vg.setLineWidth(2.0 + armPulse * 0.5)
        vg.beginPath(); vg.moveTo(0, -22); vg.lineTo(sign * 6, -12); vg.lineTo(sign * 2, 4); vg.stroke()
        vg.setStrokeColor(pal.core)
        vg.setLineWidth(0.95)
        vg.stroke()
      end

      -- Runic palm & knuckle cracks
      vg.setFillColor(pal.dark)
      vg.fillEllipse(0, 12, 13, 7, 0, 18)
      vg.setStrokeColor(pal.ink)
      vg.setLineWidth(2.2)
      vg.strokeEllipse(0, 12, 13, 7, 0, 18)

      if not isVuln then
        vg.setStrokeColor(grip > 0.65 and pal.core or pal.glow)
        vg.setLineWidth(grip > 0.65 and 2.6 or 1.6)
        vg.beginPath()
        vg.moveTo(sign * -12, 11); vg.lineTo(sign * -4, 14); vg.lineTo(sign * 4, 13); vg.lineTo(sign * 12, 11)
        vg.stroke()
      end

      -- Four articulated 2-phalanx stone fingers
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
        vg.setFillColor(pal.mid)
        vg.setStrokeColor(pal.ink)
        vg.setLineWidth(2.0)
        vg.beginPath()
        vg.moveTo(fBaseX - f.thick * 0.5, fBaseY); vg.lineTo(fBaseX + f.thick * 0.5, fBaseY)
        vg.lineTo(jx + f.thick * 0.4, jy); vg.lineTo(jx - f.thick * 0.4, jy)
        vg.closePath(); vg.fill(); vg.stroke()

        if not isVuln and (heat > 0.55 or isEnraged or isP3 or isWindup) then
          vg.setFillColor(pal.hot)
          vg.fillCircle(jx, jy, 1.5, 8)
        end

        -- Distal obsidian claw
        vg.setFillColor(pal.dark)
        vg.setStrokeColor(pal.ink)
        vg.setLineWidth(1.9)
        vg.beginPath()
        vg.moveTo(jx - f.thick * 0.35, jy); vg.lineTo(jx + f.thick * 0.35, jy)
        vg.lineTo(tipX, tipY)
        vg.closePath(); vg.fill(); vg.stroke()

        if not isVuln and (heat > 0.65 or isP3 or grip > 0.6) then
          vg.setFillColor((isP3 or grip > 0.8) and pal.core or pal.glow)
          vg.fillCircle(tipX, tipY, 1.8, 8)
        end
      end

      vg.pop()
    end
  end
end

-- ============================================================================
-- 11. 4-Act Spawn Intro Cinematic
-- ============================================================================
local function drawMonolithSpawnIntro(e, fc)
  local introMax = e.introDuration or 300
  local progress = clamp01(1 - ((e.introTimer or 0) / max(1, introMax)))
  local R = e.radius or 48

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

  if progress < 0.55 then
    local act2Prog = (progress - 0.25) / 0.30
    local easeRise = sin(act2Prog * PI * 0.5)
    local riseY = (1 - easeRise) * 160

    for r = 0, 6 do
      local rProg = (fc * 0.045 + r / 7) % 1
      local rAng = r * 0.95 - 1.4
      local rDist = 30 + r * 14
      local rx = cos(rAng) * rDist
      local ry = CALDERA_Y - (sin(rProg * PI) * 95) + ((r % 2 == 0) and 8 or -8)
      local rr = max(1.5, 5.5 * (1 - rProg * 0.4))
      vg.setFillColor("#1a2026")
      vg.fillCircle(rx, ry, rr, 10)
      vg.setStrokeColor("#0b0d12")
      vg.setLineWidth(1.6)
      vg.strokeCircle(rx, ry, rr, 10)
    end

    vg.clip(function()
      vg.fillRect(-300, -380, 600, 380 + CALDERA_Y)
      vg.fillEllipse(0, CALDERA_Y, R * 1.85, (R * 1.85) * 0.42, 0, 32)
    end, function()
      vg.push()
      vg.translate(0, riseY)
      drawMegalithBody(e, 0, fc, false, false, false, 0)
      drawAbyssalCore(e, 0, fc, false, false, false, false, false)
      drawArticulatedArms(e, 0, fc, false, false, false, false, 0, GAUNTLETS_RISE)
      vg.pop()
    end)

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

  if progress < 0.80 then
    local act3Prog = (progress - 0.55) / 0.25
    local bob = sin(fc * 0.08) * 3.5

    drawShadow(e, bob, false, false, false)
    drawFloatingPlatesPass(e, bob, fc, false, false, false, false, (1 - act3Prog) * 70, "behind")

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

          vg.setFillColor("#151a21")
          vg.fillCircle(ox, oy, orad, 18)
          vg.setStrokeColor("#0b0d12")
          vg.setLineWidth(2.4)
          vg.strokeCircle(ox, oy, orad, 18)
          vg.setFillColor("#f39c12")
          vg.fillCircle(ox, oy, orad * 0.48, 14)
        end
      end
    end

    drawMegalithBody(e, bob, fc, false, false, false, 0)
    drawAbyssalCore(e, bob, fc, false, false, false, true, false)
    drawFloatingPlatesPass(e, bob, fc, false, false, false, false, (1 - act3Prog) * 70, "front")

    local sway = sin(fc * 0.1) * 3
    GAUNTLETS_READY.left.y = -2 + sway
    GAUNTLETS_READY.right.y = -2 - sway
    drawArticulatedArms(e, bob, fc, false, false, false, false, 0, GAUNTLETS_READY)
    return
  end

  local act4Prog = (progress - 0.80) / 0.20
  local bob = sin(fc * 0.08) * 3

  drawShadow(e, bob, false, false, false)
  drawFloatingPlatesPass(e, bob, fc, false, false, false, false, 0, "behind")
  drawLitocistos(e, bob, fc, false, false)
  drawMegalithBody(e, bob, fc, false, false, false, 0)
  drawAbyssalCore(e, bob, fc, false, false, false, false, act4Prog < 0.65)
  drawFloatingPlatesPass(e, bob, fc, false, false, false, false, 0, "front")

  local gY, gRot = -2, 0.15
  if act4Prog < 0.65 then
    local liftProg = act4Prog / 0.65
    local smoothLift = sin(liftProg * PI * 0.5)
    gY = -2 - smoothLift * 74
    gRot = 0.15 + smoothLift * 0.45
  elseif act4Prog < 0.85 then
    local slamProg = (act4Prog - 0.65) / 0.20
    local accelSlam = slamProg * slamProg
    gY = -76 + accelSlam * 110
    gRot = 0.60 - slamProg * 0.75
  else
    local reboundProg = (act4Prog - 0.85) / 0.15
    local reboundEase = sin(reboundProg * PI * 0.5)
    gY = 34 - reboundEase * 36
    gRot = -0.15 + reboundEase * 0.30
  end

  GAUNTLETS_SLAM.left.y = gY
  GAUNTLETS_SLAM.left.rot = -gRot
  GAUNTLETS_SLAM.right.y = gY
  GAUNTLETS_SLAM.right.rot = gRot
  drawArticulatedArms(e, bob, fc, false, false, false, false, 0, GAUNTLETS_SLAM)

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
    vg.pop()
  end
end

-- ============================================================================
-- 12. Master Entry Point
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
  local isWindup = (st:sub(1, 6) == "WINDUP")
  local isChanneling = (st == "CHANNELING_SIPHON")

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
  local splitPx = splitVal * 4.5

  -- World-space overlays ONLY when rendering inside a real world (clean shadow buffer & dossier preview!)
  if world ~= nil then
    drawMeltTrail(e, fc)
    drawThermalVents(e, fc)
    drawTelegraphsAndZones(e, fc)
    drawTectonicCharge(e, fc)
    drawLitocistos(e, bob, fc, isEnraged, isP3)
  end

  -- Facing-oriented Colossus body with procedural rig transforms
  vg.push()
  vg.scale(e.facing or 1, 1)

  if isWindup or isChanneling then
    local jx = sin(fc * 1.7) * 1.2
    local jy = cos(fc * 2.1) * 0.9
    vg.translate(jx, jy)
  end

  if pc and morph > 0.1 and morph < 0.9 then
    local quake = sin(fc * 0.4) * 2.0 * (1 - abs(morph - 0.5) * 2)
    vg.translate(quake, 0)
  end

  if world ~= nil then
    drawShadow(e, bob, isVuln, isEnraged, isP3)
  end

  -- Rig squash/stretch (pivot at base y=34) & dynamic lean (pivot at lower torso y=18)
  local sqX = e.bodySquashX or 1.0
  local sqY = e.bodySquashY or 1.0
  local lean = e.bodyLean or 0
  if sqX ~= 1.0 or sqY ~= 1.0 then
    vg.translate(0, 34)
    vg.scale(sqX, sqY)
    vg.translate(0, -34)
  end
  if lean ~= 0 then
    vg.translate(0, 18)
    vg.rotate(lean)
    vg.translate(0, -18)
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

  -- 2-pass depth-sorted plates & articulated basalt body
  drawFloatingPlatesPass(e, bob, fc, isVuln, isEnraged, isP3, isWindup, 0, "behind")
  drawMegalithBody(e, bob, fc, isVuln, isEnraged, isP3, splitPx)
  drawAbyssalCore(e, bob, fc, isVuln, isEnraged, isP3, isChanneling, isWindup)
  drawArticulatedArms(e, bob, fc, isVuln, isEnraged, isP3, isWindup, splitPx, nil)
  drawFloatingPlatesPass(e, bob, fc, isVuln, isEnraged, isP3, isWindup, 0, "front")

  vg.pop()
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

return M
