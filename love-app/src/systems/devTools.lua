-- Developer Sandbox State, Cheats, Boss Phase Math, Telemetry & Benchmark Manager (W+5)
-- Full functional parity with HTML5 src/systems/devtools.js, zero Unicode emoji artifacts.

local json = require("src.core.json")
local graphicsQuality = require("src.core.graphicsQuality")

local M = {}

local floor = math.floor
local max = math.max
local min = math.min
local abs = math.abs
local sort = table.sort

M.ALLOWED_SPEEDS = { 0.5, 1.0, 1.5, 2.0, 3.0 }

M.MINIBOSS_META = {
  BLOOD_GARGOYLE   = { cat = "dash",   label = "Investida Sangrenta" },
  ZOMBIE_ALPHA     = { cat = "dash",   label = "Perseguição Voraz" },
  PHALANX_LEADER   = { cat = "tank",   label = "Escudo Blindado" },
  SEISMIC_SMASHER  = { cat = "tank",   label = "Pisotão Sísmico" },
  ARTILLERY_MECH   = { cat = "ranged", label = "Torre Balística" },
  FIRE_INCINERATOR = { cat = "ranged", label = "Chamas Kamikaze" },
  BROOD_MATRIARCH  = { cat = "chaos",  label = "Ninho de Parasitas" },
  SPECTRAL_STALKER = { cat = "dash",   label = "Salto pelas Costas" },
  HIGH_OCCULTIST   = { cat = "chaos",  label = "Ritual Gravitacional" },
  RUNIC_WARDEN     = { cat = "tank",   label = "Aura Protetora" },
  RUST_COLOSSUS    = { cat = "tank",   label = "Arremesso de Rocha" },
  SIEGE_CAPTAIN    = { cat = "ranged", label = "Barragem de Morteiro" },
  MOBILE_HIVE      = { cat = "chaos",  label = "Enxame de Morcegos" },
  QUANTUM_SLICER   = { cat = "dash",   label = "Teleporte & Golpe" },
  VOID_PRECURSOR   = { cat = "chaos",  label = "Vórtice do Vazio" },
  CHAOS_HERALD     = { cat = "chaos",  label = "Ciclo do Caos" },
}

M.state = {
  godMode = false,
  zeroCooldown = false,
  oneHitBossPhase = false,
  gameSpeed = 1.0,
  selectedLevel = 25,
  levelUpgradeMode = "auto", -- "auto" | "manual"
  activeTab = "encounters",  -- "encounters" | "levels" | "cheats" | "waves" | "perf"
  minibossCategory = "all",  -- "all" | "dash" | "tank" | "ranged" | "chaos"
  minibossSearch = "",
  minibossAccordionOpen = true,
  showObstacleHitboxes = false,
}

-- Floating toast state
local activeToast = nil

-- Rolling telemetry ring buffer (300 frames)
local MAX_SAMPLES = 300
local frameSamples = {}
local frameHead = 0
local frameCount = 0

-- Active benchmark state
local bench = nil
local lastBenchmark = nil

local function playSfx(audioMod, key)
  if audioMod and audioMod.play then
    audioMod.play(key)
  end
end

local function computePercentiles(list, n)
  if not list or n <= 0 then
    return { fps = 0, fps1PctLow = 0, avgMs = 0, p50Ms = 0, p95Ms = 0, p99Ms = 0, count = 0 }
  end
  local copy = {}
  local sum = 0
  for i = 1, n do
    local v = list[i]
    copy[i] = v
    sum = sum + v
  end
  sort(copy)
  local avgMs = sum / n
  local p50 = copy[max(1, min(n, floor(n * 0.50 + 0.5)))]
  local p95 = copy[max(1, min(n, floor(n * 0.95 + 0.5)))]
  local p99 = copy[max(1, min(n, floor(n * 0.99 + 0.5)))]
  local lowCount = max(1, floor(n * 0.01 + 0.5))
  local lowSum = 0
  for i = n - lowCount + 1, n do
    lowSum = lowSum + copy[i]
  end
  local lowAvgMs = lowSum / lowCount
  local fps = (avgMs > 0.001) and (1000 / avgMs) or 0
  local fpsLow = (lowAvgMs > 0.001) and (1000 / lowAvgMs) or 0
  return {
    fps = floor(fps * 10 + 0.5) / 10,
    fps1PctLow = floor(fpsLow * 10 + 0.5) / 10,
    avgMs = floor(avgMs * 100 + 0.5) / 100,
    p50Ms = floor(p50 * 100 + 0.5) / 100,
    p95Ms = floor(p95 * 100 + 0.5) / 100,
    p99Ms = floor(p99 * 100 + 0.5) / 100,
    count = n,
  }
