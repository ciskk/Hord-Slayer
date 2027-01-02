-- love-app/src/render/bosses/supremeReaperIntro.lua
-- Boss 3 (Thanatos, o Ceifador Supremo):
-- Nova Introdução Articulada ("O Rasgo do Véu" — 420f / 7.0s em 5 Atos):
--   Ato 1 (0.00–0.20): O Silêncio e a Fissura no Ar (palco vazio, Eclipse, rachadura dimensional orgânica)
--   Ato 2 (0.20–0.44): A Lâmina que Rasga o Véu (ponta da Foice Carmesim perfura e rasga com rastro curvo)
--   Ato 3 (0.44–0.68): A Travessia do Ceifador (stencil 2.5D limpo, unclip p>=0.54, braço L natural, erguer de olhar)
--   Ato 4 (0.68–0.88): O Veredito e as Três Lanternas (portal implode até 0.735, floreio amplo, 3 lanternas + banner)
--   Ato 5 (0.88–1.00): Convergência Zero-Pop para CHASE (Trono preservado 100% exclusivo para Fase 3)
-- 100% Zero-GC, estritamente convexo (tri = 0), zero vg.setShadow, zero vg.setLineDash.

local vg = require("src.render.vg")
local mats = require("src.render.bosses.supremeReaperMaterials")
local scythe = require("src.render.bosses.supremeReaperScythe")
local theme = require("src.ui.theme")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local abs = math.abs
local sqrt = math.sqrt
local floor = math.floor
local PI = math.pi
local TAU = PI * 2

-- ============================================================================
-- 1. Constantes de Geometria & Ancoragem (alinhadas ao rig colossal 1.80×)
-- ============================================================================
M.DURATION = mats.INTRO_DURATION            -- 420f (7.0s)
M.BODY_SCALE = mats.BODY_SCALE              -- 1.80
M.FOOT_LOCAL_Y = mats.FOOT_LOCAL_Y          -- 74.0
M.GROUND_Y = M.FOOT_LOCAL_Y * M.BODY_SCALE  -- 133.2

local PORTAL_X = -12.0                      -- eixo vertical do Véu (espaço local antes de BODY_SCALE)
local PORTAL_TOP_Y = -98.0                  -- topo da fenda (acima do capuz/foice)
local PORTAL_BOT_Y = M.FOOT_LOCAL_Y         -- base próxima ao solo (74.0)
local PORTAL_HALF_W_MAX = 44.0              -- abertura orgânica assimétrica mais ampla
local PORTAL_CENTER_Y = -12.0               -- centro vertical para implosão no Ato 4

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
local setLin = mats.setLin
local setRad = mats.setRad
local tracePolyN = mats.tracePolyN

local POLY_TRI  = mats.POLY.TRI
local POLY_QUAD = mats.POLY.QUAD

-- ============================================================================
-- 2. Tabelas Determinísticas Pré-Alocadas no Load (100% Zero-GC)
-- ============================================================================
local PORTAL_SEG_COUNT = 10
local PORTAL_PTS = PORTAL_SEG_COUNT + 1

-- Perfis assimétricos de tecido/realidade rasgada (fim do "caixão simétrico")
local PORTAL_PROF_L = { 0.00, 0.34, 0.72, 1.00, 0.90, 0.78, 0.94, 0.80, 0.56, 0.28, 0.00 }
local PORTAL_PROF_R = { 0.00, 0.24, 0.62, 0.84, 1.04, 0.92, 0.76, 0.88, 0.64, 0.34, 0.00 }
local PORTAL_JITTER_L = {}
local PORTAL_JITTER_R = {}
for i = 1, PORTAL_PTS do
  local hL = hashUnit(i * 2.17 + 0.31)
  local hR = hashUnit(i * 3.83 + 0.67)
  PORTAL_JITTER_L[i] = (hL - 0.5) * 11.0 * PORTAL_PROF_L[i]
  PORTAL_JITTER_R[i] = (hR - 0.5) * 11.0 * PORTAL_PROF_R[i]
end

-- Buffers scratch de coordenadas do portal vertical (ordenados em Y)
local PORTAL_Y  = { 0,0,0,0,0,0,0,0,0,0,0 }
local PORTAL_LX = { 0,0,0,0,0,0,0,0,0,0,0 }
local PORTAL_RX = { 0,0,0,0,0,0,0,0,0,0,0 }

-- Rachadura dimensional orgânica flutuante do Ato 1 (8 vértices assimétricos + 3 ramos diagonais)
local SLIT_VERTS_X = { -1.5,  3.2, -2.8,  4.4, -3.6,  2.4, -2.0,  0.8 }
local SLIT_VERTS_Y = { -86.0, -64.0, -40.0, -18.0,  4.0, 26.0, 44.0, 58.0 }
local SLIT_CUR_X = { 0,0,0,0,0,0,0,0 }
local SLIT_CUR_Y = { 0,0,0,0,0,0,0,0 }
local SLIT_BRANCHES = {
  { idx = 2, dx1 =  9.5, dy1 = -7.0, dx2 =  16.0, dy2 = -13.5 },
  { idx = 4, dx1 = -11.0, dy1 = -5.5, dx2 = -19.5, dy2 = -11.0 },
  { idx = 6, dx1 =  8.5, dy1 =  6.0, dx2 =  14.5, dy2 =  12.5 },
}

-- 16 estilhaços/brasas do rasgo do Véu (Atos 2–4)
local VEIL_SHARDS = {}
for i = 1, 16 do
  local h1 = hashUnit(i * 3.19 + 0.23)
  local h2 = hashUnit(i * 6.41 + 0.57)
  local h3 = hashUnit(i * 8.77 + 0.91)
  local frac = (i - 1) / 15
  local side = (i % 2 == 0) and 1 or -1
  local isCyan = (i % 3 == 0)
  local isCrimson = (i % 3 == 1)
  VEIL_SHARDS[i] = {
    ox = PORTAL_X + (h1 - 0.5) * 14.0,
    oy = lerp(PORTAL_TOP_Y + 14.0, PORTAL_BOT_Y - 14.0, frac),
    vx = side * (18.0 + h2 * 44.0) + (h3 - 0.3) * 14.0,
    vy = -12.0 - h1 * 30.0 + (h2 - 0.5) * 24.0,
    spin = side * (2.4 + h1 * 5.2),
    sz = 2.6 + h2 * 3.0,
    tStart = 0.24 + frac * 0.14 + h3 * 0.04,
    tDur = 0.22 + h1 * 0.12,
    kind = isCrimson and 1 or (isCyan and 2 or 3),
  }
end

-- 12 línguas de sombra/tinta ancoradas nas bordas rasgadas do portal vertical
local PORTAL_TONGUES = {}
for i = 1, 12 do
  local side = (i <= 6) and -1 or 1
  local slot = ((i - 1) % 6)
  local h1 = hashUnit(i * 1.67 + 0.43)
  local h2 = hashUnit(i * 4.13 + 0.17)
  local h3 = hashUnit(i * 5.91 + 0.71)
  PORTAL_TONGUES[i] = {
    side = side,
    nodeIdx = 2 + floor(slot * (PORTAL_SEG_COUNT - 2) / 5),
    len = 18.0 + h1 * 24.0,
    baseW = 3.6 + h2 * 2.8,
    swayAmp = 2.8 + h3 * 3.4,
    swayFreq = 1.2 + h1 * 0.8,
    speed = 0.042 + h2 * 0.025,
    phase = hashUnit(i * 7.73 + 0.19),
    isCrimson = (i % 3 == 0),
  }
end

-- 8 puffs sutis de névoa fria (centrados em torno do portal — zero mancha oval escura isolada)
local GROUND_MIST_PUFFS = {}
for i = 1, 8 do
  local h1 = hashUnit(i * 1.91 + 0.13)
  local h2 = hashUnit(i * 3.47 + 0.41)
  local h3 = hashUnit(i * 5.23 + 0.79)
  local isFront = (i > 5)
  local bx
  if isFront then
    local side = (i % 2 == 0) and 1 or -1
    bx = side * lerp(24, 62, h1)
  else
    bx = lerp(-76, 76, (i - 1) / 4) + (h1 - 0.5) * 14
  end
  GROUND_MIST_PUFFS[i] = {
    bx = bx,
    by = M.GROUND_Y + lerp(-6, 8, h2),
    rx = isFront and lerp(42, 62, h3) or lerp(54, 82, h3),
    ry = isFront and lerp(10, 14, h2) or lerp(12, 18, h2),
    driftX = lerp(-9, 9, h1),
    riseY = lerp(6, 16, h2),
    speed = lerp(0.008, 0.015, h3),
    phase = hashUnit(i * 7.31 + 0.29),
    alphaMax = isFront and lerp(0.10, 0.18, h2) or lerp(0.14, 0.24, h2),
    isFront = isFront,
  }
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
  visible = false,
  x = mats.SCYTHE_PIVOT_X,
  y = mats.SCYTHE_PIVOT_Y,
  rot = scythe.BASE_REST_ROT,
  scale = 1.0,
  isEmbedded = false,
  outwardFlip = false,
  alpha = 1.0,
  drawBehindBody = false,
  handRGrip = false, handRGripY = 0.0,
  handLGrip = false, handLGripY = 0.0,
  slashAlpha = 0.0,
}

