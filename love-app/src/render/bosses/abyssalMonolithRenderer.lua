-- Boss 2: Ignis Lithos, o Monólito Abissal — Redesigned Neo-Arcana / Volcanic Basalt Renderer
-- Reference silhouette: pointed obelisk head w/ vertical slit & cyclopean eye, high twin-crested pauldrons,
-- V-shaped crossed diagonal-slab torso, articulated waist & floating diamond pelvis, wide-set 2-bone IK arms.
-- Volumetric 3-stop directional stone gradients, overlap AO, magma bounce-light, specular bevels & P1->P2->P3 morph.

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
local PI = math.pi
local TAU = PI * 2

local ORBITAL_DIST_DEFAULT = 114
local CROSS_NODES_PER_ARM = 5
local CROSS_NODE_SPACING = 52
local CROSS_NODE_RADIUS = 32
local CHARGE_RADIUS = 58
local CALDERA_Y = 54
local WAIST_Y = 14
local ARM_L1 = 36
local ARM_L2 = 38

-- Read-only defaults for minimal callers (Bestiary, unit tests, shadow buffer)
local DEFAULT_PLATES = {
  { angleOffset = 0.78, dist = 108, baseDist = 108, size = 19, wobblePhase = 0 },
  { angleOffset = 2.35, dist = 108, baseDist = 108, size = 18, wobblePhase = 1.5 },
  { angleOffset = 3.92, dist = 108, baseDist = 108, size = 20, wobblePhase = 3.0 },
  { angleOffset = 5.49, dist = 108, baseDist = 108, size = 18, wobblePhase = 4.5 },
}

local DEFAULT_SHARDS = { 0.35, 1.92, 3.49, 5.06 }

local DEFAULT_GAUNTLETS = {
  left  = { x = -80, y = 26, lift = 0, rot = 0.08,  grip = 0.18, heat = 0.3 },
  right = { x = 80,  y = 26, lift = 0, rot = -0.08, grip = 0.18, heat = 0.3 },
}

local GAUNTLETS_RISE = {
  left  = { x = -82, y = 20, lift = 0, rot = -0.25, grip = 0.30, heat = 0.7 },
  right = { x = 82,  y = 20, lift = 0, rot = 0.25,  grip = 0.30, heat = 0.7 },
}

local GAUNTLETS_READY = {
  left  = { x = -80, y = 26, lift = 0, rot = 0.08,  grip = 0.22, heat = 0.6 },
  right = { x = 80,  y = 26, lift = 0, rot = -0.08, grip = 0.22, heat = 0.6 },
}

local GAUNTLETS_SLAM = {
  left  = { x = -78, y = 26, lift = 0, rot = 0.18,  grip = 0.92, heat = 0.95 },
  right = { x = 78,  y = 26, lift = 0, rot = -0.18, grip = 0.92, heat = 0.95 },
}

local ORBIT_ROCKS = {
  { off = 0.35, dist = 34, yBase = 58, r = 4.4, speed = 0.022 },
  { off = 2.10, dist = 42, yBase = 62, r = 3.6, speed = -0.019 },
  { off = 3.85, dist = 30, yBase = 66, r = 5.0, speed = 0.020 },
  { off = 5.30, dist = 44, yBase = 54, r = 3.2, speed = 0.025 },
}

local FINGER_DEFS = {
  { baseX = -9.5, baseY = 9,  baseAng = -0.52, p1Len = 8,  p2Len = 7, thick = 4.2 },
  { baseX = -3.0, baseY = 11, baseAng = -0.15, p1Len = 10, p2Len = 9, thick = 4.4 },
  { baseX =  3.8, baseY = 11, baseAng =  0.12, p1Len = 10, p2Len = 9, thick = 4.3 },
  { baseX = 10.0, baseY = 8,  baseAng =  0.46, p1Len = 8,  p2Len = 7, thick = 4.0 },
}

local DASH_VENT = { 6, 5 }
local DASH_SAFE = { 9, 6 }
local DASH_WHIRL = { 10, 6 }
local DASH_SALVO = { 8, 5 }
local DASH_CROSS = { 12, 6 }
local DASH_CHARGE = { 12, 8 }
local DASH_TETHER = { 5, 4 }
local DASH_CLAP_SAFE = { 10, 8 }
local DASH_CATACLYSM = { 12, 7 }
local DASH_PILLAR_RES = { 8, 6 }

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

-- Phase palettes (Ignis Lithos colors: dark obsidian/basalt + fiery magma strictly inside cracks/eye!)
local PALS = {
  vuln = {
    key = "vuln",
    ink = "#0a0d12", dark = "#171c22", mid = "#2d3640", light = "#485460", rim = "#6e7e8c",
    ao = "rgba(5, 7, 10, 0.52)", seam = "#28323c", glow = "#4f6272", hot = "#9eb2c2", core = "#d8e4ee",
    bounce = "rgba(110, 130, 148, 0.16)",
  },
  p1 = {
    key = "p1",
    ink = "#090b0f", dark = "#141920", mid = "#262e38", light = "#475464", rim = "#7d8fa1",
    ao = "rgba(5, 4, 6, 0.62)", seam = "#c04b12", glow = "#f39c12", hot = "#ffd272", core = "#fff7d6",
    bounce = "rgba(243, 140, 32, 0.24)",
  },
  p2 = {
    key = "p2",
    ink = "#0d080a", dark = "#1a1012", mid = "#331f21", light = "#5e3b38", rim = "#a6756a",
    ao = "rgba(8, 3, 5, 0.66)", seam = "#c0392b", glow = "#ff6b2b", hot = "#ffca6e", core = "#fff2c6",
    bounce = "rgba(255, 102, 36, 0.30)",
  },
  p3 = {
    key = "p3",
    ink = "#100507", dark = "#1a070a", mid = "#3a1218", light = "#6e242b", rim = "#cf6a68",
    ao = "rgba(10, 2, 4, 0.70)", seam = "#ff1744", glow = "#ff5e2b", hot = "#ffbf66", core = "#ffffff",
    bounce = "rgba(255, 72, 42, 0.38)",
  },
}

