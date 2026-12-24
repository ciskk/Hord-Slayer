-- Boss 2: Ignis Lithos, o Monólito Abissal — Shared Constants, Palettes, Pre-compiled Gradients & Scratch Polygons
-- Zero-GC module extracted from abyssalMonolithRenderer.lua (Fase 0).

local vg = require("src.render.vg")

local M = {}

local max = math.max

-- Shared geometry & combat telegraph constants
M.ORBITAL_DIST_DEFAULT = 114
M.CROSS_NODES_PER_ARM = 5
M.CROSS_NODE_SPACING = 52
M.CROSS_NODE_RADIUS = 32
M.CHARGE_RADIUS = 58
M.CALDERA_Y = 54
M.WAIST_Y = 14
M.ARM_L1 = 36
M.ARM_L2 = 38

-- Pre-allocated dash patterns
M.DASH_VENT = { 6, 5 }
M.DASH_SAFE = { 9, 6 }
M.DASH_WHIRL = { 10, 6 }
M.DASH_SALVO = { 8, 5 }
M.DASH_CROSS = { 12, 6 }
M.DASH_CHARGE = { 12, 8 }
M.DASH_TETHER = { 5, 4 }
M.DASH_CLAP_SAFE = { 10, 8 }
M.DASH_CATACLYSM = { 12, 7 }
M.DASH_PILLAR_RES = { 8, 6 }

-- Phase palettes (Ignis Lithos colors: dark obsidian/basalt + fiery magma strictly inside cracks/eye!)
M.PALS = {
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

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

M.makeLinDesc = makeLinDesc
M.makeRadDesc = makeRadDesc
M.makeDynRadDesc = makeDynRadDesc
M.setLin = setLin
M.setRad = setRad
M.clamp01 = clamp01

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
M.GRADS = {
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

M.SHARED = {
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

function M.selectPalette(isVuln, isEnraged, isP3)
  if isVuln then return M.PALS.vuln, M.GRADS.vuln end
  if isP3 then return M.PALS.p3, M.GRADS.p3 end
  if isEnraged then return M.PALS.p2, M.GRADS.p2 end
  return M.PALS.p1, M.GRADS.p1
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

M.tracePoly = tracePoly

function M.drawSculptedSlab(pts, gradDesc, gx0, gy0, gx1, gy1, pal, lw, rimIdxA, rimIdxB, aoDx, aoDy)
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
M.POLY = {
  PELVIS_TOP  = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  PELVIS_MID  = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  PELVIS_TIP  = { 0, 0, 0, 0, 0, 0, 0, 0 },
  SLAB        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  QUAD        = { 0, 0, 0, 0, 0, 0, 0, 0 },
  HEAD_L      = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  HEAD_R      = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  PAULDRON    = { 0, 0, 0, 0, 0, 0, 0, 0 },
  PIL_L       = { 0, 0, 0, 0, 0, 0, 0, 0 },
  PIL_R       = { 0, 0, 0, 0, 0, 0, 0, 0 },
  PIL_CAP     = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
}

return M