end

function M.showToast(title, detail, isWarning)
  activeToast = {
    title = tostring(title or ""),
    detail = detail and tostring(detail) or nil,
    isWarning = not not isWarning,
    timer = 2.6,
    maxTimer = 2.6,
  }
end

function M.getToast()
  return activeToast
end

function M.toggleObstacleHitboxes()
  M.state.showObstacleHitboxes = not M.state.showObstacleHitboxes
  M.showToast("Hitboxes de Estruturas", M.state.showObstacleHitboxes and "Ativadas (Verde=Pé | Ciano=Corpo)" or "Desativadas")
  return M.state.showObstacleHitboxes
end

function M.clearToast()
  activeToast = nil
end

function M.reset()
  M.state.godMode = false
  M.state.zeroCooldown = false
  M.state.oneHitBossPhase = false
  M.state.gameSpeed = 1.0
  M.state.selectedLevel = 25
  M.state.levelUpgradeMode = "auto"
  M.state.activeTab = "encounters"
  M.state.minibossCategory = "all"
  M.state.minibossSearch = ""
  M.state.minibossAccordionOpen = true
  bench = nil
  activeToast = nil
end

function M.isGodMode()
  return M.state.godMode == true
end

function M.isZeroCooldown()
  return M.state.zeroCooldown == true
end

function M.isOneHitBossPhase()
  return M.state.oneHitBossPhase == true
end

function M.getGameSpeed()
  return M.state.gameSpeed or 1.0
end

function M.toggleGodMode(player, audioMod)
  M.state.godMode = not M.state.godMode
  if M.state.godMode then
    if player then
      player.hp = player.maxHp or player.hp
      player.slowTimer = 0
      player.freezeTimer = 0
      player.iFrames = 999999
    end
    M.showToast("Modo Deus ATIVADO", "Imortalidade e HP cheio constantes")
    playSfx(audioMod, "level")
  else
    if player and (player.iFrames or 0) > 120 then
      player.iFrames = 0
    end
    M.showToast("Modo Deus DESATIVADO", "Dano normal restaurado", true)
    playSfx(audioMod, "hit")
  end
  return M.state.godMode
end

function M.toggleZeroCooldown(playerMod, audioMod)
  M.state.zeroCooldown = not M.state.zeroCooldown
  if playerMod and playerMod.setZeroCd then
    playerMod.setZeroCd(M.state.zeroCooldown)
  end
  if M.state.zeroCooldown then
    M.showToast("Zero Cooldown ATIVADO", "Habilidade ativa pronta a todo instante")
    playSfx(audioMod, "level")
  else
    M.showToast("Zero Cooldown DESATIVADO", "Recarga normal restaurada", true)
    playSfx(audioMod, "hit")
  end
  return M.state.zeroCooldown
end

function M.toggleOneHitBossPhase(audioMod)
  M.state.oneHitBossPhase = not M.state.oneHitBossPhase
  if M.state.oneHitBossPhase then
    M.showToast("1-Hit Fase do Chefe ATIVADO", "Cada golpe avança imediatamente a fase")
    playSfx(audioMod, "level")
  else
    M.showToast("1-Hit Fase do Chefe DESATIVADO", "Dano normal contra chefes restaurado", true)
    playSfx(audioMod, "hit")
  end
  return M.state.oneHitBossPhase
end

function M.setGameSpeed(spd, audioMod)
  local target = tonumber(spd) or 1.0
  local best = 1.0
  local bestDiff = 999
  for i = 1, #M.ALLOWED_SPEEDS do
    local cand = M.ALLOWED_SPEEDS[i]
    local d = abs(cand - target)
    if d < bestDiff then
      bestDiff = d
      best = cand
    end
  end
  M.state.gameSpeed = best
  M.showToast(string.format("Velocidade: %.1fx", best), "Cadência de simulação atualizada")
  playSfx(audioMod, "level")
  return best
end

