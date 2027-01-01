-- love-app/src/render/bosses/supremeReaperIntro.lua
-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Nova Introdução Articulada ("A Montagem Macabra" — 360f / 6.0s em 5 Atos):
--   Ato 1 (0.00–0.18): A Foice-Âncora (queda oblíqua, cravada na pedra & ossada caída)
--   Ato 2 (0.18–0.42): O Estalo Vertebral (agachamento, coluna em chicote & estalo cervical)
--   Ato 3 (0.42–0.66): Alavanca de Corpo Inteiro (mão direita na haste + impulso até ficar de pé)
--   Ato 4 (0.66–0.86): Arrancada com 2 Mãos, Arco acima do Capuz & Acender das Lanternas
--   Ato 5 (0.86–1.00): O Veredito Silencioso & Convergência Zero-Pop
-- 100% Zero-GC, estritamente convexo (tri = 0), zero vg.setShadow, zero vg.setLineDash.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.supremeReaperMaterials")
local scythe = require("src.render.bosses.supremeReaperScythe")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local abs = math.abs
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2
local GOLDEN_ANGLE = 2.399963229728653

-- ============================================================================
-- 1. Constantes de Geometria & Ancoragem (alinhadas ao rig colossal 1.80×)
-- ============================================================================
M.DURATION = mats.INTRO_DURATION          -- 360f (6.0s)
M.BODY_SCALE = mats.BODY_SCALE            -- 1.80
M.FOOT_LOCAL_Y = mats.FOOT_LOCAL_Y        -- 74.0
M.GROUND_Y = M.FOOT_LOCAL_Y * M.BODY_SCALE -- 133.2

-- Foice-Âncora cravada na pedra (espaço local do corpo, antes de BODY_SCALE)
M.EMBED_TIP_X = 40.0
M.EMBED_TIP_Y = 74.0
M.EMBED_ROT = -0.16
M.EMBED_CENTER_X = M.EMBED_TIP_X + 48.0 * sin(M.EMBED_ROT)
M.EMBED_CENTER_Y = M.EMBED_TIP_Y - 48.0 * cos(M.EMBED_ROT)

local BODY_PARTS = nil
function M.bindParts(parts)
  BODY_PARTS = parts
end
function M.getParts()
  return BODY_PARTS
end

local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep
local seg = mats.seg
local hashUnit = mats.hashUnit
local setRad = mats.setRad
local setLin = mats.setLin
local tracePolyN = mats.tracePolyN
local drawClothPanel = mats.drawClothPanel
local drawSpectralEnergyStroke = mats.drawSpectralEnergyStroke

local POLY_TRI  = mats.POLY.TRI
local POLY_QUAD = mats.POLY.QUAD
local POLY_PENT = mats.POLY.PENT
local POLY_HEX  = mats.POLY.HEX

-- ============================================================================
-- 2. Tabelas Determinísticas Pré-Alocadas no Load (100% Zero-GC)
-- ============================================================================
local FLOOR_CRACKS = {}
for i = 1, 10 do
  local h1 = hashUnit(i * 2.17 + 0.37)
  local h2 = hashUnit(i * 4.83 + 0.61)
  local ang = ((i - 1) * (TAU / 10)) + (h1 - 0.5) * 0.28
  local len = 52 + h2 * 74
  local midJitter = (h1 - 0.5) * 0.28
  FLOOR_CRACKS[i] = {
    ca = cos(ang), sa = sin(ang),
    ma = cos(ang + midJitter), ms = sin(ang + midJitter),
    midL = len * 0.52, len = len,
  }
end

local STONE_CHIPS = {}
local EMBED_WORLD_X = M.EMBED_TIP_X * M.BODY_SCALE
for i = 1, 16 do
  local h1 = hashUnit(i * 3.19 + 0.23)
  local h2 = hashUnit(i * 6.41 + 0.57)
  local h3 = hashUnit(i * 8.77 + 0.91)
  local isAct4 = (i > 10)
  STONE_CHIPS[i] = {
    ox = EMBED_WORLD_X + (h1 - 0.5) * 14,
    oy = M.GROUND_Y + (h2 - 0.5) * 6,
    ang = ((i - 1) * GOLDEN_ANGLE + (h1 - 0.5) * 0.45) % TAU,
    dist = isAct4 and (58 + h2 * 86) or (46 + h2 * 82),
    lift = isAct4 and (42 + h3 * 78) or (30 + h3 * 64),
    spin = ((i % 2 == 0) and 1 or -1) * (2.6 + h1 * 4.8),
    sz = 3.2 + h2 * 3.0,
    tStart = isAct4 and (0.73 + h3 * 0.02) or (0.13 + h3 * 0.018),
    tDur = isAct4 and (0.16 + h1 * 0.07) or (0.16 + h1 * 0.08),
    isBoneTint = (i == 4 or i == 9 or i == 14),
  }
end

local GROUND_MIST_PUFFS = {}
for i = 1, 8 do
  local h1 = hashUnit(i * 1.91 + 0.13)
  local h2 = hashUnit(i * 3.47 + 0.41)
  local h3 = hashUnit(i * 5.23 + 0.79)
  local isFront = (i > 5)
  local bx
  if isFront then
    local side = (i % 2 == 0) and 1 or -1
    bx = side * lerp(48, 108, h1)
  else
    bx = lerp(-112, 118, (i - 1) / 4) + (h1 - 0.5) * 18
  end
  GROUND_MIST_PUFFS[i] = {
    bx = bx,
    by = M.GROUND_Y + lerp(-10, 12, h2),
    rx = isFront and lerp(44, 68, h3) or lerp(58, 92, h3),
    ry = isFront and lerp(16, 26, h2) or lerp(22, 34, h2),
    driftX = lerp(-12, 12, h1),
    riseY = lerp(8, 22, h2),
    speed = lerp(0.008, 0.016, h3),
    phase = hashUnit(i * 7.31 + 0.29),
    alphaMax = isFront and lerp(0.24, 0.34, h2) or lerp(0.42, 0.58, h2),
    isFront = isFront,
  }
end

-- Costelas e ossos longos em repouso na pilha caída (espelho estético de supremeReaperDeath.lua)
local GROUND_RIBS = {
  { cx = -30, cy =  4, rot = -0.32, hw = 14.5, hh = 3.2 },
  { cx =  22, cy =  2, rot =  0.24, hw = 15.8, hh = 3.4 },
  { cx =   8, cy = 10, rot = -0.14, hw = 13.0, hh = 3.0 },
}
local GROUND_LONG_BONES = {
  { x0 = -52, y0 = 12, x1 = -12, y1 = 16, w = 5.4, c0 = 4.2, c1 = 4.2 },
  { x0 =  16, y0 = 14, x1 =  54, y1 =  8, w = 5.2, c0 = 4.0, c1 = 4.0 },
}
local DEATH_TOOTH_X = { -3.40, -2.70, -1.90, -0.98, 0.00, 0.98, 1.90, 2.70, 3.40 }

-- ============================================================================
-- 3. Scratch Tables Reutilizáveis por Frame (Zero-GC)
-- ============================================================================
local POSE_SCRATCH = {
  shadowAlpha = 1.0, shadowOffsetX = 0.0, shadowScaleX = 1.0,
  pelvisX = 0.0, pelvisY = 0.0, pelvisRot = 0.0, pelvisAlpha = 1.0,
  spineAlpha = 1.0, legsAlpha = 1.0,
  useLegIK = false,
  footLX = -9.2, footLY = 60.0, footLRot = 0.0, kneeBendL = 1,
  footRX =  9.2, footRY = 60.0, footRRot = 0.0, kneeBendR = -1,
  vertDX = { 0.0, 0.0, 0.0, 0.0 },
  vertDY = { 0.0, 0.0, 0.0, 0.0 },
  vertAlpha = { 1.0, 1.0, 1.0, 1.0 },
  torsoX = 0.0, torsoY = 0.0, torsoLean = 0.0, torsoAlpha = 1.0,
  cloakAlpha = 1.0, cloakLift = 0.0,
  shawlAlpha = 1.0, shawlLift = 0.0,
  armsAlpha = 1.0,
  armLMode = "DEFAULT", armLX = -24.2, armLY = 12.5, armLRot = 0.0, armLBend = 1, armLDir = -1, armLScale = 1.0, armLInFront = false,
  armRMode = "DEFAULT", armRX =  28.0, armRY = -14.0, armRRot = 0.0, armRBend = 1, armRDir = 1, armRScale = 1.0, armRInFront = false,
  headDetached = false, headX = 0.0, headY = 0.0, headTilt = 0.0, skullTilt = 0.0,
  jawDrop = 0.0, hoodAlpha = 1.0, skullAlpha = 1.0,
}

