-- love-app/src/render/bosses/supremeReaperScythe.lua
-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Fase 3: Foice do Destino Gothic-Ink / Neo-Arcana & Postura Dual-Scythe P3.
-- 100% Zero-GC, estritamente convexa (tri = 0), zero vg.setShadow, suporte a _isShadowPass.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.supremeReaperMaterials")

local M = {}

local sin = math.sin
local cos = math.cos
local atan2 = math.atan2
local floor = math.floor
local max = math.max
local min = math.min
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

local DASH = mats.DASH
local SHARED = mats.SHARED
local POLY_TRI = mats.POLY.TRI
local POLY_QUAD = mats.POLY.QUAD
local POLY_BLADE = mats.POLY.BLADE_SEG

local setLin = mats.setLin
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN
local selectPalette = mats.selectPalette
local drawBeveledReliquaryPlate = mats.drawBeveledReliquaryPlate
local drawSoulGem = mats.drawSoulGem
local drawReliquaryStud = mats.drawReliquaryStud
local drawSpectralEnergyStroke = mats.drawSpectralEnergyStroke
local drawLinkChain = mats.drawLinkChain

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

-- Helper para losango convexo (zero fillRect em partículas/brilhos)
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
-- 1. Dados Geométricos Estáticos (todos estritamente convexos)
-- ============================================================================
local WRAP_Y = { -42, -26, 2, 14 }
local COLLAR_Y = { -56, -14, 24 }

-- Nós da lâmina principal crescente (6 quads convexos + triângulo de ponta em -186, 54)
local BLADE_OUTER = {
  { -6.5, -100 },
  { -34,  -120 },
  { -72,  -116 },
  { -114, -98  },
  { -150, -64  },
  { -174, -18  },
  { -184,  24  },
}
local BLADE_INNER = {
  { -7.5, -84 },
  { -36,  -76 },
  { -70,  -72 },
  { -104, -58 },
  { -134, -32 },
  { -158, -2  },
  { -172,  26 },
}
local BLADE_TIP_X, BLADE_TIP_Y = -186, 54

-- Espinhos dorsais convexos sobre o dorso da lâmina principal
local DORSAL_SPIKES = {
  { -42, -119, -50, -134, -58, -118 },
  { -78, -113, -88, -128, -96, -106 },
  { -116, -96, -127, -110, -134, -80 },
}

-- 4 estalactites cristalinas abaixo da junção
local STALACTITES = {
  { pts = { -32, -76, -37, -56, -42, -76 }, c = "crystalMid",   h = "crystalBright" },
  { pts = { -40, -76, -46, -42, -52, -75 }, c = "crystalDark",  h = "crystalHigh"   },
  { pts = { -49, -75, -55, -54, -60, -74 }, c = "crystalMid",   h = "crystalBright" },
  { pts = { -57, -74, -62, -62, -66, -73 }, c = "crystalDeep",  h = "crystalMid"    },
}

-- 4 facetas de base + 6 facetas do canal cristalino (10 facetas totais)
local BASE_CRYSTAL_FACETS = {
  { pts = { -11, -96, -28, -114, -44, -106, -28, -92 }, c = "crystalBright", h = "crystalHigh"   },
  { pts = { -13, -88, -28, -92,  -42, -84,  -25, -80 }, c = "crystalMid",    h = "crystalBright" },
  { pts = { -25, -80, -42, -84,  -34, -76,  -18, -77 }, c = "crystalDark",   h = "crystalMid"    },
  { pts = { -44, -106, -54, -100, -56, -82, -42, -84 }, c = "crystalDeep",   h = "crystalDark"   },
}

local CHANNEL_CRYSTAL_FACETS = {
  { pts = { -54, -100, -76, -96, -78, -80, -56, -82 }, c = "crystalBright", h = "crystalHigh"   },
  { pts = { -76, -96, -102, -86, -100, -70, -78, -80 }, c = "crystalMid",    h = "crystalBright" },
  { pts = { -102, -86, -126, -72, -122, -56, -100, -70 }, c = "crystalBright", h = "crystalGlint"  },
  { pts = { -126, -72, -148, -48, -142, -32, -122, -56 }, c = "crystalMid",    h = "crystalBright" },
  { pts = { -148, -48, -166, -18, -156, -4,  -142, -32 }, c = "crystalDark",   h = "crystalMid"    },
  { pts = { -166, -18, -176,  14, -168,  22, -156, -4  }, c = "crystalBright", h = "crystalHigh"   },
}

-- 6 micro-brilhos em losango ao longo do canal cristalino
local GLINTS = {
  { -28, -108 },
  { -44, -92  },
  { -72, -88  },
  { -104, -78 },
  { -134, -60 },
  { -162, -12 },
}

-- Contra-lâmina traseira (3 quads convexos + ponta triangular)
local REAR_OUTER = {
  { 6.5, -100 },
  { 26,  -104 },
  { 44,  -88  },
  { 56,  -62  },
}
local REAR_INNER = {
  { 7.5, -86 },
  { 24,  -78 },
  { 38,  -66 },
  { 48,  -52 },
}
local REAR_TIP_X, REAR_TIP_Y = 62, -34

