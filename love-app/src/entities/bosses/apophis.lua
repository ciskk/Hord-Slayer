-- Boss 5: Apófis, o Devorador das Dunas (Phase 4A)
-- Core FSM, 16-segment cohesive physics chain, 4-act SPAWN_INTRO (360f), <50% Ecdise transition,
-- deduplicated bodyHitNodes (segs 4, 7, 10, 13 sharing boss.id), and first 4 attacks:
--   1. AMBUSH_BREACH (burrow dive -> seismic chase -> boiling sand lock -> vertical ambush; P2 chain + stagger)
--   2. DUNE_LEAP (parabolic leap zMax=140 with dual stencil craters; P2 spills 3 bile puddles + double wave)
--   3. SERPENT_COIL_DASH (2x S-curve sweeping passes targetable @ 45% mitigation; P2 3x faster passes)
--   4. ACID_BILE_BARRAGE (reared cobra stance lobbing 5 BILE_LOB -> acidPuddles; P2 8 globs)

local mats = require("src.render.bosses.apophisMaterials")
local renderer = require("src.render.bosses.apophisRenderer")
local intro = require("src.render.bosses.apophisIntro")
local bossPhaseCinematic = require("src.systems.bossPhaseCinematic")

local M = {}

local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor
local random = math.random
local PI = math.pi
local TAU = PI * 2

local SEG_COUNT = mats.SEG_COUNT
local SEG_RADII = mats.SEG_RADII
local SEG_SPACINGS = mats.SEG_SPACINGS
local clamp01 = mats.clamp01
local lerp = mats.lerp
local smoothstep = mats.smoothstep

local BODY_NODE_SEGS = { 4, 7, 10, 13 }
local CREST_TRAIL_CAP = 12
local LEAP_SEG_STEP = 0.058

M.CONFIG = {
  bossId = 5,
  name = "Apófis, o Devorador das Dunas",
  title = "APÓFIS",
  subtitle = "O DEVORADOR DAS DUNAS",
  hp = 62000,
  radius = 44,
  speed = 1.65,
  damage = 68,
  xp = 850,
  color = "#d4a656",
  knockbackMult = 0.05,
  introDuration = 360,
}

local function wrapAngleDiff(a)
  while a > PI do a = a - TAU end
  while a < -PI do a = a + TAU end
  return a
end

local function emitLightFlash(x, y, radius, r, g, b, intensity, duration)
  local lsMod = package.loaded["src.render.lightingSystem"]
  if lsMod and lsMod.addImpactFlash then
    lsMod.addImpactFlash(x, y, radius, r, g, b, intensity, duration)
  end
end

local function allocateSegments(ex, ey, facing)
  local segs = {}
  for i = 1, SEG_COUNT do
    segs[i] = {
      x = ex, y = ey, z = 0,
      angle = (facing == -1) and PI or 0,
      radius = SEG_RADII[i] or 16,
      spacing = SEG_SPACINGS[i] or 18,
      submerged = false,
      sx = ex, sy = ey,
      tx = facing, ty = 0,
      nx = 0, ny = facing,
      segDist = SEG_SPACINGS[i] or 18,
      depth = 0,
    }
  end
  renderer.buildPoseChain(segs, "coil_s", { x = ex, y = ey, facing = facing, phase = 0 })
  return segs
end

local function allocateCrestTrail()
  local trail = {}
  for i = 1, CREST_TRAIL_CAP do
    trail[i] = { x = 0, y = 0, r = 26 }
  end
  return trail
end

local function clearCrestTrail(e)
  e.crestTrailCount = 0
  e.crestTrailAcc = 0
end

local function pushCrestTrail(e, dt60)
  if not e.crestTrail then e.crestTrail = allocateCrestTrail() end
  e.crestTrailAcc = (e.crestTrailAcc or 0) + dt60
  if e.crestTrailAcc < 3.0 and (e.crestTrailCount or 0) > 0 then
    -- Keep head point synced every tick
    local cnt = e.crestTrailCount
    if cnt >= 1 then
      e.crestTrail[cnt].x = e.x
      e.crestTrail[cnt].y = e.y
    end
    return
  end
  e.crestTrailAcc = 0
  local trail = e.crestTrail
  local cnt = e.crestTrailCount or 0
  if cnt < CREST_TRAIL_CAP then
    cnt = cnt + 1
    trail[cnt].x = e.x
    trail[cnt].y = e.y
    trail[cnt].r = 28
    e.crestTrailCount = cnt
  else
    -- Shift references zero-GC (12 elements)
    local recycled = trail[1]
    for i = 1, CREST_TRAIL_CAP - 1 do
      trail[i] = trail[i + 1]
    end
    recycled.x = e.x
    recycled.y = e.y
    recycled.r = 28
    trail[CREST_TRAIL_CAP] = recycled
  end
  for i = 1, e.crestTrailCount do
    trail[i].r = 18 + (i / max(1, e.crestTrailCount)) * 16
  end
end

