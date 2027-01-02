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

local function solveTwoBoneIK(sx, sy, tx, ty, l1, l2, bendDir)
  local dx, dy = tx - sx, ty - sy
  local dist = sqrt(dx * dx + dy * dy)
  local ux, uy
  if dist < 1e-4 then
    ux, uy = 0.0, 1.0
    dist = 1e-4
  else
    ux, uy = dx / dist, dy / dist
  end
  local minD = abs(l1 - l2) + 0.25
  local maxD = (l1 + l2) * 0.996
  local d = min(maxD, max(minD, dist))
  local ex = sx + ux * d
  local ey = sy + uy * d
  local a = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
  local h2 = l1 * l1 - a * a
  local h = (h2 > 0) and sqrt(h2) or 0.0
  local bSign = (bendDir and bendDir < 0) and -1.0 or 1.0
  local jx = sx + ux * a + (-uy * bSign) * h
  local jy = sy + uy * a + ( ux * bSign) * h
  return jx, jy, ex, ey
end

-- ============================================================================
-- 1. Constantes de Geometria, Rig Colossal (+50%) & Ritmo de Animação
-- ============================================================================
M.BODY_SCALE = 1.80           -- +50% exato sobre 1.20
M.INTRO_DURATION = 420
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

-- 5 pares de costelas anatômicas grossas (alinhadas a thanatos_referencia.jpg: -20.0u .. -4.2u)
M.RIB_DEFS = {
  { y = -19.2, halfW =  9.4, midDrop = 0.5, endDrop = 1.4, drop = 1.4, thick = 2.6 },
  { y = -16.6, halfW = 11.6, midDrop = 1.0, endDrop = 2.0, drop = 2.0, thick = 2.9 },
  { y = -13.2, halfW = 12.6, midDrop = 1.5, endDrop = 2.4, drop = 2.4, thick = 3.0 },
  { y =  -9.8, halfW = 12.2, midDrop = 2.4, endDrop = 2.8, drop = 2.8, thick = 2.8 },
  { y =  -6.8, halfW = 10.6, midDrop = 2.5, endDrop = 2.2, drop = 2.2, thick = 2.5 },
}

