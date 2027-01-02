-- love-app/src/render/bosses/supremeReaperIntro.lua
-- Boss 4 (fila de combate / bossId = 3): Thanatos, o Ceifador Supremo
-- Nova Introdução Articulada ("O Trono de Ossos Dourados" — 360f / 6.0s em 5 Atos):
--   Ato 1 (0.00–0.22): O Soberano Entronizado (sentado no Trono intacto, leve erguer de olhar)
--   Ato 2 (0.22–0.46): O Levantar (apoio na haste da foice, pés firmam na pedra)
--   Ato 3 (0.46–0.74): O Desmoronamento do Trono (pomo bate na pedra, 26 peças caem/quicam + título em 0.62)
--   Ato 4 (0.74–0.90): Início do Fade dos Ossos (0.0 -> 0.45) & Acender das 3 Lanternas + floreio
--   Ato 5 (0.90–1.00): Convergência Zero-Pop para CHASE (throneFade = 0.45 exato -> introThroneDebris)
-- 100% Zero-GC, estritamente convexo (tri = 0), zero vg.setShadow, zero vg.setLineDash.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.supremeReaperMaterials")
local scythe = require("src.render.bosses.supremeReaperScythe")
local throne = require("src.render.bosses.supremeReaperThrone")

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
M.DURATION = mats.INTRO_DURATION            -- 360f (6.0s)
M.BODY_SCALE = mats.BODY_SCALE              -- 1.80
M.FOOT_LOCAL_Y = mats.FOOT_LOCAL_Y          -- 74.0
M.GROUND_Y = M.FOOT_LOCAL_Y * M.BODY_SCALE  -- 133.2

-- Constantes legadas mantidas para compatibilidade com referências externas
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
local tracePolyN = mats.tracePolyN

local POLY_TRI  = mats.POLY.TRI
local POLY_QUAD = mats.POLY.QUAD

