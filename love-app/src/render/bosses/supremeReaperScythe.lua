-- love-app/src/render/bosses/supremeReaperScythe.lua
-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Foice Carmesim Gótica fiel à referência:
--   • Grande lâmina crescente carmesim com vão aberto até a haste, talão chanfrado,
--     barba inferior pontiaguda e sombreamento anime em 3 faixas + brilho especular.
--   • Duas travessas góticas espinhosas + esporão traseiro escuro + contra-lâmina
--     curva carmesim.
--   • Ponteira superior estendida em cruz espinhosa gótica.
--   • Haste segmentada em ferro-ameixa com 4 juntas bulbosas (sem amarrações/anéis dourados).
--   • Colarinho espinhoso + pomo em ponta de lança triangular genuinamente vazada.
-- 100% Zero-GC, estritamente convexa (tri = 0), zero vg.setShadow, zero vg.setLineDash.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.supremeReaperMaterials")

local M = {}

M.BASE_REST_ROT = -0.30
M.BLADE_TIP_X = -117.2
M.BLADE_TIP_Y = -7.8

local sin = math.sin
local cos = math.cos
local atan2 = math.atan2
local floor = math.floor
local max = math.max
local min = math.min
local sqrt = math.sqrt
local abs = math.abs
local PI = math.pi
local TAU = PI * 2

local POLY_TRI   = mats.POLY.TRI
local POLY_QUAD  = mats.POLY.QUAD
local POLY_BLADE = mats.POLY.BLADE_SEG
local POLY_FACET = mats.POLY.CRYSTAL_FACET

local lerp = mats.lerp
local setLin = mats.setLin
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local selectPalette = mats.selectPalette

-- ============================================================================
-- 1. Dados Geométricos Estáticos (empunhadura em (0, 0), haste em x = 0)
--    Todos os polígonos são triângulos ou quads estritamente convexos (tri = 0).
-- ============================================================================
local SHAFT_HW = 2.65
local SHAFT_TOP_Y = -67.2
local SHAFT_BOT_Y = 50.0
local SHAFT_EMBED_BOT_Y = 48.0

-- 4 juntas/nós bulbosos segmentados ao longo da haste (livre na empunhadura em y = 0)
local SHAFT_KNUCKLES = { -40.0, -20.0, 12.0, 34.0 }

-- Ponteira superior gótica estendida (y = -70.0 .. -98.0) com cruz dupla de espinhos
local FINIAL_SPIKES = {
  -- Par superior largo em cruz (y ≈ -88.5, x = ±6.6)
  { { -1.25, -89.8, -6.6, -88.5, -1.35, -86.9 } },
  { {  1.25, -89.8,  6.6, -88.5,  1.35, -86.9 } },
  -- Par inferior menor curvado para baixo (y ≈ -84.0, x = ±3.8)
  { { -1.40, -86.3, -3.8, -83.4, -1.45, -84.5 } },
  { {  1.40, -86.3,  3.8, -83.4,  1.45, -84.5 } },
  -- Micro-golas na base da ponta de lança (y ≈ -91.5)
  { { -0.95, -92.0, -2.5, -90.6, -1.15, -90.1 } },
  { {  0.95, -92.0,  2.5, -90.6,  1.15, -90.1 } },
}

-- Colarinho espinhoso + pomo em ponta de lança triangular genuinamente vazada (y = 48 .. 86.5)
local POMMEL_THORNS = {
  -- 3 pares de espinhos góticos laterais (maior no meio em y ≈ 52 .. 55)
  { -2.9, 49.0, -5.8, 50.6, -3.0, 51.3 },
  {  2.9, 49.0,  5.8, 50.6,  3.0, 51.3 },
  { -3.1, 52.0, -7.8, 54.4, -3.2, 55.4 },
  {  3.1, 52.0,  7.8, 54.4,  3.2, 55.4 },
  { -3.1, 56.4, -6.3, 58.6, -3.0, 59.4 },
  {  3.1, 56.4,  6.3, 58.6,  3.0, 59.4 },
  -- Micro-barbas na transição para a lança
  { -3.6, 60.4, -6.8, 61.5, -3.2, 62.6 },
  {  3.6, 60.4,  6.8, 61.5,  3.2, 62.6 },
}

-- Ponta de lança triangular vazada em 4 polígonos estritamente convexos
-- (vão triangular real: (-2.5, 63.4) - (2.5, 63.4) - (0.0, 77.2))
local POMMEL_SPEAR_PARTS = {
  { pts = { -4.4, 60.6,  4.4, 60.6,  2.5, 63.4, -2.5, 63.4 }, c = "scytheIronMid"  }, -- ponte superior
  { pts = { -4.4, 60.6, -2.5, 63.4,  0.0, 77.2, -2.6, 78.8 }, c = "scytheIronLit"  }, -- haste esquerda iluminada
  { pts = {  4.4, 60.6,  2.6, 78.8,  0.0, 77.2,  2.5, 63.4 }, c = "scytheIronDark" }, -- haste direita sombreada
  { pts = { -2.6, 78.8,  0.0, 77.2,  2.6, 78.8,  0.0, 86.5 }, c = "scytheIronMid"  }, -- ponta sólida inferior
}

-- Espinhos da travessa superior (y ≈ -67.2) e inferior (y ≈ -52.8) + esporão traseiro escuro
local CROSSBAR_THORNS = {
  -- Travessa superior (vão esquerdo entre haste x=-2.65 e talão x=-6.8)
  { -4.2, -68.5, -5.0, -71.0, -5.8, -68.5 },
  { -4.2, -65.9, -5.0, -63.4, -5.8, -65.9 },
  -- Colarinho direito (raiz da contra-lâmina: 2 espinhos superiores + 1 gancho inferior)
  {  2.8, -68.6,  4.8, -72.2,  5.6, -68.6 },
  {  6.4, -68.4,  8.2, -71.4,  9.0, -68.4 },
  {  3.6, -65.8,  5.9, -62.6,  7.1, -65.8 },
  -- Travessa inferior (junção da haste em y ≈ -52.8)
  { -4.4, -54.0, -5.5, -56.6, -6.3, -54.0 },
  { -4.4, -51.5, -5.5, -48.9, -6.3, -51.5 },
  {  2.6, -54.0,  4.9, -56.1,  4.8, -53.2 },
  {  2.5, -51.5,  4.3, -48.6,  5.2, -51.2 },
}

-- Grande lâmina crescente carmesim (12 estações estritamente convexas + ponta (-117.2, -7.8))
-- Proporções e angulação da ponta fiéis 1:1 à imagem de referência.
local MAIN_OUTER = {
  {   -9.2, -72.8 }, -- 1
  {  -18.5, -73.0 }, -- 2
  {  -30.5, -72.6 }, -- 3
  {  -43.5, -71.2 }, -- 4
  {  -56.5, -68.2 }, -- 5
  {  -68.8, -63.0 }, -- 6
  {  -79.8, -56.4 }, -- 7
  {  -89.8, -48.6 }, -- 8
  {  -98.4, -40.2 }, -- 9
  { -105.4, -31.6 }, -- 10
  { -111.4, -22.2 }, -- 11
  { -115.4, -13.4 }, -- 12
}
local MAIN_BEVEL = {
  {   -9.31, -68.32 },
  {  -18.44, -69.04 },
  {  -30.23, -68.86 },
  {  -42.84, -67.59 },
  {  -55.28, -64.84 },
  {  -67.12, -60.12 },
  {  -77.90, -54.10 },
  {  -87.82, -46.99 },
  {  -96.56, -39.17 },
  { -103.94, -30.93 },
  { -110.47, -21.74 },
  { -114.92, -13.16 },
}
local MAIN_CORE = {
  {   -9.66, -54.86 },
  {  -18.27, -58.10 },
  {  -29.53, -59.33 },
  {  -41.29, -59.09 },
  {  -52.63, -57.53 },
  {  -63.73, -54.32 },
  {  -74.36, -49.81 },
  {  -84.41, -44.20 },
  {  -93.63, -37.53 },
  { -101.79, -29.93 },
  { -109.20, -21.10 },
  { -114.31, -12.86 },
}
local MAIN_INNER = {
  {   -9.8, -49.2 },
  {  -18.2, -53.2 },
  {  -29.2, -54.8 },
  {  -40.5, -54.8 },
  {  -51.2, -53.6 },
  {  -61.8, -51.0 },
  {  -72.2, -47.2 },
  {  -82.2, -42.4 },
  {  -91.6, -36.4 },
  { -100.2, -29.2 },
  { -108.2, -20.6 },
  { -113.8, -12.6 },
}
local BLADE_TIP_X, BLADE_TIP_Y = M.BLADE_TIP_X, M.BLADE_TIP_Y

-- Talão chanfrado + canto superior aflorado + barba inferior pontiaguda (estritamente convexos)
local HEEL_TOP_EAR     = { -4.6, -74.6, -9.2, -72.8,  -9.31, -68.32, -6.0, -68.4 }
local HEEL_MID_STRIP   = { -6.0, -68.4, -9.31, -68.32, -9.66, -54.86, -7.4, -56.2 }
local HEEL_LOWER_STRIP = { -7.4, -56.2, -9.66, -54.86, -9.8,  -49.2,  -7.6, -50.8 }
local HEEL_BOT_BEARD   = { -7.6, -50.8, -9.8,  -49.2,  -4.8,  -45.2 }