local STAGE_SCRATCH = {
  slitAlpha = 0.0,
  slitGrow = 0.0,
  ripY = PORTAL_TOP_Y,
  portalX = PORTAL_X,
  portalOpen = 0.0,
  portalAlpha = 0.0,
  portalVertScale = 1.0,
  portalImplode = 0.0,
  tearHeat = 0.0,
  useScytheClip = false,
  useBodyClip = false,
  clipExpandX = 0.0,
  bodyAlpha = 0.0,
  mistAlpha = 0.0,
  mistConverge = 0.0,
  ripSlashAlpha = 0.0,
  outWaveU = 0.0,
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

local RENDER_CTX = {
  e = nil,
  fc = 0,
  pal = nil,
  gr = nil,
  pose = nil,
  sc = nil,
  st = nil,
  useNilPose = false,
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
  sc.visible = false
  sc.x = mats.SCYTHE_PIVOT_X
  sc.y = mats.SCYTHE_PIVOT_Y
  sc.rot = scythe.BASE_REST_ROT
  sc.scale = 1.0
  sc.isEmbedded = false
  sc.outwardFlip = false
  sc.alpha = 1.0
  sc.drawBehindBody = false
  sc.handRGrip = false; sc.handRGripY = 0.0
  sc.handLGrip = false; sc.handLGripY = 0.0
  sc.slashAlpha = 0.0
end

local function resetStage(st)
  st.slitAlpha = 0.0
  st.slitGrow = 0.0
  st.ripY = PORTAL_TOP_Y
  st.portalX = PORTAL_X
  st.portalOpen = 0.0
  st.portalAlpha = 0.0
  st.portalVertScale = 1.0
  st.portalImplode = 0.0
  st.tearHeat = 0.0
  st.useScytheClip = false
  st.useBodyClip = false
  st.clipExpandX = 0.0
  st.bodyAlpha = 0.0
  st.mistAlpha = 0.0
  st.mistConverge = 0.0
  st.ripSlashAlpha = 0.0
  st.outWaveU = 0.0
end

local function evalAct2ScythePose(tp)
  if tp < 0.27 then
    local uPierce = smoothstep(seg(tp, 0.20, 0.245))
    return lerp(-126.0, -76.0, uPierce),
           -52.0,
           lerp(-0.18, 0.14, uPierce),
           smoothstep(seg(tp, 0.20, 0.22))
  else
    local uSlash = smoothstep(seg(tp, 0.27, 0.39))
    local uRetract = smoothstep(seg(tp, 0.39, 0.44))
    local sx = lerp(-76.0, -70.0, uSlash) - sin(uSlash * PI) * 5.0 - uRetract * 62.0
    local sy = lerp(-52.0, 26.0, uSlash)
    local rot = lerp(0.14, 0.36, uSlash)
    return sx, sy, rot, (1.0 - uRetract)
  end
end

local function evalAct4ScythePose(tp)
  local u = seg(tp, 0.68, 0.88)
  if u < 0.30 then
    local uUp = smoothstep(seg(u, 0.0, 0.30))
    return lerp(34.0, 26.0, uUp),
           lerp(-14.0, -19.0, uUp),
           lerp(-0.18, 0.52, uUp)
  elseif u < 0.80 then
    local uSweep = smoothstep(seg(u, 0.30, 0.80))
    return lerp(26.0, 32.0, uSweep),
           lerp(-19.0, -13.0, uSweep),
           lerp(0.52, -0.44, uSweep)
  else
    local uSettle = smoothstep(seg(u, 0.80, 1.0))
    return lerp(32.0, 31.0, uSettle),
           lerp(-13.0, -15.5, uSettle),
           lerp(-0.44, -0.38, uSettle)
  end
end

local function evalScytheBladeTip(sx, sy, rot, outwardFlip)
  local lx = outwardFlip and -BLADE_TIP_LX or BLADE_TIP_LX
  local ly = BLADE_TIP_LY
  local cr, sr = cos(rot), sin(rot)
  return sx + lx * cr - ly * sr,
         sy + lx * sr + ly * cr
end

local function syncIntroLanterns(e, p)
  if p < 0.70 then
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
      local startP = 0.70 + (i - 1) * 0.03
      local uL = seg(p, startP, startP + 0.11)
      if uL <= 0.01 then
        slot.active = false
      else
        local realL = (realList and realList[i]) or nil
        local ez = smoothstep(uL)
        local realDist = (realL and realL.dist) or mats.LANTERN_ORBIT_DIST
        local realAng = (realL and (realL.angle or realL.orbitAngle)) or DEFAULT_LANTERN_ANGLES[((i - 1) % 3) + 1]
        slot.active = true
        slot.dist = lerp(42.0, realDist, ez)
        slot.angle = realAng - (1.0 - ez) * 1.10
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
-- 4. Geometria do Portal Vertical & Stencils vg.clip Estritamente Convexos
-- ============================================================================
local function computePortalGeometry(st, fc)
  local baseOpen = clamp01(st.portalOpen or 0.0)
  local vScale = clamp01(st.portalVertScale or 1.0)
  local topY = lerp(PORTAL_CENTER_Y, PORTAL_TOP_Y, vScale)
  local botY = lerp(PORTAL_CENTER_Y, PORTAL_BOT_Y, vScale)
  local px = st.portalX or PORTAL_X
  local ripY = st.ripY or PORTAL_BOT_Y
  local effBotY = min(botY, max(topY + 26.0, ripY + 8.0))
  local f = fc or 0.0

  for i = 1, PORTAL_PTS do
    local frac = (i - 1) / PORTAL_SEG_COUNT
    local y = lerp(topY, effBotY, frac)
    PORTAL_Y[i] = y

    local wave = sin(f * 0.13 + frac * PI * 3.0) * 1.8 * baseOpen
    local hwL = PORTAL_HALF_W_MAX * PORTAL_PROF_L[i] * baseOpen
    local hwR = PORTAL_HALF_W_MAX * PORTAL_PROF_R[i] * baseOpen
    local lx = px - hwL + PORTAL_JITTER_L[i] * baseOpen - wave * 0.55
    local rx = px + hwR + PORTAL_JITTER_R[i] * baseOpen + wave * 0.45
    if lx > rx then
      local mid = (lx + rx) * 0.5
      lx, rx = mid, mid
    end
    PORTAL_LX[i] = lx
    PORTAL_RX[i] = rx
  end
end

-- Stencil estritamente convexo do Ato 2: mostra somente a porção da foice à frente da fenda (+X)
local function clipFrontOfSlitFn()
  local sx = STAGE_SCRATCH.portalX or PORTAL_X
  vg.beginPath()
  vg.moveTo(sx, -220)
  vg.lineTo(240, -220)
  vg.lineTo(240, 220)
  vg.lineTo(sx, 220)
  vg.closePath()
end

-- Stencil estritamente convexo do Ato 3 (p < 0.54): 10 faixas horizontais saindo de PORTAL_LX para +X
local function clipPortalEmergeFn()
  local exp = STAGE_SCRATCH.clipExpandX or 0.0
  vg.beginPath()
  if exp > 0.5 then
    local lxTop = PORTAL_LX[1] - exp
    vg.moveTo(lxTop, -240); vg.lineTo(240, -240); vg.lineTo(240, PORTAL_Y[1]); vg.lineTo(lxTop, PORTAL_Y[1]); vg.closePath()
  end
  for i = 1, PORTAL_SEG_COUNT do
    local y0, y1 = PORTAL_Y[i], PORTAL_Y[i + 1]
    local lx0 = PORTAL_LX[i] - exp
    local lx1 = PORTAL_LX[i + 1] - exp
    if y1 - y0 > 0.01 then
      vg.moveTo(lx0, y0)
      vg.lineTo(240, y0)
      vg.lineTo(240, y1)
      vg.lineTo(lx1, y1)
      vg.closePath()
    end
  end
  if exp > 0.5 then
    local lxBot = PORTAL_LX[PORTAL_PTS] - exp
    vg.moveTo(lxBot, PORTAL_Y[PORTAL_PTS]); vg.lineTo(240, PORTAL_Y[PORTAL_PTS]); vg.lineTo(240, 240); vg.lineTo(lxBot, 240); vg.closePath()
  end
end

local function drawClippedScytheCb()
  local c = RENDER_CTX
  local sc = c.sc
  if not sc or not sc.visible or sc.alpha <= 0.01 then return end
  local pushed = false
  if sc.alpha < 0.999 then vg.push(); vg.mulAlpha(sc.alpha); pushed = true end
  scythe.drawFreeScythe(sc.x, sc.y, sc.rot, sc.scale, sc.isEmbedded, false, false, false, false, sc.outwardFlip, c.fc)
  if pushed then vg.pop() end
end

local function drawClippedEmergeCb()
  local c = RENDER_CTX
  local st = c.st
  local sc = c.sc
  local fc = c.fc
  local pal = c.pal
  local gr = c.gr
  local pose = c.useNilPose and nil or c.pose
  if st.bodyAlpha > 0.01 and BODY_PARTS and BODY_PARTS.drawBodyCore then
    local pushedB = false
    if st.bodyAlpha < 0.999 then vg.push(); vg.mulAlpha(st.bodyAlpha); pushedB = true end
    BODY_PARTS.drawBodyCore(MOCK_BODY, fc, 0, false, false, false, 0, pal, gr, false, nil, pose)
    if pushedB then vg.pop() end
  end
  if sc and sc.visible and sc.alpha > 0.01 then
    local pushedS = false
    if sc.alpha < 0.999 then vg.push(); vg.mulAlpha(sc.alpha); pushedS = true end
    scythe.drawFreeScythe(sc.x, sc.y, sc.rot, sc.scale, sc.isEmbedded, false, false, false, false, sc.outwardFlip, fc)
    if sc.handRGrip then
      local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, sc.scale, sc.handRGripY)
      scythe.drawGripHandAt(gxR, gyR, sc.rot, 3.15, false, pal, false)
    end
    if pushedS then vg.pop() end
  end
end

-- ============================================================================
-- 5. Sub-rotinas Visuais Gothic-Ink (Estritamente Convexas, Zero-GC)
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
  end
end

local function drawGroundMist(st, fc, gr, isFront)
  if st.mistAlpha <= 0.01 then return end
  local conv = st.mistConverge or 0.0
  local targetX = (st.portalX or PORTAL_X) * M.BODY_SCALE
  vg.push()
  vg.setBlendMode("alpha")
  for i = 1, #GROUND_MIST_PUFFS do
    local puff = GROUND_MIST_PUFFS[i]
    if puff.isFront == isFront then
      local t = (fc * puff.speed + puff.phase) % 1
      local env = sin(t * PI)
      if env > 0.04 then
        local ox = lerp(targetX + puff.bx + sin(fc * 0.016 + puff.phase * TAU) * puff.driftX, targetX + puff.bx * 0.45, conv * 0.55)
        local oy = puff.by - t * puff.riseY
        local rx = puff.rx * (0.94 + 0.14 * t)
        local ry = puff.ry * (0.94 + 0.12 * t)
        local a = puff.alphaMax * env * st.mistAlpha
        if a > 0.015 then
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

-- Rachadura dimensional orgânica flutuando no ar (Ato 1 — zero poste reto, zero elipse preta dura)
local function drawVeilSlitGlow(st, fc, pal)
  local a = st.slitAlpha or 0.0
  local g = st.slitGrow or 0.0
  if a <= 0.01 or g <= 0.01 then return end
  local px = st.portalX or PORTAL_X
  local flick = 0.82 + 0.18 * sin(fc * 0.30)
  local midY = -14.0

  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")

  -- Penumbra radial muito suave no solo (zero disco preto duro)
  vg.push()
  vg.translate(px, PORTAL_BOT_Y + 2.0)
  vg.scale(34.0 * g, 9.0 * g)
  vg.mulAlpha(0.34 * a)
  vg.setFillGradient(setRad(mats.SHARED.shadowPenumbra, 0, 0, 0.05, 0, 0, 1.0))
  vg.fillCircle(0, 0, 1.0, 16)
  vg.setFillGradient(nil)
  vg.pop()

  -- Fenda principal quebrada de 8 vértices assimétricos (afiada nas pontas, Zero-GC)
  for i = 1, 8 do
    SLIT_CUR_X[i] = px + SLIT_VERTS_X[i] * (0.65 + 0.35 * g) + sin(fc * 0.36 + i * 1.9) * 0.75 * g
    SLIT_CUR_Y[i] = lerp(midY, SLIT_VERTS_Y[i], g)
  end
  for i = 1, 7 do
    local taper = sin(((i - 0.5) / 7.0) * PI)
    local x0, y0 = SLIT_CUR_X[i], SLIT_CUR_Y[i]
    local x1, y1 = SLIT_CUR_X[i + 1], SLIT_CUR_Y[i + 1]
    vg.beginPath()
    vg.moveTo(x0, y0)
    vg.lineTo(x1, y1)
    vg.setStrokeColor(pal.crystalDeep, 0.34 * a * flick * taper)
    vg.setLineWidth(max(0.8, 5.4 * g * taper))
    vg.stroke()
    vg.setStrokeColor(pal.ink, 0.92 * a)
    vg.setLineWidth(max(0.65, 2.4 * g * taper))
    vg.stroke()
    vg.setStrokeColor(pal.crystalMid, 0.80 * a * flick)
    vg.setLineWidth(max(0.45, 1.45 * g * taper))
    vg.stroke()
    vg.setStrokeColor(pal.crystalGlint, 0.96 * a * flick)
    vg.setLineWidth(max(0.28, 0.72 * g * taper))
    vg.stroke()
  end

  -- 3 micro-ramificações diagonais finas (realidade estalando como vidro)
  if g > 0.32 then
    local brA = smoothstep(seg(g, 0.32, 0.92)) * a
    for b = 1, #SLIT_BRANCHES do
      local br = SLIT_BRANCHES[b]
      local ox = SLIT_CUR_X[br.idx]
      local oy = SLIT_CUR_Y[br.idx]
      vg.beginPath()
      vg.moveTo(ox, oy)
      vg.lineTo(ox + br.dx1 * brA, oy + br.dy1 * brA)
      vg.lineTo(ox + br.dx2 * brA, oy + br.dy2 * brA)
      vg.setStrokeColor(pal.ink, 0.64 * brA)
      vg.setLineWidth(1.25)
      vg.stroke()
      vg.setStrokeColor(pal.crystalBright, 0.74 * brA * flick)
      vg.setLineWidth(0.68)
      vg.stroke()
    end
  end

  vg.pop()
end

-- Línguas de sombra de um único lado do rasgo (side = -1 esquerda / +1 direita)
local function drawPortalSideTongues(sideSign, st, fc, pal)
  local open = st.portalOpen or 0.0
  local heat = clamp01(st.tearHeat or 0.0)
  local imp = clamp01(st.portalImplode or 0.0)
  local tMul = 0.48 + 0.52 * open

  for i = 1, #PORTAL_TONGUES do
    local tg = PORTAL_TONGUES[i]
    if tg.side == sideSign then
      local ni = tg.nodeIdx
      local bx = (sideSign < 0) and PORTAL_LX[ni] or PORTAL_RX[ni]
      local by = PORTAL_Y[ni]
      local cyc = (fc * tg.speed + tg.phase) % 1.0
      local env = sin(cyc * PI)
      if env > 0.05 then
        local len = tg.len * tMul * (1.0 - imp * 0.45)
        local dirX = sideSign * (0.30 + 0.14 * sin(fc * 0.09 + tg.phase * TAU))
        local sway = sin(fc * 0.11 + tg.phase * TAU) * tg.swayAmp
        local w0 = tg.baseW * 0.50
        local w1 = tg.baseW * 0.28
        local x1, y1 = bx + dirX * len * 0.48 + sway * 0.45, by - len * 0.52
        local x2, y2 = bx + dirX * len + sway, by - len

        vg.setFillColor(pal.veilCore, 0.88 * env)
        fillConvexQuadChecked(bx - w0, by, x1 - w1, y1, x1 + w1, y1, bx + w0, by)
        POLY_TRI[1], POLY_TRI[2] = x1 - w1, y1
        POLY_TRI[3], POLY_TRI[4] = x2, y2
        POLY_TRI[5], POLY_TRI[6] = x1 + w1, y1
        tracePolyN(POLY_TRI, 6)
        vg.fill()

        if heat > 0.12 then
          vg.setStrokeColor(tg.isCrimson and pal.scytheBladeLit or pal.crystalMid, 0.48 * env * heat)
          vg.setLineWidth(0.75)
          vg.beginPath()
          vg.moveTo(bx + sideSign * w0 * 0.7, by)
          vg.lineTo(x1 + sideSign * w1 * 0.8, y1)
          vg.lineTo(x2, y2)
          vg.stroke()
        end
      end
    end
  end
end

-- Borda rasgada de um lado com espessura afinada nas pontas (sem moldura rosa uniforme)
local function drawPortalSideEdge(arrX, sideSign, st, fc, pal)
  local heat = clamp01(st.tearHeat or 0.0)
  vg.setLineCap("round")
  vg.setLineJoin("round")

  drawPortalSideTongues(sideSign, st, fc, pal)

  -- Contorno principal de nanquim abissal afinado nas pontas
  for i = 1, PORTAL_SEG_COUNT do
    local taper = sin(((i - 0.5) / PORTAL_SEG_COUNT) * PI)
    vg.beginPath()
    vg.moveTo(arrX[i], PORTAL_Y[i])
    vg.lineTo(arrX[i + 1], PORTAL_Y[i + 1])
    vg.setStrokeColor(pal.ink, 0.94)
    vg.setLineWidth(max(1.1, 3.6 * taper))
    vg.stroke()
  end

  -- Fio luminoso fino e atenuado nas pontas (mais forte no Ato 2, frio/espectral no Ato 3)
  for i = 1, PORTAL_SEG_COUNT do
    local frac = (i - 0.5) / PORTAL_SEG_COUNT
    local taper = sin(frac * PI)
    if taper > 0.14 then
      vg.beginPath()
      vg.moveTo(arrX[i], PORTAL_Y[i])
      vg.lineTo(arrX[i + 1], PORTAL_Y[i + 1])
      if heat > 0.10 then
        vg.setStrokeColor(pal.scytheBladeLit, 0.76 * heat * taper)
        vg.setLineWidth(1.45 * taper)
        vg.stroke()
      end
      vg.setStrokeColor(pal.crystalBright, (0.48 + 0.18 * (1.0 - heat)) * taper)
      vg.setLineWidth(0.95 * taper)
      vg.stroke()
    end
  end
end

-- Fundo do portal + borda direita (+X): SEMPRE desenhado ATRÁS de Thanatos
local function drawVeilPortalBack(st, fc, pal)
  local a = st.portalAlpha or 0.0
  local open = st.portalOpen or 0.0
  if a <= 0.01 or open <= 0.01 then return end

  local px = st.portalX or PORTAL_X
  local minL, maxR = px - PORTAL_HALF_W_MAX, px + PORTAL_HALF_W_MAX

  vg.push()
  vg.mulAlpha(a)

  -- Penumbra radial suave na base (zero elipse preta dura)
  local groundReach = smoothstep(seg(PORTAL_Y[PORTAL_PTS], -16.0, PORTAL_BOT_Y))
  vg.push()
  vg.translate(px, PORTAL_BOT_Y + 2.5)
  vg.scale(26.0 + 46.0 * open, 6.0 + 10.0 * open)
  vg.mulAlpha(0.48 * open * (0.35 + 0.65 * groundReach))
  vg.setFillGradient(setRad(mats.SHARED.shadowPenumbra, 0, 0, 0.05, 0, 0, 1.0))
  vg.fillCircle(0, 0, 1.0, 16)
  vg.setFillGradient(nil)
  vg.pop()

  -- 10 trapézios horizontais convexos com interior abissal
  vg.setFillGradient(setLin(mats.SHARED.veilPortalVoid, minL, 0.0, maxR, 0.0))
  for i = 1, PORTAL_SEG_COUNT do
    local y0, y1 = PORTAL_Y[i], PORTAL_Y[i + 1]
    local lx0, rx0 = PORTAL_LX[i], PORTAL_RX[i]
    local lx1, rx1 = PORTAL_LX[i + 1], PORTAL_RX[i + 1]
    if (rx0 - lx0 > 0.2 or rx1 - lx1 > 0.2) and (y1 - y0 > 0.05) then
      POLY_QUAD[1], POLY_QUAD[2] = lx0, y0
      POLY_QUAD[3], POLY_QUAD[4] = rx0, y0
      POLY_QUAD[5], POLY_QUAD[6] = rx1, y1
      POLY_QUAD[7], POLY_QUAD[8] = lx1, y1
      tracePolyN(POLY_QUAD, 8)
      vg.fill()
    end
  end
  vg.setFillGradient(nil)

  -- Veios internos sutis (profundidade do outro plano)
  if open > 0.14 then
    vg.setLineCap("round")
    vg.setStrokeColor(pal.crystalDeep, 0.46 * open)
    vg.setLineWidth(1.1)
    vg.beginPath()
    for k = -1, 1 do
      local ox = px + k * 10.5 * open
      local sway = sin(fc * 0.08 + k * 1.7) * 3.8 * open
      vg.moveTo(ox, PORTAL_Y[2])
      vg.lineTo(ox + sway, lerp(PORTAL_Y[2], PORTAL_Y[PORTAL_PTS - 1], 0.5))
      vg.lineTo(ox - sway * 0.6, PORTAL_Y[PORTAL_PTS - 1])
    end
    vg.stroke()
  end

  -- Borda direita (+X) + línguas direitas sempre atrás do chefe
  drawPortalSideEdge(PORTAL_RX, 1, st, fc, pal)

  vg.pop()
end

-- Borda esquerda (-X): só fica na frente durante stencil (Ato 2 / Ato 3 p<0.54); atrás após p>=0.54!
local function drawVeilPortalLeftEdge(st, fc, pal)
  local a = st.portalAlpha or 0.0
  local open = st.portalOpen or 0.0
  if a <= 0.01 or open <= 0.01 then return end

  vg.push()
  vg.mulAlpha(a)
  drawPortalSideEdge(PORTAL_LX, -1, st, fc, pal)
  vg.pop()
end

-- Rastro curvo real em 3 camadas seguindo a ponta da Foice Carmesim no Ato 2B (zero zigue-zague!)
local function drawScytheRipSlash(st, p, fc, pal)
  local a = st.ripSlashAlpha or 0.0
  if a <= 0.01 or p < 0.27 or p > 0.44 then return end

  for q = 0, 8 do
    local tp = max(0.27, p - (q / 8) * 0.056)
    local sx, sy, rot = evalAct2ScythePose(tp)
    local tx, ty = evalScytheBladeTip(sx, sy, rot, true)
    SLASH_PTS[q * 2 + 1] = tx
    SLASH_PTS[q * 2 + 2] = ty
  end

  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")

  for q = 0, 7 do
    local t = 1.0 - (q / 8)
    vg.setStrokeColor(pal.scytheInk, 0.72 * a * t * t)
    vg.setLineWidth(max(0.6, 5.4 * t))
    vg.beginPath()
    vg.moveTo(SLASH_PTS[q * 2 + 1], SLASH_PTS[q * 2 + 2])
    vg.lineTo(SLASH_PTS[(q + 1) * 2 + 1], SLASH_PTS[(q + 1) * 2 + 2])
    vg.stroke()
  end

  for q = 0, 6 do
    local t = 1.0 - (q / 7)
    vg.setStrokeColor(pal.scytheBladeLit, 0.92 * a * t)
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

  -- Estrela 4-pontas compacta na ponta ativa do corte
  local tipX, tipY = SLASH_PTS[1], SLASH_PTS[2]
  local stSz = (5.4 + sin(fc * 0.55) * 1.1) * a
  drawDiamond(tipX, tipY, stSz * 0.26, stSz * 1.18, pal.scytheBladeGlint, 0.92 * a, nil, 0)
  drawDiamond(tipX, tipY, stSz * 1.06, stSz * 0.24, pal.crystalGlint, 0.78 * a, nil, 0)

  vg.pop()
end

local function drawVeilShards(p, fc, pal)
  for i = 1, #VEIL_SHARDS do
    local s = VEIL_SHARDS[i]
    if p >= s.tStart and p <= s.tStart + s.tDur then
      local u = seg(p, s.tStart, s.tStart + s.tDur)
      local sx = (s.ox + s.vx * u) * M.BODY_SCALE
      local sy = (s.oy + s.vy * u + u * u * 54.0) * M.BODY_SCALE
      local fade = 1.0 - smoothstep(seg(u, 0.55, 1.0))
      local fillCol = (s.kind == 1) and pal.scytheBladeHi or ((s.kind == 2) and pal.crystalBright or pal.veilMid)
      local rimCol = (s.kind == 1) and pal.scytheInk or pal.ink

      vg.push()
      vg.translate(sx, sy)
      vg.rotate(s.spin * u * 2.6 + fc * 0.03)
      POLY_TRI[1], POLY_TRI[2] = 0, -s.sz * 1.25
      POLY_TRI[3], POLY_TRI[4] = s.sz * 0.72, s.sz * 0.55
      POLY_TRI[5], POLY_TRI[6] = -s.sz * 0.68, s.sz * 0.42
      vg.setFillColor(fillCol, fade)
      tracePolyN(POLY_TRI, 6)
      vg.fill()
      vg.setStrokeColor(rimCol, fade * 0.85)
      vg.setLineWidth(0.95)
      vg.stroke()
      vg.pop()
    end
  end
end

local function drawScytheFlourishArc(sc, p, fc, pal)
  local a = clamp01(sc.slashAlpha or 0)
  if a <= 0.01 or p < 0.68 or p > 0.88 then return end

  for q = 0, 8 do
    local tp = max(0.68, p - (q / 8) * 0.068)
    local sx, sy, rot = evalAct4ScythePose(tp)
    local tx, ty = evalScytheBladeTip(sx, sy, rot, false)
    SLASH_PTS[q * 2 + 1] = tx
    SLASH_PTS[q * 2 + 2] = ty
  end

  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")

  for q = 0, 7 do
    local t = 1.0 - (q / 8)
    vg.setStrokeColor(pal.scytheInk, 0.76 * a * t * t)
    vg.setLineWidth(max(0.7, 6.4 * t))
    vg.beginPath()
    vg.moveTo(SLASH_PTS[q * 2 + 1], SLASH_PTS[q * 2 + 2])
    vg.lineTo(SLASH_PTS[(q + 1) * 2 + 1], SLASH_PTS[(q + 1) * 2 + 2])
    vg.stroke()
  end

  for q = 0, 6 do
    local t = 1.0 - (q / 7)
    vg.setStrokeColor(pal.scytheBladeLit, 0.94 * a * t)
    vg.setLineWidth(max(0.5, 3.4 * t))
    vg.beginPath()
    vg.moveTo(SLASH_PTS[q * 2 + 1], SLASH_PTS[q * 2 + 2])
    vg.lineTo(SLASH_PTS[(q + 1) * 2 + 1], SLASH_PTS[(q + 1) * 2 + 2])
    vg.stroke()
  end

  for q = 0, 3 do
    local t = 1.0 - (q / 4)
    vg.setStrokeColor(pal.scytheBladeGlint, 0.98 * a * t)
    vg.setLineWidth(max(0.4, 1.5 * t))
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
    local side = (k == 1) and 4.2 or ((k == 2) and -4.2 or 0.5)
    local sx = SLASH_PTS[1] + tx * (2.0 + travel * 8.0) + nx * side
    local sy = SLASH_PTS[2] + ty * (2.0 + travel * 8.0) + ny * side
    local dr = ((k == 0) and 2.5 or ((k == 1) and 1.9 or 1.6)) * a
    drawDiamond(sx, sy, dr * 0.85, dr * 1.35, (k == 1) and pal.scytheBladeHi or pal.scytheBladeGlint, 0.94 * a, nil, 0)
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
      local startP = 0.70 + (i - 1) * 0.03
      local uL = seg(p, startP, startP + 0.11)
      if uL > 0.02 and uL < 0.56 then
        local bu = seg(uL, 0.02, 0.56)
        local a = (1.0 - bu) * 0.88
        local lx = cos(slot.angle) * slot.dist
        local ly = mats.LANTERN_ORBIT_Y + sin(slot.angle) * slot.dist * mats.LANTERN_ORBIT_ASPECT + slot.sway
        local r = 10.0 + bu * 34.0
        vg.setStrokeColor(pal.crystalBright, a)
        vg.setLineWidth(max(0.7, 2.2 * (1.0 - bu)))
        vg.strokeCircle(lx, ly, r, 18)
        local stSz = (1.0 - bu * 0.65) * 10.0
        drawDiamond(lx, ly, stSz * 0.28, stSz, pal.crystalGlint, a, nil, 0)
        drawDiamond(lx, ly, stSz, stSz * 0.28, pal.crystalGlint, a, nil, 0)
      end
    end
  end
end

-- ============================================================================
-- 6. Avaliadores dos 5 Atos — "O Rasgo do Véu"
-- ============================================================================
-- Ato 1 (0.00–0.20): O Silêncio e a Fissura no Ar
local function evalAct1(p, _fc, _pose, sc, st)
  st.bodyAlpha = 0.0
  sc.visible = false
  st.mistAlpha = smoothstep(seg(p, 0.00, 0.10))
  st.mistConverge = smoothstep(seg(p, 0.02, 0.20))
  st.slitGrow = smoothstep(seg(p, 0.04, 0.19))
  st.slitAlpha = smoothstep(seg(p, 0.03, 0.14))
  st.portalX = PORTAL_X
  st.portalOpen = 0.0
  st.portalAlpha = 0.0
  st.portalVertScale = 1.0
  st.ripY = -58.0
  st.tearHeat = 0.0
end

-- Ato 2 (0.20–0.44): A Lâmina que Rasga o Véu
local function evalAct2(p, fc, _pose, sc, st)
  st.bodyAlpha = 0.0
  st.mistAlpha = 1.0
  st.mistConverge = 1.0 - smoothstep(seg(p, 0.27, 0.44)) * 0.50
  st.slitGrow = 1.0
  st.slitAlpha = 1.0 - smoothstep(seg(p, 0.26, 0.34))
  st.portalX = PORTAL_X
  st.portalAlpha = 1.0
  st.portalVertScale = 1.0
  st.useScytheClip = true

  sc.visible = true
  sc.outwardFlip = true
  sc.scale = 1.0
  sc.isEmbedded = false
  sc.handRGrip = false
  sc.handLGrip = false

  local sx, sy, rot, alpha = evalAct2ScythePose(p)
  sc.x = sx
  sc.y = sy + ((p < 0.27) and (sin(fc * 0.75) * 0.65) or 0.0)
  sc.rot = rot
  sc.alpha = alpha

  if p < 0.27 then
    local uPierce = smoothstep(seg(p, 0.20, 0.245))
    st.ripY = -56.0
    st.portalOpen = lerp(0.06, 0.16, uPierce)
    st.tearHeat = uPierce
    st.ripSlashAlpha = 0.0
  else
    local _, tipY = evalScytheBladeTip(sc.x, sc.y, sc.rot, true)
    st.ripY = max(-56.0, min(PORTAL_BOT_Y, tipY + 12.0))
    st.portalOpen = lerp(0.16, 1.0, smoothstep(seg(p, 0.27, 0.41)))
    st.tearHeat = 1.0
    st.ripSlashAlpha = sin(seg(p, 0.27, 0.425) * PI)
  end
end

-- Ato 3 (0.44–0.68): A Travessia do Ceifador
local function evalAct3(p, _fc, pose, sc, st)
  local uStep = smoothstep(seg(p, 0.44, 0.55))
  local uHead = smoothstep(seg(p, 0.57, 0.68))
  local uHand = smoothstep(seg(p, 0.50, 0.64))

  st.portalX = lerp(PORTAL_X, -18.0, smoothstep(seg(p, 0.44, 0.62)))
  st.portalOpen = 1.0
  st.portalAlpha = 1.0
  st.portalVertScale = 1.0
  st.ripY = PORTAL_BOT_Y
  st.tearHeat = 0.72 * (1.0 - smoothstep(seg(p, 0.44, 0.64)) * 0.65)
  st.mistAlpha = 1.0
  st.mistConverge = 0.50 * (1.0 - smoothstep(seg(p, 0.44, 0.62)))
  st.bodyAlpha = smoothstep(seg(p, 0.44, 0.48))
  st.useBodyClip = (p < 0.54)
  st.clipExpandX = smoothstep(seg(p, 0.49, 0.54)) * 180.0

  pose.useLegIK = true
  pose.shadowAlpha = smoothstep(seg(p, 0.49, 0.56))
  pose.shadowScaleX = lerp(0.85, 1.04, uStep)
  pose.pelvisX = lerp(-22.0, 0.0, uStep)
  pose.pelvisY = sin(uStep * PI) * -3.5
  pose.pelvisRot = lerp(-0.07, 0.0, uStep)

  local uFootR = smoothstep(seg(p, 0.45, 0.55))
  local uFootL = smoothstep(seg(p, 0.48, 0.58))
  pose.footRX = lerp(-12.0,  9.2, uFootR)
  pose.footRY = 60.0 - sin(uFootR * PI) * 8.0
  pose.footRRot = sin(uFootR * PI) * -0.14
  pose.kneeBendR = -1
  pose.footLX = lerp(-28.0, -9.2, uFootL)
  pose.footLY = 60.0 - sin(uFootL * PI) * 5.0
  pose.footLRot = sin(uFootL * PI) * -0.10
  pose.kneeBendL = 1

  pose.torsoX = 0.0
  pose.torsoY = 0.0
  pose.torsoLean = lerp(0.12, 0.02, uStep)
  pose.cloakDragX = lerp(-10.0, -2.0, uStep)
  pose.cloakLift = sin(uStep * PI) * 4.5
  pose.shawlLift = sin(uStep * PI) * 2.8

  -- Capuz baixo na travessia, erguendo lentamente o olhar ao firmar na pedra
  pose.headTilt = lerp(0.20, -0.04, uHead)
  pose.jawDrop = sin(uHead * PI) * 0.10

  -- Braço esquerdo cai natural para fora/baixo (cotovelo -1, nunca dobrado na barriga)
  pose.armLMode = "OPEN"
  pose.armLInFront = false
  pose.armLX = lerp(-30.5, -24.2, uHand)
  pose.armLY = lerp(0.0,    12.5, uHand)
  pose.armLRot = lerp(-0.18, 0.0, uHand)
  pose.armLBend = -1

  -- Foice Carmesim (orientação real) arrastada pela mão direita
  sc.visible = true
  sc.outwardFlip = false
  sc.scale = 1.0
  sc.alpha = st.bodyAlpha
  sc.isEmbedded = false
  sc.drawBehindBody = false
  sc.x = lerp(8.0, 34.0, uStep)
  sc.y = lerp(-4.0, -14.0, uStep)
  sc.rot = lerp(0.28, -0.18, uStep)
  sc.handRGrip = true
  sc.handRGripY = 6.0

  local gxR, gyR = scythe.getShaftPoint(sc.x, sc.y, sc.rot, 1.0, 6.0)
  pose.armRMode = "GRIP"
  pose.armRX = gxR
  pose.armRY = gyR
  pose.armRRot = sc.rot
  pose.armRBend = 1
  pose.armRInFront = false
end

-- Ato 4 (0.68–0.88): O Veredito e as Três Lanternas
local function evalAct4(p, _fc, pose, sc, st)
  local u = seg(p, 0.68, 0.88)
  local ez = smoothstep(u)
  local uUp = smoothstep(seg(u, 0.0, 0.30))
  local uSweep = smoothstep(seg(u, 0.30, 0.80))

  -- Portal implode verticalmente das pontas ao centro e some 100% antes de p = 0.74
  local imp = smoothstep(seg(p, 0.68, 0.735))
  st.portalX = -18.0
  st.portalOpen = 1.0 - imp
  st.portalAlpha = 1.0 - imp
  st.portalVertScale = 1.0 - smoothstep(seg(p, 0.68, 0.74)) * 0.78
  st.portalImplode = imp
  st.tearHeat = 0.30 * (1.0 - imp)
  st.ripY = PORTAL_BOT_Y
  st.useBodyClip = false
  st.bodyAlpha = 1.0
  st.mistAlpha = 1.0
  st.mistConverge = 0.0

  sc.visible = true
  sc.outwardFlip = false
  sc.scale = 1.0
  sc.alpha = 1.0
  sc.isEmbedded = false
  sc.drawBehindBody = false
  sc.x, sc.y, sc.rot = evalAct4ScythePose(p)
  sc.slashAlpha = sin(seg(p, 0.72, 0.855) * PI)

  pose.useLegIK = true
  pose.shadowAlpha = 1.0
  pose.pelvisX = 0.0
  pose.pelvisY = 0.0
  pose.pelvisRot = 0.0
  pose.footLX = -9.2; pose.footLY = 60.0; pose.footLRot = 0.0; pose.kneeBendL = 1
  pose.footRX =  9.2; pose.footRY = 60.0; pose.footRRot = 0.0; pose.kneeBendR = -1
  pose.torsoX = 0.0
  pose.torsoY = 0.0
  pose.torsoLean = (u < 0.30) and lerp(0.02, -0.07, uUp) or lerp(-0.07, 0.03, uSweep)
  pose.cloakDragX = lerp(-2.0, 0.0, ez)
  pose.cloakLift = sin(u * PI) * 6.5
  pose.shawlLift = sin(u * PI) * 4.5
  pose.headTilt = (u < 0.30) and lerp(-0.04, -0.08, uUp) or lerp(-0.08, 0.0, uSweep)
  pose.jawDrop = sin(u * PI) * 0.24

  local rGripY = lerp(6.0, 0.0, ez)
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
  pose.armLX = lerp(-24.2, -28.0, sin(u * PI))
  pose.armLY = lerp(12.5, 4.0, sin(u * PI))
  pose.armLRot = lerp(0.0, 0.16, sin(u * PI))
  pose.armLBend = -1
  pose.armLInFront = false
end

-- Ato 5 (0.88–1.00): Convergência Zero-Pop para CHASE
local function evalAct5(p, _fc, pose, sc, st)
  st.portalAlpha = 0.0
  st.portalOpen = 0.0
  st.mistAlpha = 1.0 - smoothstep(seg(p, 0.89, 0.99))
  st.mistConverge = 0.0
  st.bodyAlpha = 1.0
  st.useBodyClip = false
  st.outWaveU = seg(p, 0.89, 0.99)

  pose.shadowAlpha = 1.0
  pose.pelvisX = 0.0; pose.pelvisY = 0.0; pose.pelvisRot = 0.0
  pose.torsoX = 0.0; pose.torsoY = 0.0
  pose.spineAlpha = 1.0; pose.legsAlpha = 1.0; pose.pelvisAlpha = 1.0
  pose.torsoAlpha = 1.0; pose.cloakAlpha = 1.0; pose.shawlAlpha = 1.0
  pose.armsAlpha = 1.0; pose.skullAlpha = 1.0; pose.hoodAlpha = 1.0
  pose.armLInFront = false; pose.armRInFront = false
  pose.useLegIK = false

  sc.visible = true
  sc.outwardFlip = false
  sc.scale = 1.0
  sc.alpha = 1.0
  sc.isEmbedded = false
  sc.drawBehindBody = false
  sc.handRGrip = true
  sc.handRGripY = 0.0
  sc.handLGrip = false

  if p < 0.955 then
    local u = seg(p, 0.88, 0.955)
    local ez = smoothstep(u)
    local overshoot = sin(u * PI) * (1.0 - u)
    sc.x = lerp(31.0, mats.SCYTHE_PIVOT_X, ez)
    sc.y = lerp(-15.5, mats.SCYTHE_PIVOT_Y, ez) + overshoot * 3.0
    sc.rot = lerp(-0.38, scythe.BASE_REST_ROT, ez) + overshoot * 0.08

    pose.torsoLean = lerp(0.03, 0.0, ez)
    pose.cloakLift = sin(u * PI) * -2.0
    pose.shawlLift = sin(u * PI) * -1.2
    pose.headTilt = sin(u * PI) * -0.04
    pose.jawDrop = sin(u * PI) * 0.22

    pose.armRMode = "GRIP"
    pose.armRX = sc.x
    pose.armRY = sc.y
    pose.armRRot = sc.rot
    pose.armRBend = 1

    pose.armLMode = "OPEN"
    pose.armLX = -24.2
    pose.armLY = 12.5
    pose.armLRot = 0.0
    pose.armLBend = -1
  else
    sc.x = mats.SCYTHE_PIVOT_X
    sc.y = mats.SCYTHE_PIVOT_Y
    sc.rot = scythe.BASE_REST_ROT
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
-- 7. API Pública (Framing Herói × Chefe, Draw, Cinema Eclipse & Skip Hint)
-- ============================================================================
function M.getIntroProgress(boss)
  local dur = max(1, (boss and boss.introDuration) or M.DURATION)
  return clamp01(1.0 - (((boss and boss.introTimer) or 0) / dur))
end

function M.isBossBarHidden(boss)
  if boss and boss.bossId == 3 and boss.actionState == "SPAWN_INTRO" then
    return M.getIntroProgress(boss) < 0.90
  end
  return false
end

function M.getHeroFocusAttenuation(boss)
  if not (boss and boss.bossId == 3 and boss.actionState == "SPAWN_INTRO") then
    return 1.0
  end
  local p = M.getIntroProgress(boss)
  if p < 0.08 then
    return lerp(1.0, 0.30, smoothstep(seg(p, 0.00, 0.08)))
  elseif p <= 0.88 then
    return 0.30
  end
  return lerp(0.30, 1.0, smoothstep(seg(p, 0.88, 1.00)))
end

function M.drawEclipseOverlay(boss, cam, viewW, viewH)
  if not (boss and boss.bossId == 3 and boss.actionState == "SPAWN_INTRO") then
    return
  end
  local vw = max(1, viewW or 1280)
  local vh = max(1, viewH or 720)
  local p = M.getIntroProgress(boss)
  local alpha
  if p < 0.08 then
    alpha = 0.86 * smoothstep(seg(p, 0.00, 0.08))
  elseif p < 0.44 then
    alpha = 0.86
  elseif p < 0.68 then
    alpha = lerp(0.86, 0.74, smoothstep(seg(p, 0.44, 0.68)))
  elseif p < 0.88 then
    alpha = lerp(0.74, 0.66, sin(seg(p, 0.68, 0.88) * PI) * 0.50)
  else
    alpha = 0.66 * (1.0 - smoothstep(seg(p, 0.88, 1.00)))
  end
  if alpha <= 0.005 then return end

  local facing = ((boss.facing or 1) < 0) and -1 or 1
  local worldFocusX = (boss.x or 0) + ((p < 0.48) and (facing * PORTAL_X * M.BODY_SCALE) or 0)
  local worldFocusY = (boss.y or 0) - 18
  local sx, sy = vw * 0.5, vh * 0.5
  if cam and cam.worldToScreen then
    sx, sy = cam.worldToScreen(worldFocusX, worldFocusY)
  end
  sx = max(vw * 0.15, min(vw * 0.85, sx))
  sy = max(vh * 0.18, min(vh * 0.82, sy))

  local minDim = min(vw, vh)
  local r0 = max(82, minDim * lerp(0.13, 0.25, smoothstep(seg(p, 0.28, 0.72))))
  local r1 = max(vw, vh) * 0.78

  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)
  vg.setFillGradient(setRad(mats.SHARED.veilEclipseVig, sx, sy, r0, sx, sy, r1))
  vg.fillRect(0, 0, vw, vh)
  vg.setFillGradient(nil)
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

