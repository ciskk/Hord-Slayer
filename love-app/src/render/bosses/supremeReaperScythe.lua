-- love-app/src/render/bosses/supremeReaperScythe.lua
-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Fase 2 (Rework Colossal): Foice 100% fiel à referência (lâmina crescente limpa
-- com 2 micro-chanfros, cristal ciano lapidado, contra-lâmina traseira, broche
-- losangular dourado, haste com 2 pares de anéis + amarrações em X e pomo em nó
-- celta dourado vazado).
-- 100% Zero-GC, estritamente convexa (tri = 0), zero vg.setShadow, zero vg.setLineDash.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.supremeReaperMaterials")

local M = {}

M.BASE_REST_ROT = -0.30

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
-- 1. Dados Geométricos Estáticos (escala 1:1 limpa, empunhadura em (0, 0))
--    Todos os polígonos são triângulos ou quads estritamente convexos (tri = 0).
-- ============================================================================
local SHAFT_HW = 3.2
local SHAFT_TOP_Y = -70.0
local SHAFT_BOT_Y = 64.0
local SHAFT_EMBED_BOT_Y = 48.0

-- 3 amarrações em X acima da mão + 3 abaixo da mão
local WRAP_Y = { -36.0, -26.0, -16.0, 15.0, 25.0, 35.0 }

-- 2 pares de anéis dourados (superior e inferior)
local GOLD_RINGS = { -48.0, -42.5, 43.5, 49.0 }

-- Trança celta dourada em 3 níveis (y = 66.8 .. 77.0) — segmentos traseiros e frontais
local CELTIC_BACK_BARS = {
  { x0 = -3.0, y0 = 66.8, x1 =  3.0, y1 = 70.4 },
  { x0 =  3.0, y0 = 70.2, x1 = -3.0, y1 = 73.8 },
  { x0 = -3.0, y0 = 73.6, x1 =  3.0, y1 = 77.0 },
}
local CELTIC_FRONT_BARS = {
  { x0 =  3.0, y0 = 66.8, x1 = -3.0, y1 = 70.4 },
  { x0 = -3.0, y0 = 70.2, x1 =  3.0, y1 = 73.8 },
  { x0 =  3.0, y0 = 73.6, x1 = -3.0, y1 = 77.0 },
}

-- Losango vazado inferior do pomo celta (y = 76.4 .. 85.8, centro oco em (0, 81.1))
local CELTIC_DIAMOND_BARS = {
  { pts = { -5.8, 81.1,  0.0, 76.4,  0.0, 78.6, -3.3, 81.1 }, c = "goldHi"   },
  { pts = {  0.0, 76.4,  5.8, 81.1,  3.3, 81.1,  0.0, 78.6 }, c = "goldLit"  },
  { pts = {  5.8, 81.1,  0.0, 85.8,  0.0, 83.6,  3.3, 81.1 }, c = "goldDark" },
  { pts = {  0.0, 85.8, -5.8, 81.1, -3.3, 81.1,  0.0, 83.6 }, c = "goldMid"  },
}

-- Grande lâmina crescente esquerda (8 nós + ponta em (-90.0, -0.5))
local BLADE_BACK_OUTER = {
  {  -3.0, -79.0 },
  { -17.5, -89.0 },
  { -36.0, -90.5 },
  { -54.5, -84.0 },
  { -71.5, -70.0 },
  { -83.5, -51.0 },
  { -90.0, -30.0 },
  { -91.0, -13.5 },
}
local BLADE_BACK_MID = {
  {  -4.5, -73.5 },
  { -19.0, -82.5 },
  { -36.0, -83.8 },
  { -52.2, -77.5 },
  { -67.0, -64.5 },
  { -78.0, -47.2 },
  { -85.2, -28.0 },
  { -88.2, -13.0 },
}
local BLADE_EDGE_INNER = {
  {  -6.5, -67.0 },
  { -21.0, -72.0 },
  { -36.0, -72.5 },
  { -49.5, -66.5 },
  { -61.5, -55.0 },
  { -72.0, -41.0 },
  { -80.8, -25.2 },
  { -86.2, -12.2 },
}
local BLADE_TIP_X, BLADE_TIP_Y = -90.0, -0.5

-- Dois micro-chanfros em V no dorso metálico (decomposição estritamente convexa)
local N2A_X, N2A_Y     = -25.5, -89.8
local N2TIP_X, N2TIP_Y = -26.8, -88.2
local N2B_X, N2B_Y     = -28.0, -90.0
local MMID2_X, MMID2_Y = -27.5, -83.2

local N5A_X, N5A_Y     = -77.0, -61.5
local N5TIP_X, N5TIP_Y = -76.4, -59.5
local N5B_X, N5B_Y     = -78.4, -59.2
local MMID5_X, MMID5_Y = -72.5, -55.8

-- Linha mediana facetada pré-computada do cristal (6 nós p/ os 5 segmentos duplos)
local BLADE_CRYS_MID = {}
for i = 1, 6 do
  local t = (i % 2 == 0) and 0.46 or 0.54
  BLADE_CRYS_MID[i] = {
    lerp(BLADE_BACK_MID[i][1], BLADE_EDGE_INNER[i][1], t),
    lerp(BLADE_BACK_MID[i][2], BLADE_EDGE_INNER[i][2], t),
  }
end

