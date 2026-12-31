-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Shared Constants, 4 Gothic-Ink Palettes, Pre-compiled Gradients, Scratch Polygons & Zero-GC Primitives.
-- Arquitetura espelhada em abyssalMonolithMaterials.lua / apophisMaterials.lua.

local vg = require("src.render.vg")

local M = {}

local max = math.max
local min = math.min
local abs = math.abs
local sin = math.sin
local cos = math.cos
local floor = math.floor
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

-- ============================================================================
-- 1. Constantes de Geometria, Rig & Ritmo de Animação
-- ============================================================================
M.BODY_SCALE = 1.20
M.INTRO_DURATION = 360
M.DEATH_DURATION = 360

-- Elipse orbital das lanternas deslocada abaixo da linha do rosto (-36) para zero oclusão da máscara
M.LANTERN_ORBIT_Y = 14
M.LANTERN_ORBIT_ASPECT = 0.44
M.LANTERN_ORBIT_DIST = 112

-- Pivôs das foices (P1/P2 única vs P3 abertura heráldica lateral)
M.SCYTHE_PIVOT_X = 36
M.SCYTHE_PIVOT_Y = -10
M.DUAL_SCYTHE_PIVOT_X = 42
M.DUAL_SCYTHE_PIVOT_Y = -8

-- Padrões de tracejado pré-alocados (zero GC)
M.DASH = {
  D_2_2  = { 2, 2 },
  D_4_4  = { 4, 4 },
  D_5_5  = { 5, 5 },
  D_6_4  = { 6, 4 },
  D_8_6  = { 8, 6 },
  D_10_6 = { 10, 6 },
  D_12_8 = { 12, 8 },
}

-- Definições estáticas dos 3 pares de asas serafínicas (plumas em fração radial 0..1)
M.WING_DEFS = {
  {
    kind = "JUDGEMENT",
    ox = 11, oy = -26,
    baseAng = -0.34, flapMul = 1.00, len = 108,
    p1Scale = 1.02, p2Scale = 1.18, p3Scale = 1.32,
    spurFrac = 0.40, spurLen = 14,
    plumes = {
      { f0 = 0.24, f1 = 0.50, len = 26, w = 8.0, ang = 0.92 },
      { f0 = 0.40, f1 = 0.68, len = 34, w = 9.0, ang = 0.78 },
      { f0 = 0.56, f1 = 0.84, len = 38, w = 8.8, ang = 0.62 },
      { f0 = 0.72, f1 = 0.94, len = 36, w = 8.2, ang = 0.44 },
      { f0 = 0.86, f1 = 1.00, len = 30, w = 6.8, ang = 0.24 },
    },
  },
  {
    kind = "BONE_RUNES",
    ox = 12, oy = -12,
    baseAng = 0.06, flapMul = 0.72, len = 86,
    p1Scale = 0.86, p2Scale = 1.00, p3Scale = 1.12,
    spurFrac = 0.46, spurLen = 10,
    plumes = {
      { f0 = 0.22, f1 = 0.48, len = 22, w = 7.4, ang = 0.86 },
      { f0 = 0.42, f1 = 0.70, len = 28, w = 7.8, ang = 0.66 },
      { f0 = 0.64, f1 = 0.88, len = 28, w = 7.2, ang = 0.48 },
      { f0 = 0.80, f1 = 1.00, len = 22, w = 6.0, ang = 0.30 },
    },
  },
  {
    kind = "VOID_MIST",
    ox = 10, oy = 4,
    baseAng = 0.42, flapMul = 0.44, len = 68,
    p1Scale = 0.72, p2Scale = 0.84, p3Scale = 0.96,
    spurFrac = 0.50, spurLen = 7,
    plumes = {
      { f0 = 0.20, f1 = 0.52, len = 20, w = 6.8, ang = 0.72 },
      { f0 = 0.48, f1 = 0.78, len = 24, w = 6.6, ang = 0.54 },
      { f0 = 0.70, f1 = 1.00, len = 19, w = 5.6, ang = 0.36 },
    },
  },
}

-- 4 pares de costelas funerárias (coordenadas locais ao torso)
M.RIB_DEFS = {
  { y = -19, halfW = 16.5, drop = 4.6, thick = 3.2 },
  { y = -12, halfW = 14.5, drop = 4.2, thick = 2.9 },
  { y =  -5, halfW = 12.2, drop = 3.6, thick = 2.6 },
  { y =   2, halfW =  9.6, drop = 2.8, thick = 2.3 },
}

-- 6 fragmentos orbitais da Fase 3 (Dança do Eclipse)
M.SHARD_ORBIT_DEFS = {
  { phase = 0.0000, rx = 28, ry = 13, sz = 5.6, rotBias =  0.20 },
  { phase = 1.0472, rx = 31, ry = 14, sz = 4.8, rotBias = -0.35 },
  { phase = 2.0944, rx = 27, ry = 12, sz = 5.4, rotBias =  0.42 },
  { phase = 3.1416, rx = 30, ry = 14, sz = 5.0, rotBias = -0.18 },
  { phase = 4.1888, rx = 26, ry = 12, sz = 5.8, rotBias =  0.30 },
  { phase = 5.2360, rx = 29, ry = 13, sz = 4.6, rotBias = -0.40 },
}

