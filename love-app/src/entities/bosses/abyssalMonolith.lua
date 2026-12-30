-- Boss 2: Ignis Lithos, o Monólito Abissal (src/entities/bosses/abyssalMonolith/*)
-- 3 Phases (100% -> <60% -> <25%), Litocisto Orbitals + Thermal Vents + 150f Seismic Collapse, 9 Skills.

local bossPhaseCinematic = require("src.systems.bossPhaseCinematic")
local abyssalMonolithRenderer = require("src.render.bosses.abyssalMonolithRenderer")
local abyssalMonolithHands = require("src.render.bosses.abyssalMonolithHands")
local abyssalMonolithIntro = require("src.render.bosses.abyssalMonolithIntro")
local groundCracks = require("src.render.groundCracks")
local i18n = require("src.core.i18n")

local function emitIntroLightFlash(x, y, radius, r, g, b, intensity, duration)
  local lsMod = package.loaded["src.render.lightingSystem"]
  if lsMod and lsMod.addImpactFlash then
    lsMod.addImpactFlash(x, y, radius, r, g, b, intensity, duration)
  end
end

local M = {}

local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil
local random = math.random
local PI = math.pi
local TAU = PI * 2

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

M.DEATH_DURATION = 450
M.DEATH_ACT1_END = 79
M.DEATH_ACT2_END = 180
M.DEATH_ACT3_END = 281
M.DEATH_ARENA_SWAP_FRAME = 372
M.DEATH_SKIP_MIN_FRAMES = 75
M.DEATH_SKIP_FADE_FRAMES = 18
M.DEATH_AUDIO = {
  chainSnap = { noJitter = true },
  porcelainCrack = { noJitter = true },
  collapseSeal = { noJitter = true },
  clang = { pitch = 0.88 },
  shatter = { pitch = 0.78 },
  thud1 = { pitch = 0.76 },
  thud2 = { pitch = 0.68 },
  slam = { pitch = 0.74 },
  bell = { pitch = 0.82 },
  mistPeak = { pitch = 0.58 },
  shut = { pitch = 0.62 },
}

M.CONFIG = {
  bossId = 2,
  name = "Monólito Abissal",
  title = "MONÓLITO ABISSAL",
  subtitle = "IGNIS LITHOS, O TITÃ DE BASALTO",
  hp = 108000,
  radius = 48,
  speed = 1.35,
  damage = 88,
  xp = 1200,
  color = "#c0392b",
  introDuration = 360,
  deathDuration = M.DEATH_DURATION,
}

local ORBITAL_DIST = 114
local SWEEP_ARC_HALF = PI * (75 / 180)       -- 150° total (±75°)
local SWEEP_WINDUP_OFFSET = PI * (85 / 180)  -- armado a ±85° no windup
local SWEEP_HAND_RADIUS = 185                -- raio físico da varredura da mão
local SWEEP_HIT_RADIUS = 215                 -- alcance/raio do telégrafo e dano
local SWEEP_FURROW_RADII = { 132, 172, 210 }
local SWEEP_FURROW_FRACS = { 0.22, 0.58, 0.92 }
local SWEEP_FURROW_PREV_FRACS = { 0.0, 0.22, 0.58 }
local LIVE_ORBS = {}

local function wrapAngleDiff(a)
  while a > PI do a = a - TAU end
  while a < -PI do a = a + TAU end
  return a
end

local function countLiveMagmaSlags(world)
  local cnt = 0
  local list = world and world.enemies
  if not list then return 0 end
  for i = 1, #list do
    local m = list[i]
    if m and not m.dead and (m.hp or 0) > 0 and m.baseType == "MAGMA_SLAG" then
      cnt = cnt + 1
    end
  end
  return cnt
end

local function spawnOrbitals(e, world, count, hp)
  e.orbitals = {}
  local isIntro = (e.actionState == "SPAWN_INTRO")
  for i = 1, count do
    local ang = ((i - 1) / count) * TAU
    local o = {
      id = (e.id or 2000) * 100 + i,
      baseType = "LITOCISTO",
      type = "LITOCISTO",
      isBossSubTarget = true,
      parentBoss = e,
      active = true,
      isTargetable = not isIntro,
      angle = ang,
      orbitAngle = ang,
      dist = ORBITAL_DIST,
      pulseOffset = (i - 1) * 1.5,
      x = (e.x or 0) + cos(ang) * ORBITAL_DIST,
      y = (e.y or 0) + sin(ang) * ORBITAL_DIST,
      vx = 0, vy = 0,
      radius = 17,
      hp = hp,
      maxHp = hp,
      color = "#e67e22",
      facing = 1,
      hitFlash = 0,
      knockbackMult = 0,
      dead = false,
      xp = 0,
      fireTimer = 110 + i * 42,
      chargeGlow = 0,
    }
    e.orbitals[i] = o
    if world and world.enemies then
      world.enemies[#world.enemies + 1] = o
    end
  end
  e.damageMitigation = min(0.60, count * 0.15)
  if world and world.grid and world.grid.rebuild then
    world.grid:rebuild(world.enemies)
  end
end

local function cleanupOrbitals(e, world)
  if not e.orbitals then return end
  for i = 1, #e.orbitals do
    local o = e.orbitals[i]
    if o then
      o.active = false
      o.hp = 0
      o.dead = true
    end
  end
  e.orbitals = {}
end

local function clearCombatLocks(e)
  e.damageTakenMult = 1.0
  e.comboNext = nil
  e.isReCharge = false
  e.isComboWhirl = false
  e.charge = nil
  e.aimLocked = false
  e.siphonBlockedByPillar = nil
  e.pendingPillars = {}
  e.sweepIsCombo = false
  e.sweepHitDone = false
  e.sweepProgress = 0
  e.sweepFurrowIdx = 0
  e.sweepSlashFade = 0
end

local function selectNextSkill(e, dist, player)
  if e.comboNext == "SLAM_FOLLOWUP" or e.comboNext == "TECTONIC_SLAM" then
    local nxt = e.comboNext
    e.comboNext = nil
    return nxt
  end
  if e.isPhase3 and (e.cataclysmCooldown or 0) <= 0 then
    return "CATACLYSM_CORE"
  end
  if (e.meleeContactTimer or 0) >= 55 and (e.repulsionCooldown or 0) <= 0 and dist < 135 then
    e.meleeContactTimer = 0
    e.repulsionCooldown = 120
    return "PLATE_WHIRL"
  end

  local isP2Plus = e.hasTransitionedP2 or e.isPhase3
  local canPillars = (#(e.pillars or {}) < 2) and ((e.pillarCooldown or 0) <= 0)
  local w = {}
  if dist < 135 then
    w.TECTONIC_SLAM = 42; w.PORCELAIN_SWEEP = 36; w.PLATE_WHIRL = 32; w.EPICENTER_SURGE = 26
  elseif dist <= 245 then
    w.TECTONIC_SLAM = 42; w.PORCELAIN_SWEEP = 40; w.EPICENTER_SURGE = 26
    if isP2Plus then w.SEISMIC_CLAP = 34 else w.VOLCANIC_FISSURE = 24 end
    w.MOLTEN_SALVO = 16; w.TECTONIC_CROSS_SURGE = 14
    if canPillars then w.PILLAR_UPHEAVAL = 38 end
  elseif dist <= 430 then
    if dist <= 265 then w.PORCELAIN_SWEEP = 34 end
    if isP2Plus then w.SEISMIC_CLAP = 44 else w.VOLCANIC_FISSURE = 34 end
    w.MOLTEN_SALVO = 42; w.TECTONIC_CROSS_SURGE = 30
    if dist >= 260 then w.MAGMA_SIPHON = 26 end
    if canPillars then w.PILLAR_UPHEAVAL = 38 end
  else
    w.MOLTEN_SALVO = 46; w.MAGMA_SIPHON = 42
    if isP2Plus then w.SEISMIC_CLAP = 36 else w.VOLCANIC_FISSURE = 26 end
    w.TECTONIC_CROSS_SURGE = 28
    if canPillars then w.PILLAR_UPHEAVAL = 30 end
  end

  if player and player.isMoving then
    local pSpd = sqrt((player.vx or 0)^2 + (player.vy or 0)^2)
    local nx, ny = (player.x - e.x) / max(1, dist), (player.y - e.y) / max(1, dist)
    local radVel = (player.vx or 0) * nx + (player.vy or 0) * ny
    local tanVel = abs(-(player.vx or 0) * ny + (player.vy or 0) * nx)
    if pSpd > 0.3 and tanVel > abs(radVel) * 0.75 then
      if w.TECTONIC_CROSS_SURGE then w.TECTONIC_CROSS_SURGE = w.TECTONIC_CROSS_SURGE * 1.45 end
      if w.PORCELAIN_SWEEP then w.PORCELAIN_SWEEP = w.PORCELAIN_SWEEP * 1.25 end
    end
    if radVel > 0 and dist > 260 then
      if w.MAGMA_SIPHON then w.MAGMA_SIPHON = w.MAGMA_SIPHON * 1.4 end
      if w.MOLTEN_SALVO then w.MOLTEN_SALVO = w.MOLTEN_SALVO * 1.35 end
      if w.SEISMIC_CLAP then w.SEISMIC_CLAP = w.SEISMIC_CLAP * 1.25 end
      if w.VOLCANIC_FISSURE then w.VOLCANIC_FISSURE = w.VOLCANIC_FISSURE * 1.15 end
    end
  end

  if e.lastUsedSkill and w[e.lastUsedSkill] then
    w[e.lastUsedSkill] = w[e.lastUsedSkill] * 0.18
  end
  if e.lastUsedSkill == "TECTONIC_SLAM" or e.lastUsedSkill == "SLAM_FOLLOWUP" then
    w.VOLCANIC_FISSURE = nil
    if e.lastUsedSkill == "SLAM_FOLLOWUP" and w.TECTONIC_SLAM then
      w.TECTONIC_SLAM = w.TECTONIC_SLAM * 0.18
    end
    if w.PORCELAIN_SWEEP then w.PORCELAIN_SWEEP = w.PORCELAIN_SWEEP * 0.45 end
  elseif e.lastUsedSkill == "PORCELAIN_SWEEP" then
    w.VOLCANIC_FISSURE = nil
    if w.TECTONIC_SLAM then w.TECTONIC_SLAM = w.TECTONIC_SLAM * 0.45 end
  end

  local total = 0
  for _, v in pairs(w) do total = total + v end
  if total <= 0 then return "TECTONIC_SLAM" end
  local roll, acc = random() * total, 0
  for k, v in pairs(w) do
    acc = acc + v
    if roll <= acc then return k end
  end
  return "TECTONIC_SLAM"
end

local function initSecondaryRig(e)
  if not e.gauntlets then
    e.gauntlets = {
      left  = { x = -76, y = 30, lift = 0,  rot = 0.12,  grip = 0.16, heat = 0.25 },
      right = { x =  84, y = 22, lift = 10, rot = -0.18, grip = 0.44, heat = 0.42 },
    }
  end
  local gl, gr = e.gauntlets.left, e.gauntlets.right
  if gl and gl.pose == nil then
    gl.pose = "DORSAL"
    gl.spread = 0.68
    gl.curl = 0.22
    gl.palmScale = 1.0
    gl.wristLagX = 0
    gl.wristLagY = 0
    gl.prevX = gl.x or -76
    gl.prevY = gl.y or 30
  end
  if gr and gr.pose == nil then
    gr.pose = "PALM_UP"
    gr.spread = 0.56
    gr.curl = 0.34
    gr.palmScale = -1.0
    gr.wristLagX = 0
    gr.wristLagY = 0
    gr.prevX = gr.x or 84
    gr.prevY = gr.y or 22
  end
  for sIdx = 1, 2 do
    local g = (sIdx == 1) and gl or gr
    if g and g.scale == nil then
      g.worldOffX = 0
      g.worldOffY = 0
      g.rotWorld = nil
      g.rotWorldMix = 0
      g.scale = 1.0
      g.zDepth = 1.0
      g.trailIntensity = 0
    end
    if g and g.trail == nil then
      g.trail = {
        { x = 0, y = 0, rot = 0, scale = 1, valid = false },
        { x = 0, y = 0, rot = 0, scale = 1, valid = false },
        { x = 0, y = 0, rot = 0, scale = 1, valid = false },
        { x = 0, y = 0, rot = 0, scale = 1, valid = false },
        { x = 0, y = 0, rot = 0, scale = 1, valid = false },
      }
      g.trailHead = 0
      g.trailCount = 0
      g.trailAcc = 0
    end
  end
  if not e.wings or #e.wings ~= 6 then
    e.wings = {
      { side = -1, tier = 1, baseAng = -0.75, ang = -0.75, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 0.0000, zDepth = 1.0, heat = 0.25, shudder = 0 },
      { side =  1, tier = 1, baseAng =  0.75, ang =  0.75, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 1.0472, zDepth = 1.0, heat = 0.25, shudder = 0 },
      { side = -1, tier = 2, baseAng = -0.40, ang = -0.40, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 2.0944, zDepth = 1.0, heat = 0.25, shudder = 0 },
      { side =  1, tier = 2, baseAng =  0.40, ang =  0.40, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 3.1416, zDepth = 1.0, heat = 0.25, shudder = 0 },
      { side = -1, tier = 3, baseAng =  0.22, ang =  0.22, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 4.1888, zDepth = 1.0, heat = 0.25, shudder = 0 },
      { side =  1, tier = 3, baseAng = -0.22, ang = -0.22, dist = 0, flare = 0, elev = 0, spinMix = 0, orbitAng = 5.2360, zDepth = 1.0, heat = 0.25, shudder = 0 },
    }
  end
  if not e.spine then
    e.spine = { gap = 0, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0, finialVelY = 0, cavityHeat = 0.30 }
  end
  if not e.chains or not e.chains.left or not e.chains.right then
    e.chains = {
      left  = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0 },
      right = { ang1 = 0, vel1 = 0, ang2 = 0, vel2 = 0, slack = 0 },
    }
  end
  if not e.eye then
    e.eye = { slitOpen = 0.72, lookX = 0.82, lookY = 0.10, flare = 0.0, crackGlow = 0.0 }
  end
  if e.rimFlash == nil then e.rimFlash = 0 end
  if e.salvoRecoilL == nil then e.salvoRecoilL = 0 end
  if e.salvoRecoilR == nil then e.salvoRecoilR = 0 end
  if e.whirlHandAng == nil then e.whirlHandAng = 0 end
  if e.sweepHand == nil then e.sweepHand = 1 end
  if e.sweepDir == nil then e.sweepDir = 1 end
  if e.sweepStartAng == nil then e.sweepStartAng = 0 end
  if e.sweepEndAng == nil then e.sweepEndAng = 0 end
  if e.sweepCurAng == nil then e.sweepCurAng = 0 end
  if e.sweepPrevAng == nil then e.sweepPrevAng = 0 end
  if e.sweepProgress == nil then e.sweepProgress = 0 end
  if e.sweepHitDone == nil then e.sweepHitDone = false end
  if e.sweepIsCombo == nil then e.sweepIsCombo = false end
  if e.sweepFurrowIdx == nil then e.sweepFurrowIdx = 0 end
  if e.sweepSlashFade == nil then e.sweepSlashFade = 0 end
  if e.sweepSlashStartAng == nil then e.sweepSlashStartAng = 0 end
  if e.sweepSlashEndAng == nil then e.sweepSlashEndAng = 0 end
  if e.sweepSlashDir == nil then e.sweepSlashDir = 1 end
  if e.rigPrevVx == nil then e.rigPrevVx = 0 end
  if e.rigPrevLean == nil then e.rigPrevLean = e.waistLean or 0.11 end
  if e.rigPrevBob == nil then e.rigPrevBob = (e.floatBob or 0) + (e.bodyDropY or 0) end
  if e.rigLastImpactTimer == nil then e.rigLastImpactTimer = 0 end
end

local function updateHandPoseMetadata(e, gl, gr, curSt, isImpact, impSkill, dt60, fc)
  local lPose, lSpread, lCurl, lPalm = "DORSAL", 0.68, 0.22, 1.0
  local rPose, rSpread, rCurl, rPalm = "PALM_UP", 0.56, 0.34, -1.0

  if curSt == "CHASE" and not isImpact then
    local fCount = fc or 0
    local pulseL = sin(fCount * 0.055) * 0.06
    local pulseR = sin(fCount * 0.055 + 1.4) * 0.06
    lSpread = lSpread + pulseL
    lCurl = max(0, min(1, lCurl - pulseL * 0.8))
    rSpread = rSpread + pulseR
    rCurl = max(0, min(1, rCurl - pulseR * 0.8))
  end

  if curSt == "RECOVERY" or curSt == "PILLAR_STAGGER" then
    lPose, lSpread, lCurl, lPalm = "LIMP", 0.36, 0.46, 1.0
    rPose, rSpread, rCurl, rPalm = "LIMP", 0.36, 0.46, 1.0
  elseif curSt == "SWEEPING_CLAW" then
    if (e.sweepHand or 1) >= 0 then
      rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.96, 0.34, 1.0
      lPose, lSpread, lCurl, lPalm = "DORSAL", 0.56, 0.34, 1.0
    else
      lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.96, 0.34, 1.0
      rPose, rSpread, rCurl, rPalm = "DORSAL", 0.56, 0.34, 1.0
    end
  elseif isImpact and impSkill == "PORCELAIN_SWEEP" then
    if (e.sweepHand or 1) >= 0 then
      rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.82, 0.42, 1.0
      lPose, lSpread, lCurl, lPalm = "DORSAL", 0.60, 0.30, 1.0
    else
      lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.82, 0.42, 1.0
      rPose, rSpread, rCurl, rPalm = "DORSAL", 0.60, 0.30, 1.0
    end
  elseif curSt == "WINDUP_SWEEP" then
    if (e.sweepHand or 1) >= 0 then
      rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.88, 0.56, 1.0
      lPose, lSpread, lCurl, lPalm = "DORSAL", 0.54, 0.36, 1.0
    else
      lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.88, 0.56, 1.0
      rPose, rSpread, rCurl, rPalm = "DORSAL", 0.54, 0.36, 1.0
    end
  elseif isImpact and impSkill == "TECTONIC_SLAM" then
    if (e.impactHand or 1) >= 0 then
      rPose, rSpread, rCurl, rPalm = "FIST", 0.18, 0.88, 1.0
      lPose, lSpread, lCurl, lPalm = "DORSAL", 0.60, 0.30, 1.0
    else
      lPose, lSpread, lCurl, lPalm = "FIST", 0.18, 0.88, 1.0
      rPose, rSpread, rCurl, rPalm = "DORSAL", 0.60, 0.30, 1.0
    end
  elseif isImpact and (impSkill == "EPICENTER_SURGE" or impSkill == "CHARGE_STOP") then
    if impSkill == "EPICENTER_SURGE" then
      local impEl = 1 - clamp01((e.impactTimer or 0) / max(1, e.impactMaxTimer or 18))
      if impEl >= 0.75 then
        lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.62, 0.58, 1.0
        rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.62, 0.58, 1.0
      else
        lPose, lSpread, lCurl, lPalm = "FIST", 0.14, 0.92, 1.0
        rPose, rSpread, rCurl, rPalm = "FIST", 0.14, 0.92, 1.0
      end
    else
      lPose, lSpread, lCurl, lPalm = "FIST", 0.14, 0.92, 1.0
      rPose, rSpread, rCurl, rPalm = "FIST", 0.14, 0.92, 1.0
    end
  elseif isImpact and impSkill == "SEISMIC_CLAP" then
    lPose, lSpread, lCurl, lPalm = "CLAP_FLAT", 0.34, 0.22, -1.0
    rPose, rSpread, rCurl, rPalm = "CLAP_FLAT", 0.34, 0.22, -1.0
  elseif isImpact and impSkill == "FISSURE_SLAM" then
    lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.88, 0.44, 1.0
    rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.88, 0.44, 1.0
  elseif isImpact and impSkill == "CROSS_SLASH" then
    lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.94, 0.34, 1.0
    rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.94, 0.34, 1.0
  elseif isImpact and impSkill == "PILLAR_PULL" then
    lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.54, 0.76, -1.0
    rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.54, 0.76, -1.0
  elseif isImpact and impSkill == "SALVO_FIRE" then
    local impEl = 1 - clamp01((e.impactTimer or 0) / max(1, e.impactMaxTimer or 18))
    if impEl < 0.72 then
      lPose, lSpread, lCurl, lPalm = "POINT_CAST", 0.48, 0.16, -1.0
      rPose, rSpread, rCurl, rPalm = "POINT_CAST", 0.48, 0.16, -1.0
    else
      lPose, lSpread, lCurl, lPalm = "PALM_UP", 0.86, 0.18, -1.0
      rPose, rSpread, rCurl, rPalm = "PALM_UP", 0.86, 0.18, -1.0
    end
  elseif isImpact and (impSkill == "PLATE_WHIRL" or impSkill == "SIPHON_BURST") then
    lPose, lSpread, lCurl, lPalm = "CHANNEL", 0.94, 0.10, -1.0
    rPose, rSpread, rCurl, rPalm = "CHANNEL", 0.94, 0.10, -1.0
  elseif isImpact and impSkill == "BARRAGE_CAST" then
    lPose, lSpread, lCurl, lPalm = "PALM_UP", 0.86, 0.18, -1.0
    rPose, rSpread, rCurl, rPalm = "PALM_UP", 0.86, 0.18, -1.0
  elseif curSt == "OVERHEAT_TRANSITION" then
    lPose, lSpread, lCurl, lPalm = "CHANNEL", 0.96, 0.10, -1.0
    rPose, rSpread, rCurl, rPalm = "CHANNEL", 0.96, 0.10, -1.0
  elseif curSt == "PROPAGATING_SURGE" then
    local sMax = max(1, e.surgeMaxTimer or e.maxActionTimer or 40)
    local sp = clamp01(1 - (e.actionTimer or 0) / sMax)
    local u = clamp01((sp - 0.30) / 0.70)
    lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.66 + 0.28 * u, 0.58 - 0.24 * u, 1.0
    rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.66 + 0.28 * u, 0.58 - 0.24 * u, 1.0
  elseif curSt == "WINDUP_SLAM" or curSt == "WINDUP_SLAM_FOLLOWUP" then
    if (-(e.impactHand or 1)) >= 0 then
      rPose, rSpread, rCurl, rPalm = "FIST", 0.12, 0.94, 1.0
      lPose, lSpread, lCurl, lPalm = "DORSAL", 0.56, 0.36, 1.0
    else
      lPose, lSpread, lCurl, lPalm = "FIST", 0.12, 0.94, 1.0
      rPose, rSpread, rCurl, rPalm = "DORSAL", 0.56, 0.36, 1.0
    end
  elseif curSt == "WINDUP_EPICENTER" or curSt == "WINDUP_CHARGE" or curSt == "CHARGING" then
    lPose, lSpread, lCurl, lPalm = "FIST", 0.14, 0.92, 1.0
    rPose, rSpread, rCurl, rPalm = "FIST", 0.14, 0.92, 1.0
  elseif curSt == "WINDUP_CLAP" then
    lPose, lSpread, lCurl, lPalm = "CLAP_FLAT", 0.78, 0.08, -1.0
    rPose, rSpread, rCurl, rPalm = "CLAP_FLAT", 0.78, 0.08, -1.0
  elseif curSt == "WINDUP_WHIRL" then
    lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.86, 0.38, 1.0
    rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.86, 0.38, 1.0
  elseif curSt == "WINDUP_CATACLYSM" or curSt == "CHANNELING_CATACLYSM" or curSt == "WINDUP_SALVO" then
    local spS = (curSt == "WINDUP_SALVO") and 0.48 or 0.64
    lPose, lSpread, lCurl, lPalm = "POINT_CAST", spS, 0.14, -1.0
    rPose, rSpread, rCurl, rPalm = "POINT_CAST", spS, 0.14, -1.0
  elseif curSt == "WINDUP_FISSURE" or curSt == "WINDUP_CROSS_FISSURE" then
    lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.76, 0.46, 1.0
    rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.76, 0.46, 1.0
  elseif curSt == "WINDUP_PILLARS" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 42))
    lPose, lSpread, lCurl, lPalm = "PALM_UP", 0.72 + 0.16 * wp, 0.24 + 0.36 * wp, -1.0
    rPose, rSpread, rCurl, rPalm = "PALM_UP", 0.72 + 0.16 * wp, 0.24 + 0.36 * wp, -1.0
  elseif curSt == "CHANNELING_SIPHON" then
    local pullWave = (1 - cos((fc or 0) * 0.15)) * 0.5
    lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.92 - 0.56 * pullWave, 0.14 + 0.72 * pullWave, -1.0
    rPose, rSpread, rCurl, rPalm = "CLAW_RAKE", 0.92 - 0.56 * pullWave, 0.14 + 0.72 * pullWave, -1.0
  elseif curSt == "WINDUP_BARRAGE" then
    lPose, lSpread, lCurl, lPalm = "PALM_UP", 0.74, 0.28, -1.0
    rPose, rSpread, rCurl, rPalm = "PALM_UP", 0.74, 0.28, -1.0
  elseif curSt == "SKID_TURN" then
    lPose, lSpread, lCurl, lPalm = "CLAW_RAKE", 0.84, 0.56, 1.0
    rPose, rSpread, rCurl, rPalm = "FIST", 0.16, 0.90, 1.0
  end

  local pLerp = isImpact and min(1.0, 0.38 * dt60) or min(1.0, 0.18 * dt60)
  local lagDecay = 0.78 ^ max(0.01, dt60)

  gl.pose = lPose
  gl.spread = (gl.spread or lSpread) + (lSpread - (gl.spread or lSpread)) * pLerp
  gl.curl = (gl.curl or lCurl) + (lCurl - (gl.curl or lCurl)) * pLerp
  gl.palmScale = (gl.palmScale or lPalm) + (lPalm - (gl.palmScale or lPalm)) * pLerp
  local ldx = max(-10, min(10, (gl.x or 0) - (gl.prevX or gl.x or 0)))
  local ldy = max(-10, min(10, (gl.y or 0) - (gl.prevY or gl.y or 0)))
  gl.wristLagX = max(-10, min(10, (gl.wristLagX or 0) * lagDecay - ldx * 0.35))
  gl.wristLagY = max(-10, min(10, (gl.wristLagY or 0) * lagDecay - ldy * 0.35))
  gl.prevX, gl.prevY = gl.x or 0, gl.y or 0

  gr.pose = rPose
  gr.spread = (gr.spread or rSpread) + (rSpread - (gr.spread or rSpread)) * pLerp
  gr.curl = (gr.curl or rCurl) + (rCurl - (gr.curl or rCurl)) * pLerp
  gr.palmScale = (gr.palmScale or rPalm) + (rPalm - (gr.palmScale or rPalm)) * pLerp
  local rdx = max(-10, min(10, (gr.x or 0) - (gr.prevX or gr.x or 0)))
  local rdy = max(-10, min(10, (gr.y or 0) - (gr.prevY or gr.y or 0)))
  gr.wristLagX = max(-10, min(10, (gr.wristLagX or 0) * lagDecay - rdx * 0.35))
  gr.wristLagY = max(-10, min(10, (gr.wristLagY or 0) * lagDecay - rdy * 0.35))
  gr.prevX, gr.prevY = gr.x or 0, gr.y or 0
end

local function updateSecondaryRig(e, curSt, isVulnNow, isWindupNow, isImpact, impSkill, dt60, fc)
  local wings = e.wings
  local isP2 = not not (e.hasTransitionedP2 or e.isEnraged)
  local isP3 = not not e.isPhase3
  local isCataclysm = (curSt == "WINDUP_CATACLYSM" or curSt == "CHANNELING_CATACLYSM")
  local phaseFlare = isP3 and 0.34 or (isP2 and 0.16 or 0.0)
  local phaseHeat = isP3 and 0.95 or (isP2 and 0.65 or 0.28)
  local wLerp = isImpact and min(1.0, 0.36 * dt60) or min(1.0, 0.16 * dt60)
  local orbitSpeed = 0

  -- 1. Six geometric wings
  local baseFlare, baseDist, baseElev, baseSpin, baseHeat, baseShudder =
    phaseFlare, isP3 and 7 or (isP2 and 3 or 0), 0, 0, phaseHeat, isP3 and 0.22 or 0

  if curSt == "RECOVERY" then
    baseFlare, baseDist, baseElev, baseHeat, baseShudder = -0.45, -4, 18, 0.0, 0
  elseif curSt == "PILLAR_STAGGER" then
    baseFlare, baseDist, baseElev, baseHeat, baseShudder = -0.28, -2, 10, 0.15, 0.95
  elseif curSt == "OVERHEAT_TRANSITION" then
    baseFlare, baseDist, baseHeat, baseShudder = 0.60, 14, 1.0, 1.0
  elseif isCataclysm then
    baseFlare, baseDist, baseSpin, baseHeat, baseShudder, orbitSpeed = 0.65, 18, 0.45, 1.0, 0.30, 0.032
  elseif curSt == "WINDUP_WHIRL" or (isImpact and impSkill == "PLATE_WHIRL") then
    baseFlare, baseDist, baseSpin, baseHeat, orbitSpeed = phaseFlare, 30, 1.0, 0.92, 0.26
  elseif curSt == "SWEEPING_CLAW" then
    baseFlare, baseDist, baseHeat, baseShudder = phaseFlare + 0.38, 8, 0.96, 0.62
  elseif isImpact and impSkill == "PORCELAIN_SWEEP" then
    baseFlare, baseShudder = phaseFlare + 0.24, 0.40
  elseif isImpact and impSkill == "TECTONIC_SLAM" then
    baseFlare, baseShudder = phaseFlare + 0.28, 0.65
  elseif isImpact and impSkill == "SEISMIC_CLAP" then
    baseFlare, baseShudder = -0.22, 0.80
  elseif (isImpact and impSkill == "EPICENTER_SURGE") or curSt == "PROPAGATING_SURGE" then
    baseFlare, baseDist, baseShudder = 0.48, 10, 0.45
  elseif curSt == "WINDUP_EPICENTER" then
    baseFlare, baseElev = -0.12, -10
  elseif curSt == "WINDUP_CLAP" then
    baseFlare, baseDist = 0.55, 12
  elseif curSt == "WINDUP_SALVO" or (isImpact and impSkill == "SALVO_FIRE") then
    baseFlare, baseDist, baseHeat, baseShudder = 0.22, 6, 0.95, 0.35
  elseif isImpact and impSkill == "SIPHON_BURST" then
    baseFlare, baseDist, baseHeat, baseShudder = 0.52, 12, 1.0, 0.75
  elseif isImpact and impSkill == "BARRAGE_CAST" then
    baseFlare, baseElev, baseHeat, baseShudder = 0.36, -8, 0.95, 0.45
  elseif curSt == "WINDUP_CHARGE" or curSt == "CHARGING" then
    baseFlare, baseDist = -0.34, -4
  elseif curSt == "SKID_TURN" then
    baseFlare, baseDist, baseShudder = 0.52, 10, 0.85
  elseif curSt == "CHANNELING_SIPHON" then
    baseFlare, baseDist, baseHeat = -0.18, -2, 0.90
  end

  local isGroundCast = (curSt == "WINDUP_FISSURE" or curSt == "WINDUP_CROSS_FISSURE"
    or curSt == "WINDUP_PILLARS" or curSt == "WINDUP_BARRAGE")
  local isSlamWindup = (curSt == "WINDUP_SLAM" or curSt == "WINDUP_SLAM_FOLLOWUP")
  local slamAtkSide = (-(e.impactHand or 1) >= 0) and 1 or -1

  for i = 1, 6 do
    local w = wings[i]
    local tFlare, tDist, tElev = baseFlare, baseDist, baseElev
    local angOff = sin(fc * 0.055 + i * 0.7) * (0.045 - (w.tier - 1) * 0.01)
    if curSt == "WINDUP_EPICENTER" then
      angOff = -0.22 * w.side
    elseif isGroundCast then
      if w.tier <= 2 then tFlare, tElev = 0.26, -5 else tElev = 4 end
    elseif isSlamWindup then
      tFlare = (w.side == slamAtkSide) and -0.18 or 0.14
    elseif curSt == "WINDUP_SWEEP" then
      local sweepAtkSide = ((e.sweepHand or 1) >= 0) and 1 or -1
      tFlare = (w.side == sweepAtkSide) and -0.22 or 0.26
    end

    w.flare = w.flare + (tFlare - w.flare) * wLerp
    w.dist = w.dist + (tDist - w.dist) * wLerp
    w.elev = w.elev + (tElev - w.elev) * wLerp
    w.spinMix = w.spinMix + (baseSpin - w.spinMix) * wLerp
    w.heat = w.heat + (baseHeat - w.heat) * wLerp
    w.shudder = w.shudder + (baseShudder - w.shudder) * wLerp
    w.ang = w.ang + ((w.baseAng + angOff) - w.ang) * wLerp
    if orbitSpeed > 0 then
      w.orbitAng = (w.orbitAng + orbitSpeed * dt60) % TAU
    end
    w.zDepth = (not isCataclysm and w.spinMix > 0.55) and sin(w.orbitAng) or 1.0
  end

  -- 2. Floating spine & finial vertical spring
  local sp = e.spine
  local tGap = isVulnNow and -1.8 or (curSt == "OVERHEAT_TRANSITION" and 6.8 or (isCataclysm and 7.2 or (isP3 and 6.0 or (isP2 and 3.4 or 0.0))))
  if not isVulnNow and curSt == "WINDUP_PILLARS" then tGap = tGap + 2.2
  elseif not isVulnNow and isWindupNow then tGap = tGap + 1.4 end
  local gapLerp = isVulnNow and min(1.0, 0.24 * dt60) or min(1.0, 0.12 * dt60)
  sp.gap = sp.gap + (tGap - sp.gap) * gapLerp
  sp.cavityHeat = sp.cavityHeat + (phaseHeat - sp.cavityHeat) * min(1.0, 0.14 * dt60)
  sp.tier1X = sp.tier1X + (((e.waistTwistX or 0) * 0.34 + sin(fc * 0.06 - 0.5) * 1.1) - sp.tier1X) * min(1.0, 0.16 * dt60)
  sp.tier2X = sp.tier2X + (((e.hipSway or 0) * 0.50 + sin(fc * 0.06 - 1.1) * 1.4) - sp.tier2X) * min(1.0, 0.15 * dt60)
  sp.spireX = sp.spireX + (((e.hipSway or 0) * 0.78) - sp.spireX) * min(1.0, 0.14 * dt60)

  local curBob = (e.floatBob or 0) + (e.bodyDropY or 0)
  local safeDt = max(0.05, dt60)
  local subTotal = min(4.0, max(0.01, dt60))
  local steps = max(1, ceil(subTotal))
  local h = subTotal / steps

  local bobVel = 0
  local hasPrev = (e.rigPrevX ~= nil)
  if hasPrev then
    bobVel = max(-8, min(8, (curBob - (e.rigPrevBob or curBob)) / safeDt))
  end
  for _ = 1, steps do
    local fAcc = -0.14 * sp.finialLagY - 0.24 * sp.finialVelY - bobVel * 0.08
    sp.finialVelY = max(-3.5, min(3.5, sp.finialVelY + fAcc * h))
    sp.finialLagY = max(-6.0, min(8.0, sp.finialLagY + sp.finialVelY * h))
  end
  if sp.finialLagY ~= sp.finialLagY or sp.finialVelY ~= sp.finialVelY then
    sp.finialLagY, sp.finialVelY = 0, 0
  end

  -- 3. Double-pendulum chains with deterministic sub-stepping
  local ex, ey = e.x or 0, e.y or 0
  local localVx, localAx, leanDelta = 0, 0, 0
  if hasPrev then
    local faceSign = (e.facing == -1) and -1 or 1
    local rawVx = max(-18, min(18, (ex - e.rigPrevX) / safeDt))
    localVx = rawVx * faceSign
    localAx = max(-6, min(6, (rawVx - (e.rigPrevVx or 0)) * faceSign))
    leanDelta = max(-0.25, min(0.25, (e.waistLean or 0) - (e.rigPrevLean or 0)))
    e.rigPrevVx = rawVx
  else
    e.rigPrevVx = 0
  end

  local impT = e.impactTimer or 0
  local isNewImpact = (impT > (e.rigLastImpactTimer or 0))
  local slackTarget = (isVulnNow and (e.bodyDropY or 0) > 16) and 1.0 or 0.0
  local slackLerp = min(1.0, 0.14 * dt60)

  for sIdx = 1, 2 do
    local isLeft = (sIdx == 1)
    local side = isLeft and -1 or 1
    local ch = isLeft and e.chains.left or e.chains.right
    if isNewImpact then
      if impSkill == "EPICENTER_SURGE" or impSkill == "SEISMIC_CLAP" or impSkill == "SIPHON_BURST" then
        ch.vel1 = ch.vel1 + side * 0.18
        ch.vel2 = ch.vel2 + side * 0.20
      elseif impSkill == "TECTONIC_SLAM" then
        local dir = ((e.impactHand or 1) >= 0) and 0.16 or -0.16
        ch.vel1 = ch.vel1 + dir
        ch.vel2 = ch.vel2 + dir * 1.15
      elseif impSkill == "PORCELAIN_SWEEP" then
        local sDir = (e.sweepDir or 1) * ((e.facing == -1) and -1 or 1)
        ch.vel1 = ch.vel1 + sDir * 0.12
        ch.vel2 = ch.vel2 + sDir * 0.15
      elseif impSkill == "CHARGE_STOP" then
        ch.vel1 = ch.vel1 + 0.26
        ch.vel2 = ch.vel2 + 0.28
      elseif impSkill == "BARRAGE_CAST" then
        ch.vel1 = ch.vel1 + side * 0.14
        ch.vel2 = ch.vel2 + side * 0.16
      end
    elseif curSt == "PILLAR_STAGGER" and (e.actionTimer or 0) >= (e.maxActionTimer or 45) - dt60 then
      ch.vel1 = ch.vel1 + side * 0.24
      ch.vel2 = ch.vel2 + side * 0.28
    elseif curSt == "SKID_TURN" and (e.actionTimer or 0) >= (e.maxActionTimer or 24) - dt60 then
      ch.vel1 = ch.vel1 + 0.26
      ch.vel2 = ch.vel2 + 0.28
    elseif curSt == "SWEEPING_CLAW" and (e.actionTimer or 0) >= (e.maxActionTimer or 14) - dt60 then
      local sDir = (e.sweepDir or 1) * ((e.facing == -1) and -1 or 1)
      ch.vel1 = ch.vel1 + sDir * 0.22
      ch.vel2 = ch.vel2 + sDir * 0.26
    end

    local drive = -localAx * 0.028 - localVx * 0.0085 - leanDelta * 0.35
    if curSt == "WINDUP_WHIRL" then
      drive = drive + side * 0.024
    elseif curSt == "WINDUP_CLAP" or isCataclysm then
      drive = drive + side * 0.018
    end

    for _ = 1, steps do
      local acc1 = -0.042 * sin(ch.ang1) - 0.14 * ch.vel1 + drive
      ch.vel1 = max(-0.42, min(0.42, ch.vel1 + acc1 * h))
      ch.ang1 = max(-1.35, min(1.35, ch.ang1 + ch.vel1 * h))
      local acc2 = -0.052 * sin(ch.ang2) + 0.068 * (ch.ang1 - ch.ang2) - 0.12 * ch.vel2 + drive * 1.15
      ch.vel2 = max(-0.45, min(0.45, ch.vel2 + acc2 * h))
      ch.ang2 = max(-1.45, min(1.45, ch.ang2 + ch.vel2 * h))
    end
    if ch.ang1 ~= ch.ang1 or ch.vel1 ~= ch.vel1 or ch.ang2 ~= ch.ang2 or ch.vel2 ~= ch.vel2 then
      ch.ang1, ch.vel1, ch.ang2, ch.vel2 = 0, 0, 0, 0
    end
    ch.slack = ch.slack + (slackTarget - ch.slack) * slackLerp
  end

  e.rigPrevX, e.rigPrevY = ex, ey
  e.rigPrevLean = e.waistLean or 0
  e.rigPrevBob = curBob
  e.rigLastImpactTimer = impT

  -- 4. Diamond eye & rim flash feedback
  local eye = e.eye
  eye.slitOpen = e.coreOpen or 0.72
  local rawLookX = e.eyeLookX or 0
  local rawLookY = e.eyeLookY or 0
  if curSt == "PILLAR_STAGGER" then
    rawLookX = rawLookX + sin(fc * 0.42) * 0.35
    rawLookY = rawLookY + cos(fc * 0.51) * 0.25
  end
  eye.lookX = max(-1, min(1, rawLookX))
  eye.lookY = max(-1, min(1, rawLookY))
  local tEyeFlare = (isImpact or curSt == "SWEEPING_CLAW" or curSt == "CHANNELING_CATACLYSM" or curSt == "OVERHEAT_TRANSITION") and 1.0
    or (isWindupNow and 0.65 or (isVulnNow and 0.0 or 0.15))
  local tCrackGlow = (not isVulnNow and isP3) and 1.0 or 0.0
  local eLerp = min(1.0, 0.18 * dt60)
  eye.flare = eye.flare + (tEyeFlare - eye.flare) * eLerp
  eye.crackGlow = eye.crackGlow + (tCrackGlow - eye.crackGlow) * eLerp

  if (e.hitFlash or 0) > 0 then
    e.rimFlash = 1.0
  else
    e.rimFlash = max(0, (e.rimFlash or 0) - 0.16 * dt60)
  end
end

local function seedHandTrail(g, e, isLeft)
  if not g or not g.trail then return end
  local head = ((g.trailHead or 0) % 5) + 1
  local slot = g.trail[head]
  local faceSign = (e.facing == -1) and -1 or 1
  local bob = (e.isVulnerable and 0 or (e.floatBob or 0)) + (e.bodyDropY or 0)
  slot.x = (g.x or (isLeft and -76 or 84)) + (g.worldOffX or 0) * faceSign
  slot.y = (g.y or (isLeft and 30 or 22)) + bob - (g.lift or 0) + (g.worldOffY or 0)
  local r = g.rot or 0
  if g.rotWorld ~= nil and (g.rotWorldMix or 0) > 0.5 then
    r = (faceSign == 1) and g.rotWorld or (PI - g.rotWorld)
  end
  slot.rot = r
  slot.scale = g.scale or 1.0
  slot.valid = true
  g.trailHead = head
  g.trailCount = min(5, (g.trailCount or 0) + 1)
  g.trailAcc = 0
end

local function updateHandTrail(g, e, isLeft, dt60)
  local t = g.trail
  if not t then return end
  local ti = g.trailIntensity or 0
  if ti <= 0.02 then
    g.trailCount = 0
    g.trailAcc = 0
    return
  end
  local step = (ti >= 0.60) and 1.0 or 1.5
  if ti > 0.04 or (g.trailCount or 0) > 0 then
    g.trailAcc = (g.trailAcc or 0) + dt60
    if g.trailAcc >= step then
      g.trailAcc = g.trailAcc - step
      if g.trailAcc > step then g.trailAcc = 0 end
      local head = ((g.trailHead or 0) % 5) + 1
      local slot = t[head]
      local faceSign = (e.facing == -1) and -1 or 1
      local bob = (e.isVulnerable and 0 or (e.floatBob or 0)) + (e.bodyDropY or 0)
      slot.x = (g.x or (isLeft and -76 or 84)) + (g.worldOffX or 0) * faceSign
      slot.y = (g.y or (isLeft and 30 or 22)) + bob - (g.lift or 0) + (g.worldOffY or 0)
      local r = g.rot or 0
      if g.rotWorld ~= nil and (g.rotWorldMix or 0) > 0.5 then
        r = (faceSign == 1) and g.rotWorld or (PI - g.rotWorld)
      end
      slot.rot = r
      slot.scale = g.scale or 1.0
      slot.valid = true
      g.trailHead = head
      g.trailCount = min(5, (g.trailCount or 0) + 1)
    end
  end
end

function M.init(e, world)
  e.bossId = 2
  e.name = M.CONFIG.name
  e.bannerTitle = M.CONFIG.title
  e.bannerSubtitle = M.CONFIG.subtitle
  e.speed = M.CONFIG.speed
  e.actionState = "SPAWN_INTRO"
  e.introDuration = M.CONFIG.introDuration
  e.introTimer = M.CONFIG.introDuration
  e.isTargetable = false
  e.isVulnerable = false
  e.isEnraged = false
  e.hasTransitionedP2 = false
  e.isPhase3 = false
  e.phase = 1
  e.cinematicCompletedPhase = 1
  e.transformationProgress = 0
  e.orbitalAngularVelocity = 0.026
  e.chargeCooldown = 120
  e.skillCooldown = 25
  e.repulsionCooldown = 0
  e.meleeContactTimer = 0
  e.titleTimer = 0
  e.titleMaxTimer = 180
  e.hasTriggeredTitle = false
  e.hasStartedIntro = false
  e.hasEmergedSfx = false
  e.hasRoared = false
  e.introBeatTear = false
  e.introBeatHandL = false
  e.introBeatEye = false
  e.introBeatHandR = false
  e.introBeatHoist1 = false
  e.introBeatCircuit = false
  e.introBeatTitle = false
  e.introBeatBreakout = false
  e.introBeatWings = false
  e.introBeatRoar = false
  e.introBeatCrater = false
  e.introParticleAcc = 0
  e.thermalVents = {}
  e.delayedActions = {}
  e.knockbackMult = 0.10
  e.floatBob = 0
  e.magmaPulse = 0
  e.heatIntensity = 0.3
  e.aimAngle = 0
  e.aimLocked = false
  e.slamArc = PI * 0.31
  e.slamRadius = 185
  e.maxActionTimer = 0
  e.pullTimer = 0
  e.pullMaxTimer = 0
  e.gauntlets = {
    left  = { x = -76, y = 30, lift = 0,  rot = 0.12,  grip = 0.16, heat = 0.25 },
    right = { x =  84, y = 22, lift = 10, rot = -0.18, grip = 0.44, heat = 0.42 },
  }
  e.floatingPlates = {
    { angleOffset = 0.78, dist = 108, baseDist = 108, size = 19, wobblePhase = 0 },
    { angleOffset = 2.35, dist = 108, baseDist = 108, size = 18, wobblePhase = 1.5 },
    { angleOffset = 3.92, dist = 108, baseDist = 108, size = 20, wobblePhase = 3.0 },
    { angleOffset = 5.49, dist = 108, baseDist = 108, size = 18, wobblePhase = 4.5 },
  }
  e.gauntletGrip = 0.18
  e.gauntletLift = 0
  e.plateAngle = 0
  e.plateSpinBoost = 0
  e.bodyLean = 0.11
  e.waistLean = 0.11
  e.waistTwistX = 3.2
  e.hipSway = -2.0
  e.shoulderShrug = 0
  e.headTilt = 0.055
  e.bodySquashX = 1.0
  e.bodySquashY = 1.0
  e.bodyDropY = 0
  e.bodyDropVel = 0
  e.prevVulnerable = false
  e.coreOpen = 0.72
  e.eyeLookX = 0.82
  e.eyeLookY = 0.10
  e.chestSplit = 0
  e.impactTimer = 0
  e.impactMaxTimer = 18
  e.impactSkill = nil
  e.impactAngle = 0
  e.impactHand = 1
  e.salvoRecoilL = 0
  e.salvoRecoilR = 0
  e.whirlHandAng = 0
  e.sweepHand = 1
  e.sweepDir = 1
  e.sweepStartAng = 0
  e.sweepEndAng = 0
  e.sweepCurAng = 0
  e.sweepPrevAng = 0
  e.sweepProgress = 0
  e.sweepHitDone = false
  e.sweepIsCombo = false
  e.sweepFurrowIdx = 0
  e.sweepSlashFade = 0
  e.sweepSlashStartAng = 0
  e.sweepSlashEndAng = 0
  e.sweepSlashDir = 1
  e.meltTrail = {}
  e.meltTrailAcc = 0
  e.siphonHeatAcc = 0
  e.comboNext = nil
  e.isReCharge = false
  e.isComboWhirl = false
  e.damageTakenMult = 1.0
  e.cataclysmCooldown = 90
  e.cataclysmAngle = 0
  e.cataclysmDir = 1
  e.cataclysmBeams = 2
  e.cataclysmLen = 460
  e.cataclysmMeteorTimer = 0
  e.cataclysmSfxTimer = 0
  e.pillars = {}
  e.pendingPillars = {}
  e.pillarCooldown = 180
  e.pillarRemains = {
    { active = false, x = 0, y = 0, radius = 28, isP2 = false, isP3 = false, isChargeCrash = false, life = 0, maxLife = 180, seed = 0, stamp = 0 },
    { active = false, x = 0, y = 0, radius = 28, isP2 = false, isP3 = false, isChargeCrash = false, life = 0, maxLife = 180, seed = 0, stamp = 0 },
    { active = false, x = 0, y = 0, radius = 28, isP2 = false, isP3 = false, isChargeCrash = false, life = 0, maxLife = 180, seed = 0, stamp = 0 },
    { active = false, x = 0, y = 0, radius = 28, isP2 = false, isP3 = false, isChargeCrash = false, life = 0, maxLife = 180, seed = 0, stamp = 0 },
  }
  e._pillarRemainStamp = 0
  e.pillarBurstX = 0
  e.pillarBurstY = 0
  e.pillarBurstTimer = 0
  e.pillarBurstMax = 18
  e.noOrbitalsTimer = 0
  e.siphonBlockedByPillar = nil
  e.damageMitigation = 0.45
  initSecondaryRig(e)
  spawnOrbitals(e, world, 3, 4800)
end

local function pIdx(e)
  return e.isPhase3 and 3 or (e.hasTransitionedP2 and 2 or 1)
end

function M.clearPillarRemains(e)
  local remains = e and e.pillarRemains
  if not remains then return end
  for i = 1, #remains do
    local rem = remains[i]
    if rem then
      rem.active = false
      rem.life = 0
      rem.stamp = 0
    end
  end
  e._pillarRemainStamp = 0
end

function M.spawnPillarRemain(e, x, y, radius, isP2, isP3, isChargeCrash, seed)
  if not e then return nil end
  if not e.pillarRemains then
    e.pillarRemains = {
      { active = false, x = 0, y = 0, radius = 28, isP2 = false, isP3 = false, isChargeCrash = false, life = 0, maxLife = 180, seed = 0, stamp = 0 },
      { active = false, x = 0, y = 0, radius = 28, isP2 = false, isP3 = false, isChargeCrash = false, life = 0, maxLife = 180, seed = 0, stamp = 0 },
      { active = false, x = 0, y = 0, radius = 28, isP2 = false, isP3 = false, isChargeCrash = false, life = 0, maxLife = 180, seed = 0, stamp = 0 },
      { active = false, x = 0, y = 0, radius = 28, isP2 = false, isP3 = false, isChargeCrash = false, life = 0, maxLife = 180, seed = 0, stamp = 0 },
    }
  end
  local remains = e.pillarRemains
  local slot = nil
  local oldest = remains[1]
  for i = 1, #remains do
    local rem = remains[i]
    if not rem.active then
      slot = rem
      break
    end
    if (rem.stamp or 0) < (oldest.stamp or 0) then
      oldest = rem
    end
  end
  if not slot then slot = oldest end
  e._pillarRemainStamp = (e._pillarRemainStamp or 0) + 1
  slot.active = true
  slot.x = x or 0
  slot.y = y or 0
  slot.radius = radius or 28
  slot.isP2 = not not isP2
  slot.isP3 = not not isP3
  slot.isChargeCrash = not not isChargeCrash
  slot.life = 180
  slot.maxLife = 180
  slot.seed = seed or 0
  slot.stamp = e._pillarRemainStamp
  return slot
end

function M.resolvePillarPlayerCollision(_world, player, e)
  local pillars = e and e.pillars
  if not pillars or #pillars == 0 or not player then return end
  local canPush = (not player.isPhasing) and ((player.dashDuration or 0) <= 0) and ((player.ignisDashDuration or 0) <= 0)
  if not canPush then return end
  local pr = player.radius or 14
  for i = 1, #pillars do
    local pil = pillars[i]
    if pil then
      local pRad = pil.radius or 28
      local pdx, pdy = (player.x or 0) - pil.x, (player.y or 0) - pil.y
      local minD = pRad + pr
      local d2 = pdx * pdx + pdy * pdy
      if d2 < minD * minD then
        local d = max(0.1, sqrt(d2))
        local nx = (d2 > 0.0001) and (pdx / d) or 1
        local ny = (d2 > 0.0001) and (pdy / d) or 0
        player.x = pil.x + nx * minD
        player.y = pil.y + ny * minD
      end
    end
  end
end

local function shatterPillar(world, e, pil, idx, combat, bossHazards, audioMod, cam, isChargeCrash)
  table.remove(e.pillars, idx)
  M.spawnPillarRemain(e, pil.x, pil.y, pil.radius, e.hasTransitionedP2 or e.isEnraged, e.isPhase3, isChargeCrash, pil.seed)
  combat.addHitParticles(world, pil.x, pil.y, "#475464", 16)
  combat.addHitParticles(world, pil.x, pil.y, "#f39c12", isChargeCrash and 20 or 10)
  groundCracks.addGroundCrater(pil.x, pil.y + 12, 0, isChargeCrash and 68 or 48, 2, e.isPhase3, 0)
  if isChargeCrash then
    e.pillarBurstX = pil.x
    e.pillarBurstY = pil.y
    e.pillarBurstTimer = 18
    e.pillarBurstMax = 18
    emitIntroLightFlash(pil.x, pil.y, 260, 1.0, 0.78, 0.34, 0.88, 22)
    if bossHazards and bossHazards.addShockwave then
      bossHazards.addShockwave(world, {
        x = pil.x, y = pil.y + 8,
        radius = 16, maxRadius = 175, speed = 9.0,
        damage = 0, knockback = 18, aspectY = 0.62, thickness = 3.0,
        color = "#ffd272", colorRgb = "255, 210, 114",
      })
    end
    if world and world.enemyBullets then
      for k = 0, 5 do
        local ang = k * (TAU / 6) + 0.25
        local spd = 3.6
        world.enemyBullets[#world.enemyBullets + 1] = {
          x = pil.x + cos(ang) * 24, y = pil.y + sin(ang) * 24,
          vx = cos(ang) * spd, vy = sin(ang) * spd, angle = ang,
          radius = 6.5, dmg = 28, damage = 28, life = 220, color = "#e67e22",
          kind = "OBSIDIAN_SHARD", bulletType = "OBSIDIAN_SHARD",
          spinSpeed = (k % 2 == 0) and 0.16 or -0.16,
          isBoss = true, isBossProjectile = true, bossId = 2, owner = e,
          fromPillarShard = true,
        }
      end
    end
    clearCombatLocks(e)
    e.actionState = "PILLAR_STAGGER"
    e.actionTimer = 45
    e.maxActionTimer = 45
    e.damageTakenMult = 1.25
    e.bodySquashX = 1.18
    e.bodySquashY = 0.82
    e.bodyDropY = 12
    combat.addDamageText(world, e.x, e.y - (e.radius or 48) - 24, i18n.t("match.boss2.pillarBroken"), "#ffd272", true)
    if cam and cam.triggerShake then cam.triggerShake(16) end
    if audioMod and audioMod.play then
      audioMod.play("shatter"); audioMod.play("hammer_slam"); audioMod.play("retaliation_clang")
    end
  else
    if audioMod and audioMod.play then audioMod.play("altar_stone_thud") end
  end
end

local function updatePillars(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if (e.pillarCooldown or 0) > 0 then
    e.pillarCooldown = max(0, e.pillarCooldown - dt60)
  end
  local remains = e.pillarRemains
  if remains then
    for i = 1, #remains do
      local rem = remains[i]
      if rem and rem.active then
        rem.life = (rem.life or 0) - dt60
        if rem.life <= 0 then
          rem.active = false
          rem.life = 0
        end
      end
    end
  end
  local pillars = e.pillars
  if not pillars or #pillars == 0 then return false end

  if not (world and world.frameCount ~= nil and world._pillarPushFrame == world.frameCount) then
    M.resolvePillarPlayerCollision(world, player, e)
  end

  for i = #pillars, 1, -1 do
    local pil = pillars[i]
    pil.life = (pil.life or 0) - dt60
    if (pil.eruptTimer or 0) > 0 then
      pil.eruptTimer = max(0, pil.eruptTimer - dt60)
      local eMax = max(1, pil.eruptMaxTimer or 16)
      pil.riseProg = min(1, max(0, 1 - pil.eruptTimer / eMax))
    else
      pil.riseProg = min(1, (pil.riseProg or 0) + 0.14 * dt60)
    end
    if (pil.hitFlash or 0) > 0 then pil.hitFlash = max(0, pil.hitFlash - dt60) end
    if (pil.resonateTimer or 0) > 0 then pil.resonateTimer = max(0, pil.resonateTimer - dt60) end

    local pRad = pil.radius or 28

    -- Intercept Boss 2 enemyBullets (non-shard)
    if world and world.enemyBullets then
      local bullets = world.enemyBullets
      for bi = #bullets, 1, -1 do
        local b = bullets[bi]
        if b and b.bossId == 2 and not b.fromPillarShard then
          local bdx, bdy = b.x - pil.x, b.y - pil.y
          local rSum = pRad + (b.radius or 8)
          if bdx * bdx + bdy * bdy <= rSum * rSum then
            table.remove(bullets, bi)
            pil.hitFlash = 6
            pil.hp = (pil.hp or 1800) - 260
            combat.addHitParticles(world, b.x, b.y, "#f39c12", 8)
            if audioMod and audioMod.play then audioMod.play("retaliation_clang") end
          end
        end
      end
    end

    -- Intercept MONOLITH_ORB homing bossProjectiles
    if world and world.bossProjectiles then
      local bps = world.bossProjectiles
      for bi = #bps, 1, -1 do
        local bp = bps[bi]
        if bp and bp.type == "MONOLITH_ORB" then
          local bdx, bdy = bp.x - pil.x, bp.y - pil.y
          local rSum = pRad + (bp.radius or 14)
          if bdx * bdx + bdy * bdy <= rSum * rSum then
            table.remove(bps, bi)
            pil.hitFlash = 6
            pil.hp = (pil.hp or 1800) - 260
            combat.addHitParticles(world, bp.x, bp.y, "#ffd272", 12)
            if audioMod and audioMod.play then audioMod.play("retaliation_clang") end
          end
        end
      end
    end

    -- Boss 2 CHARGING collision counterplay -> shatter into 6 radial shards + PILLAR_STAGGER!
    if e.actionState == "CHARGING" then
      local cdx, cdy = e.x - pil.x, e.y - pil.y
      local hitR = (e.radius or 48) + pRad
      if cdx * cdx + cdy * cdy <= hitR * hitR then
        shatterPillar(world, e, pil, i, combat, bossHazards, audioMod, cam, true)
        return true
      end
    end

    if pil.life <= 0 or (pil.hp or 1) <= 0 then
      shatterPillar(world, e, pil, i, combat, bossHazards, audioMod, cam, false)
    end
  end
  return false
end

local function updateOrbitalsAndVents(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  local activeRemaining = 0
  local orbitals = e.orbitals or {}
  local isVuln = not not e.isVulnerable
  local bob = isVuln and 24 or (e.floatBob or 0)
  local angVel = e.orbitalAngularVelocity or 0.026
  local st = e.actionState
  local orbActiveCombat = (st ~= "SPAWN_INTRO" and st ~= "RECOVERY" and st ~= "OVERHEAT_TRANSITION"
    and st ~= "CHANNELING_CATACLYSM" and st ~= "PILLAR_STAGGER")
  local nLive = 0

  for i = #orbitals, 1, -1 do
    local o = orbitals[i]
    if (o.hitFlash or 0) > 0 then
      o.hitFlash = max(0, o.hitFlash - dt60)
    end
    if o.active and not o.dead and o.hp > 0 then
      activeRemaining = activeRemaining + 1
      local nextAng = (o.angle or o.orbitAngle or 0) + angVel * dt60
      o.angle = nextAng
      o.orbitAngle = nextAng
      o.dist = o.dist or ORBITAL_DIST
      o.x = e.x + cos(nextAng) * o.dist
      o.y = e.y + sin(nextAng) * o.dist + bob
      nLive = nLive + 1
      LIVE_ORBS[nLive] = o

      -- Periodic MAGMA_ORB shots from live Litocistos
      if orbActiveCombat and world and world.enemyBullets then
        o.fireTimer = (o.fireTimer or 150) - dt60
        o.chargeGlow = (o.fireTimer <= 24) and max(0, min(1, 1 - o.fireTimer / 24)) or 0
        if o.fireTimer <= 0 then
          o.fireTimer = (e.isPhase3 and 150 or (e.hasTransitionedP2 and 180 or 210)) + (i * 22)
          o.chargeGlow = 0
          local spd = 3.4
          local oDmg = ({ 24, 28, 32 })[pIdx(e)]
          local aim = atan2(player.y - o.y, player.x - o.x)
          world.enemyBullets[#world.enemyBullets + 1] = {
            x = o.x, y = o.y, vx = cos(aim) * spd, vy = sin(aim) * spd, angle = aim,
            radius = 6.0, dmg = oDmg, damage = oDmg, life = 240, color = "#f39c12",
            kind = "MAGMA_ORB", bulletType = "MAGMA_ORB",
            isBoss = true, isBossProjectile = true, bossId = 2, owner = e,
          }
          if audioMod and audioMod.play then audioMod.play("fire_cast") end
        end
      else
        o.chargeGlow = 0
      end
    elseif o.active and (o.dead or o.hp <= 0) then
      o.active = false
      -- Backlash 3% maxHp (3240) to Monolith + Thermal Vent spawn!
      local backlash = floor(e.maxHp * 0.03 + 0.5)
      e.hp = max(1, e.hp - backlash)
      e.hitFlash = 6
      combat.addDamageText(world, e.x, e.y - e.radius - 12, tostring(backlash), "#f1c40f", true)
      combat.addHitParticles(world, o.x, o.y, "#f1c40f", 16)
      if cam and cam.triggerShake then cam.triggerShake(12) end
      if audioMod and audioMod.play then audioMod.play("shatter") end
      e.thermalVents[#e.thermalVents + 1] = {
        x = o.x, y = o.y, radius = 32, life = 660, maxLife = 660,
        active = true, pulsePhase = random() * TAU,
      }
    end
  end
  for k = nLive + 1, #LIVE_ORBS do LIVE_ORBS[k] = nil end

  -- Real Litocisto damage mitigation (15% each, capped at 60%)
  e.damageMitigation = min(0.60, activeRemaining * 0.15)

  -- P2+ Thermal Tether between adjacent active Litocistos
  if orbActiveCombat and (e.hasTransitionedP2 or e.isPhase3) and nLive >= 2 and bossHazards then
    local pairsCount = (nLive >= 3) and nLive or 1
    local tHalfW = 12 + (player.radius or 14) * 0.5
    local tDmg = e.isPhase3 and 20 or 16
    for idx = 1, pairsCount do
      local a = LIVE_ORBS[idx]
      local b = LIVE_ORBS[(idx % nLive) + 1]
      local sx, sy = b.x - a.x, b.y - a.y
      local len2 = sx * sx + sy * sy
      if len2 > 1 then
        local t = max(0, min(1, ((player.x - a.x) * sx + (player.y - a.y) * sy) / len2))
        local cx, cy = a.x + sx * t, a.y + sy * t
        local dx, dy = player.x - cx, player.y - cy
        if dx * dx + dy * dy <= tHalfW * tHalfW then
          bossHazards.applyHazardDamage(world, player, tDmg, {
            source = "LITOCISTO_TETHER", attacker = e, bossIFrames = 24, audioMod = audioMod, cam = cam
          }, combat)
          if audioMod and audioMod.play then audioMod.play("fire_hit") end
          break
        end
      end
    end
  end

  if activeRemaining == 0 and #orbitals > 0 and e.actionState ~= "RECOVERY" and e.actionState ~= "OVERHEAT_TRANSITION" then
    e.orbitals = {}
    e.noOrbitalsTimer = 0
    if e.actionState == "SPAWN_INTRO" then
      e.pendingCollapse = true
    else
      clearCombatLocks(e)
      e.actionState = "RECOVERY"
      e.recoveryTimer = 115
      e.isVulnerable = true
      e.damageTakenMult = 1.35
      e.damageMitigation = 0
      if cam and cam.triggerShake then cam.triggerShake(16) end
      if audioMod and audioMod.play then audioMod.play("shatter"); audioMod.play("altar_stone_thud") end
      combat.addDamageText(world, e.x, e.y - e.radius - 28, i18n.t("match.boss2.seismicCollapse"), "#f1c40f", true)
    end
  elseif activeRemaining > 0 then
    e.noOrbitalsTimer = 0
  elseif (e.hasTransitionedP2 or e.isPhase3) and st ~= "SPAWN_INTRO" and st ~= "RECOVERY" and st ~= "OVERHEAT_TRANSITION" then
    -- Partial regeneration of 2 Litocistos after 18s (1080f) without orbitals in P2+
    e.noOrbitalsTimer = (e.noOrbitalsTimer or 0) + dt60
    if e.noOrbitalsTimer >= 1080 then
      e.noOrbitalsTimer = 0
      spawnOrbitals(e, world, 2, 4600)
      activeRemaining = 2
      combat.addDamageText(world, e.x, e.y - (e.radius or 48) - 24, i18n.t("match.boss2.orbitalsRegen"), "#ffd272", true)
      combat.addHitParticles(world, e.x, e.y, "#f39c12", 20)
      if cam and cam.triggerShake then cam.triggerShake(10) end
      if audioMod and audioMod.play then audioMod.play("forcefield"); audioMod.play("altar_stone_thud") end
    end
  end

  -- Balanced Thermal Vents pickup (+12 HP, -35% remaining ULT cd, 3s +22% move speed)
  local vents = e.thermalVents
  for i = #vents, 1, -1 do
    local v = vents[i]
    v.life = v.life - dt60
    if v.life <= 0 or v.active == false then
      table.remove(vents, i)
    else
      local dx = player.x - v.x
      local dy = player.y - v.y
      local d2 = dx * dx + dy * dy
      v._nearPlayer = (d2 < 12100)
      if d2 < ((v.radius or 32) + (player.radius or 14))^2 then
        v.active = false
        player.skillCd = floor((player.skillCd or 0) * 0.65)
        player.hp = min(player.maxHp, player.hp + 12)
        player.thermalSpeedBuffTimer = max(player.thermalSpeedBuffTimer or 0, 180)
        player.iFrames = max(player.iFrames or 0, 18)
        emitIntroLightFlash(v.x, v.y, 175, 0.36, 0.96, 0.78, 0.72, 18)
        combat.addDamageText(world, player.x, player.y - 24, i18n.t("match.boss2.thermalVentBuff"), "#2ecc71", true)
        combat.addHitParticles(world, v.x, v.y, "#4be8b8", 12)
        combat.addHitParticles(world, v.x, v.y, "#fff6cc", 10)
        if audioMod and audioMod.play then audioMod.play("heal") end
        table.remove(vents, i)
      end
    end
  end
  return activeRemaining
end

local function spawnSweepFurrowStep(world, e, step, bossHazards, combat)
  local p = pIdx(e)
  local dir = (e.sweepDir == -1) and -1 or 1
  local startA = e.sweepStartAng or 0
  local endA = e.sweepEndAng or startA
  local spanA = endA - startA
  local prevFrac = SWEEP_FURROW_PREV_FRACS[step] or 0
  local curFrac = SWEEP_FURROW_FRACS[step] or 1
  local prevAng = startA + spanA * prevFrac
  local curAng = startA + spanA * curFrac
  local fDmg = ({ 32, 38, 44 })[p]
  local pDmg = ({ 10, 12, 14 })[p]
  local ex, ey = e.x or 0, e.y or 0

  for tIdx = 1, 3 do
    local rad = SWEEP_FURROW_RADII[tIdx]
    local nx, ny = ex + cos(curAng) * rad, ey + sin(curAng) * rad
    local ox, oy = ex + cos(prevAng) * rad, ey + sin(prevAng) * rad
    bossHazards.addTelegraph(world, {
      type = "FISSURE_NODE", x = nx, y = ny, originX = ox, originY = oy,
      radius = 24, timer = 20 + step * 5 + tIdx * 2, maxTimer = 20 + step * 5 + tIdx * 2,
      damage = fDmg, nodeIndex = (step - 1) * 3 + tIdx, color = "#e67e22",
      spawnLavaPuddle = (step == 2), puddleRadius = 22, puddleLife = 150, puddleDmg = pDmg,
    })
  end

  if step == 2 or step == 3 then
    local midRad = SWEEP_FURROW_RADII[2]
    local cx, cy = ex + cos(curAng) * midRad, ey + sin(curAng) * midRad
    groundCracks.addGroundCrater(cx, cy + 8, curAng + dir * PI * 0.5, 56, 2, e.isPhase3, 0)
    combat.addHitParticles(world, cx, cy, "#ff6b35", 8)
  end
end

local function executeSkill(world, player, e, combat, bossHazards, audioMod, cam)
  local p = pIdx(e)
  local sk = e.currentSkill
  local aim = e.aimAngle or atan2(player.y - e.y, player.x - e.x)
  local dx, dy = player.x - e.x, player.y - e.y
  local dist = sqrt(dx * dx + dy * dy)
  local recov = ({ 24, 20, 16 })[p]

  if sk == "TECTONIC_SLAM" then
    -- Smooth lunge impulse (~20px glide via integrateEnemyKnockback, no instant teleport snap)
    e.pushVx = (e.pushVx or 0) + cos(aim) * 3.65
    e.pushVy = (e.pushVy or 0) + sin(aim) * 3.65
    e.impactSkill = "TECTONIC_SLAM"
    e.impactTimer = 22
    e.impactMaxTimer = 22
    e.impactAngle = aim
    e.impactHand = -(e.impactHand or 1)
    if e.gauntlets then
      local atkIsLeft = (e.impactHand < 0)
      seedHandTrail(atkIsLeft and e.gauntlets.left or e.gauntlets.right, e, atkIsLeft)
    end
    e.bodySquashX = 1.15
    e.bodySquashY = 0.85
    e.bodyLean = 0.24
    e.waistLean = 0.24
    e.waistTwistX = (e.impactHand >= 0) and 8 or -8
    e.shoulderShrug = 6
    local cx, cy = e.x + cos(aim) * 86, e.y + sin(aim) * 86 + 12
    groundCracks.addGroundCrater(cx, cy, aim, 78, 3, e.isPhase3, 0)
    dx, dy = player.x - e.x, player.y - e.y
    dist = sqrt(dx * dx + dy * dy)
    local dmg = ({ 58, 68, 78 })[p]
    if dist <= 185 then
      local diff = atan2(dy, dx) - aim
      while diff > PI do diff = diff - TAU end
      while diff < -PI do diff = diff + TAU end
      if abs(diff) <= 0.31 * PI then
        bossHazards.applyHazardDamage(world, player, dmg, { source = "TECTONIC_SLAM", attacker = e, bossIFrames = 24, audioMod = audioMod, cam = cam }, combat)
        local d = max(1, dist)
        player.x = player.x + (dx / d) * 28
        player.y = player.y + (dy / d) * 28
      end
    end
    combat.addHitParticles(world, cx, cy, "#e67e22", 18)
    if audioMod and audioMod.play then audioMod.play("hammer_slam") end
    if cam and cam.triggerShake then cam.triggerShake(12) end
    -- P2+ combo chain: auto-follow with off-hand punch & lava fissure trail!
    if (e.hasTransitionedP2 or e.isPhase3) and dist <= 340 then
      local followAng = atan2(player.y - e.y, player.x - e.x)
      local followWarn = e.isPhase3 and 20 or 24
      e.currentSkill = "SLAM_FOLLOWUP"
      e.lastUsedSkill = "SLAM_FOLLOWUP"
      e.comboNext = nil
      e.aimAngle = followAng
      e.aimLocked = false
      e.facing = (cos(followAng) >= 0) and 1 or -1
      e.actionState = "WINDUP_SLAM_FOLLOWUP"
      e.actionTimer = followWarn
      e.maxActionTimer = followWarn
      return
    end
    recov = ({ 24, 20, 16 })[p]

  elseif sk == "SLAM_FOLLOWUP" then
    e.pushVx = (e.pushVx or 0) + cos(aim) * 4.0
    e.pushVy = (e.pushVy or 0) + sin(aim) * 4.0
    e.impactSkill = "TECTONIC_SLAM"
    e.impactTimer = 22
    e.impactMaxTimer = 22
    e.impactAngle = aim
    e.impactHand = -(e.impactHand or 1)
    if e.gauntlets then
      local atkIsLeft = (e.impactHand < 0)
      seedHandTrail(atkIsLeft and e.gauntlets.left or e.gauntlets.right, e, atkIsLeft)
    end
    e.bodySquashX = 1.16
    e.bodySquashY = 0.84
    e.bodyLean = 0.24
    e.waistLean = 0.24
    e.waistTwistX = (e.impactHand >= 0) and 9 or -9
    e.shoulderShrug = 7
    local cx, cy = e.x + cos(aim) * 90, e.y + sin(aim) * 90 + 12
    groundCracks.addGroundCrater(cx, cy, aim, 80, 3, e.isPhase3, 0)
    dx, dy = player.x - e.x, player.y - e.y
    dist = sqrt(dx * dx + dy * dy)
    local dmg = ({ 50, 56, 64 })[p]
    if dist <= 185 then
      local diff = atan2(dy, dx) - aim
      while diff > PI do diff = diff - TAU end
      while diff < -PI do diff = diff + TAU end
      if abs(diff) <= 0.28 * PI then
        bossHazards.applyHazardDamage(world, player, dmg, { source = "SLAM_FOLLOWUP", attacker = e, bossIFrames = 22, audioMod = audioMod, cam = cam }, combat)
        local d = max(1, dist)
        player.x = player.x + (dx / d) * 24
        player.y = player.y + (dy / d) * 24
      end
    end
    -- Short 3s lava fissure trail extending along follow-up strike
    local fDmg = ({ 42, 46, 52 })[p]
    local ox, oy = e.x, e.y
    for n = 1, 3 do
      local nd = 90 + (n - 1) * 60
      local nx, ny = e.x + cos(aim) * nd, e.y + sin(aim) * nd
      bossHazards.addTelegraph(world, {
        type = "FISSURE_NODE", x = nx, y = ny, originX = ox, originY = oy,
        radius = 28, timer = 16 + n * 5, maxTimer = 16 + n * 5,
        damage = fDmg, nodeIndex = n, color = "#e67e22",
        spawnLavaPuddle = true, puddleRadius = 24, puddleLife = 180, puddleDmg = 11,
      })
      ox, oy = nx, ny
    end
    combat.addHitParticles(world, cx, cy, "#ff6b35", 20)
    if audioMod and audioMod.play then audioMod.play("tombstone_slam"); audioMod.play("fire_cast") end
    if cam and cam.triggerShake then cam.triggerShake(13) end
    recov = ({ 26, 22, 18 })[p]

  elseif sk == "EPICENTER_SURGE" then
    e.impactSkill = "EPICENTER_SURGE"
    e.impactTimer = 18
    e.impactMaxTimer = 18
    if e.gauntlets then
      seedHandTrail(e.gauntlets.left, e, true)
      seedHandTrail(e.gauntlets.right, e, false)
    end
    e.bodySquashX = 1.18
    e.bodySquashY = 0.82
    e.bodyDropY = 14
    e.waistLean = 0.18
    e.bodyLean = 0.18
    e.shoulderShrug = 8
    groundCracks.addGroundCrater(e.x, e.y + 38, aim, 92, 4, true, 0)
    local dmg = ({ 68, 78, 88 })[p]
    if dist < 115 then
      bossHazards.applyHazardDamage(world, player, dmg, { source = "EPICENTER_S1", attacker = e, bossIFrames = 20, audioMod = audioMod, cam = cam }, combat)
    end
    combat.addHitParticles(world, e.x, e.y, "#e74c3c", 20)
    if audioMod and audioMod.play then audioMod.play("tombstone_slam") end
    e.actionState = "PROPAGATING_SURGE"
    e.actionTimer = ({ 46, 39, 32 })[p]
    e.surgeMaxTimer = e.actionTimer
    e.maxActionTimer = e.actionTimer
    if (e.hasTransitionedP2 or e.isPhase3) and e.pillars and #e.pillars > 0 then
      for i = 1, #e.pillars do
        e.pillars[i].resonateTimer = e.actionTimer
      end
      if audioMod and audioMod.play then audioMod.play("retaliation_clang") end
    end
    return

  elseif sk == "PLATE_WHIRL" then
    e.impactSkill = "PLATE_WHIRL"
    e.impactTimer = 18
    e.impactMaxTimer = 18
    if e.gauntlets then
      seedHandTrail(e.gauntlets.left, e, true)
      seedHandTrail(e.gauntlets.right, e, false)
    end
    e.plateSpinBoost = 0.22
    e.bodySquashX = 1.10
    e.bodySquashY = 0.90
    e.isComboWhirl = false
    local dmg = ({ 48, 56, 64 })[p]
    if dist <= 115 then
      bossHazards.applyHazardDamage(world, player, dmg, { source = "PLATE_WHIRL", attacker = e, bossIFrames = 22, audioMod = audioMod, cam = cam }, combat)
      local d = max(1, dist)
      player.x = player.x + (dx / d) * 48
      player.y = player.y + (dy / d) * 48
    end
    if audioMod and audioMod.play then audioMod.play("retaliation_clang"); audioMod.play("shatter") end
    recov = 20

  elseif sk == "SEISMIC_CLAP" then
    e.impactSkill = "SEISMIC_CLAP"
    e.impactTimer = 22
    e.impactMaxTimer = 22
    if e.gauntlets then
      seedHandTrail(e.gauntlets.left, e, true)
      seedHandTrail(e.gauntlets.right, e, false)
    end
    e.bodySquashX = 1.18
    e.bodySquashY = 0.84
    e.waistLean = 0.22
    e.bodyLean = 0.22
    e.shoulderShrug = 7
    local ca, sa = cos(aim), sin(aim)
    local clapX, clapY = e.x + ca * 64, e.y + sa * 64
    groundCracks.addGroundCrater(e.x, e.y + 34, aim, 78, 3, e.isPhase3, 0)
    bossHazards.addShockwave(world, { x = clapX, y = clapY, radius = 18, maxRadius = 150, speed = 7.5, damage = 0, color = "#f39c12", colorRgb = "243, 156, 18" })
    -- Twin parallel fissure lanes framing a central safe corridor
    local px, py = -sa, ca
    local fDmg = ({ 46, 52, 58 })[p]
    for side = -1, 1, 2 do
      local offX, offY = px * side * 78, py * side * 78
      local ox, oy = e.x + offX, e.y + offY
      for n = 1, 6 do
        local nd = 75 + (n - 1) * 68
        local nx, ny = e.x + offX + ca * nd, e.y + offY + sa * nd
        bossHazards.addTelegraph(world, {
          type = "FISSURE_NODE", x = nx, y = ny, originX = ox, originY = oy,
          radius = 28, timer = 20 + n * 4, maxTimer = 20 + n * 4,
          damage = fDmg, nodeIndex = n, color = "#e67e22",
          spawnLavaPuddle = (n >= 5), puddleRadius = 24, puddleLife = 150, puddleDmg = 11,
        })
        ox, oy = nx, ny
      end
    end
    -- Slow dodgeable homing MONOLITH_ORB wave down flanks/center
    local orbSpd = (p == 3) and 2.75 or 2.55
    local orbDmg = ({ 42, 46, 52 })[p]
    local orbAngles = (p == 3) and { aim - 0.60, aim, aim + 0.60 } or { aim - 0.55, aim + 0.55 }
    for _, oa in ipairs(orbAngles) do
      bossHazards.addBossProjectile(world, {
        type = "MONOLITH_ORB",
        x = e.x + cos(oa) * 56, y = e.y + sin(oa) * 56,
        vx = cos(oa) * orbSpd, vy = sin(oa) * orbSpd,
        speed = orbSpd, turnRate = 0.030,
        radius = 15, damage = orbDmg, life = 210, maxLife = 210,
        color = "#f39c12", owner = e,
      })
    end
    combat.addHitParticles(world, clapX, clapY, "#ffd272", 22)
    if audioMod and audioMod.play then
      audioMod.play("hammer_slam"); audioMod.play("retaliation_clang"); audioMod.play("fire_cast")
    end
    if cam and cam.triggerShake then cam.triggerShake(14) end
    recov = ({ 26, 24, 20 })[p]

  elseif sk == "VOLCANIC_FISSURE" then
    e.impactSkill = "FISSURE_SLAM"
    e.impactTimer = 20
    e.impactMaxTimer = 20
    e.impactAngle = aim
    if e.gauntlets then
      seedHandTrail(e.gauntlets.left, e, true)
      seedHandTrail(e.gauntlets.right, e, false)
    end
    e.bodySquashX = 1.12
    e.bodySquashY = 0.88
    e.waistLean = 0.18
    e.bodyLean = 0.18
    e.shoulderShrug = 8
    groundCracks.addGroundCrater(e.x, e.y + 36, aim, 68, 2, e.isPhase3, 0)
    local lines = ({ 3, 4, 5 })[p]
    local arc = (p == 3) and (0.55 * PI) or (0.40 * PI)
    local baseWarn = ({ 48, 42, 36 })[p]
    local fDmg = ({ 46, 52, 58 })[p]
    for l = 1, lines do
      local off = (l - (lines + 1) * 0.5) * (arc / max(1, lines - 1))
      local la = aim + off
      local ox, oy = e.x, e.y
      for n = 1, 13 do
        local nd = 35 + (n - 1) * 75
        local nx, ny = e.x + cos(la) * nd, e.y + sin(la) * nd
        bossHazards.addTelegraph(world, {
          type = "FISSURE_NODE", x = nx, y = ny, originX = ox, originY = oy,
          radius = 30, timer = baseWarn + n * 3, maxTimer = baseWarn + n * 3,
          damage = fDmg, nodeIndex = n, color = "#e67e22"
        })
        ox, oy = nx, ny
      end
    end
    if audioMod and audioMod.play then audioMod.play("tombstone_slam"); audioMod.play("fire_cast") end
    recov = ({ 26, 22, 18 })[p]

  elseif sk == "BASALT_BARRAGE" then
    e.impactSkill = "BARRAGE_CAST"
    e.impactTimer = 15
    e.impactMaxTimer = 15
    e.bodySquashX = 0.92
    e.bodySquashY = 1.10
    local cnt = ({ 4, 5, 6 })[p]
    local baseWarn = ({ 48, 44, 40 })[p]
    for m = 0, cnt - 1 do
      local tx, ty
      if m == 0 then tx, ty = player.x, player.y
      else
        local a = m * (TAU / cnt) + random() * 0.4
        local d = 50 + random() * 260
        tx, ty = player.x + cos(a) * d, player.y + sin(a) * d
      end
      bossHazards.addTelegraph(world, {
        type = "FALLING_ROCK", x = tx, y = ty, radius = 44,
        timer = baseWarn + m * 4, maxTimer = baseWarn + m * 4, damage = 56, color = "#e67e22",
        spawnLavaPuddle = true, puddleRadius = 34, puddleLife = 195, puddleDmg = 12,
      })
    end
    if audioMod and audioMod.play then audioMod.play("fire_cast") end
    recov = 22

  elseif sk == "MOLTEN_SALVO" then
    local shots = ({ 6, 7, 8 })[p]
    e.impactSkill = "SALVO_FIRE"
    e.impactTimer = shots * 4 + 14
    e.impactMaxTimer = shots * 4 + 14
    e.impactAngle = aim
    local dmg = ({ 34, 40, 46 })[p]
    local spd = ({ 5.2, 5.8, 6.4 })[p]
    if audioMod and audioMod.play then audioMod.play("fire_cast") end
    for s = 0, shots - 1 do
      local isLeft = (s % 2 == 0)
      local side = isLeft and -1 or 1
      e.delayedActions[#e.delayedActions + 1] = {
        timer = s * 4,
        fn = function()
          if isLeft then e.salvoRecoilL = 22 else e.salvoRecoilR = 22 end
          if e.gauntlets then
            local fg = isLeft and e.gauntlets.left or e.gauntlets.right
            if fg then
              fg.heat = 1.0
              seedHandTrail(fg, e, isLeft)
            end
          end
          e.waistTwistX = -side * 5
          local bob = (e.isVulnerable and 0 or (e.floatBob or 0)) + (e.bodyDropY or 0)
          local hx, hy = abyssalMonolithHands.getHandWorldPos(e, isLeft, bob)
          local tx = player.x + (player.vx or 0) * 10
          local ty = player.y + (player.vy or 0) * 10
          local a = atan2(ty - hy, tx - hx) + (random() - 0.5) * 0.16
          local sx, sy = hx + cos(a) * 20, hy + sin(a) * 20
          combat.addHitParticles(world, sx, sy, "#ffd272", 4)
          world.enemyBullets[#world.enemyBullets + 1] = {
            x = sx, y = sy, vx = cos(a) * spd, vy = sin(a) * spd, angle = a,
            radius = 7.5, dmg = dmg, damage = dmg, life = 280, color = "#e74c3c",
            bulletType = "BASALT_LANCE", kind = "BASALT_LANCE",
            isBoss = true, isBossProjectile = true, bossId = 2, owner = e, sourceName = "Salva de Basalto",
          }
          if audioMod and audioMod.play then audioMod.play("shoot") end
        end
      }
    end
    -- Consolidated predictive FALLING_ROCK bombs leaving 3.5s lava puddles
    local rockCnt = (p == 3) and 3 or 2
    local rDmg = ({ 52, 60, 68 })[p]
    local pDmg = ({ 11, 13, 15 })[p]
    local perpX, perpY = -sin(aim), cos(aim)
    for m = 0, rockCnt - 1 do
      local spread = (m - (rockCnt - 1) * 0.5) * 90
      local tx = player.x + (player.vx or 0) * (18 + m * 15) + perpX * spread
      local ty = player.y + (player.vy or 0) * (18 + m * 15) + perpY * spread
      local rWarn = 46 + m * 10
      bossHazards.addTelegraph(world, {
        type = "FALLING_ROCK", x = tx, y = ty, radius = 44,
        timer = rWarn, maxTimer = rWarn, damage = rDmg, color = "#e67e22",
        spawnLavaPuddle = true, puddleRadius = 36, puddleLife = 210, puddleDmg = pDmg,
      })
    end
    recov = ({ 26, 22, 18 })[p]

  elseif sk == "TECTONIC_CROSS_SURGE" then
    e.impactSkill = "CROSS_SLASH"
    e.impactTimer = 20
    e.impactMaxTimer = 20
    e.impactAngle = aim
    if e.gauntlets then
      seedHandTrail(e.gauntlets.left, e, true)
      seedHandTrail(e.gauntlets.right, e, false)
    end
    e.bodySquashX = 1.12
    e.bodySquashY = 0.88
    e.waistLean = 0.18
    e.bodyLean = 0.18
    e.shoulderShrug = 8
    groundCracks.addGroundCrater(e.x, e.y + 36, aim, 68, 2, e.isPhase3, 0)
    local dmg = ({ 46, 52, 58 })[p]
    local baseWarn = ({ 48, 42, 36 })[p]
    local cx, cy = e.crossTargetX or player.x, e.crossTargetY or player.y
    local armAngles = { aim + PI * 0.25, aim - PI * 0.25 }
    local centerDone = false
    for _, aa in ipairs(armAngles) do
      for step = -5, 5 do
        if step ~= 0 or not centerDone then
          if step == 0 then centerDone = true end
          local nx, ny = cx + cos(aa) * (step * 52), cy + sin(aa) * (step * 52)
          bossHazards.addTelegraph(world, {
            type = "FISSURE_NODE", x = nx, y = ny, originX = cx, originY = cy,
            radius = 32, timer = baseWarn + abs(step) * 2, maxTimer = baseWarn + abs(step) * 2,
            damage = dmg, nodeIndex = abs(step) + 1, color = "#e67e22"
          })
        end
      end
    end
    if audioMod and audioMod.play then
      audioMod.play("parry_slice"); audioMod.play("altar_stone_thud"); audioMod.play("fire_cast")
    end
    recov = ({ 26, 22, 18 })[p]

  elseif sk == "MAGMA_SIPHON" then
    -- Reactive finisher: close range -> fast PLATE_WHIRL; far range -> 2 tight counter-rotating rings
    if dist < 155 then
      e.currentSkill = "PLATE_WHIRL"
      e.lastUsedSkill = "PLATE_WHIRL"
      e.isComboWhirl = true
      e.actionState = "WINDUP_WHIRL"
      e.actionTimer = 24
      e.maxActionTimer = 24
      if audioMod and audioMod.play then audioMod.play("retaliation_clang") end
      return
    end
    e.impactSkill = "SIPHON_BURST"
    e.impactTimer = 20
    e.impactMaxTimer = 20
    if e.gauntlets then
      seedHandTrail(e.gauntlets.left, e, true)
      seedHandTrail(e.gauntlets.right, e, false)
    end
    e.bodySquashX = 1.16
    e.bodySquashY = 0.85
    local orbDmg = ({ 34, 38, 44 })[p]
    for w = 0, 1 do
      local fireRing = function()
        local spd = (w == 0) and 4.4 or 5.0
        local aOff = w * (PI / 8)
        for k = 0, 7 do
          local a = aOff + k * (TAU / 8)
          world.enemyBullets[#world.enemyBullets + 1] = {
            x = e.x + cos(a) * 65, y = e.y + sin(a) * 65,
            vx = cos(a) * spd, vy = sin(a) * spd, angle = a,
            radius = 6.5, dmg = orbDmg, damage = orbDmg, life = 340, color = "#e67e22",
            kind = "MAGMA_ORB", bulletType = "MAGMA_ORB",
            isBoss = true, isBossProjectile = true, bossId = 2, owner = e,
          }
        end
        if audioMod and audioMod.play then audioMod.play("fire_cast") end
      end
      if w == 0 then fireRing()
      else e.delayedActions[#e.delayedActions + 1] = { timer = 10, fn = fireRing } end
    end
    if audioMod and audioMod.play then audioMod.play("altar_stone_thud") end
    recov = 22

  elseif sk == "CATACLYSM_CORE" then
    e.actionState = "CHANNELING_CATACLYSM"
    e.actionTimer = 210
    e.maxActionTimer = 210
    e.damageTakenMult = 1.20
    e.cataclysmMeteorTimer = 36
    e.cataclysmSfxTimer = 0
    if audioMod and audioMod.play then audioMod.play("fire_cast"); audioMod.play("hammer_slam") end
    if cam and cam.triggerShake then cam.triggerShake(12) end
    return

  elseif sk == "PILLAR_UPHEAVAL" then
    e.pillars = e.pillars or {}
    local pending = e.pendingPillars or {}
    local pDmg = ({ 34, 40, 46 })[p]
    for i = 1, #pending do
      local pt = pending[i]
      e.pillars[#e.pillars + 1] = {
        x = pt.x, y = pt.y, radius = 28,
        hp = 1800, maxHp = 1800, life = 720, maxLife = 720,
        eruptTimer = 16, eruptMaxTimer = 16,
        riseProg = 0.15, hitFlash = 0, resonateTimer = 0,
        seed = i * 1.7 + random(),
      }
      groundCracks.addGroundCrater(pt.x, pt.y + 10, 0, 50, 2, e.isPhase3, 0)
      combat.addHitParticles(world, pt.x, pt.y, "#475464", 12)
      local pdx, pdy = player.x - pt.x, player.y - pt.y
      local pd = sqrt(pdx * pdx + pdy * pdy)
      if pd < 36 then
        bossHazards.applyHazardDamage(world, player, pDmg, { source = "PILLAR_UPHEAVAL", attacker = e, bossIFrames = 20, audioMod = audioMod, cam = cam }, combat)
        local d = max(1, pd)
        player.x = player.x + (pdx / d) * 30
        player.y = player.y + (pdy / d) * 30
      end
    end
    e.pendingPillars = {}
    e.pillarCooldown = 540
    e.impactSkill = "PILLAR_PULL"
    e.impactTimer = 22
    e.impactMaxTimer = 22
    if e.gauntlets then
      seedHandTrail(e.gauntlets.left, e, true)
      seedHandTrail(e.gauntlets.right, e, false)
    end
    e.bodySquashX = 1.14
    e.bodySquashY = 0.86
    if audioMod and audioMod.play then audioMod.play("tombstone_slam"); audioMod.play("altar_stone_thud") end
    if cam and cam.triggerShake then cam.triggerShake(11) end
    recov = 20

  elseif sk == "PORCELAIN_SWEEP" then
    local dir = (e.sweepDir == -1) and -1 or 1
    e.sweepStartAng = aim - dir * SWEEP_ARC_HALF
    e.sweepEndAng = aim + dir * SWEEP_ARC_HALF
    e.sweepCurAng = e.sweepStartAng
    e.sweepPrevAng = e.sweepStartAng
    e.sweepProgress = 0
    e.sweepHitDone = false
    e.sweepFurrowIdx = 0
    e.sweepSlashStartAng = e.sweepStartAng
    e.sweepSlashEndAng = e.sweepStartAng
    e.sweepSlashDir = dir
    e.sweepSlashFade = 1.0
    e.pushVx = (e.pushVx or 0) + cos(aim) * 2.4
    e.pushVy = (e.pushVy or 0) + sin(aim) * 2.4
    e.bodySquashX = 1.12
    e.bodySquashY = 0.88
    if e.gauntlets then
      local atkIsLeft = ((e.sweepHand or 1) < 0)
      local atkG
      if atkIsLeft then atkG = e.gauntlets.left else atkG = e.gauntlets.right end
      if atkG then
        atkG.heat = 1.0
        seedHandTrail(atkG, e, atkIsLeft)
      end
    end
    e.actionState = "SWEEPING_CLAW"
    e.actionTimer = 14
    e.maxActionTimer = 14
    if audioMod and audioMod.play then audioMod.play("axe_cleave"); audioMod.play("fire_cast") end
    if cam and cam.triggerShake then cam.triggerShake(e.sweepIsCombo and 10 or 9) end
    return
  end

  e.actionState = "POST_ATTACK_RECOVERY"
  e.actionTimer = recov
end

local function syncIntroEndPoseToChase(e, fc)
  initSecondaryRig(e)
  e.floatBob = sin((fc or 0) * 0.05) * 5
  e.bodyDropY = 0
  e.bodyDropVel = 0
  e.bodySquashX = 1.0
  e.bodySquashY = 1.0
  e.waistLean = 0.11
  e.bodyLean = 0.11
  e.waistTwistX = 3.0
  e.hipSway = -1.8
  e.shoulderShrug = 0
  e.headTilt = 0.05
  e.rimFlash = 0
  e.chestSplit = 0
  e.coreOpen = 0.72
  e.eyeLookX = 0.82
  e.eyeLookY = 0.10

  local eye = e.eye
  eye.slitOpen = 0.72
  eye.lookX = 0.82
  eye.lookY = 0.10
  eye.flare = 0.15
  eye.crackGlow = 0.0
  eye.lit = 1.0

  local sp = e.spine
  sp.gap = 0
  sp.tier1X = 0
  sp.tier2X = 0
  sp.spireX = 0
  sp.finialLagY = 0
  sp.finialVelY = 0
  sp.cavityHeat = 0.35

  local wings = e.wings
  for i = 1, 6 do
    local w = wings[i]
    w.flare = 0
    w.dist = 0
    w.elev = 0
    w.spinMix = 0
    w.zDepth = 1.0
    w.heat = 0.28
    w.shudder = 0
    w.ang = w.baseAng
    w.alpha = 1.0
    w.hidden = false
  end

  local cl, cr = e.chains.left, e.chains.right
  cl.ang1, cl.vel1, cl.ang2, cl.vel2, cl.slack, cl.alpha, cl.hidden = 0, 0, 0, 0, 0, 1.0, false
  cr.ang1, cr.vel1, cr.ang2, cr.vel2, cr.slack, cr.alpha, cr.hidden = 0, 0, 0, 0, 0, 1.0, false

  local gl, gr = e.gauntlets.left, e.gauntlets.right
  gl.x, gl.y, gl.lift, gl.rot, gl.grip, gl.heat = -76, 30, -4, 0.12, 0.16, 0.28
  gl.pose, gl.spread, gl.curl, gl.palmScale, gl.scale = "DORSAL", 0.68, 0.22, 1.0, 1.0
  gl.worldOffX, gl.worldOffY, gl.rotWorld, gl.rotWorldMix, gl.zDepth = 0, 0, nil, 0, 1.0
  gl.trailIntensity, gl.trailCount, gl.trailAcc = 0, 0, 0
  gl.wristLagX, gl.wristLagY, gl.prevX, gl.prevY = 0, 0, -76, 30
  gl.grounded, gl.alpha, gl.hidden = false, 1.0, false

  gr.x, gr.y, gr.lift, gr.rot, gr.grip, gr.heat = 84, 22, 6, -0.18, 0.42, 0.42
  gr.pose, gr.spread, gr.curl, gr.palmScale, gr.scale = "PALM_UP", 0.56, 0.34, -1.0, 1.0
  gr.worldOffX, gr.worldOffY, gr.rotWorld, gr.rotWorldMix, gr.zDepth = 0, 0, nil, 0, 1.0
  gr.trailIntensity, gr.trailCount, gr.trailAcc = 0, 0, 0
  gr.wristLagX, gr.wristLagY, gr.prevX, gr.prevY = 0, 0, 84, 22
  gr.grounded, gr.alpha, gr.hidden = false, 1.0, false

  e.gauntletGrip = 0.16
  e.gauntletLift = -4
  e.rigPrevX = e.x
  e.rigPrevY = e.y
  e.rigPrevVx = 0
  e.rigPrevLean = 0.11
  e.rigPrevBob = e.floatBob
  e.rigLastImpactTimer = 0
end

local function recordPostDeathMist(world, e, durationFrames)
  if not world or not e then return end
  world.boss2RelicRemains = nil
  local dur = durationFrames or 45
  local ax = e.deathAnchorX or e.x or 0
  local ay = e.deathAnchorY or e.y or 0
  local pm = world.boss2PostDeathMist
  if pm then
    pm.timer = dur
    pm.maxTimer = dur
    pm.coldBlend = 1.0
    pm.seed = e.deathSeed or 2026
    pm.x = ax
    pm.y = ay
    pm.facing = e.facing or 1
    pm.deathStartPhase = e.deathStartPhase or 1
  else
    world.boss2PostDeathMist = {
      timer = dur,
      maxTimer = dur,
      coldBlend = 1.0,
      seed = e.deathSeed or 2026,
      x = ax,
      y = ay,
      facing = e.facing or 1,
      deathStartPhase = e.deathStartPhase or 1,
    }
  end
end

local function cleanupDeathHazards(world, e, combat)
  local el = package.loaded["src.systems.enemyLifecycle"]
  if el and el.cleanupBoss2Entities then
    el.cleanupBoss2Entities(world, e, combat)
    return
  end
  cleanupOrbitals(e, world)
  e.pillars = {}
  e.pendingPillars = {}
  M.clearPillarRemains(e)
  e.thermalVents = {}
  e.delayedActions = {}
  clearCombatLocks(e)
  if world and world.bossTelegraphs then
    for j = #world.bossTelegraphs, 1, -1 do
      local t = world.bossTelegraphs[j]
      if t and (t.boss == e or t.bossId == 2 or (world.currentBoss == e and t.type == "FALLING_ROCK")) then
        table.remove(world.bossTelegraphs, j)
      end
    end
  end
  if world and world.enemyBullets then
    for j = #world.enemyBullets, 1, -1 do
      local eb = world.enemyBullets[j]
      if eb and (eb.owner == e or eb.bossId == 2) then
        table.remove(world.enemyBullets, j)
      end
    end
  end
  if world and world.bossProjectiles then
    for j = #world.bossProjectiles, 1, -1 do
      local bp = world.bossProjectiles[j]
      if bp and (bp.owner == e or bp.bossId == 2 or bp.type == "MONOLITH_ORB") then
        table.remove(world.bossProjectiles, j)
      end
    end
  end
  if world and world.bossShockwaves then
    for j = #world.bossShockwaves, 1, -1 do
      local sw = world.bossShockwaves[j]
      if sw and (sw.owner == e or sw.bossId == 2 or (world.currentBoss == e and (sw.damage or 0) > 0)) then
        table.remove(world.bossShockwaves, j)
      end
    end
  end
end

function M.getDeathElapsed(e)
  if not e then return 0 end
  local maxT = max(1, e.deathMaxTimer or M.DEATH_DURATION)
  return max(0, maxT - (e.deathTimer or 0))
end

function M.canSkipDeath(e)
  return e ~= nil
    and e.bossId == 2
    and not e.dead
    and e.actionState == "DEATH_COLLAPSE"
    and not e.deathSkipping
    and M.getDeathElapsed(e) >= M.DEATH_SKIP_MIN_FRAMES
    and (e.deathProgress or 0) < 0.90
end

function M.performDeathArenaSwap(world, player, e, cam, instant)
  if not e or e.deathArenaSwapped then return false end
  e.deathArenaSwapped = true
  if not world or world.arenaTheme ~= "MONOLITH" then return false end

  world.arenaTheme = "HIGHLANDS"
  if groundCracks and groundCracks.clearGroundCraters then
    groundCracks.clearGroundCraters()
  end
  local envMod = package.loaded["src.render.environment"] or require("src.render.environment")
  if envMod and envMod.clearBloodSplats then
    envMod.clearBloodSplats()
  end

  local validCam = (cam and type(cam.x) == "number" and type(cam.y) == "number"
    and type(cam.camViewW) == "number" and type(cam.camViewH) == "number") and cam or nil
  local gq = package.loaded["src.core.graphicsQuality"] or require("src.core.graphicsQuality")
  local useCrossfade = (not instant) and gq and gq.config and gq.config().enableCrossfade
  if useCrossfade and envMod and envMod.transitionTo then
    envMod.transitionTo("HIGHLANDS", 30, validCam)
  elseif envMod and envMod.setThemeImmediate then
    envMod.setThemeImmediate("HIGHLANDS")
    if validCam and envMod.warmup then
      envMod.warmup("HIGHLANDS", validCam)
    end
  end

  local obsMod = package.loaded["src.world.arenaObstacles"] or require("src.world.arenaObstacles")
  if obsMod and obsMod.isThemeEnabled and obsMod.isThemeEnabled("HIGHLANDS") then
    if player and type(player.x) == "number" and type(player.y) == "number" then
      player.x, player.y = obsMod.findClearPosition("HIGHLANDS", player.x, player.y, player.radius or 14)
    end
    local ax = e.deathAnchorX or e.x or 0
    local ay = e.deathAnchorY or e.y or 0
    local cax, cay = obsMod.findClearPosition("HIGHLANDS", ax, ay, 28)
    e.deathAnchorX, e.deathAnchorY = cax, cay
    e.x, e.y = cax, cay
  end
  return true
end

function M.skipDeathCollapse(world, player, e, _audioMod, cam)
  if not M.canSkipDeath(e) then return false end
  e.deathSkipping = true
  e.deathSkipFadeTimer = M.DEATH_SKIP_FADE_FRAMES
  e.deathSkipStartProg = e.deathProgress or 0
  e.deathSkipStartMist = (e.deathMist and e.deathMist.intensity) or 0
  if not e.deathArenaSwapped then
    M.performDeathArenaSwap(world, player, e, cam, false)
  end
  if player then
    player.iFrames = max(player.iFrames or 0, 60)
    player.bossIFrames = max(player.bossIFrames or 0, 60)
  end
  return true
end

function M.updateDeathCollapse(world, player, e, dt60, combat, bossHazards, audioMod, cam, _fc)
  local maxT = max(1, e.deathMaxTimer or M.DEATH_DURATION)
  local ex, ey = e.x or 0, e.y or 0
  local hasAudio = (audioMod ~= nil and audioMod.play ~= nil)
  local hasParticles = (combat ~= nil and combat.addHitParticles ~= nil)
  local dm = e.deathMist
  if not dm then
    dm = { active = true, intensity = 0, spread = 0, coldBlend = 0, seed = e.deathSeed or 2026 }
    e.deathMist = dm
  end

  e.isTargetable = false
  e.isVulnerable = false
  if player then
    player.iFrames = max(player.iFrames or 0, 60)
    player.bossIFrames = max(player.bossIFrames or 0, 60)
  end

  if e.deathSkipping then
    e.deathSkipFadeTimer = max(0, (e.deathSkipFadeTimer or M.DEATH_SKIP_FADE_FRAMES) - dt60)
    local u = clamp01(1 - (e.deathSkipFadeTimer / max(1, M.DEATH_SKIP_FADE_FRAMES)))
    local easeU = u * u * (3 - 2 * u)
    local pSkip = (e.deathSkipStartProg or 0) + (1.0 - (e.deathSkipStartProg or 0)) * easeU
    e.deathProgress = pSkip
    e.defeatProgress = pSkip
    e.deathAct = 4
    dm.active = true
    dm.intensity = (e.deathSkipStartMist or 0) * (1 - easeU)
    dm.spread = (dm.spread or 0) + (1.0 - (dm.spread or 0)) * easeU
    dm.coldBlend = 1.0
    if e.deathSkipFadeTimer <= 0 then
      if not e.deathArenaSwapped then
        M.performDeathArenaSwap(world, player, e, cam, true)
      end
      e.deathSkipping = false
      e.deathTimer = 0
      e.deathProgress = 1.0
      e.defeatProgress = 1.0
      dm.active = false
      dm.intensity = 0
      dm.spread = 1.0
      dm.coldBlend = 1.0
      e.x = e.deathAnchorX or e.x
      e.y = e.deathAnchorY or e.y
      e.actionState = "DEAD"
      e.dead = true
      recordPostDeathMist(world, e, 24)
      cleanupDeathHazards(world, e, combat)
    end
    return
  end

  if (e.deathHitstop or 0) > 0 then
    e.deathHitstop = max(0, e.deathHitstop - dt60)
    if cam and cam.triggerShake then cam.triggerShake(4.2) end
    return
  end

  e.deathTimer = max(0, (e.deathTimer or maxT) - dt60)
  local elapsed = max(0, maxT - e.deathTimer)
  local p = clamp01(elapsed / maxT)
  e.deathProgress = p
  e.defeatProgress = p
  dm.active = true

  local act1End = M.DEATH_ACT1_END
  local act2End = M.DEATH_ACT2_END
  local act3End = M.DEATH_ACT3_END

  if elapsed <= act1End then
    -- Ato 1 (0..79f): Ruptura do selo, falha magnética e estilhaço das correntes douradas
    e.deathAct = 1
    dm.intensity = 0
    dm.spread = 0
    dm.coldBlend = 0
    if elapsed >= 22 and not e.deathBeatChainSnap then
      e.deathBeatChainSnap = true
      if hasAudio then audioMod.play("monolith_chain_snap", 0.96, M.DEATH_AUDIO.chainSnap) end
      if cam and cam.triggerShake then cam.triggerShake(9) end
      if hasParticles then
        combat.addHitParticles(world, ex - 58, ey - 8, "#ffd272", 10)
        combat.addHitParticles(world, ex + 58, ey - 8, "#ffd272", 10)
      end
      emitIntroLightFlash(ex, ey - 10, 190, 1.0, 0.78, 0.36, 0.68, 16)
    end
    if elapsed >= 52 and not e.deathBeatEyeCrack then
      e.deathBeatEyeCrack = true
      if hasAudio then audioMod.play("monolith_porcelain_crack", 0.88, M.DEATH_AUDIO.porcelainCrack) end
      if cam and cam.triggerShake then cam.triggerShake(5) end
      if hasParticles then
        combat.addHitParticles(world, ex, ey - 68, "#ebe5da", 8)
        combat.addHitParticles(world, ex, ey - 68, "#ffba52", 6)
      end
      emitIntroLightFlash(ex, ey - 68, 145, 1.0, 0.88, 0.62, 0.64, 14)
    end
    e.deathFxAcc = (e.deathFxAcc or 0) + dt60
    if e.deathFxAcc >= 18 then
      e.deathFxAcc = e.deathFxAcc - 18
      if hasParticles then
        combat.addHitParticles(world, ex + (random() - 0.5) * 64, ey - 24 + (random() - 0.5) * 44, "#ffd272", 3)
      end
    end
  elseif elapsed <= act2End then
    -- Ato 2 (79..180f): Queda das mãos de porcelana, 6 asas fincando e espinha em cascata
    e.deathAct = 2
    local b2 = clamp01((elapsed - act1End) / max(1, act2End - act1End))
    local sb2 = b2 * b2 * (3 - 2 * b2)
    dm.intensity = 0.12 * sb2
    dm.spread = 0.18 * sb2
    dm.coldBlend = 0.14 * sb2
    if elapsed >= 92 and not e.deathBeatHandsDrop then
      e.deathBeatHandsDrop = true
      if hasAudio then audioMod.play("tombstone_slam", 0.78, M.DEATH_AUDIO.thud1) end
      if cam and cam.triggerShake then cam.triggerShake(8) end
      if hasParticles then
        combat.addHitParticles(world, ex - 76, ey + 44, "#ebe5da", 9)
        combat.addHitParticles(world, ex + 84, ey + 42, "#ebe5da", 9)
      end
    end
    if elapsed >= 116 and not e.deathBeatWingsT1 then
      e.deathBeatWingsT1 = true
      if hasAudio then audioMod.play("altar_stone_thud", 0.74, M.DEATH_AUDIO.thud1) end
      if cam and cam.triggerShake then cam.triggerShake(6) end
      if hasParticles then
        combat.addHitParticles(world, ex - 92, ey + 38, "#475464", 8)
        combat.addHitParticles(world, ex + 92, ey + 38, "#475464", 8)
      end
    end
    if elapsed >= 138 and not e.deathBeatWingsT2 then
      e.deathBeatWingsT2 = true
      if hasAudio then audioMod.play("altar_stone_thud", 0.78, M.DEATH_AUDIO.thud2) end
      if cam and cam.triggerShake then cam.triggerShake(6.5) end
      if hasParticles then
        combat.addHitParticles(world, ex - 68, ey + 48, "#475464", 8)
        combat.addHitParticles(world, ex + 68, ey + 48, "#475464", 8)
      end
    end
    if elapsed >= 160 and not e.deathBeatWingsT3 then
      e.deathBeatWingsT3 = true
      if hasAudio then audioMod.play("shatter", 0.72, M.DEATH_AUDIO.shatter) end
      if cam and cam.triggerShake then cam.triggerShake(7.5) end
      if hasParticles then
        combat.addHitParticles(world, ex, ey + 44, "#ffd272", 7)
        combat.addHitParticles(world, ex, ey + 48, "#8c949f", 8)
      end
    end
  elseif elapsed <= act3End then
    -- Ato 3 (180..281f): Queda do relicário, reabertura da fenda e estilhaço da máscara
    e.deathAct = 3
    local b3 = clamp01((elapsed - act2End) / max(1, act3End - act2End))
    local sb3 = b3 * b3 * (3 - 2 * b3)
    dm.intensity = 0.12 + 0.14 * sb3
    dm.spread = 0.18 + 0.20 * sb3
    dm.coldBlend = 0.14 + 0.24 * sb3
    if elapsed >= 198 and not e.deathBeatReliquarySlam then
      e.deathBeatReliquarySlam = true
      e.deathHitstop = 3
      if hasAudio then
        audioMod.play("hammer_slam", 0.92, M.DEATH_AUDIO.slam)
        audioMod.play("monolith_porcelain_crack", 0.92, M.DEATH_AUDIO.porcelainCrack)
      end
      if cam and cam.triggerShake then cam.triggerShake(18) end
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = ex, y = ey + 56, radius = 24, maxRadius = 330, speed = 8.2,
          damage = 0, knockback = 0, aspectY = 0.42, thickness = 3.0,
          color = "#d29c64", colorRgb = "210, 156, 100",
        })
      end
      if groundCracks and groundCracks.addGroundCrater then
        groundCracks.addGroundCrater(ex, ey + 56, PI * 0.5, 92, 3, false, 0)
      end
      if hasParticles then
        combat.addHitParticles(world, ex, ey + 44, "#ebe5da", 14)
        combat.addHitParticles(world, ex, ey + 56, "#475464", 16)
        combat.addHitParticles(world, ex, ey + 48, "#f39c12", 10)
      end
      emitIntroLightFlash(ex, ey + 34, 290, 1.0, 0.72, 0.34, 0.86, 22)
    end
    if elapsed >= 238 and not e.deathBeatLastPulse then
      e.deathBeatLastPulse = true
      if hasAudio then audioMod.play("bell_toll", 0.84, M.DEATH_AUDIO.bell) end
      if cam and cam.triggerShake then cam.triggerShake(4) end
      emitIntroLightFlash(ex, ey + 18, 170, 0.96, 0.68, 0.30, 0.48, 24)
    end
  else
    -- Ato 4 (281..450f): Submersão completa no solo, cerração mineral, swap escondido MONOLITH -> HIGHLANDS e reveal
    e.deathAct = 4
    if elapsed < 322 then
      local u = clamp01((elapsed - act3End) / max(1, 322 - act3End))
      local su = u * u * (3 - 2 * u)
      dm.intensity = 0.26 + 0.18 * su
      dm.spread = 0.38 + 0.24 * su
      dm.coldBlend = 0.38 + 0.26 * su
    elseif elapsed < 356 then
      local u = clamp01((elapsed - 322) / 34)
      local su = u * u * (3 - 2 * u)
      dm.intensity = 0.44 + 0.56 * su
      dm.spread = 0.62 + 0.38 * su
      dm.coldBlend = 0.64 + 0.28 * su
    elseif elapsed <= 404 then
      local u = clamp01((elapsed - 356) / 48)
      dm.intensity = 1.0
      dm.spread = 1.0
      dm.coldBlend = 0.92 + 0.08 * u
    else
      local u = clamp01((elapsed - 404) / max(1, maxT - 404))
      local su = u * u * (3 - 2 * u)
      dm.intensity = 1.0 - su
      dm.spread = 1.0
      dm.coldBlend = 1.0
    end
    if elapsed >= 286 and not e.deathBeatSeal then
      e.deathBeatSeal = true
      if hasAudio then audioMod.play("monolith_collapse_seal", 0.96, M.DEATH_AUDIO.collapseSeal) end
      if cam and cam.triggerShake then cam.triggerShake(7) end
      if hasParticles then
        combat.addHitParticles(world, ex, ey + 50, "#b0bcc8", 12)
      end
    end
    if elapsed >= 358 and not e.deathBeatMistPeak then
      e.deathBeatMistPeak = true
      if hasAudio then audioMod.play("freeze", 0.36, M.DEATH_AUDIO.mistPeak) end
      emitIntroLightFlash(ex, ey + 56, 260, 0.72, 0.84, 0.94, 0.42, 22)
    end
    if elapsed >= M.DEATH_ARENA_SWAP_FRAME and not e.deathArenaSwapped then
      M.performDeathArenaSwap(world, player, e, cam, false)
    end
    if elapsed >= 384 and not e.deathBeatFinalShut then
      e.deathBeatFinalShut = true
      if hasAudio then audioMod.play("altar_stone_thud", 0.84, M.DEATH_AUDIO.shut) end
      if cam and cam.triggerShake then cam.triggerShake(6.5) end
      if hasParticles then
        combat.addHitParticles(world, ex, ey + 56, "#ced8e2", 10)
        combat.addHitParticles(world, ex, ey + 56, "#475464", 8)
      end
    end
    e.deathFxAcc = (e.deathFxAcc or 0) + dt60
    if e.deathFxAcc >= 14 then
      e.deathFxAcc = e.deathFxAcc - 14
      if hasParticles then
        combat.addHitParticles(world, ex + (random() - 0.5) * 90, ey + 48, "#ced8e2", 2)
      end
    end
  end

  if e.deathTimer <= 0 then
    if not e.deathArenaSwapped then
      M.performDeathArenaSwap(world, player, e, cam, true)
    end
    e.deathProgress = 1.0
    e.defeatProgress = 1.0
    dm.active = false
    dm.intensity = 0
    dm.spread = 1.0
    dm.coldBlend = 1.0
    e.x = e.deathAnchorX or e.x
    e.y = e.deathAnchorY or e.y
    e.actionState = "DEAD"
    e.dead = true
    recordPostDeathMist(world, e, 45)
  end
end

function M.update(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if not e or e.dead then return end
  local fc = world.frameCount or 0

  -- 0. DEATH_COLLAPSE (450f / 7.5s 4-act choreography: chains -> hands/wings -> fissure slam -> mineral mist swap -> HIGHLANDS reveal)
  if (e.hp or 0) <= 0 and e.actionState ~= "DEATH_COLLAPSE" then
    e.hp = 0
    e.actionState = "DEATH_COLLAPSE"
    e.deathMaxTimer = M.DEATH_DURATION
    e.deathTimer = M.DEATH_DURATION
    e.deathProgress = 0
    e.defeatProgress = 0
    e.deathAct = 1
    e.deathHitstop = 4
    e.deathSeed = floor(random() * 10000)
    e.deathStartPhase = pIdx(e)
    e.deathPoolsLaid = true
    e.deathArenaSwapped = false
    e.deathAnchorX = e.x or 0
    e.deathAnchorY = e.y or 0
    e.deathMist = { active = true, intensity = 0, spread = 0, coldBlend = 0, seed = e.deathSeed }
    e.deathSkipping = false
    e.deathSkipFadeTimer = 0
    e.deathSkipStartProg = 0
    e.deathSkipStartMist = 0
    e.deathFxAcc = 0
    e.deathBeatChainSnap = false
    e.deathBeatEyeCrack = false
    e.deathBeatHandsDrop = false
    e.deathBeatWingsT1 = false
    e.deathBeatWingsT2 = false
    e.deathBeatWingsT3 = false
    e.deathBeatReliquarySlam = false
    e.deathBeatLastPulse = false
    e.deathBeatSeal = false
    e.deathBeatMistPeak = false
    e.deathBeatFinalShut = false
    e.isTargetable = false
    e.isVulnerable = false
    e.damageMitigation = 0
    e.damageTakenMult = 1.0

    -- Snapshot live Litocistos before clearing orbitals for Phase 2 falling-orb render
    local snapOrbs = {}
    if e.orbitals then
      for i = 1, #e.orbitals do
        local o = e.orbitals[i]
        if o and o.active and not o.dead and (o.hp or 0) > 0 then
          snapOrbs[#snapOrbs + 1] = {
            relX = (o.x or e.x or 0) - (e.x or 0),
            relY = (o.y or e.y or 0) - (e.y or 0),
            angle = o.orbitAngle or o.angle or 0,
            dist = o.dist or ORBITAL_DIST,
          }
        end
      end
    end
    e.deathLitocistos = snapOrbs

    if player then
      player.iFrames = max(player.iFrames or 0, 90)
      player.bossIFrames = max(player.bossIFrames or 0, 90)
    end
    cleanupDeathHazards(world, e, combat)
    if audioMod and audioMod.play then
      audioMod.play("retaliation_clang", 0.88, M.DEATH_AUDIO.clang)
    end
    if cam and cam.triggerShake then cam.triggerShake(14) end
    if combat and combat.addHitParticles then
      combat.addHitParticles(world, e.x or 0, (e.y or 0) - 48, "#ffd272", 14)
      combat.addHitParticles(world, e.x or 0, (e.y or 0) - 24, "#475464", 10)
    end
    emitIntroLightFlash(e.x or 0, (e.y or 0) - 48, 240, 1.0, 0.84, 0.42, 0.84, 20)
    return
  elseif e.actionState == "DEATH_COLLAPSE" then
    M.updateDeathCollapse(world, player, e, dt60, combat, bossHazards, audioMod, cam, fc)
    return
  end
  e.floatBob = sin(fc * 0.05) * 5
  e.magmaPulse = (sin(fc * (e.isEnraged and 0.18 or 0.09)) + 1) * 0.5
  e.heatIntensity = e.isPhase3 and 1.0 or (e.isEnraged and 0.70 or 0.35)
  local basePlateRate = ({ 0.016, 0.024, 0.032 })[pIdx(e)]
  local curSt = e.actionState
  if curSt == "WINDUP_WHIRL" then
    e.plateSpinBoost = max(e.plateSpinBoost or 0, 0.18)
  end
  e.plateAngle = (e.plateAngle or 0) + (basePlateRate + (e.plateSpinBoost or 0)) * dt60
  e.plateSpinBoost = (e.plateSpinBoost or 0) * (0.88 ^ dt60)
  if (e.impactTimer or 0) > 0 then e.impactTimer = max(0, e.impactTimer - dt60) end
  if (e.pillarBurstTimer or 0) > 0 then e.pillarBurstTimer = max(0, e.pillarBurstTimer - dt60) end
  if (e.titleTimer or 0) > 0 then e.titleTimer = max(0, e.titleTimer - dt60) end
  if (e.chargeCooldown or 0) > 0 then e.chargeCooldown = max(0, e.chargeCooldown - dt60) end
  if (e.repulsionCooldown or 0) > 0 then e.repulsionCooldown = max(0, e.repulsionCooldown - dt60) end
  if e.isPhase3 and (e.cataclysmCooldown or 0) > 0 then
    e.cataclysmCooldown = max(0, e.cataclysmCooldown - dt60)
  end
  if curSt == "WINDUP_CATACLYSM" or curSt == "CHANNELING_CATACLYSM" then
    e.plateSpinBoost = max(e.plateSpinBoost or 0, 0.06)
  end

  -- Smooth interpolated procedural rig: waist articulation, gauntlets, squash/stretch, chest split & gaze
  initSecondaryRig(e)
  local rDec = 0.76 ^ max(0.01, dt60)
  e.salvoRecoilL = (e.salvoRecoilL or 0) * rDec
  e.salvoRecoilR = (e.salvoRecoilR or 0) * rDec
  local gl, gr = e.gauntlets.left, e.gauntlets.right
  local isVulnNow = not not e.isVulnerable
  local isWindupNow = (curSt and curSt:sub(1, 7) == "WINDUP_")
  local isImpact = (e.impactTimer or 0) > 0
  local impSkill = e.impactSkill
  if curSt == "SWEEPING_CLAW" then
    e.sweepSlashFade = 1.0
  elseif isVulnNow or curSt == "PILLAR_STAGGER" or curSt == "OVERHEAT_TRANSITION" then
    e.sweepSlashFade = 0
  else
    e.sweepSlashFade = max(0, (e.sweepSlashFade or 0) - 0.08 * dt60)
  end

  -- Physical gravity drop + damped double bounce when entering RECOVERY (vulnerable)
  if isVulnNow and not e.prevVulnerable then
    e.bodyDropVel = 3.2
  end
  if isVulnNow then
    e.bodyDropVel = (e.bodyDropVel or 0) + 0.55 * dt60
    e.bodyDropY = (e.bodyDropY or 0) + e.bodyDropVel * dt60
    if e.bodyDropY >= 26 then
      e.bodyDropY = 26
      if abs(e.bodyDropVel) > 0.6 then
        e.bodyDropVel = -abs(e.bodyDropVel) * 0.36
      else
        e.bodyDropVel = 0
      end
    end
  else
    e.bodyDropVel = 0
    e.bodyDropY = (e.bodyDropY or 0) + (0 - (e.bodyDropY or 0)) * min(1, 0.14 * dt60)
  end
  e.prevVulnerable = isVulnNow

  -- Chest split (phase metamorphosis), core eyelid aperture & gaze tracking toward player
  local isCataclysm = (curSt == "WINDUP_CATACLYSM" or curSt == "CHANNELING_CATACLYSM")
  local targetChestSplit = isCataclysm and 2.2 or (e.isPhase3 and 1.8 or (e.hasTransitionedP2 and 1.0 or 0.0))
  e.chestSplit = (e.chestSplit or 0) + (targetChestSplit - (e.chestSplit or 0)) * min(1, 0.06 * dt60)

  local targetCoreOpen
  if isVulnNow or isCataclysm then targetCoreOpen = 1.0
  elseif e.isPhase3 then targetCoreOpen = 0.95
  elseif curSt == "CHANNELING_SIPHON" or isWindupNow then targetCoreOpen = 0.92
  elseif e.isEnraged then targetCoreOpen = 0.68
  else targetCoreOpen = 0.42 end
  e.coreOpen = (e.coreOpen or 0.45) + (targetCoreOpen - (e.coreOpen or 0.45)) * min(1, 0.14 * dt60)

  local lookAng = atan2(player.y - e.y, player.x - e.x)
  local faceSign = (e.facing == -1) and -1 or 1
  local targetLookX = cos(lookAng) * faceSign
  local targetLookY = sin(lookAng)
  local lookLerp = min(1, 0.16 * dt60)
  e.eyeLookX = (e.eyeLookX or 0) + (targetLookX - (e.eyeLookX or 0)) * lookLerp
  e.eyeLookY = (e.eyeLookY or 0) + (targetLookY - (e.eyeLookY or 0)) * lookLerp

  -- Wide-set hand targets (generous negative space beside waist!) + expressive waist/shoulder kinematics
  local baseHeat = e.isPhase3 and 0.90 or (e.isEnraged and 0.60 or 0.28)
  local idleBobL = sin(fc * 0.07) * 4.5
  local idleBobR = sin(fc * 0.07 + 1.15) * 4.5
  local tlx, tly, tll, tlr, tlg, tlh = -76, 30, -4 + idleBobL,  0.12, 0.16, baseHeat
  local trx, try, trl, trr, trg, trh =  84, 22,  6 - idleBobR, -0.18, 0.42, min(1, baseHeat + 0.14)
  local tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlZ, tlTrail = 0, 0, nil, 0, 1.0, 1.0, 0
  local trWx, trWy, trRotW, trRotWMix, trScale, trZ, trTrail = 0, 0, nil, 0, 1.0, 1.0, 0
  if curSt == "CHASE" and not isVulnNow and not isImpact then
    trx = 84 + 4 * sin(fc * 0.05)
    try = 22 + targetLookY * 8
    tlScale = 1.0 + sin(fc * 0.07) * 0.025
    trScale = 1.0 + sin(fc * 0.07 + 1.15) * 0.03
  end
  local targetLean = 0.11 + sin(fc * 0.06) * 0.035
  local targetTwist = 3.0 + sin(fc * 0.06) * 2.2
  local targetShrug = sin(fc * 0.07) * 2.0
  local targetHipSway = isVulnNow and 0 or (-1.8 + sin(fc * 0.06) * 2.4)

  local impFrac = isImpact and clamp01((e.impactTimer or 0) / max(1, e.impactMaxTimer or 18)) or 0
  local impEl = 1 - impFrac

  if curSt == "SWEEPING_CLAW" then
    local rightAtk = ((e.sweepHand or 1) >= 0)
    local atkSide = rightAtk and 1 or -1
    local dir = (e.sweepDir == -1) and -1 or 1
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    local curAng = e.sweepCurAng or aim
    local prog = clamp01(e.sweepProgress or 0)
    local wx, wy = cos(curAng) * SWEEP_HAND_RADIUS, sin(curAng) * SWEEP_HAND_RADIUS - 28
    if rightAtk then
      trx, try, trl, trr, trg, trh = 0, 28, -6, 0, 0.78, 1.0
      trWx, trWy, trRotW, trRotWMix, trScale, trZ, trTrail = wx, wy, curAng + dir * 0.48, 1.0, 1.25, 1.0, 1.0
      tlx, tly, tll, tlr, tlg, tlh = -atkSide * 86, 20, 12, -atkSide * 0.26, 0.56, 0.48
      tlWx, tlWy, tlScale, tlZ = -ca * 24, -sa * 18, 0.94, 1.0
    else
      tlx, tly, tll, tlr, tlg, tlh = 0, 28, -6, 0, 0.78, 1.0
      tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlZ, tlTrail = wx, wy, curAng + dir * 0.48, 1.0, 1.25, 1.0, 1.0
      trx, try, trl, trr, trg, trh = -atkSide * 86, 20, 12, -atkSide * 0.26, 0.56, 0.48
      trWx, trWy, trScale, trZ = -ca * 24, -sa * 18, 0.94, 1.0
    end
    targetLean = 0.22
    targetTwist = dir * faceSign * 14 * (2 * prog - 1)
    targetShrug = 5
  elseif isImpact and impSkill == "PORCELAIN_SWEEP" then
    local rightAtk = ((e.sweepHand or 1) >= 0)
    local atkSide = rightAtk and 1 or -1
    local dir = (e.sweepDir == -1) and -1 or 1
    local endAng = e.sweepEndAng or e.impactAngle or e.aimAngle or 0
    local aim = e.aimAngle or endAng
    local ca, sa = cos(aim), sin(aim)
    local r = SWEEP_HAND_RADIUS - 42 * impEl
    local wx, wy = cos(endAng) * r, sin(endAng) * r - 24
    local liftS = -4 + 10 * impEl
    local scS = 1.25 - 0.18 * impEl
    local trS = 0.45 * (1 - impEl)
    if rightAtk then
      trx, try, trl, trr, trg, trh = 0, 24, liftS, 0, 0.68, 0.85
      trWx, trWy, trRotW, trRotWMix, trScale, trZ, trTrail = wx, wy, endAng + dir * 0.48 * (1 - 0.5 * impEl), 1.0 - 0.45 * impEl, scS, 1.0, trS
      tlx, tly, tll, tlr, tlg, tlh = -atkSide * 80, 24, 6, -atkSide * 0.22, 0.48, 0.42
      tlWx, tlWy, tlScale, tlZ = -ca * 14 * (1 - impEl), -sa * 10 * (1 - impEl), 0.96, 1.0
    else
      tlx, tly, tll, tlr, tlg, tlh = 0, 24, liftS, 0, 0.68, 0.85
      tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlZ, tlTrail = wx, wy, endAng + dir * 0.48 * (1 - 0.5 * impEl), 1.0 - 0.45 * impEl, scS, 1.0, trS
      trx, try, trl, trr, trg, trh = -atkSide * 80, 24, 6, -atkSide * 0.22, 0.48, 0.42
      trWx, trWy, trScale, trZ = -ca * 14 * (1 - impEl), -sa * 10 * (1 - impEl), 0.96, 1.0
    end
    targetLean = 0.16 * (1 - 0.4 * impEl)
    targetTwist = dir * faceSign * 10 * (1 - impEl)
    targetShrug = 3
  elseif isImpact and (impSkill == "TECTONIC_SLAM") then
    local rightAtk = (e.impactHand or 1) >= 0
    local atkSide = rightAtk and 1 or -1
    local aim = e.impactAngle or e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    local reach, liftA, scA, trA
    if impEl < 0.30 then
      local u = impEl / 0.30
      reach = 86 + 22 * sin(u * PI * 0.5)
      liftA = -14
      scA = 1.20 - 0.10 * u
      trA = 0.95
    elseif impEl < 0.68 then
      local u = (impEl - 0.30) / 0.38
      reach = 92 - 4 * u
      liftA = -14 + sin(fc * 1.4) * (1 - u) * 1.5
      scA = 1.09
      trA = 0.48 * (1 - u)
    else
      local u = (impEl - 0.68) / 0.32
      reach = 88 - 26 * u
      liftA = -14 + 20 * u
      scA = 1.09 - 0.08 * u
      trA = 0
    end
    if rightAtk then
      trx, try, trl, trr, trg, trh = atkSide * 10, 38, liftA, 0, 1.0, 1.0
      trWx, trWy, trRotW, trRotWMix, trScale, trZ, trTrail = ca * reach, sa * reach - 38, aim, 1.0, scA, 1.0, trA
      tlx, tly, tll, tlr, tlg, tlh = -atkSide * 86, 16, 16, -atkSide * 0.22, 0.55, 0.48
      tlWx, tlWy, tlScale, tlZ = -ca * 22, -sa * 16, 0.94, 1.0
    else
      tlx, tly, tll, tlr, tlg, tlh = atkSide * 10, 38, liftA, 0, 1.0, 1.0
      tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlZ, tlTrail = ca * reach, sa * reach - 38, aim, 1.0, scA, 1.0, trA
      trx, try, trl, trr, trg, trh = -atkSide * 86, 16, 16, -atkSide * 0.22, 0.55, 0.48
      trWx, trWy, trScale, trZ = -ca * 22, -sa * 16, 0.94, 1.0
    end
    targetLean = 0.24 * (1 - 0.35 * impEl)
    targetTwist = atkSide * 10 * (1 - 0.4 * impEl)
    targetShrug = 6
  elseif isImpact and impSkill == "EPICENTER_SURGE" then
    local scE = 1.16 - 0.10 * impEl
    local trE = (impEl < 0.55) and 0.90 or 0.25
    tlx, tly, tll, tlr, tlg, tlh = -32, 42, -14,  0.14, 1.0, 1.0
    trx, try, trl, trr, trg, trh =  32, 42, -14, -0.14, 1.0, 1.0
    tlScale, trScale = scE, scE
    tlTrail, trTrail = trE, trE
    targetLean = 0.24
    targetTwist = 0
    targetShrug = 8
  elseif isImpact and impSkill == "FISSURE_SLAM" then
    local aim = e.impactAngle or e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    local pa, pb = -sa, ca
    local fan = sin(min(1, impEl / 0.55) * PI * 0.5)
    local fwd = 56 - 16 * impEl
    local fanDist = 28 + 76 * fan
    local scF = 1.14 - 0.10 * impEl
    local trF = (impEl < 0.60) and 0.85 or 0.15
    tlx, tly, tll, tlr, tlg, tlh = 0, 38, -12, 0, 0.86, 1.0
    trx, try, trl, trr, trg, trh = 0, 38, -12, 0, 0.86, 1.0
    tlWx, tlWy = ca * fwd - pa * fanDist, sa * fwd - pb * fanDist - 24
    trWx, trWy = ca * fwd + pa * fanDist, sa * fwd + pb * fanDist - 24
    tlRotW, tlRotWMix = aim - 0.45 * fan, 0.90
    trRotW, trRotWMix = aim + 0.45 * fan, 0.90
    tlScale, trScale = scF, scF
    tlTrail, trTrail = trF, trF
    targetLean = 0.22
    targetTwist = 0
    targetShrug = 7
  elseif isImpact and impSkill == "CROSS_SLASH" then
    local aim = e.impactAngle or e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    local slash = sin(min(1, impEl / 0.45) * PI * 0.5)
    local fwd = 34 * (1 - 0.3 * impEl)
    local scX = 1.18 - 0.12 * impEl
    local trX = (impEl < 0.65) and 0.95 or 0.18
    tlx, tly, tll, tlr, tlg, tlh =  32 - 168 * slash,  6 + 34 * slash, 24 - 32 * slash, -0.82 + 1.15 * slash, 0.85, 1.0
    trx, try, trl, trr, trg, trh = -32 + 168 * slash, 18 - 18 * slash, 12 + 24 * slash,  0.82 - 1.15 * slash, 0.85, 1.0
    tlWx, tlWy, tlScale, tlTrail = ca * fwd, sa * fwd, scX, trX
    trWx, trWy, trScale, trTrail = ca * fwd, sa * fwd, scX, trX
    targetLean = 0.18
    targetTwist = 0
    targetShrug = -4
  elseif isImpact and impSkill == "PILLAR_PULL" then
    local pull = sin(min(1, impEl / 0.42) * PI * 0.5)
    local scP = 1.18 - 0.08 * impEl
    local trP = (impEl < 0.65) and 0.92 or 0.15
    tlx, tly, tll, tlr, tlg, tlh = -(100 - 16 * pull), 44 - 38 * pull, -10 + 62 * pull, -0.36 + 0.68 * pull, 0.88, 1.0
    trx, try, trl, trr, trg, trh =  (100 - 16 * pull), 44 - 38 * pull, -10 + 62 * pull,  0.36 - 0.68 * pull, 0.88, 1.0
    tlScale, trScale = scP, scP
    tlTrail, trTrail = trP, trP
    targetLean = -0.22 * pull
    targetTwist = 0
    targetShrug = -11 * pull
  elseif isImpact and impSkill == "CHARGE_STOP" then
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    local fwd = 64 - 16 * impEl
    local scC = 1.14 - 0.10 * impEl
    local trC = (impEl < 0.55) and 0.80 or 0.15
    tlx, tly, tll, tlr, tlg, tlh = -38, 40, -14,  0.26, 1.0, 0.95
    trx, try, trl, trr, trg, trh =  38, 40, -14, -0.26, 1.0, 0.95
    tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlTrail = ca * fwd, sa * fwd - 24, aim, 0.65 * (1 - impEl), scC, trC
    trWx, trWy, trRotW, trRotWMix, trScale, trTrail = ca * fwd, sa * fwd - 24, aim, 0.65 * (1 - impEl), scC, trC
    targetLean = 0.24
    targetTwist = 0
    targetShrug = 7
  elseif isImpact and impSkill == "SEISMIC_CLAP" then
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    local cx, offFwd, offY, rotC, scC, trC
    if impEl < 0.45 then
      cx, offFwd, offY, rotC, scC, trC = 11, 64, -14, 0.04, 1.20, 0.95
    else
      local r = (impEl - 0.45) / 0.55
      cx = 11 + 52 * r
      offFwd = 64 - 22 * r
      offY = -14 * (1 - r)
      rotC = 0.04 + 0.26 * r
      scC = 1.20 - 0.14 * r
      trC = 0.40 * (1 - r)
    end
    tlx, tly, tll, tlr, tlg, tlh = -cx, 20, 12,  rotC, 0.85, 1.0
    trx, try, trl, trr, trg, trh =  cx, 20, 12, -rotC, 0.85, 1.0
    tlWx, tlWy, tlScale, tlTrail = ca * offFwd, sa * offFwd + offY, scC, trC
    trWx, trWy, trScale, trTrail = ca * offFwd, sa * offFwd + offY, scC, trC
    targetLean = 0.24
    targetTwist = 0
    targetShrug = 7
  elseif isImpact and impSkill == "PLATE_WHIRL" then
    e.whirlHandAng = ((e.whirlHandAng or 0) - 0.18 * (1 - impEl) * dt60) % TAU
    local angL = e.whirlHandAng
    local angR = angL + PI
    local rX = 128 + 16 * sin(impEl * PI)
    local rY = 44
    local sL, sR = sin(angL), sin(angR)
    local trW = (impEl < 0.65) and 0.90 or 0.18
    tlx, tly, tll, tlr, tlg, tlh = cos(angL) * rX, 14 + sL * rY, 6, 0.22 * sL, 0.05, 1.0
    trx, try, trl, trr, trg, trh = cos(angR) * rX, 14 + sR * rY, 6, 0.22 * sR, 0.05, 1.0
    tlRotW, tlRotWMix, tlZ, tlScale, tlTrail = angL, 0.90, sL, 1.08 + 0.14 * sL, trW
    trRotW, trRotWMix, trZ, trScale, trTrail = angR, 0.90, sR, 1.08 + 0.14 * sR, trW
    targetLean = -0.10
    targetTwist = 0
    targetShrug = -5
  elseif isImpact and impSkill == "SIPHON_BURST" then
    local push = sin(min(1, impEl / 0.40) * PI * 0.5)
    local scB = 1.20 - 0.14 * impEl
    local trB = (impEl < 0.60) and 0.88 or 0.15
    tlx, tly, tll, tlr, tlg, tlh = -(46 + 90 * push), 14, 16,  0.26, 0.05, 1.0
    trx, try, trl, trr, trg, trh =  (46 + 90 * push), 14, 16, -0.26, 0.05, 1.0
    tlScale, trScale = scB, scB
    tlTrail, trTrail = trB, trB
    targetLean = 0.16
    targetTwist = 0
    targetShrug = -7
  elseif isImpact and impSkill == "BARRAGE_CAST" then
    tlx, tly, tll, tlr, tlg, tlh = -96, 10, 26, -0.24, 0.15, 0.95
    trx, try, trl, trr, trg, trh =  96, 10, 26,  0.24, 0.15, 0.95
    targetLean = -0.16
    targetTwist = 0
    targetShrug = -9
  elseif curSt == "OVERHEAT_TRANSITION" then
    local oOsc = sin(fc * 0.28) * 4
    tlx, tly, tll, tlr, tlg, tlh = -108, 12, 18 + oOsc,  0.28, 0.06, 1.0
    trx, try, trl, trr, trg, trh =  108, 12, 18 + oOsc, -0.28, 0.06, 1.0
    targetLean = -0.14
    targetTwist = 0
    targetShrug = -9
  elseif curSt == "PROPAGATING_SURGE" then
    local sMax = max(1, e.surgeMaxTimer or e.maxActionTimer or 40)
    local sp = clamp01(1 - (e.actionTimer or 0) / sMax)
    local u = clamp01((sp - 0.28) / 0.72)
    local u2 = u * u * (3 - 2 * u)
    local spreadX = 34 + 108 * u2
    local liftP = -14 + 6 * u2 + sin(fc * 0.45) * 2
    local scP = 1.06 + 0.08 * sin(u * PI)
    local trP = 0.58 * sin(u * PI)
    tlx, tly, tll, tlr, tlg, tlh = -spreadX, 42 - 8 * u2, liftP, -0.18 - 0.34 * u2, 0.72, 0.95
    trx, try, trl, trr, trg, trh =  spreadX, 42 - 8 * u2, liftP,  0.18 + 0.34 * u2, 0.72, 0.95
    tlScale, trScale = scP, scP
    tlTrail, trTrail = trP, trP
    targetLean = 0.16
    targetTwist = 0
    targetShrug = 5
  elseif curSt == "SKID_TURN" then
    local sp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 22))
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    tlx, tly, tll, tlr, tlg, tlh = -74, 46, -14, 0.36, 0.85, 0.95
    tlWx, tlWy, tlScale, tlTrail = -ca * 24, -sa * 18, 1.04, 0.72
    trx, try, trl, trr, trg, trh = 72, 14, 24, -0.34, 0.96, 0.95
    trRotW, trRotWMix, trScale = aim, 0.75 * sp, 1.12
    targetLean = -0.20
    targetTwist = 10
    targetShrug = -5
  elseif curSt == "WINDUP_CHARGE" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 46))
    local u = sin(wp * PI * 0.5)
    local trem = (wp > 0.75) and (((wp - 0.75) / 0.25) * 2.2) or 0
    local aim = e.aimAngle or (e.charge and e.charge.angle) or 0
    local ca, sa = cos(aim), sin(aim)
    local zCh = (wp > 0.35 and wp < 0.85) and -1.0 or 1.0
    tlx, tly, tll, tlr, tlg, tlh = -(78 + 14 * u) + sin(fc * 2.1) * trem, 22 - 4 * u, 10 + 18 * u,  0.48, 1.0, 0.95
    trx, try, trl, trr, trg, trh =  (78 + 14 * u) - sin(fc * 2.1) * trem, 22 - 4 * u, 10 + 18 * u, -0.48, 1.0, 0.95
    tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlZ = -ca * (52 * u), -sa * (44 * u), aim, 0.85 * u, 0.96 + 0.10 * u, zCh
    trWx, trWy, trRotW, trRotWMix, trScale, trZ = -ca * (52 * u), -sa * (44 * u), aim, 0.85 * u, 0.96 + 0.10 * u, zCh
    targetLean = -0.18 * u
    targetTwist = 0
    targetShrug = -7 * u
  elseif curSt == "CHARGING" then
    local aim = e.aimAngle or (e.charge and e.charge.angle) or 0
    local ca, sa = cos(aim), sin(aim)
    tlx, tly, tll, tlr, tlg, tlh = -26, 18, 10,  0.0, 1.0, 1.0
    trx, try, trl, trr, trg, trh =  26, 18, 10,  0.0, 1.0, 1.0
    tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlZ, tlTrail = ca * 68, sa * 68, aim, 1.0, 1.15, 1.0, 0.85
    trWx, trWy, trRotW, trRotWMix, trScale, trZ, trTrail = ca * 68, sa * 68, aim, 1.0, 1.15, 1.0, 0.85
    targetLean = 0.24
    targetTwist = 0
    targetShrug = 4
  elseif curSt == "WINDUP_SLAM_FOLLOWUP" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 22))
    local u = sin(wp * PI * 0.5)
    local rel = clamp01(wp / 0.60)
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    local atkRight = (-(e.impactHand or 1)) >= 0
    local atkSide = atkRight and 1 or -1
    -- Flank polar angle outside torso/hood for any aimAngle and facing = ±1
    local flankOff
    if atkRight then
      flankOff = (sa < -0.4) and (faceSign * (0.72 + 0.14 * u)) or (-faceSign * (0.58 + 0.16 * u))
    else
      flankOff = (sa > 0.4) and (-faceSign * (0.72 + 0.14 * u)) or (faceSign * (0.58 + 0.16 * u))
    end
    local armAng = aim + flankOff
    local armR = 100 + 20 * u
    local armWx = cos(armAng) * armR
    local armWy = sin(armAng) * (armR * 0.62)
    local armY = 10 - 10 * u
    local armLift = 10 + 22 * u
    if atkRight then
      trx, try, trl, trr, trg, trh = 0, armY, armLift, 0, 0.98, 1.0
      trWx, trWy, trRotW, trRotWMix, trScale, trZ = armWx, armWy, aim, 1.0, 1.08 + 0.16 * u, 1.0
      tlx, tly, tll, tlr, tlg, tlh = -atkSide * (14 + 62 * rel), 38 - 14 * rel, -12 + 22 * rel, -atkSide * 0.26, 0.85 - 0.30 * rel, 0.80 - 0.20 * rel
      tlWx, tlWy, tlScale, tlZ = ca * (82 * (1 - rel)), sa * (82 * (1 - rel)) - 36 * (1 - rel), 1.04 - 0.08 * rel, 1.0
    else
      tlx, tly, tll, tlr, tlg, tlh = 0, armY, armLift, 0, 0.98, 1.0
      tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlZ = armWx, armWy, aim, 1.0, 1.08 + 0.16 * u, 1.0
      trx, try, trl, trr, trg, trh = -atkSide * (14 + 62 * rel), 38 - 14 * rel, -12 + 22 * rel, -atkSide * 0.26, 0.85 - 0.30 * rel, 0.80 - 0.20 * rel
      trWx, trWy, trScale, trZ = ca * (82 * (1 - rel)), sa * (82 * (1 - rel)) - 36 * (1 - rel), 1.04 - 0.08 * rel, 1.0
    end
    targetLean = -0.20 * u
    targetTwist = -atkSide * 12 * u
    targetShrug = -8 * u
  elseif curSt == "WINDUP_CLAP" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 44))
    local u = sin(wp * PI * 0.5)
    local trem = (wp > 0.76) and (((wp - 0.76) / 0.24) * 2.2) or 0
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    tlx, tly, tll, tlr, tlg, tlh = -(94 + 42 * u) + sin(fc * 2.0) * trem, 16 - 6 * u, 12 + 14 * u, -0.22 - 0.24 * u, 0.08, 0.95
    trx, try, trl, trr, trg, trh =  (94 + 42 * u) - sin(fc * 2.0) * trem, 16 - 6 * u, 12 + 14 * u,  0.22 + 0.24 * u, 0.08, 0.95
    tlWx, tlWy, tlScale = ca * (22 * u), sa * (22 * u), 1.04 + 0.12 * u
    trWx, trWy, trScale = ca * (22 * u), sa * (22 * u), 1.04 + 0.12 * u
    targetLean = -0.16 * u
    targetTwist = 0
    targetShrug = -8 * u
  elseif curSt == "WINDUP_CATACLYSM" or curSt == "CHANNELING_CATACLYSM" then
    local isChan = (curSt == "CHANNELING_CATACLYSM")
    local u = isChan and 1.0 or sin(clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 52)) * PI * 0.5)
    local baseAng = e.cataclysmAngle or 0
    local angR = baseAng
    local angL = baseAng + ((e.cataclysmBeams == 3) and (TAU / 3) or PI)
    local beamR = 88 + (isChan and (sin(fc * 0.25) * 4) or (8 * u))
    local scCat = isChan and (1.14 + sin(fc * 0.28) * 0.04) or (1.0 + 0.14 * u)
    local mixCat = isChan and 1.0 or (0.30 + 0.70 * u)
    local trCat = isChan and 0.48 or 0
    tlx, tly, tll, tlr, tlg, tlh = 0, 6, 6, 0, 0.10, 1.0
    trx, try, trl, trr, trg, trh = 0, 6, 6, 0, 0.10, 1.0
    tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlZ, tlTrail = cos(angL) * beamR, sin(angL) * beamR, angL, mixCat, scCat, 1.0, trCat
    trWx, trWy, trRotW, trRotWMix, trScale, trZ, trTrail = cos(angR) * beamR, sin(angR) * beamR, angR, mixCat, scCat, 1.0, trCat
    targetLean = -0.10
    targetTwist = 0
    targetShrug = -9
  elseif curSt == "WINDUP_SWEEP" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 42))
    local u = sin(wp * PI * 0.5)
    local trem = (wp > 0.72) and (((wp - 0.72) / 0.28) * 2.4) or 0
    local jx, jy = sin(fc * 2.0) * trem, cos(fc * 2.4) * trem
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    local rightAtk = ((e.sweepHand or 1) >= 0)
    local atkSide = rightAtk and 1 or -1
    local dir = (e.sweepDir == -1) and -1 or 1
    local armAng = aim - dir * (SWEEP_WINDUP_OFFSET * (0.68 + 0.32 * u))
    local armR = 112 + 66 * u
    local armWx = cos(armAng) * armR + jx
    local armWy = sin(armAng) * armR - 14 + jy
    if rightAtk then
      trx, try, trl, trr, trg, trh = 0, 14, 18, 0, 0.76, 0.85 + 0.15 * u
      trWx, trWy, trRotW, trRotWMix, trScale, trZ = armWx, armWy, armAng + dir * 0.24, 0.45 + 0.55 * u, 1.0 + 0.25 * u, 1.0
      tlx, tly, tll, tlr, tlg, tlh = -atkSide * 80, 24, 6, -atkSide * 0.24, 0.58, 0.50
      tlWx, tlWy, tlScale, tlZ = -ca * 18, -sa * 14, 0.95, 1.0
    else
      tlx, tly, tll, tlr, tlg, tlh = 0, 14, 18, 0, 0.76, 0.85 + 0.15 * u
      tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlZ = armWx, armWy, armAng + dir * 0.24, 0.45 + 0.55 * u, 1.0 + 0.25 * u, 1.0
      trx, try, trl, trr, trg, trh = -atkSide * 80, 24, 6, -atkSide * 0.24, 0.58, 0.50
      trWx, trWy, trScale, trZ = -ca * 18, -sa * 14, 0.95, 1.0
    end
    targetLean = -0.18 * u
    targetTwist = -dir * faceSign * 12 * u
    targetShrug = -7 * u
  elseif curSt == "WINDUP_SLAM" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 44))
    local u = sin(wp * PI * 0.5)
    local trem = (wp > 0.78) and (((wp - 0.78) / 0.22) * 2.5) or 0
    local jx, jy = sin(fc * 1.9) * trem, cos(fc * 2.3) * trem
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    local atkRight = (-(e.impactHand or 1)) >= 0
    local atkSide = atkRight and 1 or -1
    -- Flank polar angle outside torso/hood for any aimAngle and facing = ±1
    local flankOff
    if atkRight then
      flankOff = (sa < -0.4) and (faceSign * (0.72 + 0.14 * u)) or (-faceSign * (0.58 + 0.16 * u))
    else
      flankOff = (sa > 0.4) and (-faceSign * (0.72 + 0.14 * u)) or (faceSign * (0.58 + 0.16 * u))
    end
    local armAng = aim + flankOff
    local armR = 96 + 18 * u
    local armWx = cos(armAng) * armR + jx * faceSign
    local armWy = sin(armAng) * (armR * 0.62) + jy
    local armY = 12 - 12 * u
    local armLift = 8 + 24 * u
    if atkRight then
      trx, try, trl, trr, trg, trh = 0, armY, armLift, 0, 0.96, 0.85 + 0.15 * u
      trWx, trWy, trRotW, trRotWMix, trScale, trZ = armWx, armWy, aim, 0.40 + 0.60 * u, 1.0 + 0.20 * u, 1.0
      tlx, tly, tll, tlr, tlg, tlh = -76, 26, 2, 0.22, 0.68, 0.55
      tlWx, tlWy, tlScale, tlZ = ca * 18, sa * 14, 0.96, 1.0
    else
      tlx, tly, tll, tlr, tlg, tlh = 0, armY, armLift, 0, 0.96, 0.85 + 0.15 * u
      tlWx, tlWy, tlRotW, tlRotWMix, tlScale, tlZ = armWx, armWy, aim, 0.40 + 0.60 * u, 1.0 + 0.20 * u, 1.0
      trx, try, trl, trr, trg, trh = 76, 26, 2, -0.22, 0.68, 0.55
      trWx, trWy, trScale, trZ = ca * 18, sa * 14, 0.96, 1.0
    end
    targetLean = -0.22 * u
    targetTwist = -atkSide * 10 * u
    targetShrug = -9 * u
  elseif curSt == "WINDUP_EPICENTER" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 46))
    local u = sin(wp * PI * 0.5)
    local trem = (wp > 0.75) and (((wp - 0.75) / 0.25) * 2.6) or 0
    local jx, jy = sin(fc * 2.1) * trem, cos(fc * 2.5) * trem
    tlx, tly, tll, tlr, tlg, tlh = -(86 - 38 * u) + jx, 22 - 34 * u + jy, 6 + 52 * u,  0.18 + 0.24 * u, 1.0, 0.85 + 0.15 * u
    trx, try, trl, trr, trg, trh =  (86 - 38 * u) - jx, 22 - 34 * u + jy, 6 + 52 * u, -(0.18 + 0.24 * u), 1.0, 0.85 + 0.15 * u
    tlScale, trScale = 1.0 + 0.22 * u, 1.0 + 0.22 * u
    targetLean = -0.18 * u
    targetTwist = 0
    targetShrug = -12 * u
  elseif curSt == "WINDUP_FISSURE" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 44))
    local u = sin(wp * PI * 0.5)
    local trem = (wp > 0.80) and (((wp - 0.80) / 0.20) * 2.2) or 0
    local jx, jy = sin(fc * 2.0) * trem, cos(fc * 2.4) * trem
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    tlx, tly, tll, tlr, tlg, tlh = -(68 - 32 * u) + jx, 24 + 12 * u + jy, 14 - 16 * u, 0, 0.78, 0.94
    trx, try, trl, trr, trg, trh =  (68 - 32 * u) - jx, 24 + 12 * u + jy, 14 - 16 * u, 0, 0.78, 0.94
    tlWx, tlWy, tlRotW, tlRotWMix, tlScale = ca * (48 * u), sa * (48 * u) - 10 * u, aim, 0.75 * u, 1.0 + 0.14 * u
    trWx, trWy, trRotW, trRotWMix, trScale = ca * (48 * u), sa * (48 * u) - 10 * u, aim, 0.75 * u, 1.0 + 0.14 * u
    targetLean = 0.14 * u
    targetTwist = 0
    targetShrug = 4 * u
  elseif curSt == "WINDUP_CROSS_FISSURE" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 44))
    local u = sin(wp * PI * 0.5)
    local aim = e.aimAngle or 0
    local ca, sa = cos(aim), sin(aim)
    tlx, tly, tll, tlr, tlg, tlh = -72 + 104 * u, 24 - 18 * u, 6 + 18 * u, -0.82 * u, 0.72, 0.95
    trx, try, trl, trr, trg, trh =  72 - 104 * u, 24 -  6 * u, 6 +  6 * u,  0.82 * u, 0.72, 0.95
    tlWx, tlWy, tlScale = ca * (22 * u), sa * (22 * u), 1.06 + 0.12 * u
    trWx, trWy, trScale = ca * (22 * u), sa * (22 * u), 1.06 + 0.12 * u
    targetLean = -0.14 * u
    targetTwist = 0
    targetShrug = -8 * u
  elseif curSt == "WINDUP_PILLARS" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 42))
    local u = sin(wp * PI * 0.5)
    local trem = (wp > 0.78) and (((wp - 0.78) / 0.22) * 2.2) or 0
    local jx, jy = sin(fc * 2.1) * trem, cos(fc * 2.5) * trem
    tlx, tly, tll, tlr, tlg, tlh = -(78 + 22 * u) + jx, 30 + 18 * u + jy, 2 - 14 * u, -0.28 * u, 0.35 + 0.40 * u, 0.92
    trx, try, trl, trr, trg, trh =  (78 + 22 * u) - jx, 30 + 18 * u + jy, 2 - 14 * u,  0.28 * u, 0.35 + 0.40 * u, 0.92
    tlScale, trScale = 1.04 + 0.08 * u, 1.04 + 0.08 * u
    targetLean = 0.18 * u
    targetTwist = 0
    targetShrug = 6 * u
  elseif curSt == "WINDUP_BARRAGE" then
    tlx, tly, tll, tlr, tlg, tlh = -96, 12, 22, -0.26, 0.08, 0.88
    trx, try, trl, trr, trg, trh =  96, 12, 22,  0.26, 0.08, 0.88
    targetLean = -0.12
    targetTwist = 0
    targetShrug = -8
  elseif curSt == "WINDUP_WHIRL" then
    local wp = clamp01(1 - (e.actionTimer or 0) / max(1, e.maxActionTimer or 40))
    local u = sin(wp * PI * 0.5)
    e.whirlHandAng = ((e.whirlHandAng or 0) - 0.24 * dt60) % TAU
    local angL = e.whirlHandAng
    local angR = angL + PI
    local rX = 96 + 22 * u
    local rY = 34 + 10 * u
    local sL, sR = sin(angL), sin(angR)
    tlx, tly, tll, tlr, tlg, tlh = cos(angL) * rX, 14 + sL * rY, 6, 0.22 * sL, 0.14, 0.94
    trx, try, trl, trr, trg, trh = cos(angR) * rX, 14 + sR * rY, 6, 0.22 * sR, 0.14, 0.94
    tlRotW, tlRotWMix, tlZ, tlScale, tlTrail = angL + PI * 0.5, 0.85 * u, sL, 1.0 + 0.14 * sL, 0.65 * u
    trRotW, trRotWMix, trZ, trScale, trTrail = angR + PI * 0.5, 0.85 * u, sR, 1.0 + 0.14 * sR, 0.65 * u
    targetLean = sL * 0.08
    targetTwist = cos(angL) * 7
    targetShrug = -4
  elseif curSt == "WINDUP_SALVO" or (isImpact and impSkill == "SALVO_FIRE") then
    local aim = (isImpact and impSkill == "SALVO_FIRE") and (e.impactAngle or e.aimAngle or 0) or (e.aimAngle or 0)
    if isImpact and impSkill == "SALVO_FIRE" and impEl >= 0.72 then
      local up = (impEl - 0.72) / 0.28
      tlx, tly, tll, tlr, tlg, tlh = -96, 16 - 14 * up, 12 + 30 * up, -0.26, 0.18, 1.0
      trx, try, trl, trr, trg, trh =  96, 16 - 14 * up, 12 + 30 * up,  0.26, 0.18, 1.0
      tlScale, trScale = 1.08 + 0.08 * up, 1.08 + 0.08 * up
      targetLean = -0.16
      targetTwist = 0
      targetShrug = -9
    else
      local ca, sa = cos(aim), sin(aim)
      local pa, pb = -sa, ca
      local shudder = sin(fc * 0.45) * 1.8
      local recL = e.salvoRecoilL or 0
      local recR = e.salvoRecoilR or 0
      local fwdL = 42 - recL
      local fwdR = 42 - recR
      tlx, tly, tll, tlr, tlg, tlh = 0, 14, 8 + shudder, 0, 0.35, 0.96
      trx, try, trl, trr, trg, trh = 0, 14, 8 - shudder, 0, 0.35, 0.96
      tlWx, tlWy = ca * fwdL - pa * 66, sa * fwdL - pb * 66
      trWx, trWy = ca * fwdR + pa * 66, sa * fwdR + pb * 66
      tlRotW, trRotW = aim, aim
      tlRotWMix, trRotWMix = 1.0, 1.0
      tlScale = 1.06 + (recL / 22) * 0.12
      trScale = 1.06 + (recR / 22) * 0.12
      tlTrail = (recL > 4) and 0.75 or 0
      trTrail = (recR > 4) and 0.75 or 0
      targetLean = 0.08
      targetTwist = 0
      targetShrug = -3
    end
  elseif curSt == "CHANNELING_SIPHON" then
    local ca, sa = cos(lookAng), sin(lookAng)
    local pa, pb = -sa, ca
    local pullWave = (1 - cos(fc * 0.15)) * 0.5
    local fwd = 112 - 58 * pullWave
    local flank = 64 - 22 * pullWave
    tlx, tly, tll, tlr, tlg, tlh = 0, 16, 8, 0, 0.20 + 0.70 * pullWave, 0.95
    trx, try, trl, trr, trg, trh = 0, 16, 8, 0, 0.20 + 0.70 * pullWave, 0.95
    tlWx, tlWy = ca * fwd - pa * flank, sa * fwd - pb * flank
    trWx, trWy = ca * fwd + pa * flank, sa * fwd + pb * flank
    tlRotW, trRotW = lookAng, lookAng
    tlRotWMix, trRotWMix = 0.95, 0.95
    tlScale = 1.06 + 0.08 * (1 - pullWave)
    trScale = tlScale
    tlTrail, trTrail = 0.52 * pullWave, 0.52 * pullWave
    targetLean = -0.14 * pullWave
    targetTwist = 0
    targetShrug = -6
  elseif curSt == "RECOVERY" then
    tlx, tly, tll, tlr, tlg, tlh = -86, 40, -16, -0.38, 0.48, 0.0
    trx, try, trl, trr, trg, trh =  86, 40, -16,  0.38, 0.48, 0.0
    targetLean = 0.18
    targetTwist = 0
    targetShrug = 9
  elseif curSt == "PILLAR_STAGGER" then
    tlx, tly, tll, tlr, tlg, tlh = -84, 38, -12, -0.35, 0.35, 0.15
    trx, try, trl, trr, trg, trh =  84, 38, -12,  0.35, 0.35, 0.15
    targetLean = 0.24
    targetTwist = 0
    targetShrug = 10
  end

  local rigSpeed
  if curSt == "SWEEPING_CLAW" then
    rigSpeed = min(1.0, 0.92 * dt60)
  elseif isImpact then
    rigSpeed = (impEl < 0.28) and min(1.0, 0.72 * dt60) or min(1.0, 0.42 * dt60)
  elseif curSt == "CHANNELING_CATACLYSM" or curSt == "WINDUP_WHIRL" or curSt == "WINDUP_SALVO" then
    rigSpeed = min(1.0, 0.55 * dt60)
  elseif curSt == "CHARGING" then
    rigSpeed = min(1.0, 0.34 * dt60)
  else
    rigSpeed = min(1.0, 0.20 * dt60)
  end
  gl.x              = (gl.x or -80) + (tlx - (gl.x or -80)) * rigSpeed
  gl.y              = (gl.y or 26)  + (tly - (gl.y or 26))  * rigSpeed
  gl.lift           = (gl.lift or 0) + (tll - (gl.lift or 0)) * rigSpeed
  gl.rot            = (gl.rot or 0.08) + (tlr - (gl.rot or 0.08)) * rigSpeed
  gl.grip           = (gl.grip or 0.18) + (tlg - (gl.grip or 0.18)) * rigSpeed
  gl.heat           = (gl.heat or 0.25) + (tlh - (gl.heat or 0.25)) * rigSpeed
  gl.worldOffX      = (gl.worldOffX or 0) + (tlWx - (gl.worldOffX or 0)) * rigSpeed
  gl.worldOffY      = (gl.worldOffY or 0) + (tlWy - (gl.worldOffY or 0)) * rigSpeed
  if tlRotW ~= nil then gl.rotWorld = tlRotW end
  gl.rotWorldMix    = (gl.rotWorldMix or 0) + (tlRotWMix - (gl.rotWorldMix or 0)) * rigSpeed
  if gl.rotWorldMix <= 0.002 and tlRotW == nil then gl.rotWorld = nil end
  gl.scale          = (gl.scale or 1.0) + (tlScale - (gl.scale or 1.0)) * rigSpeed
  gl.zDepth         = tlZ
  gl.trailIntensity = (gl.trailIntensity or 0) + (tlTrail - (gl.trailIntensity or 0)) * rigSpeed

  gr.x              = (gr.x or 80)  + (trx - (gr.x or 80))  * rigSpeed
  gr.y              = (gr.y or 26)  + (try - (gr.y or 26))  * rigSpeed
  gr.lift           = (gr.lift or 0) + (trl - (gr.lift or 0)) * rigSpeed
  gr.rot            = (gr.rot or -0.08) + (trr - (gr.rot or -0.08)) * rigSpeed
  gr.grip           = (gr.grip or 0.18) + (trg - (gr.grip or 0.18)) * rigSpeed
  gr.heat           = (gr.heat or 0.25) + (trh - (gr.heat or 0.25)) * rigSpeed
  gr.worldOffX      = (gr.worldOffX or 0) + (trWx - (gr.worldOffX or 0)) * rigSpeed
  gr.worldOffY      = (gr.worldOffY or 0) + (trWy - (gr.worldOffY or 0)) * rigSpeed
  if trRotW ~= nil then gr.rotWorld = trRotW end
  gr.rotWorldMix    = (gr.rotWorldMix or 0) + (trRotWMix - (gr.rotWorldMix or 0)) * rigSpeed
  if gr.rotWorldMix <= 0.002 and trRotW == nil then gr.rotWorld = nil end
  gr.scale          = (gr.scale or 1.0) + (trScale - (gr.scale or 1.0)) * rigSpeed
  gr.zDepth         = trZ
  gr.trailIntensity = (gr.trailIntensity or 0) + (trTrail - (gr.trailIntensity or 0)) * rigSpeed

  updateHandTrail(gl, e, true, dt60)
  updateHandTrail(gr, e, false, dt60)

  e.gauntletGrip = gl.grip
  e.gauntletLift = gl.lift

  local sqLerp = min(1.0, 0.16 * dt60)
  e.bodySquashX   = (e.bodySquashX or 1.0) + (1.0 - (e.bodySquashX or 1.0)) * sqLerp
  e.bodySquashY   = (e.bodySquashY or 1.0) + (1.0 - (e.bodySquashY or 1.0)) * sqLerp
  e.waistLean     = (e.waistLean or 0)     + (targetLean - (e.waistLean or 0)) * min(1.0, 0.15 * dt60)
  e.bodyLean      = e.waistLean
  e.waistTwistX   = (e.waistTwistX or 0)   + (targetTwist - (e.waistTwistX or 0)) * min(1.0, 0.16 * dt60)
  e.shoulderShrug = (e.shoulderShrug or 0) + (targetShrug - (e.shoulderShrug or 0)) * min(1.0, 0.14 * dt60)
  e.hipSway       = (e.hipSway or 0)       + (targetHipSway - (e.hipSway or 0)) * min(1.0, 0.12 * dt60)
  local targetHeadTilt = isVulnNow and 0.22 or (e.waistLean * 0.55)
  e.headTilt      = (e.headTilt or 0)      + (targetHeadTilt - (e.headTilt or 0)) * min(1.0, 0.11 * dt60)

  updateHandPoseMetadata(e, gl, gr, curSt, isImpact, impSkill, dt60, fc)
  updateSecondaryRig(e, curSt, isVulnNow, isWindupNow, isImpact, impSkill, dt60, fc)

  -- Phase 3 molten ground trail (visual only, capped at 8 entries)
  local trail = e.meltTrail
  if trail then
    for i = #trail, 1, -1 do
      trail[i].life = (trail[i].life or 0) - dt60
      if trail[i].life <= 0 then table.remove(trail, i) end
    end
  else
    trail = {}
    e.meltTrail = trail
  end
  if e.isPhase3 and (curSt == "CHASE" or curSt == "CHARGING") then
    e.meltTrailAcc = (e.meltTrailAcc or 0) + dt60
    if e.meltTrailAcc >= 14 then
      e.meltTrailAcc = e.meltTrailAcc - 14
      if #trail >= 8 then table.remove(trail, 1) end
      trail[#trail + 1] = { x = e.x, y = e.y + 42, r = 24, life = 78, maxLife = 78 }
    end
  end

  -- Delayed actions
  for i = #e.delayedActions, 1, -1 do
    local d = e.delayedActions[i]
    d.timer = d.timer - dt60
    if d.timer <= 0 then
      d.fn()
      table.remove(e.delayedActions, i)
    end
  end

  local activeOrbitals = updateOrbitalsAndVents(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if updatePillars(world, player, e, dt60, combat, bossHazards, audioMod, cam) then
    return
  end
  local ratio = e.hp / max(1, e.maxHp)

  -- Phase 2 (<60%) & Phase 3 (<25%) transitions
  if e.actionState ~= "SPAWN_INTRO" then
    if ratio < 0.60 and not e.hasTransitionedP2 and bossPhaseCinematic.isBossPhaseReady(e, 2) then
      e.hasTransitionedP2 = true
      e.isEnraged = true
      e.phase = 2
      e.speed = 1.70
      e.orbitalAngularVelocity = 0.026 * 1.35
      e.actionState = "OVERHEAT_TRANSITION"
      e.actionTimer = 55
      clearCombatLocks(e)
      e.isVulnerable = false
      cleanupOrbitals(e, world)
      spawnOrbitals(e, world, 4, 6200)
      if cam and cam.triggerShake then cam.triggerShake(18) end
      if audioMod and audioMod.play then audioMod.play("barbarian_roar"); audioMod.play("tombstone_slam") end
      combat.addHitParticles(world, e.x, e.y, "#e74c3c", 28)
      return
    elseif ratio < 0.25 and not e.isPhase3 and bossPhaseCinematic.isBossPhaseReady(e, 3) then
      e.isPhase3 = true
      e.phase = 3
      e.speed = 2.05
      e.cataclysmCooldown = 90
      if cam and cam.triggerShake then cam.triggerShake(15) end
      if audioMod and audioMod.play then audioMod.play("barbarian_roar") end
      combat.addDamageText(world, e.x, e.y - e.radius - 20, i18n.t("match.boss2.criticalFusion"), "#ff1744", true)
    end
  end

  local dx, dy = player.x - e.x, player.y - e.y
  local dist = max(1, sqrt(dx * dx + dy * dy))
  local st = e.actionState

  -- Exclusive Boss 2 Telluric Slag (MAGMA_SLAG) summoning in P2 & P3 (cap 2 in P2 / 3 in P3)
  if (e.hasTransitionedP2 or e.isPhase3)
    and st ~= "SPAWN_INTRO" and st ~= "OVERHEAT_TRANSITION"
    and st ~= "RECOVERY" and st ~= "PILLAR_STAGGER"
    and world and world.enemies then
    if not e.slagSummonUnlocked then
      e.slagSummonUnlocked = true
      e.slagSummonTimer = 120
    end
    e.slagSummonTimer = (e.slagSummonTimer or 540) - dt60
    if e.slagSummonTimer <= 0 then
      local maxSlags = e.isPhase3 and 3 or 2
      if countLiveMagmaSlags(world) < maxSlags then
        local spawner = require("src.entities.spawner")
        e.slagSpawnSeq = (e.slagSpawnSeq or 0) + 1
        local flankAng = atan2(dy, dx) + ((e.slagSpawnSeq % 2 == 0) and 1.15 or -1.15)
        local sx, sy = e.x + cos(flankAng) * 115, e.y + sin(flankAng) * 115
        spawner.spawnEnemy(world, { ENEMIES = {} }, "MAGMA_SLAG", sx, sy, {
          variant = ((e.slagSpawnSeq - 1) % 3) + 1,
          emergeTimer = 36,
          emergeDuration = 36,
        })
        if world.grid and world.grid.rebuild then world.grid:rebuild(world.enemies) end
        combat.addHitParticles(world, sx, sy, "#ff6b35", 14)
        combat.addHitParticles(world, sx, sy, "#475464", 8)
        if audioMod and audioMod.play then audioMod.play("fire_cast"); audioMod.play("altar_stone_thud") end
      end
      e.slagSummonTimer = e.isPhase3 and 420 or 540
    end
  end

  if st == "SPAWN_INTRO" then
    e.isTargetable = false
    e.introTimer = max(0, (e.introTimer or 0) - dt60)
    local introMax = max(1, e.introDuration or M.CONFIG.introDuration)
    local p = clamp01(1 - (e.introTimer / introMax))
    local ex, ey = e.x or 0, e.y or 0
    local fissureY = ey + abyssalMonolithIntro.FISSURE_Y
    local hasAudio = (audioMod ~= nil and audioMod.play ~= nil)
    local hasParticles = (combat ~= nil and combat.addHitParticles ~= nil)

    -- Ato 1 (0.00 -> 0.18): Rasgo tectônico inicial do centro para fora
    if not e.introBeatTear then
      e.introBeatTear = true
      e.hasStartedIntro = true
      if hasAudio then
        audioMod.play("altar_stone_thud", 0.90)
        audioMod.play("shatter", 0.72, { pitch = 0.78 })
      end
      if cam and cam.triggerShake then cam.triggerShake(4.5) end
      if hasParticles then
        combat.addHitParticles(world, ex, fissureY, "#475464", 8)
        combat.addHitParticles(world, ex, fissureY, "#f39c12", 5)
      end
    end
    if p < 0.18 then
      if cam and cam.triggerShake then cam.triggerShake(1.6 + 2.6 * (p / 0.18)) end
      e.introParticleAcc = (e.introParticleAcc or 0) + dt60
      if e.introParticleAcc >= 7 then
        e.introParticleAcc = e.introParticleAcc - 7
        if hasParticles then
          local sx = ex + (random() - 0.5) * (36 + 140 * (p / 0.18))
          combat.addHitParticles(world, sx, fissureY, "#475464", 2)
          combat.addHitParticles(world, sx, fissureY, "#ff8a2a", 1)
        end
      end
    end

    -- Ato 2 (0.275): Mão esquerda crava na borda da fenda
    if p >= 0.275 and not e.introBeatHandL then
      e.introBeatHandL = true
      e.hasEmergedSfx = true
      local lx, ly = abyssalMonolithIntro.getIntroHandWorldPos(e, true)
      if hasAudio then
        audioMod.play("tombstone_slam", 0.95)
        audioMod.play("altar_stone_thud", 0.85, { pitch = 0.88 })
      end
      if cam and cam.triggerShake then cam.triggerShake(11) end
      if hasParticles then
        combat.addHitParticles(world, lx, ly + 6, "#475464", 12)
        combat.addHitParticles(world, lx, ly + 6, "#f39c12", 8)
      end
      emitIntroLightFlash(lx, ly + 4, 125, 1.0, 0.62, 0.22, 0.62, 16)
    end

    -- Ato 3 (0.415 / 0.435): Ignição do olho diamante + mão direita crava no basalto
    if p >= 0.415 and not e.introBeatEye then
      e.introBeatEye = true
      if hasAudio then
        audioMod.play("retaliation_clang", 0.85, { pitch = 1.18 })
        audioMod.play("fire_cast", 0.78, { pitch = 1.12 })
      end
      emitIntroLightFlash(ex, ey + 48, 155, 1.0, 0.86, 0.42, 0.74, 18)
      if hasParticles then
        combat.addHitParticles(world, ex, ey + 48, "#ffd272", 6)
      end
    end
    if p >= 0.435 and not e.introBeatHandR then
      e.introBeatHandR = true
      local rx, ry = abyssalMonolithIntro.getIntroHandWorldPos(e, false)
      if hasAudio then
        audioMod.play("tombstone_slam", 1.0, { pitch = 0.92 })
        audioMod.play("shatter", 0.78, { pitch = 0.82 })
      end
      if cam and cam.triggerShake then cam.triggerShake(13) end
      if hasParticles then
        combat.addHitParticles(world, rx, ry + 6, "#475464", 14)
        combat.addHitParticles(world, rx, ry + 6, "#ff8a2a", 9)
      end
      emitIntroLightFlash(rx, ry + 4, 135, 1.0, 0.60, 0.20, 0.68, 18)
    end

    -- Ato 4 (0.50 -> 0.74): Içamento pesado, circuitos, banner (0.66) e rompimento total (0.70)
    if p >= 0.50 and not e.introBeatHoist1 then
      e.introBeatHoist1 = true
      if hasAudio then
        audioMod.play("hammer_slam", 0.90, { pitch = 0.78 })
        audioMod.play("altar_stone_thud", 0.95, { pitch = 0.82 })
      end
      if cam and cam.triggerShake then cam.triggerShake(8) end
      if hasParticles then
        combat.addHitParticles(world, ex, fissureY, "#475464", 10)
        combat.addHitParticles(world, ex, fissureY, "#ff8a2a", 8)
      end
    end
    if p >= 0.63 and not e.introBeatCircuit then
      e.introBeatCircuit = true
      if hasAudio then
        audioMod.play("hammer_slam", 0.85, { pitch = 0.88 })
        audioMod.play("fire_cast", 0.75, { pitch = 0.96 })
      end
      if cam and cam.triggerShake then cam.triggerShake(9.5) end
      emitIntroLightFlash(ex, ey + 24, 170, 1.0, 0.68, 0.24, 0.56, 16)
      if hasParticles then
        combat.addHitParticles(world, ex, fissureY, "#ffd272", 8)
      end
    end
    if p >= 0.66 and not e.introBeatTitle then
      e.introBeatTitle = true
      e.hasTriggeredTitle = true
      e.titleTimer = e.titleMaxTimer or 180
    end
    if p >= 0.70 and not e.introBeatBreakout then
      e.introBeatBreakout = true
      if hasAudio then
        audioMod.play("shatter", 0.85, { pitch = 0.84 })
        audioMod.play("altar_stone_thud", 0.95, { pitch = 0.90 })
      end
      if cam and cam.triggerShake then cam.triggerShake(11) end
      emitIntroLightFlash(ex, ey + 10, 210, 1.0, 0.74, 0.30, 0.66, 20)
      if hasParticles then
        combat.addHitParticles(world, ex, fissureY, "#475464", 12)
        combat.addHitParticles(world, ex, fissureY, "#f39c12", 12)
      end
    end
    if p >= 0.50 and p < 0.70 then
      if cam and cam.triggerShake then cam.triggerShake(2.2 + 3.8 * ((p - 0.50) / 0.20)) end
      e.introParticleAcc = (e.introParticleAcc or 0) + dt60
      if e.introParticleAcc >= 6 then
        e.introParticleAcc = e.introParticleAcc - 6
        if hasParticles then
          local sx = ex + (random() - 0.5) * 120
          combat.addHitParticles(world, sx, fissureY, "#475464", 2)
          combat.addHitParticles(world, sx, fissureY, "#f39c12", 2)
        end
      end
    end

    -- Ato 5 (0.74 -> 1.00): Abertura das 6 asas/Litocistos, rugido sísmico e cicatriz final
    if p >= 0.74 and not e.introBeatWings then
      e.introBeatWings = true
      if hasAudio then
        audioMod.play("forcefield")
        audioMod.play("fire_cast", 0.85)
      end
      if cam and cam.triggerShake then cam.triggerShake(7) end
      if hasParticles then
        combat.addHitParticles(world, ex, ey + 10, "#ffd272", 14)
      end
      emitIntroLightFlash(ex, ey, 200, 1.0, 0.78, 0.34, 0.58, 18)
    end
    if p >= 0.875 and not e.introBeatRoar then
      e.introBeatRoar = true
      e.hasRoared = true
      if hasAudio then
        audioMod.play("barbarian_roar")
        audioMod.play("boss")
      end
      if cam and cam.triggerShake then cam.triggerShake(24) end
      emitIntroLightFlash(ex, ey, 340, 1.0, 0.72, 0.28, 0.92, 28)
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, { x = ex, y = fissureY, radius = 24, maxRadius = 360, speed = 9.5, damage = 0, aspectY = 0.42, thickness = 3.2, color = "#e67e22", colorRgb = "230, 126, 34" })
      end
      if hasParticles then
        combat.addHitParticles(world, ex, ey, "#f39c12", 24)
        combat.addHitParticles(world, ex, fissureY, "#475464", 12)
      end
    end
    if p >= 0.94 and not e.introBeatCrater then
      e.introBeatCrater = true
      groundCracks.addGroundCrater(ex, fissureY, PI * 0.5, 86, 3, false, 0)
    end

    if e.introTimer <= 0 then
      syncIntroEndPoseToChase(e, fc)
      for i = 1, #e.orbitals do e.orbitals[i].isTargetable = true end
      e.isTargetable = true
      if e.pendingCollapse or activeOrbitals == 0 then
        e.pendingCollapse = false
        e.actionState = "RECOVERY"
        e.recoveryTimer = 115
        e.isVulnerable = true
        e.damageTakenMult = 1.35
        e.damageMitigation = 0
      else
        e.actionState = "CHASE"
        e.skillCooldown = 25
      end
      if hasAudio then audioMod.play("crit") end
    end
    return

  elseif st == "OVERHEAT_TRANSITION" then
    e.actionTimer = e.actionTimer - dt60
    if cam and cam.triggerShake then cam.triggerShake(3.2) end
    if e.actionTimer <= 0 then e.actionState = "CHASE"; e.skillCooldown = 20 end
    return

  elseif st == "RECOVERY" then
    e.isVulnerable = true
    e.recoveryTimer = e.recoveryTimer - dt60
    if e.recoveryTimer <= 0 then
      e.isVulnerable = false
      e.damageTakenMult = 1.0
      e.actionState = "CHASE"
      e.skillCooldown = e.isEnraged and 20 or 25
      if audioMod and audioMod.play then audioMod.play("boss") end
    end
    return

  elseif st == "PILLAR_STAGGER" then
    e.damageTakenMult = 1.25
    e.actionTimer = e.actionTimer - dt60
    if e.actionTimer <= 0 then
      e.damageTakenMult = 1.0
      e.actionState = "CHASE"
      e.skillCooldown = 18
      if audioMod and audioMod.play then audioMod.play("altar_stone_thud") end
    end
    return

  elseif st == "POST_ATTACK_RECOVERY" then
    e.actionTimer = e.actionTimer - dt60
    if e.actionTimer <= 0 then
      e.actionState = "CHASE"
      e.aimLocked = false
      local p = pIdx(e)
      e.skillCooldown = (e.lastUsedSkill == "TECTONIC_SLAM" or e.lastUsedSkill == "PORCELAIN_SWEEP") and ({ 28, 24, 20 })[p] or ({ 22, 18, 14 })[p]
    end
    return

  elseif st == "WINDUP_CHARGE" then
    if e.charge then
      local ch = e.charge
      local sx = ch.startX or ch.sx or e.x
      local sy = ch.startY or ch.sy or e.y
      local shiftX, shiftY = e.x - sx, e.y - sy
      if shiftX ~= 0 or shiftY ~= 0 then
        ch.startX = sx + shiftX; ch.startY = sy + shiftY
        ch.sx = ch.startX; ch.sy = ch.startY
        ch.endX = (ch.endX or ch.ex or sx) + shiftX
        ch.endY = (ch.endY or ch.ey or sy) + shiftY
        ch.ex = ch.endX; ch.ey = ch.endY
      end
    end
    e.actionTimer = e.actionTimer - dt60
    if e.actionTimer <= 0 then
      e.actionState = "CHARGING"
      e.chargeElapsed = 0
      if e.charge then e.charge.elapsed = 0 end
      if audioMod and audioMod.play then audioMod.play("flame_dash") end
      if cam and cam.triggerShake then cam.triggerShake(7) end
    end
    return

  elseif st == "SKID_TURN" then
    e.actionTimer = e.actionTimer - dt60
    local sx, sy = abyssalMonolithHands.getHandWorldPos(e, true, (e.floatBob or 0) + (e.bodyDropY or 0))
    combat.addHitParticles(world, sx, sy + 12, "#ffd272", 2)
    if e.actionTimer <= 0 then
      e.actionState = "CHARGING"
      e.chargeElapsed = 0
      if e.charge then e.charge.elapsed = 0 end
      if audioMod and audioMod.play then audioMod.play("flame_dash") end
      if cam and cam.triggerShake then cam.triggerShake(8) end
    end
    return

  elseif st == "CHARGING" and e.charge then
    local ch = e.charge
    local oldX, oldY = e.x, e.y
    e.chargeElapsed = min(ch.duration, (ch.elapsed or e.chargeElapsed or 0) + dt60)
    ch.elapsed = e.chargeElapsed
    local sx, sy = ch.startX or ch.sx, ch.startY or ch.sy
    local ex, ey = ch.endX or ch.ex, ch.endY or ch.ey
    local t = min(1, e.chargeElapsed / max(1, ch.duration))
    local prog = t * t * (3 - 2 * t)
    local nx, ny = sx + (ex - sx) * prog, sy + (ey - sy) * prog
    e.x, e.y = nx, ny
    local moveDx, moveDy = nx - oldX, ny - oldY
    if e.orbitals then
      for i = 1, #e.orbitals do
        local o = e.orbitals[i]
        if o and o.active then o.x = o.x + moveDx; o.y = o.y + moveDy end
      end
    end
    local cAng = ch.angle or e.aimAngle or 0
    combat.addHitParticles(world, e.x - cos(cAng) * 26, e.y - sin(cAng) * 26, "#e67e22", 2)
    local hitAlready = ch.hit or ch.hitDone
    if not hitAlready and dist <= 58 + (player.radius or 14) then
      ch.hit = true; ch.hitDone = true
      local dmg = ({ 64, 74, 84 })[pIdx(e)]
      bossHazards.applyHazardDamage(world, player, dmg, { source = "TECTONIC_CHARGE", attacker = e, bossIFrames = 30, audioMod = audioMod, cam = cam }, combat)
    end
    if t >= 1 then
      local p = pIdx(e)
      if (e.hasTransitionedP2 or e.isPhase3) and not e.isReCharge and dist >= 95 and dist <= 460 then
        local rAng = atan2(player.y - e.y, player.x - e.x)
        local rDist = min(340, dist + 35)
        local rSpd = ({ 9.5, 11.2, 13.0 })[p] + 1.2
        local rEndX, rEndY = e.x + cos(rAng) * rDist, e.y + sin(rAng) * rDist
        e.isReCharge = true
        e.aimAngle = rAng
        e.aimLocked = true
        e.facing = (cos(rAng) >= 0) and 1 or -1
        e.charge = {
          startX = e.x, startY = e.y, endX = rEndX, endY = rEndY,
          sx = e.x, sy = e.y, ex = rEndX, ey = rEndY,
          angle = rAng, elapsed = 0, duration = max(18, rDist / rSpd),
          hit = false, hitDone = false,
        }
        e.actionState = "SKID_TURN"
        e.actionTimer = e.isPhase3 and 20 or 24
        e.maxActionTimer = e.actionTimer
        combat.addHitParticles(world, e.x, e.y + 30, "#ffd272", 14)
        if cam and cam.triggerShake then cam.triggerShake(7) end
        if audioMod and audioMod.play then audioMod.play("retaliation_clang"); audioMod.play("altar_stone_thud") end
        return
      end
      e.charge = nil
      e.aimLocked = false
      e.isReCharge = false
      e.impactSkill = "CHARGE_STOP"
      e.impactTimer = 20
      e.impactMaxTimer = 20
      if e.gauntlets then
        seedHandTrail(e.gauntlets.left, e, true)
        seedHandTrail(e.gauntlets.right, e, false)
      end
      e.bodySquashX = 1.14
      e.bodySquashY = 0.86
      groundCracks.addGroundCrater(e.x, e.y + 34, e.aimAngle or 0, 80, 3, e.isPhase3, 0)
      bossHazards.addShockwave(world, {
        x = e.x, y = e.y + 18, radius = 20, maxRadius = 175, speed = 6.2,
        damage = ({ 46, 52, 58 })[p], knockback = 10, color = "#e67e22", colorRgb = "230, 126, 34",
      })
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = ({ 34, 28, 24 })[p]
      if cam and cam.triggerShake then cam.triggerShake(12) end
      if audioMod and audioMod.play then audioMod.play("hammer_slam"); audioMod.play("altar_stone_thud") end
    end
    return

  elseif st == "SWEEPING_CLAW" then
    e.actionTimer = e.actionTimer - dt60
    local p = pIdx(e)
    local dir = (e.sweepDir == -1) and -1 or 1
    local aim = e.aimAngle or 0
    local startA = e.sweepStartAng or (aim - dir * SWEEP_ARC_HALF)
    local endA = e.sweepEndAng or (aim + dir * SWEEP_ARC_HALF)
    local rawP = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 14)))
    local ease = rawP * (1.45 - 0.45 * rawP)
    local prevAng = e.sweepCurAng or startA
    local curAng = startA + (endA - startA) * ease
    e.sweepPrevAng = prevAng
    e.sweepCurAng = curAng
    e.sweepProgress = ease
    e.sweepSlashStartAng = startA
    e.sweepSlashEndAng = curAng
    e.sweepSlashDir = dir
    e.sweepSlashFade = 1.0

    local atkIsLeft = ((e.sweepHand or 1) < 0)
    local bobH = (e.isVulnerable and 0 or (e.floatBob or 0)) + (e.bodyDropY or 0)
    local hx, hy = abyssalMonolithHands.getHandWorldPos(e, atkIsLeft, bobH)
    combat.addHitParticles(world, hx, hy, "#ff6b35", 2)

    if not e.sweepHitDone and dist <= SWEEP_HIT_RADIUS then
      local relP = wrapAngleDiff(atan2(dy, dx) - aim) * dir
      local relPrev = (prevAng - aim) * dir
      local relCur = (curAng - aim) * dir
      if relP >= -SWEEP_ARC_HALF - 0.12 and relP <= SWEEP_ARC_HALF + 0.12
        and relP >= relPrev - 0.24 and relP <= relCur + 0.16 then
        e.sweepHitDone = true
        local dmg = e.sweepIsCombo and ({ 42, 48, 56 })[p] or ({ 52, 60, 68 })[p]
        bossHazards.applyHazardDamage(world, player, dmg, {
          source = "PORCELAIN_SWEEP", attacker = e, bossIFrames = 24, audioMod = audioMod, cam = cam
        }, combat)
        local d = max(1, dist)
        local tx, ty = -sin(curAng) * dir, cos(curAng) * dir
        player.x = player.x + (dx / d) * 18 + tx * 14
        player.y = player.y + (dy / d) * 18 + ty * 14
        combat.addHitParticles(world, player.x, player.y, "#ffd272", 14)
        if audioMod and audioMod.play then audioMod.play("blade_hit") end
      end
    end

    while (e.sweepFurrowIdx or 0) < 3 and ease >= SWEEP_FURROW_FRACS[(e.sweepFurrowIdx or 0) + 1] do
      e.sweepFurrowIdx = (e.sweepFurrowIdx or 0) + 1
      spawnSweepFurrowStep(world, e, e.sweepFurrowIdx, bossHazards, combat)
    end

    if e.actionTimer <= 0 then
      while (e.sweepFurrowIdx or 0) < 3 do
        e.sweepFurrowIdx = (e.sweepFurrowIdx or 0) + 1
        spawnSweepFurrowStep(world, e, e.sweepFurrowIdx, bossHazards, combat)
      end
      if (e.hasTransitionedP2 or e.isPhase3) and not e.sweepIsCombo and dist <= 295 then
        local cAim = atan2(dy, dx)
        local cHand = -(e.sweepHand or 1)
        local cDir = -(e.sweepDir or 1)
        e.sweepIsCombo = true
        e.sweepHand = cHand
        e.sweepDir = cDir
        e.aimAngle = cAim
        e.aimLocked = false
        e.facing = (cos(cAim) >= 0) and 1 or -1
        e.sweepStartAng = cAim - cDir * SWEEP_ARC_HALF
        e.sweepEndAng = cAim + cDir * SWEEP_ARC_HALF
        e.sweepCurAng = e.sweepStartAng
        e.sweepPrevAng = e.sweepStartAng
        e.sweepProgress = 0
        e.sweepHitDone = false
        e.sweepFurrowIdx = 0
        e.actionState = "WINDUP_SWEEP"
        e.actionTimer = 22
        e.maxActionTimer = 22
        e.windupMax = 22
        if audioMod and audioMod.play then audioMod.play("parry_slice") end
        return
      end
      e.sweepIsCombo = false
      e.impactSkill = "PORCELAIN_SWEEP"
      e.impactTimer = 12
      e.impactMaxTimer = 12
      e.impactAngle = endA
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = ({ 26, 22, 18 })[p]
    end
    return

  elseif st == "PROPAGATING_SURGE" then
    e.actionTimer = e.actionTimer - dt60
    if e.actionTimer <= 0 then
      local dmg = ({ 64, 74, 84 })[pIdx(e)]
      if dist >= 140 and dist <= 245 then
        bossHazards.applyHazardDamage(world, player, dmg, { source = "EPICENTER_S2", attacker = e, bossIFrames = 25, audioMod = audioMod, cam = cam }, combat)
      end
      if (e.hasTransitionedP2 or e.isPhase3) and e.pillars and #e.pillars > 0 then
        local pDmg = e.isPhase3 and 42 or 36
        for i = 1, #e.pillars do
          local pil = e.pillars[i]
          pil.resonateTimer = 0
          bossHazards.addShockwave(world, {
            x = pil.x, y = pil.y, radius = 24, maxRadius = 115, speed = 4.6,
            damage = pDmg, knockback = 8, color = "#f39c12", colorRgb = "243, 156, 18",
          })
          combat.addHitParticles(world, pil.x, pil.y, "#f39c12", 12)
        end
      end
      combat.addHitParticles(world, e.x, e.y, "#f39c12", 18)
      if audioMod and audioMod.play then audioMod.play("altar_stone_thud") end
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = ({ 24, 20, 16 })[pIdx(e)]
    end
    return

  elseif st == "CHANNELING_CATACLYSM" then
    e.damageTakenMult = 1.20
    e.actionTimer = e.actionTimer - dt60
    local nBeams = e.cataclysmBeams or 2
    local bLen = e.cataclysmLen or 460
    e.cataclysmAngle = (e.cataclysmAngle or 0) + (e.cataclysmDir or 1) * 0.017 * dt60
    local baseAng = e.cataclysmAngle
    local beamHalfW = 18 + (player.radius or 14) * 0.45
    local bDmg = ({ 54, 62, 72 })[pIdx(e)]
    for b = 0, nBeams - 1 do
      local ang = baseAng + b * (TAU / nBeams)
      local ca, sa = cos(ang), sin(ang)
      local proj = dx * ca + dy * sa
      local perp = abs(-dx * sa + dy * ca)
      if proj >= 36 and proj <= bLen and perp <= beamHalfW then
        bossHazards.applyHazardDamage(world, player, bDmg, {
          source = "CATACLYSM_CORE", attacker = e, bossIFrames = 26, audioMod = audioMod, cam = cam
        }, combat)
        if audioMod and audioMod.play then audioMod.play("fire_hit") end
      end
    end
    e.cataclysmMeteorTimer = (e.cataclysmMeteorTimer or 48) - dt60
    if e.cataclysmMeteorTimer <= 0 then
      e.cataclysmMeteorTimer = 48
      bossHazards.addTelegraph(world, {
        type = "FALLING_ROCK",
        x = player.x + (player.vx or 0) * 18,
        y = player.y + (player.vy or 0) * 18,
        radius = 42, timer = 46, maxTimer = 46, damage = 54, color = "#ff5e2b",
        spawnLavaPuddle = false,
      })
    end
    e.cataclysmSfxTimer = (e.cataclysmSfxTimer or 0) - dt60
    if e.cataclysmSfxTimer <= 0 then
      e.cataclysmSfxTimer = 60
      if audioMod and audioMod.play then audioMod.play("fire_cast") end
    end
    if cam and cam.triggerShake then cam.triggerShake(1.8) end
    if e.actionTimer <= 0 then
      e.damageTakenMult = 1.0
      e.cataclysmCooldown = 660
      if audioMod and audioMod.play then audioMod.play("shatter") end
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = 38
    end
    return

  elseif st == "CHANNELING_SIPHON" then
    e.actionTimer = e.actionTimer - dt60
    e.pullTimer = e.actionTimer
    local blockedPil = nil
    local pillars = e.pillars
    if pillars and #pillars > 0 and dist > 40 then
      local nx, ny = dx / dist, dy / dist
      for i = 1, #pillars do
        local pil = pillars[i]
        local px, py = pil.x - e.x, pil.y - e.y
        local proj = px * nx + py * ny
        if proj > 30 and proj < dist - 10 then
          local perp = abs(-px * ny + py * nx)
          if perp <= (pil.radius or 28) + 14 then
            blockedPil = pil
            break
          end
        end
      end
    end
    e.siphonBlockedByPillar = blockedPil
    if blockedPil then
      if (fc % 6) == 0 then
        combat.addHitParticles(world, blockedPil.x, blockedPil.y, "#ffd272", 2)
      end
    elseif dist > 45 and dist < 1500 then
      local p = pIdx(e)
      local nearPull = ({ 1.55, 1.75, 1.95 })[p]
      local farPull = ({ 0.95, 1.10, 1.25 })[p]
      local tFar = max(0, min(1, (dist - 240) / 280))
      local pull = nearPull + (farPull - nearPull) * tFar
      player.x = player.x - (dx / dist) * pull * dt60
      player.y = player.y - (dy / dist) * pull * dt60
    end
    if not blockedPil and dist < 95 then
      e.siphonHeatAcc = (e.siphonHeatAcc or 0) + dt60
      if e.siphonHeatAcc >= 15 then
        e.siphonHeatAcc = 0
        bossHazards.applyHazardDamage(world, player, ({ 12, 15, 18 })[pIdx(e)], { source = "MAGMA_SIPHON", attacker = e, bossIFrames = 12, audioMod = audioMod, cam = cam }, combat)
        if audioMod and audioMod.play then audioMod.play("fire_hit") end
      end
    end
    if e.actionTimer <= 0 then
      e.siphonBlockedByPillar = nil
      executeSkill(world, player, e, combat, bossHazards, audioMod, cam)
    end
    return

  elseif st:sub(1, 7) == "WINDUP_" then
    e.actionTimer = e.actionTimer - dt60
    local sk = e.currentSkill
    if sk == "TECTONIC_SLAM" and not e.aimLocked then
      local lockAt = ({ 24, 21, 18 })[pIdx(e)]
      if e.actionTimer <= lockAt then
        e.aimLocked = true
      else
        local targetAng = atan2(dy, dx)
        local diff = targetAng - (e.aimAngle or targetAng)
        while diff > PI do diff = diff - TAU end
        while diff < -PI do diff = diff + TAU end
        local maxRate = ({ 0.036, 0.044, 0.054 })[pIdx(e)] * dt60
        e.aimAngle = (e.aimAngle or targetAng) + max(-maxRate, min(maxRate, diff))
      end
    elseif sk == "PORCELAIN_SWEEP" and not e.aimLocked then
      local lockAt = e.sweepIsCombo and 10 or 14
      if e.actionTimer <= lockAt then
        e.aimLocked = true
      else
        local targetAng = atan2(dy, dx)
        local diff = wrapAngleDiff(targetAng - (e.aimAngle or targetAng))
        local maxRate = (e.sweepIsCombo and 0.085 or ({ 0.042, 0.050, 0.058 })[pIdx(e)]) * dt60
        e.aimAngle = (e.aimAngle or targetAng) + max(-maxRate, min(maxRate, diff))
        e.facing = (cos(e.aimAngle) >= 0) and 1 or -1
        local dir = (e.sweepDir == -1) and -1 or 1
        e.sweepStartAng = e.aimAngle - dir * SWEEP_ARC_HALF
        e.sweepEndAng = e.aimAngle + dir * SWEEP_ARC_HALF
      end
    elseif sk == "SLAM_FOLLOWUP" and not e.aimLocked then
      if e.actionTimer <= 10 then
        e.aimLocked = true
      else
        e.aimAngle = atan2(dy, dx)
        e.facing = (cos(e.aimAngle) >= 0) and 1 or -1
      end
    elseif sk == "SEISMIC_CLAP" and not e.aimLocked then
      if e.actionTimer <= 14 then
        e.aimLocked = true
      else
        e.aimAngle = atan2(dy, dx)
        e.facing = (cos(e.aimAngle) >= 0) and 1 or -1
      end
    elseif sk == "VOLCANIC_FISSURE" and e.actionTimer > 12 then
      e.aimAngle = atan2(dy, dx)
    elseif sk == "MOLTEN_SALVO" and e.actionTimer > 10 then
      e.aimAngle = atan2((player.y + (player.vy or 0) * 6) - e.y, (player.x + (player.vx or 0) * 6) - e.x)
    elseif sk == "TECTONIC_CROSS_SURGE" and e.actionTimer > 12 then
      e.crossTargetX, e.crossTargetY = player.x, player.y
      e.aimAngle = atan2(dy, dx)
    end
    if e.actionTimer <= 0 then
      executeSkill(world, player, e, combat, bossHazards, audioMod, cam)
    end
    return
  end

  -- CHASE
  e.isTargetable = true
  e.isVulnerable = false
  if dist < 135 then e.meleeContactTimer = (e.meleeContactTimer or 0) + dt60
  else e.meleeContactTimer = max(0, (e.meleeContactTimer or 0) - 1.5 * dt60) end

  local curSpd = (e.speed or 1.35) * (((e.slowTimer or 0) > 0) and 0.82 or 1.0)
  if dist > 75 then
    e.x = e.x + (dx / dist) * curSpd * dt60
    e.y = e.y + (dy / dist) * curSpd * dt60
  end
  if abs(dx) > 2 then e.facing = (dx >= 0) and 1 or -1 end

  e.skillCooldown = (e.skillCooldown or 25) - dt60 * (1 + 0.10 * activeOrbitals)
  if e.skillCooldown <= 0 then
    if dist >= 300 and (e.chargeCooldown or 0) <= 0 and not (e.isPhase3 and (e.cataclysmCooldown or 0) <= 0) then
      -- TECTONIC_CHARGE priority
      e.currentSkill = "TECTONIC_CHARGE"
      e.lastUsedSkill = "TECTONIC_CHARGE"
      e.chargeCooldown = 420
      e.isReCharge = false
      local p = pIdx(e)
      local leadX = (player.vx or 0) * 12
      local leadY = (player.vy or 0) * 12
      local leadScale = min(1, 60 / max(1, sqrt(leadX * leadX + leadY * leadY)))
      local cdx = player.x + leadX * leadScale - e.x
      local cdy = player.y + leadY * leadScale - e.y
      local ang = atan2(cdy, cdx)
      local cDist = min(620, sqrt(cdx * cdx + cdy * cdy))
      local cSpd = ({ 9.5, 11.2, 13.0 })[p]
      local endX, endY = e.x + cos(ang) * cDist, e.y + sin(ang) * cDist
      e.aimAngle = ang
      e.aimLocked = true
      e.facing = (cdx >= 0) and 1 or -1
      e.charge = {
        startX = e.x, startY = e.y, endX = endX, endY = endY,
        sx = e.x, sy = e.y, ex = endX, ey = endY,
        angle = ang, elapsed = 0, duration = max(24, cDist / cSpd),
        hit = false, hitDone = false,
      }
      e.actionState = "WINDUP_CHARGE"
      e.actionTimer = ({ 48, 44, 40 })[p]
      e.maxActionTimer = e.actionTimer
      e.chargeMaxWarn = e.actionTimer
      if audioMod and audioMod.play then audioMod.play("charge") end
      return
    end

    local sk = selectNextSkill(e, dist, player)
    e.currentSkill = sk
    e.lastUsedSkill = sk
    e.aimAngle = atan2(dy, dx)
    e.facing = cos(e.aimAngle) >= 0 and 1 or -1
    e.aimLocked = false
    local p = pIdx(e)
    local warn = ({ 46, 42, 38 })[p]
    if sk == "PORCELAIN_SWEEP" then warn = ({ 42, 38, 34 })[p]
    elseif sk == "EPICENTER_SURGE" then warn = ({ 48, 44, 38 })[p]
    elseif sk == "PLATE_WHIRL" then warn = ({ 40, 36, 32 })[p]
    elseif sk == "SEISMIC_CLAP" then warn = ({ 46, 44, 40 })[p]
    elseif sk == "MOLTEN_SALVO" then warn = ({ 44, 40, 36 })[p]
    elseif sk == "MAGMA_SIPHON" then warn = ({ 56, 52, 48 })[p]
    elseif sk == "CATACLYSM_CORE" then warn = 52
    elseif sk == "PILLAR_UPHEAVAL" then warn = ({ 42, 38, 34 })[p]
    end
    e.actionTimer = warn
    e.maxActionTimer = warn
    e.windupMax = warn
    if sk == "TECTONIC_SLAM" then e.actionState = "WINDUP_SLAM"
    elseif sk == "PORCELAIN_SWEEP" then
      local sHand = -(e.sweepHand or -1)
      local sDir = (sHand >= 0) and 1 or -1
      e.sweepHand = sHand
      e.sweepDir = sDir
      e.sweepIsCombo = false
      e.sweepHitDone = false
      e.sweepFurrowIdx = 0
      e.sweepProgress = 0
      e.sweepStartAng = e.aimAngle - sDir * SWEEP_ARC_HALF
      e.sweepEndAng = e.aimAngle + sDir * SWEEP_ARC_HALF
      e.sweepCurAng = e.sweepStartAng
      e.sweepPrevAng = e.sweepStartAng
      e.actionState = "WINDUP_SWEEP"
      if audioMod and audioMod.play then audioMod.play("charge") end
    elseif sk == "SLAM_FOLLOWUP" then e.actionState = "WINDUP_SLAM_FOLLOWUP"
    elseif sk == "EPICENTER_SURGE" then e.actionState = "WINDUP_EPICENTER"
    elseif sk == "PLATE_WHIRL" then e.actionState = "WINDUP_WHIRL"
    elseif sk == "SEISMIC_CLAP" then e.actionState = "WINDUP_CLAP"
    elseif sk == "VOLCANIC_FISSURE" then e.actionState = "WINDUP_FISSURE"
    elseif sk == "BASALT_BARRAGE" then e.actionState = "WINDUP_BARRAGE"
    elseif sk == "MOLTEN_SALVO" then e.actionState = "WINDUP_SALVO"
    elseif sk == "TECTONIC_CROSS_SURGE" then
      e.actionState = "WINDUP_CROSS_FISSURE"
      e.crossTargetX, e.crossTargetY = player.x, player.y
    elseif sk == "PILLAR_UPHEAVAL" then
      e.actionState = "WINDUP_PILLARS"
      e.pendingPillars = {}
      local existing = e.pillars or {}
      local maxNew = min(3 - #existing, (e.hasTransitionedP2 or e.isPhase3) and 3 or 2)
      local baseAng = e.aimAngle
      for k = 1, maxNew do
        local off = (maxNew == 3) and ((k == 1) and -0.85 or ((k == 2) and 0.15 or 0.95)) or ((k == 1) and -0.72 or 0.72)
        local pDist = (k == 2) and 205 or 175
        local px = e.x + cos(baseAng + off) * pDist
        local py = e.y + sin(baseAng + off) * pDist
        -- Avoid spawning on player or overlapping existing pillars
        local pdx, pdy = px - player.x, py - player.y
        local pd = sqrt(pdx * pdx + pdy * pdy)
        if pd < 42 then
          local angOut = (pd > 0.1) and atan2(pdy, pdx) or (baseAng + off)
          px = px + cos(angOut) * 55
          py = py + sin(angOut) * 55
        end
        local clear = true
        for ei = 1, #existing do
          local exP = existing[ei]
          if ((px - exP.x)^2 + (py - exP.y)^2) < (100 * 100) then clear = false; break end
        end
        for pi = 1, #e.pendingPillars do
          local ep = e.pendingPillars[pi]
          if ((px - ep.x)^2 + (py - ep.y)^2) < (100 * 100) then clear = false; break end
        end
        if clear then
          e.pendingPillars[#e.pendingPillars + 1] = { x = px, y = py }
        end
      end
      if #e.pendingPillars == 0 then
        e.actionState = "CHASE"
        e.skillCooldown = 10
      elseif audioMod and audioMod.play then
        audioMod.play("charge"); audioMod.play("altar_stone_thud")
      end
    elseif sk == "MAGMA_SIPHON" then
      e.actionState = "CHANNELING_SIPHON"
      e.pullTimer = warn
      e.pullMaxTimer = warn
      e.siphonHeatAcc = 0
      if audioMod and audioMod.play then audioMod.play("singularity") end
    elseif sk == "CATACLYSM_CORE" then
      e.actionState = "WINDUP_CATACLYSM"
      e.cataclysmAngle = e.aimAngle + 0.55
      e.cataclysmBeams = (ratio < 0.12) and 3 or 2
      e.cataclysmDir = (random() < 0.5) and 1 or -1
      e.cataclysmLen = 460
      if audioMod and audioMod.play then audioMod.play("barbarian_roar"); audioMod.play("singularity") end
      if cam and cam.triggerShake then cam.triggerShake(10) end
    end
  end
end

function M.draw(e, frameCount, world)
  return abyssalMonolithRenderer.draw(e, frameCount, world)
end

function M.runDeathPhase1UnitTest(worldMod, playerMod, spawner, cam, environment)
  local combat = require("src.systems.combat")
  local enemyLifecycle = require("src.systems.enemyLifecycle")
  local waves = require("src.systems.waves")
  local audioMod = package.loaded["src.core.audio"] or require("src.core.audio")
  assert(audioMod.hasSfx("monolith_chain_snap"), "Missing SFX monolith_chain_snap.wav")
  assert(audioMod.hasSfx("monolith_porcelain_crack"), "Missing SFX monolith_porcelain_crack.wav")
  assert(audioMod.hasSfx("monolith_collapse_seal"), "Missing SFX monolith_collapse_seal.wav")

  local prevEnvTheme = environment.getTheme()
  environment.setThemeImmediate("MONOLITH")
  local dw = worldMod.new({ arenaTheme = "MONOLITH", sandboxMode = true })
  dw.bossMode = true
  dw.bossIndex = 2
  dw.bossesDefeatedThisRun = {}
  local dp = { x = 220, y = 40, vx = 0, vy = 0, radius = 14, hp = 200, maxHp = 200, iFrames = 0, bossIFrames = 0, goldMultiplier = 1.0 }
  local db = spawner.spawnBoss(dw, dp, 2, nil, nil, combat)
  dw.currentBoss = db
  db.actionState = "CHASE"
  db.isTargetable = true
  db.x, db.y = 0, 0
  db.pillars = { { x = 120, y = 0, radius = 28 } }
  db.thermalVents = { { x = -90, y = 20, radius = 36 } }
  db.delayedActions = { { timer = 10, fn = function() error("delayedActions must be cleared on death") end } }
  dw.bossTelegraphs = {
    { type = "TECTONIC_SLAM", boss = db, x = 80, y = 0, timer = 30, maxTimer = 45 },
    { type = "FALLING_ROCK", x = 180, y = 20, radius = 42, timer = 40, maxTimer = 46 },
  }
  dw.enemyBullets = { { x = 30, y = 0, owner = db, isBoss = true, bossId = 2, life = 90 } }
  dw.bossProjectiles = { { type = "MONOLITH_ORB", owner = db, x = 50, y = 0, life = 90 } }
  dw.bossShockwaves = { { x = 0, y = 0, radius = 20, maxRadius = 200, speed = 5, damage = 40 } }
  spawner.spawnEnemy(dw, worldMod, "MAGMA_SLAG", 100, 10)
  dw.grid:rebuild(dw.enemies)
  environment.clearBloodSplats()

  local sfxCounts = {}
  local mockAudio = {
    play = function(name)
      sfxCounts[name] = (sfxCounts[name] or 0) + 1
    end,
  }

  combat.killEnemy(dw, dp, db, nil, nil)
  assert(db.hp == 0 and db.dead == false, "killEnemy must keep Boss 2 alive at hp=0 for DEATH_COLLAPSE")
  enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, mockAudio, cam)
  assert(db.actionState == "DEATH_COLLAPSE" and db.isTargetable == false and db.deathPoolsLaid == true,
    "Boss 2 must enter DEATH_COLLAPSE with deathPoolsLaid=true")
  assert(#dw.bossTelegraphs == 0 and #dw.enemyBullets == 0 and #dw.bossProjectiles == 0 and #dw.bossShockwaves == 0,
    "Boss 2 DEATH_COLLAPSE must clear telegraphs (incl. FALLING_ROCK), bullets, projectiles & damaging shockwaves")
  assert(#(db.pillars or {}) == 0 and #(db.thermalVents or {}) == 0 and #(db.delayedActions or {}) == 0,
    "Boss 2 DEATH_COLLAPSE must clear pillars, thermalVents & delayedActions")
  assert(dp.iFrames >= 90 and dp.bossIFrames >= 90, "Boss 2 DEATH_COLLAPSE must shield player")
  assert(#(db.deathLitocistos or {}) == 3, "Boss 2 must snapshot live Litocistos on death entry")
  assert(#dw.enemies == 1, "Living Litocistos and MAGMA_SLAG must be cleared on Boss 2 death entry")
  assert(M.canSkipDeath(db) == false, "Boss 2 death must not be skippable before min frames")

  -- Tick full 4-act sequence including 4f initial hitstop + 3f Act 3 impact hitstop (367 ticks max)
  for _ = 1, 35 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, mockAudio, cam) end
  assert(db.deathAct == 1 and db.deathBeatChainSnap == true and db.dead == false, "Boss 2 Act 1 must trigger chain snap")
  for _ = 1, 65 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, mockAudio, cam) end
  assert(db.deathAct == 2 and db.deathBeatHandsDrop == true and M.canSkipDeath(db) == true, "Boss 2 Act 2 must drop hands and allow skip")
  for _ = 1, 115 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, mockAudio, cam) end
  assert(db.deathAct == 3 and db.deathBeatReliquarySlam == true and db.dead == false, "Boss 2 Act 3 must trigger reliquary slam")
  local hasZeroDmgSw = false
  for _, sw in ipairs(dw.bossShockwaves or {}) do
    if (sw.damage or 0) == 0 and (sw.knockback or 0) == 0 then hasZeroDmgSw = true end
  end
  assert(hasZeroDmgSw == true, "Boss 2 Act 3 slam must emit decorative zero-damage shockwave")
  for _ = 1, 95 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, mockAudio, cam) end
  assert(db.deathAct == 4 and db.deathBeatSeal == true and db.dead == false, "Boss 2 Act 4 must trigger mineral seal")
  assert(db.deathMist ~= nil and db.deathMist.active == true and (db.deathMist.intensity or 0) > 0.25,
    "Boss 2 Act 4 must ramp deathMist intensity")
  groundCracks.addGroundCrater(40, 20, 0, 72, 2, false, 0)
  for _ = 1, 72 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, mockAudio, cam) end
  assert(db.deathBeatMistPeak == true and (db.deathMist.intensity or 0) >= 0.99,
    "Boss 2 mist must hit peak density before arena swap")
  for _ = 1, 88 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, mockAudio, cam) end
  assert(db.deathBeatFinalShut == true, "Boss 2 Act 4 must trigger final fissure shut beat")
  assert((sfxCounts["freeze"] or 0) >= 1, "Boss 2 mist peak must play thermal-frost cue")
  assert(db.deathArenaSwapped == true and dw.arenaTheme == "HIGHLANDS" and environment.getTheme() == "HIGHLANDS",
    "Boss 2 Act 4 must swap MONOLITH -> HIGHLANDS under mineral mist")
  assert(#(groundCracks.groundCraters or {}) == 0, "Boss 2 arena swap must clear basalt ground craters")
  assert(db.dead == true and db.actionState == "DEAD" and #dw.enemies == 0 and dw.bossesDefeatedThisRun[2] == true,
    "Boss 2 must complete DEATH_COLLAPSE cleanly and record defeat")
  assert(db.deathMist.active == false and (db.deathMist.intensity or 0) == 0,
    "Boss 2 deathMist must finish inactive at intensity 0")
  assert((sfxCounts["retaliation_clang"] or 0) >= 1 and (sfxCounts["monolith_chain_snap"] or 0) >= 1
    and (sfxCounts["monolith_porcelain_crack"] or 0) >= 2 and (sfxCounts["tombstone_slam"] or 0) >= 1
    and (sfxCounts["altar_stone_thud"] or 0) >= 2 and (sfxCounts["shatter"] or 0) >= 1
    and (sfxCounts["hammer_slam"] or 0) >= 1 and (sfxCounts["bell_toll"] or 0) >= 1
    and (sfxCounts["monolith_collapse_seal"] or 0) >= 1,
    "Boss 2 DEATH_COLLAPSE must play all curated SFX beats")
  assert((sfxCounts["death_nova"] or 0) == 0, "Boss 2 DEATH_COLLAPSE must suppress generic death_nova")
  assert(environment.getBloodSplatCount() == 0, "Boss 2 DEATH_COLLAPSE must suppress generic magma blood splats")

  waves.update(dw, worldMod, spawner, dp, 1.0, nil, cam)
  assert(dw.bossMode == false and dw.waitingForBossChest == true and #dw.chests >= 1,
    "waves.update must spawn Boss chest after Boss 2 DEATH_COLLAPSE")
  assert(dw.boss2RelicRemains == nil, "Boss 2 DEATH_COLLAPSE must not leave static boss2RelicRemains")
  assert(dw.boss2PostDeathMist ~= nil and dw.boss2PostDeathMist.x == db.deathAnchorX and dw.boss2PostDeathMist.y == db.deathAnchorY,
    "Boss 2 DEATH_COLLAPSE must record boss2PostDeathMist anchor coordinates")
  local chestDy = abs((dw.chests[1].y or 0) - (db.y + 56))
  local chestDx = abs((dw.chests[1].x or 0) - db.x)
  assert(chestDx < 64 and chestDy < 64,
    "Boss 2 chest must spawn centered on sealed scar anchor (+56y), got dx=" .. tostring(chestDx) .. " dy=" .. tostring(chestDy))
  assert(dw.activeBark ~= nil and dw.activeBark.eventType == "DEFEAT",
    "Boss 2 DEFEAT bark must fire after DEATH_COLLAPSE finishes")
  dw.bossesDefeated = 3
  dw.postScreenSlowMoTimer = 0
  waves.onBossChestCollected(dw, worldMod)
  assert(dw.arenaTheme == "HIGHLANDS" and environment.getTheme() == "HIGHLANDS",
    "Collecting Boss 2 chest must keep HIGHLANDS active without a redundant second transition")
  assert((dw.postScreenSlowMoTimer or 0) == 0,
    "waves.onBossChestCollected must not duplicate chestModal postScreenSlowMoTimer")

  -- Skip flow check (fresh instance)
  environment.setThemeImmediate("MONOLITH")
  local sw = worldMod.new({ arenaTheme = "MONOLITH", sandboxMode = true })
  sw.bossMode = true
  sw.bossIndex = 2
  sw.bossesDefeatedThisRun = {}
  local sb = spawner.spawnBoss(sw, dp, 2, nil, nil, combat)
  sw.currentBoss = sb
  sb.actionState = "CHASE"
  combat.killEnemy(sw, dp, sb, nil, nil)
  enemyLifecycle.updateAll(sw, worldMod, dp, 1.0, combat, mockAudio, cam)
  for _ = 1, 82 do enemyLifecycle.updateAll(sw, worldMod, dp, 1.0, combat, mockAudio, cam) end
  assert(M.canSkipDeath(sb) == true and M.skipDeathCollapse(sw, dp, sb, mockAudio, cam) == true,
    "Boss 2 skipDeathCollapse must succeed after DEATH_SKIP_MIN_FRAMES")
  assert(sb.deathArenaSwapped == true and sw.arenaTheme == "HIGHLANDS" and environment.getTheme() == "HIGHLANDS",
    "Boss 2 skipDeathCollapse must swap MONOLITH -> HIGHLANDS cleanly")
  for _ = 1, 20 do enemyLifecycle.updateAll(sw, worldMod, dp, 1.0, combat, mockAudio, cam) end
  assert(sb.dead == true and sb.actionState == "DEAD" and sb.deathMist.active == false
    and sw.bossesDefeatedThisRun[2] == true and sw.boss2RelicRemains == nil and sw.boss2PostDeathMist ~= nil,
    "Boss 2 skipDeathCollapse must finish within 20f with boss2PostDeathMist and no static relic")
  environment.setThemeImmediate(prevEnvTheme)

  -- Camera framing check (Desktop + Mobile, restore cam state)
  local snap = {
    x = cam.x, y = cam.y, zoom = cam.zoom, baseZoom = cam.baseZoom,
    viewW = cam.viewW, viewH = cam.viewH, camViewW = cam.camViewW, camViewH = cam.camViewH,
    isCinematic = cam.cinematic.isCinematic, returningToPlayer = cam.cinematic.returningToPlayer,
    letterboxProgress = cam.cinematic.letterboxProgress,
    panX = cam.cinematic.panX, panY = cam.cinematic.panY, bossZoom = cam.cinematic.bossZoom,
  }
  local cw = { currentBoss = { bossId = 2, x = 0, y = 0, actionState = "DEATH_COLLAPSE", deathProgress = 0.45, defeatProgress = 0.45 } }
  cam.updateDimensions(1280, 720)
  for _ = 1, 40 do cam.updateBossChoreography(1.0, cw, dp, nil) end
  local deskRatio = cam.zoom / cam.baseZoom
  assert(deskRatio >= 0.84 and deskRatio <= 1.12, "Boss 2 desktop death camera zoom must stay framed, got " .. tostring(deskRatio))
  cam.updateDimensions(390, 844)
  for _ = 1, 40 do cam.updateBossChoreography(1.0, cw, dp, nil) end
  local mobRatio = cam.zoom / cam.baseZoom
  assert(mobRatio >= 0.78 and mobRatio <= 1.06, "Boss 2 mobile death camera zoom must stay framed, got " .. tostring(mobRatio))

  cam.updateDimensions(snap.viewW, snap.viewH)
  cam.x, cam.y, cam.zoom, cam.baseZoom = snap.x, snap.y, snap.zoom, snap.baseZoom
  cam.camViewW, cam.camViewH = snap.camViewW, snap.camViewH
  cam.cinematic.isCinematic = snap.isCinematic
  cam.cinematic.returningToPlayer = snap.returningToPlayer
  cam.cinematic.letterboxProgress = snap.letterboxProgress
  cam.cinematic.panX, cam.cinematic.panY, cam.cinematic.bossZoom = snap.panX, snap.panY, snap.bossZoom
  environment.clearBloodSplats()
  local lsMod = package.loaded["src.render.lightingSystem"] or require("src.render.lightingSystem")
  local _, _, _, _, _, _, lInt1 = lsMod.getBoss2DeathLightParams({ x = 0, y = 0, deathProgress = 50 / 420, deathMaxTimer = 420 })
  local _, _, _, _, _, _, lIntSlam = lsMod.getBoss2DeathLightParams({ x = 0, y = 0, deathProgress = 198 / 420, deathMaxTimer = 420 })
  local _, _, _, _, _, _, lIntEnd = lsMod.getBoss2DeathLightParams({ x = 0, y = 0, deathProgress = 1.0, deathMaxTimer = 420 })
  assert(lInt1 > 0.65 and lIntSlam > 0.70 and lIntEnd == 0,
    "Boss 2 death light must peak in Act 1/slam and fade to 0 at p=1.0")
  assert(require("src.render.bosses.abyssalMonolithDeath").runZeroGcTest() == true, "Boss 2 death Zero-GC failed")
  return true
end

return M
