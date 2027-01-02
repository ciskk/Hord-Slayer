-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Trono de Ossos Dourados (42 Peças Anatômicas: 34 BACK + 8 FRONT, Ouro Metálico NMM 8-stops,
-- Cache Offscreen Zero-GC, Pose Sentada IK, Dinâmica Determinística COLLAPSE /
-- REASSEMBLE / SHATTER_DEATH, Fissuras, Destroços em Mundo e Auto-Teste Zero-GC).
-- Espaço local do corpo antes de BODY_SCALE = 1.80 (solo FOOT_LOCAL_Y = 74.0, assento = 22.0).
-- 100% Zero-GC, estritamente convexo (tri = 0), zero vg.setShadow, zero vg.setLineDash,
-- suporte completo a isShadowPass e preservação de vg.getAlpha().

local vg = require("src.render.vg")
local mats = require("src.render.bosses.supremeReaperMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local abs = math.abs
local max = math.max
local min = math.min
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local seg = mats.seg
local hashUnit = mats.hashUnit
local tracePolyN = mats.tracePolyN
local setLin = mats.setLin

-- Buffers scratch pré-alocados (zero alocações por frame)
local POLY_TRI  = mats.POLY.TRI
local POLY_QUAD = mats.POLY.QUAD
local POLY_PENT = mats.POLY.PENT
local POLY_HEX  = mats.POLY.HEX
local POLY_OCT  = mats.POLY.OCT
local POLY_RIB  = mats.POLY.RIB

-- Tabelas estáticas Zero-GC dos mosaicos de ossuário (espaço local de cada peça)
local BACKWALL_LOWER_SKULLS = {
  { -21.0, -5.5, 4.3, 4.5, -0.08 },
  {  21.0, -5.5, 4.3, 4.5,  0.08 },
  { -20.5,  6.5, 4.4, 4.6,  0.06 },
  {  20.5,  6.5, 4.4, 4.6, -0.06 },
  {  -9.0,  2.0, 4.0, 4.2, -0.05 },
  {   9.0,  2.0, 4.0, 4.2,  0.05 },
}

local BACKWALL_MID_SKULLS = {
  { -21.5, -9.0, 4.4, 4.6, -0.10 },
  {  21.5, -9.0, 4.4, 4.6,  0.10 },
  { -22.0,  0.5, 4.5, 4.7,  0.05 },
  {  22.0,  0.5, 4.5, 4.7, -0.05 },
  { -21.0,  9.5, 4.3, 4.5, -0.06 },
  {  21.0,  9.5, 4.3, 4.5,  0.06 },
}

local BACKWALL_UPPER_SKULLS = {
  { -20.5,   7.0, 4.2, 4.4, -0.14 },
  {  20.5,   7.0, 4.2, 4.4,  0.14 },
  { -12.0,  -2.5, 4.3, 4.5, -0.10 },
  {  12.0,  -2.5, 4.3, 4.5,  0.10 },
  {   0.0, -10.0, 4.4, 4.6,  0.00 },
}

local UNDERSEAT_SKULLS = {
  { -17.0, -7.0, 4.5, 4.7, -0.06 },
  {  -5.8, -7.2, 4.6, 4.8,  0.04 },
  {   5.8, -7.2, 4.6, 4.8, -0.04 },
  {  17.0, -7.0, 4.5, 4.7,  0.06 },
  { -19.5,  7.5, 4.4, 4.6,  0.07 },
  {  -9.8,  7.8, 4.5, 4.7, -0.04 },
  {   0.0,  7.4, 4.6, 4.8,  0.00 },
  {   9.8,  7.8, 4.5, 4.7,  0.04 },
  {  19.5,  7.5, 4.4, 4.6, -0.07 },
}

local SIDE_PANEL_SKULLS_Y = { -11.5, 10.5 }
local SEAT_SKULL_X = { -16.5, 0.0, 16.5 }
local SEAT_DIAMOND_X = { -8.2, 8.2 }
local DAIS_LOWER_SKULL_X   = { -35.0, -21.0, -7.0, 7.0, 21.0, 35.0 }
local DAIS_LOWER_DIAMOND_X = { -28.0, -14.0, 0.0, 14.0, 28.0 }
local DAIS_UPPER_SKULL_X   = { -27.5, -14.0, 0.0, 14.0, 27.5 }
local DAIS_UPPER_DIAMOND_X = { -20.8, -7.0, 7.0, 20.8 }

local BODY_SCALE = mats.BODY_SCALE
M.FOOT_LOCAL_Y = mats.FOOT_LOCAL_Y -- 74.0
M.SEAT_LOCAL_Y = 22.0
local GROUND_Y = M.FOOT_LOCAL_Y * BODY_SCALE -- 133.2

-- Cache offscreen Zero-GC (padrão ignis.lua / roland.lua)
local BAKE_DPI = 3
local BACK_CANVAS_W, BACK_CANVAS_H, BACK_ANCHOR_X, BACK_ANCHOR_Y = 140, 200, 70, 112
local FRONT_CANVAS_W, FRONT_CANVAS_H, FRONT_ANCHOR_X, FRONT_ANCHOR_Y = 104, 106, 52, 14
local LAYER_CACHE = {} -- [palKey][shIdx][layerIdx] = Canvas
local PIECE_CACHE = {} -- [palKey][shIdx][pieceIdx] = Canvas

local function releaseNestedCache(tbl)
  for _, byShadow in pairs(tbl) do
    for _, byItem in pairs(byShadow) do
      for k, c in pairs(byItem) do
        if c and c.release then c:release() end
        byItem[k] = nil
      end
    end
  end
  for k in pairs(tbl) do
    tbl[k] = nil
  end
end

function M.clearCache()
  releaseNestedCache(LAYER_CACHE)
  releaseNestedCache(PIECE_CACHE)
end

-- ============================================================================
-- 1. Construção Estática das 42 Peças Anatômicas (34 BACK + 8 FRONT)
-- ============================================================================
local function makeRibPiece(id, ax, ay, side, thick, n1x, n1y, w1, n2x, n2y, w2, n3x, n3y, w3, n4x, n4y, w4, n5x, n5y, w5)
  local s = side
  return {
    id = id,
    layer = "BACK",
    kind = "RIB",
    ax = ax,
    ay = ay,
    arot = 0.0,
    side = side,
    thick = thick,
    -- 5 nós pré-convertidos para o espaço local da peça (load-time apenas)
    nodes = {
      { x = s * n1x - ax, y = n1y - ay, w = w1 },
      { x = s * n2x - ax, y = n2y - ay, w = w2 },
      { x = s * n3x - ax, y = n3y - ay, w = w3 },
      { x = s * n4x - ax, y = n4y - ay, w = w4 },
      { x = s * n5x - ax, y = n5y - ay, w = w5 },
    },
  }
end

local THRONE_PIECES = {
  -- ── Camada BACK (34 peças — atrás de Thanatos, ordem pintor trás → frente) ──
  {
    id = "dais_lower", layer = "BACK", kind = "DAIS", tier = 1,
    ax = 0.0, ay = 73.5, arot = 0.0, side = 0,
    hw = 48.0, topW = 44.0, hh = 3.8,
    bakeW = 108, bakeH = 20, bakeAx = 54, bakeAy = 10,
  },
  {
    id = "dais_upper", layer = "BACK", kind = "DAIS", tier = 2,
    ax = 0.0, ay = 67.8, arot = 0.0, side = 0,
    hw = 39.5, topW = 35.5, hh = 3.6,
    bakeW = 90, bakeH = 20, bakeAx = 45, bakeAy = 10,
  },
  -- Paredes-ossuário sólidas do espaldar (zero buracos de chão)
  {
    id = "backwall_lower", layer = "BACK", kind = "BACKWALL", tier = 1,
    ax = 0.0, ay = 8.0, arot = 0.0, side = 0,
    hw = 30.0, hh = 16.0,
    bakeW = 72, bakeH = 44, bakeAx = 36, bakeAy = 22,
  },
  {
    id = "backwall_mid", layer = "BACK", kind = "BACKWALL", tier = 2,
    ax = 0.0, ay = -21.0, arot = 0.0, side = 0,
    topW = 31.5, botW = 30.0, hh = 16.0,
    bakeW = 74, bakeH = 44, bakeAx = 37, bakeAy = 22,
  },
  {
    id = "backwall_upper", layer = "BACK", kind = "BACKWALL", tier = 3,
    ax = 0.0, ay = -50.0, arot = 0.0, side = 0,
    hw = 31.5, hh = 23.0,
    bakeW = 74, bakeH = 54, bakeAx = 37, bakeAy = 30,
  },
  -- Pedestal frontal fechado sob o assento + painéis laterais
  {
    id = "underseat_core", layer = "BACK", kind = "UNDERSEAT_CORE",
    ax = 0.0, ay = 47.0, arot = 0.0, side = 0,
    hw = 28.5, hh = 20.5,
    bakeW = 68, bakeH = 52, bakeAx = 34, bakeAy = 26,
  },
  {
    id = "side_panel_L", layer = "BACK", kind = "SIDE_PANEL",
    ax = -29.5, ay = 39.5, arot = 0.0, side = -1,
    hw = 5.0, hh = 27.5,
    bakeW = 20, bakeH = 66, bakeAx = 10, bakeAy = 33,
  },
  {
    id = "side_panel_R", layer = "BACK", kind = "SIDE_PANEL",
    ax = 29.5, ay = 39.5, arot = 0.0, side = 1,
    hw = 5.0, hh = 27.5,
    bakeW = 20, bakeH = 66, bakeAx = 10, bakeAy = 33,
  },
  { id = "underseat_arch_L", layer = "BACK", kind = "UNDERSEAT_ARCH", ax = -17.0, ay = 46.5, arot = 0.0, side = -1, bakeW = 34, bakeH = 52, bakeAx = 17, bakeAy = 26 },
  { id = "underseat_arch_R", layer = "BACK", kind = "UNDERSEAT_ARCH", ax =  17.0, ay = 46.5, arot = 0.0, side =  1, bakeW = 34, bakeH = 52, bakeAx = 17, bakeAy = 26 },
  {
    id = "pillar_back_L", layer = "BACK", kind = "PILLAR",
    ax = -29.0, ay = 3.0, arot = 0.0, side = -1,
    halfLen = 63.0,
    bakeW = 24, bakeH = 160, bakeAx = 12, bakeAy = 86,
  },
  {
    id = "pillar_back_R", layer = "BACK", kind = "PILLAR",
    ax = 29.0, ay = 3.0, arot = 0.0, side = 1,
    halfLen = 63.0,
    bakeW = 24, bakeH = 160, bakeAx = 12, bakeAy = 86,
  },

  -- 6 pares de costelas maciças imbricadas (envergadura |x| <= 46.0, livres das foices P3 em ±50.0)
  makeRibPiece("rib_1L", -19.0,  -5.0, -1, 4.2,  4.0,  -3.0, 0.88,  16.0,  -5.0, 1.00,  28.0,  -9.0, 0.98,  36.0, -14.0, 0.82,  39.0, -19.0, 0.28),
  makeRibPiece("rib_1R",  19.0,  -5.0,  1, 4.2,  4.0,  -3.0, 0.88,  16.0,  -5.0, 1.00,  28.0,  -9.0, 0.98,  36.0, -14.0, 0.82,  39.0, -19.0, 0.28),
  makeRibPiece("rib_2L", -21.0, -17.0, -1, 4.5,  4.0, -14.0, 0.88,  18.0, -16.0, 1.00,  31.0, -21.0, 0.98,  40.0, -27.0, 0.82,  43.0, -33.0, 0.28),
  makeRibPiece("rib_2R",  21.0, -17.0,  1, 4.5,  4.0, -14.0, 0.88,  18.0, -16.0, 1.00,  31.0, -21.0, 0.98,  40.0, -27.0, 0.82,  43.0, -33.0, 0.28),
  makeRibPiece("rib_3L", -23.0, -29.0, -1, 4.8,  4.0, -25.0, 0.90,  19.0, -27.0, 1.00,  33.0, -32.0, 0.98,  43.0, -39.0, 0.82,  46.0, -46.0, 0.26),
  makeRibPiece("rib_3R",  23.0, -29.0,  1, 4.8,  4.0, -25.0, 0.90,  19.0, -27.0, 1.00,  33.0, -32.0, 0.98,  43.0, -39.0, 0.82,  46.0, -46.0, 0.26),
  makeRibPiece("rib_4L", -23.0, -41.0, -1, 4.7,  4.0, -36.0, 0.90,  19.0, -38.0, 1.00,  33.0, -44.0, 0.98,  42.0, -51.0, 0.80,  45.0, -58.0, 0.26),
  makeRibPiece("rib_4R",  23.0, -41.0,  1, 4.7,  4.0, -36.0, 0.90,  19.0, -38.0, 1.00,  33.0, -44.0, 0.98,  42.0, -51.0, 0.80,  45.0, -58.0, 0.26),
  makeRibPiece("rib_5L", -21.0, -52.0, -1, 4.4,  4.0, -47.0, 0.88,  18.0, -50.0, 1.00,  30.0, -56.0, 0.96,  38.0, -63.0, 0.78,  41.0, -70.0, 0.24),
  makeRibPiece("rib_5R",  21.0, -52.0,  1, 4.4,  4.0, -47.0, 0.88,  18.0, -50.0, 1.00,  30.0, -56.0, 0.96,  38.0, -63.0, 0.78,  41.0, -70.0, 0.24),
  makeRibPiece("rib_6L", -17.0, -62.0, -1, 4.0,  4.0, -57.0, 0.86,  15.0, -60.0, 1.00,  25.0, -66.0, 0.94,  31.0, -73.0, 0.74,  33.0, -80.0, 0.22),
  makeRibPiece("rib_6R",  17.0, -62.0,  1, 4.0,  4.0, -57.0, 0.86,  15.0, -60.0, 1.00,  25.0, -66.0, 0.94,  31.0, -73.0, 0.74,  33.0, -80.0, 0.22),

  -- Coluna vertebral contínua de 6 vértebras sem frestas (y = +14..-51, sobreposição de 2–3u)
  { id = "vert_1", layer = "BACK", kind = "VERTEBRA", ax = 0.0, ay =  14.0, arot = 0.0, side = 0, w = 14.0, h = 15.0 },
  { id = "vert_2", layer = "BACK", kind = "VERTEBRA", ax = 0.0, ay =   1.0, arot = 0.0, side = 0, w = 13.5, h = 15.0 },
  { id = "vert_3", layer = "BACK", kind = "VERTEBRA", ax = 0.0, ay = -12.0, arot = 0.0, side = 0, w = 13.0, h = 15.0 },
  { id = "vert_4", layer = "BACK", kind = "VERTEBRA", ax = 0.0, ay = -25.0, arot = 0.0, side = 0, w = 12.5, h = 15.0 },
  { id = "vert_5", layer = "BACK", kind = "VERTEBRA", ax = 0.0, ay = -38.0, arot = 0.0, side = 0, w = 12.0, h = 15.0 },
  { id = "vert_6", layer = "BACK", kind = "VERTEBRA", ax = 0.0, ay = -51.0, arot = 0.0, side = 0, w = 11.8, h = 15.5 },

  -- Coroa-Crânio Soberana Tripla
  { id = "crown_flank_L", layer = "BACK", kind = "CROWN_FLANK", ax = -15.5, ay = -64.0, arot = 0.0, side = -1, bakeW = 40, bakeH = 48, bakeAx = 22, bakeAy = 28 },
  { id = "crown_flank_R", layer = "BACK", kind = "CROWN_FLANK", ax =  15.5, ay = -64.0, arot = 0.0, side =  1, bakeW = 40, bakeH = 48, bakeAx = 18, bakeAy = 28 },
  { id = "crown_skull",   layer = "BACK", kind = "CROWN_SKULL", ax =   0.0, ay = -68.5, arot = 0.0, side =  0, bakeW = 60, bakeH = 54, bakeAx = 30, bakeAy = 34 },
  {
    id = "seat", layer = "BACK", kind = "SEAT",
    ax = 0.0, ay = 26.0, arot = 0.0, side = 0,
    hw = 29.0, hh = 6.0,
    bakeW = 68, bakeH = 22, bakeAx = 34, bakeAy = 11,
  },

  -- ── Camada FRONT (8 peças — à frente da pelve/coxas para profundidade 2.5D) ──
  { id = "pillar_front_L", layer = "FRONT", kind = "FRONT_PILLAR", ax = -31.0, ay = 41.5, arot = 0.0, side = -1, halfLen = 25.5, bakeW = 20, bakeH = 66, bakeAx = 10, bakeAy = 33 },
  { id = "pillar_front_R", layer = "FRONT", kind = "FRONT_PILLAR", ax =  31.0, ay = 41.5, arot = 0.0, side =  1, halfLen = 25.5, bakeW = 20, bakeH = 66, bakeAx = 10, bakeAy = 33 },
  { id = "claw_foot_L",    layer = "FRONT", kind = "CLAW_FOOT",    ax = -33.0, ay = 72.0, arot = 0.0, side = -1, bakeW = 24, bakeH = 18, bakeAx = 12, bakeAy = 9 },
  { id = "claw_foot_R",    layer = "FRONT", kind = "CLAW_FOOT",    ax =  33.0, ay = 72.0, arot = 0.0, side =  1, bakeW = 24, bakeH = 18, bakeAx = 12, bakeAy = 9 },
  { id = "armrest_L",      layer = "FRONT", kind = "ARMREST",      ax = -29.0, ay = 13.5, arot = 0.0, side = -1, bakeW = 26, bakeH = 26, bakeAx = 13, bakeAy = 13 },
  { id = "armrest_R",      layer = "FRONT", kind = "ARMREST",      ax =  29.0, ay = 13.5, arot = 0.0, side =  1, bakeW = 26, bakeH = 26, bakeAx = 13, bakeAy = 13 },
  { id = "finial_skull_L", layer = "FRONT", kind = "FINIAL_SKULL", ax = -31.0, ay =  8.0, arot = 0.0, side = -1, bakeW = 22, bakeH = 24, bakeAx = 11, bakeAy = 12 },
  { id = "finial_skull_R", layer = "FRONT", kind = "FINIAL_SKULL", ax =  31.0, ay =  8.0, arot = 0.0, side =  1, bakeW = 22, bakeH = 24, bakeAx = 11, bakeAy = 12 },
}

M.PIECES = THRONE_PIECES

-- Pré-cálculo determinístico da física de colapso (Intro/Morte) e remontagem (P3)
for i = 1, #THRONE_PIECES do
  local pc = THRONE_PIECES[i]
  local h1 = hashUnit(i * 1.93 + 0.17)
  local h2 = hashUnit(i * 3.17 + 0.43)
  local h3 = hashUnit(i * 4.61 + 0.71)
  local h4 = hashUnit(i * 5.89 + 0.29)
  local h5 = hashUnit(i * 7.43 + 0.61)
  local hFade = hashUnit(i * 6.73 + 0.41)
  local dir = (pc.side ~= 0) and pc.side or ((h1 < 0.5) and -1 or 1)
  local id = pc.id
  local k = pc.kind

  -- Cascata de colapso de cima para baixo
  local fallDelay
  if k == "CROWN_SKULL" then
    fallDelay = 0.00
  elseif k == "CROWN_FLANK" then
    fallDelay = lerp(0.01, 0.08, h1)
  elseif k == "BACKWALL" and pc.tier == 3 then
    fallDelay = lerp(0.06, 0.16, h1)
  elseif id == "rib_6L" or id == "rib_6R" or id == "rib_5L" or id == "rib_5R"
      or id == "rib_4L" or id == "rib_4R" or id == "rib_3L" or id == "rib_3R"
      or id == "vert_6" or id == "vert_5" or id == "vert_4" or id == "vert_3" then
    fallDelay = lerp(0.03, 0.18, h1)
  elseif k == "BACKWALL" then
    fallDelay = lerp(0.18, 0.34, h1)
  elseif k == "UNDERSEAT_CORE" or k == "UNDERSEAT_ARCH" or k == "SIDE_PANEL" then
    fallDelay = lerp(0.28, 0.44, h1)
  elseif k == "SEAT" or k == "CLAW_FOOT" or k == "DAIS" then
    fallDelay = lerp(0.32, 0.52, h1)
  else
    fallDelay = lerp(0.16, 0.38, h1)
  end
  local fallDur = min(0.44, max(0.30, 0.96 - fallDelay))

  local landX, landY, landRot, bounceH
  if k == "DAIS" then
    landX = pc.ax + dir * lerp(2.0, 6.5, h2)
    landY = lerp(72.0, 76.5, h3)
    landRot = dir * lerp(0.05, 0.14, h4)
    bounceH = lerp(3.5, 4.6, h5)
  elseif k == "SEAT" then
    landX = pc.ax + dir * lerp(4.0, 11.0, h2)
    landY = lerp(70.0, 74.0, h3)
    landRot = dir * lerp(0.18, 0.36, h4)
    bounceH = lerp(4.2, 5.8, h5)
  elseif k == "BACKWALL" or k == "UNDERSEAT_CORE" then
    landX = pc.ax + dir * lerp(4.0, 14.0, h2)
    landY = lerp(70.0, 75.5, h3)
    landRot = dir * lerp(0.12, 0.34, h4)
    bounceH = lerp(3.6, 5.2, h5)
  elseif k == "SIDE_PANEL" or k == "UNDERSEAT_ARCH" then
    landX = max(-54.0, min(54.0, pc.ax + dir * lerp(8.0, 18.0, h2)))
    landY = lerp(70.5, 76.0, h3)
    landRot = dir * lerp(0.75, 1.35, h4)
    bounceH = lerp(4.0, 6.0, h5)
  elseif k == "PILLAR" or k == "FRONT_PILLAR" then
    landX = max(-54.0, min(54.0, pc.ax + dir * lerp(8.0, 18.0, h2)))
    landY = lerp(71.0, 76.0, h3)
    landRot = dir * lerp(1.22, 1.52, h4)
    bounceH = lerp(4.0, 6.2, h5)
  else
    landX = max(-58.0, min(58.0, pc.ax + dir * lerp(8.0, 24.0, h2)))
    landY = lerp(67.0, 78.0, h3)
    landRot = dir * lerp(0.45, 2.20, h4)
    bounceH = lerp(4.5, 9.5, h5)
  end

  pc.fallDelay = fallDelay
  pc.fallDur   = fallDur
  pc.dropVx    = landX - pc.ax
  pc.dropVy0   = -lerp(3.0, 8.5, h2)
  pc.gravity   = lerp(220.0, 340.0, h3)
  pc.landX     = landX
  pc.landY     = landY
  pc.landRot   = landRot
  pc.bounceH   = bounceH
  pc.bounceRot = dir * lerp(0.06, 0.18, h1)
  pc.fadeOrder = lerp(0.0, 0.35, hFade)

  -- Remontagem da Fase 3 em 4 ondas escalonadas (todas concluídas até p <= 0.715)
  local riseDelay, riseEnd
  if k == "DAIS" or k == "CLAW_FOOT" then
    riseDelay = lerp(0.22, 0.26, h1)
    riseEnd = riseDelay + 0.13
  elseif k == "UNDERSEAT_CORE" or k == "UNDERSEAT_ARCH" or k == "SIDE_PANEL" then
    riseDelay = lerp(0.28, 0.33, h1)
    riseEnd = riseDelay + 0.14
  elseif k == "PILLAR" or k == "FRONT_PILLAR" or k == "SEAT" then
    riseDelay = lerp(0.30, 0.34, h1)
    riseEnd = riseDelay + 0.14
  elseif k == "BACKWALL" then
    riseDelay = lerp(0.38, 0.44, h1)
    riseEnd = riseDelay + 0.15
  elseif k == "VERTEBRA" or k == "RIB" then
    riseDelay = lerp(0.40, 0.45, h1)
    riseEnd = riseDelay + 0.15
  else
    riseDelay = lerp(0.50, 0.56, h1)
    riseEnd = min(0.715, riseDelay + 0.15)
  end

  local brokenRot
  if k == "PILLAR" or k == "FRONT_PILLAR" then
    brokenRot = dir * lerp(1.15, 1.50, h2)
  elseif k == "BACKWALL" or k == "UNDERSEAT_CORE" then
    brokenRot = dir * lerp(0.15, 0.42, h2)
  elseif k == "DAIS" then
    brokenRot = dir * lerp(0.06, 0.16, h2)
  else
    brokenRot = dir * lerp(0.45, 2.15, h2)
  end

  pc.riseDelay    = riseDelay
  pc.riseEnd      = riseEnd
  pc.emergeX      = max(-64.0, min(64.0, pc.ax + dir * lerp(10.0, 30.0, h4)))
  pc.emergeY      = lerp(68.0, 82.0, h5)
  pc.brokenRot    = brokenRot
  pc.arcLift      = lerp(12.0, 28.0, h3)
  pc.overshootRot = (h2 - 0.5) * 0.42
end

-- 10 fendas radiais douradas pré-calculadas no solo em torno de (0, GROUND_Y)
local FLOOR_FISSURES = {}
for i = 1, 10 do
  local h1 = hashUnit(i * 2.31 + 0.37)
  local h2 = hashUnit(i * 4.79 + 0.63)
  local h3 = hashUnit(i * 8.13 + 0.19)
  local ang = ((i - 1) * (TAU / 10)) + (h1 - 0.5) * 0.28
  local len = 72.0 + h2 * 66.0
  local j1 = (h1 - 0.5) * 0.30
  local j2 = (h3 - 0.5) * 0.24
  local bSign = (i % 2 == 0) and 1.0 or -1.0
  local bAng = ang + bSign * (0.38 + h3 * 0.28)
  local b0Len = len * (0.42 + h1 * 0.18)
  local bLen = 18.0 + h2 * 28.0
  local b0x = cos(ang + j1) * b0Len
  local b0y = sin(ang + j1) * b0Len
  FLOOR_FISSURES[i] = {
    ca = cos(ang), sa = sin(ang),
    m1x = cos(ang + j1) * (len * 0.36),
    m1y = sin(ang + j1) * (len * 0.36),
    m2x = cos(ang + j2) * (len * 0.68),
    m2y = sin(ang + j2) * (len * 0.68),
    ex = cos(ang) * len,
    ey = sin(ang) * len,
    len = len,
    branchT = 0.48 + h3 * 0.12,
    b0x = b0x,
    b0y = b0y,
    b1x = b0x + cos(bAng) * bLen,
    b1y = b0y + sin(bAng) * bLen,
  }
end

-- 6 rachaduras luminosas estruturais no trono durante SHATTER_DEATH (p < 0.25)
local DEATH_CRACKS = {
  { -12.0, -70.0, -20.0, -48.0, -28.0, -26.0, -29.0,  2.0 },
  {  12.0, -70.0,  21.0, -46.0,  28.0, -22.0,  27.0,  8.0 },
  {   0.0, -78.0,  -2.5, -46.0,   2.5, -14.0,  -2.0, 24.0 },
  { -28.0, -34.0, -10.0, -26.0,  10.0, -30.0,  28.0, -18.0 },
  { -22.0,  26.0, -14.0,  40.0, -20.0,  56.0, -26.0, 73.0 },
  {  20.0,  26.0,  10.0,  42.0,  18.0,  58.0,  24.0, 73.0 },
}

-- 6 pontos-chave de brilho metálico de travamento (REASSEMBLE p ∈ [0.72, 0.92])
local LOCK_PULSE_ANCHORS = {
  {   0.0, -68.5, 1.25 },
  { -15.5, -64.0, 0.78 },
  {  15.5, -64.0, 0.78 },
  { -31.0,   8.0, 0.90 },
  {  31.0,   8.0, 0.90 },
  {   0.0,  26.0, 0.95 },
}

-- Dados estáticos para os 4 colares metálicos dos pilares traseiros e 3 dos frontais
local BACK_COLLAR_Y  = { -42.0, -14.0, 14.0, 44.0 }
local FRONT_COLLAR_Y = { -16.0, 0.0, 16.0 }
local CLAW_TALON_X   = { -4.6, 0.0, 4.6 }
local SIDES          = { -1, 1 }

-- ============================================================================
-- 2. Helpers Convexos Internos (Zero-GC)
-- ============================================================================
local function drawDiamond(cx, cy, rx, ry, fillCol, strokeCol, lw, fillAlpha)
  POLY_QUAD[1], POLY_QUAD[2] = cx, cy - ry
  POLY_QUAD[3], POLY_QUAD[4] = cx + rx, cy
  POLY_QUAD[5], POLY_QUAD[6] = cx, cy + ry
  POLY_QUAD[7], POLY_QUAD[8] = cx - rx, cy
  if fillAlpha ~= nil then
    vg.setFillColor(fillCol, fillAlpha)
  else
    vg.setFillColor(fillCol)
  end
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  if strokeCol then
    vg.setStrokeColor(strokeCol)
    vg.setLineWidth(lw or 0.75)
    vg.stroke()
  end
end

local function fillQuadBand(ax, ay, ha, bx, by, hb, pad, shadeOnly)
  local dx, dy = bx - ax, by - ay
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.05 then return end
  local ux, uy = dx / len, dy / len
  local nx, ny = -uy, ux
  if ny > 0 then nx, ny = -nx, -ny end -- normal orientada para cima (-Y)

  local ov = min(0.24, len * 0.08)
  local x0, y0 = ax - ux * ov, ay - uy * ov
  local x1, y1 = bx + ux * ov, by + uy * ov
  local h0 = max(0.05, ha + pad)
  local h1 = max(0.05, hb + pad)

  if not shadeOnly then
    POLY_RIB[1], POLY_RIB[2] = x0 + nx * h0, y0 + ny * h0
    POLY_RIB[3], POLY_RIB[4] = x1 + nx * h1, y1 + ny * h1
    POLY_RIB[5], POLY_RIB[6] = x1 - nx * h1, y1 - ny * h1
    POLY_RIB[7], POLY_RIB[8] = x0 - nx * h0, y0 - ny * h0
  else
    POLY_RIB[1], POLY_RIB[2] = x0, y0
    POLY_RIB[3], POLY_RIB[4] = x1, y1
    POLY_RIB[5], POLY_RIB[6] = x1 - nx * h1, y1 - ny * h1
    POLY_RIB[7], POLY_RIB[8] = x0 - nx * h0, y0 - ny * h0
  end
  tracePolyN(POLY_RIB, 8)
  vg.fill()
end

local function fillTipTri(ax, ay, ha, tx, ty, pad)
  local dx, dy = tx - ax, ty - ay
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.05 then return end
  local nx, ny = -dy / len, dx / len
  local h0 = max(0.05, ha + pad)
  local tipX = tx + (dx / len) * pad
  local tipY = ty + (dy / len) * pad
  POLY_TRI[1], POLY_TRI[2] = ax + nx * h0, ay + ny * h0
  POLY_TRI[3], POLY_TRI[4] = tipX, tipY
  POLY_TRI[5], POLY_TRI[6] = ax - nx * h0, ay - ny * h0
  tracePolyN(POLY_TRI, 6)
  vg.fill()
end

local function drawFacetedDiamond(cx, cy, rx, ry, lightCol, shadeCol, strokeCol, lw)
  -- Metade esquerda iluminada + metade direita sombreada (lapidação metálica NMM)
  POLY_TRI[1], POLY_TRI[2] = cx, cy - ry
  POLY_TRI[3], POLY_TRI[4] = cx, cy + ry
  POLY_TRI[5], POLY_TRI[6] = cx - rx, cy
  vg.setFillColor(lightCol)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  POLY_TRI[1], POLY_TRI[2] = cx, cy - ry
  POLY_TRI[3], POLY_TRI[4] = cx + rx, cy
  POLY_TRI[5], POLY_TRI[6] = cx, cy + ry
  vg.setFillColor(shadeCol)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  if strokeCol then
    POLY_QUAD[1], POLY_QUAD[2] = cx, cy - ry
    POLY_QUAD[3], POLY_QUAD[4] = cx + rx, cy
    POLY_QUAD[5], POLY_QUAD[6] = cx, cy + ry
    POLY_QUAD[7], POLY_QUAD[8] = cx - rx, cy
    vg.setStrokeColor(strokeCol)
    vg.setLineWidth(lw or 0.70)
    tracePolyN(POLY_QUAD, 8)
    vg.stroke()
  end
end

local function fillQuadBandGrad(ax, ay, ha, bx, by, hb, gradDesc)
  local dx, dy = bx - ax, by - ay
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.05 then return end
  local ux, uy = dx / len, dy / len
  local nx, ny = -uy, ux
  if ny > 0 then nx, ny = -nx, -ny end -- normal orientada para cima (-Y)

  local ov = min(0.24, len * 0.08)
  local x0, y0 = ax - ux * ov, ay - uy * ov
  local x1, y1 = bx + ux * ov, by + uy * ov
  local h0 = max(0.05, ha)
  local h1 = max(0.05, hb)
  local mx, my = (ax + bx) * 0.5, (ay + by) * 0.5
  local span = max(0.5, max(h0, h1))

  POLY_RIB[1], POLY_RIB[2] = x0 + nx * h0, y0 + ny * h0
  POLY_RIB[3], POLY_RIB[4] = x1 + nx * h1, y1 + ny * h1
  POLY_RIB[5], POLY_RIB[6] = x1 - nx * h1, y1 - ny * h1
  POLY_RIB[7], POLY_RIB[8] = x0 - nx * h0, y0 - ny * h0
  vg.setFillGradient(setLin(gradDesc, mx + nx * span, my + ny * span, mx - nx * span, my - ny * span))
  tracePolyN(POLY_RIB, 8)
  vg.fill()
  vg.setFillGradient(nil)
end

local function fillTipTriGrad(ax, ay, ha, tx, ty, gradDesc)
  local dx, dy = tx - ax, ty - ay
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.05 then return end
  local nx, ny = -dy / len, dx / len
  if ny > 0 then nx, ny = -nx, -ny end
  local h0 = max(0.05, ha)
  local mx, my = ax + dx * 0.35, ay + dy * 0.35
  local span = max(0.5, h0)

  POLY_TRI[1], POLY_TRI[2] = ax + nx * h0, ay + ny * h0
  POLY_TRI[3], POLY_TRI[4] = tx, ty
  POLY_TRI[5], POLY_TRI[6] = ax - nx * h0, ay - ny * h0
  vg.setFillGradient(setLin(gradDesc, mx + nx * span, my + ny * span, mx - nx * span, my - ny * span))
  tracePolyN(POLY_TRI, 6)
  vg.fill()
  vg.setFillGradient(nil)
end

local function drawBronzeCollar(cy, hw, hh, pal, gr, isP3)
  POLY_QUAD[1], POLY_QUAD[2] = -hw, cy - hh
  POLY_QUAD[3], POLY_QUAD[4] =  hw, cy - hh
  POLY_QUAD[5], POLY_QUAD[6] =  hw, cy + hh
  POLY_QUAD[7], POLY_QUAD[8] = -hw, cy + hh
  vg.setFillGradient(setLin(gr.throneGoldPlate, -hw, cy, hw, cy))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)

  -- Filete especular superior chanfrado
  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneGoldSpec, 0.88)
  vg.setLineWidth(0.70)
  vg.beginPath()
  vg.moveTo(-hw + 0.7, cy - hh + 0.45)
  vg.lineTo( hw - 0.7, cy - hh + 0.45)
  vg.stroke()
  vg.pop()

  -- Sombra inferior sutil para volume de anel metálico
  POLY_QUAD[1], POLY_QUAD[2] = -hw + 0.4, cy + hh * 0.32
  POLY_QUAD[3], POLY_QUAD[4] =  hw - 0.4, cy + hh * 0.32
  POLY_QUAD[5], POLY_QUAD[6] =  hw - 0.4, cy + hh
  POLY_QUAD[7], POLY_QUAD[8] = -hw + 0.4, cy + hh
  vg.setFillColor(pal.throneGoldAbyss, 0.55)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()

  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(0.95)
  POLY_QUAD[1], POLY_QUAD[2] = -hw, cy - hh
  POLY_QUAD[3], POLY_QUAD[4] =  hw, cy - hh
  POLY_QUAD[5], POLY_QUAD[6] =  hw, cy + hh
  POLY_QUAD[7], POLY_QUAD[8] = -hw, cy + hh
  tracePolyN(POLY_QUAD, 8)
  vg.stroke()

  drawFacetedDiamond(
    0.0, cy, 1.45, hh + 0.45,
    isP3 and pal.throneGoldSpec or pal.throneGoldHi,
    pal.throneGoldDeep,
    pal.throneInk, 0.65
  )
