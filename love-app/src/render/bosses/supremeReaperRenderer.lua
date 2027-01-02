-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Master Gothic-Ink / Neo-Arcane Renderer (Fase 3 — Esqueleto Completo de Corpo Inteiro,
-- Capuz, Crânio Anatômico e Manto Curto Rasgado fiel a thanatos_referencia.jpg).
-- Zero-GC, estritamente convexo (tri = 0), sem vg.setShadow, sem vg.setLineDash,
-- suporte limpo a _isShadowPass e preservação de vg.getAlpha().

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")
local mats = require("src.render.bosses.supremeReaperMaterials")
local scythe = require("src.render.bosses.supremeReaperScythe")
local fx = require("src.render.bosses.supremeReaperEffects")
local throne = require("src.render.bosses.supremeReaperThrone")

local M = {}

local BODY_SCALE = mats.BODY_SCALE
local INTRO_DURATION = mats.INTRO_DURATION
local FOOT_LOCAL_Y = mats.FOOT_LOCAL_Y
local SKULL_LOCAL_Y = mats.SKULL_LOCAL_Y
local LANTERN_ORBIT_Y = mats.LANTERN_ORBIT_Y
local LANTERN_ORBIT_ASPECT = mats.LANTERN_ORBIT_ASPECT
local LANTERN_ORBIT_DIST = mats.LANTERN_ORBIT_DIST
local RIB_DEFS = mats.RIB_DEFS
local LUMBAR_DEFS = mats.LUMBAR_DEFS
local DARK_MIST_PUFFS = mats.DARK_MIST_PUFFS
local ABYSS_FILAMENTS = mats.ABYSS_FILAMENTS
local VEIL_TONGUES = mats.VEIL_TONGUES
local VEIL_EMBERS = mats.VEIL_EMBERS
local THRONE_FILAMENTS = mats.THRONE_FILAMENTS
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
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local seg = mats.seg
local tracePolyN = mats.tracePolyN
local setLin = mats.setLin
local setRad = mats.setRad
local setDynRadRGBA = mats.setDynRadRGBA
local selectPalette = mats.selectPalette
local drawBeveledReliquaryPlate = mats.drawBeveledReliquaryPlate
local drawReliquaryStud = mats.drawReliquaryStud

-- Buffers scratch pré-alocados (zero GC por frame)
local POLY_TRI      = mats.POLY.TRI
local POLY_QUAD     = mats.POLY.QUAD
local POLY_PENT     = mats.POLY.PENT
local POLY_HEX      = mats.POLY.HEX
local POLY_HOOD     = mats.POLY.HOOD
local POLY_RIB      = mats.POLY.RIB
local POLY_CLOAK    = mats.POLY.CLOAK_SEG
local POLY_PELVIS   = mats.POLY.PELVIS_WING
local POLY_LANTERN  = mats.POLY.LANTERN
local POLY_FILAMENT = mats.POLY.FILAMENT_PTS
local POLY_BLOOD    = mats.POLY.BLOOD_TEAR

local CLONE_BOSS = { scytheAngle = 0.25, scytheGlow = 0.0, walkPhase = 0, moveSpeedNorm = 0, jawDrop = 0, _forceSingleScythe = true }
local SIDES = { -1, 1 }

-- Pose scratch reutilizável para marcha biomecânica com IK (100% Zero-GC)
local WALK_POSE_SCRATCH = {
  shadowAlpha = 1.0, shadowOffsetX = 0.0, shadowScaleX = 1.0,
  pelvisX = 0.0, pelvisY = 0.0, pelvisRot = 0.0, pelvisAlpha = 1.0,
  spineAlpha = 1.0, legsAlpha = 1.0,
  useLegIK = true,
  footLX = -9.2, footLY = 60.0, footLRot = 0.0, kneeBendL = -1, footLDepth = 0.0, footLLiftFrac = 0.0,
  footRX =  9.2, footRY = 60.0, footRRot = 0.0, kneeBendR = -1, footRDepth = 0.0, footRLiftFrac = 0.0,
  vertDX = { 0.0, 0.0, 0.0, 0.0 },
  vertDY = { 0.0, 0.0, 0.0, 0.0 },
  vertAlpha = { 1.0, 1.0, 1.0, 1.0 },
  torsoX = 0.0, torsoY = 0.0, torsoLean = 0.0, torsoAlpha = 1.0,
  cloakAlpha = 1.0, cloakLift = 0.0, cloakDragX = 0.0,
  shawlAlpha = 1.0, shawlLift = 0.0,
  armsAlpha = 1.0,
  armLMode = "OPEN", armLX = -24.2, armLY = 12.5, armLRot = 0.0, armLBend = 1, armLDir = -1, armLScale = 1.0, armLInFront = false,
  armRMode = "GRIP", armRX =  28.0, armRY = -14.0, armRRot = 0.0, armRBend = 1, armRDir = 1, armRScale = 1.0, armRInFront = false,
  scytheRGripX = nil, scytheRGripY = nil, scytheRGripRot = nil,
  scytheLGripX = nil, scytheLGripY = nil, scytheLGripRot = nil,
  headDetached = false, headX = 0.0, headY = 0.0, headTilt = 0.0, skullTilt = 0.0,
  jawDrop = 0.0, hoodAlpha = 1.0, skullAlpha = 1.0,
}

-- Pose scratch reutilizável para o Trono de Ossos Dourados na Fase 3 (100% Zero-GC)
local THRONE_POSE_SCRATCH = {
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

local LEG_ORDER_LR = { -1, 1 }
local LEG_ORDER_RL = { 1, -1 }

-- Constantes anatômicas para IK de 2 segmentos e pivô do tronco (Zero-GC)
local LEG_L1 = 21.9
local LEG_L2 = 25.1
local ARM_L1 = 15.0
local ARM_L2 = 16.2
local TORSO_PIVOT_Y = -3.0

local function getTorsoTransform(pose)
  if not pose then return 0, 0, 0, 0, TORSO_PIVOT_Y end
  local px = pose.pelvisX or 0
  local py = pose.pelvisY or 0
  local tx = px + (pose.torsoX or 0)
  local ty = py + (pose.torsoY or 0)
  local lean = pose.torsoLean or 0
  return tx, ty, lean, tx, TORSO_PIVOT_Y + ty
end

local function transformTorsoPoint(lx, ly, pose, bob, collapseProg)
  local uY = (bob or 0) + (collapseProg or 0) * 10.0
  local y0 = ly + uY
  if not pose then return lx, y0 end
  local tx, ty, lean, pivX, pivY = getTorsoTransform(pose)
  pivY = pivY + uY
  local px = lx + tx
  local py = y0 + ty
  if lean == 0 then return px, py end
  local dx, dy = px - pivX, py - pivY
  local c, s = cos(lean), sin(lean)
  return pivX + dx * c - dy * s, pivY + dx * s + dy * c
end

local function pushTorsoTransform(pose, bob, collapseProg)
  if not pose then return false end
  local uY = (bob or 0) + (collapseProg or 0) * 10.0
  local tx, ty, lean, pivX, pivY = getTorsoTransform(pose)
  if tx == 0 and ty == 0 and lean == 0 then return false end
  pivY = pivY + uY
  vg.push()
  vg.translate(pivX, pivY)
  if lean ~= 0 then vg.rotate(lean) end
  vg.translate(tx - pivX, ty - pivY)
  return true
end

local function evalGlidePose(e, fc, isVuln, isEnraged, isP3, effCollapse)
  if not e or isVuln or effCollapse >= 0.99 then return nil end
  local speedNorm = clamp01(e.moveSpeedNorm or 0)
  if speedNorm <= 0.005 then return nil end
  local glideAmp = smoothstep(speedNorm) * (1.0 - effCollapse)
  if glideAmp <= 0.005 then return nil end

  local p = WALK_POSE_SCRATCH
  local f = fc or 0.0
  local fwdNorm = (e.walkFwdNorm ~= nil) and e.walkFwdNorm or 1.0
  local vertNorm = e.walkVertNorm or 0.0
  local horizWeight = clamp01(abs(fwdNorm) + 0.25 * (1.0 - abs(vertNorm)))
  local driftBack = clamp01(abs(fwdNorm) + 0.35 * (1.0 - abs(vertNorm))) * ((fwdNorm < -0.15) and -1.0 or 1.0)
  local hoverY = (-6.5 + sin(f * 0.085) * 2.0) * glideAmp

  p.useLegIK = true
  p.pelvisAlpha = 1.0; p.spineAlpha = 1.0; p.legsAlpha = 1.0
  p.torsoAlpha = 1.0; p.cloakAlpha = 1.0; p.shawlAlpha = 1.0
  p.armsAlpha = 1.0; p.hoodAlpha = 1.0; p.skullAlpha = 1.0
  p.armLInFront = false; p.armRInFront = false
  p.headDetached = false
  p.skullTilt = 0.0
  p.jawDrop = (e.jawDrop ~= nil) and e.jawDrop or 0.0

  -- Pelve e coluna: elevação espectral suave (sem bob de passada)
  p.pelvisX = -1.8 * glideAmp
  p.pelvisY = hoverY
  p.pelvisRot = (-0.035 + sin(f * 0.06) * 0.015) * glideAmp

  for i = 1, 4 do
    local frac = (5 - i) * 0.25
    p.vertDX[i] = sin(f * 0.06 - i * 0.22) * 0.45 * frac * glideAmp
    p.vertDY[i] = sin(f * 0.085 - i * 0.18) * 0.25 * frac * glideAmp
    p.vertAlpha[i] = 1.0
  end

  -- Perna traseira pendente (recuada em profundidade 2.5D)
  p.footLX = lerp(-9.2, -10.2 - driftBack * 3.8, glideAmp)
  p.footLY = lerp(60.0, 52.8, glideAmp) + hoverY * 0.45 + sin(f * 0.075) * 1.4 * glideAmp
  p.footLRot = 0.28 * glideAmp
  p.kneeBendL = 1
  p.footLDepth = -1.5 * glideAmp
  p.footLLiftFrac = 0.78 * glideAmp

  -- Perna dianteira relaxada (mais estendida)
  p.footRX = lerp(9.2, 8.4 - driftBack * 1.8, glideAmp)
  p.footRY = lerp(60.0, 56.2, glideAmp) + hoverY * 0.35 + sin(f * 0.075 + 1.1) * 1.2 * glideAmp
  p.footRRot = 0.18 * glideAmp
  p.kneeBendR = -1
  p.footRDepth = 1.0 * glideAmp
  p.footRLiftFrac = 0.68 * glideAmp

  -- Tronco levemente inclinado para o deslize e crânio estabilizado
  p.torsoLean = (isEnraged and 0.135 or 0.095) * glideAmp * (0.45 + 0.55 * horizWeight)
  p.torsoX = 1.6 * glideAmp
  p.torsoY = 0.0

  p.headX = 0.0
  p.headY = sin(f * 0.085 - 0.4) * 0.45 * glideAmp
  p.headTilt = -p.torsoLean * 0.70 + sin(f * 0.085 - 0.6) * 0.02 * glideAmp

  -- Manto e xale arrastando pela inércia do deslize
  p.cloakDragX = -(5.5 + (isEnraged and 2.2 or 0.0)) * glideAmp
  p.cloakLift = (2.4 + sin(f * 0.11) * 1.2) * glideAmp
  p.shawlLift = (1.6 + sin(f * 0.11 + 0.5) * 0.9) * glideAmp

  -- Braços & Foices flutuando relaxados com inércia suave
  local hasDual = (e.hasDualScythes or isP3) and not e.isUnarmed
  local baseScytheAng = e.scytheAngle or 0.0

  if e.isUnarmed then
    local ltx, lty = transformTorsoPoint(-24.2 - 3.6 * glideAmp, 12.5 + sin(f * 0.08) * 1.6 * glideAmp, p, 0, effCollapse)
    local rtx, rty = transformTorsoPoint( 26.8 - 1.4 * glideAmp, -9.5 + sin(f * 0.08 + 0.7) * 1.4 * glideAmp, p, 0, effCollapse)
    p.armLMode = "OPEN"; p.armLX = ltx; p.armLY = lty; p.armLRot = (p.torsoLean + 0.12) * glideAmp; p.armLDir = -1; p.armLScale = 1.0
    p.armRMode = "OPEN"; p.armRX = rtx; p.armRY = rty; p.armRRot = (p.torsoLean - 0.10) * glideAmp; p.armRDir =  1; p.armRScale = 0.95
    p.scytheRGripX = nil; p.scytheRGripY = nil; p.scytheRGripRot = nil
    p.scytheLGripX = nil; p.scytheLGripY = nil; p.scytheLGripRot = nil
  elseif hasDual then
    local rGx, rGy = transformTorsoPoint(mats.DUAL_SCYTHE_PIVOT_X - 1.2 * glideAmp, mats.DUAL_SCYTHE_PIVOT_Y + sin(f * 0.08) * 0.8 * glideAmp, p, 0, effCollapse)
    local lGx, lGy = transformTorsoPoint(-mats.DUAL_SCYTHE_PIVOT_X - 1.6 * glideAmp, mats.DUAL_SCYTHE_PIVOT_Y + sin(f * 0.08 + 0.9) * 0.8 * glideAmp, p, 0, effCollapse)
    local rRot = 0.16 + baseScytheAng * 0.6 + (0.08 + sin(f * 0.075 - 0.5) * 0.03) * glideAmp
    local lRot = -0.16 - baseScytheAng * 0.6 + (0.06 + sin(f * 0.075 + 0.6) * 0.03) * glideAmp
    p.armRMode = "GRIP"; p.armRX = rGx; p.armRY = rGy; p.armRRot = rRot
    p.armLMode = "GRIP"; p.armLX = lGx; p.armLY = lGy; p.armLRot = lRot
    p.scytheRGripX = rGx; p.scytheRGripY = rGy; p.scytheRGripRot = rRot
    p.scytheLGripX = lGx; p.scytheLGripY = lGy; p.scytheLGripRot = lRot
  else
    local ltx, lty = transformTorsoPoint(-24.2 - 3.6 * glideAmp, 12.5 + sin(f * 0.08) * 1.6 * glideAmp, p, 0, effCollapse)
    p.armLMode = "OPEN"; p.armLX = ltx; p.armLY = lty; p.armLRot = (p.torsoLean + 0.12) * glideAmp; p.armLDir = -1; p.armLScale = 1.0

    local rGx, rGy = transformTorsoPoint(mats.SCYTHE_PIVOT_X - 1.4 * glideAmp, mats.SCYTHE_PIVOT_Y + sin(f * 0.08) * 0.7 * glideAmp, p, 0, effCollapse)
    local rRot = scythe.BASE_REST_ROT + baseScytheAng + 0.09 * glideAmp + sin(f * 0.075 - 0.5) * 0.035 * glideAmp
    p.armRMode = "GRIP"; p.armRX = rGx; p.armRY = rGy; p.armRRot = rRot
    p.scytheRGripX = rGx; p.scytheRGripY = rGy; p.scytheRGripRot = rRot
    p.scytheLGripX = nil; p.scytheLGripY = nil; p.scytheLGripRot = nil
  end

  -- Sombra acoplada à elevação espectral
  p.shadowScaleX = 1.0 - 0.10 * glideAmp
  p.shadowAlpha = 1.0 - 0.18 * glideAmp
  p.shadowOffsetX = -1.6 * glideAmp
  return p
end

local function evalVulnerablePose(e, fc, effCollapse)
  if not e then return nil end
  local c = smoothstep(clamp01(effCollapse or 0.35))
  local f = fc or 0.0
  local tremor = sin(f * 0.32) * 0.018 * c
  local p = WALK_POSE_SCRATCH

  p.useLegIK = true
  p.pelvisAlpha = 1.0; p.spineAlpha = 1.0; p.legsAlpha = 1.0
  p.torsoAlpha = 1.0; p.cloakAlpha = 1.0; p.shawlAlpha = 1.0
  p.armsAlpha = 1.0; p.hoodAlpha = 1.0; p.skullAlpha = 1.0
  p.armLInFront = false; p.armRInFront = false
  p.headDetached = false
  p.skullTilt = 0.0
  p.jawDrop = max(0.14, 0.26 * c)

  p.pelvisX = 0.0
  p.pelvisY = 7.5 * c
  p.pelvisRot = 0.0

  for i = 1, 4 do
    p.vertDX[i] = sin(f * 0.28 + i * 0.6) * 0.25 * c
    p.vertDY[i] = 0.0
    p.vertAlpha[i] = 1.0
  end

  p.footLX = lerp(-9.2, -12.0, c)
  p.footLY = 60.0
  p.footLRot = -0.06 * c
  p.kneeBendL = 1
  p.footLDepth = 0.0
  p.footLLiftFrac = 0.0

  p.footRX = lerp(9.2, 12.0, c)
  p.footRY = 60.0
  p.footRRot = 0.06 * c
  p.kneeBendR = -1
  p.footRDepth = 0.0
  p.footRLiftFrac = 0.0

  p.torsoLean = 0.22 * c
  p.torsoX = 0.0
  p.torsoY = 1.5 * c

  p.headX = 0.0
  p.headY = 0.8 * c
  p.headTilt = 0.24 * c + tremor

  p.cloakDragX = 0.0
  p.cloakLift = 0.0
  p.shawlLift = 0.0

  local ltx, lty = transformTorsoPoint(-22.0, 24.0, p, 0, effCollapse)
  p.armLMode = "OPEN"; p.armLX = ltx; p.armLY = lty; p.armLRot = -0.18 * c; p.armLBend = 1; p.armLDir = -1; p.armLScale = 1.0

  if e.isUnarmed then
    local rtx, rty = transformTorsoPoint(22.0, 22.0, p, 0, effCollapse)
    p.armRMode = "OPEN"; p.armRX = rtx; p.armRY = rty; p.armRRot = 0.18 * c; p.armRBend = 1; p.armRDir = 1; p.armRScale = 0.95
    p.scytheRGripX = nil; p.scytheRGripY = nil; p.scytheRGripRot = nil
  else
    p.armRMode = "GRIP"; p.armRX = 24.0; p.armRY = 4.0; p.armRRot = 0.14
    p.scytheRGripX = 24.0; p.scytheRGripY = 4.0; p.scytheRGripRot = 0.14
  end
  p.scytheLGripX = nil; p.scytheLGripY = nil; p.scytheLGripRot = nil

  p.shadowScaleX = 1.0 + 0.12 * c
  p.shadowAlpha = 1.0
  p.shadowOffsetX = 0.0
  return p
end

-- Helper estritamente convexo Zero-GC: rejeita quads degenerados ou cruzados (tri = 0)
local function fillConvexQuadChecked(x0, y0, x1, y1, x2, y2, x3, y3)
  local c1 = (x1 - x0) * (y2 - y1) - (y1 - y0) * (x2 - x1)
  local c2 = (x2 - x1) * (y3 - y2) - (y2 - y1) * (x3 - x2)
  local c3 = (x3 - x2) * (y0 - y3) - (y3 - y2) * (x0 - x3)
  local c4 = (x0 - x3) * (y1 - y0) - (y0 - y3) * (x1 - x0)
  if (c1 > 0 and c2 > 0 and c3 > 0 and c4 > 0) or (c1 < 0 and c2 < 0 and c3 < 0 and c4 < 0) then
    POLY_QUAD[1], POLY_QUAD[2] = x0, y0
    POLY_QUAD[3], POLY_QUAD[4] = x1, y1
    POLY_QUAD[5], POLY_QUAD[6] = x2, y2
    POLY_QUAD[7], POLY_QUAD[8] = x3, y3
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    return true
  end
  return false
end

-- Língua ascendente de sombra/nanquim (2 quads + 1 triângulo convexos + fio de borda)
local function drawVeilTongue(x0, y0, len, baseW, swayAmp, swayFreq, t, phase, fc, fillCol, rimCol, alpha, rimBias)
  if alpha <= 0.02 or len <= 2.0 or baseW <= 0.3 then return end
  local f = fc or 0.0
  local ph = (phase or 0.0) * TAU
  local env = sin(clamp01(t) * PI)
  if env <= 0.03 then return end
  local effLen = len * (0.72 + 0.34 * t)
  local effA = alpha * env
  local s1 = sin(0.36 * PI * swayFreq + f * 0.055 + ph) * swayAmp * 0.45
  local s2 = sin(0.72 * PI * swayFreq + f * 0.055 + ph) * swayAmp * 0.85
  local s3 = sin(1.00 * PI * swayFreq + f * 0.055 + ph) * swayAmp

  local cx0, cy0 = x0, y0
  local cx1, cy1 = x0 + s1, y0 - effLen * 0.36
  local cx2, cy2 = x0 + s2, y0 - effLen * 0.72
  local cx3, cy3 = x0 + s3, y0 - effLen

  local w0 = baseW * 0.50
  local w1 = baseW * 0.34
  local w2 = baseW * 0.16

  vg.setFillColor(fillCol, effA)
  fillConvexQuadChecked(cx0 - w0, cy0, cx1 - w1, cy1, cx1 + w1, cy1, cx0 + w0, cy0)
  fillConvexQuadChecked(cx1 - w1, cy1, cx2 - w2, cy2, cx2 + w2, cy2, cx1 + w1, cy1)
  POLY_TRI[1], POLY_TRI[2] = cx2 - w2, cy2
  POLY_TRI[3], POLY_TRI[4] = cx3, cy3
  POLY_TRI[5], POLY_TRI[6] = cx2 + w2, cy2
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  if rimCol then
    local rb = (rimBias and rimBias < 0) and -1 or 1
    vg.setStrokeColor(rimCol, effA * 0.68)
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.moveTo(cx0 + rb * w0 * 0.72, cy0)
    vg.lineTo(cx1 + rb * w1 * 0.78, cy1)
    vg.lineTo(cx2 + rb * w2 * 0.82, cy2)
    vg.lineTo(cx3, cy3)
    vg.stroke()
  end
end

-- Micro-puffs discretos de névoa escura e poeira de laje no pouso de cada pé (espaço de mundo, Zero-GC)
local function drawStepPuffs(e, pal, gr)
  local puffs = e and e.stepPuffs
  if not puffs then return end
  local dustLight = pal and pal.boneMid or "#9e9a98"
  local dustCol = pal and pal.boneShadow or "#5a585c"
  local speckCol = pal and pal.robeMid or "#343640"

  vg.push()
  vg.setBlendMode("alpha")
  for i = 1, #puffs do
    local pf = puffs[i]
    if pf.active and pf.life > 0 then
      local u = clamp01(1.0 - pf.life / max(1.0, pf.maxLife or 22.0))
      local fade = (1.0 - u) * sin(min(1.0, u * 3.5) * PI * 0.5)
      if fade > 0.02 then
        local sc = pf.scale or 1.0
        local cx, cy = pf.x, pf.y
        local spread = (8.0 + u * 26.0) * sc
        local rise = u * 9.0 * sc
        local mistRx = (16.0 + u * 24.0) * sc
        local mistRy = (6.0 + u * 6.5) * sc
        local mistA = (pf.dark and 0.56 or 0.46) * fade

        -- 2 nuvens baixas de névoa escura abrindo para os lados
        for sIdx = 1, 2 do
          local s = SIDES[sIdx]
          vg.push()
          vg.translate(cx + s * spread, cy - rise)
          vg.scale(mistRx, mistRy)
          vg.mulAlpha(mistA)
          vg.setFillGradient(setRad(gr.mistGround, 0, 0, 0.04, 0, 0, 1.0))
          vg.fillCircle(0, 0, 1.0, 10)
          vg.setFillGradient(nil)
          vg.pop()

          -- Fio discreto de poeira cinza-osso rente à laje (leitura clara sobre pedra escura)
          vg.setFillColor(dustLight, (pf.dark and 0.24 or 0.30) * fade)
          vg.fillEllipse(cx + s * (spread * 0.92), cy - rise * 0.55 - 1.5 * sc, (10.0 + u * 14.0) * sc, (2.8 + u * 2.8) * sc, 0, 10)
        end

        -- 3 grãos pequenos de poeira da pedra em arco baixo
        local dir = pf.side or 1
        local sp1x = cx - dir * (6.0 + u * 22.0) * sc
        local sp1y = cy - (3.0 + sin(u * PI) * 14.0) * sc
        local sp2x = cx + dir * (9.0 + u * 28.0) * sc
        local sp2y = cy - (2.0 + sin(u * PI) * 9.5) * sc
        local sp3x = cx + dir * (2.0 - u * 14.0) * sc
        local sp3y = cy - (4.0 + sin(u * PI) * 18.0) * sc

        vg.setFillColor(dustLight, 0.65 * fade)
        vg.fillCircle(sp1x, sp1y, 2.35 * sc * (1.0 - u * 0.30), 6)
        vg.setFillColor(dustCol, 0.72 * fade)
        vg.fillCircle(sp2x, sp2y, 2.05 * sc * (1.0 - u * 0.30), 6)
        vg.setFillColor(speckCol, 0.68 * fade)
        POLY_QUAD[1], POLY_QUAD[2] = sp3x, sp3y - 2.6 * sc
        POLY_QUAD[3], POLY_QUAD[4] = sp3x + 2.0 * sc, sp3y
        POLY_QUAD[5], POLY_QUAD[6] = sp3x, sp3y + 2.6 * sc
        POLY_QUAD[7], POLY_QUAD[8] = sp3x - 2.0 * sc, sp3y
        tracePolyN(POLY_QUAD, 8)
        vg.fill()
      end
    end
  end
  vg.pop()
end

-- 3 pontas rasgadas assimétricas por flanco do manto traseiro (recuando na altura da pelve)
local BACK_CLOAK_FLANK_L = {
  { x0 = -20.6, x1 = -17.0, xTip = -19.5, yTip =  8.8, sw = 1.00, tail = false },
  { x0 = -17.4, x1 = -11.8, xTip = -15.8, yTip = 14.8, sw = 0.85, tail = true  },
  { x0 = -12.2, x1 =  -7.8, xTip = -11.4, yTip = 10.2, sw = 0.55, tail = false },
}
local BACK_CLOAK_FLANK_R = {
  { x0 =   7.8, x1 =  12.4, xTip =  11.8, yTip = 10.6, sw = 0.55, tail = false },
  { x0 =  12.0, x1 =  17.8, xTip =  17.6, yTip = 15.2, sw = 0.85, tail = true  },
  { x0 =  17.4, x1 =  20.6, xTip =  20.8, yTip =  8.5, sw = 1.00, tail = false },
}

-- 5 pontas rasgadas grandes à esquerda (-26.2u) e 4 à direita (+24.2u) do xale drapeado
local SHAWL_TATTERS_L = {
  { x0 = -22.8, y0 = -17.4, x1 = -19.4, y1 = -17.0, xt = -26.2, yt = -12.6, sw = 0.95, col = 1 },
  { x0 = -19.8, y0 = -17.2, x1 = -16.2, y1 = -16.8, xt = -23.4, yt =  -9.8, sw = 0.82, col = 2 },
  { x0 = -16.6, y0 = -17.0, x1 = -12.6, y1 = -16.6, xt = -19.2, yt =  -9.8, sw = 0.68, col = 2 },
  { x0 = -13.0, y0 = -16.8, x1 =  -9.8, y1 = -16.8, xt = -13.6, yt = -12.6, sw = 0.48, col = 3 },
  { x0 = -10.2, y0 = -17.0, x1 =  -7.4, y1 = -17.4, xt =  -9.0, yt = -15.2, sw = 0.32, col = 3 },
}
local SHAWL_TATTERS_R = {
  { x0 =  21.8, y0 = -17.6, x1 =  17.8, y1 = -17.0, xt =  24.2, yt = -14.0, sw = 0.85, col = 2 },
  { x0 =  18.2, y0 = -17.2, x1 =  14.0, y1 = -16.8, xt =  19.8, yt = -11.5, sw = 0.70, col = 3 },
  { x0 =  14.4, y0 = -17.0, x1 =  10.8, y1 = -16.8, xt =  14.2, yt = -12.8, sw = 0.50, col = 3 },
  { x0 =  11.2, y0 = -17.0, x1 =   8.0, y1 = -17.4, xt =   9.5, yt = -16.0, sw = 0.35, col = 4 },
}

-- 5 pares de costelas grossas em arcos C/J suaves (5 nós por lado, 4 fatias convexas por costela)
local RIB_CURVE_PTS = {
  { thick = 2.20, pts = { 2.5,-19.2,0.84,  5.2,-18.4,1.00,  8.0,-18.6,1.00,  9.8,-19.6,0.92, 10.6,-20.6,0.74 } },
  { thick = 2.45, pts = { 2.4,-16.4,0.86,  5.8,-15.0,1.00,  9.4,-15.5,1.00, 11.8,-17.0,0.92, 11.4,-18.6,0.74 } },
  { thick = 2.55, pts = { 2.3,-13.2,0.86,  6.2,-11.4,1.00, 10.2,-11.8,1.00, 12.6,-13.4,0.92, 12.0,-15.4,0.74 } },
  { thick = 2.35, pts = { 1.8,-10.0,0.82,  5.4, -7.6,1.00,  9.2, -7.8,1.00, 12.2, -9.8,0.92, 11.4,-11.8,0.74 } },
  { thick = 2.15, pts = { 3.8, -7.6,0.78,  6.4, -5.0,1.00,  9.2, -5.2,0.98, 10.8, -7.2,0.88, 10.2, -8.8,0.70 } },
}

-- 9 sulcos verticais em perspectiva formando 8 dentes superiores/inferiores
local TOOTH_X = { -3.40, -2.70, -1.90, -0.98, 0.00, 0.98, 1.90, 2.70, 3.40 }

-- Stubs no-op para compatibilidade com chamadas legadas em M.BODY_PARTS
local function noopPart() end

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

-- Olhos sombrios & sangue escorrendo (P1/Vuln vazios, P2 micro-ponto sem halo, P3 sangue completo)
local function drawEyeBloodTears(ex, ey, side, fc, pal)
  local x0 = ex - side * 0.45
  local y0 = ey + 2.0
  local len = 8.4 + ((side > 0) and 1.2 or 0.0)
  local x1 = x0 - side * 0.35
  local y1 = y0 + len

  -- Fio principal de sangue escuro (trapézio convexo afinando de ~1.10u -> ~0.44u)
  POLY_BLOOD[1], POLY_BLOOD[2] = x0 - 0.55, y0
  POLY_BLOOD[3], POLY_BLOOD[4] = x0 + 0.55, y0
  POLY_BLOOD[5], POLY_BLOOD[6] = x1 + 0.22, y1
  POLY_BLOOD[7], POLY_BLOOD[8] = x1 - 0.22, y1
  vg.setFillColor(pal.bloodTear, 0.94)
  tracePolyN(POLY_BLOOD, 8)
  vg.fill()

  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.bloodTearDark, 0.92)
  vg.setLineWidth(0.45)
  vg.beginPath()
  vg.moveTo(x0 + 0.40, y0)
  vg.lineTo(x1 + 0.14, y1)
  vg.stroke()
  vg.pop()

  -- Fio secundário mais curto na borda externa
  local sx0 = ex + side * 1.6
  local sy0 = ey + 2.0
  POLY_TRI[1], POLY_TRI[2] = sx0 - 0.36, sy0
  POLY_TRI[3], POLY_TRI[4] = sx0 + 0.36, sy0
  POLY_TRI[5], POLY_TRI[6] = sx0 + side * 0.25, sy0 + 4.0
  vg.setFillColor(pal.bloodTear, 0.88)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  -- Micro-gota descendo lentamente ao longo do fio principal
  local dp = (fc * 0.011 + ((side > 0) and 0.42 or 0.0)) % 1
  local dropA = sin(dp * PI) * 0.92
  if dropA > 0.04 then
    local dropX = lerp(x0, x1, dp)
    local dropY = ey + 2.3 + dp * 8.0
    vg.setFillColor(pal.bloodTear, dropA)
    vg.fillEllipse(dropX, dropY, 0.72, 1.05, 0, 8)
  end