local REAR_CRYSTAL_FACETS = {
  { pts = { 14, -96, 30, -99, 44, -80, 26, -84 }, c = "crystalBright", h = "crystalHigh" },
  { pts = { 26, -84, 44, -80, 50, -64, 34, -70 }, c = "crystalMid",    h = "crystalDark" },
}

-- Lâmina secundária de plasma P2/P3 (3 quads convexos + ponta)
local PLASMA_OUTER = {
  { 54, -56 },
  { 78, -32 },
  { 102, 4  },
  { 122, 40 },
}
local PLASMA_INNER = {
  { 48, -52 },
  { 66, -24 },
  { 86,  6  },
  { 102, 30 },
}

-- Mocks reutilizáveis (single scythe obrigatório no boomerang)
local GHOST_BOSS = { scytheAngle = 0, scytheGlow = 0.45, crankAngle = 0, _forceSingleScythe = true }
local SPINNING_BOSS = { scytheAngle = 0, scytheGlow = 0.85, crankAngle = 0, _forceSingleScythe = true }

-- ============================================================================
-- 2. API de Acoplamento de Pegada (usada pelo renderer para braços/manoplas)
-- ============================================================================
function M.getGripPosition(e, bob, isDual, collapseProg, isOffhand, frameCount)
  local b = bob or 0
  local cp = collapseProg or 0
  local fc = frameCount or 0
  local baseAng = (e and e.scytheAngle) or -0.45

  if not isDual then
    return mats.SCYTHE_PIVOT_X, mats.SCYTHE_PIVOT_Y + b + cp * 14, baseAng
  end

  local spreadAng = 0.22 + (baseAng + 0.45) * 0.55
  if not isOffhand then
    return mats.DUAL_SCYTHE_PIVOT_X, mats.DUAL_SCYTHE_PIVOT_Y + b + cp * 14, spreadAng
  end
  return -mats.DUAL_SCYTHE_PIVOT_X, mats.DUAL_SCYTHE_PIVOT_Y + b + cp * 14, -spreadAng + sin(fc * 0.11) * 0.14
end

-- ============================================================================
-- 3. Sub-rotinas Internas (Zero-GC, estritamente convexas)
-- ============================================================================
local function drawFacetList(list, pal, lw)
  vg.setLineWidth(lw or 1.3)
  for i = 1, #list do
    local f = list[i]
    local pts = f.pts
    local n = #pts
    if n == 6 then
      POLY_TRI[1], POLY_TRI[2] = pts[1], pts[2]
      POLY_TRI[3], POLY_TRI[4] = pts[3], pts[4]
      POLY_TRI[5], POLY_TRI[6] = pts[5], pts[6]
      vg.setFillColor(pal[f.c])
      tracePolyN(POLY_TRI, 6)
      vg.fill()
      vg.setStrokeColor(pal[f.h])
      vg.stroke()
    else
      POLY_QUAD[1], POLY_QUAD[2] = pts[1], pts[2]
      POLY_QUAD[3], POLY_QUAD[4] = pts[3], pts[4]
      POLY_QUAD[5], POLY_QUAD[6] = pts[5], pts[6]
      POLY_QUAD[7], POLY_QUAD[8] = pts[7], pts[8]
      vg.setFillColor(pal[f.c])
      tracePolyN(POLY_QUAD, 8)
      vg.fill()
      vg.setStrokeColor(pal[f.h])
      vg.stroke()
    end
  end
end

local function drawIntegratedScales(e, pal, isVuln)
  local tilt = clamp((e and e.scalesTilt) or 0, -0.35, 0.35)
  vg.push()
  vg.translate(0, -84)
  vg.rotate(tilt)

  -- Travessa gótica curta integrada ao colarinho superior
  vg.setStrokeColor(pal.goldShadow)
  vg.setLineWidth(2.6)
  vg.beginPath()
  vg.moveTo(-13, 2); vg.lineTo(0, -1); vg.lineTo(13, 2)
  vg.stroke()
  vg.setStrokeColor(pal.goldLit)
  vg.setLineWidth(1.25)
  vg.stroke()

  -- Correntes simétricas curtas (5px) + 2 pingentes cristalinos
  vg.setStrokeColor(pal.goldDark)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(-13, 2); vg.lineTo(-13, 7)
  vg.moveTo( 13, 2); vg.lineTo( 13, 7)
  vg.stroke()

  if isVuln then
    drawDiamond(-13, 9.2, 2.1, 2.8, pal.crystalMid, pal.ink, 0.8)
    drawDiamond( 13, 9.2, 2.1, 2.8, pal.crystalMid, pal.ink, 0.8)
  else
    drawDiamond(-13, 9.2, 2.1, 2.9, pal.crystalHigh, pal.goldDark, 0.8)
    drawDiamond( 13, 9.2, 2.1, 2.9, pal.goldHi, pal.goldDark, 0.8)
  end

  drawReliquaryStud(0, -1, 1.8, pal, 0)
  vg.pop()
end

