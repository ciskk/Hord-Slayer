-- love-app/src/render/bosses/supremeReaperDeath.lua
-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Morte Cinemática Própria (360f / 6.0s) em 4 Atos:
--   Ato 1 (0.00–0.25): Estilhaçamento das Lanternas & Queda
--   Ato 2 (0.25–0.55): A Foice Cravada & Julgamento Quebrado
--   Ato 3 (0.55–0.82): Libertação das 64 Almas & Esvaziamento do Manto
--   Ato 4 (0.82–1.00): Relíquia Silenciada & Névoa da Abadia
-- 100% Zero-GC, estritamente convexo (tri = 0), zero vg.setShadow, zero vg.setLineDash.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.supremeReaperMaterials")
local scythe = require("src.render.bosses.supremeReaperScythe")

local M = {}

M.DURATION = mats.DEATH_DURATION -- 360f (6.0s)
M.SOUL_COUNT = 64
M.SHARD_COUNT = 28

local BODY_SCALE = mats.BODY_SCALE
local LANTERN_ORBIT_Y = mats.LANTERN_ORBIT_Y
local LANTERN_ORBIT_ASPECT = mats.LANTERN_ORBIT_ASPECT
local LANTERN_ORBIT_DIST = mats.LANTERN_ORBIT_DIST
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
local GOLDEN_ANGLE = 2.399963229728653

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local seg = mats.seg
local hashUnit = mats.hashUnit
local setLin = mats.setLin
local setRad = mats.setRad
local setDynRadRGBA = mats.setDynRadRGBA
local tracePolyN = mats.tracePolyN
local selectPalette = mats.selectPalette
local drawClothPanel = mats.drawClothPanel
local drawSoulGem = mats.drawSoulGem
local drawSpectralEnergyStroke = mats.drawSpectralEnergyStroke

local POLY_TRI = mats.POLY.TRI
local POLY_QUAD = mats.POLY.QUAD
local POLY_PENT = mats.POLY.PENT

local BODY_PARTS = nil
function M.bindParts(parts)
  BODY_PARTS = parts
end

-- ============================================================================
-- 1. Tabelas Determinísticas Pré-Alocadas (100% Zero-GC)
-- ============================================================================
local DEFAULT_LANTERN_ANGLES = { 0.2, 2.3, 4.4 }

-- 64 Almas Espectrais em 3 planos de profundidade
local SOULS = {}
for i = 1, M.SOUL_COUNT do
  local h1 = hashUnit(i * 1.43 + 0.17)
  local h2 = hashUnit(i * 2.71 + 0.39)
  local h3 = hashUnit(i * 4.09 + 0.73)
  local h4 = hashUnit(i * 5.87 + 0.21)
  local h5 = hashUnit(i * 7.19 + 0.63)

  local tier = (i <= 24) and 1 or ((i <= 48) and 2 or 3)
  local sz, tailLen, riseH, spiralR
  if tier == 1 then
    sz = 3.2 + h2 * 1.5
    tailLen = 12 + h3 * 8
    riseH = 125 + h4 * 110
    spiralR = 32 + h1 * 48
  elseif tier == 2 then
    sz = 4.6 + h2 * 1.9
    tailLen = 18 + h3 * 10
    riseH = 155 + h4 * 115
    spiralR = 26 + h1 * 58
  else
    sz = 5.8 + h2 * 2.0
    tailLen = 22 + h3 * 12
    riseH = 175 + h4 * 100
    spiralR = 22 + h1 * 68
  end

  SOULS[i] = {
    tier = tier,
    spawnP = 0.50 + h4 * 0.28,
    lifeSpan = 0.22 + h5 * 0.12,
    baseAng = ((i - 1) * GOLDEN_ANGLE) % TAU,
    swirlDir = (i % 2 == 0) and 1 or -1,
    swirlSpeed = 3.2 + h3 * 2.8,
    startR = 8 + h1 * 22,
    spiralR = spiralR * 1.28,
    riseH = riseH,
    sz = sz,
    tailLen = tailLen,
    wobbleFreq = 4.0 + h2 * 3.5,
    wobblePhase = h5 * TAU,
  }
end