-- Cores das 3 faixas anime/carmesim da lâmina principal (11 segmentos)
local MAIN_OUTER_COLS = {
  "scytheBladeHi", "scytheBladeHi", "scytheBladeHi", "scytheBladeHi",
  "scytheBladeLit", "scytheBladeLit", "scytheBladeLit",
  "scytheBladeMid", "scytheBladeMid", "scytheBladeDark", "scytheBladeDark",
}
local MAIN_MID_COLS = {
  "scytheBladeLit", "scytheBladeLit", "scytheBladeLit",
  "scytheBladeMid", "scytheBladeMid", "scytheBladeMid",
  "scytheBladeDark", "scytheBladeDark", "scytheBladeDark",
  "scytheBladeDeep", "scytheBladeDeep",
}
local MAIN_INNER_COLS = {
  "scytheBladeDark", "scytheBladeDark", "scytheBladeDark", "scytheBladeDark", "scytheBladeDark",
  "scytheBladeDeep", "scytheBladeDeep", "scytheBladeDeep", "scytheBladeDeep", "scytheBladeDeep", "scytheBladeDeep",
}

-- Contra-lâmina direita em estilete afilado (5 estações + ponta (44.0, -61.0))
local REAR_OUTER = {
  {  9.0, -70.2 },
  { 16.5, -69.5 },
  { 24.5, -67.8 },
  { 32.5, -65.2 },
  { 39.0, -62.9 },
}
local REAR_MID = {
  {  9.17, -67.60 },
  { 16.50, -67.44 },
  { 24.37, -66.29 },
  { 32.29, -64.32 },
  { 38.83, -62.52 },
}
local REAR_INNER = {
  {  9.4, -64.0 },
  { 16.5, -64.6 },
  { 24.2, -64.2 },
  { 32.0, -63.1 },
  { 38.6, -62.0 },
}
local REAR_TIP_X, REAR_TIP_Y = 44.0, -61.0

local REAR_UPPER_COLS = { "scytheBladeHi", "scytheBladeLit", "scytheBladeLit", "scytheBladeMid" }
local REAR_LOWER_COLS = { "scytheBladeMid", "scytheBladeDark", "scytheBladeDark", "scytheBladeDeep" }

-- Mocks pré-alocados (single scythe obrigatório no boomerang)
local GHOST_BOSS    = { scytheAngle = 0, scytheGlow = 0.0, _forceSingleScythe = true }
local SPINNING_BOSS = { scytheAngle = 0, scytheGlow = 0.0, _forceSingleScythe = true }

-- ============================================================================
-- 2. Helpers Internos (Zero-GC, estritamente convexos)
-- ============================================================================
local function writeExpandedQuad(x0, y0, x1, y1, x2, y2, x3, y3, pad, buf)
  if pad <= 0 then
    buf[1], buf[2] = x0, y0
    buf[3], buf[4] = x1, y1
    buf[5], buf[6] = x2, y2
    buf[7], buf[8] = x3, y3
    return
  end
  local cx = (x0 + x1 + x2 + x3) * 0.25
  local cy = (y0 + y1 + y2 + y3) * 0.25
  local vx, vy, d, s

  vx, vy = x0 - cx, y0 - cy; d = sqrt(vx * vx + vy * vy)
  s = (d > 1e-4) and ((d + pad) / d) or 1
  buf[1], buf[2] = cx + vx * s, cy + vy * s

  vx, vy = x1 - cx, y1 - cy; d = sqrt(vx * vx + vy * vy)
  s = (d > 1e-4) and ((d + pad) / d) or 1
  buf[3], buf[4] = cx + vx * s, cy + vy * s

  vx, vy = x2 - cx, y2 - cy; d = sqrt(vx * vx + vy * vy)
  s = (d > 1e-4) and ((d + pad) / d) or 1
  buf[5], buf[6] = cx + vx * s, cy + vy * s

  vx, vy = x3 - cx, y3 - cy; d = sqrt(vx * vx + vy * vy)
  s = (d > 1e-4) and ((d + pad) / d) or 1
  buf[7], buf[8] = cx + vx * s, cy + vy * s
end

local function writeExpandedTri(x0, y0, x1, y1, x2, y2, pad, buf)
  if pad <= 0 then
    buf[1], buf[2] = x0, y0
    buf[3], buf[4] = x1, y1
    buf[5], buf[6] = x2, y2
    return
  end
  local cx = (x0 + x1 + x2) * 0.33333333
  local cy = (y0 + y1 + y2) * 0.33333333
  local vx, vy, d, s

  vx, vy = x0 - cx, y0 - cy; d = sqrt(vx * vx + vy * vy)
  s = (d > 1e-4) and ((d + pad) / d) or 1
  buf[1], buf[2] = cx + vx * s, cy + vy * s

  vx, vy = x1 - cx, y1 - cy; d = sqrt(vx * vx + vy * vy)
  s = (d > 1e-4) and ((d + pad) / d) or 1
  buf[3], buf[4] = cx + vx * s, cy + vy * s

  vx, vy = x2 - cx, y2 - cy; d = sqrt(vx * vx + vy * vy)
  s = (d > 1e-4) and ((d + pad) / d) or 1
  buf[5], buf[6] = cx + vx * s, cy + vy * s
end

local function drawDiamond(cx, cy, rx, ry, fillCol, strokeCol, lw)
  POLY_QUAD[1], POLY_QUAD[2] = cx, cy - ry
  POLY_QUAD[3], POLY_QUAD[4] = cx + rx, cy
  POLY_QUAD[5], POLY_QUAD[6] = cx, cy + ry
  POLY_QUAD[7], POLY_QUAD[8] = cx - rx, cy
  vg.setFillColor(fillCol)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  if strokeCol and lw and lw > 0 then
    vg.setStrokeColor(strokeCol)
    vg.setLineWidth(lw)
    vg.stroke()
  end
end

local function fillTriRaw(x0, y0, x1, y1, x2, y2, fillCol, strokeCol, lw)
  POLY_TRI[1], POLY_TRI[2] = x0, y0
  POLY_TRI[3], POLY_TRI[4] = x1, y1
  POLY_TRI[5], POLY_TRI[6] = x2, y2
  vg.setFillColor(fillCol)
  tracePolyN(POLY_TRI, 6)
  vg.fill()
  if strokeCol and lw and lw > 0 then
    vg.setStrokeColor(strokeCol)
    vg.setLineWidth(lw)
    vg.stroke()
  end
end

-- ============================================================================
-- 3. API de Acoplamento de Pegada & Mão Frontal (Zero-GC)
-- ============================================================================
function M.getGripPosition(e, bob, isDual, collapseProg, isOffhand, frameCount, pose)
  if pose then
    if not isOffhand and pose.scytheRGripX ~= nil then
      return pose.scytheRGripX, pose.scytheRGripY, pose.scytheRGripRot
    elseif isOffhand and pose.scytheLGripX ~= nil then
      return pose.scytheLGripX, pose.scytheLGripY, pose.scytheLGripRot
    end
  end
  local b = bob or 0
  local cp = collapseProg or 0
  local fc = frameCount or 0
  local baseAng = (e and e.scytheAngle) or 0

  if not isDual then
    return mats.SCYTHE_PIVOT_X, mats.SCYTHE_PIVOT_Y + b + cp * 10, M.BASE_REST_ROT + baseAng
  end
  if not isOffhand then
    return mats.DUAL_SCYTHE_PIVOT_X, mats.DUAL_SCYTHE_PIVOT_Y + b + cp * 10, 0.16 + baseAng * 0.6
  end
  return -mats.DUAL_SCYTHE_PIVOT_X, mats.DUAL_SCYTHE_PIVOT_Y + b + cp * 10, -0.16 - baseAng * 0.6 + sin(fc * 0.08) * 0.03
end

function M.getShaftPoint(sx, sy, rot, scale, localY)
  local sc = scale or 1.0
  local r = rot or 0.0
  local d = (localY or 0.0) * sc
  return (sx or 0) - d * sin(r), (sy or 0) + d * cos(r)
end

function M.getBladeTip(sx, sy, rot, scale, outwardFlip)
  local sc = scale or 1.0
  local lx = (outwardFlip and -M.BLADE_TIP_X or M.BLADE_TIP_X) * sc
  local ly = M.BLADE_TIP_Y * sc
  local r = rot or 0.0
  local cr, sr = cos(r), sin(r)
  return (sx or 0) + lx * cr - ly * sr, (sy or 0) + lx * sr + ly * cr
end

function M.getPommelTip(sx, sy, rot, scale)
  return M.getShaftPoint(sx, sy, rot, scale, 86.5)
end

function M.drawGripHandAt(gx, gy, gripRot, shaftHalfW, isOffhand, pal, isShadowPass)
  local usePal = pal or mats.PALS.p1
  vg.push()
  vg.translate(gx or 0, gy or 0)
  if gripRot and gripRot ~= 0 then vg.rotate(gripRot) end
  if isOffhand then vg.scale(-1, 1) end
  mats.drawBoneHandGrip(0, 0, shaftHalfW or 3.15, usePal, isShadowPass == true)
  vg.pop()
