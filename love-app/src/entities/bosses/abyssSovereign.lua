-- Boss 4: Soberano do Abismo (src/entities/bosses/abyssSovereign/*)
-- Final Boss: 3 Phases (100% -> <=70% -> <=30%), Shrinking Abyss Arena (620->520->380),
-- Rift Anchors (65% mitigation + 180f stagger), 4 Arena Patterns, 12 Standard Skills, 9s Death Collapse.

local abyssArena = require("src.render.environment.abyssArena")
local bossPhaseCinematic = require("src.systems.bossPhaseCinematic")
local abyssSovereignRenderer = require("src.render.bosses.abyssSovereignRenderer")

local M = {}

local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local asin = math.asin
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil
local random = math.random
local PI = math.pi
local TAU = PI * 2
local SECTOR = PI / 3
local PREPARATION_SCALE = 0.30
local ECHO_SPEED = 1.5
local ECHO_RADIUS = 54 * sqrt(1.5)

local ARENA_SKILL_LABELS = {
  ECLIPSE_SECTORS = "Coroa do Eclipse",
  PARALLAX_CORRIDOR = "Corredor de Paralaxe",
  HORIZON_PULSE = "Maré do Horizonte",
  MEMORY_CONSTELLATION = "Constelação de Ecos",
}

local REST_BASE_ANGLES = {
  -PI * 0.50, -PI / 3, -PI / 6, 0.0, PI / 6, PI / 3,
   PI * 0.50,  PI * 2/3, PI * 5/6, PI, -PI * 5/6, -PI * 2/3,
}

local function initTentaclePhysics()
  local out = {}
  for l = 1, 12 do
    out[l] = {
      { angleOffset = 0, angVel = 0 },
      { angleOffset = 0, angVel = 0 },
      { angleOffset = 0, angVel = 0 },
      { angleOffset = 0, angVel = 0 },
    }
  end
  return out
end

local function updateTentaclePhysics(boss, dt)
  if boss.tentacleExtension ~= nil and boss.tentacleExtension <= 0.001 then
    if boss.tentaclePhysics then
      for l = 1, 12 do
        local limb = boss.tentaclePhysics[l]
        if limb then
          for s = 1, 4 do
            limb[s].angVel = 0
            limb[s].angleOffset = limb[s].angleOffset * 0.85
          end
        end
      end
    end
    return
  end
  if not boss.tentaclePhysics or #boss.tentaclePhysics < 12 then
    boss.tentaclePhysics = initTentaclePhysics()
  end
  if boss.prevX == nil then boss.prevX, boss.prevY = boss.x or 0, boss.y or 0 end
  local invDt = 1 / max(0.001, dt)
  local rawVx = ((boss.x or 0) - boss.prevX) * invDt
  local rawVy = ((boss.y or 0) - boss.prevY) * invDt
  boss.prevX, boss.prevY = boss.x or 0, boss.y or 0
  boss.smoothVx = (boss.smoothVx or 0) * 0.82 + rawVx * 0.18
  boss.smoothVy = (boss.smoothVy or 0) * 0.82 + rawVy * 0.18

  local isCyclone = (boss.actionState == "CYCLONE_CHARGE")
  local springK = isCyclone and 0.038 or 0.048
  local damping = isCyclone and 0.68 or 0.74
  local maxBend = isCyclone and 0.72 or 0.58

  for l = 1, 12 do
    local ba = REST_BASE_ANGLES[l]
    local velPerp = boss.smoothVx * (-sin(ba)) + boss.smoothVy * cos(ba)
    local limb = boss.tentaclePhysics[l]
    for s = 1, 4 do
      local seg = limb[s]
      local s0 = s - 1
      local dragTorque = -velPerp * (0.022 + s0 * 0.024)
      local parentAngle = (s == 1) and 0 or limb[s - 1].angleOffset
      local whipTorque = (parentAngle - seg.angleOffset) * 0.045
      local cycloneTorque = isCyclone and (-0.035 - s0 * 0.028) or 0
      local acc = -springK * seg.angleOffset - damping * seg.angVel + dragTorque + whipTorque + cycloneTorque
      seg.angVel = seg.angVel + acc * dt
      local nxt = seg.angleOffset + seg.angVel * dt
      if nxt > maxBend then nxt = maxBend elseif nxt < -maxBend then nxt = -maxBend end
      seg.angleOffset = nxt
    end
  end
end

local function recordConstellationMark(pattern, player)
  local r = ECHO_RADIUS
  local px = player and player.x or pattern.x
  local py = player and player.y or pattern.y
  local dx, dy = px - pattern.x, py - pattern.y
  local dist = sqrt(dx * dx + dy * dy)
  if dist < 0.001 then dist = 1 end
  local sc = min(1, max(0, (pattern.radius - r - 20) / dist))
  pattern.marks[#pattern.marks + 1] = { x = pattern.x + dx * sc, y = pattern.y + dy * sc, radius = r }
end

function M.beginArenaPattern(boss, player, forceSkill)
  local skill = forceSkill or boss.currentSkill or "ECLIPSE_SECTORS"
  local radius = min(boss.arenaRadius or 620, boss.targetArenaRadius or boss.arenaRadius or 620) - 8
  local cx = boss.arenaCenterX or boss.x or 0
  local cy = boss.arenaCenterY or boss.y or 0
  local px = player and player.x or (cx + 120)
  local py = player and player.y or cy
  local angle = atan2(py - cy, px - cx)
  local isEcho = (skill == "MEMORY_CONSTELLATION")
  local ph = boss.phase or 1
  local pattern = {
    skill = skill,
    x = cx,
    y = cy,
    radius = radius,
    angle = (skill == "ECLIPSE_SECTORS") and (angle - SECTOR * 0.5) or angle,
    step = 0,
    steps = isEcho and (ph == 3 and 5 or 4) or (ph == 3 and 3 or 2),
    warning = (isEcho and 66 or ceil(radius * 0.25 + 40)) * PREPARATION_SCALE / (isEcho and ECHO_SPEED or 1),
    elapsed = 0,
    visualTime = 0,
    active = false,
    activeDuration = 18 / (isEcho and ECHO_SPEED or 1),
    hit = false,
    halfWidth = max(100, radius * 0.24),
    innerRadius = max(100, radius * 0.22),
    splitRadius = radius * 0.60,
    marks = {},
    recording = isEcho,
    recordTimer = 0,
    recordInterval = 26 * PREPARATION_SCALE / (isEcho and ECHO_SPEED or 1),
    damage = floor((boss.dmg or boss.damage or 365) * (isEcho and 0.22 or 0.28) + 0.5),
  }
  boss.arenaPattern = pattern
  boss.singularityOrbs = {}
  boss.singularityPulseTimer = 285
  boss.orbSpawnTimer = 0
  if isEcho then recordConstellationMark(pattern, player) end
  return pattern
end

function M.cancelArenaPattern(boss)
  if boss then boss.arenaPattern = nil end
end

local function arenaPatternHits(pattern, player)
  if not pattern or not player then return false end
  local dx = (player.x or 0) - pattern.x
  local dy = (player.y or 0) - pattern.y
  local dist = sqrt(dx * dx + dy * dy)
  local body = player.radius or 14
  if dist > pattern.radius + body then return false end
  local sk = pattern.skill
  if sk == "ECLIPSE_SECTORS" then
    if dist + body < pattern.innerRadius then return false end
    local ang = ((atan2(dy, dx) - pattern.angle) % TAU + TAU) % TAU
    local margin = asin(min(1, body / max(dist, 1)))
    local loc = ang % (SECTOR * 2)
    return loc < SECTOR + margin or loc > SECTOR * 2 - margin
  elseif sk == "PARALLAX_CORRIDOR" then
    return abs(-dx * sin(pattern.angle) + dy * cos(pattern.angle)) + body > pattern.halfWidth
  elseif sk == "HORIZON_PULSE" then
    return (pattern.step % 2 == 0) and (dist + body > pattern.splitRadius) or (dist - body < pattern.splitRadius)
  elseif sk == "MEMORY_CONSTELLATION" then
    local m = pattern.marks[pattern.step + 1]
    if not m then return false end
    local mdx, mdy = (player.x or 0) - m.x, (player.y or 0) - m.y
    return sqrt(mdx * mdx + mdy * mdy) < m.radius + body
  end
  return false
end

function M.updateArenaPattern(boss, dt, player, onHit, onPulse)
  local p = boss and boss.arenaPattern
  if not p then return true end
  local st = boss.actionState
  if (boss.hp or 0) <= 0 or boss.isStaggered or (st ~= "WINDUP" and st ~= "CASTING" and st ~= "HOVER_CHASE") then
    M.cancelArenaPattern(boss)
    return true
  end
  p.visualTime = (p.visualTime or 0) + dt * (p.skill == "MEMORY_CONSTELLATION" and ECHO_SPEED or 1)
  if p.recording then
    p.recordTimer = (p.recordTimer or 0) + dt
    if p.recordTimer >= p.recordInterval then
      p.recordTimer = 0
      if #p.marks < p.steps then
        recordConstellationMark(p, player)
      else
        p.recording = false
        p.elapsed = 0
      end
    end
    return false
  end
  p.elapsed = (p.elapsed or 0) + dt
  if not p.active and p.elapsed >= p.warning then
    p.active = true
    p.elapsed = 0
    p.hit = false
    if onPulse then onPulse(p) end
  end
  if p.active then
    local protected = player and ((player.bossIFrames or 0) > 0 or (player.dashDuration or 0) > 0 or (player.ignisDashDuration or 0) > 0 or (player.invisTimer or 0) > 0)
    if not p.hit and not protected and arenaPatternHits(p, player) then
      p.hit = true
      if onHit then onHit(p.damage, ARENA_SKILL_LABELS[p.skill] or p.skill) end
    end
    if p.elapsed >= p.activeDuration then
      p.step = p.step + 1
      if p.step >= p.steps then
        M.cancelArenaPattern(boss)
        return true
      end
      p.active = false
      p.elapsed = 0
      if p.skill == "ECLIPSE_SECTORS" then p.angle = p.angle + SECTOR end
      if p.skill == "PARALLAX_CORRIDOR" then p.angle = p.angle + PI / 3 end
      if p.skill == "MEMORY_CONSTELLATION" then p.warning = 32 * PREPARATION_SCALE / ECHO_SPEED end
    end
  end
  return false
end

local function distToSeg(px, py, x1, y1, x2, y2)
  local vx, vy = x2 - x1, y2 - y1
  local wx, wy = px - x1, py - y1
  local len2 = vx * vx + vy * vy
  if len2 <= 0 then return sqrt(wx * wx + wy * wy) end
  local t = max(0, min(1, (wx * vx + wy * vy) / len2))
  local cx, cy = x1 + t * vx, y1 + t * vy
  return sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy))
end

M.CONFIG = {
  bossId = 4,
  name = "Soberano do Abismo",
  title = "SOBERANO DO ABISMO",
  subtitle = "OLHO DA SINGULARIDADE",
  hp = 340000,
  radius = 52,
  speed = 1.25,
  damage = 365,
  xp = 0,
  isFinalBoss = true,
  color = "#8e44ad",
  introDuration = 560,
}

local function buildShuffledDeck(phase, lastSkill)
  local pool = {
    "VOID_CRUCIFIX", "RELATIVISTIC_SALVO", "ABYSSAL_RIFTS", "DIMENSIONAL_CLEAVE",
    "ECLIPSE_SECTORS", "MEMORY_CONSTELLATION", "THRESHOLD_BEAMS", "INEXORABLE_HARVEST",
    "ABYSSAL_CYCLONE", "FOUR_COIL_SPIRAL"
  }
  if phase >= 2 then
    pool[#pool + 1] = "COSMIC_SUPERNOVA"; pool[#pool + 1] = "VOID_WARP"
    pool[#pool + 1] = "SINGULARITY_IMPLOSION"; pool[#pool + 1] = "PARALLAX_CORRIDOR"
    pool[#pool + 1] = "HORIZON_PULSE"
  end
  if phase >= 3 then
    pool[#pool + 1] = "ASTRAL_BARRAGE"
  end
  for i = #pool, 2, -1 do
    local j = random(1, i)
    pool[i], pool[j] = pool[j], pool[i]
  end
  if pool[1] == lastSkill and #pool >= 2 then
    pool[1], pool[2] = pool[2], pool[1]
  end
  return pool
end

local function spawnAnchors(e, world, hp)
  e.anchors = {}
  local isIntro = (e.actionState == "SPAWN_INTRO")
  local angles = { PI * 0.25, PI * 0.916, PI * 1.583 }
  for i = 1, 3 do
    local a = angles[i]
    local an = {
      id = (e.id or 4000) * 100 + i,
      baseType = "ANCHOR",
      type = "ANCHOR",
      isBossSubTarget = true,
      parentBoss = e,
      active = true,
      isTargetable = not isIntro,
      anchorAngle = a,
      x = e.arenaCenterX + cos(a) * 270,
      y = e.arenaCenterY + sin(a) * 270,
      vx = 0, vy = 0,
      radius = 32,
      hp = hp,
      maxHp = hp,
      color = e.phase == 2 and "#e84393" or "#a29bfe",
      facing = 1,
      hitFlash = 0,
      knockbackMult = 0,
      dead = false,
      xp = 0,
    }
    e.anchors[i] = an
    if world and world.enemies then
      world.enemies[#world.enemies + 1] = an
    end
  end
  if world and world.grid and world.enemies then
    world.grid:rebuild(world.enemies)
  end
end

local function cleanupAnchors(e)
  if not e.anchors then return end
  for i = 1, #e.anchors do
    if e.anchors[i] then
      e.anchors[i].active = false; e.anchors[i].dead = true; e.anchors[i].hp = 0
    end
  end
  e.anchors = {}
end

function M.init(e, world)
  e.bossId = 4
  e.name = M.CONFIG.name
  e.bannerTitle = M.CONFIG.title
  e.bannerSubtitle = M.CONFIG.subtitle
  e.isFinalBoss = true
  e.dmg = max(365, e.dmg or 365)
  e.actionState = "SPAWN_INTRO"
  e.introDuration = M.CONFIG.introDuration
  e.introTimer = M.CONFIG.introDuration
  e.isTargetable = false
  e.isVulnerable = false
  e.phase = 1
  e.hasTriggeredPhase2 = false
  e.hasTriggeredPhase3 = false
  e.cinematicCompletedPhase = 1
  e.transformationProgress = 0
  e.arenaCenterX = e.x
  e.arenaCenterY = e.y
  e.arenaRadius = 620
  e.targetArenaRadius = 620
  e.barrierContact = 0
  e.barrierContactAngle = 0
  e.lastBarrierSound = -999
  e.idleTimer = 21
  e.attackCooldown = 14
  e.hoverAngle = 0
  e.titleTimer = 0
  e.titleMaxTimer = 210
  e.damageMitigation = 0.65
  e.anchors = {}
  e.activeAnchorsCount = 3
  e.healingZones = {}
  e.healSpawnAcc = 0
  e.delayedActions = {}
  e.thresholdBeams = {}
  e.singularityOrbs = {}
  e.singularityPulseTimer = 285
  e.singularityOrbAcc = 0
  e.isSingularityChargingPulse = false
  e.singularityChargeRatio = 0
  e.activeAttacks = {}
  e.supernovaOrbs = {}
  e.spiralBlades = {}
  e.spiralRotAngle = 0
  e.spiralEjectTimer = 0
  e.cycloneAfterimages = {}
  e.cycloneSpinAngle = 0
  e.arenaPattern = nil
  e.harvestState = nil
  e.spiralState = nil
  e.defeatTimer = 540
  e.defeatMaxTimer = 540
  e.defeatProgress = 0
  e.beamAngle = 0
  e.beamDir = 1
  e.beamHasReversed = false
  e.inversionFlashTimer = 0
  e.staggerGauge = 0
  e.maxStaggerGauge = 100
  e.knockbackMult = 0
  e.deck = buildShuffledDeck(1, nil)
  e.limbPhase = 0
  e.eyeAperture = 1.0
  e.idleBlend = 0.0
  e.pupilX = 0
  e.pupilY = 0
  e.saccadeTimer = 80
  e.saccadeOffsetX = 0
  e.saccadeOffsetY = 0
  e.nictitatingTimer = 340
  e.nictitatingProgress = 0
  e.tentacleRetractProg = 0.0
  e.tentacleExtension = 1.0
  e.tentaclePhysics = initTentaclePhysics()
  e.horizonPulse = 0
  e.blinkTimer = 360

  if world then
    world.arenaBounds = { type = "circle", cx = e.arenaCenterX, cy = e.arenaCenterY, radius = 620 }
  end
  abyssArena.setState(e.arenaCenterX, e.arenaCenterY, 620, 1)
  spawnAnchors(e, world, 2200)
end

local function clampInsideArena(x, y, cx, cy, r)
  local dx, dy = x - cx, y - cy
  local d = sqrt(dx * dx + dy * dy)
  if d > r and d > 0.01 then return cx + (dx / d) * r, cy + (dy / d) * r end
  return x, y
end

local function triggerStabilityBreak(e, world, combat, audioMod, cam)
  e.actionState = "RECOVERY_STAGGER"
  e.stateTimer = 180
  e.isVulnerable = true
  e.isStaggered = true
  e.arenaPattern = nil
  e.harvestState = nil
  e.spiralState = nil
  local backlash = floor(e.maxHp * 0.05 + 0.5)
  e.hp = max(1, e.hp - backlash)
  e.hitFlash = 8
  combat.addDamageText(world, e.x, e.y - e.radius - 14, tostring(backlash), "#00cec9", true)
  if audioMod and audioMod.play then audioMod.play("shatter") end
  if cam and cam.triggerShake then cam.triggerShake(16) end
end

local function prepareNextAttack(world, player, e, audioMod)
  if not e.deck or #e.deck == 0 then e.deck = buildShuffledDeck(e.phase, e.lastUsedSkill) end
  local sk = table.remove(e.deck, 1)
  e.currentSkill = sk
  e.lastUsedSkill = sk
  local aim = atan2(player.y - e.y, player.x - e.x)
  e.aimAngle = aim
  local p = e.phase or 1

  -- Check 4 Arena Patterns
  if sk == "ECLIPSE_SECTORS" or sk == "PARALLAX_CORRIDOR" or sk == "HORIZON_PULSE" or sk == "MEMORY_CONSTELLATION" then
    local pat = M.beginArenaPattern(e, player, sk)
    e.actionState = "WINDUP"
    e.windupMax = pat.recording and (pat.recordInterval * pat.steps) or pat.warning
    e.stateTimer = e.windupMax
    e.attackCooldown = p == 3 and 12 or 18
    if audioMod and audioMod.play then audioMod.play("singularity") end
    return
  end

  if sk == "VOID_WARP" then
    e.actionState = "WARP_AIM"
    e.stateTimer = 42
    e.windupTimer = 42
    e.windupMax = 42
    e.warpStartX, e.warpStartY = e.x, e.y
    e.warpTelegraphRadius = 150
    e.warpLanded = false
    e.warpImpactTimer = 0
    e.warpX, e.warpY = clampInsideArena(player.x + (random() - 0.5) * 40, player.y + (random() - 0.5) * 40, e.arenaCenterX, e.arenaCenterY, e.arenaRadius - e.radius - 35)
    e.warpTargetX, e.warpTargetY = e.warpX, e.warpY
    if audioMod and audioMod.play then audioMod.play("warp") end
    return
  end

  e.actionState = "WINDUP"
  local warnMap = {
    VOID_CRUCIFIX = ({ 64, 50, 42 })[p], RELATIVISTIC_SALVO = (p == 3 and 34 or 46),
    ABYSSAL_RIFTS = 44, DIMENSIONAL_CLEAVE = (p == 3 and 40 or 48), COSMIC_SUPERNOVA = 58,
    SINGULARITY_IMPLOSION = 101, ASTRAL_BARRAGE = 38, THRESHOLD_BEAMS = 44,
    INEXORABLE_HARVEST = 44, ABYSSAL_CYCLONE = 38, FOUR_COIL_SPIRAL = 44
  }
  e.stateTimer = warnMap[sk] or 44
  e.windupTimer = e.stateTimer
  e.windupMax = e.stateTimer
  if sk == "VOID_CRUCIFIX" then
    e.beamAngle = aim; e.beamDir = (random() < 0.5) and 1 or -1; e.beamHasReversed = false; e.inversionFlashTimer = 0
  elseif sk == "DIMENSIONAL_CLEAVE" then
    e.cleaveAngle = aim; e.cleaveLocked = false
  elseif sk == "COSMIC_SUPERNOVA" then
    e.supernovaDangerRadius = 220
    e.supernovaOrbs = {}
    for o = 0, 5 do
      e.supernovaOrbs[o + 1] = { baseAngle = o * TAU / 6, dist = 220 }
    end
  elseif sk == "SINGULARITY_IMPLOSION" then
    e.implosionX, e.implosionY = player.x, player.y
    e.implosionMaxRadius = 175; e.implosionRadius = 175
    e.implosionLocked = false; e.implosionReleased = false; e.implosionSnapRing = 0
  elseif sk == "RELATIVISTIC_SALVO" then
    e.salvoSpiralAngle = aim
  elseif sk == "ABYSSAL_CYCLONE" then
    e.cycloneAngle = aim
  elseif sk == "FOUR_COIL_SPIRAL" then
    e.spiralBaseAngle = aim
  end
  if audioMod and audioMod.play then audioMod.play("charge") end
end

local function executeCast(world, player, e, combat, bossHazards, audioMod, cam)
  local baseDmg = max(365, e.dmg or 365)
  local p = e.phase or 1
  local sk = e.currentSkill
  local aim = e.aimAngle or atan2(player.y - e.y, player.x - e.x)

  if sk == "VOID_CRUCIFIX" then
    e.actionState = "CASTING"
    e.stateTimer = ({ 125, 145, 170 })[p]
    e.castMax = e.stateTimer
    e.beamAngle = e.beamAngle or aim; e.beamHasReversed = false; e.beamDir = e.beamDir or 1
    e.crucifixAngle = e.beamAngle; e.crucifixReversed = false; e.crucifixDir = e.beamDir
    e.inversionFlashTimer = 0
    if audioMod and audioMod.play then audioMod.play("boss") end
  elseif sk == "RELATIVISTIC_SALVO" then
    e.actionState = "CASTING"
    e.stateTimer = (p == 3) and 120 or 95
    e.salvoAcc = 0
    if audioMod and audioMod.play then audioMod.play("shoot") end
  elseif sk == "ABYSSAL_RIFTS" then
    local cnt = 4 + p
    for k = 0, cnt - 1 do
      e.delayedActions[#e.delayedActions + 1] = {
        timer = k * 9,
        fn = function()
          local tx, ty = clampInsideArena(player.x + (player.vx or 0) * (8 + k * 2), player.y + (player.vy or 0) * (8 + k * 2), e.arenaCenterX, e.arenaCenterY, e.arenaRadius - 32)
          bossHazards.addTelegraph(world, {
            type = "ABYSSAL_VOID_RIFT", x = tx, y = ty, radius = 52, timer = 32, maxTimer = 32,
            damage = floor(baseDmg * 0.36 + 0.5), color = "#00cec9"
          })
          if audioMod and audioMod.play then audioMod.play("warp") end
        end
      }
    end
    e.actionState = "IDLE"; e.idleTimer = 14
  elseif sk == "DIMENSIONAL_CLEAVE" then
    local baseAng = e.cleaveAngle or aim
    local rays = (p == 3) and { baseAng, baseAng - 0.28, baseAng + 0.28 } or { baseAng }
    e.activeAttacks = e.activeAttacks or {}
    e.activeAttacks[#e.activeAttacks + 1] = {
      type = "DIMENSIONAL_SLASH", angles = rays, length = 1500,
      width = (p == 3) and 70 or 108, sideWidth = 46,
      damage = floor(baseDmg * 0.44 + 0.5), timer = 28, maxTimer = 28,
    }
    for idx, a in ipairs(rays) do
      bossHazards.addTelegraph(world, {
        type = "DIMENSIONAL_CLEAVE", x = e.x, y = e.y, angle = a, length = 1500,
        width = (p == 3 and idx > 1) and 46 or (p == 3 and 70 or 108),
        timer = 14, maxTimer = 14, damage = floor(baseDmg * 0.44 + 0.5),
        boss = e, followBoss = true
      })
    end
    if audioMod and audioMod.play then audioMod.play("warp") end
    if cam and cam.triggerShake then cam.triggerShake(18) end
    e.actionState = "IDLE"; e.idleTimer = 14
  elseif sk == "COSMIC_SUPERNOVA" then
    e.activeAttacks = e.activeAttacks or {}
    e.activeAttacks[#e.activeAttacks + 1] = { type = "SUPERNOVA_FLASH", x = e.x, y = e.y, maxR = 220, timer = 28, maxTimer = 28, followBoss = true }
    e.supernovaOrbs = {}
    bossHazards.addShockwave(world, { x = e.x, y = e.y, radius = 16, maxRadius = 220, speed = 5.8, damage = floor(baseDmg * 0.40 + 0.5), spawnGrace = 3, color = "#e84393", colorRgb = "232, 67, 147" })
    if (player.x - e.x)^2 + (player.y - e.y)^2 <= (220 * 0.65 + (player.radius or 14))^2 then
      bossHazards.applyHazardDamage(world, player, floor(baseDmg * 0.38 + 0.5), { source = "SUPERNOVA", attacker = e, bossIFrames = 24, audioMod = audioMod, cam = cam }, combat)
    end
    for k = 0, 5 do
      local a = aim + k * (TAU / 6)
      local spd = (k == 0) and 6.8 or 5.6
      world.enemyBullets[#world.enemyBullets + 1] = {
        x = e.x, y = e.y, vx = cos(a) * spd, vy = sin(a) * spd, angle = a,
        radius = (k == 0) and 8 or 6, dmg = floor(baseDmg * ((k == 0) and 0.32 or 0.22) + 0.5),
        life = 130, color = "#e84393", kind = "COSMIC_BOLT", isBoss = true, bossId = 4, owner = e
      }
    end
    if audioMod and audioMod.play then audioMod.play("singularity") end
    e.actionState = "IDLE"; e.idleTimer = 14
  elseif sk == "SINGULARITY_IMPLOSION" then
    local ix, iy = e.implosionX or e.x, e.implosionY or e.y
    e.activeAttacks = e.activeAttacks or {}
    e.activeAttacks[#e.activeAttacks + 1] = { type = "VOID_IMPLOSION_CORE", x = ix, y = iy, radius = 175, timer = 24, maxTimer = 24 }
    bossHazards.addShockwave(world, { x = ix, y = iy, radius = 18, maxRadius = 265, speed = 8.5, damage = 0, knockback = 6.0, color = "#00cec9" })
    if (player.x - ix)^2 + (player.y - iy)^2 <= (175 + (player.radius or 14))^2 then
      bossHazards.applyHazardDamage(world, player, floor(baseDmg * 0.46 + 0.5), { source = "IMPLOSION", attacker = e, bossIFrames = 30, audioMod = audioMod, cam = cam }, combat)
    end
    if audioMod and audioMod.play then audioMod.play("singularity") end
    if cam and cam.triggerShake then cam.triggerShake(20) end
    e.actionState = "IDLE"; e.idleTimer = 14
  elseif sk == "ASTRAL_BARRAGE" then
    for m = 0, 6 do
      e.delayedActions[#e.delayedActions + 1] = {
        timer = m * 10,
        fn = function()
          local tx, ty = (m == 0) and player.x or (player.x + (random() - 0.5) * 180), (m == 0) and player.y or (player.y + (random() - 0.5) * 180)
          tx, ty = clampInsideArena(tx, ty, e.arenaCenterX, e.arenaCenterY, e.arenaRadius - 30)
          bossHazards.addTelegraph(world, { type = "ASTRAL_METEOR_SEAL", x = tx, y = ty, radius = 65, timer = 36, maxTimer = 36, damage = floor(baseDmg * 0.36 + 0.5) })
          e.delayedActions[#e.delayedActions + 1] = {
            timer = 18,
            fn = function()
              if (e.hp or 0) <= 0 then return end
              e.activeAttacks = e.activeAttacks or {}
              e.activeAttacks[#e.activeAttacks + 1] = {
                type = "FALLING_ASTRAL_METEOR", startX = tx + (random() - 0.5) * 80, startY = ty - 480,
                targetX = tx, targetY = ty, timer = 18, maxTimer = 18,
              }
            end
          }
        end
      }
    end
    e.actionState = "IDLE"; e.idleTimer = 16
  elseif sk == "THRESHOLD_BEAMS" then
    local fan = 2 + p
    local pCol = (p == 3) and "#00cec9" or (p == 2 and "#e84393" or "#8e44ad")
    local gCol = (p == 3) and "#81ecec" or (p == 2 and "#ff7675" or "#a29bfe")
    for k = 1, fan do
      local a = aim + (k - (fan + 1) * 0.5) * 0.24
      e.thresholdBeams[#e.thresholdBeams + 1] = {
        x = e.x + cos(a) * (e.radius or 40), y = e.y + sin(a) * (e.radius or 40),
        vx = cos(a) * 4.625, vy = sin(a) * 4.625, speed = 4.625, radius = 11,
        bounces = 0, bouncesLeft = (p == 3) and 5 or 4, maxBounces = (p == 3) and 5 or 4,
        life = 540, dmg = floor(baseDmg * 0.30 + 0.5), trail = {},
        color = pCol, glowColor = gCol, phase = p,
      }
    end
    if audioMod and audioMod.play then audioMod.play("warp") end
    e.actionState = "IDLE"; e.idleTimer = 12
  elseif sk == "INEXORABLE_HARVEST" then
    local n = 4 + p
    local ar = e.arenaRadius or 620
    local tileSize = (ar * 2) / n
    local warnD = ({ 72, 60, 48 })[p]
    local pCol = (p == 3) and "#00cec9" or (p == 2 and "#e84393" or "#8e44ad")
    local tiles = {}
    for gx = 0, n - 1 do
      for gy = 0, n - 1 do
        local left = e.arenaCenterX - ar + gx * tileSize
        local top = e.arenaCenterY - ar + gy * tileSize
        local cx, cy = left + tileSize * 0.5, top + tileSize * 0.5
        if sqrt((cx - e.arenaCenterX)^2 + (cy - e.arenaCenterY)^2) <= ar - 12 then
          local safeP = (abs(player.x - cx) <= tileSize * 0.55 and abs(player.y - cy) <= tileSize * 0.55)
          local isWarn = (not safeP) and (random() < 0.40)
          tiles[#tiles + 1] = {
            x = left, y = top, cx = cx, cy = cy, size = tileSize,
            state = isWarn and "WARNING" or "IDLE",
            stateTimer = isWarn and warnD or 0, maxTimer = warnD, hitPlayer = false,
          }
        end
      end
    end
    e.harvestState = {
      wavesLeft = p + 2, gridN = n, phase = "WARN", timer = warnD,
      tiles = tiles, color = pCol, warningDuration = warnD, activeDuration = 20, miasmaDuration = 65,
      damage = floor(baseDmg * 0.32 + 0.5),
    }
    e.actionState = "IDLE"; e.idleTimer = 18
  elseif sk == "ABYSSAL_CYCLONE" then
    e.actionState = "CYCLONE_CHARGE"
    e.stateTimer = 130
    e.cycloneSpinAngle = 0
    e.cycloneAfterimages = {}
    e.cycloneHitCd = 0
    if audioMod and audioMod.play then audioMod.play("boss") end
  elseif sk == "FOUR_COIL_SPIRAL" then
    e.actionState = "CASTING"
    e.stateTimer = 180
    e.spiralAcc = 0; e.spiralRot = 0
    if audioMod and audioMod.play then audioMod.play("singularity") end
  end
end

function M.update(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if not e then return end
  local baseDmg = max(365, e.dmg or 365)

  -- Death Collapse (4 acts over 540f -> sets victoryOverlay!)
  if e.hp <= 0 and e.actionState ~= "DEATH_COLLAPSE" then
    e.actionState = "DEATH_COLLAPSE"
    e.defeatTimer = e.defeatMaxTimer or 540
    e.isTargetable = false
    cleanupAnchors(e)
    player.iFrames = 999999
    e.arenaPattern = nil; e.harvestState = nil
    if audioMod and audioMod.play then audioMod.play("shatter") end
    if cam and cam.triggerShake then cam.triggerShake(26) end
    return
  elseif e.actionState == "DEATH_COLLAPSE" then
    e.defeatTimer = max(0, (e.defeatTimer or 540) - dt60)
    local p = 1 - (e.defeatTimer / max(1, e.defeatMaxTimer or 540))
    e.defeatProgress = p
    updateTentaclePhysics(e, dt60)
    if p >= 0.55 and not e.victoryBlastDone then
      e.victoryBlastDone = true
      if audioMod and audioMod.play then audioMod.play("victory") end
      if cam and cam.triggerShake then cam.triggerShake(30) end
      bossHazards.addShockwave(world, { x = e.x, y = e.y, radius = 20, maxRadius = 1000, speed = 20, damage = 0, color = "#f1c40f" })
    end
    if e.defeatTimer <= 0 then
      e.dead = true
      world.victoryOverlay = true
      world.isVictory = true
    end
    return
  end

  e.limbPhase = (e.limbPhase or 0) + 0.08 * dt60
  e.horizonPulse = sin((world.frameCount or 0) * 0.08)

  -- Tentacle retraction during Abyssal Cyclone & spring-damper physics
  local isCycAtk = (e.actionState == "CYCLONE_CHARGE") or (e.actionState == "WINDUP" and e.currentSkill == "ABYSSAL_CYCLONE")
  e.tentacleRetractProg = e.tentacleRetractProg or 0
  if isCycAtk then
    e.tentacleRetractProg = min(1.0, e.tentacleRetractProg + (1 / 16) * dt60)
  else
    e.tentacleRetractProg = max(0.0, e.tentacleRetractProg - (1 / 26) * dt60)
  end
  local tp = e.tentacleRetractProg
  local easeR = (tp < 0.5) and (4 * tp * tp * tp) or (1 - ((-2 * tp + 2) ^ 3) * 0.5)
  e.tentacleExtension = max(0, min(1, 1 - easeR))
  updateTentaclePhysics(e, dt60)

  -- Active visual attack effects decay
  if e.activeAttacks then
    for i = #e.activeAttacks, 1, -1 do
      e.activeAttacks[i].timer = (e.activeAttacks[i].timer or 0) - dt60
      if e.activeAttacks[i].timer <= 0 then table.remove(e.activeAttacks, i) end
    end
  end

  -- Eye aperture, idleBlend, pupil tracking + micro-saccades, nictitating blink
  e.eyeAperture = e.eyeAperture or 1.0
  e.idleBlend = e.idleBlend or 0.0
  if e.actionState == "IDLE" then
    if (e.idleTimer or 0) <= 3 then
      e.eyeAperture = min(1.0, e.eyeAperture + 0.40 * dt60)
      e.idleBlend = max(0.0, e.idleBlend - 0.32 * dt60)
    else
      e.eyeAperture = max(0.0, e.eyeAperture - 0.72 * dt60)
      e.idleBlend = min(1.0, e.idleBlend + 0.60 * dt60)
    end
  else
    e.eyeAperture = min(1.0, e.eyeAperture + 0.14 * dt60)
    e.idleBlend = max(0.0, e.idleBlend - 0.10 * dt60)
  end
  if player and e.actionState ~= "SPAWN_INTRO" then
    local aimP = atan2(player.y - e.y, player.x - e.x)
    e.saccadeTimer = (e.saccadeTimer or 80) - dt60
    if e.saccadeTimer <= 0 then
      e.saccadeTimer = 65 + random() * 45
      e.saccadeOffsetX = (random() - 0.5) * 1.5
      e.saccadeOffsetY = (random() - 0.5) * 0.9
    end
    local sm = min(1.0, 0.12 * dt60)
    e.pupilX = (e.pupilX or 0) + (cos(aimP) * 4.4 + (e.saccadeOffsetX or 0) - (e.pupilX or 0)) * sm
    e.pupilY = (e.pupilY or 0) + (sin(aimP) * 2.4 + (e.saccadeOffsetY or 0) - (e.pupilY or 0)) * sm
  end
  e.nictitatingTimer = (e.nictitatingTimer or 340) - dt60
  if e.nictitatingTimer <= 0 and e.actionState ~= "SPAWN_INTRO" then
    e.nictitatingProgress = 1.0
    e.nictitatingTimer = 320 + random() * 180
  end
  if (e.nictitatingProgress or 0) > 0 then
    e.nictitatingProgress = max(0, e.nictitatingProgress - 0.22 * dt60)
  end
  if (e.titleTimer or 0) > 0 then e.titleTimer = max(0, e.titleTimer - dt60) end
  if (e.arenaRadius or 620) > (e.targetArenaRadius or 620) then
    e.arenaRadius = max(e.targetArenaRadius, e.arenaRadius - 0.45 * dt60)
    if world.arenaBounds then world.arenaBounds.radius = e.arenaRadius end
  end
  abyssArena.setState(e.arenaCenterX, e.arenaCenterY, e.arenaRadius, e.phase or 1)

  -- Reactive boundary contact & failsafe asphyxia outside arena
  local adx, ady = player.x - e.arenaCenterX, player.y - e.arenaCenterY
  local pDist = sqrt(adx * adx + ady * ady)
  local maxR = (e.arenaRadius or 620) - (player.radius or 14) - 2
  local hitBarrier = (world.arenaBounds and world.arenaBounds.barrierHit) or (pDist >= maxR - 0.5)
  if hitBarrier then
    if world.arenaBounds then world.arenaBounds.barrierHit = false end
    e.barrierContact = 1.0
    e.barrierContactAngle = atan2(ady, adx)
    local frameInt = floor(world.frameCount or 0)
    if frameInt % 4 == 0 and combat and combat.addHitParticles and pDist > 0.001 then
      local nx, ny = adx / pDist, ady / pDist
      combat.addHitParticles(world, player.x + nx * 8, player.y + ny * 8, (e.phase == 3) and "#00cec9" or "#e84393", 3)
      combat.addHitParticles(world, player.x + nx * 8, player.y + ny * 8, "#ffffff", 2)
    end
    if frameInt - (e.lastBarrierSound or -999) > 22 then
      e.lastBarrierSound = frameInt
      if audioMod and audioMod.play then audioMod.play("forcefield") end
    end
  else
    e.barrierContact = max(0, (e.barrierContact or 0) - 0.04 * dt60)
  end

  if (adx * adx + ady * ady) > (e.arenaRadius)^2 then
    e.asphyxAcc = (e.asphyxAcc or 0) + dt60
    if e.asphyxAcc >= 36 then
      e.asphyxAcc = 0
      bossHazards.applyHazardDamage(world, player, max(5, floor(baseDmg * 0.08 + 0.5)), { source = "ABYSS_OUTER_VOID", iFrames = 18, audioMod = audioMod }, combat)
    end
  end

  -- Active Rift Anchors (65% mitigation + 0.5% maxHp/s heal per anchor)
  local activeAnchors = 0
  for i = #(e.anchors or {}), 1, -1 do
    local an = e.anchors[i]
    if an.active and not an.dead and an.hp > 0 then
      activeAnchors = activeAnchors + 1
      local a = (an.anchorAngle or 0) + 0.004 * dt60
      an.anchorAngle = a
      an.x = e.arenaCenterX + cos(a) * 270
      an.y = e.arenaCenterY + sin(a) * 270
    elseif an.active and (an.dead or an.hp <= 0) then
      an.active = false
      triggerStabilityBreak(e, world, combat, audioMod, cam)
    end
  end
  e.activeAnchorsCount = activeAnchors
  e.damageMitigation = (activeAnchors > 0) and 0.65 or 0
  if activeAnchors > 0 and e.actionState ~= "SPAWN_INTRO" then
    e.hp = min(e.maxHp, e.hp + (0.005 * activeAnchors * e.maxHp / 60) * dt60)
  end

  -- Sanctuary Healing Zones below 85% HP
  local hpRatio = e.hp / max(1, e.maxHp)
  if e.actionState ~= "SPAWN_INTRO" and (hpRatio <= 0.85 or (e.phase or 1) >= 2) then
    e.healSpawnAcc = (e.healSpawnAcc or 0) + dt60
    if e.healSpawnAcc >= 600 then
      e.healSpawnAcc = 0
      local ha = random() * TAU
      local hx, hy = clampInsideArena(player.x + cos(ha) * 165, player.y + sin(ha) * 165, e.arenaCenterX, e.arenaCenterY, e.arenaRadius - 93)
      e.healingZones[#e.healingZones + 1] = { x = hx, y = hy, radius = 73, life = 420, maxLife = 420, tickAcc = 0 }
      if audioMod and audioMod.play then audioMod.play("heal") end
    end
  end
  for i = #e.healingZones, 1, -1 do
    local hz = e.healingZones[i]
    hz.life = hz.life - dt60
    hz.pulseTimer = (hz.pulseTimer or 0) + dt60
    local isIn = (player.x - hz.x)^2 + (player.y - hz.y)^2 <= (hz.radius + (player.radius or 14))^2
    hz.playerInside = isIn
    if isIn then
      hz.tickAcc = (hz.tickAcc or 0) + dt60
      if hz.tickAcc >= 24 then
        hz.tickAcc = 0
        player.hp = min(player.maxHp, player.hp + player.maxHp * 0.04 * (player.healingMultiplier or 1.0))
        if audioMod and audioMod.play then audioMod.play("heal") end
      end
    end
    if hz.life <= 0 then table.remove(e.healingZones, i) end
  end

  -- Phase Transitions (<=70%, <=30%)
  if e.actionState ~= "SPAWN_INTRO" and not e.actionState:find("TRANSITION") then
    if hpRatio <= 0.70 and not e.hasTriggeredPhase2 and bossPhaseCinematic.isBossPhaseReady(e, 2) then
      e.hasTriggeredPhase2 = true; e.phase = 2; e.isEnraged = true; e.speed = e.speed * 1.25
      e.targetArenaRadius = 520; e.actionState = "PHASE_TRANSITION"; e.transitionTimer = 90; e.transitionWindup = 40
      cleanupAnchors(e); spawnAnchors(e, world, 3000)
      if audioMod and audioMod.play then audioMod.play("charge") end
      return
    elseif hpRatio <= 0.30 and not e.hasTriggeredPhase3 and bossPhaseCinematic.isBossPhaseReady(e, 3) then
      e.hasTriggeredPhase3 = true; e.phase = 3; e.isPhase3 = true; e.speed = e.speed * 1.15
      e.targetArenaRadius = 380; e.actionState = "PHASE_TRANSITION"; e.transitionTimer = 90; e.transitionWindup = 40
      cleanupAnchors(e)
      if audioMod and audioMod.play then audioMod.play("singularity") end
      return
    end
  end

  -- Update Threshold Beams, Inexorable Harvest, Arena Pattern & Delayed Actions
  for i = #e.delayedActions, 1, -1 do
    local d = e.delayedActions[i]; d.timer = d.timer - dt60
    if d.timer <= 0 then d.fn(); table.remove(e.delayedActions, i) end
  end

  for i = #e.thresholdBeams, 1, -1 do
    local b = e.thresholdBeams[i]
    b.life = b.life - dt60
    b.trail = b.trail or {}
    b.trail[#b.trail + 1] = { x = b.x, y = b.y }
    if #b.trail > 14 then table.remove(b.trail, 1) end
    b.x = b.x + b.vx * dt60; b.y = b.y + b.vy * dt60
    local dx, dy = b.x - e.arenaCenterX, b.y - e.arenaCenterY
    local dist = sqrt(dx * dx + dy * dy)
    if dist >= e.arenaRadius - 11 and b.bouncesLeft > 0 then
      b.bouncesLeft = b.bouncesLeft - 1
      b.bounces = (b.bounces or 0) + 1
      local nx, ny = dx / dist, dy / dist
      local dot = b.vx * nx + b.vy * ny
      b.vx = (b.vx - 2 * dot * nx) * 1.25
      b.vy = (b.vy - 2 * dot * ny) * 1.25
      b.speed = sqrt(b.vx * b.vx + b.vy * b.vy)
      b.x = e.arenaCenterX + nx * (e.arenaRadius - 14)
      b.y = e.arenaCenterY + ny * (e.arenaRadius - 14)
      if audioMod and audioMod.play then audioMod.play("warp") end
    end
    if (player.x - b.x)^2 + (player.y - b.y)^2 <= (11 + (player.radius or 14))^2 then
      bossHazards.applyHazardDamage(world, player, b.dmg, { source = "THRESHOLD_BEAM", attacker = e, bossIFrames = 20, audioMod = audioMod, cam = cam }, combat)
    end
    if b.life <= 0 then table.remove(e.thresholdBeams, i) end
  end

  if e.harvestState then
    local hs = e.harvestState
    hs.timer = hs.timer - dt60
    for _, tl in ipairs(hs.tiles or {}) do
      if tl.state == "WARNING" then
        tl.stateTimer = max(0, (tl.stateTimer or 0) - dt60)
      elseif tl.state == "ACTIVE" then
        tl.stateTimer = max(0, (tl.stateTimer or 0) - dt60)
        if not tl.hitPlayer and player.x >= tl.x and player.x <= tl.x + tl.size and player.y >= tl.y and player.y <= tl.y + tl.size then
          tl.hitPlayer = true
          bossHazards.applyHazardDamage(world, player, floor(baseDmg * 0.32 + 0.5), { source = "INEXORABLE_HARVEST", attacker = e, bossIFrames = 22, audioMod = audioMod, cam = cam }, combat)
        end
      elseif tl.state == "MIASMA" then
        tl.stateTimer = max(0, (tl.stateTimer or 0) - dt60)
        if tl.stateTimer <= 0 then tl.state = "IDLE" end
      end
    end
    if hs.timer <= 0 then
      if hs.phase == "WARN" then
        hs.phase = "ACTIVE"; hs.timer = 20
        for _, tl in ipairs(hs.tiles or {}) do
          if tl.state == "WARNING" then tl.state = "ACTIVE"; tl.stateTimer = 20; tl.maxTimer = 20; tl.hitPlayer = false end
        end
        if audioMod and audioMod.play then audioMod.play("singularity") end
      else
        e.harvestState = nil
        e.actionState = "RECOVERY_STAGGER"; e.stateTimer = 48; e.isVulnerable = true
      end
    end
  end

  if e.arenaPattern and e.arenaPattern.skill == e.currentSkill then
    local finished = M.updateArenaPattern(e, dt60, player,
      function(damage, name)
        bossHazards.applyBossPatternDamage(world, player, damage, e, { source = name, audioMod = audioMod, cam = cam }, combat)
      end,
      function()
        if audioMod and audioMod.play then audioMod.play("singularity") end
        if cam and cam.triggerShake then cam.triggerShake(7) end
      end)
    if finished then
      e.actionState = "RECOVERY_STAGGER"; e.stateTimer = (e.phase == 3) and 48 or 60; e.isVulnerable = true; e.currentSkill = nil
    else
      local p = e.arenaPattern
      e.actionState = p.active and "CASTING" or "WINDUP"
      e.windupMax = p.warning
      e.windupTimer = p.active and 0 or max(0, p.warning - (p.elapsed or 0))
    end
    return
  end

  -- Phase 3 Singularity pull + Pulse
  if (e.phase or 1) >= 3 and not e.arenaPattern and e.actionState ~= "SPAWN_INTRO" then
    local pDx, pDy = e.arenaCenterX - player.x, e.arenaCenterY - player.y
    local pD = max(1, sqrt(pDx * pDx + pDy * pDy))
    if pD > 35 then
      player.x = player.x + (pDx / pD) * 0.55 * dt60
      player.y = player.y + (pDy / pD) * 0.55 * dt60
    end
    e.singularityPulseTimer = (e.singularityPulseTimer or 285) - dt60
    if e.singularityPulseTimer <= 0 then
      e.singularityPulseTimer = 285
      bossHazards.addShockwave(world, { x = e.arenaCenterX, y = e.arenaCenterY, radius = 24, maxRadius = e.arenaRadius * 0.68, speed = 4.8, damage = floor(baseDmg * 0.20 + 0.5), spawnGrace = 3, color = "#00cec9", colorRgb = "0, 206, 201" })
      if audioMod and audioMod.play then audioMod.play("singularity") end
    end
  end

  -- Main FSM
  local st = e.actionState
  if st == "SPAWN_INTRO" then
    e.isTargetable = false
    e.introTimer = max(0, e.introTimer - dt60)
    local p = 1 - (e.introTimer / e.introDuration)
    if p >= 0.18 and not e.sfx1 then e.sfx1 = true; if audioMod and audioMod.play then audioMod.play("warp") end end
    if p >= 0.58 and not e.sfx2 then e.sfx2 = true; e.titleTimer = e.titleMaxTimer or 210; if audioMod and audioMod.play then audioMod.play("forcefield") end end
    if p >= 0.84 and not e.sfx3 then e.sfx3 = true; if audioMod and audioMod.play then audioMod.play("singularity") end; if cam and cam.triggerShake then cam.triggerShake(12) end end
    if e.introTimer <= 0 then
      for i = 1, #e.anchors do e.anchors[i].isTargetable = true end
      e.isTargetable = true; e.actionState = "IDLE"; e.idleTimer = 21
      bossHazards.addShockwave(world, { x = e.x, y = e.y, radius = 30, maxRadius = 620, speed = 16, damage = 0, color = "#00cec9" })
      if audioMod and audioMod.play then audioMod.play("boss") end
    end
    return
  elseif st == "PHASE_TRANSITION" then
    e.transitionTimer = e.transitionTimer - dt60
    if (e.transitionWindup or 0) > 0 then
      e.transitionWindup = e.transitionWindup - dt60
      if e.transitionWindup <= 0 then
        bossHazards.addShockwave(world, { x = e.x, y = e.y, radius = e.radius, maxRadius = 440, speed = 8.0, damage = 0, knockback = 14, color = e.phase == 2 and "#e84393" or "#00cec9" })
        if audioMod and audioMod.play then audioMod.play("boss") end
        if cam and cam.triggerShake then cam.triggerShake(20) end
      end
    end
    if e.transitionTimer <= 0 then
      if e.phase == 3 then e.x, e.y = e.arenaCenterX, e.arenaCenterY end
      e.actionState = "IDLE"; e.idleTimer = 18
    end
    return
  elseif st == "RECOVERY_STAGGER" then
    e.isVulnerable = true; e.stateTimer = e.stateTimer - dt60
    if e.stateTimer <= 0 then e.isVulnerable = false; e.isStaggered = false; e.actionState = "IDLE"; e.idleTimer = 20 end
    return
  elseif st == "IDLE" then
    e.eyeAperture = 0.25
    e.idleTimer = e.idleTimer - dt60
    if e.idleTimer <= 0 then
      e.eyeAperture = 1.0
      e.actionState = "HOVER_CHASE"
      e.attackCooldown = ({ 14, 11, 8 })[e.phase or 1]
    end
    return
  elseif st == "WARP_AIM" then
    e.stateTimer = e.stateTimer - dt60
    if e.stateTimer <= 0 then
      e.x, e.y = e.warpX or e.x, e.warpY or e.y
      bossHazards.addShockwave(world, { x = e.x, y = e.y, radius = 16, maxRadius = 150, speed = 6.2, damage = floor(baseDmg * 0.35 + 0.5), spawnGrace = 3, color = "#00cec9" })
      for k = 0, 7 do
        local a = k * (TAU / 8)
        world.enemyBullets[#world.enemyBullets + 1] = {
          x = e.x, y = e.y, vx = cos(a) * 5.5, vy = sin(a) * 5.5, angle = a,
          radius = 5, dmg = floor(baseDmg * 0.20 + 0.5), life = 95, color = "#a29bfe", kind = "ABYSSAL_BOLT", isBoss = true, bossId = 4, owner = e
        }
      end
      if audioMod and audioMod.play then audioMod.play("singularity") end
      e.actionState = "IDLE"; e.idleTimer = 11
    end
    return
  elseif st == "WINDUP" then
    e.stateTimer = e.stateTimer - dt60
    e.windupTimer = e.stateTimer
    if e.currentSkill == "VOID_CRUCIFIX" then
      e.beamAngle = (e.beamAngle or 0) + ((e.phase == 3) and 0.007 or 0.006) * (e.beamDir or 1) * dt60
    elseif e.currentSkill == "DIMENSIONAL_CLEAVE" then
      local ratio = 1 - (e.stateTimer / max(1, e.windupMax or 48))
      if ratio < 0.65 then
        local tAng = atan2(player.y - e.y, player.x - e.x)
        local diff = tAng - (e.cleaveAngle or tAng)
        while diff > PI do diff = diff - TAU end
        while diff < -PI do diff = diff + TAU end
        e.cleaveAngle = (e.cleaveAngle or tAng) + diff * 0.09 * dt60
      else
        e.cleaveLocked = true
      end
    elseif e.currentSkill == "COSMIC_SUPERNOVA" and e.supernovaOrbs then
      local ratio = 1 - (e.stateTimer / max(1, e.windupMax or 58))
      local curR = (e.supernovaDangerRadius or 220) * (1 - ratio)
      for o = 1, #e.supernovaOrbs do e.supernovaOrbs[o].dist = curR end
    elseif e.currentSkill == "SINGULARITY_IMPLOSION" then
      local elapsed = (e.windupMax or 101) - e.stateTimer
      if elapsed < 35 then
        local dx, dy = player.x - (e.implosionX or e.x), player.y - (e.implosionY or e.y)
        local d = max(1, sqrt(dx * dx + dy * dy))
        e.implosionX = (e.implosionX or e.x) + (dx / d) * min(3.0, d * 0.06) * dt60
        e.implosionY = (e.implosionY or e.y) + (dy / d) * min(3.0, d * 0.06) * dt60
      else
        e.implosionLocked = true
      end
      if elapsed >= 70 and not e.implosionReleased then
        e.implosionReleased = true; e.implosionSnapRing = 1
        if audioMod and audioMod.play then audioMod.play("warp") end
        if cam and cam.triggerShake then cam.triggerShake(10) end
      end
      if (e.implosionSnapRing or 0) > 0 then
        e.implosionSnapRing = e.implosionSnapRing + 4.5 * dt60
        if e.implosionSnapRing > 175 * 1.5 then e.implosionSnapRing = 0 end
      end
      if not e.implosionReleased then
        local dx, dy = (e.implosionX or e.x) - player.x, (e.implosionY or e.y) - player.y
        local d = max(1, sqrt(dx * dx + dy * dy))
        if d <= 175 and d > 15 then
          local pull = e.implosionLocked and 3.2 or 0.8
          player.x = player.x + (dx / d) * pull * dt60
          player.y = player.y + (dy / d) * pull * dt60
        end
      end
    end
    if e.stateTimer <= 0 then executeCast(world, player, e, combat, bossHazards, audioMod, cam) end
    return
  elseif st == "CASTING" then
    e.stateTimer = e.stateTimer - dt60
    if e.currentSkill == "VOID_CRUCIFIX" then
      local p = e.phase or 1
      local rotSpd = ({ 0.01875, 0.02375, 0.02625 })[p]
      if (e.inversionFlashTimer or 0) > 0 then e.inversionFlashTimer = max(0, e.inversionFlashTimer - dt60) end
      if not e.beamHasReversed and e.stateTimer <= (e.castMax or 125) * 0.5 then
        e.beamHasReversed = true; e.beamDir = -(e.beamDir or 1); e.inversionFlashTimer = 18
        e.crucifixReversed = true; e.crucifixDir = e.beamDir
        if audioMod and audioMod.play then audioMod.play("charge") end
        if cam and cam.triggerShake then cam.triggerShake(14) end
      end
      e.beamAngle = (e.beamAngle or 0) + rotSpd * (e.beamDir or 1) * dt60
      e.crucifixAngle = e.beamAngle
      for b = 0, 3 do
        local ba = e.beamAngle + b * (PI * 0.5)
        if distToSeg(player.x, player.y, e.x, e.y, e.x + cos(ba) * 1300, e.y + sin(ba) * 1300) <= 20 and (player.bossIFrames or 0) <= 0 then
          bossHazards.applyHazardDamage(world, player, floor(baseDmg * 0.2275 + 0.5), { source = "VOID_CRUCIFIX", attacker = e, bossIFrames = 18, audioMod = audioMod, cam = cam }, combat)
        end
      end
      if e.stateTimer <= 0 then
        e.actionState = "RECOVERY_STAGGER"; e.stateTimer = (p == 3) and 60 or 80; e.isVulnerable = true
      end
    elseif e.currentSkill == "RELATIVISTIC_SALVO" then
      e.salvoAcc = (e.salvoAcc or 0) + dt60
      local intv = ({ 12, 9, 7 })[e.phase or 1]
      if e.salvoAcc >= intv then
        e.salvoAcc = 0
        local aim = atan2(player.y - e.y, player.x - e.x)
        for _, off in ipairs({ -0.24, -0.08, 0.08, 0.24 }) do
          local a = aim + off
          world.enemyBullets[#world.enemyBullets + 1] = {
            x = e.x, y = e.y, vx = cos(a) * 6.4, vy = sin(a) * 6.4, angle = a,
            radius = 5.5, dmg = floor(baseDmg * 0.16 + 0.5), life = 120, color = "#a29bfe", kind = "ABYSSAL_BOLT", isBoss = true, bossId = 4, owner = e
          }
        end
        if audioMod and audioMod.play then audioMod.play("shoot") end
      end
      if e.stateTimer <= 0 then e.actionState = "IDLE"; e.idleTimer = 8 end
    elseif e.currentSkill == "FOUR_COIL_SPIRAL" then
      e.x = e.x + (e.arenaCenterX - e.x) * min(1, 0.08 * dt60)
      e.y = e.y + (e.arenaCenterY - e.y) * min(1, 0.08 * dt60)
      e.spiralRot = (e.spiralRot or 0) + 0.012 * dt60
      e.spiralAcc = (e.spiralAcc or 0) + dt60
      if e.spiralAcc >= 2.0 then
        e.spiralAcc = 0
        local a = e.spiralRot + (e.stateTimer * 0.22)
        world.enemyBullets[#world.enemyBullets + 1] = {
          x = e.x, y = e.y, vx = cos(a) * 4.2, vy = sin(a) * 4.2, angle = a,
          radius = 5.5, dmg = floor(baseDmg * 0.26 + 0.5), life = 200, color = "#00cec9", kind = "ABYSSAL_BOLT", isBoss = true, bossId = 4, owner = e
        }
      end
      if e.stateTimer <= 0 then e.actionState = "IDLE"; e.idleTimer = 14 end
    end
    return
  elseif st == "CYCLONE_CHARGE" then
    e.stateTimer = e.stateTimer - dt60
    e.cycloneSpinAngle = (e.cycloneSpinAngle or 0) + 0.38 * dt60
    e.cycloneSpin = e.cycloneSpinAngle
    e.cycloneAfterimages = e.cycloneAfterimages or {}
    if floor(world.frameCount or 0) % 3 == 0 then
      e.cycloneAfterimages[#e.cycloneAfterimages + 1] = { x = e.x, y = e.y, spin = e.cycloneSpinAngle, alpha = 0.60, radius = e.radius or 52 }
      if #e.cycloneAfterimages > 10 then table.remove(e.cycloneAfterimages, 1) end
    end
    for i = #e.cycloneAfterimages, 1, -1 do
      e.cycloneAfterimages[i].alpha = e.cycloneAfterimages[i].alpha - 0.045 * dt60
      if e.cycloneAfterimages[i].alpha <= 0 then table.remove(e.cycloneAfterimages, i) end
    end
    local aim = atan2(player.y - e.y, player.x - e.x)
    local diff = aim - (e.aimAngle or aim)
    while diff > PI do diff = diff - TAU end
    while diff < -PI do diff = diff + TAU end
    local steer = ((e.phase == 3) and 0.046 or 0.038) * dt60
    e.aimAngle = (e.aimAngle or aim) + max(-steer, min(steer, diff))
    local spd = (e.phase == 3) and 7.2 or 5.8
    e.x, e.y = clampInsideArena(e.x + cos(e.aimAngle) * spd * dt60, e.y + sin(e.aimAngle) * spd * dt60, e.arenaCenterX, e.arenaCenterY, e.arenaRadius - e.radius - 12)
    if (player.x - e.x)^2 + (player.y - e.y)^2 <= (48 + (player.radius or 14))^2 and (player.bossIFrames or 0) <= 0 then
      bossHazards.applyHazardDamage(world, player, floor(baseDmg * 0.38 + 0.5), { source = "ABYSSAL_CYCLONE", attacker = e, bossIFrames = 22, knockback = 14, audioMod = audioMod, cam = cam }, combat)
    end
    if e.stateTimer <= 0 then
      bossHazards.addShockwave(world, { x = e.x, y = e.y, radius = 20, maxRadius = 260, speed = 10, damage = 0, knockback = 8, color = "#e84393" })
      e.actionState = "IDLE"; e.idleTimer = (e.phase == 3) and 14 or 20
    end
    return
  end

  -- HOVER_CHASE
  e.isTargetable = true
  e.hoverAngle = (e.hoverAngle or 0) + 0.04 * dt60
  if (e.phase or 1) < 3 then
    local dx, dy = player.x - e.x, player.y - e.y
    local dist = max(1, sqrt(dx * dx + dy * dy))
    local targetD = 230
    local dirMult = (dist > targetD + 35) and 1 or ((dist < targetD - 35) and -0.6 or 0)
    local nx, ny = dx / dist, dy / dist
    local vx = (nx * dirMult * (e.speed or 1.25)) + (-ny * 1.35 * cos(e.hoverAngle))
    local vy = (ny * dirMult * (e.speed or 1.25)) + (nx * 1.35 * cos(e.hoverAngle))
    e.x, e.y = clampInsideArena(e.x + vx * dt60, e.y + vy * dt60, e.arenaCenterX, e.arenaCenterY, e.arenaRadius - e.radius - 20)
  else
    e.x = e.x + (e.arenaCenterX - e.x) * min(1, 0.08 * dt60)
    e.y = e.y + (e.arenaCenterY - e.y) * min(1, 0.08 * dt60)
  end

  e.attackCooldown = (e.attackCooldown or 14) - dt60
  if e.attackCooldown <= 0 and not e.arenaPattern and not e.harvestState then
    prepareNextAttack(world, player, e, audioMod)
  end
end

function M.draw(e, frameCount, world)
  abyssSovereignRenderer.draw(e, frameCount, world)
end

return M
