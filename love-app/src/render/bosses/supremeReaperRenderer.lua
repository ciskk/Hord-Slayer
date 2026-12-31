-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Master Gothic-Ink / Neo-Arcane Renderer (Fase 2 — Corpo Principal & 6 Asas Serafínicas).
-- Zero-GC, estritamente convexo (tri = 0), sem vg.setShadow, suporte a _isShadowPass.

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")
local mats = require("src.render.bosses.supremeReaperMaterials")
local scythe = require("src.render.bosses.supremeReaperScythe")
local fx = require("src.render.bosses.supremeReaperEffects")

local M = {}

local BODY_SCALE = mats.BODY_SCALE
local INTRO_DURATION = mats.INTRO_DURATION
local WING_DEFS = mats.WING_DEFS
local RIB_DEFS = mats.RIB_DEFS
local SHARD_ORBIT_DEFS = mats.SHARD_ORBIT_DEFS
local DASH = mats.DASH
local SHARED = mats.SHARED

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local abs = math.abs
local floor = math.floor
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

local clamp01 = mats.clamp01
local clamp = function(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end
local setLin = mats.setLin
local setRad = mats.setRad
local setDynRadRGBA = mats.setDynRadRGBA
local tracePolyN = mats.tracePolyN
local selectPalette = mats.selectPalette
local drawBeveledReliquaryPlate = mats.drawBeveledReliquaryPlate
local drawFacetedBone = mats.drawFacetedBone
local drawClothPanel = mats.drawClothPanel
local drawSoulGem = mats.drawSoulGem
local drawReliquaryStud = mats.drawReliquaryStud
local drawLinkChain = mats.drawLinkChain

-- Buffers scratch pré-alocados (zero GC por frame)
local POLY_TRI      = mats.POLY.TRI
local POLY_QUAD     = mats.POLY.QUAD
local POLY_PENT     = mats.POLY.PENT
local POLY_HEX      = mats.POLY.HEX
local POLY_HOOD     = mats.POLY.HOOD
local POLY_MASK     = mats.POLY.MASK
local POLY_ROBE_L   = mats.POLY.ROBE_L
local POLY_ROBE_R   = mats.POLY.ROBE_R
local POLY_RACHIS   = mats.POLY.WING_RACHIS
local POLY_PLUME    = mats.POLY.WING_PLUME
local POLY_RIB      = mats.POLY.RIB
local POLY_PAULDRON = mats.POLY.PAULDRON
local POLY_SLEEVE   = mats.POLY.SLEEVE
local POLY_GAUNTLET = mats.POLY.GAUNTLET

local CRACK_ANGLES = { 0.15, 0.78, 1.45, 2.25, 3.05, 3.85, 4.65, 5.55 }
local INTRO_FAKE_BOSS = { scytheAngle = 0, scytheGlow = 1.0, crankAngle = 0, _forceSingleScythe = true }
local CLONE_BOSS = { scytheAngle = 0.25, scytheGlow = 1.0, crankAngle = 0, _forceSingleScythe = true }
local SIDES = { -1, 1 }

-- Tabela estática para as 5 pontas rasgadas góticas da barra do manto
local HEM_TATTERS = {
  { x = -26, hw = 5.4, drop = 11.5, swayMul = 0.85, left = true },
  { x = -13, hw = 5.8, drop = 14.5, swayMul = 0.65, left = true },
  { x =   0, hw = 6.2, drop = 16.5, swayMul = 0.45, left = true },
  { x =  13, hw = 5.8, drop = 14.0, swayMul = 0.65, left = false },
  { x =  26, hw = 5.4, drop = 11.0, swayMul = 0.85, left = false },
}

-- Tabela estática de segmentos poligonais dos chifres volumétricos (4 nós → 3 quads + 1 ponta)
local HORN_NODES = {
  { x =  9.5, y = -13.0, w = 4.6 },
  { x = 20.5, y = -25.0, w = 3.8 },
  { x = 32.5, y = -22.5, w = 2.7 },
  { x = 35.0, y = -11.5, w = 1.7 },
}
local HORN_TIP_X, HORN_TIP_Y = 27.5, -4.0

-- ============================================================================
-- 1. Sombra Projetada de Contato (suprimida em _isShadowPass)
-- ============================================================================
local function drawReaperShadow(e, bob, isVuln, collapseProg, pal)
  local cp = collapseProg or 0
  local shadowY = 55 + (isVuln and 10 or 0) + cp * 5
  local shadowR = max(14, (e.radius or 44) * 0.94 - (isVuln and 0 or bob * 0.40) + cp * 12)
  local aspect = 0.34 + cp * 0.08
  vg.setFillGradient(setRad(SHARED.shadowPenumbra, 0, shadowY, 4, 0, shadowY, shadowR))
  vg.fillEllipse(0, shadowY, shadowR, shadowR * aspect, 0, 26)
  vg.setFillGradient(setRad(SHARED.shadowContact, 0, shadowY, 2, 0, shadowY, shadowR * 0.56))
  vg.fillEllipse(0, shadowY, shadowR * 0.56, shadowR * aspect * 0.64, 0, 20)
  vg.setFillGradient(nil)
  if pal and not isVuln then
    vg.setFillColor(pal.bounce)
    vg.fillEllipse(0, shadowY - 1, shadowR * 0.40, shadowR * aspect * 0.40, 0, 16)
  end
end

-- ============================================================================
-- 2. Trilhas de Movimento & Clones (Zero-GC)
-- ============================================================================
local function drawGhostTrail(e)
  local list = e.ghostTrail
  if not list or #list == 0 then return end
  local rad = e.radius or 44
  for i = 1, #list do
    local t = list[i]
    if (t.alpha or 0) > 0 then
      vg.push()
      vg.mulAlpha(t.alpha)
      if t.enraged then
        vg.setFillColor(1, 71 / 255, 87 / 255, 0.32)
      else
        vg.setFillColor(0, 206 / 255, 201 / 255, 0.25)
      end
      vg.fillEllipse(t.x - e.x, t.y - e.y, rad * 0.72 * BODY_SCALE, rad * 0.92 * BODY_SCALE, 0, 18)
      vg.pop()
    end
  end
end

local function drawAfterImages(e)
  local list = e.afterImages
  if not list or #list == 0 then return end
  local rad = e.radius or 44
  for i = 1, #list do
    local ai = list[i]
    local a = ((ai.life or 0) / max(1, ai.maxLife or 1)) * (ai.alpha or 0.6)
    if a > 0 then
      vg.push()
      vg.translate(ai.x - e.x, ai.y - e.y)
      vg.scale((ai.facing or 1) * BODY_SCALE, BODY_SCALE)
      vg.mulAlpha(a)
      vg.setFillColor(0, 206 / 255, 201 / 255, 0.32)
      vg.fillEllipse(0, -10, rad * 0.76, rad * 1.04, 0, 18)
      vg.setStrokeColor(129 / 255, 236 / 255, 236 / 255, 0.95)
      vg.setLineWidth(2.8)
      vg.beginPath(); vg.arc(28, -25, 45, -0.2, PI * 0.7, false, 16); vg.stroke()
      vg.pop()
    end
  end
end

local function drawEyeTrails(e)
  local list = e.eyeTrails
  if not list or #list < 2 then return end
  for i = 1, #list do
    local pt = list[i]
    local ratio = (pt.life or 0) / max(1, pt.maxLife or 1)
    local alpha = ratio * 0.75
    local size = max(1, ratio * 3.8)
    if pt.isEnraged then
      vg.setFillColor(1, 71 / 255, 87 / 255, alpha)
    else
      vg.setFillColor(0, 206 / 255, 201 / 255, alpha)
    end
    local ox, oy = pt.x - e.x, pt.y - e.y
    local sep = 5 * (pt.facing or 1) * BODY_SCALE
    vg.fillCircle(ox - sep, oy, size, 8)
    vg.fillCircle(ox + sep, oy, size, 8)
  end
end

-- ============================================================================
-- 3. 6 Asas Serafínicas (Lâminas-Pena + Ráquis Óssea Cônica + Espora)
-- ============================================================================
local function drawWingRachisSegment(x0, y0, x1, y1, w0, w1, pal, isShadowPass)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.5 then return end
  local nx, ny = -dy / len, dx / len

  -- Quad convexo principal da ráquis (luz acima, sombra abaixo)
  POLY_RACHIS[1], POLY_RACHIS[2] = x0 + nx * w0, y0 + ny * w0
  POLY_RACHIS[3], POLY_RACHIS[4] = x1 + nx * w1, y1 + ny * w1
  POLY_RACHIS[5], POLY_RACHIS[6] = x1 - nx * w1, y1 - ny * w1
  POLY_RACHIS[7], POLY_RACHIS[8] = x0 - nx * w0, y0 - ny * w0

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_RACHIS, 8)
    vg.fill()
    return
  end

  -- Metade inferior sombreada (quad convexo)
  POLY_QUAD[1], POLY_QUAD[2] = x0, y0
  POLY_QUAD[3], POLY_QUAD[4] = x1, y1
  POLY_QUAD[5], POLY_QUAD[6] = x1 - nx * w1, y1 - ny * w1
  POLY_QUAD[7], POLY_QUAD[8] = x0 - nx * w0, y0 - ny * w0

  drawFacetedBone(POLY_RACHIS, 8, POLY_QUAD, 8, pal, 1.25, 1, 3)
end