-- 28 Estilhaços (1–12 lanternas Ato 1, 13–20 auréola Ato 1–2, 21–28 cinzas Ato 3)
local SHARDS = {}
for i = 1, M.SHARD_COUNT do
  local h1 = hashUnit(i * 3.11 + 0.53)
  local h2 = hashUnit(i * 6.37 + 0.19)
  local h3 = hashUnit(i * 8.91 + 0.87)
  local kind = (i <= 12) and "LANTERN" or ((i <= 20) and "HALO" or "CINDER")
  SHARDS[i] = {
    kind = kind,
    lanternIdx = ((i - 1) % 3) + 1,
    ang = ((i - 1) * GOLDEN_ANGLE + (h1 - 0.5) * 0.5) % TAU,
    dist = 42 + h2 * 96,
    lift = 24 + h3 * 64,
    spin = (i % 2 == 0 and 1 or -1) * (2.5 + h1 * 4.5),
    sz = (kind == "HALO") and (4.2 + h2 * 3.2) or (3.2 + h2 * 2.8),
    tStart = (kind == "LANTERN") and (0.04 + h3 * 0.08) or ((kind == "HALO") and (0.13 + h3 * 0.07) or (0.56 + h3 * 0.10)),
    tDur = (kind == "LANTERN") and (0.18 + h1 * 0.06) or ((kind == "HALO") and (0.24 + h1 * 0.06) or (0.22 + h1 * 0.08)),
  }
end

-- 10 Fendas Radiais do Selo Sepulcral ao redor da Foice cravada
local FLOOR_CRACKS = {}
for i = 1, 10 do
  local h1 = hashUnit(i * 2.13 + 0.41)
  local h2 = hashUnit(i * 4.77 + 0.67)
  local ang = ((i - 1) * (TAU / 10)) + (h1 - 0.5) * 0.24
  local len = 46 + h2 * 58
  local midJitter = (h1 - 0.5) * 0.26
  FLOOR_CRACKS[i] = {
    ca = cos(ang), sa = sin(ang),
    ma = cos(ang + midJitter), ms = sin(ang + midJitter),
    midL = len * 0.52, len = len,
  }
end

-- Mocks reutilizáveis (zero GC por frame)
local MOCK_BODY = {
  x = 0, y = 0, radius = 44, facing = 1,
  actionState = "DEATH_COLLAPSE",
  wingSpan = 0.8, wingFlap = 0,
  scytheAngle = -0.35, scytheGlow = 0.8, crankAngle = 0,
  scalesTilt = 0, astrolabeAngle = 0,
  jawDrop = 0.4, eyePulse = 0.8, haloAngle = 0,
  clothWavePhase = 0, tilt = 0, headTilt = 0, floatBob = 0,
  collapseProgress = 0, isUnarmed = false, hasDualScythes = false,
  isPhase3 = false, isEnraged = false, isVulnerable = false,
  _forceSingleScythe = true,
}

local MOCK_EMBEDDED_SCYTHE = {
  scytheAngle = 0.0, scytheGlow = 0.9, crankAngle = 0.0,
  scalesTilt = 0.0, astrolabeAngle = 0.0,
  _forceSingleScythe = true, _isEmbedded = true,
  hasDualScythes = false, isPhase3 = false,
}

-- ============================================================================
-- 2. Helpers Convexos Internos
-- ============================================================================
local function drawDiamond(cx, cy, rx, ry, fillCol, alpha, strokeCol, lw)
  POLY_QUAD[1], POLY_QUAD[2] = cx, cy - ry
  POLY_QUAD[3], POLY_QUAD[4] = cx + rx, cy
  POLY_QUAD[5], POLY_QUAD[6] = cx, cy + ry
  POLY_QUAD[7], POLY_QUAD[8] = cx - rx, cy
  vg.setFillColor(fillCol, alpha or 1)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  if strokeCol and lw and lw > 0 then
    vg.setStrokeColor(strokeCol, alpha or 1)
    vg.setLineWidth(lw)
    vg.stroke()
  end
end