end

-- ============================================================================
-- 3. Desenho das 10 Espécies de Peças (Gothic-Ink / Ouro-Relicário)
-- ============================================================================
local function drawDais(pc, pal, gr, isShadowPass, isP3)
  local hw, topW, hh = pc.hw, pc.topW, pc.hh
  POLY_HEX[1],  POLY_HEX[2]  = -topW, -hh
  POLY_HEX[3],  POLY_HEX[4]  =  topW, -hh
  POLY_HEX[5],  POLY_HEX[6]  =  hw,   -0.5
  POLY_HEX[7],  POLY_HEX[8]  =  hw,    hh
  POLY_HEX[9],  POLY_HEX[10] = -hw,    hh
  POLY_HEX[11], POLY_HEX[12] = -hw,   -0.5

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_HEX, 12)
    vg.fill()
    return
  end

  -- Corpo em ouro-bronze escuro (fim da pedra cinza lisa)
  vg.setFillGradient(setLin(gr.throneGoldRecessed, -hw, -hh, hw, hh))
  tracePolyN(POLY_HEX, 12)
  vg.fill()
  vg.setFillGradient(nil)

  -- Sombra inferior de contato firme no solo
  POLY_QUAD[1], POLY_QUAD[2] = -hw, hh - 1.5
  POLY_QUAD[3], POLY_QUAD[4] =  hw, hh - 1.5
  POLY_QUAD[5], POLY_QUAD[6] =  hw, hh
  POLY_QUAD[7], POLY_QUAD[8] = -hw, hh
  vg.setFillColor(pal.throneInk, 0.45)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()

  -- 2 vigas ósseas horizontais fundidas dentro do degrau
  mats.drawGoldBone(-hw + 4.0, 0.5, -4.0,     0.5, 2.4, 1.8, 1.8, pal, gr, false, 1, 0.65, true)
  mats.drawGoldBone( 4.0,      0.5,  hw - 4.0, 0.5, 2.4, 1.8, 1.8, pal, gr, false, 1, 0.65, true)

  -- Rebordo superior em ouro forjado
  POLY_QUAD[1], POLY_QUAD[2] = -topW, -hh
  POLY_QUAD[3], POLY_QUAD[4] =  topW, -hh
  POLY_QUAD[5], POLY_QUAD[6] =  topW + 1.4, -hh + 1.5
  POLY_QUAD[7], POLY_QUAD[8] = -topW - 1.4, -hh + 1.5
  vg.setFillGradient(setLin(gr.throneGoldPlate, -topW, -hh, topW, -hh))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)

  -- Fileira de crânios e losangos facetados fundidos no degrau
  if pc.tier == 1 then
    for i = 1, #DAIS_LOWER_DIAMOND_X do
      drawFacetedDiamond(DAIS_LOWER_DIAMOND_X[i], 0.4, 2.0, 1.35, pal.throneGoldHi, pal.throneGoldDeep, pal.throneInk, 0.60)
    end
    for i = 1, #DAIS_LOWER_SKULL_X do
      mats.drawGoldSkullMini(DAIS_LOWER_SKULL_X[i], 0.5, 2.9, 2.6, 0.0, pal, gr, false, true, false)
    end
  else
    for i = 1, #DAIS_UPPER_DIAMOND_X do
      drawFacetedDiamond(DAIS_UPPER_DIAMOND_X[i], 0.3, 1.9, 1.30, pal.throneGoldHi, pal.throneGoldDeep, pal.throneInk, 0.60)
    end
    for i = 1, #DAIS_UPPER_SKULL_X do
      mats.drawGoldSkullMini(DAIS_UPPER_SKULL_X[i], 0.4, 2.8, 2.5, 0.0, pal, gr, false, false, false)
    end
  end

  -- Borda chanfrada superior especular e contorno escuro
  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneGoldSpec, 0.90)
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(-topW + 1.0, -hh + 0.55)
  vg.lineTo( topW - 1.0, -hh + 0.55)
  vg.stroke()

  if isP3 then
    vg.setStrokeColor(pal.bloodTear, 0.85)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(-hw * 0.34, -hh + 0.4)
    vg.lineTo(-hw * 0.28, hh - 0.3)
    vg.moveTo(hw * 0.26, -hh + 0.4)
    vg.lineTo(hw * 0.31, hh - 0.3)
    vg.moveTo(-hw * 0.62, -hh + 0.5)
    vg.lineTo(-hw * 0.56, hh - 0.4)
    vg.moveTo(hw * 0.58, -hh + 0.5)
    vg.lineTo(hw * 0.64, hh - 0.4)
    vg.stroke()
    vg.setStrokeColor(pal.throneGoldSpec, 0.86)
    vg.setLineWidth(0.45)
    vg.stroke()
  end

  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.30)
  tracePolyN(POLY_HEX, 12)
  vg.stroke()
  vg.pop()