-- Paleta planejada das facetas do miolo cristalino (10 biséis + 2 pontas = 12 quads)
local CRYS_OUTER_COLS = { "crystalBright", "crystalHigh", "crystalBright", "crystalMid", "crystalHigh" }
local CRYS_INNER_COLS = { "crystalMid", "crystalDark", "crystalMid", "crystalBright", "crystalMid" }

-- Contra-lâmina traseira direita (4 nós = 3 quads + ponta triangular)
local REAR_OUTER = {
  {  1.0, -76.5 },
  { 13.0, -77.5 },
  { 23.5, -66.5 },
  { 29.8, -51.0 },
}
local REAR_MID = {
  {  2.5, -72.0 },
  { 11.8, -72.0 },
  { 20.2, -63.0 },
  { 26.6, -49.5 },
}
local REAR_INNER = {
  {  4.0, -66.5 },
  { 11.5, -65.0 },
  { 18.0, -58.5 },
  { 24.8, -48.0 },
}
local REAR_TIP_X, REAR_TIP_Y = 32.5, -36.5
local REAR_CRYS_COLS = { "crystalHigh", "crystalBright", "crystalMid" }

-- Mocks pré-alocados (single scythe obrigatório no boomerang)
local GHOST_BOSS    = { scytheAngle = 0, scytheGlow = 0.0, _forceSingleScythe = true }
local SPINNING_BOSS = { scytheAngle = 0, scytheGlow = 0.0, _forceSingleScythe = true }

-- ============================================================================
-- 2. Helpers Internos (Zero-GC, estritamente convexos)
-- ============================================================================
local function writeBarQuad(x0, y0, x1, y1, hw, buf)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.05 then return false end
  local nx, ny = (-dy / len) * hw, (dx / len) * hw
  buf[1], buf[2] = x0 + nx, y0 + ny
  buf[3], buf[4] = x1 + nx, y1 + ny
  buf[5], buf[6] = x1 - nx, y1 - ny
  buf[7], buf[8] = x0 - nx, y0 - ny
  return true
end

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

-- ============================================================================
-- 3. API de Acoplamento de Pegada & Mão Frontal (Zero-GC)
-- ============================================================================
function M.getGripPosition(e, bob, isDual, collapseProg, isOffhand, frameCount)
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

function M.drawGripHandAt(gx, gy, gripRot, shaftHalfW, isOffhand, pal, isShadowPass)
  local usePal = pal or mats.PALS.p1
  vg.push()
  vg.translate(gx or 0, gy or 0)
  if gripRot and gripRot ~= 0 then vg.rotate(gripRot) end
  if isOffhand then vg.scale(-1, 1) end
  mats.drawBoneHandGrip(0, 0, shaftHalfW or 3.6, usePal, isShadowPass == true)
  vg.pop()
end

function M.drawGripHandOverlay(e, bob, isDual, collapseProg, isOffhand, frameCount, pal, isShadowPass)
  local fc = frameCount or 0
  if isShadowPass == nil then isShadowPass = (e and e._isShadowPass) == true end
  if not pal then
    local isVuln = (e and (e.isVulnerable == true or e.actionState == "RECOVERY")) or false
    local isP3 = (e and e.isPhase3) == true
    local isEnraged = (e and e.isEnraged == true) or isP3
    pal = selectPalette(isVuln, isEnraged, isP3)
  end
  local gx, gy, gripRot = M.getGripPosition(e, bob, isDual, collapseProg, isOffhand, fc)
  M.drawGripHandAt(gx, gy, gripRot, isDual and 3.15 or 3.6, isOffhand, pal, isShadowPass)
end