local function drawGroundMist(p, fc, palSoul)
  local mistIn = smoothstep(seg(p, 0.00, 0.14))
  local mistOut = 1.0 - smoothstep(seg(p, 0.84, 1.00))
  local mistA = mistIn * mistOut
  if mistA <= 0.01 then return end

  local r = 74 + smoothstep(seg(p, 0.0, 0.72)) * 88 + sin(fc * 0.05) * 4
  vg.push()
  vg.translate(0, 48)
  vg.scale(1, 0.42)
  vg.mulAlpha(mistA)
  vg.setFillGradient(setRad(SHARED.deathSoulMist, 0, 0, 6, 0, 0, r))
  vg.fillCircle(0, 0, r, 28)
  vg.setFillGradient(nil)
  if p >= 0.25 and p < 0.88 then
    vg.setStrokeColor(palSoul.soulBright, 0.22 * (1 - seg(p, 0.65, 0.88)))
    vg.setLineWidth(2.0)
    vg.strokeCircle(0, 0, r * 0.62, 24)
  end
  vg.pop()
end

local function drawCrackedSeal(embedX, p, palSoul, fc)
  if p < 0.27 then return end
  local sealFade = 1.0 - smoothstep(seg(p, 0.82, 0.96))
  if sealFade <= 0.01 then return end

  local crackGrow = smoothstep(seg(p, 0.27, 0.36))
  local pulse = 0.72 + 0.28 * sin(fc * 0.16)

  vg.push()
  vg.translate(embedX, 46)
  vg.scale(1, 0.44)
  vg.mulAlpha(sealFade)

  -- Anel rúnico partido sob a lâmina
  vg.setStrokeColor(palSoul.steelInk, 0.75)
  vg.setLineWidth(4.8)
  vg.strokeCircle(0, 0, 46 * crackGrow + 10, 24)
  vg.setStrokeColor(palSoul.soulBright, 0.80 * pulse)
  vg.setLineWidth(2.0)
  vg.strokeCircle(0, 0, 46 * crackGrow + 10, 24)

  -- 10 fendas radiais incandescentes
  vg.beginPath()
  for i = 1, #FLOOR_CRACKS do
    local c = FLOOR_CRACKS[i]
    local mL = c.midL * crackGrow
    local fL = c.len * crackGrow
    vg.moveTo(0, 0)
    vg.lineTo(c.ma * mL, c.ms * mL)
    vg.lineTo(c.ca * fL, c.sa * fL)
  end
  drawSpectralEnergyStroke(palSoul, 1.8, 0.45, 0.82 * pulse)

  -- Onda de impacto expansiva logo após a cravada da foice
  if p >= 0.27 and p <= 0.46 then
    local u = seg(p, 0.27, 0.46)
    local ringR = 16 + u * 185
    vg.setStrokeColor(palSoul.soulGlow, (1 - u) * 0.82)
    vg.setLineWidth(4.2 * (1 - u) + 1.0)
    vg.strokeCircle(0, 0, ringR, 30)
  end

  vg.pop()
end