-- Reusable pre-compiled gradient builders (zero per-frame alloc)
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

local function buildPhaseGrads(litA, litB, litC, midA, midB, midC, shA, shB, shC, headLA, headLB, headRA, headRB, eyeStops, bounceStops, orbStops, cavStops)
  return {
    lit    = makeLinDesc(vg.compileStops({ { 0.0, litA }, { 0.48, litB }, { 1.0, litC } })),
    mid    = makeLinDesc(vg.compileStops({ { 0.0, midA }, { 0.52, midB }, { 1.0, midC } })),
    shade  = makeLinDesc(vg.compileStops({ { 0.0, shA  }, { 0.55, shB  }, { 1.0, shC  } })),
    headL  = makeLinDesc(vg.compileStops({ { 0.0, headLA }, { 0.55, headLB }, { 1.0, midC } })),
    headR  = makeLinDesc(vg.compileStops({ { 0.0, headRA }, { 0.55, headRB }, { 1.0, shC  } })),
    eye    = makeRadDesc(vg.compileStops(eyeStops)),
    bounce = makeRadDesc(vg.compileStops(bounceStops)),
    orb    = makeRadDesc(vg.compileStops(orbStops)),
    cavity = makeLinDesc(vg.compileStops(cavStops)),
  }
end

-- All volumetric gradients grouped by phase (low local count, zero per-frame alloc)
local GRADS = {
  vuln = buildPhaseGrads(
    "#53606d", "#343e48", "#1e242b",
    "#3a4550", "#262f38", "#151a20",
    "#262f38", "#181d24", "#0e1116",
    "#5b6978", "#323c46", "#2c353f", "#181e24",
    { { 0.0, "#8fa0b0" }, { 0.48, "#475563" }, { 0.85, "#1d242c" }, { 1.0, "rgba(10, 12, 16, 0)" } },
    { { 0.0, "rgba(110, 132, 152, 0.22)" }, { 1.0, "rgba(20, 26, 32, 0)" } },
    { { 0.0, "#c8d6e5" }, { 0.5, "#6b7c8c" }, { 1.0, "#242c35" } },
    { { 0.0, "#4a5a68" }, { 0.5, "#28323c" }, { 1.0, "#12171c" } }
  ),
  p1 = buildPhaseGrads(
    "#69798a", "#424e5c", "#202730",
    "#475361", "#262e38", "#13171e",
    "#2e3742", "#1a2029", "#0c0f14",
    "#788a9c", "#404b59", "#353e4a", "#181e26",
    { { 0.0, "#fff8d6" }, { 0.30, "#ffd166" }, { 0.68, "#e67e22" }, { 1.0, "rgba(192, 75, 18, 0)" } },
    { { 0.0, "rgba(255, 178, 72, 0.38)" }, { 0.55, "rgba(218, 92, 22, 0.16)" }, { 1.0, "rgba(180, 60, 10, 0)" } },
    { { 0.0, "#fff8d6" }, { 0.42, "#f39c12" }, { 1.0, "#a93d08" } },
    { { 0.0, "#ffeaa0" }, { 0.48, "#e67e22" }, { 1.0, "#75260a" } }
  ),
  p2 = buildPhaseGrads(
    "#8f6359", "#593836", "#261618",
    "#5c3a39", "#331f21", "#180e10",
    "#3d2324", "#211214", "#10080a",
    "#9c6f64", "#5c3936", "#452829", "#1d1012",
    { { 0.0, "#fff6cc" }, { 0.28, "#ffbe55" }, { 0.68, "#e84a20" }, { 1.0, "rgba(192, 57, 43, 0)" } },
    { { 0.0, "rgba(255, 128, 48, 0.46)" }, { 0.55, "rgba(208, 52, 24, 0.22)" }, { 1.0, "rgba(140, 20, 12, 0)" } },
    { { 0.0, "#fff0c4" }, { 0.42, "#ff793f" }, { 1.0, "#a6221c" } },
    { { 0.0, "#fff0b3" }, { 0.48, "#f36820" }, { 1.0, "#7a140e" } }
  ),
  p3 = buildPhaseGrads(
    "#b55353", "#6e242b", "#2a0c10",
    "#75282e", "#3d1218", "#1a070a",
    "#4c171d", "#240a0e", "#120406",
    "#c96260", "#72262d", "#541920", "#1e080c",
    { { 0.0, "#ffffff" }, { 0.26, "#ffd278" }, { 0.64, "#ff3b2f" }, { 1.0, "rgba(160, 12, 20, 0)" } },
    { { 0.0, "rgba(255, 108, 60, 0.56)" }, { 0.55, "rgba(255, 32, 42, 0.26)" }, { 1.0, "rgba(150, 8, 18, 0)" } },
    { { 0.0, "#ffffff" }, { 0.40, "#ff9f43" }, { 1.0, "#8f0e1a" } },
    { { 0.0, "#ffffff" }, { 0.42, "#ffb347" }, { 1.0, "#c81822" } }
  ),
}