local SKIP_HIT_RECT = { x = 0, y = 0, w = 0, h = 0, active = false }

function M.clearSkipHint()
  SKIP_HIT_RECT.active = false
end

function M.isPointInSkipHint(x, y)
  if not SKIP_HIT_RECT.active or x == nil or y == nil then return false end
  return x >= SKIP_HIT_RECT.x and x <= SKIP_HIT_RECT.x + SKIP_HIT_RECT.w
    and y >= SKIP_HIT_RECT.y and y <= SKIP_HIT_RECT.y + SKIP_HIT_RECT.h
end

function M.drawSkipHint(boss, cam, viewW, viewH, _fonts, i18n, tFrame, isTouch, canSkip)
  SKIP_HIT_RECT.active = false
  if not canSkip or not boss or boss.bossId ~= 3 or boss.actionState ~= "SPAWN_INTRO" then
    return nil
  end
  local p = M.getIntroProgress(boss)
  if p < 0.08 or p >= 0.90 then return nil end

  local vw = max(1, viewW or 1280)
  local vh = max(1, viewH or 720)
  local lb = (cam and cam.cinematic and cam.cinematic.letterboxProgress) or 0
  local barH = floor(vh * 0.11 * lb)
  if barH < 24 then return nil end

  local fadeIn = smoothstep(seg(p, 0.08, 0.14))
  local fadeOut = 1.0 - smoothstep(seg(p, 0.84, 0.90))
  local pulse = 0.72 + 0.18 * sin((tFrame or 0) * 0.07)
  local alpha = fadeIn * fadeOut * pulse
  if alpha <= 0.02 then return nil end

  local labelKey = isTouch and "match.bossIntro.skipTouch" or "match.bossIntro.skipDesktop"
  local label = (i18n and i18n.t) and i18n.t(labelKey) or (isTouch and "TAP TO SKIP" or "[SPACE] SKIP")
  local font = theme.font("cinzel", isTouch and 11 or 11.5, 700)
  local textW = font:getWidth(label)
  local pillH = min(barH - 10, isTouch and 30 or 28)
  local pillW = textW + 26
  local rightMargin = (vw < vh) and 14 or 22
  local px = floor(vw - rightMargin - pillW)
  local py = floor(vh - barH * 0.5 - pillH * 0.5)

  local lg = love.graphics
  lg.setColor(0.03, 0.06, 0.08, 0.78 * alpha)
  theme.drawChamferRect("fill", px, py, pillW, pillH, 5)
  lg.setLineWidth(1.0)
  lg.setColor(0.23, 0.84, 0.86, 0.55 * alpha)
  theme.drawChamferRect("line", px, py, pillW, pillH, 5)
  lg.setFont(font)
  lg.setColor(0.90, 0.97, 0.97, 0.94 * alpha)
  lg.printf(label, px, py + (pillH - font:getHeight()) * 0.5, pillW, "center")
  lg.setColor(1, 1, 1, 1)

  SKIP_HIT_RECT.x = px - 8
  SKIP_HIT_RECT.y = py - 8
  SKIP_HIT_RECT.w = pillW + 16
  SKIP_HIT_RECT.h = pillH + 16
  SKIP_HIT_RECT.active = true
  return SKIP_HIT_RECT