local SCYTHE_SCRATCH = {
  visible = true,
  x = M.EMBED_CENTER_X,
  y = M.EMBED_CENTER_Y,
  rot = M.EMBED_ROT,
  scale = 1.0,
  isEmbedded = true,
  alpha = 1.0,
  drawBehindBody = false,
  handRGrip = false, handRGripY = 0.0,
  handLGrip = false, handLGripY = 0.0,
  slashAlpha = 0.0, slashStart = 0.0, slashEnd = 0.0,
}

local STAGE_SCRATCH = {
  mistAlpha = 0.0,
  sealAlpha = 0.0, sealGrow = 0.0,
  crackGrow = 0.0, crackAlpha = 0.0,
  impactWaveU = 0.0,
  groundPileAlpha = 0.0, pileLift = 0.0, pileSkullVisible = true, pileShakeX = 0.0,
  bodyAlpha = 0.0,
  outWaveU = 0.0,
  lanternReveal = 0.0,
}

local MOCK_BODY = {
  x = 0, y = 0, radius = 64, facing = 1,
  actionState = "SPAWN_INTRO",
  scytheAngle = 0.0, walkPhase = 0.0, moveSpeedNorm = 0.0,
  jawDrop = 0.0, clothWavePhase = 0.0, tilt = 0.0, headTilt = 0.0, floatBob = 0.0,
  collapseProgress = 0.0, isUnarmed = false, hasDualScythes = false,
  isPhase3 = false, isEnraged = false, isVulnerable = false,
  _forceSingleScythe = true,
}

local function resetPose(p)
  p.shadowAlpha = 1.0; p.shadowOffsetX = 0.0; p.shadowScaleX = 1.0
  p.pelvisX = 0.0; p.pelvisY = 0.0; p.pelvisRot = 0.0; p.pelvisAlpha = 1.0
  p.spineAlpha = 1.0; p.legsAlpha = 1.0
  p.useLegIK = false
  p.footLX = -9.2; p.footLY = 60.0; p.footLRot = 0.0; p.kneeBendL = 1
  p.footRX =  9.2; p.footRY = 60.0; p.footRRot = 0.0; p.kneeBendR = -1
  for i = 1, 4 do
    p.vertDX[i] = 0.0
    p.vertDY[i] = 0.0
    p.vertAlpha[i] = 1.0
  end
  p.torsoX = 0.0; p.torsoY = 0.0; p.torsoLean = 0.0; p.torsoAlpha = 1.0
  p.cloakAlpha = 1.0; p.cloakLift = 0.0
  p.shawlAlpha = 1.0; p.shawlLift = 0.0
  p.armsAlpha = 1.0
  p.armLMode = "DEFAULT"; p.armLX = -24.2; p.armLY = 12.5; p.armLRot = 0.0; p.armLBend = 1; p.armLDir = -1; p.armLScale = 1.0; p.armLInFront = false
  p.armRMode = "DEFAULT"; p.armRX =  28.0; p.armRY = -14.0; p.armRRot = 0.0; p.armRBend = 1; p.armRDir = 1; p.armRScale = 1.0; p.armRInFront = false
  p.headDetached = false; p.headX = 0.0; p.headY = 0.0; p.headTilt = 0.0; p.skullTilt = 0.0
  p.jawDrop = 0.0; p.hoodAlpha = 1.0; p.skullAlpha = 1.0
end

local function resetScythe(sc)
  sc.visible = true
  sc.x = M.EMBED_CENTER_X
  sc.y = M.EMBED_CENTER_Y
  sc.rot = M.EMBED_ROT
  sc.scale = 1.0
  sc.isEmbedded = true
  sc.alpha = 1.0
  sc.drawBehindBody = false
  sc.handRGrip = false; sc.handRGripY = 0.0
  sc.handLGrip = false; sc.handLGripY = 0.0
  sc.slashAlpha = 0.0; sc.slashStart = 0.0; sc.slashEnd = 0.0
end

local DEFAULT_LANTERN_ANGLES = { 0.0, TAU / 3, (2 * TAU) / 3 }
local INTRO_LANTERN_SLOTS = {
  { active = false, dist = mats.LANTERN_ORBIT_DIST, angle = 0.0, radius = 16, sway = 0.0, flickerPhase = 2.1, hp = 4000, maxHp = 4000, isTargetable = false, hitFlash = 0 },
  { active = false, dist = mats.LANTERN_ORBIT_DIST, angle = 0.0, radius = 16, sway = 0.0, flickerPhase = 4.2, hp = 4000, maxHp = 4000, isTargetable = false, hitFlash = 0 },
  { active = false, dist = mats.LANTERN_ORBIT_DIST, angle = 0.0, radius = 16, sway = 0.0, flickerPhase = 6.3, hp = 4000, maxHp = 4000, isTargetable = false, hitFlash = 0 },
  { active = false, dist = mats.LANTERN_ORBIT_DIST, angle = 0.0, radius = 16, sway = 0.0, flickerPhase = 8.4, hp = 4000, maxHp = 4000, isTargetable = false, hitFlash = 0 },
}
local INTRO_LANTERN_HOST = { lanterns = INTRO_LANTERN_SLOTS }

local SLASH_PTS = { 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0 }
local BLADE_TIP_LX = scythe.BLADE_TIP_X or -100.5
local BLADE_TIP_LY = scythe.BLADE_TIP_Y or -7.5

local function evalAct4ScythePose(tp)
  local u = seg(tp, 0.73, 0.86)
  if u < 0.50 then
    local uUp = smoothstep(seg(u, 0.0, 0.50))
    return lerp(M.EMBED_CENTER_X, 34.0, uUp) - sin(uUp * PI) * 12.0,
           lerp(M.EMBED_CENTER_Y - 3.5, -20.0, uUp),
           lerp(M.EMBED_ROT - 0.05, 0.16, uUp) - sin(uUp * PI) * 0.22
  else
    local uSweep = smoothstep(seg(u, 0.50, 1.0))
    return lerp(34.0, 31.0, uSweep),
           lerp(-20.0, -17.0, uSweep),
           lerp(0.16, -0.38, uSweep)
  end
end

local function evalScytheBladeTip(sx, sy, rot)
  local cr, sr = cos(rot), sin(rot)
  return sx + BLADE_TIP_LX * cr - BLADE_TIP_LY * sr,
         sy + BLADE_TIP_LX * sr + BLADE_TIP_LY * cr
end

local function syncIntroLanterns(e, p)
  if p < 0.735 then
    for i = 1, 4 do
      INTRO_LANTERN_SLOTS[i].active = false
    end
    return false
  end
  local realList = e and e.lanterns
  local realCnt = realList and #realList or 0
  local n = max(3, min(4, realCnt))
  local anyActive = false
  for i = 1, 4 do
    local slot = INTRO_LANTERN_SLOTS[i]
    if i > n then
      slot.active = false
    else
      local startP = 0.735 + (i - 1) * 0.022
      local uL = seg(p, startP, startP + 0.095)
      if uL <= 0.01 then
        slot.active = false
      else
        local realL = (realList and realList[i]) or nil
        local ez = smoothstep(uL)
        local realDist = (realL and realL.dist) or mats.LANTERN_ORBIT_DIST
        local realAng = (realL and (realL.angle or realL.orbitAngle)) or DEFAULT_LANTERN_ANGLES[((i - 1) % 3) + 1]
        slot.active = true
        slot.dist = lerp(44.0, realDist, ez)
        slot.angle = realAng - (1.0 - ez) * 1.15
        slot.radius = ((realL and realL.radius) or 16) * lerp(0.55, 1.0, ez)
        slot.sway = ((realL and realL.sway) or 0) * ez
        slot.flickerPhase = (realL and realL.flickerPhase) or (i * 2.1)
        slot.hp = (realL and realL.hp) or 4000
        slot.maxHp = (realL and realL.maxHp) or 4000
        slot.isTargetable = false
        slot.hitFlash = 0
        anyActive = true
      end
    end
  end
  return anyActive
end

local function resetStage(st)
  st.mistAlpha = 0.0
  st.sealAlpha = 0.0; st.sealGrow = 0.0
  st.crackGrow = 0.0; st.crackAlpha = 0.0
  st.impactWaveU = 0.0
  st.groundPileAlpha = 0.0; st.pileLift = 0.0; st.pileSkullVisible = true; st.pileShakeX = 0.0
  st.bodyAlpha = 0.0
  st.outWaveU = 0.0
  st.lanternReveal = 0.0
end

