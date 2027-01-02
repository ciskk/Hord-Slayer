-- love-app/src/render/bosses/supremeReaperAttacks.lua
-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Coreografia Articulada de Ataques com Foice (15 habilidades + Purgatory Cleave + Parricide +
-- Clones da Tríade + Transições P2/P3 + Rastros Analíticos & Impacto de Pomo).
-- 100% Zero-GC, estritamente convexo (tri = 0), zero vg.setShadow, zero vg.setLineDash.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.supremeReaperMaterials")
local scythe = require("src.render.bosses.supremeReaperScythe")
local throne = require("src.render.bosses.supremeReaperThrone")

local M = {}

local IS_THRONE_SKILL = {
  THRONE_IDLE = true,
  THRONE_DUAL_SWEEP = true,
  THRONE_SCISSOR_GUILLOTINE = true,
  THRONE_WELL_RING = true,
  THRONE_ORBIT_SCYTHES = true,
}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local abs = math.abs
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local seg = mats.seg
local tracePolyN = mats.tracePolyN
local selectPalette = mats.selectPalette

local POLY_QUAD = mats.POLY.QUAD

local MAX_ARM_REACH = 29.5
local SHOULDER_LX = -15.8
local SHOULDER_LY = -16.5
local SHOULDER_RX =  15.5
local SHOULDER_RY = -16.5
local REST_ROT = scythe.BASE_REST_ROT
local REST_RX = mats.SCYTHE_PIVOT_X
local REST_RY = mats.SCYTHE_PIVOT_Y
local DUAL_RX = mats.DUAL_SCYTHE_PIVOT_X
local DUAL_RY = mats.DUAL_SCYTHE_PIVOT_Y
local DUAL_SCALE = 0.86
local GROUND_LOCAL_Y = mats.FOOT_LOCAL_Y -- 74.0

local BODY_PARTS = nil
function M.bindParts(parts)
  BODY_PARTS = parts
end

-- ============================================================================
-- 1. Buffers Scratch Pré-Alocados (100% Zero-GC)
-- ============================================================================
local function makePoseTable()
  return {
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
    armRMode = "GRIP", armRX =  28.0, armRY = -14.0, armRRot = REST_ROT, armRBend = 1, armRDir = 1, armRScale = 1.0, armRInFront = false,
    scytheRGripX = REST_RX, scytheRGripY = REST_RY, scytheRGripRot = REST_ROT,
    scytheLGripX = nil, scytheLGripY = nil, scytheLGripRot = nil,
    headDetached = false, headX = 0.0, headY = 0.0, headTilt = 0.0, skullTilt = 0.0,
    jawDrop = 0.0, hoodAlpha = 1.0, skullAlpha = 1.0,

    -- Campos estendidos de foice livre & 2 mãos
    useFreeScythe = true,
    freeFloatScythes = false,
    _isThronePose = false,
    twoHandGrip = false,
    scytheRVisible = true,
    scytheRX = REST_RX, scytheRY = REST_RY, scytheRRot = REST_ROT, scytheRScale = 1.0,
    scytheRFlipX = false, scytheRBehindBody = false, scytheREmbedded = false,
    scytheRHandShaftY = 0.0,
    handRGripX = REST_RX, handRGripY = REST_RY, handRGripRot = REST_ROT,
    handLGripX = 0.0, handLGripY = 0.0, handLGripRot = 0.0,
    scytheLVisible = false,
    scytheLX = -DUAL_RX, scytheLY = DUAL_RY, scytheLRot = -0.16, scytheLScale = DUAL_SCALE,
    scytheLFlipX = false, scytheLBehindBody = false, scytheLEmbedded = false,
    scytheLHandShaftY = 0.0,
    slashRAlpha = 0.0, slashRKind = "CRIMSON", slashRWidth = 1.0,
    slashLAlpha = 0.0, slashLKind = "CRIMSON", slashLWidth = 1.0,
    slamImpactU = 0.0, slamX = 0.0, slamY = GROUND_LOCAL_Y, slamKind = "CYAN",
    tetherTipX = nil, tetherTipY = nil,
  }
end

local ATTACK_POSE_SCRATCH = makePoseTable()
local CLONE_POSE_SCRATCH = makePoseTable()
local TRAIL_POSE_SCRATCH = makePoseTable()

local SLASH_MAX_Q = 16
local SLASH_PTS_R = {
  0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0,
  0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0,
  0,0,
}
local SLASH_PTS_L = {
  0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0,
  0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0,
  0,0,
}
local SLASH_NX = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local SLASH_NY = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }

-- Estado sintético reutilizável para amostragem de rastro (Zero-GC)
local TRAIL_ANIM_SCRATCH = {
  active = true, skill = nil, phase = "NONE", t = 0, elapsed = 0, duration = 1,
  step = 1, aimLocal = 0, spinAngle = 0, spinSpeed = 0, pulseTimer = 0, pulseDur = 18, blend = 1,
}

local function resetPose(p)
  p.shadowAlpha = 1.0; p.shadowOffsetX = 0.0; p.shadowScaleX = 1.0
  p.pelvisX = 0.0; p.pelvisY = 0.0; p.pelvisRot = 0.0; p.pelvisAlpha = 1.0
  p.spineAlpha = 1.0; p.legsAlpha = 1.0
  p.useLegIK = true
  p.footLX = -9.2; p.footLY = 60.0; p.footLRot = 0.0; p.kneeBendL = -1; p.footLDepth = 0.0; p.footLLiftFrac = 0.0
  p.footRX =  9.2; p.footRY = 60.0; p.footRRot = 0.0; p.kneeBendR = -1; p.footRDepth = 0.0; p.footRLiftFrac = 0.0
  for i = 1, 4 do
    p.vertDX[i] = 0.0
    p.vertDY[i] = 0.0
    p.vertAlpha[i] = 1.0
  end
  p.torsoX = 0.0; p.torsoY = 0.0; p.torsoLean = 0.0; p.torsoAlpha = 1.0
  p.cloakAlpha = 1.0; p.cloakLift = 0.0; p.cloakDragX = 0.0
  p.shawlAlpha = 1.0; p.shawlLift = 0.0
  p.armsAlpha = 1.0
  p.armLMode = "OPEN"; p.armLX = -24.2; p.armLY = 12.5; p.armLRot = 0.0; p.armLBend = 1; p.armLDir = -1; p.armLScale = 1.0; p.armLInFront = false
  p.armRMode = "GRIP"; p.armRX = REST_RX; p.armRY = REST_RY; p.armRRot = REST_ROT; p.armRBend = 1; p.armRDir = 1; p.armRScale = 1.0; p.armRInFront = false
  p.scytheRGripX = REST_RX; p.scytheRGripY = REST_RY; p.scytheRGripRot = REST_ROT
  p.scytheLGripX = nil; p.scytheLGripY = nil; p.scytheLGripRot = nil
  p.headDetached = false; p.headX = 0.0; p.headY = 0.0; p.headTilt = 0.0; p.skullTilt = 0.0
  p.jawDrop = 0.0; p.hoodAlpha = 1.0; p.skullAlpha = 1.0

  p.useFreeScythe = true
  p.freeFloatScythes = false
  p._isThronePose = false
  p.twoHandGrip = false
  p.scytheRVisible = true
  p.scytheRX = REST_RX; p.scytheRY = REST_RY; p.scytheRRot = REST_ROT; p.scytheRScale = 1.0
  p.scytheRFlipX = false; p.scytheRBehindBody = false; p.scytheREmbedded = false
  p.scytheRHandShaftY = 0.0
  p.handRGripX = REST_RX; p.handRGripY = REST_RY; p.handRGripRot = REST_ROT
  p.handLGripX = 0.0; p.handLGripY = 0.0; p.handLGripRot = 0.0
  p.scytheLVisible = false
  p.scytheLX = -DUAL_RX; p.scytheLY = DUAL_RY; p.scytheLRot = -0.16; p.scytheLScale = DUAL_SCALE
  p.scytheLFlipX = false; p.scytheLBehindBody = false; p.scytheLEmbedded = false
  p.scytheLHandShaftY = 0.0
  p.slashRAlpha = 0.0; p.slashRKind = "CRIMSON"; p.slashRWidth = 1.0
  p.slashLAlpha = 0.0; p.slashLKind = "CRIMSON"; p.slashLWidth = 1.0
  p.slamImpactU = 0.0; p.slamX = 0.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = "CYAN"
  p.tetherTipX = nil; p.tetherTipY = nil
end

local function easeOutCubic(t)
  local inv = 1.0 - clamp01(t)
  return 1.0 - inv * inv * inv
end

local function easeInCubic(t)
  local c = clamp01(t)
  return c * c * c
end

local function easeInOutQuad(t)
  local c = clamp01(t)
  if c < 0.5 then return 2.0 * c * c end
  local f = -2.0 * c + 2.0
  return 1.0 - (f * f) * 0.5
end

local function transformTorso(lx, ly, p, bob, cp)
  if BODY_PARTS and BODY_PARTS.transformTorsoPoint then
    return BODY_PARTS.transformTorsoPoint(lx, ly, p, bob, cp)
  end
  local uY = (bob or 0) + (cp or 0) * 10.0
  return lx + (p.pelvisX or 0) + (p.torsoX or 0), ly + uY + (p.pelvisY or 0) + (p.torsoY or 0)
end

-- ============================================================================
-- 2. Acoplamento Seguro de Mãos na Haste (Zero Descolamento de IK)
-- ============================================================================
local function bindScytheHandsToPose(p, sx, sy, rot, scale, flipX, handRShaftY, useTwoHands, handLShaftY, bob, cp)
  local sc = scale or 1.0
  local rY = handRShaftY or 0.0
  local shRX, shRY = transformTorso(SHOULDER_RX, SHOULDER_RY, p, bob, cp)
  local gxR, gyR = scythe.getShaftPoint(sx, sy, rot, sc, rY)
  local dxR, dyR = gxR - shRX, gyR - shRY
  local dR = sqrt(dxR * dxR + dyR * dyR)
  if dR > MAX_ARM_REACH and dR > 1e-4 then
    local k = (dR - MAX_ARM_REACH) / dR
    sx = sx - dxR * k
    sy = sy - dyR * k
    gxR, gyR = scythe.getShaftPoint(sx, sy, rot, sc, rY)
  end

  p.scytheRVisible = true
  p.scytheRX = sx
  p.scytheRY = sy
  p.scytheRRot = rot
  p.scytheRScale = sc
  p.scytheRFlipX = (flipX == true)
  p.scytheRHandShaftY = rY

  p.armRMode = "GRIP"
  p.armRX = gxR
  p.armRY = gyR
  p.armRRot = rot
  p.handRGripX = gxR
  p.handRGripY = gyR
  p.handRGripRot = rot
  p.scytheRGripX = gxR
  p.scytheRGripY = gyR
  p.scytheRGripRot = rot

  if useTwoHands then
    local shLX, shLY = transformTorso(SHOULDER_LX, SHOULDER_LY, p, bob, cp)
    local lY = handLShaftY or (rY - 14.0)
    local gxL, gyL = scythe.getShaftPoint(sx, sy, rot, sc, lY)
    local dxL, dyL = gxL - shLX, gyL - shLY
    local dL = sqrt(dxL * dxL + dyL * dyL)
    if dL > MAX_ARM_REACH then
      -- Projeta o ombro esquerdo na direção da haste para achar o ponto mais próximo alcançável
      local dirX, dirY = -sin(rot), cos(rot)
      local ox, oy = shLX - sx, shLY - sy
      local proj = ox * dirX + oy * dirY
      local perpX, perpY = ox - dirX * proj, oy - dirY * proj
      local perpD2 = perpX * perpX + perpY * perpY
      if perpD2 < (MAX_ARM_REACH * MAX_ARM_REACH) then
        local span = sqrt(MAX_ARM_REACH * MAX_ARM_REACH - perpD2)
        local cand1 = (proj + span) / sc
        local cand2 = (proj - span) / sc
        local best = (abs(cand1 - lY) <= abs(cand2 - lY)) and cand1 or cand2
        -- Garante que não ultrapassa a haste nem cola na mão direita
        if best < -60.0 then best = -60.0 elseif best > 46.0 then best = 46.0 end
        gxL, gyL = scythe.getShaftPoint(sx, sy, rot, sc, best)
        dxL, dyL = gxL - shLX, gyL - shLY
        dL = sqrt(dxL * dxL + dyL * dyL)
        lY = best
      end
    end
    if dL <= MAX_ARM_REACH + 1.2 then
      p.twoHandGrip = true
      p.armLMode = "GRIP"
      p.armLInFront = true
      p.armLBend = -1
      p.armLX = gxL
      p.armLY = gyL
      p.armLRot = rot
      p.handLGripX = gxL
      p.handLGripY = gyL
      p.handLGripRot = rot
      p.scytheLGripX = gxL
      p.scytheLGripY = gyL
      p.scytheLGripRot = rot
    else
      -- Libera suavemente a mão esquerda se o arco abrir demais
      p.twoHandGrip = false
      p.armLInFront = false
      p.armLMode = "OPEN"
      p.armLX = shLX - 10.0
      p.armLY = shLY + 16.0
      p.armLRot = -0.35
      p.armLBend = 1
    end
  else
    p.twoHandGrip = false
    p.armLInFront = false
  end
end

local function bindOffhandScytheToPose(p, sx, sy, rot, scale, flipX, handLShaftY, bob, cp)
  local sc = scale or DUAL_SCALE
  local lY = handLShaftY or 0.0
  local shLX, shLY = transformTorso(SHOULDER_LX, SHOULDER_LY, p, bob, cp)
  local gxL, gyL = scythe.getShaftPoint(sx, sy, rot, sc, lY)
  local dxL, dyL = gxL - shLX, gyL - shLY
  local dL = sqrt(dxL * dxL + dyL * dyL)
  if dL > MAX_ARM_REACH and dL > 1e-4 then
    local k = (dL - MAX_ARM_REACH) / dL
    sx = sx - dxL * k
    sy = sy - dyL * k
    gxL, gyL = scythe.getShaftPoint(sx, sy, rot, sc, lY)
  end

  p.scytheLVisible = true
  p.scytheLX = sx
  p.scytheLY = sy
  p.scytheLRot = rot
  p.scytheLScale = sc
  p.scytheLFlipX = (flipX == true)
  p.scytheLHandShaftY = lY

  p.twoHandGrip = false
  p.armLInFront = false
  p.armLMode = "GRIP"
  p.armLX = gxL
  p.armLY = gyL
  p.armLRot = rot
  p.handLGripX = gxL
  p.handLGripY = gyL
  p.handLGripRot = rot
  p.scytheLGripX = gxL
  p.scytheLGripY = gyL
  p.scytheLGripRot = rot