local SHARED = {
  shadowPenumbra = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(8, 5, 4, 0.78)" }, { 0.55, "rgba(14, 8, 6, 0.40)" }, { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  shadowContact = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(0, 0, 0, 0.90)" }, { 0.80, "rgba(8, 4, 2, 0.45)" }, { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  shadowHeatP2 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(230, 110, 26, 0.30)" }, { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  shadowHeatP3 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 65, 36, 0.42)" }, { 0.55, "rgba(200, 32, 18, 0.16)" }, { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  meltTrailDyn = makeDynRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 224, 130, 0.72)" }, { 0.35, "rgba(243, 110, 24, 0.58)" },
    { 0.75, "rgba(90, 20, 12, 0.36)" },   { 1.00, "rgba(18, 8, 6, 0)" },
  })),
  thermalVent = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(241, 196, 15, 0.42)" }, { 0.50, "rgba(230, 126, 34, 0.22)" }, { 1.00, "rgba(180, 60, 0, 0)" },
  })),
  surgeSafe = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(220, 208, 184, 0.16)" }, { 0.65, "rgba(170, 158, 140, 0.08)" }, { 1.00, "rgba(90, 82, 74, 0)" },
  })),
  salvoBeam = makeLinDesc(vg.compileStops({
    { 0.00, "rgba(255, 118, 52, 0.85)" }, { 0.65, "rgba(230, 126, 34, 0.50)" }, { 1.00, "rgba(241, 196, 15, 0.06)" },
  })),
  ejectTrail = makeLinDesc(vg.compileStops({
    { 0.00, "rgba(230, 126, 34, 0)" }, { 1.00, "rgba(248, 196, 83, 0.88)" },
  })),
  introCalderaDyn = makeDynRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 245, 200, 0.90)" }, { 0.25, "rgba(243, 156, 18, 0.85)" },
    { 0.65, "rgba(211, 84, 0, 0.65)" },   { 0.92, "rgba(39, 12, 6, 0.80)" },
    { 1.00, "rgba(10, 4, 2, 0)" },
  })),
  epicenterDyn = makeDynRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 92, 36, 0.36)" }, { 0.55, "rgba(140, 32, 16, 0.26)" },
    { 0.88, "rgba(28, 10, 8, 0.18)" },  { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  morphP2 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 159, 67, 0.45)" }, { 0.65, "rgba(230, 110, 26, 0.18)" }, { 1.00, "rgba(230, 110, 26, 0)" },
  })),
  morphP3 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 71, 48, 0.50)" }, { 0.65, "rgba(214, 24, 44, 0.20)" }, { 1.00, "rgba(214, 24, 44, 0)" },
  })),
  impactFlashDyn = makeDynRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 246, 204, 0.92)" }, { 0.45, "rgba(243, 156, 18, 0.56)" }, { 1.00, "rgba(180, 60, 12, 0)" },
  })),
  cataclysmHalo = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 248, 204, 0.62)" }, { 0.40, "rgba(255, 162, 52, 0.36)" },
    { 0.78, "rgba(218, 48, 28, 0.14)" },   { 1.00, "rgba(120, 12, 16, 0)" },
  })),
}

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

local function selectPalette(isVuln, isEnraged, isP3)
  if isVuln then return PALS.vuln, GRADS.vuln end
  if isP3 then return PALS.p3, GRADS.p3 end
  if isEnraged then return PALS.p2, GRADS.p2 end
  return PALS.p1, GRADS.p1
end

-- Analytic 2-bone IK solver with outward pole target (same proven math as kragdor.lua)
local function solveElbowToward(sx, sy, hx, hy, l1, l2, poleX, poleY)
  local dx = hx - sx
  local dy = hy - sy
  local dRaw = sqrt(dx * dx + dy * dy)
  if dRaw < 1e-4 then return sx + l1 * 0.5, sy + l1 * 0.5 end
  local maxReach = l1 + l2 - 0.5
  local minReach = abs(l1 - l2) + 0.5
  local d = min(maxReach, max(minReach, dRaw))
  local ux, uy = dx / dRaw, dy / dRaw
  local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
  local hSq = l1 * l1 - a * a
  local h = (hSq > 0) and sqrt(hSq) or 0
  local e1x, e1y = sx + ux * a - uy * h, sy + uy * a + ux * h
  local e2x, e2y = sx + ux * a + uy * h, sy + uy * a - ux * h
  local d1 = (e1x - poleX) ^ 2 + (e1y - poleY) ^ 2
  local d2 = (e2x - poleX) ^ 2 + (e2y - poleY) ^ 2
  if d1 <= d2 then return e1x, e1y end
  return e2x, e2y
end