-- ============================================================================
-- 4. Sub-rotinas da Foice Colossal (Fill-Slices + Silhouette Ink Outline)
-- ============================================================================
local function drawCelticPommel(pal, gr, isShadowPass)
  -- Colarinho dourado de transição (y = 63.0 .. 66.8)
  POLY_QUAD[1], POLY_QUAD[2] = -4.4, 63.0
  POLY_QUAD[3], POLY_QUAD[4] =  4.4, 63.0
  POLY_QUAD[5], POLY_QUAD[6] =  4.0, 66.8
  POLY_QUAD[7], POLY_QUAD[8] = -4.0, 66.8

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    for i = 1, 3 do
      local b = CELTIC_BACK_BARS[i]
      if writeBarQuad(b.x0, b.y0, b.x1, b.y1, 0.90, POLY_QUAD) then
        tracePolyN(POLY_QUAD, 8)
        vg.fill()
      end
      local f = CELTIC_FRONT_BARS[i]
      if writeBarQuad(f.x0, f.y0, f.x1, f.y1, 0.90, POLY_QUAD) then
        tracePolyN(POLY_QUAD, 8)
        vg.fill()
      end
    end
    for i = 1, 4 do
      local p = CELTIC_DIAMOND_BARS[i].pts
      POLY_QUAD[1], POLY_QUAD[2] = p[1], p[2]
      POLY_QUAD[3], POLY_QUAD[4] = p[3], p[4]
      POLY_QUAD[5], POLY_QUAD[6] = p[5], p[6]
      POLY_QUAD[7], POLY_QUAD[8] = p[7], p[8]
      tracePolyN(POLY_QUAD, 8)
      vg.fill()
    end
    return
  end

  -- Colarinho dourado
  vg.setFillGradient(setLin(gr.goldTrim, -4.4, 63.0, 4.4, 63.0))
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(pal.steelInk)
  vg.setLineWidth(1.2)
  vg.stroke()

  -- Trança celta em 3 níveis: primeiro fitas traseiras (mais escuras), depois frontais
  for i = 1, 3 do
    local b = CELTIC_BACK_BARS[i]
    if writeBarQuad(b.x0, b.y0, b.x1, b.y1, 0.80, POLY_QUAD) then
      vg.setFillColor(pal.goldMid)
      tracePolyN(POLY_QUAD, 8)
      vg.fill()
      vg.setStrokeColor(pal.steelInk)
      vg.setLineWidth(1.05)
      vg.stroke()
    end
  end
  for i = 1, 3 do
    local f = CELTIC_FRONT_BARS[i]
    if writeBarQuad(f.x0, f.y0, f.x1, f.y1, 0.80, POLY_QUAD) then
      vg.setFillColor(pal.goldLit)
      tracePolyN(POLY_QUAD, 8)
      vg.fill()
      vg.setStrokeColor(pal.steelInk)
      vg.setLineWidth(1.05)
      vg.stroke()
    end
  end

  -- Losango vazado inferior (4 barras trapezoidais convexas — fundo real aparece no centro)
  for i = 1, 4 do
    local bar = CELTIC_DIAMOND_BARS[i]
    local p = bar.pts
    POLY_QUAD[1], POLY_QUAD[2] = p[1], p[2]
    POLY_QUAD[3], POLY_QUAD[4] = p[3], p[4]
    POLY_QUAD[5], POLY_QUAD[6] = p[5], p[6]
    POLY_QUAD[7], POLY_QUAD[8] = p[7], p[8]
    vg.setFillColor(pal[bar.c])
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
  end

  -- Contorno externo + contorno interno do vão vazado
  vg.setStrokeColor(pal.steelInk)
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(-5.8, 81.1); vg.lineTo(0.0, 76.4); vg.lineTo(5.8, 81.1); vg.lineTo(0.0, 85.8)
  vg.closePath()
  vg.stroke()

  vg.beginPath()
  vg.moveTo(-3.3, 81.1); vg.lineTo(0.0, 78.6); vg.lineTo(3.3, 81.1); vg.lineTo(0.0, 83.6)
  vg.closePath()
  vg.stroke()
end

local function drawCentralBrooch(pal, isVuln, isShadowPass)
  -- Broche losangular dourado centrado em (0, -72)
  local cy = -72.0
  local orx, ory = 7.4, 9.6
  local irx, iry = 3.9, 5.4

  if isShadowPass then
    vg.setFillColor(pal.ink)
    POLY_QUAD[1], POLY_QUAD[2] = 0, cy - ory
    POLY_QUAD[3], POLY_QUAD[4] = orx, cy
    POLY_QUAD[5], POLY_QUAD[6] = 0, cy + ory
    POLY_QUAD[7], POLY_QUAD[8] = -orx, cy
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    return
  end

  -- Moldura dourada em 4 facetas de bisel
  POLY_TRI[1], POLY_TRI[2] = 0, cy - ory
  POLY_TRI[3], POLY_TRI[4] = 0, cy
  POLY_TRI[5], POLY_TRI[6] = -orx, cy
  vg.setFillColor(pal.goldHi); tracePolyN(POLY_TRI, 6); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = 0, cy - ory
  POLY_TRI[3], POLY_TRI[4] = orx, cy
  POLY_TRI[5], POLY_TRI[6] = 0, cy
  vg.setFillColor(pal.goldLit); tracePolyN(POLY_TRI, 6); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = -orx, cy
  POLY_TRI[3], POLY_TRI[4] = 0, cy
  POLY_TRI[5], POLY_TRI[6] = 0, cy + ory
  vg.setFillColor(pal.goldMid); tracePolyN(POLY_TRI, 6); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = 0, cy
  POLY_TRI[3], POLY_TRI[4] = orx, cy
  POLY_TRI[5], POLY_TRI[6] = 0, cy + ory
  vg.setFillColor(pal.goldShadow); tracePolyN(POLY_TRI, 6); vg.fill()

  vg.setStrokeColor(pal.steelInk)
  vg.setLineWidth(1.45)
  vg.beginPath()
  vg.moveTo(0, cy - ory); vg.lineTo(orx, cy); vg.lineTo(0, cy + ory); vg.lineTo(-orx, cy)
  vg.closePath()
  vg.stroke()

  -- Gema losangular ciano central em 4 facetas
  POLY_TRI[1], POLY_TRI[2] = 0, cy - iry
  POLY_TRI[3], POLY_TRI[4] = 0, cy
  POLY_TRI[5], POLY_TRI[6] = -irx, cy
  vg.setFillColor(pal.crystalHigh); tracePolyN(POLY_TRI, 6); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = 0, cy - iry
  POLY_TRI[3], POLY_TRI[4] = irx, cy
  POLY_TRI[5], POLY_TRI[6] = 0, cy
  vg.setFillColor(pal.crystalBright); tracePolyN(POLY_TRI, 6); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = -irx, cy
  POLY_TRI[3], POLY_TRI[4] = 0, cy
  POLY_TRI[5], POLY_TRI[6] = 0, cy + iry
  vg.setFillColor(pal.crystalMid); tracePolyN(POLY_TRI, 6); vg.fill()

  POLY_TRI[1], POLY_TRI[2] = 0, cy
  POLY_TRI[3], POLY_TRI[4] = irx, cy
  POLY_TRI[5], POLY_TRI[6] = 0, cy + iry
  vg.setFillColor(pal.crystalDark); tracePolyN(POLY_TRI, 6); vg.fill()

  vg.setStrokeColor(pal.steelInk)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.moveTo(0, cy - iry); vg.lineTo(irx, cy); vg.lineTo(0, cy + iry); vg.lineTo(-irx, cy)
  vg.closePath()
  vg.stroke()

  if not isVuln then
    vg.setStrokeColor(pal.crystalGlint, 0.72)
    vg.setLineWidth(0.70)
    vg.beginPath()
    vg.moveTo(-irx * 0.52, cy - iry * 0.12)
    vg.lineTo(-0.35, cy - iry * 0.68)
    vg.stroke()
  end