end

-- ============================================================================
-- 3. Coreografias das 15 Habilidades + Transições (Pura e Zero-GC)
-- ============================================================================
local function evalSkillState(skill, phase, t, step, aimLocal, isP3, isEnraged, fc, anim, p, isUnarmed, bob, cp)
  resetPose(p)
  t = clamp01(t or 0)
  step = step or 1
  local useDual = (isP3 == true) and not isUnarmed
  local pulseU = 0.0
  if anim and (anim.pulseTimer or 0) > 0 and (anim.pulseDur or 0) > 0 then
    pulseU = clamp01(anim.pulseTimer / anim.pulseDur)
  end
  local slashCol = (isEnraged or isP3) and "CRIMSON" or "CYAN"

  local sx, sy, srot, sFlip = REST_RX, REST_RY, REST_ROT, false
  local sScale = useDual and DUAL_SCALE or 1.0
  local handRY = 0.0
  local twoHand = false
  local handLY = -16.0
  local lSx, lSy, lRot, lFlip = -DUAL_RX, DUAL_RY, -0.16, false
  local lHandY = 0.0

  local openLeft = false
  local oLX, oLY, oLRot = -24.2, 12.5, 0.0

  if skill == "DOUBLE_CLEAVE" then
    if not useDual then
      twoHand = true
      handRY = -10.0
      handLY = 16.0
      if step == 1 then
        if phase == "WINDUP" then
          local u = smoothstep(t)
          p.footLX = lerp(-9.2, -15.5, u); p.footRX = lerp(9.2, 14.0, u)
          p.pelvisX = lerp(0, -4.5, u); p.pelvisY = lerp(0, 2.5, u); p.pelvisRot = lerp(0, -0.06, u)
          p.torsoLean = lerp(0, -0.18, u); p.torsoX = lerp(0, -1.5, u)
          p.headTilt = lerp(0, 0.14, u); p.jawDrop = u * 0.16
          p.cloakDragX = lerp(0, 3.0, u); p.cloakLift = u * 3.0; p.shawlLift = u * 2.5
          sFlip = true
          sx = lerp(24.0, 12.0, u); sy = lerp(-14.0, -30.0, u)
          srot = lerp(-0.30, -1.32, u)
          p.scytheRBehindBody = (u > 0.62)
        elseif phase == "STRIKE" then
          local u = easeInOutQuad(t)
          p.footLX = lerp(-15.5, -13.0, u); p.footRX = lerp(14.0, 17.5, u)
          p.pelvisX = lerp(-4.5, 4.5, u); p.pelvisY = lerp(2.5, 4.2, u); p.pelvisRot = lerp(-0.06, 0.08, u)
          p.torsoLean = lerp(-0.18, 0.24, u); p.torsoX = lerp(-1.5, 2.2, u)
          p.headTilt = lerp(0.14, -0.12, u); p.jawDrop = sin(t * PI) * 0.36
          p.cloakDragX = -7.0 * u; p.cloakLift = sin(t * PI) * 6.5; p.shawlLift = sin(t * PI) * 4.5
          sFlip = true
          sx = lerp(12.0, 20.0, u); sy = lerp(-30.0, 0.0, u)
          srot = lerp(-1.32, 1.38, u)
          p.slashRAlpha = sin(t * PI)
          p.slashRKind = "CRIMSON"
          p.slashRWidth = 1.48
        else
          -- RECOVER
          local u = smoothstep(t)
          p.pelvisX = lerp(4.5, 0, u); p.pelvisY = lerp(4.2, 0, u)
          p.torsoLean = lerp(0.24, 0, u)
          sFlip = true
          sx = lerp(20.0, REST_RX, u); sy = lerp(0.0, REST_RY, u)
          srot = lerp(1.38, REST_ROT, u)
          twoHand = (u < 0.65)
        end
      else
        -- Step 2: Backhand ascendente reverso (fio côncavo em +Y com outwardFlip=false, rot diminuindo)
        if phase == "WINDUP" then
          local u = smoothstep(t)
          p.footLX = lerp(-13.0, -16.0, u); p.footRX = lerp(17.5, 16.0, u)
          p.pelvisX = lerp(5.5, 2.0, u); p.pelvisY = lerp(5.2, 6.2, u)
          p.torsoLean = lerp(0.26, 0.22, u); p.jawDrop = 0.14
          p.cloakDragX = lerp(-7.0, 2.5, u); p.cloakLift = sin(u * PI) * 3.0
          sFlip = false
          sx = lerp(26.0, 22.0, u); sy = lerp(10.0, 20.0, u)
          srot = lerp(3.30, 3.55, u)
          handRY = 8.0; handLY = -12.0
        elseif phase == "STRIKE" then
          local u = easeOutCubic(t)
          p.footLX = lerp(-16.0, -13.5, u); p.footRX = lerp(16.0, 14.5, u)
          p.pelvisX = lerp(2.0, 4.0, u); p.pelvisY = lerp(6.2, -1.2, u)
          p.torsoLean = lerp(0.22, -0.16, u); p.headTilt = lerp(-0.10, 0.10, u)
          p.jawDrop = 0.30 * sin(t * PI)
          p.cloakDragX = -8.0 * u; p.cloakLift = sin(t * PI) * 8.0; p.shawlLift = sin(t * PI) * 5.0
          sFlip = false
          sx = lerp(22.0, 26.0, u); sy = lerp(20.0, -26.0, u)
          srot = lerp(3.55, 0.72, u)
          handRY = 8.0; handLY = -14.0
          p.slashRAlpha = sin(t * PI)
          p.slashRKind = isEnraged and "CRIMSON" or "CRIMSON"
          p.slashRWidth = 1.42
        else
          local u = smoothstep(t)
          p.pelvisX = lerp(4.0, 0, u); p.pelvisY = lerp(-1.2, 0, u)
          p.torsoLean = lerp(-0.16, 0, u)
          sFlip = false
          sx = lerp(26.0, REST_RX, u); sy = lerp(-26.0, REST_RY, u)
          srot = lerp(0.72, REST_ROT, u)
          twoHand = (u < 0.55)
          handRY = lerp(8.0, 0.0, u)
        end
      end
    else
      -- P3 Dual Scythes: direita desce -> esquerda arma -> tesoura X
      if step == 1 then
        if phase == "WINDUP" then
          local u = smoothstep(t)
          p.footLX = lerp(-9.2, -16.0, u); p.footRX = lerp(9.2, 16.0, u)
          p.pelvisY = lerp(0, 3.0, u); p.torsoLean = lerp(0, -0.14, u); p.jawDrop = u * 0.20
          sFlip = true; sx = lerp(DUAL_RX, 20.0, u); sy = lerp(DUAL_RY, -28.0, u); srot = lerp(0.16, -1.25, u)
          lFlip = false; lSx = lerp(-DUAL_RX, -24.0, u); lSy = lerp(DUAL_RY, -20.0, u); lRot = lerp(-0.16, 1.15, u)
        elseif phase == "STRIKE" then
          local u = easeOutCubic(t)
          p.footLX = -15.5; p.footRX = 17.5
          p.pelvisX = lerp(-2.0, 5.5, u); p.pelvisY = lerp(3.0, 4.5, u)
          p.torsoLean = lerp(-0.14, 0.24, u); p.jawDrop = sin(t * PI) * 0.38
          p.cloakDragX = -8.5 * u; p.cloakLift = sin(t * PI) * 7.5
          sFlip = true; sx = lerp(20.0, 30.0, u); sy = lerp(-28.0, 12.0, u); srot = lerp(-1.25, 1.25, u)
          lFlip = false; lSx = lerp(-24.0, -28.0, u); lSy = lerp(-20.0, -14.0, u); lRot = lerp(1.15, 0.95, u)
          p.slashRAlpha = sin(t * PI); p.slashRKind = "CRIMSON"; p.slashRWidth = 1.32
        else
          local u = smoothstep(t)
          p.torsoLean = lerp(0.24, 0, u)
          sFlip = true; sx = lerp(30.0, DUAL_RX, u); sy = lerp(12.0, DUAL_RY, u); srot = lerp(1.25, 0.16, u)
          lFlip = false; lSx = lerp(-28.0, -DUAL_RX, u); lSy = lerp(-14.0, DUAL_RY, u); lRot = lerp(0.95, -0.16, u)
        end
      else
        -- Step 2: Tesoura X cruzada com ambas cortando simultaneamente!
        if phase == "WINDUP" then
          local u = smoothstep(t)
          p.footLX = -16.5; p.footRX = 16.5
          p.pelvisY = lerp(4.5, 2.5, u); p.torsoLean = lerp(0.24, -0.12, u); p.jawDrop = 0.22
          sFlip = false; sx = lerp(30.0, 26.0, u); sy = lerp(12.0, 18.0, u); srot = lerp(1.25, 3.25, u)
          lFlip = false; lSx = lerp(-28.0, -20.0, u); lSy = lerp(-14.0, -28.0, u); lRot = lerp(0.95, 1.32, u)
        elseif phase == "STRIKE" then
          local u = easeInOutQuad(t)
          p.footLX = -16.0; p.footRX = 18.0
          p.pelvisX = lerp(0, 6.0, u); p.pelvisY = lerp(2.5, 4.0, u)
          p.torsoLean = lerp(-0.12, 0.22, u); p.jawDrop = sin(t * PI) * 0.44
          p.cloakDragX = -9.5 * u; p.cloakLift = sin(t * PI) * 9.0
          sFlip = false; sx = lerp(26.0, 28.0, u); sy = lerp(18.0, -20.0, u); srot = lerp(3.25, 0.80, u)
          lFlip = false; lSx = lerp(-20.0, -26.0, u); lSy = lerp(-28.0, 14.0, u); lRot = lerp(1.32, -1.25, u)
          p.slashRAlpha = sin(t * PI); p.slashRKind = "CRIMSON"; p.slashRWidth = 1.48
          p.slashLAlpha = sin(t * PI); p.slashLKind = "CRIMSON"; p.slashLWidth = 1.48
        else
          local u = smoothstep(t)
          p.pelvisX = lerp(6.0, 0, u); p.pelvisY = lerp(4.0, 0, u); p.torsoLean = lerp(0.22, 0, u)
          sFlip = true; sx = lerp(28.0, DUAL_RX, u); sy = lerp(-20.0, DUAL_RY, u); srot = lerp(0.80, 0.16, u)
          lFlip = false; lSx = lerp(-26.0, -DUAL_RX, u); lSy = lerp(14.0, DUAL_RY, u); lRot = lerp(-1.25, -0.16, u)
        end
      end
    end

  elseif skill == "PHANTOM_BLINK" then
    if phase == "WINDUP" then
      local u = (step == 2) and 1.0 or smoothstep(t)
      p.footLX = lerp(-9.2, -16.5, u); p.footRX = lerp(9.2, 13.5, u)
      p.pelvisX = lerp(0, -4.0, u); p.pelvisY = lerp(0, 9.5, u)
      p.torsoLean = lerp(0, 0.30, u); p.headTilt = lerp(0, -0.16, u)
      p.jawDrop = (step == 2) and (0.14 + 0.08 * t) or (u * 0.10)
      p.cloakDragX = -5.5 * u; p.cloakLift = 3.5 * u
      sFlip = true; sx = lerp(REST_RX, 14.0, u); sy = lerp(REST_RY, 8.0, u); srot = lerp(REST_ROT, -1.42, u)
      p.scytheRBehindBody = (u > 0.45)
      if useDual then
        lFlip = false; lSx = lerp(-DUAL_RX, -18.0, u); lSy = lerp(DUAL_RY, 6.0, u); lRot = lerp(-0.16, 1.38, u)
        p.scytheLBehindBody = (u > 0.45)
      else
        twoHand = (u > 0.3); handRY = 8.0; handLY = -12.0
      end
    elseif phase == "STRIKE" then
      local u = easeOutCubic(t)
      p.footLX = -15.5; p.footRX = 18.0
      p.pelvisX = lerp(-4.0, 6.5, u); p.pelvisY = lerp(9.5, 4.0, u)
      p.torsoLean = lerp(0.30, -0.06, u); p.headTilt = lerp(-0.16, 0.06, u)
      p.jawDrop = sin(t * PI) * 0.34
      p.cloakDragX = -10.5 * u; p.cloakLift = sin(t * PI) * 8.0
      sFlip = true; sx = lerp(14.0, 32.0, u); sy = lerp(8.0, -2.0, u); srot = lerp(-1.42, 1.48, u)
      p.slashRAlpha = sin(t * PI); p.slashRKind = slashCol; p.slashRWidth = 1.40
      if useDual then
        lFlip = false; lSx = lerp(-18.0, -30.0, u); lSy = lerp(6.0, -4.0, u); lRot = lerp(1.38, -1.44, u)
        p.slashLAlpha = sin(t * PI); p.slashLKind = "CRIMSON"; p.slashLWidth = 1.30
      else
        twoHand = true; handRY = 6.0; handLY = -12.0
      end
    else
      local u = smoothstep(t)
      p.pelvisX = lerp(6.5, 0, u); p.pelvisY = lerp(4.0, 0, u); p.torsoLean = lerp(-0.06, 0, u)
      sFlip = true; sx = lerp(32.0, REST_RX, u); sy = lerp(-2.0, REST_RY, u); srot = lerp(1.48, REST_ROT, u)
      if useDual then
        lFlip = false; lSx = lerp(-30.0, -DUAL_RX, u); lSy = lerp(-4.0, DUAL_RY, u); lRot = lerp(-1.44, -0.16, u)
      end
    end

  elseif skill == "PHANTOM_TRIAD_SLASH" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.footLX = lerp(-9.2, -13.5, u); p.footRX = lerp(9.2, 13.5, u)
      p.pelvisY = lerp(0, -1.2, u); p.torsoLean = lerp(0, -0.14, u)
      p.headTilt = lerp(0, -0.08, u); p.jawDrop = u * 0.24
      p.cloakLift = u * 4.0; p.shawlLift = u * 3.0
      sFlip = true; sx = lerp(REST_RX, 14.0, u); sy = lerp(REST_RY, -32.0, u); srot = lerp(-0.40, -1.48, u)
      if useDual then
        lFlip = false; lSx = lerp(-DUAL_RX, -16.0, u); lSy = lerp(DUAL_RY, -30.0, u); lRot = lerp(-0.16, 1.44, u)
      else
        twoHand = true; handRY = 12.0; handLY = -12.0
      end
    elseif phase == "STRIKE" then
      local u = easeInCubic(min(1.0, t * 1.15))
      p.footLX = -14.5; p.footRX = 16.0
      p.pelvisY = lerp(-1.2, 7.2, u); p.pelvisX = lerp(0, 3.0, u)
      p.torsoLean = lerp(-0.14, 0.28, u); p.jawDrop = sin(t * PI) * 0.42
      p.cloakDragX = -6.0 * u; p.cloakLift = sin(t * PI) * 7.5
      sFlip = true; sx = lerp(14.0, 28.0, u); sy = lerp(-32.0, 16.0, u); srot = lerp(-1.48, 1.28, u)
      p.slashRAlpha = sin(t * PI); p.slashRKind = "CRIMSON"; p.slashRWidth = 1.42
      p.slamImpactU = seg(t, 0.55, 1.0)
      p.slamX = 36.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = "CRIMSON"
      if useDual then
        lFlip = false; lSx = lerp(-16.0, -24.0, u); lSy = lerp(-30.0, 14.0, u); lRot = lerp(1.44, -1.26, u)
        p.slashLAlpha = sin(t * PI); p.slashLKind = "CRIMSON"; p.slashLWidth = 1.32
      else
        twoHand = true; handRY = 12.0; handLY = -12.0
      end
    else
      local u = smoothstep(t)
      p.pelvisY = lerp(7.2, 0, u); p.torsoLean = lerp(0.28, 0, u)
      sFlip = true; sx = lerp(28.0, REST_RX, u); sy = lerp(16.0, REST_RY, u); srot = lerp(1.28, REST_ROT, u)
      if useDual then
        lFlip = false; lSx = lerp(-24.0, -DUAL_RX, u); lSy = lerp(14.0, DUAL_RY, u); lRot = lerp(-1.26, -0.16, u)
      end
    end

  elseif skill == "VEIL_CLEAVE" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.pelvisX = lerp(0, -3.5, u); p.pelvisY = lerp(0, 1.5, u)
      p.torsoLean = lerp(0, -0.14, u); p.jawDrop = u * 0.16
      sFlip = true; sx = lerp(REST_RX, 18.0, u); sy = lerp(REST_RY, -30.0, u); srot = lerp(REST_ROT, -1.10, u)
      if useDual then
        lFlip = false; lSx = lerp(-DUAL_RX, -20.0, u); lSy = lerp(DUAL_RY, -26.0, u); lRot = lerp(-0.16, 1.05, u)
      else
        openLeft = true; oLX = -26.0; oLY = -10.0 - u * 6.0; oLRot = -0.55
      end
    elseif phase == "STRIKE" then
      local isCross = (isEnraged or isP3)
      if not isCross or t < 0.48 then
        local st = isCross and (t / 0.48) or t
        local u = easeOutCubic(st)
        p.pelvisX = lerp(-3.5, 4.0, u); p.torsoLean = lerp(-0.14, 0.22, u)
        p.jawDrop = sin(st * PI) * 0.30; p.cloakDragX = -6.0 * u
        sFlip = true; sx = lerp(18.0, 29.0, u); sy = lerp(-30.0, 10.0, u); srot = lerp(-1.10, 1.15, u)
        p.slashRAlpha = sin(st * PI); p.slashRKind = isCross and "CRIMSON" or "CYAN"; p.slashRWidth = 1.25
        if useDual then
          lFlip = false; lSx = -20.0; lSy = -26.0; lRot = 1.05
        else
          openLeft = true; oLX = -28.0; oLY = -6.0; oLRot = -0.65
        end
      else
        local st = (t - 0.48) / 0.52
        local u = easeOutCubic(st)
        p.pelvisX = lerp(4.0, -2.0, u); p.torsoLean = lerp(0.22, -0.10, u)
        p.jawDrop = sin(st * PI) * 0.34; p.cloakDragX = -7.0 * u
        if useDual then
          sFlip = true; sx = 29.0; sy = 10.0; srot = 1.15
          lFlip = false; lSx = lerp(-20.0, -28.0, u); lSy = lerp(-26.0, 12.0, u); lRot = lerp(1.05, -1.18, u)
          p.slashLAlpha = sin(st * PI); p.slashLKind = "CRIMSON"; p.slashLWidth = 1.32
        else
          sFlip = false; sx = lerp(28.0, 24.0, u); sy = lerp(12.0, -24.0, u); srot = lerp(3.20, 1.10, u)
          p.slashRAlpha = sin(st * PI); p.slashRKind = "CRIMSON"; p.slashRWidth = 1.30
          openLeft = true; oLX = -26.0; oLY = 6.0; oLRot = -0.35
        end
      end
    else
      local u = smoothstep(t)
      p.torsoLean = lerp(0.14, 0, u)
      sFlip = true; sx = lerp(28.0, REST_RX, u); sy = lerp(-10.0, REST_RY, u); srot = lerp(0.95, REST_ROT, u)
    end

  elseif skill == "VORTEX_HARVEST" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.footLX = lerp(-9.2, -15.0, u); p.footRX = lerp(9.2, 15.0, u)
      p.pelvisY = lerp(0, 3.5, u); p.torsoLean = lerp(0, 0.08, u)
      sFlip = true; sx = lerp(REST_RX, 20.0, u); sy = lerp(REST_RY, -16.0, u); srot = lerp(REST_ROT, -0.95, u)
      if useDual then
        lFlip = false; lSx = lerp(-DUAL_RX, -20.0, u); lSy = lerp(DUAL_RY, -16.0, u); lRot = lerp(-0.16, 0.95, u)
      else
        twoHand = true; handRY = 6.0; handLY = -10.0
      end
    elseif phase == "CHANNEL" then
      local spin = (anim and anim.spinAngle) or (fc * 0.42)
      p.footLX = -15.5; p.footRX = 15.5
      p.pelvisY = 3.5 + sin(fc * 0.30) * 1.4
      p.torsoLean = 0.06 + sin(spin) * 0.08
      p.headTilt = sin(fc * 0.16) * 0.05
      p.jawDrop = 0.22 + 0.14 * t
      p.cloakLift = 6.0 + t * 5.0; p.shawlLift = 4.0 + t * 3.0
      p.cloakDragX = -4.0 - t * 3.0
      sFlip = true
      sx = 18.0 + cos(spin) * 4.5
      sy = -16.0 + sin(spin) * 4.5
      srot = spin
      p.scytheRBehindBody = (sin(spin) < -0.55)
      p.slashRAlpha = 0.48 + 0.42 * t
      p.slashRKind = slashCol
      p.slashRWidth = 1.15 + 0.25 * t
      if useDual then
        local spinL = -spin
        lFlip = false
        lSx = -18.0 + cos(spinL) * 4.5
        lSy = -16.0 + sin(spinL) * 4.5
        lRot = spinL
        p.scytheLBehindBody = (sin(spinL) < -0.55)
        p.slashLAlpha = 0.48 + 0.42 * t
        p.slashLKind = "CRIMSON"
        p.slashLWidth = 1.15
      else
        openLeft = true; oLX = -27.0; oLY = -4.0 + sin(fc * 0.25) * 3.0; oLRot = -0.45
      end
    elseif phase == "STRIKE" then
      -- Cravada sísmica final com as duas mãos!
      local u = easeOutCubic(min(1.0, t * 2.2))
      p.footLX = -15.5; p.footRX = 15.5
      p.pelvisY = lerp(3.5, 8.8, u); p.torsoLean = lerp(0.08, 0.26, u)
      p.jawDrop = 0.42 * (1.0 - t * 0.4)
      p.cloakLift = sin(t * PI) * 8.0
      sFlip = false; sx = lerp(18.0, 22.0, u); sy = lerp(-18.0, 24.0, u); srot = lerp(0.0, 0.12, u)
      p.scytheREmbedded = (u > 0.55)
      p.slamImpactU = t; p.slamX = 22.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = slashCol
      if useDual then
        lFlip = true; lSx = lerp(-18.0, -22.0, u); lSy = lerp(-18.0, 24.0, u); lRot = lerp(0.0, -0.12, u)
        p.scytheLEmbedded = (u > 0.55)
      else
        twoHand = true; handRY = -12.0; handLY = -28.0
      end
    else
      local u = smoothstep(t)
      p.pelvisY = lerp(8.8, 0, u); p.torsoLean = lerp(0.26, 0, u)
      sx = lerp(22.0, REST_RX, u); sy = lerp(24.0, REST_RY, u); srot = lerp(0.12, REST_ROT, u)
    end

  elseif skill == "SCYTHE_BOOMERANG" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.footLX = lerp(-9.2, -15.0, u); p.footRX = lerp(9.2, 13.0, u)
      p.pelvisX = lerp(0, -5.0, u); p.pelvisY = lerp(0, 3.0, u)
      p.torsoLean = lerp(0, -0.20, u); p.jawDrop = u * 0.18
      sFlip = true; sx = lerp(REST_RX, 6.0, u); sy = lerp(REST_RY, -12.0, u); srot = lerp(REST_ROT, -1.55, u)
      p.scytheRBehindBody = (u > 0.50)
      if useDual then
        lFlip = false; lSx = -26.0; lSy = -8.0; lRot = 0.25
      else
        openLeft = true; oLX = -22.0; oLY = -4.0; oLRot = 0.25
      end
    elseif phase == "STRIKE" then
      -- Chicotada de arremesso soltando a foice
      local u = easeOutCubic(t)
      p.pelvisX = lerp(-5.0, 5.5, u); p.torsoLean = lerp(-0.20, 0.24, u)
      p.jawDrop = sin(t * PI) * 0.34; p.cloakDragX = -8.0 * u
      p.scytheRVisible = false
      p.armRMode = "OPEN"; p.armRX = lerp(18.0, 34.0, u); p.armRY = lerp(-12.0, -14.0, u); p.armRRot = 0.15
      p.armLMode = "OPEN"; p.armLX = -26.0; p.armLY = 6.0; p.armLRot = -0.35
      p.slashRAlpha = sin(t * PI) * 0.85; p.slashRKind = slashCol; p.slashRWidth = 1.15
      if useDual then
        lFlip = false; lSx = -28.0; lSy = -10.0; lRot = -0.28
      end
    elseif phase == "UNARMED_CAST" then
      p.scytheRVisible = false
      p.torsoLean = 0.08 + pulseU * 0.14
      p.pelvisX = pulseU * 2.5
      p.jawDrop = 0.12 + pulseU * 0.20
      p.armRMode = "OPEN"
      p.armRX = 25.0 + pulseU * 10.0; p.armRY = -14.0 - sin(fc * 0.16) * 2.0; p.armRRot = 0.10 + pulseU * 0.18
      p.armLMode = "OPEN"
      p.armLX = -24.0 - sin(fc * 0.14) * 2.5; p.armLY = 8.0 - sin(fc * 0.18) * 4.0; p.armLRot = -0.35
      if useDual then
        lFlip = false; lSx = -28.0; lSy = -12.0; lRot = -0.18 + sin(fc * 0.10) * 0.06
      end
    else
      -- CATCH: absorve o impacto da foice retornando à mão direita
      local u = easeOutCubic(t)
      local recoil = sin(u * PI) * (1.0 - u)
      p.pelvisX = lerp(3.5, 0.0, u); p.torsoLean = lerp(0.16, 0.0, u)
      p.jawDrop = sin(t * PI) * 0.20
      sx = lerp(32.0, REST_RX, u) - recoil * 4.0
      sy = lerp(-12.0, REST_RY, u)
      srot = lerp(0.55, REST_ROT, u) + recoil * 0.18
      p.slashRAlpha = (1.0 - u) * 0.45; p.slashRKind = slashCol; p.slashRWidth = 0.85
      if useDual then
        lFlip = false; lSx = -DUAL_RX; lSy = DUAL_RY; lRot = -0.16
      else
        openLeft = true; oLX = -24.2; oLY = 12.5; oLRot = 0.0
      end
    end

  elseif skill == "SOUL_SCYTHES" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.pelvisX = lerp(0, -3.0, u); p.torsoLean = lerp(0, -0.14, u); p.jawDrop = u * 0.14
      sFlip = true; sx = lerp(REST_RX, 14.0, u); sy = lerp(REST_RY, -22.0, u); srot = lerp(REST_ROT, -1.15, u)
      p.scytheRBehindBody = (u > 0.55)
      if useDual then
        lFlip = false; lSx = lerp(-DUAL_RX, -16.0, u); lSy = lerp(DUAL_RY, -20.0, u); lRot = lerp(-0.16, 1.15, u)
        p.scytheLBehindBody = (u > 0.55)
      else
        openLeft = true; oLX = -26.0; oLY = -2.0; oLRot = -0.30
      end
    elseif phase == "STRIKE" then
      local u = easeOutCubic(t)
      p.pelvisX = lerp(-3.0, 4.5, u); p.torsoLean = lerp(-0.14, 0.20, u)
      p.jawDrop = sin(t * PI) * 0.30; p.cloakDragX = -6.5 * u
      sFlip = true; sx = lerp(14.0, 31.0, u); sy = lerp(-22.0, -4.0, u); srot = lerp(-1.15, 1.05, u)
      p.slashRAlpha = sin(t * PI); p.slashRKind = slashCol; p.slashRWidth = 1.25
      if useDual then
        lFlip = false; lSx = lerp(-16.0, -31.0, u); lSy = lerp(-20.0, -4.0, u); lRot = lerp(1.15, -1.05, u)
        p.slashLAlpha = sin(t * PI); p.slashLKind = "CRIMSON"; p.slashLWidth = 1.25
      else
        openLeft = true; oLX = -28.0; oLY = 6.0; oLRot = -0.45
      end
    else
      local u = smoothstep(t)
      p.pelvisX = lerp(4.5, 0, u); p.torsoLean = lerp(0.20, 0, u)
      sFlip = true; sx = lerp(31.0, REST_RX, u); sy = lerp(-4.0, REST_RY, u); srot = lerp(1.05, REST_ROT, u)
    end

  elseif skill == "DEATH_TOLL" then
    if phase == "WINDUP" or phase == "CHANNEL" then
      local u = (phase == "CHANNEL") and 1.0 or smoothstep(t)
      local pulse = sin(fc * 0.14) * 1.5
      p.pelvisY = 0; p.torsoLean = lerp(0, -0.06, u)
      p.headTilt = lerp(0, -0.10, u); p.jawDrop = 0.14 + 0.10 * u
      p.cloakLift = 2.0 + pulse * 0.5
      sFlip = false; sx = lerp(REST_RX, 28.0, u); sy = lerp(REST_RY, -34.0 + pulse, u); srot = lerp(REST_ROT, -0.06, u)
      handRY = lerp(0.0, 22.0, u)
      if useDual then
        lFlip = true; lSx = lerp(-DUAL_RX, -28.0, u); lSy = lerp(DUAL_RY, -32.0 - pulse, u); lRot = lerp(-0.16, 0.06, u)
        lHandY = lerp(0.0, 20.0, u)
      else
        openLeft = true; oLX = -26.0; oLY = -18.0 + pulse; oLRot = -0.45
      end
    elseif phase == "STRIKE" then
      -- Batida do pomo em lança vazada no solo! (alternada na P3, ambas na 3ª badalada)
      local slamCurve = (t < 0.35) and easeInCubic(t / 0.35) or (1.0 - smoothstep((t - 0.35) / 0.65) * 0.35)
      local strikeRight = (not useDual) or (step == 1) or (step >= 3)
      local strikeLeft  = useDual and ((step == 2) or (step >= 3))
      p.footLX = -12.5; p.footRX = 12.5
      p.pelvisY = slamCurve * 6.8
      p.torsoLean = slamCurve * 0.12
      p.jawDrop = sin(min(1.0, t * 1.4) * PI) * 0.38
      p.cloakLift = sin(t * PI) * 6.0
      if strikeRight then
        sFlip = false; sx = 28.0; sy = lerp(-34.0, -10.0, slamCurve); srot = lerp(-0.06, 0.02, slamCurve)
        handRY = lerp(22.0, 14.0, slamCurve)
        p.slamX = 28.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = "GOLD"
      else
        sFlip = false; sx = 28.0; sy = -34.0; srot = -0.06; handRY = 22.0
      end
      if useDual then
        if strikeLeft then
          lFlip = true; lSx = -28.0; lSy = lerp(-32.0, -10.0, slamCurve); lRot = lerp(0.06, -0.02, slamCurve)
          lHandY = lerp(20.0, 14.0, slamCurve)
          if not strikeRight then p.slamX = -28.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = "GOLD" end
        else
          lFlip = true; lSx = -28.0; lSy = -32.0; lRot = 0.06; lHandY = 20.0
        end
      else
        openLeft = true; oLX = -26.0; oLY = -12.0 + slamCurve * 6.0; oLRot = -0.35
      end
      p.slamImpactU = seg(t, 0.28, 1.0)
    else
      local u = smoothstep(t)
      sFlip = false; sx = lerp(28.0, REST_RX, u); sy = lerp(-12.0, REST_RY, u); srot = lerp(0.02, REST_ROT, u)
      handRY = lerp(14.0, 0.0, u)
    end

  elseif skill == "SOUL_WELLS" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.torsoLean = lerp(0, -0.06, u); p.headTilt = lerp(0, -0.08, u)
      sFlip = false; sx = lerp(REST_RX, 28.0, u); sy = lerp(REST_RY, -34.0, u); srot = lerp(REST_ROT, -0.04, u)
      handRY = lerp(0.0, 22.0, u)
      if not useDual then
        openLeft = true; oLX = -26.0; oLY = -18.0; oLRot = -0.50
      end
    elseif phase == "STRIKE" then
      local slam = (t < 0.38) and easeInCubic(t / 0.38) or (1.0 - smoothstep((t - 0.38) / 0.62) * 0.4)
      p.pelvisY = slam * 5.8; p.torsoLean = slam * 0.14; p.jawDrop = sin(t * PI) * 0.28
      sFlip = false; sx = 28.0; sy = lerp(-34.0, -10.0, slam); srot = 0.02; handRY = lerp(22.0, 14.0, slam)
      p.slamImpactU = seg(t, 0.32, 1.0); p.slamX = 28.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = "CYAN"
      if useDual then
        lFlip = true; lSx = -28.0; lSy = lerp(-26.0, -10.0, slam); lRot = -0.02; lHandY = 14.0
      else
        openLeft = true; oLX = -28.0; oLY = -22.0; oLRot = -0.65
      end
    else
      local u = smoothstep(t)
      sFlip = false; sx = lerp(28.0, REST_RX, u); sy = lerp(-10.0, REST_RY, u); srot = lerp(0.02, REST_ROT, u)
    end

  elseif skill == "PURGATORY_CHAINS" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.pelvisY = lerp(0, 6.0, u); p.torsoLean = lerp(0, 0.20, u)
      sFlip = true; sx = lerp(REST_RX, 20.0, u); sy = lerp(REST_RY, 6.0, u); srot = lerp(REST_ROT, -0.95, u)
      if not useDual then twoHand = true; handRY = 8.0; handLY = -12.0 end
    elseif phase == "STRIKE" then
      local u = easeOutCubic(t)
      p.pelvisY = lerp(6.0, 3.0, u); p.torsoLean = lerp(0.20, 0.08, u); p.jawDrop = sin(t * PI) * 0.32
      sFlip = true; sx = lerp(20.0, 29.0, u); sy = lerp(6.0, 10.0, u); srot = lerp(-0.95, 1.25, u)
      p.slashRAlpha = sin(t * PI); p.slashRKind = "PURPLE"; p.slashRWidth = 1.32
      p.slamImpactU = seg(t, 0.45, 1.0); p.slamX = 24.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = "PURPLE"
      if useDual then
        lFlip = false; lSx = lerp(-20.0, -28.0, u); lSy = 8.0; lRot = lerp(0.95, -1.25, u)
        p.slashLAlpha = sin(t * PI); p.slashLKind = "PURPLE"; p.slashLWidth = 1.25
      else
        twoHand = true; handRY = 8.0; handLY = -12.0
      end
    else
      local u = smoothstep(t)
      sFlip = true; sx = lerp(29.0, REST_RX, u); sy = lerp(10.0, REST_RY, u); srot = lerp(1.25, REST_ROT, u)
    end

  elseif skill == "PURGATORY_CLEAVE" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.torsoLean = lerp(0, -0.14, u); p.jawDrop = u * 0.20
      sFlip = true; sx = lerp(REST_RX, 14.0, u); sy = lerp(REST_RY, -26.0, u); srot = lerp(REST_ROT, -1.25, u)
      if useDual then lFlip = false; lSx = -24.0; lSy = -18.0; lRot = 0.90 end
    elseif phase == "STRIKE" then
      local u = easeOutCubic(t)
      p.torsoLean = lerp(-0.14, 0.24, u); p.jawDrop = sin(t * PI) * 0.36
      sFlip = true; sx = lerp(14.0, 30.0, u); sy = lerp(-26.0, 12.0, u); srot = lerp(-1.25, 1.32, u)
      p.slashRAlpha = sin(t * PI); p.slashRKind = "PURPLE"; p.slashRWidth = 1.30
      if useDual then
        lFlip = false; lSx = lerp(-24.0, -28.0, u); lSy = lerp(-18.0, 10.0, u); lRot = lerp(0.90, -1.20, u)
        p.slashLAlpha = sin(t * PI) * 0.85; p.slashLKind = "PURPLE"; p.slashLWidth = 1.15
      end
    else
      local u = smoothstep(t)
      sFlip = true; sx = lerp(30.0, REST_RX, u); sy = lerp(12.0, REST_RY, u); srot = lerp(1.32, REST_ROT, u)
    end

  elseif skill == "PARRICIDE_STUN" then
    local u = smoothstep(t)
    local rec = sin(u * PI)
    p.pelvisX = -rec * 6.0; p.pelvisY = rec * 5.0
    p.torsoLean = -rec * 0.24; p.headTilt = rec * 0.20; p.jawDrop = rec * 0.45
    sFlip = false; sx = 28.0 + rec * 4.0; sy = -8.0 + rec * 10.0; srot = REST_ROT + rec * 0.45
    if useDual then lFlip = false; lSx = -28.0; lSy = -8.0 + rec * 8.0; lRot = -0.16 - rec * 0.40 end

  elseif skill == "SOUL_TETHER" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.pelvisX = lerp(0, -4.0, u); p.torsoLean = lerp(0, -0.12, u)
      sFlip = true; sx = lerp(REST_RX, 12.0, u); sy = lerp(REST_RY, -16.0, u); srot = lerp(REST_ROT, 0.45, u)
      if not useDual then openLeft = true; oLX = -26.0; oLY = -4.0; oLRot = -0.35 end
    elseif phase == "STRIKE" then
      local u = easeOutCubic(t)
      p.pelvisX = lerp(-4.0, 5.0, u); p.torsoLean = lerp(-0.12, 0.20, u); p.jawDrop = sin(t * PI) * 0.24
      sFlip = true; sx = lerp(12.0, 30.0, u); sy = lerp(-16.0, -14.0, u); srot = lerp(0.45, 0.18, u)
      p.slashRAlpha = sin(t * PI) * 0.65; p.slashRKind = "CYAN"; p.slashRWidth = 0.90
      if not useDual then openLeft = true; oLX = -28.0; oLY = 0.0; oLRot = -0.45 end
    else
      local u = smoothstep(t)
      p.pelvisX = lerp(5.0, 0, u); p.torsoLean = lerp(0.20, 0, u)
      sFlip = true; sx = lerp(30.0, REST_RX, u); sy = lerp(-14.0, REST_RY, u); srot = lerp(0.18, REST_ROT, u)
    end

  elseif skill == "SOUL_LANCES" then
    local aimOff = max(-0.35, min(0.35, (aimLocal or 0) * 0.25))
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.torsoLean = lerp(0, 0.08, u)
      sFlip = true; sx = lerp(REST_RX, 24.0, u); sy = lerp(REST_RY, -18.0, u); srot = lerp(REST_ROT, 0.12 + aimOff, u)
      if useDual then
        lFlip = false; lSx = lerp(-DUAL_RX, -22.0, u); lSy = lerp(DUAL_RY, -18.0, u); lRot = lerp(-0.16, -0.12 - aimOff, u)
      else
        openLeft = true; oLX = -25.0; oLY = -8.0; oLRot = -0.40
      end
    elseif phase == "STRIKE" then
      local useLeft = useDual and (step % 2 == 0)
      local u = easeOutCubic(t)
      local snap = sin(t * PI)
      p.pelvisX = snap * 3.5; p.torsoLean = 0.08 + snap * 0.14; p.jawDrop = snap * 0.22
      if not useLeft then
        sFlip = true; sx = 24.0 + snap * 7.0; sy = lerp(-24.0, -8.0, u); srot = lerp(-0.65, 0.85, u) + aimOff
        p.slashRAlpha = snap * 0.90; p.slashRKind = "CYAN"; p.slashRWidth = 1.05
        if useDual then lFlip = false; lSx = -24.0; lSy = -18.0; lRot = -0.25 end
      else
        sFlip = true; sx = 24.0; sy = -18.0; srot = 0.25
        lFlip = false; lSx = -24.0 - snap * 6.0; lSy = lerp(-24.0, -8.0, u); lRot = lerp(0.65, -0.85, u) - aimOff
        p.slashLAlpha = snap * 0.90; p.slashLKind = "CYAN"; p.slashLWidth = 1.05
      end
    else
      local u = smoothstep(t)
      sFlip = true; sx = lerp(24.0, REST_RX, u); sy = lerp(-18.0, REST_RY, u); srot = lerp(0.12, REST_ROT, u)
    end

  elseif skill == "GRAVE_CROSS" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.torsoLean = lerp(0, -0.14, u); p.jawDrop = u * 0.18
      sFlip = true; sx = lerp(REST_RX, 16.0, u); sy = lerp(REST_RY, -30.0, u); srot = lerp(REST_ROT, -1.15, u)
      if useDual then
        lFlip = false; lSx = lerp(-DUAL_RX, -18.0, u); lSy = lerp(DUAL_RY, -28.0, u); lRot = lerp(-0.16, 1.15, u)
      else
        twoHand = true; handRY = 10.0; handLY = -14.0
      end
    elseif phase == "STRIKE" then
      local u = easeOutCubic(t)
      local snap = sin(t * PI)
      if step == 1 then
        p.pelvisX = lerp(-2.0, 5.0, u); p.torsoLean = lerp(-0.14, 0.22, u); p.jawDrop = snap * 0.34
        sFlip = true; sx = lerp(16.0, 30.0, u); sy = lerp(-30.0, 12.0, u); srot = lerp(-1.15, 1.15, u)
        p.slashRAlpha = snap; p.slashRKind = "PURPLE"; p.slashRWidth = 1.32
        if useDual then
          lFlip = false; lSx = -18.0; lSy = -28.0; lRot = 1.15
        else
          twoHand = true; handRY = 10.0; handLY = -14.0
        end
      else
        p.pelvisX = lerp(5.0, -1.0, u); p.torsoLean = lerp(0.22, -0.12, u); p.jawDrop = snap * 0.38
        if useDual then
          sFlip = true; sx = 30.0; sy = 12.0; srot = 1.15
          lFlip = false; lSx = lerp(-18.0, -28.0, u); lSy = lerp(-28.0, 14.0, u); lRot = lerp(1.15, -1.20, u)
          p.slashLAlpha = snap; p.slashLKind = "PURPLE"; p.slashLWidth = 1.36
        else
          sFlip = false; sx = lerp(26.0, 24.0, u); sy = lerp(16.0, -26.0, u); srot = lerp(3.25, 0.95, u)
          p.slashRAlpha = snap; p.slashRKind = "PURPLE"; p.slashRWidth = 1.36
          twoHand = true; handRY = 8.0; handLY = -12.0
        end
      end
    else
      local u = smoothstep(t)
      sFlip = false; sx = lerp(24.0, REST_RX, u); sy = lerp(-24.0, REST_RY, u); srot = lerp(0.95, REST_ROT, u)
    end

  elseif skill == "WAILING_RING" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.pelvisY = lerp(0, 4.0, u); p.torsoLean = lerp(0, 0.14, u)
      sFlip = true; sx = lerp(REST_RX, 18.0, u); sy = lerp(REST_RY, 2.0, u); srot = lerp(REST_ROT, -0.65, u)
      if useDual then lFlip = false; lSx = -18.0; lSy = 2.0; lRot = 0.65 end
    elseif phase == "CHANNEL" then
      local u = easeInOutQuad(t)
      local rotAng = -0.65 + u * TAU
      p.pelvisY = 2.5 * (1.0 - u); p.torsoLean = sin(u * TAU) * 0.12
      p.jawDrop = sin(u * PI) * 0.36; p.cloakLift = sin(u * PI) * 7.0
      sFlip = true
      sx = 20.0 + cos(rotAng) * 5.0
      sy = -14.0 + sin(rotAng) * 5.0
      srot = rotAng
      p.scytheRBehindBody = (sin(rotAng) < -0.50)
      p.slashRAlpha = sin(u * PI) * 0.88; p.slashRKind = "GOLD"; p.slashRWidth = 1.18
      if useDual then
        local rotL = 0.65 - u * TAU
        lFlip = false
        lSx = -20.0 + cos(rotL) * 5.0
        lSy = -14.0 + sin(rotL) * 5.0
        lRot = rotL
        p.scytheLBehindBody = (sin(rotL) < -0.50)
        p.slashLAlpha = sin(u * PI) * 0.78; p.slashLKind = "GOLD"; p.slashLWidth = 1.10
      else
        openLeft = true; oLX = -27.0; oLY = -8.0; oLRot = -0.45
      end
    else
      local u = smoothstep(t)
      sFlip = true; sx = lerp(25.0, REST_RX, u); sy = lerp(-14.0, REST_RY, u); srot = lerp(REST_ROT, REST_ROT, u)
    end

  elseif skill == "WALL_OF_RESTLESS" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.pelvisY = lerp(0, -1.5, u); p.torsoLean = lerp(0, -0.16, u); p.jawDrop = u * 0.22
      sFlip = true; sx = lerp(REST_RX, 14.0, u); sy = lerp(REST_RY, -34.0, u); srot = lerp(REST_ROT, -1.42, u)
      if not useDual then twoHand = true; handRY = 12.0; handLY = -12.0 end
    elseif phase == "STRIKE" then
      local u = easeOutCubic(t)
      p.pelvisY = lerp(-1.5, 7.0, u); p.torsoLean = lerp(-0.16, 0.28, u); p.jawDrop = sin(t * PI) * 0.38
      sFlip = true; sx = lerp(14.0, 29.0, u); sy = lerp(-34.0, 14.0, u); srot = lerp(-1.42, 1.32, u)
      p.slashRAlpha = sin(t * PI); p.slashRKind = "CRIMSON"; p.slashRWidth = 1.38
      p.slamImpactU = seg(t, 0.45, 1.0); p.slamX = 32.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = "CRIMSON"
      if not useDual then twoHand = true; handRY = 12.0; handLY = -12.0 end
    elseif phase == "CHANNEL" then
      -- Postura de comando; corta brevemente a cada estilhaço (pulseU)
      p.torsoLean = 0.04 + pulseU * 0.16
      p.jawDrop = 0.10 + pulseU * 0.22
      sFlip = true
      sx = 25.0 + pulseU * 5.0
      sy = lerp(-14.0, -24.0, pulseU)
      srot = lerp(0.18, -0.82, pulseU)
      if pulseU > 0.05 then
        p.slashRAlpha = pulseU * 0.85; p.slashRKind = "PURPLE"; p.slashRWidth = 1.0
      end
      if useDual then
        lFlip = false; lSx = -25.0 - pulseU * 4.0; lSy = -16.0; lRot = -0.18 - pulseU * 0.40
      else
        openLeft = true; oLX = -26.0; oLY = -10.0; oLRot = -0.45
      end
    else
      local u = smoothstep(t)
      sFlip = true; sx = lerp(25.0, REST_RX, u); sy = lerp(-14.0, REST_RY, u); srot = lerp(0.18, REST_ROT, u)
    end

  elseif skill == "ENRAGE_TRANSITION" or skill == "PHASE_CINEMATIC" then
    if useDual then
      local amp = sin(t * PI)
      p.footLX = -13.0; p.footRX = 13.0
      p.pelvisY = -amp * 1.5
      p.torsoLean = -0.14 * amp
      p.headTilt = -0.10 * amp
      p.jawDrop = 0.45 * amp
      p.cloakLift = 6.0 * amp; p.shawlLift = 4.5 * amp
      -- Guarda cruzada em X de duas foices (transição Fase 3)
      local crossU = smoothstep(min(1.0, t * 1.6))
      sFlip = true; sx = lerp(DUAL_RX, 20.0, crossU); sy = lerp(DUAL_RY, -18.0, crossU); srot = lerp(0.16, -0.85, crossU)
      lFlip = false; lSx = lerp(-DUAL_RX, -20.0, crossU); lSy = lerp(DUAL_RY, -18.0, crossU); lRot = lerp(-0.16, 0.85, crossU)
      p.slashRAlpha = sin(t * PI) * 0.65; p.slashRKind = "CRIMSON"; p.slashRWidth = 1.1
      p.slashLAlpha = sin(t * PI) * 0.65; p.slashLKind = "CRIMSON"; p.slashLWidth = 1.1
    else
      -- Transição P1 -> P2 em 3 tempos: ergue -> crava o pomo com onda carmesim -> ergue foice desperta
      p.footLX = -13.5; p.footRX = 13.5
      if t < 0.38 then
        local u = smoothstep(seg(t, 0.0, 0.38))
        p.pelvisY = -u * 2.5
        p.torsoLean = -0.16 * u
        p.headTilt = -0.12 * u
        p.jawDrop = 0.18 * u
        p.cloakLift = 3.0 * u; p.shawlLift = 2.5 * u
        sFlip = false; sx = lerp(REST_RX, 26.0, u); sy = lerp(REST_RY, -38.0, u); srot = lerp(REST_ROT, -0.06, u)
        handRY = lerp(0.0, 22.0, u)
        openLeft = true; oLX = lerp(-24.2, -29.0, u); oLY = lerp(12.5, -18.0, u); oLRot = lerp(0.0, -0.58, u)
      elseif t < 0.72 then
        local u = seg(t, 0.38, 0.72)
        local slam = easeInCubic(min(1.0, u / 0.28))
        p.pelvisY = lerp(-2.5, 4.5, slam)
        p.torsoLean = lerp(-0.16, 0.14, slam)
        p.headTilt = lerp(-0.12, -0.04, slam)
        p.jawDrop = 0.52 * sin(clamp01(u * 1.15) * PI)
        p.cloakLift = 9.0 * (0.4 + 0.6 * slam); p.shawlLift = 6.5 * (0.4 + 0.6 * slam)
        sFlip = false; sx = 26.0; sy = lerp(-38.0, -8.0, slam); srot = 0.02
        handRY = lerp(22.0, 14.0, slam)
        p.slamImpactU = seg(u, 0.22, 1.0); p.slamX = 26.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = "CRIMSON"
        openLeft = true; oLX = -30.0; oLY = -20.0 - sin(u * PI) * 5.0; oLRot = -0.68
      else
        local u = smoothstep(seg(t, 0.72, 1.0))
        p.pelvisY = lerp(4.5, 0.0, u)
        p.torsoLean = lerp(0.14, -0.04, u)
        p.headTilt = lerp(-0.04, 0.0, u)
        p.jawDrop = lerp(0.28, 0.06, u)
        p.cloakLift = lerp(9.0, 2.0, u); p.shawlLift = lerp(6.5, 1.5, u)
        sFlip = false; sx = lerp(26.0, REST_RX, u); sy = lerp(-8.0, REST_RY - 8.0, u); srot = lerp(0.02, REST_ROT - 0.12, u)
        handRY = lerp(14.0, 0.0, u)
        openLeft = true; oLX = lerp(-30.0, -25.0, u); oLY = lerp(-20.0, 8.0, u); oLRot = lerp(-0.68, -0.10, u)
      end
    end
  else
    -- Fallback seguro
    return false
  end

  -- Vincula foice direita (e duas mãos em P1/P2 quando solicitado) com clamp de IK
  if p.scytheRVisible and not isUnarmed then
    bindScytheHandsToPose(p, sx, sy, srot, sScale, sFlip, handRY, twoHand and not useDual, handLY, bob, cp)
    if skill == "SOUL_TETHER" then
      local tx, ty = scythe.getBladeTip(p.scytheRX, p.scytheRY, p.scytheRRot, p.scytheRScale, p.scytheRFlipX)
      p.tetherTipX = tx; p.tetherTipY = ty
    end
  end

  -- Vincula 2ª foice na P3 ou mão esquerda aberta em P1/P2
  if useDual and p.scytheLVisible == false and skill ~= "SCYTHE_BOOMERANG" then
    bindOffhandScytheToPose(p, lSx, lSy, lRot, DUAL_SCALE, lFlip, lHandY, bob, cp)
  elseif useDual and (skill == "SCYTHE_BOOMERANG" and phase ~= "WINDUP") then
    bindOffhandScytheToPose(p, lSx, lSy, lRot, DUAL_SCALE, lFlip, lHandY, bob, cp)
  elseif openLeft and not twoHand and not useDual then
    p.armLMode = "OPEN"
    p.armLInFront = false
    p.armLX = oLX; p.armLY = oLY; p.armLRot = oLRot; p.armLBend = 1
  end

  return true