-- Sculpted stone polygon helper: optional AO drop + directional gradient + ink contour + bevel rim
local function tracePoly(pts)
  vg.beginPath()
  vg.moveTo(pts[1], pts[2])
  for i = 3, #pts, 2 do
    vg.lineTo(pts[i], pts[i + 1])
  end
  vg.closePath()
end

local function drawSculptedSlab(pts, gradDesc, gx0, gy0, gx1, gy1, pal, lw, rimIdxA, rimIdxB, aoDx, aoDy)
  if aoDx or aoDy then
    vg.push()
    vg.translate(aoDx or 0, aoDy or 2.6)
    vg.setFillColor(pal.ao)
    tracePoly(pts)
    vg.fill()
    vg.pop()
  end
  vg.setFillGradient(setLin(gradDesc, gx0, gy0, gx1, gy1))
  tracePoly(pts)
  vg.fill()
  vg.setFillGradient(nil)

  if rimIdxA and rimIdxB then
    vg.setStrokeColor(pal.rim)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(pts[rimIdxA], pts[rimIdxA + 1])
    vg.lineTo(pts[rimIdxB], pts[rimIdxB + 1])
    vg.stroke()
  end

  vg.setStrokeColor(pal.ink)
  vg.setLineWidth(lw or 2.4)
  tracePoly(pts)
  vg.stroke()
end

-- Pre-allocated polygon scratch tables (zero per-frame allocations)
local POLY_PELVIS_TOP  = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_PELVIS_MID  = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_PELVIS_TIP  = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_SLAB        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_QUAD        = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_HEAD_L      = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_HEAD_R      = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_PAULDRON    = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_PIL_L       = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_PIL_R       = { 0, 0, 0, 0, 0, 0, 0, 0 }
local POLY_PIL_CAP     = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local LIVE_ORBS_DRAW   = {}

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

-- ============================================================================
-- 1. Ground Shadow, Melt Trail & Thermal Vents (unchanged solid world FX)
-- ============================================================================
local function drawShadow(e, bob, isVuln, isEnraged, isP3)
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

local function drawMeltTrail(e, fc)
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

local function drawThermalVents(e, fc)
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
      vg.setFillColor("#1a2026"); vg.setStrokeColor("#0b0d12"); vg.setLineWidth(2.6)
      vg.beginPath(); vg.moveTo(relX, relY - 12); vg.lineTo(relX + 7, relY - 2); vg.lineTo(relX, relY + 10); vg.lineTo(relX - 7, relY - 2); vg.closePath()
      vg.fill(); vg.stroke()
      vg.setStrokeColor("#f1c40f"); vg.setLineWidth(1.4); vg.stroke()
      vg.setFillColor("#fff4b8"); vg.fillCircle(relX, relY - 2, 3, 12)
    end
  end
end

-- ============================================================================
-- 2. Organic Volcanic Telegraphs, Charge Lane & Litocistos
-- ============================================================================
local function drawTelegraphsAndZones(e, fc)
  local st = e.actionState
  local ex, ey = e.x or 0, e.y or 0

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
    vg.setFillGradient(setRad(SHARED.cataclysmHalo, 0, 0, 8, 0, 0, 74 + progress * 16))
    vg.fillCircle(0, 0, 74 + progress * 16, 36); vg.setFillGradient(nil)
    for b = 0, nBeams - 1 do
      local ang = baseAng + b * (TAU / nBeams)
      local ca, sa = cos(ang), sin(ang)
      vg.setStrokeColor(18 / 255, 6 / 255, 6 / 255, 0.62); vg.setLineWidth(38)
      vg.beginPath(); vg.moveTo(ca * 32, sa * 32); vg.lineTo(ca * bLen, sa * bLen); vg.stroke()
      vg.setStrokeColor(1.0, 118 / 255, 42 / 255, 0.28 + progress * 0.45); vg.setLineWidth(max(4, 30 * progress))
      vg.beginPath(); vg.moveTo(ca * 32, sa * 32); vg.lineTo(ca * bLen, sa * bLen); vg.stroke()
      vg.setStrokeColor(progress > 0.78 and "#fff9dc" or "#ffb347"); vg.setLineWidth(2.2)
      vg.setLineDash(DASH_CATACLYSM)
      vg.beginPath(); vg.moveTo(ca * 32, sa * 32); vg.lineTo(ca * bLen, sa * bLen); vg.stroke()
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
      local x1, y1 = ca * bLen, sa * bLen
      vg.setStrokeColor(255 / 255, 62 / 255, 24 / 255, 0.30); vg.setLineWidth(44)
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      vg.setStrokeColor("#ff4d24"); vg.setLineWidth(24)
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      vg.setStrokeColor("#ffb347"); vg.setLineWidth(12)
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      vg.setStrokeColor("#fff9dc"); vg.setLineWidth(coreW)
      vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y1); vg.stroke()
      -- Sliding magma sparks along beam
      for s = 0, 2 do
        local sf = (fc * 0.065 + s * 0.33 + b * 0.17) % 1
        local sd = 42 + sf * (bLen - 52)
        vg.setFillColor("#fffbe6")
        vg.fillCircle(ca * sd - sa * sin(fc * 0.5 + s * 2) * 5, sa * sd + ca * sin(fc * 0.5 + s * 2) * 5, 3.2, 8)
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
    for sIdx = -1, 1, 2 do
      local sx, sy = sIdx * 86, 14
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

local function drawTectonicCharge(e, fc)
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