-- ============================================================================
-- 2. 4 Paletas Gothic-Ink / Neo-Arcanas (P1 Glacial, P2 Rubi, P3 Eclipse, Vuln)
--    Luz direcional coerente com REAPER (skyDir = {-0.70, -0.71}).
-- ============================================================================
M.PALS = {
  p1 = {
    key = "p1",
    ink    = "#04090e",
    ao     = "rgba(2, 6, 10, 0.58)",
    bounce = "rgba(0, 206, 201, 0.22)",

    robeInk    = "#03070b",
    robeVoid   = "#040a10",
    robeDeep   = "#09151f",
    robeMid    = "#112432",
    robeLit    = "#1c384a",
    robeRim    = "#48748a",
    robeInside = "#0d2530",
    stoleDeep  = "#0b1b26",
    stoleMid   = "#173140",
    stoleLit   = "#274e63",

    steelInk  = "#060c12",
    steelDark = "#121c24",
    steelMid  = "#243442",
    steelLit  = "#435b6e",
    steelEdge = "#cfe6f0",

    goldShadow = "#5c451e",
    goldDark   = "#82642d",
    goldMid    = "#b3904c",
    goldLit    = "#dfc17a",
    goldHi     = "#fff0bf",

    boneInk    = "#0b1216",
    boneShadow = "#465861",
    boneShade  = "#7c9199",
    boneMid    = "#b7c9cc",
    boneLit    = "#dbe9e8",
    boneHi     = "#f7ffff",

    hornDark = "#162930",
    hornMid  = "#31525c",
    hornLit  = "#6f9ca6",
    hornTip  = "#c4eef0",

    soulDeep        = "#073d42",
    soulMid         = "#00a8a8",
    soulBright      = "#00cec9",
    soulGlow        = "#81ecec",
    soulCore        = "#f0ffff",
    wingMembrane    = "rgba(6, 56, 66, 0.42)",
    wingMembraneMid = "rgba(0, 186, 188, 0.34)",
    wingEdge        = "#81ecec",
    wingSpine       = "#cbe7ea",
    wingTip         = "#f2ffff",

    -- Cristal da foice na P1: Turquesa-Glacial (corrige conflito antigo de rubi na P1!)
    crystalDeep   = "#042c33",
    crystalDark   = "#085863",
    crystalMid    = "#0d949b",
    crystalBright = "#00cec9",
    crystalHigh   = "#81ecec",
    crystalGlint  = "#e8ffff",

    eyeRim    = "#0b3d44",
    eyeGlow   = "#00cec9",
    eyeCore   = "#f5ffff",
    haloOuter = "#b3904c",
    haloInner = "#fff0bf",
    haloCore  = "#00cec9",

    hpArcBg   = "rgba(4, 12, 18, 0.72)",
    hpArcFill = "#00cec9",
    hpArcRim  = "#dfc17a",
  },

  p2 = {
    key = "p2",
    ink    = "#0a0407",
    ao     = "rgba(8, 2, 4, 0.64)",
    bounce = "rgba(232, 37, 59, 0.28)",

    robeInk    = "#080205",
    robeVoid   = "#100308",
    robeDeep   = "#210710",
    robeMid    = "#360d19",
    robeLit    = "#4f1626",
    robeRim    = "#8c3548",
    robeInside = "#2e0812",
    stoleDeep  = "#1c060c",
    stoleMid   = "#380d18",
    stoleLit   = "#5e1a2b",

    steelInk  = "#0a0508",
    steelDark = "#1c1218",
    steelMid  = "#34222c",
    steelLit  = "#5a3d49",
    steelEdge = "#f0d4dc",

    goldShadow = "#66401c",
    goldDark   = "#945f2c",
    goldMid    = "#c98b44",
    goldLit    = "#f0c478",
    goldHi     = "#fff4cf",

    boneInk    = "#14080c",
    boneShadow = "#57393d",
    boneShade  = "#8c686b",
    boneMid    = "#c7acad",
    boneLit    = "#e8d5d5",
    boneHi     = "#fff4f2",

    hornDark = "#2d0e16",
    hornMid  = "#59222d",
    hornLit  = "#9c4752",
    hornTip  = "#ffd1d6",

    soulDeep        = "#4d0714",
    soulMid         = "#b8182e",
    soulBright      = "#ff3b56",
    soulGlow        = "#ff7588",
    soulCore        = "#fff2f4",
    wingMembrane    = "rgba(86, 10, 24, 0.44)",
    wingMembraneMid = "rgba(220, 42, 68, 0.36)",
    wingEdge        = "#ff7588",
    wingSpine       = "#ebd2d6",
    wingTip         = "#fff2f4",

    -- Cristal da foice na P2: Rubi-Carmesim
    crystalDeep   = "#45040d",
    crystalDark   = "#780c1b",
    crystalMid    = "#b7152b",
    crystalBright = "#e8253b",
    crystalHigh   = "#ff5c72",
    crystalGlint  = "#ffd0d8",

    eyeRim    = "#690c1a",
    eyeGlow   = "#ff3b56",
    eyeCore   = "#ffffff",
    haloOuter = "#c98b44",
    haloInner = "#ff8fa0",
    haloCore  = "#ff3b56",

    hpArcBg   = "rgba(18, 4, 8, 0.74)",
    hpArcFill = "#ff4757",
    hpArcRim  = "#f0c478",
  },

  p3 = {
    key = "p3",
    ink    = "#050208",
    ao     = "rgba(6, 1, 10, 0.70)",
    bounce = "rgba(255, 62, 98, 0.36)",

    robeInk    = "#040106",
    robeVoid   = "#07020b",
    robeDeep   = "#170514",
    robeMid    = "#2a0922",
    robeLit    = "#441335",
    robeRim    = "#8c4a76",
    robeInside = "#240619",
    stoleDeep  = "#140412",
    stoleMid   = "#2c0b24",
    stoleLit   = "#4f1a3f",

    steelInk  = "#07030b",
    steelDark = "#181020",
    steelMid  = "#2d2038",
    steelLit  = "#564266",
    steelEdge = "#fff0ff",

    -- Prata-Ametista Pálida no lugar de ouro na Fase 3 (Eclipse)
    goldShadow = "#574866",
    goldDark   = "#816f94",
    goldMid    = "#b3a1c7",
    goldLit    = "#dfd5ee",
    goldHi     = "#ffffff",

    boneInk    = "#0e0612",
    boneShadow = "#4a384f",
    boneShade  = "#7d6882",
    boneMid    = "#bfb0c2",
    boneLit    = "#ebe1ec",
    boneHi     = "#ffffff",

    hornDark = "#260919",
    hornMid  = "#571b33",
    hornLit  = "#a84c68",
    hornTip  = "#ffffff",

    soulDeep        = "#54081c",
    soulMid         = "#c71c40",
    soulBright      = "#ff2e54",
    soulGlow        = "#ff9eb0",
    soulCore        = "#ffffff",
    wingMembrane    = "rgba(104, 12, 36, 0.48)",
    wingMembraneMid = "rgba(255, 52, 86, 0.40)",
    wingEdge        = "#ff9eb0",
    wingSpine       = "#f5ebf7",
    wingTip         = "#ffffff",

    -- Cristal da foice na P3: Eclipse Carmesim-Branco
    crystalDeep   = "#300412",
    crystalDark   = "#780a22",
    crystalMid    = "#d61f3c",
    crystalBright = "#ff4d6a",
    crystalHigh   = "#ff9eb0",
    crystalGlint  = "#ffffff",

    eyeRim    = "#4a0618",
    eyeGlow   = "#ff2e54",
    eyeCore   = "#ffffff",
    haloOuter = "#dfd5ee",
    haloInner = "#ff8fa3",
    haloCore  = "#ffffff",

    hpArcBg   = "rgba(12, 2, 16, 0.78)",
    hpArcFill = "#ff5e78",
    hpArcRim  = "#dfd5ee",
  },

  vuln = {
    key = "vuln",
    ink    = "#0a0e12",
    ao     = "rgba(5, 8, 12, 0.48)",
    bounce = "rgba(127, 140, 141, 0.14)",

    robeInk    = "#090d10",
    robeVoid   = "#10161a",
    robeDeep   = "#1b2429",
    robeMid    = "#29353c",
    robeLit    = "#3c4b54",
    robeRim    = "#61727c",
    robeInside = "#1f2a30",
    stoleDeep  = "#182025",
    stoleMid   = "#28333a",
    stoleLit   = "#3c4a52",

    steelInk  = "#0c1114",
    steelDark = "#1d2429",
    steelMid  = "#343f47",
    steelLit  = "#526069",
    steelEdge = "#a6b3ba",

    goldShadow = "#3c4347",
    goldDark   = "#555e63",
    goldMid    = "#747e85",
    goldLit    = "#959fa6",
    goldHi     = "#c2ccd1",

    boneInk    = "#11161a",
    boneShadow = "#3a444a",
    boneShade  = "#5a666e",
    boneMid    = "#839099",
    boneLit    = "#a9b5bd",
    boneHi     = "#d6dfe3",

    hornDark = "#1f272b",
    hornMid  = "#3a464d",
    hornLit  = "#64727a",
    hornTip  = "#9ca8b0",

    soulDeep        = "#1d2429",
    soulMid         = "#3b474f",
    soulBright      = "#636e72",
    soulGlow        = "#8c999e",
    soulCore        = "#cbd4d8",
    wingMembrane    = "rgba(40, 50, 56, 0.36)",
    wingMembraneMid = "rgba(82, 96, 105, 0.28)",
    wingEdge        = "#7f8c8d",
    wingSpine       = "#8c99a0",
    wingTip         = "#b8c2c7",

    crystalDeep   = "#1d2429",
    crystalDark   = "#343f47",
    crystalMid    = "#526069",
    crystalBright = "#71808a",
    crystalHigh   = "#95a5a6",
    crystalGlint  = "#cbd4d8",

    eyeRim    = "#2d3436",
    eyeGlow   = "#636e72",
    eyeCore   = "#cfd8dc",
    haloOuter = "#636e72",
    haloInner = "#95a5a6",
    haloCore  = "#b2bec3",

    hpArcBg   = "rgba(8, 12, 16, 0.68)",
    hpArcFill = "#7f8c8d",
    hpArcRim  = "#95a5a6",
  },
}