-- ============================================================================
-- 4. Sub-rotinas Visuais Gothic-Ink (Estritamente Convexas, Zero-GC)
-- ============================================================================
local function drawDiamond(cx, cy, rx, ry, fillCol, alpha, strokeCol, lw)
  POLY_QUAD[1], POLY_QUAD[2] = cx, cy - ry
  POLY_QUAD[3], POLY_QUAD[4] = cx + rx, cy
  POLY_QUAD[5], POLY_QUAD[6] = cx, cy + ry
  POLY_QUAD[7], POLY_QUAD[8] = cx - rx, cy
  vg.setFillColor(fillCol, alpha or 1.0)
  tracePolyN(POLY_QUAD, 8)
  vg.fill()
  if strokeCol and lw and lw > 0 then
    vg.setStrokeColor(strokeCol, alpha or 1.0)
    vg.setLineWidth(lw)
    vg.stroke()
  end
end

local function drawGroundMist(st, fc, gr, isFront)
  if st.mistAlpha <= 0.01 then return end
  vg.push()
  vg.setBlendMode("alpha")
  for i = 1, #GROUND_MIST_PUFFS do
    local puff = GROUND_MIST_PUFFS[i]
    if puff.isFront == isFront then
      local t = (fc * puff.speed + puff.phase) % 1
      local env = sin(t * PI)
      if env > 0.03 then
        local ox = puff.bx + sin(fc * 0.018 + puff.phase * TAU) * puff.driftX
        local oy = puff.by - t * puff.riseY
        local rx = puff.rx * (0.92 + 0.16 * t)
        local ry = puff.ry * (0.92 + 0.14 * t)
        local a = puff.alphaMax * env * st.mistAlpha
        if a > 0.02 then
          vg.push()
          vg.translate(ox, oy)
          vg.scale(rx, ry)
          vg.mulAlpha(a)
          vg.setFillGradient(setRad(isFront and gr.mistPlume or gr.mistGround, 0, 0, 0.04, 0, 0, 1.0))
          vg.fillCircle(0, 0, 1.0, 16)
          vg.setFillGradient(nil)
          vg.pop()
        end
      end
    end
  end
  vg.pop()
end

local function drawSepulchralSeal(st, fc, pal)
  if st.sealAlpha <= 0.01 or st.sealGrow <= 0.01 then return end
  local sealR = 112 * st.sealGrow
  local innerR = sealR * 0.78
  local rot = fc * 0.004

  vg.push()
  vg.translate(0, M.GROUND_Y)
  vg.scale(1, 0.42)
  vg.mulAlpha(st.sealAlpha)

  -- Anel base escuro para dar contraste sóbrio sobre o ladrilho da abadia
  vg.setStrokeColor(pal.steelInk, 0.72)
  vg.setLineWidth(5.5)
  vg.strokeCircle(0, 0, sealR, 36)

  vg.setStrokeColor(pal.crystalMid, 0.62)
  vg.setLineWidth(2.0)
  vg.strokeCircle(0, 0, sealR, 36)

  vg.setStrokeColor(pal.crystalBright, 0.44)
  vg.setLineWidth(1.2)
  vg.strokeCircle(0, 0, innerR, 30)

  -- 12 marcadores rúnicos losangulares girando lentamente
  for i = 0, 11 do
    local a = rot + i * (TAU / 12)
    local rx = cos(a) * ((sealR + innerR) * 0.5)
    local ry = sin(a) * ((sealR + innerR) * 0.5)
    drawDiamond(rx, ry, 3.0, 4.2, (i % 3 == 0) and pal.goldLit or pal.crystalHigh, 0.68, pal.steelInk, 0.75)
  end

  vg.pop()
end

local function drawScytheImpactCracks(st, pal, fc)
  if st.crackAlpha <= 0.01 then return end
  local grow = st.crackGrow
  local pulse = 0.76 + 0.24 * sin(fc * 0.14)

  vg.push()
  vg.translate(EMBED_WORLD_X, M.GROUND_Y)
  vg.scale(1, 0.42)
  vg.mulAlpha(st.crackAlpha)

  if grow > 0.02 then
    -- Anel de fratura radial em torno da ponta da foice
    vg.setStrokeColor(pal.steelInk, 0.78)
    vg.setLineWidth(4.8)
    vg.strokeCircle(0, 0, 14 + 48 * grow, 24)
    vg.setStrokeColor(pal.crystalMid, 0.64 * pulse)
    vg.setLineWidth(1.9)
    vg.strokeCircle(0, 0, 14 + 48 * grow, 24)

    -- 10 fendas radiais sepulcrais
    vg.beginPath()
    for i = 1, #FLOOR_CRACKS do
      local c = FLOOR_CRACKS[i]
      local mL = c.midL * grow
      local fL = c.len * grow
      vg.moveTo(0, 0)
      vg.lineTo(c.ma * mL, c.ms * mL)
      vg.lineTo(c.ca * fL, c.sa * fL)
    end
    drawSpectralEnergyStroke(pal, 1.5, 0.42, 0.58 * pulse)

    -- Aro escuro onde a haste perfura a pedra
    vg.setFillColor(pal.robeInk, 0.90)
    vg.fillEllipse(0, 0, 13.5, 13.5, 0, 14)
    vg.setStrokeColor(pal.crystalMid, 0.66)
    vg.setLineWidth(1.5)
    vg.strokeEllipse(0, 0, 15.0, 15.0, 0, 14)
  end

  -- Onda de choque baixa expansiva no impacto (Ato 1 -> início Ato 2)
  if st.impactWaveU > 0.01 and st.impactWaveU < 0.99 then
    local u = st.impactWaveU
    local ez = 1.0 - (1.0 - u) * (1.0 - u)
    local ringR = 20 + ez * 225
    vg.setStrokeColor(pal.crystalBright, (1.0 - u) * 0.62)
    vg.setLineWidth(3.6 * (1.0 - u) + 0.9)
    vg.strokeCircle(0, 0, ringR, 30)
  end

  vg.pop()
end

local function drawFallenRelicPile(st, pal, gr)
  if st.groundPileAlpha <= 0.01 then return end
  vg.push()
  vg.translate(-12 + st.pileShakeX, M.GROUND_Y - st.pileLift)
  if st.groundPileAlpha < 0.999 then
    vg.mulAlpha(st.groundPileAlpha)
  end

  -- Capa carvão rasgada desabada (pentágono convexo + dobras + pontas rasgadas)
  POLY_PENT[1],  POLY_PENT[2]  = -68,   2
  POLY_PENT[3],  POLY_PENT[4]  = -30, -22
  POLY_PENT[5],  POLY_PENT[6]  =  24, -20
  POLY_PENT[7],  POLY_PENT[8]  =  64,   1
  POLY_PENT[9],  POLY_PENT[10] =   0,  14
  drawClothPanel(POLY_PENT, 10, gr.cloakBack, -68, -22, 64, 14, pal, 1.8, 3, 5, pal.robeRim)

  POLY_QUAD[1], POLY_QUAD[2] = -60,  -1
  POLY_QUAD[3], POLY_QUAD[4] = -32, -18
  POLY_QUAD[5], POLY_QUAD[6] = -10,  -6
  POLY_QUAD[7], POLY_QUAD[8] = -34,   8
  drawClothPanel(POLY_QUAD, 8, pal.robeMid, -60, -18, -10, 8, pal, 1.5, 1, 3, pal.robeRim)

  POLY_QUAD[1], POLY_QUAD[2] =  12, -16
  POLY_QUAD[3], POLY_QUAD[4] =  34, -14
  POLY_QUAD[5], POLY_QUAD[6] =  56,   2
  POLY_QUAD[7], POLY_QUAD[8] =  24,   9
  drawClothPanel(POLY_QUAD, 8, pal.robeDeep, 12, -16, 56, 9, pal, 1.5, nil, nil, nil)

  POLY_TRI[1], POLY_TRI[2] = -46, 5; POLY_TRI[3], POLY_TRI[4] = -26, 7; POLY_TRI[5], POLY_TRI[6] = -38, 17
  drawClothPanel(POLY_TRI, 6, pal.robeDeep, -46, 5, -26, 17, pal, 1.25, nil, nil, nil)
  POLY_TRI[1], POLY_TRI[2] = -10, 10; POLY_TRI[3], POLY_TRI[4] = 10, 10; POLY_TRI[5], POLY_TRI[6] = -2, 20
  drawClothPanel(POLY_TRI, 6, pal.robeVoid, -10, 10, 10, 20, pal, 1.25, nil, nil, nil)
  POLY_TRI[1], POLY_TRI[2] = 28, 6; POLY_TRI[3], POLY_TRI[4] = 48, 4; POLY_TRI[5], POLY_TRI[6] = 42, 16
  drawClothPanel(POLY_TRI, 6, pal.robeDeep, 28, 4, 48, 16, pal, 1.25, nil, nil, nil)

  -- 2 ossos longos de perna caídos
  for i = 1, #GROUND_LONG_BONES do
    local b = GROUND_LONG_BONES[i]
    mats.drawAnatomicalBone(b.x0, b.y0, b.x1, b.y1, b.w, b.c0, b.c1, pal, false, (i == 1) and -1 or 1, 0.95)
  end

  -- 3 costelas soltas repousando sobre o manto
  for ri = 1, #GROUND_RIBS do
    local rb = GROUND_RIBS[ri]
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

  -- Crânio anatômico deitado sobre o manto até assumir a subida no Ato 2 (p = 0.30)
  if st.pileSkullVisible then
    vg.push()
    vg.translate(-14, -12)
    vg.rotate(-0.28)
    vg.scale(1.38, 1.38)

    POLY_HEX[1],  POLY_HEX[2]  = -5.4, 0.5
    POLY_HEX[3],  POLY_HEX[4]  =  5.4, 0.5
    POLY_HEX[5],  POLY_HEX[6]  =  4.7, 4.6
    POLY_HEX[7],  POLY_HEX[8]  =  2.4, 8.3
    POLY_HEX[9],  POLY_HEX[10] = -2.4, 8.3
    POLY_HEX[11], POLY_HEX[12] = -4.7, 4.6
    vg.setFillColor(pal.boneRecessedDark)
    tracePolyN(POLY_HEX, 12); vg.fill()
    vg.setStrokeColor(pal.boneInk); vg.setLineWidth(0.95); vg.stroke()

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

    vg.setFillColor(pal.boneRecessedDark, 0.72)
    vg.fillEllipse(-4.9, 2.4, 1.55, 1.25,  0.45, 8)
    vg.fillEllipse( 4.9, 2.4, 1.55, 1.25, -0.45, 8)

    POLY_TRI[1], POLY_TRI[2] = 0.6, -2.5
    POLY_TRI[3], POLY_TRI[4] = 6.6,  0.1
    POLY_TRI[5], POLY_TRI[6] = 4.1,  4.7
    vg.setFillColor(pal.boneShadow, 0.28)
    tracePolyN(POLY_TRI, 6); vg.fill()

    vg.setStrokeColor(pal.boneInk); vg.setLineWidth(1.05)
    vg.beginPath()
    vg.arc(0, -4.5, 6.3, PI * 1.06, PI * 1.94, false, 14)
    vg.lineTo( 6.4, -3.6); vg.lineTo( 6.8,  0.1); vg.lineTo( 4.7,  2.5); vg.lineTo( 4.1,  4.8)
    vg.lineTo(-4.1,  4.8); vg.lineTo(-4.7,  2.5); vg.lineTo(-6.8,  0.1); vg.lineTo(-6.4, -3.6)
    vg.closePath(); vg.stroke()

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
  end

  vg.pop()