end

-- Mistura suave entre attackPose e walkPose (evita "pop" ao entrar/sair da marcha)
local function applyBlendWithBase(p, base, alpha)
  local b = clamp01(alpha)
  if b >= 0.995 then return end
  if not base then return end
  p.pelvisX = lerp(base.pelvisX or 0, p.pelvisX, b)
  p.pelvisY = lerp(base.pelvisY or 0, p.pelvisY, b)
  p.pelvisRot = lerp(base.pelvisRot or 0, p.pelvisRot, b)
  p.torsoX = lerp(base.torsoX or 0, p.torsoX, b)
  p.torsoY = lerp(base.torsoY or 0, p.torsoY, b)
  p.torsoLean = lerp(base.torsoLean or 0, p.torsoLean, b)
  p.headTilt = lerp(base.headTilt or 0, p.headTilt, b)
  p.cloakLift = lerp(base.cloakLift or 0, p.cloakLift, b)
  p.cloakDragX = lerp(base.cloakDragX or 0, p.cloakDragX, b)
  p.shawlLift = lerp(base.shawlLift or 0, p.shawlLift, b)
end

-- Mantém as pernas marchando quando o boss se move durante um ataque (ex.: PURGATORY_CLEAVE)
local function copyLegsFromWalk(p, walkPose)
  if not walkPose or not walkPose.useLegIK then return end
  p.footLX = walkPose.footLX; p.footLY = walkPose.footLY; p.footLRot = walkPose.footLRot
  p.footLDepth = walkPose.footLDepth; p.footLLiftFrac = walkPose.footLLiftFrac
  p.footRX = walkPose.footRX; p.footRY = walkPose.footRY; p.footRRot = walkPose.footRRot
  p.footRDepth = walkPose.footRDepth; p.footRLiftFrac = walkPose.footRLiftFrac
  p.pelvisX = lerp(p.pelvisX, walkPose.pelvisX or 0, 0.5)
  p.pelvisY = lerp(p.pelvisY, walkPose.pelvisY or 0, 0.5)