end

local function drawSkullEyesAndBlood(ex, ey, side, fc, isVuln, isEnraged, isP3, pal, gr)
  -- P1 / Vulnerável: órbitas totalmente negras e vazias
  if isVuln or (not isEnraged and not isP3) then return end

  -- P2: ponto arterial com profundidade interna legível (ZERO halo radial externo)
  if isEnraged and not isP3 then
    local px = ex + side * 0.12
    local py = ey - 0.10
    vg.setFillColor(pal.eyeBloodMid, 0.85)
    vg.fillCircle(px, py, 1.45, 10)
    vg.setFillColor(pal.eyePinpointCore, 0.96)
    vg.fillCircle(px, py, 0.92, 10)
    vg.setFillColor(pal.chestEmberCore, 0.95)
    vg.fillCircle(px, py, 0.42, 8)
    vg.setStrokeColor(pal.eyeBloodBright, 0.30)
    vg.setLineWidth(0.45)
    vg.beginPath()
    vg.arc(ex, ey, 2.05, PI * 0.18, PI * 0.82, false, 8)
    vg.stroke()
    return
  end

  -- P3: órbita inteiramente vermelho-escuro coagulado + fios de sangue escuro escorrendo
  vg.push()
  vg.translate(ex, ey)
  vg.rotate(side * -0.10)
  vg.scale(2.32, 2.10)
  vg.setFillGradient(setRad(gr.eyeBlood, 0, 0, 0.05, 0, 0, 1.0))
  vg.fillCircle(0, 0, 1.0, 12)
  vg.setFillGradient(nil)
  vg.pop()

  vg.setStrokeColor(pal.eyeVoid)
  vg.setLineWidth(0.65)
  vg.strokeEllipse(ex, ey, 2.45, 2.25, side * -0.10, 14)

  drawEyeBloodTears(ex, ey, side, fc, pal)
end

-- ============================================================================
-- 0B. Véu Vivo de Tinta & Cinzas (P2/P3) & Filamentos Ancorados (P3)
-- ============================================================================
local function drawDarkMistLayer(_e, bob, fc, isEnraged, isP3, isVuln, layer, pal, gr)
  if isVuln or (not isEnraged and not isP3) then return end

  vg.push()
  vg.setBlendMode("alpha")
  local sc = isP3 and 1.18 or 1.00
  local alphaMul = isP3 and 0.95 or 0.82
  local bobOff = (bob or 0) * 0.35

  -- Subcamada 1: Névoa rasteira e penumbra sutil de apoio (zero bolota oval)
  for i = 1, #DARK_MIST_PUFFS do
    local puff = DARK_MIST_PUFFS[i]
    if puff.layer == layer and (isP3 or puff.p2Active) then
      local t = (fc * puff.speed + puff.phase) % 1
      local env = sin(t * PI)
      if env > 0.02 then
        local ox = puff.bx + sin(fc * 0.02 + puff.phase * TAU) * puff.driftX
        local oy = puff.by - t * puff.riseY + bobOff
        local rx = puff.rx * sc * (0.90 + 0.18 * t)
        local ry = puff.ry * sc * (0.90 + 0.14 * t)
        local alpha = puff.alphaMax * env * alphaMul
        if alpha >= 0.02 then
          local gDesc = (puff.zone == "GROUND") and gr.mistGround or gr.mistPlume
          vg.push()
          vg.translate(ox, oy)
          vg.scale(rx, ry)
          vg.mulAlpha(alpha)
          vg.setFillGradient(setRad(gDesc, 0, 0, 0.04, 0, 0, 1.0))
          vg.fillCircle(0, 0, 1.0, 12)
          vg.setFillGradient(nil)
          vg.pop()
        end
      end
    end
  end

  -- Subcamada 2: Línguas ascendentes de tinta/sombra do Véu Vivo
  local veilFill = pal and pal.veilCore or "#07080d"
  local veilRim = pal and pal.veilRim or "#9c1628"
  local tongueMul = isP3 and 1.24 or 1.16
  local tongueBaseA = (layer == "BACK") and (isP3 and 0.78 or 0.74) or (isP3 and 0.48 or 0.42)
  vg.setLineCap("round")
  for i = 1, #VEIL_TONGUES do
    local vt = VEIL_TONGUES[i]
    if vt.layer == layer and (isP3 or vt.p2Active) then
      local t = (fc * vt.speed * 0.32 + vt.phase) % 1.0
      drawVeilTongue(
        vt.x0, vt.y0 + bobOff,
        vt.len * tongueMul, vt.baseW * (isP3 and 1.08 or 1.0),
        vt.swayAmp, vt.swayFreq, t, vt.phase, fc,
        veilFill, veilRim, tongueBaseA, vt.rimBias
      )
    end
  end

  -- Subcamada 3: Micro-cinzas carvão e brasas arteriais/douradas subindo
  local hotCol = isP3 and (pal and pal.throneGoldHi or "#e3c278") or (pal and pal.bladeAwakeEdge or "#ff4f66")
  local ashCol = pal and pal.veilMid or "#14151e"
  for i = 1, #VEIL_EMBERS do
    local em = VEIL_EMBERS[i]
    if em.layer == layer and (isP3 or em.p2Active) then
      local t = (fc * em.speed + em.phase) % 1.0
      local env = sin(t * PI)
      if env > 0.04 then
        local ex = em.bx + sin(fc * 0.032 + em.phase * TAU) * em.driftX
        local ey = em.by - t * em.riseY + bobOff
        local sz = em.sz * (0.75 + 0.35 * (1.0 - t))
        local useCol = em.isHot and hotCol or ashCol
        local ea = env * (em.isHot and (isP3 and 0.78 or 0.70) or 0.60)
        POLY_QUAD[1], POLY_QUAD[2] = ex, ey - sz * 1.45
        POLY_QUAD[3], POLY_QUAD[4] = ex + sz * 0.75, ey
        POLY_QUAD[5], POLY_QUAD[6] = ex, ey + sz * 1.45
        POLY_QUAD[7], POLY_QUAD[8] = ex - sz * 0.75, ey
        vg.setFillColor(useCol, ea)
        tracePolyN(POLY_QUAD, 8)
        vg.fill()
      end
    end
  end

  vg.pop()
end

local function drawPhase3AbyssalFilaments(e, bob, fc, isP3, isVuln, layer, pal)
  if not isP3 or isVuln then return end

  vg.push()
  vg.setBlendMode("alpha")
  vg.setLineCap("round")
  vg.setLineJoin("round")
  local bobOff = (bob or 0) * 0.30
  local pts = POLY_FILAMENT
  local onThrone = e and (e.isThronePhase == true or e.throneState == "SEATED")

  if onThrone then
    for i = 1, #THRONE_FILAMENTS do
      local f = THRONE_FILAMENTS[i]
      if f.layer == layer then
        local cyc = (fc * f.lifeSpeed + f.phase) % 1.0
        local env = 0.25 + 0.75 * (0.5 - 0.5 * cos(cyc * TAU))
        local ddx, ddy = f.x1 - f.x0, f.y1 - f.y0
        local len = max(1.0, sqrt(ddx * ddx + ddy * ddy))
        local nx, ny = -ddy / len, ddx / len
        local t = fc * f.speed + f.phase * TAU
        for k = 0, 8 do
          local u = k / 8
          local taper = sin(u * PI)
          local wave = sin(u * PI * f.freq + t) * f.curveAmp * taper
          pts[k * 2 + 1] = f.x0 + ddx * u + nx * wave
          pts[k * 2 + 2] = f.y0 + ddy * u + ny * wave + bobOff
        end
        vg.beginPath()
        vg.moveTo(pts[1], pts[2])
        for k = 3, 17, 2 do
          vg.lineTo(pts[k], pts[k + 1])
        end
        vg.setStrokeColor(f.isGold and pal.throneGoldMid or pal.filamentBlood, env * 0.44)
        vg.setLineWidth(f.width * 2.0)
        vg.stroke()
        vg.setStrokeColor(f.isGold and pal.throneGoldSpec or pal.bladeAwakeEdge, env * 0.72)
        vg.setLineWidth(f.width * 0.68)
        vg.stroke()
      end
    end
  else
    for i = 1, #ABYSS_FILAMENTS do
      local f = ABYSS_FILAMENTS[i]
      if f.layer == layer then
        local cyc = (fc * f.lifeSpeed + f.phase) % 1
        local env = 0.5 - 0.5 * cos(cyc * TAU)
        if env >= 0.06 then
          local dx, dy = cos(f.baseAng), sin(f.baseAng)
          local nx, ny = -dy, dx
          local t = fc * f.speed + f.phase * TAU
          for k = 0, 8 do
            local u = k / 8
            local taper = sin(u * PI)
            local wave = sin(u * PI * f.freq + t) * f.curveAmp * taper
            local micro = sin(u * 9.5 + t * 1.4) * 0.45 * taper
            pts[k * 2 + 1] = f.x0 + dx * (f.len * u) + nx * (wave + micro)
            pts[k * 2 + 2] = f.y0 + dy * (f.len * u) + ny * (wave + micro) + bobOff
          end

          vg.beginPath()
          vg.moveTo(pts[1], pts[2])
          for k = 3, 17, 2 do
            vg.lineTo(pts[k], pts[k + 1])
          end

          vg.setStrokeColor(f.isBloodTint and pal.filamentBlood or pal.filamentAura, env * 0.72)
          vg.setLineWidth(f.width * 2.8)
          vg.stroke()

          vg.setStrokeColor(f.isBloodTint and pal.filamentMid or pal.filamentCore, env * 0.85)
          vg.setLineWidth(f.width * 0.65)
          vg.stroke()
        end
      end
    end
  end

  vg.pop()
end

-- ============================================================================
-- 1. Sombra Projetada de Contato (ancorada no plano exato dos pés em +76u)
-- ============================================================================
local function drawReaperShadow(_e, _bob, _isVuln, collapseProg, pal, pose)
  local sAlpha = (pose and pose.shadowAlpha ~= nil) and pose.shadowAlpha or 1.0
  if sAlpha <= 0.01 then return end
  local sOffX = (pose and pose.shadowOffsetX) or 0
  local sScaleX = (pose and pose.shadowScaleX) or 1.0
  local cp = collapseProg or 0
  local shadowY = FOOT_LOCAL_Y + 2
  local rx = (28 + cp * 5) * sScaleX
  local ry = (28 + cp * 5) * (0.26 + cp * 0.04)

  local pushedA = false
  if sAlpha < 0.999 then
    vg.push()
    vg.mulAlpha(sAlpha)
    pushedA = true
  end

  vg.push()
  vg.translate(sOffX, shadowY)
  vg.scale(rx, ry)
  vg.setFillGradient(setRad(SHARED.shadowPenumbra, 0, 0, 0.04, 0, 0, 1.0))
  vg.fillCircle(0, 0, 1.0, 20)
  vg.setFillGradient(nil)
  vg.pop()

  vg.push()
  vg.translate(sOffX, shadowY)
  vg.scale(rx * 0.64, ry * 0.70)
  vg.setFillGradient(setRad(SHARED.shadowContact, 0, 0, 0.04, 0, 0, 1.0))
  vg.fillCircle(0, 0, 1.0, 18)
  vg.setFillGradient(nil)
  vg.pop()

  -- Sombra individual suave sob cada pé esquelético (alinhada ao leque de 5 dedos e à altura do passo)
  local col = pal and pal.ink or "#0a0b0f"
  local useIK = (pose and pose.useLegIK == true)
  local fLX = (useIK and pose.footLX) and (pose.footLX - 3.8) or (-13.0 + sOffX)
  local fRX = (useIK and pose.footRX) and (pose.footRX + 3.8) or ( 13.0 + sOffX)
  local fLY = 73.5 + ((useIK and pose.footLDepth) or 0)
  local fRY = 73.5 + ((useIK and pose.footRDepth) or 0)
  local liftLF = (useIK and pose.footLLiftFrac) or 0
  local liftRF = (useIK and pose.footRLiftFrac) or 0
  vg.setFillColor(col, 0.30 * (1.0 - liftLF * 0.55))
  vg.fillEllipse(fLX, fLY, 10.5 * (1.0 - liftLF * 0.32), 2.8 * (1.0 - liftLF * 0.32), 0, 12)
  vg.setFillColor(col, 0.30 * (1.0 - liftRF * 0.55))
  vg.fillEllipse(fRX, fRY, 10.5 * (1.0 - liftRF * 0.32), 2.8 * (1.0 - liftRF * 0.32), 0, 12)

  if pushedA then vg.pop() end
end

-- ============================================================================
-- 2. Trilhas de Movimento Gothic-Ink (Zero-GC — fitas rasgadas, zero elipse!)
-- ============================================================================
local GHOST_RIBBON_OFFS = {
  { y = -30.0 * BODY_SCALE, hw = 14.0 * BODY_SCALE, aMul = 0.68 }, -- capuz/ombros
  { y =  -4.0 * BODY_SCALE, hw = 19.0 * BODY_SCALE, aMul = 0.90 }, -- torso/manto
  { y =  24.0 * BODY_SCALE, hw = 12.0 * BODY_SCALE, aMul = 0.62 }, -- barra rasgada
}

local function drawGhostTrail(e, isEnraged, isP3, pal)
  local list = e.ghostTrail
  if not list or #list < 2 then return end
  local darkMode = isEnraged or isP3
  local coreCol = (pal and pal.veilCore) or (darkMode and "#07080d" or "#0e2026")
  local rimCol = darkMode and ((pal and pal.veilRim) or "#9c1628") or ((pal and pal.crystalMid) or "#1f9fa8")
  local ex, ey = e.x or 0, e.y or 0
  local n = #list

  vg.push()
  vg.setBlendMode("alpha")
  vg.setLineCap("round")
  for i = 1, n - 1 do
    local p0 = list[i]
    local p1 = list[i + 1]
    local a = min(p0.alpha or 0, p1.alpha or 0)
    if a > 0.01 then
      local x0, y0 = p0.x - ex, p0.y - ey
      local x1, y1 = p1.x - ex, p1.y - ey
      local dx, dy = x1 - x0, y1 - y0
      local d2 = dx * dx + dy * dy
      if d2 >= 36.0 then
        local u0 = i / n
        local u1 = (i + 1) / n
        local invD = 1.0 / sqrt(d2)
        local nx, ny = -dy * invD, dx * invD
        for ri = 1, 3 do
          local rb = GHOST_RIBBON_OFFS[ri]
          local hw0 = rb.hw * u0 * 0.65
          local hw1 = rb.hw * u1 * 0.65
          local ra = a * rb.aMul * (darkMode and 0.88 or 0.64)
          vg.setFillColor(coreCol, ra)
          fillConvexQuadChecked(
            x0 + nx * hw0, y0 + rb.y + ny * hw0,
            x1 + nx * hw1, y1 + rb.y + ny * hw1,
            x1 - nx * hw1, y1 + rb.y - ny * hw1,
            x0 - nx * hw0, y0 + rb.y - ny * hw0
          )
          if ri == 2 then
            vg.setStrokeColor(rimCol, ra * 0.65)
            vg.setLineWidth(1.3)
            vg.beginPath()
            vg.moveTo(x0, y0 + rb.y)
            vg.lineTo(x1, y1 + rb.y)
            vg.stroke()
          end
        end
      end
    end
  end
  vg.pop()