end

function M.drawGripHandOverlay(e, bob, isDual, collapseProg, isOffhand, frameCount, pal, isShadowPass, pose)
  local fc = frameCount or 0
  if isShadowPass == nil then isShadowPass = (e and e._isShadowPass) == true end
  if not pal then
    local isVuln = (e and (e.isVulnerable == true or e.actionState == "RECOVERY")) or false
    local isP3 = (e and e.isPhase3) == true
    local isEnraged = (e and e.isEnraged == true) or isP3
    pal = selectPalette(isVuln, isEnraged, isP3)
  end
  local gx, gy, gripRot = M.getGripPosition(e, bob, isDual, collapseProg, isOffhand, fc, pose)
  M.drawGripHandAt(gx, gy, gripRot, isDual and 2.75 or 3.15, isOffhand, pal, isShadowPass)
end

-- ============================================================================
-- 4. Sub-rotinas da Foice Carmesim Gótica (Strictly Convex + Silhouette Ink)
-- ============================================================================
local function drawSegmentedShaft(shaftBotY, pal, gr, isShadowPass)
  -- Haste principal em ferro-ameixa (y = -70 .. shaftBotY, hw = 2.65)
  POLY_QUAD[1], POLY_QUAD[2] = -SHAFT_HW, SHAFT_TOP_Y
  POLY_QUAD[3], POLY_QUAD[4] =  SHAFT_HW, SHAFT_TOP_Y
  POLY_QUAD[5], POLY_QUAD[6] =  SHAFT_HW, shaftBotY
  POLY_QUAD[7], POLY_QUAD[8] = -SHAFT_HW, shaftBotY

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
  else
    vg.setFillGradient(setLin(gr.scytheShaft, -SHAFT_HW, 0, SHAFT_HW, 0))
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setFillGradient(nil)

    -- Realce sutil longitudinal na face esquerda iluminada da haste
    vg.setStrokeColor(pal.scytheShaftHi, 0.55)
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.moveTo(-SHAFT_HW + 0.90, SHAFT_TOP_Y + 2.0)
    vg.lineTo(-SHAFT_HW + 0.90, shaftBotY - 1.5)
    vg.stroke()

    vg.setStrokeColor(pal.scytheInk)
    vg.setLineWidth(1.30)
    tracePolyN(POLY_QUAD, 8)
    vg.stroke()
  end

  -- 4 juntas bulbosas segmentadas (3 quads convexos por junta: 2.65 -> 3.65 -> 2.65)
  for i = 1, #SHAFT_KNUCKLES do
    local ky = SHAFT_KNUCKLES[i]
    if ky + 3.0 <= shaftBotY then
      local kw0 = SHAFT_HW + 0.05
      local kw1 = 3.70
      local colFill = isShadowPass and pal.ink or nil

      -- Faixa superior (alarga de kw0 para kw1)
      POLY_QUAD[1], POLY_QUAD[2] = -kw0, ky - 2.9
      POLY_QUAD[3], POLY_QUAD[4] =  kw0, ky - 2.9
      POLY_QUAD[5], POLY_QUAD[6] =  kw1, ky - 0.9
      POLY_QUAD[7], POLY_QUAD[8] = -kw1, ky - 0.9
      if isShadowPass then
        vg.setFillColor(colFill); tracePolyN(POLY_QUAD, 8); vg.fill()
      else
        vg.setFillGradient(setLin(gr.scytheShaft, -kw1, ky, kw1, ky))
        tracePolyN(POLY_QUAD, 8); vg.fill()
        vg.setFillGradient(nil)
      end

      -- Anel central bulboso
      POLY_QUAD[1], POLY_QUAD[2] = -kw1, ky - 0.95
      POLY_QUAD[3], POLY_QUAD[4] =  kw1, ky - 0.95
      POLY_QUAD[5], POLY_QUAD[6] =  kw1, ky + 0.95
      POLY_QUAD[7], POLY_QUAD[8] = -kw1, ky + 0.95
      if isShadowPass then
        vg.setFillColor(colFill); tracePolyN(POLY_QUAD, 8); vg.fill()
      else
        vg.setFillGradient(setLin(gr.scytheShaft, -kw1, ky, kw1, ky))
        tracePolyN(POLY_QUAD, 8); vg.fill()
        vg.setFillGradient(nil)
      end

      -- Faixa inferior (estreita de kw1 para kw0)
      POLY_QUAD[1], POLY_QUAD[2] = -kw1, ky + 0.9
      POLY_QUAD[3], POLY_QUAD[4] =  kw1, ky + 0.9
      POLY_QUAD[5], POLY_QUAD[6] =  kw0, ky + 2.9
      POLY_QUAD[7], POLY_QUAD[8] = -kw0, ky + 2.9
      if isShadowPass then
        vg.setFillColor(colFill); tracePolyN(POLY_QUAD, 8); vg.fill()
      else
        vg.setFillGradient(setLin(gr.scytheShaft, -kw1, ky, kw1, ky))
        tracePolyN(POLY_QUAD, 8); vg.fill()
        vg.setFillGradient(nil)

        -- Contorno externo unificado da junta + vinco transversal discreto
        vg.setStrokeColor(pal.scytheInk)
        vg.setLineWidth(1.10)
        vg.beginPath()
        vg.moveTo(-kw0, ky - 2.9); vg.lineTo(-kw1, ky - 0.9); vg.lineTo(-kw1, ky + 0.9); vg.lineTo(-kw0, ky + 2.9)
        vg.moveTo( kw0, ky - 2.9); vg.lineTo( kw1, ky - 0.9); vg.lineTo( kw1, ky + 0.9); vg.lineTo( kw0, ky + 2.9)
        vg.stroke()

        vg.setStrokeColor(pal.scytheShaftHi, 0.58)
        vg.setLineWidth(0.65)
        vg.beginPath()
        vg.moveTo(-kw1 + 1.0, ky - 0.85)
        vg.lineTo( 0.4,       ky - 0.85)
        vg.stroke()

        vg.setStrokeColor(pal.scytheInk, 0.65)
        vg.setLineWidth(0.75)
        vg.beginPath()
        vg.moveTo(-kw1 + 0.5, ky + 0.75)
        vg.lineTo( kw1 - 0.5, ky + 0.75)
        vg.stroke()
      end
    end
  end
end

local function drawTopFinialSpire(pal, gr, isShadowPass)
  -- Haste superior afunilada (y = -67.2 .. -90.5) + ponta de lança (-90.5 .. -98.0)
  POLY_QUAD[1], POLY_QUAD[2] = -2.25, -67.2
  POLY_QUAD[3], POLY_QUAD[4] =  2.25, -67.2
  POLY_QUAD[5], POLY_QUAD[6] =  1.20, -90.5
  POLY_QUAD[7], POLY_QUAD[8] = -1.20, -90.5

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8); vg.fill()
    fillTriRaw(-1.35, -90.5, 0.0, -98.0, 1.35, -90.5, pal.ink, nil, 0)
    for i = 1, #FINIAL_SPIKES do
      local p = FINIAL_SPIKES[i][1]
      fillTriRaw(p[1], p[2], p[3], p[4], p[5], p[6], pal.ink, nil, 0)
    end
    return
  end

  vg.setFillGradient(setLin(gr.scytheIron, -2.25, -80.0, 2.25, -80.0))
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.scytheInk)
  vg.setLineWidth(1.15)
  vg.stroke()

  -- Espinhos em cruz gótica
  for i = 1, #FINIAL_SPIKES do
    local p = FINIAL_SPIKES[i][1]
    fillTriRaw(p[1], p[2], p[3], p[4], p[5], p[6], (i % 2 == 1) and pal.scytheIronLit or pal.scytheIronMid, pal.scytheInk, 1.0)
  end

  -- Ponta de lança superior (facetada em 2 triângulos convexos)
  fillTriRaw(-1.45, -90.2, 0.0, -98.0, 0.0, -89.8, pal.scytheIronLit, nil, 0)
  fillTriRaw( 0.0,  -89.8, 0.0, -98.0, 1.45, -90.2, pal.scytheIronDark, nil, 0)
  vg.setStrokeColor(pal.scytheInk)
  vg.setLineWidth(1.15)
  vg.beginPath()
  vg.moveTo(-1.45, -90.2); vg.lineTo(0.0, -98.0); vg.lineTo(1.45, -90.2)
  vg.stroke()

  -- Realce fino esquerdo na agulha superior
  vg.setStrokeColor(pal.scytheShaftHi, 0.65)
  vg.setLineWidth(0.60)
  vg.beginPath()
  vg.moveTo(-0.85, -72.0); vg.lineTo(-0.55, -89.5)
  vg.stroke()
end