local function drawShatterAndLanterns(e, p, palStart, palSoul, fc)
  if p >= 0.46 then return end
  local angles = e.deathLanternAngles
  local nAng = (angles and #angles > 0) and #angles or #DEFAULT_LANTERN_ANGLES

  -- Colapso rápido da Rede Espiritual (p < 0.12)
  if p < 0.12 and nAng >= 2 then
    local netA = 1.0 - seg(p, 0.00, 0.12)
    vg.beginPath()
    for i = 1, nAng do
      local a1 = (angles and angles[i]) or DEFAULT_LANTERN_ANGLES[i]
      local a2 = (angles and angles[(i % nAng) + 1]) or DEFAULT_LANTERN_ANGLES[(i % nAng) + 1]
      local x1, y1 = cos(a1) * LANTERN_ORBIT_DIST, LANTERN_ORBIT_Y + sin(a1) * LANTERN_ORBIT_DIST * LANTERN_ORBIT_ASPECT
      local x2, y2 = cos(a2) * LANTERN_ORBIT_DIST, LANTERN_ORBIT_Y + sin(a2) * LANTERN_ORBIT_DIST * LANTERN_ORBIT_ASPECT
      vg.moveTo(x1, y1)
      vg.lineTo(x2, y2)
    end
    drawSpectralEnergyStroke(palStart, 2.2, 0.45, netA * 0.85)
  end

  -- Anéis de estouro das lanternas no Ato 1
  if p < 0.26 then
    for i = 1, nAng do
      local a = (angles and angles[i]) or DEFAULT_LANTERN_ANGLES[i]
      local trigger = 0.04 + (i - 1) * 0.035
      if p >= trigger and p < trigger + 0.14 then
        local u = seg(p, trigger, trigger + 0.14)
        local lx = cos(a) * LANTERN_ORBIT_DIST
        local ly = LANTERN_ORBIT_Y + sin(a) * LANTERN_ORBIT_DIST * LANTERN_ORBIT_ASPECT
        local ringR = 10 + u * 44
        vg.setStrokeColor(palStart.soulGlow, (1 - u) * 0.90)
        vg.setLineWidth(3.0 * (1 - u) + 0.8)
        vg.strokeCircle(lx, ly, ringR, 18)
        if u < 0.45 then
          drawDiamond(lx, ly, 12 * (1 - u * 1.8), 16 * (1 - u * 1.8), "#ffffff", (1 - u * 2.0), nil, 0)
        end
      end
    end
  end

  -- Estilhaços de lanterna (1–12) e arcos da auréola (13–20)
  for i = 1, 20 do
    local s = SHARDS[i]
    if p >= s.tStart and p <= s.tStart + s.tDur then
      local u = seg(p, s.tStart, s.tStart + s.tDur)
      local ox, oy = 0, -68 * BODY_SCALE
      if s.kind == "LANTERN" then
        local li = ((s.lanternIdx - 1) % nAng) + 1
        local a = (angles and angles[li]) or DEFAULT_LANTERN_ANGLES[li]
        ox = cos(a) * LANTERN_ORBIT_DIST
        oy = LANTERN_ORBIT_Y + sin(a) * LANTERN_ORBIT_DIST * LANTERN_ORBIT_ASPECT
      end
      local sx = ox + cos(s.ang) * s.dist * u
      local sy = oy + sin(s.ang) * s.dist * 0.55 * u - sin(u * PI) * s.lift * 0.55 + u * u * 38
      local fade = 1.0 - smoothstep(seg(u, 0.58, 1.0))
      local col = (s.kind == "HALO") and palStart.goldLit or palStart.soulGlow
      local rim = (s.kind == "HALO") and palSoul.soulCore or palStart.steelInk
      vg.push()
      vg.translate(sx, sy)
      vg.rotate(s.spin * u * 3.0 + fc * 0.04)
      POLY_TRI[1], POLY_TRI[2] = 0, -s.sz * 1.2
      POLY_TRI[3], POLY_TRI[4] = s.sz * 0.72, s.sz * 0.65
      POLY_TRI[5], POLY_TRI[6] = -s.sz * 0.72, s.sz * 0.50
      vg.setFillColor(col, fade)
      tracePolyN(POLY_TRI, 6); vg.fill()
      vg.setStrokeColor(rim, fade * 0.85); vg.setLineWidth(0.9); vg.stroke()
      vg.pop()
    end
  end
end

local function drawMaskCracksAndPlume(p, fc, palSoul, collapseProg)
  if p < 0.28 or p >= 0.66 then return end
  local envIn = smoothstep(seg(p, 0.28, 0.36))
  local envOut = 1.0 - smoothstep(seg(p, 0.56, 0.66))
  local a = envIn * envOut
  if a <= 0.01 then return end

  local headY = (-39 + collapseProg * 9) * BODY_SCALE

  -- Coluna vertical de alma escapando da máscara/peito
  local plumeH = 74 + smoothstep(seg(p, 0.30, 0.58)) * 96
  local plumeW = 24 + sin(fc * 0.24) * 4
  vg.push()
  vg.translate(0, headY)
  vg.mulAlpha(a * 0.85)
  vg.setFillGradient(setRad(SHARED.deathVortex, 0, -plumeH * 0.35, 3, 0, -plumeH * 0.35, plumeH * 0.65))
  vg.fillEllipse(0, -plumeH * 0.35, plumeW, plumeH * 0.58, 0, 18)
  vg.setFillGradient(nil)

  -- 4 rachaduras luminosas sobre a máscara funerária em marfim
  vg.beginPath()
  vg.moveTo(-2, -16); vg.lineTo(-5, -2); vg.lineTo(-9, 9)
  vg.moveTo(2, -15);  vg.lineTo(6, -1);  vg.lineTo(10, 11)
  vg.moveTo(-5, -2);  vg.lineTo(4, 2)
  vg.moveTo(0, -8);   vg.lineTo(1, 6)
  drawSpectralEnergyStroke(palSoul, 1.8, 0.50, 0.96)
  drawDiamond(0, -1, 4.5, 6.2, "#ffffff", 0.95, palSoul.soulBright, 1.1)
  vg.pop()
end

local function drawSoulLayer(tierFilter, p, fc, palSoul)
  if p < 0.50 then return end
  local isT1 = (tierFilter == 1)
  local isT3 = (tierFilter == 3)
  for i = 1, M.SOUL_COUNT do
    local s = SOULS[i]
    if s.tier == tierFilter and p >= s.spawnP and p <= s.spawnP + s.lifeSpan then
      local u = seg(p, s.spawnP, s.spawnP + s.lifeSpan)
      local alpha = sin(u * PI) * (isT1 and 0.62 or (isT3 and 0.95 or 0.82))
      if alpha > 0.02 then
        local ang = s.baseAng + s.swirlDir * s.swirlSpeed * u
        local rad = lerp(s.startR, s.spiralR, smoothstep(u))
        local wob = sin(u * s.wobbleFreq + s.wobblePhase + fc * 0.08) * 6.5
        local sx = cos(ang) * rad + wob * 0.5
        local sy = 6 - u * s.riseH + sin(ang) * rad * 0.28
        local tx = sx - cos(ang) * s.tailLen * 0.32 - s.swirlDir * sin(ang) * 4.0
        local ty = sy + s.tailLen * (0.65 + 0.35 * u)

        -- Cauda de fita convexa em losango alongado (POLY_QUAD)
        local dx, dy = sx - tx, sy - ty
        local len = max(0.001, sqrt(dx * dx + dy * dy))
        local nx, ny = -dy / len, dx / len
        local hw = s.sz * 0.52
        POLY_QUAD[1], POLY_QUAD[2] = sx + nx * hw * 0.35, sy + ny * hw * 0.35
        POLY_QUAD[3], POLY_QUAD[4] = sx - nx * hw * 0.35, sy - ny * hw * 0.35
        POLY_QUAD[5], POLY_QUAD[6] = (sx + tx) * 0.5 - nx * hw * 0.55, (sy + ty) * 0.5 - ny * hw * 0.55
        POLY_QUAD[7], POLY_QUAD[8] = tx, ty
        -- Use strictly convex kite shape from top tip -> right -> bottom tail -> left
        POLY_QUAD[1], POLY_QUAD[2] = sx, sy - s.sz * 0.95
        POLY_QUAD[3], POLY_QUAD[4] = sx + nx * hw, sy + ny * hw
        POLY_QUAD[5], POLY_QUAD[6] = tx, ty
        POLY_QUAD[7], POLY_QUAD[8] = sx - nx * hw, sy - ny * hw
        vg.setFillColor(isT3 and palSoul.soulCore or (isT1 and palSoul.soulMid or palSoul.soulGlow), alpha * 0.78)
        tracePolyN(POLY_QUAD, 8); vg.fill()

        -- Núcleo brilhante da alma em losango
        drawDiamond(sx, sy, s.sz * 0.44, s.sz * 0.62, isT3 and "#ffffff" or palSoul.soulCore, alpha, nil, 0)
      end
    end
  end
end

local function drawCollapsedCloak(p, pal, gr)
  if p < 0.54 or p >= 0.98 then return end
  local inA = smoothstep(seg(p, 0.54, 0.64))
  local outA = 1.0 - smoothstep(seg(p, 0.84, 0.97))
  local a = inA * outA
  if a <= 0.01 then return end

  vg.push()
  vg.mulAlpha(a)

  -- Painel traseiro amplo do manto vazio desabado no solo (pentágono convexo)
  POLY_PENT[1], POLY_PENT[2] = -44, 49
  POLY_PENT[3], POLY_PENT[4] = -20, 32
  POLY_PENT[5], POLY_PENT[6] =  16, 33
  POLY_PENT[7], POLY_PENT[8] =  42, 48
  POLY_PENT[9], POLY_PENT[10] = 0,  57
  drawClothPanel(POLY_PENT, 10, gr.robeShade, -44, 32, 42, 57, pal, 1.6, 3, 5, pal.robeRim)

  -- Dobra lateral esquerda (ombreira caída)
  POLY_QUAD[1], POLY_QUAD[2] = -40, 48
  POLY_QUAD[3], POLY_QUAD[4] = -22, 34
  POLY_QUAD[5], POLY_QUAD[6] =  -8, 41
  POLY_QUAD[7], POLY_QUAD[8] = -24, 52
  drawClothPanel(POLY_QUAD, 8, gr.robeMid, -40, 34, -8, 52, pal, 1.4, 1, 3, pal.robeRim)

  -- Estola dourada caída sobre o manto
  POLY_QUAD[1], POLY_QUAD[2] = -7, 33
  POLY_QUAD[3], POLY_QUAD[4] =  5, 33
  POLY_QUAD[5], POLY_QUAD[6] =  9, 54
  POLY_QUAD[7], POLY_QUAD[8] = -10, 54
  drawClothPanel(POLY_QUAD, 8, gr.goldTrim, -7, 33, 9, 54, pal, 1.15, 1, 7, pal.goldHi)
  drawSoulGem(0, 44, 3.2, 4.2, pal, 0.30 * (1 - seg(p, 0.65, 0.90)))

  -- Dobra frontal do capuz vazio repousando à esquerda
  POLY_QUAD[1], POLY_QUAD[2] = -26, 38
  POLY_QUAD[3], POLY_QUAD[4] = -10, 30
  POLY_QUAD[5], POLY_QUAD[6] =  -1, 41
  POLY_QUAD[7], POLY_QUAD[8] = -20, 47
  drawClothPanel(POLY_QUAD, 8, gr.robeMid, -26, 30, -1, 47, pal, 1.45, 1, 3, pal.robeRim)

  vg.pop()
end

local function drawCinders(p, fc, palSoul)
  if p < 0.56 or p >= 0.94 then return end
  for i = 21, M.SHARD_COUNT do
    local s = SHARDS[i]
    if p >= s.tStart and p <= s.tStart + s.tDur then
      local u = seg(p, s.tStart, s.tStart + s.tDur)
      local sx = cos(s.ang) * (14 + s.dist * 0.45 * u)
      local sy = 20 - u * (s.lift + 42) + sin(fc * 0.14 + i) * 4
      local fade = sin(u * PI)
      drawDiamond(sx, sy, s.sz * 0.52, s.sz * 0.72, (i % 2 == 0) and palSoul.goldHi or palSoul.soulGlow, fade, nil, 0)
    end
  end
end

local function drawEmbeddedScythe(embedX, p, fc, palStart, palSoul)
  if p < 0.25 then return end
  local plungeU = smoothstep(seg(p, 0.25, 0.30))
  local sy = lerp(-118, 46, plungeU)
  local sway = (p < 0.36) and (sin((p - 0.30) * 140) * 0.045 * (1 - seg(p, 0.30, 0.36))) or 0
  local quench = (p >= 0.84)
  local fade = 1.0 - smoothstep(seg(p, 0.88, 1.00))
  if fade <= 0.01 then return end

  MOCK_EMBEDDED_SCYTHE.scytheAngle = -0.05 + sway
  MOCK_EMBEDDED_SCYTHE.scytheGlow = (p < 0.82) and (0.45 + 0.35 * sin(fc * 0.14)) or 0.0
  MOCK_EMBEDDED_SCYTHE.crankAngle = sway * 4.0
  MOCK_EMBEDDED_SCYTHE.scalesTilt = sway * 2.0
  MOCK_EMBEDDED_SCYTHE.astrolabeAngle = (p < 0.82) and (fc * 0.05) or 0.4

  local sc = BODY_SCALE * 0.88
  vg.push()
  vg.mulAlpha(fade)
  vg.translate(embedX - mats.SCYTHE_PIVOT_X * sc, sy - (mats.SCYTHE_PIVOT_Y + 32) * sc)
  vg.scale(sc, sc)
  scythe.drawOrnateScythe(MOCK_EMBEDDED_SCYTHE, 0, quench, not quench and (palStart.key == "p2" or palStart.key == "p3"), 0, fc, (not quench) and (palStart.key == "p3"), false)
  vg.pop()

  -- Aro de impacto / poeira de pedra onde a haste fura o selo
  if plungeU >= 0.85 then
    vg.setFillColor(palSoul.robeInk, fade * 0.90)
    vg.fillEllipse(embedX, 46, 9, 3.8, 0, 12)
    vg.setStrokeColor(palSoul.soulGlow, fade * 0.65)
    vg.setLineWidth(1.2)
    vg.strokeEllipse(embedX, 46, 10, 4.2, 0, 12)
  end

  -- Poeira dourada/turquesa subindo ao dissolver a relíquia no Ato 4
  if p >= 0.86 then
    local du = seg(p, 0.86, 1.00)
    for k = 0, 7 do
      local kp = (du * 1.4 + k * 0.125) % 1
      local dx = embedX + sin(k * 2.3 + fc * 0.09) * (10 + kp * 18)
      local dy = 38 - kp * 110
      drawDiamond(dx, dy, 2.1, 3.0, (k % 2 == 0) and palSoul.goldHi or palSoul.soulGlow, sin(kp * PI) * (1 - du * 0.6), nil, 0)
    end
  end
end

-- ============================================================================
-- 3. ENTRY POINT PRINCIPAL (4 Atos em 360f)
-- ============================================================================
function M.draw(e, frameCount)
  if not e or not BODY_PARTS then return end
  local fc = frameCount or 0
  local maxT = max(1, e.deathMaxTimer or M.DURATION)
  local p = clamp01(e.deathProgress or (1 - ((e.deathTimer or 0) / maxT)))
  local facing = ((e.facing or 1) < 0) and -1 or 1
  local palStart, grStart = selectPalette(false, e.isEnraged == true, e.isPhase3 == true)
  local palSoul, grSoul = mats.PALS.p1, mats.GRADS.p1
  local embedX = 56

  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  if facing == -1 then vg.scale(-1, 1) end

  -- 1. Névoa sepulcral & selo rachado no chão
  drawGroundMist(p, fc, palSoul)
  drawCrackedSeal(embedX, p, palSoul, fc)

  -- 2. Almas distantes (Tier 1 atrás do manto e da foice)
  drawSoulLayer(1, p, fc, palSoul)

  -- 3. Corpo principal (Atos 1–2 + fade out em Ato 3) ou manto colapsado (Atos 3–4)
  if p < 0.68 then
    local bodyFade = (p < 0.54) and 1.0 or (1.0 - smoothstep(seg(p, 0.54, 0.68)))
    local shakeAmp = 0
    if p < 0.25 then
      shakeAmp = 1.2 + 4.4 * (p / 0.25)
    elseif p < 0.55 then
      shakeAmp = 3.2 * (1 - seg(p, 0.25, 0.55))
    end
    local sx = (shakeAmp > 0) and (sin(fc * 2.13) * shakeAmp) or 0
    local sy = (shakeAmp > 0) and (cos(fc * 2.87) * shakeAmp * 0.65) or 0

    local wingSpan, collapseP, jawDrop, scytheAng
    if p < 0.25 then
      local u1 = smoothstep(p / 0.25)
      wingSpan = lerp(0.95, 0.34, u1)
      collapseP = u1 * 0.42
      jawDrop = 0.35 + u1 * 0.55
      scytheAng = lerp(-0.35, 0.05, u1)
    elseif p < 0.55 then
      local u2 = smoothstep(seg(p, 0.25, 0.55))
      wingSpan = lerp(0.34, 0.08, u2)
      collapseP = lerp(0.42, 0.88, u2)
      jawDrop = lerp(0.90, 0.65, u2)
      scytheAng = 0.05
    else
      wingSpan = 0.06
      collapseP = 0.94
      jawDrop = 0.45
      scytheAng = 0.05
    end

    MOCK_BODY.wingSpan = wingSpan
    MOCK_BODY.wingFlap = sin(fc * 0.14) * (0.06 * wingSpan)
    MOCK_BODY.collapseProgress = collapseP
    MOCK_BODY.jawDrop = jawDrop
    MOCK_BODY.scytheAngle = scytheAng
    MOCK_BODY.scytheGlow = (p < 0.25) and 0.95 or 0.25
    MOCK_BODY.crankAngle = sin(fc * 0.22) * 0.25 * (1 - collapseP)
    MOCK_BODY.haloAngle = fc * 0.06
    MOCK_BODY.clothWavePhase = (fc * 0.025) % 1
    MOCK_BODY.tilt = sin(fc * 0.19) * 0.06 * (1 - seg(p, 0.35, 0.65))
    MOCK_BODY.headTilt = collapseP * 0.16
    MOCK_BODY.isUnarmed = (p >= 0.25)
    MOCK_BODY.isEnraged = e.isEnraged == true
    MOCK_BODY.isPhase3 = e.isPhase3 == true
    MOCK_BODY.hasDualScythes = false

    local usePal = (p < 0.56) and palStart or palSoul
    local useGr = (p < 0.56) and grStart or grSoul

    vg.push()
    vg.translate(sx, sy)
    vg.scale(BODY_SCALE, BODY_SCALE)
    vg.mulAlpha(bodyFade)
    BODY_PARTS.drawBodyCore(MOCK_BODY, fc, 0, false, MOCK_BODY.isEnraged, MOCK_BODY.isPhase3, collapseP, usePal, useGr, false, wingSpan)
    if p < 0.25 then
      scythe.drawOrnateScythe(MOCK_BODY, 0, false, MOCK_BODY.isEnraged, collapseP, fc, false, false)
    end
    vg.pop()

    drawMaskCracksAndPlume(p, fc, palSoul, collapseP)
  end

  -- 4. Manto vazio desabado no solo (Atos 3–4)
  drawCollapsedCloak(p, palSoul, grSoul)

  -- 5. Estilhaçamento das lanternas e auréola (Atos 1–2) + cinzas (Ato 3)
  drawShatterAndLanterns(e, p, palStart, palSoul, fc)
  drawCinders(p, fc, palSoul)

  -- 6. Foice do Destino cravada como monumento (Atos 2–4)
  drawEmbeddedScythe(embedX, p, fc, palStart, palSoul)

  -- 7. Almas médias e frontais (Tiers 2 & 3 em espiral ascendente)
  drawSoulLayer(2, p, fc, palSoul)
  drawSoulLayer(3, p, fc, palSoul)

  vg.pop()
end

-- ============================================================================
-- 4. Auto-teste Headless Zero-GC (Fase 5)
-- ============================================================================
function M.runUnitTest()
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
    assert(M.SOUL_COUNT == 64, "Expected SOUL_COUNT=64")
    local renderer = require("src.render.bosses.supremeReaperRenderer")
    M.bindParts(renderer.BODY_PARTS)

    testC = lg.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    lg.setCanvas({ testC, stencil = true })

    vg.setShadow = function(...)
      shadowCalls = shadowCalls + 1
      return origSetShadow(...)
    end

    local mock = {
      x = 128, y = 148, radius = 44, facing = 1,
      actionState = "DEATH_COLLAPSE", deathMaxTimer = M.DURATION,
      deathTimer = M.DURATION, deathProgress = 0,
      isEnraged = true, isPhase3 = true,
      deathLanternAngles = { 0.2, 2.3, 4.4 },
    }

    -- Varredura em 16 instantes pelos 4 Atos + preservação de alpha
    for i = 0, 15 do
      mock.deathProgress = i / 15
      mock.deathTimer = M.DURATION * (1 - mock.deathProgress)
      vg.reset(); vg.setAlpha(0.80)
      M.draw(mock, 20 + i * 12)
      assert(abs(vg.getAlpha() - 0.80) < 1e-4, "vg alpha leaked in death frame " .. i)
    end
    assert(shadowCalls == 0, "Expected shadowCalls=0 in supremeReaperDeath, got " .. tostring(shadowCalls))

    -- Zero-GC & Convexidade estrita por 120 frames
    local function runStep(f)
      mock.deathProgress = ((f - 1) % 120) / 119
      mock.deathTimer = M.DURATION * (1 - mock.deathProgress)
      vg.reset()
      M.draw(mock, f)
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
    assert(triCalls == 0, "Expected tri=0 in supremeReaperDeath, got " .. tostring(triCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
  love.math.triangulate = origTri
  vg.setShadow = origSetShadow
  lg.setCanvas(prevC)
  if testC then testC:release() end

  if not ok then
    print("[UNIT BOSS4 FASE5 DEATH ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 FASE5 DEATH ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d souls=%d", deltaKb, triCalls, shadowCalls, M.SOUL_COUNT))
  return true
end

return M