local function drawSpectralWings(e, bob, isVuln, isEnraged, isP3, flap, customSpan, pal, gr, isShadowPass)
  local baseSpan = (customSpan ~= nil) and customSpan or (e.wingSpan or 0.72)
  local effSpan = max(0.30, baseSpan)
  local wp = e.clothWavePhase or 0

  vg.push()
  vg.translate(0, bob)
  for sIdx = 1, 2 do
    local side = SIDES[sIdx]
    vg.push()
    vg.scale(side, 1)
    for pi = 1, #WING_DEFS do
      local wd = WING_DEFS[pi]
      local scalePhase = isP3 and wd.p3Scale or (isEnraged and wd.p2Scale or wd.p1Scale)
      local wLen = wd.len * effSpan * scalePhase
      local wAng = isVuln and (0.58 + pi * 0.14) or (wd.baseAng * max(0.45, effSpan) + flap * wd.flapMul)

      vg.push()
      vg.translate(wd.ox, wd.oy)
      vg.rotate(wAng)

      -- A. Plumas / Lâminas Espectrais (quads romboidais estritamente convexos)
      local plumes = wd.plumes
      for pli = 1, #plumes do
        local pl = plumes[pli]
        local f = (pl.f0 + pl.f1) * 0.5
        local rx = wLen * f
        local ry = -sin(f * PI) * (wLen * 0.15)
        local wave = (pi == 3 and not isVuln and not isShadowPass) and (sin(wp * TAU + pli * 1.1) * 2.2) or 0
        local pAng = pl.ang + wave * 0.025
        local dx, dy = cos(pAng), sin(pAng)
        local nx, ny = -dy, dx
        local plen = pl.len * effSpan * scalePhase
        local pw = pl.w * (0.55 + 0.45 * effSpan)
        local tipX, tipY = rx + dx * plen, ry + dy * plen

        if isShadowPass then
          POLY_PLUME[1], POLY_PLUME[2] = rx, ry
          POLY_PLUME[3], POLY_PLUME[4] = rx + dx * plen * 0.36 + nx * pw * 0.62, ry + dy * plen * 0.36 + ny * pw * 0.62
          POLY_PLUME[5], POLY_PLUME[6] = tipX, tipY
          POLY_PLUME[7], POLY_PLUME[8] = rx + dx * plen * 0.30 - nx * pw * 0.58, ry + dy * plen * 0.30 - ny * pw * 0.58
          vg.setFillColor(pal.ink)
          tracePolyN(POLY_PLUME, 8)
          vg.fill()
        else
          -- Véu translúcido externo
          local vw = pw * 1.24
          local vlen = plen * 1.07
          POLY_PLUME[1], POLY_PLUME[2] = rx, ry
          POLY_PLUME[3], POLY_PLUME[4] = rx + dx * vlen * 0.36 + nx * vw * 0.62, ry + dy * vlen * 0.36 + ny * vw * 0.62
          POLY_PLUME[5], POLY_PLUME[6] = rx + dx * vlen, ry + dy * vlen
          POLY_PLUME[7], POLY_PLUME[8] = rx + dx * vlen * 0.30 - nx * vw * 0.58, ry + dy * vlen * 0.30 - ny * vw * 0.58
          vg.setFillColor((pli % 2 == 0) and pal.wingMembraneMid or pal.wingMembrane)
          tracePolyN(POLY_PLUME, 8)
          vg.fill()

          -- Lâmina-pena principal com gradiente direcional + borda nítida
          POLY_PLUME[1], POLY_PLUME[2] = rx, ry
          POLY_PLUME[3], POLY_PLUME[4] = rx + dx * plen * 0.36 + nx * pw * 0.62, ry + dy * plen * 0.36 + ny * pw * 0.62
          POLY_PLUME[5], POLY_PLUME[6] = tipX, tipY
          POLY_PLUME[7], POLY_PLUME[8] = rx + dx * plen * 0.30 - nx * pw * 0.58, ry + dy * plen * 0.30 - ny * pw * 0.58
          vg.setFillGradient(setLin(gr.wingPlume, rx, ry, tipX, tipY))
          tracePolyN(POLY_PLUME, 8)
          vg.fill()
          vg.setFillGradient(nil)

          vg.setStrokeColor(pal.wingEdge, isVuln and 0.45 or 0.85)
          vg.setLineWidth(1.05)
          vg.stroke()

          if not isVuln then
            vg.setStrokeColor(pal.wingTip, 0.82)
            vg.setLineWidth(0.85)
            vg.beginPath()
            vg.moveTo(rx + dx * 2.0, ry + dy * 2.0)
            vg.lineTo(rx + dx * plen * 0.80, ry + dy * plen * 0.80)
            vg.stroke()
          end
        end
      end

      -- B. Ráquis Óssea-Metálica Cônica (2 quads convexos + espora angular)
      local ex = wLen * wd.spurFrac
      local ey = -wLen * 0.15
      local tx = wLen
      local ty = -wLen * 0.06
      drawWingRachisSegment(0, 0, ex, ey, 3.6, 2.3, pal, isShadowPass)
      drawWingRachisSegment(ex, ey, tx, ty, 2.3, 0.7, pal, isShadowPass)

      -- Espora gótica no cotovelo
      POLY_TRI[1], POLY_TRI[2] = ex - 3.0, ey + 0.6
      POLY_TRI[3], POLY_TRI[4] = ex + wd.spurLen * 0.35, ey - wd.spurLen
      POLY_TRI[5], POLY_TRI[6] = ex + 3.4, ey - 0.5
      if isShadowPass then
        vg.setFillColor(pal.ink)
        tracePolyN(POLY_TRI, 6)
        vg.fill()
      else
        drawFacetedBone(POLY_TRI, 6, nil, 0, pal, 1.15, 1, 3)

        -- Ornamento distinto por par de asa
        if pi == 1 then
          drawSoulGem(ex, ey, 2.4, 3.6, pal, isP3 and 0.6 or 0.25)
        elseif pi == 2 then
          for ni = 1, 3 do
            local nf = ni * 0.24
            local nx2 = nf * wLen
            local ny2 = -sin(nf * PI) * (wLen * 0.15)
            vg.setFillColor(pal.goldLit)
            vg.fillCircle(nx2, ny2, 2.1, 8)
            vg.setStrokeColor(pal.ink)
            vg.setLineWidth(0.9)
            vg.strokeCircle(nx2, ny2, 2.1, 8)
          end
        elseif not isVuln then
          vg.setStrokeColor(pal.soulBright, 0.68)
          vg.setLineWidth(1.2)
          vg.beginPath()
          vg.moveTo(0, 1.5)
          vg.lineTo(ex, ey + 2.5 + sin(wp * TAU) * 2.0)
          vg.lineTo(tx * 0.88, ty + 2.0 + cos(wp * TAU) * 1.8)
          vg.stroke()
        end
      end

      vg.pop()
    end
    vg.pop()
  end
  vg.pop()
end

-- ============================================================================
-- 4. Auréola de Eclipse (P1/P2 inteira chanfrada; P3 4 arcos fraturados)
-- ============================================================================
local function drawDiamondAt(cx, cy, rx, ry, fillCol, strokeCol, lw)
  vg.setFillColor(fillCol)
  vg.beginPath()
  vg.moveTo(cx, cy - ry)
  vg.lineTo(cx + rx, cy)
  vg.lineTo(cx, cy + ry)
  vg.lineTo(cx - rx, cy)
  vg.closePath()
  vg.fill()
  if strokeCol then
    vg.setStrokeColor(strokeCol)
    vg.setLineWidth(lw or 1.0)
    vg.stroke()
  end
end

local function drawEclipseHalo(e, bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass)
  if isShadowPass then return end
  local haloY = -68 + bob + (collapseProg or 0) * 10
  local haloR = 26
  local hAngle = e.haloAngle or (fc * 0.02)

  vg.push()
  vg.translate(0, haloY)
  vg.scale(1, 0.42)
  if e.phaseCinematic then
    local morph = e.phaseCinematic.morphProgress or 0
    local hs = 0.35 + 0.65 * morph
    vg.scale(hs, hs)
    vg.mulAlpha(min(1, morph * 1.3))
  end

  if isP3 then
    -- Auréola estilhaçada em 4 arcos orbitais
    for s = 0, 3 do
      vg.push()
      vg.rotate(hAngle * 1.9 + s * (PI * 0.5))
      vg.beginPath()
      vg.arc(0, 0, haloR * 1.15, -0.34, 0.34, false, 10)
      vg.setStrokeColor(pal.steelInk)
      vg.setLineWidth(4.4)
      vg.stroke()
      vg.setStrokeColor(pal.haloOuter)
      vg.setLineWidth(2.6)
      vg.stroke()
      vg.setStrokeColor(pal.haloCore)
      vg.setLineWidth(1.1)
      vg.stroke()
      local rx = haloR * 1.15
      drawDiamondAt(cos(0.36) * rx, sin(0.36) * rx, 2.8, 2.8, pal.haloCore, pal.ink, 0.8)
      drawDiamondAt(cos(-0.36) * rx, sin(-0.36) * rx, 2.2, 2.2, pal.haloInner, pal.ink, 0.7)
      vg.pop()
    end
  else
    if not isVuln then
      vg.setFillGradient(setRad(gr.haloGlow, 0, 0, haloR * 0.55, 0, 0, haloR * 1.48))
      vg.fillCircle(0, 0, haloR * 1.48, 24)
      vg.setFillGradient(nil)
    end

    -- Disco interno de eclipse
    vg.setFillColor(pal.robeInk)
    vg.fillCircle(0, 0, haloR * 0.60, 20)

    -- Aro chanfrado externo + interno
    vg.setStrokeColor(pal.steelInk)
    vg.setLineWidth(4.4)
    vg.strokeCircle(0, 0, haloR, 26)
    vg.setStrokeColor(pal.haloOuter)
    vg.setLineWidth(2.4)
    vg.strokeCircle(0, 0, haloR, 26)
    vg.setStrokeColor(pal.haloInner)
    vg.setLineWidth(0.9)
    vg.strokeCircle(0, 0, haloR - 2.6, 24)

    -- 4 pontas cardeais + 4 micro-losangos giratórios
    for g = 0, 3 do
      local ca = hAngle * 0.5 + g * (PI * 0.5)
      drawDiamondAt(cos(ca) * (haloR + 3.0), sin(ca) * (haloR + 3.0), 3.4, 3.4, pal.goldLit, pal.ink, 0.9)
      local ma = hAngle + g * (PI * 0.5) + PI * 0.25
      drawDiamondAt(cos(ma) * haloR, sin(ma) * haloR, 2.0, 2.0, pal.haloCore, nil, 0)
    end
  end
  vg.pop()
end

-- ============================================================================
-- 5. Coluna Dorsal & Costelas Posteriores
-- ============================================================================
local function drawDorsalSpineAndBackRibs(bob, isVuln, collapseProg, pal, isShadowPass)
  if isShadowPass then return end
  local c8 = (collapseProg or 0) * 8
  vg.push()
  vg.mulAlpha(isVuln and 0.45 or 0.58)
  vg.setStrokeColor(pal.robeInk)
  vg.setLineWidth(3.8)
  vg.setLineCap("round")
  vg.beginPath(); vg.moveTo(0, -24 + bob + c8); vg.lineTo(0, 8 + bob + c8); vg.stroke()
  vg.setStrokeColor(pal.boneShadow)
  vg.setLineWidth(1.6)
  vg.stroke()
  for r = 0, 3 do
    vg.beginPath()
    vg.arc(0, -19 + r * 6.8 + bob + c8, 15.5 - r * 2.1, PI * 0.16, PI * 0.84, false, 12)
    vg.stroke()
  end
  vg.pop()
end