local function drawHollowSpearPommel(pal, gr, isShadowPass)
  -- Colarinho metálico escuro alargando (y = 48.0 .. 61.5)
  POLY_QUAD[1], POLY_QUAD[2] = -2.8, 48.0
  POLY_QUAD[3], POLY_QUAD[4] =  2.8, 48.0
  POLY_QUAD[5], POLY_QUAD[6] =  4.2, 61.4
  POLY_QUAD[7], POLY_QUAD[8] = -4.2, 61.4

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8); vg.fill()
    for i = 1, #POMMEL_THORNS do
      local t = POMMEL_THORNS[i]
      fillTriRaw(t[1], t[2], t[3], t[4], t[5], t[6], pal.ink, nil, 0)
    end
    for i = 1, #POMMEL_SPEAR_PARTS do
      local p = POMMEL_SPEAR_PARTS[i].pts
      POLY_QUAD[1], POLY_QUAD[2] = p[1], p[2]
      POLY_QUAD[3], POLY_QUAD[4] = p[3], p[4]
      POLY_QUAD[5], POLY_QUAD[6] = p[5], p[6]
      POLY_QUAD[7], POLY_QUAD[8] = p[7], p[8]
      tracePolyN(POLY_QUAD, 8); vg.fill()
    end
    return
  end

  -- 3 pares de espinhos góticos laterais + micro-barbas
  for i = 1, #POMMEL_THORNS do
    local t = POMMEL_THORNS[i]
    fillTriRaw(t[1], t[2], t[3], t[4], t[5], t[6], (i % 2 == 1) and pal.scytheIronLit or pal.scytheIronDark, pal.scytheInk, 1.0)
  end

  -- Colarinho central
  vg.setFillGradient(setLin(gr.scytheIron, -4.2, 54.0, 4.2, 54.0))
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.scytheInk)
  vg.setLineWidth(1.25)
  vg.stroke()

  -- Ponta de lança triangular genuinamente vazada (4 quads convexos)
  for i = 1, #POMMEL_SPEAR_PARTS do
    local part = POMMEL_SPEAR_PARTS[i]
    local p = part.pts
    POLY_QUAD[1], POLY_QUAD[2] = p[1], p[2]
    POLY_QUAD[3], POLY_QUAD[4] = p[3], p[4]
    POLY_QUAD[5], POLY_QUAD[6] = p[5], p[6]
    POLY_QUAD[7], POLY_QUAD[8] = p[7], p[8]
    vg.setFillColor(pal[part.c])
    tracePolyN(POLY_QUAD, 8); vg.fill()
  end

  -- Realce metálico na haste esquerda da ponta vazada
  vg.setStrokeColor(pal.scytheShaftHi, 0.55)
  vg.setLineWidth(0.70)
  vg.beginPath()
  vg.moveTo(-3.4, 62.0); vg.lineTo(-1.8, 78.0)
  vg.stroke()

  -- Contorno externo + contorno interno do vão triangular vazado
  vg.setStrokeColor(pal.scytheInk)
  vg.setLineWidth(1.25)
  vg.beginPath()
  vg.moveTo(-4.4, 60.6); vg.lineTo(4.4, 60.6); vg.lineTo(2.6, 78.8); vg.lineTo(0.0, 86.5); vg.lineTo(-2.6, 78.8)
  vg.closePath()
  vg.stroke()

  vg.setLineWidth(1.10)
  vg.beginPath()
  vg.moveTo(-2.5, 63.4); vg.lineTo(2.5, 63.4); vg.lineTo(0.0, 77.2)
  vg.closePath()
  vg.stroke()
end

local function drawGothicCrossbarsAndSpur(pal, gr, isShadowPass)
  if isShadowPass then
    vg.setFillColor(pal.ink)
    -- Travessa superior (y = -68.6 .. -65.8)
    POLY_QUAD[1], POLY_QUAD[2] = -6.8, -68.6
    POLY_QUAD[3], POLY_QUAD[4] = 10.2, -68.6
    POLY_QUAD[5], POLY_QUAD[6] = 10.2, -65.8
    POLY_QUAD[7], POLY_QUAD[8] = -6.8, -65.8
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- Travessa inferior (y = -54.1 .. -51.4)
    POLY_QUAD[1], POLY_QUAD[2] = -7.8, -54.1
    POLY_QUAD[3], POLY_QUAD[4] =  4.8, -54.1
    POLY_QUAD[5], POLY_QUAD[6] =  4.4, -51.4
    POLY_QUAD[7], POLY_QUAD[8] = -7.8, -51.4
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- Esporão traseiro reto e fino até (19.5, -51.0)
    fillTriRaw(4.0, -54.0, 19.5, -51.0, 3.6, -51.4, pal.ink, nil, 0)

    for i = 1, #CROSSBAR_THORNS do
      local t = CROSSBAR_THORNS[i]
      fillTriRaw(t[1], t[2], t[3], t[4], t[5], t[6], pal.ink, nil, 0)
    end
    return
  end

  -- 1. Espinhos góticos das travessas
  for i = 1, #CROSSBAR_THORNS do
    local t = CROSSBAR_THORNS[i]
    fillTriRaw(t[1], t[2], t[3], t[4], t[5], t[6], (i % 2 == 1) and pal.scytheIronLit or pal.scytheIronMid, pal.scytheInk, 1.0)
  end

  -- 2. Esporão traseiro direito escuro reto e fino (facetado em 2 triângulos convexos)
  fillTriRaw(4.0, -54.0, 19.5, -51.0, 3.8, -52.7, pal.scytheIronLit, nil, 0)
  fillTriRaw(3.8, -52.7, 19.5, -51.0, 3.6, -51.4, pal.scytheIronDark, nil, 0)
  vg.setStrokeColor(pal.scytheInk)
  vg.setLineWidth(1.10)
  vg.beginPath()
  vg.moveTo(4.0, -54.0); vg.lineTo(19.5, -51.0); vg.lineTo(3.6, -51.4)
  vg.stroke()

  -- 3. Travessa superior (ponte do vão esquerdo + colarinho direito)
  POLY_QUAD[1], POLY_QUAD[2] = -6.8, -68.6
  POLY_QUAD[3], POLY_QUAD[4] = 10.2, -68.6
  POLY_QUAD[5], POLY_QUAD[6] = 10.2, -65.8
  POLY_QUAD[7], POLY_QUAD[8] = -6.8, -65.8
  vg.setFillGradient(setLin(gr.scytheIron, 0, -68.6, 0, -65.8))
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.scytheInk)
  vg.setLineWidth(1.15)
  vg.stroke()

  -- 4. Travessa inferior (ponte do vão esquerdo + base do esporão)
  POLY_QUAD[1], POLY_QUAD[2] = -7.8, -54.1
  POLY_QUAD[3], POLY_QUAD[4] =  4.8, -54.1
  POLY_QUAD[5], POLY_QUAD[6] =  4.4, -51.4
  POLY_QUAD[7], POLY_QUAD[8] = -7.8, -51.4
  vg.setFillGradient(setLin(gr.scytheIron, 0, -54.1, 0, -51.4))
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.scytheInk)
  vg.setLineWidth(1.15)
  vg.stroke()

  -- Nós de acoplamento discretos onde as travessas cruzam a haste
  vg.setFillColor(pal.scytheIronMid)
  POLY_QUAD[1], POLY_QUAD[2] = -3.2, -69.1
  POLY_QUAD[3], POLY_QUAD[4] =  3.2, -69.1
  POLY_QUAD[5], POLY_QUAD[6] =  3.2, -65.2
  POLY_QUAD[7], POLY_QUAD[8] = -3.2, -65.2
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.setStrokeColor(pal.scytheInk); vg.setLineWidth(1.10); vg.stroke()

  POLY_QUAD[1], POLY_QUAD[2] = -3.2, -54.6
  POLY_QUAD[3], POLY_QUAD[4] =  3.2, -54.6
  POLY_QUAD[5], POLY_QUAD[6] =  3.2, -50.8
  POLY_QUAD[7], POLY_QUAD[8] = -3.2, -50.8
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.setStrokeColor(pal.scytheInk); vg.setLineWidth(1.10); vg.stroke()
end

