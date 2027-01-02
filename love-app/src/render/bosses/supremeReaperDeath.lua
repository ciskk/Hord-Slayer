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
local throne = require("src.render.bosses.supremeReaperThrone")

local M = {}

M.DURATION = mats.DEATH_DURATION -- 360f (6.0s)
M.SOUL_COUNT = 64
M.SHARD_COUNT = 28

local BODY_SCALE = mats.BODY_SCALE                  -- 1.80
local GROUND_Y = mats.FOOT_LOCAL_Y * BODY_SCALE     -- 133.2
local EMBED_X = 122                                 -- lateral direita colossal (libera o rosto no Ato 2)
local LANTERN_ORBIT_Y = mats.LANTERN_ORBIT_Y        -- 34
local LANTERN_ORBIT_ASPECT = mats.LANTERN_ORBIT_ASPECT -- 0.42
local LANTERN_ORBIT_DIST = mats.LANTERN_ORBIT_DIST  -- 168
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
local drawSpectralEnergyStroke = mats.drawSpectralEnergyStroke

local POLY_TRI = mats.POLY.TRI
local POLY_QUAD = mats.POLY.QUAD
local POLY_PENT = mats.POLY.PENT
local POLY_HEX = mats.POLY.HEX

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

-- 28 Estilhaços (1–12 lanternas Ato 1, 13–20 lascas de osso Ato 1–2, 21–28 cinzas Ato 3)
local SHARDS = {}
for i = 1, M.SHARD_COUNT do
  local h1 = hashUnit(i * 3.11 + 0.53)
  local h2 = hashUnit(i * 6.37 + 0.19)
  local h3 = hashUnit(i * 8.91 + 0.87)
  local kind = (i <= 12) and "LANTERN" or ((i <= 20) and "BONE" or "CINDER")
  SHARDS[i] = {
    kind = kind,
    lanternIdx = ((i - 1) % 3) + 1,
    ang = ((i - 1) * GOLDEN_ANGLE + (h1 - 0.5) * 0.5) % TAU,
    dist = 48 + h2 * 118,
    lift = 28 + h3 * 72,
    spin = (i % 2 == 0 and 1 or -1) * (2.5 + h1 * 4.5),
    sz = (kind == "BONE") and (4.2 + h2 * 2.8) or (3.4 + h2 * 2.8),
    tStart = (kind == "LANTERN") and (0.04 + h3 * 0.08) or ((kind == "BONE") and (0.13 + h3 * 0.07) or (0.56 + h3 * 0.10)),
    tDur = (kind == "LANTERN") and (0.18 + h1 * 0.06) or ((kind == "BONE") and (0.24 + h1 * 0.06) or (0.22 + h1 * 0.08)),
  }
end

-- 10 Fendas Radiais do Selo Sepulcral ao redor da Foice cravada (escala colossal 1.45×)
local FLOOR_CRACKS = {}
for i = 1, 10 do
  local h1 = hashUnit(i * 2.13 + 0.41)
  local h2 = hashUnit(i * 4.77 + 0.67)
  local ang = ((i - 1) * (TAU / 10)) + (h1 - 0.5) * 0.24
  local len = (46 + h2 * 58) * 1.45
  local midJitter = (h1 - 0.5) * 0.26
  FLOOR_CRACKS[i] = {
    ca = cos(ang), sa = sin(ang),
    ma = cos(ang + midJitter), ms = sin(ang + midJitter),
    midL = len * 0.52, len = len,
  }
end

-- 3 costelas soltas grossas sobre os trapos do manto desabado (Ato 3–4)
local COLLAPSED_RIBS = {
  { cx = -34, cy = 4,  rot = -0.32, hw = 14.5, hh = 3.3 },
  { cx =  26, cy = 2,  rot =  0.24, hw = 16.0, hh = 3.5 },
  { cx =  14, cy = 10, rot = -0.14, hw = 13.0, hh = 3.1 },
}
local DEATH_TOOTH_X = { -3.40, -2.70, -1.90, -0.98, 0.00, 0.98, 1.90, 2.70, 3.40 }

-- Mocks reutilizáveis (zero GC por frame)
local MOCK_BODY = {
  x = 0, y = 0, radius = 64, facing = 1,
  actionState = "DEATH_COLLAPSE",
  scytheAngle = 0.0, walkPhase = 0, moveSpeedNorm = 0,
  jawDrop = 0.0, clothWavePhase = 0, tilt = 0, headTilt = 0, floatBob = 0,
  collapseProgress = 0, isUnarmed = false, hasDualScythes = false,
  isPhase3 = false, isEnraged = false, isVulnerable = false,
  _forceSingleScythe = true,
}

local MOCK_EMBEDDED_SCYTHE = {
  scytheAngle = 0.24,
  _forceSingleScythe = true, _isEmbedded = true,
  hasDualScythes = false, isPhase3 = false,
}