end

local function drawBackwall(pc, pal, gr, isShadowPass, _isP3)
  local tier = pc.tier
  if tier == 1 then
    local hw, hh = pc.hw, pc.hh
    POLY_QUAD[1], POLY_QUAD[2] = -hw, -hh
    POLY_QUAD[3], POLY_QUAD[4] =  hw, -hh
    POLY_QUAD[5], POLY_QUAD[6] =  hw,  hh
    POLY_QUAD[7], POLY_QUAD[8] = -hw,  hh
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_QUAD, 8)
      vg.fill()
      return
    end

    vg.setFillGradient(setLin(gr.throneGoldRecessed, -hw, 0.0, hw, 0.0))
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setFillGradient(nil)

    -- 2 pares diagonais de ossos cruzados flanqueando o centro + 2 travessas recuadas
    mats.drawGoldBone(-27.0, -12.0, -11.0,  11.0, 3.6, 2.8, 2.8, pal, gr, false, -1, 0.85, true)
    mats.drawGoldBone(-11.0, -12.0, -27.0,  11.0, 3.4, 2.6, 2.6, pal, gr, false,  1, 0.85, true)
    mats.drawGoldBone( 27.0, -12.0,  11.0,  11.0, 3.6, 2.8, 2.8, pal, gr, false,  1, 0.85, true)
    mats.drawGoldBone( 11.0, -12.0,  27.0,  11.0, 3.4, 2.6, 2.6, pal, gr, false, -1, 0.85, true)
    mats.drawGoldBone(-26.0,  -9.0,  26.0,  -9.0, 2.8, 2.2, 2.2, pal, gr, false,  1, 0.60, true)
    mats.drawGoldBone(-26.0,   1.0,  26.0,   1.0, 2.8, 2.2, 2.2, pal, gr, false,  1, 0.60, true)

    -- 6 crânios em baixo-relevo no ossuário inferior
    for i = 1, #BACKWALL_LOWER_SKULLS do
      local sk = BACKWALL_LOWER_SKULLS[i]
      mats.drawGoldSkullMini(sk[1], sk[2], sk[3], sk[4], sk[5], pal, gr, false, true, false)
    end

    -- Nicho de oclusão central atrás do tronco/manto de Thanatos
    POLY_QUAD[1], POLY_QUAD[2] = -16.0, -hh
    POLY_QUAD[3], POLY_QUAD[4] =  16.0, -hh
    POLY_QUAD[5], POLY_QUAD[6] =  16.0,  hh
    POLY_QUAD[7], POLY_QUAD[8] = -16.0,  hh
    vg.setFillColor(pal.throneInk, 0.42)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()

    -- Contorno apenas nas laterais externas (sem barra grossa na emenda superior)
    vg.push()
    vg.setLineCap("round")
    vg.setStrokeColor(pal.throneGoldMid, 0.85)
    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.moveTo(-hw + 1.2, -hh); vg.lineTo(-hw + 1.2, hh)
    vg.moveTo( hw - 1.2, -hh); vg.lineTo( hw - 1.2, hh)
    vg.stroke()
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(-hw, -hh); vg.lineTo(-hw, hh)
    vg.moveTo( hw, -hh); vg.lineTo( hw, hh)
    vg.stroke()
    vg.pop()
  elseif tier == 2 then
    local topW, botW, hh = pc.topW, pc.botW, pc.hh
    POLY_QUAD[1], POLY_QUAD[2] = -topW, -hh
    POLY_QUAD[3], POLY_QUAD[4] =  topW, -hh
    POLY_QUAD[5], POLY_QUAD[6] =  botW,  hh
    POLY_QUAD[7], POLY_QUAD[8] = -botW,  hh
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_QUAD, 8)
      vg.fill()
      return
    end

    vg.setFillGradient(setLin(gr.throneGoldRecessed, -topW, 0.0, topW, 0.0))
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setFillGradient(nil)

    -- Feixes de fêmures cruzados nas laterais (x = ±10..±27)
    mats.drawGoldBone(-27.0, -13.0, -10.5,  12.0, 3.6, 2.8, 2.8, pal, gr, false, -1, 0.85, true)
    mats.drawGoldBone(-10.5, -13.0, -27.0,  12.0, 3.4, 2.6, 2.6, pal, gr, false,  1, 0.85, true)
    mats.drawGoldBone( 27.0, -13.0,  10.5,  12.0, 3.6, 2.8, 2.8, pal, gr, false,  1, 0.85, true)
    mats.drawGoldBone( 10.5, -13.0,  27.0,  12.0, 3.4, 2.6, 2.6, pal, gr, false, -1, 0.85, true)
    mats.drawGoldBone(-28.0,  -4.0,  28.0,  -4.0, 2.6, 2.0, 2.0, pal, gr, false,  1, 0.55, true)
    mats.drawGoldBone(-28.0,   6.0,  28.0,   6.0, 2.6, 2.0, 2.0, pal, gr, false,  1, 0.55, true)

    -- 6 crânios flanqueando o capuz e visíveis entre rib_1..rib_3
    for i = 1, #BACKWALL_MID_SKULLS do
      local sk = BACKWALL_MID_SKULLS[i]
      mats.drawGoldSkullMini(sk[1], sk[2], sk[3], sk[4], sk[5], pal, gr, false, true, false)
    end

    -- Sombra central atrás do capuz de Thanatos
    POLY_QUAD[1], POLY_QUAD[2] = -15.0, -hh
    POLY_QUAD[3], POLY_QUAD[4] =  15.0, -hh
    POLY_QUAD[5], POLY_QUAD[6] =  15.0,  hh
    POLY_QUAD[7], POLY_QUAD[8] = -15.0,  hh
    vg.setFillColor(pal.throneInk, 0.44)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()

    -- Bordas laterais externas chanfradas
    vg.push()
    vg.setLineCap("round")
    vg.setStrokeColor(pal.throneGoldHi, 0.55)
    vg.setLineWidth(0.65)
    vg.beginPath()
    vg.moveTo(-topW + 1.8, -hh); vg.lineTo(-botW + 1.8, hh)
    vg.stroke()

    vg.setStrokeColor(pal.throneGoldMid, 0.85)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(-topW + 1.1, -hh); vg.lineTo(-botW + 1.1, hh)
    vg.moveTo( topW - 1.1, -hh); vg.lineTo( botW - 1.1, hh)
    vg.stroke()

    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(-topW, -hh); vg.lineTo(-botW, hh)
    vg.moveTo( topW, -hh); vg.lineTo( botW, hh)
    vg.stroke()
    vg.pop()
  else
    -- Tier 3: arco ogival gótico heptagonal estritamente convexo (14 floats em POLY_OCT)
    POLY_OCT[1],  POLY_OCT[2]  = -31.5,  17.0
    POLY_OCT[3],  POLY_OCT[4]  = -30.5,  -3.0
    POLY_OCT[5],  POLY_OCT[6]  = -22.0, -14.5
    POLY_OCT[7],  POLY_OCT[8]  =   0.0, -23.0
    POLY_OCT[9],  POLY_OCT[10] =  22.0, -14.5
    POLY_OCT[11], POLY_OCT[12] =  30.5,  -3.0
    POLY_OCT[13], POLY_OCT[14] =  31.5,  17.0
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_OCT, 14)
      vg.fill()
      return
    end

    vg.setFillGradient(setLin(gr.throneGoldRecessed, -31.5, -20.0, 31.5, 14.0))
    tracePolyN(POLY_OCT, 14)
    vg.fill()
    vg.setFillGradient(nil)

    -- 4 ossos longos radiando em leque para o ápice
    mats.drawGoldBone(-26.0, 13.0, -5.0, -16.5, 3.6, 2.8, 2.6, pal, gr, false, -1, 0.85, true)
    mats.drawGoldBone( 26.0, 13.0,  5.0, -16.5, 3.6, 2.8, 2.6, pal, gr, false,  1, 0.85, true)
    mats.drawGoldBone(-17.0, 14.0,  0.0, -17.0, 3.2, 2.4, 2.4, pal, gr, false, -1, 0.75, true)
    mats.drawGoldBone( 17.0, 14.0,  0.0, -17.0, 3.2, 2.4, 2.4, pal, gr, false,  1, 0.75, true)

    -- 5 crânios acompanhando o arco ogival superior
    for i = 1, #BACKWALL_UPPER_SKULLS do
      local sk = BACKWALL_UPPER_SKULLS[i]
      mats.drawGoldSkullMini(sk[1], sk[2], sk[3], sk[4], sk[5], pal, gr, false, true, false)
    end

    -- Sombra sutil central vertical atrás da coluna
    POLY_QUAD[1], POLY_QUAD[2] = -9.5, -14.0
    POLY_QUAD[3], POLY_QUAD[4] =  9.5, -14.0
    POLY_QUAD[5], POLY_QUAD[6] = 11.5,  17.0
    POLY_QUAD[7], POLY_QUAD[8] = -11.5, 17.0
    vg.setFillColor(pal.throneInk, 0.34)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()

    -- Moldura gótica do arco superior (sem linha grossa na base)
    vg.push()
    vg.setLineJoin("round")
    vg.setLineCap("round")

    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(1.6)
    vg.beginPath()
    vg.moveTo(-31.5,  17.0)
    vg.lineTo(-30.5,  -3.0)
    vg.lineTo(-22.0, -14.5)
    vg.lineTo(  0.0, -23.0)
    vg.lineTo( 22.0, -14.5)
    vg.lineTo( 30.5,  -3.0)
    vg.lineTo( 31.5,  17.0)
    vg.stroke()

    vg.setStrokeColor(pal.throneGoldMid, 0.92)
    vg.setLineWidth(1.3)
    vg.beginPath()
    vg.moveTo(-30.0,  16.0)
    vg.lineTo(-29.0,  -2.4)
    vg.lineTo(-20.8, -13.3)
    vg.lineTo(  0.0, -21.4)
    vg.lineTo( 20.8, -13.3)
    vg.lineTo( 29.0,  -2.4)
    vg.lineTo( 30.0,  16.0)
    vg.stroke()

    vg.setStrokeColor(pal.throneGoldSpec, 0.85)
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.moveTo(-28.4,  -2.0)
    vg.lineTo(-20.4, -12.8)
    vg.lineTo( -0.6, -20.6)
    vg.stroke()
    vg.pop()
  end
end

local function drawUnderseatCore(pc, pal, gr, isShadowPass, _isP3)
  local hw, hh = pc.hw, pc.hh
  POLY_QUAD[1], POLY_QUAD[2] = -hw, -hh
  POLY_QUAD[3], POLY_QUAD[4] =  hw, -hh
  POLY_QUAD[5], POLY_QUAD[6] =  hw,  hh
  POLY_QUAD[7], POLY_QUAD[8] = -hw,  hh
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    return
  end

  vg.setFillGradient(setLin(gr.throneGoldRecessed, -hw, 0.0, hw, 0.0))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)

  -- 2 grandes fêmures cruzados em X ao fundo do nicho
  mats.drawGoldBone(-23.0, -15.0,  23.0, 15.0, 4.4, 3.4, 3.4, pal, gr, false,  1, 0.90, true)
  mats.drawGoldBone( 23.0, -15.0, -23.0, 15.0, 4.4, 3.4, 3.4, pal, gr, false, -1, 0.90, true)

  -- Travessa divisória horizontal gravada em y = 0.2
  POLY_QUAD[1], POLY_QUAD[2] = -27.5, -0.9
  POLY_QUAD[3], POLY_QUAD[4] =  27.5, -0.9
  POLY_QUAD[5], POLY_QUAD[6] =  27.5,  1.3
  POLY_QUAD[7], POLY_QUAD[8] = -27.5,  1.3
  vg.setFillGradient(setLin(gr.throneGoldPlate, -27.5, 0.2, 27.5, 0.2))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(0.95)
  vg.stroke()
  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneGoldHi, 0.65)
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.moveTo(-26.5, -0.5); vg.lineTo(26.5, -0.5)
  vg.stroke()
  vg.pop()

  -- 9 crânios empilhados em 2 fileiras fechando 100% do nicho
  for i = 1, #UNDERSEAT_SKULLS do
    local sk = UNDERSEAT_SKULLS[i]
    mats.drawGoldSkullMini(sk[1], sk[2], sk[3], sk[4], sk[5], pal, gr, false, true, false)
  end

  -- Sombra projetada pelo balanço do assento no topo
  POLY_QUAD[1], POLY_QUAD[2] = -hw, -hh
  POLY_QUAD[3], POLY_QUAD[4] =  hw, -hh
  POLY_QUAD[5], POLY_QUAD[6] =  hw, -hh + 6.5
  POLY_QUAD[7], POLY_QUAD[8] = -hw, -hh + 6.5
  vg.setFillColor(pal.throneInk, 0.62)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()

  -- Véu de oclusão central atrás das pernas de Thanatos
  POLY_QUAD[1], POLY_QUAD[2] = -15.0, -hh + 2.0
  POLY_QUAD[3], POLY_QUAD[4] =  15.0, -hh + 2.0
  POLY_QUAD[5], POLY_QUAD[6] =  15.0,  hh - 3.0
  POLY_QUAD[7], POLY_QUAD[8] = -15.0,  hh - 3.0
  vg.setFillColor(pal.throneInk, 0.34)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()

  -- Moldura inferior chanfrada assentando sem folga no dais_upper
  POLY_QUAD[1], POLY_QUAD[2] = -hw, hh - 3.0
  POLY_QUAD[3], POLY_QUAD[4] =  hw, hh - 3.0
  POLY_QUAD[5], POLY_QUAD[6] =  hw, hh
  POLY_QUAD[7], POLY_QUAD[8] = -hw, hh
  vg.setFillGradient(setLin(gr.throneGoldPlate, -hw, hh - 1.5, hw, hh - 1.5))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.0)
  vg.stroke()

  -- Contorno externo
  POLY_QUAD[1], POLY_QUAD[2] = -hw, -hh
  POLY_QUAD[3], POLY_QUAD[4] =  hw, -hh
  POLY_QUAD[5], POLY_QUAD[6] =  hw,  hh
  POLY_QUAD[7], POLY_QUAD[8] = -hw,  hh
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.30)
  tracePolyN(POLY_QUAD, 8)
  vg.stroke()