-- ============================================================================
-- 6. Manto em 3 Planos de Dobra + Barra Rasgada Gótica (Estritamente Convexo)
-- ============================================================================
local function drawReaperRobe(e, bob, fc, isVuln, isEnraged, isP3, tilt, collapseProg, pal, gr, isShadowPass)
  local t = fc * 0.065
  local cp = collapseProg or 0
  local tl = clamp(tilt or 0, -0.22, 0.22)
  local swayL = clamp(sin(t) * 6.5 + cos(t * 1.7) * 2.5 + tl * 14, -10, 10)
  local swayR = clamp(cos(t * 1.15) * 6.0 + sin(t * 2.1) * 2.2 + tl * 14, -10, 10)
  local swayMid = clamp(sin(t * 1.45 + 1.1) * 4.5 + tl * 10, -7, 7)
  local spread = cp * 14
  local yOff = cp * 10
  local wp = e.clothWavePhase or 0

  -- Camada 1: Forro Interno (hexágono convexo)
  POLY_HEX[1],  POLY_HEX[2]  = -20, -32 + bob
  POLY_HEX[3],  POLY_HEX[4]  =  20, -32 + bob
  POLY_HEX[5],  POLY_HEX[6]  =  34 + spread, 8 + bob
  POLY_HEX[7],  POLY_HEX[8]  =  28 + spread + swayR * 0.6, 46 + bob + yOff
  POLY_HEX[9],  POLY_HEX[10] = -28 - spread + swayL * 0.6, 46 + bob + yOff
  POLY_HEX[11], POLY_HEX[12] = -34 - spread, 8 + bob
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_HEX, 12)
    vg.fill()
  else
    drawClothPanel(POLY_HEX, 12, gr.hoodInner, 0, -32 + bob, 0, 46 + bob + yOff, pal, 1.5, nil, nil, nil)
  end

  -- Camada 2: 5 Pontas Rasgadas Góticas da Barra (triângulos convexos independentes)
  for ti = 1, #HEM_TATTERS do
    local tt = HEM_TATTERS[ti]
    local baseX = tt.x + ((tt.x < 0) and (-spread * 0.5) or ((tt.x > 0) and (spread * 0.5) or 0))
    local sw = (tt.left and swayL or swayR) * tt.swayMul
    local waveY = sin(wp * TAU + ti * 1.25) * 2.2
    local bx = baseX + sw * 0.5
    local tipX = baseX + sw
    local tipY = 46 + tt.drop + waveY + bob + yOff

    POLY_TRI[1], POLY_TRI[2] = bx - tt.hw, 44 + bob + yOff
    POLY_TRI[3], POLY_TRI[4] = bx + tt.hw, 44 + bob + yOff
    POLY_TRI[5], POLY_TRI[6] = tipX, tipY

    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_TRI, 6)
      vg.fill()
    else
      local gT = tt.left and gr.robeMid or gr.robeShade
      drawClothPanel(POLY_TRI, 6, gT, bx - tt.hw, 44 + bob + yOff, tipX, tipY, pal, 1.35, nil, nil, nil)
      if not isVuln then
        vg.setStrokeColor(pal.soulBright, 0.72)
        vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(bx - tt.hw * 0.5, 45 + bob + yOff)
        vg.lineTo(tipX, tipY - 1)
        vg.lineTo(bx + tt.hw * 0.5, 45 + bob + yOff)
        vg.stroke()
      end
    end
  end

  -- Camada 3A: Painel Esquerdo Iluminado (pentágono estritamente convexo)
  POLY_ROBE_L[1],  POLY_ROBE_L[2]  = -22, -32 + bob
  POLY_ROBE_L[3],  POLY_ROBE_L[4]  =  -8, -26 + bob
  POLY_ROBE_L[5],  POLY_ROBE_L[6]  = -12 + swayMid * 0.30, 45 + bob + yOff
  POLY_ROBE_L[7],  POLY_ROBE_L[8]  = -33 - spread + swayL * 0.72, 47 + bob + yOff
  POLY_ROBE_L[9],  POLY_ROBE_L[10] = -35 - spread + swayL * 0.30, 4 + bob

  -- Camada 3B: Painel Direito Sombreado (pentágono estritamente convexo)
  POLY_ROBE_R[1],  POLY_ROBE_R[2]  =   8, -26 + bob
  POLY_ROBE_R[3],  POLY_ROBE_R[4]  =  22, -32 + bob
  POLY_ROBE_R[5],  POLY_ROBE_R[6]  =  35 + spread + swayR * 0.30, 4 + bob
  POLY_ROBE_R[7],  POLY_ROBE_R[8]  =  33 + spread + swayR * 0.72, 47 + bob + yOff
  POLY_ROBE_R[9],  POLY_ROBE_R[10] =  12 + swayMid * 0.30, 45 + bob + yOff

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_ROBE_L, 10); vg.fill()
    tracePolyN(POLY_ROBE_R, 10); vg.fill()
    return
  end

  drawClothPanel(POLY_ROBE_L, 10, gr.robeLit, -35 - spread, -32 + bob, -8, 47 + bob + yOff, pal, 1.8, 9, 1, pal.robeRim)
  drawClothPanel(POLY_ROBE_R, 10, gr.robeShade, 8, -32 + bob, 35 + spread, 47 + bob + yOff, pal, 1.8, nil, nil, nil)

  -- Dobras internas chanfradas (quads convexos sutis)
  POLY_QUAD[1], POLY_QUAD[2] = -21, -24 + bob
  POLY_QUAD[3], POLY_QUAD[4] = -15, -22 + bob
  POLY_QUAD[5], POLY_QUAD[6] = -19 + swayMid * 0.35, 45 + bob + yOff
  POLY_QUAD[7], POLY_QUAD[8] = -27 - spread * 0.4 + swayL * 0.52, 46 + bob + yOff
  vg.setFillColor(pal.robeDeep, 0.55)
  tracePolyN(POLY_QUAD, 8); vg.fill()

  POLY_QUAD[1], POLY_QUAD[2] = 15, -22 + bob
  POLY_QUAD[3], POLY_QUAD[4] = 21, -24 + bob
  POLY_QUAD[5], POLY_QUAD[6] = 27 + spread * 0.4 + swayR * 0.52, 46 + bob + yOff
  POLY_QUAD[7], POLY_QUAD[8] = 19 + swayMid * 0.35, 45 + bob + yOff
  vg.setFillColor(pal.robeInk, 0.45)
  tracePolyN(POLY_QUAD, 8); vg.fill()

  -- Filetes dourados nas lapelas internas
  vg.setStrokeColor(pal.goldLit)
  vg.setLineWidth(1.45)
  vg.beginPath()
  vg.moveTo(-8, -26 + bob); vg.lineTo(-12 + swayMid * 0.30, 45 + bob + yOff)
  vg.stroke()
  vg.setStrokeColor(pal.goldMid)
  vg.setLineWidth(1.30)
  vg.beginPath()
  vg.moveTo(8, -26 + bob); vg.lineTo(12 + swayMid * 0.30, 45 + bob + yOff)
  vg.stroke()

  -- Camada 4: Estola Central Inferior + Ponta em Chevron + 3 Losangos Dourados
  local stTopY = 5 + bob
  local stBotY = 45 + bob + yOff
  local stMx = swayMid * 0.35
  POLY_QUAD[1], POLY_QUAD[2] = -7.5, stTopY
  POLY_QUAD[3], POLY_QUAD[4] =  7.5, stTopY
  POLY_QUAD[5], POLY_QUAD[6] =  9.5 + stMx, stBotY
  POLY_QUAD[7], POLY_QUAD[8] = -9.5 + stMx, stBotY
  drawClothPanel(POLY_QUAD, 8, gr.robeMid, -9.5, stTopY, 9.5, stBotY, pal, 1.3, 1, 7, pal.stoleLit)

  POLY_TRI[1], POLY_TRI[2] = -9.5 + stMx, stBotY
  POLY_TRI[3], POLY_TRI[4] =  9.5 + stMx, stBotY
  POLY_TRI[5], POLY_TRI[6] =  stMx * 1.15, stBotY + 9.0
  drawClothPanel(POLY_TRI, 6, gr.robeShade, -9.5 + stMx, stBotY, 9.5 + stMx, stBotY + 9.0, pal, 1.3, nil, nil, nil)

  vg.setStrokeColor(pal.goldMid)
  vg.setLineWidth(1.15)
  vg.beginPath()
  vg.moveTo(-7.5, stTopY); vg.lineTo(-9.5 + stMx, stBotY); vg.lineTo(stMx * 1.15, stBotY + 9.0)
  vg.lineTo(9.5 + stMx, stBotY); vg.lineTo(7.5, stTopY)
  vg.stroke()

  for d = 1, 3 do
    local frac = d * 0.25
    local dx = stMx * frac
    local dy = stTopY + (stBotY - stTopY) * frac
    drawDiamondAt(dx, dy, 3.0, 4.4, pal.goldLit, pal.ink, 0.85)
    if not isVuln then
      drawDiamondAt(dx, dy, 1.2, 2.0, pal.soulGlow, nil, 0)
    end
  end

  -- Camada 5: 3 Motes Espectrais em Diamante Subindo da Barra
  if not isVuln then
    for m = 0, 2 do
      local prog = (wp * 1.2 + m * 0.333) % 1
      local mx = sin(prog * TAU + m * 2.1) * (20 + spread * 0.4)
      local my = 50 + bob + yOff - prog * 28
      vg.push()
      vg.mulAlpha(sin(prog * PI) * 0.72)
      drawDiamondAt(mx, my, 1.8, 2.8, (m == 1 and isP3) and "#ffffff" or pal.soulGlow, nil, 0)
      vg.pop()
    end
  end
end

-- ============================================================================
-- 7. Núcleo de Almas Cristalino & Caixa Torácica Funerária
-- ============================================================================
local function drawSoulNexusAndRibcage(bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass)
  if isShadowPass then return end
  local c8 = (collapseProg or 0) * 8
  local coreY = -10 + bob + c8
  local pulse = (sin(fc * (isP3 and 0.28 or (isEnraged and 0.20 or 0.13))) + 1) * 0.5

  -- Cavidade peitoral escura (hexágono convexo)
  POLY_HEX[1],  POLY_HEX[2]  =  -8, -24 + bob + c8
  POLY_HEX[3],  POLY_HEX[4]  =   8, -24 + bob + c8
  POLY_HEX[5],  POLY_HEX[6]  =  14, -10 + bob + c8
  POLY_HEX[7],  POLY_HEX[8]  =   8,   6 + bob + c8
  POLY_HEX[9],  POLY_HEX[10] =  -8,   6 + bob + c8
  POLY_HEX[11], POLY_HEX[12] = -14, -10 + bob + c8
  vg.setFillColor(pal.robeInk)
  tracePolyN(POLY_HEX, 12)
  vg.fill()

  -- Aura radial + Núcleo de Almas Cristalino
  if not isVuln then
    local auraR = 16 + pulse * 4.5
    vg.setFillGradient(setRad(gr.soulAura, 0, coreY, 2, 0, coreY, auraR))
    vg.fillCircle(0, coreY, auraR, 20)
    vg.setFillGradient(nil)
  end
  drawSoulGem(0, coreY, 5.6 + pulse * 0.8, 10.6 + pulse * 1.2, pal, pulse)

  if not isVuln then
    local pDist = 11.5 + pulse * 2.0
    for p = 0, 2 do
      local pa = fc * 0.075 + p * (TAU / 3)
      drawDiamondAt(cos(pa) * pDist, coreY + sin(pa) * (pDist * 0.45), 1.6, 2.4, pal.soulCore, nil, 0)
    end
  end

  -- 4 Pares de Costelas Funerárias Esculpidas (2 quads convexos por lado)
  for ri = 1, #RIB_DEFS do
    local rb = RIB_DEFS[ri]
    local ry = rb.y + bob + c8
    local hw = rb.halfW
    local midX = hw * 0.52
    local midY = ry + rb.drop * 0.66
    local endY = ry + rb.drop
    local th = rb.thick

    for sIdx = 1, 2 do
      local side = SIDES[sIdx]
      -- Segmento lateral (saindo sob a lapela)
      POLY_RIB[1], POLY_RIB[2] = side * hw, ry - th * 0.45
      POLY_RIB[3], POLY_RIB[4] = side * midX, midY - th * 0.55
      POLY_RIB[5], POLY_RIB[6] = side * midX, midY + th * 0.45
      POLY_RIB[7], POLY_RIB[8] = side * hw, ry + th * 0.40
      drawFacetedBone(POLY_RIB, 8, nil, 0, pal, 1.15, 1, 3)

      -- Segmento frontal (curvando para o esterno)
      POLY_RIB[1], POLY_RIB[2] = side * midX, midY - th * 0.55
      POLY_RIB[3], POLY_RIB[4] = side * 2.4, endY - th * 0.48
      POLY_RIB[5], POLY_RIB[6] = side * 2.4, endY + th * 0.42
      POLY_RIB[7], POLY_RIB[8] = side * midX, midY + th * 0.45
      if side == 1 then
        drawFacetedBone(POLY_RIB, 8, POLY_RIB, 8, pal, 1.15, nil, nil)
      else
        drawFacetedBone(POLY_RIB, 8, nil, 0, pal, 1.15, 1, 3)
      end
    end
  end

  -- Esterno central fendido + broche reliquário no topo
  POLY_QUAD[1], POLY_QUAD[2] = -2.2, -23 + bob + c8
  POLY_QUAD[3], POLY_QUAD[4] =  2.2, -23 + bob + c8
  POLY_QUAD[5], POLY_QUAD[6] =  1.6,   6 + bob + c8
  POLY_QUAD[7], POLY_QUAD[8] = -1.6,   6 + bob + c8
  drawFacetedBone(POLY_QUAD, 8, nil, 0, pal, 1.1, 1, 7)

  if not isVuln then
    vg.setStrokeColor(pal.soulCore, 0.85)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(0, -19 + bob + c8)
    vg.lineTo(0, 3 + bob + c8)
    vg.stroke()
  end

  -- Broche peitoral reliquário
  drawSoulGem(0, -24 + bob + c8, 3.0, 4.4, pal, pulse)