local function drawLitocistos(e, bob, fc, isEnraged, isP3)
  local orbitals = e.orbitals
  if not orbitals or #orbitals == 0 then return end
  local pal, gr = selectPalette(false, isEnraged, isP3)
  local coreY = -12 + bob
  local tetherCol = isP3 and "rgba(255, 72, 48, 0.48)"
    or (isEnraged and "rgba(255, 138, 48, 0.42)" or "rgba(230, 126, 34, 0.36)")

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

      vg.push(); vg.translate(ox, oy)
      if (o.hitFlash or 0) > 0 then
        vg.setFillColor("#fff8dc"); vg.fillCircle(0, 0, orad + 2, 16)
      else
        vg.setFillGradient(setLin(gr.mid, -orad, -orad, orad, orad))
        vg.beginPath()
        vg.moveTo(0, -orad - 1); vg.lineTo(orad * 0.88, -orad * 0.42); vg.lineTo(orad * 0.96, orad * 0.46)
        vg.lineTo(0, orad + 1); vg.lineTo(-orad * 0.92, orad * 0.50); vg.lineTo(-orad * 0.84, -orad * 0.48)
        vg.closePath(); vg.fill(); vg.setFillGradient(nil)
        vg.setStrokeColor(pal.ink); vg.setLineWidth(2.6); vg.stroke()
        vg.setStrokeColor(pal.rim); vg.setLineWidth(1.2)
        vg.beginPath(); vg.moveTo(-orad * 0.78, -orad * 0.42); vg.lineTo(0, -orad * 0.90); vg.lineTo(orad * 0.78, -orad * 0.38); vg.stroke()

        local coreR = orad * 0.64
        vg.setFillGradient(setRad(gr.orb, 0, 0, 1, 0, 0, coreR)); vg.fillCircle(0, 0, coreR, 16); vg.setFillGradient(nil)
        vg.setStrokeColor(pal.core); vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(-orad * 0.36, -orad * 0.28); vg.lineTo(0, 0); vg.lineTo(orad * 0.32, orad * 0.36)
        if hpPct < 0.72 then vg.moveTo(0, 0); vg.lineTo(orad * 0.48, -orad * 0.26) end
        if hpPct < 0.42 then vg.moveTo(-orad * 0.10, 0); vg.lineTo(-orad * 0.58, orad * 0.24); vg.moveTo(orad * 0.10, -orad * 0.08); vg.lineTo(-orad * 0.18, -orad * 0.72) end
        vg.stroke()

        vg.setStrokeColor("rgba(12, 10, 14, 0.72)"); vg.setLineWidth(3.0); vg.strokeCircle(0, 0, orad + 4.5, 24)
        if hpPct > 0.005 then
          vg.setStrokeColor((hpPct > 0.50) and "#f1c40f" or ((hpPct > 0.25) and "#ff9f43" or "#ff4757"))
          vg.setLineWidth(2.0); vg.beginPath(); vg.arc(0, 0, orad + 4.5, -PI * 0.5, -PI * 0.5 + TAU * hpPct, false, 28); vg.stroke()
        end
      end
      vg.pop()
    end
  end
end

-- ============================================================================
-- 3. Floating Orbital Runic Blades (sleek frame that NEVER blocks silhouette)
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
-- 4. Reference-Shaped Articulated Monolith Anatomy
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

-- D. Layered diagonal-scale stone arm segment along bone (3 sculpted overlapping slabs!)
local function drawScaledArmSegment(x0, y0, x1, y1, wBase, wTip, sign, pal, gr, isVuln, heat)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 4 then return end
  local ang = atan2(dy, dx)

  vg.push(); vg.translate(x0, y0); vg.rotate(ang)

  -- Internal glowing magma joint core beneath stone plates
  if not isVuln then
    vg.setStrokeColor(pal.seam); vg.setLineWidth(8 + heat * 3)
    vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(len, 0); vg.stroke()
    vg.setStrokeColor(heat > 0.72 and pal.hot or pal.glow); vg.setLineWidth(3.4 + heat * 1.4); vg.stroke()
  else
    vg.setStrokeColor(pal.seam); vg.setLineWidth(6)
    vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(len, 0); vg.stroke()
  end

  -- Three overlapping diagonal basalt armor bands wrapping the arm (reference texture!)
  for k = 0, 2 do
    local t0 = (k / 3) * len - 5
    local t1 = ((k + 1) / 3) * len + 5
    local wk0 = wBase + (wTip - wBase) * (k / 3)
    local wk1 = wBase + (wTip - wBase) * ((k + 1) / 3)
    local skew = sign * 3.6
    POLY_QUAD[1], POLY_QUAD[2] = t0, -wk0
    POLY_QUAD[3], POLY_QUAD[4] = t1, -wk1 + skew * 0.20
    POLY_QUAD[5], POLY_QUAD[6] = t1 - skew, wk1
    POLY_QUAD[7], POLY_QUAD[8] = t0 - skew, wk0
    local gSlab = (k == 0) and gr.lit or ((k == 1) and gr.mid or gr.shade)
    drawSculptedSlab(POLY_QUAD, gSlab, t0, -wk0, t1, wk1, pal, 2.3, 1, 3, 0, 2.4)
    -- Subtle glowing magma seam recessed inside overlapping band edge
    if not isVuln and k < 2 then
      vg.setStrokeColor(heat > 0.70 and pal.hot or pal.glow); vg.setLineWidth(1.3)
      vg.beginPath(); vg.moveTo(t1 - 2, -wk1 * 0.65); vg.lineTo(t1 - skew + 1, wk1 * 0.65); vg.stroke()
    end
  end

  vg.pop()
