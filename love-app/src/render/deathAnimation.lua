-- 4-Act Dramatic Player Death Choreography (Zero-GC, 2.5D depth)
-- Act 1 (0..46f):   COLLAPSE   - Smoothstep camera zoom (2.28x), letterbox, weapon toss arc, impact & blood pool start
-- Act 2 (46..226f): SWARM      - 3.00s (180f) mobs pile ON TOP of the corpse, biting/pouncing with gore & torn cloth;
--                                covert swap Corpse -> Articulated Hero Skeleton at t >= 165 under full pack occlusion
-- Act 3 (226..292f):DISPERSE   - Outer then inner mobs scatter radially outward & fade, dolly-in 2.28x -> 2.46x unveils skeleton
-- Act 4 (292..330f):REVEAL     - Haunting stillness on exposed skeleton, broken relic, congealed pool & high-detail fallen weapon
--       (330..355f):TRANSITION - Grave bell toll + gothic crimson nova -> Game Over modal (persisting scene behind modal)

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local heroIndex = require("src.render.heroes.index")
local roland = require("src.render.heroes.roland")
local kragdorAxe = require("src.render.heroes.kragdorAxe")
local ignis = require("src.render.heroes.ignis")
local valeria = require("src.render.heroes.valeria")
local kael = require("src.render.heroes.kael")
local playerSkeleton = require("src.render.playerSkeleton")
local theme = require("src.ui.theme")

local M = {
  HERO_SOUL_PALETTES = {
    KNIGHT    = { primary = "#e74c3c", secondary = "#ff4757", core = "#ff7675", cloth = "#502575", clothAlt = "#f2e8d2" },
    BARBARIAN = { primary = "#c0392b", secondary = "#ff4757", core = "#ff7675", cloth = "#7f1d1d", clothAlt = "#36211a" },
    MAGE      = { primary = "#e74c3c", secondary = "#ff5252", core = "#ff7979", cloth = "#19141e", clothAlt = "#9b111e" },
    ALCHEMIST = { primary = "#d63031", secondary = "#ff4757", core = "#ff7675", cloth = "#1b4438", clothAlt = "#9b59b6" },
    ROGUE     = { primary = "#e74c3c", secondary = "#ff3838", core = "#ff7675", cloth = "#141021", clothAlt = "#6b21a8" },
  },
  TIMING = {
    COLLAPSE_END = 46,
    SWARM_END    = 226,  -- 46 + 180 = 3.00s full swarm on corpse
    SWAP_FRAME   = 165,  -- covert corpse -> skeleton swap under full pack occlusion
    DISPERSE_END = 292,
    REVEAL_END   = 330,
    DURATION     = 355,
  },
}

local max = math.max
local min = math.min
local abs = math.abs
local floor = math.floor
local cos = math.cos
local sin = math.sin
local sqrt = math.sqrt
local atan2 = math.atan2
local random = math.random
local PI = math.pi
local TAU = PI * 2

local COLLAPSE_END = M.TIMING.COLLAPSE_END
local SWARM_END    = M.TIMING.SWARM_END
local SWAP_FRAME   = M.TIMING.SWAP_FRAME
local DISPERSE_END = M.TIMING.DISPERSE_END
local REVEAL_END   = M.TIMING.REVEAL_END
local SEQ_DURATION = M.TIMING.DURATION

local MAX_SWARM_MOBS = 12
local MIN_SWARM_MOBS = 10

local FLYING_TYPES = {
  BAT = true,
  VAMPIRE_GARGOYLE = true,
  BLOOD_GARGOYLE = true,
  MIRROR_BANSHEE = true,
  MOBILE_HIVE = true,
}

local CRAWLER_TYPES = {
  STALKER = true,
  SPLITTER = true,
  SPLITTER_MINI = true,
  TRAIL_CRAWLER = true,
  CRYPT_WEAVER = true,
  BROOD_MATRIARCH = true,
}

local BIOME_SCAVENGERS = {
  CEMETERY  = { "ZOMBIE", "BAT", "CRYPT_WEAVER" },
  VAMPIRE   = { "ZOMBIE", "BAT" },
  DESERT    = { "TRAIL_CRAWLER", "STALKER", "ZOMBIE" },
  SANDWORM  = { "TRAIL_CRAWLER", "STALKER", "ZOMBIE" },
  ASHLANDS  = { "ZOMBIE", "MAGMA_SLAG", "SPLITTER_MINI" },
  MONOLITH  = { "ZOMBIE", "MAGMA_SLAG", "SPLITTER_MINI" },
  HIGHLANDS = { "ZOMBIE", "CRYPT_WEAVER", "BAT" },
  REAPER    = { "ZOMBIE", "VOID_SCAVENGER", "BAT" },
  SANCTUARY = { "ZOMBIE", "VOID_SCAVENGER", "BAT" },
  ABYSS     = { "VOID_SCAVENGER", "BAT", "SPLITTER_MINI" },
}

local SCAVENGER_RADIUS = {
  ZOMBIE = 13,
  BAT = 11,
  CRYPT_WEAVER = 12,
  TRAIL_CRAWLER = 12,
  STALKER = 13,
  MAGMA_SLAG = 13,
  SPLITTER_MINI = 10,
  VOID_SCAVENGER = 12,
}

local FOLEY_SFX = { "worm_bite_snap", "blade_hit", "hit" }

-- Pre-compiled radial gradients (zero allocation during draw)
local SPOTLIGHT_STOPS = vg.compileStops({
  { 0.00, "rgba(4, 2, 6, 0.00)" },
  { 0.42, "rgba(7, 3, 10, 0.48)" },
  { 0.78, "rgba(4, 1, 6, 0.82)" },
  { 1.00, "rgba(2, 1, 4, 0.98)" },
})

local SWARM_TINT_STOPS = vg.compileStops({
  { 0.00, "rgba(120, 12, 20, 0.00)" },
  { 0.60, "rgba(75, 6, 14, 0.16)" },
  { 1.00, "rgba(28, 2, 6, 0.38)" },
})

local REVEAL_MOON_STOPS = vg.compileStops({
  { 0.00, "rgba(215, 220, 240, 0.07)" },
  { 0.45, "rgba(140, 145, 175, 0.025)" },
  { 1.00, "rgba(0, 0, 0, 0.00)" },
})

local NOVA_FLASH_STOPS = vg.compileStops({
  { 0.00, "rgba(255, 226, 220, 0.86)" },
  { 0.32, "rgba(196, 42, 46, 0.68)" },
  { 0.74, "rgba(18, 4, 8, 0.84)" },
  { 1.00, "rgba(5, 1, 3, 0.95)" },
})

local SPILL_STOPS = vg.compileStops({
  { 0.00, "rgba(155, 89, 182, 0.68)" },
  { 0.65, "rgba(108, 33, 138, 0.42)" },
  { 1.00, "rgba(52, 16, 72, 0.00)" },
})

local SPILL_EVOLVED_STOPS = vg.compileStops({
  { 0.00, "rgba(162, 155, 254, 0.72)" },
  { 0.65, "rgba(108, 92, 231, 0.44)" },
  { 1.00, "rgba(48, 36, 110, 0.00)" },
})

-- Pre-allocated skip-hint hit rect (zero GC)
local SKIP_HIT_RECT = { active = false, x = 0, y = 0, w = 0, h = 0 }

local function clamp01(x)
  if x < 0 then return 0 end
  if x > 1 then return 1 end
  return x
end

local function smoothstep(x)
  local p = clamp01(x)
  return p * p * (3 - 2 * p)
end

local function lerp(a, b, t)
  return a + (b - a) * t
end

local function ensureSeq(world)
  if not world then return nil end
  if not world.deathSeq then
    world.deathSeq = {
      active = false,
      phase = "NONE",
      timer = 0,
      duration = SEQ_DURATION,
      startZoom = 1.25,
      targetZoom = 1.25 * 2.28,
      revealZoom = 1.25 * 2.46,
      fallProgress = 0,
      evaporateProgress = 0,
      bloodSpread = 0,
      bloodDry = 0,
      skeletonProgress = 0,
      isSkeletonReady = false,
      mobFadeAlpha = 1.0,
      projectileFadeAlpha = 1.0,
      hudAlpha = 1.0,
      isBossBattle = false,
      transitionFlash = 0,
      swarmEntries = {},
      bgEntries = {},
      bossAnchors = {},
      particles = {},
      shockwaves = {},
      droppedWeapon = nil,
      hasTriggeredImpact = false,
      hasTriggeredWeaponDust = false,
      hasTriggeredSwap = false,
      hasTriggeredDisperse = false,
      hasTriggeredNova = false,
      hasMidHeartbeat = false,
      nextFoleyTimer = 18,
      heroKey = "KNIGHT",
      palette = M.HERO_SOUL_PALETTES.KNIGHT,
      onComplete = nil,
    }
  end
  return world.deathSeq
end