end

local function drawStoneChips(p, fc, pal)
  for i = 1, #STONE_CHIPS do
    local s = STONE_CHIPS[i]
    if p >= s.tStart and p <= s.tStart + s.tDur then
      local u = seg(p, s.tStart, s.tStart + s.tDur)
      local sx = s.ox + cos(s.ang) * s.dist * u
      local sy = s.oy + sin(s.ang) * s.dist * 0.42 * u - sin(u * PI) * s.lift + u * u * 34
      local fade = 1.0 - smoothstep(seg(u, 0.56, 1.0))
      local fillCol = s.isBoneTint and pal.boneMid or pal.robeMid
      local rimCol = s.isBoneTint and pal.boneInk or pal.steelInk

      vg.push()
      vg.translate(sx, sy)
      vg.rotate(s.spin * u * 2.8 + fc * 0.04)
      POLY_TRI[1], POLY_TRI[2] = 0, -s.sz * 1.15
      POLY_TRI[3], POLY_TRI[4] = s.sz * 0.78, s.sz * 0.62
      POLY_TRI[5], POLY_TRI[6] = -s.sz * 0.72, s.sz * 0.46
      vg.setFillColor(fillCol, fade)
      tracePolyN(POLY_TRI, 6); vg.fill()
      vg.setStrokeColor(rimCol, fade * 0.88)
      vg.setLineWidth(0.95)
      vg.stroke()
      vg.pop()
    end
  end
end

local function drawScytheFlourishArc(sc, p, fc, pal)
  local a = clamp01(sc.slashAlpha or 0)
  if a <= 0.01 or p < 0.74 or p > 0.86 then return end

  for q = 0, 8 do
    local tp = max(0.73, p - (q / 8) * 0.044)
    local sx, sy, rot = evalAct4ScythePose(tp)
    local tx, ty = evalScytheBladeTip(sx, sy, rot)
    SLASH_PTS[q * 2 + 1] = tx
    SLASH_PTS[q * 2 + 2] = ty
  end

  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")

  -- 1. Sombra obsidiana afilada ancorada à trajetória real da ponta da lâmina
  for q = 0, 7 do
    local t = 1.0 - (q / 8)
    vg.setStrokeColor(pal.robeInk, 0.65 * a * t * t)
    vg.setLineWidth(max(0.6, 5.4 * t))
    vg.beginPath()
    vg.moveTo(SLASH_PTS[q * 2 + 1], SLASH_PTS[q * 2 + 2])
    vg.lineTo(SLASH_PTS[(q + 1) * 2 + 1], SLASH_PTS[(q + 1) * 2 + 2])
    vg.stroke()
  end

  -- 2. Corpo crescente carmesim afilado
  for q = 0, 6 do
    local t = 1.0 - (q / 7)
    vg.setStrokeColor(pal.scytheBladeLit, 0.90 * a * t)
    vg.setLineWidth(max(0.5, 2.8 * t))
    vg.beginPath()
    vg.moveTo(SLASH_PTS[q * 2 + 1], SLASH_PTS[q * 2 + 2])
    vg.lineTo(SLASH_PTS[(q + 1) * 2 + 1], SLASH_PTS[(q + 1) * 2 + 2])
    vg.stroke()
  end

  -- 3. Fio especular brilhante afilado na crista do golpe
  for q = 0, 3 do
    local t = 1.0 - (q / 4)
    vg.setStrokeColor(pal.scytheBladeGlint, 0.96 * a * t)
    vg.setLineWidth(max(0.4, 1.25 * t))
    vg.beginPath()
    vg.moveTo(SLASH_PTS[q * 2 + 1], SLASH_PTS[q * 2 + 2])
    vg.lineTo(SLASH_PTS[(q + 1) * 2 + 1], SLASH_PTS[(q + 1) * 2 + 2])
    vg.stroke()
  end

  -- 3 faíscas losangulares discretas saindo tangencialmente da ponta atual
  local ddx = SLASH_PTS[1] - SLASH_PTS[3]
  local ddy = SLASH_PTS[2] - SLASH_PTS[4]
  local dlen = max(0.01, sqrt(ddx * ddx + ddy * ddy))
  local tx, ty = ddx / dlen, ddy / dlen
  local nx, ny = -ty, tx
  for k = 0, 2 do
    local travel = (fc * 0.16 + k * 0.65) % 1.0
    local side = (k == 1) and 4.0 or ((k == 2) and -4.0 or 0.5)
    local sx = SLASH_PTS[1] + tx * (2.0 + travel * 7.0) + nx * side
    local sy = SLASH_PTS[2] + ty * (2.0 + travel * 7.0) + ny * side
    local dr = ((k == 0) and 2.3 or ((k == 1) and 1.8 or 1.5)) * a
    drawDiamond(sx, sy, dr * 0.85, dr * 1.35, (k == 1) and pal.scytheBladeHi or pal.scytheBladeGlint, 0.92 * a, nil, 0)
  end

  vg.pop()
end

local function drawFinalSepulchralWave(st, pal)
  local u = st.outWaveU or 0
  if u <= 0.01 or u >= 0.99 then return end
  local ez = 1.0 - (1.0 - u) * (1.0 - u)
  local a = 1.0 - u
  local r1 = 76.0 + ez * 290.0
  local r2 = 42.0 + ez * 195.0

  vg.push()
  vg.translate(0, M.GROUND_Y)
  vg.scale(1, 0.42)

  -- Anel de contraste escuro + principal ciano sepulcral
  vg.setStrokeColor(pal.steelInk, 0.68 * a)
  vg.setLineWidth(max(1.2, 6.4 * a))
  vg.strokeCircle(0, 0, r1, 40)

  vg.setStrokeColor(pal.crystalMid, 0.84 * a)
  vg.setLineWidth(max(0.9, 3.0 * a))
  vg.strokeCircle(0, 0, r1, 40)

  -- Eco interno limpo
  vg.setStrokeColor(pal.crystalBright, 0.62 * a)
  vg.setLineWidth(max(0.7, 1.5 * a))
  vg.strokeCircle(0, 0, r2, 34)

  -- 8 traços radiais curtos discretos
  vg.push()
  vg.setLineCap("round")
  vg.setStrokeColor(pal.crystalHigh, 0.70 * a)
  vg.setLineWidth(max(0.7, 1.4 * a))
  vg.beginPath()
  for k = 0, 7 do
    local ang = k * (TAU / 8) + 0.22
    local isLong = (k % 2 == 0)
    local rr0 = max(18.0, r1 - (isLong and 18.0 or 11.0))
    local rr1 = r1 + (isLong and 20.0 or 11.0)
    vg.moveTo(cos(ang) * rr0, sin(ang) * rr0)
    vg.lineTo(cos(ang) * rr1, sin(ang) * rr1)
  end
  vg.stroke()
  vg.pop()

  vg.pop()