end

-- E. High Twin-Crested Pauldrons + Wide-Set 2-Bone IK Arms + Heavy Clawed Stone Hands
local function drawLayeredIKArms(e, bob, fc, isVuln, isEnraged, isP3, isWindup, splitPx, shrug, twistX, overrideGauntlets)
  local gauntlets = overrideGauntlets or e.gauntlets or DEFAULT_GAUNTLETS
  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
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

      -- Wide shoulder anchor + wide outward IK pole target (creates bold negative space beside waist!)
      local shX = sign * (46 + splitPx * 0.50) + twistX * 0.25
      local shY = -22 + bob + shrug
      local gx = g.x or (sign * 80)
      local gy = (g.y or 26) + bob - liftY
      local wristX = gx
      local wristY = gy - 12

      local poleX = sign * 126 + twistX * 0.25
      local poleY = -4 + bob + shrug * 0.5
      local elX, elY = solveElbowToward(shX, shY, wristX, wristY, ARM_L1, ARM_L2, poleX, poleY)

      -- 1. Impact burst flash under striking fist
      local strikeThis = isImpacting and (
        (impSkill == "EPICENTER_SURGE") or (impSkill == "FISSURE_SLAM") or (impSkill == "CHARGE_STOP")
        or (impSkill == "TECTONIC_SLAM" and ((e.impactHand or 1) >= 0) ~= isLeft)
      )
      if strikeThis and impProg > 0.08 then
        local flashR = 28 + (1 - impProg) * 34
        local fl = SHARED.impactFlashDyn
        fl.colors[1][4] = 0.80 * impProg; fl.colors[2][4] = 0.52 * impProg; fl.colors[3][4] = 0
        vg.setFillGradient(setRad(fl, gx, gy + 16, 2, gx, gy + 16, flashR))
        vg.fillEllipse(gx, gy + 16, flashR, flashR * 0.52, 0, 20); vg.setFillGradient(nil)
      end

      -- 2. Sculpted upper arm & forearm wrapped in diagonal basalt bands
      drawScaledArmSegment(shX, shY, elX, elY, 15.5, 13.0, sign, pal, gr, isVuln, heat)
      drawScaledArmSegment(elX, elY, wristX, wristY, 13.5, 11.2, -sign, pal, gr, isVuln, heat)

      -- Sculpted hexagonal basalt elbow armor cap centered tightly on joint (zero black offset bump!)
      if not isVuln then
        vg.setFillGradient(setRad(gr.eye, elX, elY, 1, elX, elY, 10.5))
        vg.fillCircle(elX, elY, 10.5, 12); vg.setFillGradient(nil)
      end
      POLY_SLAB[1], POLY_SLAB[2] = elX - 10, elY - 4
      POLY_SLAB[3], POLY_SLAB[4] = elX - 2,  elY - 12
      POLY_SLAB[5], POLY_SLAB[6] = elX + 10, elY - 6
      POLY_SLAB[7], POLY_SLAB[8] = elX + 9,  elY + 7
      POLY_SLAB[9], POLY_SLAB[10] = elX - 4, elY + 11
      drawSculptedSlab(POLY_SLAB, isLeft and gr.lit or gr.mid, elX - 10, elY - 12, elX + 10, elY + 11, pal, 2.2, 1, 3, 0, 2.0)

      -- 3. Iconic High Twin-Crested Stepped Pauldrons rising boldly over shoulders
      -- Outer tall spire blade overlapping upper deltoid cleanly
      POLY_PAULDRON[1], POLY_PAULDRON[2] = shX + sign * 15, shY - 36
      POLY_PAULDRON[3], POLY_PAULDRON[4] = shX + sign * 30, shY + 12
      POLY_PAULDRON[5], POLY_PAULDRON[6] = shX + sign * 6,  shY + 20
      POLY_PAULDRON[7], POLY_PAULDRON[8] = shX - sign * 2,  shY - 12
      drawSculptedSlab(POLY_PAULDRON, isLeft and gr.lit or gr.mid, shX - sign * 2, shY - 36, shX + sign * 30, shY + 20, pal, 2.5, 1, 7, sign * 1.5, 3.0)
      -- Inner stepped crest blade (rises snugly beside obelisk neck!)
      POLY_PAULDRON[1], POLY_PAULDRON[2] = shX + sign * 2,  shY - 35
      POLY_PAULDRON[3], POLY_PAULDRON[4] = shX + sign * 14, shY + 4
      POLY_PAULDRON[5], POLY_PAULDRON[6] = shX - sign * 11, shY + 15
      POLY_PAULDRON[7], POLY_PAULDRON[8] = shX - sign * 14, shY - 16
      drawSculptedSlab(POLY_PAULDRON, isLeft and gr.mid or gr.shade, shX - sign * 14, shY - 35, shX + sign * 14, shY + 15, pal, 2.4, 1, 7, 0, 2.8)
      -- Subtle magma seam recessed between stepped crests
      if not isVuln then
        vg.setStrokeColor(heat > 0.72 and pal.hot or pal.glow); vg.setLineWidth(1.5)
        vg.beginPath(); vg.moveTo(shX + sign * 4, shY - 22); vg.lineTo(shX + sign * 9, shY + 4); vg.stroke()
      end

      -- 4. Massive Clawed Stone Hand (4 thick tapered stone claws with obsidian tips)
      vg.push(); vg.translate(gx, gy); vg.rotate(g.rot or 0)
      -- Palm/backplate wedge
      POLY_QUAD[1], POLY_QUAD[2] = -14, -12
      POLY_QUAD[3], POLY_QUAD[4] = 14, -12
      POLY_QUAD[5], POLY_QUAD[6] = 16, 8
      POLY_QUAD[7], POLY_QUAD[8] = -16, 8
      drawSculptedSlab(POLY_QUAD, isLeft and gr.lit or gr.mid, -16, -12, 16, 8, pal, 2.5, 1, 3, 0, 2.5)
      if not isVuln then
        vg.setStrokeColor(grip > 0.65 and pal.core or pal.glow); vg.setLineWidth(grip > 0.65 and 2.5 or 1.6)
        vg.beginPath(); vg.moveTo(-11, 4); vg.lineTo(0, 7); vg.lineTo(11, 4); vg.stroke()
      end

      for fi = 1, #FINGER_DEFS do
        local f = FINGER_DEFS[fi]
        local bx, by = f.baseX, f.baseY
        local splay = (1 - grip) * (f.baseAng * 0.65)
        local angP1 = f.baseAng + splay + grip * 0.45 * (bx < 0 and 1 or -1)
        local jx = bx + sin(angP1) * f.p1Len
        local jy = by + cos(angP1) * f.p1Len
        local distLen = f.p2Len * (1 - grip * 0.30)
        local tipX = jx + sin(angP1 * 0.7) * distLen
        local tipY = jy + cos(angP1 * 0.7) * distLen

        POLY_QUAD[1], POLY_QUAD[2] = bx - f.thick * 0.5, by
        POLY_QUAD[3], POLY_QUAD[4] = bx + f.thick * 0.5, by
        POLY_QUAD[5], POLY_QUAD[6] = jx + f.thick * 0.38, jy
        POLY_QUAD[7], POLY_QUAD[8] = jx - f.thick * 0.38, jy
        drawSculptedSlab(POLY_QUAD, gr.mid, bx - 3, by, jx + 3, jy, pal, 1.9)

        vg.setFillColor(pal.dark); vg.setStrokeColor(pal.ink); vg.setLineWidth(1.9)
        vg.beginPath()
        vg.moveTo(jx - f.thick * 0.36, jy); vg.lineTo(jx + f.thick * 0.36, jy); vg.lineTo(tipX, tipY)
        vg.closePath(); vg.fill(); vg.stroke()

        if not isVuln and (heat > 0.55 or isEnraged or isP3 or isWindup) then
          vg.setFillColor((isP3 or grip > 0.8) and pal.core or pal.hot)
          vg.fillCircle(tipX, tipY, 1.7, 8)
        end
      end

      vg.pop()
    end
  end

  if isImpacting and impSkill == "SEISMIC_CLAP" and impProg > 0.08 then
    local flashR = 34 + (1 - impProg) * 38
    local fl = SHARED.impactFlashDyn
    fl.colors[1][4] = 0.88 * impProg; fl.colors[2][4] = 0.58 * impProg; fl.colors[3][4] = 0
    vg.setFillGradient(setRad(fl, 0, 16 + bob, 2, 0, 16 + bob, flashR))
    vg.fillCircle(0, 16 + bob, flashR, 24); vg.setFillGradient(nil)
  end