-- Exact LÖVE port of HTML5 devtools.js:getBossPhaseDefeatDamage matching verified boss fields & thresholds
function M.getBossPhaseDefeatDamage(e, baseDmg)
  local dmg = baseDmg or 0
  if not M.state.oneHitBossPhase or not e or (e.hp or 0) <= 0 then
    return dmg
  end

  if e.isBossSubTarget and not e.isBossBodyNode then
    return max(dmg, e.hp)
  end

  if e.isMiniBoss and not e.isBoss then
    return max(dmg, e.hp)
  end

  if not e.isBoss then
    return dmg
  end

  -- Preserve intro, phase transitions & fatal collapse cinematics
  local st = e.actionState
  if e.phaseCinematic or st == "SPAWN_INTRO" or st == "DEATH_COLLAPSE" or (type(st) == "string" and st:find("TRANSITION")) then
    return dmg
  end

  local bossId = tonumber(e.bossId) or (e.isFinalBoss and 4 or 1)
  local curPhase = e.phase or 1
  local maxHp = e.maxHp or e.hp

  if bossId == 1 then
    -- vampireLord.lua transitions at hp/maxHp < 0.50
    if not e.hasEnraged and not e.isEnraged and curPhase == 1 then
      local targetHp = max(1, floor(maxHp * 0.43))
      return max(dmg, max(0, e.hp - targetHp))
    end
    return max(dmg, e.hp)
  elseif bossId == 2 then
    -- abyssalMonolith.lua transitions at < 0.60 and < 0.25
    if not e.hasTransitionedP2 and not e.isEnraged and curPhase == 1 then
      local targetHp = max(1, floor(maxHp * 0.58))
      return max(dmg, max(0, e.hp - targetHp))
    end
    if not e.isPhase3 then
      local targetHp = max(1, floor(maxHp * 0.23))
      return max(dmg, max(0, e.hp - targetHp))
    end
    return max(dmg, e.hp)
  elseif bossId == 3 then
    -- supremeReaper.lua transitions at < 0.45 and < 0.20
    if not e.hasEnraged and curPhase == 1 then
      local targetHp = max(1, floor(maxHp * 0.43))
      return max(dmg, max(0, e.hp - targetHp))
    end
    if not e.isPhase3 then
      local targetHp = max(1, floor(maxHp * 0.18))
      return max(dmg, max(0, e.hp - targetHp))
    end
    return max(dmg, e.hp)
  elseif bossId == 5 then
    -- apophis.lua transitions at hp/maxHp < 0.50 (2 epic phases)
    if not e.hasTransitionedP2 and not e.isEnraged and curPhase == 1 then
      local targetHp = max(1, floor(maxHp * 0.48))
      return max(dmg, max(0, e.hp - targetHp))
    end
    return max(dmg, e.hp)
  else
    -- abyssSovereign.lua transitions at <= 0.70 and <= 0.30
    if not e.hasTriggeredPhase2 and curPhase == 1 then
      local targetHp = max(1, floor(maxHp * 0.68))
      return max(dmg, max(0, e.hp - targetHp))
    end
    if not e.hasTriggeredPhase3 then
      local targetHp = max(1, floor(maxHp * 0.28))
      return max(dmg, max(0, e.hp - targetHp))
    end
    return max(dmg, e.hp)
  end
end

function M.applyLevels(world, playerMod, count, mode, audioMod)
  if not world or not playerMod or not playerMod.player then return 0 end
  local levels = max(1, min(100, floor(tonumber(count) or M.state.selectedLevel or 1)))
  local useMode = mode or M.state.levelUpgradeMode or "auto"
  local p = playerMod.player

  if useMode == "auto" then
    for _ = 1, levels do
      local need = max(1, p.nextXp or 10)
      local xpScale = max(0.01, p.xpMultiplier or 1.0)
      playerMod.gainXp(world, math.ceil(need / xpScale), nil, { autoPick = true })
    end
    M.showToast(string.format("+%d Níveis (Auto)", levels), string.format("Herói agora está no Nv. %d", p.level or 1))
    playSfx(audioMod, "level")
  else
    p.level = (p.level or 1) + levels
    p.nextXp = playerMod.getNextLevelXp(p.level)
    world.pendingLevelUps = (world.pendingLevelUps or 0) + levels
    world.isLevelUpOpen = true
    world.levelUpChoices = playerMod.generateUpgradeChoices(p, 3)
    M.showToast(string.format("+%d Bênçãos no Tarô", levels), "Seleção manual enfileirada")
    playSfx(audioMod, "level")
  end
  return levels