end

local function drawUnderseatArch(pc, pal, gr, isShadowPass, _isP3)
  local s = pc.side
  vg.push()
  if s < 0 then vg.scale(-1.0, 1.0) end

  if isShadowPass then
    vg.setFillColor(pal.ink)
    -- Mísula superior convexa
    POLY_QUAD[1], POLY_QUAD[2] = -7.5, -19.5
    POLY_QUAD[3], POLY_QUAD[4] = 10.5, -19.5
    POLY_QUAD[5], POLY_QUAD[6] = 10.5, -12.5
    POLY_QUAD[7], POLY_QUAD[8] = -3.5, -12.5
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    -- Braço diagonal convexo
    POLY_QUAD[1], POLY_QUAD[2] =  1.0, -13.0
    POLY_QUAD[3], POLY_QUAD[4] = 10.5, -13.0
    POLY_QUAD[5], POLY_QUAD[6] = 10.5,  -2.5
    POLY_QUAD[7], POLY_QUAD[8] =  5.5,  -7.0
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    mats.drawGoldBone(8.5, -17.5, 9.0, 18.0, 4.4, 3.6, 3.8, pal, gr, true, 1, 1.0, false)
    vg.pop()
    return
  end

  -- Mísula superior chanfrada (estritamente convexa)
  POLY_QUAD[1], POLY_QUAD[2] = -7.5, -19.5
  POLY_QUAD[3], POLY_QUAD[4] = 10.5, -19.5
  POLY_QUAD[5], POLY_QUAD[6] = 10.5, -12.5
  POLY_QUAD[7], POLY_QUAD[8] = -3.5, -12.5
  vg.setFillGradient(setLin(gr.throneGoldPlate, -7.5, -19.5, 10.5, -12.5))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.05)
  vg.stroke()

  -- Braço diagonal da abóbada (estritamente convexo)
  POLY_QUAD[1], POLY_QUAD[2] =  1.0, -13.0
  POLY_QUAD[3], POLY_QUAD[4] = 10.5, -13.0
  POLY_QUAD[5], POLY_QUAD[6] = 10.5,  -2.5
  POLY_QUAD[7], POLY_QUAD[8] =  5.5,  -7.0
  vg.setFillGradient(setLin(gr.throneGoldPlate, 1.0, -13.0, 10.5, -2.5))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.05)
  vg.stroke()

  -- Osso-coluna vertical externo em ouro forjado
  mats.drawGoldBone(8.5, -17.5, 9.0, 18.0, 4.4, 3.6, 3.8, pal, gr, false, 1, 1.0, false)

  -- Aresta especular chanfrada na curva interna do arco
  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")
  vg.setStrokeColor(pal.throneGoldSpec, 0.86)
  vg.setLineWidth(0.75)
  vg.beginPath()
  vg.moveTo(-2.8, -13.2)
  vg.lineTo( 1.2, -13.0)
  vg.lineTo( 5.4,  -7.6)
  vg.stroke()
  vg.pop()

  vg.pop()
end

local function drawSidePanel(pc, pal, gr, isShadowPass, _isP3)
  local s = pc.side
  local hw, hh = pc.hw, pc.hh
  POLY_QUAD[1], POLY_QUAD[2] = -hw, -hh
  POLY_QUAD[3], POLY_QUAD[4] =  hw, -hh
  POLY_QUAD[5], POLY_QUAD[6] =  hw,  hh
  POLY_QUAD[7], POLY_QUAD[8] = -hw,  hh
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    return
  end

  vg.setFillGradient(setLin(gr.throneGoldRecessed, -hw, 0.0, hw, 0.0))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)

  -- Ossos cruzados verticais/diagonais recuados
  mats.drawGoldBone(-2.8, -23.0,  2.8,  -3.5, 2.8, 2.1, 2.1, pal, gr, false, s, 0.75, true)
  mats.drawGoldBone( 2.8, -23.0, -2.8,  -3.5, 2.6, 2.0, 2.0, pal, gr, false, -s, 0.75, true)
  mats.drawGoldBone(-2.8,   1.5,  2.8,  18.5, 2.8, 2.1, 2.1, pal, gr, false, s, 0.75, true)
  mats.drawGoldBone( 2.8,   1.5, -2.8,  18.5, 2.6, 2.0, 2.0, pal, gr, false, -s, 0.75, true)

  -- 2 crânios laterais em relevo
  for i = 1, #SIDE_PANEL_SKULLS_Y do
    mats.drawGoldSkullMini(0.0, SIDE_PANEL_SKULLS_Y[i], 3.4, 3.8, s * 0.08, pal, gr, false, true, false)
  end

  -- 2 cintas horizontais de ouro chanfrado
  for i = 1, 2 do
    local cy = (i == 1) and -2.0 or 20.0
    POLY_QUAD[1], POLY_QUAD[2] = -hw, cy - 1.5
    POLY_QUAD[3], POLY_QUAD[4] =  hw, cy - 1.5
    POLY_QUAD[5], POLY_QUAD[6] =  hw, cy + 1.5
    POLY_QUAD[7], POLY_QUAD[8] = -hw, cy + 1.5
    vg.setFillGradient(setLin(gr.throneGoldPlate, -hw, cy, hw, cy))
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setFillGradient(nil)
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(0.85)
    vg.stroke()
  end

  -- Contorno externo
  POLY_QUAD[1], POLY_QUAD[2] = -hw, -hh
  POLY_QUAD[3], POLY_QUAD[4] =  hw, -hh
  POLY_QUAD[5], POLY_QUAD[6] =  hw,  hh
  POLY_QUAD[7], POLY_QUAD[8] = -hw,  hh
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.15)
  tracePolyN(POLY_QUAD, 8)
  vg.stroke()
end

local function drawSeat(pc, pal, gr, isShadowPass, isP3)
  local hw, hh = pc.hw, pc.hh
  if isShadowPass then
    vg.setFillColor(pal.ink)
    POLY_HEX[1],  POLY_HEX[2]  = -hw + 2.5, -hh
    POLY_HEX[3],  POLY_HEX[4]  =  hw - 2.5, -hh
    POLY_HEX[5],  POLY_HEX[6]  =  hw,       -1.5
    POLY_HEX[7],  POLY_HEX[8]  =  hw - 2.0,  hh
    POLY_HEX[9],  POLY_HEX[10] = -hw + 2.0,  hh
    POLY_HEX[11], POLY_HEX[12] = -hw,       -1.5
    tracePolyN(POLY_HEX, 12)
    vg.fill()
    return
  end

  -- Avental inferior em ouro-bronze profundo (projeção de sombra sobre o sub-assento)
  POLY_QUAD[1], POLY_QUAD[2] = -hw + 1.8,  1.2
  POLY_QUAD[3], POLY_QUAD[4] =  hw - 1.8,  1.2
  POLY_QUAD[5], POLY_QUAD[6] =  hw - 3.0,  hh
  POLY_QUAD[7], POLY_QUAD[8] = -hw + 3.0,  hh
  vg.setFillGradient(setLin(gr.throneGoldRecessed, -hw, 3.6, hw, 3.6))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setFillColor(pal.throneGoldAbyss, 0.50)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.10)
  vg.stroke()

  -- Tampo chanfrado superior em ouro-bronze escuro rico (zero pedra cinza)
  POLY_HEX[1],  POLY_HEX[2]  = -hw + 2.4, -hh
  POLY_HEX[3],  POLY_HEX[4]  =  hw - 2.4, -hh
  POLY_HEX[5],  POLY_HEX[6]  =  hw,       -2.2
  POLY_HEX[7],  POLY_HEX[8]  =  hw - 1.2,  2.4
  POLY_HEX[9],  POLY_HEX[10] = -hw + 1.2,  2.4
  POLY_HEX[11], POLY_HEX[12] = -hw,       -2.2
  vg.setFillGradient(setLin(gr.throneGoldRecessed, -hw, -hh, hw, 2.2))
  tracePolyN(POLY_HEX, 12)
  vg.fill()
  vg.setFillGradient(nil)

  -- Travessa frontal forjada em ouro metálico (NMM 7-stops)
  POLY_QUAD[1], POLY_QUAD[2] = -hw + 0.8, -1.9
  POLY_QUAD[3], POLY_QUAD[4] =  hw - 0.8, -1.9
  POLY_QUAD[5], POLY_QUAD[6] =  hw - 1.4,  2.2
  POLY_QUAD[7], POLY_QUAD[8] = -hw + 1.4,  2.2
  vg.setFillGradient(setLin(gr.throneGoldPlate, -hw, 0.0, hw, 0.0))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)

  -- Sombreamento sutil no lado direito do friso
  POLY_QUAD[1], POLY_QUAD[2] = 7.0, -1.9
  POLY_QUAD[3], POLY_QUAD[4] = hw - 0.8, -1.9
  POLY_QUAD[5], POLY_QUAD[6] = hw - 1.4,  2.2
  POLY_QUAD[7], POLY_QUAD[8] = 7.0,  2.2
  vg.setFillColor(pal.throneGoldAbyss, 0.34)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()

  -- 2 losangos facetados alternando com os 3 mini crânios esculpidos
  for i = 1, #SEAT_DIAMOND_X do
    drawFacetedDiamond(SEAT_DIAMOND_X[i], 0.15, 2.1, 1.65, pal.throneGoldHi, pal.throneGoldDeep, pal.throneInk, 0.65)
  end
  for i = 1, #SEAT_SKULL_X do
    mats.drawGoldSkullMini(SEAT_SKULL_X[i], 0.1, 2.5, 2.4, 0.0, pal, gr, false, false, isP3)
  end

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")
  -- Realce superior metálico especular
  vg.setStrokeColor(pal.throneGoldSpec, 0.90)
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(-hw + 2.8, -hh + 0.55)
  vg.lineTo( hw - 2.8, -hh + 0.55)
  vg.stroke()

  if isP3 then
    vg.setStrokeColor(pal.bloodTear, 0.76)
    vg.setLineWidth(0.70)
    vg.beginPath()
    vg.moveTo(-2.4, -hh + 0.6)
    vg.lineTo(0.0, 0.15)
    vg.lineTo(2.8, hh - 0.5)
    vg.stroke()
    vg.setStrokeColor(pal.throneGoldSpec, 0.68)
    vg.setLineWidth(0.35)
    vg.stroke()
  end

  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.25)
  tracePolyN(POLY_HEX, 12)
  vg.stroke()
  vg.pop()
end

local function drawPillar(pc, pal, gr, isShadowPass, isP3)
  local hl = pc.halfLen
  if isShadowPass then
    mats.drawGoldBone(-2.8, -hl + 2.5, -2.8, hl - 2.0, 3.6, 3.0, 3.2, pal, gr, true, pc.side, 1.0, true)
    mats.drawGoldBone( 2.8, -hl + 2.5,  2.8, hl - 2.0, 3.6, 3.0, 3.2, pal, gr, true, pc.side, 1.0, true)
    mats.drawGoldBone( 0.0, -hl,        0.0, hl,       6.4, 5.6, 5.8, pal, gr, true, pc.side, 1.15, false)
    vg.setFillColor(pal.ink)
    POLY_TRI[1], POLY_TRI[2] = -4.4, -hl - 1.5
    POLY_TRI[3], POLY_TRI[4] =  0.0, -hl - 15.0
    POLY_TRI[5], POLY_TRI[6] =  4.4, -hl - 1.5
    tracePolyN(POLY_TRI, 6)
    vg.fill()
    return
  end

  -- Feixe triplo: 2 fêmures laterais recuados + 1 coluna central em ouro polido
  mats.drawGoldBone(-2.8, -hl + 2.5, -2.8, hl - 2.0, 3.6, 3.0, 3.2, pal, gr, false, pc.side, 1.0, true)
  mats.drawGoldBone( 2.8, -hl + 2.5,  2.8, hl - 2.0, 3.6, 3.0, 3.2, pal, gr, false, pc.side, 1.0, true)
  mats.drawGoldBone( 0.0, -hl,        0.0, hl,       6.4, 5.6, 5.8, pal, gr, false, pc.side, 1.15, false)

  -- 4 colares metálicos largos cingindo o feixe triplo
  for i = 1, #BACK_COLLAR_Y do
    drawBronzeCollar(BACK_COLLAR_Y[i], 5.6, 2.0, pal, gr, isP3)
  end

  -- Pináculo em lança gótica de ouro forjado no topo do pilar
  POLY_TRI[1], POLY_TRI[2] = -4.4, -hl - 1.5
  POLY_TRI[3], POLY_TRI[4] =  0.0, -hl - 15.0
  POLY_TRI[5], POLY_TRI[6] =  4.4, -hl - 1.5
  vg.setFillGradient(setLin(gr.throneGoldPlate, -4.4, -hl - 8.0, 4.4, -hl - 8.0))
  tracePolyN(POLY_TRI, 6)
  vg.fill()
  vg.setFillGradient(nil)

  POLY_TRI[1], POLY_TRI[2] = 0.0, -hl - 15.0
  POLY_TRI[3], POLY_TRI[4] = 4.4, -hl - 1.5
  POLY_TRI[5], POLY_TRI[6] = 0.0, -hl - 1.5
  vg.setFillColor(pal.throneGoldAbyss, 0.62)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneGoldSpec, 0.92)
  vg.setLineWidth(0.75)
  vg.beginPath()
  vg.moveTo(-3.3, -hl - 2.6)
  vg.lineTo(-0.2, -hl - 13.8)
  vg.stroke()
  vg.pop()

  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.10)
  POLY_TRI[1], POLY_TRI[2] = -4.4, -hl - 1.5
  POLY_TRI[3], POLY_TRI[4] =  0.0, -hl - 15.0
  POLY_TRI[5], POLY_TRI[6] =  4.4, -hl - 1.5
  tracePolyN(POLY_TRI, 6)
  vg.stroke()

  drawBronzeCollar(-hl - 0.8, 5.8, 1.85, pal, gr, isP3)

  -- Crânio-relíquia montado no capitel do pilar
  mats.drawGoldSkullMini(0.0, -hl - 2.8, 3.6, 3.8, 0.0, pal, gr, false, false, isP3)
end

local function drawRib(pc, pal, gr, isShadowPass, isP3)
  local nodes = pc.nodes
  local baseHalf = pc.thick * 0.5
  local inkPad = 0.88

  if isShadowPass then
    vg.setFillColor(pal.ink)
    for k = 1, 3 do
      local a, b = nodes[k], nodes[k + 1]
      fillQuadBand(a.x, a.y, baseHalf * a.w, b.x, b.y, baseHalf * b.w, 0.0, false)
    end
    local n4, n5 = nodes[4], nodes[5]
    fillTipTri(n4.x, n4.y, baseHalf * n4.w, n5.x, n5.y, 0.0)
    return
  end

  local n1, n2 = nodes[1], nodes[2]
  local n4, n5 = nodes[4], nodes[5]

  -- Passe 0: sombra 3D de projeção sobre a parede-ossuário traseira
  vg.setFillColor(pal.throneInk, 0.45)
  for k = 1, 3 do
    local a, b = nodes[k], nodes[k + 1]
    fillQuadBand(a.x, a.y + 2.2, baseHalf * a.w, b.x, b.y + 2.2, baseHalf * b.w, 0.30, false)
  end
  fillTipTri(n4.x, n4.y + 2.2, baseHalf * n4.w, n5.x, n5.y + 2.2, 0.25)

  -- Passe 1: silhueta externa contínua em pal.throneInk
  vg.setFillColor(pal.throneInk)
  for k = 1, 3 do
    local a, b = nodes[k], nodes[k + 1]
    fillQuadBand(a.x, a.y, baseHalf * a.w, b.x, b.y, baseHalf * b.w, inkPad, false)
  end
  fillTipTri(n4.x, n4.y, baseHalf * n4.w, n5.x, n5.y, inkPad)
  for k = 1, 4 do
    local nd = nodes[k]
    vg.fillCircle(nd.x, nd.y, baseHalf * nd.w + inkPad, 8)
  end

  -- Passe 2: preenchimento metálico cilíndrico 8-stops em cada segmento e junta
  for k = 1, 3 do
    local a, b = nodes[k], nodes[k + 1]
    fillQuadBandGrad(a.x, a.y, baseHalf * a.w, b.x, b.y, baseHalf * b.w, gr.throneGoldCyl)
  end
  fillTipTriGrad(n4.x, n4.y, baseHalf * n4.w, n5.x, n5.y, gr.throneGoldCyl)
  for k = 1, 4 do
    local nd = nodes[k]
    local r = baseHalf * nd.w
    local span = max(0.5, r)
    vg.setFillGradient(setLin(gr.throneGoldCyl, nd.x, nd.y - span, nd.x, nd.y + span))
    vg.fillCircle(nd.x, nd.y, r, 8)
  end
  vg.setFillGradient(nil)

  -- Sombra medial profunda próxima à coluna vertebral
  vg.setFillColor(pal.throneGoldAbyss, 0.62)
  fillQuadBand(n1.x, n1.y, baseHalf * n1.w, n2.x, n2.y, baseHalf * n2.w, 0.0, true)

  -- Anel metálico sutil na raiz da costela
  drawFacetedDiamond(n1.x, n1.y, 1.6, 1.9, pal.throneGoldHi, pal.throneGoldDeep, pal.throneInk, 0.55)

  -- Cristas especulares duplas + catch-light na ponta em ouro polido
  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")
  vg.setStrokeColor(pal.throneGoldSpec, isP3 and 0.96 or 0.92)
  vg.setLineWidth(0.95)
  vg.beginPath()
  vg.moveTo(nodes[1].x, nodes[1].y - baseHalf * 0.44)
  vg.lineTo(nodes[2].x, nodes[2].y - baseHalf * 0.50)
  vg.lineTo(nodes[3].x, nodes[3].y - baseHalf * 0.46)
  vg.stroke()

  vg.setStrokeColor(pal.throneGoldSpec, 0.90)
  vg.setLineWidth(0.72)
  vg.beginPath()
  vg.moveTo(lerp(n4.x, n5.x, 0.12), lerp(n4.y, n5.y, 0.12) - baseHalf * 0.22)
  vg.lineTo(lerp(n4.x, n5.x, 0.72), lerp(n4.y, n5.y, 0.72) - baseHalf * 0.08)
  vg.stroke()

  -- Fio sutil de luz rebatida cobre na face inferior
  vg.setStrokeColor(pal.throneGoldBounce, 0.62)
  vg.setLineWidth(0.58)
  vg.beginPath()
  vg.moveTo(nodes[2].x, nodes[2].y + baseHalf * 0.68)
  vg.lineTo(nodes[3].x, nodes[3].y + baseHalf * 0.62)
  vg.stroke()
  vg.pop()