local DEATH_POSE_SCRATCH = {
  shadowAlpha = 1.0, shadowOffsetX = 0.0, shadowScaleX = 1.0,
  pelvisX = 0.0, pelvisY = 0.0, pelvisRot = 0.0, pelvisAlpha = 1.0,
  spineAlpha = 1.0, legsAlpha = 1.0,
  useLegIK = true,
  footLX = -13.0, footLY = 59.0, footLRot = 0.0, kneeBendL = 1, footLDepth = 0.0, footLLiftFrac = 0.0,
  footRX =  13.0, footRY = 59.0, footRRot = 0.0, kneeBendR = -1, footRDepth = 0.0, footRLiftFrac = 0.0,
  vertDX = { 0.0, 0.0, 0.0, 0.0 },
  vertDY = { 0.0, 0.0, 0.0, 0.0 },
  vertAlpha = { 1.0, 1.0, 1.0, 1.0 },
  torsoX = 0.0, torsoY = 0.0, torsoLean = 0.0, torsoAlpha = 1.0,
  cloakAlpha = 1.0, cloakLift = 0.0, cloakDragX = 0.0,
  shawlAlpha = 1.0, shawlLift = 0.0,
  armsAlpha = 1.0,
  armLMode = "OPEN", armLX = -30.5, armLY = 7.0, armLRot = -0.10, armLBend = -1, armLDir = -1, armLScale = 1.0, armLInFront = true,
  armRMode = "OPEN", armRX =  30.5, armRY = 7.0, armRRot =  0.10, armRBend =  1, armRDir =  1, armRScale = 1.0, armRInFront = true,
  scytheRGripX = nil, scytheRGripY = nil, scytheRGripRot = nil,
  scytheLGripX = nil, scytheLGripY = nil, scytheLGripRot = nil,
  headDetached = false, headX = 0.0, headY = 0.0, headTilt = 0.0, skullTilt = 0.0,
  jawDrop = 0.0, hoodAlpha = 1.0, skullAlpha = 1.0,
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

local function drawGroundMist(p, fc, palSoul, grSoul)
  local mistIn = smoothstep(seg(p, 0.00, 0.14))
  local mistOut = 1.0 - smoothstep(seg(p, 0.84, 1.00))
  local mistA = mistIn * mistOut
  if mistA <= 0.01 then return end

  local r = 110 + smoothstep(seg(p, 0.0, 0.72)) * 105 + sin(fc * 0.05) * 5
  vg.push()
  vg.setBlendMode("alpha")
  vg.translate(0, GROUND_Y)
  vg.mulAlpha(mistA * 0.90)
  vg.push()
  vg.scale(r, r * 0.42)
  vg.setFillGradient(setRad(grSoul.mistGround, 0, 0, 0.04, 0, 0, 1.0))
  vg.fillCircle(0, 0, 1.0, 28)
  vg.setFillGradient(nil)
  vg.pop()

  if p >= 0.25 and p < 0.88 then
    vg.scale(1, 0.42)
    vg.setStrokeColor(palSoul.crystalMid, 0.18 * (1 - seg(p, 0.65, 0.88)))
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
  vg.translate(embedX, GROUND_Y)
  vg.scale(1, 0.44)
  vg.mulAlpha(sealFade)

  -- Anel rúnico partido sob a lâmina (escala 1.45×)
  vg.setStrokeColor(palSoul.steelInk, 0.78)
  vg.setLineWidth(5.2)
  vg.strokeCircle(0, 0, 67 * crackGrow + 14, 28)
  vg.setStrokeColor(palSoul.crystalMid, 0.62 * pulse)
  vg.setLineWidth(2.0)
  vg.strokeCircle(0, 0, 67 * crackGrow + 14, 28)

  -- 10 fendas radiais sepulcrais
  vg.beginPath()
  for i = 1, #FLOOR_CRACKS do
    local c = FLOOR_CRACKS[i]
    local mL = c.midL * crackGrow
    local fL = c.len * crackGrow
    vg.moveTo(0, 0)
    vg.lineTo(c.ma * mL, c.ms * mL)
    vg.lineTo(c.ca * fL, c.sa * fL)
  end
  drawSpectralEnergyStroke(palSoul, 1.6, 0.42, 0.56 * pulse)

  -- Onda de impacto expansiva logo após a cravada da foice
  if p >= 0.27 and p <= 0.46 then
    local u = seg(p, 0.27, 0.46)
    local ringR = 22 + u * 255
    vg.setStrokeColor(palSoul.crystalBright, (1 - u) * 0.58)
    vg.setLineWidth(3.8 * (1 - u) + 1.0)
    vg.strokeCircle(0, 0, ringR, 30)
  end

  vg.pop()
end

local function drawShatterAndLanterns(e, p, palStart, palSoul, fc, diedOnThrone)
  if p >= 0.46 then return end
  local angles = e.deathLanternAngles
  local nAng = (angles and #angles > 0) and #angles or #DEFAULT_LANTERN_ANGLES

  -- Colapso rápido do fio espectral entre lanternas (p < 0.12, sóbrio) — omitido na morte entronizada
  if not diedOnThrone and p < 0.12 and nAng >= 2 then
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
    vg.setStrokeColor(palStart.soulBright, netA * 0.42)
    vg.setLineWidth(1.6)
    vg.stroke()
    vg.setStrokeColor(palStart.soulGlow, netA * 0.58)
    vg.setLineWidth(0.75)
    vg.stroke()
  end

  -- Anéis de estouro das lanternas no Ato 1 (omitido quando já absorvidas na Fase 3)
  if not diedOnThrone and p < 0.26 then
    for i = 1, nAng do
      local a = (angles and angles[i]) or DEFAULT_LANTERN_ANGLES[i]
      local trigger = 0.04 + (i - 1) * 0.035
      if p >= trigger and p < trigger + 0.14 then
        local u = seg(p, trigger, trigger + 0.14)
        local lx = cos(a) * LANTERN_ORBIT_DIST
        local ly = LANTERN_ORBIT_Y + sin(a) * LANTERN_ORBIT_DIST * LANTERN_ORBIT_ASPECT
        local ringR = 12 + u * 52
        vg.setStrokeColor(palStart.soulGlow, (1 - u) * 0.72)
        vg.setLineWidth(2.6 * (1 - u) + 0.8)
        vg.strokeCircle(lx, ly, ringR, 18)
        if u < 0.45 then
          drawDiamond(lx, ly, 10 * (1 - u * 1.8), 14 * (1 - u * 1.8), palStart.soulCore, (1 - u * 2.0), nil, 0)
        end
      end
    end
  end

  -- Estilhaços de lanterna (1–12) e lascas de osso (13–20, sem auréola)
  local startIdx = diedOnThrone and 13 or 1
  for i = startIdx, 20 do
    local s = SHARDS[i]
    if p >= s.tStart and p <= s.tStart + s.tDur then
      local u = seg(p, s.tStart, s.tStart + s.tDur)
      local ox, oy = 0, -18 * BODY_SCALE
      if s.kind == "LANTERN" then
        local li = ((s.lanternIdx - 1) % nAng) + 1
        local a = (angles and angles[li]) or DEFAULT_LANTERN_ANGLES[li]
        ox = cos(a) * LANTERN_ORBIT_DIST
        oy = LANTERN_ORBIT_Y + sin(a) * LANTERN_ORBIT_DIST * LANTERN_ORBIT_ASPECT
      end
      local sx = ox + cos(s.ang) * s.dist * u
      local sy = oy + sin(s.ang) * s.dist * 0.55 * u - sin(u * PI) * s.lift * 0.55 + u * u * 48
      local fade = 1.0 - smoothstep(seg(u, 0.58, 1.0))
      local col = (s.kind == "BONE") and palSoul.boneMid or palStart.soulGlow
      local rim = (s.kind == "BONE") and palSoul.boneInk or palStart.steelInk
      vg.push()
      vg.translate(sx, sy)
      vg.rotate(s.spin * u * 3.0 + fc * 0.04)
      POLY_TRI[1], POLY_TRI[2] = 0, -s.sz * 1.2
      POLY_TRI[3], POLY_TRI[4] = s.sz * 0.72, s.sz * 0.65
      POLY_TRI[5], POLY_TRI[6] = -s.sz * 0.72, s.sz * 0.50
      vg.setFillColor(col, fade)
      tracePolyN(POLY_TRI, 6); vg.fill()
      vg.setStrokeColor(rim, fade * 0.85); vg.setLineWidth(0.95); vg.stroke()
      vg.pop()
    end
  end
end

local function drawMaskCracksAndPlume(p, fc, palSoul, headOffsetLocalY)
  if p < 0.28 or p >= 0.66 then return end
  local envIn = smoothstep(seg(p, 0.28, 0.36))
  local envOut = 1.0 - smoothstep(seg(p, 0.56, 0.66))
  local a = envIn * envOut
  if a <= 0.01 then return end

  local headY = (mats.SKULL_LOCAL_Y + (headOffsetLocalY or 0)) * BODY_SCALE

  -- Coluna vertical de alma escapando do crânio (círculo unitário escalado -> feathering suave)
  local plumeH = 95 + smoothstep(seg(p, 0.30, 0.58)) * 110
  local plumeW = 26 + sin(fc * 0.24) * 4
  vg.push()
  vg.translate(0, headY)
  vg.mulAlpha(a)
  vg.push()
  vg.translate(0, -plumeH * 0.34)
  vg.scale(plumeW, plumeH * 0.48)
  vg.mulAlpha(0.36)
  vg.setFillGradient(setRad(SHARED.deathVortex, 0, 0, 0.04, 0, 0, 1.0))
  vg.fillCircle(0, 0, 1.0, 16)
  vg.setFillGradient(nil)
  vg.pop()

  -- 4 rachaduras luminosas sobre o crânio anatômico
  vg.beginPath()
  vg.moveTo(-2, -16); vg.lineTo(-5, -2); vg.lineTo(-9, 9)
  vg.moveTo(2, -15);  vg.lineTo(6, -1);  vg.lineTo(10, 11)
  vg.moveTo(-5, -2);  vg.lineTo(4, 2)
  vg.moveTo(0, -8);   vg.lineTo(1, 6)
  drawSpectralEnergyStroke(palSoul, 1.8, 0.48, 0.88)
  drawDiamond(0, -1, 4.2, 5.8, palSoul.crystalGlint, 0.90, palSoul.crystalMid, 1.1)
  vg.pop()
end

local function drawSoulLayer(tierFilter, p, fc, palSoul)
  if p < 0.50 then return end
  local isT1 = (tierFilter == 1)
  local isT3 = (tierFilter == 3)
  local baseY = GROUND_Y * 0.48
  for i = 1, M.SOUL_COUNT do
    local s = SOULS[i]
    if s.tier == tierFilter and p >= s.spawnP and p <= s.spawnP + s.lifeSpan then
      local u = seg(p, s.spawnP, s.spawnP + s.lifeSpan)
      local alpha = sin(u * PI) * (isT1 and 0.60 or (isT3 and 0.90 or 0.78))
      if alpha > 0.02 then
        local ang = s.baseAng + s.swirlDir * s.swirlSpeed * u
        local rad = lerp(s.startR, s.spiralR, smoothstep(u))
        local wob = sin(u * s.wobbleFreq + s.wobblePhase + fc * 0.08) * 6.5
        local sx = cos(ang) * rad + wob * 0.5
        local sy = baseY - u * (s.riseH * 1.15) + sin(ang) * rad * 0.28
        local tx = sx - cos(ang) * s.tailLen * 0.32 - s.swirlDir * sin(ang) * 4.0
        local ty = sy + s.tailLen * (0.65 + 0.35 * u)

        local dx, dy = sx - tx, sy - ty
        local len = max(0.001, sqrt(dx * dx + dy * dy))
        local nx, ny = -dy / len, dx / len
        local hw = s.sz * 0.52
        POLY_QUAD[1], POLY_QUAD[2] = sx, sy - s.sz * 0.95
        POLY_QUAD[3], POLY_QUAD[4] = sx + nx * hw, sy + ny * hw
        POLY_QUAD[5], POLY_QUAD[6] = tx, ty
        POLY_QUAD[7], POLY_QUAD[8] = sx - nx * hw, sy - ny * hw
        vg.setFillColor(isT3 and palSoul.soulCore or (isT1 and palSoul.soulMid or palSoul.soulGlow), alpha * 0.74)
        tracePolyN(POLY_QUAD, 8); vg.fill()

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
  vg.translate(0, GROUND_Y)
  vg.mulAlpha(a)

  -- Capa carvão rasgada desabada no solo (pentágono estritamente convexo, zero estola/gema)
  POLY_PENT[1],  POLY_PENT[2]  = -68,   2
  POLY_PENT[3],  POLY_PENT[4]  = -30, -22
  POLY_PENT[5],  POLY_PENT[6]  =  24, -20
  POLY_PENT[7],  POLY_PENT[8]  =  66,   1
  POLY_PENT[9],  POLY_PENT[10] =   0,  14
  drawClothPanel(POLY_PENT, 10, gr.cloakBack, -68, -22, 66, 14, pal, 1.8, 3, 5, pal.robeRim)

  -- Dobras esquerda e direita do manto caído
  POLY_QUAD[1], POLY_QUAD[2] = -60,  -1
  POLY_QUAD[3], POLY_QUAD[4] = -32, -18
  POLY_QUAD[5], POLY_QUAD[6] = -10,  -6
  POLY_QUAD[7], POLY_QUAD[8] = -34,   8
  drawClothPanel(POLY_QUAD, 8, pal.robeMid, -60, -18, -10, 8, pal, 1.5, 1, 3, pal.robeRim)

  POLY_QUAD[1], POLY_QUAD[2] =  12, -16
  POLY_QUAD[3], POLY_QUAD[4] =  34, -14
  POLY_QUAD[5], POLY_QUAD[6] =  58,   2
  POLY_QUAD[7], POLY_QUAD[8] =  24,   9
  drawClothPanel(POLY_QUAD, 8, pal.robeDeep, 12, -16, 58, 9, pal, 1.5, nil, nil, nil)

  -- 3 pontas rasgadas frontais na barra do manto caído
  POLY_TRI[1], POLY_TRI[2] = -46, 5; POLY_TRI[3], POLY_TRI[4] = -26, 7; POLY_TRI[5], POLY_TRI[6] = -38, 17
  drawClothPanel(POLY_TRI, 6, pal.robeDeep, -46, 5, -26, 17, pal, 1.25, nil, nil, nil)
  POLY_TRI[1], POLY_TRI[2] = -10, 10; POLY_TRI[3], POLY_TRI[4] = 10, 10; POLY_TRI[5], POLY_TRI[6] = -2, 20
  drawClothPanel(POLY_TRI, 6, pal.robeVoid, -10, 10, 10, 20, pal, 1.25, nil, nil, nil)
  POLY_TRI[1], POLY_TRI[2] = 28, 6; POLY_TRI[3], POLY_TRI[4] = 48, 4; POLY_TRI[5], POLY_TRI[6] = 42, 16
  drawClothPanel(POLY_TRI, 6, pal.robeDeep, 28, 4, 48, 16, pal, 1.25, nil, nil, nil)

  -- 3 costelas soltas repousando sobre os trapos
  for ri = 1, 3 do
    local rb = COLLAPSED_RIBS[ri]
    vg.push()
    vg.translate(rb.cx, rb.cy)
    vg.rotate(rb.rot)
    POLY_QUAD[1], POLY_QUAD[2] = -rb.hw, -rb.hh
    POLY_QUAD[3], POLY_QUAD[4] =  rb.hw, -rb.hh * 0.8
    POLY_QUAD[5], POLY_QUAD[6] =  rb.hw,  rb.hh * 0.8
    POLY_QUAD[7], POLY_QUAD[8] = -rb.hw,  rb.hh
    vg.setFillColor(pal.boneMid)
    tracePolyN(POLY_QUAD, 8); vg.fill()
    POLY_QUAD[1], POLY_QUAD[2] = -rb.hw, 0
    POLY_QUAD[3], POLY_QUAD[4] =  rb.hw, 0
    vg.setFillColor(pal.boneShade)
    tracePolyN(POLY_QUAD, 8); vg.fill()
    vg.setStrokeColor(pal.boneInk); vg.setLineWidth(1.25)
    vg.beginPath()
    vg.moveTo(-rb.hw, -rb.hh); vg.lineTo(rb.hw, -rb.hh * 0.8)
    vg.lineTo(rb.hw, rb.hh * 0.8); vg.lineTo(-rb.hw, rb.hh); vg.closePath()
    vg.stroke()
    vg.pop()
  end

  -- Crânio anatômico repousando sobre o manto rasgado (alinhado ao novo crânio da Fase 4)
  vg.push()
  vg.translate(-12, -12)
  vg.rotate(-0.24)
  vg.scale(1.38, 1.38)

  -- Ramos laterais da mandíbula (gonion)
  POLY_HEX[1],  POLY_HEX[2]  = -5.4, 0.5
  POLY_HEX[3],  POLY_HEX[4]  =  5.4, 0.5
  POLY_HEX[5],  POLY_HEX[6]  =  4.7, 4.6
  POLY_HEX[7],  POLY_HEX[8]  =  2.4, 8.3
  POLY_HEX[9],  POLY_HEX[10] = -2.4, 8.3
  POLY_HEX[11], POLY_HEX[12] = -4.7, 4.6
  vg.setFillColor(pal.boneRecessedDark)
  tracePolyN(POLY_HEX, 12); vg.fill()
  vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.95); vg.stroke()

  -- Calota craniana + bloco zigomático-maxilar
  vg.setFillGradient(setLin(gr.skullShade, 0, -9.8, 0, 6.6))
  vg.fillEllipse(0, -4.5, 6.4, 5.2, 0, 14)
  POLY_HEX[1],  POLY_HEX[2]  = -6.4, -3.6
  POLY_HEX[3],  POLY_HEX[4]  =  6.4, -3.6
  POLY_HEX[5],  POLY_HEX[6]  =  6.8,  0.1
  POLY_HEX[7],  POLY_HEX[8]  =  4.2,  4.8
  POLY_HEX[9],  POLY_HEX[10] = -4.2,  4.8
  POLY_HEX[11], POLY_HEX[12] = -6.8,  0.1
  tracePolyN(POLY_HEX, 12); vg.fill()
  vg.setFillGradient(nil)

  -- Fossas sub-zigomáticas + sombra lateral sutil
  vg.setFillColor(pal.boneRecessedDark, 0.72)
  vg.fillEllipse(-4.9, 2.4, 1.55, 1.25,  0.45, 8)
  vg.fillEllipse( 4.9, 2.4, 1.55, 1.25, -0.45, 8)

  POLY_TRI[1], POLY_TRI[2] = 0.6, -2.5
  POLY_TRI[3], POLY_TRI[4] = 6.6,  0.1
  POLY_TRI[5], POLY_TRI[6] = 4.1,  4.7
  vg.setFillColor(pal.boneShadow, 0.28)
  tracePolyN(POLY_TRI, 6); vg.fill()

  -- Contorno externo esculpido do crânio superior
  vg.setStrokeColor(pal.boneInk); vg.setLineWidth(1.05)
  vg.beginPath()
  vg.arc(0, -4.5, 6.3, PI * 1.06, PI * 1.94, false, 14)
  vg.lineTo( 6.4, -3.6); vg.lineTo( 6.8,  0.1); vg.lineTo( 4.7,  2.5); vg.lineTo( 4.1,  4.8)
  vg.lineTo(-4.1,  4.8); vg.lineTo(-4.7,  2.5); vg.lineTo(-6.8,  0.1); vg.lineTo(-6.4, -3.6)
  vg.closePath(); vg.stroke()

  -- Mandíbula e queixo afilado trapezoidal
  POLY_HEX[1],  POLY_HEX[2]  = -3.8, 4.3
  POLY_HEX[3],  POLY_HEX[4]  =  3.8, 4.3
  POLY_HEX[5],  POLY_HEX[6]  =  3.3, 6.7
  POLY_HEX[7],  POLY_HEX[8]  =  1.9, 8.6
  POLY_HEX[9],  POLY_HEX[10] = -1.9, 8.6
  POLY_HEX[11], POLY_HEX[12] = -3.3, 6.7
  vg.setFillColor(pal.skullMid)
  tracePolyN(POLY_HEX, 12); vg.fill()

  POLY_QUAD[1], POLY_QUAD[2] = -1.6, 6.3
  POLY_QUAD[3], POLY_QUAD[4] =  1.6, 6.3
  POLY_QUAD[5], POLY_QUAD[6] =  1.3, 8.2
  POLY_QUAD[7], POLY_QUAD[8] = -1.3, 8.2
  vg.setFillColor(pal.skullLit)
  tracePolyN(POLY_QUAD, 8); vg.fill()

  vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.95)
  tracePolyN(POLY_HEX, 12); vg.stroke()

  -- Arcada de 8 dentes delicados com curva de oclusão ascendente
  vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.60)
  vg.beginPath()
  vg.moveTo(-3.55, 4.30); vg.lineTo(-1.95, 4.82); vg.lineTo(0.0, 5.02); vg.lineTo(1.95, 4.82); vg.lineTo(3.55, 4.30)
  vg.stroke()

  vg.setStrokeColor(pal.boneInk, 0.80); vg.setLineWidth(0.45)
  vg.beginPath()
  for ti = 1, 9 do
    local tx = DEATH_TOOTH_X[ti]
    local yo = 5.02 - (tx * tx) * 0.058
    vg.moveTo(tx, yo - 1.35); vg.lineTo(tx, yo + 1.15)
  end
  vg.stroke()

  -- Cavidade nasal em pêra + órbitas equilibradas vazias + arcos supraorbitais
  POLY_HEX[1],  POLY_HEX[2]  =  0.00, -1.5
  POLY_HEX[3],  POLY_HEX[4]  =  0.90,  0.2
  POLY_HEX[5],  POLY_HEX[6]  =  1.28,  1.9
  POLY_HEX[7],  POLY_HEX[8]  =  0.00,  2.2
  POLY_HEX[9],  POLY_HEX[10] = -1.28,  1.9
  POLY_HEX[11], POLY_HEX[12] = -0.90,  0.2
  vg.setFillColor(pal.eyeVoid)
  tracePolyN(POLY_HEX, 12); vg.fill()

  vg.fillEllipse(-3.15, -2.25, 2.45, 2.25,  0.10, 12)
  vg.fillEllipse( 3.15, -2.25, 2.45, 2.25, -0.10, 12)

  vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.95)
  vg.beginPath()
  vg.moveTo(-0.8, -4.1); vg.lineTo(-3.2, -4.75); vg.lineTo(-5.7, -3.75)
  vg.moveTo( 0.8, -4.1); vg.lineTo( 3.2, -4.75); vg.lineTo( 5.7, -3.75)
  vg.stroke()

  vg.pop()
  vg.pop()
