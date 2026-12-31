-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Shared Constants, 4 Gothic-Ink Obscure Palettes, Pre-compiled Gradients,
-- Scratch Polygons & Zero-GC Anatomical Bone Primitives.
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
-- 0. Helpers Matemáticos Básicos (disponíveis para geração estática no load)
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

-- ============================================================================
-- 1. Constantes de Geometria, Rig Colossal (+50%) & Ritmo de Animação
-- ============================================================================
M.BODY_SCALE = 1.80           -- +50% exato sobre 1.20
M.INTRO_DURATION = 360
M.DEATH_DURATION = 360

M.FOOT_LOCAL_Y = 74           -- plano dos pés no solo (74 * 1.80 = 133.2px)
M.SKULL_LOCAL_Y = -37         -- centro anatômico do crânio

-- Elipse orbital das lanternas deslocada abaixo da linha do rosto (-37) para zero oclusão do crânio
M.LANTERN_ORBIT_Y = 34        -- era 14
M.LANTERN_ORBIT_ASPECT = 0.42 -- era 0.44
M.LANTERN_ORBIT_DIST = 168    -- era 112 (112 * 1.50 = 168)

-- Pivôs das foices (P1/P2 única na mão direita vs P3 simetria lateral)
M.SCYTHE_PIVOT_X = 28         -- era 36 (encaixe exato na mão direita)
M.SCYTHE_PIVOT_Y = -14        -- era -10
M.DUAL_SCYTHE_PIVOT_X = 32    -- era 42
M.DUAL_SCYTHE_PIVOT_Y = -12   -- era -8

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

-- Definições estáticas legadas dos 3 pares de asas serafínicas (mantidas p/ retrocompat até Fase 3)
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

-- 5 pares de costelas anatômicas (drop mantido p/ retrocompat com renderer antigo até Fase 3)
M.RIB_DEFS = {
  { y = -21.5, halfW = 10.8, midDrop = 0.8, endDrop = 2.6, drop = 2.6, thick = 2.1 },
  { y = -17.0, halfW = 11.8, midDrop = 1.1, endDrop = 2.9, drop = 2.9, thick = 2.1 },
  { y = -12.5, halfW = 11.6, midDrop = 1.3, endDrop = 3.0, drop = 3.0, thick = 2.0 },
  { y =  -8.0, halfW = 10.2, midDrop = 1.4, endDrop = 2.8, drop = 2.8, thick = 1.8 },
  { y =  -3.8, halfW =  8.0, midDrop = 1.1, endDrop = 2.2, drop = 2.2, thick = 1.6 },
}

-- 4 vértebras lombares empilhadas
M.LUMBAR_DEFS = {
  { y = -0.5, hw = 3.6, h = 2.0, procW = 1.4 },
  { y =  2.2, hw = 3.9, h = 2.0, procW = 1.6 },
  { y =  4.9, hw = 4.2, h = 2.1, procW = 1.7 },
  { y =  7.6, hw = 4.5, h = 2.1, procW = 1.5 },
}

-- 6 fragmentos orbitais legados da Fase 3 (mantidos p/ retrocompat até Fase 3/4)
M.SHARD_ORBIT_DEFS = {
  { phase = 0.0000, rx = 28, ry = 13, sz = 5.6, rotBias =  0.20 },
  { phase = 1.0472, rx = 31, ry = 14, sz = 4.8, rotBias = -0.35 },
  { phase = 2.0944, rx = 27, ry = 12, sz = 5.4, rotBias =  0.42 },
  { phase = 3.1416, rx = 30, ry = 14, sz = 5.0, rotBias = -0.18 },
  { phase = 4.1888, rx = 26, ry = 12, sz = 5.8, rotBias =  0.30 },
  { phase = 5.2360, rx = 29, ry = 13, sz = 4.6, rotBias = -0.40 },
}

-- 36 puffs determinísticos de névoa negra (P2/P3) — gerados uma única vez no load
M.DARK_MIST_PUFFS = {}
for i = 1, 36 do
  local h1 = hashUnit(i * 1.73 + 0.19)
  local h2 = hashUnit(i * 2.91 + 0.41)
  local h3 = hashUnit(i * 4.37 + 0.67)
  local h4 = hashUnit(i * 5.63 + 0.83)
  local h5 = hashUnit(i * 7.11 + 0.29)

  local zone, layer, p2Active, bx, by, rx, ry, driftX, riseY, speed, alphaMax
  if i <= 14 then
    zone = "GROUND"
    layer = (i <= 8) and "BACK" or "FRONT"
    p2Active = (i <= 10)
    local slot = (i - 1) / 13
    bx = lerp(-46, 46, slot) + (h1 - 0.5) * 6.0
    by = lerp(66, 78, h2)
    rx = lerp(22, 38, h3)
    ry = lerp(10, 18, h4)
    driftX = lerp(-6, 6, h5)
    riseY = lerp(6, 16, h2)
    speed = lerp(0.012, 0.022, h3)
    alphaMax = lerp(0.46, 0.68, h4)
  elseif i <= 28 then
    zone = "TORSO"
    layer = (i <= 22) and "BACK" or "FRONT"
    p2Active = (i <= 23)
    local slot = (i - 15) / 13
    bx = lerp(-40, 40, slot) + (h1 - 0.5) * 6.0
    by = lerp(-16, 48, h2)
    rx = lerp(18, 30, h3)
    ry = lerp(16, 28, h4)
    driftX = lerp(-8, 8, h5)
    riseY = lerp(18, 34, h2)
    speed = lerp(0.015, 0.028, h3)
    alphaMax = lerp(0.38, 0.60, h4)
  else
    zone = "HOOD"
    layer = (i <= 33) and "BACK" or "FRONT"
    p2Active = (i <= 30)
    if layer == "FRONT" then
      -- Enquadra ombros/capuz lateralmente sem encobrir o rosto do crânio
      local side = (i % 2 == 0) and 1 or -1
      bx = side * lerp(18, 36, h1)
    else
      local slot = (i - 29) / 4
      bx = lerp(-34, 34, slot) + (h1 - 0.5) * 5.0
    end
    by = lerp(-52, -16, h2)
    rx = lerp(16, 26, h3)
    ry = lerp(14, 24, h4)
    driftX = lerp(-7, 7, h5)
    riseY = lerp(14, 26, h2)
    speed = lerp(0.016, 0.026, h3)
    alphaMax = lerp(0.34, 0.54, h4)
  end

  M.DARK_MIST_PUFFS[i] = {
    zone = zone,
    layer = layer,
    p2Active = p2Active,
    bx = bx,
    by = by,
    rx = rx,
    ry = ry,
    driftX = driftX,
    riseY = riseY,
    speed = speed,
    phase = hashUnit(i * 9.47 + 0.13),
    alphaMax = alphaMax,
  }
end