end

local function drawVertebra(pc, pal, gr, isShadowPass, isP3)
  local hw = pc.w * 0.5
  local hh = pc.h * 0.5
  local wingW = hw + 7.2

  if isShadowPass then
    vg.setFillColor(pal.ink)
    POLY_QUAD[1], POLY_QUAD[2] = -wingW, -hh * 0.50
    POLY_QUAD[3], POLY_QUAD[4] =  wingW, -hh * 0.50
    POLY_QUAD[5], POLY_QUAD[6] =  wingW - 1.2, hh * 0.46
    POLY_QUAD[7], POLY_QUAD[8] = -wingW + 1.2, hh * 0.46
    tracePolyN(POLY_QUAD, 8)
    vg.fill()

    POLY_HEX[1],  POLY_HEX[2]  = -hw * 0.78, -hh
    POLY_HEX[3],  POLY_HEX[4]  =  hw * 0.78, -hh
    POLY_HEX[5],  POLY_HEX[6]  =  hw,        -hh * 0.22
    POLY_HEX[7],  POLY_HEX[8]  =  hw * 0.80,  hh
    POLY_HEX[9],  POLY_HEX[10] = -hw * 0.80,  hh
    POLY_HEX[11], POLY_HEX[12] = -hw,        -hh * 0.22
    tracePolyN(POLY_HEX, 12)
    vg.fill()
    return
  end

  -- Processos transversos laterais encorpados em chapa metálica
  for i = 1, 2 do
    local s = SIDES[i]
    POLY_QUAD[1], POLY_QUAD[2] = s * (hw * 0.62), -hh * 0.60
    POLY_QUAD[3], POLY_QUAD[4] = s * wingW,       -hh * 0.36
    POLY_QUAD[5], POLY_QUAD[6] = s * (wingW - 1.4), hh * 0.48
    POLY_QUAD[7], POLY_QUAD[8] = s * (hw * 0.62),  hh * 0.38
    vg.setFillGradient(setLin(gr.throneGoldPlate, s * (hw * 0.62), 0.0, s * wingW, 0.0))
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setFillGradient(nil)
    vg.setFillColor(pal.throneGoldAbyss, 0.28)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(1.0)
    vg.stroke()

    drawFacetedDiamond(s * (hw + 3.2), 0.0, 1.45, 1.85, pal.throneGoldHi, pal.throneGoldDeep, pal.throneInk, 0.55)
  end

  -- Corpo vertebral hexagonal largo e chanfrado sem frestas
  POLY_HEX[1],  POLY_HEX[2]  = -hw * 0.78, -hh
  POLY_HEX[3],  POLY_HEX[4]  =  hw * 0.78, -hh
  POLY_HEX[5],  POLY_HEX[6]  =  hw,        -hh * 0.20
  POLY_HEX[7],  POLY_HEX[8]  =  hw * 0.80,  hh
  POLY_HEX[9],  POLY_HEX[10] = -hw * 0.80,  hh
  POLY_HEX[11], POLY_HEX[12] = -hw,        -hh * 0.20
  vg.setFillGradient(setLin(gr.throneGoldPlate, -hw, 0.0, hw, 0.0))
  tracePolyN(POLY_HEX, 12)
  vg.fill()
  vg.setFillGradient(nil)

  -- Véu bronze-abismo reduzido preservando o brilho metálico
  vg.setFillColor(pal.throneGoldAbyss, 0.22)
  tracePolyN(POLY_HEX, 12)
  vg.fill()

  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.15)
  tracePolyN(POLY_HEX, 12)
  vg.stroke()

  -- Aresta superior iluminada
  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneGoldHi, 0.70)
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(-hw * 0.72, -hh + 0.6)
  vg.lineTo( hw * 0.72, -hh + 0.6)
  vg.stroke()
  vg.pop()

  -- Crista espinhosa central em losango alongado com glint especular
  drawFacetedDiamond(0.0, -0.3, 2.5, hh * 0.70, pal.throneGoldSpec, pal.throneGoldDeep, pal.throneInk, 0.75)

  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneGoldSpec, 0.88)
  vg.setLineWidth(0.50)
  vg.beginPath()
  vg.moveTo(-0.3, -hh * 0.56)
  vg.lineTo(-0.3,  hh * 0.42)
  vg.stroke()

  -- Fissura arterial-dourada discreta na P3
  if isP3 then
    vg.setStrokeColor(pal.bloodTear, 0.70)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(0.0, -hh + 1.4)
    vg.lineTo(0.0,  hh - 1.4)
    vg.stroke()
    vg.setStrokeColor(pal.throneGoldSpec, 0.76)
    vg.setLineWidth(0.40)
    vg.stroke()
  end

  -- Sulco intervertebral escuro na base
  vg.setStrokeColor(pal.throneInk, 0.85)
  vg.setLineWidth(1.15)
  vg.beginPath()
  vg.moveTo(-hw * 0.74, hh + 0.3)
  vg.lineTo( hw * 0.74, hh + 0.3)
  vg.stroke()
  vg.pop()
end

local function drawCrownFlank(pc, pal, gr, isShadowPass, isP3)
  local s = pc.side
  vg.push()
  if s < 0 then vg.scale(-1.0, 1.0) end

  if isShadowPass then
    vg.setFillColor(pal.ink)
    POLY_QUAD[1], POLY_QUAD[2] = -7.5, -2.0
    POLY_QUAD[3], POLY_QUAD[4] =  5.5, -2.0
    POLY_QUAD[5], POLY_QUAD[6] =  5.5,  8.5
    POLY_QUAD[7], POLY_QUAD[8] = -7.5,  8.5
    tracePolyN(POLY_QUAD, 8)
    vg.fill()

    POLY_QUAD[1], POLY_QUAD[2] =  3.5,  -3.5
    POLY_QUAD[3], POLY_QUAD[4] = 11.5, -10.5
    POLY_QUAD[5], POLY_QUAD[6] =  9.5,  -3.0
    POLY_QUAD[7], POLY_QUAD[8] =  4.5,   1.0
    tracePolyN(POLY_QUAD, 8)
    vg.fill()

    POLY_TRI[1], POLY_TRI[2] = 11.5, -10.5
    POLY_TRI[3], POLY_TRI[4] = 14.5, -18.5
    POLY_TRI[5], POLY_TRI[6] =  8.8,  -6.0
    tracePolyN(POLY_TRI, 6)
    vg.fill()

    mats.drawGoldSkullMini(0.0, 0.0, 5.6, 6.0, 0.22, pal, gr, true, false, isP3)
    vg.pop()
    return
  end

  -- Base/colar de ancoragem fechando o espaço com a coluna
  POLY_QUAD[1], POLY_QUAD[2] = -7.5, -2.0
  POLY_QUAD[3], POLY_QUAD[4] =  5.5, -2.0
  POLY_QUAD[5], POLY_QUAD[6] =  5.5,  8.5
  POLY_QUAD[7], POLY_QUAD[8] = -7.5,  8.5
  vg.setFillGradient(setLin(gr.throneGoldRecessed, -7.5, 3.2, 5.5, 3.2))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.05)
  vg.stroke()

  -- Chifre/esporão lateral curvado (2 segmentos convexos)
  POLY_QUAD[1], POLY_QUAD[2] =  3.5,  -3.5
  POLY_QUAD[3], POLY_QUAD[4] = 11.5, -10.5
  POLY_QUAD[5], POLY_QUAD[6] =  9.5,  -3.0
  POLY_QUAD[7], POLY_QUAD[8] =  4.5,   1.0
  vg.setFillGradient(setLin(gr.throneGoldPlate, 3.5, -10.5, 11.5, 1.0))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.05)
  vg.stroke()

  POLY_TRI[1], POLY_TRI[2] = 11.5, -10.5
  POLY_TRI[3], POLY_TRI[4] = 14.5, -18.5
  POLY_TRI[5], POLY_TRI[6] =  8.8,  -6.0
  vg.setFillGradient(setLin(gr.throneGoldPlate, 8.8, -18.5, 14.5, -6.0))
  tracePolyN(POLY_TRI, 6)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.00)
  vg.stroke()

  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneGoldSpec, 0.90)
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(4.2, -3.5)
  vg.lineTo(11.1, -9.8)
  vg.lineTo(14.0, -17.4)
  vg.stroke()
  vg.pop()

  -- Crânio guardião em 3/4
  mats.drawGoldSkullMini(0.0, 0.0, 5.6, 6.0, 0.22, pal, gr, false, false, isP3)
  vg.pop()
end

local function drawCrownSkull(pal, gr, isShadowPass, isP3)
  if isShadowPass then
    vg.setFillColor(pal.ink)
    for i = 1, 2 do
      local s = SIDES[i]
      vg.push()
      if s < 0 then vg.scale(-1.0, 1.0) end
      POLY_QUAD[1], POLY_QUAD[2] =  6.0,  -4.5
      POLY_QUAD[3], POLY_QUAD[4] = 14.5, -10.0
      POLY_QUAD[5], POLY_QUAD[6] = 13.2,  -3.8
      POLY_QUAD[7], POLY_QUAD[8] =  7.2,   0.8
      tracePolyN(POLY_QUAD, 8)
      vg.fill()
      POLY_QUAD[1], POLY_QUAD[2] = 14.5, -10.0
      POLY_QUAD[3], POLY_QUAD[4] = 20.5, -16.8
      POLY_QUAD[5], POLY_QUAD[6] = 18.2, -11.2
      POLY_QUAD[7], POLY_QUAD[8] = 12.8,  -5.2
      tracePolyN(POLY_QUAD, 8)
      vg.fill()
      POLY_TRI[1], POLY_TRI[2] = 20.5, -16.8
      POLY_TRI[3], POLY_TRI[4] = 22.8, -23.2
      POLY_TRI[5], POLY_TRI[6] = 17.5, -13.0
      tracePolyN(POLY_TRI, 6)
      vg.fill()
      vg.pop()
    end
    -- Diadema imperial (pontas secundárias + esporão catedralício central)
    for i = 1, 2 do
      local s = SIDES[i]
      POLY_TRI[1], POLY_TRI[2] = s * 3.8,  -8.4
      POLY_TRI[3], POLY_TRI[4] = s * 5.8, -18.8
      POLY_TRI[5], POLY_TRI[6] = s * 7.8,  -8.4
      tracePolyN(POLY_TRI, 6)
      vg.fill()
    end
    POLY_QUAD[1], POLY_QUAD[2] =  0.0, -25.0
    POLY_QUAD[3], POLY_QUAD[4] =  3.8, -12.0
    POLY_QUAD[5], POLY_QUAD[6] =  0.0,  -8.4
    POLY_QUAD[7], POLY_QUAD[8] = -3.8, -12.0
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.fillEllipse(0.0, -3.5, 9.6, 8.0, 0, 14)
    POLY_HEX[1],  POLY_HEX[2]  = -8.8, -2.5
    POLY_HEX[3],  POLY_HEX[4]  =  8.8, -2.5
    POLY_HEX[5],  POLY_HEX[6]  =  8.0,  3.8
    POLY_HEX[7],  POLY_HEX[8]  =  4.8,  8.8
    POLY_HEX[9],  POLY_HEX[10] = -4.8,  8.8
    POLY_HEX[11], POLY_HEX[12] = -8.0,  3.8
    tracePolyN(POLY_HEX, 12)
    vg.fill()
    return
  end

  -- 2 chifres góticos monumentais curvados (3 segmentos convexos por lado)
  for i = 1, 2 do
    local s = SIDES[i]
    vg.push()
    if s < 0 then vg.scale(-1.0, 1.0) end

    POLY_QUAD[1], POLY_QUAD[2] =  6.0,  -4.5
    POLY_QUAD[3], POLY_QUAD[4] = 14.5, -10.0
    POLY_QUAD[5], POLY_QUAD[6] = 13.2,  -3.8
    POLY_QUAD[7], POLY_QUAD[8] =  7.2,   0.8
    vg.setFillGradient(setLin(gr.throneGoldPlate, 6.0, -10.0, 14.5, 0.8))
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setFillGradient(nil)
    vg.setFillColor(pal.throneGoldAbyss, 0.42)
    POLY_TRI[1], POLY_TRI[2] = 14.5, -10.0
    POLY_TRI[3], POLY_TRI[4] = 13.2,  -3.8
    POLY_TRI[5], POLY_TRI[6] =  7.2,   0.8
    tracePolyN(POLY_TRI, 6)
    vg.fill()
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(1.05)
    tracePolyN(POLY_QUAD, 8)
    vg.stroke()

    POLY_QUAD[1], POLY_QUAD[2] = 14.5, -10.0
    POLY_QUAD[3], POLY_QUAD[4] = 20.5, -16.8
    POLY_QUAD[5], POLY_QUAD[6] = 18.2, -11.2
    POLY_QUAD[7], POLY_QUAD[8] = 12.8,  -5.2
    vg.setFillGradient(setLin(gr.throneGoldCyl, 12.8, -16.8, 20.5, -5.2))
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setFillGradient(nil)
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(1.05)
    vg.stroke()

    POLY_TRI[1], POLY_TRI[2] = 20.5, -16.8
    POLY_TRI[3], POLY_TRI[4] = 22.8, -23.2
    POLY_TRI[5], POLY_TRI[6] = 17.5, -13.0
    vg.setFillGradient(setLin(gr.throneGoldPlate, 17.5, -23.2, 22.8, -13.0))
    tracePolyN(POLY_TRI, 6)
    vg.fill()
    vg.setFillGradient(nil)
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(1.00)
    vg.stroke()

    vg.push()
    vg.setLineCap("round")
    vg.setStrokeColor(pal.throneGoldSpec, 0.92)
    vg.setLineWidth(0.70)
    vg.beginPath()
    vg.moveTo(6.8, -4.6)
    vg.lineTo(14.3, -9.8)
    vg.lineTo(20.1, -16.4)
    vg.lineTo(22.2, -22.2)
    vg.stroke()
    vg.pop()

    vg.pop()
  end

  -- 2 pontas secundárias do diadema imperial
  for i = 1, 2 do
    local s = SIDES[i]
    POLY_TRI[1], POLY_TRI[2] = s * 3.8,  -8.4
    POLY_TRI[3], POLY_TRI[4] = s * 5.8, -18.8
    POLY_TRI[5], POLY_TRI[6] = s * 7.8,  -8.4
    vg.setFillGradient(setLin(gr.throneGoldPlate, s * 3.8, -14.0, s * 7.8, -14.0))
    tracePolyN(POLY_TRI, 6)
    vg.fill()
    vg.setFillGradient(nil)
    vg.setFillColor(pal.throneGoldAbyss, 0.45)
    POLY_TRI[1], POLY_TRI[2] = s * 5.8, -18.8
    POLY_TRI[3], POLY_TRI[4] = s * 7.8,  -8.4
    POLY_TRI[5], POLY_TRI[6] = s * 5.8,  -8.4
    tracePolyN(POLY_TRI, 6)
    vg.fill()
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(1.00)
    POLY_TRI[1], POLY_TRI[2] = s * 3.8,  -8.4
    POLY_TRI[3], POLY_TRI[4] = s * 5.8, -18.8
    POLY_TRI[5], POLY_TRI[6] = s * 7.8,  -8.4
    tracePolyN(POLY_TRI, 6)
    vg.stroke()
    vg.push()
    vg.setLineCap("round")
    vg.setStrokeColor(pal.throneGoldSpec, 0.88)
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(s * 4.4, -9.2); vg.lineTo(s * 5.6, -17.5)
    vg.stroke()
    vg.pop()
  end

  -- Esporão catedralício central em losango alongado (ápice em y = -25.0 local -> -93.5 mundo)
  POLY_QUAD[1], POLY_QUAD[2] =  0.0, -25.0
  POLY_QUAD[3], POLY_QUAD[4] =  3.8, -12.0
  POLY_QUAD[5], POLY_QUAD[6] =  0.0,  -8.4
  POLY_QUAD[7], POLY_QUAD[8] = -3.8, -12.0
  vg.setFillGradient(setLin(gr.throneGoldPlate, -3.8, -16.0, 3.8, -16.0))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)

  POLY_TRI[1], POLY_TRI[2] = 0.0, -25.0
  POLY_TRI[3], POLY_TRI[4] = 3.8, -12.0
  POLY_TRI[5], POLY_TRI[6] = 0.0,  -8.4
  vg.setFillColor(pal.throneGoldAbyss, 0.58)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.10)
  tracePolyN(POLY_QUAD, 8)
  vg.stroke()

  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneGoldSpec, 0.94)
  vg.setLineWidth(0.75)
  vg.beginPath()
  vg.moveTo(-2.7, -12.4)
  vg.lineTo(-0.2, -23.6)
  vg.stroke()
  vg.pop()

  -- Calota craniana + face maxilar ampliadas (NMM skull 7-stops)
  vg.setFillGradient(setLin(gr.throneGoldSkull, -9.6, -10.0, 9.6, 8.8))
  vg.fillEllipse(0.0, -3.5, 9.6, 8.0, 0, 14)

  POLY_HEX[1],  POLY_HEX[2]  = -8.8, -2.5
  POLY_HEX[3],  POLY_HEX[4]  =  8.8, -2.5
  POLY_HEX[5],  POLY_HEX[6]  =  8.0,  3.8
  POLY_HEX[7],  POLY_HEX[8]  =  4.8,  8.8
  POLY_HEX[9],  POLY_HEX[10] = -4.8,  8.8
  POLY_HEX[11], POLY_HEX[12] = -8.0,  3.8
  tracePolyN(POLY_HEX, 12)
  vg.fill()
  vg.setFillGradient(nil)

  -- Sombra facial direita profunda
  POLY_TRI[1], POLY_TRI[2] = 0.9, -2.4
  POLY_TRI[3], POLY_TRI[4] = 8.6, -2.4
  POLY_TRI[5], POLY_TRI[6] = 4.8,  8.6
  vg.setFillColor(pal.throneGoldAbyss, 0.50)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  -- Faixa do diadema imperial na testa com 3 losangos facetados
  POLY_QUAD[1], POLY_QUAD[2] = -8.2, -9.6
  POLY_QUAD[3], POLY_QUAD[4] =  8.2, -9.6
  POLY_QUAD[5], POLY_QUAD[6] =  8.2, -6.8
  POLY_QUAD[7], POLY_QUAD[8] = -8.2, -6.8
  vg.setFillGradient(setLin(gr.throneGoldPlate, -8.2, -8.2, 8.2, -8.2))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(0.95)
  vg.stroke()

  drawFacetedDiamond(-4.8, -8.2, 1.45, 1.45, pal.throneGoldHi,   pal.throneGoldDeep, pal.throneInk, 0.55)
  drawFacetedDiamond( 0.0, -8.2, 2.05, 1.95, pal.throneGoldSpec, pal.throneGoldDeep, pal.throneInk, 0.65)
  drawFacetedDiamond( 4.8, -8.2, 1.45, 1.45, pal.throneGoldHi,   pal.throneGoldDeep, pal.throneInk, 0.55)

  -- Contorno externo unificado do crânio-coroa
  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.30)
  vg.beginPath()
  vg.arc(0.0, -3.5, 9.4, PI * 1.06, PI * 1.94, false, 14)
  vg.lineTo( 8.8, -2.5)
  vg.lineTo( 8.0,  3.8)
  vg.lineTo( 4.8,  8.8)
  vg.lineTo(-4.8,  8.8)
  vg.lineTo(-8.0,  3.8)
  vg.lineTo(-8.8, -2.5)
  vg.closePath()
  vg.stroke()

  -- Zigomáticos marcados em especular
  vg.setStrokeColor(pal.throneGoldSpec, 0.90)
  vg.setLineWidth(0.75)
  vg.beginPath()
  vg.moveTo(-7.4, 1.6); vg.lineTo(-5.4, 3.6)
  vg.moveTo( 7.4, 1.6); vg.lineTo( 5.4, 3.6)
  vg.stroke()
  vg.pop()

  -- Arcos superciliares esculpidos acima das órbitas
  for i = 1, 2 do
    local s = SIDES[i]
    POLY_QUAD[1], POLY_QUAD[2] = s * 1.1, -3.8
    POLY_QUAD[3], POLY_QUAD[4] = s * 6.2, -5.0
    POLY_QUAD[5], POLY_QUAD[6] = s * 6.4, -3.4
    POLY_QUAD[7], POLY_QUAD[8] = s * 1.3, -2.4
    vg.setFillColor(pal.throneGoldLit)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(0.65)
    vg.stroke()
    vg.push()
    vg.setLineCap("round")
    vg.setStrokeColor(pal.throneGoldSpec, 0.92)
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(s * 1.4, -3.6); vg.lineTo(s * 5.8, -4.7)
    vg.stroke()
    vg.pop()
  end

  -- Órbitas maiores escuras (na P3, micro-brasa rubi + centelha especular)
  for i = 1, 2 do
    local s = SIDES[i]
    local ex = s * 3.6
    local ey = -0.6
    vg.setFillColor(pal.throneInk)
    vg.fillEllipse(ex, ey, 2.6, 2.2, s * -0.12, 10)
    if isP3 then
      vg.setFillColor(pal.eyeBloodMid, 0.90)
      vg.fillCircle(ex, ey, 1.50, 8)
      vg.setFillColor(pal.eyePinpointCore, 0.96)
      vg.fillCircle(ex, ey, 0.92, 8)
      vg.setFillColor(pal.throneGoldSpec, 0.96)
      vg.fillCircle(ex, ey, 0.48, 6)
    end
  end

  -- Cavidade nasal estreita
  POLY_TRI[1], POLY_TRI[2] =  0.0, 1.2
  POLY_TRI[3], POLY_TRI[4] =  1.4, 4.4
  POLY_TRI[5], POLY_TRI[6] = -1.4, 4.4
  vg.setFillColor(pal.throneInk)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  -- 5 sulcos dentários gravados + linha oclusal
  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneInk, 0.90)
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(-3.8, 6.4); vg.lineTo(3.8, 6.4)
  vg.moveTo(-3.0, 5.2); vg.lineTo(-3.0, 8.0)
  vg.moveTo(-1.5, 5.2); vg.lineTo(-1.5, 8.2)
  vg.moveTo( 0.0, 5.2); vg.lineTo( 0.0, 8.3)
  vg.moveTo( 1.5, 5.2); vg.lineTo( 1.5, 8.2)
  vg.moveTo( 3.0, 5.2); vg.lineTo( 3.0, 8.0)
  vg.stroke()
  vg.pop()