local function drawRearCrimsonBlade(pal, isVuln, isEnraged, isP3, isShadowPass)
  local pad = isShadowPass and 0.12 or 0.28

  -- Colarinho metálico escuro na raiz da contra-lâmina
  if isShadowPass then
    vg.setFillColor(pal.ink)
    for i = 1, 4 do
      local o0, o1 = REAR_OUTER[i], REAR_OUTER[i + 1]
      local e0, e1 = REAR_INNER[i], REAR_INNER[i + 1]
      writeExpandedQuad(o0[1], o0[2], o1[1], o1[2], e1[1], e1[2], e0[1], e0[2], pad, POLY_FACET)
      tracePolyN(POLY_FACET, 8); vg.fill()
    end
    writeExpandedTri(
      REAR_OUTER[5][1], REAR_OUTER[5][2],
      REAR_TIP_X, REAR_TIP_Y,
      REAR_INNER[5][1], REAR_INNER[5][2],
      0.0, POLY_TRI
    )
    tracePolyN(POLY_TRI, 6); vg.fill()
    return
  end

  -- 2 faixas convexas: bisel superior luminoso + corpo inferior rubi escuro
  for i = 1, 4 do
    local o0, o1 = REAR_OUTER[i], REAR_OUTER[i + 1]
    local m0, m1 = REAR_MID[i], REAR_MID[i + 1]
    local e0, e1 = REAR_INNER[i], REAR_INNER[i + 1]

    vg.setFillColor(pal[REAR_UPPER_COLS[i]])
    writeExpandedQuad(o0[1], o0[2], o1[1], o1[2], m1[1], m1[2], m0[1], m0[2], pad, POLY_FACET)
    tracePolyN(POLY_FACET, 8); vg.fill()

    vg.setFillColor(pal[REAR_LOWER_COLS[i]])
    writeExpandedQuad(m0[1], m0[2], m1[1], m1[2], e1[1], e1[2], e0[1], e0[2], pad, POLY_FACET)
    tracePolyN(POLY_FACET, 8); vg.fill()
  end

  -- Ponta afilada da contra-lâmina
  vg.setFillColor(pal.scytheBladeMid)
  writeExpandedTri(
    REAR_OUTER[5][1], REAR_OUTER[5][2],
    REAR_TIP_X, REAR_TIP_Y,
    REAR_MID[5][1], REAR_MID[5][2],
    0.0, POLY_TRI
  )
  tracePolyN(POLY_TRI, 6); vg.fill()

  vg.setFillColor(pal.scytheBladeDeep)
  writeExpandedTri(
    REAR_MID[5][1], REAR_MID[5][2],
    REAR_TIP_X, REAR_TIP_Y,
    REAR_INNER[5][1], REAR_INNER[5][2],
    0.0, POLY_TRI
  )
  tracePolyN(POLY_TRI, 6); vg.fill()

  -- Filete especular vítreo na crista superior (exceto Vuln)
  if not isVuln then
    vg.setStrokeColor(pal.scytheBladeGlint, 0.72)
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.moveTo(REAR_MID[1][1] + 0.8, REAR_MID[1][2] - 0.5)
    vg.lineTo(REAR_MID[2][1], REAR_MID[2][2] - 0.3)
    vg.lineTo(REAR_MID[3][1], REAR_MID[3][2] - 0.2)
    vg.lineTo(REAR_MID[4][1], REAR_MID[4][2])
    vg.stroke()
  end

  -- Filete desperto arterial na contra-lâmina (P2/P3)
  if (isEnraged or isP3) and not isVuln then
    vg.setStrokeColor(pal.bladeAwakeEdge, 0.72)
    vg.setLineWidth(1.05)
    vg.beginPath()
    vg.moveTo(REAR_INNER[1][1], REAR_INNER[1][2])
    for i = 2, 5 do vg.lineTo(REAR_INNER[i][1], REAR_INNER[i][2]) end
    vg.lineTo(REAR_TIP_X, REAR_TIP_Y)
    vg.stroke()
  end

  -- Colarinho escuro na transição com a travessa
  POLY_QUAD[1], POLY_QUAD[2] =  8.0, -70.4
  POLY_QUAD[3], POLY_QUAD[4] = 10.2, -70.2
  POLY_QUAD[5], POLY_QUAD[6] = 10.6, -63.8
  POLY_QUAD[7], POLY_QUAD[8] =  8.4, -64.0
  vg.setFillColor(pal.scytheIronMid)
  tracePolyN(POLY_QUAD, 8); vg.fill()
  vg.setStrokeColor(pal.scytheInk); vg.setLineWidth(1.10); vg.stroke()

  -- Contorno externo unificado
  vg.setStrokeColor(pal.scytheInk)
  vg.setLineWidth(1.30)
  vg.beginPath()
  vg.moveTo(REAR_OUTER[1][1], REAR_OUTER[1][2])
  for i = 2, 5 do vg.lineTo(REAR_OUTER[i][1], REAR_OUTER[i][2]) end
  vg.lineTo(REAR_TIP_X, REAR_TIP_Y)
  for i = 5, 1, -1 do vg.lineTo(REAR_INNER[i][1], REAR_INNER[i][2]) end
  vg.stroke()
end

