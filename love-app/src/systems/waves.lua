-- Wave Progression, Horde Timelines, 18-Miniboss Schedule, Encirclement Rings & Boss Queue
-- Matches src/systems/waves.js & src/main.js 60s Boss 1 transition.

local worldEvents = require("src.systems.worldEvents")
local barks = require("src.systems.barks")
local pickups = require("src.systems.pickups")

local M = {}

local random = math.random
local cos = math.cos
local sin = math.sin
local min = math.min
local max = math.max
local floor = math.floor
local TAU = math.pi * 2

M.BOSS_QUEUE = {
  { id = 1, time = 65,  theme = "VAMPIRE",  name = "Lorde Vampírico (Boss 1)" },
  { id = 5, time = 140, theme = "SANDWORM", name = "Apófis, o Devorador das Dunas (Boss 2)" },
  { id = 2, time = 220, theme = "MONOLITH", name = "Monolith Sentinel (Boss 3)" },
  { id = 3, time = 300, theme = "REAPER",   name = "Soul Reaper (Boss 4)" },
  { id = 4, time = 385, theme = "ABYSS",    name = "Abyss Sovereign (Boss 5)", isFinalBoss = true },
}

function M.getTotalBossCount()
  return #M.BOSS_QUEUE
end

function M.getBossEntryById(bossId)
  for i = 1, #M.BOSS_QUEUE do
    local entry = M.BOSS_QUEUE[i]
    if entry and entry.id == bossId then
      return entry
    end
  end
  return nil
end

function M.isFinalBossEntry(bossOrId)
  if type(bossOrId) == "table" and bossOrId.isFinalBoss ~= nil then
    return not not bossOrId.isFinalBoss
  end
  local id = (type(bossOrId) == "table") and bossOrId.bossId or bossOrId
  local entry = M.getBossEntryById(id)
  return (entry and entry.isFinalBoss == true) or (id == 4)
end

M.HORDE_REGIONS = { "CEMETERY", "DESERT", "ASHLANDS", "HIGHLANDS", "SANCTUARY" }
M.WAVE_THRESHOLDS = { 30, 65, 102, 140, 180, 220, 260, 300, 340 }

-- STALKER (Verme Sepulcral) may ONLY spawn in earthen/sandy arenas (CEMETERY, DESERT).
-- Explicitly forbidden in HIGHLANDS (montanhas) and stone/basalt/ruins/sanctuary/abyss arenas.
function M.isStalkerAllowedInArena(themeId)
  return themeId == "CEMETERY" or themeId == "DESERT"
end

M.WORM_TYPES = {
  STALKER = true,
  SPLITTER = true,
  SPLITTER_MINI = true,
  TRAIL_CRAWLER = true,
}

function M.isWormEnemyType(enemyType)
  return M.WORM_TYPES[enemyType] == true
end

function M.isKaelInvisible(player)
  return player ~= nil and player.characterKey == "ROGUE" and ((player.invisTimer or 0) > 0 or player.isPhasing)
end

function M.isEnemyAllowedInArena(enemyType, themeId)
  if enemyType == "STALKER" then
    return M.isStalkerAllowedInArena(themeId)
  end
  return true
end