end

local function drawAfterImages(e, isEnraged, isP3, pal)
  local list = e.afterImages
  if not list or #list == 0 then return end
  local darkMode = isEnraged or isP3
  local coreCol = (pal and pal.veilCore) or (darkMode and "#07080d" or "#0e2026")
  local rimCol = darkMode and ((pal and pal.bladeAwakeEdge) or "#ff4f66") or ((pal and pal.crystalBright) or "#3ad6db")
  local eyeCol = darkMode and ((pal and pal.eyePinpointCore) or "#ff4f66") or ((pal and pal.crystalHigh) or "#93f5f5")

  for i = 1, #list do
    local ai = list[i]
    local a = ((ai.life or 0) / max(1, ai.maxLife or 1)) * (ai.alpha or 0.6)
    if a > 0.01 then
      vg.push()
      vg.translate(ai.x - e.x, ai.y - e.y)
      vg.scale((ai.facing or 1) * BODY_SCALE, BODY_SCALE)
      vg.mulAlpha(a)

      -- Silhueta Gothic-Ink do capuz ogival (2 hexágonos convexos)
      POLY_HOOD[1],  POLY_HOOD[2]  =   0.0, -58.2
      POLY_HOOD[3],  POLY_HOOD[4]  =  -3.8, -55.8
      POLY_HOOD[5],  POLY_HOOD[6]  =  -8.6, -50.2
      POLY_HOOD[7],  POLY_HOOD[8]  = -14.8, -35.0
      POLY_HOOD[9],  POLY_HOOD[10] = -12.4, -29.4
      POLY_HOOD[11], POLY_HOOD[12] =   0.0, -26.6
      vg.setFillColor(coreCol, 0.72)
      tracePolyN(POLY_HOOD, 12); vg.fill()
      POLY_HOOD[3], POLY_HOOD[4] =  3.8, -55.8
      POLY_HOOD[5], POLY_HOOD[6] =  8.6, -50.2
      POLY_HOOD[7], POLY_HOOD[8] = 14.8, -35.0
      POLY_HOOD[9], POLY_HOOD[10] = 12.4, -29.4
      tracePolyN(POLY_HOOD, 12); vg.fill()

      -- Manto traseiro afilado (quad convexo + ponta triangular)
      fillConvexQuadChecked(-19.0, -26.0, 19.0, -26.0, 13.5, 16.0, -13.5, 16.0)
      POLY_TRI[1], POLY_TRI[2] = -13.5, 16.0
      POLY_TRI[3], POLY_TRI[4] =  13.5, 16.0
      POLY_TRI[5], POLY_TRI[6] =  -2.0, 38.0
      tracePolyN(POLY_TRI, 6); vg.fill()

      -- 2 pontos brilhantes nos olhos
      vg.setFillColor(eyeCol, 0.88)
      vg.fillCircle(-3.15, -39.2, 1.05, 8)
      vg.fillCircle( 3.15, -39.2, 1.05, 8)

      -- 2 fitas finas de corte da foice dissipando-se
      vg.setFillColor(rimCol, 0.65)
      fillConvexQuadChecked(14.0, -56.0, 42.0, -34.0, 39.5, -31.0, 12.0, -53.5)
      fillConvexQuadChecked(42.0, -34.0, 56.0,  -4.0, 54.0,  -3.5, 39.5, -31.0)
      vg.pop()
    end
  end
end

local function drawEyeTrails(e, isEnraged, isP3, isVuln, pal)
  -- Em P1 e Vulnerável os olhos são órbitas negras vazias
  if isVuln or (not isEnraged and not isP3) then return end
  local list = e.eyeTrails
  if not list or #list < 2 then return end
  local ex, ey = e.x or 0, e.y or 0
  local auraCol = (pal and pal.eyeBloodBright) or "#9e121a"
  local coreCol = (pal and pal.chestEmberCore) or "#ff6e7e"

  vg.push()
  vg.setLineCap("round")
  for i = 1, #list - 1 do
    local p0 = list[i]
    local p1 = list[i + 1]
    local r0 = (p0.life or 0) / max(1, p0.maxLife or 1)
    local r1 = (p1.life or 0) / max(1, p1.maxLife or 1)
    local alpha = min(r0, r1)
    if alpha > 0.02 then
      local s0 = 3.15 * (p0.facing or 1) * BODY_SCALE
      local s1 = 3.15 * (p1.facing or 1) * BODY_SCALE
      local ax0, ay0 = p0.x - ex, p0.y - ey
      local ax1, ay1 = p1.x - ex, p1.y - ey
      for side = -1, 1, 2 do
        vg.beginPath()
        vg.moveTo(ax0 + side * s0, ay0)
        vg.lineTo(ax1 + side * s1, ay1)
        vg.setStrokeColor(auraCol, alpha * 0.35)
        vg.setLineWidth(2.4)
        vg.stroke()
        vg.setStrokeColor(coreCol, alpha * 0.85)
        vg.setLineWidth(0.9)
        vg.stroke()
      end
    end
  end
  vg.pop()
end

-- ============================================================================
-- 3. Manto Traseiro Rasgado (atrás das costelas, vértebras e coxas)
-- ============================================================================
local function drawCloakBack(e, bob, _fc, collapseProg, pal, gr, isShadowPass, pose, isEnraged, isP3)
  local cAlpha = (pose and pose.cloakAlpha ~= nil) and pose.cloakAlpha or 1.0
  if cAlpha <= 0.01 then return end
  local uY = (bob or 0) + (collapseProg or 0) * 10.0
  local wp = (e and e.clothWavePhase) or 0
  local cloakLift = (pose and pose.cloakLift) or 0
  local dragX = (pose and pose.cloakDragX) or 0
  local awake = (isEnraged or isP3) == true
  local tailExt = isP3 and 5.0 or (isEnraged and 3.6 or 0.0)
  local flankExt = isP3 and 3.2 or (isEnraged and 2.2 or 0.0)
  local swayMul = isP3 and 1.50 or (isEnraged and 1.35 or 1.00)

  local pushedTorso = pushTorsoTransform(pose, bob, collapseProg)
  local pushedA = false
  if cAlpha < 0.999 then
    vg.push()
    vg.mulAlpha(cAlpha)
    pushedA = true
  end

  -- Trapézio superior traseiro (recua na cintura em y = +3.5)
  POLY_QUAD[1], POLY_QUAD[2] = -18.0, -22.0 + uY
  POLY_QUAD[3], POLY_QUAD[4] =  18.0, -22.0 + uY
  POLY_QUAD[5], POLY_QUAD[6] =  20.6 + dragX * 0.22,   3.5 + uY
  POLY_QUAD[7], POLY_QUAD[8] = -20.6 + dragX * 0.22,   3.5 + uY

  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
  else
    vg.setFillGradient(setLin(gr.cloakBack, 0, -22.0 + uY, 0, 29.5 + uY))
    tracePolyN(POLY_QUAD, 8)
    vg.fill()
    vg.setFillGradient(nil)
  end

  -- 3 pontas rasgadas assimétricas em cada flanco (overlap de 0.35u em y = 3.15)
  local hemDrag = dragX * 0.22
  for i = 1, 3 do
    local tL = BACK_CLOAK_FLANK_L[i]
    local swayL = sin(wp * TAU + i * 1.25) * 1.1 * tL.sw * swayMul
    POLY_TRI[1], POLY_TRI[2] = tL.x0 + hemDrag, 3.15 + uY
    POLY_TRI[3], POLY_TRI[4] = tL.x1 + hemDrag, 3.15 + uY
    POLY_TRI[5], POLY_TRI[6] = tL.xTip + swayL + dragX * tL.sw, tL.yTip + flankExt * tL.sw + uY - cloakLift * tL.sw
    if isShadowPass then
      vg.setFillColor(pal.ink)
    else
      vg.setFillColor(tL.tail and pal.robeTail or pal.robeVoid)
    end
    tracePolyN(POLY_TRI, 6)
    vg.fill()

    local tR = BACK_CLOAK_FLANK_R[i]
    local swayR = sin(wp * TAU + (i + 3) * 1.25) * 1.1 * tR.sw * swayMul
    POLY_TRI[1], POLY_TRI[2] = tR.x0 + hemDrag, 3.15 + uY
    POLY_TRI[3], POLY_TRI[4] = tR.x1 + hemDrag, 3.15 + uY
    POLY_TRI[5], POLY_TRI[6] = tR.xTip + swayR + dragX * tR.sw, tR.yTip + flankExt * tR.sw + uY - cloakLift * tR.sw
    if isShadowPass then
      vg.setFillColor(pal.ink)
    else
      vg.setFillColor(tR.tail and pal.robeTail or pal.robeVoid)
    end
    tracePolyN(POLY_TRI, 6)
    vg.fill()
  end

  -- Ponte central atrás da pelve (y = +3.0 .. +16.5)
  local midDrag = dragX * 0.42
  POLY_CLOAK[1], POLY_CLOAK[2] = -8.0 + hemDrag,  3.0 + uY
  POLY_CLOAK[3], POLY_CLOAK[4] =  8.0 + hemDrag,  3.0 + uY
  POLY_CLOAK[5], POLY_CLOAK[6] =  7.4 + midDrag, 16.5 + uY
  POLY_CLOAK[7], POLY_CLOAK[8] = -7.4 + midDrag, 16.5 + uY
  vg.setFillColor(isShadowPass and pal.ink or pal.robeVoid)
  tracePolyN(POLY_CLOAK, 8)
  vg.fill()

  -- 2 caudas rasgadas assimétricas entre as coxas + 2 sub-dentes laterais
  local tailSwayL = sin(wp * TAU + 2.1) * 1.25 * swayMul
  local tailSwayR = sin(wp * TAU + 3.6) * 1.35 * swayMul
  local tailDrag = dragX * 0.7

  POLY_TRI[1], POLY_TRI[2] = -7.4 + midDrag, 16.1 + uY
  POLY_TRI[3], POLY_TRI[4] = -4.8 + midDrag, 16.1 + uY
  POLY_TRI[5], POLY_TRI[6] = -6.2 + tailSwayL * 0.6 + tailDrag * 0.8, 23.2 + tailExt * 0.7 + uY - cloakLift * 0.7
  vg.setFillColor(isShadowPass and pal.ink or pal.robeTail)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  POLY_TRI[1], POLY_TRI[2] = -5.4 + midDrag, 16.1 + uY
  POLY_TRI[3], POLY_TRI[4] =  0.4 + midDrag, 16.1 + uY
  POLY_TRI[5], POLY_TRI[6] = -3.4 + tailSwayL + tailDrag, 28.5 + tailExt + uY - cloakLift
  vg.setFillColor(isShadowPass and pal.ink or pal.robeDeep)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  POLY_TRI[1], POLY_TRI[2] =  0.8 + midDrag, 16.1 + uY
  POLY_TRI[3], POLY_TRI[4] =  6.0 + midDrag, 16.1 + uY
  POLY_TRI[5], POLY_TRI[6] =  4.8 + tailSwayR + tailDrag, 29.5 + tailExt + uY - cloakLift
  vg.setFillColor(isShadowPass and pal.ink or pal.robeDeep)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  POLY_TRI[1], POLY_TRI[2] =  5.2 + midDrag, 16.1 + uY
  POLY_TRI[3], POLY_TRI[4] =  7.4 + midDrag, 16.1 + uY
  POLY_TRI[5], POLY_TRI[6] =  7.6 + tailSwayR * 0.6 + tailDrag * 0.8, 22.8 + tailExt * 0.7 + uY - cloakLift * 0.7
  vg.setFillColor(isShadowPass and pal.ink or pal.robeTail)
  tracePolyN(POLY_TRI, 6)
  vg.fill()

  if not isShadowPass then
    -- 2 faixas verticais sutis de dobra/sombra nos flancos do manto
    vg.setFillColor(pal.robeInk, 0.36)
    POLY_QUAD[1], POLY_QUAD[2] = -13.5, -20.0 + uY
    POLY_QUAD[3], POLY_QUAD[4] = -10.0, -20.0 + uY
    POLY_QUAD[5], POLY_QUAD[6] = -12.4 + hemDrag,   3.0 + uY
    POLY_QUAD[7], POLY_QUAD[8] = -16.2 + hemDrag,   3.0 + uY
    tracePolyN(POLY_QUAD, 8); vg.fill()

    POLY_QUAD[1], POLY_QUAD[2] =  10.0, -20.0 + uY
    POLY_QUAD[3], POLY_QUAD[4] =  13.5, -20.0 + uY
    POLY_QUAD[5], POLY_QUAD[6] =  16.2 + hemDrag,   3.0 + uY
    POLY_QUAD[7], POLY_QUAD[8] =  12.4 + hemDrag,   3.0 + uY
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- 2 traços sutis de dobra nas caudas centrais (friso fino do véu em P2/P3)
    vg.push()
    vg.setLineCap("round")
    vg.setStrokeColor(awake and pal.veilRim or pal.robeMid, awake and 0.42 or 0.65)
    vg.setLineWidth(0.9)
    vg.beginPath()
    vg.moveTo(-2.8 + midDrag, 16.8 + uY); vg.lineTo(-3.3 + tailSwayL * 0.8 + tailDrag * 0.9, 25.8 + tailExt * 0.85 + uY - cloakLift * 0.8)
    vg.moveTo( 3.2 + midDrag, 16.8 + uY); vg.lineTo( 4.3 + tailSwayR * 0.8 + tailDrag * 0.9, 26.6 + tailExt * 0.85 + uY - cloakLift * 0.8)
    vg.stroke()

    -- Contorno externo unificado em pal.robeInk (sem stroke em emendas internas)
    vg.setLineJoin("round")
    vg.setStrokeColor(pal.robeInk)
    vg.setLineWidth(1.55)
    vg.beginPath()
    vg.moveTo(-18.0, -22.0 + uY)
    vg.lineTo(-20.6 + hemDrag,   3.5 + uY)
    for i = 1, 3 do
      local tL = BACK_CLOAK_FLANK_L[i]
      local swayL = sin(wp * TAU + i * 1.25) * 1.1 * tL.sw * swayMul
      vg.lineTo(tL.xTip + swayL + dragX * tL.sw, tL.yTip + flankExt * tL.sw + uY - cloakLift * tL.sw)
      vg.lineTo(tL.x1 + hemDrag, 3.5 + uY)
    end
    vg.lineTo(-7.8 + hemDrag,  3.5 + uY)
    vg.lineTo(-7.4 + midDrag, 16.5 + uY)
    vg.lineTo(-6.2 + tailSwayL * 0.6 + tailDrag * 0.8, 23.2 + tailExt * 0.7 + uY - cloakLift * 0.7)
    vg.lineTo(-5.1 + midDrag, 16.5 + uY)
    vg.lineTo(-3.4 + tailSwayL + tailDrag, 28.5 + tailExt + uY - cloakLift)
    vg.lineTo( 0.6 + midDrag, 16.5 + uY)
    vg.lineTo( 4.8 + tailSwayR + tailDrag, 29.5 + tailExt + uY - cloakLift)
    vg.lineTo( 5.6 + midDrag, 16.5 + uY)
    vg.lineTo( 7.6 + tailSwayR * 0.6 + tailDrag * 0.8, 22.8 + tailExt * 0.7 + uY - cloakLift * 0.7)
    vg.lineTo( 7.4 + midDrag, 16.5 + uY)
    vg.lineTo( 7.8 + hemDrag,  3.5 + uY)
    for i = 1, 3 do
      local tR = BACK_CLOAK_FLANK_R[i]
      local swayR = sin(wp * TAU + (i + 3) * 1.25) * 1.1 * tR.sw * swayMul
      vg.lineTo(tR.xTip + swayR + dragX * tR.sw, tR.yTip + flankExt * tR.sw + uY - cloakLift * tR.sw)
      vg.lineTo(tR.x1 + hemDrag, 3.5 + uY)
    end
    vg.lineTo(20.6 + hemDrag,   3.5 + uY)
    vg.lineTo(18.0, -22.0 + uY)
    vg.stroke()

    if awake then
      vg.setStrokeColor(pal.veilRim, 0.42)
      vg.setLineWidth(0.75)
      vg.beginPath()
      for i = 1, 3 do
        local tL = BACK_CLOAK_FLANK_L[i]
        local swayL = sin(wp * TAU + i * 1.25) * 1.1 * tL.sw * swayMul
        if i == 1 then vg.moveTo(tL.x0 + hemDrag, 3.5 + uY) end
        vg.lineTo(tL.xTip + swayL + dragX * tL.sw, tL.yTip + flankExt * tL.sw + uY - cloakLift * tL.sw)
        vg.lineTo(tL.x1 + hemDrag, 3.5 + uY)
      end
      vg.moveTo(-6.2 + tailSwayL * 0.6 + tailDrag * 0.8, 23.2 + tailExt * 0.7 + uY - cloakLift * 0.7)
      vg.lineTo(-3.4 + tailSwayL + tailDrag, 28.5 + tailExt + uY - cloakLift)
      vg.moveTo( 4.8 + tailSwayR + tailDrag, 29.5 + tailExt + uY - cloakLift)
      vg.lineTo( 7.6 + tailSwayR * 0.6 + tailDrag * 0.8, 22.8 + tailExt * 0.7 + uY - cloakLift * 0.7)
      for i = 1, 3 do
        local tR = BACK_CLOAK_FLANK_R[i]
        local swayR = sin(wp * TAU + (i + 3) * 1.25) * 1.1 * tR.sw * swayMul
        if i == 1 then vg.moveTo(tR.x0 + hemDrag, 3.5 + uY) end
        vg.lineTo(tR.xTip + swayR + dragX * tR.sw, tR.yTip + flankExt * tR.sw + uY - cloakLift * tR.sw)
        vg.lineTo(tR.x1 + hemDrag, 3.5 + uY)
      end
      vg.stroke()
    end
    vg.pop()
  end

  if pushedA then vg.pop() end
  if pushedTorso then vg.pop() end
end

-- ============================================================================
-- 4. Pernas Esqueléticas & Pés de 5 Dedos (ancorados no solo em y = 74.0u)
-- ============================================================================
local function drawSkeletonLegs(e, _bob, _fc, collapseProg, pal, isShadowPass, pose)
  local lAlpha = (pose and pose.legsAlpha ~= nil) and pose.legsAlpha or 1.0
  if lAlpha <= 0.01 then return end

  local pushedA = false
  if lAlpha < 0.999 then
    vg.push()
    vg.mulAlpha(lAlpha)
    pushedA = true
  end

  local walkP = (e and e.walkPhase) or 0
  local walkAmp = clamp01((e and e.moveSpeedNorm) or 0)
  local stride = sin(walkP) * 4.0 * walkAmp
  local liftL = max(0, cos(walkP)) * 4.5 * walkAmp
  local liftR = max(0, -cos(walkP)) * 4.5 * walkAmp
  local cp = collapseProg or 0
  local hipYBase = 12.2 + cp * 6.0
  local useIK = (pose and pose.useLegIK) == true
  local pelX = (pose and pose.pelvisX) or 0
  local pelY = (pose and pose.pelvisY) or 0
  local pelRot = (pose and pose.pelvisRot) or 0
  local pelPivY = 8.0 + cp * 6.0
  local cRot, sRot = 1, 0
  if pelRot ~= 0 then
    cRot, sRot = cos(pelRot), sin(pelRot)
  end

  -- Ordenação de profundidade 2.5D: perna recuada primeiro (1 tom mais escura), dianteira depois
  local legOrder = SIDES
  local depthL = (useIK and pose.footLDepth) or 0
  local depthR = (useIK and pose.footRDepth) or 0
  local dimBack = false
  if useIK and pose.footLDepth ~= nil and pose.footRDepth ~= nil then
    if depthR < depthL - 0.35 then
      legOrder = LEG_ORDER_RL
      dimBack = not isShadowPass
    elseif depthL < depthR - 0.35 then
      legOrder = LEG_ORDER_LR
      dimBack = not isShadowPass
    end
  end

  for sIdx = 1, 2 do
    local side = legOrder[sIdx]
    local isLeft = (side < 0)
    local legPal = (dimBack and sIdx == 1) and mats.selectBackLegPalette(pal) or pal
    local acetX, acetY, hipX, hipY, kneeX, kneeY, ankleX, ankleY, footRot

    if useIK then
      local rAX, rAY = side * 7.2, hipYBase - 0.5 - pelPivY
      local rHX, rHY = side * 9.4, hipYBase - pelPivY
      acetX = pelX + rAX * cRot - rAY * sRot
      acetY = pelPivY + pelY + rAX * sRot + rAY * cRot
      hipX  = pelX + rHX * cRot - rHY * sRot
      hipY  = pelPivY + pelY + rHX * sRot + rHY * cRot
      local targetAX = isLeft and (pose.footLX or -9.2) or (pose.footRX or 9.2)
      local targetAY = isLeft and (pose.footLY or 60.0) or (pose.footRY or 60.0)
      local bend = isLeft and (pose.kneeBendL or 1) or (pose.kneeBendR or -1)
      footRot = isLeft and (pose.footLRot or 0) or (pose.footRRot or 0)
      kneeX, kneeY, ankleX, ankleY = mats.solveTwoBoneIK(hipX + side * 0.4, hipY + 1.2, targetAX, targetAY, LEG_L1, LEG_L2, bend)
    else
      local sDir = isLeft and stride or -stride
      local lift = isLeft and liftL or liftR
      acetX = side * 7.2 + pelX
      acetY = hipYBase - 0.5 + pelY
      hipX = side * 9.4 + pelX
      hipY = hipYBase + pelY
      ankleX = side * 9.2 + sDir * 0.45 + pelX
      ankleY = 60.0 - lift
      kneeX = side * (9.5 + cp * 2.8) + sDir * 0.28 + pelX
      kneeY = 34.4 + cp * 2.2 - lift * 0.55 + pelY * 0.5
      footRot = 0
    end

    -- Cabeça femoral + colo + trocanter maior acoplando-se suavemente ao acetábulo da pelve
    mats.drawAnatomicalBone(acetX, acetY, hipX + side * 0.4, hipY + 1.0, 2.5, 1.8, 2.1, legPal, isShadowPass, side, 0.15)

    -- Fêmur e tíbia esculturais em ampulheta (sem fíbula solta artificial)
    mats.drawAnatomicalBone(hipX + side * 0.4, hipY + 1.2, kneeX, kneeY - 1.2, 3.4, 2.55, 2.65, legPal, isShadowPass, side, 1.15)
    mats.drawAnatomicalBone(kneeX, kneeY + 2.2, ankleX, ankleY - 0.5, 3.0, 2.55, 2.40, legPal, isShadowPass, side, 1.10)

    -- Patela em escudo pentagonal arredondado encaixado entre fêmur e tíbia
    local kx, ky = kneeX, kneeY + 0.2
    POLY_PENT[1],  POLY_PENT[2]  = kx - 1.5, ky - 2.2
    POLY_PENT[3],  POLY_PENT[4]  = kx + 1.5, ky - 2.2
    POLY_PENT[5],  POLY_PENT[6]  = kx + 2.5, ky - 0.2
    POLY_PENT[7],  POLY_PENT[8]  = kx,       ky + 2.5
    POLY_PENT[9],  POLY_PENT[10] = kx - 2.5, ky - 0.2
    if isShadowPass then
      vg.setFillColor(legPal.ink)
      tracePolyN(POLY_PENT, 10)
      vg.fill()
    else
      vg.setFillColor(legPal.boneLit)
      tracePolyN(POLY_PENT, 10)
      vg.fill()

      POLY_TRI[1], POLY_TRI[2] = kx - 2.3, ky - 0.1
      POLY_TRI[3], POLY_TRI[4] = kx + 2.3, ky - 0.1
      POLY_TRI[5], POLY_TRI[6] = kx,       ky + 2.4
      vg.setFillColor(legPal.boneShade, 0.85)
      tracePolyN(POLY_TRI, 6)
      vg.fill()

      POLY_TRI[1], POLY_TRI[2] = kx,              ky - 2.1
      POLY_TRI[3], POLY_TRI[4] = kx + side * 1.4, ky - 2.1
      POLY_TRI[5], POLY_TRI[6] = kx + side * 2.3, ky - 0.1
      vg.setFillColor(legPal.boneMid, 0.65)
      tracePolyN(POLY_TRI, 6)
      vg.fill()

      vg.push()
      vg.setLineJoin("round")
      vg.setStrokeColor(legPal.boneInk)
      vg.setLineWidth(0.95)
      tracePolyN(POLY_PENT, 10)
      vg.stroke()
      vg.pop()
    end

    -- Pé esquelético amplo de 5 dedos (toes em y = 74.0 quando lift == 0)
    mats.drawBoneFoot(ankleX, ankleY, side, legPal, isShadowPass, footRot)
  end

  if pushedA then vg.pop() end