end

-- ============================================================================
-- 8. Ombreiras Reliquárias 2.5D + Correntes Pendulares + Ornamentos P2/P3
--    (Substitui integralmente drawReaperRegalia)
-- ============================================================================
local function drawShoulderReliquaries(bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass)
  local c10 = (collapseProg or 0) * 10
  local time = fc * 0.035
  local pulse = (sin(fc * 0.14) + 1) * 0.5

  vg.push()
  vg.translate(0, bob + c10)

  for sIdx = 1, 2 do
    local side = SIDES[sIdx]
    vg.push()
    vg.scale(side, 1)

    -- Ombreira catedral 2.5D (pentágono estritamente convexo)
    POLY_PAULDRON[1],  POLY_PAULDRON[2]  = 13, -31
    POLY_PAULDRON[3],  POLY_PAULDRON[4]  = 24, -37
    POLY_PAULDRON[5],  POLY_PAULDRON[6]  = 36, -26
    POLY_PAULDRON[7],  POLY_PAULDRON[8]  = 31, -14
    POLY_PAULDRON[9],  POLY_PAULDRON[10] = 16, -18

    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_PAULDRON, 10)
      vg.fill()
    else
      -- Faceta superior iluminada
      POLY_TRI[1], POLY_TRI[2] = 13, -31
      POLY_TRI[3], POLY_TRI[4] = 24, -37
      POLY_TRI[5], POLY_TRI[6] = 24, -24
      drawBeveledReliquaryPlate(POLY_PAULDRON, 10, gr.steelPlate, 13, -37, 36, -14, pal, 1.45, POLY_TRI, 6, 1, 3, 0, 2.2, isP3 and 0.2 or 0)

      -- Placa interna escalonada
      POLY_PENT[1],  POLY_PENT[2]  = 17, -29
      POLY_PENT[3],  POLY_PENT[4]  = 24, -32
      POLY_PENT[5],  POLY_PENT[6]  = 31, -25
      POLY_PENT[7],  POLY_PENT[8]  = 27, -19
      POLY_PENT[9],  POLY_PENT[10] = 19, -21
      drawBeveledReliquaryPlate(POLY_PENT, 10, pal.steelDark, 17, -32, 31, -19, pal, 0.95, nil, 0, 1, 3, nil, nil, 0)

      -- 2 rebites piramidais dourados + gema espectral central
      drawReliquaryStud(18.5, -28.5, 2.1, pal, isP3 and 0.7 or 0)
      drawReliquaryStud(30.5, -24.5, 2.1, pal, isP3 and 0.7 or 0)
      drawSoulGem(24, -25, 3.0, 4.6, pal, pulse)

      -- Corrente curta + pêndulo bicônico dourado
      local sway = sin(time * 1.15 + side) * 2.2
      local px, py = 30.5 + sway, 10
      drawLinkChain(30, -15, px, py, 0, 5, pal)

      -- Pêndulo bicônico (2 triângulos convexos)
      vg.setFillColor(pal.goldLit)
      vg.beginPath(); vg.moveTo(px, py - 2.0); vg.lineTo(px - 3.4, py + 3.0); vg.lineTo(px + 3.4, py + 3.0); vg.closePath(); vg.fill()
      vg.setFillColor(pal.goldShadow)
      vg.beginPath(); vg.moveTo(px - 3.4, py + 3.0); vg.lineTo(px + 3.4, py + 3.0); vg.lineTo(px, py + 9.2); vg.closePath(); vg.fill()
      vg.setStrokeColor(pal.ink); vg.setLineWidth(0.95)
      vg.beginPath(); vg.moveTo(px, py - 2.0); vg.lineTo(px + 3.4, py + 3.0); vg.lineTo(px, py + 9.2); vg.lineTo(px - 3.4, py + 3.0); vg.closePath(); vg.stroke()

      -- Detalhe Fase 2/3: fissuras incandescentes na ombreira + 2 brasas em diamante
      if (isEnraged or isP3) and not isVuln then
        vg.setStrokeColor(pal.soulBright, 0.92)
        vg.setLineWidth(1.6)
        vg.beginPath()
        vg.moveTo(19, -31); vg.lineTo(23, -27)
        vg.moveTo(26, -23); vg.lineTo(31, -18)
        vg.stroke()
        vg.setStrokeColor(pal.soulCore, 0.95)
        vg.setLineWidth(0.75)
        vg.stroke()

        for b = 0, 1 do
          local bp = (time * 0.42 + b * 0.5) % 1
          local bx = 25 + sin(b * 2.3 + time * 1.4) * 5.0
          local by = 40 - bp * 26
          vg.push()
          vg.mulAlpha((1 - bp) * 0.78)
          drawDiamondAt(bx, by, 1.5, 2.6, pal.soulGlow, nil, 0)
          vg.pop()
        end
      end
    end
    vg.pop()
  end

  -- Detalhe Fase 3: 6 fragmentos reliquários orbitais
  if isP3 and not isVuln and not isShadowPass then
    for i = 1, #SHARD_ORBIT_DEFS do
      local sd = SHARD_ORBIT_DEFS[i]
      local a = time * 0.48 + sd.phase
      vg.push()
      vg.translate(cos(a) * sd.rx, -8 + sin(a) * sd.ry)
      vg.rotate(a + sd.rotBias)
      local sz = sd.sz
      drawDiamondAt(0, 0, sz * 0.55, sz, pal.steelMid, pal.goldLit, 0.95)
      drawDiamondAt(0, 0, sz * 0.24, sz * 0.48, pal.soulGlow, nil, 0)
      vg.pop()
    end
  end

  vg.pop()
end

-- ============================================================================
-- 9. Braços, Mangas Cônicas & Manoplas Articuladas Acopladas às Foices
-- ============================================================================
local function drawArmSegmentQuad(buf, x0, y0, x1, y1, w0, w1)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.5 then return false end
  local nx, ny = -dy / len, dx / len
  buf[1], buf[2] = x0 + nx * w0, y0 + ny * w0
  buf[3], buf[4] = x1 + nx * w1, y1 + ny * w1
  buf[5], buf[6] = x1 - nx * w1, y1 - ny * w1
  buf[7], buf[8] = x0 - nx * w0, y0 - ny * w0
  return true
end

local function drawArmToGrip(side, shX, shY, elX, elY, grX, grY, gripRot, isHolding, pal, gr, isVuln, isShadowPass)
  -- A. Manga cônica gótica (ombro -> cotovelo) + dobra pendente
  if drawArmSegmentQuad(POLY_SLEEVE, shX, shY, elX, elY, 7.2, 8.6) then
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_SLEEVE, 8); vg.fill()
    else
      local gS = (side < 0) and gr.robeLit or gr.robeShade
      drawClothPanel(POLY_SLEEVE, 8, gS, shX, shY, elX, elY, pal, 1.55, 1, 3, (side < 0) and pal.robeRim or pal.goldDark)
    end
  end
  -- Ponta de tecido caindo do cotovelo
  POLY_TRI[1], POLY_TRI[2] = elX - 5.2, elY - 1.5
  POLY_TRI[3], POLY_TRI[4] = elX + 5.2, elY - 1.5
  POLY_TRI[5], POLY_TRI[6] = elX + side * 3.0, elY + 13.5
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_TRI, 6); vg.fill()
  else
    drawClothPanel(POLY_TRI, 6, gr.robeShade, elX - 5, elY, elX + 5, elY + 14, pal, 1.35, nil, nil, nil)
  end

  -- B. Braçadeira / antebraço de aço (cotovelo -> punho)
  if drawArmSegmentQuad(POLY_GAUNTLET, elX, elY, grX, grY, 4.4, 3.6) then
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_GAUNTLET, 8); vg.fill()
    else
      drawBeveledReliquaryPlate(POLY_GAUNTLET, 8, gr.steelPlate, elX, elY, grX, grY, pal, 1.15, nil, 0, 1, 3, nil, nil, 0)
    end
  end

  -- C. Manopla articulada + 3 falanges ósseas
  vg.push()
  vg.translate(grX, grY)
  vg.rotate(gripRot)
  if isShadowPass then
    vg.setFillColor(pal.ink)
    vg.fillEllipse(0, 0, 5.2, 4.2, 0, 10)
    vg.pop()
    return
  end

  POLY_QUAD[1], POLY_QUAD[2] = -5.2, -4.4
  POLY_QUAD[3], POLY_QUAD[4] =  4.4, -4.0
  POLY_QUAD[5], POLY_QUAD[6] =  4.8,  4.0
  POLY_QUAD[7], POLY_QUAD[8] = -5.0,  4.4
  drawBeveledReliquaryPlate(POLY_QUAD, 8, gr.steelPlate, -5, -4, 5, 4, pal, 1.15, nil, 0, 1, 3, nil, nil, 0)

  if isHolding then
    -- 3 falanges ósseas curvadas envolvendo o cabo da foice
    for f = 0, 2 do
      local fy = -2.6 + f * 2.6
      POLY_QUAD[1], POLY_QUAD[2] = -3.4, fy - 0.9
      POLY_QUAD[3], POLY_QUAD[4] =  3.4, fy - 0.8
      POLY_QUAD[5], POLY_QUAD[6] =  3.8, fy + 0.9
      POLY_QUAD[7], POLY_QUAD[8] = -3.4, fy + 0.9
      drawFacetedBone(POLY_QUAD, 8, nil, 0, pal, 0.9, 1, 3)
    end
  else
    -- Garra arcana aberta (3 falanges divergentes) + chama de alma flutuando
    for f = 0, 2 do
      local fa = -0.45 + f * 0.45
      local fx2 = cos(fa) * 8.2
      local fy2 = sin(fa) * 8.2
      POLY_TRI[1], POLY_TRI[2] = cos(fa - 0.25) * 2.0, sin(fa - 0.25) * 2.0
      POLY_TRI[3], POLY_TRI[4] = fx2, fy2
      POLY_TRI[5], POLY_TRI[6] = cos(fa + 0.25) * 2.0, sin(fa + 0.25) * 2.0
      drawFacetedBone(POLY_TRI, 6, nil, 0, pal, 0.9, 1, 3)
    end
    if not isVuln then
      vg.setFillGradient(setRad(gr.soulAura, 4.5, -3.5, 1, 4.5, -3.5, 7.5))
      vg.fillCircle(4.5, -3.5, 7.5, 12)
      vg.setFillGradient(nil)
      drawDiamondAt(4.5, -3.5, 2.0, 3.2, pal.soulCore, nil, 0)
    end
  end

  vg.pop()
end

local function drawReaperArmsAndGauntlets(e, bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass)
  local cp = collapseProg or 0
  local hasDual = (e.hasDualScythes or isP3) and not e.isUnarmed
  local rightHolding = not e.isUnarmed

  -- Braço direito ancorado exatamente no pivô dinâmico da foice principal
  local rGrX, rGrY, rAng = scythe.getGripPosition(e, bob, hasDual, cp, false, fc)
  local rElX = 20 + (rGrX - 20) * 0.68
  local rElY = -14 + bob + cp * 11
  drawArmToGrip(1, 20, -24 + bob + cp * 9, rElX, rElY, rGrX, rGrY, rAng, rightHolding, pal, gr, isVuln, isShadowPass)

  -- Braço esquerdo: empunha a 2ª foice na P3 ou canaliza chama espectral em P1/P2
  if hasDual then
    local lGrX, lGrY, lAng = scythe.getGripPosition(e, bob, true, cp, true, fc)
    local lElX = -20 + (lGrX + 20) * 0.68
    local lElY = -12 + bob + cp * 11
    drawArmToGrip(-1, -20, -24 + bob + cp * 9, lElX, lElY, lGrX, lGrY, lAng, true, pal, gr, isVuln, isShadowPass)
  else
    local lGrX, lGrY = -16, 10 + bob + cp * 12
    drawArmToGrip(-1, -20, -24 + bob + cp * 9, -27, -4 + bob + cp * 11, lGrX, lGrY, 0.35, false, pal, gr, isVuln, isShadowPass)
  end