-- 14 filamentos ultrafinos da Fase 3 (aura tênue entrelaçada à névoa negra)
M.ABYSS_FILAMENTS = {}
for i = 1, 14 do
  local h1 = hashUnit(i * 2.13 + 0.31)
  local h2 = hashUnit(i * 3.59 + 0.57)
  local h3 = hashUnit(i * 5.03 + 0.79)
  local h4 = hashUnit(i * 6.81 + 0.11)
  local h5 = hashUnit(i * 8.27 + 0.43)
  local layer = (i <= 8) and "BACK" or "FRONT"
  local x0, y0
  if layer == "BACK" then
    x0 = lerp(-40, 40, (i - 1) / 7) + (h1 - 0.5) * 4.0
    y0 = lerp(-18, 70, h2)
  else
    -- Lateralizados para nunca cruzar as órbitas oculares
    local side = (i % 2 == 0) and 1 or -1
    x0 = side * lerp(15, 34, h1)
    y0 = lerp(6, 70, h2)
  end

  M.ABYSS_FILAMENTS[i] = {
    layer = layer,
    x0 = x0,
    y0 = y0,
    len = lerp(28, 60, h3),
    baseAng = -PI * 0.5 + lerp(-0.58, 0.58, h4),
    curveAmp = lerp(3.5, 7.8, h5),
    freq = lerp(0.95, 1.75, h1),
    speed = lerp(0.045, 0.095, h2),
    lifeSpeed = lerp(0.010, 0.020, h3),
    phase = hashUnit(i * 11.17 + 0.23),
    width = lerp(0.42, 0.68, h4),
    isBloodTint = (i % 2 == 0),
  }
end