end

-- ============================================================================
-- 5. Coluna Lombar (4 Vértebras Recuadas), Sacro & Pelve Orgânica
-- ============================================================================
local function drawPelvisAndSpine(bob, collapseProg, pal, isShadowPass, pose)
  local uY = (bob or 0) + (collapseProg or 0) * 10.0
  local pY = (collapseProg or 0) * 6.0
  local pelX = (pose and pose.pelvisX) or 0
  local pelY = (pose and pose.pelvisY) or 0
  local pelRot = (pose and pose.pelvisRot) or 0
  local spAlpha = (pose and pose.spineAlpha ~= nil) and pose.spineAlpha or 1.0
  local pelAlpha = (pose and pose.pelvisAlpha ~= nil) and pose.pelvisAlpha or 1.0

  -- 4 vértebras lombares compactas em tom recuado (-6.8u .. +1.4u)
  if spAlpha > 0.01 then
    local vDX = pose and pose.vertDX
    local vDY = pose and pose.vertDY
    local vA = pose and pose.vertAlpha
    for i = 1, #LUMBAR_DEFS do
      local viA = (vA and vA[i] ~= nil) and (vA[i] * spAlpha) or spAlpha
      if viA > 0.01 then
        local lb = LUMBAR_DEFS[i]
        local dx = pelX + ((vDX and vDX[i]) or 0)
        local vy = lb.y + lerp(uY, pY, (i - 1) * 0.25) + pelY + ((vDY and vDY[i]) or 0)
        local hh = lb.h * 0.5
        local pushedV = false
        if viA < 0.999 then
          vg.push()
          vg.mulAlpha(viA)
          pushedV = true
        end

        -- Processos transversos laterais
        POLY_QUAD[1], POLY_QUAD[2] = dx - (lb.hw + lb.procW), vy - hh * 0.52
        POLY_QUAD[3], POLY_QUAD[4] = dx + (lb.hw + lb.procW), vy - hh * 0.52
        POLY_QUAD[5], POLY_QUAD[6] = dx + (lb.hw + lb.procW), vy + hh * 0.52
        POLY_QUAD[7], POLY_QUAD[8] = dx - (lb.hw + lb.procW), vy + hh * 0.52
        if isShadowPass then
          vg.setFillColor(pal.ink)
          tracePolyN(POLY_QUAD, 8); vg.fill()
        else
          vg.setFillColor(pal.boneRecessedDark)
          tracePolyN(POLY_QUAD, 8); vg.fill()
          vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.85); vg.stroke()
        end

        -- Corpo vertebral convexo
        POLY_QUAD[1], POLY_QUAD[2] = dx - lb.hw, vy - hh
        POLY_QUAD[3], POLY_QUAD[4] = dx + lb.hw, vy - hh
        POLY_QUAD[5], POLY_QUAD[6] = dx + lb.hw, vy + hh
        POLY_QUAD[7], POLY_QUAD[8] = dx - lb.hw, vy + hh
        if isShadowPass then
          vg.setFillColor(pal.ink)
          tracePolyN(POLY_QUAD, 8); vg.fill()
        else
          vg.setFillColor(pal.boneRecessed)
          tracePolyN(POLY_QUAD, 8); vg.fill()

          -- Lado direito sombreado
          POLY_CLOAK[1], POLY_CLOAK[2] = dx + 0.2, vy - hh
          POLY_CLOAK[3], POLY_CLOAK[4] = dx + lb.hw, vy - hh
          POLY_CLOAK[5], POLY_CLOAK[6] = dx + lb.hw, vy + hh
          POLY_CLOAK[7], POLY_CLOAK[8] = dx + 0.2, vy + hh
          vg.setFillColor(pal.boneRecessedDark)
          tracePolyN(POLY_CLOAK, 8); vg.fill()

          vg.setStrokeColor(pal.boneInk); vg.setLineWidth(1.00)
          tracePolyN(POLY_QUAD, 8); vg.stroke()

          -- Disco intervertebral escuro
          vg.setStrokeColor(pal.robeInk); vg.setLineWidth(0.95)
          vg.beginPath()
          vg.moveTo(dx - lb.hw * 0.88, vy + hh + 0.35)
          vg.lineTo(dx + lb.hw * 0.88, vy + hh + 0.35)
          vg.stroke()
        end

        if pushedV then vg.pop() end
      end
    end
  end

  if pelAlpha <= 0.01 then return end

  local pushedPel = false
  if pelX ~= 0 or pelY ~= 0 or pelRot ~= 0 or pelAlpha < 0.999 then
    vg.push()
    if pelAlpha < 0.999 then vg.mulAlpha(pelAlpha) end
    if pelX ~= 0 or pelY ~= 0 or pelRot ~= 0 then
      local pivY = 8.0 + pY
      vg.translate(pelX, pivY + pelY)
      if pelRot ~= 0 then vg.rotate(pelRot) end
      vg.translate(0, -pivY)
    end
    pushedPel = true
  end

  -- Sacro central em escudo escuro (+2.6u .. +10.2u)
  POLY_PENT[1],  POLY_PENT[2]  = -4.4,  2.6 + pY
  POLY_PENT[3],  POLY_PENT[4]  =  4.4,  2.6 + pY
  POLY_PENT[5],  POLY_PENT[6]  =  3.4,  6.8 + pY
  POLY_PENT[7],  POLY_PENT[8]  =  0.0, 10.2 + pY
  POLY_PENT[9],  POLY_PENT[10] = -3.4,  6.8 + pY
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_PENT, 10); vg.fill()
  else
    vg.setFillColor(pal.boneRecessedDark)
    tracePolyN(POLY_PENT, 10); vg.fill()
    POLY_TRI[1], POLY_TRI[2] = -3.6, 2.8 + pY
    POLY_TRI[3], POLY_TRI[4] =  3.6, 2.8 + pY
    POLY_TRI[5], POLY_TRI[6] =  0.0, 6.2 + pY
    vg.setFillColor(pal.boneRecessed, 0.65)
    tracePolyN(POLY_TRI, 6); vg.fill()
    vg.setStrokeColor(pal.boneInk); vg.setLineWidth(1.05)
    tracePolyN(POLY_PENT, 10); vg.stroke()
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.moveTo(0, 3.2 + pY); vg.lineTo(0, 9.2 + pY)
    vg.stroke()

    -- Estreito pélvico superior (sombra côncava atrás do arco púbico)
    vg.setFillColor(pal.robeVoid, 0.65)
    vg.fillEllipse(0, 9.8 + pY, 2.5, 1.3, 0, 10)
  end

  -- Asas ilíacas esquerda e direita arredondadas em taça (+2.0u .. +14.4u)
  for sIdx = 1, 2 do
    local s = SIDES[sIdx]
    local isRight = (s > 0)

    -- Asa superior (crista ilíaca)
    POLY_PELVIS[1],  POLY_PELVIS[2]  = s *  3.2, 3.6 + pY
    POLY_PELVIS[3],  POLY_PELVIS[4]  = s *  7.8, 2.0 + pY
    POLY_PELVIS[5],  POLY_PELVIS[6]  = s * 12.2, 4.8 + pY
    POLY_PELVIS[7],  POLY_PELVIS[8]  = s * 11.2, 9.2 + pY
    POLY_PELVIS[9],  POLY_PELVIS[10] = s *  3.6, 9.4 + pY
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_PELVIS, 10); vg.fill()
    else
      vg.setFillColor(isRight and pal.boneMid or pal.boneLit)
      tracePolyN(POLY_PELVIS, 10); vg.fill()
    end

    -- Corpo isquiático/púbico inferior (overlap em y = 9.0)
    POLY_QUAD[1], POLY_QUAD[2] = s *  3.4,  9.0 + pY
    POLY_QUAD[3], POLY_QUAD[4] = s * 10.6,  9.0 + pY
    POLY_QUAD[5], POLY_QUAD[6] = s *  6.2, 14.4 + pY
    POLY_QUAD[7], POLY_QUAD[8] = s *  1.0, 13.8 + pY
    if isShadowPass then
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_QUAD, 8); vg.fill()
    else
      vg.setFillColor(isRight and pal.boneShade or pal.boneMid)
      tracePolyN(POLY_QUAD, 8); vg.fill()

      -- Fossa ilíaca sombreada com leitura clara
      vg.setFillColor(pal.boneShade, 0.72)
      vg.fillEllipse(s * 7.6, 5.8 + pY, 3.3, 2.5, s * -0.22, 10)

      -- Filete de luz na crista ilíaca superior
      vg.push()
      vg.setLineCap("round"); vg.setLineJoin("round")
      vg.setStrokeColor(pal.boneLit)
      vg.setLineWidth(0.85)
      vg.beginPath()
      vg.moveTo(s *  4.0, 3.3 + pY)
      vg.lineTo(s *  7.8, 2.4 + pY)
      vg.lineTo(s * 11.5, 4.9 + pY)
      vg.stroke()

      -- Contorno externo unificado da hemi-pelve (sem costura interna)
      vg.setStrokeColor(pal.boneInk)
      vg.setLineWidth(1.05)
      vg.beginPath()
      vg.moveTo(s *  3.2,  3.6 + pY)
      vg.lineTo(s *  7.8,  2.0 + pY)
      vg.lineTo(s * 12.2,  4.8 + pY)
      vg.lineTo(s * 11.2,  9.2 + pY)
      vg.lineTo(s * 10.6,  9.0 + pY)
      vg.lineTo(s *  6.2, 14.4 + pY)
      vg.lineTo(s *  1.0, 13.8 + pY)
      vg.lineTo(s *  3.4,  9.0 + pY)
      vg.closePath()
      vg.stroke()
      vg.pop()
    end
  end

  -- Sínfise púbica central compacta (+10.6u .. +13.8u)
  POLY_QUAD[1], POLY_QUAD[2] = -1.3, 10.6 + pY
  POLY_QUAD[3], POLY_QUAD[4] =  1.3, 10.6 + pY
  POLY_QUAD[5], POLY_QUAD[6] =  1.1, 13.8 + pY
  POLY_QUAD[7], POLY_QUAD[8] = -1.1, 13.8 + pY
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_QUAD, 8); vg.fill()
  else
    vg.setFillColor(pal.boneMid)
    tracePolyN(POLY_QUAD, 8); vg.fill()
    vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.95); vg.stroke()
    vg.setStrokeColor(pal.boneRecessedDark); vg.setLineWidth(0.70)
    vg.beginPath(); vg.moveTo(0, 10.8 + pY); vg.lineTo(0, 13.6 + pY); vg.stroke()

    -- 2 forames obturadores em gota inclinada (±3.3u, +12.0u) com aro claro destacando o anel isquiático
    for sIdx = 1, 2 do
      local s = SIDES[sIdx]
      local fx = s * 3.3
      local fy = 12.0 + pY
      vg.setStrokeColor(pal.boneLit, 0.55)
      vg.setLineWidth(1.55)
      vg.strokeEllipse(fx, fy, 1.95, 1.60, s * -0.35, 10)
      vg.setFillColor(pal.robeVoid)
      vg.fillEllipse(fx, fy, 1.65, 1.35, s * -0.35, 10)
      vg.setStrokeColor(pal.boneInk)
      vg.setLineWidth(0.85)
      vg.strokeEllipse(fx, fy, 1.65, 1.35, s * -0.35, 10)
    end
  end

  if pushedPel then vg.pop() end
end

-- ============================================================================
-- 6. Caixa Torácica (5 Pares de Costelas Grossas silhouette-first + Esterno)
-- ============================================================================
local function fillRibBand(x0, y0, hh0, x1, y1, hh1, pad, shadeOnly)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.05 then return end
  local nx, ny = -dy / len, dx / len
  if ny > 0 then nx, ny = -nx, -ny end -- garante normal apontando para cima

  -- Leve overlap de 0.22u nas extremidades para emendas invisíveis
  local ox, oy = (dx / len) * 0.22, (dy / len) * 0.22
  local ax0, ay0 = x0 - ox, y0 - oy
  local ax1, ay1 = x1 + ox, y1 + oy
  local h0 = hh0 + pad
  local h1 = hh1 + pad

  if not shadeOnly then
    POLY_RIB[1], POLY_RIB[2] = ax0 + nx * h0, ay0 + ny * h0
    POLY_RIB[3], POLY_RIB[4] = ax1 + nx * h1, ay1 + ny * h1
    POLY_RIB[5], POLY_RIB[6] = ax1 - nx * h1, ay1 - ny * h1
    POLY_RIB[7], POLY_RIB[8] = ax0 - nx * h0, ay0 - ny * h0
    tracePolyN(POLY_RIB, 8)
    vg.fill()
  else
    POLY_RIB[1], POLY_RIB[2] = ax0, ay0
    POLY_RIB[3], POLY_RIB[4] = ax1, ay1
    POLY_RIB[5], POLY_RIB[6] = ax1 - nx * h1, ay1 - ny * h1
    POLY_RIB[7], POLY_RIB[8] = ax0 - nx * h0, ay0 - ny * h0
    tracePolyN(POLY_RIB, 8)
    vg.fill()
  end
end

local function drawRibcage(bob, collapseProg, pal, isShadowPass, pose, isEnraged, isP3, isVuln, fc, gr)
  local tAlpha = (pose and pose.torsoAlpha ~= nil) and pose.torsoAlpha or 1.0
  if tAlpha <= 0.01 then return end
  local uY = (bob or 0) + (collapseProg or 0) * 10.0

  local pushedTorso = pushTorsoTransform(pose, bob, collapseProg)
  local pushedA = false
  if tAlpha < 0.999 then
    vg.push()
    vg.mulAlpha(tAlpha)
    pushedA = true
  end

  -- Cavidade torácica interna escura
  POLY_HEX[1],  POLY_HEX[2]  =  -9.5, -21.5 + uY
  POLY_HEX[3],  POLY_HEX[4]  =   9.5, -21.5 + uY
  POLY_HEX[5],  POLY_HEX[6]  =  12.6, -12.8 + uY
  POLY_HEX[7],  POLY_HEX[8]  =   9.6,  -4.0 + uY
  POLY_HEX[9],  POLY_HEX[10] =  -9.6,  -4.0 + uY
  POLY_HEX[11], POLY_HEX[12] = -12.6, -12.8 + uY
  vg.setFillColor(isShadowPass and pal.ink or pal.robeInside)
  tracePolyN(POLY_HEX, 12)
  vg.fill()

  -- Núcleo sepulcral pulsando atrás das costelas e do esterno (P2/P3)
  if (isEnraged or isP3) and not isVuln and not isShadowPass and gr and gr.chestEmber then
    local pulse = 0.86 + 0.14 * sin((fc or 0) * 0.12)
    vg.push()
    vg.translate(0, -13.4 + uY)
    vg.scale(12.2 * pulse, 10.6 * pulse)
    vg.mulAlpha(isP3 and 1.0 or 0.96)
    vg.setFillGradient(setRad(gr.chestEmber, 0, 0, 0.05, 0, 0, 1.0))
    vg.fillCircle(0, 0, 1.0, 14)
    vg.setFillGradient(nil)
    vg.pop()

    drawDiamondAt(-5.2, -13.6 + uY, 1.65 * pulse, 2.35 * pulse, pal.chestEmberMid, nil, 0)
    drawDiamondAt( 5.2, -13.6 + uY, 1.65 * pulse, 2.35 * pulse, pal.chestEmberMid, nil, 0)
    drawDiamondAt(-5.2, -13.6 + uY, 0.85 * pulse, 1.35 * pulse, pal.chestEmberCore, nil, 0)
    drawDiamondAt( 5.2, -13.6 + uY, 0.85 * pulse, 1.35 * pulse, pal.chestEmberCore, nil, 0)
    drawDiamondAt(0, -13.0 + uY, 3.0 * pulse, 4.6 * pulse, pal.chestEmberCore, nil, 0)
  end

  -- 5 pares de costelas grossas em arcos C/J (4 fatias convexas por lado, silhouette-first)
  local inkPad = 0.72
  for ri = 1, #RIB_CURVE_PTS do
    local rb = RIB_CURVE_PTS[ri]
    local pts = rb.pts
    local th = rb.thick * 0.5

    for sIdx = 1, 2 do
      local s = SIDES[sIdx]
      if isShadowPass then
        vg.setFillColor(pal.ink)
        for k = 1, 10, 3 do
          fillRibBand(s * pts[k], pts[k + 1] + uY, th * pts[k + 2], s * pts[k + 3], pts[k + 4] + uY, th * pts[k + 5], 0, false)
        end
        for k = 1, 13, 3 do
          vg.fillCircle(s * pts[k], pts[k + 1] + uY, th * pts[k + 2], 8)
        end
      else
        -- Passe 1: silhueta externa contínua em pal.boneInk
        vg.setFillColor(pal.boneInk)
        for k = 1, 10, 3 do
          fillRibBand(s * pts[k], pts[k + 1] + uY, th * pts[k + 2], s * pts[k + 3], pts[k + 4] + uY, th * pts[k + 5], inkPad, false)
        end
        for k = 1, 13, 3 do
          vg.fillCircle(s * pts[k], pts[k + 1] + uY, th * pts[k + 2] + inkPad, 8)
        end

        -- Passe 2: preenchimento base (esquerdo mais claro, direito mais médio)
        vg.setFillColor((s > 0) and pal.boneMid or pal.boneLit)
        for k = 1, 10, 3 do
          fillRibBand(s * pts[k], pts[k + 1] + uY, th * pts[k + 2], s * pts[k + 3], pts[k + 4] + uY, th * pts[k + 5], 0, false)
        end
        for k = 1, 13, 3 do
          vg.fillCircle(s * pts[k], pts[k + 1] + uY, th * pts[k + 2], 8)
        end

        -- Passe 3: cel-shading inferior em pal.boneShade
        vg.setFillColor(pal.boneShade)
        for k = 1, 10, 3 do
          fillRibBand(s * pts[k], pts[k + 1] + uY, th * pts[k + 2], s * pts[k + 3], pts[k + 4] + uY, th * pts[k + 5], 0, true)
        end
      end
    end
  end

  -- Esterno robusto (-21.2u .. -7.2u) em 2 polígonos convexos: manúbrio + corpo
  if isShadowPass then
    vg.setFillColor(pal.ink)
    POLY_QUAD[1], POLY_QUAD[2] = -2.7, -21.2 + uY
    POLY_QUAD[3], POLY_QUAD[4] =  2.7, -21.2 + uY
    POLY_QUAD[5], POLY_QUAD[6] =  2.2, -16.8 + uY
    POLY_QUAD[7], POLY_QUAD[8] = -2.2, -16.8 + uY
    tracePolyN(POLY_QUAD, 8); vg.fill()
    POLY_PENT[1],  POLY_PENT[2]  = -2.2, -17.0 + uY
    POLY_PENT[3],  POLY_PENT[4]  =  2.2, -17.0 + uY
    POLY_PENT[5],  POLY_PENT[6]  =  2.0,  -9.2 + uY
    POLY_PENT[7],  POLY_PENT[8]  =  0.0,  -7.2 + uY
    POLY_PENT[9],  POLY_PENT[10] = -2.0,  -9.2 + uY
    tracePolyN(POLY_PENT, 10); vg.fill()
  else
    -- Manúbrio contido sob o V do xale (5.4u)
    POLY_QUAD[1], POLY_QUAD[2] = -2.7, -21.2 + uY
    POLY_QUAD[3], POLY_QUAD[4] =  2.7, -21.2 + uY
    POLY_QUAD[5], POLY_QUAD[6] =  2.2, -16.8 + uY
    POLY_QUAD[7], POLY_QUAD[8] = -2.2, -16.8 + uY
    vg.setFillColor(pal.boneLit); tracePolyN(POLY_QUAD, 8); vg.fill()
    POLY_CLOAK[1], POLY_CLOAK[2] = 0.3, -21.2 + uY
    POLY_CLOAK[3], POLY_CLOAK[4] = 2.7, -21.2 + uY
    POLY_CLOAK[5], POLY_CLOAK[6] = 2.2, -16.8 + uY
    POLY_CLOAK[7], POLY_CLOAK[8] = 0.3, -16.8 + uY
    vg.setFillColor(pal.boneShade); tracePolyN(POLY_CLOAK, 8); vg.fill()

    -- Corpo do esterno sólido (4.2u) com ponta xifoide curta
    POLY_PENT[1],  POLY_PENT[2]  = -2.2, -17.0 + uY
    POLY_PENT[3],  POLY_PENT[4]  =  2.2, -17.0 + uY
    POLY_PENT[5],  POLY_PENT[6]  =  2.0,  -9.2 + uY
    POLY_PENT[7],  POLY_PENT[8]  =  0.0,  -7.2 + uY
    POLY_PENT[9],  POLY_PENT[10] = -2.0,  -9.2 + uY
    vg.setFillColor(pal.boneLit); tracePolyN(POLY_PENT, 10); vg.fill()
    POLY_CLOAK[1], POLY_CLOAK[2] = 0.3, -17.0 + uY
    POLY_CLOAK[3], POLY_CLOAK[4] = 2.2, -17.0 + uY
    POLY_CLOAK[5], POLY_CLOAK[6] = 2.0,  -9.2 + uY
    POLY_CLOAK[7], POLY_CLOAK[8] = 0.3,  -7.5 + uY
    vg.setFillColor(pal.boneShade); tracePolyN(POLY_CLOAK, 8); vg.fill()

    -- Contorno externo unificado + ângulo esternal + segmentação + fio especular
    vg.push()
    vg.setLineJoin("round"); vg.setLineCap("round")
    vg.setStrokeColor(pal.boneInk); vg.setLineWidth(1.05)
    vg.beginPath()
    vg.moveTo(-2.7, -21.2 + uY); vg.lineTo( 2.7, -21.2 + uY)
    vg.lineTo( 2.2, -16.8 + uY); vg.lineTo( 2.0,  -9.2 + uY)
    vg.lineTo( 0.0,  -7.2 + uY); vg.lineTo(-2.0,  -9.2 + uY)
    vg.lineTo(-2.2, -16.8 + uY); vg.closePath()
    vg.stroke()

    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.moveTo(-2.2, -16.9 + uY); vg.lineTo(2.2, -16.9 + uY)
    vg.stroke()

    vg.setStrokeColor(pal.boneShade, 0.70); vg.setLineWidth(0.65)
    vg.beginPath()
    vg.moveTo(-1.8, -13.5 + uY); vg.lineTo(1.8, -13.5 + uY)
    vg.moveTo(-1.7, -10.4 + uY); vg.lineTo(1.7, -10.4 + uY)
    vg.stroke()

    vg.setStrokeColor(pal.boneHi); vg.setLineWidth(0.65)
    vg.beginPath()
    vg.moveTo(-1.3, -20.6 + uY); vg.lineTo(-1.1, -9.8 + uY)
    vg.stroke()
    vg.pop()
  end

  if pushedA then vg.pop() end
  if pushedTorso then vg.pop() end