end

-- ============================================================================
-- 3B. Coreografia Sentada no Trono (Fase 3 — 5 Ataques & Foices Flutuantes)
-- ============================================================================
local function evalThroneAttackPose(skill, phase, t, step, _aimLocal, fc, e, p, anim)
  resetPose(p)
  local lb = (e and e.throneLookBias) or 0.0
  throne.evalSeatedPose(p, e, fc, true, 1.0, lb)
  t = clamp01(t or 0)
  step = step or 1
  local f = fc or 0.0
  local pulseU = 0.0
  if anim and (anim.pulseTimer or 0) > 0 and (anim.pulseDur or 0) > 0 then
    pulseU = clamp01(anim.pulseTimer / anim.pulseDur)
  end

  local idleRY = -18.0 + sin(f * 0.05 + 1.2) * 4.0
  local idleLY = -18.0 + sin(f * 0.05 - 1.2) * 4.0
  local idleRRot =  0.14 + sin(f * 0.04 + 0.5) * 0.03
  local idleLRot = -0.14 - sin(f * 0.04 - 0.5) * 0.03

  p.useFreeScythe = true
  p.freeFloatScythes = true
  p._isThronePose = true
  p.twoHandGrip = false
  p.scytheRVisible = true
  p.scytheRX = 50.0; p.scytheRY = idleRY; p.scytheRRot = idleRRot
  p.scytheRScale = DUAL_SCALE; p.scytheRFlipX = true; p.scytheRBehindBody = false; p.scytheREmbedded = false
  p.scytheLVisible = true
  p.scytheLX = -50.0; p.scytheLY = idleLY; p.scytheLRot = idleLRot
  p.scytheLScale = DUAL_SCALE; p.scytheLFlipX = false; p.scytheLBehindBody = false; p.scytheLEmbedded = false

  if skill == "THRONE_DUAL_SWEEP" then
    if step == 1 then
      if phase == "WINDUP" then
        local u = smoothstep(t)
        p.armRX = lerp(31.0, 34.0, u); p.armRY = lerp(2.2, -14.0, u); p.armRRot = lerp(-0.14, -0.55, u)
        p.torsoLean = lerp(-0.04, -0.10, u)
        p.jawDrop = 0.06 + u * 0.14
        p.scytheRX = lerp(50.0, 58.0, u); p.scytheRY = lerp(idleRY, -32.0, u)
        p.scytheRRot = lerp(idleRRot, -1.05, u); p.scytheRScale = 0.90
      elseif phase == "STRIKE" then
        local u = easeInOutQuad(t)
        p.armRX = lerp(34.0, 10.0, u); p.armRY = lerp(-14.0, 4.0, u); p.armRRot = lerp(-0.55, 0.55, u)
        p.torsoLean = lerp(-0.10, 0.10, u)
        p.jawDrop = 0.10 + sin(t * PI) * 0.28
        p.cloakLift = sin(t * PI) * 4.5
        p.scytheRX = lerp(58.0, 18.0, u); p.scytheRY = lerp(-32.0, 8.0, u)
        p.scytheRRot = lerp(-1.05, 1.45, u); p.scytheRScale = 0.90
        p.slashRAlpha = sin(t * PI); p.slashRKind = "CRIMSON"; p.slashRWidth = 1.45
      else
        local u = smoothstep(t)
        p.armRX = lerp(10.0, 31.0, u); p.armRY = lerp(4.0, 2.2, u); p.armRRot = lerp(0.55, -0.14, u)
        p.torsoLean = lerp(0.10, -0.04, u)
        p.scytheRX = lerp(18.0, 50.0, u); p.scytheRY = lerp(8.0, idleRY, u)
        p.scytheRRot = lerp(1.45, idleRRot, u); p.scytheRScale = lerp(0.90, DUAL_SCALE, u)
      end
    else
      if phase == "WINDUP" then
        local u = smoothstep(t)
        p.armRX = lerp(10.0, 31.0, u); p.armRY = lerp(4.0, 2.2, u); p.armRRot = lerp(0.55, -0.14, u)
        p.scytheRX = lerp(18.0, 50.0, u); p.scytheRY = lerp(8.0, idleRY, u)
        p.scytheRRot = lerp(1.45, idleRRot, u); p.scytheRScale = lerp(0.90, DUAL_SCALE, u)
        p.armLX = lerp(-31.0, -34.0, u); p.armLY = lerp(2.2, -14.0, u); p.armLRot = lerp(0.14, 0.55, u)
        p.torsoLean = lerp(0.10, -0.10, u)
        p.jawDrop = 0.06 + u * 0.14
        p.scytheLX = lerp(-50.0, -58.0, u); p.scytheLY = lerp(idleLY, -32.0, u)
        p.scytheLRot = lerp(idleLRot, 1.05, u); p.scytheLScale = 0.90
      elseif phase == "STRIKE" then
        local u = easeInOutQuad(t)
        p.armLX = lerp(-34.0, -10.0, u); p.armLY = lerp(-14.0, 4.0, u); p.armLRot = lerp(0.55, -0.55, u)
        p.torsoLean = lerp(-0.10, 0.10, u)
        p.jawDrop = 0.10 + sin(t * PI) * 0.28
        p.cloakLift = sin(t * PI) * 4.5
        p.scytheLX = lerp(-58.0, -18.0, u); p.scytheLY = lerp(-32.0, 8.0, u)
        p.scytheLRot = lerp(1.05, -1.45, u); p.scytheLScale = 0.90
        p.slashLAlpha = sin(t * PI); p.slashLKind = "CRIMSON"; p.slashLWidth = 1.45
      else
        local u = smoothstep(t)
        p.armLX = lerp(-10.0, -31.0, u); p.armLY = lerp(4.0, 2.2, u); p.armLRot = lerp(-0.55, 0.14, u)
        p.torsoLean = lerp(0.10, -0.04, u)
        p.scytheLX = lerp(-18.0, -50.0, u); p.scytheLY = lerp(8.0, idleLY, u)
        p.scytheLRot = lerp(-1.45, idleLRot, u); p.scytheLScale = lerp(0.90, DUAL_SCALE, u)
      end
    end

  elseif skill == "THRONE_SCISSOR_GUILLOTINE" then
    if phase == "WINDUP" then
      local u = smoothstep(t)
      p.armRX = lerp(31.0, 42.0, u); p.armRY = lerp(2.2, -4.0, u); p.armRRot = lerp(-0.14, -0.35, u)
      p.armLX = lerp(-31.0, -42.0, u); p.armLY = lerp(2.2, -4.0, u); p.armLRot = lerp(0.14, 0.35, u)
      p.torsoLean = lerp(-0.04, -0.12, u)
      p.headTilt = lerp(lb * 0.14, 0.0, u)
      p.jawDrop = 0.08 + u * 0.16
      p.scytheRX = lerp(50.0, 66.0, u); p.scytheRY = lerp(idleRY, -28.0, u)
      p.scytheRRot = lerp(idleRRot, -0.78, u); p.scytheRScale = 0.90
      p.scytheLX = lerp(-50.0, -66.0, u); p.scytheLY = lerp(idleLY, -28.0, u)
      p.scytheLRot = lerp(idleLRot, 0.78, u); p.scytheLScale = 0.90
    elseif phase == "STRIKE" then
      local u = easeOutCubic(t)
      p.armRX = lerp(42.0, -6.0, u); p.armRY = lerp(-4.0, 2.0, u); p.armRRot = lerp(-0.35, 0.75, u)
      p.armLX = lerp(-42.0, 6.0, u); p.armLY = lerp(-4.0, 4.0, u); p.armLRot = lerp(0.35, -0.75, u)
      p.torsoLean = lerp(-0.12, 0.14, u)
      p.jawDrop = 0.10 + sin(t * PI) * 0.34
      p.cloakLift = sin(t * PI) * 5.0
      p.scytheRX = lerp(66.0, -10.0, u); p.scytheRY = lerp(-28.0, 14.0, u)
      p.scytheRRot = lerp(-0.78, 1.38, u); p.scytheRScale = 0.92
      p.scytheLX = lerp(-66.0, 10.0, u); p.scytheLY = lerp(-28.0, 14.0, u)
      p.scytheLRot = lerp(0.78, -1.38, u); p.scytheLScale = 0.92
      local sa = sin(t * PI)
      p.slashRAlpha = sa; p.slashRKind = "CRIMSON"; p.slashRWidth = 1.45
      p.slashLAlpha = sa; p.slashLKind = "CRIMSON"; p.slashLWidth = 1.45
    else
      local u = smoothstep(t)
      p.armRX = lerp(-6.0, 31.0, u); p.armRY = lerp(2.0, 2.2, u); p.armRRot = lerp(0.75, -0.14, u)
      p.armLX = lerp(6.0, -31.0, u); p.armLY = lerp(4.0, 2.2, u); p.armLRot = lerp(-0.75, 0.14, u)
      p.torsoLean = lerp(0.14, -0.04, u)
      p.scytheRX = lerp(-10.0, 50.0, u); p.scytheRY = lerp(14.0, idleRY, u)
      p.scytheRRot = lerp(1.38, idleRRot, u); p.scytheRScale = lerp(0.92, DUAL_SCALE, u)
      p.scytheLX = lerp(10.0, -50.0, u); p.scytheLY = lerp(14.0, idleLY, u)
      p.scytheLRot = lerp(-1.38, idleLRot, u); p.scytheLScale = lerp(0.92, DUAL_SCALE, u)
    end

  elseif skill == "DEATH_TOLL" then
    if phase == "CHANNEL" or phase == "WINDUP" then
      local pl = sin(f * 0.14) * 2.0
      p.armRX = 28.0; p.armRY = -23.0 + pl; p.armRRot = -0.35
      p.armLX = -28.0; p.armLY = -23.0 + pl; p.armLRot = 0.35
      p.torsoLean = -0.10
      p.headTilt = -0.12
      p.skullTilt = -0.06
      p.jawDrop = 0.14 + 0.08 * sin(f * 0.12)
      p.scytheRX = 54.0; p.scytheRY = -26.0 + sin(f * 0.08) * 3.0; p.scytheRRot = 0.08
      p.scytheLX = -54.0; p.scytheLY = -26.0 - sin(f * 0.08) * 3.0; p.scytheLRot = -0.08
    elseif phase == "STRIKE" then
      local cp = sin(min(1.0, t * 1.45) * PI)
      p.armRX = 28.0 + cp * 5.0; p.armRY = -23.0 + cp * 10.0; p.armRRot = -0.35 + cp * 0.30
      p.armLX = -28.0 - cp * 5.0; p.armLY = -23.0 + cp * 10.0; p.armLRot = 0.35 - cp * 0.30
      p.torsoLean = -0.10 + cp * 0.14
      p.headTilt = -0.14 + cp * 0.08
      p.jawDrop = 0.16 + cp * 0.32
      p.scytheRX = 54.0 + cp * 8.0; p.scytheRY = -26.0 + cp * 12.0; p.scytheRRot = 0.08 + cp * 0.24
      p.scytheLX = -54.0 - cp * 8.0; p.scytheLY = -26.0 + cp * 12.0; p.scytheLRot = -0.08 - cp * 0.24
      p.slamImpactU = seg(t, 0.12, 0.95); p.slamX = 0.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = "GOLD"
    else
      local u = smoothstep(t)
      p.armRX = lerp(28.0, 31.0, u); p.armRY = lerp(-23.0, 2.2, u); p.armRRot = lerp(-0.35, -0.14, u)
      p.armLX = lerp(-28.0, -31.0, u); p.armLY = lerp(-23.0, 2.2, u); p.armLRot = lerp(0.35, 0.14, u)
      p.torsoLean = lerp(-0.10, -0.04, u)
      p.headTilt = lerp(-0.12, lb * 0.14, u)
      p.scytheRX = lerp(54.0, 50.0, u); p.scytheRY = lerp(-26.0, idleRY, u); p.scytheRRot = lerp(0.08, idleRRot, u)
      p.scytheLX = lerp(-54.0, -50.0, u); p.scytheLY = lerp(-26.0, idleLY, u); p.scytheLRot = lerp(-0.08, idleLRot, u)
    end

  elseif skill == "THRONE_WELL_RING" then
    local hold = sin(t * PI)
    p.armRX = lerp(31.0, 34.0, hold); p.armRY = lerp(2.2, 16.0, hold); p.armRRot = lerp(-0.14, 0.42, hold)
    p.armLX = lerp(-31.0, -34.0, hold); p.armLY = lerp(2.2, 16.0, hold); p.armLRot = lerp(0.14, -0.42, hold)
    p.torsoLean = lerp(-0.04, 0.10, hold)
    p.jawDrop = 0.08 + hold * 0.22
    p.cloakLift = hold * 4.5
    p.scytheRX = 50.0 + hold * 8.0; p.scytheRY = idleRY + hold * 10.0; p.scytheRRot = idleRRot + hold * 0.22
    p.scytheLX = -50.0 - hold * 8.0; p.scytheLY = idleLY + hold * 10.0; p.scytheLRot = idleLRot - hold * 0.22
    p.slamImpactU = seg(t, 0.10, 0.95); p.slamX = 0.0; p.slamY = GROUND_LOCAL_Y; p.slamKind = "CYAN"

  elseif skill == "THRONE_ORBIT_SCYTHES" then
    if phase == "RECOVER" then
      local u = smoothstep(t)
      p.armRX = lerp(37.0, 31.0, u); p.armRY = lerp(-6.0, 2.2, u); p.armRRot = lerp(-0.25, -0.14, u)
      p.armLX = lerp(-37.0, -31.0, u); p.armLY = lerp(-6.0, 2.2, u); p.armLRot = lerp(0.25, 0.14, u)
      p.scytheRVisible = true; p.scytheLVisible = true
      p.scytheRX = lerp(72.0, 50.0, u); p.scytheRY = lerp(-10.0, idleRY, u); p.scytheRRot = lerp(0.45, idleRRot, u)
      p.scytheLX = lerp(-72.0, -50.0, u); p.scytheLY = lerp(-10.0, idleLY, u); p.scytheLRot = lerp(-0.45, idleLRot, u)
    else
      local lev = sin(f * 0.10) * 3.0
      p.armRX = 37.0 + pulseU * 3.5; p.armRY = -6.0 + lev - pulseU * 3.0; p.armRRot = -0.25 - pulseU * 0.18
      p.armLX = -37.0 - pulseU * 3.5; p.armLY = -6.0 - lev - pulseU * 3.0; p.armLRot = 0.25 + pulseU * 0.18
      p.torsoLean = -0.06 + pulseU * 0.10
      p.jawDrop = 0.10 + pulseU * 0.24
      p.shawlLift = 2.0 + pulseU * 3.0
      p.cloakLift = 3.0 + sin(f * 0.12) * 1.5
      p.scytheRVisible = false
      p.scytheLVisible = false
    end
  end