local function drawPendulumCenser(e, pal, isGlow)
  local cAng = clamp((e and e.crankAngle) or 0, -0.75, 0.75)
  vg.push()
  vg.translate(0, 44)
  vg.rotate(cAng)

  -- Corrente de 3 elos (len = 13px)
  drawLinkChain(0, 0, 0, 13, 0, 3, pal)

  -- Reliquário / ampulheta bicônica compacta (y = 13..22 -> y total <= +66)
  POLY_QUAD[1], POLY_QUAD[2] = 0, 12.5
  POLY_QUAD[3], POLY_QUAD[4] = 4.4, 17.5
  POLY_QUAD[5], POLY_QUAD[6] = 0, 22.0
  POLY_QUAD[7], POLY_QUAD[8] = -4.4, 17.5
  vg.setFillColor(pal.steelDark)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  vg.setStrokeColor(pal.goldLit)
  vg.setLineWidth(1.1)
  vg.stroke()

  drawSoulGem(0, 17.5, 2.4, 3.4, pal, isGlow and 0.9 or 0.25)
  vg.pop()
end

local function traceBladeQuad(outer, inner, idx)
  local o0, o1 = outer[idx], outer[idx + 1]
  local i1, i0 = inner[idx + 1], inner[idx]
  POLY_BLADE[1], POLY_BLADE[2] = o0[1], o0[2]
  POLY_BLADE[3], POLY_BLADE[4] = o1[1], o1[2]
  POLY_BLADE[5], POLY_BLADE[6] = i1[1], i1[2]
  POLY_BLADE[7], POLY_BLADE[8] = i0[1], i0[2]
end

