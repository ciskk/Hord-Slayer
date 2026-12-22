-- Central runtime simulation world state (equivalente a gameState + world arrays)

local json = require("src.core.json")
local SpatialGrid = require("src.core.spatialGrid")

local M = {}

local DATA_CACHE = {}

function M.loadData(name)
  if DATA_CACHE[name] then return DATA_CACHE[name] end
  local path = "assets/data/" .. name .. ".json"
  local content = love.filesystem.read(path)
  if not content then
    error("Failed to read data JSON: " .. path)
  end
  local parsed = json.decode(content)
  DATA_CACHE[name] = parsed
  return parsed
end

M.world = nil

local DEFAULT_MINIBOSS_SCHEDULE = {
  -- Wave 2 (25–55s) — NO BLOOD_GARGOYLE in Wave 2
  { time = 46,  type = "ZOMBIE_ALPHA" },
  -- Wave 3 (55–90s)
  { time = 65,  type = "PHALANX_LEADER" },
  { time = 79,  type = "BLOOD_GARGOYLE" },
  -- Wave 4 (90–130s)
  { time = 102, type = "ARTILLERY_MECH" },
  { time = 118, type = "FIRE_INCINERATOR" },
  -- Wave 5 (130–170s)
  { time = 142, type = "BROOD_MATRIARCH" },
  { time = 158, type = "MOBILE_HIVE" },
  -- Wave 6 (170–210s)
  { time = 182, type = "HIGH_OCCULTIST" },
  { time = 198, type = "RUNIC_WARDEN" },
  -- Wave 7 (210–250s)
  { time = 222, type = "SEISMIC_SMASHER" },
  { time = 238, type = "RUST_COLOSSUS" },
  -- Wave 8 (250–290s)
  { time = 262, type = "SPECTRAL_STALKER" },
  { time = 278, type = "SIEGE_CAPTAIN" },
  -- Wave 9 (290–330s)
  { time = 302, type = "QUANTUM_SLICER" },
  { time = 320, type = "VOID_PRECURSOR" },
  -- Wave 10 (330s+)
  { time = 360, type = "CHAOS_HERALD" },
  { time = 390, type = "VOID_PRECURSOR" },
  { time = 420, type = "CHAOS_HERALD" },
}

local function copyMiniBossSchedule(src)
  local out = {}
  src = src or DEFAULT_MINIBOSS_SCHEDULE
  for i = 1, #src do
    local s = src[i]
    out[i] = {
      time = s.time,
      type = s.type,
      spawned = false,
      label = s.label or s.type,
      isSwarm = s.isSwarm,
      count = s.count or 1,
    }
  end
  return out
end

function M.initData()
  M.ENEMIES = M.loadData("enemies")
  M.SQUADS = M.loadData("squads")
  M.UPGRADES = M.loadData("upgrades")
  M.ITEMS = M.loadData("items")
  M.CHARACTERS = M.loadData("characters")
  M.ARENAS = M.loadData("arenas")
  return M
end

function M.new(opts)
  M.initData()
  opts = opts or {}

  local enemiesData = M.ENEMIES
  local arenaTheme = opts.arenaTheme or "CEMETERY"
  local w = {
    -- Time & Match progression
    isPaused = false,
    isGameOver = false,
    isVictory = false,
    isLevelUpOpen = false,
    sandboxMode = not not opts.sandboxMode,
    time = 0,           -- 60Hz ticks elapsed
    seconds = 0,        -- total active match seconds
    hordeSeconds = 0,   -- horde-only seconds (pauses during boss)
    frameCount = 0,
    waveLevel = 1,

    -- Arena / Biome
    arenaTheme = arenaTheme,
    freezeTimer = 0,
    bossMode = false,
    isWavePaused = false,
    waitingForBossChest = false,
    arenaBounds = nil,
    currentBoss = nil,
    bossIndex = 0,      -- 0..4 (matching BOSS_QUEUE 1..4)
    nextBossIdx = 1,
    bossesDefeated = 0,
    bossTransitionTimer = 0,
    gargoyleGlobalAttackCd = 0,
    bossSpawnCleanupDone = false,
    bossFightStartTime = 0,
    totalBossFightDuration = 0,
    wavePauseStartTime = 0,
    postScreenSlowMoTimer = 0,

    -- Entities & Pools
    enemies = {},
    dyingEnemies = {},
    bullets = {},
    enemyBullets = {},
    acidPuddles = {},
    persistentAreas = {},
    telegraphZones = {},
    shockwaves = {},
    bossShockwaves = {},
    bossTelegraphs = {},
    bossProjectiles = {},
    voidVortices = {},
    gems = {},
    drops = {},
    chests = {},
    particles = {},
    damageTexts = {},
    pulseRings = {},
    groundCracks = {},
    trailSegments = {},
    worldProps = {},

    -- Cinematics, Barks & World Events
    phaseCinematic = nil,
    activeBark = nil,
    activeBloodAltar = nil,
    nextAltarSpawnSeconds = 95 + math.random(0, 24),
    victoryOverlay = nil,

    -- Spatial grid
    grid = SpatialGrid.new(),

    -- Spawner timers (dt60 accumulators)
    spawnAcc = 0,
    squadAcc = 0,
    nextEncircleTime = 20,
    encirclementActive = false,
    encirclementTimer = 0,
    miniBossSchedule = copyMiniBossSchedule(DEFAULT_MINIBOSS_SCHEDULE),

    -- Score / Match stats
    kills = 0,
    goldEarned = 0,
    miniBossKills = 0,
    eliteKills = 0,
    comboKills = 0,
    comboTimer = 0,

    -- Level up & Phase 4 Modals / HUD Feedback
    levelUpChoices = nil,
    pendingLevelUps = 0,
    chestModal = nil,
    killerInfo = nil,
    bossesDefeatedThisRun = {},
    runResult = nil,
    runEndRecorded = false,
    victoryInputLockTimer = 0,
    hpGhost = nil,
    hpGhostDelay = 0,
    hpShakeTimer = 0,
    bossHpGhost = nil,
    bossHpGhostDelay = 0,
    bossHitShakeTimer = 0,
    xpQueuedPulseTimer = 0,
    ultReadyPrev = true,
    ultReadyFlareTimer = 0,
    modalTransitionAlpha = 0,
    showPerfOverlay = false,

    -- Banner / Toast announcement
    announcement = nil,

    -- Unit-test / telemetry counters
    lastPlayerDamageBreakdown = nil,
  }

  M.world = w
  return w
end

function M.announce(w, text, color, durationSec)
  if not w then return end
  w.announcement = {
    text = text,
    color = color or { 0.96, 0.78, 0.25 },
    timer = durationSec or 2.8,
    maxTimer = durationSec or 2.8,
  }
end

return M