-- ============================================================================
-- 2. 4 Paletas Obscuras Gothic-Ink (P1 Ref. Exata, P2 Véu Negro, P3 Abismo, Vuln)
--    Todas as chaves legadas preservadas + 15 chaves obscuras novas.
-- ============================================================================
M.PALS = {
  p1 = {
    key = "p1",
    ink    = "#0b0c10",
    ao     = "rgba(6, 7, 11, 0.56)",
    bounce = "rgba(58, 214, 219, 0.14)",

    robeInk    = "#0b0c10",
    robeVoid   = "#101116",
    robeDeep   = "#191a21",
    robeMid    = "#262831",
    robeLit    = "#343742",
    robeRim    = "#484c59",
    robeInside = "#0e0f14",
    stoleDeep  = "#15161c",
    stoleMid   = "#22242c",
    stoleLit   = "#31343e",

    steelInk  = "#0c0e13",
    steelDark = "#141a21",
    steelMid  = "#222c36",
    steelLit  = "#313e4b",
    steelEdge = "#7a95a3",

    goldShadow = "#664e22",
    goldDark   = "#82632d",
    goldMid    = "#9c793b",
    goldLit    = "#d8b36a",
    goldHi     = "#f0d79c",

    boneInk    = "#0d0f14",
    boneShadow = "#5c5f68",
    boneShade  = "#8e9198",
    boneMid    = "#b6b9be",
    boneLit    = "#d2d5da",
    boneHi     = "#e6e8ec",

    hornDark = "#191a21",
    hornMid  = "#343742",
    hornLit  = "#5c5f68",
    hornTip  = "#b6b9be",

    soulDeep        = "#0b3d42",
    soulMid         = "#1f9fa8",
    soulBright      = "#3ad6db",
    soulGlow        = "#93f5f5",
    soulCore        = "#d8ffff",
    wingMembrane    = "rgba(18, 22, 28, 0.42)",
    wingMembraneMid = "rgba(31, 159, 168, 0.24)",
    wingEdge        = "#3ad6db",
    wingSpine       = "#b6b9be",
    wingTip         = "#d8ffff",

    -- Cristal da foice na P1: Ciano lapidado fiel à referência
    crystalDeep   = "#0f474e",
    crystalDark   = "#156770",
    crystalMid    = "#1f9fa8",
    crystalBright = "#3ad6db",
    crystalHigh   = "#93f5f5",
    crystalGlint  = "#d8ffff",

    eyeRim    = "#08090d",
    eyeGlow   = "#3ad6db",
    eyeCore   = "#d8ffff",
    haloOuter = "#9c793b",
    haloInner = "#f0d79c",
    haloCore  = "#3ad6db",

    hpArcBg   = "rgba(11, 12, 16, 0.74)",
    hpArcFill = "#3ad6db",
    hpArcRim  = "#d8b36a",

    -- Novas chaves obscuras
    eyeVoid         = "#08090d",
    eyePinpoint     = "#08090d",
    eyePinpointCore = "#08090d",
    eyeBloodDeep    = "#08090d",
    eyeBloodMid     = "#08090d",
    eyeBloodBright  = "#08090d",
    bloodTear       = "#08090d",
    bloodTearDark   = "#08090d",
    mistCore        = "#0c0e14",
    mistMid         = "#141720",
    mistOuter       = "rgba(12, 14, 20, 0)",
    filamentAura    = "rgba(140, 165, 175, 0)",
    filamentMid     = "rgba(190, 210, 220, 0)",
    filamentCore    = "rgba(220, 235, 242, 0)",
    filamentBlood   = "rgba(122, 16, 24, 0)",
  },

  p2 = {
    key = "p2",
    ink    = "#07080b",
    ao     = "rgba(4, 4, 7, 0.68)",
    bounce = "rgba(125, 29, 40, 0.14)",

    robeInk    = "#06070a",
    robeVoid   = "#090a0e",
    robeDeep   = "#101116",
    robeMid    = "#1a1b22",
    robeLit    = "#24262f",
    robeRim    = "#323540",
    robeInside = "#07080b",
    stoleDeep  = "#0d0e13",
    stoleMid   = "#17181f",
    stoleLit   = "#22242d",

    steelInk  = "#07080b",
    steelDark = "#0e1218",
    steelMid  = "#182028",
    steelLit  = "#242e38",
    steelEdge = "#4c636e",

    goldShadow = "#4b391a",
    goldDark   = "#634a22",
    goldMid    = "#7d5f2d",
    goldLit    = "#aa8a4f",
    goldHi     = "#c7aa70",

    boneInk    = "#08090c",
    boneShadow = "#42444d",
    boneShade  = "#6d7078",
    boneMid    = "#91949b",
    boneLit    = "#aeb1b7",
    boneHi     = "#c5c8ce",

    hornDark = "#101116",
    hornMid  = "#24262f",
    hornLit  = "#42444d",
    hornTip  = "#91949b",

    -- Chaves legadas em tons sombrios/fumê (sem vermelho neon)
    soulDeep        = "#1b070a",
    soulMid         = "#4f121a",
    soulBright      = "#7d1d28",
    soulGlow        = "#a3323e",
    soulCore        = "#d4828a",
    wingMembrane    = "rgba(14, 12, 18, 0.48)",
    wingMembraneMid = "rgba(125, 29, 40, 0.24)",
    wingEdge        = "#7d1d28",
    wingSpine       = "#91949b",
    wingTip         = "#d4828a",

    -- Cristal da foice na P2: Turquesa-sepulcral escurecido (ZERO neon vermelho no corpo/foice)
    crystalDeep   = "#0a2f34",
    crystalDark   = "#0f4850",
    crystalMid    = "#187179",
    crystalBright = "#249ea6",
    crystalHigh   = "#5ec2c7",
    crystalGlint  = "#9ae0e3",

    eyeRim    = "#06070a",
    eyeGlow   = "#9e121a",
    eyeCore   = "#d62828",
    haloOuter = "#7d5f2d",
    haloInner = "#a3323e",
    haloCore  = "#7d1d28",

    hpArcBg   = "rgba(7, 8, 11, 0.78)",
    hpArcFill = "#7d1d28",
    hpArcRim  = "#aa8a4f",

    -- Novas chaves obscuras
    eyeVoid         = "#06070a",
    eyePinpoint     = "#8a0b12",
    eyePinpointCore = "#c41e26",
    eyeBloodDeep    = "#2b0306",
    eyeBloodMid     = "#5c070e",
    eyeBloodBright  = "#8f1119",
    bloodTear       = "#450409",
    bloodTearDark   = "#210205",
    mistCore        = "#050609",
    mistMid         = "#0e1017",
    mistOuter       = "rgba(10, 12, 18, 0)",
    filamentAura    = "rgba(140, 165, 175, 0)",
    filamentMid     = "rgba(190, 210, 220, 0)",
    filamentCore    = "rgba(220, 235, 242, 0)",
    filamentBlood   = "rgba(122, 16, 24, 0)",
  },

  p3 = {
    key = "p3",
    ink    = "#050508",
    ao     = "rgba(2, 2, 4, 0.76)",
    bounce = "rgba(110, 17, 29, 0.16)",

    robeInk    = "#040407",
    robeVoid   = "#060609",
    robeDeep   = "#0b0c10",
    robeMid    = "#121319",
    robeLit    = "#1a1c24",
    robeRim    = "#2a2c37",
    robeInside = "#040406",
    stoleDeep  = "#090a0e",
    stoleMid   = "#101117",
    stoleLit   = "#181a22",

    steelInk  = "#050608",
    steelDark = "#090c11",
    steelMid  = "#12181f",
    steelLit  = "#1d252e",
    steelEdge = "#3c4e57",

    goldShadow = "#3a2d16",
    goldDark   = "#4e3b1d",
    goldMid    = "#654d26",
    goldLit    = "#8b7143",
    goldHi     = "#a68d5e",

    boneInk    = "#050608",
    boneShadow = "#33343c",
    boneShade  = "#575860",
    boneMid    = "#787a82",
    boneLit    = "#93969e",
    boneHi     = "#adb0b8",

    hornDark = "#0b0c10",
    hornMid  = "#1a1c24",
    hornLit  = "#33343c",
    hornTip  = "#787a82",

    -- Chaves legadas em tons abissais fumê (sem neon)
    soulDeep        = "#140407",
    soulMid         = "#3d0a12",
    soulBright      = "#6e111d",
    soulGlow        = "#962634",
    soulCore        = "#c97882",
    wingMembrane    = "rgba(9, 8, 13, 0.54)",
    wingMembraneMid = "rgba(110, 17, 29, 0.28)",
    wingEdge        = "#6e111d",
    wingSpine       = "#787a82",
    wingTip         = "#c97882",

    -- Cristal da foice na P3: Turquesa profundo quase opaco
    crystalDeep   = "#072125",
    crystalDark   = "#0b343a",
    crystalMid    = "#12535a",
    crystalBright = "#1a747b",
    crystalHigh   = "#428e94",
    crystalGlint  = "#70b0b5",

    eyeRim    = "#050507",
    eyeGlow   = "#9e121a",
    eyeCore   = "#68070e",
    haloOuter = "#654d26",
    haloInner = "#962634",
    haloCore  = "#6e111d",

    hpArcBg   = "rgba(5, 5, 8, 0.82)",
    hpArcFill = "#6e111d",
    hpArcRim  = "#8b7143",

    -- Novas chaves obscuras
    eyeVoid         = "#050507",
    eyePinpoint     = "#780a12",
    eyePinpointCore = "#a81620",
    eyeBloodDeep    = "#2e0206",
    eyeBloodMid     = "#68070e",
    eyeBloodBright  = "#9e121a",
    bloodTear       = "#7a0812",
    bloodTearDark   = "#2b0206",
    mistCore        = "#030306",
    mistMid         = "#090a10",
    mistOuter       = "rgba(7, 8, 13, 0)",
    filamentAura    = "rgba(22, 16, 26, 0.34)",
    filamentMid     = "rgba(92, 22, 32, 0.30)",
    filamentCore    = "rgba(155, 164, 178, 0.36)",
    filamentBlood   = "rgba(128, 20, 30, 0.42)",
  },

  vuln = {
    key = "vuln",
    ink    = "#0d1014",
    ao     = "rgba(6, 8, 11, 0.48)",
    bounce = "rgba(96, 109, 120, 0.10)",

    robeInk    = "#0e1217",
    robeVoid   = "#161b21",
    robeDeep   = "#232931",
    robeMid    = "#323a44",
    robeLit    = "#434d59",
    robeRim    = "#5b6673",
    robeInside = "#151a20",
    stoleDeep  = "#1c2128",
    stoleMid   = "#293039",
    stoleLit   = "#39424d",

    steelInk  = "#0f1318",
    steelDark = "#1d232a",
    steelMid  = "#303842",
    steelLit  = "#46515c",
    steelEdge = "#7e8991",

    goldShadow = "#43474d",
    goldDark   = "#575c63",
    goldMid    = "#70767d",
    goldLit    = "#8d949c",
    goldHi     = "#aeb5bd",

    boneInk    = "#101419",
    boneShadow = "#444b54",
    boneShade  = "#68717b",
    boneMid    = "#869099",
    boneLit    = "#a4aeb6",
    boneHi     = "#c2cbd1",

    hornDark = "#1d232a",
    hornMid  = "#323a44",
    hornLit  = "#5b6673",
    hornTip  = "#a4aeb6",

    soulDeep        = "#1d2429",
    soulMid         = "#3b474f",
    soulBright      = "#606d78",
    soulGlow        = "#7c8894",
    soulCore        = "#9aa6b0",
    wingMembrane    = "rgba(30, 36, 44, 0.36)",
    wingMembraneMid = "rgba(73, 84, 95, 0.26)",
    wingEdge        = "#606d78",
    wingSpine       = "#869099",
    wingTip         = "#c2cbd1",

    crystalDeep   = "#22282f",
    crystalDark   = "#343d46",
    crystalMid    = "#49545f",
    crystalBright = "#606d78",
    crystalHigh   = "#7c8894",
    crystalGlint  = "#9aa6b0",

    eyeRim    = "#0c0f13",
    eyeGlow   = "#49545f",
    eyeCore   = "#869099",
    haloOuter = "#606d78",
    haloInner = "#8d949c",
    haloCore  = "#9aa6b0",

    hpArcBg   = "rgba(13, 16, 20, 0.68)",
    hpArcFill = "#606d78",
    hpArcRim  = "#8d949c",

    -- Novas chaves obscuras
    eyeVoid         = "#0c0f13",
    eyePinpoint     = "#0c0f13",
    eyePinpointCore = "#0c0f13",
    eyeBloodDeep    = "#0c0f13",
    eyeBloodMid     = "#0c0f13",
    eyeBloodBright  = "#0c0f13",
    bloodTear       = "#0c0f13",
    bloodTearDark   = "#0c0f13",
    mistCore        = "#1c2128",
    mistMid         = "#262c34",
    mistOuter       = "rgba(28, 33, 40, 0)",
    filamentAura    = "rgba(0, 0, 0, 0)",
    filamentMid     = "rgba(0, 0, 0, 0)",
    filamentCore    = "rgba(0, 0, 0, 0)",
    filamentBlood   = "rgba(0, 0, 0, 0)",
  },
}