end

-- ============================================================================
-- 7. Xale Drapeado Volumoso nos Ombros (-29.2u .. +24.2u, cobre os úmeros)
-- ============================================================================
local function drawCloakShoulders(e, bob, _fc, collapseProg, pal, gr, isShadowPass, pose, isEnraged, isP3)
  local sAlpha = (pose and pose.shawlAlpha ~= nil) and pose.shawlAlpha or 1.0
  if sAlpha <= 0.01 then return end
  local uY = (bob or 0) + (collapseProg or 0) * 10.0
  local awake = (isEnraged or isP3) == true
  local swayMul = isP3 and 1.50 or (isEnraged and 1.35 or 1.00)
  local shExt = isP3 and 3.0 or (isEnraged and 2.0 or 0.0)
  local w = sin(((e and e.clothWavePhase) or 0) * TAU) * 1.0 * swayMul
  local shawlLift = (pose and pose.shawlLift) or 0
  local dragX = (pose and pose.cloakDragX) or 0

  local pushedTorso = pushTorsoTransform(pose, bob, collapseProg)
  local pushedA = false
  if sAlpha < 0.999 then
    vg.push()
    vg.mulAlpha(sAlpha)
    pushedA = true
  end

  -- 1. Gola drapeada central em V sob o queixo (abraça naturalmente o topo do manúbrio)
  POLY_PENT[1],  POLY_PENT[2]  = -15.0, -30.5 + uY
  POLY_PENT[3],  POLY_PENT[4]  =  15.0, -30.5 + uY
  POLY_PENT[5],  POLY_PENT[6]  =  19.5, -24.5 + uY
  POLY_PENT[7],  POLY_PENT[8]  =   0.0, -20.0 + uY
  POLY_PENT[9],  POLY_PENT[10] = -19.5, -24.5 + uY
  vg.setFillColor(isShadowPass and pal.ink or pal.robeDeep)
  tracePolyN(POLY_PENT, 10); vg.fill()

  -- 2. Aba esquerda principal (cobre integralmente ombro/úmero esquerdo sem projeção horizontal excessiva)
  POLY_PENT[1],  POLY_PENT[2]  = -15.2, -30.0 + uY
  POLY_PENT[3],  POLY_PENT[4]  =   0.0, -24.2 + uY
  POLY_PENT[5],  POLY_PENT[6]  =  -8.5, -16.8 + uY
  POLY_PENT[7],  POLY_PENT[8]  = -22.8, -17.2 + uY
  POLY_PENT[9],  POLY_PENT[10] = -21.4, -24.8 + uY
  if isShadowPass then
    vg.setFillColor(pal.ink)
    tracePolyN(POLY_PENT, 10); vg.fill()
  else
    vg.setFillGradient(setLin(gr.cloakShawl, -25.0, -29.0 + uY, -4.0, -16.5 + uY))
    tracePolyN(POLY_PENT, 10); vg.fill()
    vg.setFillGradient(nil)
  end

  -- 3. Aba direita principal (cobre integralmente ombro/úmero direito)
  POLY_PENT[1],  POLY_PENT[2]  =   0.0, -24.2 + uY
  POLY_PENT[3],  POLY_PENT[4]  =  15.2, -30.0 + uY
  POLY_PENT[5],  POLY_PENT[6]  =  20.8, -24.5 + uY
  POLY_PENT[7],  POLY_PENT[8]  =  21.8, -17.4 + uY
  POLY_PENT[9],  POLY_PENT[10] =   8.5, -16.8 + uY
  vg.setFillColor(isShadowPass and pal.ink or pal.robeMid)
  tracePolyN(POLY_PENT, 10); vg.fill()

  -- 4. Pontas rasgadas assimétricas (5 à esquerda, 4 à direita, overlap -0.4u)
  for i = 1, #SHAWL_TATTERS_L do
    local tL = SHAWL_TATTERS_L[i]
    POLY_TRI[1], POLY_TRI[2] = tL.x0, tL.y0 - 0.4 + uY
    POLY_TRI[3], POLY_TRI[4] = tL.x1, tL.y1 - 0.4 + uY
    POLY_TRI[5], POLY_TRI[6] = tL.xt + w * tL.sw + dragX * tL.sw * 0.55, tL.yt + shExt * tL.sw + uY - shawlLift * tL.sw
    if isShadowPass then
      vg.setFillColor(pal.ink)
    else
      vg.setFillColor((tL.col == 1) and pal.robeLit or ((tL.col == 2) and pal.robeMid or pal.robeDeep))
    end
    tracePolyN(POLY_TRI, 6); vg.fill()
  end
  for i = 1, #SHAWL_TATTERS_R do
    local tR = SHAWL_TATTERS_R[i]
    POLY_TRI[1], POLY_TRI[2] = tR.x0, tR.y0 - 0.4 + uY
    POLY_TRI[3], POLY_TRI[4] = tR.x1, tR.y1 - 0.4 + uY
    POLY_TRI[5], POLY_TRI[6] = tR.xt + w * tR.sw + dragX * tR.sw * 0.55, tR.yt + shExt * tR.sw + uY - shawlLift * tR.sw
    if isShadowPass then
      vg.setFillColor(pal.ink)
    else
      vg.setFillColor((tR.col == 2) and pal.robeMid or ((tR.col == 3) and pal.robeDeep or pal.robeVoid))
    end
    tracePolyN(POLY_TRI, 6); vg.fill()
  end

  if not isShadowPass then
    -- 5. Faixas de dobra drapeada em V (sombra + luz)
    vg.setFillColor(pal.robeDeep, 0.78)
    POLY_QUAD[1], POLY_QUAD[2] = -16.8, -27.5 + uY
    POLY_QUAD[3], POLY_QUAD[4] =  -1.0, -23.8 + uY
    POLY_QUAD[5], POLY_QUAD[6] =  -1.8, -22.2 + uY
    POLY_QUAD[7], POLY_QUAD[8] = -18.6, -25.4 + uY
    tracePolyN(POLY_QUAD, 8); vg.fill()

    POLY_QUAD[1], POLY_QUAD[2] =   1.0, -23.8 + uY
    POLY_QUAD[3], POLY_QUAD[4] =  16.2, -27.4 + uY
    POLY_QUAD[5], POLY_QUAD[6] =  17.6, -25.4 + uY
    POLY_QUAD[7], POLY_QUAD[8] =   1.8, -22.2 + uY
    tracePolyN(POLY_QUAD, 8); vg.fill()

    vg.setFillColor(pal.robeLit, 0.70)
    POLY_QUAD[1], POLY_QUAD[2] = -18.8, -25.2 + uY
    POLY_QUAD[3], POLY_QUAD[4] =  -4.2, -23.4 + uY
    POLY_QUAD[5], POLY_QUAD[6] =  -5.2, -21.8 + uY
    POLY_QUAD[7], POLY_QUAD[8] = -21.2, -22.8 + uY
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- Realce de borda superior + 6 linhas de vinco + contorno externo unificado
    vg.push()
    vg.setLineJoin("round"); vg.setLineCap("round")
    vg.setStrokeColor(pal.robeRim); vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(-15.0, -29.6 + uY); vg.lineTo(-21.2, -24.6 + uY); vg.lineTo(-22.6, -17.4 + uY)
    vg.moveTo( 15.0, -29.6 + uY); vg.lineTo( 20.4, -24.4 + uY)
    vg.stroke()

    vg.setStrokeColor(pal.robeInk); vg.setLineWidth(1.15)
    vg.beginPath()
    vg.moveTo(-15.5, -27.2 + uY); vg.lineTo( -5.5, -24.4 + uY); vg.lineTo(  1.8, -22.8 + uY)
    vg.moveTo( 15.2, -27.0 + uY); vg.lineTo(  5.2, -24.4 + uY); vg.lineTo( -2.2, -22.5 + uY)
    vg.moveTo(-18.5, -23.2 + uY); vg.lineTo(-23.8 + dragX * 0.35, -16.6 + uY - shawlLift * 0.6)
    vg.moveTo(-13.8, -22.6 + uY); vg.lineTo(-18.0 + dragX * 0.25, -16.2 + uY - shawlLift * 0.5)
    vg.moveTo( 17.2, -23.0 + uY); vg.lineTo( 20.6 + dragX * 0.25, -16.8 + uY - shawlLift * 0.5)
    vg.moveTo( 12.6, -22.4 + uY); vg.lineTo( 15.4 + dragX * 0.18, -16.2 + uY - shawlLift * 0.4)
    vg.stroke()

    vg.setStrokeColor(pal.robeInk); vg.setLineWidth(1.65)
    vg.beginPath()
    vg.moveTo(-15.2, -30.0 + uY)
    vg.lineTo(-21.4, -24.8 + uY)
    vg.lineTo(-22.8, -17.4 + uY)
    for i = 1, #SHAWL_TATTERS_L do
      local tL = SHAWL_TATTERS_L[i]
      vg.lineTo(tL.xt + w * tL.sw + dragX * tL.sw * 0.55, tL.yt + shExt * tL.sw + uY - shawlLift * tL.sw)
      vg.lineTo(tL.x1, tL.y1 + uY)
    end
    vg.lineTo(  0.0, -20.0 + uY)
    for i = #SHAWL_TATTERS_R, 1, -1 do
      local tR = SHAWL_TATTERS_R[i]
      vg.lineTo(tR.x1, tR.y1 + uY)
      vg.lineTo(tR.xt + w * tR.sw + dragX * tR.sw * 0.55, tR.yt + shExt * tR.sw + uY - shawlLift * tR.sw)
    end
    vg.lineTo( 21.8, -17.6 + uY)
    vg.lineTo( 20.8, -24.5 + uY)
    vg.lineTo( 15.2, -30.0 + uY)
    vg.stroke()

    if awake then
      vg.setStrokeColor(pal.veilRim, 0.42)
      vg.setLineWidth(0.75)
      vg.beginPath()
      vg.moveTo(-15.5, -27.2 + uY); vg.lineTo(-5.5, -24.4 + uY); vg.lineTo(0.0, -22.2 + uY); vg.lineTo(5.2, -24.4 + uY); vg.lineTo(15.2, -27.0 + uY)
      vg.stroke()
    end
    vg.pop()
  end

  if pushedA then vg.pop() end
  if pushedTorso then vg.pop() end
end

-- ============================================================================
-- 8. Braços Esqueléticos (Úmero + Rádio/Ulna Separados + Mão Grande / Empunhadura)
-- ============================================================================
local function drawForearmRadiusUlna(elX, elY, wrX, wrY, pal, isShadowPass, shadedSide)
  local dx, dy = wrX - elX, wrY - elY
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.2 then return end
  local nx, ny = (-dy / len) * 1.25, (dx / len) * 1.25
  mats.drawAnatomicalBone(elX - nx * 0.88, elY - ny * 0.88, wrX - nx, wrY - ny, 1.32, 1.20, 1.15, pal, isShadowPass, shadedSide, 0.45)
  mats.drawAnatomicalBone(elX + nx * 0.88, elY + ny * 0.88, wrX + nx, wrY + ny, 1.32, 1.20, 1.15, pal, isShadowPass, shadedSide, 0.45)
end

local function drawRearGripPalm(gx, gy, gripRot, pal, isShadowPass)
  vg.push()
  vg.translate(gx, gy)
  vg.rotate(gripRot)
  if isShadowPass then
    vg.setFillColor(pal.ink)
    vg.fillEllipse(0, 0, 4.4, 3.8, 0, 10)
  else
    vg.setFillColor(pal.boneShade)
    vg.fillEllipse(0, 0, 4.4, 3.8, 0, 10)
    vg.setStrokeColor(pal.boneInk)
    vg.setLineWidth(0.95)
    vg.strokeEllipse(0, 0, 4.4, 3.8, 0, 10)
  end
  vg.pop()
end

local function drawSkeletonArms(e, bob, fc, _isVuln, isP3, collapseProg, pal, isShadowPass, pose, sideFilter)
  local cp = collapseProg or 0
  local uY = (bob or 0) + cp * 10.0
  local hasDual = (e and (e.hasDualScythes or isP3)) and not (e and e.isUnarmed)
  local isUnarmed = (e and e.isUnarmed) == true

  -- Fast path 100% intacto quando pose == nil e sem sideFilter
  if not pose and sideFilter == nil then
    -- Braço esquerdo (-X): aberto em garra na P1/P2 ou IK simples para 2ª foice na P3
    if hasDual then
      local lGrX, lGrY, lAng = scythe.getGripPosition(e, bob, true, cp, true, fc)
      local lElX = -20.5 + (lGrX + 28.0) * 0.45
      local lElY =  -3.5 + uY + (lGrY + 14.0 - uY) * 0.40
      mats.drawAnatomicalBone(-15.5, -16.5 + uY, lElX, lElY, 3.3, 2.3, 2.4, pal, isShadowPass, -1, 0.95)
      drawForearmRadiusUlna(lElX, lElY, lGrX, lGrY, pal, isShadowPass, -1)
      drawRearGripPalm(lGrX, lGrY, lAng, pal, isShadowPass)
    else
      mats.drawAnatomicalBone(-16.2, -16.5 + uY, -21.8, -3.5 + uY, 3.3, 2.3, 2.4, pal, isShadowPass, -1, 0.95)
      drawForearmRadiusUlna(-21.8, -2.6 + uY, -24.2, 12.5 + uY, pal, isShadowPass, -1)
      mats.drawBoneHandOpen(-24.2, 12.6 + uY, -1, 1.0, pal, isShadowPass)
    end

    -- Braço direito (+X): cotovelo baixo em V agudo até o pivô intacto da foice
    if isUnarmed then
      mats.drawAnatomicalBone(15.5, -16.5 + uY, 20.5, -3.5 + uY, 3.3, 2.3, 2.4, pal, isShadowPass, 1, 0.95)
      drawForearmRadiusUlna(20.5, -3.5 + uY, 28.0, -14.0 + uY, pal, isShadowPass, 1)
      mats.drawBoneHandOpen(28.0, -14.0 + uY, 1, 0.95, pal, isShadowPass)
    else
      local rGrX, rGrY, rAng = scythe.getGripPosition(e, bob, hasDual, cp, false, fc)
      local rElX = 20.5 + (rGrX - 28.0) * 0.45
      local rElY = -3.5 + uY + (rGrY + 14.0 - uY) * 0.40
      mats.drawAnatomicalBone(15.5, -16.5 + uY, rElX, rElY, 3.3, 2.3, 2.4, pal, isShadowPass, 1, 0.95)
      drawForearmRadiusUlna(rElX, rElY, rGrX, rGrY, pal, isShadowPass, 1)
      drawRearGripPalm(rGrX, rGrY, rAng, pal, isShadowPass)
    end
    return
  end

  local aAlpha = (pose and pose.armsAlpha ~= nil) and pose.armsAlpha or 1.0
  if aAlpha <= 0.01 then return end

  local pushedA = false
  if aAlpha < 0.999 then
    vg.push()
    vg.mulAlpha(aAlpha)
    pushedA = true
  end

  -- Braço esquerdo (-X)
  if sideFilter == nil or sideFilter == -1 then
    local modeL = (pose and pose.armLMode) or "DEFAULT"
    if modeL ~= "HIDDEN" then
      local shLX, shLY = transformTorsoPoint(-15.8, -16.5, pose, bob, cp)
      if modeL == "DEFAULT" then
        if hasDual then
          local lGrX, lGrY, lAng = scythe.getGripPosition(e, bob, true, cp, true, fc)
          local elX, elY, wrX, wrY = mats.solveTwoBoneIK(shLX, shLY, lGrX, lGrY, ARM_L1, ARM_L2, 1)
          mats.drawAnatomicalBone(shLX, shLY, elX, elY, 3.3, 2.3, 2.4, pal, isShadowPass, -1, 0.95)
          drawForearmRadiusUlna(elX, elY, wrX, wrY, pal, isShadowPass, -1)
          drawRearGripPalm(wrX, wrY, lAng, pal, isShadowPass)
        else
          local tx, ty = transformTorsoPoint(-24.2, 12.5, pose, bob, cp)
          local elX, elY, wrX, wrY = mats.solveTwoBoneIK(shLX, shLY, tx, ty, ARM_L1, ARM_L2, 1)
          mats.drawAnatomicalBone(shLX, shLY, elX, elY, 3.3, 2.3, 2.4, pal, isShadowPass, -1, 0.95)
          drawForearmRadiusUlna(elX, elY, wrX, wrY, pal, isShadowPass, -1)
          mats.drawBoneHandOpen(wrX, wrY, -1, 1.0, pal, isShadowPass, (pose and pose.torsoLean) or 0)
        end
      else
        local tx = (pose and pose.armLX) or (shLX - 8.4)
        local ty = (pose and pose.armLY) or (shLY + 29.0)
        local bend = (pose and pose.armLBend) or 1
        local elX, elY, wrX, wrY = mats.solveTwoBoneIK(shLX, shLY, tx, ty, ARM_L1, ARM_L2, bend)
        mats.drawAnatomicalBone(shLX, shLY, elX, elY, 3.3, 2.3, 2.4, pal, isShadowPass, -1, 0.95)
        drawForearmRadiusUlna(elX, elY, wrX, wrY, pal, isShadowPass, -1)
        if modeL == "GRIP" then
          drawRearGripPalm(wrX, wrY, (pose and pose.armLRot) or 0, pal, isShadowPass)
        else
          mats.drawBoneHandOpen(wrX, wrY, (pose and pose.armLDir) or -1, (pose and pose.armLScale) or 1.0, pal, isShadowPass, (pose and pose.armLRot) or 0)
        end
      end
    end
  end

  -- Braço direito (+X)
  if sideFilter == nil or sideFilter == 1 then
    local modeR = (pose and pose.armRMode) or "DEFAULT"
    if modeR ~= "HIDDEN" then
      local shRX, shRY = transformTorsoPoint(15.5, -16.5, pose, bob, cp)
      if modeR == "DEFAULT" then
        if isUnarmed then
          local tx, ty = transformTorsoPoint(28.0, -14.0, pose, bob, cp)
          local elX, elY, wrX, wrY = mats.solveTwoBoneIK(shRX, shRY, tx, ty, ARM_L1, ARM_L2, 1)
          mats.drawAnatomicalBone(shRX, shRY, elX, elY, 3.3, 2.3, 2.4, pal, isShadowPass, 1, 0.95)
          drawForearmRadiusUlna(elX, elY, wrX, wrY, pal, isShadowPass, 1)
          mats.drawBoneHandOpen(wrX, wrY, 1, 0.95, pal, isShadowPass, (pose and pose.torsoLean) or 0)
        else
          local rGrX, rGrY, rAng = scythe.getGripPosition(e, bob, hasDual, cp, false, fc)
          local elX, elY, wrX, wrY = mats.solveTwoBoneIK(shRX, shRY, rGrX, rGrY, ARM_L1, ARM_L2, 1)
          mats.drawAnatomicalBone(shRX, shRY, elX, elY, 3.3, 2.3, 2.4, pal, isShadowPass, 1, 0.95)
          drawForearmRadiusUlna(elX, elY, wrX, wrY, pal, isShadowPass, 1)
          drawRearGripPalm(wrX, wrY, rAng, pal, isShadowPass)
        end
      else
        local tx = (pose and pose.armRX) or (shRX + 12.5)
        local ty = (pose and pose.armRY) or (shRY + 2.5)
        local bend = (pose and pose.armRBend) or 1
        local elX, elY, wrX, wrY = mats.solveTwoBoneIK(shRX, shRY, tx, ty, ARM_L1, ARM_L2, bend)
        mats.drawAnatomicalBone(shRX, shRY, elX, elY, 3.3, 2.3, 2.4, pal, isShadowPass, 1, 0.95)
        drawForearmRadiusUlna(elX, elY, wrX, wrY, pal, isShadowPass, 1)
        if modeR == "GRIP" then
          drawRearGripPalm(wrX, wrY, (pose and pose.armRRot) or 0, pal, isShadowPass)
        else
          mats.drawBoneHandOpen(wrX, wrY, (pose and pose.armRDir) or 1, (pose and pose.armRScale) or 1.0, pal, isShadowPass, (pose and pose.armRRot) or 0)
        end
      end
    end
  end

  if pushedA then vg.pop() end
end

