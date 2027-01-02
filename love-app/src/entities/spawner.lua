-- Enemy & Squad Spawner + Atomic Horde Cleanup & SpatialGrid Sync
-- Fixes stale-index 60s boss transition crash by ALWAYS calling world.grid:rebuild(world.enemies).

local minibossAI = require("src.entities.minibossAI")
local bossRegistry = require("src.entities.bosses.bossRegistry")
local worldEvents = require("src.systems.worldEvents")
local barks = require("src.systems.barks")
local pickups = require("src.systems.pickups")
local waves = require("src.systems.waves")
local arenaObstacles = require("src.world.arenaObstacles")
local enemyDeaths = require("src.render.enemyDeaths")

local M = {}

local cos = math.cos
local sin = math.sin
local abs = math.abs
local atan2 = math.atan2
local max = math.max
local min = math.min
local floor = math.floor
local random = math.random
local TAU = math.pi * 2

-- 700ms at 60Hz fixed simulation step
M.DEFAULT_EMERGE_FRAMES = 42

local function getViewportHalfExtents(cam)
  local vw = (cam and cam.viewW) or 1280
  local vh = (cam and cam.viewH) or 720
  local baseZoom = max(0.4, (cam and (cam.baseZoom or cam.zoom)) or 1.25)
  local curW = (cam and cam.camViewW) or (vw / baseZoom)
  local curH = (cam and cam.camViewH) or (vh / baseZoom)
  local halfW = max(curW, vw / baseZoom) * 0.5
  local halfH = max(curH, vh / baseZoom) * 0.5
  return halfW, halfH
end

function M.getOffscreenSpawnPoint(player, cam, forcedAngle, minMargin, maxMargin)
  local px = player and player.x or 0
  local py = player and player.y or 0
  local halfW, halfH = getViewportHalfExtents(cam)
  local refX = (cam and cam.x and cam.camViewW) and (cam.x + cam.camViewW * 0.5) or px
  local refY = (cam and cam.y and cam.camViewH) and (cam.y + cam.camViewH * 0.5) or py
  local lo = minMargin or 72
  local hi = maxMargin or (lo + 68)
  local margin = lo + random() * max(0, hi - lo)
  local ang = forcedAngle or (random() * TAU)
  local ca = cos(ang)
  local sa = sin(ang)
  local padX = halfW + margin + abs(refX - px)
  local padY = halfH + margin + abs(refY - py)
  local distX = (abs(ca) > 1e-5) and (padX / abs(ca)) or 1e9
  local distY = (abs(sa) > 1e-5) and (padY / abs(sa)) or 1e9
  local dist = min(distX, distY)
  return px + ca * dist, py + sa * dist, ang
end

function M.pushOutsideViewport(x, y, player, cam, minMargin)
  local px = player and player.x or 0
  local py = player and player.y or 0
  local halfW, halfH = getViewportHalfExtents(cam)
  local refX = (cam and cam.x and cam.camViewW) and (cam.x + cam.camViewW * 0.5) or px
  local refY = (cam and cam.y and cam.camViewH) and (cam.y + cam.camViewH * 0.5) or py
  local m = minMargin or 72
  local inCamBox = abs(x - refX) <= (halfW + m) and abs(y - refY) <= (halfH + m)
  local inPlayerBox = abs(x - px) <= (halfW + m) and abs(y - py) <= (halfH + m)
  if inCamBox or inPlayerBox then
    local ang = atan2(y - py, x - px)
    if x == px and y == py then ang = random() * TAU end
    local nx, ny = M.getOffscreenSpawnPoint(player, cam, ang, m, m + 24)
    return nx, ny
  end
  return x, y
end

local CRAWLER_TYPES = {
  STALKER = true,
  SPLITTER = true,
  SPLITTER_MINI = true,
  TRAIL_CRAWLER = true,
  CRYPT_WEAVER = true,
  BROOD_MATRIARCH = true,
}