-- ============================================================================
-- 3. Construtores de Descritores de Gradiente (Zero-GC)
-- ============================================================================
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
    -- Legados preservados (19)
    robeLit      = makeLinDesc(vg.compileStops({ { 0.0, pal.robeLit }, { 0.50, pal.robeMid }, { 1.0, pal.robeDeep } })),
    robeMid      = makeLinDesc(vg.compileStops({ { 0.0, pal.robeMid }, { 0.55, pal.robeDeep }, { 1.0, pal.robeVoid } })),
    robeShade    = makeLinDesc(vg.compileStops({ { 0.0, pal.robeDeep }, { 0.60, pal.robeVoid }, { 1.0, pal.robeInk } })),
    hoodInner    = makeLinDesc(vg.compileStops({ { 0.0, pal.robeInside }, { 0.50, pal.robeVoid }, { 1.0, pal.robeInk } })),
    steelPlate   = makeLinDesc(vg.compileStops({ { 0.0, pal.steelLit }, { 0.48, pal.steelMid }, { 1.0, pal.steelDark } })),
    goldTrim     = makeLinDesc(vg.compileStops({ { 0.0, pal.goldHi }, { 0.48, pal.goldLit }, { 1.0, pal.goldShadow } })),
    boneLit      = makeLinDesc(vg.compileStops({ { 0.0, pal.boneHi }, { 0.52, pal.boneLit }, { 1.0, pal.boneMid } })),
    boneShade    = makeLinDesc(vg.compileStops({ { 0.0, pal.boneMid }, { 0.55, pal.boneShade }, { 1.0, pal.boneShadow } })),
    hornGrad     = makeLinDesc(vg.compileStops({ { 0.0, pal.hornDark }, { 0.55, pal.hornMid }, { 0.88, pal.hornLit }, { 1.0, pal.hornTip } })),
    soulCore     = makeRadDesc(vg.compileStops({ { 0.00, pal.soulCore }, { 0.32, pal.soulGlow }, { 0.72, pal.soulBright }, { 1.00, pal.soulDeep } })),
    soulAura     = makeRadDesc(vg.compileStops({ { 0.00, pal.soulGlow }, { 0.45, pal.soulBright }, { 0.78, "rgba(0, 0, 0, 0.14)" }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    eyeGlow      = makeRadDesc(vg.compileStops({ { 0.00, pal.eyeCore }, { 0.42, pal.eyeGlow }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    mouthFlame   = makeRadDesc(vg.compileStops({ { 0.00, pal.soulCore }, { 0.48, pal.soulGlow }, { 1.00, pal.soulBright } })),
    wingPlume    = makeLinDesc(vg.compileStops({ { 0.00, pal.wingSpine }, { 0.45, pal.wingEdge }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    scytheEdge   = makeLinDesc(vg.compileStops({ { 0.00, pal.steelMid }, { 0.36, pal.steelEdge }, { 0.74, pal.boneHi }, { 1.00, "#ffffff" } })),
    scythePlasma = makeLinDesc(vg.compileStops({ { 0.00, pal.crystalGlint }, { 0.45, pal.crystalBright }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    lanternCore  = makeRadDesc(vg.compileStops({ { 0.00, pal.soulCore }, { 0.42, pal.soulGlow }, { 0.88, pal.soulBright }, { 1.00, pal.soulDeep } })),
    lanternAura  = makeRadDesc(vg.compileStops({ { 0.00, pal.soulBright }, { 0.55, "rgba(0, 0, 0, 0.16)" }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    haloGlow     = makeRadDesc(vg.compileStops({ { 0.00, pal.haloInner }, { 0.52, pal.haloCore }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    -- Novos gradientes obscuros / anatômicos (6)
    mistPlume    = makeRadDesc(vg.compileStops({ { 0.00, pal.mistCore }, { 0.48, pal.mistMid }, { 1.00, pal.mistOuter } })),
    mistGround   = makeRadDesc(vg.compileStops({ { 0.00, pal.mistCore }, { 0.62, pal.mistMid }, { 1.00, pal.mistOuter } })),
    eyeBlood     = makeRadDesc(vg.compileStops({ { 0.00, pal.eyeBloodBright }, { 0.58, pal.eyeBloodMid }, { 1.00, pal.eyeBloodDeep } })),
    cloakBack    = makeLinDesc(vg.compileStops({ { 0.00, pal.robeDeep }, { 0.55, pal.robeVoid }, { 1.00, pal.robeInk } })),
    cloakShawl   = makeLinDesc(vg.compileStops({ { 0.00, pal.robeLit }, { 0.50, pal.robeMid }, { 1.00, pal.robeDeep } })),
    skullShade   = makeLinDesc(vg.compileStops({ { 0.00, pal.robeDeep }, { 0.34, pal.boneShade }, { 0.72, pal.boneMid }, { 1.00, pal.boneLit } })),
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
    { 0.00, "rgba(2, 6, 10, 0.34)" },
    { 0.55, "rgba(6, 14, 20, 0.14)" },
    { 1.00, "rgba(0, 0, 0, 0)" },
  })),
  shadowContact = makeRadDesc(vg.compileStops({
    { 0.00, "rgba(0, 0, 0, 0.42)" },
    { 0.65, "rgba(4, 10, 16, 0.16)" },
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
-- 5. Buffers Scratch de Polígonos (zero alocações por frame)
--    Definidos antes das primitivas ósseas para ligação limpa de upvalues.
-- ============================================================================
M.POLY = {
  -- Legados preservados (18)
  TRI           = { 0, 0, 0, 0, 0, 0 },
  QUAD          = { 0, 0, 0, 0, 0, 0, 0, 0 },
  PENT          = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  HEX           = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  OCT           = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  HOOD          = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  MASK          = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  ROBE_L        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  ROBE_R        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  WING_RACHIS   = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  WING_PLUME    = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  RIB           = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  PAULDRON      = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  SLEEVE        = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  GAUNTLET      = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  BLADE_SEG     = { 0, 0, 0, 0, 0, 0, 0, 0 },
  LANTERN       = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  CHAIN_BUF     = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  -- Novos buffers anatômicos / obscuros (8)
  BONE_QUAD     = { 0, 0, 0, 0, 0, 0, 0, 0 },
  BONE_SHADE    = { 0, 0, 0, 0, 0, 0, 0, 0 },
  CLOAK_SEG     = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  PELVIS_WING   = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  CRYSTAL_FACET = { 0, 0, 0, 0, 0, 0, 0, 0 },
  FILAMENT_PTS  = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
  BLOOD_TEAR    = { 0, 0, 0, 0, 0, 0, 0, 0 },
  MIST_OVAL     = { 0, 0, 0, 0, 0, 0, 0, 0 },
}

local POLY_TRI        = M.POLY.TRI
local POLY_PENT       = M.POLY.PENT
local POLY_BONE_QUAD  = M.POLY.BONE_QUAD
local POLY_BONE_SHADE = M.POLY.BONE_SHADE

-- ============================================================================
-- 6. Primitivas Gothic-Ink Legadas + 4 Novas Primitivas Ósseas Anatômicas
--    (100% Zero-GC, estritamente convexas, zero vg.setShadow)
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

-- Traço espectral limpo em 2-3 passes (substitui qualquer uso de vg.setShadow)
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

-- ----------------------------------------------------------------------------
-- Helpers internos estáticos p/ as 4 primitivas anatômicas Zero-GC
-- ----------------------------------------------------------------------------
local function writeSegmentQuad(x0, y0, x1, y1, hw0, hw1, buf)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.1 then return nil end
  local ux, uy = dx / len, dy / len
  local nx, ny = uy, -ux
  local w0 = max(0.05, hw0)
  local w1 = max(0.05, hw1)
  buf[1], buf[2] = x0 + nx * w0, y0 + ny * w0
  buf[3], buf[4] = x0 - nx * w0, y0 - ny * w0
  buf[5], buf[6] = x1 - nx * w1, y1 - ny * w1
  buf[7], buf[8] = x1 + nx * w1, y1 + ny * w1
  return ux, uy, nx, ny, len
end

local function writeSegmentTipTri(x0, y0, x1, y1, hw0, buf)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.1 then return false end
  local ux, uy = dx / len, dy / len
  local nx, ny = uy, -ux
  local w0 = max(0.05, hw0)
  buf[1], buf[2] = x0 + nx * w0, y0 + ny * w0
  buf[3], buf[4] = x1, y1
  buf[5], buf[6] = x0 - nx * w0, y0 - ny * w0
  return true
end

-- Palma pentágono estritamente convexa (mão aberta; local -X = polegar, +X = externo)
local HAND_OPEN_PALM = {
  -1.6, 0.0,
   1.6, 0.0,
   3.2, 3.0,
   0.6, 4.6,
  -2.5, 3.4,
}

-- 5 dedos curvados em garra (polegar + indicador + médio + anelar + mínimo)
local HAND_OPEN_FINGERS = {
  { x0 = -2.1, y0 = 2.3, x1 = -3.9, y1 = 5.0, x2 = -4.6, y2 =  8.2, hw0 = 0.80, hw1 = 0.65, shade = false },
  { x0 = -1.1, y0 = 3.7, x1 = -2.0, y1 = 7.8, x2 = -1.6, y2 = 11.6, hw0 = 0.72, hw1 = 0.58, shade = false },
  { x0 =  0.4, y0 = 4.2, x1 =  0.0, y1 = 9.0, x2 =  0.8, y2 = 13.2, hw0 = 0.74, hw1 = 0.60, shade = false },
  { x0 =  1.7, y0 = 3.7, x1 =  1.9, y1 = 8.2, x2 =  2.8, y2 = 12.0, hw0 = 0.68, hw1 = 0.54, shade = true  },
  { x0 =  2.8, y0 = 2.9, x1 =  3.7, y1 = 6.6, x2 =  4.5, y2 =  9.6, hw0 = 0.62, hw1 = 0.48, shade = true  },
}

-- 4 dedos frontais paralelos abraçando a haste da foice
local GRIP_FINGER_Y = { -3.75, -1.25, 1.25, 3.75 }

-- 5 raios de metatarsos/falanges abertos em leque (de -4.8*side até +6.6*side, base ~ay+8.0)
local FOOT_TOE_DEFS = {
  { x0 = -2.4, y0 = 2.6, x1 = -4.0, y1 = 5.6, x2 = -4.8, y2 = 7.9, hw0 = 0.92, hw1 = 0.80, shade = false },
  { x0 = -1.1, y0 = 2.8, x1 = -1.7, y1 = 5.8, x2 = -2.0, y2 = 8.1, hw0 = 0.78, hw1 = 0.66, shade = false },
  { x0 =  0.3, y0 = 2.8, x1 =  0.9, y1 = 5.8, x2 =  1.2, y2 = 8.0, hw0 = 0.76, hw1 = 0.64, shade = false },
  { x0 =  1.6, y0 = 2.7, x1 =  3.2, y1 = 5.5, x2 =  4.0, y2 = 7.6, hw0 = 0.72, hw1 = 0.60, shade = true  },
  { x0 =  2.8, y0 = 2.5, x1 =  5.3, y1 = 4.9, x2 =  6.6, y2 = 6.8, hw0 = 0.66, hw1 = 0.54, shade = true  },
}

-- 1. Osso longo anatômico com epífises bilobadas e contorno contínuo (zero emendas internas)
function M.drawAnatomicalBone(x0, y0, x1, y1, shaftW, cond0, cond1, pal, isShadowPass, shadedSide)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.2 then return end

  local ux, uy = dx / len, dy / len
  local nx, ny = uy, -ux
  local hw = max(0.35, (shaftW or 2.4) * 0.5)
  local c0 = max(0, cond0 or 0)
  local c1 = max(0, cond1 or 0)
  local c0Off, c0Rad = c0 * 0.44, c0 * 0.62
  local c1Off, c1Rad = c1 * 0.44, c1 * 0.62
  local s = (shadedSide and shadedSide < 0) and -1 or 1

  if isShadowPass then
    vg.setFillColor(pal.ink)
    if writeSegmentQuad(x0, y0, x1, y1, hw, hw, POLY_BONE_QUAD) then
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
    end
    if c0Rad > 0.1 then
      vg.fillCircle(x0, y0, c0 * 0.85, 8)
    end
    if c1Rad > 0.1 then
      vg.fillCircle(x1, y1, c1 * 0.85, 8)
    end
    return
  end

  -- Passe 1: silhouette outline contínuo em pal.boneInk (sem linhas internas na junção diáfise/côndilo)
  local inkPad = 1.05
  vg.setFillColor(pal.boneInk)
  if writeSegmentQuad(x0, y0, x1, y1, hw + inkPad, hw + inkPad, POLY_BONE_QUAD) then
    tracePolyN(POLY_BONE_QUAD, 8)
    vg.fill()
  end
  if c0Rad > 0.1 then
    vg.fillCircle(x0 + nx * c0Off, y0 + ny * c0Off, c0Rad + inkPad, 10)
    vg.fillCircle(x0 - nx * c0Off, y0 - ny * c0Off, c0Rad + inkPad, 10)
  else
    vg.fillCircle(x0, y0, hw + inkPad, 8)
  end
  if c1Rad > 0.1 then
    vg.fillCircle(x1 + nx * c1Off, y1 + ny * c1Off, c1Rad + inkPad, 10)
    vg.fillCircle(x1 - nx * c1Off, y1 - ny * c1Off, c1Rad + inkPad, 10)
  else
    vg.fillCircle(x1, y1, hw + inkPad, 8)
  end

  -- Passe 2: preenchimento base iluminado em pal.boneLit
  vg.setFillColor(pal.boneLit)
  if writeSegmentQuad(x0, y0, x1, y1, hw, hw, POLY_BONE_QUAD) then
    tracePolyN(POLY_BONE_QUAD, 8)
    vg.fill()
  end
  if c0Rad > 0.1 then
    vg.fillCircle(x0 + nx * c0Off, y0 + ny * c0Off, c0Rad, 10)
    vg.fillCircle(x0 - nx * c0Off, y0 - ny * c0Off, c0Rad, 10)
  else
    vg.fillCircle(x0, y0, hw, 8)
  end
  if c1Rad > 0.1 then
    vg.fillCircle(x1 + nx * c1Off, y1 + ny * c1Off, c1Rad, 10)
    vg.fillCircle(x1 - nx * c1Off, y1 - ny * c1Off, c1Rad, 10)
  else
    vg.fillCircle(x1, y1, hw, 8)
  end

  -- Passe 3: sombra anatômica longitudinal no lado shadedSide + meio inferior dos côndilos
  vg.setFillColor(pal.boneShade)
  if s > 0 then
    POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = x0, y0
    POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = x0 + nx * hw, y0 + ny * hw
    POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = x1 + nx * hw, y1 + ny * hw
    POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = x1, y1
  else
    POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = x0 - nx * hw, y0 - ny * hw
    POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = x0, y0
    POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = x1, y1
    POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = x1 - nx * hw, y1 - ny * hw
  end
  tracePolyN(POLY_BONE_SHADE, 8)
  vg.fill()

  if c0Rad > 0.1 then
    -- Lobo sombreado completo + sombra interna sutil no lobo iluminado (estritamente dentro de c0Rad)
    vg.fillCircle(x0 + nx * s * c0Off, y0 + ny * s * c0Off, c0Rad * 0.96, 8)
    vg.fillCircle(
      x0 - nx * s * c0Off + (nx * s * 0.10 + ux * 0.16) * c0Rad,
      y0 - ny * s * c0Off + (ny * s * 0.10 + uy * 0.16) * c0Rad,
      c0Rad * 0.72, 8
    )
  end
  if c1Rad > 0.1 then
    vg.fillCircle(x1 + nx * s * c1Off, y1 + ny * s * c1Off, c1Rad * 0.96, 8)
    vg.fillCircle(
      x1 - nx * s * c1Off + (nx * s * 0.10 + ux * 0.16) * c1Rad,
      y1 - ny * s * c1Off + (ny * s * 0.10 + uy * 0.16) * c1Rad,
      c1Rad * 0.72, 8
    )
  end

  -- Passe 4: fio especular sutil (0.65u) ao longo da face iluminada
  local inset = min(len * 0.25, max(max(c0Rad, c1Rad), hw) * 0.55)
  local hlOff = -s * hw * 0.45
  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.boneHi)
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(x0 + ux * inset + nx * hlOff, y0 + uy * inset + ny * hlOff)
  vg.lineTo(x1 - ux * inset + nx * hlOff, y1 - uy * inset + ny * hlOff)
  vg.stroke()
  vg.pop()
end

-- 2. Mão esquelética aberta com 5 dedos em garra (carpo/metacarpo em pentágono convexo)
function M.drawBoneHandOpen(wx, wy, dirSign, scale, pal, isShadowPass)
  local dir = (dirSign and dirSign < 0) and -1 or 1
  local sc = scale or 1.0
  local ds = dir * sc

  for i = 1, 10, 2 do
    POLY_PENT[i]     = wx + HAND_OPEN_PALM[i] * ds
    POLY_PENT[i + 1] = wy + HAND_OPEN_PALM[i + 1] * sc
  end

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_PENT, 10)
    vg.fill()
    for i = 1, 5 do
      local f = HAND_OPEN_FINGERS[i]
      local px0, py0 = wx + f.x0 * ds, wy + f.y0 * sc
      local px1, py1 = wx + f.x1 * ds, wy + f.y1 * sc
      local px2, py2 = wx + f.x2 * ds, wy + f.y2 * sc
      if writeSegmentQuad(px0, py0, px1, py1, f.hw0 * sc, f.hw1 * sc, POLY_BONE_QUAD) then
        tracePolyN(POLY_BONE_QUAD, 8)
        vg.fill()
      end
      if writeSegmentTipTri(px1, py1, px2, py2, f.hw1 * sc, POLY_TRI) then
        tracePolyN(POLY_TRI, 6)
        vg.fill()
      end
    end
    return
  end

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")

  -- Palma / metacarpo (pentágono convexo + faceta de sombra externa)
  vg.setFillColor(pal.boneLit)
  tracePolyN(POLY_PENT, 10)
  vg.fill()

  POLY_TRI[1], POLY_TRI[2] = POLY_PENT[3], POLY_PENT[4]
  POLY_TRI[3], POLY_TRI[4] = POLY_PENT[5], POLY_PENT[6]
  POLY_TRI[5], POLY_TRI[6] = POLY_PENT[7], POLY_PENT[8]
  vg.setFillColor(pal.boneShade, 0.72)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  vg.setStrokeColor(pal.boneInk)
  vg.setLineWidth(0.95 * sc)
  tracePolyN(POLY_PENT, 10)
  vg.stroke()

  -- 3 sulcos metacarpais sutis
  vg.setStrokeColor(pal.boneShade)
  vg.setLineWidth(0.65 * sc)
  vg.beginPath()
  vg.moveTo(wx - 0.6 * ds, wy + 0.8 * sc); vg.lineTo(wx - 0.9 * ds, wy + 3.4 * sc)
  vg.moveTo(wx + 0.3 * ds, wy + 0.8 * sc); vg.lineTo(wx + 0.4 * ds, wy + 3.9 * sc)
  vg.moveTo(wx + 1.2 * ds, wy + 0.9 * sc); vg.lineTo(wx + 1.8 * ds, wy + 3.3 * sc)
  vg.stroke()

  -- 5 dedos articulados (falange proximal em quad + ponta distal em triângulo convexo)
  local outlineW = 0.85 * sc
  for i = 1, 5 do
    local f = HAND_OPEN_FINGERS[i]
    local px0, py0 = wx + f.x0 * ds, wy + f.y0 * sc
    local px1, py1 = wx + f.x1 * ds, wy + f.y1 * sc
    local px2, py2 = wx + f.x2 * ds, wy + f.y2 * sc
    local baseCol = f.shade and pal.boneMid or pal.boneLit
    local tipCol  = f.shade and pal.boneShade or pal.boneMid

    if writeSegmentQuad(px0, py0, px1, py1, f.hw0 * sc, f.hw1 * sc, POLY_BONE_QUAD) then
      vg.setFillColor(baseCol)
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
      vg.setStrokeColor(pal.boneInk)
      vg.setLineWidth(outlineW)
      vg.stroke()
    end

    if writeSegmentTipTri(px1, py1, px2, py2, f.hw1 * sc, POLY_TRI) then
      vg.setFillColor(tipCol)
      tracePolyN(POLY_TRI, 6)
      vg.fill()
      vg.setStrokeColor(pal.boneInk)
      vg.setLineWidth(outlineW)
      vg.stroke()
    end

    -- Junta interfalangiana
    vg.setFillColor(pal.boneLit)
    vg.fillCircle(px1, py1, f.hw1 * 0.82 * sc, 6)
    vg.setStrokeColor(pal.boneInk)
    vg.setLineWidth(0.55 * sc)
    vg.strokeCircle(px1, py1, f.hw1 * 0.82 * sc, 6)
  end

  vg.pop()
end

-- 3. Mão frontal abraçando a haste da foice (4 dedos paralelos + polegar oposto)
function M.drawBoneHandGrip(cx, cy, shaftHalfW, pal, isShadowPass)
  local sw = shaftHalfW or 3.6
  local xL = cx - sw - 1.2
  local xR = cx + sw + 1.8

  if isShadowPass then
    vg.setFillColor(pal.ink)
    for i = 1, 4 do
      local fy = cy + GRIP_FINGER_Y[i]
      local fhw = (i == 1 or i == 4) and 1.00 or 1.12
      if writeSegmentQuad(xL, fy, xR, fy, fhw, fhw * 0.92, POLY_BONE_QUAD) then
        tracePolyN(POLY_BONE_QUAD, 8)
        vg.fill()
      end
    end
    if writeSegmentQuad(cx - sw - 1.1, cy + 2.3, cx - sw + 3.2, cy + 4.6, 1.05, 0.92, POLY_BONE_QUAD) then
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
    end
    return
  end

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")

  local xMid = cx + sw * 0.15
  for i = 1, 4 do
    local fy = cy + GRIP_FINGER_Y[i]
    local fhw = (i == 1 or i == 4) and 1.00 or 1.12
    local xEnd = xR - ((i == 1 or i == 4) and 0.45 or 0.0)
    if writeSegmentQuad(xL, fy, xEnd, fy, fhw, fhw * 0.92, POLY_BONE_QUAD) then
      vg.setFillColor(pal.boneLit)
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()

      -- Metade inferior sombreada
      POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = xL, fy
      POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = xEnd, fy
      POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = xEnd, fy + fhw * 0.92
      POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = xL, fy + fhw
      vg.setFillColor(pal.boneShade)
      tracePolyN(POLY_BONE_SHADE, 8)
      vg.fill()

      -- Extremidade externa levemente escurecida (dobra sobre a haste)
      POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = xMid, fy - fhw * 0.96
      POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = xEnd, fy - fhw * 0.92
      POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = xEnd, fy + fhw * 0.92
      POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = xMid, fy + fhw * 0.96
      vg.setFillColor(pal.boneMid, 0.55)
      tracePolyN(POLY_BONE_SHADE, 8)
      vg.fill()

      -- Contorno contínuo
      vg.setStrokeColor(pal.boneInk)
      vg.setLineWidth(0.95)
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.stroke()

      -- Sulco interfalangiano
      vg.setStrokeColor(pal.boneInk)
      vg.setLineWidth(0.70)
      vg.beginPath()
      vg.moveTo(xMid, fy - fhw * 0.85)
      vg.lineTo(xMid, fy + fhw * 0.85)
      vg.stroke()
    end
  end

  -- Polegar oposto cruzando levemente na diagonal inferior-esquerda
  local tx0, ty0 = cx - sw - 1.1, cy + 2.3
  local tx1, ty1 = cx - sw + 3.2, cy + 4.6
  if writeSegmentQuad(tx0, ty0, tx1, ty1, 1.05, 0.92, POLY_BONE_QUAD) then
    vg.setFillColor(pal.boneLit)
    tracePolyN(POLY_BONE_QUAD, 8)
    vg.fill()

    local mx, my = (tx0 + tx1) * 0.5, (ty0 + ty1) * 0.5
    local tdx, tdy = tx1 - tx0, ty1 - ty0
    local tlen = sqrt(tdx * tdx + tdy * tdy)
    local tnx, tny = -tdy / tlen, tdx / tlen
    POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = tx0, ty0
    POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = tx1, ty1
    POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = tx1 + tnx * 0.92, ty1 + tny * 0.92
    POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = tx0 + tnx * 1.05, ty0 + tny * 1.05
    vg.setFillColor(pal.boneShade)
    tracePolyN(POLY_BONE_SHADE, 8)
    vg.fill()

    vg.setStrokeColor(pal.boneInk)
    vg.setLineWidth(0.95)
    tracePolyN(POLY_BONE_QUAD, 8)
    vg.stroke()

    vg.setLineWidth(0.65)
    vg.beginPath()
    vg.moveTo(mx - tnx * 0.75, my - tny * 0.75)
    vg.lineTo(mx + tnx * 0.75, my + tny * 0.75)
    vg.stroke()
  end

  vg.pop()
end

-- 4. Pé esquelético com tarso convexo e 5 raios de metatarsos/falanges abertos em leque
function M.drawBoneFoot(ax, ay, side, pal, isShadowPass)
  local s = (side and side < 0) and -1 or 1

  -- Tarso (trapézio convexo)
  POLY_BONE_QUAD[1], POLY_BONE_QUAD[2] = ax - 2.8 * s, ay
  POLY_BONE_QUAD[3], POLY_BONE_QUAD[4] = ax + 2.8 * s, ay
  POLY_BONE_QUAD[5], POLY_BONE_QUAD[6] = ax + 3.5 * s, ay + 2.9
  POLY_BONE_QUAD[7], POLY_BONE_QUAD[8] = ax - 3.2 * s, ay + 2.9

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_BONE_QUAD, 8)
    vg.fill()
    for i = 1, 5 do
      local t = FOOT_TOE_DEFS[i]
      local px0, py0 = ax + t.x0 * s, ay + t.y0
      local px1, py1 = ax + t.x1 * s, ay + t.y1
      local px2, py2 = ax + t.x2 * s, ay + t.y2
      if writeSegmentQuad(px0, py0, px1, py1, t.hw0, t.hw1, POLY_BONE_QUAD) then
        tracePolyN(POLY_BONE_QUAD, 8)
        vg.fill()
      end
      if writeSegmentTipTri(px1, py1, px2, py2, t.hw1, POLY_TRI) then
        tracePolyN(POLY_TRI, 6)
        vg.fill()
      end
    end
    return
  end

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")

  -- Sombra sutil entre os metatarsos (trapézio convexo atrás dos raios)
  POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = ax - 3.0 * s, ay + 2.6
  POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = ax + 3.2 * s, ay + 2.6
  POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = ax + 5.8 * s, ay + 6.4
  POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = ax - 4.3 * s, ay + 6.8
  vg.setFillColor(pal.boneShadow, 0.55)
  tracePolyN(POLY_BONE_SHADE, 8)
  vg.fill()

  -- Tarso
  vg.setFillColor(pal.boneLit)
  tracePolyN(POLY_BONE_QUAD, 8)
  vg.fill()

  POLY_TRI[1], POLY_TRI[2] = ax + 0.4 * s, ay
  POLY_TRI[3], POLY_TRI[4] = ax + 2.8 * s, ay
  POLY_TRI[5], POLY_TRI[6] = ax + 3.5 * s, ay + 2.9
  vg.setFillColor(pal.boneShade, 0.78)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  vg.setStrokeColor(pal.boneInk)
  vg.setLineWidth(0.95)
  tracePolyN(POLY_BONE_QUAD, 8)
  vg.stroke()

  -- 5 raios de metatarsos/falanges com ponta afiada
  for i = 1, 5 do
    local t = FOOT_TOE_DEFS[i]
    local px0, py0 = ax + t.x0 * s, ay + t.y0
    local px1, py1 = ax + t.x1 * s, ay + t.y1
    local px2, py2 = ax + t.x2 * s, ay + t.y2
    local baseCol = t.shade and pal.boneMid or pal.boneLit
    local tipCol  = t.shade and pal.boneShade or pal.boneMid

    if writeSegmentQuad(px0, py0, px1, py1, t.hw0, t.hw1, POLY_BONE_QUAD) then
      vg.setFillColor(baseCol)
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
      vg.setStrokeColor(pal.boneInk)
      vg.setLineWidth(0.95)
      vg.stroke()
    end

    if writeSegmentTipTri(px1, py1, px2, py2, t.hw1, POLY_TRI) then
      vg.setFillColor(tipCol)
      tracePolyN(POLY_TRI, 6)
      vg.fill()
      vg.setStrokeColor(pal.boneInk)
      vg.setLineWidth(0.95)
      vg.stroke()
    end

    -- Junta metatarso-falângica
    vg.setFillColor(pal.boneLit)
    vg.fillCircle(px1, py1, t.hw1 * 0.85, 6)
    vg.setStrokeColor(pal.boneInk)
    vg.setLineWidth(0.55)
    vg.strokeCircle(px1, py1, t.hw1 * 0.85, 6)
  end

  vg.pop()
end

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
  -- Novas chaves obscuras (15)
  "eyeVoid", "eyePinpoint", "eyePinpointCore", "eyeBloodDeep", "eyeBloodMid", "eyeBloodBright",
  "bloodTear", "bloodTearDark", "mistCore", "mistMid", "mistOuter",
  "filamentAura", "filamentMid", "filamentCore", "filamentBlood",
}

local REQUIRED_GRAD_KEYS = {
  "robeLit", "robeMid", "robeShade", "hoodInner", "steelPlate", "goldTrim",
  "boneLit", "boneShade", "hornGrad", "soulCore", "soulAura", "eyeGlow",
  "mouthFlame", "wingPlume", "scytheEdge", "scythePlasma",
  "lanternCore", "lanternAura", "haloGlow",
  -- Novos gradientes obscuros / anatômicos (6)
  "mistPlume", "mistGround", "eyeBlood", "cloakBack", "cloakShawl", "skullShade",
}

local REQUIRED_POLY_KEYS = {
  "TRI", "QUAD", "PENT", "HEX", "OCT", "HOOD", "MASK", "ROBE_L", "ROBE_R",
  "WING_RACHIS", "WING_PLUME", "RIB", "PAULDRON", "SLEEVE", "GAUNTLET",
  "BLADE_SEG", "LANTERN", "CHAIN_BUF",
  -- Novos buffers scratch (8)
  "BONE_QUAD", "BONE_SHADE", "CLOAK_SEG", "PELVIS_WING",
  "CRYSTAL_FACET", "FILAMENT_PTS", "BLOOD_TEAR", "MIST_OVAL",
}

function M.runPhase1UnitTest()
  local lg = love.graphics
  local testC = nil
  local origTri = love.math.triangulate
  local origSetShadow = vg.setShadow
  local prevC = lg.getCanvas()
  local triCalls = 0
  local shadowCalls = 0
  local deltaKb = 0

  local ok, err = pcall(function()
    -- 0. Constantes de escala colossal & tabelas geométricas estáticas
    assert(M.BODY_SCALE == 1.80, "Expected BODY_SCALE == 1.80")
    assert(M.FOOT_LOCAL_Y == 74, "Expected FOOT_LOCAL_Y == 74")
    assert(M.SKULL_LOCAL_Y == -37, "Expected SKULL_LOCAL_Y == -37")
    assert(#M.RIB_DEFS == 5, "Expected 5 RIB_DEFS")
    assert(#M.LUMBAR_DEFS == 4, "Expected 4 LUMBAR_DEFS")
    assert(#M.DARK_MIST_PUFFS == 36, "Expected 36 DARK_MIST_PUFFS")
    assert(#M.ABYSS_FILAMENTS == 14, "Expected 14 ABYSS_FILAMENTS")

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
      assert(gr.mistPlume.r1 >= 0.001, "Invalid mistPlume r1 for " .. pk)
      assert(gr.mistGround.r1 >= 0.001, "Invalid mistGround r1 for " .. pk)
      assert(gr.eyeBlood.r1 >= 0.001, "Invalid eyeBlood r1 for " .. pk)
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

    -- 5. Garantir cristal P1 ≠ P2 (P1 ciano lapidado vs P2 turquesa-sepulcral)
    assert(M.PALS.p1.crystalBright ~= M.PALS.p2.crystalBright, "P1 and P2 crystal colors must differ")

    -- 6. Teste Zero-GC, Convexidade & Zero vg.setShadow (120 frames em canvas 128x128)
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
      -- Primitivas legadas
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
      -- Novos gradientes obscuros & anatômicos
      vg.setFillGradient(setRad(gr.mistPlume, 40, 40, 1, 40, 40, 22))
      vg.fillCircle(40, 40, 22, 12)
      vg.setFillGradient(setRad(gr.mistGround, 64, 102, 1, 64, 102, 26))
      vg.fillEllipse(64, 102, 26, 9, 0, 12)
      vg.setFillGradient(setRad(gr.eyeBlood, 86, 40, 0.5, 86, 40, 5))
      vg.fillCircle(86, 40, 5, 10)
      vg.setFillGradient(setLin(gr.cloakBack, 12, 12, 12, 64))
      vg.fillRect(12, 12, 18, 40)
      vg.setFillGradient(setLin(gr.cloakShawl, 96, 12, 96, 52))
      vg.fillRect(96, 12, 18, 36)
      vg.setFillGradient(setLin(gr.skullShade, 54, 10, 54, 34))
      vg.fillCircle(54, 22, 10, 12)
      vg.setFillGradient(nil)
      -- 4 novas primitivas ósseas (normal + shadow pass)
      M.drawAnatomicalBone(24, 36, 24, 72, 3.6, 3.0, 3.2, pal, false, 1)
      M.drawAnatomicalBone(36, 36, 36, 72, 3.6, 3.0, 3.2, pal, true, -1)
      M.drawBoneHandOpen(48, 32, -1, 1.0, pal, false)
      M.drawBoneHandOpen(62, 32, 1, 1.0, pal, true)
      M.drawBoneHandGrip(78, 48, 3.6, pal, false)
      M.drawBoneHandGrip(96, 48, 3.6, pal, true)
      M.drawBoneFoot(42, 96, -1, pal, false)
      M.drawBoneFoot(82, 96, 1, pal, true)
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
    vg.setShadow = function(...)
      shadowCalls = shadowCalls + 1
      return origSetShadow(...)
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
    assert(shadowCalls == 0, "Expected shadow=0, got " .. tostring(shadowCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  love.math.triangulate = origTri
  vg.setShadow = origSetShadow
  lg.setCanvas(prevC)
  if testC then testC:release() end

  if not ok then
    print("[UNIT BOSS4 FASE1 ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 FASE1 ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d pals=4", deltaKb, triCalls, shadowCalls))
  return true
end

return M