end

function M.getIntroFraming(boss, baseZoom, viewW, viewH, player)
  local bz = baseZoom or 1.0
  local vw = viewW or 1280
  local vh = viewH or 720
  local isPortrait = vh > vw
  local p = M.getIntroProgress(boss)

  local zMult, focusYOff, heroBias
  if p < 0.20 then
    local u = smoothstep(seg(p, 0.00, 0.20))
    zMult = isPortrait and lerp(0.90, 0.98, u) or lerp(0.94, 1.04, u)
    focusYOff = -18.0
    heroBias = 0.30
  elseif p < 0.44 then
    local u = smoothstep(seg(p, 0.20, 0.44))
    zMult = isPortrait and lerp(0.98, 0.90, u) or lerp(1.04, 0.96, u)
    focusYOff = lerp(-18.0, -24.0, u)
    heroBias = lerp(0.30, 0.22, u)
  elseif p < 0.68 then
    local u = smoothstep(seg(p, 0.44, 0.68))
    zMult = isPortrait and lerp(0.90, 0.78, u) or lerp(0.96, 0.76, u)
    focusYOff = lerp(-24.0, -58.0, u)
    heroBias = lerp(0.22, 0.26, u)
  elseif p < 0.88 then
    local u = smoothstep(seg(p, 0.68, 0.88))
    zMult = isPortrait and lerp(0.78, 0.74, u) or lerp(0.76, 0.72, u)
    focusYOff = isPortrait and lerp(-36.0, -48.0, u) or lerp(-58.0, -86.0, u)
    heroBias = 0.26
  else
    local u = smoothstep(seg(p, 0.88, 1.00))
    zMult = isPortrait and lerp(0.74, 0.80, u) or lerp(0.72, 0.80, u)
    focusYOff = isPortrait and lerp(-48.0, -16.0, u) or lerp(-86.0, -18.0, u)
    heroBias = lerp(0.26, 0.36, u)
  end

  local bx = (boss and boss.x) or 0
  local by = (boss and boss.y) or 0
  local focusX, focusY = bx, by + focusYOff
  local spanW = 420.0

  if player ~= nil then
    local px, py = player.x or bx, player.y or by
    local dx, dy = px - bx, py - by
    local dist = sqrt(dx * dx + dy * dy)
    if dist > 1.0 and dist <= 380.0 then
      if isPortrait then
        local bossHalfSpan = (p >= 0.68) and 155.0 or 145.0
        local heroHalfSpan = 44.0
        local minX = min(px - heroHalfSpan, bx - bossHalfSpan)
        local maxX = max(px + heroHalfSpan, bx + bossHalfSpan)
        local boxMidX = (minX + maxX) * 0.5
        local retBlend = (p >= 0.88) and (smoothstep(seg(p, 0.88, 1.00)) * 0.22) or 0.0
        focusX = lerp(boxMidX, px, retBlend)
        focusY = by + focusYOff + dy * 0.06
        spanW = max(360.0, maxX - minX)
      else
        focusX = bx + dx * heroBias
        focusY = by + focusYOff + dy * heroBias * 0.22
        local leftNeed = max(170.0, abs(focusX - px) + 52.0)
        local rightNeed = max(170.0, abs(bx - focusX) + 150.0)
        spanW = max(420.0, 2.0 * max(leftNeed, rightNeed))
      end
    end
  end

  local padW = isPortrait and 18 or 32
  local fitW = max(0.4, (vw - padW) / spanW)
  local fitH = max(0.4, (vh - 56) / 410.0)
  local targetZoom = max(0.4, min(bz * zMult, fitW, fitH))
  return targetZoom, focusX, focusY