local function drawScytheModel(e, isVuln, isEnraged, isP3, fc, isShadowPass, outwardFlip)
  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
  local isGlow = (e and e.scytheGlow and e.scytheGlow > 0) or false
  local isEmbedded = (e and e._isEmbedded) == true
  local shaftBotY = isEmbedded and 32 or 44
  local glowAmt = isGlow and 0.9 or 0.25

  vg.push()
  if outwardFlip then
    vg.scale(-1, 1)
  end

  -- 1. Haste chanfrada (y = -86..+44 ou +32 quando cravada no piso) + ponta lanceta (+44..+58)
  POLY_QUAD[1], POLY_QUAD[2] = -3.2, -86
  POLY_QUAD[3], POLY_QUAD[4] =  3.2, -86
  POLY_QUAD[5], POLY_QUAD[6] =  3.2,  shaftBotY
  POLY_QUAD[7], POLY_QUAD[8] = -3.2,  shaftBotY

  -- Ponta lanceta do pomo
  POLY_TRI[1], POLY_TRI[2] = -3.4, 44
  POLY_TRI[3], POLY_TRI[4] =  3.4, 44
  POLY_TRI[5], POLY_TRI[6] =  0.0, 58

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8); vg.fill()
    if not isEmbedded then
      tracePolyN(POLY_TRI, 6); vg.fill()
    end
  else
    vg.setFillGradient(setLin(gr.steelPlate, -3.2, 0, 3.2, 0))
    tracePolyN(POLY_QUAD, 8); vg.fill()
    vg.setFillGradient(nil)
    vg.setStrokeColor(pal.steelInk); vg.setLineWidth(1.5); vg.stroke()
    vg.setStrokeColor(pal.steelEdge, 0.55); vg.setLineWidth(0.9)
    vg.beginPath(); vg.moveTo(-2.2, -85); vg.lineTo(-2.2, shaftBotY - 1); vg.stroke()

    -- Ponta lanceta chanfrada (oculta quando cravada na pedra)
    if not isEmbedded then
      drawBeveledReliquaryPlate(POLY_TRI, 6, gr.steelPlate, -3.4, 44, 3.4, 58, pal, 1.1, nil, 0, 1, 5, nil, nil, 0)
    end

    -- 4 amarrações em X
    vg.setStrokeColor(pal.steelInk)
    vg.setLineWidth(2.4)
    vg.beginPath()
    for i = 1, #WRAP_Y do
      local wy = WRAP_Y[i]
      if not isEmbedded or wy < shaftBotY - 4 then
        vg.moveTo(-3.8, wy - 4.2); vg.lineTo(3.8, wy + 4.2)
        vg.moveTo(-3.8, wy + 4.2); vg.lineTo(3.8, wy - 4.2)
      end
    end
    vg.stroke()
    vg.setStrokeColor(pal.steelLit)
    vg.setLineWidth(1.2)
    vg.stroke()

    -- 3 colarinhos reliquários (y = -56, -14, +24)
    for i = 1, #COLLAR_Y do
      local cy = COLLAR_Y[i]
      if not isEmbedded or cy <= 20 then
        POLY_QUAD[1], POLY_QUAD[2] = -5.4, cy - 4.0
        POLY_QUAD[3], POLY_QUAD[4] =  5.4, cy - 4.0
        POLY_QUAD[5], POLY_QUAD[6] =  4.8, cy + 4.0
        POLY_QUAD[7], POLY_QUAD[8] = -4.8, cy + 4.0
        drawBeveledReliquaryPlate(POLY_QUAD, 8, gr.steelPlate, -5.4, cy - 4, 5.4, cy + 4, pal, 1.2, nil, 0, 1, 3, nil, nil, 0)
        if i == 2 then
          drawSoulGem(0, cy, 2.0, 2.8, pal, glowAmt)
        else
          drawReliquaryStud(0, cy, 1.9, pal, glowAmt * 0.4)
        end
      end
    end

    -- Turíbulo / ampulheta pendular (oculto quando cravada no piso)
    if not isEmbedded then
      drawPendulumCenser(e, pal, isGlow)
    end

    -- Balança integrada no colarinho superior
    drawIntegratedScales(e, pal, isVuln)
  end

  -- 2. Encaixe superior catedral (y = -86..-100) + astrolábio rúnico
  POLY_QUAD[1], POLY_QUAD[2] = -6.8, -100
  POLY_QUAD[3], POLY_QUAD[4] =  6.8, -100
  POLY_QUAD[5], POLY_QUAD[6] =  8.0,  -86
  POLY_QUAD[7], POLY_QUAD[8] = -8.0,  -86
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8); vg.fill()
  else
    drawBeveledReliquaryPlate(POLY_QUAD, 8, gr.steelPlate, -8, -100, 8, -86, pal, 1.35, nil, 0, 1, 3, nil, nil, isGlow and 0.8 or 0)

    vg.push()
    vg.translate(0, -93)
    vg.rotate((e and e.astrolabeAngle) or 0)
    vg.setStrokeColor(pal.goldShadow); vg.setLineWidth(2.2); vg.strokeCircle(0, 0, 10.2, 18)
    vg.setStrokeColor(pal.goldLit); vg.setLineWidth(1.1); vg.strokeCircle(0, 0, 10.2, 18)
    vg.setStrokeColor(pal.soulBright, 0.85); vg.setLineWidth(1.2)
    vg.beginPath()
    for a = 0, 3 do
      local aa = a * (PI * 0.5)
      local ca, sa = cos(aa), sin(aa)
      vg.moveTo(ca * 7.2, sa * 7.2)
      vg.lineTo(ca * 13.0, sa * 13.0)
    end
    vg.stroke()
    vg.pop()

    drawSoulGem(0, -93, 2.7, 3.6, pal, glowAmt)
  end

  -- 3. Bloco monumental das lâminas em 50% (100% convexo, tri = 0)
  vg.push()
  vg.translate(0, -94)
  vg.scale(0.5, 0.5)
  vg.translate(0, 94)

  -- 3A. Contra-lâmina traseira (3 quads + ponta triangular)
  for i = 1, 3 do
    traceBladeQuad(REAR_OUTER, REAR_INNER, i)
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_BLADE, 8); vg.fill()
    else
      vg.setFillGradient(setLin(gr.steelPlate, REAR_OUTER[i][1], REAR_OUTER[i][2], REAR_INNER[i + 1][1], REAR_INNER[i + 1][2]))
      tracePolyN(POLY_BLADE, 8); vg.fill()
      vg.setFillGradient(nil)
      vg.setStrokeColor(pal.steelInk); vg.setLineWidth(2.6); vg.stroke()
    end
  end
  POLY_TRI[1], POLY_TRI[2] = REAR_OUTER[4][1], REAR_OUTER[4][2]
  POLY_TRI[3], POLY_TRI[4] = REAR_TIP_X, REAR_TIP_Y
  POLY_TRI[5], POLY_TRI[6] = REAR_INNER[4][1], REAR_INNER[4][2]
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_TRI, 6); vg.fill()
  else
    vg.setFillColor(pal.steelMid)
    tracePolyN(POLY_TRI, 6); vg.fill()
    vg.setStrokeColor(pal.steelInk); vg.setLineWidth(2.4); vg.stroke()
    drawFacetList(REAR_CRYSTAL_FACETS, pal, 1.4)

    -- Fio metálico da contra-lâmina
    vg.setStrokeColor(pal.steelEdge); vg.setLineWidth(2.6)
    vg.beginPath()
    vg.moveTo(REAR_TIP_X, REAR_TIP_Y)
    for i = 4, 1, -1 do
      vg.lineTo(REAR_INNER[i][1], REAR_INNER[i][2])
    end
    vg.stroke()
    vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.2); vg.stroke()
  end

  -- 3B. Lâmina secundária de plasma P2/P3 (sem vg.setShadow)
  if not isShadowPass and not isVuln and (isEnraged or isP3) then
    for i = 1, 3 do
      traceBladeQuad(PLASMA_OUTER, PLASMA_INNER, i)
      vg.setFillGradient(setLin(gr.scythePlasma, PLASMA_INNER[i][1], PLASMA_INNER[i][2], PLASMA_OUTER[i + 1][1], PLASMA_OUTER[i + 1][2]))
      tracePolyN(POLY_BLADE, 8); vg.fill()
      vg.setFillGradient(nil)
    end
    vg.beginPath()
    vg.moveTo(PLASMA_OUTER[1][1], PLASMA_OUTER[1][2])
    for i = 2, 4 do
      vg.lineTo(PLASMA_OUTER[i][1], PLASMA_OUTER[i][2])
    end
    vg.lineTo(134 + sin(fc * 0.36) * 5, 52)
    drawSpectralEnergyStroke(pal, isP3 and 3.0 or 2.2, 0.45, isP3 and 0.96 or 0.78)
  end

  -- 3C. 4 estalactites cristalinas
  if isShadowPass then
    vg.setFillColor(pal.ink)
    for i = 1, #STALACTITES do
      local p = STALACTITES[i].pts
      POLY_TRI[1], POLY_TRI[2], POLY_TRI[3], POLY_TRI[4], POLY_TRI[5], POLY_TRI[6] = p[1], p[2], p[3], p[4], p[5], p[6]
      tracePolyN(POLY_TRI, 6); vg.fill()
    end
  else
    drawFacetList(STALACTITES, pal, 1.5)
  end

  -- 3D. Espinhos dorsais da lâmina principal (3 triângulos convexos)
  for i = 1, #DORSAL_SPIKES do
    local s = DORSAL_SPIKES[i]
    POLY_TRI[1], POLY_TRI[2] = s[1], s[2]
    POLY_TRI[3], POLY_TRI[4] = s[3], s[4]
    POLY_TRI[5], POLY_TRI[6] = s[5], s[6]
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_TRI, 6); vg.fill()
    else
      vg.setFillColor(pal.steelMid)
      tracePolyN(POLY_TRI, 6); vg.fill()
      vg.setStrokeColor(pal.steelInk); vg.setLineWidth(2.6); vg.stroke()
      vg.setStrokeColor(pal.steelEdge, 0.72); vg.setLineWidth(1.2)
      vg.beginPath(); vg.moveTo(s[1], s[2]); vg.lineTo(s[3], s[4]); vg.stroke()
    end
  end

  -- 3E. Corpo principal da lâmina crescente (6 quads convexos + ponta)
  for i = 1, 6 do
    traceBladeQuad(BLADE_OUTER, BLADE_INNER, i)
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_BLADE, 8); vg.fill()
    else
      vg.setFillGradient(setLin(gr.steelPlate, BLADE_OUTER[i][1], BLADE_OUTER[i][2], BLADE_INNER[i][1], BLADE_INNER[i][2]))
      tracePolyN(POLY_BLADE, 8); vg.fill()
      vg.setFillGradient(nil)
      vg.setStrokeColor(pal.steelInk); vg.setLineWidth(3.0); vg.stroke()
    end
  end

  -- Ponta da lâmina crescente + rebarba gótica no colarinho
  POLY_TRI[1], POLY_TRI[2] = BLADE_OUTER[7][1], BLADE_OUTER[7][2]
  POLY_TRI[3], POLY_TRI[4] = BLADE_INNER[7][1], BLADE_INNER[7][2]
  POLY_TRI[5], POLY_TRI[6] = BLADE_TIP_X, BLADE_TIP_Y
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_TRI, 6); vg.fill()
    POLY_TRI[1], POLY_TRI[2] = -7.5, -84
    POLY_TRI[3], POLY_TRI[4] = -24, -76
    POLY_TRI[5], POLY_TRI[6] = -16, -60
    tracePolyN(POLY_TRI, 6); vg.fill()
    vg.pop()
    vg.pop()
    return
  end

  vg.setFillColor(pal.steelLit)
  tracePolyN(POLY_TRI, 6); vg.fill()
  vg.setStrokeColor(pal.steelInk); vg.setLineWidth(2.6); vg.stroke()

  -- Rebarba gótica no colarinho inferior
  POLY_TRI[1], POLY_TRI[2] = -7.5, -84
  POLY_TRI[3], POLY_TRI[4] = -24, -76
  POLY_TRI[5], POLY_TRI[6] = -16, -60
  drawBeveledReliquaryPlate(POLY_TRI, 6, gr.steelPlate, -24, -84, -7.5, -60, pal, 2.0, nil, 0, 1, 5, nil, nil, 0)

  -- Bisel metálico no dorso da lâmina
  vg.setStrokeColor(pal.steelLit); vg.setLineWidth(2.6)
  vg.beginPath()
  vg.moveTo(BLADE_OUTER[1][1], BLADE_OUTER[1][2])
  for i = 2, 7 do
    vg.lineTo(BLADE_OUTER[i][1], BLADE_OUTER[i][2])
  end
  vg.lineTo(BLADE_TIP_X, BLADE_TIP_Y)
  vg.stroke()

  -- 3F. 10 facetas cristalinas sincronizadas com a fase (P1 turquesa, P2 rubi, P3 eclipse, Vuln ardósia)
  drawFacetList(BASE_CRYSTAL_FACETS, pal, 1.5)
  drawFacetList(CHANNEL_CRYSTAL_FACETS, pal, 1.5)

  -- 6 micro-brilhos em losango
  for i = 1, #GLINTS do
    local g = GLINTS[i]
    drawDiamond(g[1], g[2], 2.8, 3.8, pal.crystalGlint, nil, 0)
  end

  -- Veio de energia líquida no canal cristalino
  vg.beginPath()
  vg.moveTo(-46, -94)
  vg.lineTo(-76, -86)
  vg.lineTo(-108, -74)
  vg.lineTo(-136, -52)
  vg.lineTo(-158, -18)
  vg.lineTo(-174,  18)
  if isVuln then
    vg.setStrokeColor(pal.crystalHigh, 0.55)
    vg.setLineWidth(2.0)
    vg.stroke()
  else
    drawSpectralEnergyStroke(pal, isGlow and 3.0 or 2.2, 0.42, isGlow and 0.98 or 0.78)
  end

  -- 3G. Fio cortante chanfrado (6 quads convexos ao longo da borda interna)
  for i = 1, 6 do
    local ox0, oy0 = BLADE_OUTER[i][1], BLADE_OUTER[i][2]
    local ox1, oy1 = BLADE_OUTER[i + 1][1], BLADE_OUTER[i + 1][2]
    local ix0, iy0 = BLADE_INNER[i][1], BLADE_INNER[i][2]
    local ix1, iy1 = BLADE_INNER[i + 1][1], BLADE_INNER[i + 1][2]
    POLY_BLADE[1], POLY_BLADE[2] = ix0 + (ox0 - ix0) * 0.24, iy0 + (oy0 - iy0) * 0.24
    POLY_BLADE[3], POLY_BLADE[4] = ix1 + (ox1 - ix1) * 0.24, iy1 + (oy1 - iy1) * 0.24
    POLY_BLADE[5], POLY_BLADE[6] = ix1, iy1
    POLY_BLADE[7], POLY_BLADE[8] = ix0, iy0
    vg.setFillGradient(setLin(gr.scytheEdge, POLY_BLADE[1], POLY_BLADE[2], ix1, iy1))
    tracePolyN(POLY_BLADE, 8); vg.fill()
    vg.setFillGradient(nil)
  end

  -- Fio luminoso da lâmina (intensificado quando scytheGlow > 0)
  vg.beginPath()
  vg.moveTo(BLADE_TIP_X, BLADE_TIP_Y)
  for i = 7, 1, -1 do
    vg.lineTo(BLADE_INNER[i][1], BLADE_INNER[i][2])
  end
  if isGlow and not isVuln then
    drawSpectralEnergyStroke(pal, 3.8, 0.50, 0.95)
  else
    vg.setStrokeColor(pal.steelEdge); vg.setLineWidth(3.0); vg.stroke()
    vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.4); vg.stroke()
  end

  -- Destelho em losango na ponta da foice
  drawDiamond(BLADE_TIP_X, BLADE_TIP_Y, 5.2, 7.6, "#ffffff", pal.steelInk, 1.0)

  vg.pop() -- fim do bloco 50%
  vg.pop() -- fim do espelhamento outwardFlip
