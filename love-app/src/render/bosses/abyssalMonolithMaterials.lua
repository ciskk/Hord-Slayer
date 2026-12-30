-- Boss 2: Ignis Lithos, o Monólito Abissal — Shared Constants, Palettes, Pre-compiled Gradients & Scratch Polygons
-- Zero-GC module extracted from abyssalMonolithRenderer.lua (Fase 0).

local vg = require("src.render.vg")

local M = {}

local max = math.max
local min = math.min
local sin = math.sin
local cos = math.cos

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

-- Beneficial Thermal Vent palette (emerald-turquoise + antique gold, high contrast vs orange/crimson hazards)
M.VENT_PAL = {
  obsInk    = "#0c0912",
  obsDark   = "#15111c",
  obsMid    = "#241d2e",
  obsLit    = "#3c324a",
  goldDark  = "#99753c",
  goldMid   = "#cfb067",
  goldLit   = "#ecd18c",
  goldSpark = "#fff4bd",
  deep      = "#0f3d36",
  mid       = "#27b896",
  bright    = "#4be8b8",
  core      = "#d4fff0",
}

-- Tectonic fissure palette (aligned with MONOLITH basalt arena in arenas.json)
M.FISSURE_PAL = {
  abyssDeep  = "#08050a",
  abyssMid   = "#180b10",
  crustLit   = "#8c949f",
  crustMid   = "#5d6570",
  crustShade = "#343a44",
  crustDark  = "#1b1f26",
  crustInk   = "#0c0e13",
  crackOuter = "#141118",
  magmaDeep  = "#9c2d10",
  magmaMid   = "#e86418",
  magmaHot   = "#ffb84d",
  magmaCore  = "#fff3cc",
}