function M.isActive(world)
  return world ~= nil and world.deathSeq ~= nil and world.deathSeq.active == true
end

function M.isSkeletonVisible(world)
  if not world then return false end
  if world.isGameOver then return true end
  local seq = world.deathSeq
  return seq ~= nil and seq.isSkeletonReady == true
end

function M.getSkeletonProgress(world)
  if M.isSkeletonVisible(world) then return 1.0 end
  local seq = world and world.deathSeq
  return (seq and seq.skeletonProgress) or 0.0
end

function M.getHudAlpha(world)
  if not world then return 1.0 end
  local seq = world.deathSeq
  if seq and seq.active then
    return (seq.hudAlpha ~= nil) and seq.hudAlpha or 1.0
  end
  if world.isGameOver then
    return 0.0
  end
  return 1.0
end

function M.getPlayerSortY(world, player)
  if not player then return 0 end
  local standY = (player.y or 0) + (player.radius or 14) * 0.55
  local lieY = (player.y or 0) - 8
  if world and world.isGameOver then
    return lieY
  end
  local seq = world and world.deathSeq
  if not seq or not seq.active then
    return standY
  end
  if seq.phase == "SWARM" or seq.phase == "DISPERSE" or seq.phase == "REVEAL" or seq.phase == "TRANSITION" then
    return lieY
  end
  local fp = seq.fallProgress or 0
  local p = smoothstep((fp - 0.30) / 0.55)
  return lerp(standY, lieY, p)
end

function M.getMobFadeAlpha(world)
  if not world then return 1.0 end
  local seq = world.deathSeq
  local isBossBattle = (seq and seq.isBossBattle) or (world.bossMode == true)
  if seq and seq.active then
    if isBossBattle then return 1.0 end
    return (seq.mobFadeAlpha ~= nil) and seq.mobFadeAlpha or 1.0
  end
  if world.isGameOver and not isBossBattle then
    return 0.0
  end
  return 1.0
end

function M.getProjectileFadeAlpha(world)
  if not world then return 1.0 end
  local seq = world.deathSeq
  if seq and seq.active then
    return (seq.projectileFadeAlpha ~= nil) and seq.projectileFadeAlpha or 1.0
  end
  if world.isGameOver then
    return 0.0
  end
  return 1.0
end

function M.getSkipHitRect()
  return SKIP_HIT_RECT
end

function M.reset(world, cam)
  SKIP_HIT_RECT.active = false
  if world and world.deathSeq then
    local seq = world.deathSeq
    seq.active = false
    seq.phase = "NONE"
    seq.timer = 0
    seq.duration = SEQ_DURATION
    seq.fallProgress = 0
    seq.evaporateProgress = 0
    seq.bloodSpread = 0
    seq.bloodDry = 0
    seq.skeletonProgress = 0
    seq.isSkeletonReady = false
    seq.mobFadeAlpha = 1.0
    seq.projectileFadeAlpha = 1.0
    seq.hudAlpha = 1.0
    seq.isBossBattle = false
    seq.transitionFlash = 0
    seq.swarmEntries = {}
    seq.bgEntries = {}
    seq.bossAnchors = {}
    seq.particles = {}
    seq.shockwaves = {}
    seq.droppedWeapon = nil
    seq.hasTriggeredImpact = false
    seq.hasTriggeredWeaponDust = false
    seq.hasTriggeredSwap = false
    seq.hasTriggeredDisperse = false
    seq.hasTriggeredNova = false
    seq.hasMidHeartbeat = false
    seq.nextFoleyTimer = 18
    seq.onComplete = nil
  end
  if cam then
    cam.cinematic.isCinematic = false
    cam.cinematic.letterboxProgress = 0
    cam.resetZoom()
  end
end

local function clearCombatProjectiles(world)
  if not world then return end
  if world.bullets and #world.bullets > 0 then world.bullets = {} end
  if world.enemyBullets and #world.enemyBullets > 0 then world.enemyBullets = {} end
  if world.bossProjectiles and #world.bossProjectiles > 0 then world.bossProjectiles = {} end
  if world.bossTelegraphs and #world.bossTelegraphs > 0 then world.bossTelegraphs = {} end
  if world.bossShockwaves and #world.bossShockwaves > 0 then world.bossShockwaves = {} end
end