end

local function drawLanternIgnitionBursts(p, pal)
  for i = 1, 3 do
    local slot = INTRO_LANTERN_SLOTS[i]
    if slot and slot.active then
      local startP = 0.735 + (i - 1) * 0.022
      local uL = seg(p, startP, startP + 0.095)
      if uL > 0.02 and uL < 0.52 then
        local bu = seg(uL, 0.02, 0.52)
        local a = (1.0 - bu) * 0.86
        local lx = cos(slot.angle) * slot.dist
        local ly = mats.LANTERN_ORBIT_Y + sin(slot.angle) * slot.dist * mats.LANTERN_ORBIT_ASPECT + slot.sway
        local r = 10.0 + bu * 32.0
        vg.setStrokeColor(pal.crystalBright, a)
        vg.setLineWidth(max(0.7, 2.2 * (1.0 - bu)))
        vg.strokeCircle(lx, ly, r, 18)
        local stSz = (1.0 - bu * 0.65) * 9.5
        drawDiamond(lx, ly, stSz * 0.28, stSz, pal.crystalGlint, a, nil, 0)
        drawDiamond(lx, ly, stSz, stSz * 0.28, pal.crystalGlint, a, nil, 0)
      end
    end
  end
end

-- ============================================================================
-- 5. Avaliadores dos 5 Atos (Atos 1–2 completos; ganchos limpos p/ Fase 3)
-- ============================================================================
local function evalAct1(p, fc, _pose, sc, st)
  st.mistAlpha = smoothstep(seg(p, 0.00, 0.08))
  st.sealAlpha = smoothstep(seg(p, 0.00, 0.12))
  st.sealGrow = smoothstep(seg(p, 0.00, 0.14))
  st.groundPileAlpha = smoothstep(seg(p, 0.00, 0.07))
  st.pileSkullVisible = true
  st.bodyAlpha = 0.0

  sc.visible = true
  sc.scale = 1.0
  sc.alpha = smoothstep(seg(p, 0.00, 0.04))
  sc.drawBehindBody = false

  if p < 0.13 then
    local u = seg(p, 0.00, 0.13)
    local fall = u * u
    sc.x = lerp(M.EMBED_CENTER_X + 36.0, M.EMBED_CENTER_X, fall)
    sc.y = lerp(-215.0, M.EMBED_CENTER_Y, fall)
    sc.rot = lerp(M.EMBED_ROT + 0.92, M.EMBED_ROT, smoothstep(u))
    sc.isEmbedded = (u >= 0.88)
    st.crackGrow = 0.0
    st.crackAlpha = 0.0
    st.impactWaveU = 0.0
    st.pileShakeX = 0.0
  else
    local u = seg(p, 0.13, 0.18)
    local sway = sin(u * PI * 3.5) * 0.075 * (1.0 - u)
    sc.x = M.EMBED_CENTER_X
    sc.y = M.EMBED_CENTER_Y
    sc.rot = M.EMBED_ROT + sway
    sc.isEmbedded = true
    st.crackGrow = smoothstep(seg(p, 0.13, 0.175))
    st.crackAlpha = 1.0
    st.impactWaveU = seg(p, 0.13, 0.25)
    st.pileShakeX = sin(fc * 2.4) * 3.2 * (1.0 - u)
  end
end

local function evalAct2(p, _fc, pose, sc, st)
  st.mistAlpha = 1.0
  st.sealAlpha = 1.0
  st.sealGrow = 1.0
  st.crackGrow = 1.0
  st.crackAlpha = 1.0
  st.impactWaveU = (p < 0.25) and seg(p, 0.13, 0.25) or 0.0

  sc.visible = true
  sc.x = M.EMBED_CENTER_X
  sc.y = M.EMBED_CENTER_Y
  sc.scale = 1.0
  sc.alpha = 1.0
  sc.isEmbedded = true
  sc.drawBehindBody = false
  local resSway = 0.0
  if p < 0.22 then
    local ru = seg(p, 0.18, 0.22)
    resSway = sin(ru * PI * 2.0) * 0.018 * (1.0 - ru)
  end
  sc.rot = M.EMBED_ROT + resSway

  st.groundPileAlpha = 1.0 - smoothstep(seg(p, 0.20, 0.34))
  st.pileLift = smoothstep(seg(p, 0.18, 0.34)) * 18.0
  st.pileSkullVisible = (p < 0.30)
  st.bodyAlpha = 1.0

  pose.useLegIK = true
  pose.shadowAlpha = smoothstep(seg(p, 0.18, 0.30))
  pose.shadowScaleX = lerp(1.18, 1.05, seg(p, 0.18, 0.42))

  -- Pernas & pelve em ajoelhamento assimétrico de 3 pontos (sem pernas de sapo)
  local uLeg = smoothstep(seg(p, 0.18, 0.30))
  pose.legsAlpha = smoothstep(seg(p, 0.18, 0.24))
  pose.pelvisAlpha = smoothstep(seg(p, 0.18, 0.25))
  pose.pelvisX = lerp(-6.0, -4.0, uLeg)
  pose.pelvisY = lerp(21.0, 12.5, uLeg)
  pose.pelvisRot = lerp(-0.10, 0.06, uLeg)
  pose.footLX = lerp(-19.5, -18.5, uLeg); pose.footLY = 60.0; pose.footLRot = lerp(-0.10, -0.06, uLeg); pose.kneeBendL = -1
  pose.footRX = lerp( 12.5,  14.5, uLeg); pose.footRY = 60.0; pose.footRRot = lerp( 0.08,  0.04, uLeg); pose.kneeBendR = -1

  -- Empilhamento em chicote das 4 vértebras lombares (L3 base -> T12 topo)
  pose.spineAlpha = 1.0
  for i = 1, 4 do
    local rank = 4 - i
    local vStart = 0.21 + rank * 0.028
    local vu = seg(p, vStart, vStart + 0.065)
    local vez = smoothstep(vu)
    local snap = sin(vu * PI) * 2.4 * ((i % 2 == 0) and 1 or -1)
    pose.vertAlpha[i] = clamp01(vu * 2.2)
    pose.vertDY[i] = lerp(14.0, 0.0, vez) - sin(vu * PI) * 2.2
    pose.vertDX[i] = lerp((i % 2 == 0) and -3.5 or 3.5, 0.0, vez) + snap
  end

  -- Caixa torácica, manto traseiro e xale drapeado com inércia de tecido
  local uTorso = smoothstep(seg(p, 0.26, 0.36))
  pose.cloakAlpha = smoothstep(seg(p, 0.23, 0.31))
  pose.torsoAlpha = smoothstep(seg(p, 0.26, 0.33))
  pose.shawlAlpha = smoothstep(seg(p, 0.29, 0.36))
  pose.torsoX = lerp(-2.0, 1.5, uTorso)
  pose.torsoY = lerp(12.0, 0.0, uTorso)
  pose.torsoLean = lerp(0.42, 0.28, uTorso)
  pose.cloakLift = sin(seg(p, 0.23, 0.38) * PI) * 6.5
  pose.shawlLift = sin(seg(p, 0.29, 0.41) * PI) * 4.5

  -- Crânio e capuz sólidos já em p = 0.34 (com estalo cervical lateral dramático)
  pose.skullAlpha = smoothstep(seg(p, 0.27, 0.315))
  pose.hoodAlpha = smoothstep(seg(p, 0.285, 0.335))
  if p < 0.335 then
    local uh = smoothstep(seg(p, 0.27, 0.335))
    local tx, ty = 0.0, mats.SKULL_LOCAL_Y
    if BODY_PARTS and BODY_PARTS.transformTorsoPoint then
      tx, ty = BODY_PARTS.transformTorsoPoint(0, mats.SKULL_LOCAL_Y, pose, 0, 0)
    end
    pose.headDetached = true
    pose.headX = lerp(-10.0, tx, uh)
    pose.headY = lerp(52.0, ty, uh)
    pose.headTilt = lerp(-0.32, 0.36, uh)
    pose.skullTilt = 0.0
    pose.jawDrop = 0.0
  else
    pose.headDetached = false
    pose.headX = 0.0
    pose.headY = 0.0
    if p < 0.375 then
      local us = smoothstep(seg(p, 0.335, 0.375))
      pose.headTilt = lerp(0.36, -0.20, us)
    else
      local us = smoothstep(seg(p, 0.375, 0.42))
      pose.headTilt = lerp(-0.20, 0.06, us)
    end
    pose.skullTilt = sin(seg(p, 0.335, 0.41) * PI) * -0.10
    pose.jawDrop = sin(seg(p, 0.35, 0.415) * PI) * 0.22
  end

  -- Braços despertando visíveis já em p = 0.34, prontos para a alavanca do Ato 3
  local uArm = smoothstep(seg(p, 0.295, 0.42))
  pose.armsAlpha = smoothstep(seg(p, 0.295, 0.34))
  pose.armRMode = "OPEN"
  pose.armRX = lerp(12.0, 21.0, uArm)
  pose.armRY = lerp(14.0,  5.0, uArm)
  pose.armRBend = 1
  pose.armRRot = lerp(0.35, -0.18, uArm)
  pose.armLMode = "OPEN"
  pose.armLX = lerp(-18.0, -28.0, uArm)
  pose.armLY = lerp( 16.0,  12.0, uArm)
  pose.armLBend = 1
  pose.armLRot = lerp(-0.18, -0.32, uArm)