-- ============================================================================
-- 9. Capuz Ogival & Crânio Anatômico Detalhado (órbita negra vazia na P1/Vuln)
-- ============================================================================
local function drawHoodAndSkull(e, bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass, pose)
  local hoodA = (pose and pose.hoodAlpha ~= nil) and pose.hoodAlpha or 1.0
  local skullA = (pose and pose.skullAlpha ~= nil) and pose.skullAlpha or 1.0
  if hoodA <= 0.01 and skullA <= 0.01 then return end

  local cp = collapseProg or 0
  local headX, headY, headTilt
  if pose and pose.headDetached then
    headX = pose.headX or 0
    headY = pose.headY or (SKULL_LOCAL_Y + (bob or 0) + cp * 10.0)
    headTilt = (pose.headTilt ~= nil) and pose.headTilt or 0
  elseif pose then
    headX, headY = transformTorsoPoint(pose.headX or 0, SKULL_LOCAL_Y + (pose.headY or 0), pose, bob, cp)
    headTilt = (pose.torsoLean or 0) + ((pose.headTilt ~= nil) and pose.headTilt or (((e and e.headTilt) or 0) + ((e and e.tilt) or 0) * 0.16))
  else
    headX = 0
    headY = SKULL_LOCAL_Y + (bob or 0) + cp * 10.0
    headTilt = ((e and e.headTilt) or 0) + ((e and e.tilt) or 0) * 0.16
  end
  local jawDrop = clamp01((pose and pose.jawDrop ~= nil) and pose.jawDrop or ((e and e.jawDrop) or 0))
  local jOff = jawDrop * 4.0

  vg.push()
  vg.translate(headX, headY)
  if headTilt ~= 0 then vg.rotate(headTilt) end

  if isShadowPass then
    if hoodA > 0.01 then
      local pushedH = false
      if hoodA < 0.999 then vg.push(); vg.mulAlpha(hoodA); pushedH = true end
      POLY_HOOD[1],  POLY_HOOD[2]  =   0.0, -21.2
      POLY_HOOD[3],  POLY_HOOD[4]  =  -3.8, -18.8
      POLY_HOOD[5],  POLY_HOOD[6]  =  -8.6, -13.2
      POLY_HOOD[7],  POLY_HOOD[8]  = -14.8,   2.0
      POLY_HOOD[9],  POLY_HOOD[10] = -12.4,   7.6
      POLY_HOOD[11], POLY_HOOD[12] =   0.0,  10.4
      vg.setFillColor(pal.ink)
      tracePolyN(POLY_HOOD, 12); vg.fill()
      POLY_HOOD[3], POLY_HOOD[4] =  3.8, -18.8
      POLY_HOOD[5], POLY_HOOD[6] =  8.6, -13.2
      POLY_HOOD[7], POLY_HOOD[8] = 14.8,   2.0
      POLY_HOOD[9], POLY_HOOD[10] = 12.4,  7.6
      tracePolyN(POLY_HOOD, 12); vg.fill()
      if pushedH then vg.pop() end
    elseif skullA > 0.01 then
      local pushedS = false
      if skullA < 0.999 then vg.push(); vg.mulAlpha(skullA); pushedS = true end
      vg.setFillColor(pal.ink)
      vg.fillEllipse(0, -4.5, 6.4, 5.2, 0, 14)
      POLY_HEX[1],  POLY_HEX[2]  = -3.8, 4.3 + jOff
      POLY_HEX[3],  POLY_HEX[4]  =  3.8, 4.3 + jOff
      POLY_HEX[5],  POLY_HEX[6]  =  3.3, 6.7 + jOff
      POLY_HEX[7],  POLY_HEX[8]  =  1.9, 8.6 + jOff
      POLY_HEX[9],  POLY_HEX[10] = -1.9, 8.6 + jOff
      POLY_HEX[11], POLY_HEX[12] = -3.3, 6.7 + jOff
      tracePolyN(POLY_HEX, 12); vg.fill()
      if pushedS then vg.pop() end
    end
    vg.pop()
    return
  end

  -- Capuz ogival + abertura facial
  if hoodA > 0.01 then
    local pushedH = false
    if hoodA < 0.999 then vg.push(); vg.mulAlpha(hoodA); pushedH = true end

    POLY_HOOD[1],  POLY_HOOD[2]  =   0.0, -21.2
    POLY_HOOD[3],  POLY_HOOD[4]  =  -3.8, -18.8
    POLY_HOOD[5],  POLY_HOOD[6]  =  -8.6, -13.2
    POLY_HOOD[7],  POLY_HOOD[8]  = -14.8,   2.0
    POLY_HOOD[9],  POLY_HOOD[10] = -12.4,   7.6
    POLY_HOOD[11], POLY_HOOD[12] =   0.0,  10.4
    vg.setFillGradient(setLin(gr.cloakShawl, -14.8, -20.6, 0.0, 10.2))
    tracePolyN(POLY_HOOD, 12); vg.fill()
    vg.setFillGradient(nil)

    -- Capuz ogival direito (hexágono estritamente convexo)
    POLY_HOOD[3], POLY_HOOD[4] =  3.8, -18.8
    POLY_HOOD[5], POLY_HOOD[6] =  8.6, -13.2
    POLY_HOOD[7], POLY_HOOD[8] = 14.8,   2.0
    POLY_HOOD[9], POLY_HOOD[10] = 12.4,  7.6
    vg.setFillColor(pal.robeMid)
    tracePolyN(POLY_HOOD, 12); vg.fill()

    -- Faceta de sombra direita no capuz
    POLY_QUAD[1], POLY_QUAD[2] =  5.2, -15.2
    POLY_QUAD[3], POLY_QUAD[4] =  8.6, -13.2
    POLY_QUAD[5], POLY_QUAD[6] = 14.8,   2.0
    POLY_QUAD[7], POLY_QUAD[8] = 10.8,   3.4
    vg.setFillColor(pal.robeDeep, 0.78)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- 2 abas internas dobradas ao redor da abertura facial
    POLY_QUAD[1], POLY_QUAD[2] =  -5.0, -15.0
    POLY_QUAD[3], POLY_QUAD[4] =  -1.0, -11.2
    POLY_QUAD[5], POLY_QUAD[6] =  -8.4,   0.4
    POLY_QUAD[7], POLY_QUAD[8] = -12.2,   1.4
    vg.setFillColor(pal.robeDeep)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    POLY_QUAD[1], POLY_QUAD[2] =  1.0, -11.2
    POLY_QUAD[3], POLY_QUAD[4] =  5.0, -15.0
    POLY_QUAD[5], POLY_QUAD[6] = 12.2,   1.4
    POLY_QUAD[7], POLY_QUAD[8] =  8.4,   0.4
    vg.setFillColor(pal.robeDeep)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    -- Realce superior esquerdo/direito, 2 vincos de tecido e contorno ogival contínuo
    vg.push()
    vg.setLineJoin("round"); vg.setLineCap("round")
    vg.setStrokeColor(pal.robeRim); vg.setLineWidth(1.05)
    vg.beginPath()
    vg.moveTo(0.0, -20.7); vg.lineTo(-3.6, -18.4); vg.lineTo(-8.2, -12.9); vg.lineTo(-14.2, 1.8)
    vg.moveTo(0.4, -20.7); vg.lineTo( 3.6, -18.4); vg.lineTo( 8.2, -12.9)
    vg.stroke()

    vg.setStrokeColor(pal.robeInk); vg.setLineWidth(1.05)
    vg.beginPath()
    vg.moveTo(-5.2, -15.4); vg.lineTo(-10.6, 1.6); vg.lineTo(-9.2, 6.8)
    vg.moveTo( 5.2, -15.4); vg.lineTo( 10.6, 1.6); vg.lineTo( 9.2, 6.8)
    vg.stroke()

    vg.setStrokeColor(pal.robeInk); vg.setLineWidth(1.65)
    vg.beginPath()
    vg.moveTo(  0.0, -21.2)
    vg.lineTo( -3.8, -18.8)
    vg.lineTo( -8.6, -13.2)
    vg.lineTo(-14.8,   2.0)
    vg.lineTo(-12.4,   7.6)
    vg.lineTo(  0.0,  10.4)
    vg.lineTo( 12.4,   7.6)
    vg.lineTo( 14.8,   2.0)
    vg.lineTo(  8.6, -13.2)
    vg.lineTo(  3.8, -18.8)
    vg.closePath()
    vg.stroke()
    vg.pop()

    -- Abertura facial rente ao crânio (decágono estritamente convexo em pal.robeInside)
    vg.setFillColor(pal.robeInside)
    vg.beginPath()
    vg.moveTo( 0.0, -11.0)
    vg.lineTo( 5.0,  -7.4)
    vg.lineTo( 8.2,  -0.6)
    vg.lineTo( 7.2,   5.0)
    vg.lineTo( 3.8,   8.6)
    vg.lineTo( 0.0,   9.8)
    vg.lineTo(-3.8,   8.6)
    vg.lineTo(-7.2,   5.0)
    vg.lineTo(-8.2,  -0.6)
    vg.lineTo(-5.0,  -7.4)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor(pal.robeInk); vg.setLineWidth(1.15)
    vg.stroke()

    if pushedH then vg.pop() end
  end

  -- Crânio anatômico (13.6u × 18.4u, rel_y = -9.7 .. +8.6)
  if skullA > 0.01 then
    local skullTilt = (pose and pose.skullTilt) or 0
    local pushedS = false
    if skullA < 0.999 or skullTilt ~= 0 then
      vg.push()
      if skullA < 0.999 then vg.mulAlpha(skullA) end
      if skullTilt ~= 0 then vg.rotate(skullTilt) end
      pushedS = true
    end

    -- Ramos laterais da mandíbula (gonion) atrás das bochechas
    POLY_HEX[1],  POLY_HEX[2]  = -5.4, 0.5
    POLY_HEX[3],  POLY_HEX[4]  =  5.4, 0.5
    POLY_HEX[5],  POLY_HEX[6]  =  4.7, 4.6 + jOff * 0.7
    POLY_HEX[7],  POLY_HEX[8]  =  2.4, 8.3 + jOff
    POLY_HEX[9],  POLY_HEX[10] = -2.4, 8.3 + jOff
    POLY_HEX[11], POLY_HEX[12] = -4.7, 4.6 + jOff * 0.7
    vg.setFillColor(pal.boneRecessedDark)
    tracePolyN(POLY_HEX, 12); vg.fill()
    vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.95); vg.stroke()

    -- Calota craniana + bloco zigomático-maxilar (sombra funda sob o capuz)
    vg.setFillGradient(setLin(gr.skullShade, 0, -9.8, 0, 6.6))
    vg.fillEllipse(0, -4.5, 6.4, 5.2, 0, 18)

    POLY_HEX[1],  POLY_HEX[2]  = -6.4, -3.6
    POLY_HEX[3],  POLY_HEX[4]  =  6.4, -3.6
    POLY_HEX[5],  POLY_HEX[6]  =  6.8,  0.1
    POLY_HEX[7],  POLY_HEX[8]  =  4.2,  4.8
    POLY_HEX[9],  POLY_HEX[10] = -4.2,  4.8
    POLY_HEX[11], POLY_HEX[12] = -6.8,  0.1
    tracePolyN(POLY_HEX, 12); vg.fill()
    vg.setFillGradient(nil)

    -- Modelagem facial: fossas sub-zigomáticas, sombra lateral, glabela e maçãs iluminadas
    vg.setFillColor(pal.boneRecessedDark, 0.78)
    vg.fillEllipse(-4.9, 2.4, 1.55, 1.25,  0.45, 8)
    vg.fillEllipse( 4.9, 2.4, 1.55, 1.25, -0.45, 8)

    POLY_TRI[1], POLY_TRI[2] = 0.6, -2.5
    POLY_TRI[3], POLY_TRI[4] = 6.6,  0.1
    POLY_TRI[5], POLY_TRI[6] = 4.1,  4.7
    vg.setFillColor(pal.boneShadow, 0.26)
    tracePolyN(POLY_TRI, 6); vg.fill()

    POLY_QUAD[1], POLY_QUAD[2] = -0.85, -4.3
    POLY_QUAD[3], POLY_QUAD[4] =  0.85, -4.3
    POLY_QUAD[5], POLY_QUAD[6] =  0.70, -1.2
    POLY_QUAD[7], POLY_QUAD[8] = -0.70, -1.2
    vg.setFillColor(pal.skullLit, 0.82)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    vg.setFillColor(pal.skullLit, 0.70)
    vg.fillEllipse(-4.6, 0.3, 1.35, 0.80, -0.25, 8)
    vg.fillEllipse( 4.6, 0.3, 1.35, 0.80,  0.25, 8)

    -- Contorno externo esculpido do crânio superior
    vg.push()
    vg.setLineJoin("round"); vg.setLineCap("round")
    vg.setStrokeColor(pal.boneInk); vg.setLineWidth(1.05)
    vg.beginPath()
    vg.arc(0, -4.5, 6.3, PI * 1.06, PI * 1.94, false, 16)
    vg.lineTo( 6.4, -3.6)
    vg.lineTo( 6.8,  0.1)
    vg.lineTo( 4.7,  2.5)
    vg.lineTo( 4.1,  4.8)
    vg.lineTo(-4.1,  4.8)
    vg.lineTo(-4.7,  2.5)
    vg.lineTo(-6.8,  0.1)
    vg.lineTo(-6.4, -3.6)
    vg.closePath()
    vg.stroke()

    -- Fenda oral escura quando a mandíbula desce
    if jawDrop > 0.04 then
      vg.setFillColor(pal.eyeVoid)
      vg.fillEllipse(0, 5.0 + jawDrop * 1.8, 3.4, max(0.9, jawDrop * 2.4), 0, 10)
    end

    -- Mandíbula inferior + queixo afilado trapezoidal (+4.3 .. +8.6)
    POLY_HEX[1],  POLY_HEX[2]  = -3.8, 4.3 + jOff
    POLY_HEX[3],  POLY_HEX[4]  =  3.8, 4.3 + jOff
    POLY_HEX[5],  POLY_HEX[6]  =  3.3, 6.7 + jOff
    POLY_HEX[7],  POLY_HEX[8]  =  1.9, 8.6 + jOff
    POLY_HEX[9],  POLY_HEX[10] = -1.9, 8.6 + jOff
    POLY_HEX[11], POLY_HEX[12] = -3.3, 6.7 + jOff
    vg.setFillColor(pal.skullMid)
    tracePolyN(POLY_HEX, 12); vg.fill()

    POLY_QUAD[1], POLY_QUAD[2] = -1.6, 6.3 + jOff
    POLY_QUAD[3], POLY_QUAD[4] =  1.6, 6.3 + jOff
    POLY_QUAD[5], POLY_QUAD[6] =  1.3, 8.2 + jOff
    POLY_QUAD[7], POLY_QUAD[8] = -1.3, 8.2 + jOff
    vg.setFillColor(pal.skullLit)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    POLY_TRI[1], POLY_TRI[2] = 1.0, 4.4 + jOff
    POLY_TRI[3], POLY_TRI[4] = 3.8, 4.4 + jOff
    POLY_TRI[5], POLY_TRI[6] = 1.9, 8.5 + jOff
    vg.setFillColor(pal.boneShadow, 0.72)
    tracePolyN(POLY_TRI, 6); vg.fill()

    vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.95)
    tracePolyN(POLY_HEX, 12); vg.stroke()

    -- Arcada dentária delicada de 8 dentes superiores + 8 inferiores com curva de oclusão ascendente
    POLY_QUAD[1], POLY_QUAD[2] = -3.45, 3.25
    POLY_QUAD[3], POLY_QUAD[4] =  3.45, 3.25
    POLY_QUAD[5], POLY_QUAD[6] =  3.35, 4.75
    POLY_QUAD[7], POLY_QUAD[8] = -3.35, 4.75
    vg.setFillColor(pal.skullLit, 0.80)
    tracePolyN(POLY_QUAD, 8); vg.fill()

    vg.setStrokeColor(pal.boneShadow); vg.setLineWidth(0.50)
    vg.beginPath()
    vg.moveTo(-3.4, 2.95); vg.lineTo(0.0, 3.45); vg.lineTo(3.4, 2.95)
    vg.stroke()

    vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.65)
    vg.beginPath()
    vg.moveTo(-3.55, 4.30); vg.lineTo(-1.95, 4.82); vg.lineTo(0.0, 5.02); vg.lineTo(1.95, 4.82); vg.lineTo(3.55, 4.30)
    if jawDrop > 0.04 then
      vg.moveTo(-3.55, 4.30 + jOff); vg.lineTo(-1.95, 4.82 + jOff); vg.lineTo(0.0, 5.02 + jOff); vg.lineTo(1.95, 4.82 + jOff); vg.lineTo(3.55, 4.30 + jOff)
    end
    vg.stroke()

    vg.setStrokeColor(pal.boneInk, 0.80); vg.setLineWidth(0.45)
    vg.beginPath()
    for ti = 1, 9 do
      local tx = TOOTH_X[ti]
      local yo = 5.02 - (tx * tx) * 0.058
      vg.moveTo(tx, yo - 1.35)
      vg.lineTo(tx, yo)
      vg.moveTo(tx, yo + jOff)
      vg.lineTo(tx, yo + 1.15 + jOff)
    end
    vg.stroke()
    vg.pop()

    -- Cavidade nasal estreita em pêra com septo central
    POLY_HEX[1],  POLY_HEX[2]  =  0.00, -1.5
    POLY_HEX[3],  POLY_HEX[4]  =  0.90,  0.2
    POLY_HEX[5],  POLY_HEX[6]  =  1.28,  1.9
    POLY_HEX[7],  POLY_HEX[8]  =  0.00,  2.2
    POLY_HEX[9],  POLY_HEX[10] = -1.28,  1.9
    POLY_HEX[11], POLY_HEX[12] = -0.90,  0.2
    vg.setFillColor(pal.eyeVoid)
    tracePolyN(POLY_HEX, 12); vg.fill()

    vg.push()
    vg.setLineCap("round")
    vg.setStrokeColor(pal.skullMid); vg.setLineWidth(0.45)
    vg.beginPath(); vg.moveTo(0.0, 0.2); vg.lineTo(0.0, 2.1); vg.stroke()
    vg.pop()

    -- Órbitas oculares equilibradas + arcos supraorbitais (100% negras e vazias em P1 e Vuln)
    for sIdx = 1, 2 do
      local side = SIDES[sIdx]
      local ex = side * 3.15
      local ey = -2.25
      vg.setFillColor(pal.eyeVoid)
      vg.fillEllipse(ex, ey, 2.45, 2.25, side * -0.10, 14)

      vg.push()
      vg.setLineCap("round"); vg.setLineJoin("round")
      vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.95)
      vg.beginPath()
      vg.moveTo(side * 0.8, -4.1)
      vg.lineTo(side * 3.2, -4.75)
      vg.lineTo(side * 5.7, -3.75)
      vg.stroke()
      vg.pop()

      drawSkullEyesAndBlood(ex, ey, side, fc, isVuln, isEnraged, isP3, pal, gr)
    end

    if pushedS then vg.pop() end
  end

  vg.pop()
end

-- ============================================================================
-- 10. Núcleo Anatômico Unificado & Export BODY_PARTS (trás -> frente)
-- ============================================================================
local function drawBodyCore(e, fc, bob, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass, _customWingSpan, pose)
  if not isShadowPass then
    drawReaperShadow(e, bob, isVuln, collapseProg, pal, pose)
  end
  drawCloakBack(e, bob, fc, collapseProg, pal, gr, isShadowPass, pose, isEnraged, isP3)
  drawSkeletonLegs(e, bob, fc, collapseProg, pal, isShadowPass, pose)
  drawPelvisAndSpine(bob, collapseProg, pal, isShadowPass, pose)
  drawRibcage(bob, collapseProg, pal, isShadowPass, pose, isEnraged, isP3, isVuln, fc, gr)
  local lInFront = pose and pose.armLInFront == true
  local rInFront = pose and pose.armRInFront == true
  local skipFront = pose and pose._skipFrontArmsInCore == true
  if lInFront or rInFront then
    if not lInFront then
      drawSkeletonArms(e, bob, fc, isVuln, isP3, collapseProg, pal, isShadowPass, pose, -1)
    end
    if not rInFront then
      drawSkeletonArms(e, bob, fc, isVuln, isP3, collapseProg, pal, isShadowPass, pose, 1)
    end
  else
    drawSkeletonArms(e, bob, fc, isVuln, isP3, collapseProg, pal, isShadowPass, pose, nil)
  end
  drawCloakShoulders(e, bob, fc, collapseProg, pal, gr, isShadowPass, pose, isEnraged, isP3)
  if not skipFront then
    if lInFront then
      drawSkeletonArms(e, bob, fc, isVuln, isP3, collapseProg, pal, isShadowPass, pose, -1)
    end
    if rInFront then
      drawSkeletonArms(e, bob, fc, isVuln, isP3, collapseProg, pal, isShadowPass, pose, 1)
    end
  end
  drawHoodAndSkull(e, bob, fc, isVuln, isEnraged, isP3, collapseProg, pal, gr, isShadowPass, pose)
end

M.BODY_PARTS = {
  shadow              = drawReaperShadow,
  cloakBack           = drawCloakBack,
  legs                = drawSkeletonLegs,
  pelvisSpine         = drawPelvisAndSpine,
  ribcage             = drawRibcage,
  cloakShoulders      = drawCloakShoulders,
  arms                = drawSkeletonArms,
  head                = drawHoodAndSkull,
  drawBodyCore        = drawBodyCore,
  darkMist            = drawDarkMistLayer,
  abyssFilaments      = drawPhase3AbyssalFilaments,
  transformTorsoPoint = transformTorsoPoint,
  drawRearGripPalm    = drawRearGripPalm,
  -- Stubs no-op preservando compatibilidade com referências legadas
  wings               = noopPart,
  halo                = noopPart,
  dorsal              = noopPart,
  robe                = noopPart,
  nexusRibs           = noopPart,
  shoulders           = noopPart,
}

-- ============================================================================
-- 11. Lanternas Reliquárias 2.5D com Z-Sort (BACK/FRONT) & Clones Zero-GC
-- ============================================================================
local function lanternLocalPos(l, bob)
  local dist = l.dist or LANTERN_ORBIT_DIST
  local ang = l.angle or 0
  local sa = sin(ang)
  return cos(ang) * dist, LANTERN_ORBIT_Y + sa * (dist * LANTERN_ORBIT_ASPECT) + bob + (l.sway or 0), sa
end