-- Phase palettes (legacy basalt keys preserved until Fases 3-6 + new 4-material reliquary keys!)
M.PALS = {
  vuln = {
    key = "vuln",
    ink = "#0a0d12", dark = "#171c22", mid = "#2d3640", light = "#485460", rim = "#6e7e8c",
    ao = "rgba(5, 7, 10, 0.52)", seam = "#28323c", glow = "#4f6272", hot = "#9eb2c2", core = "#d8e4ee",
    bounce = "rgba(110, 130, 148, 0.16)",
    obsInk = "#0a0d12", obsDark = "#14181f", obsMid = "#232a34", obsLit = "#38424f", obsFacet = "#4d5968",
    cavityDark = "#13171d", cavityWarm = "#252c36",
    goldShadow = "#463d32", goldDark = "#635746", goldMid = "#877760", goldLit = "#a8987e", goldHi = "#c7ba9f",
    circuitBase = "#4f463c", circuitGlow = "#665848", circuitHot = "#8a7864", circuitCore = "#b5a694",
    porcelainLit = "#cbc8c2", porcelainMid = "#afa9a0", porcelainShade = "#7d7870", porcelainInk = "#1d2026", jointDark = "#12151a",
    clawDark = "#4f2d22", clawMid = "#754434", clawLit = "#945b47", clawHi = "#b8826e",
    eyeRim = "#2e1d1a", eyeGlow = "#6b3828", eyeHot = "#965842", eyeCore = "#c48d76",
    gemDark = "#2d2320", gemMid = "#573d32", gemLit = "#7c5a4a", gemCore = "#a68572",
  },
  p1 = {
    key = "p1",
    ink = "#090b0f", dark = "#141920", mid = "#262e38", light = "#475464", rim = "#7d8fa1",
    ao = "rgba(5, 4, 6, 0.62)", seam = "#c04b12", glow = "#f39c12", hot = "#ffd272", core = "#fff7d6",
    bounce = "rgba(243, 140, 32, 0.24)",
    obsInk = "#0c0912", obsDark = "#15111c", obsMid = "#241d2e", obsLit = "#3c324a", obsFacet = "#4d405e",
    cavityDark = "#210f0d", cavityWarm = "#4f2519",
    goldShadow = "#6e5128", goldDark = "#99753c", goldMid = "#cfb067", goldLit = "#ecd18c", goldHi = "#fff0bf",
    circuitBase = "#c88636", circuitGlow = "#ff8a24", circuitHot = "#ffc766", circuitCore = "#fff3cc",
    porcelainLit = "#ebe5da", porcelainMid = "#d7cebf", porcelainShade = "#aba090", porcelainInk = "#261e22", jointDark = "#17121b",
    clawDark = "#a8330c", clawMid = "#e86318", clawLit = "#ff9436", clawHi = "#ffd68a",
    eyeRim = "#7a2514", eyeGlow = "#f0681e", eyeHot = "#ffba52", eyeCore = "#fff8e6",
    gemDark = "#782012", gemMid = "#cc4a18", gemLit = "#ff9438", gemCore = "#ffe6a3",
  },
  p2 = {
    key = "p2",
    ink = "#0d080a", dark = "#1a1012", mid = "#331f21", light = "#5e3b38", rim = "#a6756a",
    ao = "rgba(8, 3, 5, 0.66)", seam = "#c0392b", glow = "#ff6b2b", hot = "#ffca6e", core = "#fff2c6",
    bounce = "rgba(255, 102, 36, 0.30)",
    obsInk = "#100912", obsDark = "#160e18", obsMid = "#281b29", obsLit = "#442f3e", obsFacet = "#5c3f4c",
    cavityDark = "#3d120a", cavityWarm = "#8c3012",
    goldShadow = "#7c5522", goldDark = "#b3833a", goldMid = "#e3bc68", goldLit = "#fae098", goldHi = "#fff7d6",
    circuitBase = "#f09c38", circuitGlow = "#ff681c", circuitHot = "#ffd06b", circuitCore = "#fff8dc",
    porcelainLit = "#eee6da", porcelainMid = "#d9cdbe", porcelainShade = "#aa9988", porcelainInk = "#2b1c1f", jointDark = "#1c1218",
    clawDark = "#b82e0a", clawMid = "#f55a14", clawLit = "#ffa83d", clawHi = "#ffe8a3",
    eyeRim = "#9c2210", eyeGlow = "#ff5b1c", eyeHot = "#ffd166", eyeCore = "#ffffff",
    gemDark = "#8f1f0e", gemMid = "#e64a16", gemLit = "#ffa83d", gemCore = "#fff2c2",
  },
  p3 = {
    key = "p3",
    ink = "#100507", dark = "#1a070a", mid = "#3a1218", light = "#6e242b", rim = "#cf6a68",
    ao = "rgba(10, 2, 4, 0.70)", seam = "#ff1744", glow = "#ff5e2b", hot = "#ffbf66", core = "#ffffff",
    bounce = "rgba(255, 72, 42, 0.38)",
    obsInk = "#09050c", obsDark = "#0d0812", obsMid = "#1b1121", obsLit = "#331e2c", obsFacet = "#542a36",
    cavityDark = "#631012", cavityWarm = "#d9341a",
    goldShadow = "#8f5f24", goldDark = "#c9943e", goldMid = "#f2cf78", goldLit = "#ffebaa", goldHi = "#ffffff",
    circuitBase = "#ff7a33", circuitGlow = "#ff3824", circuitHot = "#ffcc66", circuitCore = "#ffffff",
    porcelainLit = "#f2eae0", porcelainMid = "#dcd0c2", porcelainShade = "#a38f82", porcelainInk = "#2e161a", jointDark = "#1a0c12",
    clawDark = "#c4200c", clawMid = "#ff4518", clawLit = "#ffb347", clawHi = "#ffffff",
    eyeRim = "#b8141a", eyeGlow = "#ff3822", eyeHot = "#ffd878", eyeCore = "#ffffff",
    gemDark = "#9e1018", gemMid = "#f53520", gemLit = "#ffb84d", gemCore = "#ffffff",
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

local function attachReliquaryGrads(gr, pal)
  gr.obsLit = makeLinDesc(vg.compileStops({ { 0.0, pal.obsFacet }, { 0.50, pal.obsLit }, { 1.0, pal.obsMid } }))
  gr.obsMid = makeLinDesc(vg.compileStops({ { 0.0, pal.obsLit }, { 0.52, pal.obsMid }, { 1.0, pal.obsDark } }))
  gr.obsShade = makeLinDesc(vg.compileStops({ { 0.0, pal.obsMid }, { 0.55, pal.obsDark }, { 1.0, pal.obsInk } }))
  gr.cavity3D = makeLinDesc(vg.compileStops({ { 0.0, pal.cavityWarm }, { 0.55, pal.cavityDark }, { 1.0, pal.obsInk } }))
  gr.goldTrim = makeLinDesc(vg.compileStops({ { 0.0, pal.goldHi }, { 0.50, pal.goldMid }, { 1.0, pal.goldShadow } }))
  gr.porcelain = makeLinDesc(vg.compileStops({ { 0.0, pal.porcelainLit }, { 0.55, pal.porcelainMid }, { 1.0, pal.porcelainShade } }))
  gr.porcelainShade = makeLinDesc(vg.compileStops({ { 0.0, pal.porcelainMid }, { 1.0, pal.porcelainShade } }))
  gr.clawOrange = makeLinDesc(vg.compileStops({ { 0.0, pal.clawHi }, { 0.48, pal.clawLit }, { 1.0, pal.clawDark } }))
  gr.eyeSlit = makeRadDesc(vg.compileStops({ { 0.0, pal.eyeCore }, { 0.34, pal.eyeHot }, { 0.72, pal.eyeGlow }, { 1.0, pal.eyeRim } }))
  gr.coreGem = makeRadDesc(vg.compileStops({ { 0.0, pal.gemCore }, { 0.48, pal.gemLit }, { 1.0, pal.gemDark } }))
end

attachReliquaryGrads(M.GRADS.vuln, M.PALS.vuln)
attachReliquaryGrads(M.GRADS.p1, M.PALS.p1)
attachReliquaryGrads(M.GRADS.p2, M.PALS.p2)
attachReliquaryGrads(M.GRADS.p3, M.PALS.p3)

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
  meltTrailCool = makeDynRadDesc(vg.compileStops({
    { 0.00, "rgba(168, 46, 20, 0.68)" }, { 0.45, "rgba(74, 22, 24, 0.60)" },
    { 0.80, "rgba(36, 23, 29, 0.44)" },  { 1.00, "rgba(18, 9, 13, 0)" },
  })),
  thermalVent = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(241, 196, 15, 0.42)" }, { 0.50, "rgba(230, 126, 34, 0.22)" }, { 1.00, "rgba(180, 60, 0, 0)" },
  })),
  ventAura = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(75, 232, 184, 0.36)" }, { 0.55, "rgba(39, 184, 150, 0.17)" }, { 1.00, "rgba(15, 61, 54, 0)" },
  })),
  ventCore = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(212, 255, 240, 0.90)" }, { 0.45, "rgba(75, 232, 184, 0.52)" }, { 1.00, "rgba(15, 61, 54, 0)" },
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
  fissureAbyss = makeLinDesc(vg.compileStops({
    { 0.00, "#07040a" }, { 0.55, "#19090d" }, { 0.85, "#6b1f0d" }, { 1.00, "#240a08" },
  })),
  fissureMagmaVeins = makeLinDesc(vg.compileStops({
    { 0.00, "#2a0c0a" }, { 0.45, "#c84814" }, { 0.78, "#ff9a36" }, { 1.00, "#fff0bf" },
  })),
  fissureBasaltLip = makeLinDesc(vg.compileStops({
    { 0.00, "#7e8692" }, { 0.42, "#4e5560" }, { 1.00, "#262b33" },
  })),
  fissureEmberGlow = makeDynRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 228, 148, 0.78)" }, { 0.35, "rgba(243, 118, 28, 0.46)" },
    { 0.75, "rgba(128, 28, 12, 0.16)" },   { 1.00, "rgba(18, 6, 4, 0)" },
  })),
  pillarShadow = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(10, 7, 14, 0.56)" }, { 0.62, "rgba(18, 12, 24, 0.24)" }, { 1.00, "rgba(10, 7, 14, 0)" },
  })),
  pillarCrater = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(8, 5, 12, 0.68)" }, { 0.65, "rgba(24, 17, 30, 0.34)" }, { 1.00, "rgba(24, 17, 30, 0)" },
  })),
  pillarResGlow = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 226, 140, 0.72)" }, { 0.45, "rgba(255, 126, 36, 0.38)" }, { 1.00, "rgba(180, 48, 12, 0)" },
  })),
  pillarResGlowP3 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 242, 200, 0.78)" }, { 0.42, "rgba(255, 62, 42, 0.44)" }, { 1.00, "rgba(150, 12, 22, 0)" },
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