end

local function fillSteelQuad(x0, y0, x1, y1, x2, y2, x3, y3, pad, pal, gr, isShadowPass)
  writeExpandedQuad(x0, y0, x1, y1, x2, y2, x3, y3, pad, POLY_BLADE)
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_BLADE, 8)
    vg.fill()
    return
  end
  vg.setFillGradient(setLin(gr.steelPlate, x0, y0, x2, y2))
  tracePolyN(POLY_BLADE, 8)
  vg.fill()
  vg.setFillGradient(nil)
end

local function fillSteelTri(x0, y0, x1, y1, x2, y2, pad, pal, gr, isShadowPass)
  writeExpandedTri(x0, y0, x1, y1, x2, y2, pad, POLY_TRI)
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_TRI, 6)
    vg.fill()
    return
  end
  vg.setFillGradient(setLin(gr.steelPlate, x0, y0, x2, y2))
  tracePolyN(POLY_TRI, 6)
  vg.fill()
  vg.setFillGradient(nil)
end

local function drawMainCrescentBlade(pal, gr, isVuln, isEnraged, isP3, isShadowPass)
  local steelPad = isShadowPass and 0.15 or 0.30
  local notchPad = isShadowPass and 0.0 or 0.14
  local crysPad  = isShadowPass and 0.10 or 0.28

  -- 1. Raiz de acoplamento sob o broche (aço escuro)
  fillSteelQuad(-0.2, -76.5, -3.0, -79.0, -4.5, -73.5, -0.2, -70.5, steelPad, pal, gr, isShadowPass)

  -- 2. Dorso metálico escuro (8 nós + 2 micro-chanfros em V estritamente convexos)
  for i = 1, 7 do
    local o0, o1 = BLADE_BACK_OUTER[i], BLADE_BACK_OUTER[i + 1]
    local m0, m1 = BLADE_BACK_MID[i], BLADE_BACK_MID[i + 1]
    if i == 2 then
      fillSteelQuad(o0[1], o0[2], N2A_X, N2A_Y, MMID2_X, MMID2_Y, m0[1], m0[2], notchPad, pal, gr, isShadowPass)
      fillSteelTri(N2A_X, N2A_Y, N2TIP_X, N2TIP_Y, MMID2_X, MMID2_Y, notchPad, pal, gr, isShadowPass)
      fillSteelTri(N2TIP_X, N2TIP_Y, N2B_X, N2B_Y, MMID2_X, MMID2_Y, notchPad, pal, gr, isShadowPass)
      fillSteelQuad(N2B_X, N2B_Y, o1[1], o1[2], m1[1], m1[2], MMID2_X, MMID2_Y, notchPad, pal, gr, isShadowPass)
    elseif i == 5 then
      fillSteelQuad(o0[1], o0[2], N5A_X, N5A_Y, MMID5_X, MMID5_Y, m0[1], m0[2], notchPad, pal, gr, isShadowPass)
      fillSteelTri(N5A_X, N5A_Y, N5TIP_X, N5TIP_Y, MMID5_X, MMID5_Y, notchPad, pal, gr, isShadowPass)
      fillSteelTri(N5TIP_X, N5TIP_Y, N5B_X, N5B_Y, MMID5_X, MMID5_Y, notchPad, pal, gr, isShadowPass)
      fillSteelQuad(N5B_X, N5B_Y, o1[1], o1[2], m1[1], m1[2], MMID5_X, MMID5_Y, notchPad, pal, gr, isShadowPass)
    else
      fillSteelQuad(o0[1], o0[2], o1[1], o1[2], m1[1], m1[2], m0[1], m0[2], steelPad, pal, gr, isShadowPass)
    end
  end

  -- Ponta de aço da crescente
  fillSteelTri(
    BLADE_BACK_OUTER[8][1], BLADE_BACK_OUTER[8][2],
    BLADE_TIP_X, BLADE_TIP_Y,
    BLADE_BACK_MID[8][1], BLADE_BACK_MID[8][2],
    notchPad, pal, gr, isShadowPass
  )

  -- 3. Miolo de cristal ciano lapidado (12 quads + raiz/ponta triangulares)
  if isShadowPass then
    vg.setFillColor(pal.ink)
    writeExpandedTri(-0.2, -70.5, -4.5, -73.5, -6.5, -67.0, crysPad, POLY_TRI)
    tracePolyN(POLY_TRI, 6); vg.fill()
    for i = 1, 7 do
      local m0, m1 = BLADE_BACK_MID[i], BLADE_BACK_MID[i + 1]
      local e0, e1 = BLADE_EDGE_INNER[i], BLADE_EDGE_INNER[i + 1]
      writeExpandedQuad(m0[1], m0[2], m1[1], m1[2], e1[1], e1[2], e0[1], e0[2], crysPad, POLY_FACET)
      tracePolyN(POLY_FACET, 8); vg.fill()
    end
    writeExpandedTri(
      BLADE_BACK_MID[8][1], BLADE_BACK_MID[8][2],
      BLADE_TIP_X, BLADE_TIP_Y,
      BLADE_EDGE_INNER[8][1], BLADE_EDGE_INNER[8][2],
      0.0, POLY_TRI
    )
    tracePolyN(POLY_TRI, 6); vg.fill()
    return
  end

  -- Triângulo de cristal na raiz sob o broche
  vg.setFillColor(pal.crystalHigh)
  writeExpandedTri(-0.2, -70.5, -4.5, -73.5, -6.5, -67.0, crysPad, POLY_TRI)
  tracePolyN(POLY_TRI, 6); vg.fill()

  -- Segmentos 1..5: bisel duplo prismático (10 facetas convexas)
  for i = 1, 5 do
    local m0, m1 = BLADE_BACK_MID[i], BLADE_BACK_MID[i + 1]
    local c0, c1 = BLADE_CRYS_MID[i], BLADE_CRYS_MID[i + 1]
    local e0, e1 = BLADE_EDGE_INNER[i], BLADE_EDGE_INNER[i + 1]

    vg.setFillColor(pal[CRYS_OUTER_COLS[i]])
    writeExpandedQuad(m0[1], m0[2], m1[1], m1[2], c1[1], c1[2], c0[1], c0[2], crysPad, POLY_FACET)
    tracePolyN(POLY_FACET, 8); vg.fill()

    vg.setFillColor(pal[CRYS_INNER_COLS[i]])
    writeExpandedQuad(c0[1], c0[2], c1[1], c1[2], e1[1], e1[2], e0[1], e0[2], crysPad, POLY_FACET)
    tracePolyN(POLY_FACET, 8); vg.fill()
  end

  -- Segmentos 6 e 7: afunilamento limpo até a ponta (2 facetas)
  vg.setFillColor(pal.crystalBright)
  writeExpandedQuad(
    BLADE_BACK_MID[6][1], BLADE_BACK_MID[6][2],
    BLADE_BACK_MID[7][1], BLADE_BACK_MID[7][2],
    BLADE_EDGE_INNER[7][1], BLADE_EDGE_INNER[7][2],
    BLADE_EDGE_INNER[6][1], BLADE_EDGE_INNER[6][2],
    crysPad, POLY_FACET
  )
  tracePolyN(POLY_FACET, 8); vg.fill()

  vg.setFillColor(pal.crystalMid)
  writeExpandedQuad(
    BLADE_BACK_MID[7][1], BLADE_BACK_MID[7][2],
    BLADE_BACK_MID[8][1], BLADE_BACK_MID[8][2],
    BLADE_EDGE_INNER[8][1], BLADE_EDGE_INNER[8][2],
    BLADE_EDGE_INNER[7][1], BLADE_EDGE_INNER[7][2],
    crysPad, POLY_FACET
  )
  tracePolyN(POLY_FACET, 8); vg.fill()

  -- Ponta cristalina
  vg.setFillColor(pal.crystalBright)
  writeExpandedTri(
    BLADE_BACK_MID[8][1], BLADE_BACK_MID[8][2],
    BLADE_TIP_X, BLADE_TIP_Y,
    BLADE_EDGE_INNER[8][1], BLADE_EDGE_INNER[8][2],
    0.0, POLY_TRI
  )
  tracePolyN(POLY_TRI, 6); vg.fill()

  -- Arestas internas de lapidação (nítidas na P1, suavizadas em P2/P3, ausentes em Vuln)
  if not isVuln then
    local facetLW = (isEnraged or isP3) and 0.45 or 0.80
    local facetA  = (isEnraged or isP3) and 0.38 or 0.72
    vg.setStrokeColor((isEnraged or isP3) and pal.crystalHigh or pal.crystalGlint, facetA)
    vg.setLineWidth(facetLW)
    vg.beginPath()
    vg.moveTo(BLADE_CRYS_MID[1][1], BLADE_CRYS_MID[1][2])
    for i = 2, 6 do
      vg.lineTo(BLADE_CRYS_MID[i][1], BLADE_CRYS_MID[i][2])
    end
    vg.lineTo(lerp(BLADE_BACK_MID[7][1], BLADE_EDGE_INNER[7][1], 0.5), lerp(BLADE_BACK_MID[7][2], BLADE_EDGE_INNER[7][2], 0.5))
    vg.lineTo(BLADE_EDGE_INNER[8][1] * 0.5 + BLADE_BACK_MID[8][1] * 0.5, BLADE_EDGE_INNER[8][2] * 0.5 + BLADE_BACK_MID[8][2] * 0.5)
    vg.stroke()

    -- Quebras transversais prismáticas
    vg.setStrokeColor(pal.crystalHigh, facetA * 0.78)
    vg.beginPath()
    for i = 2, 6 do
      vg.moveTo(BLADE_BACK_MID[i][1], BLADE_BACK_MID[i][2])
      vg.lineTo(BLADE_CRYS_MID[i][1], BLADE_CRYS_MID[i][2])
      vg.lineTo(BLADE_EDGE_INNER[i][1], BLADE_EDGE_INNER[i][2])
    end
    vg.stroke()
  end

  -- 4. Contornos unificados de tinta (zero stroke em costuras internas)
  vg.setStrokeColor(pal.steelInk)
  vg.setLineWidth(1.75)
  vg.beginPath()
  vg.moveTo(-0.2, -76.5)
  vg.lineTo(BLADE_BACK_OUTER[1][1], BLADE_BACK_OUTER[1][2])
  vg.lineTo(BLADE_BACK_OUTER[2][1], BLADE_BACK_OUTER[2][2])
  vg.lineTo(N2A_X, N2A_Y); vg.lineTo(N2TIP_X, N2TIP_Y); vg.lineTo(N2B_X, N2B_Y)
  vg.lineTo(BLADE_BACK_OUTER[3][1], BLADE_BACK_OUTER[3][2])
  vg.lineTo(BLADE_BACK_OUTER[4][1], BLADE_BACK_OUTER[4][2])
  vg.lineTo(BLADE_BACK_OUTER[5][1], BLADE_BACK_OUTER[5][2])
  vg.lineTo(N5A_X, N5A_Y); vg.lineTo(N5TIP_X, N5TIP_Y); vg.lineTo(N5B_X, N5B_Y)
  vg.lineTo(BLADE_BACK_OUTER[6][1], BLADE_BACK_OUTER[6][2])
  vg.lineTo(BLADE_BACK_OUTER[7][1], BLADE_BACK_OUTER[7][2])
  vg.lineTo(BLADE_BACK_OUTER[8][1], BLADE_BACK_OUTER[8][2])
  vg.lineTo(BLADE_TIP_X, BLADE_TIP_Y)
  vg.stroke()

  -- Fio interno cortante
  vg.setLineWidth(1.75)
  vg.beginPath()
  vg.moveTo(-0.2, -70.5)
  vg.lineTo(BLADE_EDGE_INNER[1][1], BLADE_EDGE_INNER[1][2])
  for i = 2, 8 do
    vg.lineTo(BLADE_EDGE_INNER[i][1], BLADE_EDGE_INNER[i][2])
  end
  vg.lineTo(BLADE_TIP_X, BLADE_TIP_Y)
  vg.stroke()

  -- Divisória limpa aço / cristal
  vg.setLineWidth(1.25)
  vg.beginPath()
  vg.moveTo(-0.2, -73.0)
  vg.lineTo(BLADE_BACK_MID[1][1], BLADE_BACK_MID[1][2])
  for i = 2, 8 do
    vg.lineTo(BLADE_BACK_MID[i][1], BLADE_BACK_MID[i][2])
  end
  vg.lineTo(BLADE_TIP_X, BLADE_TIP_Y)
  vg.stroke()

  -- Micro-rachaduras sutis partindo dos 2 chanfros do dorso
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(N2TIP_X, N2TIP_Y); vg.lineTo(N2TIP_X - 0.3, N2TIP_Y + 2.2)
  vg.moveTo(N5TIP_X, N5TIP_Y); vg.lineTo(N5TIP_X + 1.8, N5TIP_Y + 1.3)
  vg.stroke()