end

local function drawCinders(p, fc, palSoul)
  if p < 0.56 or p >= 0.94 then return end
  for i = 21, M.SHARD_COUNT do
    local s = SHARDS[i]
    if p >= s.tStart and p <= s.tStart + s.tDur then
      local u = seg(p, s.tStart, s.tStart + s.tDur)
      local sx = cos(s.ang) * (18 + s.dist * 0.45 * u)
      local sy = (GROUND_Y - 24) - u * (s.lift + 68) + sin(fc * 0.14 + i) * 4
      local fade = sin(u * PI)
      drawDiamond(sx, sy, s.sz * 0.50, s.sz * 0.68, (i % 2 == 0) and palSoul.boneMid or palSoul.crystalMid, fade, nil, 0)
    end
  end
end

local function drawEmbeddedScythe(embedX, p, fc, palStart, palSoul)
  if p < 0.25 then return end
  local plungeU = smoothstep(seg(p, 0.25, 0.30))
  local sy = lerp(GROUND_Y - 260, GROUND_Y, plungeU)
  local sway = (p < 0.36) and (sin((p - 0.30) * 140) * 0.045 * (1 - seg(p, 0.30, 0.36))) or 0
  local quench = (p >= 0.84)
  local fade = 1.0 - smoothstep(seg(p, 0.88, 1.00))
  if fade <= 0.01 then return end

  MOCK_EMBEDDED_SCYTHE.scytheAngle = 0.36 + sway
  local sc = BODY_SCALE * 0.88
  local gripRot = scythe.BASE_REST_ROT + MOCK_EMBEDDED_SCYTHE.scytheAngle
  local tipX = mats.SCYTHE_PIVOT_X - 48.0 * sin(gripRot)
  local tipY = mats.SCYTHE_PIVOT_Y + 48.0 * cos(gripRot)

  vg.push()
  vg.mulAlpha(fade)
  vg.translate(embedX - tipX * sc, sy - tipY * sc)
  vg.scale(sc, sc)
  scythe.drawOrnateScythe(MOCK_EMBEDDED_SCYTHE, 0, quench, not quench and (palStart.key == "p2" or palStart.key == "p3"), 0, fc, (not quench) and (palStart.key == "p3"), false)
  vg.pop()

  -- Aro de impacto / poeira de pedra onde a haste fura o selo
  if plungeU >= 0.85 then
    vg.setFillColor(palSoul.robeInk, fade * 0.90)
    vg.fillEllipse(embedX, GROUND_Y, 13, 5.2, 0, 14)
    vg.setStrokeColor(palSoul.crystalMid, fade * 0.62)
    vg.setLineWidth(1.4)
    vg.strokeEllipse(embedX, GROUND_Y, 14.5, 5.8, 0, 14)
  end

  -- Poeira sepulcral subindo ao dissolver a relíquia no Ato 4
  if p >= 0.86 then
    local du = seg(p, 0.86, 1.00)
    for k = 0, 7 do
      local kp = (du * 1.4 + k * 0.125) % 1
      local dx = embedX + sin(k * 2.3 + fc * 0.09) * (14 + kp * 22)
      local dy = (GROUND_Y - 10) - kp * 145
      drawDiamond(dx, dy, 2.2, 3.2, (k % 2 == 0) and palSoul.boneMid or palSoul.crystalMid, sin(kp * PI) * (1 - du * 0.6), nil, 0)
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
  local diedOnThrone = (e.diedOnThrone == true)
  local facing = diedOnThrone and 1 or (((e.facing or 1) < 0) and -1 or 1)
  local palStart, grStart = selectPalette(false, e.isEnraged == true, e.isPhase3 == true)
  local palSoul, grSoul = mats.PALS.p1, mats.GRADS.p1
  local embedX = EMBED_X

  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  if facing == -1 then vg.scale(-1, 1) end

  -- 1. Névoa sepulcral & selo rachado no chão
  drawGroundMist(p, fc, palSoul, grSoul)
  drawCrackedSeal(embedX, p, palSoul, fc)

  -- 2. Almas distantes (Tier 1 atrás do manto e da foice)
  drawSoulLayer(1, p, fc, palSoul)

  -- 2B. Trono BACK rachando e desmoronando (quando derrotado na Fase 3 entronizada)
  if diedOnThrone then
    vg.push()
    vg.scale(BODY_SCALE, BODY_SCALE)
    throne.drawBack(e, fc, "SHATTER_DEATH", p, 0.0, palStart, grStart, false)
    vg.pop()
  end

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

    local usePal = (p < 0.56) and palStart or palSoul
    local useGr = (p < 0.56) and grStart or grSoul

    MOCK_BODY.walkPhase = 0
    MOCK_BODY.moveSpeedNorm = 0
    MOCK_BODY.clothWavePhase = (fc * 0.025) % 1
    MOCK_BODY.isEnraged = e.isEnraged == true
    MOCK_BODY.isPhase3 = e.isPhase3 == true
    MOCK_BODY.hasDualScythes = false

    local headOffsetLocalY = 0.0
    if diedOnThrone then
      local u1, u2
      MOCK_BODY.collapseProgress = 0.0
      MOCK_BODY.scytheAngle = 0.0
      MOCK_BODY.tilt = 0.0
      MOCK_BODY.headTilt = 0.0
      MOCK_BODY.isUnarmed = true

      if p < 0.25 then
        u1 = smoothstep(p / 0.25)
        MOCK_BODY.jawDrop = u1 * 0.45
        throne.evalSeatedPose(DEATH_POSE_SCRATCH, MOCK_BODY, fc, true, 1.0, 0.0)
        DEATH_POSE_SCRATCH.torsoLean = lerp(-0.04, 0.28, u1)
        DEATH_POSE_SCRATCH.torsoY = DEATH_POSE_SCRATCH.torsoY + u1 * 3.5
        DEATH_POSE_SCRATCH.headTilt = lerp(0.0, 0.24, u1)
        DEATH_POSE_SCRATCH.jawDrop = u1 * 0.45
        DEATH_POSE_SCRATCH.armRX = lerp(30.5, 29.0, u1)
        DEATH_POSE_SCRATCH.armRY = lerp(7.0, 9.5, u1)
        DEATH_POSE_SCRATCH.armLX = lerp(-30.5, -29.0, u1)
        DEATH_POSE_SCRATCH.armLY = lerp(7.0, 9.5, u1)
      else
        u2 = smoothstep(seg(p, 0.25, 0.55))
        local sitB = lerp(1.0, 0.35, u2)
        MOCK_BODY.jawDrop = lerp(0.45, 0.25, u2)
        throne.evalSeatedPose(DEATH_POSE_SCRATCH, MOCK_BODY, fc, true, sitB, 0.0)
        DEATH_POSE_SCRATCH.pelvisY = lerp(14.5, 22.0, u2)
        DEATH_POSE_SCRATCH.torsoY = DEATH_POSE_SCRATCH.torsoY + lerp(3.5, 11.0, u2)
        DEATH_POSE_SCRATCH.torsoLean = lerp(0.28, 0.42, u2)
        DEATH_POSE_SCRATCH.headTilt = lerp(0.24, 0.34, u2)
        DEATH_POSE_SCRATCH.jawDrop = lerp(0.45, 0.25, u2)
        DEATH_POSE_SCRATCH.armLX = lerp(-29.0, -21.0, u2)
        DEATH_POSE_SCRATCH.armLY = lerp(9.5, 28.0, u2)
        DEATH_POSE_SCRATCH.armLRot = lerp(-0.10, -0.55, u2)
        DEATH_POSE_SCRATCH.armRX = lerp(29.0, 21.0, u2)
        DEATH_POSE_SCRATCH.armRY = lerp(9.5, 28.0, u2)
        DEATH_POSE_SCRATCH.armRRot = lerp(0.10, 0.55, u2)
      end

      headOffsetLocalY = (DEATH_POSE_SCRATCH.pelvisY or 0) + (DEATH_POSE_SCRATCH.torsoY or 0) + (DEATH_POSE_SCRATCH.headY or 0)

      vg.push()
      vg.translate(sx, sy)
      vg.scale(BODY_SCALE, BODY_SCALE)
      vg.mulAlpha(bodyFade)
      BODY_PARTS.drawBodyCore(MOCK_BODY, fc, 0, false, MOCK_BODY.isEnraged, MOCK_BODY.isPhase3, 0.0, usePal, useGr, false, nil, DEATH_POSE_SCRATCH)
      if p < 0.25 then
        -- 2 foices flutuantes perdendo o controle telecinético (sem mão falsa)
        scythe.drawFreeScythe(lerp(50.0, 56.0, u1), lerp(-18.0, -4.0, u1), lerp(0.14, 0.55, u1), 0.86, false, false, true, true, false, true)
        local lFade = 1.0 - smoothstep(seg(p, 0.12, 0.25))
        if lFade > 0.01 then
          vg.push()
          vg.mulAlpha(lFade)
          scythe.drawFreeScythe(lerp(-50.0, -56.0, u1), lerp(-18.0, -6.0, u1), lerp(-0.14, -0.48, u1), 0.86, false, false, true, true, false, false)
          vg.pop()
        end
      end
      vg.pop()
    else
      local collapseP, jawDrop, scytheAng
      if p < 0.25 then
        local u1 = smoothstep(p / 0.25)
        collapseP = u1 * 0.42
        jawDrop = u1 * 0.45
        scytheAng = lerp(0.0, 0.22, u1)
      elseif p < 0.55 then
        local u2 = smoothstep(seg(p, 0.25, 0.55))
        collapseP = lerp(0.42, 0.88, u2)
        jawDrop = lerp(0.45, 0.25, u2)
        scytheAng = 0.0
      else
        collapseP = 0.94
        jawDrop = 0.20
        scytheAng = 0.0
      end

      MOCK_BODY.collapseProgress = collapseP
      MOCK_BODY.jawDrop = jawDrop
      MOCK_BODY.scytheAngle = scytheAng
      MOCK_BODY.tilt = sin(fc * 0.19) * 0.05 * (1 - seg(p, 0.35, 0.65))
      MOCK_BODY.headTilt = collapseP * 0.16
      MOCK_BODY.isUnarmed = (p >= 0.25)
      headOffsetLocalY = collapseP * 10.0

      vg.push()
      vg.translate(sx, sy)
      vg.scale(BODY_SCALE, BODY_SCALE)
      vg.mulAlpha(bodyFade)
      BODY_PARTS.drawBodyCore(MOCK_BODY, fc, 0, false, MOCK_BODY.isEnraged, MOCK_BODY.isPhase3, collapseP, usePal, useGr, false, nil)
      if p < 0.25 then
        scythe.drawOrnateScythe(MOCK_BODY, 0, false, MOCK_BODY.isEnraged, collapseP, fc, false, false)
        scythe.drawGripHandOverlay(MOCK_BODY, 0, false, collapseP, false, fc, usePal, false)
      end
      vg.pop()
    end

    drawMaskCracksAndPlume(p, fc, palSoul, headOffsetLocalY)
  end

  -- 3B. Trono FRONT (rachaduras douradas no Ato 1, ossos caindo e sumindo nos Atos 2–4)
  if diedOnThrone then
    vg.push()
    vg.scale(BODY_SCALE, BODY_SCALE)
    throne.drawFront(e, fc, "SHATTER_DEATH", p, 0.0, palStart, grStart, false)
    vg.pop()
  end

  -- 4. Capa rasgada desabada + costelas soltas + crânio (Atos 3–4)
  drawCollapsedCloak(p, palSoul, grSoul)

  -- 5. Estilhaçamento das lanternas e lascas de osso (Atos 1–2) + cinzas (Ato 3)
  drawShatterAndLanterns(e, p, palStart, palSoul, fc, diedOnThrone)
  drawCinders(p, fc, palSoul)

  -- 6. Foice colossal cravada como monumento (Atos 2–4)
  drawEmbeddedScythe(embedX, p, fc, palStart, palSoul)

  -- 7. Almas médias e frontais (Tiers 2 & 3 em espiral ascendente)
  drawSoulLayer(2, p, fc, palSoul)
  drawSoulLayer(3, p, fc, palSoul)

  vg.pop()