local function spawnBodyHitNodes(e, world)
  e.bodyHitNodes = {}
  local segs = e.segments
  for idx = 1, #BODY_NODE_SEGS do
    local segIdx = BODY_NODE_SEGS[idx]
    local s = segs and segs[segIdx]
    local node = {
      id = e.id, -- MUST match boss.id so piercing projectiles deduplicate hits!
      baseType = "BOSS_5_SEGMENT",
      type = "BOSS_5_SEGMENT",
      name = e.name,
      isBoss = false,
      isBossSubTarget = true,
      isBossBodyNode = true,
      parentBoss = e,
      segIndex = segIdx,
      active = true,
      isTargetable = false,
      x = s and s.x or e.x,
      y = s and s.y or e.y,
      vx = 0, vy = 0,
      radius = SEG_RADII[segIdx] or 24,
      hp = e.hp,
      maxHp = e.maxHp,
      color = e.color,
      facing = e.facing or 1,
      hitFlash = 0,
      knockbackMult = 0,
      dead = false,
      xp = 0,
    }
    e.bodyHitNodes[idx] = node
    if world and world.enemies then
      world.enemies[#world.enemies + 1] = node
    end
  end
  if world and world.grid and world.enemies then
    world.grid:rebuild(world.enemies)
  end
end

function M.cleanupBodyHitNodes(e)
  if not e or not e.bodyHitNodes then return end
  for i = 1, #e.bodyHitNodes do
    local node = e.bodyHitNodes[i]
    if node then
      node.active = false
      node.isTargetable = false
      node.hp = 0
      node.dead = true
      node.deathProcessed = true
    end
  end
  e.bodyHitNodes = {}
end

local function syncBodyHitNodes(e)
  local nodes = e.bodyHitNodes
  local segs = e.segments
  if not nodes or not segs then return end
  local bossCanBeHit = (e.isTargetable == true) and (not e.isSubmerged) and (not e.dead) and ((e.hp or 0) > 0)
  for i = 1, #nodes do
    local node = nodes[i]
    local s = segs[node.segIndex]
    if node and s then
      local elev = max(0, min(24, s.z or 0))
      node.id = e.id
      node.x = s.x
      node.y = s.y - elev
      node.radius = s.radius or SEG_RADII[node.segIndex] or 24
      node.hp = e.hp
      node.maxHp = e.maxHp
      node.hitFlash = e.hitFlash or 0
      node.isTargetable = bossCanBeHit and (not s.submerged)
    end
  end
end

-- ============================================================================
-- 16-Segment Chain Physics Solvers
-- ============================================================================
function M.seedBodyBehindHead(e, headZ)
  local segs = e.segments
  if not segs or #segs < SEG_COUNT then return end
  local faceSign = (e.facing == -1) and -1 or 1
  local backDirX = -faceSign -- tail extends behind facing direction
  local hz = headZ or 22
  local s1 = segs[1]
  s1.x = e.x or 0
  s1.y = e.y or 0
  s1.z = hz
  s1.radius = SEG_RADII[1] or 35
  s1.spacing = SEG_SPACINGS[1] or 22
  s1.submerged = false
  local prevX, prevY = s1.x, s1.y
  for i = 2, SEG_COUNT do
    local s = segs[i]
    local u = (i - 1) / (SEG_COUNT - 1)
    local spacing = SEG_SPACINGS[i - 1] or 18
    -- Open majestic S-curve trailing cleanly behind head (never bunches into a ball!)
    local latSlope = cos(u * PI * 1.85) * 0.62
    local dx = backDirX
    local dy = latSlope
    local dlen = sqrt(dx * dx + dy * dy)
    dx, dy = dx / dlen, dy / dlen
    s.x = prevX + dx * spacing
    s.y = prevY + dy * spacing
    if i <= 6 then
      local hu = 1 - (i - 1) / 6
      s.z = hz * (hu * hu * 0.85)
    elseif i >= 14 then
      s.z = (i - 13) * 3.0
    else
      s.z = 0
    end
    s.radius = SEG_RADII[i] or 16
    s.spacing = SEG_SPACINGS[i] or 18
    s.submerged = false
    prevX, prevY = s.x, s.y
  end
  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
  e.prevHeadX = s1.x
  e.prevHeadY = s1.y
end

local function solveCrawlChain(e, dt60, headZ, slitherAmp, slitherFreq, timeNow)
  local segs = e.segments
  if not segs or #segs < SEG_COUNT then return end
  local s1 = segs[1]
  local prevHx = e.prevHeadX or s1.x
  local prevHy = e.prevHeadY or s1.y
  s1.x = e.x
  s1.y = e.y
  s1.z = lerp(s1.z or 0, headZ or 18, min(1.0, 0.22 * dt60))
  s1.submerged = false
  local headMove = sqrt((s1.x - prevHx)^2 + (s1.y - prevHy)^2)
  e.prevHeadX, e.prevHeadY = s1.x, s1.y

  local headAng = e.angle or ((e.facing == -1) and PI or 0)
  s1.angle = headAng
  local t = timeNow or 0
  local amp = slitherAmp or 0
  local freq = slitherFreq or 0.14
  local isMoving = (headMove > 0.15)
  local relax = 1 - min(0.18, 0.03 * dt60)

  for i = 2, SEG_COUNT do
    local prev = segs[i - 1]
    local cur = segs[i]
    local spacing = SEG_SPACINGS[i - 1] or 18
    local dx = cur.x - prev.x
    local dy = cur.y - prev.y
    local dist = sqrt(dx * dx + dy * dy)
    if dist < 0.001 then
      dx = -cos(prev.angle or headAng)
      dy = -sin(prev.angle or headAng)
    end
    local segDir = atan2(dy, dx)
    local backAng = (prev.angle or headAng) + PI
    local diff = wrapAngleDiff(segDir - backAng)
    local maxBend = 0.32
    if diff > maxBend then diff = maxBend
    elseif diff < -maxBend then diff = -maxBend end

    if isMoving then
      if amp > 0.01 then
        local wave = sin(t * freq - i * 0.52) * amp * (i / SEG_COUNT)
        diff = diff + wave * 0.035 * min(1.5, headMove * 0.35)
        if diff > maxBend then diff = maxBend
        elseif diff < -maxBend then diff = -maxBend end
      end
    else
      -- Gentle angular relaxation while standing still so body keeps an open S-curve without ever coiling into a ball
      diff = diff * relax
    end
    local clampedAng = backAng + diff

    cur.x = prev.x + cos(clampedAng) * spacing
    cur.y = prev.y + sin(clampedAng) * spacing
    local targetZ
    if i <= 6 then
      local u = 1 - (i - 1) / 6
      targetZ = (headZ or 18) * (u * u * 0.85)
    elseif i >= 14 then
      targetZ = (i - 13) * 3.0
    else
      targetZ = 0
    end
    cur.z = lerp(cur.z or 0, targetZ, min(1.0, 0.24 * dt60))
    cur.radius = SEG_RADII[i] or 16
    cur.spacing = SEG_SPACINGS[i] or 18
    cur.submerged = false
    cur.angle = wrapAngleDiff(clampedAng + PI)
  end
  renderer.BODY_PARTS.recomputeProjectedChain(segs)
end

local function applyTowerPose(e, cx, cy, faceSign, riseFrac, headLeanX, timeNow)
  local segs = e.segments
  local crY = cy + 28
  local ease = 1 - (1 - clamp01(riseFrac)) ^ 3
  local headZMax = lerp(-24, 134, ease)
  local sway = sin((timeNow or 0) * 0.10) * (4.0 * ease)
  for i = 1, SEG_COUNT do
    local s = segs[i]
    local u = (i - 1) / (SEG_COUNT - 1)
    local zVal
    if u <= 0.66 then
      local v = u / 0.66
      zVal = lerp(headZMax, 8, v * 0.88 + v * v * 0.12)
    else
      local v = (u - 0.66) / 0.34
      zVal = lerp(8, -74, v)
    end
    -- Keep submerged tail segments horizontally tight inside crater mouth for clean vg.clip
    local arcX = sin(u * 3.0 + 0.44) * 28 * (1 - u * 0.52)
    local leanX = (1 - u) * (16 + (headLeanX or 0) + sway)
    s.x = cx + (arcX + leanX) * faceSign
    s.y = crY - 10 + u * 20
    s.z = zVal
    s.radius = SEG_RADII[i] or 16
    s.spacing = SEG_SPACINGS[i] or 18
    s.submerged = (zVal < -12)
  end
  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
end

local function applyDivePose(e, diveX, diveY, diveProg)
  local segs = e.segments
  local p = clamp01(diveProg)
  for i = 1, SEG_COUNT do
    local s = segs[i]
    local segP = clamp01(p - (i - 1) * 0.032)
    local pull = smoothstep(segP)
    s.x = lerp(s.x, diveX + (i - 1) * -4 * (e.facing or 1), min(1.0, 0.25 + pull * 0.35))
    s.y = lerp(s.y, diveY + 2, min(1.0, 0.25 + pull * 0.35))
    if segP > 0.22 then
      s.z = lerp(24, -68, smoothstep((segP - 0.22) / 0.78))
    else
      s.z = lerp(0, 38, segP / 0.22)
    end
    s.submerged = (s.z < -12)
  end
  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
end

-- Exposes deterministic parabolic leap chain helper (shared with QA scenes)
function M.applyLeapArcPose(e, startX, startY, landX, landY, leapProg, zMax)
  local segs = e.segments
  if not segs or #segs < SEG_COUNT then return end
  local zPeak = zMax or 140
  local faceSign = (landX >= startX) and 1 or -1
  e.facing = faceSign
  for i = 1, SEG_COUNT do
    local s = segs[i]
    local pathP = leapProg - (i - 1) * LEAP_SEG_STEP
    -- Clamp ground x,y strictly to [0, 1] so submerged tail/head descend vertically inside craters!
    local pClamped = clamp01(pathP)
    local xVal = lerp(startX, landX, pClamped)
    local yVal = lerp(startY, landY, pClamped) - sin(pClamped * PI) * 8
    local zVal
    if pathP < 0 then
      zVal = max(-96, pathP * 190)
    elseif pathP > 1 then
      zVal = max(-96, (1 - pathP) * 190)
    else
      zVal = (1 - (2 * pathP - 1) * (2 * pathP - 1)) * zPeak
    end
    s.x = xVal
    s.y = yVal
    s.z = zVal
    s.radius = SEG_RADII[i] or 16
    s.spacing = SEG_SPACINGS[i] or 18
    s.submerged = (zVal < -12)
  end
  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
  e.x = segs[1].x
  e.y = segs[1].y
  e.angle = atan2(landY - startY, landX - startX)
end

local function updateCraters(e, dt60)
  for slot = 1, 2 do
    local c = (slot == 1) and e.craterA or e.craterB
    if c then
      local tgt = c.targetOpen or 0
      local spd = (tgt > (c.open or 0)) and 0.14 or 0.055
      local cur = c.open or 0
      c.open = cur + (tgt - cur) * min(1.0, spd * dt60)
      if abs(c.open - tgt) < 0.01 then c.open = tgt end
    end
  end
end

local function removeSandTelegraphs(world, boss, matchType)
  local tels = world and world.bossTelegraphs
  if not tels then return end
  for i = #tels, 1, -1 do
    local t = tels[i]
    if t and t.boss == boss and (not matchType or t.type == matchType) then
      table.remove(tels, i)
    end
  end
end

local function clearDelayedActions(e)
  if e.delayedActions then
    for i = #e.delayedActions, 1, -1 do e.delayedActions[i] = nil end
  end
end

local function selectNextSkill(e, dist)
  local w = {}
  local consSub = e.consecutiveSubmerged or 0

  -- Calibrated for ~65-75% targetable uptime: allow up to 2 submerged/leap picks (no exact repeat via *0.18)
  if consSub < 2 then
    if dist < 190 then
      w.AMBUSH_BREACH = 44
      w.DUNE_LEAP = 36
    elseif dist <= 340 then
      w.AMBUSH_BREACH = 44
      w.DUNE_LEAP = 42
    else
      w.DUNE_LEAP = 46
      w.AMBUSH_BREACH = 40
    end
  end

  if consSub == 0 then
    if dist < 190 then
      w.SERPENT_COIL_DASH = 30
      w.ACID_BILE_BARRAGE = 26
    else
      w.ACID_BILE_BARRAGE = 28
      w.SERPENT_COIL_DASH = 30
    end
  elseif dist < 190 then
    w.SERPENT_COIL_DASH = 36
    w.ACID_BILE_BARRAGE = 28
  else
    w.ACID_BILE_BARRAGE = 38
    w.SERPENT_COIL_DASH = 30
  end

  if e.lastUsedSkill and w[e.lastUsedSkill] then
    w[e.lastUsedSkill] = w[e.lastUsedSkill] * 0.18
  end

  local total = 0
  for _, wt in pairs(w) do total = total + wt end
  if total <= 0 then return "SERPENT_COIL_DASH" end
  local roll = random() * total
  local acc = 0
  for sk, wt in pairs(w) do
    acc = acc + wt
    if roll <= acc then return sk end
  end
  return "ACID_BILE_BARRAGE"
end

local function spawnBileGlob(world, bossHazards, e, tx, ty, flightFrames, dmg, isP2)
  local s1 = e.segments and e.segments[1]
  local ox = s1 and s1.sx or e.x
  local oy = s1 and (s1.sy - (s1.z or 0) * 0.15) or e.y
  bossHazards.addBossProjectile(world, {
    type = "BILE_LOB",
    x = ox, y = oy,
    startX = ox, startY = oy,
    targetX = tx, targetY = ty,
    arcHeight = isP2 and 112 or 94,
    radius = isP2 and 13 or 11.5,
    impactRadius = isP2 and 48 or 44,
    puddleRadius = isP2 and 48 or 42,
    puddleLife = isP2 and 270 or 230,
    puddleDmg = isP2 and 13 or 10,
    damage = dmg,
    life = flightFrames,
    maxLife = flightFrames,
    isPhase2 = isP2,
    owner = e,
  })
end

local function spawnBilePuddle(world, e, x, y, radius, life, dmg)
  if world and world.acidPuddles and #world.acidPuddles < 48 then
    world.acidPuddles[#world.acidPuddles + 1] = {
      x = x, y = y,
      radius = radius or 44,
      life = life or 240,
      maxLife = life or 240,
      isEnemy = true,
      isCaustic = true,
      isApophisBile = true,
      color = "#c8f560",
      dmg = dmg or 12,
      tickTimer = 0,
      owner = e,
    }
  end
end

local function enterStateStaggered(e, duration)
  e.actionState = "STAGGERED_EXPOSED"
  e.actionTimer = duration or 75
  e.maxActionTimer = e.actionTimer
  e.isSubmerged = false
  e.isTargetable = true
  e.isExposed = true
  e.damageMitigation = 0
  e.damageTakenMult = 1.35
  e.jawOpen = 0.25
end

local function enterStateRecovery(e, duration)
  e.actionState = "RECOVERY"
  e.actionTimer = duration or 40
  e.maxActionTimer = e.actionTimer
  e.isSubmerged = false
  e.isTargetable = true
  e.isExposed = false
  e.damageMitigation = 0
  e.damageTakenMult = 1.0
  e.jawOpen = (e.phase == 2) and 0.56 or 0.34
end

local function startAttack(world, player, e, sk, bossHazards, audioMod)
  e.currentSkill = sk
  e.lastUsedSkill = sk
  if sk == "AMBUSH_BREACH" or sk == "DUNE_LEAP" then
    e.consecutiveSubmerged = (e.consecutiveSubmerged or 0) + 1
  else
    e.consecutiveSubmerged = 0
  end
  e.isExposed = false
  e.damageMitigation = 0
  e.damageTakenMult = 1.0
  local isP2 = (e.phase == 2)
  local ang = atan2(player.y - e.y, player.x - e.x)
  e.angle = ang
  e.facing = (cos(ang) >= 0) and 1 or -1

  if sk == "AMBUSH_BREACH" then
    e.actionState = "BURROW_DIVE"
    e.actionTimer = 22
    e.maxActionTimer = 22
    e.diveX, e.diveY = e.x, e.y
    e.breachChainsLeft = isP2 and (random() < 0.5 and 3 or 2) or 1
    e.breachHitPlayer = false
    e.breachDidStrike = false
    e.craterA.x, e.craterA.y, e.craterA.rx, e.craterA.ry = e.x, e.y + 18, 66, 26
    e.craterA.targetOpen = 1.0
    e.craterA.open = max(e.craterA.open or 0, 0.25)
    e.jawOpen = 0.0
    e.isTargetable = false
    e.isSubmerged = false
    clearCrestTrail(e)
    if audioMod and audioMod.play then audioMod.play("altar_stone_thud", 0.80, { pitch = 0.78 }) end

  elseif sk == "DUNE_LEAP" then
    e.actionState = "LEAP_WINDUP"
    e.actionTimer = 28
    e.maxActionTimer = 28
    local dist = sqrt((player.x - e.x)^2 + (player.y - e.y)^2)
    local leapDist = max(220, min(360, dist))
    e.leapStartX, e.leapStartY = e.x, e.y
    e.leapLandX = e.x + cos(ang) * leapDist
    e.leapLandY = e.y + sin(ang) * leapDist
    e.leapLanded = false
    e.leapPuddleIdx = 0
    e.craterA.x, e.craterA.y, e.craterA.rx, e.craterA.ry = e.leapStartX, e.leapStartY + 18, 68, 28
    e.craterA.targetOpen = 1.0
    e.craterA.open = max(e.craterA.open or 0, 0.30)
    e.craterB.x, e.craterB.y, e.craterB.rx, e.craterB.ry = e.leapLandX, e.leapLandY + 18, 70, 29
    e.craterB.targetOpen = 0.0
    e.craterB.open = 0.0
    e.isTargetable = true
    e.isSubmerged = false
    e.jawOpen = 0.0
    e.activeLeapTel = bossHazards.addTelegraph(world, {
      type = "SAND_LEAP_LAND",
      x = e.leapLandX, y = e.leapLandY + 10,
      radius = 104,
      timer = (isP2 and 46 or 52) + 28,
      maxTimer = (isP2 and 46 or 52) + 28,
      damage = 0,
      boss = e,
      followBoss = false,
      isPhase2 = isP2,
      morph = e.morphProgress or 0,
    })
    if audioMod and audioMod.play then audioMod.play("altar_stone_thud", 0.72, { pitch = 0.90 }) end

  elseif sk == "SERPENT_COIL_DASH" then
    e.actionState = "COIL_DASH_WINDUP"
    e.actionTimer = isP2 and 20 or 26
    e.maxActionTimer = e.actionTimer
    e.coilPassesLeft = isP2 and 3 or 2
    e.coilDashAngle = ang
    e.coilDashHit = false
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.45
    e.jawOpen = 0.42
    bossHazards.addTelegraph(world, {
      type = "SAND_COIL_LANE",
      x = e.x, y = e.y,
      angle = ang,
      length = 380,
      width = 78,
      timer = e.actionTimer,
      maxTimer = e.actionTimer,
      damage = 0,
      boss = e,
      followBoss = true,
      isPhase2 = isP2,
      morph = e.morphProgress or 0,
    })
    if audioMod and audioMod.play then audioMod.play("charge", 0.75, { pitch = 0.86 }) end

  else -- ACID_BILE_BARRAGE
    e.actionState = "BILE_WINDUP"
    e.actionTimer = isP2 and 24 or 30
    e.maxActionTimer = e.actionTimer
    e.bileCount = isP2 and 8 or 5
    e.bileFired = 0
    e.bileShotCd = 0
    e.isTargetable = true
    e.isSubmerged = false
    e.jawOpen = 0.86
    if audioMod and audioMod.play then audioMod.play("acid", 0.70, { pitch = 0.82 }) end
  end
end

-- ============================================================================
-- Public Boss Interface (bossRegistry contract)
-- ============================================================================
function M.init(e, world)
  local ex, ey = e.x or 0, e.y or 0
  local face = (e.facing == -1) and -1 or 1
  e.bossId = 5
  e.name = M.CONFIG.name
  e.bannerTitle = M.CONFIG.title
  e.bannerSubtitle = M.CONFIG.subtitle
  e.speed = M.CONFIG.speed
  e.radius = M.CONFIG.radius
  e.dmg = e.dmg or M.CONFIG.damage
  e.xp = e.xp or M.CONFIG.xp
  e.knockbackMult = M.CONFIG.knockbackMult

  e.actionState = "SPAWN_INTRO"
  e.introDuration = M.CONFIG.introDuration
  e.introTimer = M.CONFIG.introDuration
  e.actionTimer = 0
  e.maxActionTimer = 1
  e.phase = 1
  e.morphProgress = 0.0
  e.jawOpen = 0.0
  e.isSubmerged = true
  e.isTargetable = false
  e.isExposed = false
  e.isVulnerable = false
  e.isEnraged = false
  e.hasTransitionedP2 = false
  e.cinematicCompletedPhase = 1
  e.damageMitigation = 0
  e.damageTakenMult = 1.0
  e.angle = (face == -1) and PI or 0
  e.facing = face

  e.skillCooldown = 40
  e.lastUsedSkill = nil
  e.consecutiveSubmerged = 0
  e.delayedActions = {}

  e.titleTimer = 0
  e.titleMaxTimer = 180
  e.hasTriggeredTitle = false
  e.introBeat1 = false
  e.introBeat2 = false
  e.introBeat3 = false
  e.introBeat4 = false
  e.introBeatTitle = false

  e.segments = allocateSegments(ex, ey, face)
  M.seedBodyBehindHead(e, 20)
  e.crestTrail = allocateCrestTrail()
  e.crestTrailCount = 0
  e.crestTrailAcc = 0
  e.craterA = { x = ex, y = ey + 58, rx = 68, ry = 28, open = 0, targetOpen = 0 }
  e.craterB = { x = ex, y = ey + 58, rx = 68, ry = 28, open = 0, targetOpen = 0 }

  spawnBodyHitNodes(e, world)
  syncBodyHitNodes(e)
end

function M.update(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if not e or e.dead or (e.hp or 0) <= 0 then
    M.cleanupBodyHitNodes(e)
    return
  end

  local fc = (world and world.frameCount) or 0
  local baseDmg = e.dmg or M.CONFIG.damage
  if (e.titleTimer or 0) > 0 then e.titleTimer = max(0, e.titleTimer - dt60) end
  if (e.hitFlash or 0) > 0 then e.hitFlash = max(0, e.hitFlash - dt60) end

  -- Tick delayed actions (e.g., Phase 2 double shockwave after DUNE_LEAP)
  local dList = e.delayedActions
  if dList and #dList > 0 then
    for i = #dList, 1, -1 do
      local da = dList[i]
      da.timer = da.timer - dt60
      if da.timer <= 0 then
        table.remove(dList, i)
        if da.fn then da.fn() end
      end
    end
  end

  -- 1. SPAWN_INTRO (360f, 4 acts aligned with apophisIntro.lua)
  local st = e.actionState
  if st == "SPAWN_INTRO" then
    e.isTargetable = false
    e.isSubmerged = true
    e.introTimer = max(0, (e.introTimer or 0) - dt60)
    local introMax = max(1, e.introDuration or M.CONFIG.introDuration)
    local p = clamp01(1 - (e.introTimer / introMax))
    local act = intro.getActInfo(p)
    local ex, ey = e.x or 0, e.y or 0
    local crY = ey + intro.CRATER_Y
    local hasAudio = (audioMod ~= nil and audioMod.play ~= nil)
    local hasParticles = (combat ~= nil and combat.addHitParticles ~= nil)

    if act == 1 and not e.introBeat1 then
      e.introBeat1 = true
      if hasAudio then audioMod.play("altar_stone_thud", 0.85, { pitch = 0.72 }) end
      if cam and cam.triggerShake then cam.triggerShake(4.5) end
    end
    if act == 2 and not e.introBeat2 then
      e.introBeat2 = true
      e.isSubmerged = false
      if hasAudio then
        audioMod.play("shatter", 0.86, { pitch = 0.80 })
        audioMod.play("boss", 0.80, { pitch = 0.90 })
      end
      if cam and cam.triggerShake then cam.triggerShake(13) end
      if hasParticles then
        combat.addHitParticles(world, ex, crY, "#e8c588", 16)
        combat.addHitParticles(world, ex, crY, "#82643d", 12)
      end
      emitLightFlash(ex, crY, 210, 0.96, 0.74, 0.36, 0.62, 18)
    end
    if p >= 0.56 and not e.introBeatTitle then
      e.introBeatTitle = true
      e.hasTriggeredTitle = true
      e.titleTimer = e.titleMaxTimer or 180
    end
    if p >= 0.64 and not e.introBeat3 then
      e.introBeat3 = true
      if hasAudio then
        audioMod.play("barbarian_roar", 0.88, { pitch = 0.74 })
        audioMod.play("boss", 0.72, { pitch = 0.84 })
      end
      if cam and cam.triggerShake then cam.triggerShake(17) end
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = ex, y = crY, radius = 24, maxRadius = 290, speed = 8.4,
          damage = 0, knockback = 24, color = "#e8c588", aspectY = 0.42, thickness = 4.2,
        })
      end
      emitLightFlash(ex, ey - 16, 260, 1.0, 0.82, 0.46, 0.76, 22)
    end
    if act == 4 and not e.introBeat4 then
      e.introBeat4 = true
      if hasAudio then audioMod.play("altar_stone_thud", 0.68, { pitch = 0.95 }) end
    end

    if e.introTimer <= 0 then
      M.seedBodyBehindHead(e, 20)
      e.craterA.open, e.craterA.targetOpen = 0, 0
      e.craterB.open, e.craterB.targetOpen = 0, 0
      e.actionState = "CHASE"
      e.isSubmerged = false
      e.isTargetable = true
      e.isExposed = false
      e.jawOpen = 0.56
      e.skillCooldown = 30
      if hasAudio then audioMod.play("crit", 0.78, { pitch = 0.92 }) end
      if cam and cam.triggerShake then cam.triggerShake(5) end
    end
    syncBodyHitNodes(e)
    return
  end

  -- 2. Phase 2 Transition (<50% HP — Ecdise Profana) when surfaced
  local hpRatio = e.hp / max(1, e.maxHp or M.CONFIG.hp)
  local readyForP2 = (not bossPhaseCinematic.hasSequence)
    or (not bossPhaseCinematic.hasSequence(5))
    or bossPhaseCinematic.isBossPhaseReady(e, 2)
  local surfaced = (not e.isSubmerged)
    and st ~= "DUNE_LEAP"
    and st ~= "BURROW_DIVE"
    and st ~= "BURROW_CHASE"
    and st ~= "BREACH_WINDUP"
    and st ~= "PHASE_TRANSITION"
    and st ~= "DEATH_COLLAPSE"

  if hpRatio < 0.50 and not e.hasTransitionedP2 and surfaced and readyForP2 then
    e.hasTransitionedP2 = true
    e.isEnraged = true
    e.phase = 2
    e.speed = M.CONFIG.speed * 1.24
    e.actionState = "PHASE_TRANSITION"
    local dur = ((e.cinematicCompletedPhase or 1) >= 2) and 38 or 72
    e.actionTimer = dur
    e.maxActionTimer = dur
    e.isTargetable = true
    e.isSubmerged = false
    e.isExposed = false
    e.damageMitigation = 0
    e.damageTakenMult = 1.0
    e.craterA.targetOpen = 0
    e.craterB.targetOpen = 0
    removeSandTelegraphs(world, e)
    clearDelayedActions(e)
    if audioMod and audioMod.play then
      audioMod.play("shatter", 0.96, { pitch = 0.78 })
      audioMod.play("boss", 0.85, { pitch = 1.05 })
    end
    if cam and cam.triggerShake then cam.triggerShake(18) end
    if combat and combat.addHitParticles then
      combat.addHitParticles(world, e.x, e.y, "#efe2c4", 18)
      combat.addHitParticles(world, e.x, e.y, "#c8f560", 14)
    end
    if bossHazards and bossHazards.addShockwave then
      bossHazards.addShockwave(world, {
        x = e.x, y = e.y, radius = 20, maxRadius = 260, speed = 6.2,
        damage = floor(baseDmg * 0.35 + 0.5), knockback = 36, color = "#c8f560", colorRgb = "200, 245, 96",
      })
    end
    emitLightFlash(e.x, e.y, 280, 0.78, 0.96, 0.38, 0.82, 24)
    syncBodyHitNodes(e)
    return
  end

  local dx = player.x - e.x
  local dy = player.y - e.y
  local dist = max(1, sqrt(dx * dx + dy * dy))
  local isP2 = (e.phase == 2)

  -- Sync crater open/close transitions every tick
  updateCraters(e, dt60)

  -- 3. Active FSM States
  if st == "PHASE_TRANSITION" then
    e.actionTimer = e.actionTimer - dt60
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 72)))
    e.morphProgress = smoothstep(p)
    e.jawOpen = lerp(0.55, 0.92, sin(p * PI))
    solveCrawlChain(e, dt60, 28 + sin(p * PI) * 26, 0.35, 0.25, fc)
    if cam and cam.triggerShake then cam.triggerShake(2.4) end
    if e.actionTimer <= 0 then
      e.morphProgress = 1.0
      e.jawOpen = 0.62
      e.cinematicCompletedPhase = max(e.cinematicCompletedPhase or 1, 2)
      e.actionState = "CHASE"
      e.skillCooldown = 22
    end

  elseif st == "BURROW_DIVE" then
    e.actionTimer = e.actionTimer - dt60
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 22)))
    e.jawOpen = 0.0
    e.isTargetable = false
    applyDivePose(e, e.diveX or e.x, e.diveY or e.y, p)
    if e.actionTimer <= 0 then
      e.actionState = "BURROW_CHASE"
      e.actionTimer = isP2 and 38 or 48
      e.maxActionTimer = e.actionTimer
      e.isSubmerged = true
      e.craterA.targetOpen = 0
      clearCrestTrail(e)
      pushCrestTrail(e, dt60)
      if audioMod and audioMod.play then audioMod.play("altar_stone_thud", 0.65, { pitch = 0.68 }) end
    end

  elseif st == "BURROW_CHASE" then
    e.actionTimer = e.actionTimer - dt60
    e.isSubmerged = true
    e.isTargetable = false
    local chaseSpd = (e.speed or M.CONFIG.speed) * (isP2 and 3.0 or 2.55)
    local ang = atan2(dy, dx)
    e.angle = ang
    e.facing = (cos(ang) >= 0) and 1 or -1
    e.x = e.x + cos(ang) * chaseSpd * dt60
    e.y = e.y + sin(ang) * chaseSpd * dt60
    pushCrestTrail(e, dt60)
    local chasedFor = (e.maxActionTimer or 48) - e.actionTimer
    if (chasedFor >= 22 and dist < 90) or e.actionTimer <= 0 then
      e.actionState = "BREACH_WINDUP"
      e.actionTimer = 46
      e.maxActionTimer = 46
      e.breachX, e.breachY = player.x, player.y
      e.breachLocked = false
      e.activeBreachTel = bossHazards.addTelegraph(world, {
        type = "SAND_BOIL_BREACH",
        x = e.breachX, y = e.breachY,
        radius = 86,
        timer = 46, maxTimer = 46,
        lockFraction = 0.52,
        locked = false,
        damage = 0,
        boss = e,
        followBoss = false,
        isPhase2 = isP2,
        morph = e.morphProgress or 0,
      })
      if audioMod and audioMod.play then audioMod.play("altar_stone_thud", 0.72, { pitch = 0.75 }) end
    end

  elseif st == "BREACH_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 46)))
    e.isSubmerged = true
    e.isTargetable = false
    if p < 0.52 then
      -- Smooth sand-tracking during first 52% of windup (~24f)
      local follow = min(1.0, 0.22 * dt60)
      e.breachX = lerp(e.breachX or player.x, player.x, follow)
      e.breachY = lerp(e.breachY or player.y, player.y, follow)
      e.x = e.breachX
      e.y = e.breachY
      if e.activeBreachTel then
        e.activeBreachTel.x = e.breachX
        e.activeBreachTel.y = e.breachY
        e.activeBreachTel.locked = false
      end
    elseif not e.breachLocked then
      e.breachLocked = true
      if e.activeBreachTel then
        e.activeBreachTel.x = e.breachX
        e.activeBreachTel.y = e.breachY
        e.activeBreachTel.locked = true
      end
      if audioMod and audioMod.play then audioMod.play("charge", 0.65, { pitch = 1.12 }) end
    end
    if e.actionTimer <= 0 then
      e.activeBreachTel = nil
      removeSandTelegraphs(world, e, "SAND_BOIL_BREACH")
      e.actionState = "AMBUSH_BREACH"
      e.actionTimer = 50
      e.maxActionTimer = 50
      e.breachDidStrike = false
      e.x = e.breachX
      e.y = e.breachY
      e.facing = (player.x >= e.x) and 1 or -1
      e.isSubmerged = false
      e.isTargetable = true
      e.jawOpen = 0.0
      e.craterA.x = e.x
      e.craterA.y = e.y + 28
      e.craterA.rx, e.craterA.ry = 76, 30
      e.craterA.open = 0.35
      e.craterA.targetOpen = 1.0
      clearCrestTrail(e)
      applyTowerPose(e, e.x, e.y, e.facing, 0.15, 0, fc)
      if audioMod and audioMod.play then
        audioMod.play("boss", 0.90, { pitch = 0.88 })
        audioMod.play("shatter", 0.72, { pitch = 0.82 })
      end
      if cam and cam.triggerShake then cam.triggerShake(13) end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, e.x, e.y + 18, "#e8c588", 16)
        if isP2 then combat.addHitParticles(world, e.x, e.y + 18, "#c8f560", 10) end
      end
    end

  elseif st == "AMBUSH_BREACH" then
    e.actionTimer = e.actionTimer - dt60
    local maxT = max(1, e.maxActionTimer or 50)
    local elapsed = maxT - e.actionTimer
    local p = clamp01(elapsed / maxT)
    e.isSubmerged = false
    e.isTargetable = true

    if elapsed >= 5 and not e.breachDidStrike then
      e.breachDidStrike = true
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = e.x, y = e.y + 10, radius = 18, maxRadius = 155, speed = 6.5,
          damage = floor(baseDmg * 0.25 + 0.5), knockback = 24,
          color = isP2 and "#c8f560" or "#e8c588", aspectY = 0.65,
        })
      end
      local bdx = player.x - e.x
      local bdy = player.y - e.y
      if bdx * bdx + bdy * bdy <= (86 + (player.radius or 14))^2 then
        local dealt = bossHazards.applyBossPatternDamage(world, player, floor(baseDmg * 0.72 + 0.5), e, {
          source = "AMBUSH_BREACH", bossIFrames = 26, knockback = 28, audioMod = audioMod, cam = cam, shake = 12
        }, combat)
        if dealt > 0 then e.breachHitPlayer = true end
      end
    end

    if elapsed <= 14 then
      local rise = elapsed / 14
      e.jawOpen = smoothstep(rise)
      applyTowerPose(e, e.x, e.y, e.facing or 1, rise, rise * 14, fc)
    elseif elapsed <= 32 then
      e.jawOpen = 0.92
      applyTowerPose(e, e.x, e.y, e.facing or 1, 1.0, 12, fc)
    else
      local blend = smoothstep((elapsed - 32) / 18)
      e.craterA.targetOpen = 0.0
      e.jawOpen = lerp(0.92, isP2 and 0.62 or 0.45, blend)
      applyTowerPose(e, e.x, e.y, e.facing or 1, 1.0, 12 * (1 - blend), fc)
      -- Smooth blend straight into ground crawl chain
      for i = 1, SEG_COUNT do
        local s = e.segments[i]
        local u = (i - 1) / (SEG_COUNT - 1)
        local targetX = e.x + (40 - u * 235) * (e.facing or 1)
        local targetY = e.y + sin(u * PI * 1.9 + 0.5) * 34
        local targetZ = (i <= 4) and lerp(22, 4, (i - 1) / 3) or 0
        s.x = lerp(s.x, targetX, blend * 0.45)
        s.y = lerp(s.y, targetY, blend * 0.45)
        s.z = lerp(s.z, targetZ, blend * 0.45)
        s.submerged = (s.z < -12)
      end
      renderer.BODY_PARTS.recomputeProjectedChain(e.segments)
      for i = 1, SEG_COUNT do
        e.segments[i].angle = atan2(e.segments[i].ty, e.segments[i].tx)
      end
    end

    if e.actionTimer <= 0 then
      e.breachChainsLeft = (e.breachChainsLeft or 1) - 1
      if e.breachChainsLeft > 0 then
        -- Phase 2 chain directly into another dive & breach!
        e.actionState = "BURROW_DIVE"
        e.actionTimer = 18
        e.maxActionTimer = 18
        e.diveX, e.diveY = e.x, e.y
        e.craterA.x, e.craterA.y = e.x, e.y + 18
        e.craterA.targetOpen = 1.0
        e.isTargetable = false
        e.jawOpen = 0.0
      elseif isP2 and not e.breachHitPlayer then
        e.craterA.targetOpen = 0.0
        enterStateStaggered(e, 75)
      else
        e.craterA.targetOpen = 0.0
        enterStateRecovery(e, 42)
      end
    end

  elseif st == "LEAP_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    e.jawOpen = 0.0
    local wp = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 28)))
    solveCrawlChain(e, dt60, lerp(16, 48, wp), 0.12, 0.22, fc)
    if e.actionTimer <= 0 then
      e.actionState = "DUNE_LEAP"
      e.actionTimer = isP2 and 46 or 52
      e.maxActionTimer = e.actionTimer
      e.isTargetable = false
      e.isSubmerged = false
      e.jawOpen = 0.0
      if audioMod and audioMod.play then audioMod.play("boss", 0.78, { pitch = 1.12 }) end
    end

  elseif st == "DUNE_LEAP" then
    e.actionTimer = e.actionTimer - dt60
    local maxT = max(1, e.maxActionTimer or 52)
    local p = clamp01(1 - (e.actionTimer / maxT))
    e.isTargetable = false
    e.isSubmerged = false
    e.jawOpen = 0.0
    local leapProg = lerp(0.06, 1.04, p)
    M.applyLeapArcPose(e, e.leapStartX, e.leapStartY, e.leapLandX, e.leapLandY, leapProg, 140)

    if p >= 0.44 and e.craterB.targetOpen < 0.5 then
      e.craterB.targetOpen = 1.0
      e.craterB.open = max(e.craterB.open or 0, 0.20)
    end
    if p >= 0.65 then
      e.craterA.targetOpen = 0.0
    end

    -- Phase 2: spill 3 acid-gold bile puddles beneath the leap trajectory
    if isP2 then
      local thresholds = { 0.28, 0.50, 0.72 }
      local nxtIdx = (e.leapPuddleIdx or 0) + 1
      if nxtIdx <= 3 and p >= thresholds[nxtIdx] then
        e.leapPuddleIdx = nxtIdx
        local pxP = lerp(e.leapStartX, e.leapLandX, thresholds[nxtIdx])
        local pyP = lerp(e.leapStartY, e.leapLandY, thresholds[nxtIdx])
        spawnBilePuddle(world, e, pxP, pyP, 44, 240, 12)
        if combat and combat.addHitParticles then
          combat.addHitParticles(world, pxP, pyP, "#c8f560", 8)
        end
      end
    end

    -- Single impact trigger at p >= 0.88
    if p >= 0.88 and not e.leapLanded then
      e.leapLanded = true
      e.activeLeapTel = nil
      removeSandTelegraphs(world, e, "SAND_LEAP_LAND")
      local lx, ly = e.leapLandX, e.leapLandY
      if audioMod and audioMod.play then
        audioMod.play("altar_stone_thud", 0.96, { pitch = 0.74 })
        audioMod.play("boss", 0.82, { pitch = 0.92 })
      end
      if cam and cam.triggerShake then cam.triggerShake(16) end
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = lx, y = ly, radius = 22, maxRadius = 270, speed = 7.4,
          damage = floor(baseDmg * 0.36 + 0.5), knockback = 32, color = "#e8c588", aspectY = 0.58,
        })
        if isP2 then
          e.delayedActions[#e.delayedActions + 1] = {
            timer = 14,
            fn = function()
              if (e.hp or 0) <= 0 or e.dead then return end
              bossHazards.addShockwave(world, {
                x = lx, y = ly, radius = 20, maxRadius = 310, speed = 8.2,
                damage = floor(baseDmg * 0.30 + 0.5), knockback = 28, color = "#c8f560", colorRgb = "200, 245, 96", aspectY = 0.58,
              })
              if audioMod and audioMod.play then audioMod.play("acid", 0.78, { pitch = 0.88 }) end
            end
          }
        end
      end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, lx, ly, "#e8c588", 18)
        if isP2 then combat.addHitParticles(world, lx, ly, "#c8f560", 12) end
      end
      local ldx, ldy = player.x - lx, player.y - ly
      if ldx * ldx + ldy * ldy <= (96 + (player.radius or 14))^2 then
        bossHazards.applyBossPatternDamage(world, player, floor(baseDmg * 0.80 + 0.5), e, {
          source = "DUNE_LEAP", bossIFrames = 26, knockback = 34, audioMod = audioMod, cam = cam, shake = 14
        }, combat)
      end
    end

    if e.actionTimer <= 0 then
      e.x = e.leapLandX
      e.y = e.leapLandY
      e.craterA.targetOpen = 0.0
      e.craterB.targetOpen = 0.0
      M.seedBodyBehindHead(e, 20)
      enterStateRecovery(e, 46)
    end

  elseif st == "COIL_DASH_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.45
    e.jawOpen = 0.45
    solveCrawlChain(e, dt60, 24, 0.35, 0.30, fc)
    if e.actionTimer <= 0 then
      removeSandTelegraphs(world, e, "SAND_COIL_LANE")
      e.actionState = "SERPENT_COIL_DASH"
      e.actionTimer = isP2 and 30 or 38
      e.maxActionTimer = e.actionTimer
      e.coilDashHit = false
      e.jawOpen = 0.80
      if audioMod and audioMod.play then audioMod.play("boss", 0.72, { pitch = 1.18 }) end
    end

  elseif st == "SERPENT_COIL_DASH" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.45
    local maxT = max(1, e.maxActionTimer or 38)
    local p = clamp01(1 - (e.actionTimer / maxT))
    local spd = (e.speed or M.CONFIG.speed) * (isP2 and 5.1 or 4.2)
    local baseAng = e.coilDashAngle or 0
    local weave = sin(p * TAU) * 0.62
    local moveAng = baseAng + weave
    e.angle = moveAng
    e.facing = (cos(baseAng) >= 0) and 1 or -1
    e.x = e.x + cos(moveAng) * spd * dt60
    e.y = e.y + sin(moveAng) * spd * dt60
    solveCrawlChain(e, dt60, 14, 0.42, 0.38, fc)

    -- Single sweep hit check per pass across segments 1..10
    if not e.coilDashHit then
      local pr = player.radius or 14
      for i = 1, 10 do
        local s = e.segments[i]
        if s then
          local hdx, hdy = player.x - s.x, player.y - s.y
          local rSum = pr + (s.radius or 24) * 0.85
          if hdx * hdx + hdy * hdy <= rSum * rSum then
            e.coilDashHit = true
            bossHazards.applyBossPatternDamage(world, player, floor(baseDmg * 0.58 + 0.5), e, {
              source = "SERPENT_COIL_DASH", bossIFrames = 24, knockback = 24, audioMod = audioMod, cam = cam, shake = 9
            }, combat)
            break
          end
        end
      end
    end

    if e.actionTimer <= 0 then
      e.coilPassesLeft = (e.coilPassesLeft or 1) - 1
      if e.coilPassesLeft > 0 then
        e.actionState = "COIL_DASH_PIVOT"
        e.actionTimer = isP2 and 12 or 16
        e.maxActionTimer = e.actionTimer
        local newAng = atan2(player.y - e.y, player.x - e.x)
        e.coilDashAngle = newAng
        e.facing = (cos(newAng) >= 0) and 1 or -1
        bossHazards.addTelegraph(world, {
          type = "SAND_COIL_LANE",
          x = e.x, y = e.y,
          angle = newAng,
          length = 380,
          width = 78,
          timer = e.actionTimer,
          maxTimer = e.actionTimer,
          damage = 0,
          boss = e,
          followBoss = true,
          isPhase2 = isP2,
          morph = e.morphProgress or 0,
        })
      else
        e.damageMitigation = 0
        enterStateRecovery(e, 30)
      end
    end

  elseif st == "COIL_DASH_PIVOT" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.45
    solveCrawlChain(e, dt60, 20, 0.25, 0.22, fc)
    if e.actionTimer <= 0 then
      removeSandTelegraphs(world, e, "SAND_COIL_LANE")
      e.actionState = "SERPENT_COIL_DASH"
      e.actionTimer = isP2 and 30 or 38
      e.maxActionTimer = e.actionTimer
      e.coilDashHit = false
    end

  elseif st == "BILE_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 30)))
    local ang = atan2(dy, dx)
    e.angle = ang
    e.facing = (cos(ang) >= 0) and 1 or -1
    e.jawOpen = lerp(0.55, 0.96, p)
    solveCrawlChain(e, dt60, lerp(24, 82, smoothstep(p)), 0.14, 0.18, fc)
    if e.actionTimer <= 0 then
      e.actionState = "ACID_BILE_BARRAGE"
      e.actionTimer = isP2 and 54 or 38
      e.maxActionTimer = e.actionTimer
      e.bileShotCd = 0
      e.bileFired = 0
    end

  elseif st == "ACID_BILE_BARRAGE" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    local ang = atan2(dy, dx)
    e.angle = ang
    e.facing = (cos(ang) >= 0) and 1 or -1
    e.jawOpen = 0.88 + sin(fc * 0.45) * 0.08
    solveCrawlChain(e, dt60, 82 + sin(fc * 0.2) * 3, 0.18, 0.18, fc)

    e.bileShotCd = (e.bileShotCd or 0) - dt60
    if (e.bileFired or 0) < (e.bileCount or 5) and e.bileShotCd <= 0 then
      e.bileShotCd = 6
      e.bileFired = (e.bileFired or 0) + 1
      local total = e.bileCount or 5
      local spread = ((e.bileFired - (total + 1) * 0.5) / max(1, total * 0.5)) * 0.72
      local shotAng = ang + spread
      local targetDist = max(120, min(330, dist + ((e.bileFired % 2 == 0) and 42 or -28)))
      local tx = e.x + cos(shotAng) * targetDist
      local ty = e.y + sin(shotAng) * targetDist
      spawnBileGlob(world, bossHazards, e, tx, ty, isP2 and 36 or 40, floor(baseDmg * 0.42 + 0.5), isP2)
      if audioMod and audioMod.play then audioMod.play("acid", 0.56, { pitch = 0.96 + (e.bileFired % 3) * 0.08 }) end
    end

    if e.actionTimer <= 0 then
      enterStateRecovery(e, 28)
    end

  elseif st == "STAGGERED_EXPOSED" then
    e.actionTimer = e.actionTimer - dt60
    e.isSubmerged = false
    e.isTargetable = true
    e.isExposed = true
    e.damageMitigation = 0
    e.damageTakenMult = 1.35
    e.jawOpen = 0.24 + sin(fc * 0.24) * 0.08
    solveCrawlChain(e, dt60, 8 + sin(fc * 0.22) * 2.5, 0.06, 0.10, fc)
    if e.actionTimer <= 0 then
      e.isExposed = false
      e.damageTakenMult = 1.0
      e.actionState = "CHASE"
      e.skillCooldown = isP2 and 24 or 32
    end

  elseif st == "RECOVERY" then
    e.actionTimer = e.actionTimer - dt60
    e.isSubmerged = false
    e.isTargetable = true
    e.isExposed = false
    e.damageMitigation = 0
    e.damageTakenMult = 1.0
    solveCrawlChain(e, dt60, 22, 0.16, 0.14, fc)
    if e.actionTimer <= 0 then
      e.actionState = "CHASE"
      e.skillCooldown = isP2 and 22 or 30
    end

  else -- CHASE
    e.isSubmerged = false
    e.isTargetable = true
    e.isExposed = false
    e.damageMitigation = 0
    e.damageTakenMult = 1.0
    local targetAng = atan2(dy, dx)
    local slitherOff = sin(fc * 0.09) * 0.28
    local desired = targetAng + slitherOff
    e.angle = (e.angle or targetAng) + wrapAngleDiff(desired - (e.angle or targetAng)) * min(1.0, 0.12 * dt60)
    local chaseSpd = (e.speed or M.CONFIG.speed) * (isP2 and 1.18 or 1.0)
    if dist > 64 then
      e.x = e.x + cos(e.angle) * chaseSpd * dt60
      e.y = e.y + sin(e.angle) * chaseSpd * dt60
    end
    e.facing = (cos(targetAng) >= 0) and 1 or -1
    e.jawOpen = isP2 and (0.58 + sin(fc * 0.14) * 0.10) or (0.36 + sin(fc * 0.10) * 0.08)
    solveCrawlChain(e, dt60, 20, 0.24, 0.16, fc)

    e.skillCooldown = (e.skillCooldown or 40) - dt60
    if e.skillCooldown <= 0 then
      local sk = selectNextSkill(e, dist)
      startAttack(world, player, e, sk, bossHazards, audioMod)
    end
  end

  syncBodyHitNodes(e)