-- ============================================================================
-- 2. Tabelas Determinísticas Pré-Alocadas no Load (100% Zero-GC)
-- ============================================================================
local SLAM_WORLD_X = 45.0 * M.BODY_SCALE
local STONE_CHIPS = {}
for i = 1, 16 do
  local h1 = hashUnit(i * 3.19 + 0.23)
  local h2 = hashUnit(i * 6.41 + 0.57)
  local h3 = hashUnit(i * 8.77 + 0.91)
  local isCascade = (i > 10)
  STONE_CHIPS[i] = {
    ox = (isCascade and lerp(-64.0, 64.0, h1) or (SLAM_WORLD_X + (h1 - 0.5) * 28.0)),
    oy = M.GROUND_Y + (h2 - 0.5) * 8.0,
    ang = ((i - 1) * GOLDEN_ANGLE + (h1 - 0.5) * 0.45) % TAU,
    dist = isCascade and (54.0 + h2 * 82.0) or (46.0 + h2 * 78.0),
    lift = isCascade and (38.0 + h3 * 70.0) or (28.0 + h3 * 62.0),
    spin = ((i % 2 == 0) and 1 or -1) * (2.6 + h1 * 4.8),
    sz = 3.2 + h2 * 3.0,
    tStart = isCascade and (0.56 + h3 * 0.02) or (0.46 + h3 * 0.02),
    tDur = isCascade and (0.16 + h1 * 0.07) or (0.15 + h1 * 0.07),
    isGoldTint = (i % 2 == 0),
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

-- ============================================================================
-- 3. Scratch Tables Reutilizáveis por Frame (Zero-GC)
-- ============================================================================
local POSE_SCRATCH = {
  shadowAlpha = 1.0, shadowOffsetX = 0.0, shadowScaleX = 1.0,
  pelvisX = 0.0, pelvisY = 0.0, pelvisRot = 0.0, pelvisAlpha = 1.0,
  spineAlpha = 1.0, legsAlpha = 1.0,
  useLegIK = false,
  footLX = -9.2, footLY = 60.0, footLRot = 0.0, kneeBendL = 1, footLDepth = 0.0, footLLiftFrac = 0.0,
  footRX =  9.2, footRY = 60.0, footRRot = 0.0, kneeBendR = -1, footRDepth = 0.0, footRLiftFrac = 0.0,
  vertDX = { 0.0, 0.0, 0.0, 0.0 },
  vertDY = { 0.0, 0.0, 0.0, 0.0 },
  vertAlpha = { 1.0, 1.0, 1.0, 1.0 },
  torsoX = 0.0, torsoY = 0.0, torsoLean = 0.0, torsoAlpha = 1.0,
  cloakAlpha = 1.0, cloakLift = 0.0, cloakDragX = 0.0,
  shawlAlpha = 1.0, shawlLift = 0.0,
  armsAlpha = 1.0,
  armLMode = "DEFAULT", armLX = -24.2, armLY = 12.5, armLRot = 0.0, armLBend = 1, armLDir = -1, armLScale = 1.0, armLInFront = false,
  armRMode = "DEFAULT", armRX =  28.0, armRY = -14.0, armRRot = 0.0, armRBend = 1, armRDir = 1, armRScale = 1.0, armRInFront = false,
  scytheRGripX = nil, scytheRGripY = nil, scytheRGripRot = nil,
  scytheLGripX = nil, scytheLGripY = nil, scytheLGripRot = nil,
  headDetached = false, headX = 0.0, headY = 0.0, headTilt = 0.0, skullTilt = 0.0,
  jawDrop = 0.0, hoodAlpha = 1.0, skullAlpha = 1.0,
}

local SCYTHE_SCRATCH = {
  visible = true,
  x = 38.0,
  y = -12.0,
  rot = -0.14,
  scale = 1.0,
  isEmbedded = false,
  alpha = 1.0,
  drawBehindBody = false,
  handRGrip = false, handRGripY = 0.0,
  handLGrip = false, handLGripY = 0.0,
  slashAlpha = 0.0,
}

local STAGE_SCRATCH = {
  mistAlpha = 0.0,
  sealAlpha = 0.0, sealGrow = 0.0,
  throneMode = "INTACT",
  throneProg = 0.0,
  throneFade = 0.0,
  fissureGrow = 0.0,
  fissureAlpha = 0.0,
  impactWaveU = 0.0,
  impactX = 0.0,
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
  p.footLX = -9.2; p.footLY = 60.0; p.footLRot = 0.0; p.kneeBendL = 1; p.footLDepth = 0.0; p.footLLiftFrac = 0.0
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
  p.armLMode = "DEFAULT"; p.armLX = -24.2; p.armLY = 12.5; p.armLRot = 0.0; p.armLBend = 1; p.armLDir = -1; p.armLScale = 1.0; p.armLInFront = false
  p.armRMode = "DEFAULT"; p.armRX =  28.0; p.armRY = -14.0; p.armRRot = 0.0; p.armRBend = 1; p.armRDir = 1; p.armRScale = 1.0; p.armRInFront = false
  p.scytheRGripX = nil; p.scytheRGripY = nil; p.scytheRGripRot = nil
  p.scytheLGripX = nil; p.scytheLGripY = nil; p.scytheLGripRot = nil
  p.headDetached = false; p.headX = 0.0; p.headY = 0.0; p.headTilt = 0.0; p.skullTilt = 0.0
  p.jawDrop = 0.0; p.hoodAlpha = 1.0; p.skullAlpha = 1.0
end

local function resetScythe(sc)
  sc.visible = true
  sc.x = 38.0
  sc.y = -12.0
  sc.rot = -0.14
  sc.scale = 1.0
  sc.isEmbedded = false
  sc.alpha = 1.0
  sc.drawBehindBody = false
  sc.handRGrip = false; sc.handRGripY = 0.0
  sc.handLGrip = false; sc.handLGripY = 0.0
  sc.slashAlpha = 0.0
end

local function resetStage(st)
  st.mistAlpha = 0.0
  st.sealAlpha = 0.0; st.sealGrow = 0.0
  st.throneMode = "INTACT"; st.throneProg = 0.0; st.throneFade = 0.0
  st.fissureGrow = 0.0; st.fissureAlpha = 0.0
  st.impactWaveU = 0.0; st.impactX = 0.0
  st.bodyAlpha = 0.0
  st.outWaveU = 0.0
  st.lanternReveal = 0.0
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
local BLADE_TIP_LX = scythe.BLADE_TIP_X or -117.2
local BLADE_TIP_LY = scythe.BLADE_TIP_Y or -7.8

local function evalAct4ScythePose(tp)
  local u = seg(tp, 0.74, 0.90)
  if u < 0.48 then
    local uUp = smoothstep(seg(u, 0.0, 0.48))
    return lerp(36.0, 34.0, uUp) - sin(uUp * PI) * 8.0,
           lerp(-11.5, -22.0, uUp),
           lerp(-0.10, 0.22, uUp) - sin(uUp * PI) * 0.16
  else
    local uSweep = smoothstep(seg(u, 0.48, 1.0))
    return lerp(34.0, 31.0, uSweep),
           lerp(-22.0, -16.5, uSweep),
           lerp(0.22, -0.36, uSweep)
  end
end

local function evalScytheBladeTip(sx, sy, rot)
  local cr, sr = cos(rot), sin(rot)
  return sx + BLADE_TIP_LX * cr - BLADE_TIP_LY * sr,
         sy + BLADE_TIP_LX * sr + BLADE_TIP_LY * cr
end

local function syncIntroLanterns(e, p)
  if p < 0.74 then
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
      local startP = 0.74 + (i - 1) * 0.022
      local uL = seg(p, startP, startP + 0.10)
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
  local sealR = 118 * st.sealGrow
  local innerR = sealR * 0.78
  local rot = fc * 0.004

  vg.push()
  vg.translate(0, M.GROUND_Y)
  vg.scale(1, 0.42)
  vg.mulAlpha(st.sealAlpha)

  vg.setStrokeColor(pal.steelInk, 0.72)
  vg.setLineWidth(5.5)
  vg.strokeCircle(0, 0, sealR, 36)

  vg.setStrokeColor(pal.throneGoldLit, 0.58)
  vg.setLineWidth(2.0)
  vg.strokeCircle(0, 0, sealR, 36)

  vg.setStrokeColor(pal.crystalMid, 0.46)
  vg.setLineWidth(1.2)
  vg.strokeCircle(0, 0, innerR, 30)

  for i = 0, 11 do
    local a = rot + i * (TAU / 12)
    local rx = cos(a) * ((sealR + innerR) * 0.5)
    local ry = sin(a) * ((sealR + innerR) * 0.5)
    drawDiamond(rx, ry, 3.0, 4.2, (i % 3 == 0) and pal.throneGoldHi or pal.crystalHigh, 0.68, pal.throneInk, 0.75)
  end

  vg.pop()
end

local function drawPommelImpactWave(st, pal)
  local u = st.impactWaveU or 0.0
  if u <= 0.01 or u >= 0.99 then return end
  local ez = 1.0 - (1.0 - u) * (1.0 - u)
  local a = 1.0 - u
  local r1 = 22.0 + ez * 210.0
  local r2 = 12.0 + ez * 135.0

  vg.push()
  vg.translate(st.impactX or 0.0, M.GROUND_Y)
  vg.scale(1.0, 0.42)

  vg.setStrokeColor(pal.throneInk, 0.72 * a)
  vg.setLineWidth(max(1.0, 5.2 * a))
  vg.strokeCircle(0, 0, r1, 30)

  vg.setStrokeColor(pal.throneGoldLit, 0.80 * a)
  vg.setLineWidth(max(0.8, 2.4 * a))
  vg.strokeCircle(0, 0, r1, 30)

  vg.setStrokeColor(pal.crystalBright, 0.56 * a)
  vg.setLineWidth(max(0.7, 1.3 * a))
  vg.strokeCircle(0, 0, r2, 24)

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
      local fillCol = s.isGoldTint and pal.throneGoldLit or pal.throneStoneMid
      local rimCol = s.isGoldTint and pal.throneInk or pal.steelInk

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
  if a <= 0.01 or p < 0.74 or p > 0.90 then return end

  for q = 0, 8 do
    local tp = max(0.74, p - (q / 8) * 0.046)
    local sx, sy, rot = evalAct4ScythePose(tp)
    local tx, ty = evalScytheBladeTip(sx, sy, rot)
    SLASH_PTS[q * 2 + 1] = tx
    SLASH_PTS[q * 2 + 2] = ty
  end

  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")

  for q = 0, 7 do
    local t = 1.0 - (q / 8)
    vg.setStrokeColor(pal.robeInk, 0.65 * a * t * t)
    vg.setLineWidth(max(0.6, 5.4 * t))
    vg.beginPath()
    vg.moveTo(SLASH_PTS[q * 2 + 1], SLASH_PTS[q * 2 + 2])
    vg.lineTo(SLASH_PTS[(q + 1) * 2 + 1], SLASH_PTS[(q + 1) * 2 + 2])
    vg.stroke()
  end

  for q = 0, 6 do
    local t = 1.0 - (q / 7)
    vg.setStrokeColor(pal.scytheBladeLit, 0.90 * a * t)
    vg.setLineWidth(max(0.5, 2.8 * t))
    vg.beginPath()
    vg.moveTo(SLASH_PTS[q * 2 + 1], SLASH_PTS[q * 2 + 2])
    vg.lineTo(SLASH_PTS[(q + 1) * 2 + 1], SLASH_PTS[(q + 1) * 2 + 2])
    vg.stroke()
  end

  for q = 0, 3 do
    local t = 1.0 - (q / 4)
    vg.setStrokeColor(pal.scytheBladeGlint, 0.96 * a * t)
    vg.setLineWidth(max(0.4, 1.25 * t))
    vg.beginPath()
    vg.moveTo(SLASH_PTS[q * 2 + 1], SLASH_PTS[q * 2 + 2])
    vg.lineTo(SLASH_PTS[(q + 1) * 2 + 1], SLASH_PTS[(q + 1) * 2 + 2])
    vg.stroke()
  end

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

  vg.setStrokeColor(pal.steelInk, 0.68 * a)
  vg.setLineWidth(max(1.2, 6.4 * a))
  vg.strokeCircle(0, 0, r1, 40)

  vg.setStrokeColor(pal.crystalMid, 0.84 * a)
  vg.setLineWidth(max(0.9, 3.0 * a))
  vg.strokeCircle(0, 0, r1, 40)

  vg.setStrokeColor(pal.crystalBright, 0.62 * a)
  vg.setLineWidth(max(0.7, 1.5 * a))
  vg.strokeCircle(0, 0, r2, 34)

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
      local startP = 0.74 + (i - 1) * 0.022
      local uL = seg(p, startP, startP + 0.10)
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
-- 5. Avaliadores dos 5 Atos — "O Trono de Ossos Dourados"
-- ============================================================================
-- Ato 1 (0.00–0.22): O Soberano Entronizado
local function evalAct1(p, fc, pose, sc, st)
  st.mistAlpha = smoothstep(seg(p, 0.00, 0.08))
  st.sealAlpha = smoothstep(seg(p, 0.00, 0.14)) * 0.85
  st.sealGrow = smoothstep(seg(p, 0.00, 0.14))
  st.throneMode = "INTACT"
  st.throneProg = 0.0
  st.throneFade = 0.0
  st.bodyAlpha = 1.0

  throne.evalSeatedPose(pose, MOCK_BODY, fc, false, 1.0, 0.0)
  pose.headTilt = lerp(0.08, -0.02, smoothstep(seg(p, 0.10, 0.22)))

  sc.visible = true
  sc.x = 38.0
  sc.y = -12.0
  sc.rot = -0.14
  sc.scale = 1.0
  sc.alpha = 1.0
  sc.isEmbedded = false
  sc.drawBehindBody = false
  sc.handRGrip = true
  sc.handRGripY = 14.0

  local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, 14.0)
  pose.armRMode = "GRIP"
  pose.armRX = gxR
  pose.armRY = gyR
  pose.armRRot = sc.rot
  pose.armRBend = 1
  pose.armRInFront = false
end

-- Ato 2 (0.22–0.46): O Levantar
local function evalAct2(p, fc, pose, sc, st)
  st.mistAlpha = 1.0
  st.sealAlpha = 0.85
  st.sealGrow = 1.0
  st.throneMode = "INTACT"
  st.throneProg = 0.0
  st.throneFade = 0.0
  st.bodyAlpha = 1.0

  local uRise = seg(p, 0.22, 0.42)
  local sitBlend = 1.0 - smoothstep(uRise)
  throne.evalSeatedPose(pose, MOCK_BODY, fc, false, sitBlend, 0.0)
  pose.torsoLean = pose.torsoLean + sin(uRise * PI) * 0.16
  pose.headTilt = -sin(uRise * PI) * 0.08
  pose.armLX = pose.armLX - sin(uRise * PI) * 3.5

  local uLift = smoothstep(seg(p, 0.40, 0.46))
  sc.visible = true
  sc.x = lerp(38.0, 35.0, uLift)
  sc.y = lerp(-12.0, -24.0, uLift)
  sc.rot = lerp(-0.14, -0.06, uLift)
  sc.scale = 1.0
  sc.alpha = 1.0
  sc.isEmbedded = false
  sc.drawBehindBody = false

  local rGripY = lerp(14.0, 6.0, smoothstep(seg(p, 0.22, 0.46)))
  local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, rGripY)
  pose.armRMode = "GRIP"
  pose.armRX = gxR
  pose.armRY = gyR
  pose.armRRot = sc.rot
  pose.armRBend = 1
  pose.armRInFront = false
  sc.handRGrip = true
  sc.handRGripY = rGripY