end

local function drawFrontPillar(pc, pal, gr, isShadowPass, isP3)
  local hl = pc.halfLen
  local s = pc.side
  if isShadowPass then
    mats.drawGoldBone(-s * 2.4, -hl + 2.0, -s * 2.4, hl - 1.5, 3.2, 2.6, 2.6, pal, gr, true, s, 1.0, true)
    mats.drawGoldBone( s * 0.6, -hl,        s * 0.6, hl,       5.4, 4.6, 4.8, pal, gr, true, s, 1.15, false)
    return
  end

  -- Feixe duplo: osso auxiliar interno recuado + coluna principal em ouro polido
  mats.drawGoldBone(-s * 2.4, -hl + 2.0, -s * 2.4, hl - 1.5, 3.2, 2.6, 2.6, pal, gr, false, s, 1.0, true)
  mats.drawGoldBone( s * 0.6, -hl,        s * 0.6, hl,       5.4, 4.6, 4.8, pal, gr, false, s, 1.15, false)

  -- 3 colares metálicos cingindo o feixe duplo + capitel superior de encaixe
  for i = 1, #FRONT_COLLAR_Y do
    drawBronzeCollar(FRONT_COLLAR_Y[i], 4.8, 1.70, pal, gr, isP3)
  end
  drawBronzeCollar(-hl + 0.5, 5.0, 1.55, pal, gr, isP3)
end

local function drawArmrest(pc, pal, gr, isShadowPass, _isP3)
  local s = pc.side
  vg.push()
  if s < 0 then vg.scale(-1.0, 1.0) end

  if isShadowPass then
    vg.setFillColor(pal.ink)
    -- Escora / mísula inferior
    POLY_QUAD[1], POLY_QUAD[2] = -6.5, 0.5
    POLY_QUAD[3], POLY_QUAD[4] =  5.5, 0.5
    POLY_QUAD[5], POLY_QUAD[6] =  3.8, 7.8
    POLY_QUAD[7], POLY_QUAD[8] = -4.5, 5.2
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    -- Viga principal
    POLY_QUAD[1], POLY_QUAD[2] = -7.2, -3.0
    POLY_QUAD[3], POLY_QUAD[4] =  6.0, -2.0
    POLY_QUAD[5], POLY_QUAD[6] =  6.8,  1.4
    POLY_QUAD[7], POLY_QUAD[8] = -6.8,  1.8
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    -- Esporão gótico externo
    POLY_TRI[1], POLY_TRI[2] = 5.6, -2.0
    POLY_TRI[3], POLY_TRI[4] = 9.4, -0.3
    POLY_TRI[5], POLY_TRI[6] = 5.8,  1.6
    tracePolyN(POLY_TRI, 6)
    vg.fill()
    vg.pop()
    return
  end

  -- 1. Escora / mísula inferior chanfrada com crânio medalhão em relevo
  POLY_QUAD[1], POLY_QUAD[2] = -6.5, 0.5
  POLY_QUAD[3], POLY_QUAD[4] =  5.5, 0.5
  POLY_QUAD[5], POLY_QUAD[6] =  3.8, 7.8
  POLY_QUAD[7], POLY_QUAD[8] = -4.5, 5.2
  vg.setFillGradient(setLin(gr.throneGoldRecessed, -6.5, 4.0, 5.5, 4.0))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.00)
  vg.stroke()

  mats.drawGoldSkullMini(0.0, 3.6, 2.4, 2.4, 0.0, pal, gr, false, true, false)

  -- 2. Viga principal chanfrada de ouro forjado (fim do "ossinho cartoon")
  POLY_QUAD[1], POLY_QUAD[2] = -7.2, -3.0
  POLY_QUAD[3], POLY_QUAD[4] =  6.0, -2.0
  POLY_QUAD[5], POLY_QUAD[6] =  6.8,  1.4
  POLY_QUAD[7], POLY_QUAD[8] = -6.8,  1.8
  vg.setFillGradient(setLin(gr.throneGoldPlate, -7.2, -3.0, 6.8, 1.8))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)

  -- Face inferior sombreada para volume arquitetônico
  POLY_QUAD[1], POLY_QUAD[2] = -6.8, 0.2
  POLY_QUAD[3], POLY_QUAD[4] =  6.4, 0.0
  POLY_QUAD[5], POLY_QUAD[6] =  6.8, 1.4
  POLY_QUAD[7], POLY_QUAD[8] = -6.8, 1.8
  vg.setFillColor(pal.throneGoldAbyss, 0.48)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()

  -- Contorno da viga + 2 cintas/frisos verticais gravados + especular superior
  POLY_QUAD[1], POLY_QUAD[2] = -7.2, -3.0
  POLY_QUAD[3], POLY_QUAD[4] =  6.0, -2.0
  POLY_QUAD[5], POLY_QUAD[6] =  6.8,  1.4
  POLY_QUAD[7], POLY_QUAD[8] = -6.8,  1.8
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.05)
  tracePolyN(POLY_QUAD, 8)
  vg.stroke()

  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneInk, 0.90)
  vg.setLineWidth(0.90)
  vg.beginPath()
  vg.moveTo(-3.2, -2.6); vg.lineTo(-3.2, 1.6)
  vg.moveTo( 2.2, -2.2); vg.lineTo( 2.2, 1.5)
  vg.stroke()

  vg.setStrokeColor(pal.throneGoldHi, 0.85)
  vg.setLineWidth(0.50)
  vg.beginPath()
  vg.moveTo(-2.5, -2.4); vg.lineTo(-2.5, 1.4)
  vg.moveTo( 2.9, -2.0); vg.lineTo( 2.9, 1.3)
  vg.stroke()

  vg.setStrokeColor(pal.throneGoldSpec, 0.90)
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(-6.2, -2.5)
  vg.lineTo( 5.2, -1.6)
  vg.stroke()
  vg.pop()

  -- 3. Esporão gótico externo
  POLY_TRI[1], POLY_TRI[2] = 5.6, -2.0
  POLY_TRI[3], POLY_TRI[4] = 9.4, -0.3
  POLY_TRI[5], POLY_TRI[6] = 5.8,  1.6
  vg.setFillGradient(setLin(gr.throneGoldPlate, 5.6, -2.0, 9.4, 1.6))
  tracePolyN(POLY_TRI, 6)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(0.95)
  vg.stroke()

  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneGoldSpec, 0.88)
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.moveTo(6.0, -1.6); vg.lineTo(8.8, -0.4)
  vg.stroke()
  vg.pop()

  vg.pop()
end

local function drawFinialSkull(pc, pal, gr, isShadowPass, isP3)
  local s = pc.side
  if isShadowPass then
    vg.setFillColor(pal.ink)
    -- Colarinho/pedestal na base do maxilar
    POLY_QUAD[1], POLY_QUAD[2] = -4.4, 4.4
    POLY_QUAD[3], POLY_QUAD[4] =  4.4, 4.4
    POLY_QUAD[5], POLY_QUAD[6] =  5.2, 6.6
    POLY_QUAD[7], POLY_QUAD[8] = -5.2, 6.6
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.fillEllipse(0.0, -1.6, 5.6, 4.7, 0, 12)
    POLY_HEX[1],  POLY_HEX[2]  = -5.0, -0.8
    POLY_HEX[3],  POLY_HEX[4]  =  5.0, -0.8
    POLY_HEX[5],  POLY_HEX[6]  =  4.3,  3.1
    POLY_HEX[7],  POLY_HEX[8]  =  2.8,  5.2
    POLY_HEX[9],  POLY_HEX[10] = -2.8,  5.2
    POLY_HEX[11], POLY_HEX[12] = -4.3,  3.1
    tracePolyN(POLY_HEX, 12)
    vg.fill()
    return
  end

  -- Colarinho/pedestal dourado conectando ao braço sem folga
  POLY_QUAD[1], POLY_QUAD[2] = -4.4, 4.4
  POLY_QUAD[3], POLY_QUAD[4] =  4.4, 4.4
  POLY_QUAD[5], POLY_QUAD[6] =  5.2, 6.6
  POLY_QUAD[7], POLY_QUAD[8] = -5.2, 6.6
  vg.setFillGradient(setLin(gr.throneGoldPlate, -5.0, 5.5, 5.0, 5.5))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(0.95)
  vg.stroke()

  -- Crânio-guardião refinado em ouro forjado NMM
  vg.setFillGradient(setLin(gr.throneGoldSkull, -5.6, -5.8, 5.6, 5.2))
  vg.fillEllipse(0.0, -1.6, 5.6, 4.7, 0, 12)

  POLY_HEX[1],  POLY_HEX[2]  = -5.0, -0.8
  POLY_HEX[3],  POLY_HEX[4]  =  5.0, -0.8
  POLY_HEX[5],  POLY_HEX[6]  =  4.3,  3.1
  POLY_HEX[7],  POLY_HEX[8]  =  2.8,  5.2
  POLY_HEX[9],  POLY_HEX[10] = -2.8,  5.2
  POLY_HEX[11], POLY_HEX[12] = -4.3,  3.1
  tracePolyN(POLY_HEX, 12)
  vg.fill()
  vg.setFillGradient(nil)

  -- Sombra lateral profunda voltada para fora
  POLY_TRI[1], POLY_TRI[2] = s * 0.4, -1.0
  POLY_TRI[3], POLY_TRI[4] = s * 4.8, -1.0
  POLY_TRI[5], POLY_TRI[6] = s * 2.7,  5.0
  vg.setFillColor(pal.throneGoldAbyss, 0.50)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  -- Mini crista frontal gravada de baixo perfil (não atravessa a palma na P3)
  POLY_QUAD[1], POLY_QUAD[2] = -3.6, -5.8
  POLY_QUAD[3], POLY_QUAD[4] =  3.6, -5.8
  POLY_QUAD[5], POLY_QUAD[6] =  4.2, -4.4
  POLY_QUAD[7], POLY_QUAD[8] = -4.2, -4.4
  vg.setFillGradient(setLin(gr.throneGoldPlate, -4.2, -5.1, 4.2, -5.1))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(0.75)
  vg.stroke()

  drawFacetedDiamond(0.0, -5.1, 1.15, 1.0, pal.throneGoldSpec, pal.throneGoldDeep, pal.throneInk, 0.50)

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.08)
  vg.beginPath()
  vg.arc(0.0, -1.6, 5.4, PI * 1.06, PI * 1.94, false, 12)
  vg.lineTo( 5.0, -0.8)
  vg.lineTo( 4.3,  3.1)
  vg.lineTo( 2.8,  5.2)
  vg.lineTo(-2.8,  5.2)
  vg.lineTo(-4.3,  3.1)
  vg.lineTo(-5.0, -0.8)
  vg.closePath()
  vg.stroke()

  -- Zigomáticos brilhantes em especular
  vg.setStrokeColor(pal.throneGoldSpec, 0.90)
  vg.setLineWidth(0.60)
  vg.beginPath()
  vg.moveTo(-4.2, 1.5); vg.lineTo(-3.0, 2.5)
  vg.moveTo( 4.2, 1.5); vg.lineTo( 3.0, 2.5)
  vg.stroke()
  vg.pop()

  -- 2 arcos superciliares sutis acima das órbitas
  for i = 1, 2 do
    local side = SIDES[i]
    POLY_QUAD[1], POLY_QUAD[2] = side * 0.8, -2.0
    POLY_QUAD[3], POLY_QUAD[4] = side * 3.8, -2.7
    POLY_QUAD[5], POLY_QUAD[6] = side * 3.9, -1.7
    POLY_QUAD[7], POLY_QUAD[8] = side * 0.9, -1.1
    vg.setFillColor(pal.throneGoldLit)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(0.55)
    vg.stroke()
    vg.push()
    vg.setLineCap("round")
    vg.setStrokeColor(pal.throneGoldSpec, 0.88)
    vg.setLineWidth(0.45)
    vg.beginPath()
    vg.moveTo(side * 1.0, -1.8); vg.lineTo(side * 3.6, -2.4)
    vg.stroke()
    vg.pop()
  end

  -- Órbitas inclinadas + micro-brasa arterial e centelha especular na P3
  for i = 1, 2 do
    local side = SIDES[i]
    local ex = side * 2.1
    local ey = 0.0
    vg.setFillColor(pal.throneInk)
    vg.fillEllipse(ex, ey, 1.55, 1.40, side * -0.10, 8)
    if isP3 then
      vg.setFillColor(pal.eyeBloodMid, 0.88)
      vg.fillCircle(ex, ey, 0.96, 6)
      vg.setFillColor(pal.eyePinpointCore, 0.95)
      vg.fillCircle(ex, ey, 0.58, 6)
      vg.setFillColor(pal.throneGoldSpec, 0.95)
      vg.fillCircle(ex, ey, 0.30, 6)
    end
  end

  -- Cavidade nasal triangular e 4 sulcos dentários + linha oclusal
  POLY_TRI[1], POLY_TRI[2] =  0.0, 0.8
  POLY_TRI[3], POLY_TRI[4] =  0.85, 2.6
  POLY_TRI[5], POLY_TRI[6] = -0.85, 2.6
  vg.setFillColor(pal.throneInk)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.throneInk, 0.90)
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.moveTo(-2.3, 3.8); vg.lineTo( 2.3, 3.8)
  vg.moveTo(-2.1, 3.1); vg.lineTo(-2.1, 4.9)
  vg.moveTo(-0.7, 3.1); vg.lineTo(-0.7, 5.0)
  vg.moveTo( 0.7, 3.1); vg.lineTo( 0.7, 5.0)
  vg.moveTo( 2.1, 3.1); vg.lineTo( 2.1, 4.9)
  vg.stroke()
  vg.pop()