end

local function drawRearCounterBlade(pal, gr, isVuln, isEnraged, isP3, isShadowPass)
  local steelPad = isShadowPass and 0.15 or 0.30
  local crysPad  = isShadowPass and 0.10 or 0.25

  -- 1. Dorso metálico escuro (3 quads + ponta triangular)
  for i = 1, 3 do
    local o0, o1 = REAR_OUTER[i], REAR_OUTER[i + 1]
    local m0, m1 = REAR_MID[i], REAR_MID[i + 1]
    fillSteelQuad(o0[1], o0[2], o1[1], o1[2], m1[1], m1[2], m0[1], m0[2], steelPad, pal, gr, isShadowPass)
  end
  fillSteelTri(
    REAR_OUTER[4][1], REAR_OUTER[4][2],
    REAR_TIP_X, REAR_TIP_Y,
    REAR_MID[4][1], REAR_MID[4][2],
    isShadowPass and 0.0 or 0.15, pal, gr, isShadowPass
  )

  -- 2. Facetas prismáticas em cristal ciano
  if isShadowPass then
    vg.setFillColor(pal.ink)
    for i = 1, 3 do
      local m0, m1 = REAR_MID[i], REAR_MID[i + 1]
      local e0, e1 = REAR_INNER[i], REAR_INNER[i + 1]
      writeExpandedQuad(m0[1], m0[2], m1[1], m1[2], e1[1], e1[2], e0[1], e0[2], crysPad, POLY_FACET)
      tracePolyN(POLY_FACET, 8); vg.fill()
    end
    writeExpandedTri(
      REAR_MID[4][1], REAR_MID[4][2],
      REAR_TIP_X, REAR_TIP_Y,
      REAR_INNER[4][1], REAR_INNER[4][2],
      0.0, POLY_TRI
    )
    tracePolyN(POLY_TRI, 6); vg.fill()
    return
  end

  for i = 1, 3 do
    local m0, m1 = REAR_MID[i], REAR_MID[i + 1]
    local e0, e1 = REAR_INNER[i], REAR_INNER[i + 1]
    vg.setFillColor(pal[REAR_CRYS_COLS[i]])
    writeExpandedQuad(m0[1], m0[2], m1[1], m1[2], e1[1], e1[2], e0[1], e0[2], crysPad, POLY_FACET)
    tracePolyN(POLY_FACET, 8); vg.fill()
  end

  vg.setFillColor(pal.crystalDark)
  writeExpandedTri(
    REAR_MID[4][1], REAR_MID[4][2],
    REAR_TIP_X, REAR_TIP_Y,
    REAR_INNER[4][1], REAR_INNER[4][2],
    0.0, POLY_TRI
  )
  tracePolyN(POLY_TRI, 6); vg.fill()

  if not isVuln then
    local facetLW = (isEnraged or isP3) and 0.45 or 0.72
    local facetA  = (isEnraged or isP3) and 0.36 or 0.68
    vg.setStrokeColor(pal.crystalHigh, facetA)
    vg.setLineWidth(facetLW)
    vg.beginPath()
    vg.moveTo(REAR_MID[2][1], REAR_MID[2][2]); vg.lineTo(REAR_INNER[2][1], REAR_INNER[2][2])
    vg.moveTo(REAR_MID[3][1], REAR_MID[3][2]); vg.lineTo(REAR_INNER[3][1], REAR_INNER[3][2])
    vg.stroke()
  end

  -- 3. Contornos unificados em pal.steelInk
  vg.setStrokeColor(pal.steelInk)
  vg.setLineWidth(1.70)
  vg.beginPath()
  vg.moveTo(REAR_OUTER[1][1], REAR_OUTER[1][2])
  for i = 2, 4 do
    vg.lineTo(REAR_OUTER[i][1], REAR_OUTER[i][2])
  end
  vg.lineTo(REAR_TIP_X, REAR_TIP_Y)
  vg.stroke()

  vg.beginPath()
  vg.moveTo(REAR_INNER[1][1], REAR_INNER[1][2])
  for i = 2, 4 do
    vg.lineTo(REAR_INNER[i][1], REAR_INNER[i][2])
  end
  vg.lineTo(REAR_TIP_X, REAR_TIP_Y)
  vg.stroke()

  vg.setLineWidth(1.15)
  vg.beginPath()
  vg.moveTo(REAR_MID[1][1], REAR_MID[1][2])
  for i = 2, 4 do
    vg.lineTo(REAR_MID[i][1], REAR_MID[i][2])
  end
  vg.lineTo(REAR_TIP_X, REAR_TIP_Y)
  vg.stroke()