end

-- Ato 3 (0.46–0.74): O Desmoronamento do Trono
local function evalAct3(p, _fc, pose, sc, st)
  st.mistAlpha = 1.0
  st.sealAlpha = 0.90
  st.sealGrow = 1.0
  st.bodyAlpha = 1.0

  st.throneMode = "COLLAPSE"
  st.throneProg = seg(p, 0.46, 0.72)
  st.throneFade = 0.0
  st.fissureGrow = smoothstep(seg(p, 0.46, 0.56))
  st.fissureAlpha = 1.0 - smoothstep(seg(p, 0.68, 0.90))
  st.impactWaveU = seg(p, 0.46, 0.60)
  st.impactX = SLAM_WORLD_X

  local uSlam = smoothstep(seg(p, 0.46, 0.49))
  local uRec = sin(seg(p, 0.49, 0.54) * PI) * -1.8
  sc.visible = true
  sc.x = lerp(35.0, 36.0, uSlam)
  sc.y = lerp(-24.0, -11.5, uSlam) + uRec
  sc.rot = lerp(-0.06, -0.10, uSlam)
  sc.scale = 1.0
  sc.alpha = 1.0
  sc.isEmbedded = false
  sc.drawBehindBody = false
  sc.handRGrip = true
  sc.handRGripY = 4.0

  pose.useLegIK = true
  pose.shadowAlpha = 1.0
  pose.shadowScaleX = 1.05
  pose.pelvisX = 0.0
  pose.pelvisY = 0.0
  pose.pelvisRot = 0.0
  pose.footLX = -9.2; pose.footLY = 60.0; pose.footLRot = 0.0; pose.kneeBendL = 1
  pose.footRX =  9.2; pose.footRY = 60.0; pose.footRRot = 0.0; pose.kneeBendR = -1
  pose.torsoX = 0.0
  pose.torsoY = 0.0
  pose.torsoLean = sin(seg(p, 0.46, 0.56) * PI) * 0.08
  pose.cloakLift = sin(seg(p, 0.46, 0.64) * PI) * 4.5
  pose.shawlLift = sin(seg(p, 0.46, 0.64) * PI) * 3.0
  pose.headTilt = -sin(seg(p, 0.46, 0.56) * PI) * 0.04
  pose.jawDrop = sin(seg(p, 0.62, 0.72) * PI) * 0.16

  local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, 4.0)
  pose.armRMode = "GRIP"
  pose.armRX = gxR
  pose.armRY = gyR
  pose.armRRot = sc.rot
  pose.armRBend = 1
  pose.armRInFront = false

  pose.armLMode = "OPEN"
  pose.armLX = -24.2
  pose.armLY = 12.5
  pose.armLRot = 0.0
  pose.armLBend = 1
  pose.armLInFront = false