-- 4 vértebras lombares compactas e recuadas (T12 sob o esterno + L1-L3 visíveis: -6.8u .. +1.4u)
M.LUMBAR_DEFS = {
  { y = -6.8, hw = 2.7, h = 2.3, procW = 1.1 },
  { y = -4.1, hw = 2.7, h = 2.4, procW = 1.2 },
  { y = -1.3, hw = 2.8, h = 2.4, procW = 1.3 },
  { y =  1.4, hw = 2.9, h = 2.5, procW = 1.3 },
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
    if layer == "FRONT" then
      -- Lateraliza e suaviza puffs frontais para manter pés 100% legíveis em P2/P3
      local side = (i % 2 == 0) and 1 or -1
      bx = side * lerp(28, 54, h1)
      by = lerp(70, 78, h2)
      rx = lerp(16, 26, h3)
      ry = lerp(6, 9, h4)
      alphaMax = lerp(0.12, 0.20, h4)
    else
      local slot = (i - 1) / 13
      bx = lerp(-54, 54, slot) + (h1 - 0.5) * 6.0
      by = lerp(68, 78, h2)
      rx = lerp(18, 30, h3)
      ry = lerp(6, 11, h4)
      alphaMax = lerp(0.20, 0.32, h4)
    end
    driftX = lerp(-6, 6, h5)
    riseY = lerp(5, 14, h2)
    speed = lerp(0.012, 0.022, h3)
  elseif i <= 28 then
    zone = "TORSO"
    layer = (i <= 22) and "BACK" or "FRONT"
    p2Active = (i <= 23)
    if layer == "FRONT" then
      -- Lateraliza e suaviza puffs frontais para nunca apagar costelas/pelve em P2/P3
      local side = (i % 2 == 0) and 1 or -1
      bx = side * lerp(26, 46, h1)
      by = lerp(-12, 46, h2)
      rx = lerp(13, 20, h3)
      ry = lerp(10, 18, h4)
      alphaMax = lerp(0.08, 0.14, h4)
    else
      local slot = (i - 15) / 13
      bx = lerp(-44, 44, slot) + (h1 - 0.5) * 6.0
      by = lerp(-16, 48, h2)
      rx = lerp(16, 26, h3)
      ry = lerp(14, 24, h4)
      alphaMax = lerp(0.16, 0.26, h4)
    end
    driftX = lerp(-8, 8, h5)
    riseY = lerp(18, 34, h2)
    speed = lerp(0.015, 0.028, h3)
  else
    zone = "HOOD"
    layer = (i <= 33) and "BACK" or "FRONT"
    p2Active = (i <= 30)
    if layer == "FRONT" then
      -- Enquadra ombros/capuz lateralmente sem encobrir o rosto do crânio
      local side = (i % 2 == 0) and 1 or -1
      bx = side * lerp(24, 40, h1)
      alphaMax = lerp(0.08, 0.14, h4)
    else
      local slot = (i - 29) / 4
      bx = lerp(-36, 36, slot) + (h1 - 0.5) * 5.0
      alphaMax = lerp(0.16, 0.26, h4)
    end
    by = lerp(-52, -16, h2)
    rx = lerp(16, 26, h3)
    ry = lerp(14, 24, h4)
    driftX = lerp(-7, 7, h5)
    riseY = lerp(14, 26, h2)
    speed = lerp(0.016, 0.026, h3)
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

-- 10 línguas ascendentes de sombra/nanquim do Véu Vivo (7 BACK + 3 FRONT lateralizadas)
M.VEIL_TONGUES = {
  -- BACK (7): brotando da barra rasgada, flancos da caixa torácica, ombros e laterais do capuz
  { x0 = -20.0, y0 =  12.0, len = 46.0, baseW = 6.4, swayAmp = 4.6, swayFreq = 1.4, speed = 0.042, phase = 0.08, layer = "BACK",  p2Active = true,  rimBias = -1 },
  { x0 =  20.0, y0 =  12.0, len = 44.0, baseW = 6.2, swayAmp = 4.4, swayFreq = 1.5, speed = 0.045, phase = 0.34, layer = "BACK",  p2Active = true,  rimBias =  1 },
  { x0 = -15.0, y0 = -12.0, len = 48.0, baseW = 6.0, swayAmp = 5.0, swayFreq = 1.3, speed = 0.038, phase = 0.52, layer = "BACK",  p2Active = true,  rimBias = -1 },
  { x0 =  15.0, y0 = -12.0, len = 50.0, baseW = 6.2, swayAmp = 4.8, swayFreq = 1.4, speed = 0.040, phase = 0.78, layer = "BACK",  p2Active = true,  rimBias =  1 },
  { x0 = -23.0, y0 = -22.0, len = 38.0, baseW = 5.2, swayAmp = 4.2, swayFreq = 1.6, speed = 0.048, phase = 0.21, layer = "BACK",  p2Active = true,  rimBias = -1 },
  { x0 =  23.0, y0 = -22.0, len = 36.0, baseW = 5.0, swayAmp = 4.0, swayFreq = 1.5, speed = 0.046, phase = 0.63, layer = "BACK",  p2Active = false, rimBias =  1 },
  { x0 =   0.0, y0 = -44.0, len = 34.0, baseW = 5.8, swayAmp = 3.8, swayFreq = 1.3, speed = 0.036, phase = 0.89, layer = "BACK",  p2Active = true,  rimBias = -1 },
  -- FRONT (3): estritamente lateralizadas (|x0| >= 20) para nunca obstruir crânio ou costelas
  { x0 = -24.0, y0 =  10.0, len = 32.0, baseW = 4.2, swayAmp = 3.6, swayFreq = 1.6, speed = 0.050, phase = 0.14, layer = "FRONT", p2Active = true,  rimBias = -1 },
  { x0 =  24.0, y0 =   8.0, len = 30.0, baseW = 4.0, swayAmp = 3.5, swayFreq = 1.5, speed = 0.048, phase = 0.47, layer = "FRONT", p2Active = true,  rimBias =  1 },
  { x0 = -21.0, y0 = -16.0, len = 28.0, baseW = 3.8, swayAmp = 3.2, swayFreq = 1.7, speed = 0.052, phase = 0.72, layer = "FRONT", p2Active = false, rimBias = -1 },
}

-- 16 micro-cinzas carvão e brasas arteriais/douradas subindo suavemente (10 BACK + 6 FRONT)
M.VEIL_EMBERS = {}
for i = 1, 16 do
  local h1 = hashUnit(i * 3.13 + 0.27)
  local h2 = hashUnit(i * 5.47 + 0.61)
  local h3 = hashUnit(i * 7.89 + 0.15)
  local h4 = hashUnit(i * 9.31 + 0.83)
  local layer = (i <= 10) and "BACK" or "FRONT"
  local side = (i % 2 == 0) and 1 or -1
  local bx
  if layer == "FRONT" then
    bx = side * lerp(19.0, 38.0, h1)
  else
    bx = side * lerp(8.0, 42.0, h1)
  end
  M.VEIL_EMBERS[i] = {
    bx = bx,
    by = lerp(-24.0, 64.0, h2),
    riseY = lerp(24.0, 56.0, h3),
    driftX = lerp(-8.0, 8.0, h4),
    sz = lerp(1.15, 2.35, h2),
    speed = lerp(0.011, 0.024, h3),
    phase = hashUnit(i * 12.71 + 0.39),
    layer = layer,
    p2Active = (i <= 12),
    isHot = (i % 3 ~= 0),
  }
end

-- 10 filamentos abissais emoldurando as bordas externas das costelas e coroa na P3 (6 BACK + 4 FRONT)
-- Nenhum filamento cruza o rosto do crânio-coroa (|x| < 22, y ∈ [-86, -50]) nem o centro das costelas.
M.THRONE_FILAMENTS = {
  -- BACK (6): corona abissal-dourada irradiando por trás dos chifres da coroa e pontas das costelas
  { x0 = -20.0, y0 = -82.0, x1 = -35.0, y1 = -95.0, curveAmp = 3.2, freq = 1.2, speed = 0.048, lifeSpeed = 0.013, phase = 0.08, width = 0.85, layer = "BACK",  isGold = true  },
  { x0 =  20.0, y0 = -82.0, x1 =  35.0, y1 = -95.0, curveAmp = 3.2, freq = 1.2, speed = 0.048, lifeSpeed = 0.013, phase = 0.58, width = 0.85, layer = "BACK",  isGold = true  },
  { x0 = -36.0, y0 = -66.0, x1 = -52.0, y1 = -76.0, curveAmp = 3.8, freq = 1.2, speed = 0.054, lifeSpeed = 0.015, phase = 0.24, width = 0.95, layer = "BACK",  isGold = false },
  { x0 =  36.0, y0 = -66.0, x1 =  52.0, y1 = -76.0, curveAmp = 3.8, freq = 1.2, speed = 0.054, lifeSpeed = 0.015, phase = 0.74, width = 0.95, layer = "BACK",  isGold = false },
  { x0 = -41.0, y0 = -44.0, x1 = -56.0, y1 = -52.0, curveAmp = 3.6, freq = 1.3, speed = 0.052, lifeSpeed = 0.014, phase = 0.40, width = 0.90, layer = "BACK",  isGold = true  },
  { x0 =  41.0, y0 = -44.0, x1 =  56.0, y1 = -52.0, curveAmp = 3.6, freq = 1.3, speed = 0.052, lifeSpeed = 0.014, phase = 0.90, width = 0.90, layer = "BACK",  isGold = true  },
  -- FRONT (4): trilhas sutis contornando as pontas externas das costelas 1–5 sem cobrir o ouro esculpido
  { x0 = -46.0, y0 = -46.0, x1 = -39.0, y1 = -16.0, curveAmp = 2.8, freq = 1.3, speed = 0.056, lifeSpeed = 0.015, phase = 0.14, width = 0.78, layer = "FRONT", isGold = false },
  { x0 =  46.0, y0 = -46.0, x1 =  39.0, y1 = -16.0, curveAmp = 2.8, freq = 1.3, speed = 0.056, lifeSpeed = 0.015, phase = 0.64, width = 0.78, layer = "FRONT", isGold = false },
  { x0 = -42.0, y0 = -68.0, x1 = -48.0, y1 = -36.0, curveAmp = 2.6, freq = 1.4, speed = 0.050, lifeSpeed = 0.013, phase = 0.34, width = 0.72, layer = "FRONT", isGold = true  },
  { x0 =  42.0, y0 = -68.0, x1 =  48.0, y1 = -36.0, curveAmp = 2.6, freq = 1.4, speed = 0.050, lifeSpeed = 0.013, phase = 0.84, width = 0.72, layer = "FRONT", isGold = true  },
}

-- ============================================================================
-- 2. 4 Paletas Obscuras Gothic-Ink (P1 Ref. Exata, P2 Véu Negro, P3 Abismo, Vuln)
--    Todas as chaves legadas preservadas + 15 chaves obscuras novas.
-- ============================================================================
M.PALS = {
  p1 = {
    key = "p1",
    ink    = "#0a0b0f",
    ao     = "rgba(6, 7, 11, 0.56)",
    bounce = "rgba(58, 214, 219, 0.14)",

    robeInk    = "#0a0b0f",
    robeVoid   = "#1c1d25",
    robeTail   = "#23252f",
    robeDeep   = "#282a34",
    robeMid    = "#343640",
    robeLit    = "#40424d",
    robeRim    = "#4f515e",
    robeInside = "#0f1014",
    stoleDeep  = "#1b1c23",
    stoleMid   = "#2a2b34",
    stoleLit   = "#373842",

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

    boneInk          = "#0e0f13",
    boneShadow       = "#5a585c",
    boneShade        = "#787577",
    boneMid          = "#9e9a98",
    boneLit          = "#bab6b2",
    boneHi           = "#cec9c4",
    boneRecessed     = "#6c6a6d",
    boneRecessedDark = "#4d4b50",

    skullTop      = "#1b1c22",
    skullForehead = "#434246",
    skullMid      = "#787578",
    skullLit      = "#949193",

    hornDark = "#22232b",
    hornMid  = "#383942",
    hornLit  = "#575559",
    hornTip  = "#9a9694",

    soulDeep        = "#0b3d42",
    soulMid         = "#1f9fa8",
    soulBright      = "#3ad6db",
    soulGlow        = "#93f5f5",
    soulCore        = "#d8ffff",
    wingMembrane    = "rgba(18, 22, 28, 0.42)",
    wingMembraneMid = "rgba(31, 159, 168, 0.24)",
    wingEdge        = "#3ad6db",
    wingSpine       = "#9a9694",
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

    -- Foice carmesim gótica (P1: fiel 1:1 à referência)
    scytheInk       = "#0e0608",
    scytheBladeDeep = "#4d050e",
    scytheBladeDark = "#750815",
    scytheBladeMid  = "#9c0b1c",
    scytheBladeLit  = "#cc162b",
    scytheBladeHi   = "#eb3b50",
    scytheBladeGlint = "#ff9ea9",
    scytheShaftDark = "#261619",
    scytheShaftMid  = "#693e43",
    scytheShaftLit  = "#9e6a70",
    scytheShaftHi   = "#cfa0a5",
    scytheIronDark  = "#180d10",
    scytheIronMid   = "#3d2429",
    scytheIronLit   = "#6e464d",

    -- Trono de Ossos Dourados (Ouro Imperial Clássico NMM / Gothic-Ink)
    throneInk        = "#120702",
    throneGoldAbyss  = "#331604",
    throneGoldDeep   = "#663209",
    throneGoldShade  = "#945212",
    throneGoldMid    = "#cf8b1c",
    throneGoldLit    = "#f5c647",
    throneGoldHi     = "#ffefad",
    throneGoldSpec   = "#fffef2",
    throneGoldBounce = "#b36217",
    throneStoneDark  = "#181412",
    throneStoneMid   = "#2c241e",

    -- Núcleo torácico, véu vivo e telecinese (P1: brasa apagada)
    chestEmberCore   = "rgba(0, 0, 0, 0)",
    chestEmberMid    = "rgba(0, 0, 0, 0)",
    chestEmberGlow   = "rgba(0, 0, 0, 0)",
    veilCore         = "#11151d",
    veilMid          = "#1c232d",
    veilRim          = "#2f8e96",
    bladeAwakeEdge   = "#eb3b50",
    telekinesisOuter = "#1f9fa8",
    telekinesisInner = "#93f5f5",
  },

  p2 = {
    key = "p2",
    ink    = "#07080b",
    ao     = "rgba(4, 4, 7, 0.68)",
    bounce = "rgba(125, 29, 40, 0.14)",

    robeInk    = "#06070a",
    robeVoid   = "#0f1015",
    robeTail   = "#14151c",
    robeDeep   = "#17181f",
    robeMid    = "#202128",
    robeLit    = "#2a2b33",
    robeRim    = "#393b46",
    robeInside = "#08090d",
    stoleDeep  = "#121319",
    stoleMid   = "#1d1e26",
    stoleLit   = "#292a33",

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

    boneInk          = "#090a0d",
    boneShadow       = "#47454a",
    boneShade        = "#625f62",
    boneMid          = "#848180",
    boneLit          = "#9f9b98",
    boneHi           = "#b5b1ad",
    boneRecessed     = "#59575b",
    boneRecessedDark = "#3f3d42",

    skullTop      = "#15161b",
    skullForehead = "#38373b",
    skullMid      = "#636064",
    skullLit      = "#797678",

    hornDark = "#17181f",
    hornMid  = "#2a2b33",
    hornLit  = "#47454a",
    hornTip  = "#848180",

    -- Chaves legadas em tons sombrios/fumê (sem vermelho neon)
    soulDeep        = "#1b070a",
    soulMid         = "#4f121a",
    soulBright      = "#7d1d28",
    soulGlow        = "#a3323e",
    soulCore        = "#d4828a",
    wingMembrane    = "rgba(14, 12, 18, 0.48)",
    wingMembraneMid = "rgba(125, 29, 40, 0.24)",
    wingEdge        = "#7d1d28",
    wingSpine       = "#848180",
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

    -- Foice carmesim gótica (P2: Véu Negro desperto — gume vivo arterial)
    scytheInk       = "#0a0406",
    scytheBladeDeep = "#3d030b",
    scytheBladeDark = "#630612",
    scytheBladeMid  = "#940b1d",
    scytheBladeLit  = "#cc152c",
    scytheBladeHi   = "#f23d54",
    scytheBladeGlint = "#ffb5bf",
    scytheShaftDark = "#1c1012",
    scytheShaftMid  = "#4f2e32",
    scytheShaftLit  = "#7d5157",
    scytheShaftHi   = "#ad7e84",
    scytheIronDark  = "#12090b",
    scytheIronMid   = "#2f1b1f",
    scytheIronLit   = "#57363c",

    -- Trono de Ossos Dourados (Ouro Véu Negro NMM)
    throneInk        = "#0e0502",
    throneGoldAbyss  = "#291103",
    throneGoldDeep   = "#542707",
    throneGoldShade  = "#7d430f",
    throneGoldMid    = "#b87718",
    throneGoldLit    = "#e6b43c",
    throneGoldHi     = "#fae498",
    throneGoldSpec   = "#fff9e0",
    throneGoldBounce = "#995012",
    throneStoneDark  = "#131012",
    throneStoneMid   = "#221d1f",

    -- Núcleo torácico, véu vivo e telecinese (P2: brasa arterial desperta)
    chestEmberCore   = "#ff6e7e",
    chestEmberMid    = "#b81224",
    chestEmberGlow   = "rgba(138, 12, 26, 0.44)",
    veilCore         = "#07080d",
    veilMid          = "#14151e",
    veilRim          = "#9c1628",
    bladeAwakeEdge   = "#ff4f66",
    telekinesisOuter = "#9c1628",
    telekinesisInner = "#ff7c8c",
  },

  p3 = {
    key = "p3",
    ink    = "#050508",
    ao     = "rgba(2, 2, 4, 0.76)",
    bounce = "rgba(110, 17, 29, 0.16)",

    robeInk    = "#040407",
    robeVoid   = "#0b0c10",
    robeTail   = "#101118",
    robeDeep   = "#111218",
    robeMid    = "#181920",
    robeLit    = "#22232b",
    robeRim    = "#323440",
    robeInside = "#050508",
    stoleDeep  = "#0e0f14",
    stoleMid   = "#171820",
    stoleLit   = "#21222b",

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

    boneInk          = "#060709",
    boneShadow       = "#3b393e",
    boneShade        = "#524f52",
    boneMid          = "#6e6b6c",
    boneLit          = "#8a8685",
    boneHi           = "#9f9c99",
    boneRecessed     = "#47454a",
    boneRecessedDark = "#333136",

    skullTop      = "#101116",
    skullForehead = "#2d2c31",
    skullMid      = "#535054",
    skullLit      = "#6a6769",

    hornDark = "#111218",
    hornMid  = "#22232b",
    hornLit  = "#3b393e",
    hornTip  = "#6e6b6c",

    -- Chaves legadas em tons abissais fumê (sem neon)
    soulDeep        = "#140407",
    soulMid         = "#3d0a12",
    soulBright      = "#6e111d",
    soulGlow        = "#962634",
    soulCore        = "#c97882",
    wingMembrane    = "rgba(9, 8, 13, 0.54)",
    wingMembraneMid = "rgba(110, 17, 29, 0.28)",
    wingEdge        = "#6e111d",
    wingSpine       = "#6e6b6c",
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

    -- Foice carmesim gótica (P3: Abismo — foices duplas despertas)
    scytheInk       = "#080305",
    scytheBladeDeep = "#320209",
    scytheBladeDark = "#560510",
    scytheBladeMid  = "#850919",
    scytheBladeLit  = "#bd1328",
    scytheBladeHi   = "#e8344b",
    scytheBladeGlint = "#ffa6b2",
    scytheShaftDark = "#150c0e",
    scytheShaftMid  = "#3e2327",
    scytheShaftLit  = "#664046",
    scytheShaftHi   = "#91676d",
    scytheIronDark  = "#0d0709",
    scytheIronMid   = "#251518",
    scytheIronLit   = "#472c31",

    -- Trono de Ossos Dourados (Ouro Soberano Desperto NMM)
    throneInk        = "#0b0402",
    throneGoldAbyss  = "#260d03",
    throneGoldDeep   = "#592508",
    throneGoldShade  = "#8c4910",
    throneGoldMid    = "#cc8418",
    throneGoldLit    = "#f7c948",
    throneGoldHi     = "#ffefa8",
    throneGoldSpec   = "#fffef0",
    throneGoldBounce = "#ad5214",
    throneStoneDark  = "#120c0e",
    throneStoneMid   = "#24191c",

    -- Núcleo torácico, véu vivo e telecinese (P3: ouro-relicário & abismo arterial)
    chestEmberCore   = "#ffe09c",
    chestEmberMid    = "#c41428",
    chestEmberGlow   = "rgba(166, 28, 34, 0.50)",
    veilCore         = "#050509",
    veilMid          = "#111119",
    veilRim          = "#c4943e",
    bladeAwakeEdge   = "#ff6478",
    telekinesisOuter = "#b51a2d",
    telekinesisInner = "#f0cf82",
  },

  vuln = {
    key = "vuln",
    ink    = "#0d0f12",
    ao     = "rgba(6, 8, 11, 0.48)",
    bounce = "rgba(96, 109, 120, 0.10)",

    robeInk    = "#0d0f13",
    robeVoid   = "#181a20",
    robeTail   = "#1f2229",
    robeDeep   = "#262a32",
    robeMid    = "#343943",
    robeLit    = "#444a55",
    robeRim    = "#59616e",
    robeInside = "#14161b",
    stoleDeep  = "#1e222a",
    stoleMid   = "#2c313b",
    stoleLit   = "#3c424e",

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

    boneInk          = "#0e1014",
    boneShadow       = "#4a4d52",
    boneShade        = "#696c71",
    boneMid          = "#8a8d91",
    boneLit          = "#a7aaa8",
    boneHi           = "#c0c2c0",
    boneRecessed     = "#5c5f64",
    boneRecessedDark = "#42454a",

    skullTop      = "#1d2026",
    skullForehead = "#3f434a",
    skullMid      = "#6c6f75",
    skullLit      = "#85888d",

    hornDark = "#262a32",
    hornMid  = "#343943",
    hornLit  = "#59616e",
    hornTip  = "#a7aaa8",

    soulDeep        = "#1d2429",
    soulMid         = "#3b474f",
    soulBright      = "#606d78",
    soulGlow        = "#7c8894",
    soulCore        = "#9aa6b0",
    wingMembrane    = "rgba(30, 36, 44, 0.36)",
    wingMembraneMid = "rgba(73, 84, 95, 0.26)",
    wingEdge        = "#606d78",
    wingSpine       = "#8a8d91",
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

    -- Foice carmesim gótica (Vuln: Recovery — carmesim-ferrugem dessaturado)
    scytheInk       = "#110f12",
    scytheBladeDeep = "#291e21",
    scytheBladeDark = "#3d2c30",
    scytheBladeMid  = "#543b40",
    scytheBladeLit  = "#6e4f55",
    scytheBladeHi   = "#8a6b70",
    scytheBladeGlint = "#b0969a",
    scytheShaftDark = "#211d1f",
    scytheShaftMid  = "#423a3d",
    scytheShaftLit  = "#635a5d",
    scytheShaftHi   = "#857c7f",
    scytheIronDark  = "#191618",
    scytheIronMid   = "#332d30",
    scytheIronLit   = "#524a4d",

    -- Trono de Ossos Dourados (Ouro Oxidado / Recovery)
    throneInk        = "#12100e",
    throneGoldAbyss  = "#26231f",
    throneGoldDeep   = "#3d3830",
    throneGoldShade  = "#5c5448",
    throneGoldMid    = "#7d7463",
    throneGoldLit    = "#a39985",
    throneGoldHi     = "#c7beaa",
    throneGoldSpec   = "#e3dccb",
    throneGoldBounce = "#6e6454",
    throneStoneDark  = "#1a1c21",
    throneStoneMid   = "#2a2d35",

    -- Núcleo torácico, véu vivo e telecinese (Vuln: apagado)
    chestEmberCore   = "rgba(0, 0, 0, 0)",
    chestEmberMid    = "rgba(0, 0, 0, 0)",
    chestEmberGlow   = "rgba(0, 0, 0, 0)",
    veilCore         = "#1a1e24",
    veilMid          = "#262b33",
    veilRim          = "#5b646e",
    bladeAwakeEdge   = "#6e4f55",
    telekinesisOuter = "#49545f",
    telekinesisInner = "#8d949c",
  },
}

-- Sub-paletas estáticas da perna traseira (1 tom mais recuado p/ leitura 2.5D Zero-GC)
M.BACK_LEG_PALS = {}
for _, pk in ipairs({ "p1", "p2", "p3", "vuln" }) do
  local src = M.PALS[pk]
  local dst = {}
  for k, v in pairs(src) do
    dst[k] = v
  end
  dst.boneHi = src.boneLit
  dst.boneLit = src.boneMid
  dst.boneMid = src.boneShade
  dst.boneShade = src.boneRecessed
  dst.boneShadow = src.boneRecessedDark
  M.BACK_LEG_PALS[pk] = dst
end

function M.selectBackLegPalette(pal)
  return (pal and pal.key and M.BACK_LEG_PALS[pal.key]) or pal
end

-- Sub-paletas estáticas do Trono de Ossos Dourados (proxy Zero-GC p/ M.drawAnatomicalBone)
M.THRONE_BONE_PALS = {}
for _, pk in ipairs({ "p1", "p2", "p3", "vuln" }) do
  local src = M.PALS[pk]
  local dst = {}
  for k, v in pairs(src) do
    dst[k] = v
  end
  dst.boneInk    = src.throneInk
  dst.boneShadow = src.throneGoldDeep
  dst.boneShade  = src.throneGoldShade
  dst.boneMid    = src.throneGoldMid
  dst.boneLit    = src.throneGoldLit
  dst.boneHi     = src.throneGoldHi
  M.THRONE_BONE_PALS[pk] = dst
end

function M.selectThroneBonePalette(pal)
  return (pal and pal.key and M.THRONE_BONE_PALS[pal.key]) or M.THRONE_BONE_PALS.p1
end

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
M.solveTwoBoneIK = solveTwoBoneIK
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
    scytheShaft  = makeLinDesc(vg.compileStops({ { 0.00, pal.scytheShaftLit }, { 0.45, pal.scytheShaftMid }, { 1.00, pal.scytheShaftDark } })),
    scytheIron   = makeLinDesc(vg.compileStops({ { 0.00, pal.scytheIronLit }, { 0.48, pal.scytheIronMid }, { 1.00, pal.scytheIronDark } })),
    lanternCore  = makeRadDesc(vg.compileStops({ { 0.00, pal.soulCore }, { 0.42, pal.soulGlow }, { 0.88, pal.soulBright }, { 1.00, pal.soulDeep } })),
    lanternAura  = makeRadDesc(vg.compileStops({ { 0.00, pal.soulBright }, { 0.55, "rgba(0, 0, 0, 0.16)" }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    haloGlow     = makeRadDesc(vg.compileStops({ { 0.00, pal.haloInner }, { 0.52, pal.haloCore }, { 1.00, "rgba(0, 0, 0, 0)" } })),
    -- Novos gradientes obscuros / anatômicos (6)
    mistPlume    = makeRadDesc(vg.compileStops({ { 0.00, pal.mistCore }, { 0.48, pal.mistMid }, { 1.00, pal.mistOuter } })),
    mistGround   = makeRadDesc(vg.compileStops({ { 0.00, pal.mistCore }, { 0.62, pal.mistMid }, { 1.00, pal.mistOuter } })),
    eyeBlood     = makeRadDesc(vg.compileStops({ { 0.00, pal.eyeBloodBright }, { 0.58, pal.eyeBloodMid }, { 1.00, pal.eyeBloodDeep } })),
    cloakBack    = makeLinDesc(vg.compileStops({ { 0.00, pal.robeVoid }, { 0.62, pal.robeVoid }, { 1.00, pal.robeTail } })),
    cloakShawl   = makeLinDesc(vg.compileStops({ { 0.00, pal.robeLit }, { 0.55, pal.robeMid }, { 1.00, pal.robeDeep } })),
    skullShade   = makeLinDesc(vg.compileStops({
      { 0.00, pal.skullTop },
      { 0.40, pal.skullForehead },
      { 0.74, pal.skullMid },
      { 1.00, pal.skullLit },
    })),
    -- Gradientes do Trono de Ossos Dourados (NMM 6-8 stops, Zero-GC)
    throneGoldBone = makeLinDesc(vg.compileStops({
      { 0.00, pal.throneGoldDeep },
      { 0.22, pal.throneGoldSpec },
      { 0.40, pal.throneGoldLit },
      { 0.65, pal.throneGoldAbyss },
      { 0.85, pal.throneGoldDeep },
      { 1.00, pal.throneGoldBounce },
    })),
    throneGoldCyl = makeLinDesc(vg.compileStops({
      { 0.00, pal.throneGoldDeep },
      { 0.14, pal.throneGoldMid },
      { 0.30, pal.throneGoldSpec },
      { 0.42, pal.throneGoldLit },
      { 0.56, pal.throneGoldMid },
      { 0.72, pal.throneGoldAbyss },
      { 0.87, pal.throneGoldDeep },
      { 1.00, pal.throneGoldBounce },
    })),
    throneGoldRecessed = makeLinDesc(vg.compileStops({
      { 0.00, pal.throneInk },
      { 0.18, pal.throneGoldAbyss },
      { 0.35, pal.throneGoldShade },
      { 0.46, pal.throneGoldMid },
      { 0.62, pal.throneGoldAbyss },
      { 0.84, pal.throneInk },
      { 1.00, pal.throneGoldDeep },
    })),
    throneGoldPlate = makeLinDesc(vg.compileStops({
      { 0.00, pal.throneGoldDeep },
      { 0.18, pal.throneGoldLit },
      { 0.32, pal.throneGoldSpec },
      { 0.48, pal.throneGoldMid },
      { 0.68, pal.throneGoldAbyss },
      { 0.86, pal.throneGoldShade },
      { 1.00, pal.throneGoldBounce },
    })),
    throneGoldSkull = makeLinDesc(vg.compileStops({
      { 0.00, pal.throneGoldLit },
      { 0.18, pal.throneGoldSpec },
      { 0.34, pal.throneGoldHi },
      { 0.52, pal.throneGoldMid },
      { 0.72, pal.throneGoldAbyss },
      { 0.88, pal.throneGoldDeep },
      { 1.00, pal.throneGoldBounce },
    })),
    throneDais = makeLinDesc(vg.compileStops({
      { 0.0, pal.throneStoneMid },
      { 0.58, pal.throneStoneDark },
      { 1.0, pal.throneInk },
    })),
    -- Núcleo sepulcral dentro da caixa torácica (P2/P3)
    chestEmber = makeRadDesc(vg.compileStops({
      { 0.00, pal.chestEmberCore },
      { 0.42, pal.chestEmberMid },
      { 0.78, pal.chestEmberGlow },
      { 1.00, "rgba(0, 0, 0, 0)" },
    })),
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
  veilPortalVoid = makeLinDesc(vg.compileStops({
    { 0.00, "#020307" },
    { 0.24, "#060b12" },
    { 0.50, "#020408" },
    { 0.78, "#08131d" },
    { 1.00, "#122633" },
  })),
  veilEclipseVig = makeRadDesc(vg.compileStops({
    { 0.00, { 0.015, 0.025, 0.035, 0.00 } },
    { 0.48, { 0.012, 0.022, 0.034, 0.18 } },
    { 0.80, { 0.008, 0.015, 0.024, 0.58 } },
    { 1.00, { 0.004, 0.008, 0.014, 0.84 } },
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
local POLY_HEX        = M.POLY.HEX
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
  -2.0, 1.8,
   2.0, 1.8,
   4.2, 5.4,
   1.2, 7.2,
  -3.2, 5.2,
}

-- 5 dedos curvados em garra com 3 segmentos (proximal + médio + ponta distal cônica)
local HAND_OPEN_FINGERS = {
  { x0 = -2.5, y0 = 3.5, x1 = -5.1, y1 =  6.4, x2 = -6.1, y2 =  9.4, x3 = -5.5, y3 = 11.6, hw0 = 0.88, hw1 = 0.74, hw2 = 0.58, shade = false },
  { x0 = -1.5, y0 = 5.7, x1 = -1.2, y1 = 10.1, x2 = -2.2, y2 = 13.5, x3 = -3.8, y3 = 15.6, hw0 = 0.80, hw1 = 0.68, hw2 = 0.52, shade = false },
  { x0 =  0.2, y0 = 6.3, x1 =  1.2, y1 = 10.9, x2 =  0.2, y2 = 14.4, x3 = -2.0, y3 = 16.5, hw0 = 0.82, hw1 = 0.70, hw2 = 0.54, shade = false },
  { x0 =  1.9, y0 = 5.7, x1 =  2.9, y1 =  9.9, x2 =  2.1, y2 = 13.1, x3 =  0.1, y3 = 15.1, hw0 = 0.76, hw1 = 0.64, hw2 = 0.50, shade = true  },
  { x0 =  3.3, y0 = 4.5, x1 =  4.3, y1 =  8.3, x2 =  3.7, y2 = 11.1, x3 =  1.9, y3 = 13.1, hw0 = 0.70, hw1 = 0.58, hw2 = 0.44, shade = true  },
}

-- 4 dedos frontais paralelos robustos abraçando a haste da foice
local GRIP_FINGER_Y = { -4.4, -1.5, 1.5, 4.4 }

-- 5 raios de metatarsos/falanges abertos em leque para fora (hálux +1.8*s,+14.0 até 5º dedo +11.6*s,+10.2)
local FOOT_TOE_DEFS = {
  { x0 = -1.6, y0 = 3.8, x1 = 0.2, y1 = 9.0, x2 =  1.8, y2 = 14.0, hw0 = 1.16, hw1 = 0.98, shade = false },
  { x0 = -0.3, y0 = 3.6, x1 = 2.6, y1 = 8.9, x2 =  5.0, y2 = 13.7, hw0 = 0.98, hw1 = 0.84, shade = false },
  { x0 =  1.0, y0 = 3.3, x1 = 5.0, y1 = 8.5, x2 =  7.7, y2 = 12.8, hw0 = 0.94, hw1 = 0.80, shade = false },
  { x0 =  2.2, y0 = 2.9, x1 = 7.2, y1 = 7.9, x2 =  9.9, y2 = 11.6, hw0 = 0.86, hw1 = 0.72, shade = true  },
  { x0 =  3.2, y0 = 2.4, x1 = 8.8, y1 = 6.9, x2 = 11.6, y2 = 10.2, hw0 = 0.78, hw1 = 0.64, shade = true  },
}

-- Helper local: preenche um trapézio isósceles convexo ao longo da normal (ou meio-lado para cel-shading)
local function fillTaperBand(ax, ay, bx, by, nx, ny, wa, wb, pad, shadeSide)
  local w0 = max(0.05, wa + pad)
  local w1 = max(0.05, wb + pad)
  if shadeSide == 0 then
    POLY_BONE_QUAD[1], POLY_BONE_QUAD[2] = ax + nx * w0, ay + ny * w0
    POLY_BONE_QUAD[3], POLY_BONE_QUAD[4] = ax - nx * w0, ay - ny * w0
    POLY_BONE_QUAD[5], POLY_BONE_QUAD[6] = bx - nx * w1, by - ny * w1
    POLY_BONE_QUAD[7], POLY_BONE_QUAD[8] = bx + nx * w1, by + ny * w1
    tracePolyN(POLY_BONE_QUAD, 8)
    vg.fill()
  elseif shadeSide > 0 then
    POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = ax, ay
    POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = ax + nx * w0, ay + ny * w0
    POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = bx + nx * w1, by + ny * w1
    POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = bx, by
    tracePolyN(POLY_BONE_SHADE, 8)
    vg.fill()
  else
    POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = ax - nx * w0, ay - ny * w0
    POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = ax, ay
    POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = bx, by
    POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = bx - nx * w1, by - ny * w1
    tracePolyN(POLY_BONE_SHADE, 8)
    vg.fill()
  end
end

-- Helper local: encadeia 3 quads convexos formando diáfise em ampulheta escultural
local function fillBoneShaft3(x0, y0, ux, uy, len, nx, ny, hw0, hwMid, hw1, pad, shadeSide)
  local ov = min(0.20, len * 0.05)
  local t1 = len * 0.24
  local t2 = len * 0.76
  fillTaperBand(x0, y0, x0 + ux * (t1 + ov), y0 + uy * (t1 + ov), nx, ny, hw0, hwMid, pad, shadeSide)
  fillTaperBand(x0 + ux * (t1 - ov), y0 + uy * (t1 - ov), x0 + ux * (t2 + ov), y0 + uy * (t2 + ov), nx, ny, hwMid, hwMid, pad, shadeSide)
  fillTaperBand(x0 + ux * (t2 - ov), y0 + uy * (t2 - ov), x0 + ux * len, y0 + uy * len, nx, ny, hwMid, hw1, pad, shadeSide)
end

-- 1. Osso longo anatômico em ampulheta (3 quads convexos) com epífises bilobadas e contorno contínuo
function M.drawAnatomicalBone(x0, y0, x1, y1, shaftW, cond0, cond1, pal, isShadowPass, shadedSide, flareMul)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.2 then return end

  local ux, uy = dx / len, dy / len
  local nx, ny = uy, -ux
  local hw = max(0.35, (shaftW or 2.4) * 0.5)
  local c0 = max(0, cond0 or 0)
  local c1 = max(0, cond1 or 0)
  local fm = (flareMul ~= nil) and flareMul or 1.0
  local hwMid = max(0.30, hw * (1.0 - 0.08 * fm))
  local hw0 = max(hw * (1.0 + 0.34 * fm), c0 * 0.72)
  local hw1 = max(hw * (1.0 + 0.34 * fm), c1 * 0.72)
  local c0Off, c0Rad = c0 * 0.46, c0 * 0.64
  local c1Off, c1Rad = c1 * 0.46, c1 * 0.64
  local s = (shadedSide and shadedSide < 0) and -1 or 1

  if isShadowPass then
    vg.setFillColor(pal.ink)
    fillBoneShaft3(x0, y0, ux, uy, len, nx, ny, hw0, hwMid, hw1, 0, 0)
    if c0Rad > 0.1 then
      vg.fillCircle(x0, y0, c0 * 0.85, 8)
    end
    if c1Rad > 0.1 then
      vg.fillCircle(x1, y1, c1 * 0.85, 8)
    end
    return
  end

  -- Passe 1: silhueta externa contínua em pal.boneInk (zero emendas internas)
  local inkPad = min(0.92, max(0.68, hw * 0.46))
  vg.setFillColor(pal.boneInk)
  fillBoneShaft3(x0, y0, ux, uy, len, nx, ny, hw0, hwMid, hw1, inkPad, 0)
  if c0Rad > 0.1 then
    vg.fillCircle(x0 + nx * c0Off, y0 + ny * c0Off, c0Rad + inkPad, 10)
    vg.fillCircle(x0 - nx * c0Off, y0 - ny * c0Off, c0Rad + inkPad, 10)
  else
    vg.fillCircle(x0, y0, hw0 + inkPad, 8)
  end
  if c1Rad > 0.1 then
    vg.fillCircle(x1 + nx * c1Off, y1 + ny * c1Off, c1Rad + inkPad, 10)
    vg.fillCircle(x1 - nx * c1Off, y1 - ny * c1Off, c1Rad + inkPad, 10)
  else
    vg.fillCircle(x1, y1, hw1 + inkPad, 8)
  end

  -- Passe 2: preenchimento base iluminado em pal.boneLit
  vg.setFillColor(pal.boneLit)
  fillBoneShaft3(x0, y0, ux, uy, len, nx, ny, hw0, hwMid, hw1, 0, 0)
  if c0Rad > 0.1 then
    vg.fillCircle(x0 + nx * c0Off, y0 + ny * c0Off, c0Rad, 10)
    vg.fillCircle(x0 - nx * c0Off, y0 - ny * c0Off, c0Rad, 10)
  else
    vg.fillCircle(x0, y0, hw0, 8)
  end
  if c1Rad > 0.1 then
    vg.fillCircle(x1 + nx * c1Off, y1 + ny * c1Off, c1Rad, 10)
    vg.fillCircle(x1 - nx * c1Off, y1 - ny * c1Off, c1Rad, 10)
  else
    vg.fillCircle(x1, y1, hw1, 8)
  end

  -- Passe 3: cel-shading longitudinal no lado shadedSide + côndilos + fenda intercondilar
  vg.setFillColor(pal.boneShade)
  fillBoneShaft3(x0, y0, ux, uy, len, nx, ny, hw0, hwMid, hw1, 0, s)

  if c0Rad > 0.1 then
    vg.fillCircle(x0 + nx * s * c0Off, y0 + ny * s * c0Off, c0Rad * 0.96, 8)
    vg.fillCircle(
      x0 - nx * s * c0Off + (nx * s * 0.10 + ux * 0.16) * c0Rad,
      y0 - ny * s * c0Off + (ny * s * 0.10 + uy * 0.16) * c0Rad,
      c0Rad * 0.72, 8
    )
    vg.setFillColor(pal.boneShadow, 0.45)
    vg.fillCircle(x0 + ux * c0Rad * 0.22, y0 + uy * c0Rad * 0.22, c0Rad * 0.34, 6)
    vg.setFillColor(pal.boneShade)
  end
  if c1Rad > 0.1 then
    vg.fillCircle(x1 + nx * s * c1Off, y1 + ny * s * c1Off, c1Rad * 0.96, 8)
    vg.fillCircle(
      x1 - nx * s * c1Off + (nx * s * 0.10 + ux * 0.16) * c1Rad,
      y1 - ny * s * c1Off + (ny * s * 0.10 + uy * 0.16) * c1Rad,
      c1Rad * 0.72, 8
    )
    vg.setFillColor(pal.boneShadow, 0.45)
    vg.fillCircle(x1 - ux * c1Rad * 0.22, y1 - uy * c1Rad * 0.22, c1Rad * 0.34, 6)
  end

  -- Passe 4: fio especular sutil (0.65u) ao longo da face iluminada
  local inset = min(len * 0.25, max(max(c0Rad, c1Rad), hwMid) * 0.55)
  local hlOff = -s * hwMid * 0.48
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

-- 2. Mão esquelética aberta ampliada com carpo, metacarpos e 5 dedos em 3 segmentos (silhouette-first)
local function drawBoneHandOpenImpl(wx, wy, dirSign, scale, pal, isShadowPass)
  local dir = (dirSign and dirSign < 0) and -1 or 1
  local sc = scale or 1.0
  local ds = dir * sc

  for i = 1, 10, 2 do
    POLY_PENT[i]     = wx + HAND_OPEN_PALM[i] * ds
    POLY_PENT[i + 1] = wy + HAND_OPEN_PALM[i + 1] * sc
  end

  -- Bloco carpal (trapézio convexo ligando punho à palma)
  local cx0 = wx - 2.2 * ds
  local cx1 = wx + 2.2 * ds
  local cy0 = wy
  local cy1 = wy + 2.2 * sc

  if isShadowPass then
    vg.setFillColor(pal.ink)
    POLY_BONE_QUAD[1], POLY_BONE_QUAD[2] = cx0, cy0
    POLY_BONE_QUAD[3], POLY_BONE_QUAD[4] = cx1, cy0
    POLY_BONE_QUAD[5], POLY_BONE_QUAD[6] = cx1, cy1
    POLY_BONE_QUAD[7], POLY_BONE_QUAD[8] = cx0, cy1
    tracePolyN(POLY_BONE_QUAD, 8)
    vg.fill()
    tracePolyN(POLY_PENT, 10)
    vg.fill()
    for i = 1, 5 do
      local f = HAND_OPEN_FINGERS[i]
      local px0, py0 = wx + f.x0 * ds, wy + f.y0 * sc
      local px1, py1 = wx + f.x1 * ds, wy + f.y1 * sc
      local px2, py2 = wx + f.x2 * ds, wy + f.y2 * sc
      local px3, py3 = wx + f.x3 * ds, wy + f.y3 * sc
      if writeSegmentQuad(px0, py0, px1, py1, f.hw0 * sc, f.hw1 * sc, POLY_BONE_QUAD) then
        tracePolyN(POLY_BONE_QUAD, 8)
        vg.fill()
      end
      if writeSegmentQuad(px1, py1, px2, py2, f.hw1 * sc, f.hw2 * sc, POLY_BONE_QUAD) then
        tracePolyN(POLY_BONE_QUAD, 8)
        vg.fill()
      end
      if writeSegmentTipTri(px2, py2, px3, py3, f.hw2 * sc, POLY_TRI) then
        tracePolyN(POLY_TRI, 6)
        vg.fill()
      end
    end
    return
  end

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")

  -- Carpo (silhueta + fill + sombra externa)
  POLY_BONE_QUAD[1], POLY_BONE_QUAD[2] = cx0, cy0
  POLY_BONE_QUAD[3], POLY_BONE_QUAD[4] = cx1, cy0
  POLY_BONE_QUAD[5], POLY_BONE_QUAD[6] = cx1, cy1
  POLY_BONE_QUAD[7], POLY_BONE_QUAD[8] = cx0, cy1
  vg.setFillColor(pal.boneLit)
  tracePolyN(POLY_BONE_QUAD, 8)
  vg.fill()
  vg.setStrokeColor(pal.boneInk)
  vg.setLineWidth(0.80 * sc)
  vg.stroke()

  -- Palma / metacarpo (pentágono convexo: stroke externo -> fill limpo -> sombra + sulcos)
  vg.setStrokeColor(pal.boneInk)
  vg.setLineWidth(1.35 * sc)
  tracePolyN(POLY_PENT, 10)
  vg.stroke()
  vg.setFillColor(pal.boneLit)
  tracePolyN(POLY_PENT, 10)
  vg.fill()

  POLY_TRI[1], POLY_TRI[2] = POLY_PENT[3], POLY_PENT[4]
  POLY_TRI[3], POLY_TRI[4] = POLY_PENT[5], POLY_PENT[6]
  POLY_TRI[5], POLY_TRI[6] = POLY_PENT[7], POLY_PENT[8]
  vg.setFillColor(pal.boneShade, 0.75)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  -- 3 sulcos metacarpais nítidos
  vg.setStrokeColor(pal.boneShadow)
  vg.setLineWidth(0.65 * sc)
  vg.beginPath()
  vg.moveTo(wx - 0.8 * ds, wy + 2.4 * sc); vg.lineTo(wx - 1.2 * ds, wy + 5.7 * sc)
  vg.moveTo(wx + 0.5 * ds, wy + 2.4 * sc); vg.lineTo(wx + 0.7 * ds, wy + 6.4 * sc)
  vg.moveTo(wx + 1.8 * ds, wy + 2.5 * sc); vg.lineTo(wx + 2.6 * ds, wy + 5.5 * sc)
  vg.stroke()

  -- 5 dedos articulados em 3 segmentos (Passe 1: silhueta completa; Passe 2: preenchimento limpo)
  local inkPad = 0.46 * sc
  vg.setFillColor(pal.boneInk)
  for i = 1, 5 do
    local f = HAND_OPEN_FINGERS[i]
    local px0, py0 = wx + f.x0 * ds, wy + f.y0 * sc
    local px1, py1 = wx + f.x1 * ds, wy + f.y1 * sc
    local px2, py2 = wx + f.x2 * ds, wy + f.y2 * sc
    local px3, py3 = wx + f.x3 * ds, wy + f.y3 * sc
    if writeSegmentQuad(px0, py0, px1, py1, f.hw0 * sc + inkPad, f.hw1 * sc + inkPad, POLY_BONE_QUAD) then
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
    end
    if writeSegmentQuad(px1, py1, px2, py2, f.hw1 * sc + inkPad, f.hw2 * sc + inkPad, POLY_BONE_QUAD) then
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
    end
    if writeSegmentTipTri(px2, py2, px3, py3, f.hw2 * sc + inkPad, POLY_TRI) then
      tracePolyN(POLY_TRI, 6)
      vg.fill()
    end
    vg.fillCircle(px1, py1, f.hw1 * sc + inkPad * 0.80, 6)
    vg.fillCircle(px2, py2, f.hw2 * sc + inkPad * 0.80, 6)
  end

  for i = 1, 5 do
    local f = HAND_OPEN_FINGERS[i]
    local px0, py0 = wx + f.x0 * ds, wy + f.y0 * sc
    local px1, py1 = wx + f.x1 * ds, wy + f.y1 * sc
    local px2, py2 = wx + f.x2 * ds, wy + f.y2 * sc
    local px3, py3 = wx + f.x3 * ds, wy + f.y3 * sc
    local baseCol = f.shade and pal.boneMid or pal.boneLit
    local midCol  = f.shade and pal.boneShade or pal.boneMid
    local tipCol  = f.shade and pal.boneShadow or pal.boneShade

    if writeSegmentQuad(px0, py0, px1, py1, f.hw0 * sc, f.hw1 * sc, POLY_BONE_QUAD) then
      vg.setFillColor(baseCol)
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
    end
    if writeSegmentQuad(px1, py1, px2, py2, f.hw1 * sc, f.hw2 * sc, POLY_BONE_QUAD) then
      vg.setFillColor(midCol)
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
    end
    if writeSegmentTipTri(px2, py2, px3, py3, f.hw2 * sc, POLY_TRI) then
      vg.setFillColor(tipCol)
      tracePolyN(POLY_TRI, 6)
      vg.fill()
    end

    -- Nós articulares iluminados + micro-linhas transversais marcando as falanges
    vg.setFillColor(pal.boneLit)
    vg.fillCircle(px1, py1, f.hw1 * 0.90 * sc, 6)
    vg.fillCircle(px2, py2, f.hw2 * 0.88 * sc, 6)

    vg.setStrokeColor(pal.boneInk)
    vg.setLineWidth(0.45 * sc)
    local d1x, d1y = px2 - px0, py2 - py0
    local d1l = sqrt(d1x * d1x + d1y * d1y)
    if d1l > 0.1 then
      local n1x, n1y = (-d1y / d1l) * f.hw1 * sc, (d1x / d1l) * f.hw1 * sc
      vg.beginPath()
      vg.moveTo(px1 - n1x, py1 - n1y); vg.lineTo(px1 + n1x, py1 + n1y)
      vg.stroke()
    end
    local d2x, d2y = px3 - px1, py3 - py1
    local d2l = sqrt(d2x * d2x + d2y * d2y)
    if d2l > 0.1 then
      local n2x, n2y = (-d2y / d2l) * f.hw2 * sc, (d2x / d2l) * f.hw2 * sc
      vg.beginPath()
      vg.moveTo(px2 - n2x, py2 - n2y); vg.lineTo(px2 + n2x, py2 + n2y)
      vg.stroke()
    end
  end

  vg.pop()
end

function M.drawBoneHandOpen(wx, wy, dirSign, scale, pal, isShadowPass, rot)
  if rot and rot ~= 0 then
    vg.push()
    vg.translate(wx, wy)
    vg.rotate(rot)
    drawBoneHandOpenImpl(0, 0, dirSign, scale, pal, isShadowPass)
    vg.pop()
    return
  end
  drawBoneHandOpenImpl(wx, wy, dirSign, scale, pal, isShadowPass)
end

-- 3. Mão frontal robusta abraçando a haste da foice (4 dedos largos + polegar oposto, silhouette-first)
function M.drawBoneHandGrip(cx, cy, shaftHalfW, pal, isShadowPass)
  local sw = shaftHalfW or 3.6
  local xL = cx - sw - 1.5
  local xR = cx + sw + 2.3
  local tx0, ty0 = cx - sw - 1.3, cy + 2.8
  local tx1, ty1 = cx - sw + 3.8, cy + 5.6

  if isShadowPass then
    vg.setFillColor(pal.ink)
    for i = 1, 4 do
      local fy = cy + GRIP_FINGER_Y[i]
      local fhw = (i == 1 or i == 4) and 1.16 or 1.28
      local xEnd = xR - ((i == 1 or i == 4) and 0.45 or 0.0)
      if writeSegmentQuad(xL, fy, xEnd, fy, fhw, fhw * 0.94, POLY_BONE_QUAD) then
        tracePolyN(POLY_BONE_QUAD, 8)
        vg.fill()
      end
    end
    if writeSegmentQuad(tx0, ty0, tx1, ty1, 1.22, 1.05, POLY_BONE_QUAD) then
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
    end
    return
  end

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")

  local inkPad = 0.78
  local xMid = cx + sw * 0.16

  -- Passe 1: silhueta externa em pal.boneInk
  vg.setFillColor(pal.boneInk)
  for i = 1, 4 do
    local fy = cy + GRIP_FINGER_Y[i]
    local fhw = (i == 1 or i == 4) and 1.16 or 1.28
    local xEnd = xR - ((i == 1 or i == 4) and 0.45 or 0.0)
    if writeSegmentQuad(xL, fy, xEnd, fy, fhw + inkPad, fhw * 0.94 + inkPad, POLY_BONE_QUAD) then
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
    end
  end
  if writeSegmentQuad(tx0, ty0, tx1, ty1, 1.22 + inkPad, 1.05 + inkPad, POLY_BONE_QUAD) then
    tracePolyN(POLY_BONE_QUAD, 8)
    vg.fill()
  end

  -- Passe 2: preenchimento limpo, sombra inferior, falange externa e sulcos interfalangianas
  for i = 1, 4 do
    local fy = cy + GRIP_FINGER_Y[i]
    local fhw = (i == 1 or i == 4) and 1.16 or 1.28
    local xEnd = xR - ((i == 1 or i == 4) and 0.45 or 0.0)
    if writeSegmentQuad(xL, fy, xEnd, fy, fhw, fhw * 0.94, POLY_BONE_QUAD) then
      vg.setFillColor(pal.boneLit)
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()

      -- Metade inferior sombreada
      POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = xL, fy
      POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = xEnd, fy
      POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = xEnd, fy + fhw * 0.94
      POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = xL, fy + fhw
      vg.setFillColor(pal.boneShade)
      tracePolyN(POLY_BONE_SHADE, 8)
      vg.fill()

      -- Extremidade externa levemente escurecida (dobra sobre a haste)
      POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = xMid, fy - fhw * 0.96
      POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = xEnd, fy - fhw * 0.94
      POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = xEnd, fy + fhw * 0.94
      POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = xMid, fy + fhw * 0.96
      vg.setFillColor(pal.boneMid, 0.55)
      tracePolyN(POLY_BONE_SHADE, 8)
      vg.fill()

      -- Nó articular discreto + sulco interfalangiano
      vg.setFillColor(pal.boneLit)
      vg.fillCircle(xMid, fy - fhw * 0.12, fhw * 0.48, 6)
      vg.setStrokeColor(pal.boneInk)
      vg.setLineWidth(0.70)
      vg.beginPath()
      vg.moveTo(xMid, fy - fhw * 0.88)
      vg.lineTo(xMid, fy + fhw * 0.88)
      vg.stroke()
    end
  end

  -- Polegar oposto robusto cruzando na diagonal inferior-esquerda
  if writeSegmentQuad(tx0, ty0, tx1, ty1, 1.22, 1.05, POLY_BONE_QUAD) then
    vg.setFillColor(pal.boneLit)
    tracePolyN(POLY_BONE_QUAD, 8)
    vg.fill()

    local mx, my = (tx0 + tx1) * 0.5, (ty0 + ty1) * 0.5
    local tdx, tdy = tx1 - tx0, ty1 - ty0
    local tlen = sqrt(tdx * tdx + tdy * tdy)
    local tnx, tny = -tdy / tlen, tdx / tlen
    POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = tx0, ty0
    POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = tx1, ty1
    POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = tx1 + tnx * 1.05, ty1 + tny * 1.05
    POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = tx0 + tnx * 1.22, ty0 + tny * 1.22
    vg.setFillColor(pal.boneShade)
    tracePolyN(POLY_BONE_SHADE, 8)
    vg.fill()

    vg.setStrokeColor(pal.boneInk)
    vg.setLineWidth(0.65)
    vg.beginPath()
    vg.moveTo(mx - tnx * 0.85, my - tny * 0.85)
    vg.lineTo(mx + tnx * 0.85, my + tny * 0.85)
    vg.stroke()
  end

  vg.pop()
end

-- 4. Pé esquelético amplo (14.5u x 18.5u): calcanhar discreto, tarso arredondado em domo e 5 raios longos em leque (silhouette-first)
local function drawBoneFootImpl(ax, ay, side, pal, isShadowPass)
  local s = (side and side < 0) and -1 or 1

  POLY_PENT[1],  POLY_PENT[2]  = ax - 2.6 * s, ay
  POLY_PENT[3],  POLY_PENT[4]  = ax + 2.6 * s, ay
  POLY_PENT[5],  POLY_PENT[6]  = ax + 3.6 * s, ay + 3.2
  POLY_PENT[7],  POLY_PENT[8]  = ax + 1.8 * s, ay + 4.5
  POLY_PENT[9],  POLY_PENT[10] = ax - 2.8 * s, ay + 3.8

  if isShadowPass then
    vg.setFillColor(pal.ink)
    vg.fillEllipse(ax - 1.9 * s, ay + 4.4, 1.65, 2.2, 0, 8)
    tracePolyN(POLY_PENT, 10)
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

  -- Calcanhar medial compacto atrás do hálux
  vg.setFillColor(pal.boneShade)
  vg.fillEllipse(ax - 1.9 * s, ay + 4.4, 1.65, 2.2, 0, 8)
  vg.setFillColor(pal.boneMid, 0.72)
  vg.fillEllipse(ax - 2.1 * s, ay + 3.9, 1.05, 1.35, 0, 8)
  vg.setStrokeColor(pal.boneInk)
  vg.setLineWidth(0.75)
  vg.strokeEllipse(ax - 1.9 * s, ay + 4.4, 1.65, 2.2, 0, 8)

  -- Sombra interdigital suave atrás dos metatarsos
  POLY_BONE_SHADE[1], POLY_BONE_SHADE[2] = ax - 2.2 * s, ay + 3.8
  POLY_BONE_SHADE[3], POLY_BONE_SHADE[4] = ax + 3.4 * s, ay + 2.6
  POLY_BONE_SHADE[5], POLY_BONE_SHADE[6] = ax + 9.2 * s, ay + 8.0
  POLY_BONE_SHADE[7], POLY_BONE_SHADE[8] = ax - 0.2 * s, ay + 9.2
  vg.setFillColor(pal.boneShadow, 0.28)
  tracePolyN(POLY_BONE_SHADE, 8)
  vg.fill()

  -- Tarso arredondado em domo (pentágono convexo)
  vg.setFillColor(pal.boneLit)
  tracePolyN(POLY_PENT, 10)
  vg.fill()
  POLY_TRI[1], POLY_TRI[2] = ax + 0.4 * s, ay
  POLY_TRI[3], POLY_TRI[4] = ax + 2.6 * s, ay
  POLY_TRI[5], POLY_TRI[6] = ax + 3.6 * s, ay + 3.2
  vg.setFillColor(pal.boneShade, 0.72)
  tracePolyN(POLY_TRI, 6)
  vg.fill()
  vg.setStrokeColor(pal.boneInk)
  vg.setLineWidth(0.85)
  tracePolyN(POLY_PENT, 10)
  vg.stroke()

  -- Traço articular transversal sutil no tarso
  vg.setStrokeColor(pal.boneInk)
  vg.setLineWidth(0.60)
  vg.beginPath()
  vg.moveTo(ax - 2.5 * s, ay + 2.1)
  vg.lineTo(ax + 2.9 * s, ay + 2.1)
  vg.stroke()

  -- 5 raios de metatarsos/falanges abertos em leque (Passe 1: silhueta fina; Passe 2: preenchimento claro)
  local inkPad = 0.52
  vg.setFillColor(pal.boneInk)
  for i = 1, 5 do
    local t = FOOT_TOE_DEFS[i]
    local px0, py0 = ax + t.x0 * s, ay + t.y0
    local px1, py1 = ax + t.x1 * s, ay + t.y1
    local px2, py2 = ax + t.x2 * s, ay + t.y2
    if writeSegmentQuad(px0, py0, px1, py1, t.hw0 + inkPad, t.hw1 + inkPad, POLY_BONE_QUAD) then
      tracePolyN(POLY_BONE_QUAD, 8)
      vg.fill()
    end
    if writeSegmentTipTri(px1, py1, px2, py2, t.hw1 + inkPad, POLY_TRI) then
      tracePolyN(POLY_TRI, 6)
      vg.fill()
    end
    vg.fillCircle(px1, py1, t.hw1 * 0.84 + 0.46, 6)
  end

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
    end
    if writeSegmentTipTri(px1, py1, px2, py2, t.hw1, POLY_TRI) then
      vg.setFillColor(tipCol)
      tracePolyN(POLY_TRI, 6)
      vg.fill()
    end

    -- Nó articular iluminado + micro-linha articular perpendicular
    vg.setFillColor(pal.boneHi)
    vg.fillCircle(px1, py1, t.hw1 * 0.76, 6)
    local rdx, rdy = px2 - px0, py2 - py0
    local rlen = sqrt(rdx * rdx + rdy * rdy)
    if rlen > 0.1 then
      local rnx, rny = (-rdy / rlen) * t.hw1 * 0.86, (rdx / rlen) * t.hw1 * 0.86
      vg.setStrokeColor(pal.boneInk)
      vg.setLineWidth(0.48)
      vg.beginPath()
      vg.moveTo(px1 - rnx, py1 - rny)
      vg.lineTo(px1 + rnx, py1 + rny)
      vg.stroke()
    end
  end

  vg.pop()
end

function M.drawBoneFoot(ax, ay, side, pal, isShadowPass, rot)
  if rot and rot ~= 0 then
    vg.push()
    vg.translate(ax, ay)
    vg.rotate(rot)
    drawBoneFootImpl(0, 0, side, pal, isShadowPass)
    vg.pop()
    return
  end
  drawBoneFootImpl(ax, ay, side, pal, isShadowPass)
end

-- Epífise facetada hexagonal estritamente convexa para ossos de ouro forjado (Zero-GC)
local function fillGoldCondyleHex(ex, ey, ox, oy, nx, ny, wCap, c, pad)
  local w = max(0.2, wCap + pad)
  local cl = max(0.2, c + pad * 1.1)
  POLY_HEX[1]  = ex + nx * w * 0.82 - ox * cl * 0.42
  POLY_HEX[2]  = ey + ny * w * 0.82 - oy * cl * 0.42
  POLY_HEX[3]  = ex + nx * w * 1.04 + ox * cl * 0.08
  POLY_HEX[4]  = ey + ny * w * 1.04 + oy * cl * 0.08
  POLY_HEX[5]  = ex + nx * w * 0.54 + ox * cl * 0.56
  POLY_HEX[6]  = ey + ny * w * 0.54 + oy * cl * 0.56
  POLY_HEX[7]  = ex - nx * w * 0.54 + ox * cl * 0.56
  POLY_HEX[8]  = ey - ny * w * 0.54 + oy * cl * 0.56
  POLY_HEX[9]  = ex - nx * w * 1.04 + ox * cl * 0.08
  POLY_HEX[10] = ey - ny * w * 1.04 + oy * cl * 0.08
  POLY_HEX[11] = ex - nx * w * 0.82 - ox * cl * 0.42
  POLY_HEX[12] = ey - ny * w * 0.82 - oy * cl * 0.42
  tracePolyN(POLY_HEX, 12)
  vg.fill()
end

-- 5. Osso anatômico forjado em ouro metálico NMM (8-stops, epífises chanfradas, Zero-GC)
function M.drawGoldBone(x0, y0, x1, y1, shaftW, cond0, cond1, pal, gr, isShadowPass, shadedSide, flareMul, recessed)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.2 then return end

  local ux, uy = dx / len, dy / len
  local nx, ny = uy, -ux
  local s = (shadedSide and shadedSide < 0) and -1 or 1
  local hw = max(0.35, (shaftW or 2.4) * 0.5)
  local fm = (flareMul ~= nil) and flareMul or 1.0
  local hwMid = max(0.30, hw * (1.0 - 0.12 * fm))
  local c0 = max(0, cond0 or 0)
  local c1 = max(0, cond1 or 0)
  local hw0 = max(hw * (1.0 + 0.36 * fm), c0 * 0.72)
  local hw1 = max(hw * (1.0 + 0.36 * fm), c1 * 0.72)
  local wCap0 = max(hw0, c0 * 0.96)
  local wCap1 = max(hw1, c1 * 0.96)

  if isShadowPass then
    vg.setFillColor(pal.ink)
    fillBoneShaft3(x0, y0, ux, uy, len, nx, ny, hw0, hwMid, hw1, 0, 0)
    if c0 > 0.1 then
      fillGoldCondyleHex(x0, y0, -ux, -uy, nx, ny, wCap0, c0, 0)
    end
    if c1 > 0.1 then
      fillGoldCondyleHex(x1, y1, ux, uy, nx, ny, wCap1, c1, 0)
    end
    return
  end

  -- Passe 1: silhueta externa contínua em pal.throneInk
  local inkPad = min(0.95, max(0.70, hw * 0.44))
  vg.setFillColor(pal.throneInk)
  fillBoneShaft3(x0, y0, ux, uy, len, nx, ny, hw0, hwMid, hw1, inkPad, 0)
  if c0 > 0.1 then
    fillGoldCondyleHex(x0, y0, -ux, -uy, nx, ny, wCap0, c0, inkPad)
  else
    vg.fillCircle(x0, y0, hw0 + inkPad, 8)
  end
  if c1 > 0.1 then
    fillGoldCondyleHex(x1, y1, ux, uy, nx, ny, wCap1, c1, inkPad)
  else
    vg.fillCircle(x1, y1, hw1 + inkPad, 8)
  end

  -- Passe 2: gradiente metálico cilíndrico transversal (8 stops)
  local grad = recessed and gr.throneGoldRecessed or gr.throneGoldCyl
  local mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
  local span = max(0.5, max(wCap0, max(wCap1, hw * 1.25)))
  vg.setFillGradient(setLin(
    grad,
    mx - nx * s * span, my - ny * s * span,
    mx + nx * s * span, my + ny * s * span
  ))
  fillBoneShaft3(x0, y0, ux, uy, len, nx, ny, hw0, hwMid, hw1, 0, 0)
  if c0 > 0.1 then
    fillGoldCondyleHex(x0, y0, -ux, -uy, nx, ny, wCap0, c0, 0)
  else
    vg.fillCircle(x0, y0, hw0, 8)
  end
  if c1 > 0.1 then
    fillGoldCondyleHex(x1, y1, ux, uy, nx, ny, wCap1, c1, 0)
  else
    vg.fillCircle(x1, y1, hw1, 8)
  end
  vg.setFillGradient(nil)

  -- Passe 3: entalhe intercondilar e chanfro de luz nas epífises
  local hiCol = recessed and pal.throneGoldMid or pal.throneGoldHi
  vg.push()
  vg.setLineCap("round")
  if c0 > 0.1 then
    vg.setStrokeColor(pal.throneInk, 0.78)
    vg.setLineWidth(max(0.60, c0 * 0.16))
    vg.beginPath()
    vg.moveTo(x0 - ux * c0 * 0.50, y0 - uy * c0 * 0.50)
    vg.lineTo(x0 + ux * c0 * 0.18, y0 + uy * c0 * 0.18)
    vg.stroke()

    vg.setStrokeColor(hiCol, recessed and 0.55 or 0.88)
    vg.setLineWidth(0.62)
    vg.beginPath()
    vg.moveTo(x0 - nx * s * wCap0 * 0.84 + ux * c0 * 0.18, y0 - ny * s * wCap0 * 0.84 + uy * c0 * 0.18)
    vg.lineTo(x0 - nx * s * wCap0 * 0.52 - ux * c0 * 0.46, y0 - ny * s * wCap0 * 0.52 - uy * c0 * 0.46)
    vg.stroke()
  end
  if c1 > 0.1 then
    vg.setStrokeColor(pal.throneInk, 0.78)
    vg.setLineWidth(max(0.60, c1 * 0.16))
    vg.beginPath()
    vg.moveTo(x1 + ux * c1 * 0.50, y1 + uy * c1 * 0.50)
    vg.lineTo(x1 - ux * c1 * 0.18, y1 - uy * c1 * 0.18)
    vg.stroke()

    vg.setStrokeColor(hiCol, recessed and 0.55 or 0.88)
    vg.setLineWidth(0.62)
    vg.beginPath()
    vg.moveTo(x1 - nx * s * wCap1 * 0.84 - ux * c1 * 0.18, y1 - ny * s * wCap1 * 0.84 - uy * c1 * 0.18)
    vg.lineTo(x1 - nx * s * wCap1 * 0.52 + ux * c1 * 0.46, y1 - ny * s * wCap1 * 0.52 + uy * c1 * 0.46)
    vg.stroke()
  end

  -- Passe 4: especular metálico segmentado + luz rebatida cobre na borda sombreada
  local hlOff = -s * hwMid * 0.40
  local specCol = recessed and pal.throneGoldLit or pal.throneGoldSpec
  vg.setStrokeColor(specCol, recessed and 0.55 or 0.94)
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(x0 + ux * (len * 0.14) + nx * hlOff, y0 + uy * (len * 0.14) + ny * hlOff)
  vg.lineTo(x0 + ux * (len * 0.62) + nx * hlOff, y0 + uy * (len * 0.62) + ny * hlOff)
  vg.moveTo(x0 + ux * (len * 0.72) + nx * hlOff, y0 + uy * (len * 0.72) + ny * hlOff)
  vg.lineTo(x0 + ux * (len * 0.88) + nx * hlOff, y0 + uy * (len * 0.88) + ny * hlOff)
  vg.stroke()

  local bnOff = s * hwMid * 0.80
  vg.setStrokeColor(pal.throneGoldBounce, recessed and 0.35 or 0.72)
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.moveTo(x0 + ux * (len * 0.18) + nx * bnOff, y0 + uy * (len * 0.18) + ny * bnOff)
  vg.lineTo(x0 + ux * (len * 0.82) + nx * bnOff, y0 + uy * (len * 0.82) + ny * bnOff)
  vg.stroke()
  vg.pop()
end

-- 6. Crânio dourado compacto para mosaicos de ossuário e relevos (Zero-GC, convexo)
function M.drawGoldSkullMini(cx, cy, rx, ry, rot, pal, gr, isShadowPass, recessed, isP3)
  local sx = max(1.0, rx or 4.0)
  local sy = max(1.0, ry or 4.2)

  vg.push()
  vg.translate(cx, cy)
  if rot and rot ~= 0 then vg.rotate(rot) end

  POLY_HEX[1],  POLY_HEX[2]  = -sx * 0.86, -sy * 0.08
  POLY_HEX[3],  POLY_HEX[4]  =  sx * 0.86, -sy * 0.08
  POLY_HEX[5],  POLY_HEX[6]  =  sx * 0.74,  sy * 0.48
  POLY_HEX[7],  POLY_HEX[8]  =  sx * 0.46,  sy * 0.92
  POLY_HEX[9],  POLY_HEX[10] = -sx * 0.46,  sy * 0.92
  POLY_HEX[11], POLY_HEX[12] = -sx * 0.74,  sy * 0.48

  if isShadowPass then
    vg.setFillColor(pal.ink)
    vg.fillEllipse(0.0, -sy * 0.22, sx, sy * 0.76, 0, 10)
    tracePolyN(POLY_HEX, 12)
    vg.fill()
    vg.pop()
    return
  end

  local grad = recessed and gr.throneGoldRecessed or gr.throneGoldSkull
  vg.setFillGradient(setLin(grad, -sx, -sy, sx, sy))
  vg.fillEllipse(0.0, -sy * 0.22, sx, sy * 0.76, 0, 12)
  tracePolyN(POLY_HEX, 12)
  vg.fill()
  vg.setFillGradient(nil)

  -- Contorno unificado em pal.throneInk
  vg.setLineJoin("round")
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(max(0.75, sx * 0.18))
  vg.beginPath()
  vg.arc(0.0, -sy * 0.22, sx * 0.98, PI * 1.06, PI * 1.94, false, 10)
  vg.lineTo( sx * 0.86, -sy * 0.08)
  vg.lineTo( sx * 0.74,  sy * 0.48)
  vg.lineTo( sx * 0.46,  sy * 0.92)
  vg.lineTo(-sx * 0.46,  sy * 0.92)
  vg.lineTo(-sx * 0.74,  sy * 0.48)
  vg.lineTo(-sx * 0.86, -sy * 0.08)
  vg.closePath()
  vg.stroke()

  -- Órbitas inclinadas
  local eRx = sx * 0.27
  local eRy = sy * 0.24
  local eY  = -sy * 0.02
  for s = -1, 1, 2 do
    local ex = s * sx * 0.37
    vg.setFillColor(pal.throneInk)
    vg.fillEllipse(ex, eY, eRx, eRy, s * -0.14, 8)
    if isP3 and not recessed then
      vg.setFillColor(pal.eyeBloodMid, 0.90)
      vg.fillCircle(ex, eY, min(eRx, eRy) * 0.65, 6)
      vg.setFillColor(pal.throneGoldSpec, 0.95)
      vg.fillCircle(ex, eY, min(eRx, eRy) * 0.28, 6)
    end
  end

  -- Cavidade nasal triangular
  POLY_TRI[1], POLY_TRI[2] =  0.0,       sy * 0.14
  POLY_TRI[3], POLY_TRI[4] =  sx * 0.16, sy * 0.46
  POLY_TRI[5], POLY_TRI[6] = -sx * 0.16, sy * 0.46
  vg.setFillColor(pal.throneInk)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  -- 3 sulcos dentários verticais
  vg.setStrokeColor(pal.throneInk, 0.88)
  vg.setLineWidth(0.50)
  vg.beginPath()
  vg.moveTo(-sx * 0.24, sy * 0.58); vg.lineTo(-sx * 0.24, sy * 0.88)
  vg.moveTo( 0.0,       sy * 0.58); vg.lineTo( 0.0,       sy * 0.90)
  vg.moveTo( sx * 0.24, sy * 0.58); vg.lineTo( sx * 0.24, sy * 0.88)
  vg.stroke()

  -- Arco especular na fronte e 2 micro-glints zigomáticos
  local specCol = recessed and pal.throneGoldLit or pal.throneGoldSpec
  vg.setStrokeColor(specCol, recessed and 0.52 or 0.90)
  vg.setLineWidth(max(0.50, sx * 0.13))
  vg.beginPath()
  vg.moveTo(-sx * 0.52, -sy * 0.60)
  vg.lineTo(-sx * 0.06, -sy * 0.78)
  vg.lineTo( sx * 0.34, -sy * 0.68)
  vg.stroke()

  vg.setFillColor(specCol, recessed and 0.48 or 0.88)
  vg.fillCircle(-sx * 0.56, sy * 0.28, max(0.35, sx * 0.08), 6)
  vg.fillCircle( sx * 0.56, sy * 0.28, max(0.35, sx * 0.08), 6)

  vg.pop()
end

-- ============================================================================
-- 7. Auto-teste Headless Zero-GC (Fase 1)
-- ============================================================================
local REQUIRED_PAL_KEYS = {
  "key", "ink", "ao", "bounce",
  "robeInk", "robeVoid", "robeTail", "robeDeep", "robeMid", "robeLit", "robeRim", "robeInside",
  "stoleDeep", "stoleMid", "stoleLit",
  "steelInk", "steelDark", "steelMid", "steelLit", "steelEdge",
  "goldShadow", "goldDark", "goldMid", "goldLit", "goldHi",
  "boneInk", "boneShadow", "boneShade", "boneMid", "boneLit", "boneHi",
  "boneRecessed", "boneRecessedDark",
  "skullTop", "skullForehead", "skullMid", "skullLit",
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
  -- Novas chaves da foice carmesim gótica (14)
  "scytheInk", "scytheBladeDeep", "scytheBladeDark", "scytheBladeMid",
  "scytheBladeLit", "scytheBladeHi", "scytheBladeGlint",
  "scytheShaftDark", "scytheShaftMid", "scytheShaftLit", "scytheShaftHi",
  "scytheIronDark", "scytheIronMid", "scytheIronLit",
  -- Novas chaves do Trono de Ossos Dourados (11)
  "throneInk", "throneGoldAbyss", "throneGoldDeep", "throneGoldShade", "throneGoldMid",
  "throneGoldLit", "throneGoldHi", "throneGoldSpec", "throneGoldBounce",
  "throneStoneDark", "throneStoneMid",
  -- Novas chaves de núcleo torácico, véu vivo e telecinese (9)
  "chestEmberCore", "chestEmberMid", "chestEmberGlow",
  "veilCore", "veilMid", "veilRim",
  "bladeAwakeEdge", "telekinesisOuter", "telekinesisInner",
}

local REQUIRED_GRAD_KEYS = {
  "robeLit", "robeMid", "robeShade", "hoodInner", "steelPlate", "goldTrim",
  "boneLit", "boneShade", "hornGrad", "soulCore", "soulAura", "eyeGlow",
  "mouthFlame", "wingPlume", "scytheEdge", "scythePlasma", "scytheShaft", "scytheIron",
  "lanternCore", "lanternAura", "haloGlow",
  -- Novos gradientes obscuros / anatômicos (6)
  "mistPlume", "mistGround", "eyeBlood", "cloakBack", "cloakShawl", "skullShade",
  -- Novos gradientes do Trono de Ossos Dourados (6)
  "throneGoldBone", "throneGoldCyl", "throneGoldRecessed", "throneGoldPlate", "throneGoldSkull", "throneDais",
  -- Núcleo sepulcral torácico (1)
  "chestEmber",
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
  local prevJit = jit and jit.status and jit.status()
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

    -- 3b. Proxy Zero-GC do Trono de Ossos Dourados
    for _, pk in ipairs({ "p1", "p2", "p3", "vuln" }) do
      local pal = M.PALS[pk]
      local tPal = M.selectThroneBonePalette(pal)
      assert(tPal == M.THRONE_BONE_PALS[pk], "selectThroneBonePalette mismatch for " .. pk)
      assert(tPal.boneInk == pal.throneInk, "throne boneInk mismatch for " .. pk)
      assert(tPal.boneShadow == pal.throneGoldDeep, "throne boneShadow mismatch for " .. pk)
      assert(tPal.boneShade == pal.throneGoldShade, "throne boneShade mismatch for " .. pk)
      assert(tPal.boneMid == pal.throneGoldMid, "throne boneMid mismatch for " .. pk)
      assert(tPal.boneLit == pal.throneGoldLit, "throne boneLit mismatch for " .. pk)
      assert(tPal.boneHi == pal.throneGoldHi, "throne boneHi mismatch for " .. pk)
    end
    assert(M.selectThroneBonePalette(nil) == M.THRONE_BONE_PALS.p1, "selectThroneBonePalette nil fallback failed")
    assert(M.PALS.p1.throneGoldLit ~= M.PALS.vuln.throneGoldLit, "P1 and Vuln throne gold colors must differ")

    -- 4. Buffers scratch
    for _, bk in ipairs(REQUIRED_POLY_KEYS) do
      assert(type(M.POLY[bk]) == "table" and #M.POLY[bk] >= 6, "Invalid POLY buffer " .. bk)
    end

    -- 5. Garantir cristal P1 ≠ P2 (P1 ciano lapidado vs P2 turquesa-sepulcral) e foice P1 ≠ Vuln
    assert(M.PALS.p1.crystalBright ~= M.PALS.p2.crystalBright, "P1 and P2 crystal colors must differ")
    assert(M.PALS.p1.scytheBladeLit ~= M.PALS.vuln.scytheBladeLit, "P1 and Vuln scythe blade colors must differ")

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
      vg.setFillGradient(setLin(gr.throneGoldBone, 14, 70, 42, 70))
      vg.fillRect(14, 70, 28, 12)
      vg.setFillGradient(setLin(gr.throneGoldCyl, 14, 56, 42, 56))
      vg.fillRect(14, 56, 28, 10)
      vg.setFillGradient(setLin(gr.throneGoldRecessed, 46, 56, 74, 56))
      vg.fillRect(46, 56, 28, 10)
      vg.setFillGradient(setLin(gr.throneGoldPlate, 46, 70, 74, 70))
      vg.fillRect(46, 70, 28, 10)
      vg.setFillGradient(setLin(gr.throneGoldSkull, 78, 70, 104, 70))
      vg.fillRect(78, 70, 26, 10)
      vg.setFillGradient(setLin(gr.throneDais, 14, 84, 14, 96))
      vg.fillRect(14, 84, 48, 12)
      vg.setFillGradient(setRad(gr.chestEmber, 64, 58, 0.5, 64, 58, 10))
      vg.fillCircle(64, 58, 10, 12)
      vg.setFillGradient(nil)
      -- 4 novas primitivas ósseas (normal + shadow pass + flareMul escultural)
      M.drawAnatomicalBone(24, 36, 24, 72, 3.6, 3.0, 3.2, pal, false, 1, 1.15)
      M.drawAnatomicalBone(36, 36, 36, 72, 3.6, 3.0, 3.2, pal, true, -1, 1.15)
      local thronePal = M.selectThroneBonePalette(pal)
      M.drawAnatomicalBone(108, 36, 108, 72, 3.6, 3.0, 3.2, thronePal, false, 1, 1.15)
      -- Primitivas de ouro metálico NMM (normal, shadow, recessed, P3)
      M.drawGoldBone(16, 18, 16, 52, 4.4, 3.6, 3.8, pal, gr, false, 1, 1.15, false)
      M.drawGoldBone(28, 18, 28, 52, 4.4, 3.6, 3.8, pal, gr, true, -1, 1.15, false)
      M.drawGoldBone(40, 18, 40, 52, 4.4, 3.6, 3.8, pal, gr, false, 1, 1.15, true)
      M.drawGoldSkullMini(84, 24, 6.0, 6.4, 0.0, pal, gr, false, false, false)
      M.drawGoldSkullMini(100, 24, 6.0, 6.4, 0.08, pal, gr, true, false, false)
      M.drawGoldSkullMini(84, 42, 6.0, 6.4, -0.06, pal, gr, false, true, false)
      M.drawGoldSkullMini(100, 42, 6.0, 6.4, 0.0, pal, gr, false, false, true)
      M.drawBoneHandOpen(48, 32, -1, 1.0, pal, false)
      M.drawBoneHandOpen(62, 32, 1, 1.0, pal, true)
      M.drawBoneHandGrip(78, 48, 3.6, pal, false)
      M.drawBoneHandGrip(96, 48, 3.6, pal, true)
      M.drawBoneFoot(42, 96, -1, pal, false)
      M.drawBoneFoot(82, 96, 1, pal, true)
    end

    local function runStep(idx)
      local m = idx % 4
      local p, g = M.selectPalette(m == 0, m == 2, m == 3)
      drawAll(p, g)
    end
    local memBefore, memAfter = 0, 0

    lg.setCanvas(testC)
    if jit and jit.off then jit.off(); jit.flush() end
    collectgarbage("collect")
    collectgarbage("collect")
    collectgarbage("stop")

    love.math.triangulate = function(...)
      triCalls = triCalls + 1
      return origTri(...)
    end
    vg.setShadow = function(...)
      shadowCalls = shadowCalls + 1
      return origSetShadow(...)
    end

    -- Warmup no mesmo stack-frame (runStep) com GC parado para estabilizar pilha LuaJIT e buffers
    for w = 1, 20 do runStep(w) end

    triCalls = 0
    shadowCalls = 0
    memBefore = collectgarbage("count")
    for f = 1, 120 do runStep(20 + f) end
    memAfter = collectgarbage("count")
    collectgarbage("restart")
    if prevJit and jit and jit.on then jit.on() end
    deltaKb = memAfter - memBefore
    if deltaKb < 0 then deltaKb = 0 end

    assert(triCalls == 0, "Expected tri=0, got " .. tostring(triCalls))
    assert(shadowCalls == 0, "Expected shadow=0, got " .. tostring(shadowCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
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