local function tracePolyN(pts, n)
  vg.beginPath()
  vg.moveTo(pts[1], pts[2])
  for i = 3, n, 2 do
    vg.lineTo(pts[i], pts[i + 1])
  end
  vg.closePath()
end

M.tracePolyN = tracePolyN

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

-- ============================================================================
-- Reliquary 4-Material Geometric Primitives (Zero-GC, Fase 2)
-- ============================================================================
-- Decomposes V-notched polygons (4-vert finial or 6-vert waist/chest/obelisk plates)
-- into 2 strictly convex halves so vg.lua skips pcall(love.math.triangulate) entirely.
local function traceSplitVPoly(pts, count)
  vg.beginPath()
  if count == 8 then
    vg.moveTo(pts[1], pts[2]); vg.lineTo(pts[3], pts[4]); vg.lineTo(pts[7], pts[8]); vg.closePath()
    vg.moveTo(pts[3], pts[4]); vg.lineTo(pts[5], pts[6]); vg.lineTo(pts[7], pts[8]); vg.closePath()
  elseif count == 12 then
    vg.moveTo(pts[1], pts[2]); vg.lineTo(pts[3], pts[4]); vg.lineTo(pts[9], pts[10]); vg.lineTo(pts[11], pts[12]); vg.closePath()
    vg.moveTo(pts[3], pts[4]); vg.lineTo(pts[5], pts[6]); vg.lineTo(pts[7], pts[8]); vg.lineTo(pts[9], pts[10]); vg.closePath()
  else
    vg.moveTo(pts[1], pts[2])
    for i = 3, count, 2 do vg.lineTo(pts[i], pts[i + 1]) end
    vg.closePath()
  end