end

-- ============================================================================
-- 4. API Pública de Avaliação de Pose
-- ============================================================================
function M.evalAttackPose(e, fc, isVuln, isEnraged, isP3, effCollapse, walkPose)
  if not e or isVuln then return nil end
  local st = e.actionState
  if st == "SPAWN_INTRO" or st == "DEATH_COLLAPSE" or st == "RECOVERY" then return nil end

  -- Fase 3: Remontagem do Trono (nunca sobrescrever com PHASE_CINEMATIC em pé)
  if e.throneState == "REASSEMBLING" then
    local tp = e.throneProgress or 0.0
    if tp >= 0.75 then
      evalThroneAttackPose("THRONE_IDLE", "IDLE", 0.0, 1, 0.0, fc or 0, e, ATTACK_POSE_SCRATCH, nil)
      local uSpread = smoothstep(seg(tp, 0.75, 0.90))
      ATTACK_POSE_SCRATCH.scytheRX = lerp(34.0, ATTACK_POSE_SCRATCH.scytheRX, uSpread)
      ATTACK_POSE_SCRATCH.scytheRY = lerp(-26.0, ATTACK_POSE_SCRATCH.scytheRY, uSpread)
      ATTACK_POSE_SCRATCH.scytheRRot = lerp(0.05, ATTACK_POSE_SCRATCH.scytheRRot, uSpread)
      ATTACK_POSE_SCRATCH.scytheLX = lerp(-34.0, ATTACK_POSE_SCRATCH.scytheLX, uSpread)
      ATTACK_POSE_SCRATCH.scytheLY = lerp(-26.0, ATTACK_POSE_SCRATCH.scytheLY, uSpread)
      ATTACK_POSE_SCRATCH.scytheLRot = lerp(-0.05, ATTACK_POSE_SCRATCH.scytheLRot, uSpread)
      ATTACK_POSE_SCRATCH._animSkill = "THRONE_IDLE"
      ATTACK_POSE_SCRATCH._animPhase = "IDLE"
      ATTACK_POSE_SCRATCH._animT = 0.0
      ATTACK_POSE_SCRATCH._animStep = 1
      ATTACK_POSE_SCRATCH._animAimLocal = 0.0
      ATTACK_POSE_SCRATCH._animEnraged = true
      ATTACK_POSE_SCRATCH._animP3 = true
      ATTACK_POSE_SCRATCH._animSpinAngle = 0.0
      ATTACK_POSE_SCRATCH._animPulseTimer = 0.0
      ATTACK_POSE_SCRATCH._animPulseDur = 18
      ATTACK_POSE_SCRATCH._isThronePose = true
      return ATTACK_POSE_SCRATCH
    end
    return nil
  end

  local anim = e.attackAnim
  -- Fase 3: Sentado no Trono (gestos régios + 2 foices flutuantes livres)
  if e.isThronePhase == true or e.throneState == "SEATED" or (anim and anim.active and IS_THRONE_SKILL[anim.skill]) then
    local sk, ph, tVal, stepVal, aimVal, animRef
    if anim and anim.active and anim.skill and (anim.blend or 1.0) > 0.01 then
      sk = anim.skill
      ph = anim.phase or "IDLE"
      tVal = anim.t or 0.0
      stepVal = anim.step or 1
      aimVal = anim.aimLocal or 0.0
      animRef = anim
    elseif st == "THRONE_ORBIT_ACTIVE" or (e.throneOrbitScythes and e.throneOrbitScythes.active) then
      sk = "THRONE_ORBIT_SCYTHES"
      ph = "CHANNEL"
      tVal = 0.0
      stepVal = 1
      aimVal = 0.0
      animRef = nil
    else
      sk = "THRONE_IDLE"
      ph = "IDLE"
      tVal = 0.0
      stepVal = 1
      aimVal = 0.0
      animRef = nil
    end

    evalThroneAttackPose(sk, ph, tVal, stepVal, aimVal, fc or 0, e, ATTACK_POSE_SCRATCH, animRef)
    if e.throneOrbitScythes and e.throneOrbitScythes.active then
      ATTACK_POSE_SCRATCH.scytheRVisible = false
      ATTACK_POSE_SCRATCH.scytheLVisible = false
    end

    ATTACK_POSE_SCRATCH._animSkill = sk
    ATTACK_POSE_SCRATCH._animPhase = ph
    ATTACK_POSE_SCRATCH._animT = tVal
    ATTACK_POSE_SCRATCH._animStep = stepVal
    ATTACK_POSE_SCRATCH._animAimLocal = aimVal
    ATTACK_POSE_SCRATCH._animEnraged = true
    ATTACK_POSE_SCRATCH._animP3 = true
    ATTACK_POSE_SCRATCH._animSpinAngle = (animRef and animRef.spinAngle) or 0.0
    ATTACK_POSE_SCRATCH._animPulseTimer = (animRef and animRef.pulseTimer) or 0.0
    ATTACK_POSE_SCRATCH._animPulseDur = (animRef and animRef.pulseDur) or 18
    ATTACK_POSE_SCRATCH._isThronePose = true
    return ATTACK_POSE_SCRATCH
  end

  local pc = e.phaseCinematic
  if pc and (pc.morphProgress or 0) > 0.05 then
    local cp = effCollapse or 0
    local ok = evalSkillState("PHASE_CINEMATIC", "CHANNEL", pc.morphProgress or 0, 1, 0, isP3 or pc.phase == 3, isEnraged or (pc.phase or 1) >= 2, fc or 0, e.attackAnim, ATTACK_POSE_SCRATCH, e.isUnarmed == true, 0, cp)
    if not ok then return nil end
    ATTACK_POSE_SCRATCH._animSkill = "PHASE_CINEMATIC"
    ATTACK_POSE_SCRATCH._animPhase = "CHANNEL"
    ATTACK_POSE_SCRATCH._animT = pc.morphProgress or 0
    ATTACK_POSE_SCRATCH._animStep = 1
    ATTACK_POSE_SCRATCH._animAimLocal = 0
    ATTACK_POSE_SCRATCH._animEnraged = isEnraged or (pc.phase or 1) >= 2
    ATTACK_POSE_SCRATCH._animP3 = isP3 or pc.phase == 3
    ATTACK_POSE_SCRATCH._animSpinAngle = 0
    ATTACK_POSE_SCRATCH._isThronePose = false
    return ATTACK_POSE_SCRATCH
  end

  if not anim or not anim.active or not anim.skill then return nil end
  local blend = anim.blend or 1.0
  if blend <= 0.01 then return nil end

  local cp = effCollapse or 0
  local ok = evalSkillState(
    anim.skill, anim.phase or "WINDUP", anim.t or 0, anim.step or 1,
    anim.aimLocal or 0, isP3 == true, isEnraged == true, fc or 0, anim,
    ATTACK_POSE_SCRATCH, e.isUnarmed == true, 0, cp
  )
  if not ok then return nil end

  -- Salva metadados no scratch para amostragem analítica de rastros em drawAttackSlashTrails
  ATTACK_POSE_SCRATCH._animSkill = anim.skill
  ATTACK_POSE_SCRATCH._animPhase = anim.phase or "WINDUP"
  ATTACK_POSE_SCRATCH._animT = anim.t or 0
  ATTACK_POSE_SCRATCH._animStep = anim.step or 1
  ATTACK_POSE_SCRATCH._animAimLocal = anim.aimLocal or 0
  ATTACK_POSE_SCRATCH._animEnraged = (isEnraged == true)
  ATTACK_POSE_SCRATCH._animP3 = (isP3 == true)
  ATTACK_POSE_SCRATCH._animSpinAngle = anim.spinAngle or 0
  ATTACK_POSE_SCRATCH._animPulseTimer = anim.pulseTimer or 0
  ATTACK_POSE_SCRATCH._animPulseDur = anim.pulseDur or 18
  ATTACK_POSE_SCRATCH._isThronePose = false

  if walkPose and (anim.skill == "PURGATORY_CLEAVE" or anim.skill == "SOUL_TETHER" or anim.phase == "UNARMED_CAST" or anim.phase == "RECOVER") then
    copyLegsFromWalk(ATTACK_POSE_SCRATCH, walkPose)
  end
  if blend < 0.995 then
    applyBlendWithBase(ATTACK_POSE_SCRATCH, walkPose, blend)
  end

  return ATTACK_POSE_SCRATCH