-- Reorganized 10-wave progression (5 acts x 2 waves) with percentage-of-wave staggered introductions & early-mob retirement
-- (Wave 2 strictly excludes SHIELDED, VOID_SCAVENGER, and BLOOD_GARGOYLE)
M.WAVE_DEFS = {
  [1] = {
    index = 1, startTime = 0, duration = 30, name = "Reconhecimento",
    spawnInterval = 56, maxEnemies = 22, eliteChance = 0,
    entries = {
      { type = "ZOMBIE", minPct = 0.0, weight = 10 },
      { type = "BAT", minPct = 0.35, weight = 7 },
      { type = "TRAIL_CRAWLER", minPct = 0.70, weight = 5 },
    },
    squads = {
      { id = "HORDE_SCOUT", minPct = 0.55 },
    },
  },
  [2] = {
    index = 2, startTime = 30, duration = 35, name = "Revoada Carmesim",
    spawnInterval = 46, maxEnemies = 36, eliteChance = 0.05,
    entries = {
      { type = "ZOMBIE", minPct = 0.0, weight = 7 },
      { type = "BAT", minPct = 0.0, weight = 7 },
      { type = "TRAIL_CRAWLER", minPct = 0.0, weight = 6 },
      { type = "STALKER", minPct = 0.40, weight = 1.3, maxActive = 2 },
    },
    squads = {
      { id = "HORDE_SCOUT", minPct = 0.0 },
      { id = "SWARM_PINCER", minPct = 0.35 },
    },
  },
  [3] = {
    index = 3, startTime = 65, duration = 37, name = "Emboscada das Dunas",
    spawnInterval = 39, maxEnemies = 52, eliteChance = 0.09,
    entries = {
      { type = "ZOMBIE", minPct = 0.0, weight = 4 },
      { type = "STALKER", minPct = 0.0, weight = 2.0, maxActive = 3 },
      { type = "SHIELDED", minPct = 0.25, weight = 7 },
      { type = "EXPLODER", minPct = 0.60, weight = 6 },
    },
    squads = {
      { id = "PHALANX", minPct = 0.25 },
      { id = "DISRUPTION", minPct = 0.60 },
    },
  },
  [4] = {
    index = 4, startTime = 102, duration = 38, name = "Praga das Areias",
    spawnInterval = 35, maxEnemies = 66, eliteChance = 0.12,
    entries = {
      { type = "SPLITTER", minPct = 0.0, weight = 7 },
      { type = "TRAIL_CRAWLER", minPct = 0.0, weight = 6 },
      { type = "STALKER", minPct = 0.0, weight = 1.8, maxActive = 3 },
      { type = "CRYPT_WEAVER", minPct = 0.35, weight = 6 },
      { type = "PLAGUE_APOTHECARY", minPct = 0.65, weight = 5 },
    },
    squads = {
      { id = "SWARM_PINCER", minPct = 0.0 },
      { id = "DISRUPTION", minPct = 0.35 },
    },
  },
  [5] = {
    index = 5, startTime = 140, duration = 40, name = "Forja Calcinada",
    spawnInterval = 31, maxEnemies = 78, eliteChance = 0.15,
    entries = {
      { type = "SHIELDED", minPct = 0.0, weight = 6 },
      { type = "EXPLODER", minPct = 0.0, weight = 6 },
      { type = "SHOOTER", minPct = 0.30, weight = 7 },
      { type = "FORGE_PYREGUARD", minPct = 0.65, weight = 6 },
    },
    squads = {
      { id = "PHALANX", minPct = 0.0 },
      { id = "SIEGE_BATTERY", minPct = 0.30 },
      { id = "DISRUPTION", minPct = 0.55 },
    },
  },
  [6] = {
    index = 6, startTime = 180, duration = 40, name = "Cerco de Basalto",
    spawnInterval = 28, maxEnemies = 90, eliteChance = 0.18,
    entries = {
      { type = "GOLEM", minPct = 0.0, weight = 6 },
      { type = "BASALT_GARGOYLE", minPct = 0.0, weight = 7 },
      { type = "FORGE_PYREGUARD", minPct = 0.35, weight = 6 },
      { type = "CHAIN_FLAYER", minPct = 0.65, weight = 5 },
    },
    squads = {
      { id = "SIEGE_BATTERY", minPct = 0.0 },
      { id = "EXECUTION_SQUAD", minPct = 0.35 },
    },
  },
  [7] = {
    index = 7, startTime = 220, duration = 40, name = "Rito das Sombras",
    spawnInterval = 27, maxEnemies = 82, eliteChance = 0.24,
    entries = {
      { type = "BASALT_GARGOYLE", minPct = 0.0, weight = 9 },
      { type = "GRAVE_GORGON", minPct = 0.0, weight = 7 },
      { type = "CHAIN_FLAYER", minPct = 0.20, weight = 4, maxActive = 6 },
      { type = "NECRO", minPct = 0.35, weight = 4, maxActive = 6 },
      { type = "TOLL_BELLRINGER", minPct = 0.50, weight = 4, maxActive = 6 },
      { type = "RUNE_SCRIBE", minPct = 0.70, weight = 3, maxActive = 5 },
    },
    squads = {
      { id = "SIEGE_BATTERY", minPct = 0.0 },
      { id = "DEATH_PROCESSION", minPct = 0.35 },
    },
  },
  [8] = {
    index = 8, startTime = 260, duration = 40, name = "Cortejo Espectral",
    spawnInterval = 25, maxEnemies = 78, eliteChance = 0.28,
    entries = {
      { type = "GRAVE_GORGON", minPct = 0.0, weight = 11 },
      { type = "DULLAHAN_VANGUARD", minPct = 0.0, weight = 8 },
      { type = "BASALT_GARGOYLE", minPct = 0.0, weight = 4 },
      { type = "MAIDEN_THORNS", minPct = 0.30, weight = 4, maxActive = 8 },
      { type = "MIRROR_BANSHEE", minPct = 0.35, weight = 5, maxActive = 8 },
      { type = "TOLL_BELLRINGER", minPct = 0.65, weight = 3, maxActive = 6 },
    },
    squads = {
      { id = "DEATH_PROCESSION", minPct = 0.0 },
      { id = "AMBUSH_COVEN", minPct = 0.40 },
    },
  },
  [9] = {
    index = 9, startTime = 300, duration = 40, name = "Tempestade do Vazio",
    spawnInterval = 22, maxEnemies = 92, eliteChance = 0.30,
    entries = {
      { type = "DULLAHAN_VANGUARD", minPct = 0.0, weight = 10 },
      { type = "VOID_SCAVENGER", minPct = 0.0, weight = 6, maxActive = 14 },
      { type = "SNIPER_CULTIST", minPct = 0.15, weight = 5, maxActive = 12 },
      { type = "CURSED_CHEST", minPct = 0.65, weight = 3, maxActive = 2 },
    },
    squads = {
      { id = "EXECUTION_SQUAD", minPct = 0.0 },
      { id = "SNIPER_PINCER", minPct = 0.35 },
      { id = "AMBUSH_COVEN", minPct = 0.65 },
    },
  },
  [10] = {
    index = 10, startTime = 340, duration = 45, name = "O Julgamento Final",
    spawnInterval = 20, maxEnemies = 98, eliteChance = 0.38,
    entries = {
      { type = "DULLAHAN_VANGUARD", minPct = 0.0, weight = 10 },
      { type = "GRAVE_GORGON", minPct = 0.0, weight = 8 },
      { type = "MIRROR_BANSHEE", minPct = 0.35, weight = 5, maxActive = 8 },
      { type = "MAIDEN_THORNS", minPct = 0.65, weight = 5, maxActive = 8 },
      { type = "CURSED_CHEST", minPct = 0.65, weight = 3, maxActive = 2 },
    },
    squads = {
      { id = "DEATH_PROCESSION", minPct = 0.0 },
      { id = "EXECUTION_SQUAD", minPct = 0.25 },
      { id = "AMBUSH_COVEN", minPct = 0.50 },
      { id = "SNIPER_PINCER", minPct = 0.65 },
    },
  },
}