end

local function drawClawFoot(pc, pal, gr, isShadowPass)
  local s = pc.side
  POLY_HEX[1],  POLY_HEX[2]  = -4.8, -3.4
  POLY_HEX[3],  POLY_HEX[4]  =  4.8, -3.4
  POLY_HEX[5],  POLY_HEX[6]  =  6.0, -0.4
  POLY_HEX[7],  POLY_HEX[8]  =  4.6,  1.4
  POLY_HEX[9],  POLY_HEX[10] = -4.6,  1.4
  POLY_HEX[11], POLY_HEX[12] = -6.0, -0.4

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_HEX, 12)
    vg.fill()
    for i = 1, 3 do
      local ox = CLAW_TALON_X[i] + s * 0.4
      local spread = (i - 2) * 2.2
      POLY_QUAD[1], POLY_QUAD[2] = ox - 1.6, -1.2
      POLY_QUAD[3], POLY_QUAD[4] = ox + 1.6, -1.2
      POLY_QUAD[5], POLY_QUAD[6] = ox + spread + 1.25, 1.6
      POLY_QUAD[7], POLY_QUAD[8] = ox + spread - 1.25, 1.6
      tracePolyN(POLY_QUAD, 8)
      vg.fill()
      POLY_TRI[1], POLY_TRI[2] = ox + spread - 1.15, 1.4
      POLY_TRI[3], POLY_TRI[4] = ox + spread + 1.15, 1.4
      POLY_TRI[5], POLY_TRI[6] = ox + spread * 1.32, 4.0
      tracePolyN(POLY_TRI, 6)
      vg.fill()
    end
    return
  end

  -- Domo tarsal largo em ouro forjado
  vg.setFillGradient(setLin(gr.throneGoldPlate, -5.8, -3.4, 5.8, 1.4))
  tracePolyN(POLY_HEX, 12)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.throneInk)
  vg.setLineWidth(1.05)
  vg.stroke()

  drawFacetedDiamond(0.0, -1.3, 2.0, 1.45, pal.throneGoldSpec, pal.throneGoldDeep, pal.throneInk, 0.65)

  -- 3 falanges/garras articuladas em 2 estágios agarrando a borda do estrado
  for i = 1, 3 do
    local ox = CLAW_TALON_X[i] + s * 0.4
    local spread = (i - 2) * 2.2

    -- Falange proximal robusta
    POLY_QUAD[1], POLY_QUAD[2] = ox - 1.6, -1.2
    POLY_QUAD[3], POLY_QUAD[4] = ox + 1.6, -1.2
    POLY_QUAD[5], POLY_QUAD[6] = ox + spread + 1.25, 1.6
    POLY_QUAD[7], POLY_QUAD[8] = ox + spread - 1.25, 1.6
    vg.setFillGradient(setLin(gr.throneGoldCyl, ox - 1.6, 0.2, ox + 1.6 + spread, 0.2))
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setFillGradient(nil)
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(0.90)
    vg.stroke()

    vg.push()
    vg.setLineCap("round")
    vg.setStrokeColor(pal.throneGoldSpec, 0.86)
    vg.setLineWidth(0.58)
    vg.beginPath()
    vg.moveTo(ox - 0.60, -0.7)
    vg.lineTo(ox + spread * 0.65 - 0.40, 1.1)
    vg.stroke()
    vg.pop()

    -- Garra distal afiada
    POLY_TRI[1], POLY_TRI[2] = ox + spread - 1.15, 1.4
    POLY_TRI[3], POLY_TRI[4] = ox + spread + 1.15, 1.4
    POLY_TRI[5], POLY_TRI[6] = ox + spread * 1.32, 4.0
    vg.setFillGradient(setLin(gr.throneGoldPlate, ox + spread - 1.15, 2.4, ox + spread + 1.15, 2.4))
    tracePolyN(POLY_TRI, 6)
    vg.fill()
    vg.setFillGradient(nil)
    POLY_TRI[1], POLY_TRI[2] = ox + spread, 1.4
    POLY_TRI[3], POLY_TRI[4] = ox + spread + 1.15, 1.4
    POLY_TRI[5], POLY_TRI[6] = ox + spread * 1.32, 4.0
    vg.setFillColor(pal.throneGoldAbyss, 0.72)
    tracePolyN(POLY_TRI, 6)
    vg.fill()
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(0.85)
    POLY_TRI[1], POLY_TRI[2] = ox + spread - 1.15, 1.4
    POLY_TRI[3], POLY_TRI[4] = ox + spread + 1.15, 1.4
    POLY_TRI[5], POLY_TRI[6] = ox + spread * 1.32, 4.0
    tracePolyN(POLY_TRI, 6)
    vg.stroke()

    -- Nó articular circular com glint especular
    local jx = ox + spread * 0.85
    local jy = 1.3
    vg.setFillColor(pal.throneGoldLit)
    vg.fillCircle(jx, jy, 1.05, 8)
    vg.setStrokeColor(pal.throneInk)
    vg.setLineWidth(0.60)
    vg.strokeCircle(jx, jy, 1.05, 8)
    vg.setFillColor(pal.throneGoldSpec, 0.92)
    vg.fillCircle(jx - 0.25, jy - 0.28, 0.36, 6)
  end
end

local function drawPiece(pc, pal, gr, isShadowPass, isP3)
  local k = pc.kind
  if k == "DAIS" then
    drawDais(pc, pal, gr, isShadowPass, isP3)
  elseif k == "BACKWALL" then
    drawBackwall(pc, pal, gr, isShadowPass, isP3)
  elseif k == "UNDERSEAT_CORE" then
    drawUnderseatCore(pc, pal, gr, isShadowPass, isP3)
  elseif k == "UNDERSEAT_ARCH" then
    drawUnderseatArch(pc, pal, gr, isShadowPass, isP3)
  elseif k == "SIDE_PANEL" then
    drawSidePanel(pc, pal, gr, isShadowPass, isP3)
  elseif k == "SEAT" then
    drawSeat(pc, pal, gr, isShadowPass, isP3)
  elseif k == "PILLAR" then
    drawPillar(pc, pal, gr, isShadowPass, isP3)
  elseif k == "RIB" then
    drawRib(pc, pal, gr, isShadowPass, isP3)
  elseif k == "VERTEBRA" then
    drawVertebra(pc, pal, gr, isShadowPass, isP3)
  elseif k == "CROWN_FLANK" then
    drawCrownFlank(pc, pal, gr, isShadowPass, isP3)
  elseif k == "CROWN_SKULL" then
    drawCrownSkull(pal, gr, isShadowPass, isP3)
  elseif k == "FRONT_PILLAR" then
    drawFrontPillar(pc, pal, gr, isShadowPass, isP3)
  elseif k == "ARMREST" then
    drawArmrest(pc, pal, gr, isShadowPass, isP3)
  elseif k == "FINIAL_SKULL" then
    drawFinialSkull(pc, pal, gr, isShadowPass, isP3)
  elseif k == "CLAW_FOOT" then
    drawClawFoot(pc, pal, gr, isShadowPass)
  end
end

-- ============================================================================
-- 4. Transformação por Modo & Renderização BACK / FRONT (Zero-GC)
-- ============================================================================
local function backOut(u)
  local c1 = 1.70158
  local c3 = c1 + 1.0
  local um = clamp01(u) - 1.0
  return 1.0 + c3 * um * um * um + c1 * um * um
end

local function evalCollapsePiece(pc, uCollapse, uFade)
  local alpha = 1.0 - smoothstep(seg(uFade, pc.fadeOrder * 0.45, 0.55 + pc.fadeOrder * 0.45))
  if alpha <= 0.01 then
    return pc.ax, pc.ay, pc.arot, 0.0, 0.0, 0.0
  end
  if uCollapse <= pc.fallDelay then
    return pc.ax, pc.ay, pc.arot, alpha, 0.0, 0.0
  end

  local uFall = clamp01((uCollapse - pc.fallDelay) / pc.fallDur)
  local px, py, prot
  if uFall < 0.72 then
    local t = uFall / 0.72
    px = lerp(pc.ax, pc.landX, t)
    py = lerp(pc.ay, pc.landY, t * t) - sin(t * PI) * 3.0
    prot = lerp(pc.arot, pc.landRot, smoothstep(t))
  else
    local tb = (uFall - 0.72) / 0.28
    px = pc.landX
    py = pc.landY - sin(tb * PI) * pc.bounceH * (1.0 - tb * 0.45)
    prot = pc.landRot + sin(tb * PI) * pc.bounceRot * (1.0 - tb)
  end

  local dustU = (uFall >= 0.70 and uFall <= 0.95) and seg(uFall, 0.70, 0.95) or 0.0
  return px, py, prot, alpha, dustU, 0.0
end

local function evalPieceTransform(pc, idx, mode, prog, fadeProg, fc)
  if mode == nil or mode == "INTACT" then
    return pc.ax, pc.ay, pc.arot, 1.0, 0.0, 0.0
  elseif mode == "COLLAPSE" then
    return evalCollapsePiece(pc, clamp01(prog or 0.0), clamp01(fadeProg or 0.0))
  elseif mode == "REASSEMBLE" then
    local p = clamp01(prog or 0.0)
    if p < pc.riseDelay then
      local alpha = smoothstep(seg(p, 0.02, 0.18))
      local tremor = smoothstep(seg(p, 0.05, pc.riseDelay))
      local f = fc or 0.0
      local px = pc.emergeX + sin(f * 2.8 + idx * 1.37) * 1.4 * tremor
      local py = pc.emergeY + cos(f * 2.4 + idx * 2.11) * 0.8 * tremor - tremor * 1.8
      local prot = pc.brokenRot + sin(f * 2.2 + idx) * 0.06 * tremor
      return px, py, prot, alpha, 0.0, 0.0
    elseif p < pc.riseEnd then
      local u = clamp01((p - pc.riseDelay) / max(1e-4, pc.riseEnd - pc.riseDelay))
      local eb = backOut(u)
      local px = lerp(pc.emergeX, pc.ax, eb)
      local py = lerp(pc.emergeY, pc.ay, eb) - sin(u * PI) * pc.arcLift
      local prot = lerp(pc.brokenRot, pc.arot, eb) + sin(u * PI) * pc.overshootRot * (1.0 - u)
      local sparkU = (u >= 0.85) and seg(u, 0.85, 1.0) or 0.0
      return px, py, prot, 1.0, 0.0, sparkU
    else
      return pc.ax, pc.ay, pc.arot, 1.0, 0.0, 0.0
    end
  elseif mode == "SHATTER_DEATH" then
    local p = clamp01(prog or 0.0)
    if p < 0.25 then
      local vib = smoothstep(p / 0.25)
      local f = fc or 0.0
      local px = pc.ax + sin(f * 3.4 + idx * 1.9) * 1.6 * vib
      local py = pc.ay + cos(f * 2.9 + idx * 1.1) * 0.9 * vib
      local prot = pc.arot + sin(f * 2.5 + idx) * 0.025 * vib
      return px, py, prot, 1.0, 0.0, 0.0
    elseif p < 0.80 then
      return evalCollapsePiece(pc, seg(p, 0.25, 0.78), 0.0)
    else
      return evalCollapsePiece(pc, 1.0, seg(p, 0.80, 0.99))
    end
  end
  return pc.ax, pc.ay, pc.arot, 1.0, 0.0, 0.0
end