end

-- ============================================================================
-- 4. Auto-teste Headless Zero-GC (Fase 5 — Colossal 384×384)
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

    testC = lg.newCanvas(384, 384, { msaa = 0, dpiscale = 1 })
    lg.setCanvas({ testC, stencil = true })

    vg.setShadow = function(...)
      shadowCalls = shadowCalls + 1
      return origSetShadow(...)
    end

    local mock = {
      x = 192, y = 192, radius = 64, facing = 1,
      actionState = "DEATH_COLLAPSE", deathMaxTimer = M.DURATION,
      deathTimer = M.DURATION, deathProgress = 0,
      isEnraged = true, isPhase3 = true,
      deathLanternAngles = { 0.2, 2.3, 4.4 },
    }

    -- Varredura em 16 instantes pelos 4 Atos (em pé e entronizado) + preservação de alpha
    for mode = 0, 1 do
      mock.diedOnThrone = (mode == 1)
      for i = 0, 15 do
        mock.deathProgress = i / 15
        mock.deathTimer = M.DURATION * (1 - mock.deathProgress)
        vg.reset(); vg.setAlpha(0.80)
        M.draw(mock, 20 + i * 12)
        assert(abs(vg.getAlpha() - 0.80) < 1e-4, "vg alpha leaked in death frame " .. i .. " throne=" .. tostring(mock.diedOnThrone))
      end
    end
    assert(shadowCalls == 0, "Expected shadowCalls=0 in supremeReaperDeath, got " .. tostring(shadowCalls))

    -- Zero-GC & Convexidade estrita por 120 frames (alternando morte em pé e no trono)
    local function runStep(f)
      mock.diedOnThrone = (f % 2 == 0)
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