end

-- ============================================================================
-- 4. API Pública de Renderização das Foices & Chamas Desarmadas
-- ============================================================================
function M.drawOrnateScythe(e, bob, isVuln, isEnraged, collapseProg, frameCount, isP3, isShadowPass)
  local fc = frameCount or (e and e.clothWavePhase and floor(e.clothWavePhase * 30)) or 0
  if isP3 == nil then isP3 = (e and e.isPhase3) == true end
  if isShadowPass == nil then isShadowPass = (e and e._isShadowPass) == true end
  local isDual = (e and (e.hasDualScythes or isP3)) and not (e and e._forceSingleScythe)
  local gx, gy, gripRot = M.getGripPosition(e, bob, isDual, collapseProg, false, fc)

  vg.push()
  vg.translate(gx, gy)
  vg.rotate(gripRot)
  drawScytheModel(e, isVuln, isEnraged, isP3, fc, isShadowPass, isDual)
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
  drawScytheModel(e, isVuln, isEnraged or isP3, isP3, fc, isShadowPass, false)
  vg.pop()
end

function M.drawBoomerangScythe(e, frameCount)
  local S = e and e.boomerangScythe
  if not S or not S.active then return end
  local fc = frameCount or 0
  local r = S.radius or 34
  local isP3 = (e and e.isPhase3) == true
  local isEnraged = (e and e.isEnraged) == true or isP3
  local pal = selectPalette(false, isEnraged, isP3)
  local pivX = mats.SCYTHE_PIVOT_X * 0.7
  local pivY = mats.SCYTHE_PIVOT_Y * 0.7

  vg.push()
  vg.translate(S.x or 0, S.y or 0)

  -- 1. Ecos espectrais em rotação
  for ghost = 2, 1, -1 do
    vg.push()
    vg.rotate((S.angle or 0) - ghost * 0.28)
    vg.mulAlpha(0.16 / ghost)
    vg.translate(-pivX, -pivY)
    vg.scale(0.7, 0.7)
    GHOST_BOSS.scytheGlow = 0.45
    M.drawOrnateScythe(GHOST_BOSS, 0, false, isEnraged, 0, fc, isP3, false)
    vg.pop()
  end

  -- 2. Anel tracejado de velocidade (6 arcos rotativos Zero-GC, sem setLineDash)
  local ringRot = fc * 0.11
  vg.setStrokeColor(pal.soulBright, 0.56)
  vg.setLineWidth(2.4)
  for seg = 0, 5 do
    local a0 = ringRot + seg * (TAU / 6)
    vg.beginPath()
    vg.arc(0, 0, r, a0, a0 + 0.62, false, 6)
    vg.stroke()
  end

  -- 3. Disco de serra na fase GRINDING
  if S.state == "GRINDING" then
    local grindR = r + sin(fc * 0.4) * 4
    vg.setFillGradient(setRad(SHARED.grindSaw, 0, 0, 4, 0, 0, grindR))
    vg.fillCircle(0, 0, grindR, 26)
    vg.setFillGradient(nil)

    local tRot = fc * 0.45
    vg.beginPath()
    for t = 0, 11 do
      local ta = tRot + (t * TAU) / 12
      local ca, sa = cos(ta), sin(ta)
      vg.moveTo(ca * (grindR * 0.58), sa * (grindR * 0.58))
      vg.lineTo(ca * grindR, sa * grindR)
    end
    drawSpectralEnergyStroke(pal, 1.8, 0.55, 0.90)
  end

  -- 4. Rastro de retorno (3 traços animados Zero-GC, sem setLineDash)
  if S.state == "RETURNING" then
    local toBossAng = atan2((e.y or 0) - (S.y or 0), (e.x or 0) - (S.x or 0))
    local ca, sa = cos(toBossAng), sin(toBossAng)
    local phase = (fc * 0.08) % 1
    vg.setStrokeColor(pal.soulBright, 0.62)
    vg.setLineWidth(3.0)
    vg.beginPath()
    for seg = 0, 2 do
      local d0 = ((seg + phase) / 3) * 60
      local d1 = min(60, d0 + 11)
      vg.moveTo(ca * d0, sa * d0)
      vg.lineTo(ca * d1, sa * d1)
    end
    vg.stroke()
  end

  -- 5. Foice principal giratória em 0.7x (sempre single-scythe)
  vg.push()
  vg.rotate(S.angle or 0)
  vg.translate(-pivX, -pivY)
  vg.scale(0.7, 0.7)
  SPINNING_BOSS.scytheGlow = (S.state == "GRINDING") and 1.0 or 0.85
  SPINNING_BOSS.crankAngle = sin(fc * 0.3) * 0.45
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

  -- Ancorado exatamente nas manoplas refatoradas
  local h0x, h0y = 34, -8 + b
  local h1x, h1y = -16, 10 + b

  -- 1. Arco espectral conectando as duas manoplas
  if floor(fc) % 2 == 0 then
    local jx = sin(fc * 1.73) * 4
    local jy = cos(fc * 2.19) * 4
    vg.beginPath()
    vg.moveTo(h1x, h1y)
    vg.lineTo((h0x + h1x) * 0.5 + jx, (h0y + h1y) * 0.5 + jy)
    vg.lineTo(h0x, h0y)
    drawSpectralEnergyStroke(pal, 1.8, 0.45, 0.88)
  end

  -- 2. Chamas convexas em losango + auréola radial nas palmas
  for i = 0, 1 do
    local hx = (i == 0) and h0x or h1x
    local hy = (i == 0) and h0y or h1y
    local pulse = sin(fc * 0.22 + i * 2) * 3
    local flameR = 14 + pulse

    vg.setFillGradient(setRad(gr.soulAura, hx, hy, 1, hx, hy, flameR))
    vg.fillCircle(hx, hy, flameR, 18)
    vg.setFillGradient(nil)

    -- Língua de chama externa (losango convexo inclinado)
    local sway = sin(fc * 0.3 + i) * 3.2
    POLY_QUAD[1], POLY_QUAD[2] = hx + sway, hy - 20 - pulse
    POLY_QUAD[3], POLY_QUAD[4] = hx + 5.2, hy - 5.5
    POLY_QUAD[5], POLY_QUAD[6] = hx, hy + 3.0
    POLY_QUAD[7], POLY_QUAD[8] = hx - 5.2, hy - 5.5
    vg.setFillColor(pal.soulGlow, 0.72)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()

    -- Núcleo interno brilhante
    drawDiamond(hx + sway * 0.4, hy - 6.5, 2.4, 5.8 + pulse * 0.25, pal.soulCore, nil, 0)

    -- Centelhas orbitais em losango (sem fillRect)
    for p = 0, 1 do
      local pAng = fc * 0.15 + p * PI + i
      drawDiamond(hx + cos(pAng) * 11, hy + sin(pAng) * 11, 1.8, 2.6, "#ffffff", nil, 0)
    end
  end

  -- 3. Flash de disparo de dardo de alma
  if e.unarmedDartTimer ~= nil and e.unarmedDartTimer <= 6 then
    drawDiamond(h0x + 8, h0y, 7.5, 11.5, "#ffffff", pal.soulBright, 1.4)
    vg.beginPath()
    vg.moveTo(h0x, h0y)
    vg.lineTo(h0x + 28, h0y)
    drawSpectralEnergyStroke(pal, 2.8, 0.50, 0.96)
  end