end

-- Ato 4 (0.74–0.90): Início do Fade dos Ossos & Acender das Lanternas
local function evalAct4(p, _fc, pose, sc, st)
  local u = seg(p, 0.74, 0.90)
  local ez = smoothstep(u)
  local uUp = smoothstep(seg(u, 0.0, 0.48))
  local uSweep = smoothstep(seg(u, 0.48, 1.0))

  st.mistAlpha = 1.0
  st.sealAlpha = 0.90 * (1.0 - smoothstep(seg(p, 0.82, 0.96)))
  st.sealGrow = 1.0
  st.bodyAlpha = 1.0
  st.throneMode = "COLLAPSE"
  st.throneProg = 1.0
  st.throneFade = lerp(0.0, 0.45, ez)
  st.fissureGrow = 1.0
  st.fissureAlpha = 1.0 - smoothstep(seg(p, 0.68, 0.90))
  st.lanternReveal = smoothstep(seg(p, 0.74, 0.88))

  sc.visible = true
  sc.scale = 1.0
  sc.alpha = 1.0
  sc.isEmbedded = false
  sc.drawBehindBody = false
  sc.x, sc.y, sc.rot = evalAct4ScythePose(p)
  sc.slashAlpha = sin(seg(p, 0.745, 0.885) * PI)

  pose.useLegIK = true
  pose.shadowAlpha = 1.0
  pose.pelvisX = 0.0
  pose.pelvisY = 0.0
  pose.pelvisRot = 0.0
  pose.footLX = -9.2; pose.footLY = 60.0; pose.footLRot = 0.0; pose.kneeBendL = 1
  pose.footRX =  9.2; pose.footRY = 60.0; pose.footRRot = 0.0; pose.kneeBendR = -1
  pose.torsoX = 0.0
  pose.torsoY = 0.0
  pose.torsoLean = (u < 0.48) and lerp(0.0, -0.07, uUp) or lerp(-0.07, 0.03, uSweep)
  pose.cloakLift = sin(u * PI) * 6.5
  pose.shawlLift = sin(u * PI) * 4.5
  pose.headTilt = (u < 0.48) and lerp(0.0, -0.08, uUp) or lerp(-0.08, 0.0, uSweep)
  pose.jawDrop = sin(u * PI) * 0.22

  local rGripY = lerp(4.0, 0.0, ez)
  local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, rGripY)
  pose.armRMode = "GRIP"
  pose.armRX = gxR
  pose.armRY = gyR
  pose.armRRot = sc.rot
  pose.armRBend = 1
  pose.armRInFront = false
  sc.handRGrip = true
  sc.handRGripY = rGripY

  pose.armLMode = "OPEN"
  pose.armLX = lerp(-24.2, -27.5, ez)
  pose.armLY = lerp(12.5, 8.5, ez)
  pose.armLRot = lerp(0.0, 0.14, sin(u * PI))
  pose.armLBend = 1
  pose.armLInFront = false