end

function M.draw(e, frameCount)
  if not e then return end
  local fc = frameCount or 0
  local p = M.getIntroProgress(e)
  local facing = ((e.facing or 1) < 0) and -1 or 1
  local pal, gr = mats.PALS.p1, mats.GRADS.p1

  local pose = POSE_SCRATCH
  local sc = SCYTHE_SCRATCH
  local st = STAGE_SCRATCH
  resetPose(pose)
  resetScythe(sc)
  resetStage(st)

  MOCK_BODY.clothWavePhase = (fc * 0.018) % 1.0

  if p < 0.20 then
    evalAct1(p, fc, pose, sc, st)
  elseif p < 0.44 then
    evalAct2(p, fc, pose, sc, st)
  elseif p < 0.68 then
    evalAct3(p, fc, pose, sc, st)
  elseif p < 0.88 then
    evalAct4(p, fc, pose, sc, st)
  else
    evalAct5(p, fc, pose, sc, st)
  end

  computePortalGeometry(st, fc)

  RENDER_CTX.e = e
  RENDER_CTX.fc = fc
  RENDER_CTX.pal = pal
  RENDER_CTX.gr = gr
  RENDER_CTX.pose = pose
  RENDER_CTX.sc = sc
  RENDER_CTX.st = st
  RENDER_CTX.useNilPose = (p >= 0.985)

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

  -- 2. Névoa traseira sutil & onda sepulcral final
  drawGroundMist(st, fc, gr, false)
  drawFinalSepulchralWave(st, pal)

  -- 3. Portal vertical do Véu (Z-order separado: borda esquerda só fica à frente durante stencil)
  vg.push()
  vg.scale(M.BODY_SCALE, M.BODY_SCALE)

  drawVeilPortalBack(st, fc, pal)
  drawVeilSlitGlow(st, fc, pal)

  if st.useScytheClip then
    vg.clip(clipFrontOfSlitFn, drawClippedScytheCb)
    drawVeilPortalLeftEdge(st, fc, pal)
    drawScytheRipSlash(st, p, fc, pal)
  elseif st.useBodyClip then
    vg.clip(clipPortalEmergeFn, drawClippedEmergeCb)
    drawVeilPortalLeftEdge(st, fc, pal)
  else
    -- Quando Thanatos já atravessou (p >= 0.54), AMBAS as bordas do portal ficam atrás dele!
    drawVeilPortalLeftEdge(st, fc, pal)
    if st.bodyAlpha > 0.01 and BODY_PARTS and BODY_PARTS.drawBodyCore then
      local pushedB = false
      if st.bodyAlpha < 0.999 then vg.push(); vg.mulAlpha(st.bodyAlpha); pushedB = true end
      BODY_PARTS.drawBodyCore(MOCK_BODY, fc, 0, false, false, false, 0, pal, gr, false, nil, RENDER_CTX.useNilPose and nil or pose)
      if pushedB then vg.pop() end
    end
  end

  drawScytheFlourishArc(sc, p, fc, pal)

  if (not st.useScytheClip) and (not st.useBodyClip) and sc.visible and sc.alpha > 0.01 then
    local pushedS = false
    if sc.alpha < 0.999 then vg.push(); vg.mulAlpha(sc.alpha); pushedS = true end
    scythe.drawFreeScythe(sc.x, sc.y, sc.rot, sc.scale, sc.isEmbedded, false, false, false, false, sc.outwardFlip, fc)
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

  -- 4. Estilhaços/brasas do rasgo & névoa frontal sutil
  drawVeilShards(p, fc, pal)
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
-- 8. Auto-teste Headless Zero-GC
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
    assert(M.DURATION == 420, "Expected DURATION=420 for Veil intro")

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
      bossId = 3,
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

    -- Helpers de cinema
    mock.introTimer = M.DURATION
    assert(M.isBossBarHidden(mock) == true, "Boss bar must hide at start of Veil intro")
    assert(abs(M.getHeroFocusAttenuation(mock) - 1.0) < 1e-4, "Hero focus starts at 1.0")
    mock.introTimer = M.DURATION * (1 - 0.50)
    assert(M.isBossBarHidden(mock) == true, "Boss bar must stay hidden in Act 3")
    assert(abs(M.getHeroFocusAttenuation(mock) - 0.30) < 1e-4, "Hero focus must attenuate to 0.30")
    mock.introTimer = M.DURATION * (1 - 0.95)
    assert(M.isBossBarHidden(mock) == false, "Boss bar must show during Act 5")
    mock.introTimer = 0
    assert(abs(M.getHeroFocusAttenuation(mock) - 1.0) < 1e-4, "Hero focus must restore to 1.0")

    -- Portal já 100% implodido em Act 4 p = 0.78 (zero bastão residual)
    mock.introTimer = M.DURATION * (1 - 0.78)
    vg.reset()
    M.draw(mock, 300)
    assert(STAGE_SCRATCH.portalAlpha == 0.0 and STAGE_SCRATCH.portalOpen == 0.0, "Portal must be fully imploded before p=0.78")

    -- Unclip já concluído em Act 3 p = 0.56 (Thanatos 100% à frente do portal)
    mock.introTimer = M.DURATION * (1 - 0.56)
    vg.reset()
    M.draw(mock, 200)
    assert(STAGE_SCRATCH.useBodyClip == false, "Body must be fully unclipped by p=0.56")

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

    -- Verificação de enquadramento responsivo Desktop e Mobile (com e sem player)
    local mockHero = { x = mock.x - 230, y = mock.y + 16 }
    mock.introTimer = M.DURATION * 0.5
    local zD, xD, yD = M.getIntroFraming(mock, 1.0, 1280, 720)
    local zM, xM, yM = M.getIntroFraming(mock, 1.0, 390, 844)
    local zDp, xDp = M.getIntroFraming(mock, 1.0, 1280, 720, mockHero)
    local zMp, xMp = M.getIntroFraming(mock, 1.0, 390, 844, mockHero)
    assert(zD >= 0.4 and xD == mock.x and type(yD) == "number", "Invalid Desktop getIntroFraming")
    assert(zM >= 0.4 and xM == mock.x and type(yM) == "number", "Invalid Mobile getIntroFraming")
    assert(zDp >= 0.4 and xDp < mock.x, "Desktop hero framing must bias toward hero")
    assert(zMp >= 0.4 and xMp < mock.x, "Mobile hero framing must center hero + boss")

    -- Verificação de convergência exata em p = 1.0 (Zero-Pop para CHASE)
    mock.introTimer = 0
    mock.facing = 1
    vg.reset()
    M.draw(mock, 420)
    assert(SCYTHE_SCRATCH.x == mats.SCYTHE_PIVOT_X, "Final scythe X mismatch")
    assert(SCYTHE_SCRATCH.y == mats.SCYTHE_PIVOT_Y, "Final scythe Y mismatch")
    assert(abs(SCYTHE_SCRATCH.rot - scythe.BASE_REST_ROT) < 1e-4, "Final scythe rot mismatch")
    assert(SCYTHE_SCRATCH.isEmbedded == false, "Final scythe must not be embedded")
    assert(SCYTHE_SCRATCH.outwardFlip == false, "Final scythe outwardFlip must be false")
    assert(STAGE_SCRATCH.portalAlpha == 0.0, "Final portalAlpha must be 0.0")
    assert(STAGE_SCRATCH.bodyAlpha == 1.0, "Final bodyAlpha must be 1.0")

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
  print(string.format("[UNIT BOSS4 INTRO ZERO-GC] OK 120f delta=%.2fKB tri=%d shadow=%d dash=%d acts=5 veil=420f", deltaKb, triCalls, shadowCalls, dashCalls))
  return true
end

return M