end

local function drawScytheModel(isEmbedded, isVuln, isEnraged, isP3, isShadowPass, outwardFlip)
  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
  local shaftBotY = isEmbedded and SHAFT_EMBED_BOT_Y or SHAFT_BOT_Y

  vg.push()
  vg.setLineJoin("round")
  vg.setLineCap("round")
  if outwardFlip then
    vg.scale(-1, 1)
  end

  -- 1. Haste principal (y = -70 .. +64, ou +48 quando cravada na pedra)
  POLY_QUAD[1], POLY_QUAD[2] = -SHAFT_HW, SHAFT_TOP_Y
  POLY_QUAD[3], POLY_QUAD[4] =  SHAFT_HW, SHAFT_TOP_Y
  POLY_QUAD[5], POLY_QUAD[6] =  SHAFT_HW, shaftBotY
  POLY_QUAD[7], POLY_QUAD[8] = -SHAFT_HW, shaftBotY

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
  else
    vg.setFillGradient(setLin(gr.steelPlate, -SHAFT_HW, 0, SHAFT_HW, 0))
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setFillGradient(nil)
    vg.setStrokeColor(pal.steelInk)
    vg.setLineWidth(1.45)
    vg.stroke()

    -- Realce sutil longitudinal na face esquerda da haste
    vg.setStrokeColor(pal.steelEdge, 0.34)
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.moveTo(-SHAFT_HW + 1.05, SHAFT_TOP_Y + 2.0)
    vg.lineTo(-SHAFT_HW + 1.05, shaftBotY - 2.0)
    vg.stroke()

    -- 6 amarrações em X (3 acima, 3 abaixo da empunhadura)
    for i = 1, #WRAP_Y do
      local wy = WRAP_Y[i]
      if not isEmbedded or (wy + 4.2 <= shaftBotY) then
        if writeBarQuad(-3.5, wy - 4.0, 3.5, wy + 4.0, 0.85, POLY_QUAD) then
          vg.setFillColor(pal.steelLit)
          tracePolyN(POLY_QUAD, 8)
          vg.fill()
          vg.setStrokeColor(pal.steelInk)
          vg.setLineWidth(0.95)
          vg.stroke()
        end
        if writeBarQuad(-3.5, wy + 4.0, 3.5, wy - 4.0, 0.85, POLY_QUAD) then
          vg.setFillColor(pal.steelLit)
          tracePolyN(POLY_QUAD, 8)
          vg.fill()
          vg.setStrokeColor(pal.steelInk)
          vg.setLineWidth(0.95)
          vg.stroke()
        end
      end
    end

    -- 2 pares de anéis dourados
    for i = 1, #GOLD_RINGS do
      local ry = GOLD_RINGS[i]
      if not isEmbedded or ry < 40.0 then
        POLY_QUAD[1], POLY_QUAD[2] = -4.0, ry - 1.4
        POLY_QUAD[3], POLY_QUAD[4] =  4.0, ry - 1.4
        POLY_QUAD[5], POLY_QUAD[6] =  4.0, ry + 1.4
        POLY_QUAD[7], POLY_QUAD[8] = -4.0, ry + 1.4
        vg.setFillGradient(setLin(gr.goldTrim, -4.0, ry, 4.0, ry))
        tracePolyN(POLY_QUAD, 8)
        vg.fill()
        vg.setFillGradient(nil)
        vg.setStrokeColor(pal.steelInk)
        vg.setLineWidth(1.1)
        vg.stroke()
      end
    end
  end

  -- 2. Pomo em nó celta dourado vazado (oculto quando cravada no solo)
  if not isEmbedded then
    drawCelticPommel(pal, gr, isShadowPass)
  end

  -- 3. Contra-lâmina traseira direita + grande lâmina crescente esquerda
  drawRearCounterBlade(pal, gr, isVuln, isEnraged, isP3, isShadowPass)
  drawMainCrescentBlade(pal, gr, isVuln, isEnraged, isP3, isShadowPass)

  -- 4. Broche losangular dourado com gema ciano central em (0, -72)
  drawCentralBrooch(pal, isVuln, isShadowPass)

  vg.pop()