end

function M.resetHeroToLevel1(world, playerMod, audioMod)
  if not playerMod or not playerMod.player then return end
  local p = playerMod.player
  local heroKey = p.selectedHeroKey or p.characterKey or "KNIGHT"
  local ox, oy = p.x or 0, p.y or 0
  playerMod.reset(heroKey)
  playerMod.player.x = ox
  playerMod.player.y = oy
  if M.state.zeroCooldown then
    playerMod.setZeroCd(true)
  end
  if world then
    world.pendingLevelUps = 0
    world.isLevelUpOpen = false
    world.levelUpChoices = nil
  end
  M.showToast("Herói Resetado (Nv. 1)", "Atributos e armas iniciais restaurados", true)
  playSfx(audioMod, "hit")
end

function M.maximizeActiveWeapons(playerMod, audioMod)
  if not playerMod or not playerMod.player then return 0 end
  local p = playerMod.player
  local count = 0
  if p.weapons then
    for i = 1, #p.weapons do
      local w = p.weapons[i]
      if w then
        w.count = (w.type == "AXE" or w.type == "ORBITALS") and 3 or 5
        w.damageMult = max(w.damageMult or 1.0, 1.8)
        count = count + 1
      end
    end
  end
  if (p.axeCount or 0) > 0 then
    p.axeCount = 3
    p.axeDamageMult = max(p.axeDamageMult or 1.0, 1.6)
    count = max(count, 1)
  end
  if (p.orbitals or 0) > 0 then
    p.orbitals = 3
    count = max(count, 1)
  end
  if (p.auraLvl or 0) > 0 then
    p.auraLvl = 5
    count = max(count, 1)
  end
  M.showToast("Armas Maximizadas", string.format("%d sistema(s) elevado(s) ao limite", count))
  playSfx(audioMod, "level")
  return count
end

local EVO_NAMES = {
  evolved_hammer   = "Martelo dos Titãs",
  evolved_sword    = "Lâmina Dimensional",
  evolved_staff    = "Cajado Astral",
  evolved_potion   = "Elixir Cataclísmico",
  evolved_axe      = "Tempestade de Aço",
  evolved_aura     = "Santuário Solar",
  evolved_orbitals = "Coroa Celestial",
}

function M.forgeAvailableSynergy(playerMod, audioMod)
  if not playerMod or not playerMod.player then return nil end
  local p = playerMod.player
  local ready = playerMod.getReadyEvolutions and playerMod.getReadyEvolutions(p) or {}
  local targetId = ready[1]
  if not targetId then
    if p.weapons then
      for i = 1, #p.weapons do
        local wt = p.weapons[i].type
        if wt == "HAMMER" and not p.evolvedHammer then targetId = "evolved_hammer"; break
        elseif wt == "SWORD" and not p.evolvedSword then targetId = "evolved_sword"; break
        elseif wt == "STAFF" and not p.evolvedStaff then targetId = "evolved_staff"; break
        elseif wt == "POTION" and not p.evolvedPotion then targetId = "evolved_potion"; break
        end
      end
    end
  end
  if not targetId then
    if (p.axeCount or 0) > 0 and not p.evolvedAxe then targetId = "evolved_axe"
    elseif (p.auraLvl or 0) > 0 and not p.evolvedAura then targetId = "evolved_aura"
    elseif (p.orbitals or 0) > 0 and not p.evolvedOrbitals then targetId = "evolved_orbitals"
    end
  end
  if targetId then
    playerMod.applyEvolutionById(targetId, p)
    M.showToast("Fusão Forjada!", EVO_NAMES[targetId] or targetId)
    playSfx(audioMod, "chest_rare")
    return targetId
  end
  M.showToast("Arsenal já evoluído", "Nenhuma fusão pendente encontrada", true)
  return nil
end

function M.boostHeroDefenses(player, audioMod)
  if not player then return end
  player.maxHp = (player.maxHp or 100) + 250
  player.hp = player.maxHp
  player.armor = (player.armor or 0) + 8
  M.showToast("Defesas Forjadas", "+250 HP Máximo e +8 Armadura")
  playSfx(audioMod, "level")
end

function M.grantExtraRerolls(player, count, audioMod)
  if not player then return 0 end
  local n = max(1, floor(tonumber(count) or 10))
  player.rerolls = (player.rerolls or 0) + n
  M.showToast(string.format("+%d Rerolls Concedidos", n), string.format("Total disponível: %d", player.rerolls))
  playSfx(audioMod, "level")
  return player.rerolls