end

local function tracePolyOffset(pts, n, ox, oy)
  vg.beginPath()
  vg.moveTo(pts[1] + ox, pts[2] + oy)
  for i = 3, n, 2 do
    vg.lineTo(pts[i] + ox, pts[i + 1] + oy)
  end
  vg.closePath()
end

local function traceSplitVPolyOffset(pts, count, ox, oy)
  vg.beginPath()
  if count == 8 then
    vg.moveTo(pts[1] + ox, pts[2] + oy); vg.lineTo(pts[3] + ox, pts[4] + oy); vg.lineTo(pts[7] + ox, pts[8] + oy); vg.closePath()
    vg.moveTo(pts[3] + ox, pts[4] + oy); vg.lineTo(pts[5] + ox, pts[6] + oy); vg.lineTo(pts[7] + ox, pts[8] + oy); vg.closePath()
  elseif count == 12 then
    vg.moveTo(pts[1] + ox, pts[2] + oy); vg.lineTo(pts[3] + ox, pts[4] + oy); vg.lineTo(pts[9] + ox, pts[10] + oy); vg.lineTo(pts[11] + ox, pts[12] + oy); vg.closePath()
    vg.moveTo(pts[3] + ox, pts[4] + oy); vg.lineTo(pts[5] + ox, pts[6] + oy); vg.lineTo(pts[7] + ox, pts[8] + oy); vg.lineTo(pts[9] + ox, pts[10] + oy); vg.closePath()
  else
    tracePolyOffset(pts, count, ox, oy)
  end
end