local function stripNonBossEnemies(world)
  if not world or not world.enemies then return end
  local kept = {}
  local enemies = world.enemies
  for i = 1, #enemies do
    local e = enemies[i]
    if e and e.isBoss and not e._deathScavenger then
      kept[#kept + 1] = e
    end
  end
  world.enemies = kept
  world.dyingEnemies = {}
  if world.grid then world.grid:rebuild(world.enemies) end
end

local function sanitizeSwarmEnemy(e)
  e.emergeTimer = 0
  e.hitFlash = 0
  e.freezeTimer = 0
  e.burnTimer = 0
  e.poisonTimer = 0
  e.roarMarkTimer = 0
  e.corrodeStacks = 0
  e.burrowTrail = nil
  e._deathAlpha = 1.0
  e.jumpZ = 0
  e.leapState = nil
  e.isCharging = false
  e.chargeWindupTimer = 0
  e.landingSplashTimer = 0
  e.fuseState = nil
  e.fuseTimer = 0
  e.sniperCharge = 0
  e.flameState = nil
  e.shootTimer = 0
  e.rangedCastTimer = 0
  e.shadowBoltTimer = 0
  e.activeChainHook = nil
  e.hookWindup = nil
  e.lanceState = nil
  e.spikeBurstTimer = 0
  e.spikeHits = 0
  e.isStealthed = false
  e.isDecoy = false
  e.combatState = "CHASE"

  local bt = e.baseType
  if bt == "STALKER" then
    e.stalkerState = "EXPOSED"
    e.dashState = "idle"
  elseif bt == "CURSED_CHEST" then
    e.isAwakeMimic = true
  elseif bt == "BASALT_GARGOYLE" or bt == "BLOOD_GARGOYLE" then
    e.isStoneForm = false
    e.isAirborne = false
    e.elevZ = 0
  elseif bt == "VAMPIRE_GARGOYLE" then
    e.gargoyleState = "ORBIT"
    e.elevZ = 6
  elseif bt == "MAGMA_SLAG" then
    e.slagState = "CHASE"
    e.slagFuse = 0
  end
  if e.isMiniBoss then
    e.actionState = "CHASE"
    e.currentSkill = nil
  end
end

local function spawnBiomeScavenger(world, px, py, idx, totalNeeded)
  local themeKey = (world and world.arenaTheme) or "CEMETERY"
  local pool = BIOME_SCAVENGERS[themeKey] or BIOME_SCAVENGERS.CEMETERY
  local bType = pool[((idx - 1) % #pool) + 1]
  local ang = ((idx - 1) / max(1, totalNeeded)) * TAU + (random() - 0.5) * 0.48
  local dist = 138 + random() * 58
  local sx = px + cos(ang) * dist
  local sy = py + sin(ang) * dist * 0.72
  local e = {
    x = sx,
    y = sy,
    hp = 90,
    maxHp = 90,
    radius = SCAVENGER_RADIUS[bType] or 13,
    baseType = bType,
    variant = (idx - 1) % 4,
    slagVariant = ((idx - 1) % 3) + 1,
    slagState = "CHASE",
    stalkerState = "EXPOSED",
    gargoyleVariant = ((idx - 1) % 5) + 1,
    facing = (sx >= px) and -1 or 1,
    seed = 100 + idx * 17.3,
    crawlPhaseOffset = random() * TAU,
    isCrawler = CRAWLER_TYPES[bType] == true,
    emergeTimer = 0,
    combatState = "CHASE",
    _deathScavenger = true,
    _deathAlpha = 1.0,
  }
  if not world.enemies then world.enemies = {} end
  world.enemies[#world.enemies + 1] = e
  return e
end

local function buildSwarmRoster(world, seq, px, py)
  local candidates = {}
  local enemies = world.enemies or {}
  local bossAnchors = {}

  for i = 1, #enemies do
    local e = enemies[i]
    if e and not e.dead and not e.isBossSubTarget then
      if e.isBoss then
        local dx = (e.x or 0) - px
        local dy = (e.y or 0) - py
        local d = sqrt(dx * dx + dy * dy)
        if d < 96 then
          local backAng = (d > 2) and atan2(dy, dx) or (-PI * 0.5)
          -- Prefer boss looming slightly behind the spotlight rather than in front of the skeleton
          if sin(backAng) > 0.15 then backAng = -PI * 0.5 + ((dx >= 0) and 0.45 or -0.45) end
          bossAnchors[#bossAnchors + 1] = {
            boss = e,
            targetX = px + cos(backAng) * 108,
            targetY = py + sin(backAng) * 78 - 18,
          }
        end
      elseif (e.hp or 0) > 0 then
        local dx = (e.x or 0) - px
        local dy = (e.y or 0) - py
        candidates[#candidates + 1] = { enemy = e, distSq = dx * dx + dy * dy }
      end
    end
  end

  table.sort(candidates, function(a, b) return a.distSq < b.distSq end)

  local drafted = {}
  local draftedSet = {}
  local miniCount = 0
  local flyerCount = 0

  -- Prefer regular horde mobs for the inner devouring pile; allow at most 1 miniboss & 3 flyers
  for i = 1, #candidates do
    if #drafted >= MAX_SWARM_MOBS then break end
    local e = candidates[i].enemy
    local isMini = not not e.isMiniBoss
    local isFly = FLYING_TYPES[e.baseType] == true
    local skip = false
    if isMini and miniCount >= 1 then skip = true end
    if isFly and flyerCount >= 3 then skip = true end
    if not skip then
      drafted[#drafted + 1] = e
      draftedSet[e] = true
      if isMini then miniCount = miniCount + 1 end
      if isFly then flyerCount = flyerCount + 1 end
    end
  end

  -- Guarantee dense swarm even in sparse / hazard / boss deaths
  if #drafted < MIN_SWARM_MOBS then
    local needed = MIN_SWARM_MOBS - #drafted
    for k = 1, needed do
      local sc = spawnBiomeScavenger(world, px, py, k, needed)
      drafted[#drafted + 1] = sc
      draftedSet[sc] = true
    end
  end

  -- Assign 2.5D pile slots: ground inner ring (over corpse), ground outer huddle, overhead flyers
  local groundInnerTarget = 5
  local innerIdx = 0
  local outerIdx = 0
  local flyIdx = 0
  local entries = {}

  -- Put non-miniboss ground units first so miniboss always takes the outer ring
  table.sort(drafted, function(a, b)
    local ap = a.isMiniBoss and 2 or (FLYING_TYPES[a.baseType] and 1 or 0)
    local bp = b.isMiniBoss and 2 or (FLYING_TYPES[b.baseType] and 1 or 0)
    if ap ~= bp then return ap < bp end
    return (a.seed or 0) < (b.seed or 0)
  end)

  -- Count ground mobs for balanced angle spacing
  local totalGround = 0
  local totalFly = 0
  for i = 1, #drafted do
    if FLYING_TYPES[drafted[i].baseType] then totalFly = totalFly + 1 else totalGround = totalGround + 1 end
  end
  local innerTotal = min(groundInnerTarget, max(1, totalGround))
  local outerTotal = max(1, totalGround - innerTotal)

  for i = 1, #drafted do
    local e = drafted[i]
    sanitizeSwarmEnemy(e)
    local isFly = FLYING_TYPES[e.baseType] == true
    local ring, slotAng, slotRx, slotRy, delay, escAng, escSpd

    if isFly then
      flyIdx = flyIdx + 1
      ring = "flyer"
      slotAng = ((flyIdx - 1) / max(1, totalFly)) * TAU + 0.4
      slotRx = 18 + (flyIdx % 2) * 8
      slotRy = 10 + (flyIdx % 2) * 5
      delay = random() * 6
      escAng = slotAng + (random() - 0.5) * 0.4
      escSpd = 4.4 + random() * 1.4
    elseif (not e.isMiniBoss) and innerIdx < innerTotal then
      innerIdx = innerIdx + 1
      ring = "inner"
      -- Distribute across circle with explicit front bias (positive sin) so mobs visually pile OVER the corpse
      local baseAng = ((innerIdx - 1) / max(1, innerTotal)) * TAU + 0.32
      if innerIdx == 1 then baseAng = PI * 0.52 end      -- dead front-center covering torso!
      if innerIdx == 2 then baseAng = PI * 0.22 end      -- front-right over head/weapon side
      if innerIdx == 3 then baseAng = PI * 0.80 end      -- front-left over legs
      slotAng = baseAng + (random() - 0.5) * 0.16
      slotRx = 6 + (innerIdx % 3) * 4.5
      slotRy = 4.5 + (innerIdx % 2) * 3.8
      delay = 5 + random() * 11
      escAng = slotAng + (random() - 0.5) * 0.35
      escSpd = 3.5 + random() * 1.3
    else
      outerIdx = outerIdx + 1
      ring = "outer"
      slotAng = ((outerIdx - 1) / max(1, outerTotal)) * TAU + 0.65
      slotRx = (e.isMiniBoss and 34 or 19) + random() * 11
      slotRy = (e.isMiniBoss and 22 or 12) + random() * 7
      delay = random() * 8
      escAng = slotAng + (random() - 0.5) * 0.3
      escSpd = 3.8 + random() * 1.3
    end

    entries[#entries + 1] = {
      enemy = e,
      ring = ring,
      slotAngle = slotAng,
      slotRx = slotRx,
      slotRy = slotRy,
      bitePhase = random() * TAU,
      biteRate = 0.20 + random() * 0.10,
      disperseDelay = delay,
      escapeAngle = escAng,
      escapeSpeed = escSpd,
      fleeSpeed = 0.4,
      isFlyer = isFly,
      startedFleeing = false,
      startX = e.x,
      startY = e.y,
    }
  end

  local bgEntries = {}
  for i = 1, #candidates do
    local e = candidates[i].enemy
    if not draftedSet[e] then
      local dx = (e.x or 0) - px
      local dy = (e.y or 0) - py
      e._deathAlpha = 1.0
      bgEntries[#bgEntries + 1] = {
        enemy = e,
        escapeAngle = (dx == 0 and dy == 0) and (random() * TAU) or atan2(dy, dx),
        fleeSpeed = 0.8 + random() * 1.4,
      }
    end
  end

  seq.swarmEntries = entries
  seq.bgEntries = bgEntries
  seq.bossAnchors = bossAnchors
end

local function spawnParticle(seq, p, cap)
  if #seq.particles >= cap then
    table.remove(seq.particles, 1)
  end
  seq.particles[#seq.particles + 1] = p
end

local function emitSwapBurst(seq, px, py, cap)
  local pal = seq.palette or M.HERO_SOUL_PALETTES.KNIGHT
  local c1 = pal.cloth or "#502575"
  local c2 = pal.clothAlt or "#c0392b"
  -- Hero-colored torn cloth shreds fluttering outward from beneath the pile
  for i = 1, 8 do
    local ang = (i / 8) * TAU + (random() - 0.5) * 0.45
    local spd = 1.0 + random() * 1.9
    spawnParticle(seq, {
      kind = "cloth_shred",
      x = px + (random() - 0.5) * 14,
      y = py + 2 + (random() - 0.5) * 6,
      vx = cos(ang) * spd,
      vy = sin(ang) * spd * 0.55 - 1.1 - random() * 0.9,
      gravity = 0.08,
      rot = random() * TAU,
      vRot = (random() - 0.5) * 0.32,
      w = 2.6 + random() * 2.2,
      h = 1.4 + random() * 1.4,
      color = (i % 2 == 0) and c1 or c2,
      life = 32 + random() * 16,
      maxLife = 48,
    }, cap)
  end
  -- Crimson splatter burst
  for i = 1, 10 do
    local ang = (i / 10) * TAU + (random() - 0.5) * 0.5
    local spd = 1.1 + random() * 2.3
    spawnParticle(seq, {
      kind = "blood_drop",
      x = px + (random() - 0.5) * 10,
      y = py + 4,
      vx = cos(ang) * spd,
      vy = sin(ang) * spd * 0.45 - 1.3 - random() * 1.2,
      gravity = 0.14,
      floorY = py + 11 + random() * 7,
      size = 1.1 + random() * 1.1,
      color = (i % 2 == 0) and "#9b111e" or "#5c0a12",
      life = 28 + random() * 14,
      maxLife = 42,
    }, cap)
  end
  -- Pale bone dust puffs
  for i = 1, 4 do
    local ang = random() * TAU
    spawnParticle(seq, {
      kind = "smoke",
      x = px + cos(ang) * (4 + random() * 6),
      y = py + 4 + sin(ang) * 3,
      vx = cos(ang) * 0.45,
      vy = -0.35 - random() * 0.35,
      growRate = 0.18,
      color = "rgba(220, 208, 188, 0.28)",
      size = 4.2 + random() * 3.0,
      life = 34,
      maxLife = 34,
    }, cap)
  end
end

local function finishDeathSequence(world)
  local seq = world and world.deathSeq
  if not seq then return end
  SKIP_HIT_RECT.active = false
  seq.active = false
  seq.phase = "DONE"
  seq.hudAlpha = 0
  seq.isSkeletonReady = true
  seq.skeletonProgress = 1.0
  seq.bloodSpread = 1.0
  seq.bloodDry = max(seq.bloodDry or 0, 0.85)
  world.isGameOver = true
  -- Deliberately preserve zoomed camera, letterbox, exposed skeleton, blood pool, fallen weapon, spotlight & embers behind Game Over modal.
  if seq.onComplete then seq.onComplete() end
end

function M.start(world, player, cam, audioMod, onComplete)
  if not world or not player then return end
  local seq = ensureSeq(world)
  if seq.active then return end

  local baseZoom = (cam and (cam.baseZoom or cam.zoom)) or 1.25
  local heroKey = player.characterKey or "KNIGHT"
  local facing = (player.facing and player.facing < 0) and -1 or 1

  seq.active = true
  seq.phase = "COLLAPSE"
  seq.timer = 0
  seq.duration = SEQ_DURATION
  seq.startZoom = baseZoom
  seq.targetZoom = baseZoom * 2.28
  seq.revealZoom = baseZoom * 2.46
  seq.fallProgress = 0
  seq.evaporateProgress = 0
  seq.bloodSpread = 0
  seq.bloodDry = 0
  seq.skeletonProgress = 0
  seq.isSkeletonReady = false
  seq.mobFadeAlpha = 1.0
  seq.projectileFadeAlpha = 1.0
  seq.hudAlpha = 1.0
  seq.isBossBattle = (world.bossMode == true) or (world.currentBoss ~= nil)
  seq.transitionFlash = 0
  seq.particles = {}
  seq.shockwaves = {}
  seq.hasTriggeredImpact = false
  seq.hasTriggeredWeaponDust = false
  seq.hasTriggeredSwap = false
  seq.hasTriggeredDisperse = false
  seq.hasTriggeredNova = false
  seq.hasMidHeartbeat = false
  seq.nextFoleyTimer = 20
  seq.heroKey = heroKey
  seq.palette = M.HERO_SOUL_PALETTES[heroKey] or M.HERO_SOUL_PALETTES.KNIGHT
  seq.onComplete = onComplete

  -- Clear player active combat velocities cleanly
  player.vx, player.vy = 0, 0
  player.pushVx, player.pushVy = 0, 0
  player.isMoving = false
  player.iFrames = 0
  player.dashDuration = 0
  player.ignisDashDuration = 0
  player.ignisBeamTimer = 0
  player.isPhasing = false
  player.invisTimer = 0
  player.berserkTimer = 0
  player.staffCastTimer = 0
  player.potionThrowTimer = 0
  player.alchemistSkillTimer = 0
  player.alchemistSkillDisoriented = false

  local isEvolved = (heroKey == "KNIGHT" and not not player.evolvedHammer)
    or (heroKey == "BARBARIAN" and not not player.evolvedAxe)
    or (heroKey == "MAGE" and not not player.evolvedStaff)
    or (heroKey == "ALCHEMIST" and not not player.evolvedPotion)
    or (heroKey == "ROGUE" and not not player.evolvedSword)

  local startX = player.x + facing * 8
  local startY = player.y + 6
  local endX = player.x + facing * 27
  local endY = player.y + 12
  seq.droppedWeapon = {
    heroKey = heroKey,
    x = startX,
    y = startY,
    startX = startX,
    startY = startY,
    endX = endX,
    endY = endY,
    bounceZ = 0,
    spinStart = facing * 0.20,
    angle = facing * 0.20,
    targetAngle = facing * 0.92,
    alpha = 1.0,
    evolved = isEvolved,
  }

  buildSwarmRoster(world, seq, player.x, player.y)

  if cam then
    cam.cinematic.isCinematic = true
    cam.setZoom(seq.startZoom)
  end

  if audioMod then
    if audioMod.setFilterMode then audioMod.setFilterMode("death") end
    if audioMod.play then audioMod.play("death_heartbeat", 0.95, { noJitter = true }) end
  end
end

function M.skip(world, cam)
  local seq = world and world.deathSeq
  if not seq or not seq.active or (seq.timer or 0) <= 15 then return false end

  seq.fallProgress = 1.0
  seq.evaporateProgress = 1.0
  seq.bloodSpread = 1.0
  seq.bloodDry = 0.85
  seq.skeletonProgress = 1.0
  seq.isSkeletonReady = true
  seq.projectileFadeAlpha = 0
  seq.hudAlpha = 0
  seq.mobFadeAlpha = seq.isBossBattle and 1.0 or 0.0

  if seq.droppedWeapon then
    seq.droppedWeapon.x = seq.droppedWeapon.endX or seq.droppedWeapon.x
    seq.droppedWeapon.y = seq.droppedWeapon.endY or seq.droppedWeapon.y
    seq.droppedWeapon.angle = seq.droppedWeapon.targetAngle or seq.droppedWeapon.angle
    seq.droppedWeapon.bounceZ = 0
    seq.droppedWeapon.alpha = 1.0
  end

  if cam then
    cam.setZoom(seq.revealZoom or seq.targetZoom or cam.zoom)
    cam.cinematic.letterboxProgress = 1.0
  end

  clearCombatProjectiles(world)
  stripNonBossEnemies(world)
  finishDeathSequence(world)
  return true
end

function M.update(world, player, cam, dt60, audioMod)
  local seq = world and world.deathSeq
  if not seq or not seq.active then return false end

  dt60 = dt60 or 1.0
  seq.timer = seq.timer + dt60
  local t = seq.timer
  local px = player.x or 0
  local py = player.y or 0
  local isPerf = graphicsQuality.isPerformance()
  local particleCap = isPerf and 50 or 95

  -- 1. Camera zoom (0..80 -> 2.28x, 226..298 dolly-in -> 2.46x) + smooth pan + letterbox
  if cam then
    local curZoom
    if t < SWARM_END then
      local zoomP = smoothstep(t / 80)
      curZoom = lerp(seq.startZoom, seq.targetZoom, zoomP)
    else
      local dollyP = smoothstep((t - SWARM_END) / 72)
      curZoom = lerp(seq.targetZoom, seq.revealZoom, dollyP)
    end
    cam.setZoom(curZoom)

    local curViewW = cam.viewW / cam.zoom
    local curViewH = cam.viewH / cam.zoom
    local targetCamX = px - curViewW * 0.5
    local targetCamY = (py + 4) - curViewH * 0.5
    local camPanSpeed = 1 - (1 - 0.14) ^ dt60
    cam.x = cam.x + (targetCamX - cam.x) * camPanSpeed
    cam.y = cam.y + (targetCamY - cam.y) * camPanSpeed

    local lbSpeed = 1 - (1 - 0.10) ^ dt60
    local lb = cam.cinematic.letterboxProgress or 0
    cam.cinematic.letterboxProgress = lb + (1.0 - lb) * lbSpeed
    cam.decayShake(dt60)
  end

  -- 2. HUD glide out (0..22f) & combat projectile fade (0..38f)
  seq.hudAlpha = max(0, 1.0 - smoothstep(t / 22))
  seq.projectileFadeAlpha = max(0, 1.0 - smoothstep(t / 38))
  if t >= 38 then
    clearCombatProjectiles(world)
  end

  -- 3. Smoothly pull any overlapping boss slightly behind the spotlight so it looms instead of blocking
  local anchors = seq.bossAnchors
  if anchors and #anchors > 0 then
    local pullRate = 1 - (1 - 0.08) ^ dt60
    for i = 1, #anchors do
      local a = anchors[i]
      local b = a.boss
      if b and not b.dead then
        b.x = b.x + (a.targetX - b.x) * pullRate
        b.y = b.y + (a.targetY - b.y) * pullRate
      end
    end
  end

  -- 4. Parabolic weapon toss with damped bounce (t = 18..50f)
  local w = seq.droppedWeapon
  if w then
    if t < 18 then
      w.x = w.startX
      w.y = w.startY
      w.bounceZ = 0
      w.angle = w.spinStart
    elseif t < 48 then
      local u = clamp01((t - 18) / 30)
      local ease = 1 - (1 - u) * (1 - u)
      w.x = lerp(w.startX, w.endX, ease)
      w.y = lerp(w.startY, w.endY, ease)
      w.angle = lerp(w.spinStart, w.targetAngle, ease)
      if u < 0.72 then
        local b1 = u / 0.72
        w.bounceZ = sin(b1 * PI) * 14
      else
        local b2 = (u - 0.72) / 0.28
        w.bounceZ = sin(b2 * PI) * 4.5
        if not seq.hasTriggeredWeaponDust then
          seq.hasTriggeredWeaponDust = true
          for di = 1, 5 do
            local ang = (di / 5) * TAU
            spawnParticle(seq, {
              kind = "dust",
              x = lerp(w.startX, w.endX, 0.72),
              y = lerp(w.startY, w.endY, 0.72) + 2,
              vx = cos(ang) * (0.6 + random() * 0.9),
              vy = sin(ang) * 0.35 - 0.3,
              drag = 0.88,
              color = "rgba(185, 168, 148, 0.55)",
              size = 1.6 + random() * 1.4,
              life = 18,
              maxLife = 18,
            }, particleCap)
          end
        end
      end
    else
      w.x = w.endX
      w.y = w.endY
      w.angle = w.targetAngle
      w.bounceZ = 0
    end
  end

  -- 5. Act state machine
  local swarm = seq.swarmEntries or {}
  local bg = seq.bgEntries or {}

  if t < COLLAPSE_END then
    -- ACT 1: COLLAPSE (0..46f)
    seq.phase = "COLLAPSE"
    seq.fallProgress = (min(1.0, t / 40)) ^ 1.85
    if t >= 38 then
      seq.bloodSpread = min(0.45, ((t - 38) / 8) * 0.45)
    end
    if t >= 38 and not seq.hasTriggeredImpact then
      seq.hasTriggeredImpact = true
      if audioMod and audioMod.play then audioMod.play("death_collapse", 0.95, { noJitter = true }) end
      if cam and cam.triggerShake then cam.triggerShake(7) end
      seq.shockwaves[#seq.shockwaves + 1] = {
        x = px, y = py + 11,
        startRadius = 8, radius = 8, maxRadius = 46,
        color = "rgba(255, 240, 235, 0.62)",
        lineWidth = 1.9,
        life = 22, maxLife = 22,
      }
      local dustCount = isPerf and 8 or 14
      for i = 0, dustCount - 1 do
        local ang = (i / dustCount) * TAU + (random() - 0.5) * 0.4
        local spd = 1.2 + random() * 2.1
        spawnParticle(seq, {
          kind = "dust",
          x = px + cos(ang) * 4,
          y = py + 11 + sin(ang) * 2,
          vx = cos(ang) * spd,
          vy = sin(ang) * spd * 0.5,
          drag = 0.91,
          color = "rgba(180, 160, 140, 0.62)",
          size = 2.0 + random() * 2.2,
          life = 24 + random() * 14,
          maxLife = 38,
        }, particleCap)
      end
    end

    -- Swarm mobs sprint inward aggressively toward assigned pile slots
    local rushFrac = 1 - (1 - 0.088) ^ dt60
    for i = 1, #swarm do
      local en = swarm[i]
      local e = en.enemy
      local tx = px + cos(en.slotAngle) * en.slotRx
      local ty = (py + 6) + sin(en.slotAngle) * en.slotRy
      e.x = e.x + (tx - e.x) * rushFrac
      e.y = e.y + (ty - e.y) * rushFrac
      e.facing = (px >= e.x) and 1 or -1
      e.moveAngle = atan2(ty - e.y, tx - e.x)
      e.aimAngle = e.moveAngle
      e.crawlPhaseOffset = (e.crawlPhaseOffset or 0) + 0.24 * dt60
      e.combatState = "CHASE"
      e._deathAlpha = 1.0
    end
    -- Background mobs slowly creep closer
    for i = 1, #bg do
      local be = bg[i].enemy
      local ang = atan2(py - be.y, px - be.x)
      be.x = be.x + cos(ang) * 0.9 * dt60
      be.y = be.y + sin(ang) * 0.9 * dt60
      be.facing = (px >= be.x) and 1 or -1
      be.moveAngle = ang
    end

  elseif t < SWARM_END then
    -- ACT 2: SWARM (46..226f = 3.00s mobs devouring on top of the corpse!)
    seq.phase = "SWARM"
    seq.fallProgress = 1.0
    seq.mobFadeAlpha = 1.0
    seq.bloodSpread = min(1.0, 0.45 + smoothstep((t - COLLAPSE_END) / 154) * 0.55)
    seq.evaporateProgress = min(0.45, ((t - COLLAPSE_END) / 180) * 0.45)

    -- Mid-swarm deep heartbeat for dread
    if t >= 115 and not seq.hasMidHeartbeat then
      seq.hasMidHeartbeat = true
      if audioMod and audioMod.play then audioMod.play("death_heartbeat", 0.72, { noJitter = true, pitch = 0.92 }) end
    end

    -- Subtle muffled biting/tearing foley + micro-tremor
    seq.nextFoleyTimer = (seq.nextFoleyTimer or 28) - dt60
    if seq.nextFoleyTimer <= 0 then
      seq.nextFoleyTimer = 26 + random() * 14
      if audioMod and audioMod.play then
        local sfx = FOLEY_SFX[random(1, #FOLEY_SFX)]
        audioMod.play(sfx, 0.24 + random() * 0.14, { noJitter = true, pitch = 0.72 + random() * 0.20 })
      end
      if cam and cam.triggerShake then cam.triggerShake(1.0) end
    end

    -- Covert Corpse -> Skeleton swap under full occlusion of the pack at t >= 165
    if t >= SWAP_FRAME and not seq.hasTriggeredSwap then
      seq.hasTriggeredSwap = true
      seq.isSkeletonReady = true
      seq.skeletonProgress = 1.0
      emitSwapBurst(seq, px, py, particleCap)
      if audioMod and audioMod.play then
        audioMod.play("blade_hit", 0.42, { noJitter = true, pitch = 0.68 })
      end
    end

    -- Animate swarm mobs piling, jostling, pouncing & biting inward
    local holdRate = 1 - (1 - 0.14) ^ dt60
    for i = 1, #swarm do
      local en = swarm[i]
      local e = en.enemy
      en.bitePhase = en.bitePhase + en.biteRate * dt60
      local cycle = (en.bitePhase % TAU) / TAU
      local lunge = 0
      if en.isFlyer then
        local orbitAng = en.slotAngle + (t - COLLAPSE_END) * 0.048
        local tx = px + cos(orbitAng) * en.slotRx
        local ty = (py - 8) + sin(orbitAng * 2) * en.slotRy * 0.55
        e.x = e.x + (tx - e.x) * holdRate
        e.y = e.y + (ty - e.y) * holdRate
        e.elevZ = 8 + sin(en.bitePhase * 1.3) * 5
        e.facing = (px >= e.x) and 1 or -1
        e.moveAngle = atan2(py - e.y, px - e.x)
        e.combatState = (cycle > 0.62) and "STRIKE" or "CHASE"
      else
        if cycle < 0.46 then
          e.combatState = "CHASE"
          e.jumpZ = 0
          if e.isMiniBoss then e.actionState = "CHASE" end
        elseif cycle < 0.72 then
          e.combatState = "WINDUP"
          e.jumpZ = (en.ring == "inner") and 1.5 or 0.5
          lunge = -1.6
          if e.isMiniBoss then e.actionState = "WINDUP" end
        else
          local sp = (cycle - 0.72) / 0.28
          local hop = sin(sp * PI)
          e.combatState = "STRIKE"
          e.jumpZ = hop * (en.ring == "inner" and 4.5 or 2.8)
          lunge = hop * (en.ring == "inner" and 6.2 or 4.2)
          if e.isMiniBoss then e.actionState = "STRIKE" end
        end

        local wobble = sin(en.bitePhase * 0.55 + i) * 2.2
        local ang = en.slotAngle + wobble * 0.03
        local baseX = px + cos(ang) * en.slotRx
        local baseY = (py + 6) + sin(ang) * en.slotRy
        local inAng = atan2((py + 6) - baseY, px - baseX)
        local tx = baseX + cos(inAng) * lunge
        local ty = baseY + sin(inAng) * lunge
        e.x = e.x + (tx - e.x) * holdRate
        e.y = e.y + (ty - e.y) * holdRate
        e.facing = (px >= e.x) and 1 or -1
        e.moveAngle = inAng
        e.aimAngle = inAng
        e.crawlPhaseOffset = (e.crawlPhaseOffset or 0) + 0.28 * dt60
      end
      e._deathAlpha = 1.0
    end

    -- Background mobs slowly converge toward the edge of the spotlight
    for i = 1, #bg do
      local be = bg[i].enemy
      local dx, dy = px - be.x, py - be.y
      local d = sqrt(dx * dx + dy * dy)
      if d > 68 then
        local ang = atan2(dy, dx)
        be.x = be.x + cos(ang) * 0.45 * dt60
        be.y = be.y + sin(ang) * 0.45 * dt60
        be.facing = (px >= be.x) and 1 or -1
        be.moveAngle = ang
      end
    end

    -- Frenzy particles: blood droplets, cloth shreds, brief claw arcs & sparse crimson haze
    if random() < (isPerf and 0.16 or 0.34) * dt60 then
      local ang = random() * TAU
      local spd = 0.8 + random() * 1.8
      spawnParticle(seq, {
        kind = "blood_drop",
        x = px + (random() - 0.5) * 16,
        y = py + 4 + (random() - 0.5) * 8,
        vx = cos(ang) * spd,
        vy = -1.2 - random() * 1.4,
        gravity = 0.14,
        floorY = py + 10 + random() * 9,
        size = 0.9 + random() * 1.0,
        color = (random() < 0.5) and "#a61120" or "#610812",
        life = 22 + random() * 14,
        maxLife = 36,
      }, particleCap)
    end
    if random() < (isPerf and 0.05 or 0.11) * dt60 then
      local pal = seq.palette or M.HERO_SOUL_PALETTES.KNIGHT
      local ang = random() * TAU
      spawnParticle(seq, {
        kind = "cloth_shred",
        x = px + (random() - 0.5) * 16,
        y = py + 3 + (random() - 0.5) * 6,
        vx = cos(ang) * (0.6 + random() * 1.1),
        vy = -0.9 - random() * 0.8,
        gravity = 0.07,
        rot = random() * TAU,
        vRot = (random() - 0.5) * 0.28,
        w = 2.0 + random() * 1.8,
        h = 1.2 + random() * 1.1,
        color = (random() < 0.6) and (pal.cloth or "#502575") or (pal.clothAlt or "#c0392b"),
        life = 26 + random() * 14,
        maxLife = 40,
      }, particleCap)
    end
    if random() < (isPerf and 0.06 or 0.14) * dt60 then
      spawnParticle(seq, {
        kind = "claw_arc",
        x = px + (random() - 0.5) * 18,
        y = py + 2 + (random() - 0.5) * 10,
        rot = random() * TAU,
        size = 6 + random() * 5,
        color = (random() < 0.45) and "#ff6b6b" or "#d8c8b8",
        life = 9 + random() * 4,
        maxLife = 13,
      }, particleCap)
    end
    if random() < (isPerf and 0.09 or 0.18) * dt60 then
      spawnParticle(seq, {
        kind = "smoke",
        x = px + (random() - 0.5) * 18,
        y = py + 4,
        vx = (random() - 0.5) * 0.25,
        vy = -(0.5 + random() * 0.65),
        growRate = 0.16,
        color = "rgba(130, 18, 24, 0.16)",
        size = 4.5 + random() * 5.0,
        life = 42,
        maxLife = 42,
      }, particleCap)
    end
    if random() < (isPerf and 0.14 or 0.28) * dt60 then
      spawnParticle(seq, {
        kind = "soul",
        x = px + (random() - 0.5) * 20,
        y = py + 5 + (random() - 0.5) * 10,
        vx = (random() - 0.5) * 0.35,
        vy = -(0.75 + random() * 1.1),
        swayPhase = random() * TAU,
        swaySpeed = 0.06 + random() * 0.05,
        swayAmp = 0.35 + random() * 0.45,
        size = 0.75 + random() * 0.75,
        color = (random() < 0.35) and "#ff4757" or "#c0392b",
        coreColor = "#ff7675",
        life = 38 + random() * 22,
        maxLife = 60,
      }, particleCap)
    end

  elseif t < DISPERSE_END then
    -- ACT 3: DISPERSE (226..292f) — mobs scatter outward revealing the skeleton!
    seq.phase = "DISPERSE"
    seq.fallProgress = 1.0
    seq.isSkeletonReady = true
    seq.skeletonProgress = 1.0
    seq.bloodSpread = 1.0
    seq.bloodDry = min(0.85, ((t - SWARM_END) / (REVEAL_END - SWARM_END)) * 0.85)
    seq.evaporateProgress = min(0.82, 0.45 + ((t - SWARM_END) / 66) * 0.37)

    if not seq.hasTriggeredDisperse then
      seq.hasTriggeredDisperse = true
      if audioMod and audioMod.play then
        audioMod.play("death_evaporate", 0.85, { noJitter = true })
        audioMod.play("vamp_bat_swarm", 0.40, { noJitter = true, pitch = 0.88 })
      end
      seq.shockwaves[#seq.shockwaves + 1] = {
        x = px, y = py + 6,
        startRadius = 8, radius = 8, maxRadius = 78,
        color = "rgba(215, 195, 200, 0.45)",
        lineWidth = 1.4,
        life = 26, maxLife = 26,
      }
      for _ = 1, 14 do
        spawnParticle(seq, {
          kind = "soul",
          x = px + (random() - 0.5) * 20,
          y = py + 4 + (random() - 0.5) * 8,
          vx = (random() - 0.5) * 0.45,
          vy = -(0.9 + random() * 1.6),
          swayPhase = random() * TAU,
          swaySpeed = 0.07 + random() * 0.05,
          swayAmp = 0.4 + random() * 0.55,
          size = 0.8 + random() * 0.9,
          color = (random() < 0.35) and "#ff6b81" or "#c0392b",
          coreColor = "#ffe5e5",
          life = 44 + random() * 24,
          maxLife = 68,
        }, particleCap)
      end
    end

    local dtDisp = t - SWARM_END
    for i = 1, #swarm do
      local en = swarm[i]
      local e = en.enemy
      if dtDisp >= en.disperseDelay then
        en.startedFleeing = true
        en.fleeSpeed = min(en.escapeSpeed, en.fleeSpeed + 0.32 * dt60)
        local ca, sa = cos(en.escapeAngle), sin(en.escapeAngle)
        e.x = e.x + ca * en.fleeSpeed * dt60
        e.y = e.y + sa * en.fleeSpeed * 0.78 * dt60
        e.facing = (ca >= 0) and 1 or -1
        e.moveAngle = en.escapeAngle
        e.aimAngle = en.escapeAngle
        e.combatState = "CHASE"
        if e.isMiniBoss then e.actionState = "CHASE" end
        e.jumpZ = en.isFlyer and 0 or abs(sin(t * 0.32 + i)) * 2.4
        e.crawlPhaseOffset = (e.crawlPhaseOffset or 0) + 0.32 * dt60

        local dx, dy = e.x - px, e.y - (py + 6)
        local dist = sqrt(dx * dx + dy * dy)
        local distFade = clamp01(1 - (dist - 58) / 96)
        local timeFade = clamp01(1 - (t - 262) / 26)
        e._deathAlpha = distFade * timeFade
      else
        e._deathAlpha = 1.0
      end
    end

    local bgFade = clamp01(1 - dtDisp / 52)
    for i = 1, #bg do
      local be = bg[i]
      local e = be.enemy
      local ca, sa = cos(be.escapeAngle), sin(be.escapeAngle)
      e.x = e.x + ca * (be.fleeSpeed + 1.4) * dt60
      e.y = e.y + sa * (be.fleeSpeed + 1.4) * 0.78 * dt60
      e.facing = (ca >= 0) and 1 or -1
      e.moveAngle = be.escapeAngle
      e._deathAlpha = bgFade
    end

    if t >= 288 then
      stripNonBossEnemies(world)
      seq.swarmEntries = {}
      seq.bgEntries = {}
      if not seq.isBossBattle then
        seq.mobFadeAlpha = 0.0
      end
    end

  elseif t < REVEAL_END then
    -- ACT 4A: REVEAL (292..330f) — haunting stillness on the unobstructed hero skeleton
    seq.phase = "REVEAL"
    seq.fallProgress = 1.0
    seq.isSkeletonReady = true
    seq.skeletonProgress = 1.0
    seq.bloodSpread = 1.0
    seq.bloodDry = min(0.85, ((t - SWARM_END) / (REVEAL_END - SWARM_END)) * 0.85)
    seq.evaporateProgress = min(1.0, 0.82 + ((t - DISPERSE_END) / 38) * 0.18)
    if not seq.isBossBattle then seq.mobFadeAlpha = 0.0 end

    if random() < (isPerf and 0.10 or 0.22) * dt60 then
      spawnParticle(seq, {
        kind = "soul",
        x = px + (random() - 0.5) * 16,
        y = py + 5 + (random() - 0.5) * 6,
        vx = (random() - 0.5) * 0.2,
        vy = -(0.55 + random() * 0.8),
        swayPhase = random() * TAU,
        swaySpeed = 0.06,
        swayAmp = 0.35,
        size = 0.65 + random() * 0.55,
        color = "#e74c3c",
        coreColor = "#ff9999",
        life = 36 + random() * 18,
        maxLife = 54,
      }, particleCap)
    end

  else
    -- ACT 4B: TRANSITION (330..355f) — Grave Bell Toll & Crimson Nova -> Game Over
    seq.phase = "TRANSITION"
    seq.fallProgress = 1.0
    seq.isSkeletonReady = true
    seq.skeletonProgress = 1.0
    seq.bloodSpread = 1.0
    seq.bloodDry = 0.85
    seq.evaporateProgress = 1.0
    if not seq.isBossBattle then seq.mobFadeAlpha = 0.0 end

    if not seq.hasTriggeredNova then
      seq.hasTriggeredNova = true
      if audioMod and audioMod.play then
        audioMod.play("death_nova", 0.85, { noJitter = true })
        audioMod.play("tombstone_slam", 0.80, { noJitter = true })
        audioMod.play("bell_toll", 0.85, { noJitter = true })
      end
      if cam and cam.triggerShake then cam.triggerShake(9) end
      seq.transitionFlash = 0.90

      seq.shockwaves[#seq.shockwaves + 1] = {
        x = px, y = py + 5,
        startRadius = 8, radius = 8, maxRadius = 155,
        color = "#e74c3c",
        lineWidth = 2.4,
        life = 28, maxLife = 28,
      }
      seq.shockwaves[#seq.shockwaves + 1] = {
        x = px, y = py + 5,
        startRadius = 4, radius = 4, maxRadius = 105,
        color = "#ff4757",
        lineWidth = 1.5,
        life = 22, maxLife = 22,
      }

      for i = 0, 27 do
        local ang = (i / 28) * TAU + (random() - 0.5) * 0.2
        local spd = 2.2 + random() * 3.5
        spawnParticle(seq, {
          kind = "nova_spark",
          x = px, y = py + 5,
          vx = cos(ang) * spd,
          vy = sin(ang) * spd,
          drag = 0.93,
          size = 0.85 + random() * 0.85,
          color = (i % 2 == 0) and "#ff3838" or "#c0392b",
          coreColor = "#ff7675",
          life = 28 + random() * 16,
          maxLife = 44,
        }, particleCap + 32)
      end
    end

    seq.transitionFlash = max(0, (seq.transitionFlash or 0) - 0.036 * dt60)
  end

  -- Tick sequence particles
  local parts = seq.particles
  for i = #parts, 1, -1 do
    local p = parts[i]
    p.life = p.life - dt60
    if p.kind == "soul" then
      p.swayPhase = (p.swayPhase or 0) + (p.swaySpeed or 0) * dt60
      p.x = p.x + sin(p.swayPhase) * (p.swayAmp or 0) * dt60
      p.y = p.y + p.vy * dt60
      p.vy = p.vy - 0.018 * dt60
    elseif p.kind == "blood_drop" then
      p.vy = p.vy + (p.gravity or 0.14) * dt60
      p.x = p.x + p.vx * dt60
      p.y = p.y + p.vy * dt60
      if p.floorY and p.y >= p.floorY then
        p.y = p.floorY
        p.vx = 0
        p.vy = 0
      end
    elseif p.kind == "cloth_shred" then
      p.vy = p.vy + (p.gravity or 0.08) * dt60
      p.vx = p.vx * (0.95 ^ dt60)
      p.x = p.x + p.vx * dt60
      p.y = p.y + p.vy * dt60
      p.rot = (p.rot or 0) + (p.vRot or 0) * dt60
    elseif p.kind == "smoke" then
      p.x = p.x + p.vx * dt60
      p.y = p.y + p.vy * dt60
      p.size = p.size + (p.growRate or 0.18) * dt60
    elseif p.kind == "claw_arc" then
      -- Static crisp scratch flash fading by life
    else
      local dFactor = (p.drag or 0.93) ^ dt60
      p.vx = p.vx * dFactor
      p.vy = p.vy * dFactor
      p.x = p.x + p.vx * dt60
      p.y = p.y + p.vy * dt60
    end
    if p.life <= 0 then
      table.remove(parts, i)
    end
  end

  -- Tick sequence shockwaves
  local sws = seq.shockwaves
  for i = #sws, 1, -1 do
    local sw = sws[i]
    sw.life = sw.life - dt60
    local p = 1 - max(0, sw.life / max(1, sw.maxLife))
    local startR = sw.startRadius or 10
    sw.radius = startR + (sw.maxRadius - startR) * p
    if sw.life <= 0 then
      table.remove(sws, i)
    end
  end

  if t >= (seq.duration or SEQ_DURATION) then
    finishDeathSequence(world)
    return false
  end

  return true
end

local function renderFallenWeapon(w, tFrame)
  if not w or (w.alpha or 0) <= 0.01 then return end
  local hk = w.heroKey or "KNIGHT"
  local evolved = not not w.evolved
  local charDef = heroIndex.getCharacter(hk)
  local cCol = (charDef and charDef.color) or {}
  local bz = w.bounceZ or 0

  -- Grounded contact shadow beneath weapon
  vg.push()
  vg.translate(w.x, w.y)
  vg.mulAlpha(w.alpha or 1.0)
  local shScale = max(0.55, 1 - bz * 0.028)
  vg.setFillColor("rgba(6, 3, 6, 0.52)")
  vg.fillEllipse(0, 3.0, 12.5 * shScale, 4.4 * shScale, 0.08, 12)
  vg.pop()

  -- Spilled reagent puddle beneath Valéria's dropped flask
  if hk == "ALCHEMIST" and bz <= 1.0 then
    vg.push()
    vg.translate(w.x + 2.5, w.y + 4.0)
    vg.mulAlpha((w.alpha or 1.0) * 0.85)
    vg.setFillGradient(vg.radialGradientCompiled(0, 0, 1, 0, 0, 9.5, evolved and SPILL_EVOLVED_STOPS or SPILL_STOPS))
    vg.fillEllipse(0, 0, 9.5, 4.2, -0.18, 14)
    vg.pop()
  end

  vg.push()
  vg.translate(w.x, w.y - bz)
  vg.rotate(w.angle or 0)
  vg.mulAlpha(w.alpha or 1.0)

  if hk == "KNIGHT" then
    vg.scale(0.95, 0.95)
    vg.translate(0, -1)
    roland.drawHammer(cCol, evolved, 0.22, true)
  elseif hk == "BARBARIAN" then
    vg.translate(0, -6)
    kragdorAxe.draw(cCol, { isEvolved = evolved, isBerserk = false, isDetailed = true })
  elseif hk == "MAGE" then
    vg.scale(0.90, 0.90)
    ignis.drawStaff(cCol, evolved, tFrame or 0, 0.08, true)
  elseif hk == "ALCHEMIST" then
    vg.scale(1.08, 1.08)
    valeria.drawFlask({ isEvolved = evolved, isVolatile = false, isDetailed = true, tFrame = tFrame or 0 })
  else -- ROGUE
    vg.rotate(-PI * 0.5)
    vg.translate(-5.5, 0)
    vg.scale(0.96, 0.96)
    kael.drawDagger(cCol, { isEvolved = evolved, isSpectral = false, isDetailed = true })
  end

  vg.pop()
end

function M.drawFallenWeaponPreview(heroKey, x, y, angle, alpha, scale, evolved, tFrame)
  vg.reset()
  vg.push()
  vg.translate(x or 0, y or 0)
  if scale and scale ~= 1 then
    vg.scale(scale, scale)
  end
  renderFallenWeapon({
    heroKey = heroKey or "KNIGHT",
    x = 0,
    y = 0,
    angle = angle or 0.92,
    alpha = alpha or 1.0,
    evolved = not not evolved,
    bounceZ = 0,
  }, tFrame or 0)
  vg.pop()
  vg.reset()
end

function M.drawGround(world, player)
  local seq = world and world.deathSeq
  if not world or not player then return end
  if not (seq and seq.active) and not world.isGameOver then return end
  local spread = world.isGameOver and 1.0 or (seq and seq.bloodSpread or 0)
  if spread <= 0.01 then return end
  local dry = world.isGameOver and 0.85 or (seq and seq.bloodDry or 0)
  vg.reset()
  playerSkeleton.drawBloodPool(player.x, player.y, player.facing or 1, spread, dry, 1.0)
  vg.reset()
end

function M.drawFallenWeapon(world, tFrame)
  local seq = world and world.deathSeq
  if not seq or not seq.droppedWeapon then return end
  if not seq.active and not world.isGameOver then return end
  vg.reset()
  renderFallenWeapon(seq.droppedWeapon, tFrame)
  vg.reset()
end

function M.drawSkeleton(world, player, heroKey, tFrame)
  if not player then return end
  local seq = world and world.deathSeq
  local ember = 0
  if world and world.isGameOver then
    ember = 0.42
  elseif seq and seq.active then
    if seq.phase == "DISPERSE" then
      ember = 0.25 + clamp01((seq.timer - SWARM_END) / 50) * 0.50
    elseif seq.phase == "REVEAL" then
      ember = 0.72
    elseif seq.phase == "TRANSITION" then
      ember = 0.95
    else
      ember = 0.18
    end
  end
  vg.reset()
  playerSkeleton.drawSkeleton(heroKey or (seq and seq.heroKey) or "KNIGHT", player.x, player.y, player.facing or 1, {
    alpha = 1.0,
    emberGlow = ember,
    tFrame = tFrame or 0,
  })
  vg.reset()
end

function M.drawWorld(world)
  local seq = world and world.deathSeq
  if not seq then return end
  if not seq.active and not world.isGameOver then return end

  vg.reset()

  -- 1. Shockwaves (2.5D ellipse aspect 0.65)
  local shockwaves = seq.shockwaves or {}
  for i = 1, #shockwaves do
    local sw = shockwaves[i]
    local frac = max(0, sw.life / max(1, sw.maxLife))
    if frac > 0.005 then
      vg.push()
      vg.setAlpha(frac)
      vg.setStrokeColor(sw.color or "#e74c3c")
      vg.setLineWidth((sw.lineWidth or 2.0) * frac)
      vg.strokeEllipse(sw.x, sw.y, sw.radius, sw.radius * 0.65, 0, 32)
      vg.pop()
    end
  end

  -- 2. Particles: Dust, Smoke & Cloth lower layer -> Blood Drops & Claw Arcs -> Soul & Nova Sparks
  local particles = seq.particles or {}
  for i = 1, #particles do
    local p = particles[i]
    local kind = p.kind
    if kind == "dust" or kind == "smoke" then
      local frac = max(0, min(1, p.life / max(1, p.maxLife)))
      if frac > 0.005 then
        vg.push()
        vg.setAlpha(frac)
        vg.setFillColor(p.color or "rgba(150, 20, 25, 0.16)")
        vg.fillCircle(p.x, p.y, p.size, kind == "smoke" and 14 or 10)
        vg.pop()
      end
    elseif kind == "cloth_shred" then
      local frac = max(0, min(1, p.life / max(1, p.maxLife)))
      if frac > 0.005 then
        vg.push()
        vg.translate(p.x, p.y)
        vg.rotate(p.rot or 0)
        vg.setAlpha(frac)
        vg.setFillColor(p.color or "#502575")
        local hw, hh = (p.w or 2.4) * 0.5, (p.h or 1.4) * 0.5
        vg.fillRect(-hw, -hh, hw * 2, hh * 2)
        vg.pop()
      end
    end
  end

  for i = 1, #particles do
    local p = particles[i]
    local kind = p.kind
    if kind == "blood_drop" then
      local frac = max(0, min(1, p.life / max(1, p.maxLife)))
      if frac > 0.005 then
        vg.push()
        vg.setAlpha(frac)
        vg.setFillColor(p.color or "#9b111e")
        vg.fillCircle(p.x, p.y, p.size or 1.2, 8)
        vg.pop()
      end
    elseif kind == "claw_arc" then
      local frac = max(0, min(1, p.life / max(1, p.maxLife)))
      if frac > 0.005 then
        local sz = p.size or 8
        vg.push()
        vg.translate(p.x, p.y)
        vg.rotate(p.rot or 0)
        vg.setAlpha(frac * 0.85)
        vg.setStrokeColor(p.color or "#ff6b6b")
        vg.setLineWidth(1.0 * frac)
        vg.beginPath()
        vg.moveTo(-sz, 1.5); vg.quadraticCurveTo(0, -2.5, sz, 1.2, 6)
        vg.stroke()
        vg.pop()
      end
    end
  end

  for i = 1, #particles do
    local p = particles[i]
    local kind = p.kind
    if kind == "soul" or kind == "nova_spark" then
      local frac = max(0, min(1, p.life / max(1, p.maxLife)))
      if frac > 0.005 then
        vg.push()
        vg.setAlpha(frac)
        vg.setFillColor(p.color or "#ff4757")
        vg.fillCircle(p.x, p.y, p.size, 10)
        if (p.size or 0) > 1.2 then
          vg.setFillColor(p.coreColor or "#ff7675")
          vg.fillCircle(p.x, p.y, p.size * 0.45, 8)
        end
        vg.pop()
      end
    end
  end

  vg.reset()
end

function M.drawScreenOverlay(world, viewW, viewH)
  local seq = world and world.deathSeq
  if not world then return end
  if not (seq and seq.active) and not world.isGameOver then return end

  local cx = viewW * 0.5
  local cy = viewH * 0.5
  local maxDim = max(viewW, viewH)
  -- Responsive framing so mobile portrait (390x844) retains an intimate spotlight around the skeleton
  local refDim = (viewW < viewH) and (viewW * 1.25) or maxDim
  local t = (seq and seq.timer) or 0

  vg.reset()

  -- 1. Cool sepulchral highlight cone subtly kissing the revealed skeleton
  local moonAlpha = 0
  if world.isGameOver then
    moonAlpha = 0.85
  elseif seq and seq.active and t >= SWARM_END then
    moonAlpha = min(0.85, ((t - SWARM_END) / 45) * 0.85)
  end
  if moonAlpha > 0.005 then
    vg.push()
    vg.setAlpha(moonAlpha)
    vg.setFillGradient(vg.radialGradientCompiled(cx, cy, 4, cx, cy, refDim * 0.24, REVEAL_MOON_STOPS))
    vg.fillRect(0, 0, viewW, viewH)
    vg.pop()
  end

  -- 2. Subtle crimson dread tint during Act 2 SWARM frenzy
  local swarmTint = 0
  if seq and seq.active and t >= COLLAPSE_END and t < DISPERSE_END then
    if t < SWARM_END then
      swarmTint = smoothstep((t - COLLAPSE_END) / 28) * 0.85
    else
      swarmTint = (1 - smoothstep((t - SWARM_END) / 46)) * 0.85
    end
  end
  if swarmTint > 0.005 then
    vg.push()
    vg.setAlpha(swarmTint)
    vg.setFillGradient(vg.radialGradientCompiled(cx, cy, refDim * 0.08, cx, cy, refDim * 0.62, SWARM_TINT_STOPS))
    vg.fillRect(0, 0, viewW, viewH)
    vg.pop()
  end

  -- 3. Responsive radial spotlight vignette centered on hero / skeleton
  local spotAlpha = world.isGameOver and 0.86 or min(0.86, (t / 32) * 0.86)
  if spotAlpha > 0.005 then
    local innerR = max(36, refDim * 0.095)
    local outerR = max(viewW, viewH) * ((viewW < viewH) and 0.56 or 0.60)
    vg.push()
    vg.setAlpha(spotAlpha)
    vg.setFillGradient(vg.radialGradientCompiled(cx, cy, innerR, cx, cy, outerR, SPOTLIGHT_STOPS))
    vg.fillRect(0, 0, viewW, viewH)
    vg.pop()
  end

  -- 4. Controlled 4-stop radial Gothic Crimson Nova Flash
  local flashAlpha = (seq and seq.transitionFlash) or 0
  if flashAlpha > 0.005 then
    vg.push()
    vg.setAlpha(flashAlpha)
    vg.setFillGradient(vg.radialGradientCompiled(cx, cy, 26, cx, cy, maxDim * 0.68, NOVA_FLASH_STOPS))
    vg.fillRect(0, 0, viewW, viewH)
    vg.pop()
  end

  vg.reset()
  love.graphics.setShader()
  love.graphics.setColor(1, 1, 1, 1)
end

function M.drawSkipHint(world, cam, viewW, viewH, _fonts, i18n, tFrame, isTouch)
  SKIP_HIT_RECT.active = false
  local seq = world and world.deathSeq
  if not seq or not seq.active then return nil end
  local t = seq.timer or 0
  if t < 35 or t >= 325 then return nil end

  local vw = max(1, viewW or 1280)
  local vh = max(1, viewH or 720)
  local lb = (cam and cam.cinematic and cam.cinematic.letterboxProgress) or 0
  local barH = floor(vh * 0.11 * lb)
  if barH < 24 then return nil end

  local fadeIn = smoothstep((t - 35) / 18)
  local fadeOut = 1.0 - smoothstep((t - 307) / 18)
  local pulse = 0.72 + 0.18 * sin((tFrame or 0) * 0.07)
  local alpha = fadeIn * fadeOut * pulse
  if alpha <= 0.02 then return nil end

  local labelKey = isTouch and "match.bossIntro.skipTouch" or "match.bossIntro.skipDesktop"
  local label = (i18n and i18n.t) and i18n.t(labelKey) or (isTouch and "TOCAR PARA PULAR" or "[ESPAÇO] PULAR")
  local font = theme.font("cinzel", isTouch and 10.5 or 11, 700)
  local textW = font:getWidth(label)
  local pillH = min(barH - 10, isTouch and 28 or 26)
  local pillW = textW + 24
  local rightMargin = (vw < vh) and 14 or 22
  local px = floor(vw - rightMargin - pillW)
  local py = floor(vh - barH * 0.5 - pillH * 0.5)

  local lg = love.graphics
  local prevFont = lg.getFont()
  lg.setColor(0.07, 0.04, 0.07, 0.78 * alpha)
  theme.drawChamferRect("fill", px, py, pillW, pillH, 5)
  lg.setColor(241 / 255, 196 / 255, 15 / 255, 0.52 * alpha)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", px, py, pillW, pillH, 5)
  lg.setFont(font)
  lg.setColor(245 / 255, 228 / 255, 185 / 255, 0.94 * alpha)
  lg.printf(label, px, py + floor((pillH - font:getHeight()) * 0.5), pillW, "center")
  lg.setFont(prevFont)
  lg.setColor(1, 1, 1, 1)

  SKIP_HIT_RECT.active = true
  SKIP_HIT_RECT.x = px
  SKIP_HIT_RECT.y = py
  SKIP_HIT_RECT.w = pillW
  SKIP_HIT_RECT.h = pillH
  return SKIP_HIT_RECT
end

M.drawScreenFlash = M.drawScreenOverlay

return M
