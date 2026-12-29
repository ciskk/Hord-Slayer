-- Boss 5: Apófis, o Devorador das Dunas (Phase 4B)
-- Complete FSM, 16-segment cohesive physics chain, 4-act SPAWN_INTRO (360f), <50% Ecdise transition,
-- DEATH_COLLAPSE (120f 3-beat physical collapse + fossil burial), Kael Phantom Veil stealth respect, deduplicated bodyHitNodes, and all 7 attacks:
--   1. AMBUSH_BREACH (burrow dive -> seismic chase -> boiling sand lock -> vertical ambush; P2 chain + stagger)
--   2. DUNE_LEAP (parabolic leap zMax=140 with dual stencil craters; P2 spills 3 bile puddles + double wave)
--   3. SERPENT_COIL_DASH (2x S-curve sweeping passes targetable @ 45% mitigation; P2 3x faster passes)
--   4. ACID_BILE_BARRAGE (reared cobra stance lobbing 5 BILE_LOB -> acidPuddles; P2 8 globs)
--   5. QUICKSAND_MAW (spiral funnel r=250 pulling player 3.15s; 8% HP breaks posture -> 150f stagger, else r=95 bite)
--   6. BROOD_SPAWN (invokes 2-3 juvenile STALKER hpMult=0.45 xp=0, cap 3 alive, respects Kael invisibility)
--   7. DESERT_CATACLYSM (P2 climax: peripheral storm ring r~400 -> 3 rapid breaches + center leap -> 210f stagger)

local mats = require("src.render.bosses.apophisMaterials")
local renderer = require("src.render.bosses.apophisRenderer")
local intro = require("src.render.bosses.apophisIntro")
local bossPhaseCinematic = require("src.systems.bossPhaseCinematic")
local groundCracks = require("src.render.groundCracks")
local waves = require("src.systems.waves")
local i18n = require("src.core.i18n")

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

local BODY_NODE_SEGS = { 3, 5, 7, 9, 11, 13, 15, 16 }
local CREST_TRAIL_CAP = 26
local LEAP_SEG_STEP = 0.058
M.INTRO_AUDIO = {
  a = { pitch = 0.68 },
  b = { pitch = 0.74 },
  c = { pitch = 0.80 },
}
M.DEATH_DURATION = 390
M.DEATH_ACT1_END = 84
M.DEATH_ACT2_END = 186
M.DEATH_ACT3_END = 288
M.DEATH_ARENA_SWAP_FRAME = 234
M.DEATH_SKIP_MIN_FRAMES = 90
M.DEATH_SKIP_FADE_FRAMES = 18
M.DEATH_AUDIO = {
  shatter = { pitch = 0.72 },
  roar = { pitch = 0.66 },
  rumble = { pitch = 0.78 },
  collapse = { noJitter = true },
  sandstorm = { noJitter = true },
  ashOmen = { noJitter = true },
  charge = {
    { pitch = 0.86 },
    { pitch = 0.96 },
    { pitch = 1.08 },
    { pitch = 1.22 },
  },
  thud = {
    { pitch = 0.64 },
    { pitch = 0.74 },
    { pitch = 0.78 },
    { pitch = 0.84 },
  },
  cascadeShatter = { pitch = 0.78 },
}

M.CONFIG = {
  bossId = 5,
  name = "Apófis, o Devorador das Dunas",
  title = "APÓFIS",
  subtitle = "O DEVORADOR DAS DUNAS",
  hp = 46500,
  radius = 44,
  speed = 1.65,
  damage = 51,
  xp = 850,
  color = "#d4a656",
  knockbackMult = 0.05,
  introDuration = intro.INTRO_DURATION,
  deathDuration = M.DEATH_DURATION,
  breachWindupF1 = 55,
  breachWindupF2 = 60,
  breachLockFracF1 = 0.43,
  breachLockFracF2 = 0.40,
  cataclysmBreachWindup = 50,
  cataclysmBreachLockFrac = 0.40,
}

local function wrapAngleDiff(a)
  while a > PI do a = a - TAU end
  while a < -PI do a = a + TAU end
  return a
end

-- Zero-GC bounded linear movement helper attached on M (zero extra upvalues in M.update)
function M.moveTowardBounded(x, y, tx, ty, maxStep)
  local sx = x or 0
  local sy = y or 0
  local ex = tx or sx
  local ey = ty or sy
  local dx = ex - sx
  local dy = ey - sy
  local d2 = dx * dx + dy * dy
  local ms = max(0, maxStep or 0)
  if d2 <= ms * ms or d2 <= 1e-8 then
    return ex, ey, sqrt(d2), true
  end
  local d = sqrt(d2)
  local inv = ms / d
  return sx + dx * inv, sy + dy * inv, ms, false
end

local function updateFacingHysteresis(e, ang, threshold)
  local thr = threshold or 0.26
  local ca = cos(ang or 0)
  if ca > thr then
    e.facing = 1
  elseif ca < -thr then
    e.facing = -1
  elseif e.facing ~= 1 and e.facing ~= -1 then
    e.facing = (ca >= 0) and 1 or -1
  end
  return e.facing
end

local function syncSegFlipsToFacing(e)
  if not e then return end
  local f = (e.facing == -1) and -1 or 1
  if not e.segFlip then
    e.segFlip = { f,f,f,f,f,f,f,f,f,f,f,f,f,f,f,f }
  else
    for i = 1, SEG_COUNT do e.segFlip[i] = f end
  end
  if not e.segFlipFrom then
    e.segFlipFrom = { f,f,f,f,f,f,f,f,f,f,f,f,f,f,f,f }
  else
    for i = 1, SEG_COUNT do e.segFlipFrom[i] = f end
  end
  if not e.segFlipProg then
    e.segFlipProg = { 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1 }
  else
    for i = 1, SEG_COUNT do e.segFlipProg[i] = 1.0 end
  end
  e.visualFlipY = f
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
    trail[i] = { x = 0, y = 0, r = 24, ang = 0, age = 0 }
  end
  return trail
end

local function clearCrestTrail(e)
  e.crestTrailCount = 0
  e.crestTrailAcc = 0
end

local function pushCrestTrail(e, dt60)
  if not e.crestTrail then e.crestTrail = allocateCrestTrail() end
  local trail = e.crestTrail
  local cnt = e.crestTrailCount or 0
  local ex, ey = e.x or 0, e.y or 0
  local curAng = e.angle or 0
  for i = 1, cnt do
    trail[i].age = (trail[i].age or 0) + dt60
  end
  if cnt == 0 then
    trail[1].x = ex
    trail[1].y = ey
    trail[1].r = 22
    trail[1].ang = curAng
    trail[1].age = 0
    e.crestTrailCount = 1
    e.crestTrailAcc = 0
    return
  end
  if cnt == 1 then
    local dx = ex - trail[1].x
    local dy = ey - trail[1].y
    if (dx * dx + dy * dy) < 64 then -- wait for 8px real movement
      return
    end
    trail[2].x = ex
    trail[2].y = ey
    trail[2].r = 46
    trail[2].ang = curAng
    trail[2].age = 0
    e.crestTrailCount = 2
    e.crestTrailAcc = 0
    trail[1].r = 18
    return
  end
  -- Keep head point synced every tick
  trail[cnt].x = ex
  trail[cnt].y = ey
  trail[cnt].ang = curAng
  trail[cnt].age = 0
  e.crestTrailAcc = (e.crestTrailAcc or 0) + dt60
  local px, py = trail[cnt - 1].x, trail[cnt - 1].y
  local dpx, dpy = ex - px, ey - py
  if e.crestTrailAcc < 2.2 or (dpx * dpx + dpy * dpy) < 144 then -- ~12px spacing (~300px trench)
    return
  end
  e.crestTrailAcc = 0
  if cnt < CREST_TRAIL_CAP then
    cnt = cnt + 1
    local node = trail[cnt]
    if not node then
      node = { x = ex, y = ey, r = 46, ang = curAng, age = 0 }
      trail[cnt] = node
    else
      node.x = ex
      node.y = ey
      node.r = 46
      node.ang = curAng
      node.age = 0
    end
    e.crestTrailCount = cnt
  else
    -- Shift references zero-GC (26 elements)
    local recycled = trail[1]
    for i = 1, CREST_TRAIL_CAP - 1 do
      trail[i] = trail[i + 1]
    end
    recycled.x = ex
    recycled.y = ey
    recycled.r = 46
    recycled.ang = curAng
    recycled.age = 0
    trail[CREST_TRAIL_CAP] = recycled
  end
  local denom = max(1, e.crestTrailCount - 1)
  for i = 1, e.crestTrailCount do
    trail[i].r = lerp(16, 46, (i - 1) / denom)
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
      radius = max(14, SEG_RADII[segIdx] or 24),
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
      node.radius = max(14, s.radius or SEG_RADII[node.segIndex] or 24)
      node.hp = e.hp
      node.maxHp = e.maxHp
      node.hitFlash = e.hitFlash or 0
      node.isElevated = ((s.z or 0) > 26)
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
  syncSegFlipsToFacing(e)
end

local function captureBreachDescentBuffers(e, headZ)
  local segs = e.segments
  if not segs or #segs < SEG_COUNT then return end
  if not e._poseSnapX then
    e._poseSnapX = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseSnapY = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseSnapZ = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseTgtX  = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseTgtY  = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseTgtZ  = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  end
  local snapX, snapY, snapZ = e._poseSnapX, e._poseSnapY, e._poseSnapZ
  local tgtX, tgtY, tgtZ = e._poseTgtX, e._poseTgtY, e._poseTgtZ
  local faceSign = (e.facing == -1) and -1 or 1
  local backDirX = -faceSign
  local hz = headZ or 20

  for i = 1, SEG_COUNT do
    local s = segs[i]
    snapX[i] = s.x
    snapY[i] = s.y
    snapZ[i] = s.z or 0
  end

  tgtX[1] = e.x or 0
  tgtY[1] = e.y or 0
  tgtZ[1] = hz
  local prevX, prevY = tgtX[1], tgtY[1]
  for i = 2, SEG_COUNT do
    local u = (i - 1) / (SEG_COUNT - 1)
    local spacing = SEG_SPACINGS[i - 1] or 18
    local latSlope = cos(u * PI * 1.85) * 0.62
    local dx, dy = backDirX, latSlope
    local dlen = sqrt(dx * dx + dy * dy)
    dx, dy = dx / dlen, dy / dlen
    tgtX[i] = prevX + dx * spacing
    tgtY[i] = prevY + dy * spacing
    if i <= 6 then
      local hu = 1 - (i - 1) / 6
      tgtZ[i] = hz * (hu * hu * 0.85)
    elseif i >= 14 then
      tgtZ[i] = (i - 13) * 3.0
    else
      tgtZ[i] = 0
    end
    prevX, prevY = tgtX[i], tgtY[i]
  end
  e._breachSnapCaptured = true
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

local function applyQuicksandPeristalsis(e, fc, p)
  local segs = e.segments
  if not segs or #segs < SEG_COUNT then return end
  local headPulse = 38 + sin(fc * 0.26) * 5.5 + p * 6.0
  local s1 = segs[1]
  s1.z = headPulse
  s1.submerged = false
  local prevX, prevY = s1.x, s1.y
  for i = 2, SEG_COUNT do
    local s = segs[i]
    local wave = sin(fc * 0.25 - i * 0.65)
    local baseZ
    if i <= 6 then
      local u = 1 - (i - 1) / 6
      baseZ = headPulse * (u * u * 0.85)
    elseif i >= 14 then
      baseZ = (i - 13) * 3.0
    else
      baseZ = 0
    end
    local dx, dy = s.x - prevX, s.y - prevY
    local dlen = sqrt(dx * dx + dy * dy)
    if dlen > 0.001 then
      local targetSp = (SEG_SPACINGS[i - 1] or 18) + wave * 2.2
      local inv = 1 / dlen
      s.x = prevX + dx * inv * targetSp
      s.y = prevY + dy * inv * targetSp
    end
    s.z = max(0, baseZ + (0.5 + 0.5 * wave) * (6.5 + 4.0 * p))
    s.submerged = false
    prevX, prevY = s.x, s.y
  end
  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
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

local function applyTowerDivePose(e, cx, cy, faceSign, diveProg, headLeanX, timeNow)
  local segs = e.segments
  local crY = cy + 28
  local drop = smoothstep(clamp01(diveProg))
  local sway = sin((timeNow or 0) * 0.10) * (4.0 * (1.0 - drop))
  local zDrop = drop * 172
  local xTighten = 1.0 - drop * 0.45
  for i = 1, SEG_COUNT do
    local s = segs[i]
    local u = (i - 1) / (SEG_COUNT - 1)
    local baseZ
    if u <= 0.66 then
      local v = u / 0.66
      baseZ = lerp(134, 8, v * 0.88 + v * v * 0.12)
    else
      local v = (u - 0.66) / 0.34
      baseZ = lerp(8, -74, v)
    end
    local zVal = max(-96, baseZ - zDrop)
    local arcX = sin(u * 3.0 + 0.44) * 28 * (1 - u * 0.52)
    local leanX = (1 - u) * (16 + (headLeanX or 0) + sway)
    s.x = cx + (arcX + leanX) * faceSign * xTighten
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

-- Exposes deterministic parabolic leap progression helper (C1 continuous, hits z<=12 at p~0.84, ends at 1.04)
function M.evalLeapProg(p)
  local cp = clamp01(p or 0)
  if cp <= 0.82 then
    return cp * 1.17
  end
  local t = clamp01((cp - 0.82) / 0.18)
  local rem = max(0, 1.0 - t)
  return 0.9594 + 0.0806 * (1.0 - rem ^ 2.6)
end

-- Preparatory gather + snout dive windup pose before DUNE_LEAP (zero-GC, attached on M)
function M.applyLeapWindupPose(e, wp, fc)
  local segs = e and e.segments
  if not segs or #segs < SEG_COUNT then return end
  if not e._poseSnapX then
    e._poseSnapX = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseSnapY = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseSnapZ = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  end
  local snapX, snapY, snapZ = e._poseSnapX, e._poseSnapY, e._poseSnapZ
  if not e._leapWindupSnapCaptured then
    for i = 1, SEG_COUNT do
      local s = segs[i]
      snapX[i] = s.x or 0
      snapY[i] = s.y or 0
      snapZ[i] = s.z or 0
    end
    e._leapWindupAnchorX = e.x or 0
    e._leapWindupAnchorY = e.y or 0
    e._leapWindupSnapCaptured = true
  end

  local cp = clamp01(wp or 0)
  local anchorX = e._leapWindupAnchorX or e.x or 0
  local anchorY = e._leapWindupAnchorY or e.y or 0
  local leapAng = e.angle or 0
  if e.leapLandX ~= nil and e.leapLandY ~= nil then
    local ldx = e.leapLandX - anchorX
    local ldy = e.leapLandY - anchorY
    if ldx * ldx + ldy * ldy > 1.0 then
      leapAng = atan2(ldy, ldx)
    end
  end
  e.angle = leapAng
  e.facing = (cos(leapAng) >= 0) and 1 or -1

  local fwdX, fwdY = cos(leapAng), sin(leapAng)
  local perpX, perpY = -fwdY, fwdX
  local wSign = (e.leapCurveSide == -1) and -1 or 1
  local poseBlend = smoothstep(clamp01(cp / 0.25))
  local gather = smoothstep(clamp01(cp / 0.58))
  local dip = smoothstep(clamp01((cp - 0.58) / 0.42))

  local fwdOff = lerp(-12 * gather, 2.0, dip)
  local headX = anchorX + fwdX * fwdOff
  local headY = anchorY + fwdY * fwdOff
  local headZ = lerp(lerp(20, 34, gather), 2.5, dip)
  local tfc = fc or 0

  local s1 = segs[1]
  local vib1 = (cp >= 0.64) and (sin(tfc * 1.45 + 1.1) * 1.4 * dip) or 0
  s1.x = lerp(snapX[1], headX + perpX * vib1, poseBlend)
  s1.y = lerp(snapY[1], headY + perpY * vib1, poseBlend)
  s1.z = lerp(snapZ[1], headZ, poseBlend)
  s1.radius = SEG_RADII[1] or 37
  s1.spacing = SEG_SPACINGS[1] or 21
  s1.submerged = false

  local spacingMult = lerp(lerp(1.0, 0.84, gather), 0.88, dip)
  local latAmp = lerp(10, 24, gather) * lerp(1.0, 0.65, dip)
  local longDist = 0
  for i = 2, SEG_COUNT do
    local s = segs[i]
    local sp = SEG_SPACINGS[i - 1] or 18
    longDist = longDist + sp * ((i <= 13) and spacingMult or 0.94)
    local env = (i <= 13) and clamp01((i - 1) / 3) or clamp01((SEG_COUNT - i) / 3)
    local sWave = sin(((i - 1) / 11) * PI * 1.65)
    local vib = (cp >= 0.64 and i <= 6) and (sin(tfc * 1.45 + i * 1.1) * 1.4 * dip) or 0
    local lat = wSign * latAmp * env * sWave + vib
    local tx = headX - fwdX * longDist + perpX * lat
    local ty = headY - fwdY * longDist + perpY * lat
    local tz
    if i <= 5 then
      local u = 1 - (i - 1) / 5
      local uArc = (i - 1) / 5
      tz = lerp(headZ * (u ^ 1.4), 22 * sin(uArc * PI), dip)
    elseif i <= 13 then
      tz = lerp(0, 6.0 * sin(((i - 5) / 8) * PI), gather * (1 - dip * 0.5))
    else
      tz = 0
    end
    s.x = lerp(snapX[i], tx, poseBlend)
    s.y = lerp(snapY[i], ty, poseBlend)
    if i >= 14 and cp >= 0.25 then
      s.z = 0
    else
      s.z = lerp(snapZ[i], tz, poseBlend)
    end
    s.radius = SEG_RADII[i] or 16
    s.spacing = SEG_SPACINGS[i] or 18
    s.submerged = false
  end

  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
  e.x = segs[1].x
  e.y = segs[1].y
  e.prevHeadX = e.x
  e.prevHeadY = e.y
end

-- Exposes deterministic parabolic leap chain helper (shared with QA scenes)
function M.applyLeapArcPose(e, startX, startY, landX, landY, leapProg, zMax)
  local segs = e.segments
  if not segs or #segs < SEG_COUNT then return end
  local dx = landX - startX
  local dy = landY - startY
  local dist = max(1, sqrt(dx * dx + dy * dy))
  local vertRatio = abs(dy) / dist
  local downFrac = clamp01(dy / dist)
  local diagFactor = 4.0 * vertRatio * (1.0 - vertRatio)
  local effZMax = (zMax or 140) * lerp(1.0, 0.62, downFrac) * (1.0 + 0.08 * diagFactor)
  local faceSign
  if abs(dx) >= 18 then
    faceSign = (dx >= 0) and 1 or -1
  elseif e.leapCurveSide == -1 or e.leapCurveSide == 1 then
    faceSign = e.leapCurveSide
  else
    faceSign = (e.facing == -1) and -1 or 1
    e.leapCurveSide = faceSign
  end
  e.facing = faceSign
  local latX = faceSign * (dy / dist)
  local latY = -faceSign * (dx / dist)
  local latAmp = vertRatio * 78 + diagFactor * 16

  for i = 1, SEG_COUNT do
    local s = segs[i]
    local pathP = leapProg - (i - 1) * LEAP_SEG_STEP
    -- Clamp ground x,y strictly to [0, 1] so submerged tail/head descend vertically inside craters!
    local pClamped = clamp01(pathP)
    local sinP = sin(pClamped * PI)
    local latOff = sinP * (0.35 + 0.65 * sinP) * latAmp
    local xVal = lerp(startX, landX, pClamped) + latX * latOff
    local yVal = lerp(startY, landY, pClamped) - sinP * 8 * (1 - vertRatio * 0.5) + latY * latOff
    local zVal
    if pathP < 0 then
      zVal = max(-96, pathP * 190)
    elseif pathP > 1 then
      zVal = max(-96, (1 - pathP) * 190)
    else
      zVal = (1 - (2 * pathP - 1) * (2 * pathP - 1)) * effZMax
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
  e.angle = atan2(dy, dx)
end

function M.clearCraterDynamic(c)
  if not c then return end
  c.pitRx = 0
  c.pitRy = 0
  c.slumpRx = 0
  c.slumpRy = 0
  c.burstEnergy = 0
  c.collapseVel = 0
end

local function makeCraterState(x, y, rx, ry)
  return {
    x = x, y = y, rx = rx, ry = ry,
    open = 0, targetOpen = 0,
    pitRx = 0, pitRy = 0,
    slumpRx = 0, slumpRy = 0,
    burstEnergy = 0, collapseVel = 0,
  }
end

function M.resetCraterState(c, x, y, rx, ry, openVal, targetVal, burstVal, initPitRx, initSlumpRx)
  if not c then return end
  c.x, c.y, c.rx, c.ry = x, y, rx, ry
  c.open = openVal
  c.targetOpen = targetVal
  c.burstEnergy = burstVal or 0
  local pRx = initPitRx or 0
  c.pitRx = pRx
  c.pitRy = pRx * 0.42
  local sRx = initSlumpRx or ((pRx > 0) and (pRx * 1.48) or 0)
  c.slumpRx = sRx
  c.slumpRy = sRx * 0.44
  c.collapseVel = 0
end

local function updateCraters(e, dt60)
  local isSub = (e.isSubmerged == true)
  local segs = e.segments
  local burstDecay = 0.90 ^ dt60
  local collapseDecay = 0.82 ^ dt60
  local openRate = min(1.0, 0.28 * dt60)
  local closeRate = min(1.0, 0.14 * dt60)
  local collapseLerp = min(1.0, 0.24 * dt60)
  local slumpOpenRate = min(1.0, 0.22 * dt60)
  local slumpCloseRate = min(1.0, 0.055 * dt60)

  for slot = 1, 2 do
    local c = (slot == 1) and e.craterA or e.craterB
    if c then
      local tgt = c.targetOpen or 0
      local spd = (tgt > (c.open or 0)) and 0.14 or 0.055
      local cur = c.open or 0
      c.open = cur + (tgt - cur) * min(1.0, spd * dt60)
      if abs(c.open - tgt) < 0.01 then c.open = tgt end

      local be = (c.burstEnergy or 0) * burstDecay
      if be < 0.005 then be = 0 end
      c.burstEnergy = be

      local maxRx = c.rx or 68
      local targetPitRx = 0
      if not isSub then
        targetPitRx = renderer.computeCraterTargetAperture(segs, c, maxRx)
      end

      if c.pitRx == nil then
        local initP = (c.open > 0.02) and ((targetPitRx > 0) and targetPitRx or (maxRx * 0.55 * c.open)) or 0
        c.pitRx = initP
        c.pitRy = initP * 0.42
        c.slumpRx = initP * 1.48
        c.slumpRy = c.slumpRx * 0.44
        c.collapseVel = 0
      end

      local prevPitRx = c.pitRx
      if targetPitRx > prevPitRx then
        c.pitRx = prevPitRx + (targetPitRx - prevPitRx) * openRate
        c.collapseVel = (c.collapseVel or 0) * collapseDecay
      else
        c.pitRx = prevPitRx + (targetPitRx - prevPitRx) * closeRate
        local tgtCollapse = clamp01((prevPitRx - targetPitRx) / 18)
        c.collapseVel = (c.collapseVel or 0) + (tgtCollapse - (c.collapseVel or 0)) * collapseLerp
      end
      if c.pitRx < 0.6 and targetPitRx <= 0.01 then c.pitRx = 0 end
      c.pitRy = c.pitRx * 0.42

      local targetSlumpRx = (c.pitRx > 0.5)
        and min(maxRx * 1.55, max(c.pitRx * 1.48 + be * 14, c.pitRx + 14))
        or 0
      local prevSlumpRx = c.slumpRx or 0
      local sRate = (targetSlumpRx > prevSlumpRx) and slumpOpenRate or slumpCloseRate
      c.slumpRx = prevSlumpRx + (targetSlumpRx - prevSlumpRx) * sRate
      if c.slumpRx < 1.8 and targetSlumpRx <= 0.01 then c.slumpRx = 0 end
      c.slumpRy = c.slumpRx * 0.44

      if c.pitRx == 0 and c.slumpRx > 1.8 then
        c.collapseVel = max(c.collapseVel or 0, clamp01(c.slumpRx / 48) * 0.35)
      end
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

local function isPlayerStealthed(player)
  return player ~= nil and (waves.isKaelInvisible(player) or (player.invisTimer or 0) > 0 or player.isPhasing == true)
end

local function getEffectiveTarget(e, player, fc)
  if not isPlayerStealthed(player) then
    e.lastSeenPlayerX = player.x
    e.lastSeenPlayerY = player.y
    return player.x, player.y, false
  end
  local lx = e.lastSeenPlayerX or e.x
  local ly = e.lastSeenPlayerY or e.y
  return lx + cos((fc or 0) * 0.045) * 85, ly + sin((fc or 0) * 0.037) * 65, true
end

local function countActiveBrood(world, e)
  local cnt = 0
  local enemies = world and world.enemies
  if enemies then
    for i = 1, #enemies do
      local m = enemies[i]
      if m and not m.dead and (m.hp or 0) > 0 and m.isApophisBrood == true then
        cnt = cnt + 1
      end
    end
  end
  local eggs = e and e.activeEggs
  if eggs then
    for i = 1, #eggs do
      local egg = eggs[i]
      if egg and not egg.dead and not egg.eggResolved and (egg.hp or 0) > 0 then
        cnt = cnt + 1
      end
    end
  end
  return cnt
end

function M.clearEggShells(e)
  local shells = e and e.eggShells
  if not shells then return end
  for i = 1, #shells do
    local sh = shells[i]
    if sh then
      sh.active = false
      sh.life = 0
      sh.stamp = 0
    end
  end
  if e then e._eggShellStamp = 0 end
end

function M.spawnEggShell(e, x, y, isPhase2, hatched, seed)
  if not e then return end
  if not e.eggShells then
    e.eggShells = {}
    for i = 1, 6 do
      e.eggShells[i] = { active = false, x = 0, y = 0, isPhase2 = false, hatched = false, life = 0, maxLife = 180, seed = 0, stamp = 0 }
    end
  end
  local shells = e.eggShells
  local slot = nil
  local oldestStamp = 1e18
  local oldest = shells[1]
  for i = 1, #shells do
    local sh = shells[i]
    if sh and not sh.active then
      slot = sh
      break
    end
    if sh and (sh.stamp or 0) < oldestStamp then
      oldestStamp = sh.stamp or 0
      oldest = sh
    end
  end
  if not slot then slot = oldest end
  if not slot then return end
  e._eggShellStamp = (e._eggShellStamp or 0) + 1
  slot.active = true
  slot.x = x or e.x or 0
  slot.y = y or e.y or 0
  slot.isPhase2 = (isPhase2 == true)
  slot.hatched = (hatched == true)
  slot.life = 180
  slot.maxLife = 180
  slot.seed = seed or 0
  slot.stamp = e._eggShellStamp
end

local function clearActiveEggs(world, e, combat)
  if e then M.clearEggShells(e) end
  if e and e.activeEggs then
    for i = #e.activeEggs, 1, -1 do
      local egg = e.activeEggs[i]
      if egg then
        if not egg.dead and not egg.eggResolved and combat and combat.addHitParticles then
          combat.addHitParticles(world, egg.x or e.x, egg.y or e.y, egg.isPhase2 and "#44f05c" or "#efe2c4", 5)
        end
        egg.hp = 0; egg.dead = true; egg.active = false; egg.isTargetable = false
        egg.deathProcessed = true; egg.eggResolved = true
      end
      e.activeEggs[i] = nil
    end
  end
  local enemies = world and world.enemies
  if enemies then
    for i = 1, #enemies do
      local m = enemies[i]
      if m and m ~= e and not m.dead and m.isApophisEgg == true then
        m.hp = 0; m.dead = true; m.active = false; m.isTargetable = false
        m.deathProcessed = true; m.eggResolved = true
      end
    end
  end
end

local function clearOutcrops(world, e, combat)
  if e and e.outcrops then
    for i = #e.outcrops, 1, -1 do
      local oc = e.outcrops[i]
      if oc and not oc.dead and combat and combat.addHitParticles then
        combat.addHitParticles(world, oc.x or e.x, oc.y or e.y, "#e8c588", 6)
        if oc.isPhase2 then combat.addHitParticles(world, oc.x or e.x, oc.y or e.y, "#44f05c", 4) end
      end
      if oc then oc.dead = true end
      e.outcrops[i] = nil
    end
  end
end

local function shatterOutcrop(world, e, oc, combat, bossHazards, audioMod, cam, isDashImpact)
  if not oc or oc.dead then return end
  oc.dead = true
  if combat and combat.addHitParticles then
    combat.addHitParticles(world, oc.x, oc.y, "#e8c588", isDashImpact and 16 or 7)
    combat.addHitParticles(world, oc.x, oc.y, "#b88746", isDashImpact and 10 or 5)
    if oc.isPhase2 then
      combat.addHitParticles(world, oc.x, oc.y, "#44f05c", isDashImpact and 10 or 4)
    end
  end
  if isDashImpact then
    if audioMod and audioMod.play then
      audioMod.play("shatter", 0.96, { pitch = 0.72 })
      audioMod.play("altar_stone_thud", 0.92, { pitch = 0.68 })
      audioMod.play("crit", 0.88, { pitch = 0.90 })
    end
    if cam and cam.triggerShake then cam.triggerShake(16) end
    emitLightFlash(oc.x, oc.y, 260, 1.0, 0.82, 0.36, 0.88, 22)
    e.outcropBurstX = oc.x
    e.outcropBurstY = oc.y
    e.outcropBurstTimer = 18
    e.outcropBurstMax = 18
    if bossHazards and bossHazards.addShockwave then
      bossHazards.addShockwave(world, {
        x = oc.x, y = oc.y, radius = 18, maxRadius = 210, speed = 8.6,
        damage = 0, knockback = 22, color = "#ffcf66", aspectY = 0.62,
      })
    end
    if combat and combat.addDamageText then
      combat.addDamageText(world, e.x, e.y - 46, i18n.t("match.boss5.outcropStagger"), "#ffcf66", true)
    end
  elseif audioMod and audioMod.play then
    audioMod.play("altar_stone_thud", 0.42, { pitch = 0.92 })
  end
end

local function spawnOutcrop(world, player, e, cx, cy, combat, audioMod)
  if not e then return nil end
  if not e.outcrops then e.outcrops = {} end
  local isP2 = (e.phase == 2)
  local cap = isP2 and 3 or 2
  if #e.outcrops >= cap or (e.outcropCooldown or 0) > 0 then return nil end

  local baseSide = ((e.facing or 1) >= 0) and 1 or -1
  local px = (player and player.x) or (cx + baseSide * 260)
  local py = (player and player.y) or cy
  local chosenX, chosenY = nil, nil
  local baseAng = (baseSide > 0) and 0.48 or (PI - 0.48)
  local offsets = { 0, -0.78, 0.78, -1.55, 1.55, PI }
  for k = 1, #offsets do
    local ang = baseAng + offsets[k] + (random() - 0.5) * 0.22
    local dist = 165 + random() * 65
    local tx = cx + cos(ang) * dist
    local ty = cy + sin(ang) * dist
    local dpx, dpy = tx - px, ty - py
    local ok = (dpx * dpx + dpy * dpy) >= (78 * 78)
    if ok then
      for j = 1, #e.outcrops do
        local o = e.outcrops[j]
        if o and not o.dead then
          local odx, ody = tx - o.x, ty - o.y
          if (odx * odx + ody * ody) < (92 * 92) then ok = false; break end
        end
      end
    end
    if ok then
      chosenX, chosenY = tx, ty
      break
    end
  end
  if not chosenX then return nil end

  e._nextOutcropId = (e._nextOutcropId or 0) + 1
  local oc = {
    id = 930000 + e._nextOutcropId,
    x = chosenX, y = chosenY,
    radius = 28,
    life = 900, maxLife = 900,
    eruptTimer = 14, eruptMaxTimer = 14,
    hitsTaken = 0, maxHits = 2,
    isPhase2 = isP2,
    seed = (e._nextOutcropId % 7) * 1.31 + random() * 1.8,
    dead = false,
  }
  e.outcrops[#e.outcrops + 1] = oc
  e.outcropCooldown = 180
  if combat and combat.addHitParticles then
    combat.addHitParticles(world, chosenX, chosenY, "#e8c588", 10)
    combat.addHitParticles(world, chosenX, chosenY, "#82643d", 6)
    if isP2 then combat.addHitParticles(world, chosenX, chosenY, "#44f05c", 6) end
  end
  if audioMod and audioMod.play then
    audioMod.play("altar_stone_thud", 0.72, { pitch = 0.78 })
  end
  return oc
end

function M.resolveOutcropPlayerCollision(world, player, e)
  local list = e and e.outcrops
  if not list or #list == 0 or not player then return end
  local canPush = (not player.isPhasing) and ((player.dashDuration or 0) <= 0) and ((player.ignisDashDuration or 0) <= 0)
  if not canPush then return end
  local pr = player.radius or 14
  for i = 1, #list do
    local oc = list[i]
    if oc and not oc.dead then
      local dx = (player.x or 0) - oc.x
      local dy = (player.y or 0) - oc.y
      local minD = (oc.radius or 28) + pr
      local d2 = dx * dx + dy * dy
      if d2 < minD * minD then
        local nx, ny = 1, 0
        if d2 >= 1e-4 then
          local d = sqrt(d2)
          nx, ny = dx / d, dy / d
        end
        player.x = oc.x + nx * minD
        player.y = oc.y + ny * minD
      end
    end
  end
end

function M.tryAbsorbProjectileByOutcrops(world, e, bp, combat, bossHazards, audioMod, cam)
  local list = e and e.outcrops
  if not list or #list == 0 or not bp then return false end
  if bp.type ~= "SANDSTONE_SHARD" and bp.type ~= "BILE_SHARD" then return false end
  local bx, by = bp.x or 0, bp.y or 0
  local br = bp.radius or 8
  for i = #list, 1, -1 do
    local oc = list[i]
    if oc and not oc.dead then
      local sdx = bx - oc.x
      local sdy = by - oc.y
      local rSum = (oc.radius or 28) + br
      if sdx * sdx + sdy * sdy <= rSum * rSum then
        local pCol = (bp.type == "BILE_SHARD") and "#44f05c" or "#ddb474"
        if combat and combat.addHitParticles then
          combat.addHitParticles(world, bx, by, pCol, 6)
        end
        oc.hitsTaken = (oc.hitsTaken or 0) + 1
        if audioMod and audioMod.play then
          audioMod.play("altar_stone_thud", 0.50, { pitch = 1.18 })
        end
        if oc.hitsTaken >= (oc.maxHits or 2) then
          table.remove(list, i)
          shatterOutcrop(world, e, oc, combat, bossHazards, audioMod, cam, false)
        end
        return true
      end
    end
  end
  return false
end

function M.clearPropsForTransition(world, e, combat)
  clearActiveEggs(world, e, combat)
  clearOutcrops(world, e, combat)
end

local function updateOutcrops(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  local list = e and e.outcrops
  if not list or #list == 0 then return end

  for i = #list, 1, -1 do
    local oc = list[i]
    if not oc or oc.dead then
      table.remove(list, i)
    else
      if (oc.eruptTimer or 0) > 0 then oc.eruptTimer = max(0, oc.eruptTimer - dt60) end
      oc.life = (oc.life or 900) - dt60
      if oc.life <= 0 then
        table.remove(list, i)
        shatterOutcrop(world, e, oc, combat, bossHazards, audioMod, cam, false)
      end
    end
  end

  if #list == 0 then return end

  -- 1. Soft player push collision (skipped if physics.update already resolved this frame)
  if not (world and world.frameCount ~= nil and world._outcropPushFrame == world.frameCount) then
    M.resolveOutcropPlayerCollision(world, player, e)
  end

  -- 2. Absorb remaining SANDSTONE_SHARD / BILE_SHARD projectiles (cracks after 1, shatters after 2)
  local bps = world and world.bossProjectiles
  if bps and #bps > 0 then
    for j = #bps, 1, -1 do
      if M.tryAbsorbProjectileByOutcrops(world, e, bps[j], combat, bossHazards, audioMod, cam) then
        table.remove(bps, j)
      end
    end
  end
end

function M.cleanupEntities(world, e, combat)
  if not e then return end
  M.cleanupBodyHitNodes(e)
  e.quicksandMaw = nil
  e.desertCataclysm = nil
  e.isCataclysmActive = false
  e.cataclysmBoltTimer = 0
  e.tailWhipTension = 0
  e.tailWhipSweepProg = 0
  e.activeTailTel = nil
  e.activeRingTel = nil
  e.comboNext = nil
  e.comboMode = nil
  e.comboChainCount = 0
  e.comboBileFan = false
  e.quicksandShort = false
  clearDelayedActions(e)
  clearCrestTrail(e)
  clearActiveEggs(world, e, combat)
  clearOutcrops(world, e, combat)
  removeSandTelegraphs(world, e)
  if world and world.bossProjectiles then
    for i = #world.bossProjectiles, 1, -1 do
      local bp = world.bossProjectiles[i]
      if bp and bp.owner == e then
        table.remove(world.bossProjectiles, i)
      end
    end
  end
  local enemies = world and world.enemies
  if enemies then
    for i = 1, #enemies do
      local m = enemies[i]
      if m and m ~= e and not m.dead and m.isApophisBrood == true then
        m.hp = 0
        m.dead = true
        m.deathProcessed = true
        if combat and combat.addHitParticles then
          combat.addHitParticles(world, m.x, m.y, "#e8c588", 6)
        end
      end
    end
  end
end

local function spawnBroodEggs(world, player, e, combat, audioMod)
  if not world or isPlayerStealthed(player) then return 0 end
  local slots = max(0, 3 - countActiveBrood(world, e))
  local desired = (e.phase == 2) and 3 or 2
  local toSpawn = min(desired, slots)
  if toSpawn <= 0 or (world.enemies and #world.enemies >= 165) then return 0 end

  if not e.activeEggs then e.activeEggs = {} end
  local aimAng = e.angle or atan2((player.y or 0) - (e.y or 0), (player.x or 0) - (e.x or 0))
  local s1 = e.segments and e.segments[1]
  local sx = ((s1 and s1.x) or e.x or 0) + cos(aimAng) * 22
  local sy = ((s1 and s1.y) or e.y or 0) + sin(aimAng) * 16
  local sz = max(18, (s1 and s1.z) or 38)
  local eggMaxHp = max(1, floor((e.maxHp or M.CONFIG.hp) * 0.018 + 0.5))
  local isP2 = (e.phase == 2)
  local baseAng = aimAng + (random() - 0.5) * 0.35
  local spawned = 0

  for k = 1, toSpawn do
    local spread = (toSpawn == 1) and 0 or (((k - 1) / max(1, toSpawn - 1)) - 0.5) * (isP2 and 1.85 or 1.45)
    local ang = baseAng + spread + (random() - 0.5) * 0.22
    local dist = 128 + (k % 2) * 42 + random() * 34
    if dist < 120 then dist = 120 elseif dist > 220 then dist = 220 end
    local tx = (e.x or 0) + cos(ang) * dist
    local ty = (e.y or 0) + sin(ang) * dist
    e._nextEggId = (e._nextEggId or 1) + 1
    local egg = {
      id = 910000 + e._nextEggId,
      baseType = "APOPHIS_EGG",
      type = "APOPHIS_EGG",
      name = "APOPHIS_EGG",
      isBoss = false,
      isBossSubTarget = true,
      isApophisEgg = true,
      ownerBoss = e,
      parentBoss = nil,
      active = true,
      isTargetable = false,
      eggState = "FLYING",
      eggResolved = false,
      isPhase2 = isP2,
      x = sx, y = sy, z = sz,
      startX = sx, startY = sy, startZ = sz,
      targetX = tx, targetY = ty,
      flightTimer = 28, flightMaxTimer = 28,
      arcHeight = 92 + (k % 2) * 14,
      hatchTimer = 108, hatchMaxTimer = 108,
      radius = 18,
      hp = eggMaxHp, maxHp = eggMaxHp,
      color = isP2 and "#44f05c" or "#e8c588",
      hitFlash = 0,
      knockbackMult = 0,
      dead = false,
      xp = 0,
      seed = k * 2.17 + random() * 4.0,
    }
    e.activeEggs[#e.activeEggs + 1] = egg
    if world.enemies then world.enemies[#world.enemies + 1] = egg end
    spawned = spawned + 1
  end

  if spawned > 0 then
    if world.grid and world.enemies then world.grid:rebuild(world.enemies) end
    if combat and combat.addHitParticles then
      combat.addHitParticles(world, sx, sy, isP2 and "#44f05c" or "#e8c588", 8)
    end
    if audioMod and audioMod.play then
      audioMod.play("worm_burrow_rumble", 0.72, { pitch = 1.26 })
      if isP2 then audioMod.play("acid", 0.56, { pitch = 1.14 }) end
    end
  end
  return spawned
end

local function updateBroodEggs(world, e, dt60, combat, audioMod)
  local shells = e and e.eggShells
  if shells then
    for i = 1, #shells do
      local sh = shells[i]
      if sh and sh.active then
        sh.life = (sh.life or 0) - dt60
        if sh.life <= 0 then
          sh.active = false
          sh.life = 0
        end
      end
    end
  end

  local eggs = e and e.activeEggs
  if not eggs or #eggs == 0 then return end
  local spawnerMod = nil
  local worldMod = nil
  local gridDirty = false

  for i = #eggs, 1, -1 do
    local egg = eggs[i]
    if not egg or egg.eggResolved then
      table.remove(eggs, i)
    elseif egg.dead or (egg.hp or 0) <= 0 then
      -- Destroyed in time by the player: shatter without spawning STALKER (0 XP/drops)
      M.spawnEggShell(e, egg.x, egg.y, egg.isPhase2, false, egg.seed)
      egg.dead = true; egg.active = false; egg.isTargetable = false
      egg.deathProcessed = true; egg.eggResolved = true
      table.remove(eggs, i)
      gridDirty = true
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, egg.x, egg.y, egg.isPhase2 and "#44f05c" or "#e8c588", 10)
        combat.addHitParticles(world, egg.x, egg.y, "#efe2c4", 7)
      end
      if egg.isPhase2 then
        emitLightFlash(egg.x, egg.y, 145, 0.28, 0.96, 0.44, 0.66, 14)
      else
        emitLightFlash(egg.x, egg.y, 130, 1.0, 0.88, 0.52, 0.58, 14)
      end
      if audioMod and audioMod.play then audioMod.play("shatter", 0.76, { pitch = 1.32 }) end
    elseif egg.eggState == "FLYING" then
      egg.flightTimer = (egg.flightTimer or 0) - dt60
      local u = clamp01(1 - egg.flightTimer / max(1, egg.flightMaxTimer or 28))
      egg.x = lerp(egg.startX or egg.x, egg.targetX or egg.x, u)
      egg.y = lerp(egg.startY or egg.y, egg.targetY or egg.y, u)
      egg.z = (egg.startZ or 0) * (1 - u) + sin(u * PI) * (egg.arcHeight or 96)
      if egg.flightTimer <= 0 then
        egg.x = egg.targetX or egg.x
        egg.y = egg.targetY or egg.y
        egg.z = 0
        egg.eggState = "LANDED"
        egg.isTargetable = true
        gridDirty = true
        if combat and combat.addHitParticles then
          combat.addHitParticles(world, egg.x, egg.y, "#e8c588", 6)
        end
        if audioMod and audioMod.play then audioMod.play("altar_stone_thud", 0.48, { pitch = 1.36 }) end
      end
    else -- LANDED
      egg.hatchTimer = (egg.hatchTimer or 0) - dt60
      if egg.hatchTimer <= 0 then
        M.spawnEggShell(e, egg.x, egg.y, egg.isPhase2, true, egg.seed)
        egg.dead = true; egg.active = false; egg.isTargetable = false
        egg.deathProcessed = true; egg.eggResolved = true
        table.remove(eggs, i)
        gridDirty = true
        if combat and combat.addHitParticles then
          combat.addHitParticles(world, egg.x, egg.y, "#efe2c4", 8)
          combat.addHitParticles(world, egg.x, egg.y, egg.isPhase2 and "#44f05c" or "#e8c588", 8)
        end
        if audioMod and audioMod.play then
          audioMod.play("altar_stone_thud", 0.68, { pitch = 0.90 })
          if egg.isPhase2 then audioMod.play("acid", 0.62, { pitch = 0.92 }) end
          audioMod.play("worm_bite_snap", 0.58, { pitch = 1.15 })
        end
        if egg.isPhase2 then
          emitLightFlash(egg.x, egg.y, 140, 0.26, 0.96, 0.42, 0.56, 12)
        else
          emitLightFlash(egg.x, egg.y, 120, 0.96, 0.78, 0.40, 0.42, 10)
        end
        if world and (not world.enemies or #world.enemies < 165) then
          if not spawnerMod then
            spawnerMod = require("src.entities.spawner")
            worldMod = require("src.state.world")
            worldMod.initData()
          end
          local brood = spawnerMod.spawnEnemy(world, worldMod, "STALKER", egg.x, egg.y, { hpMult = 0.45 })
          if brood then
            brood.isApophisBrood = true
            brood.scale = 0.85
            brood.xp = 0
            brood.ownerBoss = e
            brood.dmg = floor((brood.dmg or 34) * 0.75 + 0.5)
          end
        end
      end
    end
  end

  if gridDirty and world and world.grid and world.enemies then
    world.grid:rebuild(world.enemies)
  end
end

local function triggerCataclysmBreachBolt(e, bx, by, audioMod, cam)
  e.cataclysmBoltTimer = 14
  e.cataclysmBoltMax = 14
  e.cataclysmBoltX = bx or e.x
  e.cataclysmBoltY = by or e.y
  e.cataclysmBoltSeed = (e.cataclysmBoltSeed or 0) + 1
  emitLightFlash(e.cataclysmBoltX, e.cataclysmBoltY, 260, 0.26, 0.96, 0.42, 0.85, 16)
  if cam and cam.triggerShake then cam.triggerShake(6.5) end
  if audioMod and audioMod.play then
    audioMod.play("charge", 0.72, { pitch = 1.18 })
    audioMod.play("altar_stone_thud", 0.52, { pitch = 1.32 })
  end
end

local function tickDesertCataclysm(world, player, e, dt60, baseDmg, stealthed, combat, bossHazards, audioMod, cam)
  local cat = e.desertCataclysm
  if not cat or not cat.active then return end
  cat.alpha = min(1.0, (cat.alpha or 0) + dt60 / 20)
  cat.stormPhase = (cat.stormPhase or 0) + dt60 * 0.045
  cat.tickTimer = (cat.tickTimer or 0) + dt60
  if stealthed then return end
  local dx = player.x - cat.cx
  local dy = player.y - cat.cy
  local dist = sqrt(dx * dx + dy * dy)
  local border = (cat.radius or 400) - 16
  if dist > border and dist > 0.01 then
    if (player.dashDuration or 0) <= 0 and (player.ignisDashDuration or 0) <= 0 then
      local inv = 1 / dist
      player.x = player.x - dx * inv * 1.35 * dt60
      player.y = player.y - dy * inv * 1.35 * dt60
    end
    if cat.tickTimer >= 24 then
      cat.tickTimer = cat.tickTimer - 24
      bossHazards.applyHazardDamage(world, player, floor(baseDmg * 0.24 + 0.5), {
        source = "DESERT_CATACLYSM_STORM", attacker = e, iFrames = 24, bossIFrames = 20,
        noKnockback = true, audioMod = audioMod, cam = cam, shake = 4
      }, combat)
    end
  end
end

local function selectNextSkill(e, dist, world, player)
  local w = {}
  local consSub = e.consecutiveSubmerged or 0
  local isP2 = (e.phase == 2)
  local stealthed = isPlayerStealthed(player)

  if isP2 and (e.cataclysmCooldown or 0) <= 0 then
    w.DESERT_CATACLYSM = 54
  end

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

  local piv = e.segments and e.segments[10]
  local mid = e.segments and e.segments[5]
  local px, py = player.x or 0, player.y or 0
  local pivDist = piv and sqrt((px - (piv.x or 0))^2 + (py - (piv.y or 0))^2) or dist
  local midDist = mid and sqrt((px - (mid.x or 0))^2 + (py - (mid.y or 0))^2) or dist

  if (e.tailWhipCooldown or 0) <= 0 then
    if pivDist <= 185 then
      w.TAIL_WHIP = 58
    elseif midDist <= 165 or dist <= 145 then
      w.TAIL_WHIP = 46
    end
  end
  if isP2 and (e.ringCooldown or 0) <= 0 and dist <= 310 and not stealthed then
    w.SERPENT_RING = 38
  end

  if (e.quicksandCooldown or 0) <= 0 and e.lastUsedSkill ~= "QUICKSAND_MAW" then
    local qW = (dist <= 300) and 32 or 24
    if e.lastUsedSkill == "BROOD_SPAWN" then qW = qW * 0.35 end
    w.QUICKSAND_MAW = qW
  end

  if (e.broodCooldown or 0) <= 0 and not stealthed and countActiveBrood(world, e) < 3 and e.lastUsedSkill ~= "BROOD_SPAWN" then
    local bW = 26
    if e.lastUsedSkill == "QUICKSAND_MAW" then bW = bW * 0.35 end
    w.BROOD_SPAWN = bW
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

local function spawnSandstoneShard(world, bossHazards, e, x, y, ang, spd, dmg, life)
  if not bossHazards or not bossHazards.addBossProjectile then return end
  if world and world.bossProjectiles and #world.bossProjectiles >= 64 then return end
  local l = life or 150
  bossHazards.addBossProjectile(world, {
    type = "SANDSTONE_SHARD",
    x = x, y = y,
    vx = cos(ang) * spd, vy = sin(ang) * spd,
    radius = 8.5,
    damage = dmg,
    life = l, maxLife = l,
    angle = ang,
    spinSpeed = 0.14,
    color = "#ddb474",
    isPhase2 = (e.phase == 2),
    owner = e,
  })
end

local function spawnBileShard(world, bossHazards, e, x, y, ang, spd, dmg, life)
  if not bossHazards or not bossHazards.addBossProjectile then return end
  if world and world.bossProjectiles and #world.bossProjectiles >= 64 then return end
  local l = life or 140
  bossHazards.addBossProjectile(world, {
    type = "BILE_SHARD",
    x = x, y = y,
    vx = cos(ang) * spd, vy = sin(ang) * spd,
    radius = 7.5,
    damage = dmg,
    life = l, maxLife = l,
    angle = ang,
    color = "#44f05c",
    isPhase2 = true,
    owner = e,
  })
end

local function spawnBileGlob(world, bossHazards, e, tx, ty, flightFrames, dmg, isP2)
  local aimAng = e.angle or 0
  local startX, startY, startZ = e.x, e.y, 0
  local s1 = e.segments and e.segments[1]
  if s1 then
    local projAng = atan2(s1.ty or sin(aimAng), s1.tx or cos(aimAng))
    local headAng = projAng + wrapAngleDiff(aimAng - projAng) * 0.78
    local mouthX = (s1.sx or s1.x or e.x) + cos(headAng) * 26
    local mouthY = (s1.sy or ((s1.y or e.y) - (s1.z or 0))) + sin(headAng) * 26
    startX = mouthX
    startY = (s1.y or e.y) + sin(aimAng) * 24
    startZ = max(0, startY - mouthY)
  end
  bossHazards.addBossProjectile(world, {
    type = "BILE_LOB",
    x = startX, y = startY,
    startX = startX, startY = startY, startZ = startZ,
    targetX = tx, targetY = ty,
    arcHeight = isP2 and 112 or 94,
    radius = isP2 and 13 or 11.5,
    impactRadius = isP2 and 48 or 44,
    puddleRadius = isP2 and 48 or 42,
    puddleLife = isP2 and 270 or 230,
    puddleDmg = isP2 and 10 or 8,
    damage = dmg,
    life = flightFrames,
    maxLife = flightFrames,
    isPhase2 = isP2,
    owner = e,
  })
end

local function spawnBilePuddle(world, e, x, y, radius, life, dmg, seed)
  if world and world.acidPuddles and #world.acidPuddles < 48 then
    world.acidPuddles[#world.acidPuddles + 1] = {
      x = x, y = y,
      radius = radius or 44,
      life = life or 240,
      maxLife = life or 240,
      isEnemy = true,
      isCaustic = true,
      isApophisBile = true,
      color = "#44f05c",
      dmg = dmg or 9,
      tickTimer = 0,
      owner = e,
      seed = seed,
    }
  end
end

local LEAP_BILE_DEFS = {
  { rad = 38, catRad = 40, side = -1, lat = 18 },
  { rad = 46, catRad = 48, side =  1, lat = 20 },
  { rad = 35, catRad = 37, side = -1, lat = 15 },
}

-- Zero-GC asymmetric bile spill helper attached on M (zero extra upvalues in M.update)
function M.spillLeapBilePuddle(world, e, nxtIdx, frac, isCataclysm, combat)
  local sx = e.leapStartX or e.x or 0
  local sy = e.leapStartY or e.y or 0
  local lx = e.leapLandX or sx
  local ly = e.leapLandY or sy
  local dx = lx - sx
  local dy = ly - sy
  local dist = max(1, sqrt(dx * dx + dy * dy))
  local perpX, perpY = -dy / dist, dx / dist
  local def = LEAP_BILE_DEFS[nxtIdx] or LEAP_BILE_DEFS[1]
  local cSign = (e.leapCurveSide == -1) and -1 or 1
  local side = def.side * cSign
  local pxP = lerp(sx, lx, frac) + perpX * (side * def.lat)
  local pyP = lerp(sy, ly, frac) + perpY * (side * def.lat)
  e._bileSeed = (e._bileSeed or 0) + 1
  local pSeed = e._bileSeed * 17.31 + nxtIdx * 5.7
  spawnBilePuddle(
    world, e, pxP, pyP,
    isCataclysm and def.catRad or def.rad,
    isCataclysm and 260 or 240,
    isCataclysm and 10 or 9,
    pSeed
  )
  if combat and combat.addHitParticles then
    local bellySeg = e.segments and (e.segments[4 + nxtIdx * 2] or e.segments[5])
    local topX = (bellySeg and bellySeg.sx) or pxP
    local topY = (bellySeg and bellySeg.sy) or (pyP - 92)
    combat.addHitParticles(world, lerp(topX, pxP, 0.35), lerp(topY, pyP, 0.35), "#187a2e", 3)
    combat.addHitParticles(world, lerp(topX, pxP, 0.70), lerp(topY, pyP, 0.70), "#187a2e", 3)
    combat.addHitParticles(world, pxP, pyP, "#0f4d1e", 4)
    combat.addHitParticles(world, pxP, pyP, "#2cd646", 5)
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
  e.jawOpen = 0.18
  e.hoodFlare = 0.88
  e.tailWhipTension = 0
  e.tailWhipSweepProg = 0
  e.activeTailTel = nil
  e.coilTension = 0
  e.coilLockNotified = false
  e._coilSnapCaptured = false
  e.activeCoilTel = nil
  e.burrowExtended = false
  e.reproMode = nil
  e.staggerSteamAcc = 0
  e.comboNext = nil
  e.comboMode = nil
  e.comboChainCount = 0
  e.comboBileFan = false
  e.quicksandShort = false
  e.prevHeadX = e.x
  e.prevHeadY = e.y
end

local function enterStateRecovery(e, f1Dur, f2Dur)
  e.orbitDir = ((e.orbitDir or 1) >= 0) and -1 or 1
  local dur
  if f2Dur ~= nil then
    dur = (e.phase == 2) and f2Dur or f1Dur
  elseif f1Dur ~= nil then
    dur = f1Dur
  else
    dur = (e.phase == 2) and 34 or 48
  end
  e.actionState = "RECOVERY"
  e.actionTimer = dur
  e.maxActionTimer = dur
  e.isSubmerged = false
  e.isTargetable = true
  e.isExposed = false
  e.damageMitigation = 0
  e.damageTakenMult = 1.0
  e.tailWhipTension = 0
  e.tailWhipSweepProg = 0
  e.activeTailTel = nil
  e.coilTension = 0
  e.coilLockNotified = false
  e._coilSnapCaptured = false
  e.activeCoilTel = nil
  e.burrowExtended = false
  e.reproMode = nil
  e.comboNext = nil
  e.comboMode = nil
  e.comboChainCount = 0
  e.comboBileFan = false
  e.quicksandShort = false
  e.jawOpen = (e.phase == 2) and 0.56 or 0.34
  e.prevHeadX = e.x
  e.prevHeadY = e.y
end

function M.evalTailWhipPivot(cx, cy, awayAng, sweepDir)
  local curRear = awayAng + PI
  local px, py = cx, cy
  for i = 6, 10 do
    local sp = (SEG_SPACINGS[i - 1] or 18) * 0.88
    local segAng = curRear - sweepDir * 0.20 * ((i - 5) / 5)
    px = px + cos(segAng) * sp
    py = py + sin(segAng) * sp
  end
  return px, py
end

local WINDUP_SPINE_Z = { [5] = 1, [6] = 2, [7] = 6, [8] = 13, [9] = 22, [10] = 32 }

local function applyTailWhipWindupPose(e, p)
  local segs = e.segments
  if not segs or #segs < SEG_COUNT then return end
  local cp = clamp01(p or 0)
  local uTurn = clamp01(cp / 0.95)
  local turnP = 0.25 * smoothstep(uTurn) + 0.75 * uTurn
  local cockP = smoothstep(cp)
  local poseBlend = smoothstep(clamp01(cp / 0.45))
  local resFade = 1.0 - poseBlend

  local snapX, snapY, snapZ = e._poseSnapX, e._poseSnapY, e._poseSnapZ
  local mid0 = segs[5]
  local cx = lerp(e.tailWhipTurnStartCx or mid0.x or 0, e.tailWhipTurnTgtCx or mid0.x or 0, turnP)
  local cy = lerp(e.tailWhipTurnStartCy or mid0.y or 0, e.tailWhipTurnTgtCy or mid0.y or 0, turnP)
  local axisStart = e.tailWhipAxisStart or e.angle or 0
  local axisDelta = e.tailWhipAxisDelta or 0
  local curAway = axisStart + axisDelta * turnP
  local curRear = curAway + PI
  local sweepDir = (e.tailWhipDir == -1) and -1 or 1
  local braceSign = -sweepDir
  local arcHalf = e.tailWhipArcHalf or (PI * 0.40)
  local initRelAng = e.tailWhipInitRelAng or (-sweepDir * arcHalf)
  local coilComp = lerp(1.0, 0.78, sin(turnP * PI) * min(1.0, abs(axisDelta) / 1.4)) * lerp(1.0, 0.86, turnP)
  local rearComp = lerp(1.0, 0.88, turnP)

  -- Segment 5: turning torso anchor
  local s5 = segs[5]
  s5.x = cx + (snapX and (snapX[5] * resFade) or 0)
  s5.y = cy + (snapY and (snapY[5] * resFade) or 0)
  s5.z = lerp(0, WINDUP_SPINE_Z[5], cockP) + (snapZ and (snapZ[5] * resFade) or 0)
  s5.submerged = false

  -- Segments 4 -> 1: anterior body turns away from player (backs turned to target)
  local prevTx, prevTy = cx, cy
  for i = 4, 1, -1 do
    local s = segs[i]
    local sp = (SEG_SPACINGS[i] or 20) * coilComp
    local segAng = curAway + braceSign * (5 - i) * 0.055 * turnP
    local tx = prevTx + cos(segAng) * sp
    local ty = prevTy + sin(segAng) * sp
    local tzTgt
    if i == 1 then tzTgt = 14 elseif i == 2 then tzTgt = 9 elseif i == 3 then tzTgt = 4 else tzTgt = 1 end
    s.x = tx + (snapX and (snapX[i] * resFade) or 0)
    s.y = ty + (snapY and (snapY[i] * resFade) or 0)
    s.z = lerp(0, tzTgt, cockP) + (snapZ and (snapZ[i] * resFade) or 0)
    s.submerged = false
    prevTx, prevTy = tx, ty
  end

  -- Segments 6 -> 10: continuous arching rear spine (eliminates broken knee at seg 10)
  prevTx, prevTy = cx, cy
  for i = 6, 10 do
    local s = segs[i]
    local sp = (SEG_SPACINGS[i - 1] or 18) * rearComp
    local segAng = curRear - sweepDir * 0.20 * ((i - 5) / 5) * cockP
    local tx = prevTx + cos(segAng) * sp
    local ty = prevTy + sin(segAng) * sp
    local tzTgt = WINDUP_SPINE_Z[i] or 12
    s.x = tx + (snapX and (snapX[i] * resFade) or 0)
    s.y = ty + (snapY and (snapY[i] * resFade) or 0)
    s.z = lerp(0, tzTgt, cockP) + (snapZ and (snapZ[i] * resFade) or 0)
    s.submerged = false
    prevTx, prevTy = tx, ty
  end

  -- Segments 11 -> 16: lifted whip tail cocking smoothly toward startAng
  local relTarget = -sweepDir * arcHalf
  local curRelAng = initRelAng + wrapAngleDiff(relTarget - initRelAng) * turnP
  local tailBaseAng = curRear + curRelAng
  local bendAmp = -sweepDir * 0.14 * sin(cockP * PI)
  local tailComp = 1.0 - 0.16 * sin(turnP * PI) * min(1.0, abs(axisDelta) / 1.4)
  for i = 11, SEG_COUNT do
    local s = segs[i]
    local u = (i - 10) / (SEG_COUNT - 10)
    local sp = (SEG_SPACINGS[i - 1] or 15) * tailComp
    local segAng = tailBaseAng + bendAmp * u
    local tx = prevTx + cos(segAng) * sp
    local ty = prevTy + sin(segAng) * sp
    local tzTgt = lerp(32, 64, u)
    s.x = tx + (snapX and (snapX[i] * resFade) or 0)
    s.y = ty + (snapY and (snapY[i] * resFade) or 0)
    s.z = lerp(0, tzTgt, cockP) + (snapZ and (snapZ[i] * resFade) or 0)
    s.submerged = false
    prevTx, prevTy = tx, ty
  end

  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
  e.x = segs[1].x
  e.y = segs[1].y
  e.prevHeadX = e.x
  e.prevHeadY = e.y
  e.angle = segs[1].angle
  updateFacingHysteresis(e, e.angle, 0.26)
  if cp >= 0.999 then
    e.tailWhipPivotX = segs[10].x
    e.tailWhipPivotY = segs[10].y
  end
end

local function applyTailWhipSweepPose(e, p)
  local segs = e.segments
  if not segs or #segs < SEG_COUNT then return end
  local cp = clamp01(p or 0)
  local sweepDir = (e.tailWhipDir == -1) and -1 or 1
  local centerAng = e.tailWhipCenterAng or 0
  local arcHalf = e.tailWhipArcHalf or (PI * 0.40)
  local startA = e.tailWhipStartAng or (centerAng - sweepDir * arcHalf)
  local endA = e.tailWhipEndAng or (centerAng + sweepDir * arcHalf)
  local span = endA - startA
  local awayAng = e.tailWhipAwayAng or wrapAngleDiff(centerAng + PI)
  local curRear = awayAng + PI
  local cx = e.tailWhipTurnTgtCx or segs[5].x
  local cy = e.tailWhipTurnTgtCy or segs[5].y

  local isActive = (cp <= 0.76)
  local whipP = clamp01(cp / 0.76)
  local rebP = isActive and 0 or smoothstep(clamp01((cp - 0.76) / 0.24))
  local slamT = smoothstep(min(1.0, whipP / 0.72))
  local hipTwist = isActive and (sweepDir * 0.22 * sin(whipP * PI)) or 0
  local rearCurve = lerp(-sweepDir * 0.20, sweepDir * 0.04, isActive and slamT or 1.0)
  if not isActive then
    rearCurve = lerp(rearCurve, sweepDir * 0.02, rebP)
  end

  -- Anchor anterior segments 1..5 facing away from player
  local s5 = segs[5]
  s5.x, s5.y, s5.z = cx, cy, lerp(1, 0, slamT)
  s5.submerged = false
  local prevTx, prevTy = cx, cy
  local braceSign = -sweepDir
  for i = 4, 1, -1 do
    local s = segs[i]
    local sp = (SEG_SPACINGS[i] or 20) * lerp(0.86, 1.0, rebP)
    local segAng = awayAng + braceSign * (5 - i) * 0.055 * (1.0 - rebP * 0.5)
    local tx = prevTx + cos(segAng) * sp
    local ty = prevTy + sin(segAng) * sp
    s.x, s.y = tx, ty
    local tz
    if i == 1 then tz = lerp(14, 18, rebP) elseif i == 2 then tz = lerp(9, 10, rebP) elseif i == 3 then tz = lerp(4, 5, rebP) else tz = 1 end
    s.z = tz
    s.submerged = false
    prevTx, prevTy = tx, ty
  end

  -- Counter-torque through hips 6..10 so the whole back drives the whip
  prevTx, prevTy = cx, cy
  local hipShiftAng = curRear + hipTwist
  for i = 6, 10 do
    local s = segs[i]
    local uHip = (i - 5) / 5
    local sp = (SEG_SPACINGS[i - 1] or 18) * lerp(0.88, 1.0, rebP)
    local segAng = hipShiftAng + rearCurve * uHip
    local tx = prevTx + cos(segAng) * sp
    local ty = prevTy + sin(segAng) * sp
    local startZ = WINDUP_SPINE_Z[i] or 12
    local midZ = lerp(0, 12, uHip)
    local endZ = lerp(0, 4, uHip)
    s.x, s.y = tx, ty
    s.z = isActive and lerp(startZ, midZ, slamT) or lerp(midZ, endZ, rebP)
    s.submerged = false
    prevTx, prevTy = tx, ty
  end
  local pivX, pivY = segs[10].x, segs[10].y

  -- Tail whip chain 11..16 (active whip + smooth follow-through relaxation)
  local stretch = isActive and (1.0 + 0.08 * sin(whipP * PI)) or lerp(1.0, 1.0, rebP)
  local relaxAng = centerAng + sweepDir * (arcHalf * 0.22)
  local tailStartX, tailStartY = pivX, pivY
  for i = 11, SEG_COUNT do
    local s = segs[i]
    local u = (i - 10) / (SEG_COUNT - 10)
    local sp = (SEG_SPACINGS[i - 1] or 15) * stretch
    local segAng
    if isActive then
      local segP = clamp01(whipP * 1.18 - u * 0.18)
      local easedP = (segP < 0.5) and (2.0 * segP * segP) or (1.0 - ((-2.0 * segP + 2.0) ^ 2) * 0.5)
      segAng = startA + span * easedP
    else
      segAng = lerp(endA, relaxAng + sweepDir * 0.04 * u, rebP)
    end
    local curX = tailStartX + cos(segAng) * sp
    local curY = tailStartY + sin(segAng) * sp
    s.x, s.y = curX, curY
    local highZ = lerp(32, 64, u)
    local apexZ = lerp(12, 18, u)
    local endZ = lerp(4, 8, u)
    s.z = isActive and lerp(highZ, apexZ, slamT) or lerp(apexZ, endZ, rebP)
    s.submerged = false
    tailStartX, tailStartY = curX, curY
  end

  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
  e.x = segs[1].x
  e.y = segs[1].y
  e.prevHeadX = e.x
  e.prevHeadY = e.y
  e.angle = segs[1].angle
  updateFacingHysteresis(e, e.angle, 0.26)
  e.tailWhipPrevTipAng = e.tailWhipTipAng or startA
  e.tailWhipTipAng = atan2(segs[SEG_COUNT].y - pivY, segs[SEG_COUNT].x - pivX)
  e.tailWhipSweepProg = cp
end

local function enterStateLeapExit(e, targetState, nextTimer)
  local dirAng = e.angle or ((e.facing == -1) and PI or 0)
  e.actionState = "LEAP_EXIT"
  e.actionTimer = 18
  e.maxActionTimer = 18
  e.isSubmerged = false
  e.isTargetable = true
  e.isExposed = false
  e.damageMitigation = 0
  e.damageTakenMult = 1.0
  e.leapExitTargetState = targetState or "RECOVERY"
  e.leapExitNextTimer = nextTimer or ((e.phase == 2) and 34 or 48)
  e.leapExitStartX = e.x
  e.leapExitStartY = e.y
  e.leapExitDirX = cos(dirAng)
  e.leapExitDirY = sin(dirAng)
  e.prevHeadX = e.x
  e.prevHeadY = e.y
  if e.craterA then e.craterA.targetOpen = 0.0 end
  if e.craterB then e.craterB.targetOpen = 1.0 end
  if e.phase == 2 then
    emitLightFlash(e.x, e.y, 180, 0.26, 0.96, 0.42, 0.52, 12)
  else
    emitLightFlash(e.x, e.y, 165, 0.96, 0.78, 0.42, 0.44, 12)
  end
end

local function launchCataclysmLeap(e, world, launchX, launchY, cx, cy, bossHazards, audioMod)
  local fromReposition = (e.actionState == "CATACLYSM_BURROW_REPOSITION")
  local landX, landY = M.moveTowardBounded(launchX, launchY, cx, cy, 380)
  e.leapStartX, e.leapStartY = launchX, launchY
  e.leapLandX, e.leapLandY = landX, landY
  local ldx = landX - launchX
  e.leapCurveSide = (abs(ldx) >= 18) and ((ldx >= 0) and 1 or -1) or ((e.facing == -1) and -1 or 1)
  e.leapLanded = false
  e.leapPuddleIdx = 0
  if fromReposition then
    M.resetCraterState(e.craterA, launchX, launchY + 18, 70, 29, 0.10, 1.0, 1.0, 14, 26)
  else
    e.craterA.x, e.craterA.y, e.craterA.rx, e.craterA.ry = launchX, launchY + 18, 70, 29
    e.craterA.targetOpen = 1.0
    e.craterA.open = max(0.10, min(1.0, e.craterA.open or 0.10))
    e.craterA.burstEnergy = max(e.craterA.burstEnergy or 0, 0.90)
  end
  M.resetCraterState(e.craterB, landX, landY + 18, 76, 30, 0.0, 0.0, 0.0, 0, 0)
  e.actionState = "CATACLYSM_LEAP"
  e.actionTimer = 46
  e.maxActionTimer = 46
  e.isSubmerged = false
  e.isTargetable = true
  e.jawOpen = 0.0
  clearCrestTrail(e)
  e.activeLeapTel = bossHazards.addTelegraph(world, {
    type = "SAND_LEAP_LAND", startX = e.leapStartX, startY = e.leapStartY + 10, x = landX, y = landY + 10, radius = 112,
    timer = 46, maxTimer = 46, damage = 0, boss = e, followBoss = false, isPhase2 = true, morph = 1.0,
  })
  if audioMod and audioMod.play then audioMod.play("worm_breach_roar", 0.80, { pitch = 1.14 }) end
end

local function startAttack(world, player, e, sk, bossHazards, audioMod, comboMode)
  e.currentSkill = sk
  e.lastUsedSkill = sk
  e.comboBileFan = false
  e.quicksandShort = false
  if sk == "AMBUSH_BREACH" or sk == "DUNE_LEAP" then
    e.consecutiveSubmerged = (e.consecutiveSubmerged or 0) + 1
  else
    e.consecutiveSubmerged = 0
  end
  e.isExposed = false
  e.damageMitigation = 0
  e.damageTakenMult = 1.0
  local isP2 = (e.phase == 2)
  local fc = (world and world.frameCount) or 0
  local tgtX, tgtY = getEffectiveTarget(e, player, fc)
  local ang = atan2(tgtY - e.y, tgtX - e.x)
  if sk ~= "TAIL_WHIP" then
    e.angle = ang
    e.facing = (cos(ang) >= 0) and 1 or -1
  end

  if sk == "AMBUSH_BREACH" then
    e.actionState = "BURROW_DIVE"
    e.actionTimer = (comboMode == "fast_breach") and 16 or 22
    e.maxActionTimer = e.actionTimer
    e.diveX, e.diveY = e.x, e.y
    local hpFrac = (e.hp or 0) / max(1, e.maxHp or M.CONFIG.hp)
    e.breachChainsLeft = (comboMode == "fast_breach") and 1 or (isP2 and ((hpFrac < 0.25) and 3 or 2) or 1)
    e.breachRadius = isP2 and 94 or 86
    e.breachHitPlayer = false
    e.breachDidStrike = false
    M.resetCraterState(e.craterA, e.x, e.y + 18, 66, 26, max(e.craterA.open or 0, 0.25), 1.0, 0.72, max(e.craterA.pitRx or 0, 18), max(e.craterA.slumpRx or 0, 32))
    e.jawOpen = 0.0
    e.isTargetable = false
    e.isSubmerged = false
    clearCrestTrail(e)
    if audioMod and audioMod.play then audioMod.play("worm_burrow_rumble", 0.86, { pitch = 0.90 }) end

  elseif sk == "DUNE_LEAP" then
    e.actionState = "LEAP_WINDUP"
    e.actionTimer = 28
    e.maxActionTimer = 28
    local dist = sqrt((tgtX - e.x)^2 + (tgtY - e.y)^2)
    local leapDist = max(220, min(360, dist))
    e.leapStartX, e.leapStartY = e.x, e.y
    e.leapLandX = e.x + cos(ang) * leapDist
    e.leapLandY = e.y + sin(ang) * leapDist
    local ldx = e.leapLandX - e.leapStartX
    e.leapCurveSide = (abs(ldx) >= 18) and ((ldx >= 0) and 1 or -1) or ((e.facing == -1) and -1 or 1)
    e.leapLanded = false
    e.leapPuddleIdx = 0
    e._leapWindupSnapCaptured = false
    e._leapWindupTremorBeat = 0
    M.resetCraterState(e.craterA, e.leapStartX, e.leapStartY + 18, 68, 28, 0.0, 0.0, 0.0, 0, 0)
    M.resetCraterState(e.craterB, e.leapLandX, e.leapLandY + 18, 70, 29, 0.0, 0.0, 0.0, 0, 0)
    e.isTargetable = true
    e.isSubmerged = false
    e.jawOpen = 0.0
    e.activeLeapTel = bossHazards.addTelegraph(world, {
      type = "SAND_LEAP_LAND",
      startX = e.leapStartX, startY = e.leapStartY + 10,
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
    if audioMod and audioMod.play then audioMod.play("worm_burrow_rumble", 0.74, { pitch = 1.06 }) end

  elseif sk == "SERPENT_COIL_DASH" then
    e.actionState = "COIL_DASH_WINDUP"
    local isFastCoil = (comboMode == "fast_coil")
    e.actionTimer = isFastCoil and (isP2 and 16 or 20) or (isP2 and 22 or 28)
    e.maxActionTimer = e.actionTimer
    e.coilPassesLeft = isFastCoil and 1 or (isP2 and 3 or 2)
    e.coilPassIdx = 0
    e.coilPivotStartAng = ang
    e.coilPivotDeltaAng = 0
    e.coilPivotSide = 1
    e.coilDashAngle = ang
    e.coilDashHit = false
    e.coilTension = 0
    e.coilLockNotified = false
    e.coilAnchorX = e.x
    e.coilAnchorY = e.y
    e._coilSnapCaptured = false
    local s6 = e.segments and e.segments[6]
    if s6 then
      local lat = (s6.x - e.x) * (-sin(ang)) + (s6.y - e.y) * cos(ang)
      e.coilWaveSign = (lat >= 0) and 1 or -1
    else
      e.coilWaveSign = 1
    end
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.45
    e.jawOpen = 0.35
    e.activeCoilTel = bossHazards.addTelegraph(world, {
      type = "SAND_COIL_LANE",
      x = e.x, y = e.y,
      angle = ang,
      length = isP2 and 360 or 340,
      width = 64,
      timer = e.actionTimer,
      maxTimer = e.actionTimer,
      lockFraction = 0.55,
      locked = false,
      damage = 0,
      boss = e,
      followBoss = true,
      isPhase2 = isP2,
      morph = e.morphProgress or 0,
    })
    if audioMod and audioMod.play then audioMod.play("charge", 0.75, { pitch = 0.86 }) end

  elseif sk == "QUICKSAND_MAW" then
    local isShortQ = (comboMode == "short_quicksand")
    e.actionState = "QUICKSAND_WINDUP"
    e.actionTimer = isShortQ and 18 or 22
    e.maxActionTimer = e.actionTimer
    e.quicksandShort = isShortQ
    e.quicksandCooldown = 420
    e.quicksandStartHp = e.hp
    e.quicksandBreakThreshold = max(1, floor((e.maxHp or M.CONFIG.hp) * 0.08 + 0.5))
    e.quicksandDmgTaken = 0
    e.quicksandBiteAcc = 0
    e.quicksandSpiralAcc = 0
    e.quicksandSpiralAng = ang
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0
    e.jawOpen = 0.72
    local mx = e.x + cos(ang) * 20
    local my = e.y + sin(ang) * 14
    local mawRad = isP2 and 280 or 250
    local qMax = isShortQ and 120 or 189
    e.quicksandMaw = {
      active = true,
      x = mx, y = my,
      radius = mawRad, biteRadius = 95,
      timer = qMax, maxTimer = qMax,
      progress = 0, breakProgress = 0,
      isPhase2 = isP2, windup = true,
    }
    if audioMod and audioMod.play then audioMod.play("worm_quicksand_pull", 0.86, { pitch = 0.94 }) end

  elseif sk == "BROOD_SPAWN" then
    e.actionState = "BROOD_SPAWN"
    e.actionTimer = 44
    e.maxActionTimer = 44
    e.broodDidSpawn = false
    e.broodCooldown = 660
    e.isTargetable = true
    e.isSubmerged = false
    e.jawOpen = 0.82
    if audioMod and audioMod.play then audioMod.play("worm_breach_roar", 0.76, { pitch = 1.10 }) end

  elseif sk == "TAIL_WHIP" then
    local segs = e.segments
    if not e._poseSnapX then
      e._poseSnapX = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
      e._poseSnapY = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
      e._poseSnapZ = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    end
    if not e._poseTgtX then
      e._poseTgtX = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
      e._poseTgtY = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
      e._poseTgtZ = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    end
    local s1 = (segs and segs[1]) or e
    local mid = (segs and segs[5]) or e
    local piv0 = (segs and segs[10]) or e
    local tip0 = (segs and segs[SEG_COUNT]) or e
    local turnStartCx, turnStartCy = mid.x or e.x, mid.y or e.y
    local mdx, mdy = tgtX - turnStartCx, tgtY - turnStartCy
    local dMid = sqrt(mdx * mdx + mdy * mdy)
    local toPAng = (dMid > 0.5) and atan2(mdy, mdx) or atan2(tgtY - (piv0.y or e.y), tgtX - (piv0.x or e.x))
    local shift = 0
    if dMid < 130 then
      shift = -min(18, 130 - dMid)
    elseif dMid > 185 then
      shift = min(18, dMid - 185)
    end
    local turnTgtCx = turnStartCx + cos(toPAng) * shift
    local turnTgtCy = turnStartCy + sin(toPAng) * shift
    local centerAng = toPAng
    local awayAng = wrapAngleDiff(centerAng + PI)
    local axDx = (s1.x or e.x) - (piv0.x or e.x)
    local axDy = (s1.y or e.y) - (piv0.y or e.y)
    local curAxisStart = (axDx * axDx + axDy * axDy > 1.0) and atan2(axDy, axDx) or (e.angle or 0)
    local axisDelta = wrapAngleDiff(awayAng - curAxisStart)
    local initAng = atan2((tip0.y or piv0.y or e.y) - (piv0.y or e.y), (tip0.x or (piv0.x or e.x) - 40) - (piv0.x or e.x))
    local arcHalf = PI * 0.40
    local function pickTailSweepDir(aDelta, cAng)
      if abs(aDelta) > 0.45 then
        return (aDelta >= 0) and 1 or -1
      end
      local dPos = abs(wrapAngleDiff(initAng - (cAng - arcHalf)))
      local dNeg = abs(wrapAngleDiff(initAng - (cAng + arcHalf)))
      local dir = (dPos <= dNeg) and 1 or -1
      if abs(dPos - dNeg) < 1.15 then
        local upPos = sin(cAng - arcHalf) < sin(cAng + arcHalf)
        dir = upPos and 1 or -1
      end
      return dir
    end
    local sweepDir = pickTailSweepDir(axisDelta, centerAng)
    local pivFinalX, pivFinalY = M.evalTailWhipPivot(turnTgtCx, turnTgtCy, awayAng, sweepDir)
    local cAng2 = atan2(tgtY - pivFinalY, tgtX - pivFinalX)
    local dC = wrapAngleDiff(cAng2 - toPAng)
    if dC > 0.35 then dC = 0.35 elseif dC < -0.35 then dC = -0.35 end
    centerAng = wrapAngleDiff(toPAng + dC)
    awayAng = wrapAngleDiff(centerAng + PI)
    axisDelta = wrapAngleDiff(awayAng - curAxisStart)
    sweepDir = pickTailSweepDir(axisDelta, centerAng)
    pivFinalX, pivFinalY = M.evalTailWhipPivot(turnTgtCx, turnTgtCy, awayAng, sweepDir)

    local windupDur = isP2 and 28 or 32
    e.actionState = "TAIL_WHIP_WINDUP"
    e.actionTimer = windupDur
    e.maxActionTimer = windupDur
    e.tailWhipCooldown = isP2 and 220 or 260
    e.tailWhipTurnStartCx = turnStartCx
    e.tailWhipTurnStartCy = turnStartCy
    e.tailWhipTurnTgtCx = turnTgtCx
    e.tailWhipTurnTgtCy = turnTgtCy
    e.tailWhipAxisStart = curAxisStart
    e.tailWhipAxisDelta = axisDelta
    e.tailWhipAwayAng = awayAng
    e.tailWhipPivotX = pivFinalX
    e.tailWhipPivotY = pivFinalY
    e.tailWhipBaseZ = piv0.z or 0
    e.tailWhipCenterAng = centerAng
    e.tailWhipArcHalf = arcHalf
    e.tailWhipDir = sweepDir
    e.tailWhipInitAng = initAng
    e.tailWhipInitRelAng = wrapAngleDiff(initAng - wrapAngleDiff(curAxisStart + PI))
    e.tailWhipStartAng = centerAng - sweepDir * arcHalf
    e.tailWhipEndAng = centerAng + sweepDir * arcHalf
    e.tailWhipTipAng = e.tailWhipStartAng
    e.tailWhipPrevTipAng = e.tailWhipStartAng
    e.tailWhipSweepProg = 0
    e.tailWhipRadius = isP2 and 168 or 152
    e.tailWhipDidSnap = false
    e.tailWhipHitDone = false
    e.tailWhipTension = 0.08
    if segs and #segs >= SEG_COUNT then
      local savedX, savedY, savedAng, savedFac = e.x, e.y, e.angle, e.facing
      for i = 1, SEG_COUNT do
        local s = segs[i]
        e._poseTgtX[i] = s.x or e.x
        e._poseTgtY[i] = s.y or e.y
        e._poseTgtZ[i] = s.z or 0
        e._poseSnapX[i] = 0
        e._poseSnapY[i] = 0
        e._poseSnapZ[i] = 0
      end
      applyTailWhipWindupPose(e, 0)
      for i = 1, SEG_COUNT do
        local s = segs[i]
        e._poseSnapX[i] = e._poseTgtX[i] - (s.x or 0)
        e._poseSnapY[i] = e._poseTgtY[i] - (s.y or 0)
        e._poseSnapZ[i] = e._poseTgtZ[i] - (s.z or 0)
        s.x = e._poseTgtX[i]
        s.y = e._poseTgtY[i]
        s.z = e._poseTgtZ[i]
      end
      renderer.BODY_PARTS.recomputeProjectedChain(segs)
      for i = 1, SEG_COUNT do
        segs[i].angle = atan2(segs[i].ty, segs[i].tx)
      end
      e.x, e.y, e.angle, e.facing = savedX, savedY, savedAng, savedFac
      e.prevHeadX, e.prevHeadY = savedX, savedY
    end
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0
    e.jawOpen = isP2 and 0.62 or 0.40
    e.activeTailTel = bossHazards.addTelegraph(world, {
      type = "SAND_TAIL_SWEEP",
      x = pivFinalX, y = pivFinalY,
      angle = centerAng,
      arcHalf = arcHalf,
      sweepDir = sweepDir,
      radius = e.tailWhipRadius,
      timer = e.actionTimer,
      maxTimer = e.actionTimer,
      damage = 0,
      boss = e,
      followBoss = false,
      isPhase2 = isP2,
      morph = e.morphProgress or 0,
    })
    if audioMod and audioMod.play then audioMod.play("worm_burrow_rumble", 0.80, { pitch = 1.35 }) end

  elseif sk == "SERPENT_RING" then
    local ringR = 175
    local ringDir = ((e.orbitDir or 1) >= 0) and 1 or -1
    local rcx, rcy = M.moveTowardBounded(e.x, e.y, tgtX, tgtY, 190)
    local entryAng = atan2(e.y - rcy, e.x - rcx)
    if (e.x - rcx)^2 + (e.y - rcy)^2 < 1 then entryAng = PI end
    local gapHalf = (65 * PI / 180) * 0.5
    local gapAng = entryAng - ringDir * gapHalf
    e.actionState = "RING_WINDUP"
    e.actionTimer = 28
    e.maxActionTimer = 28
    e.ringCooldown = 660
    e.ringCx = rcx
    e.ringCy = rcy
    e.ringR = ringR
    e.ringCurrentR = ringR
    e.ringDir = ringDir
    e.ringStartX = e.x
    e.ringStartY = e.y
    e.ringStartAng = entryAng
    e.ringGapHalf = gapHalf
    e.ringGapAng = gapAng
    e.ringShardAcc = 0
    e.ringShardIdx = 0
    e.ringLungeHit = false
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.35
    e.jawOpen = 0.62
    e.hoodFlare = 1.18
    e.activeRingTel = bossHazards.addTelegraph(world, {
      type = "SAND_RING_GAP",
      x = rcx, y = rcy,
      radius = ringR,
      angle = entryAng,
      sweepDir = ringDir,
      gapAng = gapAng,
      gapHalf = gapHalf,
      windupFrames = 28,
      ringFrames = 72,
      timer = 100,
      maxTimer = 100,
      damage = 0,
      boss = e,
      followBoss = false,
      isPhase2 = true,
      morph = 1.0,
    })
    if audioMod and audioMod.play then
      audioMod.play("worm_burrow_rumble", 0.84, { pitch = 0.86 })
      audioMod.play("charge", 0.72, { pitch = 0.92 })
      audioMod.play("forcefield", 0.50, { pitch = 0.88 })
    end
    emitLightFlash(rcx, rcy, 195, 0.28, 0.96, 0.44, 0.54, 14)

  elseif sk == "DESERT_CATACLYSM" then
    e.actionState = "CATACLYSM_WINDUP"
    e.actionTimer = 34
    e.maxActionTimer = 34
    e.cataclysmCooldown = 900
    e.cataclysmCenterX = tgtX
    e.cataclysmCenterY = tgtY
    e.cataclysmRadius = 400
    e.cataclysmBreachesLeft = 3
    e.diveX, e.diveY = e.x, e.y
    e.isCataclysmActive = true
    e.desertCataclysm = {
      active = true,
      cx = tgtX, cy = tgtY,
      radius = 400,
      alpha = 0,
      stormPhase = 0,
      tickTimer = 0,
      isPhase2 = true,
    }
    M.resetCraterState(e.craterA, e.x, e.y + 18, 72, 29, max(e.craterA.open or 0, 0.30), 1.0, 0.85, max(e.craterA.pitRx or 0, 22), max(e.craterA.slumpRx or 0, 36))
    e.isTargetable = false
    e.isSubmerged = false
    e.jawOpen = 0.92
    clearCrestTrail(e)
    if audioMod and audioMod.play then
      audioMod.play("worm_breach_roar", 0.96, { pitch = 0.76 })
      audioMod.play("worm_burrow_rumble", 0.84, { pitch = 0.72 })
    end

  else -- ACID_BILE_BARRAGE
    local isFastBile = (comboMode == "fast_bile")
    e.actionState = "BILE_WINDUP"
    e.actionTimer = isFastBile and (isP2 and 16 or 18) or (isP2 and 24 or 30)
    e.maxActionTimer = e.actionTimer
    e.bileCount = isFastBile and 3 or (isP2 and 8 or 5)
    e.comboBileFan = isFastBile
    e.bileFired = 0
    e.bileShotCd = 0
    e.bileStage = 0
    e.bileRingBaseAng = ang + PI / 5
    e.isTargetable = true
    e.isSubmerged = false
    e.jawOpen = 0.86
    if audioMod and audioMod.play then audioMod.play("acid", 0.70, { pitch = 0.82 }) end
  end
end
M.startAttack = startAttack

-- Chained choreography (Fase 29): F1 (~30% chance), F2 (~45% chance), max 2 moves before RECOVERY/STAGGER, stealth aborts
local function tryTriggerCombo(world, player, e, sourceSkill, bossHazards, audioMod)
  if isPlayerStealthed(player) then
    e.comboNext = nil
    e.comboMode = nil
    e.comboChainCount = 0
    e.comboBileFan = false
    e.quicksandShort = false
    return false
  end
  if (e.comboChainCount or 0) >= 1 then
    e.comboNext = nil
    e.comboMode = nil
    return false
  end
  local nextSk = e.comboNext
  local nextMode = e.comboMode
  if not nextSk then
    local isP2 = (e.phase == 2)
    local chance = isP2 and 0.45 or 0.30
    if random() < chance then
      if not isP2 then
        if sourceSkill == "SERPENT_COIL_DASH" then
          nextSk, nextMode = "ACID_BILE_BARRAGE", "fast_bile"
        elseif sourceSkill == "TAIL_WHIP" then
          nextSk, nextMode = "AMBUSH_BREACH", "fast_breach"
        end
      else
        if sourceSkill == "DUNE_LEAP" then
          nextSk, nextMode = "AMBUSH_BREACH", "fast_breach"
        elseif sourceSkill == "SERPENT_RING" then
          if (e.quicksandCooldown or 0) <= 0 then
            nextSk, nextMode = "QUICKSAND_MAW", "short_quicksand"
          else
            nextSk, nextMode = "DUNE_LEAP", nil
          end
        elseif sourceSkill == "TAIL_WHIP" then
          nextSk, nextMode = "SERPENT_COIL_DASH", "fast_coil"
        end
      end
    end
  end
  if not nextSk then return false end
  e.comboNext = nil
  e.comboMode = nil
  e.comboChainCount = (e.comboChainCount or 0) + 1
  e.lastComboPair = tostring(sourceSkill) .. "->" .. tostring(nextSk)
  if audioMod and audioMod.play then audioMod.play("charge", 0.55, { pitch = 1.18 }) end
  startAttack(world, player, e, nextSk, bossHazards, audioMod, nextMode)
  return true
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
  e.introApproachDuration = intro.APPROACH_DURATION
  e.introClassicDuration = intro.CLASSIC_DURATION
  e.introTimer = e.introDuration
  if e._fromSpawnerInit == true then
    e._fromSpawnerInit = nil
    if e.introBreachX == nil then e.introBreachX, e.introBreachY = ex, ey end
    if e.introStartX == nil then e.introStartX = e.introBreachX - face * (intro.APPROACH_START_DIST - intro.BREACH_DIST); e.introStartY = e.introBreachY end
    if e.introPlayerX == nil then e.introPlayerX = e.introBreachX + face * intro.BREACH_DIST; e.introPlayerY = e.introBreachY end
    e.x, e.y = e.introStartX, e.introStartY
  else
    e.introBreachX, e.introBreachY = ex, ey
    e.introStartX = ex - face * (intro.APPROACH_START_DIST - intro.BREACH_DIST)
    e.introStartY = ey
    e.introPlayerX = ex + face * intro.BREACH_DIST
    e.introPlayerY = ey
    e.x, e.y = e.introStartX, e.introStartY
  end
  local brX, brY = e.introBreachX, e.introBreachY
  e.actionTimer = 0
  e.maxActionTimer = 1
  e.phase = 1
  e.morphProgress = 0.0
  e.skipMorphAnim = false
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
  e.visualFlipY = face
  e.segFlip = { face,face,face,face,face,face,face,face,face,face,face,face,face,face,face,face }
  e.segFlipFrom = { face,face,face,face,face,face,face,face,face,face,face,face,face,face,face,face }
  e.segFlipProg = { 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1 }
  e._segFlipLastFc = nil
  e.leapCurveSide = face

  e.skillCooldown = 40
  e.orbitDir = 1
  e.tailWhipCooldown = 0
  e.ringCooldown = 0
  e.comboNext = nil
  e.comboMode = nil
  e.comboChainCount = 0
  e.comboBileFan = false
  e.quicksandShort = false
  e.lastComboPair = nil
  e.ringCx = 0; e.ringCy = 0; e.ringR = 175; e.ringCurrentR = 175
  e.ringGapAng = 0; e.ringGapHalf = (65 * PI / 180) * 0.5
  e.ringStartAng = 0; e.ringDir = 1
  e.ringStartX = 0; e.ringStartY = 0
  e.ringShardAcc = 0; e.ringShardIdx = 0
  e.ringLungeHit = false
  e.ringLungeStartX = 0; e.ringLungeStartY = 0
  e.ringLungeEndX = 0; e.ringLungeEndY = 0
  e.activeRingTel = nil
  e.quicksandCooldown = 180
  e.broodCooldown = 240
  e.cataclysmCooldown = 240
  e.quicksandMaw = nil
  e.desertCataclysm = nil
  e.isCataclysmActive = false
  e.cataclysmBoltTimer = 0
  e.lastSeenPlayerX = e.introPlayerX
  e.lastSeenPlayerY = e.introPlayerY
  e.deathTimer = 0
  e.deathMaxTimer = M.DEATH_DURATION
  e.deathProgress = 0
  e.defeatProgress = 0
  e.deathAct = 0
  e.deathHitstop = 0
  e.deathSeed = 0
  e.deathSkipping = false
  e.deathSkipFadeTimer = 0
  e.deathSkipStartProg = 0
  e.deathSkipStartStorm = 0
  e.deathStormSfxPlayed = false
  e.deathCollapseSfxPlayed = false
  e.deathAshOmenPlayed = false
  e.deathImpactHitstopDone = false
  e.deathImpactShockwaveDone = false
  e.deathLightningCount = 0
  e.deathAnchorX = ex
  e.deathAnchorY = ey
  e.deathStorm = {
    active = false,
    intensity = 0,
    wallProgress = 0,
    ashBlend = 0,
    lightningFrac = 0,
    windAngle = -0.24,
    seed = 0,
  }
  e.deathCascadeSeg = 0
  e.deathBeat1Flashes = 0
  e.deathSlamCount = 0
  e._deathFallStarted = false
  e._deathVelZ = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  e._deathLanded = { false,false,false,false,false,false,false,false,false,false,false,false,false,false,false,false }
  e.deathDustAcc = 0
  e.sensoryPulse = 0
  e.hoodFlare = 1.0
  e.coilTension = 0
  e.coilLockNotified = false
  e.coilAnchorX = ex
  e.coilAnchorY = ey
  e.coilWaveSign = 1
  e._coilSnapCaptured = false
  e.activeCoilTel = nil
  e.burrowExtended = false
  e.reproMode = nil
  e.eyeLookX = 0
  e.eyeLookY = 0
  e.bileDripAcc = 0
  e.staggerSteamAcc = 0
  e.lastUsedSkill = nil
  e.consecutiveSubmerged = 0
  e.delayedActions = {}
  e.activeEggs = {}
  e._nextEggId = 0
  e.eggShells = {}
  for i = 1, 6 do
    e.eggShells[i] = { active = false, x = 0, y = 0, isPhase2 = false, hatched = false, life = 0, maxLife = 180, seed = 0, stamp = 0 }
  end
  e._eggShellStamp = 0
  e.outcrops = {}
  e.outcropCooldown = 0
  e._nextOutcropId = 0

  e.titleTimer = 0
  e.titleMaxTimer = 180
  e.hasTriggeredTitle = false
  e.introBeat0a = false
  e.introBeat0b = false
  e.introBeat0c = false
  e.introBeat1 = false
  e.introBeat2 = false
  e.introBeat3 = false
  e.introBeat4 = false
  e.introBeatTitle = false

  e.segments = allocateSegments(brX, brY, face)
  M.seedBodyBehindHead(e, 20)
  e._poseSnapX = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  e._poseSnapY = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  e._poseSnapZ = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  e._poseTgtX  = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  e._poseTgtY  = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  e._poseTgtZ  = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  e._breachSnapCaptured = false
  e._ecdiseBaseCaptured = false
  e.crestTrail = allocateCrestTrail()
  e.crestTrailCount = 0
  e.crestTrailAcc = 0
  e.craterA = makeCraterState(brX, brY + 58, 68, 28)
  e.craterB = makeCraterState(brX, brY + 58, 68, 28)

  spawnBodyHitNodes(e, world)
  syncBodyHitNodes(e)
end

function M.applyEcdiseCinematicPose(e, p, morph, fc)
  local segs = e and e.segments
  if not segs or #segs < SEG_COUNT then return end
  if not e._poseSnapX then
    e._poseSnapX = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseSnapY = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseSnapZ = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  end
  local baseX, baseY, baseZ = e._poseSnapX, e._poseSnapY, e._poseSnapZ
  if not e._ecdiseBaseCaptured then
    for i = 1, SEG_COUNT do
      local s = segs[i]
      baseX[i] = s.x or 0
      baseY[i] = s.y or 0
      baseZ[i] = s.z or 0
    end
    e._ecdiseBaseCaptured = true
  end

  local pc = clamp01(p or 0)
  local mp = clamp01(morph or 0)
  local fNow = fc or 0
  local faceSign = (e.facing == -1) and -1 or 1
  local rise = smoothstep(pc / 0.58)
  local settle = (pc > 0.82) and smoothstep((pc - 0.82) / 0.18) or 0
  local rearing = rise * (1.0 - 0.54 * settle)
  local shudderAmp = 3.2 * sin(mp * PI)
  local blend = min(1.0, 0.25 + rearing * 0.75)

  for i = 1, SEG_COUNT do
    local s = segs[i]
    local uAnt = (i <= 9) and (1.0 - (i - 1) / 8) or 0
    local coilLat = sin(fNow * 0.12 + i * 0.55) * (4.5 * rearing * uAnt)
    local retractX = -faceSign * (uAnt * 26 * rearing)
    local shX = sin(fNow * 1.45 + i * 1.15) * shudderAmp * (0.45 + 0.55 * uAnt)
    local shY = cos(fNow * 1.72 + i * 0.85) * shudderAmp * 0.55 * (0.45 + 0.55 * uAnt)
    local targetZ = (uAnt ^ 1.35) * (96 * rearing) + ((i >= 14) and ((i - 13) * 3.0) or 0)
    s.x = baseX[i] + retractX + shX
    s.y = baseY[i] + coilLat + shY
    s.z = lerp(baseZ[i], targetZ, blend)
    s.submerged = false
  end

  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
  local s1 = segs[1]
  local aimTgt = (faceSign == -1) and (PI - 0.26) or (-0.26)
  s1.angle = s1.angle + wrapAngleDiff(aimTgt - s1.angle) * (0.55 * rearing)

  e.hoodFlare = 1.0 + 0.24 * max(sin(mp * PI), 0.78 * rearing) + 0.04 * rearing * (0.5 + 0.5 * sin(fNow * 0.55))
  if pc < 0.75 then
    e.jawOpen = lerp(0.42, 0.88, smoothstep(pc / 0.75))
  else
    e.jawOpen = lerp(0.98, 0.90, smoothstep((pc - 0.75) / 0.25))
  end
  e.x = s1.x
  e.y = s1.y
  e.prevHeadX = e.x
  e.prevHeadY = e.y
end

-- Phase 04: Coiled-spring windup solver (zero-GC, attached on M to keep M.update <= 60 upvalues)
local COIL_ENV = { 0.0, 0.65, 0.96, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.86, 0.66, 0.48, 0.34 }

function M.applyCoilSpringWindupPose(e, p, aimAng, fc)
  local segs = e and e.segments
  if not segs or #segs < SEG_COUNT then return end
  if not e._poseSnapX then
    e._poseSnapX = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseSnapY = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
    e._poseSnapZ = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 }
  end
  local snapX, snapY, snapZ = e._poseSnapX, e._poseSnapY, e._poseSnapZ
  if not e._coilSnapCaptured then
    for i = 1, SEG_COUNT do
      local s = segs[i]
      snapX[i] = s.x or 0
      snapY[i] = s.y or 0
      snapZ[i] = s.z or 0
    end
    e.coilAnchorX = e.coilAnchorX or e.x or 0
    e.coilAnchorY = e.coilAnchorY or e.y or 0
    e._coilSnapCaptured = true
  end

  local cp = clamp01(p or 0)
  local coil = smoothstep(clamp01(cp / 0.82))
  local tension = smoothstep(clamp01((cp - 0.30) / 0.70))
  local poseBlend = smoothstep(clamp01(cp / 0.28))
  e.coilTension = tension

  local ang = aimAng or e.coilDashAngle or e.angle or 0
  local fwdX, fwdY = cos(ang), sin(ang)
  local perpX, perpY = -fwdY, fwdX
  local wSign = (e.coilWaveSign == -1) and -1 or 1
  local anchorX = e.coilAnchorX or e.x or 0
  local anchorY = e.coilAnchorY or e.y or 0

  -- Head retracts physically along -aimAng while crouching low and opening jaws
  local retract = 26 * coil
  local headX = anchorX - fwdX * retract
  local headY = anchorY - fwdY * retract
  local headZ = lerp(22, 13, coil)
  e.jawOpen = lerp(0.35, 0.88, coil)
  e.hoodFlare = lerp(1.0, 1.30, coil)

  local s1 = segs[1]
  s1.x = lerp(snapX[1], headX, poseBlend)
  s1.y = lerp(snapY[1], headY, poseBlend)
  s1.z = lerp(snapZ[1], headZ, poseBlend)
  s1.radius = SEG_RADII[1] or 37
  s1.spacing = SEG_SPACINGS[1] or 21
  s1.submerged = false

  local spacingMult = lerp(1.0, 0.72, coil)
  local tailSpacingMult = lerp(1.0, 0.88, coil)
  local latAmp = lerp(18, 46, coil)
  local longDist = 0

  for i = 2, SEG_COUNT do
    local s = segs[i]
    local sp = SEG_SPACINGS[i - 1] or 18
    longDist = longDist + sp * ((i <= 13) and spacingMult or tailSpacingMult)
    local env = COIL_ENV[i] or 0.5
    local sWave = sin(((i - 1) / 11) * PI * 1.95)
    local lat = wSign * latAmp * env * sWave
    local tx = headX - fwdX * longDist + perpX * lat
    local ty = headY - fwdY * longDist + perpY * lat
    local tz
    if i <= 5 then
      local uN = 1 - (i - 1) / 5
      tz = headZ * (uN ^ 1.45) + coil * 3.5 * sin(((i - 1) / 5) * PI)
    elseif i <= 13 then
      tz = coil * 1.5 * sin(((i - 5) / 8) * PI)
    else
      tz = 0
    end
    s.x = lerp(snapX[i], tx, poseBlend)
    s.y = lerp(snapY[i], ty, poseBlend)
    if i >= 14 and cp >= 0.28 then
      s.z = 0
    else
      s.z = lerp(snapZ[i], tz, poseBlend)
    end
    s.radius = SEG_RADII[i] or 16
    s.spacing = SEG_SPACINGS[i] or 18
    s.submerged = false
  end

  -- Muscular high-frequency tremor in segments 1..8 during final 28% windup
  if cp >= 0.72 then
    local trem = smoothstep((cp - 0.72) / 0.28)
    local fNow = fc or 0
    for i = 1, 8 do
      local s = segs[i]
      local tAmp = (1.6 + 2.6 * trem) * (1.0 - (i - 1) / 9)
      local ph = fNow * 1.95 + i * 1.37
      local dLat = sin(ph) * tAmp
      local dFwd = cos(ph * 1.23) * tAmp * 0.35
      s.x = s.x + perpX * dLat + fwdX * dFwd
      s.y = s.y + perpY * dLat + fwdY * dFwd
    end
  end

  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
  -- Blend anterior neck/head cleanly toward aimAng so jaws lock onto the lane
  segs[1].angle = segs[1].angle + wrapAngleDiff(ang - segs[1].angle) * 0.85
  if segs[2] then
    segs[2].angle = segs[2].angle + wrapAngleDiff(ang - segs[2].angle) * 0.40
  end
  e.x = segs[1].x
  e.y = segs[1].y
  e.prevHeadX = e.x
  e.prevHeadY = e.y
  e.angle = ang
  updateFacingHysteresis(e, ang, 0.26)
end

-- Fluid recoil compression for COIL_DASH_PIVOT (zero upvalues inside M.update)
function M.compressPivotChain(e, tension)
  local segs = e and e.segments
  if not segs or #segs < SEG_COUNT then return end
  local ct = clamp01(tension or 0)
  if ct <= 0.05 then return end
  local comp = lerp(1.0, 0.84, ct)
  for i = 2, 12 do
    local prev = segs[i - 1]
    local cur = segs[i]
    local dx = cur.x - prev.x
    local dy = cur.y - prev.y
    local d = sqrt(dx * dx + dy * dy)
    local tgt = (SEG_SPACINGS[i - 1] or 18) * comp
    if d > tgt and d > 0.001 then
      local inv = tgt / d
      cur.x = prev.x + dx * inv
      cur.y = prev.y + dy * inv
    end
  end
  renderer.BODY_PARTS.recomputeProjectedChain(segs)
  for i = 1, SEG_COUNT do
    segs[i].angle = atan2(segs[i].ty, segs[i].tx)
  end
end

-- Phase 05: bounded cataclysm breach entry (physical burrow if >75px away, never snaps!)
function M.startCataclysmBreachOrBurrow(world, e, tgtX, tgtY, stealthed, bossHazards, audioMod, cam, dt60)
  local cx = e.cataclysmCenterX or e.x
  local cy = e.cataclysmCenterY or e.y
  local rad = (e.cataclysmRadius or 400) - 70
  local tx, ty = M.moveTowardBounded(cx, cy, tgtX, tgtY, rad)
  local dx, dy = tx - e.x, ty - e.y
  local d = sqrt(dx * dx + dy * dy)
  if d > 75 and not stealthed then
    e.reproMode = "BREACH"
    e.reproStartX, e.reproStartY = e.x, e.y
    e.reproTargetX, e.reproTargetY = tx, ty
    e.actionState = "CATACLYSM_BURROW_REPOSITION"
    e.actionTimer = min(26, max(10, floor((d - 45) / 7.5 + 0.999)))
    e.maxActionTimer = e.actionTimer
    e.angle = atan2(dy, dx)
    e.facing = (cos(e.angle) >= 0) and 1 or -1
    e.isSubmerged = true
    e.isTargetable = false
    if e.craterA then e.craterA.targetOpen = 0.0 end
    clearCrestTrail(e)
    pushCrestTrail(e, dt60 or 1.0)
    if audioMod and audioMod.play then audioMod.play("worm_burrow_rumble", 0.78, { pitch = 0.98 }) end
  else
    e.breachX, e.breachY = e.x, e.y
    e.breachLocked = stealthed
    e.reproMode = nil
    e.isSubmerged = true
    e.isTargetable = false
    if e.craterA then e.craterA.targetOpen = 0.0 end
    e.actionState = "CATACLYSM_BREACH_WINDUP"
    local catWindup = M.CONFIG.cataclysmBreachWindup
    local catLockFrac = M.CONFIG.cataclysmBreachLockFrac
    e.breachLockFraction = catLockFrac
    e.actionTimer = catWindup
    e.maxActionTimer = catWindup
    e.activeBreachTel = bossHazards.addTelegraph(world, {
      type = "SAND_BOIL_BREACH", x = e.breachX, y = e.breachY, radius = 86,
      timer = catWindup, maxTimer = catWindup, lockFraction = catLockFrac, locked = stealthed,
      damage = 0, boss = e, followBoss = false, isPhase2 = true, morph = 1.0,
    })
    if stealthed then triggerCataclysmBreachBolt(e, e.breachX, e.breachY, audioMod, cam) end
  end
end

function M.getDeathElapsed(e)
  if not e then return 0 end
  local maxT = max(1, e.deathMaxTimer or M.DEATH_DURATION)
  return max(0, maxT - (e.deathTimer or 0))
end

function M.canSkipDeath(e)
  return e ~= nil
    and e.bossId == 5
    and not e.dead
    and e.actionState == "DEATH_COLLAPSE"
    and not e.deathSkipping
    and M.getDeathElapsed(e) >= M.DEATH_SKIP_MIN_FRAMES
    and (e.deathProgress or 0) < 0.90
end

function M.performDeathArenaSwap(world, player, e, cam, instant)
  if not e or e.deathArenaSwapped then return false end
  e.deathArenaSwapped = true
  if not world or world.arenaTheme ~= "SANDWORM" then return false end

  world.arenaTheme = "ASHLANDS"
  if groundCracks and groundCracks.clearSandScars then
    groundCracks.clearSandScars()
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
    envMod.transitionTo("ASHLANDS", 30, validCam)
  elseif envMod and envMod.setThemeImmediate then
    envMod.setThemeImmediate("ASHLANDS")
    if validCam and envMod.warmup then
      envMod.warmup("ASHLANDS", validCam)
    end
  end

  local obsMod = package.loaded["src.world.arenaObstacles"] or require("src.world.arenaObstacles")
  if obsMod and obsMod.isThemeEnabled and obsMod.isThemeEnabled("ASHLANDS") then
    if player and type(player.x) == "number" and type(player.y) == "number" then
      player.x, player.y = obsMod.findClearPosition("ASHLANDS", player.x, player.y, player.radius or 14)
    end
    local segs = e.segments
    local ax = e.deathAnchorX or (segs and segs[1] and segs[1].x) or e.x or 0
    local ay = e.deathAnchorY or (segs and segs[1] and segs[1].y) or e.y or 0
    local cax, cay = obsMod.findClearPosition("ASHLANDS", ax, ay, 24)
    local sdx, sdy = cax - ax, cay - ay
    e.deathAnchorX, e.deathAnchorY = cax, cay
    e.x, e.y = cax, cay
    if (sdx ~= 0 or sdy ~= 0) and segs then
      for i = 1, SEG_COUNT do
        local s = segs[i]
        if s then
          s.x = (s.x or 0) + sdx
          s.y = (s.y or 0) + sdy
        end
      end
      renderer.BODY_PARTS.recomputeProjectedChain(segs)
    end
  end
  return true
end

function M.skipDeathCollapse(world, player, e, _audioMod, cam)
  if not M.canSkipDeath(e) then return false end
  e.deathSkipping = true
  e.deathSkipFadeTimer = M.DEATH_SKIP_FADE_FRAMES
  e.deathSkipStartProg = e.deathProgress or 0
  e.deathSkipStartStorm = (e.deathStorm and e.deathStorm.intensity) or 0
  if not e.deathArenaSwapped then
    M.performDeathArenaSwap(world, player, e, cam, false)
  end
  if player then
    player.iFrames = max(player.iFrames or 0, 60)
    player.bossIFrames = max(player.bossIFrames or 0, 60)
  end
  return true
end

function M.updateDeathCollapse(world, player, e, dt60, combat, bossHazards, audioMod, cam, fc)
  local isP2 = (e.phase == 2 or (e.morphProgress or 0) >= 0.5)
  local maxT = max(1, e.deathMaxTimer or M.DEATH_DURATION)
  local ds = e.deathStorm
  if not ds then
    ds = { active = true, intensity = 0, wallProgress = 0, ashBlend = 0, lightningFrac = 0, windAngle = -0.24, seed = e.deathSeed or 0 }
    e.deathStorm = ds
  end

  e.isTargetable = false
  e.isSubmerged = false
  if player then
    player.iFrames = max(player.iFrames or 0, 60)
    player.bossIFrames = max(player.bossIFrames or 0, 60)
  end
  if e.craterA then e.craterA.targetOpen = 0 end
  if e.craterB then e.craterB.targetOpen = 0 end
  updateCraters(e, dt60)

  local segs = e.segments
  if not e._deathVelZ then e._deathVelZ = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 } end
  if not e._deathLanded then e._deathLanded = { false,false,false,false,false,false,false,false,false,false,false,false,false,false,false,false } end

  -- Smooth skip fade-out
  if e.deathSkipping then
    e.deathSkipFadeTimer = max(0, (e.deathSkipFadeTimer or M.DEATH_SKIP_FADE_FRAMES) - dt60)
    local skipU = clamp01(1 - (e.deathSkipFadeTimer / max(1, M.DEATH_SKIP_FADE_FRAMES)))
    local easeU = smoothstep(skipU)
    local pSkip = lerp(e.deathSkipStartProg or 0, 1.0, easeU)
    e.deathProgress = pSkip
    e.defeatProgress = pSkip
    e.deathAct = 4
    ds.active = true
    ds.intensity = lerp(e.deathSkipStartStorm or 0, 0.0, easeU)
    ds.wallProgress = lerp(ds.wallProgress or 0, 1.0, easeU)
    ds.ashBlend = 1.0
    ds.lightningFrac = 0
    if segs then
      local sinkZ = lerp(segs[1] and segs[1].z or 0, -18.0, min(1.0, 0.25 * dt60))
      for i = 1, SEG_COUNT do
        local s = segs[i]
        if s then s.z = min(s.z or 0, sinkZ); s.submerged = false end
      end
      renderer.BODY_PARTS.recomputeProjectedChain(segs)
    end
    if e.deathSkipFadeTimer <= 0 then
      if not e.deathArenaSwapped then
        M.performDeathArenaSwap(world, player, e, cam, true)
      end
      e.deathProgress = 1.0
      e.defeatProgress = 1.0
      ds.active = false
      ds.intensity = 0
      ds.wallProgress = 1.0
      ds.ashBlend = 1.0
      ds.lightningFrac = 0
      e.deathSkipping = false
      e.x = e.deathAnchorX or (segs and segs[1] and segs[1].x) or e.x
      e.y = e.deathAnchorY or (segs and segs[1] and segs[1].y) or e.y
      e.actionState = "DEAD"
      e.dead = true
      if world then
        local ps = world.boss5PostDeathStorm
        if ps then
          ps.timer = 14; ps.maxTimer = 14; ps.ashBlend = 1.0; ps.seed = e.deathSeed or 101; ps.isP2 = isP2; ps.x = e.x; ps.y = e.y
        else
          world.boss5PostDeathStorm = { timer = 14, maxTimer = 14, ashBlend = 1.0, seed = e.deathSeed or 101, isP2 = isP2, x = e.x, y = e.y }
        end
      end
      M.cleanupEntities(world, e, combat)
    end
    if segs and #segs >= SEG_COUNT then
      renderer.updateSegFlipFades(e, segs, (e.facing == -1) and -1 or 1, e.actionState, dt60, false)
      e._segFlipLastFc = fc
    end
    return
  end

  -- Brief impact hitstop when skull slams into sandstone
  if (e.deathHitstop or 0) > 0 then
    e.deathHitstop = max(0, e.deathHitstop - dt60)
    if cam and cam.triggerShake then cam.triggerShake(4.5) end
    if segs and #segs >= SEG_COUNT then
      renderer.updateSegFlipFades(e, segs, (e.facing == -1) and -1 or 1, e.actionState, dt60, false)
      e._segFlipLastFc = fc
    end
    return
  end

  e.deathTimer = max(0, (e.deathTimer or maxT) - dt60)
  local elapsed = maxT - e.deathTimer
  local p = clamp01(elapsed / maxT)
  e.deathProgress = p
  e.defeatProgress = p
  ds.active = true
  ds.lightningFrac = max(0, (ds.lightningFrac or 0) - (dt60 / 12))

  local velZ = e._deathVelZ
  local landed = e._deathLanded
  local act1End = M.DEATH_ACT1_END
  local act2End = M.DEATH_ACT2_END
  local act3End = M.DEATH_ACT3_END

  if elapsed <= act1End then
    -- Act 1 (0..84f): Reared agony, convulsions & 4 tail->throat fissure discharges
    e.deathAct = 1
    local b1 = clamp01(elapsed / act1End)
    local rise = smoothstep(min(1.0, elapsed / 32))
    e.jawOpen = lerp(0.85, 1.0, smoothstep(min(1.0, b1 * 1.4)))
    e.hoodFlare = 1.28 + sin(fc * 1.35) * 0.045
    e.sensoryPulse = clamp01(0.42 + 0.58 * b1)
    ds.intensity = lerp(0.0, 0.22, smoothstep(b1))
    ds.wallProgress = 0
    ds.ashBlend = 0
    if segs then
      for i = 1, SEG_COUNT do
        local s = segs[i]
        if s then
          local targetZ = 0
          if i <= 10 then
            targetZ = lerp(108, 0, ((i - 1) / 9) ^ 0.90) * (0.45 + 0.55 * rise)
          end
          s.z = lerp(s.z or 0, targetZ, min(1.0, 0.16 * dt60))
          s.x = s.x + sin(fc * 1.7 + i * 0.92) * (1.55 * (1 - (i - 1) / SEG_COUNT)) * dt60
          s.submerged = false
        end
        velZ[i] = 0
        landed[i] = false
      end
      renderer.BODY_PARTS.recomputeProjectedChain(segs)
      for i = 1, SEG_COUNT do
        local s = segs[i]
        if s then s.angle = atan2(s.ty, s.tx) end
      end
    end
    local flashes = e.deathBeat1Flashes or 0
    if (flashes < 1 and elapsed >= 16)
      or (flashes < 2 and elapsed >= 34)
      or (flashes < 3 and elapsed >= 52)
      or (flashes < 4 and elapsed >= 70) then
      flashes = flashes + 1
      e.deathBeat1Flashes = flashes
      local nodeIdx = (flashes == 1) and 14 or ((flashes == 2) and 10 or ((flashes == 3) and 5 or 1))
      local ns = segs and segs[nodeIdx]
      local fx, fy = (ns and ns.x) or e.x, (ns and (ns.y - (ns.z or 0) * 0.6)) or e.y
      if isP2 then
        emitLightFlash(fx, fy, 230, 0.28, 0.96, 0.44, 0.88, 16)
      else
        emitLightFlash(fx, fy, 230, 1.0, 0.82, 0.36, 0.88, 16)
      end
      if combat and combat.addHitParticles and (not world.particles or #world.particles < 180) then
        combat.addHitParticles(world, fx, fy, isP2 and "#44f05c" or "#ffcf66", 7)
      end
      if cam and cam.triggerShake then cam.triggerShake(3.4) end
      if audioMod and audioMod.play then
        audioMod.play("charge", 0.56, M.DEATH_AUDIO.charge[flashes] or M.DEATH_AUDIO.charge[1])
      end
    end
    if elapsed >= 78 and not e.deathStormSfxPlayed then
      e.deathStormSfxPlayed = true
      if audioMod and audioMod.play then
        audioMod.play("worm_death_sandstorm", 0.92, M.DEATH_AUDIO.sandstorm)
      end
    end
  elseif elapsed <= act2End then
    -- Act 2 (84..186f): Gravity skull slam + hitstop + damped bounce + head->tail cascade disintegration
    e.deathAct = 2
    local b2 = clamp01((elapsed - act1End) / (act2End - act1End))
    if not e.deathStormSfxPlayed then
      e.deathStormSfxPlayed = true
      if audioMod and audioMod.play then
        audioMod.play("worm_death_sandstorm", 0.92, M.DEATH_AUDIO.sandstorm)
      end
    end
    if not e._deathFallStarted then
      e._deathFallStarted = true
      if segs then
        for i = 1, SEG_COUNT do
          local s = segs[i]
          velZ[i] = (s and (s.z or 0) > 16) and -4.4 or -1.2
        end
      end
    end
    e.hoodFlare = lerp(1.28, 0.90, b2)
    e.jawOpen = lerp(1.0, 0.24, smoothstep(b2))
    e.sensoryPulse = max(0, 1.0 - b2 * 1.45)
    ds.intensity = lerp(0.22, 0.68, smoothstep(b2))
    ds.wallProgress = lerp(0.0, 0.25, b2 * b2)
    ds.ashBlend = 0
    if segs then
      for i = 1, SEG_COUNT do
        local s = segs[i]
        if s then
          if (s.z or 0) > 0.05 or velZ[i] > 0.1 or not landed[i] then
            velZ[i] = velZ[i] - 0.48 * dt60
            s.z = (s.z or 0) + velZ[i] * dt60
            if s.z <= 0 then
              s.z = 0
              if not landed[i] then
                landed[i] = true
                if i == 1 or (i == 4 and velZ[i] < -2.4) then
                  e.deathSlamCount = (e.deathSlamCount or 0) + 1
                  if i == 1 then
                    e.deathAnchorX = s.x
                    e.deathAnchorY = s.y
                    if not e.deathImpactHitstopDone then
                      e.deathImpactHitstopDone = true
                      e.deathHitstop = 4
                    end
                    if not e.deathCollapseSfxPlayed then
                      e.deathCollapseSfxPlayed = true
                      if audioMod and audioMod.play then
                        audioMod.play("worm_death_collapse", 0.96, M.DEATH_AUDIO.collapse)
                      end
                    end
                    if not e.deathImpactShockwaveDone and bossHazards and bossHazards.addShockwave then
                      e.deathImpactShockwaveDone = true
                      bossHazards.addShockwave(world, {
                        x = s.x, y = s.y, radius = 20, maxRadius = 280, speed = 7.5,
                        damage = 0, knockback = 0, color = isP2 and "#44f05c" or "#e8c588", aspectY = 0.56,
                      })
                    end
                    if cam and cam.triggerShake then cam.triggerShake(16) end
                    emitLightFlash(s.x, s.y, 260, isP2 and 0.30 or 0.98, isP2 and 0.96 or 0.80, 0.38, 0.84, 18)
                    if groundCracks and groundCracks.addSandScar then
                      groundCracks.addSandScar(s.x, s.y + 6, 98, isP2, fc + 7)
                    end
                  else
                    if audioMod and audioMod.play then
                      audioMod.play("altar_stone_thud", 0.65, M.DEATH_AUDIO.thud[2])
                    end
                    if cam and cam.triggerShake then cam.triggerShake(6.5) end
                  end
                  if combat and combat.addHitParticles and (not world.particles or #world.particles < 180) then
                    combat.addHitParticles(world, s.x, s.y, "#e8c588", (i == 1) and 12 or 7)
                  end
                end
              end
              if velZ[i] < -2.4 then
                velZ[i] = -velZ[i] * 0.26
              else
                velZ[i] = 0
              end
            end
          end
          s.submerged = false
        end
      end
      if elapsed >= 104 then
        local cascadeP = clamp01((elapsed - 104) / 78)
        local targetSeg = min(SEG_COUNT, floor(cascadeP * (SEG_COUNT - 1)) + 1)
        local prevSeg = e.deathCascadeSeg or 0
        if targetSeg > prevSeg then
          for si = prevSeg + 1, targetSeg do
            local s = segs[si]
            if s then
              if combat and combat.addHitParticles and (not world.particles or #world.particles < 180) then
                combat.addHitParticles(world, s.x, s.y, "#efe2c4", 5)
                combat.addHitParticles(world, s.x, s.y, isP2 and "#3c2848" or "#b88746", 4)
                combat.addHitParticles(world, s.x, s.y, isP2 and "#44f05c" or "#ffcf66", 4)
              end
              if groundCracks and groundCracks.addSandScar then
                if si == 1 and (e.deathSlamCount or 0) == 0 then
                  groundCracks.addSandScar(s.x, s.y + 6, 96, isP2, fc + 7)
                elseif si == 7 then
                  groundCracks.addSandScar(s.x, s.y + 6, 78, isP2, fc + 49)
                elseif si == 13 then
                  groundCracks.addSandScar(s.x, s.y + 6, 64, isP2, fc + 91)
                end
              end
            end
            if si == 1 and audioMod and audioMod.play then
              audioMod.play("shatter", 0.86, M.DEATH_AUDIO.cascadeShatter)
            end
            if si % 4 == 1 then
              local tIdx = min(4, max(1, floor((si - 1) / 4) + 1))
              if audioMod and audioMod.play then
                audioMod.play("altar_stone_thud", 0.68, M.DEATH_AUDIO.thud[tIdx])
              end
              if cam and cam.triggerShake then cam.triggerShake(5.5) end
            end
          end
          e.deathCascadeSeg = targetSeg
        end
      end
      renderer.BODY_PARTS.recomputeProjectedChain(segs)
      for i = 1, SEG_COUNT do
        local s = segs[i]
        if s then s.angle = atan2(s.ty, s.tx) end
      end
    end
  elseif elapsed <= act3End then
    -- Act 3 (186..288f): Haboob sand wall, static lightning snaps, sand->ash chromatic turn & Monolith omen
    e.deathAct = 3
    local a3 = clamp01((elapsed - act2End) / (act3End - act2End))
    e.deathCascadeSeg = SEG_COUNT
    e.jawOpen = lerp(0.24, 0.14, a3)
    e.hoodFlare = lerp(0.90, 0.84, a3)
    e.sensoryPulse = 0
    ds.wallProgress = lerp(0.25, 0.88, smoothstep(a3))
    if a3 < 0.45 then
      ds.intensity = lerp(0.68, 1.0, smoothstep(a3 / 0.45))
    elseif a3 <= 0.68 then
      ds.intensity = 1.0
    else
      ds.intensity = lerp(1.0, 0.85, smoothstep((a3 - 0.68) / 0.32))
    end
    ds.ashBlend = smoothstep(clamp01((a3 - 0.36) / 0.59))

    local lCount = e.deathLightningCount or 0
    if (lCount < 1 and elapsed >= 214) or (lCount < 2 and elapsed >= 246) then
      e.deathLightningCount = lCount + 1
      ds.lightningFrac = 1.0
      if cam and cam.triggerShake then cam.triggerShake(4.0) end
    end
    if elapsed >= 232 and not e.deathAshOmenPlayed then
      e.deathAshOmenPlayed = true
      if audioMod and audioMod.play then
        audioMod.play("worm_death_ash_omen", 0.90, M.DEATH_AUDIO.ashOmen)
      end
      if cam and cam.triggerShake then cam.triggerShake(9.5) end
      emitLightFlash(e.deathAnchorX or e.x, e.deathAnchorY or e.y, 320, 1.0, 0.56, 0.24, 0.72, 24)
    end
    if elapsed >= M.DEATH_ARENA_SWAP_FRAME and not e.deathArenaSwapped then
      M.performDeathArenaSwap(world, player, e, cam, false)
    end

    local sinkZ = -18.0 * smoothstep(a3)
    if segs then
      for i = 1, SEG_COUNT do
        local s = segs[i]
        if s then s.z = sinkZ; s.submerged = false end
      end
      renderer.BODY_PARTS.recomputeProjectedChain(segs)
    end
    e.deathDustAcc = (e.deathDustAcc or 0) + dt60
    if e.deathDustAcc >= 3 then
      e.deathDustAcc = e.deathDustAcc - 3
      if segs and combat and combat.addHitParticles and (not world.particles or #world.particles < 160) then
        local dIdx = 1 + (floor(elapsed) % SEG_COUNT)
        local dsSeg = segs[dIdx]
        if dsSeg then
          combat.addHitParticles(world, dsSeg.x, dsSeg.y, (ds.ashBlend > 0.5) and "#786f6d" or "#e8c588", 2)
        end
      end
    end
  else
    -- Act 4 (288..390f): Calm ash settle & clean reveal
    e.deathAct = 4
    local a4 = clamp01((elapsed - act3End) / max(1, maxT - act3End))
    e.deathCascadeSeg = SEG_COUNT
    e.jawOpen = 0.12
    e.hoodFlare = 0.84
    e.sensoryPulse = 0
    ds.wallProgress = lerp(0.88, 1.0, a4)
    ds.ashBlend = 1.0
    ds.lightningFrac = 0
    ds.intensity = lerp(0.85, 0.0, smoothstep(a4))
    if segs then
      for i = 1, SEG_COUNT do
        local s = segs[i]
        if s then s.z = -18.0; s.submerged = false end
      end
      renderer.BODY_PARTS.recomputeProjectedChain(segs)
    end
  end

  if e.deathTimer <= 0 then
    if not e.deathArenaSwapped then
      M.performDeathArenaSwap(world, player, e, cam, true)
    end
    e.deathProgress = 1.0
    e.defeatProgress = 1.0
    ds.active = false
    ds.intensity = 0
    ds.wallProgress = 1.0
    ds.ashBlend = 1.0
    ds.lightningFrac = 0
    e.x = e.deathAnchorX or (segs and segs[1] and segs[1].x) or e.x
    e.y = e.deathAnchorY or (segs and segs[1] and segs[1].y) or e.y
    e.actionState = "DEAD"
    e.dead = true
    if world then
      local ps = world.boss5PostDeathStorm
      if ps then
        ps.timer = 36; ps.maxTimer = 36; ps.ashBlend = 1.0; ps.seed = e.deathSeed or 101; ps.isP2 = isP2; ps.x = e.x; ps.y = e.y
      else
        world.boss5PostDeathStorm = { timer = 36, maxTimer = 36, ashBlend = 1.0, seed = e.deathSeed or 101, isP2 = isP2, x = e.x, y = e.y }
      end
    end
    M.cleanupEntities(world, e, combat)
  end
  if segs and #segs >= SEG_COUNT then
    renderer.updateSegFlipFades(e, segs, (e.facing == -1) and -1 or 1, e.actionState, dt60, false)
    e._segFlipLastFc = fc
  end
end

function M.update(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if not e or e.dead then
    M.cleanupBodyHitNodes(e)
    return
  end

  local fc = (world and world.frameCount) or 0
  local baseDmg = e.dmg or M.CONFIG.damage
  local wasSubmerged = (e.isSubmerged == true)
  if (e.titleTimer or 0) > 0 then e.titleTimer = max(0, e.titleTimer - dt60) end
  if (e.hitFlash or 0) > 0 then e.hitFlash = max(0, e.hitFlash - dt60) end

  -- 0. DEATH_COLLAPSE (390f / 6.5s 4-act choreography: agony -> slam/cascade -> haboob/ash omen -> reveal)
  if (e.hp or 0) <= 0 and e.actionState ~= "DEATH_COLLAPSE" then
    local wasSub = (e.isSubmerged == true)
      or e.actionState == "BURROW_CHASE" or e.actionState == "BREACH_WINDUP"
      or e.actionState == "CATACLYSM_BREACH_WINDUP" or e.actionState == "CATACLYSM_BURROW_REPOSITION"
    local isP2 = (e.phase == 2 or (e.morphProgress or 0) >= 0.5)
    e.hp = 0
    e.actionState = "DEATH_COLLAPSE"
    e.deathMaxTimer = M.DEATH_DURATION
    e.deathTimer = M.DEATH_DURATION
    e.deathProgress = 0
    e.defeatProgress = 0
    e.deathAct = 1
    e.deathHitstop = 0
    e.deathSeed = floor(random() * 10000)
    e.deathArenaSwapped = false
    e.deathSkipping = false
    e.deathSkipFadeTimer = 0
    e.deathSkipStartProg = 0
    e.deathSkipStartStorm = 0
    e.deathStormSfxPlayed = false
    e.deathCollapseSfxPlayed = false
    e.deathAshOmenPlayed = false
    e.deathImpactHitstopDone = false
    e.deathImpactShockwaveDone = false
    e.deathLightningCount = 0
    e.deathCascadeSeg = 0
    e.deathBeat1Flashes = 0
    e.deathSlamCount = 0
    e._deathFallStarted = false
    e.deathDustAcc = 0
    e.hoodFlare = 1.28
    e.jawOpen = 0.85
    e.sensoryPulse = 0.5
    e.isTargetable = false
    e.isSubmerged = false
    e.isExposed = false
    e.damageMitigation = 0
    e.damageTakenMult = 1.0
    if player then
      player.iFrames = max(player.iFrames or 0, 90)
      player.bossIFrames = max(player.bossIFrames or 0, 90)
    end
    if not e._deathVelZ then e._deathVelZ = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 } end
    if not e._deathLanded then e._deathLanded = { false,false,false,false,false,false,false,false,false,false,false,false,false,false,false,false } end
    for i = 1, SEG_COUNT do
      e._deathVelZ[i] = 0
      e._deathLanded[i] = false
    end
    if e.craterA then e.craterA.targetOpen = 0 end
    if e.craterB then e.craterB.targetOpen = 0 end
    M.cleanupEntities(world, e, combat)
    if wasSub then M.seedBodyBehindHead(e, 46) end
    e.deathAnchorX = (e.segments and e.segments[1] and e.segments[1].x) or e.x
    e.deathAnchorY = (e.segments and e.segments[1] and e.segments[1].y) or e.y
    if e.deathStorm then
      e.deathStorm.active = true
      e.deathStorm.intensity = 0
      e.deathStorm.wallProgress = 0
      e.deathStorm.ashBlend = 0
      e.deathStorm.lightningFrac = 0
      e.deathStorm.windAngle = -0.24
      e.deathStorm.seed = e.deathSeed
    else
      e.deathStorm = {
        active = true, intensity = 0, wallProgress = 0, ashBlend = 0,
        lightningFrac = 0, windAngle = -0.24, seed = e.deathSeed,
      }
    end
    if audioMod and audioMod.play then
      audioMod.play("shatter", 0.94, M.DEATH_AUDIO.shatter)
      audioMod.play("worm_breach_roar", 0.90, M.DEATH_AUDIO.roar)
      audioMod.play("worm_burrow_rumble", 0.72, M.DEATH_AUDIO.rumble)
    end
    if cam and cam.triggerShake then cam.triggerShake(14) end
    if combat and combat.addHitParticles then
      combat.addHitParticles(world, e.x, e.y, "#efe2c4", 14)
      combat.addHitParticles(world, e.x, e.y, isP2 and "#44f05c" or "#ffcf66", 12)
    end
    emitLightFlash(e.x, e.y, 260, isP2 and 0.30 or 0.96, isP2 and 0.96 or 0.82, 0.42, 0.78, 22)
    return
  elseif e.actionState == "DEATH_COLLAPSE" then
    M.updateDeathCollapse(world, player, e, dt60, combat, bossHazards, audioMod, cam, fc)
    return
  end

  if (e.quicksandCooldown or 0) > 0 then e.quicksandCooldown = max(0, e.quicksandCooldown - dt60) end
  if (e.broodCooldown or 0) > 0 then e.broodCooldown = max(0, e.broodCooldown - dt60) end
  if (e.cataclysmCooldown or 0) > 0 then e.cataclysmCooldown = max(0, e.cataclysmCooldown - dt60) end
  if (e.tailWhipCooldown or 0) > 0 then e.tailWhipCooldown = max(0, e.tailWhipCooldown - dt60) end
  if (e.ringCooldown or 0) > 0 then e.ringCooldown = max(0, e.ringCooldown - dt60) end
  if (e.outcropCooldown or 0) > 0 then e.outcropCooldown = max(0, e.outcropCooldown - dt60) end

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

  -- Tick active brood eggs & arena sandstone outcrops
  updateBroodEggs(world, e, dt60, combat, audioMod)
  updateOutcrops(world, player, e, dt60, combat, bossHazards, audioMod, cam)

  -- 1. SPAWN_INTRO (540f = 180f Act 0 approach + 360f Acts 1..4 aligned with apophisIntro.lua)
  local st = e.actionState
  if st == "SPAWN_INTRO" then
    e.isTargetable = false
    e.introTimer = max(0, (e.introTimer or 0) - dt60)
    local act, classicP, approachP = intro.getBossActInfo(e)
    e.isSubmerged = (act <= 1)
    if act == 0 then
      local hasAudio = (audioMod ~= nil and audioMod.play ~= nil)
      local ax, ay, aAng = intro.getApproachPos(e, approachP)
      e.x, e.y, e.angle = ax, ay, aAng
      if approachP >= intro.PAN_OUT_END and not e.introBeat0a then
        e.introBeat0a = true
        if hasAudio then audioMod.play("worm_burrow_rumble", 0.30, M.INTRO_AUDIO.a) end
        if cam and cam.triggerShake then cam.triggerShake(1.2) end
      end
      if approachP >= 0.58 and not e.introBeat0b then
        e.introBeat0b = true
        if hasAudio then audioMod.play("worm_burrow_rumble", 0.50, M.INTRO_AUDIO.b) end
        if cam and cam.triggerShake then cam.triggerShake(2.2) end
      end
      if approachP >= 0.82 and not e.introBeat0c then
        e.introBeat0c = true
        if hasAudio then audioMod.play("worm_burrow_rumble", 0.70, M.INTRO_AUDIO.c) end
        if cam and cam.triggerShake then cam.triggerShake(3.2) end
      end
      syncBodyHitNodes(e)
      return
    end
    if e.introBreachX ~= nil then
      e.x, e.y = e.introBreachX, e.introBreachY
    end
    local ex, ey = e.x or 0, e.y or 0
    local crY = ey + intro.CRATER_Y
    local hasAudio = (audioMod ~= nil and audioMod.play ~= nil)
    local hasParticles = (combat ~= nil and combat.addHitParticles ~= nil)

    if act == 1 and not e.introBeat1 then
      e.introBeat1 = true
      if hasAudio then audioMod.play("worm_burrow_rumble", 0.88, { pitch = 0.85 }) end
      if cam and cam.triggerShake then cam.triggerShake(4.5) end
    end
    if act == 2 and not e.introBeat2 then
      e.introBeat2 = true
      if hasAudio then
        audioMod.play("shatter", 0.86, { pitch = 0.80 })
        audioMod.play("worm_breach_roar", 0.86, { pitch = 0.94 })
      end
      if cam and cam.triggerShake then cam.triggerShake(13) end
      if hasParticles then
        combat.addHitParticles(world, ex, crY, "#e8c588", 16)
        combat.addHitParticles(world, ex, crY, "#82643d", 12)
      end
      emitLightFlash(ex, crY, 210, 0.96, 0.74, 0.36, 0.62, 18)
    end
    if classicP >= 0.54 and not e.introBeatTitle then
      e.introBeatTitle = true
      e.hasTriggeredTitle = true
      e.titleTimer = e.titleMaxTimer or 180
    end
    if classicP >= 0.64 and not e.introBeat3 then
      e.introBeat3 = true
      if hasAudio then
        audioMod.play("worm_breach_roar", 0.96, { pitch = 0.82 })
      end
      if cam and cam.triggerShake then cam.triggerShake(17) end
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = ex, y = crY, radius = 74, maxRadius = 290, speed = 8.4,
          damage = 0, knockback = 24, color = "#e8c588", aspectY = 0.42, thickness = 3.0,
        })
      end
      emitLightFlash(ex + (e.facing or 1) * 32, ey - 24, 260, 1.0, 0.82, 0.46, 0.76, 22)
    end
    if act == 4 and not e.introBeat4 then
      e.introBeat4 = true
      if hasAudio then audioMod.play("worm_burrow_rumble", 0.68, { pitch = 1.05 }) end
    end

    if e.introTimer <= 0 then
      local introFc = e.introAnimFrame or fc
      intro.copyFinalPose(e.segments, e, introFc)
      local s1 = e.segments and e.segments[1]
      if s1 then
        e.x = s1.x
        e.y = s1.y
        e.prevHeadX = s1.x
        e.prevHeadY = s1.y
        e.angle = s1.angle or ((e.facing == -1) and PI or 0)
      else
        e.prevHeadX = e.x
        e.prevHeadY = e.y
      end
      e.craterA.open, e.craterA.targetOpen = 0, 0
      e.craterB.open, e.craterB.targetOpen = 0, 0
      M.clearCraterDynamic(e.craterA)
      M.clearCraterDynamic(e.craterB)
      e.actionState = "CHASE"
      e.isSubmerged = false
      e.isTargetable = true
      e.isExposed = false
      e.jawOpen = 0.56
      e.skillCooldown = 38
      if hasAudio then audioMod.play("worm_bite_snap", 0.86, { pitch = 0.90 }) end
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
    and st ~= "LEAP_EXIT"
    and st ~= "BURROW_DIVE"
    and st ~= "BURROW_CHASE"
    and st ~= "BREACH_WINDUP"
    and st ~= "CATACLYSM_WINDUP"
    and st ~= "CATACLYSM_BREACH_WINDUP"
    and st ~= "CATACLYSM_DIVE"
    and st ~= "CATACLYSM_BURROW_REPOSITION"
    and st ~= "CATACLYSM_LEAP"
    and st ~= "PHASE_TRANSITION"
    and st ~= "DEATH_COLLAPSE"

  if hpRatio < 0.50 and not e.hasTransitionedP2 and surfaced and readyForP2 then
    local cineDone = ((e.cinematicCompletedPhase or 1) >= 2)
    e.hasTransitionedP2 = true
    e.isEnraged = true
    e.phase = 2
    e.speed = M.CONFIG.speed * 1.24
    e.actionState = "PHASE_TRANSITION"
    local dur = cineDone and 18 or 72
    e.actionTimer = dur
    e.maxActionTimer = dur
    e.skipMorphAnim = cineDone
    e.isTargetable = true
    e.isSubmerged = false
    e.isExposed = false
    e.damageMitigation = 0
    e.damageTakenMult = 1.0
    e.quicksandMaw = nil
    e.desertCataclysm = nil
    e.isCataclysmActive = false
    e.cataclysmCooldown = 180
    e.tailWhipTension = 0
    e.activeTailTel = nil
    e.activeRingTel = nil
    e.coilTension = 0
    e.coilLockNotified = false
    e._coilSnapCaptured = false
    e.activeCoilTel = nil
    e.burrowExtended = false
    e.reproMode = nil
    e.comboNext = nil
    e.comboMode = nil
    e.comboChainCount = 0
    e.comboBileFan = false
    e.quicksandShort = false
    clearActiveEggs(world, e, combat)
    clearOutcrops(world, e, combat)
    e.craterA.targetOpen = 0
    e.craterB.targetOpen = 0
    removeSandTelegraphs(world, e)
    clearDelayedActions(e)
    if cineDone then
      e.morphProgress = 1.0
      e.transformationProgress = 1.0
      e.jawOpen = 0.90
      e.hoodFlare = 1.22
    else
      e.morphProgress = 0.0
      e.transformationProgress = 0.0
      if audioMod and audioMod.play then
        audioMod.play("shatter", 0.96, { pitch = 0.78 })
        audioMod.play("worm_breach_roar", 0.95, { pitch = 0.92 })
      end
      if cam and cam.triggerShake then cam.triggerShake(18) end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, e.x, e.y, "#ddb474", 18)
        combat.addHitParticles(world, e.x, e.y, "#44f05c", 14)
      end
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = e.x, y = e.y, radius = 20, maxRadius = 260, speed = 6.2,
          damage = floor(baseDmg * 0.35 + 0.5), knockback = 36, color = "#44f05c", colorRgb = "68, 240, 92",
        })
      end
      emitLightFlash(e.x, e.y, 280, 0.26, 0.96, 0.42, 0.82, 24)
    end
    syncBodyHitNodes(e)
    return
  end

  local tgtX, tgtY, stealthed = getEffectiveTarget(e, player, fc)
  local dx = tgtX - e.x
  local dy = tgtY - e.y
  local dist = max(1, sqrt(dx * dx + dy * dy))
  local isP2 = (e.phase == 2)
  local slowMult = ((e.slowTimer or 0) > 0) and 0.65 or 1.0

  -- Reactive anatomy signals: P1 seismic pores & P2 inflatable collar/hood
  local spTgt = 0.12
  if st == "LEAP_WINDUP" or st == "COIL_DASH_WINDUP" or st == "COIL_DASH_PIVOT"
    or st == "BILE_WINDUP" or st == "QUICKSAND_WINDUP" or st == "BREACH_WINDUP"
    or st == "TAIL_WHIP_WINDUP" or st == "RING_WINDUP"
    or st == "CATACLYSM_WINDUP" or st == "CATACLYSM_BREACH_WINDUP" then
    spTgt = 1.0
  elseif st == "ACID_BILE_BARRAGE" or st == "QUICKSAND_MAW" or st == "BROOD_SPAWN" or st == "TAIL_WHIP"
    or st == "SERPENT_RING" or st == "RING_LUNGE" then
    spTgt = 0.75
  elseif st == "CHASE" and (e.skillCooldown or 40) < 12 then
    spTgt = 0.55
  end
  e.sensoryPulse = lerp(e.sensoryPulse or 0, spTgt, min(1.0, 0.22 * dt60))

  local hfTgt = 1.0
  if (st == "PHASE_TRANSITION" and not e.skipMorphAnim) or st == "BILE_WINDUP" or st == "QUICKSAND_WINDUP"
    or st == "CATACLYSM_WINDUP" or st == "CATACLYSM_BREACH_STRIKE"
    or st == "AMBUSH_BREACH" or st == "BROOD_SPAWN" or st == "RING_WINDUP" or st == "RING_LUNGE" then
    hfTgt = 1.22
  elseif st == "ACID_BILE_BARRAGE" or st == "LEAP_WINDUP" or st == "COIL_DASH_WINDUP" or st == "SERPENT_RING" then
    hfTgt = 1.16
  elseif st == "QUICKSAND_MAW" then
    hfTgt = 1.18 + 0.10 * sin(fc * 0.26)
  elseif st == "TAIL_WHIP_WINDUP" then
    hfTgt = 1.12
  elseif st == "STAGGERED_EXPOSED" then
    hfTgt = 0.88
  end
  e.hoodFlare = lerp(e.hoodFlare or 1.0, hfTgt, min(1.0, 0.18 * dt60))
  if st ~= "COIL_DASH_WINDUP" and st ~= "COIL_DASH_PIVOT" and st ~= "SERPENT_COIL_DASH" then
    e.coilTension = max(0, (e.coilTension or 0) - 0.14 * dt60)
  end

  -- Tick peripheral sandstorm ring whenever Desert Cataclysm is active
  if e.desertCataclysm and e.desertCataclysm.active then
    tickDesertCataclysm(world, player, e, dt60, baseDmg, stealthed, combat, bossHazards, audioMod, cam)
  end
  if (e.cataclysmBoltTimer or 0) > 0 then
    e.cataclysmBoltTimer = max(0, e.cataclysmBoltTimer - dt60)
  end
  if (e.outcropBurstTimer or 0) > 0 then
    e.outcropBurstTimer = max(0, e.outcropBurstTimer - dt60)
  end

  -- 3. Active FSM States
  if st == "PHASE_TRANSITION" then
    e.actionTimer = e.actionTimer - dt60
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or (e.skipMorphAnim and 18 or 72))))
    if e.skipMorphAnim then
      local sp = smoothstep(p)
      e.morphProgress = 1.0
      e.transformationProgress = 1.0
      e.jawOpen = lerp(0.90, 0.62, sp)
      e.hoodFlare = lerp(1.22, 1.0, sp)
      solveCrawlChain(e, dt60, lerp(44, 20, sp), 0.28, 0.20, fc)
    else
      e.morphProgress = smoothstep(p)
      e.transformationProgress = e.morphProgress
      e.jawOpen = lerp(0.55, 0.92, sin(p * PI))
      solveCrawlChain(e, dt60, 28 + sin(p * PI) * 26, 0.35, 0.25, fc)
      if cam and cam.triggerShake then cam.triggerShake(2.4) end
    end
    if e.actionTimer <= 0 then
      e.morphProgress = 1.0
      e.transformationProgress = 1.0
      e.skipMorphAnim = false
      e.jawOpen = 0.62
      e.hoodFlare = 1.0
      e.cinematicCompletedPhase = max(e.cinematicCompletedPhase or 1, 2)
      e.actionState = "CHASE"
      e.skillCooldown = 28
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
      e.burrowExtended = false
      e.isSubmerged = true
      e.burrowFxAcc = 0
      e.craterA.targetOpen = 0
      clearCrestTrail(e)
      pushCrestTrail(e, dt60)
      if audioMod and audioMod.play then audioMod.play("worm_burrow_rumble", 0.72, { pitch = 0.78 }) end
    end

  elseif st == "BURROW_CHASE" then
    e.actionTimer = e.actionTimer - dt60
    e.isSubmerged = true
    e.isTargetable = false
    local chaseSpd = (e.speed or M.CONFIG.speed) * (isP2 and 3.0 or 2.55) * slowMult
    local ang = atan2(dy, dx)
    e.angle = ang
    updateFacingHysteresis(e, ang, 0.26)
    e.x = e.x + cos(ang) * chaseSpd * dt60
    e.y = e.y + sin(ang) * chaseSpd * dt60
    pushCrestTrail(e, dt60)
    e.burrowFxAcc = (e.burrowFxAcc or 0) + dt60
    if e.burrowFxAcc >= 4 then
      e.burrowFxAcc = e.burrowFxAcc - 4
      local prox = clamp01(1 - dist / 420)
      if prox > 0.2 and cam and cam.triggerShake then
        cam.triggerShake(prox * (isP2 and 2.8 or 2.0))
      end
      if world and world.particles and #world.particles < 160 and combat and combat.addHitParticles then
        local bCa, bSa = cos(ang), sin(ang)
        local bNx, bNy = -bSa, bCa
        local spray = 18 + min(18, chaseSpd * 2.5)
        local sideFlip = (random() < 0.5) and 1 or -1
        combat.addHitParticles(world, e.x + bCa * 14 + bNx * (spray * sideFlip), e.y + bSa * 10 + bNy * (spray * sideFlip) * 0.74, isP2 and "#8d7964" or "#e8c588", 1)
        if #world.particles < 160 then
          local col2 = (isP2 and random() < 0.45) and "#44f05c" or (isP2 and "#5b483d" or "#bd8d4f")
          combat.addHitParticles(world, e.x + bCa * 10 - bNx * (spray * sideFlip), e.y + bSa * 8 - bNy * (spray * sideFlip) * 0.74, col2, 1)
        end
      end
    end
    local chasedFor = (e.maxActionTimer or 48) - e.actionTimer
    if e.actionTimer <= 0 and dist > 140 and not e.burrowExtended and not stealthed then
      -- Allow 1 short physical burrow extension instead of snapping onto a dashing hero
      local ext = isP2 and 14 or 18
      e.burrowExtended = true
      e.actionTimer = ext
      e.maxActionTimer = (e.maxActionTimer or (isP2 and 38 or 48)) + ext
    elseif (chasedFor >= 22 and dist < 90) or e.actionTimer <= 0 then
      local breachR = isP2 and 94 or 86
      local windupDur = isP2 and M.CONFIG.breachWindupF2 or M.CONFIG.breachWindupF1
      local lockFrac = isP2 and M.CONFIG.breachLockFracF2 or M.CONFIG.breachLockFracF1
      e.breachRadius = breachR
      e.breachLockFraction = lockFrac
      e.actionState = "BREACH_WINDUP"
      e.actionTimer = windupDur
      e.maxActionTimer = windupDur
      e.breachX, e.breachY = e.x, e.y
      e.breachLocked = stealthed
      e.activeBreachTel = bossHazards.addTelegraph(world, {
        type = "SAND_BOIL_BREACH",
        x = e.breachX, y = e.breachY,
        radius = breachR,
        timer = windupDur, maxTimer = windupDur,
        lockFraction = lockFrac,
        locked = stealthed,
        damage = 0,
        boss = e,
        followBoss = false,
        isPhase2 = isP2,
        morph = e.morphProgress or 0,
      })
      if audioMod and audioMod.play then audioMod.play("worm_burrow_rumble", 0.78, { pitch = 1.02 }) end
    end

  elseif st == "BREACH_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    local defWindup = isP2 and M.CONFIG.breachWindupF2 or M.CONFIG.breachWindupF1
    local lockFrac = e.breachLockFraction or (isP2 and M.CONFIG.breachLockFracF2 or M.CONFIG.breachLockFracF1)
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or defWindup)))
    e.isSubmerged = true
    e.isTargetable = false
    if p < lockFrac and not stealthed then
      -- Bounded physical sand-tracking before lock (~23f; post-lock dodge window increased in F1/F2)
      local maxStep = (isP2 and 4.5 or 4.0) * slowMult * dt60
      local prevBx, prevBy = e.breachX or e.x, e.breachY or e.y
      local nx, ny, moved = M.moveTowardBounded(prevBx, prevBy, player.x, player.y, maxStep)
      e.breachX, e.breachY = nx, ny
      e.x, e.y = nx, ny
      if moved > 0.05 then
        e.angle = atan2(ny - prevBy, nx - prevBx)
        updateFacingHysteresis(e, e.angle, 0.26)
        pushCrestTrail(e, dt60)
      end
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
      e._breachSnapCaptured = false
      e.x = e.breachX
      e.y = e.breachY
      e.facing = (tgtX >= e.x) and 1 or -1
      e.isSubmerged = false
      e.isTargetable = true
      e.jawOpen = 0.0
      M.resetCraterState(e.craterA, e.x, e.y + 28, 76, 30, 0.35, 1.0, 1.0, 26, 46)
      clearCrestTrail(e)
      applyTowerPose(e, e.x, e.y, e.facing, 0.15, 0, fc)
      if audioMod and audioMod.play then
        audioMod.play("worm_breach_roar", 0.92, { pitch = 0.94 })
        audioMod.play("shatter", 0.72, { pitch = 0.82 })
      end
      if cam and cam.triggerShake then cam.triggerShake(13) end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, e.x, e.y + 18, "#e8c588", 16)
        if isP2 then combat.addHitParticles(world, e.x, e.y + 18, "#44f05c", 10) end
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
      e._scarSeed = (e._scarSeed or 0) + 1
      groundCracks.addSandScar(e.x, e.y + 24, isP2 and 76 or 70, isP2, e._scarSeed)
      spawnOutcrop(world, player, e, e.x, e.y + 18, combat, audioMod)
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = e.x, y = e.y + 10, radius = 18, maxRadius = 155, speed = 6.5,
          damage = floor(baseDmg * 0.25 + 0.5), knockback = 24,
          color = isP2 and "#44f05c" or "#e8c588", aspectY = 0.65,
        })
      end
      local bdx = player.x - e.x
      local bdy = player.y - e.y
      local breachR = e.breachRadius or (isP2 and 94 or 86)
      if bdx * bdx + bdy * bdy <= (breachR + (player.radius or 14))^2 then
        local dealt = bossHazards.applyBossPatternDamage(world, player, floor(baseDmg * 0.72 + 0.5), e, {
          source = "AMBUSH_BREACH", bossIFrames = 26, knockback = 28, audioMod = audioMod, cam = cam, shake = 12
        }, combat)
        if dealt > 0 then e.breachHitPlayer = true end
      end
    end

    if elapsed >= 30 then
      e.craterA.targetOpen = 0.0
    end

    if elapsed <= 14 then
      local rise = elapsed / 14
      e.jawOpen = smoothstep(rise)
      applyTowerPose(e, e.x, e.y, e.facing or 1, rise, rise * 14, fc)
    elseif elapsed <= 32 then
      e.jawOpen = 0.92
      applyTowerPose(e, e.x, e.y, e.facing or 1, 1.0, 12, fc)
    else
      if not e._breachSnapCaptured then
        captureBreachDescentBuffers(e, 20)
      end
      local blend = smoothstep(clamp01((elapsed - 32) / 18))
      e.jawOpen = lerp(0.92, isP2 and 0.62 or 0.45, blend)
      local snapX, snapY, snapZ = e._poseSnapX, e._poseSnapY, e._poseSnapZ
      local tgtX, tgtY, tgtZ = e._poseTgtX, e._poseTgtY, e._poseTgtZ
      for i = 1, SEG_COUNT do
        local s = e.segments[i]
        s.x = lerp(snapX[i], tgtX[i], blend)
        s.y = lerp(snapY[i], tgtY[i], blend)
        s.z = lerp(snapZ[i], tgtZ[i], blend)
        s.submerged = (blend < 0.99) and (s.z < -12) or false
      end
      renderer.BODY_PARTS.recomputeProjectedChain(e.segments)
      for i = 1, SEG_COUNT do
        e.segments[i].angle = atan2(e.segments[i].ty, e.segments[i].tx)
      end
    end

    if e.actionTimer <= 0 then
      e._breachSnapCaptured = false
      e.prevHeadX = e.x
      e.prevHeadY = e.y
      if e.segments and e.segments[1] then e.angle = e.segments[1].angle end
      e.breachChainsLeft = (e.breachChainsLeft or 1) - 1
      if e.breachChainsLeft > 0 then
        -- Phase 2 chain directly into another dive & breach!
        e.actionState = "BURROW_DIVE"
        e.actionTimer = 18
        e.maxActionTimer = 18
        e.diveX, e.diveY = e.x, e.y
        e.craterA.x, e.craterA.y = e.x, e.y + 18
        e.craterA.targetOpen = 1.0
        e.craterA.burstEnergy = max(e.craterA.burstEnergy or 0, 0.65)
        e.isTargetable = false
        e.jawOpen = 0.0
      elseif isP2 and not e.breachHitPlayer then
        e.craterA.targetOpen = 0.0
        enterStateStaggered(e, 150)
      else
        e.craterA.targetOpen = 0.0
        enterStateRecovery(e, 52, 38)
      end
    end

  elseif st == "LEAP_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    e.jawOpen = 0.0
    local wp = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 28)))
    M.applyLeapWindupPose(e, wp, fc)
    if e.actionTimer > 0 and e.actionTimer <= 10 then
      local tremorT = clamp01((10 - e.actionTimer) / 10)
      if e.craterA then
        e.craterA.open = 0.0
        e.craterA.targetOpen = 0.0
        e.craterA.pitRx = 0.0
        e.craterA.pitRy = 0.0
        local tSlump = lerp(14, 38, tremorT) + sin(fc * 1.15) * 2.5 * tremorT
        e.craterA.slumpRx = max(e.craterA.slumpRx or 0, tSlump)
        e.craterA.slumpRy = e.craterA.slumpRx * 0.44
        e.craterA.collapseVel = max(e.craterA.collapseVel or 0, 0.30 + 0.55 * tremorT)
      end
      if combat and combat.addHitParticles then
        local beat = (e.actionTimer <= 4) and 2 or 1
        if (e._leapWindupTremorBeat or 0) < beat then
          e._leapWindupTremorBeat = beat
          combat.addHitParticles(world, e.leapStartX or e.x, (e.leapStartY or e.y) + 14, "#e8c588", 6)
        end
      end
    end
    if e.actionTimer <= 0 then
      e._leapWindupSnapCaptured = false
      M.resetCraterState(
        e.craterA, e.leapStartX, e.leapStartY + 18, 68, 28,
        max(e.craterA.open or 0, 0.50), 1.0, 1.0,
        max(e.craterA.pitRx or 0, 34), max(e.craterA.slumpRx or 0, 52)
      )
      M.resetCraterState(e.craterB, e.leapLandX, e.leapLandY + 18, 70, 29, 0.0, 0.0, 0.0, 0, 0)
      e.actionState = "DUNE_LEAP"
      e.actionTimer = isP2 and 46 or 52
      e.maxActionTimer = e.actionTimer
      e.isTargetable = true
      e.isSubmerged = false
      e.jawOpen = 0.0
      if audioMod and audioMod.play then audioMod.play("worm_breach_roar", 0.72, { pitch = 1.15 }) end
    end

  elseif st == "DUNE_LEAP" then
    e.actionTimer = e.actionTimer - dt60
    local maxT = max(1, e.maxActionTimer or 52)
    local p = clamp01(1 - (e.actionTimer / maxT))
    e.isTargetable = true
    e.isSubmerged = false
    e.jawOpen = 0.0
    local leapProg = M.evalLeapProg(p)
    M.applyLeapArcPose(e, e.leapStartX, e.leapStartY, e.leapLandX, e.leapLandY, leapProg, 140)

    local headZ = (e.segments and e.segments[1] and e.segments[1].z) or 999
    if p >= 0.80 and headZ <= 12 and e.craterB and (e.craterB.targetOpen or 0) < 0.5 then
      e.craterB.targetOpen = 1.0
      e.craterB.open = max(e.craterB.open or 0, 0.55)
      e.craterB.burstEnergy = 1.0
      e.craterB.pitRx = max(e.craterB.pitRx or 0, 28)
      e.craterB.pitRy = e.craterB.pitRx * 0.42
      e.craterB.slumpRx = max(e.craterB.slumpRx or 0, 46)
      e.craterB.slumpRy = e.craterB.slumpRx * 0.44
      if cam and cam.triggerShake then cam.triggerShake(8) end
      if combat and combat.addHitParticles then
        local bx, by = e.leapLandX or e.x, (e.leapLandY or e.y) + 12
        combat.addHitParticles(world, bx, by, "#e8c588", 12)
        combat.addHitParticles(world, bx, by, "#6e4724", 6)
        if isP2 then combat.addHitParticles(world, bx, by, "#44f05c", 6) end
      end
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
        M.spillLeapBilePuddle(world, e, nxtIdx, thresholds[nxtIdx], false, combat)
      end
    end

    -- Single impact trigger at p >= 0.88
    if p >= 0.88 and not e.leapLanded then
      e.leapLanded = true
      if e.craterB then
        e.craterB.targetOpen = 1.0
        e.craterB.open = max(e.craterB.open or 0, 0.75)
        e.craterB.burstEnergy = 1.0
      end
      e.activeLeapTel = nil
      removeSandTelegraphs(world, e, "SAND_LEAP_LAND")
      local lx, ly = e.leapLandX, e.leapLandY
      e._scarSeed = (e._scarSeed or 0) + 1
      groundCracks.addSandScar(lx, ly + 16, isP2 and 80 or 74, isP2, e._scarSeed)
      if audioMod and audioMod.play then
        audioMod.play("altar_stone_thud", 0.94, { pitch = 0.74 })
        audioMod.play("worm_bite_snap", 0.86, { pitch = 0.86 })
      end
      if cam and cam.triggerShake then cam.triggerShake(16) end
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = lx, y = ly, radius = 22, maxRadius = 270, speed = 7.4,
          damage = 0, knockback = 64, color = "#e8c588", aspectY = 0.58,
        })
        if isP2 then
          e.delayedActions[#e.delayedActions + 1] = {
            timer = 14,
            fn = function()
              if (e.hp or 0) <= 0 or e.dead then return end
              bossHazards.addShockwave(world, {
                x = lx, y = ly, radius = 20, maxRadius = 310, speed = 8.2,
                damage = 0, knockback = 56, color = "#44f05c", colorRgb = "68, 240, 92", aspectY = 0.58,
              })
              if audioMod and audioMod.play then audioMod.play("acid", 0.78, { pitch = 0.88 }) end
            end
          }
        end
      end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, lx, ly, "#e8c588", 18)
        if isP2 then combat.addHitParticles(world, lx, ly, "#44f05c", 12) end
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
      enterStateLeapExit(e, "RECOVERY", isP2 and 34 or 48)
    end

  elseif st == "LEAP_EXIT" then
    e.actionTimer = e.actionTimer - dt60
    local maxT = max(1, e.maxActionTimer or 18)
    local p = clamp01(1 - (e.actionTimer / maxT))
    local ease = 1 - (1 - p) * (1 - p) * (1 - p)
    local toStagger = (e.leapExitTargetState == "STAGGERED_EXPOSED")
    e.isSubmerged = false
    e.isTargetable = true
    e.isExposed = false
    e.damageMitigation = 0
    e.damageTakenMult = 1.0
    if e.craterA then e.craterA.targetOpen = 0.0 end
    if p >= 0.60 and e.craterB then e.craterB.targetOpen = 0.0 end
    e.x = (e.leapExitStartX or e.x) + (e.leapExitDirX or 1) * (54 * ease)
    e.y = (e.leapExitStartY or e.y) + (e.leapExitDirY or 0) * (54 * ease)
    local targetJaw = toStagger and 0.24 or 0.45
    e.jawOpen = lerp(0.0, targetJaw, smoothstep(p))
    local headZ = lerp(0, toStagger and 10 or 22, p)
    solveCrawlChain(e, dt60, headZ, 0.14, 0.16, fc)
    if e.actionTimer <= 0 then
      if e.craterB then e.craterB.targetOpen = 0.0 end
      if toStagger then
        enterStateStaggered(e, e.leapExitNextTimer or 210)
      elseif not (isP2 and tryTriggerCombo(world, player, e, "DUNE_LEAP", bossHazards, audioMod)) then
        enterStateRecovery(e, e.leapExitNextTimer or ((e.phase == 2) and 34 or 48))
      end
    end

  elseif st == "COIL_DASH_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.45
    local maxT = max(1, e.maxActionTimer or (isP2 and 22 or 28))
    local p = clamp01(1 - (e.actionTimer / maxT))
    local aimAng = e.coilDashAngle or e.angle or 0
    -- Fair tracking before lock (p < 0.55), honoring Kael invisibility
    if p < 0.55 then
      if not stealthed then
        local ax = e.coilAnchorX or e.x
        local ay = e.coilAnchorY or e.y
        local desiredAng = atan2(tgtY - ay, tgtX - ax)
        local diff = wrapAngleDiff(desiredAng - aimAng)
        local maxTurn = 0.065 * dt60
        if diff > maxTurn then diff = maxTurn elseif diff < -maxTurn then diff = -maxTurn end
        aimAng = wrapAngleDiff(aimAng + diff)
        e.coilDashAngle = aimAng
      end
    elseif not e.coilLockNotified then
      e.coilLockNotified = true
      e.sensoryPulse = 1.0
      if audioMod and audioMod.play then
        audioMod.play("charge", 0.52, { pitch = isP2 and 1.24 or 1.12 })
      end
    end
    local cTel = e.activeCoilTel
    if cTel then
      cTel.angle = aimAng
      cTel.locked = (p >= 0.55)
      cTel.morph = e.morphProgress or 0
    end
    M.applyCoilSpringWindupPose(e, p, aimAng, fc)
    if (e.coilTension or 0) > 0.25 and (fc % 3 == 0) and combat and combat.addHitParticles then
      local tailSeg = (e.segments and e.segments[15]) or e
      combat.addHitParticles(world, tailSeg.x or e.x, tailSeg.y or e.y, isP2 and "#7b6c5e" or "#d9b578", 2)
    end
    if e.actionTimer <= 0 then
      removeSandTelegraphs(world, e, "SAND_COIL_LANE")
      e.activeCoilTel = nil
      e.actionState = "SERPENT_COIL_DASH"
      e.actionTimer = isP2 and 35 or 38
      e.maxActionTimer = e.actionTimer
      e.coilDashHit = false
      e.coilShardStage = 0
      e.coilTension = 1.0
      e.coilLockNotified = false
      e._coilSnapCaptured = false
      e.jawOpen = 0.88
      if combat and combat.addHitParticles then
        local burstSeg = (e.segments and e.segments[14]) or e
        combat.addHitParticles(world, burstSeg.x or e.x, burstSeg.y or e.y, isP2 and "#7b6c5e" or "#e8c588", 12)
        combat.addHitParticles(world, burstSeg.x or e.x, burstSeg.y or e.y, isP2 and "#44f05c" or "#c5914b", 5)
      end
      if cam and cam.triggerShake then cam.triggerShake(6) end
      if audioMod and audioMod.play then audioMod.play("worm_bite_snap", 0.82, { pitch = isP2 and 1.14 or 1.06 }) end
    end

  elseif st == "SERPENT_COIL_DASH" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.45
    local maxT = max(1, e.maxActionTimer or (isP2 and 35 or 38))
    local p = clamp01(1 - (e.actionTimer / maxT))
    -- Elastic spring release profile: explosive launch (1.32x) -> steady (1.0x) -> smooth brake (0.55x)
    local burstMult
    if p <= 0.30 then
      burstMult = lerp(1.32, 1.0, smoothstep(p / 0.30))
    elseif p < 0.80 then
      burstMult = 1.0
    else
      burstMult = lerp(1.0, 0.55, smoothstep((p - 0.80) / 0.20))
    end
    local spd = min(12.4 * slowMult, (e.speed or M.CONFIG.speed) * (isP2 and 5.45 or 5.65) * burstMult * slowMult)
    local baseAng = e.coilDashAngle or 0
    local weave = sin(p * TAU) * (0.48 + 0.14 * smoothstep(clamp01(p / 0.30)))
    local moveAng = baseAng + weave
    e.angle = moveAng
    e.coilTension = clamp01(1.0 - p / 0.45)
    e.jawOpen = (p < 0.78) and 0.84 or lerp(0.84, 0.58, (p - 0.78) / 0.22)
    updateFacingHysteresis(e, baseAng, 0.26)
    e.x = e.x + cos(moveAng) * spd * dt60
    e.y = e.y + sin(moveAng) * spd * dt60
    solveCrawlChain(e, dt60, 14, 0.42, 0.38, fc)

    -- Emit 4 slow sandstone shards perpendicularly from the flanks per pass (2 left, 2 right)
    local shardStage = e.coilShardStage or 0
    local emitStage = (p >= 0.68 and shardStage < 2) and 2 or ((p >= 0.30 and shardStage < 1) and 1 or 0)
    if emitStage > 0 then
      e.coilShardStage = emitStage
      local perpX, perpY = -sin(baseAng), cos(baseAng)
      local flankSrc = (e.segments and e.segments[3]) or e
      local fx, fy = flankSrc.x or e.x, flankSrc.y or e.y
      local shardSpd = isP2 and 2.65 or 2.35
      local shardDmg = floor(baseDmg * 0.32 + 0.5)
      spawnSandstoneShard(world, bossHazards, e, fx - perpX * 22, fy - perpY * 22, baseAng - PI * 0.5, shardSpd, shardDmg, 150)
      spawnSandstoneShard(world, bossHazards, e, fx + perpX * 22, fy + perpY * 22, baseAng + PI * 0.5, shardSpd, shardDmg, 150)
    end

    -- Proactive arena stagger: crashing head-first into a SANDSTONE_OUTCROP shatters it & staggers Apophis (135f +35%!)
    if e.outcrops and #e.outcrops > 0 then
      local s1 = e.segments and e.segments[1]
      local hx = (s1 and s1.x) or e.x
      local hy = (s1 and s1.y) or e.y
      for oi = #e.outcrops, 1, -1 do
        local oc = e.outcrops[oi]
        if oc and not oc.dead then
          local odx, ody = hx - oc.x, hy - oc.y
          local rSum = 44 + (oc.radius or 28)
          if odx * odx + ody * ody <= rSum * rSum then
            table.remove(e.outcrops, oi)
            shatterOutcrop(world, e, oc, combat, bossHazards, audioMod, cam, true)
            removeSandTelegraphs(world, e, "SAND_COIL_LANE")
            e.coilPassesLeft = 0
            e.damageMitigation = 0
            local dOut = sqrt(max(0.0001, odx * odx + ody * ody))
            e.x = e.x + (odx / dOut) * 14
            e.y = e.y + (ody / dOut) * 14
            solveCrawlChain(e, dt60, 12, 0.06, 0.12, fc)
            enterStateStaggered(e, 135)
            updateCraters(e, dt60)
            syncBodyHitNodes(e)
            return
          end
        end
      end
    end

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
        e.coilPassIdx = (e.coilPassIdx or 0) + 1
        local pivotSide = (e.coilPassIdx % 2 == 0) and 1 or -1
        local startAng = e.angle or e.coilDashAngle or 0
        local newAng = atan2(tgtY - e.y, tgtX - e.x)
        local rawDiff = wrapAngleDiff(newAng - startAng)
        local deltaAng = rawDiff
        if abs(rawDiff) > PI * 0.78 then
          if (rawDiff >= 0 and pivotSide > 0) or (rawDiff <= 0 and pivotSide < 0) then
            deltaAng = rawDiff
          else
            deltaAng = rawDiff + pivotSide * TAU
          end
        end
        e.actionState = "COIL_DASH_PIVOT"
        e.actionTimer = isP2 and 16 or 20
        e.maxActionTimer = e.actionTimer
        e.coilPivotSide = pivotSide
        e.coilPivotStartAng = startAng
        e.coilPivotDeltaAng = deltaAng
        e.coilDashAngle = newAng
        e.coilTension = 0
        e.coilLockNotified = false
        e.activeCoilTel = bossHazards.addTelegraph(world, {
          type = "SAND_COIL_LANE",
          x = e.x, y = e.y,
          angle = newAng,
          length = isP2 and 360 or 340,
          width = 64,
          timer = e.actionTimer,
          maxTimer = e.actionTimer,
          lockFraction = 0.55,
          locked = false,
          damage = 0,
          boss = e,
          followBoss = true,
          isPhase2 = isP2,
          morph = e.morphProgress or 0,
        })
      else
        e.damageMitigation = 0
        e.coilTension = 0
        if not tryTriggerCombo(world, player, e, "SERPENT_COIL_DASH", bossHazards, audioMod) then
          enterStateRecovery(e, 48, 34)
        end
      end
    end

  elseif st == "COIL_DASH_PIVOT" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.45
    local maxT = max(1, e.maxActionTimer or (isP2 and 16 or 20))
    local p = clamp01(1 - (e.actionTimer / maxT))
    e.angle = (e.coilPivotStartAng or e.angle or 0) + (e.coilPivotDeltaAng or 0) * smoothstep(p)
    local pivotDecel = lerp(1.0, 0.22, smoothstep(clamp01((p - 0.35) / 0.65)))
    local pivotSpd = (e.speed or M.CONFIG.speed) * (isP2 and 3.8 or 3.2) * slowMult * pivotDecel
    e.x = e.x + cos(e.angle) * pivotSpd * dt60
    e.y = e.y + sin(e.angle) * pivotSpd * dt60
    -- Short recoil compression on the second half before launching next pass
    local recT = (p >= 0.48) and (smoothstep((p - 0.48) / 0.52) * 0.78) or 0
    e.coilTension = recT
    e.jawOpen = lerp(0.50, 0.86, recT)
    e.hoodFlare = lerp(1.04, 1.24, recT)
    local cTel = e.activeCoilTel
    if cTel then
      cTel.angle = e.coilDashAngle or e.angle
      cTel.locked = (p >= 0.55)
      cTel.morph = e.morphProgress or 0
    end
    if p >= 0.55 and not e.coilLockNotified then
      e.coilLockNotified = true
      e.sensoryPulse = 1.0
    end
    updateFacingHysteresis(e, e.angle, 0.26)
    solveCrawlChain(e, dt60, lerp(20, 14, recT), 0.28 + 0.26 * recT, 0.24 + 0.14 * recT, fc)
    if recT > 0.05 then
      M.compressPivotChain(e, recT)
    end
    if e.actionTimer <= 0 then
      removeSandTelegraphs(world, e, "SAND_COIL_LANE")
      e.activeCoilTel = nil
      e.angle = e.coilDashAngle or e.angle
      e.actionState = "SERPENT_COIL_DASH"
      e.actionTimer = isP2 and 35 or 38
      e.maxActionTimer = e.actionTimer
      e.coilDashHit = false
      e.coilShardStage = 0
      e.coilTension = 0.85
      e.coilLockNotified = false
      e.jawOpen = 0.86
      if combat and combat.addHitParticles then
        local burstSeg = (e.segments and e.segments[13]) or e
        combat.addHitParticles(world, burstSeg.x or e.x, burstSeg.y or e.y, isP2 and "#7b6c5e" or "#e8c588", 8)
      end
      if cam and cam.triggerShake then cam.triggerShake(5) end
      if audioMod and audioMod.play then audioMod.play("worm_bite_snap", 0.78, { pitch = isP2 and 1.16 or 1.08 }) end
    end

  elseif st == "BILE_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 30)))
    local ang = atan2(dy, dx)
    e.angle = ang
    updateFacingHysteresis(e, ang, 0.26)
    e.jawOpen = lerp(0.55, 0.96, p)
    solveCrawlChain(e, dt60, lerp(24, 82, smoothstep(p)), 0.14, 0.18, fc)
    if e.actionTimer <= 0 then
      e.actionState = "ACID_BILE_BARRAGE"
      e.actionTimer = e.comboBileFan and 24 or (isP2 and 54 or 38)
      e.maxActionTimer = e.actionTimer
      e.bileShotCd = 0
      e.bileFired = 0
      e.bileStage = 0
      e.bileRingBaseAng = ang + PI / 5
    end

  elseif st == "ACID_BILE_BARRAGE" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    local ang = atan2(dy, dx)
    e.angle = ang
    updateFacingHysteresis(e, ang, 0.26)
    e.jawOpen = 0.88 + sin(fc * 0.45) * 0.08
    solveCrawlChain(e, dt60, 82 + sin(fc * 0.2) * 3, 0.18, 0.18, fc)

    e.bileShotCd = (e.bileShotCd or 0) - dt60
    if isP2 and not e.comboBileFan then
      local stage = e.bileStage or 0
      if stage == 0 and e.bileShotCd <= 0 then
        e.bileStage = 1
        e.bileShotCd = 18
        local baseRing = e.bileRingBaseAng or (ang + PI / 5)
        local ringDist = max(145, min(235, dist * 0.85))
        local ringDmg = floor(baseDmg * 0.40 + 0.5)
        for k = 0, 4 do
          local sAng = baseRing + k * (TAU / 5)
          spawnBileGlob(world, bossHazards, e, e.x + cos(sAng) * ringDist, e.y + sin(sAng) * ringDist, 38, ringDmg, true)
        end
        e.bileFired = (e.bileFired or 0) + 5
        if audioMod and audioMod.play then audioMod.play("acid", 0.72, { pitch = 0.88 }) end
      elseif stage == 1 and e.bileShotCd <= 0 then
        e.bileStage = 2
        local pvx = stealthed and 0 or (player.vx or 0)
        local pvy = stealthed and 0 or (player.vy or 0)
        local predX = tgtX + pvx * 28
        local predY = tgtY + pvy * 28
        local pdx, pdy = predX - e.x, predY - e.y
        local predAng = atan2(pdy, pdx)
        local predDist = max(115, min(350, sqrt(pdx * pdx + pdy * pdy)))
        local triDmg = floor(baseDmg * 0.44 + 0.5)
        for k = -1, 1 do
          local sAng = predAng + k * 0.28
          local dOff = (k == 0) and 0 or 16
          local td = predDist + dOff
          spawnBileGlob(world, bossHazards, e, e.x + cos(sAng) * td, e.y + sin(sAng) * td, 34, triDmg, true)
        end
        e.bileFired = (e.bileFired or 0) + 3
        if audioMod and audioMod.play then audioMod.play("acid", 0.78, { pitch = 1.06 }) end
      end
    elseif (e.bileFired or 0) < (e.bileCount or 5) and e.bileShotCd <= 0 then
      e.bileShotCd = 6
      e.bileFired = (e.bileFired or 0) + 1
      local total = e.bileCount or 5
      local spread = ((e.bileFired - (total + 1) * 0.5) / max(1, total * 0.5)) * 0.72
      local shotAng = ang + spread
      local targetDist = max(120, min(330, dist + ((e.bileFired % 2 == 0) and 42 or -28)))
      local tx = e.x + cos(shotAng) * targetDist
      local ty = e.y + sin(shotAng) * targetDist
      spawnBileGlob(world, bossHazards, e, tx, ty, 40, floor(baseDmg * 0.42 + 0.5), false)
      if audioMod and audioMod.play then audioMod.play("acid", 0.56, { pitch = 0.96 + (e.bileFired % 3) * 0.08 }) end
    end

    if e.actionTimer <= 0 then
      enterStateRecovery(e, 46, 32)
    end

  elseif st == "QUICKSAND_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 22)))
    local ang = atan2(dy, dx)
    e.angle = ang
    updateFacingHysteresis(e, ang, 0.26)
    e.jawOpen = lerp(0.58, 0.95, p)
    solveCrawlChain(e, dt60, lerp(20, 40, smoothstep(p)), 0.08, 0.12, fc)
    if e.quicksandMaw then
      e.quicksandMaw.x = e.x + cos(e.angle) * 20
      e.quicksandMaw.y = e.y + sin(e.angle) * 14
      e.quicksandMaw.windup = true
      e.quicksandMaw.progress = 0
    end
    if e.actionTimer <= 0 then
      local qDur = e.quicksandShort and 120 or 189
      e.actionState = "QUICKSAND_MAW"
      e.actionTimer = qDur
      e.maxActionTimer = qDur
      e.quicksandStartHp = e.hp
      e.quicksandDmgTaken = 0
      e.quicksandBiteAcc = 0
      e.quicksandSpiralAcc = 0
      e.quicksandSpiralAng = e.angle or 0
      if e.quicksandMaw then
        e.quicksandMaw.windup = false
        e.quicksandMaw.radius = isP2 and 280 or 250
        e.quicksandMaw.timer = qDur
        e.quicksandMaw.maxTimer = qDur
      end
      if audioMod and audioMod.play then audioMod.play("worm_quicksand_pull", 0.90, { pitch = 1.02 }) end
    end

  elseif st == "QUICKSAND_MAW" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0
    local maxT = max(1, e.maxActionTimer or 189)
    local p = clamp01(1 - (e.actionTimer / maxT))
    local mawRad = isP2 and 280 or 250
    -- Weighted head tracking toward visible player (fair turn rate)
    if not stealthed then
      local wantAng = atan2(dy, dx)
      local turn = wrapAngleDiff(wantAng - (e.angle or wantAng))
      local maxTurn = 0.022 * dt60
      if turn > maxTurn then turn = maxTurn elseif turn < -maxTurn then turn = -maxTurn end
      e.angle = (e.angle or wantAng) + turn
      updateFacingHysteresis(e, e.angle, 0.26)
    end
    local mouthX = e.x + cos(e.angle or 0) * 20
    local mouthY = e.y + sin(e.angle or 0) * 14
    local dmgTaken = max(0, (e.quicksandStartHp or e.hp) - (e.hp or 0))
    local breakNeed = max(1, e.quicksandBreakThreshold or floor((e.maxHp or M.CONFIG.hp) * 0.08 + 0.5))
    e.quicksandDmgTaken = dmgTaken
    local breakProg = clamp01(dmgTaken / breakNeed)

    if dmgTaken >= breakNeed then
      e.quicksandMaw = nil
      local recAng = e.angle or 0
      e.x = e.x - cos(recAng) * 18
      e.y = e.y - sin(recAng) * 18
      solveCrawlChain(e, dt60, 22, 0.06, 0.12, fc)
      if audioMod and audioMod.play then
        audioMod.play("shatter", 0.96, { pitch = 0.88 })
        audioMod.play("crit", 0.92, { pitch = 0.95 })
      end
      if cam and cam.triggerShake then cam.triggerShake(15) end
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = mouthX, y = mouthY, radius = 18, maxRadius = 195, speed = 8.4,
          damage = 0, knockback = 16, color = "#ffcf66", aspectY = 0.64,
        })
      end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, mouthX, mouthY, "#ffcf66", 16)
        combat.addHitParticles(world, mouthX, mouthY, "#fff8d6", 10)
        combat.addHitParticles(world, mouthX, mouthY, "#e8c588", 12)
      end
      if combat and combat.addDamageText then
        combat.addDamageText(world, e.x, e.y - 44, i18n.t("match.boss5.postureBroken"), "#ffcf66", true)
      end
      emitLightFlash(mouthX, mouthY, 260, 1.0, 0.84, 0.38, 0.88, 22)
      enterStateStaggered(e, 150)
      updateCraters(e, dt60)
      syncBodyHitNodes(e)
      return
    end

    if e.quicksandMaw then
      e.quicksandMaw.active = true
      e.quicksandMaw.windup = false
      e.quicksandMaw.x = mouthX
      e.quicksandMaw.y = mouthY
      e.quicksandMaw.radius = mawRad
      e.quicksandMaw.timer = max(0, e.actionTimer)
      e.quicksandMaw.maxTimer = maxT
      e.quicksandMaw.progress = p
      e.quicksandMaw.breakProgress = breakProg
      e.quicksandMaw.isPhase2 = isP2
    end

    if not stealthed and (player.dashDuration or 0) <= 0 and (player.ignisDashDuration or 0) <= 0 then
      local pdx = mouthX - player.x
      local pdy = mouthY - player.y
      local pDist = sqrt(pdx * pdx + pdy * pdy)
      if pDist > 24 and pDist <= mawRad then
        local pullStr = (isP2 and 1.75 or 1.48) * (0.45 + 0.55 * (1 - pDist / (mawRad + 10)))
        player.x = player.x + (pdx / pDist) * pullStr * dt60
        player.y = player.y + (pdy / pDist) * pullStr * dt60
      end
    end

    -- Spiral shard emission (4/s = every 15f; P2 adds opposite-arm BILE_SHARD)
    e.quicksandSpiralAcc = (e.quicksandSpiralAcc or 0) + dt60
    if e.quicksandSpiralAcc >= 15 then
      e.quicksandSpiralAcc = e.quicksandSpiralAcc - 15
      local sAng = e.quicksandSpiralAng or 0
      e.quicksandSpiralAng = sAng + 0.58
      spawnSandstoneShard(world, bossHazards, e, mouthX + cos(sAng) * 26, mouthY + sin(sAng) * 26, sAng, 2.35, floor(baseDmg * 0.30 + 0.5), 145)
      if isP2 then
        local bAng = sAng + PI
        spawnBileShard(world, bossHazards, e, mouthX + cos(bAng) * 26, mouthY + sin(bAng) * 26, bAng, 2.55, floor(baseDmg * 0.32 + 0.5), 140)
      end
    end

    e.jawOpen = min(1.0, max(0.72, 0.86 + 0.14 * sin(fc * 0.28 + p * 4.0)))
    solveCrawlChain(e, dt60, 38 + sin(fc * 0.26) * 5.5 + p * 6.0, 0.14, 0.18, fc)
    applyQuicksandPeristalsis(e, fc, p)

    if e.actionTimer <= 0 then
      e.quicksandMaw = nil
      e.jawOpen = 0.06
      if audioMod and audioMod.play then
        audioMod.play("worm_bite_snap", 0.96, { pitch = 0.84 })
        audioMod.play("altar_stone_thud", 0.82, { pitch = 0.72 })
      end
      if cam and cam.triggerShake then cam.triggerShake(15) end
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = mouthX, y = mouthY, radius = 16, maxRadius = 135, speed = 7.2,
          damage = 0, knockback = 24, color = isP2 and "#44f05c" or "#e8c588", aspectY = 0.65,
        })
      end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, mouthX, mouthY, "#e8c588", 16)
      end
      if not stealthed then
        local bdx = player.x - mouthX
        local bdy = player.y - mouthY
        if bdx * bdx + bdy * bdy <= (95 + (player.radius or 14))^2 then
          bossHazards.applyBossPatternDamage(world, player, floor(baseDmg * 0.88 + 0.5), e, {
            source = "QUICKSAND_MAW_BITE", bossIFrames = 26, knockback = 30, audioMod = audioMod, cam = cam, shake = 12
          }, combat)
        end
      end
      enterStateRecovery(e, 32, 22)
    end

  elseif st == "TAIL_WHIP_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    local maxT = max(1, e.maxActionTimer or (isP2 and 28 or 32))
    local p = clamp01(1 - (e.actionTimer / maxT))
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0
    e.tailWhipTension = smoothstep(p)
    applyTailWhipWindupPose(e, p)
    if e.activeTailTel then
      e.activeTailTel.x = e.tailWhipPivotX or e.x
      e.activeTailTel.y = e.tailWhipPivotY or e.y
    end
    if e.actionTimer <= 0 then
      e.activeTailTel = nil
      removeSandTelegraphs(world, e, "SAND_TAIL_SWEEP")
      e.actionState = "TAIL_WHIP"
      e.actionTimer = isP2 and 16 or 20
      e.maxActionTimer = e.actionTimer
      e.tailWhipDidSnap = false
      e.tailWhipHitDone = false
      e.tailWhipTension = 1.0
      e.tailWhipPrevTipAng = e.tailWhipStartAng or 0
      e.tailWhipTipAng = e.tailWhipStartAng or 0
      e.tailWhipSweepProg = 0
      if audioMod and audioMod.play then
        audioMod.play("charge", 0.45, { pitch = 1.22 })
      end
    end

  elseif st == "TAIL_WHIP" then
    e.actionTimer = e.actionTimer - dt60
    local maxT = max(1, e.maxActionTimer or (isP2 and 16 or 20))
    local p = clamp01(1 - (e.actionTimer / maxT))
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0
    e.tailWhipTension = max(0, 1.0 - p * 1.15)
    applyTailWhipSweepPose(e, p)

    local pivX = (e.segments and e.segments[10] and e.segments[10].x) or e.tailWhipPivotX or e.x
    local pivY = (e.segments and e.segments[10] and e.segments[10].y) or e.tailWhipPivotY or e.y
    local centerAng = e.tailWhipCenterAng or 0
    local arcHalf = e.tailWhipArcHalf or (PI * 0.40)
    local sweepDir = (e.tailWhipDir == -1) and -1 or 1
    local startA = e.tailWhipStartAng or (centerAng - sweepDir * arcHalf)
    local rad = e.tailWhipRadius or (isP2 and 168 or 152)

    -- Sweep dust trail along tail tip segments
    if world and world.particles and #world.particles < 160 and combat and combat.addHitParticles and p >= 0.08 and p <= 0.80 then
      local tipSeg = e.segments and e.segments[SEG_COUNT]
      if tipSeg then
        combat.addHitParticles(world, tipSeg.sx or tipSeg.x, tipSeg.sy or tipSeg.y, "#e8c588", 1)
        if isP2 and #world.particles < 160 and (floor(p * 20) % 2 == 0) then
          combat.addHitParticles(world, tipSeg.sx or tipSeg.x, tipSeg.sy or tipSeg.y, "#44f05c", 1)
        end
      end
    end

    -- Progressive arc sweep hit check synchronized with moving tail angle (single hit)
    if not e.tailWhipHitDone and p <= 0.78 and not stealthed then
      local hdx = (player.x or 0) - pivX
      local hdy = (player.y or 0) - pivY
      local distSq = hdx * hdx + hdy * hdy
      local pr = player.radius or 14
      local rSum = rad + pr
      if distSq <= rSum * rSum then
        local pAng = atan2(hdy, hdx)
        if abs(wrapAngleDiff(pAng - centerAng)) <= arcHalf then
          local distP = sqrt(max(1, distSq))
          local angPad = 0.18 + atan2(pr, max(24, distP))
          local prevRel = wrapAngleDiff((e.tailWhipPrevTipAng or startA) - startA) * sweepDir
          local curRel = wrapAngleDiff((e.tailWhipTipAng or startA) - startA) * sweepDir
          local pRel = wrapAngleDiff(pAng - startA) * sweepDir
          if pRel >= min(prevRel, curRel) - angPad and pRel <= max(prevRel, curRel) + angPad then
            e.tailWhipHitDone = true
            local dealt = bossHazards.applyBossPatternDamage(world, player, floor(baseDmg * 0.55 + 0.5), e, {
              source = "TAIL_WHIP", bossIFrames = 26, knockback = 36,
              knockbackOriginX = pivX, knockbackOriginY = pivY,
              audioMod = audioMod, cam = cam, shake = 10
            }, combat)
            if dealt and dealt > 0 then
              local tangAng = centerAng + sweepDir * (PI * 0.5)
              local tKb = 8 * (player.knockbackReceived or 1.0)
              player.pushVx = (player.pushVx or 0) + cos(tangAng) * tKb
              player.pushVy = (player.pushVy or 0) + sin(tangAng) * tKb
            end
          end
        end
      end
    end

    -- Synchronized apex snap (whole tail whip crosses centerAng at p ~ 0.37..0.40): SFX + particles + F2 pincer shards
    if (p >= 0.37 or (wrapAngleDiff((e.tailWhipTipAng or startA) - startA) * sweepDir >= arcHalf)) and not e.tailWhipDidSnap then
      e.tailWhipDidSnap = true
      local tipSeg = (e.segments and e.segments[SEG_COUNT]) or e
      local sx = tipSeg.sx or tipSeg.x or pivX
      local sy = tipSeg.sy or tipSeg.y or pivY
      local projY = (tipSeg.y or pivY) - min(18, (tipSeg.z or 0) * 0.5)
      local projX = tipSeg.x or pivX

      if audioMod and audioMod.play then
        audioMod.play("worm_bite_snap", 0.88, { pitch = 0.78 })
        audioMod.play("altar_stone_thud", 0.80, { pitch = 0.86 })
        if isP2 then audioMod.play("acid", 0.52, { pitch = 1.15 }) end
      end
      if cam and cam.triggerShake then cam.triggerShake(isP2 and 9.5 or 7.5) end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, sx, sy, "#e8c588", 10)
        if isP2 then combat.addHitParticles(world, sx, sy, "#44f05c", 8) end
      end

      if isP2 then
        local sandDmg = floor(baseDmg * 0.32 + 0.5)
        local bileDmg = floor(baseDmg * 0.34 + 0.5)
        for k = -1, 1 do
          local sAng = centerAng + k * 0.36
          spawnSandstoneShard(world, bossHazards, e, projX + cos(sAng) * 14, projY + sin(sAng) * 14, sAng, 2.85, sandDmg, 145)
        end
        for k = -1, 1, 2 do
          local bAng = centerAng + k * 0.18
          spawnBileShard(world, bossHazards, e, projX + cos(bAng) * 14, projY + sin(bAng) * 14, bAng, 3.10, bileDmg, 140)
        end
        emitLightFlash(sx, sy, 175, 0.28, 0.96, 0.44, 0.72, 12)
      else
        emitLightFlash(sx, sy, 145, 0.98, 0.80, 0.42, 0.48, 10)
      end
    end

    if e.actionTimer <= 0 then
      e.tailWhipTension = 0
      e.tailWhipSweepProg = 0
      if not tryTriggerCombo(world, player, e, "TAIL_WHIP", bossHazards, audioMod) then
        enterStateRecovery(e, 40, 28)
      end
    end

  elseif st == "BROOD_SPAWN" then
    e.actionTimer = e.actionTimer - dt60
    e.isTargetable = true
    e.isSubmerged = false
    local maxT = max(1, e.maxActionTimer or 44)
    local elapsed = maxT - e.actionTimer
    e.jawOpen = 0.82 + sin(fc * 0.30) * 0.08
    solveCrawlChain(e, dt60, 46 + sin(fc * 0.18) * 6, 0.18, 0.20, fc)
    if elapsed >= 20 and not e.broodDidSpawn then
      e.broodDidSpawn = true
      if isPlayerStealthed(player) then
        enterStateRecovery(e, 36, 28)
        updateCraters(e, dt60)
        syncBodyHitNodes(e)
        return
      end
      spawnBroodEggs(world, player, e, combat, audioMod)
      if isP2 then
        local tailSeg = e.segments and e.segments[SEG_COUNT]
        local swX = (tailSeg and tailSeg.x) or e.x
        local swY = (tailSeg and tailSeg.y) or e.y
        if bossHazards and bossHazards.addShockwave then
          bossHazards.addShockwave(world, {
            x = swX, y = swY, radius = 18, maxRadius = 155, speed = 6.8,
            damage = floor(baseDmg * 0.30 + 0.5), knockback = 24,
            color = "#44f05c", colorRgb = "68, 240, 92", aspectY = 0.62,
          })
        end
        if audioMod and audioMod.play then audioMod.play("altar_stone_thud", 0.78, { pitch = 0.80 }) end
        if cam and cam.triggerShake then cam.triggerShake(9) end
      end
    end
    if e.actionTimer <= 0 then
      enterStateRecovery(e, 48, 34)
    end

  elseif st == "RING_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 28)))
    local sp = smoothstep(p)
    local ringCx = e.ringCx or e.x
    local ringCy = e.ringCy or e.y
    local ringR = e.ringR or 175
    local startAng = e.ringStartAng or 0
    local ringDir = (e.ringDir == -1) and -1 or 1
    local entryX = ringCx + cos(startAng) * ringR
    local entryY = ringCy + sin(startAng) * ringR
    local stx = (p >= 0.85) and entryX or lerp(e.ringStartX or e.x, entryX, sp)
    local sty = (p >= 0.85) and entryY or lerp(e.ringStartY or e.y, entryY, sp)
    e.x, e.y = M.moveTowardBounded(e.x, e.y, stx, sty, 7.5 * slowMult * dt60)
    e.angle = wrapAngleDiff(startAng + ringDir * (PI * 0.5))
    updateFacingHysteresis(e, e.angle, 0.26)
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.35
    e.jawOpen = lerp(0.45, 0.68, sp)
    solveCrawlChain(e, dt60, lerp(20, 28, sp), 0.14, 0.12, fc)
    if e.actionTimer <= 0 then
      local rCurr = sqrt((e.x - ringCx)^2 + (e.y - ringCy)^2)
      e.ringCurrentR = rCurr
      if rCurr > 1 then
        e.ringStartAng = atan2(e.y - ringCy, e.x - ringCx)
      end
      e.actionState = "SERPENT_RING"
      e.actionTimer = 72
      e.maxActionTimer = 72
      e.ringShardAcc = 0
      e.ringShardIdx = 0
      e.prevHeadX = e.x
      e.prevHeadY = e.y
      if audioMod and audioMod.play then
        audioMod.play("barbarian_roar", 0.72, { pitch = 0.84 })
        audioMod.play("worm_breach_roar", 0.82, { pitch = 0.84 })
        audioMod.play("forcefield", 0.44, { pitch = 1.06 })
      end
      emitLightFlash(ringCx, ringCy, 220, 0.26, 0.96, 0.42, 0.58, 14)
    end

  elseif st == "SERPENT_RING" then
    e.actionTimer = e.actionTimer - dt60
    local maxT = max(1, e.maxActionTimer or 72)
    local p = clamp01(1 - (e.actionTimer / maxT))
    local ringCx = e.ringCx or e.x
    local ringCy = e.ringCy or e.y
    local ringR = e.ringR or 175
    local curR = e.ringCurrentR or ringR
    if abs(curR - ringR) > 0.01 then
      local dr = ringR - curR
      local maxDr = 5.0 * dt60
      if dr > maxDr then dr = maxDr elseif dr < -maxDr then dr = -maxDr end
      curR = curR + dr
      e.ringCurrentR = curR
    end
    local startAng = e.ringStartAng or 0
    local ringDir = (e.ringDir == -1) and -1 or 1
    local gapHalf = e.ringGapHalf or (32.5 * PI / 180)
    local arcSpan = TAU - gapHalf * 2
    local ringP = smoothstep(p) * 0.14 + p * 0.86
    local headAng = startAng + ringDir * arcSpan * ringP
    e.x = ringCx + cos(headAng) * curR
    e.y = ringCy + sin(headAng) * curR
    e.angle = wrapAngleDiff(headAng + ringDir * (PI * 0.5))
    updateFacingHysteresis(e, e.angle, 0.26)
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.35
    e.jawOpen = 0.56 + 0.14 * sin(fc * 0.26)
    solveCrawlChain(e, dt60, 20 + sin(p * PI) * 8, 0.08, 0.10, fc)

    -- Dust/emerald wake along swept obsidian serpent wall
    if world and world.particles and #world.particles < 160 and combat and combat.addHitParticles and (floor(p * 36) % 2 == 0) then
      local tailSeg = e.segments and e.segments[min(SEG_COUNT, 12)]
      if tailSeg then
        combat.addHitParticles(world, tailSeg.x, tailSeg.y, "#44f05c", 1)
      end
    end

    -- Continuous contact damage against segments (dash/phasing/stealth bypasses)
    local segs = e.segments
    if segs and not stealthed and (player.dashDuration or 0) <= 0 and (player.ignisDashDuration or 0) <= 0 and not player.isPhasing then
      local pr = player.radius or 14
      for i = 1, SEG_COUNT do
        local s = segs[i]
        if s then
          local rSum = (s.radius or 22) * 0.80 + pr
          local sdx = (player.x or 0) - s.x
          local sdy = (player.y or 0) - s.y
          if sdx * sdx + sdy * sdy <= rSum * rSum then
            bossHazards.applyBossPatternDamage(world, player, floor(baseDmg * 0.42 + 0.5), e, {
              source = "SERPENT_RING", bossIFrames = 26, knockback = 24, audioMod = audioMod, cam = cam, shake = 8
            }, combat)
            break
          end
        end
      end
    end

    -- Every 18f, 3 dorsal segments fire converging BILE_SHARDs toward center (spd=2.5)
    e.ringShardAcc = (e.ringShardAcc or 0) + dt60
    if e.ringShardAcc >= 18 then
      e.ringShardAcc = e.ringShardAcc - 18
      local idxOff = (e.ringShardIdx or 0) % 3
      e.ringShardIdx = (e.ringShardIdx or 0) + 1
      local shardDmg = floor(baseDmg * 0.30 + 0.5)
      for k = 0, 2 do
        local segIdx = 4 + k * 4 + idxOff
        if segIdx > 14 then segIdx = 14 end
        local ds = segs and segs[segIdx]
        if ds then
          local sAng = atan2(ringCy - ds.y, ringCx - ds.x)
          spawnBileShard(world, bossHazards, e, ds.x + cos(sAng) * 10, ds.y + sin(sAng) * 10, sAng, 2.5, shardDmg, 115)
        end
      end
      if audioMod and audioMod.play then audioMod.play("acid", 0.56, { pitch = 1.18 }) end
    end

    if e.actionTimer <= 0 then
      e.activeRingTel = nil
      removeSandTelegraphs(world, e, "SAND_RING_GAP")
      local lungeAng = atan2(ringCy - e.y, ringCx - e.x)
      local lungeDist = min(310, ringR * 1.75)
      e.ringLungeStartX = e.x
      e.ringLungeStartY = e.y
      e.ringLungeEndX = e.x + cos(lungeAng) * lungeDist
      e.ringLungeEndY = e.y + sin(lungeAng) * lungeDist
      e.angle = lungeAng
      updateFacingHysteresis(e, lungeAng, 0.26)
      e.ringLungeHit = false
      e.actionState = "RING_LUNGE"
      e.actionTimer = 26
      e.maxActionTimer = 26
      e.damageMitigation = 0.25
      e.jawOpen = 0.95
      if audioMod and audioMod.play then
        audioMod.play("worm_bite_snap", 0.94, { pitch = 0.78 })
        audioMod.play("worm_breach_roar", 0.78, { pitch = 0.84 })
      end
      emitLightFlash(e.x, e.y, 210, 0.32, 0.96, 0.44, 0.64, 12)
    end

  elseif st == "RING_LUNGE" then
    e.actionTimer = e.actionTimer - dt60
    local maxT = max(1, e.maxActionTimer or 26)
    local p = clamp01(1 - (e.actionTimer / maxT))
    local lp = 1 - ((1 - p) ^ 1.18)
    e.x = lerp(e.ringLungeStartX or e.x, e.ringLungeEndX or e.x, lp)
    e.y = lerp(e.ringLungeStartY or e.y, e.ringLungeEndY or e.y, lp)
    e.isTargetable = true
    e.isSubmerged = false
    e.damageMitigation = 0.25
    e.jawOpen = lerp(0.95, 0.15, smoothstep(clamp01(p * 1.25)))
    e.hoodFlare = lerp(1.22, 0.96, p)
    solveCrawlChain(e, dt60, lerp(28, 16, p), 0.10, 0.08, fc)

    if p >= 0.10 and p <= 0.88 and not e.ringLungeHit and not stealthed then
      local ldx = (player.x or 0) - e.x
      local ldy = (player.y or 0) - e.y
      local rSum = (e.radius or 34) + (player.radius or 14) + 18
      if ldx * ldx + ldy * ldy <= rSum * rSum then
        e.ringLungeHit = true
        bossHazards.applyBossPatternDamage(world, player, floor(baseDmg * 0.72 + 0.5), e, {
          source = "RING_LUNGE", bossIFrames = 26, knockback = 38, audioMod = audioMod, cam = cam, shake = 12
        }, combat)
      end
    end

    if e.actionTimer <= 0 then
      local ringCx = e.ringCx or e.x
      local ringCy = e.ringCy or e.y
      local ringR = e.ringR or 175
      local escDx = (player.x or 0) - ringCx
      local escDy = (player.y or 0) - ringCy
      local escaped = (escDx * escDx + escDy * escDy) > (ringR * 0.92) ^ 2
      if not e.ringLungeHit and not stealthed and escaped then
        enterStateStaggered(e, 75)
      elseif not tryTriggerCombo(world, player, e, "SERPENT_RING", bossHazards, audioMod) then
        enterStateRecovery(e, 42, 36)
      end
    end

  elseif st == "CATACLYSM_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 34)))
    e.isTargetable = false
    e.isSubmerged = false
    e.jawOpen = 0.0
    applyDivePose(e, e.diveX or e.x, e.diveY or e.y, p)
    if e.actionTimer <= 0 then
      M.startCataclysmBreachOrBurrow(world, e, tgtX, tgtY, stealthed, bossHazards, audioMod, cam, dt60)
    end

  elseif st == "CATACLYSM_BREACH_WINDUP" then
    e.actionTimer = e.actionTimer - dt60
    local catWindup = M.CONFIG.cataclysmBreachWindup
    local lockFrac = e.breachLockFraction or M.CONFIG.cataclysmBreachLockFrac
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or catWindup)))
    e.isSubmerged = true
    e.isTargetable = false
    if p < lockFrac and not stealthed then
      local cx = e.cataclysmCenterX or 0
      local cy = e.cataclysmCenterY or 0
      local rad = (e.cataclysmRadius or 400) - 70
      local tx, ty = M.moveTowardBounded(cx, cy, player.x, player.y, rad)
      local prevBx, prevBy = e.breachX or e.x, e.breachY or e.y
      local nx, ny, moved = M.moveTowardBounded(prevBx, prevBy, tx, ty, 6.2 * slowMult * dt60)
      e.breachX, e.breachY = nx, ny
      e.x, e.y = nx, ny
      if moved > 0.05 then
        e.angle = atan2(ny - prevBy, nx - prevBx)
        updateFacingHysteresis(e, e.angle, 0.26)
      end
      pushCrestTrail(e, dt60)
      if e.activeBreachTel then
        e.activeBreachTel.x, e.activeBreachTel.y = e.breachX, e.breachY
        e.activeBreachTel.locked = false
      end
    elseif not e.breachLocked then
      e.breachLocked = true
      if e.activeBreachTel then
        e.activeBreachTel.x, e.activeBreachTel.y = e.breachX, e.breachY
        e.activeBreachTel.locked = true
      end
      triggerCataclysmBreachBolt(e, e.breachX, e.breachY, audioMod, cam)
    end
    if e.actionTimer <= 0 then
      e.activeBreachTel = nil
      removeSandTelegraphs(world, e, "SAND_BOIL_BREACH")
      e.actionState = "CATACLYSM_BREACH_STRIKE"
      e.actionTimer = 26
      e.maxActionTimer = 26
      e.breachDidStrike = false
      e.x, e.y = e.breachX, e.breachY
      e.facing = (tgtX >= e.x) and 1 or -1
      e.isSubmerged = false
      e.isTargetable = true
      e.jawOpen = 0.0
      M.resetCraterState(e.craterA, e.x, e.y + 28, 76, 30, 0.40, 1.0, 1.0, 28, 48)
      clearCrestTrail(e)
      applyTowerPose(e, e.x, e.y, e.facing, 0.25, 0, fc)
      if audioMod and audioMod.play then
        audioMod.play("worm_breach_roar", 0.92, { pitch = 1.02 })
        audioMod.play("shatter", 0.76, { pitch = 0.86 })
      end
      if cam and cam.triggerShake then cam.triggerShake(14) end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, e.x, e.y + 18, "#44f05c", 12)
        combat.addHitParticles(world, e.x, e.y + 18, "#e8c588", 14)
      end
    end

  elseif st == "CATACLYSM_BREACH_STRIKE" then
    e.actionTimer = e.actionTimer - dt60
    local maxT = max(1, e.maxActionTimer or 26)
    local elapsed = maxT - e.actionTimer
    e.isSubmerged = false
    e.isTargetable = true
    if elapsed >= 4 and not e.breachDidStrike then
      e.breachDidStrike = true
      e._scarSeed = (e._scarSeed or 0) + 1
      groundCracks.addSandScar(e.x, e.y + 24, 78, true, e._scarSeed)
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = e.x, y = e.y + 10, radius = 18, maxRadius = 175, speed = 7.4,
          damage = floor(baseDmg * 0.24 + 0.5), knockback = 24,
          color = "#44f05c", colorRgb = "68, 240, 92", aspectY = 0.65,
        })
      end
      local aimAng = atan2(tgtY - e.y, tgtX - e.x)
      local shardDmg = floor(baseDmg * 0.34 + 0.5)
      for k = 0, 2 do
        local sAng = aimAng + k * (TAU / 3)
        spawnBileShard(world, bossHazards, e, e.x + cos(sAng) * 18, e.y + sin(sAng) * 18, sAng, 3.1, shardDmg, 135)
      end
      if not stealthed then
        local bdx = player.x - e.x
        local bdy = player.y - e.y
        if bdx * bdx + bdy * bdy <= (86 + (player.radius or 14))^2 then
          bossHazards.applyBossPatternDamage(world, player, floor(baseDmg * 0.68 + 0.5), e, {
            source = "DESERT_CATACLYSM_BREACH", bossIFrames = 24, knockback = 28, audioMod = audioMod, cam = cam, shake = 11
          }, combat)
        end
      end
    end
    local rise = min(1.0, elapsed / 10)
    e.jawOpen = smoothstep(rise) * 0.94
    applyTowerPose(e, e.x, e.y, e.facing or 1, rise, rise * 12, fc)
    if e.actionTimer <= 0 then
      e.cataclysmBreachesLeft = (e.cataclysmBreachesLeft or 1) - 1
      e.actionState = "CATACLYSM_DIVE"
      e.actionTimer = 14
      e.maxActionTimer = 14
      e.diveX, e.diveY = e.x, e.y
      e.isTargetable = false
      e.isSubmerged = false
      e.jawOpen = 0.0
      if e.craterA then e.craterA.targetOpen = 1.0 end
      if audioMod and audioMod.play then audioMod.play("worm_burrow_rumble", 0.68, { pitch = 0.85 }) end
    end

  elseif st == "CATACLYSM_DIVE" then
    e.actionTimer = e.actionTimer - dt60
    local p = clamp01(1 - (e.actionTimer / max(1, e.maxActionTimer or 14)))
    e.isTargetable = false
    e.isSubmerged = false
    e.jawOpen = 0.0
    if e.craterA then e.craterA.targetOpen = 1.0 end
    applyTowerDivePose(e, e.diveX or e.x, e.diveY or e.y, e.facing or 1, p, 12, fc)
    if e.actionTimer <= 0 then
      local cx = e.cataclysmCenterX or e.x
      local cy = e.cataclysmCenterY or e.y
      if (e.cataclysmBreachesLeft or 0) > 0 then
        M.startCataclysmBreachOrBurrow(world, e, tgtX, tgtY, stealthed, bossHazards, audioMod, cam, dt60)
      else
        local sdx, sdy = e.x - cx, e.y - cy
        local sDist = sqrt(sdx * sdx + sdy * sdy)
        if sDist >= 165 and sDist <= 380 then
          launchCataclysmLeap(e, world, e.x, e.y, cx, cy, bossHazards, audioMod)
        else
          local ang = (sDist > 0.5) and atan2(sdy, sdx) or 0
          local targetR = (sDist < 165) and 185 or 310
          local launchX = cx + cos(ang) * targetR
          local launchY = cy + sin(ang) * targetR
          local moveDist = abs(targetR - sDist)
          local dur = max(22, floor(moveDist / 7.5 + 0.999))
          e.reproMode = "LEAP"
          e.actionState = "CATACLYSM_BURROW_REPOSITION"
          e.actionTimer = dur
          e.maxActionTimer = dur
          e.reproStartX, e.reproStartY = e.x, e.y
          e.reproTargetX, e.reproTargetY = launchX, launchY
          e.angle = atan2(launchY - e.y, launchX - e.x)
          e.facing = (cos(e.angle) >= 0) and 1 or -1
          e.isSubmerged = true
          e.isTargetable = false
          if e.craterA then e.craterA.targetOpen = 0.0 end
          clearCrestTrail(e)
          pushCrestTrail(e, dt60)
          if audioMod and audioMod.play then audioMod.play("worm_burrow_rumble", 0.76, { pitch = 0.94 }) end
        end
      end
    end

  elseif st == "CATACLYSM_BURROW_REPOSITION" then
    local remFrames = max(1, e.actionTimer or 1)
    e.actionTimer = e.actionTimer - dt60
    e.isSubmerged = true
    e.isTargetable = false
    local tx, ty = e.reproTargetX or e.x, e.reproTargetY or e.y
    if e.reproMode == "BREACH" then
      local cx = e.cataclysmCenterX or 0
      local cy = e.cataclysmCenterY or 0
      local rad = (e.cataclysmRadius or 400) - 70
      if not stealthed then
        tx, ty = M.moveTowardBounded(cx, cy, tgtX, tgtY, rad)
        e.reproTargetX, e.reproTargetY = tx, ty
      end
      local prevX, prevY = e.x, e.y
      local nx, ny, moved = M.moveTowardBounded(prevX, prevY, tx, ty, 7.5 * slowMult * dt60)
      e.x, e.y = nx, ny
      if moved > 0.05 then
        e.angle = atan2(ny - prevY, nx - prevX)
        e.facing = (cos(e.angle) >= 0) and 1 or -1
      end
      pushCrestTrail(e, dt60)
      e.burrowFxAcc = (e.burrowFxAcc or 0) + dt60
      if e.burrowFxAcc >= 4 then
        e.burrowFxAcc = e.burrowFxAcc - 4
        if world and world.particles and #world.particles < 160 and combat and combat.addHitParticles then
          local rCa, rSa = cos(e.angle), sin(e.angle)
          local rNx, rNy = -rSa, rCa
          local spray = 18 + min(18, moved * 2.2)
          combat.addHitParticles(world, e.x + rCa * 14 + rNx * spray, e.y + rSa * 10 + rNy * spray * 0.74, "#8d7964", 1)
          if #world.particles < 160 then
            combat.addHitParticles(world, e.x + rCa * 10 - rNx * spray, e.y + rSa * 8 - rNy * spray * 0.74, random() < 0.4 and "#44f05c" or "#5b483d", 1)
          end
        end
      end
      local remDist = sqrt((tx - e.x)^2 + (ty - e.y)^2)
      if remDist <= 48 or e.actionTimer <= 0 then
        e.breachX, e.breachY = e.x, e.y
        e.breachLocked = stealthed
        e.reproMode = nil
        e.actionState = "CATACLYSM_BREACH_WINDUP"
        local catWindup = M.CONFIG.cataclysmBreachWindup
        local catLockFrac = M.CONFIG.cataclysmBreachLockFrac
        e.breachLockFraction = catLockFrac
        e.actionTimer = catWindup
        e.maxActionTimer = catWindup
        e.activeBreachTel = bossHazards.addTelegraph(world, {
          type = "SAND_BOIL_BREACH", x = e.breachX, y = e.breachY, radius = 86,
          timer = catWindup, maxTimer = catWindup, lockFraction = catLockFrac, locked = stealthed,
          damage = 0, boss = e, followBoss = false, isPhase2 = true, morph = 1.0,
        })
        if stealthed then triggerCataclysmBreachBolt(e, e.breachX, e.breachY, audioMod, cam) end
      end
    else
      local remDist = sqrt((tx - e.x)^2 + (ty - e.y)^2)
      local stepCap = min(8.5 * slowMult, max(1.0, remDist / remFrames)) * dt60
      local prevX, prevY = e.x, e.y
      local nx, ny, moved = M.moveTowardBounded(prevX, prevY, tx, ty, stepCap)
      e.x, e.y = nx, ny
      if moved > 0.05 then
        e.angle = atan2(ny - prevY, nx - prevX)
        e.facing = (cos(e.angle) >= 0) and 1 or -1
      end
      pushCrestTrail(e, dt60)
      e.burrowFxAcc = (e.burrowFxAcc or 0) + dt60
      if e.burrowFxAcc >= 4 then
        e.burrowFxAcc = e.burrowFxAcc - 4
        if world and world.particles and #world.particles < 160 and combat and combat.addHitParticles then
          local rCa, rSa = cos(e.angle), sin(e.angle)
          local rNx, rNy = -rSa, rCa
          local spray = 18 + min(18, moved * 2.2)
          combat.addHitParticles(world, e.x + rCa * 14 + rNx * spray, e.y + rSa * 10 + rNy * spray * 0.74, "#8d7964", 1)
          if #world.particles < 160 then
            combat.addHitParticles(world, e.x + rCa * 10 - rNx * spray, e.y + rSa * 8 - rNy * spray * 0.74, random() < 0.4 and "#44f05c" or "#5b483d", 1)
          end
        end
      end
      if e.actionTimer <= 0 then
        e.reproMode = nil
        launchCataclysmLeap(e, world, e.x, e.y, e.cataclysmCenterX or e.x, e.cataclysmCenterY or e.y, bossHazards, audioMod)
      end
    end

  elseif st == "CATACLYSM_LEAP" then
    e.actionTimer = e.actionTimer - dt60
    local maxT = max(1, e.maxActionTimer or 46)
    local p = clamp01(1 - (e.actionTimer / maxT))
    e.isTargetable = true
    e.isSubmerged = false
    e.jawOpen = 0.0
    M.applyLeapArcPose(e, e.leapStartX, e.leapStartY, e.leapLandX, e.leapLandY, M.evalLeapProg(p), 152)
    if p < 0.22 and e.craterA and (e.craterA.targetOpen or 0) >= 0.99 then
      e.craterA.open = max(e.craterA.open or 0, lerp(0.10, 1.0, p / 0.22))
    end
    local headZ = (e.segments and e.segments[1] and e.segments[1].z) or 999
    if p >= 0.80 and headZ <= 12 and e.craterB and (e.craterB.targetOpen or 0) < 0.5 then
      e.craterB.targetOpen = 1.0
      e.craterB.open = max(e.craterB.open or 0, 0.55)
      e.craterB.burstEnergy = 1.0
      e.craterB.pitRx = max(e.craterB.pitRx or 0, 28)
      e.craterB.pitRy = e.craterB.pitRx * 0.42
      e.craterB.slumpRx = max(e.craterB.slumpRx or 0, 46)
      e.craterB.slumpRy = e.craterB.slumpRx * 0.44
      if cam and cam.triggerShake then cam.triggerShake(8) end
      if combat and combat.addHitParticles then
        local bx, by = e.leapLandX or e.x, (e.leapLandY or e.y) + 12
        combat.addHitParticles(world, bx, by, "#e8c588", 12)
        combat.addHitParticles(world, bx, by, "#6e4724", 6)
        combat.addHitParticles(world, bx, by, "#44f05c", 6)
      end
    end
    if p >= 0.65 then e.craterA.targetOpen = 0.0 end

    local thresholds = { 0.28, 0.50, 0.72 }
    local nxtIdx = (e.leapPuddleIdx or 0) + 1
    if nxtIdx <= 3 and p >= thresholds[nxtIdx] then
      e.leapPuddleIdx = nxtIdx
      M.spillLeapBilePuddle(world, e, nxtIdx, thresholds[nxtIdx], true, combat)
    end

    if p >= 0.88 and not e.leapLanded then
      e.leapLanded = true
      if e.craterB then
        e.craterB.targetOpen = 1.0
        e.craterB.open = max(e.craterB.open or 0, 0.75)
        e.craterB.burstEnergy = 1.0
      end
      e.activeLeapTel = nil
      removeSandTelegraphs(world, e, "SAND_LEAP_LAND")
      local lx, ly = e.leapLandX, e.leapLandY
      e._scarSeed = (e._scarSeed or 0) + 1
      groundCracks.addSandScar(lx, ly + 18, 86, true, e._scarSeed)
      if audioMod and audioMod.play then
        audioMod.play("altar_stone_thud", 0.96, { pitch = 0.70 })
        audioMod.play("worm_bite_snap", 0.90, { pitch = 0.80 })
      end
      if cam and cam.triggerShake then cam.triggerShake(18) end
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, {
          x = lx, y = ly, radius = 24, maxRadius = 310, speed = 8.0,
          damage = 0, knockback = 68, color = "#e8c588", aspectY = 0.58,
        })
        e.delayedActions[#e.delayedActions + 1] = {
          timer = 12,
          fn = function()
            if (e.hp or 0) <= 0 or e.dead then return end
            bossHazards.addShockwave(world, {
              x = lx, y = ly, radius = 22, maxRadius = 350, speed = 8.8,
              damage = 0, knockback = 60, color = "#44f05c", colorRgb = "68, 240, 92", aspectY = 0.58,
            })
            if audioMod and audioMod.play then audioMod.play("acid", 0.80, { pitch = 0.88 }) end
          end
        }
      end
      if not stealthed then
        local ldx, ldy = player.x - lx, player.y - ly
        if ldx * ldx + ldy * ldy <= (104 + (player.radius or 14))^2 then
          bossHazards.applyBossPatternDamage(world, player, floor(baseDmg * 0.84 + 0.5), e, {
            source = "DESERT_CATACLYSM_LEAP", bossIFrames = 26, knockback = 36, audioMod = audioMod, cam = cam, shake = 15
          }, combat)
        end
      end
    end

    if e.actionTimer <= 0 then
      e.x, e.y = e.leapLandX, e.leapLandY
      e.desertCataclysm = nil
      e.isCataclysmActive = false
      e.cataclysmBoltTimer = 0
      enterStateLeapExit(e, "STAGGERED_EXPOSED", 210)
    end

  elseif st == "STAGGERED_EXPOSED" then
    e.actionTimer = e.actionTimer - dt60
    e.isSubmerged = false
    e.isTargetable = true
    e.isExposed = true
    e.damageMitigation = 0
    e.damageTakenMult = 1.35
    e.jawOpen = 0.18 + sin(fc * 0.12) * 0.05
    solveCrawlChain(e, dt60, 6 + sin(fc * 0.14) * 2.0, 0.04, 0.08, fc)
    e.staggerSteamAcc = (e.staggerSteamAcc or 0) + dt60
    if e.staggerSteamAcc >= 6 then
      e.staggerSteamAcc = e.staggerSteamAcc - 6
      if world and world.particles and #world.particles < 160 and combat and combat.addHitParticles then
        local segs = e.segments
        local tickIdx = floor(fc / 6)
        local segIdx = (tickIdx % 5) + 1
        local s = segs and segs[segIdx]
        local px = (s and s.sx) or e.x
        local py = ((s and s.sy) or e.y) - ((s and s.radius) or 24) * 0.35
        local slot = tickIdx % 3
        local col = (slot == 0) and "#ffcf66" or ((slot == 1 and isP2) and "#44f05c" or "#e8c588")
        combat.addHitParticles(world, px, py, col, 1)
      end
    end
    if e.actionTimer <= 0 then
      e.isExposed = false
      e.damageTakenMult = 1.0
      e.orbitDir = ((e.orbitDir or 1) >= 0) and -1 or 1
      e.actionState = "CHASE"
      e.skillCooldown = isP2 and 26 or 36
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
      e.skillCooldown = isP2 and (24 + floor(random() * 9)) or (34 + floor(random() * 11))
    end

  else -- CHASE
    e.isSubmerged = false
    e.isTargetable = true
    e.isExposed = false
    e.damageMitigation = 0
    e.damageTakenMult = 1.0
    local targetAng = atan2(dy, dx)
    local chaseSpd = (e.speed or M.CONFIG.speed) * (isP2 and 1.32 or 1.08) * slowMult
    if dist > 110 then
      local slitherOff = sin(fc * 0.09) * 0.28
      local desired = targetAng + slitherOff
      e.angle = (e.angle or targetAng) + wrapAngleDiff(desired - (e.angle or targetAng)) * min(1.0, 0.12 * dt60)
      e.x = e.x + cos(e.angle) * chaseSpd * dt60
      e.y = e.y + sin(e.angle) * chaseSpd * dt60
      updateFacingHysteresis(e, targetAng, 0.26)
    else
      local orbitDir = (e.orbitDir == -1) and -1 or 1
      local orbitProx = clamp01((110 - dist) / 55)
      local orbitAngle = 1.15 + orbitProx * 0.55
      local desired = targetAng + orbitDir * orbitAngle + sin(fc * 0.11) * 0.14
      e.angle = (e.angle or targetAng) + wrapAngleDiff(desired - (e.angle or targetAng)) * min(1.0, 0.16 * dt60)
      local orbitSpd = chaseSpd * 0.88
      e.x = e.x + cos(e.angle) * orbitSpd * dt60
      e.y = e.y + sin(e.angle) * orbitSpd * dt60
      updateFacingHysteresis(e, e.angle, 0.26)
    end
    e.jawOpen = isP2 and (0.58 + sin(fc * 0.14) * 0.10) or (0.36 + sin(fc * 0.10) * 0.08)
    solveCrawlChain(e, dt60, 20, 0.24, 0.16, fc)

    -- Subtle continuous Phase 2 venom drip while patrolling (low particle budget)
    if isP2 and not e.isSubmerged then
      e.bileDripAcc = (e.bileDripAcc or 0) + dt60
      if e.bileDripAcc >= 18 then
        e.bileDripAcc = e.bileDripAcc - 18
        if world and world.particles and #world.particles < 160 and combat and combat.addHitParticles then
          local s1 = e.segments and e.segments[1]
          local dxM = ((s1 and s1.sx) or e.x) + cos(e.angle or 0) * 18
          local dyM = ((s1 and s1.sy) or e.y) + sin(e.angle or 0) * 18 + 6
          combat.addHitParticles(world, dxM, dyM, "#44f05c", 1)
        end
      end
    end

    e.skillCooldown = (e.skillCooldown or 40) - dt60
    if e.skillCooldown <= 0 and not stealthed then
      local sk = nil
      local cMode = nil
      if e.comboNext and (e.comboChainCount or 0) < 1 then
        sk = e.comboNext
        cMode = e.comboMode
        e.comboNext = nil
        e.comboMode = nil
        e.comboChainCount = (e.comboChainCount or 0) + 1
      else
        e.comboNext = nil
        e.comboMode = nil
        sk = selectNextSkill(e, dist, world, player)
      end
      startAttack(world, player, e, sk, bossHazards, audioMod, cMode)
    end
  end

  if e.segments and #e.segments >= SEG_COUNT then
    renderer.updateSegFlipFades(e, e.segments, (e.facing == -1) and -1 or 1, e.actionState, dt60, (e.isSubmerged == true) or wasSubmerged)
    e._segFlipLastFc = fc
  end

  -- Sync crater dynamic apertures against updated segments with zero 1-frame lag
  updateCraters(e, dt60)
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
  assert(cfg.bossId == 5 and cfg.hp == 46500 and cfg.radius == 44 and cfg.speed == 1.65 and cfg.damage == 51 and cfg.xp == 850 and cfg.knockbackMult == 0.05, "CONFIG mismatch")

  -- 2. Spawn + 540f SPAWN_INTRO (180f Act 0 approach + 360f Acts 1..4) -> CHASE via updateSpawnIntro (0.15x world slow-mo)
  local w = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
  playerMod.reset("KNIGHT")
  local p = playerMod.player
  p.x, p.y = 0, 0
  p.iFrames = 999999; p.bossIFrames = 999999
  local b = spawner.spawnBoss(w, p, 5, nil, mockCam, combat)
  assert(b and b.bossId == 5 and b.actionState == "SPAWN_INTRO", "Apophis must start in SPAWN_INTRO")
  assert(b.introDuration == intro.INTRO_DURATION and b.introApproachDuration == intro.APPROACH_DURATION and b.segments and #b.segments == 16, "16 segments + 540f intro (180f approach + 360f classic)")
  local startDist = sqrt((b.introStartX - p.x)^2 + (b.introStartY - p.y)^2)
  local breachDist = sqrt((b.introBreachX - p.x)^2 + (b.introBreachY - p.y)^2)
  assert(abs(startDist - 950) <= 1.0, string.format("Apophis introStart dist expected ~950, got %.2f", startDist))
  assert(abs(breachDist - 380) <= 1.0, string.format("Apophis introBreach dist expected ~380, got %.2f", breachDist))
  assert(b.bodyHitNodes and #b.bodyHitNodes == #BODY_NODE_SEGS, tostring(#BODY_NODE_SEGS) .. " bodyHitNodes required")
  for i = 1, #BODY_NODE_SEGS do assert(b.bodyHitNodes[i].id == b.id and b.bodyHitNodes[i].isBossBodyNode == true, "body node id mismatch") end

  local hudCheckMod = require("src.ui.hud")
  w.bossMode = true
  local introAudioLog = {}
  local introAudioSpy = {
    play = function(name, vol, opts)
      introAudioLog[#introAudioLog + 1] = { name = name, vol = vol or 1.0, pitch = (opts and opts.pitch) or 1.0 }
    end,
  }
  local startFrame = w.frameCount or 0
  local sawAct0Sub, sawAct1Sub, sawAct2Surf, sawAct3Surf, sawAct4Surf = false, false, false, false, false
  for f = 1, 545 do
    if b.actionState ~= "SPAWN_INTRO" then break end
    bossPhaseCinematic.updateSpawnIntro(w, p, mockCam, 1.0, introAudioSpy, f)
    if b.actionState == "SPAWN_INTRO" then
      local actIdx, classicP = intro.getBossActInfo(b)
      assert(b.isSubmerged == (actIdx <= 1),
        string.format("SPAWN_INTRO act %d must have isSubmerged=%s (got %s, classicP=%.3f)", actIdx, tostring(actIdx <= 1), tostring(b.isSubmerged), classicP))
      assert(hudCheckMod.shouldShowBossBar(w) == (actIdx >= 1),
        string.format("HUD boss bar visibility mismatch in act %d", actIdx))
      if actIdx == 0 then sawAct0Sub = true
      elseif actIdx == 1 then sawAct1Sub = true
      elseif actIdx == 2 then sawAct2Surf = true
      elseif actIdx == 3 then sawAct3Surf = true
      elseif actIdx == 4 then sawAct4Surf = true end
    end
  end
  assert(hudCheckMod.shouldShowBossBar({ bossMode = true, currentBoss = { bossId = 5, actionState = "SPAWN_INTRO", introDuration = 360, introTimer = 300, dead = false } }) == true,
    "legacy 360f Apophis mock must keep boss bar visible")
  assert(sawAct0Sub and sawAct1Sub and sawAct2Surf and sawAct3Surf and sawAct4Surf,
    string.format("SPAWN_INTRO must traverse all 5 acts (0=%s 1=%s 2=%s 3=%s 4=%s)", tostring(sawAct0Sub), tostring(sawAct1Sub), tostring(sawAct2Surf), tostring(sawAct3Surf), tostring(sawAct4Surf)))
  assert(b.actionState == "CHASE" and b.isTargetable == true and not b.isSubmerged, "intro must transition cleanly to CHASE")
  assert((w.frameCount or 0) - startFrame < 95, "world frameCount must run at 0.15x slow-mo during intro")
  local sawSnap, sawCrit = false, false
  local rumbles = {}
  for i = 1, #introAudioLog do
    local entry = introAudioLog[i]
    if entry.name == "worm_bite_snap" then sawSnap = true end
    if entry.name == "crit" then sawCrit = true end
    if entry.name == "worm_burrow_rumble" then rumbles[#rumbles + 1] = entry end
  end
  assert(#rumbles >= 4, "expected >=4 escalating worm_burrow_rumble cues (3 approach + Act 1), got " .. tostring(#rumbles))
  assert(rumbles[1].vol < rumbles[2].vol and rumbles[2].vol < rumbles[3].vol and rumbles[3].vol < rumbles[4].vol,
    "worm_burrow_rumble volumes must escalate monotonically into Act 1")
  assert(rumbles[1].pitch < rumbles[2].pitch and rumbles[2].pitch < rumbles[3].pitch and rumbles[3].pitch < rumbles[4].pitch,
    "worm_burrow_rumble pitches must escalate monotonically into Act 1")
  assert(sawSnap == true and sawCrit == false, "SPAWN_INTRO Act 4 end must play worm_bite_snap (not crit)")
  assert(not hasNaN(b), "no NaNs after intro")

  -- 2A. Camera pan-out offscreen verification across 8 angles x Desktop (1280x720) & Mobile (390x844)
  do
    local realCam = require("src.core.camera")
    local prevW, prevH = realCam.viewW, realCam.viewH
    local prevX, prevY = realCam.x, realCam.y
    local prevBase, prevZoom = realCam.baseZoom, realCam.zoom
    local prevMult = realCam.combatZoomMult
    local prevMI = realCam.matchIntro.active
    local prevIsC, prevRet, prevLb = realCam.cinematic.isCinematic, realCam.cinematic.returningToPlayer, realCam.cinematic.letterboxProgress
    local prevPanX, prevPanY, prevBz = realCam.cinematic.panX, realCam.cinematic.panY, realCam.cinematic.bossZoom
    realCam.matchIntro.active = false
    for _, dims in ipairs({ { 1280, 720, "Desktop" }, { 390, 844, "Mobile" } }) do
      local vw, vh, label = dims[1], dims[2], dims[3]
      for k = 0, 7 do
        local ang = k * (TAU / 8)
        local testBoss = {
          bossId = 5, actionState = "SPAWN_INTRO",
          introDuration = intro.INTRO_DURATION,
          introApproachDuration = intro.APPROACH_DURATION,
          introTimer = intro.INTRO_DURATION,
          introPlayerX = 0, introPlayerY = 0,
          introBreachX = cos(ang) * 380, introBreachY = sin(ang) * 380,
          introStartX = cos(ang) * 950, introStartY = sin(ang) * 950,
          x = cos(ang) * 950, y = sin(ang) * 950,
          facing = (cos(ang) >= 0) and -1 or 1,
        }
        local cw = { currentBoss = testBoss, phaseCinematic = nil }
        local tp = { x = 0, y = 0 }
        realCam.updateDimensions(vw, vh)
        realCam.resetZoom()
        realCam.cinematic.isCinematic = false
        realCam.cinematic.returningToPlayer = false
        realCam.followTarget(0, 0)
        for f = 1, 78 do
          testBoss.introTimer = intro.INTRO_DURATION - f
          local _, _, ap = intro.getBossActInfo(testBoss)
          if ap >= intro.TRAVEL_START then
            testBoss.x, testBoss.y = intro.getApproachPos(testBoss, ap)
          end
          realCam.updateBossChoreography(1.0, cw, tp, nil)
        end
        local left, right = realCam.x, realCam.x + realCam.camViewW
        local top, bot = realCam.y, realCam.y + realCam.camViewH
        local margin = max(left - tp.x, tp.x - right, top - tp.y, tp.y - bot)
        assert(margin >= 140, string.format("%s ang=%.2f f=78 player margin %.1f < 140px", label, ang, margin))
      end
    end
    realCam.viewW, realCam.viewH = prevW, prevH
    realCam.x, realCam.y = prevX, prevY
    realCam.baseZoom = prevBase; realCam.combatZoomMult = prevMult
    realCam.setZoom(prevZoom)
    realCam.matchIntro.active = prevMI
    realCam.cinematic.isCinematic = prevIsC; realCam.cinematic.returningToPlayer = prevRet; realCam.cinematic.letterboxProgress = prevLb
    realCam.cinematic.panX, realCam.cinematic.panY, realCam.cinematic.bossZoom = prevPanX, prevPanY, prevBz
  end

  -- 2B. Continuity assertions for SPAWN_INTRO -> CHASE & AMBUSH_BREACH -> RECOVERY (facing 1 & -1)
  do
    local tmpSegs = {}
    for i = 1, SEG_COUNT do
      tmpSegs[i] = { x = 0, y = 0, z = 0, angle = 0, radius = SEG_RADII[i] or 16, spacing = SEG_SPACINGS[i] or 18, submerged = false, sx = 0, sy = 0, tx = 1, ty = 0, nx = 0, ny = 1, segDist = 18, depth = 0 }
    end
    for _, fSign in ipairs({ 1, -1 }) do
      local wC = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
      playerMod.reset("KNIGHT")
      local pC = playerMod.player
      pC.x, pC.y = 220 * fSign, 0; pC.iFrames = 999999; pC.bossIFrames = 999999
      local bC = spawner.spawnBoss(wC, pC, 5, nil, mockCam, combat)
      bC.x, bC.y, bC.facing = 0, 0, fSign
      M.init(bC, wC)
      bC.introAnimFrame = 45
      for f = 1, M.CONFIG.introDuration - 1 do
        bC.introAnimFrame = bC.introAnimFrame + 1
        wC.frameCount = (wC.frameCount or 0) + 0.15
        M.update(wC, pC, bC, 1.0, combat, bossHazards, nil, mockCam)
      end
      assert(bC.actionState == "SPAWN_INTRO", "Expected SPAWN_INTRO at f=" .. tostring(M.CONFIG.introDuration - 1))
      local _, pLast = intro.getBossActInfo(bC)
      intro.copyPoseAtProgress(tmpSegs, bC, pLast, bC.introAnimFrame)
      local sx0, sy0 = tmpSegs[1].sx, tmpSegs[1].sy
      bC.introAnimFrame = bC.introAnimFrame + 1
      wC.frameCount = (wC.frameCount or 0) + 0.15
      M.update(wC, pC, bC, 1.0, combat, bossHazards, nil, mockCam)
      assert(bC.actionState == "CHASE" and bC.craterA.open == 0 and bC.craterB.open == 0, "Expected clean CHASE at f=" .. tostring(M.CONFIG.introDuration))
      assert(bC.prevHeadX == bC.x and bC.prevHeadY == bC.y, "prevHeadX/Y must match head after SPAWN_INTRO")
      local j0 = sqrt((bC.segments[1].sx - sx0)^2 + (bC.segments[1].sy - sy0)^2)
      assert(j0 <= 6.0, string.format("SPAWN_INTRO->CHASE head jump %.2f > 6.0 (facing=%d)", j0, fSign))
      local prevSX, prevSY = bC.segments[1].sx, bC.segments[1].sy
      for k = 1, 2 do
        wC.frameCount = (wC.frameCount or 0) + 1
        M.update(wC, pC, bC, 1.0, combat, bossHazards, nil, mockCam)
        local jk = sqrt((bC.segments[1].sx - prevSX)^2 + (bC.segments[1].sy - prevSY)^2)
        assert(jk <= 8.0 and not hasNaN(bC), string.format("CHASE f+%d head jump %.2f > 8.0 (facing=%d)", k, jk, fSign))
        prevSX, prevSY = bC.segments[1].sx, bC.segments[1].sy
      end

      -- AMBUSH_BREACH -> RECOVERY continuity
      bC.phase = 1; bC.hasTransitionedP2 = false; bC.actionState = "BREACH_WINDUP"
      bC.actionTimer = 1; bC.maxActionTimer = 46; bC.breachX = 0; bC.breachY = 10
      bC.breachRadius = 86; bC.breachChainsLeft = 1; bC.breachLocked = true
      bC.isSubmerged = true; bC.isTargetable = false; bC.skillCooldown = 9999
      pC.x, pC.y = 220 * fSign, 20
      wC.frameCount = (wC.frameCount or 0) + 1
      M.update(wC, pC, bC, 1.0, combat, bossHazards, nil, mockCam)
      assert(bC.actionState == "AMBUSH_BREACH", "Expected AMBUSH_BREACH start")
      for f = 1, 49 do
        wC.frameCount = (wC.frameCount or 0) + 1
        M.update(wC, pC, bC, 1.0, combat, bossHazards, nil, mockCam)
        if f == 30 then assert(bC.craterA.targetOpen == 0.0, "craterA must start closing at elapsed=30") end
      end
      local preBSX, preBSY = bC.segments[1].sx, bC.segments[1].sy
      wC.frameCount = (wC.frameCount or 0) + 1
      M.update(wC, pC, bC, 1.0, combat, bossHazards, nil, mockCam)
      assert(bC.actionState == "RECOVERY", "Expected RECOVERY after AMBUSH_BREACH f50")
      local jB0 = sqrt((bC.segments[1].sx - preBSX)^2 + (bC.segments[1].sy - preBSY)^2)
      assert(jB0 <= 8.0 and abs((bC.segments[1].z or 0) - 20) <= 2.5,
        string.format("AMBUSH_BREACH->RECOVERY jump %.2f z=%.2f (facing=%d)", jB0, bC.segments[1].z or 0, fSign))
      prevSX, prevSY = bC.segments[1].sx, bC.segments[1].sy
      for k = 1, 2 do
        wC.frameCount = (wC.frameCount or 0) + 1
        M.update(wC, pC, bC, 1.0, combat, bossHazards, nil, mockCam)
        local jk = sqrt((bC.segments[1].sx - prevSX)^2 + (bC.segments[1].sy - prevSY)^2)
        assert(jk <= 8.0 and abs((bC.segments[1].z or 0) - 20) <= 2.5 and not hasNaN(bC),
          string.format("RECOVERY f+%d jump %.2f z=%.2f (facing=%d)", k, jk, bC.segments[1].z or 0, fSign))
        prevSX, prevSY = bC.segments[1].sx, bC.segments[1].sy
      end
      M.cleanupEntities(wC, bC, combat)
    end
  end

  -- 3. Strict Damage Deduplication across head + all 4 bodyHitNodes
  local function resetCluster()
    b.hp = 46500; b.maxHp = 46500; b.hitFlash = 0; b.axeHitCd = 0; b.orbitalHitCd = 0
    b.acidStacks = 0; b.acidStackTimer = 0; b.acidBurnTimer = 0; b.fireBurnTimer = 0
    b.damageMitigation = 0; b.damageTakenMult = 1.0; b.isExposed = false
    b.isTargetable = true; b.isSubmerged = false; b.actionState = "CHASE"
    b.quicksandMaw = nil; b.desertCataclysm = nil; b.isCataclysmActive = false
    b.speed = M.CONFIG.speed; b.slowTimer = 0; b.cataclysmBoltTimer = 0; b.outcropBurstTimer = 0
    b.comboNext = nil; b.comboMode = nil; b.comboChainCount = 0; b.comboBileFan = false; b.quicksandShort = false
    b.lastSeenPlayerX = 0; b.lastSeenPlayerY = 0
    clearActiveEggs(w, b, combat); clearOutcrops(w, b, combat)
    clearDelayedActions(b); clearCrestTrail(b)
    if b.craterA then b.craterA.open = 0; b.craterA.targetOpen = 0 end
    if b.craterB then b.craterB.open = 0; b.craterB.targetOpen = 0 end
    b.x, b.y = 0, 0
    for i = 1, SEG_COUNT do b.segments[i].x = 0; b.segments[i].y = 0; b.segments[i].z = 0; b.segments[i].submerged = false end
    syncBodyHitNodes(b)
    w.grid:rebuild(w.enemies)
    p.x, p.y = 0, 0; p.dashDuration = 0; p.ignisDashDuration = 0; p.invisTimer = 0
    p.critChance = 0; p.nonCritDamageMult = 1.0; p.damage = 100
    p.axeCount = 0; p.orbitals = 0; p.auraLvl = 0; p.evolvedAxe = false; p.evolvedAura = false; p.evolvedOrbitals = false
    p.weapons = {}
    w.bullets = {}; w.acidPuddles = {}; w.damageTexts = {}; w.particles = {}
    w.bossTelegraphs = {}; w.bossShockwaves = {}; w.bossProjectiles = {}
  end

  -- 3A. STAFF (pierce 5)
  resetCluster()
  w.bullets = { { type = "STAFF", x = 0, y = 0, vx = 0, vy = 0, radius = 14, damage = 100, pierce = 5, hitIds = {}, life = 10 } }
  projectiles.update(w, p, 1.0, combat, nil, nil, mockCam)
  assert(46500 - b.hp == 100, "STAFF must hit Apophis once (got " .. tostring(46500 - b.hp) .. ")")

  -- 3B. SWORD (pierce 4)
  resetCluster()
  w.bullets = { { type = "SWORD", x = 0, y = 0, vx = 0, vy = 0, radius = 14, damage = 100, pierce = 4, hitIds = {}, life = 10 } }
  projectiles.update(w, p, 1.0, combat, nil, nil, mockCam)
  assert(46500 - b.hp == 100, "SWORD must hit Apophis once (got " .. tostring(46500 - b.hp) .. ")")

  -- 3C. HAMMER (AoE, no erroneous 2x sub-target bonus!)
  resetCluster()
  p.damage = 100; p.weapons = { { type = "HAMMER", cooldown = 10, timer = 10, damageMult = 1.0, count = 1 } }
  weapons.fireWeapons(w, p, playerMod, 1.0, nil, mockCam, combat, nil, nil)
  -- At (0,0) with slamDist=42 and radius=76: dist=42 > 34.2 (sweetSpot=1.0), bossAdr=1.25 -> 100 * 2.0 * 1.25 = 250 (NOT 500!)
  local hammerLoss = 46500 - b.hp
  assert(hammerLoss == 250, "HAMMER must hit once without subtarget 2x bonus (got " .. tostring(hammerLoss) .. ")")

  -- 3D. AXE
  resetCluster()
  p.x, p.y = -48, 0; p.axeCount = 1; p.axeRadius = 56; p.axeAngle = 0; p.axeDamageMult = 1.0; p.axeDrawTimer = 0
  weapons.updateSpinningAxes(w, p, 1.0, nil, combat, nil)
  local axeLoss = 46500 - b.hp
  assert(axeLoss > 0 and axeLoss <= 160, "AXE must hit once (got " .. tostring(axeLoss) .. ")")

  -- 3E. POTION shatter + puddle (shatter applies 1 acidStack (+6%) before damage -> 106, NOT 530!)
  resetCluster()
  w.bullets = { { type = "POTION", x = 0, y = 0, vx = 0, vy = 0, targetX = 0, targetY = 0, radius = 8, damage = 100, puddleRadius = 50, puddleDuration = 120, life = 0 } }
  projectiles.update(w, p, 1.0, combat, nil, nil, mockCam)
  assert(46500 - b.hp == 106, "POTION shatter must hit once with 1 acid stack (got " .. tostring(46500 - b.hp) .. ")")
  local hpAfterShatter = b.hp
  w.acidPuddles[1].tickTimer = 20
  persistentAreas.update(w, p, 0.1, combat, nil, nil, mockCam)
  local pudLoss = hpAfterShatter - b.hp
  assert(pudLoss > 0 and pudLoss < 40, "POTION puddle tick must hit once (got " .. tostring(pudLoss) .. ")")

  -- 3F. AURA
  resetCluster()
  p.auraLvl = 1; p.auraTimer = 26
  weapons.updateAuraAndOrbitals(w, p, 0.1, nil, combat, nil)
  assert(46500 - b.hp == 45, "AURA must hit once (got " .. tostring(46500 - b.hp) .. ")")

  -- 3G. ORBITAL
  resetCluster()
  p.orbitals = 1; p.orbitalAngle = 0; p.orbitalRadius = 10; p.orbitalDamageMult = 1.0
  weapons.updateAuraAndOrbitals(w, p, 0.1, nil, combat, nil)
  assert(46500 - b.hp == 145, "ORBITAL must hit once (got " .. tostring(46500 - b.hp) .. ")")

  -- 3H. Exposed +35% via bodyHitNode & Fase 16 exhausted posture + steam particles
  resetCluster()
  enterStateStaggered(b, 60)
  combat.applyEnemyDamage(w, p, b.bodyHitNodes[2], 100, 0, 1, 0, false, nil, "TEST")
  assert(46500 - b.hp == 135, "STAGGERED_EXPOSED +35% must work via bodyHitNode (got " .. tostring(46500 - b.hp) .. ")")
  w.particles = {}
  for _ = 1, 12 do
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
  end
  assert(b.jawOpen >= 0.12 and b.jawOpen <= 0.24, "STAGGERED_EXPOSED jawOpen must relax in [0.12,0.24] (got " .. tostring(b.jawOpen) .. ")")
  assert((b.hoodFlare or 1.0) <= 0.92, "STAGGERED_EXPOSED hoodFlare must stay retracted <= 0.92 (got " .. tostring(b.hoodFlare) .. ")")
  assert(b.segments[1].z <= 10.5, "STAGGERED_EXPOSED headZ must slump <= 10.5 (got " .. tostring(b.segments[1].z) .. ")")
  assert(#w.particles >= 1, "STAGGERED_EXPOSED must emit steam/dust particles from cracked armor")

  -- 3I. Solid body collision + anti-tunneling + full 6-hit Sir Roland ULT on center (seg 7) and tail (seg 15)
  do
    local physMod = require("src.systems.physics")
    local zeroIn = { x = 0, y = 0 }

    local function setupRolandBodyTest(segIdx, startOffY, dt60, frames, stateOverride)
      resetCluster()
      b.facing = 1
      b.x, b.y = 0, 0
      b.actionState = stateOverride or "CHASE"
      b.isSubmerged = false
      b.isTargetable = true
      M.seedBodyBehindHead(b, 20)
      syncBodyHitNodes(b)
      w.grid:rebuild(w.enemies)
      local seg = b.segments[segIdx]
      p.characterKey = "KNIGHT"
      p.x, p.y = seg.x, seg.y + startOffY
      p.vx, p.vy = 0, 0
      p.pushVx, p.pushVy = 0, 0
      p.lastStepX, p.lastStepY = 0, 0
      p.damage = 100
      p.critChance = 0
      p.dashDuration = 24
      p.dashVx, p.dashVy = 0, 16
      p.rolandImpactCooldown = 0
      p.rolandTrailDistance = 0
      p.invisTimer = 0
      p.isPhasing = false
      return seg
    end

    -- Case 1: Center (seg 7) at dt60=1.0 (24f) — blocked + full 6 hits (1320 dmg)
    local s7 = setupRolandBodyTest(7, -70, 1.0, 24)
    for f = 1, 24 do
      w.grid:rebuild(w.enemies)
      playerMod.update(1.0, f, zeroIn, mockCam, nil, w.bullets, w.acidPuddles, nil, w.pulseRings, "SANDWORM")
      weapons.updateUltCombatEffects(w, p, 1.0, nil, combat, nil)
      physMod.update(w, p, 1.0, combat)
      assert(p.y < s7.y, string.format("Roland ULT tunneled through Apophis center (seg 7) at f=%d (py=%.2f s7y=%.2f)", f, p.y, s7.y))
    end
    assert(46500 - b.hp == 1320, "Roland ULT on center (seg 7) must land all 6 hits=1320 dmg (got " .. tostring(46500 - b.hp) .. ")")

    -- Case 2: Tail (seg 15) at dt60=1.0 (24f) — blocked + full 6 hits (1320 dmg)
    local s15 = setupRolandBodyTest(15, -60, 1.0, 24)
    for f = 1, 24 do
      w.grid:rebuild(w.enemies)
      playerMod.update(1.0, f, zeroIn, mockCam, nil, w.bullets, w.acidPuddles, nil, w.pulseRings, "SANDWORM")
      weapons.updateUltCombatEffects(w, p, 1.0, nil, combat, nil)
      physMod.update(w, p, 1.0, combat)
      assert(p.y < s15.y, string.format("Roland ULT tunneled through Apophis tail (seg 15) at f=%d (py=%.2f s15y=%.2f)", f, p.y, s15.y))
    end
    assert(46500 - b.hp == 1320, "Roland ULT on tail (seg 15) must land all 6 hits=1320 dmg (got " .. tostring(46500 - b.hp) .. ")")

    -- Case 3: Anti-tunneling on tail (seg 15) at dt60=2.0 (12f @ 32px/frame)
    local s15Fast = setupRolandBodyTest(15, -60, 2.0, 12)
    for f = 1, 12 do
      w.grid:rebuild(w.enemies)
      playerMod.update(2.0, f * 2, zeroIn, mockCam, nil, w.bullets, w.acidPuddles, nil, w.pulseRings, "SANDWORM")
      weapons.updateUltCombatEffects(w, p, 2.0, nil, combat, nil)
      physMod.update(w, p, 2.0, combat)
      assert(p.y < s15Fast.y, string.format("Roland ULT dt60=2.0 tunneled through tail (seg 15) at f=%d (py=%.2f s15y=%.2f)", f, p.y, s15Fast.y))
    end

    -- Case 4: Airborne DUNE_LEAP stays intangible so Roland passes cleanly beneath
    local s7Air = setupRolandBodyTest(7, -70, 1.0, 24, "DUNE_LEAP")
    for f = 1, 24 do
      w.grid:rebuild(w.enemies)
      playerMod.update(1.0, f, zeroIn, mockCam, nil, w.bullets, w.acidPuddles, nil, w.pulseRings, "SANDWORM")
      weapons.updateUltCombatEffects(w, p, 1.0, nil, combat, nil)
      physMod.update(w, p, 1.0, combat)
    end
    assert(p.y > s7Air.y, "Roland ULT must pass freely beneath airborne DUNE_LEAP (py=" .. tostring(p.y) .. " s7y=" .. tostring(s7Air.y) .. ")")

    p.dashDuration = 0; p.dashVx = 0; p.dashVy = 0; p.vx = 0; p.vy = 0
    p.lastStepX = 0; p.lastStepY = 0; p.rolandImpactCooldown = 0
    p.pushVx = 0; p.pushVy = 0; p.rolandTrailDistance = 0
  end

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
  stepFrames(195)
  assert(not hasNaN(b) and b.isSubmerged == false, "AMBUSH_BREACH P1 clean finish")

  -- Attack 2: DUNE_LEAP (P1) — verify targetable + shadow active + deduplicated airborne hit!
  resetCluster(); p.x, p.y = 280, 0
  startAttack(w, p, b, "DUNE_LEAP", bossHazards, nil)
  assert(b.activeLeapTel and b.activeLeapTel.startX == b.leapStartX and b.activeLeapTel.startY == b.leapStartY + 10,
    "DUNE_LEAP telegraph must include aligned startX/startY")
  stepFrames(14)
  assert(b.actionState == "LEAP_WINDUP" and (b.craterA.open or 0) <= 0.02 and (b.craterA.pitRx or 0) == 0 and renderer.shouldClipCraterForState(b) == false,
    "LEAP_WINDUP must keep craterA closed and unclipped")
  stepFrames(10) -- f=24, actionTimer=4: snout dive + sand trembling at takeoff
  assert(b.actionState == "LEAP_WINDUP" and (b.craterA.open or 0) == 0 and (b.craterA.pitRx or 0) == 0
    and (b.craterA.slumpRx or 0) > 10 and (b.segments[1].z or 99) < 16,
    string.format("LEAP_WINDUP f=24 must dip snout & tremble sand (open=%.2f pit=%.1f slump=%.1f z=%.1f)",
      b.craterA.open or 0, b.craterA.pitRx or 0, b.craterA.slumpRx or 0, b.segments[1].z or 99))
  stepFrames(27) -- 4 remaining windup + 23 leap (~p=0.44 mid-air)
  assert(b.actionState == "DUNE_LEAP" and b.isTargetable == true and b.craterA.targetOpen == 1.0 and (b.craterA.open or 0) >= 0.45
    and renderer.shouldClipCraterForState(b) == true, "DUNE_LEAP must open craterA at takeoff and remain targetable in midair")
  assert((b.craterB.open or 0) == 0 and (b.craterB.targetOpen or 0) == 0 and (b.craterB.pitRx or 0) == 0 and (b.craterB.slumpRx or 0) == 0,
    string.format("DUNE_LEAP mid-air p~0.45 must keep craterB 100%% closed (open=%.2f pit=%.1f slump=%.1f)",
      b.craterB.open or 0, b.craterB.pitRx or 0, b.craterB.slumpRx or 0))
  local midAirPitA = b.craterA.pitRx or 0
  assert(shadowSystem.isBossShadowActive(w) == true, "DUNE_LEAP shadow must stay active")
  local airNodeTargetable = false
  for i = 1, #b.bodyHitNodes do
    if b.bodyHitNodes[i] and b.bodyHitNodes[i].isTargetable then airNodeTargetable = true end
  end
  assert(airNodeTargetable == true, "DUNE_LEAP must expose targetable bodyHitNode in midair")
  local hpBeforeAir = b.hp
  w.grid:rebuild(w.enemies)
  w.bullets = { { type = "STAFF", x = b.x, y = b.y, vx = 0, vy = 0, radius = 24, damage = 100, pierce = 5, hitIds = {}, life = 10 } }
  projectiles.update(w, p, 1.0, combat, nil, nil, mockCam)
  assert(hpBeforeAir - b.hp == 100, "Airborne DUNE_LEAP STAFF hit must deal deduplicated 100 dmg (got " .. tostring(hpBeforeAir - b.hp) .. ")")
  b.hp = 46500; b.hitFlash = 0
  stepFrames(22) -- 23 + 22 = 45/52 (~p=0.865): head piercing craterB
  assert((b.segments[1].z or 99) <= 12 and (b.craterB.targetOpen or 0) == 1.0 and (b.craterB.open or 0) > 0.40
    and (b.craterB.pitRx or 0) > 20 and (b.craterB.burstEnergy or 0) > 0.40,
    string.format("DUNE_LEAP p~0.86 must pierce & burst craterB (z=%.1f open=%.2f pit=%.1f burst=%.2f)",
      b.segments[1].z or 99, b.craterB.open or 0, b.craterB.pitRx or 0, b.craterB.burstEnergy or 0))
  assert((b.craterA.pitRx or 0) <= midAirPitA, "DUNE_LEAP craterA must narrow/close as body exits")
  stepFrames(70)
  assert(not hasNaN(b) and b.leapLanded == true, "DUNE_LEAP P1 landed cleanly")

  -- 4-direction + diagonal adaptive 2.5D leap arc assertions
  local function leapBounds(boss)
    local minSX, maxSX, minSY, maxSY, maxZ, maxLatY = 1e9, -1e9, 1e9, -1e9, -1e9, 0
    for i = 1, SEG_COUNT do
      local s = boss.segments[i]
      if s.sx < minSX then minSX = s.sx end
      if s.sx > maxSX then maxSX = s.sx end
      if s.sy < minSY then minSY = s.sy end
      if s.sy > maxSY then maxSY = s.sy end
      if (s.z or 0) > maxZ then maxZ = s.z or 0 end
      if abs(s.y) > maxLatY then maxLatY = abs(s.y) end
    end
    return minSX, maxSX, minSY, maxSY, maxZ, maxLatY
  end
  -- +X horizontal right
  M.applyLeapArcPose(b, -150, 0, 150, 0, 0.72, 140)
  do local _, _, _, _, mz, mly = leapBounds(b); assert(not hasNaN(b) and mz >= 135 and mly <= 10 and b.facing == 1, "+X leap arc failed") end
  -- -X horizontal left
  M.applyLeapArcPose(b, 150, 0, -150, 0, 0.72, 140)
  do local _, _, _, _, mz, mly = leapBounds(b); assert(not hasNaN(b) and mz >= 135 and mly <= 10 and b.facing == -1, "-X leap arc failed") end
  -- +Y vertical downward (adaptive height + lateral C-curve + stable facing)
  b.leapCurveSide = 1
  for _, lp in ipairs({ 0.25, 0.55, 0.85 }) do
    M.applyLeapArcPose(b, 0, -120, 0, 140, lp, 140)
    assert(b.facing == 1 and not hasNaN(b), "+Y leap facing flipped at lp=" .. tostring(lp))
  end
  M.applyLeapArcPose(b, 0, -120, 0, 140, 0.76, 140)
  do
    local mnX, mxX, mnY, mxY, mz = leapBounds(b)
    assert(mz <= 92 and (mxX - mnX) >= 65 and (mxY - mnY) >= 135,
      string.format("+Y leap arc bounds invalid: mz=%.1f dx=%.1f dy=%.1f", mz, mxX - mnX, mxY - mnY))
  end
  -- -Y vertical upward (full height + lateral C-curve + stable facing)
  b.leapCurveSide = -1
  for _, lp in ipairs({ 0.25, 0.55, 0.85 }) do
    M.applyLeapArcPose(b, 0, 140, 0, -120, lp, 140)
    assert(b.facing == -1 and not hasNaN(b), "-Y leap facing flipped at lp=" .. tostring(lp))
  end
  M.applyLeapArcPose(b, 0, 140, 0, -120, 0.72, 140)
  do
    local mnX, mxX, _, _, mz = leapBounds(b)
    assert(mz >= 130 and (mxX - mnX) >= 65,
      string.format("-Y leap arc bounds invalid: mz=%.1f dx=%.1f", mz, mxX - mnX))
  end
  -- Diagonal (+X, +Y)
  M.applyLeapArcPose(b, -145, -55, 145, 95, 0.75, 140)
  do
    local _, _, _, _, mz = leapBounds(b)
    assert(not hasNaN(b) and mz > 100 and mz < 130, "Diagonal leap arc effZMax invalid: " .. tostring(mz))
  end
  b.leapCurveSide = 1

  -- 4B. Continuity assertions for DUNE_LEAP -> LEAP_EXIT -> RECOVERY across 5 directions
  do
    local leapDirs = {
      { name = "+X", sx = -150, sy = 0,   lx = 150, ly = 0   },
      { name = "-X", sx = 150,  sy = 0,   lx = -150, ly = 0  },
      { name = "+Y", sx = 0,    sy = -120, lx = 8,  ly = 140 },
      { name = "-Y", sx = 0,    sy = 140, lx = 8,   ly = -120 },
      { name = "DIAG", sx = -145, sy = -55, lx = 145, ly = 95 },
    }
    local prevBoss = w.currentBoss
    w.currentBoss = b
    w.phaseCinematic = nil
    b.phaseCinematic = nil
    for dIdx = 1, #leapDirs do
      local d = leapDirs[dIdx]
      resetCluster()
      b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false; b.cinematicCompletedPhase = 1
      b.skillCooldown = 9999
      b.leapStartX, b.leapStartY = d.sx, d.sy
      b.leapLandX, b.leapLandY = d.lx, d.ly
      local ldx = d.lx - d.sx
      b.leapCurveSide = (abs(ldx) >= 18) and ((ldx >= 0) and 1 or -1) or 1
      b.leapLanded = false; b.leapPuddleIdx = 0
      b.craterA = { x = d.sx, y = d.sy + 18, rx = 68, ry = 28, open = 1.0, targetOpen = 1.0 }
      b.craterB = { x = d.lx, y = d.ly + 18, rx = 70, ry = 29, open = 1.0, targetOpen = 1.0 }
      b.actionState = "DUNE_LEAP"
      b.actionTimer = 1; b.maxActionTimer = 52
      b.isTargetable = true; b.isSubmerged = false; b.jawOpen = 0.0
      M.applyLeapArcPose(b, d.sx, d.sy, d.lx, d.ly, lerp(0.06, 1.04, 51 / 52), 140)
      local preX, preY = b.segments[1].sx, b.segments[1].sy
      local sawClosingB = false
      local cineBlocked = false
      stepFrames(1)
      assert(b.actionState == "LEAP_EXIT" and b.actionTimer == 18 and b.isTargetable == true and not b.isSubmerged,
        "DUNE_LEAP (" .. d.name .. ") must enter LEAP_EXIT (18f targetable surfaced)")
      assert(b.craterA.targetOpen == 0.0 and b.craterB.targetOpen == 1.0,
        "LEAP_EXIT (" .. d.name .. ") must close craterA and keep craterB open at entry")
      local jEntry = sqrt((b.segments[1].sx - preX)^2 + (b.segments[1].sy - preY)^2)
      assert(jEntry <= 12.0 and not hasNaN(b),
        string.format("DUNE_LEAP->LEAP_EXIT (%s) head jump %.2f > 12.0", d.name, jEntry))
      local prevSX, prevSY = b.segments[1].sx, b.segments[1].sy
      for f = 1, 18 do
        if dIdx == 1 and f == 9 then
          local savedHp = b.hp
          b.hp = floor(b.maxHp * 0.42)
          local pcRet = bossPhaseCinematic.update(w, p, mockCam, 1.0, nil, combat, bossHazards)
          assert(pcRet == false and w.phaseCinematic == nil, "bossPhaseCinematic must not trigger during LEAP_EXIT")
          stepFrames(1)
          assert(b.actionState == "LEAP_EXIT", "apophis P2 must not trigger during LEAP_EXIT")
          b.hp = savedHp
          cineBlocked = true
        else
          stepFrames(1)
        end
        local jf = sqrt((b.segments[1].sx - prevSX)^2 + (b.segments[1].sy - prevSY)^2)
        assert(jf <= 12.0 and not hasNaN(b),
          string.format("LEAP_EXIT (%s) f=%d head jump %.2f > 12.0", d.name, f, jf))
        prevSX, prevSY = b.segments[1].sx, b.segments[1].sy
        if f >= 11 and f < 18 and b.craterB.targetOpen == 0.0 then
          sawClosingB = true
        end
      end
      assert(sawClosingB == true, "LEAP_EXIT (" .. d.name .. ") must start closing craterB at p >= 0.60")
      if dIdx == 1 then assert(cineBlocked == true, "LEAP_EXIT P2 gate check must execute") end
      assert(b.actionState == "RECOVERY" and b.actionTimer == 48,
        "LEAP_EXIT (" .. d.name .. ") must finish into RECOVERY (48f), got " .. tostring(b.actionState) .. "/" .. tostring(b.actionTimer))
      local exitDisp = sqrt((b.x - d.lx)^2 + (b.y - d.ly)^2)
      assert(abs(exitDisp - 54.0) <= 2.0,
        string.format("LEAP_EXIT (%s) displacement %.2f != ~54px", d.name, exitDisp))
      for k = 1, 4 do
        stepFrames(1)
        local jk = sqrt((b.segments[1].sx - prevSX)^2 + (b.segments[1].sy - prevSY)^2)
        assert(jk <= 12.0 and not hasNaN(b),
          string.format("RECOVERY f+%d (%s) head jump %.2f > 12.0", k, d.name, jk))
        prevSX, prevSY = b.segments[1].sx, b.segments[1].sy
      end
    end
    w.currentBoss = prevBoss
  end

  -- Attack 3: SERPENT_COIL_DASH (P1 = 2 passes, targetable @ 45% mitigation, 4 SANDSTONE_SHARD flanks/pass)
  resetCluster(); p.x, p.y = 240, 0; w.bossProjectiles = {}
  startAttack(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil)
  b.comboChainCount = 1 -- isolate single-skill test from random combo roll
  stepFrames(30)
  assert(b.actionState == "SERPENT_COIL_DASH" and b.isTargetable == true and b.damageMitigation == 0.45, "COIL_DASH targetable @ 45% mitigation")
  local coilPassAng = b.coilDashAngle or 0
  local coilPass1Seen, coilLeft1, coilRight1, coilTotal = {}, 0, 0, 0
  local sawPass2, sawPivot, prevCoilAng, maxPivotAngStep = false, false, b.angle, 0
  for _ = 1, 160 do
    local prevSt = b.actionState
    stepFrames(1)
    if b.actionState == "COIL_DASH_PIVOT" then
      if prevSt ~= "COIL_DASH_PIVOT" then
        sawPivot = true
        assert(b.actionTimer == 20, "P1 COIL_DASH_PIVOT must run 20f (got " .. tostring(b.actionTimer) .. ")")
      end
      local dAng = abs(wrapAngleDiff((b.angle or 0) - (prevCoilAng or 0)))
      if dAng > maxPivotAngStep then maxPivotAngStep = dAng end
    elseif prevSt == "COIL_DASH_PIVOT" and b.actionState == "SERPENT_COIL_DASH" then
      sawPass2 = true
      local dAng = abs(wrapAngleDiff((b.angle or 0) - (prevCoilAng or 0)))
      if dAng > maxPivotAngStep then maxPivotAngStep = dAng end
    end
    prevCoilAng = b.angle
    for i = 1, #w.bossProjectiles do
      local bp = w.bossProjectiles[i]
      if bp and bp.type == "SANDSTONE_SHARD" and not coilPass1Seen[bp] then
        coilPass1Seen[bp] = true
        coilTotal = coilTotal + 1
        if not sawPass2 then
          local cpx, cpy = -sin(coilPassAng), cos(coilPassAng)
          local side = (bp.vx or 0) * cpx + (bp.vy or 0) * cpy
          if side < 0 then coilLeft1 = coilLeft1 + 1 elseif side > 0 then coilRight1 = coilRight1 + 1 end
        end
      end
    end
    if prevSt == "SERPENT_COIL_DASH" and b.actionState == "RECOVERY" then
      break
    end
  end
  assert(sawPivot and sawPass2 and maxPivotAngStep <= 0.35,
    string.format("COIL_DASH_PIVOT must turn smoothly (saw=%s/%s maxStep=%.3f)", tostring(sawPivot), tostring(sawPass2), maxPivotAngStep))
  assert(coilLeft1 == 2 and coilRight1 == 2, "COIL_DASH pass 1 must emit 2 left + 2 right SANDSTONE_SHARD (got L=" .. tostring(coilLeft1) .. " R=" .. tostring(coilRight1) .. ")")
  assert(coilTotal == 8, "COIL_DASH P1 (2 passes) must emit 8 SANDSTONE_SHARD total (got " .. tostring(coilTotal) .. ")")
  assert(b.damageMitigation == 0 and not hasNaN(b), "COIL_DASH P1 cleans mitigation")

  -- Phase 04: Coiled-spring windup, fair aim tracking/stealth/lock, elastic release speeds & distances
  do
    -- 1. Windup durations (normal & fast_coil, F1 & F2)
    resetCluster(); b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false; b.isEnraged = false
    p.x, p.y = 240, 0; p.invisTimer = 0; p.characterKey = "KNIGHT"
    startAttack(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil)
    assert(b.actionState == "COIL_DASH_WINDUP" and b.actionTimer == 28,
      "F1 COIL_DASH_WINDUP must be 28f (got " .. tostring(b.actionTimer) .. ")")
    startAttack(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil, "fast_coil")
    assert(b.actionTimer == 20 and b.coilPassesLeft == 1,
      "F1 fast_coil windup must be 20f/1 pass (got " .. tostring(b.actionTimer) .. ")")
    b.phase = 2; b.morphProgress = 1; b.hasTransitionedP2 = true; b.isEnraged = true
    startAttack(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil)
    assert(b.actionTimer == 22, "F2 COIL_DASH_WINDUP must be 22f (got " .. tostring(b.actionTimer) .. ")")
    startAttack(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil, "fast_coil")
    assert(b.actionTimer == 16 and b.coilPassesLeft == 1,
      "F2 fast_coil windup must be 16f/1 pass (got " .. tostring(b.actionTimer) .. ")")

    -- 2. Coiled spring geometry (head retract >= 18px, headZ <= 15, jawOpen >= 0.80, hoodFlare >= 1.24, lat >= 40, tail z == 0, tension >= 0.85)
    resetCluster(); b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false; b.isEnraged = false
    b.x, b.y, b.facing = 0, 0, 1; M.seedBodyBehindHead(b, 22)
    p.x, p.y = 280, 0; p.invisTimer = 0; p.characterKey = "KNIGHT"
    startAttack(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil)
    b.comboChainCount = 1
    local startHeadX = b.x
    stepFrames(26) -- p ~ 0.93
    local maxLat = 0
    for i = 2, 13 do
      local ay = abs(b.segments[i].y)
      if ay > maxLat then maxLat = ay end
    end
    assert(startHeadX - b.segments[1].x >= 18,
      string.format("Coil windup head must retract >= 18px (got %.2f)", startHeadX - b.segments[1].x))
    assert((b.segments[1].z or 99) <= 15,
      string.format("Coil windup headZ must crouch <= 15 (got %.2f)", b.segments[1].z or 99))
    assert((b.jawOpen or 0) >= 0.80 and (b.hoodFlare or 0) >= 1.24,
      string.format("Coil windup jaw/hood invalid (jaw=%.2f hood=%.2f)", b.jawOpen or 0, b.hoodFlare or 0))
    assert(maxLat >= 40,
      string.format("Coil windup S-wave lateral amplitude must be >= 40px (got %.2f)", maxLat))
    assert((b.segments[14].z or 9) == 0 and (b.segments[15].z or 9) == 0 and (b.segments[16].z or 9) == 0,
      "Coil windup segments 14..16 must anchor at z=0")
    assert((b.coilTension or 0) >= 0.85,
      string.format("Coil windup coilTension must be >= 0.85 (got %.2f)", b.coilTension or 0))
    assert(b.activeCoilTel == nil or b.activeCoilTel.locked == true, "SAND_COIL_LANE must lock after p>=0.55")

    -- 3. Fair turn limit (p < 0.55), Kael invisibility respect, and hard lock (p >= 0.55)
    resetCluster(); b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false; b.isEnraged = false
    b.x, b.y, b.facing = 0, 0, 1; M.seedBodyBehindHead(b, 22)
    p.x, p.y = 240, 0; p.invisTimer = 0; p.characterKey = "KNIGHT"
    startAttack(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil)
    p.x, p.y = 0, 240 -- 90 deg perpendicular move
    stepFrames(4)
    assert((b.coilDashAngle or 0) > 0.15 and (b.coilDashAngle or 0) < 0.35,
      string.format("Windup p<0.55 must track with limited turn rate (ang=%.3f)", b.coilDashAngle or 0))
    local preStealthAng = b.coilDashAngle
    p.characterKey = "ROGUE"; p.invisTimer = 60
    stepFrames(4)
    assert(abs(wrapAngleDiff((b.coilDashAngle or 0) - preStealthAng)) < 1e-4,
      "Windup must stop tracking while Kael is invisible")
    p.invisTimer = 0; p.characterKey = "KNIGHT"
    stepFrames(10) -- now past p >= 0.55
    local lockedAng = b.coilDashAngle
    p.x, p.y = -240, -240
    stepFrames(6)
    assert(abs(wrapAngleDiff((b.coilDashAngle or 0) - lockedAng)) < 1e-4,
      "Windup p>=0.55 must hard-lock coilDashAngle")

    -- 4. Elastic release profile (start speed > end speed) and net dash distance (F1: 300..385, F2: 320..400)
    local function measureCoilDash(ph)
      resetCluster(); b.phase = ph; b.morphProgress = (ph == 2) and 1 or 0
      b.hasTransitionedP2 = (ph == 2); b.isEnraged = (ph == 2)
      b.speed = (ph == 2) and (M.CONFIG.speed * 1.24) or M.CONFIG.speed
      b.x, b.y, b.facing = 0, 0, 1; M.seedBodyBehindHead(b, 22)
      p.x, p.y = 260, 0; p.invisTimer = 0; p.characterKey = "KNIGHT"
      startAttack(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil, "fast_coil")
      b.comboChainCount = 1
      local wDur = b.actionTimer
      stepFrames(wDur)
      assert(b.actionState == "SERPENT_COIL_DASH", "fast_coil must enter SERPENT_COIL_DASH after windup")
      local sx0, sy0 = b.x, b.y
      local dFirst, dLast = 0, 0
      local dashDur = b.actionTimer
      for k = 1, dashDur do
        local px, py = b.x, b.y
        stepFrames(1)
        local stp = sqrt((b.x - px)^2 + (b.y - py)^2)
        if k == 1 then dFirst = stp end
        if k == dashDur then dLast = stp end
      end
      local netDist = sqrt((b.x - sx0)^2 + (b.y - sy0)^2)
      return dFirst, dLast, netDist
    end
    local f1First, f1Last, f1Dist = measureCoilDash(1)
    local f2First, f2Last, f2Dist = measureCoilDash(2)
    assert(f1First > f1Last * 1.8 and f1Dist >= 300 and f1Dist <= 385,
      string.format("F1 elastic dash invalid (first=%.2f last=%.2f dist=%.1f)", f1First, f1Last, f1Dist))
    assert(f2First > f2Last * 1.8 and f2Dist >= 320 and f2Dist <= 400,
      string.format("F2 elastic dash invalid (first=%.2f last=%.2f dist=%.1f)", f2First, f2Last, f2Dist))
    resetCluster(); b.speed = M.CONFIG.speed
  end

  -- Fase 07: facing hysteresis deadzone & per-segment dorsal orientation on U-turn
  do
    resetCluster(); b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false
    b.facing = 1; b.actionState = "CHASE"; b.skillCooldown = 9999
    p.x, p.y = -30, 200 -- cos(ang) ~ -0.148, strictly inside ±0.26 deadzone
    stepFrames(2)
    assert(b.facing == 1, "Facing hysteresis must retain +1 inside ±0.26 deadzone (got " .. tostring(b.facing) .. ")")
    p.x, p.y = -120, 200 -- cos(ang) ~ -0.514, outside deadzone
    stepFrames(1)
    assert(b.facing == -1, "Facing hysteresis must flip to -1 outside -0.26 (got " .. tostring(b.facing) .. ")")

    local uSegs = {}
    local uFlip = { 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1 }
    for i = 1, SEG_COUNT do
      local tx = (i <= 5) and -0.85 or ((i <= 10) and 0.05 or 0.85)
      uSegs[i] = { tx = tx, ty = 0.5 }
    end
    uFlip[7] = -1 -- vertical bend segment should retain its previous flip!
    local flOut = renderer.computeSegFlips(uSegs, -1, uFlip, "SERPENT_COIL_DASH")
    assert(flOut[1] == -1 and flOut[5] == -1 and flOut[7] == -1 and flOut[12] == 1 and flOut[16] == 1,
      "Per-segment dorsal orientation must orient head=-1, vertical=retain(-1), tail=+1")
    local flTower = renderer.computeSegFlips(uSegs, 1, uFlip, "AMBUSH_BREACH")
    assert(flTower[1] == 1 and flTower[16] == 1, "Tower poses must preserve uniform faceSign")

    -- Per-segment crossfade state machine checks
    local fEnt = {
      segFlip = { 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1 },
      segFlipFrom = { 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1 },
      segFlipProg = { 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1 },
    }
    local fSegs = {}
    for i = 1, SEG_COUNT do
      fSegs[i] = { tx = (i <= 5) and -0.85 or 0.85, ty = 0.2 }
    end
    renderer.updateSegFlipFades(fEnt, fSegs, -1, "CHASE", 1.0, false)
    assert(fEnt.segFlipFrom[1] == 1 and fEnt.segFlip[1] == -1 and fEnt.segFlipProg[1] > 0 and fEnt.segFlipProg[1] < 1,
      "Segment crossing -0.18 must start crossfade 1 -> -1")
    assert(fEnt.segFlipFrom[8] == 1 and fEnt.segFlip[8] == 1 and fEnt.segFlipProg[8] == 1.0,
      "Segment staying > 0.18 must remain settled at +1")
    for _ = 1, renderer.FLIP_FADE_DURATION do
      renderer.updateSegFlipFades(fEnt, fSegs, -1, "CHASE", 1.0, false)
    end
    assert(fEnt.segFlipProg[1] == 1.0 and fEnt.segFlipFrom[1] == -1 and fEnt.segFlip[1] == -1,
      "Segment crossfade must settle after FLIP_FADE_DURATION ticks")
    -- Continuity-preserving reversal at prog=0.4 -> mirrors to 0.6 + step
    fEnt.segFlip[2] = -1; fEnt.segFlipFrom[2] = 1; fEnt.segFlipProg[2] = 0.4
    fSegs[2].tx = 0.85
    renderer.updateSegFlipFades(fEnt, fSegs, 1, "CHASE", 1.0, false)
    local expRev = 0.6 + 1.0 / renderer.FLIP_FADE_DURATION
    assert(fEnt.segFlipFrom[2] == -1 and fEnt.segFlip[2] == 1 and abs(fEnt.segFlipProg[2] - expRev) < 1e-4,
      string.format("Mid-fade reversal must preserve continuity (got %.4f exp %.4f)", fEnt.segFlipProg[2], expRev))
    -- snapImmediate snaps all 16 segments cleanly
    renderer.updateSegFlipFades(fEnt, fSegs, -1, "CHASE", 1.0, true)
    for i = 1, SEG_COUNT do
      assert(fEnt.segFlip[i] == -1 and fEnt.segFlipFrom[i] == -1 and fEnt.segFlipProg[i] == 1.0,
        "snapImmediate must settle segment " .. tostring(i) .. " to faceSign")
    end
  end

  -- Attack 4: ACID_BILE_BARRAGE (P1 = 5 globs -> bile puddles, real mouth origin + ground shadow height)
  resetCluster(); b.x, b.y, b.facing = 70, -45, -1; p.x, p.y = -110, 100
  w.bossProjectiles = {}; w.acidPuddles = {}
  startAttack(w, p, b, "ACID_BILE_BARRAGE", bossHazards, nil)
  do
    local trackedBp, sawMidArc, sawLandZero = nil, false, false
    for _ = 1, 100 do
      M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
      if not trackedBp and #w.bossProjectiles >= 1 then
        trackedBp = w.bossProjectiles[1]
        local s1 = b.segments and b.segments[1]
        local aimA = b.angle or 0
        local projA = atan2(s1.ty or sin(aimA), s1.tx or cos(aimA))
        local hA = projA + wrapAngleDiff(aimA - projA) * 0.78
        local expMouthY = (s1.sy or ((s1.y or b.y) - (s1.z or 0))) + sin(hA) * 26
        assert((trackedBp.startZ or 0) > 40 and (trackedBp.arcZ or 0) >= 40,
          string.format("BILE_LOB must spawn elevated from mouth (startZ=%.2f arcZ=%.2f)", trackedBp.startZ or -1, trackedBp.arcZ or -1))
        assert(abs(trackedBp.startY - (b.y + sin(aimA) * 24)) < 4.0,
          string.format("BILE_LOB startY must stay on ground plane (startY=%.2f exp=%.2f)", trackedBp.startY or 0, b.y + sin(aimA) * 24))
        assert(abs((trackedBp.startY - trackedBp.startZ) - expMouthY) <= 2.0,
          string.format("BILE_LOB spawn screen Y must match mouthY (got=%.2f exp=%.2f)", trackedBp.startY - trackedBp.startZ, expMouthY))
      end
      bossHazards.update(w, p, 1.0, combat, nil, mockCam)
      if trackedBp then
        local u = 1 - (trackedBp.life or 0) / max(1, trackedBp.maxLife or 40)
        if not sawMidArc and u >= 0.48 and u <= 0.52 then
          sawMidArc = true
          local minY, maxY = min(trackedBp.startY, trackedBp.targetY), max(trackedBp.startY, trackedBp.targetY)
          assert(trackedBp.y >= minY and trackedBp.y <= maxY and trackedBp.arcZ > 80,
            string.format("BILE_LOB mid-flight invalid (y=%.2f arcZ=%.2f)", trackedBp.y or 0, trackedBp.arcZ or 0))
        end
        if (trackedBp.life or 0) <= 0 and (trackedBp.arcZ or 0) < 1.0 then
          sawLandZero = true
        end
      end
    end
    assert(trackedBp ~= nil and sawMidArc and sawLandZero,
      string.format("BILE_LOB trajectory checks incomplete (bp=%s mid=%s land=%s)", tostring(trackedBp ~= nil), tostring(sawMidArc), tostring(sawLandZero)))
  end
  assert(b.bileFired == 5, "ACID_BILE_BARRAGE P1 must fire 5 globs (got " .. tostring(b.bileFired) .. ")")
  local hasBilePuddle = false
  for i = 1, #w.acidPuddles do if w.acidPuddles[i].isApophisBile then hasBilePuddle = true end end
  assert(hasBilePuddle, "BILE_LOB must create isApophisBile puddle")

  -- Phase 2 Transition (<50% HP) gated through bossPhaseCinematic (Ecdise Profana)
  assert(bossPhaseCinematic.hasSequence and bossPhaseCinematic.hasSequence(5) == true, "bossPhaseCinematic.hasSequence(5) must be true")
  mockCam.cinematic = { isCinematic = false, returningToPlayer = false, letterboxProgress = 0 }
  mockCam.setZoom = function(z) mockCam.zoom = z end
  mockCam.resetZoom = function() mockCam.zoom = mockCam.baseZoom or 1.0 end

  resetCluster(); b.hp = floor(b.maxHp * 0.42); b.hasTransitionedP2 = false; b.phase = 1; b.morphProgress = 0; b.cinematicCompletedPhase = 1
  w.currentBoss = b; w.bossMode = true; w.phaseCinematic = nil; b.phaseCinematic = nil
  -- Must NOT trigger phaseCinematic while submerged
  b.isSubmerged = true
  assert(bossPhaseCinematic.update(w, p, mockCam, 1.0, nil, combat, bossHazards) == false and w.phaseCinematic == nil,
    "phaseCinematic must not start while Apophis is submerged")
  -- Must wait in P1 while surfaced until cinematicCompletedPhase >= 2
  b.isSubmerged = false
  stepFrames(5)
  assert(b.phase == 1 and b.hasTransitionedP2 == false, "Apophis P2 must wait for bossPhaseCinematic completion")
  -- Run full Ecdise Profana slow-mo cinematic (~165f)
  w.bossShockwaves = {}
  assert(bossPhaseCinematic.update(w, p, mockCam, 1.0, nil, combat, bossHazards) == true and w.phaseCinematic ~= nil,
    "bossPhaseCinematic must start for surfaced Apophis <50% HP")
  local sawMidMorph = false
  local prevHeadX, prevHeadY = b.x, b.y
  local cineFrame = 0
  local lg = love.graphics
  local prevC = lg.getCanvas()
  local cineC = lg.newCanvas(320, 240, { msaa = 0, dpiscale = 1 })
  local cineDrawOk, cineDrawErr = pcall(function()
    for cf = 1, 180 do
      cineFrame = cf
      local pcAct = bossPhaseCinematic.update(w, p, mockCam, 1.0, nil, combat, bossHazards)
      if (b.transformationProgress or 0) > 0.2 and (b.transformationProgress or 0) < 0.9
        and (b.morphProgress or 0) > 0.2 and (b.morphProgress or 0) < 0.9 then
        sawMidMorph = true
      end
      if cf == 25 then
        assert((b.segments[1].z or 0) > 12, "Ecdise cine f=25 must start rearing (z=" .. tostring(b.segments[1].z) .. ")")
        lg.setCanvas({ cineC, stencil = true }); lg.clear(0, 0, 0, 1)
        bossPhaseCinematic.draw(w, mockCam, nil, 320, 240)
      elseif cf == 80 then
        assert((b.segments[1].z or 0) > 65, "Ecdise cine f=80 must rear >65px (z=" .. tostring(b.segments[1].z) .. ")")
        assert((b.hoodFlare or 0) >= 1.15, "Ecdise cine f=80 must flare hood >=1.15 (got " .. tostring(b.hoodFlare) .. ")")
        lg.setCanvas({ cineC, stencil = true }); lg.clear(0, 0, 0, 1)
        bossPhaseCinematic.draw(w, mockCam, nil, 320, 240)
      elseif cf == 126 then
        assert((b.segments[1].z or 0) > 65, "Ecdise cine f=126 must stay reared >65px (z=" .. tostring(b.segments[1].z) .. ")")
        assert((b.hoodFlare or 0) >= 1.15, "Ecdise cine f=126 must flare hood >=1.15 (got " .. tostring(b.hoodFlare) .. ")")
        assert((b.jawOpen or 0) >= 0.90, "Ecdise cine f=126 (p>=0.75) must roar with jawOpen>=0.90 (got " .. tostring(b.jawOpen) .. ")")
        lg.setCanvas({ cineC, stencil = true }); lg.clear(0, 0, 0, 1)
        bossPhaseCinematic.draw(w, mockCam, nil, 320, 240)
      end
      prevHeadX, prevHeadY = b.x, b.y
      if not pcAct then break end
    end
  end)
  lg.setCanvas(prevC and { prevC, stencil = true } or nil)
  cineC:release()
  assert(cineDrawOk, tostring(cineDrawErr))
  assert(sawMidMorph and b.cinematicCompletedPhase == 2 and w.phaseCinematic == nil and b.phaseCinematic == nil,
    "Ecdise Profana cinematic must advance morph/transformationProgress and finalize (f=" .. tostring(cineFrame) .. ")")
  assert(b.morphProgress == 1.0 and b.transformationProgress == 1.0,
    "Ecdise Profana cinematic must finalize morphProgress and transformationProgress at 1.0")
  assert(#w.bossShockwaves == 1,
    "Ecdise Profana cinematic must emit exactly 1 climax shockwave (got " .. tostring(#w.bossShockwaves) .. ")")

  w.bossShockwaves = {}
  local p2Sfx = {}
  local p2AudioSpy = { play = function(name) p2Sfx[#p2Sfx + 1] = name end }
  local exitedToChaseAt = nil
  for pf = 1, 50 do
    M.update(w, p, b, 1.0, combat, bossHazards, p2AudioSpy, mockCam)
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    if pf == 1 then
      local jump = sqrt((b.x - prevHeadX) ^ 2 + (b.y - prevHeadY) ^ 2)
      assert(jump <= 12, string.format("Ecdise handoff head jump too large: %.2f px", jump))
      assert(b.actionState == "PHASE_TRANSITION" and b.skipMorphAnim == true
        and b.actionTimer == 18 and b.maxActionTimer == 18 and b.cataclysmCooldown == 180,
        string.format("Post-cine P2 transition mismatch (state=%s skip=%s timer=%s max=%s catCd=%s)",
          tostring(b.actionState), tostring(b.skipMorphAnim), tostring(b.actionTimer), tostring(b.maxActionTimer), tostring(b.cataclysmCooldown)))
      assert(#w.bossShockwaves == 0, "Post-cine P2 transition must NOT emit a second shockwave")
    end
    assert((b.morphProgress or 0) >= 0.99 and (b.transformationProgress or 0) >= 0.99,
      string.format("Post-cine morph reverted at frame %d (m=%.3f t=%.3f)", pf, b.morphProgress or -1, b.transformationProgress or -1))
    if pf <= 19 then
      assert(#w.bossShockwaves == 0, "Post-cine P2 transition emitted unexpected shockwave at frame " .. pf)
      for si = 1, #p2Sfx do
        assert(p2Sfx[si] ~= "shatter", "Post-cine P2 transition must NOT replay shatter SFX at frame " .. pf)
      end
    end
    if exitedToChaseAt == nil and b.actionState == "CHASE" then
      exitedToChaseAt = pf
      assert(b.skipMorphAnim == false, "skipMorphAnim must clear on exiting PHASE_TRANSITION")
    end
  end
  assert(exitedToChaseAt == 19,
    "Post-cine PHASE_TRANSITION must exit to CHASE at frame 19 (got " .. tostring(exitedToChaseAt) .. ")")
  assert(b.phase == 2 and b.hasTransitionedP2 == true and b.isEnraged == true and b.morphProgress >= 0.99, "P2 Ecdise transition failed")

  -- Fallback without cinematic (cineDone == false): full 72f morph 0 -> 1 + shockwave
  do
    local origHasSeq = bossPhaseCinematic.hasSequence
    local okFb, errFb = pcall(function()
      bossPhaseCinematic.hasSequence = function() return false end
      resetCluster()
      b.hp = floor(b.maxHp * 0.42); b.hasTransitionedP2 = false; b.phase = 1
      b.morphProgress = 0; b.transformationProgress = 0; b.cinematicCompletedPhase = 1
      b.skipMorphAnim = false; w.bossShockwaves = {}
      M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
      assert(b.actionState == "PHASE_TRANSITION" and b.skipMorphAnim == false and b.actionTimer == 72,
        "Fallback P2 transition must start 72f morph without skipMorphAnim")
      assert(#w.bossShockwaves == 1,
        "Fallback P2 transition must emit 1 shockwave (got " .. tostring(#w.bossShockwaves) .. ")")
      stepFrames(36)
      assert(b.morphProgress > 0.35 and b.morphProgress < 0.65,
        "Fallback P2 morph mid-progress out of range: " .. tostring(b.morphProgress))
      stepFrames(37)
      assert(b.actionState == "CHASE" and b.morphProgress == 1.0 and b.skipMorphAnim == false,
        "Fallback P2 transition must finish in CHASE at morphProgress=1.0")
    end)
    bossPhaseCinematic.hasSequence = origHasSeq
    assert(okFb, errFb)
  end

  -- Attack 1 P2: deterministic chain count (2 @ >=25% HP, 3 @ <25% HP), r=94px (vs 86px P1), post-lock delay, miss -> 150f STAGGERED_EXPOSED
  b.phase = 1; b.hasTransitionedP2 = false; b.actionState = "CHASE"; p.x, p.y = 220, 0; w.bossTelegraphs = {}
  startAttack(w, p, b, "AMBUSH_BREACH", bossHazards, nil)
  assert(b.breachChainsLeft == 1 and b.breachRadius == 86, "P1 AMBUSH_BREACH must have 1 chain & r=86")
  stepFrames(80)
  assert(b.breachRadius == 86, "P1 BREACH_WINDUP radius must stay 86")
  assert(b.maxActionTimer == M.CONFIG.breachWindupF1 and b.breachLockFraction == M.CONFIG.breachLockFracF1,
    "P1 BREACH_WINDUP must use breachWindupF1=55 and breachLockFracF1=0.43")
  for i = 1, #w.bossTelegraphs do
    if w.bossTelegraphs[i].type == "SAND_BOIL_BREACH" then
      assert(w.bossTelegraphs[i].radius == 86, "P1 SAND_BOIL_BREACH telegraph must have r=86")
      assert(w.bossTelegraphs[i].maxTimer == M.CONFIG.breachWindupF1 and w.bossTelegraphs[i].lockFraction == M.CONFIG.breachLockFracF1,
        "P1 SAND_BOIL_BREACH telegraph must match F1 windup & lockFraction")
    end
  end
  removeSandTelegraphs(w, b)

  b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  b.hp = floor(b.maxHp * 0.40); b.actionState = "CHASE"; p.x, p.y = 220, 0; w.bossTelegraphs = {}
  startAttack(w, p, b, "AMBUSH_BREACH", bossHazards, nil)
  assert(b.breachChainsLeft == 2 and b.breachRadius == 94, "P2 >=25% HP AMBUSH_BREACH must have 2 chains & r=94")
  stepFrames(80)
  assert(b.breachRadius == 94, "P2 BREACH_WINDUP radius must be 94")
  assert(b.maxActionTimer == M.CONFIG.breachWindupF2 and b.breachLockFraction == M.CONFIG.breachLockFracF2,
    "P2 BREACH_WINDUP must use breachWindupF2=60 and breachLockFracF2=0.40")
  for i = 1, #w.bossTelegraphs do
    if w.bossTelegraphs[i].type == "SAND_BOIL_BREACH" then
      assert(w.bossTelegraphs[i].radius == 94, "P2 SAND_BOIL_BREACH telegraph must have r=94")
      assert(w.bossTelegraphs[i].maxTimer == M.CONFIG.breachWindupF2 and w.bossTelegraphs[i].lockFraction == M.CONFIG.breachLockFracF2,
        "P2 SAND_BOIL_BREACH telegraph must match F2 windup & lockFraction")
    end
  end
  removeSandTelegraphs(w, b)

  -- Deterministic lock-frame verification (post-lock dodge focus: tracking stays 23f/19f, extra delay is after lock)
  do
    local lockCases = {
      { label = "AMBUSH_F1", ph = 1, st = "BREACH_WINDUP", dur = 55, frac = M.CONFIG.breachLockFracF1, lockFrame = 24, remAfterLock = 31 },
      { label = "AMBUSH_F2", ph = 2, st = "BREACH_WINDUP", dur = 60, frac = M.CONFIG.breachLockFracF2, lockFrame = 24, remAfterLock = 36 },
      { label = "CATACLYSM_F2", ph = 2, st = "CATACLYSM_BREACH_WINDUP", dur = 50, frac = M.CONFIG.cataclysmBreachLockFrac, lockFrame = 20, remAfterLock = 30 },
    }
    for _, lc in ipairs(lockCases) do
      resetCluster(); w.bossTelegraphs = {}
      b.phase = lc.ph; b.hasTransitionedP2 = (lc.ph == 2); b.isEnraged = (lc.ph == 2); b.morphProgress = (lc.ph == 2) and 1.0 or 0.0
      b.actionState = lc.st; b.actionTimer = lc.dur; b.maxActionTimer = lc.dur; b.breachLockFraction = lc.frac
      b.breachX, b.breachY = 0, 0; b.breachLocked = false; b.isSubmerged = true; b.isTargetable = false
      b.cataclysmCenterX, b.cataclysmCenterY, b.cataclysmRadius = 0, 0, 400
      b.activeBreachTel = bossHazards.addTelegraph(w, {
        type = "SAND_BOIL_BREACH", x = 0, y = 0, radius = (lc.ph == 2 and lc.st == "BREACH_WINDUP") and 94 or 86,
        timer = lc.dur, maxTimer = lc.dur, lockFraction = lc.frac, locked = false,
        damage = 0, boss = b, followBoss = false, isPhase2 = (lc.ph == 2), morph = b.morphProgress,
      })
      p.x, p.y = 320, 0
      stepFrames(lc.lockFrame - 1)
      assert(b.breachLocked == false and b.activeBreachTel and b.activeBreachTel.locked == false,
        lc.label .. " must still track at frame " .. tostring(lc.lockFrame - 1))
      stepFrames(1)
      assert(b.breachLocked == true and b.actionTimer == lc.remAfterLock and b.activeBreachTel and b.activeBreachTel.locked == true,
        string.format("%s must lock at frame %d with %df left (locked=%s timer=%s)",
          lc.label, lc.lockFrame, lc.remAfterLock, tostring(b.breachLocked), tostring(b.actionTimer)))
      assert(b.activeBreachTel.maxTimer == lc.dur and b.activeBreachTel.lockFraction == lc.frac,
        lc.label .. " telegraph must preserve maxTimer & lockFraction")
      removeSandTelegraphs(w, b)
    end
  end

  b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  b.hp = floor(b.maxHp * 0.20); b.actionState = "CHASE"; p.x, p.y = 220, 0
  startAttack(w, p, b, "AMBUSH_BREACH", bossHazards, nil)
  assert(b.breachChainsLeft == 3, "P2 <25% HP AMBUSH_BREACH must have 3 chains (got " .. tostring(b.breachChainsLeft) .. ")")
  b.breachChainsLeft = 1
  local sawStagger = false
  for _ = 1, 210 do
    if b.breachLocked then p.x = (b.breachX or 0) + 320; p.y = (b.breachY or 0) end
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    if b.actionState == "STAGGERED_EXPOSED" and b.isExposed == true and abs(b.damageTakenMult - 1.35) < 1e-3 then
      assert(b.actionTimer >= 149, "P2 dodged AMBUSH_BREACH stagger must be 150f (got " .. tostring(b.actionTimer) .. ")")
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
  do
    local p1, p2, p3 = w.acidPuddles[1], w.acidPuddles[2], w.acidPuddles[3]
    local variedR = (p1.radius ~= p2.radius) or (p2.radius ~= p3.radius)
    local lsx, lsy, llx, lly = b.leapStartX or 0, b.leapStartY or 0, b.leapLandX or 1, b.leapLandY or 0
    local ldx, ldy = llx - lsx, lly - lsy
    local lDist = max(1, sqrt(ldx * ldx + ldy * ldy))
    local perpX, perpY = -ldy / lDist, ldx / lDist
    local maxLat = max(
      abs((p1.x - lsx) * perpX + (p1.y - lsy) * perpY),
      abs((p2.x - lsx) * perpX + (p2.y - lsy) * perpY),
      abs((p3.x - lsx) * perpX + (p3.y - lsy) * perpY)
    )
    assert(variedR and maxLat >= 10, string.format("P2 DUNE_LEAP bile puddles must vary radius & lateral offset (variedR=%s maxLat=%.1f)", tostring(variedR), maxLat))
    assert(p1.seed ~= nil and p2.seed ~= nil and p3.seed ~= nil and p1.seed ~= p2.seed, "P2 DUNE_LEAP bile puddles must carry unique seeds")
    assert(p1.dmg == 9 and p2.dmg == 9 and p3.dmg == 9, "P2 DUNE_LEAP bile puddles must deal 9 dmg (-25%)")
  end

  -- Balance check: -25% damage sync + zero-damage heavy-knockback landing shockwaves (elliptical aspectY)
  do
    worldMod.initData()
    assert(worldMod.ENEMIES.bosses["5"].damage == 51, "enemies.json bosses[5].damage must be 51")
    local jsonMod = require("src.core.json")
    local bestList = jsonMod.decode(assert(love.filesystem.read("assets/data/bestiary.json")))
    local foundBest5 = false
    for i = 1, #bestList do
      if bestList[i].id == "BOSS_5" then
        foundBest5 = true
        assert(bestList[i].damage == 51, "bestiary.json BOSS_5.damage must be 51 (got " .. tostring(bestList[i].damage) .. ")")
      end
    end
    assert(foundBest5, "bestiary.json must contain BOSS_5")

    w.bossProjectiles = {}
    spawnBileGlob(w, bossHazards, b, 200, 0, 40, floor(51 * 0.42 + 0.5), false)
    assert(w.bossProjectiles[#w.bossProjectiles].puddleDmg == 8, "P1 BILE_LOB puddleDmg must be 8")
    spawnBileGlob(w, bossHazards, b, 200, 0, 40, floor(51 * 0.40 + 0.5), true)
    assert(w.bossProjectiles[#w.bossProjectiles].puddleDmg == 10, "P2 BILE_LOB puddleDmg must be 10")
    w.acidPuddles = {}
    b.leapStartX, b.leapStartY, b.leapLandX, b.leapLandY = 0, 0, 260, 0
    M.spillLeapBilePuddle(w, b, 1, 0.28, false, combat)
    assert(w.acidPuddles[#w.acidPuddles].dmg == 9, "DUNE_LEAP spill puddle dmg must be 9")
    M.spillLeapBilePuddle(w, b, 2, 0.50, true, combat)
    assert(w.acidPuddles[#w.acidPuddles].dmg == 10, "CATACLYSM_LEAP spill puddle dmg must be 10")

    local savedKb = p.knockbackReceived
    p.knockbackReceived = 1.0
    p.dashDuration = 0; p.ignisDashDuration = 0; p.invisTimer = 0; p.isPhasing = false
    p.iFrames = 0; p.bossIFrames = 0; p.pushVx = 0; p.pushVy = 0; p.hp = p.maxHp

    -- 1. DUNE_LEAP P1: wave has damage=0, knockback=64; hero outside crater takes 0 dmg and >=60 knockback in +X
    b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0
    b.dmg = M.CONFIG.damage
    b.actionState = "DUNE_LEAP"; b.actionTimer = 6; b.maxActionTimer = 52; b.leapLanded = false; b.leapPuddleIdx = 3
    b.leapStartX, b.leapStartY, b.leapLandX, b.leapLandY = 0, 0, 260, 0
    b.delayedActions = {}; w.bossShockwaves = {}; w.acidPuddles = {}
    p.x, p.y = 260 + 150, 0
    local maxPushX = 0
    local sawP1Wave = false
    for _ = 1, 35 do
      stepFrames(1)
      if not sawP1Wave and #w.bossShockwaves >= 1 then
        sawP1Wave = true
        assert(w.bossShockwaves[1].damage == 0 and w.bossShockwaves[1].knockback == 64,
          "DUNE_LEAP P1 shockwave must have damage=0, knockback=64")
      end
      if (p.pushVx or 0) > maxPushX then maxPushX = p.pushVx end
    end
    assert(sawP1Wave and p.hp == p.maxHp and maxPushX >= 60,
      string.format("DUNE_LEAP P1 wave check failed (saw=%s hp=%d/%d pushX=%.2f)", tostring(sawP1Wave), p.hp, p.maxHp, maxPushX))

    -- 2. DUNE_LEAP P1 elliptical alignment (aspectY=0.58) with player at +130 Y (outside crater r=110)
    b.actionState = "DUNE_LEAP"; b.actionTimer = 6; b.maxActionTimer = 52; b.leapLanded = false; b.leapPuddleIdx = 3
    b.leapStartX, b.leapStartY, b.leapLandX, b.leapLandY = 0, 0, 260, 0
    b.delayedActions = {}; w.bossShockwaves = {}; w.acidPuddles = {}
    p.x, p.y = 260, 130; p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0; p.pushVx = 0; p.pushVy = 0
    stepFrames(15)
    assert((p.pushVy or 0) == 0,
      string.format("Elliptical wave (aspectY=0.58) must not trigger prematurely at r~130 (pushVy=%.2f)", p.pushVy or 0))
    stepFrames(20)
    assert(p.hp == p.maxHp and (p.pushVy or 0) >= 60,
      string.format("Elliptical wave +Y check failed (hp=%d/%d pushVy=%.2f)", p.hp, p.maxHp, p.pushVy or 0))

    -- 3. DUNE_LEAP P2: verify both waves have damage=0, knockback=64 and 56
    b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    b.actionState = "DUNE_LEAP"; b.actionTimer = 6; b.maxActionTimer = 46; b.leapLanded = false; b.leapPuddleIdx = 3
    b.leapStartX, b.leapStartY, b.leapLandX, b.leapLandY = 0, 0, 260, 0
    b.delayedActions = {}; w.bossShockwaves = {}; w.acidPuddles = {}
    p.x, p.y = 260 + 400, 0; p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0; p.pushVx = 0; p.pushVy = 0
    local p2W1, p2W2 = false, false
    for _ = 1, 22 do
      stepFrames(1)
      for wi = 1, #w.bossShockwaves do
        local sw = w.bossShockwaves[wi]
        if sw.maxRadius == 270 then
          assert(sw.damage == 0 and sw.knockback == 64, "DUNE_LEAP P2 wave 1 must be damage=0, knockback=64")
          p2W1 = true
        elseif sw.maxRadius == 310 then
          assert(sw.damage == 0 and sw.knockback == 56, "DUNE_LEAP P2 wave 2 must be damage=0, knockback=56")
          p2W2 = true
        end
      end
    end
    assert(p2W1 and p2W2 and p.hp == p.maxHp, "DUNE_LEAP P2 double shockwave check failed")

    -- 4. CATACLYSM_LEAP: verify both waves have damage=0, knockback=68 and 60, hero takes 0 dmg and >=64 knockback
    b.actionState = "CATACLYSM_LEAP"; b.actionTimer = 6; b.maxActionTimer = 46; b.leapLanded = false; b.leapPuddleIdx = 3
    b.leapStartX, b.leapStartY, b.leapLandX, b.leapLandY = 0, 0, 260, 0
    b.delayedActions = {}; w.bossShockwaves = {}; w.acidPuddles = {}
    p.x, p.y = 260 + 160, 0; p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0; p.pushVx = 0; p.pushVy = 0
    local cW1, cW2 = false, false
    for _ = 1, 35 do
      stepFrames(1)
      for wi = 1, #w.bossShockwaves do
        local sw = w.bossShockwaves[wi]
        if sw.maxRadius == 310 then
          assert(sw.damage == 0 and sw.knockback == 68, "CATACLYSM_LEAP wave 1 must be damage=0, knockback=68")
          cW1 = true
        elseif sw.maxRadius == 350 then
          assert(sw.damage == 0 and sw.knockback == 60, "CATACLYSM_LEAP wave 2 must be damage=0, knockback=60")
          cW2 = true
        end
      end
    end
    assert(cW1 and cW2 and p.hp == p.maxHp and (p.pushVx or 0) >= 64,
      string.format("CATACLYSM_LEAP wave check failed (w1=%s w2=%s hp=%d/%d pushX=%.2f)", tostring(cW1), tostring(cW2), p.hp, p.maxHp, p.pushVx or 0))

    p.knockbackReceived = savedKb
    p.pushVx = 0; p.pushVy = 0; p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0
    b.isExposed = false; b.damageTakenMult = 1.0; b.actionState = "CHASE"
    b.delayedActions = {}; b.desertCataclysm = nil; b.isCataclysmActive = false
    w.bossShockwaves = {}; w.bossProjectiles = {}; w.acidPuddles = {}
  end

  -- Attack 4 P2: ring of 5 + predictive frontal triple (8 globs total)
  b.actionState = "CHASE"; p.x, p.y = 220, 0; p.vx = 4.0; p.vy = 2.5
  w.bossProjectiles = {}; w.acidPuddles = {}
  startAttack(w, p, b, "ACID_BILE_BARRAGE", bossHazards, nil)
  stepFrames(45)
  assert(b.bileFired == 8 and #w.bossProjectiles == 8, "ACID_BILE_BARRAGE P2 must launch 5+3=8 globs (got " .. tostring(b.bileFired) .. "/" .. tostring(#w.bossProjectiles) .. ")")
  local ringAngles = {}
  for i = 1, 5 do
    local bp = w.bossProjectiles[i]
    ringAngles[i] = atan2((bp.targetY or 0) - b.y, (bp.targetX or 0) - b.x)
  end
  table.sort(ringAngles)
  local angSpan = ringAngles[5] - ringAngles[1]
  assert(angSpan > 4.5, "ACID_BILE_BARRAGE P2 ring of 5 must span around boss (got " .. tostring(angSpan) .. " rad)")
  local triAvgX, triAvgY = 0, 0
  for i = 6, 8 do
    local bp = w.bossProjectiles[i]
    triAvgX = triAvgX + (bp.targetX or 0)
    triAvgY = triAvgY + (bp.targetY or 0)
  end
  triAvgX, triAvgY = triAvgX / 3, triAvgY / 3
  assert(triAvgX > p.x + 20 and triAvgY > p.y + 10, "ACID_BILE_BARRAGE P2 triple must predict player velocity")
  stepFrames(51)
  p.vx = 0; p.vy = 0
  assert(b.bileFired == 8 and #w.acidPuddles >= 5, "ACID_BILE_BARRAGE P2 must finish with 8 globs & bile puddles")

  -- 5. Phase 4B/8A: QUICKSAND_MAW (F1 r=250 + single spiral + periodic r=56 bite, F2 r=280 + dual spiral, dash/stealth immunity, 8% break -> 150f stagger, final r=95 bite)
  local devTools = require("src.systems.devTools")
  local waves = require("src.systems.waves")
  resetCluster(); b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false
  w.bossProjectiles = {}; p.x, p.y = -180, 0
  startAttack(w, p, b, "QUICKSAND_MAW", bossHazards, nil)
  assert(b.quicksandMaw and b.quicksandMaw.radius == 250, "QUICKSAND_MAW F1 radius must be 250")
  stepFrames(25)
  assert(b.actionState == "QUICKSAND_MAW" and b.quicksandMaw and b.quicksandMaw.active, "QUICKSAND_MAW must be active")
  local angQm0 = b.angle or 0
  local z3Qm0, z8Qm0 = b.segments[3].z or 0, b.segments[8].z or 0
  local minJawQm, maxJawQm, minFlareQm, maxFlareQm = 9, -9, 9, -9
  local jawChanged, zChanged = false, false
  p.x, p.y = -180, 110
  for qf = 1, 18 do
    w.frameCount = (w.frameCount or 0) + 1
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    assert(not hasNaN(b), "NaN during QUICKSAND_MAW animation")
    if b.jawOpen < minJawQm then minJawQm = b.jawOpen end
    if b.jawOpen > maxJawQm then maxJawQm = b.jawOpen end
    if (b.hoodFlare or 1.0) < minFlareQm then minFlareQm = b.hoodFlare or 1.0 end
    if (b.hoodFlare or 1.0) > maxFlareQm then maxFlareQm = b.hoodFlare or 1.0 end
    if qf > 1 and abs((b.segments[3].z or 0) - z3Qm0) > 1.0 and abs((b.segments[8].z or 0) - z8Qm0) > 0.8 then zChanged = true end
  end
  if maxJawQm - minJawQm > 0.08 then jawChanged = true end
  local dAngQm = abs(wrapAngleDiff((b.angle or 0) - angQm0))
  assert(minJawQm >= 0.72 and maxJawQm <= 1.0 and jawChanged,
    string.format("QUICKSAND_MAW jawOpen must oscillate inside [0.72,1.0] (min=%.2f max=%.2f)", minJawQm, maxJawQm))
  assert(minFlareQm >= 1.07 and maxFlareQm <= 1.29 and (maxFlareQm - minFlareQm) > 0.02,
    string.format("QUICKSAND_MAW hoodFlare must breathe in [1.08,1.28] (min=%.2f max=%.2f)", minFlareQm, maxFlareQm))
  assert(zChanged, "QUICKSAND_MAW must propagate peristaltic wave through segs 2..16")
  assert(dAngQm > 0.05 and dAngQm < 0.65, "QUICKSAND_MAW must slowly track visible player (dAng=" .. tostring(dAngQm) .. ")")
  p.x, p.y = -180, 0
  local pxBeforePull = p.x
  stepFrames(15)
  assert(p.x > pxBeforePull + 8, "QUICKSAND_MAW must pull visible player inward")
  local f1Sand, f1Bile = 0, 0
  for i = 1, #w.bossProjectiles do
    local bp = w.bossProjectiles[i]
    if bp.type == "SANDSTONE_SHARD" then f1Sand = f1Sand + 1
    elseif bp.type == "BILE_SHARD" then f1Bile = f1Bile + 1 end
  end
  assert(f1Sand >= 1 and f1Bile == 0, "QUICKSAND_MAW F1 spiral must emit SANDSTONE_SHARD only (sand=" .. tostring(f1Sand) .. " bile=" .. tostring(f1Bile) .. ")")
  -- Immunity while dashing
  p.x, p.y = -180, 0; p.dashDuration = 20
  stepFrames(5)
  assert(p.x == -180, "QUICKSAND_MAW must respect hero dash immunity (px=" .. tostring(p.x) .. " state=" .. tostring(b.actionState) .. " cat=" .. tostring(b.desertCataclysm ~= nil) .. ")")
  p.dashDuration = 0
  -- Immunity while Kael invisible
  p.characterKey = "ROGUE"; p.invisTimer = 90; p.x, p.y = -180, 0
  stepFrames(5)
  assert(p.x == -180, "QUICKSAND_MAW must respect Kael invisibility")
  p.characterKey = "KNIGHT"; p.invisTimer = 0
  -- Break posture at 8% maxHp (3720) via bodyHitNode -> recoil + shockwave + 150f STAGGERED_EXPOSED
  local bxPreBreak, byPreBreak = b.x, b.y
  w.bossShockwaves = {}
  combat.applyEnemyDamage(w, p, b.bodyHitNodes[1], 3800, 0, 1, 0, false, nil, "TEST")
  stepFrames(1)
  local breakRecoil = sqrt((b.x - bxPreBreak)^2 + (b.y - byPreBreak)^2)
  local sawBreakWave = false
  for i = 1, #w.bossShockwaves do
    if w.bossShockwaves[i].maxRadius == 195 then sawBreakWave = true end
  end
  assert(breakRecoil >= 12, "QUICKSAND_MAW break must recoil head physically (got " .. tostring(breakRecoil) .. ")")
  assert(sawBreakWave == true, "QUICKSAND_MAW break must emit visual shockwave (maxRadius=195)")
  assert(b.actionState == "STAGGERED_EXPOSED" and b.actionTimer == 150 and abs(b.damageTakenMult - 1.35) < 1e-3 and b.quicksandMaw == nil,
    "QUICKSAND_MAW 8% HP break must trigger 150f STAGGERED_EXPOSED")
  -- Close proximity during QUICKSAND_MAW must NOT deal damage when player avoids spiral shards
  resetCluster(); b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false
  w.bossProjectiles = {}; p.x, p.y = 30, 0; p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0
  startAttack(w, p, b, "QUICKSAND_MAW", bossHazards, nil)
  stepFrames(22) -- enter QUICKSAND_MAW
  for _ = 1, 60 do
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    w.bossProjectiles = {}
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
  end
  assert(b.actionState == "QUICKSAND_MAW" and p.hp == p.maxHp,
    "QUICKSAND_MAW must not deal proximity damage when player avoids spiral shards")
  p.iFrames = 999999; p.bossIFrames = 999999
  -- F2 QUICKSAND_MAW: radius 280, pulls player at dist=265, dual spiral (SANDSTONE_SHARD + BILE_SHARD)
  resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  w.bossProjectiles = {}; p.x, p.y = -245, 0 -- mouthX ~ 20 => dist = 265 (>250 and <=280)
  startAttack(w, p, b, "QUICKSAND_MAW", bossHazards, nil)
  assert(b.quicksandMaw and b.quicksandMaw.radius == 280, "QUICKSAND_MAW F2 radius must be 280")
  stepFrames(25)
  local pxF2Before = p.x
  stepFrames(20)
  assert(p.x > pxF2Before + 1, "QUICKSAND_MAW F2 must pull player inside r=280 (before=" .. tostring(pxF2Before) .. " after=" .. tostring(p.x) .. ")")
  local f2Sand, f2Bile = 0, 0
  for i = 1, #w.bossProjectiles do
    local bp = w.bossProjectiles[i]
    if bp.type == "SANDSTONE_SHARD" then f2Sand = f2Sand + 1
    elseif bp.type == "BILE_SHARD" then f2Bile = f2Bile + 1 end
  end
  assert(f2Sand >= 1 and f2Bile >= 1, "QUICKSAND_MAW F2 dual spiral must emit both SANDSTONE_SHARD and BILE_SHARD (sand=" .. tostring(f2Sand) .. " bile=" .. tostring(f2Bile) .. ")")
  -- Unbroken QUICKSAND_MAW ends in central r=95 bite
  resetCluster(); b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false
  p.x, p.y = -60, 0; p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0
  startAttack(w, p, b, "QUICKSAND_MAW", bossHazards, nil)
  stepFrames(215)
  assert(b.quicksandMaw == nil and p.hp < p.maxHp, "Unbroken QUICKSAND_MAW must land r=95 bite")
  p.iFrames = 999999; p.bossIFrames = 999999

  -- 6. Phase 26: BROOD_SPAWN interactive destructible chitinous eggs (F1=2 / F2=3, flight=28f, hatch=108f, destroy prevents spawn, cap 3, zero drops, stealth, cleanup)
  do
    local propsRen = require("src.render.bosses.apophisPropsRenderer")
    local vgMod2 = require("src.render.vg")
    for i = 1, #w.enemies do
      if w.enemies[i] and (w.enemies[i].isApophisBrood or w.enemies[i].isApophisEgg) then
        w.enemies[i].dead = true; w.enemies[i].hp = 0
      end
    end
    resetCluster(); clearActiveEggs(w, b, combat)
    b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false; b.broodCooldown = 0
    w.bossShockwaves = {}; p.x, p.y = 220, 0
    startAttack(w, p, b, "BROOD_SPAWN", bossHazards, nil)
    stepFrames(46)
    assert(b.activeEggs and #b.activeEggs == 2, "BROOD_SPAWN F1 must throw exactly 2 eggs (got " .. tostring(b.activeEggs and #b.activeEggs or 0) .. ")")
    local egg1, egg2 = b.activeEggs[1], b.activeEggs[2]
    local expEggHp = max(1, floor(b.maxHp * 0.018 + 0.5))
    assert(egg1.baseType == "APOPHIS_EGG" and egg1.isBossSubTarget == true and egg1.isApophisEgg == true and egg1.xp == 0
      and egg1.maxHp == expEggHp and egg1.radius == 18 and egg1.eggState == "FLYING" and egg1.isTargetable == false,
      "F1 egg initial properties mismatch")
    assert(#w.bossShockwaves == 0, "BROOD_SPAWN F1 must NOT emit tail shockwave")
    -- Repeated spawn while 2 eggs active respects combined cap 3 (spawns at most 1 more)
    b.actionState = "CHASE"; b.broodCooldown = 0
    startAttack(w, p, b, "BROOD_SPAWN", bossHazards, nil)
    stepFrames(46)
    assert(countActiveBrood(w, b) <= 3, "BROOD_SPAWN must respect combined cap 3 (eggs + brood)")
    -- Land remaining flying eggs
    stepFrames(30)
    assert(egg1.eggState == "LANDED" and egg1.isTargetable == true and (egg1.z or 0) == 0, "Egg 1 must land targetable at z=0")
    -- Offscreen zero-tri render check for apophisPropsRenderer.drawEggs
    local lg = love.graphics
    local prevC = lg.getCanvas()
    local eggC = lg.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })
    local origTri = love.math.triangulate
    local triCalls = 0
    love.math.triangulate = function(...) triCalls = triCalls + 1; return origTri(...) end
    local okEg, errEg = pcall(function()
      lg.setCanvas({ eggC, stencil = true }); lg.clear(0, 0, 0, 1); lg.origin(); lg.translate(256, 128)
      vgMod2.reset()
      local sp0, sd0 = vgMod2.getStackDepth()
      propsRen.drawEggs(b, 45, 1.0)
      local urgentEgg = { id = 919901, x = 90, y = 40, z = 0, radius = 18, eggState = "LANDED", eggResolved = false, isPhase2 = true, hatchTimer = 18, hatchMaxTimer = 108, hp = 300, maxHp = 800, dead = false, seed = 2.3 }
      propsRen.drawEgg(urgentEgg, 45, 1.0)
      local flyingEgg = { id = 919902, x = -20, y = -10, z = 64, startX = 80, startY = 10, startZ = 30, targetX = -90, targetY = 30, arcHeight = 96, radius = 18, eggState = "FLYING", eggResolved = false, isPhase2 = false, flightTimer = 14, flightMaxTimer = 28, hatchTimer = 108, hatchMaxTimer = 108, hp = 800, maxHp = 800, dead = false, seed = 1.1 }
      propsRen.drawEgg(flyingEgg, 45, 1.0)
      M.spawnEggShell(b, 0, 50, true, true, 2.4)
      M.spawnEggShell(b, -60, 55, false, false, 1.3)
      propsRen.drawEggShells(b, 45, 1.0)
      local sp1, sd1 = vgMod2.getStackDepth()
      assert(sp1 == sp0 and sd1 == sd0, "vg stack leak in drawEggs/drawEggShells")
      assert(triCalls == 0, "drawEggs/drawEggShells triggered love.math.triangulate " .. tostring(triCalls) .. " times")
    end)
    love.math.triangulate = origTri
    vgMod2.reset()
    lg.setCanvas(prevC and { prevC, stencil = true } or nil)
    eggC:release()
    assert(okEg, "drawEggs/drawEggShells check failed: " .. tostring(errEg))
    M.clearEggShells(b)

    -- Destroy egg 1 before hatchTimer expires using real onEnemyDeath callback -> 0 gems/drops/kills, prevents STALKER from egg 1
    assert(egg1.color == "#e8c588", "F1 egg must define non-red color (#e8c588), got " .. tostring(egg1.color))
    w.gems = {}; w.drops = {}; local killsBeforeEgg = w.kills or 0
    local mockWorldMod = { ENEMIES = { enemies = {}, miniBosses = {} }, SQUADS = {} }
    local realOnDeath = function(dw, dp, de, da)
      enemyLifecycle.onEnemyDeath(dw, dp, de, da, mockWorldMod, mockCam)
    end
    local extraEgg = b.activeEggs[3]
    if extraEgg then
      combat.applyEnemyDamage(w, p, extraEgg, expEggHp + 50, 0, 1, 0, false, nil, "TEST", realOnDeath)
    end
    combat.applyEnemyDamage(w, p, egg1, expEggHp + 50, 0, 1, 0, false, nil, "TEST", realOnDeath)
    enemyLifecycle.updateAll(w, mockWorldMod, p, 1.0, combat, nil, mockCam)
    stepFrames(1)
    assert(egg1.dead == true and egg1.eggResolved == true and #w.gems == 0 and #w.drops == 0 and (w.kills or 0) == killsBeforeEgg,
      "Destroying APOPHIS_EGG must award 0 gems/drops/kills even with real onDeathFn")
    local sawDestroyedShell = false
    for si = 1, #(b.eggShells or {}) do
      if b.eggShells[si] and b.eggShells[si].active and b.eggShells[si].hatched == false and (b.eggShells[si].life or 0) >= 175 then
        sawDestroyedShell = true
      end
    end
    assert(sawDestroyedShell == true, "Destroying APOPHIS_EGG must spawn an active residual eggShell (life~180)")
    -- Direct defensive call to onEnemyDeath must also ignore isBossSubTarget
    enemyLifecycle.onEnemyDeath(w, p, egg1, nil, mockWorldMod, mockCam)
    assert(#w.gems == 0 and #w.drops == 0 and (w.kills or 0) == killsBeforeEgg,
      "Direct onEnemyDeath on APOPHIS_EGG must be a no-op")
    -- Let egg 2 hatch naturally (<=108f total)
    stepFrames(115)
    local broodList = {}
    for i = 1, #w.enemies do
      local en = w.enemies[i]
      if en and en.isApophisBrood and not en.dead then broodList[#broodList + 1] = en end
    end
    assert(#broodList == 1 and broodList[1].baseType == "STALKER" and broodList[1].scale == 0.85 and broodList[1].xp == 0,
      "Only surviving egg must hatch into 1 juvenile STALKER (got " .. tostring(#broodList) .. ")")
    local sawHatchedShell = false
    for si = 1, #(b.eggShells or {}) do
      if b.eggShells[si] and b.eggShells[si].active and b.eggShells[si].hatched == true then
        sawHatchedShell = true
      end
    end
    assert(sawHatchedShell == true, "Hatching APOPHIS_EGG must spawn an active hatched eggShell")
    assert(broodList[1].dmg == 26, "Apophis brood STALKER dmg must be 26 (-25%), got " .. tostring(broodList[1].dmg))
    -- Killing hatched brood produces 0 gems/drops
    w.gems = {}; w.drops = {}
    enemyLifecycle.onEnemyDeath(w, p, broodList[1], nil, { ENEMIES = { enemies = {}, miniBosses = {} }, SQUADS = {} }, mockCam)
    broodList[1].dead = true
    assert(#w.gems == 0 and #w.drops == 0, "Killing Apophis brood must drop 0 gems/gold/HP")

    -- F2 throws exactly 3 eggs + emits maxRadius=155 tail shockwave
    for i = 1, #w.enemies do if w.enemies[i] and (w.enemies[i].isApophisBrood or w.enemies[i].isApophisEgg) then w.enemies[i].dead = true; w.enemies[i].hp = 0 end end
    clearActiveEggs(w, b, combat)
    b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    b.actionState = "CHASE"; b.broodCooldown = 0; w.bossShockwaves = {}
    startAttack(w, p, b, "BROOD_SPAWN", bossHazards, nil)
    stepFrames(22)
    local sawBroodWave = false
    for i = 1, #w.bossShockwaves do
      if w.bossShockwaves[i].maxRadius == 155 then sawBroodWave = true end
    end
    assert(sawBroodWave == true, "BROOD_SPAWN F2 must emit maxRadius=155 tail shockwave")
    assert(b.activeEggs and #b.activeEggs == 3 and b.activeEggs[1].isPhase2 == true,
      "BROOD_SPAWN F2 must throw exactly 3 obsidian-emerald eggs (got " .. tostring(b.activeEggs and #b.activeEggs or 0) .. ")")
    -- cleanupEntities removes all active eggs & eggShells
    M.cleanupEntities(w, b, combat)
    local activeShellsAfter = 0
    for si = 1, #(b.eggShells or {}) do
      if b.eggShells[si] and b.eggShells[si].active then activeShellsAfter = activeShellsAfter + 1 end
    end
    assert(#b.activeEggs == 0 and countActiveBrood(w, b) == 0 and activeShellsAfter == 0, "cleanupEntities must clear all active eggs and eggShells")
    spawnBodyHitNodes(b, w)
    syncBodyHitNodes(b)

    -- Kael stealth throws 0 eggs
    b.actionState = "CHASE"; b.broodCooldown = 0
    p.characterKey = "ROGUE"; p.invisTimer = 90
    startAttack(w, p, b, "BROOD_SPAWN", bossHazards, nil)
    stepFrames(46)
    assert(countActiveBrood(w, b) == 0 and #b.activeEggs == 0, "BROOD_SPAWN must not throw eggs while Kael is invisible")
    p.characterKey = "KNIGHT"; p.invisTimer = 0
  end

  -- 7. Phase 4B: Kael stealth prevents BREACH_WINDUP tracking before lock
  resetCluster(); p.x, p.y = 180, 0
  startAttack(w, p, b, "AMBUSH_BREACH", bossHazards, nil)
  stepFrames(4)
  b.actionState = "BREACH_WINDUP"; b.actionTimer = M.CONFIG.breachWindupF1; b.maxActionTimer = M.CONFIG.breachWindupF1
  b.breachLockFraction = M.CONFIG.breachLockFracF1
  b.breachX, b.breachY = 120, 40; b.breachLocked = false
  p.characterKey = "ROGUE"; p.invisTimer = 90; p.x, p.y = 420, -260
  stepFrames(12)
  assert(b.breachX == 120 and b.breachY == 40, "BREACH_WINDUP must not track invisible Kael")
  p.characterKey = "KNIGHT"; p.invisTimer = 0

  -- 8. Phase 4B/8A: DESERT_CATACLYSM (P2 climax: r=400 ring -> 3 breaches x 3 BILE_SHARD -> targetable center leap w/ shadow -> 210f stagger)
  resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  b.cataclysmCooldown = 0; p.x, p.y = 160, 0; w.bossProjectiles = {}
  startAttack(w, p, b, "DESERT_CATACLYSM", bossHazards, nil)
  assert(b.desertCataclysm and b.desertCataclysm.active and b.desertCataclysm.radius == 400 and b.cataclysmCooldown >= 850,
    "DESERT_CATACLYSM must start with r=400 and long cooldown")
  local sawCatLeapShadow, sawCatLeapExit, sawCatStagger, catBileSeen, catBileCount = false, false, false, {}, 0
  local catDiveEntries, catDiveAllSub, sawCatReposition = 0, 0, false
  local lastBoltSeed, catBoltCount = b.cataclysmBoltSeed or 0, 0
  local prevCatSt, prevCatSX, prevCatSY = b.actionState, nil, nil
  for _ = 1, 520 do
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    assert(not hasNaN(b), "NaN during DESERT_CATACLYSM in state " .. tostring(b.actionState))
    if b.actionState == "CATACLYSM_BREACH_WINDUP" then
      assert(b.maxActionTimer == M.CONFIG.cataclysmBreachWindup and b.breachLockFraction == M.CONFIG.cataclysmBreachLockFrac,
        "CATACLYSM_BREACH_WINDUP must use cataclysmBreachWindup=50 and cataclysmBreachLockFrac=0.40")
    end
    if (b.cataclysmBoltSeed or 0) > lastBoltSeed then
      assert((b.cataclysmBoltTimer or 0) >= 13, "CATACLYSM breach bolt must spawn with timer >= 13")
      catBoltCount = catBoltCount + 1
      lastBoltSeed = b.cataclysmBoltSeed or 0
    end
    for i = 1, #w.bossProjectiles do
      local bp = w.bossProjectiles[i]
      if bp and bp.type == "BILE_SHARD" and not catBileSeen[bp] then
        catBileSeen[bp] = true
        catBileCount = catBileCount + 1
      end
    end
    if b.actionState == "CATACLYSM_DIVE" then
      if prevCatSt ~= "CATACLYSM_DIVE" then catDiveEntries = catDiveEntries + 1 end
      assert(b.isTargetable == false and not b.isSubmerged and b.craterA.targetOpen == 1.0,
        "CATACLYSM_DIVE must be untargetable surfaced with craterA open")
      assert(shadowSystem.isBossShadowActive(w) == false, "CATACLYSM_DIVE must hide boss shadow")
      if b.actionTimer <= 1 then
        local allSub = true
        for si = 1, SEG_COUNT do
          if (b.segments[si].z or 0) > -20 or not b.segments[si].submerged then allSub = false; break end
        end
        if allSub then catDiveAllSub = catDiveAllSub + 1 end
      end
    elseif b.actionState == "CATACLYSM_BURROW_REPOSITION" then
      sawCatReposition = true
      assert(b.isSubmerged == true and b.isTargetable == false and shadowSystem.isBossShadowActive(w) == false,
        "CATACLYSM_BURROW_REPOSITION must be submerged untargetable with shadow hidden")
    elseif b.actionState == "CATACLYSM_LEAP" then
      assert(b.isTargetable == true, "CATACLYSM_LEAP must be targetable in midair")
      if shadowSystem.isBossShadowActive(w) == true then sawCatLeapShadow = true end
      prevCatSX, prevCatSY = b.segments[1].sx, b.segments[1].sy
    elseif b.actionState == "LEAP_EXIT" then
      sawCatLeapExit = true
      assert(b.desertCataclysm == nil, "DESERT_CATACLYSM ring must clear when entering LEAP_EXIT")
      if prevCatSX ~= nil then
        local jCat = sqrt((b.segments[1].sx - prevCatSX)^2 + (b.segments[1].sy - prevCatSY)^2)
        assert(jCat <= 12.0, string.format("CATACLYSM_LEAP->LEAP_EXIT head jump %.2f > 12.0", jCat))
      end
      prevCatSX, prevCatSY = b.segments[1].sx, b.segments[1].sy
    end
    if b.actionState == "STAGGERED_EXPOSED" and b.actionTimer >= 209 and abs(b.damageTakenMult - 1.35) < 1e-3 and b.desertCataclysm == nil then
      if prevCatSt == "LEAP_EXIT" and prevCatSX ~= nil then
        local jEnd = sqrt((b.segments[1].sx - prevCatSX)^2 + (b.segments[1].sy - prevCatSY)^2)
        assert(jEnd <= 12.0, string.format("LEAP_EXIT->STAGGERED_EXPOSED head jump %.2f > 12.0", jEnd))
      end
      sawCatStagger = true; break
    end
    prevCatSt = b.actionState
  end
  assert(catDiveEntries == 3 and catDiveAllSub == 3,
    string.format("DESERT_CATACLYSM must execute 3 full CATACLYSM_DIVE (got %d/%d)", catDiveEntries, catDiveAllSub))
  assert(catBoltCount == 3 and (b.cataclysmBoltTimer or 0) == 0,
    string.format("DESERT_CATACLYSM must trigger 3 breach bolts and clear timer at end (bolts=%d, timer=%s)", catBoltCount, tostring(b.cataclysmBoltTimer)))
  assert(catBileCount >= 9, "DESERT_CATACLYSM 3 breaches must emit 3x3=9 BILE_SHARD (got " .. tostring(catBileCount) .. ")")
  assert(sawCatLeapShadow, "CATACLYSM_LEAP must cast dynamic shadow")
  assert(sawCatLeapExit, "CATACLYSM_LEAP must transition through LEAP_EXIT")
  assert(sawCatStagger, "DESERT_CATACLYSM must end in 210f STAGGERED_EXPOSED (+35%) and clear ring")

  -- 8A. Fase 06 explicit check: sDist < 165 -> CATACLYSM_BURROW_REPOSITION (no 185px pop) vs sDist >= 165 direct launch
  do
    local prevBoss = w.currentBoss
    w.currentBoss = b; w.phaseCinematic = nil; b.phaseCinematic = nil
    -- Case 1: sDist < 165
    resetCluster()
    b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false; b.cinematicCompletedPhase = 1; b.hp = floor(b.maxHp * 0.42)
    b.x, b.y = 35, -10; b.facing = -1
    b.actionState = "CATACLYSM_BREACH_STRIKE"; b.actionTimer = 1; b.maxActionTimer = 26
    b.breachDidStrike = true; b.cataclysmBreachesLeft = 1
    b.cataclysmCenterX, b.cataclysmCenterY, b.cataclysmRadius = 0, 20, 400
    b.craterA = { x = 35, y = 18, rx = 76, ry = 30, open = 1.0, targetOpen = 1.0 }
    b.isCataclysmActive = true
    b.desertCataclysm = { active = true, cx = 0, cy = 20, radius = 400, alpha = 1.0, stormPhase = 0, tickTimer = 0, isPhase2 = true }
    stepFrames(1)
    assert(b.actionState == "CATACLYSM_DIVE" and b.actionTimer == 14, "Must enter 14f CATACLYSM_DIVE after final breach")
    assert(bossPhaseCinematic.update(w, p, mockCam, 1.0, nil, combat, bossHazards) == false, "phaseCinematic must stay blocked in CATACLYSM_DIVE")
    stepFrames(14)
    assert(b.actionState == "CATACLYSM_BURROW_REPOSITION" and b.actionTimer == 22 and b.isSubmerged == true and b.craterA.targetOpen == 0.0,
      "sDist < 165 must enter 22f CATACLYSM_BURROW_REPOSITION")
    assert(bossPhaseCinematic.update(w, p, mockCam, 1.0, nil, combat, bossHazards) == false, "phaseCinematic must stay blocked in CATACLYSM_BURROW_REPOSITION")
    local rxPrev, ryPrev = b.x, b.y
    for rf = 1, 21 do
      stepFrames(1)
      local stepD = sqrt((b.x - rxPrev)^2 + (b.y - ryPrev)^2)
      assert(stepD <= 16.0 and b.actionState == "CATACLYSM_BURROW_REPOSITION",
        string.format("Reposition f=%d step %.2f > 16.0 or wrong state %s", rf, stepD, tostring(b.actionState)))
      rxPrev, ryPrev = b.x, b.y
    end
    assert((b.crestTrailCount or 0) >= 2, "CATACLYSM_BURROW_REPOSITION must populate crestTrail")
    stepFrames(1)
    assert(b.actionState == "CATACLYSM_LEAP", "Must enter CATACLYSM_LEAP after reposition")
    local launchDist = sqrt((b.leapStartX - 0)^2 + (b.leapStartY - 20)^2)
    assert(abs(launchDist - 185) <= 2.0, "Repositioned launch dist must be ~185 (got " .. tostring(launchDist) .. ")")
    assert(b.craterA.open < 0.35, "CATACLYSM_LEAP craterA must open progressively from 0.10 (got " .. tostring(b.craterA.open) .. ")")
    stepFrames(10)
    assert(b.craterA.open >= 0.95, "CATACLYSM_LEAP craterA must reach ~1.0 within 10f (got " .. tostring(b.craterA.open) .. ")")
    stepFrames(11) -- 21/46 (~p=0.456): craterB must still be 100% closed
    assert(b.actionState == "CATACLYSM_LEAP" and (b.craterB.open or 0) == 0 and (b.craterB.targetOpen or 0) == 0 and (b.craterB.pitRx or 0) == 0,
      string.format("CATACLYSM_LEAP p~0.45 must keep craterB 100%% closed (open=%.2f pit=%.1f)", b.craterB.open or 0, b.craterB.pitRx or 0))
    stepFrames(19) -- 40/46 (~p=0.87): head piercing craterB
    assert(b.actionState == "CATACLYSM_LEAP" and (b.segments[1].z or 99) <= 12 and (b.craterB.targetOpen or 0) == 1.0 and (b.craterB.pitRx or 0) > 20,
      string.format("CATACLYSM_LEAP p~0.87 must pierce & open craterB (z=%.1f pit=%.1f)", b.segments[1].z or 99, b.craterB.pitRx or 0))

    -- Case 2: sDist >= 165 skips reposition & launches from current breach crater
    resetCluster()
    b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    b.x, b.y = 190, 20; b.facing = -1
    b.actionState = "CATACLYSM_BREACH_STRIKE"; b.actionTimer = 1; b.maxActionTimer = 26
    b.breachDidStrike = true; b.cataclysmBreachesLeft = 1
    b.cataclysmCenterX, b.cataclysmCenterY, b.cataclysmRadius = 0, 20, 400
    b.craterA = { x = 190, y = 48, rx = 76, ry = 30, open = 1.0, targetOpen = 1.0 }
    b.isCataclysmActive = true
    b.desertCataclysm = { active = true, cx = 0, cy = 20, radius = 400, alpha = 1.0, stormPhase = 0, tickTimer = 0, isPhase2 = true }
    stepFrames(15)
    assert(b.actionState == "CATACLYSM_LEAP" and abs(b.leapStartX - 190) <= 1.0 and abs(b.leapStartY - 20) <= 1.0,
      "sDist >= 165 must launch CATACLYSM_LEAP directly from dive position (got " .. tostring(b.actionState) .. ")")
    w.currentBoss = prevBoss
  end

  -- 8B. Phase 8A: Slow 35% effectiveness (0.65x speed) + Freeze immunity + single decrement via fieldEffects
  local fieldEffects = require("src.systems.fieldEffects")
  resetCluster(); b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false
  b.slowTimer = 0; b.freezeTimer = 0; b.skillCooldown = 9999; b.angle = 0; p.x, p.y = 400, 0
  combat.applyFreeze(b, 70)
  assert((b.freezeTimer or 0) == 0 and (b.slowTimer or 0) > 0, "Apophis must be immune to freeze (converts to slow)")
  b.slowTimer = 0
  combat.applySlow(b.bodyHitNodes[1], p, 90)
  assert((b.slowTimer or 0) >= 90, "combat.applySlow via bodyHitNode must apply slowTimer to Apophis")
  b.slowTimer = 0; b.x, b.y = 0, 0; b.angle = 0; b.skillCooldown = 9999
  for _ = 1, 10 do M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam) end
  local distNormal = sqrt(b.x * b.x + b.y * b.y)
  b.slowTimer = 90; b.x, b.y = 0, 0; b.angle = 0; b.skillCooldown = 9999
  for _ = 1, 10 do M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam) end
  local distSlow = sqrt(b.x * b.x + b.y * b.y)
  local slowRatio = distSlow / max(0.01, distNormal)
  assert(slowRatio >= 0.60 and slowRatio <= 0.70, "Apophis slow speed ratio must be ~0.65 (got " .. tostring(slowRatio) .. ")")
  local slowBeforeFe = b.slowTimer
  fieldEffects.update(w, p, 1.0, combat, nil, nil)
  assert(abs((slowBeforeFe - b.slowTimer) - 1.0) < 1e-4, "fieldEffects must decrement Apophis slowTimer by 1.0/frame")
  b.slowTimer = 0

  -- 8C. Phase 8C: Reactive anatomy (sensoryPulse, hoodFlare) + discrete F2 CHASE bile drip
  resetCluster(); b.phase = 1; b.morphProgress = 0; b.hasTransitionedP2 = false; b.sensoryPulse = 0
  startAttack(w, p, b, "LEAP_WINDUP", bossHazards, nil)
  b.actionState = "LEAP_WINDUP"; b.actionTimer = 28; b.maxActionTimer = 28
  stepFrames(8)
  assert((b.sensoryPulse or 0) > 0.3, "P1 windup must pulse sensory pores (got " .. tostring(b.sensoryPulse) .. ")")
  resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  b.hoodFlare = 1.0; b.actionState = "BILE_WINDUP"; b.actionTimer = 24; b.maxActionTimer = 24; p.x, p.y = 180, 120
  stepFrames(10)
  assert((b.hoodFlare or 1.0) > 1.12, "P2 BILE_WINDUP must flare cobra hood (got " .. tostring(b.hoodFlare) .. ")")
  assert(b.eyeLookX == 0 and b.eyeLookY == 0, "legacy eyeLookX/Y defaults must remain 0 without dead per-frame updates")
  b.actionState = "CHASE"; b.skillCooldown = 9999; b.bileDripAcc = 0; w.particles = {}
  stepFrames(25)
  assert((b.sensoryPulse or 0) < 0.35, "CHASE must relax sensoryPulse back toward 0.12 (got " .. tostring(b.sensoryPulse) .. ")")
  assert((b.hoodFlare or 1.0) < 1.05, "P2 CHASE must relax hoodFlare back toward 1.0 (got " .. tostring(b.hoodFlare) .. ")")
  assert(#w.particles >= 1, "P2 CHASE must emit discrete bile drip particle")

  -- 9. Phase 4B: devTools 1-hit bossId == 5
  local wasOneHit = devTools.isOneHitBossPhase()
  if not wasOneHit then devTools.toggleOneHitBossPhase(nil) end
  b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.hp = b.maxHp; b.actionState = "CHASE"
  assert(b.hp - devTools.getBossPhaseDefeatDamage(b, 10) == max(1, floor(b.maxHp * 0.48)), "devTools Boss 5 P1 target must be 48% HP")
  b.actionState = "SPAWN_INTRO"
  assert(devTools.getBossPhaseDefeatDamage(b, 10) == 10, "devTools must protect Boss 5 SPAWN_INTRO")
  b.actionState = "PHASE_TRANSITION"
  assert(devTools.getBossPhaseDefeatDamage(b, 10) == 10, "devTools must protect Boss 5 PHASE_TRANSITION")
  b.actionState = "DEATH_COLLAPSE"
  assert(devTools.getBossPhaseDefeatDamage(b, 10) == 10, "devTools must protect Boss 5 DEATH_COLLAPSE")
  b.actionState = "CHASE"; b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true
  assert(devTools.getBossPhaseDefeatDamage(b, 10) == b.hp, "devTools Boss 5 P2 must be lethal")
  if not wasOneHit then devTools.toggleOneHitBossPhase(nil) end

  -- 10. Phase 4B: 5-boss campaign queue sequence (1 -> 5 -> 2 -> 3 -> 4)
  assert(waves.getTotalBossCount() == 5, "BOSS_QUEUE must have 5 active bosses")
  local expIds = { 1, 5, 2, 3, 4 }
  local expTimes = { 65, 140, 220, 300, 385 }
  for i = 1, 5 do
    assert(waves.BOSS_QUEUE[i].id == expIds[i] and waves.BOSS_QUEUE[i].time == expTimes[i], "BOSS_QUEUE slot #" .. i .. " mismatch")
  end
  assert(waves.BOSS_QUEUE[2].theme == "SANDWORM", "Slot #2 must use SANDWORM theme")

  -- 11. Autonomous sims (P2 2400f + F1 1200f): zero NaNs & healthy targetable uptime (55%..90%)
  resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  b.actionState = "CHASE"; b.skillCooldown = 10; b.consecutiveSubmerged = 0
  b.quicksandCooldown = 60; b.broodCooldown = 90; b.cataclysmCooldown = 120
  p.x, p.y = 240, 0
  local targetableFrames = 0
  for f = 1, 2400 do
    p.x = cos(f * 0.025) * 260
    p.y = sin(f * 0.025) * 200
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    assert(not hasNaN(b), "NaN detected during 2400f P2 sim at frame " .. f)
    assert((b.comboChainCount or 0) <= 1, "P2 sim exceeded comboChainCount <= 1 at frame " .. f)
    if b.isTargetable then targetableFrames = targetableFrames + 1 end
  end
  local uptime = targetableFrames / 2400
  assert(uptime >= 0.55 and uptime <= 0.92, "P2 targetable uptime out of expected 55%..92% window: " .. tostring(uptime))

  resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
  b.hp = b.maxHp; b.cinematicCompletedPhase = 1
  b.actionState = "CHASE"; b.skillCooldown = 10; b.consecutiveSubmerged = 0
  b.quicksandCooldown = 60; b.broodCooldown = 90; b.cataclysmCooldown = 9999
  p.x, p.y = 240, 0
  local targetableFramesF1, f1Attacks, prevF1St = 0, 0, b.actionState
  for f = 1, 1200 do
    p.x = cos(f * 0.025) * 260
    p.y = sin(f * 0.025) * 200
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    assert(not hasNaN(b), "NaN detected during 1200f F1 sim at frame " .. f)
    assert((b.comboChainCount or 0) <= 1, "F1 sim exceeded comboChainCount <= 1 at frame " .. f)
    if prevF1St == "CHASE" and b.actionState ~= "CHASE" then f1Attacks = f1Attacks + 1 end
    prevF1St = b.actionState
    if b.isTargetable then targetableFramesF1 = targetableFramesF1 + 1 end
  end
  local uptimeF1 = targetableFramesF1 / 1200
  assert(uptimeF1 >= 0.55 and uptimeF1 <= 1.0 and f1Attacks >= 5,
    string.format("F1 sim out of expected range: uptime=%.3f attacks=%d", uptimeF1, f1Attacks))

  -- Fase 23: Recovery rhythm, orbitDir reversal, active orbital CHASE (dist < 64) & anti-repeat weights
  do
    -- Recovery & skillCooldown F1/F2
    resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.hp = b.maxHp; b.orbitDir = 1
    enterStateRecovery(b, 32, 22)
    assert(b.actionTimer == 32 and b.orbitDir == -1, "F1 enterStateRecovery(32,22) must set 32f and flip orbitDir")
    stepFrames(32)
    assert(b.actionState == "CHASE" and b.skillCooldown >= 34 and b.skillCooldown <= 44,
      "F1 post-RECOVERY skillCooldown out of [34,44]: " .. tostring(b.skillCooldown))

    b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    enterStateRecovery(b, 32, 22)
    assert(b.actionTimer == 22 and b.orbitDir == 1, "F2 enterStateRecovery(32,22) must set 22f and flip orbitDir")
    stepFrames(22)
    assert(b.actionState == "CHASE" and b.skillCooldown >= 24 and b.skillCooldown <= 32,
      "F2 post-RECOVERY skillCooldown out of [24,32]: " .. tostring(b.skillCooldown))

    -- STAGGERED_EXPOSED exit cooldowns & orbitDir flip
    b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.orbitDir = 1; enterStateStaggered(b, 1)
    stepFrames(1)
    assert(b.actionState == "CHASE" and b.skillCooldown == 36 and b.orbitDir == -1,
      "F1 STAGGERED_EXPOSED exit must set skillCooldown=36 and flip orbitDir")
    b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    enterStateStaggered(b, 1)
    stepFrames(1)
    assert(b.actionState == "CHASE" and b.skillCooldown == 26 and b.orbitDir == 1,
      "F2 STAGGERED_EXPOSED exit must set skillCooldown=26 and flip orbitDir")

    -- Active Orbital CHASE at dist < 64 (both orbitDir = +1 and -1)
    for _, oDir in ipairs({ 1, -1 }) do
      resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
      b.hp = b.maxHp; b.x, b.y = -52, -16; p.x, p.y = 0, 0
      b.actionState = "CHASE"; b.skillCooldown = 9999; b.orbitDir = oDir; b.angle = atan2(16, 52)
      M.seedBodyBehindHead(b, 20)
      local prevX, prevY = b.x, b.y
      local prevAngP = atan2(b.y - p.y, b.x - p.x)
      local totalMove, angSweep = 0, 0
      for _ = 1, 40 do
        w.frameCount = (w.frameCount or 0) + 1
        M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
        assert(not hasNaN(b), "NaN during orbital CHASE")
        local dxM, dyM = b.x - prevX, b.y - prevY
        totalMove = totalMove + sqrt(dxM * dxM + dyM * dyM)
        local curAngP = atan2(b.y - p.y, b.x - p.x)
        angSweep = angSweep + wrapAngleDiff(curAngP - prevAngP)
        prevX, prevY, prevAngP = b.x, b.y, curAngP
      end
      local distFinal = sqrt((b.x - p.x)^2 + (b.y - p.y)^2)
      assert(totalMove >= 48, string.format("Orbital CHASE (dir=%d) moved %.2f < 48", oDir, totalMove))
      assert(distFinal >= 36 and distFinal <= 125, string.format("Orbital CHASE (dir=%d) distFinal=%.2f out of [36,125]", oDir, distFinal))
      if oDir == 1 then
        assert(angSweep <= -0.45, string.format("Orbital CHASE (dir=+1) angSweep=%.2f > -0.45", angSweep))
      else
        assert(angSweep >= 0.45, string.format("Orbital CHASE (dir=-1) angSweep=%.2f < 0.45", angSweep))
      end
    end

    -- Anti-repeat in selectNextSkill for QUICKSAND_MAW and BROOD_SPAWN
    resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.quicksandCooldown = 0; b.broodCooldown = 0; b.consecutiveSubmerged = 0
    b.lastUsedSkill = "QUICKSAND_MAW"
    for _ = 1, 60 do
      assert(selectNextSkill(b, 180, w, p) ~= "QUICKSAND_MAW", "selectNextSkill must not repeat QUICKSAND_MAW back-to-back")
    end
    b.lastUsedSkill = "BROOD_SPAWN"
    for _ = 1, 60 do
      assert(selectNextSkill(b, 180, w, p) ~= "BROOD_SPAWN", "selectNextSkill must not repeat BROOD_SPAWN back-to-back")
    end
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  end

  -- Fase 19: BURROW_CHASE proximity shake & capped dust trail particles
  do
    local shakeCalls, lastShake = 0, 0
    local shakeCam = {
      x = -640, y = -360, viewW = 1280, viewH = 720, camViewW = 1280, camViewH = 720, zoom = 1.0, baseZoom = 1.0,
      triggerShake = function(val) shakeCalls = shakeCalls + 1; lastShake = val or 0 end,
    }
    resetCluster()
    b.phase = 1; b.isEnraged = false; b.morphProgress = 0.0
    b.actionState = "BURROW_CHASE"; b.actionTimer = 48; b.maxActionTimer = 48
    b.isSubmerged = true; b.isTargetable = false; b.burrowFxAcc = 0
    b.x, b.y = 0, 0; p.x, p.y = 380, 0
    for _ = 1, 8 do
      w.frameCount = (w.frameCount or 0) + 1
      M.update(w, p, b, 1.0, combat, bossHazards, nil, shakeCam)
    end
    assert(shakeCalls == 0, "BURROW_CHASE at dist=380 (prox < 0.2) must not shake camera, got " .. tostring(shakeCalls))
    assert(#w.particles > 0 and #w.particles <= 4, "BURROW_CHASE must emit capped dust particles, got " .. tostring(#w.particles))

    shakeCalls, lastShake = 0, 0
    resetCluster()
    b.phase = 1; b.isEnraged = false; b.morphProgress = 0.0
    b.actionState = "BURROW_CHASE"; b.actionTimer = 48; b.maxActionTimer = 48
    b.isSubmerged = true; b.isTargetable = false; b.burrowFxAcc = 0
    b.x, b.y = 0, 0; p.x, p.y = 140, 0
    for _ = 1, 4 do
      w.frameCount = (w.frameCount or 0) + 1
      M.update(w, p, b, 1.0, combat, bossHazards, nil, shakeCam)
    end
    local shakeP1 = lastShake
    assert(shakeCalls >= 1 and shakeP1 > 1.1 and shakeP1 < 1.6,
      string.format("BURROW_CHASE F1 shake at dist=140 out of range: calls=%d val=%.2f", shakeCalls, shakeP1))

    shakeCalls, lastShake = 0, 0
    resetCluster()
    b.phase = 2; b.isEnraged = true; b.hasTransitionedP2 = true; b.morphProgress = 1.0
    b.actionState = "BURROW_CHASE"; b.actionTimer = 38; b.maxActionTimer = 38
    b.isSubmerged = true; b.isTargetable = false; b.burrowFxAcc = 0
    b.x, b.y = 0, 0; p.x, p.y = 140, 0
    for _ = 1, 4 do
      w.frameCount = (w.frameCount or 0) + 1
      M.update(w, p, b, 1.0, combat, bossHazards, nil, shakeCam)
    end
    local shakeP2 = lastShake
    assert(shakeCalls >= 1 and shakeP2 > shakeP1,
      string.format("BURROW_CHASE F2 shake (%.2f) must exceed F1 (%.2f)", shakeP2, shakeP1))

    w.particles = {}
    for pi = 1, 160 do w.particles[pi] = { x = 0, y = 0, vx = 0, vy = 0, life = 10, maxLife = 10, size = 2, color = "#fff" } end
    b.actionState = "BURROW_CHASE"; b.actionTimer = 38; b.maxActionTimer = 38
    b.isSubmerged = true; b.isTargetable = false; b.burrowFxAcc = 0
    b.x, b.y = 0, 0; p.x, p.y = 380, 0
    for _ = 1, 8 do
      w.frameCount = (w.frameCount or 0) + 1
      M.update(w, p, b, 1.0, combat, bossHazards, nil, shakeCam)
    end
    assert(#w.particles == 160, "BURROW_CHASE must respect world.particles cap of 160, got " .. tostring(#w.particles))
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  end

  -- Fase 21: groundCracks.sandScars ring-buffer cap=10, fade/expire, clear, FSM triggers & zero-GC/zero-tri draw
  do
    local gqMod = require("src.core.graphicsQuality")
    local vgMod2 = require("src.render.vg")
    groundCracks.clearGroundCraters()
    assert(groundCracks.getActiveSandScarCount() == 0, "sandScars must start empty after clearGroundCraters")
    for k = 1, 14 do
      groundCracks.addSandScar(k * 20, k * 8, 70, (k % 2 == 0), k)
    end
    assert(groundCracks.getActiveSandScarCount() == 10, "sandScars ring-buffer must cap at 10, got " .. tostring(groundCracks.getActiveSandScarCount()))
    for k = 1, 10 do
      local sc = groundCracks.sandScars[k]
      assert(sc.active and sc.maxLife >= 720 and sc.maxLife <= 900, "sandScar maxLife out of [720,900]: " .. tostring(sc.maxLife))
      assert(sc.crackCount >= 6 and sc.crackCount <= 8, "sandScar crackCount out of [6,8]: " .. tostring(sc.crackCount))
    end
    for _ = 1, 905 do
      groundCracks.updateGroundCraters(1.0)
    end
    assert(groundCracks.getActiveSandScarCount() == 0, "All sandScars must expire after 905 frames")
    for k = 1, 3 do groundCracks.addSandScar(k * 40, 0, 72, false, 100 + k) end
    assert(groundCracks.getActiveSandScarCount() == 3, "Expected 3 active sandScars before clear")
    groundCracks.clearGroundCraters()
    assert(groundCracks.getActiveSandScarCount() == 0, "clearGroundCraters must clear sandScars")

    -- Real FSM impact sequence: AMBUSH_BREACH (F1) + DUNE_LEAP (F1) + DUNE_LEAP (F2)
    resetCluster()
    b.phase = 1; b.isEnraged = false; b.morphProgress = 0.0
    b.actionState = "AMBUSH_BREACH"; b.actionTimer = 50; b.maxActionTimer = 50; b.breachDidStrike = false
    for _ = 1, 6 do M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam) end
    assert(groundCracks.getActiveSandScarCount() == 1, "AMBUSH_BREACH frame 5 must add 1 sandScar")
    local sc1 = groundCracks.sandScars[1]
    assert(sc1.isPhase2 == false, "F1 AMBUSH_BREACH scar must have isPhase2=false")

    resetCluster()
    b.phase = 1; b.isEnraged = false; b.morphProgress = 0.0
    b.actionState = "DUNE_LEAP"; b.actionTimer = 6; b.maxActionTimer = 52; b.leapLanded = false
    b.leapStartX, b.leapStartY, b.leapLandX, b.leapLandY = -120, 0, 120, 0
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    assert(groundCracks.getActiveSandScarCount() == 2, "F1 DUNE_LEAP impact must add 2nd sandScar")

    resetCluster()
    b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    b.actionState = "DUNE_LEAP"; b.actionTimer = 6; b.maxActionTimer = 46; b.leapLanded = false
    b.leapStartX, b.leapStartY, b.leapLandX, b.leapLandY = -120, 0, 120, 0
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    assert(groundCracks.getActiveSandScarCount() == 3, "F2 DUNE_LEAP impact must add 3rd sandScar")
    local foundP2Scar = false
    for k = 1, 10 do
      if groundCracks.sandScars[k].active and groundCracks.sandScars[k].isPhase2 then foundP2Scar = true end
    end
    assert(foundP2Scar, "F2 DUNE_LEAP must record isPhase2=true scar")

    -- Offscreen zero-GC & zero-triangulation render check (10 active scars x 120f)
    groundCracks.clearGroundCraters()
    for k = 1, 10 do
      groundCracks.addSandScar((k - 5.5) * 40, ((k % 3) - 1) * 35, 72 + (k % 3) * 6, (k > 5), 200 + k)
    end
    local prevVis = gqMod.getVisualQuality()
    local prevC = love.graphics.getCanvas()
    local testSC = love.graphics.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })
    local origTri = love.math.triangulate
    local triCalls = 0
    love.math.triangulate = function(...) triCalls = triCalls + 1; return origTri(...) end
    local prevJit = (jit and jit.status) and jit.status() or false
    local scarDelta = 0
    local okSc, errSc = pcall(function()
      gqMod.setVisualQuality("low")
      love.graphics.setCanvas({ testSC, stencil = true })
      love.graphics.clear(0, 0, 0, 1)
      vgMod2.reset()
      groundCracks.drawSandScars(-256, 256, -128, 128)
      gqMod.setVisualQuality("high")
      for _ = 1, 10 do groundCracks.drawSandScars(-256, 256, -128, 128) end
      local sp0, sd0 = vgMod2.getStackDepth()
      local a0 = vgMod2.getAlpha()
      triCalls = 0
      if jit and jit.off then jit.off(); jit.flush() end
      collectgarbage("collect"); collectgarbage("collect"); collectgarbage("stop")
      local mb = collectgarbage("count")
      for _ = 1, 120 do
        groundCracks.drawSandScars(-256, 256, -128, 128)
      end
      scarDelta = collectgarbage("count") - mb
      collectgarbage("restart")
      if prevJit and jit and jit.on then jit.on() end
      local sp1, sd1 = vgMod2.getStackDepth()
      assert(sp1 == sp0 and sd1 == sd0, "vg stack/stencil leak in drawSandScars")
      assert(abs(vgMod2.getAlpha() - a0) < 1e-4, "vg alpha leak in drawSandScars")
      assert(triCalls == 0, "drawSandScars triggered love.math.triangulate " .. tostring(triCalls) .. " times")
      assert(scarDelta < 0.5, string.format("drawSandScars 120f memory drift too high: %.2f KB", scarDelta))
    end)
    love.math.triangulate = origTri
    collectgarbage("restart")
    if prevJit and jit and jit.on then jit.on() end
    vgMod2.reset()
    if prevC then love.graphics.setCanvas({ prevC, stencil = true }) else love.graphics.setCanvas() end
    testSC:release()
    gqMod.setVisualQuality(prevVis)
    groundCracks.clearGroundCraters()
    assert(okSc, "Fase 21 sandScars render test failed: " .. tostring(errSc))
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  end

  -- Fase 24: TAIL_WHIP (pivot/mid tactical selection, turn-around back-to-player windup, sweepDir propagation, progressive arc hit/dodge/dash/stealth, F2 pincer shards, zero-GC/tri telegraph)
  do
    local function snapshotSegs(boss)
      local sx, sy = {}, {}
      for i = 1, SEG_COUNT do
        sx[i] = boss.segments[i].x
        sy[i] = boss.segments[i].y
      end
      return sx, sy
    end
    local function checkMaxSegStep(boss, prevX, prevY, maxBody, maxTail, label)
      local maxD, badIdx, badLim = 0, 0, maxBody
      for i = 1, SEG_COUNT do
        local s = boss.segments[i]
        local d = sqrt((s.x - prevX[i])^2 + (s.y - prevY[i])^2)
        local lim = (i <= 10) and maxBody or maxTail
        if d > lim and d > maxD then maxD = d; badIdx = i; badLim = lim end
        prevX[i] = s.x
        prevY[i] = s.y
      end
      assert(badIdx == 0, string.format("TAIL_WHIP %s seg[%d] jumped %.2f > %.2f px/f", label, badIdx, maxD, badLim))
      return maxD
    end

    -- Tactical selection: pivDist <= 185 (even when headDist > 240!), midDist <= 165 or headDist <= 145
    resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.hp = b.maxHp; b.tailWhipCooldown = 0; b.quicksandCooldown = 9999; b.broodCooldown = 9999; b.cataclysmCooldown = 9999
    b.angle = 0; b.facing = 1; b.x, b.y = 0, 0; b.consecutiveSubmerged = 0; M.seedBodyBehindHead(b, 20)
    local twClose, twRear, twFarFront, twFarCd = 0, 0, 0, 0
    p.x, p.y = 120, 0 -- dist = 120 <= 145
    for _ = 1, 100 do if selectNextSkill(b, 120, w, p) == "TAIL_WHIP" then twClose = twClose + 1 end end
    -- Player glued to rear tail: pivDist <= 120 while headDist > 240
    p.x, p.y = b.segments[16].x - 10, b.segments[16].y + 8
    local rearHeadDist = sqrt((p.x - b.x)^2 + (p.y - b.y)^2)
    assert(rearHeadDist > 240, "test setup expects rear player headDist > 240, got " .. tostring(rearHeadDist))
    for _ = 1, 100 do if selectNextSkill(b, rearHeadDist, w, p) == "TAIL_WHIP" then twRear = twRear + 1 end end
    -- Player far in front of head: dist > 145, midDist > 165, pivDist > 185
    p.x, p.y = 220, 0
    for _ = 1, 100 do if selectNextSkill(b, 220, w, p) == "TAIL_WHIP" then twFarFront = twFarFront + 1 end end
    b.tailWhipCooldown = 120; p.x, p.y = 120, 0
    for _ = 1, 100 do if selectNextSkill(b, 120, w, p) == "TAIL_WHIP" then twFarCd = twFarCd + 1 end end
    assert(twClose >= 10 and twRear >= 12 and twFarFront == 0 and twFarCd == 0,
      string.format("TAIL_WHIP selection invalid (close=%d rear=%d farFront=%d onCd=%d)", twClose, twRear, twFarFront, twFarCd))

    -- Telegraph sweepDir propagation for both +1 and -1 via bossHazards.addTelegraph
    local seenPos, seenNeg = false, false
    for _, yOff in ipairs({ -120, 120 }) do
      resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
      b.facing = 1; b.tailWhipCooldown = 0; M.seedBodyBehindHead(b, 20)
      local pv0 = b.segments[10]
      p.x, p.y = pv0.x - 110, pv0.y + yOff
      w.bossTelegraphs = {}
      startAttack(w, p, b, "TAIL_WHIP", bossHazards, nil)
      assert(#w.bossTelegraphs == 1 and w.bossTelegraphs[1].sweepDir == b.tailWhipDir,
        string.format("SAND_TAIL_SWEEP sweepDir lost in addTelegraph (tel=%s boss=%s)", tostring(w.bossTelegraphs[1] and w.bossTelegraphs[1].sweepDir), tostring(b.tailWhipDir)))
      if b.tailWhipDir == 1 then seenPos = true else seenNeg = true end
    end
    assert(seenPos and seenNeg, "TAIL_WHIP sweepDir test must exercise both +1 and -1")

    -- F1 front-of-head turn-around: boss turns its back smoothly (max seg step <= 16 px/f across windup + sweep + 6f recovery), hits player, clears telegraph
    local twSfx = {}
    local twAudio = { play = function(n) twSfx[#twSfx + 1] = n end }
    resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.hp = b.maxHp; b.tailWhipCooldown = 0; b.facing = 1; M.seedBodyBehindHead(b, 20)
    p.x, p.y = b.segments[1].x + 110, b.segments[1].y; p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0
    w.bossTelegraphs = {}; w.bossProjectiles = {}
    startAttack(w, p, b, "TAIL_WHIP", bossHazards, twAudio)
    b.comboChainCount = 1 -- isolate single-skill test from random combo roll
    assert(b.actionState == "TAIL_WHIP_WINDUP" and b.actionTimer == 32 and b.tailWhipCooldown == 260, "F1 TAIL_WHIP windup mismatch")
    assert(#w.bossTelegraphs == 1 and w.bossTelegraphs[1].type == "SAND_TAIL_SWEEP" and w.bossTelegraphs[1].radius == 152
      and abs(w.bossTelegraphs[1].arcHalf - PI * 0.40) < 1e-4 and w.bossTelegraphs[1].sweepDir == b.tailWhipDir,
      "F1 SAND_TAIL_SWEEP telegraph mismatch")
    local psx, psy = snapshotSegs(b)
    for f = 1, 31 do
      M.update(w, p, b, 1.0, combat, bossHazards, twAudio, mockCam)
      bossHazards.update(w, p, 1.0, combat, nil, mockCam)
      assert(not hasNaN(b), "NaN during F1 TAIL_WHIP_WINDUP")
      checkMaxSegStep(b, psx, psy, 16.0, 20.0, "F1_WINDUP_f" .. tostring(f))
    end
    assert(b.segments[10].z >= 28 and b.segments[16].z >= 56 and (b.tailWhipTension or 0) >= 0.90,
      string.format("F1 TAIL_WHIP_WINDUP tail elevation/tension invalid (z10=%.1f z16=%.1f tt=%.2f)", b.segments[10].z or 0, b.segments[16].z or 0, b.tailWhipTension or 0))
    M.update(w, p, b, 1.0, combat, bossHazards, twAudio, mockCam)
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    checkMaxSegStep(b, psx, psy, 16.0, 20.0, "F1_WINDUP_f32")
    assert(cos(b.angle - b.tailWhipCenterAng) < -0.65,
      string.format("F1 TAIL_WHIP must turn head away from player (cos=%.3f)", cos(b.angle - b.tailWhipCenterAng)))
    assert(b.actionState == "TAIL_WHIP" and #w.bossTelegraphs == 0, "F1 TAIL_WHIP must clear telegraph on sweep start")
    for f = 1, 14 do
      M.update(w, p, b, 1.0, combat, bossHazards, twAudio, mockCam)
      bossHazards.update(w, p, 1.0, combat, nil, mockCam)
      assert(not hasNaN(b), "NaN during F1 TAIL_WHIP")
      checkMaxSegStep(b, psx, psy, 16.0, 42.0, "F1_SWEEP_f" .. tostring(f))
    end
    local expWhipDmg = floor((b.dmg or M.CONFIG.damage) * 0.55 + 0.5)
    local dealtWhipDmg = p.maxHp - p.hp
    assert(dealtWhipDmg > 0 and dealtWhipDmg <= expWhipDmg and (p.bossIFrames or 0) > 0,
      string.format("F1 TAIL_WHIP arc hit expected 1..%d dmg with bossIFrames, got %d (iFrames=%s)", expWhipDmg, dealtWhipDmg, tostring(p.bossIFrames)))
    assert(#w.bossProjectiles == 0, "F1 TAIL_WHIP must NOT spawn pincer shards")
    local sawRumble, sawSnapW, sawThudW = false, false, false
    for _, sn in ipairs(twSfx) do
      if sn == "worm_burrow_rumble" then sawRumble = true
      elseif sn == "worm_bite_snap" then sawSnapW = true
      elseif sn == "altar_stone_thud" then sawThudW = true end
    end
    assert(sawRumble and sawSnapW and sawThudW, "TAIL_WHIP missing required SFX")
    for f = 1, 12 do
      M.update(w, p, b, 1.0, combat, bossHazards, twAudio, mockCam)
      bossHazards.update(w, p, 1.0, combat, nil, mockCam)
      local maxT = (b.actionState == "RECOVERY") and 16.0 or 42.0
      checkMaxSegStep(b, psx, psy, 16.0, maxT, "F1_REC_f" .. tostring(f))
    end
    assert(b.actionState == "RECOVERY" and b.actionTimer <= 40 and (b.tailWhipTension or 0) == 0,
      "F1 TAIL_WHIP must end in RECOVERY <= 40f (got " .. tostring(b.actionState) .. "/" .. tostring(b.actionTimer) .. ")")

    -- Dodge outside arc, dash immunity & Kael stealth immunity
    for _, caseName in ipairs({ "dodge", "dash", "stealth" }) do
      resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
      b.facing = 1; M.seedBodyBehindHead(b, 20)
      local pv = b.segments[10]
      p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0; p.dashDuration = 0; p.invisTimer = 0; p.characterKey = "KNIGHT"
      p.x, p.y = pv.x - 110, pv.y
      startAttack(w, p, b, "TAIL_WHIP", bossHazards, nil)
      b.comboChainCount = 1
      if caseName == "dodge" then
        p.x = b.tailWhipPivotX + cos(b.tailWhipAwayAng) * 140
        p.y = b.tailWhipPivotY + sin(b.tailWhipAwayAng) * 140 -- outside 144° arc on head side
      elseif caseName == "dash" then
        p.dashDuration = 64
      elseif caseName == "stealth" then
        p.characterKey = "ROGUE"; p.invisTimer = 68
      end
      stepFrames(60)
      assert(p.hp == p.maxHp, "F1 TAIL_WHIP must deal 0 dmg in case: " .. caseName .. " (got " .. tostring(p.maxHp - p.hp) .. ")")
      p.dashDuration = 0; p.invisTimer = 0; p.characterKey = "KNIGHT"
    end
    p.iFrames = 999999; p.bossIFrames = 999999

    -- F2 TAIL_WHIP: 24f windup (r=168), 16f sweep, 3 SANDSTONE_SHARD + 2 BILE_SHARD spawned at apex near centerAng, RECOVERY <= 28f
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    b.hp = floor(b.maxHp * 0.40); b.tailWhipCooldown = 0; b.facing = 1; M.seedBodyBehindHead(b, 20)
    local pv2 = b.segments[10]
    p.x, p.y = pv2.x - 130, pv2.y + 15
    w.bossTelegraphs = {}; w.bossProjectiles = {}
    startAttack(w, p, b, "TAIL_WHIP", bossHazards, nil)
    b.comboChainCount = 1 -- isolate single-skill test from random combo roll
    assert(b.actionState == "TAIL_WHIP_WINDUP" and b.actionTimer == 28 and b.tailWhipCooldown == 220, "F2 TAIL_WHIP windup mismatch")
    assert(#w.bossTelegraphs == 1 and w.bossTelegraphs[1].radius == 168 and w.bossTelegraphs[1].sweepDir == b.tailWhipDir, "F2 SAND_TAIL_SWEEP radius/sweepDir mismatch")
    local psx2, psy2 = snapshotSegs(b)
    local checkedApexAng = false
    for f = 1, 44 do
      M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
      bossHazards.update(w, p, 1.0, combat, nil, mockCam)
      assert(not hasNaN(b), "NaN during F2 TAIL_WHIP")
      local maxT = (b.actionState == "TAIL_WHIP_WINDUP") and 24.0 or 42.0
      checkMaxSegStep(b, psx2, psy2, 16.0, maxT, "F2_f" .. tostring(f))
      if b.tailWhipDidSnap and not checkedApexAng then
        checkedApexAng = true
        assert(abs(wrapAngleDiff((b.tailWhipTipAng or 0) - b.tailWhipCenterAng)) <= 0.25,
          string.format("F2 TAIL_WHIP apex tip not near centerAng (diff=%.3f)", wrapAngleDiff((b.tailWhipTipAng or 0) - b.tailWhipCenterAng)))
      end
    end
    assert(checkedApexAng, "F2 TAIL_WHIP apex never triggered")
    local sandCnt, bileCnt = 0, 0
    for i = 1, #w.bossProjectiles do
      local bp = w.bossProjectiles[i]
      if bp.type == "SANDSTONE_SHARD" then sandCnt = sandCnt + 1
      elseif bp.type == "BILE_SHARD" then bileCnt = bileCnt + 1 end
    end
    assert(sandCnt == 3 and bileCnt == 2,
      string.format("F2 TAIL_WHIP pincer snap must spawn 3 SANDSTONE + 2 BILE shards (got %d/%d)", sandCnt, bileCnt))
    for f = 1, 6 do
      M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
      checkMaxSegStep(b, psx2, psy2, 16.0, 16.0, "F2_REC_f" .. tostring(f))
    end
    assert(b.actionState == "RECOVERY" and b.actionTimer <= 28 and not hasNaN(b),
      "F2 TAIL_WHIP must end in RECOVERY <= 28f (got " .. tostring(b.actionState) .. "/" .. tostring(b.actionTimer) .. ")")

    -- Passive SAND_TAIL_SWEEP telegraph must not deal rogue damage on expiry
    p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0
    w.bossTelegraphs = {}; w.bossProjectiles = {}
    bossHazards.addTelegraph(w, { type = "SAND_TAIL_SWEEP", x = p.x, y = p.y, angle = 0, arcHalf = PI * 0.40, sweepDir = -1, radius = 168, timer = 1, maxTimer = 24, damage = 999, boss = b })
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    assert(p.hp == p.maxHp and #w.bossTelegraphs == 0, "SAND_TAIL_SWEEP must be passive on telegraph expiry")
    p.iFrames = 999999; p.bossIFrames = 999999

    -- Offscreen hazardsRenderer check: zero triangulation & balanced vg stack for SAND_TAIL_SWEEP via real addTelegraph
    local hazardsRenderer = require("src.render.hazardsRenderer")
    local vgMod2 = require("src.render.vg")
    local lg = love.graphics
    local prevC = lg.getCanvas()
    local twC = lg.newCanvas(512, 512, { msaa = 0, dpiscale = 1 })
    local origTri = love.math.triangulate
    local triCalls = 0
    love.math.triangulate = function(...) triCalls = triCalls + 1; return origTri(...) end
    local okTw, errTw = pcall(function()
      lg.setCanvas({ twC, stencil = true })
      lg.clear(0, 0, 0, 1); lg.origin(); lg.translate(256, 256)
      local twCam = { x = -256, y = -256, camViewW = 512, camViewH = 512 }
      local twW = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
      bossHazards.addTelegraph(twW, { type = "SAND_TAIL_SWEEP", x = -90, y = 0, angle = 2.6, arcHalf = PI * 0.40, sweepDir = 1, radius = 152, timer = 10, maxTimer = 32, isPhase2 = false, morph = 0 })
      bossHazards.addTelegraph(twW, { type = "SAND_TAIL_SWEEP", x = 90, y = 0, angle = -0.5, arcHalf = PI * 0.40, sweepDir = -1, radius = 168, timer = 2, maxTimer = 28, isPhase2 = true, morph = 1 })
      assert(twW.bossTelegraphs[1].sweepDir == 1 and twW.bossTelegraphs[2].sweepDir == -1, "addTelegraph dropped sweepDir")
      vgMod2.reset()
      local sp0, sd0 = vgMod2.getStackDepth()
      hazardsRenderer.drawGroundHazards(twW, 45, twCam)
      local sp1, sd1 = vgMod2.getStackDepth()
      assert(sp1 == sp0 and sd1 == sd0, "vg stack leak drawing SAND_TAIL_SWEEP")
      assert(triCalls == 0, "SAND_TAIL_SWEEP triggered love.math.triangulate " .. tostring(triCalls) .. " times")
    end)
    love.math.triangulate = origTri
    vgMod2.reset()
    lg.setCanvas(prevC and { prevC, stencil = true } or nil)
    twC:release()
    assert(okTw, "SAND_TAIL_SWEEP render check failed: " .. tostring(errTw))
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  end

  -- Fase 27: SANDSTONE_OUTCROP (cap 2/3, soft push, shard block/crack/shatter, SERPENT_COIL_DASH proactive stagger 135f, cleanup, zero-tri draw)
  do
    local propsRen = require("src.render.bosses.apophisPropsRenderer")
    local vgMod2 = require("src.render.vg")
    resetCluster(); clearOutcrops(w, b, combat)
    b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.outcropCooldown = 0; p.x, p.y = 400, 400
    assert(spawnOutcrop(w, p, b, 0, 0, combat, nil) ~= nil, "F1 outcrop #1 must spawn")
    assert(b.outcropCooldown == 180, "outcropCooldown must be set to 180 after spawn")
    assert(spawnOutcrop(w, p, b, 0, 0, combat, nil) == nil, "outcropCooldown must block immediate second spawn")
    b.outcropCooldown = 0
    assert(spawnOutcrop(w, p, b, 0, 0, combat, nil) ~= nil and #b.outcrops == 2, "F1 outcrop #2 must spawn")
    b.outcropCooldown = 0
    assert(spawnOutcrop(w, p, b, 0, 0, combat, nil) == nil and #b.outcrops == 2, "F1 must cap outcrops at 2")

    -- F2 allows up to 3 outcrops
    b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0; b.outcropCooldown = 0
    assert(spawnOutcrop(w, p, b, 0, 0, combat, nil) ~= nil and #b.outcrops == 3, "F2 must allow 3rd outcrop")
    b.outcropCooldown = 0
    assert(spawnOutcrop(w, p, b, 0, 0, combat, nil) == nil and #b.outcrops == 3, "F2 must cap outcrops at 3")

    -- Soft push collision (walk pushed out, exact center pushed out, dash bypasses)
    local ocTest = b.outcrops[1]
    ocTest.eruptTimer = 0
    p.x, p.y = ocTest.x + 8, ocTest.y; p.dashDuration = 0; p.isPhasing = false
    updateOutcrops(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    assert(sqrt((p.x - ocTest.x)^2 + (p.y - ocTest.y)^2) >= ocTest.radius + (p.radius or 14) - 0.5,
      "Outcrop must softly push walking player outward")
    p.x, p.y = ocTest.x, ocTest.y; p.dashDuration = 0; p.isPhasing = false
    M.resolveOutcropPlayerCollision(w, p, b)
    assert(sqrt((p.x - ocTest.x)^2 + (p.y - ocTest.y)^2) >= ocTest.radius + (p.radius or 14) - 0.5,
      "Outcrop must push player out even from exact center (0,0 offset)")
    p.x, p.y = ocTest.x + 8, ocTest.y; p.dashDuration = 12
    updateOutcrops(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    assert(abs(p.x - (ocTest.x + 8)) < 0.1, "Outcrop must allow dashing player through")
    p.dashDuration = 0

    -- Simultaneous shard hit on outcrop & player behind it via bossHazards.update -> outcrop absorbs, 0 player damage
    do
      local prevBoss = w.currentBoss
      local prevHp, prevIf, prevBif = p.hp, p.iFrames, p.bossIFrames
      local prevInvis, prevPhase = p.invisTimer, p.isPhasing
      w.currentBoss = b; b.dead = false
      p.hp = p.maxHp or 200; p.iFrames = 0; p.bossIFrames = 0; p.invisTimer = 0; p.isPhasing = false
      p.x, p.y = ocTest.x + 12, ocTest.y
      ocTest.hitsTaken = 0; ocTest.maxHits = 2; ocTest.dead = false
      w.bossProjectiles = {
        { type = "SANDSTONE_SHARD", x = ocTest.x + 10, y = ocTest.y, vx = 1, vy = 0, radius = 8.5, damage = 25, life = 50, owner = b },
      }
      bossHazards.update(w, p, 1.0, combat, nil, mockCam)
      assert(#w.bossProjectiles == 0 and ocTest.hitsTaken == 1 and p.hp == (p.maxHp or 200),
        "Outcrop must absorb SANDSTONE_SHARD in bossHazards.update before it can damage player")
      ocTest.hitsTaken = 0
      w.currentBoss = prevBoss
      p.hp, p.iFrames, p.bossIFrames = prevHp, prevIf, prevBif
      p.invisTimer, p.isPhasing = prevInvis, prevPhase
    end

    -- Shard absorption: 1st cracks, 2nd shatters
    w.bossProjectiles = {
      { type = "SANDSTONE_SHARD", x = ocTest.x + 12, y = ocTest.y, vx = 0, vy = 0, radius = 8.5, damage = 10, life = 50, owner = b },
    }
    updateOutcrops(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    assert(#w.bossProjectiles == 0 and ocTest.hitsTaken == 1 and not ocTest.dead, "1st shard must crack outcrop")
    w.bossProjectiles = {
      { type = "BILE_SHARD", x = ocTest.x + 10, y = ocTest.y, vx = 0, vy = 0, radius = 7.5, damage = 10, life = 50, owner = b },
    }
    updateOutcrops(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    assert(#w.bossProjectiles == 0 and ocTest.dead == true and #b.outcrops == 2, "2nd shard must shatter outcrop")

    -- Offscreen zero-tri drawOutcrops check
    b.outcrops[1].hitsTaken = 1; b.outcrops[1].eruptTimer = 0
    b.outcrops[2].eruptTimer = 7
    local lg = love.graphics
    local prevC = lg.getCanvas()
    local ocC = lg.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })
    local origTri = love.math.triangulate
    local triCalls = 0
    love.math.triangulate = function(...) triCalls = triCalls + 1; return origTri(...) end
    local okOc, errOc = pcall(function()
      lg.setCanvas({ ocC, stencil = true }); lg.clear(0, 0, 0, 1); lg.origin(); lg.translate(256, 128)
      vgMod2.reset()
      local sp0, sd0 = vgMod2.getStackDepth()
      propsRen.drawOutcrops(b, 45, 1.0)
      local sp1, sd1 = vgMod2.getStackDepth()
      assert(sp1 == sp0 and sd1 == sd0, "vg stack leak in drawOutcrops")
      assert(triCalls == 0, "drawOutcrops triggered love.math.triangulate " .. tostring(triCalls) .. " times")
    end)
    love.math.triangulate = origTri
    vgMod2.reset()
    lg.setCanvas(prevC and { prevC, stencil = true } or nil)
    ocC:release()
    assert(okOc, "drawOutcrops check failed: " .. tostring(errOc))

    -- SERPENT_COIL_DASH crashing into outcrop shatters it & forces STAGGERED_EXPOSED (135f, +35%, mitigation=0)
    resetCluster(); clearOutcrops(w, b, combat)
    b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.x, b.y = 0, 0; b.facing = 1; b.angle = 0; M.seedBodyBehindHead(b, 20)
    b.outcrops = { { id = 939999, x = 58, y = 0, radius = 28, life = 900, maxLife = 900, eruptTimer = 0, eruptMaxTimer = 14, hitsTaken = 0, maxHits = 2, isPhase2 = false, seed = 1.0, dead = false } }
    b.actionState = "SERPENT_COIL_DASH"; b.actionTimer = 30; b.maxActionTimer = 38
    b.coilDashAngle = 0; b.coilPassesLeft = 2; b.damageMitigation = 0.45; b.coilDashHit = false; b.coilShardStage = 0
    w.bossShockwaves = {}; p.x, p.y = 320, 0
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    assert(b.actionState == "STAGGERED_EXPOSED" and b.actionTimer == 135 and b.damageMitigation == 0
      and abs(b.damageTakenMult - 1.35) < 1e-3 and #b.outcrops == 0,
      string.format("COIL_DASH outcrop impact mismatch: st=%s t=%s mit=%s mult=%s rem=%d",
        tostring(b.actionState), tostring(b.actionTimer), tostring(b.damageMitigation), tostring(b.damageTakenMult), #b.outcrops))
    local sawOcWave = false
    for i = 1, #w.bossShockwaves do if w.bossShockwaves[i].maxRadius == 210 then sawOcWave = true end end
    assert(sawOcWave == true, "COIL_DASH outcrop impact must emit shockwave (maxRadius=210)")

    -- hordeRenderer.draw interleave check with boss.hitFlash = 7: props MUST remain visible & zero vg stack leak
    do
      local hr = require("src.render.hordeRenderer")
      hr.init()
      local prevBoss = w.currentBoss
      local prevFlash, prevState, prevX, prevY = b.hitFlash, b.actionState, b.x, b.y
      local prevOc, prevEggs = b.outcrops, b.activeEggs
      w.currentBoss = b; b.dead = false; b.actionState = "CHASE"; b.hitFlash = 7
      b.x, b.y = 140, 0; M.seedBodyBehindHead(b, 20)
      local testCam = { x = -256, y = -128, camViewW = 512, camViewH = 256, viewW = 512, viewH = 256 }
      local interOpts = { theme = "SANDWORM", drawPlayerFn = function() end, playerOnly = true }
      local hrC = lg.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })
      local okHr, errHr = pcall(function()
        local function countPropPixels()
          lg.setCanvas({ hrC, stencil = true }); lg.clear(0, 0, 0, 0); lg.origin(); lg.translate(256, 128)
          vgMod2.reset()
          local sp0, sd0 = vgMod2.getStackDepth()
          hr.draw(w, p, testCam, 45, interOpts)
          local sp1, sd1 = vgMod2.getStackDepth()
          assert(sp1 == sp0 and sd1 == sd0, "vg stack leak in hordeRenderer.draw with Apophis props")
          vgMod2.reset(); lg.setCanvas()
          local img = hrC:newImageData()
          local cnt = 0
          for py = 90, 175, 2 do
            for px = 40, 185, 2 do
              local _, _, _, a = img:getPixel(px, py)
              if a > 0.15 then cnt = cnt + 1 end
            end
          end
          img:release()
          return cnt
        end
        b.outcrops = {}; b.activeEggs = {}
        local baseCnt = countPropPixels()
        b.outcrops = { { id = 939100, x = -110, y = 10, radius = 28, life = 900, maxLife = 900, eruptTimer = 0, eruptMaxTimer = 14, hitsTaken = 0, maxHits = 2, isPhase2 = false, seed = 1.0, dead = false } }
        b.activeEggs = { { id = 919100, x = -175, y = 14, z = 0, radius = 18, eggState = "LANDED", eggResolved = false, isPhase2 = false, hatchTimer = 60, hatchMaxTimer = 108, hp = 100, maxHp = 100, dead = false, seed = 1.0 } }
        local withCnt = countPropPixels()
        assert(withCnt > baseCnt + 100, string.format("Eggs/outcrops disappeared while boss.hitFlash=7 (with=%d base=%d)", withCnt, baseCnt))
      end)
      vgMod2.reset()
      lg.setCanvas(prevC and { prevC, stencil = true } or nil)
      hrC:release()
      w.currentBoss = prevBoss
      b.hitFlash, b.actionState, b.x, b.y = prevFlash, prevState, prevX, prevY
      b.outcrops, b.activeEggs = prevOc, prevEggs
      assert(okHr, "hordeRenderer.draw Apophis hitFlash/props check failed: " .. tostring(errHr))
    end

    -- clearPropsForTransition removes both activeEggs and outcrops
    b.outcrops = { { id = 939997, x = 120, y = 0, radius = 28, life = 900, maxLife = 900, eruptTimer = 0, eruptMaxTimer = 14, hitsTaken = 0, maxHits = 2, isPhase2 = false, seed = 0.5, dead = false } }
    b.activeEggs = { { id = 919997, x = -60, y = 0, z = 0, radius = 18, eggState = "LANDED", eggResolved = false, isPhase2 = false, hp = 100, maxHp = 100, dead = false } }
    M.clearPropsForTransition(w, b, combat)
    assert(#b.outcrops == 0 and #b.activeEggs == 0, "clearPropsForTransition must clear activeEggs and outcrops")

    -- cleanupEntities removes all outcrops
    b.outcrops = { { id = 939998, x = 120, y = 0, radius = 28, life = 900, maxLife = 900, eruptTimer = 0, eruptMaxTimer = 14, hitsTaken = 0, maxHits = 2, isPhase2 = false, seed = 0.5, dead = false } }
    M.cleanupEntities(w, b, combat)
    assert(#b.outcrops == 0, "cleanupEntities must clear all active outcrops")
    spawnBodyHitNodes(b, w)
    syncBodyHitNodes(b)
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  end

  -- Fase 28: SERPENT_RING (P2-only selection, RING_WINDUP, 295° coil + converging BILE_SHARDs, dash bypass, RING_LUNGE hit/escape stagger, zero-tri SAND_RING_GAP)
  do
    -- Selection: P2 only, cooldown=0, dist<=320, visible
    resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.ringCooldown = 0; b.tailWhipCooldown = 9999; b.quicksandCooldown = 9999; b.broodCooldown = 9999; b.cataclysmCooldown = 9999
    b.x, b.y = 0, 0; p.x, p.y = 180, 0; p.invisTimer = 0; p.characterKey = "KNIGHT"
    local rP1, rP2, rCd, rStealth = 0, 0, 0, 0
    for _ = 1, 80 do if selectNextSkill(b, 180, w, p) == "SERPENT_RING" then rP1 = rP1 + 1 end end
    b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    for _ = 1, 100 do if selectNextSkill(b, 180, w, p) == "SERPENT_RING" then rP2 = rP2 + 1 end end
    b.ringCooldown = 300
    for _ = 1, 80 do if selectNextSkill(b, 180, w, p) == "SERPENT_RING" then rCd = rCd + 1 end end
    b.ringCooldown = 0; p.characterKey = "ROGUE"; p.invisTimer = 60
    for _ = 1, 80 do if selectNextSkill(b, 180, w, p) == "SERPENT_RING" then rStealth = rStealth + 1 end end
    p.invisTimer = 0; p.characterKey = "KNIGHT"
    assert(rP1 == 0 and rP2 >= 8 and rCd == 0 and rStealth == 0,
      string.format("SERPENT_RING selection invalid (p1=%d p2=%d cd=%d stealth=%d)", rP1, rP2, rCd, rStealth))

    -- Full lifecycle: RING_WINDUP -> SERPENT_RING (shards + contact dmg) -> RING_LUNGE (escape -> STAGGERED 75f)
    local rSfx = {}
    local rAudio = { play = function(n) rSfx[#rSfx + 1] = n end }
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    b.hp = floor(b.maxHp * 0.40); b.ringCooldown = 0; b.x, b.y = -190, 0; b.facing = 1; M.seedBodyBehindHead(b, 20)
    p.x, p.y = 0, 0; p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0; p.dashDuration = 0
    w.bossTelegraphs = {}; w.bossProjectiles = {}
    startAttack(w, p, b, "SERPENT_RING", bossHazards, rAudio)
    assert(b.actionState == "RING_WINDUP" and b.actionTimer == 28 and b.ringCooldown == 660, "RING_WINDUP init mismatch")
    assert(#w.bossTelegraphs == 1 and w.bossTelegraphs[1].type == "SAND_RING_GAP" and w.bossTelegraphs[1].radius == 175, "SAND_RING_GAP telegraph mismatch")
    -- Step through windup
    for _ = 1, 28 do
      M.update(w, p, b, 1.0, combat, bossHazards, rAudio, mockCam)
      bossHazards.update(w, p, 1.0, combat, nil, mockCam)
      assert(not hasNaN(b), "NaN in RING_WINDUP")
    end
    assert(b.actionState == "SERPENT_RING" and b.damageMitigation == 0.35 and b.isTargetable == true, "SERPENT_RING state mismatch")
    -- Escape outside ring through gap while keeping shards counted
    p.x, p.y = -240, -140
    local maxShards = 0
    for _ = 1, 72 do
      M.update(w, p, b, 1.0, combat, bossHazards, rAudio, mockCam)
      bossHazards.update(w, p, 1.0, combat, nil, mockCam)
      local bCnt = 0
      for j = 1, #w.bossProjectiles do if w.bossProjectiles[j].type == "BILE_SHARD" then bCnt = bCnt + 1 end end
      if bCnt > maxShards then maxShards = bCnt end
      assert(not hasNaN(b), "NaN in SERPENT_RING")
    end
    assert(maxShards >= 6, "SERPENT_RING must fire converging dorsal BILE_SHARDs (max seen=" .. tostring(maxShards) .. ")")
    assert(b.actionState == "RING_LUNGE" and #w.bossTelegraphs == 0, "RING_LUNGE must clear SAND_RING_GAP telegraph")
    for _ = 1, 26 do
      M.update(w, p, b, 1.0, combat, bossHazards, rAudio, mockCam)
      assert(not hasNaN(b), "NaN in RING_LUNGE")
    end
    assert(b.actionState == "STAGGERED_EXPOSED" and b.actionTimer == 75,
      "Escaped RING_LUNGE whiff must enter STAGGERED_EXPOSED(75), got " .. tostring(b.actionState) .. "/" .. tostring(b.actionTimer))
    local sawRingRumble, sawRingSnap = false, false
    for _, sn in ipairs(rSfx) do
      if sn == "worm_burrow_rumble" then sawRingRumble = true
      elseif sn == "worm_bite_snap" then sawRingSnap = true end
    end
    assert(sawRingRumble and sawRingSnap, "SERPENT_RING missing required SFX")

    -- Contact dash-bypass vs non-dash hit + RING_LUNGE hit -> RECOVERY(22)
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    b.hp = floor(b.maxHp * 0.40); b.ringCooldown = 0; b.x, b.y = -175, 0; b.facing = 1; M.seedBodyBehindHead(b, 20)
    w.bossTelegraphs = {}; w.bossProjectiles = {}
    startAttack(w, p, b, "SERPENT_RING", bossHazards, nil)
    b.comboChainCount = 1 -- isolate single-skill test from random combo roll
    for _ = 1, 28 do M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam) end
    -- Dash right on top of Apófis's head during SERPENT_RING -> 0 dmg
    p.x, p.y = b.x, b.y; p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0; p.dashDuration = 20
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    assert(p.hp == p.maxHp, "Dash must bypass SERPENT_RING body contact damage")
    -- Non-dash contact -> takes damage
    p.dashDuration = 0; p.x, p.y = b.x, b.y
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    assert(p.hp < p.maxHp, "Non-dash contact with SERPENT_RING wall must deal damage")
    -- Jump to center for RING_LUNGE hit -> RECOVERY(22)
    p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0; p.x, p.y = b.ringCx, b.ringCy
    for _ = 1, 98 do
      if b.actionState == "RING_LUNGE" or b.actionState == "SERPENT_RING" then
        M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
      else
        break
      end
    end
    assert(p.hp < p.maxHp and b.actionState == "RECOVERY",
      "RING_LUNGE hitting hero at center must deal dmg and recover (hp=" .. tostring(p.hp) .. " st=" .. tostring(b.actionState) .. ")")

    -- Passive SAND_RING_GAP telegraph must not deal damage on expiry + zero-tri draw check
    p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0
    w.bossTelegraphs = {}; w.bossProjectiles = {}
    bossHazards.addTelegraph(w, { type = "SAND_RING_GAP", x = p.x, y = p.y, radius = 175, angle = PI, sweepDir = 1, gapAng = PI - 0.567, gapHalf = 0.567, timer = 1, maxTimer = 100, damage = 999, boss = b })
    bossHazards.update(w, p, 1.0, combat, nil, mockCam)
    assert(p.hp == p.maxHp and #w.bossTelegraphs == 0, "SAND_RING_GAP must be passive on telegraph expiry")
    p.iFrames = 999999; p.bossIFrames = 999999

    local hazardsRenderer = require("src.render.hazardsRenderer")
    local vgMod2 = require("src.render.vg")
    local lg = love.graphics
    local prevC = lg.getCanvas()
    local rgC = lg.newCanvas(512, 512, { msaa = 0, dpiscale = 1 })
    local origTri = love.math.triangulate
    local triCalls = 0
    love.math.triangulate = function(...) triCalls = triCalls + 1; return origTri(...) end
    local okRg, errRg = pcall(function()
      lg.setCanvas({ rgC, stencil = true }); lg.clear(0, 0, 0, 1); lg.origin(); lg.translate(256, 256)
      local rgCam = { x = -256, y = -256, camViewW = 512, camViewH = 512 }
      local rgW = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
      rgW.bossTelegraphs = {
        { type = "SAND_RING_GAP", x = 0, y = 0, radius = 175, angle = PI, sweepDir = 1, gapAng = PI - 0.567, gapHalf = 0.567, windupFrames = 28, ringFrames = 72, timer = 52, maxTimer = 100, isPhase2 = true, morph = 1 },
      }
      vgMod2.reset()
      local sp0, sd0 = vgMod2.getStackDepth()
      hazardsRenderer.drawGroundHazards(rgW, 45, rgCam)
      local sp1, sd1 = vgMod2.getStackDepth()
      assert(sp1 == sp0 and sd1 == sd0, "vg stack leak drawing SAND_RING_GAP")
      assert(triCalls == 0, "SAND_RING_GAP triggered love.math.triangulate " .. tostring(triCalls) .. " times")
    end)
    love.math.triangulate = origTri
    vgMod2.reset()
    lg.setCanvas(prevC and { prevC, stencil = true } or nil)
    rgC:release()
    assert(okRg, "SAND_RING_GAP render check failed: " .. tostring(errRg))
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  end

  -- Fase 29: Chained combos & F1->F2 escalation (comboNext, chain cap <= 1, stealth/stagger/outcrop/P2 abort)
  do
    -- F1 Monte Carlo: SERPENT_COIL_DASH->ACID_BILE_BARRAGE (fast_bile, 3 globs) & TAIL_WHIP->AMBUSH_BREACH (fast_breach)
    local f1CoilHits, f1WhipHits = 0, 0
    for _ = 1, 200 do
      resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
      b.comboChainCount = 0; b.comboNext = nil; p.invisTimer = 0; p.characterKey = "KNIGHT"
      if tryTriggerCombo(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil) then
        f1CoilHits = f1CoilHits + 1
        assert(b.actionState == "BILE_WINDUP" and b.bileCount == 3 and b.comboBileFan == true and b.comboChainCount == 1,
          "F1 COIL_DASH combo must enter fast 3-glob ACID_BILE_BARRAGE")
        -- Second consecutive combo must ALWAYS be blocked
        assert(tryTriggerCombo(w, p, b, "ACID_BILE_BARRAGE", bossHazards, nil) == false and b.comboChainCount == 1,
          "comboChainCount must never exceed 1")
      end
      resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
      b.comboChainCount = 0; b.comboNext = nil
      if tryTriggerCombo(w, p, b, "TAIL_WHIP", bossHazards, nil) then
        f1WhipHits = f1WhipHits + 1
        assert(b.actionState == "BURROW_DIVE" and b.actionTimer == 16 and b.breachChainsLeft == 1 and b.comboChainCount == 1,
          "F1 TAIL_WHIP combo must enter fast 1-chain AMBUSH_BREACH")
      end
    end
    assert(f1CoilHits >= 35 and f1CoilHits <= 90 and f1WhipHits >= 35 and f1WhipHits <= 90,
      string.format("F1 combo chance ~30%% out of expected range (coil=%d/200 whip=%d/200)", f1CoilHits, f1WhipHits))

    -- F2 Monte Carlo: DUNE_LEAP->AMBUSH_BREACH, SERPENT_RING->QUICKSAND_MAW (cd=0) / DUNE_LEAP (cd>0), TAIL_WHIP->COIL_DASH (1 pass)
    local f2LeapHits, f2RingQHits, f2RingLHits, f2WhipHits = 0, 0, 0, 0
    for _ = 1, 200 do
      resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
      b.comboChainCount = 0; b.comboNext = nil; p.invisTimer = 0; p.characterKey = "KNIGHT"
      if tryTriggerCombo(w, p, b, "DUNE_LEAP", bossHazards, nil) then
        f2LeapHits = f2LeapHits + 1
        assert(b.actionState == "BURROW_DIVE" and b.breachChainsLeft == 1 and b.comboChainCount == 1,
          "F2 DUNE_LEAP combo must enter 1-chain AMBUSH_BREACH")
      end
      resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
      b.comboChainCount = 0; b.comboNext = nil; b.quicksandCooldown = 0
      if tryTriggerCombo(w, p, b, "SERPENT_RING", bossHazards, nil) then
        f2RingQHits = f2RingQHits + 1
        assert(b.actionState == "QUICKSAND_WINDUP" and b.quicksandShort == true and b.quicksandMaw.maxTimer == 120,
          "F2 SERPENT_RING combo (cd=0) must enter short QUICKSAND_MAW (120f)")
      end
      resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
      b.comboChainCount = 0; b.comboNext = nil; b.quicksandCooldown = 300
      if tryTriggerCombo(w, p, b, "SERPENT_RING", bossHazards, nil) then
        f2RingLHits = f2RingLHits + 1
        assert(b.actionState == "LEAP_WINDUP" and b.comboChainCount == 1,
          "F2 SERPENT_RING combo (cd>0) must fall back to DUNE_LEAP")
      end
      resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
      b.comboChainCount = 0; b.comboNext = nil
      if tryTriggerCombo(w, p, b, "TAIL_WHIP", bossHazards, nil) then
        f2WhipHits = f2WhipHits + 1
        assert(b.actionState == "COIL_DASH_WINDUP" and b.coilPassesLeft == 1 and b.comboChainCount == 1,
          "F2 TAIL_WHIP combo must enter 1-pass fast SERPENT_COIL_DASH")
      end
    end
    assert(f2LeapHits >= 62 and f2RingQHits >= 62 and f2RingLHits >= 62 and f2WhipHits >= 62,
      string.format("F2 combo chance ~45%% too low (leap=%d ringQ=%d ringL=%d whip=%d)", f2LeapHits, f2RingQHits, f2RingLHits, f2WhipHits))

    -- Stealth aborts combo & clears comboNext
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    b.comboNext = "DUNE_LEAP"; b.comboChainCount = 0
    p.characterKey = "ROGUE"; p.invisTimer = 60
    assert(tryTriggerCombo(w, p, b, "TAIL_WHIP", bossHazards, nil) == false
      and b.comboNext == nil and b.comboChainCount == 0, "Kael stealth must abort & clear pending combo")
    p.invisTimer = 0; p.characterKey = "KNIGHT"

    -- Stagger & Recovery clear combo state cleanly
    b.comboNext = "ACID_BILE_BARRAGE"; b.comboMode = "fast_bile"; b.comboChainCount = 1
    enterStateStaggered(b, 60)
    assert(b.comboNext == nil and b.comboMode == nil and b.comboChainCount == 0, "enterStateStaggered must clear combo state")
    b.comboNext = "AMBUSH_BREACH"; b.comboMode = "fast_breach"; b.comboChainCount = 1
    enterStateRecovery(b, 24, 18)
    assert(b.comboNext == nil and b.comboMode == nil and b.comboChainCount == 0, "enterStateRecovery must clear combo state")

    -- CHASE honors pre-queued e.comboNext once (respects chain cap <= 1)
    resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.actionState = "CHASE"; b.skillCooldown = 1; b.comboNext = "ACID_BILE_BARRAGE"; b.comboMode = "fast_bile"; b.comboChainCount = 0
    p.x, p.y = 220, 0
    stepFrames(1)
    assert(b.actionState == "BILE_WINDUP" and b.bileCount == 3 and b.comboNext == nil and b.comboChainCount == 1,
      "CHASE must consume e.comboNext once and bump comboChainCount to 1")

    -- Outcrop stagger cancels any pending combo without follow-up
    resetCluster(); clearOutcrops(w, b, combat)
    b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.x, b.y = 0, 0; b.facing = 1; b.angle = 0; M.seedBodyBehindHead(b, 20)
    b.outcrops = { { id = 949999, x = 58, y = 0, radius = 28, life = 900, maxLife = 900, eruptTimer = 0, eruptMaxTimer = 14, hitsTaken = 0, maxHits = 2, isPhase2 = false, seed = 1.0, dead = false } }
    b.actionState = "SERPENT_COIL_DASH"; b.actionTimer = 30; b.maxActionTimer = 38
    b.coilDashAngle = 0; b.coilPassesLeft = 1; b.comboNext = "ACID_BILE_BARRAGE"; b.comboChainCount = 0
    p.x, p.y = 320, 0
    M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
    assert(b.actionState == "STAGGERED_EXPOSED" and b.actionTimer == 135 and b.comboNext == nil and b.comboChainCount == 0,
      "Outcrop stagger must cancel pending combo")

    -- P2 transition aborts pending combo
    resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.cinematicCompletedPhase = 2; b.hp = floor(b.maxHp * 0.45)
    b.actionState = "CHASE"; b.comboNext = "DUNE_LEAP"; b.comboChainCount = 0
    stepFrames(1)
    assert(b.phase == 2 and b.comboNext == nil and b.comboChainCount == 0, "P2 transition must abort pending combo")

    -- Live combo telemetry check: verify F1 fast_bile fires all 3 globs cleanly
    resetCluster(); b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.comboNext = "ACID_BILE_BARRAGE"; b.comboMode = "fast_bile"; b.comboChainCount = 0
    w.bossProjectiles = {}; p.x, p.y = 220, 0
    assert(tryTriggerCombo(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil) == true)
    stepFrames(44)
    local bGlobs = 0
    for i = 1, #w.bossProjectiles do if w.bossProjectiles[i].type == "BILE_LOB" then bGlobs = bGlobs + 1 end end
    assert(bGlobs == 3 and b.actionState == "RECOVERY" and b.comboChainCount == 0,
      string.format("fast_bile combo must fire 3 globs and recover (globs=%d st=%s cc=%s)", bGlobs, tostring(b.actionState), tostring(b.comboChainCount)))

    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  end

  -- Fase 30: Dynamic combat zoom convergence/return + layered SERPENT_RING audio
  do
    local realCam = require("src.core.camera")
    local prevBase = realCam.baseZoom
    local prevW, prevH = realCam.viewW, realCam.viewH
    realCam.viewW, realCam.viewH = 1280, 720
    realCam.baseZoom = 1.25
    realCam.resetZoom()
    realCam.cinematic.isCinematic = false; realCam.cinematic.returningToPlayer = false
    realCam.matchIntro.active = false
    local cw = { currentBoss = b, phaseCinematic = nil }
    -- Desktop SERPENT_RING -> 0.88
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0; b.dead = false; b.hp = b.maxHp
    b.actionState = "SERPENT_RING"
    for _ = 1, 140 do realCam.updateBossChoreography(1.0, cw, p, nil) end
    assert(abs((realCam.combatZoomMult or 1) - 0.88) < 0.01,
      "Desktop SERPENT_RING combatZoomMult must converge to 0.88 (got " .. tostring(realCam.combatZoomMult) .. ")")
    -- Mobile Portrait DESERT_CATACLYSM -> 0.78
    realCam.viewW, realCam.viewH = 390, 844
    b.desertCataclysm = { active = true, cx = 0, cy = 0, radius = 400, alpha = 1.0 }
    for _ = 1, 140 do realCam.updateBossChoreography(1.0, cw, p, nil) end
    assert(abs((realCam.combatZoomMult or 1) - 0.78) < 0.01,
      "Portrait DESERT_CATACLYSM combatZoomMult must converge to 0.78 (got " .. tostring(realCam.combatZoomMult) .. ")")
    -- Clean return to baseZoom after attack ends
    b.desertCataclysm = nil; b.actionState = "CHASE"
    for _ = 1, 180 do realCam.updateBossChoreography(1.0, cw, p, nil) end
    assert(abs((realCam.combatZoomMult or 0) - 1.0) < 0.002 and abs(realCam.zoom - realCam.baseZoom) < 0.005,
      "Camera must return cleanly to baseZoom (mult=" .. tostring(realCam.combatZoomMult) .. ")")
    realCam.viewW, realCam.viewH = prevW, prevH
    realCam.baseZoom = prevBase
    realCam.resetZoom()

    -- Verify layered SERPENT_RING SFX (forcefield + barbarian_roar + worm_breach_roar + worm_bite_snap)
    local mixSfx = {}
    local mixAudio = { play = function(n) mixSfx[n] = true end }
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
    b.ringCooldown = 0; b.x, b.y = -185, 0; p.x, p.y = 0, 0
    startAttack(w, p, b, "SERPENT_RING", bossHazards, mixAudio)
    b.comboChainCount = 1
    for _ = 1, 102 do M.update(w, p, b, 1.0, combat, bossHazards, mixAudio, mockCam) end
    assert(mixSfx.forcefield and mixSfx.barbarian_roar and mixSfx.worm_breach_roar and mixSfx.worm_bite_snap,
      "SERPENT_RING missing Fase 30 layered SFX")
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  end

  -- Fase 32: Final certification — 3600f (60s) live F1->Ecdise->F2 simulation rotating all 5 heroes
  do
    local heroes = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }
    local prevBoss = w.currentBoss
    w.currentBoss = b; w.phaseCinematic = nil; b.phaseCinematic = nil
    resetCluster()
    clearActiveEggs(w, b, combat); clearOutcrops(w, b, combat)
    w.bossTelegraphs = {}; w.bossProjectiles = {}; w.acidPuddles = {}
    b.phase = 1; b.hasTransitionedP2 = false; b.isEnraged = false; b.morphProgress = 0.0
    b.cinematicCompletedPhase = 1; b.hp = b.maxHp; b.dead = false
    b.actionState = "CHASE"; b.skillCooldown = 12; b.consecutiveSubmerged = 0
    b.quicksandCooldown = 90; b.broodCooldown = 120; b.cataclysmCooldown = 180
    b.tailWhipCooldown = 60; b.ringCooldown = 90; b.outcropCooldown = 0
    local targetable3600 = 0
    local sawCineDone = false
    local prevX, prevY, prevSt = b.x, b.y, b.actionState
    for f = 1, 3600 do
      local heroIdx = floor((f - 1) / 720) + 1
      local hk = heroes[heroIdx]
      p.characterKey = hk
      p.invisTimer = (hk == "ROGUE" and (f % 360 >= 120 and f % 360 <= 150)) and 30 or 0
      p.x = cos(f * 0.022) * 245
      p.y = sin(f * 0.022) * 190
      p.hp = p.maxHp; p.iFrames = 999999; p.bossIFrames = 999999
      if f == 1100 then b.hp = floor(b.maxHp * 0.44) end
      if w.phaseCinematic then
        bossPhaseCinematic.update(w, p, mockCam, 1.0, nil, combat, bossHazards)
        if not w.phaseCinematic and (b.cinematicCompletedPhase or 1) >= 2 then
          sawCineDone = true
        end
      else
        local wasDone = sawCineDone
        if bossPhaseCinematic.update(w, p, mockCam, 1.0, nil, combat, bossHazards) then
          -- Cinematic started this frame
        else
          M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
          bossHazards.update(w, p, 1.0, combat, nil, mockCam)
        end
        if wasDone then
          assert((b.morphProgress or 0) >= 0.99,
            string.format("Fase 32: morphProgress regressed to %.3f at frame %d", b.morphProgress or 0, f))
        end
      end
      assert(not hasNaN(b), "Fase 32: NaN at frame " .. tostring(f) .. " hero=" .. hk)
      assert((b.comboChainCount or 0) <= 1, "Fase 32: comboChainCount > 1 at frame " .. tostring(f))
      -- Global unconditional anti-teleport assertion outside phaseCinematic (Phase 05)
      local st = b.actionState
      if not w.phaseCinematic then
        local stepDAll = sqrt((b.x - prevX)^2 + (b.y - prevY)^2)
        assert(stepDAll <= 20.0,
          string.format("Fase 32: teleport spike %.2f > 20.0 at f=%d (%s->%s)", stepDAll, f, tostring(prevSt), tostring(st)))
      end
      -- Teleport guard outside true subterranean/leap/lunge/windup states
      local isFastState = (st == "BURROW_CHASE" or st == "CATACLYSM_BURROW_REPOSITION"
        or st == "BREACH_WINDUP" or st == "CATACLYSM_BREACH_WINDUP"
        or st == "DUNE_LEAP" or st == "CATACLYSM_LEAP" or st == "RING_LUNGE"
        or st == "AMBUSH_BREACH" or st == "CATACLYSM_BREACH_STRIKE"
        or st == "SERPENT_RING" or prevSt == "BURROW_CHASE" or prevSt == "CATACLYSM_BURROW_REPOSITION"
        or prevSt == "BREACH_WINDUP" or prevSt == "CATACLYSM_BREACH_WINDUP"
        or prevSt == "DUNE_LEAP" or prevSt == "CATACLYSM_LEAP" or prevSt == "RING_LUNGE")
      if not isFastState and not w.phaseCinematic then
        local stepD = sqrt((b.x - prevX)^2 + (b.y - prevY)^2)
        assert(stepD <= 16.0,
          string.format("Fase 32: unexpected step %.2f > 16.0 at f=%d (%s->%s)", stepD, f, tostring(prevSt), tostring(st)))
      end
      if b.isTargetable then targetable3600 = targetable3600 + 1 end
      prevX, prevY, prevSt = b.x, b.y, st
    end
    local up3600 = targetable3600 / 3600
    assert(sawCineDone == true, "Fase 32: 3600f sim must complete Ecdise Profana cinematic")
    assert(up3600 >= 0.55 and up3600 <= 0.92,
      string.format("Fase 32: 3600f targetable uptime %.3f out of 0.55..0.92", up3600))

    -- Phase 05: Sir Roland (KNIGHT) Ult Anti-Teleport Stress Suite (384px in 24f @ 16px/f)
    do
      local function tickKnightUlt()
        if (p.dashDuration or 0) > 0 then
          p.dashDuration = p.dashDuration - 1
          p.x = p.x + (p.dashVx or 0)
          p.y = p.y + (p.dashVy or 0)
        end
      end
      local function fireKnightUlt(ang)
        p.characterKey = "KNIGHT"
        p.dashDuration = 24
        p.dashVx = cos(ang) * 16
        p.dashVy = sin(ang) * 16
      end
      local function runRolandCase(label, ph, setupFn, ultTriggerFn, frames, maxStepFn, checkDamageFree)
        resetCluster()
        clearActiveEggs(w, b, combat); clearOutcrops(w, b, combat)
        w.bossTelegraphs = {}; w.bossProjectiles = {}; w.acidPuddles = {}
        b.phase = ph; b.morphProgress = (ph == 2) and 1.0 or 0.0
        b.hasTransitionedP2 = (ph == 2); b.isEnraged = (ph == 2)
        b.speed = (ph == 2) and (M.CONFIG.speed * 1.24) or M.CONFIG.speed
        b.hp = (ph == 2) and floor(b.maxHp * 0.40) or b.maxHp
        b.x, b.y, b.facing = 0, 0, 1; M.seedBodyBehindHead(b, 20)
        p.characterKey = "KNIGHT"; p.invisTimer = 0; p.isPhasing = false
        p.hp = p.maxHp; p.iFrames = 0; p.bossIFrames = 0; p.dashDuration = 0; p.dashVx = 0; p.dashVy = 0
        setupFn()
        b.comboChainCount = 1
        local px0, py0, st0 = b.x, b.y, b.actionState
        local maxSeen = 0
        for f = 1, frames do
          ultTriggerFn(f, b.actionState)
          tickKnightUlt()
          M.update(w, p, b, 1.0, combat, bossHazards, nil, mockCam)
          bossHazards.update(w, p, 1.0, combat, nil, mockCam)
          local stp = sqrt((b.x - px0)^2 + (b.y - py0)^2)
          if stp > maxSeen then maxSeen = stp end
          local cap = maxStepFn(b.actionState, st0)
          assert(stp <= 20.0 and stp <= cap,
            string.format("Phase05[%s] f=%d (%s->%s) step=%.2f > cap=%.2f",
              label, f, tostring(st0), tostring(b.actionState), stp, cap))
          assert(not hasNaN(b), "Phase05[" .. label .. "] NaN at f=" .. tostring(f))
          px0, py0, st0 = b.x, b.y, b.actionState
        end
        if checkDamageFree then
          assert(p.hp == p.maxHp, string.format("Phase05[%s] Sir Roland took damage despite 384px ult (hp=%d/%d maxStep=%.2f)", label, p.hp, p.maxHp, maxSeen))
        end
        return maxSeen
      end

      local function groundCap(st, prev)
        if st == "DUNE_LEAP" or st == "CATACLYSM_LEAP" or st == "RING_LUNGE"
          or prev == "DUNE_LEAP" or prev == "CATACLYSM_LEAP" or prev == "RING_LUNGE" then
          return 14.0
        end
        return 12.5
      end

      -- 1. BURROW_CHASE -> BREACH_WINDUP -> AMBUSH_BREACH (F1 & F2)
      -- (Use breachChainsLeft=1 to measure the single ambush dodge before Sir Roland stands idle for chain 2)
      for _, ph in ipairs({ 1, 2 }) do
        local triggered = false
        runRolandCase("BURROW_CHASE_F" .. ph, ph,
          function()
            p.x, p.y = 240, 0
            startAttack(w, p, b, "AMBUSH_BREACH", bossHazards, nil)
            b.breachChainsLeft = 1
          end,
          function(_, st)
            if not triggered and st == "BURROW_CHASE" then triggered = true; fireKnightUlt(0.15) end
          end,
          195, groundCap, true)

        -- 2. BREACH_WINDUP (ult fired at f=4 during tracking before lock)
        local wCount = 0
        runRolandCase("BREACH_WINDUP_F" .. ph, ph,
          function()
            local wDur = (ph == 2) and M.CONFIG.breachWindupF2 or M.CONFIG.breachWindupF1
            local wFrac = (ph == 2) and M.CONFIG.breachLockFracF2 or M.CONFIG.breachLockFracF1
            p.x, p.y = 180, 0
            b.actionState = "BREACH_WINDUP"; b.actionTimer = wDur; b.maxActionTimer = wDur
            b.breachLockFraction = wFrac
            b.breachX, b.breachY = 0, 0; b.breachLocked = false; b.breachRadius = (ph == 2) and 94 or 86
            b.isSubmerged = true; b.isTargetable = false; b.breachChainsLeft = 1
          end,
          function(_, st)
            if st == "BREACH_WINDUP" then
              wCount = wCount + 1
              if wCount == 4 then fireKnightUlt(0) end
            end
          end,
          115,
          function(st) return (st == "BREACH_WINDUP") and 5.0 or 12.5 end, true)

        -- 3. COIL_DASH_WINDUP (perpendicular ult at f=6) -> SERPENT_COIL_DASH
        runRolandCase("COIL_DASH_WINDUP_F" .. ph, ph,
          function()
            p.x, p.y = 220, 0
            startAttack(w, p, b, "SERPENT_COIL_DASH", bossHazards, nil, "fast_coil")
          end,
          function(f) if f == 6 then fireKnightUlt(PI * 0.5) end end,
          80, groundCap, true)

        -- 4. LEAP_WINDUP -> DUNE_LEAP (ult away at f=6)
        runRolandCase("LEAP_WINDUP_F" .. ph, ph,
          function()
            p.x, p.y = 240, 0
            startAttack(w, p, b, "DUNE_LEAP", bossHazards, nil)
          end,
          function(f) if f == 6 then fireKnightUlt(0) end end,
          95, groundCap, true)
      end

      -- 5. RING_WINDUP -> SERPENT_RING -> RING_LUNGE (starting 520px away + ult at f=5)
      runRolandCase("RING_WINDUP_F2", 2,
        function()
          p.x, p.y = 520, 0
          b.ringCooldown = 0
          startAttack(w, p, b, "SERPENT_RING", bossHazards, nil)
        end,
        function(f) if f == 5 then fireKnightUlt(0) end end,
        130,
        function(st, prev)
          if st == "RING_WINDUP" then return 7.6 end
          if st == "SERPENT_RING" then return 13.8 end
          if st == "RING_LUNGE" or prev == "RING_LUNGE" then return 14.0 end
          return 12.5
        end, true)

      -- 6. CATACLYSM_WINDUP -> BURROW_REPOSITION -> BREACH_WINDUP -> STRIKE -> DIVE -> LEAP
      local catUlt1, catUlt2, sawCatStrike = false, false, false
      runRolandCase("CATACLYSM_F2", 2,
        function()
          b.x, b.y = -120, 0; M.seedBodyBehindHead(b, 20)
          p.x, p.y = 180, -160
          b.cataclysmCooldown = 0
          startAttack(w, p, b, "DESERT_CATACLYSM", bossHazards, nil)
        end,
        function(f, st)
          if not catUlt1 and st == "CATACLYSM_WINDUP" and f == 6 then catUlt1 = true; fireKnightUlt(PI * 0.5) end
          if not catUlt2 and st == "CATACLYSM_BREACH_WINDUP" then catUlt2 = true; fireKnightUlt(-PI * 0.5) end
          if st == "CATACLYSM_BREACH_STRIKE" and not sawCatStrike then
            sawCatStrike = true
            local dStrike = sqrt((p.x - b.x)^2 + (p.y - b.y)^2)
            assert(dStrike > 100, string.format("Phase05[CATACLYSM_F2] Roland stayed inside breach radius (dist=%.1f)", dStrike))
            assert(p.hp == p.maxHp, string.format("Phase05[CATACLYSM_F2] Roland took breach dmg despite ult (hp=%d/%d)", p.hp, p.maxHp))
          end
        end,
        200,
        function(st, prev)
          if st == "CATACLYSM_LEAP" or prev == "CATACLYSM_LEAP" then return 14.0 end
          return 12.5
        end, false)
      assert(sawCatStrike == true, "Phase05[CATACLYSM_F2] must reach CATACLYSM_BREACH_STRIKE")

      p.dashDuration = 0; p.dashVx = 0; p.dashVy = 0
      b.speed = M.CONFIG.speed
    end
    -- Verify zero entity leaks after cleanupEntities
    M.cleanupEntities(w, b, combat)
    assert(#(b.bodyHitNodes or {}) == 0 and #(b.activeEggs or {}) == 0 and #(b.outcrops or {}) == 0,
      "Fase 32: cleanupEntities left lingering nodes/eggs/outcrops")
    w.currentBoss = prevBoss
    p.characterKey = "KNIGHT"; p.invisTimer = 0
    spawnBodyHitNodes(b, w)
    syncBodyHitNodes(b)
    resetCluster(); b.phase = 2; b.hasTransitionedP2 = true; b.isEnraged = true; b.morphProgress = 1.0
  end

  -- 12. Phase 4B: DEATH_COLLAPSE (390f 4-act choreography + bespoke SFX + SANDWORM->ASHLANDS swap + skip + camera) + chest spawn via waves.update
  local envTest = require("src.render.environment")
  local obsTest = require("src.world.arenaObstacles")
  local prevEnvTheme = envTest.getTheme()
  w.arenaTheme = "SANDWORM"; w.bossesDefeated = 1; w.nextBossIdx = 2
  envTest.setThemeImmediate("SANDWORM")
  groundCracks.clearGroundCraters()
  local savedNodes = {}
  for i = 1, #b.bodyHitNodes do savedNodes[i] = b.bodyHitNodes[i] end
  b.quicksandMaw = { active = true, x = 0, y = 0, radius = 250 }
  b.desertCataclysm = { active = true, cx = 0, cy = 0, radius = 400 }
  b.craterA.open = 0.45; b.craterA.targetOpen = 1.0
  b.craterB.open = 0.0; b.craterB.targetOpen = 0.0
  local prevCraterX, prevCraterY = b.craterA.x, b.craterA.y
  bossHazards.addTelegraph(w, { type = "SAND_BOIL_BREACH", x = 0, y = 0, radius = 86, timer = 30, maxTimer = 46, boss = b })
  local mockBrood = { id = 888888, baseType = "STALKER", type = "STALKER", x = 90, y = 0, hp = 120, maxHp = 120, radius = 14, isApophisBrood = true, dead = false }
  w.enemies[#w.enemies + 1] = mockBrood
  w.bossMode = true; w.currentBoss = b; w.chests = {}; w.bossesDefeatedThisRun = {}
  p.iFrames = 0; p.bossIFrames = 0
  b.actionState = "CHASE"; b.isTargetable = true; b.isSubmerged = false; b.hp = 50
  local deathSfx = {}
  local mockDeathAudio = {
    play = function(k)
      deathSfx[k] = (deathSfx[k] or 0) + 1
      return true
    end
  }
  local onKilledCalled = false
  combat.applyEnemyDamage(w, p, b, 500, 0, 1, 0, false, nil, "TEST", function() onKilledCalled = true end)
  assert(b.hp == 0 and b.dead == false and not onKilledCalled, "Fatal hit on Apophis must keep dead=false for DEATH_COLLAPSE")
  local mockWorldMod = { ENEMIES = { enemies = {}, miniBosses = {} }, SQUADS = {} }
  enemyLifecycle.updateAll(w, mockWorldMod, p, 1.0, combat, mockDeathAudio, mockCam)
  assert(b.actionState == "DEATH_COLLAPSE" and b.isTargetable == false and b.dead == false, "Must enter DEATH_COLLAPSE on next tick")
  assert(b.deathMaxTimer == 390, "DEATH_COLLAPSE must use 390f duration")
  assert((p.iFrames or 0) >= 90 and (p.bossIFrames or 0) >= 90, "DEATH_COLLAPSE must protect player with iFrames >= 90")
  assert(b.craterA.targetOpen == 0 and b.craterB.targetOpen == 0 and b.craterA.x == prevCraterX and b.craterA.y == prevCraterY,
    "DEATH_COLLAPSE must close craters instead of opening/moving a displaced one")
  assert(b.quicksandMaw == nil and b.desertCataclysm == nil, "DEATH_COLLAPSE must clear quicksandMaw and desertCataclysm")
  assert(mockBrood.dead == true, "DEATH_COLLAPSE must kill Apophis brood")
  for i = 1, #savedNodes do
    assert(savedNodes[i].dead == true and savedNodes[i].isTargetable == false, "bodyHitNode not cleaned up on DEATH_COLLAPSE")
  end
  for i = 1, #w.bossTelegraphs do assert(w.bossTelegraphs[i].boss ~= b, "Boss 5 telegraphs must be cleared on DEATH_COLLAPSE") end
  local stillInWorld = false
  for i = 1, #w.enemies do if w.enemies[i] == b then stillInWorld = true end end
  assert(stillInWorld, "Apophis must stay in world.enemies during DEATH_COLLAPSE")
  -- Act 1 (0..84f): reared agony (z->108), full jaw, flared hood, 3+ discharges, crater closing, storm awakening
  for _ = 1, 55 do enemyLifecycle.updateAll(w, mockWorldMod, p, 1.0, combat, mockDeathAudio, mockCam) end
  assert(b.dead == false and b.deathAct == 1 and (b.deathCascadeSeg or 0) == 0 and (b.segments[1].z or 0) >= 75
    and (b.jawOpen or 0) >= 0.95 and (b.hoodFlare or 0) >= 1.18 and (b.deathBeat1Flashes or 0) >= 3
    and b.craterA.open < 0.20 and b.craterA.targetOpen == 0
    and b.deathArenaSwapped == false and w.arenaTheme == "SANDWORM" and envTest.getTheme() == "SANDWORM"
    and b.deathStorm and b.deathStorm.active == true and (b.deathStorm.intensity or 0) > 0,
    "DEATH_COLLAPSE Act 1 invalid (act=" .. tostring(b.deathAct) .. " z=" .. tostring(b.segments[1].z)
    .. " jaw=" .. tostring(b.jawOpen) .. " flashes=" .. tostring(b.deathBeat1Flashes)
    .. " storm=" .. tostring(b.deathStorm and b.deathStorm.intensity) .. ")")
  -- Act 2 (84..186f + 4f hitstop): gravity slam + hitstop + cascade + scars + bespoke SFX
  for _ = 1, 99 do enemyLifecycle.updateAll(w, mockWorldMod, p, 1.0, combat, mockDeathAudio, mockCam) end
  for i = 1, SEG_COUNT do
    assert(b.segments[i].submerged == false, "DEATH_COLLAPSE Act 2 seg " .. i .. " must stay surfaced")
  end
  assert(b.dead == false and b.deathAct == 2 and (b.segments[1].z or 0) <= 2.0 and (b.deathSlamCount or 0) >= 1
    and (b.deathCascadeSeg or 0) >= 5 and groundCracks.getActiveSandScarCount() >= 1
    and b.deathArenaSwapped == false and w.arenaTheme == "SANDWORM" and envTest.getTheme() == "SANDWORM"
    and (deathSfx["worm_death_collapse"] or 0) >= 1 and (deathSfx["worm_death_sandstorm"] or 0) >= 1,
    "DEATH_COLLAPSE Act 2 invalid (act=" .. tostring(b.deathAct) .. " z=" .. tostring(b.segments[1].z)
    .. " slams=" .. tostring(b.deathSlamCount) .. " seg=" .. tostring(b.deathCascadeSeg)
    .. " scars=" .. tostring(groundCracks.getActiveSandScarCount())
    .. " sfxCol=" .. tostring(deathSfx["worm_death_collapse"]) .. " sfxStorm=" .. tostring(deathSfx["worm_death_sandstorm"]) .. ")")
  -- Act 3 (186..288f): peak haboob wall, chromatic shift to ash, invisible SANDWORM->ASHLANDS swap & Monolith omen
  for _ = 1, 100 do enemyLifecycle.updateAll(w, mockWorldMod, p, 1.0, combat, mockDeathAudio, mockCam) end
  assert(b.dead == false and b.deathAct == 3 and (b.deathStorm.intensity or 0) >= 0.85
    and (b.deathStorm.ashBlend or 0) > 0.25 and (deathSfx["worm_death_ash_omen"] or 0) >= 1
    and b.deathArenaSwapped == true and w.arenaTheme == "ASHLANDS" and envTest.getTheme() == "ASHLANDS"
    and groundCracks.getActiveSandScarCount() == 0,
    "DEATH_COLLAPSE Act 3 invalid (act=" .. tostring(b.deathAct) .. " int=" .. tostring(b.deathStorm.intensity)
    .. " ash=" .. tostring(b.deathStorm.ashBlend) .. " sfxOmen=" .. tostring(deathSfx["worm_death_ash_omen"])
    .. " theme=" .. tostring(w.arenaTheme) .. " env=" .. tostring(envTest.getTheme())
    .. " scars=" .. tostring(groundCracks.getActiveSandScarCount()) .. ")")
  local cpx, cpy = obsTest.findClearPosition("ASHLANDS", p.x, p.y, p.radius or 14)
  local cax, cay = obsTest.findClearPosition("ASHLANDS", b.deathAnchorX, b.deathAnchorY, 24)
  assert(abs(cpx - p.x) < 1e-3 and abs(cpy - p.y) < 1e-3, "Player must be clear of ASHLANDS obstacles after Act 3 swap")
  assert(abs(cax - b.deathAnchorX) < 1e-3 and abs(cay - b.deathAnchorY) < 1e-3, "Boss ash cleft anchor must be clear of ASHLANDS obstacles after Act 3 swap")
  -- Act 4 (288..390f): ash wind settle & fossil burial
  for _ = 1, 90 do enemyLifecycle.updateAll(w, mockWorldMod, p, 1.0, combat, mockDeathAudio, mockCam) end
  assert(b.dead == false and b.deathAct == 4 and (b.deathStorm.intensity or 0) < 0.65
    and abs((b.deathStorm.ashBlend or 0) - 1.0) < 1e-4 and (b.segments[1].z or 0) <= -15,
    "DEATH_COLLAPSE Act 4 invalid (act=" .. tostring(b.deathAct) .. " int=" .. tostring(b.deathStorm.intensity)
    .. " ash=" .. tostring(b.deathStorm.ashBlend) .. " z=" .. tostring(b.segments[1].z) .. ")")
  -- Final completion at 390f (+ 4f hitstop)
  for _ = 1, 50 do enemyLifecycle.updateAll(w, mockWorldMod, p, 1.0, combat, mockDeathAudio, mockCam) end
  assert(b.dead == true and b.actionState == "DEAD" and b.deathStorm.active == false, "Apophis must finish DEATH_COLLAPSE at 390f")
  assert(w.boss5PostDeathStorm ~= nil and w.boss5PostDeathStorm.x == b.deathAnchorX and w.boss5PostDeathStorm.y == b.deathAnchorY,
    "boss5PostDeathStorm must store cleared ash cleft anchor coordinates")
  assert(#w.enemies == 0, "world.enemies must be empty after Apophis death (got " .. tostring(#w.enemies) .. ")")
  assert(w.bossesDefeatedThisRun[5] == true, "bossesDefeatedThisRun[5] must be recorded")
  assert((deathSfx["death_nova"] or 0) == 0, "enemyLifecycle must suppress generic death_nova for Apophis")
  waves.update(w, mockWorldMod, spawner, p, 1.0, mockDeathAudio, mockCam)
  assert(w.bossMode == false and w.waitingForBossChest == true and #w.chests >= 1, "waves.update must spawn Boss chest after Apophis death")
  assert(abs(w.chests[1].x - b.deathAnchorX) < 1e-3 and abs(w.chests[1].y - b.deathAnchorY) < 1e-3,
    "Boss chest must land on the exact cleared ash cleft center")
  assert(w.activeBark ~= nil and w.activeBark.bossKey == "BOSS_5" and w.activeBark.eventType == "DEFEAT",
    "waves.onBossDefeated must trigger Apophis DEFEAT bark")
  envTest.setThemeImmediate("ASHLANDS")
  waves.onBossChestCollected(w, mockWorldMod)
  assert(w.arenaTheme == "ASHLANDS" and envTest.getTheme() == "ASHLANDS",
    "onBossChestCollected must keep ASHLANDS active without a redundant second transition")

  -- Skip test (blocked before 90f, allowed at >=90f, swaps SANDWORM->ASHLANDS, finishes cleanly in 18f)
  local wSkip = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
  envTest.setThemeImmediate("SANDWORM")
  local b2 = spawner.spawnBoss(wSkip, p, 5, nil, mockCam, combat)
  b2.actionState = "CHASE"; b2.isTargetable = true; b2.isSubmerged = false; b2.hp = 0
  enemyLifecycle.updateAll(wSkip, mockWorldMod, p, 1.0, combat, mockDeathAudio, mockCam)
  assert(b2.actionState == "DEATH_COLLAPSE", "Skip test boss must enter DEATH_COLLAPSE")
  for _ = 1, 60 do enemyLifecycle.updateAll(wSkip, mockWorldMod, p, 1.0, combat, mockDeathAudio, mockCam) end
  assert(M.canSkipDeath(b2) == false, "canSkipDeath must be false at 60f")
  for _ = 1, 35 do enemyLifecycle.updateAll(wSkip, mockWorldMod, p, 1.0, combat, mockDeathAudio, mockCam) end
  assert(M.canSkipDeath(b2) == true, "canSkipDeath must be true at 95f")
  assert(M.skipDeathCollapse(wSkip, p, b2, mockDeathAudio, mockCam) == true, "skipDeathCollapse must return true")
  assert(b2.deathArenaSwapped == true and wSkip.arenaTheme == "ASHLANDS" and envTest.getTheme() == "ASHLANDS",
    "skipDeathCollapse must swap SANDWORM -> ASHLANDS cleanly")
  for _ = 1, 18 do enemyLifecycle.updateAll(wSkip, mockWorldMod, p, 1.0, combat, mockDeathAudio, mockCam) end
  assert(b2.dead == true and b2.actionState == "DEAD" and b2.deathStorm.active == false
    and wSkip.boss5PostDeathStorm ~= nil and wSkip.boss5PostDeathStorm.x ~= nil,
    "skipDeathCollapse must finish cleanly in 18f with post-death ash cleft anchor")
  envTest.setThemeImmediate(prevEnvTheme)

  -- Camera 4-act framing test (Desktop 1280x720 & Mobile 390x844)
  local realCam = require("src.core.camera")
  local origCW, origCH, origCZ, origCX, origCY = realCam.viewW, realCam.viewH, realCam.zoom, realCam.x, realCam.y
  local origIsCine, origRet = realCam.cinematic.isCinematic, realCam.cinematic.returningToPlayer
  local origLb, origBZ, origPanX, origPanY = realCam.cinematic.letterboxProgress, realCam.cinematic.bossZoom, realCam.cinematic.panX, realCam.cinematic.panY
  for _, dims in ipairs({ { 1280, 720 }, { 390, 844 } }) do
    realCam.updateDimensions(dims[1], dims[2])
    local cw = { currentBoss = { bossId = 5, x = 0, y = 0, actionState = "DEATH_COLLAPSE", deathProgress = 0.15, defeatProgress = 0.15, segments = { [1] = { x = 0, y = 0, z = 80 }, [7] = { x = 80, y = 0, z = 20 } } } }
    local cp = { x = -110, y = 60 }
    realCam.cinematic.isCinematic = false; realCam.cinematic.returningToPlayer = false
    for _ = 1, 60 do realCam.updateBossChoreography(1.0, cw, cp, nil) end
    local zAct1 = realCam.zoom
    cw.currentBoss.deathProgress = 0.60; cw.currentBoss.defeatProgress = 0.60
    for _ = 1, 60 do realCam.updateBossChoreography(1.0, cw, cp, nil) end
    local zAct3 = realCam.zoom
    cw.currentBoss.deathProgress = 0.95; cw.currentBoss.defeatProgress = 0.95
    for _ = 1, 60 do realCam.updateBossChoreography(1.0, cw, cp, nil) end
    local zAct4 = realCam.zoom
    assert(zAct1 > zAct3 and zAct4 > zAct3,
      "Camera framing invalid at " .. dims[1] .. "x" .. dims[2] .. " (z1=" .. tostring(zAct1) .. " z3=" .. tostring(zAct3) .. " z4=" .. tostring(zAct4) .. ")")
  end
  realCam.updateDimensions(origCW, origCH)
  realCam.setZoom(origCZ); realCam.x = origCX; realCam.y = origCY
  realCam.cinematic.isCinematic = origIsCine; realCam.cinematic.returningToPlayer = origRet
  realCam.cinematic.letterboxProgress = origLb; realCam.cinematic.bossZoom = origBZ
  realCam.cinematic.panX = origPanX; realCam.cinematic.panY = origPanY

  -- 13. Phase 5: Audio (78 WAVs), bloodPuddles, bossBanners, hud.drawBossBar ([SUBMERSO]/[EXPOSTO +35%]), barks & 4-lang i18n
  local audioMod = require("src.core.audio")
  local bloodPuddles = require("src.render.environment.bloodPuddles")
  local bossBanners = require("src.render.bosses.bossBanners")
  local hudMod = require("src.ui.hud")
  local barksMod = require("src.systems.barks")
  local i18nMod = require("src.core.i18n")
  local vgMod = require("src.render.vg")
  local jsonMod = require("src.core.json")

  assert(audioMod.getLoadedCount() >= 78, "audio must preload >= 78 WAVs (got " .. tostring(audioMod.getLoadedCount()) .. ")")
  local cdRaw = love.filesystem.read("assets/data/sfx_cooldowns.json")
  local cdData = jsonMod.decode(cdRaw)
  for _, sk in ipairs({ "worm_burrow_rumble", "worm_breach_roar", "worm_bite_snap", "worm_quicksand_pull", "worm_death_collapse", "worm_death_sandstorm", "worm_death_ash_omen" }) do
    assert(cdData.cooldowns[sk] ~= nil, "Missing cooldown for " .. sk)
    assert(audioMod.hasSfx(sk) == true, "Missing loaded WAV for " .. sk)
    audioMod.play(sk, 0.0, { noJitter = true })
  end

  assert(bloodPuddles.resolveEnemyBloodType("BOSS_5") == bloodPuddles.TYPES.PUTRID, "BOSS_5 blood type must be PUTRID")
  assert(bloodPuddles.resolveEnemyBloodType(nil, { bossId = 5 }) == bloodPuddles.TYPES.PUTRID, "bossId=5 blood type must be PUTRID")

  vgMod.reset(); vgMod.push(); vgMod.setAlpha(0.80)
  for _, dims in ipairs({ { 1280, 720, "desktop" }, { 390, 844, "portrait" } }) do
    local vw, vh, mode = dims[1], dims[2], dims[3]
    bossBanners.drawBossTitleBanner({ bossId = 5, titleTimer = 120, titleMaxTimer = 180 }, vw, vh, 45)
    local hudW = { bossMode = true, bossHpGhost = 46500 }
    hudMod.drawBossBar(16, 16, vw - 32, hudW, { bossId = 5, name = "Apófis, o Devorador das Dunas", bannerTitle = "Apófis", hp = 36000, maxHp = 46500, isSubmerged = false }, mode, { t = 1 })
    hudMod.drawBossBar(16, 16, vw - 32, hudW, { bossId = 5, name = "Apófis, o Devorador das Dunas", bannerTitle = "Apófis", hp = 36000, maxHp = 46500, isSubmerged = true, actionState = "BURROW_CHASE" }, mode, { t = 1 })
    hudMod.drawBossBar(16, 16, vw - 32, hudW, { bossId = 5, name = "Apófis, o Devorador das Dunas", bannerTitle = "Apófis", hp = 46500, maxHp = 46500, isSubmerged = true, actionState = "SPAWN_INTRO", introDuration = 360, introTimer = 360 * 0.90 }, mode, { t = 1 })
    hudMod.drawBossBar(16, 16, vw - 32, hudW, { bossId = 5, name = "Apófis, o Devorador das Dunas", bannerTitle = "Apófis", hp = 46500, maxHp = 46500, isSubmerged = false, actionState = "SPAWN_INTRO", introDuration = 360, introTimer = 360 * 0.34 }, mode, { t = 1 })
    hudMod.drawBossBar(16, 16, vw - 32, hudW, { bossId = 5, name = "Apófis, o Devorador das Dunas", bannerTitle = "Apófis", hp = 18000, maxHp = 46500, isEnraged = true, isExposed = true, damageTakenMult = 1.35 }, mode, { t = 1 })
    local bw = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
    mockCam.cinematic.isCinematic = false; mockCam.cinematic.returningToPlayer = false; mockCam.cinematic.letterboxProgress = 0
    for _, ev in ipairs({ "SPAWN", "ENRAGE", "DEFEAT" }) do
      barksMod.trigger(bw, 5, ev, nil, mockCam)
      barksMod.update(bw, 0.5, mockCam, nil)
      barksMod.draw(bw, nil, vw, mode == "portrait", vh, mockCam)
    end
  end
  local txp, typ = vgMod.transformPoint(10, 20)
  assert(abs(vgMod.getAlpha() - 0.80) < 1e-4 and abs(txp - 10) < 1e-4 and abs(typ - 20) < 1e-4, "vg unbalanced after Phase 5 UI draw tests")
  vgMod.pop(); vgMod.reset()

  local prevLang = i18nMod.getLanguage and i18nMod.getLanguage() or "pt-BR"
  for _, lang in ipairs({ "pt-BR", "en", "es", "fr" }) do
    i18nMod.setLanguage(lang)
    for _, k in ipairs({ "match.canvas.sandworm", "match.canvas.sandwormSub", "match.phase.ecdysis", "match.boss5.postureBroken", "match.boss5.outcropStagger", "creatures.BOSS_5.name", "creatures.BOSS_5.quotes.0", "creatures.BOSS_5.quotes.1", "creatures.BOSS_5.quotes.2", "creatures.BOSS_1.quotes.2" }) do
      local v = i18nMod.t(k)
      assert(v and v ~= k and #v > 0, "Missing i18n key " .. k .. " in " .. lang)
    end
  end
  do
    local hazardsRenderer = require("src.render.hazardsRenderer")
    local lg = love.graphics
    local prevC = lg.getCanvas()
    local prevF = lg.getFont()
    local hzC = lg.newCanvas(512, 512, { msaa = 0, dpiscale = 1 })
    local hzOk, hzErr = pcall(function()
      lg.setCanvas({ hzC, stencil = true })
      lg.clear(0, 0, 0, 1)
      lg.origin()
      lg.translate(256, 256)
      local hzCam = { x = -256, y = -256, camViewW = 512, camViewH = 512 }
      local hzW = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
      hzW.currentBoss = {
        bossId = 5, x = 0, y = 0, dead = false, phase = 1,
        quicksandMaw = {
          active = true, x = 0, y = 0, radius = 250, biteRadius = 95,
          timer = 84, maxTimer = 189, progress = 0.56, breakProgress = 0.64,
          isPhase2 = false, windup = false,
        },
      }
      hzW.bossTelegraphs = {
        { type = "SAND_COIL_LANE", x = -180, y = -60, angle = 0.1, length = 340, width = 64, timer = 19, maxTimer = 28, lockFraction = 0.55, locked = false, isPhase2 = false, morph = 0 },
        { type = "SAND_COIL_LANE", x = -180, y =  40, angle = 0.0, length = 340, width = 64, timer =  4, maxTimer = 28, lockFraction = 0.55, locked = true,  isPhase2 = false, morph = 0 },
        { type = "SAND_COIL_LANE", x = -180, y = 120, angle = -0.1, length = 360, width = 64, timer =  3, maxTimer = 22, lockFraction = 0.55, locked = true,  isPhase2 = true,  morph = 1 },
      }
      hzW.bossProjectiles = {
        { type = "SANDSTONE_SHARD", x = -60, y = 0, radius = 8.5, angle = 0.4, life = 60, maxLife = 120 },
        { type = "BILE_SHARD", x = 60, y = 0, radius = 7.5, angle = -0.5, life = 60, maxLife = 120, isPhase2 = true },
      }
      local origTriHz = love.math.triangulate
      local triCallsHz = 0
      love.math.triangulate = function(...) triCallsHz = triCallsHz + 1; return origTriHz(...) end
      for _, lang in ipairs({ "pt-BR", "en", "es", "fr" }) do
        i18nMod.setLanguage(lang)
        vgMod.reset()
        local sp0, sd0 = vgMod.getStackDepth()
        hazardsRenderer.drawGroundHazards(hzW, 45, hzCam)
        hazardsRenderer.drawProjectiles(hzW, 45, p)
        local sp, sd = vgMod.getStackDepth()
        assert(sp == sp0 and sd == sd0, "vg stack/stencil leak in hazardsRenderer Fase 15 check (" .. lang .. ")")
        assert(lg.getFont() == prevF, "font leak in hazardsRenderer Fase 15 check (" .. lang .. ")")
        local cr, cg, cb, ca = lg.getColor()
        assert(abs(cr - 1) < 1e-4 and abs(cg - 1) < 1e-4 and abs(cb - 1) < 1e-4 and abs(ca - 1) < 1e-4,
          "color leak in hazardsRenderer Fase 15 check (" .. lang .. ")")
      end
      love.math.triangulate = origTriHz
      assert(triCallsHz == 0, "hazardsRenderer SAND_COIL_LANE triggered love.math.triangulate " .. tostring(triCallsHz) .. " times")
    end)
    vgMod.reset()
    if prevF then lg.setFont(prevF) end
    lg.setColor(1, 1, 1, 1)
    lg.setCanvas(prevC and { prevC, stencil = true } or nil)
    hzC:release()
    i18nMod.setLanguage(prevLang)
    assert(hzOk, tostring(hzErr))
  end
  i18nMod.setLanguage(prevLang)

  -- 14. Phase 6: Meta-progression, Bestiary (46, BOSS_5 order), Achievements (26, save compat), HP balance & i18n
  local progMod = require("src.systems.progression")
  local enemiesJson = jsonMod.decode(love.filesystem.read("assets/data/enemies.json"))
  assert(enemiesJson.bosses["2"].hp == 108000 and enemiesJson.bosses["3"].hp == 165000 and enemiesJson.bosses["4"].hp == 340000 and enemiesJson.bosses["5"].hp == 46500,
    "enemies.json boss HP balance mismatch")

  local bestList = progMod.getBestiaryEntries()
  assert(#bestList == 46, "bestiary.json must have 46 entries (got " .. tostring(#bestList) .. ")")
  local idxB1, idxB5, idxB2 = 0, 0, 0
  for i, ent in ipairs(bestList) do
    if ent.id == "BOSS_1" then idxB1 = i
    elseif ent.id == "BOSS_5" then idxB5 = i
    elseif ent.id == "BOSS_2" then idxB2 = i end
  end
  assert(idxB1 > 0 and idxB5 == idxB1 + 1 and idxB2 == idxB5 + 1, "BOSS_5 must sit directly between BOSS_1 and BOSS_2 in bestiary.json")

  local achList = progMod.getAchievements()
  assert(#achList == 26, "achievements.json must have 26 entries (got " .. tostring(#achList) .. ")")
  local achAllBosses, achSandworm = nil, nil
  for _, a in ipairs(achList) do
    if a.id == "all_bosses_slain" then achAllBosses = a
    elseif a.id == "boss_sandworm" then achSandworm = a end
  end
  assert(achSandworm ~= nil and achSandworm.rewardGold == 325 and achSandworm.icon == "sand_fangs", "boss_sandworm definition mismatch")
  assert(achAllBosses ~= nil and achAllBosses.target == 5, "all_bosses_slain target must be 5")

  progMod.resetInMemory()
  progMod.recordRunProgress({ bossDefeated = 5 }, nil)
  assert(progMod.isAchievementUnlocked("boss_sandworm") == true, "bossDefeated=5 must unlock boss_sandworm")
  assert(progMod.getGold() == 325, "boss_sandworm must award 325 gold (got " .. tostring(progMod.getGold()) .. ")")
  assert(progMod.isHeroUnlocked("ROGUE") == false, "bossDefeated=5 must NOT unlock Kael (stays on Boss 2)")

  progMod.resetInMemory()
  for _, bid in ipairs({ 1, 2, 3, 4 }) do progMod.recordRunProgress({ bossDefeated = bid }, nil) end
  local p45 = progMod.getAchievementProgress(achAllBosses)
  assert(p45.current == 4 and p45.target == 5 and p45.unlocked == false, "4/5 bosses must keep all_bosses_slain locked")
  assert(progMod.isHeroUnlocked("ROGUE") == true, "bossDefeated=2 must unlock Kael")
  progMod.recordRunProgress({ bossDefeated = 5 }, nil)
  local p55 = progMod.getAchievementProgress(achAllBosses)
  assert(p55.current == 5 and p55.target == 5 and p55.unlocked == true, "5/5 bosses must unlock all_bosses_slain")

  -- Legacy save compatibility: existing unlocked all_bosses_slain with only {1,2,3,4} stays unlocked
  local prevWrite = love.filesystem.write
  local oldRead = love.filesystem.read
  local oldInfo = love.filesystem.getInfo
  local legacySave = jsonMod.encode({
    version = 1, gold = 500, talents = {},
    achievements = { "boss_vampire", "boss_monolith", "boss_reaper", "abyss_conqueror", "all_bosses_slain" },
    lifetimeStats = { bossesDefeated = { 1, 2, 3, 4 } },
  })
  -- Test via normalizeStore path by temporarily reading legacy JSON only when inMemoryOnly=false
  local okLeg, errLeg = pcall(function()
    love.filesystem.getInfo = function(path) if path == "save_v1.json" then return { type = "file" } end return oldInfo(path) end
    love.filesystem.read = function(path) if path == "save_v1.json" then return legacySave end return oldRead(path) end
    love.filesystem.write = function() return true end
    progMod.init({ inMemoryOnly = false })
  end)
  love.filesystem.getInfo = oldInfo
  love.filesystem.read = oldRead
  love.filesystem.write = prevWrite
  assert(okLeg, "Legacy save init failed: " .. tostring(errLeg))
  local legacyProg = progMod.getAchievementProgress(achAllBosses)
  assert(progMod.isAchievementUnlocked("all_bosses_slain") == true and legacyProg.unlocked == true and legacyProg.ratio == 1,
    "Legacy save with all_bosses_slain must remain unlocked")
  progMod.init({ inMemoryOnly = true })

  for _, lang in ipairs({ "pt-BR", "en", "es", "fr" }) do
    i18nMod.setLanguage(lang)
    for _, k in ipairs({
      "bestiary.BOSS_5.name", "creatures.BOSS_1.role", "creatures.BOSS_5.title", "creatures.BOSS_5.role",
      "creatures.BOSS_5.speedLabel", "creatures.BOSS_5.microLore", "creatures.BOSS_5.tactics",
      "achievements.boss_sandworm.title", "achievements.boss_sandworm.description", "achievements.boss_sandworm.lore",
      "achievements.boss_sandworm.tactics", "achievements.boss_sandworm.progress1", "achievements.boss_sandworm.progress2",
      "achievements.boss_monolith.description", "achievements.hero_kael.description", "achievements.boss_reaper.description",
      "achievements.all_bosses_slain.description", "achievements.all_bosses_slain.lore", "achievements.all_bosses_slain.progress1", "achievements.all_bosses_slain.tactics",
    }) do
      local v = i18nMod.t(k)
      assert(v and v ~= k and #v > 0, "Missing Phase 6 i18n key " .. k .. " in " .. lang)
    end
  end
  i18nMod.setLanguage(prevLang)

  -- 15. Phase 7: Deterministic 5-Act Full Campaign Run, Balance, Warp & Game Over BOSS_5 Audit
  assert(waves.WAVE_DEFS[10].startTime == 340 and waves.WAVE_DEFS[10].duration == 45, "Wave 10 must end at 385s")
  local runW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = false })
  playerMod.reset("KNIGHT")
  local rp = playerMod.player
  rp.x, rp.y = 0, 0; rp.iFrames = 999999; rp.bossIFrames = 999999
  local seenWaves = {}
  local expBossOrder = { 1, 5, 2, 3, 4 }
  local expBossThemes = { "VAMPIRE", "SANDWORM", "MONOLITH", "REAPER", "ABYSS" }
  local expBossHps = { 30000, 46500, 108000, 165000, 340000 }
  local expBossTimes = { 65, 140, 220, 300, 385 }
  local expPostRegions = { "DESERT", "ASHLANDS", "HIGHLANDS", "SANCTUARY" }
  local encounterIdx = 0
  for step = 1, 450 do
    waves.update(runW, worldMod, spawner, rp, 60, nil, mockCam)
    seenWaves[runW.waveLevel or 1] = true
    if runW.bossMode then
      encounterIdx = encounterIdx + 1
      local cb = runW.currentBoss
      assert(encounterIdx <= 5 and cb ~= nil, "Unexpected boss encounter #" .. tostring(encounterIdx))
      assert(cb.bossId == expBossOrder[encounterIdx], "Encounter #" .. encounterIdx .. " expected bossId " .. expBossOrder[encounterIdx] .. ", got " .. tostring(cb.bossId))
      assert(runW.arenaTheme == expBossThemes[encounterIdx], "Encounter #" .. encounterIdx .. " expected theme " .. expBossThemes[encounterIdx] .. ", got " .. tostring(runW.arenaTheme))
      assert(cb.maxHp == expBossHps[encounterIdx], "Encounter #" .. encounterIdx .. " expected maxHp " .. expBossHps[encounterIdx] .. ", got " .. tostring(cb.maxHp))
      assert(runW.hordeSeconds >= expBossTimes[encounterIdx], "Encounter #" .. encounterIdx .. " triggered early at " .. tostring(runW.hordeSeconds))
      cb.hp = 0; cb.dead = true; cb.actionState = "DEAD"
      waves.update(runW, worldMod, spawner, rp, 1.0, nil, mockCam)
      if encounterIdx < 5 then
        assert(not waves.isFinalBossEntry(cb), "Boss " .. tostring(cb.bossId) .. " must not be final")
        assert(runW.bossMode == false and runW.waitingForBossChest == true and #runW.chests >= 1,
          "Encounter #" .. encounterIdx .. " must pause for boss chest")
        waves.onBossChestCollected(runW, worldMod)
        assert(runW.arenaTheme == expPostRegions[encounterIdx],
          "Post-boss #" .. encounterIdx .. " expected region " .. expPostRegions[encounterIdx] .. ", got " .. tostring(runW.arenaTheme))
      else
        assert(waves.isFinalBossEntry(cb) == true, "Encounter #5 (Boss 4) must be final")
        assert(runW.bossesDefeated == 5 and runW.waitingForBossChest == false, "Final boss must conclude with 5 defeated and no chest wait")
        break
      end
    else
      -- Keep horde entity list empty between simulated seconds so all 450s execute instantaneously
      runW.enemies = {}
      runW.grid:rebuild(runW.enemies)
    end
  end
  assert(encounterIdx == 5 and runW.bossesDefeated == 5, "Full campaign must complete all 5 boss encounters")
  for wIdx = 1, 10 do
    assert(seenWaves[wIdx] == true, "Campaign simulation missed wave " .. tostring(wIdx))
  end
  assert(#runW.miniBossSchedule == 18, "Expected 18 scheduled minibosses, got " .. tostring(#runW.miniBossSchedule))
  for i = 1, #runW.miniBossSchedule do
    assert(runW.miniBossSchedule[i].spawned == true,
      "Miniboss #" .. i .. " (" .. tostring(runW.miniBossSchedule[i].type) .. " @" .. tostring(runW.miniBossSchedule[i].time) .. "s) was unreachable before 385s")
  end

  -- 5-Act Victory Rank calibration (720s agility window)
  local r5Fast = progMod.evaluateVictory({ kills = 2100, seconds = 700, evolvedCount = 2 })
  local r5Mid = progMod.evaluateVictory({ kills = 1200, seconds = 900, evolvedCount = 1 })
  local r5Slow = progMod.evaluateVictory({ kills = 150, seconds = 1250, evolvedCount = 0 })
  assert(r5Fast.grade == "S+", "5-act 700s 2100k run must achieve S+ (got " .. tostring(r5Fast.grade) .. ")")
  assert(r5Mid.score >= 70, "5-act 900s 1200k run must score >= 70 (got " .. tostring(r5Mid.score) .. ")")
  assert(r5Slow.grade == "A", "5-act 1250s slow run must remain grade A (got " .. tostring(r5Slow.grade) .. ")")

  -- devTools.warpToWave biome sync
  local wWarp = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
  devTools.warpToWave(wWarp, waves, spawner, 5, nil, nil)
  assert(wWarp.arenaTheme == "ASHLANDS", "warpToWave(5) from boss arena must switch to ASHLANDS (got " .. tostring(wWarp.arenaTheme) .. ")")

  -- Offscreen Game Over BOSS_5 Dossier render check (1280x720 and 390x844)
  local gomMod = require("src.ui.modals.gameOverModal")
  local hrMod = require("src.render.hordeRenderer")
  local widgetsMod = require("src.ui.widgets")
  local goPrevCanvas = love.graphics.getCanvas()
  local goOffD = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
  local goOffM = love.graphics.newCanvas(390, 844, { msaa = 0, dpiscale = 1 })
  local okGo, errGo = pcall(function()
    local goW = worldMod.new({ arenaTheme = "SANDWORM", sandboxMode = true })
    goW.isGameOver = true
    goW.seconds = 248; goW.waveLevel = 4; goW.kills = 584; goW.goldEarned = 310
    goW.killerInfo = { id = "BOSS_5", name = "Apófis, o Devorador das Dunas", category = "BOSS", attackSource = "QUICKSAND_MAW", damage = 51, pctHp = 88, color = "#d4a656" }
    goW.runResult = { isNewRecord = false, newlyUnlocked = {}, score = 12400 }
    playerMod.reset("KNIGHT")
    local gp = playerMod.player
    gp.level = 13; gp.hp = 0
    playerMod.applyUpgradeEffect("hammer_crush", gp)
    playerMod.applyUpgradeEffect("armor", gp)
    gomMod.setVerdictIndex(42)
    gomMod.setDeterministicTime(3.30)

    vgMod.reset(); vgMod.push(); vgMod.setAlpha(0.75)
    love.graphics.setCanvas({ goOffD, stencil = true })
    love.graphics.clear(0, 0, 0, 1)
    assert(hrMod.drawAttackingPreviewCreature("BOSS_5", { category = "BOSS", color = "#d4a656" }, 64, 64, 96, 1.5, 1.0) == true,
      "hordeRenderer.drawAttackingPreviewCreature must render BOSS_5")
    widgetsMod.beginFrame(-999, -999, 0.016)
    gomMod.draw(goW, gp, playerMod, 1280, 720, function() end)
    widgetsMod.endFrame()

    love.graphics.setCanvas({ goOffM, stencil = true })
    love.graphics.clear(0, 0, 0, 1)
    widgetsMod.beginFrame(-999, -999, 0.016)
    gomMod.draw(goW, gp, playerMod, 390, 844, function() end)
    widgetsMod.endFrame()

    local gtx, gty = vgMod.transformPoint(10, 20)
    assert(abs(vgMod.getAlpha() - 0.75) < 1e-4 and abs(gtx - 10) < 1e-4 and abs(gty - 20) < 1e-4,
      "vg unbalanced after Game Over BOSS_5 render")
    vgMod.pop(); vgMod.reset()
  end)
  if goPrevCanvas then love.graphics.setCanvas({ goPrevCanvas, stencil = true }) else love.graphics.setCanvas() end
  goOffD:release()
  goOffM:release()
  assert(okGo, "Game Over BOSS_5 offscreen render failed: " .. tostring(errGo))

  playerMod.reset("KNIGHT")
  return true
end

return M