local RANGED_TYPES = {
  NECRO = true,
  SHOOTER = true,
  TOLL_BELLRINGER = true,
  PLAGUE_APOTHECARY = true,
  RUNE_SCRIBE = true,
  FORGE_PYREGUARD = true,
  MIRROR_BANSHEE = true,
  SNIPER_CULTIST = true,
}

function M.clearHordeAndRebuildGrid(world)
  if not world then return end
  world.enemies = {}
  world.dyingEnemies = {}
  world.enemyBullets = {}
  world.telegraphZones = {}
  world.shockwaves = {}
  world.bossShockwaves = {}
  world.bossTelegraphs = {}
  world.bossProjectiles = {}
  world.voidVortices = {}
  world.grid:rebuild(world.enemies)
end

function M.dissolveHordeForBoss(world, player, bossEntry, combat)
  if not world then return end
  local banished = nil
  local px = (player and player.x) or 0
  local py = (player and player.y) or 0
  local enemies = world.enemies
  if player and enemies and #enemies > 0 then
    local nearSq = 420 * 420
    local farSq = 680 * 680
    local cap = 18
    banished = {}
    for i = 1, #enemies do
      local e = enemies[i]
      if e and not e.dead and not e.isBoss and not e.isBossSubTarget then
        local dx = (e.x or 0) - px
        local dy = (e.y or 0) - py
        if dx * dx + dy * dy <= nearSq then
          banished[#banished + 1] = e
          if #banished >= cap then break end
        end
      end
    end
    if #banished < cap then
      for i = 1, #enemies do
        local e = enemies[i]
        if e and not e.dead and not e.isBoss and not e.isBossSubTarget then
          local dx = (e.x or 0) - px
          local dy = (e.y or 0) - py
          local dSq = dx * dx + dy * dy
          if dSq > nearSq and dSq <= farSq then
            banished[#banished + 1] = e
            if #banished >= cap then break end
          end
        end
      end
    end
  end

  M.clearHordeAndRebuildGrid(world)

  if banished and #banished > 0 then
    local isVampire = (bossEntry ~= nil and bossEntry.id == 1)
    for i = 1, #banished do
      local e = banished[i]
      local awayAng = atan2((e.y or 0) - py, (e.x or 0) - px)
      local de = enemyDeaths.addDyingEnemy(world, e, awayAng)
      if de then
        local dur = 44 + (i % 4) * 5
        de.banishMode = true
        de.banishCrimson = isVampire
        de.timer = dur
        de.maxTimer = dur
        de.corpseTimer = 0
        de.vx = cos(awayAng) * 1.15
        de.vy = sin(awayAng) * 1.15
        de.vRot = 0
      end
    end
  end
end

local enemyIdSeq = 0

local FLYING_TYPES = {
  BAT = true,
  VAMPIRE_GARGOYLE = true,
  BLOOD_GARGOYLE = true,
  MIRROR_BANSHEE = true,
  MOBILE_HIVE = true,
}

local FIRM_VANGUARD_TYPES = {
  SHIELDED = true,
  GOLEM = true,
  BASALT_GARGOYLE = true,
  DULLAHAN_VANGUARD = true,
  PHALANX_LEADER = true,
  RUST_COLOSSUS = true,
  SEISMIC_SMASHER = true,
}

local VAMPIRE_GARGOYLE_CFG = {
  name = "Gárgula Vampírica",
  radius = 18,
  speed = 2.05,
  hp = 115,
  damage = 13,
  xp = 14,
  color = "#c0392b",
  behavior = "vampire_gargoyle",
}

local MAGMA_SLAG_CFG = {
  name = "Escória Telúrica",
  radius = 16,
  speed = 1.95,
  hp = 360,
  damage = 24,
  xp = 0,
  color = "#e67e22",
  behavior = "magma_slag",
}

function M.spawnEnemy(world, worldMod, typeKey, x, y, opts)
  if not world then return nil end
  -- Defensive normalization if any caller omits worldMod (shifted args)
  if type(worldMod) == "string" then
    opts = y
    y = x
    x = typeKey
    typeKey = worldMod
    worldMod = require("src.state.world")
  end
  if type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y then
    return nil
  end
  opts = opts or {}

  local enemiesData = (worldMod and worldMod.ENEMIES) or {}
  local commonTypes = enemiesData.enemies or {}
  local miniBossTypes = enemiesData.miniBosses or {}
  local cfg = (typeKey == "VAMPIRE_GARGOYLE") and VAMPIRE_GARGOYLE_CFG
    or (typeKey == "MAGMA_SLAG") and MAGMA_SLAG_CFG
    or commonTypes[typeKey]
  local isMiniBoss = false
  if not cfg then
    cfg = miniBossTypes[typeKey]
    if cfg then isMiniBoss = true end
  end
  if not cfg then
    cfg = commonTypes.ZOMBIE or { radius = 13, speed = 1.38, hp = 175, color = "#2ecc71", damage = 25, xp = 1 }
    typeKey = "ZOMBIE"
  end

  local isElite = not not opts.isElite
  local minutes = (world.seconds or 0) / 60
  local waveMult = 1.0 + minutes * 0.28
  local eliteHpMult = isElite and 2.8 or 1.0
  local eliteDmgMult = isElite and 1.35 or 1.0
  local eliteRadiusMult = isElite and 1.25 or 1.0
  local eliteMod = nil
  local entityColor = opts.color or cfg.color or "#ff4757"
  if isElite and not isMiniBoss then
    eliteMod = opts.eliteMod or ((random() < 0.5) and "FROST" or "TOXIC")
    if not opts.color then
      entityColor = (eliteMod == "FROST") and "#74b9ff" or "#9b59b6"
    end
  end

  local hp = floor((cfg.hp or 30) * waveMult * eliteHpMult * (opts.hpMult or 1.0) + 0.5)
  local radius = (cfg.radius or 14) * eliteRadiusMult
  local baseDmg = cfg.damage or cfg.dmg or 10

  -- Ensure ground enemies never spawn embedded inside solid arena obstacles
  if not FLYING_TYPES[typeKey] and typeKey ~= "STALKER" then
    x, y = arenaObstacles.findClearPosition(world.arenaTheme, x, y, radius)
  end

  -- HTML5 organic speed variance (+/- 12%) for common mobs so hordes never march as a robotic block
  local speedVariance = (isMiniBoss or opts.noSpeedVariance) and 1.0 or (0.88 + random() * 0.24)
  local effSpeed = floor(((cfg.speed or 1.4) * speedVariance * (opts.speedMult or 1.0)) * 100 + 0.5) / 100
  local isFirm = (FIRM_VANGUARD_TYPES[typeKey] == true)
  local canFlank = not isFirm

  enemyIdSeq = enemyIdSeq + 1
  local e = {
    id = enemyIdSeq,
    baseType = typeKey,
    type = typeKey,
    name = opts.name or cfg.name or typeKey,
    behavior = cfg.behavior or "chase",
    isMiniBoss = isMiniBoss,
    isBoss = false,
    isElite = isElite,
    eliteMod = eliteMod,
    x = x,
    y = y,
    vx = 0,
    vy = 0,
    pushVx = 0,
    pushVy = 0,
    radius = radius,
    hp = hp,
    maxHp = hp,
    speed = effSpeed,
    baseSpeed = effSpeed,
    dmg = floor(baseDmg * eliteDmgMult + 0.5),
    xp = (cfg.xp or 2) * (isElite and 3 or 1),
    color = entityColor,
    facing = 1,
    aimAngle = 0,
    -- HTML5 organic biometrics & crowd flanking state
    canFlank = canFlank,
    isFirmVanguard = isFirm,
    flankBias = (random() < 0.5) and 1 or -1,
    flankDir = 0,
    flankTimer = 0,
    flankAngleOffset = 0,
    flankCheckInterval = 8,
    obsSteerDir = 0,
    obsSteerTimer = 0,
    obsSteerOffset = 0,
    phaseOffset = random() * TAU,
    wobbleFreq = (typeKey == "BAT") and (0.09 + random() * 0.06) or (0.06 + random() * 0.05),
    wobbleAmp = (typeKey == "BAT") and (0.28 + random() * 0.22) or (0.12 + random() * 0.12),
    diveThreshold = 110 + random() * 45,
    preferDistJitter = (random() - 0.5) * 56,
    turnDelayTimer = 0,
    variant = (typeKey == "ZOMBIE") and ((opts.variant ~= nil) and (opts.variant % 4) or random(0, 3)) or 0,
    isCrawler = not not CRAWLER_TYPES[typeKey],
    noMelee = (typeKey == "VAMPIRE_GARGOYLE") or (typeKey == "MAGMA_SLAG") or (not not RANGED_TYPES[typeKey]),
    isVampireGargoyle = (typeKey == "VAMPIRE_GARGOYLE"),
    isMagmaSlag = (typeKey == "MAGMA_SLAG"),
    slagVariant = (typeKey == "MAGMA_SLAG") and (opts.variant or random(1, 3)) or nil,
    slagState = (typeKey == "MAGMA_SLAG") and "CHASE" or nil,
    slagFuse = 0,
    slagFuseMax = 28,
    gargoyleVariant = (typeKey == "VAMPIRE_GARGOYLE") and (opts.variant or random(1, 5)) or nil,
    elevZ = (typeKey == "VAMPIRE_GARGOYLE") and 18 or 0,
    gargoyleState = (typeKey == "VAMPIRE_GARGOYLE") and "ORBIT" or nil,
    gargoyleTimer = 0,
    gargoyleCd = (typeKey == "VAMPIRE_GARGOYLE") and (120 + random(0, 60)) or 0,
    gargoyleOrbitSign = (typeKey == "VAMPIRE_GARGOYLE") and ((random() < 0.5) and 1 or -1) or 1,
    swoopAngle = 0,
    swoopHit = false,
    shardAngle = 0,
    crawlPhaseOffset = random() * TAU,
    seed = random(1, 9999),

    -- Combat & status state
    combatState = "CHASE",
    stateTimer = 0,
    windupDuration = isElite and 22 or 26,
    strikeDuration = 12,
    recoveryDuration = 20,
    strikeProgress = 0,
    attackCooldown = 10,
    rangedCd = 55 + random(0, 45),
    specialCd = 70 + random(0, 60),
    hitFlash = 0,
    freezeTimer = 0,
    slowTimer = 0,
    stunTimer = 0,
    vulnerableTimer = 0,
    acidStacks = 0,
    acidStackTimer = 0,
    acidBurnTimer = 0,
    acidBurnDps = 0,
    fireBurnTimer = 0,
    fireBurnDps = 0,
    axeHitCd = 0,
    orbitalHitCd = 0,
    shieldStaggerTimer = 0,
    shieldHp = (cfg.shieldHp or (typeKey == "SHIELDED" and 35 or (typeKey == "DULLAHAN_VANGUARD" and 55 or 0))),
    maxShieldHp = (cfg.shieldHp or (typeKey == "SHIELDED" and 35 or (typeKey == "DULLAHAN_VANGUARD" and 55 or 0))),
    knockbackMult = cfg.knockbackMult or (isMiniBoss and 0.20 or (typeKey == "GOLEM" and 0.25 or (isElite and 0.50 or 1.0))),

    -- Type-specific timers & live-layer states
    dashState = (typeKey == "STALKER") and "burrowed" or "chase",
    dashTimer = 60 + random(0, 60),
    dashWindupMax = (typeKey == "STALKER") and 36 or 30,
    stalkerState = (typeKey == "STALKER") and "BURROW_SPAWN" or nil,
    stalkerTimer = (typeKey == "STALKER") and 24 or 0,
    stalkerTelegraphMax = (typeKey == "STALKER") and 27 or nil,
    stalkerWindupMax = (typeKey == "STALKER") and 36 or nil,
    stalkerLungeMax = (typeKey == "STALKER") and 14 or nil,
    stalkerBurrowDownMax = (typeKey == "STALKER") and 24 or nil,
    stalkerWeavePhase = (typeKey == "STALKER") and (random() * TAU) or nil,
    stalkerWeaveSign = (typeKey == "STALKER") and ((random() < 0.5) and 1 or -1) or nil,
    stalkerWeaveFreq = (typeKey == "STALKER") and (0.085 + random() * 0.035) or nil,
    stalkerBurstDone = false,
    stalkerLungeHit = false,
    burrowTrail = (typeKey == "STALKER") and {} or nil,
    burrowTrailTick = 0,
    fuseState = nil,
    fuseTimer = 0,
    spikeHits = 0,
    spikeBurstTimer = 0,
    isAwakeMimic = (typeKey == "CURSED_CHEST") and (opts.isAwakeMimic == true) or false,
    isDecoy = not not opts.isDecoy,
    hasMirrored = false,
    shieldBlockFlash = 0,
    sniperCharge = 0,
    sniperAimAngle = 0,
    flameState = "chase",
    flameTimer = 0,
    flameAngle = 0,
    lanceState = "chase",
    lanceTimer = 0,
    lanceAngle = 0,
    isCharging = false,
    chargeWindupTimer = 0,
    chargeWindupMax = 35,
    chargeAngle = 0,
    leapState = opts.leapState or "none",
    leapTimer = opts.leapTimer or 0,
    leapDuration = opts.leapDuration or 0,
    leapAngle = opts.leapAngle or 0,
    leapSpeed = opts.leapSpeed or 0,
    jumpZ = opts.jumpZ or 0,
    jumpMaxZ = opts.jumpMaxZ or 0,
    leapCooldown = opts.leapCooldown or ((typeKey == "SPLITTER_MINI") and random(0, 35) or 60),
    landingSplashTimer = 0,
    eatenGemsCount = 0,
    explodedNaturally = false,
    shootTimer = (typeKey == "SHOOTER") and random(0, 60) or 0,
    burstRemaining = 0,
    shadowBoltTimer = (typeKey == "NECRO") and random(0, 80) or 0,
    summonTimer = 0,
    moveAngle = 0,
    emergeTimer = (typeKey == "STALKER") and 0 or (opts.emergeTimer or 0),
    emergeDuration = (typeKey == "STALKER") and 0 or (opts.emergeDuration or (opts.emergeTimer or 0)),
    isTargetable = (typeKey ~= "STALKER"),
    dead = false,
  }

  if isMiniBoss then
    e.shieldHp = cfg.shieldHp or 0
    e.maxShieldHp = e.shieldHp
    minibossAI.initEntity(e)
  end

  world.enemies[#world.enemies + 1] = e
  return e
end

local function pickWeightedFromUnlockedPool(world, excludeCursedChest, player)
  local unlockedPool = waves.getUnlockedPool(world.hordeSeconds or 0, world.arenaTheme, world, player)
  local pool = {}
  local totalW = 0
  for i = 1, #unlockedPool do
    local entry = unlockedPool[i]
    if (not excludeCursedChest or entry.type ~= "CURSED_CHEST") and waves.isEnemyAllowedInArena(entry.type, world.arenaTheme) then
      local w = entry.weight or 1
      pool[#pool + 1] = { type = entry.type, weight = w }
      totalW = totalW + w
    end
  end
  if #pool == 0 or totalW <= 0 then return "ZOMBIE" end
  local roll = random() * totalW
  local acc = 0
  for i = 1, #pool do
    acc = acc + pool[i].weight
    if roll <= acc then
      return pool[i].type
    end
  end
  return pool[#pool].type
end

function M.spawnSquad(world, worldMod, player, squadKey, _anchorDist, cam)
  if not world or not worldMod or not worldMod.SQUADS or not player then return 0 end
  local squad = worldMod.SQUADS[squadKey]
  if not squad or not squad.members then return 0 end

  local maxFwd = 0
  for i = 1, #squad.members do
    local mf = squad.members[i].offsetForward or 0
    if mf > maxFwd then maxFwd = mf end
  end

  local angle = random() * TAU
  local ax, ay = M.getOffscreenSpawnPoint(player, cam, angle, 90 + maxFwd, 150 + maxFwd)
  local fwdX = -cos(angle)
  local fwdY = -sin(angle)
  local latX = -fwdY
  local latY = fwdX

  local spawned = 0
  local em = M.DEFAULT_EMERGE_FRAMES
  local suppressWorms = waves.isKaelInvisible(player)
  for i = 1, #squad.members do
    local m = squad.members[i]
    local mType = m.type
    local skipMember = false
    if suppressWorms and waves.isWormEnemyType(mType) then
      skipMember = true
    end
    if not skipMember then
      local unlockedPool = waves.getUnlockedPool(world.hordeSeconds or 0, world.arenaTheme, world, player)
      local isAllowed = false
      for j = 1, #unlockedPool do
        if unlockedPool[j].type == mType then
          isAllowed = true
          break
        end
      end
      if not isAllowed or not waves.isEnemyAllowedInArena(mType, world.arenaTheme) then
        mType = pickWeightedFromUnlockedPool(world, true, player)
      end
      local jitterFwd = (random() - 0.5) * 16
      local jitterLat = (random() - 0.5) * 16
      local fwd = (m.offsetForward or 0) + jitterFwd
      local lat = (m.offsetLateral or 0) + jitterLat
      local sx = ax + fwdX * fwd + latX * lat
      local sy = ay + fwdY * fwd + latY * lat
      sx, sy = M.pushOutsideViewport(sx, sy, player, cam, 72)
      if not FLYING_TYPES[mType] and mType ~= "STALKER" then
        sx, sy = arenaObstacles.findClearPosition(world.arenaTheme, sx, sy, 18)
      end
      if M.spawnEnemy(world, worldMod, mType, sx, sy, { emergeTimer = em, emergeDuration = em }) then
        spawned = spawned + 1
      end
    end
  end
  return spawned
end

function M.spawnEncirclementRing(world, worldMod, player, count, radius, cam)
  if not world or not player then return end
  count = count or 18
  local minR = radius or 0
  local offset = random() * TAU
  local em = M.DEFAULT_EMERGE_FRAMES
  for i = 0, count - 1 do
    local ang = offset + i * (TAU / count)
    local t = pickWeightedFromUnlockedPool(world, true, player)
    local sx, sy = M.getOffscreenSpawnPoint(player, cam, ang, 78, 118)
    local ox, oy = sx - player.x, sy - player.y
    local offDist = (ox * ox + oy * oy) ^ 0.5
    if minR > offDist and offDist > 0.001 then
      local s = minR / offDist
      sx = player.x + ox * s
      sy = player.y + oy * s
    end
    M.spawnEnemy(world, worldMod, t, sx, sy, { emergeTimer = em, emergeDuration = em })
  end
end

-- Real Phase 3 Boss Spawner (Boss 1 Vampire Lord, Boss 2 Monolith, Boss 3 Reaper, Boss 4 Abyss Sovereign)
function M.spawnBoss(world, player, bossId, audioMod, cam, combat)
  if not world or not player then return nil end
  local cfg = bossRegistry.getConfig(bossId)
  local ang = random() * TAU
  local breachX = player.x + cos(ang) * 380
  local breachY = player.y + sin(ang) * 380
  local bx, by = breachX, breachY
  local facing = (breachX >= player.x) and -1 or 1
  local introPlayerX, introPlayerY = nil, nil
  local introStartX, introStartY = nil, nil
  local introBreachX, introBreachY = nil, nil
  local introSpawnAngle = nil
  local fromSpawnerInit = nil
  if bossId == 1 then
    local side = (player.facing == -1) and -1 or 1
    breachX = player.x + side * 215
    breachY = player.y - 18
    bx, by = breachX, breachY
    facing = -side
    player.facing = side
  elseif bossId == 3 then
    local side = (player.facing == -1) and -1 or 1
    breachX = player.x + side * 230
    breachY = player.y - 16
    bx, by = breachX, breachY
    facing = -side
    player.facing = side
  elseif bossId == 5 then
    introPlayerX, introPlayerY = player.x, player.y
    introBreachX, introBreachY = breachX, breachY
    introStartX = player.x + cos(ang) * 950
    introStartY = player.y + sin(ang) * 950
    bx, by = introStartX, introStartY
    introSpawnAngle = ang
    fromSpawnerInit = true
  end

  worldEvents.dismissBloodAltar(world, combat)

  local boss = {
    id = 990000 + bossId,
    baseType = "BOSS_" .. tostring(bossId),
    type = "BOSS_" .. tostring(bossId),
    name = cfg.name,
    isBoss = true,
    isMiniBoss = false,
    isFinalBoss = not not cfg.isFinalBoss,
    bossId = bossId,
    x = bx,
    y = by,
    introPlayerX = introPlayerX,
    introPlayerY = introPlayerY,
    introStartX = introStartX,
    introStartY = introStartY,
    introBreachX = introBreachX,
    introBreachY = introBreachY,
    introSpawnAngle = introSpawnAngle,
    _fromSpawnerInit = fromSpawnerInit,
    vx = 0, vy = 0,
    pushVx = 0, pushVy = 0,
    radius = cfg.radius or 44,
    hp = cfg.hp or 30000,
    maxHp = cfg.hp or 30000,
    speed = cfg.speed or 1.85,
    dmg = cfg.damage or 49,
    xp = cfg.xp or 450,
    color = cfg.color or "#8e44ad",
    facing = facing,
    aimAngle = 0,
    hitFlash = 0,
    freezeTimer = 0,
    slowTimer = 0,
    stunTimer = 0,
    vulnerableTimer = 0,
    acidStacks = 0,
    acidStackTimer = 0,
    acidBurnTimer = 0,
    fireBurnTimer = 0,
    axeHitCd = 0,
    orbitalHitCd = 0,
    shieldHp = 0,
    maxShieldHp = 0,
    knockbackMult = (cfg.knockbackMult ~= nil) and cfg.knockbackMult or ((bossId == 4 and 0) or (bossId == 1 and 0.20) or 0.10),
    isTargetable = false,
    emergeTimer = 0,
    dead = false,
  }

  world.enemies[#world.enemies + 1] = boss
  world.currentBoss = boss
  bossRegistry.initBoss(boss, world)
  world.grid:rebuild(world.enemies)

  if bossId == 4 then
    pickups.purgeWorldForFinalBoss(world, player, boss.arenaCenterX, boss.arenaCenterY, boss.arenaRadius)
    if audioMod and audioMod.play then audioMod.play("warp") end
    if cam and cam.triggerShake then cam.triggerShake(6) end
  elseif bossId == 1 then
    -- Calibrated to Beat 1 (introBeatBell); avoids competing with bell_toll SFX
    if cam and cam.triggerShake then cam.triggerShake(3.5) end
  elseif bossId == 2 then
    if audioMod and audioMod.play then audioMod.play("boss") end
    if cam and cam.triggerShake then cam.triggerShake(16) end
  elseif bossId == 3 then
    -- Calibrated to Beat 1 (introBeatBell1); avoids competing with bell_toll SFX
    if cam and cam.triggerShake then cam.triggerShake(3.5) end
  elseif bossId == 5 then
    if cam and cam.triggerShake then cam.triggerShake(3.5) end
  else
    if cam and cam.triggerShake then cam.triggerShake(4) end
  end

  barks.trigger(world, bossId, "SPAWN", audioMod, cam)
  return boss
end

M.spawnPhase2BossPlaceholder = M.spawnBoss

return M