end

-- Ato 3 (0.42–0.66): Alavanca de Corpo Inteiro (mão direita na haste + apoio esquerdo -> de pé)
local function evalAct3(p, _fc, pose, sc, st)
  st.mistAlpha = 1.0
  st.sealAlpha = 1.0
  st.sealGrow = 1.0
  st.crackGrow = 1.0
  st.crackAlpha = 1.0
  st.groundPileAlpha = 0.0
  st.bodyAlpha = 1.0

  sc.visible = true
  sc.x = M.EMBED_CENTER_X
  sc.y = M.EMBED_CENTER_Y
  sc.rot = M.EMBED_ROT
  sc.scale = 1.0
  sc.alpha = 1.0
  sc.isEmbedded = true
  sc.drawBehindBody = false

  pose.useLegIK = true
  pose.shadowAlpha = 1.0
  pose.spineAlpha = 1.0
  pose.legsAlpha = 1.0
  pose.pelvisAlpha = 1.0
  pose.torsoAlpha = 1.0
  pose.cloakAlpha = 1.0
  pose.shawlAlpha = 1.0
  pose.armsAlpha = 1.0
  pose.skullAlpha = 1.0
  pose.hoodAlpha = 1.0

  if p < 0.51 then
    local u = smoothstep(seg(p, 0.42, 0.51))
    pose.pelvisX = lerp(-4.0, -2.5, u)
    pose.pelvisY = lerp(12.5, 11.5, u)
    pose.pelvisRot = lerp(0.06, 0.04, u)
    pose.footLX = -18.5; pose.footLY = 60.0; pose.footLRot = -0.06; pose.kneeBendL = -1
    pose.footRX =  14.5; pose.footRY = 60.0; pose.footRRot =  0.04; pose.kneeBendR = -1
    pose.torsoX = lerp(1.5, 1.0, u)
    pose.torsoY = 0.0
    pose.torsoLean = lerp(0.28, 0.24, u)
    pose.headTilt = lerp(0.06, -0.04, u)
    pose.jawDrop = 0.0

    local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, -28.0)
    pose.armRX = lerp(21.0, gxR, u)
    pose.armRY = lerp(5.0, gyR, u)
    pose.armRBend = 1
    if u >= 0.70 then
      pose.armRMode = "GRIP"
      pose.armRRot = sc.rot
      sc.handRGrip = true
      sc.handRGripY = -28.0
    else
      pose.armRMode = "OPEN"
      pose.armRRot = lerp(-0.18, sc.rot, u)
      sc.handRGrip = false
    end

    pose.armLMode = "OPEN"
    pose.armLX = lerp(-28.0, -29.5, u)
    pose.armLY = lerp(12.0, 9.5, u)
    pose.armLRot = lerp(-0.32, -0.40, u)
    pose.armLBend = 1
  else
    local u = smoothstep(seg(p, 0.51, 0.66))
    pose.pelvisX = lerp(-2.5, 1.5, u)
    pose.pelvisY = lerp(11.5, 2.0, u)
    pose.pelvisRot = lerp(0.04, 0.02, u)
    pose.footLX = lerp(-18.5, -10.5, u); pose.footLY = 60.0; pose.footLRot = lerp(-0.06, -0.02, u); pose.kneeBendL = -1
    pose.footRX = lerp( 14.5,  10.5, u); pose.footRY = 60.0; pose.footRRot = lerp( 0.04,  0.02, u); pose.kneeBendR = -1
    pose.torsoX = lerp(1.0, 1.5, u)
    pose.torsoY = 0.0
    pose.torsoLean = lerp(0.24, 0.14, u)
    pose.cloakLift = sin(u * PI) * -3.5
    pose.shawlLift = sin(u * PI) * 2.5
    pose.headTilt = lerp(-0.04, -0.08, u)
    pose.jawDrop = 0.0

    local gripY = lerp(-28.0, -22.0, u)
    local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, gripY)
    pose.armRMode = "GRIP"
    pose.armRX = gxR
    pose.armRY = gyR
    pose.armRRot = sc.rot
    pose.armRBend = 1
    sc.handRGrip = true
    sc.handRGripY = gripY

    pose.armLMode = "OPEN"
    pose.armLX = lerp(-29.5, -21.0, u)
    pose.armLY = lerp(9.5, 4.0, u)
    pose.armLRot = lerp(-0.40, -0.50, u)
    pose.armLBend = 1
  end
end

-- Ato 4 (0.66–0.86): Arrancada em 2 Mãos, Arco acima do Capuz & Acender das Lanternas
local function evalAct4(p, fc, pose, sc, st)
  st.mistAlpha = 1.0
  st.groundPileAlpha = 0.0
  st.bodyAlpha = 1.0

  pose.useLegIK = true
  pose.shadowAlpha = 1.0
  pose.spineAlpha = 1.0
  pose.legsAlpha = 1.0
  pose.pelvisAlpha = 1.0
  pose.torsoAlpha = 1.0
  pose.cloakAlpha = 1.0
  pose.shawlAlpha = 1.0
  pose.armsAlpha = 1.0
  pose.skullAlpha = 1.0
  pose.hoodAlpha = 1.0

  sc.visible = true
  sc.scale = 1.0
  sc.alpha = 1.0
  sc.drawBehindBody = false

  if p < 0.73 then
    local u = smoothstep(seg(p, 0.66, 0.73))
    local strain = seg(p, 0.695, 0.73)
    local jitterX = (strain > 0.01) and (sin(fc * 2.9) * 1.1 * strain) or 0.0
    local jitterY = (strain > 0.01) and (cos(fc * 3.4) * 0.8 * strain) or 0.0

    st.sealAlpha = 1.0
    st.sealGrow = 1.0
    st.crackGrow = 1.0 + strain * 0.16
    st.crackAlpha = 1.0

    sc.x = M.EMBED_CENTER_X + jitterX * 0.6
    sc.y = M.EMBED_CENTER_Y - strain * 3.5
    sc.rot = M.EMBED_ROT - strain * 0.05
    sc.isEmbedded = true

    pose.pelvisX = lerp(1.5, 4.0, u) + jitterX * 0.4
    pose.pelvisY = lerp(2.0, 3.5, u) + jitterY * 0.4
    pose.pelvisRot = 0.02
    pose.footLX = -10.5; pose.footLY = 60.0; pose.footLRot = -0.02; pose.kneeBendL = -1
    pose.footRX =  10.5; pose.footRY = 60.0; pose.footRRot =  0.02; pose.kneeBendR = -1
    pose.torsoX = lerp(1.5, 2.5, u)
    pose.torsoY = 0.0
    pose.torsoLean = lerp(0.14, 0.20, u) - strain * 0.06
    pose.headTilt = lerp(-0.08, 0.04, u)
    pose.jawDrop = strain * 0.16

    local rGripY = lerp(-22.0, -20.0, u)
    local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, rGripY)
    pose.armRMode = "GRIP"
    pose.armRX = gxR
    pose.armRY = gyR
    pose.armRRot = sc.rot
    pose.armRBend = 1
    sc.handRGrip = true
    sc.handRGripY = rGripY

    local gxL, gyL = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, -32.0)
    pose.armLInFront = true
    pose.armLX = lerp(-21.0, gxL, u)
    pose.armLY = lerp(4.0, gyL, u)
    pose.armLBend = -1
    if u >= 0.70 then
      pose.armLMode = "GRIP"
      pose.armLRot = sc.rot
      sc.handLGrip = true
      sc.handLGripY = -32.0
    else
      pose.armLMode = "OPEN"
      pose.armLRot = lerp(-0.50, sc.rot - 0.35, u)
      sc.handLGrip = false
    end
  else
    local u = seg(p, 0.73, 0.86)
    local ez = smoothstep(u)
    local uUp = smoothstep(seg(u, 0.0, 0.50))
    local uSweep = smoothstep(seg(u, 0.50, 1.0))

    st.sealAlpha = 1.0 - smoothstep(seg(p, 0.80, 0.94))
    st.sealGrow = 1.0
    st.crackGrow = 1.16
    st.crackAlpha = 1.0 - smoothstep(seg(p, 0.78, 0.92))
    st.lanternReveal = smoothstep(seg(p, 0.735, 0.86))

    sc.isEmbedded = false
    sc.x, sc.y, sc.rot = evalAct4ScythePose(p)

    local slU = seg(p, 0.74, 0.855)
    sc.slashAlpha = sin(slU * PI)

    pose.pelvisX = lerp(4.0, 0.0, ez)
    pose.pelvisY = lerp(3.5, 0.0, ez)
    pose.pelvisRot = lerp(0.02, 0.0, ez)
    pose.footLX = lerp(-10.5, -9.2, ez); pose.footLY = 60.0; pose.footLRot = lerp(-0.02, 0.0, ez); pose.kneeBendL = -1
    pose.footRX = lerp( 10.5,  9.2, ez); pose.footRY = 60.0; pose.footRRot = lerp( 0.02, 0.0, ez); pose.kneeBendR = -1
    pose.torsoX = lerp(2.5, 0.0, ez)
    pose.torsoY = 0.0
    pose.torsoLean = (u < 0.50) and lerp(0.14, -0.08, uUp) or lerp(-0.08, 0.02, uSweep)
    pose.cloakLift = sin(u * PI) * 8.0
    pose.shawlLift = sin(u * PI) * 5.5
    pose.headTilt = (u < 0.50) and lerp(0.04, -0.10, uUp) or lerp(-0.10, 0.0, uSweep)
    pose.jawDrop = sin(u * PI) * 0.24

    local rGripY = lerp(-20.0, 0.0, ez)
    local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, rGripY)
    pose.armRMode = "GRIP"
    pose.armRX = gxR
    pose.armRY = gyR
    pose.armRRot = sc.rot
    pose.armRBend = 1
    sc.handRGrip = true
    sc.handRGripY = rGripY

    if u < 0.24 then
      local gxL, gyL = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, -32.0)
      pose.armLInFront = true
      pose.armLMode = "GRIP"
      pose.armLX = gxL
      pose.armLY = gyL
      pose.armLRot = sc.rot
      pose.armLBend = -1
      sc.handLGrip = true
      sc.handLGripY = -32.0
    else
      local uRel = smoothstep(seg(u, 0.24, 0.50))
      pose.armLInFront = (uRel < 0.18)
      pose.armLMode = "OPEN"
      sc.handLGrip = false
      pose.armLX = lerp(18.0, -27.5, uRel) - sin(uRel * PI) * 4.0
      pose.armLY = lerp(-10.0, 8.5, uRel) - sin(uRel * PI) * 6.0
      pose.armLBend = 1
      pose.armLRot = lerp(-0.55, 0.12, uRel)
    end
  end