local function drawMainCrimsonBlade(pal, isVuln, isEnraged, isP3, isShadowPass, fc)
  local pad = isShadowPass and 0.14 or 0.28

  -- 1. Talão aflorado superior, faixa reta do talão e barba inferior pontiaguda
  if isShadowPass then
    vg.setFillColor(pal.ink)
    writeExpandedQuad(
      HEEL_TOP_EAR[1], HEEL_TOP_EAR[2], HEEL_TOP_EAR[3], HEEL_TOP_EAR[4],
      HEEL_TOP_EAR[5], HEEL_TOP_EAR[6], HEEL_TOP_EAR[7], HEEL_TOP_EAR[8],
      pad, POLY_BLADE
    )
    tracePolyN(POLY_BLADE, 8); vg.fill()
    writeExpandedQuad(
      HEEL_MID_STRIP[1], HEEL_MID_STRIP[2], HEEL_MID_STRIP[3], HEEL_MID_STRIP[4],
      HEEL_MID_STRIP[5], HEEL_MID_STRIP[6], HEEL_MID_STRIP[7], HEEL_MID_STRIP[8],
      pad, POLY_BLADE
    )
    tracePolyN(POLY_BLADE, 8); vg.fill()
    writeExpandedQuad(
      HEEL_LOWER_STRIP[1], HEEL_LOWER_STRIP[2], HEEL_LOWER_STRIP[3], HEEL_LOWER_STRIP[4],
      HEEL_LOWER_STRIP[5], HEEL_LOWER_STRIP[6], HEEL_LOWER_STRIP[7], HEEL_LOWER_STRIP[8],
      pad, POLY_BLADE
    )
    tracePolyN(POLY_BLADE, 8); vg.fill()
    writeExpandedTri(
      HEEL_BOT_BEARD[1], HEEL_BOT_BEARD[2], HEEL_BOT_BEARD[3], HEEL_BOT_BEARD[4],
      HEEL_BOT_BEARD[5], HEEL_BOT_BEARD[6],
      0.0, POLY_TRI
    )
    tracePolyN(POLY_TRI, 6); vg.fill()

    for i = 1, 11 do
      local o0, o1 = MAIN_OUTER[i], MAIN_OUTER[i + 1]
      local e0, e1 = MAIN_INNER[i], MAIN_INNER[i + 1]
      writeExpandedQuad(o0[1], o0[2], o1[1], o1[2], e1[1], e1[2], e0[1], e0[2], pad, POLY_BLADE)
      tracePolyN(POLY_BLADE, 8); vg.fill()
    end
    writeExpandedTri(
      MAIN_OUTER[12][1], MAIN_OUTER[12][2],
      BLADE_TIP_X, BLADE_TIP_Y,
      MAIN_INNER[12][1], MAIN_INNER[12][2],
      0.0, POLY_TRI
    )
    tracePolyN(POLY_TRI, 6); vg.fill()
    return
  end

  -- 2. Corpo da lâmina em 3 faixas convexas anime/carmesim (bisel dorsal + corpo rubi + fio escuro)
  for i = 1, 11 do
    local o0, o1 = MAIN_OUTER[i], MAIN_OUTER[i + 1]
    local b0, b1 = MAIN_BEVEL[i], MAIN_BEVEL[i + 1]
    local c0, c1 = MAIN_CORE[i],  MAIN_CORE[i + 1]
    local e0, e1 = MAIN_INNER[i], MAIN_INNER[i + 1]

    vg.setFillColor(pal[MAIN_OUTER_COLS[i]])
    writeExpandedQuad(o0[1], o0[2], o1[1], o1[2], b1[1], b1[2], b0[1], b0[2], pad, POLY_BLADE)
    tracePolyN(POLY_BLADE, 8); vg.fill()

    vg.setFillColor(pal[MAIN_MID_COLS[i]])
    writeExpandedQuad(b0[1], b0[2], b1[1], b1[2], c1[1], c1[2], c0[1], c0[2], pad, POLY_FACET)
    tracePolyN(POLY_FACET, 8); vg.fill()

    vg.setFillColor(pal[MAIN_INNER_COLS[i]])
    writeExpandedQuad(c0[1], c0[2], c1[1], c1[2], e1[1], e1[2], e0[1], e0[2], pad, POLY_FACET)
    tracePolyN(POLY_FACET, 8); vg.fill()
  end

  -- Ponta em agulha dividida em 2 triângulos convexos (superior carmesim, inferior sangue escuro)
  vg.setFillColor(pal.scytheBladeMid)
  writeExpandedTri(
    MAIN_OUTER[12][1], MAIN_OUTER[12][2],
    BLADE_TIP_X, BLADE_TIP_Y,
    MAIN_CORE[12][1], MAIN_CORE[12][2],
    0.0, POLY_TRI
  )
  tracePolyN(POLY_TRI, 6); vg.fill()

  vg.setFillColor(pal.scytheBladeDeep)
  writeExpandedTri(
    MAIN_CORE[12][1], MAIN_CORE[12][2],
    BLADE_TIP_X, BLADE_TIP_Y,
    MAIN_INNER[12][1], MAIN_INNER[12][2],
    0.0, POLY_TRI
  )
  tracePolyN(POLY_TRI, 6); vg.fill()

  -- 3. Talão vertical chanfrado + canto superior direito aflorado + barba inferior
  vg.setFillColor(pal.scytheBladeHi)
  writeExpandedQuad(
    HEEL_TOP_EAR[1], HEEL_TOP_EAR[2], HEEL_TOP_EAR[3], HEEL_TOP_EAR[4],
    HEEL_TOP_EAR[5], HEEL_TOP_EAR[6], HEEL_TOP_EAR[7], HEEL_TOP_EAR[8],
    pad, POLY_BLADE
  )
  tracePolyN(POLY_BLADE, 8); vg.fill()

  vg.setFillColor(pal.scytheBladeHi)
  writeExpandedQuad(
    HEEL_MID_STRIP[1], HEEL_MID_STRIP[2], HEEL_MID_STRIP[3], HEEL_MID_STRIP[4],
    HEEL_MID_STRIP[5], HEEL_MID_STRIP[6], HEEL_MID_STRIP[7], HEEL_MID_STRIP[8],
    pad, POLY_BLADE
  )
  tracePolyN(POLY_BLADE, 8); vg.fill()

  vg.setFillColor(pal.scytheBladeLit)
  writeExpandedQuad(
    HEEL_LOWER_STRIP[1], HEEL_LOWER_STRIP[2], HEEL_LOWER_STRIP[3], HEEL_LOWER_STRIP[4],
    HEEL_LOWER_STRIP[5], HEEL_LOWER_STRIP[6], HEEL_LOWER_STRIP[7], HEEL_LOWER_STRIP[8],
    pad, POLY_BLADE
  )
  tracePolyN(POLY_BLADE, 8); vg.fill()

  vg.setFillColor(pal.scytheBladeDark)
  writeExpandedTri(
    HEEL_BOT_BEARD[1], HEEL_BOT_BEARD[2], HEEL_BOT_BEARD[3], HEEL_BOT_BEARD[4],
    HEEL_BOT_BEARD[5], HEEL_BOT_BEARD[6],
    0.0, POLY_TRI
  )
  tracePolyN(POLY_TRI, 6); vg.fill()

  -- 4. Brilho especular anime/vítreo ao longo do bisel dorsal e da borda reta do talão
  if not isVuln then
    vg.setStrokeColor(pal.scytheBladeGlint, 0.86)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(MAIN_BEVEL[1][1] + 0.4, MAIN_BEVEL[1][2] - 0.4)
    for i = 2, 7 do
      vg.lineTo(MAIN_BEVEL[i][1], MAIN_BEVEL[i][2])
    end
    vg.stroke()

    -- Filete especular fino acompanhando o chanfro vertical do talão
    vg.setStrokeColor(pal.scytheBladeGlint, 0.78)
    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.moveTo(-5.6, -73.6)
    vg.lineTo(-6.6, -68.4)
    vg.lineTo(-8.0, -56.5)
    vg.lineTo(-8.0, -51.4)
    vg.stroke()

    -- Linha sutil marcando a dobra entre bisel e corpo rubi
    vg.setStrokeColor(pal.scytheBladeDeep, 0.42)
    vg.setLineWidth(0.70)
    vg.beginPath()
    vg.moveTo(MAIN_CORE[1][1], MAIN_CORE[1][2])
    for i = 2, 11 do
      vg.lineTo(MAIN_CORE[i][1], MAIN_CORE[i][2])
    end
    vg.lineTo(BLADE_TIP_X + 2.5, BLADE_TIP_Y - 1.5)
    vg.stroke()
  end

  -- 4b. Gume desperto arterial + 3 micro-cinzas/gotículas de véu na ponta (P2/P3)
  if (isEnraged or isP3) and not isVuln then
    local pulse = 0.5 + 0.5 * sin((fc or 0) * 0.14)
    vg.beginPath()
    vg.moveTo(MAIN_INNER[1][1], MAIN_INNER[1][2])
    for i = 2, 12 do
      vg.lineTo(MAIN_INNER[i][1], MAIN_INNER[i][2])
    end
    vg.lineTo(BLADE_TIP_X, BLADE_TIP_Y)

    vg.setStrokeColor(pal.bladeAwakeEdge, 0.42 + 0.16 * pulse)
    vg.setLineWidth(1.45)
    vg.stroke()
    vg.setStrokeColor(pal.scytheBladeGlint, 0.78 + 0.18 * pulse)
    vg.setLineWidth(0.60)
    vg.stroke()

    local f = fc or 0
    for k = 0, 2 do
      local u = (f * 0.022 + k * 0.333) % 1.0
      local fade = sin(u * PI)
      if fade > 0.05 then
        local dx = BLADE_TIP_X + (k - 1) * 2.2 - u * 4.5
        local dy = BLADE_TIP_Y + u * (15.0 + k * 3.5)
        local sz = (1.35 + (1.0 - u) * 1.15)
        local col = (k % 2 == 0) and pal.bladeAwakeEdge or pal.veilCore
        local prevA = vg.getAlpha()
        vg.setAlpha(prevA * fade * 0.88)
        drawDiamond(dx, dy, sz * 0.65, sz * 1.35, col, nil, 0)
        vg.setAlpha(prevA)
      end
    end
  end

  -- 5. Contorno unificado em pal.scytheInk (zero stroke em emendas internas)
  vg.setStrokeColor(pal.scytheInk)
  vg.setLineWidth(1.45)
  vg.beginPath()
  vg.moveTo(HEEL_TOP_EAR[1], HEEL_TOP_EAR[2])
  vg.lineTo(MAIN_OUTER[1][1], MAIN_OUTER[1][2])
  for i = 2, 12 do
    vg.lineTo(MAIN_OUTER[i][1], MAIN_OUTER[i][2])
  end
  vg.lineTo(BLADE_TIP_X, BLADE_TIP_Y)
  for i = 12, 1, -1 do
    vg.lineTo(MAIN_INNER[i][1], MAIN_INNER[i][2])
  end
  vg.lineTo(HEEL_BOT_BEARD[5], HEEL_BOT_BEARD[6])
  vg.lineTo(HEEL_LOWER_STRIP[7], HEEL_LOWER_STRIP[8])
  vg.lineTo(HEEL_MID_STRIP[7], HEEL_MID_STRIP[8])
  vg.lineTo(HEEL_TOP_EAR[7], HEEL_TOP_EAR[8])
  vg.closePath()
  vg.stroke()
end

local function drawScytheModel(isEmbedded, isVuln, isEnraged, isP3, isShadowPass, outwardFlip, fc)
  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
  local shaftBotY = isEmbedded and SHAFT_EMBED_BOT_Y or SHAFT_BOT_Y

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")
  if outwardFlip then
    vg.scale(-1, 1)
  end

  -- Ordem: haste segmentada → ponteira superior → pomo vazado → travessas/esporão → contra-lâmina → lâmina principal
  drawSegmentedShaft(shaftBotY, pal, gr, isShadowPass)
  drawTopFinialSpire(pal, gr, isShadowPass)
  if not isEmbedded then
    drawHollowSpearPommel(pal, gr, isShadowPass)
  end
  drawGothicCrossbarsAndSpur(pal, gr, isShadowPass)
  drawRearCrimsonBlade(pal, isVuln, isEnraged, isP3, isShadowPass)
  drawMainCrimsonBlade(pal, isVuln, isEnraged, isP3, isShadowPass, fc)

  vg.pop()
end

-- ============================================================================
-- 5. API Pública de Renderização das Foices & Chamas Desarmadas
-- ============================================================================
function M.drawFreeScythe(x, y, rot, scale, isEmbedded, isVuln, isEnraged, isP3, isShadowPass, outwardFlip, fc)
  local sc = scale or 1.0
  vg.push()
  vg.translate(x or 0, y or 0)
  if rot and rot ~= 0 then vg.rotate(rot) end
  if sc ~= 1.0 then vg.scale(sc, sc) end
  drawScytheModel(isEmbedded == true, isVuln == true, isEnraged == true, isP3 == true, isShadowPass == true, outwardFlip == true, fc or 0)
  vg.pop()
end

function M.drawOrnateScythe(e, bob, isVuln, isEnraged, collapseProg, frameCount, isP3, isShadowPass, pose)
  local fc = frameCount or (e and e.clothWavePhase and floor(e.clothWavePhase * 30)) or 0
  if isP3 == nil then isP3 = (e and e.isPhase3) == true end
  if isShadowPass == nil then isShadowPass = (e and e._isShadowPass) == true end
  local isDual = (e and (e.hasDualScythes or isP3)) and not (e and e._forceSingleScythe)
  local gx, gy, gripRot = M.getGripPosition(e, bob, isDual, collapseProg, false, fc, pose)

  vg.push()
  vg.translate(gx, gy)
  vg.rotate(gripRot)
  if isDual then vg.scale(0.86, 0.86) end
  drawScytheModel((e and e._isEmbedded) == true, isVuln, isEnraged, isP3, isShadowPass, isDual, fc)
  vg.pop()
end