end

function M.evalClonePose(clone, fc, isEnraged, isP3)
  if not clone then return nil end
  local phase, t
  if not clone.slashed then
    phase = "WINDUP"
    local maxT = max(1, clone.maxTimer or 36)
    t = clamp01(1.0 - (clone.timer or 0) / maxT)
  else
    phase = "STRIKE"
    local maxS = max(1, clone.strikeMaxTimer or 20)
    t = clamp01(1.0 - (clone.strikeTimer or 0) / maxS)
  end
  evalSkillState("PHANTOM_TRIAD_SLASH", phase, t, 1, 0, isP3 == true, isEnraged == true, fc or 0, nil, CLONE_POSE_SCRATCH, false, 0, 0)
  CLONE_POSE_SCRATCH._animSkill = "PHANTOM_TRIAD_SLASH"
  CLONE_POSE_SCRATCH._animPhase = phase
  CLONE_POSE_SCRATCH._animT = t
  CLONE_POSE_SCRATCH._animStep = 1
  CLONE_POSE_SCRATCH._animAimLocal = 0
  CLONE_POSE_SCRATCH._animEnraged = (isEnraged == true)
  CLONE_POSE_SCRATCH._animP3 = (isP3 == true)
  CLONE_POSE_SCRATCH._animSpinAngle = 0
  CLONE_POSE_SCRATCH._isThronePose = false
  return CLONE_POSE_SCRATCH