local function drawGothicLanternsLayer(e, bob, fc, isVuln, isEnraged, isP3, layer, pal, gr)
  local list = e.lanterns
  if not list or #list == 0 then return end
  local n = #list
  local isBackLayer = (layer == "BACK")

  -- 1. Fio espectral ultrafino discreto entre as lanternas (sem laser neon)
  local darkPhase = isEnraged or isP3
  if n > 1 then
    for i = 1, n do
      local la = list[i]
      local lb = list[(i % n) + 1]
      if la and lb and la.active and lb.active then
        local lxA, lyA, saA = lanternLocalPos(la, bob)
        local lxB, lyB, saB = lanternLocalPos(lb, bob)
        local beamIsBack = (saA + saB) < 0
        if beamIsBack == isBackLayer then
          local bp = (sin(fc * 0.16 + (i - 1)) + 1) * 0.5
          local outerA = isVuln and 0.16 or (darkPhase and (0.24 + bp * 0.06) or (0.26 + bp * 0.06))
          local coreA  = isVuln and 0.24 or (darkPhase and (0.36 + bp * 0.08) or (0.40 + bp * 0.08))
          vg.beginPath()
          vg.moveTo(lxA, lyA)
          vg.lineTo(lxB, lyB)
          vg.setStrokeColor(pal.soulBright, outerA)
          vg.setLineWidth(1.5)
          vg.stroke()
          vg.setStrokeColor(pal.soulGlow, coreA)
          vg.setLineWidth(0.65)
          vg.stroke()

          if not isVuln then
            local st = (fc * 0.032 + (i - 1) * 0.28) % 1
            vg.push()
            vg.mulAlpha(darkPhase and 0.55 or 0.72)
            drawDiamondAt(lxA + (lxB - lxA) * st, lyA + (lyB - lyA) * st, 1.3, 1.9, pal.soulCore, nil, 0)
            vg.pop()
          end
        end
      end
    end
  end

  -- 2. Lanternas Reliquárias 2.5D livres em órbita aberta (sem correntes cruzando o esqueleto)
  for i = 1, n do
    local l = list[i]
    if l and l.active then
      local lx, ly, sa = lanternLocalPos(l, bob)
      local itemIsBack = (sa < 0)
      if itemIsBack == isBackLayer then
        local lr = l.radius or 16
        local sc = isBackLayer and 0.88 or 1.04
        local alpha = isBackLayer and 0.90 or 1.00

        vg.push()
        vg.translate(lx, ly)
        vg.scale(sc, sc)
        vg.mulAlpha(alpha)

        if (l.hitFlash or 0) > 0 then
          drawDiamondAt(0, 0, lr * 1.05, lr * 1.28, "#ffffff", pal.soulCore, 1.4)
        else
          if not isVuln then
            vg.push()
            vg.mulAlpha(darkPhase and 0.50 or 0.80)
            vg.setFillGradient(setRad(gr.lanternAura, 0, 0, 2, 0, 0, lr * 1.55))
            vg.fillCircle(0, 0, lr * 1.55, 16)
            vg.setFillGradient(nil)
            vg.pop()
          end

          vg.setStrokeColor(pal.goldShadow); vg.setLineWidth(2.4); vg.strokeCircle(0, -lr * 1.38, 2.6, 10)
          vg.setStrokeColor(pal.goldLit); vg.setLineWidth(1.1); vg.strokeCircle(0, -lr * 1.38, 2.6, 10)

          POLY_LANTERN[1], POLY_LANTERN[2] = -lr * 0.66, -lr * 0.72
          POLY_LANTERN[3], POLY_LANTERN[4] =  lr * 0.66, -lr * 0.72
          POLY_LANTERN[5], POLY_LANTERN[6] =  lr * 0.78,  lr * 0.56
          POLY_LANTERN[7], POLY_LANTERN[8] = -lr * 0.78,  lr * 0.56
          vg.setFillColor(pal.robeVoid)
          tracePolyN(POLY_LANTERN, 8); vg.fill()
          vg.setStrokeColor(pal.steelInk); vg.setLineWidth(1.6); vg.stroke()

          local wR = lr * 0.56
          vg.setFillGradient(setRad(gr.lanternCore, 0, -lr * 0.04, 1, 0, -lr * 0.04, wR))
          vg.fillCircle(0, -lr * 0.04, wR, 14)
          vg.setFillGradient(nil)

          local swayX = sin(fc * 0.14 + (l.flickerPhase or 0)) * (lr * 0.16)
          POLY_QUAD[1], POLY_QUAD[2] = swayX, -lr * 0.52
          POLY_QUAD[3], POLY_QUAD[4] = lr * 0.30, 0
          POLY_QUAD[5], POLY_QUAD[6] = 0, lr * 0.36
          POLY_QUAD[7], POLY_QUAD[8] = -lr * 0.30, 0
          vg.setFillColor(pal.soulGlow)
          tracePolyN(POLY_QUAD, 8); vg.fill()
          drawDiamondAt(swayX * 0.45, -lr * 0.08, lr * 0.14, lr * 0.24, pal.soulCore, nil, 0)

          if not isVuln then
            local wAng = fc * 0.12 + (l.flickerPhase or 0)
            drawDiamondAt(cos(wAng) * wR * 0.52, sin(wAng) * wR * 0.52, 1.5, 2.0, pal.soulCore, nil, 0)
          end

          vg.setStrokeColor(pal.steelMid); vg.setLineWidth(1.5)
          vg.beginPath()
          vg.moveTo(-lr * 0.34, -lr * 0.72); vg.lineTo(-lr * 0.38, lr * 0.56)
          vg.moveTo(0, -lr * 0.72); vg.lineTo(0, lr * 0.56)
          vg.moveTo(lr * 0.34, -lr * 0.72); vg.lineTo(lr * 0.38, lr * 0.56)
          vg.stroke()

          vg.setStrokeColor(pal.goldLit); vg.setLineWidth(1.4)
          vg.beginPath()
          vg.moveTo(-lr * 0.76, -lr * 0.72); vg.lineTo(lr * 0.76, -lr * 0.72)
          vg.moveTo(-lr * 0.80,  lr * 0.56); vg.lineTo(lr * 0.80,  lr * 0.56)
          vg.stroke()

          POLY_TRI[1], POLY_TRI[2] = -lr * 0.84, -lr * 0.72
          POLY_TRI[3], POLY_TRI[4] =  0,         -lr * 1.32
          POLY_TRI[5], POLY_TRI[6] =  lr * 0.84, -lr * 0.72
          drawBeveledReliquaryPlate(POLY_TRI, 6, gr.steelPlate, -lr * 0.84, -lr * 1.32, lr * 0.84, -lr * 0.72, pal, 1.2, nil, 0, 1, 3, nil, nil, 0)

          POLY_TRI[1], POLY_TRI[2] = -lr * 0.78, lr * 0.56
          POLY_TRI[3], POLY_TRI[4] =  lr * 0.78, lr * 0.56
          POLY_TRI[5], POLY_TRI[6] =  0,         lr * 1.26
          drawBeveledReliquaryPlate(POLY_TRI, 6, gr.steelPlate, -lr * 0.78, lr * 0.56, lr * 0.78, lr * 1.26, pal, 1.15, nil, 0, 1, 5, nil, nil, 0)
          drawReliquaryStud(0, lr * 1.24, 1.6, pal, 0)
        end

        if l.isTargetable == true then
          local hpPct = clamp01((l.hp or 0) / max(1, l.maxHp or 1))
          if hpPct > 0.005 then
            local arcR = lr + 6.5
            vg.setStrokeColor(pal.hpArcBg); vg.setLineWidth(3.2)
            vg.strokeCircle(0, 0, arcR, 24)
            vg.setStrokeColor(pal.hpArcRim, 0.45); vg.setLineWidth(0.9)
            vg.strokeCircle(0, 0, arcR + 1.8, 24)

            local segCount = 6
            local segStep = TAU / segCount
            local segGap = 0.07
            local endAng = -PI * 0.5 + TAU * hpPct
            for s = 0, segCount - 1 do
              local a0 = -PI * 0.5 + s * segStep + segGap * 0.5
              local a1 = -PI * 0.5 + (s + 1) * segStep - segGap * 0.5
              if a0 < endAng then
                local clampedEnd = min(a1, endAng)
                if clampedEnd > a0 + 0.02 then
                  vg.setStrokeColor(pal.hpArcFill); vg.setLineWidth(2.4)
                  vg.beginPath(); vg.arc(0, 0, arcR, a0, clampedEnd, false, 6); vg.stroke()
                  vg.setStrokeColor(pal.soulCore, 0.85); vg.setLineWidth(0.85)
                  vg.beginPath(); vg.arc(0, 0, arcR, a0, clampedEnd, false, 6); vg.stroke()
                end
              end
            end
          end
        end

        vg.pop()
      end
    end
  end
end

local deathFx = require("src.render.bosses.supremeReaperDeath")
local introFx = require("src.render.bosses.supremeReaperIntro")
local attacks = require("src.render.bosses.supremeReaperAttacks")
M.BODY_PARTS.lanternsLayer = drawGothicLanternsLayer
deathFx.bindParts(M.BODY_PARTS)
introFx.bindParts(M.BODY_PARTS)
attacks.bindParts(M.BODY_PARTS)

-- Telecinese visível conectando as 2 foices flutuantes ao Trono/mãos na P3 (Zero-GC, tri = 0)
local function drawOneTelekinesisLink(ax, ay, sx, sy, fc, sideSign, boost, pal)
  local dx, dy = sx - ax, sy - ay
  local len = max(1.0, sqrt(dx * dx + dy * dy))
  local nx, ny = -dy / len, dx / len
  local f = fc or 0.0
  local aBoost = 1.0 + boost * 0.45

  vg.setLineCap("round")
  vg.setLineJoin("round")
  vg.beginPath()
  vg.moveTo(ax, ay)
  for k = 1, 5 do
    local u = k / 6
    local taper = sin(u * PI)
    local wave = sin(u * PI * 2.0 + f * 0.14 + sideSign * 1.4) * (2.6 + boost * 1.8) * taper
    vg.lineTo(ax + dx * u + nx * wave, ay + dy * u + ny * wave)
  end
  vg.lineTo(sx, sy)
  vg.setStrokeColor(pal.telekinesisOuter, min(0.95, 0.42 * aBoost))
  vg.setLineWidth(2.0 + boost * 0.8)
  vg.stroke()
  vg.setStrokeColor(pal.telekinesisInner, min(1.0, 0.78 * aBoost))
  vg.setLineWidth(0.85 + boost * 0.35)
  vg.stroke()

  -- Selo rúnico compacto atrás da empunhadura (2 pares de arcos contrarrotativos + 4 micro-losangos)
  local rOuter = 10.5 + boost * 2.8
  local rInner = 6.5 + boost * 1.6
  local rotA = f * 0.045 * sideSign
  local rotB = -f * 0.068 * sideSign
  vg.setStrokeColor(pal.telekinesisOuter, min(0.95, 0.56 * aBoost))
  vg.setLineWidth(1.3)
  for aIdx = 0, 1 do
    local a0 = rotA + aIdx * PI
    vg.beginPath(); vg.arc(sx, sy, rOuter, a0, a0 + 1.85, false, 10); vg.stroke()
  end
  vg.setStrokeColor(pal.telekinesisInner, min(1.0, 0.82 * aBoost))
  vg.setLineWidth(0.9)
  for aIdx = 0, 1 do
    local a0 = rotB + aIdx * PI
    vg.beginPath(); vg.arc(sx, sy, rInner, a0, a0 + 1.55, false, 8); vg.stroke()
  end
  for dIdx = 0, 3 do
    local da = rotA + dIdx * (PI * 0.5)
    drawDiamondAt(sx + cos(da) * rOuter, sy + sin(da) * rOuter, 1.35, 1.35, pal.telekinesisInner, nil, 0)
  end
end

local function drawThroneScytheTelekinesis(activePose, fc, pal)
  if not activePose or activePose.freeFloatScythes ~= true then return end
  vg.push()
  vg.setBlendMode("alpha")
  if activePose.scytheRVisible ~= false then
    local axR = activePose.armRX or 31.0
    local ayR = activePose.armRY or 2.2
    local boostR = clamp01(activePose.slashRAlpha or 0.0)
    drawOneTelekinesisLink(axR, ayR, activePose.scytheRX, activePose.scytheRY, fc, 1, boostR, pal)
  end
  if activePose.scytheLVisible ~= false then
    local axL = activePose.armLX or -31.0
    local ayL = activePose.armLY or 2.2
    local boostL = clamp01(activePose.slashLAlpha or 0.0)
    drawOneTelekinesisLink(axL, ayL, activePose.scytheLX, activePose.scytheLY, fc, -1, boostL, pal)
  end
  vg.pop()
end

-- Erupção estilizada de línguas de véu negro + cinzas losangulares durante transição de fase (zero círculo duro)
local function drawPhaseMorphVeilBurst(bob, morph, fc, targetPhase, pal)
  local mistAlpha = sin(morph * PI) * 0.80
  if mistAlpha <= 0.02 then return end
  local rimCol = (targetPhase == 3) and pal.throneGoldHi or pal.bladeAwakeEdge
  local coreCol = pal.veilCore
  local spread = 24.0 + morph * 52.0
  local uY = -8.0 + (bob or 0)

  vg.push()
  vg.setBlendMode("alpha")
  vg.setLineCap("round")
  for k = 0, 7 do
    local ang = (k / 8) * TAU + fc * 0.015
    local bx = cos(ang) * (10.0 + morph * 12.0)
    local by = uY + sin(ang) * (8.0 + morph * 8.0)
    local t = (morph * 0.85 + k * 0.125) % 1.0
    drawVeilTongue(bx, by + 22.0, 28.0 + morph * 36.0, 5.2 + morph * 2.4, 5.0, 1.5, t, k * 0.125, fc, coreCol, rimCol, mistAlpha, (k % 2 == 0) and -1 or 1)
  end
  for k = 0, 11 do
    local ang = (k / 12) * TAU + morph * 0.9
    local r = spread * (0.45 + 0.55 * ((k % 3) * 0.35 + 0.3))
    local ex = cos(ang) * r
    local ey = uY + sin(ang) * r * 0.72 - morph * 18.0
    local sz = (1.6 + (k % 3) * 0.7) * (1.0 - morph * 0.3)
    drawDiamondAt(ex, ey, sz * 0.72, sz * 1.35, (k % 2 == 0) and rimCol or pal.veilMid, nil, 0)
  end
  vg.pop()
end

local function drawRigWithScythes(e, fc, bob, isVuln, isEnraged, isP3, effCollapse, pal, gr, isShadowPass, activePose)
  local hasDual = (e and (e.hasDualScythes or isP3) and not (e and e._forceSingleScythe)) == true
  if activePose and activePose.useFreeScythe then
    local isFreeFloat = (activePose.freeFloatScythes == true)
    if not e.isUnarmed then
      if activePose.scytheRVisible ~= false and activePose.scytheRBehindBody then
        scythe.drawFreeScythe(activePose.scytheRX, activePose.scytheRY, activePose.scytheRRot, activePose.scytheRScale, activePose.scytheREmbedded, isVuln, isEnraged, isP3, isShadowPass, activePose.scytheRFlipX, fc)
      end
      if hasDual and activePose.scytheLVisible ~= false and activePose.scytheLBehindBody then
        scythe.drawFreeScythe(activePose.scytheLX, activePose.scytheLY, activePose.scytheLRot, activePose.scytheLScale or 0.86, activePose.scytheLEmbedded, isVuln, isEnraged or isP3, isP3, isShadowPass, activePose.scytheLFlipX, fc)
      end
    end

    if not isShadowPass then
      attacks.drawGroundSlamEffect(activePose, pal)
    end

    drawBodyCore(e, fc, bob, isVuln, isEnraged, isP3, effCollapse, pal, gr, isShadowPass, nil, activePose)

    if e.isUnarmed then
      if not isShadowPass then
        scythe.drawUnarmedSoulFlames(e, bob, fc, activePose)
      end
    else
      if isFreeFloat and not isShadowPass and not isVuln then
        drawThroneScytheTelekinesis(activePose, fc, pal)
      end
      if activePose.scytheRVisible ~= false and not activePose.scytheRBehindBody then
        scythe.drawFreeScythe(activePose.scytheRX, activePose.scytheRY, activePose.scytheRRot, activePose.scytheRScale, activePose.scytheREmbedded, isVuln, isEnraged, isP3, isShadowPass, activePose.scytheRFlipX, fc)
      end
      if activePose.scytheRVisible ~= false and not isFreeFloat then
        scythe.drawGripHandAt(activePose.handRGripX, activePose.handRGripY, activePose.handRGripRot, hasDual and 2.75 or 3.15, false, pal, isShadowPass)
      end
      if activePose.twoHandGrip and not hasDual and not isFreeFloat then
        scythe.drawGripHandAt(activePose.handLGripX, activePose.handLGripY, activePose.handLGripRot, 3.15, true, pal, isShadowPass)
      end
      if hasDual and activePose.scytheLVisible ~= false and not activePose.scytheLBehindBody then
        scythe.drawFreeScythe(activePose.scytheLX, activePose.scytheLY, activePose.scytheLRot, activePose.scytheLScale or 0.86, activePose.scytheLEmbedded, isVuln, isEnraged or isP3, isP3, isShadowPass, activePose.scytheLFlipX, fc)
      end
      if hasDual and activePose.scytheLVisible ~= false and not isFreeFloat then
        scythe.drawGripHandAt(activePose.handLGripX, activePose.handLGripY, activePose.handLGripRot, 2.75, true, pal, isShadowPass)
      end
    end

    if not isShadowPass then
      attacks.drawAttackSlashTrails(e, activePose, fc, isVuln, isEnraged, isP3, pal)
    end
    return
  end

  drawBodyCore(e, fc, bob, isVuln, isEnraged, isP3, effCollapse, pal, gr, isShadowPass, nil, activePose)
  if e.isUnarmed then
    if not isShadowPass then
      scythe.drawUnarmedSoulFlames(e, bob, fc, activePose)
    end
  else
    scythe.drawOrnateScythe(e, bob, isVuln, isEnraged, effCollapse, fc, isP3, isShadowPass, activePose)
    scythe.drawGripHandOverlay(e, bob, hasDual, effCollapse, false, fc, pal, isShadowPass, activePose)
    if hasDual then
      scythe.drawOffhandScythe(e, bob, isVuln, isEnraged, effCollapse, fc, isP3, isShadowPass, activePose)
      scythe.drawGripHandOverlay(e, bob, true, effCollapse, true, fc, pal, isShadowPass, activePose)
    end
  end
end

local function drawTriadClones(e, fc, isEnraged, isP3)
  local list = e.triadClones
  if not list or #list == 0 then return end
  local pal, gr = selectPalette(false, isEnraged, isP3)
  for i = 1, #list do
    local clone = list[i]
    local sa = clone.slashAngle or 0
    local cFacing = (cos(sa) >= 0) and 1 or -1
    local cBob = 0

    CLONE_BOSS._forceSingleScythe = not isP3
    CLONE_BOSS.hasDualScythes = isP3 == true
    CLONE_BOSS.isPhase3 = isP3 == true
    CLONE_BOSS.isEnraged = isEnraged == true
    CLONE_BOSS.isUnarmed = false
    CLONE_BOSS.scytheAngle = 0.0
    CLONE_BOSS.walkPhase = 0
    CLONE_BOSS.moveSpeedNorm = 0
    CLONE_BOSS.clothWavePhase = (fc * 0.02 + i * 0.3) % 1
    CLONE_BOSS.jawDrop = 0
    CLONE_BOSS.tilt = 0
    CLONE_BOSS.headTilt = 0

    local cPose = attacks.evalClonePose(clone, fc, isEnraged, isP3)

    vg.push()
    vg.translate(clone.x, clone.y)
    vg.mulAlpha((clone.alpha ~= nil) and clone.alpha or 1.0)
    vg.scale(cFacing, 1)

    vg.push()
    vg.scale(BODY_SCALE, BODY_SCALE)
    drawRigWithScythes(CLONE_BOSS, fc, cBob, false, isEnraged, isP3, 0, pal, gr, false, cPose)
    vg.pop()

    if not clone.slashed then
      local relAng = (cFacing == -1) and (PI - sa) or sa
      local arc = PI * 0.45
      vg.setFillColor(pal.soulBright, 0.16)
      vg.setStrokeColor(pal.soulGlow, 0.78)
      vg.setLineWidth(2.0)
      vg.beginPath(); vg.moveTo(0, 0); vg.arc(0, 0, 175, relAng - arc * 0.5, relAng + arc * 0.5, false, 22); vg.closePath()
      vg.fill(); vg.stroke()
    end

    vg.pop()
  end
end

local function drawThroneOrbitScythes(e, fc, pal, gr, pass)
  local orb = e and e.throneOrbitScythes
  if not orb or not orb.active then return end
  local env = 1.0
  local maxT = orb.maxTimer or 0
  if orb.timer ~= nil and maxT > 0 then
    local u = clamp01(1.0 - (orb.timer / maxT))
    env = clamp01(min(u / 0.06, (1.0 - u) / 0.06))
  end
  if env <= 0.01 then return end

  local bx = e.x or 0
  local by = e.y or 0
  local r = orb.radius or 135
  local baseAng = orb.angle or 0
  local f = fc or 0
  local p = pal or selectPalette(false, true, true)
  local g = gr or mats.GRADS[p.key] or mats.GRADS.p3

  vg.push()
  vg.translate(bx, by)
  vg.setLineCap("round")

  -- Anel guia sutil em espaço de mundo sob a silhueta do trono
  if pass == nil or pass == "BACK" then
    vg.setStrokeColor(p.throneInk or p.robeInk, 0.36 * env)
    vg.setLineWidth(3.2)
    vg.strokeCircle(0, 0, r, 48)
    vg.setStrokeColor(p.throneGoldLit or p.goldLit, 0.36 * env)
    vg.setLineWidth(1.25)
    vg.strokeCircle(0, 0, r, 48)

    local mRot = f * 0.04
    vg.setStrokeColor(p.scytheBladeLit, 0.46 * env)
    vg.setLineWidth(1.5)
    for k = 0, 7 do
      local a0 = mRot + k * (TAU / 8)
      vg.beginPath()
      vg.arc(0, 0, r, a0, a0 + 0.24, false, 6)
      vg.stroke()
    end
  end

  -- 2 foices carmesins opostas girando em alta rotação (profundidade 2.5D)
  for si = 0, 1 do
    local ang = baseAng + si * PI
    local sSin = sin(ang)
    local drawThis = (pass == nil) or (pass == "BACK" and sSin < 0) or (pass == "FRONT" and sSin >= 0)
    if drawThis then
      local sx = cos(ang) * r
      local sy = sSin * r
      local spin = f * 0.28 + si * PI

      vg.push()
      vg.translate(sx, sy)
      if env < 0.999 then vg.mulAlpha(env) end

      -- Névoa escura sutil sob a lâmina giratória
      vg.push()
      vg.mulAlpha(0.30)
      vg.setFillGradient(setRad(g.mistPlume, 0, 0, 4, 0, 0, 38))
      vg.fillCircle(0, 0, 38, 18)
      vg.setFillGradient(nil)
      vg.pop()

      -- 4 arcos finos de leitura de hitbox (raio 34px, zero setLineDash)
      local ringRot = f * 0.22 + si * 0.8
      vg.setStrokeColor(p.mistCore, 0.45)
      vg.setLineWidth(2.6)
      for aIdx = 0, 3 do
        local a0 = ringRot + aIdx * (TAU / 4)
        vg.beginPath()
        vg.arc(0, 0, 34, a0, a0 + 0.72, false, 6)
        vg.stroke()
      end
      vg.setStrokeColor(p.scytheBladeLit, 0.58)
      vg.setLineWidth(1.25)
      for aIdx = 0, 3 do
        local a0 = ringRot + aIdx * (TAU / 4)
        vg.beginPath()
        vg.arc(0, 0, 34, a0, a0 + 0.66, false, 6)
        vg.stroke()
      end

      scythe.drawFreeScythe(0, 0, spin, 0.64, false, false, true, true, false, false, fc)
      vg.pop()
    end
  end

  vg.pop()
end

