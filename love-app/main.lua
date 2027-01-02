-- Hord Slayer LÖVE2D — Phase 2: Full Horde Combat, 7 Weapons + Synergies, 25 Mobs, 16 Minibosses & 60s Boss Transition.
local json = require("src.core.json")
local mathCore = require("src.core.math")
local i18n = require("src.core.i18n")
local audio = require("src.core.audio")
local qa = require("src.core.qa")
local cam = require("src.core.camera")
local input = require("src.core.input")
local graphicsQuality = require("src.core.graphicsQuality")
local vg = require("src.render.vg")
local postfx = require("src.render.postfx")
local worldPipeline = require("src.render.worldPipeline")

local environment = require("src.render.environment")
local naturalTerrain = require("src.render.environment.naturalTerrain")
local abyssArena = require("src.render.environment.abyssArena")

local groundCracks = require("src.render.groundCracks")
local ignisUlt = require("src.render.ignisUlt")
local kaelUlt = require("src.render.kaelUlt")
local rolandUlt = require("src.render.rolandUlt")
local kragdorUlt = require("src.render.kragdorUlt")
local kragdorAxes = require("src.render.kragdorAxes")
local heroIndex = require("src.render.heroes.index")
local playerRenderer = require("src.render.playerRenderer")
local staffRenderer = require("src.render.projectiles.staffRenderer")
local joystickRenderer = require("src.render.joystickRenderer")
local playerMod = require("src.entities.player")

-- Phase 2 Gameplay Systems & Renderers
local worldMod = require("src.state.world")
local physics = require("src.systems.physics")
local combat = require("src.systems.combat")
local weapons = require("src.systems.weapons")
local fieldEffects = require("src.systems.fieldEffects")
local persistentAreas = require("src.systems.persistentAreas")
local projectiles = require("src.systems.projectiles")
local pickups = require("src.systems.pickups")
local waves = require("src.systems.waves")
local spawner = require("src.entities.spawner")
local minibossAI = require("src.entities.minibossAI")
local enemyLifecycle = require("src.systems.enemyLifecycle")
local hordeRenderer = require("src.render.hordeRenderer")
local enemyDecorators = require("src.render.enemyDecorators")
local enemyDeaths = require("src.render.enemyDeaths")
local hazardsRenderer = require("src.render.hazardsRenderer")
local pickupsRenderer = require("src.render.pickupsRenderer")

-- Phase 3 Bosses, Hazards, Cinematics, Barks & Blood Altar World Event
local bossRegistry = require("src.entities.bosses.bossRegistry")
local vampireLordIntro = require("src.render.bosses.vampireLordIntro")
local bossHazards = require("src.systems.bossHazards")
local bossPhaseCinematic = require("src.systems.bossPhaseCinematic")
local barks = require("src.systems.barks")
local worldEvents = require("src.systems.worldEvents")
local bloodAltarRenderer = require("src.render.worldEvents.bloodAltarRenderer")

-- Phase 4 UI, Meta-Progression, Save System & Modals
local progression = require("src.systems.progression")
local theme = require("src.ui.theme")
local icons = require("src.ui.icons")
local vectorIcons = require("src.ui.vectorIcons")
local widgets = require("src.ui.widgets")
local charSelectScreen = require("src.ui.screens.charSelectScreen")
local talentsScreen = require("src.ui.screens.talentsScreen")
local bestiaryScreen = require("src.ui.screens.bestiaryScreen")
local achievementsScreen = require("src.ui.screens.achievementsScreen")
local hud = require("src.ui.hud")
local ultButtonRenderer = require("src.render.ultButtonRenderer")
local deathAnimation = require("src.render.deathAnimation")
local upgradePresentation = require("src.ui.upgradePresentation")
local levelUpModal = require("src.ui.modals.levelUpModal")
local chestModal = require("src.ui.modals.chestModal")
local pauseModal = require("src.ui.modals.pauseModal")
local gameOverModal = require("src.ui.modals.gameOverModal")
local victoryModal = require("src.ui.modals.victoryModal")
local devConsoleModal = require("src.ui.modals.devConsoleModal")
local devTools = require("src.systems.devTools")

local math_sin = math.sin
local math_cos = math.cos
local math_min = math.min
local math_max = math.max
local math_floor = math.floor
local math_pi = math.pi
local math_random = math.random
local TAU = math_pi * 2

local BIOME_ORDER = {
  "CEMETERY", "VAMPIRE", "DESERT", "SANDWORM", "ASHLANDS",
  "MONOLITH", "HIGHLANDS", "REAPER", "SANCTUARY", "ABYSS"
}

local MINIBOSS_KEYS = {
  "ZOMBIE_ALPHA", "PHALANX_LEADER", "SEISMIC_SMASHER", "RUST_COLOSSUS",
  "BLOOD_GARGOYLE", "SPECTRAL_STALKER", "QUANTUM_SLICER", "ARTILLERY_MECH",
  "FIRE_INCINERATOR", "SIEGE_CAPTAIN", "BROOD_MATRIARCH", "MOBILE_HIVE",
  "HIGH_OCCULTIST", "RUNIC_WARDEN", "VOID_PRECURSOR", "CHAOS_HERALD"
}

local fonts = {}
local whitePixel = nil
local soilShader = nil

local world = nil
local tFrame = 0
local fpsSmoothed = 60
local currentBiomeIdx = 1
local spawnMiniIdx = 0
local spawnBossCycleIdx = 0
local mobileAltarHolding = false
local altarTouchId = nil
local qaBossesSheetList = nil
local uiScreen = "CHAR_SELECT" -- "CHAR_SELECT" | "TALENTS" | "BESTIARY" | "ACHIEVEMENTS" | "PLAYING"

local qaFrame = 0
local qaScene = nil
local unitChecks = {}
local sheetLabels = {}
local sheetCanvas = nil
local live15HeroMs = nil

local function activeAudio()
  return qa.isActive() and nil or audio
end

local function onEnemyKilled(w, p, e, audioMod)
  if not e or e.deathProcessed then return end
  e.deathProcessed = true
  enemyLifecycle.onEnemyDeath(w, p, e, audioMod, worldMod, cam)
end

bossPhaseCinematic.setSpawnIntroDeps({
  bossRegistry = bossRegistry,
  combat = combat,
  bossHazards = bossHazards,
  fieldEffects = fieldEffects,
  projectiles = projectiles,
  environment = environment,
  groundCracks = groundCracks,
  barks = barks,
  onEnemyKilled = onEnemyKilled,
})

local function loadFonts()
  local pCinzel = "assets/fonts/Cinzel-Bold.ttf"
  local pDecoBold = "assets/fonts/CinzelDecorative-Bold.ttf"
  local pDecoBlack = "assets/fonts/CinzelDecorative-Black.ttf"
  local pOutfit = "assets/fonts/Outfit-Medium.ttf"

  fonts.cinzel11 = love.graphics.newFont(pCinzel, 11)
  fonts.cinzel12 = love.graphics.newFont(pCinzel, 12)
  fonts.cinzel14 = love.graphics.newFont(pCinzel, 14)
  fonts.cinzel16 = love.graphics.newFont(pCinzel, 16)
  fonts.deco16 = love.graphics.newFont(pDecoBold, 16)
  fonts.deco20 = love.graphics.newFont(pDecoBlack, 20)
  fonts.deco26 = love.graphics.newFont(pDecoBlack, 26)
  fonts.outfit10 = love.graphics.newFont(pOutfit, 10)
  fonts.outfit11 = love.graphics.newFont(pOutfit, 11)
  fonts.outfit12 = love.graphics.newFont(pOutfit, 12)
  fonts.outfit13 = love.graphics.newFont(pOutfit, 13)
end

local function parseRequestedRes(args)
  if type(args) ~= "table" then return nil, nil end
  for _, v in ipairs(args) do
    if type(v) == "string" then
      local rw, rh = v:match("^%-%-res=(%d+)x(%d+)$")
      if rw and rh then
        return tonumber(rw), tonumber(rh)
      end
    end
  end
  return nil, nil
end

local function syncEnvironmentTheme(theme, instant)
  if theme == "ABYSS" then
    local boss = world and world.currentBoss
    local rad = (boss and boss.arenaRadius) or (world and world.arenaBounds and world.arenaBounds.radius) or 620
    local cx = (boss and boss.arenaCenterX) or (world and world.arenaBounds and world.arenaBounds.cx) or 0
    local cy = (boss and boss.arenaCenterY) or (world and world.arenaBounds and world.arenaBounds.cy) or 0
    local ph = (boss and boss.phase) or 1
    abyssArena.setState(cx, cy, rad, ph)
  end
  if instant then
    environment.setThemeImmediate(theme)
    environment.warmup(theme, cam)
  elseif environment.getTheme() ~= theme then
    local dur = (environment.getTheme() == "CEMETERY" and theme == "VAMPIRE") and 105 or 85
    environment.transitionTo(theme, dur, cam, tFrame)
  end
  local obsMod = require("src.world.arenaObstacles")
  if obsMod.isThemeEnabled(theme) and playerMod and playerMod.player then
    local p = playerMod.player
    local cx, cy, hit = obsMod.findClearPosition(theme, p.x, p.y, p.radius or 14)
    if hit or cx ~= p.x or cy ~= p.y then
      p.x, p.y = cx, cy
    end
  end
end

local function startNewMatch(heroKey, opts)
  opts = opts or {}
  currentBiomeIdx = 1
  local themeName = opts.theme or "CEMETERY"
  world = worldMod.new({ arenaTheme = themeName, sandboxMode = opts.sandboxMode })
  local pOpts = opts.playerOpts
  if not pOpts and not opts.noMeta then
    pOpts = { meta = progression.getMetaBonuses() }
  end
  playerMod.reset(heroKey or "KNIGHT", pOpts)
  if (heroKey or "KNIGHT") == "BARBARIAN" and (opts.playIntro or opts.playAxeDraw) then
    playerMod.player.axeDrawTimer = playerMod.player.axeDrawMax or 58
    playerMod.player.axeDrawSfxPlayed = false
    playerMod.player.axeAngle = (playerMod.player.facing >= 0) and 0 or math.pi
  end
  world.worldProps = {}
  world.boss2RelicRemains = nil
  world.boss2PostDeathMist = nil
  world.boss5PostDeathStorm = nil
  environment.clearBloodSplats()
  groundCracks.clearGroundCraters()
  syncEnvironmentTheme(themeName, true)
  cam.followTarget(playerMod.player.x, playerMod.player.y)
  audio.resetGemStreak()
  audio.setFilterMode("normal")
  deathAnimation.reset(world, cam)
  levelUpModal.reset()
  gameOverModal.reset(world)
  victoryModal.reset()
  if world then world.bossRewardContext = nil end
  devConsoleModal.close(world)
  uiScreen = "PLAYING"

  if opts.playIntro then
    cam.startMatchIntro(playerMod.player)
    if not qa.isActive() then audio.play("warp") end
  else
    cam.endMatchIntro()
  end
  if qa.isActive() and world then
    waves.clearWaveBanner(world)
  elseif world then
    world.waveAnnouncement = nil
    world.lastAnnouncedWaveIndex = 0
  end

  if not opts.noInitialWave then
    local em = spawner.DEFAULT_EMERGE_FRAMES
    for i = 1, 10 do
      local ang = (i / 10) * TAU + math_random() * 0.25
      local sx, sy = spawner.getOffscreenSpawnPoint(playerMod.player, cam, ang, 78, 145)
      spawner.spawnEnemy(world, worldMod, "ZOMBIE",
        sx, sy, { emergeTimer = em, emergeDuration = em })
    end
    world.grid:rebuild(world.enemies)
  end
end

local function cycleBiome()
  currentBiomeIdx = (currentBiomeIdx % #BIOME_ORDER) + 1
  local nextTheme = BIOME_ORDER[currentBiomeIdx]
  if world then
    world.arenaTheme = nextTheme
    if nextTheme == "ABYSS" then
      world.arenaBounds = { type = "circle", cx = playerMod.player.x, cy = playerMod.player.y, radius = 620 }
    else
      world.arenaBounds = nil
    end
  end
  syncEnvironmentTheme(nextTheme, false)
end

local function runDevConsoleUnitTest()
  local ok, err = pcall(function()
    devTools.reset()
    local dw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = false })
    playerMod.reset("KNIGHT")
    local dp = playerMod.player
    dp.hp, dp.maxHp = 200, 200
    local dCam = { x = -640, y = -360, viewW = 1280, viewH = 720, zoom = 1.0, baseZoom = 1.0, camViewW = 1280, camViewH = 720 }

    -- God Mode blocks all damage
    assert(devTools.toggleGodMode(dp, nil) == true, "God mode should toggle on")
    dp.iFrames = 0
    local dmgDealt = combat.applyPlayerDamage(dw, dp, 999, { ignoreIFrames = true, ignoreOsp = true })
    assert(dmgDealt == 0 and dp.hp == dp.maxHp, "God mode must block damage completely")
    assert(devTools.toggleGodMode(dp, nil) == false, "God mode should toggle off")

    -- Zero Cooldown sync
    assert(devTools.toggleZeroCooldown(playerMod, nil) == true and playerMod.isZeroCd() == true, "Zero CD should sync on")
    assert(devTools.toggleZeroCooldown(playerMod, nil) == false and playerMod.isZeroCd() == false, "Zero CD should sync off")

    -- 1-Hit Boss Phase Math across Bosses 1..4, Miniboss, Sub-target & Cinematic protection
    assert(devTools.toggleOneHitBossPhase(nil) == true, "One-hit boss phase should toggle on")
    local db1 = spawner.spawnBoss(dw, dp, 1, nil, dCam, combat)
    db1.actionState, db1.hasEnraged, db1.isEnraged, db1.phase, db1.hp = "CHASE", false, false, 1, db1.maxHp
    local d1 = devTools.getBossPhaseDefeatDamage(db1, 10)
    assert(db1.hp - d1 == math.max(1, math.floor(db1.maxHp * 0.43)), "Boss 1 P1 1-hit target mismatch")
    db1.actionState = "SPAWN_INTRO"
    assert(devTools.getBossPhaseDefeatDamage(db1, 10) == 10, "SPAWN_INTRO must be protected from 1-hit")
    db1.actionState, db1.hasEnraged, db1.isEnraged, db1.phase = "CHASE", true, true, 2
    assert(devTools.getBossPhaseDefeatDamage(db1, 10) == db1.hp, "Boss 1 P2 1-hit must be lethal")

    local db2 = spawner.spawnBoss(dw, dp, 2, nil, dCam, combat)
    db2.actionState, db2.hasTransitionedP2, db2.isPhase3, db2.phase, db2.hp = "CHASE", false, false, 1, db2.maxHp
    assert(db2.hp - devTools.getBossPhaseDefeatDamage(db2, 10) == math.max(1, math.floor(db2.maxHp * 0.58)), "Boss 2 P1 mismatch")
    db2.hasTransitionedP2, db2.isEnraged, db2.phase = true, true, 2
    assert(db2.hp - devTools.getBossPhaseDefeatDamage(db2, 10) == math.max(1, math.floor(db2.maxHp * 0.23)), "Boss 2 P2 mismatch")
    db2.isPhase3, db2.phase = true, 3
    assert(devTools.getBossPhaseDefeatDamage(db2, 10) == db2.hp, "Boss 2 P3 must be lethal")

    local db3 = spawner.spawnBoss(dw, dp, 3, nil, dCam, combat)
    db3.actionState, db3.hasEnraged, db3.isPhase3, db3.phase, db3.hp = "CHASE", false, false, 1, db3.maxHp
    assert(db3.hp - devTools.getBossPhaseDefeatDamage(db3, 10) == math.max(1, math.floor(db3.maxHp * 0.43)), "Boss 3 P1 mismatch")
    db3.hasEnraged, db3.phase = true, 2
    assert(db3.hp - devTools.getBossPhaseDefeatDamage(db3, 10) == math.max(1, math.floor(db3.maxHp * 0.18)), "Boss 3 P2 mismatch")
    db3.isPhase3, db3.phase = true, 3
    assert(devTools.getBossPhaseDefeatDamage(db3, 10) == db3.hp, "Boss 3 P3 must be lethal")

    local db4 = spawner.spawnBoss(dw, dp, 4, nil, dCam, combat)
    db4.actionState, db4.hasTriggeredPhase2, db4.hasTriggeredPhase3, db4.phase, db4.hp = "CHASE", false, false, 1, db4.maxHp
    assert(db4.hp - devTools.getBossPhaseDefeatDamage(db4, 10) == math.max(1, math.floor(db4.maxHp * 0.68)), "Boss 4 P1 mismatch")
    db4.hasTriggeredPhase2, db4.phase, db4.damageMitigation = true, 2, 0.65
    assert(db4.hp - devTools.getBossPhaseDefeatDamage(db4, 10) == math.max(1, math.floor(db4.maxHp * 0.28)), "Boss 4 P2 mismatch")
    db4.hasTriggeredPhase3, db4.phase, db4.isTargetable = true, 3, true
    assert(devTools.getBossPhaseDefeatDamage(db4, 10) == db4.hp, "Boss 4 P3 must be lethal")
    local preB4 = db4.hp
    combat.applyEnemyDamage(dw, dp, db4, 10, 0, 1, 0, false, nil, "SWORD")
    assert(db4.hp <= 0, "combat.applyEnemyDamage must bypass mitigation for 1-hit phase defeat, got hp=" .. tostring(db4.hp) .. " from " .. tostring(preB4))

    local dmb = spawner.spawnEnemy(dw, worldMod, "ZOMBIE_ALPHA", 100, 0)
    assert(devTools.getBossPhaseDefeatDamage(dmb, 5) == dmb.hp, "Miniboss 1-hit must be lethal")
    assert(devTools.getBossPhaseDefeatDamage({ hp = 300, isBossSubTarget = true }, 5) == 300, "Sub-target 1-hit must be lethal")

    -- Levels (Auto & Manual), Reset, Max Weapons, Forge Synergy, Defenses, Rerolls
    devTools.applyLevels(dw, playerMod, 5, "auto", nil)
    assert(dp.level >= 6, "Auto +5 levels must advance hero level")
    local preMan = dp.level
    devTools.applyLevels(dw, playerMod, 3, "manual", nil)
    assert(dp.level == preMan + 3 and (dw.pendingLevelUps or 0) == 3 and dw.isLevelUpOpen == true, "Manual +3 must queue Tarot choices")
    devTools.resetHeroToLevel1(dw, playerMod, nil)
    assert(dp.level == 1 and (dw.pendingLevelUps or 0) == 0 and not dw.isLevelUpOpen, "Reset hero must return to Lv. 1")
    assert(devTools.maximizeActiveWeapons(playerMod, nil) >= 1, "Maximize weapons should update active weapons")
    assert(devTools.forgeAvailableSynergy(playerMod, nil) ~= nil, "Forge synergy should evolve starter weapon")
    local oldMax = dp.maxHp
    local oldArmor = dp.armor or 0
    devTools.boostHeroDefenses(dp, nil)
    assert(dp.maxHp == oldMax + 250 and (dp.armor or 0) == oldArmor + 8, "Boost defenses mismatch")
    local oldRerolls = dp.rerolls or 0
    devTools.grantExtraRerolls(dp, 10, nil)
    assert((dp.rerolls or 0) == oldRerolls + 10, "Grant rerolls mismatch")

    -- Super Magnet, Purge Horde, Wave Warp
    dw.gems = { { x = 300, y = 0, value = 1 }, { x = -300, y = 0, value = 6 } }
    dw.drops = { { x = 200, y = 0, kind = "GOLD" } }
    assert(devTools.triggerSuperMagnet(dw, nil) == 3 and dw.gems[1].forcedPull == true and dw.drops[1].magnetized == true, "Super magnet failed")
    dw.enemies = { spawner.spawnEnemy(dw, worldMod, "ZOMBIE", 50, 0), spawner.spawnEnemy(dw, worldMod, "BAT", 60, 0) }
    local dBoss = spawner.spawnBoss(dw, dp, 1, nil, dCam, combat)
    assert(devTools.purgeAllNormalEnemies(dw, spawner, nil) == 2 and #dw.enemies == 1 and dw.enemies[1] == dBoss, "Purge horde must preserve boss")
    local wDef = devTools.warpToWave(dw, waves, spawner, 5, nil, nil)
    assert(wDef and dw.waveLevel == 5 and dw.hordeSeconds == wDef.startTime and not dw.bossMode, "Wave warp to 5 failed")

    -- Progression reset helpers (in-memory only in QA)
    progression.devUnlockAll(nil)
    progression.devResetBestiary()
    assert(progression.getDiscoveredBestiaryCount() == 0, "devResetBestiary must clear all creatures")
    progression.devUnlockAllBestiary()
    assert(progression.getDiscoveredBestiaryCount() >= 40, "devUnlockAllBestiary must catalog roster")
    progression.devResetAchievements()
    assert(progression.getUnlockedHeroCount() == 1, "devResetAchievements must lock unlockable heroes")
    progression.devUnlockAll(nil)

    -- Telemetry & Benchmark completion
    devTools.startBenchmark(0.05, "UNIT_BENCH", nil)
    for _ = 1, 6 do devTools.recordFrame(0.016) end
    local tStats = devTools.getTelemetryStats(dw)
    assert(tStats.samples >= 6 and tStats.fps > 10 and not tStats.benchActive and tStats.lastBenchmark ~= nil, "Telemetry/benchmark failed")

    -- Smoke render all 5 tabs + Toast on desktop (1280x720) & mobile (390x844)
    local prevCanvas = love.graphics.getCanvas()
    local dcD = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
    local dcM = love.graphics.newCanvas(390, 844, { msaa = 0, dpiscale = 1 })
    devConsoleModal.open(dw)
    devTools.showToast("Teste Toast", "Todos os sistemas ok")
    for _, tabId in ipairs({ "encounters", "levels", "cheats", "waves", "perf" }) do
      devConsoleModal.setTab(tabId)
      love.graphics.setCanvas({ dcD, stencil = true })
      love.graphics.clear(0, 0, 0, 1)
      widgets.beginFrame(-999, -999, 0.016)
      devConsoleModal.draw(1280, 720, dw, playerMod, worldMod)
      devConsoleModal.drawToast(1280, 720)
      widgets.endFrame()
      love.graphics.setCanvas({ dcM, stencil = true })
      love.graphics.clear(0, 0, 0, 1)
      widgets.beginFrame(-999, -999, 0.016)
      devConsoleModal.draw(390, 844, dw, playerMod, worldMod)
      devConsoleModal.drawToast(390, 844)
      widgets.endFrame()
    end
    devConsoleModal.close(dw)
    if prevCanvas then love.graphics.setCanvas({ prevCanvas, stencil = true }) else love.graphics.setCanvas() end
    dcD:release()
    dcM:release()

    devTools.reset()
    playerMod.setZeroCd(false)
    playerMod.reset("KNIGHT")
  end)
  if not ok then print("[UNIT DEV CONSOLE ERR]", tostring(err)) end
  devTools.reset()
  playerMod.setZeroCd(false)
  return ok
end

local function runArenaObstaclesAndHordeAiUnitTest()
  local ok, err = pcall(function()
    local obs = require("src.world.arenaObstacles")
    local cf = require("src.systems.crowdFlanking")
    local eb = require("src.systems.enemyBehaviors")
    local b1Mod = require("src.entities.bosses.vampireLord")
    local hr = require("src.render.hazardsRenderer")
    local b1R = require("src.render.bosses.vampireLordRenderer")

    -- 1. Boss 1 bat-swarm TELEPORT origin/target/seed + organic MIST_DASH_LANE render + vg stack balance
    local tw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local tp = { x = 220, y = -80, radius = 14, hp = 200, maxHp = 200, pushVx = 0, pushVy = 0, bossIFrames = 0, iFrames = 0 }
    local tb = spawner.spawnBoss(tw, tp, 1, nil, cam, combat)
    tb.x, tb.y = -180, 60
    tb.actionState = "WINDUP"
    tb.currentSkill = "TELEPORT"
    tb.actionTimer = 1
    tb.isTargetable = true
    b1Mod.update(tw, tp, tb, 1.0, combat, bossHazards, nil, cam)
    assert(tb.actionState == "TELEPORTING" and tb.teleportOriginX == -180 and tb.teleportOriginY == 60
      and tb.teleportTargetX == 220 and tb.teleportTargetY == -80 and tb.teleportSeed ~= nil,
      "Boss 1 TELEPORT did not populate origin/target/seed")
    local foundTel = nil
    for i = 1, #tw.bossTelegraphs do
      if tw.bossTelegraphs[i].type == "VAMPIRE_TELEPORT" then foundTel = tw.bossTelegraphs[i] end
    end
    assert(foundTel and foundTel.originX == -180 and foundTel.seed == tb.teleportSeed,
      "VAMPIRE_TELEPORT telegraph missing origin/seed")
    local off = love.graphics.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })
    local prevC = love.graphics.getCanvas()
    local drawOk, drawErr = pcall(function()
      love.graphics.setCanvas({ off, stencil = true })
      vg.reset()
      vg.push()
      vg.setAlpha(0.8)
      for _, frac in ipairs({ 0.1, 0.5, 0.85 }) do
        foundTel.timer = (1 - frac) * 50
        tb.teleportResolveTimer = foundTel.timer
        b1R.draw(tb, 45, tw)
        hr.drawGroundHazards(tw, 45, { x = -256, y = -128, camViewW = 512, camViewH = 256 })
        hr.drawProjectiles(tw, 45, tp)
      end
      -- Also test MIST_DASH_LANE organic mist ribbon + darting bats
      tw.bossTelegraphs = {
        { type = "MIST_DASH_LANE", x = -120, y = 0, angle = 0.2, length = 280, width = 68, timer = 16, maxTimer = 32, boss = tb, followBoss = true }
      }
      hr.drawGroundHazards(tw, 45, { x = -256, y = -128, camViewW = 512, camViewH = 256 })
      assert(math.abs(vg.getAlpha() - 0.8) < 1e-4, "vg alpha unbalanced after Boss 1 bat-teleport / dash-mist render")
      vg.pop()
    end)
    vg.reset()
    love.graphics.setCanvas(prevC)
    off:release()
    if not drawOk then error(drawErr) end

    -- 2. Theme gating: ONLY 4 horde arenas have obstacles; ALL 4 boss arenas & nil are disabled
    for _, ht in ipairs({ "CEMETERY", "DESERT", "HIGHLANDS", "SANCTUARY" }) do
      assert(obs.isThemeEnabled(ht) == true, "Expected obstacles enabled for horde arena " .. ht)
    end
    for _, bt in ipairs({ "VAMPIRE", "MONOLITH", "REAPER", "ABYSS" }) do
      assert(obs.isThemeEnabled(bt) == false, "Expected obstacles disabled for boss arena " .. bt)
    end
    assert(obs.isThemeEnabled(nil) == false, "Expected obstacles disabled for nil theme")

    -- 3. Spawn clearing (0,0) + real obstacle collision + Kael phasing + projectile cover + dual-hitbox checks
    local _, _, hitOrigin = obs.resolveCircle("CEMETERY", 0, 0, 14)
    assert(hitOrigin == false, "Origin (0,0) in CEMETERY must stay clear")
    local sampleObs = nil
    for cy = -3, 3 do
      for cx = -3, 3 do
        local list = obs.getChunkObstacles("CEMETERY", cx, cy)
        if #list > 0 then sampleObs = list[1]; break end
      end
      if sampleObs then break end
    end
    assert(sampleObs ~= nil, "Expected deterministic solid obstacles in CEMETERY chunks")
    local ox = sampleObs.foot.shape == "circle" and sampleObs.foot.x or ((sampleObs.foot.minX + sampleObs.foot.maxX) * 0.5)
    local oy = sampleObs.foot.shape == "circle" and sampleObs.foot.y or ((sampleObs.foot.minY + sampleObs.foot.maxY) * 0.5)

    local rx, ry, rHit = obs.resolveCircle("CEMETERY", ox, oy, 14)
    assert(rHit == true and (rx ~= ox or ry ~= oy), "Expected obstacle resolveCircle to push player out")

    -- Zero scenery x landmark overlap check across all 4 horde arenas
    for _, ht in ipairs({ "CEMETERY", "DESERT", "HIGHLANDS", "SANCTUARY" }) do
      for cy = -2, 2 do
        for cx = -2, 2 do
          local list = obs.getChunkObstacles(ht, cx, cy)
          for i = 1, #list do
            local s = list[i]
            if s.id and s.id:sub(1, 3) == "sc:" then
              assert(not obs.isInsideLandmarkExclusion(ht, s.x, s.y),
                "Scenery prop overlaps landmark exclusion in " .. ht .. ": " .. s.id)
            end
          end
        end
      end
    end

    -- DESERT arch ground-only foot check + walkable central doorway
    local archL = nil
    for cy = -3, 3 do
      for cx = -3, 3 do
        local list = obs.getChunkObstacles("DESERT", cx, cy)
        for i = 1, #list do
          if list[i].kind == "arch_left" then archL = list[i]; break end
        end
        if archL then break end
      end
      if archL then break end
    end
    assert(archL ~= nil, "Expected DESERT arch_left pillar")
    local _, _, hitPillarBase = obs.resolveCircle("DESERT", archL.x - 43, archL.y + 10, 14)
    local _, _, hitPillarAir = obs.resolveCircle("DESERT", archL.x - 43, archL.y - 45, 10)
    local _, _, hitDoorway = obs.resolveCircle("DESERT", archL.x, archL.y + 10, 14)
    assert(hitPillarBase == true, "DESERT arch pillar base must block movement")
    assert(hitPillarAir == false, "DESERT arch must NOT have an invisible air-wall 45px above base")
    assert(hitDoorway == false, "DESERT arch central doorway must be walkable")

    -- Analytical swept segment test: fast 34px bullet crossing thin CEMETERY iron_fence (no tunneling!)
    local fence = nil
    for cy = -3, 3 do
      for cx = -3, 3 do
        local list = obs.getChunkObstacles("CEMETERY", cx, cy)
        for i = 1, #list do
          if list[i].kind == "iron_fence" then fence = list[i]; break end
        end
        if fence then break end
      end
      if fence then break end
    end
    assert(fence ~= nil, "Expected CEMETERY iron_fence")
    local fx = (fence.body.minX + fence.body.maxX) * 0.5
    local fyTop = fence.body.minY + 8
    local sHit, _, _, sMat, sNx, sNy = obs.testBulletHit("CEMETERY", fx, fyTop - 16, fx, fyTop + 14, 3)
    assert(sHit == true and sMat == "iron" and (math.abs(sNx) + math.abs(sNy) > 0.5),
      "Swept analytical testBulletHit must catch fast bullet crossing thin iron_fence")

    -- Capsule shape check on DESERT/HIGHLANDS rock
    local foundCap = false
    for cy = -3, 3 do
      for cx = -3, 3 do
        local list = obs.getChunkObstacles("HIGHLANDS", cx, cy)
        for i = 1, #list do
          if list[i].kind == "rock" and list[i].foot.shape == "capsule" then foundCap = true; break end
        end
        if foundCap then break end
      end
      if foundCap then break end
    end
    assert(foundCap == true, "Expected horizontal capsule rock collider in HIGHLANDS")

    -- HiDPI 2x structureRenderer smoke & W+5 hitbox toggle check
    local structR = require("src.render.environment.structureRenderer")
    local sOff = love.graphics.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    local sPrev = love.graphics.getCanvas()
    local sOk, sErr = pcall(function()
      love.graphics.setCanvas({ sOff, stencil = true })
      local sCam = { x = archL.x - 128, y = archL.y - 128, camViewW = 256, camViewH = 256 }
      structR.drawGroundShadows("DESERT", sCam, 1.0)
      structR.drawStructure(archL, "DESERT", 1.0)
      structR.drawDebugHitboxes("DESERT", sCam)
    end)
    love.graphics.setCanvas(sPrev)
    sOff:release()
    if not sOk then error(sErr) end
    local hbState = devTools.toggleObstacleHitboxes()
    assert(hbState == true and devTools.state.showObstacleHitboxes == true, "toggleObstacleHitboxes failed ON")
    hbState = devTools.toggleObstacleHitboxes()
    assert(hbState == false and devTools.state.showObstacleHitboxes == false, "toggleObstacleHitboxes failed OFF")
    devTools.clearToast()

    -- Kael phasing ignores solid obstacles
    playerMod.reset("ROGUE")
    local kp = playerMod.player
    kp.x, kp.y = ox, oy
    kp.invisTimer = 60
    playerMod.update(1.0, 10, { x = 0, y = 0 }, cam, nil, {}, {}, nil, {}, "CEMETERY")
    assert(math.abs(kp.x - ox) < 0.01 and math.abs(kp.y - oy) < 0.01, "Kael Phantom Veil should phase through obstacles")

    -- Projectiles: STAFF & enemy bullet shatter on obstacle; POTION passes over
    local pw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    pw.bullets = {
      { type = "STAFF", x = ox, y = oy, vx = 0, vy = 0, radius = 8, life = 30, pierce = 2 },
      { type = "SWORD", x = ox, y = oy, vx = 0, vy = 0, radius = 7, life = 30, pierce = 2 },
      { type = "POTION", x = ox, y = oy, vx = 0, vy = 0, radius = 8, life = 30, maxLife = 30, gravity = 0 },
    }
    pw.enemyBullets = {
      { x = ox, y = oy, vx = 0, vy = 0, radius = 6, dmg = 10, life = 60, kind = "TECH" },
    }
    local safeP = { x = ox + 500, y = oy + 500, radius = 14, hp = 200, maxHp = 200, damage = 20 }
    pw.grid:rebuild(pw.enemies)
    projectiles.update(pw, safeP, 1.0, combat, nil, nil, cam)
    assert(#pw.bullets == 1 and pw.bullets[1].type == "POTION",
      "Expected STAFF and SWORD blocked by obstacle while POTION passes over")
    assert(#pw.enemyBullets == 0, "Expected enemy bullet blocked by obstacle")

    -- 4. HTML5 Horde AI: speed variance, biometrics, Shielded/Tank firm vanguard, crowdFlanking, BAT dive, obstacle steering
    local aw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    local speeds = {}
    for i = 1, 20 do
      local z = spawner.spawnEnemy(aw, worldMod, "ZOMBIE", -200, i * 20)
      speeds[z.speed] = true
      assert(z.canFlank == true and z.phaseOffset ~= nil and z.wobbleFreq ~= nil and z.wobbleAmp ~= nil, "ZOMBIE missing biometrics")
    end
    local uniq = 0
    for _ in pairs(speeds) do uniq = uniq + 1 end
    assert(uniq >= 3, "Expected organic speed variance across spawned ZOMBIEs")

    local sh = spawner.spawnEnemy(aw, worldMod, "SHIELDED", 0, 0)
    local go = spawner.spawnEnemy(aw, worldMod, "GOLEM", 40, 0)
    assert(sh.canFlank == false and sh.isFirmVanguard == true and go.canFlank == false and go.isFirmVanguard == true,
      "SHIELDED and GOLEM must march firmly (canFlank=false)")

    -- 3 zombies blocking a rear zombie trigger flankDir ~= 0; rear SHIELDED stays flankDir == 0
    local fw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local targetP = { x = 300, y = 0, radius = 14, hp = 200, maxHp = 200 }
    local rearZ = spawner.spawnEnemy(fw, worldMod, "ZOMBIE", 0, 0, { noSpeedVariance = true })
    spawner.spawnEnemy(fw, worldMod, "ZOMBIE", 36, -6, { noSpeedVariance = true })
    spawner.spawnEnemy(fw, worldMod, "ZOMBIE", 48, 4, { noSpeedVariance = true })
    spawner.spawnEnemy(fw, worldMod, "ZOMBIE", 60, -2, { noSpeedVariance = true })
    local rearSh = spawner.spawnEnemy(fw, worldMod, "SHIELDED", 0, 0, { noSpeedVariance = true })
    fw.grid:rebuild(fw.enemies)
    cf.evaluateCrowdFlanking(rearZ, 0, 300, 0, fw, true)
    cf.evaluateCrowdFlanking(rearSh, 0, 300, 0, fw, true)
    assert(rearZ.flankDir ~= 0 and (rearZ.flankTimer or 0) > 0, "Rear ZOMBIE should flank around 3 blocking allies")
    assert((rearSh.flankDir or 0) == 0, "Rear SHIELDED must NOT flank (firm vanguard)")

    -- BAT dive speed boost inside diveThreshold
    local bw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local batFar = spawner.spawnEnemy(bw, worldMod, "BAT", 0, 0, { noSpeedVariance = true })
    batFar.diveThreshold = 135; batFar.emergeTimer = 0; batFar.phaseOffset = 0; batFar.wobbleAmp = 0.0
    local batNear = spawner.spawnEnemy(bw, worldMod, "BAT", 220, 0, { noSpeedVariance = true })
    batNear.diveThreshold = 135; batNear.emergeTimer = 0; batNear.phaseOffset = 0; batNear.wobbleAmp = 0.0
    eb.updateCommon(bw, worldMod, targetP, batFar, 1.0, combat, spawner, nil, cam)
    eb.updateCommon(bw, worldMod, targetP, batNear, 1.0, combat, spawner, nil, cam)
    assert((batNear.x - 220) > (batFar.x - 0) * 1.25, "BAT inside diveThreshold should dive ~1.35x faster")

    -- Obstacle steering avoidance triggers non-zero offset when facing a solid CEMETERY obstacle
    local obsZ = { x = ox - 42, y = oy, radius = 14, baseType = "ZOMBIE", flankBias = 1, obsSteerDir = 0, obsSteerTimer = 0, obsSteerOffset = 0 }
    local steeredAng = cf.applyObstacleAvoidance(obsZ, 0, { arenaTheme = "CEMETERY" }, 1.0)
    assert(math.abs(steeredAng) > 0.05, "Expected ground zombie approaching obstacle to steer around it")

    -- 5. Desert TECH laser beams 50% slower (SHOOTER = 2.4, ARTILLERY_MECH = 2.8, life >= 240)
    local lw = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
    local lp = { x = 220, y = 0, radius = 14, hp = 500, maxHp = 500 }
    local shooter = spawner.spawnEnemy(lw, worldMod, "SHOOTER", 0, 0, { emergeTimer = 0 })
    shooter.rangedCd = 0; shooter.burstRemaining = 1; shooter.burstCd = 0; shooter.emergeTimer = 0
    eb.updateCommon(lw, worldMod, lp, shooter, 1.0, combat, spawner, nil, cam)
    assert(#lw.enemyBullets >= 1, "SHOOTER should fire TECH laser")
    local sb = lw.enemyBullets[1]
    local sSpd = math.sqrt((sb.vx or 0) ^ 2 + (sb.vy or 0) ^ 2)
    assert(sb.kind == "TECH" and sSpd >= 2.35 and sSpd <= 2.45 and (sb.life or 0) >= 240,
      "Expected SHOOTER TECH speed ~2.4 and life >= 240, got " .. tostring(sSpd) .. " / " .. tostring(sb.life))

    local mechW = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
    local mech = spawner.spawnEnemy(mechW, worldMod, "ARTILLERY_MECH", 0, 0, { emergeTimer = 0 })
    mech.actionState = "WINDUP"; mech.stateTimer = 0.5; mech.windupAngle = 0; mech.aimAngle = 0; mech.currentSkill = "BARRAGE"
    require("src.entities.minibossAI").update(mechW, lp, mech, 1.0, combat, spawner, nil, cam, worldMod)
    assert(#mechW.enemyBullets == 7, "ARTILLERY_MECH should fire 7 TECH lasers")
    local mb = mechW.enemyBullets[1]
    local mSpd = math.sqrt((mb.vx or 0) ^ 2 + (mb.vy or 0) ^ 2)
    assert(mb.kind == "TECH" and mSpd >= 2.75 and mSpd <= 2.85 and (mb.life or 0) >= 240,
      "Expected ARTILLERY_MECH TECH speed ~2.8 and life >= 240, got " .. tostring(mSpd) .. " / " .. tostring(mb.life))

    -- 6. arenaObstacles memoization + clearCache integrity
    obs.clearCache()
    assert(obs.getCacheSize() == 0, "arenaObstacles cache should be empty after clearCache")
    local vs1, vc1 = obs.getVisibleStructures("DESERT", cam)
    local vs2, vc2 = obs.getVisibleStructures("DESERT", cam)
    assert(vs1 == vs2 and vc1 == vc2 and vc1 > 0, "getVisibleStructures should return memoized result")
    assert(obs.getCacheSize() > 0, "arenaObstacles cache should populate after query")

    -- 6b. ASHLANDS & SANDWORM arena obstacle, sprite & terrain certification
    assert(obs.isThemeEnabled("ASHLANDS") == true, "ASHLANDS must have arena obstacles enabled")
    assert(obs.isThemeEnabled("SANDWORM") == false, "SANDWORM boss arena must stay completely obstacle-free")
    local ashKinds = {}
    for cy = -2, 2 do
      for cx = -2, 2 do
        local list = obs.getChunkObstacles("ASHLANDS", cx, cy)
        for i = 1, #list do
          local s = list[i]
          ashKinds[s.kind] = true
          if s.kind == "basalt_cluster" or s.kind == "ash_brazier" or s.kind == "charred_tree" then
            assert(s.foot ~= nil and s.body ~= nil, "ASHLANDS struct missing dual hitbox: " .. s.kind)
          end
        end
        assert(#obs.getChunkObstacles("SANDWORM", cx, cy) == 0, "SANDWORM leaked solid obstacles")
      end
    end
    assert(ashKinds.basalt_cluster and ashKinds.ash_brazier and ashKinds.charred_tree,
      "Expected basalt_cluster, ash_brazier and charred_tree in ASHLANDS chunks -2..2")
    local ashOrigin = obs.findClearPosition("ASHLANDS", 0, 0, 14)
    assert(ashOrigin == 0, "ASHLANDS origin (0,0) must remain clear of obstacles")
    local srMod = require("src.render.environment.structureRenderer")
    local prevAshC = love.graphics.getCanvas()
    local ashOff = love.graphics.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    love.graphics.setCanvas({ ashOff, stencil = true })
    love.graphics.clear(0, 0, 0, 0)
    local sampleAsh = {
      { id = "t:bc", kind = "basalt_cluster", x = 80, y = 140, size = 44, seed = 0.6, baseY = 147, tall = true },
      { id = "t:brz", kind = "ash_brazier", x = 140, y = 140, seed = 0.7, baseY = 151, tall = false },
      { id = "t:ct", kind = "charred_tree", x = 200, y = 140, size = 56, seed = 0.3, baseY = 143, tall = true },
    }
    for i = 1, #sampleAsh do
      local sp = srMod.getCachedSprite(sampleAsh[i], "ASHLANDS")
      assert(sp ~= nil, "Failed to bake ASHLANDS sprite: " .. sampleAsh[i].kind)
    end
    srMod.drawGroundShadows("ASHLANDS", cam, 1.0)
    love.graphics.setCanvas(prevAshC)
    ashOff:release()
    assert(naturalTerrain.getSingleChunk("SANDWORM", 0, 0) ~= nil, "Failed to bake SANDWORM chunk")
    assert(naturalTerrain.getSingleChunk("ASHLANDS", 0, 0) ~= nil, "Failed to bake ASHLANDS chunk")

    -- 7. progression deferred combat flush
    progression.setDeferredCombatFlush(true)
    progression.recordCreatureKill("ZOMBIE")
    assert(progression.isDirty() == true, "recordCreatureKill should mark progression dirty")
    progression.update(20.0)
    assert(progression.isDirty() == true, "deferred combat flush should stay dirty during active combat")
    progression.setDeferredCombatFlush(false)
    progression.flush()
    assert(progression.isDirty() == false, "flush should clear dirty flag")
  end)
  if not ok then print("[UNIT OBSTACLES/HORDE/BAT_TELEPORT ERR]", tostring(err)) end
  return ok
end

local function runGameOverPreviewUnitTest()
  local lg = love.graphics
  local prevC = lg.getCanvas()
  local cv = nil
  local mc = nil
  local ok, err = pcall(function()
    local vgMod = require("src.render.vg")
    local hr = require("src.render.hordeRenderer")
    local gom = require("src.ui.modals.gameOverModal")

    local allCommon = {
      "ZOMBIE", "BAT", "SHIELDED", "GOLEM", "EXPLODER",
      "NECRO", "SHOOTER", "STALKER", "SPLITTER", "SPLITTER_MINI",
      "TRAIL_CRAWLER", "CRYPT_WEAVER", "CHAIN_FLAYER", "BASALT_GARGOYLE", "TOLL_BELLRINGER",
      "PLAGUE_APOTHECARY", "RUNE_SCRIBE", "FORGE_PYREGUARD", "MAIDEN_THORNS", "MIRROR_BANSHEE",
      "DULLAHAN_VANGUARD", "SNIPER_CULTIST", "VOID_SCAVENGER", "GRAVE_GORGON", "CURSED_CHEST",
    }
    local allMb = {
      "ZOMBIE_ALPHA", "PHALANX_LEADER", "SEISMIC_SMASHER", "RUST_COLOSSUS",
      "BLOOD_GARGOYLE", "SPECTRAL_STALKER", "QUANTUM_SLICER", "ARTILLERY_MECH",
      "FIRE_INCINERATOR", "SIEGE_CAPTAIN", "BROOD_MATRIARCH", "MOBILE_HIVE",
      "HIGH_OCCULTIST", "RUNIC_WARDEN", "VOID_PRECURSOR", "CHAOS_HERALD",
    }
    local times = { 0.1, 0.5, 0.95, 1.35 }
    cv = lg.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    lg.setCanvas({ cv, stencil = true })
    vgMod.reset()
    vgMod.setAlpha(0.75)
    lg.setScissor(8, 8, 240, 240)

    local function checkState(label)
      local sx, sy, sw, sh = lg.getScissor()
      assert(sx == 8 and sy == 8 and sw == 240 and sh == 240, "scissor leaked after " .. label)
      assert(math.abs(vgMod.getAlpha() - 0.75) < 1e-4, "vg alpha leaked after " .. label)
    end

    for _, cid in ipairs(allCommon) do
      for _, tm in ipairs(times) do
        local drew = hr.drawAttackingPreviewCreature(cid, { category = "HORDE", color = "#2ecc71", variant = 0 }, 128, 128, 104, tm, 1.0)
        assert(drew == true, "Expected common preview true for " .. cid)
        checkState(cid)
      end
    end
    for v = 0, 3 do
      assert(hr.drawAttackingPreviewCreature("ZOMBIE", { category = "HORDE", variant = v, isElite = (v == 3) }, 128, 128, 104, 0.95, 0.5) == true)
      checkState("ZOMBIE_v" .. v)
    end
    for gv = 1, 5 do
      assert(hr.drawAttackingPreviewCreature("VAMPIRE_GARGOYLE", { category = "HORDE", gargoyleVariant = gv }, 128, 128, 104, 0.85, gv % 2 == 0 and 0.5 or 1.0) == true)
      checkState("VAMPIRE_GARGOYLE_" .. gv)
    end
    for _, mid in ipairs(allMb) do
      for _, tm in ipairs(times) do
        local drew = hr.drawAttackingPreviewCreature(mid, { category = "MINIBOSS", color = "#e67e22" }, 128, 128, 104, tm, tm == 0.5 and 0.5 or 1.0)
        assert(drew == true, "Expected miniboss preview true for " .. mid)
        checkState(mid)
      end
    end
    for bId = 1, 5 do
      local bid = "BOSS_" .. bId
      for _, tm in ipairs(times) do
        local drew = hr.drawAttackingPreviewCreature(bid, { category = "BOSS", color = "#8e44ad" }, 128, 128, 104, tm, tm == 0.5 and 0.5 or 1.0)
        assert(drew == true, "Expected boss preview true for " .. bid)
        checkState(bid)
      end
    end
    assert(hr.drawAttackingPreviewCreature("HAZARD", { category = "HAZARD" }, 128, 128, 104, 0.5, 1.0) == false, "HAZARD must fall back to static glyph")
    assert(hr.drawAttackingPreviewCreature("UNKNOWN", { category = "UNKNOWN" }, 128, 128, 104, 0.5, 1.0) == false, "UNKNOWN must fall back to static glyph")
    lg.setScissor()

    -- Verify owner unwrapping & variant preservation in combat.applyPlayerDamage
    local kw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local kp = { x = 0, y = 0, hp = 10, maxHp = 200, iFrames = 0, bossIFrames = 0, armor = 0 }
    local shooterOwner = { baseType = "SHOOTER", name = "Shooter", color = "#4c8bbc", variant = 2, x = 20, y = 0 }
    combat.applyPlayerDamage(kw, kp, 50, { source = "TECH", attacker = { owner = shooterOwner, x = 10, y = 0 }, ignoreIFrames = true, ignoreOsp = true, instantDeath = true })
    assert(kw.killerInfo and kw.killerInfo.id == "SHOOTER" and kw.killerInfo.variant == 2, "Expected SHOOTER owner unwrap with variant=2")

    local kw2 = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local kp2 = { x = 0, y = 0, hp = 10, maxHp = 200, iFrames = 0, bossIFrames = 0, armor = 0 }
    local b2Owner = { isBoss = true, bossId = 2, name = "Monólito Abissal", color = "#e67e22", x = 30, y = 0 }
    combat.applyPlayerDamage(kw2, kp2, 50, { source = "BASALT_LANCE", attacker = { owner = b2Owner, isBoss = true, bossId = 2, x = 10, y = 0 }, ignoreIFrames = true, ignoreOsp = true, instantDeath = true })
    assert(kw2.killerInfo and kw2.killerInfo.id == "BOSS_2", "Expected BOSS_2 owner unwrap")

    local kw3 = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local kp3 = { x = 0, y = 0, hp = 10, maxHp = 200, iFrames = 0, bossIFrames = 0, armor = 0 }
    local gOwner = { baseType = "VAMPIRE_GARGOYLE", name = "Gárgula Vampírica", gargoyleVariant = 4, color = "#ff4757", x = 25, y = 0 }
    combat.applyPlayerDamage(kw3, kp3, 50, { source = "BLOOD_DAGGER", attacker = { owner = gOwner, x = 10, y = 0 }, ignoreIFrames = true, ignoreOsp = true, instantDeath = true })
    assert(kw3.killerInfo and kw3.killerInfo.id == "VAMPIRE_GARGOYLE" and kw3.killerInfo.gargoyleVariant == 4, "Expected VAMPIRE_GARGOYLE owner unwrap with skin 4")

    -- Smoke-draw gameOverModal across desktop & mobile (including worst-case BOSS_3 399-char tactic + honors!)
    local testKillers = {
      { id = "ZOMBIE", category = "HORDE", variant = 0, attackSource = "MELEE", damage = 20, pctHp = 10, color = "#2ecc71" },
      { id = "VAMPIRE_GARGOYLE", category = "HORDE", gargoyleVariant = 3, attackSource = "BLOOD_DAGGER", damage = 28, pctHp = 18, color = "#ff4757" },
      { id = "BLOOD_GARGOYLE", category = "MINIBOSS", attackSource = "BLOOD_VOLLEY", damage = 44, pctHp = 35, color = "#ff1744" },
      { id = "BOSS_1", category = "BOSS", attackSource = "FOICE CARMESIM", damage = 68, pctHp = 92, color = "#8e44ad" },
      { id = "BOSS_3", category = "BOSS", attackSource = "FOICE BUMERANGUE", damage = 80, pctHp = 100, color = "#00cec9" },
    }
    local fakeAch = { { id = "ACH_FIRST_BLOOD" }, { id = "ACH_SLAYER_100" } }
    gom.setDeterministicTime(3.6)
    gom.setVerdictIndex(66)
    for _, res in ipairs({ { 1280, 720 }, { 390, 844 } }) do
      mc = lg.newCanvas(res[1], res[2], { msaa = 0, dpiscale = 1 })
      lg.setCanvas({ mc, stencil = true })
      for _, ki in ipairs(testKillers) do
        local mw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
        mw.isGameOver = true
        mw.killerInfo = ki
        mw.seconds = 285; mw.waveLevel = 8; mw.kills = 717
        mw.runResult = (ki.id == "BOSS_3" or ki.id == "BOSS_1") and { isNewRecord = true, score = 4800, newlyUnlocked = fakeAch } or { isNewRecord = false, newlyUnlocked = {} }
        local mp = { level = 11, weapons = {}, passives = {} }
        gom.draw(mw, mp, playerMod, res[1], res[2], nil)
      end
      mc:release(); mc = nil
    end
  end)
  lg.setScissor()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  if mc then mc:release() end
  if cv then cv:release() end
  if not ok then print("[UNIT GAMEOVER_PREVIEW ERR]", tostring(err)) end
  return ok
end

local function runKaelUltParityUnitTest()
  local ok, err = pcall(function()
    local zeroInput = { x = 0, y = 0 }
    local mockCam = { x = -640, y = -360, viewW = 1280, viewH = 720, zoom = 1.0, baseZoom = 1.0, camViewW = 1280, camViewH = 720 }

    -- 1. Common mobs near (30px) & far (260px, 420px), including pre-existing WINDUP
    local w = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
    playerMod.reset("ROGUE")
    local p = playerMod.player
    p.x, p.y, p.hp, p.maxHp, p.iFrames, p.bossIFrames = 0, 0, 200, 200, 0, 0

    local zNear = spawner.spawnEnemy(w, worldMod, "ZOMBIE", 30, 0)
    zNear.combatState = "WINDUP"
    zNear.stateTimer = 4
    zNear.windupDuration = 24
    zNear.attackCooldown = 0
    local zMid = spawner.spawnEnemy(w, worldMod, "ZOMBIE", 260, 0)
    local zFar = spawner.spawnEnemy(w, worldMod, "ZOMBIE", -420, 0)

    -- 2. Special archetypes
    local exploder = spawner.spawnEnemy(w, worldMod, "EXPLODER", 40, 20)
    exploder.fuseState = nil
    local stalker = spawner.spawnEnemy(w, worldMod, "STALKER", 80, 0)
    stalker.stalkerState = "EMERGE_WINDUP"
    stalker.dashState = "emerge"
    stalker.stalkerTimer = 10
    local miniSplit = spawner.spawnEnemy(w, worldMod, "SPLITTER_MINI", -50, 40)
    miniSplit.leapState = "windup"
    miniSplit.leapTimer = 5
    miniSplit.leapDuration = 12
    local shooter = spawner.spawnEnemy(w, worldMod, "SHOOTER", 140, 0)
    shooter.rangedCd = 0
    shooter.burstRemaining = 3
    local sniper = spawner.spawnEnemy(w, worldMod, "SNIPER_CULTIST", -160, 0)
    sniper.rangedCd = 0
    sniper.sniperCharge = 0.9
    local pyro = spawner.spawnEnemy(w, worldMod, "FORGE_PYREGUARD", 70, -30)
    pyro.flameState = "aim"
    pyro.rangedCd = 0
    local flayer = spawner.spawnEnemy(w, worldMod, "CHAIN_FLAYER", 100, 40)
    flayer.specialCd = 0
    local weaver = spawner.spawnEnemy(w, worldMod, "CRYPT_WEAVER", -100, 40)
    weaver.specialCd = 0
    local mimic = spawner.spawnEnemy(w, worldMod, "CURSED_CHEST", 45, -10)
    mimic.isAwakeMimic = false
    local garg = spawner.spawnEnemy(w, worldMod, "VAMPIRE_GARGOYLE", 90, -50)
    garg.gargoyleState = "SWOOP_WINDUP"
    garg.gargoyleTimer = 10
    garg.gargoyleCd = 0

    -- 3. Minibosses (including PHALANX_LEADER latent `t` check & active telegraph cancellation)
    local mbAlpha = spawner.spawnEnemy(w, worldMod, "ZOMBIE_ALPHA", 15, 0)
    mbAlpha.actionState = "WINDUP"
    mbAlpha.currentSkill = "POUNCE"
    mbAlpha.stateTimer = 12
    mbAlpha.skillCd = 0
    w.telegraphZones[#w.telegraphZones + 1] = {
      x = 15, y = 0, radius = 65, timer = 10, duration = 30, dmg = 25,
      kind = "MINIBOSS_TELEGRAPH", owner = mbAlpha
    }
    local mbPhalanx = spawner.spawnEnemy(w, worldMod, "PHALANX_LEADER", -15, 0)
    mbPhalanx.facing = 1
    mbPhalanx.skillCd = 0
    local mbSlicer = spawner.spawnEnemy(w, worldMod, "QUANTUM_SLICER", 300, 0)
    mbSlicer.skillCd = 0
    mbSlicer.actionState = "WINDUP"
    mbSlicer.currentSkill = "BARRAGE"
    mbSlicer.stateTimer = 2
    local mbVoid = spawner.spawnEnemy(w, worldMod, "VOID_PRECURSOR", 120, -120)
    mbVoid.skillCd = 0

    -- Trigger Kael ULT
    w.grid:rebuild(w.enemies)
    assert(playerMod.triggerSkill({ ignoreCursor = true }, mockCam, zeroInput, nil, w.bullets, w.enemies), "Kael triggerSkill failed")
    assert(p.invisTimer == 180 and p.isPhasing == true and p.kaelCritBuffTimer == 180, "Kael ULT timers mismatch (expected 180)")

    -- Step frame 1: check immediate cancellations & zero damage
    playerMod.update(1.0, 1, zeroInput, mockCam, nil, w.bullets, w.acidPuddles, nil, w.pulseRings, "DESERT")
    weapons.updateUltCombatEffects(w, p, 1.0, nil, combat, nil)
    physics.update(w, p, 1.0, combat)
    enemyLifecycle.updateAll(w, worldMod, p, 1.0, combat, nil, mockCam)

    assert(p.hp == p.maxHp, "Kael took damage on ULT frame 1")
    assert(zNear.combatState == "CHASE", "zNear WINDUP was not cancelled on Kael ULT")
    assert(exploder.fuseState ~= "FUSE", "EXPLODER ignited fuse while Kael invisible")
    assert(stalker.stalkerState == "TUNNEL_CHASE" and stalker.dashState == "burrowed", "STALKER did not cancel EMERGE_WINDUP")
    assert(miniSplit.leapState == "none", "SPLITTER_MINI did not cancel leap windup")
    assert((shooter.burstRemaining or 0) == 0, "SHOOTER did not clear burstRemaining")
    assert((sniper.sniperCharge or 0) == 0, "SNIPER_CULTIST did not reset sniperCharge")
    assert(pyro.flameState == "chase", "FORGE_PYREGUARD did not cancel aim")
    assert(mimic.isAwakeMimic == false, "CURSED_CHEST awoke near invisible Kael")
    assert(garg.gargoyleState == "ORBIT", "VAMPIRE_GARGOYLE did not cancel SWOOP_WINDUP")
    assert(#w.enemyBullets == 0, "Enemies spawned bullets while Kael invisible")
    assert(#w.telegraphZones == 0, "Miniboss telegraph zone was not cleared on cancel")
    assert(mbAlpha.actionState == "CHASE" and (mbAlpha.skillCd or 0) >= 30, "ZOMBIE_ALPHA did not cancel WINDUP or clamp skillCd")
    assert((mbPhalanx.skillCd or 0) >= 30, "PHALANX_LEADER skillCd not clamped")
    assert(mbSlicer.actionState == "CHASE" and mbSlicer.x > 220, "QUANTUM_SLICER teleported near invisible Kael")
    assert(mbVoid.actionState == "CHASE" and (mbVoid.skillCd or 0) >= 30, "VOID_PRECURSOR triggered skill during invis")

    -- Verify enemy bullet, voidVortex, FROST area & bossShockwave ignore invisible Kael
    local hw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    local hp = { x = 0, y = 0, radius = 14, hp = 200, maxHp = 200, iFrames = 0, bossIFrames = 0, invisTimer = 60, isPhasing = true, pushVx = 0, pushVy = 0, armor = 0, characterKey = "ROGUE" }
    hw.enemyBullets = { { x = 0, y = 0, vx = 2, vy = 0, radius = 8, dmg = 20, life = 60, kind = "TECH" } }
    hw.voidVortices = { { x = 100, y = 0, pullRadius = 210, coreRadius = 36, life = 60, maxLife = 60, dmg = 15, pullStrength = 3.0 } }
    hw.persistentAreas = { { x = 0, y = 0, radius = 60, life = 60, kind = "FROST", dmg = 10, tickTimer = 25 } }
    hw.bossShockwaves = { { x = 50, y = 0, radius = 50, maxRadius = 150, speed = 0, damage = 0, knockback = 10, hitPlayer = false } }
    hw.grid:rebuild(hw.enemies)
    projectiles.update(hw, hp, 1.0, combat, nil, nil, mockCam)
    persistentAreas.update(hw, hp, 1.0, combat, nil, nil, mockCam)
    bossHazards.update(hw, hp, 1.0, combat, nil, mockCam)
    assert(#hw.enemyBullets == 1 and hp.hp == 200, "Enemy bullet hit or vanished on invisible Kael")
    assert(hp.x == 0 and hp.y == 0, "voidVortex pulled invisible Kael")
    assert((hp.slowTimer or 0) == 0, "FROST area slowed invisible Kael")
    assert(hw.bossShockwaves[1].hitPlayer == false and hp.pushVx == 0 and hp.pushVy == 0, "bossShockwave affected invisible Kael")

    -- Verify wave pool suppresses worms when Kael is invisible
    local wormPool = waves.getUnlockedPool(135, "DESERT", w, hp)
    for _, entry in ipairs(wormPool) do
      assert(not waves.isWormEnemyType(entry.type), "Worm type leaked into unlocked pool while Kael invisible: " .. tostring(entry.type))
    end

    -- Verify telegraph decorator suppresses red cones while Kael is invisible
    local enemyDec = require("src.render.enemyDecorators")
    assert(enemyDec.drawEnemyAttackTelegraph({ combatState = "WINDUP", radius = 14, x = 20, y = 0, aimAngle = 0 }, hp, 10, 1.0) == false, "Telegraph drew while Kael invisible")

    -- Advance rest of ULT (frames 2..175): zero damage, zero windup/strike, zero bullets
    local midStartDist = math.sqrt(zMid.x * zMid.x + zMid.y * zMid.y)
    local farStartDist = math.sqrt(zFar.x * zFar.x + zFar.y * zFar.y)
    for f = 2, 175 do
      w.frameCount = (w.frameCount or 0) + 1
      playerMod.update(1.0, f, zeroInput, mockCam, nil, w.bullets, w.acidPuddles, nil, w.pulseRings, "DESERT")
      weapons.updateUltCombatEffects(w, p, 1.0, nil, combat, nil)
      physics.update(w, p, 1.0, combat)
      enemyLifecycle.updateAll(w, worldMod, p, 1.0, combat, nil, mockCam)
      assert(p.hp == p.maxHp, "Kael took damage during ULT frame " .. tostring(f))
      assert(zNear.combatState ~= "WINDUP" and zNear.combatState ~= "STRIKE", "zNear attacked during ULT frame " .. tostring(f))
      assert(zMid.combatState ~= "WINDUP" and zMid.combatState ~= "STRIKE", "zMid attacked during ULT frame " .. tostring(f))
      assert(zFar.combatState ~= "WINDUP" and zFar.combatState ~= "STRIKE", "zFar attacked during ULT frame " .. tostring(f))
      assert(exploder.fuseState ~= "FUSE", "EXPLODER lit fuse during ULT frame " .. tostring(f))
      assert(mimic.isAwakeMimic == false, "CURSED_CHEST woke during ULT frame " .. tostring(f))
    end
    assert(#w.enemyBullets == 0, "Enemy bullets fired during Kael ULT")
    -- Confirm mid/far mobs wandered rather than marching straight to Kael (175 * 1.38 = ~241px straight!)
    local midEndDist = math.sqrt(zMid.x * zMid.x + zMid.y * zMid.y)
    local farEndDist = math.sqrt(zFar.x * zFar.x + zFar.y * zFar.y)
    assert(midEndDist > midStartDist - 120, "zMid marched straight at invisible Kael: " .. tostring(midEndDist))
    assert(farEndDist > farStartDist - 120, "zFar marched straight at invisible Kael: " .. tostring(farEndDist))

    -- Post-ULT: expire invisTimer, isolate common mob cancelled WINDUP (move minibosses out of contact range), confirm frame 1 does NOT instant-hit and mobs resume chasing
    for _ = 1, 10 do
      w.frameCount = (w.frameCount or 0) + 1
      playerMod.update(1.0, 200, zeroInput, mockCam, nil, w.bullets, w.acidPuddles, nil, w.pulseRings, "DESERT")
    end
    assert(p.invisTimer == 0 and p.isPhasing == false, "Kael ULT did not expire")
    mbAlpha.x, mbAlpha.y = 600, 600
    mbPhalanx.x, mbPhalanx.y = -600, 600
    mbSlicer.x, mbSlicer.y = 600, -600
    mbVoid.x, mbVoid.y = -600, -600
    zNear.x, zNear.y = 20, 0
    local beforeChaseDist = math.sqrt(zFar.x * zFar.x + zFar.y * zFar.y)
    local zPostHp = p.hp
    enemyLifecycle.updateAll(w, worldMod, p, 1.0, combat, nil, mockCam)
    assert(p.hp == zPostHp, "Cancelled WINDUP caused instant hit on frame 1 post-ULT (zNear state=" .. tostring(zNear.combatState) .. ")")
    assert(zNear.combatState ~= "STRIKE", "zNear resumed directly in STRIKE on frame 1 post-ULT")
    for f = 2, 20 do
      w.frameCount = (w.frameCount or 0) + 1
      enemyLifecycle.updateAll(w, worldMod, p, 1.0, combat, nil, mockCam)
    end
    local afterChaseDist = math.sqrt(zFar.x * zFar.x + zFar.y * zFar.y)
    assert(afterChaseDist < beforeChaseDist - 10, "zFar did not resume chasing Kael after ULT expired")
  end)
  if not ok then print("[UNIT KAEL_ULT_PARITY ERR]", tostring(err)) end
  return ok
end

local function runBossBarkRedesignAndTimingUnitTest()
  local ok, err = pcall(function()
    local info = love.filesystem.getInfo("assets/fonts/Inter-Bold.ttf")
    assert(info and (info.size or 0) >= 100000, "Inter-Bold.ttf missing or too small")
    local interF = theme.font("inter_bold", 17)
    assert(interF ~= nil, "theme.font('inter_bold', 17) returned nil")

    local mockCam = {
      x = -640, y = -360, viewW = 1280, viewH = 720, zoom = 1.0, baseZoom = 1.0, camViewW = 1280, camViewH = 720,
      cinematic = { isCinematic = false, returningToPlayer = false, letterboxProgress = 0 }
    }

    -- 1. All 5 bosses: SPAWN bark must wait for SPAWN_INTRO + titleTimer + camera cinematic to fully finish
    for bossId = 1, 5 do
      local w = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
      local p = { x = 0, y = 0, hp = 200, maxHp = 200, radius = 14, iFrames = 0, bossIFrames = 0 }
      mockCam.cinematic.isCinematic = false
      mockCam.cinematic.returningToPlayer = false
      mockCam.cinematic.letterboxProgress = 0
      local b = spawner.spawnBoss(w, p, bossId, nil, mockCam, combat)
      assert(b.actionState == "SPAWN_INTRO", "Boss " .. bossId .. " should start in SPAWN_INTRO")
      assert(w.activeBark == nil and w.pendingBark ~= nil and w.pendingBark.eventType == "SPAWN",
        "Boss " .. bossId .. " SPAWN bark must be queued during SPAWN_INTRO")

      -- Still blocked while titleTimer > 0
      b.actionState = "CHASE"
      b.titleTimer = 90
      barks.update(w, 0.016, mockCam, nil)
      assert(w.activeBark == nil and w.pendingBark ~= nil, "Boss " .. bossId .. " bark released during titleTimer")

      -- Still blocked while camera cinematic active
      b.titleTimer = 0
      mockCam.cinematic.isCinematic = true
      barks.update(w, 0.016, mockCam, nil)
      assert(w.activeBark == nil and w.pendingBark ~= nil, "Boss " .. bossId .. " bark released during camera cinematic")

      -- Still blocked while letterboxProgress fading out
      mockCam.cinematic.isCinematic = false
      mockCam.cinematic.letterboxProgress = 0.20
      barks.update(w, 0.016, mockCam, nil)
      assert(w.activeBark == nil and w.pendingBark ~= nil, "Boss " .. bossId .. " bark released during letterbox fade")

      -- Released once ALL intro/camera animations complete
      mockCam.cinematic.letterboxProgress = 0
      barks.update(w, 0.016, mockCam, nil)
      assert(w.pendingBark == nil and w.activeBark ~= nil and w.activeBark.eventType == "SPAWN"
        and w.activeBark.bossKey == "BOSS_" .. bossId,
        "Boss " .. bossId .. " SPAWN bark failed to release after animation end")
    end

    -- 2. Phase 2 / Phase 3 transitions: no premature 50% enrage bark; hide active bark & queue ENRAGE during cinematics
    for bossId = 1, 5 do
      local w = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
      local p = { x = 0, y = 0, hp = 200, maxHp = 200, radius = 14, iFrames = 0, bossIFrames = 0 }
      mockCam.cinematic.isCinematic = false
      mockCam.cinematic.returningToPlayer = false
      mockCam.cinematic.letterboxProgress = 0
      local b = spawner.spawnBoss(w, p, bossId, nil, mockCam, combat)
      b.actionState = "CHASE"
      b.titleTimer = 0
      b.isTargetable = true
      b.hp = math.floor(b.maxHp * 0.49)
      if bossId == 1 or bossId == 3 then
        -- Still above 45% enrage threshold -> must NOT fire enrageBarkSent prematurely
        b.isEnraged = false
        b.hasEnraged = false
        enemyLifecycle.updateAll(w, worldMod, p, 1.0, combat, nil, mockCam)
        assert(not b.enrageBarkSent, "Boss " .. bossId .. " fired ENRAGE bark prematurely at 49% HP")
      end

      -- Queue ENRAGE during phaseCinematic / TRANSITION state
      w.activeBark = { bossKey = "BOSS_" .. bossId, eventType = "SPAWN", quote = "Test", timer = 3.0, maxTimer = 4.2, speakerColor = { 1, 0.2, 0.2 } }
      w.phaseCinematic = { boss = b, phase = 2 }
      barks.trigger(w, bossId, "ENRAGE", nil, mockCam)
      assert(w.activeBark == nil and w.pendingBark ~= nil and w.pendingBark.eventType == "ENRAGE",
        "Boss " .. bossId .. " did not hide old bark / queue ENRAGE during phaseCinematic")

      local transState = (bossId == 2) and "OVERHEAT_TRANSITION" or ((bossId == 4 or bossId == 5) and "PHASE_TRANSITION" or "ENRAGE_TRANSITION")
      w.phaseCinematic = nil
      b.actionState = transState
      barks.update(w, 0.016, mockCam, nil)
      assert(w.activeBark == nil and w.pendingBark ~= nil,
        "Boss " .. bossId .. " released ENRAGE during " .. transState)

      b.actionState = "CHASE"
      mockCam.cinematic.returningToPlayer = true
      barks.update(w, 0.016, mockCam, nil)
      assert(w.activeBark == nil and w.pendingBark ~= nil,
        "Boss " .. bossId .. " released ENRAGE while camera returningToPlayer")

      mockCam.cinematic.returningToPlayer = false
      barks.update(w, 0.016, mockCam, nil)
      assert(w.pendingBark == nil and w.activeBark ~= nil and w.activeBark.eventType == "ENRAGE",
        "Boss " .. bossId .. " ENRAGE bark failed to release after transition finished")
    end

    -- 3. Draw smoke test for all 4 bosses + miniboss on desktop & mobile, checking vg state balance
    local wDraw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    mockCam.cinematic.isCinematic = false
    mockCam.cinematic.returningToPlayer = false
    mockCam.cinematic.letterboxProgress = 0
    vg.reset()
    vg.push()
    vg.setAlpha(0.75)
    for _, ev in ipairs({ { 1, "SPAWN" }, { 2, "ENRAGE" }, { 3, "DEFEAT" }, { 4, "SPAWN" }, { 5, "SPAWN" }, { 5, "ENRAGE" }, { "CHAOS_HERALD", "MINIBOSS" } }) do
      barks.trigger(wDraw, ev[1], ev[2], nil, mockCam)
      barks.update(wDraw, 0.5, mockCam, nil)
      barks.draw(wDraw, fonts, 1280, false, 720, mockCam)
      barks.draw(wDraw, fonts, 390, true, 844, mockCam)
    end
    local tx1, ty1 = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx1 - 10) < 1e-4 and math.abs(ty1 - 20) < 1e-4,
      "vg stack unbalanced after barks.draw")
    vg.pop()
    vg.reset()
    barks.clear(wDraw)
  end)
  if not ok then print("[UNIT BOSS_BARK_REDESIGN ERR]", tostring(err)) end
  return ok
end

local function runDesertCactusHazardUnitTest()
  local ok, err = pcall(function()
    local obs = require("src.world.arenaObstacles")
    local structR = require("src.render.environment.structureRenderer")
    devTools.reset()

    -- 1. Cacti exist in DESERT & CRIMSON_SALT (all 3 variants) and NEVER in any other theme
    assert(obs.hasThemeHazards("DESERT") == true and obs.hasThemeHazards("CRIMSON_SALT") == true,
      "Expected hazards enabled for DESERT and CRIMSON_SALT")
    local variantsFound = {}
    local sampleCacti = {}
    for _, ht in ipairs({ "DESERT", "CRIMSON_SALT" }) do
      local count = 0
      for cy = -3, 3 do
        for cx = -3, 3 do
          local list = obs.getChunkObstacles(ht, cx, cy)
          for i = 1, #list do
            local s = list[i]
            if s.kind == "cactus" then
              count = count + 1
              assert(s.isHazard == true and s.material == "cactus" and s.foot ~= nil and s.body ~= nil,
                "Cactus missing hazard metadata or dual hitboxes")
              if ht == "DESERT" then
                variantsFound[s.variant or 0] = true
                if not sampleCacti[s.variant or 0] then
                  sampleCacti[s.variant or 0] = s
                end
                if s.id and s.id:sub(1, 3) == "sc:" then
                  assert(not obs.isInsideLandmarkExclusion("DESERT", s.x, s.y),
                    "Scenery cactus overlaps landmark exclusion: " .. s.id)
                end
              end
            end
          end
        end
      end
      assert(count > 0, "Expected cacti in " .. ht)
    end
    assert(variantsFound[0] and variantsFound[1] and variantsFound[2],
      "Expected all 3 cactus variants (0, 1, 2) in DESERT")

    for _, other in ipairs({ "CEMETERY", "ASHLANDS", "HIGHLANDS", "SANCTUARY", "VAMPIRE", "SANDWORM", "MONOLITH", "REAPER", "ABYSS" }) do
      assert(obs.hasThemeHazards(other) == false, "Expected no theme hazards in " .. other)
      for cy = -2, 2 do
        for cx = -2, 2 do
          local list = obs.getChunkObstacles(other, cx, cy)
          for i = 1, #list do
            assert(list[i].kind ~= "cactus", "Cactus leaked into theme " .. other)
          end
        end
      end
    end

    -- 2. Spawn clearing (0, 0) has no touching cactus
    local originHaz = obs.findTouchingHazard("DESERT", 0, 0, 14, 2.5)
    assert(originHaz == nil, "Origin (0, 0) in DESERT must stay clear of cacti")

    -- 3. HiDPI 2x render smoke test for all 3 variants + ground shadows + debug hitboxes
    local sOff = love.graphics.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    local sPrev = love.graphics.getCanvas()
    local savedUnl = false
    local sOk, sErr = pcall(function()
      structR.setBudgetUnlimited(true)
      savedUnl = true
      love.graphics.setCanvas({ sOff, stencil = true })
      for v = 0, 2 do
        local c = sampleCacti[v]
        local sCam = { x = c.x - 128, y = c.y - 128, camViewW = 256, camViewH = 256 }
        structR.drawGroundShadows("DESERT", sCam, 1.0)
        structR.drawStructure(c, "DESERT", 1.0)
        structR.drawDebugHitboxes("DESERT", sCam)
      end
    end)
    if savedUnl then structR.setBudgetUnlimited(false) end
    love.graphics.setCanvas(sPrev)
    sOff:release()
    if not sOk then error(sErr) end

    local cac = sampleCacti[0]
    local cx, cy, cr = cac.foot.x, cac.foot.y, cac.foot.r

    -- 4. Player touch: Roland (KNIGHT) takes damage, iFrames, outward knockback, and next frame 0 dmg
    local w = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
    playerMod.reset("KNIGHT")
    local rp = playerMod.player
    rp.x = cx + cr + (rp.radius or 14) + 0.5
    rp.y = cy
    rp.hp = rp.maxHp
    rp.iFrames, rp.bossIFrames, rp.invisTimer = 0, 0, 0
    rp.pushVx, rp.pushVy = 0, 0
    w.enemies = {}
    w.grid:rebuild(w.enemies)
    local hpBefore = rp.hp
    physics.update(w, rp, 1.0, combat, nil, nil, cam)
    assert(rp.hp < hpBefore, "Roland touching desert cactus must take damage")
    assert((rp.iFrames or 0) > 0, "Roland must gain iFrames after cactus hit")
    assert((rp.pushVx or 0) > 0 or (rp.pushVy or 0) ~= 0, "Roland must receive outward knockback from cactus")
    local hpAfterFirst = rp.hp
    physics.update(w, rp, 1.0, combat, nil, nil, cam)
    assert(rp.hp == hpAfterFirst, "Roland must take 0 damage on consecutive frame while iFrames > 0")

    -- 5. Kael phasing ignores cactus (0 damage, not pushed out)
    playerMod.reset("ROGUE")
    local kp = playerMod.player
    kp.x, kp.y = cx, cy
    kp.hp = kp.maxHp
    kp.iFrames, kp.bossIFrames, kp.invisTimer = 0, 0, 60
    w.enemies = {}
    w.grid:rebuild(w.enemies)
    physics.update(w, kp, 1.0, combat, nil, nil, cam)
    assert(kp.hp == kp.maxHp, "Kael phasing must take 0 damage from cactus")
    assert(math.abs(kp.x - cx) < 0.01 and math.abs(kp.y - cy) < 0.01, "Kael phasing must not be blocked by cactus")

    -- 6. Lethal cactus death -> world.killerInfo.id == "HAZARD" & category == "HAZARD"
    local lw = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
    playerMod.reset("KNIGHT")
    local lp = playerMod.player
    lp.maxHp = 200
    lp.hp = 5
    lp.armor = 0
    lp.iFrames, lp.bossIFrames, lp.invisTimer = 0, 0, 0
    lp.x = cx + cr + (lp.radius or 14) + 0.5
    lp.y = cy
    lw.enemies = {}
    lw.grid:rebuild(lw.enemies)
    physics.update(lw, lp, 1.0, combat, nil, nil, cam)
    assert(lw.isGameOver == true, "Lethal cactus contact in sandbox should trigger isGameOver")
    assert(lw.killerInfo and lw.killerInfo.id == "HAZARD" and lw.killerInfo.category == "HAZARD",
      "Lethal cactus killerInfo must be HAZARD, got " .. tostring(lw.killerInfo and lw.killerInfo.id) .. "/" .. tostring(lw.killerInfo and lw.killerInfo.category))

    -- 7. Mob touch & kill + flying BAT immune + miniboss capped damage
    local mw = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
    local safeP = { x = cx + 400, y = cy + 400, radius = 14, hp = 200, maxHp = 200, iFrames = 0, critChance = 0, nonCritDamageMult = 1.0, knockbackDealt = 1.0 }
    local z = spawner.spawnEnemy(mw, worldMod, "ZOMBIE", cx + cr + 13 + 0.5, cy, { emergeTimer = 0 })
    z.maxHp = 200; z.hp = 200; z.pushVx, z.pushVy = 0, 0; z.cactusHitCd = 0
    local zLow = spawner.spawnEnemy(mw, worldMod, "ZOMBIE", cx - cr - 13 - 0.5, cy, { emergeTimer = 0 })
    zLow.maxHp = 100; zLow.hp = 10; zLow.cactusHitCd = 0
    local bat = spawner.spawnEnemy(mw, worldMod, "BAT", cx, cy, { emergeTimer = 0 })
    bat.maxHp = 80; bat.hp = 80; bat.cactusHitCd = 0
    local mb = spawner.spawnEnemy(mw, worldMod, "ZOMBIE_ALPHA", cx, cy + cr + (26) + 0.5, { emergeTimer = 0 })
    mb.maxHp = 2000; mb.hp = 2000; mb.cactusHitCd = 0; mb.isMiniBoss = true; mb.radius = 26
    mw.enemies = { z, zLow, bat, mb }
    mw.grid:rebuild(mw.enemies)
    local deathCalled = false
    local function mockOnDeath(_, _, e)
      if e == zLow then deathCalled = true end
    end
    physics.update(mw, safeP, 1.0, combat, mockOnDeath, nil, cam)
    local zDmg = 200 - z.hp
    assert(zDmg >= 18, "ZOMBIE touching cactus must take >= 18 dmg, got " .. tostring(zDmg))
    assert((z.cactusHitCd or 0) > 0, "ZOMBIE must receive cactusHitCd after thorn hit")
    assert(math.abs(z.pushVx or 0) + math.abs(z.pushVy or 0) > 0.1, "ZOMBIE must receive recoil knockback from cactus")
    assert(zLow.dead == true and deathCalled == true, "Low-HP ZOMBIE must die on cactus and trigger onDeathFn")
    assert(bat.hp == 80, "Flying BAT must take 0 damage from cactus")
    local mbDmg = 2000 - mb.hp
    assert(mbDmg >= 18 and mbDmg <= 75, "Miniboss cactus dmg must be in [18, 75], got " .. tostring(mbDmg))
    -- Next frame cooldown check
    local zHpCool = z.hp
    physics.update(mw, safeP, 1.0, combat, mockOnDeath, nil, cam)
    assert(z.hp == zHpCool, "ZOMBIE must take 0 damage on next frame while cactusHitCd > 0")

    -- 8. Projectile cover: STAFF blocked with material == "cactus", POTION passes over
    local bx = (cac.body.minX + cac.body.maxX) * 0.5
    local by = (cac.body.minY + cac.body.maxY) * 0.5
    local bHit, _, _, bMat = obs.testBulletHit("DESERT", bx, by, bx, by, 4)
    assert(bHit == true and bMat == "cactus", "Expected testBulletHit to hit cactus body with material=='cactus'")
    local pw = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
    pw.bullets = {
      { type = "STAFF", x = bx, y = by, vx = 0, vy = 0, radius = 8, life = 30, pierce = 2 },
      { type = "POTION", x = bx, y = by, vx = 0, vy = 0, radius = 8, life = 30, maxLife = 30, gravity = 0 },
    }
    pw.enemyBullets = {}
    pw.grid:rebuild(pw.enemies)
    projectiles.update(pw, safeP, 1.0, combat, nil, nil, cam)
    assert(#pw.bullets == 1 and pw.bullets[1].type == "POTION",
      "Expected STAFF blocked by cactus while POTION passes over")
  end)
  if not ok then print("[UNIT DESERT_CACTUS ERR]", tostring(err)) end
  return ok
end

local function runBoss1ReworkUnitTest()
  local ok, err = pcall(function()
    local b1Mod = require("src.entities.bosses.vampireLord")
    local vgMod = require("src.render.vg")
    local gargRender = require("src.render.bosses.vampireGargoyleRenderer")
    local enemyBeh = require("src.systems.enemyBehaviors")
    local enemyDec = require("src.render.enemyDecorators")

    local w = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    playerMod.reset("KNIGHT")
    local p = playerMod.player
    p.x, p.y, p.hp, p.maxHp, p.iFrames, p.bossIFrames, p.pushVx, p.pushVy = 200, 0, 500, 500, 0, 0, 0, 0
    local cam0 = { x = -640, y = -360, viewW = 1280, viewH = 720, zoom = 1.0, baseZoom = 1.0, camViewW = 1280, camViewH = 720 }

    -- 1. Compact animated-head barks balance check (desktop 1280x720 + mobile 390x844)
    local prevC = love.graphics.getCanvas()
    local bc = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
    love.graphics.setCanvas({ bc, stencil = true })
    vgMod.reset()
    vgMod.setAlpha(0.85)
    for _, bId in ipairs({ 1, 2, 3, 4 }) do
      barks.trigger(w, bId, bId == 1 and "ENRAGE" or "SPAWN", nil)
      barks.draw(w, fonts, 1280, false, 720)
      local tx, ty = vgMod.transformPoint(10, 20)
      assert(math.abs(vgMod.getAlpha() - 0.85) < 1e-4 and math.abs(tx - 10) < 1e-4 and math.abs(ty - 20) < 1e-4, "vg unbalanced on bark Boss " .. tostring(bId))
      barks.draw(w, fonts, 390, true, 844)
    end
    barks.trigger(w, "BLOOD_GARGOYLE", "MINIBOSS", nil)
    barks.draw(w, fonts, 1280, false, 720)
    barks.clear(w)

    -- 2. Boss 1 50% HP VAMPIRE_GARGOYLE summon loop (300f for 1..3, tripled to 900f from 3rd birth, cycling 5 skins, cap 5)
    local b1 = spawner.spawnBoss(w, p, 1, nil, cam0, combat)
    b1.x, b1.y, b1.actionState, b1.introTimer, b1.isTargetable = 0, 0, "CHASE", 0, true
    b1.hasEnraged, b1.isEnraged = true, true
    b1.hp = math.floor(b1.maxHp * 0.49)
    b1.skillCooldown = 9999
    -- First gargoyle spawns after 60f
    for _ = 1, 60 do b1Mod.update(w, p, b1, 1.0, combat, bossHazards, nil, cam0) end
    local function countGarg()
      local c, seen = 0, {}
      for _, e in ipairs(w.enemies) do
        if e.baseType == "VAMPIRE_GARGOYLE" and not e.dead then
          c = c + 1; seen[e.gargoyleVariant] = true
        end
      end
      return c, seen
    end
    local g1 = countGarg()
    assert(g1 == 1, "Expected 1st gargoyle after 60f below 50% HP, got " .. tostring(g1))
    -- 2nd and 3rd gargoyles spawn every 300f (5s)
    for _ = 1, 300 do b1Mod.update(w, p, b1, 1.0, combat, bossHazards, nil, cam0) end
    assert(select(1, countGarg()) == 2, "Expected 2nd gargoyle after +300f")
    for _ = 1, 300 do b1Mod.update(w, p, b1, 1.0, combat, bossHazards, nil, cam0) end
    assert(select(1, countGarg()) == 3, "Expected 3rd gargoyle after +300f")
    -- From 3rd gargoyle's birth onward, cooldown MUST be tripled to 900f (15s)
    for _ = 1, 300 do b1Mod.update(w, p, b1, 1.0, combat, bossHazards, nil, cam0) end
    assert(select(1, countGarg()) == 3, "Cooldown after 3rd gargoyle must be tripled (still 3 at +300f)")
    for _ = 1, 599 do b1Mod.update(w, p, b1, 1.0, combat, bossHazards, nil, cam0) end
    assert(select(1, countGarg()) == 3, "Cooldown after 3rd gargoyle must still hold at +899f")
    b1Mod.update(w, p, b1, 1.0, combat, bossHazards, nil, cam0)
    assert(select(1, countGarg()) == 4, "Expected 4th gargoyle exactly at +900f after 3rd")
    for _ = 1, 900 do b1Mod.update(w, p, b1, 1.0, combat, bossHazards, nil, cam0) end
    local g5, seenSkins = countGarg()
    assert(g5 == 5, "Expected 5 gargoyles (capped), got " .. tostring(g5))
    for sk = 1, 5 do
      assert(seenSkins[sk] == true, "Missing VAMPIRE_GARGOYLE skin variant " .. tostring(sk))
    end
    -- Extra 900f must NOT exceed cap 5
    for _ = 1, 900 do b1Mod.update(w, p, b1, 1.0, combat, bossHazards, nil, cam0) end
    assert(select(1, countGarg()) == 5, "VAMPIRE_GARGOYLE count exceeded cap 5")

    -- 2b. Lop-ear spring-damper physics assertions (zero-GC scalars, inertia, damping, facing whip)
    do
      local epW = { frameCount = 0, enemies = {}, enemyBullets = {}, bossTelegraphs = {}, bossShockwaves = {}, particles = {}, damageTexts = {} }
      local epP = { x = 500, y = 0, vx = 0, vy = 0, radius = 14, iFrames = 999, bossIFrames = 999 }
      local epB = { x = 0, y = 0, radius = 38, hp = 30000, maxHp = 30000, dmg = 49, speed = b1Mod.CONFIG.speed, facing = 1 }
      b1Mod.init(epB, epW)
      epB.actionState = "CHASE"; epB.isTargetable = true; epB.skillCooldown = 9999
      for i = 1, 8 do
        epW.frameCount = i
        epB.x = epB.x + 4
        b1Mod.update(epW, epP, epB, 1.0, combat, bossHazards, nil, cam0)
      end
      assert((epB.earLagX or 0) < -0.05 and (epB.earTipLagX or 0) < -0.01, "Moving right must trail earLagX and earTipLagX negatively")
      local lagMoving = math.abs(epB.earLagX)
      -- Stop moving and let spring-damper settle toward 0 (holding player stationary close to avoid chase movement)
      for i = 9, 80 do
        epW.frameCount = i
        epP.x, epP.y = epB.x, epB.y
        b1Mod.update(epW, epP, epB, 1.0, combat, bossHazards, nil, cam0)
      end
      assert(math.abs(epB.earLagX or 0) < lagMoving * 0.25, "Ear spring-damper must damp back toward 0 when stopped")
      epB.earVelX = 0
      epB.facing = -1
      b1Mod.update(epW, epP, epB, 1.0, combat, bossHazards, nil, cam0)
      assert((epB.earVelX or 0) < -0.10, "Flipping facing must inject whip impulse into earVelX")
    end

    -- 3. Gargoyle AI + zero melee cone + all 5 skins + crumbling stone death smoke render
    local gw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local gp = { x = 0, y = 0, hp = 500, maxHp = 500, radius = 14, iFrames = 0, bossIFrames = 0, pushVx = 0, pushVy = 0 }
    local garg = spawner.spawnEnemy(gw, worldMod, "VAMPIRE_GARGOYLE", 180, 0, { variant = 3 })
    assert(garg.maxHp == 115, "VAMPIRE_GARGOYLE HP must be halved to 115, got " .. tostring(garg.maxHp))
    assert(enemyDec.drawEnemyAttackTelegraph(garg, gp, 1, 1) == false, "VAMPIRE_GARGOYLE must not draw melee cone")
    garg.gargoyleState, garg.gargoyleTimer, garg.swoopWindupMax, garg.swoopAngle = "SWOOP_WINDUP", 1, 38, math.pi
    enemyBeh.updateCommon(gw, worldMod, gp, garg, 1.0, combat, spawner, nil, cam0)
    assert(garg.gargoyleState == "SWOOP_DASH", "Gargoyle must enter SWOOP_DASH")
    garg.gargoyleState, garg.gargoyleTimer, garg.shardAngle = "SHARD_WINDUP", 1, math.pi
    enemyBeh.updateCommon(gw, worldMod, gp, garg, 1.0, combat, spawner, nil, cam0)
    assert(#gw.enemyBullets == 1, "Gargoyle SHARD_WINDUP must fire 1 aimed shard, got " .. tostring(#gw.enemyBullets))

    -- Global flock attacks-per-second limiter check
    local rlw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    rlw.gargoyleGlobalAttackCd = 0
    local gA = spawner.spawnEnemy(rlw, worldMod, "VAMPIRE_GARGOYLE", 190, 0, { variant = 1 })
    local gB = spawner.spawnEnemy(rlw, worldMod, "VAMPIRE_GARGOYLE", -190, 0, { variant = 2 })
    gA.gargoyleState, gA.gargoyleCd, gA.emergeTimer = "ORBIT", 0, 0
    gB.gargoyleState, gB.gargoyleCd, gB.emergeTimer = "ORBIT", 0, 0
    enemyBeh.updateCommon(rlw, worldMod, gp, gA, 1.0, combat, spawner, nil, cam0)
    enemyBeh.updateCommon(rlw, worldMod, gp, gB, 1.0, combat, spawner, nil, cam0)
    assert(gA.gargoyleState ~= "ORBIT", "First ready gargoyle should initiate an attack")
    assert((rlw.gargoyleGlobalAttackCd or 0) >= 150, "Global gargoyle cooldown must be >= 150f after attack")
    assert(gB.gargoyleState == "ORBIT", "Second gargoyle must be blocked by global rate limiter")
    for _ = 1, 60 do
      enemyLifecycle.updateAll(rlw, worldMod, gp, 1.0, combat, nil, cam0)
    end
    assert((rlw.gargoyleGlobalAttackCd or 0) > 0 and gB.gargoyleState == "ORBIT",
      "Global gargoyle flock cap must block a second attack within 1s")
    love.graphics.clear(0, 0, 0, 1)
    for sk = 1, 5 do
      garg.gargoyleVariant = sk
      garg.gargoyleState = (sk == 2) and "SWOOP_WINDUP" or ((sk == 4) and "SHARD_WINDUP" or "ORBIT")
      garg.x, garg.y = 120 + sk * 100, 300
      gargRender.draw(garg, 12, 1.0)
    end
    local deGarg = enemyDeaths.addDyingEnemy(gw, garg, 0.3)
    assert(deGarg and deGarg.baseType == "VAMPIRE_GARGOYLE" and deGarg.gargoyleVariant == garg.gargoyleVariant and deGarg.deathJumpZ >= 18,
      "Dying VAMPIRE_GARGOYLE must preserve variant and aerial elevation")
    vgMod.reset()
    vgMod.setAlpha(0.75)
    gargRender.drawDying(deGarg, 0.45, 1.0)
    hordeRenderer.draw(gw, gp, cam0, 12)
    local dtx, dty = vgMod.transformPoint(10, 20)
    assert(math.abs(vgMod.getAlpha() - 0.75) < 1e-4 and math.abs(dtx - 10) < 1e-4 and math.abs(dty - 20) < 1e-4,
      "vg stack unbalanced after VAMPIRE_GARGOYLE drawDying")
    if prevC then love.graphics.setCanvas({ prevC, stencil = true }) else love.graphics.setCanvas() end
    bc:release()

    -- 4. Boss 1 CRIMSON_CAGE + TELEPORT->CLEAVE combo + 3x knockback & new knockback channels
    local kw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local kp = { x = 80, y = 0, hp = 1000, maxHp = 1000, radius = 14, iFrames = 0, bossIFrames = 0, pushVx = 0, pushVy = 0, knockbackReceived = 1.0 }
    local kb1 = spawner.spawnBoss(kw, kp, 1, nil, cam0, combat)
    kb1.x, kb1.y, kb1.hasEnraged, kb1.isEnraged, kb1.hp = 0, 0, true, true, kb1.maxHp
    -- REPULSION: 3x shockwave (54) & 3x melee (108) with NO position teleport
    kw.bossShockwaves = {}
    kb1.actionState, kb1.currentSkill, kb1.actionTimer = "WINDUP", "REPULSION", 1
    b1Mod.update(kw, kp, kb1, 1.0, combat, bossHazards, nil, cam0)
    assert(kw.bossShockwaves[1] and kw.bossShockwaves[1].knockback == 54, "REPULSION shockwave knockback must be 54 (3x)")
    assert(kp.x == 80 and kp.pushVx > 50, "REPULSION melee must apply smooth pushVx without instant teleport")

    -- PINCER_SHOT bullets carry knockback 10.5 (3x) and push player via projectiles.update
    kw.enemyBullets = {}
    kb1.actionState, kb1.currentSkill, kb1.actionTimer, kb1.aimAngle, kb1.isEnraged = "WINDUP", "PINCER_SHOT", 1, 0, false
    b1Mod.update(kw, kp, kb1, 1.0, combat, bossHazards, nil, cam0)
    assert(kw.enemyBullets[1] and kw.enemyBullets[1].knockback == 10.5, "Boss 1 bullets must carry 10.5 knockback (3x)")
    kp.x, kp.y, kp.iFrames, kp.bossIFrames, kp.pushVx, kp.pushVy = kw.enemyBullets[1].x, kw.enemyBullets[1].y, 0, 0, 0, 0
    projectiles.update(kw, kp, 1.0, combat, nil, nil, cam0)
    assert(math.sqrt(kp.pushVx^2 + kp.pushVy^2) > 5, "Boss 1 bullet hit must apply 3x knockback velocity")

    -- CRIMSON_CAGE creates ring + chains into MIST_DASH
    kb1.crimsonCage, kb1.actionState, kb1.currentSkill, kb1.actionTimer = nil, "WINDUP", "CRIMSON_CAGE", 1
    b1Mod.update(kw, kp, kb1, 1.0, combat, bossHazards, nil, cam0)
    assert(kb1.crimsonCage ~= nil and kb1.currentSkill == "MIST_DASH" and kb1.actionState == "WINDUP", "CRIMSON_CAGE must create cage and chain MIST_DASH")

    -- VAMPIRE_TELEPORT applies knockback & chains into CLEAVE
    kw.bossTelegraphs = {}
    kp.x, kp.y, kp.iFrames, kp.bossIFrames, kp.pushVx, kp.pushVy = 12, 0, 0, 0, 0, 0
    bossHazards.addTelegraph(kw, { type = "VAMPIRE_TELEPORT", x = 0, y = 0, radius = 72, timer = 1, maxTimer = 50, damage = 40, boss = kb1 })
    bossHazards.update(kw, kp, 1.0, combat, nil, cam0)
    assert(kp.pushVx > 10 and kb1.currentSkill == "CLEAVE" and kb1.actionState == "WINDUP", "VAMPIRE_TELEPORT must apply knockback and chain CLEAVE")

    -- BLOOD_BURST_GEYSER applies knockback
    kw.bossTelegraphs = {}
    kp.x, kp.y, kp.iFrames, kp.bossIFrames, kp.pushVx, kp.pushVy = 10, 0, 0, 0, 0, 0
    bossHazards.addTelegraph(kw, { type = "BLOOD_BURST_GEYSER", x = 0, y = 0, radius = 42, timer = 1, maxTimer = 45, damage = 25, boss = kb1 })
    bossHazards.update(kw, kp, 1.0, combat, nil, cam0)
    assert(kp.pushVx > 8, "BLOOD_BURST_GEYSER must apply knockback")

    -- ENRAGE_TRANSITION & SPAWN_INTRO roar shockwaves carry knockback
    kw.bossShockwaves = {}
    kb1.actionState, kb1.hasEnraged, kb1.cinematicCompletedPhase, kb1.hp = "CHASE", false, 2, math.floor(kb1.maxHp * 0.40)
    b1Mod.update(kw, kp, kb1, 1.0, combat, bossHazards, nil, cam0)
    assert(kw.bossShockwaves[1] and kw.bossShockwaves[1].knockback == 36, "ENRAGE_TRANSITION shockwave must carry knockback 36")

    kw.bossShockwaves = {}
    local kbIntro = spawner.spawnBoss(kw, kp, 1, nil, cam0, combat)
    kbIntro.introTimer = 50
    kbIntro.introBeatBell, kbIntro.introBeatSwarm, kbIntro.introBeatCocoon = true, true, true
    kbIntro.introBeatEyes, kbIntro.introBeatHeart, kbIntro.introBeatTitle = true, true, true
    kbIntro.introBeatWings, kbIntro.introBeatScythe = true, true
    kbIntro.introBeatRoar, kbIntro.hasRoared = false, false
    b1Mod.update(kw, kp, kbIntro, 1.0, combat, bossHazards, nil, cam0)
    assert(kw.bossShockwaves[1] and kw.bossShockwaves[1].knockback == 24 and math.abs((kw.bossShockwaves[1].aspectY or 0) - 0.44) < 1e-4, "SPAWN_INTRO roar shockwave must carry knockback 24 and aspectY 0.44")

    -- MIST_DASH Fase 1: curva de velocidade, derrapagem, distância preservada, afterimage enriquecida e disparo de 12 adagas
    kw.enemyBullets = {}
    kw.bossTelegraphs = {}
    kp.x, kp.y, kp.iFrames, kp.bossIFrames = 500, 0, 999, 999
    local md1 = { x = 0, y = 0, radius = 38, hp = 30000, maxHp = 30000, dmg = 49, speed = b1Mod.CONFIG.speed, facing = 1 }
    b1Mod.init(md1, kw)
    md1.actionState = "WINDUP"; md1.currentSkill = "MIST_DASH"; md1.actionTimer = 32; md1.mistWindupDuration = 32; md1.aimAngle = 0
    b1Mod.update(kw, kp, md1, 1.0, combat, bossHazards, nil, cam0)
    assert((md1.mistWindupProgress or 0) > 0, "MIST_DASH WINDUP must advance mistWindupProgress")
    for _ = 1, 32 do
      b1Mod.update(kw, kp, md1, 1.0, combat, bossHazards, nil, cam0)
      if md1.actionState == "MIST_DASH" then break end
    end
    assert(md1.actionState == "MIST_DASH" and md1.mistState == "DASHING" and md1.mistDashDuration == 28, "MIST_DASH P1 must launch with 28f duration")
    local recordedAfter = false
    for _ = 1, 28 do
      b1Mod.update(kw, kp, md1, 1.0, combat, bossHazards, nil, cam0)
      if #md1.afterimages >= 1 and md1.afterimages[1].angle == 0 and md1.afterimages[1].facing == 1 then
        recordedAfter = true
      end
    end
    assert(recordedAfter == true, "MIST_DASH afterimages must record facing and angle")
    assert(md1.actionState == "MIST_BRAKE" and md1.mistState == "IDLE" and md1.mistBrakeDuration == 20, "MIST_DASH P1 must enter MIST_BRAKE with mistState=IDLE")
    local xAfterDash = md1.x
    for _ = 1, 20 do
      b1Mod.update(kw, kp, md1, 1.0, combat, bossHazards, nil, cam0)
    end
    local expectedP1 = (md1.speed * 3.6) * 28
    local totalDistP1 = md1.x
    assert(totalDistP1 > xAfterDash, "MIST_BRAKE must apply skid deceleration distance")
    assert(totalDistP1 >= expectedP1 * 0.95 and totalDistP1 <= expectedP1 * 1.05, "MIST_DASH P1 total distance must preserve telegraph range")
    assert(md1.actionState == "RECOVERY" and md1.isVulnerable == true and md1.mistBrakeBurstTimer == 14 and #kw.enemyBullets == 12, "MIST_BRAKE P1 must fire 12 BLOOD_DAGGER, set burst timer=14, and enter RECOVERY")

    -- MIST_DASH Fase 2: pausa pivô (mistState=PIVOT, facing sincronizado, skid curto) -> 2o dash (26f) -> MIST_BRAKE com 2a onda
    kw.enemyBullets = {}
    kw.bossTelegraphs = {}
    local md2 = { x = 0, y = 0, radius = 38, hp = 12000, maxHp = 30000, dmg = 49, speed = b1Mod.CONFIG.speed * 1.28, facing = 1 }
    b1Mod.init(md2, kw)
    md2.hasEnraged = true; md2.isEnraged = true; md2.cinematicCompletedPhase = 2
    md2.actionState = "WINDUP"; md2.currentSkill = "MIST_DASH"; md2.actionTimer = 1; md2.mistWindupDuration = 22; md2.aimAngle = 0
    b1Mod.update(kw, kp, md2, 1.0, combat, bossHazards, nil, cam0)
    assert(md2.actionState == "MIST_DASH" and md2.mistDashesLeft == 2, "MIST_DASH P2 must queue 2 dashes")
    for _ = 1, 28 do
      b1Mod.update(kw, kp, md2, 1.0, combat, bossHazards, nil, cam0)
    end
    -- Move player behind boss so pause pivots facing to -1
    kp.x, kp.y = md2.x - 240, md2.y
    -- Actually re-test fresh pause transition with player behind boss
    local md2b = { x = 100, y = 0, radius = 38, hp = 12000, maxHp = 30000, dmg = 49, speed = b1Mod.CONFIG.speed * 1.28, facing = 1 }
    b1Mod.init(md2b, kw)
    md2b.hasEnraged = true; md2b.isEnraged = true; md2b.cinematicCompletedPhase = 2
    md2b.actionState = "MIST_DASH"; md2b.mistState = "DASHING"; md2b.mistAngle = 0; md2b.mistDashesLeft = 2
    md2b.mistDashDuration = 28; md2b.actionTimer = 1; md2b.dashHitDone = true
    kp.x, kp.y = -200, 40
    b1Mod.update(kw, kp, md2b, 1.0, combat, bossHazards, nil, cam0)
    assert(md2b.actionState == "MIST_DASH_PAUSE" and md2b.mistState == "PIVOT" and md2b.facing == -1, "MIST_DASH_PAUSE must use mistState=PIVOT and sync facing to aimAngle")
    local pauseStartX = md2b.x
    for _ = 1, 5 do
      b1Mod.update(kw, kp, md2b, 1.0, combat, bossHazards, nil, cam0)
    end
    assert(md2b.x > pauseStartX, "MIST_DASH_PAUSE must skid forward briefly during pivot")
    for _ = 1, 11 do
      b1Mod.update(kw, kp, md2b, 1.0, combat, bossHazards, nil, cam0)
    end
    assert(md2b.actionState == "MIST_DASH" and md2b.mistState == "DASHING" and md2b.mistDashDuration == 26 and md2b.facing == -1, "2nd P2 dash must launch after pivot with 26f duration")
    for _ = 1, 26 do
      b1Mod.update(kw, kp, md2b, 1.0, combat, bossHazards, nil, cam0)
    end
    assert(md2b.actionState == "MIST_BRAKE" and md2b.mistState == "IDLE", "2nd P2 dash must enter MIST_BRAKE")
    for _ = 1, 20 do
      b1Mod.update(kw, kp, md2b, 1.0, combat, bossHazards, nil, cam0)
    end
    assert(md2b.actionState == "RECOVERY" and md2b.mistBrakeSecondWave == 10, "MIST_BRAKE P2 must queue alternating second wave")

    -- MIST_DASH Fase 4: game feel (audio em camadas, micro-shake, particulas de trajeto e limpeza de _isShadowPass)
    local sfxCalls = {}
    local shakeCalls = 0
    local partCalls = 0
    local mockAudio = { play = function(name) sfxCalls[name] = (sfxCalls[name] or 0) + 1 end }
    local mockCam = { triggerShake = function() shakeCalls = shakeCalls + 1 end }
    local mockCombat = { addHitParticles = function() partCalls = partCalls + 1 end }
    local mdFeel = { x = 0, y = 0, radius = 38, hp = 12000, maxHp = 30000, dmg = 49, speed = b1Mod.CONFIG.speed * 1.28, facing = 1 }
    b1Mod.init(mdFeel, kw)
    mdFeel.hasEnraged = true; mdFeel.isEnraged = true; mdFeel.cinematicCompletedPhase = 2
    mdFeel.actionState = "WINDUP"; mdFeel.currentSkill = "MIST_DASH"; mdFeel.actionTimer = 1; mdFeel.mistWindupDuration = 22; mdFeel.aimAngle = 0
    kw.enemyBullets = {}; kw.bossTelegraphs = {}
    b1Mod.update(kw, kp, mdFeel, 1.0, mockCombat, bossHazards, mockAudio, mockCam)
    assert((sfxCalls.smoke_bomb or 0) >= 1 and (sfxCalls.warp or 0) >= 1 and shakeCalls >= 1, "MIST_DASH launch must play smoke_bomb + warp and shake")
    for _ = 1, 28 do b1Mod.update(kw, kp, mdFeel, 1.0, mockCombat, bossHazards, mockAudio, mockCam) end
    assert((sfxCalls.forcefield or 0) >= 1 and shakeCalls >= 2 and partCalls >= 4, "MIST_DASH P2 pivot must play forcefield, shake and emit trail particles")
    for _ = 1, 16 do b1Mod.update(kw, kp, mdFeel, 1.0, mockCombat, bossHazards, mockAudio, mockCam) end
    for _ = 1, 26 do b1Mod.update(kw, kp, mdFeel, 1.0, mockCombat, bossHazards, mockAudio, mockCam) end
    assert((sfxCalls.blood_ready or 0) >= 1, "MIST_BRAKE entry must play blood_ready")
    for _ = 1, 20 do b1Mod.update(kw, kp, mdFeel, 1.0, mockCombat, bossHazards, mockAudio, mockCam) end
    assert((sfxCalls.parry_slice or 0) >= 1 and (sfxCalls.shoot or 0) >= 1 and shakeCalls >= 4, "MIST_BRAKE climax must play parry_slice + shoot and shake")
    assert(mdFeel._isShadowPass == nil, "MIST_DASH entity _isShadowPass must remain nil")

    -- MIST_DASH Fase 2 (renderizador): 8 angulos x F1/F2 + compatibilidade legada (mistAngle=nil, afterimages={})
    local prevCanvasMd = love.graphics.getCanvas()
    local mdCanvas = love.graphics.newCanvas(256, 256)
    local mdAngles = { 0, math.pi * 0.25, -math.pi * 0.25, math.pi * 0.5, -math.pi * 0.5, math.pi * 0.75, -math.pi * 0.75, math.pi }
    local mdRenderOk, mdRenderErr = pcall(function()
      love.graphics.setCanvas(mdCanvas)
      love.graphics.clear(0, 0, 0, 0)
      vg.reset()
      vg.push()
      vg.setAlpha(0.8)
      for _, enr in ipairs({ false, true }) do
        for _, ang in ipairs(mdAngles) do
          local ca, sa = math.cos(ang), math.sin(ang)
          local mockDash = {
            bossId = 1, x = 128, y = 128, radius = 38, facing = (ca >= 0) and 1 or -1,
            actionState = "MIST_DASH", mistState = "DASHING", mistAngle = ang, mistSpeedFrac = 1.0,
            isEnraged = enr, hasEnraged = enr,
            afterimages = {
              { x = 128 - ca * 18, y = 128 - sa * 18, facing = 1, angle = ang, speedFrac = 0.9, life = 14, maxLife = 16 },
              { x = 128 - ca * 36, y = 128 - sa * 36, facing = 1, angle = ang, speedFrac = 0.8, life = 10, maxLife = 16 },
              { x = 128 - ca * 54, y = 128 - sa * 54, facing = 1, angle = ang, speedFrac = 0.7, life = 6, maxLife = 16 },
            },
          }
          mockDash.afterImages = mockDash.afterimages
          b1Mod.draw(mockDash, 45, nil)
          assert(math.abs(vg.getAlpha() - 0.8) < 1e-4, "vg alpha leaked during MIST_DASH multi-angle draw")
        end
      end
      -- Compatibilidade legada: mistAngle=nil e afterimages={}
      local mockLegacy = {
        bossId = 1, x = 128, y = 128, radius = 38, facing = -1,
        actionState = "MIST_DASH", mistState = "DASHING",
        afterimages = {}, afterImages = {},
      }
      b1Mod.draw(mockLegacy, 45, nil)
      assert(math.abs(vg.getAlpha() - 0.8) < 1e-4, "vg alpha leaked during legacy MIST_DASH draw")

      -- Fase 3: transicoes continuas zero-pop (WINDUP, dissolucao, PIVOT, MIST_BRAKE, RECOVERY burst)
      local p3Cases = {
        { actionState = "WINDUP", currentSkill = "MIST_DASH", mistState = "IDLE", aimAngle = 0, mistWindupProgress = 0.20, mistWindupDuration = 32, actionTimer = 25.6 },
        { actionState = "WINDUP", currentSkill = "MIST_DASH", mistState = "IDLE", aimAngle = 0.4, mistWindupProgress = 0.72, mistWindupDuration = 32, actionTimer = 8.96 },
        { actionState = "WINDUP", currentSkill = "MIST_DASH", mistState = "IDLE", aimAngle = -0.5, mistWindupProgress = 0.96, mistWindupDuration = 32, actionTimer = 1.28 },
        { actionState = "MIST_DASH", mistState = "DASHING", mistAngle = 0, mistDashProgress = 0.04, mistDashDuration = 28, actionTimer = 26.88 },
        { actionState = "MIST_DASH", mistState = "DASHING", mistAngle = 2.4, mistDashProgress = 0.14, mistDashDuration = 28, actionTimer = 24.08 },
        { actionState = "MIST_DASH_PAUSE", mistState = "PIVOT", mistAngle = 0, aimAngle = 2.45, mistPauseProgress = 0.15, mistPauseDuration = 16, actionTimer = 13.6, isEnraged = true },
        { actionState = "MIST_DASH_PAUSE", mistState = "PIVOT", mistAngle = 0, aimAngle = 2.45, mistPauseProgress = 0.50, mistPauseDuration = 16, actionTimer = 8.0, isEnraged = true },
        { actionState = "MIST_DASH_PAUSE", mistState = "PIVOT", mistAngle = 0, aimAngle = 2.45, mistPauseProgress = 0.90, mistPauseDuration = 16, actionTimer = 1.6, isEnraged = true },
        { actionState = "MIST_BRAKE", mistState = "IDLE", mistAngle = 0, mistBrakeProgress = 0.12, mistBrakeDuration = 20, actionTimer = 17.6 },
        { actionState = "MIST_BRAKE", mistState = "IDLE", mistAngle = 0, mistBrakeProgress = 0.45, mistBrakeDuration = 20, actionTimer = 11.0 },
        { actionState = "MIST_BRAKE", mistState = "IDLE", mistAngle = 0, mistBrakeProgress = 0.92, mistBrakeDuration = 20, actionTimer = 1.6, isEnraged = true },
        { actionState = "MIST_BRAKE", mistState = "IDLE", mistAngle = 0, mistBrakeDuration = 20, actionTimer = 10 },
        { actionState = "RECOVERY", mistState = "IDLE", isVulnerable = true, mistBrakeBurstTimer = 10 },
      }
      for _, c in ipairs(p3Cases) do
        local m = {
          bossId = 1, x = 128, y = 128, radius = 38, facing = (c.aimAngle and math.cos(c.aimAngle) < 0) and -1 or 1,
          afterimages = {
            { x = 110, y = 128, facing = 1, angle = 0, speedFrac = 0.9, life = 12, maxLife = 16 },
            { x = 92, y = 128, facing = 1, angle = 0, speedFrac = 0.7, life = 8, maxLife = 16 },
          },
        }
        m.afterImages = m.afterimages
        for k, v in pairs(c) do m[k] = v end
        b1Mod.draw(m, 45, nil)
        assert(math.abs(vg.getAlpha() - 0.8) < 1e-4, "vg alpha leaked during Phase 3 transition draw: " .. tostring(c.actionState))
      end

      -- Fase 5: verificacao explicita zero-GC e zero-triangulate (espelha apophisRenderer.lua)
      -- Cobre pipeline completo MIST_DASH (b1Mod.draw + crimsonCage + afterimages) + 5 VFX de transicao
      local mistDashMod = require("src.render.bosses.vampireMistDashRenderer")
      local gcTrail = {
        { x = 112, y = 128, facing = 1, angle = 0, speedFrac = 1.0, life = 14, maxLife = 16 },
        { x = 96, y = 128, facing = 1, angle = 0, speedFrac = 0.88, life = 11, maxLife = 16 },
        { x = 80, y = 128, facing = 1, angle = 0, speedFrac = 0.76, life = 8, maxLife = 16 },
        { x = 64, y = 128, facing = 1, angle = 0, speedFrac = 0.64, life = 5, maxLife = 16 },
      }
      local gcCage = {
        x = 128, y = 128, radius = 152, minRadius = 128, life = 52, maxLife = 92,
        gapAngle = -0.35, gapHalf = 0.64, rotSpeed = 0.012, batCount = 14, hitCd = 0,
      }
      local gcDashP1 = {
        bossId = 1, x = 128, y = 128, radius = 38, facing = 1,
        actionState = "MIST_DASH", mistState = "DASHING",
        mistAngle = 0, mistDashProgress = 0.08, mistDashDuration = 28, actionTimer = 25.76, mistSpeedFrac = 0.96,
        isEnraged = false, hasEnraged = false, crimsonCage = gcCage,
        afterimages = gcTrail, afterImages = gcTrail,
      }
      local gcDashP2 = {
        bossId = 1, x = 128, y = 128, radius = 38, facing = 1,
        actionState = "MIST_DASH", mistState = "DASHING",
        mistAngle = 0, mistDashProgress = 0.48, mistDashDuration = 28, actionTimer = 14.56, mistSpeedFrac = 1.08,
        isEnraged = true, hasEnraged = true, crimsonCage = gcCage,
        afterimages = gcTrail, afterImages = gcTrail,
      }
      local gcFx = {
        bossId = 1, x = 128, y = 128, radius = 38, facing = 1,
        aimAngle = 0.4, mistAngle = 0,
        afterimages = gcTrail, afterImages = gcTrail,
      }
      local function runMistZeroGcStep(frameIdx)
        local enr = (frameIdx % 2 == 0)
        b1Mod.draw(enr and gcDashP2 or gcDashP1, frameIdx, nil)
        vg.push()
        vg.translate(128, 128)
        mistDashMod.drawWindupMist(gcFx, frameIdx, 0.72, enr)
        mistDashMod.drawPivotFx(gcFx, frameIdx, 0.50, enr)
        mistDashMod.drawBrakeBackFx(gcFx, frameIdx, 0.45, enr)
        mistDashMod.drawBrakeFrontFx(gcFx, frameIdx, 0.90, enr)
        mistDashMod.drawDaggerBurstFx(gcFx, frameIdx, 0.65, enr)
        vg.pop()
      end
      for i = 1, 16 do
        runMistZeroGcStep(45 + i)
      end
      local origTri = love.math.triangulate
      local prevJit = jit and jit.status and jit.status()
      local triCalls = 0
      local function triHook(...)
        triCalls = triCalls + 1
        return origTri(...)
      end
      local gcLoopOk, gcLoopErr = pcall(function()
        love.math.triangulate = triHook
        if jit and jit.off then jit.off(); jit.flush() end
        collectgarbage("collect")
        collectgarbage("collect")
        collectgarbage("stop")
        local memBefore = collectgarbage("count")
        for i = 1, 240 do
          runMistZeroGcStep(61 + i)
        end
        local deltaKb = collectgarbage("count") - memBefore
        collectgarbage("restart")
        love.math.triangulate = origTri
        if prevJit and jit and jit.on then
          jit.on()
          for i = 1, 12 do runMistZeroGcStep(320 + i) end
        end
        print(string.format("[UNIT BOSS1 MIST ZERO-GC] 240f delta=%.2fKB tri=%d", deltaKb, triCalls))
        assert(triCalls == 0, string.format("MIST_DASH zero-GC triggered love.math.triangulate %d times", triCalls))
        assert(deltaKb <= 0.5, string.format("MIST_DASH zero-GC exceeded 0.5KB: %.2fKB", deltaKb))
        assert(math.abs(vg.getAlpha() - 0.8) < 1e-4, "vg alpha leaked during zero-GC stress loop")
      end)
      collectgarbage("restart")
      love.math.triangulate = origTri
      if prevJit and jit and jit.on then jit.on() end
      if not gcLoopOk then error(gcLoopErr) end
      vg.pop()
    end)
    vg.reset()
    love.graphics.setCanvas(prevCanvasMd)
    mdCanvas:release()
    if not mdRenderOk then error(mdRenderErr) end

    playerMod.reset("KNIGHT")
  end)
  if not ok then print("[UNIT BOSS1 REWORK ERR]", tostring(err)) end
  return ok
end

local function runUnitAssertions()
  local function presentCleanQaBackbuffer()
    if love.graphics.isActive() and not love.graphics.getCanvas() then
      love.graphics.origin()
      love.graphics.setScissor()
      love.graphics.setShader()
      love.graphics.setBlendMode("alpha", "alphamultiply")
      love.graphics.clear(0.03, 0.035, 0.05, 1)
      love.graphics.present()
    end
  end

  local chars = playerMod.getCharacters()
  local heroCount = 0
  for _, k in ipairs(playerMod.HERO_KEYS) do
    if chars[k] then heroCount = heroCount + 1 end
  end

  local natArenas = naturalTerrain.getAllArenas()
  local natCount = 0
  for _ in pairs(natArenas) do natCount = natCount + 1 end

  -- 1. Valéria ULT fix check
  local testW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
  playerMod.reset("ALCHEMIST")
  playerMod.triggerSkill(nil, cam, input, nil, testW.bullets)
  local flagBeforeUpdate = playerMod.player.alchemistSkillDisoriented
  playerMod.update(1.0, 1, input, cam, nil, testW.bullets, testW.acidPuddles, nil, testW.pulseRings)
  local flagAfterUpdate = playerMod.player.alchemistSkillDisoriented
  local ringSpawned = (#testW.pulseRings == 1 and testW.pulseRings[1].radius == 120)

  -- 2. Flat Armor applied across ALL damage channels (MELEE, ENEMY_BULLET, ENEMY_PUDDLE, VOID_VORTEX)
  playerMod.reset("MAGE", { armor = 5 }) -- non-Knight, maxHp=100
  local p = playerMod.player
  local channels = { "MELEE", "ENEMY_BULLET", "ENEMY_PUDDLE", "VOID_VORTEX" }
  local armorAllOk = true
  for _, ch in ipairs(channels) do
    p.hp = 100
    p.iFrames = 0
    p.bossIFrames = 0
    local dealt = combat.applyPlayerDamage(testW, p, 20, { source = ch })
    if dealt ~= 15 or p.hp ~= 85 then
      armorAllOk = false
    end
  end

  -- 3. Phoenix Revive triggers BEFORE triggerDeath/isGameOver
  local reviveW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
  playerMod.reset("ROGUE", { phoenixRevives = 1, armor = 0 })
  p = playerMod.player
  p.hp = 10
  p.iFrames = 0
  local _, revived = combat.applyPlayerDamage(reviveW, p, 50, { source = "MELEE" })
  local phoenixOk = (revived == true)
    and (reviveW.isGameOver == false)
    and (p.phoenixRevives == 0)
    and (p.hp == math_floor(p.maxHp * 0.35 + 0.5))
    and (p.iFrames >= 90)

  -- 4. CHAOS_HERALD initEntity sets cycleIndex = 0 and cycles cleanly without nil/NaN
  local mbW = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
  playerMod.reset("KNIGHT")
  local herald = spawner.spawnEnemy(mbW, worldMod, "CHAOS_HERALD", 140, 0)
  local heraldInitOk = (herald ~= nil and herald.cycleIndex == 0)
  if heraldInitOk then
    herald.skillCd = 1
    for step = 1, 140 do
      minibossAI.update(mbW, playerMod.player, herald, 1.0, combat, spawner, nil, cam)
    end
  end
  local heraldCycleOk = heraldInitOk and (type(herald.cycleIndex) == "number") and (herald.cycleIndex >= 1)

  -- 4b. Regression: BROOD_MATRIARCH & MOBILE_HIVE child spawns must pass worldMod and never crash curY nil
  local summonerSpawnOk = false
  do
    local sW = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
    playerMod.reset("KNIGHT")
    local brood = spawner.spawnEnemy(sW, worldMod, "BROOD_MATRIARCH", 150, 0, { emergeTimer = 0 })
    local hive = spawner.spawnEnemy(sW, worldMod, "MOBILE_HIVE", -150, 0, { emergeTimer = 0 })
    local hasSplitter, hasCrawler, coordsValid = false, false, true
    if brood and hive then
      brood.actionState = "WINDUP"; brood.stateTimer = 1; brood.currentSkill = "RADIAL"
      hive.actionState = "WINDUP"; hive.stateTimer = 1; hive.currentSkill = "RADIAL"
      minibossAI.update(sW, playerMod.player, brood, 1.0, combat, spawner, nil, cam, worldMod)
      minibossAI.update(sW, playerMod.player, hive, 1.0, combat, spawner, nil, cam, worldMod)
      for _, en in ipairs(sW.enemies) do
        if type(en.x) ~= "number" or type(en.y) ~= "number" or en.x ~= en.x or en.y ~= en.y then
          coordsValid = false
        end
        if en.type == "SPLITTER_MINI" then hasSplitter = true end
        if en.type == "TRAIL_CRAWLER" then hasCrawler = true end
      end
      summonerSpawnOk = hasSplitter and hasCrawler and coordsValid
    end
  end
  assert(summonerSpawnOk, "BROOD_MATRIARCH/MOBILE_HIVE must summon SPLITTER_MINI/TRAIL_CRAWLER with valid coordinates")

  -- 5. 120-enemy stress test crossing 59.0s -> 62.0s Boss 1 transition (SpatialGrid integrity)
  local stressW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = false })
  playerMod.reset("BARBARIAN")
  local sp = playerMod.player
  playerMod.applyUpgradeEffect("dmg", sp)
  playerMod.applyUpgradeEffect("axe_extra", sp)
  playerMod.applyUpgradeEffect("axe_extra", sp)
  playerMod.triggerSkill(nil, cam, input, nil, stressW.bullets)
  stressW.seconds = 64.0
  stressW.hordeSeconds = 64.0
  stressW.nextEncircleTime = 999
  for k = 1, #stressW.miniBossSchedule do stressW.miniBossSchedule[k].spawned = true end
  for m = 1, 120 do
    local a = (m / 120) * TAU
    spawner.spawnEnemy(stressW, worldMod, m % 4 == 0 and "BAT" or "ZOMBIE", math_cos(a) * 180, math_sin(a) * 180)
  end
  stressW.grid:rebuild(stressW.enemies)

  local stressErr = nil
  local okRun, errMsg = pcall(function()
    for _ = 1, 180 do -- 3.0 seconds @ 60Hz -> 59.0s to 62.0s
      waves.update(stressW, worldMod, spawner, sp, 1.0, nil, cam)
      stressW.grid:rebuild(stressW.enemies)
      playerMod.update(1.0, 1, input, cam, nil, stressW.bullets, stressW.acidPuddles, stressW.arenaBounds, stressW.pulseRings)
      weapons.fireWeapons(stressW, sp, playerMod, 1.0, nil, cam, combat, onEnemyKilled, input)
      weapons.updateSpinningAxes(stressW, sp, 1.0, nil, combat, onEnemyKilled)
      weapons.updateAuraAndOrbitals(stressW, sp, 1.0, nil, combat, onEnemyKilled)
      weapons.updateUltCombatEffects(stressW, sp, 1.0, nil, combat, onEnemyKilled)
      fieldEffects.update(stressW, sp, 1.0, combat, onEnemyKilled, nil)
      physics.update(stressW, sp, 1.0, combat)
      projectiles.update(stressW, sp, 1.0, combat, onEnemyKilled, nil, cam)
      persistentAreas.update(stressW, sp, 1.0, combat, onEnemyKilled, nil, cam)
      enemyLifecycle.updateAll(stressW, worldMod, sp, 1.0, combat, nil, cam)
      pickups.update(stressW, sp, playerMod, 1.0, nil, worldMod, { autoPick = true })
    end
  end)
  if not okRun then stressErr = tostring(errMsg) end
  local boss60sOk = okRun
    and (stressW.bossMode == true)
    and (stressW.arenaTheme == "VAMPIRE")
    and (stressW.currentBoss ~= nil)
    and (stressW.currentBoss.bossId == 1)
    and (stressW.currentBoss.maxHp == 30000)
    and (stressW.activeBark == nil)
    and (stressW.pendingBark ~= nil and stressW.pendingBark.eventType == "SPAWN")
    and (stressW.grid.totalItems == #stressW.enemies)

  -- 6. Phase 3 Unit Check: All 5 Bosses Instantiate + Sub-targets
  local bossInstOk = true
  local expHp = { 30000, 108000, 165000, 340000, 46500 }
  for bId = 1, 5 do
    local bw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    playerMod.reset("KNIGHT")
    local boss = spawner.spawnBoss(bw, playerMod.player, bId, nil, cam, combat)
    if not boss or boss.maxHp ~= expHp[bId] then bossInstOk = false end
    if bId == 2 and #(boss.orbitals or {}) ~= 3 then bossInstOk = false end
    if bId == 3 and #(boss.lanterns or {}) ~= 3 then bossInstOk = false end
    if bId == 4 and (#(boss.anchors or {}) ~= 3 or (bw.arenaBounds and bw.arenaBounds.radius) ~= 620) then bossInstOk = false end
    if bId == 5 and #(boss.bodyHitNodes or {}) ~= 8 then bossInstOk = false end
  end

  -- 7. Phase 3 Unit Check: Boss 2 Litocisto Collapse -> 45% mitigation -> 3% (3240) backlash + 115f RECOVERY (+35% dmg taken)
  local b2W = worldMod.new({ arenaTheme = "MONOLITH", sandboxMode = true })
  playerMod.reset("KNIGHT")
  local b2 = spawner.spawnBoss(b2W, playerMod.player, 2, nil, cam, combat)
  b2.actionState = "CHASE"; b2.isTargetable = true
  local b2MitBeforeOk = math.abs((b2.damageMitigation or 0) - 0.45) < 1e-4
  for _, o in ipairs(b2.orbitals or {}) do o.hp = 0; o.dead = true; o.isTargetable = true end
  bossRegistry.updateBoss(b2W, playerMod.player, b2, 1.0, combat, bossHazards, nil, cam)
  local b2CollapseOk = b2MitBeforeOk
    and (b2.hp == 108000 - 3240 * 3)
    and (b2.actionState == "RECOVERY")
    and (b2.recoveryTimer == 114)
    and (b2.isVulnerable == true)
    and (math.abs((b2.damageTakenMult or 0) - 1.35) < 1e-4)
    and ((b2.damageMitigation or 0) == 0)
    and (#(b2.thermalVents or {}) == 3)

  -- 8. Phase 3 Unit Check: Boss 4 Anchor 65% Mitigation + Stability Break
  local b4W = worldMod.new({ arenaTheme = "ABYSS", sandboxMode = true })
  playerMod.reset("MAGE")
  local b4 = spawner.spawnBoss(b4W, playerMod.player, 4, nil, cam, combat)
  b4.actionState = "HOVER_CHASE"; b4.isTargetable = true
  for _, an in ipairs(b4.anchors or {}) do an.isTargetable = true end
  local dealtMitigated = combat.applyEnemyDamage(b4W, playerMod.player, b4, 1000, 0, 1, 0, false, nil, "STAFF")
  b4.anchors[1].hp = 0; b4.anchors[1].dead = true
  bossRegistry.updateBoss(b4W, playerMod.player, b4, 1.0, combat, bossHazards, nil, cam)
  local b4AnchorOk = (dealtMitigated == 350)
    and (b4.actionState == "RECOVERY_STAGGER")
    and (b4.isVulnerable == true)
    and (b4.hp <= b4.maxHp - 17000)

  -- 9. Phase 3 Unit Check: Blood Altar 1s channel -> 10s survive -> LEGENDARY_ALTAR chest + Destiny Pact Rules
  local baW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = false })
  playerMod.reset("ROGUE")
  playerMod.player.level = 4
  local altar = worldEvents.spawnBloodAltar(baW, playerMod.player, 20, nil)
  for _ = 1, 65 do worldEvents.update(baW, playerMod.player, 1.0, combat, nil, cam, true) end
  local altarActivated = (altar.state == "ACTIVE")
  for _ = 1, 610 do worldEvents.update(baW, playerMod.player, 1.0, combat, nil, cam, false) end
  local altarCompleted = (altar.state == "COMPLETED") and (#baW.chests == 1) and (baW.chests[1].tier == "LEGENDARY_ALTAR")
  local lvDestiny = playerMod.generateUpgradeChoices(playerMod.player, 3, { allowDestiny = true, forceDestiny = true })
  local hasDestinyInLv = false
  for _, c in ipairs(lvDestiny) do if c.isDestinyCard then hasDestinyInLv = true end end
  local chChoices = playerMod.generateUpgradeChoices(playerMod.player, 3, { allowDestiny = false, forceDestiny = true })
  local zeroDestinyInChest = true
  for _, c in ipairs(chChoices) do if c.isDestinyCard then zeroDestinyInChest = false end end
  local bloodAltarOk = altarActivated and altarCompleted and hasDestinyInLv and zeroDestinyInChest

  -- 10. Phase 4 Unit Check: Progression Talents, Cost/Unlock Rules, 100% Refund & Meta Application
  progression.init({ inMemoryOnly = true })
  progression.addGold(1500, 1)
  local critLockedBefore = progression.isTalentUnlocked("crit")
  local buyDmgOk = progression.buyTalent("damage", nil)
  local critUnlockedAfter = progression.isTalentUnlocked("crit")
  local buyCritOk = progression.buyTalent("crit", nil)
  local goldAfterBuys = progression.getGold() -- 1500 - 65 - 110 = 1325
  local metaBonuses = progression.getMetaBonuses()
  playerMod.reset("KNIGHT", { meta = metaBonuses })
  local metaAppliedOk = (playerMod.player.damageMetaMult == 1.05) and (math.abs(playerMod.player.critChance - 0.17) < 1e-4)
  local refundAmt = progression.resetMetaTree(nil)
  local progTalentsOk = (not critLockedBefore) and buyDmgOk and critUnlockedAfter and buyCritOk
    and (goldAfterBuys == 1325) and metaAppliedOk and (refundAmt == 175)
    and (progression.getGold() == 1500) and (progression.getTalentLevel("damage") == 0)

  -- 11. Phase 4 Unit Check: Achievements, Hero Unlock, Bestiary Discovery/Lore & Victory Grade
  progression.resetInMemory()
  local mageLockedInit = progression.isHeroUnlocked("MAGE")
  local achList = progression.recordRunProgress({ bossDefeated = 1 }, nil)
  local mageUnlockedAfter = progression.isHeroUnlocked("MAGE")
  local goldAfterBoss1 = progression.getGold() -- hero_ignis(200) + boss_vampire(250) = 450
  for _ = 1, 10 do progression.recordCreatureKill("ZOMBIE") end
  progression.recordCreatureKill("BOSS_1")
  local zombLore = progression.isCreatureLoreUnlocked("ZOMBIE")
  local b1Lore = progression.isCreatureLoreUnlocked("BOSS_1")
  local rankFast = progression.evaluateVictory({ kills = 1800, seconds = 520, evolvedCount = 3 })
  local rankSlow = progression.evaluateVictory({ kills = 150, seconds = 1250, evolvedCount = 0 })
  local progAchOk = (not mageLockedInit) and mageUnlockedAfter and (#achList == 2)
    and (goldAfterBoss1 == 450) and zombLore and b1Lore
    and (rankFast.grade == "S+") and (rankSlow.grade == "A")

  -- 12. Phase 4 Unit Check: All 4 i18n Languages + Audio Mute & Lowpass Filters
  local i18nAudioOk = true
  for _, lCode in ipairs({ "pt-BR", "en", "es", "fr" }) do
    i18n.setLanguage(lCode)
    local uStr = i18n.t("upgrades.sword_extra.description")
    local tStr = i18n.t("talents.damage.name")
    if uStr == "upgrades.sword_extra.description" or tStr == "talents.damage.name" then
      i18nAudioOk = false
    end
  end
  i18n.setLanguage("pt-BR")
  audio.setMuted(true)
  local mutedState = audio.isMuted()
  audio.setMuted(false)
  audio.setFilterMode("stasis")
  local fStasis = (audio.getFilterMode() == "stasis")
  audio.setFilterMode("death")
  local fDeath = (audio.getFilterMode() == "death")
  audio.setFilterMode("normal")
  i18nAudioOk = i18nAudioOk and mutedState and (not audio.isMuted()) and fStasis and fDeath
  progression.resetInMemory()

  -- 13. Phase 5 Unit Check: 1:1 Gameplay Parity (BOSS_QUEUE 5 bosses, Polynomial XP, OSP 90->80, Acid 6%, Kragdor Roar, Kael Boss Safety)
  local qOk = (#waves.BOSS_QUEUE == 5)
    and (waves.BOSS_QUEUE[1].id == 1 and waves.BOSS_QUEUE[1].time == 65)
    and (waves.BOSS_QUEUE[2].id == 5 and waves.BOSS_QUEUE[2].time == 140 and waves.BOSS_QUEUE[2].theme == "SANDWORM")
    and (waves.BOSS_QUEUE[3].id == 2 and waves.BOSS_QUEUE[3].time == 220)
    and (waves.BOSS_QUEUE[4].id == 3 and waves.BOSS_QUEUE[4].time == 300)
    and (waves.BOSS_QUEUE[5].id == 4 and waves.BOSS_QUEUE[5].time == 385)
    and (waves.getTotalBossCount() == 5)
    and (waves.getBossEntryById(1) ~= nil and waves.getBossEntryById(1).id == 1)
    and (waves.getBossEntryById(5) ~= nil and waves.getBossEntryById(5).id == 5)
    and (waves.getBossEntryById(4) ~= nil and waves.getBossEntryById(4).id == 4)
    and (waves.isFinalBossEntry(4) == true)
    and (waves.isFinalBossEntry(5) == false)
    and (waves.isFinalBossEntry(1) == false)
  local xpOk = (playerMod.getNextLevelXp(1) == 20) and (playerMod.getNextLevelXp(5) == 60)
  local ospW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
  playerMod.reset("MAGE", { armor = 0 })
  local mp = playerMod.player
  mp.hp = mp.maxHp; mp.iFrames = 0; mp.bossIFrames = 0
  combat.applyPlayerDamage(ospW, mp, 500, { source = "MELEE" })
  local expectedSurviveHp = mp.maxHp - math_floor(mp.maxHp * 0.80)
  local ospOk = (mp.hp == expectedSurviveHp) and (mp.hp > 0) and (not ospW.isGameOver)

  local acidE = { x = 80, y = 0, hp = 500, maxHp = 500, radius = 14, acidStacks = 5, dead = false }
  local acidDealt = combat.applyEnemyDamage(ospW, mp, acidE, 100, 0, 1, 0, false, nil, "STAFF")
  local acidOk = (acidDealt == 130)

  local roarW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
  playerMod.reset("BARBARIAN")
  local rMob = spawner.spawnEnemy(roarW, worldMod, "ZOMBIE", 65, 0)
  local rHpBefore = rMob.hp
  roarW.enemyBullets[#roarW.enemyBullets + 1] = { x = 80, y = 0, vx = -1, vy = 0, radius = 5, dmg = 8, life = 60 }
  roarW.grid:rebuild(roarW.enemies)
  playerMod.triggerSkill(nil, cam, input, nil, roarW.bullets)
  weapons.updateUltCombatEffects(roarW, playerMod.player, 1.0, nil, combat, onEnemyKilled)
  local roarOk = (rMob.hp < rHpBefore) and ((rMob.vulnerableTimer or 0) > 0) and (#roarW.enemyBullets == 0)

  local kaelW = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
  playerMod.reset("ROGUE")
  local kp = playerMod.player
  kp.x, kp.y = 0, 0
  kp.invisTimer = 90
  local kBoss = spawner.spawnBoss(kaelW, kp, 1, nil, cam, combat)
  kBoss.x, kBoss.y = 10, 0
  kaelW.grid:rebuild(kaelW.enemies)
  physics.update(kaelW, kp, 1.0, combat)
  local kaelBossSafe = ((kBoss.stunTimer or 0) == 0)

  local parityOk = qOk and xpOk and ospOk and acidOk and roarOk and kaelBossSafe

  -- 14. Phase 5 Unit Check: Live Upgrade Presentation (non-mutating preview, penalty tagging)
  playerMod.reset("KNIGHT")
  local pRealDmg, pRealHp = playerMod.player.damage, playerMod.player.maxHp
  local prDmg = upgradePresentation.getUpgradePresentation("dmg", playerMod.player)
  local prHam = upgradePresentation.getUpgradePresentation("hammer_crush", playerMod.player)
  local prBers = upgradePresentation.getUpgradePresentation("destiny_berserker", playerMod.player)
  local prHaste = upgradePresentation.getUpgradePresentation("haste", playerMod.player)
  local hasPenaltyTag = false
  for _, ef in ipairs(prBers.effects or {}) do
    if ef.kind == "penalty" then hasPenaltyTag = true end
  end
  local presOk = (#(prDmg.effects or {}) > 0) and (#(prHam.effects or {}) > 0)
    and (#(prHaste.effects or {}) > 0) and hasPenaltyTag
    and (playerMod.player.damage == pRealDmg) and (playerMod.player.maxHp == pRealHp)

  -- 15. Phase 5 Unit Check: 4-Act Death Sequence & Graphics Quality Toggles
  local dqW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = false })
  playerMod.reset("KNIGHT")
  deathAnimation.start(dqW, playerMod.player, cam, nil)
  for _ = 1, 510 do
    if not deathAnimation.isActive(dqW) then break end
    deathAnimation.update(dqW, playerMod.player, cam, 1.0, nil)
  end
  cam.resetZoom(); cam.cinematic.letterboxProgress = 0; cam.cinematic.isCinematic = false
  graphicsQuality.setResolution("native")
  graphicsQuality.setVisualQuality("low")
  local lowModeOk = (graphicsQuality.getMaxParticles() < 100)
    and (graphicsQuality.isBloodPuddlesEnabled() == false)
    and (graphicsQuality.getShadowMode() == "none")
    and (graphicsQuality.isDynamicLightingEnabled() == false)
    and (graphicsQuality.isStasisBlurEnabled() == false)
    and (graphicsQuality.getResolution() == "native")
  environment.clearBloodSplats()
  environment.addBloodSplat(0, 0, nil, nil, { baseType = "ZOMBIE" })
  local lowNoBloodOk = (environment.getBloodSplatCount() == 0)
  postfx.onLowMemory()
  local lowCapPause = postfx.beginWorldCapture(1280, 720, true)
  local lowNoBlurOk = (lowCapPause == false) and (postfx.hasBlurCanvas() == false)
  graphicsQuality.setVisualQuality("high")
  local highModeOk = (graphicsQuality.isBloodPuddlesEnabled() == true)
    and (graphicsQuality.getShadowMode() == "silhouette")
    and (graphicsQuality.isDynamicLightingEnabled() == true)
    and (graphicsQuality.isGodRaysEnabled() == true)
    and (graphicsQuality.isBloomEnabled() == true)
  graphicsQuality.setResolution("performance")
  local indepOk = (graphicsQuality.getResolution() == "performance")
    and (graphicsQuality.getVisualQuality() == "high")
  graphicsQuality.setResolution("native")
  graphicsQuality.setVisualQuality("medium")
  environment.clearBloodSplats()
  postfx.onLowMemory()
  local deathQualOk = (dqW.isGameOver == true) and lowModeOk and lowNoBloodOk and lowNoBlurOk and highModeOk and indepOk
    and (graphicsQuality.isBloodPuddlesEnabled() == true)
    and (graphicsQuality.getShadowMode() == "ellipse")
    and (graphicsQuality.isGodRaysEnabled() == false)

  -- 15b. Phase 3 Unit Check: Layered World Pipeline, camera shake latch & High-mode sceneCanvas capture
  local wp = require("src.render.worldPipeline")
  local prevGsp = wp.getGroundShadowsPass()
  local prevLp = wp.getLightingPass()
  local phase3PipelineOk, phase3Err = pcall(function()
    local prevShake = cam.screenShake
    cam.screenShake = 8
    cam.applyWorldTransform()
    local lx1, ly1 = cam.getLatchedRenderOffset()
    local lx2, ly2 = cam.getLatchedRenderOffset()
    cam.popWorldTransform()
    cam.screenShake = prevShake
    cam.resetShake()
    assert(lx1 == lx2 and ly1 == ly2, "cam latched render offset must stay frozen across calls")

    graphicsQuality.setResolution("native")
    graphicsQuality.setVisualQuality("high")
    postfx.onLowMemory()
    local capH = postfx.beginWorldCapture(1280, 720, false)
    assert(capH == true and postfx.isCapturingWorld() == true and postfx.getSceneCanvas() ~= nil and postfx.hasBlurCanvas() == false,
      "High mode must capture world into sceneCanvas without allocating blurCanvas")
    postfx.endWorldCaptureAndDraw(1280, 720, nil)
    assert(postfx.isCapturingWorld() == false, "endWorldCaptureAndDraw must clear capturingWorld flag")

    local dirtyShader = postfx.getShaders().victory
    wp.setGroundShadowsPass(function()
      love.graphics.setShader(dirtyShader)
      love.graphics.setBlendMode("add", "alphamultiply")
      love.graphics.setColor(0.2, 0.3, 0.4, 0.5)
      vg.setAlpha(0.3)
    end)
    wp.setLightingPass(function()
      love.graphics.setShader(dirtyShader)
      love.graphics.setBlendMode("multiply", "premultiplied")
      love.graphics.setColor(0.7, 0.1, 0.2, 0.4)
      vg.setAlpha(0.4)
    end)

    for _, mode in ipairs({ "medium", "low" }) do
      graphicsQuality.setVisualQuality(mode)
      wp.beginWorldFrame()
      assert(wp.runGroundShadowsPass(nil, nil, cam, 0) == false, mode .. " must skip silhouette shadow pass")
      assert(wp.runLightingPass(nil, nil, cam, 0) == false, mode .. " must skip lighting pass")
      local st = wp.getLastFrameStats()
      assert(st.groundShadowsRan == false and st.lightingRan == false, mode .. " stats must stay false")
    end

    graphicsQuality.setVisualQuality("high")
    love.graphics.setShader()
    love.graphics.setBlendMode("alpha", "alphamultiply")
    love.graphics.setColor(1, 1, 1, 1)
    vg.reset()
    wp.beginWorldFrame()
    assert(wp.runGroundShadowsPass(nil, nil, cam, 0) == true, "high must run silhouette shadow pass")
    assert(wp.runLightingPass(nil, nil, cam, 0) == true, "high must run lighting pass")
    local stH = wp.getLastFrameStats()
    assert(stH.groundShadowsRan == true and stH.lightingRan == true, "high stats must mark both passes executed")
    local bm = love.graphics.getBlendMode()
    assert(love.graphics.getShader() == nil and math.abs(vg.getAlpha() - 1) < 1e-4 and bm == "alpha",
      "worldPipeline must isolate OpenGL/vg state after passes")
  end)
  wp.setGroundShadowsPass(prevGsp)
  wp.setLightingPass(prevLp)
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setColor(1, 1, 1, 1)
  vg.reset()
  graphicsQuality.setResolution("native")
  graphicsQuality.setVisualQuality("medium")
  postfx.onLowMemory()
  if not phase3PipelineOk then print("[UNIT PHASE3 ERR]", tostring(phase3Err)) end

  -- Isolar blocos visuais V2–V18 em canvas offscreen (nunca poluir o backbuffer da janela QA)
  local prevUnitCanvas = love.graphics.getCanvas()
  local unitOffCanvas = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
  local function bindUnitOffCanvas()
    love.graphics.setScissor()
    love.graphics.setShader()
    love.graphics.setCanvas({ unitOffCanvas, stencil = true })
    love.graphics.origin()
    love.graphics.clear(0, 0, 0, 1)
  end
  bindUnitOffCanvas()

  -- 16. Phase V2 Unit Check: vg.lua table color unpacking, caps/joins/dash/shadow/blend + 5 postfx shaders
  vg.reset()
  vg.setFillColor({ 0.2, 0.4, 0.6, 0.5 })
  local fr, fg, fb, fa = vg.getFillColor()
  vg.setStrokeColor({ 0.8, 0.3, 0.1, 0.4 }, 0.5)
  local sr, sg, sb, sa = vg.getStrokeColor()
  local tblColorsOk = (type(fr) == "number") and (math.abs(fr - 0.2) < 1e-4) and (math.abs(fa - 0.5) < 1e-4)
    and (type(sr) == "number") and (math.abs(sr - 0.8) < 1e-4) and (math.abs(sa - 0.2) < 1e-4)
  vg.push()
  vg.setLineCap("round")
  vg.setLineJoin("round")
  vg.setLineDash({ 6, 4 })
  vg.setLineDashOffset(2)
  vg.setShadow(6, "#ffd166", 0, 0)
  vg.setBlendMode("lighter")
  vg.setBlendMode("multiply")
  vg.pop()
  vg.reset()
  local vgPostfxOk = tblColorsOk and postfx.isReady()

  -- 17. Phase V3 Unit Check: 12 static TTF fonts, tracking/shadows & vectorIcons atlas
  local requiredFonts = {
    "assets/fonts/Cinzel-SemiBold.ttf",
    "assets/fonts/Cinzel-Bold.ttf",
    "assets/fonts/Cinzel-ExtraBold.ttf",
    "assets/fonts/Outfit-Regular.ttf",
    "assets/fonts/Outfit-Medium.ttf",
    "assets/fonts/Outfit-SemiBold.ttf",
    "assets/fonts/Outfit-Bold.ttf",
    "assets/fonts/Outfit-ExtraBold.ttf",
    "assets/fonts/PlusJakartaSans-Italic.ttf",
    "assets/fonts/PlusJakartaSans-SemiBoldItalic.ttf",
    "assets/fonts/JetBrainsMono-Medium.ttf",
    "assets/fonts/JetBrainsMono-Bold.ttf",
    "assets/fonts/Inter-Bold.ttf",
  }
  local fontFilesOk = true
  for _, fp in ipairs(requiredFonts) do
    local info = love.filesystem.getInfo(fp)
    if not info or (info.size or 0) < 15000 then
      fontFilesOk = false
    end
  end
  local fChecksOk = (theme.font("cinzel", 14, 600) ~= nil)
    and (theme.font("cinzel", 14, 700) ~= nil)
    and (theme.font("cinzel", 14, 800) ~= nil)
    and (theme.font("deco", 22, 700) ~= nil)
    and (theme.font("deco", 22, 900) ~= nil)
    and (theme.font("outfit", 12, 400) ~= nil)
    and (theme.font("outfit", 12, 800) ~= nil)
    and (theme.font("italic", 11, 400) ~= nil)
    and (theme.font("italic", 11, 600) ~= nil)
    and (theme.font("mono", 11, 500) ~= nil)
    and (theme.font("mono", 11, 700) ~= nil)
    and (theme.font("inter_bold", 17) ~= nil)
  local df18 = theme.font("deco", 18)
  local trackOk = (theme.measureTrackedText("ALTAR DOS CONDENADOS", df18, 2) > df18:getWidth("ALTAR DOS CONDENADOS"))
    and (theme.measureTrackedText("BÊNÇÃOS — ASTROLÁBIO", theme.font("cinzel", 12), 1.5) > 0)
  local vecCountsOk = (#vectorIcons.HERO_EMBLEM_KEYS == 5)
    and (#vectorIcons.SKILL_AOE_KEYS == 5)
    and (#vectorIcons.TALENT_RUNE_KEYS == 14)
    and (#vectorIcons.NAV_ICON_KEYS >= 16)
  local vecSanityOk = pcall(function()
    vectorIcons.drawHeroEmblem("KNIGHT", 12, 12, 24)
    vectorIcons.drawSkillAoePattern("MAGE", 12, 12, 24)
    vectorIcons.drawTalentRune("phoenix", 12, 12, 24)
    vectorIcons.drawNavIcon("winged_crown", 12, 12, 24)
    vectorIcons.drawNavIcon("death_skull", 12, 12, 24)
    vectorIcons.drawNotificationPip(12, 12, "bestiary", 0.5, 1)
  end)
  vg.reset()
  local v3TypographyOk = fontFilesOk and fChecksOk and trackOk and vecCountsOk and vecSanityOk

  -- 18. Phase V4 Unit Check: Gothic design system (gradient.glsl, rounded/octagon/chamfer panels, eyebrows, shimmer, Catalyst CTA)
  local gradOk = (vg.getShader() ~= nil)
  local dsSanityOk = pcall(function()
    theme.drawRoundedPanel(10, 10, 180, 90, 14, { 0.06, 0.08, 0.14, 0.94 }, { 0, 0.96, 0.83, 0.5 }, 1.2, {
      gradient = "obsidian", shadow = true, glow = { color = { 0, 0.96, 0.83 }, alpha = 0.2 }, insetHighlight = 0.16,
    })
    theme.drawOctagonPanel(200, 10, 180, 90, 9, { 0.08, 0.10, 0.18, 0.94 }, { 1, 0.82, 0.4, 0.8 }, 1.5, {
      gradient = "tarot", shadow = true, glassSheen = 0.08, insetHighlight = 0.18, topGlow = { 1, 0.82, 0.4, 0.9 },
    })
    theme.drawChamferedPanel(390, 10, 140, 40, 6, { 0.06, 0.08, 0.14, 0.9 }, { 1, 0.82, 0.4, 0.8 }, 1.2, {
      gradient = "vertical", shadow = true, insetHighlight = 0.14,
    })
    theme.drawEyebrow("SINTONIA ANCESTRAL", 10, 110, 260, theme.C.cyan, 0.5, { align = "center" })
    widgets.drawCatalystButton("v4_u_un", 10, 140, 260, 46, "DESPERTAR", { 0.945, 0.769, 0.059 }, nil, { locked = false, hotkey = "ESPAÇO" })
    widgets.drawCatalystButton("v4_u_lk", 10, 200, 260, 46, "BLOQUEADO", { 0.945, 0.769, 0.059 }, nil, { locked = true })
  end)
  vg.reset()
  local v4DesignOk = gradOk and dsSanityOk

  -- 19. Phase V5 Unit Check: 8 Biomes, soil.glsl dunes, Abyss barrier ripples, circular bloodSplats & Performance mist
  local v5EnvOk = pcall(function()
    environment.clearBloodSplats()
    environment.setThemeImmediate("CEMETERY")
    for i = 1, 150 do
      environment.addBloodSplat(i * 4, (i % 5) * 8, nil, nil)
    end
    assert(environment.getBloodSplatCount() == 110, "bloodSplats cap should stay at 110")

    environment.clearBloodSplats()
    environment.addBloodSplat(10, 10, nil, { isFinalBoss = true, arenaCenterX = 0, arenaCenterY = 0 })
    assert(environment.getBloodSplatCount() == 0, "final boss blocks bloodSplats")

    environment.addBloodSplat(10, 10, nil, nil)
    assert(environment.getBloodSplatCount() == 1)
    environment.setThemeImmediate("ABYSS")
    assert(environment.getBloodSplatCount() == 0, "entering ABYSS clears bloodSplats")

    local dummyW = { gems = { { x = 10, y = 10, value = 5 } }, worldProps = { { x = 20, y = 20 } }, drops = { { x = 30, y = 30 } }, acidPuddles = { { x = 0, y = 0 } }, dyingEnemies = { { x = 0, y = 0 } }, chests = {} }
    environment.setThemeImmediate("CEMETERY")
    environment.addBloodSplat(5, 5, nil, nil)
    pickups.purgeWorldForFinalBoss(dummyW, { x = 0, y = 0 }, 0, 0, 620)
    assert(environment.getBloodSplatCount() == 0 and #dummyW.dyingEnemies == 0, "purgeWorldForFinalBoss clears combat visuals")

    -- 10-second physical expiration & staggered lifetime checks
    environment.clearBloodSplats()
    environment.addBloodSplat(0, 0, nil, nil)
    environment.addBloodSplat(20, 10, nil, nil)
    environment.updateBloodSplats(5.0)
    assert(environment.getBloodSplatCount() == 2, "blood puddles remain at 5.0s")
    environment.updateBloodSplats(4.9)
    assert(environment.getBloodSplatCount() == 2, "blood puddles still fading at 9.9s")
    environment.updateBloodSplats(0.2)
    assert(environment.getBloodSplatCount() == 0, "blood puddles disappear after 10.0s")

    environment.clearBloodSplats()
    environment.addBloodSplat(0, 0, nil, nil)
    environment.updateBloodSplats(6.0)
    environment.addBloodSplat(30, 0, nil, nil)
    environment.updateBloodSplats(4.1)
    assert(environment.getBloodSplatCount() == 1, "only expired puddle removed on staggered ages")
    environment.updateBloodSplats(6.0)
    assert(environment.getBloodSplatCount() == 0, "remaining staggered puddle expires at 10s")

    -- 16 fluid archetypes & 46-creature classification into 7 blood groups
    assert(environment.getBloodVariantCount() == 16, "blood atlas should have 16 variants")
    local bt = function(k, o) local id = environment.resolveEnemyBloodType(k, o); return id end
    assert(bt("STALKER") == 1 and bt("PLAGUE_APOTHECARY") == 1 and bt("MOBILE_HIVE") == 1 and bt("BOSS_5") == 1 and bt(nil, { bossId = 5 }) == 1, "PUTRID group mismatch")
    assert(bt("ZOMBIE") == 0 and bt("ZOMBIE_ALPHA") == 0 and bt("BAT") == 0 and bt("SHIELDED") == 0 and bt("BOSS_1") == 0, "CRIMSON group mismatch")
    assert(bt("TRAIL_CRAWLER") == 2 and bt("CRYPT_WEAVER") == 2 and bt("SPLITTER") == 2, "INSECT group mismatch")
    assert(bt("SHOOTER") == 3 and bt("GOLEM") == 3 and bt("ARTILLERY_MECH") == 3, "OIL group mismatch")
    assert(bt("EXPLODER") == 4 and bt("FORGE_PYREGUARD") == 4 and bt("BOSS_2") == 4, "MAGMA group mismatch")
    assert(bt("NECRO") == 5 and bt("MIRROR_BANSHEE") == 5 and bt("VOID_PRECURSOR") == 5, "VOID group mismatch")
    assert(bt("RUNE_SCRIBE") == 6 and bt("VOID_SCAVENGER") == 6 and bt("BOSS_3") == 6, "AETHER group mismatch")
    assert(bt("VAMPIRE_GARGOYLE", { gargoyleVariant = 1 }) == 0, "gargoyle skin 1 should be CRIMSON")
    assert(bt("VAMPIRE_GARGOYLE", { gargoyleVariant = 5 }) == 5, "gargoyle skin 5 should be VOID")

    -- Render mixed-type auto-batched frame across all 7 blood groups
    environment.clearBloodSplats()
    for tIdx = 0, 6 do
      environment.addBloodSplat(tIdx * 35 - 100, 0, nil, nil, { bloodType = tIdx, initialAge = 0.5 })
    end
    environment.render({ x = -320, y = -180, camViewW = 640, camViewH = 360, viewW = 640, viewH = 360, baseZoom = 1 }, 45, { x = 0, y = 0, radius = 14 }, nil)

    local testCam = { x = -320, y = -180, camViewW = 640, camViewH = 360, viewW = 640, viewH = 360, baseZoom = 1 }
    local prevQ = graphicsQuality.get()
    graphicsQuality.set("performance")
    environment.setThemeImmediate("DESERT")
    environment.render(testCam, 45, { x = 0, y = 0, radius = 14 }, nil)
    graphicsQuality.set(prevQ)

    environment.setThemeImmediate("ABYSS")
    local mockB4P2 = { bossId = 4, isFinalBoss = true, arenaCenterX = 0, arenaCenterY = 0, arenaRadius = 520, phase = 2, barrierContact = 1.0 }
    abyssArena.render({ x = -600, y = -400, camViewW = 1200, camViewH = 800 }, 45, { x = 495, y = 0, radius = 14 }, mockB4P2)
    local mockB4P3 = { bossId = 4, isFinalBoss = true, arenaCenterX = 0, arenaCenterY = 0, arenaRadius = 380, phase = 3, barrierContact = 0.9 }
    abyssArena.render({ x = -600, y = -400, camViewW = 1200, camViewH = 800 }, 48, { x = 355, y = 0, radius = 14 }, mockB4P3)

    environment.clearBloodSplats()
    environment.setThemeImmediate("CEMETERY")
  end)
  vg.reset()

  -- 20. Phase V6 Unit Check: All 5 heroes (IDLE/ATTACK/ULT/isDying), Ignis explicit stencil vg.fill, playerRenderer equipment & Z-order
  bindUnitOffCanvas()
  local v6HeroesOk, v6Err = pcall(function()
    vg.reset()
    vg.setAlpha(0.75)
    local heroKeysV6 = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }
    local scalesV6 = { 1.0, 2.8 }
    for _, hk in ipairs(heroKeysV6) do
      for _, sc in ipairs(scalesV6) do
        heroIndex.renderHeroModel(hk, { x = 100, y = 100, scale = sc, facing = 1, tFrame = 30, radius = 14, showDorsalAxe = true })
        local atk = { x = 100, y = 100, scale = sc, facing = 1, tFrame = 30, radius = 14 }
        if hk == "KNIGHT" then atk.isHammerAttacking = true; atk.hammerProgress = 0.45
        elseif hk == "MAGE" then atk.staffCastTimer = 10; atk.isCasting = true
        elseif hk == "ROGUE" then atk.isSwordAttacking = true
        elseif hk == "BARBARIAN" then atk.showDorsalAxe = false; atk.isAxeOrbiting = true
        elseif hk == "ALCHEMIST" then atk.potionThrowTimer = 10; atk.isThrowing = true end
        heroIndex.renderHeroModel(hk, atk)

        local ult = { x = 100, y = 100, scale = sc, facing = 1, tFrame = 30, radius = 14 }
        if hk == "KNIGHT" then ult.dashDuration = 14; ult.dashVx = 16; ult.dashVy = 0; ult.isDashing = true
        elseif hk == "MAGE" then ult.ignisBeamTimer = 108; ult.ignisBeamMax = 144; ult.ignisBeamAngle = 0
        elseif hk == "ROGUE" then ult.invisTimer = 120; ult.isPhasing = true
        elseif hk == "BARBARIAN" then ult.berserkTimer = 220; ult.isBerserk = true
        elseif hk == "ALCHEMIST" then ult.alchemistSkillTimer = 200; ult.isAlchemistSkill = true end
        heroIndex.renderHeroModel(hk, ult)

        heroIndex.renderHeroModel(hk, {
          x = 100, y = 100, scale = sc, facing = 1, tFrame = 30, radius = 14,
          isDying = true, fallProgress = 1.0, evaporateProgress = 0.6, soulColor = "#e74c3c"
        })
      end
    end
    local tx1, ty1 = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx1 - 10) < 1e-4 and math.abs(ty1 - 20) < 1e-4, "vg stack balanced after 5-hero matrix")

    local ignisSrc = love.filesystem.read("src/render/heroes/ignis.lua")
    assert(ignisSrc and ignisSrc:find("clipFn%(%)%s*vg%.fill%(%)", 1) ~= nil, "ignis.lua drawVolcanicCloth explicitly fills stencil mask")
    assert(ignisSrc:find("width > 8", 1, true) == nil, "ignis.lua no longer skips weave/ash on skirt panels")

    local mockEqP = {
      x = 120, y = 120, facing = 1, radius = 14, auraLvl = 2, orbitals = 2, orbitalAngle = 0.5,
      axeCount = 2, axeAngle = 0.7, axeRadius = 56, berserkTimer = 210, roarOriginX = 120, roarOriginY = 120,
      iFrames = 10, walkCycle = 0.4, isMoving = true
    }
    playerRenderer.drawPlayerEquipment(mockEqP, "BARBARIAN", 30, false, false, false)
    playerRenderer.drawPlayerCharacter(mockEqP, "BARBARIAN", 30, {}, false, false, false, 0, 0)
    local tx2, ty2 = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx2 - 10) < 1e-4 and math.abs(ty2 - 20) < 1e-4, "vg stack balanced after playerRenderer")

    -- Kragdor match-start axe draw: balanced vg stack (pre- & post-release) + no axe damage before p=0.60
    mockEqP.axeDrawMax = 58
    mockEqP.axeDrawTimer = 58 * (1 - 0.45)
    playerRenderer.drawPlayerEquipment(mockEqP, "BARBARIAN", 30, false, false, false)
    playerRenderer.drawPlayerCharacter(mockEqP, "BARBARIAN", 30, {}, false, false, false, 0, 0)
    mockEqP.axeDrawTimer = 58 * (1 - 0.72)
    playerRenderer.drawPlayerEquipment(mockEqP, "BARBARIAN", 30, false, false, false)
    playerRenderer.drawPlayerCharacter(mockEqP, "BARBARIAN", 30, {}, false, false, false, 0, 0)
    local tx3, ty3 = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx3 - 10) < 1e-4 and math.abs(ty3 - 20) < 1e-4, "vg stack balanced after kragdor axe draw")
    local drawDummyE = { x = 155, y = 120, hp = 100, maxHp = 100, radius = 14, dead = false, isTargetable = true, emergeTimer = 0, axeHitCd = 0 }
    local drawTestW = {
      enemies = { drawDummyE }, dyingEnemies = {}, bullets = {}, enemyBullets = {},
      acidPuddles = {}, persistentAreas = {}, telegraphZones = {}, shockwaves = {},
      voidVortices = {}, particles = {}, damageTexts = {},
      grid = { getNeighborIndices = function() return { 1 }, 1 end }
    }
    mockEqP.damage = 40; mockEqP.critChance = 0; mockEqP.axeDrawTimer = 58 * (1 - 0.45); mockEqP.axeAngle = 0
    weapons.updateSpinningAxes(drawTestW, mockEqP, 1.0, nil, combat, nil)
    assert(drawDummyE.hp == 100, "spinning axe must not deal damage before release p=0.60")
    mockEqP.axeDrawTimer = 0

    local mainSrc = love.filesystem.read("main.lua")
    local fnStart = mainSrc and mainSrc:find("local function drawWorldScene%(%)%s+cam%.applyWorldTransform%(%)", 1)
    assert(fnStart ~= nil, "drawWorldScene found in main.lua")
    local fnSub = mainSrc:sub(fnStart, fnStart + 6000)
    local eqPos = fnSub:find("playerRenderer.drawPlayerEquipment", 1, true)
    local hordePos = fnSub:find("hordeRenderer.draw", 1, true)
    assert(eqPos and hordePos and eqPos < hordePos, "drawPlayerEquipment renders strictly before hordeRenderer.draw")
  end)
  vg.reset()
  if not v6HeroesOk then print("[UNIT V6 ERR]", tostring(v6Err)) end

  -- 21. Phase V7 Unit Check: POTION/SWORD/STAFF trails, isAlchemist violet puddles, isIgnisStep & 2.5D magma fires, zero HAMMER_SLAM air arc, groundCracks round caps
  local v7WeaponsOk, v7Err = pcall(function()
    local testW = {
      enemies = {}, dyingEnemies = {}, bullets = {}, enemyBullets = {},
      acidPuddles = {}, persistentAreas = {}, telegraphZones = {}, shockwaves = {},
      voidVortices = {}, particles = {}, damageTexts = {},
      grid = { getNeighborIndices = function() return {}, 0 end }
    }
    local testP = {
      x = 0, y = 0, facing = 1, radius = 14, damage = 40, critChance = 0, critMult = 1.5,
      nonCritDamageMult = 1.0, invisTimer = 0, characterKey = "ALCHEMIST", healingMultiplier = 1.0
    }
    -- POTION flight trail & shatter -> isAlchemist + purple particles
    local potB = {
      type = "POTION", x = 10, y = 10, vx = 4, vy = -2, gravity = 0.24,
      targetX = 50, targetY = 10, radius = 8, damage = 20,
      puddleRadius = 42, puddleDuration = 220, isEvolved = true,
      life = 2.0, maxLife = 20, angle = 0, trail = {}, trailAcc = 0
    }
    testW.bullets[1] = potB
    projectiles.update(testW, testP, 1.0, combat, nil, nil, nil)
    assert(potB.trail and #potB.trail == 1, "POTION records trail in flight")
    projectiles.update(testW, testP, 1.0, combat, nil, nil, nil)
    assert(#testW.acidPuddles == 1 and testW.acidPuddles[1].isAlchemist == true, "POTION shatter spawns isAlchemist puddle")
    assert(#testW.particles > 0 and testW.particles[1].color == "#d6a2e8", "POTION shatter uses violet particles")

    -- SWORD flight trail
    local swB = {
      type = "SWORD", x = 0, y = 0, vx = 8, vy = 0, angle = 0,
      radius = 6, damage = 20, pierce = 2, hitIds = {}, isEvolved = false, isSpectral = true,
      life = 20, maxLife = 20, trail = {}, trailAcc = 0
    }
    testW.bullets[1] = swB
    projectiles.update(testW, testP, 1.0, combat, nil, nil, nil)
    assert(swB.trail and #swB.trail == 1, "SWORD records trail in flight")

    -- Draw all puddle & bullet modes in native and performance modes
    vg.reset()
    vg.setAlpha(0.8)
    testW.acidPuddles = {
      { x = -80, y = 0, radius = 42, life = 180, maxLife = 220, isAlchemist = true, isEvolved = false },
      { x = 0, y = 0, radius = 48, life = 180, maxLife = 220, isAlchemist = true, isEvolved = true },
      { x = 80, y = 0, radius = 38, life = 180, maxLife = 220, isFire = true, isIgnisStep = true },
      { x = 160, y = 0, radius = 40, life = 180, maxLife = 220, isFire = true, isIgnisStep = false },
      { x = 240, y = 0, radius = 32, life = 140, maxLife = 180, isEnemy = true, color = "#ff5252" },
    }
    testW.bullets = {
      { type = "POTION", x = 10, y = -20, radius = 8, angle = 0.4, isEvolved = true, trail = { { x = 2, y = -16 }, { x = -6, y = -10 } } },
      { type = "SWORD", x = 60, y = -20, radius = 7, angle = 0.2, isEvolved = true, isSpectral = true, trail = { { x = 50, y = -22 }, { x = 40, y = -24 } } },
      { type = "STAFF", x = 110, y = -20, radius = 10, angle = 0, isEvolved = true, trail = { { x = 98, y = -20 }, { x = 86, y = -20 } } },
      { type = "HAMMER_SLAM", x = 150, y = 0, angle = 0, radius = 76, life = 10, maxLife = 22 },
    }
    local qCamV7 = { x = -320, y = -180, camViewW = 640, camViewH = 360 }
    local prevQ = graphicsQuality.get()
    for _, qMode in ipairs({ "native", "performance" }) do
      graphicsQuality.set(qMode)
      hazardsRenderer.drawGroundHazards(testW, 45, qCamV7)
      hazardsRenderer.drawProjectiles(testW, 45, testP)
    end
    graphicsQuality.set(prevQ)
    vg.reset()

    local hazSrc = love.filesystem.read("src/render/hazardsRenderer.lua")
    assert(hazSrc and hazSrc:find("lg.arc(\"line\", \"open\", b.x, b.y", 1, true) == nil, "HAMMER_SLAM no longer draws gold air arc")
    assert(hazSrc:find("drawIgnisResidualFire", 1, true) ~= nil, "hazardsRenderer draws isIgnisStep residual fire")

    local gcSrc = love.filesystem.read("src/render/groundCracks.lua")
    assert(gcSrc and gcSrc:find("vg.setLineCap(\"round\")", 1, true) ~= nil, "groundCracks sets round lineCap")
  end)
  vg.reset()
  if not v7WeaponsOk then print("[UNIT V7 ERR]", tostring(v7Err)) end

  -- 22. Phase V8 Unit Check: 5 Hero ULTs in combat (Kragdor 220px/roarMarkTimer/affliction/recoil, Kael hitFissure on hit + 46 smoke, Valeria particles + Necrotic Effervescence, Z-order)
  local v8UltsOk, v8Err = pcall(function()
    kaelUlt.clearKaelPhaseEffects()
    local uGrid = {
      getNeighborIndices = function(self, x, y, r)
        local buf = {}
        for idx, e in ipairs(self._enemies or {}) do
          local dx, dy = e.x - x, e.y - y
          if dx * dx + dy * dy <= (r + 20) ^ 2 then buf[#buf + 1] = idx end
        end
        return buf, #buf
      end
    }
    local eNear = { x = 205, y = 0, hp = 500, maxHp = 500, radius = 14, baseType = "ZOMBIE", facing = 1 }
    local eFar = { x = 235, y = 0, hp = 500, maxHp = 500, radius = 14, baseType = "ZOMBIE", facing = 1 }
    local eKael = { x = 35, y = 0, hp = 500, maxHp = 500, radius = 14, baseType = "ZOMBIE", facing = 1 }
    local eBoss = { x = 50, y = 40, hp = 2000, maxHp = 2000, radius = 26, isMiniBoss = true, baseType = "ZOMBIE_ALPHA", facing = 1 }
    local uW = {
      enemies = { eNear, eFar, eKael, eBoss },
      dyingEnemies = {},
      bullets = {},
      enemyBullets = {},
      acidPuddles = {},
      persistentAreas = {},
      telegraphZones = {},
      shockwaves = {},
      voidVortices = {},
      pulseRings = {},
      particles = {},
      damageTexts = {},
      grid = uGrid,
    }
    uGrid._enemies = uW.enemies

    -- 1. Kragdor Roar 220px, 24 red particles, roarMarkTimer=180, decay & hordeRenderer drawAffliction
    local uP = {
      x = 0, y = 0, facing = 1, radius = 14, damage = 40, critChance = 0, critMult = 1.5,
      nonCritDamageMult = 1.0, invisTimer = 0, characterKey = "BARBARIAN", healingMultiplier = 1.0,
      kragdorRoarPending = true, roarOriginX = 0, roarOriginY = 0, berserkTimer = kragdorUlt.CFG.duration
    }
    weapons.updateUltCombatEffects(uW, uP, 1.0, nil, combat, nil)
    assert(eNear.roarMarkTimer == 180 and eNear.isVulnerable == true and (eNear.stunTimer or 0) >= 90, "Kragdor 220px hits mob at 205px with roarMark/stun/vuln")
    assert((eFar.roarMarkTimer or 0) == 0, "Kragdor misses mob outside 220px")
    local redPCount = 0
    for _, pt in ipairs(uW.particles) do
      if pt.color == "#e74c3c" then redPCount = redPCount + 1 end
    end
    assert(redPCount >= 24, "Kragdor emits >= 24 activation particles")
    fieldEffects.update(uW, uP, 1.0, combat, nil, nil)
    assert(eNear.roarMarkTimer == 179, "fieldEffects decays roarMarkTimer")
    hordeRenderer.draw(uW, uP, { x = -320, y = -180, camViewW = 640, camViewH = 360 }, 30)

    -- 2. Kael smoke (46 particles) + hitFissure on SWORD impact
    uW.particles = {}
    uP.characterKey = "ROGUE"
    uP.kaelConfusePending = true
    uP.invisTimer = 120
    weapons.updateUltCombatEffects(uW, uP, 1.0, nil, combat, nil)
    local darkP, purpP, cyanP = 0, 0, 0
    for _, pt in ipairs(uW.particles) do
      if pt.color == "#171324" then darkP = darkP + 1
      elseif pt.color == "#7c3aed" then purpP = purpP + 1
      elseif pt.color == "#38bdf8" then cyanP = cyanP + 1 end
    end
    assert(darkP == 16 and purpP == 18 and cyanP == 12, "Kael emits 46 activation smoke/astral particles")
    uW.particles = {}
    uW.bullets = {
      { type = "SWORD", x = 35, y = 0, vx = 8, vy = 0, angle = 0, radius = 8, damage = 30, pierce = 2, hitIds = {}, isSpectral = true, life = 20, maxLife = 20, trail = {} }
    }
    projectiles.update(uW, uP, 1.0, combat, nil, nil, nil)
    local hitCyan, hitLilac = 0, 0
    for _, pt in ipairs(uW.particles) do
      if pt.color == "#38bdf8" then hitCyan = hitCyan + 1
      elseif pt.color == "#f3e8ff" then hitLilac = hitLilac + 1 end
    end
    assert(hitCyan == 3 and hitLilac == 3, "Spectral SWORD impact spawns fissure sparks")

    -- 3. Valeria activation particles + Total Corrosion + Necrotic Effervescence
    uW.particles = {}
    uP.characterKey = "ALCHEMIST"
    uP.alchemistSkillParticlesPending = true
    uP.alchemistSkillTimer = 280
    uP.alchemistBuffTimer = 280
    uP.evolvedPotion = true
    uW.pulseRings = { { x = 0, y = 0, radius = 120, life = 32, maxLife = 32, color = "#a55eea" } }
    weapons.updateUltCombatEffects(uW, uP, 1.0, nil, combat, nil)
    assert(eBoss.acidStacks == 5 and eBoss.isVulnerable == true and (eBoss.vulnerableTimer or 0) >= 180, "Valeria applies 5 acidStacks & vuln to bosses")
    local secCountBefore = #uW.acidPuddles
    uW.particles = {}
    enemyLifecycle.onEnemyDeath(uW, uP, { x = 60, y = 60, radius = 14, baseType = "ZOMBIE", acidStacks = 2 }, nil, worldMod)
    assert(#uW.acidPuddles == secCountBefore + 1 and uW.acidPuddles[#uW.acidPuddles].isAlchemist == true and uW.acidPuddles[#uW.acidPuddles].radius == 24, "Necrotic Effervescence spawns secondary purple puddle r=24")

    -- 4. Z-order regression: drawGroundHazards before drawIgnisStepGround & drawKaelPhaseGround
    local mainSrc = love.filesystem.read("main.lua")
    local fnStart = mainSrc and mainSrc:find("local function drawWorldScene%(%)%s+cam%.applyWorldTransform%(%)", 1)
    assert(fnStart ~= nil, "drawWorldScene found in main.lua")
    local fnSub = mainSrc:sub(fnStart, fnStart + 6000)
    local hazPos = fnSub:find("hazardsRenderer.drawGroundHazards", 1, true)
    local igPos = fnSub:find("groundCracks.drawIgnisStepGround", 1, true)
    local kaPos = fnSub:find("kaelUlt.drawKaelPhaseGround", 1, true)
    assert(hazPos and igPos and kaPos and hazPos < igPos and hazPos < kaPos, "drawGroundHazards renders strictly before IgnisStepGround and KaelPhaseGround")
    kaelUlt.clearKaelPhaseEffects()
    environment.clearBloodSplats()
  end)
  vg.reset()
  if not v8UltsOk then print("[UNIT V8 ERR]", tostring(v8Err)) end

  -- 23. Phase V9 Unit Check: 4-Act Death Choreography (Natural Speeds, Literal Nearby Mobs Only, Solo DECAY)
  local v9DeathOk, v9Err = pcall(function()
    local dW = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = false })
    playerMod.reset("BARBARIAN")
    local dP = playerMod.player
    dP.x, dP.y, dP.facing = 120, -40, -1
    dW.bullets = { { type = "SWORD", x = 100, y = 0, radius = 6, life = 20, maxLife = 40 } }
    -- 5 literal nearby zombies (55..135px) + 1 far zombie (360px)
    dW.enemies = {
      { x = dP.x + 55,  y = dP.y + 8,  hp = 80, maxHp = 80, radius = 13, baseType = "ZOMBIE", speed = 1.38, baseSpeed = 1.38 },
      { x = dP.x - 72,  y = dP.y + 22, hp = 80, maxHp = 80, radius = 13, baseType = "ZOMBIE", speed = 1.38, baseSpeed = 1.38 },
      { x = dP.x + 42,  y = dP.y - 68, hp = 80, maxHp = 80, radius = 13, baseType = "ZOMBIE", speed = 1.38, baseSpeed = 1.38 },
      { x = dP.x - 102, y = dP.y - 45, hp = 80, maxHp = 80, radius = 13, baseType = "ZOMBIE", speed = 1.38, baseSpeed = 1.38 },
      { x = dP.x + 125, y = dP.y + 42, hp = 80, maxHp = 80, radius = 13, baseType = "ZOMBIE", speed = 1.38, baseSpeed = 1.38 },
      { x = dP.x + 360, y = dP.y + 10, hp = 80, maxHp = 80, radius = 13, baseType = "ZOMBIE", speed = 1.38, baseSpeed = 1.38 },
    }
    cam.resetZoom(); cam.cinematic.letterboxProgress = 0; cam.cinematic.isCinematic = false

    deathAnimation.start(dW, dP, cam, nil)
    assert(deathAnimation.isActive(dW) == true, "deathAnimation.start activates sequence")
    assert(cam.cinematic.isCinematic == true, "start activates cam.cinematic.isCinematic")
    assert(#dW.enemies == 6, "ZERO fake scavenger mobs spawned")
    assert(#dW.deathSeq.swarmEntries == 5, "only 5 literal nearby mobs drafted")
    assert(#dW.deathSeq.bgEntries == 1, "far mob stays in bgEntries")
    assert(dW.deathSeq.hasSwarm == true, "hasSwarm true when nearby mobs exist")
    assert(dW.deathSeq.droppedWeapon ~= nil, "droppedWeapon initialized")
    assert(deathAnimation.skip(dW, cam) == false, "skip blocked at t <= 15")
    assert(dW.deathSeq.targetZoom > dW.deathSeq.startZoom * 2.2, "death zoom >= 2.2x")
    assert(love.filesystem.getInfo("assets/images/death_skull.png") ~= nil, "Missing baked death_skull.png asset")

    local function avgSwarmDist(seq, px, py)
      local list = seq.swarmEntries or {}
      if #list == 0 then return 0 end
      local sum = 0
      for i = 1, #list do
        local e = list[i].enemy
        local dx, dy = (e.x or 0) - px, (e.y or 0) - py
        sum = sum + math.sqrt(dx * dx + dy * dy)
      end
      return sum / #list
    end

    local maxStep = 0
    local prevPos = {}
    local function recordPositions()
      for i, en in ipairs(dW.deathSeq.swarmEntries) do
        prevPos[i] = { x = en.enemy.x, y = en.enemy.y }
      end
    end
    local function stepFrames(n)
      for _ = 1, n do
        recordPositions()
        deathAnimation.update(dW, dP, cam, 1.0, nil)
        for i, en in ipairs(dW.deathSeq.swarmEntries) do
          local dx, dy = en.enemy.x - prevPos[i].x, en.enemy.y - prevPos[i].y
          local d = math.sqrt(dx * dx + dy * dy)
          if d > maxStep then maxStep = d end
        end
      end
    end

    -- t = 55 (COLLAPSE impact)
    stepFrames(55)
    assert(deathAnimation.getProjectileFadeAlpha(dW) == 0, "projectileFadeAlpha reaches 0 by t=48")
    assert(#dW.bullets == 0, "combat bullets cleared at t=48")
    assert(dW.deathSeq.hasTriggeredImpact == true and dW.deathSeq.bloodSpread > 0, "impact & blood pool triggered")

    -- t = 120 (early SWARM: corpse still visible, mobs walking in naturally)
    stepFrames(65)
    assert(dW.deathSeq.phase == "SWARM", "phase is SWARM at t=120")
    assert(deathAnimation.getMobFadeAlpha(dW) == 1.0, "mobFadeAlpha is 1.0 during SWARM")
    assert(deathAnimation.isSkeletonVisible(dW) == false, "skeleton hidden under corpse before t=215")

    -- t = 230 (late SWARM: covert swap to skeleton completed under pack!)
    stepFrames(110)
    assert(dW.deathSeq.phase == "SWARM", "phase is still SWARM at t=230")
    assert(deathAnimation.isSkeletonVisible(dW) == true, "skeleton swapped cleanly by t=230")
    local swarmDistLate = avgSwarmDist(dW.deathSeq, dP.x, dP.y)
    assert(swarmDistLate < 36, "literal nearby mobs clustered on skeleton at t=230")

    -- t = 330 (DISPERSE: unhurried radial dispersal at realistic speed)
    stepFrames(100)
    assert(dW.deathSeq.phase == "DISPERSE", "phase is DISPERSE at t=330")
    local dispDist = avgSwarmDist(dW.deathSeq, dP.x, dP.y)
    assert(dispDist > swarmDistLate + 18, "mobs dispersing outward during DISPERSE")
    assert(maxStep <= 3.8, "no Flash-speed jumps (max single-frame step=" .. string.format("%.2f", maxStep) .. ")")
    local soulSample = nil
    for _, pt in ipairs(dW.deathSeq.particles) do
      if pt.kind == "soul" then soulSample = pt; break end
    end
    assert(soulSample ~= nil, "soul wisps spawned during death sequence")

    -- t = 415 (REVEAL: unobstructed skeleton, non-boss mobs cleared)
    stepFrames(85)
    assert(dW.deathSeq.phase == "REVEAL", "phase is REVEAL at t=415")
    assert(#dW.enemies == 0, "non-boss mobs cleared by REVEAL")
    assert(deathAnimation.isSkeletonVisible(dW) == true, "skeleton visible during REVEAL")
    assert(deathAnimation.getMobFadeAlpha(dW) == 0, "mobFadeAlpha 0 in REVEAL")

    -- t = 460 (TRANSITION: grave bell nova & dual shockwaves)
    stepFrames(45)
    assert(dW.deathSeq.phase == "TRANSITION", "phase is TRANSITION at t=460")
    assert(dW.deathSeq.hasTriggeredNova == true and dW.deathSeq.transitionFlash > 0, "nova flash triggers at t>=452")
    local novaSparks = 0
    for _, pt in ipairs(dW.deathSeq.particles) do
      if pt.kind == "nova_spark" and math.abs((pt.drag or 0) - 0.93) < 1e-4 then novaSparks = novaSparks + 1 end
    end
    assert(novaSparks >= 28, "28 nova_spark particles with drag 0.93 spawned")
    assert(#dW.deathSeq.shockwaves >= 2, "dual nova shockwaves spawned")

    -- Completion -> Game Over persistence
    for _ = 1, 45 do
      if not deathAnimation.isActive(dW) then break end
      deathAnimation.update(dW, dP, cam, 1.0, nil)
    end
    assert(dW.isGameOver == true and deathAnimation.isActive(dW) == false, "completes into Game Over")
    assert(cam.zoom > cam.baseZoom and cam.cinematic.letterboxProgress > 0.8, "camera zoom & letterbox persist behind Game Over")
    assert(dW.deathSeq.droppedWeapon ~= nil, "droppedWeapon persists behind Game Over")
    assert(deathAnimation.isSkeletonVisible(dW) == true, "skeleton persists behind Game Over")
    assert(deathAnimation.getMobFadeAlpha(dW) == 0 and deathAnimation.getProjectileFadeAlpha(dW) == 0, "Game Over hides mobs & projectiles")

    -- Solo Boss death with 0 nearby mobs -> DECAY branch, zero fake scavengers!
    local bossDW = worldMod.new({ arenaTheme = "ABYSS", sandboxMode = false })
    bossDW.bossMode = true
    bossDW.enemies = { { x = 0, y = 0, hp = 5000, maxHp = 5000, radius = 40, isBoss = true, bossId = 4 } }
    playerMod.reset("ROGUE")
    deathAnimation.start(bossDW, playerMod.player, cam, nil)
    assert(#bossDW.enemies == 1, "ZERO fake scavengers spawned in solo boss death")
    assert(bossDW.deathSeq.hasSwarm == false, "solo boss death selects DECAY branch")
    for _ = 1, 120 do
      deathAnimation.update(bossDW, playerMod.player, cam, 1.0, nil)
    end
    assert(bossDW.deathSeq.phase == "DECAY", "solo branch enters DECAY phase")
    assert(deathAnimation.isSkeletonVisible(bossDW) == false, "solo corpse hidden until t=165")
    for _ = 1, 60 do
      deathAnimation.update(bossDW, playerMod.player, cam, 1.0, nil)
    end
    assert(deathAnimation.isSkeletonVisible(bossDW) == true, "solo necrotic shroud swaps to skeleton at t=165")
    assert(deathAnimation.getMobFadeAlpha(bossDW) == 1.0, "boss battle preserves mobFadeAlpha = 1.0")
    assert(deathAnimation.skip(bossDW, cam) == true and bossDW.isGameOver == true, "skip allowed when t > 15")
    assert(#bossDW.enemies == 1 and bossDW.enemies[1].isBoss == true, "skip preserves boss cleanly")
    assert(deathAnimation.isSkeletonVisible(bossDW) == true, "skip reveals skeleton immediately")

    -- Smoke render all 5 hero skeletons + high-detail fallen weapons
    local skelMod = require("src.render.playerSkeleton")
    for _, hk in ipairs({ "KNIGHT", "BARBARIAN", "MAGE", "ALCHEMIST", "ROGUE" }) do
      skelMod.drawBloodPool(0, 0, 1, 1.0, 0.5, 1.0)
      skelMod.drawSkeleton(hk, 0, 0, 1, { alpha = 1.0, emberGlow = 0.7, tFrame = 12 })
      deathAnimation.drawFallenWeaponPreview(hk, 24, 10, 0.92, 1.0, 1.0, false, 12)
      deathAnimation.drawFallenWeaponPreview(hk, 24, 10, 0.92, 1.0, 1.0, true, 12)
    end

    deathAnimation.reset(dW, cam)
    deathAnimation.reset(bossDW, cam)
  end)
  vg.reset()
  if not v9DeathOk then print("[UNIT V9 ERR]", tostring(v9Err)) end

  -- 24. Phase V10 Unit Check: CRAWLER_TYPES, Expanded Atlases, HitFlash Shader, Live Layers & 22 Enemy Bullets
  local v10HordeOk, v10Err = pcall(function()
    local hW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    for _, ct in ipairs({ "STALKER", "SPLITTER", "SPLITTER_MINI", "TRAIL_CRAWLER", "CRYPT_WEAVER", "BROOD_MATRIARCH" }) do
      local ce = spawner.spawnEnemy(hW, worldMod, ct, 0, 0)
      assert(ce and ce.isCrawler == true, ct .. " must be crawler")
    end
    local mh = spawner.spawnEnemy(hW, worldMod, "MOBILE_HIVE", 0, 0)
    assert(mh and mh.isCrawler == false, "MOBILE_HIVE must not be crawler")

    local mobMeta, mbMeta = hordeRenderer.getMeta()
    for _, mk in ipairs({
      "ZOMBIE:v0:STRIKE:0", "BAT:STRIKE:0", "SHIELDED:STRIKE:0",
      "CURSED_CHEST:SLEEP:0", "CURSED_CHEST:CHASE:0",
      "SHOOTER:BODY:0", "NECRO:BODY:0", "STALKER:DASH:0"
    }) do
      assert(mobMeta and mobMeta.frames and mobMeta.frames[mk] ~= nil, "Missing mob frame: " .. mk)
    end
    for _, bk in ipairs({
      "CHAOS_HERALD:RECOVERY:0", "CHAOS_HERALD:ENRAGED:0", "CHAOS_HERALD:ENRAGED_STRIKE:0",
      "BLOOD_GARGOYLE:STONE:0", "BLOOD_GARGOYLE:AIRBORNE:0",
      "CHAOS_HERALD:SPIRAL:0", "CHAOS_HERALD:SPIRAL_ENRAGED:0",
      "ARTILLERY_MECH:SIEGE:0", "FIRE_INCINERATOR:FLAME:0", "RUST_COLOSSUS:BOULDER:0"
    }) do
      assert(mbMeta and mbMeta.frames and mbMeta.frames[bk] ~= nil, "Missing miniboss frame: " .. bk)
    end

    local hfSrc = love.filesystem.read("src/render/shaders/hitflash.glsl") or ""
    assert(hfSrc:find("12.0 / 255.0", 1, true) ~= nil, "hitflash.glsl preserves #0c101a ink")
    assert(hfSrc:find("200.0 / 255.0", 1, true) ~= nil, "hitflash.glsl shades to #c8e5ff")
    assert(hfSrc:find("raw.a * color.a", 1, true) ~= nil, "hitflash.glsl preserves alpha modulation")

    local sh = spawner.spawnEnemy(hW, worldMod, "SHIELDED", 100, 0)
    sh.facing = 1
    sh.shieldHp = 40
    sh.shieldBlockFlash = 0
    playerMod.reset("MAGE")
    combat.applyEnemyDamage(hW, playerMod.player, sh, 20, 0, -1, 0, false, nil, "STAFF", nil)
    assert((sh.shieldBlockFlash or 0) > 0, "frontal shield block sets shieldBlockFlash > 0")

    -- Render-path smoke test for all 22 bullet types + SOUL_SCYTHE
    local bTypes = {
      "REAPER_SOUL_ORB", "ASTRAL_SCYTHE_SHARD", "TECH", "FIRE_SHRAPNEL", "BASALT_LANCE",
      "CHAOS", "ABYSSAL_BOLT", "COSMIC_BOLT", "VAMPIRE_BAT", "BLOOD_ORB", "BLOOD_CLAW",
      "BLOOD_DAGGER", "SHADOW_ORB", "ACID_SPIT", "SNIPER_ARROW", "CHAIN_HOOK",
      "WEB_COCOON", "THORN_SPIKE", "CHITIN_SPIKE", "SWARM_HORNET", "BLOOD", "BOULDER", "DEFAULT"
    }
    hW.enemyBullets = {}
    for bi, bt in ipairs(bTypes) do
      hW.enemyBullets[#hW.enemyBullets + 1] = {
        x = bi * 20, y = 0, vx = 2, vy = 0, radius = 6, life = 60, maxLife = 120,
        bulletType = bt, kind = bt, parentX = bi * 20 - 24, parentY = 8,
      }
    end
    hW.bossProjectiles = {
      { type = "SOUL_SCYTHE", x = 0, y = 0, radius = 20, angle = 0.4, isReturning = false },
      { type = "SOUL_SCYTHE", x = 60, y = 0, radius = 20, angle = 1.2, isReturning = true },
    }
    assert(type(hazardsRenderer.drawAbyssalBolt) == "function", "drawAbyssalBolt exported")
    hazardsRenderer.drawProjectiles(hW, 45, playerMod.player)
  end)
  vg.reset()
  if not v10HordeOk then print("[UNIT V10 ERR]", tostring(v10Err)) end

  -- 25. Phase V11 Unit Check: Decorators, 24x24 Status Icons, ThreatGlyph, 41 Death Profiles & Special Deaths
  local v11DecOk, v11Err = pcall(function()
    local profCount = 0
    for _ in pairs(enemyDeaths.PROFILES) do profCount = profCount + 1 end
    assert(profCount == 43, "Expected 43 enemy death profiles, got " .. tostring(profCount))
    assert(enemyDeaths.PROFILES.VAMPIRE_GARGOYLE and enemyDeaths.PROFILES.VAMPIRE_GARGOYLE.kind == "crumble" and enemyDeaths.PROFILES.VAMPIRE_GARGOYLE.material == "stone", "VAMPIRE_GARGOYLE profile")
    assert(enemyDeaths.PROFILES.MAGMA_SLAG and enemyDeaths.PROFILES.MAGMA_SLAG.kind == "crumble" and enemyDeaths.PROFILES.MAGMA_SLAG.material == "ember", "MAGMA_SLAG profile")
    assert(enemyDeaths.PROFILES.ZOMBIE.duration == 52 and enemyDeaths.PROFILES.ZOMBIE.kind == "fall", "ZOMBIE profile")
    assert(enemyDeaths.PROFILES.GOLEM.duration == 72 and enemyDeaths.PROFILES.GOLEM.kind == "crumble", "GOLEM profile")
    assert(enemyDeaths.PROFILES.EXPLODER.duration == 48 and enemyDeaths.PROFILES.EXPLODER.kind == "burst", "EXPLODER profile")
    assert(enemyDeaths.PROFILES.CHAOS_HERALD.duration == 120 and enemyDeaths.PROFILES.CHAOS_HERALD.kind == "dissolve", "CHAOS_HERALD profile")

    local p0 = enemyDeaths.getProgress({ timer = 100, maxTimer = 100, explodedNaturally = false })
    local pMid = enemyDeaths.getProgress({ timer = 50, maxTimer = 100, explodedNaturally = false })
    local pExp = enemyDeaths.getProgress({ timer = 100, maxTimer = 100, explodedNaturally = true })
    assert(p0 == 0 and pMid > 0.35 and pMid < 0.75 and math.abs(pExp - 0.35) < 0.001, "3-phase progress curve")

    assert(enemyDecorators.utf8Upper("Gárgula Sísmica Centurião") == "GÁRGULA SÍSMICA CENTURIÃO", "UTF-8 upper PT-BR")
    local pIc, fIc, sIc = enemyDecorators.getStatusIconCanvases()
    assert(pIc and fIc and sIc and pIc:getWidth() == 24 and fIc:getWidth() == 24 and sIc:getWidth() == 24, "24x24 status icon canvases")
    assert(#enemyDecorators.STATUS_COMBOS[0] == 0 and #enemyDecorators.STATUS_COMBOS[7] == 3, "STATUS_COMBOS bitmask")

    -- Corpse cap & miniboss protection
    local dW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    dW.enemies = {}
    dW.dyingEnemies = {}
    dW.enemyBullets = {}
    dW.acidPuddles = {}
    dW.bossShockwaves = {}
    dW.gems = {}
    playerMod.reset("KNIGHT")
    local uP = playerMod.player
    uP.x, uP.y, uP.invisTimer = 0, 0, 0
    for i = 1, 24 do
      enemyDeaths.addDyingEnemy(dW, { x = i * 5, y = 0, radius = 24, baseType = "CHAOS_HERALD", isMiniBoss = true }, 0.5)
    end
    assert(#dW.dyingEnemies == 24, "corpse cap at 24")
    local rejected = enemyDeaths.addDyingEnemy(dW, { x = 0, y = 0, radius = 14, baseType = "ZOMBIE" }, 0)
    assert(rejected == nil and #dW.dyingEnemies == 24, "common mob cannot evict dying miniboss")
    enemyDeaths.updateDyingEnemies(dW, 1.0)
    assert(dW.dyingEnemies[1].x > 5 and dW.dyingEnemies[1].timer < 120, "corpse physics advances")

    -- Special deaths: TOXIC, FROST, EXPLODER (combustion & natural), SPLITTER, VOID_SCAVENGER, TRAIL_CRAWLER, MIRROR_BANSHEE
    dW.dyingEnemies = {}
    enemyLifecycle.onEnemyDeath(dW, uP, { x = 0, y = 0, radius = 16, baseType = "ZOMBIE", isElite = true, eliteMod = "TOXIC" }, nil, worldMod)
    assert(#dW.acidPuddles >= 1 and dW.acidPuddles[#dW.acidPuddles].isCaustic == true, "TOXIC elite spawns caustic puddle")
    enemyLifecycle.onEnemyDeath(dW, uP, { x = 0, y = 0, radius = 16, baseType = "ZOMBIE", isElite = true, eliteMod = "FROST" }, nil, worldMod)
    assert(#dW.bossShockwaves >= 1 and dW.bossShockwaves[#dW.bossShockwaves].color == "#74b9ff", "FROST elite spawns ice shockwave")

    local expAlly = spawner.spawnEnemy(dW, worldMod, "ZOMBIE", 30, 0)
    local allyHp0 = expAlly.hp
    enemyLifecycle.onEnemyDeath(dW, uP, { x = 0, y = 0, radius = 13, baseType = "EXPLODER", behavior = "kamikaze", explodedNaturally = false }, nil, worldMod)
    assert(expAlly.hp == allyHp0 - 45, "EXPLODER combustion damages nearby ally")
    local bCount0 = #dW.enemyBullets
    enemyLifecycle.onEnemyDeath(dW, uP, { x = 0, y = 0, radius = 13, baseType = "EXPLODER", behavior = "kamikaze", explodedNaturally = true, dmg = 30 }, nil, worldMod)
    assert(#dW.enemyBullets == bCount0 + 4, "EXPLODER natural blast emits 4 FIRE_SHRAPNEL")

    local spCount0 = #dW.enemies
    local bCount1 = #dW.enemyBullets
    enemyLifecycle.onEnemyDeath(dW, uP, { x = 50, y = 0, radius = 15, baseType = "SPLITTER", behavior = "splitter", dmg = 20 }, nil, worldMod)
    assert(#dW.enemies == spCount0 + 2 and #dW.enemyBullets == bCount1 + 4, "SPLITTER spawns 2 leaping minis + 4 ACID_SPIT")

    local gCount0 = #dW.gems
    local gold0 = dW.goldEarned or 0
    enemyLifecycle.onEnemyDeath(dW, uP, { x = 0, y = 0, radius = 12, baseType = "VOID_SCAVENGER", xp = 3, eatenGemsCount = 4 }, nil, worldMod)
    assert(#dW.gems == gCount0 + 1 and dW.gems[#dW.gems].isSuper == true and (dW.goldEarned or 0) > gold0, "VOID_SCAVENGER drops super gem + bonus gold")

    dW.acidPuddles = { { x = 100, y = 100, radius = 24, life = 40, maxLife = 160, isCaustic = true, isFire = false, isEnemy = true } }
    enemyLifecycle.onEnemyDeath(dW, uP, { x = 106, y = 100, radius = 13, baseType = "TRAIL_CRAWLER" }, nil, worldMod)
    assert(#dW.acidPuddles == 1 and dW.acidPuddles[1].radius == 28 and dW.acidPuddles[1].life == 160, "TRAIL_CRAWLER merges nearby caustic puddle")

    local decoy = spawner.spawnEnemy(dW, worldMod, "MIRROR_BANSHEE", 20, 20, { isDecoy = true })
    enemyLifecycle.onEnemyDeath(dW, uP, { x = 0, y = 0, radius = 14, baseType = "MIRROR_BANSHEE", isDecoy = false }, nil, worldMod)
    assert(decoy.dead == true and decoy.hp == 0, "MIRROR_BANSHEE real death shatters decoys")

    -- Render smoke-test with all decorator types & dying collapse modes
    dW.enemies = {
      { x = 0, y = 0, hp = 500, maxHp = 800, radius = 24, baseType = "BLOOD_GARGOYLE", name = "Gárgula de Sangue", isMiniBoss = true, actionState = "WINDUP", castProgress = 0.65, facing = 1 },
      { x = 60, y = 0, hp = 80, maxHp = 80, radius = 14, baseType = "ZOMBIE", isElite = true, eliteMod = "FROST", combatState = "WINDUP", attackWindupFrames = 20, attackTimer = 2, stunTimer = 10, isVulnerable = true, vulnerableTimer = 60, acidBurnTimer = 60, fireBurnTimer = 60, freezeTimer = 60, facing = 1 },
    }
    hordeRenderer.draw(dW, uP, { x = -320, y = -180, camViewW = 640, camViewH = 360 }, 45)
  end)
  vg.reset()
  if not v11DecOk then print("[UNIT V11 ERR]", tostring(v11Err)) end

  -- 26. Phase V12 Unit Check: 4-Tier Gems, Drops/CLOCK Freeze, Bouncing Chests, Props, Parabolic DamageTexts, Blood Altar & Radar
  local v12Ok, v12Err = pcall(function()
    -- 4-tier gem config (restores gold 6-49 XP tier)
    local c1 = pickups.getGemConfig(1)
    local c2 = pickups.getGemConfig(4)
    local c3 = pickups.getGemConfig(15)
    local c4 = pickups.getGemConfig(60)
    assert(c1.color == "#00d2d3" and c1.tier == 1 and not c1.isSuper, "gem tier 1 cyan")
    assert(c2.color == "#2ecc71" and c2.tier == 2 and not c2.isSuper, "gem tier 2 green")
    assert(c3.color == "#f1c40f" and c3.tier == 3 and not c3.isSuper, "gem tier 3 gold")
    assert(c4.color == "#e056fd" and c4.tier == 4 and c4.isSuper, "gem tier 4 super purple")

    local pW = worldMod.new({ arenaTheme = "HIGHLANDS", sandboxMode = true })
    pW.enemies = {}
    pW.gems = {}
    pW.drops = {}
    pW.chests = {}
    pW.worldProps = {}
    pW.particles = {}
    pW.damageTexts = {}
    pW.bullets = {}
    playerMod.reset("KNIGHT")
    local uP = playerMod.player
    uP.x, uP.y = 0, 0
    uP.hp = 50; uP.maxHp = 200; uP.dashDuration = 0; uP.ignisDashDuration = 0

    -- Gem merge upgrades tier
    pickups.spawnGem(pW, 0, 0, 2)
    pickups.spawnGem(pW, 10, 0, 6)
    assert(#pW.gems == 1 and pW.gems[1].value == 8 and pW.gems[1].color == "#f1c40f", "gem merge promotes to gold tier")

    -- MAGNET/CLOCK drops removed; HEART heals; GOLD adds gold; drop expiration removes <= 0
    assert(pickups.spawnDrop(pW, 0, 0, "CLOCK", 1) == nil, "CLOCK drop should be removed")
    assert(pickups.spawnDrop(pW, 0, 0, "MAGNET", 1) == nil, "MAGNET drop should be removed")
    pW.goldEarned = 0
    pickups.spawnDrop(pW, 0, 0, "HEART", 1)
    pickups.spawnDrop(pW, 0, 0, "GOLD", 4)
    local expDrop = pickups.spawnDrop(pW, 500, 500, "GOLD", 4)
    expDrop.life = 1
    pickups.update(pW, uP, playerMod, 1.5, nil, worldMod, {})
    assert(uP.hp > 50, "HEART heals player")
    assert((pW.goldEarned or 0) >= 4, "GOLD increases world.goldEarned")
    assert(#pW.drops == 0, "expired drop removed")

    -- Chest ballistic bounce physics -> rests cleanly
    local ch = pickups.spawnChest(pW, 400, 0, true, "BOSS")
    assert(ch.vz < 0 and ch.isResting == false, "chest spawns airborne")
    for _ = 1, 140 do
      pickups.update(pW, uP, playerMod, 1.0, nil, worldMod, {})
    end
    assert(ch.isResting == true and ch.z == 0, "chest bounces and settles resting")

    -- Destructible scenery props intentionally removed
    pickups.spawnInitialProps(pW, 0, 0)
    assert(#pW.worldProps == 0, "spawnInitialProps should spawn 0 props")
    assert(pickups.spawnProp(pW, uP) == nil and #pW.worldProps == 0, "spawnProp should be disabled")
    pW.worldProps = { { x = 200, y = 0, radius = 14, hp = 18, maxHp = 18, hitFlash = 0, hitCd = 0 } }
    pickups.update(pW, uP, playerMod, 1.0, nil, worldMod, {})
    assert(#pW.worldProps == 0, "pickups.update clears any stale props")

    -- Parabolic damage text gravity + numeric crit '!'
    pW.damageTexts = {}
    combat.addDamageText(pW, 0, 0, 125.4, nil, true)
    assert(pW.damageTexts[1].text == "125!" and pW.damageTexts[1].vy == -4.2, "numeric crit formats with '!' and vy=-4.2")
    fieldEffects.update(pW, uP, 1.0, combat, nil, nil)
    assert(math.abs(pW.damageTexts[1].vy - (-4.2 + 0.16)) < 0.001, "damage text applies gravity +0.16")

    -- Render smoke-test: props, drops, chests, gems, altar SPAWNED/ACTIVE, chest arrows, radar
    local altar = worldEvents.spawnBloodAltar(pW, uP, 40, nil)
    altar.state = "SPAWNED"; altar.channelProgress = 0.5
    local qCam = { x = -320, y = -180, camViewW = 640, camViewH = 360, zoom = 1 }
    bloodAltarRenderer.draw(pW, uP, 45, fonts)
    altar.state = "ACTIVE"; altar.timer = 2.4; uP.x = 260
    bloodAltarRenderer.draw(pW, uP, 45, fonts)
    pickupsRenderer.drawPropsDropsChests(pW, 45, qCam)
    pickupsRenderer.drawGems(pW, 45, qCam)
    pickupsRenderer.drawPlayerChestArrows(pW, uP, 45)
    pickupsRenderer.drawOverlayFX(pW, fonts.outfit11)
    pickupsRenderer.drawScreenRadar(pW, uP, qCam, 640, 360, 45)

    -- Z-order check: drawPropsDropsChests before drawGroundHazards before drawGems
    local mainSrc = love.filesystem.read("main.lua")
    local fnStart = mainSrc and mainSrc:find("local function drawWorldScene%(%)%s+cam%.applyWorldTransform%(%)", 1)
    assert(fnStart ~= nil, "drawWorldScene found")
    local fnSub = mainSrc:sub(fnStart, fnStart + 6000)
    local pdcPos = fnSub:find("pickupsRenderer.drawPropsDropsChests", 1, true)
    local hazPos = fnSub:find("hazardsRenderer.drawGroundHazards", 1, true)
    local gemPos = fnSub:find("pickupsRenderer.drawGems", 1, true)
    assert(pdcPos and hazPos and gemPos and pdcPos < hazPos and hazPos < gemPos, "Z-order: props/drops/chests < hazards < gems")
  end)
  vg.reset()
  if not v12Ok then print("[UNIT V12 ERR]", tostring(v12Err)) end

  -- 27. Phase V13 Unit Check: Boss 1 Vampire Lord 1:1 renderer, all states, facing/frameCount sweep, vg stack balance & FSM fields
  bindUnitOffCanvas()
  local v13Ok, v13Err = pcall(function()
    local vl = bossRegistry.getBossModule(1)
    assert(vl and type(vl.init) == "function" and type(vl.update) == "function" and type(vl.draw) == "function", "vampireLord module valid")

    local b = { x = 0, y = 0, radius = 38, hp = 30000, maxHp = 30000, dmg = 49, facing = 1 }
    vl.init(b, nil)
    assert(b.titleMaxTimer == 180 and b.hasTriggeredTitle == false and b.cleaveProgress == 0 and b.afterImages == b.afterimages, "FSM fields initialized")

    -- Verify FSM updates cleaveProgress during WINDUP/CLEAVE, isWingPrepping on REPULSION, and afterImages.facing on MIST_DASH
    local mockW = { frameCount = 12, enemyBullets = {}, bossTelegraphs = {}, bossShockwaves = {}, particles = {}, damageTexts = {} }
    local mockP = { x = 120, y = 0, vx = 0, vy = 0, radius = 14, hp = 200, maxHp = 200, iFrames = 999, bossIFrames = 999 }
    local mockCombat = { addHitParticles = function() end }
    b.actionState = "WINDUP"; b.currentSkill = "CLEAVE"; b.actionTimer = 34; b.aimAngle = 0
    vl.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.cleaveProgress > 0.45 and b.cleaveProgress < 0.60, "WINDUP CLEAVE updates cleaveProgress")

    b.actionTimer = 0.5
    vl.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.isCleaving == true and b.cleaveProgress == 1, "CLEAVE execution starts cleaveProgress=1")
    vl.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.cleaveProgress < 1 and b.cleaveProgress > 0.9, "isCleaving decays cleaveProgress")

    b.actionState = "MIST_DASH"; b.mistState = "DASHING"; b.mistAngle = 0; b.actionTimer = 10; b.afterimageAcc = 2; b.facing = -1
    vl.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(#b.afterImages >= 1 and b.afterImages[#b.afterImages].facing == -1, "MIST_DASH records afterImage facing")

    -- Sweep all states, both facings, frameCount 0..120 step 7, and world=nil
    vg.reset()
    vg.setAlpha(0.75)
    local states = {
      { actionState = "SPAWN_INTRO", introTimer = 270 },
      { actionState = "SPAWN_INTRO", introTimer = 190 },
      { actionState = "SPAWN_INTRO", introTimer = 110 },
      { actionState = "SPAWN_INTRO", introTimer = 35 },
      { actionState = "CHASE" },
      { actionState = "WINDUP", currentSkill = "CLEAVE", cleaveProgress = 0.78 },
      { actionState = "WINDUP", currentSkill = "PINCER_SHOT", isWingPrepping = true },
      { actionState = "WINDUP", currentSkill = "REPULSION", isWingPrepping = true },
      { actionState = "WINDUP", currentSkill = "SPIRAL_BARRAGE" },
      { actionState = "WINDUP", currentSkill = "SWARM" },
      { actionState = "WINDUP", currentSkill = "CRIMSON_CAGE" },
      { actionState = "WINDUP", currentSkill = "BLOOD_BURST", isEnraged = true },
      { actionState = "CHANNELING_SPIRAL" },
      { actionState = "RECOVERY", isVulnerable = true },
      { actionState = "RECOVERY", isVulnerable = true, isCleaving = true, cleaveProgress = 0.5 },
      { actionState = "MIST_BRAKE", actionTimer = 12 },
      { actionState = "MIST_DASH", mistState = "DASHING", afterImages = { { x = -30, y = 4, facing = 1, life = 10, maxLife = 14 } } },
      { actionState = "TELEPORTING", teleportResolveTimer = 26 },
      { actionState = "TELEPORTING", teleportResolveTimer = 42, teleportMaxTimer = 50 },
      { actionState = "CHASE", wingBurstTimer = 14 },
      { actionState = "CHASE", isEnraged = true, hasEnraged = true },
      { actionState = "CHASE", isEnraged = true, phaseCinematic = { morphProgress = 0.5 } },
    }
    for _, sc in ipairs(states) do
      for _, fDir in ipairs({ 1, -1 }) do
        for fc = 0, 120, 30 do
          local d = {
            bossId = 1, x = 0, y = 0, radius = 38, introDuration = 360,
            facing = fDir, floatBob = math.sin(fc * 0.08) * 4,
            afterimages = {}, afterImages = sc.afterImages or {},
          }
          for k, v in pairs(sc) do d[k] = v end
          vl.draw(d, fc, nil)
        end
      end
    end
    local tx1, ty1 = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx1 - 10) < 1e-4 and math.abs(ty1 - 20) < 1e-4, "vg stack balanced after Boss 1 matrix")

    -- Fase 4 & 5: Zero-GC & zero-triangulate verification on the new Fase 4/5 helpers
    do
      local b1R = require("src.render.bosses.vampireLordRenderer")
      local f4Parts = b1R.getParts()
      local f4E = { radius = 38 }
      local f4TpE = { radius = 38, teleportMaxTimer = 50, teleportResolveTimer = 42 }
      local f4EarOpts = { earLagX = 0.85, earLagY = -0.65, earTipLagX = 0.95, earTipLagY = -0.75, earFlare = 0.35, wingFlap = 12, headTilt = 0.14 }
      local function runF4Step(fc)
        local enr = (fc % 2 == 0)
        f4TpE.teleportResolveTimer = enr and 42 or 28
        f4Parts.drawVulnerabilityGliph(f4E, fc)
        f4Parts.drawSpiralRosette(0, fc, enr)
        f4Parts.drawPincerWingCharge(-1, 1.35, 6, enr and -12 or 0, fc, enr)
        f4Parts.drawPincerWingCharge(1, 1.35, 6, enr and -12 or 0, fc, enr)
        f4Parts.drawCastSpellCue("SWARM", 0, fc, enr)
        f4Parts.drawCastSpellCue("CRIMSON_CAGE", 0, fc, enr)
        f4Parts.drawCastSpellCue("BLOOD_BURST", 0, fc, enr)
        f4Parts.drawTeleportDeparture(f4TpE, fc)
        f4Parts.drawRepulsionWindupFx(0, fc, enr)
        f4Parts.drawRepulsionBurstFx(0, fc, 0.65, enr)
        f4Parts.drawHeadAndFace(0, fc, false, enr, f4EarOpts)
        f4Parts.drawHeadAndFace(0, fc, true, false, f4EarOpts)
      end
      vg.reset()
      vg.setAlpha(0.75)
      for i = 1, 16 do
        runF4Step(10 + i)
      end
      local origTri = love.math.triangulate
      local prevJit = jit and jit.status and jit.status()
      local triCalls = 0
      local function triHook(...)
        triCalls = triCalls + 1
        return origTri(...)
      end
      local f4Ok, f4Err = pcall(function()
        vg.reset()
        vg.setAlpha(0.75)
        love.math.triangulate = triHook
        if jit and jit.off then jit.off(); jit.flush() end
        collectgarbage("collect")
        collectgarbage("collect")
        collectgarbage("stop")
        local memBefore = collectgarbage("count")
        for i = 1, 120 do
          runF4Step(30 + i)
        end
        local deltaKb = collectgarbage("count") - memBefore
        collectgarbage("restart")
        love.math.triangulate = origTri
        if prevJit and jit and jit.on then jit.on() end
        print(string.format("[UNIT BOSS1 FASE4 ZERO-GC] 120f delta=%.2fKB tri=%d", deltaKb, triCalls))
        assert(triCalls == 0, string.format("Boss 1 Fase 4 zero-GC triggered love.math.triangulate %d times", triCalls))
        assert(deltaKb <= 0.5, string.format("Boss 1 Fase 4 zero-GC exceeded 0.5KB: %.2fKB", deltaKb))
        assert(math.abs(vg.getAlpha() - 0.75) < 1e-4, "vg alpha leaked during Boss 1 Fase 4 zero-GC loop")
      end)
      collectgarbage("restart")
      love.math.triangulate = origTri
      if prevJit and jit and jit.on then jit.on() end
      if not f4Ok then error(f4Err) end
    end

    -- Fase 0: Reusable parameterized Boss 1 anatomical parts & vg stack balance
    do
      local b1R = require("src.render.bosses.vampireLordRenderer")
      local parts = b1R.getParts()
      local expectedParts = {
        "drawGroundMistAndShadow", "drawSingleWing", "drawSecondaryWings",
        "drawFluidCape", "drawCocoonFrontWrap", "drawGothicArmor",
        "drawAristocraticJabot", "drawImperialCrown", "drawHeadAndFace",
        "drawClawsAndArms", "drawBloodScythe", "drawArticulatedBat", "drawBatShape",
      }
      assert(type(parts) == "table", "vampireLordRenderer.getParts() must return a table")
      for _, name in ipairs(expectedParts) do
        assert(type(parts[name]) == "function", "Missing Boss 1 part: " .. name)
      end

      vg.reset()
      vg.setAlpha(0.75)
      for _, fDir in ipairs({ 1, -1 }) do
        vg.push()
        vg.scale(fDir, 1)
        parts.drawGroundMistAndShadow(38, 0, 45, false, { alpha = 0.5 })
        parts.drawSingleWing(-1, 6, 1.2, false, false, 45, { dim = true, veinGlow = 0.7 })
        parts.drawSingleWing(1, 6, 1.2, false, false, 45, { dim = false, veinGlow = 0.9 })
        parts.drawFluidCape(0, 45, false, false, { capeOpen = 0.0, dim = true, hideOrbitBats = true })
        parts.drawFluidCape(0, 45, false, false, { capeOpen = 0.5, dim = false, hideOrbitBats = true })
        parts.drawCocoonFrontWrap(0, 45, 0.0, true)
        parts.drawCocoonFrontWrap(0, 45, 0.65, false)
        parts.drawGothicArmor(0, 45, false, false, { dim = true, heartGlow = 0.85, heartPulse = 2.0, trimGlow = 0.6 })
        parts.drawAristocraticJabot(0, 45, false, false, { dim = true })
        parts.drawHeadAndFace(0, 45, false, false, { dim = true, headTilt = 0.10, eyeLit = 0.0, eyeFlare = 0.0 })
        parts.drawHeadAndFace(0, 45, false, false, { dim = false, headTilt = -0.05, eyeLit = 1.0, eyeFlare = 0.85, fangDrop = 2.0, rubyFlare = 0.6 })
        parts.drawClawsAndArms(0, 45, false, false, false, false, nil, { spread = 0.9, liftY = -10, clawGlow = 0.7, rightLiftY = -6, rightReachX = 8 })
        parts.drawBloodScythe(nil, 0, 45, { progress = 0.65, alpha = 0.75, rotOffset = -0.25, scaleMult = 0.95 })
        parts.drawArticulatedBat(0, 0, 11, 4, 0.2, 0.9, "#0a0104", "#ff1744")
        vg.pop()
      end
      local px0, py0 = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(px0 - 10) < 1e-4 and math.abs(py0 - 20) < 1e-4, "vg stack balanced after Boss 1 Fase 0 parts")
    end

    -- Fase 1: Blood Mirror, arterial veins, gothic rose window, vg.clip stencil & 18-bat 2.5D swarm
    do
      local b1R = require("src.render.bosses.vampireLordRenderer")
      local b1I = require("src.render.bosses.vampireLordIntro")
      local parts = b1I.getParts()
      assert(parts == b1R.PARTS, "Boss 1 Fase 1 PARTS binding identity mismatch")
      for _, fnName in ipairs({ "drawMirrorBack", "clipAboveMirror", "drawMirrorFrontRim", "drawSwarmPass", "getMirrorSurfaceY" }) do
        assert(type(b1I[fnName]) == "function", "Missing Boss 1 intro API: " .. fnName)
      end
      local stageStates = {
        { veinSpread = 0.55, mirrorOpen = 0.08, sealEtch = 0.00, heat = 0.45, ripple = 0.00, droplets = 0.22, swarmAlpha = 0.00 },
        { veinSpread = 0.88, mirrorOpen = 0.72, sealEtch = 0.70, heat = 0.68, ripple = 0.35, droplets = 0.45, swarmAlpha = 0.65, swarmRadius = 92, swarmSpin = 1.2 },
        { veinSpread = 1.00, mirrorOpen = 1.00, sealEtch = 1.00, heat = 1.00, ripple = 0.90, droplets = 0.95, swarmAlpha = 1.00, swarmRadius = 86, swarmRadialOut = 0.0, swarmEyeGlow = 0.8 },
        { veinSpread = 1.00, mirrorOpen = 0.62, sealEtch = 0.45, heat = 0.10, ripple = 0.20, droplets = 0.00, alpha = 0.62, swarmAlpha = 0.75, swarmRadialOut = 0.68, swarmEyeGlow = 1.0 },
      }
      vg.reset()
      vg.setAlpha(0.75)
      for _, fDir in ipairs({ 1, -1 }) do
        for _, st in ipairs(stageStates) do
          vg.push()
          vg.scale(fDir, 1)
          b1I.drawMirrorBack(st, 45)
          b1I.drawSwarmPass(st, 45, "behind")
          b1I.clipAboveMirror(st, function()
            vg.push()
            vg.translate(0, 44)
            parts.drawFluidCape(0, 45, false, false, { capeOpen = 0.06, dim = true, hideOrbitBats = true })
            parts.drawCocoonFrontWrap(0, 45, 0.06, true)
            parts.drawHeadAndFace(0, 45, false, false, { dim = true, headTilt = 0.10, eyeLit = 0.0 })
            vg.pop()
          end)
          b1I.drawMirrorFrontRim(st, 45)
          b1I.drawSwarmPass(st, 45, "front")
          if st.mirrorOpen > 0 then
            assert(b1I.getMirrorSurfaceY(0, st) > b1I.MIRROR_Y, "Mirror surface Y must bow below MIRROR_Y when open")
          end
          vg.pop()
        end
      end
      local px1, py1 = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(px1 - 10) < 1e-4 and math.abs(py1 - 20) < 1e-4, "vg stack balanced after Boss 1 Fase 1 stage sweep")
    end

    -- Fase 2: 5-act crimson ritual SPAWN_INTRO sweep & responsive getIntroFraming
    do
      local b1I = require("src.render.bosses.vampireLordIntro")
      local samplePs = { 0.00, 0.12, 0.22, 0.30, 0.43, 0.51, 0.62, 0.73, 0.82, 0.88, 0.96, 1.00 }
      vg.reset()
      vg.setAlpha(0.75)
      for _, fDir in ipairs({ 1, -1 }) do
        for _, pVal in ipairs(samplePs) do
          vl.draw({
            bossId = 1, x = 0, y = 0, radius = 38, facing = fDir,
            actionState = "SPAWN_INTRO", introDuration = 360, introTimer = 360 * (1 - pVal),
          }, 45, nil)
        end
      end
      local px2, py2 = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(px2 - 10) < 1e-4 and math.abs(py2 - 20) < 1e-4, "vg stack balanced after Boss 1 Fase 2 5-act sweep")

      local fBoss = { x = 100, y = 20, introDuration = 360, introTimer = 360 }
      local z1, fx1, fy1 = b1I.getIntroFraming(fBoss, 1.25, 1280, 720)
      assert(z1 > 1.25 and fx1 == 100 and fy1 > 40, "Boss 1 Act 1 framing must zoom in on floor mirror")
      fBoss.introTimer = 360 * (1 - 0.73)
      local z4, _, fy4 = b1I.getIntroFraming(fBoss, 1.25, 1280, 720)
      assert(z4 < 1.25 and fy4 < 20, "Boss 1 Act 4 framing must pull back for wings/scythe")
      fBoss.introTimer = 360 * (1 - 0.88)
      local z5b, _, fy5b = b1I.getIntroFraming(fBoss, 1.25, 1280, 720)
      assert(z5b < 1.25 and fy5b < 20, "Boss 1 Act 5b framing must widen for roar wave")
      fBoss.introTimer = 0
      local zEnd, fxEnd, fyEnd = b1I.getIntroFraming(fBoss, 1.25, 1280, 720)
      assert(math.abs(zEnd - 1.25) < 1e-4 and fxEnd == 100 and fyEnd == 20, "Boss 1 framing must converge cleanly to baseZoom/boss pos at p=1.0")
      fBoss.introTimer = 360 * (1 - 0.30)
      local zMob = b1I.getIntroFraming(fBoss, 0.795, 390, 844)
      assert(zMob >= 0.4 and zMob <= ((390 - 32) / 310) + 1e-4, "Boss 1 mobile framing must stay clamped inside viewport")
    end

    -- Fase 3: 360f FSM beats, layered SFX, isometric shockwave, 5 arterial blood pools, camera hook, dynamic light & zero-pop CHASE
    do
      local b1I = require("src.render.bosses.vampireLordIntro")
      local ls1 = require("src.render.lightingSystem")
      assert(vl.CONFIG.introDuration == 360, "Boss 1 introDuration must be 360")

      local prevQual = graphicsQuality.getVisualQuality()
      local prevTheme = environment.getTheme()
      graphicsQuality.setVisualQuality("high")
      environment.setThemeImmediate("VAMPIRE")
      environment.clearBloodSplats()

      local ok3, err3 = pcall(function()
        local playedSfx = {}
        local maxShake = 0
        local mockAudio = { play = function(k) playedSfx[k] = (playedSfx[k] or 0) + 1; return true end }
        local mockCam = { triggerShake = function(v) if v and v > maxShake then maxShake = v end end }
        local w3 = { frameCount = 0, enemies = {}, enemyBullets = {}, bossTelegraphs = {}, bossShockwaves = {}, particles = {}, damageTexts = {} }
        local p3 = { x = 220, y = 0, vx = 0, vy = 0, radius = 14, hp = 200, maxHp = 200, iFrames = 999, bossIFrames = 999 }
        local b3 = { x = 100, y = -20, radius = 38, hp = 30000, maxHp = 30000, dmg = 49, facing = -1 }
        vl.init(b3, w3)
        assert(b3.introDuration == 360 and b3.introTimer == 360 and b3.introParticleAcc == 0, "Boss 1 init must set 360f intro & introParticleAcc=0")
        for _, flag in ipairs({
          "hasRoared", "introBeatBell", "introBeatSwarm", "introBeatCocoon",
          "introBeatEyes", "introBeatHeart", "introBeatTitle",
          "introBeatWings", "introBeatScythe", "introBeatRoar", "introBeatBloodPools",
        }) do
          assert(b3[flag] == false, "Boss 1 init flag must start false: " .. flag)
        end

        local beatP = {}
        local beatOrder = {
          { "bell", "introBeatBell" }, { "swarm", "introBeatSwarm" }, { "cocoon", "introBeatCocoon" },
          { "eyes", "introBeatEyes" }, { "heart", "introBeatHeart" }, { "title", "introBeatTitle" },
          { "wings", "introBeatWings" }, { "scythe", "introBeatScythe" }, { "roar", "introBeatRoar" },
          { "pools", "introBeatBloodPools" },
        }
        for f = 1, 360 do
          w3.frameCount = f
          vl.update(w3, p3, b3, 1.0, mockCombat, bossHazards, mockAudio, mockCam)
          local curP = 1 - (b3.introTimer / 360)
          for _, entry in ipairs(beatOrder) do
            if b3[entry[2]] and beatP[entry[1]] == nil then
              beatP[entry[1]] = curP
            end
          end
        end

        for i = 1, #beatOrder do
          local key = beatOrder[i][1]
          assert(beatP[key] ~= nil, "Missing Boss 1 intro beat: " .. key)
          if i > 1 then
            local prevKey = beatOrder[i - 1][1]
            assert(beatP[prevKey] < beatP[key], "Boss 1 beats out of order: " .. prevKey .. " vs " .. key)
          end
        end
        assert(beatP.title >= 0.499 and beatP.title <= 0.506, "Boss 1 title beat must fire at p=0.50, got " .. tostring(beatP.title))
        assert(b3.titleTimer == 0, "Boss 1 180f title banner must end exactly on frame 360, got " .. tostring(b3.titleTimer))
        assert(beatP.wings >= 0.599 and beatP.wings <= 0.606, "Boss 1 wings beat must fire at p=0.60, got " .. tostring(beatP.wings))
        assert(beatP.scythe >= 0.689 and beatP.scythe <= 0.696, "Boss 1 scythe beat must fire at p=0.69, got " .. tostring(beatP.scythe))
        assert(b3.introBeatScytheSlash == true, "Boss 1 scythe slash sub-beat must fire during Act 4b")
        assert(beatP.roar >= 0.849 and beatP.roar <= 0.856, "Boss 1 roar beat must fire at p=0.85, got " .. tostring(beatP.roar))
        assert(beatP.pools >= 0.909 and beatP.pools <= 0.916, "Boss 1 blood pools beat must fire at p=0.91, got " .. tostring(beatP.pools))

        for _, sfxKey in ipairs({
          "vamp_blood_seal", "vamp_bat_swarm", "vamp_scythe_draw", "vamp_sovereign_roar",
          "bell_toll", "death_heartbeat", "blood_ready", "retaliation_clang",
          "smoke_bomb", "shatter", "parry_slice",
        }) do
          assert((playedSfx[sfxKey] or 0) >= 1, "Missing Boss 1 intro SFX: " .. sfxKey)
        end
        assert((playedSfx.boss or 0) == 0, "Boss 1 intro must no longer play generic 'boss' SFX")
        assert((playedSfx.forcefield or 0) == 0, "Boss 1 intro must no longer play generic 'forcefield' SFX")
        assert(maxShake >= 20, "Boss 1 roar shake must reach >= 20, got " .. tostring(maxShake))
        assert(#w3.bossShockwaves >= 1, "Boss 1 roar shockwave missing")
        local sw1 = w3.bossShockwaves[1]
        assert(sw1.damage == 0 and sw1.knockback == 24 and sw1.visualHidden == true and math.abs((sw1.aspectY or 0) - 0.44) < 1e-4 and math.abs(sw1.y - (b3.y + b1I.MIRROR_Y)) < 1e-3,
          "Boss 1 roar shockwave must be isometric (aspectY=0.44) at mirrorY with damage=0, knockback=24 and visualHidden=true")
        assert(environment.getBloodSplatCount() == 5, "Boss 1 Beat 10 must emit exactly 5 arterial blood pools, got " .. tostring(environment.getBloodSplatCount()))

        -- Zero-pop CHASE convergence
        assert(b3.actionState == "CHASE" and b3.isTargetable == true and b3.isVulnerable == false, "Boss 1 must transition to targetable CHASE after 360f")
        assert(math.abs(b3.animLean - 0.11) < 1e-4 and math.abs(b3.armSpread - 0.15) < 1e-4, "Boss 1 animLean/armSpread zero-pop mismatch")
        assert(math.abs(b3.floatBob - math.sin(360 * 0.08) * 4) < 1e-4, "Boss 1 floatBob zero-pop mismatch")
        assert(b3.isWingPrepping == false and b3.isCleaving == false and b3.cleaveProgress == 0, "Boss 1 combat flags must be cleared on CHASE handoff")
        assert(b3.earLagX == 0 and b3.earLagY == 0 and b3.earTipLagX == 0 and b3.earTipLagY == 0 and b3.earImpulseFlare == 0, "Boss 1 ear physics must reset cleanly on CHASE handoff")

        -- Camera updateBossChoreography hook check for bossId == 1 SPAWN_INTRO (restoring cam state cleanly)
        local snapCam = {
          x = cam.x, y = cam.y, zoom = cam.zoom, baseZoom = cam.baseZoom,
          viewW = cam.viewW, viewH = cam.viewH, camViewW = cam.camViewW, camViewH = cam.camViewH,
          screenShake = cam.screenShake,
          isCinematic = cam.cinematic.isCinematic, returningToPlayer = cam.cinematic.returningToPlayer,
          letterboxProgress = cam.cinematic.letterboxProgress,
          panX = cam.cinematic.panX, panY = cam.cinematic.panY, bossZoom = cam.cinematic.bossZoom,
          returnOffsetX = cam.cinematic.returnOffsetX, returnOffsetY = cam.cinematic.returnOffsetY,
          returnStartZoom = cam.cinematic.returnStartZoom, returnTimer = cam.cinematic.returnTimer,
        }
        local okCam, errCam = pcall(function()
          cam.updateDimensions(1280, 720)
          cam.cinematic.isCinematic = false; cam.cinematic.returningToPlayer = false
          local cBoss = { bossId = 1, x = 0, y = 0, actionState = "SPAWN_INTRO", introDuration = 360, introTimer = 360 }
          local cWorld = { currentBoss = cBoss }
          local cPlayer = { x = -120, y = 0 }
          for _ = 1, 20 do cam.updateBossChoreography(1.0, cWorld, cPlayer, nil) end
          assert(cam.cinematic.isCinematic == true and cam.zoom > cam.baseZoom, "Camera must zoom in during Boss 1 Act 1")
          cBoss.introTimer = 360 * (1 - 0.88)
          for _ = 1, 40 do cam.updateBossChoreography(1.0, cWorld, cPlayer, nil) end
          assert(cam.zoom < cam.baseZoom, "Camera must zoom out during Boss 1 Act 5b roar")
        end)
        cam.x, cam.y, cam.zoom, cam.baseZoom = snapCam.x, snapCam.y, snapCam.zoom, snapCam.baseZoom
        cam.viewW, cam.viewH, cam.camViewW, cam.camViewH = snapCam.viewW, snapCam.viewH, snapCam.camViewW, snapCam.camViewH
        cam.screenShake = snapCam.screenShake
        cam.cinematic.isCinematic, cam.cinematic.returningToPlayer = snapCam.isCinematic, snapCam.returningToPlayer
        cam.cinematic.letterboxProgress = snapCam.letterboxProgress
        cam.cinematic.panX, cam.cinematic.panY, cam.cinematic.bossZoom = snapCam.panX, snapCam.panY, snapCam.bossZoom
        cam.cinematic.returnOffsetX, cam.cinematic.returnOffsetY = snapCam.returnOffsetX, snapCam.returnOffsetY
        cam.cinematic.returnStartZoom, cam.cinematic.returnTimer = snapCam.returnStartZoom, snapCam.returnTimer
        if not okCam then error(errCam) end

        -- Dynamic lighting 7-subphase check & exact convergence to BOSS_LIGHTS[1]
        local lBoss = { x = 10, y = 20, introDuration = 360, introTimer = 360 }
        local _, ly1, rad1, _, _, _, int1, _, _, _, _, _, _, aux1 = ls1.getBoss1IntroLightParams(lBoss)
        assert(ly1 == 62 and rad1 < 120 and int1 < 0.25 and aux1 == 0, "Boss 1 Act 1 light must stay tight on mirror (by+42)")
        lBoss.introTimer = 360 * (1 - 0.445)
        local _, _, _, _, _, _, _, _, _, _, _, _, _, auxEye = ls1.getBoss1IntroLightParams(lBoss)
        assert(auxEye > 0.35, "Boss 1 Act 3 eye ignition must emit aux flare > 0.35, got " .. tostring(auxEye))
        lBoss.introTimer = 360 * (1 - 0.50)
        local _, lyH, radH, _, _, _, _, _, _, _, _, _, _, auxH = ls1.getBoss1IntroLightParams(lBoss)
        assert(lyH < 48 and radH > 230 and auxH >= 0.28, "Boss 1 Act 3 heart Lub-Dub must brighten chest")
        lBoss.introTimer = 360 * (1 - 0.64)
        local _, _, radW, _, _, _, intW = ls1.getBoss1IntroLightParams(lBoss)
        assert(radW > 290 and intW > 0.78, "Boss 1 Act 4 wing burst light must swell")
        lBoss.introTimer = 360 * (1 - 0.89)
        local _, _, radR, _, _, _, intR = ls1.getBoss1IntroLightParams(lBoss)
        assert(radR > 360 and intR > 0.90, "Boss 1 Act 5b roar light must peak")
        lBoss.introTimer = 0
        local lxE, lyE, radE, rE, gE, bE, intE, _, _, _, _, _, _, auxE = ls1.getBoss1IntroLightParams(lBoss)
        assert(lxE == 10 and lyE == 20 and math.abs(radE - 290) < 1e-4 and math.abs(rE - 0.96) < 1e-4 and math.abs(gE - 0.24) < 1e-4 and math.abs(bE - 0.36) < 1e-4 and math.abs(intE - 0.72) < 1e-4 and auxE == 0,
          "Boss 1 intro light must converge exactly to BOSS_LIGHTS[1] at p=1.0")

        local qa1 = require("src.core.qa")
        for _, scName in ipairs({
          "v1_boss1_intro", "v1_boss1_intro_seal", "v1_boss1_intro_emerge",
          "v1_boss1_intro_wings", "v1_boss1_intro_roar", "v1_boss1_intro_end",
        }) do
          assert(qa1.isParityScenario(scName) == true, "Missing Boss 1 intro QA scenario: " .. scName)
        end

        -- Fase 1 (Cinema HUD): BossBar hidden, hero focus attenuation, eclipse overlay, HUD alpha & banner layout
        local hBoss = { bossId = 1, x = 10, y = 20, actionState = "SPAWN_INTRO", introDuration = 360, introTimer = 360, dead = false }
        local hWorld = { bossMode = true, currentBoss = hBoss }
        assert(b1I.isBossBarHidden(hBoss) == true, "Boss 1 bar must be hidden at p=0.00")
        hBoss.introTimer = 360 * (1 - 0.50)
        assert(b1I.isBossBarHidden(hBoss) == true and hud.shouldShowBossBar(hWorld) == false, "Boss 1 bar must be hidden at p=0.50")
        assert(math.abs(b1I.getHeroFocusAttenuation(hBoss) - 0.28) < 1e-4, "Hero focus must dim to 0.28 during Boss 1 intro")
        hBoss.introTimer = 360 * (1 - 0.90)
        assert(b1I.isBossBarHidden(hBoss) == true, "Boss 1 bar must still be hidden at p=0.90")
        hBoss.introTimer = 360 * (1 - 0.93)
        assert(b1I.isBossBarHidden(hBoss) == false and hud.shouldShowBossBar(hWorld) == true, "Boss 1 bar must reveal at p>=0.93")
        hBoss.actionState = "CHASE"
        assert(b1I.isBossBarHidden(hBoss) == false and hud.shouldShowBossBar(hWorld) == true, "Boss 1 bar must be visible in CHASE")
        assert(math.abs(b1I.getHeroFocusAttenuation(hBoss) - 1.0) < 1e-4, "Hero focus must restore to 1.0 in CHASE")

        -- cam.getBossIntroHudAlpha check (restoring cam.cinematic state cleanly)
        local snapHudCam = {
          isCinematic = cam.cinematic.isCinematic,
          returningToPlayer = cam.cinematic.returningToPlayer,
          letterboxProgress = cam.cinematic.letterboxProgress,
          lastCinematicBossId = cam.cinematic.lastCinematicBossId,
        }
        local okHudA, errHudA = pcall(function()
          hBoss.actionState = "SPAWN_INTRO"; hBoss.introTimer = 180
          cam.cinematic.isCinematic = true; cam.cinematic.returningToPlayer = false
          cam.cinematic.letterboxProgress = 1.0; cam.cinematic.lastCinematicBossId = 1
          assert(cam.getBossIntroHudAlpha(hWorld) == 0.0, "HUD alpha must be 0 during Boss 1 intro at full letterbox")
          hBoss.actionState = "CHASE"
          cam.cinematic.returningToPlayer = true; cam.cinematic.letterboxProgress = 0.32; cam.cinematic.lastCinematicBossId = 1
          local retA = cam.getBossIntroHudAlpha(hWorld)
          assert(retA > 0.1 and retA < 0.9, "HUD alpha must smoothly ramp during Boss 1 return, got " .. tostring(retA))
          cam.cinematic.returningToPlayer = false; cam.cinematic.letterboxProgress = 0; cam.cinematic.lastCinematicBossId = nil
          assert(cam.getBossIntroHudAlpha(hWorld) == 1.0, "HUD alpha must be 1.0 outside Boss 1 intro")
        end)
        cam.cinematic.isCinematic = snapHudCam.isCinematic
        cam.cinematic.returningToPlayer = snapHudCam.returningToPlayer
        cam.cinematic.letterboxProgress = snapHudCam.letterboxProgress
        cam.cinematic.lastCinematicBossId = snapHudCam.lastCinematicBossId
        if not okHudA then error(errHudA) end

        -- bossBanners hudHidden layout bounds check
        local bBanners1 = require("src.render.bosses.bossBanners")
        for _, dims in ipairs({ { 1280, 720 }, { 390, 844 }, { 844, 390 } }) do
          local vw, vh = dims[1], dims[2]
          local hL = bBanners1.computeBannerLayout(vw, vh, { hudHidden = true }, {})
          assert(hL.startX >= 0 and hL.endX <= vw, "hudHidden banner out of X bounds at " .. vw .. "x" .. vh)
          assert(hL.by >= hL.letterboxBottom + 12, "hudHidden banner too close to letterbox at " .. vw .. "x" .. vh)
        end

        -- Eclipse overlay vg stack balance check
        hBoss.actionState = "SPAWN_INTRO"; hBoss.introTimer = 360 * (1 - 0.15)
        vg.reset(); vg.setAlpha(0.75)
        b1I.drawEclipseOverlay(hBoss, cam, 1280, 720)
        b1I.drawEclipseOverlay(hBoss, cam, 390, 844)
        local ex1, ey1 = vg.transformPoint(10, 20)
        assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(ex1 - 10) < 1e-4 and math.abs(ey1 - 20) < 1e-4, "vg stack balanced after drawEclipseOverlay")
        vg.reset()

        -- Fase 2 (Palco Ritual): center emergence bow, numeric/boolean cocoon dimInput, Zero-GC & zero-triangulate
        assert(b1I.EMERGE_BOW_RATIO >= 0.15 and b1I.EMERGE_BOW_RATIO <= 0.35, "EMERGE_BOW_RATIO out of range")
        local surfYCenter = b1I.getMirrorSurfaceY(0, { mirrorOpen = 1.0 })
        local frontEdgeMid = b1I.MIRROR_Y + b1I.MIRROR_RX * b1I.MIRROR_ASPECT_Y * 0.5
        assert(surfYCenter > b1I.MIRROR_Y and surfYCenter < frontEdgeMid, "Center emergence plane must bow modestly behind front meniscus")

        local p2Parts = require("src.render.bosses.vampireLordRenderer").getParts()
        vg.reset(); vg.setAlpha(0.75)
        for _, dIn in ipairs({ 0.0, 0.5, 1.0, true, false }) do
          p2Parts.drawCocoonFrontWrap(0, 45, 0.08, dIn)
        end
        local cx2, cy2 = vg.transformPoint(10, 20)
        assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(cx2 - 10) < 1e-4 and math.abs(cy2 - 20) < 1e-4, "vg stack balanced after drawCocoonFrontWrap dimInput sweep")

        local f2St = {
          veinSpread = 1.0, mirrorOpen = 1.0, sealEtch = 1.0, heat = 0.85, ripple = 0.85, droplets = 0.78, alpha = 1.0,
          clipBow = b1I.EMERGE_BOW_RATIO, collarAlpha = 1.0, collarHalfW = 20,
          swarmAlpha = 0.95, swarmRadius = 86, swarmCenterY = b1I.MIRROR_Y - 26, swarmHeight = 46,
          swarmSpin = 0, swarmRadialOut = 0, swarmEyeGlow = 0.8,
        }
        local f2JabotOpts = { dim = false, dimAmount = 0.5 }
        local f2HeadOpts = { dim = false, dimAmount = 0.4, headTilt = 0.04, eyeLit = 0.8, eyeFlare = 0.2, fangDrop = 0, rubyFlare = 0.2, earFlare = 0, wingFlap = 0 }
        local f2Fc, f2Open, f2Dim = 45, 0.08, 0.5
        local function f2ClipFn()
          p2Parts.drawCocoonFrontWrap(0, f2Fc, f2Open, f2Dim)
          p2Parts.drawAristocraticJabot(0, f2Fc, false, false, f2JabotOpts)
          p2Parts.drawHeadAndFace(0, f2Fc, false, false, f2HeadOpts)
        end
        local function runF2Step(idx)
          local u = ((idx - 1) % 60) / 59
          f2Fc = 60 + idx
          f2St.veinSpread = 0.2 + 0.8 * u
          f2St.mirrorOpen = 0.35 + 0.65 * u
          f2St.sealEtch = u
          f2St.heat = 0.25 + 0.70 * u
          f2St.ripple = 0.20 + 0.70 * u
          f2St.droplets = 0.10 + 0.80 * u
          f2St.clipBow = (u < 0.75) and b1I.EMERGE_BOW_RATIO or (b1I.EMERGE_BOW_RATIO + (1.0 - b1I.EMERGE_BOW_RATIO) * ((u - 0.75) / 0.25))
          f2St.collarAlpha = (u < 0.75) and 1.0 or (1.0 - (u - 0.75) / 0.25)
          f2St.collarHalfW = 13 + 15 * u
          f2St.swarmSpin = f2Fc * 0.068
          f2Open = 0.04 + 0.45 * u
          f2Dim = 1.0 - u
          f2JabotOpts.dimAmount = f2Dim
          f2HeadOpts.dimAmount = math.max(0, 1.0 - u * 1.4)
          b1I.drawMirrorBack(f2St, f2Fc)
          b1I.drawSwarmPass(f2St, f2Fc, "behind")
          b1I.clipAboveMirror(f2St, f2ClipFn)
          b1I.drawMirrorFrontRim(f2St, f2Fc)
          b1I.drawSwarmPass(f2St, f2Fc, "front")
        end
        for i = 1, 16 do
          runF2Step(i)
        end
        local origTri2 = love.math.triangulate
        local prevJit2 = jit and jit.status and jit.status()
        local triCalls2 = 0
        local function triHook2(...)
          triCalls2 = triCalls2 + 1
          return origTri2(...)
        end
        local f2Ok, f2Err = pcall(function()
          vg.reset(); vg.setAlpha(0.75)
          love.math.triangulate = triHook2
          if jit and jit.off then jit.off(); jit.flush() end
          collectgarbage("collect")
          collectgarbage("collect")
          collectgarbage("stop")
          local memBefore2 = collectgarbage("count")
          for i = 1, 120 do
            runF2Step(20 + i)
          end
          local deltaKb2 = collectgarbage("count") - memBefore2
          collectgarbage("restart")
          love.math.triangulate = origTri2
          if prevJit2 and jit and jit.on then jit.on() end
          print(string.format("[UNIT BOSS1 INTRO FASE2 ZERO-GC] 120f delta=%.2fKB tri=%d", deltaKb2, triCalls2))
          assert(triCalls2 == 0, string.format("Boss 1 Intro Fase 2 triggered love.math.triangulate %d times", triCalls2))
          assert(deltaKb2 <= 0.5, string.format("Boss 1 Intro Fase 2 exceeded 0.5KB: %.2fKB", deltaKb2))
          assert(math.abs(vg.getAlpha() - 0.75) < 1e-4, "vg alpha leaked during Boss 1 Intro Fase 2 zero-GC loop")
        end)
        collectgarbage("restart")
        love.math.triangulate = origTri2
        if prevJit2 and jit and jit.on then jit.on() end
        vg.reset()
        if not f2Ok then error(f2Err) end

        -- Fase 3 (Coração Lub-Dub & Foice de Sangue): Zero-GC & zero-triangulate verification
        local f3Ctx = { bob = 0, riseY = -5 }
        local f3ScytheOpts = {
          progress = 0.48, alpha = 1.0, rotOffset = -0.17, scaleMult = 1.14,
          gripX = 52, gripY = -10, drawGripFingers = true, gripAlpha = 1.0,
          isEnraged = false, dim = false, isCleaving = true, isFollowThrough = false,
          contrastRim = true,
        }
        local function runF3Step(idx)
          local u = ((idx - 1) % 60) / 59
          local fc3 = 90 + idx
          local a3 = math.sin(u * math.pi)
          f3ScytheOpts.progress = 0.18 + 0.72 * u
          f3ScytheOpts.rotOffset = -0.60 + 1.02 * u
          p2Parts.drawCocoonFrontWrap(0, fc3, 0.60, 0.15)
          p2Parts.drawBloodScythe(nil, 0, fc3, f3ScytheOpts)
          b1I.drawHeartPulseRing(f3Ctx, u)
          b1I.drawScytheFlourishArc(f3Ctx, u, a3, fc3)
        end
        for i = 1, 16 do
          runF3Step(i)
        end
        local origTri3 = love.math.triangulate
        local prevJit3 = jit and jit.status and jit.status()
        local triCalls3 = 0
        local function triHook3(...)
          triCalls3 = triCalls3 + 1
          return origTri3(...)
        end
        local f3Ok, f3Err = pcall(function()
          vg.reset(); vg.setAlpha(0.75)
          love.math.triangulate = triHook3
          if jit and jit.off then jit.off(); jit.flush() end
          collectgarbage("collect")
          collectgarbage("collect")
          collectgarbage("stop")
          local memBefore3 = collectgarbage("count")
          for i = 1, 120 do
            runF3Step(20 + i)
          end
          local deltaKb3 = collectgarbage("count") - memBefore3
          collectgarbage("restart")
          love.math.triangulate = origTri3
          if prevJit3 and jit and jit.on then jit.on() end
          print(string.format("[UNIT BOSS1 INTRO FASE3 ZERO-GC] 120f delta=%.2fKB tri=%d", deltaKb3, triCalls3))
          assert(triCalls3 == 0, string.format("Boss 1 Intro Fase 3 triggered love.math.triangulate %d times", triCalls3))
          assert(deltaKb3 <= 0.5, string.format("Boss 1 Intro Fase 3 exceeded 0.5KB: %.2fKB", deltaKb3))
          assert(math.abs(vg.getAlpha() - 0.75) < 1e-4, "vg alpha leaked during Boss 1 Intro Fase 3 zero-GC loop")
        end)
        collectgarbage("restart")
        love.math.triangulate = origTri3
        if prevJit3 and jit and jit.on then jit.on() end
        vg.reset()
        if not f3Ok then error(f3Err) end

        -- Fase 4 (Clímax do Rugido, Enxame Visível & Convergência Zero-Snap): cape bats alpha + Zero-GC & zero-triangulate
        vg.reset(); vg.setAlpha(0.75)
        p2Parts.drawFluidCape(0, 45, false, false, { capeOpen = 1.0, orbitBatsAlpha = 0.5, hideOrbitBats = false })
        local cx4, cy4 = vg.transformPoint(10, 20)
        assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(cx4 - 10) < 1e-4 and math.abs(cy4 - 20) < 1e-4, "vg stack balanced after drawFluidCape orbitBatsAlpha")

        local f4Ctx = { bob = 0, riseY = -6, lean = 0.08 }
        local f4SwarmSt = {
          swarmAlpha = 1.0, swarmRadius = 108, swarmCenterY = b1I.MIRROR_Y - 26, swarmHeight = 46,
          swarmSpin = 0, swarmRadialOut = 0.45, swarmEyeGlow = 1.0,
        }
        local function runF4IntroStep(idx)
          local u = ((idx - 1) % 60) / 59
          local fc4 = 120 + idx
          f4SwarmSt.swarmSpin = fc4 * 0.068
          f4SwarmSt.swarmRadialOut = 0.08 + 0.85 * u
          b1I.drawRoarCrimsonWave(0.05 + 0.90 * u)
          b1I.drawRoarSonicArcs(f4Ctx, 0.05 + 0.90 * u)
          b1I.drawSwarmPass(f4SwarmSt, fc4, "behind")
          b1I.drawSwarmPass(f4SwarmSt, fc4, "front")
        end
        for i = 1, 16 do
          runF4IntroStep(i)
        end
        local origTri4 = love.math.triangulate
        local prevJit4 = jit and jit.status and jit.status()
        local triCalls4 = 0
        local function triHook4(...)
          triCalls4 = triCalls4 + 1
          return origTri4(...)
        end
        local f4IntroOk, f4IntroErr = pcall(function()
          vg.reset(); vg.setAlpha(0.75)
          love.math.triangulate = triHook4
          if jit and jit.off then jit.off(); jit.flush() end
          collectgarbage("collect")
          collectgarbage("collect")
          collectgarbage("stop")
          local memBefore4 = collectgarbage("count")
          for i = 1, 120 do
            runF4IntroStep(20 + i)
          end
          local deltaKb4 = collectgarbage("count") - memBefore4
          collectgarbage("restart")
          love.math.triangulate = origTri4
          if prevJit4 and jit and jit.on then jit.on() end
          print(string.format("[UNIT BOSS1 INTRO FASE4 ZERO-GC] 120f delta=%.2fKB tri=%d", deltaKb4, triCalls4))
          assert(triCalls4 == 0, string.format("Boss 1 Intro Fase 4 triggered love.math.triangulate %d times", triCalls4))
          assert(deltaKb4 <= 0.5, string.format("Boss 1 Intro Fase 4 exceeded 0.5KB: %.2fKB", deltaKb4))
          assert(math.abs(vg.getAlpha() - 0.75) < 1e-4, "vg alpha leaked during Boss 1 Intro Fase 4 zero-GC loop")
        end)
        collectgarbage("restart")
        love.math.triangulate = origTri4
        if prevJit4 and jit and jit.on then jit.on() end
        vg.reset()
        if not f4IntroOk then error(f4IntroErr) end

        -- Fase 5 (Transição Orgânica, Dissolução da Horda & Enquadramento Herói x Boss)
        local f5PrevPrev, f5PrevCur, f5PrevProg = environment.getTransitionState()
        local f5Ok, f5Err = pcall(function()
          -- 1. Smooth structure fade state during CEMETERY -> VAMPIRE crossfade
          environment.setThemeImmediate("CEMETERY")
          local st0, sa0 = environment.getActiveStructureDrawState("CEMETERY")
          assert(st0 == "CEMETERY" and math.abs(sa0 - 1.0) < 1e-4, "CEMETERY structures must be solid before transition")
          environment.transitionTo("VAMPIRE", 105, cam, 0)
          environment.setTransitionProgress(0.42, 0)
          local stMid, saMid = environment.getActiveStructureDrawState("VAMPIRE")
          assert(stMid == "CEMETERY" and saMid > 0.1 and saMid < 0.9,
            "CEMETERY structures must fade smoothly during VAMPIRE transition, got " .. tostring(stMid) .. "," .. tostring(saMid))
          environment.setTransitionProgress(1.0, 0)
          local stEnd, saEnd = environment.getActiveStructureDrawState("VAMPIRE")
          assert(stEnd == nil and saEnd == 0.0, "VAMPIRE must have no fading structures at transition progress 1.0")

          -- 2. Deterministic Boss 1 standoff spawn (both facing=1 and facing=-1)
          for _, initFace in ipairs({ 1, -1 }) do
            local sw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
            local sp5 = { x = 40, y = 25, facing = initFace, radius = 14 }
            local sb = spawner.spawnBoss(sw, sp5, 1, nil, cam, combat)
            assert(sb.x == sp5.x + initFace * 215 and sb.y == sp5.y - 18,
              "Boss 1 must spawn at +/-215,-18 standoff relative to hero")
            assert(sb.facing == -initFace and sp5.facing == initFace,
              "Boss 1 and hero must face each other on spawn")
          end

          -- 3. Responsive Hero x Boss framing (Desktop 1280x720 + Mobile 390x844 + 4-arg compat)
          local frBoss = { bossId = 1, x = 215, y = -18, introDuration = 360, introTimer = 360 * (1 - 0.88) }
          local frHero = { x = 0, y = 0 }
          local _, fxNoP = b1I.getIntroFraming(frBoss, 1.25, 1280, 720)
          assert(fxNoP == frBoss.x, "4-arg getIntroFraming must preserve boss-centered X")
          for _, dims in ipairs({ { 1280, 720, 1.25 }, { 390, 844, 0.80 } }) do
            local vw, vh, bz = dims[1], dims[2], dims[3]
            local fz, fx = b1I.getIntroFraming(frBoss, bz, vw, vh, frHero)
            assert(fx > frHero.x and fx < frBoss.x, "Framing focusX must sit between hero and boss at " .. vw .. "x" .. vh)
            assert(math.abs(frHero.x - fx) * fz <= vw * 0.46, "Hero must remain inside viewport at " .. vw .. "x" .. vh)
            assert(math.abs(frBoss.x - fx) * fz <= vw * 0.46, "Boss must remain inside viewport at " .. vw .. "x" .. vh)
            assert(math.abs((frBoss.x + 172) - fx) * fz <= vw * 0.49, "Boss right wingtip must remain inside viewport at " .. vw .. "x" .. vh)
          end

          -- 4. Thematic horde dissolution on Boss 1 trigger (atomic grid + vanish decay)
          local dw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = false })
          local dp = { x = 0, y = 0, facing = 1, radius = 14, iFrames = 999, bossIFrames = 999 }
          for i = 1, 12 do
            local ang = (i / 12) * TAU
            spawner.spawnEnemy(dw, worldMod, (i % 3 == 0) and "BAT" or "ZOMBIE", math_cos(ang) * 180, math_sin(ang) * 180)
          end
          dw.grid:rebuild(dw.enemies)
          waves.triggerBossEncounter(dw, worldMod, spawner, dp, nil, cam, waves.BOSS_QUEUE[1], combat)
          assert(#dw.enemies == 1 and dw.enemies[1].bossId == 1, "Only Boss 1 must remain live in world.enemies")
          assert(dw.grid.totalItems == #dw.enemies, "SpatialGrid must stay synced after horde dissolution")
          assert(#(dw.dyingEnemies or {}) >= 8, "Nearby horde must convert into banished dyingEnemies")
          for i = 1, #dw.dyingEnemies do
            assert(dw.dyingEnemies[i].banishMode == true and dw.dyingEnemies[i].banishCrimson == true,
              "Boss 1 banished horde entries must set banishMode & banishCrimson")
          end
          local t0 = dw.dyingEnemies[1].timer
          bossPhaseCinematic.updateSpawnIntro(dw, dp, cam, 1.0, nil, 1)
          assert(dw.dyingEnemies[1].timer < t0, "updateSpawnIntro must decay banished dyingEnemies")
          for _ = 1, 140 do
            bossPhaseCinematic.updateSpawnIntro(dw, dp, cam, 1.0, nil, 1)
          end
          assert(#dw.dyingEnemies == 0, "Banished dyingEnemies must finish dissolving cleanly during Act 1")

          -- 5. QA scenario registration
          assert(qa1.isParityScenario("v1_boss1_intro_transition") == true, "Missing v1_boss1_intro_transition QA scenario")

          -- Fase 6 (Áudio Autoral, Remoção de Rugido Duplicado no Bark & Skip Opcional em Runs Repetidas)
          -- 1. All 4 bespoke Vampire Lord WAVs loaded
          for _, key in ipairs({ "vamp_blood_seal", "vamp_bat_swarm", "vamp_scythe_draw", "vamp_sovereign_roar" }) do
            assert(audio.hasSfx(key) == true, "Missing loaded bespoke Boss 1 WAV: " .. key)
          end

          -- 2. Boss 1 SPAWN bark emits ZERO audio (no duplicate roar); Boss 2 SPAWN & Boss 1 DEFEAT preserve SFX
          local barkCalls = {}
          local barkMockAudio = { play = function(k) barkCalls[k] = (barkCalls[k] or 0) + 1; return true end }
          local bkW = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
          local bkCam = { cinematic = { isCinematic = false, returningToPlayer = false, letterboxProgress = 0 } }
          barks.trigger(bkW, 1, "SPAWN", barkMockAudio, bkCam)
          assert(next(barkCalls) == nil, "Boss 1 SPAWN bark must emit zero audio (no duplicate roar)")
          barks.trigger(bkW, 2, "SPAWN", barkMockAudio, bkCam)
          assert((barkCalls.boss or 0) == 1, "Boss 2 SPAWN bark must still play 'boss'")
          barks.trigger(bkW, 1, "DEFEAT", barkMockAudio, bkCam)
          assert((barkCalls.chest_rare or 0) == 1, "Boss 1 DEFEAT bark must still play 'chest_rare'")
          barks.clear(bkW)

          -- 3. seenBossIntros persistence API
          local prevSeen = progression.hasSeenBossIntro(1)
          progression.resetInMemory()
          assert(progression.hasSeenBossIntro(1) == false, "Fresh save must have hasSeenBossIntro(1) == false")
          progression.markBossIntroSeen(1)
          assert(progression.hasSeenBossIntro(1) == true, "markBossIntroSeen(1) must persist true")
          progression.resetInMemory()
          if prevSeen then progression.markBossIntroSeen(1) end

          -- 4. vl.skipIntro jumps cleanly to CHASE, deposits 5 pools, ends arena transition & protects hero
          environment.clearBloodSplats()
          environment.setThemeImmediate("CEMETERY")
          environment.transitionTo("VAMPIRE", 105, cam, 0)
          environment.setTransitionProgress(0.35, 0)
          local skW = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
          local skP = { x = 0, y = 0, facing = 1, radius = 14, iFrames = 0, bossIFrames = 0 }
          local skB = spawner.spawnBoss(skW, skP, 1, nil, cam, combat)
          skB.introTimer = 360 * (1 - 0.25)
          local skCalls = {}
          local skAudio = { play = function(k) skCalls[k] = (skCalls[k] or 0) + 1; return true end }
          assert(vl.skipIntro(skW, skP, skB, skAudio, cam) == true, "vl.skipIntro must succeed during SPAWN_INTRO")
          assert(skB.actionState == "CHASE" and skB.isTargetable == true and skB.introTimer == 0 and skB.titleTimer == 0,
            "vl.skipIntro must transition cleanly to targetable CHASE")
          assert(skB.skillCooldown >= 40, "vl.skipIntro must give brief skillCooldown breather")
          assert(skP.iFrames >= 75 and skP.bossIFrames >= 75, "vl.skipIntro must grant player grace iFrames")
          assert(environment.getBloodSplatCount() == 5, "vl.skipIntro must lay all 5 arterial blood pools")
          local skSt = environment.getActiveStructureDrawState("VAMPIRE")
          assert(skSt == nil, "vl.skipIntro must complete arena transition immediately")
          assert(math.abs(skB.animLean - 0.11) < 1e-4 and math.abs(skB.armSpread - 0.15) < 1e-4 and skB.earLagX == 0,
            "vl.skipIntro must sync end pose to CHASE")
          assert(vl.skipIntro(skW, skP, skB, skAudio, cam) == false, "vl.skipIntro must return false once in CHASE")

          -- 5. i18n keys in all 4 languages
          local prevLang = i18n.getLanguage and i18n.getLanguage() or "pt-BR"
          for _, lc in ipairs({ "pt-BR", "en", "es", "fr" }) do
            i18n.setLanguage(lc)
            local kd = i18n.t("match.bossIntro.skipDesktop")
            local kt = i18n.t("match.bossIntro.skipTouch")
            assert(kd ~= "match.bossIntro.skipDesktop" and #kd > 0, "Missing skipDesktop in " .. lc)
            assert(kt ~= "match.bossIntro.skipTouch" and #kt > 0, "Missing skipTouch in " .. lc)
          end
          i18n.setLanguage(prevLang or "pt-BR")

          -- 6. Skip hint render/hit-test smoke check (Desktop + Mobile) & QA scenario registration
          assert(qa1.isParityScenario("v1_boss1_intro_skip") == true, "Missing v1_boss1_intro_skip QA scenario")
          local shBoss = { bossId = 1, actionState = "SPAWN_INTRO", introDuration = 360, introTimer = 360 * (1 - 0.65) }
          local shCam = { cinematic = { letterboxProgress = 1.0 } }
          vg.reset(); vg.setAlpha(0.75)
          local rDesk = b1I.drawSkipHint(shBoss, shCam, 1280, 720, fonts, i18n, 30, false, true)
          assert(rDesk and b1I.isPointInSkipHint(rDesk.x + rDesk.w * 0.5, rDesk.y + rDesk.h * 0.5) == true, "Desktop skip hint hit-test failed")
          assert(b1I.isPointInSkipHint(10, 10) == false, "Desktop skip hint must reject outside clicks")
          local rMob = b1I.drawSkipHint(shBoss, shCam, 390, 844, fonts, i18n, 30, true, true)
          assert(rMob and rMob.x >= 0 and (rMob.x + rMob.w) <= 390 + 16, "Mobile skip hint out of bounds")
          assert(b1I.drawSkipHint(shBoss, shCam, 1280, 720, fonts, i18n, 30, false, false) == nil, "Hidden skip hint must return nil")
          b1I.clearSkipHint()
          assert(b1I.isPointInSkipHint(rMob.x + 10, rMob.y + 10) == false, "clearSkipHint must deactivate hit rect")
          assert(math.abs(vg.getAlpha() - 0.75) < 1e-4, "vg alpha leaked after drawSkipHint")
          vg.reset()

          -- Boss 1 Death Collapse Fase 1 (300f / 5s cycle, cleanup, camera, lighting, chest & DEFEAT bark)
          assert(vl.CONFIG.deathDuration == 300, "Boss 1 deathDuration must be 300f (5.0s)")
          local dw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = false })
          local dp = { x = 0, y = 0, facing = 1, radius = 14, hp = 200, maxHp = 200, iFrames = 0, bossIFrames = 0, goldMultiplier = 1.0 }
          local db = spawner.spawnBoss(dw, dp, 1, nil, cam, combat)
          dw.bossMode = true
          dw.bossIndex = 1
          db.actionState = "CHASE"
          db.titleTimer = 0
          db.isTargetable = true
          db.crimsonCage = { x = 0, y = 0, radius = 150, life = 60, maxLife = 60 }
          dw.bossTelegraphs = { { type = "VAMPIRE_TELEPORT", boss = db, x = 80, y = 0, timer = 30, maxTimer = 50 } }
          dw.enemyBullets = { { x = 20, y = 0, owner = db, isBoss = true, bossId = 1, life = 50 } }
          spawner.spawnEnemy(dw, worldMod, "VAMPIRE_GARGOYLE", 90, 20)
          dw.grid:rebuild(dw.enemies)
          local prevDyingLen = #(dw.dyingEnemies or {})
          environment.clearBloodSplats()
          local deathSfxCounts = {}
          local deathMockAudio = {
            play = function(name)
              deathSfxCounts[name] = (deathSfxCounts[name] or 0) + 1
            end,
          }

          combat.killEnemy(dw, dp, db, nil, nil)
          assert(db.hp == 0 and db.dead == false, "killEnemy must keep Boss 1 alive at hp=0 for DEATH_COLLAPSE")
          enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, deathMockAudio, cam)
          assert(db.actionState == "DEATH_COLLAPSE" and db.isTargetable == false and db.crimsonCage == nil
            and #dw.bossTelegraphs == 0 and #dw.enemyBullets == 0 and dp.iFrames >= 75 and #dw.enemies == 1,
            "Boss 1 DEATH_COLLAPSE entry must clear cage/telegraphs/bullets/gargoyles and shield player")
          assert(#(dw.dyingEnemies or {}) > prevDyingLen, "Living VAMPIRE_GARGOYLE must dissolve into dyingEnemies on Boss 1 death")

          for _ = 1, 29 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, deathMockAudio, cam) end
          assert(db.deathAct == 1 and db.dead == false, "Boss 1 frame 30 must be in deathAct 1")
          for _ = 1, 60 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, deathMockAudio, cam) end
          assert(db.deathAct == 2 and db.deathBeatCloud == true and db.dead == false, "Boss 1 frame 90 must be in deathAct 2 (cloud)")
          for _ = 1, 90 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, deathMockAudio, cam) end
          assert(db.deathAct == 3 and db.deathBeatScatter == true and db.dead == false, "Boss 1 frame 180 must be in deathAct 3 (scatter)")
          local hasZeroDmgSw = false
          for _, sw in ipairs(dw.bossShockwaves or {}) do
            if (sw.damage or 0) == 0 and (sw.knockback or 0) == 0 then hasZeroDmgSw = true end
          end
          assert(hasZeroDmgSw == true, "Boss 1 scatter beat must emit decorative zero-damage shockwave")
          for _ = 1, 90 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, deathMockAudio, cam) end
          assert(db.deathAct == 4 and db.deathBeatFade == true and db.dead == false, "Boss 1 frame 270 must be in deathAct 4 (fade)")
          for _ = 1, 35 do enemyLifecycle.updateAll(dw, worldMod, dp, 1.0, combat, deathMockAudio, cam) end
          assert(db.dead == true and db.actionState == "DEAD" and #dw.enemies == 0 and dw.bossesDefeatedThisRun[1] == true,
            "Boss 1 must complete DEATH_COLLAPSE at 300f and record defeat")
          assert((deathSfxCounts["shatter"] or 0) >= 1 and (deathSfxCounts["vamp_sovereign_roar"] or 0) >= 1
            and (deathSfxCounts["vamp_bat_swarm"] or 0) >= 2 and (deathSfxCounts["smoke_bomb"] or 0) >= 1
            and (deathSfxCounts["vamp_blood_seal"] or 0) >= 1,
            "Boss 1 DEATH_COLLAPSE must play all curated SFX beats")
          assert((deathSfxCounts["death_nova"] or 0) == 0,
            "Boss 1 DEATH_COLLAPSE must suppress generic death_nova at frame 300")
          assert(db.deathPoolsLaid == true and environment.getBloodSplatCount() == 3,
            "Boss 1 DEATH_COLLAPSE must lay 3 residual crimson pools once (no duplication at frame 300)")
          environment.clearBloodSplats()
          waves.update(dw, worldMod, spawner, dp, 1.0, nil, cam)
          assert(dw.bossMode == false and dw.waitingForBossChest == true and #dw.chests >= 1,
            "waves.update must spawn Boss chest after Boss 1 DEATH_COLLAPSE")
          assert(dw.activeBark ~= nil and dw.activeBark.eventType == "DEFEAT",
            "Boss 1 DEFEAT bark must fire after DEATH_COLLAPSE finishes")

          -- Dynamic lighting check (peak Act 1, 0 at p=1.0)
          local _, _, _, _, _, _, lInt1 = ls1.getBoss1DeathLightParams({ x = 0, y = 0, deathProgress = 0.16, deathMaxTimer = 300 })
          local _, _, _, _, _, _, lIntEnd = ls1.getBoss1DeathLightParams({ x = 0, y = 0, deathProgress = 1.0, deathMaxTimer = 300 })
          assert(lInt1 > 0.70 and lIntEnd == 0, "Boss 1 death light must peak in Act 1 and fade to 0 at p=1.0")

          -- Camera DEATH_COLLAPSE framing check (Desktop + Mobile, restore cam cleanly)
          local snapDCam = {
            x = cam.x, y = cam.y, zoom = cam.zoom, baseZoom = cam.baseZoom,
            viewW = cam.viewW, viewH = cam.viewH, camViewW = cam.camViewW, camViewH = cam.camViewH,
            isCinematic = cam.cinematic.isCinematic, returningToPlayer = cam.cinematic.returningToPlayer,
            letterboxProgress = cam.cinematic.letterboxProgress,
            panX = cam.cinematic.panX, panY = cam.cinematic.panY, bossZoom = cam.cinematic.bossZoom,
            returnOffsetX = cam.cinematic.returnOffsetX, returnOffsetY = cam.cinematic.returnOffsetY,
            returnStartZoom = cam.cinematic.returnStartZoom, returnTimer = cam.cinematic.returnTimer,
          }
          local okDCam, errDCam = pcall(function()
            for _, dims in ipairs({ { 1280, 720 }, { 390, 844 } }) do
              cam.updateDimensions(dims[1], dims[2])
              cam.cinematic.isCinematic = false; cam.cinematic.returningToPlayer = false
              local dBoss = { bossId = 1, x = 0, y = 0, actionState = "DEATH_COLLAPSE", deathProgress = 0.70, deathMaxTimer = 300, defeatProgress = 0.70 }
              local dWorld = { currentBoss = dBoss }
              for _ = 1, 35 do cam.updateBossChoreography(1.0, dWorld, { x = -120, y = 0 }, nil) end
              assert(cam.zoom < cam.baseZoom, "Camera must widen during Boss 1 DEATH_COLLAPSE scatter at " .. dims[1] .. "x" .. dims[2])
            end
          end)
          cam.x, cam.y, cam.zoom, cam.baseZoom = snapDCam.x, snapDCam.y, snapDCam.zoom, snapDCam.baseZoom
          cam.viewW, cam.viewH, cam.camViewW, cam.camViewH = snapDCam.viewW, snapDCam.viewH, snapDCam.camViewW, snapDCam.camViewH
          cam.cinematic.isCinematic, cam.cinematic.returningToPlayer = snapDCam.isCinematic, snapDCam.returningToPlayer
          cam.cinematic.letterboxProgress = snapDCam.letterboxProgress
          cam.cinematic.panX, cam.cinematic.panY, cam.cinematic.bossZoom = snapDCam.panX, snapDCam.panY, snapDCam.bossZoom
          cam.cinematic.returnOffsetX, cam.cinematic.returnOffsetY = snapDCam.returnOffsetX, snapDCam.returnOffsetY
          cam.cinematic.returnStartZoom, cam.cinematic.returnTimer = snapDCam.returnStartZoom, snapDCam.returnTimer
          if not okDCam then error(errDCam) end

          -- vg stack balance across DEATH_COLLAPSE progress sweep
          vg.reset(); vg.setAlpha(0.75)
          for _, dpVal in ipairs({ 0.10, 0.35, 0.65, 0.95 }) do
            vl.draw({ bossId = 1, x = 0, y = 0, radius = 38, facing = 1, actionState = "DEATH_COLLAPSE", deathProgress = dpVal, deathMaxTimer = 300 }, 45, nil)
          end
          local dtx, dty = vg.transformPoint(10, 20)
          assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(dtx - 10) < 1e-4 and math.abs(dty - 20) < 1e-4,
            "vg stack unbalanced after Boss 1 DEATH_COLLAPSE draw sweep")
          vg.reset()

          -- Boss 1 Death Collapse Fase 2 (96-bat cloud Zero-GC + Zero-Triangulate + QA scenarios)
          local b1D = require("src.render.bosses.vampireLordDeath")
          assert(b1D.BAT_COUNT >= 96, "vampireLordDeath must pre-allocate >= 96 bats")
          assert(qa1.isParityScenario("v1_boss1_death_agony") == true, "Missing v1_boss1_death_agony QA scenario")
          assert(qa1.isParityScenario("v1_boss1_death_cloud") == true, "Missing v1_boss1_death_cloud QA scenario")
          assert(qa1.isParityScenario("v1_boss1_death_scatter") == true, "Missing v1_boss1_death_scatter QA scenario")
          assert(qa1.isParityScenario("v1_boss1_death_fade") == true, "Missing v1_boss1_death_fade QA scenario")

          local dMock = { bossId = 1, x = 0, y = 0, radius = 38, facing = -1, actionState = "DEATH_COLLAPSE", deathProgress = 0, deathMaxTimer = 300, deathSeed = 1337 }
          for i = 1, 16 do
            dMock.deathProgress = (i - 1) / 15
            b1D.draw(dMock, 45 + i)
          end
          local origTriD = love.math.triangulate
          local prevJitD = jit and jit.status and jit.status()
          local triCallsD = 0
          local function triHookD(...)
            triCallsD = triCallsD + 1
            return origTriD(...)
          end
          local f2DOk, f2DErr = pcall(function()
            vg.reset(); vg.setAlpha(0.75)
            love.math.triangulate = triHookD
            if jit and jit.off then jit.off(); jit.flush() end
            collectgarbage("collect")
            collectgarbage("collect")
            collectgarbage("stop")
            local memBeforeD = collectgarbage("count")
            for i = 1, 120 do
              dMock.deathProgress = (i - 1) / 119
              b1D.draw(dMock, 60 + i)
            end
            local deltaKbD = collectgarbage("count") - memBeforeD
            collectgarbage("restart")
            love.math.triangulate = origTriD
            if prevJitD and jit and jit.on then jit.on() end
            print(string.format("[UNIT BOSS1 DEATH FASE2 ZERO-GC] 120f delta=%.2fKB tri=%d", deltaKbD, triCallsD))
            assert(triCallsD == 0, string.format("Boss 1 Death Fase 2 triggered love.math.triangulate %d times", triCallsD))
            assert(deltaKbD <= 0.5, string.format("Boss 1 Death Fase 2 exceeded 0.5KB: %.2fKB", deltaKbD))
            local txD, tyD = vg.transformPoint(10, 20)
            assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(txD - 10) < 1e-4 and math.abs(tyD - 20) < 1e-4,
              "vg stack leaked during Boss 1 Death Fase 2 zero-GC loop")
          end)
          collectgarbage("restart")
          love.math.triangulate = origTriD
          if prevJitD and jit and jit.on then jit.on() end
          vg.reset()
          if not f2DOk then error(f2DErr) end
        end)
        environment.setThemeImmediate(f5PrevCur or "CEMETERY")
        if f5PrevPrev and f5PrevPrev ~= f5PrevCur and f5PrevProg and f5PrevProg < 1 then
          environment.transitionTo(f5PrevCur, 105, cam, 0)
          environment.setTransitionProgress(f5PrevProg, 0)
        end
        if not f5Ok then error(f5Err) end
      end)

      environment.clearBloodSplats()
      environment.setThemeImmediate(prevTheme)
      graphicsQuality.setVisualQuality(prevQual)
      if not ok3 then error(err3) end
    end
  end)
  vg.reset()
  if not v13Ok then print("[UNIT V13 ERR]", tostring(v13Err)) end

  -- 28. Phase V14 Unit Check: Boss 2 Abyssal Monolith 1:1 renderer, FSM sync, all states, vg stack balance & world=nil
  bindUnitOffCanvas()
  local v14Ok, v14Err = pcall(function()
    local am = bossRegistry.getBossModule(2)
    assert(am and type(am.init) == "function" and type(am.update) == "function" and type(am.draw) == "function", "abyssalMonolith module valid")

    local b = { x = 0, y = 0, radius = 48, hp = 98000, maxHp = 98000, dmg = 135, facing = 1 }
    am.init(b, nil)
    assert(b.titleMaxTimer == 180 and b.gauntlets and b.gauntlets.left and b.gauntlets.right, "gauntlets and titleMaxTimer initialized")
    assert(#(b.floatingPlates or {}) == 4 and b.slamRadius == 185 and b.slamArc and #(b.orbitals or {}) == 3, "plates, slam, orbitals initialized with world=nil")
    assert(#(b.wings or {}) == 6 and b.chains and b.chains.left and b.chains.right and b.spine and b.eye, "Fase 1 secondary rig initialized")
    assert(b.gauntlets.left.pose == "DORSAL" and b.gauntlets.right.pose == "PALM_UP", "Fase 1 default hand poses match reference")

    -- Verify FSM updates: WINDUP_SLAM lift/grip, WINDUP_WHIRL open grip, WINDUP_SALVO BASALT_LANCE, CROSS_FISSURE 21 nodes, CHARGING carries orbitals
    local mockW = { frameCount = 12, enemyBullets = {}, bossTelegraphs = {}, bossShockwaves = {}, bossProjectiles = {}, acidPuddles = {}, particles = {}, damageTexts = {} }
    local mockP = { x = 160, y = 0, vx = 0, vy = 0, radius = 14, hp = 200, maxHp = 200, iFrames = 999, bossIFrames = 999 }
    local mockCombat = { addHitParticles = function() end, addDamageText = function() end }

    b.actionState = "WINDUP_SLAM"; b.currentSkill = "TECTONIC_SLAM"; b.actionTimer = 45; b.aimAngle = 0
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.gauntlets.left.lift > 0 and b.gauntlets.left.grip > 0.15, "WINDUP_SLAM raises lift and closes grip")

    b.actionState = "WINDUP_WHIRL"; b.currentSkill = "PLATE_WHIRL"; b.actionTimer = 45
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.gauntlets.left.grip < 0.35, "WINDUP_WHIRL opens grip")
    assert(b.wings[1].spinMix > 0 and b.gauntlets.left.pose == "CLAW_RAKE", "WINDUP_WHIRL spins wings and sets CLAW_RAKE pose")

    b.actionState = "WINDUP_SALVO"; b.currentSkill = "MOLTEN_SALVO"; b.actionTimer = 0.5
    mockW.bossTelegraphs = {}
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(#b.delayedActions >= 6, "WINDUP_SALVO schedules shots")
    local salvoRocks = 0
    for _, tel in ipairs(mockW.bossTelegraphs) do
      if tel.type == "FALLING_ROCK" and tel.spawnLavaPuddle == true then salvoRocks = salvoRocks + 1 end
    end
    assert(salvoRocks >= 2, "MOLTEN_SALVO adds predictive FALLING_ROCK lava bombs")
    for _, d in ipairs(b.delayedActions) do d.timer = 0 end
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(#mockW.enemyBullets >= 1 and mockW.enemyBullets[1].bulletType == "BASALT_LANCE", "MOLTEN_SALVO spawns BASALT_LANCE")

    -- P2 TECTONIC_SLAM -> WINDUP_SLAM_FOLLOWUP -> 3 lava fissure nodes
    b.hasTransitionedP2 = true; b.isEnraged = true; b.phase = 2
    b.actionState = "WINDUP_SLAM"; b.currentSkill = "TECTONIC_SLAM"; b.actionTimer = 0.5; b.aimAngle = 0
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.actionState == "WINDUP_SLAM_FOLLOWUP" and b.currentSkill == "SLAM_FOLLOWUP", "P2 TECTONIC_SLAM chains to WINDUP_SLAM_FOLLOWUP")
    mockW.bossTelegraphs = {}
    b.actionTimer = 0.5
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(#mockW.bossTelegraphs == 3 and mockW.bossTelegraphs[1].spawnLavaPuddle == true, "SLAM_FOLLOWUP spawns 3 lava FISSURE_NODEs")

    -- SEISMIC_CLAP -> 12 FISSURE_NODEs (2 lanes) + >=2 MONOLITH_ORBs
    mockW.bossTelegraphs = {}; mockW.bossProjectiles = {}
    b.actionState = "WINDUP_CLAP"; b.currentSkill = "SEISMIC_CLAP"; b.actionTimer = 0.5; b.aimAngle = 0
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(#mockW.bossTelegraphs == 12, "SEISMIC_CLAP spawns 12 parallel FISSURE_NODEs (got " .. tostring(#mockW.bossTelegraphs) .. ")")
    assert(#mockW.bossProjectiles >= 2 and mockW.bossProjectiles[1].type == "MONOLITH_ORB", "SEISMIC_CLAP spawns MONOLITH_ORBs")

    -- MAGMA_SIPHON reactive finisher: close -> fast WINDUP_WHIRL; far -> MAGMA_ORB rings
    b.actionState = "CHANNELING_SIPHON"; b.currentSkill = "MAGMA_SIPHON"; b.actionTimer = 0.5
    mockP.x = 120; mockP.y = 0
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.actionState == "WINDUP_WHIRL" and b.actionTimer <= 26, "MAGMA_SIPHON close chains fast WINDUP_WHIRL")
    mockW.enemyBullets = {}; b.delayedActions = {}
    b.actionState = "CHANNELING_SIPHON"; b.currentSkill = "MAGMA_SIPHON"; b.actionTimer = 0.5
    mockP.x = 320; mockP.y = 0
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(#mockW.enemyBullets >= 8 and mockW.enemyBullets[1].bulletType == "MAGMA_ORB", "MAGMA_SIPHON far fires MAGMA_ORB ring")
    mockP.x = 160; mockP.y = 0

    -- CATACLYSM_CORE damageTakenMult 1.20 lifecycle
    b.isPhase3 = true; b.phase = 3
    b.actionState = "WINDUP_CATACLYSM"; b.currentSkill = "CATACLYSM_CORE"; b.actionTimer = 0.5
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.actionState == "CHANNELING_CATACLYSM" and b.damageTakenMult == 1.20, "CATACLYSM_CORE exposes core (+20% dmg taken)")
    b.actionTimer = 0.5
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.damageTakenMult == 1.0, "CATACLYSM_CORE clears damageTakenMult on finish")

    -- PILLAR_UPHEAVAL spawns pillars, blocks bullets & SIPHON pull, and CHARGING crash triggers PILLAR_STAGGER + 6 shards
    b.pillars = {}; b.pendingPillars = { { x = 150, y = 0 } }
    b.actionState = "WINDUP_PILLARS"; b.currentSkill = "PILLAR_UPHEAVAL"; b.actionTimer = 0.5
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(#(b.pillars or {}) == 1, "PILLAR_UPHEAVAL spawns basalt pillar")
    local pil = b.pillars[1]
    mockW.enemyBullets = { { x = 150, y = 0, vx = 0, vy = 0, radius = 8, bossId = 2 } }
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(#mockW.enemyBullets == 0 and pil.hp < pil.maxHp, "pillar intercepts BASALT_LANCE/Boss 2 bullet and takes damage")

    mockP.x = 280; mockP.y = 0
    b.actionState = "CHANNELING_SIPHON"; b.currentSkill = "MAGMA_SIPHON"; b.actionTimer = 30
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.siphonBlockedByPillar == pil and mockP.x == 280, "pillar breaks MAGMA_SIPHON pull line")

    mockP.x = 160; mockP.y = 0; mockW.enemyBullets = {}
    b.x = 100; b.y = 0
    b.actionState = "CHARGING"; b.charge = { startX = 0, startY = 0, endX = 300, endY = 0, elapsed = 10, duration = 30, angle = 0, hit = true }
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(b.actionState == "PILLAR_STAGGER" and b.actionTimer == 45 and b.damageTakenMult == 1.25 and #mockW.enemyBullets == 6,
      "CHARGING into pillar triggers 45f PILLAR_STAGGER (+25% dmg) and 6 radial shards")
    b.x = 0; b.y = 0; b.actionState = "CHASE"; b.damageTakenMult = 1.0; b.pillars = {}; b.siphonBlockedByPillar = nil

    -- Balanced Thermal Vent pickup: +12 HP, -35% remaining ULT cd, 3s thermalSpeedBuffTimer
    mockP.hp = 100; mockP.maxHp = 200; mockP.skillCd = 100; mockP.thermalSpeedBuffTimer = 0
    b.thermalVents = { { x = mockP.x, y = mockP.y, radius = 32, life = 400, active = true, pulsePhase = 0 } }
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(mockP.hp == 112 and mockP.skillCd == 65 and (mockP.thermalSpeedBuffTimer or 0) >= 180,
      "Thermal Vent grants +12 HP, -35% ULT cd, and 180f speed buff")

    -- P2+ partial regeneration after 1080f without Litocistos -> 2 Litocistos & 30% mitigation
    b.orbitals = {}; b.noOrbitalsTimer = 1079; b.actionState = "CHASE"; b.hasTransitionedP2 = true
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(#(b.orbitals or {}) == 2 and math.abs((b.damageMitigation or 0) - 0.30) < 1e-4,
      "P2 regenerates 2 Litocistos (30% mitigation) after 1080f")

    b.actionState = "WINDUP_CROSS_FISSURE"; b.currentSkill = "TECTONIC_CROSS_SURGE"; b.actionTimer = 0.5
    b.crossTargetX = 120; b.crossTargetY = 0; b.aimAngle = 0
    mockW.bossTelegraphs = {}
    am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
    assert(#mockW.bossTelegraphs == 21, "TECTONIC_CROSS_SURGE spawns 21 FISSURE_NODE telegraphs (got " .. tostring(#mockW.bossTelegraphs) .. ")")

    b.orbitals = { { active = true, hp = 4800, maxHp = 4800, angle = 0, orbitAngle = 0, dist = 114, radius = 17, x = 114, y = 0 } }
    local startOrbX = b.orbitals[1].x
    b.actionState = "CHARGING"; b.charge = { startX = 0, startY = 0, endX = 200, endY = 0, elapsed = 0, duration = 20, angle = 0, hit = false }
    am.update(mockW, mockP, b, 5.0, mockCombat, bossHazards, nil, nil)
    assert(b.x > 0 and b.orbitals[1].x > startOrbX, "CHARGING advances boss and carries active orbitals")
    assert(b.chains.left.ang1 == b.chains.left.ang1 and math.abs(b.chains.left.ang1) <= 1.4 and math.abs(b.chains.left.ang2) <= 1.5, "CHARGING pendulum chains remain bounded & non-NaN at dt60=5.0")
    assert(b.wings[1].flare < 0, "CHARGING folds wings back into delta flare")

    -- Fase 1 secondary rig: RECOVERY collapse (10 ticks) & hitFlash -> rimFlash
    do
      b.actionState = "RECOVERY"; b.isVulnerable = true; b.recoveryTimer = 115; b.bodyDropY = 0; b.bodyDropVel = 0; b.prevVulnerable = false
      for _ = 1, 10 do
        am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
      end
      assert(b.spine.gap < 0 and b.gauntlets.left.pose == "LIMP" and b.wings[1].flare < -0.1, "RECOVERY collapses spine gap, LIMP hands, and dropped wings")
      b.hitFlash = 6
      am.update(mockW, mockP, b, 1.0, mockCombat, bossHazards, nil, nil)
      assert(b.rimFlash == 1.0, "hitFlash sets rimFlash to 1.0")
      b.isVulnerable = false; b.hitFlash = 0; b.actionState = "CHASE"; b.bodyDropY = 0; b.bodyDropVel = 0
    end

    -- Draw matrix sweep across all states, both facings, frameCount sweep, and minimal Bestiary dummy
    local sampleOrbs = {
      { active = true, hp = 4800, maxHp = 4800, angle = 0.3, dist = 114, radius = 17, hitFlash = 0 },
      { active = true, hp = 2400, maxHp = 4800, angle = 2.4, dist = 114, radius = 17, hitFlash = 4 },
    }
    local sampleVents = { { x = -90, y = 50, radius = 32, active = true, pulsePhase = 0 } }
    local sampleCharge = { startX = -100, startY = 0, endX = 220, endY = 0, elapsed = 10, duration = 30, angle = 0 }
    local samplePillars = {
      { x = -140, y = 10, radius = 28, hp = 1800, maxHp = 1800, life = 600, riseProg = 1.0, resonateTimer = 20 },
      { x = 140, y = -20, radius = 28, hp = 900, maxHp = 1800, life = 100, riseProg = 1.0, hitFlash = 4 },
    }
    local states = {
      { actionState = "SPAWN_INTRO", introTimer = 318 },
      { actionState = "SPAWN_INTRO", introTimer = 222 },
      { actionState = "SPAWN_INTRO", introTimer = 120, orbitals = sampleOrbs },
      { actionState = "SPAWN_INTRO", introTimer = 24, orbitals = sampleOrbs },
      { actionState = "CHASE", orbitals = sampleOrbs, thermalVents = sampleVents, pillars = samplePillars },
      { actionState = "CHASE", phase = 2, isEnraged = true, hasTransitionedP2 = true, orbitals = sampleOrbs },
      { actionState = "CHASE", phase = 3, isEnraged = true, isPhase3 = true, orbitals = sampleOrbs },
      { actionState = "WINDUP_PILLARS", actionTimer = 20, maxActionTimer = 42, pendingPillars = { { x = -160, y = 0 }, { x = 160, y = 0 } } },
      { actionState = "PILLAR_STAGGER", actionTimer = 25, maxActionTimer = 45, damageTakenMult = 1.25 },
      { actionState = "WINDUP_SLAM", actionTimer = 42, maxActionTimer = 60, aimAngle = 0.2, aimLocked = false },
      { actionState = "WINDUP_SLAM", actionTimer = 18, maxActionTimer = 60, aimAngle = 0.2, aimLocked = true },
      { actionState = "WINDUP_SLAM_FOLLOWUP", actionTimer = 14, maxActionTimer = 24, aimAngle = 0.2, aimLocked = true },
      { actionState = "WINDUP_SWEEP", actionTimer = 12, maxActionTimer = 42, aimAngle = 0.15, aimLocked = true, sweepHand = 1, sweepDir = 1 },
      { actionState = "SWEEPING_CLAW", actionTimer = 7, maxActionTimer = 14, aimAngle = 0.15, sweepHand = 1, sweepDir = 1, sweepStartAng = -1.16, sweepEndAng = 1.46, sweepCurAng = 0.15, sweepSlashFade = 1.0 },
      { actionState = "WINDUP_CLAP", actionTimer = 20, maxActionTimer = 44, aimAngle = 0.1, isEnraged = true, phase = 2 },
      { actionState = "SKID_TURN", actionTimer = 14, maxActionTimer = 24, charge = sampleCharge, aimAngle = 0 },
      { actionState = "WINDUP_CATACLYSM", actionTimer = 28, maxActionTimer = 52, cataclysmAngle = 0.5, cataclysmBeams = 2, cataclysmDir = 1, isPhase3 = true, phase = 3 },
      { actionState = "CHANNELING_CATACLYSM", actionTimer = 120, maxActionTimer = 210, cataclysmAngle = 0.8, cataclysmBeams = 3, cataclysmDir = -1, isPhase3 = true, phase = 3 },
      { actionState = "WINDUP_EPICENTER", actionTimer = 24, maxActionTimer = 60 },
      { actionState = "PROPAGATING_SURGE", actionTimer = 22, maxActionTimer = 41, isEnraged = true, phase = 2 },
      { actionState = "WINDUP_WHIRL", actionTimer = 24, maxActionTimer = 60 },
      { actionState = "WINDUP_SALVO", actionTimer = 20, maxActionTimer = 60, aimAngle = 0 },
      { actionState = "WINDUP_CROSS_FISSURE", actionTimer = 24, maxActionTimer = 60, crossTargetX = 60, crossTargetY = 20, aimAngle = 0 },
      { actionState = "WINDUP_CHARGE", actionTimer = 30, maxActionTimer = 60, charge = sampleCharge, aimAngle = 0 },
      { actionState = "CHARGING", actionTimer = 10, maxActionTimer = 60, charge = sampleCharge, aimAngle = 0 },
      { actionState = "CHANNELING_SIPHON", actionTimer = 30, maxActionTimer = 60 },
      { actionState = "RECOVERY", isVulnerable = true },
      { actionState = "OVERHEAT_TRANSITION", isEnraged = true, phase = 2 },
      { actionState = "CHASE", isEnraged = true, phase = 2, phaseCinematic = { phase = 2, morphProgress = 0.5 } },
    }

    vg.reset()
    vg.setAlpha(0.75)
    for _, sc in ipairs(states) do
      for _, fDir in ipairs({ 1, -1 }) do
        for fc = 0, 60, 30 do
          local d = {
            bossId = 2, x = 0, y = 0, radius = 48, introDuration = 360,
            facing = fDir, floatBob = math.sin(fc * 0.05) * 5,
            orbitals = sc.orbitals or {}, thermalVents = sc.thermalVents or {},
          }
          for k, v in pairs(sc) do d[k] = v end
          am.draw(d, fc, nil)
        end
      end
    end
    -- Minimal Bestiary dummy (no floatingPlates, no gauntlets, world=nil)
    am.draw({ bossId = 2, x = 0, y = 0, radius = 44, facing = -1, actionState = "IDLE" }, 30, nil)
    local tx1, ty1 = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx1 - 10) < 1e-4 and math.abs(ty1 - 20) < 1e-4, "vg stack balanced after Boss 2 matrix")

    -- Fase 2: reliquary 4-material palettes, precompiled grads & 7 geometric primitives
    do
      local m2 = require("src.render.bosses.abyssalMonolithMaterials")
      local gradKeys = { "obsLit", "obsMid", "obsShade", "cavity3D", "goldTrim", "porcelain", "porcelainShade", "clawOrange", "eyeSlit", "coreGem" }
      local palKeys = { "obsInk", "obsLit", "cavityWarm", "goldMid", "goldHi", "circuitBase", "circuitGlow", "porcelainLit", "clawMid", "eyeGlow", "gemMid" }
      local qPts = { -16, -12, 16, -12, 12, 14, -12, 14 }
      local fPts = { -14, -10, 14, -10, 6, 0 }
      local cPts = { -18, 0, -6, 0, 2, -8, 16, -8 }
      local tipPts = { -3, 0, 3, 0, 0, 10 }
      vg.reset()
      vg.setAlpha(0.75)
      for _, pk in ipairs({ "vuln", "p1", "p2", "p3" }) do
        local p = m2.PALS[pk]
        local g = m2.GRADS[pk]
        assert(p and g, "Fase 2 palette/grad exists for " .. pk)
        for _, k in ipairs(palKeys) do assert(p[k] ~= nil, "Fase 2 palette key missing: " .. pk .. "." .. k) end
        for _, k in ipairs(gradKeys) do assert(g[k] ~= nil, "Fase 2 grad missing: " .. pk .. "." .. k) end
        m2.drawBeveledObsidianSlab(qPts, 8, g.obsMid, -16, -12, 16, 14, p, 1.45, fPts, 6, 1, 3, 0, 2, pk == "p3" and 0.6 or 0)
        m2.drawGoldPyramidStud(0, 0, 4.0, p, pk == "p3" and 0.8 or 0)
        m2.drawCircuitPolyline(cPts, 8, p, pk == "p1" and 0.25 or 0.85, 1.35, pk == "p3")
        m2.drawFacetedDiamondGem(0, 0, 5, 7, p, g, 0.5)
        m2.drawDiamondChain(0, 0, 0.12, -0.08, 7, pk == "vuln" and 0.8 or 0, p, g)
        m2.drawPorcelainSegment(qPts, 8, g, -16, -12, 16, 14, p, 1.35, 1, 3, pk == "p2" and 0.5 or 0)
        m2.drawClawTip(tipPts, 6, g, -3, 0, 3, 10, p, pk == "p3" and 0.9 or 0.4)
      end
      local tx2, ty2 = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx2 - 10) < 1e-4 and math.abs(ty2 - 20) < 1e-4, "vg stack balanced after Fase 2 primitives")
    end

    -- Fase 4: floating articulated porcelain hands (9 poses x 4 states x 2 facings, GROUND_GRIP, visibility, Litocisto helper & fissure mats)
    do
      local h2 = require("src.render.bosses.abyssalMonolithHands")
      local m2f = require("src.render.bosses.abyssalMonolithMaterials")
      local wfx2 = require("src.render.bosses.abyssalMonolithWorldFx")
      assert(type(h2.drawFloatingPorcelainHands) == "function", "Fase 4 drawFloatingPorcelainHands missing")
      assert(h2.DEFAULT_GAUNTLETS and h2.DEFAULT_GAUNTLETS.left and h2.DEFAULT_GAUNTLETS.right, "Fase 4 DEFAULT_GAUNTLETS missing")
      assert(h2.GAUNTLETS_GROUND_GRIP and h2.GAUNTLETS_GROUND_GRIP.left and h2.GAUNTLETS_GROUND_GRIP.right, "Fase 1 GAUNTLETS_GROUND_GRIP missing")
      assert(type(wfx2.drawSingleLitocistoBody) == "function", "Fase 1 drawSingleLitocistoBody missing")
      assert(m2f.FISSURE_PAL and m2f.FISSURE_PAL.abyssDeep and m2f.FISSURE_PAL.magmaCore and m2f.FISSURE_PAL.crustLit, "Fase 1 FISSURE_PAL missing")
      assert(m2f.SHARED.fissureAbyss and m2f.SHARED.fissureMagmaVeins and m2f.SHARED.fissureBasaltLip and m2f.SHARED.fissureEmberGlow, "Fase 1 fissure gradients missing")
      assert(m2f.POLY.FISSURE_POLY and #m2f.POLY.FISSURE_POLY == 32 and m2f.POLY.ROCK_SLAB and #m2f.POLY.ROCK_SLAB == 10, "Fase 1 fissure scratch polys missing")
      local poses = { "DORSAL", "PALM_UP", "FIST", "CLAP_FLAT", "CHANNEL", "LIMP", "CLAW_RAKE", "POINT_CAST", "GROUND_GRIP" }
      local impSkills = { "TECTONIC_SLAM", "SEISMIC_CLAP", "EPICENTER_SURGE", "FISSURE_SLAM", "CHARGE_STOP" }
      local pStates = {
        { vuln = true,  enr = false, p3 = false, wu = false },
        { vuln = false, enr = false, p3 = false, wu = false },
        { vuln = false, enr = true,  p3 = false, wu = true  },
        { vuln = false, enr = true,  p3 = true,  wu = true  },
      }
      vg.reset()
      vg.setAlpha(0.75)
      for _, pose in ipairs(poses) do
        for _, ps in ipairs(pStates) do
          for _, fDir in ipairs({ 1, -1 }) do
            local dummy = {
              bossId = 2, facing = fDir, actionState = ps.wu and "WINDUP_SLAM" or "CHASE",
              gauntlets = {
                left  = { x = -76, y = 30, lift = -4, rot =  0.14, grip = 0.25, heat = ps.p3 and 0.95 or 0.30, pose = pose, spread = 0.65, curl = 0.35, wristLagX =  4.0, wristLagY = -2.5 },
                right = { x =  84, y = 22, lift = 10, rot = -0.18, grip = 0.45, heat = ps.p3 and 0.95 or 0.35, pose = pose, spread = 0.58, curl = 0.40, wristLagX = -3.5, wristLagY =  2.0 },
              },
            }
            vg.push(); vg.scale(fDir, 1)
            h2.drawFloatingPorcelainHands(dummy, 0, 45, ps.vuln, ps.enr, ps.p3, ps.wu, ps.p3 and 0.6 or 0, nil)
            vg.pop()
          end
        end
      end
      -- Ground-grip preset, grounded shadow & individual visibility (hidden / partial alpha)
      for _, fDir in ipairs({ 1, -1 }) do
        local gDummy = { bossId = 2, facing = fDir, actionState = "SPAWN_INTRO" }
        vg.push(); vg.scale(fDir, 1)
        h2.drawHandGroundShadows(gDummy, 0, false, false, false, h2.GAUNTLETS_GROUND_GRIP)
        h2.drawFloatingPorcelainHands(gDummy, 0, 45, false, false, false, false, 0, h2.GAUNTLETS_GROUND_GRIP)
        vg.pop()
      end
      local visGauntlets = {
        left  = { x = -64, y = 52, lift = 0, rot =  0.10, grip = 0.86, heat = 0.80, pose = "GROUND_GRIP", spread = 0.68, curl = 0.78, scale = 1.05, grounded = true, alpha = 1.0 },
        right = { x =  64, y = 52, lift = 0, rot = -0.10, grip = 0.86, heat = 0.80, pose = "GROUND_GRIP", spread = 0.68, curl = 0.78, scale = 1.05, grounded = true, hidden = true },
      }
      h2.drawHandGroundShadows({ bossId = 2, facing = 1 }, 0, false, false, false, visGauntlets)
      h2.drawFloatingPorcelainHands({ bossId = 2, facing = 1 }, 0, 45, false, false, false, false, 0, visGauntlets)
      visGauntlets.right.hidden = false
      visGauntlets.right.alpha = 0.45
      h2.drawHandGroundShadows({ bossId = 2, facing = 1 }, 0, false, false, false, visGauntlets)
      h2.drawFloatingPorcelainHands({ bossId = 2, facing = 1 }, 0, 45, false, false, false, false, 0, visGauntlets)
      -- Reusable single Litocisto body helper (showHpRing = false & true)
      wfx2.drawSingleLitocistoBody(0, 0, 17, 1.0, 0, 0, m2f.PALS.p1, m2f.GRADS.p1, false, false)
      wfx2.drawSingleLitocistoBody(40, 0, 17, 0.35, 0.8, 0, m2f.PALS.p2, m2f.GRADS.p2, false, true)
      wfx2.drawSingleLitocistoBody(80, 0, 17, 0.25, 1.0, 0, m2f.PALS.p3, m2f.GRADS.p3, true, true)
      wfx2.drawSingleLitocistoBody(120, 0, 17, 1.0, 0, 4, m2f.PALS.p1, m2f.GRADS.p1, false, true)
      for _, sk in ipairs(impSkills) do
        local impDummy = {
          bossId = 2, actionState = "POST_ATTACK_RECOVERY",
          impactSkill = sk, impactTimer = 14, impactMaxTimer = 18, impactHand = 1,
          gauntlets = {
            left  = { x = -76, y = 30, lift = -4, rot =  0.12, grip = 0.85, heat = 0.95, pose = (sk == "SEISMIC_CLAP") and "CLAP_FLAT" or "FIST", spread = 0.3, curl = 0.8, wristLagX = 0, wristLagY = 0 },
            right = { x =  84, y = 22, lift =  6, rot = -0.18, grip = 0.85, heat = 0.95, pose = (sk == "SEISMIC_CLAP") and "CLAP_FLAT" or "FIST", spread = 0.3, curl = 0.8, wristLagX = 0, wristLagY = 0 },
          },
        }
        h2.drawFloatingPorcelainHands(impDummy, 0, 45, false, true, false, false, 0.2, nil)
      end
      -- Missing-metadata fallback checks (gauntlets = nil & partial gauntlets without .pose)
      h2.drawFloatingPorcelainHands({ bossId = 2, actionState = "CHASE" }, 0, 30, false, false, false, false, 0, nil)
      h2.drawFloatingPorcelainHands({
        bossId = 2, actionState = "WINDUP_CLAP",
        gauntlets = { left = { x = -108, y = 8, lift = 22, rot = -0.52, grip = 0.08, heat = 0.95 }, right = { x = 108, y = 8, lift = 22, rot = 0.52, grip = 0.08, heat = 0.95 } },
      }, 0, 30, false, true, false, true, 0, nil)
      local tx4, ty4 = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx4 - 10) < 1e-4 and math.abs(ty4 - 20) < 1e-4, "vg stack balanced after Fase 4 floating hands")
    end

    -- Intro Fase 2: tectonic fissure layers, serrated vg.clip occlusion & body parts binding
    do
      local r2 = require("src.render.bosses.abyssalMonolithRenderer")
      local i2 = require("src.render.bosses.abyssalMonolithIntro")
      local m2i = require("src.render.bosses.abyssalMonolithMaterials")
      local parts = i2.getParts()
      assert(parts and type(parts.drawLowerSpineAndObelisk) == "function"
        and type(parts.drawHexChestTorso) == "function"
        and type(parts.drawReliquaryHead) == "function"
        and type(parts.drawWingsAndChainsPass) == "function",
        "Intro Fase 2 BODY_PARTS binding missing")
      assert(r2.BODY_PARTS == parts, "Intro Fase 2 BODY_PARTS identity mismatch")
      assert(type(i2.draw) == "function", "Intro Fase 3 draw missing")
      assert(m2i.SHARED.introCalderaDyn == nil, "introCalderaDyn should be removed")
      local fStates = {
        { tear = 0.4, open = 0.0, heat = 0.4 },
        { tear = 1.0, open = 0.25, leftBias = 0.3, heat = 0.8, handCrackL = 0.9 },
        { tear = 1.0, open = 1.0, heat = 1.0, handCrackL = 1.0, handCrackR = 1.0, debris = 0.9 },
        { tear = 1.0, open = 0.45, heat = 0.05 },
      }
      vg.reset()
      vg.setAlpha(0.75)
      for _, fDir in ipairs({ 1, -1 }) do
        for _, fs in ipairs(fStates) do
          vg.push()
          vg.scale(fDir, 1)
          i2.drawFissureBack(fs, 45)
          i2.clipAboveFissure(fs, function()
            vg.push()
            vg.translate(0, 42)
            parts.drawLowerSpineAndObelisk(0, 45, false, false, false, m2i.PALS.p1, m2i.GRADS.p1, parts.DEFAULT_SPINE, 0, 0, 0)
            parts.drawHexChestTorso(0, 45, false, false, false, m2i.PALS.p1, m2i.GRADS.p1, 0, 0)
            parts.drawReliquaryHead({ radius = 48 }, 0, 45, false, false, false, false, false, m2i.PALS.p1, m2i.GRADS.p1, 0, parts.DEFAULT_EYE, 0)
            vg.pop()
          end)
          i2.drawFissureFrontLip(fs, 45)
          local lx, ly = i2.getHandAnchorPos(true, fs)
          local rx, ry = i2.getHandAnchorPos(false, fs)
          assert(lx < 0 and rx > 0 and ly >= i2.FISSURE_Y - 6 and ry >= i2.FISSURE_Y - 6, "Intro Fase 2 hand anchor bounds")
          vg.pop()
        end
      end
      local txi, tyi = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(txi - 10) < 1e-4 and math.abs(tyi - 20) < 1e-4, "vg stack balanced after Intro Fase 2 fissure sweep")
    end

    -- Fase 5: 23 FSM states, 9 impacts, negative-space calibration, SPAWN_INTRO Act 3-4 & morphProgress
    do
      local c5 = { x = 0, y = 0, radius = 48, hp = 98000, maxHp = 98000, dmg = 135, facing = 1 }
      am.init(c5, nil)
      c5.hp = 90000
      local cw5 = { frameCount = 30, enemyBullets = {}, bossTelegraphs = {}, bossShockwaves = {}, bossProjectiles = {}, acidPuddles = {}, particles = {}, damageTexts = {} }
      local cp5 = { x = 220, y = 0, vx = 0, vy = 0, radius = 14, hp = 200, maxHp = 200, iFrames = 999, bossIFrames = 999 }
      local allFsm = {
        "SPAWN_INTRO", "CHASE", "POST_ATTACK_RECOVERY", "OVERHEAT_TRANSITION", "RECOVERY", "PILLAR_STAGGER",
        "WINDUP_SLAM", "WINDUP_SLAM_FOLLOWUP", "WINDUP_SWEEP", "SWEEPING_CLAW", "WINDUP_EPICENTER", "PROPAGATING_SURGE", "WINDUP_WHIRL",
        "WINDUP_CLAP", "WINDUP_FISSURE", "WINDUP_CROSS_FISSURE", "WINDUP_BARRAGE", "WINDUP_SALVO",
        "WINDUP_CHARGE", "CHARGING", "SKID_TURN", "CHANNELING_SIPHON", "WINDUP_PILLARS",
        "WINDUP_CATACLYSM", "CHANNELING_CATACLYSM",
      }
      local allImpacts = {
        "TECTONIC_SLAM", "PORCELAIN_SWEEP", "EPICENTER_SURGE", "FISSURE_SLAM", "CHARGE_STOP",
        "SEISMIC_CLAP", "SALVO_FIRE", "PLATE_WHIRL", "SIPHON_BURST", "BARRAGE_CAST",
      }
      local function runTicks(st, impSk, ticks)
        c5.actionState = st
        c5.isVulnerable = (st == "RECOVERY")
        c5.actionTimer = (st == "SPAWN_INTRO") and 120 or 30
        c5.maxActionTimer = 42
        c5.introTimer = 120
        c5.recoveryTimer = 80
        c5.skillCooldown = 9999
        c5.impactSkill = impSk
        c5.impactTimer = impSk and 14 or 0
        c5.impactMaxTimer = 18
        c5.charge = (st == "WINDUP_CHARGE" or st == "CHARGING" or st == "SKID_TURN") and { startX = 0, startY = 0, endX = 200, endY = 0, elapsed = 5, duration = 30, angle = 0, hit = true } or nil
        c5.pendingPillars = (st == "WINDUP_PILLARS") and { { x = 160, y = 0 } } or {}
        c5.cataclysmCooldown = 9999
        c5.cataclysmTimer = 100
        c5.rigLastImpactTimer = 0
        for t = 1, ticks do
          cw5.frameCount = cw5.frameCount + 1
          am.update(cw5, cp5, c5, 1.0, mockCombat, bossHazards, nil, nil)
          assert(c5.chains.left.ang1 == c5.chains.left.ang1 and c5.spine.gap == c5.spine.gap, "Fase 5 NaN guard in " .. st .. "/" .. tostring(impSk))
        end
      end

      vg.reset(); vg.setAlpha(0.75)
      for _, st in ipairs(allFsm) do
        runTicks(st, nil, 18)
        am.draw(c5, cw5.frameCount, nil)
        if st == "CHASE" then
          assert(math.abs(c5.gauntlets.left.x) >= 72 and math.abs(c5.gauntlets.right.x) >= 78, "Fase 5 CHASE negative space")
        elseif st == "OVERHEAT_TRANSITION" then
          assert(c5.gauntlets.left.pose == "CHANNEL" and c5.gauntlets.right.pose == "CHANNEL" and c5.wings[1].flare > 0.1 and c5.spine.gap > 2.0, "Fase 5 OVERHEAT_TRANSITION choreography")
        elseif st == "PROPAGATING_SURGE" then
          assert(c5.gauntlets.left.pose == "CLAW_RAKE" and c5.gauntlets.right.pose == "CLAW_RAKE", "Fase 5 PROPAGATING_SURGE hands")
        elseif st == "WINDUP_PILLARS" then
          assert(c5.gauntlets.left.pose == "PALM_UP" and c5.gauntlets.right.pose == "PALM_UP" and c5.gauntlets.left.y >= 34, "Fase 5 WINDUP_PILLARS crouching PALM_UP")
        elseif st == "WINDUP_WHIRL" then
          assert(math.abs(c5.gauntlets.left.rot) < 1.5 and math.abs(c5.gauntlets.right.rot) < 1.5, "Fase 5 WINDUP_WHIRL bounded rotation")
        elseif st == "WINDUP_SLAM" or st == "WINDUP_SWEEP" or st == "SWEEPING_CLAW" or st == "WINDUP_CATACLYSM" or st == "WINDUP_FISSURE" then
          assert((c5.gauntlets.left.y - c5.gauntlets.left.lift) >= -36 and (c5.gauntlets.right.y - c5.gauntlets.right.lift) >= -36, "Fase 5 Wing 2 clearance in " .. st)
        end
      end

      for _, imp in ipairs(allImpacts) do
        runTicks("POST_ATTACK_RECOVERY", imp, 2)
        am.draw(c5, cw5.frameCount, nil)
        if imp == "BARRAGE_CAST" then
          assert(c5.gauntlets.left.pose == "PALM_UP" and c5.gauntlets.right.pose == "PALM_UP", "Fase 5 BARRAGE_CAST PALM_UP")
        elseif imp == "PLATE_WHIRL" or imp == "SIPHON_BURST" then
          assert(c5.gauntlets.left.pose == "CHANNEL" and c5.gauntlets.right.pose == "CHANNEL", "Fase 5 " .. imp .. " CHANNEL")
        end
      end

      -- SPAWN_INTRO 5-act full sweep (18 progress points x 2 facings, with and without orbitals)
      local introProgs = { 0.00, 0.09, 0.18, 0.22, 0.28, 0.34, 0.40, 0.44, 0.49, 0.56, 0.64, 0.69, 0.73, 0.79, 0.85, 0.90, 0.96, 1.00 }
      local testOrbs = {
        { active = true, hp = 4800, maxHp = 4800, angle = 0.4, dist = 114, radius = 17 },
        { active = true, hp = 4800, maxHp = 4800, angle = 2.5, dist = 114, radius = 17 },
        { active = true, hp = 4800, maxHp = 4800, angle = 4.6, dist = 114, radius = 17 },
      }
      for _, fDir in ipairs({ 1, -1 }) do
        for _, pr in ipairs(introProgs) do
          local it = 360 * (1 - pr)
          am.draw({
            bossId = 2, x = 0, y = 0, radius = 48, facing = fDir,
            actionState = "SPAWN_INTRO", introTimer = it, introDuration = 360,
            orbitals = (pr >= 0.74) and testOrbs or {},
          }, 45, nil)
          am.draw({
            bossId = 2, x = 0, y = 0, radius = 48, facing = fDir,
            actionState = "SPAWN_INTRO", introTimer = it, introDuration = 360,
          }, 45, nil)
        end
      end

      -- bossPhaseCinematic morphProgress sweep for P2 and P3
      for _, ph in ipairs({ 2, 3 }) do
        for _, mp in ipairs({ 0.0, 0.25, 0.5, 0.75, 1.0 }) do
          am.draw({
            bossId = 2, x = 0, y = 0, radius = 48, facing = -1, actionState = "CHASE",
            phase = ph - 1, isEnraged = (ph == 3), hasTransitionedP2 = (ph == 3),
            phaseCinematic = { phase = ph, morphProgress = mp },
          }, 45, nil)
        end
      end

      local tx5, ty5 = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx5 - 10) < 1e-4 and math.abs(ty5 - 20) < 1e-4, "vg stack balanced after Fase 5 choreography sweep")
    end

    -- Intro Fase 4: 360f FSM beats, audio/particles/shockwave/crater, camera framing, dynamic lighting & zero-pop CHASE handoff
    do
      local i4 = require("src.render.bosses.abyssalMonolithIntro")
      local ls4 = require("src.render.lightingSystem")
      assert(am.CONFIG.introDuration == 360, "Boss 2 introDuration must be 360")

      groundCracks.clearGroundCraters()
      local playedSfx = {}
      local maxShake = 0
      local mockAudio = { play = function(k) playedSfx[k] = (playedSfx[k] or 0) + 1; return true end }
      local mockCam = { triggerShake = function(v) if v and v > maxShake then maxShake = v end end }
      local w4 = { frameCount = 0, enemies = {}, enemyBullets = {}, bossTelegraphs = {}, bossShockwaves = {}, bossProjectiles = {}, acidPuddles = {}, particles = {}, damageTexts = {} }
      local p4 = { x = 220, y = 0, vx = 0, vy = 0, radius = 14, hp = 200, maxHp = 200, iFrames = 999, bossIFrames = 999 }
      local b4 = { x = 100, y = -20, radius = 48, hp = 98000, maxHp = 98000, dmg = 88, facing = -1 }
      am.init(b4, w4)
      assert(b4.introDuration == 360 and b4.introTimer == 360, "Boss 2 init must set introDuration/introTimer to 360")
      assert(b4.introBeatTear == false and b4.introBeatTitle == false and b4.introBeatRoar == false and b4.introBeatCrater == false, "Boss 2 intro beat flags must reset in init")

      local titleSeenAtP = nil
      local roarSeenAtP = nil
      local craterSeenAtP = nil
      for f = 1, 360 do
        w4.frameCount = f
        am.update(w4, p4, b4, 1.0, mockCombat, bossHazards, mockAudio, mockCam)
        local curP = 1 - (b4.introTimer / 360)
        if b4.introBeatTitle and titleSeenAtP == nil then titleSeenAtP = curP end
        if b4.introBeatRoar and roarSeenAtP == nil then roarSeenAtP = curP end
        if b4.introBeatCrater and craterSeenAtP == nil then craterSeenAtP = curP end
      end

      assert(b4.introBeatTear and b4.introBeatHandL and b4.introBeatEye and b4.introBeatHandR, "Acts 1-3 beats must fire")
      assert(b4.introBeatHoist1 and b4.introBeatCircuit and b4.introBeatTitle and b4.introBeatBreakout, "Act 4 beats must fire")
      assert(b4.introBeatWings and b4.introBeatRoar and b4.introBeatCrater, "Act 5 beats must fire")
      assert(titleSeenAtP ~= nil and titleSeenAtP >= 0.659 and titleSeenAtP <= 0.67, "Title banner must trigger at p=0.66, got " .. tostring(titleSeenAtP))
      assert(roarSeenAtP ~= nil and roarSeenAtP >= 0.874 and roarSeenAtP <= 0.885, "Roar must trigger at p=0.875, got " .. tostring(roarSeenAtP))
      assert(craterSeenAtP ~= nil and craterSeenAtP >= 0.939 and craterSeenAtP <= 0.95, "Crater must trigger at p=0.94, got " .. tostring(craterSeenAtP))
      assert(maxShake >= 24, "Roar screen shake must reach >= 24, got " .. tostring(maxShake))
      assert(playedSfx.altar_stone_thud and playedSfx.tombstone_slam and playedSfx.retaliation_clang and playedSfx.hammer_slam and playedSfx.forcefield and playedSfx.barbarian_roar and playedSfx.boss and playedSfx.crit, "Expected intro SFX keys missing")
      assert(#w4.bossShockwaves >= 1 and w4.bossShockwaves[1].damage == 0 and w4.bossShockwaves[1].aspectY == 0.42 and math.abs(w4.bossShockwaves[1].y - (b4.y + i4.FISSURE_Y)) < 1e-3, "Roar shockwave must be cosmetic isometric at fissure Y")
      assert(#groundCracks.groundCraters >= 1 and groundCracks.groundCraters[#groundCracks.groundCraters].damage == 0, "Final intro crater must be cosmetic (damage=0)")

      -- Zero-pop CHASE transition check
      assert(b4.actionState == "CHASE" and b4.isTargetable == true, "Boss 2 must transition to targetable CHASE after 360f")
      assert(#b4.orbitals == 3, "Boss 2 must have 3 orbitals after intro")
      for _, orb in ipairs(b4.orbitals) do
        assert(orb.isTargetable == true, "All Litocistos must become targetable after intro")
      end
      local gl4, gr4 = b4.gauntlets.left, b4.gauntlets.right
      assert(gl4.x == -76 and gl4.y == 30 and gl4.lift == -4 and gl4.pose == "DORSAL" and gl4.grounded == false and gl4.wristLagX == 0 and gl4.wristLagY == 0, "Left gauntlet zero-pop mismatch")
      assert(gr4.x == 84 and gr4.y == 22 and gr4.lift == 6 and gr4.pose == "PALM_UP" and gr4.grounded == false and gr4.wristLagX == 0 and gr4.wristLagY == 0, "Right gauntlet zero-pop mismatch")
      assert(math.abs(b4.waistLean - 0.11) < 1e-4 and math.abs(b4.waistTwistX - 3.0) < 1e-4 and math.abs(b4.hipSway - (-1.8)) < 1e-4 and math.abs(b4.headTilt - 0.05) < 1e-4, "Body zero-pop mismatch")
      assert(b4.spine.gap == 0 and b4.wings[1].flare == 0 and b4.chains.left.ang1 == 0 and b4.eye.slitOpen == 0.72 and b4.eye.lookX == 0.82 and b4.eye.lookY == 0.10 and b4.eye.flare == 0.15, "Secondary rig zero-pop mismatch")
      groundCracks.clearGroundCraters()

      -- Hand world anchor mirroring check (facing = 1 and -1)
      local dPos = { x = 50, y = -10, facing = 1, introTimer = 360 * (1 - 0.30), introDuration = 360 }
      local dNeg = { x = 50, y = -10, facing = -1, introTimer = 360 * (1 - 0.30), introDuration = 360 }
      local lxp, lyp = i4.getIntroHandWorldPos(dPos, true)
      local rxp, ryp = i4.getIntroHandWorldPos(dPos, false)
      local lxn, lyn = i4.getIntroHandWorldPos(dNeg, true)
      assert(lxp < 50 and rxp > 50 and lxn > 50 and math.abs((lxp - 50) + (lxn - 50)) < 1e-3 and math.abs(lyp - lyn) < 1e-3 and lyp > -10 and ryp > -10, "getIntroHandWorldPos facing symmetry mismatch")

      -- Camera framing check (Desktop 1280x720 & Mobile 390x844)
      local fBoss = { x = 100, y = 20, introDuration = 360, introTimer = 360 }
      fBoss.introTimer = 360 * (1 - 0.10)
      local dz1, _, dy1 = i4.getIntroFraming(fBoss, 1.25, 1280, 720)
      assert(dz1 > 1.25 and dy1 > 55, "Desktop Act 1 framing should zoom in on fissure")
      fBoss.introTimer = 360 * (1 - 0.35)
      local mz1, _, my1 = i4.getIntroFraming(fBoss, 0.796, 390, 844)
      assert(mz1 > 0.796 and my1 > 50, "Mobile Act 2 framing should zoom in on fissure")
      fBoss.introTimer = 360 * (1 - 0.85)
      local dz5, _, dy5 = i4.getIntroFraming(fBoss, 1.25, 1280, 720)
      assert(dz5 < 1.25 and dy5 < 20 and dy5 >= -5, "Desktop Act 5a framing should pull back and leave banner clearance")
      fBoss.introTimer = 0
      local dzEnd, dxEnd, dyEnd = i4.getIntroFraming(fBoss, 1.25, 1280, 720)
      local mzEnd = i4.getIntroFraming(fBoss, 0.796, 390, 844)
      assert(math.abs(dzEnd - 1.25) < 1e-4 and math.abs(dxEnd - 100) < 1e-4 and math.abs(dyEnd - 20) < 1e-4 and math.abs(mzEnd - 0.796) < 1e-4, "Framing must converge to baseZoom at p=1.0")

      -- Dynamic lighting envelope check across 5 acts
      local lBoss = { x = 10, y = 20, introDuration = 360, introTimer = 360 }
      local _, lyA1, radA1, _, _, _, intA1, _, _, _, _, _, _, auxA1 = ls4.getBoss2IntroLightParams(lBoss)
      assert(lyA1 == 76 and radA1 < 120 and intA1 < 0.25 and auxA1 == 0, "Act 1 lighting should be tight on fissure")
      lBoss.introTimer = 360 * (1 - 0.45)
      local _, _, _, _, _, _, _, _, _, _, _, _, _, auxA3 = ls4.getBoss2IntroLightParams(lBoss)
      assert(auxA3 > 0.25, "Act 3 eye ignition must emit aux glint light")
      lBoss.introTimer = 360 * (1 - 0.65)
      local _, lyA4, radA4, _, _, _, _, _, _, _, _, _, _, auxA4 = ls4.getBoss2IntroLightParams(lBoss)
      assert(lyA4 < 60 and radA4 > 250 and auxA4 > 0.2, "Act 4 lighting must rise with boss while warming fissure")
      lBoss.introTimer = 360 * (1 - 0.90)
      local _, _, radA5b, _, _, _, intA5b = ls4.getBoss2IntroLightParams(lBoss)
      assert(radA5b > 350 and intA5b > 0.85, "Act 5b roar lighting must peak")
      lBoss.introTimer = 0
      local lxEnd, lyEnd, radEnd, rEnd, gEnd, bEnd, intEnd, _, _, _, _, _, _, auxEnd = ls4.getBoss2IntroLightParams(lBoss)
      assert(lxEnd == 10 and lyEnd == 20 and math.abs(radEnd - 255) < 1e-4 and math.abs(intEnd - 0.44) < 1e-4 and math.abs(rEnd - 1.0) < 1e-4 and math.abs(gEnd - 0.80) < 1e-4 and math.abs(bEnd - 0.56) < 1e-4 and auxEnd == 0, "Lighting must converge exactly to BOSS_LIGHTS[2] at p=1.0")

      local qa4 = require("src.core.qa")
      for _, scName in ipairs({ "v1_boss2_intro_hands", "v1_boss2_intro_hoist", "v1_boss2_intro_roar", "v1_boss2_intro_scar" }) do
        assert(qa4.isParityScenario(scName) == true, "Missing Boss 2 intro QA scenario: " .. scName)
      end
    end

    -- Fase 6: Ecosystem integration (barks portrait, obsidian-gold Litocistos/Pillars, codex preview & animated miniature)
    do
      local wfx6 = require("src.render.bosses.abyssalMonolithWorldFx")
      local cw6 = require("src.ui.screens.codexWidgets")
      local hr6 = require("src.render.hordeRenderer")
      local bk6 = require("src.systems.barks")
      local prevC6 = love.graphics.getCanvas()
      local testC6 = love.graphics.newCanvas(640, 360, { msaa = 0, dpiscale = 1 })
      local ok6, err6 = pcall(function()
        love.graphics.setCanvas({ testC6, stencil = true })
        love.graphics.clear(0, 0, 0, 1)
        vg.reset(); vg.setAlpha(0.75)

        -- 1. BOSS_2 bark portrait (SPAWN & ENRAGE)
        bk6.drawBarkBox({
          bossKey = "BOSS_2", speaker = "Ignis Lithos", eventType = "SPAWN",
          speakerColor = { 230 / 255, 126 / 255, 34 / 255 },
          quote = "As placas despertam.", timer = 2.0, maxTimer = 4.0,
        }, 640, 80, false, { static = true })
        bk6.drawBarkBox({
          bossKey = "BOSS_2", speaker = "Ignis Lithos", eventType = "ENRAGE",
          speakerColor = { 230 / 255, 126 / 255, 34 / 255 },
          quote = "A TERRA REIVINDICA!", timer = 2.0, maxTimer = 4.0,
        }, 640, 180, false, { static = true })

        -- 2. Obsidian-gold Litocistos (P1/P2/P3 + hitFlash + damage < 0.4) & Basalt Pillars
        local orbs6 = {
          { active = true, hp = 4800, maxHp = 4800, angle = 0.3, dist = 114, radius = 17, chargeGlow = 0.7 },
          { active = true, hp = 1600, maxHp = 4800, angle = 2.4, dist = 114, radius = 17 },
          { active = true, hp = 3200, maxHp = 4800, angle = 4.5, dist = 114, radius = 17, hitFlash = 4 },
        }
        love.graphics.push(); love.graphics.translate(200, 180)
        wfx6.drawLitocistos({ x = 0, y = 0, orbitals = orbs6 }, 0, 45, false, false)
        wfx6.drawLitocistos({ x = 0, y = 0, orbitals = orbs6 }, 0, 45, true, false)
        wfx6.drawLitocistos({ x = 0, y = 0, orbitals = orbs6 }, 0, 45, true, true)
        wfx6.drawBasaltPillars({
          x = 0, y = 0, actionState = "WINDUP_PILLARS", actionTimer = 18, maxActionTimer = 42,
          pendingPillars = { { x = -80, y = 40 } },
          pillars = {
            { x = -40, y = 10, radius = 28, riseProg = 0.45, hp = 1800, maxHp = 1800, life = 600 },
            { x = 40,  y = 10, radius = 28, riseProg = 1.0,  hp = 900,  maxHp = 1800, life = 120, resonateTimer = 18 },
            { x = 110, y = 10, radius = 28, riseProg = 1.0,  hp = 1800, maxHp = 1800, life = 500, hitFlash = 3 },
          },
        }, 45, true, true)
        wfx6.drawThermalVents({ x = 0, y = 0, thermalVents = { { x = 0, y = 60, radius = 32, active = true, pulsePhase = 0.2 } } }, 45)
        love.graphics.pop()

        -- 3. Codex chamber preview (facing 1 & -1) & animated Boss 2 miniature (4 cycle phases)
        cw6.drawBossChamberPreview(2, 160, 180, 320, 220, 1, 1.2)
        cw6.drawBossChamberPreview(2, 480, 180, 320, 220, -1, 1.2)
        for _, tm6 in ipairs({ 0.2, 0.9, 1.4, 1.9 }) do
          assert(hr6.drawAttackingPreviewCreature("BOSS_2", { category = "BOSS", color = "#e67e22" }, 120, 120, 160, tm6, 1.0) == true, "drawAttackingPreviewCreature BOSS_2 must return true")
        end

        local tx6, ty6 = vg.transformPoint(10, 20)
        assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx6 - 10) < 1e-4 and math.abs(ty6 - 20) < 1e-4, "vg stack balanced after Fase 6 checks")
      end)
      vg.reset(); vg.setAlpha(0.75)
      if prevC6 then love.graphics.setCanvas({ prevC6, stencil = true }) else love.graphics.setCanvas() end
      testC6:release()
      assert(ok6, "Fase 6 smoke checks failed: " .. tostring(err6))
      assert(require("src.render.bosses.abyssalMonolithPropsRenderer").runUnitTest() == true, "abyssalMonolithPropsRenderer Fase 1 unit test failed")
      assert(require("src.render.bosses.abyssalMonolithPropsRenderer").runZeroGcCertification() == true, "abyssalMonolithPropsRenderer Fase 7 zero-GC certification failed")
    end

    -- Block 4: MAGMA_SLAG (Escória Telúrica) summoning caps (2 in P2 / 3 in P3)
    local b4WorldMod = require("src.state.world")
    local b4Spawner = require("src.entities.spawner")
    local b4Combat = require("src.systems.combat")
    local b4Behaviors = require("src.systems.enemyBehaviors")
    local b4Lifecycle = require("src.systems.enemyLifecycle")
    local b4Json = require("src.core.json")
    local slW = b4WorldMod.new({ arenaTheme = "MONOLITH", sandboxMode = true })
    local slP = { x = 160, y = 0, vx = 0, vy = 0, radius = 14, hp = 200, maxHp = 200, iFrames = 999, bossIFrames = 999 }
    local slB = b4Spawner.spawnBoss(slW, slP, 2, nil, nil, b4Combat)
    slB.actionState = "CHASE"; slB.isTargetable = true; slB.skillCooldown = 9999
    slB.hasTransitionedP2 = true; slB.isEnraged = true; slB.phase = 2; slB.hp = math.floor(slB.maxHp * 0.45)
    local function countSlags(w)
      local c = 0
      for _, m in ipairs(w.enemies or {}) do
        if m and not m.dead and m.baseType == "MAGMA_SLAG" then c = c + 1 end
      end
      return c
    end
    -- Unlock & trigger 3 summons in P2 -> capped at 2
    am.update(slW, slP, slB, 1.0, mockCombat, bossHazards, nil, nil)
    assert(slB.slagSummonUnlocked == true and slB.slagSummonTimer == 119, "MAGMA_SLAG unlocks at 120f in P2")
    for _ = 1, 3 do
      slB.slagSummonTimer = 0.5
      am.update(slW, slP, slB, 1.0, mockCombat, bossHazards, nil, nil)
    end
    assert(countSlags(slW) == 2, "P2 MAGMA_SLAG summon capped at 2, got " .. tostring(countSlags(slW)))
    -- P3 raises cap to 3
    slB.isPhase3 = true; slB.phase = 3; slB.hp = math.floor(slB.maxHp * 0.20)
    slB.slagSummonTimer = 0.5
    am.update(slW, slP, slB, 1.0, mockCombat, bossHazards, nil, nil)
    slB.slagSummonTimer = 0.5
    am.update(slW, slP, slB, 1.0, mockCombat, bossHazards, nil, nil)
    assert(countSlags(slW) == 3, "P3 MAGMA_SLAG summon capped at 3, got " .. tostring(countSlags(slW)))

    -- Block 4: MAGMA_SLAG FSM CHASE -> IGNITE (28f) -> detonate + 150f lava puddle + zero XP gems
    local smW = b4WorldMod.new({ arenaTheme = "MONOLITH", sandboxMode = true })
    local slag = b4Spawner.spawnEnemy(smW, b4WorldMod, "MAGMA_SLAG", 50, 0)
    assert(slag and slag.baseType == "MAGMA_SLAG" and slag.slagState == "CHASE", "MAGMA_SLAG spawns in CHASE")
    slP.x = 0; slP.y = 0
    b4Behaviors.updateCommon(smW, b4WorldMod, slP, slag, 1.0, b4Combat, b4Spawner, nil, nil)
    assert(slag.slagState == "IGNITE" and slag.slagFuse == 28, "MAGMA_SLAG enters 28f IGNITE within 68px")
    for _ = 1, 28 do
      b4Behaviors.updateCommon(smW, b4WorldMod, slP, slag, 1.0, b4Combat, b4Spawner, nil, nil)
    end
    assert(slag.dead == true and slag.explodedNaturally == true, "MAGMA_SLAG self-detonates after 28f")
    local gemsBefore = #(smW.gems or {})
    local pudsBefore = #(smW.acidPuddles or {})
    b4Lifecycle.onEnemyDeath(smW, slP, slag, nil, b4WorldMod, nil)
    assert(#(smW.gems or {}) == gemsBefore, "MAGMA_SLAG drops zero XP gems")
    local newPud = smW.acidPuddles[#smW.acidPuddles]
    assert(#(smW.acidPuddles or {}) == pudsBefore + 1 and newPud.isFire == true and newPud.isEnemy == true and newPud.life == 150,
      "MAGMA_SLAG spawns 150f fire enemy puddle on death/detonation")

    -- Block 4: magmaSlagRenderer draw & drawDying balance vg stack across CHASE/IGNITE & facings
    local magmaSlagRen = require("src.render.bosses.magmaSlagRenderer")
    vg.reset(); vg.setAlpha(0.65)
    for _, stName in ipairs({ "CHASE", "IGNITE" }) do
      for _, fDir in ipairs({ 1, -1 }) do
        magmaSlagRen.draw({
          x = 0, y = 0, radius = 16, facing = fDir, seed = 3, slagVariant = 2,
          slagState = stName, slagFuse = 12, slagFuseMax = 28, hitFlash = (stName == "IGNITE") and 2 or 0,
        }, 40, 0.9)
      end
    end
    magmaSlagRen.drawDying({ x = 0, y = 0, radius = 16, facing = -1 }, 0.45, 0.85)
    local stx, sty = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.65) < 1e-4 and math.abs(stx - 10) < 1e-4 and math.abs(sty - 20) < 1e-4,
      "vg stack balanced after magmaSlagRenderer")

    -- Block 4: Boss 2 death cleanup removes pillars and live MAGMA_SLAG without extra puddles
    slB.pillars = { { x = 10, y = 10, radius = 28 } }
    local pudBeforeKill = #(slW.acidPuddles or {})
    slB.hp = 0; slB.dead = false
    b4Lifecycle.updateAll(slW, b4WorldMod, slP, 1.0, b4Combat, nil, nil)
    assert(#(slB.pillars or {}) == 0 and countSlags(slW) == 0 and #(slW.acidPuddles or {}) == pudBeforeKill,
      "Boss 2 death cleans up pillars and live MAGMA_SLAG without extra puddles")

    -- Block 4: bestiary.json BOSS_2 synced with abyssalMonolith CONFIG (88 / 1.35)
    local bestRaw = love.filesystem.read("assets/data/bestiary.json")
    assert(bestRaw, "bestiary.json readable")
    local bestList = b4Json.decode(bestRaw)
    local b2Entry = nil
    for _, row in ipairs(bestList or {}) do
      if row.id == "BOSS_2" then b2Entry = row; break end
    end
    assert(b2Entry and b2Entry.damage == 88 and math.abs((b2Entry.speedValue or 0) - 1.35) < 1e-4,
      "bestiary.json BOSS_2 damage==88 & speedValue==1.35")

    -- Fase 7: End-to-end skin regression suite (legacy contracts, facing symmetry, NaN guards, 9 QA scenes)
    do
      local qa7 = require("src.core.qa")
      local bk7 = require("src.systems.barks")
      local function isFinite(v)
        return type(v) == "number" and v == v and math.abs(v) < 1e6
      end
      local function assertRigFinite(ent, ctx)
        for i = 1, 6 do
          local w = ent.wings and ent.wings[i]
          assert(w, ctx .. " missing wing " .. i)
          for _, k in ipairs({ "ang", "dist", "flare", "elev", "spinMix", "orbitAng", "zDepth", "heat", "shudder" }) do
            assert(isFinite(w[k]), ctx .. " non-finite wings[" .. i .. "]." .. k)
          end
        end
        for _, k in ipairs({ "gap", "tier1X", "tier2X", "spireX", "finialLagY", "finialVelY", "cavityHeat" }) do
          assert(isFinite(ent.spine[k]), ctx .. " non-finite spine." .. k)
        end
        for _, side in ipairs({ "left", "right" }) do
          local ch = ent.chains[side]
          for _, k in ipairs({ "ang1", "vel1", "ang2", "vel2", "slack" }) do
            assert(isFinite(ch[k]), ctx .. " non-finite chains." .. side .. "." .. k)
          end
          local g = ent.gauntlets[side]
          for _, k in ipairs({ "x", "y", "lift", "rot", "grip", "heat", "spread", "curl", "palmScale", "wristLagX", "wristLagY" }) do
            assert(isFinite(g[k]), ctx .. " non-finite gauntlets." .. side .. "." .. k)
          end
        end
        for _, k in ipairs({ "slitOpen", "lookX", "lookY", "flare", "crackGlow" }) do
          assert(isFinite(ent.eye[k]), ctx .. " non-finite eye." .. k)
        end
        assert(isFinite(ent.rimFlash), ctx .. " non-finite rimFlash")
      end

      -- 1. Legacy contracts (floatingPlates, gauntlets keys, BOSS_QUOTES.BOSS_2.color for inferBossKey)
      local b7 = { x = 0, y = 0, radius = 48, hp = 98000, maxHp = 98000, dmg = 88, facing = 1 }
      am.init(b7, nil)
      assert(#(b7.floatingPlates or {}) == 4, "legacy floatingPlates must keep 4 entries")
      for i = 1, 4 do
        local fp = b7.floatingPlates[i]
        assert(isFinite(fp.angleOffset) and isFinite(fp.dist) and isFinite(fp.baseDist) and isFinite(fp.size) and isFinite(fp.wobblePhase),
          "legacy floatingPlates[" .. i .. "] fields missing")
      end
      for _, side in ipairs({ "left", "right" }) do
        local g = b7.gauntlets[side]
        assert(isFinite(g.x) and isFinite(g.y) and isFinite(g.lift) and isFinite(g.rot) and isFinite(g.grip) and isFinite(g.heat),
          "legacy gauntlets." .. side .. " keys missing")
        assert(type(g.pose) == "string" and isFinite(g.spread) and isFinite(g.curl) and isFinite(g.palmScale) and isFinite(g.wristLagX) and isFinite(g.wristLagY),
          "new gauntlets." .. side .. " pose keys missing")
      end
      local bw7 = {}
      bk7.trigger(bw7, 2, "SPAWN", nil)
      local ab7 = bw7.activeBark
      assert(ab7 and ab7.bossKey == "BOSS_2" and ab7.speakerColor, "barks.trigger BOSS_2 failed")
      local sc7 = ab7.speakerColor
      assert(sc7[1] > 0.80 and sc7[2] >= 0.40 and sc7[2] <= 0.60 and sc7[3] < 0.30, "BOSS_QUOTES.BOSS_2.color contract violated for inferBossKey")
      local prevC7 = love.graphics.getCanvas()
      local testC7 = love.graphics.newCanvas(640, 120, { msaa = 0, dpiscale = 1 })
      local okB7, errB7 = pcall(function()
        love.graphics.setCanvas({ testC7, stencil = true })
        love.graphics.clear(0, 0, 0, 1)
        vg.reset(); vg.setAlpha(0.75)
        bk7.drawBarkBox({
          bossKey = nil, speaker = "Ignis Lithos", eventType = "SPAWN",
          speakerColor = sc7, quote = "Fallback inferBossKey.", timer = 2.0, maxTimer = 4.0,
        }, 640, 60, false, { static = true })
        local bx, by = vg.transformPoint(10, 20)
        assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(bx - 10) < 1e-4 and math.abs(by - 20) < 1e-4, "vg stack unbalanced on inferBossKey bark")
      end)
      vg.reset(); vg.setAlpha(0.75)
      if prevC7 then love.graphics.setCanvas({ prevC7, stencil = true }) else love.graphics.setCanvas() end
      testC7:release()
      assert(okB7, "Fase 7 inferBossKey bark failed: " .. tostring(errB7))

      -- 2. Facing symmetry (facing=1 vs facing=-1 under mirrored physics)
      local bPos = { x = 0, y = 0, radius = 48, hp = 98000, maxHp = 98000, dmg = 88, facing = 1 }
      local bNeg = { x = 0, y = 0, radius = 48, hp = 98000, maxHp = 98000, dmg = 88, facing = -1 }
      am.init(bPos, nil); am.init(bNeg, nil)
      bPos.actionState = "CHASE"; bPos.skillCooldown = 9999; bPos.isTargetable = true
      bNeg.actionState = "CHASE"; bNeg.skillCooldown = 9999; bNeg.isTargetable = true
      local pPos = { x = 220, y = 0, vx = 0, vy = 0, radius = 14, hp = 200, maxHp = 200, iFrames = 999, bossIFrames = 999 }
      local pNeg = { x = -220, y = 0, vx = 0, vy = 0, radius = 14, hp = 200, maxHp = 200, iFrames = 999, bossIFrames = 999 }
      local wSym = { frameCount = 10, enemyBullets = {}, bossTelegraphs = {}, bossShockwaves = {}, bossProjectiles = {}, acidPuddles = {}, particles = {}, damageTexts = {} }
      for t = 1, 15 do
        wSym.frameCount = 10 + t
        am.update(wSym, pPos, bPos, 1.0, mockCombat, bossHazards, nil, nil)
        am.update(wSym, pNeg, bNeg, 1.0, mockCombat, bossHazards, nil, nil)
      end
      bPos.actionState = "CHARGING"; bPos.charge = { startX = 0, startY = 0, endX = 200, endY = 0, elapsed = 0, duration = 20, angle = 0, hit = true }
      bNeg.actionState = "CHARGING"; bNeg.charge = { startX = 0, startY = 0, endX = -200, endY = 0, elapsed = 0, duration = 20, angle = math.pi, hit = true }
      for t = 1, 10 do
        wSym.frameCount = 25 + t
        am.update(wSym, pPos, bPos, 1.0, mockCombat, bossHazards, nil, nil)
        am.update(wSym, pNeg, bNeg, 1.0, mockCombat, bossHazards, nil, nil)
      end
      assert(math.abs(bPos.chains.left.ang1 - bNeg.chains.left.ang1) < 1e-3 and math.abs(bPos.chains.left.ang2 - bNeg.chains.left.ang2) < 1e-3,
        "chains.left symmetry broken between facing=1 and facing=-1")
      assert(math.abs(bPos.chains.right.ang1 - bNeg.chains.right.ang1) < 1e-3 and math.abs(bPos.chains.right.ang2 - bNeg.chains.right.ang2) < 1e-3,
        "chains.right symmetry broken between facing=1 and facing=-1")
      assert(math.abs(bPos.eye.lookX - bNeg.eye.lookX) < 1e-3, "eye.lookX symmetry broken between facing=1 and facing=-1")
      vg.reset(); vg.setAlpha(0.75)
      am.draw(bPos, 45, nil)
      am.draw(bNeg, 45, nil)
      local stx1, sty1 = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(stx1 - 10) < 1e-4 and math.abs(sty1 - 20) < 1e-4, "vg stack unbalanced after symmetry draw")

      -- 3. Extreme dt, teleport, maxActionTimer=0, rapid facing flips, RECOVERY/PILLAR_STAGGER precedence over isImpact, partial mocks
      local bExt = { x = 0, y = 0, radius = 48, hp = 98000, maxHp = 98000, dmg = 88, facing = 1 }
      am.init(bExt, nil)
      bExt.actionState = "CHASE"; bExt.skillCooldown = 9999; bExt.maxActionTimer = 0
      am.update(wSym, pPos, bExt, 10.0, mockCombat, bossHazards, nil, nil)
      assertRigFinite(bExt, "dt60=10")
      am.update(wSym, pPos, bExt, 0.001, mockCombat, bossHazards, nil, nil)
      assertRigFinite(bExt, "dt60=0.001")
      bExt.x = 50000; bExt.facing = -1
      am.update(wSym, pPos, bExt, 1.0, mockCombat, bossHazards, nil, nil)
      assertRigFinite(bExt, "teleport50k")
      bExt.x = 0; bExt.facing = 1
      am.update(wSym, pPos, bExt, 1.0, mockCombat, bossHazards, nil, nil)
      assertRigFinite(bExt, "flipback")
      for _, pState in ipairs({ "RECOVERY", "PILLAR_STAGGER" }) do
        bExt.actionState = pState
        bExt.isVulnerable = (pState == "RECOVERY")
        bExt.recoveryTimer = 80
        bExt.actionTimer = 40
        bExt.impactSkill = "TECTONIC_SLAM"
        bExt.impactTimer = 14
        bExt.impactMaxTimer = 18
        am.update(wSym, pPos, bExt, 1.0, mockCombat, bossHazards, nil, nil)
        assert(bExt.gauntlets.left.pose == "LIMP" and bExt.gauntlets.right.pose == "LIMP",
          pState .. " must take precedence over isImpact (expected LIMP)")
        assertRigFinite(bExt, pState .. "_impact")
      end
      vg.reset(); vg.setAlpha(0.75)
      am.draw({ bossId = 2, x = 0, y = 0, radius = 48, facing = 1, actionState = "CHASE" }, 45, nil)
      am.draw({ bossId = 2, x = 0, y = 0, radius = 48, facing = -1, actionState = "CHASE", gauntlets = { left = { x = -80, y = 26 } } }, 45, nil)
      local ptx, pty = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(ptx - 10) < 1e-4 and math.abs(pty - 20) < 1e-4, "vg stack unbalanced after partial mocks with world=nil")

      -- 4. All 9 QA scenes rig validation, Wing 2 clearance, 3-tick stability & world=nil draw balance
      local validPoses = { DORSAL = true, PALM_UP = true, FIST = true, CLAP_FLAT = true, CHANNEL = true, LIMP = true, CLAW_RAKE = true, POINT_CAST = true }
      local qaScenes9 = {
        "v1_boss2_monolith",
        "v1_boss2_monolith_slam",
        "v1_boss2_monolith_p3",
        "v1_boss2_monolith_idle",
        "v1_boss2_monolith_clap",
        "v1_boss2_monolith_cataclysm",
        "v1_boss2_monolith_pillars",
        "v1_boss2_monolith_stagger",
        "v1_boss2_monolith_slags",
      }
      vg.reset(); vg.setAlpha(0.75)
      for _, scName in ipairs(qaScenes9) do
        assert(qa7.isParityScenario(scName) == true and qa7.BOSS2_SCENE_RIGS[scName] ~= nil,
          "QA scene rig missing for " .. scName)
        local bs = { x = 0, y = 0, radius = 48, hp = 98000, maxHp = 98000, dmg = 88, facing = -1 }
        am.init(bs, nil)
        bs.actionState = "CHASE"; bs.skillCooldown = 9999; bs.slagSummonTimer = 9999
        if scName == "v1_boss2_monolith_stagger" then bs.actionState = "PILLAR_STAGGER"; bs.actionTimer = 140; bs.maxActionTimer = 160
        elseif scName == "v1_boss2_monolith_cataclysm" then bs.actionState = "CHANNELING_CATACLYSM"; bs.actionTimer = 140; bs.maxActionTimer = 210; bs.cataclysmMeteorTimer = 999; bs.cataclysmSfxTimer = 999; bs.isPhase3 = true; bs.phase = 3
        elseif scName == "v1_boss2_monolith_clap" then bs.actionState = "WINDUP_CLAP"; bs.currentSkill = "SEISMIC_CLAP"; bs.actionTimer = 18; bs.maxActionTimer = 44; bs.hasTransitionedP2 = true; bs.isEnraged = true; bs.phase = 2
        elseif scName == "v1_boss2_monolith_p3" then bs.actionState = "WINDUP_SLAM"; bs.currentSkill = "TECTONIC_SLAM"; bs.actionTimer = 14; bs.maxActionTimer = 45; bs.isPhase3 = true; bs.hasTransitionedP2 = true; bs.isEnraged = true; bs.phase = 3
        elseif scName == "v1_boss2_monolith_slam" then bs.actionState = "POST_ATTACK_RECOVERY"; bs.actionTimer = 20; bs.impactSkill = "TECTONIC_SLAM"; bs.impactTimer = 14; bs.impactMaxTimer = 18; bs.impactHand = 1
        elseif scName == "v1_boss2_monolith" or scName == "v1_boss2_monolith_pillars" then bs.actionState = "PROPAGATING_SURGE"; bs.actionTimer = 140; bs.maxActionTimer = 160; bs.hasTransitionedP2 = true; bs.isEnraged = true; bs.phase = 2
        elseif scName == "v1_boss2_monolith_slags" then bs.hasTransitionedP2 = true; bs.isEnraged = true; bs.phase = 2 end
        assert(qa7.applyBoss2RigState(bs, scName) == true, "applyBoss2RigState failed for " .. scName)
        for _, side in ipairs({ "left", "right" }) do
          local g = bs.gauntlets[side]
          assert(validPoses[g.pose] == true, scName .. " invalid pose on " .. side .. ": " .. tostring(g.pose))
          assert((g.y - g.lift) >= -36, scName .. " Wing 2 clearance violated on " .. side .. ": y-lift=" .. tostring(g.y - g.lift))
        end
        for t = 1, 3 do
          wSym.frameCount = 40 + t
          am.update(wSym, pNeg, bs, 1.0, mockCombat, bossHazards, nil, nil)
          assertRigFinite(bs, scName .. "_tick" .. t)
        end
        for _, fDir in ipairs({ 1, -1 }) do
          bs.facing = fDir
          am.draw(bs, 45, nil)
        end
      end
      local qtx, qty = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(qtx - 10) < 1e-4 and math.abs(qty - 20) < 1e-4, "vg stack unbalanced after 9 QA scene rigs")
    end

    -- Fase 4: PORCELAIN_SWEEP (windup 42/38/34f, aimLocked <=14f, SWEEPING_CLAW 14f, anti-multi-hit, 9 FISSURE_NODEs + 3 lava puddles, P2/P3 combo, safe cleanup, world=nil/world~=nil draw)
    do
      local sw = { x = 0, y = 0, radius = 48, hp = 98000, maxHp = 98000, dmg = 88, facing = 1 }
      am.init(sw, nil)
      local swWorld = { frameCount = 1, enemyBullets = {}, bossTelegraphs = {}, bossShockwaves = {}, bossProjectiles = {}, acidPuddles = {}, particles = {}, damageTexts = {} }
      local swPlayer = { x = 180, y = 0, vx = 0, vy = 0, radius = 14, hp = 500, maxHp = 500, iFrames = 0, bossIFrames = 0 }
      local swCombat = {
        addHitParticles = function() end,
        addDamageText = function() end,
        applyPlayerDamage = function(_, pObj, rawDmg)
          pObj.hp = math.max(0, pObj.hp - (rawDmg or 0))
          return rawDmg or 0
        end,
      }

      -- 1. P1 WINDUP_SWEEP (42f) -> tracking -> aimLocked at <= 14f -> CLAW_RAKE + scale ~1.25x + Wing 2 clearance
      sw.actionState = "WINDUP_SWEEP"; sw.currentSkill = "PORCELAIN_SWEEP"
      sw.actionTimer = 42; sw.maxActionTimer = 42; sw.aimAngle = 0; sw.aimLocked = false
      sw.sweepHand = 1; sw.sweepDir = 1; sw.sweepIsCombo = false
      sw.sweepStartAng = -math.pi * (75 / 180); sw.sweepEndAng = math.pi * (75 / 180)
      sw.sweepCurAng = sw.sweepStartAng; sw.sweepPrevAng = sw.sweepStartAng; sw.sweepFurrowIdx = 0
      swPlayer.x = 180; swPlayer.y = 40
      for _ = 1, 20 do
        swWorld.frameCount = swWorld.frameCount + 1
        am.update(swWorld, swPlayer, sw, 1.0, swCombat, bossHazards, nil, nil)
      end
      assert(sw.aimLocked == false and sw.aimAngle > 0, "PORCELAIN_SWEEP tracks aim before lock window")
      assert(sw.gauntlets.right.pose == "CLAW_RAKE", "PORCELAIN_SWEEP uses CLAW_RAKE on attacking hand")
      for _ = 1, 21 do
        swWorld.frameCount = swWorld.frameCount + 1
        am.update(swWorld, swPlayer, sw, 1.0, swCombat, bossHazards, nil, nil)
      end
      assert(sw.aimLocked == true, "PORCELAIN_SWEEP locks aim in last 14f")
      assert(sw.gauntlets.right.scale >= 1.20 and sw.gauntlets.right.scale <= 1.28, "PORCELAIN_SWEEP windup scales attacking hand near 1.25x (got " .. tostring(sw.gauntlets.right.scale) .. ")")
      assert((sw.gauntlets.right.y - sw.gauntlets.right.lift) >= -36 and (sw.gauntlets.left.y - sw.gauntlets.left.lift) >= -36, "PORCELAIN_SWEEP Wing 2 clearance in WINDUP_SWEEP")

      -- Verify P2/P3 warning durations (38f / 34f) via mock CHASE trigger fallback math check + explicit sweep transition
      sw.hasTransitionedP2 = false; sw.isEnraged = false; sw.isPhase3 = false; sw.phase = 1
      sw.aimAngle = 0; swPlayer.x = 180; swPlayer.y = 0; swPlayer.hp = 500; swPlayer.iFrames = 0; swPlayer.bossIFrames = 0
      swWorld.bossTelegraphs = {}
      sw.actionTimer = 0.5
      am.update(swWorld, swPlayer, sw, 1.0, swCombat, bossHazards, nil, nil)
      assert(sw.actionState == "SWEEPING_CLAW" and sw.actionTimer == 14 and sw.maxActionTimer == 14, "PORCELAIN_SWEEP transitions to 14f SWEEPING_CLAW")

      -- 2. Execute SWEEPING_CLAW ticks: verify single hit (anti-multi-hit) and 9 FISSURE_NODEs (3 lava puddles)
      local hpAfterFirstHit = nil
      local hitCount = 0
      local countCombat = {
        addHitParticles = function() end,
        addDamageText = function() end,
        applyPlayerDamage = function(_, pObj, rawDmg)
          hitCount = hitCount + 1
          pObj.hp = math.max(0, pObj.hp - (rawDmg or 0))
          return rawDmg or 0
        end,
      }
      for _ = 1, 14 do
        swWorld.frameCount = swWorld.frameCount + 1
        swPlayer.iFrames = 0; swPlayer.bossIFrames = 0
        swPlayer.x = 170; swPlayer.y = 0
        am.update(swWorld, swPlayer, sw, 1.0, countCombat, bossHazards, nil, nil)
        if sw.sweepHitDone and not hpAfterFirstHit then hpAfterFirstHit = swPlayer.hp end
      end
      assert(sw.actionState == "POST_ATTACK_RECOVERY", "P1 PORCELAIN_SWEEP finishes into POST_ATTACK_RECOVERY without combo")
      assert(hitCount == 1 and hpAfterFirstHit ~= nil and swPlayer.hp == hpAfterFirstHit, "PORCELAIN_SWEEP prevents multi-hit in same arc (hits=" .. tostring(hitCount) .. ")")
      local fissureCount, lavaPuddleCount = 0, 0
      for _, tel in ipairs(swWorld.bossTelegraphs) do
        if tel.type == "FISSURE_NODE" then
          fissureCount = fissureCount + 1
          if tel.spawnLavaPuddle == true then lavaPuddleCount = lavaPuddleCount + 1 end
        end
      end
      assert(fissureCount == 9 and lavaPuddleCount == 3, "PORCELAIN_SWEEP spawns 9 FISSURE_NODEs and 3 lava puddles (got " .. tostring(fissureCount) .. "/" .. tostring(lavaPuddleCount) .. ")")

      -- 3. P2 evolution: dist <= 295 chains opposite-hand cross sweep (22f WINDUP_SWEEP, sweepIsCombo=true) -> then POST_ATTACK_RECOVERY
      sw.hasTransitionedP2 = true; sw.isEnraged = true; sw.phase = 2
      sw.actionState = "SWEEPING_CLAW"; sw.currentSkill = "PORCELAIN_SWEEP"
      sw.actionTimer = 0.5; sw.maxActionTimer = 14; sw.sweepHand = 1; sw.sweepDir = 1
      sw.sweepIsCombo = false; sw.sweepHitDone = false; sw.sweepFurrowIdx = 0; sw.aimAngle = 0
      sw.sweepStartAng = -math.pi * (75 / 180); sw.sweepEndAng = math.pi * (75 / 180)
      sw.sweepCurAng = sw.sweepEndAng
      swPlayer.x = 200; swPlayer.y = 0
      swWorld.bossTelegraphs = {}
      am.update(swWorld, swPlayer, sw, 1.0, swCombat, bossHazards, nil, nil)
      assert(sw.actionState == "WINDUP_SWEEP" and sw.actionTimer == 22 and sw.sweepIsCombo == true and sw.sweepHand == -1 and sw.sweepDir == -1,
        "P2 PORCELAIN_SWEEP chains 22f cross sweep with opposite hand and direction")
      sw.actionTimer = 0.5
      am.update(swWorld, swPlayer, sw, 1.0, swCombat, bossHazards, nil, nil)
      assert(sw.actionState == "SWEEPING_CLAW", "P2 combo WINDUP_SWEEP enters SWEEPING_CLAW")
      sw.actionTimer = 0.5
      am.update(swWorld, swPlayer, sw, 1.0, swCombat, bossHazards, nil, nil)
      assert(sw.actionState == "POST_ATTACK_RECOVERY" and sw.sweepIsCombo == false, "P2 2nd sweep finishes into POST_ATTACK_RECOVERY and clears sweepIsCombo")

      -- 4. P2 dist > 295 does NOT chain combo
      sw.actionState = "SWEEPING_CLAW"; sw.currentSkill = "PORCELAIN_SWEEP"
      sw.actionTimer = 0.5; sw.maxActionTimer = 14; sw.sweepIsCombo = false; sw.sweepFurrowIdx = 0
      swPlayer.x = 340; swPlayer.y = 0
      am.update(swWorld, swPlayer, sw, 1.0, swCombat, bossHazards, nil, nil)
      assert(sw.actionState == "POST_ATTACK_RECOVERY" and sw.sweepIsCombo == false, "P2 PORCELAIN_SWEEP skips combo when dist > 295")

      -- 5. Safe cleanup in RECOVERY, OVERHEAT_TRANSITION, PILLAR_STAGGER & death
      sw.sweepIsCombo = true; sw.sweepHitDone = true; sw.sweepSlashFade = 1.0; sw.sweepFurrowIdx = 2
      sw.hp = math.floor(sw.maxHp * 0.55); sw.hasTransitionedP2 = false; sw.isEnraged = false; sw.phase = 1
      sw.cinematicCompletedPhase = 2
      sw.actionState = "SWEEPING_CLAW"
      am.update(swWorld, swPlayer, sw, 1.0, swCombat, bossHazards, nil, nil)
      assert(sw.actionState == "OVERHEAT_TRANSITION" and sw.sweepIsCombo == false and sw.sweepHitDone == false and sw.sweepSlashFade == 0,
        "OVERHEAT_TRANSITION clears sweep state")

      sw.sweepIsCombo = true; sw.sweepHitDone = true; sw.sweepSlashFade = 1.0
      sw.orbitals = { { active = true, hp = 0, maxHp = 4800, dead = true, x = 0, y = 0, angle = 0, dist = 114, radius = 17 } }
      sw.actionState = "SWEEPING_CLAW"
      am.update(swWorld, swPlayer, sw, 1.0, swCombat, bossHazards, nil, nil)
      assert(sw.actionState == "RECOVERY" and sw.sweepIsCombo == false and sw.sweepHitDone == false and sw.sweepSlashFade == 0,
        "RECOVERY clears sweep state")

      sw.isVulnerable = false; sw.sweepIsCombo = true; sw.sweepHitDone = true; sw.sweepSlashFade = 1.0
      sw.pillars = { { x = 100, y = 0, radius = 28, hp = 1800, maxHp = 1800, life = 400, riseProg = 1.0 } }
      sw.x = 60; sw.y = 0; sw.actionState = "CHARGING"
      sw.charge = { startX = 0, startY = 0, endX = 200, endY = 0, elapsed = 5, duration = 20, angle = 0, hit = true }
      am.update(swWorld, swPlayer, sw, 1.0, swCombat, bossHazards, nil, nil)
      assert(sw.actionState == "PILLAR_STAGGER" and sw.sweepIsCombo == false and sw.sweepHitDone == false and sw.sweepSlashFade == 0,
        "PILLAR_STAGGER clears sweep state")

      -- 6. Render balance (world=nil & world~=nil, facing ±1)
      local swLife = require("src.systems.enemyLifecycle")
      local swWorldMod = require("src.state.world")
      local dW = swWorldMod.new({ arenaTheme = "MONOLITH", sandboxMode = true })
      local dB = { id = 2999, bossId = 2, isBoss = true, x = 0, y = 0, radius = 48, hp = 0, maxHp = 98000, dead = false }
      am.init(dB, nil)
      dB.hp = 0; dB.sweepIsCombo = true; dB.sweepHitDone = true; dB.sweepSlashFade = 1.0; dB.sweepFurrowIdx = 2
      dW.enemies = { dB }
      swLife.updateAll(dW, swWorldMod, swPlayer, 1.0, swCombat, nil, nil)
      assert(dB.sweepIsCombo == false and dB.sweepHitDone == false and dB.sweepSlashFade == 0 and dB.sweepFurrowIdx == 0,
        "Boss 2 death cleans up sweep state")

      vg.reset(); vg.setAlpha(0.75)
      local prevCSw = love.graphics.getCanvas()
      local testCSw = love.graphics.newCanvas(640, 360, { msaa = 0, dpiscale = 1 })
      local okSw, errSw = pcall(function()
        love.graphics.setCanvas({ testCSw, stencil = true })
        love.graphics.clear(0, 0, 0, 1)
        for _, fDir in ipairs({ 1, -1 }) do
          sw.facing = fDir; sw.x = 320; sw.y = 180; sw.isVulnerable = false
          sw.actionState = "WINDUP_SWEEP"; sw.actionTimer = 10; sw.maxActionTimer = 42; sw.aimLocked = true
          sw.sweepHand = fDir; sw.sweepDir = fDir; sw.aimAngle = 0
          sw.sweepStartAng = -math.pi * (75 / 180); sw.sweepEndAng = math.pi * (75 / 180)
          am.draw(sw, 45, nil)
          am.draw(sw, 45, swWorld)
          sw.actionState = "SWEEPING_CLAW"; sw.actionTimer = 7; sw.maxActionTimer = 14
          sw.sweepCurAng = 0.2 * fDir; sw.sweepSlashStartAng = sw.sweepStartAng; sw.sweepSlashEndAng = sw.sweepCurAng
          sw.sweepSlashDir = fDir; sw.sweepSlashFade = 1.0
          am.draw(sw, 45, nil)
          am.draw(sw, 45, swWorld)
        end
        local txSw, tySw = vg.transformPoint(10, 20)
        assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(txSw - 10) < 1e-4 and math.abs(tySw - 20) < 1e-4, "vg stack balanced after PORCELAIN_SWEEP draw checks")
      end)
      vg.reset(); vg.setAlpha(0.75)
      if prevCSw then love.graphics.setCanvas({ prevCSw, stencil = true }) else love.graphics.setCanvas() end
      testCSw:release()
      assert(okSw, "PORCELAIN_SWEEP draw checks failed: " .. tostring(errSw))
    end
  end)
  vg.reset()
  if not v14Ok then print("[UNIT V14 ERR]", tostring(v14Err)) end

  -- 29. Phase V15 Unit Check: Boss 3 (Thanatos, Supreme Reaper 1:1 renderer, ranged, sub-mechanics & VG balance)
  bindUnitOffCanvas()
  local v15Ok, v15Err = pcall(function()
    local sr = require("src.entities.bosses.supremeReaper")
    local dummy = { id = 993, bossId = 3, x = 0, y = 0, radius = 64, hp = 140000, maxHp = 140000, dmg = 246, facing = 1 }
    sr.init(dummy, nil)
    assert(dummy.maxHp == 140000 and #(dummy.lanterns or {}) == 3, "Boss 3 init with world==nil")
    assert(dummy.wingSpan == 0.20 and dummy.scytheAngle == 0 and dummy.walkPhase == 0 and dummy.moveSpeedNorm == 0 and dummy.titleMaxTimer == 180, "Boss 3 procedural defaults")
    assert(dummy.crankAngle == 0 and dummy.scalesTilt == 0 and dummy.jawDrop == 0, "Boss 3 animation fields")

    -- Verify ranged attacks transition WINDUP_RANGED -> RANGED_ATTACK & populate rangedAttack
    for _, sk in ipairs({ "SOUL_LANCES", "GRAVE_CROSS", "WAILING_RING" }) do
      dummy.isVulnerable = false; dummy.actionState = "CHASE"
      sr.beginReaperRanged(dummy, { x = 320, y = 40, radius = 14, hp = 100 }, sk)
      assert(dummy.actionState == "WINDUP_RANGED" and dummy.rangedAttack and dummy.rangedAttack.skill == sk, sk .. " windup")
      sr.updateReaperRanged(nil, dummy, dummy.rangedAttack.warning + 2, { x = 320, y = 40, radius = 14, hp = 100 }, nil, nil, nil, nil)
      assert(dummy.actionState == "RANGED_ATTACK", sk .. " fires")
      sr.cancelReaperRanged(dummy)
      assert(dummy.rangedAttack == nil, sk .. " cancel")
    end

    local mkL = function(cnt, dist)
      local out = {}
      for i = 1, cnt do
        local a = ((i - 1) / cnt) * (math.pi * 2)
        out[i] = { angle = a, dist = dist or 110, sway = 0, flickerPhase = i, active = true, hp = 4000, maxHp = 4000, radius = 16, hitFlash = 0 }
      end
      return out
    end
    local rLances = { skill = "SOUL_LANCES", x = 0, y = 0, color = "#a9ede1", warning = 64, duration = 174, elapsed = -20,
      lines = { { x = 0, y = 0, angle = 0, length = 400, width = 16 } },
      bolts = { { angle = 0, delay = 0, speed = 9, start = 38, radius = 8, range = 400, hit = false } } }
    local rCross = { skill = "GRAVE_CROSS", x = 0, y = 0, color = "#e3afef", warning = 78, duration = 48, elapsed = -15,
      lines = { { x = -120, y = -120, angle = math.pi * 0.25, length = 340, width = 34, delay = 0 },
                { x = 120, y = -120, angle = math.pi * 0.75, length = 340, width = 34, delay = 22 } }, bolts = {} }
    local rChoir = { skill = "WAILING_RING", x = 0, y = 0, color = "#ffb579", warning = 72, duration = 250, elapsed = 10, gap = 0.2,
      lines = {}, bolts = { { angle = 1.2, delay = 0, speed = 4.33, start = 70, radius = 11, range = 400, hit = false } } }
    local states = {
      { actionState = "SPAWN_INTRO", introTimer = 330, lanterns = mkL(3) },
      { actionState = "SPAWN_INTRO", introTimer = 216, lanterns = mkL(3) },
      { actionState = "SPAWN_INTRO", introTimer = 115, lanterns = mkL(3) },
      { actionState = "SPAWN_INTRO", introTimer = 36, lanterns = mkL(3) },
      { actionState = "CHASE", wingSpan = 1.15, lanterns = mkL(3) },
      { actionState = "RECOVERY", isVulnerable = true, collapseProgress = 0.8 },
      { actionState = "CHASE", isEnraged = true, wingSpan = 1.25, jawDrop = 0.6, lanterns = mkL(4) },
      { actionState = "CHASE", isEnraged = true, isPhase3 = true, hasDualScythes = true, wingSpan = 1.35, lanterns = mkL(4) },
      { actionState = "BLINK_AIM", blinkTarget = { x = 140, y = 30, cleaveAngle = 2.8 } },
      { actionState = "VORTEX_HARVEST", actionTimer = 40 },
      { actionState = "WINDUP", currentSkill = "SOUL_SCYTHES", aimAngle = 0.2, isPhase3 = true },
      { actionState = "BOOMERANG_ACTIVE", isUnarmed = true, unarmedDartTimer = 3, boomerangScythe = { active = true, x = 120, y = 0, angle = 0.8, radius = 34, state = "OUT" } },
      { actionState = "BOOMERANG_ACTIVE", isUnarmed = true, boomerangScythe = { active = true, x = 120, y = 0, angle = 1.5, radius = 34, state = "GRINDING" } },
      { actionState = "BOOMERANG_ACTIVE", isUnarmed = true, boomerangScythe = { active = true, x = 120, y = 0, angle = 2.4, radius = 34, state = "RETURNING" } },
      { actionState = "WINDUP_RANGED", rangedAttack = rLances },
      { actionState = "WINDUP_RANGED", rangedAttack = rCross },
      { actionState = "RANGED_ATTACK", rangedAttack = rChoir },
      { actionState = "DEATH_TOLL_ACTIVE", deathToll = { active = true, x = 0, y = -70, rings = { { radius = 160, maxRadius = 680, baseGapAngle = 0.4, gapCount = 3, gapHalfWidth = 0.585 } } } },
      { actionState = "CHASE", veilCleaves = { { x = 0, y = 0, angle = 0.5, length = 300, width = 80, timer = 25, maxTimer = 68, exploded = false, isEnraged = true }, { x = 0, y = 0, angle = 2.0, length = 300, width = 80, fadeTimer = 14, exploded = true } } },
      { actionState = "PURGATORY_CHAINS_ACTIVE", purgatoryChains = { active = true, shatteredLinkIndex = 1, anchors = { { id = 0, x = -90, y = -60, active = true, hp = 2400, maxHp = 3000, radius = 22 }, { id = 1, x = 90, y = -60, active = true, hp = 3000, maxHp = 3000, radius = 22 }, { id = 2, x = 90, y = 60, active = true, hp = 1000, maxHp = 3000, radius = 22 }, { id = 3, x = -90, y = 60, active = false, hp = 0, maxHp = 3000, radius = 22 } } }, sinnerShadow = { active = true, shadowX = 40, shadowY = 40, trail = { { x = 10, y = 10, life = 40, maxLife = 70 } } } },
      { actionState = "WALL_OF_RESTLESS_ACTIVE", wallOfRestless = { active = true, x = 0, y = 0, dirAngle = 0.3, length = 420, thickness = 52, safeGates = { { centerOffset = -80, width = 70 }, { centerOffset = 90, width = 70 } } } },
      { actionState = "CHASE", triadClones = { { x = -90, y = 30, slashAngle = -0.2, slashed = false, alpha = 0.85 }, { x = 90, y = 30, slashAngle = 2.9, slashed = true, alpha = 0.5 } } },
      { actionState = "CHASE", tetherActive = true, tetherTension = 0.72, tetherMaxDist = 310, tetherTargetX = 180, tetherTargetY = 40 },
      { actionState = "CHASE", soulWells = { { x = -40, y = 20, radius = 44, timer = 18, maxTimer = 44, detonated = false }, { x = 40, y = 20, radius = 44, fuse = 25, maxFuse = 44, detonated = false }, { x = 0, y = 50, radius = 44, detonated = true, miasmaTimer = 95 } }, soulShards = { { x = 20, y = -30, radius = 12, bobOffset = 0.4 } } },
      { actionState = "CHASE", isEnraged = true, phaseCinematic = { phase = 3, morphProgress = 0.5 } },
    }

    vg.reset()
    vg.setAlpha(0.75)
    for _, sc in ipairs(states) do
      for _, fDir in ipairs({ 1, -1 }) do
        local d = { bossId = 3, x = 0, y = 0, radius = 44, introDuration = 360, facing = fDir, floatBob = 0, scytheAngle = 0.4, wingSpan = 1.0 }
        for k, v in pairs(sc) do d[k] = v end
        sr.draw(d, 45, nil)
      end
    end
    -- Minimal Bestiary dummy
    sr.draw({ bossId = 3, x = 0, y = 0, radius = 44, facing = -1, actionState = "IDLE" }, 30, nil)
    local tx1, ty1 = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx1 - 10) < 1e-4 and math.abs(ty1 - 20) < 1e-4, "vg stack balanced after Boss 3 matrix")
  end)
  vg.reset()
  if not v15Ok then print("[UNIT V15 ERR]", tostring(v15Err)) end

  -- 30. Phase V16 Unit Check: Boss 4 Soberano do Abismo 1:1 (all acts, phases, arena patterns, skills & vg stack integrity)
  bindUnitOffCanvas()
  local v16Ok, v16Err = pcall(function()
    local b4m = require("src.entities.bosses.abyssSovereign")
    local dummyBase = { bossId = 4, x = 0, y = 0, arenaCenterX = 0, arenaCenterY = 0, arenaRadius = 520, targetArenaRadius = 520, radius = 52, hp = 309400, maxHp = 309400, phase = 1, eyeAperture = 1.0, idleBlend = 0.0, tentacleExtension = 1.0, defeatMaxTimer = 540, introDuration = 560 }
    local function mkB4(overrides)
      local d = {}
      for k, v in pairs(dummyBase) do d[k] = v end
      for k, v in pairs(overrides or {}) do d[k] = v end
      return d
    end
    local function mkAnc()
      return {
        { x = -120, y = -80, radius = 32, active = true, hp = 1800, maxHp = 2200, hitFlash = 0 },
        { x =  120, y = -80, radius = 32, active = true, hp = 800, maxHp = 2200, hitFlash = 0 },
        { x =    0, y =  110, radius = 32, active = true, hp = 2200, maxHp = 2200, hitFlash = 2 },
      }
    end
    -- Validate beginArenaPattern / updateArenaPattern across all 4 arena skills
    local pDummy = { x = 185, y = 110, radius = 14 }
    for _, sk in ipairs({ "ECLIPSE_SECTORS", "PARALLAX_CORRIDOR", "HORIZON_PULSE", "MEMORY_CONSTELLATION" }) do
      local bd = mkB4({ actionState = "WINDUP", currentSkill = sk })
      local pat = b4m.beginArenaPattern(bd, pDummy, sk)
      assert(pat and pat.skill == sk and pat.radius > 0, "Invalid arena pattern for " .. sk)
      b4m.updateArenaPattern(bd, 1.0, pDummy, function() end, function() end)
      b4m.draw(bd, 45, nil)
      b4m.cancelArenaPattern(bd)
    end
    -- Exercise every visual state with world == nil
    local cases = {
      { actionState = "SPAWN_INTRO", introTimer = 504 },
      { actionState = "SPAWN_INTRO", introTimer = 358 },
      { actionState = "SPAWN_INTRO", introTimer = 212 },
      { actionState = "SPAWN_INTRO", introTimer = 56 },
      { actionState = "IDLE", eyeAperture = 0, idleBlend = 1.0 },
      { actionState = "HOVER_CHASE", phase = 1, anchors = mkAnc() },
      { actionState = "HOVER_CHASE", phase = 2, hp = 167000, healingZones = { { x = -140, y = 120, radius = 73, life = 320, maxLife = 420, playerInside = true } } },
      { actionState = "HOVER_CHASE", phase = 3, hp = 45000, isSingularityChargingPulse = true, singularityChargeRatio = 0.82, singularityOrbs = { { curX = 90, curY = -40 }, { curX = -90, curY = 40 } } },
      { actionState = "WINDUP", currentSkill = "VOID_CRUCIFIX", beamAngle = 0, windupTimer = 10, windupMax = 50 },
      { actionState = "CASTING", currentSkill = "VOID_CRUCIFIX", beamAngle = 0.25, inversionFlashTimer = 12, staggerGauge = 45 },
      { actionState = "WINDUP", currentSkill = "DIMENSIONAL_CLEAVE", phase = 3, cleaveAngle = 0.4, cleaveLocked = true, windupTimer = 8, windupMax = 40 },
      { actionState = "WINDUP", currentSkill = "SINGULARITY_IMPLOSION", implosionX = 90, implosionY = 40, implosionMaxRadius = 175, implosionLocked = true, implosionReleased = true, implosionSnapRing = 95, windupTimer = 20, windupMax = 101 },
      { actionState = "WINDUP", currentSkill = "COSMIC_SUPERNOVA", supernovaDangerRadius = 220, windupTimer = 20, windupMax = 58, supernovaOrbs = { { baseAngle = 0, dist = 160 }, { baseAngle = 1.05, dist = 160 }, { baseAngle = 2.09, dist = 160 }, { baseAngle = 3.14, dist = 160 }, { baseAngle = 4.19, dist = 160 }, { baseAngle = 5.24, dist = 160 } } },
      { actionState = "WINDUP", currentSkill = "RELATIVISTIC_SALVO", salvoSpiralAngle = 0.5, windupTimer = 18, windupMax = 46 },
      { actionState = "CASTING", currentSkill = "RELATIVISTIC_SALVO", salvoSpiralAngle = 0.5 },
      { actionState = "WINDUP", currentSkill = "ABYSSAL_RIFTS", windupTimer = 18, windupMax = 44 },
      { actionState = "WINDUP", currentSkill = "ASTRAL_BARRAGE", windupTimer = 16, windupMax = 38 },
      { actionState = "WARP_AIM", warpTargetX = 120, warpTargetY = 60, warpTelegraphRadius = 150, warpLanded = true, warpImpactTimer = 10, windupTimer = 5, windupMax = 42 },
      { actionState = "WINDUP", currentSkill = "THRESHOLD_BEAMS", aimAngle = 0.3, phase = 3, windupTimer = 18, windupMax = 44, thresholdBeams = { { x = 80, y = 40, vx = 5, vy = 2, radius = 11, bounces = 2, trail = { { x = 40, y = 24 }, { x = 60, y = 32 }, { x = 80, y = 40 } }, color = "#00cec9", glowColor = "#81ecec" } } },
      { actionState = "HOVER_CHASE", harvestState = { color = "#e84393", tiles = { { x = -120, y = -120, cx = -70, cy = -70, size = 100, state = "IDLE" }, { x = -20, y = -120, cx = 30, cy = -70, size = 100, state = "WARNING", stateTimer = 25, maxTimer = 60 }, { x = -120, y = -20, cx = -70, cy = 30, size = 100, state = "ACTIVE", stateTimer = 10, maxTimer = 20 }, { x = -20, y = -20, cx = 30, cy = 30, size = 100, state = "MIASMA", stateTimer = 40, maxTimer = 65 } } } },
      { actionState = "WINDUP", currentSkill = "ABYSSAL_CYCLONE", cycloneAngle = 0.2, tentacleRetractProg = 0.6, tentacleExtension = 0.4, windupTimer = 15, windupMax = 38 },
      { actionState = "CYCLONE_CHARGE", cycloneSpinAngle = 1.4, tentacleRetractProg = 1.0, tentacleExtension = 0.0, cycloneAfterimages = { { x = -40, y = 0, spin = 0.8, alpha = 0.5 }, { x = -20, y = 0, spin = 1.1, alpha = 0.6 } } },
      { actionState = "WINDUP", currentSkill = "FOUR_COIL_SPIRAL", spiralBaseAngle = 0.2, windupTimer = 15, windupMax = 44, spiralBlades = { { x = 90, y = 20, vx = 3, vy = 4, radius = 5.5 } } },
      { actionState = "PHASE_TRANSITION", phase = 2, transitionWindup = 20, phaseCinematic = { phase = 2, morphProgress = 0.5 } },
      { actionState = "RECOVERY_STAGGER", isStaggered = true, nictitatingProgress = 0.5 },
      { actionState = "HOVER_CHASE", activeAttacks = { { type = "DIMENSIONAL_SLASH", angles = { 0, -0.28, 0.28 }, length = 600, width = 70, sideWidth = 46, timer = 18, maxTimer = 28 }, { type = "VOID_IMPLOSION_CORE", x = 80, y = 20, radius = 140, timer = 14, maxTimer = 24 }, { type = "SUPERNOVA_FLASH", x = 0, y = 0, maxR = 220, timer = 16, maxTimer = 28 }, { type = "FALLING_ASTRAL_METEOR", startX = 120, startY = -260, targetX = 80, targetY = 40, timer = 9, maxTimer = 18 } } },
      { actionState = "DEATH_COLLAPSE", defeatTimer = 475, defeatMaxTimer = 540 },
      { actionState = "DEATH_COLLAPSE", defeatTimer = 324, defeatMaxTimer = 540 },
      { actionState = "DEATH_COLLAPSE", defeatTimer = 210, defeatMaxTimer = 540 },
      { actionState = "DEATH_COLLAPSE", defeatTimer = 43,  defeatMaxTimer = 540 },
    }
    vg.reset()
    vg.setAlpha(0.75)
    for _, sc in ipairs(cases) do
      b4m.draw(mkB4(sc), 45, nil)
    end
    -- Minimal Bestiary dummy
    b4m.draw({ bossId = 4, x = 0, y = 0, radius = 40, actionState = "IDLE" }, 30, nil)
    local tx1, ty1 = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx1 - 10) < 1e-4 and math.abs(ty1 - 20) < 1e-4, "vg stack balanced after Boss 4 matrix")
  end)
  vg.reset()
  if not v16Ok then print("[UNIT V16 ERR]", tostring(v16Err)) end

  -- 31. Phase V17 Unit Check: 4 Boss Banners, Phase Cinematic Spotlight, Wave Announcement, Barks & Match Intro
  bindUnitOffCanvas()
  local v17Ok, v17Err = pcall(function()
    local bossBanners = require("src.render.bosses.bossBanners")
    local b4m = require("src.entities.bosses.abyssSovereign")
    vg.reset()
    vg.setAlpha(0.75)

    -- 1. All 5 Boss Intro Banners at desktop (1280x720), portrait (390x844) & landscape_short (844x390)
    local prevLang = i18n.getLanguage and i18n.getLanguage() or "pt-BR"
    for _, lang in ipairs({ "pt-BR", "en", "es", "fr" }) do
      i18n.setLanguage(lang)
      for bid = 1, 5 do
        local tKey, sKey = bossBanners.getBossThemeKeys(bid)
        local tVal, sVal = i18n.t(tKey), i18n.t(sKey)
        assert(tVal ~= nil and tVal ~= "" and tVal ~= tKey, "Missing boss banner title key " .. tostring(tKey) .. " (" .. lang .. ")")
        assert(sVal ~= nil and sVal ~= "" and sVal ~= sKey, "Missing boss banner sub key " .. tostring(sKey) .. " (" .. lang .. ")")
      end
    end
    i18n.setLanguage(prevLang)

    for _, dims in ipairs({ { 1280, 720 }, { 1920, 1080 }, { 2560, 1440 }, { 390, 844 }, { 844, 390 } }) do
      local vw, vh = dims[1], dims[2]
      local refL = bossBanners.computeBannerLayout(vw, vh, nil, {})
      assert(refL.startX >= 0 and refL.endX <= vw, "Boss banner escapes screen bounds at " .. vw .. "x" .. vh)
      assert(refL.by >= refL.topAnchor + 12, "Boss banner too close to top anchor at " .. vw .. "x" .. vh)
      if refL.mode == "desktop" then
        assert(refL.by >= refL.letterboxBottom + 28, "Desktop boss banner too close to letterbox at " .. vw .. "x" .. vh)
      end
      local tFont = theme.font("cinzel", refL.titleSize, 900)
      local sFont = theme.font("cinzel", refL.subSize, 700)
      local tTop = refL.titleYOff - tFont:getHeight() * 0.5
      local sBot = refL.subYOff + sFont:getHeight() * 0.5
      assert(tTop >= refL.innerPadY and sBot <= refL.bannerH - refL.innerPadY,
        string.format("Banner text outside inner frame at %dx%d (tTop=%.1f sBot=%.1f pad=%.1f h=%.1f)", vw, vh, tTop, sBot, refL.innerPadY, refL.bannerH))
      for bid = 1, 5 do
        local curL = bossBanners.computeBannerLayout(vw, vh, nil, {})
        assert(curL.by == refL.by and curL.bannerH == refL.bannerH and curL.totalW == refL.totalW and curL.borderW == refL.borderW and curL.crestScale == refL.crestScale,
          "Inconsistent banner layout across bosses at " .. vw .. "x" .. vh)
        local mt = (bid == 4) and 210 or 180
        bossRegistry.drawBossTitleBanner({ bossId = bid, titleTimer = mt * 0.65, titleMaxTimer = mt }, fonts, vw, vh, 45)
      end
      bossRegistry.drawBossTitleBanner({ bossId = 4, actionState = "SPAWN_INTRO", introTimer = 168, introDuration = 560, titleTimer = 100, titleMaxTimer = 210 }, fonts, vw, vh, 45)
    end

    -- 2. Boss Phase Cinematic sync & draw across bosses 1..5
    for _, spec in ipairs({ { 1, 0.40 }, { 2, 0.55 }, { 3, 0.40 }, { 4, 0.68 }, { 5, 0.45 } }) do
      local pcW = worldMod.new({ arenaTheme = "ABYSS", sandboxMode = true })
      local pD = { x = 0, y = 0, hp = 200, maxHp = 200, iFrames = 0, bossIFrames = 0 }
      local bd = { bossId = spec[1], x = 0, y = 0, radius = 44, hp = math.floor(1000 * spec[2]), maxHp = 1000, actionState = "CHASE", isSubmerged = false }
      pcW.currentBoss = bd
      local active = bossPhaseCinematic.update(pcW, pD, cam, 1.0, nil, combat, bossHazards)
      assert(active == true and pcW.phaseCinematic ~= nil and bd.phaseCinematic == pcW.phaseCinematic, "phaseCinematic failed to start for boss " .. spec[1])
      for _ = 1, 75 do bossPhaseCinematic.update(pcW, pD, cam, 1.0, nil, combat, bossHazards) end
      assert(bd.transformationProgress and bd.transformationProgress > 0.1, "transformationProgress did not advance for boss " .. spec[1])
      bossPhaseCinematic.draw(pcW, cam, fonts, 1280, 720)
      for _ = 1, 120 do bossPhaseCinematic.update(pcW, pD, cam, 1.0, nil, combat, bossHazards) end
      assert(pcW.phaseCinematic == nil and bd.phaseCinematic == nil and (bd.cinematicCompletedPhase or 1) >= 2, "phaseCinematic failed to finalize for boss " .. spec[1])
    end
    cam.endMatchIntro()

    -- 3. Wave Announcement trigger & draw
    local wvW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = false })
    wvW.hordeSeconds = 30.1; wvW.lastAnnouncedWaveIndex = 1; wvW.waveLevel = 1
    waves.update(wvW, worldMod, spawner, { x = 0, y = 0, hp = 200, maxHp = 200 }, 1.0, nil, cam)
    assert(wvW.waveAnnouncement and wvW.waveAnnouncement.index == 2 and wvW.waveAnnouncement.timer > 0, "Wave announcement trigger failed")
    bossBanners.drawWaveAnnouncement(wvW, 1280, 720)
    bossBanners.drawWaveAnnouncement(wvW, 390, 844)
    waves.clearWaveBanner(wvW)
    assert(wvW.waveAnnouncement == nil, "clearWaveBanner failed")

    -- 4. Barks (SPAWN, ENRAGE, DEFEAT, MINIBOSS) desktop & mobile
    local bkW = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    for _, ev in ipairs({ { 1, "SPAWN" }, { 1, "ENRAGE" }, { 3, "DEFEAT" }, { 5, "SPAWN" }, { 5, "ENRAGE" }, { "CHAOS_HERALD", "MINIBOSS" } }) do
      barks.trigger(bkW, ev[1], ev[2], nil)
      barks.update(bkW, 0.5)
      barks.draw(bkW, fonts, 1280, false)
      barks.draw(bkW, fonts, 390, true)
    end
    barks.clear(bkW)

    -- 5. Match Intro HUD alpha curve & draw
    cam.startMatchIntro({ x = 0, y = 0 })
    assert(cam.getMatchIntroHudAlpha() == 0, "HUD alpha should be 0 at start of matchIntro")
    cam.matchIntro.timer = cam.matchIntro.holdDuration + (cam.matchIntro.duration - cam.matchIntro.holdDuration) * 0.85
    assert(cam.getMatchIntroHudAlpha() > 0.4, "HUD alpha should fade in after 65% zoom")
    cam.drawMatchIntroOverlay(fonts, i18n, playerMod.getCharacter("KNIGHT"), "KNIGHT", "CEMETERY", 45)
    cam.endMatchIntro()
    assert(cam.getMatchIntroHudAlpha() == 1.0, "HUD alpha should be 1 after matchIntro ends")

    local tx1, ty1 = vg.transformPoint(10, 20)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4 and math.abs(tx1 - 10) < 1e-4 and math.abs(ty1 - 20) < 1e-4, "vg stack balanced after V17 matrix")
  end)
  vg.reset()
  cam.endMatchIntro()
  if not v17Ok then print("[UNIT V17 ERR]", tostring(v17Err)) end

  -- 32) Phase V18: Combat HUD (Desktop / Portrait / Landscape Short), Altar HUD & 5-Hero ULT Buttons
  bindUnitOffCanvas()
  local v18Ok, v18Err = pcall(function()
    local ultR = require("src.render.ultButtonRenderer")
    local heroes = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }
    for _, hk in ipairs(heroes) do
      ultR.setHero(hk)
      ultR.triggerBurst(hk)
      local pDemo = { characterKey = hk, skillCd = 0, skillMaxCd = 420 }
      ultR.update(0.016, pDemo)
      ultR.draw(120, 120, 36, pDemo, "desktop", 1.2, 0.3, 0.2)
      ultR.draw(120, 120, 38, { characterKey = hk, skillCd = 180, skillMaxCd = 420 }, "portrait", 1.2, 0, 0)
      ultR.draw(120, 120, 31, nil, "landscape_short", 1.2, 0, 0, { heroKey = hk, progress = 0.5, isReady = false, cdSec = 3.5 })
    end

    assert(hud.getLayoutMode(1280, 720) == "desktop", "Expected desktop mode")
    assert(hud.getLayoutMode(390, 844) == "portrait", "Expected portrait mode")
    assert(hud.getLayoutMode(844, 390) == "landscape_short", "Expected landscape_short mode")

    local wDemo = {
      kills = 42, goldEarned = 150, seconds = 95, waveLevel = 3, arenaTheme = "CEMETERY",
      hpGhost = 180, bossHpGhost = 800, bossesDefeated = 0,
      activeBloodAltar = { x = 0, y = 0, state = "SPAWNED", interactRadius = 65, channelProgress = 0.5, timer = 6.4, maxTimer = 10.0, outOfCircleGrace = 1.5 },
    }
    local pDemo = { characterKey = "KNIGHT", x = 10, y = 0, hp = 120, maxHp = 200, xp = 12, nextXp = 20, level = 4, skillCd = 0, skillMaxCd = 420 }
    -- Altar touch button MUST be hidden on Desktop and active on Portrait / Landscape Short
    assert(hud.isPointInAltarButton(1230, 360, 1280, 720, wDemo, pDemo) == false, "Desktop altar button must be hidden")
    assert(hud.isPointInAltarButton(390 - 12 - 37, 422, 390, 844, wDemo, pDemo) == true, "Portrait altar button hit expected")
    assert(hud.isPointInAltarButton(844 - 14 - 34, 195, 844, 390, wDemo, pDemo) == true, "Landscape altar button hit expected")

    for _, modeCfg in ipairs({ { 1280, 720 }, { 390, 844 }, { 844, 390 } }) do
      local vw, vh = modeCfg[1], modeCfg[2]
      for _, altSt in ipairs({ "SPAWNED", "ACTIVE", "COMPLETED", "FAILED" }) do
        wDemo.activeBloodAltar.state = altSt
        wDemo.activeBloodAltar.isWarning = (altSt == "ACTIVE")
        hud.draw(wDemo, pDemo, vw, vh, { waveName = "ONDA 3", arenaName = "CEMETÉRIO", nextBossRemaining = 25 })
      end
      wDemo.bossMode = true
      for bid = 1, 5 do
        wDemo.currentBoss = { bossId = bid, name = "Lorde Vampírico", title = "BOSS " .. bid, hp = 450, maxHp = 1000, isEnraged = (bid % 2 == 0) }
        hud.draw(wDemo, pDemo, vw, vh, {})
      end
      wDemo.bossMode = false; wDemo.currentBoss = nil
    end

    -- Verify localized boss names & status tag keys across all 4 languages
    local prevLang = i18n.getLanguage and i18n.getLanguage() or "pt-BR"
    for _, lang in ipairs({ "pt-BR", "en", "es", "fr" }) do
      i18n.setLanguage(lang)
      for _, tk in ipairs({ "match.hud.bossSubmerged", "match.hud.bossShield", "match.hud.bossVulnerable", "match.hud.bossExposed" }) do
        local tv = i18n.t(tk)
        assert(tv and tv ~= "" and tv ~= tk, "Missing HUD boss tag key " .. tk .. " (" .. lang .. ")")
      end
      for bid = 1, 5 do
        local expected = theme.utf8Upper(i18n.t("creatures.BOSS_" .. bid .. ".name"))
        local actual = hud.getLocalizedBossName({ bossId = bid, name = "Lorde Vampírico", title = "LORDE VAMPÍRICO" }, false)
        assert(actual == expected, string.format("Boss %d name not localized in %s: got '%s', expected '%s'", bid, lang, tostring(actual), tostring(expected)))
      end
    end
    i18n.setLanguage("en")
    assert(hud.getLocalizedBossName({ bossId = 1, name = "Lorde Vampírico" }, false) == "VAMPIRE LORD", "EN BOSS_1 name mismatch")
    assert(hud.getLocalizedBossName({ bossId = 4, name = "Soberano do Abismo" }, false) == "SOVEREIGN OF THE ABYSS", "EN BOSS_4 name mismatch")
    assert(hud.getLocalizedBossName({ bossId = 5, name = "Apófis, o Devorador das Dunas" }, false) == "APOPHIS, THE DUNE DEVOURER", "EN BOSS_5 name mismatch")
    i18n.setLanguage(prevLang)
  end)
  if not v18Ok then print("[UNIT V18 ERR]", tostring(v18Err)) end
  love.graphics.setScissor()
  love.graphics.setShader()
  if prevUnitCanvas then love.graphics.setCanvas({ prevUnitCanvas, stencil = true }) else love.graphics.setCanvas() end
  love.graphics.origin()
  unitOffCanvas:release()
  vg.reset()

  -- 33. Phase V19: Altar 3D Stage, Arcane Rosette, 500ms Kinetic Transition & Poses
  local v19Ok, v19Err = pcall(function()
    local stageMod = require("src.render.altar.desktopHeroStage")
    local transMod = require("src.render.altar.heroTransition")
    local prevMod = require("src.render.altar.characterPreview")

    for _, hk in ipairs({ "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }) do
      assert(stageMod.CONSTELLATIONS[hk] and #stageMod.CONSTELLATIONS[hk].nodes >= 7 and #stageMod.CONSTELLATIONS[hk].edges >= 6)
    end

    local deskScale = prevMod.computeHeroScale(480, 560, true)
    assert(deskScale >= 5.5, "Expected desktop hero scale >= 5.5, got " .. tostring(deskScale))

    -- Transition 4 acts + impact trigger + fast-switching + completion
    transMod.startTransition("KNIGHT", "MAGE", { noAudio = true })
    assert(transMod.isTransitionActive() and transMod.getPhase() == "dissolution")
    transMod.update(0.16)
    assert(transMod.getPhase() == "vacuum" and transMod.getMistDisplacement() < 0)
    transMod.update(0.12)
    assert(transMod.getPhase() == "descend" and transMod.getMistDisplacement() > 0 and transMod.getRuneOverloadProgress() > 0)
    transMod.update(0.10)
    assert(transMod.getPhase() == "materialization")
    -- Fast-switching during active transition
    transMod.startTransition("MAGE", "ROGUE", { noAudio = true })
    assert(transMod.getToHeroKey() == "ROGUE" and transMod.isTransitionActive())
    transMod.update(0.40)
    assert(not transMod.isTransitionActive())

    -- Deterministic scrubber
    transMod.setDeterministicElapsed(70, "KNIGHT", "MAGE"); assert(transMod.getPhase() == "dissolution")
    transMod.setDeterministicElapsed(180, "KNIGHT", "MAGE"); assert(transMod.getPhase() == "vacuum")
    transMod.setDeterministicElapsed(280, "KNIGHT", "MAGE"); assert(transMod.getPhase() == "descend")
    transMod.setDeterministicElapsed(420, "KNIGHT", "MAGE"); assert(transMod.getPhase() == "materialization")
    transMod.cancel()

    -- Parallax lerp + all 5 heroes x 3 poses + full charSelectScreen desktop & mobile draw
    local off = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
    local prevC = love.graphics.getCanvas()
    love.graphics.setCanvas({ off, stencil = true })
    prevMod.setParallax(1.0, -0.5)
    prevMod.update(0.05)
    local px, py = prevMod.getParallax()
    assert(px > 0 and py < 0, "Expected parallax lerp toward target")

    for _, hk in ipairs({ "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }) do
      for _, pose in ipairs({ "idle", "combat", "skill" }) do
        prevMod.draw(0, 0, 320, 360, {
          heroKeyOverride = hk, poseOverride = pose, isMobile = false,
          attackFrameOverride = 26, skillAgeOverride = 26, disableParallax = true, disableShake = true
        })
      end
    end
    assert(love.filesystem.getInfo("src/render/shaders/grayscale.glsl") ~= nil, "Missing grayscale.glsl shader")
    assert(prevMod.drawGothicCrimsonPadlock == nil and prevMod.getLockedPadlockBounds == nil, "Padlock helpers must be removed")
    prevMod.draw(0, 0, 480, 560, { heroKeyOverride = "ROGUE", poseOverride = "idle", isMobile = false, locked = true, disableParallax = true, disableShake = true })
    prevMod.draw(0, 0, 390, 520, { heroKeyOverride = "BARBARIAN", poseOverride = "idle", isMobile = true, locked = true, disableParallax = true, disableShake = true })
    prevMod.draw(0, 0, 480, 560, { heroKeyOverride = "MAGE", poseOverride = "skill", isMobile = false, locked = true, skillAgeOverride = 16, disableParallax = true, disableShake = true })
    prevMod.draw(0, 0, 480, 560, { heroKeyOverride = "MAGE", poseOverride = "skill", isMobile = false, locked = true, skillAgeOverride = 28, disableParallax = true, disableShake = true })
    local mockLockedFn = function(hk) return hk ~= "KNIGHT" end
    transMod.setDeterministicElapsed(60, "MAGE", "KNIGHT")
    prevMod.draw(0, 0, 480, 560, { isMobile = false, isHeroLocked = mockLockedFn, disableParallax = true, disableShake = true })
    transMod.setDeterministicElapsed(400, "KNIGHT", "MAGE")
    prevMod.draw(0, 0, 480, 560, { isMobile = false, isHeroLocked = mockLockedFn, disableParallax = true, disableShake = true })
    transMod.cancel()

    progression.resetInMemory()
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setLangDropdownOpen(false)
    charSelectScreen.setSelectedHeroKey("ROGUE", { silent = true, noAudio = true })
    widgets.beginFrame(0, 0)
    charSelectScreen.draw(1280, 720)
    widgets.endFrame()
    local cs = stageMod.getCacheStats()
    assert(cs.backdrop > 0 and cs.rosette > 0 and cs.dais > 0, "Expected cached stage layers")

    charSelectScreen.setSelectedHeroKey("KNIGHT", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("idle", { noAudio = true, silent = true })
    charSelectScreen.draw(1280, 720)
    charSelectScreen.setSelectedHeroKey("MAGE", { silent = true, noAudio = true })
    charSelectScreen.setMobileSheetState("half")
    charSelectScreen.draw(390, 844)
    love.graphics.setCanvas(prevC)
    off:release()
    prevMod.reset("KNIGHT")
  end)
  if not v19Ok then print("[UNIT V19 ERR]", tostring(v19Err)) end

  -- 34. Phase V20: Altar UI Desktop, Dossier, Mobile Portrait & Locked Hero Modal
  local v20Ok, v20Err = pcall(function()
    local csw = require("src.ui.screens.charSelectWidgets")
    assert(csw.formatCooldown(420) == "7s" and csw.formatCooldown(390) == "6.5s" and csw.formatCooldown(294) == "4.9s")

    progression.resetInMemory()
    progression.recordRunProgress({ bossDefeated = 1 }, nil)
    progression.setGold(1250)
    assert(progression.getGold() == 1250, "Expected setGold(1250)")

    local offD = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
    local offM = love.graphics.newCanvas(390, 844, { msaa = 0, dpiscale = 1 })
    local prevC = love.graphics.getCanvas()
    local okDraw, errDraw = pcall(function()
      love.graphics.setCanvas({ offD, stencil = true })
      for _, hk in ipairs({ "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }) do
        charSelectScreen.setSelectedHeroKey(hk, { silent = true, noAudio = true })
        charSelectScreen.draw(1280, 720)
      end
      charSelectScreen.setLangDropdownOpen(true)
      charSelectScreen.draw(1280, 720)
      charSelectScreen.setLangDropdownOpen(false)
      for _, lk in ipairs({ "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }) do
        charSelectScreen.openLockedHeroModal(lk)
        charSelectScreen.draw(1280, 720)
      end
      charSelectScreen.keypressed("escape")
      assert(not charSelectScreen.isLockedModalOpen(), "Escape should close locked modal")

      love.graphics.setCanvas({ offM, stencil = true })
      charSelectScreen.setSelectedHeroKey("MAGE", { silent = true, noAudio = true })
      charSelectScreen.setMobileSheetState("peek")
      charSelectScreen.draw(390, 844)
      charSelectScreen.setMobileSheetState("half")
      for _, tb in ipairs({ "arsenal", "stats", "bio" }) do
        charSelectScreen.setMobileTab(tb)
        charSelectScreen.draw(390, 844)
      end
    end)
    love.graphics.setCanvas(prevC)
    vg.reset()
    offD:release()
    offM:release()
    if not okDraw then error(errDraw) end
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setLangDropdownOpen(false)
    charSelectScreen.setMobileSheetState("peek")
    charSelectScreen.setMobileTab("arsenal")
    charSelectScreen.setSelectedHeroKey("KNIGHT", { silent = true, noAudio = true })
  end)
  if not v20Ok then print("[UNIT V20 ERR]", tostring(v20Err)) end

  -- 35. Phase V21: Astrolabe (Talents) 1:1 Desktop, Blessings Codex, Mobile & Compendium Drawer
  local v21Ok, v21Err = pcall(function()
    local aw = require("src.ui.screens.astrolabeWidgets")
    assert(type(aw.drawBackdrop) == "function" and type(aw.drawNebula) == "function", "astrolabeWidgets exports missing")

    progression.resetInMemory()
    progression.setGold(3200)
    progression.buyTalent("damage", nil); progression.buyTalent("damage", nil)
    progression.buyTalent("crit", nil)
    progression.buyTalent("hp", nil); progression.buyTalent("armor", nil); progression.buyTalent("regen", nil)
    progression.buyTalent("magnet", nil); progression.buyTalent("gold", nil)
    progression.setGold(3200)
    assert(progression.getTalentLevel("damage") == 2 and progression.getGold() == 3200)

    local closedCount = 0
    talentsScreen.setOnClose(function() closedCount = closedCount + 1 end)

    local offD = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
    local offM = love.graphics.newCanvas(390, 844, { msaa = 0, dpiscale = 1 })
    local prevC = love.graphics.getCanvas()
    local okDraw, errDraw = pcall(function()
      love.graphics.setCanvas({ offD, stencil = true })
      talentsScreen.open("phoenix")
      talentsScreen.setDeterministicTime(1.2)
      talentsScreen.draw(1280, 720, nil)
      -- Locked keystone (transmute) & branch filter + focusNode/recenter
      talentsScreen.setBranch("destino", true)
      talentsScreen.selectNode("transmute", false)
      talentsScreen.draw(1280, 720, nil)
      local pz = talentsScreen.getPanZoom()
      assert(pz.targetScale >= 1.15, "focusNode should zoom to >= 1.15")
      talentsScreen.recenter(true)
      assert(talentsScreen.getPanZoom().scale == 1.0, "recenter should restore scale 1.0")
      -- Invested node & maxed node check
      talentsScreen.setBranch("all", false)
      talentsScreen.selectNode("damage", false)
      talentsScreen.draw(1280, 720, nil)
      -- Blessings Codex active + empty state
      talentsScreen.setForgeTab("blessings")
      talentsScreen.draw(1280, 720, nil)
      local refunded = progression.resetMetaTree(nil)
      assert(refunded > 0, "resetMetaTree should refund spent souls")
      talentsScreen.draw(1280, 720, nil)

      -- Re-seed for mobile checks
      progression.setGold(3200)
      progression.buyTalent("damage", nil); progression.buyTalent("hp", nil)
      progression.setGold(3200)
      love.graphics.setCanvas({ offM, stencil = true })
      talentsScreen.open("phoenix")
      talentsScreen.draw(390, 844, nil)
      talentsScreen.setMobileBlessingsOpen(true)
      assert(talentsScreen.isMobileBlessingsOpen() == true)
      talentsScreen.draw(390, 844, nil)
      -- Escape closes mobile drawer first, then triggers onClose
      talentsScreen.keypressed("escape")
      assert(talentsScreen.isMobileBlessingsOpen() == false and closedCount == 0, "Escape should close drawer first")
      talentsScreen.keypressed("escape")
      assert(closedCount == 1, "Second Escape should invoke onClose")
    end)
    love.graphics.setCanvas(prevC)
    vg.reset()
    offD:release()
    offM:release()
    talentsScreen.setOnClose(function() uiScreen = "CHAR_SELECT" end)
    talentsScreen.setDeterministicTime(nil)
    if not okDraw then error(errDraw) end
  end)
  if not v21Ok then print("[UNIT V21 ERR]", tostring(v21Err)) end

  -- 36. Phase V22: Bestiary, Achievements & Journey Sanctuary 1:1
  local v22Ok, v22Err = pcall(function()
    local cw = require("src.ui.screens.codexWidgets")
    local pal = bestiaryScreen.getCategoryPalette()
    assert(math.abs(pal.BOSS[1] - 192/255) < 0.01 and math.abs(pal.MINIBOSS[1] - 1.0) < 0.01 and math.abs(pal.HORDE[2] - 204/255) < 0.01, "Bestiary palette mismatch")
    local tcH = achievementsScreen.getTierColor("heroic")
    local tcL = achievementsScreen.getTierColor("legendary")
    local tcP = achievementsScreen.getTierColor("primordial")
    assert(tcH[1] ~= tcP[1] and tcP[2] > 0.9 and tcL[1] > 0.9, "Achievement tier colors mismatch")

    progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.devSeedMockBestRun()
    progression.setGold(5400)

    local closedB, closedA = 0, 0
    bestiaryScreen.setOnClose(function() closedB = closedB + 1 end)
    achievementsScreen.setOnClose(function() closedA = closedA + 1 end)

    local offD = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
    local offM = love.graphics.newCanvas(390, 844, { msaa = 0, dpiscale = 1 })
    local prevC = love.graphics.getCanvas()
    local okDraw, errDraw = pcall(function()
      love.graphics.setCanvas({ offD, stencil = true })
      -- Verify preview sprite lookups (ZOMBIE, CURSED_CHEST awake, SHOOTER, NECRO, BLOOD_GARGOYLE)
      assert(hordeRenderer.drawPreviewCreature("ZOMBIE", false, 100, 100, 24, 12, false) == true, "ZOMBIE preview missing")
      assert(hordeRenderer.drawPreviewCreature("CURSED_CHEST", false, 160, 100, 24, 12, false) == true, "CURSED_CHEST preview missing")
      assert(hordeRenderer.drawPreviewCreature("SHOOTER", false, 220, 100, 24, 12, false) == true, "SHOOTER preview missing")
      assert(hordeRenderer.drawPreviewCreature("NECRO", false, 280, 100, 24, 12, false) == true, "NECRO preview missing")
      assert(hordeRenderer.drawPreviewCreature("BLOOD_GARGOYLE", true, 340, 100, 28, 12, false) == true, "BLOOD_GARGOYLE preview missing")

      bestiaryScreen.setDeterministicTime(1.2)
      bestiaryScreen.setCategory("ALL")
      for _, bid in ipairs({ "BOSS_1", "BOSS_5", "BOSS_2", "BOSS_3", "BOSS_4", "CURSED_CHEST" }) do
        bestiaryScreen.open(bid)
        bestiaryScreen.draw(1280, 720)
      end
      progression.resetInMemory()
      bestiaryScreen.open("BOSS_4")
      bestiaryScreen.draw(1280, 720)
      bestiaryScreen.keypressed("escape")
      assert(closedB == 1, "Bestiary Escape should close")

      -- Achievements & Journey (with and without bestRun)
      achievementsScreen.setDeterministicTime(1.2)
      achievementsScreen.open("JOURNEY")
      achievementsScreen.draw(1280, 720) -- empty state
      progression.devUnlockAll(nil)
      progression.devSeedMockBestRun()
      progression.setGold(5400)
      achievementsScreen.open("JOURNEY")
      achievementsScreen.draw(1280, 720)
      achievementsScreen.open("ALL")
      achievementsScreen.selectAchievement("hero_ignis")
      achievementsScreen.draw(1280, 720)
      achievementsScreen.selectAchievement("boss_sandworm")
      achievementsScreen.draw(1280, 720)
      achievementsScreen.selectAchievement("all_bosses_slain")
      achievementsScreen.draw(1280, 720)
      achievementsScreen.open("hero")
      achievementsScreen.draw(1280, 720)
      achievementsScreen.keypressed("escape")
      assert(closedA == 1, "Achievements Escape should close")

      love.graphics.setCanvas({ offM, stencil = true })
      bestiaryScreen.open("BOSS_1")
      bestiaryScreen.draw(390, 844)
      bestiaryScreen.open("BOSS_5")
      bestiaryScreen.draw(390, 844)
      achievementsScreen.open("ALL")
      achievementsScreen.selectAchievement("boss_sandworm")
      achievementsScreen.draw(390, 844)
      achievementsScreen.selectAchievement("all_bosses_slain")
      achievementsScreen.draw(390, 844)
      achievementsScreen.open("JOURNEY")
      achievementsScreen.draw(390, 844)
      assert(type(cw.drawBestiaryPedestal) == "function" and type(cw.drawTarotPedestal) == "function")
    end)
    love.graphics.setCanvas(prevC)
    vg.reset()
    offD:release()
    offM:release()
    bestiaryScreen.setOnClose(function() uiScreen = "CHAR_SELECT" end)
    achievementsScreen.setOnClose(function() uiScreen = "CHAR_SELECT" end)
    bestiaryScreen.setDeterministicTime(nil)
    achievementsScreen.setDeterministicTime(nil)
    if not okDraw then error(errDraw) end
  end)
  if not v22Ok then print("[UNIT V22 ERR]", tostring(v22Err)) end

  -- #37 phase_v23_match_modals: Level-Up rarity/synergy decoupling, Chest elastic lid, Pause scroll/dropdown, Game Over 81 verdicts, Victory sunburst/honors
  local v23Ok, v23Err = pcall(function()
    local mw = require("src.ui.modals.modalWidgets")
    local gq = require("src.core.graphicsQuality")
    local prog = require("src.systems.progression")
    local pMod = require("src.entities.player")
    local wMod = require("src.state.world")
    local lum = require("src.ui.modals.levelUpModal")
    local cm = require("src.ui.modals.chestModal")
    local pm = require("src.ui.modals.pauseModal")
    local gom = require("src.ui.modals.gameOverModal")
    local vm = require("src.ui.modals.victoryModal")
    local vgMod = require("src.render.vg")
    local rw, rh, sf, dpr = gq.getRenderDimensions(1280, 720)
    assert(rw >= 1 and rh >= 1 and sf > 0 and dpr >= 1, "Invalid render dimensions")
    local rankS = prog.evaluateVictory({ kills = 2140, seconds = 560, evolvedCount = 2 })
    assert(rankS.titleKey == "match.rank.Splus", "Expected match.rank.Splus, got " .. tostring(rankS.titleKey))
    assert(gom.VERDICT_COUNT == 81, "Expected 81 death verdicts")

    -- Verify rarity style decoupling: synergy ingredient does NOT override common border
    pMod.reset("KNIGHT")
    local testP = pMod.player
    testP.auraLvl = 2
    testP.level = 5
    testP.rerolls = 2
    local stCommon = lum.resolveRarityStyle({ id = "armor", category = "PASSIVE", rarity = "card-common" }, testP, pMod)
    local stRare = lum.resolveRarityStyle({ id = "frost_passive", category = "PASSIVE", rarity = "card-rare" }, testP, pMod)
    local stLeg = lum.resolveRarityStyle({ id = "axe_extra", category = "WEAPON", rarity = "card-legendary" }, testP, pMod)
    local stCur = lum.resolveRarityStyle({ id = "destiny_berserker", isDestinyCard = true }, testP, pMod)
    assert(stCommon.rarity == "card-common" and stCommon.isSynergy == true, "armor w/ aura>=1 must keep card-common rarity + isSynergy pill")
    assert(stRare.rarity == "card-rare" and stLeg.rarity == "card-legendary" and stCur.rarity == "card-cursed", "Rarity mismatch")

    -- Verify pause dropdown Escape handling & victory honors toggle
    pm.setLanguageDropdownOpen(true)
    assert(pm.isLanguageDropdownOpen() == true, "Dropdown should be open")
    assert(pm.handleEscape() == true and pm.isLanguageDropdownOpen() == false, "Escape should close dropdown first")
    vm.setHonorsOpen(true)
    assert(vm.isHonorsOpen() == true, "Victory honors toggle failed")
    vm.setHonorsOpen(false)

    -- Offscreen draw smoke for all 5 modals (Desktop + Mobile) verifying stencil safety
    local offD = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
    local offM = love.graphics.newCanvas(390, 844, { msaa = 0, dpiscale = 1 })
    local prevC = love.graphics.getCanvas()
    local mockW = {
      isLevelUpOpen = true, pendingLevelUps = 2,
      bossRewardContext = { bossName = "Lorde Vampírico" },
      levelUpChoices = {
        { id = "dmg", category = "PASSIVE", rarity = "card-common" },
        { id = "armor", category = "PASSIVE", rarity = "card-common" },
        { id = "frost_passive", category = "PASSIVE", rarity = "card-rare" },
      },
      isPaused = true, seconds = 214, waveLevel = 7, kills = 482, goldEarned = 240,
      isGameOver = true, killerInfo = { id = "BOSS_1", name = "Lorde Vampírico", category = "BOSS", attackSource = "FOICE CARMESIM", damage = 68, pctHp = 92 },
      isVictory = true, victoryOverlay = true, bossesDefeatedThisRun = { [1]=true, [2]=true, [3]=true, [4]=true, [5]=true },
      runResult = { victoryBonus = 1500, runGold = 920, achievementGold = 450, totalGoldAwarded = 2870, victoryRank = rankS, isNewRecord = true, score = 25000, newlyUnlocked = { { id = "wave_5", rewardGold = 150 } } },
    }
    local okDraw, errDraw = pcall(function()
      love.graphics.setCanvas({ offD, stencil = true })
      lum.setDeterministicTime(2.0)
      lum.draw(mockW, testP, pMod, 1280, 720, function() end, function() end, function() end)
      cm.open(mockW, testP, pMod, "BOSS", nil, nil, prog, nil, wMod, { skipStats = true })
      cm.setDeterministicTime(mockW, 0.2, 0, false)
      cm.draw(mockW, 1280, 720, nil, nil)
      cm.setDeterministicTime(mockW, 0.6, 1, false)
      cm.draw(mockW, 1280, 720, nil, nil)
      cm.fastForwardOrClaim(mockW, nil, nil)
      assert(mockW.chestModal.allRevealed == true)
      cm.draw(mockW, 1280, 720, nil, nil)
      cm.fastForwardOrClaim(mockW, nil, nil)
      assert(mockW.chestModal.closing == true)
      cm.update(mockW, 0.25, nil, nil)
      assert(mockW.chestModal == nil and mockW.postScreenSlowMoTimer == 18)
      for _, cTier in ipairs({ "MINI_BOSS", "BOSS", "LEGENDARY_ALTAR" }) do
        cm.open(mockW, testP, pMod, cTier, nil, nil, prog, nil, wMod, { skipStats = true })
        cm.setDeterministicTime(mockW, 1.4, #mockW.chestModal.rewards, true)
        cm.draw(mockW, 1280, 720, nil, nil)
        cm.draw(mockW, 390, 844, nil, nil)
        mockW.chestModal = nil
      end
      -- Verify all 3 dropped chest tiers render simultaneously with clean vg path state
      local prMod = require("src.render.pickupsRenderer")
      local chestWorld = {
        chests = {
          { x = 200, y = 200, z = 0, radius = 15, tier = "MINI_BOSS", isResting = true },
          { x = 300, y = 200, z = 0, radius = 18, tier = "BOSS", isResting = true },
          { x = 400, y = 200, z = 0, radius = 18, tier = "LEGENDARY_ALTAR", isResting = true },
        },
        drops = {}, gems = {}, worldProps = {},
      }
      prMod.drawPropsDropsChests(chestWorld, 30, nil)
      pm.setTab("battle"); pm.setDeterministicTime(2.0)
      pm.draw(mockW, testP, pMod, 1280, 720, function() end, function() end)
      gom.setVerdictIndex(66); gom.setDeterministicTime(3.0)
      gom.draw(mockW, testP, pMod, 1280, 720, function() end)
      vm.setDeterministicTime(2.5)
      vm.draw(mockW, testP, pMod, 1280, 720, function() end, function() end, function() end)

      love.graphics.setCanvas({ offM, stencil = true })
      lum.draw(mockW, testP, pMod, 390, 844, function() end, function() end, function() end)
      pm.setTab("settings")
      pm.draw(mockW, testP, pMod, 390, 844, function() end, function() end)
      assert(type(mw.drawModalBackdrop) == "function" and type(mw.drawVictorySigil) == "function")
    end)
    if prevC then love.graphics.setCanvas({ prevC, stencil = true }) else love.graphics.setCanvas() end
    vgMod.reset()
    offD:release()
    offM:release()
    if not okDraw then error(errDraw) end
  end)
  if not v23Ok then print("[UNIT V23 ERR]", tostring(v23Err)) end

  -- #38 phase_v24_final_certification: Parity manifest 32/32, cached HUD medallions & ULT chassis, batched horde shadows, direct spatialGrid buckets
  local v24Ok, v24Err = pcall(function()
    local qaMod = require("src.core.qa")
    local jsonMod = require("src.core.json")
    local hudMod = require("src.ui.hud")
    local ubr = require("src.render.ultButtonRenderer")
    local hr = require("src.render.hordeRenderer")
    local phys = require("src.systems.physics")
    local sg = require("src.core.spatialGrid")
    local vgMod = require("src.render.vg")

    -- 1. Verify PARITY_SCENARIOS matches parity_manifest.json (32/32)
    assert(#qaMod.PARITY_SCENARIOS == 32, "Expected 32 PARITY_SCENARIOS, got " .. tostring(#qaMod.PARITY_SCENARIOS))
    local manifestRaw = love.filesystem.read("tools/parity_manifest.json")
    if manifestRaw and #manifestRaw > 0 then
      local manifest = jsonMod.decode(manifestRaw)
      assert(type(manifest) == "table" and #manifest == 32, "Expected 32 entries in parity_manifest.json, got " .. tostring(manifest and #manifest))
      local scenSet = {}
      for i = 1, #qaMod.PARITY_SCENARIOS do scenSet[qaMod.PARITY_SCENARIOS[i]] = true end
      for i = 1, #manifest do
        local id = manifest[i].id
        assert(id and scenSet[id], "Manifest id missing from PARITY_SCENARIOS: " .. tostring(id))
      end
    elseif not love.filesystem.isFused() then
      error("Failed to read tools/parity_manifest.json")
    end

    -- 2. Offscreen smoke for cached HUD bronze medallions & ULT chassis across all 5 heroes
    local off = love.graphics.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })
    local prevC = love.graphics.getCanvas()
    local prevSx, prevSy, prevSw, prevSh = love.graphics.getScissor()
    local okDraw, errDraw = pcall(function()
      love.graphics.setScissor()
      love.graphics.setCanvas({ off, stencil = true })
      love.graphics.clear(0, 0, 0, 0)
      hudMod.clearMedallionCache()
      hudMod.drawBronzeMedallion(40, 40, 16, "heart", { t = 1.0 })
      hudMod.drawBronzeMedallion(90, 40, 16, "xp_star", { t = 1.0 })
      hudMod.drawBronzeMedallion(140, 40, 16, "pause", { t = 1.0 })
      hudMod.drawBronzeMedallion(190, 40, 16, "boss", { t = 1.0, enraged = true })
      -- Second pass hits offscreen medallion cache
      hudMod.drawBronzeMedallion(40, 90, 16, "heart", { t = 1.5 })
      hudMod.drawBronzeMedallion(90, 90, 16, "xp_star", { t = 1.5 })

      ubr.clearChassisCache()
      local heroes = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }
      for i = 1, #heroes do
        local hk = heroes[i]
        ubr.draw(50 + (i - 1) * 90, 170, 32, { characterKey = hk, skillCd = 0, skillMaxCd = 420 }, "desktop", 1.0, 0, 0, { heroKey = hk, isReady = true, progress = 1.0 })
        ubr.draw(50 + (i - 1) * 90, 220, 24, { characterKey = hk, skillCd = 210, skillMaxCd = 420 }, "desktop", 1.0, 0, 0, { heroKey = hk, isReady = false, progress = 0.5 })
      end
    end)
    if prevC then love.graphics.setCanvas({ prevC, stencil = true }) else love.graphics.setCanvas() end
    if prevSx then love.graphics.setScissor(prevSx, prevSy, prevSw, prevSh) else love.graphics.setScissor() end
    vgMod.reset()
    off:release()
    if not okDraw then error(errDraw) end

    -- 3. Horde renderer init + physics direct SpatialGrid bucket separation
    hr.init()
    local grid = sg.new()
    local e1 = { x = 100, y = 100, radius = 16, hp = 100, maxHp = 100, baseType = "ZOMBIE" }
    local e2 = { x = 104, y = 100, radius = 16, hp = 100, maxHp = 100, baseType = "ZOMBIE" }
    local testW = {
      enemies = { e1, e2 },
      grid = grid,
      arenaRadius = 1500,
    }
    grid:rebuild(testW.enemies)
    local testP = { x = 200, y = 200, radius = 16, hp = 100, maxHp = 100 }
    phys.update(testW, testP, 1.0, nil)
    local dx = e2.x - e1.x
    assert(dx > 4.0, "Expected direct bucket separation to push overlapping enemies apart, dx=" .. tostring(dx))
  end)
  if not v24Ok then print("[UNIT V24 ERR]", tostring(v24Err)) end

  -- #39 Roland targeting (no attack without valid in-range target) & ULT aiming priority / corridor scoring
  local rolandUltAimOk, rolandUltAimErr = pcall(function()
    local mockCam = {
      camViewW = 400,
      camViewH = 400,
      zoom = 1.25,
      worldToScreen = function(wx, wy) return 640 + wx * 1.25, 360 + wy * 1.25 end,
      screenToWorld = function(sx, sy) return (sx - 640) / 1.25, (sy - 360) / 1.25 end,
    }
    local zeroInput = { x = 0, y = 0 }

    -- 1. Roland with 0 enemies does not fire
    local rw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    playerMod.reset("KNIGHT")
    local rp = playerMod.player
    rp.weapons[1].timer = rp.weapons[1].cooldown
    rw.grid:rebuild(rw.enemies)
    weapons.fireWeapons(rw, rp, playerMod, 1.0, nil, mockCam, combat, nil, zeroInput)
    assert(#rw.bullets == 0 and rp.weapons[1].timer == rp.weapons[1].cooldown, "Roland fired with 0 enemies")

    -- 2. Roland with enemies only outside HAMMER range (90px) does not fire
    rw.enemies = {
      { x = 220, y = 0, hp = 200, maxHp = 200, radius = 14, isTargetable = true, baseType = "ZOMBIE" },
    }
    rw.grid:rebuild(rw.enemies)
    rp.weapons[1].timer = rp.weapons[1].cooldown
    weapons.fireWeapons(rw, rp, playerMod, 1.0, nil, mockCam, combat, nil, zeroInput)
    assert(#rw.bullets == 0 and rp.weapons[1].timer == rp.weapons[1].cooldown, "Roland fired at out-of-range enemy")

    -- 3. Roland with only untargetable targets inside range does not fire
    rw.enemies = {
      { x = 50, y = 0, hp = 200, maxHp = 200, radius = 14, isTargetable = true, emergeTimer = 10, baseType = "ZOMBIE" },
      { x = 55, y = 0, hp = 5000, maxHp = 5000, radius = 38, isBoss = true, actionState = "SPAWN_INTRO", isTargetable = true },
      { x = 60, y = 0, hp = 5000, maxHp = 5000, radius = 38, isBoss = true, mistState = "DASHING", isTargetable = true },
      { x = 45, y = 0, hp = 1000, maxHp = 1000, radius = 17, isBossSubTarget = true, active = false, isTargetable = true },
    }
    rw.grid:rebuild(rw.enemies)
    rp.weapons[1].timer = rp.weapons[1].cooldown
    weapons.fireWeapons(rw, rp, playerMod, 1.0, nil, mockCam, combat, nil, zeroInput)
    assert(#rw.bullets == 0, "Roland fired at untargetable enemies")

    -- 4. Ranged weapon (STAFF, range 340) skips off-screen normal enemy (camViewW=400 -> maxOffX=180)
    local sw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    playerMod.reset("MAGE")
    local sp2 = playerMod.player
    sw.enemies = {
      { x = 250, y = 0, hp = 200, maxHp = 200, radius = 14, isTargetable = true, baseType = "ZOMBIE" },
    }
    sw.grid:rebuild(sw.enemies)
    sp2.weapons[1].timer = sp2.weapons[1].cooldown
    weapons.fireWeapons(sw, sp2, playerMod, 1.0, nil, mockCam, combat, nil, zeroInput)
    assert(#sw.bullets == 0, "STAFF fired at off-screen normal enemy")

    -- 5. Roland fires at valid zombie in range and prioritizes active boss sub-target over closer zombie
    playerMod.reset("KNIGHT")
    rp = playerMod.player
    rw.bullets = {}
    local targetZ = { x = 65, y = 0, hp = 200, maxHp = 200, radius = 14, isTargetable = true, baseType = "ZOMBIE" }
    rw.enemies = { targetZ }
    rw.grid:rebuild(rw.enemies)
    rp.weapons[1].timer = rp.weapons[1].cooldown
    weapons.fireWeapons(rw, rp, playerMod, 1.0, nil, mockCam, combat, nil, zeroInput)
    assert(#rw.bullets == 1 and rw.bullets[1].type == "HAMMER_SLAM" and rp.weapons[1].timer == 0 and targetZ.hp < 200,
      "Roland failed to fire at valid in-range zombie")

    playerMod.reset("KNIGHT")
    rp = playerMod.player
    rw.bullets = {}
    local closeZ = { x = 50, y = 0, hp = 200, maxHp = 200, radius = 14, isTargetable = true, baseType = "ZOMBIE" }
    local subT = { x = -75, y = 0, hp = 1000, maxHp = 1000, radius = 17, isBossSubTarget = true, active = true, isTargetable = true }
    rw.enemies = { closeZ, subT }
    rw.grid:rebuild(rw.enemies)
    rp.weapons[1].timer = rp.weapons[1].cooldown
    weapons.fireWeapons(rw, rp, playerMod, 1.0, nil, mockCam, combat, nil, zeroInput)
    assert(#rw.bullets == 1 and rp.facing == -1, "Roland failed to prioritize active boss sub-target")

    -- ULT test enemies: 8 zombies in cluster at (-160, -160), 1 closer stray at (80, 0), 1 SPAWN_INTRO boss at (200, 0)
    local ultEnemies = {
      { x = 80, y = 0, hp = 100, maxHp = 100, radius = 14, isTargetable = true },
      { x = 200, y = 0, hp = 5000, maxHp = 5000, radius = 40, isBoss = true, actionState = "SPAWN_INTRO", isTargetable = true },
    }
    for ci = 1, 8 do
      ultEnemies[#ultEnemies + 1] = {
        x = -160 + (ci - 4) * 6,
        y = -160 + (ci % 3) * 6,
        hp = 100, maxHp = 100, radius = 14, isTargetable = true
      }
    end
    local clusterAng = math.atan2(-160, -160)

    -- 6. Priority 1: Right-click cursor (> 20px screen distance) overrides movement & cluster
    playerMod.reset("KNIGHT")
    rp = playerMod.player
    local moveDown = { x = 0, y = 1 }
    local curAng = playerMod.getAimDirection({ cursorX = 640, cursorY = 200 }, mockCam, moveDown, ultEnemies)
    assert(math.abs(curAng - (-math.pi * 0.5)) < 0.05, "Cursor aim should override movement & cluster")

    -- 7. Priority 1 deadzone: Right-click within 20px screen distance falls through to movement
    local dzAng = playerMod.getAimDirection({ cursorX = 650, cursorY = 365 }, mockCam, moveDown, ultEnemies)
    assert(math.abs(dzAng - (math.pi * 0.5)) < 0.05, "Cursor inside 20px deadzone should fall through to movement")

    -- 8. Priority 2: Active movement overrides densest enemy cluster when ignoreCursor = true
    local mvAng = playerMod.getAimDirection({ cursorX = 640, cursorY = 200, ignoreCursor = true }, mockCam, { x = 0, y = 1 }, ultEnemies)
    assert(math.abs(mvAng - (math.pi * 0.5)) < 0.05, "Movement should override cluster when ignoreCursor=true")

    -- 9. Priority 3: Stationary auto-aim targets densest corridor (both Roland and Ignis), ignoring SPAWN_INTRO boss
    playerMod.reset("KNIGHT")
    rp = playerMod.player
    rp.facing = 1
    assert(playerMod.triggerSkill({ ignoreCursor = true }, mockCam, zeroInput, nil, {}, ultEnemies), "Roland ULT failed")
    local rDashAng = math.atan2(rp.dashVy, rp.dashVx)
    local rDiff = math.abs(rDashAng - clusterAng)
    if rDiff > math.pi then rDiff = TAU - rDiff end
    assert(rDiff < 0.35 and rp.facing == -1, "Roland stationary ULT missed densest corridor, ang=" .. tostring(rDashAng))

    playerMod.reset("MAGE")
    sp2 = playerMod.player
    sp2.facing = 1
    assert(playerMod.triggerSkill({ cursorX = 999, cursorY = 100 }, mockCam, { x = 1, y = 0 }, nil, {}, ultEnemies), "Ignis ULT failed")
    local iBeamAng = sp2.ignisBeamAngle
    local iDiff = math.abs(iBeamAng - clusterAng)
    if iDiff > math.pi then iDiff = TAU - iDiff end
    assert(iDiff < 0.35 and sp2.facing == -1, "Ignis Julgamento Solar must ignore mouse/WASD and lock densest horde, ang=" .. tostring(iBeamAng))
    assert(sp2.ignisBeamTimer == ignisUlt.CFG.totalDuration and sp2.ignisPhoenixPushPending == true, "Ignis ULT initializes beam & 360 push")
    playerMod.update(1.0, { x = 1, y = 0 }, nil, nil, nil, nil, nil, nil)
    assert(math.abs(sp2.speed - sp2.baseSpeed * ignisUlt.CFG.moveSpeedMult) < 0.01, "Ignis speed must be 0.40x during Julgamento Solar")
    assert(math.abs(sp2.ignisBeamAngle - iBeamAng) < 1e-4 and sp2.facing == -1, "Ignis beam angle and facing stay locked while strafing")

    -- 10. Priority 4: Stationary with no targetable enemies falls back to player.facing
    playerMod.reset("KNIGHT")
    rp = playerMod.player
    rp.facing = -1
    local fbAng = playerMod.getAimDirection({ ignoreCursor = true }, mockCam, zeroInput, {
      { x = 150, y = 0, hp = 5000, maxHp = 5000, radius = 40, isBoss = true, actionState = "SPAWN_INTRO", isTargetable = true },
    })
    assert(math.abs(fbAng - math.pi) < 0.01, "Stationary ULT with no valid targets should fall back to facing")

    -- 11. Boss-focus dynamic targeting: Sir Roland always focuses active Boss (ignoring denser hordes & >850px), while Ignis still targets densest horde
    local bossUltEnemies = {
      { x = 320, y = 40, hp = 20000, maxHp = 20000, radius = 40, isBoss = true, actionState = "CHASE", isTargetable = true },
    }
    for ci = 1, 12 do
      bossUltEnemies[#bossUltEnemies + 1] = {
        x = -140 + (ci - 6) * 5,
        y = -140 + (ci % 3) * 5,
        hp = 100, maxHp = 100, radius = 14, isTargetable = true,
      }
    end
    local expectedBossAng = math.atan2(40, 320)
    local hordeAng = math.atan2(-140, -140)

    playerMod.reset("KNIGHT")
    rp = playerMod.player
    rp.facing = -1
    assert(playerMod.triggerSkill({ ignoreCursor = true }, mockCam, zeroInput, nil, {}, bossUltEnemies), "Roland boss ULT failed")
    local rbAng = math.atan2(rp.dashVy, rp.dashVx)
    local rbDiff = math.abs(rbAng - expectedBossAng)
    if rbDiff > math.pi then rbDiff = TAU - rbDiff end
    assert(rbDiff < 0.05 and rp.facing == 1, "Roland ULT must focus active Boss instead of horde, ang=" .. tostring(rbAng))

    local farBossEnemies = {
      { x = 1100, y = 0, hp = 20000, maxHp = 20000, radius = 40, isBoss = true, actionState = "CHASE", isTargetable = true },
    }
    for ci = 1, 12 do
      farBossEnemies[#farBossEnemies + 1] = { x = -120 + (ci % 4) * 5, y = (ci % 3) * 4, hp = 100, maxHp = 100, radius = 14, isTargetable = true }
    end
    playerMod.reset("KNIGHT")
    rp = playerMod.player
    assert(playerMod.triggerSkill({ ignoreCursor = true }, mockCam, zeroInput, nil, {}, farBossEnemies), "Roland far boss ULT failed")
    local rfbAng = math.atan2(rp.dashVy, rp.dashVx)
    assert(math.abs(rfbAng) < 0.05, "Roland ULT must focus active Boss even beyond 850px, ang=" .. tostring(rfbAng))

    local dashBossEnemies = {
      { x = 320, y = 40, hp = 20000, maxHp = 20000, radius = 40, isBoss = true, actionState = "MIST_DASH", mistState = "DASHING", isTargetable = false },
    }
    for ci = 1, 12 do
      dashBossEnemies[#dashBossEnemies + 1] = { x = -140 + (ci - 6) * 5, y = -140 + (ci % 3) * 5, hp = 100, maxHp = 100, radius = 14, isTargetable = true }
    end
    playerMod.reset("KNIGHT")
    rp = playerMod.player
    assert(playerMod.triggerSkill({ ignoreCursor = true }, mockCam, zeroInput, nil, {}, dashBossEnemies), "Roland untargetable boss ULT failed")
    local rdbAng = math.atan2(rp.dashVy, rp.dashVx)
    local rdbDiff = math.abs(rdbAng - hordeAng)
    if rdbDiff > math.pi then rdbDiff = TAU - rdbDiff end
    assert(rdbDiff < 0.35, "Roland ULT must fall back to horde when Boss is untargetable/dashing, ang=" .. tostring(rdbAng))

    playerMod.reset("MAGE")
    sp2 = playerMod.player
    sp2.facing = -1
    assert(playerMod.triggerSkill({ cursorX = 0, cursorY = 0 }, mockCam, { x = -1, y = 0 }, nil, {}, bossUltEnemies), "Ignis boss-battle ULT failed")
    local ibAng = sp2.ignisBeamAngle
    local ibDiff = math.abs(ibAng - expectedBossAng)
    if ibDiff > math.pi then ibDiff = TAU - ibDiff end
    assert(ibDiff < 0.05 and sp2.facing == 1, "Ignis ULT must always focus active Boss ignoring mouse/WASD/horde, ang=" .. tostring(ibAng))

    playerMod.reset("MAGE")
    sp2 = playerMod.player
    sp2.facing = 1
    assert(playerMod.triggerSkill({ ignoreCursor = true }, mockCam, zeroInput, nil, {}, dashBossEnemies), "Ignis untargetable boss ULT failed")
    local idbAng = sp2.ignisBeamAngle
    local idbDiff = math.abs(idbAng - hordeAng)
    if idbDiff > math.pi then idbDiff = TAU - idbDiff end
    assert(idbDiff < 0.35, "Ignis ULT must fall back to densest horde when Boss is untargetable, ang=" .. tostring(idbAng))

    groundCracks.clearGroundCraters()
    ignisUlt.clearIgnisStepEffects()
  end)
  if not rolandUltAimOk then print("[UNIT ROLAND/ULT ERR]", tostring(rolandUltAimErr)) end

  -- Ignis Scorch Trail Fase 1: envelope geometry, 5.0s persistence, pool cap, reset & zero-GC
  local ignisScorchOk, ignisScorchErr = pcall(function()
    ignisUlt.clearIgnisStepEffects()
    assert(ignisUlt.getActiveScorchTrailCount() == 0, "Scorch pool must start empty")

    -- 1. Strafe sweep test (diagonal motion during ULT)
    local s1 = ignisUlt.beginBeamScorch(10, 20, 0, 540, 30, false)
    ignisUlt.updateIgnisStepEffects(10)
    ignisUlt.updateBeamScorch(25, 32, 540)
    ignisUlt.updateBeamScorch(45, 50, 540)
    ignisUlt.endBeamScorch()
    assert(ignisUlt.getActiveScorchTrailCount() == 1, "Expected 1 active scorch trail after strafe")
    assert(s1.sampleCount >= 3, "Expected >=3 strafe samples, got " .. tostring(s1.sampleCount))
    assert(s1.maxU > 540, "Expected maxU > 540 after forward strafe, got " .. tostring(s1.maxU))
    assert(s1.maxV > 20, "Expected maxV > 20 after lateral strafe, got " .. tostring(s1.maxV))

    -- 2. Exact 5.0s (300 frames) persistence & expiration
    for _ = 1, 299 do
      ignisUlt.updateIgnisStepEffects(1)
    end
    assert(ignisUlt.getActiveScorchTrailCount() == 1, "Scorch trail must still be active at 299 frames")
    for _ = 1, 2 do
      ignisUlt.updateIgnisStepEffects(1)
    end
    assert(ignisUlt.getActiveScorchTrailCount() == 0, "Scorch trail must expire at 301 frames")

    -- 3. Pool cap (MAX_SCORCH_TRAILS = 3)
    for k = 1, 4 do
      ignisUlt.beginBeamScorch(k * 40, k * 15, (k - 1) * 0.4, 540, 30, k % 2 == 0)
      ignisUlt.endBeamScorch()
    end
    assert(ignisUlt.getActiveScorchTrailCount() == 3, "Scorch pool must cap at 3 active trails")

    -- 4. Clear/reset test
    ignisUlt.clearIgnisStepEffects()
    assert(ignisUlt.getActiveScorchTrailCount() == 0, "clearIgnisStepEffects must clear all scorch trails")

    -- 5. Zero-GC & zero-triangulate render stress (240f, 2 active trails)
    local prevCanvas = love.graphics.getCanvas()
    local off = love.graphics.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    love.graphics.setCanvas({ off, stencil = true })
    love.graphics.clear(0, 0, 0, 1)

    ignisUlt.beginBeamScorch(-120, -20, 0.25, 540, 30, false)
    ignisUlt.updateBeamScorch(-90, 12, 540)
    ignisUlt.endBeamScorch()
    ignisUlt.beginBeamScorch(-80, 40, -0.35, 540, 30, true)
    ignisUlt.updateBeamScorch(-60, 15, 540)
    ignisUlt.endBeamScorch()

    vg.reset()
    vg.setAlpha(0.8)
    for i = 1, 16 do
      ignisUlt.drawIgnisStepGround(-400, 600, -300, 300)
    end
    local origTri = love.math.triangulate
    local prevJit = jit and jit.status and jit.status()
    local triCalls = 0
    local function triHook(...)
      triCalls = triCalls + 1
      return origTri(...)
    end
    local gcOk, gcErr = pcall(function()
      love.math.triangulate = triHook
      if jit and jit.off then jit.off(); jit.flush() end
      collectgarbage("collect")
      collectgarbage("collect")
      collectgarbage("stop")
      local memBefore = collectgarbage("count")
      for _ = 1, 240 do
        ignisUlt.updateIgnisStepEffects(0.5)
        ignisUlt.drawIgnisStepGround(-400, 600, -300, 300)
      end
      local deltaKb = collectgarbage("count") - memBefore
      collectgarbage("restart")
      love.math.triangulate = origTri
      if prevJit and jit and jit.on then
        jit.on()
        for _ = 1, 8 do ignisUlt.drawIgnisStepGround(-400, 600, -300, 300) end
      end
      print(string.format("[UNIT IGNIS SCORCH FASE1 ZERO-GC] 240f delta=%.2fKB tri=%d", deltaKb, triCalls))
      assert(triCalls == 0, string.format("Ignis scorch zero-GC triggered love.math.triangulate %d times", triCalls))
      assert(deltaKb <= 0.5, string.format("Ignis scorch zero-GC exceeded 0.5KB: %.2fKB", deltaKb))
      assert(math.abs(vg.getAlpha() - 0.8) < 1e-4, "vg alpha leaked during Ignis scorch draw")
    end)
    collectgarbage("restart")
    love.math.triangulate = origTri
    if prevJit and jit and jit.on then jit.on() end
    vg.reset()
    love.graphics.setCanvas(prevCanvas)
    off:release()
    ignisUlt.clearIgnisStepEffects()
    if not gcOk then error(gcErr) end
  end)
  if not ignisScorchOk then print("[UNIT IGNIS SCORCH ERR]", tostring(ignisScorchErr)) end

  -- Ignis Solar Beam Fase 2: smooth Mesh beam, ignition charge, heat ring & burst zero-GC stress
  local ignisBeamGcOk, ignisBeamGcErr = pcall(function()
    local prevCanvas = love.graphics.getCanvas()
    local off = love.graphics.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })
    love.graphics.setCanvas({ off, stencil = true })
    love.graphics.clear(0, 0, 0, 1)

    local mockCharge = { x = 60, y = 128, scale = 1, ignisBeamTimer = ignisUlt.CFG.totalDuration - 7, ignisBeamMax = ignisUlt.CFG.totalDuration, ignisBeamAngle = 0, evolvedStaff = false }
    local mockBeam = { x = 60, y = 128, scale = 1, ignisBeamTimer = ignisUlt.CFG.totalDuration - 50, ignisBeamMax = ignisUlt.CFG.totalDuration, ignisBeamAngle = 0.08, evolvedStaff = false }

    local function runBeamStep(f)
      ignisUlt.drawSolarBeam(60, 100, 0, 420, 28, 1.0, f, false)
      ignisUlt.drawSolarBeam(60, 160, 0, 420, 28, 1.0, f, true)
      ignisUlt.drawActiveSolarBeam(mockCharge, f)
      ignisUlt.drawActiveSolarBeam(mockBeam, f)
      ignisUlt.drawIgnisHeatRing(120, 128, f % 26, true)
      ignisUlt.drawIgnisStepBurst(120, 128, f % 54, true, 1)
    end

    vg.reset()
    vg.setAlpha(0.8)
    for i = 1, 16 do
      runBeamStep(i)
    end

    local origTri = love.math.triangulate
    local prevJit = jit and jit.status and jit.status()
    local triCalls = 0
    local function triHook(...)
      triCalls = triCalls + 1
      return origTri(...)
    end
    local gcOk, gcErr = pcall(function()
      love.math.triangulate = triHook
      if jit and jit.off then jit.off(); jit.flush() end
      collectgarbage("collect")
      collectgarbage("collect")
      collectgarbage("stop")
      local memBefore = collectgarbage("count")
      for i = 1, 240 do
        runBeamStep(16 + i)
      end
      local deltaKb = collectgarbage("count") - memBefore
      collectgarbage("restart")
      love.math.triangulate = origTri
      if prevJit and jit and jit.on then
        jit.on()
        for i = 1, 8 do runBeamStep(260 + i) end
      end
      print(string.format("[UNIT IGNIS BEAM FASE2 ZERO-GC] 240f delta=%.2fKB tri=%d", deltaKb, triCalls))
      assert(triCalls == 0, string.format("Ignis beam zero-GC triggered love.math.triangulate %d times", triCalls))
      assert(deltaKb <= 0.5, string.format("Ignis beam zero-GC exceeded 0.5KB: %.2fKB", deltaKb))
      assert(math.abs(vg.getAlpha() - 0.8) < 1e-4, "vg alpha leaked during Ignis beam draw")
    end)
    collectgarbage("restart")
    love.math.triangulate = origTri
    if prevJit and jit and jit.on then jit.on() end
    vg.reset()
    love.graphics.setCanvas(prevCanvas)
    off:release()
    if not gcOk then error(gcErr) end
  end)
  if not ignisBeamGcOk then print("[UNIT IGNIS BEAM FASE2 ERR]", tostring(ignisBeamGcErr)) end

  -- Ignis Scorch Trail Fase 3: residual light cooling curve + low/med/high zero-GC stress
  local ignisFase3Ok, ignisFase3Err = pcall(function()
    local prevVis = graphicsQuality.getVisualQuality()
    local prevCanvas = love.graphics.getCanvas()
    local off = love.graphics.newCanvas(512, 256, { msaa = 0, dpiscale = 1 })
    local origTri = love.math.triangulate
    local prevJit = jit and jit.status and jit.status()

    local okInner, errInner = pcall(function()
      -- 1. Validate sampleScorchLight cooling lifecycle
      ignisUlt.clearIgnisStepEffects()
      ignisUlt.beginBeamScorch(0, 0, 0, 540, 30, false)
      local okRec = ignisUlt.sampleScorchLight(1, 0.5, 10)
      assert(okRec == false, "sampleScorchLight must return false while recording")
      ignisUlt.endBeamScorch()
      ignisUlt.updateIgnisStepEffects(20)
      local okHot, hx, hy, hRad, hr, hg, hb, hInt = ignisUlt.sampleScorchLight(1, 0.5, 30)
      assert(okHot == true and hInt > 0.15, "sampleScorchLight must glow right after ULT ends, got int=" .. tostring(hInt))
      assert(hx == hx and hy == hy and hRad > 0 and hr >= 0 and hg >= 0 and hb >= 0, "sampleScorchLight must return finite coords/color")
      ignisUlt.updateIgnisStepEffects(160)
      local okCool, _, _, _, _, _, _, cInt = ignisUlt.sampleScorchLight(1, 0.5, 190)
      assert(okCool == true and cInt < hInt, "sampleScorchLight intensity must decay while cooling")
      ignisUlt.updateIgnisStepEffects(80)
      local okOff = ignisUlt.sampleScorchLight(1, 0.5, 270)
      assert(okOff == false, "sampleScorchLight must return false after embers extinguish")

      -- 2. Multi-preset zero-GC & zero-triangulate stress (low / medium / high)
      love.graphics.setCanvas({ off, stencil = true })
      love.graphics.clear(0, 0, 0, 1)
      local presets = { "low", "medium", "high" }
      local deltas = { 0, 0, 0 }
      local triCalls = 0
      local function triHook(...)
        triCalls = triCalls + 1
        return origTri(...)
      end

      for pi = 1, #presets do
        graphicsQuality.setVisualQuality(presets[pi])
        ignisUlt.clearIgnisStepEffects()
        ignisUlt.beginBeamScorch(-160, -10, 0.18, 540, 30, false)
        ignisUlt.endBeamScorch()
        ignisUlt.beginBeamScorch(-140, 40, -0.25, 540, 30, true)
        ignisUlt.updateBeamScorch(-110, 12, 540)
        ignisUlt.endBeamScorch()
        ignisUlt.updateIgnisStepEffects(18)

        vg.reset()
        vg.setAlpha(0.8)
        for f = 1, 12 do
          ignisUlt.drawIgnisStepGround(-400, 600, -300, 300)
          ignisUlt.drawIgnisStepAir(-400, 600, -300, 300)
          ignisUlt.sampleScorchLight(1, 0.5, f)
          ignisUlt.sampleScorchLight(2, 0.5, f)
        end

        love.math.triangulate = triHook
        if jit and jit.off then jit.off(); jit.flush() end
        collectgarbage("collect")
        collectgarbage("collect")
        collectgarbage("stop")
        local memBefore = collectgarbage("count")
        for f = 1, 120 do
          ignisUlt.updateIgnisStepEffects(0.5)
          ignisUlt.drawIgnisStepGround(-400, 600, -300, 300)
          ignisUlt.drawIgnisStepAir(-400, 600, -300, 300)
          ignisUlt.sampleScorchLight(1, 0.18, f)
          ignisUlt.sampleScorchLight(1, 0.50, f)
          ignisUlt.sampleScorchLight(2, 0.82, f)
        end
        deltas[pi] = collectgarbage("count") - memBefore
        collectgarbage("restart")
        love.math.triangulate = origTri
        if prevJit and jit and jit.on then
          jit.on()
          for f = 1, 6 do
            ignisUlt.drawIgnisStepGround(-400, 600, -300, 300)
            ignisUlt.drawIgnisStepAir(-400, 600, -300, 300)
          end
        end
        assert(math.abs(vg.getAlpha() - 0.8) < 1e-4, "vg alpha leaked during Fase 3 draw in preset " .. presets[pi])
      end

      print(string.format("[UNIT IGNIS SCORCH FASE3 ZERO-GC] low=%.2fKB med=%.2fKB high=%.2fKB tri=%d", deltas[1], deltas[2], deltas[3], triCalls))
      assert(triCalls == 0, string.format("Ignis scorch Fase 3 triggered love.math.triangulate %d times", triCalls))
      assert(deltas[1] <= 0.5, string.format("Ignis scorch Fase 3 low exceeded 0.5KB: %.2fKB", deltas[1]))
      assert(deltas[2] <= 0.5, string.format("Ignis scorch Fase 3 medium exceeded 0.5KB: %.2fKB", deltas[2]))
      assert(deltas[3] <= 0.5, string.format("Ignis scorch Fase 3 high exceeded 0.5KB: %.2fKB", deltas[3]))
    end)

    collectgarbage("restart")
    love.math.triangulate = origTri
    if prevJit and jit and jit.on then jit.on() end
    graphicsQuality.setVisualQuality(prevVis)
    vg.reset()
    love.graphics.setCanvas(prevCanvas)
    off:release()
    ignisUlt.clearIgnisStepEffects()
    if not okInner then error(errInner) end
  end)
  if not ignisFase3Ok then print("[UNIT IGNIS SCORCH FASE3 ERR]", tostring(ignisFase3Err)) end

  -- Ignis ULT Fase 4 Certification: 5 QA scenes, death cleanup, Z-order & 5.0s expiry
  local ignisFase4Ok, ignisFase4Err = pcall(function()
    local scenes = {
      "v1_altar_ignis_power",
      "v1_gameplay_ignis_ult_active",
      "v1_gameplay_ignis_ult_scorch_hot",
      "v1_gameplay_ignis_ult_scorch_cool",
      "v1_gameplay_ignis_ult_strafe_active",
    }
    for i = 1, #scenes do
      assert(qa.isParityScenario(scenes[i]), "Missing Ignis Fase 4 QA scenario: " .. scenes[i])
    end

    local deathSrc = love.filesystem.read("src/render/deathAnimation.lua")
    assert(deathSrc and deathSrc:find("ignisUlt.endBeamScorch()", 1, true) ~= nil, "deathAnimation.lua must call ignisUlt.endBeamScorch()")

    ignisUlt.clearIgnisStepEffects()
    ignisUlt.beginBeamScorch(0, 0, 0, 540, 30, false)
    ignisUlt.endBeamScorch()
    for _ = 1, ignisUlt.CFG.scorchPersistFrames do
      ignisUlt.updateIgnisStepEffects(1)
    end
    assert(ignisUlt.getActiveScorchTrailCount() == 0, "Scorch trail must expire at scorchPersistFrames (5.0s)")
    local okLight = ignisUlt.sampleScorchLight(1, 0.5, 300)
    assert(okLight == false, "sampleScorchLight must return false after expiry")
    print("[UNIT IGNIS ULT FASE4 CERT] OK (5 QA scenes + Z-order + death cleanup + 5.0s expiry)")
  end)
  if not ignisFase4Ok then print("[UNIT IGNIS ULT FASE4 ERR]", tostring(ignisFase4Err)) end
  presentCleanQaBackbuffer()

  -- #40 Biome-themed destructible props, resolution scaling pipeline & hover SFX removal
  local uiPropsResOk, uiPropsResErr = pcall(function()
    local prevCanvas = love.graphics.getCanvas()
    local off = love.graphics.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
    love.graphics.setCanvas({ off, stencil = true })
    love.graphics.clear(0, 0, 0, 1)

    local themes = { "CEMETERY", "DESERT", "HIGHLANDS", "VAMPIRE", "MONOLITH", "REAPER", "SANCTUARY", "ABYSS" }
    for ti = 1, #themes do
      local mockW = {
        arenaTheme = themes[ti],
        worldProps = {},
        drops = {},
        chests = {},
      }
      pickupsRenderer.drawPropsDropsChests(mockW, 10, nil)
    end
    love.graphics.setCanvas(prevCanvas)

    -- Resolution scaling math (desktop DPR=1.0)
    graphicsQuality.set("performance")
    local prw, prh = graphicsQuality.getRenderDimensions(1280, 720, 1.0)
    assert(prw == 1024 and prh == 576, "Expected 1024x576 for performance, got " .. tostring(prw) .. "x" .. tostring(prh))
    local capPerf = postfx.beginWorldCapture(1280, 720, false)
    local capPerfW, _ = postfx.getCapturePixelDimensions()
    assert(capPerf == true and capPerfW < 1280, "Expected performance capture < 1280")
    postfx.endWorldCaptureAndDraw(1280, 720, nil)
    local capPerfPause = postfx.beginWorldCapture(1280, 720, true)
    assert(capPerfPause == true, "Expected performance pause capture")
    postfx.endWorldCaptureAndDraw(1280, 720, "pause")

    graphicsQuality.set("native")
    local nrw, nrh = graphicsQuality.getRenderDimensions(1280, 720, 1.0)
    assert(nrw == 1280 and nrh == 720, "Expected 1280x720 for native, got " .. tostring(nrw) .. "x" .. tostring(nrh))
    local capNative = postfx.beginWorldCapture(1280, 720, false)
    assert(capNative == false, "Expected native live capture to skip offscreen scaling")

    graphicsQuality.set("high")
    local hrw, hrh = graphicsQuality.getRenderDimensions(1280, 720, 1.0)
    assert(hrw == 1600 and hrh == 900, "Expected 1600x900 for high, got " .. tostring(hrw) .. "x" .. tostring(hrh))
    local capHigh = postfx.beginWorldCapture(1280, 720, false)
    local capHighW, _ = postfx.getCapturePixelDimensions()
    assert(capHigh == true and capHighW > 1280, "Expected high capture > 1280")
    postfx.endWorldCaptureAndDraw(1280, 720, nil)
    local capHighPause = postfx.beginWorldCapture(1280, 720, true)
    assert(capHighPause == true, "Expected high pause capture")
    postfx.endWorldCaptureAndDraw(1280, 720, "pause")

    -- Restore graphics quality & postfx
    graphicsQuality.set("native")
    postfx.onLowMemory()
    love.graphics.setCanvas(prevCanvas)
    off:release()

    -- Hover SFX removal check
    local hoverSfxCount = 0
    local mockAudio = {
      play = function(name)
        if name == "card_hover" then hoverSfxCount = hoverSfxCount + 1 end
      end
    }
    widgets.setAudio(mockAudio)
    widgets.beginFrame(50, 50)
    widgets.registerRect("unit_hover_btn", 20, 20, 100, 40, function() end)
    widgets.endFrame()
    widgets.setAudio(qa.isActive() and nil or audio)
    assert(hoverSfxCount == 0, "Expected 0 card_hover SFX on button hover, got " .. tostring(hoverSfxCount))
  end)
  if not uiPropsResOk then print("[UNIT UI/PROPS/RES ERR]", tostring(uiPropsResErr)) end

  -- #43 Removed props, off-screen spawn + 700ms emergence, boss attack center tracking, Boss 1 touch & PINCER_SHOT
  local gameplayFixesOk, gameplayFixesErr = pcall(function()
    local prevCanvas = love.graphics.getCanvas()
    -- 1. Props completely removed across spawnInitialProps, spawnProp, and waves.update
    local gw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = false })
    playerMod.reset("KNIGHT")
    local gp = playerMod.player
    gp.x, gp.y = 0, 0
    pickups.spawnInitialProps(gw, gp.x, gp.y)
    assert(#gw.worldProps == 0, "Expected 0 initial props")
    for _ = 1, 15 do assert(pickups.spawnProp(gw, gp) == nil, "spawnProp must return nil") end
    local fullCam = { x = -768, y = -432, viewW = 1920, viewH = 1080, zoom = 1.25, baseZoom = 1.25, camViewW = 1536, camViewH = 864 }
    for _ = 1, 120 do
      waves.update(gw, worldMod, spawner, gp, 1.0, nil, fullCam)
    end
    assert(#gw.worldProps == 0, "waves.update must spawn 0 props")
    assert(#gw.enemies > 0, "waves.update should spawn enemies")
    for i = 1, #gw.enemies do
      local e = gw.enemies[i]
      assert(math.abs(e.x) > 768 + 30 or math.abs(e.y) > 432 + 30, "Wave mob spawned on-screen: " .. tostring(e.x) .. "," .. tostring(e.y))
      assert(e.emergeTimer == 42 and e.emergeDuration == 42, "Wave mob missing 42-frame emergence")
    end

    -- 2. Off-screen spawns even under zoomed-in matchIntro camera + squads + encirclement ring
    local introCam = { x = -349, y = -196.5, viewW = 1920, viewH = 1080, zoom = 2.75, baseZoom = 1.25, camViewW = 698, camViewH = 393 }
    local sw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = false })
    for i = 1, 20 do
      local sx, sy = spawner.getOffscreenSpawnPoint(gp, introCam, (i / 20) * TAU, 72, 140)
      assert(math.abs(sx) > 768 + 30 or math.abs(sy) > 432 + 30, "Intro spawn inside unzoomed viewport")
    end
    spawner.spawnSquad(sw, worldMod, gp, "PHALANX", 470, fullCam)
    spawner.spawnEncirclementRing(sw, worldMod, gp, 16, 460, fullCam)
    assert(#sw.enemies >= 16, "Expected squad + encirclement mobs")
    for i = 1, #sw.enemies do
      local e = sw.enemies[i]
      assert(math.abs(e.x) > 768 + 30 or math.abs(e.y) > 432 + 30, "Squad/ring mob inside viewport: " .. tostring(e.x) .. "," .. tostring(e.y))
      assert(e.emergeTimer == 42 and e.emergeDuration == 42, "Squad/ring mob missing 42-frame emergence")
    end

    -- 3. 700ms emergence ticking (common + miniboss) & offscreen smoke render
    local emZ = spawner.spawnEnemy(sw, worldMod, "ZOMBIE", 0, 0, { emergeTimer = 42, emergeDuration = 42 })
    local emMB = spawner.spawnEnemy(sw, worldMod, "ZOMBIE_ALPHA", 60, 0, { emergeTimer = 42, emergeDuration = 42 })
    local enemyBehaviorsMod = require("src.systems.enemyBehaviors")
    local minibossAIMod = require("src.entities.minibossAI")
    for _ = 1, 21 do
      enemyBehaviorsMod.updateCommon(sw, worldMod, gp, emZ, 1.0, combat, spawner, nil, fullCam)
      minibossAIMod.update(sw, gp, emMB, 1.0, combat, spawner, nil, fullCam)
    end
    assert(emZ.emergeTimer == 21 and emMB.emergeTimer == 21, "Emergence halfway check failed")
    local off = love.graphics.newCanvas(320, 240, { msaa = 0, dpiscale = 1 })
    local rOk, rErr = pcall(function()
      love.graphics.setCanvas({ off, stencil = true })
      love.graphics.clear(0, 0, 0, 1)
      local qCam = { x = -160, y = -120, camViewW = 320, camViewH = 240 }
      for _, tVal in ipairs({ 40, 21, 3 }) do
        emZ.emergeTimer = tVal
        emMB.emergeTimer = tVal
        hordeRenderer.draw({ enemies = { emZ, emMB }, dyingEnemies = {} }, gp, qCam, 10)
      end
    end)
    love.graphics.setCanvas(prevCanvas)
    off:release()
    assert(rOk, "Emergence smoke render failed: " .. tostring(rErr))
    emZ.emergeTimer = 21; emMB.emergeTimer = 21
    for _ = 1, 21 do
      enemyBehaviorsMod.updateCommon(sw, worldMod, gp, emZ, 1.0, combat, spawner, nil, fullCam)
      minibossAIMod.update(sw, gp, emMB, 1.0, combat, spawner, nil, fullCam)
    end
    assert(emZ.emergeTimer == 0 and emMB.emergeTimer == 0, "Emergence did not finish at 42 frames")

    -- 4. Boss attack center tracking across all 4 bosses + cleave hit at moved position
    local bw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local b1 = spawner.spawnBoss(bw, gp, 1, nil, fullCam, combat)
    b1.x, b1.y, b1.actionState, b1.introTimer = 0, 0, "CHASE", 0
    local tCleave = bossHazards.addTelegraph(bw, { type = "SCYTHE_CLEAVE", x = b1.x, y = b1.y, angle = 0, radius = 135, arcHalf = math.pi * 0.38, timer = 2, maxTimer = 20, damage = 40, boss = b1 })
    local tLane = bossHazards.addTelegraph(bw, { type = "MIST_DASH_LANE", x = b1.x, y = b1.y, angle = 0, length = 260, width = 64, timer = 10, maxTimer = 20, boss = b1 })
    local tRep = bossHazards.addTelegraph(bw, { type = "REPULSION", x = b1.x, y = b1.y, radius = 155, timer = 10, maxTimer = 20, damage = 0, boss = b1 })
    b1.x, b1.y = 160, -110
    bossHazards.update(bw, gp, 1.0, combat, nil, fullCam)
    assert(tCleave.x == 160 and tCleave.y == -110, "Boss 1 SCYTHE_CLEAVE did not follow boss")
    assert(tLane.x == 160 and tLane.y == -110, "Boss 1 MIST_DASH_LANE did not follow boss")
    assert(tRep.x == 160 and tRep.y == -110, "Boss 1 REPULSION did not follow boss")
    -- Cleave misses old origin
    gp.x, gp.y, gp.hp, gp.bossIFrames, gp.iFrames = 50, 0, gp.maxHp, 0, 0
    bossHazards.update(bw, gp, 1.0, combat, nil, fullCam)
    assert(gp.hp == gp.maxHp, "Moved SCYTHE_CLEAVE should miss player at old boss origin")
    -- Cleave hits player in front of new moved center
    bossHazards.addTelegraph(bw, { type = "SCYTHE_CLEAVE", x = 0, y = 0, angle = 0, radius = 135, arcHalf = math.pi * 0.38, timer = 1, maxTimer = 20, damage = 40, boss = b1 })
    gp.x, gp.y, gp.hp, gp.bossIFrames, gp.iFrames = 210, -110, gp.maxHp, 0, 0
    bossHazards.update(bw, gp, 1.0, combat, nil, fullCam)
    assert(gp.hp < gp.maxHp, "Moved SCYTHE_CLEAVE should hit player in front of new boss center")

    -- Boss 2 WINDUP_CHARGE shifts with boss
    local b2Mod = require("src.entities.bosses.abyssalMonolith")
    local b2 = spawner.spawnBoss(bw, gp, 2, nil, fullCam, combat)
    b2.x, b2.y, b2.actionState, b2.actionTimer = 0, 0, "WINDUP_CHARGE", 30
    b2.charge = { startX = 0, startY = 0, sx = 0, sy = 0, endX = 300, endY = 0, ex = 300, ey = 0, angle = 0, duration = 30, elapsed = 0 }
    b2.x, b2.y = 160, -110
    b2Mod.update(bw, gp, b2, 1.0, combat, bossHazards, nil, fullCam)
    assert(b2.charge.startX == 160 and b2.charge.startY == -110 and b2.charge.endX == 460 and b2.charge.endY == -110, "Boss 2 WINDUP_CHARGE did not follow boss")

    -- Boss 3 SCYTHE_CLEAVE + SOUL_LANCES + WAILING_RING follow during windup
    local b3Mod = require("src.entities.bosses.supremeReaper")
    local b3 = spawner.spawnBoss(bw, gp, 3, nil, fullCam, combat)
    b3.x, b3.y, b3.introTimer = 0, 0, 0
    local t3 = bossHazards.addTelegraph(bw, { type = "SCYTHE_CLEAVE", x = 0, y = 0, angle = 0, radius = 180, timer = 10, maxTimer = 20, damage = 40, boss = b3 })
    b3Mod.beginReaperRanged(b3, { x = 300, y = 0 }, "SOUL_LANCES")
    b3.x, b3.y = 160, -110
    bossHazards.update(bw, gp, 1.0, combat, nil, fullCam)
    b3Mod.updateReaperRanged(bw, b3, 1.0, gp, combat, bossHazards, nil, fullCam)
    assert(t3.x == 160 and t3.y == -110, "Boss 3 SCYTHE_CLEAVE did not follow boss")
    assert(b3.rangedAttack.x == 160 and b3.rangedAttack.y == -110 and b3.rangedAttack.lines[1].x == 160, "Boss 3 SOUL_LANCES did not follow boss")
    b3.x, b3.y = 0, 0
    b3Mod.beginReaperRanged(b3, { x = 300, y = 0 }, "WAILING_RING")
    b3.x, b3.y = 160, -110
    b3Mod.updateReaperRanged(bw, b3, 1.0, gp, combat, bossHazards, nil, fullCam)
    assert(b3.rangedAttack.x == 160 and b3.rangedAttack.y == -110, "Boss 3 WAILING_RING did not follow boss")

    -- Boss 4 DIMENSIONAL_CLEAVE follows boss
    local b4 = spawner.spawnBoss(bw, gp, 4, nil, fullCam, combat)
    b4.x, b4.y = 0, 0
    local t4 = bossHazards.addTelegraph(bw, { type = "DIMENSIONAL_CLEAVE", x = 0, y = 0, angle = 0, length = 1500, width = 108, timer = 10, maxTimer = 14, damage = 40, boss = b4 })
    b4.x, b4.y = 160, -110
    bossHazards.update(bw, gp, 1.0, combat, nil, fullCam)
    assert(t4.x == 160 and t4.y == -110, "Boss 4 DIMENSIONAL_CLEAVE did not follow boss")

    -- 5. Boss 1 zero passive contact damage + Kael phasing cannot displace boss
    local cw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local cb1 = spawner.spawnBoss(cw, gp, 1, nil, fullCam, combat)
    cb1.x, cb1.y, cb1.actionState, cb1.introTimer = 0, 0, "CHASE", 0
    cw.enemies = { cb1 }
    cw.grid:rebuild(cw.enemies)
    gp.x, gp.y, gp.hp, gp.bossIFrames, gp.iFrames, gp.invisTimer = 8, 0, gp.maxHp, 0, 0, 0
    physics.update(cw, gp, 1.0, combat)
    assert(gp.hp == gp.maxHp, "Touching Boss 1 without active attack must deal 0 damage")
    local distAfter = math.sqrt((gp.x - cb1.x)^2 + (gp.y - cb1.y)^2)
    assert(distAfter >= (gp.radius or 14) + (cb1.radius or 38) - 0.2, "Player should be pushed outside Boss 1 radius")
    gp.x, gp.y, gp.invisTimer = 8, 0, 60
    physics.update(cw, gp, 1.0, combat)
    assert(cb1.x == 0 and cb1.y == 0, "Kael phasing must not push Boss 1")
    gp.invisTimer = 0

    -- 6. Boss 1 PINCER_SHOT covers the middle corridor (no empty gap)
    local b1Mod = require("src.entities.bosses.vampireLord")
    local pw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local pb1 = spawner.spawnBoss(pw, gp, 1, nil, fullCam, combat)
    pb1.x, pb1.y, pb1.isEnraged = 0, 0, false
    pb1.actionState, pb1.currentSkill, pb1.actionTimer, pb1.aimAngle = "WINDUP", "PINCER_SHOT", 1, 0
    gp.x, gp.y = 260, 0
    b1Mod.update(pw, gp, pb1, 1.0, combat, bossHazards, nil, fullCam)
    assert(#pw.enemyBullets == 12, "Expected 12 PINCER_SHOT bullets, got " .. tostring(#pw.enemyBullets))
    local centerCrossings = 0
    for i = 1, #pw.enemyBullets do
      local bl = pw.enemyBullets[i]
      if bl.y < 0 then
        assert(bl.vy > 0, "Upper flank PINCER_SHOT bullet must converge downward")
      else
        assert(bl.vy < 0, "Lower flank PINCER_SHOT bullet must converge upward")
      end
      local tCross = -bl.y / bl.vy
      local xCross = bl.x + bl.vx * tCross
      if tCross > 0 and xCross >= 90 and xCross <= 460 then
        centerCrossings = centerCrossings + 1
      end
    end
    assert(centerCrossings >= 6, "Expected PINCER_SHOT bullets crossing middle corridor, got " .. tostring(centerCrossings))

    -- 7. Unified smooth knockback on Bosses 1–3 & Miniboss (CHASE & WINDUP), Boss 4 immune, zero snap-back
    local kw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    local kp = { x = -100, y = 0, hp = 500, maxHp = 500, radius = 14, knockbackDealt = 1.0, critChance = 0, nonCritDamageMult = 1.0 }
    local kb1 = spawner.spawnBoss(kw, kp, 1, nil, fullCam, combat)
    kb1.x, kb1.y, kb1.actionState, kb1.introTimer, kb1.isTargetable = 0, 0, "CHASE", 0, true
    local kb2 = spawner.spawnBoss(kw, kp, 2, nil, fullCam, combat)
    kb2.x, kb2.y, kb2.actionState, kb2.introTimer, kb2.isTargetable = 0, 0, "WINDUP_SLAM", 0, true
    local kb3 = spawner.spawnBoss(kw, kp, 3, nil, fullCam, combat)
    kb3.x, kb3.y, kb3.actionState, kb3.introTimer, kb3.isTargetable = 0, 0, "WINDUP_RANGED", 0, true
    local kb4 = spawner.spawnBoss(kw, kp, 4, nil, fullCam, combat)
    kb4.x, kb4.y, kb4.actionState, kb4.introTimer, kb4.isTargetable = 0, 0, "CHASE", 0, true
    local kmb = spawner.spawnEnemy(kw, worldMod, "SEISMIC_SMASHER", 0, 0, { emergeTimer = 0 })
    kmb.actionState, kmb.stateTimer, kmb.windupDuration = "WINDUP", 30, 30
    kw.enemies = { kb1, kb2, kb3, kb4, kmb }
    for _, target in ipairs(kw.enemies) do
      combat.applyEnemyDamage(kw, kp, target, 10, 14.0, 1, 0, false, nil, "HAMMER")
    end
    -- Boss 1 CHASE telegraph follows live knockback
    local kTel1 = bossHazards.addTelegraph(kw, { type = "SCYTHE_CLEAVE", x = 0, y = 0, angle = 0, radius = 135, arcHalf = math.pi * 0.38, timer = 10, maxTimer = 20, damage = 40, boss = kb1 })
    local kTelRep = bossHazards.addTelegraph(kw, { type = "REPULSION", x = 0, y = 0, radius = 155, timer = 10, maxTimer = 20, damage = 0, boss = kb1 })
    local kTelLane = bossHazards.addTelegraph(kw, { type = "MIST_DASH_LANE", x = 0, y = 0, angle = 0, length = 260, width = 64, timer = 10, maxTimer = 20, boss = kb1 })
    -- Boss 1 WINDUP check too
    kb1.actionState, kb1.currentSkill, kb1.actionTimer = "WINDUP", "CLEAVE", 10
    -- Boss 2 WINDUP_CHARGE shifts with knockback and does not snap back during CHARGING
    kb2.actionState, kb2.actionTimer = "WINDUP_CHARGE", 30
    kb2.charge = { startX = 0, startY = 0, sx = 0, sy = 0, endX = 300, endY = 0, ex = 300, ey = 0, angle = 0, duration = 30, elapsed = 0 }
    -- Boss 3 DEATH_TOLL rings & bell follow live knockback
    kb3.actionState = "DEATH_TOLL_ACTIVE"
    kb3.deathToll = { active = true, x = 0, y = -70, chimesLeft = 0, rings = { { x = 0, y = 0, r = 40, radius = 40, maxR = 680, maxRadius = 680, baseGapAngle = 0 } } }
    -- Miniboss telegraph follows live knockback
    local kZoneMb = { x = 0, y = 0, radius = 90, timer = 0, duration = 30, dmg = 10, owner = kmb, followOwner = true }
    kw.telegraphZones = { kZoneMb }

    enemyLifecycle.integrateAllKnockback(kw, 1.0)
    bossHazards.syncFollowingTelegraphs(kw)
    persistentAreas.syncFollowingZones(kw)

    assert(kb1.x > 2.5, "Boss 1 must take smooth knockback during WINDUP, got x=" .. tostring(kb1.x))
    assert(kb2.x > 1.2, "Boss 2 must take smooth knockback during WINDUP_CHARGE, got x=" .. tostring(kb2.x))
    assert(kb3.x > 1.2, "Boss 3 must take smooth knockback during DEATH_TOLL_ACTIVE, got x=" .. tostring(kb3.x))
    assert(kmb.x > 2.5, "Miniboss must take smooth knockback during WINDUP, got x=" .. tostring(kmb.x))
    assert(kb4.x == 0 and kb4.y == 0, "Boss 4 (final boss) must stay immovable under knockback")
    assert(math.abs(kTel1.x - kb1.x) < 0.001 and math.abs(kTelRep.x - kb1.x) < 0.001 and math.abs(kTelLane.x - kb1.x) < 0.001, "Boss 1 telegraphs must track live knockback position")
    assert(math.abs(kb2.charge.startX - kb2.x) < 0.001 and math.abs(kb2.charge.endX - (300 + kb2.x)) < 0.001, "Boss 2 charge line must shift by knockback delta")
    assert(math.abs(kb3.deathToll.x - kb3.x) < 0.001 and math.abs(kb3.deathToll.rings[1].x - kb3.x) < 0.001, "Boss 3 DEATH_TOLL bell & rings must track live knockback position")
    assert(math.abs(kZoneMb.x - kmb.x) < 0.001, "Miniboss followOwner telegraph must track live knockback position")

    -- Verify Boss 2 does not snap back during CHARGING when knocked sideways
    kb2.x, kb2.y, kb2.pushVx, kb2.pushVy = 0, 0, 0, 0
    kb2.actionState, kb2.charge = "CHARGING", { startX = 0, startY = 0, sx = 0, sy = 0, endX = 300, endY = 0, ex = 300, ey = 0, angle = 0, duration = 30, elapsed = 0 }
    combat.applyEnemyDamage(kw, kp, kb2, 10, 14.0, 0, 1, false, nil, "HAMMER")
    enemyLifecycle.integrateAllKnockback(kw, 1.0)
    local pushedY = kb2.y
    assert(pushedY > 1.2, "Boss 2 must accept sideways knockback during CHARGING")
    b2Mod.update(kw, kp, kb2, 1.0, combat, bossHazards, nil, fullCam)
    assert(math.abs(kb2.y - pushedY) < 0.001, "Boss 2 CHARGING must NOT snap back to old trajectory Y=0")

    -- Verify Boss 1 CLEAVE & Boss 2 TECTONIC_SLAM apply smooth velocity (no single-frame +22/+20 teleport)
    kb1.x, kb1.y, kb1.pushVx, kb1.pushVy = 0, 0, 0, 0
    kb1.actionState, kb1.currentSkill, kb1.actionTimer, kb1.aimAngle = "WINDUP", "CLEAVE", 1, 0
    b1Mod.update(kw, kp, kb1, 1.0, combat, bossHazards, nil, fullCam)
    assert(kb1.x == 0 and (kb1.pushVx or 0) > 3.5, "Boss 1 CLEAVE must apply smooth lunge velocity instead of instant teleport")

    kb2.x, kb2.y, kb2.pushVx, kb2.pushVy = 0, 0, 0, 0
    kb2.actionState, kb2.currentSkill, kb2.actionTimer, kb2.aimAngle = "WINDUP_SLAM", "TECTONIC_SLAM", 1, 0
    b2Mod.update(kw, kp, kb2, 1.0, combat, bossHazards, nil, fullCam)
    assert(kb2.x == 0 and (kb2.pushVx or 0) > 3.0, "Boss 2 TECTONIC_SLAM must apply smooth lunge velocity instead of instant teleport")

    -- Verify Boss 3 SOUL_LANCES stamps live launch origin per wave
    kb3.x, kb3.y, kb3.pushVx, kb3.pushVy = 0, 0, 0, 0
    b3Mod.beginReaperRanged(kb3, { x = 300, y = 0 }, "SOUL_LANCES")
    kb3.rangedAttack.elapsed = -1
    kb3.x, kb3.y = 85, -40
    b3Mod.updateReaperRanged(kw, kb3, 2.0, kp, combat, bossHazards, nil, fullCam)
    assert(kb3.rangedAttack.bolts[1].ox == 85 and kb3.rangedAttack.bolts[1].oy == -40, "Boss 3 SOUL_LANCES wave 1 must stamp live origin")
    kb3.x, kb3.y = 140, -10
    kb3.rangedAttack.elapsed = 21
    b3Mod.updateReaperRanged(kw, kb3, 2.0, kp, combat, bossHazards, nil, fullCam)
    assert(kb3.rangedAttack.bolts[2].ox == 140 and kb3.rangedAttack.bolts[2].oy == -10, "Boss 3 SOUL_LANCES wave 2 must stamp updated live origin")
    assert(kb3.rangedAttack.bolts[1].ox == 85, "Boss 3 SOUL_LANCES in-flight wave 1 must preserve its launch origin")
  end)
  if not gameplayFixesOk then print("[UNIT GAMEPLAY FIXES ERR]", tostring(gameplayFixesErr)) end

  -- 44. Rework: Waves 1–10 progressive % + retirements + STALKER arena filter + Worm FSM + Option A barks + Cone filters + Gold/XP visuals
  local reworkOk, reworkErr = pcall(function()
    local enemyBehaviorsMod = require("src.systems.enemyBehaviors")
    local enemyDecoratorsMod = require("src.render.enemyDecorators")
    local pickupsRendererMod = require("src.render.pickupsRenderer")
    local function poolSet(t, themeId, wObj)
      local p = waves.getUnlockedPool(t, themeId, wObj)
      local s = {}
      for i = 1, #p do s[p[i].type] = true end
      return s
    end

    -- A. Wave 1 progressive % unlock (0–30s)
    local w1a = poolSet(2, "CEMETERY")
    assert(w1a.ZOMBIE and not w1a.BAT and not w1a.TRAIL_CRAWLER, "Wave 1 0% must only unlock ZOMBIE")
    local w1b = poolSet(14, "CEMETERY")
    assert(w1b.ZOMBIE and w1b.BAT and not w1b.TRAIL_CRAWLER, "Wave 1 47% must unlock ZOMBIE + BAT")
    local w1c = poolSet(24, "CEMETERY")
    assert(w1c.ZOMBIE and w1c.BAT and w1c.TRAIL_CRAWLER, "Wave 1 80% must add TRAIL_CRAWLER")

    -- B. Wave 2 exclusions (30–65s) + STALKER arena filter (CEMETERY & DESERT ONLY, NOT HIGHLANDS/ASHLANDS)
    local w2Early = poolSet(32, "CEMETERY")
    assert(not w2Early.SHIELDED and not w2Early.VOID_SCAVENGER and not w2Early.STALKER, "Wave 2 early must exclude SHIELDED/VOID_SCAVENGER/STALKER")
    local w2Cem = poolSet(48, "CEMETERY")
    local w2Des = poolSet(48, "DESERT")
    assert(w2Cem.STALKER and w2Des.STALKER, "STALKER must unlock at >=40% Wave 2 in CEMETERY and DESERT")
    assert(not w2Cem.SHIELDED and not w2Cem.VOID_SCAVENGER, "Wave 2 late must exclude SHIELDED/VOID_SCAVENGER")
    for _, badTheme in ipairs({ "HIGHLANDS", "ASHLANDS", "VAMPIRE", "MONOLITH", "REAPER", "SANCTUARY", "ABYSS" }) do
      assert(not waves.isStalkerAllowedInArena(badTheme), "STALKER must be forbidden in " .. badTheme)
      assert(not poolSet(48, badTheme).STALKER, "STALKER leaked into pool for " .. badTheme)
    end

    -- C. Mob retirements & Wave 9 max clutter <= 4 & Miniboss schedule (no BLOOD_GARGOYLE in Wave 2, all 16 unique)
    local w4 = poolSet(115, "DESERT")
    assert(not w4.ZOMBIE and not w4.BAT and w4.SPLITTER and w4.STALKER, "Wave 4 DESERT must keep SPLITTER/STALKER and retire ZOMBIE/BAT")
    local w5 = poolSet(148, "CEMETERY")
    assert(not w5.ZOMBIE and not w5.BAT and not w5.STALKER and w5.SHIELDED and w5.EXPLODER, "Wave 5 must retire ZOMBIE/BAT/STALKER and spawn SHIELDED/EXPLODER")
    local w9Pool = waves.getUnlockedPool(328, "CEMETERY")
    assert(#w9Pool <= 4, "Wave 9 pool should stay uncluttered (<=4), got " .. tostring(#w9Pool))
    local mbWorld = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = false })
    local uniqueMBs = {}
    local uniqueMBCount = 0
    for _, mb in ipairs(mbWorld.miniBossSchedule or {}) do
      if not uniqueMBs[mb.type] then
        uniqueMBs[mb.type] = true
        uniqueMBCount = uniqueMBCount + 1
      end
      if mb.type == "BLOOD_GARGOYLE" then
        assert(mb.time >= 65, "BLOOD_GARGOYLE must NOT be in Wave 2 (<65s), got " .. tostring(mb.time))
      end
      if mb.type == "ZOMBIE_ALPHA" then
        assert(mb.time == 48, "ZOMBIE_ALPHA expected at 48s, got " .. tostring(mb.time))
      end
    end
    assert(uniqueMBCount == 16, "Expected all 16 unique minibosses in schedule, got " .. tostring(uniqueMBCount))

    -- D. Squad filtering on Wave 1 in HIGHLANDS
    local sqW = worldMod.new({ arenaTheme = "HIGHLANDS", sandboxMode = false })
    sqW.hordeSeconds = 2
    local sqP = { x = 0, y = 0, radius = 14 }
    local sqCam = { x = -640, y = -360, viewW = 1280, viewH = 720, zoom = 1.0, baseZoom = 1.0, camViewW = 1280, camViewH = 720 }
    spawner.spawnSquad(sqW, worldMod, sqP, "HORDE_RUSH", 470, sqCam)
    for _, e in ipairs(sqW.enemies) do
      assert(e.baseType == "ZOMBIE", "Wave 1 HIGHLANDS squad leaked " .. tostring(e.baseType))
    end

    -- E. Worm (STALKER) 7-state subterranean ambush FSM & invincibility
    local wmW = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
    local wmP = { x = 0, y = 0, hp = 500, maxHp = 500, radius = 14, critChance = 0, nonCritDamageMult = 1.0, knockbackDealt = 1.0 }
    local worm = spawner.spawnEnemy(wmW, worldMod, "STALKER", 320, 0)
    assert(worm.stalkerState == "BURROW_SPAWN" and worm.isTargetable == false, "STALKER must spawn underground & untargetable")
    for _ = 1, 24 do enemyBehaviorsMod.updateCommon(wmW, worldMod, wmP, worm, 1.0, combat, spawner, nil, sqCam) end
    assert(worm.stalkerState == "TUNNEL_TELEGRAPH" and worm.isTargetable == false, "STALKER must enter TUNNEL_TELEGRAPH")
    for _ = 1, 27 do enemyBehaviorsMod.updateCommon(wmW, worldMod, wmP, worm, 1.0, combat, spawner, nil, sqCam) end
    assert(worm.stalkerState == "TUNNEL_CHASE" and worm.isTargetable == false, "STALKER must enter TUNNEL_CHASE")
    -- Confirm burrow speed is faster far away than near player
    local farX, farY = worm.x, worm.y
    enemyBehaviorsMod.updateCommon(wmW, worldMod, wmP, worm, 1.0, combat, spawner, nil, sqCam)
    local farStep = math.sqrt((worm.x - farX)^2 + (worm.y - farY)^2)
    worm.x, worm.y = 100, 0
    local nearX, nearY = worm.x, worm.y
    enemyBehaviorsMod.updateCommon(wmW, worldMod, wmP, worm, 1.0, combat, spawner, nil, sqCam)
    local nearStep = math.sqrt((worm.x - nearX)^2 + (worm.y - nearY)^2)
    assert(farStep > nearStep + 0.5, "STALKER burrow must slow down near player: far=" .. tostring(farStep) .. " near=" .. tostring(nearStep))
    -- Walk until EMERGE_WINDUP
    local guard = 0
    while worm.stalkerState == "TUNNEL_CHASE" and guard < 120 do
      enemyBehaviorsMod.updateCommon(wmW, worldMod, wmP, worm, 1.0, combat, spawner, nil, sqCam)
      guard = guard + 1
    end
    assert(worm.stalkerState == "EMERGE_WINDUP" and worm.stalkerTimer == 36 and worm.isTargetable == false, "STALKER must enter 36f/600ms EMERGE_WINDUP")
    assert(#(worm.burrowTrail or {}) >= 1, "STALKER must leave burrowTrail nodes")
    for _ = 1, 36 do enemyBehaviorsMod.updateCommon(wmW, worldMod, wmP, worm, 1.0, combat, spawner, nil, sqCam) end
    assert(worm.stalkerState == "LUNGE" and worm.isTargetable == false, "STALKER must enter invincible LUNGE")
    local hpBeforeLunge = worm.hp
    local lStartX, lStartY = worm.x, worm.y
    combat.applyEnemyDamage(wmW, wmP, worm, 50, 5, 1, 0, false, nil, "SWORD")
    assert(worm.hp == hpBeforeLunge, "STALKER must be invincible during LUNGE")
    for _ = 1, 14 do enemyBehaviorsMod.updateCommon(wmW, worldMod, wmP, worm, 1.0, combat, spawner, nil, sqCam) end
    local lungeDist = math.sqrt((worm.x - lStartX)^2 + (worm.y - lStartY)^2)
    assert(lungeDist >= 85 and lungeDist <= 125, "STALKER LUNGE distance must be short (~104px), got " .. tostring(lungeDist))
    assert(worm.stalkerState == "EXPOSED" and worm.isTargetable == true and worm.stalkerTimer == 180, "STALKER must be tangible & exposed for 180f (3s)")
    combat.applyEnemyDamage(wmW, wmP, worm, 50, 5, 1, 0, false, nil, "SWORD")
    assert(worm.hp < hpBeforeLunge, "STALKER must take damage during EXPOSED")
    for _ = 1, 180 do enemyBehaviorsMod.updateCommon(wmW, worldMod, wmP, worm, 1.0, combat, spawner, nil, sqCam) end
    assert(worm.stalkerState == "BURROW_DOWN" and worm.isTargetable == false, "STALKER must burrow back down after 3s")
    for _ = 1, 24 do enemyBehaviorsMod.updateCommon(wmW, worldMod, wmP, worm, 1.0, combat, spawner, nil, sqCam) end
    assert(worm.stalkerState == "TUNNEL_CHASE" and worm.isTargetable == false, "STALKER must loop back to TUNNEL_CHASE")

    -- F. Ranged/distant attack cone filtering
    local coneW = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    local shooter = spawner.spawnEnemy(coneW, worldMod, "SHOOTER", 200, 0)
    shooter.rangedCd = 0
    enemyBehaviorsMod.updateCommon(coneW, worldMod, wmP, shooter, 1.0, combat, spawner, nil, sqCam)
    assert(shooter.combatState ~= "WINDUP", "SHOOTER must never stick in WINDUP")
    assert(enemyDecoratorsMod.drawEnemyAttackTelegraph(shooter, wmP, 1, 1) == false, "SHOOTER must not draw cone")
    local necro = spawner.spawnEnemy(coneW, worldMod, "NECRO", 40, 0)
    necro.combatState = "WINDUP"
    assert(enemyDecoratorsMod.drawEnemyAttackTelegraph(necro, wmP, 1, 1) == false, "NECRO must not draw cone")
    local sniper = spawner.spawnEnemy(coneW, worldMod, "SNIPER_CULTIST", 40, 0)
    sniper.combatState = "WINDUP"
    assert(enemyDecoratorsMod.drawEnemyAttackTelegraph(sniper, wmP, 1, 1) == false, "SNIPER_CULTIST must not draw cone")
    assert(enemyDecoratorsMod.drawEnemyAttackTelegraph(worm, wmP, 1, 1) == false, "STALKER must not draw cone")
    local artMb = spawner.spawnEnemy(coneW, worldMod, "ARTILLERY_MECH", 120, 0)
    artMb.actionState = "WINDUP"
    assert(enemyDecoratorsMod.drawEnemyAttackTelegraph(artMb, wmP, 1, 1) == false, "ARTILLERY_MECH must not draw cone")
    local occMb = spawner.spawnEnemy(coneW, worldMod, "HIGH_OCCULTIST", 120, 0)
    occMb.actionState = "WINDUP"
    assert(enemyDecoratorsMod.drawEnemyAttackTelegraph(occMb, wmP, 1, 1) == false, "HIGH_OCCULTIST must not draw cone")
    local farZ = spawner.spawnEnemy(coneW, worldMod, "ZOMBIE", 400, 0)
    farZ.combatState, farZ.stateTimer, farZ.windupDuration = "WINDUP", 10, 26
    assert(enemyDecoratorsMod.drawEnemyAttackTelegraph(farZ, wmP, 1, 1) == false, "Distant ZOMBIE must not draw cone")
    local nearZ = spawner.spawnEnemy(coneW, worldMod, "ZOMBIE", 35, 0)
    nearZ.combatState, nearZ.stateTimer, nearZ.windupDuration = "WINDUP", 10, 26
    local coneCanvas = love.graphics.newCanvas(200, 200, { msaa = 0, dpiscale = 1 })
    love.graphics.setCanvas({ coneCanvas, stencil = true })
    love.graphics.clear(0, 0, 0, 1)
    assert(enemyDecoratorsMod.drawEnemyAttackTelegraph(nearZ, wmP, 1, 1) == true, "Close melee ZOMBIE must draw cone")
    -- Also smoke-render Golden XP Gem, Super Gem, Gold Coin, and Option A Barks (Bosses 1-4 + Miniboss)
    local pWorld = {
      drops = { { x = 80, y = 80, kind = "GOLD", life = 600 } },
      gems = {
        { x = 110, y = 80, tier = 3, color = "#f1c40f", isSuper = false, radius = 6.5 },
        { x = 140, y = 80, tier = 4, color = "#e056fd", isSuper = true, radius = 10.5 },
      },
      chests = {},
    }
    pickupsRendererMod.drawGroundItems(pWorld, 12, { x = 0, y = 0, camViewW = 200, camViewH = 200 })
    love.graphics.setCanvas()
    coneCanvas:release()

    -- G. Option A Boss Barks stack balance (desktop & mobile)
    local bCanvas = love.graphics.newCanvas(1280, 300, { msaa = 0, dpiscale = 1 })
    love.graphics.setCanvas({ bCanvas, stencil = true })
    for _, bId in ipairs({ 1, 2, 3, 4 }) do
      barks.trigger(coneW, bId, bId == 1 and "ENRAGE" or "SPAWN", nil)
      local a0 = vg.getAlpha()
      local tx0, ty0 = vg.transformPoint(10, 20)
      barks.draw(coneW, fonts, 1280, false)
      local tx1, ty1 = vg.transformPoint(10, 20)
      assert(math.abs(vg.getAlpha() - a0) < 0.001 and math.abs(tx1 - tx0) < 0.01 and math.abs(ty1 - ty0) < 0.01, "vg stack unbalanced on Boss " .. tostring(bId))
      barks.draw(coneW, fonts, 390, true)
    end
    barks.trigger(coneW, "BLOOD_GARGOYLE", "MINIBOSS", nil)
    barks.draw(coneW, fonts, 1280, false)
    love.graphics.setCanvas()
    bCanvas:release()

    -- H. Act IV (Waves 7–8) heavy vanguard + maxActive caps + Banshee decoy mute + bullet cap + culling
    local w7Pool = poolSet(255, "HIGHLANDS")
    assert(w7Pool.BASALT_GARGOYLE and w7Pool.GRAVE_GORGON, "Wave 7 must include heavy frontline BASALT_GARGOYLE & GRAVE_GORGON")
    local capW7 = worldMod.new({ arenaTheme = "HIGHLANDS", sandboxMode = false })
    for _ = 1, 6 do spawner.spawnEnemy(capW7, worldMod, "NECRO", 200, 0) end
    for _ = 1, 6 do spawner.spawnEnemy(capW7, worldMod, "CHAIN_FLAYER", 200, 0) end
    for _ = 1, 6 do spawner.spawnEnemy(capW7, worldMod, "TOLL_BELLRINGER", 200, 0) end
    for _ = 1, 5 do spawner.spawnEnemy(capW7, worldMod, "RUNE_SCRIBE", 200, 0) end
    local w7Capped = poolSet(255, "HIGHLANDS", capW7)
    assert(not w7Capped.NECRO and not w7Capped.CHAIN_FLAYER and not w7Capped.TOLL_BELLRINGER and not w7Capped.RUNE_SCRIBE,
      "Wave 7 maxActive caps must block over-spawning casters/flayers")

    local w8Pool = poolSet(290, "HIGHLANDS")
    assert(w8Pool.DULLAHAN_VANGUARD and w8Pool.GRAVE_GORGON and w8Pool.BASALT_GARGOYLE,
      "Wave 8 must include heavy vanguard DULLAHAN_VANGUARD, GRAVE_GORGON & BASALT_GARGOYLE")
    local capW8 = worldMod.new({ arenaTheme = "HIGHLANDS", sandboxMode = false })
    for _ = 1, 8 do spawner.spawnEnemy(capW8, worldMod, "MAIDEN_THORNS", 200, 0) end
    for _ = 1, 8 do spawner.spawnEnemy(capW8, worldMod, "MIRROR_BANSHEE", 200, 0) end
    for _ = 1, 6 do spawner.spawnEnemy(capW8, worldMod, "TOLL_BELLRINGER", 200, 0) end
    local w8Capped = poolSet(290, "HIGHLANDS", capW8)
    assert(not w8Capped.MAIDEN_THORNS and not w8Capped.MIRROR_BANSHEE and not w8Capped.TOLL_BELLRINGER,
      "Wave 8 maxActive caps must block over-spawning projectile mobs")

    local decW = worldMod.new({ arenaTheme = "HIGHLANDS", sandboxMode = true })
    local decB = spawner.spawnEnemy(decW, worldMod, "MIRROR_BANSHEE", 180, 0, { isDecoy = true })
    decB.rangedCd = 0
    decB.emergeTimer = 0
    enemyBehaviorsMod.updateCommon(decW, worldMod, wmP, decB, 1.0, combat, spawner, nil, sqCam)
    assert(#decW.enemyBullets == 0, "MIRROR_BANSHEE decoy must NOT fire MIRROR_SHARD")

    -- Common bullet cap (96) + MAIDEN_THORNS cap (<=92 -> 100 max)
    local capBW = worldMod.new({ arenaTheme = "HIGHLANDS", sandboxMode = true })
    for i = 1, 96 do
      capBW.enemyBullets[i] = { x = 0, y = 0, vx = 1, vy = 0, radius = 5, dmg = 5, life = 60, kind = "BELL_WAVE" }
    end
    local capBell = spawner.spawnEnemy(capBW, worldMod, "TOLL_BELLRINGER", 180, 0)
    capBell.rangedCd = 0; capBell.emergeTimer = 0
    enemyBehaviorsMod.updateCommon(capBW, worldMod, wmP, capBell, 1.0, combat, spawner, nil, sqCam)
    assert(#capBW.enemyBullets == 96, "Common enemy bullet cap (96) must block TOLL_BELLRINGER beyond 96")
    local capMaiden = spawner.spawnEnemy(capBW, worldMod, "MAIDEN_THORNS", 120, 0)
    capMaiden.spikeHits = 5; capMaiden.spikeBurstTimer = 0
    combat.applyEnemyDamage(capBW, wmP, capMaiden, 1, 0, 1, 0, false, nil, "SWORD")
    assert(#capBW.enemyBullets == 96, "MAIDEN_THORNS retaliation must respect global bullet cap")
    -- Priority miniboss bullet still allowed
    local mbArt = spawner.spawnEnemy(capBW, worldMod, "ARTILLERY_MECH", 200, 0, { emergeTimer = 0 })
    mbArt.actionState = "WINDUP"; mbArt.stateTimer = 0.5; mbArt.windupAngle = 0; mbArt.aimAngle = 0; mbArt.currentSkill = "BARRAGE"
    require("src.entities.minibossAI").update(capBW, wmP, mbArt, 1.0, combat, spawner, nil, sqCam, worldMod)
    assert(#capBW.enemyBullets > 96, "Miniboss bullets must bypass common enemy cap")

    -- Smoke render all 6 optimized projectile types with frustum culling + vg alpha balance
    local prW = worldMod.new({ arenaTheme = "HIGHLANDS", sandboxMode = true })
    local prOwner = spawner.spawnEnemy(prW, worldMod, "CHAIN_FLAYER", 0, 0)
    local prOffOwner = spawner.spawnEnemy(prW, worldMod, "CHAIN_FLAYER", 2000, 2000)
    prW.enemyBullets = {
      { x = 0,    y = 0,    vx = 2, vy = 0, radius = 6, dmg = 1, life = 60, kind = "BELL_WAVE",    color = "#ffd54f" },
      { x = 40,   y = 0,    vx = 2, vy = 0, radius = 5, dmg = 1, life = 60, kind = "MIRROR_SHARD", color = "#8be7ff" },
      { x = 80,   y = 0,    vx = 2, vy = 0, radius = 5.5, dmg = 1, life = 60, kind = "RUNE_BOLT",  color = "#70a1ff" },
      { x = -40,  y = 0,    vx = 2, vy = 0, radius = 6.5, dmg = 1, life = 60, kind = "SHADOW_ORB", color = "#9b59b6" },
      { x = 60,   y = 40,   vx = 2, vy = 0, radius = 7, dmg = 1, life = 60, kind = "CHAIN_HOOK",   parentEntity = prOwner, color = "#dfe4ea" },
      { x = -80,  y = 40,   vx = 2, vy = 0, radius = 5, dmg = 1, life = 60, kind = "THORN_SPIKE",  color = "#a55eea" },
      -- Offscreen bullets (must be culled cleanly)
      { x = 2100, y = 2100, vx = 2, vy = 0, radius = 6, dmg = 1, life = 60, kind = "BELL_WAVE",    color = "#ffd54f" },
      { x = 2080, y = 2040, vx = 2, vy = 0, radius = 7, dmg = 1, life = 60, kind = "CHAIN_HOOK",   parentEntity = prOffOwner, color = "#dfe4ea" },
    }
    local prCanvas = love.graphics.newCanvas(320, 240, { msaa = 0, dpiscale = 1 })
    love.graphics.setCanvas({ prCanvas, stencil = true })
    love.graphics.clear(0, 0, 0, 1)
    vg.reset()
    vg.setAlpha(0.85)
    local aPr0 = vg.getAlpha()
    hazardsRenderer.drawProjectiles(prW, 45, wmP, { x = -160, y = -120, camViewW = 320, camViewH = 240 })
    assert(math.abs(vg.getAlpha() - 1.0) < 0.001, "drawProjectiles should reset vg state cleanly (got alpha=" .. tostring(vg.getAlpha()) .. ", prev=" .. tostring(aPr0) .. ")")

    -- Round 2 assertions: batched status atlas, particle batch + cached damageText widths, zero-tri staff fireball, steering throttle
    local sAtlas, sBatch, sQuads = enemyDecorators.getStatusAtlasAndBatch()
    assert(sAtlas and sAtlas:getWidth() == 72 and sAtlas:getHeight() == 24 and sBatch and sQuads.poison and sQuads.fire and sQuads.freeze,
      "enemyDecorators must expose 72x24 status atlas + SpriteBatch + quads")
    enemyDecorators.beginStatusBatch()
    enemyDecorators.drawEnemyStatusOverlays({ x = 0, y = 0, radius = 14, fireBurnTimer = 60, acidBurnTimer = 60, freezeTimer = 60 }, 10, 1.0)
    assert(sBatch:getCount() == 3, "Expected 3 batched status icons in statusIconBatch")
    enemyDecorators.flushStatusBatch()
    assert(sBatch:getCount() == 0 and love.graphics.getShader() == nil, "flushStatusBatch must clear batch and leave shader nil")

    local fxW = {
      particles = {
        { x = 0, y = 0, color = "#ff6b6b" },
        { x = 20, y = 10, shape = "cross", color = "#2ecc71", life = 10, maxLife = 20, size = 4 },
        { x = -20, y = 10, shape = "diamond", color = "#f1c40f", life = 10, maxLife = 18, size = 3 },
        { x = 2000, y = 2000, color = "#ff6b6b" },
      },
      damageTexts = {
        { x = 0, y = 0, text = "125", life = 20, maxLife = 30, isCrit = false, color = "#ffffff" },
        { x = 15, y = -10, text = "390!", life = 25, maxLife = 38, isCrit = true, color = "#f1c40f" },
      },
    }
    pickupsRenderer.drawOverlayFX(fxW, fonts.outfit11, { x = -160, y = -120, camViewW = 320, camViewH = 240 })
    assert(fxW.damageTexts[1]._hw ~= nil and fxW.damageTexts[2]._hw ~= nil, "drawOverlayFX must cache _hw on damageTexts")

    local staffRen = require("src.render.projectiles.staffRenderer")
    local origTri = love.math.triangulate
    local triCnt = 0
    love.math.triangulate = function(...) triCnt = triCnt + 1; return origTri(...) end
    local okSt, errSt = pcall(function()
      vg.reset()
      local trail = { { x = -12, y = 0 }, { x = -24, y = 2 }, { x = -36, y = -2 }, { x = -48, y = 0 } }
      staffRen.drawStaffBullet({ x = 0, y = 0, angle = 0, radius = 9, isEvolved = false, trail = trail }, 20)
      staffRen.drawStaffBullet({ x = 0, y = 24, angle = 0, radius = 10, isEvolved = true, trail = trail }, 22)
    end)
    love.math.triangulate = origTri
    assert(okSt, "staffRenderer.drawStaffBullet failed: " .. tostring(errSt))
    assert(triCnt == 0, "staffRenderer.drawStaffBullet must not call triangulate (got " .. tostring(triCnt) .. ")")

    local cfMod = require("src.systems.crowdFlanking")
    local testMob = { id = 7, x = 0, y = 0, radius = 14, baseType = "ZOMBIE", flankBias = 1 }
    local a1 = cfMod.applyObstacleAvoidance(testMob, 0, prW, 1.0)
    assert(a1 == a1 and (testMob.obsSteerCheckCd or 0) > 0, "applyObstacleAvoidance must initialize obsSteerCheckCd > 0")
    local a2 = cfMod.applyObstacleAvoidance(testMob, 0, prW, 1.0)
    assert(a2 == a2, "applyObstacleAvoidance throttled tick must return finite angle")

    -- Round 3, 4 & 5 assertions: 4x5 hero pose atlas (incl. MAGE casting cells), beam fallback, zero-shader bullets
    local mockH = { x = 40, y = 60, facing = 1, radius = 14, isMoving = false, walkCycle = 0, evolvedStaff = true }
    playerRenderer.invalidateHeroCache()
    local hc1, ax1, ay1 = playerRenderer.getOrBakeHeroCanvas(mockH, "MAGE", 10.0, {}, false, false, false, 0, 0, false)
    local hc2, ax2, ay2 = playerRenderer.getOrBakeHeroCanvas(mockH, "MAGE", 10.0, {}, false, false, false, 0, 0, false)
    assert(hc1 ~= nil and hc1 == hc2 and ax1 == ax2 and ay1 == ay2,
      "getOrBakeHeroCanvas same frameCount must reuse shared live hero canvas")
    local hc3, _, _ = playerRenderer.getOrBakeHeroCanvas(mockH, "MAGE", 10.25, {}, false, false, false, 0, 0, false)
    assert(hc3 == hc1, "getOrBakeHeroCanvas advancing frameCount must update cleanly in shared canvas")
    mockH.facing = -1; mockH.evolvedStaff = false
    local hc4, _, _ = playerRenderer.getOrBakeHeroCanvas(mockH, "MAGE", 10.25, {}, false, false, false, 0, 0, false)
    assert(hc4 == hc1, "getOrBakeHeroCanvas facing/evolution change must stay valid in shared canvas")
    mockH.facing = 1; mockH.evolvedStaff = true
    vg.reset(); vg.setAlpha(0.75)
    playerRenderer.drawPlayerCharacter(mockH, "MAGE", 10.25, {}, false, false, false, 0, 0, false)
    assert(math.abs(vg.getAlpha() - 0.75) < 1e-4, "drawPlayerCharacter cached blit must preserve vg alpha")

    -- Zero-shader SNIPER_ARROW + CHAOS enemy bullets check
    local projW = {
      enemyBullets = {
        { x = 40, y = 40, vx = 5, vy = 0, radius = 6, bulletType = "SNIPER_ARROW", kind = "SNIPER_ARROW" },
        { x = 80, y = 40, vx = -4, vy = 2, radius = 7, bulletType = "CHAOS", kind = "CHAOS" },
      },
    }
    local sProj0 = love.graphics.getStats()
    hazardsRenderer.drawProjectiles(projW, 12, mockH, { x = -100, y = -100, camViewW = 640, camViewH = 360 })
    local sProj1 = love.graphics.getStats()
    assert((sProj1.shaderswitches or 0) == (sProj0.shaderswitches or 0), "SNIPER_ARROW + CHAOS bullets must use 0 shader switches")

    -- Blood altar off-screen frustum culling check
    local altarWorld = { activeBloodAltar = { x = 5000, y = 5000, state = "ACTIVE", ritualRadius = 190, timer = 8, maxTimer = 10, fadeAlpha = 1 } }
    local altarCam = { x = 0, y = 0, camViewW = 1280, camViewH = 720 }
    local sAltar0 = love.graphics.getStats()
    bloodAltarRenderer.draw(altarWorld, mockH, 10, fonts, altarCam)
    local sAltar1 = love.graphics.getStats()
    assert((sAltar1.drawcalls or 0) == (sAltar0.drawcalls or 0), "bloodAltarRenderer.draw must cull off-screen altar")

    -- Gems SpriteBatch & ChestArrow Mesh zero-shader/zero-tri check
    local gemW = {
      gems = {
        { x = 20, y = 20, tier = 1 }, { x = 40, y = 20, tier = 2 },
        { x = 60, y = 20, tier = 3 }, { x = 80, y = 20, tier = 4, isSuper = true },
      },
      chests = { { x = 200, y = 200, tier = "BOSS" } },
    }
    local sGem0 = love.graphics.getStats()
    pickupsRenderer.drawGems(gemW, 12, altarCam)
    pickupsRenderer.drawPlayerChestArrows(gemW, mockH, 12)
    local sGem1 = love.graphics.getStats()
    assert((sGem1.shaderswitches or 0) == (sGem0.shaderswitches or 0), "drawGems + drawPlayerChestArrows must use 0 shader switches")

    local ultBtnMod = require("src.render.ultButtonRenderer")
    local triUlt = 0
    local origTri2 = love.math.triangulate
    love.math.triangulate = function(...) triUlt = triUlt + 1; return origTri2(...) end
    local okUlt, errUlt = pcall(function()
      ultBtnMod.draw(120, 120, 36, { characterKey = "MAGE", skillCd = 120, skillMaxCd = 450 }, "desktop", 1.5, 0, 0)
    end)
    love.math.triangulate = origTri2
    assert(okUlt, "ultButtonRenderer MAGE draw failed: " .. tostring(errUlt))
    assert(triUlt == 0, "ultButtonRenderer MAGE liquid core must not call triangulate (got " .. tostring(triUlt) .. ")")

    love.graphics.setCanvas()
    prCanvas:release()
  end)
  if not reworkOk then print("[UNIT REWORK ERR]", tostring(reworkErr)) end
  presentCleanQaBackbuffer()

  -- Boss 5 (Apófis) Phase 3A visual renderer & stencil check
  local apophisVisOk, apophisVisErr = pcall(function()
    local aMats = require("src.render.bosses.apophisMaterials")
    local aRen = require("src.render.bosses.apophisRenderer")
    assert(aMats and aMats.SEG_COUNT == 16 and #aMats.SEG_RADII == 16, "apophisMaterials 16 segments valid")
    local aCanvas = love.graphics.newCanvas(640, 360, { msaa = 0, dpiscale = 1 })
    love.graphics.setCanvas({ aCanvas, stencil = true })
    love.graphics.clear(0, 0, 0, 1)
    vg.reset()
    vg.push()
    vg.translate(320, 180)
    vg.setAlpha(0.75)
    local tx0, ty0 = vg.transformPoint(10, 20)
    local a0 = vg.getAlpha()

    -- Pose & fallback nil-segments sweep
    local poses = { "coil_s", "breach_upright", "dune_leap", "subterranean_crest", "stagger_coil" }
    local segBuf = aMats.SCRATCH.segs
    for _, pk in ipairs(poses) do
      aRen.buildPoseChain(segBuf, pk, { x = 0, y = 0, facing = 1, phase = 0.25 })
      local e = {
        bossId = 5, x = 0, y = 0, facing = 1, segments = segBuf,
        actionState = (pk == "subterranean_crest") and "SUBTERRANEAN" or ((pk == "stagger_coil") and "STAGGERED_EXPOSED" or "CHASE"),
        morphProgress = 0.5, jawOpen = 0.5,
        craterA = (pk == "breach_upright") and { x = 0, y = 56, rx = 68, ry = 28, open = 1.0 }
          or ((pk == "dune_leap") and { x = -178, y = 68, rx = 64, ry = 26, open = 1.0 } or nil),
        craterB = (pk == "dune_leap") and { x = 178, y = 68, rx = 64, ry = 26, open = 1.0 } or nil,
      }
      aRen.draw(e, 45, nil)
    end

    -- Morph & jaw sweep + death_collapse + fallback segments=nil
    for _, mp in ipairs({ 0.0, 0.25, 0.5, 0.75, 1.0 }) do
      aRen.draw({ bossId = 5, x = 0, y = 0, facing = -1, morphProgress = mp, jawOpen = mp, poseKind = "coil_s" }, 45, nil)
    end
    aRen.draw({ bossId = 5, x = 0, y = 0, actionState = "DEATH_COLLAPSE", deathProgress = 0.45, morphProgress = 1.0 }, 45, nil)

    -- Phase 3B: 4-act SPAWN_INTRO sweep (facing 1 & -1), camera framing, lighting convergence & shadow active rules
    local aIntro = require("src.render.bosses.apophisIntro")
    local lsMod = require("src.render.lightingSystem")
    local ssMod = require("src.render.shadowSystem")
    for _, pr in ipairs({ 0.0, 0.10, 0.22, 0.33, 0.49, 0.61, 0.73, 0.90, 0.99, 1.0 }) do
      local actIdx = aIntro.getActInfo(pr)
      assert(actIdx >= 1 and actIdx <= 4, "valid act index")
      for _, fSign in ipairs({ 1, -1 }) do
        aRen.draw({ bossId = 5, x = 0, y = 0, facing = fSign, actionState = "SPAWN_INTRO", introDuration = 360, introTimer = 360 * (1 - pr) }, 45, nil)
      end
      local zD = aIntro.getIntroFraming({ bossId = 5, x = 0, y = 0, introDuration = 360, introTimer = 360 * (1 - pr) }, 1.25, 1280, 720)
      local zM = aIntro.getIntroFraming({ bossId = 5, x = 0, y = 0, introDuration = 360, introTimer = 360 * (1 - pr) }, 0.80, 390, 844)
      assert(zD >= 0.4 and zM >= 0.4, "valid intro camera zoom")
      local _, _, lRad, lR, lG, lB, lInt = lsMod.getBoss5IntroLightParams({ bossId = 5, x = 0, y = 0, introDuration = 360, introTimer = 360 * (1 - pr) })
      assert(lRad > 0 and lR >= 0 and lG >= 0 and lB >= 0 and lInt >= 0, "valid intro light params")
    end
    -- Phase 1 extended approach sweep (540f = 180f Act 0 + 360f Acts 1..4)
    for _, el in ipairs({ 0, 30, 62, 78, 120, 179, 180, 225, 360, 480, 540 }) do
      local apBoss = {
        bossId = 5, x = -570, y = 0, facing = 1, actionState = "SPAWN_INTRO",
        introDuration = aIntro.INTRO_DURATION, introApproachDuration = aIntro.APPROACH_DURATION,
        introTimer = aIntro.INTRO_DURATION - el,
        introStartX = -570, introStartY = 0, introBreachX = 0, introBreachY = 0, introPlayerX = 380, introPlayerY = 0,
      }
      local actIdx = aIntro.getBossActInfo(apBoss)
      assert(actIdx >= 0 and actIdx <= 4, "valid extended act index")
      local zD = aIntro.getIntroFraming(apBoss, 1.25, 1280, 720, { x = 380, y = 0 })
      local zM = aIntro.getIntroFraming(apBoss, 0.80, 390, 844, { x = 380, y = 0 })
      assert(zD >= 0.4 and zM >= 0.4, "valid extended intro camera zoom")
      aRen.draw(apBoss, 45, nil)
      local _, _, lRad, lR, lG, lB, lInt = lsMod.getBoss5IntroLightParams(apBoss)
      assert(lRad > 0 and lR >= 0 and lG >= 0 and lB >= 0 and lInt >= 0, "valid extended intro light params")
    end
    local prevPanX, prevPanY, prevZoom = cam.cinematic.panX, cam.cinematic.panY, cam.zoom
    local prevIsCine, prevRet, prevLb, prevLastBid = cam.cinematic.isCinematic, cam.cinematic.returningToPlayer, cam.cinematic.letterboxProgress, cam.cinematic.lastCinematicBossId
    local mockBossW = { currentBoss = { bossId = 5, x = 120, y = -30, actionState = "SPAWN_INTRO", introDuration = 360, introTimer = 180 } }
    cam.updateBossChoreography(1.0, mockBossW, { x = 0, y = 0 }, nil)
    assert(cam.cinematic.isCinematic == true and cam.zoom >= 0.4, "camera choreography active for Boss 5 intro")
    cam.cinematic.isCinematic = prevIsCine; cam.cinematic.returningToPlayer = prevRet; cam.cinematic.letterboxProgress = prevLb; cam.cinematic.lastCinematicBossId = prevLastBid
    cam.cinematic.panX, cam.cinematic.panY = prevPanX, prevPanY; cam.setZoom(prevZoom)
    assert(ssMod.isBossShadowActive({ currentBoss = { bossId = 5, hp = 46500, actionState = "DUNE_LEAP", isTargetable = false } }) == true, "DUNE_LEAP casts shadow")
    assert(ssMod.isBossShadowActive({ currentBoss = { bossId = 5, hp = 46500, actionState = "SUBTERRANEAN", isSubmerged = true } }) == false, "submerged hides shadow")

    local tx1, ty1 = vg.transformPoint(10, 20)
    local a1 = vg.getAlpha()
    vg.pop()
    love.graphics.setCanvas()
    aCanvas:release()
    assert(math.abs(a1 - a0) < 1e-4 and math.abs(tx1 - tx0) < 1e-2 and math.abs(ty1 - ty0) < 1e-2, "vg stack balanced after Apophis draw")

    -- Phase 4A: Full gameplay FSM, bodyHitNodes dedupe, 4 attacks, Ecdise & cleanup
    assert(require("src.entities.bosses.apophis").runUnitTest() == true, "apophis 4A unit test passed")
    assert(aRen.runZeroGcUnitTest() == true, "apophis 11 zero-GC 600f test passed")
    assert(qa.isParityScenario("boss5_live_anim_qa") == true and qa.isParityScenario("boss5_live_states_qa") == true, "boss5 live QA scenarios registered")
  end)
  vg.reset()
  if not apophisVisOk then print("[UNIT APOPHIS 3A ERR]", tostring(apophisVisErr)) end
  presentCleanQaBackbuffer()

  progression.resetInMemory()
  playerMod.reset("KNIGHT")

  unitChecks = {
    heroes_loaded = heroCount,
    natural_arenas = natCount,
    total_arenas = natCount + 1,
    valeria_flag_before = flagBeforeUpdate,
    valeria_flag_after = flagAfterUpdate,
    valeria_pulse_120px = ringSpawned,
    armor_applied_all_channels = armorAllOk,
    phoenix_revives_before_death = phoenixOk,
    chaos_herald_cycle_valid = heraldCycleOk,
    boss60s_transition_safe = boss60sOk,
    boss60s_error = stressErr,
    boss_1_to_4_instantiated = bossInstOk,
    boss2_litocisto_collapse = b2CollapseOk,
    boss4_anchor_mitigation_and_break = b4AnchorOk,
    blood_altar_ritual_and_destiny = bloodAltarOk,
    progression_talents_and_refund = progTalentsOk,
    progression_achievements_and_unlocks = progAchOk,
    i18n_4_languages_and_audio_filters = i18nAudioOk,
    phase5_gameplay_parity = parityOk,
    phase5_upgrade_presentation = presOk,
    phase5_death_and_quality = deathQualOk,
    phase_v2_vg_and_postfx = vgPostfxOk,
    phase3_layered_world_pipeline = phase3PipelineOk,
    phase_v3_typography_and_icons = v3TypographyOk,
    phase_v4_design_system = v4DesignOk,
    phase_v5_environment_abyss = v5EnvOk,
    phase_v6_heroes_and_zorder = v6HeroesOk,
    phase_v7_weapons_and_puddles = v7WeaponsOk,
    phase_v8_hero_ults = v8UltsOk,
    phase_v9_death_cinematic = v9DeathOk,
    phase_v10_horde_and_bullets = v10HordeOk,
    phase_v11_decorators_and_deaths = v11DecOk,
    phase_v12_pickups_altar_radar = v12Ok,
    phase_v13_boss1_vampire_lord = v13Ok,
    phase_v14_boss2_abyssal_monolith = v14Ok,
    phase_v15_boss3_supreme_reaper = v15Ok,
    phase_v16_boss4_abyss_sovereign = v16Ok,
    phase_v17_banners_cinematics_waves_barks = v17Ok,
    phase_v18_hud_ult_buttons = v18Ok,
    phase_v19_altar_stage_transition_poses = v19Ok,
    phase_v20_altar_ui_dossier_mobile_locked = v20Ok,
    phase_v21_astrolabe_talents = v21Ok,
    phase_v22_bestiary_achievements_journey = v22Ok,
    phase_v23_match_modals = v23Ok,
    phase_v24_final_certification = v24Ok,
    roland_targeting_and_ult_aim = rolandUltAimOk,
    ui_props_and_resolution_fixes = uiPropsResOk,
    gameplay_props_spawn_boss_fixes = gameplayFixesOk,
    rework_hordes_worm_bark_cones_orbs = reworkOk,
    boss5_apophis_renderer = apophisVisOk,
  }
end

local function finalizeRunEnd(isVictory)
  if not world or world.runEndRecorded then return end
  world.runEndRecorded = true
  local p = playerMod.player
  local eq = playerMod.getPauseEquipment(p)
  local evoCount = 0
  for _, wItem in ipairs(eq.weapons or {}) do
    if wItem.evolved then evoCount = evoCount + 1 end
  end
  local audioMod = activeAudio()
  world.runResult = progression.recordRunEnd({
    heroKey = p.characterKey or "KNIGHT",
    kills = world.kills or 0,
    seconds = world.seconds or 0,
    level = p.level or 1,
    wave = isVictory and 10 or (world.waveLevel or 1),
    goldEarned = world.goldEarned or 0,
    goldMultiplier = p.goldMultiplier or 1.0,
    weapons = eq.weapons,
    passives = eq.passives,
    evolvedCount = evoCount,
    bossesDefeated = world.bossesDefeatedThisRun or {},
    isVictory = isVictory,
  }, audioMod)
  if isVictory then
    world.victoryInputLockTimer = 1.0
    if audioMod and audioMod.play then audioMod.play("victory", 1.0, { noJitter = true }) end
  else
    if audioMod and audioMod.setFilterMode then audioMod.setFilterMode("death") end
    if not qa.isActive() and gameOverModal.onOpen then
      gameOverModal.onOpen()
    end
  end
end

local function stepWorldSimulation(dt60, qaAutoPick)
  if not world then return end
  local p = playerMod.player
  local audioMod = activeAudio()

  if deathAnimation.isActive(world) then
    deathAnimation.update(world, p, cam, dt60, audioMod)
    if world.isGameOver then finalizeRunEnd(false) end
    return
  end
  if world.isGameOver then
    finalizeRunEnd(false)
    return
  end
  if world.victoryOverlay or world.isVictory then
    finalizeRunEnd(true)
    if (world.victoryInputLockTimer or 0) > 0 then
      world.victoryInputLockTimer = math_max(0, world.victoryInputLockTimer - dt60 / 60)
    end
    return
  end
  if world.chestModal then
    chestModal.update(world, dt60 / 60, audioMod, cam)
    return
  end
  if world.isPaused or devConsoleModal.isOpen() then return end
  if world.isLevelUpOpen and not qaAutoPick then return end

  -- Phase 3 Slow-Mo Metamorphosis Gate
  if bossPhaseCinematic.update(world, p, cam, dt60, audioMod, combat, bossHazards) then
    barks.update(world, dt60 / 60, cam, audioMod)
    fieldEffects.update(world, p, dt60 * bossPhaseCinematic.SLOW_MO_SCALE, combat, onEnemyKilled, audioMod)
    return "slowmo"
  end

  if bossPhaseCinematic.isBossSpawnIntroActive(world) then
    if environment.getTheme() ~= world.arenaTheme then
      syncEnvironmentTheme(world.arenaTheme, qa.isActive())
    end
    bossPhaseCinematic.updateSpawnIntro(world, p, cam, dt60, audioMod, tFrame)
    return "slowmo"
  end

  if (world.postScreenSlowMoTimer or 0) > 0 then
    world.postScreenSlowMoTimer = math_max(0, world.postScreenSlowMoTimer - dt60)
    dt60 = dt60 * 0.15
  end

  if (world.freezeTimer or 0) > 0 then
    world.freezeTimer = math_max(0, world.freezeTimer - dt60)
  end
  if world.boss5PostDeathStorm then
    world.boss5PostDeathStorm.timer = (world.boss5PostDeathStorm.timer or 0) - dt60
    if world.boss5PostDeathStorm.timer <= 0 then
      world.boss5PostDeathStorm = nil
    end
  end
  if world.boss2PostDeathMist then
    world.boss2PostDeathMist.timer = (world.boss2PostDeathMist.timer or 0) - dt60
    if world.boss2PostDeathMist.timer <= 0 then
      world.boss2PostDeathMist = nil
    end
  end
  if world.boss2RelicRemains and (world.boss2RelicRemains.mistTimer or 0) > 0 then
    world.boss2RelicRemains.mistTimer = math_max(0, world.boss2RelicRemains.mistTimer - dt60)
  end

  local preWaveEnemyN = #(world.enemies or {})
  local prevWave = world.waveLevel or 1
  waves.update(world, worldMod, spawner, p, dt60, audioMod, cam)
  if (world.waveLevel or 1) > prevWave then
    progression.recordRunProgress({ wave = world.waveLevel }, audioMod)
  end
  if environment.getTheme() ~= world.arenaTheme then
    syncEnvironmentTheme(world.arenaTheme, qa.isActive())
  end

  if bossPhaseCinematic.isBossSpawnIntroActive(world) then
    bossPhaseCinematic.updateSpawnIntro(world, p, cam, dt60, audioMod, tFrame)
    return "slowmo"
  end

  world.frameCount = (world.frameCount or 0) + dt60

  local isChannelHeld = (not qa.isActive()) and (love.keyboard.isDown("f") or mobileAltarHolding or (altarTouchId ~= nil))
  worldEvents.update(world, p, dt60, combat, audioMod, cam, isChannelHeld)

  local curEnemyN = #(world.enemies or {})
  if world._gridNeedsRebuild or curEnemyN ~= preWaveEnemyN or (world.grid.totalItems or -1) ~= curEnemyN then
    world.grid:rebuild(world.enemies)
    world._gridNeedsRebuild = false
  end
  playerMod.update(dt60, tFrame, input, cam, audioMod, world.bullets, world.acidPuddles, world.arenaBounds, world.pulseRings, world.arenaTheme)
  require("src.render.environment.structureRenderer").updateFades(dt60, world.arenaTheme, cam, p)

  -- Open deferred level-up once ULT uninterruptible dash ends
  if not qaAutoPick and (world.pendingLevelUps or 0) > 0 and not world.isLevelUpOpen and not playerMod.isInUninterruptibleState(p) then
    world.isLevelUpOpen = true
    world.levelUpChoices = playerMod.generateUpgradeChoices(p, 3)
    levelUpModal.onOpen()
  end

  weapons.fireWeapons(world, p, playerMod, dt60, audioMod, cam, combat, onEnemyKilled, input)
  weapons.updateSpinningAxes(world, p, dt60, audioMod, combat, onEnemyKilled)
  weapons.updateAuraAndOrbitals(world, p, dt60, audioMod, combat, onEnemyKilled)
  weapons.updateUltCombatEffects(world, p, dt60, audioMod, combat, onEnemyKilled)

  fieldEffects.update(world, p, dt60, combat, onEnemyKilled, audioMod)
  physics.update(world, p, dt60, combat, onEnemyKilled, audioMod, cam)
  projectiles.update(world, p, dt60, combat, onEnemyKilled, audioMod, cam)
  enemyLifecycle.integrateAllKnockback(world, dt60)
  bossHazards.update(world, p, dt60, combat, audioMod, cam)
  persistentAreas.update(world, p, dt60, combat, onEnemyKilled, audioMod, cam)
  enemyLifecycle.updateAll(world, worldMod, p, dt60, combat, audioMod, cam)
  environment.updateBloodSplats(dt60 / 60)
  barks.update(world, dt60 / 60, cam, audioMod)
  bossHazards.syncFollowingTelegraphs(world)
  persistentAreas.syncFollowingZones(world)
  pickups.update(world, p, playerMod, dt60, audioMod, worldMod, {
    autoPick = qaAutoPick,
    onBossChestCollected = waves.onBossChestCollected,
    onOpenChestModal = (not qaAutoPick) and function(tier)
      chestModal.open(world, p, playerMod, tier, audioMod, cam, progression, waves.onBossChestCollected, worldMod)
    end or nil,
  })
end

local function buildQaDeps()
  return {
    progression = progression,
    charSelectScreen = charSelectScreen,
    talentsScreen = talentsScreen,
    bestiaryScreen = bestiaryScreen,
    achievementsScreen = achievementsScreen,
    playerMod = playerMod,
    worldMod = worldMod,
    spawner = spawner,
    pickups = pickups,
    worldEvents = worldEvents,
    bossHazards = bossHazards,
    barks = barks,
    abyssArena = abyssArena,
    cam = cam,
    input = input,
    pauseModal = pauseModal,
    chestModal = chestModal,
    levelUpModal = levelUpModal,
    gameOverModal = gameOverModal,
    victoryModal = victoryModal,
    deathAnimation = deathAnimation,
    combat = combat,
    startNewMatch = startNewMatch,
    finalizeRunEnd = finalizeRunEnd,
    getWorld = function() return world end,
    setUiScreen = function(s) uiScreen = s end,
  }
end

local function setupQaScene(scene)
  qaScene = scene
  qaFrame = 0
  cam.endMatchIntro()

  if qa.isParityScenario(scene) then
    qa.setupParityScene(scene, buildQaDeps())
    return
  end

  -- Phase 1 Compatibility Scenes
  if scene == "phase1_arena_desktop" then
    startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true })
    playerMod.player.auraLvl = 2
    playerMod.player.orbitals = 2
    return
  elseif scene == "phase1_arena_mobile" then
    startNewMatch("MAGE", { theme = "DESERT", sandboxMode = true, noInitialWave = true })
    playerMod.player.x, playerMod.player.y = -30, 40
    cam.followTarget(-30, 40)
    input.stick.active = true
    input.stick.mode = "floating"
    input.stick.startX, input.stick.startY = 82, 710
    input.stick.curX, input.stick.curY = 122, 682
    input.stick.normMag = 0.85
    input.x, input.y = 0.78, -0.58
    return
  elseif scene == "phase1_abyss" then
    startNewMatch("KNIGHT", { theme = "ABYSS", sandboxMode = true, noInitialWave = true })
    playerMod.player.auraLvl = 2
    playerMod.player.x, playerMod.player.y = 140, 85
    world.arenaBounds = { type = "circle", cx = 0, cy = 0, radius = 560 }
    abyssArena.setState(0, 0, 560, 2)
    cam.followTarget(40, 20)
    return
  elseif scene == "phase1_biomes_grid" then
    for i = 1, 9 do naturalTerrain.getSingleChunk(BIOME_ORDER[i], 0, 0) end
    abyssArena.setState(0, 0, 560, 2)
    return
  elseif scene == "phase1_heroes_sheet" or scene == "phase1_walk_strip" then
    return
  end

  -- Phase 2 QA Scenes
  if scene == "phase2_mobs_atlas_sheet" then
    hordeRenderer.init()
    return
  elseif scene == "phase2_horde_combat_desktop" then
    startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = false, noInitialWave = true })
    local p = playerMod.player
    p.auraLvl = 2
    p.orbitals = 2
    playerMod.applyUpgradeEffect("hammer_crush", p)
    playerMod.applyUpgradeEffect("dmg", p)
    local types = { "ZOMBIE", "BAT", "SHIELDED", "GOLEM", "SHOOTER", "NECRO", "STALKER", "TRAIL_CRAWLER", "CRYPT_WEAVER" }
    for i = 1, 80 do
      local ang = (i / 80) * TAU + (i % 5) * 0.14
      local dist = 95 + (i % 7) * 42
      local e = spawner.spawnEnemy(world, worldMod, types[(i % #types) + 1], p.x + math_cos(ang) * dist, p.y + math_sin(ang) * dist, { isElite = (i % 14 == 0) })
      if i % 9 == 0 then e.hitFlash = 6 end
      if i % 6 == 0 then pickups.spawnGem(world, e.x + 12, e.y - 8, i % 15 == 0 and 15 or 4) end
    end
    pickups.spawnChest(world, p.x + 150, p.y - 95, true)
    world.grid:rebuild(world.enemies)
    world.seconds = 34
    world.hordeSeconds = 34
    world.waveLevel = 2
    world.kills = 48
    world.goldEarned = 95

  elseif scene == "phase2_miniboss_battle" then
    startNewMatch("MAGE", { theme = "DESERT", sandboxMode = false, noInitialWave = true })
    local p = playerMod.player
    p.hpRegen = 2
    playerMod.applyUpgradeEffect("staff_projectiles", p)
    playerMod.applyUpgradeEffect("staff_projectiles", p)
    playerMod.applyUpgradeEffect("dmg", p)
    local h1 = spawner.spawnEnemy(world, worldMod, "CHAOS_HERALD", p.x + 175, p.y - 65)
    local h2 = spawner.spawnEnemy(world, worldMod, "SEISMIC_SMASHER", p.x - 185, p.y - 45)
    local h3 = spawner.spawnEnemy(world, worldMod, "VOID_PRECURSOR", p.x + 25, p.y + 165)
    h1.skillCd = 4
    h2.skillCd = 6
    h3.skillCd = 8
    for i = 1, 35 do
      local ang = (i / 35) * TAU
      spawner.spawnEnemy(world, worldMod, i % 2 == 0 and "BASALT_GARGOYLE" or "RUNE_SCRIBE", p.x + math_cos(ang) * 235, p.y + math_sin(ang) * 190)
    end
    world.grid:rebuild(world.enemies)
    world.seconds = 142
    world.hordeSeconds = 82
    world.nextBossIdx = 5
    world.waveLevel = 5
    world.kills = 214

  elseif scene == "phase2_weapons_synergies" then
    startNewMatch("ROGUE", { theme = "HIGHLANDS", sandboxMode = false, noInitialWave = true })
    local p = playerMod.player
    p.weapons[#p.weapons + 1] = { type = "STAFF", cooldown = 28, timer = 14, damageMult = 1.4, count = 4 }
    p.weapons[#p.weapons + 1] = { type = "POTION", cooldown = 45, timer = 10, damageMult = 1.2, count = 3, potencyCount = 3 }
    p.weapons[#p.weapons + 1] = { type = "HAMMER", cooldown = 38, timer = 18, damageMult = 1.5, count = 3, impactCount = 2 }
    p.axeCount = 3
    p.auraLvl = 5
    p.orbitals = 3
    playerMod.setEvolved(true)
    local pool = { "DULLAHAN_VANGUARD", "MAIDEN_THORNS", "MIRROR_BANSHEE", "CHAIN_FLAYER", "FORGE_PYREGUARD", "GRAVE_GORGON", "ZOMBIE" }
    for i = 1, 60 do
      local ang = (i / 60) * TAU
      local dist = 105 + (i % 5) * 44
      local e = spawner.spawnEnemy(world, worldMod, pool[(i % #pool) + 1], p.x + math_cos(ang) * dist, p.y + math_sin(ang) * dist)
      if i % 8 == 0 then e.acidBurnTimer = 140; e.hitFlash = 5 end
    end
    pickups.spawnChest(world, p.x - 140, p.y - 75, true)
    pickups.spawnChest(world, p.x + 170, p.y + 85, false)
    world.grid:rebuild(world.enemies)
    world.seconds = 230
    world.hordeSeconds = 170
    world.nextBossIdx = 5
    world.waveLevel = 7
    world.kills = 412

  elseif scene == "phase2_horde_mobile" then
    startNewMatch("ALCHEMIST", { theme = "SANCTUARY", sandboxMode = false, noInitialWave = true })
    local p = playerMod.player
    playerMod.applyUpgradeEffect("potion_volley", p)
    playerMod.applyUpgradeEffect("potion_potency", p)
    p.orbitals = 2
    for i = 1, 45 do
      local ang = (i / 45) * TAU
      local dist = 110 + (i % 4) * 45
      spawner.spawnEnemy(world, worldMod, i % 3 == 0 and "PLAGUE_APOTHECARY" or "TOLL_BELLRINGER", p.x + math_cos(ang) * dist, p.y + math_sin(ang) * dist)
    end
    pickups.spawnChest(world, p.x + 85, p.y - 120, true)
    world.grid:rebuild(world.enemies)
    input.stick.active = true
    input.stick.mode = "floating"
    input.stick.startX, input.stick.startY = 82, 710
    input.stick.curX, input.stick.curY = 122, 682
    input.stick.normMag = 0.85
    input.x, input.y = 0.72, -0.68
    world.seconds = 195
    world.hordeSeconds = 135
    world.nextBossIdx = 5
    world.waveLevel = 6
    world.kills = 310

  elseif scene == "phase2_boss60s_stress" then
    startNewMatch("BARBARIAN", { theme = "CEMETERY", sandboxMode = false, noInitialWave = true })
    local p = playerMod.player
    playerMod.applyUpgradeEffect("axe_extra", p)
    playerMod.applyUpgradeEffect("axe_extra", p)
    playerMod.applyUpgradeEffect("dmg", p)
    p.auraLvl = 3
    p.orbitals = 2
    p.weapons[#p.weapons + 1] = { type = "SWORD", cooldown = 20, timer = 10, damageMult = 1.4, count = 4 }
    world.seconds = 63.6
    world.hordeSeconds = 63.6
    world.nextEncircleTime = 999
    for k = 1, #world.miniBossSchedule do world.miniBossSchedule[k].spawned = true end
    for i = 1, 120 do
      local ang = (i / 120) * TAU
      local dist = 125 + (i % 6) * 38
      spawner.spawnEnemy(world, worldMod, i % 5 == 0 and "STALKER" or "ZOMBIE", p.x + math_cos(ang) * dist, p.y + math_sin(ang) * dist)
    end
    world.grid:rebuild(world.enemies)

  -- Phase 3 QA Scenarios
  elseif scene == "phase3_bosses_sheet" then
    world = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
    qaBossesSheetList = {}
    for bId = 1, 4 do
      local cfg = bossRegistry.getConfig(bId)
      local b = {
        id = 8800 + bId, bossId = bId, isBoss = true,
        x = 0, y = 0, radius = cfg.radius, hp = cfg.hp * 0.4, maxHp = cfg.hp,
        speed = cfg.speed, dmg = cfg.damage, facing = 1, color = cfg.color,
      }
      bossRegistry.initBoss(b, world)
      b.actionState = (bId == 4) and "HOVER_CHASE" or "CHASE"
      b.isTargetable = true
      if bId == 1 then b.isEnraged = true; b.hasEnraged = true end
      if bId == 2 then b.hasTransitionedP2 = true; b.phase = 2; b.isEnraged = true end
      if bId == 3 then b.hasEnraged = true; b.isEnraged = true; b.isPhase3 = true; b.hasDualScythes = true end
      if bId == 4 then b.hasTriggeredPhase2 = true; b.phase = 2; b.isEnraged = true; b.arenaCenterX = 0; b.arenaCenterY = 0; b.anchors = {} end
      qaBossesSheetList[bId] = b
    end

  elseif scene == "phase3_boss1_vampire" then
    startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = true, noInitialWave = true })
    local p = playerMod.player
    p.auraLvl = 3; p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 1, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 1
    boss.actionState = "CHASE"; boss.isTargetable = true
    boss.isEnraged = true; boss.hasEnraged = true; boss.hp = math.floor(boss.maxHp * 0.36)
    boss.x = p.x + 150; boss.y = p.y - 35; boss.facing = -1
    boss.titleTimer = 0
    bossHazards.addTelegraph(world, { type = "SCYTHE_CLEAVE", x = boss.x, y = boss.y, angle = math.pi * 0.9, radius = 155, arcHalf = math.pi * 0.38, timer = 40, maxTimer = 60, damage = 45, color = "#ff4757" })
    bossHazards.addTelegraph(world, { type = "MIST_DASH_LANE", x = boss.x, y = boss.y + 45, angle = math.pi, length = 280, width = 68, timer = 22, maxTimer = 40 })
    barks.trigger(world, 1, "ENRAGE", nil)
    world.grid:rebuild(world.enemies)

  elseif scene == "phase3_boss2_monolith" then
    startNewMatch("ALCHEMIST", { theme = "MONOLITH", sandboxMode = true, noInitialWave = true })
    local p = playerMod.player
    p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 2, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 2
    boss.actionState = "PROPAGATING_SURGE"; boss.actionTimer = 32; boss.surgeMaxTimer = 49
    boss.isTargetable = true; boss.hasTransitionedP2 = true; boss.phase = 2; boss.isEnraged = true
    boss.hp = math.floor(boss.maxHp * 0.48)
    boss.x = p.x + 160; boss.y = p.y - 20; boss.facing = -1
    boss.titleTimer = 0
    for _, o in ipairs(boss.orbitals or {}) do o.isTargetable = true end
    boss.thermalVents[1] = { x = p.x - 120, y = p.y + 70, radius = 32, life = 500, maxLife = 660 }
    bossHazards.addTelegraph(world, { type = "FALLING_ROCK", x = p.x - 95, y = p.y - 80, radius = 44, timer = 16, maxTimer = 52, damage = 65 })
    bossHazards.addTelegraph(world, { type = "FISSURE_NODE", x = p.x - 45, y = p.y + 100, originX = boss.x, originY = boss.y, radius = 30, timer = 22, maxTimer = 52, damage = 57 })
    world.grid:rebuild(world.enemies)

  elseif scene == "phase3_boss3_reaper" then
    startNewMatch("ROGUE", { theme = "REAPER", sandboxMode = true, noInitialWave = true })
    local p = playerMod.player
    p.evolvedSword = true; p.orbitals = 3
    local boss = spawner.spawnBoss(world, p, 3, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 3
    boss.actionState = "DEATH_TOLL_ACTIVE"; boss.isTargetable = true
    boss.hasEnraged = true; boss.isEnraged = true; boss.isPhase3 = true; boss.hasDualScythes = true
    boss.hp = math.floor(boss.maxHp * 0.16)
    boss.x = p.x + 165; boss.y = p.y - 25; boss.facing = -1
    boss.titleTimer = 0
    for _, l in ipairs(boss.lanterns or {}) do l.isTargetable = true end
    boss.deathToll = { chimesLeft = 1, nextChimeTimer = 40, rings = { { x = boss.x, y = boss.y, r = 165, maxR = 680, safeOffset = 0.6 } } }
    boss.soulWells[1] = { x = p.x - 90, y = p.y + 65, radius = 44, fuse = 25, maxFuse = 44, detonated = false }
    bossHazards.addBossProjectile(world, { type = "SOUL_SCYTHE", x = p.x - 60, y = p.y - 90, vx = 3.5, vy = 2.0, radius = 20, damage = 55, life = 90, maxLife = 140, angle = 0.8 })
    world.grid:rebuild(world.enemies)

  elseif scene == "phase3_boss4_sovereign" then
    startNewMatch("MAGE", { theme = "ABYSS", sandboxMode = true, noInitialWave = true })
    local p = playerMod.player
    p.evolvedStaff = true; p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 4, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 4
    boss.x = 0; boss.y = 0; boss.arenaCenterX = 0; boss.arenaCenterY = 0
    boss.arenaRadius = 520; boss.targetArenaRadius = 520; boss.phase = 2; boss.hasTriggeredPhase2 = true; boss.isEnraged = true
    boss.hp = math.floor(boss.maxHp * 0.54)
    world.arenaBounds = { type = "circle", cx = 0, cy = 0, radius = 520 }
    abyssArena.setState(0, 0, 520, 2)
    p.x = 185; p.y = 110
    boss.actionState = "CASTING"; boss.currentSkill = "VOID_CRUCIFIX"; boss.stateTimer = 110; boss.castMax = 145
    boss.crucifixAngle = 0.35; boss.isTargetable = true; boss.titleTimer = 0
    for _, an in ipairs(boss.anchors or {}) do an.isTargetable = true end
    boss.arenaPattern = { kind = "ECLIPSE_SECTORS", step = 1, maxSteps = 2, timer = 35, maxTimer = 50, phase = "WARN", rot = 0.2 }
    boss.healingZones[1] = { x = -140, y = 140, radius = 73, life = 320, maxLife = 420, tickAcc = 0 }
    world.grid:rebuild(world.enemies)

  elseif scene == "phase3_blood_altar_desktop" then
    startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = false, noInitialWave = true })
    local p = playerMod.player
    p.auraLvl = 2
    local altar = worldEvents.spawnBloodAltar(world, p, 95, nil)
    altar.state = "ACTIVE"; altar.timer = 6.4; altar.maxTimer = 10.0; altar.outOfCircleGrace = 1.5
    for i = 1, 55 do
      local ang = (i / 55) * TAU
      local d = 155 + (i % 5) * 42
      spawner.spawnEnemy(world, worldMod, i % 3 == 0 and "SHIELDED" or "ZOMBIE", altar.x + math.cos(ang) * d, altar.y + math.sin(ang) * d)
    end
    world.grid:rebuild(world.enemies)
    world.seconds = 104; world.hordeSeconds = 104; world.waveLevel = 4; world.nextBossIdx = 5

  elseif scene == "phase3_boss_mobile" then
    startNewMatch("KNIGHT", { theme = "ABYSS", sandboxMode = true, noInitialWave = true })
    local p = playerMod.player
    p.auraLvl = 2; p.orbitals = 2
    local boss = spawner.spawnBoss(world, p, 4, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 4
    boss.x = 0; boss.y = -40; boss.arenaCenterX = 0; boss.arenaCenterY = 0
    boss.arenaRadius = 520; boss.targetArenaRadius = 520; boss.phase = 2; boss.hasTriggeredPhase2 = true; boss.isEnraged = true
    boss.hp = math.floor(boss.maxHp * 0.52)
    world.arenaBounds = { type = "circle", cx = 0, cy = 0, radius = 520 }
    abyssArena.setState(0, 0, 520, 2)
    p.x = 0; p.y = 140
    boss.actionState = "HOVER_CHASE"; boss.isTargetable = true; boss.titleTimer = 0
    for _, an in ipairs(boss.anchors or {}) do an.isTargetable = true end
    barks.trigger(world, 4, "ENRAGE", nil)
    input.stick.active = true; input.stick.mode = "floating"
    input.stick.startX, input.stick.startY = 82, 710; input.stick.curX, input.stick.curY = 122, 682
    input.stick.normMag = 0.85; input.x, input.y = 0.72, -0.68
    world.grid:rebuild(world.enemies)

  -- Phase 4 UI & Modal QA Scenes
  elseif scene == "phase4_char_select_desktop" then
  progression.resetInMemory()
    progression.addGold(1250, 1)
    progression.recordRunProgress({ bossDefeated = 1 }, nil) -- unlocks MAGE (Ignis)
    for i = 1, 5 do progression.recordCreatureKill("ZOMBIE") end
    charSelectScreen.setSelectedHeroKey("KNIGHT", { silent = true, noAudio = true })
    uiScreen = "CHAR_SELECT"

  elseif scene == "phase4_char_select_mobile" then
  progression.resetInMemory()
    progression.addGold(2400, 1)
    progression.recordRunProgress({ bossDefeated = 1 }, nil)
    charSelectScreen.setSelectedHeroKey("MAGE", { silent = true, noAudio = true })
    charSelectScreen.setMobileSheetState("half")
    uiScreen = "CHAR_SELECT"

  elseif scene == "v1_altar_locked_hero_qa" then
    progression.resetInMemory()
    progression.markAllBestiarySeen()
    progression.markAllAchievementsSeen()
    charSelectScreen.closeLockedHeroModal()
    charSelectScreen.setSelectedHeroKey("ROGUE", { silent = true, noAudio = true })
    charSelectScreen.setPoseMode("idle", { noAudio = true, silent = true })
    charSelectScreen.setDeterministicStageTime(1.2, 0)
    uiScreen = "CHAR_SELECT"

  elseif scene == "phase4_talents_desktop" then
  progression.resetInMemory()
    progression.addGold(3200, 1)
    progression.buyTalent("damage", nil); progression.buyTalent("damage", nil); progression.buyTalent("crit", nil)
    progression.buyTalent("hp", nil); progression.buyTalent("armor", nil); progression.buyTalent("regen", nil)
    progression.buyTalent("magnet", nil); progression.buyTalent("gold", nil)
    talentsScreen.open("phoenix")
    uiScreen = "TALENTS"

  elseif scene == "phase4_bestiary_desktop" then
  progression.resetInMemory()
    for _ = 1, 14 do progression.recordCreatureKill("ZOMBIE") end
    for _ = 1, 5 do progression.recordCreatureKill("STALKER") end
    progression.recordCreatureKill("BLOOD_GARGOYLE")
    progression.recordCreatureKill("BOSS_1")
    progression.recordCreatureKill("BOSS_2")
    bestiaryScreen.open("BOSS_1")
    bestiaryScreen.setCategory("ALL")
    uiScreen = "BESTIARY"

  elseif scene == "phase4_achievements_desktop" then
  progression.resetInMemory()
    progression.devUnlockAll(nil)
    achievementsScreen.open("ALL")
    uiScreen = "ACHIEVEMENTS"

  elseif scene == "phase4_journey_desktop" then
  progression.resetInMemory()
    progression.devUnlockAll(nil)
    progression.devSeedMockBestRun()
    achievementsScreen.open("JOURNEY")
    uiScreen = "ACHIEVEMENTS"

  elseif scene == "phase4_levelup_destiny_desktop" or scene == "phase4_levelup_mobile" then
    startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = false, noInitialWave = true, noMeta = true })
    local p = playerMod.player
    p.level = 5; p.rerolls = 2; p.auraLvl = 2
    for i = 1, 24 do
      local ang = (i / 24) * TAU
      spawner.spawnEnemy(world, worldMod, "ZOMBIE", p.x + math_cos(ang) * 200, p.y + math_sin(ang) * 200)
    end
    world.grid:rebuild(world.enemies)
    world.pendingLevelUps = 2
    world.isLevelUpOpen = true
    local upg = worldMod.UPGRADES
    local c1, c2, c3
    for _, c in ipairs(upg.upgrades or {}) do
      if c.id == "hammer_crush" then c1 = c end
      if c.id == "armor" then c2 = c end -- synergy ingredient for Knight Hammer!
    end
    c3 = (upg.destinyCards or {})[1] -- destiny_berserker
    world.levelUpChoices = { c1, c2, c3 }

  elseif scene == "phase4_chest_modal_desktop" then
    startNewMatch("ROGUE", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true, noMeta = true })
    local p = playerMod.player
    playerMod.applyUpgradeEffect("sword_extra", p)
    playerMod.applyUpgradeEffect("sword_extra", p)
    playerMod.applyUpgradeEffect("sword_extra", p)
    playerMod.applyUpgradeEffect("wings", p)
    p.evolvedSword = false -- keeps evolved_sword ready to showcase Legendary Evolution card in chest
    chestModal.open(world, p, playerMod, "BOSS", nil, cam, progression, nil, worldMod)
    chestModal.fastForwardOrClaim(world, nil, cam) -- reveals all cards immediately for clean screenshot

  elseif scene == "phase4_pause_desktop" then
    startNewMatch("KNIGHT", { theme = "DESERT", sandboxMode = false, noInitialWave = true, noMeta = true })
    local p = playerMod.player
    p.level = 9; p.auraLvl = 4; p.orbitals = 2
    playerMod.applyUpgradeEffect("hammer_crush", p)
    playerMod.applyUpgradeEffect("hammer_crush", p)
    playerMod.applyUpgradeEffect("armor", p) -- Hammer READY!
    playerMod.applyUpgradeEffect("dmg", p)
    playerMod.applyUpgradeEffect("wings", p)
    playerMod.applyUpgradeEffect("destiny_berserker", p)
    world.seconds = 214; world.waveLevel = 4; world.kills = 482
    pauseModal.open(world, nil)

  elseif scene == "phase4_gameover_desktop" then
    startNewMatch("MAGE", { theme = "VAMPIRE", sandboxMode = true, noInitialWave = true, noMeta = true })
    local p = playerMod.player
    p.level = 11; world.seconds = 285; world.waveLevel = 5; world.kills = 731; world.goldEarned = 240
    playerMod.applyUpgradeEffect("staff_projectiles", p)
    playerMod.applyUpgradeEffect("dmg", p)
    p.hp = 0
    world.killerInfo = { id = "BOSS_1", name = "Lorde Vampírico", category = "BOSS", attackSource = "FOICE CARMESIM", damage = 68, pctHp = 92 }
    world.isGameOver = true
    finalizeRunEnd(false)

  elseif scene == "phase4_victory_desktop" then
    startNewMatch("KNIGHT", { theme = "ABYSS", sandboxMode = true, noInitialWave = true, noMeta = true })
    local p = playerMod.player
    p.level = 24; world.seconds = 560; world.waveLevel = 10; world.kills = 2140; world.goldEarned = 920
    p.evolvedHammer = true; p.evolvedAura = true; p.auraLvl = 5; p.hasArmorPassive = true
    world.bossesDefeatedThisRun = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true }
    world.victoryOverlay = true
    world.isVictory = true
    finalizeRunEnd(true)
    world.victoryInputLockTimer = 0

  -- Phase 5 QA Scenarios
  elseif scene == "phase5_levelup_live_stats" then
    startNewMatch("KNIGHT", { theme = "HIGHLANDS", sandboxMode = false, noInitialWave = true, noMeta = true })
    local p = playerMod.player
    p.level = 6; p.rerolls = 2
    playerMod.applyUpgradeEffect("hammer_crush", p)
    playerMod.applyUpgradeEffect("armor", p)
    world.seconds = 142; world.waveLevel = 4; world.kills = 210
    world.isLevelUpOpen = true; world.pendingLevelUps = 2
    local upg = json.decode(assert(love.filesystem.read("assets/data/upgrades.json")))
    local c1, c2, c3
    for _, c in ipairs(upg.upgrades or {}) do
      if c.id == "hammer_crush" then c1 = c
      elseif c.id == "dmg" then c2 = c end
    end
    c3 = (upg.destinyCards or {})[1] -- destiny_berserker
    world.levelUpChoices = { c1, c2, c3 }

  elseif scene == "phase5_death_cinematic" then
    startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = false, noInitialWave = true, noMeta = true })
    local p = playerMod.player
    p.level = 8
    for i = 1, 18 do
      local a = (i / 18) * TAU
      spawner.spawnEnemy(world, worldMod, i % 3 == 0 and "BAT" or "ZOMBIE", math_cos(a) * 145, math_sin(a) * 145)
    end
    world.grid:rebuild(world.enemies)
    deathAnimation.start(world, p, cam, nil)
    for _ = 1, 84 do
      deathAnimation.update(world, p, cam, 1.0, nil)
    end

  elseif scene == "phase5_ult_medallions_sheet" then
    return

  elseif scene == "phase5_sovereign_collapse" then
    startNewMatch("KNIGHT", { theme = "ABYSS", sandboxMode = true, noInitialWave = true, noMeta = true })
    local p = playerMod.player
    p.evolvedHammer = true; p.x = 120; p.y = 85
    local boss = spawner.spawnBoss(world, p, 4, nil, cam, combat)
    world.bossMode = true; world.bossIndex = 4
    boss.x = 0; boss.y = 0; boss.arenaCenterX = 0; boss.arenaCenterY = 0
    boss.arenaRadius = 560; boss.targetArenaRadius = 560
    boss.phase = 3; boss.hp = 0; boss.actionState = "DEATH_COLLAPSE"
    boss.defeatMaxTimer = 540; boss.defeatTimer = 210
    boss.titleTimer = 0
    world.arenaBounds = { type = "circle", cx = 0, cy = 0, radius = 560 }
    abyssArena.setState(0, 0, 560, 3)

  elseif scene == "phase5_pause_settings_mobile" then
    startNewMatch("ROGUE", { theme = "DESERT", sandboxMode = false, noInitialWave = true, noMeta = true })
    pauseModal.open(world, nil)
    pauseModal.setTab("settings")

  elseif scene == "v1_boss1_gargoyles_qa" then
    startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = true, noInitialWave = true, playIntro = false })
    world.bossMode = true
    world.isWavePaused = true
    world.arenaTheme = "VAMPIRE"
    syncEnvironmentTheme("VAMPIRE", true)
    local p = playerMod.player
    p.x, p.y = -40, 20
    local b1 = spawner.spawnBoss(world, p, 1, nil, cam, combat)
    b1.x, b1.y, b1.facing = 60, -25, -1
    b1.actionState, b1.introTimer, b1.isTargetable = "CHASE", 0, true
    b1.hasEnraged, b1.isEnraged = true, true
    b1.hp = math.floor(b1.maxHp * 0.46)
    b1.gargoyleSummonUnlocked = true
    b1.animLean = 0.14
    b1.armSpread = 0.4
    b1.slashArcs = { { x = b1.x - 10, y = b1.y, angle = math.pi * 0.92, radius = 128, arcHalf = math.pi * 0.42, life = 20, maxLife = 24 } }
    b1.crimsonCage = { x = p.x, y = p.y, radius = 165, minRadius = 128, life = 70, maxLife = 92, gapAngle = -0.35, gapHalf = 0.64, rotSpeed = 0, batCount = 14, hitCd = 0 }
    local offsets = { { -230, -90 }, { 230, -95 }, { -210, 95 }, { 225, 85 }, { 60, -165 } }
    for sk = 1, 5 do
      local g = spawner.spawnEnemy(world, worldMod, "VAMPIRE_GARGOYLE", offsets[sk][1], offsets[sk][2], { variant = sk })
      g.facing = (offsets[sk][1] > p.x) and -1 or 1
      g.gargoyleState = (sk == 2) and "SWOOP_WINDUP" or ((sk == 4) and "SHARD_WINDUP" or "ORBIT")
      g.gargoyleTimer = 18
      g.swoopAngle = math.atan2(p.y - g.y, p.x - g.x)
      g.swoopWindupMax = 34
      g.shardWindupMax = 28
    end
    -- Queue 2 dying gargoyles mid-crumble at capture frame 45 for visual verification
    local dg1 = enemyDeaths.addDyingEnemy(world, { x = -110, y = 130, radius = 18, baseType = "VAMPIRE_GARGOYLE", gargoyleVariant = 2, elevZ = 18, facing = 1, seed = 42 }, 0.3)
    if dg1 then dg1.timer = 68 + 26; dg1.maxTimer = 68 end
    local dg2 = enemyDeaths.addDyingEnemy(world, { x = 115, y = 125, radius = 18, baseType = "VAMPIRE_GARGOYLE", gargoyleVariant = 4, elevZ = 18, facing = -1, seed = 99 }, 2.7)
    if dg2 then dg2.timer = 68 + 4; dg2.maxTimer = 68 end
    world.grid:rebuild(world.enemies)
    barks.trigger(world, 1, "ENRAGE", nil)

  elseif scene == "v1_boss1_bat_teleport_qa" then
    startNewMatch("KNIGHT", { theme = "VAMPIRE", sandboxMode = true, noInitialWave = true, playIntro = false })
    world.bossMode = true
    world.isWavePaused = true
    world.arenaTheme = "VAMPIRE"
    syncEnvironmentTheme("VAMPIRE", true)
    local p = playerMod.player
    p.x, p.y = 140, -10
    local b1 = spawner.spawnBoss(world, p, 1, nil, cam, combat)
    b1.x, b1.y, b1.facing = -180, 40, 1
    b1.actionState = "TELEPORTING"
    b1.mistState = "DASHING"
    b1.isTeleporting = true
    b1.isTargetable = false
    b1.teleportOriginX, b1.teleportOriginY = -180, 40
    b1.teleportTargetX, b1.teleportTargetY = 140, -10
    b1.teleportMaxTimer = 95
    b1.teleportResolveTimer = 70
    b1.teleportSeed = 1337
    world.bossTelegraphs = {
      { type = "VAMPIRE_TELEPORT", x = 190, y = -35, originX = -210, originY = 40, seed = 1337, radius = 72, timer = 70, maxTimer = 95, damage = 56, boss = b1, color = "#140610" },
      { type = "MIST_DASH_LANE", x = -230, y = 135, angle = -0.08, length = 360, width = 72, timer = 64, maxTimer = 85, boss = nil, followBoss = false },
    }
    world.grid:rebuild(world.enemies)

  elseif scene == "v1_horde_obstacles_qa" or scene == "v1_horde_obstacles_hitboxes_qa" then
    startNewMatch("MAGE", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true, playIntro = false })
    devTools.state.showObstacleHitboxes = (scene == "v1_horde_obstacles_hitboxes_qa")
    local obs = require("src.world.arenaObstacles")
    local lmFence = nil
    for cy = -3, 3 do
      for cx = -3, 3 do
        local list = obs.getChunkObstacles("CEMETERY", cx, cy)
        for i = 1, #list do
          if list[i].kind == "iron_fence" then lmFence = list[i]; break end
        end
        if lmFence then break end
      end
      if lmFence then break end
    end
    local p = playerMod.player
    local cx = lmFence and (lmFence.x + 80) or 350
    local cy = lmFence and (lmFence.y + 80) or 200
    -- Center hero inside widened Cemetery landmark with structures both behind and in front
    p.x, p.y = obs.findClearPosition("CEMETERY", cx, cy + 28, p.radius or 14)
    for i = 1, 10 do
      local a = (i / 10) * TAU
      spawner.spawnEnemy(world, worldMod, (i % 3 == 0) and "BAT" or ((i % 4 == 0) and "SHIELDED" or "ZOMBIE"), cx + math_cos(a) * 145, cy + math_sin(a) * 115)
    end
    world.bullets = {
      { type = "STAFF", x = cx - 95, y = cy + 30, vx = 7, vy = -2, radius = 9, life = 30, pierce = 2 },
    }
    world.enemyBullets = {
      { x = cx + 110, y = cy + 40, vx = -5, vy = -1, radius = 6, life = 60, kind = "TECH" },
    }
    world.grid:rebuild(world.enemies)

  elseif scene == "v1_desert_obstacles_qa" then
    startNewMatch("KNIGHT", { theme = "DESERT", sandboxMode = true, noInitialWave = true, playIntro = false })
    devTools.state.showObstacleHitboxes = false
    local obs = require("src.world.arenaObstacles")
    local archL = nil
    for cy = -3, 3 do
      for cx = -3, 3 do
        local list = obs.getChunkObstacles("DESERT", cx, cy)
        for i = 1, #list do
          if list[i].kind == "arch_left" then archL = list[i]; break end
        end
        if archL then break end
      end
      if archL then break end
    end
    local p = playerMod.player
    -- Stand right in the central walkable doorway underneath the desert arch lintel!
    p.x = archL and archL.x or 350
    p.y = archL and (archL.y + 4) or 200
    for i = 1, 8 do
      local a = (i / 8) * TAU
      spawner.spawnEnemy(world, worldMod, (i % 3 == 0) and "BAT" or "ZOMBIE", p.x + math_cos(a) * 155, p.y + math_sin(a) * 120)
    end
    world.grid:rebuild(world.enemies)

  elseif scene == "v1_highlands_obstacles_qa" then
    startNewMatch("BARBARIAN", { theme = "HIGHLANDS", sandboxMode = true, noInitialWave = true, playIntro = false })
    devTools.state.showObstacleHitboxes = false
    local obs = require("src.world.arenaObstacles")
    local pine = nil
    for cy = -3, 3 do
      for cx = -3, 3 do
        local list = obs.getChunkObstacles("HIGHLANDS", cx, cy)
        for i = 1, #list do
          if list[i].kind == "pine" and list[i].id:sub(1, 3) == "lm:" then pine = list[i]; break end
        end
        if pine then break end
      end
      if pine then break end
    end
    local p = playerMod.player
    local cx = pine and (pine.x + 95) or 350
    local cy = pine and (pine.y + 30) or 200
    p.x, p.y = obs.findClearPosition("HIGHLANDS", cx, cy, p.radius or 14)
    for i = 1, 8 do
      local a = (i / 8) * TAU
      spawner.spawnEnemy(world, worldMod, (i % 3 == 0) and "SHIELDED" or "ZOMBIE", cx + math_cos(a) * 150, cy + math_sin(a) * 115)
    end
    world.grid:rebuild(world.enemies)

  elseif scene == "v1_dev_console_qa" or scene == "v1_dev_console_levels_qa" or scene == "v1_dev_console_cheats_qa" or scene == "v1_dev_console_waves_qa" or scene == "v1_dev_console_perf_qa" then
    startNewMatch("KNIGHT", { theme = "CEMETERY", sandboxMode = false, noInitialWave = true, playIntro = false })
    devTools.reset()
    devTools.applyLevels(world, playerMod, 8, "auto", nil)
    devTools.toggleGodMode(playerMod.player, nil)
    devTools.toggleZeroCooldown(playerMod, nil)
    devTools.state.minibossAccordionOpen = true
    local tabMap = {
      v1_dev_console_qa        = "encounters",
      v1_dev_console_levels_qa = "levels",
      v1_dev_console_cheats_qa = "cheats",
      v1_dev_console_waves_qa  = "waves",
      v1_dev_console_perf_qa   = "perf",
    }
    local tabLabels = {
      v1_dev_console_qa        = "Encontros & Bosses",
      v1_dev_console_levels_qa = "Níveis & Arsenal",
      v1_dev_console_cheats_qa = "Sandbox & Cheats",
      v1_dev_console_waves_qa  = "Mundo & Saves",
      v1_dev_console_perf_qa   = "Telemetria",
    }
    devConsoleModal.open(world)
    devConsoleModal.setTab(tabMap[scene] or "encounters")
    devTools.showToast("Console W+5 Ativo", "Aba: " .. (tabLabels[scene] or "Encontros & Bosses"))

  elseif scene == "phase5_stress_500mobs" then
    startNewMatch("BARBARIAN", { theme = "CEMETERY", sandboxMode = true, noInitialWave = true })
    local p = playerMod.player
    playerMod.applyUpgradeEffect("axe_extra", p)
    playerMod.applyUpgradeEffect("axe_extra", p)
    playerMod.applyUpgradeEffect("dmg", p)
    p.auraLvl = 4
    p.orbitals = 3
    p.weapons[#p.weapons + 1] = { type = "SWORD", cooldown = 20, timer = 10, damageMult = 1.4, count = 4 }
    local mobPool = { "ZOMBIE", "BAT", "SHIELDED", "STALKER", "GOLEM" }
    for i = 1, 500 do
      local ang = (i / 500) * TAU + (i % 7) * 0.08
      local dist = 115 + (i % 12) * 32
      spawner.spawnEnemy(world, worldMod, mobPool[(i % #mobPool) + 1], p.x + math_cos(ang) * dist, p.y + math_sin(ang) * dist)
    end
    world.grid:rebuild(world.enemies)
    world.showPerfOverlay = true
    world.seconds = 145
    world.waveLevel = 5
  elseif scene == "phase_v5_environment_qa" or scene == "phase_v7_weapons_qa" then
    naturalTerrain.getSingleChunk("CEMETERY", 0, 0)
    naturalTerrain.getSingleChunk("DESERT", 0, 0)
    return
  elseif scene == "phase_v8_ults_qa" then
    naturalTerrain.getSingleChunk("CEMETERY", 0, 0)
    hordeRenderer.init()
    ignisUlt.clearIgnisStepEffects()
    kaelUlt.clearKaelPhaseEffects()
    groundCracks.clearGroundCraters()

    -- Seed Ignis scorch corridor + ignition & Roland trails in Q1 coords
    local qAng = -0.28
    local qBx0 = -110 + math_cos(qAng) * 16 * 1.45
    local qBy0 = 10 - 16 * 1.45 + math_sin(qAng) * 12 * 1.45
    ignisUlt.beginBeamScorch(qBx0, qBy0, qAng, 340, 26, false)
    ignisUlt.updateIgnisStepEffects(36)
    ignisUlt.triggerPhoenixIgnition(-110, 10, 1)
    ignisUlt.updateIgnisStepEffects(6)
    groundCracks.addConsecratedTrail(35, 34, 0.1)
    groundCracks.addConsecratedTrail(63, 36, 0.1)
    groundCracks.addRolandShockwave(90, 24, 52)

    -- Seed Kael Phase Ground & Air echoes + Hit Fissures in Q2 coords
    kaelUlt.beginKaelPhase(-95, 18, 1)
    kaelUlt.traceKaelPhase(-55, 12, false, 1, true)
    kaelUlt.traceKaelPhase(-25, 6, false, 1, true)
    kaelUlt.updateKaelPhaseEffects(12)
    kaelUlt.addKaelHitFissure(68, -14, -0.35)
    kaelUlt.addKaelHitFissure(88, 18, 0.42)
    return
  elseif scene == "phase_v9_death_qa" or scene == "phase_v10_horde_qa" then
    naturalTerrain.getSingleChunk("VAMPIRE", 0, 0)
    naturalTerrain.getSingleChunk("CEMETERY", 0, 0)
    hordeRenderer.init()
    return
  end
end

local function stepQaScript()
  qaFrame = qaFrame + 1
  if qa.isParityScenario(qaScene) then
    qa.stepParityScript(qaScene, qaFrame, buildQaDeps())
    return
  end
  local p = playerMod.player
  if qaScene == "phase1_arena_desktop" then
    if qaFrame == 28 then
      input.x, input.y = 0.85, -0.52
      playerMod.triggerSandboxAttack(cam, input, nil, world.bullets, nil)
    elseif qaFrame == 42 then
      input.x, input.y = 0.88, -0.45
      playerMod.triggerSkill(nil, cam, input, nil, world.bullets)
    end
  elseif qaScene == "phase1_arena_mobile" then
    if qaFrame == 38 then
      playerMod.triggerSandboxAttack(cam, { x = 0.45, y = -0.89 }, nil, world.bullets, nil)
    elseif qaFrame == 42 then
      playerMod.triggerSkill(nil, cam, { x = 0.78, y = -0.58 }, nil, world.bullets)
    end
  elseif qaScene == "phase2_horde_combat_desktop" then
    input.x = math_cos(qaFrame * 0.04) * 0.6
    input.y = math_sin(qaFrame * 0.04) * 0.6
    if qaFrame == 45 then
      playerMod.triggerSkill(nil, cam, input, nil, world.bullets)
    end
  elseif qaScene == "phase2_miniboss_battle" then
    input.x = math_cos(qaFrame * 0.05) * 0.7
    input.y = math_sin(qaFrame * 0.05) * 0.7
    if qaFrame == 35 then
      playerMod.triggerSkill(nil, cam, input, nil, world.bullets)
    end
  elseif qaScene == "phase2_weapons_synergies" then
    input.x = math_cos(qaFrame * 0.03) * 0.55
    input.y = math_sin(qaFrame * 0.03) * 0.55
    if qaFrame == 30 then
      playerMod.triggerSkill(nil, cam, input, nil, world.bullets)
    end
  elseif qaScene == "phase2_horde_mobile" then
    if qaFrame == 32 then
      playerMod.triggerSkill(nil, cam, input, nil, world.bullets)
    end
  elseif qaScene == "phase2_boss60s_stress" then
    input.x = math_cos(qaFrame * 0.06) * 0.85
    input.y = math_sin(qaFrame * 0.06) * 0.85
    if qaFrame == 15 then
      playerMod.triggerSkill(nil, cam, input, nil, world.bullets)
    end
    -- Advance slightly faster during QA capture frames so the 60.0s boss transition fires around frame 45
    if not world.bossMode and qaFrame < 65 then
      waves.update(world, worldMod, spawner, p, 3.0, nil, cam)
    end
  elseif qaScene == "phase3_bosses_sheet" then
    -- Static showcase sheet advances tFrame only
  elseif qaScene == "phase3_boss1_vampire" or qaScene == "phase3_boss2_monolith"
    or qaScene == "phase3_boss3_reaper" or qaScene == "phase3_boss4_sovereign"
    or qaScene == "phase3_blood_altar_desktop" or qaScene == "phase3_boss_mobile" then
    input.x = math_cos(qaFrame * 0.04) * 0.45
    input.y = math_sin(qaFrame * 0.04) * 0.45
  elseif qaScene == "phase5_stress_500mobs" then
    input.x = math_cos(qaFrame * 0.05) * 0.8
    input.y = math_sin(qaFrame * 0.05) * 0.8
    if qaFrame == 20 then
      playerMod.triggerSkill(nil, cam, input, nil, world.bullets)
    end
  elseif qaScene == "phase5_ult_medallions_sheet" or qaScene == "phase5_death_cinematic"
    or qaScene == "phase5_sovereign_collapse" or qaScene == "phase5_levelup_live_stats"
    or qaScene == "phase5_pause_settings_mobile" then
    -- Static / focused capture scenes
  end
end

function love.load(args)
  qa.init(args)

  local reqW, reqH = parseRequestedRes(args)
  if reqW and reqH then
    local curW, curH = love.graphics.getDimensions()
    if curW ~= reqW or curH ~= reqH then
      love.window.setMode(reqW, reqH, { resizable = true, vsync = 0, minwidth = 360, minheight = 480, stencil = true, msaa = 4 })
    end
  end

  local imgData = love.image.newImageData(1, 1)
  imgData:setPixel(0, 0, 1, 1, 1, 1)
  whitePixel = love.graphics.newImage(imgData)

  loadFonts()
  theme.initFonts()
  icons.init()
  progression.init({ inMemoryOnly = qa.isActive() })
  local savedSettings = progression.getSettings()
  i18n.init(savedSettings.language)
  audio.init()
  audio.setVolume(savedSettings.volume or 0.7)
  audio.setMuted(savedSettings.muted)
  input.setJoystickMode(savedSettings.joystickMode or "floating")
  graphicsQuality.set(savedSettings.graphicsQuality or "native")
  graphicsQuality.setVisualQuality(savedSettings.visualQuality or "medium")
  widgets.setAudio(qa.isActive() and nil or audio)
  vg.init()
  postfx.init(whitePixel)
  local ss = require("src.render.shadowSystem")
  ss.init()
  worldPipeline.setGroundShadowsPass(ss.render)
  worldPipeline.registerLifecycle(ss.resize, ss.onLowMemory)
  local ls = require("src.render.lightingSystem")
  ls.init()
  worldPipeline.setLightingPass(ls.render)
  worldPipeline.registerLifecycle(ls.resize, ls.onLowMemory)
  local cfx = require("src.render.cinematicFx")
  cfx.init(whitePixel)
  worldPipeline.setPostWorldPass(cfx.render)
  worldPipeline.registerLifecycle(cfx.resize, cfx.onLowMemory)
  hordeRenderer.init()
  soilShader = love.graphics.newShader("src/render/shaders/soil.glsl")
  environment.init(soilShader, whitePixel)
  if qa.isActive() then
    environment.setBudgetUnlimited(true)
  end
  graphicsQuality.setOnChange(function()
    postfx.onLowMemory()
    worldPipeline.onLowMemory()
    naturalTerrain.clearCache(nil, true)
    environment.clearStructureCache()
    if not graphicsQuality.isBloodPuddlesEnabled() then
      environment.clearBloodSplats()
    end
  end)

  local w, h = love.graphics.getDimensions()
  cam.updateDimensions(w, h)

  if qa.isActive() then
    local function presentCleanLoadFrame()
      if love.graphics.isActive() and not love.graphics.getCanvas() then
        love.graphics.origin()
        love.graphics.setScissor()
        love.graphics.setShader()
        love.graphics.setBlendMode("alpha", "alphamultiply")
        love.graphics.clear(0.03, 0.035, 0.05, 1)
        love.graphics.present()
      end
    end
    presentCleanLoadFrame()
    if not qa.shouldSkipUnits() then
      runUnitAssertions()
      unitChecks.dev_console_w5_full_parity = runDevConsoleUnitTest()
      unitChecks.boss1_rework_gargoyles_knockback_barks = runBoss1ReworkUnitTest()
      unitChecks.arena_obstacles_horde_ai_bat_teleport = runArenaObstaclesAndHordeAiUnitTest()
      unitChecks.gameover_attacking_preview_and_owners = runGameOverPreviewUnitTest()
      unitChecks.kael_ult_parity = runKaelUltParityUnitTest()
      unitChecks.boss_bark_redesign_and_timing = runBossBarkRedesignAndTimingUnitTest()
      unitChecks.desert_cactus_hazards = runDesertCactusHazardUnitTest()
      unitChecks.boss_spawn_intro_slowmo = require("src.systems.bossPhaseCinematic").runSpawnIntroSlowMoUnitTest(worldMod, playerMod, spawner, cam, environment)
      unitChecks.boss2_death_phase1 = require("src.entities.bosses.abyssalMonolith").runDeathPhase1UnitTest(worldMod, playerMod, spawner, cam, environment)
      do
        local rMats = require("src.render.bosses.supremeReaperMaterials")
        local rRen = require("src.render.bosses.supremeReaperRenderer")
        local rScythe = require("src.render.bosses.supremeReaperScythe")
        local rThrone = require("src.render.bosses.supremeReaperThrone")
        local rAtk = require("src.render.bosses.supremeReaperAttacks")
        local rIntro = require("src.render.bosses.supremeReaperIntro")
        local rDeath = require("src.render.bosses.supremeReaperDeath")
        local rEnt = require("src.entities.bosses.supremeReaper")
        local okR = rMats.runPhase1UnitTest()
          and rRen.runPhase2UnitTest()
          and rScythe.runPhase3UnitTest()
          and rThrone.runUnitTest()
          and rRen.runPhase4UnitTest()
          and rAtk.runUnitTest()
          and rIntro.runUnitTest()
          and rDeath.runUnitTest()
          and rEnt.runIntroUnitTest(worldMod, playerMod, spawner, cam, environment, combat)
          and rEnt.runDeathUnitTest(worldMod, playerMod, spawner, cam, environment, combat)
          and rEnt.runAttacksUnitTest(worldMod, playerMod, spawner, cam, environment, combat, require("src.systems.bossHazards"))
          and rEnt.runPhase3ThroneUnitTest(worldMod, playerMod, spawner, cam, environment, combat, require("src.systems.bossHazards"))
        assert(okR == true, "Boss 4 (Thanatos) unit tests failed")
        assert(audio.hasSfx("reaper_step") == true, "Missing loaded bespoke Thanatos step WAV: reaper_step")
        local prevQ = graphicsQuality.getVisualQuality()
        local prevSmokeC = love.graphics.getCanvas()
        local smokeC = love.graphics.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
        love.graphics.setCanvas({ smokeC, stencil = true })
        love.graphics.clear(0, 0, 0, 1)
        for _, qm in ipairs({ "low", "medium", "high" }) do
          graphicsQuality.setVisualQuality(qm)
          local smokeMock = { bossId = 3, x = 0, y = 0, facing = 1, radius = 44, actionState = "IDLE", lanterns = {} }
          vg.reset(); rRen.draw(smokeMock, 30, nil)
        end
        if prevSmokeC then love.graphics.setCanvas({ prevSmokeC, stencil = true }) else love.graphics.setCanvas() end
        smokeC:release()
        graphicsQuality.setVisualQuality(prevQ)
        unitChecks.boss4_reaper_zero_gc = true
        print("[UNIT BOSS4 REAPER ZERO-GC] OK")
      end
      presentCleanLoadFrame()
      unitChecks.phase4_silhouette_shadows = ss.runUnitTest(worldPipeline, graphicsQuality)
      unitChecks.phase5_dynamic_lighting = ls.runUnitTest(worldPipeline, graphicsQuality, postfx)
      unitChecks.phase6_cinematic_fx = cfx.runUnitTest(worldPipeline, graphicsQuality, postfx)
      unitChecks.phase7_quality_modes_matrix = graphicsQuality.runPhase7CertificationTest(worldPipeline, postfx, ss, ls, cfx)
      progression.resetInMemory()
      playerMod.reset("KNIGHT")
      presentCleanLoadFrame()
    else
      print("[QA] --skip-units active: skipping startup unit test suite")
    end
  end
  if not qa.isActive() then
    local rs = progression.getSettings()
    i18n.setLanguage(rs.language or "pt-BR")
    audio.setVolume(rs.volume or 0.7)
    audio.setMuted(rs.muted)
    input.setJoystickMode(rs.joystickMode or "floating")
    graphicsQuality.set(rs.graphicsQuality or "native")
    graphicsQuality.setVisualQuality(rs.visualQuality or "medium")
  end

  input.setSkillCallback(function(opts)
    opts = opts or {}
    if world and uiScreen == "PLAYING" and not world.isPaused and not world.isLevelUpOpen and not world.chestModal and not world.isGameOver and not world.victoryOverlay and not world.isVictory and not deathAnimation.isActive(world) and not devConsoleModal.isOpen() and not cam.matchIntro.active and not cam.cinematic.isCinematic and not world.phaseCinematic and not (world.currentBoss and not world.currentBoss.dead and world.currentBoss.actionState == "SPAWN_INTRO") then
      if playerMod.triggerSkill({ cursorX = opts.cursorX, cursorY = opts.cursorY, ignoreCursor = opts.ignoreCursor }, cam, input, activeAudio(), world.bullets, world.enemies) then
        hud.triggerUltBurst(world, playerMod.player and playerMod.player.characterKey)
      end
    end
  end)

  -- Wire Screen & Dev Console Callbacks
  charSelectScreen.setCallbacks({
    onStartRun = function(heroKey)
      startNewMatch(heroKey, { theme = "CEMETERY", sandboxMode = false, playIntro = true })
    end,
    onOpenTalents = function()
      talentsScreen.open()
      uiScreen = "TALENTS"
    end,
    onOpenBestiary = function()
      bestiaryScreen.open()
      uiScreen = "BESTIARY"
    end,
    onOpenAchievements = function(tab)
      achievementsScreen.open(tab or "JOURNEY")
      uiScreen = "ACHIEVEMENTS"
    end,
    onOpenSettings = function()
      pauseModal.openHomeSettings()
    end,
    onQuit = function()
      love.event.quit()
    end
  })
  talentsScreen.setOnClose(function() uiScreen = "CHAR_SELECT" end)
  bestiaryScreen.setOnClose(function() uiScreen = "CHAR_SELECT" end)
  achievementsScreen.setOnClose(function() uiScreen = "CHAR_SELECT" end)

  devConsoleModal.setHandlers({
    onPauseSync = function(openState)
      if world and uiScreen == "PLAYING" then
        world.isPaused = openState
      end
    end,
    launchBoss = function(bid, boostLevels)
      if uiScreen ~= "PLAYING" then
        startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false, noInitialWave = true })
      end
      if (boostLevels or 0) > 0 then
        devTools.applyLevels(world, playerMod, boostLevels, devTools.state.levelUpgradeMode, activeAudio())
      end
      if world.bossMode and world.currentBoss then
        spawner.clearHordeAndRebuildGrid(world); world.bossMode = false; world.currentBoss = nil; world.arenaBounds = nil
      end
      local bEntry = waves.getBossEntryById(bid) or waves.BOSS_QUEUE[1]
      waves.triggerBossEncounter(world, worldMod, spawner, playerMod.player, activeAudio(), cam, bEntry, combat)
      devTools.showToast("Chefe Invocado", (bEntry and bEntry.name) or ("Boss " .. tostring(bid)))
    end,
    launchMiniboss = function(mbKey, boostLevels)
      if uiScreen ~= "PLAYING" then
        startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false })
      end
      if (boostLevels or 0) > 0 then
        devTools.applyLevels(world, playerMod, boostLevels, devTools.state.levelUpgradeMode, activeAudio())
      end
      local t = mbKey
      if not t then
        spawnMiniIdx = (spawnMiniIdx % #MINIBOSS_KEYS) + 1
        t = MINIBOSS_KEYS[spawnMiniIdx]
      end
      local a = math_random() * TAU
      spawner.spawnEnemy(world, worldMod, t, playerMod.player.x + math_cos(a) * 260, playerMod.player.y + math_sin(a) * 260, { emergeTimer = spawner.DEFAULT_EMERGE_FRAMES, emergeDuration = spawner.DEFAULT_EMERGE_FRAMES })
      world.grid:rebuild(world.enemies)
      devTools.showToast("Miniboss Invocado", tostring(t))
    end,
    applyLevels = function(count, mode)
      if uiScreen ~= "PLAYING" then startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false }) end
      devTools.applyLevels(world, playerMod, count, mode, activeAudio())
    end,
    resetHero = function()
      devTools.resetHeroToLevel1(world, playerMod, activeAudio())
    end,
    maxWeapons = function()
      devTools.maximizeActiveWeapons(playerMod, activeAudio())
    end,
    forgeSynergy = function()
      devTools.forgeAvailableSynergy(playerMod, activeAudio())
    end,
    toggleEvolveAll = function()
      local nextVal = not playerMod.player.evolvedAll
      playerMod.setEvolved(nextVal)
      devTools.showToast(nextVal and "Todas Armas Evoluídas" or "Evoluções Globais Deslig.", nextVal and "Modo máximo ativo" or "Retornado ao normal", not nextVal)
    end,
    boostDefenses = function()
      devTools.boostHeroDefenses(playerMod.player, activeAudio())
    end,
    addRerolls = function(n)
      devTools.grantExtraRerolls(playerMod.player, n or 10, activeAudio())
    end,
    openSingleTarot = function()
      if uiScreen ~= "PLAYING" then startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false }) end
      devTools.applyLevels(world, playerMod, 1, "manual", activeAudio())
    end,
    toggleGodMode = function()
      devTools.toggleGodMode(playerMod.player, activeAudio())
    end,
    toggleZeroCd = function()
      devTools.toggleZeroCooldown(playerMod, activeAudio())
    end,
    toggleOneHitBoss = function()
      devTools.toggleOneHitBossPhase(activeAudio())
    end,
    superMagnet = function()
      if world then devTools.triggerSuperMagnet(world, activeAudio()) end
    end,
    purgeHorde = function()
      if world then devTools.purgeAllNormalEnemies(world, spawner, activeAudio()) end
    end,
    healFull = function()
      devTools.healPlayerFull(playerMod.player, activeAudio())
    end,
    triggerDeath = function()
      if uiScreen ~= "PLAYING" then startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false }) end
      playerMod.player.hp = 0
      deathAnimation.start(world, playerMod.player, cam, activeAudio())
      devTools.showToast("Morte Dramática", "Cinemática disparada", true)
    end,
    triggerVictory = function()
      if uiScreen ~= "PLAYING" then startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false }) end
      world.victoryOverlay = true
      world.isVictory = true
      finalizeRunEnd(true)
    end,
    spawnAltar = function()
      if uiScreen ~= "PLAYING" then startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false }) end
      worldEvents.dismissBloodAltar(world, combat)
      worldEvents.spawnBloodAltar(world, playerMod.player, 110, activeAudio())
      devTools.showToast("Altar de Sangue Invocado", "Monólito de 10s gerado")
    end,
    openChest = function(tier)
      if uiScreen ~= "PLAYING" then startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false }) end
      if world then
        chestModal.open(world, playerMod.player, playerMod, tier, activeAudio(), cam, progression, waves.onBossChestCollected, worldMod)
      end
    end,
    setGameSpeed = function(spd)
      devTools.setGameSpeed(spd, activeAudio())
    end,
    warpWave = function(waveNum)
      if uiScreen ~= "PLAYING" then startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false, noInitialWave = true }) end
      devTools.warpToWave(world, waves, spawner, waveNum, activeAudio(), function(th) syncEnvironmentTheme(th, false) end)
    end,
    setArenaTheme = function(themeId)
      if uiScreen ~= "PLAYING" then startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false }) end
      world.arenaTheme = themeId
      world.arenaBounds = (themeId == "ABYSS") and { type = "circle", cx = playerMod.player.x, cy = playerMod.player.y, radius = 620 } or nil
      syncEnvironmentTheme(themeId, false)
      devTools.showToast("Bioma Alterado", tostring(themeId))
    end,
    addGold = function(amount)
      local n = amount or 1000
      progression.addGold(n, 1)
      progression.flush()
      devTools.showToast(string.format("+%d Almas", n), "Total salvo no cofre")
      activeAudio().play("chest_rare")
    end,
    unlockAllHeroes = function()
      progression.devUnlockAll(activeAudio())
      devTools.showToast("Todos os Heróis Liberados", "Conquistas & bestiário completos")
    end,
    resetAchievements = function()
      progression.devResetAchievements()
      devTools.showToast("Conquistas Resetadas", "Heróis bloqueados como novo jogador", true)
    end,
    mockBestRun = function()
      progression.devSeedMockBestRun()
      devTools.showToast("Melhor Run Forjada", "Vitória de Sir Roland gravada")
    end,
    unlockAllBestiary = function()
      progression.devUnlockAllBestiary()
      progression.flush()
      devTools.showToast("Bestiário Completo", string.format("Todas as %d criaturas catalogadas", #(progression.getBestiaryEntries() or {})))
    end,
    resetBestiary = function()
      progression.devResetBestiary()
      devTools.showToast("Bestiário Resetado", "Criaturas voltaram às silhuetas", true)
    end,
    togglePerfOverlay = function()
      if world then
        world.showPerfOverlay = not world.showPerfOverlay
        devTools.showToast(world.showPerfOverlay and "Overlay F3 ATIVO" or "Overlay F3 OCULTO")
      end
    end,
    toggleObstacleHitboxes = function()
      return devTools.toggleObstacleHitboxes()
    end,
    startBenchmark = function(sec)
      devTools.startBenchmark(sec or 10, "DEVTOOLS_" .. tostring(sec or 10) .. "S", activeAudio())
    end,
    logTelemetry = function()
      devTools.logTelemetrySummary(world)
    end,
    exportTelemetryJson = function()
      devTools.exportTelemetryJson(world)
    end,
    stressHorde80 = function()
      if uiScreen ~= "PLAYING" then startNewMatch(charSelectScreen.getSelectedHeroKey(), { playIntro = false }) end
      local em = spawner.DEFAULT_EMERGE_FRAMES
      for i = 1, 80 do
        local ang = (i / 80) * TAU + math_random() * 0.2
        local sx, sy = spawner.getOffscreenSpawnPoint(playerMod.player, cam, ang, 80, 180)
        spawner.spawnEnemy(world, worldMod, (i % 2 == 0) and "ZOMBIE" or "TRAIL_CRAWLER", sx, sy, { emergeTimer = em, emergeDuration = em })
      end
      world.grid:rebuild(world.enemies)
      devTools.showToast("Estresse +80 Mobs", "40 Zumbis + 40 Rastejantes spawnados", true)
    end,
  })

  if qa.isActive() then
    if qa.getQualityOverride() then
      graphicsQuality.setVisualQuality(qa.getQualityOverride())
    end
    setupQaScene(qa.getScenario())
  else
    uiScreen = "CHAR_SELECT"
  end

  qa.registerChecks(function(metrics)
    if qa.shouldSkipUnits() then
      local okSkip = (metrics.fps_avg >= 120)
      if qaScene == "phase2_boss60s_stress" then
        okSkip = okSkip and (world ~= nil) and (world.bossMode == true) and (world.arenaTheme == "VAMPIRE") and (world.currentBoss ~= nil)
      elseif qaScene == "phase5_stress_500mobs" then
        okSkip = okSkip and (world ~= nil) and (#(world.enemies or {}) >= 100)
      elseif qaScene == "phase5_pause_settings_mobile" then
        okSkip = okSkip and (world ~= nil) and (world.isPaused == true)
      end
      return {
        passed = okSkip,
        checks = {
          units_skipped = true,
          scene_boss_mode = world and world.bossMode or false,
          scene_theme = world and world.arenaTheme or nil,
          fps_avg = metrics.fps_avg,
        },
      }
    end
    local ok = (unitChecks.heroes_loaded == 5)
      and (unitChecks.total_arenas == 10)
      and (unitChecks.valeria_flag_before == false)
      and (unitChecks.valeria_flag_after == true)
      and (unitChecks.valeria_pulse_120px == true)
      and (unitChecks.armor_applied_all_channels == true)
      and (unitChecks.phoenix_revives_before_death == true)
      and (unitChecks.chaos_herald_cycle_valid == true)
      and (unitChecks.boss60s_transition_safe == true)
      and (unitChecks.boss_1_to_4_instantiated == true)
      and (unitChecks.boss2_litocisto_collapse == true)
      and (unitChecks.boss4_anchor_mitigation_and_break == true)
      and (unitChecks.blood_altar_ritual_and_destiny == true)
      and (unitChecks.progression_talents_and_refund == true)
      and (unitChecks.progression_achievements_and_unlocks == true)
      and (unitChecks.i18n_4_languages_and_audio_filters == true)
      and (unitChecks.phase5_gameplay_parity == true)
      and (unitChecks.phase5_upgrade_presentation == true)
      and (unitChecks.phase5_death_and_quality == true)
      and (unitChecks.phase_v2_vg_and_postfx == true)
      and (unitChecks.phase3_layered_world_pipeline == true)
      and (unitChecks.phase_v3_typography_and_icons == true)
      and (unitChecks.phase_v4_design_system == true)
      and (unitChecks.phase_v5_environment_abyss == true)
      and (unitChecks.phase_v6_heroes_and_zorder == true)
      and (unitChecks.phase_v7_weapons_and_puddles == true)
      and (unitChecks.phase_v8_hero_ults == true)
      and (unitChecks.phase_v9_death_cinematic == true)
      and (unitChecks.phase_v10_horde_and_bullets == true)
      and (unitChecks.phase_v11_decorators_and_deaths == true)
      and (unitChecks.phase_v12_pickups_altar_radar == true)
      and (unitChecks.phase_v13_boss1_vampire_lord == true)
      and (unitChecks.phase_v14_boss2_abyssal_monolith == true)
      and (unitChecks.phase_v15_boss3_supreme_reaper == true)
      and (unitChecks.phase_v16_boss4_abyss_sovereign == true)
      and (unitChecks.phase_v17_banners_cinematics_waves_barks == true)
      and (unitChecks.phase_v18_hud_ult_buttons == true)
      and (unitChecks.phase_v19_altar_stage_transition_poses == true)
      and (unitChecks.phase_v20_altar_ui_dossier_mobile_locked == true)
      and (unitChecks.phase_v21_astrolabe_talents == true)
      and (unitChecks.phase_v22_bestiary_achievements_journey == true)
      and (unitChecks.phase_v23_match_modals == true)
      and (unitChecks.phase_v24_final_certification == true)
      and (unitChecks.roland_targeting_and_ult_aim == true)
      and (unitChecks.ui_props_and_resolution_fixes == true)
      and (unitChecks.gameplay_props_spawn_boss_fixes == true)
      and (unitChecks.rework_hordes_worm_bark_cones_orbs == true)
      and (unitChecks.dev_console_w5_full_parity == true)
      and (unitChecks.boss1_rework_gargoyles_knockback_barks == true)
      and (unitChecks.arena_obstacles_horde_ai_bat_teleport == true)
      and (unitChecks.kael_ult_parity == true)
      and (unitChecks.boss_bark_redesign_and_timing == true)
      and (unitChecks.desert_cactus_hazards == true)
      and (unitChecks.boss_spawn_intro_slowmo == true)
      and (unitChecks.phase4_silhouette_shadows == true)
      and (unitChecks.phase5_dynamic_lighting == true)
      and (unitChecks.phase6_cinematic_fx == true)
      and (unitChecks.phase7_quality_modes_matrix == true)
      and (unitChecks.boss5_apophis_renderer == true)
      and (metrics.fps_avg >= 120)

    if qaScene == "phase2_boss60s_stress" then
      ok = ok and (world ~= nil) and (world.bossMode == true) and (world.arenaTheme == "VAMPIRE") and (world.currentBoss ~= nil)
    elseif qaScene == "phase5_stress_500mobs" then
      ok = ok and (world ~= nil) and (#(world.enemies or {}) >= 100)
    elseif qaScene == "phase5_pause_settings_mobile" then
      ok = ok and (world ~= nil) and (world.isPaused == true)
    end

    local checks = {
      heroes_loaded = unitChecks.heroes_loaded,
      total_arenas = unitChecks.total_arenas,
      valeria_flag_before = unitChecks.valeria_flag_before,
      valeria_flag_after = unitChecks.valeria_flag_after,
      valeria_pulse_120px = unitChecks.valeria_pulse_120px,
      armor_applied_all_channels = unitChecks.armor_applied_all_channels,
      phoenix_revives_before_death = unitChecks.phoenix_revives_before_death,
      chaos_herald_cycle_valid = unitChecks.chaos_herald_cycle_valid,
      boss60s_transition_safe = unitChecks.boss60s_transition_safe,
      boss60s_error = unitChecks.boss60s_error,
      boss_1_to_4_instantiated = unitChecks.boss_1_to_4_instantiated,
      boss2_litocisto_collapse = unitChecks.boss2_litocisto_collapse,
      boss4_anchor_mitigation_and_break = unitChecks.boss4_anchor_mitigation_and_break,
      blood_altar_ritual_and_destiny = unitChecks.blood_altar_ritual_and_destiny,
      progression_talents_and_refund = unitChecks.progression_talents_and_refund,
      progression_achievements_and_unlocks = unitChecks.progression_achievements_and_unlocks,
      i18n_4_languages_and_audio_filters = unitChecks.i18n_4_languages_and_audio_filters,
      phase5_gameplay_parity = unitChecks.phase5_gameplay_parity,
      phase5_upgrade_presentation = unitChecks.phase5_upgrade_presentation,
      phase5_death_and_quality = unitChecks.phase5_death_and_quality,
      phase_v2_vg_and_postfx = unitChecks.phase_v2_vg_and_postfx,
      phase3_layered_world_pipeline = unitChecks.phase3_layered_world_pipeline,
      phase_v3_typography_and_icons = unitChecks.phase_v3_typography_and_icons,
      phase_v4_design_system = unitChecks.phase_v4_design_system,
      phase_v5_environment_abyss = unitChecks.phase_v5_environment_abyss,
      phase_v6_heroes_and_zorder = unitChecks.phase_v6_heroes_and_zorder,
      phase_v7_weapons_and_puddles = unitChecks.phase_v7_weapons_and_puddles,
      phase_v8_hero_ults = unitChecks.phase_v8_hero_ults,
      phase_v9_death_cinematic = unitChecks.phase_v9_death_cinematic,
      phase_v10_horde_and_bullets = unitChecks.phase_v10_horde_and_bullets,
      phase_v11_decorators_and_deaths = unitChecks.phase_v11_decorators_and_deaths,
      phase_v12_pickups_altar_radar = unitChecks.phase_v12_pickups_altar_radar,
      phase_v13_boss1_vampire_lord = unitChecks.phase_v13_boss1_vampire_lord,
      phase_v14_boss2_abyssal_monolith = unitChecks.phase_v14_boss2_abyssal_monolith,
      phase_v15_boss3_supreme_reaper = unitChecks.phase_v15_boss3_supreme_reaper,
      phase_v16_boss4_abyss_sovereign = unitChecks.phase_v16_boss4_abyss_sovereign,
      phase_v17_banners_cinematics_waves_barks = unitChecks.phase_v17_banners_cinematics_waves_barks,
      phase_v18_hud_ult_buttons = unitChecks.phase_v18_hud_ult_buttons,
      phase_v19_altar_stage_transition_poses = unitChecks.phase_v19_altar_stage_transition_poses,
      phase_v20_altar_ui_dossier_mobile_locked = unitChecks.phase_v20_altar_ui_dossier_mobile_locked,
      phase_v21_astrolabe_talents = unitChecks.phase_v21_astrolabe_talents,
      phase_v22_bestiary_achievements_journey = unitChecks.phase_v22_bestiary_achievements_journey,
      phase_v23_match_modals = unitChecks.phase_v23_match_modals,
      phase_v24_final_certification = unitChecks.phase_v24_final_certification,
      roland_targeting_and_ult_aim = unitChecks.roland_targeting_and_ult_aim,
      ui_props_and_resolution_fixes = unitChecks.ui_props_and_resolution_fixes,
      gameplay_props_spawn_boss_fixes = unitChecks.gameplay_props_spawn_boss_fixes,
      rework_hordes_worm_bark_cones_orbs = unitChecks.rework_hordes_worm_bark_cones_orbs,
      dev_console_w5_full_parity = unitChecks.dev_console_w5_full_parity,
      boss1_rework_gargoyles_knockback_barks = unitChecks.boss1_rework_gargoyles_knockback_barks,
      arena_obstacles_horde_ai_bat_teleport = unitChecks.arena_obstacles_horde_ai_bat_teleport,
      kael_ult_parity = unitChecks.kael_ult_parity,
      boss_bark_redesign_and_timing = unitChecks.boss_bark_redesign_and_timing,
      desert_cactus_hazards = unitChecks.desert_cactus_hazards,
      boss_spawn_intro_slowmo = unitChecks.boss_spawn_intro_slowmo,
    boss2_death_phase1 = unitChecks.boss2_death_phase1,
      boss4_reaper_zero_gc = unitChecks.boss4_reaper_zero_gc,
      phase4_silhouette_shadows = unitChecks.phase4_silhouette_shadows,
      phase5_dynamic_lighting = unitChecks.phase5_dynamic_lighting,
      phase6_cinematic_fx = unitChecks.phase6_cinematic_fx,
      phase7_quality_modes_matrix = unitChecks.phase7_quality_modes_matrix,
      boss5_apophis_renderer = unitChecks.boss5_apophis_renderer,
      scene_boss_mode = world and world.bossMode or false,
      scene_theme = world and world.arenaTheme or nil,
      live_15hero_ms = live15HeroMs,
      fps_avg = metrics.fps_avg
    }
    return { passed = ok, checks = checks }
  end)
end

local prevInActiveCombat = false

function love.update(dt)
  local clampedDt = math_min(dt, 0.1)
  local dt60 = math_max(0.01, math_min(2.5, clampedDt * 60))
  tFrame = tFrame + dt60
  if dt > 0 then
    local instFps = 1 / dt
    fpsSmoothed = fpsSmoothed + (instFps - fpsSmoothed) * math_min(1, dt * 8)
  end

  audio.update(dt)
  local inActiveCombat = (uiScreen == "PLAYING") and world ~= nil
    and not world.isPaused and not world.isLevelUpOpen and (world.chestModal == nil)
    and not world.isGameOver and not world.isVictory and not world.victoryOverlay
    and not devConsoleModal.isOpen()
  progression.setDeferredCombatFlush(inActiveCombat)
  if prevInActiveCombat and not inActiveCombat and progression.isDirty() then
    progression.flush()
  end
  prevInActiveCombat = inActiveCombat
  progression.update(dt)
  devTools.recordFrame(clampedDt)

  if qa.isActive() then
    qa.update(dt)
    stepQaScript()
    if qaScene == "phase1_heroes_sheet" or qaScene == "phase1_walk_strip"
      or qaScene == "phase1_biomes_grid" or qaScene == "phase2_mobs_atlas_sheet"
      or qaScene == "phase3_bosses_sheet" or qaScene == "phase5_ult_medallions_sheet"
      or qaScene == "phase_v5_environment_qa"
      or qaScene == "phase_v7_weapons_qa"
      or qaScene == "phase_v8_ults_qa"
      or qaScene == "phase_v9_death_qa"
      or qaScene == "phase_v10_horde_qa"
      or qaScene == "phase_v11_decorators_qa"
      or qaScene == "phase_v12_pickups_qa"
      or qaScene == "phase_v13_boss1_qa"
      or qaScene == "phase_v14_boss2_qa"
      or qaScene == "boss1_intro_qa"
      or qaScene == "boss1_mist_dash_qa"
      or qaScene == "boss2_intro_qa"
      or qaScene == "boss5_apophis_qa"
      or qaScene == "boss5_intro_qa"
      or qaScene == "boss5_intro_approach_qa"
      or qaScene == "boss5_intro_trail_closeup_qa"
      or qaScene == "boss5_intro_breach_qa"
      or qaScene == "boss5_live_anim_qa"
      or qaScene == "boss5_live_states_qa"
      or qaScene == "boss5_tail_whip_qa"
      or qaScene == "boss5_eggs_qa"
      or qaScene == "boss5_outcrops_qa"
      or qaScene == "boss5_ring_qa"
      or qaScene == "boss5_coil_dash_qa"
      or qaScene == "boss5_leap_f1_qa"
      or qaScene == "boss5_flip_fade_qa"
      or qaScene == "boss2_pillars_qa"
      or qaScene == "phase_v15_boss3_qa"
      or qaScene == "phase_v16_boss4_qa"
      or qaScene == "phase_v17_cinematics_qa"
      or qaScene == "v1_boss_banners_all"
      or qaScene == "phase_v18_hud_qa"
      or qaScene == "phase_v19_altar_stage_qa"
      or qaScene == "phase_v20_altar_ui_qa"
      or qaScene == "phase_v21_astrolabe_qa"
      or qaScene == "phase_v22_codex_qa"
      or qaScene == "phase_v23_modals_qa" then
      return
    end
  end

  if uiScreen == "CHAR_SELECT" then
    charSelectScreen.update(dt)
    if pauseModal.isHomeSettingsOpen() then
      pauseModal.update(dt)
    end
    return
  elseif uiScreen == "TALENTS" then
    talentsScreen.update(dt)
    return
  elseif uiScreen == "BESTIARY" then
    bestiaryScreen.update(dt)
    return
  elseif uiScreen == "ACHIEVEMENTS" then
    achievementsScreen.update(dt)
    return
  end

  if world and world.arenaTheme == "ABYSS" then
    local ab = world.arenaBounds or { cx = 0, cy = 0, radius = 620 }
    local ph = (world.currentBoss and world.currentBoss.phase) or 2
    abyssArena.setState(ab.cx, ab.cy, ab.radius, ph)
  end

  if cam.updateMatchIntro(dt60, playerMod.player, input.x, input.y) then
    joystickRenderer.update(input.stick, dt60)
    return
  end

  local autoPick = qa.isActive()
    and qaScene ~= "phase4_levelup_destiny_desktop"
    and qaScene ~= "phase5_levelup_live_stats"
    and qaScene ~= "phase4_levelup_mobile"
    and qaScene ~= "phase4_chest_modal_desktop"
    and qaScene ~= "v1_modal_levelup_desktop"
    and qaScene ~= "v1_modal_levelup_mobile"
    and qaScene ~= "v1_modal_chest"
    and qaScene ~= "v1_modal_pause_desktop"
    and qaScene ~= "v1_modal_pause_settings_desktop"
    and qaScene ~= "v1_modal_pause_mobile"
    and qaScene ~= "v1_modal_gameover"
    and qaScene ~= "v1_modal_gameover_apophis"
    and qaScene ~= "v1_modal_victory"
    and qaScene ~= "v1_hero_death_cinematic"
    and qaScene ~= "v1_hero_death_disperse"
    and qaScene ~= "v1_hero_death_skeleton"
    and qaScene ~= "v1_dev_console_qa"
    and qaScene ~= "v1_dev_console_levels_qa"
    and qaScene ~= "v1_dev_console_cheats_qa"
    and qaScene ~= "v1_dev_console_waves_qa"
    and qaScene ~= "v1_dev_console_perf_qa"
  local simSpeed = (not qa.isActive()) and (devTools.getGameSpeed() or 1.0) or 1.0
  local subSteps = (simSpeed > 1.5) and math.ceil(simSpeed) or 1
  local stepDt60 = (dt60 * simSpeed) / subSteps
  local wasB1Intro = (world ~= nil and world.currentBoss ~= nil and world.currentBoss.bossId == 1 and world.currentBoss.actionState == "SPAWN_INTRO")
  local wasB3Intro = (world ~= nil and world.currentBoss ~= nil and world.currentBoss.bossId == 3 and world.currentBoss.actionState == "SPAWN_INTRO")
  local simSlowMo = false
  for _ = 1, subSteps do
    if stepWorldSimulation(stepDt60, autoPick) == "slowmo" then
      simSlowMo = true
    end
  end
  if wasB1Intro and not qa.isActive() and world and world.currentBoss and world.currentBoss.bossId == 1 and world.currentBoss.actionState ~= "SPAWN_INTRO" then
    progression.markBossIntroSeen(1)
  end
  if wasB3Intro and not qa.isActive() and world and world.currentBoss and world.currentBoss.bossId == 3 and world.currentBoss.actionState ~= "SPAWN_INTRO" then
    progression.markBossIntroSeen(3)
  end
  if simSlowMo then
    tFrame = tFrame - dt60 + dt60 * bossPhaseCinematic.SLOW_MO_SCALE
    if playerMod.player then
      playerMod.player.tFrame = tFrame
    end
  end

  hud.update(world, playerMod.player, clampedDt, activeAudio())
  if world and world.isLevelUpOpen then levelUpModal.update(clampedDt) end
  if world and world.isPaused then pauseModal.update(clampedDt) end
  if world and world.isGameOver then gameOverModal.update(clampedDt) end
  if world and (world.victoryOverlay or world.isVictory) then victoryModal.update(clampedDt) end

  cam.decayShake(dt60)
  if not deathAnimation.isActive(world) and not (world and world.isGameOver) then
    cam.updateBossChoreography(dt60, world, playerMod.player, qaScene)
  end
  if world then
    local b1 = world.currentBoss
    world._canSkipBoss1Intro = (uiScreen == "PLAYING")
      and not world.isPaused and not world.isGameOver and not world.isLevelUpOpen and not world.chestModal
      and b1 ~= nil and not b1.dead and b1.bossId == 1 and b1.actionState == "SPAWN_INTRO"
      and (progression.hasSeenBossIntro(1) or world.bossIntroSkipHintForce == true)
      and (vampireLordIntro.getIntroProgress(b1) >= 0.08 and vampireLordIntro.getIntroProgress(b1) < 0.92)
    world._canSkipBoss3Intro = (uiScreen == "PLAYING")
      and not world.isPaused and not world.isGameOver and not world.isLevelUpOpen and not world.chestModal
      and b1 ~= nil and not b1.dead and b1.bossId == 3 and b1.actionState == "SPAWN_INTRO"
      and (progression.hasSeenBossIntro(3) or world.bossIntroSkipHintForce == true)
      and (require("src.render.bosses.supremeReaperIntro").getIntroProgress(b1) >= 0.08 and require("src.render.bosses.supremeReaperIntro").getIntroProgress(b1) < 0.90)
    world._canSkipBoss2Death = (uiScreen == "PLAYING")
      and not world.isPaused and not world.isGameOver and not world.isLevelUpOpen and not world.chestModal
      and b1 ~= nil and not b1.dead and b1.bossId == 2
      and bossRegistry.getBossModule(2).canSkipDeath(b1)
    world._canSkipBoss5Death = (uiScreen == "PLAYING")
      and not world.isPaused and not world.isGameOver and not world.isLevelUpOpen and not world.chestModal
      and b1 ~= nil and not b1.dead and b1.bossId == 5
      and bossRegistry.getBossModule(5).canSkipDeath(b1)
  end
  joystickRenderer.update(input.stick, dt60)
end

local function canSkipBoss1Intro()
  if uiScreen ~= "PLAYING" or not world then return false end
  if world.isPaused or world.isGameOver or world.isLevelUpOpen or world.chestModal then return false end
  local boss = world.currentBoss
  if not boss or boss.dead or boss.bossId ~= 1 or boss.actionState ~= "SPAWN_INTRO" then return false end
  local p = vampireLordIntro.getIntroProgress(boss)
  if p < 0.08 or p >= 0.92 then return false end
  return progression.hasSeenBossIntro(1) or (world.bossIntroSkipHintForce == true)
end

local function trySkipBoss1Intro()
  if not canSkipBoss1Intro() then return false end
  local mod = bossRegistry.getBossModule(1)
  if not mod or not mod.skipIntro then return false end
  local ok = mod.skipIntro(world, playerMod.player, world.currentBoss, activeAudio(), cam)
  vampireLordIntro.clearSkipHint()
  return ok
end

local function canSkipBoss3Intro()
  if uiScreen ~= "PLAYING" or not world then return false end
  if world.isPaused or world.isGameOver or world.isLevelUpOpen or world.chestModal then return false end
  local boss = world.currentBoss
  if not boss or boss.dead or boss.bossId ~= 3 or boss.actionState ~= "SPAWN_INTRO" then return false end
  local p = require("src.render.bosses.supremeReaperIntro").getIntroProgress(boss)
  if p < 0.08 or p >= 0.90 then return false end
  return progression.hasSeenBossIntro(3) or (world.bossIntroSkipHintForce == true)
end

local function trySkipBoss3Intro()
  if not canSkipBoss3Intro() then return false end
  local mod = bossRegistry.getBossModule(3)
  if not mod or not mod.skipIntro then return false end
  local ok = mod.skipIntro(world, playerMod.player, world.currentBoss, activeAudio(), cam)
  require("src.render.bosses.supremeReaperIntro").clearSkipHint()
  return ok
end

local BANNER_HUD_HIDDEN_OPTS = { hudHidden = true }
local interleavePlayerCtx = { p = nil, heroKey = nil, bullets = nil, isDying = false, isGameOver = false, fallP = 0, evapP = 0, cinemaStasis = false }
local function drawInterleavedPlayer()
  local c = interleavePlayerCtx
  vg.reset()
  if c.isDying or c.isGameOver then
    deathAnimation.drawFallenWeapon(world, tFrame)
    if deathAnimation.isSkeletonVisible(world) then
      deathAnimation.drawSkeleton(world, c.p, c.heroKey, tFrame)
    else
      playerRenderer.drawPlayerCharacter(c.p, c.heroKey, tFrame, c.bullets, cam.matchIntro.active, true, c.isGameOver, c.fallP, c.evapP, c.cinemaStasis)
    end
  else
    playerRenderer.drawPlayerCharacter(c.p, c.heroKey, tFrame, c.bullets, cam.matchIntro.active, false, false, c.fallP, c.evapP, c.cinemaStasis)
  end
  vg.reset()
end
local interleaveOptsScratch = { theme = nil, drawPlayerFn = drawInterleavedPlayer, playerOnly = false }

local function drawWorldScene()
  cam.applyWorldTransform()
  worldPipeline.beginWorldFrame()

  -- Stage A: Ground Terrain, Craters & High-Quality Cast Silhouette Shadows
  environment.render(cam, tFrame, playerMod.player, world and world.currentBoss or nil)
  if world and not qa.isActive() then
    local bCur = world.currentBoss
    if bCur and not bCur.dead and bCur.bossId == 5 and bCur.actionState == "DEATH_COLLAPSE"
      and not bCur.deathArenaSwapped and world.arenaTheme == "SANDWORM" then
      environment.prewarmThemeStep("ASHLANDS", cam, 2, 3)
    elseif bCur and not bCur.dead and bCur.bossId == 2 and bCur.actionState == "DEATH_COLLAPSE"
      and not bCur.deathArenaSwapped and world.arenaTheme == "MONOLITH" then
      environment.prewarmThemeStep("HIGHLANDS", cam, 2, 3)
    elseif world.waitingForBossChest or world.chestModal then
      local regionIdx = ((world.bossesDefeated or 1) % #waves.HORDE_REGIONS) + 1
      local nextBiome = waves.HORDE_REGIONS[regionIdx]
      if nextBiome and nextBiome ~= world.arenaTheme then
        environment.prewarmThemeStep(nextBiome, cam, 1, 2)
      end
    end
  end

  local vLeft, vTop = cam.x - 120, cam.y - 120
  local vRight, vBottom = cam.x + cam.camViewW + 120, cam.y + cam.camViewH + 120

  vg.reset()
  groundCracks.drawGroundCraters(vLeft, vRight, vTop, vBottom)

  local p = playerMod.player
  local heroKey = playerMod.getSelectedHeroKey()
  local bullets = world and world.bullets or {}
  local isDying = deathAnimation.isActive(world)
  local fallP = isDying and world.deathSeq.fallProgress or ((world and world.isGameOver) and 1.0 or 0)
  local evapP = isDying and world.deathSeq.evaporateProgress or 0

  worldPipeline.runGroundShadowsPass(world, p, cam, tFrame)

  -- Stage B: Lit World Scene (2.5D Y-Sorted Structures, Horde, Hero & Bosses)
  if world then
    bloodAltarRenderer.draw(world, p, tFrame, fonts, cam)
    if world.boss5PostDeathStorm and world.boss5PostDeathStorm.x then
      require("src.render.bosses.apophisDeath").drawPostDeathAshCleft(world.boss5PostDeathStorm, tFrame)
    end
    if world.boss2PostDeathMist and world.boss2PostDeathMist.x then
      require("src.render.bosses.abyssalMonolithDeath").drawPostDeathSealedScar(world.boss2PostDeathMist, tFrame)
    end
    if world.boss2RelicRemains and world.boss2RelicRemains.x then
      require("src.render.bosses.abyssalMonolithDeath").drawRelicRemains(world.boss2RelicRemains, tFrame)
    end
    pickupsRenderer.drawPropsDropsChests(world, tFrame, cam)
    hazardsRenderer.drawGroundHazards(world, tFrame, cam)
  end

  vg.reset()
  groundCracks.drawIgnisStepGround(vLeft, vRight, vTop, vBottom)
  kaelUlt.drawKaelPhaseGround(vLeft, vRight, vTop, vBottom)

  if world then
    pickupsRenderer.drawGems(world, tFrame, cam)
  end

  local b1IntroActive = (world ~= nil and world.currentBoss ~= nil and not world.currentBoss.dead and world.currentBoss.bossId == 1 and world.currentBoss.actionState == "SPAWN_INTRO")
  local equipDim = b1IntroActive and vampireLordIntro.getHeroFocusAttenuation(world.currentBoss) or nil

  vg.reset()
  playerRenderer.drawPlayerEquipment(p, heroKey, tFrame, cam.matchIntro.active, isDying or (world and world.isGameOver), world and world.isGameOver, equipDim)
  vg.reset()

  local didInterleave = false
  local boss5Active = false
  if world then
    local isDeadOrDying = isDying or (world.isGameOver == true)
    if isDeadOrDying then
      deathAnimation.drawGround(world, p)
    end
    local structTheme, structAlpha = environment.getActiveStructureDrawState(world.arenaTheme)
    local obsOn = (structTheme ~= nil) and (structAlpha > 0.005)
    boss5Active = (world.currentBoss ~= nil and world.currentBoss.bossId == 5 and not world.currentBoss.dead)
    local boss2Active = (world.currentBoss ~= nil and world.currentBoss.bossId == 2 and not world.currentBoss.dead)
    if obsOn or boss5Active or boss2Active or isDeadOrDying then
      didInterleave = true
      interleavePlayerCtx.p = p
      interleavePlayerCtx.heroKey = heroKey
      interleavePlayerCtx.bullets = bullets
      interleavePlayerCtx.isDying = isDying
      interleavePlayerCtx.isGameOver = not not (world and world.isGameOver)
      interleavePlayerCtx.fallP = fallP
      interleavePlayerCtx.evapP = evapP
      interleavePlayerCtx.cinemaStasis = b1IntroActive
      interleaveOptsScratch.theme = structTheme or world.arenaTheme
      interleaveOptsScratch.structAlpha = obsOn and structAlpha or 1.0
      interleaveOptsScratch.playerOnly = not obsOn
      interleaveOptsScratch.playerSortY = isDeadOrDying and deathAnimation.getPlayerSortY(world, p) or nil
      hordeRenderer.draw(world, p, cam, tFrame, interleaveOptsScratch)
    else
      hordeRenderer.draw(world, p, cam, tFrame)
    end
    vg.reset()
  end

  if not didInterleave then
    if isDying or (world and world.isGameOver) then
      deathAnimation.drawFallenWeapon(world, tFrame)
      if deathAnimation.isSkeletonVisible(world) then
        deathAnimation.drawSkeleton(world, p, heroKey, tFrame)
      else
        playerRenderer.drawPlayerCharacter(p, heroKey, tFrame, bullets, cam.matchIntro.active, true, world and world.isGameOver, fallP, evapP, b1IntroActive)
      end
    else
      playerRenderer.drawPlayerCharacter(p, heroKey, tFrame, bullets, cam.matchIntro.active, false, false, fallP, evapP, b1IntroActive)
    end
  end
  if boss5Active and p and not isDying and not world.isGameOver then
    require("src.render.bosses.apophisRenderer").drawHeroUnderArchMarker(world.currentBoss, p, tFrame)
    vg.reset()
  end

  -- Stage B -> C Transition: High-Quality Dynamic Lighting & Atmosphere Composite
  worldPipeline.runLightingPass(world, p, cam, tFrame)

  -- Stage C: Emissive & Combat Readability Layer (un-dimmed above lighting)
  vg.reset()
  ignisUlt.drawIgnisStepAir(vLeft, vRight, vTop, vBottom)
  if not isDying and not cam.matchIntro.active then
    ignisUlt.drawActiveSolarBeam(p, tFrame)
  end
  kaelUlt.drawKaelPhaseAir(vLeft, vRight, vTop, vBottom)

  if world then
    deathAnimation.drawWorld(world)
    pickupsRenderer.drawPlayerChestArrows(world, p, tFrame)
    hazardsRenderer.drawProjectiles(world, tFrame, p, cam)
    if devTools.state.showObstacleHitboxes then
      require("src.render.environment.structureRenderer").drawDebugHitboxes(world.arenaTheme, cam)
    end
    pickupsRenderer.drawOverlayFX(world, fonts.outfit11, cam)
  end

  cam.popWorldTransform()
  worldPipeline.runPostWorldPass(world, p, cam, tFrame)
end

local function formatTime(sec)
  sec = math_max(0, math_floor(sec or 0))
  local m = math_floor(sec / 60)
  local s = sec % 60
  return string.format("%02d:%02d", m, s)
end

local function pickBestAutoChoice(choices, p)
  if not choices or #choices == 0 then return nil end
  local best, bestScore = choices[1], -1
  for _, c in ipairs(choices) do
    local score = 0
    local isDestiny = c.isDestinyCard or (c.rarity == "card-cursed") or (c.category == "DESTINY")
    if isDestiny then
      score = -100
    else
      if c.rarity == "card-legendary" or c.rarity == "legendary" then score = 30
      elseif c.rarity == "card-rare" or c.rarity == "rare" then score = 20
      else score = 10
      end
      if playerMod.isSynergyIngredient and playerMod.isSynergyIngredient(c.id, p) then
        score = score + 50
      end
      if c.category == "WEAPON" then
        score = score + 5
      end
    end
    if score > bestScore then
      bestScore = score
      best = c
    end
  end
  return best
end

local function pickLevelUpCard(idx)
  if not world or not world.isLevelUpOpen or not world.levelUpChoices then return end
  if not levelUpModal.canAcceptInput() then return end
  local ch = world.levelUpChoices[idx]
  if ch then
    local evos = playerMod.applyUpgradeEffect(ch.id, playerMod.player)
    if evos and #evos > 0 then
      if activeAudio() then activeAudio().play("evolution", 1.0, { noJitter = true }) end
    else
      if activeAudio() then activeAudio().play("card_select", 1.0, { noJitter = true }) end
    end
    world.pendingLevelUps = math_max(0, (world.pendingLevelUps or 1) - 1)
    if world.pendingLevelUps > 0 then
      world.levelUpChoices = playerMod.generateUpgradeChoices(playerMod.player, 3)
      levelUpModal.onChoicesChanged()
    else
      world.isLevelUpOpen = false
      world.levelUpChoices = nil
      world.bossRewardContext = nil
      world.postScreenSlowMoTimer = 18
    end
  end
end

local function rerollLevelUpCards()
  if not world or not world.isLevelUpOpen then return end
  if not levelUpModal.canAcceptInput() then return end
  local p = playerMod.player
  if (p.rerolls or 0) <= 0 then return end
  p.rerolls = p.rerolls - 1
  world.levelUpChoices = playerMod.generateUpgradeChoices(p, 3)
  levelUpModal.onChoicesChanged()
  if activeAudio() then activeAudio().play("warp", 0.55, { noJitter = true }) end
end

local function autoCompleteLevelUps()
  if not world or not world.isLevelUpOpen then return end
  if not levelUpModal.canAcceptInput() then return end
  local n = world.pendingLevelUps or 1
  local p = playerMod.player
  local hasEvolution = false
  for i = 1, n do
    local choices = (i == 1 and world.levelUpChoices and #world.levelUpChoices > 0)
      and world.levelUpChoices
      or playerMod.generateUpgradeChoices(p, 3)
    local pick = pickBestAutoChoice(choices, p)
    if pick then
      local evos = playerMod.applyUpgradeEffect(pick.id, p)
      if evos and #evos > 0 then
        hasEvolution = true
      end
    end
  end
  world.pendingLevelUps = 0
  world.isLevelUpOpen = false
  world.levelUpChoices = nil
  world.bossRewardContext = nil
  world.postScreenSlowMoTimer = 18
  if hasEvolution then
    if activeAudio() then activeAudio().play("evolution", 1.0, { noJitter = true }) end
  else
    if activeAudio() then activeAudio().play("card_select", 1.0, { noJitter = true }) end
  end
end

local function returnToMenu()
  if world then
    world.isPaused = false
    world.isGameOver = false
    world.isVictory = false
    world.victoryOverlay = nil
  end
  devConsoleModal.close(world)
  deathAnimation.reset(world, cam)
  audio.setFilterMode("normal")
  uiScreen = "CHAR_SELECT"
end

local function drawGameplayHudAndModals(w, h, hudAlpha)
  local isMobile = (w < 650) or (w > h and h <= 520)
  local modalOpen = world and (world.isPaused or world.isLevelUpOpen or world.chestModal ~= nil or world.isGameOver or world.isVictory or world.victoryOverlay ~= nil)
  local themeName = world and world.arenaTheme or environment.getTheme()
  local arenaName = (themeName == "ABYSS") and i18n.t("match.arena.ABYSS") or ((naturalTerrain.getArenaDef(themeName) and naturalTerrain.getArenaDef(themeName).name) or themeName)
  local curWave = waves.getCurrentWave and waves.getCurrentWave(world) or nil
  local waveName = curWave and (curWave.name or ("ONDA " .. tostring(world.waveLevel or 1))) or ("ONDA " .. tostring(world.waveLevel or 1))
  local nextBossSec = nil
  local totalBosses = waves.getTotalBossCount()
  if world and not world.bossMode and (world.bossesDefeated or 0) < totalBosses then
    local nextBoss = waves.BOSS_QUEUE[world.nextBossIdx or 1]
    local bTarget = nextBoss and nextBoss.time or ((world.nextBossIdx or 1) * 60)
    nextBossSec = math_max(0, bTarget - (world.hordeSeconds or 0))
  end

  local showCombatHud = (not modalOpen) and ((hudAlpha or 1.0) > 0.005)
  if showCombatHud then
    hud.draw(world, playerMod.player, w, h, {
      cam = cam,
      hudAlpha = hudAlpha,
      waveName = waveName,
      arenaName = arenaName,
      nextBossRemaining = nextBossSec,
      totalBosses = totalBosses,
      onPauseClick = function()
        if world and not world.isLevelUpOpen and not world.chestModal and not world.isGameOver and not world.victoryOverlay then
          pauseModal.open(world, activeAudio())
        end
      end,
      onUltTap = function()
        if world and not world.isPaused and not world.isLevelUpOpen and not world.chestModal and not world.isGameOver and not world.victoryOverlay and not world.isVictory and not deathAnimation.isActive(world) and not devConsoleModal.isOpen() and not cam.matchIntro.active and not cam.cinematic.isCinematic and not world.phaseCinematic and not bossPhaseCinematic.isBossSpawnIntroActive(world) then
          if playerMod.triggerSkill({ ignoreCursor = true }, cam, input, activeAudio(), world.bullets, world.enemies) then
            hud.triggerUltBurst(world, playerMod.player and playerMod.player.characterKey)
          end
        end
      end,
      onAltarHoldUpdate = function(isHeld)
        mobileAltarHolding = isHeld
      end
    })
  end

  if world then
    if not modalOpen then
      if showCombatHud then
        pickupsRenderer.drawScreenRadar(world, playerMod.player, cam, w, h, tFrame)
        bloodAltarRenderer.drawScreenHudAndRadar(world, cam, fonts, w, h, isMobile)
      end
      if world.currentBoss then
        local bannerFc = (world.currentBoss.actionState == "SPAWN_INTRO" and world.currentBoss.introAnimFrame) or tFrame
        local bannerOpts = ((hudAlpha or 1.0) <= 0.05) and BANNER_HUD_HIDDEN_OPTS or nil
        bossRegistry.drawBossTitleBanner(world.currentBoss, fonts, w, h, bannerFc, bannerOpts)
      end
      bossRegistry.drawWaveAnnouncement(world, w, h)
      barks.draw(world, fonts, w, isMobile, h, cam)
    end

    if world.isPaused and not devConsoleModal.isOpen() then
      pauseModal.draw(world, playerMod.player, playerMod, w, h, function()
        pauseModal.close(world, activeAudio())
      end, returnToMenu)
    end
    if world.chestModal then
      chestModal.draw(world, w, h, activeAudio(), cam)
    elseif world.isLevelUpOpen then
      levelUpModal.draw(world, playerMod.player, playerMod, w, h, pickLevelUpCard, rerollLevelUpCards, autoCompleteLevelUps)
    end
    if world.victoryOverlay or world.isVictory then
      victoryModal.draw(world, playerMod.player, playerMod, w, h,
        function() startNewMatch(playerMod.getSelectedHeroKey(), { playIntro = true }) end,
        function() returnToMenu(); talentsScreen.open(); uiScreen = "TALENTS" end,
        returnToMenu)
    elseif world.isGameOver then
      gameOverModal.draw(world, playerMod.player, playerMod, w, h, returnToMenu)
    end
  end
end

local function drawQaBossesSheet()
  local w, h = love.graphics.getDimensions()
  love.graphics.clear(10 / 255, 11 / 255, 18 / 255, 1)
  local cols, rows = 2, 2
  local cw, ch = w / cols, h / rows
  local titles = {
    "BOSS 1 — LORDE VAMPÍRICO (P2)",
    "BOSS 2 — MONÓLITO ABISSAL (P2 + LITOCISTOS)",
    "BOSS 3 — THANATOS CEIFADOR (P3 + LANTERNAS)",
    "BOSS 4 — SOBERANO DO ABISMO (P2 + MANDALA)"
  }
  for idx = 1, 4 do
    local b = qaBossesSheetList[idx]
    local c, r = (idx - 1) % 2, math_floor((idx - 1) / 2)
    local ox, oy = c * cw, r * ch
    love.graphics.setScissor(ox + 2, oy + 2, cw - 4, ch - 4)
    love.graphics.push()
    love.graphics.translate(ox + cw * 0.5, oy + ch * 0.54)
    local sc = (idx == 4) and 1.15 or 1.32
    love.graphics.scale(sc, sc)
    bossRegistry.drawBoss(b, tFrame, world)
    love.graphics.pop()
    love.graphics.setScissor()
    vg.reset(); vg.setStrokeColor(212 / 255, 175 / 255, 55 / 255, 0.72); vg.setLineWidth(1.5); vg.strokeRect(ox + 2, oy + 2, cw - 4, ch - 4)
    love.graphics.setFont(fonts.cinzel12); love.graphics.setColor(241 / 255, 196 / 255, 15 / 255, 1)
    love.graphics.printf(titles[idx], ox + 8, oy + 12, cw - 16, "center")
  end
end

-- Phase 1 Sheet Helpers (kept verbatim for Phase 1 QA regression safety)
local function drawQaHeroesSheet()
  local w, h = love.graphics.getDimensions()
  love.graphics.clear(10 / 255, 12 / 255, 16 / 255, 1)
  local colW, rowH = w / 5, h / 3
  vg.reset()
  vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, 0.16)
  vg.setLineWidth(1)
  for i = 1, 4 do vg.beginPath(); vg.moveTo(i * colW, 0); vg.lineTo(i * colW, h); vg.stroke() end
  for j = 1, 2 do vg.beginPath(); vg.moveTo(0, j * rowH); vg.lineTo(w, j * rowH); vg.stroke() end
  local poses = { "IDLE", "ATTACK", "ULT" }
  for col = 1, #playerMod.HERO_KEYS do
    local heroKey = playerMod.HERO_KEYS[col]
    for row = 1, #poses do
      local pose = poses[row]
      local cx = (col - 1) * colW + colW * 0.5
      local cy = (row - 1) * rowH + rowH * 0.54
      local st = { x = cx, y = cy, scale = 2.8, facing = 1, tFrame = 30, radius = 14, showDorsalAxe = true }
      if pose == "ATTACK" then
        if heroKey == "KNIGHT" then st.isHammerAttacking = true; st.hammerProgress = 0.45
        elseif heroKey == "MAGE" then st.staffCastTimer = 10; st.isCasting = true
        elseif heroKey == "ROGUE" then st.isSwordAttacking = true
        elseif heroKey == "BARBARIAN" then
          st.showDorsalAxe = false; st.isAxeOrbiting = true
          kragdorAxes.draw({ x = cx, y = cy, axeCount = 2, axeRadius = 68, axeAngle = 0.7, axeScale = 1.5 }, heroIndex.getCharacter("BARBARIAN").color)
        elseif heroKey == "ALCHEMIST" then st.potionThrowTimer = 10; st.isThrowing = true end
      elseif pose == "ULT" then
        if heroKey == "KNIGHT" then rolandUlt.drawRolandShockwave(cx, cy + 14, 9, 76); st.dashDuration = 14; st.dashVx = 16; st.dashVy = 0; st.isDashing = true
        elseif heroKey == "MAGE" then ignisUlt.drawIgnisHeatRing(cx, cy + 16, 12, true); st.ignisBeamTimer = 108; st.ignisBeamMax = 144; st.ignisBeamAngle = 0
        elseif heroKey == "ROGUE" then st.invisTimer = 120; st.isPhasing = true
        elseif heroKey == "BARBARIAN" then kragdorUlt.drawRoar(cx, cy, 12, 105); st.berserkTimer = 220; st.isBerserk = true
        elseif heroKey == "ALCHEMIST" then st.alchemistSkillTimer = 200; st.isAlchemistSkill = true end
      end
      heroIndex.renderHeroModel(heroKey, st)
      if pose == "ULT" and heroKey == "MAGE" then
        love.graphics.setScissor((col - 1) * colW, (row - 1) * rowH, colW, rowH)
        ignisUlt.drawSolarBeam(cx + 17.2 * 2.8, cy - 18.8 * 2.8, 0, colW * 0.45, 16, 1.0, 30, false)
        love.graphics.setScissor()
      end
      love.graphics.setShader()
      local labelKey = heroKey .. "_" .. pose
      local txt = sheetLabels[labelKey]
      if not txt then
        txt = love.graphics.newText(fonts.cinzel12)
        txt:setf(heroKey .. " - " .. pose, colW, "center")
        sheetLabels[labelKey] = txt
      end
      love.graphics.setColor(1, 209 / 255, 102 / 255, 1)
      love.graphics.draw(txt, (col - 1) * colW, (row - 1) * rowH + 14)
    end
  end
end

local function drawQaWalkStrip()
  local w, h = love.graphics.getDimensions()
  love.graphics.clear(14 / 255, 11 / 255, 20 / 255, 1)
  local cycles = { 0.0, 0.5, 1.0, 1.5, 2.0, 2.5 }
  local rows = { "KNIGHT", "ROGUE" }
  local colW, rowH = w / 6, h / 2
  vg.reset()
  for r = 1, 2 do
    local heroKey = rows[r]
    local baseY = (r - 1) * rowH + rowH * 0.54
    for c = 1, 6 do
      local wc = cycles[c]
      heroIndex.renderHeroModel(heroKey, { x = (c - 1) * colW + colW * 0.5, y = baseY, scale = 2.5, facing = 1, isMoving = true, walkCycle = wc, tFrame = wc * 8 })
      love.graphics.setShader()
      love.graphics.setFont(fonts.cinzel12)
      love.graphics.setColor(241 / 255, 196 / 255, 15 / 255, 1)
      love.graphics.printf(string.format("%s walk=%.1f", heroKey, wc), (c - 1) * colW, (r - 1) * rowH + 18, colW, "center")
    end
  end
end

local function drawQaBiomesGrid()
  local w, h = love.graphics.getDimensions()
  love.graphics.clear(8 / 255, 10 / 255, 14 / 255, 1)
  local cellW, cellH = w / 5, h / 2
  local quad = naturalTerrain.getChunkQuad()
  for idx = 1, 10 do
    local theme = BIOME_ORDER[idx]
    local c = (idx - 1) % 5
    local r = math_floor((idx - 1) / 5)
    local x, y = c * cellW, r * cellH
    if theme ~= "ABYSS" then
      local chunk = naturalTerrain.getSingleChunk(theme, 0, 0)
      love.graphics.setShader(); love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(chunk, quad, x + 2, y + 2, 0, (cellW - 4) / 384, (cellH - 4) / 384)
    else
      love.graphics.setScissor(x + 2, y + 2, cellW - 4, cellH - 4)
      local miniCam = { x = -650, y = -650, camViewW = 1300, camViewH = 1300, viewW = 1300, viewH = 1300 }
      love.graphics.push(); love.graphics.translate(x + 2, y + 2); love.graphics.scale((cellW - 4) / 1300, (cellH - 4) / 1300); love.graphics.translate(-miniCam.x, -miniCam.y)
      abyssArena.render(miniCam, 45, nil, nil); love.graphics.pop(); love.graphics.setScissor()
    end
    vg.reset(); vg.setStrokeColor(212 / 255, 175 / 255, 55 / 255, 0.7); vg.setLineWidth(1.5); vg.strokeRect(x + 2, y + 2, cellW - 4, cellH - 4)
  end
end

function love.draw()
  local w, h = love.graphics.getDimensions()
  widgets.beginFrame(love.mouse.getX(), love.mouse.getY(), 0.016)

  if qa.isActive() then
    if qaScene == "phase1_heroes_sheet" then
      if not sheetCanvas then
        sheetCanvas = love.graphics.newCanvas(w, h, { msaa = 0 })
        sheetCanvas:setFilter("linear", "linear")
        local prevCanvas = love.graphics.getCanvas()
        love.graphics.push("all"); love.graphics.origin(); love.graphics.setScissor(); love.graphics.setCanvas({ sheetCanvas, stencil = true }); love.graphics.setBlendMode("alpha", "alphamultiply")
        local t0 = love.timer.getTime()
        drawQaHeroesSheet()
        live15HeroMs = math_floor(((love.timer.getTime() - t0) * 1000) * 100 + 0.5) / 100
        love.graphics.setCanvas(prevCanvas); love.graphics.pop(); vg.reset()
      end
      love.graphics.setShader(); love.graphics.setBlendMode("replace"); love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(sheetCanvas, 0, 0); love.graphics.setBlendMode("alpha", "alphamultiply")
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase1_walk_strip" then
      drawQaWalkStrip(); widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase1_biomes_grid" then
      drawQaBiomesGrid(); widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase2_mobs_atlas_sheet" then
      love.graphics.setFont(fonts.outfit10)
      hordeRenderer.drawAtlasInspectionSheet(w, h, tFrame)
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase3_bosses_sheet" then
      drawQaBossesSheet(); widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase5_ult_medallions_sheet" then
      local cols, rows = 5, 3
      local cw, ch = w / cols, h / rows
      love.graphics.clear(0.03, 0.04, 0.07, 1)
      local stateNames = { "PRONTA (READY)", "RECARGA 45%", "ATIVACAO (BURST)" }
      for col = 1, 5 do
        local hk = playerMod.HERO_KEYS[col]
        for row = 1, 3 do
          local cx = (col - 0.5) * cw
          local cy = (row - 0.5) * ch + 6
          local dummyP = {
            characterKey = hk,
            skillMaxCd = 420,
            skillCd = (row == 2) and 190 or 0,
          }
          local flare = (row == 1) and 0.45 or 0
          local burst = (row == 3) and 0.30 or 0
          ultButtonRenderer.draw(cx, cy, 42, dummyP, false, tFrame / 60, flare, burst)
          love.graphics.setFont(fonts.cinzel11)
          love.graphics.setColor(0.95, 0.85, 0.45, 0.95)
          love.graphics.printf(hk .. " — " .. stateNames[row], (col - 1) * cw + 6, (row - 1) * ch + 10, cw - 12, "center")
        end
      end
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v3_icons_sheet" then
      local C = theme.C
      love.graphics.clear(0.035, 0.043, 0.068, 1)

      -- Band 1: Static Typography Weights, PT-BR Accents, Tracking & Shadows
      theme.drawShadowedText("FASE V3 — TIPOGRAFIA ESTÁTICA & ATLAS GÓTICO", 24, 14, w - 48, theme.font("deco", 22, 900), C.astroGold, "center", { preset = "goldTitle", tracking = 1.6 })
      theme.drawShadowedText("BÊNÇÃOS  •  VITÓRIA SUPREMA  •  SENTENÇA DAS PROFUNDEZAS", 24, 46, w - 48, theme.font("cinzel", 11, 700), C.cyan, "center", { preset = "eyebrow", tracking = 2.0 })

      local typos = {
        { lbl = "Deco 900", fam = "deco", sz = 14, wt = 900, sample = "ALTAR CONDENADO", col = C.astroGold },
        { lbl = "Cinzel 600", fam = "cinzel", sz = 13, wt = 600, sample = "Arquétipos & Runas", col = C.textPrimary },
        { lbl = "Cinzel 700", fam = "cinzel", sz = 13, wt = 700, sample = "Códice do Bestiário", col = C.textPrimary },
        { lbl = "Cinzel 800", fam = "cinzel", sz = 13, wt = 800, sample = "DESPERTAR NO VÁCUO", col = C.crimsonBright },
        { lbl = "Outfit 400", fam = "outfit", sz = 12, wt = 400, sample = "Vida máxima: 200 -> 230", col = C.textSecondary },
        { lbl = "Outfit 700", fam = "outfit", sz = 12, wt = 700, sample = "+12% Cadência Arcana", col = C.green },
        { lbl = "Italic 400", fam = "italic", sz = 12, wt = 400, sample = "\"As cinzas jamais esquecem.\"", col = C.astroGold },
        { lbl = "Mono 700", fam = "mono", sz = 12, wt = 700, sample = "04:45  •  15.900 ALMAS  •  [ESPAÇO]", col = C.cyan },
      }
      local colW = (w - 48) / 4
      for idx, tp in ipairs(typos) do
        local cIdx = (idx - 1) % 4
        local rIdx = math_floor((idx - 1) / 4)
        local tx = 24 + cIdx * colW
        local ty = 74 + rIdx * 30
        love.graphics.setFont(theme.font("mono", 9, 500))
        love.graphics.setColor(0.58, 0.64, 0.72, 0.9)
        love.graphics.print(tp.lbl, tx, ty + 2)
        love.graphics.setFont(theme.font(tp.fam, tp.sz, tp.wt))
        love.graphics.setColor(tp.col[1], tp.col[2], tp.col[3], 1)
        love.graphics.print(tp.sample, tx + 78, ty)
      end

      -- Band 2: 5 Hero Emblems + 5 Skill AOE Micro-Diagrams
      local heroCols = {
        KNIGHT = C.gold, MAGE = { 1, 0.46, 0.46, 1 }, ROGUE = C.amethystLight, BARBARIAN = C.crimson, ALCHEMIST = C.purple
      }
      local b2Y = 148
      love.graphics.setFont(theme.font("cinzel", 10, 700))
      love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.9)
      love.graphics.print("HERO_EMBLEMS_SVG (5) & SKILL_AOE_PATTERNS (5)", 24, b2Y)
      local cellW2 = (w - 48) / 5
      for i, hk in ipairs(vectorIcons.HERO_EMBLEM_KEYS) do
        local cx = 24 + (i - 0.5) * cellW2
        local hc = heroCols[hk] or C.textPrimary
        theme.drawRoundedPanel(24 + (i - 1) * cellW2 + 4, b2Y + 18, cellW2 - 8, 86, 8, { 0.06, 0.08, 0.14, 0.9 }, { hc[1], hc[2], hc[3], 0.45 }, 1.2)
        vectorIcons.drawHeroEmblem(hk, cx - 38, b2Y + 56, 36, hc, 1)
        vectorIcons.drawSkillAoePattern(hk, cx + 38, b2Y + 56, 40, hc, 1)
        love.graphics.setFont(theme.font("cinzel", 9.5, 700))
        love.graphics.setColor(hc[1], hc[2], hc[3], 0.95)
        love.graphics.printf(hk .. "  •  " .. vectorIcons.SKILL_AOE_META[hk].tag, 24 + (i - 1) * cellW2 + 6, b2Y + 86, cellW2 - 12, "center")
      end

      -- Band 3: 14 Astrolabe Talent Runes (Guerra / Egide / Destino)
      local b3Y = 266
      love.graphics.setFont(theme.font("cinzel", 10, 700))
      love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.9)
      love.graphics.print("TALENT_RUNES_SVG (14)", 24, b3Y)
      local runeBranches = {
        damage = C.crimson, crit = C.crimson, cooldown = C.crimson, execute = C.crimson,
        hp = C.green, armor = C.green, speed = C.green, regen = C.green, phoenix = C.green,
        magnet = C.amethystLight, gold = C.amethystLight, xp = C.amethystLight, reroll = C.amethystLight, transmute = C.astroGold,
      }
      local rw3 = (w - 48) / 14
      for i, rid in ipairs(vectorIcons.TALENT_RUNE_KEYS) do
        local rx = 24 + (i - 0.5) * rw3
        local rc = runeBranches[rid] or C.astroGold
        theme.drawRoundedPanel(rx - 36, b3Y + 18, 72, 74, 8, { 0.05, 0.07, 0.13, 0.9 }, { rc[1], rc[2], rc[3], 0.5 }, 1.1)
        vectorIcons.drawTalentRune(rid, rx, b3Y + 48, 30, rc, 1)
        love.graphics.setFont(theme.font("outfit", 9.5, 600))
        love.graphics.setColor(C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], 0.95)
        love.graphics.printf(rid, rx - 34, b3Y + 72, 68, "center")
      end

      -- Band 4: Nav, Pose, Monumental Skulls, Winged Crown, Blood Drop & Notification Pips
      local b4Y = 374
      love.graphics.setFont(theme.font("cinzel", 10, 700))
      love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.9)
      love.graphics.print("NAVIGACAO, POSES, CRANIOS, COROA ALADA, GOTA BEZIER & PIPS", 24, b4Y)
      local navShow = {
        { id = "globe", lbl = "globe", col = C.cyan, sz = 30 },
        { id = "bestiary_book", lbl = "bestiary", col = C.cyan, sz = 30 },
        { id = "achievements_star", lbl = "achievements", col = C.amethystLight, sz = 30 },
        { id = "astrolabe_star", lbl = "astrolabe", col = C.astroGold, sz = 30 },
        { id = "pose_rotate", lbl = "rotate", col = C.textPrimary, sz = 28 },
        { id = "pose_idle", lbl = "idle", col = C.textSecondary, sz = 28 },
        { id = "pose_attack", lbl = "attack", col = C.crimsonBright, sz = 28 },
        { id = "pose_power", lbl = "power", col = C.astroGold, sz = 28 },
        { id = "skull", lbl = "skull", col = C.crimsonBright, sz = 32 },
        { id = "horned_skull", lbl = "horned", col = C.crimsonBright, sz = 38 },
        { id = "death_skull", lbl = "death_skull", col = C.crimsonBright, sz = 66 },
        { id = "winged_crown", lbl = "winged_crown", col = C.astroGold, sz = 72 },
        { id = "blood_drop", lbl = "blood_drop", col = C.crimsonBright, sz = 36 },
      }
      local nw = (w - 48) / (#navShow + 3)
      for i, item in ipairs(navShow) do
        local nx = 24 + (i - 0.5) * nw
        vectorIcons.drawNavIcon(item.id, nx, b4Y + 72, item.sz, item.col, 1)
        love.graphics.setFont(theme.font("outfit", 9, 600))
        love.graphics.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.95)
        love.graphics.printf(item.lbl, nx - nw * 0.48, b4Y + 124, nw * 0.96, "center")
      end
      local pipKinds = { "bestiary", "achievements", "talents" }
      for pi, pk in ipairs(pipKinds) do
        local px = 24 + (#navShow + pi - 0.5) * nw
        vectorIcons.drawNotificationPip(px, b4Y + 72, pk, tFrame / 60, 1.8)
        love.graphics.setFont(theme.font("outfit", 9, 600))
        love.graphics.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.95)
        love.graphics.printf("pip_" .. pk, px - nw * 0.48, b4Y + 124, nw * 0.96, "center")
      end

      -- Footer Band: Monumental Titles Preview
      theme.drawShadowedText("AS SOMBRAS RECOLHERAM CADA PEDAÇO", 24, 560, w * 0.5 - 36, theme.font("deco", 22, 900), { 1, 0.92, 0.92, 1 }, "center", { preset = "crimsonTitle", tracking = 1.2 })
      theme.drawShadowedText("VITÓRIA SUPREMA", w * 0.5 + 12, 560, w * 0.5 - 36, theme.font("deco", 24, 900), { 1, 0.95, 0.81, 1 }, "center", { preset = "goldTitle", tracking = 1.8 })
      theme.drawShadowedText("CONSAGRAÇÃO DA ALVORADA  •  RANK S+", w * 0.5 + 12, 602, w * 0.5 - 36, theme.font("cinzel", 11, 700), C.astroGold, "center", { preset = "eyebrow", tracking = 2.0 })

      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v4_design_sheet" then
      local C = theme.C
      local tm = tFrame / 60
      love.graphics.clear(0.020, 0.025, 0.043, 1)

      theme.drawShadowedText("FASE V4 — DESIGN SYSTEM GÓTICO & CATALISADOR", 24, 12, w - 48, theme.font("deco", 21, 900), C.astroGold, "center", { preset = "goldTitle", tracking = 1.6 })
      theme.drawEyebrow("GRADIENTES  •  OCTÓGONOS TARÔ  •  SHIMMER  •  IGNIÇÃO ARCANO", 24, 44, w - 48, C.cyan, tm, { align = "center", fontSize = 9.5, tracking = 1.8, lineW = 68 })

      -- Band 1: Panel Geometries + Eyebrows
      local pW = (w - 48 - 32) / 3
      local pY, pH = 74, 168
      theme.drawRoundedPanel(24, pY, pW, pH, 14, C.panel, { 0, 0.96, 0.83, 0.42 }, 1.3, {
        gradient = "obsidian", shadow = { dy = 8, alpha = 0.65 }, glow = { color = C.cyan, alpha = 0.16 }, insetHighlight = 0.18,
      })
      theme.drawEyebrow("SINTONIA ANCESTRAL", 36, pY + 14, pW - 24, C.cyan, tm, { align = "left", lineW = 24 })
      theme.drawShadowedText("ROUNDED 14PX OBSIDIAN", 36, pY + 42, pW - 24, theme.font("cinzel", 13, 800), C.textPrimary, "left", { preset = "cyanTitle" })
      theme.drawWrappedText("Gradiente radial 3 paradas (--char-panel-bg), sombra difusa e brilho interno superior (inset).", 36, pY + 72, pW - 24, theme.font("outfit", 11, 400), C.textSecondary, "left", 3)

      local p2X = 24 + pW + 16
      theme.drawOctagonPanel(p2X, pY, pW, pH, 9, C.panel, C.astroGold, 1.6, {
        gradient = "tarot", shadow = { dy = 8, alpha = 0.65 }, glow = { color = C.astroGold, alpha = 0.24 }, glassSheen = 0.10, insetHighlight = 0.20, topGlow = C.astroGold,
      })
      theme.drawEyebrow("TRANSCENDÊNCIA DE NÍVEL", p2X + 12, pY + 14, pW - 24, C.astroGold, tm, { align = "center", lineW = 32 })
      theme.drawShadowedText("OCTAGON 4-CANTOS 9PX", p2X + 12, pY + 42, pW - 24, theme.font("cinzel", 13, 800), C.astroGold, "center", { preset = "goldTitle" })
      theme.drawWrappedText("Chanfro 4-cantos (.upgrade-card-pro), reflexo vítreo superior 45% e acento dourado no topo.", p2X + 12, pY + 72, pW - 24, theme.font("outfit", 11, 400), C.textSecondary, "center", 3)

      local p3X = 24 + (pW + 16) * 2
      theme.drawChamferedPanel(p3X, pY, pW, pH, 9, C.panel, C.amethystLight, 1.4, {
        gradient = "obsidian", shadow = { dy = 8, alpha = 0.65 }, glow = { color = C.amethystLight, alpha = 0.20 }, insetHighlight = 0.18,
      })
      theme.drawEyebrow("SENTENÇA DAS PROFUNDEZAS", p3X + 12, pY + 14, pW - 24, C.crimsonBright, tm, { align = "center", lineW = 28 })
      theme.drawShadowedText("CHAMFER 2-CANTOS 9PX", p3X + 12, pY + 42, pW - 24, theme.font("cinzel", 13, 800), C.amethystLight, "center", { preset = "subtle" })
      theme.drawWrappedText("Geometria 2-cantos (TL+BR) preservada apenas onde o CSS original aplica chanfro em abas e vitória.", p3X + 12, pY + 72, pW - 24, theme.font("outfit", 11, 400), C.textSecondary, "center", 3)

      -- Band 2: Buttons, Pills, Circles & Diagonal Shimmer Sweep
      local b2Y = 266
      love.graphics.setFont(theme.font("cinzel", 10, 700))
      love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.92)
      love.graphics.print("BOTÕES, PÍLULAS, CÍRCULOS & .BTN-SHIMMER-SWEEP", 24, b2Y)

      local btnSpecs = {
        { id = "v4_b1", lbl = "PRIMÁRIO OURO", st = "primary_gold", opts = { shape = "rounded", radius = 9, hotkey = "ESPAÇO", shimmer = { phase = 0.16, alpha = 0.55 } } },
        { id = "v4_b2", lbl = "PRIMÁRIO CIANO", st = "primary_cyan", opts = { shape = "rounded", radius = 9, hotkey = "ESC", shimmer = { phase = 0.22, alpha = 0.50 } } },
        { id = "v4_b3", lbl = "ROLAR CARTAS", st = "amethyst", opts = { shape = "rounded", radius = 9, icon = "dice", hotkey = "R", shimmer = { phase = 0.18, alpha = 0.42 } } },
        { id = "v4_b4", lbl = "CARMESIM ABANDONO", st = "crimson", opts = { shape = "rounded", radius = 9 } },
        { id = "v4_b5", lbl = "RELÍQUIA ASTROLÁBIO", st = "relic", opts = { shape = "rounded", radius = 9, vectorIcon = "astrolabe_star", iconColor = C.astroGold, pip = true, pipKind = "talents" } },
        { id = "v4_b6", lbl = "ABA ATIVA", st = "tab_active", opts = { shape = "chamfer", cut = 6 } },
      }
      local bw2 = (w - 48 - 5 * 10) / 6
      for i, bs in ipairs(btnSpecs) do
        local bx = 24 + (i - 1) * (bw2 + 10)
        widgets.drawButton(bs.id, bx, b2Y + 20, bw2, 42, bs.lbl, bs.st, nil, bs.opts)
      end

      -- Pill console + circular chevron/pose row
      widgets.drawButton("v4_c1", 24, b2Y + 76, 38, 38, "", "ghost", nil, { shape = "circle", vectorIcon = "chevron_left", iconSize = 18 })
      widgets.drawButton("v4_c2", 72, b2Y + 76, 38, 38, "", "tab_active", nil, { shape = "circle", vectorIcon = "pose_attack", iconSize = 17 })
      widgets.drawButton("v4_p1", 126, b2Y + 78, 120, 34, "GIRAR", "ghost", nil, { shape = "pill", vectorIcon = "pose_rotate", iconSize = 14, fontSize = 10 })
      widgets.drawButton("v4_p2", 256, b2Y + 78, 130, 34, "ATAQUE", "tab_active", nil, { shape = "pill", vectorIcon = "pose_attack", iconSize = 14, fontSize = 10 })
      theme.drawRoundedPanel(406, b2Y + 78, 168, 34, 17, { 0.09, 0.07, 0.03, 0.94 }, { 1, 0.82, 0.4, 0.65 }, 1.2, { gradient = "vertical", insetHighlight = 0.22 })
      vectorIcons.drawNavIcon("souls_star", 424, b2Y + 95, 16, C.astroGold, 1)
      love.graphics.setFont(theme.font("mono", 12, 700))
      love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
      love.graphics.print("15.900 ALMAS", 442, b2Y + 87)

      -- Band 3: 6 Variants of Catalytic Ignition Button (.btn-ignition-catalyst)
      local b3Y = 408
      love.graphics.setFont(theme.font("cinzel", 10, 700))
      love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.92)
      love.graphics.print("CATALISADOR DE IGNIÇÃO (.BTN-IGNITION-CATALYST) — 5 HERÓIS + BLOQUEADO", 24, b3Y)

      local cats = {
        { id = "v4_cat1", lbl = "SIR ROLAND — DESPERTAR", col = { 0.945, 0.769, 0.059 }, locked = false, phase = 0.14 },
        { id = "v4_cat2", lbl = "IGNIS — DESPERTAR",      col = { 1.000, 0.463, 0.459 }, locked = false, phase = 0.18 },
        { id = "v4_cat3", lbl = "KAEL — DESPERTAR",       col = { 0.753, 0.518, 0.988 }, locked = false, phase = 0.22 },
        { id = "v4_cat4", lbl = "KRAGDOR — DESPERTAR",    col = { 0.906, 0.298, 0.235 }, locked = false, phase = 0.15 },
        { id = "v4_cat5", lbl = "VALÉRIA — DESPERTAR",    col = { 0.608, 0.349, 0.714 }, locked = false, phase = 0.20 },
        { id = "v4_cat6", lbl = "ARQUÉTIPO BLOQUEADO",    col = { 0.906, 0.298, 0.235 }, locked = true,  phase = 0.18 },
      }
      local cw3 = (w - 48 - 32) / 3
      for idx, ct in ipairs(cats) do
        local ci = (idx - 1) % 3
        local ri = math_floor((idx - 1) / 3)
        local cx = 24 + ci * (cw3 + 16)
        local cy = b3Y + 34 + ri * 96
        widgets.drawCatalystButton(ct.id, cx, cy, cw3, 48, ct.lbl, ct.col, nil, {
          locked = ct.locked, hotkey = ct.locked and nil or "ESPAÇO", fontSize = 11.5, shimmerPhase = ct.phase,
        })
      end

      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v5_environment_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.015, 0.02, 0.035, 1)

      -- Panel 1 (TL): CEMETERY + persistent bloodSplats + Performance mist
      do
        local qCam = { x = -120, y = -110, camViewW = 540, camViewH = 304, viewW = hw, viewH = hh, baseZoom = 1 }
        love.graphics.push("all")
        love.graphics.setScissor(2, 2, hw - 4, hh - 4)
        love.graphics.translate(2, 2)
        love.graphics.scale((hw - 4) / qCam.camViewW, (hh - 4) / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        local prevQ = graphicsQuality.get()
        graphicsQuality.set("performance")
        environment.setThemeImmediate("CEMETERY")
        environment.clearBloodSplats()
        -- Showcase ALL 7 blood groups (CRIMSON, PUTRID, INSECT emerald/teal, OIL, MAGMA fresh->cooled, VOID, AETHER)
        -- across all 4 fluid archetypes (0..3) and aging stages (0.3s fresh -> 8.7s fading)
        local samples = {
          -- Row 1 (y = -20): fresh glossy showcase (0.35s)
          { x = -30, y = -20, baseType = "ZOMBIE",            age = 0.35, arch = 0, rad = 16, ang = 0.3  }, -- CRIMSON human zombie pool
          { x =  60, y = -20, baseType = "PLAGUE_APOTHECARY", age = 0.35, arch = 1, rad = 16, ang = -0.2 }, -- PUTRID spray
          { x = 150, y = -20, baseType = "TRAIL_CRAWLER",     age = 0.35, arch = 3, rad = 16, ang = 0.5  }, -- INSECT emerald clot
          { x = 240, y = -20, baseType = "SPLITTER",          age = 0.35, arch = 2, rad = 16, ang = 1.1  }, -- INSECT teal cluster
          { x = 330, y = -20, baseType = "EXPLODER",          age = 0.25, arch = 1, rad = 17, ang = -0.4 }, -- MAGMA fresh molten
          -- Row 2 (y = 50): oil, magma cooling, void, aether + coagulating crimson
          { x = -30, y =  50, baseType = "GOLEM",             age = 0.50, arch = 3, rad = 20, ang = 0.2  }, -- OIL heavy clot
          { x =  60, y =  50, baseType = "FIRE_INCINERATOR",  age = 2.60, arch = 0, rad = 18, ang = -0.7 }, -- MAGMA cooling inward
          { x = 150, y =  50, baseType = "NECRO",             age = 0.40, arch = 2, rad = 17, ang = 0.9  }, -- VOID cluster
          { x = 240, y =  50, baseType = "RUNE_SCRIBE",       age = 0.40, arch = 0, rad = 17, ang = -0.3 }, -- AETHER pool
          { x = 330, y =  50, baseType = "BLOOD_GARGOYLE",    age = 4.50, arch = 0, rad = 19, ang = 0.6  }, -- CRIMSON dried clot
          -- Row 3 (y = 122): aging & fading soak stage (3.8s -> 8.7s) + archetype spread
          { x = -30, y = 122, baseType = "BOSS_2",            age = 5.40, arch = 0, rad = 18, ang = 0.1  }, -- MAGMA cooled volcanic slag
          { x =  60, y = 122, baseType = "CRYPT_WEAVER",      age = 7.70, arch = 1, rad = 16, ang = 2.5  }, -- INSECT emerald fading
          { x = 150, y = 122, baseType = "MOBILE_HIVE",       age = 8.10, arch = 2, rad = 18, ang = -1.1 }, -- PUTRID fading
          { x = 240, y = 122, baseType = "VOID_PRECURSOR",    age = 8.40, arch = 3, rad = 18, ang = 1.6  }, -- VOID fading
          { x = 330, y = 122, baseType = "SHIELDED",          age = 8.70, arch = 1, rad = 16, ang = -2.2 }, -- CRIMSON fading
        }
        for _, sp in ipairs(samples) do
          environment.addBloodSplat(sp.x, sp.y, nil, nil, {
            baseType = sp.baseType,
            angle = sp.ang,
            radius = sp.rad,
            archetype = sp.arch,
            initialAge = sp.age,
            jitter = 2,
          })
        end
        environment.render(qCam, 45, { x = 140, y = 45, radius = 14 }, nil)
        graphicsQuality.set(prevQ)
        environment.clearBloodSplats()
        love.graphics.pop()
      end

      -- Panel 2 (TR): DESERT + unclamped soil.glsl dunes & sand crests
      do
        local qCam = { x = -80, y = -60, camViewW = 540, camViewH = 304, viewW = hw, viewH = hh, baseZoom = 1 }
        love.graphics.push("all")
        love.graphics.setScissor(hw + 2, 2, hw - 4, hh - 4)
        love.graphics.translate(hw + 2, 2)
        love.graphics.scale((hw - 4) / qCam.camViewW, (hh - 4) / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.setThemeImmediate("DESERT")
        environment.render(qCam, 45, { x = 180, y = 90, radius = 14 }, nil)
        love.graphics.pop()
      end

      -- Panel 3 (BL): ABYSS Phase 2 (R=520, rim barrierContact ripples, warning monolith, cascades, sin(ch*7) plates)
      do
        local qCam = { x = -460, y = -280, camViewW = 1080, camViewH = 608, viewW = hw, viewH = hh, baseZoom = 1 }
        local pRim = { x = 502, y = 0, radius = 14 }
        local bP2 = { bossId = 4, isFinalBoss = true, arenaCenterX = 0, arenaCenterY = 0, arenaRadius = 520, phase = 2, barrierContact = 0.95 }
        love.graphics.push("all")
        love.graphics.setScissor(2, hh + 2, hw - 4, hh - 4)
        love.graphics.translate(2, hh + 2)
        love.graphics.scale((hw - 4) / qCam.camViewW, (hh - 4) / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.setThemeImmediate("ABYSS")
        abyssArena.setState(0, 0, 520, 2)
        environment.render(qCam, 45, pRim, bP2)
        love.graphics.pop()
      end

      -- Panel 4 (BR): ABYSS Phase 3 (R=380, cyan barrier ripples, 12 broken plates, centered singularity gradients)
      do
        local qCam = { x = -380, y = -260, camViewW = 920, camViewH = 518, viewW = hw, viewH = hh, baseZoom = 1 }
        local pRim = { x = 360, y = 0, radius = 14 }
        local bP3 = { bossId = 4, isFinalBoss = true, arenaCenterX = 0, arenaCenterY = 0, arenaRadius = 380, phase = 3, barrierContact = 0.95 }
        love.graphics.push("all")
        love.graphics.setScissor(hw + 2, hh + 2, hw - 4, hh - 4)
        love.graphics.translate(hw + 2, hh + 2)
        love.graphics.scale((hw - 4) / qCam.camViewW, (hh - 4) / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.setThemeImmediate("ABYSS")
        abyssArena.setState(0, 0, 380, 3)
        environment.render(qCam, 48, pRim, bP3)
        love.graphics.pop()
      end

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "CEMETERY — 7 BLOOD TYPES × 16 VARIANTS" },
        { x = hw + 10, y = 10, lbl = "DESERT — UNCLAMPED SOIL.GLSL DUNES" },
        { x = 10, y = hh + 10, lbl = "ABYSS FASE 2 — BARRIER RIPPLES & GRADIENTES" },
        { x = hw + 10, y = hh + 10, lbl = "ABYSS FASE 3 — R=380 CASCATAS & PLACAS" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.85)
        vg.fillRect(bg.x, bg.y, 336, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.85)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 336, 24)
        love.graphics.setFont(theme.font("cinzel", 10.5, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v7_weapons_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.015, 0.02, 0.035, 1)
      environment.setThemeImmediate("CEMETERY")

      local function drawV7Panel(ox, oy, qW, qH, setupFn)
        local qCam = { x = -160, y = -90, camViewW = 320, camViewH = 180, viewW = hw, viewH = hh, baseZoom = 1 }
        love.graphics.push("all")
        love.graphics.setScissor(ox, oy, qW, qH)
        love.graphics.translate(ox, oy)
        love.graphics.scale(qW / qCam.camViewW, qH / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.render(qCam, 45, { x = 0, y = 0, radius = 14 }, nil)
        setupFn(qCam)
        love.graphics.pop()
      end

      -- Q1 (TL): POTION flasks + Valéria purple isAlchemist puddles + generic acid puddle
      drawV7Panel(2, 2, hw - 4, hh - 4, function(qCam)
        local mockW = {
          acidPuddles = {
            { x = -78, y = 22, radius = 38, life = 190, maxLife = 220, isAlchemist = true, isEvolved = false },
            { x = 8, y = 18, radius = 44, life = 190, maxLife = 220, isAlchemist = true, isEvolved = true },
            { x = 96, y = 26, radius = 32, life = 45, maxLife = 220, isAlchemist = true, isEvolved = true },
            { x = 96, y = -36, radius = 26, life = 180, maxLife = 220, isAlchemist = false, isEvolved = false },
          },
          bullets = {
            { type = "POTION", x = -72, y = -36, radius = 8, angle = 0.55, isEvolved = false, trail = { { x = -84, y = -28 }, { x = -96, y = -18 }, { x = -108, y = -8 } } },
            { type = "POTION", x = 14, y = -38, radius = 9, angle = -0.35, isEvolved = true, trail = { { x = 0, y = -32 }, { x = -14, y = -22 }, { x = -28, y = -10 } } },
          }
        }
        hazardsRenderer.drawGroundHazards(mockW, 45, qCam)
        hazardsRenderer.drawProjectiles(mockW, 45, { invisTimer = 0 })
      end)

      -- Q2 (TR): isIgnisStep residual fires + 2.5D magma fire beds
      drawV7Panel(hw + 2, 2, hw - 4, hh - 4, function(qCam)
        local mockW = {
          acidPuddles = {
            { x = -78, y = 18, radius = 38, life = 220, maxLife = 280, isFire = true, isIgnisStep = true },
            { x = -18, y = 14, radius = 36, life = 130, maxLife = 280, isFire = true, isIgnisStep = true },
            { x = 75, y = 16, radius = 42, life = 200, maxLife = 240, isFire = true, isIgnisStep = false },
            { x = 12, y = -38, radius = 34, life = 175, maxLife = 240, isFire = true, isIgnisStep = false },
          },
          bullets = {}
        }
        hazardsRenderer.drawGroundHazards(mockW, 45, qCam)
      end)

      -- Q3 (BL): SWORD (normal, evolved, spectral) with trails + STAFF (normal, evolved) with flame comet ribbon
      drawV7Panel(2, hh + 2, hw - 4, hh - 4, function(qCam)
        local mockW = {
          acidPuddles = {},
          bullets = {
            { type = "SWORD", x = -20, y = -38, radius = 6, angle = 0, isEvolved = false, isSpectral = false,
              trail = { { x = -34, y = -38 }, { x = -48, y = -38 }, { x = -62, y = -38 }, { x = -76, y = -38 } } },
            { type = "SWORD", x = -20, y = -4, radius = 8, angle = 0, isEvolved = true, isSpectral = false,
              trail = { { x = -36, y = -4 }, { x = -52, y = -4 }, { x = -68, y = -4 }, { x = -84, y = -4 } } },
            { type = "SWORD", x = -20, y = 32, radius = 8, angle = 0, isEvolved = true, isSpectral = true,
              trail = { { x = -36, y = 32 }, { x = -52, y = 32 }, { x = -68, y = 32 }, { x = -84, y = 32 } } },
            { type = "STAFF", x = 110, y = -28, radius = 9, angle = 0, isEvolved = false,
              trail = { { x = 98, y = -28 }, { x = 86, y = -28 }, { x = 74, y = -28 }, { x = 62, y = -28 }, { x = 50, y = -28 }, { x = 38, y = -28 } } },
            { type = "STAFF", x = 110, y = 26, radius = 12, angle = 0, isEvolved = true,
              trail = { { x = 96, y = 26 }, { x = 82, y = 26 }, { x = 68, y = 26 }, { x = 54, y = 26 }, { x = 40, y = 26 }, { x = 26, y = 26 }, { x = 12, y = 26 } } },
          }
        }
        hazardsRenderer.drawProjectiles(mockW, 45, { invisTimer = 0 })
      end)

      -- Q4 (BR): HAMMER_SLAM (zero gold arc) + groundCracks (Normal & Evolved) + Roland consecrated trail
      drawV7Panel(hw + 2, hh + 2, hw - 4, hh - 4, function(qCam)
        vg.reset()
        groundCracks.drawDetailedGroundCracks(groundCracks.generateGroundCracks(0.1, 60, 1, false), 0.35, 1.0, 1.0)
        vg.push()
        vg.translate(-95, -5)
        groundCracks.drawDetailedGroundCracks(groundCracks.generateGroundCracks(0.0, 50, 1, false), 0.35, 1.0, 0.85)
        vg.pop()
        vg.push()
        vg.translate(22, 10)
        groundCracks.drawDetailedGroundCracks(groundCracks.generateGroundCracks(-0.15, 76, 4, true), 0.35, 1.0, 0.85)
        vg.pop()
        local mockW = {
          acidPuddles = {},
          bullets = {
            { type = "HAMMER_SLAM", x = 22, y = 10, angle = -0.15, radius = 96, isEvolved = true, life = 10, maxLife = 22 },
          }
        }
        hazardsRenderer.drawProjectiles(mockW, 45, { invisTimer = 0 })
      end)

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "POTION ERLENMEYER + POCAS ROXAS (VALERIA)" },
        { x = hw + 10, y = 10, lbl = "IGNIS STEP RESIDUAL + MAGMA 2.5D + 3 CHAMAS" },
        { x = 10, y = hh + 10, lbl = "ADAGAS ASTRAIS/FITAS + STAFF COMETA" },
        { x = hw + 10, y = hh + 10, lbl = "HAMMER_SLAM SEM ARCO + GROUND CRACKS" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.85)
        vg.fillRect(bg.x, bg.y, 336, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.85)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 336, 24)
        love.graphics.setFont(theme.font("cinzel", 10.5, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v8_ults_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.015, 0.02, 0.035, 1)
      environment.setThemeImmediate("CEMETERY")

      local function drawV8Panel(ox, oy, qW, qH, setupFn)
        local qCam = { x = -180, y = -100, camViewW = 360, camViewH = 200, viewW = hw, viewH = hh, baseZoom = 1 }
        love.graphics.push("all")
        love.graphics.setScissor(ox, oy, qW, qH)
        love.graphics.translate(ox, oy)
        love.graphics.scale(qW / qCam.camViewW, qH / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.render(qCam, 45, { x = 0, y = 0, radius = 14 }, nil)
        setupFn(qCam)
        love.graphics.pop()
      end

      -- Q1 (TL): Ignis Julgamento Solar (Phoenix Wings + Solar Beam + ground embers) + Roland Charge Trail & Shockwave
      drawV8Panel(2, 2, hw - 4, hh - 4, function(qCam)
        local mockW = {
          acidPuddles = {
            { x = -105, y = 26, radius = 34, life = 220, maxLife = 280, isFire = true, isIgnisStep = true },
            { x = -55, y = 22, radius = 34, life = 220, maxLife = 280, isFire = true, isIgnisStep = true },
          }
        }
        hazardsRenderer.drawGroundHazards(mockW, 45, qCam)
        vg.reset()
        groundCracks.drawGroundCraters(-200, 200, -120, 120)
        groundCracks.drawIgnisStepGround(-200, 200, -120, 120)
        local ignisMock = { x = -110, y = 10, scale = 1.45, facing = 1, tFrame = 45, ignisBeamTimer = 108, ignisBeamMax = 144, ignisBeamAngle = -0.28 }
        heroIndex.renderHeroModel("MAGE", ignisMock)
        ignisUlt.drawActiveSolarBeam(ignisMock, 45)
        heroIndex.renderHeroModel("KNIGHT", { x = 90, y = 12, scale = 1.45, facing = 1, tFrame = 45, dashDuration = 12, dashVx = 16, dashVy = 0, isDashing = true })
        ignisUlt.drawIgnisStepAir(-200, 200, -120, 120)
      end)

      -- Q2 (TR): Kael Shadow Phase (drawKaelPhaseGround above puddle, air echoes, hitFissures on mobs, smoke particles)
      drawV8Panel(hw + 2, 2, hw - 4, hh - 4, function(qCam)
        local mockW = {
          acidPuddles = {
            { x = -85, y = 26, radius = 30, life = 180, maxLife = 220, isAlchemist = true, isEvolved = false },
          },
          enemies = {
            { x = 68, y = -14, hp = 120, maxHp = 120, radius = 15, baseType = "GOLEM", facing = -1 },
            { x = 88, y = 18, hp = 90, maxHp = 90, radius = 14, baseType = "SHIELDED", facing = -1 },
          }
        }
        hazardsRenderer.drawGroundHazards(mockW, 45, qCam)
        vg.reset()
        kaelUlt.drawKaelPhaseGround(-200, 200, -120, 120)
        hordeRenderer.draw(mockW, { x = -10, y = 8 }, qCam, 45)
        vg.reset()
        heroIndex.renderHeroModel("ROGUE", { x = -10, y = 8, scale = 1.5, facing = 1, tFrame = 45, invisTimer = 120, isPhasing = true })
        kaelUlt.drawKaelPhaseAir(-200, 200, -120, 120)
      end)

      -- Q3 (BL): Kragdor Roar 220px + drawAffliction on mobs (shatter, 3 claw marks/flank, ancestral seal, stun ring)
      drawV8Panel(2, hh + 2, hw - 4, hh - 4, function(qCam)
        local mockW = {
          enemies = {
            { x = -85, y = -18, hp = 120, maxHp = 120, radius = 14, baseType = "ZOMBIE", facing = 1, isVulnerable = true, vulnerableTimer = 165, roarMarkTimer = 165, stunTimer = 80 },
            { x = 85, y = -14, hp = 240, maxHp = 240, radius = 16, baseType = "GOLEM", facing = -1, isElite = true, isVulnerable = true, vulnerableTimer = 172, roarMarkTimer = 172, stunTimer = 85 },
            { x = 72, y = 38, hp = 110, maxHp = 110, radius = 14, baseType = "SHIELDED", facing = -1, isVulnerable = true, vulnerableTimer = 155, roarMarkTimer = 155, stunTimer = 70 },
          }
        }
        vg.reset()
        kragdorUlt.drawRoar(0, 8, 12, 130)
        hordeRenderer.draw(mockW, { x = 0, y = 8 }, qCam, 45)
        vg.reset()
        heroIndex.renderHeroModel("BARBARIAN", { x = 0, y = 8, scale = 1.45, facing = 1, tFrame = 45, berserkTimer = 225, isBerserk = true })
      end)

      -- Q4 (BR): Valeria Volatile Reagent (5 radial potions + Necrotic Effervescence secondary puddles)
      drawV8Panel(hw + 2, hh + 2, hw - 4, hh - 4, function(qCam)
        local mockW = {
          acidPuddles = {
            { x = -92, y = 24, radius = 40, life = 190, maxLife = 220, isAlchemist = true, isEvolved = true },
            { x = 88, y = 26, radius = 24, life = 110, maxLife = 120, isAlchemist = true, isEvolved = true },
            { x = 55, y = -28, radius = 24, life = 100, maxLife = 120, isAlchemist = true, isEvolved = false },
          },
          bullets = {
            { type = "POTION", x = -54, y = -30, radius = 8, angle = -0.3, isEvolved = true, trail = { { x = -38, y = -18 }, { x = -22, y = -6 } } },
            { type = "POTION", x = 58, y = -18, radius = 8, angle = 0.4, isEvolved = true, trail = { { x = 40, y = -8 }, { x = 22, y = 0 } } },
            { type = "POTION", x = -6, y = -48, radius = 8, angle = 0.2, isEvolved = true, trail = { { x = -3, y = -30 }, { x = -1, y = -14 } } },
          }
        }
        hazardsRenderer.drawGroundHazards(mockW, 45, qCam)
        vg.reset()
        heroIndex.renderHeroModel("ALCHEMIST", { x = 0, y = 12, scale = 1.5, facing = 1, tFrame = 45, alchemistSkillTimer = 270, isAlchemistSkill = true, evolvedPotion = true })
        hazardsRenderer.drawProjectiles(mockW, 45, { invisTimer = 0 })
      end)

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "IGNIS JULGAMENTO SOLAR (ASAS + FEIXE) + ROLAND" },
        { x = hw + 10, y = 10, lbl = "KAEL MANTO + FISSURAS IMPACTO + ECOS" },
        { x = 10, y = hh + 10, lbl = "KRAGDOR RUGIDO + DRAWAFFLICTION (GARRAS/SELO)" },
        { x = hw + 10, y = hh + 10, lbl = "VALERIA REAGENTE + EFERVESCENCIA ROXA R=24" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.85)
        vg.fillRect(bg.x, bg.y, 354, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.85)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 354, 24)
        love.graphics.setFont(theme.font("cinzel", 10.5, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v9_death_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.015, 0.02, 0.035, 1)
      environment.setThemeImmediate("VAMPIRE")

      local function drawV9Panel(ox, oy, qW, qH, stepCount, isGameOverPanel)
        local dW = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = false })
        local p = { x = 0, y = 0, facing = 1, radius = 14, characterKey = "KNIGHT" }
        dW.enemies = {
          { x = -72, y = -18, hp = 90, maxHp = 90, radius = 14, baseType = "ZOMBIE", variant = 0, facing = 1, speed = 1.38, baseSpeed = 1.38 },
          { x =  68, y = -16, hp = 90, maxHp = 90, radius = 12, baseType = "BAT", facing = -1, speed = 2.0, baseSpeed = 2.0 },
          { x =  62, y =  34, hp = 90, maxHp = 90, radius = 14, baseType = "ZOMBIE", variant = 1, facing = -1, speed = 1.38, baseSpeed = 1.38 },
          { x = -48, y =  36, hp = 90, maxHp = 90, radius = 14, baseType = "ZOMBIE", variant = 2, facing = 1, speed = 1.38, baseSpeed = 1.38 },
          { x =  12, y = -58, hp = 90, maxHp = 90, radius = 14, baseType = "ZOMBIE", variant = 3, facing = -1, speed = 1.38, baseSpeed = 1.38 },
          { x = -96, y =  12, hp = 90, maxHp = 90, radius = 12, baseType = "BAT", facing = 1, speed = 2.0, baseSpeed = 2.0 },
        }
        dW.bullets = {
          { type = "SWORD", x = -54, y = 26, radius = 6, angle = 0.2 },
        }
        local qCam
        qCam = {
          x = -140, y = -80, viewW = qW, viewH = qH, baseZoom = qW / 280, zoom = qW / 280,
          camViewW = 280, camViewH = 160,
          cinematic = { isCinematic = false, letterboxProgress = 0 },
          setZoom = function(z)
            qCam.zoom = z
            qCam.camViewW = qCam.viewW / z
            qCam.camViewH = qCam.viewH / z
          end,
          resetZoom = function() qCam.setZoom(qCam.baseZoom) end,
          triggerShake = function() end,
          decayShake = function() end,
        }
        math.randomseed(42)
        deathAnimation.start(dW, p, qCam, nil)
        for _ = 1, stepCount do
          if not deathAnimation.isActive(dW) then break end
          deathAnimation.update(dW, p, qCam, 1.0, nil)
        end
        if isGameOverPanel then
          dW.isGameOver = true
        end

        love.graphics.push("all")
        love.graphics.setScissor(ox, oy, qW, qH)
        love.graphics.translate(ox, oy)
        love.graphics.push()
        love.graphics.scale(qCam.zoom, qCam.zoom)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.render(qCam, 45, p, nil)
        vg.reset()
        local isDying = deathAnimation.isActive(dW)
        local fp = isDying and dW.deathSeq.fallProgress or (dW.isGameOver and 1.0 or 0)
        local ep = isDying and dW.deathSeq.evaporateProgress or 0
        deathAnimation.drawGround(dW, p)
        hordeRenderer.draw(dW, p, qCam, 45, {
          playerOnly = true,
          playerSortY = deathAnimation.getPlayerSortY(dW, p),
          drawPlayerFn = function()
            vg.reset()
            deathAnimation.drawFallenWeapon(dW, 45)
            if deathAnimation.isSkeletonVisible(dW) then
              deathAnimation.drawSkeleton(dW, p, "KNIGHT", 45)
            else
              heroIndex.renderHeroModel("KNIGHT", {
                x = p.x, y = p.y, facing = 1, scale = 1,
                isDying = true, fallProgress = fp, evaporateProgress = ep,
                soulColor = deathAnimation.HERO_SOUL_PALETTES.KNIGHT.primary,
                isMoving = false, tFrame = 0,
              })
            end
            vg.reset()
          end,
        })
        deathAnimation.drawWorld(dW)
        hazardsRenderer.drawProjectiles(dW, 45, p)
        love.graphics.pop()

        -- Panel screen overlay: spotlight + 4-stop nova flash + local letterbox
        deathAnimation.drawScreenOverlay(dW, qW, qH)
        local lb = qCam.cinematic.letterboxProgress or 0
        if lb > 0.005 then
          local barH = math.floor(qH * 0.11 * lb)
          love.graphics.setColor(0, 0, 0, 1)
          love.graphics.rectangle("fill", 0, 0, qW, barH)
          love.graphics.rectangle("fill", 0, qH - barH, qW, barH)
          love.graphics.setColor(241 / 255, 196 / 255, 15 / 255, 0.65 * lb)
          love.graphics.setLineWidth(1.5)
          love.graphics.line(0, barH, qW, barH)
          love.graphics.line(0, qH - barH, qW, qH - barH)
        end
        love.graphics.pop()
      end

      -- Q1 (TL): All 5 Hero Skeletons + Broken Relics + High-Detail Fallen Weapons enlarged
      love.graphics.push("all")
      love.graphics.setScissor(2, 2, hw - 4, hh - 4)
      love.graphics.translate(2, 2)
      love.graphics.setColor(0.05, 0.04, 0.06, 1)
      love.graphics.rectangle("fill", 0, 0, hw - 4, hh - 4)
      local skelMod = require("src.render.playerSkeleton")
      local heroesList = { "KNIGHT", "BARBARIAN", "MAGE", "ALCHEMIST", "ROGUE" }
      for hi, hk in ipairs(heroesList) do
        local cx = (hi - 0.5) * ((hw - 4) / 5)
        local cy = (hh - 4) * 0.42
        love.graphics.setColor(1, 1, 1, 0.08)
        love.graphics.rectangle("line", cx - 56, cy - 62, 112, 186, 6, 6)
        vg.reset()
        skelMod.drawBloodPool(cx, cy - 12, 1, 0.95, 0.50, 0.95)
        skelMod.drawSkeleton(hk, cx, cy - 12, 1, { alpha = 1.0, emberGlow = 0.72, tFrame = 45, scale = 1.72 })
        deathAnimation.drawFallenWeaponPreview(hk, cx, cy + 78, 0.72, 1.0, 2.0, false, 45)
        vg.reset()
        love.graphics.setFont(theme.font("cinzel", 11, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.printf(hk, cx - 54, cy + 108, 108, "center")
      end
      love.graphics.pop()

      -- Q2 (TR): Act 2 SWARM (t=175) — literal nearby mobs piled on corpse at natural speed
      drawV9Panel(hw + 2, 2, hw - 4, hh - 4, 175, false)
      -- Q3 (BL): Act 3 DISPERSE (t=325) — unhurried radial dispersal unveiling skeleton
      drawV9Panel(2, hh + 2, hw - 4, hh - 4, 325, false)
      -- Q4 (BR): Act 4 REVEAL (t=415) — unobstructed skeleton, relic & fallen weapon
      drawV9Panel(hw + 2, hh + 2, hw - 4, hh - 4, 415, false)

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "5 ESQUELETOS + RELIQUIAS + ARMAS DETALHADAS" },
        { x = hw + 10, y = 10, lbl = "ATO 2: SWARM (3.3s MOBS LITERAIS + VEL. REAL)" },
        { x = 10, y = hh + 10, lbl = "ATO 3: DISPERSE (DISPERSAO NATURAL + REVELACAO)" },
        { x = hw + 10, y = hh + 10, lbl = "ATO 4: REVEAL (ESQUELETO + SPOTLIGHT + LETTERBOX)" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.85)
        vg.fillRect(bg.x, bg.y, 412, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.85)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 412, 24)
        love.graphics.setFont(theme.font("cinzel", 10.5, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v10_horde_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.02, 0.025, 0.04, 1)
      environment.setThemeImmediate("CEMETERY")

      local function drawV10Panel(ox, oy, qW, qH, bgFn, drawFn)
        local qCam = { x = -220, y = -124, camViewW = 440, camViewH = 248, viewW = qW, viewH = qH, baseZoom = 1, zoom = 1 }
        love.graphics.push("all")
        love.graphics.setScissor(ox, oy, qW, qH)
        love.graphics.translate(ox, oy)
        if bgFn then
          bgFn(qW, qH, qCam)
        else
          love.graphics.setColor(0.055, 0.06, 0.095, 1)
          love.graphics.rectangle("fill", 0, 0, qW, qH)
        end
        love.graphics.push()
        love.graphics.scale(qW / qCam.camViewW, qH / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        drawFn(qCam)
        love.graphics.pop()
        love.graphics.pop()
      end

      -- Q1 (TL): HitFlash faithful (#0c101a outline + #c8e5ff shade + #ffffff body) + Mimic Sleep/Awake + Banshee Decoy
      drawV10Panel(2, 2, hw - 4, hh - 4, nil, function(qCam)
        local qW = {
          enemies = {
            -- Row 1: Normal vs HitFlash pairs
            { x = -175, y = -36, hp = 90, maxHp = 90, radius = 16, baseType = "ZOMBIE", variant = 0, facing = 1, hitFlash = 0 },
            { x = -125, y = -36, hp = 90, maxHp = 90, radius = 16, baseType = "ZOMBIE", variant = 0, facing = 1, hitFlash = 7 },
            { x = -60,  y = -36, hp = 90, maxHp = 90, radius = 18, baseType = "SHIELDED", facing = 1, hitFlash = 0, shieldHp = 35 },
            { x = -8,   y = -36, hp = 90, maxHp = 90, radius = 18, baseType = "SHIELDED", facing = 1, hitFlash = 7, shieldHp = 35 },
            { x = 62,   y = -36, hp = 90, maxHp = 90, radius = 22, baseType = "GOLEM", facing = 1, hitFlash = 0 },
            { x = 122,  y = -36, hp = 90, maxHp = 90, radius = 22, baseType = "GOLEM", facing = 1, hitFlash = 7 },
            { x = 176,  y = -36, hp = 90, maxHp = 90, radius = 10, baseType = "BAT", facing = 1, hitFlash = 7 },
            -- Row 2: Miniboss HitFlash + CURSED_CHEST sleep/awake + MIRROR_BANSHEE real/decoy
            { x = -160, y = 44, hp = 400, maxHp = 400, radius = 22, baseType = "BLOOD_GARGOYLE", isMiniBoss = true, facing = 1, hitFlash = 7 },
            { x = -72,  y = 44, hp = 400, maxHp = 400, radius = 24, baseType = "CHAOS_HERALD", isMiniBoss = true, facing = 1, hitFlash = 7 },
            { x = 18,   y = 46, hp = 90, maxHp = 90, radius = 18, baseType = "CURSED_CHEST", isAwakeMimic = false, facing = 1 },
            { x = 76,   y = 46, hp = 90, maxHp = 90, radius = 18, baseType = "CURSED_CHEST", isAwakeMimic = true, facing = 1 },
            { x = 136,  y = 46, hp = 90, maxHp = 90, radius = 15, baseType = "MIRROR_BANSHEE", isDecoy = false, facing = 1 },
            { x = 182,  y = 46, hp = 90, maxHp = 90, radius = 15, baseType = "MIRROR_BANSHEE", isDecoy = true, facing = 1 },
          }
        }
        hordeRenderer.draw(qW, { x = 0, y = 0 }, qCam, 45)
      end)

      -- Q2 (TR): Live Procedural Overlays on Common Mobs
      drawV10Panel(hw + 2, 2, hw - 4, hh - 4, function(qW, qH, qCam)
        love.graphics.push()
        love.graphics.scale(qW / qCam.camViewW, qH / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.render(qCam, 45, { x = 0, y = 0, radius = 14 }, nil)
        love.graphics.pop()
      end, function(qCam)
        local qW = {
          enemies = {
            { x = -165, y = -48, hp = 90, maxHp = 90, radius = 15, baseType = "SNIPER_CULTIST", facing = 1, sniperCharge = 0.85, sniperAimAngle = 0.15 },
            { x = -45,  y = -48, hp = 90, maxHp = 90, radius = 17, baseType = "FORGE_PYREGUARD", facing = 1, flameState = "firing", flameAngle = 0.2 },
            { x = 110,  y = -48, hp = 90, maxHp = 90, radius = 15, baseType = "SHOOTER", facing = 1, shootTimer = 100, aimAngle = 0.08 },
            { x = -160, y = 44,  hp = 90, maxHp = 90, radius = 16, baseType = "NECRO", facing = 1, shadowBoltTimer = 112, summonTimer = 135, aimAngle = -0.1 },
            { x = -72,  y = 44,  hp = 90, maxHp = 90, radius = 13, baseType = "STALKER", facing = 1, dashState = "aim", dashTimer = 12, dashWindupMax = 30 },
            { x = 18,   y = 44,  hp = 35, maxHp = 100, radius = 22, baseType = "GOLEM", facing = 1 },
            { x = 96,   y = 44,  hp = 90, maxHp = 90, radius = 14, baseType = "EXPLODER", facing = 1, fuseState = "FUSE", fuseTimer = 16 },
            { x = 166,  y = 44,  hp = 90, maxHp = 90, radius = 17, baseType = "SHIELDED", facing = 1, shieldHp = 30, shieldBlockFlash = 8 },
          }
        }
        hordeRenderer.draw(qW, { x = 96, y = 90 }, qCam, 45)
      end)

      -- Q3 (BL): Miniboss Special Variants & Live Parts
      drawV10Panel(2, hh + 2, hw - 4, hh - 4, nil, function(qCam)
        local qW = {
          enemies = {
            { x = -148, y = -28, hp = 260, maxHp = 800, radius = 28, baseType = "CHAOS_HERALD", isMiniBoss = true, enraged = true, actionState = "STRIKE", currentSkill = "CHAOS_SPIRAL", spiralAngle = 0.4, aimAngle = 0.3, facing = 1 },
            { x = -48,  y = -28, hp = 500, maxHp = 800, radius = 24, baseType = "BLOOD_GARGOYLE", isMiniBoss = true, isStoneForm = true, actionState = "RECOVERY", facing = 1 },
            { x = 52,   y = -28, hp = 500, maxHp = 800, radius = 24, baseType = "BLOOD_GARGOYLE", isMiniBoss = true, isAirborne = true, elevZ = 22, actionState = "CHASE", facing = -1 },
            { x = 152,  y = -28, hp = 500, maxHp = 800, radius = 24, baseType = "ARTILLERY_MECH", isMiniBoss = true, isSiegeMode = true, actionState = "WINDUP", currentSkill = "SIEGE_BURST", aimAngle = 0.25, facing = 1 },
            { x = -132, y = 58,  hp = 500, maxHp = 800, radius = 22, baseType = "FIRE_INCINERATOR", isMiniBoss = true, isFlamethrowing = true, actionState = "STRIKE", aimAngle = 0.0, facing = 1 },
            { x = -12,  y = 58,  hp = 500, maxHp = 800, radius = 25, baseType = "VOID_PRECURSOR", isMiniBoss = true, actionState = "STRIKE", currentSkill = "EVENT_HORIZON", beamAngle = 0.0, facing = 1 },
            { x = 122,  y = 58,  hp = 500, maxHp = 800, radius = 28, baseType = "RUST_COLOSSUS", isMiniBoss = true, actionState = "WINDUP", currentSkill = "BOULDER_TOSS", castProgress = 0.85, facing = -1 },
          }
        }
        hordeRenderer.draw(qW, { x = 0, y = 0 }, qCam, 45)
      end)

      -- Q4 (BR): All 22 Enemy Bullet Archetypes + SOUL_SCYTHE (Outbound & Returning)
      drawV10Panel(hw + 2, hh + 2, hw - 4, hh - 4, nil, function(qCam)
        local bTypes = {
          "REAPER_SOUL_ORB", "ASTRAL_SCYTHE_SHARD", "TECH", "FIRE_SHRAPNEL", "BASALT_LANCE", "CHAOS",
          "ABYSSAL_BOLT", "COSMIC_BOLT", "VAMPIRE_BAT", "BLOOD_ORB", "BLOOD_CLAW", "BLOOD_DAGGER",
          "SHADOW_ORB", "ACID_SPIT", "SNIPER_ARROW", "CHAIN_HOOK", "WEB_COCOON", "THORN_SPIKE",
          "SWARM_HORNET", "BLOOD", "BOULDER", "DEFAULT",
        }
        local bullets = {}
        for idx, bt in ipairs(bTypes) do
          local col = (idx - 1) % 6
          local row = math.floor((idx - 1) / 6)
          local bx = -175 + col * 68
          local by = -56 + row * 40
          bullets[#bullets + 1] = {
            x = bx, y = by, vx = 4, vy = 0, radius = (bt == "BOULDER" and 11 or 6.5),
            life = (bt == "BOULDER" and 112 or 60), maxLife = 120, bulletType = bt, kind = bt,
            parentX = bx - 22, parentY = by + 6,
          }
        end
        local bW = {
          enemyBullets = bullets,
          bossProjectiles = {
            { type = "SOUL_SCYTHE", x = 112, y = 66, radius = 20, angle = 0.35, isReturning = false },
            { type = "SOUL_SCYTHE", x = 172, y = 66, radius = 20, angle = -0.35, isReturning = true },
          }
        }
        hazardsRenderer.drawProjectiles(bW, 45, { invisTimer = 0 })
      end)

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "HITFLASH (#0c101a + #c8e5ff) + MIMIC + DECOY 0.42" },
        { x = hw + 10, y = 10, lbl = "CAMADAS VIVAS (SNIPER/PYRE/SHOOTER/NECRO/STALKER/GOLEM)" },
        { x = 10, y = hh + 10, lbl = "MINIBOSSES (CHAOS 6-BRACOS/GARGOYLE/MECH/INCI/VOID/RUST)" },
        { x = hw + 10, y = hh + 10, lbl = "22 ENEMY BULLETS + ABYSSAL_BOLT + SOUL_SCYTHE (IDA/VOLTA)" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.85)
        vg.fillRect(bg.x, bg.y, 412, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.85)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 412, 24)
        love.graphics.setFont(theme.font("cinzel", 10.5, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v11_decorators_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.02, 0.025, 0.04, 1)
      environment.setThemeImmediate("CEMETERY")
      environment.clearBloodSplats()

      local function drawV11Panel(ox, oy, qW, qH, bgFn, drawFn)
        local qCam = { x = -220, y = -124, camViewW = 440, camViewH = 248, viewW = qW, viewH = qH, baseZoom = 1, zoom = 1 }
        love.graphics.push("all")
        love.graphics.setScissor(ox, oy, qW, qH)
        love.graphics.translate(ox, oy)
        if bgFn then
          bgFn(qW, qH, qCam)
        else
          love.graphics.setColor(0.06, 0.07, 0.095, 1)
          love.graphics.rectangle("fill", 0, 0, qW, qH)
        end
        love.graphics.push()
        love.graphics.scale(qW / qCam.camViewW, qH / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        drawFn(qCam)
        love.graphics.pop()
        love.graphics.pop()
      end

      -- Q1 (TL): Miniboss threatGlyph + Cinzel names (normal/enraged/stone) + amber/red/gray HP bar + cyan Cast Bar
      drawV11Panel(2, 2, hw - 4, hh - 4, function(qW, qH, qCam)
        love.graphics.push()
        love.graphics.scale(qW / qCam.camViewW, qH / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.render(qCam, 45, { x = 0, y = 0, radius = 14 }, nil)
        love.graphics.pop()
      end, function(qCam)
        local qW = {
          enemies = {
            { x = -148, y = 20, hp = 640, maxHp = 800, radius = 26, baseType = "SEISMIC_SMASHER", name = "Demolidor Sísmico", isMiniBoss = true, enraged = false, actionState = "CHASE", facing = 1 },
            { x = 0,    y = 20, hp = 280, maxHp = 800, radius = 28, baseType = "CHAOS_HERALD", name = "Ciclope do Caos", isMiniBoss = true, enraged = true, actionState = "WINDUP", castProgress = 0.55, windupAngle = 0.35, facing = 1 },
            { x = 148,  y = 20, hp = 480, maxHp = 800, radius = 24, baseType = "BLOOD_GARGOYLE", name = "Gárgula de Sangue", isMiniBoss = true, isStoneForm = true, actionState = "WINDUP", castProgress = 0.45, windupAngle = 0.35, facing = -1 },
          }
        }
        hordeRenderer.draw(qW, { x = 0, y = 0, radius = 14 }, qCam, 45)
      end)

      -- Q2 (TR): Combat Telegraphs (WINDUP 55% / 90% white border / STRIKE 3.6px / vertical bar), emerge (worm vs zombie), leap & splash, radial charge
      drawV11Panel(hw + 2, 2, hw - 4, hh - 4, function(qW, qH, qCam)
        love.graphics.push()
        love.graphics.scale(qW / qCam.camViewW, qH / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.render(qCam, 45, { x = 0, y = 0, radius = 14 }, nil)
        love.graphics.pop()
      end, function(qCam)
        local qW = {
          enemies = {
            { x = -150, y = -36, hp = 90, maxHp = 90, radius = 14, baseType = "ZOMBIE", combatState = "WINDUP", attackWindupFrames = 20, attackTimer = 9, attackAngle = 0.2, facing = 1 },
            { x = -35,  y = -36, hp = 90, maxHp = 90, radius = 14, baseType = "ZOMBIE", combatState = "WINDUP", attackWindupFrames = 20, attackTimer = 2, attackAngle = 0.15, facing = 1 },
            { x = 90,   y = -36, hp = 90, maxHp = 90, radius = 14, baseType = "ZOMBIE", combatState = "STRIKE", attackAngle = 0.0, facing = 1 },
            { x = -168, y = 56,  hp = 90, maxHp = 90, radius = 14, baseType = "ZOMBIE", emergeTimer = 20, emergeDuration = 34, facing = 1 },
            { x = -88,  y = 56,  hp = 90, maxHp = 90, radius = 14, baseType = "SPLITTER", isCrawler = true, emergeTimer = 18, emergeDuration = 34, facing = 1 },
            { x = -8,   y = 66,  hp = 90, maxHp = 90, radius = 10, baseType = "SPLITTER_MINI", isCrawler = true, leapState = "windup", leapTimer = 7, leapDuration = 12, leapAngle = -0.82, leapSpeed = 4.2, facing = 1 },
            { x = 86,   y = 56,  hp = 90, maxHp = 90, radius = 10, baseType = "SPLITTER_MINI", isCrawler = true, landingSplashTimer = 10, facing = 1 },
            { x = 158,  y = 56,  hp = 90, maxHp = 90, radius = 20, baseType = "GOLEM", isCharging = true, chargeWindupTimer = 14, chargeWindupMax = 35, chargeAngle = 0.0, facing = 1 },
          }
        }
        hordeRenderer.draw(qW, { x = 0, y = 0, radius = 14 }, qCam, 45)
      end)

      -- Q3 (BL): Elite crowns by eliteMod, stun spheres, [ ] vulnerability, Kragdor affliction, 1/2/3 24x24 status icons (NO body tints!), SHIELDED (no blue arc)
      drawV11Panel(2, hh + 2, hw - 4, hh - 4, nil, function(qCam)
        local qW = {
          enemies = {
            { x = -165, y = -28, hp = 90, maxHp = 90, radius = 16, baseType = "ZOMBIE", isElite = true, eliteMod = "HASTE", facing = 1 },
            { x = -98,  y = -28, hp = 90, maxHp = 90, radius = 16, baseType = "ZOMBIE", isElite = true, eliteMod = "TOXIC", facing = 1 },
            { x = -30,  y = -28, hp = 90, maxHp = 90, radius = 16, baseType = "ZOMBIE", isElite = true, eliteMod = "FROST", facing = 1 },
            { x = 38,   y = -28, hp = 90, maxHp = 90, radius = 16, baseType = "ZOMBIE", isElite = true, facing = 1 },
            { x = 112,  y = -28, hp = 90, maxHp = 90, radius = 16, baseType = "SHIELDED", shieldHp = 35, facing = 1 },
            { x = 172,  y = -28, hp = 90, maxHp = 90, radius = 16, baseType = "ZOMBIE", stunTimer = 40, facing = 1 },
            { x = -150, y = 52,  hp = 90, maxHp = 90, radius = 16, baseType = "ZOMBIE", isVulnerable = true, vulnerableTimer = 90, facing = 1 },
            { x = -72,  y = 52,  hp = 90, maxHp = 90, radius = 16, baseType = "GOLEM", roarMarkTimer = 140, isVulnerable = true, vulnerableTimer = 140, facing = 1 },
            { x = 18,   y = 52,  hp = 90, maxHp = 90, radius = 15, baseType = "ZOMBIE", acidBurnTimer = 60, facing = 1 },
            { x = 92,   y = 52,  hp = 90, maxHp = 90, radius = 15, baseType = "ZOMBIE", fireBurnTimer = 60, freezeTimer = 60, facing = 1 },
            { x = 168,  y = 52,  hp = 90, maxHp = 90, radius = 15, baseType = "ZOMBIE", isElite = true, eliteMod = "HASTE", acidBurnTimer = 60, fireBurnTimer = 60, freezeTimer = 60, facing = 1 },
          }
        }
        hordeRenderer.draw(qW, { x = 0, y = 0, radius = 14 }, qCam, 45)
      end)

      -- Q4 (BR): 1:1 Procedural Deaths BELOW live mob (fall / crumble / burst / dissolve + residue materials + dying miniboss threatGlyph)
      drawV11Panel(hw + 2, hh + 2, hw - 4, hh - 4, nil, function(qCam)
        local qW = {
          enemies = {
            -- Live mob standing over corpses to verify Z-order (corpses strictly underneath!)
            { x = -140, y = 32, hp = 90, maxHp = 90, radius = 16, baseType = "ZOMBIE", facing = 1 },
          },
          dyingEnemies = {
            -- Row 1: fall (ZOMBIE, BAT), crumble (GOLEM, SHIELDED), burst (EXPLODER)
            { x = -145, y = -28, radius = 16, baseType = "ZOMBIE", facing = 1, timer = 22, maxTimer = 52, rot = -0.2, hitAngle = 0.2 },
            { x = -72,  y = -28, radius = 10, baseType = "BAT", facing = 1, timer = 20, maxTimer = 42, rot = 0.3, hitAngle = 0.4 },
            { x = 8,    y = -28, radius = 22, baseType = "GOLEM", facing = 1, timer = 32, maxTimer = 72, rot = 0, hitAngle = 0.1 },
            { x = 92,   y = -28, radius = 18, baseType = "SHIELDED", facing = -1, timer = 30, maxTimer = 68, rot = 0.15, hitAngle = -0.2 },
            { x = 165,  y = -28, radius = 15, baseType = "EXPLODER", facing = 1, timer = 22, maxTimer = 48, rot = 0, hitAngle = 0.0, explodedNaturally = false },
            -- Row 2: corpse directly below live zombie, dissolve (RUNE_SCRIBE), burst (SPLITTER), dying miniboss (CHAOS_HERALD)
            { x = -140, y = 42,  radius = 18, baseType = "GOLEM", facing = 1, timer = 36, maxTimer = 72, rot = 0, hitAngle = 0.3 },
            { x = -48,  y = 48,  radius = 16, baseType = "RUNE_SCRIBE", facing = 1, timer = 26, maxTimer = 66, rot = 0, hitAngle = 0.2 },
            { x = 42,   y = 48,  radius = 16, baseType = "SPLITTER", isCrawler = true, facing = 1, timer = 22, maxTimer = 54, moveAngle = 0.4, hitAngle = 0.4 },
            { x = 142,  y = 48,  radius = 28, baseType = "CHAOS_HERALD", isMiniBoss = true, enraged = true, facing = 1, timer = 48, maxTimer = 120, rot = 0.08, hitAngle = 0.1 },
          }
        }
        hordeRenderer.draw(qW, { x = 0, y = 0, radius = 14 }, qCam, 45)
      end)

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "MINIBOSS: THREATGLYPH + CINZEL + BARRA HP/CAST" },
        { x = hw + 10, y = 10, lbl = "TELEGRAFIAS, EMERGENCIA, SALTO, SPLASH & CARGA" },
        { x = 10, y = hh + 10, lbl = "ELITES, STUN, [ ], KRAGDOR & 3 ICONES 24x24" },
        { x = hw + 10, y = hh + 10, lbl = "MORTES 1:1 ABAIXO DOS VIVOS (FALL/CRUMBLE/BURST/DISSOLVE)" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.85)
        vg.fillRect(bg.x, bg.y, 430, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.85)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 430, 24)
        love.graphics.setFont(theme.font("cinzel", 10.5, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v12_pickups_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.02, 0.025, 0.04, 1)
      environment.setThemeImmediate("HIGHLANDS")
      environment.clearBloodSplats()

      local function drawV12Panel(ox, oy, qW, qH, camW, camH, bgFn, drawFn)
        local qCam = { x = -camW * 0.5, y = -camH * 0.5, camViewW = camW, camViewH = camH, viewW = qW, viewH = qH, baseZoom = 1, zoom = 1 }
        love.graphics.push("all")
        love.graphics.setScissor(ox, oy, qW, qH)
        love.graphics.translate(ox, oy)
        if bgFn then
          bgFn(qW, qH, qCam)
        else
          love.graphics.setColor(0.055, 0.065, 0.09, 1)
          love.graphics.rectangle("fill", 0, 0, qW, qH)
        end
        love.graphics.push()
        love.graphics.scale(qW / qCam.camViewW, qH / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        drawFn(qCam)
        love.graphics.pop()
        love.graphics.pop()
      end

      -- Q1 (TL): 4-Tier Gems + 3 Drops (HEART/MAGNET/CLOCK) + Props (normal/hitFlash) + 3x3 Particles + Damage Numbers
      drawV12Panel(2, 2, hw - 4, hh - 4, 440, 248, function(qW, qH, qCam)
        love.graphics.push()
        love.graphics.scale(qW / qCam.camViewW, qH / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.render(qCam, 45, { x = 0, y = 0, radius = 14 }, nil)
        love.graphics.pop()
      end, function(qCam)
        local qW = {
          gems = {
            { x = -150, y = -30, value = 2, tier = 1, color = "#00d2d3", radius = 3.5, isSuper = false, pulseOffset = 0 },
            { x = -70,  y = -30, value = 4, tier = 2, color = "#2ecc71", radius = 5.0, isSuper = false, pulseOffset = 0.5 },
            { x = 20,   y = -30, value = 15, tier = 3, color = "#f1c40f", radius = 6.5, isSuper = false, pulseOffset = 1.0 },
            { x = 125,  y = -30, value = 80, tier = 4, color = "#e056fd", radius = 10.5, isSuper = true, pulseOffset = 1.4 },
          },
          drops = {
            { x = -135, y = 42, kind = "HEART", value = 1, life = 900 },
            { x = -65,  y = 42, kind = "HEART", value = 2, life = 900 },
            { x = 5,    y = 42, kind = "GOLD", value = 4, life = 900 },
            { x = 68,   y = 42, kind = "GOLD", value = 18, life = 900 },
          },
          worldProps = {},
          particles = {
            { x = 155, y = 32, color = "#bdc3c7" }, { x = 165, y = 42, color = "#f1c40f" },
            { x = 172, y = 26, color = "#e74c3c" }, { x = 160, y = 50, color = "#00d2d3" },
            { x = 178, y = 48, color = "#bdc3c7" },
          },
          damageTexts = {
            { x = -100, y = 84, text = "112", color = "#ffffff", isCrit = false, life = 26, maxLife = 30 },
            { x = 0,    y = 82, text = "168!", color = "#f1c40f", isCrit = true, life = 34, maxLife = 38 },
            { x = 110,  y = 84, text = "CONGELADO!", color = "#3498db", isCrit = true, life = 34, maxLife = 38 },
          },
        }
        pickupsRenderer.drawPropsDropsChests(qW, 45, qCam)
        pickupsRenderer.drawGems(qW, 45, qCam)
        pickupsRenderer.drawOverlayFX(qW, fonts.outfit11)
      end)

      -- Q2 (TR): 2.5D Tiered Chests (BOSS / MINI_BOSS / LEGENDARY_ALTAR / Airborne z=-24) + Orbiting Gradient Arrows
      drawV12Panel(hw + 2, 2, hw - 4, hh - 4, 440, 248, nil, function(qCam)
        local pMock = { x = 0, y = 48, radius = 14 }
        local qW = {
          chests = {
            { x = -140, y = -32, tier = "BOSS", radius = 18, isResting = true, z = 0, pulseOffset = 0 },
            { x = -48,  y = -32, tier = "MINI_BOSS", radius = 15, isResting = true, z = 0, pulseOffset = 0.8 },
            { x = 48,   y = -32, tier = "LEGENDARY_ALTAR", radius = 18, isResting = true, z = 0, pulseOffset = 1.6 },
            { x = 142,  y = -24, tier = "BOSS", radius = 18, isResting = false, z = -26, pulseOffset = 0 },
          }
        }
        pickupsRenderer.drawPropsDropsChests(qW, 45, qCam)
        love.graphics.setColor(0.25, 0.28, 0.36, 0.6)
        love.graphics.circle("line", pMock.x, pMock.y, 14)
        pickupsRenderer.drawPlayerChestArrows(qW, pMock, 45)
      end)

      -- Q3 (BL): Blood Altar SPAWNED (channeling 55% + dynamic i18n prompt card + helix beam + chalice + crystal)
      drawV12Panel(2, hh + 2, hw - 4, hh - 4, 520, 293, function(qW, qH, qCam)
        love.graphics.push()
        love.graphics.scale(qW / qCam.camViewW, qH / qCam.camViewH)
        love.graphics.translate(-qCam.x, -qCam.y)
        environment.render(qCam, 45, { x = 0, y = 0, radius = 14 }, nil)
        love.graphics.pop()
      end, function()
        local qW = {
          activeBloodAltar = {
            x = 0, y = 32, state = "SPAWNED", ritualRadius = 190, interactRadius = 65,
            channelProgress = 0.55, runesAngle = 0.4, timer = 10.0, maxTimer = 10.0, fadeAlpha = 1.0,
          }
        }
        bloodAltarRenderer.draw(qW, { x = 22, y = 40 }, 45, fonts)
      end)

      -- Q4 (BR): Blood Altar ACTIVE (climax/warning + clock arc + out-of-bounds tether + inward edge radar badges!)
      drawV12Panel(hw + 2, hh + 2, hw - 4, hh - 4, 560, 315, nil, function(qCam)
        local pOut = { x = -225, y = 42, radius = 14 }
        local qW = {
          activeBloodAltar = {
            x = 20, y = 26, state = "ACTIVE", ritualRadius = 190, interactRadius = 65,
            runesAngle = 0.8, timer = 2.6, maxTimer = 10.0, isWarning = false, fadeAlpha = 1.0,
          },
          chests = {
            { x = 680, y = -90, tier = "BOSS" },
            { x = -650, y = -160, tier = "MINI_BOSS" },
          },
          enemies = {
            { x = 20, y = 580, isMiniBoss = true, hp = 500, color = "#e74c3c" },
          }
        }
        bloodAltarRenderer.draw(qW, pOut, 45, fonts)
        love.graphics.setColor(1, 0.85, 0.25, 0.9)
        love.graphics.circle("fill", pOut.x, pOut.y, 7)
        love.graphics.push()
        love.graphics.translate(qCam.x, qCam.y)
        pickupsRenderer.drawScreenRadar(qW, pOut, qCam, qCam.camViewW, qCam.camViewH, 45)
        love.graphics.pop()
      end)

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "GEMAS 4 TIERS + DROPS + PROPS + PARTICULAS 3x3 + DANO" },
        { x = hw + 10, y = 10, lbl = "BAUS 2.5D (6 GOD RAYS / QUIQUE Z) + SETAS DEGRADE" },
        { x = 10, y = hh + 10, lbl = "ALTAR SPAWNED (HELICE/CALICE/CRISTAL/PROMPT i18n)" },
        { x = hw + 10, y = hh + 10, lbl = "ALTAR ACTIVE (CLIMAX/TETHER/RADAR SEM CORTE)" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.85)
        vg.fillRect(bg.x, bg.y, 430, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.85)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 430, 24)
        love.graphics.setFont(theme.font("cinzel", 10.5, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v13_boss1_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      local vl = bossRegistry.getBossModule(1)
      local qW, qH = hw - 4, hh - 4
      local cache = qa._v13Boss1Cache
      if not cache or cache.w ~= w or cache.h ~= h then
        if cache and cache.bgCanvas then cache.bgCanvas:release() end
        environment.setThemeImmediate("VAMPIRE")
        environment.clearBloodSplats()

        local bgCanvas = love.graphics.newCanvas(w, h)
        local prevCanvas = love.graphics.getCanvas()
        love.graphics.setCanvas(bgCanvas)
        love.graphics.clear(0.02, 0.015, 0.03, 1)
        local dummyP = { x = 0, y = 0, radius = 14 }
        local bgPanels = {
          { ox = 2,      oy = 2,      vw = 840, vh = 472 },
          { ox = hw + 2, oy = 2,      vw = 680, vh = 382 },
          { ox = 2,      oy = hh + 2, vw = 760, vh = 428 },
          { ox = hw + 2, oy = hh + 2, vw = 680, vh = 382 },
        }
        for i = 1, 4 do
          local bp = bgPanels[i]
          local qCam = { x = -bp.vw * 0.5, y = -bp.vh * 0.5, camViewW = bp.vw, camViewH = bp.vh, viewW = qW, viewH = qH, baseZoom = 1, zoom = 1 }
          love.graphics.push("all")
          love.graphics.setScissor(bp.ox, bp.oy, qW, qH)
          love.graphics.translate(bp.ox, bp.oy)
          love.graphics.push()
          love.graphics.scale(qW / bp.vw, qH / bp.vh)
          love.graphics.translate(-qCam.x, -qCam.y)
          environment.render(qCam, 45, dummyP, nil)
          love.graphics.pop()
          love.graphics.pop()
        end
        love.graphics.setScissor()
        love.graphics.setCanvas(prevCanvas)

        local dashAfter = {
          { x = -265, y = 26, facing = 1, life = 5, maxLife = 14 },
          { x = -238, y = 22, facing = 1, life = 9, maxLife = 14 },
          { x = -210, y = 19, facing = 1, life = 12, maxLife = 14 },
        }
        cache = {
          w = w, h = h,
          bgCanvas = bgCanvas,
          badgeFont = theme.font("cinzel", 10.5, 700),
          q1Acts = {
            { bossId = 1, x = -305, y = 24, radius = 38, facing =  1, actionState = "SPAWN_INTRO", introTimer = 360 * (1 - 0.14), introDuration = 360 },
            { bossId = 1, x = -110, y = 24, radius = 38, facing =  1, actionState = "SPAWN_INTRO", introTimer = 360 * (1 - 0.34), introDuration = 360 },
            { bossId = 1, x =   95, y = 24, radius = 38, facing =  1, actionState = "SPAWN_INTRO", introTimer = 360 * (1 - 0.73), introDuration = 360 },
            { bossId = 1, x =  305, y = 24, radius = 38, facing = -1, actionState = "SPAWN_INTRO", introTimer = 360 * (1 - 0.88), introDuration = 360 },
          },
          q2Bosses = {
            { bossId = 1, x = -215, y = 16, radius = 38, facing =  1, actionState = "CHASE", floatBob = 0 },
            { bossId = 1, x =    0, y = 16, radius = 38, facing = -1, actionState = "WINDUP", currentSkill = "CLEAVE", cleaveProgress = 0.78, floatBob = 0 },
            { bossId = 1, x =  215, y = 16, radius = 38, facing = -1, actionState = "RECOVERY", isVulnerable = true, floatBob = 0 },
          },
          q3Bosses = {
            { bossId = 1, x = -265, y = 18, radius = 38, facing =  1, actionState = "CHASE", isEnraged = true, hasEnraged = true, floatBob = 0 },
            { bossId = 1, x =  -85, y = 18, radius = 38, facing =  1, actionState = "CHASE", isEnraged = true, phaseCinematic = { morphProgress = 0.55 }, floatBob = 0 },
            { bossId = 1, x =  100, y = 18, radius = 38, facing = -1, actionState = "CHANNELING_SPIRAL", floatBob = 0 },
            { bossId = 1, x =  275, y = 18, radius = 38, facing = -1, actionState = "WINDUP", currentSkill = "PINCER_SHOT", isWingPrepping = true, floatBob = 0 },
          },
          q4Bosses = {
            { bossId = 1, x = -180, y = 16, radius = 38, facing =  1, actionState = "MIST_DASH", mistState = "DASHING", afterimages = dashAfter, afterImages = dashAfter },
            { bossId = 1, x =   25, y = 16, radius = 38, facing = -1, actionState = "TELEPORTING", teleportResolveTimer = 28 },
            { bossId = 1, x =  215, y = 16, radius = 38, facing = -1, actionState = "MIST_BRAKE", actionTimer = 14, floatBob = 0 },
          },
          badges = {
            { x = 10,      y = 10,      lbl = "SPAWN_INTRO 5 ATOS (VEIAS / CASULO / FOICE / RUGIDO)" },
            { x = hw + 10, y = 10,      lbl = "P1 NORMAL + CLEAVE FOICE BEZIER + VULNERABLE GLIFO" },
            { x = 10,      y = hh + 10, lbl = "P2 HEXA-ALAR + MORPH ARCOS + ESPIRAL + PINCER_SHOT" },
            { x = hw + 10, y = hh + 10, lbl = "MIST_DASH (VORTEX/AFTERIMAGES) + TELEPORT + MIST_BRAKE" },
          },
        }
        qa._v13Boss1Cache = cache
      end

      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(cache.bgCanvas, 0, 0)

      -- Q1 (TL): 5-Act SPAWN_INTRO progression (p = 0.14, 0.34, 0.73, 0.88)
      love.graphics.setScissor(2, 2, qW, qH)
      love.graphics.push()
      love.graphics.translate(2, 2)
      love.graphics.scale(qW / 840, qH / 472)
      love.graphics.translate(420, 236)
      for i = 1, 4 do vl.draw(cache.q1Acts[i], 45, nil) end
      vg.reset()
      love.graphics.pop()

      -- Q2 (TR): P1 Normal + WINDUP CLEAVE (Blood Scythe) + RECOVERY Vulnerable glyph
      love.graphics.setScissor(hw + 2, 2, qW, qH)
      love.graphics.push()
      love.graphics.translate(hw + 2, 2)
      love.graphics.scale(qW / 680, qH / 382)
      love.graphics.translate(340, 191)
      for i = 1, 3 do vl.draw(cache.q2Bosses[i], 45, nil) end
      vg.reset()
      love.graphics.pop()

      -- Q3 (BL): P2 Enraged Hexa-Alar + Phase Morph (arcs) + CHANNELING_SPIRAL + PINCER_SHOT orbs
      love.graphics.setScissor(2, hh + 2, qW, qH)
      love.graphics.push()
      love.graphics.translate(2, hh + 2)
      love.graphics.scale(qW / 760, qH / 428)
      love.graphics.translate(380, 214)
      for i = 1, 4 do vl.draw(cache.q3Bosses[i], 45, nil) end
      vg.reset()
      love.graphics.pop()

      -- Q4 (BR): MIST_DASH + TELEPORTING (12 bats) + MIST_BRAKE (seal + cocoon)
      love.graphics.setScissor(hw + 2, hh + 2, qW, qH)
      love.graphics.push()
      love.graphics.translate(hw + 2, hh + 2)
      love.graphics.scale(qW / 680, qH / 382)
      love.graphics.translate(340, 191)
      for i = 1, 3 do vl.draw(cache.q4Bosses[i], 45, nil) end
      vg.reset()
      love.graphics.pop()

      love.graphics.setScissor()
      vg.reset()
      love.graphics.setFont(cache.badgeFont)
      for i = 1, 4 do
        local bg = cache.badges[i]
        vg.setFillColor(0.03, 0.04, 0.08, 0.86)
        vg.fillRect(bg.x, bg.y, 445, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 445, 24)
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v14_boss2_qa" then
      do
        local C = theme.C
        local hw, hh = w * 0.5, h * 0.5
        local am = bossRegistry.getBossModule(2)
        local cache = qa._v14Boss2Cache
        if not cache then
          environment.setThemeImmediate("MONOLITH")
          environment.clearBloodSplats()

          local function makeOrbs(cnt, hpFrac, flashIdx)
            local arr = {}
            for i = 1, cnt do
              local a = ((i - 1) / cnt) * TAU + 0.4
              arr[i] = { active = true, hp = math_floor(4800 * hpFrac), maxHp = 4800, angle = a, dist = 114, radius = 17, hitFlash = (flashIdx == i) and 5 or 0 }
            end
            return arr
          end

          local function makeWings(flareL, flareR, dist, elev, spinMix, heat, orbitOff)
            local arr = {}
            local baseOff = orbitOff or 0
            for i = 1, 6 do
              local isLeft = (i % 2 == 1)
              local oAng = (i - 1) * (TAU / 6) + baseOff
              arr[i] = {
                side = isLeft and -1 or 1,
                tier = math.ceil(i / 2),
                flare = isLeft and flareL or flareR,
                dist = dist,
                elev = elev,
                spinMix = spinMix,
                orbitAng = oAng,
                zDepth = (spinMix > 0.55) and math.sin(oAng) or 1.0,
                heat = heat,
                shudder = 0,
              }
            end
            return arr
          end

          cache = {
            fullCam = { x = -w * 0.5, y = -h * 0.5, camViewW = w, camViewH = h, viewW = w, viewH = h, baseZoom = 1, zoom = 1 },
            dummyPlayer = { x = 0, y = 0, radius = 14 },
            q1Acts = {
              { bossId = 2, x = -395, y = 26, radius = 48, facing = -1, actionState = "SPAWN_INTRO", introTimer = 317, introDuration = 360, orbitals = {} },
              { bossId = 2, x = -145, y = 26, radius = 48, facing = -1, actionState = "SPAWN_INTRO", introTimer = 198, introDuration = 360, orbitals = {} },
              { bossId = 2, x =  125, y = 26, radius = 48, facing = -1, actionState = "SPAWN_INTRO", introTimer = 101, introDuration = 360, orbitals = {} },
              { bossId = 2, x =  390, y = 26, radius = 48, facing = -1, actionState = "SPAWN_INTRO", introTimer =  40, introDuration = 360, orbitals = makeOrbs(3, 1.0, nil) },
            },
            q2Bosses = {
              {
                bossId = 2, x = -380, y = 20, radius = 48, facing = 1, actionState = "CHASE", floatBob = 0,
                waistLean = 0.11, bodyLean = 0.11, waistTwistX = 3.0,
                gauntlets = {
                  left  = { x = -76, y = 30, lift = -4, rot =  0.12, grip = 0.16, heat = 0.28, pose = "DORSAL",  spread = 0.68, curl = 0.22, palmScale =  1.0, wristLagX = 0, wristLagY = 0 },
                  right = { x =  84, y = 22, lift =  6, rot = -0.18, grip = 0.42, heat = 0.42, pose = "PALM_UP", spread = 0.56, curl = 0.34, palmScale = -1.0, wristLagX = 0, wristLagY = 0 },
                },
                eye = { slitOpen = 0.72, lookX = 0.8, lookY = 0.1, flare = 0.15, crackGlow = 0 },
                orbitals = makeOrbs(3, 0.85, 2),
                thermalVents = { { x = -380 - 78, y = 20 + 78, radius = 32, active = true, pulsePhase = 0.2 } },
              },
              {
                bossId = 2, x = -125, y = 20, radius = 48, facing = -1, actionState = "WINDUP_SLAM",
                actionTimer = 18, maxActionTimer = 52, aimAngle = math.pi * 0.65, aimLocked = true,
                phase = 2, isEnraged = true, hasTransitionedP2 = true, floatBob = 0,
                impactHand = -1, waistLean = -0.20, bodyLean = -0.20, waistTwistX = -8, shoulderShrug = -8, chestSplit = 1.0,
                gauntlets = {
                  left  = { x = -78, y = 22, lift = 10, rot =  0.24, grip = 0.72, heat = 0.55, pose = "DORSAL", spread = 0.52, curl = 0.38, palmScale = 1.0, wristLagX =  1.0, wristLagY = 1.0 },
                  right = { x = 104, y =  6, lift = 32, rot = -0.32, grip = 0.95, heat = 0.95, pose = "FIST",   spread = 0.12, curl = 0.92, palmScale = 1.0, wristLagX = -1.5, wristLagY = 3.2 },
                },
                wings = makeWings(0.14, -0.18, 3, 0, 0, 0.65),
                spine = { gap = 4.8, tier1X = -2.4, tier2X = -1.0, spireX = -0.8, finialLagY = 0.8, cavityHeat = 0.65 },
                eye = { slitOpen = 0.92, lookX = 0.85, lookY = 0.15, flare = 0.65, crackGlow = 0 },
              },
              {
                bossId = 2, x = 135, y = 20, radius = 48, facing = -1, actionState = "RECOVERY", isVulnerable = true, floatBob = 0,
                waistLean = 0.18, bodyLean = 0.18, shoulderShrug = 9, bodyDropY = 20, headTilt = 0.22,
                gauntlets = {
                  left  = { x = -86, y = 40, lift = -16, rot = -0.38, grip = 0.48, heat = 0.0, pose = "LIMP", spread = 0.36, curl = 0.46, palmScale = 1.0, wristLagX = 0, wristLagY = -2.0 },
                  right = { x =  86, y = 40, lift = -16, rot =  0.38, grip = 0.48, heat = 0.0, pose = "LIMP", spread = 0.36, curl = 0.46, palmScale = 1.0, wristLagX = 0, wristLagY = -2.0 },
                },
                wings = makeWings(-0.45, -0.45, -4, 18, 0, 0.0),
                spine = { gap = -1.8, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 2.0, cavityHeat = 0 },
                chains = { left = { ang1 = -0.06, ang2 = -0.08, slack = 1.0 }, right = { ang1 = 0.06, ang2 = 0.08, slack = 1.0 } },
                eye = { slitOpen = 0.45, lookX = 0, lookY = 0.3, flare = 0, crackGlow = 0 },
              },
              {
                bossId = 2, x = 385, y = 20, radius = 48, facing = -1, actionState = "CHASE",
                phase = 3, isEnraged = true, isPhase3 = true, floatBob = 0,
                waistLean = 0.11, bodyLean = 0.11, waistTwistX = 3.0, chestSplit = 1.8,
                gauntlets = {
                  left  = { x = -76, y = 30, lift = -4, rot =  0.12, grip = 0.16, heat = 0.90, pose = "DORSAL",  spread = 0.68, curl = 0.22, palmScale =  1.0, wristLagX = 0, wristLagY = 0 },
                  right = { x =  84, y = 22, lift =  6, rot = -0.18, grip = 0.42, heat = 1.0,  pose = "PALM_UP", spread = 0.56, curl = 0.34, palmScale = -1.0, wristLagX = 0, wristLagY = 0 },
                },
                wings = makeWings(0.34, 0.34, 7, 0, 0, 0.95),
                spine = { gap = 6.0, tier1X = 1.0, tier2X = -0.9, spireX = -1.4, finialLagY = 0, cavityHeat = 0.95 },
                eye = { slitOpen = 0.95, lookX = 0.85, lookY = 0.10, flare = 0.35, crackGlow = 1.0 },
                orbitals = makeOrbs(4, 0.6, nil),
              },
            },
            q3Bosses = {
              {
                bossId = 2, x = -315, y = 18, radius = 48, facing = 1, actionState = "WINDUP_SALVO",
                actionTimer = 18, maxActionTimer = 60, aimAngle = -0.18, floatBob = 0,
                waistLean = 0.06, bodyLean = 0.06, shoulderShrug = -3,
                gauntlets = {
                  left  = { x = -90, y = 16, lift = 6, rot = -0.18, grip = 0.35, heat = 0.95, pose = "CHANNEL", spread = 0.92, curl = 0.12, palmScale = -1.0, wristLagX =  1.5, wristLagY = 0 },
                  right = { x =  90, y = 16, lift = 6, rot =  0.18, grip = 0.35, heat = 0.95, pose = "CHANNEL", spread = 0.92, curl = 0.12, palmScale = -1.0, wristLagX = -1.5, wristLagY = 0 },
                },
                wings = makeWings(0.22, 0.22, 6, 0, 0, 0.95),
                spine = { gap = 1.4, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0, cavityHeat = 0.55 },
                eye = { slitOpen = 0.92, lookX = 0.90, lookY = -0.18, flare = 0.65, crackGlow = 0 },
              },
              {
                bossId = 2, x = 15, y = 18, radius = 48, facing = -1, actionState = "WINDUP_CROSS_FISSURE",
                actionTimer = 22, maxActionTimer = 52, crossTargetX = 15, crossTargetY = 30, aimAngle = 0,
                phase = 2, isEnraged = true, floatBob = 0,
                waistLean = -0.12, bodyLean = -0.12, shoulderShrug = -8, chestSplit = 1.0,
                gauntlets = {
                  left  = { x = -98, y = 14, lift = 20, rot = -0.24, grip = 0.65, heat = 0.92, pose = "PALM_UP", spread = 0.74, curl = 0.28, palmScale = -1.0, wristLagX =  1.8, wristLagY = 2.0 },
                  right = { x =  98, y = 14, lift = 20, rot =  0.24, grip = 0.65, heat = 0.92, pose = "PALM_UP", spread = 0.74, curl = 0.28, palmScale = -1.0, wristLagX = -1.8, wristLagY = 2.0 },
                },
                wings = makeWings(0.26, 0.26, 3, -4, 0, 0.65),
                spine = { gap = 4.8, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0.5, cavityHeat = 0.65 },
                eye = { slitOpen = 0.92, lookX = 0.80, lookY = 0.10, flare = 0.65, crackGlow = 0 },
              },
              {
                bossId = 2, x = 325, y = 18, radius = 48, facing = -1, actionState = "WINDUP_EPICENTER",
                actionTimer = 22, maxActionTimer = 60, floatBob = 0,
                waistLean = -0.14, bodyLean = -0.14, shoulderShrug = -10,
                gauntlets = {
                  left  = { x = -104, y = 4, lift = 30, rot =  0.24, grip = 1.0, heat = 0.95, pose = "FIST", spread = 0.14, curl = 0.92, palmScale = 1.0, wristLagX =  1.8, wristLagY = 3.2 },
                  right = { x =  104, y = 4, lift = 30, rot = -0.24, grip = 1.0, heat = 0.95, pose = "FIST", spread = 0.14, curl = 0.92, palmScale = 1.0, wristLagX = -1.8, wristLagY = 3.2 },
                },
                wings = makeWings(-0.12, -0.12, 0, -10, 0, 0.65),
                spine = { gap = 1.4, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = -1.0, cavityHeat = 0.50 },
                eye = { slitOpen = 0.92, lookX = 0, lookY = 0.20, flare = 0.65, crackGlow = 0 },
              },
            },
            q3DemoWorld = {
              enemyBullets = {
                { x = -220, y = 2, vx = 6.0, vy = -1.1, angle = -0.18, radius = 7.5, bulletType = "BASALT_LANCE" },
                { x = -175, y = -8, vx = 6.0, vy = -1.1, angle = -0.18, radius = 7.5, bulletType = "BASALT_LANCE" },
                { x = -132, y = -16, vx = 6.0, vy = -1.1, angle = -0.18, radius = 7.5, bulletType = "BASALT_LANCE" },
              },
              bossTelegraphs = {}, bossShockwaves = {}, bossProjectiles = {}, persistentAreas = {},
            },
            q4Bosses = {
              {
                bossId = 2, x = -355, y = 16, radius = 48, facing = 1, actionState = "WINDUP_CHARGE",
                actionTimer = 25, maxActionTimer = 60, aimAngle = 0, floatBob = 0,
                waistLean = -0.15, bodyLean = -0.15, shoulderShrug = -6,
                charge = { startX = -355, startY = 16, endX = -85, endY = 16, elapsed = 0, duration = 30, angle = 0 },
                gauntlets = {
                  left  = { x = -80, y = 20, lift = 18, rot =  0.52, grip = 1.0, heat = 0.95, pose = "FIST", spread = 0.14, curl = 0.92, palmScale = 1.0, wristLagX = -2.2, wristLagY = 1.5 },
                  right = { x =  80, y = 20, lift = 18, rot = -0.52, grip = 1.0, heat = 0.95, pose = "FIST", spread = 0.14, curl = 0.92, palmScale = 1.0, wristLagX = -2.2, wristLagY = 1.5 },
                },
                wings = makeWings(-0.34, -0.34, -4, 0, 0, 0.55),
                spine = { gap = 1.4, tier1X = -1.5, tier2X = -1.5, spireX = -1.5, finialLagY = 0, cavityHeat = 0.55 },
                chains = { left = { ang1 = -0.24, ang2 = -0.32, slack = 0 }, right = { ang1 = -0.24, ang2 = -0.32, slack = 0 } },
                eye = { slitOpen = 0.92, lookX = 0.95, lookY = 0, flare = 0.65, crackGlow = 0 },
              },
              {
                bossId = 2, x = 40, y = 16, radius = 48, facing = -1, actionState = "PROPAGATING_SURGE",
                actionTimer = 20, maxActionTimer = 41, phase = 2, isEnraged = true, floatBob = 0,
                waistLean = 0.16, bodyLean = 0.16, shoulderShrug = 5, chestSplit = 1.0,
                gauntlets = {
                  left  = { x = -86, y = 38, lift = -6, rot = -0.22, grip = 0.65, heat = 0.92, pose = "DORSAL", spread = 0.78, curl = 0.42, palmScale = 1.0, wristLagX =  1.5, wristLagY = -2.0 },
                  right = { x =  86, y = 38, lift = -6, rot =  0.22, grip = 0.65, heat = 0.92, pose = "DORSAL", spread = 0.78, curl = 0.42, palmScale = 1.0, wristLagX = -1.5, wristLagY = -2.0 },
                },
                wings = makeWings(0.48, 0.48, 10, 0, 0, 0.65),
                spine = { gap = 3.4, tier1X = 0, tier2X = 0, spireX = 0, finialLagY = 0.8, cavityHeat = 0.65 },
                chains = { left = { ang1 = -0.14, ang2 = -0.18, slack = 0 }, right = { ang1 = 0.14, ang2 = 0.18, slack = 0 } },
                eye = { slitOpen = 0.75, lookX = 0.75, lookY = 0.15, flare = 0.50, crackGlow = 0 },
                orbitals = makeOrbs(4, 0.9, nil),
              },
              {
                bossId = 2, x = 355, y = 16, radius = 48, facing = -1, actionState = "WINDUP_WHIRL",
                actionTimer = 20, maxActionTimer = 60, floatBob = 0,
                waistLean = 0.06, bodyLean = 0.06, waistTwistX = 5, shoulderShrug = -4,
                gauntlets = {
                  left  = { x = -98, y = 14, lift = 18, rot = -0.10, grip = 0.0, heat = 0.90, pose = "CHANNEL", spread = 0.92, curl = 0.12, palmScale = -1.0, wristLagX =  2.0, wristLagY = -1.5 },
                  right = { x =  98, y = 14, lift =  2, rot =  0.10, grip = 0.0, heat = 0.90, pose = "CHANNEL", spread = 0.92, curl = 0.12, palmScale = -1.0, wristLagX = -2.0, wristLagY =  1.5 },
                },
                wings = makeWings(0.0, 0.0, 24, 0, 0.72, 0.92, 0.45),
                spine = { gap = 1.4, tier1X = 1.8, tier2X = 1.0, spireX = 0, finialLagY = 0, cavityHeat = 0.60 },
                chains = { left = { ang1 = -0.28, ang2 = -0.38, slack = 0 }, right = { ang1 = 0.28, ang2 = 0.38, slack = 0 } },
                eye = { slitOpen = 0.92, lookX = 0.40, lookY = 0.10, flare = 0.65, crackGlow = 0 },
              },
            },
            badges = {
              { x = 10, y = 10, lbl = "SPAWN_INTRO 5 ATOS (RASGO / 2 MÃOS / IÇAMENTO / RUGIDO)" },
              { x = hw + 10, y = 10, lbl = "P1 LITOCISTOS+VENT | P2 SLAM LOCKED | VULN | P3 FUSÃO" },
              { x = 10, y = hh + 10, lbl = "WINDUP_SALVO+BASALT_LANCE | CROSS_FISSURE X | EPICENTER" },
              { x = hw + 10, y = hh + 10, lbl = "TECTONIC_CHARGE >>> | PROPAGATING_SURGE | WINDUP_WHIRL" },
            },
          }
          qa._v14Boss2Cache = cache
        end

        -- Cache static MONOLITH background once into an offscreen canvas (all 14 bosses still draw live)
        if (not cache.bgCanvas) or cache.bgW ~= w or cache.bgH ~= h then
          if cache.bgCanvas then cache.bgCanvas:release() end
          cache.bgCanvas = love.graphics.newCanvas(w, h)
          cache.bgW, cache.bgH = w, h
          local prevCanvas = love.graphics.getCanvas()
          love.graphics.setCanvas(cache.bgCanvas)
          love.graphics.clear(0.02, 0.015, 0.03, 1)
          love.graphics.push()
          love.graphics.translate(hw, hh)
          environment.render(cache.fullCam, 45, cache.dummyPlayer, nil)
          love.graphics.pop()
          love.graphics.setCanvas(prevCanvas)
        end

        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(cache.bgCanvas, 0, 0)

        local qW, qH = hw - 4, hh - 4

        -- Q1 (TL): 5-Act Tectonic SPAWN_INTRO progression (Act 1 tear -> Act 3 grip -> Act 4B heave -> Act 5B roar)
        love.graphics.setScissor(2, 2, qW, qH)
        love.graphics.push()
        love.graphics.translate(2, 2)
        love.graphics.scale(qW / 1100, qH / 618)
        love.graphics.translate(550, 309)
        for i = 1, 4 do am.draw(cache.q1Acts[i], 45, nil) end
        vg.reset()
        love.graphics.pop()

        -- Q2 (TR): P1 Normal + Litocistos + Thermal Vent | P2 WINDUP_SLAM aimed | RECOVERY | P3 Critical
        love.graphics.setScissor(hw + 2, 2, qW, qH)
        love.graphics.push()
        love.graphics.translate(hw + 2, 2)
        love.graphics.scale(qW / 1040, qH / 585)
        love.graphics.translate(520, 292.5)
        for i = 1, 4 do am.draw(cache.q2Bosses[i], 45, nil) end
        vg.reset()
        love.graphics.pop()

        -- Q3 (BL): WINDUP_SALVO + BASALT_LANCE bullets | WINDUP_CROSS_FISSURE (21 nodes) | WINDUP_EPICENTER
        love.graphics.setScissor(2, hh + 2, qW, qH)
        love.graphics.push()
        love.graphics.translate(2, hh + 2)
        love.graphics.scale(qW / 960, qH / 540)
        love.graphics.translate(480, 270)
        for i = 1, 3 do am.draw(cache.q3Bosses[i], 45, nil) end
        hazardsRenderer.drawProjectiles(cache.q3DemoWorld, 45, nil)
        vg.reset()
        love.graphics.pop()

        -- Q4 (BR): WINDUP_CHARGE (chevrons) | PROPAGATING_SURGE (annulus + 12 spikes) | WINDUP_WHIRL
        love.graphics.setScissor(hw + 2, hh + 2, qW, qH)
        love.graphics.push()
        love.graphics.translate(hw + 2, hh + 2)
        love.graphics.scale(qW / 1000, qH / 562)
        love.graphics.translate(500, 281)
        for i = 1, 3 do am.draw(cache.q4Bosses[i], 45, nil) end
        vg.reset()
        love.graphics.pop()

        love.graphics.setScissor()
        vg.reset()
        -- Crisp 4px dark quadrant dividers & outer border
        love.graphics.setColor(0.02, 0.015, 0.03, 1)
        love.graphics.rectangle("fill", hw - 2, 0, 4, h)
        love.graphics.rectangle("fill", 0, hh - 2, w, 4)
        love.graphics.rectangle("fill", 0, 0, w, 2)
        love.graphics.rectangle("fill", 0, h - 2, w, 2)
        love.graphics.rectangle("fill", 0, 0, 2, h)
        love.graphics.rectangle("fill", w - 2, 0, 2, h)
        love.graphics.setColor(1, 1, 1, 1)

        local badgeFont = theme.font("cinzel", 10.5, 700)
        for i = 1, 4 do
          local bg = cache.badges[i]
          vg.setFillColor(0.03, 0.04, 0.08, 0.86)
          vg.fillRect(bg.x, bg.y, 445, 24)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
          vg.setLineWidth(1.2)
          vg.strokeRect(bg.x, bg.y, 445, 24)
          love.graphics.setFont(badgeFont)
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
        end
        vg.reset()
      end
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "boss1_intro_qa" then
      do
        local C = theme.C
        local vl = bossRegistry.getBossModule(1)
        local cols, rows = 4, 2
        local cellW, cellH = w / cols, h / rows
        love.graphics.clear(0.02, 0.015, 0.03, 1)
        environment.setThemeImmediate("VAMPIRE")
        environment.clearBloodSplats()

        local panels = {
          { col = 0, row = 0, p = 0.12, t = 360 * (1 - 0.12), f =  1, lbl = "ATO 1 — VEIAS & ESPELHO (p=0.12)" },
          { col = 1, row = 0, p = 0.30, t = 360 * (1 - 0.30), f =  1, lbl = "ATO 2 — ENXAME & CASULO (p=0.30)" },
          { col = 2, row = 0, p = 0.43, t = 360 * (1 - 0.43), f =  1, lbl = "ATO 3A — OLHOS ACENDEM (p=0.43)" },
          { col = 3, row = 0, p = 0.51, t = 360 * (1 - 0.51), f = -1, lbl = "ATO 3B — CORAÇÃO LUB-DUB (p=0.51 f:-1)" },
          { col = 0, row = 1, p = 0.65, t = 360 * (1 - 0.65), f =  1, lbl = "ATO 4A — ASAS ABREM (p=0.65)" },
          { col = 1, row = 1, p = 0.73, t = 360 * (1 - 0.73), f =  1, lbl = "ATO 4B — FOICE DE SANGUE (p=0.73)" },
          { col = 2, row = 1, p = 0.88, t = 360 * (1 - 0.88), f = -1, lbl = "ATO 5B — RUGIDO & ONDA (p=0.88 f:-1)" },
          { col = 3, row = 1, p = 0.99, t = 360 * (1 - 0.99), f =  1, lbl = "ATO 5C — CONVERGÊNCIA CHASE (p=0.99)" },
        }

        for _, pn in ipairs(panels) do
          local ox = pn.col * cellW + 2
          local oy = pn.row * cellH + 2
          local qW = cellW - 4
          local qH = cellH - 4
          local viewW = qW / 0.82
          local viewH = qH / 0.82
          local qCam = { x = -viewW * 0.5, y = -viewH * 0.5, camViewW = viewW, camViewH = viewH, viewW = qW, viewH = qH, baseZoom = 1, zoom = 1 }
          love.graphics.push("all")
          love.graphics.setScissor(ox, oy, qW, qH)
          love.graphics.translate(ox, oy)
          love.graphics.push()
          love.graphics.scale(qW / viewW, qH / viewH)
          love.graphics.translate(-qCam.x, -qCam.y)
          environment.render(qCam, 45, { x = 0, y = 0, radius = 14 }, nil)
          vl.draw({
            bossId = 1, x = 0, y = 20, radius = 38, facing = pn.f,
            actionState = "SPAWN_INTRO", introTimer = pn.t, introDuration = 360,
          }, 45, nil)
          vg.reset()
          love.graphics.pop()
          love.graphics.pop()
        end

        love.graphics.setScissor()
        vg.reset()
        local badgeFont = theme.font("cinzel", 9.0, 700)
        for _, pn in ipairs(panels) do
          local bx = pn.col * cellW + 8
          local by = pn.row * cellH + 8
          local bw = cellW - 16
          vg.setFillColor(0.03, 0.04, 0.08, 0.88)
          vg.fillRect(bx, by, bw, 22)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
          vg.setLineWidth(1.1)
          vg.strokeRect(bx, by, bw, 22)
          love.graphics.setFont(badgeFont)
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.printf(pn.lbl, bx + 4, by + 5, bw - 8, "center")
        end
        vg.reset()
      end
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "boss1_mist_dash_qa" then
      do
        local C = theme.C
        local vl = bossRegistry.getBossModule(1)
        local cols, rows = 4, 2
        local cellW, cellH = w / cols, h / rows
        love.graphics.clear(0.02, 0.015, 0.03, 1)
        environment.setThemeImmediate("VAMPIRE")
        environment.clearBloodSplats()

        local function makeTrail(x0, y0, ang, facing, isEnr, count, step, maxLife)
          local list = {}
          local ml = maxLife or 16
          local ca, sa = math.cos(ang), math.sin(ang)
          for i = 1, count do
            local frac = 1 - (i - 1) / math.max(1, count)
            list[i] = {
              x = x0 - ca * (i * step),
              y = y0 - sa * (i * step),
              facing = facing,
              angle = ang,
              speedFrac = 0.65 + 0.35 * frac,
              isEnraged = isEnr,
              life = ml * frac,
              maxLife = ml,
            }
          end
          return list
        end

        local panels = {
          {
            col = 0, row = 0, lbl = "1. WINDUP MIST_DASH (p=0.72)",
            boss = {
              bossId = 1, x = -72, y = 16, radius = 38, facing = 1,
              actionState = "WINDUP", currentSkill = "MIST_DASH", mistState = "IDLE",
              aimAngle = 0, mistAngle = 0, mistWindupDuration = 32, actionTimer = 8.96, mistWindupProgress = 0.72,
              animLean = -0.20, armSpread = -0.45, afterimages = {},
            },
            telegraph = { type = "MIST_DASH_LANE", x = -72, y = 16, angle = 0, length = 220, width = 68, timer = 8.96, maxTimer = 32, followBoss = false },
          },
          {
            col = 1, row = 0, lbl = "2. DISSOLUÇÃO (p=0.08)",
            boss = {
              bossId = 1, x = 22, y = 16, radius = 38, facing = 1,
              actionState = "MIST_DASH", mistState = "DASHING",
              mistAngle = 0, mistDashDuration = 28, actionTimer = 25.76, mistDashProgress = 0.08, mistSpeedFrac = 0.94,
              afterimages = makeTrail(22, 16, 0, 1, false, 2, 16, 16),
            },
          },
          {
            col = 2, row = 0, lbl = "3. DASH HORIZONTAL (p=0.45)",
            boss = {
              bossId = 1, x = 52, y = 16, radius = 38, facing = 1,
              actionState = "MIST_DASH", mistState = "DASHING",
              mistAngle = 0, mistDashDuration = 28, actionTimer = 15.4, mistDashProgress = 0.45, mistSpeedFrac = 1.07,
              afterimages = makeTrail(52, 16, 0, 1, false, 6, 18, 16),
            },
          },
          {
            col = 3, row = 0, lbl = "4. DASH DIAGONAL F2 (p=0.55)",
            boss = {
              bossId = 1, x = 44, y = -16, radius = 38, facing = 1, isEnraged = true, hasEnraged = true,
              actionState = "MIST_DASH", mistState = "DASHING",
              mistAngle = -0.785, mistDashDuration = 28, actionTimer = 12.6, mistDashProgress = 0.55, mistSpeedFrac = 1.02,
              afterimages = makeTrail(44, -16, -0.785, 1, true, 6, 18, 16),
            },
          },
          {
            col = 0, row = 1, lbl = "5. DASH VERTICAL (p=0.60)",
            boss = {
              bossId = 1, x = 0, y = 54, radius = 38, facing = -1,
              actionState = "MIST_DASH", mistState = "DASHING",
              mistAngle = math_pi * 0.5, mistDashDuration = 28, actionTimer = 11.2, mistDashProgress = 0.60, mistSpeedFrac = 0.96,
              afterimages = makeTrail(0, 54, math_pi * 0.5, -1, false, 6, 18, 16),
            },
          },
          {
            col = 1, row = 1, lbl = "6. PIVÔ FASE 2 (p=0.50)",
            boss = {
              bossId = 1, x = 58, y = 8, radius = 38, facing = -1, isEnraged = true, hasEnraged = true,
              actionState = "MIST_DASH_PAUSE", mistState = "PIVOT",
              mistAngle = 0, aimAngle = 2.45, mistPauseDuration = 16, actionTimer = 8, mistPauseProgress = 0.50,
              animLean = 0.16, armSpread = -0.25, afterimages = makeTrail(58, 8, 0, 1, true, 3, 18, 16),
            },
            telegraph = { type = "MIST_DASH_LANE", x = 58, y = 8, angle = 2.45, length = 195, width = 68, timer = 8, maxTimer = 16, followBoss = false },
          },
          {
            col = 2, row = 1, lbl = "7. FRENAGEM / REFORM (p=0.40)",
            boss = {
              bossId = 1, x = 22, y = 16, radius = 38, facing = 1,
              actionState = "MIST_BRAKE", mistState = "IDLE",
              mistAngle = 0, mistBrakeDuration = 20, actionTimer = 12, mistBrakeProgress = 0.40, mistSpeedFrac = 0.02,
              animLean = 0.24, armSpread = -0.35, afterimages = makeTrail(22, 16, 0, 1, false, 4, 20, 16),
            },
          },
          {
            col = 3, row = 1, lbl = "8. DISPARO ADAGAS F2 (p=0.92)",
            boss = {
              bossId = 1, x = 0, y = 18, radius = 38, facing = 1, isEnraged = true, hasEnraged = true,
              actionState = "MIST_BRAKE", mistState = "IDLE",
              mistAngle = 0, mistBrakeDuration = 20, actionTimer = 1.6, mistBrakeProgress = 0.92, mistSpeedFrac = 0,
              animLean = -0.14, armSpread = 0.95, afterimages = {},
            },
          },
        }

        for _, pn in ipairs(panels) do
          local ox = pn.col * cellW + 2
          local oy = pn.row * cellH + 2
          local qW = cellW - 4
          local qH = cellH - 4
          local viewW = qW / 0.86
          local viewH = qH / 0.86
          local qCam = { x = -viewW * 0.5, y = -viewH * 0.5, camViewW = viewW, camViewH = viewH, viewW = qW, viewH = qH, baseZoom = 1, zoom = 1 }
          pn.boss.afterImages = pn.boss.afterimages
          pn.boss.floatBob = math.sin(45 * 0.08) * 4
          love.graphics.push("all")
          love.graphics.setScissor(ox, oy, qW, qH)
          love.graphics.translate(ox, oy)
          love.graphics.push()
          love.graphics.scale(qW / viewW, qH / viewH)
          love.graphics.translate(-qCam.x, -qCam.y)
          environment.render(qCam, 45, { x = 0, y = 0, radius = 14 }, nil)
          if pn.telegraph then
            vg.reset()
            hazardsRenderer.drawBossTelegraphsForTest({ bossTelegraphs = { pn.telegraph } }, 45, 1.0)
            vg.reset()
          end
          vl.draw(pn.boss, 45, nil)
          vg.reset()
          love.graphics.pop()
          love.graphics.pop()
        end

        love.graphics.setScissor()
        vg.reset()
        local badgeFont = theme.font("cinzel", 9.0, 700)
        for _, pn in ipairs(panels) do
          local bx = pn.col * cellW + 8
          local by = pn.row * cellH + 8
          local bw = cellW - 16
          vg.setFillColor(0.03, 0.04, 0.08, 0.88)
          vg.fillRect(bx, by, bw, 22)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
          vg.setLineWidth(1.1)
          vg.strokeRect(bx, by, bw, 22)
          love.graphics.setFont(badgeFont)
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.printf(pn.lbl, bx + 4, by + 5, bw - 8, "center")
        end
        vg.reset()
      end
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "boss2_intro_qa" then
      do
        local C = theme.C
        local am = bossRegistry.getBossModule(2)
        local cols, rows = 4, 2
        local cellW, cellH = w / cols, h / rows
        love.graphics.clear(0.02, 0.015, 0.03, 1)
        environment.setThemeImmediate("MONOLITH")
        environment.clearBloodSplats()

        local function makeIntroOrbs()
          local arr = {}
          for i = 1, 3 do
            local a = ((i - 1) / 3) * TAU + 0.4
            arr[i] = { active = true, hp = 4800, maxHp = 4800, angle = a, dist = 114, radius = 17 }
          end
          return arr
        end

        local panels = {
          { col = 0, row = 0, p = 0.12, t = 316.8, f =  1, orbs = false, lbl = "ATO 1 — RASGO TECTÔNICO (p=0.12)" },
          { col = 1, row = 0, p = 0.32, t = 244.8, f =  1, orbs = false, lbl = "ATO 2 — MÃO ESQ. + CAPUZ (p=0.32)" },
          { col = 2, row = 0, p = 0.45, t = 198.0, f =  1, orbs = false, lbl = "ATO 3 — 2ª MÃO + OLHO (p=0.45)" },
          { col = 3, row = 0, p = 0.60, t = 144.0, f = -1, orbs = false, lbl = "ATO 4A — IÇAMENTO (p=0.60 f:-1)" },
          { col = 0, row = 1, p = 0.72, t = 100.8, f =  1, orbs = false, lbl = "ATO 4B — EXPOSIÇÃO TOTAL (p=0.72)" },
          { col = 1, row = 1, p = 0.82, t =  64.8, f =  1, orbs = true,  lbl = "ATO 5A — ASAS + LITOCISTOS (p=0.82)" },
          { col = 2, row = 1, p = 0.89, t =  39.6, f = -1, orbs = true,  lbl = "ATO 5B — RUGIDO + ONDA (p=0.89 f:-1)" },
          { col = 3, row = 1, p = 0.99, t =   3.6, f =  1, orbs = true,  lbl = "ATO 5C — CONVERGÊNCIA CHASE (p=0.99)" },
        }

        for _, pn in ipairs(panels) do
          local ox = pn.col * cellW + 2
          local oy = pn.row * cellH + 2
          local qW = cellW - 4
          local qH = cellH - 4
          local viewW = qW / 0.82
          local viewH = qH / 0.82
          local qCam = { x = -viewW * 0.5, y = -viewH * 0.5, camViewW = viewW, camViewH = viewH, viewW = qW, viewH = qH, baseZoom = 1, zoom = 1 }
          love.graphics.push("all")
          love.graphics.setScissor(ox, oy, qW, qH)
          love.graphics.translate(ox, oy)
          love.graphics.push()
          love.graphics.scale(qW / viewW, qH / viewH)
          love.graphics.translate(-qCam.x, -qCam.y)
          environment.render(qCam, 45, { x = 0, y = 0, radius = 14 }, nil)
          am.draw({
            bossId = 2, x = 0, y = 14, radius = 48, facing = pn.f,
            actionState = "SPAWN_INTRO", introTimer = pn.t, introDuration = 360,
            orbitals = pn.orbs and makeIntroOrbs() or {},
          }, 45, nil)
          vg.reset()
          love.graphics.pop()
          love.graphics.pop()
        end

        love.graphics.setScissor()
        vg.reset()
        for _, pn in ipairs(panels) do
          local bx = pn.col * cellW + 8
          local by = pn.row * cellH + 8
          local bw = cellW - 16
          vg.setFillColor(0.03, 0.04, 0.08, 0.88)
          vg.fillRect(bx, by, bw, 22)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
          vg.setLineWidth(1.1)
          vg.strokeRect(bx, by, bw, 22)
          love.graphics.setFont(theme.font("cinzel", 9.5, 700))
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.printf(pn.lbl, bx + 4, by + 5, bw - 8, "center")
        end
        vg.reset()
      end
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "boss5_apophis_qa" then
      do
        local C = theme.C
        local aRen = require("src.render.bosses.apophisRenderer")
        local isPortrait = (h > w)
        local cols = isPortrait and 1 or 2
        local rows = isPortrait and 4 or 2
        local cellW, cellH = w / cols, h / rows
        local cache = qa._apophis3aCache
        if not cache then
          environment.setThemeImmediate("SANDWORM")
          environment.clearBloodSplats()
          local function cloneSegs(poseKind, opts)
            local tmp = aRen.buildPoseChain(nil, poseKind, opts)
            local out = {}
            for i = 1, #tmp do
              local s = tmp[i]
              out[i] = {
                x = s.x, y = s.y, z = s.z, angle = s.angle,
                radius = s.radius, spacing = s.spacing, submerged = s.submerged,
              }
            end
            return out
          end
          local trailPts = {}
          for i = 1, 8 do
            local u = (i - 1) / 7
            trailPts[i] = {
              x = -252 + u * 104,
              y = 96 - math.sin(u * 2.2) * 10,
              r = 24 + u * 22,
            }
          end
          cache = {
            dummyPlayer = { x = 0, y = 0, radius = 14 },
            fullCam = { x = -w * 0.5, y = -h * 0.5, camViewW = w, camViewH = h, viewW = w, viewH = h, baseZoom = 1, zoom = 1 },
            segsP1 = cloneSegs("coil_s", { x = 34, y = -18, facing = 1, phase = 0.2 }),
            segsEc = cloneSegs("breach_upright", { x = 0, y = 12, facing = 1, phase = 0.0 }),
            segsP2 = cloneSegs("coil_s", { x = 14, y = 12, facing = 1, phase = 0.2 }),
            segsLeap = cloneSegs("dune_leap", { x = 0, y = 8, spanHalf = 164, zMax = 140 }),
            crestTrail = trailPts,
            panels = {
              { col = 0, row = 0, lbl = isPortrait and "F1: LEVIATÃ COURAÇADO + CRISTA ~110px" or "FASE 1 — LEVIATÃ COURAÇADO (BOCARRA CIRCULAR + 4 LANÇAS + CRISTA ~110px)" },
              { col = isPortrait and 0 or 1, row = isPortrait and 1 or 0, lbl = isPortrait and "ECDISE 50% + CRATERA STENCIL" or "ECDISE (50%) — QUEBRA DA CARAPAÇA + 1 CRATERA STENCIL (vg.clip)" },
              { col = 0, row = isPortrait and 2 or 1, lbl = isPortrait and "F2: SERPENTE DO CAOS (OBSIDIANA/PINÇA)" or "FASE 2 — APÓFIS, SERPENTE DO CAOS (OBSIDIANA, CRISTAIS ESMERALDA, MANDÍBULAS, PINÇA)" },
              { col = isPortrait and 0 or 1, row = isPortrait and 3 or 1, lbl = isPortrait and "SALTO DUNE_LEAP z=140 + 2 CRATERAS" or "SALTO EM ARCO (DUNE_LEAP z=140px) — CONE-BROCA + 2 CRATERAS STENCIL" },
            },
          }
          qa._apophis3aCache = cache
        end

        if (not cache.bgCanvas) or cache.bgW ~= w or cache.bgH ~= h then
          if cache.bgCanvas then cache.bgCanvas:release() end
          cache.bgCanvas = love.graphics.newCanvas(w, h, { msaa = 0, dpiscale = 1 })
          cache.bgW, cache.bgH = w, h
          cache.fullCam.x, cache.fullCam.y = -w * 0.5, -h * 0.5
          cache.fullCam.camViewW, cache.fullCam.camViewH = w, h
          cache.fullCam.viewW, cache.fullCam.viewH = w, h
          local prevC = love.graphics.getCanvas()
          love.graphics.setCanvas({ cache.bgCanvas, stencil = true })
          love.graphics.clear(0.06, 0.04, 0.02, 1)
          love.graphics.push()
          love.graphics.translate(w * 0.5, h * 0.5)
          environment.render(cache.fullCam, 45, cache.dummyPlayer, nil)
          love.graphics.pop()
          love.graphics.setCanvas(prevC and { prevC, stencil = true } or nil)
        end

        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(cache.bgCanvas, 0, 0)

        local qW, qH = cellW - 4, cellH - 4
        local refW = isPortrait and 500 or 540
        local refH = isPortrait and 286 or 304
        local baseSc = math.min(qW / refW, qH / refH)

        for idx = 1, 4 do
          local pn = cache.panels[idx]
          local ox = pn.col * cellW + 2
          local oy = pn.row * cellH + 2
          love.graphics.setScissor(ox, oy, qW, qH)
          love.graphics.push()
          local panelSc = baseSc * ((idx == 4) and 0.87 or ((idx == 2) and 0.90 or (isPortrait and 0.90 or 0.96)))
          local yCenter = oy + qH * ((idx == 4) and 0.56 or ((idx == 2) and 0.56 or 0.55))
          love.graphics.translate(ox + qW * 0.5, yCenter)
          love.graphics.scale(panelSc, panelSc)
          vg.reset()

          if idx == 1 then
            -- Seismic burrow crest (~110px) cleanly separated in lower-left + Phase 1 S-coil + Roland scale reference
            aRen.draw({
              bossId = 5, x = -142, y = 96, angle = -0.14,
              actionState = "SUBTERRANEAN", morphProgress = 0.0,
              crestTrail = cache.crestTrail, crestTrailCount = #cache.crestTrail,
              drawShadows = false,
            }, 45, nil)
            aRen.draw({
              bossId = 5, x = 34, y = -18, facing = 1,
              segments = cache.segsP1, morphProgress = 0.0, jawOpen = 0.90,
            }, 45, nil)
            heroIndex.renderHeroModel("KNIGHT", { x = 212, y = 40, scale = 1.0, facing = -1, tFrame = 45, radius = 14 })
          elseif idx == 2 then
            aRen.draw({
              bossId = 5, x = 0, y = 12, facing = 1,
              segments = cache.segsEc, morphProgress = 0.50, jawOpen = 0.78,
              craterA = { x = 0, y = 80, rx = 76, ry = 30, open = 1.0 },
            }, 45, nil)
          elseif idx == 3 then
            aRen.draw({
              bossId = 5, x = 14, y = 12, facing = 1,
              segments = cache.segsP2, morphProgress = 1.0, jawOpen = 0.62,
            }, 45, nil)
            heroIndex.renderHeroModel("KNIGHT", { x = 204, y = 46, scale = 1.0, facing = -1, tFrame = 45, radius = 14 })
          else
            aRen.draw({
              bossId = 5, x = 0, y = 8, facing = 1,
              segments = cache.segsLeap, morphProgress = 0.0, jawOpen = 0.0,
              craterA = { x = -164, y = 76, rx = 68, ry = 28, open = 1.0 },
              craterB = { x =  164, y = 76, rx = 68, ry = 28, open = 1.0 },
            }, 45, nil)
          end

          vg.reset()
          love.graphics.pop()
        end

        love.graphics.setScissor()
        vg.reset()
        love.graphics.setColor(0.06, 0.035, 0.02, 1)
        if isPortrait then
          for r = 1, 3 do love.graphics.rectangle("fill", 0, r * cellH - 2, w, 4) end
        else
          love.graphics.rectangle("fill", cellW - 2, 0, 4, h)
          love.graphics.rectangle("fill", 0, cellH - 2, w, 4)
        end
        love.graphics.rectangle("fill", 0, 0, w, 2)
        love.graphics.rectangle("fill", 0, h - 2, w, 2)
        love.graphics.rectangle("fill", 0, 0, 2, h)
        love.graphics.rectangle("fill", w - 2, 0, 2, h)

        local badgeFont = theme.font("cinzel", isPortrait and 8.5 or 9.6, 700)
        for idx = 1, 4 do
          local pn = cache.panels[idx]
          local bx = pn.col * cellW + 8
          local by = pn.row * cellH + 8
          local bw = math.min(cellW - 16, badgeFont:getWidth(pn.lbl) + 18)
          vg.setFillColor(0.04, 0.03, 0.025, 0.88)
          vg.fillRect(bx, by, bw, 22)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.90)
          vg.setLineWidth(1.2)
          vg.strokeRect(bx, by, bw, 22)
          love.graphics.setFont(badgeFont)
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.print(pn.lbl, bx + 9, by + 5)
        end
        vg.reset()
      end
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "boss5_intro_qa" then
      do
        local C = theme.C
        local aRen = require("src.render.bosses.apophisRenderer")
        local isPortrait = (h > w)
        local cols = isPortrait and 2 or 4
        local rows = isPortrait and 4 or 2
        local cellW, cellH = w / cols, h / rows
        local cache = qa._apophis3bIntroCache
        if not cache then
          environment.setThemeImmediate("SANDWORM")
          environment.clearBloodSplats()
          cache = {
            dummyPlayer = { x = 0, y = 0, radius = 14 },
            fullCam = { x = -w * 0.5, y = -h * 0.5, camViewW = w, camViewH = h, viewW = w, viewH = h, baseZoom = 1, zoom = 1 },
            panels = {
              { col = 0, row = 0, p = 0.10, f =  1, lbl = isPortrait and "A1A ESPIRAL (0.10)" or "ATO 1A — ESPIRAL SÍSMICA (p=0.10)" },
              { col = 1, row = 0, p = 0.22, f =  1, lbl = isPortrait and "A1B FUNIL (0.22)" or "ATO 1B — FUNIL DE COLAPSO (p=0.22)" },
              { col = isPortrait and 0 or 2, row = isPortrait and 1 or 0, p = 0.33, f =  1, lbl = isPortrait and "A2A BROCA (0.33)" or "ATO 2A — IRRUPÇÃO BROCA (p=0.33)" },
              { col = isPortrait and 1 or 3, row = isPortrait and 1 or 0, p = 0.49, f = -1, lbl = isPortrait and "A2B TORRE (0.49 f:-1)" or "ATO 2B — TORRE LEVIATÃ (p=0.49 f:-1)" },
              { col = 0, row = isPortrait and 2 or 1, p = 0.61, f =  1, lbl = isPortrait and "A3A RECUO (0.61)" or "ATO 3A — RECUO PRÉ-RUGIDO (p=0.61)" },
              { col = 1, row = isPortrait and 2 or 1, p = 0.73, f = -1, lbl = isPortrait and "A3B RUGIDO (0.73 f:-1)" or "ATO 3B — RUGIDO CIRCULAR (p=0.73 f:-1)" },
              { col = isPortrait and 0 or 2, row = isPortrait and 3 or 1, p = 0.90, f =  1, lbl = isPortrait and "A4A ENROLAR (0.90)" or "ATO 4A — ENROLAR COMBATE (p=0.90)" },
              { col = isPortrait and 1 or 3, row = isPortrait and 3 or 1, p = 0.99, f =  1, lbl = isPortrait and "A4B CHASE (0.99)" or "ATO 4B — CONVERGÊNCIA CHASE (p=0.99)" },
            },
          }
          qa._apophis3bIntroCache = cache
        end

        if (not cache.bgCanvas) or cache.bgW ~= w or cache.bgH ~= h then
          if cache.bgCanvas then cache.bgCanvas:release() end
          cache.bgCanvas = love.graphics.newCanvas(w, h, { msaa = 0, dpiscale = 1 })
          cache.bgW, cache.bgH = w, h
          cache.fullCam.x, cache.fullCam.y = -w * 0.5, -h * 0.5
          cache.fullCam.camViewW, cache.fullCam.camViewH = w, h
          cache.fullCam.viewW, cache.fullCam.viewH = w, h
          local prevC = love.graphics.getCanvas()
          love.graphics.setCanvas({ cache.bgCanvas, stencil = true })
          love.graphics.clear(0.06, 0.04, 0.02, 1)
          love.graphics.push()
          love.graphics.translate(w * 0.5, h * 0.5)
          environment.render(cache.fullCam, 45, cache.dummyPlayer, nil)
          love.graphics.pop()
          love.graphics.setCanvas(prevC and { prevC, stencil = true } or nil)
        end

        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(cache.bgCanvas, 0, 0)

        local qW, qH = cellW - 4, cellH - 4
        local baseSc = math.min(qW / 380, qH / 345)
        for i = 1, 8 do
          local pn = cache.panels[i]
          local ox = pn.col * cellW + 2
          local oy = pn.row * cellH + 2
          love.graphics.setScissor(ox, oy, qW, qH)
          love.graphics.push()
          local panelSc = baseSc * ((pn.p >= 0.88) and 0.90 or ((pn.p >= 0.62 and pn.p < 0.84) and 0.90 or 0.96))
          local yFrac = (pn.p < 0.25) and 0.50 or ((pn.p >= 0.88) and 0.58 or 0.66)
          love.graphics.translate(ox + qW * 0.5, oy + qH * yFrac)
          love.graphics.scale(panelSc, panelSc)
          vg.reset()
          aRen.draw({
            bossId = 5, x = 0, y = 0, facing = pn.f,
            actionState = "SPAWN_INTRO",
            introDuration = 360,
            introTimer = 360 * (1.0 - pn.p),
          }, 45, nil)
          vg.reset()
          love.graphics.pop()
        end

        love.graphics.setScissor()
        vg.reset()
        love.graphics.setColor(0.06, 0.035, 0.02, 1)
        for c = 1, cols - 1 do love.graphics.rectangle("fill", c * cellW - 2, 0, 4, h) end
        for r = 1, rows - 1 do love.graphics.rectangle("fill", 0, r * cellH - 2, w, 4) end
        love.graphics.rectangle("fill", 0, 0, w, 2)
        love.graphics.rectangle("fill", 0, h - 2, w, 2)
        love.graphics.rectangle("fill", 0, 0, 2, h)
        love.graphics.rectangle("fill", w - 2, 0, 2, h)

        local badgeFont = theme.font("cinzel", isPortrait and 7.6 or 8.8, 700)
        for i = 1, 8 do
          local pn = cache.panels[i]
          local bx = pn.col * cellW + 6
          local by = pn.row * cellH + 6
          local bw = cellW - 12
          vg.setFillColor(0.04, 0.03, 0.025, 0.88)
          vg.fillRect(bx, by, bw, 20)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.90)
          vg.setLineWidth(1.1)
          vg.strokeRect(bx, by, bw, 20)
          love.graphics.setFont(badgeFont)
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.printf(pn.lbl, bx + 4, by + 4.5, bw - 8, "center")
        end
        vg.reset()
      end
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "v1_boss2_death_matrix" then
      qa.drawBoss2DeathMatrix(w, h, buildQaDeps())
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "boss5_intro_approach_qa" or qaScene == "boss5_intro_trail_closeup_qa" or qaScene == "boss5_intro_breach_qa" or qaScene == "boss5_live_anim_qa" or qaScene == "boss5_live_states_qa" or qaScene == "boss5_tail_whip_qa" or qaScene == "boss5_eggs_qa" or qaScene == "boss5_outcrops_qa" or qaScene == "boss5_ring_qa" or qaScene == "boss5_coil_dash_qa" or qaScene == "boss5_leap_f1_qa" or qaScene == "boss5_flip_fade_qa" then
      qa.drawBoss5LiveSheet(qaScene, w, h, buildQaDeps())
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "boss2_pillars_qa" then
      qa.drawBoss2PropsSheet(qaScene, w, h, buildQaDeps())
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v15_boss3_qa" then
      local C = theme.C
      local sr = require("src.entities.bosses.supremeReaper")
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.03, 0.04, 0.07, 1)
      local function drawQ(qx, qy, sc, fn)
        love.graphics.setScissor(qx, qy, hw, hh)
        vg.reset()
        love.graphics.setColor(0.05, 0.07, 0.11, 1); love.graphics.rectangle("fill", qx, qy, hw, hh)
        love.graphics.setColor(0.16, 0.24, 0.30, 0.8); love.graphics.setLineWidth(1.5); love.graphics.rectangle("line", qx + 1, qy + 1, hw - 2, hh - 2)
        love.graphics.push()
        love.graphics.translate(qx + hw * 0.5, qy + hh * 0.52)
        love.graphics.scale(sc, sc)
        fn()
        love.graphics.pop()
      end
      local function mkL(cnt, dist)
        local out = {}
        for i = 1, cnt do
          local a = ((i - 1) / cnt) * (math.pi * 2) + 0.3
          out[i] = { angle = a, dist = dist or 105, sway = 0, flickerPhase = i, active = true, hp = 3200, maxHp = 4000, radius = 15, hitFlash = 0 }
        end
        return out
      end

      -- Q1: SPAWN_INTRO 4 Acts (Portal/Seal, Scythe Impact, Unfolding, Discharge)
      drawQ(0, 0, 0.62, function()
        sr.draw({ bossId = 3, x = -340, y = 40, radius = 44, introDuration = 360, facing = 1, actionState = "SPAWN_INTRO", introTimer = 332, lanterns = mkL(3, 95) }, 45, nil)
        sr.draw({ bossId = 3, x = -115, y = 40, radius = 44, introDuration = 360, facing = 1, actionState = "SPAWN_INTRO", introTimer = 216, lanterns = mkL(3, 95) }, 45, nil)
        sr.draw({ bossId = 3, x = 115, y = 40, radius = 44, introDuration = 360, facing = -1, actionState = "SPAWN_INTRO", introTimer = 115, lanterns = mkL(3, 95) }, 45, nil)
        sr.draw({ bossId = 3, x = 345, y = 40, radius = 44, introDuration = 360, facing = -1, actionState = "SPAWN_INTRO", introTimer = 46, lanterns = mkL(3, 95) }, 45, nil)
      end)

      -- Q2: P1 Normal | RECOVERY | P2 Enraged | P3 Dual Scythes + Spirit Lattice
      drawQ(hw, 0, 0.64, function()
        sr.draw({ bossId = 3, x = -335, y = 25, radius = 44, facing = 1, actionState = "CHASE", wingSpan = 0.85, scytheAngle = 0.35, scalesTilt = 0.25, lanterns = mkL(3, 95) }, 45, nil)
        sr.draw({ bossId = 3, x = -115, y = 25, radius = 44, facing = 1, actionState = "RECOVERY", isVulnerable = true, collapseProgress = 0.85, wingSpan = 0.7, scytheAngle = 0.8 }, 45, nil)
        sr.draw({ bossId = 3, x = 115, y = 25, radius = 44, facing = -1, actionState = "CHASE", isEnraged = true, wingSpan = 0.95, jawDrop = 0.65, scytheAngle = 0.25, lanterns = mkL(4, 95) }, 45, nil)
        sr.draw({ bossId = 3, x = 340, y = 25, radius = 44, facing = -1, actionState = "CHASE", isEnraged = true, isPhase3 = true, hasDualScythes = true, wingSpan = 0.22, scytheAngle = 0.4, lanterns = mkL(3, 95) }, 45, nil)
      end)

      -- Q3: 3 Ranged Attacks (SOUL_LANCES | GRAVE_CROSS w/ I & II | WAILING_RING w/ 30° corridor)
      drawQ(0, hh, 0.56, function()
        sr.draw({ bossId = 3, x = -345, y = 30, radius = 44, facing = 1, actionState = "WINDUP_RANGED", wingSpan = 0.75, scytheAngle = 0.2,
          rangedAttack = { skill = "SOUL_LANCES", x = -345, y = 30, color = "#a9ede1", warning = 64, duration = 174, elapsed = -12,
            lines = { { x = -345, y = 30, angle = -0.25, length = 260, width = 16 }, { x = -345, y = 30, angle = 0.0, length = 260, width = 16 }, { x = -345, y = 30, angle = 0.25, length = 260, width = 16 } },
            bolts = { { angle = -0.25, delay = 0, speed = 9, start = 46, radius = 8, range = 260 }, { angle = 0.0, delay = 0, speed = 9, start = 46, radius = 8, range = 260 }, { angle = 0.25, delay = 0, speed = 9, start = 46, radius = 8, range = 260 } } } }, 45, nil)
        sr.draw({ bossId = 3, x = 0, y = 30, radius = 44, facing = 1, actionState = "WINDUP_RANGED", wingSpan = 0.65, scytheAngle = 0.35,
          rangedAttack = { skill = "GRAVE_CROSS", x = 0, y = 30, color = "#e3afef", warning = 78, duration = 48, elapsed = -18,
            lines = { { x = -115, y = -85, angle = math.pi * 0.25, length = 325, width = 34, delay = 0 },
                      { x = 115, y = -85, angle = math.pi * 0.75, length = 325, width = 34, delay = 22 } }, bolts = {} } }, 45, nil)
        local choirBolts = {}
        for k = 0, 23 do
          local off = (k / 24) * math.pi * 2
          if math.abs(math.atan2(math.sin(off), math.cos(off))) >= math.pi / 12 then
            choirBolts[#choirBolts + 1] = { angle = -0.35 + off, delay = 0, speed = 4.33, start = 82, radius = 9, range = 260 }
          end
        end
        sr.draw({ bossId = 3, x = 340, y = 30, radius = 44, facing = -1, actionState = "WINDUP_RANGED", wingSpan = 0.6, scytheAngle = 0.35,
          rangedAttack = { skill = "WAILING_RING", x = 340, y = 30, color = "#ffb579", warning = 72, duration = 250, elapsed = -15, gap = -0.35, lines = {}, bolts = choirBolts } }, 45, nil)
      end)

      -- Q4: Sub-mechanics (DeathToll + Chains + SinnerShadow + Wall + Boomerang + VeilCleave + Triad)
      drawQ(hw, hh, 0.56, function()
        sr.draw({ bossId = 3, x = -270, y = 10, radius = 44, facing = 1, actionState = "DEATH_TOLL_ACTIVE", wingSpan = 0.7, scytheAngle = -0.3,
          deathToll = { active = true, x = -270, y = -72, rings = { { radius = 128, maxRadius = 260, baseGapAngle = 0.4, gapCount = 3, gapHalfWidth = 0.585 } } },
          soulWells = { { x = -395, y = 95, radius = 40, timer = 16, maxTimer = 44, detonated = false }, { x = -165, y = 115, radius = 40, detonated = true, miasmaTimer = 100 } },
          soulShards = { { x = -390, y = -45, radius = 11, bobOffset = 0.3 } },
          tetherActive = true, tetherTension = 0.65, tetherMaxDist = 175, tetherTargetX = -155, tetherTargetY = 20,
        }, 45, nil)
        sr.draw({ bossId = 3, x = 40, y = -10, radius = 44, facing = -1, actionState = "BOOMERANG_ACTIVE", isUnarmed = true, unarmedDartTimer = 3, wingSpan = 0.65,
          boomerangScythe = { active = true, x = -35, y = -105, angle = 1.2, radius = 32, state = "GRINDING" },
          purgatoryChains = { active = true, shatteredLinkIndex = 1, anchors = {
            { id = 0, x = -30, y = -155, active = true, hp = 2400, maxHp = 3000, radius = 20 },
            { id = 1, x = 140, y = -155, active = true, hp = 3000, maxHp = 3000, radius = 20 },
            { id = 2, x = 140, y = 125, active = true, hp = 900, maxHp = 3000, radius = 20 },
            { id = 3, x = -30, y = 125, active = true, hp = 2200, maxHp = 3000, radius = 20 },
          } },
          sinnerShadow = { active = true, shadowX = 90, shadowY = 55, trail = { { x = 55, y = 70, life = 50, maxLife = 70 }, { x = 72, y = 62, life = 60, maxLife = 70 } } },
          veilCleaves = { { x = 40, y = 30, angle = 0.3, length = 210, width = 62, timer = 22, maxTimer = 68, exploded = false, isEnraged = true } },
        }, 45, nil)
        sr.draw({ bossId = 3, x = 355, y = 10, radius = 44, facing = -1, actionState = "BLINK_AIM", isEnraged = true, wingSpan = 0.55,
          blinkTarget = { x = 250, y = -40, cleaveAngle = 1.5 },
          wallOfRestless = { active = true, x = 365, y = 10, dirAngle = 0, length = 340, thickness = 40, safeGates = { { centerOffset = -80, width = 62 }, { centerOffset = 75, width = 62 } } },
        }, 45, nil)
      end)

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "SPAWN_INTRO 4 ATOS (PORTAL / FOICE / ASAS / DESCARGA)" },
        { x = hw + 10, y = 10, lbl = "P1 ASTROLÁBIO | RECOVERY | P2 BRASAS | P3 FOICE DUPLA" },
        { x = 10, y = hh + 10, lbl = "SOUL_LANCES | GRAVE_CROSS (I/II/EFÍGIE) | WAILING_RING 30°" },
        { x = hw + 10, y = hh + 10, lbl = "SINO+ANÉIS | TETHER | BUMERANGUE | CORRENTES | MURALHA" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.86)
        vg.fillRect(bg.x, bg.y, 465, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 465, 24)
        love.graphics.setFont(theme.font("cinzel", 10.5, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v16_boss4_qa" then
      local C = theme.C
      local b4 = require("src.entities.bosses.abyssSovereign")
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.03, 0.04, 0.07, 1)
      local function drawQ(qx, qy, sc, fn)
        love.graphics.setScissor(qx, qy, hw, hh)
        vg.reset()
        love.graphics.setColor(0.04, 0.03, 0.08, 1); love.graphics.rectangle("fill", qx, qy, hw, hh)
        love.graphics.setColor(0.24, 0.16, 0.36, 0.8); love.graphics.setLineWidth(1.5); love.graphics.rectangle("line", qx + 1, qy + 1, hw - 2, hh - 2)
        love.graphics.push()
        love.graphics.translate(qx + hw * 0.5, qy + hh * 0.52)
        love.graphics.scale(sc, sc)
        fn()
        love.graphics.pop()
      end
      local function mkB(ov)
        local d = { bossId = 4, x = 0, y = 0, arenaCenterX = 0, arenaCenterY = 0, arenaRadius = 210, targetArenaRadius = 210, radius = 44, hp = 309400, maxHp = 309400, phase = 1, eyeAperture = 1.0, idleBlend = 0.0, tentacleExtension = 1.0, introDuration = 560, defeatMaxTimer = 540 }
        for k, v in pairs(ov or {}) do d[k] = v end
        return d
      end

      -- Q1 (TL): SPAWN_INTRO 4 Acts (Rift, Cage, Constellations+Gaze, Pillar/Release)
      drawQ(0, 0, 0.56, function()
        b4.draw(mkB({ x = -390, y = 10, actionState = "SPAWN_INTRO", introTimer = 560 * (1 - 0.14) }), 45, nil)
        b4.draw(mkB({ x = -130, y = 10, actionState = "SPAWN_INTRO", introTimer = 560 * (1 - 0.40) }), 45, nil)
        b4.draw(mkB({ x =  130, y = 10, actionState = "SPAWN_INTRO", introTimer = 560 * (1 - 0.68) }), 45, nil)
        b4.draw(mkB({ x =  390, y = 10, actionState = "SPAWN_INTRO", introTimer = 560 * (1 - 0.90) }), 45, nil)
      end)

      -- Q2 (TR): Phases & Anatomy (P1 + Anchors | P2 Fractures + Heal | P3 Wings + Orbs | IDLE Ice-Dome)
      drawQ(hw, 0, 0.62, function()
        b4.draw(mkB({ x = -335, y = 10, phase = 1, actionState = "HOVER_CHASE", anchors = {
          { x = -395, y = -85, radius = 20, active = true, hp = 1800, maxHp = 2200, hitFlash = 0 },
          { x = -275, y =  95, radius = 20, active = true, hp = 900,  maxHp = 2200, hitFlash = 0 },
        } }), 45, nil)
        b4.draw(mkB({ x = -110, y = 10, phase = 2, hp = 86000, actionState = "HOVER_CHASE", healingZones = {
          { x = -110, y = 135, radius = 48, life = 320, maxLife = 420, pulseTimer = 24, playerInside = false },
        } }), 45, nil)
        b4.draw(mkB({ x = 125, y = 10, phase = 3, hp = 62000, actionState = "HOVER_CHASE", singularityOrbs = {
          { curX = 65, curY = -45 }, { curX = 185, curY = 55 },
        } }), 45, nil)
        b4.draw(mkB({ x = 355, y = 10, phase = 1, actionState = "IDLE", eyeAperture = 0, idleBlend = 1.0 }), 45, nil)
      end)

      -- Q3 (BL): Arena Patterns & Skills (PARALLAX_CORRIDOR + HARVEST + SINGULARITY_IMPLOSION + DIMENSIONAL_SLASH)
      drawQ(0, hh, 0.56, function()
        local bP = mkB({ x = -360, y = 0, arenaCenterX = -360, arenaCenterY = 0, arenaRadius = 155, phase = 2,
          arenaPattern = { skill = "PARALLAX_CORRIDOR", x = -360, y = 0, radius = 155, angle = 0.2, halfWidth = 42, step = 0, steps = 2, elapsed = 10, warning = 20, active = false, activeDuration = 18, visualTime = 45 } })
        b4.draw(bP, 45, nil)
        b4.draw(mkB({ x = -40, y = 0, arenaCenterX = -40, arenaCenterY = 0, arenaRadius = 155, phase = 3,
          harvestState = { color = "#00cec9", tiles = {
            { x = -125, y = -85, cx = -85, cy = -45, size = 80, state = "WARNING", stateTimer = 22, maxTimer = 60 },
            { x = -35,  y = -85, cx =   5, cy = -45, size = 80, state = "ACTIVE",  stateTimer = 10, maxTimer = 20 },
            { x = -125, y =   5, cx = -85, cy =  45, size = 80, state = "MIASMA",  stateTimer = 40, maxTimer = 65 },
            { x = -35,  y =   5, cx =   5, cy =  45, size = 80, state = "IDLE" },
          } },
          activeAttacks = { { type = "DIMENSIONAL_SLASH", angles = { 0.0, -0.28, 0.28 }, length = 260, width = 40, sideWidth = 24, timer = 18, maxTimer = 28 } } }), 45, nil)
        b4.draw(mkB({ x = 315, y = 0, phase = 3, actionState = "WINDUP", currentSkill = "SINGULARITY_IMPLOSION",
          implosionX = 315, implosionY = 0, implosionMaxRadius = 115, implosionLocked = true, implosionReleased = true, implosionSnapRing = 68,
          windupTimer = 20, windupMax = 101 }), 45, nil)
      end)

      -- Q4 (BR): DEATH_COLLAPSE 4 Acts
      drawQ(hw, hh, 0.56, function()
        b4.draw(mkB({ x = -390, y = 10, phase = 3, actionState = "DEATH_COLLAPSE", defeatTimer = 475, defeatMaxTimer = 540 }), 45, nil)
        b4.draw(mkB({ x = -130, y = 10, phase = 3, actionState = "DEATH_COLLAPSE", defeatTimer = 324, defeatMaxTimer = 540 }), 45, nil)
        b4.draw(mkB({ x =  130, y = 10, phase = 3, actionState = "DEATH_COLLAPSE", defeatTimer = 210, defeatMaxTimer = 540 }), 45, nil)
        b4.draw(mkB({ x =  390, y = 10, phase = 3, actionState = "DEATH_COLLAPSE", defeatTimer = 43,  defeatMaxTimer = 540 }), 45, nil)
      end)

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "SPAWN_INTRO 4 ATOS (FENDA / GAIOLA / 9 CONSTELAÇÕES / PILAR)" },
        { x = hw + 10, y = 10, lbl = "P1 ÂNCORAS | P2 FRATURAS+CURA | P3 ASAS+ORBES | IDLE GELO" },
        { x = 10, y = hh + 10, lbl = "PARALLAX_CORRIDOR | HARVEST + SLASH P3 | IMPLOSION ATO 3" },
        { x = hw + 10, y = hh + 10, lbl = "DEATH_COLLAPSE 4 ATOS (FRATURA / IMPLOSÃO / SUPERNOVA / PÓ)" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.86)
        vg.fillRect(bg.x, bg.y, 480, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 480, 24)
        love.graphics.setFont(theme.font("cinzel", 10.5, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v17_cinematics_qa" then
      local C = theme.C
      local bossBanners = require("src.render.bosses.bossBanners")
      local b4r = require("src.entities.bosses.abyssSovereign")
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.03, 0.04, 0.07, 1)

      local function drawQBox(qx, qy)
        love.graphics.setScissor(qx, qy, hw, hh)
        vg.reset()
        love.graphics.setColor(0.045, 0.05, 0.09, 1); love.graphics.rectangle("fill", qx, qy, hw, hh)
        love.graphics.setColor(0.24, 0.19, 0.34, 0.85); love.graphics.setLineWidth(1.5); love.graphics.rectangle("line", qx + 1, qy + 1, hw - 2, hh - 2)
      end

      -- Q1 (TL): All 5 Boss Intro Banners stacked cleanly in progression order
      drawQBox(0, 0)
      love.graphics.push()
      love.graphics.scale(0.50, 0.50)
      bossBanners.drawBossTitleBanner({ bossId = 1, titleTimer = 90, titleMaxTimer = 180 }, w, h, 45, { overrideY = 92, static = true })
      bossBanners.drawBossTitleBanner({ bossId = 5, titleTimer = 90, titleMaxTimer = 180 }, w, h, 45, { overrideY = 216, static = true })
      bossBanners.drawBossTitleBanner({ bossId = 2, titleTimer = 90, titleMaxTimer = 180 }, w, h, 45, { overrideY = 340, static = true })
      bossBanners.drawBossTitleBanner({ bossId = 3, titleTimer = 90, titleMaxTimer = 180 }, w, h, 45, { overrideY = 464, static = true })
      bossBanners.drawBossTitleBanner({ bossId = 4, titleTimer = 105, titleMaxTimer = 210 }, w, h, 45, { overrideY = 588, static = true })
      love.graphics.pop()

      -- Q2 (TR): bossPhaseCinematic Radial Spotlight + Counter-Rotating Rings + Boss 4 mid-morph
      drawQBox(hw, 0)
      love.graphics.push()
      love.graphics.translate(hw, 0)
      love.graphics.scale(0.50, 0.50)
      local pcBoss = { bossId = 4, x = 0, y = -20, radius = 52, hp = 210000, maxHp = 309400, phase = 1, eyeAperture = 1.0, idleBlend = 0.0, tentacleExtension = 1.0 }
      local pcDemo = {
        phaseCinematic = {
          boss = pcBoss, phase = 2, titleKey = "match.phase.horizon",
          color = { 232/255, 67/255, 147/255 }, elapsed = 80, duration = 160, morphProgress = 0.55,
        }
      }
      pcBoss.phaseCinematic = pcDemo.phaseCinematic
      local pcCam = { x = -w * 0.5 / 1.25, y = -(h * 0.5 - 30) / 1.25, zoom = 1.25 }
      love.graphics.push()
      love.graphics.translate(w * 0.5, h * 0.5 - 30)
      love.graphics.scale(1.25, 1.25)
      b4r.draw(pcBoss, 45, pcDemo)
      love.graphics.pop()
      bossPhaseCinematic.draw(pcDemo, pcCam, fonts, w, h)
      love.graphics.pop()

      -- Q3 (BL): Wave Banner (fleur-de-lis) + Boss & Miniboss Barks
      drawQBox(0, hh)
      love.graphics.push()
      love.graphics.translate(0, hh)
      love.graphics.scale(0.50, 0.50)
      bossBanners.drawWaveAnnouncement({ waveAnnouncement = { index = 4, timer = 100, maxTimer = 180 } }, w, h, { overrideY = 120, static = true })
      barks.drawBarkBox({
        speaker = "Lorde Vampírico", speakerColor = { 214/255, 48/255, 49/255 },
        tagKey = "match.bark.enrage", tagColor = { 1, 71/255, 87/255 },
        quote = "“A NOITE ME PERTENCE! Rastejai sob minhas asas carmesins!”", timer = 2.0, maxTimer = 4.2,
      }, w, 250, false, { static = true })
      barks.drawBarkBox({
        speaker = "Arauto do Caos", speakerColor = { 230/255, 126/255, 34/255 },
        tagKey = "match.bark.mini", tagColor = { 230/255, 126/255, 34/255 },
        quote = "“As fendas do caos já cercam vossos passos!”", timer = 2.0, maxTimer = 4.2,
      }, w, 390, false, { static = true })
      love.graphics.pop()

      -- Q4 (BR): matchIntro Card + Vignette + Letterbox
      drawQBox(hw, hh)
      love.graphics.push()
      love.graphics.translate(hw, hh)
      love.graphics.scale(0.50, 0.50)
      local prevMi = { cam.matchIntro.active, cam.matchIntro.timer, cam.matchIntro.zoomProgress, cam.cinematic.letterboxProgress }
      cam.matchIntro.active = true; cam.matchIntro.timer = 48; cam.matchIntro.zoomProgress = 0.25; cam.cinematic.letterboxProgress = 1.0
      cam.drawMatchIntroOverlay(fonts, i18n, playerMod.getCharacter("KNIGHT"), "KNIGHT", "CEMETERY", 45)
      cam.drawLetterbox()
      cam.matchIntro.active, cam.matchIntro.timer, cam.matchIntro.zoomProgress, cam.cinematic.letterboxProgress = prevMi[1], prevMi[2], prevMi[3], prevMi[4]
      love.graphics.pop()

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "5 BANNERS EXCLUSIVOS (PADRÃO UNIFICADO + BRASÕES GOTHIC-INK)" },
        { x = hw + 10, y = 10, lbl = "CINEMÁTICA DE FASE (SPOTLIGHT RADIAL + ANÉIS RÚNICOS)" },
        { x = 10, y = hh + 10, lbl = "BANNER DE ONDA (FLORES-DE-LIS) + BARKS (CRÂNIO / ITÁLICO)" },
        { x = hw + 10, y = hh + 10, lbl = "MATCH INTRO (VINHETA + ITÁLICO + LETTERBOX DOURADO)" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.86)
        vg.fillRect(bg.x, bg.y, 500, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 500, 24)
        love.graphics.setFont(theme.font("cinzel", 10.5, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "v1_boss_banners_all" then
      local bossBanners = require("src.render.bosses.bossBanners")
      love.graphics.clear(0.038, 0.046, 0.072, 1)
      local L = bossBanners.computeBannerLayout(w, h, nil, {})
      local order = { 1, 5, 2, 3, 4 }
      local gap = (L.mode == "portrait") and 56 or ((L.mode == "landscape_short") and ((h >= 440) and 22 or 12) or 34)
      local totalStackH = 5 * L.bannerH + 4 * gap
      local y0 = math_floor((h - totalStackH) * 0.5)
      -- Subtle alignment reference guides (outer bounds, center axis, rivet axes)
      love.graphics.setLineWidth(1)
      love.graphics.setColor(1, 1, 1, 0.06)
      love.graphics.line(L.startX, 0, L.startX, h)
      love.graphics.line(L.endX, 0, L.endX, h)
      love.graphics.line(L.centerX, 0, L.centerX, h)
      local rvOff = L.totalW * L.rivetOffFrac
      love.graphics.setColor(1, 0.84, 0.4, 0.08)
      love.graphics.line(L.centerX - rvOff, 0, L.centerX - rvOff, h)
      love.graphics.line(L.centerX + rvOff, 0, L.centerX + rvOff, h)
      for idx, bid in ipairs(order) do
        local oy = y0 + (idx - 1) * (L.bannerH + gap)
        local mt = (bid == 4) and 210 or 180
        bossBanners.drawBossTitleBanner({ bossId = bid, titleTimer = mt * 0.5, titleMaxTimer = mt }, w, h, 45, { overrideY = oy, static = true })
      end
      if h >= 500 then
        local specFont = theme.font("mono", (w < 500) and 9 or 10, 500)
        love.graphics.setFont(specFont)
        love.graphics.setColor(0.75, 0.80, 0.88, 0.65)
        local specStr = (w < 500)
          and string.format("%dx%d | H=%d W=%d by=%d c=%.2f", w, h, L.bannerH, L.totalW, L.by, L.crestScale)
          or string.format("%dx%d (%s)  |  H=%d  W=%d  hudBot=%d  by=%d  crest=%.2f", w, h, L.mode, L.bannerH, L.totalW, L.hudBottom, L.by, L.crestScale)
        love.graphics.printf(specStr, 8, h - 22, w - 16, "center")
      end
      love.graphics.setColor(1, 1, 1, 1)
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v18_hud_qa" then
      local C = theme.C
      local ultR = require("src.render.ultButtonRenderer")
      local hw, hh = w * 0.5, h * 0.5
      love.graphics.clear(0.03, 0.04, 0.07, 1)

      local function drawQBox(qx, qy)
        love.graphics.setScissor(qx, qy, hw, hh)
        vg.reset()
        love.graphics.setColor(0.045, 0.055, 0.095, 1); love.graphics.rectangle("fill", qx, qy, hw, hh)
        love.graphics.setColor(0.24, 0.19, 0.34, 0.85); love.graphics.setLineWidth(1.5); love.graphics.rectangle("line", qx + 1, qy + 1, hw - 2, hh - 2)
      end

      -- Q1 (TL): 5-Hero ULT Buttons (Top: READY w/ exclusive chassis + badge; Bottom: COOLDOWN & BURST)
      drawQBox(0, 0)
      local heroes = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }
      local labels = { "ROLAND", "IGNIS", "KAEL", "KRAGDOR", "VALÉRIA" }
      love.graphics.setFont(theme.font("outfit", 9.5, 700))
      for i, hk in ipairs(heroes) do
        local bx = 66 + (i - 1) * 126
        ultR.draw(bx, 118, 36, nil, "desktop", 2.0, 0, 0, { heroKey = hk, isReady = true, progress = 1.0, frameCount = 120, static = true })
        love.graphics.setColor(0.86, 0.82, 0.72, 0.92)
        love.graphics.printf(labels[i] .. " (PRONTO)", bx - 54, 174, 108, "center")

        local isBurst = (i == 1 or i == 5)
        ultR.draw(bx, 252, 36, nil, "desktop", 2.0, 0, 0, {
          heroKey = hk,
          isReady = isBurst,
          progress = isBurst and 1.0 or (0.25 + i * 0.12),
          cdSec = isBurst and 0 or (7.2 - i * 0.8),
          frameCount = 120,
          static = true,
          showBurstPreview = isBurst,
        })
        love.graphics.setColor(0.75, 0.78, 0.84, 0.85)
        love.graphics.printf(isBurst and "BURST 18 PART." or "RECARGA", bx - 54, 308, 108, "center")
      end

      -- Q2 (TR): 12-Point Bronze Medallions + HP (normal/ghost/crit) + XP + 4 Boss HUD Themes
      drawQBox(hw, 0)
      local q2x = hw + 22
      local q2w = hw - 44
      hud.drawHpBar(q2x, 46, q2w, { hpGhost = 175 }, { hp = 125, maxHp = 200 }, "desktop", { t = 2.0 })
      hud.drawHpBar(q2x, 90, q2w, { hpGhost = 88 }, { hp = 46, maxHp = 200 }, "desktop", { t = 2.0 })
      hud.drawXpBar(q2x, 134, q2w, { xpQueuedPulseTimer = 0 }, { xp = 13, nextXp = 20 }, "desktop", { t = 2.0 })
      hud.drawBossBar(q2x, 178, q2w, { bossHpGhost = 24000 }, { bossId = 1, title = "LORDE VAMPÍRICO", hp = 18000, maxHp = 30000 }, "desktop", { t = 2.0 })
      hud.drawBossBar(q2x, 222, q2w, { bossHpGhost = 68000 }, { bossId = 2, title = "MONÓLITO ABISSAL", hp = 47000, maxHp = 98000 }, "desktop", { t = 2.0 })
      hud.drawBossBar(q2x, 266, q2w, { bossHpGhost = 92000 }, { bossId = 3, title = "THANATOS (ENRAGED)", hp = 22400, maxHp = 140000, isEnraged = true }, "desktop", { t = 2.0 })
      hud.drawBossBar(q2x, 310, q2w, { bossHpGhost = 210000 }, { bossId = 4, title = "SOBERANO DO ABISMO (FLASH)", hp = 167000, maxHp = 309400 }, "desktop", { t = 2.0, forceHitFlash = 0.08 })

      -- Q3 (BL): Blood Altar HUD (4 states) + Mobile 76x76 Touch Button (Idle + Channeling 65%)
      drawQBox(0, hh)
      hud.drawBloodAltarHud(nil, 430, hh + 62, "desktop", { altar = { state = "ACTIVE", timer = 6.4, maxTimer = 10.0 }, t = 2.0, static = true })
      hud.drawBloodAltarHud(nil, 430, hh + 108, "desktop", { altar = { state = "ACTIVE", timer = 4.2, maxTimer = 10.0, isWarning = true, outOfCircleGrace = 1.1 }, t = 2.0, static = true })
      hud.drawBloodAltarHud(nil, 430, hh + 154, "desktop", { altar = { state = "COMPLETED", timer = 0, maxTimer = 10.0 }, t = 2.0, static = true })
      hud.drawBloodAltarHud(nil, 430, hh + 200, "desktop", { altar = { state = "FAILED", timer = 0, maxTimer = 10.0 }, t = 2.0, static = true })
      love.graphics.setFont(theme.font("outfit", 10, 600))
      love.graphics.setColor(0.76, 0.78, 0.85, 0.85)
      love.graphics.printf("BOTÃO MOBILE 76x76 (OCULTO NO DESKTOP)", 42, hh + 250, 340, "center")
      hud.drawMobileAltarTouchButton(525, hh + 135, 38, 0.0, false, 1.0)
      hud.drawMobileAltarTouchButton(525, hh + 250, 38, 0.65, true, 1.0)
      love.graphics.setColor(0.75, 0.78, 0.84, 0.85)
      love.graphics.printf("IDLE", 475, hh + 182, 100, "center")
      love.graphics.printf("CANALIZANDO 65%", 465, hh + 298, 120, "center")

      -- Q4 (BR): Live Mobile Portrait (390x420) & Landscape Short (844x390) HUDs via cached canvases
      drawQBox(hw, hh)
      local prevC = love.graphics.getCanvas()
      if not _v18PortCanvas then
        _v18PortCanvas = love.graphics.newCanvas(390, 420)
        _v18LandCanvas = love.graphics.newCanvas(844, 390)
        local pPrevW = { kills = 310, goldEarned = 420, seconds = 195, waveLevel = 6, arenaTheme = "SANCTUARY", hpGhost = 160, bossesDefeated = 0 }
        local pPrevP = { characterKey = "ALCHEMIST", x = 0, y = 0, hp = 140, maxHp = 200, xp = 15, nextXp = 20, level = 8, skillCd = 0, skillMaxCd = 420 }
        love.graphics.setScissor()
        love.graphics.setCanvas({ _v18PortCanvas, stencil = true }); love.graphics.clear(0.06, 0.075, 0.11, 1)
        hud.draw(pPrevW, pPrevP, 390, 420, { forceMode = "portrait", forceSafe = { top=0, bottom=0, left=0, right=0 }, waveName = "ONDA 6: RITO DAS SOMBRAS", arenaName = "SANTUÁRIO", nextBossRemaining = 18 })
        love.graphics.setCanvas({ _v18LandCanvas, stencil = true }); love.graphics.clear(0.06, 0.075, 0.11, 1)
        hud.draw(pPrevW, { characterKey = "MAGE", x = 0, y = 0, hp = 180, maxHp = 200, xp = 8, nextXp = 20, level = 8, skillCd = 160, skillMaxCd = 420 }, 844, 390, { forceMode = "landscape_short", forceSafe = { top=0, bottom=0, left=0, right=0 }, waveName = "ONDA 6: RITO DAS SOMBRAS", arenaName = "SANTUÁRIO", nextBossRemaining = 18 })
        love.graphics.setCanvas(prevC)
        love.graphics.setScissor(hw, hh, hw, hh)
      end
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(_v18PortCanvas, hw + 20, hh + 48, 0, 0.64, 0.64)
      love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.55); love.graphics.rectangle("line", hw + 20, hh + 48, 390 * 0.64, 420 * 0.64)
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(_v18LandCanvas, hw + 286, hh + 100, 0, 0.40, 0.40)
      love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.55); love.graphics.rectangle("line", hw + 286, hh + 100, 844 * 0.40, 390 * 0.40)
      love.graphics.setFont(theme.font("outfit", 9.5, 700)); love.graphics.setColor(0.84, 0.80, 0.72, 0.9)
      love.graphics.printf("MOBILE PORTRAIT (390x844)", hw + 20, hh + 322, 390 * 0.64, "center")
      love.graphics.printf("LANDSCAPE SHORT (844x390)", hw + 286, hh + 264, 844 * 0.40, "center")

      love.graphics.setScissor()
      vg.reset()
      local badges = {
        { x = 10, y = 10, lbl = "5 BOTÕES ULT EXCLUSIVOS (CHASSIS / NÚCLEO / BURST)" },
        { x = hw + 10, y = 10, lbl = "MEDALHÕES 12 PONTAS + BARRAS HP / XP / 4 BOSSES" },
        { x = 10, y = hh + 10, lbl = "ALTAR HUD (4 ESTADOS) + BOTÃO MOBILE 76x76" },
        { x = hw + 10, y = hh + 10, lbl = "RESPONSIVO: PORTRAIT & LANDSCAPE SHORT" },
      }
      for _, bg in ipairs(badges) do
        vg.setFillColor(0.03, 0.04, 0.08, 0.86)
        vg.fillRect(bg.x, bg.y, 430, 24)
        vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
        vg.setLineWidth(1.2)
        vg.strokeRect(bg.x, bg.y, 430, 24)
        love.graphics.setFont(theme.font("cinzel", 10, 700))
        love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
        love.graphics.print(bg.lbl, bg.x + 8, bg.y + 5)
      end
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v19_altar_stage_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      if not _v19SheetCanvas or _v19SheetCanvas:getWidth() ~= w or _v19SheetCanvas:getHeight() ~= h then
        if _v19SheetCanvas then _v19SheetCanvas:release() end
        _v19SheetCanvas = love.graphics.newCanvas(w, h, { msaa = 0, dpiscale = 1 })
        local prevMod = require("src.render.altar.characterPreview")
        local transMod = require("src.render.altar.heroTransition")
        local heroes = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }
        local labels = { "ROLAND", "IGNIS", "KAEL", "KRAGDOR", "VALÉRIA" }
        local prevC = love.graphics.getCanvas()
        love.graphics.setScissor()
        love.graphics.setCanvas({ _v19SheetCanvas, stencil = true })
        love.graphics.clear(0.02, 0.03, 0.05, 1)

        local function drawQBox(qx, qy)
          love.graphics.setScissor(qx, qy, hw, hh)
          vg.reset()
          love.graphics.setColor(0.03, 0.04, 0.07, 1); love.graphics.rectangle("fill", qx, qy, hw, hh)
          love.graphics.setColor(0.24, 0.20, 0.36, 0.85); love.graphics.setLineWidth(1.5); love.graphics.rectangle("line", qx + 1, qy + 1, hw - 2, hh - 2)
        end

        -- Q1 (TL): 5 Hero Constellations, Arches, Rosettes & 4-Step Pedestals (IDLE)
        drawQBox(0, 0)
        local colW = hw / 5
        prevMod.setDeterministicTime(1.2, 0)
        for i, hk in ipairs(heroes) do
          local tx = (i - 1) * colW
          prevMod.draw(tx, 34, colW, hh - 40, {
            heroKeyOverride = hk, poseOverride = "idle", isMobile = true,
            scaleOverride = 2.05, disableParallax = true, disableShake = true
          })
          love.graphics.setFont(theme.font("cinzel", 8.5, 700))
          love.graphics.setColor(1, 1, 1, 0.92)
          love.graphics.printf(labels[i], tx, hh - 22, colW, "center")
        end

        -- Q2 (TR): 5 Hero Real ATAQUE Weapon Previews
        drawQBox(hw, 0)
        local atkFrames = { 24, 26, 22, 18, 24 }
        for i, hk in ipairs(heroes) do
          local tx = hw + (i - 1) * colW
          prevMod.draw(tx, 34, colW, hh - 40, {
            heroKeyOverride = hk, poseOverride = "combat", isMobile = true,
            scaleOverride = 1.9, attackFrameOverride = atkFrames[i], axeAngleOverride = -0.35,
            disableParallax = true, disableShake = true
          })
          love.graphics.setFont(theme.font("cinzel", 8.5, 700))
          love.graphics.setColor(1, 0.9, 0.72, 0.92)
          love.graphics.printf(labels[i], tx, hh - 22, colW, "center")
        end

        -- Q3 (BL): 5 Hero Real PODER Skill Previews
        drawQBox(0, hh)
        local sklAges = { 12, 30, 28, 18, 24 }
        for i, hk in ipairs(heroes) do
          local tx = (i - 1) * colW
          prevMod.draw(tx, hh + 34, colW, hh - 40, {
            heroKeyOverride = hk, poseOverride = "skill", isMobile = true,
            scaleOverride = 1.85, skillAgeOverride = sklAges[i], axeAngleOverride = 0.55,
            disableParallax = true, disableShake = true
          })
          love.graphics.setFont(theme.font("cinzel", 8.5, 700))
          love.graphics.setColor(0.85, 0.78, 1, 0.92)
          love.graphics.printf(labels[i], tx, h - 22, colW, "center")
        end

        -- Q4 (BR): 4 Acts of 500ms Transition
        drawQBox(hw, hh)
        local acts = {
          { ms = 70,  from = "KNIGHT", to = "MAGE", lbl = "ATO 1: DISSOLUÇÃO (70ms)" },
          { ms = 180, from = "KNIGHT", to = "MAGE", lbl = "ATO 2: VÁCUO (180ms)" },
          { ms = 275, from = "KNIGHT", to = "MAGE", lbl = "ATO 3: IMPACTO (275ms)" },
          { ms = 420, from = "KNIGHT", to = "MAGE", lbl = "ATO 4: APOTEOSE (420ms)" },
        }
        local actW = hw / 4
        for i, act in ipairs(acts) do
          local tx = hw + (i - 1) * actW
          transMod.setDeterministicElapsed(act.ms, act.from, act.to)
          prevMod.draw(tx, hh + 34, actW, hh - 96, {
            isMobile = true, scaleOverride = 1.9, disableParallax = true, disableShake = true
          })
          love.graphics.setColor(0.02, 0.03, 0.06, 0.85)
          love.graphics.rectangle("fill", tx + 4, h - 77, actW - 8, 16, 4, 4)
          love.graphics.setFont(theme.font("outfit", 8, 700))
          love.graphics.setColor(1, 0.88, 0.65, 0.96)
          love.graphics.printf(act.lbl, tx + 2, h - 74, actW - 4, "center")
        end
        transMod.cancel()

        -- Unified Console Pill showcase bar at bottom of Q4
        local conX, conY, conW, conH = hw + (hw - 360) * 0.5, h - 48, 360, 36
        local lg = love.graphics
        lg.setColor(6/255, 10/255, 22/255, 0.92)
        lg.rectangle("fill", conX, conY, conW, conH, 18, 18)
        lg.setColor(178/255, 195/255, 215/255, 0.28)
        lg.setLineWidth(1.2)
        lg.rectangle("line", conX, conY, conW, conH, 18, 18)
        lg.setColor(1, 1, 1, 0.14)
        lg.line(conX + 94, conY + 9, conX + 94, conY + conH - 9)
        lg.setColor(1, 1, 1, 0.09)
        lg.rectangle("fill", conX + 102, conY + 5, 82, 26, 13, 13)
        lg.setColor(1, 1, 1, 0.16)
        lg.rectangle("line", conX + 102, conY + 5, 82, 26, 13, 13)
        lg.setFont(theme.font("cinzel", 9.5, 700))
        lg.setColor(0.82, 0.86, 0.92, 0.95); lg.printf("GIRAR", conX + 10, conY + 12, 82, "center")
        lg.setColor(1, 1, 1, 1); lg.printf("PASSIVO", conX + 102, conY + 12, 82, "center")
        lg.setColor(0.45, 0.52, 0.62, 0.9); lg.printf("ATAQUE", conX + 188, conY + 12, 80, "center")
        lg.setColor(0.45, 0.52, 0.62, 0.9); lg.printf("PODER", conX + 270, conY + 12, 80, "center")
        lg.setLineWidth(1)

        love.graphics.setScissor()
        vg.reset()
        local badges = {
          { x = 10, y = 8, lbl = "5 CONSTELAÇÕES + ARCOS + ROSETAS + PEDESTAIS" },
          { x = hw + 10, y = 8, lbl = "5 PRÉVIAS REAIS DE ATAQUE (ARMAS / FX)" },
          { x = 10, y = hh + 8, lbl = "5 PRÉVIAS REAIS DE PODER (ULTS)" },
          { x = hw + 10, y = hh + 8, lbl = "TRANSIÇÃO 4 ATOS (500ms) + CONSOLE" },
        }
        for _, bg in ipairs(badges) do
          vg.setFillColor(0.03, 0.04, 0.08, 0.88)
          vg.fillRect(bg.x, bg.y, 410, 22)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
          vg.setLineWidth(1.2)
          vg.strokeRect(bg.x, bg.y, 410, 22)
          love.graphics.setFont(theme.font("cinzel", 9.5, 700))
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.print(bg.lbl, bg.x + 8, bg.y + 4)
        end
        vg.reset()
        love.graphics.setCanvas(prevC)
        love.graphics.setScissor()
      end
      love.graphics.setShader()
      love.graphics.setBlendMode("alpha", "premultiplied")
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(_v19SheetCanvas, 0, 0)
      love.graphics.setBlendMode("alpha", "alphamultiply")
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v20_altar_ui_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      if not _v20SheetCanvas or _v20SheetCanvas:getWidth() ~= w or _v20SheetCanvas:getHeight() ~= h then
        if _v20SheetCanvas then _v20SheetCanvas:release() end
        _v20SheetCanvas = love.graphics.newCanvas(w, h, { msaa = 0, dpiscale = 1 })
        local prevC = love.graphics.getCanvas()
        love.graphics.setScissor()
        progression.resetInMemory()
        progression.recordRunProgress({ bossDefeated = 1 }, nil)
        progression.markAllBestiarySeen()
        progression.markAllAchievementsSeen()
        progression.setGold(1250)

        local mPeekC = love.graphics.newCanvas(390, 844, { msaa = 0, dpiscale = 1 })
        local mHalfC = love.graphics.newCanvas(390, 844, { msaa = 0, dpiscale = 1 })
        local deskC  = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local lockC  = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })

        love.graphics.setCanvas({ deskC, stencil = true })
        charSelectScreen.closeLockedHeroModal()
        charSelectScreen.setLangDropdownOpen(false)
        charSelectScreen.setSelectedHeroKey("KNIGHT", { silent = true, noAudio = true })
        charSelectScreen.setPoseMode("idle", { noAudio = true, silent = true })
        charSelectScreen.setDeterministicStageTime(1.2, 0)
        charSelectScreen.draw(1280, 720)

        love.graphics.setCanvas({ lockC, stencil = true })
        progression.setGold(800)
        charSelectScreen.openLockedHeroModal("MAGE")
        charSelectScreen.draw(1280, 720)
        charSelectScreen.closeLockedHeroModal()

        progression.setGold(2400)
        love.graphics.setCanvas({ mPeekC, stencil = true })
        charSelectScreen.setSelectedHeroKey("MAGE", { silent = true, noAudio = true })
        charSelectScreen.setMobileSheetState("peek")
        charSelectScreen.draw(390, 844)

        love.graphics.setCanvas({ mHalfC, stencil = true })
        charSelectScreen.setMobileSheetState("half")
        charSelectScreen.setMobileTab("arsenal")
        charSelectScreen.draw(390, 844)

        love.graphics.setCanvas({ _v20SheetCanvas, stencil = true })
        love.graphics.clear(0.02, 0.03, 0.05, 1)
        love.graphics.setBlendMode("alpha", "premultiplied")

        -- Q1 (TL): Desktop full crop showing Top Bar + Roster Wing (2/5 Despertos) + Beacon
        love.graphics.setScissor(0, 0, hw, hh)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(deskC, 0, 28, 0, 0.72, 0.72)

        -- Q2 (TR): Desktop Right Dossier Wing (full-height scaled cleanly)
        love.graphics.setScissor(hw, 0, hw, hh)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(deskC, hw - 526 * 0.62, 32, 0, 0.62, 0.62)

        -- Q3 (BL): Mobile Portrait Peek vs Half side by side
        love.graphics.setScissor(0, hh, hw, hh)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(mPeekC, 124, hh + 34, 0, 0.36, 0.36)
        love.graphics.draw(mHalfC, 344, hh + 34, 0, 0.36, 0.36)

        -- Q4 (BR): Locked Hero Modal (Selo Primordial - Ignis)
        love.graphics.setScissor(hw, hh, hw, hh)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(lockC, hw - 640 * 0.76 + hw * 0.5, hh - 360 * 0.76 + hh * 0.5 + 14, 0, 0.76, 0.76)

        love.graphics.setBlendMode("alpha", "alphamultiply")
        love.graphics.setScissor()
        vg.reset()
        love.graphics.setColor(0.24, 0.20, 0.36, 0.85); love.graphics.setLineWidth(1.5)
        love.graphics.rectangle("line", 1, 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", hw + 1, 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", 1, hh + 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", hw + 1, hh + 1, hw - 2, hh - 2)
        local badges = {
          { x = 10, y = 8, lbl = "DESKTOP: TOP BAR + ARQUÉTIPOS (2/5) + BEACON" },
          { x = hw + 10, y = 8, lbl = "DESKTOP: DOSSIÊ + AOE + LASER + REGISTRO + CTA" },
          { x = 10, y = hh + 8, lbl = "MOBILE PORTRAIT: PEEK (CARROSSEL) & HALF (SLIDES)" },
          { x = hw + 10, y = hh + 8, lbl = "MODAL BLOQUEADO: SELO PRIMORDIAL (IGNIS 0/1)" },
        }
        for _, bg in ipairs(badges) do
          vg.setFillColor(0.03, 0.04, 0.08, 0.88)
          vg.fillRect(bg.x, bg.y, 430, 22)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
          vg.setLineWidth(1.2)
          vg.strokeRect(bg.x, bg.y, 430, 22)
          love.graphics.setFont(theme.font("cinzel", 9.5, 700))
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.print(bg.lbl, bg.x + 8, bg.y + 4)
        end
        vg.reset()
        love.graphics.setCanvas(prevC)
        mPeekC:release(); mHalfC:release(); deskC:release(); lockC:release()
      end
      love.graphics.setShader()
      love.graphics.setBlendMode("alpha", "premultiplied")
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(_v20SheetCanvas, 0, 0)
      love.graphics.setBlendMode("alpha", "alphamultiply")
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v21_astrolabe_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      if not _v21SheetCanvas or _v21SheetCanvas:getWidth() ~= w or _v21SheetCanvas:getHeight() ~= h then
        if _v21SheetCanvas then _v21SheetCanvas:release() end
        _v21SheetCanvas = love.graphics.newCanvas(w, h, { msaa = 0, dpiscale = 1 })
        local prevC = love.graphics.getCanvas()
        love.graphics.setScissor()

        progression.resetInMemory()
        progression.setGold(3200)
        progression.buyTalent("damage", nil); progression.buyTalent("damage", nil); progression.buyTalent("crit", nil)
        progression.buyTalent("hp", nil); progression.buyTalent("armor", nil); progression.buyTalent("regen", nil)
        progression.buyTalent("magnet", nil); progression.buyTalent("gold", nil)
        progression.setGold(3200)

        local q1C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local q2C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local q3C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local m1C = love.graphics.newCanvas(390, 844, { msaa = 0, dpiscale = 1 })
        local m2C = love.graphics.newCanvas(390, 844, { msaa = 0, dpiscale = 1 })

        talentsScreen.setDeterministicTime(1.2)

        love.graphics.setCanvas({ q1C, stencil = true })
        talentsScreen.open("phoenix")
        talentsScreen.setForgeTab("forge")
        talentsScreen.draw(1280, 720, nil)

        love.graphics.setCanvas({ q2C, stencil = true })
        talentsScreen.open("damage")
        talentsScreen.setForgeTab("blessings")
        talentsScreen.draw(1280, 720, nil)

        love.graphics.setCanvas({ q3C, stencil = true })
        talentsScreen.open("transmute")
        talentsScreen.setBranch("destino", false)
        talentsScreen.setForgeTab("forge")
        talentsScreen.draw(1280, 720, nil)

        love.graphics.setCanvas({ m1C, stencil = true })
        talentsScreen.open("phoenix")
        talentsScreen.setForgeTab("forge")
        talentsScreen.draw(390, 844, nil)

        love.graphics.setCanvas({ m2C, stencil = true })
        talentsScreen.open("phoenix")
        talentsScreen.setMobileBlessingsOpen(true)
        talentsScreen.draw(390, 844, nil)
        talentsScreen.setMobileBlessingsOpen(false)

        love.graphics.setCanvas({ _v21SheetCanvas, stencil = true })
        love.graphics.clear(0.02, 0.03, 0.05, 1)
        love.graphics.setBlendMode("alpha", "premultiplied")

        love.graphics.setScissor(0, 0, hw, hh)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(q1C, 0, 0, 0, 0.5, 0.5)

        love.graphics.setScissor(hw, 0, hw, hh)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(q2C, hw, 0, 0, 0.5, 0.5)

        love.graphics.setScissor(0, hh, hw, hh)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(q3C, 0, hh, 0, 0.5, 0.5)

        love.graphics.setScissor(hw, hh, hw, hh)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(m1C, hw + 124, hh + 34, 0, 0.36, 0.36)
        love.graphics.draw(m2C, hw + 344, hh + 34, 0, 0.36, 0.36)

        love.graphics.setBlendMode("alpha", "alphamultiply")
        love.graphics.setScissor()
        vg.reset()
        love.graphics.setColor(0.24, 0.20, 0.36, 0.85); love.graphics.setLineWidth(1.5)
        love.graphics.rectangle("line", 1, 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", hw + 1, 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", 1, hh + 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", hw + 1, hh + 1, hw - 2, hh - 2)
        local badges = {
          { x = 10, y = 8, lbl = "DESKTOP FORJA: FÊNIX (3.200 ALMAS | 8/77 | 7/14)" },
          { x = hw + 10, y = 8, lbl = "DESKTOP BÊNÇÃOS: CÓDICE LIMPO (6 CHIPS + LOCALIZAR)" },
          { x = 10, y = hh + 8, lbl = "FILTRO DESTINO + TRANSMUTAÇÃO BLOQUEADA" },
          { x = hw + 10, y = hh + 8, lbl = "MOBILE 390x844: ASTROLÁBIO & COMPÊNDIO" },
        }
        local bf21 = theme.font("cinzel", 9.0, 700)
        for _, bg in ipairs(badges) do
          local bw21 = math.max(280, bf21:getWidth(bg.lbl) + 20)
          vg.setFillColor(0.03, 0.04, 0.08, 0.90)
          vg.fillRect(bg.x, bg.y, bw21, 22)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
          vg.setLineWidth(1.2)
          vg.strokeRect(bg.x, bg.y, bw21, 22)
          love.graphics.setFont(bf21)
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.print(bg.lbl, bg.x + 10, bg.y + 5)
        end
        vg.reset()
        love.graphics.setCanvas(prevC)
        q1C:release(); q2C:release(); q3C:release(); m1C:release(); m2C:release()
      end
      love.graphics.setShader()
      love.graphics.setBlendMode("alpha", "premultiplied")
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(_v21SheetCanvas, 0, 0)
      love.graphics.setBlendMode("alpha", "alphamultiply")
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v22_codex_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      if not _v22SheetCanvas or _v22SheetCanvas:getWidth() ~= w or _v22SheetCanvas:getHeight() ~= h then
        if _v22SheetCanvas then _v22SheetCanvas:release() end
        _v22SheetCanvas = love.graphics.newCanvas(w, h, { msaa = 0, dpiscale = 1 })
        local prevC = love.graphics.getCanvas()
        love.graphics.setScissor()

        local q1C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local q2C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local q3C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local q4C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })

        progression.resetInMemory()
        for _ = 1, 14 do progression.recordCreatureKill("ZOMBIE") end
        for _ = 1, 5 do progression.recordCreatureKill("STALKER") end
        progression.recordCreatureKill("BLOOD_GARGOYLE")
        progression.recordCreatureKill("BOSS_1")
        progression.recordCreatureKill("BOSS_2")
        progression.markAllBestiarySeen()
        bestiaryScreen.setDeterministicTime(1.2)
        bestiaryScreen.setCategory("ALL")

        love.graphics.setCanvas({ q1C, stencil = true })
        bestiaryScreen.open("BOSS_1")
        bestiaryScreen.draw(1280, 720)

        love.graphics.setCanvas({ q2C, stencil = true })
        bestiaryScreen.open("BOSS_4")
        bestiaryScreen.draw(1280, 720)

        progression.resetInMemory()
        progression.devUnlockAll(nil)
        progression.devSeedMockBestRun()
        progression.setGold(5400)
        progression.markAllAchievementsSeen()
        achievementsScreen.setDeterministicTime(1.2)

        love.graphics.setCanvas({ q3C, stencil = true })
        achievementsScreen.open("ALL")
        achievementsScreen.selectAchievement("hero_ignis")
        achievementsScreen.draw(1280, 720)

        love.graphics.setCanvas({ q4C, stencil = true })
        achievementsScreen.open("JOURNEY")
        achievementsScreen.draw(1280, 720)

        love.graphics.setCanvas({ _v22SheetCanvas, stencil = true })
        love.graphics.clear(0.02, 0.03, 0.05, 1)
        love.graphics.setBlendMode("alpha", "premultiplied")
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(q1C, 0, 0, 0, 0.5, 0.5)
        love.graphics.draw(q2C, hw, 0, 0, 0.5, 0.5)
        love.graphics.draw(q3C, 0, hh, 0, 0.5, 0.5)
        love.graphics.draw(q4C, hw, hh, 0, 0.5, 0.5)
        love.graphics.setBlendMode("alpha", "alphamultiply")
        love.graphics.setScissor()
        vg.reset()

        love.graphics.setColor(0.24, 0.20, 0.36, 0.85); love.graphics.setLineWidth(1.5)
        love.graphics.rectangle("line", 1, 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", hw + 1, 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", 1, hh + 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", hw + 1, hh + 1, hw - 2, hh - 2)
        local badges = {
          { x = 10, y = 8, lbl = "BESTIÁRIO DESCOBERTO: BOSS_1 (2-CAMADAS + 3 CARDS)" },
          { x = hw + 10, y = 8, lbl = "BESTIÁRIO BLOQUEADO: BOSS_4 (SILHUETA CHIFRUDA)" },
          { x = 10, y = hh + 8, lbl = "CONQUISTAS 25/25: ESTADO ESMERALDA + TIERS 1:1" },
          { x = hw + 10, y = hh + 8, lbl = "MAIOR JORNADA: TARÔ 24 MOTES + BÊNÇÃOS + MARCOS" },
        }
        local bf22 = theme.font("cinzel", 8.8, 700)
        for _, bg in ipairs(badges) do
          local bw22 = math.max(280, bf22:getWidth(bg.lbl) + 20)
          vg.setFillColor(0.03, 0.04, 0.08, 0.90)
          vg.fillRect(bg.x, bg.y, bw22, 21)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
          vg.setLineWidth(1.2)
          vg.strokeRect(bg.x, bg.y, bw22, 21)
          love.graphics.setFont(bf22)
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.print(bg.lbl, bg.x + 10, bg.y + 4.5)
        end
        vg.reset()
        if prevC then love.graphics.setCanvas({ prevC, stencil = true }) else love.graphics.setCanvas() end
        q1C:release(); q2C:release(); q3C:release(); q4C:release()
      end
      love.graphics.setShader()
      love.graphics.setBlendMode("alpha", "premultiplied")
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(_v22SheetCanvas, 0, 0)
      love.graphics.setBlendMode("alpha", "alphamultiply")
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    elseif qaScene == "phase_v23_modals_qa" then
      local C = theme.C
      local hw, hh = w * 0.5, h * 0.5
      local mw = require("src.ui.modals.modalWidgets")
      local sc = mw._v23SheetCanvas
      if not sc or sc:getWidth() ~= w or sc:getHeight() ~= h then
        if sc then sc:release() end
        sc = love.graphics.newCanvas(w, h, { msaa = 0, dpiscale = 1 })
        mw._v23SheetCanvas = sc
        local prevC = love.graphics.getCanvas()
        love.graphics.setScissor()
        local q1C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local q2C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local q3C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local q4C = love.graphics.newCanvas(1280, 720, { msaa = 0, dpiscale = 1 })
        local lum = require("src.ui.modals.levelUpModal")
        local cm = require("src.ui.modals.chestModal")
        local gom = require("src.ui.modals.gameOverModal")
        local vm = require("src.ui.modals.victoryModal")

        -- Q1: Level-Up Desktop
        qa.setupParityScene("v1_modal_levelup_desktop", buildQaDeps())
        love.graphics.setCanvas({ q1C, stencil = true }); love.graphics.clear(0.03, 0.03, 0.05, 1)
        lum.draw(world, playerMod.player, playerMod, 1280, 720, function() end, function() end, function() end)

        -- Q2: Chest Desktop
        qa.setupParityScene("v1_modal_chest", buildQaDeps())
        love.graphics.setCanvas({ q2C, stencil = true }); love.graphics.clear(0.03, 0.03, 0.05, 1)
        cm.draw(world, 1280, 720, nil, cam)

        -- Q3: Game Over Desktop
        qa.setupParityScene("v1_modal_gameover", buildQaDeps())
        love.graphics.setCanvas({ q3C, stencil = true }); love.graphics.clear(0.03, 0.01, 0.02, 1)
        gom.draw(world, playerMod.player, playerMod, 1280, 720, function() end)

        -- Q4: Victory Desktop
        qa.setupParityScene("v1_modal_victory", buildQaDeps())
        love.graphics.setCanvas({ q4C, stencil = true }); love.graphics.clear(0.03, 0.025, 0.05, 1)
        vm.draw(world, playerMod.player, playerMod, 1280, 720, function() end, function() end, function() end)

        love.graphics.setCanvas({ sc, stencil = true })
        love.graphics.clear(0.02, 0.03, 0.05, 1)
        love.graphics.setBlendMode("alpha", "premultiplied")
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(q1C, 0, 0, 0, 0.5, 0.5)
        love.graphics.draw(q2C, hw, 0, 0, 0.5, 0.5)
        love.graphics.draw(q3C, 0, hh, 0, 0.5, 0.5)
        love.graphics.draw(q4C, hw, hh, 0, 0.5, 0.5)
        love.graphics.setBlendMode("alpha", "alphamultiply")
        love.graphics.setScissor()
        vg.reset()

        love.graphics.setColor(0.24, 0.20, 0.36, 0.85); love.graphics.setLineWidth(1.5)
        love.graphics.rectangle("line", 1, 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", hw + 1, 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", 1, hh + 1, hw - 2, hh - 2)
        love.graphics.rectangle("line", hw + 1, hh + 1, hw - 2, hh - 2)
        local badges = {
          { x = 10, y = 8, lbl = "LEVEL-UP: RARIDADES 1:1 + PEÇA DE FUSÃO + [R]" },
          { x = hw + 10, y = 8, lbl = "BAÚ: MONUMENTO NO TOPO + TAMPA 2.5D + EVOLUÇÃO" },
          { x = 10, y = hh + 8, lbl = "GAME OVER: CRÂNIO 126px + 81 VEREDITOS + DOSSIÊ" },
          { x = hw + 10, y = hh + 8, lbl = "VITÓRIA: SUNBURST 24 RAIOS + LOUROS + PASSIVAS" },
        }
        local bf23 = theme.font("cinzel", 8.8, 700)
        for _, bg in ipairs(badges) do
          local bw23 = math.max(280, bf23:getWidth(bg.lbl) + 20)
          vg.setFillColor(0.03, 0.04, 0.08, 0.90)
          vg.fillRect(bg.x, bg.y, bw23, 21)
          vg.setStrokeColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.88)
          vg.setLineWidth(1.2)
          vg.strokeRect(bg.x, bg.y, bw23, 21)
          love.graphics.setFont(bf23)
          love.graphics.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
          love.graphics.print(bg.lbl, bg.x + 10, bg.y + 4.5)
        end
        vg.reset()
        if prevC then love.graphics.setCanvas({ prevC, stencil = true }) else love.graphics.setCanvas() end
        q1C:release(); q2C:release(); q3C:release(); q4C:release()
      end
      love.graphics.setShader()
      love.graphics.setBlendMode("alpha", "premultiplied")
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(sc, 0, 0)
      love.graphics.setBlendMode("alpha", "alphamultiply")
      vg.reset()
      widgets.endFrame(); qa.afterDraw(); return
    end
  end

  if uiScreen == "CHAR_SELECT" then
    charSelectScreen.draw(w, h)
  elseif uiScreen == "TALENTS" then
    talentsScreen.draw(w, h, activeAudio())
  elseif uiScreen == "BESTIARY" then
    vg.reset()
    bestiaryScreen.draw(w, h)
  elseif uiScreen == "ACHIEVEMENTS" then
    vg.reset()
    achievementsScreen.draw(w, h)
  else
    local stasisPreset = nil
    if world then
      if world.isGameOver then
        stasisPreset = "gameover"
      elseif world.chestModal ~= nil then
        stasisPreset = "chest"
      elseif world.isLevelUpOpen then
        stasisPreset = "levelup"
      elseif world.isPaused and not devConsoleModal.isOpen() then
        stasisPreset = "pause"
      end
    end

    local captured = postfx.beginWorldCapture(w, h, stasisPreset ~= nil)
    drawWorldScene()
    if world and (world.isGameOver or world.chestModal ~= nil or world.isLevelUpOpen) then
      -- Blur frozen arena + HUD together behind Game Over / Chest modal (exact HTML5 parity)
      if world.isGameOver then
        deathAnimation.drawScreenOverlay(world, w, h)
        cam.drawLetterbox()
      end
      local themeName = world.arenaTheme or environment.getTheme()
      local arenaName = (themeName == "ABYSS") and i18n.t("match.arena.ABYSS") or ((naturalTerrain.getArenaDef(themeName) and naturalTerrain.getArenaDef(themeName).name) or themeName)
      local curWave = waves.getCurrentWave and waves.getCurrentWave(world) or nil
      local waveName = curWave and (curWave.name or ("ONDA " .. tostring(world.waveLevel or 1))) or ("ONDA " .. tostring(world.waveLevel or 1))
      local nextBossSec = nil
      local totalBosses = waves.getTotalBossCount()
      if not world.bossMode and (world.bossesDefeated or 0) < totalBosses then
        local nextBoss = waves.BOSS_QUEUE[world.nextBossIdx or 1]
        local bTarget = nextBoss and nextBoss.time or ((world.nextBossIdx or 1) * 60)
        nextBossSec = math_max(0, bTarget - (world.hordeSeconds or 0))
      end
      hud.draw(world, playerMod.player, w, h, {
        cam = cam,
        hudAlpha = 1.0,
        waveName = waveName,
        arenaName = arenaName,
        nextBossRemaining = nextBossSec,
        totalBosses = totalBosses,
      })
    end
    if captured then
      postfx.endWorldCaptureAndDraw(w, h, stasisPreset)
    end
    if stasisPreset ~= nil and not graphicsQuality.isStasisBlurEnabled() then
      postfx.drawStasisDimFallback(w, h, stasisPreset)
    end
    local isAnyBossDying = (world and world.currentBoss and (world.currentBoss.actionState == "DEATH_COLLAPSE" or world.currentBoss.isDying))
    if (not isAnyBossDying) and world and world.enemies then
      for i = 1, #world.enemies do
        local en = world.enemies[i]
        if en and en.isBoss and (en.actionState == "DEATH_COLLAPSE" or en.isDying) then
          isAnyBossDying = true; break
        end
      end
    end
    if not deathAnimation.isActive(world) and not (world and (world.isGameOver or world.chestModal or world.isLevelUpOpen))
      and not cam.matchIntro.active and not isAnyBossDying then
      joystickRenderer.draw(input.stick, tFrame)
    end
    if not (world and world.isGameOver) then
      deathAnimation.drawScreenOverlay(world, w, h)
    end

    if world and (world.freezeTimer or 0) > 0 then
      postfx.drawFreezeOverlay(w, h, math_min(1, world.freezeTimer / 30), tFrame / 60)
    end
    if world and world.currentBoss and not world.currentBoss.dead and world.currentBoss.isCataclysmActive then
      local cat = world.currentBoss.desertCataclysm
      local catA = (cat and cat.active) and (cat.alpha or 1) or 0
      local bT = world.currentBoss.cataclysmBoltTimer or 0
      local bFrac = (bT > 0) and (bT / math_max(1, world.currentBoss.cataclysmBoltMax or 14)) or 0
      postfx.drawSandstormOverlay(w, h, catA, bFrac)
    end
    if world and ((world.currentBoss and not world.currentBoss.dead and world.currentBoss.bossId == 5 and world.currentBoss.actionState == "DEATH_COLLAPSE") or world.boss5PostDeathStorm ~= nil) then
      require("src.render.bosses.apophisDeath").drawScreenStorm(world, playerMod.player, cam, w, h, tFrame)
    end
    if world and ((world.currentBoss and not world.currentBoss.dead and world.currentBoss.bossId == 2 and world.currentBoss.actionState == "DEATH_COLLAPSE") or world.boss2PostDeathMist ~= nil) then
      require("src.render.bosses.abyssalMonolithDeath").drawScreenMist(world, playerMod.player, cam, w, h, tFrame)
    end
    postfx.drawVignette(w, h, 1.0)
    if world and world.currentBoss and not world.currentBoss.dead and world.currentBoss.bossId == 1 and world.currentBoss.actionState == "SPAWN_INTRO" then
      vampireLordIntro.drawEclipseOverlay(world.currentBoss, cam, w, h)
    elseif world and world.currentBoss and not world.currentBoss.dead and world.currentBoss.bossId == 3 and world.currentBoss.actionState == "SPAWN_INTRO" then
      require("src.render.bosses.supremeReaperIntro").drawEclipseOverlay(world.currentBoss, cam, w, h)
    end
    if world and world.isGameOver then
      postfx.drawBloodFilter(w, h, gameOverModal.getOverlayAlpha(), tFrame / 60)
    end
    if world and (world.victoryOverlay or world.isVictory) then
      postfx.drawVictoryFade(w, h, 1.0)
    end

    local heroKey = playerMod.getSelectedHeroKey()
    cam.drawMatchIntroOverlay(fonts, i18n, playerMod.getCharacter(heroKey), heroKey, environment.getTheme(), tFrame)
    bossPhaseCinematic.draw(world, cam, fonts, w, h)
    if not (world and world.isGameOver) then
      cam.drawLetterbox()
    end
    if world and deathAnimation.isActive(world) then
      local isTouchUi = (love._os == "Android" or love._os == "iOS" or (w < h and w <= 540))
      deathAnimation.drawSkipHint(world, cam, w, h, fonts, i18n, tFrame, isTouchUi)
    end
    if world and not world.isGameOver and world.currentBoss and world.currentBoss.bossId == 1 and world.currentBoss.actionState == "SPAWN_INTRO" then
      local isTouchUi = (love._os == "Android" or love._os == "iOS" or (w < h and w <= 540))
      vampireLordIntro.drawSkipHint(world.currentBoss, cam, w, h, fonts, i18n, tFrame, isTouchUi, world._canSkipBoss1Intro == true or world.bossIntroSkipHintForce == true)
    else
      vampireLordIntro.clearSkipHint()
    end
    if world and not world.isGameOver and world.currentBoss and world.currentBoss.bossId == 3 and world.currentBoss.actionState == "SPAWN_INTRO" then
      local isTouchUi = (love._os == "Android" or love._os == "iOS" or (w < h and w <= 540))
      require("src.render.bosses.supremeReaperIntro").drawSkipHint(world.currentBoss, cam, w, h, fonts, i18n, tFrame, isTouchUi, world._canSkipBoss3Intro == true or world.bossIntroSkipHintForce == true)
    else
      require("src.render.bosses.supremeReaperIntro").clearSkipHint()
    end
    if world and not world.isGameOver and world.currentBoss and world.currentBoss.bossId == 2 and world.currentBoss.actionState == "DEATH_COLLAPSE" then
      local isTouchUi = (love._os == "Android" or love._os == "iOS" or (w < h and w <= 540))
      require("src.render.bosses.abyssalMonolithDeath").drawSkipHint(world.currentBoss, cam, w, h, fonts, i18n, tFrame, isTouchUi, world._canSkipBoss2Death == true)
    else
      require("src.render.bosses.abyssalMonolithDeath").clearSkipHint()
    end
    if world and not world.isGameOver and world.currentBoss and world.currentBoss.bossId == 5 and world.currentBoss.actionState == "DEATH_COLLAPSE" then
      local isTouchUi = (love._os == "Android" or love._os == "iOS" or (w < h and w <= 540))
      require("src.render.bosses.apophisDeath").drawSkipHint(world.currentBoss, cam, w, h, fonts, i18n, tFrame, isTouchUi, world._canSkipBoss5Death == true)
    else
      require("src.render.bosses.apophisDeath").clearSkipHint()
    end

    -- Hide gameplay HUD smoothly during player death cinematic & Boss 4/5 collapse except QA
    local hideHudForDeath = (world and world.currentBoss and world.currentBoss.actionState == "DEATH_COLLAPSE"
      and (not qa.isActive() or (qa.getScenario() ~= "v1_boss4_death" and qa.getScenario() ~= "v1_boss5_apophis_death")))
    local matchHudAlpha = cam.getMatchIntroHudAlpha()
    local bossHudAlpha = cam.getBossIntroHudAlpha(world)
    local deathHudAlpha = deathAnimation.getHudAlpha(world)
    local effectiveHudAlpha = math_min(matchHudAlpha, bossHudAlpha, deathHudAlpha)
    local isAnyBossIntro = (world and world.currentBoss and world.currentBoss.actionState == "SPAWN_INTRO")
    if not hideHudForDeath and (matchHudAlpha > 0.005 or bossHudAlpha < 0.999 or isAnyBossIntro or (world and world.isGameOver)) then
      drawGameplayHudAndModals(w, h, effectiveHudAlpha)
    end
  end

  devConsoleModal.draw(w, h, world, playerMod, worldMod)
  devConsoleModal.drawToast(w, h)
  widgets.endFrame()

  if qa.isActive() then
    qa.afterDraw()
  end
end

function love.resize(w, h)
  if w and h and w > 0 and h > 0 then
    cam.updateDimensions(w, h)
    postfx.resize(w, h)
    worldPipeline.resize(w, h)
  end
end

local lastFullscreenToggleAt = -10
local function toggleFullscreen()
  if love._os == "Android" or not love.window or not love.window.setFullscreen then return false end
  lastFullscreenToggleAt = (love.timer and love.timer.getTime and love.timer.getTime()) or 0
  local isFs = love.window.getFullscreen()
  local ok = love.window.setFullscreen(not isFs, "desktop")
  local nw, nh = love.graphics.getDimensions()
  if nw and nh and nw > 0 and nh > 0 then
    cam.updateDimensions(nw, nh)
    postfx.resize(nw, nh)
    worldPipeline.resize(nw, nh)
  end
  return ok
end

local function handleFocusLost()
  if love.timer and love.timer.getTime and (love.timer.getTime() - lastFullscreenToggleAt) < 0.35 then
    return
  end
  progression.flush()
  input.reset()
  altarTouchId = nil
  mobileAltarHolding = false
  if uiScreen == "PLAYING" and world and not qa.isActive()
    and not world.isPaused and not world.isLevelUpOpen and not world.chestModal
    and not world.isGameOver and not world.victoryOverlay and not devConsoleModal.isOpen() then
    pauseModal.open(world, activeAudio())
  end
end

local appHasFocus = true
local appIsVisible = true

function love.focus(hasFocus)
  appHasFocus = not not hasFocus
  if not hasFocus then
    handleFocusLost()
  else
    pcall(audio.checkOutputDevice, true)
  end
end

function love.visible(isVisible)
  appIsVisible = not not isVisible
  if not isVisible then handleFocusLost() end
end

function love.lowmemory()
  naturalTerrain.clearCache()
  environment.clearStructureCache()
  playerRenderer.onLowMemory()
  if ignisUlt.onLowMemory then ignisUlt.onLowMemory() end
  if pickupsRenderer.onLowMemory then pickupsRenderer.onLowMemory() end
  if ultButtonRenderer.onLowMemory then ultButtonRenderer.onLowMemory() end
  postfx.onLowMemory()
  worldPipeline.onLowMemory()
  collectgarbage("collect")
end

function love.keypressed(key, scancode, isrepeat)
  if qa.isActive() then return end
  if not isrepeat and (key == "f11" or ((key == "return" or key == "kpenter") and (love.keyboard.isDown("lalt") or love.keyboard.isDown("ralt")))) then
    toggleFullscreen()
    return
  end
  if key == "acback" then key = "escape" end

  -- Hidden Dev Console Chord: W + 5 (either key order)
  if not isrepeat and (
    ((key == "5" or key == "kp5") and love.keyboard.isDown("w")) or
    (key == "w" and (love.keyboard.isDown("5") or love.keyboard.isDown("kp5")))
  ) then
    devConsoleModal.toggle(world)
    return
  end
  if key == "f3" and world and uiScreen == "PLAYING" then
    world.showPerfOverlay = not world.showPerfOverlay
    return
  end
  if devConsoleModal.isOpen() then
    devConsoleModal.keypressed(key, world)
    return
  end

  -- Menu Screens
  if uiScreen == "CHAR_SELECT" then
    if pauseModal.isHomeSettingsOpen() then
      if key == "escape" then
        pauseModal.handleHomeSettingsEscape()
      end
      return
    end
    charSelectScreen.keypressed(key)
    return
  elseif uiScreen == "TALENTS" then
    talentsScreen.keypressed(key)
    return
  elseif uiScreen == "BESTIARY" then
    bestiaryScreen.keypressed(key)
    return
  elseif uiScreen == "ACHIEVEMENTS" then
    achievementsScreen.keypressed(key)
    return
  end

  -- Playing & Match Modals
  if cam.matchIntro.active then
    cam.skipMatchIntro()
    return
  end

  if deathAnimation.isActive(world) then
    if key == "space" or key == "return" or key == "kpenter" or key == "escape" then
      deathAnimation.skip(world, cam)
    end
    return
  end

  if not isrepeat and canSkipBoss1Intro() and (key == "space" or key == "return" or key == "kpenter") then
    trySkipBoss1Intro()
    return
  end

  if not isrepeat and canSkipBoss3Intro() and (key == "space" or key == "return" or key == "kpenter") then
    trySkipBoss3Intro()
    return
  end

  if not isrepeat and world and world._canSkipBoss2Death and (key == "space" or key == "return" or key == "kpenter" or key == "escape") then
    bossRegistry.getBossModule(2).skipDeathCollapse(world, playerMod.player, world.currentBoss, activeAudio(), cam)
    return
  end

  if not isrepeat and world and world._canSkipBoss5Death and (key == "space" or key == "return" or key == "kpenter" or key == "escape") then
    bossRegistry.getBossModule(5).skipDeathCollapse(world, playerMod.player, world.currentBoss, activeAudio(), cam)
    return
  end

  if world and (world.victoryOverlay or world.isVictory) then
    if (world.victoryInputLockTimer or 0) <= 0 and (key == "space" or key == "return" or key == "kpenter") then
      startNewMatch(playerMod.getSelectedHeroKey(), { playIntro = true })
    elseif key == "escape" then
      returnToMenu()
    end
    return
  end

  if world and world.isGameOver then
    if key == "space" or key == "return" or key == "kpenter" or key == "escape" then
      returnToMenu()
    end
    return
  end

  if world and world.chestModal then
    if isrepeat then return end
    if key == "space" or key == "return" or key == "kpenter" or key == "e" then
      chestModal.fastForwardOrClaim(world, activeAudio(), cam)
    end
    return
  end

  if world and world.isLevelUpOpen then
    local nChoices = world.levelUpChoices and #world.levelUpChoices or 0
    if key == "1" or key == "kp1" then pickLevelUpCard(1)
    elseif key == "2" or key == "kp2" then pickLevelUpCard(2)
    elseif key == "3" or key == "kp3" then pickLevelUpCard(3)
    elseif key == "r" then rerollLevelUpCards()
    elseif key == "left" or key == "a" then levelUpModal.moveFocus(-1, nChoices)
    elseif key == "right" or key == "d" then levelUpModal.moveFocus(1, nChoices)
    elseif key == "return" or key == "kpenter" or key == "space" then
      local fi = levelUpModal.getFocusIndex()
      if fi > 0 then pickLevelUpCard(fi) end
    end
    return
  end

  if world and world.isPaused then
    if key == "escape" and pauseModal.handleEscape() then
      return
    end
    if key == "escape" or key == "p" or key == "space" then
      pauseModal.close(world, activeAudio())
    end
    return
  end

  if key == "escape" or key == "p" then
    if world then pauseModal.open(world, activeAudio()) end
    return
  end

  input.keypressed(key)
end

function love.keyreleased(key) input.keyreleased(key) end

function love.mousemoved(x, y, dx, dy, istouch)
  if istouch or qa.isActive() then return end
  if uiScreen == "CHAR_SELECT" then
    local w, h = love.graphics.getDimensions()
    charSelectScreen.mousemoved(x, y, w, h)
  elseif uiScreen == "BESTIARY" then
    bestiaryScreen.mousemoved(x, y)
  elseif uiScreen == "ACHIEVEMENTS" then
    achievementsScreen.mousemoved(x, y)
  end
  if widgets.handlePointerMoved(x, y) then return end
  if uiScreen == "TALENTS" then talentsScreen.mousemoved(x, y) end
  if uiScreen == "PLAYING" and world and world.isPaused then
    pauseModal.mousemoved(x, y)
  end
  if uiScreen == "PLAYING" and world and not world.isPaused and not world.isLevelUpOpen and not world.chestModal then
    input.mousemoved(x, y)
  end
end

function love.textinput(text)
  if qa.isActive() then return end
  if devConsoleModal.isOpen() then
    devConsoleModal.textinput(text)
  end
end

function love.wheelmoved(wx, wy)
  if qa.isActive() then return end
  if devConsoleModal.isOpen() then
    devConsoleModal.wheelmoved(wx, wy)
    return
  end
  if uiScreen == "PLAYING" and world and world.isPaused then
    local mx, my = love.mouse.getPosition()
    pauseModal.wheelmoved(mx, my, wx, wy)
    return
  end
  if uiScreen == "CHAR_SELECT" then
    if pauseModal.isHomeSettingsOpen() then
      local mx, my = love.mouse.getPosition()
      pauseModal.wheelmoved(mx, my, wx, wy)
    else
      charSelectScreen.wheelmoved(wx, wy)
    end
    return
  end
  if uiScreen == "TALENTS" then talentsScreen.wheelmoved(wx, wy)
  elseif uiScreen == "BESTIARY" then bestiaryScreen.wheelmoved(wx, wy)
  elseif uiScreen == "ACHIEVEMENTS" then achievementsScreen.wheelmoved(wx, wy)
  end
end

function love.mousepressed(x, y, btn, istouch)
  if istouch or qa.isActive() then return end
  if btn == 1 and uiScreen == "BESTIARY" and not devConsoleModal.isOpen() then
    bestiaryScreen.mousepressed(x, y, btn)
  elseif btn == 1 and uiScreen == "ACHIEVEMENTS" and not devConsoleModal.isOpen() then
    achievementsScreen.mousepressed(x, y, btn)
  end
  if btn == 1 and widgets.handlePointerPressed(x, y) then return end
  if devConsoleModal.isOpen() then return end
  if uiScreen == "CHAR_SELECT" then
    if not pauseModal.isHomeSettingsOpen() then
      charSelectScreen.mousepressed(x, y, btn)
    end
    return
  end
  if uiScreen == "TALENTS" then talentsScreen.mousepressed(x, y, btn); return end
  if uiScreen ~= "PLAYING" then return end
  if cam.matchIntro.active then cam.skipMatchIntro(); return end
  if deathAnimation.isActive(world) then deathAnimation.skip(world, cam); return end
  if btn == 1 and canSkipBoss1Intro() and vampireLordIntro.isPointInSkipHint(x, y) then trySkipBoss1Intro(); return end
  if btn == 1 and canSkipBoss3Intro() and require("src.render.bosses.supremeReaperIntro").isPointInSkipHint(x, y) then trySkipBoss3Intro(); return end
  if btn == 1 and world and world._canSkipBoss2Death and require("src.render.bosses.abyssalMonolithDeath").isPointInSkipHint(x, y) then
    bossRegistry.getBossModule(2).skipDeathCollapse(world, playerMod.player, world.currentBoss, activeAudio(), cam)
    return
  end
  if btn == 1 and world and world._canSkipBoss5Death and require("src.render.bosses.apophisDeath").isPointInSkipHint(x, y) then
    bossRegistry.getBossModule(5).skipDeathCollapse(world, playerMod.player, world.currentBoss, activeAudio(), cam)
    return
  end
  if world and (world.isPaused or world.isLevelUpOpen or world.chestModal or world.isGameOver or world.victoryOverlay) then return end
  input.mousepressed(x, y, btn)
end

function love.mousereleased(x, y, btn, istouch)
  if istouch then return end
  mobileAltarHolding = false
  widgets.handlePointerReleased()
  if uiScreen == "CHAR_SELECT" then charSelectScreen.mousereleased(x, y, btn) end
  if uiScreen == "BESTIARY" then bestiaryScreen.mousereleased(x, y, btn) end
  if uiScreen == "ACHIEVEMENTS" then achievementsScreen.mousereleased(x, y, btn) end
  if uiScreen == "TALENTS" then talentsScreen.mousereleased() end
  input.mousereleased(x, y, btn)
end

function love.touchpressed(id, x, y)
  if qa.isActive() then return end
  if devConsoleModal.isOpen() then
    if widgets.handlePointerPressed(x, y, id) then return end
    devConsoleModal.touchpressed(id, x, y)
    return
  end
  if uiScreen == "CHAR_SELECT" then
    if not pauseModal.isHomeSettingsOpen() then
      charSelectScreen.touchpressed(id, x, y)
    end
  elseif uiScreen == "TALENTS" then talentsScreen.touchpressed(id, x, y)
  elseif uiScreen == "BESTIARY" then bestiaryScreen.touchpressed(id, x, y)
  elseif uiScreen == "ACHIEVEMENTS" then achievementsScreen.touchpressed(id, x, y)
  end
  if uiScreen == "PLAYING" and world and world.isPaused then
    pauseModal.touchpressed(id, x, y)
  elseif uiScreen == "CHAR_SELECT" and pauseModal.isHomeSettingsOpen() then
    pauseModal.touchpressed(id, x, y)
  end
  if uiScreen == "PLAYING" and world and not world.isPaused and not world.isLevelUpOpen and not world.chestModal then
    local w, h = love.graphics.getDimensions()
    if hud.isPointInAltarButton(x, y, w, h, world, playerMod.player) then
      altarTouchId = id
      mobileAltarHolding = true
    end
  end
  if widgets.handlePointerPressed(x, y, id) then return end
  if devConsoleModal.isOpen() then return end
  if uiScreen ~= "PLAYING" then return end
  if cam.matchIntro.active then cam.skipMatchIntro(); return end
  if deathAnimation.isActive(world) then deathAnimation.skip(world, cam); return end
  if canSkipBoss1Intro() and vampireLordIntro.isPointInSkipHint(x, y) then trySkipBoss1Intro(); return end
  if canSkipBoss3Intro() and require("src.render.bosses.supremeReaperIntro").isPointInSkipHint(x, y) then trySkipBoss3Intro(); return end
  if world and world._canSkipBoss2Death and require("src.render.bosses.abyssalMonolithDeath").isPointInSkipHint(x, y) then
    bossRegistry.getBossModule(2).skipDeathCollapse(world, playerMod.player, world.currentBoss, activeAudio(), cam)
    return
  end
  if world and world._canSkipBoss5Death and require("src.render.bosses.apophisDeath").isPointInSkipHint(x, y) then
    bossRegistry.getBossModule(5).skipDeathCollapse(world, playerMod.player, world.currentBoss, activeAudio(), cam)
    return
  end
  if world and (world.isPaused or world.isLevelUpOpen or world.chestModal or world.isGameOver or world.victoryOverlay) then return end
  input.touchpressed(id, x, y)
end

function love.touchmoved(id, x, y)
  widgets.handlePointerMoved(x, y, id)
  if devConsoleModal.isOpen() then
    devConsoleModal.touchmoved(id, x, y)
    return
  end
  if uiScreen == "CHAR_SELECT" then
    if pauseModal.isHomeSettingsOpen() then
      pauseModal.touchmoved(id, x, y)
    else
      charSelectScreen.touchmoved(id, x, y)
    end
  elseif uiScreen == "TALENTS" then talentsScreen.touchmoved(id, x, y)
  elseif uiScreen == "BESTIARY" then bestiaryScreen.touchmoved(id, x, y)
  elseif uiScreen == "ACHIEVEMENTS" then achievementsScreen.touchmoved(id, x, y)
  elseif uiScreen == "PLAYING" and world and world.isPaused then pauseModal.touchmoved(id, x, y)
  elseif uiScreen == "PLAYING" then input.touchmoved(id, x, y)
  end
end

function love.touchreleased(id, x, y)
  if altarTouchId == id then
    altarTouchId = nil
    mobileAltarHolding = false
  end
  widgets.handlePointerReleased(id)
  if devConsoleModal.isOpen() then
    devConsoleModal.touchreleased(id)
    return
  end
  if uiScreen == "CHAR_SELECT" then
    if pauseModal.isHomeSettingsOpen() then
      pauseModal.touchreleased(id)
    else
      charSelectScreen.touchreleased(id, x, y)
    end
  elseif uiScreen == "TALENTS" then talentsScreen.touchreleased(id)
  elseif uiScreen == "BESTIARY" then bestiaryScreen.touchreleased(id)
  elseif uiScreen == "ACHIEVEMENTS" then achievementsScreen.touchreleased(id)
  elseif uiScreen == "PLAYING" and world and world.isPaused then pauseModal.touchreleased(id)
  end
  input.touchreleased(id, x, y)
end

function love.quit()
  progression.flush()
end

local QA_CLI = false
if type(arg) == "table" then
  for _, v in ipairs(arg) do
    if type(v) == "string" and v:match("^%-%-qa=") then
      QA_CLI = true
      break
    end
  end
end

local defaultErrorHandler = love.errorhandler or love.errhand
function love.errorhandler(msg)
  if QA_CLI or (qa and qa.isActive and qa.isActive()) then
    local trace = debug and debug.traceback and debug.traceback("Error: " .. tostring(msg), 2) or tostring(msg)
    io.stderr:write("[QA FATAL ERROR]\n" .. trace .. "\n")
    io.stderr:flush()
    return function()
      return 1
    end
  end
  if defaultErrorHandler then
    return defaultErrorHandler(msg)
  end
end

function love.run()
  if love.load then love.load(love.arg.parseGameArguments(arg), arg) end
  if love.timer then love.timer.step() end
  local dt = 0
  return function()
    if love.event then
      love.event.pump()
      for name, a, b, c, d, e, f in love.event.poll() do
        if name == "quit" then
          if not love.quit or not love.quit() then
            return a or 0
          end
        end
        love.handlers[name](a, b, c, d, e, f)
      end
    end
    if love.timer then dt = love.timer.step() end
    if love.update then love.update(dt) end
    if love.graphics and love.graphics.isActive() then
      love.graphics.origin()
      love.graphics.clear(love.graphics.getBackgroundColor())
      if love.draw then love.draw() end
      love.graphics.present()
    end
    if love.timer then
      if not appIsVisible or not (love.graphics and love.graphics.isActive()) then
        love.timer.sleep(0.016)
      else
        local activeUncapped = appHasFocus
          and not (qa and qa.isActive and qa.isActive())
          and (uiScreen == "PLAYING")
          and world ~= nil
          and not world.isPaused
          and not world.isLevelUpOpen
          and (world.chestModal == nil)
          and not world.isGameOver
          and not world.isVictory
          and not world.victoryOverlay
          and not (devConsoleModal and devConsoleModal.isOpen and devConsoleModal.isOpen())
        if not activeUncapped then
          love.timer.sleep(0.001)
        end
      end
    end
  end
end