function M.drawOffhandScythe(e, bob, isVuln, isEnraged, collapseProg, frameCount, isP3, isShadowPass, pose)
  local fc = frameCount or 0
  if isP3 == nil then isP3 = (e and e.isPhase3) == true end
  if isShadowPass == nil then isShadowPass = (e and e._isShadowPass) == true end
  local gx, gy, gripRot = M.getGripPosition(e, bob, true, collapseProg, true, fc, pose)

  vg.push()
  vg.translate(gx, gy)
  vg.rotate(gripRot)
  vg.scale(0.86, 0.86)
  drawScytheModel((e and e._isEmbedded) == true, isVuln, isEnraged or isP3, isP3, isShadowPass, false, fc)
  vg.pop()
end

function M.drawBoomerangScythe(e, frameCount)
  local S = e and e.boomerangScythe
  if not S or not S.active then return end
  local fc = frameCount or 0
  local r = S.radius or 34
  local isP3 = (e and e.isPhase3) == true
  local isEnraged = (e and e.isEnraged) == true or isP3
  local pal, gr = selectPalette(false, isEnraged, isP3)
  local scale = 0.62
  local pivX = mats.SCYTHE_PIVOT_X * scale
  local pivY = mats.SCYTHE_PIVOT_Y * scale

  vg.push()
  vg.translate(S.x or 0, S.y or 0)

  -- 1. Névoa sombria de arraste sob a foice giratória (zero neon)
  vg.setBlendMode("alpha")
  vg.setFillGradient(setRad(gr.mistPlume, 0, 0, 4, 0, 0, r * 1.15))
  vg.fillCircle(0, 0, r * 1.15, 20)
  vg.setFillGradient(nil)

  -- 2. Ecos fantasma escuros discretos
  for ghost = 2, 1, -1 do
    vg.push()
    vg.rotate((S.angle or 0) - ghost * 0.28)
    vg.mulAlpha(0.14 / ghost)
    vg.translate(-pivX, -pivY)
    vg.scale(scale, scale)
    M.drawOrnateScythe(GHOST_BOSS, 0, false, isEnraged, 0, fc, isP3, false)
    vg.pop()
  end

  -- 3. Anel fino de fumaça/carmesim sombrio (6 arcos rotativos, zero setLineDash)
  local ringRot = fc * 0.11
  vg.setLineCap("round")
  vg.setStrokeColor(pal.mistCore, 0.52)
  vg.setLineWidth(3.2)
  for sIdx = 0, 5 do
    local a0 = ringRot + sIdx * (TAU / 6)
    vg.beginPath()
    vg.arc(0, 0, r, a0, a0 + 0.60, false, 6)
    vg.stroke()
  end
  vg.setStrokeColor(pal.scytheBladeLit, 0.56)
  vg.setLineWidth(1.25)
  for sIdx = 0, 5 do
    local a0 = ringRot + sIdx * (TAU / 6)
    vg.beginPath()
    vg.arc(0, 0, r, a0, a0 + 0.56, false, 6)
    vg.stroke()
  end

  -- 4. Vórtice sombrio na fase GRINDING
  if S.state == "GRINDING" then
    local grindR = r + sin(fc * 0.36) * 3.5
    vg.setFillGradient(setRad(gr.mistPlume, 0, 0, 4, 0, 0, grindR * 1.18))
    vg.fillCircle(0, 0, grindR * 1.18, 22)
    vg.setFillGradient(nil)

    local tRot = fc * 0.42
    vg.setStrokeColor(pal.scytheBladeHi, 0.55)
    vg.setLineWidth(1.15)
    vg.beginPath()
    for t = 0, 11 do
      local ta = tRot + (t * TAU) / 12
      local ca, sa = cos(ta), sin(ta)
      vg.moveTo(ca * (grindR * 0.62), sa * (grindR * 0.62))
      vg.lineTo(ca * grindR, sa * grindR)
    end
    vg.stroke()
  end

  -- 5. Rastro discreto de retorno (3 segmentos animados, zero setLineDash)
  if S.state == "RETURNING" then
    local toBossAng = atan2((e.y or 0) - (S.y or 0), (e.x or 0) - (S.x or 0))
    local ca, sa = cos(toBossAng), sin(toBossAng)
    local phase = (fc * 0.08) % 1
    vg.setStrokeColor(pal.scytheBladeLit, 0.56)
    vg.setLineWidth(2.0)
    vg.beginPath()
    for sIdx = 0, 2 do
      local d0 = ((sIdx + phase) / 3) * 60
      local d1 = min(60, d0 + 11)
      vg.moveTo(ca * d0, sa * d0)
      vg.lineTo(ca * d1, sa * d1)
    end
    vg.stroke()
  end

  -- 6. Foice carmesim colossal girando em escala 0.62 (single-scythe)
  vg.push()
  vg.rotate(S.angle or 0)
  vg.translate(-pivX, -pivY)
  vg.scale(scale, scale)
  M.drawOrnateScythe(SPINNING_BOSS, 0, false, isEnraged, 0, fc, isP3, false)
  vg.pop()

  vg.pop()
end

function M.drawUnarmedSoulFlames(e, bob, frameCount, pose)
  if not e or not e.isUnarmed then return end
  local fc = frameCount or 0
  local b = bob or 0
  local isVuln = e.isVulnerable == true or e.actionState == "RECOVERY"
  local isP3 = e.isPhase3 == true
  local isEnraged = e.isEnraged == true or isP3
  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
  local wispCol = (isEnraged or isP3) and pal.soulBright or pal.crystalBright
  local coreCol = (isEnraged or isP3) and pal.soulCore or pal.crystalHigh

  -- Ancorado exatamente nas duas mãos ósseas (+28, -14) e (-25.5, +20) ou no IK da pose
  local h0x = (pose and pose.armRX ~= nil) and pose.armRX or 28.0
  local h0y = (pose and pose.armRY ~= nil) and pose.armRY or (-14.0 + b)
  local h1x = (pose and pose.armLX ~= nil) and pose.armLX or -25.5
  local h1y = (pose and pose.armLY ~= nil) and pose.armLY or (20.0 + b)

  vg.push()
  vg.setBlendMode("alpha")

  -- 1. Fio tênue espectral entre as mãos em frames pares
  if not isVuln and floor(fc) % 2 == 0 then
    local jx = sin(fc * 1.73) * 3.5
    local jy = cos(fc * 2.19) * 3.5
    vg.setStrokeColor(pal.mistCore, 0.45)
    vg.setLineWidth(2.2)
    vg.beginPath()
    vg.moveTo(h1x, h1y)
    vg.lineTo((h0x + h1x) * 0.5 + jx, (h0y + h1y) * 0.5 + jy)
    vg.lineTo(h0x, h0y)
    vg.stroke()
    vg.setStrokeColor(wispCol, 0.42)
    vg.setLineWidth(0.95)
    vg.stroke()
  end

  -- 2. Névoa escura + chama discreta em losango nas duas palmas
  for i = 0, 1 do
    local hx = (i == 0) and h0x or h1x
    local hy = (i == 0) and h0y or h1y
    local pulse = sin(fc * 0.20 + i * 2.0) * 2.4
    local flameR = 13.0 + pulse

    vg.setFillGradient(setRad(gr.mistPlume, hx, hy, 1, hx, hy, flameR * 1.25))
    vg.fillCircle(hx, hy, flameR * 1.25, 16)
    vg.setFillGradient(nil)

    if not isVuln then
      local sway = sin(fc * 0.28 + i) * 2.6
      POLY_QUAD[1], POLY_QUAD[2] = hx + sway, hy - 16.0 - pulse
      POLY_QUAD[3], POLY_QUAD[4] = hx + 4.4, hy - 4.5
      POLY_QUAD[5], POLY_QUAD[6] = hx, hy + 2.8
      POLY_QUAD[7], POLY_QUAD[8] = hx - 4.4, hy - 4.5
      vg.setFillColor(wispCol, 0.56)
      tracePolyN(POLY_QUAD, 8)
      vg.fill()

      drawDiamond(hx + sway * 0.4, hy - 5.5, 2.0, 4.8 + pulse * 0.2, coreCol, nil, 0)

      for p = 0, 1 do
        local pAng = fc * 0.14 + p * PI + i
        drawDiamond(hx + cos(pAng) * 9.5, hy + sin(pAng) * 9.5, 1.4, 2.2, coreCol, nil, 0)
      end
    end
  end

  -- 3. Disparo discreto de dardo de alma
  if not isVuln and e.unarmedDartTimer ~= nil and e.unarmedDartTimer <= 6 then
    drawDiamond(h0x + 7, h0y, 5.5, 8.5, coreCol, wispCol, 1.2)
    vg.setStrokeColor(wispCol, 0.72)
    vg.setLineWidth(1.8)
    vg.beginPath()
    vg.moveTo(h0x, h0y)
    vg.lineTo(h0x + 24, h0y)
    vg.stroke()
  end

  vg.pop()
end