end

-- ============================================================================
-- 5. Rastros Analíticos da Lâmina & Impacto de Pomo (Zero-GC, tri = 0)
-- ============================================================================
local function resolveSlashColor(kind, pal)
  if kind == "CYAN" then return pal.crystalBright end
  if kind == "GOLD" then return pal.goldLit end
  if kind == "PURPLE" then return "#b593d2" end
  return pal.scytheBladeLit
end

local function drawDiamond(cx, cy, rx, ry, fillCol, alpha)
  POLY_QUAD[1], POLY_QUAD[2] = cx, cy - ry
  POLY_QUAD[3], POLY_QUAD[4] = cx + rx, cy
  POLY_QUAD[5], POLY_QUAD[6] = cx, cy + ry
  POLY_QUAD[7], POLY_QUAD[8] = cx - rx, cy
  vg.setFillColor(fillCol, alpha or 1.0)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
end

local function drawRibbonLayer(pts, maxQ, maxHalfW, color, baseAlpha, minAlphaMul)
  for q = 0, maxQ - 1 do
    local x0 = pts[q * 2 + 1]
    local y0 = pts[q * 2 + 2]
    local x1 = pts[(q + 1) * 2 + 1]
    local y1 = pts[(q + 1) * 2 + 2]
    local sx, sy = x1 - x0, y1 - y0
    if (sx * sx + sy * sy) >= 0.0025 then
      local u0 = 1.0 - (q / maxQ)
      local u1 = 1.0 - ((q + 1) / maxQ)
      local hw0 = maxHalfW * (u0 ^ 1.35)
      local hw1 = maxHalfW * (u1 ^ 1.35)
      local nx0, ny0 = SLASH_NX[q + 1], SLASH_NY[q + 1]
      local nx1, ny1 = SLASH_NX[q + 2], SLASH_NY[q + 2]

      local ax0, ay0 = x0 + nx0 * hw0, y0 + ny0 * hw0
      local ax1, ay1 = x1 + nx1 * hw1, y1 + ny1 * hw1
      local bx1, by1 = x1 - nx1 * hw1, y1 - ny1 * hw1
      local bx0, by0 = x0 - nx0 * hw0, y0 - ny0 * hw0

      -- Validação de convexidade estrita (evita torção em curvas fechadas -> tri = 0)
      local c1 = (ax1 - ax0) * (by1 - ay1) - (ay1 - ay0) * (bx1 - ax1)
      local c2 = (bx1 - ax1) * (by0 - by1) - (by1 - ay1) * (bx0 - bx1)
      local c3 = (bx0 - bx1) * (ay0 - by0) - (by0 - by1) * (ax0 - bx0)
      local c4 = (ax0 - bx0) * (ay1 - ay0) - (ay0 - by0) * (ax1 - ax0)
      local allPos = (c1 > 0 and c2 > 0 and c3 > 0 and c4 > 0)
      local allNeg = (c1 < 0 and c2 < 0 and c3 < 0 and c4 < 0)
      if allPos or allNeg then
        local segU = (u0 + u1) * 0.5
        POLY_QUAD[1], POLY_QUAD[2] = ax0, ay0
        POLY_QUAD[3], POLY_QUAD[4] = ax1, ay1
        POLY_QUAD[5], POLY_QUAD[6] = bx1, by1
        POLY_QUAD[7], POLY_QUAD[8] = bx0, by0
        vg.setFillColor(color, baseAlpha * (minAlphaMul + (1.0 - minAlphaMul) * segU))
        tracePolyN(POLY_QUAD, 8)
        vg.fill()
      end
    end
  end
end

local function drawRibbonFromPoints(pts, alpha, mainCol, widthMul, fc, pal)
  local wM = widthMul or 1.0

  -- Calcula normais unitárias médias ao longo dos 17 pontos (suavidade contínua sem quinas)
  for q = 0, SLASH_MAX_Q do
    local iPrev = max(0, q - 1)
    local iNext = min(SLASH_MAX_Q, q + 1)
    local dx = pts[iNext * 2 + 1] - pts[iPrev * 2 + 1]
    local dy = pts[iNext * 2 + 2] - pts[iPrev * 2 + 2]
    local len = sqrt(dx * dx + dy * dy)
    if len > 1e-4 then
      SLASH_NX[q + 1] = -dy / len
      SLASH_NY[q + 1] =  dx / len
    else
      SLASH_NX[q + 1] = (q > 0) and SLASH_NX[q] or 0.0
      SLASH_NY[q + 1] = (q > 0) and SLASH_NY[q] or 1.0
    end
  end

  -- 3 camadas em crescente afilado (quads estritamente convexos, zero bolinhas nas junções)
  drawRibbonLayer(pts, 15, 4.20 * wM, pal.robeInk,         0.68 * alpha, 0.25)
  drawRibbonLayer(pts, 14, 2.50 * wM, mainCol,             0.92 * alpha, 0.25)
  drawRibbonLayer(pts,  8, 1.05 * wM, pal.scytheBladeGlint, 0.96 * alpha, 0.30)

  -- 3 faíscas losangulares discretas na ponta atual
  local ddx = pts[1] - pts[3]
  local ddy = pts[2] - pts[4]
  local dlen = max(0.01, sqrt(ddx * ddx + ddy * ddy))
  local tx, ty = ddx / dlen, ddy / dlen
  local nx, ny = -ty, tx
  for k = 0, 2 do
    local travel = ((fc or 0) * 0.16 + k * 0.65) % 1.0
    local side = (k == 1) and 4.2 or ((k == 2) and -4.2 or 0.5)
    local sx = pts[1] + tx * (2.0 + travel * 7.5) + nx * side
    local sy = pts[2] + ty * (2.0 + travel * 7.5) + ny * side
    local dr = ((k == 0) and 2.4 or ((k == 1) and 1.9 or 1.5)) * alpha
    drawDiamond(sx, sy, dr * 0.85, dr * 1.35, (k == 1) and mainCol or pal.scytheBladeGlint, 0.90 * alpha)
  end
end