end

-- ============================================================================
-- 10. Capuz Ogival, Máscara Funerária em Marfim & Chifres Volumétricos
-- ============================================================================
local function drawVolumetricHorn(side, pal, gr, fc, isVuln, isShadowPass)
  vg.push()
  vg.scale(side, 1)

  -- 3 quads convexos formando o tronco curvado do chifre
  for i = 1, 3 do
    local a = HORN_NODES[i]
    local b = HORN_NODES[i + 1]
    local dx, dy = b.x - a.x, b.y - a.y
    local len = max(0.001, sqrt(dx * dx + dy * dy))
    local nx, ny = -dy / len, dx / len
    POLY_QUAD[1], POLY_QUAD[2] = a.x + nx * a.w, a.y + ny * a.w
    POLY_QUAD[3], POLY_QUAD[4] = b.x + nx * b.w, b.y + ny * b.w
    POLY_QUAD[5], POLY_QUAD[6] = b.x - nx * b.w, b.y - ny * b.w
    POLY_QUAD[7], POLY_QUAD[8] = a.x - nx * a.w, a.y - ny * a.w
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_QUAD, 8); vg.fill()
    else
      vg.setFillGradient(setLin(gr.hornGrad, a.x, a.y, b.x, b.y))
      tracePolyN(POLY_QUAD, 8); vg.fill()
      vg.setFillGradient(nil)

      -- Face inferior sombreada para volume 3D
      POLY_TRI[1], POLY_TRI[2] = a.x, a.y
      POLY_TRI[3], POLY_TRI[4] = b.x - nx * b.w, b.y - ny * b.w
      POLY_TRI[5], POLY_TRI[6] = a.x - nx * a.w, a.y - ny * a.w
      vg.setFillColor(pal.ink, 0.38)
      tracePolyN(POLY_TRI, 6); vg.fill()

      tracePolyN(POLY_QUAD, 8)
      vg.setStrokeColor(pal.ink); vg.setLineWidth(1.55); vg.stroke()
      vg.setStrokeColor(pal.hornTip, 0.72); vg.setLineWidth(0.9)
      vg.beginPath()
      vg.moveTo(POLY_QUAD[1], POLY_QUAD[2]); vg.lineTo(POLY_QUAD[3], POLY_QUAD[4])
      vg.stroke()
    end
  end

  -- Ponta cônica do chifre (triângulo convexo)
  local last = HORN_NODES[4]
  local tdx, tdy = HORN_TIP_X - last.x, HORN_TIP_Y - last.y
  local tlen = max(0.001, sqrt(tdx * tdx + tdy * tdy))
  local tnx, tny = -tdy / tlen, tdx / tlen
  POLY_TRI[1], POLY_TRI[2] = last.x + tnx * last.w, last.y + tny * last.w
  POLY_TRI[3], POLY_TRI[4] = HORN_TIP_X, HORN_TIP_Y
  POLY_TRI[5], POLY_TRI[6] = last.x - tnx * last.w, last.y - tny * last.w
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_TRI, 6); vg.fill()
    vg.pop()
    return
  end

  vg.setFillColor(pal.hornLit)
  tracePolyN(POLY_TRI, 6); vg.fill()
  vg.setStrokeColor(pal.ink); vg.setLineWidth(1.45); vg.stroke()
  vg.setStrokeColor(pal.hornTip, 0.9); vg.setLineWidth(0.9)
  vg.beginPath(); vg.moveTo(POLY_TRI[1], POLY_TRI[2]); vg.lineTo(HORN_TIP_X, HORN_TIP_Y); vg.stroke()

  -- 2 anéis dourados gravados (base e curvatura média)
  for ri = 1, 2 do
    local nd = HORN_NODES[ri + 1]
    local prev = HORN_NODES[ri]
    local dx, dy = nd.x - prev.x, nd.y - prev.y
    local len = max(0.001, sqrt(dx * dx + dy * dy))
    local nx, ny = -dy / len, dx / len
    local rw = nd.w + 0.9
    vg.setStrokeColor(pal.goldShadow); vg.setLineWidth(3.0)
    vg.beginPath(); vg.moveTo(nd.x + nx * rw, nd.y + ny * rw); vg.lineTo(nd.x - nx * rw, nd.y - ny * rw); vg.stroke()
    vg.setStrokeColor(pal.goldLit); vg.setLineWidth(1.4)
    vg.stroke()
  end

  -- 2 incisões rúnicas brilhantes
  if not isVuln then
    local rp = 0.55 + (sin(fc * 0.14 + side) + 1) * 0.22
    vg.push()
    vg.mulAlpha(rp)
    drawDiamondAt(16.5, -20.0, 1.5, 2.4, pal.soulGlow, nil, 0)
    drawDiamondAt(27.0, -23.6, 1.4, 2.2, pal.soulCore, nil, 0)
    vg.pop()
  end

  vg.pop()
end

local function drawHoodMaskAndHorns(e, bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass)
  local headY = -39 + bob + (collapseProg or 0) * 9
  local jawDrop = e.jawDrop or 0
  local headTilt = (e.headTilt or 0) + (e.tilt or 0) * 0.22

  vg.push()
  vg.translate(0, headY)
  vg.rotate(headTilt)

  -- 1. Coroa Quebrada (somente Fase 3, atrás do ápice do capuz)
  if isP3 and not isVuln and not isShadowPass then
    for i = 0, 4 do
      local a = PI + 0.42 + i * (PI - 0.84) / 4
      local bx = cos(a) * 20
      local by = -6 + sin(a) * 22
      local h = (i == 2) and 13 or ((i % 2 == 1) and 10 or 8)
      POLY_TRI[1], POLY_TRI[2] = bx - 3.2, by + 2
      POLY_TRI[3], POLY_TRI[4] = bx, by - h
      POLY_TRI[5], POLY_TRI[6] = bx + 3.2, by + 2
      vg.setFillColor(pal.steelMid)
      tracePolyN(POLY_TRI, 6); vg.fill()
      vg.setStrokeColor(pal.goldLit); vg.setLineWidth(1.0); vg.stroke()
    end
  end

  -- 2. Chifres Volumétricos Esculpidos
  drawVolumetricHorn(-1, pal, gr, fc, isVuln, isShadowPass)
  drawVolumetricHorn( 1, pal, gr, fc, isVuln, isShadowPass)

  -- 3. Capuz Ogival em 3 Planos (metade esquerda iluminada + direita sombreada)
  POLY_HOOD[1],  POLY_HOOD[2]  =   0, -30
  POLY_HOOD[3],  POLY_HOOD[4]  = -16, -21
  POLY_HOOD[5],  POLY_HOOD[6]  = -22,  -4
  POLY_HOOD[7],  POLY_HOOD[8]  = -18,  13
  POLY_HOOD[9],  POLY_HOOD[10] =   0,  18
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_HOOD, 10); vg.fill()
    POLY_HOOD[3], POLY_HOOD[4] = 16, -21
    POLY_HOOD[5], POLY_HOOD[6] = 22,  -4
    POLY_HOOD[7], POLY_HOOD[8] = 18,  13
    tracePolyN(POLY_HOOD, 10); vg.fill()
    vg.pop()
    return
  end

  drawClothPanel(POLY_HOOD, 10, gr.robeLit, -22, -30, 0, 18, pal, 1.9, 1, 3, pal.robeRim)
  POLY_HOOD[3], POLY_HOOD[4] = 16, -21
  POLY_HOOD[5], POLY_HOOD[6] = 22,  -4
  POLY_HOOD[7], POLY_HOOD[8] = 18,  13
  drawClothPanel(POLY_HOOD, 10, gr.robeShade, 0, -30, 22, 18, pal, 1.9, nil, nil, nil)

  -- Filete dourado da borda frontal do capuz
  vg.setStrokeColor(pal.goldLit)
  vg.setLineWidth(1.3)
  vg.beginPath()
  vg.moveTo(-18, 12); vg.lineTo(-19, -4); vg.lineTo(-13, -18); vg.lineTo(0, -25)
  vg.stroke()
  vg.setStrokeColor(pal.goldMid)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.moveTo(0, -25); vg.lineTo(13, -18); vg.lineTo(19, -4); vg.lineTo(18, 12)
  vg.stroke()

  -- Cavidade interna escura (hexágono ogival convexo)
  POLY_HEX[1],  POLY_HEX[2]  =   0, -22
  POLY_HEX[3],  POLY_HEX[4]  =  13, -14
  POLY_HEX[5],  POLY_HEX[6]  =  15,   2
  POLY_HEX[7],  POLY_HEX[8]  =  10,  14
  POLY_HEX[9],  POLY_HEX[10] = -10,  14
  POLY_HEX[11], POLY_HEX[12] = -15,   2
  vg.setFillColor(pal.robeInk)
  vg.beginPath()
  vg.moveTo(0, -22); vg.lineTo(13, -14); vg.lineTo(15, 2); vg.lineTo(10, 14)
  vg.lineTo(-10, 14); vg.lineTo(-15, 2); vg.lineTo(-13, -14); vg.closePath()
  vg.fill()

  -- 4. Máscara Funerária Alongada em Marfim Esculpido (base hexagonal convexa + face sombreada)
  POLY_MASK[1],  POLY_MASK[2]  =   0.0, -17.0
  POLY_MASK[3],  POLY_MASK[4]  =  11.2,  -7.5
  POLY_MASK[5],  POLY_MASK[6]  =   9.8,   1.8
  POLY_MASK[7],  POLY_MASK[8]  =   5.6,   9.6
  POLY_MASK[9],  POLY_MASK[10] =  -5.6,   9.6
  POLY_MASK[11], POLY_MASK[12] =  -9.8,   1.8
  -- Fechar usando pentágono esquerdo e pentágono direito estritamente convexos
  POLY_PENT[1],  POLY_PENT[2]  =   0.0, -17.0
  POLY_PENT[3],  POLY_PENT[4]  = -11.2,  -7.5
  POLY_PENT[5],  POLY_PENT[6]  =  -9.8,   1.8
  POLY_PENT[7],  POLY_PENT[8]  =  -5.6,   9.6
  POLY_PENT[9],  POLY_PENT[10] =   0.0,  10.8
  vg.setFillGradient(setLin(gr.boneLit, -11, -17, 0, 10))
  tracePolyN(POLY_PENT, 10); vg.fill()
  vg.setFillGradient(nil)

  POLY_PENT[3],  POLY_PENT[4]  =  11.2,  -7.5
  POLY_PENT[5],  POLY_PENT[6]  =   9.8,   1.8
  POLY_PENT[7],  POLY_PENT[8]  =   5.6,   9.6
  POLY_PENT[9],  POLY_PENT[10] =   0.0,  10.8
  vg.setFillGradient(setLin(gr.boneShade, 0, -17, 11, 10))
  tracePolyN(POLY_PENT, 10); vg.fill()
  vg.setFillGradient(nil)

  -- Contorno externo em tinta da máscara + brilho esquerdo
  vg.setStrokeColor(pal.boneInk); vg.setLineWidth(1.55)
  vg.beginPath()
  vg.moveTo(0, -17.0); vg.lineTo(11.2, -7.5); vg.lineTo(9.8, 1.8); vg.lineTo(5.6, 9.6)
  vg.lineTo(0, 10.8); vg.lineTo(-5.6, 9.6); vg.lineTo(-9.8, 1.8); vg.lineTo(-11.2, -7.5)
  vg.closePath(); vg.stroke()

  vg.setStrokeColor(pal.boneHi); vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(0, -16.2); vg.lineTo(-10.4, -7.0); vg.lineTo(-9.1, 1.4)
  vg.stroke()

  -- Arcada supraorbital severa (expressão implacável em V)
  POLY_TRI[1], POLY_TRI[2] = -10.5, -6.2
  POLY_TRI[3], POLY_TRI[4] =  -1.0, -3.4
  POLY_TRI[5], POLY_TRI[6] =  -3.6, -8.2
  vg.setFillColor(pal.boneMid)
  tracePolyN(POLY_TRI, 6); vg.fill()
  vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.9); vg.stroke()

  POLY_TRI[1], POLY_TRI[2] =  10.5, -6.2
  POLY_TRI[3], POLY_TRI[4] =   1.0, -3.4
  POLY_TRI[5], POLY_TRI[6] =   3.6, -8.2
  vg.setFillColor(pal.boneShadow)
  tracePolyN(POLY_TRI, 6); vg.fill()
  vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.9); vg.stroke()

  -- Sigilo frontal dourado (+ rachadura em P3)
  drawDiamondAt(0, -11.5, 2.0, 3.2, pal.goldLit, pal.ink, 0.7)
  if isP3 and not isVuln then
    vg.setStrokeColor(pal.soulCore); vg.setLineWidth(1.0)
    vg.beginPath(); vg.moveTo(0, -15.5); vg.lineTo(1.2, -9.5); vg.lineTo(-0.8, -4.5); vg.stroke()
  end

  -- Fenda nasal lanceolada estreita
  vg.setFillColor(pal.robeInk)
  vg.beginPath(); vg.moveTo(0, 1.8); vg.lineTo(-1.7, 6.4); vg.lineTo(1.7, 6.4); vg.closePath(); vg.fill()

  -- Grade dentária gravada (sóbria, sem quadradinhos cartoon)
  vg.setFillColor(pal.boneShadow, 0.65)
  vg.fillRect(-4.2, 8.2, 8.4, 2.2)
  vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.85)
  vg.beginPath()
  for tx = -3.0, 3.0, 1.5 do
    vg.moveTo(tx, 7.6); vg.lineTo(tx, 10.6)
  end
  vg.stroke()

  -- Maxilar inferior articulado + chama oral
  vg.push()
  vg.translate(0, 11.2 + jawDrop * 7.2)
  vg.rotate(jawDrop * 0.10)
  if jawDrop > 0.06 and not isVuln then
    local fR = 4.5 + jawDrop * 4.0
    vg.setFillGradient(setRad(gr.mouthFlame, 0, -2, 1, 0, -2, fR))
    vg.fillEllipse(0, -2, 4.6, max(1.0, jawDrop * 4.4), 0, 12)
    vg.setFillGradient(nil)
    if floor(fc) % 2 == 0 then
      drawDiamondAt(sin(fc * 3.1) * 2.2, -3.5 - ((fc * 0.7) % 7), 1.0, 1.9, pal.soulCore, nil, 0)
    end
  end
  POLY_QUAD[1], POLY_QUAD[2] = -4.2, 0.0
  POLY_QUAD[3], POLY_QUAD[4] =  4.2, 0.0
  POLY_QUAD[5], POLY_QUAD[6] =  2.4, 5.4
  POLY_QUAD[7], POLY_QUAD[8] = -2.4, 5.4
  POLY_TRI[1],  POLY_TRI[2]  =  0.0, 0.0
  POLY_TRI[3],  POLY_TRI[4]  =  4.2, 0.0
  POLY_TRI[5],  POLY_TRI[6]  =  2.4, 5.4
  drawFacetedBone(POLY_QUAD, 8, POLY_TRI, 6, pal, 1.15, 1, 7)
  vg.pop()

  -- 5. Olhos Penetrantes em Órbitas Angulares / Anéis de Eclipse na P3
  local eyeR = 3.2 + (e.eyePulse or 0.5) * 1.4
  for sIdx = 1, 2 do
    local side = SIDES[sIdx]
    local ex = side * 5.2
    local ey = -1.6
    -- Órbita angular inclinada em amêndoa/losango
    vg.setFillColor(pal.robeInk)
    vg.beginPath()
    vg.moveTo(ex - side * 4.6, ey - 1.4)
    vg.lineTo(ex + side * 3.4, ey - 2.4)
    vg.lineTo(ex + side * 4.0, ey + 1.2)
    vg.lineTo(ex - side * 2.8, ey + 2.2)
    vg.closePath()
    vg.fill()

    if isP3 and not isVuln then
      vg.setStrokeColor(pal.eyeCore); vg.setLineWidth(1.5)
      vg.strokeCircle(ex, ey, eyeR * 1.05, 14)
      vg.setStrokeColor(pal.eyeGlow); vg.setLineWidth(2.1)
      vg.beginPath(); vg.arc(ex, ey, eyeR * 1.26, fc * 0.11, fc * 0.11 + PI * 1.35, false, 14); vg.stroke()
      vg.setFillColor("#000000")
      vg.fillCircle(ex, ey, eyeR * 0.62, 10)
    else
      if not isVuln then
        vg.setFillGradient(setRad(gr.eyeGlow, ex, ey, 0.5, ex, ey, eyeR * 1.35))
        vg.fillCircle(ex, ey, eyeR * 1.35, 12)
        vg.setFillGradient(nil)
      end
      drawDiamondAt(ex, ey, 2.0, 2.4, pal.eyeCore, nil, 0)
    end
  end

  vg.pop()