end

-- Ato 5 (0.90–1.00): Convergência Zero-Pop para CHASE (throneFade = 0.45 exato)
local function evalAct5(p, _fc, pose, sc, st)
  st.mistAlpha = 1.0 - smoothstep(seg(p, 0.91, 0.99))
  st.sealAlpha = (p < 0.96) and (0.90 * (1.0 - smoothstep(seg(p, 0.82, 0.96)))) or 0.0
  st.sealGrow = 1.0
  st.bodyAlpha = 1.0
  st.throneMode = "COLLAPSE"
  st.throneProg = 1.0
  st.throneFade = 0.45
  st.fissureGrow = 1.0
  st.fissureAlpha = 0.0
  st.lanternReveal = 1.0
  st.outWaveU = seg(p, 0.90, 0.99)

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

  if p < 0.955 then
    local u = seg(p, 0.90, 0.955)
    local ez = smoothstep(u)
    local overshoot = sin(u * PI) * (1.0 - u)
    sc.x = lerp(31.0, mats.SCYTHE_PIVOT_X, ez)
    sc.y = lerp(-16.5, mats.SCYTHE_PIVOT_Y, ez) + overshoot * 3.0
    sc.rot = lerp(-0.36, scythe.BASE_REST_ROT, ez) + overshoot * 0.08

    pose.torsoLean = lerp(0.03, 0.0, ez)
    pose.cloakLift = sin(u * PI) * -2.0
    pose.shawlLift = sin(u * PI) * -1.2
    pose.headTilt = sin(u * PI) * -0.04
    pose.jawDrop = sin(u * PI) * 0.30

    pose.armRMode = "GRIP"
    pose.armRX = sc.x
    pose.armRY = sc.y
    pose.armRRot = sc.rot
    pose.armRBend = 1

    pose.armLMode = "OPEN"
    pose.armLX = lerp(-27.5, -24.2, ez)
    pose.armLY = lerp(8.5, 12.5, ez)
    pose.armLRot = 0.0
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
  if p < 0.22 then
    local u = smoothstep(seg(p, 0.00, 0.22))
    zMult = isPortrait and lerp(0.84, 0.88, u) or lerp(0.82, 0.86, u)
    focusYOff = lerp(-12.0, -14.0, u)
  elseif p < 0.46 then
    local u = smoothstep(seg(p, 0.22, 0.46))
    zMult = isPortrait and lerp(0.88, 0.82, u) or lerp(0.86, 0.80, u)
    focusYOff = lerp(-14.0, -18.0, u)
  elseif p < 0.74 then
    local u = smoothstep(seg(p, 0.46, 0.74))
    zMult = isPortrait and lerp(0.82, 0.76, u) or lerp(0.80, 0.72, u)
    focusYOff = isPortrait and lerp(-18.0, -6.0, u) or lerp(-18.0, -28.0, u)
  elseif p < 0.90 then
    local u = smoothstep(seg(p, 0.74, 0.90))
    zMult = isPortrait and lerp(0.76, 0.74, u) or lerp(0.72, 0.68, u)
    focusYOff = isPortrait and lerp(-6.0, -12.0, u) or lerp(-28.0, -52.0, u)
  else
    local u = smoothstep(seg(p, 0.90, 1.00))
    zMult = isPortrait and lerp(0.74, 0.80, u) or lerp(0.68, 0.76, u)
    focusYOff = isPortrait and lerp(-12.0, -10.0, u) or lerp(-52.0, -16.0, u)
  end

  local fitW = max(0.4, (vw - 32) / 440)
  local fitH = max(0.4, (vh - 64) / 400)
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

  if p < 0.22 then
    evalAct1(p, fc, pose, sc, st)
  elseif p < 0.46 then
    evalAct2(p, fc, pose, sc, st)
  elseif p < 0.74 then
    evalAct3(p, fc, pose, sc, st)
  elseif p < 0.90 then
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

  -- 2. Palco sepulcral traseiro (névoa + selo + fissuras douradas + ondas)
  drawGroundMist(st, fc, gr, false)
  drawSepulchralSeal(st, fc, pal)
  throne.drawFloorFissures(st.fissureGrow, st.fissureAlpha, pal, fc)
  drawPommelImpactWave(st, pal)
  drawFinalSepulchralWave(st, pal)

  -- 3. Trono BACK + Corpo + Foice + Mãos + Trono FRONT (em BODY_SCALE = 1.80)
  vg.push()
  vg.scale(M.BODY_SCALE, M.BODY_SCALE)

  throne.drawBack(MOCK_BODY, fc, st.throneMode, st.throneProg, st.throneFade, pal, gr, false)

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

  throne.drawFront(MOCK_BODY, fc, st.throneMode, st.throneProg, st.throneFade, pal, gr, false)

  vg.pop()

  -- 4. Lascas douradas/pedra & névoa frontal sutil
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
-- 7. Auto-teste Headless Zero-GC
-- ============================================================================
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
    local renderer = require("src.render.bosses.supremeReaperRenderer")
    M.bindParts(renderer.BODY_PARTS)

    testC = lg.newCanvas(384, 384, { msaa = 0, dpiscale = 1 })
    lg.setCanvas({ testC, stencil = true })

    vg.setShadow = function(...)
      shadowCalls = shadowCalls + 1
      return origSetShadow(...)
    end
    vg.setLineDash = function(...)
      dashCalls = dashCalls + 1
      return origSetLineDash(...)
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
    assert(dashCalls == 0, "Expected dashCalls=0 in supremeReaperIntro, got " .. tostring(dashCalls))

    -- Verificação de enquadramento responsivo Desktop e Mobile
    mock.introTimer = M.DURATION * 0.5
    local zD, xD, yD = M.getIntroFraming(mock, 1.0, 1280, 720)
    local zM, xM, yM = M.getIntroFraming(mock, 1.0, 390, 844)
    assert(zD >= 0.4 and xD == mock.x and type(yD) == "number", "Invalid Desktop getIntroFraming")
    assert(zM >= 0.4 and xM == mock.x and type(yM) == "number", "Invalid Mobile getIntroFraming")

    -- Verificação de convergência exata em p = 1.0 (Zero-Pop para CHASE + destroços do trono)
    mock.introTimer = 0
    mock.facing = 1
    vg.reset()
    M.draw(mock, 360)
    assert(SCYTHE_SCRATCH.x == mats.SCYTHE_PIVOT_X, "Final scythe X mismatch")
    assert(SCYTHE_SCRATCH.y == mats.SCYTHE_PIVOT_Y, "Final scythe Y mismatch")
    assert(abs(SCYTHE_SCRATCH.rot - scythe.BASE_REST_ROT) < 1e-4, "Final scythe rot mismatch")
    assert(SCYTHE_SCRATCH.isEmbedded == false, "Final scythe must not be embedded")
    assert(STAGE_SCRATCH.throneMode == "COLLAPSE", "Final throne mode must be COLLAPSE")
    assert(STAGE_SCRATCH.throneProg == 1.0, "Final throne collapse progress must be 1.0")
    assert(abs(STAGE_SCRATCH.throneFade - 0.45) < 1e-4, "Final throne fade must match introThroneDebris (0.45)")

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
    assert(shadowCalls == 0, "Expected shadow=0 in supremeReaperIntro, got " .. tostring(shadowCalls))
    assert(dashCalls == 0, "Expected dash=0 in supremeReaperIntro, got " .. tostring(dashCalls))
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
    print("[UNIT BOSS4 INTRO ERR] " .. tostring(err))
    return false
  end
  print(string.format("[UNIT BOSS4 INTRO ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d dash=%d acts=5 throneFade=0.45", deltaKb, triCalls, shadowCalls, dashCalls))
  return true
end

return M