function M.drawBeveledObsidianSlab(pts, count, gradDesc, gx0, gy0, gx1, gy1, pal, trimW, facetPts, facetCount, rimIdxA, rimIdxB, aoDx, aoDy, rimFlash, splitV)
  local tw = trimW or 1.45
  if aoDx or aoDy then
    local ox, oy = aoDx or 0, aoDy or 2.4
    vg.setFillColor(pal.ao)
    if splitV then traceSplitVPolyOffset(pts, count, ox, oy) else tracePolyOffset(pts, count, ox, oy) end
    vg.fill()
  end

  if type(gradDesc) == "string" then
    vg.setFillColor(gradDesc)
    if splitV then traceSplitVPoly(pts, count) else tracePolyN(pts, count) end
    vg.fill()
  else
    vg.setFillGradient(setLin(gradDesc, gx0, gy0, gx1, gy1))
    if splitV then traceSplitVPoly(pts, count) else tracePolyN(pts, count) end
    vg.fill()
    vg.setFillGradient(nil)
  end

  if facetPts and facetCount and facetCount >= 6 then
    vg.setFillColor(pal.obsFacet, 0.28)
    tracePolyN(facetPts, facetCount)
    vg.fill()
    tracePolyN(pts, count)
  elseif splitV then
    tracePolyN(pts, count)
  end

  vg.setStrokeColor(pal.obsInk)
  vg.setLineWidth(tw + 1.0)
  vg.stroke()

  vg.setStrokeColor((rimFlash and rimFlash > 0.05) and pal.goldHi or pal.goldMid)
  vg.setLineWidth(tw)
  vg.stroke()

  if rimIdxA and rimIdxB then
    vg.setStrokeColor(pal.goldHi)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(pts[rimIdxA], pts[rimIdxA + 1])
    vg.lineTo(pts[rimIdxB], pts[rimIdxB + 1])
    vg.stroke()
  end
end

function M.drawGoldPyramidStud(cx, cy, sz, pal, glowAmt)
  local s = sz or 4.0
  local ax, ay = cx - s * 0.12, cy - s * 0.12
  local x0, y0 = cx - s, cy - s
  local x1, y1 = cx + s, cy + s

  -- Recessed obsidian base (fast fillRect path)
  vg.setFillColor(pal.obsInk)
  vg.fillRect(x0 - 0.8, y0 - 0.8, (s + 0.8) * 2, (s + 0.8) * 2)

  -- Lit gold stud body
  vg.setFillColor(pal.goldLit)
  vg.fillRect(x0, y0, s * 2, s * 2)

  -- Lower-right shadow half
  vg.setFillColor(pal.goldShadow)
  vg.beginPath(); vg.moveTo(x1, y0); vg.lineTo(x1, y1); vg.lineTo(x0, y1); vg.closePath(); vg.fill()

  -- Top pyramid apex highlight facet
  vg.setFillColor(pal.goldHi)
  vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y0); vg.lineTo(ax, ay); vg.closePath(); vg.fill()

  if glowAmt and glowAmt > 0.25 then
    vg.setFillColor(pal.circuitCore)
    vg.fillCircle(ax, ay, max(0.7, s * 0.28 * min(1, glowAmt)), 5)
  end
end

function M.strokeCircuitPath(pal, intensity, baseW, isHot)
  local inten = clamp01(intensity or 0)
  local w = baseW or 1.35

  if isHot or inten > 0.55 then
    vg.setStrokeColor(pal.circuitGlow, 0.34 + 0.42 * inten)
    vg.setLineWidth(w + 1.8)
    vg.stroke()

    vg.setStrokeColor(inten > 0.72 and pal.circuitHot or pal.circuitGlow)
    vg.setLineWidth(w)
    vg.stroke()

    if inten > 0.45 then
      vg.setStrokeColor(pal.circuitCore)
      vg.setLineWidth(w * 0.48)
      vg.stroke()
    end
  else
    vg.setStrokeColor(pal.circuitBase)
    vg.setLineWidth(baseW or 1.15)
    vg.stroke()
  end
end

function M.drawCircuitPolyline(pts, count, pal, intensity, baseW, isHot)
  if not pts or not count or count < 4 then return end
  vg.beginPath()
  vg.moveTo(pts[1], pts[2])
  for i = 3, count, 2 do vg.lineTo(pts[i], pts[i + 1]) end
  M.strokeCircuitPath(pal, intensity, baseW, isHot)
end