end

-- ============================================================================
-- 11. Núcleo Anatômico Unificado & Export BODY_PARTS (para Fases 4 e 5)
-- ============================================================================
local function drawBodyCore(e, fc, bob, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass, customWingSpan)
  if not isShadowPass then
    drawReaperShadow(e, bob, isVuln, collapseProg, pal)
  end
  drawSpectralWings(e, bob, isVuln, isEnraged, isP3, e.wingFlap or 0, customWingSpan, pal, gr, isShadowPass)
  drawEclipseHalo(e, bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass)
  drawDorsalSpineAndBackRibs(bob, isVuln, collapseProg, pal, isShadowPass)
  drawReaperRobe(e, bob, fc, isVuln, isEnraged, isP3, e.tilt or 0, collapseProg, pal, gr, isShadowPass)
  drawSoulNexusAndRibcage(bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass)
  drawShoulderReliquaries(bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass)
  if not e.isUnarmed then
    drawReaperArmsAndGauntlets(e, bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass)
  end
  drawHoodMaskAndHorns(e, bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass)
end

M.BODY_PARTS = {
  shadow    = drawReaperShadow,
  wings     = drawSpectralWings,
  halo      = drawEclipseHalo,
  dorsal    = drawDorsalSpineAndBackRibs,
  robe      = drawReaperRobe,
  nexusRibs = drawSoulNexusAndRibcage,
  shoulders = drawShoulderReliquaries,
  arms      = drawReaperArmsAndGauntlets,
  head      = drawHoodMaskAndHorns,
  drawBodyCore = drawBodyCore,
}

-- ============================================================================
-- 12. Lanternas & Clones (Zero-GC; redesign reliquário + Z-sort na Fase 4)
-- ============================================================================
local function drawGothicLanterns(e, bob, fc, isEnraged, pal, gr)
  local list = e.lanterns
  if not list or #list == 0 then return end
  local n = #list

  if n > 1 then
    for i = 1, n do
      local la = list[i]
      local lb = list[(i % n) + 1]
      if la.active and lb.active then
        local lxA = cos(la.angle) * la.dist
        local lyA = sin(la.angle) * (la.dist * 0.48) + bob + (la.sway or 0)
        local lxB = cos(lb.angle) * lb.dist
        local lyB = sin(lb.angle) * (lb.dist * 0.48) + bob + (lb.sway or 0)
        local bp = (sin(fc * 0.2 + (i - 1)) + 1) * 0.5

        if isEnraged then
          vg.setStrokeColor(1, 71 / 255, 87 / 255, 0.30 + bp * 0.35)
        else
          vg.setStrokeColor(0, 206 / 255, 201 / 255, 0.30 + bp * 0.35)
        end
        vg.setLineWidth(6.0 + bp * 2.5)
        vg.beginPath(); vg.moveTo(lxA, lyA); vg.lineTo(lxB, lyB); vg.stroke()
        vg.setStrokeColor(pal.soulGlow); vg.setLineWidth(2.4); vg.stroke()
        vg.setStrokeColor("#ffffff"); vg.setLineWidth(1.0); vg.stroke()

        local st = (fc * 0.035 + (i - 1) * 0.28) % 1
        vg.setFillColor("#ffffff")
        vg.fillCircle(lxA + (lxB - lxA) * st, lyA + (lyB - lyA) * st, 2.5, 8)
      end
    end
  end

  for i = 1, n do
    local l = list[i]
    if l.active then
      local lx = cos(l.angle) * l.dist
      local ly = sin(l.angle) * (l.dist * 0.48) + bob + (l.sway or 0)
      local lr = l.radius or 16

      vg.setStrokeColor(pal.soulBright, 0.50)
      vg.setLineWidth(1.8)
      vg.setLineDash(DASH.D_4_4, 0)
      vg.beginPath(); vg.moveTo(0, (-18 + bob) * BODY_SCALE); vg.lineTo(lx, ly - lr - 8); vg.stroke()
      vg.setLineDash(nil)

      vg.push()
      vg.translate(lx, ly)
      if (l.hitFlash or 0) > 0 then
        vg.setFillColor("#ffffff")
        vg.fillCircle(0, 0, lr + 3, 16)
      else
        vg.setFillColor(pal.steelDark)
        vg.setStrokeColor(pal.soulBright); vg.setLineWidth(1.8)
        vg.beginPath()
        vg.moveTo(-lr * 0.7, -lr); vg.lineTo(lr * 0.7, -lr); vg.lineTo(lr * 0.9, lr * 0.65)
        vg.lineTo(0, lr * 1.25); vg.lineTo(-lr * 0.9, lr * 0.65); vg.closePath()
        vg.fill(); vg.stroke()

        vg.beginPath()
        vg.moveTo(-lr * 0.35, -lr); vg.lineTo(-lr * 0.45, lr * 0.65)
        vg.moveTo(lr * 0.35, -lr); vg.lineTo(lr * 0.45, lr * 0.65)
        vg.moveTo(0, -lr); vg.lineTo(0, lr * 1.25)
        vg.stroke()

        vg.setFillColor(pal.soulBright)
        vg.beginPath(); vg.moveTo(0, -lr - 6); vg.lineTo(4, -lr); vg.lineTo(-4, -lr); vg.closePath(); vg.fill()

        local wR = lr * 0.62
        vg.setFillGradient(setRad(gr.lanternCore, 0, 0, 1, 0, 0, wR))
        vg.fillCircle(0, 0, wR, 14)
        vg.setFillGradient(nil)

        local wAng = fc * 0.12 + (l.flickerPhase or 0)
        vg.setFillColor("#ffffff")
        vg.fillCircle(cos(wAng) * wR * 0.5, sin(wAng) * wR * 0.5, 2.2, 8)

        if l.isTargetable ~= false then
          local hpPct = clamp01((l.hp or 0) / max(1, l.maxHp or 1))
          if hpPct > 0.005 then
            vg.setStrokeColor(pal.hpArcFill); vg.setLineWidth(2.4)
            vg.beginPath(); vg.arc(0, 0, lr + 6, -PI * 0.5, -PI * 0.5 + TAU * hpPct, false, 18); vg.stroke()
          end
        end
      end
      vg.pop()
    end
  end