-- ============================================================================
-- 12. ENTRY POINT PRINCIPAL (suporte limpo a _isShadowPass)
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

  -- Estado do Trono de Ossos Dourados ativo (Fase 3: REASSEMBLING / SEATED)
  local throneMode = nil
  local throneProg = 1.0
  local throneSitBlend = 0.0
  if e.actionState ~= "SPAWN_INTRO" and e.actionState ~= "DEATH_COLLAPSE" then
    if e.throneState == "REASSEMBLING" then
      throneMode = "REASSEMBLE"
      throneProg = clamp01(e.throneProgress or 0.0)
      throneSitBlend = clamp01(e.throneSitBlend or 0.0)
    elseif e.throneState == "SEATED" or e.isThronePhase == true then
      throneMode = "INTACT"
      throneProg = 1.0
      throneSitBlend = 1.0
    end
  end
  local throneX = (e.throneX ~= nil) and e.throneX or (e.x or 0)
  local throneY = (e.throneY ~= nil) and e.throneY or (e.y or 0)

  -- Ancoragem de solo: pés não flutuam quando parado; levitação IK / trono / ataque / vulnerável assume o eixo vertical
  local collapseProg = e.collapseProgress or 0
  local effCollapse = isVuln and max(collapseProg, 0.35) or collapseProg
  local vulnPose = (isVuln and e.actionState ~= "SPAWN_INTRO" and e.actionState ~= "DEATH_COLLAPSE")
    and evalVulnerablePose(e, fc, effCollapse) or nil
  local walkPose = (not isVuln and throneMode == nil and e.actionState ~= "SPAWN_INTRO" and e.actionState ~= "DEATH_COLLAPSE")
    and evalGlidePose(e, fc, isVuln, isEnraged, isP3, effCollapse) or nil
  local thronePose = (not isVuln and throneMode ~= nil)
    and throne.evalSeatedPose(THRONE_POSE_SCRATCH, e, fc, isP3, throneSitBlend, e.throneLookBias or 0.0) or nil
  local attackPose = (not isVuln and e.actionState ~= "SPAWN_INTRO" and e.actionState ~= "DEATH_COLLAPSE")
    and attacks.evalAttackPose(e, fc, isVuln, isEnraged, isP3, effCollapse, walkPose) or nil
  local activePose = vulnPose or attackPose or thronePose or walkPose
  local bob = (isVuln or activePose ~= nil) and 0 or ((e.floatBob or 0) * 0.25)

  -- Exporta origem da corrente SOUL_TETHER na ponta real da foice (mundo relativo a e.x/e.y)
  if not isShadowPass and e.tetherActive then
    local fSign = ((e.facing or 1) < 0) and -1 or 1
    local tLocalX, tLocalY
    if activePose and activePose.tetherTipX ~= nil then
      tLocalX, tLocalY = activePose.tetherTipX, activePose.tetherTipY
    elseif activePose and activePose.useFreeScythe and activePose.scytheRVisible ~= false then
      tLocalX, tLocalY = scythe.getBladeTip(activePose.scytheRX, activePose.scytheRY, activePose.scytheRRot, activePose.scytheRScale, activePose.scytheRFlipX)
    elseif not e.isUnarmed then
      local hasDual = (e.hasDualScythes or isP3) == true
      local gx, gy, grAng = scythe.getGripPosition(e, bob, hasDual, effCollapse, false, fc, activePose)
      tLocalX, tLocalY = scythe.getBladeTip(gx, gy, grAng, hasDual and 0.86 or 1.0, hasDual)
    end
    if tLocalX ~= nil then
      e._tetherOriginX = tLocalX * fSign * BODY_SCALE
      e._tetherOriginY = tLocalY * BODY_SCALE
    else
      e._tetherOriginX = nil
      e._tetherOriginY = nil
    end
  end

  vg.push()
  vg.setIdentity()
  vg.setAlpha(mobAlpha)

  -- Caminho rápido & limpo para silhueta de sombra projetada (acompanha pose de ataque e trono!)
  if isShadowPass then
    if activePose then activePose._skipFrontArmsInCore = false end
    if throneMode ~= nil then
      vg.push()
      vg.translate(throneX, throneY)
      vg.scale(BODY_SCALE, BODY_SCALE)
      throne.drawBack(e, fc, throneMode, throneProg, 0.0, pal, gr, true)
      vg.pop()

      vg.push()
      vg.translate(e.x or 0, e.y or 0)
      vg.scale(BODY_SCALE, BODY_SCALE)
      drawRigWithScythes(e, fc, bob, isVuln, isEnraged, isP3, effCollapse, pal, gr, true, activePose)
      vg.pop()

      vg.push()
      vg.translate(throneX, throneY)
      vg.scale(BODY_SCALE, BODY_SCALE)
      throne.drawFront(e, fc, throneMode, throneProg, 0.0, pal, gr, true)
      vg.pop()
    else
      vg.push()
      vg.translate(e.x or 0, e.y or 0)
      if (e.facing or 1) == -1 then vg.scale(-1, 1) end
      vg.scale(BODY_SCALE, BODY_SCALE)
      if e.tilt and e.tilt ~= 0 then vg.rotate(e.tilt) end
      drawRigWithScythes(e, fc, bob, isVuln, isEnraged, isP3, effCollapse, pal, gr, true, activePose)
      vg.pop()
    end
    vg.pop()
    return
  end

  -- 0. DEATH_COLLAPSE (4 Atos em 360f — morte cinemática própria)
  if e.actionState == "DEATH_COLLAPSE" then
    deathFx.draw(e, fc)
    vg.pop()
    return
  end

  -- 1. SPAWN_INTRO (5 Atos — "A Montagem Macabra")
  if e.actionState == "SPAWN_INTRO" then
    introFx.draw(e, fc)
    vg.pop()
    return
  end

  local st = e.actionState or ""
  local isWindup = (st == "WINDUP" or st:sub(1, 7) == "WINDUP_")
  local isHarvest = (st == "VORTEX_HARVEST")
  local isAimingBlink = (st == "BLINK_AIM")

  -- 2. LAYER 1: Elementos absolutos de mundo
  fx.drawReaperRanged(e, fc)
  fx.drawSoulWells(e, fc)
  scythe.drawBoomerangScythe(e, fc)
  drawTriadClones(e, fc, isEnraged, isP3)
  fx.drawSoulShards(e, fc)
  fx.drawDeathTollRings(e, fc)
  fx.drawDeathTollBell(e, fc)
  fx.drawVeilCleaves(e, fc)
  fx.drawPurgatoryChains(e, fc)
  fx.drawSinnerShadow(e, fc)
  fx.drawWallOfRestless(e, fc)

  -- 3. LAYER 2 (BACK): Efeitos de fundo & lanternas atrás do corpo
  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  if isHarvest then fx.drawHarvestField(e, fc) end
  fx.drawSoulScytheAimLines(e, fc)
  fx.drawBlinkAimIndicator(e, fc)
  fx.drawSoulTetherBeam(e, bob, world, fc)
  drawGhostTrail(e, isEnraged, isP3, pal)
  drawAfterImages(e, isEnraged, isP3, pal)
  drawEyeTrails(e, isEnraged, isP3, isVuln, pal)
  drawGothicLanternsLayer(e, bob, fc, isVuln, isEnraged, isP3, "BACK", pal, gr)
  if isVuln then fx.drawRecoveryGliph(e, fc) end
  vg.pop()

  -- Micro-puffs de névoa e poeira no chão ancorados nas lajes (espaço de mundo)
  drawStepPuffs(e, pal, gr)

  -- Destroços do Trono de Ossos Dourados em fade pós-intro (espaço de mundo, fora de scale(facing))
  if e.introThroneDebris and e.introThroneDebris.active then
    throne.drawWorldDebris(e.introThroneDebris, fc, pal, gr)
  end

  -- Palco do Trono ativo (fissuras na remontagem / campo gravitacional elástico quando sentado)
  if throneMode == "REASSEMBLE" then
    local fissGrow = smoothstep(seg(throneProg, 0.02, 0.25))
    local fissAlpha = 1.0 - smoothstep(seg(throneProg, 0.72, 0.96))
    vg.push()
    vg.translate(throneX, throneY)
    throne.drawFloorFissures(fissGrow, fissAlpha, pal, fc)
    vg.pop()
  elseif throneMode == "INTACT" then
    fx.drawThroneGravityField(e, world, fc)
    drawThroneOrbitScythes(e, fc, pal, gr, "BACK")
  end

  -- 4. LAYER 3: Corpo esquelético completo colossal em BODY_SCALE = 1.80
  if throneMode ~= nil then
    local deferFrontArms = (throneMode == "INTACT") and (activePose ~= nil) and (activePose.armLInFront == true and activePose.armRInFront == true)
    if deferFrontArms then activePose._skipFrontArmsInCore = true end

    -- Trono BACK em (throneX, throneY), facing = 1 travado
    vg.push()
    vg.translate(throneX, throneY)
    vg.scale(BODY_SCALE, BODY_SCALE)
    if throneMode == "INTACT" then
      drawPhase3AbyssalFilaments(e, bob, fc, isP3, isVuln, "BACK", pal)
    end
    throne.drawBack(e, fc, throneMode, throneProg, 0.0, pal, gr, false)
    vg.pop()

    -- Corpo + névoa traseira + rig (facing = 1 travado)
    vg.push()
    vg.translate(e.x or 0, e.y or 0)
    vg.scale(BODY_SCALE, BODY_SCALE)
    if pc and morph > 0.05 then
      drawPhaseMorphVeilBurst(bob, morph, fc, targetPhase, pal)
    end
    drawDarkMistLayer(e, bob, fc, isEnraged, isP3, isVuln, "BACK", pal, gr)
    if throneMode ~= "INTACT" then
      drawPhase3AbyssalFilaments(e, bob, fc, isP3, isVuln, "BACK", pal)
    end
    drawRigWithScythes(e, fc, bob, isVuln, isEnraged, isP3, effCollapse, pal, gr, false, activePose)
    vg.pop()

    -- Trono FRONT à frente da pelve/coxas para profundidade 2.5D
    vg.push()
    vg.translate(throneX, throneY)
    vg.scale(BODY_SCALE, BODY_SCALE)
    throne.drawFront(e, fc, throneMode, throneProg, 0.0, pal, gr, false)
    vg.pop()

    -- Braços/mãos frontais repousando SOBRE os crânios dourados do Trono
    if deferFrontArms then
      activePose._skipFrontArmsInCore = false
      vg.push()
      vg.translate(e.x or 0, e.y or 0)
      vg.scale(BODY_SCALE, BODY_SCALE)
      drawSkeletonArms(e, bob, fc, isVuln, isP3, effCollapse, pal, false, activePose, nil)
      vg.pop()
    end

    -- Névoa e filamentos frontais
    vg.push()
    vg.translate(e.x or 0, e.y or 0)
    vg.scale(BODY_SCALE, BODY_SCALE)
    drawDarkMistLayer(e, bob, fc, isEnraged, isP3, isVuln, "FRONT", pal, gr)
    drawPhase3AbyssalFilaments(e, bob, fc, isP3, isVuln, "FRONT", pal)
    vg.pop()
  else
    if activePose then activePose._skipFrontArmsInCore = false end
    vg.push()
    vg.translate(e.x or 0, e.y or 0)
    if (e.facing or 1) == -1 then vg.scale(-1, 1) end
    vg.scale(BODY_SCALE, BODY_SCALE)

    if isAimingBlink then
      vg.mulAlpha(0.65 + sin(fc * 0.3) * 0.25)
    end
    if isHarvest then
      vg.translate(sin(fc * 7.13) * 0.55, cos(fc * 9.37) * 0.55)
    elseif isWindup and e.attackAnim and (e.attackAnim.t or 0) > 0.72 then
      vg.translate(sin(fc * 7.13) * 0.55, cos(fc * 9.37) * 0.55)
    end
    if e.tilt and e.tilt ~= 0 then
      vg.rotate(e.tilt)
    end

    if pc and morph > 0.05 then
      drawPhaseMorphVeilBurst(bob, morph, fc, targetPhase, pal)
    end

    drawDarkMistLayer(e, bob, fc, isEnraged, isP3, isVuln, "BACK", pal, gr)
    drawPhase3AbyssalFilaments(e, bob, fc, isP3, isVuln, "BACK", pal)

    drawRigWithScythes(e, fc, bob, isVuln, isEnraged, isP3, effCollapse, pal, gr, false, activePose)

    drawDarkMistLayer(e, bob, fc, isEnraged, isP3, isVuln, "FRONT", pal, gr)
    drawPhase3AbyssalFilaments(e, bob, fc, isP3, isVuln, "FRONT", pal)

    vg.pop()
  end

  if throneMode == "INTACT" then
    drawThroneOrbitScythes(e, fc, pal, gr, "FRONT")
  end

  -- 5. LAYER 2 (FRONT): Lanternas na frente do corpo (abaixo do crânio via LANTERN_ORBIT_Y)
  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  drawGothicLanternsLayer(e, bob, fc, isVuln, isEnraged, isP3, "FRONT", pal, gr)
  vg.pop()

  vg.pop()
end

-- ============================================================================
-- 14. Auto-teste Headless Zero-GC (Fase 3 — Esqueleto Completo & Grip Overlay)
-- ============================================================================
function M.runPhase2UnitTest()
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
    assert(type(M.BODY_PARTS) == "table" and type(M.BODY_PARTS.drawBodyCore) == "function", "BODY_PARTS missing")
    assert(type(M.BODY_PARTS.cloakBack) == "function" and type(M.BODY_PARTS.legs) == "function", "BODY_PARTS legs/cloakBack missing")
    assert(type(M.BODY_PARTS.pelvisSpine) == "function" and type(M.BODY_PARTS.ribcage) == "function", "BODY_PARTS pelvis/ribcage missing")
    assert(type(M.BODY_PARTS.cloakShoulders) == "function" and type(M.BODY_PARTS.arms) == "function", "BODY_PARTS shoulders/arms missing")
    assert(type(M.BODY_PARTS.head) == "function" and type(M.BODY_PARTS.wings) == "function" and type(M.BODY_PARTS.halo) == "function", "BODY_PARTS incomplete")

    testC = lg.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    lg.setCanvas({ testC, stencil = true })

    vg.setShadow = function(...)
      shadowCalls = shadowCalls + 1
      return origSetShadow(...)
    end

    local mock = {
      x = 128, y = 120, radius = 64, facing = 1,
      actionState = "IDLE",
      scytheAngle = 0, jawDrop = 0, clothWavePhase = 0.35,
      tilt = 0.04, headTilt = 0.02, floatBob = 0.0,
      walkPhase = 0, moveSpeedNorm = 0, collapseProgress = 0.0,
      lanterns = {
        { active = true, angle = 0.2, dist = LANTERN_ORBIT_DIST, radius = 16, hp = 3000, maxHp = 4000, isTargetable = false },
        { active = true, angle = 2.3, dist = LANTERN_ORBIT_DIST, radius = 16, hp = 2500, maxHp = 4000, isTargetable = true },
        { active = true, angle = 4.4, dist = LANTERN_ORBIT_DIST, radius = 16, hp = 4000, maxHp = 4000, isTargetable = true },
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
    local introProgs = { 0.12, 0.34, 0.56, 0.77, 0.96 }
    for i = 1, #introProgs do
      mock.introTimer = INTRO_DURATION * (1 - introProgs[i])
      vg.reset(); vg.setAlpha(0.75)
      M.draw(mock, 40 + i * 10, nil)
      assert(abs(vg.getAlpha() - 0.75) < 1e-4, "vg alpha leaked in SPAWN_INTRO act " .. i)
    end
    assert(shadowCalls == 0, "Expected shadowCalls=0 in skeleton renderer smoke, got " .. tostring(shadowCalls))

    -- Zero-GC & Convexidade estrita no drawBodyCore + evalGlidePose + stepPuffs + grip overlay
    -- (4 paletas + levitação espectral P1/P2/P3/Desarmado + facing ±1 + shadow pass)
    mock.actionState = "CHASE"
    mock.stepPuffs = {
      { active = true, x = 112, y = 195, life = 16, maxLife = 22, side = -1, scale = 1.0, dark = false },
      { active = true, x = 148, y = 196, life = 10, maxLife = 22, side =  1, scale = 1.15, dark = true },
    }
    local function runCoreStep(f)
      local m = f % 6
      local isV = (m == 3)
      local isE = (m == 1 or m == 2)
      local isP = (m == 2)
      local isSh = (m == 4)
      local isUn = (m == 5)
      local pal, gr = selectPalette(isV, isE, isP)
      local cp = isV and 0.35 or 0.0
      local walkP = ((f * 0.14) % TAU)
      local walkAmp = (m == 0) and 0.0 or 1.0
      mock.facing = (f % 2 == 0) and -1 or 1
      mock.hasDualScythes = isP
      mock.isPhase3 = isP
      mock.isEnraged = isE
      mock.isVulnerable = isV
      mock.isUnarmed = isUn
      mock.walkPhase = walkP
      mock.moveSpeedNorm = walkAmp
      mock.walkFwdNorm = (m == 5) and 0.25 or 1.0
      mock.walkVertNorm = (m == 5) and 0.9 or 0.0
      mock.collapseProgress = cp
      mock.tilt = 0
      mock.jawDrop = isV and 0.15 or (0.0 + max(0, sin(f * 0.13)) * 0.25)
      mock.clothWavePhase = (f * 0.025) % 1
      local wp = (not isV) and evalGlidePose(mock, f, isV, isE, isP, cp) or nil
      vg.reset()
      if not isSh then
        drawStepPuffs(mock, pal, gr)
      end
      vg.push()
      vg.translate(128, 120)
      if mock.facing == -1 then vg.scale(-1, 1) end
      if not isSh then
        drawDarkMistLayer(mock, 0, f, isE, isP, isV, "BACK", pal, gr)
        drawPhase3AbyssalFilaments(mock, 0, f, isP, isV, "BACK", pal)
      end
      drawBodyCore(mock, f, 0, isV, isE, isP, cp, pal, gr, isSh, nil, wp)
      if isUn and not isSh then
        scythe.drawUnarmedSoulFlames(mock, 0, f, wp)
      elseif not isUn then
        scythe.drawGripHandOverlay(mock, 0, isP, cp, false, f, pal, isSh, wp)
        if isP then
          scythe.drawGripHandOverlay(mock, 0, true, cp, true, f, pal, isSh, wp)
        end
      end
      if not isSh then
        drawDarkMistLayer(mock, 0, f, isE, isP, isV, "FRONT", pal, gr)
        drawPhase3AbyssalFilaments(mock, 0, f, isP, isV, "FRONT", pal)
      end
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
    assert(triCalls == 0, "Expected tri=0 in drawBodyCore + walkPose + grip overlay, got " .. tostring(triCalls))
    assert(shadowCalls == 0, "Expected shadow=0 in drawBodyCore + walkPose + grip overlay, got " .. tostring(shadowCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
  love.math.triangulate = origTri
  vg.setShadow = origSetShadow
  lg.setCanvas(prevC)
  if testC then testC:release() end

  if not ok then
    print("[UNIT BOSS4 FASE2 ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 FASE2 ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d smoke=P1/P2/P3/Vuln/Shadow/Intro5", deltaKb, triCalls, shadowCalls))
  return true
end

-- ============================================================================
-- 15. Auto-teste Headless Zero-GC (Fase 4 — Lanternas Z-Sort & Clones)
-- ============================================================================
function M.runPhase4UnitTest()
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
    assert(type(M.BODY_PARTS.lanternsLayer) == "function", "BODY_PARTS.lanternsLayer missing")
    testC = lg.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    lg.setCanvas({ testC, stencil = true })

    vg.setShadow = function(...)
      shadowCalls = shadowCalls + 1
      return origSetShadow(...)
    end

    local mock = {
      x = 128, y = 140, radius = 64, facing = 1,
      actionState = "IDLE",
      scytheAngle = 0, jawDrop = 0, clothWavePhase = 0.35,
      tilt = 0.04, headTilt = 0.02, floatBob = 0.0,
      walkPhase = 0, moveSpeedNorm = 0, collapseProgress = 0.0,
      lanterns = {
        { active = true, angle = -1.2, dist = LANTERN_ORBIT_DIST, radius = 16, hp = 3000, maxHp = 4000, isTargetable = false, hitFlash = 0, sway = 1.2, flickerPhase = 0.5 },
        { active = true, angle =  0.8, dist = LANTERN_ORBIT_DIST, radius = 16, hp = 2600, maxHp = 4000, isTargetable = true,  hitFlash = 0, sway = -1.0, flickerPhase = 2.1 },
        { active = true, angle =  2.3, dist = LANTERN_ORBIT_DIST, radius = 16, hp = 4000, maxHp = 4000, isTargetable = true,  hitFlash = 2, sway = 0.8, flickerPhase = 4.2 },
        { active = true, angle = -2.4, dist = LANTERN_ORBIT_DIST, radius = 16, hp = 1800, maxHp = 4000, isTargetable = false, hitFlash = 0, sway = 0.2, flickerPhase = 5.1 },
      },
      triadClones = {
        { x = 90,  y = 140, slashAngle = 0.35,  alpha = 0.85, slashed = false },
        { x = 168, y = 140, slashAngle = 2.75,  alpha = 0.65, slashed = true  },
      },
      ghostTrail = {}, afterImages = {}, eyeTrails = {}, soulWells = {}, soulShards = {}, veilCleaves = {},
    }

    -- Smoke: lanternas BACK/FRONT em P1/P2/P3/Vuln + clones P1/P2/P3
    local states = {
      { isVuln = false, isEnraged = false, isP3 = false },
      { isVuln = false, isEnraged = true,  isP3 = false },
      { isVuln = false, isEnraged = true,  isP3 = true  },
      { isVuln = true,  isEnraged = false, isP3 = false },
    }
    for i = 1, #states do
      local st = states[i]
      local pal, gr = selectPalette(st.isVuln, st.isEnraged, st.isP3)
      vg.reset(); vg.push(); vg.translate(128, 140)
      drawGothicLanternsLayer(mock, 0, 30 + i * 7, st.isVuln, st.isEnraged, st.isP3, "BACK", pal, gr)
      drawGothicLanternsLayer(mock, 0, 30 + i * 7, st.isVuln, st.isEnraged, st.isP3, "FRONT", pal, gr)
      vg.pop()
      if not st.isVuln then
        vg.reset()
        drawTriadClones(mock, 30 + i * 7, st.isEnraged, st.isP3)
      end
    end
    assert(shadowCalls == 0, "Expected shadowCalls=0 in Phase 4 lanterns/clones, got " .. tostring(shadowCalls))

    -- Zero-GC & Convexidade estrita (lanternas BACK+FRONT + hitFlash + targetable + clones)
    local function runStep(f)
      local m = f % 4
      local isV = (m == 3)
      local isE = (m == 1 or m == 2)
      local isP = (m == 2)
      local pal, gr = selectPalette(isV, isE, isP)
      for li = 1, 4 do
        mock.lanterns[li].angle = mock.lanterns[li].angle + 0.04
        mock.lanterns[li].hitFlash = (f % 11 == 0 and li == 3) and 2 or 0
        mock.lanterns[li].hp = 1200 + ((f * 50) % 2800)
      end
      vg.reset(); vg.push(); vg.translate(128, 140)
      drawGothicLanternsLayer(mock, 0, f, isV, isE, isP, "BACK", pal, gr)
      drawGothicLanternsLayer(mock, 0, f, isV, isE, isP, "FRONT", pal, gr)
      vg.pop()
      if not isV then
        vg.reset()
        drawTriadClones(mock, f, isE, isP)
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
    assert(triCalls == 0, "Expected tri=0 in Phase 4 lanterns/clones, got " .. tostring(triCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
  love.math.triangulate = origTri
  vg.setShadow = origSetShadow
  lg.setCanvas(prevC)
  if testC then testC:release() end

  if not ok then
    print("[UNIT BOSS4 FASE4 ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 FASE4 ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d smoke=LanternsZSort/HP/Clones", deltaKb, triCalls, shadowCalls))
  return true
end

return M