end

function M.draw(e, frameCount, world)
  if not e then return end
  if e.phaseCinematic and e.phaseCinematic.morphProgress ~= nil then
    e.morphProgress = e.phaseCinematic.morphProgress
  end
  renderer.draw(e, frameCount, world)
end

-- ============================================================================
-- Self-Contained Unit Test (invoked inside main.lua's apophis pcall — 0 new locals in main.lua)
-- ============================================================================
function M.runUnitTest()
  local worldMod = require("src.state.world")
  local playerMod = require("src.entities.player")
  local spawner = require("src.entities.spawner")
  local bossRegistry = require("src.entities.bosses.bossRegistry")
  local bossHazards = require("src.systems.bossHazards")
  local combat = require("src.systems.combat")
  local projectiles = require("src.systems.projectiles")
  local weapons = require("src.systems.weapons")
  local persistentAreas = require("src.systems.persistentAreas")
  local enemyLifecycle = require("src.systems.enemyLifecycle")
  local shadowSystem = require("src.render.shadowSystem")

  local mockCam = {
    x = -640, y = -360, viewW = 1280, viewH = 720, camViewW = 1280, camViewH = 720, zoom = 1.0, baseZoom = 1.0,
    triggerShake = function() end,
  }
  local function hasNaN(boss)
    for i = 1, SEG_COUNT do
      local s = boss.segments[i]
      if (s.x ~= s.x) or (s.y ~= s.y) or (s.z ~= s.z) or (s.angle ~= s.angle) then
        return true
      end
    end
    return false
  end

  -- 1. Registry + CONFIG check
  assert(bossRegistry.getBossModule(5) == M, "bossRegistry[5] must return apophis module")
  local cfg = bossRegistry.getConfig(5)
  assert(cfg.bossId == 5 and cfg.hp == 62000 and cfg.radius == 44 and cfg.speed == 1.65 and cfg.damage == 68 and cfg.xp == 850 and cfg.knockbackMult == 0.05, "CONFIG mismatch")

  -- 2. Spawn + 360f SPAWN_INTRO -> CHASE via updateSpawnIntro (0.15x world slow-mo)
  local w = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
  playerMod.reset("KNIGHT")
  local p = playerMod.player
  p.x, p.y = 0, 0
  p.iFrames = 999999; p.bossIFrames = 999999
  local b = spawner.spawnBoss(w, p, 5, nil, mockCam, combat)
  assert(b and b.bossId == 5 and b.actionState == "SPAWN_INTRO", "Apophis must start in SPAWN_INTRO")
  assert(b.introDuration == 360 and b.segments and #b.segments == 16, "16 segments + 360f intro")
  assert(b.bodyHitNodes and #b.bodyHitNodes == 4, "4 bodyHitNodes required")
  for i = 1, 4 do assert(b.bodyHitNodes[i].id == b.id and b.bodyHitNodes[i].isBossBodyNode == true, "body node id mismatch") end

  local startFrame = w.frameCount or 0
  for f = 1, 365 do
    if b.actionState ~= "SPAWN_INTRO" then break end
    bossPhaseCinematic.updateSpawnIntro(w, p, mockCam, 1.0, nil, f)
  end
  assert(b.actionState == "CHASE" and b.isTargetable == true and not b.isSubmerged, "intro must transition cleanly to CHASE")
  assert((w.frameCount or 0) - startFrame < 80, "world frameCount must run at 0.15x slow-mo during intro")
  assert(not hasNaN(b), "no NaNs after intro")

  -- 3. Strict Damage Deduplication across head + all 4 bodyHitNodes
  local function resetCluster()
    b.hp = 62000; b.maxHp = 62000; b.hitFlash = 0; b.axeHitCd = 0; b.orbitalHitCd = 0
    b.acidStacks = 0; b.acidStackTimer = 0; b.acidBurnTimer = 0; b.fireBurnTimer = 0
    b.damageMitigation = 0; b.damageTakenMult = 1.0; b.isExposed = false
    b.isTargetable = true; b.isSubmerged = false; b.actionState = "CHASE"
    b.x, b.y = 0, 0
    for i = 1, SEG_COUNT do b.segments[i].x = 0; b.segments[i].y = 0; b.segments[i].z = 0; b.segments[i].submerged = false end
    syncBodyHitNodes(b)
    w.grid:rebuild(w.enemies)
    p.x, p.y = 0, 0; p.critChance = 0; p.nonCritDamageMult = 1.0; p.damage = 100
    p.axeCount = 0; p.orbitals = 0; p.auraLvl = 0; p.evolvedAxe = false; p.evolvedAura = false; p.evolvedOrbitals = false
    p.weapons = {}
    w.bullets = {}; w.acidPuddles = {}; w.damageTexts = {}; w.particles = {}
  end

  -- 3A. STAFF (pierce 5)
  resetCluster()
  w.bullets = { { type = "STAFF", x = 0, y = 0, vx = 0, vy = 0, radius = 14, damage = 100, pierce = 5, hitIds = {}, life = 10 } }
  projectiles.update(w, p, 1.0, combat, nil, nil, mockCam)
  assert(62000 - b.hp == 100, "STAFF must hit Apophis once (got " .. tostring(62000 - b.hp) .. ")")

  -- 3B. SWORD (pierce 4)
  resetCluster()
  w.bullets = { { type = "SWORD", x = 0, y = 0, vx = 0, vy = 0, radius = 14, damage = 100, pierce = 4, hitIds = {}, life = 10 } }
  projectiles.update(w, p, 1.0, combat, nil, nil, mockCam)
  assert(62000 - b.hp == 100, "SWORD must hit Apophis once (got " .. tostring(62000 - b.hp) .. ")")

  -- 3C. HAMMER (AoE, no erroneous 2x sub-target bonus!)
  resetCluster()
  p.damage = 100; p.weapons = { { type = "HAMMER", cooldown = 10, timer = 10, damageMult = 1.0, count = 1 } }
  weapons.fireWeapons(w, p, playerMod, 1.0, nil, mockCam, combat, nil, nil)
  -- At (0,0) with slamDist=42 and radius=76: dist=42 > 34.2 (sweetSpot=1.0), bossAdr=1.25 -> 100 * 2.0 * 1.25 = 250 (NOT 500!)
  local hammerLoss = 62000 - b.hp
  assert(hammerLoss == 250, "HAMMER must hit once without subtarget 2x bonus (got " .. tostring(hammerLoss) .. ")")

  -- 3D. AXE
  resetCluster()
  p.x, p.y = -48, 0; p.axeCount = 1; p.axeRadius = 56; p.axeAngle = 0; p.axeDamageMult = 1.0; p.axeDrawTimer = 0
  weapons.updateSpinningAxes(w, p, 1.0, nil, combat, nil)
  local axeLoss = 62000 - b.hp
  assert(axeLoss > 0 and axeLoss <= 160, "AXE must hit once (got " .. tostring(axeLoss) .. ")")

  -- 3E. POTION shatter + puddle (shatter applies 1 acidStack (+6%) before damage -> 106, NOT 530!)
  resetCluster()
  w.bullets = { { type = "POTION", x = 0, y = 0, vx = 0, vy = 0, targetX = 0, targetY = 0, radius = 8, damage = 100, puddleRadius = 50, puddleDuration = 120, life = 0 } }
  projectiles.update(w, p, 1.0, combat, nil, nil, mockCam)
  assert(62000 - b.hp == 106, "POTION shatter must hit once with 1 acid stack (got " .. tostring(62000 - b.hp) .. ")")
  local hpAfterShatter = b.hp
  w.acidPuddles[1].tickTimer = 20
  persistentAreas.update(w, p, 0.1, combat, nil, nil, mockCam)
  local pudLoss = hpAfterShatter - b.hp
  assert(pudLoss > 0 and pudLoss < 40, "POTION puddle tick must hit once (got " .. tostring(pudLoss) .. ")")

  -- 3F. AURA
  resetCluster()
  p.auraLvl = 1; p.auraTimer = 26
  weapons.updateAuraAndOrbitals(w, p, 0.1, nil, combat, nil)
  assert(62000 - b.hp == 45, "AURA must hit once (got " .. tostring(62000 - b.hp) .. ")")

  -- 3G. ORBITAL
  resetCluster()
  p.orbitals = 1; p.orbitalAngle = 0; p.orbitalRadius = 10; p.orbitalDamageMult = 1.0
  weapons.updateAuraAndOrbitals(w, p, 0.1, nil, combat, nil)
  assert(62000 - b.hp == 145, "ORBITAL must hit once (got " .. tostring(62000 - b.hp) .. ")")

  -- 3H. Exposed +35% via bodyHitNode
  resetCluster()
  enterStateStaggered(b, 60)
  combat.applyEnemyDamage(w, p, b.bodyHitNodes[2], 100, 0, 1, 0, false, nil, "TEST")
  assert(62000 - b.hp == 135, "STAGGERED_EXPOSED +35% must work via bodyHitNode (got " .. tostring(62000 - b.hp) .. ")")

  -- 4. Exercise all 4 attacks P1 & P2 + Ecdise <50%
  local function stepFrames(n)
    for _ = 1, n do
      M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
      bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    end
  end

  -- Attack 1: AMBUSH_BREACH (P1)
  resetCluster(); p.x, p.y = 220, 0
  startAttack(w, p, b, "AMBUSH_BREACH", bossHazards, nil)
  stepFrames(180)
  assert(not hasNaN(b) and b.isSubmerged == false, "AMBUSH_BREACH P1 clean finish")

  -- Attack 2: DUNE_LEAP (P1) — verify shadow active during leap!
  resetCluster(); p.x, p.y = 280, 0
  startAttack(w, p, b, "DUNE_LEAP", bossHazards, nil)
  stepFrames(40)
  assert(b.actionState == "DUNE_LEAP" and b.isTargetable == false, "DUNE_LEAP state active")
  assert(shadowSystem.isBossShadowActive(w) == true, "DUNE_LEAP shadow must stay active")
  stepFrames(90)
  assert(not hasNaN(b) and b.leapLanded == true, "DUNE_LEAP P1 landed cleanly")

  -- Attack 3: SERPENT_COIL_DASH (P1 = 2 passes, targetable @ 45% mitigation)
  resetCluster(); p.x, p.y = 240, 0
  startAttack(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil)
  stepFrames(30)
  assert(b.actionState == "SERPENT_COIL_DASH" and b.isTargetable == true and b.damageMitigation == 0.45, "COIL_DASH targetable @ 45% mitigation")
  stepFrames(140)
  assert(b.damageMitigation == 0 and not hasNaN(b), "COIL_DASH P1 cleans mitigation")

  -- Attack 4: ACID_BILE_BARRAGE (P1 = 5 globs -> bile puddles)
  resetCluster(); p.x, p.y = 220, 0; w.bossProjectiles = {}; w.acidPuddles = {}
  startAttack(w, p, b, "ACID_BILE_BARRAGE", bossHazards, nil)
  stepFrames(120)
  assert(b.bileFired == 5, "ACID_BILE_BARRAGE P1 must fire 5 globs (got " .. tostring(b.bileFired) .. ")")
  local hasBilePuddle = false
  for i = 1, #w.acidPuddles do if w.acidPuddles[i].isApophisBile then hasBilePuddle = true end end
  assert(hasBilePuddle, "BILE_LOB must create isApophisBile puddle")

  -- Phase 2 Transition (<50% HP)
  resetCluster(); b.hp = floor(b.maxHp * 0.42); b.hasTransitionedP2 = false; b.phase = 1; b.morphProgress = 0
  stepFrames(90)
  assert(b.phase == 2 and b.hasTransitionedP2 == true and b.isEnraged == true and b.morphProgress >= 0.99, "P2 Ecdise transition failed")

  -- Attack 1 P2: chain breach miss (player dodges after sand lock) -> STAGGERED_EXPOSED
  b.actionState = "CHASE"; p.x, p.y = 220, 0
  startAttack(w, p, b, "AMBUSH_BREACH", bossHazards, nil)
  b.breachChainsLeft = 1
  local sawStagger = false
  for _ = 1, 180 do
    if b.breachLocked then p.x = (b.breachX or 0) + 320; p.y = (b.breachY or 0) end
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    if b.actionState == "STAGGERED_EXPOSED" and b.isExposed == true and abs(b.damageTakenMult - 1.35) < 1e-3 then
      sawStagger = true; break
    end
  end
  assert(sawStagger, "P2 missed AMBUSH_BREACH must enter STAGGERED_EXPOSED (+35%)")

  -- Attack 2 P2: 3 bile puddles + double wave
  b.actionState = "CHASE"; b.isExposed = false; b.damageTakenMult = 1.0; p.x, p.y = 300, 0
  w.acidPuddles = {}; w.bossShockwaves = {}
  startAttack(w, p, b, "DUNE_LEAP", bossHazards, nil)
  stepFrames(110)
  assert(#w.acidPuddles >= 3, "P2 DUNE_LEAP must spill 3 bile puddles (got " .. tostring(#w.acidPuddles) .. ")")

  -- Attack 4 P2: 8 bile globs
  b.actionState = "CHASE"; p.x, p.y = 220, 0; w.bossProjectiles = {}
  startAttack(w, p, b, "ACID_BILE_BARRAGE", bossHazards, nil)
  stepFrames(140)
  assert(b.bileFired == 8, "ACID_BILE_BARRAGE P2 must fire 8 globs (got " .. tostring(b.bileFired) .. ")")

  -- 5. 2400-frame autonomous sim: zero NaNs & healthy targetable uptime (50%..88%)
  b.actionState = "CHASE"; b.skillCooldown = 10; b.consecutiveSubmerged = 0; p.x, p.y = 240, 0
  local targetableFrames = 0
  for f = 1, 2400 do
    p.x = cos(f * 0.025) * 260
    p.y = sin(f * 0.025) * 200
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    assert(not hasNaN(b), "NaN detected during 2400f sim at frame " .. f)
    if b.isTargetable then targetableFrames = targetableFrames + 1 end
  end
  local uptime = targetableFrames / 2400
  assert(uptime >= 0.50 and uptime <= 0.88, "Targetable uptime out of expected window: " .. tostring(uptime))

  -- 6. Cleanup bodyHitNodes on boss death via enemyLifecycle.updateAll
  local savedNodes = {}
  for i = 1, #b.bodyHitNodes do savedNodes[i] = b.bodyHitNodes[i] end
  b.hp = 0
  local mockWorldMod = { ENEMIES = { enemies = {}, miniBosses = {} }, SQUADS = {} }
  enemyLifecycle.updateAll(w, mockWorldMod, p, 1.0, combat, nil, mockCam)
  for i = 1, #savedNodes do
    assert(savedNodes[i].dead == true and savedNodes[i].isTargetable == false, "bodyHitNode not cleaned up on boss death")
  end
  assert(#w.enemies == 0, "world.enemies must be empty after Apophis death (got " .. tostring(#w.enemies) .. ")")

  playerMod.reset("KNIGHT")
  return true
end

return M