local function bakeCanvas(w, h, ax, ay, drawFn, a1, a2, a3, a4, a5)
  local lg = love.graphics
  local c = lg.newCanvas(w, h, { msaa = 0, dpiscale = BAKE_DPI })
  c:setFilter("linear", "linear")
  local prevC = lg.getCanvas()
  local prevSh = lg.getShader()
  local prevSx, prevSy, prevSw, prevSh2 = lg.getScissor()
  local prevB, prevA = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setShader()
  lg.setCanvas({ c, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  vg.push()
  vg.setIdentity()
  vg.translate(ax, ay)
  drawFn(a1, a2, a3, a4, a5)
  vg.pop()
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh2) else lg.setScissor() end
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  vg.syncGraphicsState()
  return c
end

local function renderIntactLayerDirect(layer, p, g, isShadowPass, isP3)
  for i = 1, #THRONE_PIECES do
    local pc = THRONE_PIECES[i]
    if pc.layer == layer then
      vg.push()
      vg.translate(pc.ax, pc.ay)
      if pc.arot ~= 0.0 then vg.rotate(pc.arot) end
      drawPiece(pc, p, g, isShadowPass, isP3)
      vg.pop()
    end
  end
end

local function getCacheSlot(root, pk, shIdx)
  local byShadow = root[pk]
  if not byShadow then
    byShadow = {}
    root[pk] = byShadow
  end
  local byItem = byShadow[shIdx]
  if not byItem then
    byItem = {}
    byShadow[shIdx] = byItem
  end
  return byItem
end

local function getIntactLayerCanvas(layer, p, g, isShadowPass, isP3)
  local pk = p.key or "p1"
  local shIdx = isShadowPass and 2 or 1
  local layerIdx = (layer == "BACK") and 1 or 2
  local slot = getCacheSlot(LAYER_CACHE, pk, shIdx)
  local c = slot[layerIdx]
  if c then return c end
  local w, h, ax, ay
  if layer == "BACK" then
    w, h, ax, ay = BACK_CANVAS_W, BACK_CANVAS_H, BACK_ANCHOR_X, BACK_ANCHOR_Y
  else
    w, h, ax, ay = FRONT_CANVAS_W, FRONT_CANVAS_H, FRONT_ANCHOR_X, FRONT_ANCHOR_Y
  end
  c = bakeCanvas(w, h, ax, ay, renderIntactLayerDirect, layer, p, g, isShadowPass, isP3)
  slot[layerIdx] = c
  return c
end

local function getPieceCanvas(pc, idx, p, g, isShadowPass, isP3)
  local pk = p.key or "p1"
  local shIdx = isShadowPass and 2 or 1
  local slot = getCacheSlot(PIECE_CACHE, pk, shIdx)
  local c = slot[idx]
  if c then return c end
  c = bakeCanvas(pc.bakeW, pc.bakeH, pc.bakeAx, pc.bakeAy, drawPiece, pc, p, g, isShadowPass, isP3)
  slot[idx] = c
  return c
end

local function drawLayer(layer, _e, fc, mode, prog, fadeProg, pal, gr, isShadowPass)
  local p = pal or mats.PALS.p1
  local g = gr or mats.GRADS[p.key] or mats.GRADS.p1
  local isP3 = (p.key == "p3")

  -- Caminho rápido INTACT: 1 único drawCanvas por camada (Zero-GC, ~10x menos draw calls)
  if mode == nil or mode == "INTACT" then
    local c = getIntactLayerCanvas(layer, p, g, isShadowPass, isP3)
    if layer == "BACK" then
      vg.drawCanvas(c, BACK_ANCHOR_X, BACK_ANCHOR_Y, 1, 1)
    else
      vg.drawCanvas(c, FRONT_ANCHOR_X, FRONT_ANCHOR_Y, 1, 1)
    end
    return
  end

  for i = 1, #THRONE_PIECES do
    local pc = THRONE_PIECES[i]
    if pc.layer == layer then
      local px, py, prot, alpha, dustU, sparkU = evalPieceTransform(pc, i, mode, prog, fadeProg, fc)
      if alpha > 0.01 then
        vg.push()
        if alpha < 0.999 then vg.mulAlpha(alpha) end
        vg.translate(px, py)
        if prot ~= 0.0 then vg.rotate(prot) end
        if pc.bakeW ~= nil then
          local c = getPieceCanvas(pc, i, p, g, isShadowPass, isP3)
          vg.drawCanvas(c, pc.bakeAx, pc.bakeAy, 1, 1)
        else
          drawPiece(pc, p, g, isShadowPass, isP3)
        end
        vg.pop()

        if not isShadowPass then
          if dustU > 0.01 then
            local dEnv = sin(dustU * PI) * 0.34 * alpha
            local spread = 4.0 + dustU * 11.0
            local ry = 2.0 + dustU * 2.2
            vg.setFillColor(p.boneShadow, dEnv)
            vg.fillEllipse(pc.landX - spread, pc.landY + 2.0 - dustU * 2.4, 5.5 + dustU * 5.0, ry, 0.0, 8)
            vg.setFillColor(p.throneGoldLit, dEnv * 0.78)
            vg.fillEllipse(pc.landX + spread, pc.landY + 2.0 - dustU * 1.8, 4.8 + dustU * 4.5, ry * 0.85, 0.0, 8)
          end
          if sparkU > 0.01 then
            local sEnv = sin(sparkU * PI) * 0.88
            local sz = 5.5 + sparkU * 4.5
            drawDiamond(pc.ax, pc.ay, sz * 0.28, sz, p.throneGoldHi, nil, 0, sEnv * 0.85)
            drawDiamond(pc.ax, pc.ay, sz, sz * 0.28, p.throneGoldHi, nil, 0, sEnv * 0.85)
            drawDiamond(pc.ax, pc.ay, sz * 0.16, sz * 0.62, p.throneGoldSpec, nil, 0, sEnv)
            drawDiamond(pc.ax, pc.ay, sz * 0.62, sz * 0.16, p.throneGoldSpec, nil, 0, sEnv)
          end
        end
      end
    end
  end

  if not isShadowPass then
    local pv = prog or 0.0
    if layer == "FRONT" and mode == "REASSEMBLE" and pv >= 0.72 and pv <= 0.92 then
      local pulse = sin(seg(pv, 0.72, 0.92) * PI) * 0.82
      local specA = min(1.0, pulse * 1.15)
      for i = 1, #LOCK_PULSE_ANCHORS do
        local anc = LOCK_PULSE_ANCHORS[i]
        local sz = (8.0 + pulse * 5.5) * anc[3]
        drawDiamond(anc[1], anc[2], sz * 0.24, sz, p.throneGoldHi, nil, 0, pulse)
        drawDiamond(anc[1], anc[2], sz, sz * 0.24, p.throneGoldHi, nil, 0, pulse)
        drawDiamond(anc[1], anc[2], sz * 0.14, sz * 0.60, p.throneGoldSpec, nil, 0, specA)
        drawDiamond(anc[1], anc[2], sz * 0.60, sz * 0.14, p.throneGoldSpec, nil, 0, specA)
      end
    elseif layer == "BACK" and mode == "SHATTER_DEATH" and pv < 0.25 then
      local crackA = smoothstep(seg(pv, 0.03, 0.24))
      if crackA > 0.01 then
        vg.push()
        vg.setLineCap("round")
        vg.setLineJoin("round")
        for i = 1, #DEATH_CRACKS do
          local cr = DEATH_CRACKS[i]
          vg.beginPath()
          vg.moveTo(cr[1], cr[2])
          vg.lineTo(cr[3], cr[4])
          vg.lineTo(cr[5], cr[6])
          vg.lineTo(cr[7], cr[8])
          vg.setStrokeColor(p.throneInk, crackA * 0.88)
          vg.setLineWidth(3.4)
          vg.stroke()
          vg.setStrokeColor(p.throneGoldLit, crackA * 0.85)
          vg.setLineWidth(1.8)
          vg.stroke()
          vg.setStrokeColor(p.throneGoldSpec, crackA * 0.96)
          vg.setLineWidth(0.85)
          vg.stroke()
        end
        vg.pop()
      end
    end
  end
end

function M.drawBack(e, fc, mode, prog, fadeProg, pal, gr, isShadowPass)
  drawLayer("BACK", e, fc, mode, prog, fadeProg, pal, gr, isShadowPass)
end

function M.drawFront(e, fc, mode, prog, fadeProg, pal, gr, isShadowPass)
  drawLayer("FRONT", e, fc, mode, prog, fadeProg, pal, gr, isShadowPass)
end

-- ============================================================================
-- 4B. Fendas Douradas no Solo & Destroços Persistentes Pós-Intro (Zero-GC)
-- ============================================================================
function M.drawFloorFissures(prog, alpha, pal, fc)
  local gp = clamp01(prog or 0.0)
  local a = clamp01(alpha or 1.0)
  if gp <= 0.01 or a <= 0.01 then return end

  local p = pal or mats.PALS.p1
  local f = fc or 0.0

  vg.push()
  vg.translate(0.0, GROUND_Y)
  vg.scale(1.0, 0.42)
  vg.setLineCap("round")
  vg.setLineJoin("round")

  -- Sulco orbital sutil ao redor do pedestal do trono
  local ringR = 34.0 + gp * 38.0
  vg.setStrokeColor(p.throneInk, a * 0.52)
  vg.setLineWidth(3.6)
  vg.strokeCircle(0.0, 0.0, ringR, 28)
  vg.setStrokeColor(p.throneGoldLit, a * 0.44)
  vg.setLineWidth(1.4)
  vg.strokeCircle(0.0, 0.0, ringR, 28)

  -- 10 fendas radiais douradas pré-calculadas (zero setLineDash, zero setShadow)
  for i = 1, #FLOOR_FISSURES do
    local fi = FLOOR_FISSURES[i]
    local shimmer = 0.78 + 0.22 * sin(f * 0.12 + i * 1.15)
    local bProg = (gp > fi.branchT) and seg(gp, fi.branchT, 1.0) or 0.0

    vg.beginPath()
    vg.moveTo(fi.ca * 14.0, fi.sa * 14.0)
    if gp < 0.36 then
      local u = gp / 0.36
      vg.lineTo(lerp(fi.ca * 14.0, fi.m1x, u), lerp(fi.sa * 14.0, fi.m1y, u))
    elseif gp < 0.68 then
      local u = (gp - 0.36) / 0.32
      vg.lineTo(fi.m1x, fi.m1y)
      vg.lineTo(lerp(fi.m1x, fi.m2x, u), lerp(fi.m1y, fi.m2y, u))
    else
      local u = (gp - 0.68) / 0.32
      vg.lineTo(fi.m1x, fi.m1y)
      vg.lineTo(fi.m2x, fi.m2y)
      vg.lineTo(lerp(fi.m2x, fi.ex, u), lerp(fi.m2y, fi.ey, u))
    end
    if bProg > 0.02 then
      vg.moveTo(fi.b0x, fi.b0y)
      vg.lineTo(lerp(fi.b0x, fi.b1x, bProg), lerp(fi.b0y, fi.b1y, bProg))
    end

    vg.setStrokeColor(p.throneInk, a * 0.74)
    vg.setLineWidth(4.0)
    vg.stroke()
    vg.setStrokeColor(p.throneGoldLit, a * 0.68 * shimmer)
    vg.setLineWidth(1.9)
    vg.stroke()
    vg.setStrokeColor(p.throneGoldSpec, a * 0.86 * shimmer)
    vg.setLineWidth(0.75)
    vg.stroke()
  end

  vg.pop()
end

function M.drawWorldDebris(debris, fc, pal, gr)
  if not debris or not debris.active then return end
  local fade = debris.fade or 0.0
  if fade >= 0.995 then return end
  local fClamp = clamp01(fade)
  local facing = ((debris.facing or 1) < 0) and -1.0 or 1.0

  vg.push()
  vg.translate(debris.x or 0.0, debris.y or 0.0)
  vg.scale(facing * BODY_SCALE, BODY_SCALE)
  M.drawBack(nil, fc, "COLLAPSE", 1.0, fClamp, pal, gr, false)
  M.drawFront(nil, fc, "COLLAPSE", 1.0, fClamp, pal, gr, false)
  vg.pop()
end

-- ============================================================================
-- 5. Pose Sentada IK Majestosa (preenche poseOut Zero-GC)
-- ============================================================================
function M.evalSeatedPose(poseOut, e, fc, isP3, sitBlend, lookBias)
  local b = smoothstep(clamp01((sitBlend ~= nil) and sitBlend or 1.0))
  local lb = max(-1.0, min(1.0, lookBias or 0.0))
  local breath = sin((fc or 0.0) * 0.045) * 0.8 * b

  poseOut.shadowAlpha   = 1.0
  poseOut.shadowOffsetX = 0.0
  poseOut.shadowScaleX  = lerp(1.0, 1.38, b)

  poseOut.pelvisX     = 0.0
  poseOut.pelvisY     = lerp(0.0, 14.5, b)
  poseOut.pelvisRot   = 0.0
  poseOut.pelvisAlpha = 1.0
  poseOut.spineAlpha  = 1.0
  poseOut.legsAlpha   = 1.0

  if poseOut.vertDX and poseOut.vertDY and poseOut.vertAlpha then
    for i = 1, 4 do
      poseOut.vertDX[i] = 0.0
      poseOut.vertDY[i] = 0.0
      poseOut.vertAlpha[i] = 1.0
    end
  end

  poseOut.useLegIK      = true
  poseOut.footLX        = lerp(-9.2, -11.4, b)
  poseOut.footRX        = lerp( 9.2,  11.4, b)
  poseOut.footLY        = lerp(60.0,  59.0, b)
  poseOut.footRY        = lerp(60.0,  59.0, b)
  poseOut.footLRot      = 0.0
  poseOut.footRRot      = 0.0
  -- Joelhos abertos simetricamente em postura régia (nunca dobrando para o mesmo lado)
  poseOut.kneeBendL     = 1
  poseOut.kneeBendR     = -1
  poseOut.footLDepth    = 0.0
  poseOut.footRDepth    = 0.0
  poseOut.footLLiftFrac = 0.0
  poseOut.footRLiftFrac = 0.0

  poseOut.torsoX     = 0.0
  poseOut.torsoY     = lerp(0.0, 1.5, b) + breath
  poseOut.torsoLean  = lerp(0.0, -0.04, b)
  poseOut.torsoAlpha = 1.0

  poseOut.cloakAlpha = 1.0
  poseOut.cloakLift  = 0.0
  poseOut.cloakDragX = 0.0
  poseOut.shawlAlpha = 1.0
  poseOut.shawlLift  = breath * 0.35

  poseOut.headDetached = false
  poseOut.headX        = lb * 0.8 * b
  poseOut.headY        = breath * 0.45
  poseOut.headTilt     = lb * 0.14 * b
  poseOut.skullTilt    = 0.0
  poseOut.jawDrop      = (e and e.jawDrop ~= nil) and e.jawDrop or (isP3 and (0.04 + sin((fc or 0.0) * 0.045) * 0.02) or 0.0)
  poseOut.hoodAlpha    = 1.0
  poseOut.skullAlpha   = 1.0

  -- Mãos repousadas SOBRE o topo dos crânios-apoio (±31.0, 2.2), cotovelos simétricos para fora/baixo
  poseOut.armsAlpha   = 1.0
  poseOut.armLMode    = "OPEN"
  poseOut.armLX       = lerp(-24.2, -31.0, b)
  poseOut.armLY       = lerp( 12.5,   2.2, b)
  poseOut.armLRot     = lerp(  0.0,   0.14, b)
  poseOut.armLBend    = -1
  poseOut.armLDir     = -1
  poseOut.armLScale   = 1.0
  poseOut.armLInFront = (b > 0.25)

  poseOut.armRMode    = "OPEN"
  poseOut.armRX       = lerp( 28.0,  31.0, b)
  poseOut.armRY       = lerp(-14.0,   2.2, b)
  poseOut.armRRot     = lerp(  0.0,  -0.14, b)
  poseOut.armRBend    = 1
  poseOut.armRDir     = 1
  poseOut.armRScale   = 1.0
  poseOut.armRInFront = (b > 0.25)

  poseOut.scytheRGripX   = nil
  poseOut.scytheRGripY   = nil
  poseOut.scytheRGripRot = nil
  poseOut.scytheLGripX   = nil
  poseOut.scytheLGripY   = nil
  poseOut.scytheLGripRot = nil

  return poseOut
end

-- ============================================================================
-- 6. Auto-Teste Headless Zero-GC (Fases 2 & 3)
-- ============================================================================
local TEST_MODES = { "INTACT", "COLLAPSE", "REASSEMBLE", "SHATTER_DEATH" }
local TEST_PAL_KEYS = { "p1", "p2", "p3", "vuln" }

local TEST_POSE_SCRATCH = {
  vertDX = { 0.0, 0.0, 0.0, 0.0 },
  vertDY = { 0.0, 0.0, 0.0, 0.0 },
  vertAlpha = { 1.0, 1.0, 1.0, 1.0 },
}

local TEST_DEBRIS = { active = true, x = 192.0, y = 192.0, facing = 1, fade = 0.25 }

function M.runUnitTest()
  local lg = love.graphics
  local testC = nil
  local origTri = love.math.triangulate
  local origSetShadow = vg.setShadow
  local origSetLineDash = vg.setLineDash
  local prevC = lg.getCanvas()
  local prevJit = jit and jit.status and jit.status()
  local triCalls = 0
  local shadowCalls = 0
  local dashCalls = 0
  local deltaKb = 0

  local ok, err = pcall(function()
    -- 1. Invariantes estruturais das 42 peças e física pré-calculada
    assert(#M.PIECES == 42, "Expected 42 throne pieces, got " .. tostring(#M.PIECES))
    local backCount, frontCount = 0, 0
    for i = 1, #M.PIECES do
      local pc = M.PIECES[i]
      if pc.layer == "BACK" then
        backCount = backCount + 1
      elseif pc.layer == "FRONT" then
        frontCount = frontCount + 1
      end
      assert(pc.fallDelay >= 0.0 and pc.fallDelay + pc.fallDur <= 1.0, "Invalid collapse window on " .. tostring(pc.id))
      assert(pc.riseDelay >= 0.22 and pc.riseEnd <= 0.72, "Invalid reassemble window on " .. tostring(pc.id))
      assert(pc.landY >= 67.0 and pc.landY <= 78.0, "Invalid landY on " .. tostring(pc.id))
      assert(pc.emergeY >= 68.0 and pc.emergeY <= 82.0, "Invalid emergeY on " .. tostring(pc.id))
    end
    assert(backCount == 34, "Expected 34 BACK pieces, got " .. tostring(backCount))
    assert(frontCount == 8, "Expected 8 FRONT pieces, got " .. tostring(frontCount))

    -- 2. Invariantes da pose sentada IK
    M.evalSeatedPose(TEST_POSE_SCRATCH, nil, 0, true, 1.0, 0.5)
    assert(TEST_POSE_SCRATCH.useLegIK == true, "Expected useLegIK == true")
    assert(TEST_POSE_SCRATCH.kneeBendL == 1 and TEST_POSE_SCRATCH.kneeBendR == -1, "Expected symmetric knee bends (1, -1)")
    assert(abs(TEST_POSE_SCRATCH.pelvisY - 14.5) < 1e-4, "Expected pelvisY == 14.5")
    assert(abs(TEST_POSE_SCRATCH.footLY - 59.0) < 1e-4 and abs(TEST_POSE_SCRATCH.footRY - 59.0) < 1e-4, "Expected footLY/RY == 59.0")

    -- 3. Canvas offscreen + ganchos de auditoria (convexidade, shadow, dash)
    M.clearCache()
    testC = lg.newCanvas(384, 384, { msaa = 0, dpiscale = 1 })
    lg.setCanvas({ testC, stencil = true })

    love.math.triangulate = function(...)
      triCalls = triCalls + 1
      return origTri(...)
    end
    vg.setShadow = function(...)
      shadowCalls = shadowCalls + 1
      return origSetShadow(...)
    end
    vg.setLineDash = function(...)
      dashCalls = dashCalls + 1
      return origSetLineDash(...)
    end

    -- 4. Smoke test dos 4 modos, shadow pass, fissuras, destroços e preservação de vg.getAlpha()
    for mi = 1, #TEST_MODES do
      local mode = TEST_MODES[mi]
      local pal = mats.PALS[TEST_PAL_KEYS[mi]]
      local gr = mats.GRADS[TEST_PAL_KEYS[mi]]
      for sp = 0, 1 do
        local isSh = (sp == 1)
        vg.reset()
        vg.setAlpha(0.73)
        vg.push()
        vg.translate(192, 192)
        vg.scale(BODY_SCALE, BODY_SCALE)
        M.drawBack(nil, 24 + mi, mode, 0.52, 0.35, pal, gr, isSh)
        M.drawFront(nil, 24 + mi, mode, 0.52, 0.35, pal, gr, isSh)
        vg.pop()
        if not isSh then
          M.drawFloorFissures(0.65, 0.85, pal, 24 + mi)
          TEST_DEBRIS.fade = 0.25 + (mi - 1) * 0.20
          M.drawWorldDebris(TEST_DEBRIS, 24 + mi, pal, gr)
        end
        assert(abs(vg.getAlpha() - 0.73) < 1e-4, "vg.getAlpha leaked in mode " .. mode)
      end
    end
    assert(triCalls == 0, "Expected tri=0 during bake smoke test, got " .. tostring(triCalls))
    assert(shadowCalls == 0, "Expected shadow=0 during bake smoke test, got " .. tostring(shadowCalls))
    assert(dashCalls == 0, "Expected dash=0 during bake smoke test, got " .. tostring(dashCalls))

    -- 5. Benchmark Zero-GC estrito (120 frames, GC parado)
    local function runStep(f)
      local pk = TEST_PAL_KEYS[(f % 4) + 1]
      local pal = mats.PALS[pk]
      local gr = mats.GRADS[pk]
      local mode = TEST_MODES[(f % 4) + 1]
      local prog = (f % 100) / 100.0
      local fade = ((f * 3) % 100) / 100.0
      local isSh = (f % 8 == 0)

      M.evalSeatedPose(TEST_POSE_SCRATCH, nil, f, pk == "p3", prog, sin(f * 0.05))
      vg.reset()
      vg.push()
      vg.translate(192, 192)
      vg.scale(BODY_SCALE, BODY_SCALE)
      M.drawBack(nil, f, mode, prog, fade, pal, gr, isSh)
      M.drawFront(nil, f, mode, prog, fade, pal, gr, isSh)
      vg.pop()
      if not isSh then
        vg.push()
        vg.translate(192, 192)
        M.drawFloorFissures(prog, 0.9, pal, f)
        vg.pop()
        TEST_DEBRIS.fade = fade * 0.9
        M.drawWorldDebris(TEST_DEBRIS, f, pal, gr)
      end
    end

    if jit and jit.off then jit.off(); jit.flush() end
    collectgarbage("collect")
    collectgarbage("collect")
    for w = 1, 20 do runStep(w) end

    triCalls = 0
    shadowCalls = 0
    dashCalls = 0
    collectgarbage("stop")
    local memBefore = collectgarbage("count")
    for f = 1, 120 do runStep(20 + f) end
    local memAfter = collectgarbage("count")
    collectgarbage("restart")
    if prevJit and jit and jit.on then jit.on() end

    deltaKb = memAfter - memBefore
    if deltaKb < 0 then deltaKb = 0 end
    assert(triCalls == 0, "Expected tri=0, got " .. tostring(triCalls))
    assert(shadowCalls == 0, "Expected shadow=0, got " .. tostring(shadowCalls))
    assert(dashCalls == 0, "Expected dash=0, got " .. tostring(dashCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
  love.math.triangulate = origTri
  vg.setShadow = origSetShadow
  vg.setLineDash = origSetLineDash
  lg.setCanvas(prevC)
  if testC then testC:release() end

  if not ok then
    print("[UNIT BOSS4 THRONE ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 THRONE ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d dash=%d pieces=42", deltaKb, triCalls, shadowCalls, dashCalls))
  return true
end

return M