end

-- Ato 5 (0.86–1.00): O Veredito Silencioso & Convergência Zero-Pop para CHASE
local function evalAct5(p, _fc, pose, sc, st)
  st.mistAlpha = 1.0 - smoothstep(seg(p, 0.88, 0.99))
  st.sealAlpha = (p < 0.94) and (1.0 - smoothstep(seg(p, 0.80, 0.94))) or 0.0
  st.sealGrow = 1.0
  st.crackGrow = 1.16
  st.crackAlpha = (p < 0.92) and (1.0 - smoothstep(seg(p, 0.78, 0.92))) or 0.0
  st.groundPileAlpha = 0.0
  st.bodyAlpha = 1.0
  st.lanternReveal = 1.0
  st.outWaveU = seg(p, 0.86, 0.99)

  pose.shadowAlpha = 1.0
  pose.pelvisX = 0.0; pose.pelvisY = 0.0; pose.pelvisRot = 0.0
  pose.torsoX = 0.0; pose.torsoY = 0.0
  pose.spineAlpha = 1.0; pose.legsAlpha = 1.0; pose.pelvisAlpha = 1.0
  pose.torsoAlpha = 1.0; pose.cloakAlpha = 1.0; pose.shawlAlpha = 1.0
  pose.armsAlpha = 1.0; pose.skullAlpha = 1.0; pose.hoodAlpha = 1.0
  pose.armLInFront = false; pose.armRInFront = false
  pose.useLegIK = false

  sc.visible = true
  sc.scale = 1.0
  sc.alpha = 1.0
  sc.isEmbedded = false
  sc.drawBehindBody = false
  sc.handRGrip = true
  sc.handRGripY = 0.0
  sc.handLGrip = false

  if p < 0.94 then
    local u = seg(p, 0.86, 0.94)
    local ez = smoothstep(u)
    local overshoot = sin(u * PI) * (1.0 - u)
    sc.x = lerp(31.0, mats.SCYTHE_PIVOT_X, ez)
    sc.y = lerp(-17.0, mats.SCYTHE_PIVOT_Y, ez) + overshoot * 3.8
    sc.rot = lerp(-0.38, scythe.BASE_REST_ROT, ez) + overshoot * 0.10

    pose.torsoLean = lerp(0.02, 0.0, ez)
    pose.cloakLift = sin(u * PI) * -2.2
    pose.shawlLift = sin(u * PI) * -1.4
    pose.headTilt = sin(u * PI) * -0.05
    pose.jawDrop = sin(u * PI) * 0.40

    pose.armRMode = "GRIP"
    pose.armRX = sc.x
    pose.armRY = sc.y
    pose.armRRot = sc.rot
    pose.armRBend = 1

    pose.armLMode = "OPEN"
    pose.armLX = lerp(-27.5, -24.2, ez)
    pose.armLY = lerp(8.5, 12.5, ez)
    pose.armLRot = lerp(0.12, 0.0, ez)
    pose.armLBend = 1
  else
    sc.x = mats.SCYTHE_PIVOT_X
    sc.y = mats.SCYTHE_PIVOT_Y
    sc.rot = scythe.BASE_REST_ROT
    pose.useLegIK = false
    pose.torsoLean = 0.0
    pose.cloakLift = 0.0
    pose.shawlLift = 0.0
    pose.headTilt = 0.0
    pose.jawDrop = 0.0
    pose.armRMode = "DEFAULT"
    pose.armLMode = "DEFAULT"
  end
end

-- ============================================================================
-- 6. API Pública (getIntroFraming responsivo + draw + runUnitTest)
-- ============================================================================
function M.getIntroFraming(boss, baseZoom, viewW, viewH)
  local bz = baseZoom or 1.0
  local vw = viewW or 1280
  local vh = viewH or 720
  local isPortrait = vh > vw
  local dur = max(1, (boss and boss.introDuration) or M.DURATION)
  local p = clamp01(1.0 - (((boss and boss.introTimer) or 0) / dur))

  local zMult, focusYOff
  if p < 0.18 then
    local u = smoothstep(seg(p, 0.00, 0.18))
    zMult = isPortrait and lerp(0.92, 0.96, u) or lerp(0.94, 0.98, u)
    focusYOff = lerp(48.0, 42.0, u)
  elseif p < 0.42 then
    local u = smoothstep(seg(p, 0.18, 0.42))
    zMult = isPortrait and lerp(0.96, 0.90, u) or lerp(0.98, 0.92, u)
    focusYOff = lerp(42.0, 26.0, u)
  elseif p < 0.66 then
    local u = smoothstep(seg(p, 0.42, 0.66))
    zMult = isPortrait and lerp(0.90, 0.82, u) or lerp(0.92, 0.80, u)
    focusYOff = lerp(26.0, -8.0, u)
  elseif p < 0.86 then
    local u = smoothstep(seg(p, 0.66, 0.86))
    zMult = isPortrait and lerp(0.82, 0.76, u) or lerp(0.80, 0.68, u)
    focusYOff = isPortrait and lerp(-8.0, -16.0, u) or lerp(-8.0, -64.0, u)
  else
    local u = smoothstep(seg(p, 0.86, 1.00))
    zMult = isPortrait and lerp(0.76, 0.80, u) or lerp(0.68, 0.76, u)
    focusYOff = isPortrait and lerp(-16.0, -10.0, u) or lerp(-64.0, -16.0, u)
  end

  local fitW = max(0.4, (vw - 32) / 420)
  local fitH = max(0.4, (vh - 64) / 380)
  local targetZoom = max(0.4, min(bz * zMult, fitW, fitH))
  return targetZoom, (boss and boss.x) or 0, ((boss and boss.y) or 0) + focusYOff
end