function M.drawFacetedDiamondGem(cx, cy, rx, ry, pal, gr, pulse)
  local p = pulse or 0
  -- Outer obsidian frame + gold bezel
  vg.setFillColor(pal.obsInk)
  vg.beginPath()
  vg.moveTo(cx, cy - ry - 1.2); vg.lineTo(cx + rx + 1.2, cy)
  vg.lineTo(cx, cy + ry + 1.2); vg.lineTo(cx - rx - 1.2, cy)
  vg.closePath(); vg.fill()
  vg.setStrokeColor(pal.goldLit)
  vg.setLineWidth(1.25)
  vg.stroke()

  -- 4 crystalline facets (top-right & bottom-left gemMid batched in 1 call)
  vg.setFillColor(pal.gemLit)
  vg.beginPath(); vg.moveTo(cx, cy - ry); vg.lineTo(cx, cy); vg.lineTo(cx - rx, cy); vg.closePath(); vg.fill()
  vg.setFillColor(pal.gemMid)
  vg.beginPath()
  vg.moveTo(cx, cy - ry); vg.lineTo(cx + rx, cy); vg.lineTo(cx, cy); vg.closePath()
  vg.moveTo(cx - rx, cy); vg.lineTo(cx, cy); vg.lineTo(cx, cy + ry); vg.closePath()
  vg.fill()
  vg.setFillColor(pal.gemDark)
  vg.beginPath(); vg.moveTo(cx, cy); vg.lineTo(cx + rx, cy); vg.lineTo(cx, cy + ry); vg.closePath(); vg.fill()

  -- Inner glowing diamond core (crisp solid gem fill — avoids tiny radial shader switch)
  local irx, iry = rx * 0.54, ry * 0.56
  vg.setFillColor(pal.gemLit)
  vg.beginPath()
  vg.moveTo(cx, cy - iry); vg.lineTo(cx + irx, cy); vg.lineTo(cx, cy + iry); vg.lineTo(cx - irx, cy)
  vg.closePath(); vg.fill()

  -- Vertical specular core line
  vg.setStrokeColor(pal.gemCore)
  vg.setLineWidth(0.95 + p * 0.35)
  vg.beginPath()
  vg.moveTo(cx, cy - iry * 0.78); vg.lineTo(cx, cy + iry * 0.78)
  vg.stroke()
end

function M.drawDiamondChain(ax, ay, ang1, ang2, linkCount, slack, pal, _gr)
  local n = linkCount or 7
  local sl = clamp01(slack or 0)
  local a1, a2 = ang1 or 0, ang2 or 0
  local stepLen = 4.6 * (1 - 0.34 * sl)
  local halfW = 2.2
  local split = (n * 0.5)
  local cx, cy = ax, ay

  -- Batch all diamond links into a single path with shadow-under-gold double stroke
  vg.beginPath()
  for i = 1, n do
    local segAng = (i <= split) and a1 or a2
    local dx, dy = sin(segAng), cos(segAng)
    local nx, ny = dy, -dx
    local mx, my = cx + dx * (stepLen * 0.5), cy + dy * (stepLen * 0.5)
    local ex, ey = cx + dx * stepLen, cy + dy * stepLen

    vg.moveTo(cx, cy)
    vg.lineTo(mx + nx * halfW, my + ny * halfW)
    vg.lineTo(ex, ey)
    vg.lineTo(mx - nx * halfW, my - ny * halfW)
    vg.closePath()

    cx, cy = ex, ey
  end

  vg.setStrokeColor(pal.goldShadow)
  vg.setLineWidth(2.1)
  vg.stroke()

  vg.setStrokeColor(pal.goldLit)
  vg.setLineWidth(1.05)
  vg.stroke()

  -- 3D faceted gold bicone plumb weight at chain tip
  vg.push()
  vg.translate(cx, cy)
  vg.rotate(-a2)

  -- Top chamfered cap (left lit, right mid)
  vg.setFillColor(pal.goldHi)
  vg.beginPath(); vg.moveTo(0, -1.6); vg.lineTo(-4.8, 2.2); vg.lineTo(0, 3.0); vg.closePath(); vg.fill()
  vg.setFillColor(pal.goldMid)
  vg.beginPath(); vg.moveTo(0, -1.6); vg.lineTo(4.8, 2.2); vg.lineTo(0, 3.0); vg.closePath(); vg.fill()

  -- Lower tapered pyramid (left lit, right shadow)
  vg.setFillColor(pal.goldLit)
  vg.beginPath(); vg.moveTo(-4.8, 2.2); vg.lineTo(0, 3.0); vg.lineTo(0, 10.2); vg.closePath(); vg.fill()
  vg.setFillColor(pal.goldShadow)
  vg.beginPath(); vg.moveTo(4.8, 2.2); vg.lineTo(0, 10.2); vg.lineTo(0, 3.0); vg.closePath(); vg.fill()

  -- Center specular rim ring
  vg.setStrokeColor(pal.goldHi)
  vg.setLineWidth(1.05)
  vg.beginPath(); vg.moveTo(-4.8, 2.2); vg.lineTo(0, 3.0); vg.lineTo(4.8, 2.2); vg.stroke()

  -- Crisp dark ink silhouette
  vg.setStrokeColor(pal.obsInk)
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(0, -1.6); vg.lineTo(4.8, 2.2); vg.lineTo(0, 10.2); vg.lineTo(-4.8, 2.2)
  vg.closePath(); vg.stroke()

  vg.pop()