end

function M.healPlayerFull(player, audioMod)
  if not player then return end
  player.hp = player.maxHp or player.hp
  player.slowTimer = 0
  player.freezeTimer = 0
  M.showToast("Cura Plena", string.format("Vida restaurada para %d HP", floor(player.hp + 0.5)))
  playSfx(audioMod, "level")
end

function M.triggerSuperMagnet(world, audioMod)
  if not world then return 0 end
  local count = 0
  if world.gems then
    for i = 1, #world.gems do
      local g = world.gems[i]
      if g then
        g.forcedPull = true
        g.magnetized = true
        g.speed = max(g.speed or 0, 18)
        count = count + 1
      end
    end
  end
  if world.drops then
    for i = 1, #world.drops do
      local d = world.drops[i]
      if d and (d.kind == "GOLD" or d.type == "GOLD") then
        d.magnetized = true
        count = count + 1
      end
    end
  end
  M.showToast("Super Ímã Global", string.format("%d cristais e moedas atraídos", count))
  playSfx(audioMod, "magnet")
  return count
end

function M.purgeAllNormalEnemies(world, spawner, audioMod)
  if not world or not world.enemies then return 0 end
  local kept = {}
  local purged = 0
  for i = 1, #world.enemies do
    local e = world.enemies[i]
    if e and (e.isBoss or e.isBossSubTarget) then
      kept[#kept + 1] = e
    elseif e and not e.dead and (e.hp or 0) > 0 then
      purged = purged + 1
    end
  end
  world.enemies = kept
  if world.grid and world.grid.rebuild then
    world.grid:rebuild(world.enemies)
  end
  if world.enemyBullets then
    local kb = {}
    for i = 1, #world.enemyBullets do
      local b = world.enemyBullets[i]
      if b and b.isBoss then kb[#kb + 1] = b end
    end
    world.enemyBullets = kb
  end
  M.showToast("Horda Expurgada", string.format("%d inimigos comuns eliminados", purged), true)
  playSfx(audioMod, "hit")
  return purged
end

function M.warpToWave(world, waves, spawner, waveNum, audioMod, syncEnvFn)
  if not world or not waves or not waves.WAVE_DEFS then return nil end
  local idx = max(1, min(#waves.WAVE_DEFS, floor(tonumber(waveNum) or 1)))
  local def = waves.WAVE_DEFS[idx]
  local targetTime = def.startTime or 0

  if world.bossMode then
    if spawner and spawner.clearHordeAndRebuildGrid then
      spawner.clearHordeAndRebuildGrid(world)
    end
    world.bossMode = false
    world.currentBoss = nil
    world.arenaBounds = nil
  end
  world.isWavePaused = false
  world.waitingForBossChest = false
  world.hordeSeconds = targetTime
  world.seconds = max(world.seconds or 0, targetTime)
  world.waveLevel = def.index or idx
  world.lastAnnouncedWaveIndex = max(0, (def.index or idx) - 1)
  world.waveAnnouncement = { index = def.index or idx, timer = 180, maxTimer = 180 }
  world.nextEncircleTime = max(32, targetTime + 15)
  world.spawnAcc = 0
  world.squadAcc = 0

  if world.miniBossSchedule then
    for i = 1, #world.miniBossSchedule do
      local s = world.miniBossSchedule[i]
      s.spawned = ((s.time or 0) < targetTime)
    end
  end

  local nextIdx = #waves.BOSS_QUEUE + 1
  for i = 1, #waves.BOSS_QUEUE do
    if (waves.BOSS_QUEUE[i].time or 0) > targetTime then
      nextIdx = i
      break
    end
  end
  world.nextBossIdx = nextIdx

  local t = world.arenaTheme
  if t == "VAMPIRE" or t == "SANDWORM" or t == "MONOLITH" or t == "REAPER" or t == "ABYSS" then
    local regions = waves.HORDE_REGIONS or { "CEMETERY" }
    local targetTheme = regions[min(#regions, max(1, math.ceil(idx / 2)))] or "CEMETERY"
    world.arenaTheme = targetTheme
    if syncEnvFn then syncEnvFn(targetTheme) end
  end

  M.showToast(string.format("Salto Temporal: Onda %d", idx), def.name or "")
  playSfx(audioMod, "warp")
  return def
end

-- Live telemetry & benchmark recording
function M.recordFrame(dtSec)
  if activeToast then
    activeToast.timer = activeToast.timer - (dtSec or 0)
    if activeToast.timer <= 0 then
      activeToast = nil
    end
  end

  local ms = max(0.05, min(250, (dtSec or 0.0166) * 1000))
  frameHead = (frameHead % MAX_SAMPLES) + 1
  frameSamples[frameHead] = ms
  if frameCount < MAX_SAMPLES then
    frameCount = frameCount + 1
  end

  if bench then
    bench.samples[#bench.samples + 1] = ms
    bench.elapsed = bench.elapsed + (dtSec or 0)
    if bench.elapsed >= bench.duration then
      local stats = computePercentiles(bench.samples, #bench.samples)
      lastBenchmark = {
        label = bench.label,
        duration = bench.duration,
        fps = stats.fps,
        fps1PctLow = stats.fps1PctLow,
        avgMs = stats.avgMs,
        p50Ms = stats.p50Ms,
        p95Ms = stats.p95Ms,
        p99Ms = stats.p99Ms,
        samples = stats.count,
      }
      local done = lastBenchmark
      bench = nil
      M.showToast(
        string.format("Benchmark %ds Concluído", done.duration),
        string.format("FPS %.1f  |  1%% Low %.1f  |  p95 %.2fms", done.fps, done.fps1PctLow, done.p95Ms)
      )
    end
  end
end

function M.getTelemetryStats(world)
  local pStats = computePercentiles(frameSamples, frameCount)
  return {
    fps = pStats.fps,
    fps1PctLow = pStats.fps1PctLow,
    avgMs = pStats.avgMs,
    p50Ms = pStats.p50Ms,
    p95Ms = pStats.p95Ms,
    p99Ms = pStats.p99Ms,
    samples = pStats.count,
    enemies = world and world.enemies and #world.enemies or 0,
    bullets = world and ((world.bullets and #world.bullets or 0) + (world.enemyBullets and #world.enemyBullets or 0)) or 0,
    gems = world and world.gems and #world.gems or 0,
    luaMemKB = floor(collectgarbage("count")),
    quality = graphicsQuality.getVisualQuality and graphicsQuality.getVisualQuality() or "medium",
    resolution = graphicsQuality.getResolution and graphicsQuality.getResolution() or "native",
    benchActive = bench ~= nil,
    benchRemaining = bench and max(0, bench.duration - bench.elapsed) or 0,
    benchDuration = bench and bench.duration or 0,
    lastBenchmark = lastBenchmark,
  }
end

function M.startBenchmark(durationSec, label, audioMod)
  local dur = max(0.02, tonumber(durationSec) or 10)
  bench = {
    label = label or ("DEVTOOLS_" .. tostring(dur) .. "S"),
    duration = dur,
    elapsed = 0,
    samples = {},
  }
  M.showToast(string.format("Benchmark %gs Iniciado", dur), "Jogue normalmente durante a coleta")
  playSfx(audioMod, "level")
  return bench
end

function M.logTelemetrySummary(world)
  local st = M.getTelemetryStats(world)
  print(string.format(
    "[DEV TELEMETRY] FPS=%.1f (1%%Low=%.1f) avg=%.2fms p50=%.2fms p95=%.2fms p99=%.2fms | Mobs=%d Proj=%d Gems=%d Lua=%dKB Quality=%s Res=%s",
    st.fps, st.fps1PctLow, st.avgMs, st.p50Ms, st.p95Ms, st.p99Ms,
    st.enemies, st.bullets, st.gems, st.luaMemKB, tostring(st.quality), tostring(st.resolution)
  ))
  M.showToast("Relatório Emitido", "Telemetria gravada no console")
  return st
end

function M.exportTelemetryJson(world)
  local st = M.getTelemetryStats(world)
  local payload = json.encode(st)
  if love and love.filesystem and love.filesystem.write then
    pcall(love.filesystem.write, "dev_perf_baseline.json", payload)
  end
  local copied = false
  if love and love.system and love.system.setClipboardText then
    copied = pcall(love.system.setClipboardText, payload)
  end
  print("[DEV TELEMETRY JSON] " .. payload)
  M.showToast(
    copied and "JSON Copiado & Salvo" or "JSON Salvo",
    "dev_perf_baseline.json atualizado"
  )
  return payload
end

return M