function M.draw(e, frameCount)
  if not e then return end
  local fc = frameCount or 0
  local dur = max(1, e.introDuration or M.DURATION)
  local p = clamp01(1.0 - ((e.introTimer or 0) / dur))
  local facing = ((e.facing or 1) < 0) and -1 or 1
  local pal, gr = mats.PALS.p1, mats.GRADS.p1

  local pose = POSE_SCRATCH
  local sc = SCYTHE_SCRATCH
  local st = STAGE_SCRATCH
  resetPose(pose)
  resetScythe(sc)
  resetStage(st)

  MOCK_BODY.clothWavePhase = (fc * 0.018) % 1.0

  if p < 0.18 then
    evalAct1(p, fc, pose, sc, st)
  elseif p < 0.42 then
    evalAct2(p, fc, pose, sc, st)
  elseif p < 0.66 then
    evalAct3(p, fc, pose, sc, st)
  elseif p < 0.86 then
    evalAct4(p, fc, pose, sc, st)
  else
    evalAct5(p, fc, pose, sc, st)
  end

  local hasLanterns = syncIntroLanterns(e, p)
  local hasLanternFn = hasLanterns and BODY_PARTS and BODY_PARTS.lanternsLayer

  -- 1. Lanternas BACK fora do vg.scale(facing, 1) (alinhadas 1:1 ao CHASE)
  if hasLanternFn then
    vg.push()
    vg.translate(e.x or 0, e.y or 0)
    BODY_PARTS.lanternsLayer(INTRO_LANTERN_HOST, 0, fc, false, false, false, "BACK", pal, gr)
    vg.pop()
  end

  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  if facing == -1 then vg.scale(-1, 1) end

  -- 2. Palco sepulcral traseiro (névoa negra + selo sóbrio + fendas + onda final + pilha de ossos)
  drawGroundMist(st, fc, gr, false)
  drawSepulchralSeal(st, fc, pal)
  drawScytheImpactCracks(st, pal, fc)
  drawFinalSepulchralWave(st, pal)
  drawFallenRelicPile(st, pal, gr)

  -- 3. Corpo articulado + Rastro da foice + Foice livre + Mãos frontais (em BODY_SCALE = 1.80)
  vg.push()
  vg.scale(M.BODY_SCALE, M.BODY_SCALE)

  drawScytheFlourishArc(sc, p, fc, pal)

  if sc.visible and sc.drawBehindBody and sc.alpha > 0.01 then
    local pushedS = false
    if sc.alpha < 0.999 then vg.push(); vg.mulAlpha(sc.alpha); pushedS = true end
    scythe.drawFreeScythe(sc.x, sc.y, sc.rot, sc.scale, sc.isEmbedded, false, false, false, false, false)
    if pushedS then vg.pop() end
  end

  if st.bodyAlpha > 0.01 and BODY_PARTS and BODY_PARTS.drawBodyCore then
    local pushedB = false
    if st.bodyAlpha < 0.999 then vg.push(); vg.mulAlpha(st.bodyAlpha); pushedB = true end
    BODY_PARTS.drawBodyCore(MOCK_BODY, fc, 0, false, false, false, 0, pal, gr, false, nil, (p >= 0.985) and nil or pose)
    if pushedB then vg.pop() end
  end

  if sc.visible and not sc.drawBehindBody and sc.alpha > 0.01 then
    local pushedS = false
    if sc.alpha < 0.999 then vg.push(); vg.mulAlpha(sc.alpha); pushedS = true end
    scythe.drawFreeScythe(sc.x, sc.y, sc.rot, sc.scale, sc.isEmbedded, false, false, false, false, false)
    if sc.handRGrip then
      local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, sc.scale, sc.handRGripY)
      scythe.drawGripHandAt(gxR, gyR, sc.rot, 3.15, false, pal, false)
    end
    if sc.handLGrip then
      local gxL, gyL = scythe.getShaftPoint(sc.x, sc.y, sc.rot, sc.scale, sc.handLGripY)
      scythe.drawGripHandAt(gxL, gyL, sc.rot, 3.15, true, pal, false)
    end
    if pushedS then vg.pop() end
  end

  vg.pop()

  -- 4. Lascas de pedra/osso & névoa frontal sutil
  drawStoneChips(p, fc, pal)
  drawGroundMist(st, fc, gr, true)

  vg.pop()

  -- 5. Lanternas FRONT + Ignition Bursts fora do vg.scale(facing, 1)
  if hasLanternFn then
    vg.push()
    vg.translate(e.x or 0, e.y or 0)
    BODY_PARTS.lanternsLayer(INTRO_LANTERN_HOST, 0, fc, false, false, false, "FRONT", pal, gr)
    drawLanternIgnitionBursts(p, pal)
    vg.pop()
  end
end

-- ============================================================================
-- 7. Auto-teste Headless Zero-GC (NÃO executar antes da Fase 5!)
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
      actionState = "SPAWN_INTRO",
      introDuration = M.DURATION,
      introTimer = M.DURATION,
      lanterns = {
        { active = true, angle = 0.2, dist = mats.LANTERN_ORBIT_DIST, radius = 16, hp = 4000, maxHp = 4000, sway = 0, flickerPhase = 2.1 },
        { active = true, angle = 2.3, dist = mats.LANTERN_ORBIT_DIST, radius = 16, hp = 4000, maxHp = 4000, sway = 0, flickerPhase = 4.2 },
        { active = true, angle = 4.4, dist = mats.LANTERN_ORBIT_DIST, radius = 16, hp = 4000, maxHp = 4000, sway = 0, flickerPhase = 6.3 },
      },
    }

    -- Varredura de 20 instantes pelos 5 Atos em facing = 1 e facing = -1 + preservação de alpha
    for i = 0, 19 do
      local pv = i / 19
      mock.introTimer = M.DURATION * (1 - pv)
      mock.facing = (i % 2 == 0) and 1 or -1
      vg.reset(); vg.setAlpha(0.80)
      M.draw(mock, 20 + i * 10)
      assert(abs(vg.getAlpha() - 0.80) < 1e-4, "vg alpha leaked in intro frame " .. i)
    end
    assert(shadowCalls == 0, "Expected shadowCalls=0 in supremeReaperIntro, got " .. tostring(shadowCalls))

    -- Verificação de enquadramento responsivo Desktop e Mobile
    mock.introTimer = M.DURATION * 0.5
    local zD, xD, yD = M.getIntroFraming(mock, 1.0, 1280, 720)
    local zM, xM, yM = M.getIntroFraming(mock, 1.0, 390, 844)
    assert(zD >= 0.4 and xD == mock.x and type(yD) == "number", "Invalid Desktop getIntroFraming")
    assert(zM >= 0.4 and xM == mock.x and type(yM) == "number", "Invalid Mobile getIntroFraming")

    -- Verificação de convergência exata em p = 1.0 (Zero-Pop para CHASE)
    mock.introTimer = 0
    mock.facing = 1
    vg.reset()
    M.draw(mock, 360)
    assert(SCYTHE_SCRATCH.x == mats.SCYTHE_PIVOT_X, "Final scythe X mismatch")
    assert(SCYTHE_SCRATCH.y == mats.SCYTHE_PIVOT_Y, "Final scythe Y mismatch")
    assert(abs(SCYTHE_SCRATCH.rot - scythe.BASE_REST_ROT) < 1e-4, "Final scythe rot mismatch")
    assert(SCYTHE_SCRATCH.isEmbedded == false, "Final scythe must not be embedded")

    -- Zero-GC & Convexidade estrita por 120 frames
    local function runStep(f)
      mock.introTimer = M.DURATION * (1 - (((f - 1) % 120) / 119))
      mock.facing = ((f % 4) < 2) and 1 or -1
      vg.reset()
      M.draw(mock, f)
    end

    if jit and jit.off then jit.off(); jit.flush() end
    collectgarbage("collect")
    collectgarbage("collect")
    for w = 1, 120 do runStep(w) end

    love.math.triangulate = function(...)
      triCalls = triCalls + 1
      return origTri(...)
    end
    collectgarbage("stop")
    local memBefore = collectgarbage("count")
    for f = 1, 120 do runStep(120 + f) end
    local memAfter = collectgarbage("count")
    collectgarbage("restart")
    if prevJit and jit and jit.on then jit.on() end

    deltaKb = memAfter - memBefore
    if deltaKb < 0 then deltaKb = 0 end
    assert(triCalls == 0, "Expected tri=0 in supremeReaperIntro, got " .. tostring(triCalls))
    assert(deltaKb <= 0.15, string.format("Expected Zero-GC <= 0.15KB, got %.2fKB", deltaKb))
  end)

  collectgarbage("restart")
  if prevJit and jit and jit.on then jit.on() end
  love.math.triangulate = origTri
  vg.setShadow = origSetShadow
  lg.setCanvas(prevC)
  if testC then testC:release() end

  if not ok then
    print("[UNIT BOSS4 INTRO ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 INTRO ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d acts=5 facing=+-1", deltaKb, triCalls, shadowCalls))
  return true
end

return M