end

-- ============================================================================
-- 5. Auto-teste Headless Zero-GC (Fase 3 — sem screenshots)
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
    -- 1. Verificação da API de pegada (single vs dual P3 simétrica)
    local sgx, sgy, srot = M.getGripPosition({ scytheAngle = -0.45 }, 2, false, 0, false, 0)
    assert(sgx == mats.SCYTHE_PIVOT_X and sgy == mats.SCYTHE_PIVOT_Y + 2 and srot == -0.45, "single grip mismatch")
    local rgx, rgy, rrot = M.getGripPosition({ scytheAngle = -0.45 }, 0, true, 0, false, 0)
    local lgx, lgy, lrot = M.getGripPosition({ scytheAngle = -0.45 }, 0, true, 0, true, 0)
    assert(rgx == mats.DUAL_SCYTHE_PIVOT_X and lgx == -mats.DUAL_SCYTHE_PIVOT_X, "dual grip X mismatch")
    assert(rgy == lgy and rrot > 0 and lrot < 0, "dual grip outward symmetry failed")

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
      x = 128, y = 140, radius = 44, facing = 1,
      actionState = "IDLE", wingSpan = 0.90, wingFlap = 0.06,
      scytheAngle = -0.42, scytheGlow = 0.8, crankAngle = 0.2, scalesTilt = 0.14,
      astrolabeAngle = 0.5, jawDrop = 0.22, eyePulse = 0.65, haloAngle = 0.4,
      clothWavePhase = 0.35, tilt = 0.08, headTilt = 0.04, floatBob = 2.0,
      collapseProgress = 0.0, isUnarmed = false, unarmedDartTimer = 3,
      boomerangScythe = { active = true, x = 140, y = 110, angle = 0.8, radius = 34, state = "OUT" },
      lanterns = {}, ghostTrail = {}, afterImages = {}, eyeTrails = {}, triadClones = {},
    }

    -- Smoke test em todos os estados da foice, boomerang e desarmado
    local states = {
      { isVuln = false, isEnraged = false, isP3 = false, bState = "OUT",       unarmed = false },
      { isVuln = false, isEnraged = true,  isP3 = false, bState = "GRINDING",  unarmed = false },
      { isVuln = false, isEnraged = true,  isP3 = true,  bState = "RETURNING", unarmed = false },
      { isVuln = true,  isEnraged = false, isP3 = false, bState = "OUT",       unarmed = false },
      { isVuln = false, isEnraged = false, isP3 = false, bState = "OUT",       unarmed = true  },
    }
    for i = 1, #states do
      local st = states[i]
      mock.isVulnerable = st.isVuln
      mock.isEnraged = st.isEnraged
      mock.isPhase3 = st.isP3
      mock.hasDualScythes = st.isP3
      mock.isUnarmed = st.unarmed
      mock.boomerangScythe.state = st.bState
      mock.unarmedDartTimer = (i == 5) and 3 or 20
      vg.reset(); vg.push(); vg.translate(128, 140)
      if st.unarmed then
        M.drawUnarmedSoulFlames(mock, 2, 20 + i)
      else
        M.drawOrnateScythe(mock, 2, st.isVuln, st.isEnraged, 0, 20 + i, st.isP3, false)
        M.drawOrnateScythe(mock, 2, st.isVuln, st.isEnraged, 0, 20 + i, st.isP3, true)
        if st.isP3 then
          M.drawOffhandScythe(mock, 2, st.isVuln, st.isEnraged, 0, 20 + i, true, false)
          M.drawOffhandScythe(mock, 2, st.isVuln, st.isEnraged, 0, 20 + i, true, true)
        end
      end
      vg.pop()
      vg.reset()
      M.drawBoomerangScythe(mock, 20 + i)
    end
    assert(shadowCalls == 0, "Expected shadowCalls=0 in Phase 3 scythe module, got " .. tostring(shadowCalls))

    -- Zero-GC & Convexidade estrita (corpo + foices + boomerang + desarmado)
    local function runStep(f)
      local m = f % 6
      local isV = (m == 3)
      local isE = (m == 1 or m == 2)
      local isP = (m == 2)
      local isSh = (m == 4)
      local isUn = (m == 5)
      local pal, gr = selectPalette(isV, isE, isP)
      local bob = sin(f * 0.08) * 4
      mock.isVulnerable = isV
      mock.isEnraged = isE
      mock.isPhase3 = isP
      mock.hasDualScythes = isP
      mock.isUnarmed = isUn
      mock.scytheAngle = -0.45 + sin(f * 0.13) * 0.35
      mock.crankAngle = sin(f * 0.19) * 0.65
      mock.scalesTilt = sin(f * 0.15) * 0.28
      mock.astrolabeAngle = f * 0.06
      mock.scytheGlow = (f % 3 == 0) and 0.9 or 0.0
      mock.tilt = sin(f * 0.17) * 0.18
      mock.jawDrop = 0.22 + sin(f * 0.13) * 0.20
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
        if isP then
          M.drawOffhandScythe(mock, bob, isV, isE, 0, f, isP, isSh)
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
    assert(triCalls == 0, "Expected tri=0 in Phase 3 combined render, got " .. tostring(triCalls))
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
  print(string.format("[UNIT BOSS4 FASE3 ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d smoke=P1/P2/P3/Vuln/Shadow/Boomerang/Unarmed", deltaKb, triCalls, shadowCalls))
  return true
end

return M