end

-- ============================================================================
-- 5. 4-Act Spawn Intro Cinematic (adapted to new articulated monolith)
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
      drawLayeredIKArms(e, 0, fc, false, false, false, false, 0, 0, 0, GAUNTLETS_RISE)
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
    drawShadow(e, bob, false, false, false)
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
    drawLayeredIKArms(e, bob, fc, false, false, false, false, 0, 0, 0, GAUNTLETS_READY)
    drawFloatingPlatesPass(e, bob, fc, false, false, false, false, (1 - act3Prog) * 65, "front")
    return
  end

  local act4Prog = (progress - 0.80) / 0.20
  local bob = sin(fc * 0.08) * 3
  drawShadow(e, bob, false, false, false)
  drawFloatingPlatesPass(e, bob, fc, false, false, false, false, 0, "behind")
  drawLitocistos(e, bob, fc, false, false)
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
  GAUNTLETS_SLAM.left.y, GAUNTLETS_SLAM.left.rot = gY, gRot
  GAUNTLETS_SLAM.right.y, GAUNTLETS_SLAM.right.rot = gY, -gRot
  drawLayeredIKArms(e, bob, fc, false, false, false, false, 0, 0, 0, GAUNTLETS_SLAM)
  drawFloatingPlatesPass(e, bob, fc, false, false, false, false, 0, "front")
  if act4Prog >= 0.70 then
    local sp = (act4Prog - 0.70) / 0.30
    vg.push(); vg.translate(0, CALDERA_Y); vg.scale(1, 0.42)
    vg.setStrokeColor(1, 234 / 255, 167 / 255, max(0, 1 - sp) * 0.95); vg.setLineWidth(max(1, 7 * (1 - sp * 0.5)))
    vg.strokeCircle(0, 0, sp * 350, 48); vg.pop()
  end