function M.drawAttackSlashTrails(e, pose, fc, isVuln, isEnraged, isP3, pal)
  if isVuln or not pose or not pose._animSkill then return end
  local aR = pose.slashRAlpha or 0
  local aL = pose.slashLAlpha or 0
  if aR <= 0.01 and aL <= 0.01 then return end

  local skill = pose._animSkill
  local phase = pose._animPhase
  local curT = pose._animT or 0
  local step = pose._animStep or 1
  local aimLocal = pose._animAimLocal or 0
  local enr = (isEnraged == true) or (pose._animEnraged == true)
  local p3 = (isP3 == true) or (pose._animP3 == true)
  local curSpin = pose._animSpinAngle or 0
  local isSpin = (skill == "VORTEX_HARVEST" and phase == "CHANNEL")
  local isWallPulse = (skill == "WALL_OF_RESTLESS" and phase == "CHANNEL")
  local isThronePose = (pose._isThronePose == true)
  local dtStep = isSpin and 0.13 or 0.036

  -- Amostra analítica de 17 pontos direto na curva da pose (curva lisa, Zero-GC)
  TRAIL_ANIM_SCRATCH.skill = skill
  TRAIL_ANIM_SCRATCH.phase = phase
  TRAIL_ANIM_SCRATCH.step = step
  TRAIL_ANIM_SCRATCH.aimLocal = aimLocal
  TRAIL_ANIM_SCRATCH.pulseTimer = 0
  TRAIL_ANIM_SCRATCH.pulseDur = pose._animPulseDur or 18

  for q = 0, SLASH_MAX_Q do
    if isSpin then
      TRAIL_ANIM_SCRATCH.spinAngle = curSpin - q * dtStep
      local tp = max(0.0, curT - q * 0.01)
      evalSkillState(skill, phase, tp, step, aimLocal, p3, enr, fc, TRAIL_ANIM_SCRATCH, TRAIL_POSE_SCRATCH, false, 0, 0)
    elseif isWallPulse then
      TRAIL_ANIM_SCRATCH.pulseTimer = max(0.0, (pose._animPulseTimer or 0) - q * 0.65)
      evalSkillState(skill, phase, curT, step, aimLocal, p3, enr, fc, TRAIL_ANIM_SCRATCH, TRAIL_POSE_SCRATCH, false, 0, 0)
    elseif isThronePose then
      local tp = max(0.0, curT - q * dtStep)
      evalThroneAttackPose(skill, phase, tp, step, aimLocal, fc, e, TRAIL_POSE_SCRATCH, TRAIL_ANIM_SCRATCH)
    else
      local tp = max(0.0, curT - q * dtStep)
      if skill == "VEIL_CLEAVE" and (enr or p3) and curT >= 0.48 and tp < 0.48 then
        tp = 0.48
      end
      evalSkillState(skill, phase, tp, step, aimLocal, p3, enr, fc, TRAIL_ANIM_SCRATCH, TRAIL_POSE_SCRATCH, false, 0, 0)
    end
    if aR > 0.01 then
      local txR, tyR = scythe.getBladeTip(TRAIL_POSE_SCRATCH.scytheRX, TRAIL_POSE_SCRATCH.scytheRY, TRAIL_POSE_SCRATCH.scytheRRot, TRAIL_POSE_SCRATCH.scytheRScale, TRAIL_POSE_SCRATCH.scytheRFlipX)
      SLASH_PTS_R[q * 2 + 1] = txR
      SLASH_PTS_R[q * 2 + 2] = tyR
    end
    if aL > 0.01 and TRAIL_POSE_SCRATCH.scytheLVisible then
      local txL, tyL = scythe.getBladeTip(TRAIL_POSE_SCRATCH.scytheLX, TRAIL_POSE_SCRATCH.scytheLY, TRAIL_POSE_SCRATCH.scytheLRot, TRAIL_POSE_SCRATCH.scytheLScale, TRAIL_POSE_SCRATCH.scytheLFlipX)
      SLASH_PTS_L[q * 2 + 1] = txL
      SLASH_PTS_L[q * 2 + 2] = tyL
    end
  end

  local usePal = pal or selectPalette(false, enr, p3)
  if aR > 0.01 then
    drawRibbonFromPoints(SLASH_PTS_R, aR, resolveSlashColor(pose.slashRKind, usePal), pose.slashRWidth or 1.0, fc, usePal)
  end
  if aL > 0.01 then
    drawRibbonFromPoints(SLASH_PTS_L, aL, resolveSlashColor(pose.slashLKind, usePal), pose.slashLWidth or 1.0, fc, usePal)
  end
end

function M.drawGroundSlamEffect(pose, pal)
  if not pose then return end
  local u = pose.slamImpactU or 0
  if u <= 0.01 or u >= 0.99 then return end
  local usePal = pal or selectPalette(false, false, false)
  local col = resolveSlashColor(pose.slamKind, usePal)
  local ez = 1.0 - (1.0 - u) * (1.0 - u)
  local a = 1.0 - u
  local r1 = 10.0 + ez * 48.0
  local r2 = 6.0 + ez * 28.0

  vg.push()
  vg.translate(pose.slamX or 0, pose.slamY or GROUND_LOCAL_Y)
  vg.scale(1, 0.42)
  vg.setLineCap("round")

  vg.setStrokeColor(usePal.robeInk, 0.65 * a)
  vg.setLineWidth(max(0.8, 3.8 * a))
  vg.strokeCircle(0, 0, r1, 24)

  vg.setStrokeColor(col, 0.85 * a)
  vg.setLineWidth(max(0.6, 1.9 * a))
  vg.strokeCircle(0, 0, r1, 24)

  vg.setStrokeColor(usePal.scytheBladeGlint, 0.65 * a)
  vg.setLineWidth(max(0.5, 1.1 * a))
  vg.strokeCircle(0, 0, r2, 18)

  -- 6 estilhaços radiais curtos
  vg.setStrokeColor(col, 0.78 * a)
  vg.setLineWidth(max(0.5, 1.2 * a))
  vg.beginPath()
  for k = 0, 5 do
    local ang = k * (TAU / 6) + 0.35
    local rr0 = r1 * 0.78
    local rr1 = r1 + 5.0 + 7.0 * (1.0 - u)
    vg.moveTo(cos(ang) * rr0, sin(ang) * rr0)
    vg.lineTo(cos(ang) * rr1, sin(ang) * rr1)
  end
  vg.stroke()

  vg.pop()
end

-- ============================================================================
-- 6. Auto-teste Headless Zero-GC (Todas as 15 Skills + Clones + Shadow Pass)
-- ============================================================================
local ALL_TEST_SKILLS = {
  "DOUBLE_CLEAVE", "PHANTOM_BLINK", "PHANTOM_TRIAD_SLASH", "VEIL_CLEAVE",
  "VORTEX_HARVEST", "SCYTHE_BOOMERANG", "SOUL_SCYTHES", "DEATH_TOLL",
  "SOUL_WELLS", "PURGATORY_CHAINS", "PURGATORY_CLEAVE", "PARRICIDE_STUN",
  "SOUL_TETHER", "SOUL_LANCES", "GRAVE_CROSS", "WAILING_RING",
  "WALL_OF_RESTLESS", "ENRAGE_TRANSITION",
  "THRONE_DUAL_SWEEP", "THRONE_SCISSOR_GUILLOTINE", "THRONE_WELL_RING",
  "THRONE_ORBIT_SCYTHES", "THRONE_IDLE",
}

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
    local renderer = require("src.render.bosses.supremeReaperRenderer")
    local drawBodyCore = renderer.BODY_PARTS and renderer.BODY_PARTS.drawBodyCore
    assert(type(drawBodyCore) == "function", "BODY_PARTS.drawBodyCore missing")
    M.bindParts(renderer.BODY_PARTS)

    testC = lg.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    lg.setCanvas(testC)
    vg.setShadow = function(...)
      shadowCalls = shadowCalls + 1
      return origSetShadow(...)
    end

    local mockAnim = {
      active = true, skill = "DOUBLE_CLEAVE", phase = "STRIKE",
      t = 0.5, elapsed = 5, duration = 10, step = 1, aimLocal = 0,
      spinAngle = 0, spinSpeed = 0.35, pulseTimer = 8, pulseDur = 16, blend = 1.0,
    }
    local mock = {
      x = 128, y = 140, radius = 64, facing = 1,
      actionState = "DOUBLE_CLEAVE_ACTIVE",
      scytheAngle = 0, jawDrop = 0, clothWavePhase = 0.35,
      tilt = 0, headTilt = 0, floatBob = 0, walkPhase = 0, moveSpeedNorm = 0,
      collapseProgress = 0, isUnarmed = false, hasDualScythes = false,
      isPhase3 = false, isEnraged = false, isVulnerable = false,
      attackAnim = mockAnim,
    }
    local cloneMock = { x = 128, y = 140, slashAngle = 0, timer = 18, maxTimer = 36, strikeTimer = 10, strikeMaxTimer = 20, slashed = false }

    -- Smoke em todas as 15+ skills (P1/P2/P3/Trono/Vuln/Clone/Alpha)
    for i = 1, #ALL_TEST_SKILLS do
      local sk = ALL_TEST_SKILLS[i]
      local isThroneSk = (IS_THRONE_SKILL[sk] == true)
      for m = 0, 2 do
        local isP3 = isThroneSk or (m == 2)
        local isEnr = isThroneSk or (m >= 1)
        mock.isPhase3 = isP3; mock.hasDualScythes = isP3; mock.isEnraged = isEnr
        mock.isThronePhase = isThroneSk
        mock.throneState = isThroneSk and "SEATED" or "NONE"
        mock.throneLookBias = 0.25
        mock.isUnarmed = (not isThroneSk and sk == "SCYTHE_BOOMERANG" and m == 1)
        mockAnim.skill = sk
        mockAnim.phase = (sk == "VORTEX_HARVEST" or sk == "WAILING_RING" or sk == "THRONE_ORBIT_SCYTHES") and "CHANNEL"
          or (sk == "THRONE_IDLE" and "IDLE")
          or (mock.isUnarmed and "UNARMED_CAST" or "STRIKE")
        mockAnim.t = 0.55
        mockAnim.step = (m % 2) + 1
        mockAnim.spinAngle = i * 0.7
        local pal, gr = selectPalette(false, isEnr, isP3)
        vg.reset(); vg.setAlpha(0.75)
        local pose = M.evalAttackPose(mock, 30 + i, false, isEnr, isP3, 0, nil)
        assert(pose ~= nil, "evalAttackPose returned nil for " .. sk)
        vg.push(); vg.translate(128, 140)
        drawBodyCore(mock, 30 + i, 0, false, isEnr, isP3, 0, pal, gr, false, nil, pose)
        M.drawGroundSlamEffect(pose, pal)
        M.drawAttackSlashTrails(mock, pose, 30 + i, false, isEnr, isP3, pal)
        vg.pop()
        assert(abs(vg.getAlpha() - 0.75) < 1e-4, "vg alpha leaked in skill " .. sk)
      end
    end
    -- Smoke adicional para DEATH_TOLL sentado no trono
    mock.isPhase3 = true; mock.hasDualScythes = true; mock.isEnraged = true
    mock.isThronePhase = true; mock.throneState = "SEATED"; mock.throneLookBias = 0.15; mock.isUnarmed = false
    mockAnim.skill = "DEATH_TOLL"; mockAnim.phase = "STRIKE"; mockAnim.t = 0.5; mockAnim.step = 2
    do
      local pal, gr = selectPalette(false, true, true)
      vg.reset(); vg.setAlpha(0.75)
      local pose = M.evalAttackPose(mock, 60, false, true, true, 0, nil)
      assert(pose ~= nil and pose._isThronePose == true and pose.freeFloatScythes == true, "seated DEATH_TOLL pose mismatch")
      vg.push(); vg.translate(128, 140)
      drawBodyCore(mock, 60, 0, false, true, true, 0, pal, gr, false, nil, pose)
      M.drawGroundSlamEffect(pose, pal)
      M.drawAttackSlashTrails(mock, pose, 60, false, true, true, pal)
      vg.pop()
      assert(abs(vg.getAlpha() - 0.75) < 1e-4, "vg alpha leaked in seated DEATH_TOLL")
    end
    mock.isThronePhase = false; mock.throneState = "NONE"
    cloneMock.slashed = true
    local cp = M.evalClonePose(cloneMock, 30, true, true)
    assert(cp ~= nil, "evalClonePose returned nil")

    -- Zero-GC 120f + Convexidade estrita (tri = 0, shadow = 0)
    local function runStep(f)
      local sk = ALL_TEST_SKILLS[(f % #ALL_TEST_SKILLS) + 1]
      local isThroneSk = (IS_THRONE_SKILL[sk] == true)
      local m = f % 4
      local isP3 = isThroneSk or (m == 2)
      local isEnr = isThroneSk or (m == 1 or m == 2)
      local isSh = (m == 3)
      mock.isPhase3 = isP3; mock.hasDualScythes = isP3; mock.isEnraged = isEnr
      mock.isThronePhase = isThroneSk
      mock.throneState = isThroneSk and "SEATED" or "NONE"
      mock.throneLookBias = 0.2
      mock.isUnarmed = (not isThroneSk and sk == "SCYTHE_BOOMERANG" and m == 1)
      mockAnim.skill = sk
      mockAnim.phase = (sk == "VORTEX_HARVEST" or sk == "WAILING_RING" or sk == "THRONE_ORBIT_SCYTHES") and "CHANNEL"
        or (sk == "THRONE_IDLE" and "IDLE")
        or (mock.isUnarmed and "UNARMED_CAST" or ((f % 2 == 0) and "STRIKE" or "WINDUP"))
      mockAnim.t = ((f * 7) % 100) / 100.0
      mockAnim.step = (f % 2) + 1
      mockAnim.spinAngle = f * 0.38
      mockAnim.blend = 1.0
      local pal, gr = selectPalette(false, isEnr, isP3)
      local pose = M.evalAttackPose(mock, f, false, isEnr, isP3, 0, nil)
      vg.reset(); vg.push(); vg.translate(128, 140)
      drawBodyCore(mock, f, 0, false, isEnr, isP3, 0, pal, gr, isSh, nil, pose)
      if not isSh and pose then
        local isFreeFloat = (pose.freeFloatScythes == true)
        if pose.scytheRVisible and not mock.isUnarmed then
          scythe.drawFreeScythe(pose.scytheRX, pose.scytheRY, pose.scytheRRot, pose.scytheRScale, pose.scytheREmbedded, false, isEnr, isP3, false, pose.scytheRFlipX)
          if not isFreeFloat then
            scythe.drawGripHandAt(pose.handRGripX, pose.handRGripY, pose.handRGripRot, isP3 and 2.75 or 3.15, false, pal, false)
          end
        end
        if pose.twoHandGrip and not isP3 and not isFreeFloat then
          scythe.drawGripHandAt(pose.handLGripX, pose.handLGripY, pose.handLGripRot, 3.15, true, pal, false)
        end
        if isP3 and pose.scytheLVisible then
          scythe.drawFreeScythe(pose.scytheLX, pose.scytheLY, pose.scytheLRot, pose.scytheLScale, pose.scytheLEmbedded, false, isEnr, isP3, false, pose.scytheLFlipX)
          if not isFreeFloat then
            scythe.drawGripHandAt(pose.handLGripX, pose.handLGripY, pose.handLGripRot, 2.75, true, pal, false)
          end
        end
        M.drawGroundSlamEffect(pose, pal)
        M.drawAttackSlashTrails(mock, pose, f, false, isEnr, isP3, pal)
      end
      vg.pop()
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
    assert(triCalls == 0, "Expected tri=0 in supremeReaperAttacks, got " .. tostring(triCalls))
    assert(shadowCalls == 0, "Expected shadow=0 in supremeReaperAttacks, got " .. tostring(shadowCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
  love.math.triangulate = origTri
  vg.setShadow = origSetShadow
  lg.setCanvas(prevC)
  if testC then testC:release() end

  if not ok then
    print("[UNIT BOSS4 ATTACKS ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 ATTACKS ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d skills=%d", deltaKb, triCalls, shadowCalls, #ALL_TEST_SKILLS))
  return true
end

return M