-- ============================================================================
-- 3. Helpers Matemáticos & Construtores de Descritores de Gradiente (Zero-GC)
-- ============================================================================
local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

local function lerp(a, b, t)
  return a + (b - a) * t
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

local function makeLinDesc(compiled)
  return {
    type = 1, x0 = 0, y0 = 0, x1 = 1, y1 = 0, r0 = 0, r1 = 0,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId,
  }
end

local function makeRadDesc(compiled)
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId,
  }
end

local function copyColorsArray(srcColors)
  local copy = {}
  for i = 1, 8 do
    local c = srcColors[i]
    copy[i] = c and { c[1], c[2], c[3], c[4] } or { 0, 0, 0, 0 }
  end
  return copy
end

-- Descritores dinâmicos sempre usam stopsId = nil para forçar re-upload ao variar alpha/cor
local function makeDynRadDesc(compiled)
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = copyColorsArray(compiled.colors), stopsId = nil,
  }
end

local function makeDynLinDesc(compiled)
  return {
    type = 1, x0 = 0, y0 = 0, x1 = 1, y1 = 0, r0 = 0, r1 = 0,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = copyColorsArray(compiled.colors), stopsId = nil,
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

local function setDynRadRGBA(g, x0, y0, r0, x1, y1, r1, r, gr, b, a0, a1)
  g.x0, g.y0, g.r0 = x0, y0, max(0, r0)
  g.x1, g.y1, g.r1 = x1, y1, max(0.001, r1)
  local c = g.colors
  local n = g.stopCount
  if n >= 1 then c[1][1], c[1][2], c[1][3], c[1][4] = r, gr, b, a0 or 1 end
  if n == 2 then
    c[2][1], c[2][2], c[2][3], c[2][4] = r, gr, b, a1 or 0
  elseif n >= 3 then
    local mid = (a0 or 1) * 0.42
    c[2][1], c[2][2], c[2][3], c[2][4] = r, gr, b, mid
    c[3][1], c[3][2], c[3][3], c[3][4] = r, gr, b, a1 or 0
    for i = 4, n do
      c[i][1], c[i][2], c[i][3], c[i][4] = r, gr, b, 0
    end
  end
  return g
end

local function tracePolyN(pts, count)
  vg.beginPath()
  vg.moveTo(pts[1], pts[2])
  for i = 3, count, 2 do
    vg.lineTo(pts[i], pts[i + 1])
  end
  vg.closePath()
end

local function tracePolyOffset(pts, count, ox, oy)
  vg.beginPath()
  vg.moveTo(pts[1] + ox, pts[2] + oy)
  for i = 3, count, 2 do
    vg.lineTo(pts[i] + ox, pts[i + 1] + oy)
  end
  vg.closePath()
end

M.clamp01 = clamp01
M.lerp = lerp
M.smoothstep = smoothstep
M.seg = seg
M.hashUnit = hashUnit
M.makeLinDesc = makeLinDesc
M.makeRadDesc = makeRadDesc
M.makeDynRadDesc = makeDynRadDesc
M.makeDynLinDesc = makeDynLinDesc
M.setLin = setLin
M.setRad = setRad
M.setDynRadRGBA = setDynRadRGBA
M.tracePolyN = tracePolyN
M.tracePolyOffset = tracePolyOffset

function M.selectPalette(isVuln, isEnraged, isP3)
  if isVuln then return M.PALS.vuln, M.GRADS.vuln end
  if isP3 then return M.PALS.p3, M.GRADS.p3 end
  if isEnraged then return M.PALS.p2, M.GRADS.p2 end
  return M.PALS.p1, M.GRADS.p1
end

-- ============================================================================
-- 4. Gradientes Pré-Compilados por Fase + Compartilhados (zero GC por frame)
-- ============================================================================
local function buildPhaseGrads(pal)
  return {
    robeLit     = makeLinDesc(vg.compileStops({ { 0.0, pal.robeLit }, { 0.50, pal.robeMid }, { 1.0, pal.robeDeep } })),
    robeMid     = makeLinDesc(vg.compileStops({ { 0.0, pal.robeMid }, { 0.55, pal.robeDeep }, { 1.0, pal.robeVoid } })),
    robeShade   = makeLinDesc(vg.compileStops({ { 0.0, pal.robeDeep }, { 0.60, pal.robeVoid }, { 1.0, pal.robeInk } })),
    hoodInner   = makeLinDesc(vg.compileStops({ { 0.0, pal.robeInside }, { 0.50, pal.robeVoid }, { 1.0, pal.robeInk } })),
    steelPlate  = makeLinDesc(vg.compileStops({ { 0.0, pal.steelLit }, { 0.48, pal.steelMid }, { 1.0, pal.steelDark } })),
    goldTrim    = makeLinDesc(vg.compileStops({ { 0.0, pal.goldHi }, { 0.48, pal.goldLit }, { 1.0, pal.goldShadow } })),
    boneLit     = makeLinDesc(vg.compileStops({ { 0.0, pal.boneHi }, { 0.52, pal.boneLit }, { 1.0, pal.boneMid } })),
    boneShade   = makeLinDesc(vg.compileStops({ { 0.0, pal.boneMid }, { 0.55, pal.boneShade }, { 1.0, pal.boneShadow } })),
    hornGrad    = makeLinDesc(vg.compileStops({ { 0.0, pal.hornDark }, { 0.55, pal.hornMid }, { 0.88, pal.hornLit }, { 1.0, pal.hornTip } })),
    soulCore    = makeRadDesc(vg.compileStops({ { 0.00, pal.soulCore }, { 0.32, pal.soulGlow }, { 0.72, pal.soulBright }, { 1.00, pal.soulDeep } })),
    soulAura    = makeRadDesc(vg.compileStops({ { 0.00, pal.soulGlow }, { 0.45, pal.soulBright }, { 0.78, "rgba(0, 0, 0, 0.14)" }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    eyeGlow     = makeRadDesc(vg.compileStops({ { 0.00, pal.eyeCore }, { 0.42, pal.eyeGlow }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    mouthFlame  = makeRadDesc(vg.compileStops({ { 0.00, pal.soulCore }, { 0.48, pal.soulGlow }, { 1.00, pal.soulBright } })),
    wingPlume   = makeLinDesc(vg.compileStops({ { 0.00, pal.wingSpine }, { 0.45, pal.wingEdge }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    scytheEdge  = makeLinDesc(vg.compileStops({ { 0.00, pal.steelMid }, { 0.36, pal.steelEdge }, { 0.74, pal.boneHi }, { 1.00, "#ffffff" } })),
    scythePlasma = makeLinDesc(vg.compileStops({ { 0.00, pal.crystalGlint }, { 0.45, pal.crystalBright }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    lanternCore = makeRadDesc(vg.compileStops({ { 0.00, pal.soulCore }, { 0.42, pal.soulGlow }, { 0.88, pal.soulBright }, { 1.00, pal.soulDeep } })),
    lanternAura = makeRadDesc(vg.compileStops({ { 0.00, pal.soulBright }, { 0.55, "rgba(0, 0, 0, 0.16)" }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    haloGlow    = makeRadDesc(vg.compileStops({ { 0.00, pal.haloInner }, { 0.52, pal.haloCore }, { 1.00, "rgba(0, 0, 0, 0)" } })),
  }
end

M.GRADS = {
  p1   = buildPhaseGrads(M.PALS.p1),
  p2   = buildPhaseGrads(M.PALS.p2),
  p3   = buildPhaseGrads(M.PALS.p3),
  vuln = buildPhaseGrads(M.PALS.vuln),
}

M.SHARED = {
  shadowPenumbra = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(2, 6, 10, 0.72)" },
    { 0.58, "rgba(6, 14, 20, 0.34)" },
    { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  shadowContact = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(0, 0, 0, 0.88)" },
    { 0.74, "rgba(4, 10, 16, 0.40)" },
    { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  introGate = makeLinDesc(vg.compileStops({
    { 0.00, "#020c12" },
    { 0.55, "#041620" },
    { 1.00, "#12424a" },
  })),
  introColumn = makeLinDesc(vg.compileStops({
    { 0.00, "rgba(0, 0, 0, 0)" },
    { 0.30, "rgba(6, 28, 38, 0.72)" },
    { 0.50, "rgba(0, 206, 201, 0.86)" },
    { 0.70, "rgba(6, 28, 38, 0.72)" },
    { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  introSeal1 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(0, 206, 201, 0.82)" },
    { 0.42, "rgba(6, 28, 38, 0.68)" },
    { 0.85, "rgba(2, 8, 14, 0.42)" },
    { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  introSeal2 = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(0, 206, 201, 0.92)" },
    { 0.46, "rgba(6, 28, 38, 0.82)" },
    { 0.90, "rgba(2, 8, 14, 0.46)" },
    { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  introVignette = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(2, 6, 12, 0.85)" },
    { 0.52, "rgba(4, 18, 26, 0.58)" },
    { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  deathSoulMist = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(6, 28, 36, 0.82)" },
    { 0.48, "rgba(10, 46, 56, 0.42)" },
    { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  deathVortex = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(224, 255, 255, 0.86)" },
    { 0.34, "rgba(0, 206, 201, 0.54)" },
    { 0.72, "rgba(10, 32, 42, 0.24)" },
    { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  grindSaw = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 255, 255, 0.85)" },
    { 0.35, "rgba(129, 236, 236, 0.65)" },
    { 0.75, "rgba(0, 206, 201, 0.42)" },
    { 1.00, "rgba(0, 206, 201, 0)" },
  })),
  handFlame = makeRadDesc(vg.compileStops({
    { 0.00, "#ffffff" },
    { 0.30, "#81ecec" },
    { 0.70, "#00cec9" },
    { 1.00, "rgba(0, 206, 201, 0)" },
  })),
  -- Descritores dinâmicos reutilizáveis (stopsId = nil)
  dynAuraRad = makeDynRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 255, 255, 0.45)" },
    { 0.58, "rgba(255, 255, 255, 0.14)" },
    { 1.00, "rgba(255, 255, 255, 0)" },
  })),
  dynGlowRad = makeDynRadDesc(vg.compileStops({
    { 0.00, "rgba(255, 255, 255, 1)" },
    { 0.50, "rgba(255, 255, 255, 0.38)" },
    { 1.00, "rgba(255, 255, 255, 0)" },
  })),
  dynSlashLin = makeDynLinDesc(vg.compileStops({
    { 0.00, "rgba(0, 206, 201, 0)" },
    { 0.55, "rgba(129, 236, 236, 0.48)" },
    { 1.00, "rgba(255, 255, 255, 0.90)" },
  })),
  dynRibbonLin = makeDynLinDesc(vg.compileStops({
    { 0.00, "rgba(0, 0, 0, 0)" },
    { 0.60, "rgba(129, 236, 236, 0.52)" },
    { 1.00, "rgba(255, 255, 255, 0.88)" },
  })),
}

-- ============================================================================
-- 5. Primitivas Gothic-Ink / Neo-Arcanas (100% Zero-GC & Estritamente Convexas)
-- ============================================================================
function M.drawBeveledReliquaryPlate(pts, count, gradDesc, gx0, gy0, gx1, gy1, pal, trimW, facetPts, facetCount, rimIdxA, rimIdxB, aoDx, aoDy, rimFlash)
  local tw = trimW or 1.4
  if aoDx or aoDy then
    vg.setFillColor(pal.ao)
    tracePolyOffset(pts, count, aoDx or 0, aoDy or 2.2)
    vg.fill()
  end

  if type(gradDesc) == "string" then
    vg.setFillColor(gradDesc)
    tracePolyN(pts, count)
    vg.fill()
  else
    vg.setFillGradient(setLin(gradDesc, gx0, gy0, gx1, gy1))
    tracePolyN(pts, count)
    vg.fill()
    vg.setFillGradient(nil)
  end

  if facetPts and facetCount and facetCount >= 6 then
    vg.setFillColor(pal.steelLit, 0.24)
    tracePolyN(facetPts, facetCount)
    vg.fill()
    tracePolyN(pts, count)
  end

  vg.setStrokeColor(pal.steelInk)
  vg.setLineWidth(tw + 1.1)
  vg.stroke()

  vg.setStrokeColor((rimFlash and rimFlash > 0.05) and pal.goldHi or pal.goldMid)
  vg.setLineWidth(tw)
  vg.stroke()

  if rimIdxA and rimIdxB then
    vg.setStrokeColor(pal.goldHi)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(pts[rimIdxA], pts[rimIdxA + 1])
    vg.lineTo(pts[rimIdxB], pts[rimIdxB + 1])
    vg.stroke()
  end
end

function M.drawFacetedBone(pts, count, shadePts, shadeCount, pal, lw, hiIdxA, hiIdxB)
  vg.setFillColor(pal.boneLit)
  tracePolyN(pts, count)
  vg.fill()

  if shadePts and shadeCount and shadeCount >= 6 then
    vg.setFillColor(pal.boneShade, 0.86)
    tracePolyN(shadePts, shadeCount)
    vg.fill()
    tracePolyN(pts, count)
  end

  vg.setStrokeColor(pal.boneInk)
  vg.setLineWidth(lw or 1.45)
  vg.stroke()

  if hiIdxA and hiIdxB then
    vg.setStrokeColor(pal.boneHi)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(pts[hiIdxA], pts[hiIdxA + 1])
    vg.lineTo(pts[hiIdxB], pts[hiIdxB + 1])
    vg.stroke()
  end
end

function M.drawClothPanel(pts, count, gradDesc, gx0, gy0, gx1, gy1, pal, inkW, rimIdxA, rimIdxB, rimCol)
  if type(gradDesc) == "string" then
    vg.setFillColor(gradDesc)
    tracePolyN(pts, count)
    vg.fill()
  else
    vg.setFillGradient(setLin(gradDesc, gx0, gy0, gx1, gy1))
    tracePolyN(pts, count)
    vg.fill()
    vg.setFillGradient(nil)
  end

  vg.setStrokeColor(pal.robeInk)
  vg.setLineWidth(inkW or 1.6)
  vg.stroke()

  if rimIdxA and rimIdxB then
    vg.setStrokeColor(rimCol or pal.robeRim)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(pts[rimIdxA], pts[rimIdxA + 1])
    vg.lineTo(pts[rimIdxB], pts[rimIdxB + 1])
    vg.stroke()
  end
end

-- Gema romboidal facetada em 4 triângulos (zero troca para radial shader em gemas pequenas)
function M.drawSoulGem(cx, cy, rx, ry, pal, pulse)
  local p = pulse or 0
  vg.setFillColor(pal.steelInk)
  vg.beginPath()
  vg.moveTo(cx, cy - ry - 1.1); vg.lineTo(cx + rx + 1.1, cy)
  vg.lineTo(cx, cy + ry + 1.1); vg.lineTo(cx - rx - 1.1, cy)
  vg.closePath(); vg.fill()
  vg.setStrokeColor(pal.goldLit)
  vg.setLineWidth(1.1)
  vg.stroke()

  -- 4 facetas cristalinas
  vg.setFillColor(pal.crystalHigh)
  vg.beginPath(); vg.moveTo(cx, cy - ry); vg.lineTo(cx, cy); vg.lineTo(cx - rx, cy); vg.closePath(); vg.fill()
  vg.setFillColor(pal.crystalBright)
  vg.beginPath()
  vg.moveTo(cx, cy - ry); vg.lineTo(cx + rx, cy); vg.lineTo(cx, cy); vg.closePath()
  vg.moveTo(cx - rx, cy); vg.lineTo(cx, cy); vg.lineTo(cx, cy + ry); vg.closePath()
  vg.fill()
  vg.setFillColor(pal.crystalDark)
  vg.beginPath(); vg.moveTo(cx, cy); vg.lineTo(cx + rx, cy); vg.lineTo(cx, cy + ry); vg.closePath(); vg.fill()

  -- Núcleo romboidal luminoso + aresta especular vertical
  local irx, iry = rx * 0.50, ry * 0.54
  vg.setFillColor(pal.crystalGlint)
  vg.beginPath()
  vg.moveTo(cx, cy - iry); vg.lineTo(cx + irx, cy); vg.lineTo(cx, cy + iry); vg.lineTo(cx - irx, cy)
  vg.closePath(); vg.fill()

  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(0.85 + p * 0.30)
  vg.beginPath()
  vg.moveTo(cx, cy - iry * 0.80); vg.lineTo(cx, cy + iry * 0.80)
  vg.stroke()
end

-- Rebite piramidal dourado 3D (mesmo acabamento do Monólito)
function M.drawReliquaryStud(cx, cy, sz, pal, glowAmt)
  local s = sz or 2.8
  local ax, ay = cx - s * 0.12, cy - s * 0.12
  local x0, y0 = cx - s, cy - s
  local x1, y1 = cx + s, cy + s

  vg.setFillColor(pal.steelInk)
  vg.fillRect(x0 - 0.7, y0 - 0.7, (s + 0.7) * 2, (s + 0.7) * 2)

  vg.setFillColor(pal.goldLit)
  vg.fillRect(x0, y0, s * 2, s * 2)

  vg.setFillColor(pal.goldShadow)
  vg.beginPath(); vg.moveTo(x1, y0); vg.lineTo(x1, y1); vg.lineTo(x0, y1); vg.closePath(); vg.fill()

  vg.setFillColor(pal.goldHi)
  vg.beginPath(); vg.moveTo(x0, y0); vg.lineTo(x1, y0); vg.lineTo(ax, ay); vg.closePath(); vg.fill()

  if glowAmt and glowAmt > 0.25 then
    vg.setFillColor(pal.soulCore)
    vg.fillCircle(ax, ay, max(0.6, s * 0.28 * min(1, glowAmt)), 5)
  end
end

-- Traço espectral limpo em 2 passes (substitui qualquer uso de vg.setShadow)
function M.drawSpectralEnergyStroke(pal, width, coreScale, alphaMul)
  local w = width or 2.6
  local cs = coreScale or 0.42
  local am = alphaMul or 1.0
  vg.setStrokeColor(pal.soulBright, 0.34 * am)
  vg.setLineWidth(w * 2.1)
  vg.stroke()

  vg.setStrokeColor(pal.soulGlow, 0.86 * am)
  vg.setLineWidth(w)
  vg.stroke()

  vg.setStrokeColor(pal.soulCore, 0.96 * am)
  vg.setLineWidth(max(0.6, w * cs))
  vg.stroke()
end

-- Corrente gótica de losangos em catenária (batched em 1 único path, zero GC)
function M.drawLinkChain(x0, y0, x1, y1, sag, links, pal)
  local n = max(1, links or 5)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.5 then return end
  local halfW = 1.85
  local nx, ny = -dy / len, dx / len
  local s = sag or 0

  vg.beginPath()
  local px, py = x0, y0
  for i = 1, n do
    local t = i / n
    local qSag = 4 * t * (1 - t) * s
    local ex = x0 + dx * t
    local ey = y0 + dy * t + qSag
    local mx, my = (px + ex) * 0.5, (py + ey) * 0.5
    vg.moveTo(px, py)
    vg.lineTo(mx + nx * halfW, my + ny * halfW)
    vg.lineTo(ex, ey)
    vg.lineTo(mx - nx * halfW, my - ny * halfW)
    vg.closePath()
    px, py = ex, ey
  end

  vg.setStrokeColor(pal.goldShadow)
  vg.setLineWidth(2.0)
  vg.stroke()

  vg.setStrokeColor(pal.goldLit)
  vg.setLineWidth(0.95)
  vg.stroke()
end

-- ============================================================================
-- 6. Buffers Scratch de Polígonos (zero alocações por frame)
-- ============================================================================
M.POLY = {
  TRI         = { 0, 0, 0, 0, 0, 0 },
  QUAD        = { 0, 0, 0, 0, 0, 0, 0, 0 },
  PENT        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  HEX         = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  OCT         = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  HOOD        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  MASK        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  ROBE_L      = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  ROBE_R      = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  WING_RACHIS = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  WING_PLUME  = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  RIB         = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  PAULDRON    = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  SLEEVE      = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  GAUNTLET    = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  BLADE_SEG   = { 0, 0, 0, 0, 0, 0, 0, 0 },
  LANTERN     = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  CHAIN_BUF   = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
}

-- ============================================================================
-- 7. Auto-teste Headless Zero-GC (Fase 1)
-- ============================================================================
local REQUIRED_PAL_KEYS = {
  "key", "ink", "ao", "bounce",
  "robeInk", "robeVoid", "robeDeep", "robeMid", "robeLit", "robeRim", "robeInside",
  "stoleDeep", "stoleMid", "stoleLit",
  "steelInk", "steelDark", "steelMid", "steelLit", "steelEdge",
  "goldShadow", "goldDark", "goldMid", "goldLit", "goldHi",
  "boneInk", "boneShadow", "boneShade", "boneMid", "boneLit", "boneHi",
  "hornDark", "hornMid", "hornLit", "hornTip",
  "soulDeep", "soulMid", "soulBright", "soulGlow", "soulCore",
  "wingMembrane", "wingMembraneMid", "wingEdge", "wingSpine", "wingTip",
  "crystalDeep", "crystalDark", "crystalMid", "crystalBright", "crystalHigh", "crystalGlint",
  "eyeRim", "eyeGlow", "eyeCore", "haloOuter", "haloInner", "haloCore",
  "hpArcBg", "hpArcFill", "hpArcRim",
}

local REQUIRED_GRAD_KEYS = {
  "robeLit", "robeMid", "robeShade", "hoodInner", "steelPlate", "goldTrim",
  "boneLit", "boneShade", "hornGrad", "soulCore", "soulAura", "eyeGlow",
  "mouthFlame", "wingPlume", "scytheEdge", "scythePlasma",
  "lanternCore", "lanternAura", "haloGlow",
}

local REQUIRED_POLY_KEYS = {
  "TRI", "QUAD", "PENT", "HEX", "OCT", "HOOD", "MASK", "ROBE_L", "ROBE_R",
  "WING_RACHIS", "WING_PLUME", "RIB", "PAULDRON", "SLEEVE", "GAUNTLET",
  "BLADE_SEG", "LANTERN", "CHAIN_BUF",
}

function M.runPhase1UnitTest()
  local lg = love.graphics
  local testC = nil
  local origTri = love.math.triangulate
  local prevC = lg.getCanvas()
  local triCalls = 0
  local deltaKb = 0

  local ok, err = pcall(function()
    -- 1. Paletas & Gradientes
    for _, pk in ipairs({ "p1", "p2", "p3", "vuln" }) do
      local pal = M.PALS[pk]
      local gr = M.GRADS[pk]
      assert(type(pal) == "table" and type(gr) == "table", "Missing pal/gr for " .. pk)
      for _, k in ipairs(REQUIRED_PAL_KEYS) do
        assert(pal[k] ~= nil, "Missing pal key " .. pk .. "." .. k)
      end
      for _, gk in ipairs(REQUIRED_GRAD_KEYS) do
        assert(gr[gk] and gr[gk].stopCount >= 2, "Invalid grad " .. pk .. "." .. gk)
      end
    end

    -- 2. Descritores dinâmicos devem ter stopsId = nil
    for _, dk in ipairs({ "dynAuraRad", "dynGlowRad", "dynSlashLin", "dynRibbonLin" }) do
      assert(M.SHARED[dk] and M.SHARED[dk].stopsId == nil, "Dynamic grad must keep stopsId=nil: " .. dk)
    end

    -- 3. selectPalette (prioridade: vuln > p3 > p2 > p1)
    assert(M.selectPalette(true, true, true).key == "vuln", "selectPalette vuln priority failed")
    assert(M.selectPalette(false, true, true).key == "p3", "selectPalette p3 priority failed")
    assert(M.selectPalette(false, false, true).key == "p3", "selectPalette p3 priority failed")
    assert(M.selectPalette(false, true, false).key == "p2", "selectPalette p2 failed")
    assert(M.selectPalette(false, false, false).key == "p1", "selectPalette p1 failed")

    -- 4. Buffers scratch
    for _, bk in ipairs(REQUIRED_POLY_KEYS) do
      assert(type(M.POLY[bk]) == "table" and #M.POLY[bk] >= 6, "Invalid POLY buffer " .. bk)
    end

    -- 5. Garantir cristal P1 ≠ P2 (P1 glacial vs P2 rubi)
    assert(M.PALS.p1.crystalBright ~= M.PALS.p2.crystalBright, "P1 and P2 crystal colors must differ")

    -- 6. Teste Zero-GC & Convexidade (120 frames em canvas 128x128)
    testC = lg.newCanvas(128, 128, { msaa = 0, dpiscale = 1 })
    local quad = M.POLY.QUAD
    quad[1], quad[2] = 24, 24
    quad[3], quad[4] = 64, 18
    quad[5], quad[6] = 74, 62
    quad[7], quad[8] = 28, 68

    local tri = M.POLY.TRI
    tri[1], tri[2] = 24, 24
    tri[3], tri[4] = 64, 18
    tri[5], tri[6] = 44, 42

    local function drawAll(pal, gr)
      vg.reset()
      M.drawBeveledReliquaryPlate(quad, 8, gr.steelPlate, 24, 18, 74, 68, pal, 1.4, tri, 6, 1, 3, 0, 2, 0.2)
      M.drawFacetedBone(quad, 8, tri, 6, pal, 1.4, 1, 3)
      M.drawClothPanel(quad, 8, gr.robeLit, 24, 18, 74, 68, pal, 1.5, 1, 7, pal.robeRim)
      M.drawSoulGem(64, 64, 8, 12, pal, 0.5)
      M.drawReliquaryStud(92, 34, 3.2, pal, 0.8)
      vg.beginPath(); vg.moveTo(16, 98); vg.lineTo(112, 92)
      M.drawSpectralEnergyStroke(pal, 2.4, 0.42, 0.9)
      M.drawLinkChain(20, 108, 108, 108, 6, 6, pal)
      M.setDynRadRGBA(M.SHARED.dynGlowRad, 64, 64, 2, 64, 64, 32, 0, 0.8, 0.8, 0.6, 0)
      vg.setFillGradient(M.SHARED.dynGlowRad)
      vg.fillCircle(64, 64, 32, 16)
      vg.setFillGradient(nil)
    end

    lg.setCanvas(testC)
    -- Warmup (carrega shaders/buffers fora da janela medida)
    for w = 1, 20 do
      local p, g = M.selectPalette(w % 4 == 0, w % 4 == 2, w % 4 == 3)
      drawAll(p, g)
    end

    love.math.triangulate = function(...)
      triCalls = triCalls + 1
      return origTri(...)
    end

    local prevJit = jit and jit.status and jit.status()
    if jit and jit.off then jit.off(); jit.flush() end
    collectgarbage("collect")
    collectgarbage("collect")
    collectgarbage("stop")
    local memBefore = collectgarbage("count")
    for f = 1, 120 do
      local m = f % 4
      local p, g = M.selectPalette(m == 0, m == 2, m == 3)
      drawAll(p, g)
    end
    local memAfter = collectgarbage("count")
    collectgarbage("restart")
    if prevJit and jit and jit.on then jit.on() end
    deltaKb = memAfter - memBefore
    if deltaKb < 0 then deltaKb = 0 end

    assert(triCalls == 0, "Expected tri=0, got " .. tostring(triCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  love.math.triangulate = origTri
  lg.setCanvas(prevC)
  if testC then testC:release() end

  if not ok then
    print("[UNIT BOSS4 FASE1 ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 FASE1 ZERO-GC] OK 120f delta=%.2fKB tri=%d pals=4", deltaKb, triCalls))
  return true
end

return M