-- ============================================================================
-- 6. Auto-teste Headless Zero-GC (Fase 2 — Foice Carmesim & Mão Frontal)
-- ============================================================================
function M.runPhase3UnitTest()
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
    -- 1. Verificação da API de pegada (BASE_REST_ROT, single vs dual P3 simétrica)
    assert(M.BASE_REST_ROT == -0.30, "Expected BASE_REST_ROT == -0.30")
    assert(M.BLADE_TIP_X == -117.2 and M.BLADE_TIP_Y == -7.8, "Expected updated blade tip constants")
    assert(type(M.drawGripHandOverlay) == "function", "drawGripHandOverlay missing")
    assert(type(M.getBladeTip) == "function" and type(M.getPommelTip) == "function", "blade/pommel tip helpers missing")

    local tx0, ty0 = M.getBladeTip(10, 20, 0, 1.0, false)
    assert(abs(tx0 - (10 + M.BLADE_TIP_X)) < 1e-5 and abs(ty0 - (20 + M.BLADE_TIP_Y)) < 1e-5, "getBladeTip normal mismatch")
    local tx1, ty1 = M.getBladeTip(10, 20, 0, 1.0, true)
    assert(abs(tx1 - (10 - M.BLADE_TIP_X)) < 1e-5 and abs(ty1 - (20 + M.BLADE_TIP_Y)) < 1e-5, "getBladeTip flipped mismatch")
    local px0, py0 = M.getPommelTip(10, 20, 0, 1.0)
    assert(abs(px0 - 10) < 1e-5 and abs(py0 - 106.5) < 1e-5, "getPommelTip mismatch")

    local sgx, sgy, srot = M.getGripPosition({ scytheAngle = 0 }, 2, false, 0, false, 0)
    assert(sgx == mats.SCYTHE_PIVOT_X and sgy == mats.SCYTHE_PIVOT_Y + 2 and abs(srot - M.BASE_REST_ROT) < 1e-6, "single rest grip mismatch")
    local _, _, srot2 = M.getGripPosition({ scytheAngle = -0.45 }, 0, false, 0, false, 0)
    assert(abs(srot2 - (M.BASE_REST_ROT - 0.45)) < 1e-6, "single offset grip mismatch")

    local rgx, rgy, rrot = M.getGripPosition({ scytheAngle = 0 }, 0, true, 0, false, 0)
    local lgx, lgy, lrot = M.getGripPosition({ scytheAngle = 0 }, 0, true, 0, true, 0)
    assert(rgx == mats.DUAL_SCYTHE_PIVOT_X and lgx == -mats.DUAL_SCYTHE_PIVOT_X, "dual grip X mismatch")
    assert(rgy == lgy and rrot > 0 and lrot < 0 and abs(rrot + lrot) < 1e-6, "dual grip outward symmetry failed")

    local renderer = require("src.render.bosses.supremeReaperRenderer")
    local drawBodyCore = renderer.BODY_PARTS and renderer.BODY_PARTS.drawBodyCore
    assert(type(drawBodyCore) == "function", "BODY_PARTS.drawBodyCore missing")

    testC = lg.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    lg.setCanvas(testC)

    vg.setShadow = function(...)
      shadowCalls = shadowCalls + 1
      return origSetShadow(...)
    end

    local mock = {
      x = 128, y = 140, radius = 64, facing = 1,
      actionState = "IDLE", wingSpan = 0.90, wingFlap = 0.06,
      scytheAngle = 0, scytheGlow = 0, crankAngle = 0, scalesTilt = 0,
      astrolabeAngle = 0, jawDrop = 0, eyePulse = 0, haloAngle = 0,
      clothWavePhase = 0.35, tilt = 0.04, headTilt = 0.02, floatBob = 0.0,
      collapseProgress = 0.0, isUnarmed = false, unarmedDartTimer = 3,
      _isEmbedded = false,
      boomerangScythe = { active = true, x = 140, y = 110, angle = 0.8, radius = 34, state = "OUT" },
      lanterns = {}, ghostTrail = {}, afterImages = {}, eyeTrails = {}, triadClones = {},
    }

    -- Smoke test em todos os estados (P1/P2/P3/Vuln, Shadow, Embedded, GripOverlay, Boomerang, Unarmed)
    local states = {
      { isVuln = false, isEnraged = false, isP3 = false, bState = "OUT",       unarmed = false, emb = false },
      { isVuln = false, isEnraged = true,  isP3 = false, bState = "GRINDING",  unarmed = false, emb = false },
      { isVuln = false, isEnraged = true,  isP3 = true,  bState = "RETURNING", unarmed = false, emb = false },
      { isVuln = true,  isEnraged = false, isP3 = false, bState = "OUT",       unarmed = false, emb = true  },
      { isVuln = false, isEnraged = false, isP3 = false, bState = "OUT",       unarmed = true,  emb = false },
    }
    for i = 1, #states do
      local st = states[i]
      local pal = selectPalette(st.isVuln, st.isEnraged, st.isP3)
      mock.isVulnerable = st.isVuln
      mock.isEnraged = st.isEnraged
      mock.isPhase3 = st.isP3
      mock.hasDualScythes = st.isP3
      mock.isUnarmed = st.unarmed
      mock._isEmbedded = st.emb
      mock.boomerangScythe.state = st.bState
      mock.unarmedDartTimer = (i == 5) and 3 or 20
      vg.reset(); vg.push(); vg.translate(128, 140)
      if st.unarmed then
        M.drawUnarmedSoulFlames(mock, 0, 20 + i)
      else
        M.drawOrnateScythe(mock, 0, st.isVuln, st.isEnraged, 0, 20 + i, st.isP3, false)
        M.drawGripHandOverlay(mock, 0, st.isP3, 0, false, 20 + i, pal, false)
        M.drawOrnateScythe(mock, 0, st.isVuln, st.isEnraged, 0, 20 + i, st.isP3, true)
        M.drawGripHandOverlay(mock, 0, st.isP3, 0, false, 20 + i, pal, true)
        if st.isP3 then
          M.drawOffhandScythe(mock, 0, st.isVuln, st.isEnraged, 0, 20 + i, true, false)
          M.drawGripHandOverlay(mock, 0, true, 0, true, 20 + i, pal, false)
          M.drawOffhandScythe(mock, 0, st.isVuln, st.isEnraged, 0, 20 + i, true, true)
          M.drawGripHandOverlay(mock, 0, true, 0, true, 20 + i, pal, true)
        end
      end
      vg.pop()
      vg.reset()
      M.drawBoomerangScythe(mock, 20 + i)
    end
    assert(shadowCalls == 0, "Expected shadowCalls=0 in scythe module, got " .. tostring(shadowCalls))

    -- Zero-GC & Convexidade estrita (corpo + foices + grip overlay + embedded + boomerang + desarmado)
    local function runStep(f)
      local m = f % 6
      local isV = (m == 3)
      local isE = (m == 1 or m == 2)
      local isP = (m == 2)
      local isSh = (m == 4)
      local isUn = (m == 5)
      local pal, gr = selectPalette(isV, isE, isP)
      local bob = sin(f * 0.08) * 2
      mock.isVulnerable = isV
      mock.isEnraged = isE
      mock.isPhase3 = isP
      mock.hasDualScythes = isP
      mock.isUnarmed = isUn
      mock._isEmbedded = (m == 3)
      mock.scytheAngle = sin(f * 0.13) * 0.30
      mock.tilt = sin(f * 0.17) * 0.12
      mock.jawDrop = 0
      mock.unarmedDartTimer = (f % 2 == 0) and 2 or 20
      mock.boomerangScythe.angle = f * 0.25
      mock.boomerangScythe.state = (m == 0) and "OUT" or ((m == 1) and "GRINDING" or "RETURNING")

      vg.reset()
      vg.push()
      vg.translate(128, 140)
      drawBodyCore(mock, f, bob, isV, isE, isP, 0, pal, gr, isSh, nil)
      if isUn and not isSh then
        M.drawUnarmedSoulFlames(mock, bob, f)
      else
        M.drawOrnateScythe(mock, bob, isV, isE, 0, f, isP, isSh)
        M.drawGripHandOverlay(mock, bob, isP, 0, false, f, pal, isSh)
        if isP then
          M.drawOffhandScythe(mock, bob, isV, isE, 0, f, isP, isSh)
          M.drawGripHandOverlay(mock, bob, true, 0, true, f, pal, isSh)
        end
      end
      vg.pop()
      if not isSh then
        vg.reset()
        M.drawBoomerangScythe(mock, f)
      end
    end

    if jit and jit.off then jit.off(); jit.flush() end
    collectgarbage("collect")
    collectgarbage("collect")
    for w = 1, 20 do runStep(w) end

    love.math.triangulate = function(...)
      triCalls = triCalls + 1
      return origTri(...)
    end
    collectgarbage("stop")
    local memBefore = collectgarbage("count")
    for f = 1, 120 do runStep(20 + f) end
    local memAfter = collectgarbage("count")
    collectgarbage("restart")
    if prevJit and jit and jit.on then jit.on() end

    deltaKb = memAfter - memBefore
    if deltaKb < 0 then deltaKb = 0 end
    assert(triCalls == 0, "Expected tri=0 in Phase 2 scythe render, got " .. tostring(triCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
  love.math.triangulate = origTri
  vg.setShadow = origSetShadow
  lg.setCanvas(prevC)
  if testC then testC:release() end

  if not ok then
    print("[UNIT BOSS4 FASE3 ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 FASE3 ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d smoke=P1/P2/P3/Vuln/Shadow/Embedded/Grip/Boomerang/Unarmed", deltaKb, triCalls, shadowCalls))
  return true
end

return M