end

local function drawTriadClones(e, fc)
  local list = e.triadClones
  if not list or #list == 0 then return end
  local pal, gr = mats.PALS.p1, mats.GRADS.p1
  for i = 1, #list do
    local clone = list[i]
    local sa = clone.slashAngle or 0
    local cFacing = (cos(sa) >= 0) and 1 or -1
    local cBob = sin(fc * 0.12) * 4

    vg.push()
    vg.translate(clone.x, clone.y)
    vg.mulAlpha((clone.alpha ~= nil) and clone.alpha or 1.0)
    vg.scale(cFacing, 1)

    vg.push()
    vg.scale(BODY_SCALE, BODY_SCALE)
    drawReaperShadow(e, cBob, false, 0, pal)
    drawSpectralWings(e, cBob, false, false, false, 0, 0.88, pal, gr, false)
    drawReaperRobe(e, cBob, fc, false, false, false, 0, 0, pal, gr, false)
    drawHoodMaskAndHorns(e, cBob, fc, false, false, false, 0, pal, gr, false)
    vg.push()
    vg.translate(28, -12 + cBob); vg.rotate(0.35)
    scythe.drawOrnateScythe(CLONE_BOSS, 0, false, false, 0, fc, false, false)
    vg.pop()
    vg.pop()

    if not clone.slashed then
      local relAng = (cFacing == -1) and (PI - sa) or sa
      local arc = PI * 0.45
      vg.setFillColor(0, 206 / 255, 201 / 255, 0.16)
      vg.setStrokeColor(129 / 255, 236 / 255, 236 / 255, 0.75)
      vg.setLineWidth(2.0)
      vg.beginPath(); vg.moveTo(0, 0); vg.arc(0, 0, 175, relAng - arc * 0.5, relAng + arc * 0.5, false, 22); vg.closePath()
      vg.fill(); vg.stroke()
    end

    vg.pop()
  end
end

-- ============================================================================
-- 13. SPAWN_INTRO (4 Atos — Atos 3 e 4 já exibem o novo corpo Gothic-Ink)
-- ============================================================================
local function drawReaperIntroBody(e, fc, progress)
  local pal, gr = mats.PALS.p1, mats.GRADS.p1

  if progress < 0.25 then
    local act1 = progress / 0.25
    local runeAng = e.introRuneAngle or (fc * 0.03)
    local vigR = 40 + act1 * 80

    vg.setFillGradient(setRad(SHARED.introVignette, 0, 38, 4, 0, 38, vigR * 1.5))
    vg.fillRect(-vigR * 1.5, -vigR, vigR * 3, vigR * 2.5)
    vg.setFillGradient(nil)

    vg.push()
    vg.translate(0, 40); vg.scale(1, 0.44)
    local sealR = 35 + act1 * 60
    vg.setFillGradient(setRad(SHARED.introSeal1, 0, 0, 4, 0, 0, sealR))
    vg.fillCircle(0, 0, sealR, 28)
    vg.setFillGradient(nil)

    vg.setStrokeColor(pal.soulBright); vg.setLineWidth(2.8); vg.strokeCircle(0, 0, sealR, 28)
    vg.setStrokeColor(pal.soulGlow); vg.setLineWidth(1.4); vg.strokeCircle(0, 0, sealR * 0.78, 24)

    vg.setFillColor("#ffffff")
    for g = 0, 9 do
      local ga = runeAng + g * (TAU / 10)
      vg.fillRect(cos(ga) * sealR * 0.89 - 2, sin(ga) * sealR * 0.89 - 2, 4, 4)
    end

    vg.setStrokeColor(0, 206 / 255, 201 / 255, 0.65); vg.setLineWidth(1.8)
    vg.beginPath()
    for p = 0, 4 do
      local pa = runeAng + p * (PI * 4 / 5)
      local px, py = cos(pa) * sealR * 0.75, sin(pa) * sealR * 0.75
      if p == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.closePath(); vg.stroke()

    vg.setStrokeColor(129 / 255, 236 / 255, 236 / 255, 0.45); vg.setLineWidth(1.6)
    for s = 0, 3 do
      local sBase = -runeAng * 2 + s * (PI * 0.5)
      vg.beginPath()
      for step = 0, 11 do
        local sr = sealR * (1 - step / 12)
        local sa = sBase + step * 0.28
        local sx, sy = cos(sa) * sr, sin(sa) * sr
        if step == 0 then vg.moveTo(sx, sy) else vg.lineTo(sx, sy) end
      end
      vg.stroke()
    end
    vg.pop()

    vg.push()
    vg.mulAlpha(act1 * 0.35)
    vg.setFillColor(pal.robeInk)
    vg.fillEllipse(0, -6, 20, 36, 0, 18)
    vg.pop()
    return
  end

  if progress < 0.50 then
    local act2 = (progress - 0.25) / 0.25

    vg.push()
    vg.translate(0, 40); vg.scale(1, 0.44)
    vg.setFillGradient(setRad(SHARED.introSeal2, 0, 0, 4, 0, 0, 95))
    vg.fillCircle(0, 0, 95, 30)
    vg.setFillGradient(nil)
    vg.setStrokeColor(pal.soulBright); vg.setLineWidth(3.2); vg.strokeCircle(0, 0, 95, 30)

    if e.introScytheEmbedded or act2 >= 0.35 then
      vg.setStrokeColor("#ffffff"); vg.setLineWidth(2.2)
      vg.beginPath()
      for ci = 1, #CRACK_ANGLES do
        local ca = CRACK_ANGLES[ci]
        local cLen = 45 + sin(ca * 5) * 25
        vg.moveTo(18, 0)
        vg.lineTo(18 + cos(ca) * cLen * 0.55 + sin(ca * 12) * 8, sin(ca) * cLen * 0.55)
        vg.lineTo(18 + cos(ca) * cLen, sin(ca) * cLen)
      end
      vg.stroke()
      vg.setStrokeColor(pal.soulBright); vg.setLineWidth(4.5)
      vg.beginPath()
      for ci = 1, #CRACK_ANGLES do
        local ca = CRACK_ANGLES[ci]
        local cLen = 45 + sin(ca * 5) * 25
        vg.moveTo(18, 0); vg.lineTo(18 + cos(ca) * cLen, sin(ca) * cLen)
      end
      vg.stroke()
    end
    vg.pop()

    local colW = 36 + sin(fc * 0.2) * 6
    vg.setFillGradient(setLin(SHARED.introColumn, -colW, 0, colW, 0))
    vg.fillRect(-colW, -160, colW * 2, 200)
    vg.setFillGradient(nil)

    if e.lanterns then
      for i = 1, #e.lanterns do
        local l = e.lanterns[i]
        local lx = cos(l.angle) * (l.dist * act2)
        local ly = sin(l.angle) * (l.dist * 0.48 * act2)
        vg.setStrokeColor(0, 206 / 255, 201 / 255, 0.75); vg.setLineWidth(2.2)
        vg.setLineDash(DASH.D_5_5, 0)
        vg.beginPath(); vg.moveTo(0, 30); vg.lineTo(lx, ly); vg.stroke()
        vg.setLineDash(nil)

        vg.setFillColor(pal.steelDark); vg.fillRect(lx - 6, ly - 8, 12, 16)
        vg.setStrokeColor(pal.soulBright); vg.setLineWidth(1.6); vg.strokeRect(lx - 6, ly - 8, 12, 16)
        vg.setFillColor(pal.soulGlow); vg.fillCircle(lx, ly, 4, 10)
      end
    end

    local scytheY = (e.introScytheY ~= nil) and e.introScytheY or (-600 * max(0, 1 - act2 * 2.8))
    vg.push()
    vg.translate(18 - 36, min(22, scytheY) + 10)
    vg.rotate(0.24)
    vg.scale(BODY_SCALE, BODY_SCALE)
    scythe.drawOrnateScythe(INTRO_FAKE_BOSS, 0, false, false, 0, fc, false, false)
    vg.pop()

    vg.push()
    vg.mulAlpha(0.35 + act2 * 0.55)
    vg.setFillColor(pal.robeInk)
    vg.fillEllipse(0, -10, 26, 46, 0, 18)
    if act2 > 0.35 then
      local ef = sin(fc * 0.3) * 3
      vg.setFillColor(pal.soulBright)
      vg.fillEllipse(-6, -26, 4 + ef * 0.5, 2.5, 0.2, 10)
      vg.fillEllipse(6, -26, 4 + ef * 0.5, 2.5, -0.2, 10)
      vg.setFillColor("#ffffff")
      vg.fillRect(-7, -27, 2, 2); vg.fillRect(5, -27, 2, 2)
      vg.setStrokeColor(129 / 255, 236 / 255, 236 / 255, 0.85); vg.setLineWidth(2.4)
      vg.beginPath()
      vg.moveTo(-6, -26); vg.lineTo(-24 - ef * 2, -30)
      vg.moveTo(6, -26); vg.lineTo(24 + ef * 2, -30)
      vg.stroke()
    end
    vg.pop()
    return
  end

  if progress < 0.75 then
    local act3 = (progress - 0.50) / 0.25
    local wingSpan = 0.36 + act3 * 0.88
    local bob = sin(fc * 0.08) * 4

    vg.setFillColor(3 / 255, 10 / 255, 18 / 255, (1 - act3) * 0.55)
    vg.fillEllipse(0, 0, 75, 95, 0, 24)

    vg.push()
    vg.scale(BODY_SCALE, BODY_SCALE)
    drawBodyCore(e, fc, bob, false, false, false, 0, pal, gr, false, wingSpan)
    scythe.drawOrnateScythe(e, bob, false, false, 0, fc, false, false)
    vg.pop()
    drawGothicLanterns(e, bob, fc, false, pal, gr)
    return
  end

  local act4 = (progress - 0.75) / 0.25
  local bob = sin(fc * 0.08) * 4

  vg.setStrokeColor(0, 206 / 255, 201 / 255, max(0, (1 - act4) * 0.65))
  vg.setLineWidth(3.5)
  vg.strokeCircle(0, 0, 80 + act4 * 380, 40)

  if act4 > 0.005 then
    vg.setStrokeColor(0, 206 / 255, 201 / 255, 0.85); vg.setLineWidth(4.2)
    vg.beginPath(); vg.arc(0, 0, 210, -PI * 0.5, -PI * 0.5 + TAU * act4, false, 36); vg.stroke()
    vg.setStrokeColor("#ffffff"); vg.setLineWidth(2.0); vg.stroke()
  end

  vg.push()
  vg.scale(BODY_SCALE, BODY_SCALE)
  drawBodyCore(e, fc, bob, false, false, false, 0, pal, gr, false, 1.24)
  scythe.drawOrnateScythe(e, bob, false, false, 0, fc, false, false)
  vg.pop()
  drawGothicLanterns(e, bob, fc, false, pal, gr)
end