end

-- ============================================================================
-- 5. API Pública de Renderização das Foices & Chamas Desarmadas
-- ============================================================================
function M.drawFreeScythe(x, y, rot, scale, isEmbedded, isVuln, isEnraged, isP3, isShadowPass, outwardFlip)
  local sc = scale or 1.0
  vg.push()
  vg.translate(x or 0, y or 0)
  if rot and rot ~= 0 then vg.rotate(rot) end
  if sc ~= 1.0 then vg.scale(sc, sc) end
  drawScytheModel(isEmbedded == true, isVuln == true, isEnraged == true, isP3 == true, isShadowPass == true, outwardFlip == true)
  vg.pop()
end

function M.drawOrnateScythe(e, bob, isVuln, isEnraged, collapseProg, frameCount, isP3, isShadowPass)
  local fc = frameCount or (e and e.clothWavePhase and floor(e.clothWavePhase * 30)) or 0
  if isP3 == nil then isP3 = (e and e.isPhase3) == true end
  if isShadowPass == nil then isShadowPass = (e and e._isShadowPass) == true end
  local isDual = (e and (e.hasDualScythes or isP3)) and not (e and e._forceSingleScythe)
  local gx, gy, gripRot = M.getGripPosition(e, bob, isDual, collapseProg, false, fc)

  vg.push()
  vg.translate(gx, gy)
  vg.rotate(gripRot)
  if isDual then vg.scale(0.86, 0.86) end
  drawScytheModel((e and e._isEmbedded) == true, isVuln, isEnraged, isP3, isShadowPass, isDual)
  vg.pop()