end

function M.drawPorcelainSegment(pts, count, gr, gx0, gy0, gx1, gy1, pal, lw, rimIdxA, rimIdxB, rimFlash)
  local dx, dy = gx1 - gx0, gy1 - gy0
  if (dx * dx + dy * dy) < 1800 then
    vg.setFillColor(pal.porcelainLit)
    tracePolyN(pts, count)
    vg.fill()
  else
    vg.setFillGradient(setLin(gr.porcelain, gx0, gy0, gx1, gy1))
    tracePolyN(pts, count)
    vg.fill()
    vg.setFillGradient(nil)
  end

  -- Reuse active path for crisp ink border before optional inner highlight stroke
  vg.setStrokeColor((rimFlash and rimFlash > 0.05) and pal.goldHi or pal.porcelainInk)
  vg.setLineWidth(lw or 1.35)
  vg.stroke()

  if rimIdxA and rimIdxB then
    vg.setStrokeColor(pal.porcelainLit)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(pts[rimIdxA], pts[rimIdxA + 1])
    vg.lineTo(pts[rimIdxB], pts[rimIdxB + 1])
    vg.stroke()
  end
end

function M.drawClawTip(pts, count, gr, gx0, gy0, gx1, gy1, pal, heat)
  local dx, dy = gx1 - gx0, gy1 - gy0
  if (dx * dx + dy * dy) < 225 then
    vg.setFillColor((heat and heat > 0.72) and pal.clawLit or pal.clawMid)
    tracePolyN(pts, count)
    vg.fill()
  else
    vg.setFillGradient(setLin(gr.clawOrange, gx0, gy0, gx1, gy1))
    tracePolyN(pts, count)
    vg.fill()
    vg.setFillGradient(nil)
  end

  -- Reuse traced path for crisp ink border
  vg.setStrokeColor(pal.porcelainInk)
  vg.setLineWidth(1.15)
  vg.stroke()

  -- Upper lacquered specular ridge
  if count >= 4 then
    local tx, ty = pts[count - 1], pts[count]
    vg.setStrokeColor(pal.clawHi)
    vg.setLineWidth(0.9)
    vg.beginPath()
    vg.moveTo(pts[1] + (tx - pts[1]) * 0.25, pts[2] + (ty - pts[2]) * 0.25)
    vg.lineTo(pts[1] + (tx - pts[1]) * 0.80, pts[2] + (ty - pts[2]) * 0.80)
    vg.stroke()
    if heat and heat > 0.72 then
      vg.setFillColor(pal.clawHi)
      vg.fillCircle(tx, ty, 1.35, 5)
    end
  end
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
  -- Reliquary scratch polygons (Fase 2+)
  WING        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  CHEST_TOP   = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  CHEST_BOT   = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  TIER        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  SPIRE       = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  FINIAL      = { 0, 0, 0, 0, 0, 0, 0, 0 },
  MASK        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  HAND        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  SEG         = { 0, 0, 0, 0, 0, 0, 0, 0 },
  TRI          = { 0, 0, 0, 0, 0, 0 },
  CIRC         = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  FISSURE_POLY = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  ROCK_SLAB    = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
}

return M