-- ============================================================================
-- 14. ENTRY POINT PRINCIPAL (suporte a _isShadowPass)
-- ============================================================================
function M.draw(e, frameCount, world)
  if not e then return end
  local fc = frameCount or 0
  local isShadowPass = e._isShadowPass == true
  local mobAlpha = (not isShadowPass and world) and deathAnimation.getMobFadeAlpha(world) or 1.0
  if mobAlpha <= 0.001 then return end

  local pc = e.phaseCinematic
  local morph = pc and (pc.morphProgress or 0) or (e.transformationProgress or 0)
  local targetPhase = pc and pc.phase or (e.isPhase3 and 3 or (e.isEnraged and 2 or 1))
  local isVuln = e.isVulnerable == true or e.actionState == "RECOVERY"
  local isEnraged = (e.isEnraged == true) or (e.isPhase3 == true) or (targetPhase >= 2 and morph > 0.05)
  local isP3 = (e.isPhase3 == true) or (targetPhase == 3 and morph > 0.05)
  local pal, gr = selectPalette(isVuln, isEnraged, isP3)
  local collapseProg = e.collapseProgress or 0
  local bob = isVuln and (22 + collapseProg * 6) or (e.floatBob or 0)

  vg.push()
  vg.setIdentity()
  vg.setAlpha(mobAlpha)

  -- Caminho rápido & limpo para silhueta de sombra projetada (zero VFX, zero halos, zero lanternas)
  if isShadowPass then
    vg.push()
    vg.translate(e.x or 0, e.y or 0)
    if (e.facing or 1) == -1 then vg.scale(-1, 1) end
    vg.scale(BODY_SCALE, BODY_SCALE)
    if e.tilt and e.tilt ~= 0 then vg.rotate(e.tilt) end
    drawBodyCore(e, fc, bob, isVuln, isEnraged, isP3, collapseProg, pal, gr, true, nil)
    if not e.isUnarmed then
      scythe.drawOrnateScythe(e, bob, isVuln, isEnraged, collapseProg, fc, isP3, true)
      if e.hasDualScythes or isP3 then
        scythe.drawOffhandScythe(e, bob, isVuln, isEnraged, collapseProg, fc, isP3, true)
      end
    end
    vg.pop()
    vg.pop()
    return
  end

  -- 1. SPAWN_INTRO (4 Atos)
  if e.actionState == "SPAWN_INTRO" then
    local dur = e.introDuration or INTRO_DURATION
    local progress = clamp01(1 - ((e.introTimer or 0) / max(1, dur)))
    vg.push()
    vg.translate(e.x or 0, e.y or 0)
    if (e.facing or 1) == -1 then vg.scale(-1, 1) end
    fx.drawReaperIntroRitual(progress)
    drawReaperIntroBody(e, fc, progress)
    fx.drawReaperIntroDischarge(progress)
    vg.pop()
    vg.pop()
    return
  end

  local st = e.actionState
  local isWindup = (st == "WINDUP_RANGED" or st == "WINDUP" or st == "WINDUP_BOOMERANG"
    or st == "WINDUP_EXECUTION" or st == "WINDUP_SOUL_WELLS" or st == "WINDUP_TRIAD_SLASH")
  local isHarvest = (st == "VORTEX_HARVEST")
  local isAimingBlink = (st == "BLINK_AIM")

  -- 2. LAYER 1: Elementos absolutos de mundo
  fx.drawReaperRanged(e, fc)
  fx.drawSoulWells(e, fc)
  scythe.drawBoomerangScythe(e, fc)
  drawTriadClones(e, fc)
  fx.drawSoulShards(e, fc)
  fx.drawDeathTollRings(e, fc)
  fx.drawDeathTollBell(e, fc)
  fx.drawVeilCleaves(e, fc)
  fx.drawPurgatoryChains(e, fc)
  fx.drawSinnerShadow(e, fc)
  fx.drawWallOfRestless(e, fc)

  -- 3. LAYER 2: Elementos centrados no boss
  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  if isHarvest then fx.drawHarvestField(e, fc) end
  fx.drawSoulScytheAimLines(e, fc)
  fx.drawBlinkAimIndicator(e, fc)
  fx.drawSoulTetherBeam(e, bob, world, fc)
  drawGhostTrail(e)
  drawAfterImages(e)
  drawEyeTrails(e)
  drawGothicLanterns(e, bob, fc, isEnraged, pal, gr)
  if isVuln then fx.drawRecoveryGliph(e, fc) end
  vg.pop()

  -- 4. LAYER 3: Corpo principal Gothic-Ink em BODY_SCALE = 1.20
  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  if (e.facing or 1) == -1 then vg.scale(-1, 1) end
  vg.scale(BODY_SCALE, BODY_SCALE)

  if isAimingBlink then
    vg.mulAlpha(0.65 + sin(fc * 0.3) * 0.25)
  end
  if isWindup or isHarvest then
    vg.translate(sin(fc * 7.13) * 1.75, cos(fc * 9.37) * 1.75)
  end
  if e.tilt and e.tilt ~= 0 then
    vg.rotate(e.tilt)
  end

  if pc and morph > 0.05 then
    local soulAlpha = sin(morph * PI) * 0.65
    local ar, ag, ab = 162 / 255, 155 / 255, 254 / 255
    if targetPhase == 3 then ar, ag, ab = 223 / 255, 230 / 255, 233 / 255 end
    local r = 130 * (0.8 + 0.45 * morph)
    setDynRadRGBA(SHARED.dynAuraRad, 0, -20 + bob, 15, 0, -20 + bob, r, ar, ag, ab, soulAlpha * 0.45, 0)
    vg.setFillGradient(SHARED.dynAuraRad)
    vg.fillCircle(0, -20 + bob, r, 28)
    vg.setFillGradient(nil)
  end

  drawBodyCore(e, fc, bob, isVuln, isEnraged, isP3, collapseProg, pal, gr, false, nil)

  if e.isUnarmed then
    scythe.drawUnarmedSoulFlames(e, bob, fc)
  else
    scythe.drawOrnateScythe(e, bob, isVuln, isEnraged, collapseProg, fc, isP3, false)
    if e.hasDualScythes or isP3 then
      scythe.drawOffhandScythe(e, bob, isVuln, isEnraged, collapseProg, fc, isP3, false)
    end
  end

  vg.pop()
  vg.pop()
end

-- ============================================================================
-- 15. Auto-teste Headless Zero-GC (Fase 2 — sem screenshots)
-- ============================================================================
function M.runPhase2UnitTest()
  local lg = love.graphics
  local testC = nil
  local origTri = love.math.triangulate
  local prevC = lg.getCanvas()
  local prevJit = jit and jit.status and jit.status()
  local triCalls = 0
  local deltaKb = 0

  local ok, err = pcall(function()
    assert(type(M.BODY_PARTS) == "table" and type(M.BODY_PARTS.drawBodyCore) == "function", "BODY_PARTS missing")
    assert(type(M.BODY_PARTS.wings) == "function" and type(M.BODY_PARTS.head) == "function", "BODY_PARTS incomplete")

    testC = lg.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    lg.setCanvas(testC)

    local mock = {
      x = 128, y = 140, radius = 44, facing = 1,
      actionState = "IDLE", wingSpan = 0.85, wingFlap = 0.05,
      scytheAngle = -0.35, crankAngle = 0.05, jawDrop = 0.25,
      eyePulse = 0.6, haloAngle = 0.4, clothWavePhase = 0.35,
      tilt = 0.08, headTilt = 0.04, floatBob = 2.0, collapseProgress = 0.0,
      lanterns = {
        { active = true, angle = 0.2, dist = 110, radius = 16, hp = 3000, maxHp = 4000, isTargetable = false },
        { active = true, angle = 2.3, dist = 110, radius = 16, hp = 2500, maxHp = 4000, isTargetable = true },
        { active = true, angle = 4.4, dist = 110, radius = 16, hp = 4000, maxHp = 4000, isTargetable = true },
      },
      ghostTrail = {}, afterImages = {}, eyeTrails = {}, triadClones = {},
      soulWells = {}, soulShards = {}, veilCleaves = {},
    }

    -- Smoke test completo de M.draw em P1/P2/P3/Vuln/_isShadowPass + 4 atos de SPAWN_INTRO
    local states = {
      { isVuln = false, isEnraged = false, isP3 = false, hasDualScythes = false, state = "IDLE" },
      { isVuln = false, isEnraged = true,  isP3 = false, hasDualScythes = false, state = "IDLE" },
      { isVuln = false, isEnraged = true,  isP3 = true,  hasDualScythes = true,  state = "IDLE" },
      { isVuln = true,  isEnraged = false, isP3 = false, hasDualScythes = false, state = "RECOVERY" },
    }
    for i = 1, #states do
      local st = states[i]
      mock.isVulnerable = st.isVuln
      mock.isEnraged = st.isEnraged
      mock.isPhase3 = st.isP3
      mock.hasDualScythes = st.hasDualScythes
      mock.actionState = st.state
      mock._isShadowPass = false
      vg.reset(); vg.setAlpha(0.75)
      M.draw(mock, 30 + i * 7, nil)
      assert(abs(vg.getAlpha() - 0.75) < 1e-4, "vg alpha leaked in M.draw state " .. i)
      mock._isShadowPass = true
      vg.reset(); vg.setAlpha(0.75)
      M.draw(mock, 30 + i * 7, nil)
      assert(abs(vg.getAlpha() - 0.75) < 1e-4, "vg alpha leaked in shadow pass state " .. i)
    end
    mock._isShadowPass = false
    mock.isVulnerable = false
    mock.isEnraged = false
    mock.isPhase3 = false
    mock.hasDualScythes = false
    mock.actionState = "SPAWN_INTRO"
    mock.introDuration = INTRO_DURATION
    local introProgs = { 0.12, 0.38, 0.62, 0.88 }
    for i = 1, #introProgs do
      mock.introTimer = INTRO_DURATION * (1 - introProgs[i])
      vg.reset()
      M.draw(mock, 40 + i * 10, nil)
    end

    -- Zero-GC & Convexidade estrita no drawBodyCore (4 paletas + shadow pass)
    mock.actionState = "IDLE"
    mock.tilt = 0.20 -- força extremos de dobra do manto para testar convexidade
    local function runCoreStep(f)
      local m = f % 5
      local isV = (m == 3)
      local isE = (m == 1 or m == 2)
      local isP = (m == 2)
      local isSh = (m == 4)
      local pal, gr = selectPalette(isV, isE, isP)
      mock.hasDualScythes = isP
      mock.tilt = sin(f * 0.17) * 0.22
      mock.jawDrop = 0.25 + sin(f * 0.13) * 0.25
      mock.clothWavePhase = (f * 0.025) % 1
      vg.reset()
      vg.push()
      vg.translate(128, 140)
      drawBodyCore(mock, f, sin(f * 0.08) * 4, isV, isE, isP, 0, pal, gr, isSh, nil)
      vg.pop()
    end

    if jit and jit.off then jit.off(); jit.flush() end
    collectgarbage("collect")
    collectgarbage("collect")
    for w = 1, 20 do runCoreStep(w) end

    love.math.triangulate = function(...)
      triCalls = triCalls + 1
      return origTri(...)
    end
    collectgarbage("stop")
    local memBefore = collectgarbage("count")
    for f = 1, 120 do runCoreStep(20 + f) end
    local memAfter = collectgarbage("count")
    collectgarbage("restart")
    if prevJit and jit and jit.on then jit.on() end

    deltaKb = memAfter - memBefore
    if deltaKb < 0 then deltaKb = 0 end
    assert(triCalls == 0, "Expected tri=0 in drawBodyCore, got " .. tostring(triCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
  love.math.triangulate = origTri
  lg.setCanvas(prevC)
  if testC then testC:release() end

  if not ok then
    print("[UNIT BOSS4 FASE2 ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 FASE2 ZERO-GC] OK 120f delta=%.2fKB tri=%d smoke=P1/P2/P3/Vuln/Shadow/Intro4", deltaKb, triCalls))
  return true
end

return M