end

-- ============================================================================
-- 5.5 Destructible Basalt Pillars & Pending Telegraphs (World-Space)
-- ============================================================================
local function drawBasaltPillars(e, fc, isEnraged, isP3)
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
      -- Emerging basalt tip
      local h = 16 * prog
      vg.setFillColor(pal.dark); vg.setStrokeColor(pal.ink); vg.setLineWidth(1.8)
      vg.beginPath(); vg.moveTo(px - 10, py + 4); vg.lineTo(px, py - h); vg.lineTo(px + 10, py + 4); vg.closePath()
      vg.fill(); vg.stroke()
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
      vg.setStrokeColor(warnBlink and "#ff4757" or ((resT > 0) and "#fff6cc" or "#e67e22"))
      vg.setLineWidth(2.2)
      vg.beginPath(); vg.arc(px, py + 6, r + 4, -PI * 0.5, -PI * 0.5 + TAU * hpPct, false, 24); vg.stroke()
    end

    -- Sculpted 3D hexagonal basalt column
    if isFlashing then
      vg.setFillColor("#fff2c6"); vg.setStrokeColor("#ff9f43"); vg.setLineWidth(2.4)
      vg.beginPath()
      vg.moveTo(px - r * 0.76, py + 8); vg.lineTo(px - r * 0.68, py - h); vg.lineTo(px, py - h - 10)
      vg.lineTo(px + r * 0.68, py - h); vg.lineTo(px + r * 0.76, py + 8); vg.lineTo(px, py + 16)
      vg.closePath(); vg.fill(); vg.stroke()
    else
      -- Left sunlit face
      POLY_PIL_L[1], POLY_PIL_L[2] = px - r * 0.76, py + 6
      POLY_PIL_L[3], POLY_PIL_L[4] = px - r * 0.66, py - h
      POLY_PIL_L[5], POLY_PIL_L[6] = px + 2,        py - h + 6
      POLY_PIL_L[7], POLY_PIL_L[8] = px + 2,        py + 14
      drawSculptedSlab(POLY_PIL_L, gr.lit, px - r * 0.76, py - h, px + 2, py + 14, pal, 2.4, 1, 3, -1, 2)

      -- Right shaded face
      POLY_PIL_R[1], POLY_PIL_R[2] = px + 2,        py - h + 6
      POLY_PIL_R[3], POLY_PIL_R[4] = px + r * 0.68, py - h - 2
      POLY_PIL_R[5], POLY_PIL_R[6] = px + r * 0.76, py + 6
      POLY_PIL_R[7], POLY_PIL_R[8] = px + 2,        py + 14
      drawSculptedSlab(POLY_PIL_R, gr.shade, px + 2, py - h, px + r * 0.76, py + 14, pal, 2.4)

      -- Chiseled top cap
      POLY_PIL_CAP[1], POLY_PIL_CAP[2] = px - r * 0.66, py - h
      POLY_PIL_CAP[3], POLY_PIL_CAP[4] = px - r * 0.22, py - h - 10
      POLY_PIL_CAP[5], POLY_PIL_CAP[6] = px + r * 0.34, py - h - 9
      POLY_PIL_CAP[7], POLY_PIL_CAP[8] = px + r * 0.68, py - h - 2
      POLY_PIL_CAP[9], POLY_PIL_CAP[10] = px + 2,       py - h + 6
      drawSculptedSlab(POLY_PIL_CAP, gr.mid, px - r * 0.66, py - h - 10, px + r * 0.68, py - h + 6, pal, 2.2, 1, 3)

      -- Glowing vertical magma veins (flare strongly when resonating!)
      local veinW = (resT > 0) and (3.2 + sin(fc * 0.4) * 1.0) or 1.8
      vg.setStrokeColor((resT > 0) and "#fff6cc" or pal.glow); vg.setLineWidth(veinW)
      vg.beginPath()
      vg.moveTo(px - 6, py + 6); vg.lineTo(px - 9, py - h * 0.52); vg.lineTo(px - 3, py - h + 10)
      vg.moveTo(px + 9, py + 4); vg.lineTo(px + 12, py - h * 0.44); vg.lineTo(px + 7, py - h + 12)
      vg.stroke()
    end
  end
end

-- ============================================================================
-- 6. Master Entry Point (Articulated Waist Hierarchy!)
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
    drawMeltTrail(e, fc)
    drawThermalVents(e, fc)
    drawTelegraphsAndZones(e, fc)
    drawTectonicCharge(e, fc)
    drawBasaltPillars(e, fc, isEnraged, isP3)
    drawLitocistos(e, bob, fc, isEnraged, isP3)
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
    drawShadow(e, bob, isVuln, isEnraged, isP3)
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
  drawLayeredIKArms(e, bob, fc, isVuln, isEnraged, isP3, isWindup, splitPx, shrug, twistX, nil)

  vg.pop()

  -- 4. Front orbital runic shards
  drawFloatingPlatesPass(e, bob, fc, isVuln, isEnraged, isP3, isWindup, 0, "front")

  vg.pop()
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

return M