local function computeWaveLevel(hordeSec)
  local w = 1
  for i = 1, #M.WAVE_THRESHOLDS do
    if hordeSec >= M.WAVE_THRESHOLDS[i] then
      w = i + 1
    end
  end
  return w
end

function M.getWaveProgress(hordeSec)
  local t = max(0, hordeSec or 0)
  local idx = min(#M.WAVE_DEFS, computeWaveLevel(t))
  local def = M.WAVE_DEFS[idx]
  local pct = min(1, max(0, (t - def.startTime) / max(1, def.duration)))
  return def, idx, pct
end

local function countLiveType(world, enemyType)
  if not world or not world.enemies then return 0 end
  local cnt = 0
  local list = world.enemies
  for i = 1, #list do
    local e = list[i]
    if e and not e.dead and (e.hp or 0) > 0 and e.baseType == enemyType then
      cnt = cnt + 1
    end
  end
  return cnt
end

function M.getUnlockedPool(hordeSec, arenaTheme, world, player)
  local def, _, pct = M.getWaveProgress(hordeSec)
  local pool = {}
  local theme = arenaTheme or (world and world.arenaTheme) or "CEMETERY"
  local suppressWorms = M.isKaelInvisible(player)
  for i = 1, #def.entries do
    local en = def.entries[i]
    if pct >= (en.minPct or 0) and M.isEnemyAllowedInArena(en.type, theme) and (not suppressWorms or not M.isWormEnemyType(en.type)) then
      if not en.maxActive or countLiveType(world, en.type) < en.maxActive then
        pool[#pool + 1] = { type = en.type, weight = en.weight or 1 }
      end
    end
  end
  if #pool == 0 then
    pool[1] = { type = "ZOMBIE", weight = 1 }
  end
  return pool
end

function M.pickUnlockedType(hordeSec, arenaTheme, world, player)
  local pool = M.getUnlockedPool(hordeSec, arenaTheme, world, player)
  local totalW = 0
  for i = 1, #pool do
    totalW = totalW + (pool[i].weight or 1)
  end
  if totalW <= 0 then return "ZOMBIE" end
  local roll = random() * totalW
  local acc = 0
  for i = 1, #pool do
    acc = acc + (pool[i].weight or 1)
    if roll <= acc then
      return pool[i].type
    end
  end
  return pool[#pool].type
end

function M.getUnlockedSquads(hordeSec)
  local def, _, pct = M.getWaveProgress(hordeSec)
  local out = {}
  local sqs = def.squads or {}
  for i = 1, #sqs do
    if pct >= (sqs[i].minPct or 0) then
      out[#out + 1] = sqs[i].id
    end
  end
  return out
end

function M.triggerBossEncounter(world, worldMod, spawner, player, audioMod, cam, bossEntry, combat)
  if not world or world.bossMode then return end
  -- 1. Atomically dissolve horde visuals & wipe live horde entities / rebuild spatialGrid BEFORE spawning Boss
  spawner.dissolveHordeForBoss(world, player, bossEntry, combat)

  world.bossMode = true
  world.isWavePaused = true
  world.waitingForBossChest = false
  world.bossIndex = bossEntry.id
  world.bossFightStartTime = world.seconds or 0
  world.arenaTheme = bossEntry.theme
  world.arenaBounds = nil -- Boss 4 init sets circular 620px bounds; Bosses 1-3 use open arenas

  local boss = spawner.spawnBoss(world, player, bossEntry.id, audioMod, cam, combat)
  world.grid:rebuild(world.enemies)
  return boss
end

function M.onBossDefeated(world, worldMod, spawner, boss, audioMod)
  if not world or not world.bossMode then return end
  local bossId = (boss and boss.bossId) or world.bossIndex or 1
  local dur = max(0, (world.seconds or 0) - (world.bossFightStartTime or 0))
  world.totalBossFightDuration = (world.totalBossFightDuration or 0) + dur
  world.wavePauseStartTime = world.seconds or 0

  local bx, by = boss and boss.x or 0, boss and boss.y or 0
  spawner.clearHordeAndRebuildGrid(world)
  world.bossMode = false
  world.currentBoss = nil
  world.arenaBounds = nil
  world.bossesDefeated = (world.bossesDefeated or 0) + 1
  world.nextBossIdx = (world.nextBossIdx or 1) + 1
  barks.trigger(world, bossId, "DEFEAT", audioMod)

  if not M.isFinalBossEntry(boss or bossId) then
    world.isWavePaused = true
    world.waitingForBossChest = true
    local chestY = (bossId == 2) and (by + 56) or by
    pickups.spawnChest(world, bx, chestY, true, "BOSS")
  end
end

function M.onBossChestCollected(world, worldMod)
  if not world then return end
  local waitDur = max(0, (world.seconds or 0) - (world.wavePauseStartTime or 0))
  world.totalBossFightDuration = (world.totalBossFightDuration or 0) + waitDur
  world.waitingForBossChest = false
  world.isWavePaused = false
  local regionIdx = ((world.bossesDefeated or 1) % #M.HORDE_REGIONS) + 1
  local nextTheme = M.HORDE_REGIONS[regionIdx]
  if world.arenaTheme ~= nextTheme then
    world.arenaTheme = nextTheme
  end
end

M.completeBossEncounter = M.onBossDefeated

function M.clearWaveBanner(world)
  if not world then return end
  world.waveAnnouncement = nil
  world.lastAnnouncedWaveIndex = world.waveLevel or 1
end

function M.update(world, worldMod, spawner, player, dt60, audioMod, cam)
  if not world or world.isPaused or world.isGameOver or world.isLevelUpOpen then return end

  local dtSec = dt60 / 60
  world.seconds = (world.seconds or 0) + dtSec

  -- Tick active wave announcement timer (180f)
  if world.waveAnnouncement then
    world.waveAnnouncement.timer = (world.waveAnnouncement.timer or 0) - dt60
    if world.waveAnnouncement.timer <= 0 then
      world.waveAnnouncement = nil
    end
  end

  -- If in Boss Mode, check if boss finished dying (Boss 4 finishes via DEATH_COLLAPSE)
  if world.bossMode then
    local b = world.currentBoss
    if b and b.dead and b.actionState ~= "DEATH_COLLAPSE" then
      M.onBossDefeated(world, worldMod, spawner, b, audioMod)
    end
    return
  end

  if world.isWavePaused or world.waitingForBossChest then return end

  -- Horde Mode timing
  world.hordeSeconds = (world.hordeSeconds or 0) + dtSec
  world.waveLevel = computeWaveLevel(world.hordeSeconds)

  -- Cinematic Wave Announcement Trigger (src/main.js:758-767)
  local introActive = cam and cam.matchIntro and cam.matchIntro.active
  if not world.sandboxMode and not introActive and world.waveLevel ~= (world.lastAnnouncedWaveIndex or 0) then
    world.lastAnnouncedWaveIndex = world.waveLevel
    world.waveAnnouncement = { index = world.waveLevel, timer = 180, maxTimer = 180 }
    if cam and cam.triggerShake then cam.triggerShake(4) end
  end

  -- Check Boss Queue Trigger (Boss 1 at hordeSeconds >= 60s!)
  local nextBoss = M.BOSS_QUEUE[world.nextBossIdx or 1]
  if nextBoss and world.hordeSeconds >= nextBoss.time and not world.sandboxMode and not worldEvents.isBossBlockedByWorldEvent() then
    M.triggerBossEncounter(world, worldMod, spawner, player, audioMod, cam, nextBoss)
    return
  end

  if world.sandboxMode then return end

  -- 1. Scheduled Miniboss spawns (18 entries over time)
  local sched = world.miniBossSchedule or {}
  for i = 1, #sched do
    local s = sched[i]
    if not s.spawned and world.hordeSeconds >= s.time then
      s.spawned = true
      local cnt = s.count or 1
      local em = spawner.DEFAULT_EMERGE_FRAMES
      for k = 1, cnt do
        local sx, sy = spawner.getOffscreenSpawnPoint(player, cam, nil, 96, 148)
        spawner.spawnEnemy(world, worldMod, s.type, sx, sy, { emergeTimer = em, emergeDuration = em })
      end
      if audioMod and audioMod.play then audioMod.play("barbarian_roar") end
      break
    end
  end

  local wDef = M.getWaveProgress(world.hordeSeconds)
  local maxEnemies = wDef.maxEnemies or min(175, 55 + world.waveLevel * 18)

  -- 2. Encirclement Rings (every 25s starting at 32s / Wave 2+)
  if world.hordeSeconds >= (world.nextEncircleTime or 32) then
    world.nextEncircleTime = (world.nextEncircleTime or 32) + 25
    local ringBase = 14 + min(12, world.waveLevel * 2)
    local ringCap = max(0, (maxEnemies + 12) - #(world.enemies or {}))
    local ringCount = min(ringBase, ringCap)
    if ringCount >= 6 then
      spawner.spawnEncirclementRing(world, worldMod, player, ringCount, 460, cam)
    end
  end

  -- 3. Regular continuous wave spawning (progressive % unlocking, retirement & arena filter)
  local rateMult = worldEvents.getSpawnRateMult(world)
  local spawnInterval = max(8, (wDef.spawnInterval or (34 - world.waveLevel * 3)) / rateMult)
  local eliteChance = wDef.eliteChance or 0
  world.spawnAcc = (world.spawnAcc or 0) + dt60
  if world.spawnAcc >= spawnInterval and #world.enemies < maxEnemies then
    world.spawnAcc = world.spawnAcc - spawnInterval
    local batchCount = min(4, 1 + floor(world.waveLevel / 3))
    local em = spawner.DEFAULT_EMERGE_FRAMES
    for _ = 1, batchCount do
      if #world.enemies < maxEnemies then
        local t = M.pickUnlockedType(world.hordeSeconds, world.arenaTheme, world, player)
        local sx, sy = spawner.getOffscreenSpawnPoint(player, cam, nil, 72, 140)
        local isElite = (eliteChance > 0) and (random() < eliteChance)
        spawner.spawnEnemy(world, worldMod, t, sx, sy, { isElite = isElite, emergeTimer = em, emergeDuration = em })
      end
    end
  end

  -- 4. Squad formations every ~14s (strictly restricted to currently unlocked wave squads)
  world.squadAcc = (world.squadAcc or 0) + dt60
  if world.squadAcc >= 840 and #world.enemies < maxEnemies - 10 then
    world.squadAcc = 0
    if worldMod.SQUADS then
      local unlocked = M.getUnlockedSquads(world.hordeSeconds)
      local keys = {}
      for i = 1, #unlocked do
        if worldMod.SQUADS[unlocked[i]] then
          keys[#keys + 1] = unlocked[i]
        end
      end
      if #keys > 0 then
        spawner.spawnSquad(world, worldMod, player, keys[random(1, #keys)], 470, cam)
      end
    end
  end
end

return M