end

function M.drawOffhandScythe(e, bob, isVuln, isEnraged, collapseProg, frameCount, isP3, isShadowPass)
  local fc = frameCount or 0
  if isP3 == nil then isP3 = (e and e.isPhase3) == true end
  if isShadowPass == nil then isShadowPass = (e and e._isShadowPass) == true end
  local gx, gy, gripRot = M.getGripPosition(e, bob, true, collapseProg, true, fc)

  vg.push()
  vg.translate(gx, gy)
  vg.rotate(gripRot)
  vg.scale(0.86, 0.86)
  drawScytheModel((e and e._isEmbedded) == true, isVuln, isEnraged or isP3, isP3, isShadowPass, false)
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

  -- 2. Ecos fantasma escuros/turquesa discretos
  for ghost = 2, 1, -1 do
    vg.push()
    vg.rotate((S.angle or 0) - ghost * 0.28)
    vg.mulAlpha(0.14 / ghost)
    vg.translate(-pivX, -pivY)
    vg.scale(scale, scale)
    M.drawOrnateScythe(GHOST_BOSS, 0, false, isEnraged, 0, fc, isP3, false)
    vg.pop()
  end

  -- 3. Anel fino de fumaça/turquesa sombrio (6 arcos rotativos, zero setLineDash)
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
  vg.setStrokeColor(pal.crystalBright, 0.50)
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
    vg.setStrokeColor(pal.crystalHigh, 0.48)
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
    vg.setStrokeColor(pal.crystalBright, 0.48)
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

  -- 6. Foice colossal girando em escala 0.62 (single-scythe)
  vg.push()
  vg.rotate(S.angle or 0)
  vg.translate(-pivX, -pivY)
  vg.scale(scale, scale)
  M.drawOrnateScythe(SPINNING_BOSS, 0, false, isEnraged, 0, fc, isP3, false)
  vg.pop()

  vg.pop()
end

function M.drawUnarmedSoulFlames(e, bob, frameCount)
  if not e or not e.isUnarmed then return end
  local fc = frameCount or 0
  local b = bob or 0
  local isVuln = e.isVulnerable == true or e.actionState == "RECOVERY"
  local isP3 = e.isPhase3 == true
  local isEnraged = e.isEnraged == true or isP3
  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
  local wispCol = (isEnraged or isP3) and pal.soulBright or pal.crystalBright
  local coreCol = (isEnraged or isP3) and pal.soulCore or pal.crystalHigh

  -- Ancorado exatamente nas duas mãos ósseas (+28, -14) e (-25.5, +20)
  local h0x, h0y = 28.0, -14.0 + b
  local h1x, h1y = -25.5, 20.0 + b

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
-- 6. Auto-teste Headless Zero-GC (Fase 2 — Foice Colossal & Mão Frontal)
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
    assert(type(M.drawGripHandOverlay) == "function", "drawGripHandOverlay missing")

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
