-- Boss Phase Transitions: 0.15x slow-mo metamorphosis, radial spotlight & morph curves (src/systems/bossPhaseCinematic.js)
local vg = require("src.render.vg")
local i18n = require("src.core.i18n")
local theme = require("src.ui.theme")
local enemyDeaths = require("src.render.enemyDeaths")

local M = {}

local sin = math.sin
local min = math.min
local max = math.max
local floor = math.floor
local abs = math.abs
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

M.SLOW_MO_SCALE = 0.15
local spawnIntroDeps = nil

local D_12_8 = { 12, 8 }
local D_6_6 = { 6, 6 }

local G_VIG = vg.radialGradient(0, 0, 80, 0, 0, 800, {
  { 0.00, { 0, 0, 0, 0 } },
  { 0.55, { 0, 0, 0, 0.2 } },
  { 1.00, { 0, 0, 0, 0.4 } },
})
G_VIG.stopsId = nil

local G_AURA = vg.radialGradient(0, 0, 10, 0, 0, 100, {
  { 0.00, { 1, 1, 1, 0.45 } },
  { 0.65, { 1, 1, 1, 0.20 } },
  { 1.00, { 0, 0, 0, 0 } },
})
G_AURA.stopsId = nil

local SEQUENCES = {
  [1] = {
    { phase = 2, hpRatio = 0.45, strict = true,  flag = "hasEnraged",         titleKey = "match.phase.rage",        color = { 231/255, 76/255, 60/255 },   hex = "#e74c3c", duration = 160 }
  },
  [2] = {
    { phase = 2, hpRatio = 0.60, strict = true,  flag = "hasTransitionedP2",  titleKey = "match.phase.magma",       color = { 255/255, 159/255, 67/255 },  hex = "#ff9f43", duration = 160 },
    { phase = 3, hpRatio = 0.25, strict = true,  flag = "isPhase3",           titleKey = "match.phase.fusion",      color = { 255/255, 71/255, 87/255 },   hex = "#ff4757", duration = 180 }
  },
  [3] = {
    { phase = 2, hpRatio = 0.60, strict = true,  flag = "hasEnraged",         titleKey = "match.phase.reaper",      color = { 124/255, 42/255, 54/255 },  hex = "#7c2a36", duration = 160 },
    { phase = 3, hpRatio = 0.30, strict = true,  flag = "isPhase3",           titleKey = "match.phase.throne",      color = { 217/255, 168/255, 76/255 }, hex = "#d9a84c", duration = 210 }
  },
  [4] = {
    { phase = 2, hpRatio = 0.70, strict = false, flag = "hasTriggeredPhase2", titleKey = "match.phase.horizon",     color = { 232/255, 67/255, 147/255 },  hex = "#e84393", duration = 160 },
    { phase = 3, hpRatio = 0.30, strict = false, flag = "hasTriggeredPhase3", titleKey = "match.phase.singularity", color = { 0/255, 206/255, 201/255 },   hex = "#00cec9", duration = 180 }
  },
  [5] = {
    { phase = 2, hpRatio = 0.50, strict = true,  flag = "hasTransitionedP2",  titleKey = "match.phase.ecdysis",     color = { 68/255, 240/255, 92/255 },   hex = "#44f05c", duration = 165 }
  }
}

function M.hasSequence(bossId)
  return SEQUENCES[bossId] ~= nil
end

function M.isBossPhaseReady(boss, phase)
  if not boss then return true end
  return (boss.cinematicCompletedPhase or 1) >= phase
end

function M.setSpawnIntroDeps(deps)
  spawnIntroDeps = deps
end

function M.isBossSpawnIntroActive(world)
  local boss = world and world.currentBoss
  return boss ~= nil and not boss.dead and boss.actionState == "SPAWN_INTRO"
end

local function updatePlayerSlowMoStasis(world, player, dt60, slowDt60, tFrameNow)
  if not player then return end
  player.iFrames = max(player.iFrames or 0, 60)
  player.bossIFrames = max(player.bossIFrames or 0, 60)
  if tFrameNow ~= nil then
    player.tFrame = tFrameNow
  end

  local damp = 0.85 ^ dt60
  local vx = (player.vx or 0) * damp
  local vy = (player.vy or 0) * damp
  local pushVx = (player.pushVx or 0) * damp
  local pushVy = (player.pushVy or 0) * damp
  if abs(vx) < 0.05 then vx = 0 end
  if abs(vy) < 0.05 then vy = 0 end
  if abs(pushVx) < 0.05 then pushVx = 0 end
  if abs(pushVy) < 0.05 then pushVy = 0 end
  player.vx, player.vy = vx, vy
  player.pushVx, player.pushVy = pushVx, pushVy

  if vx == 0 and vy == 0 then
    player.isMoving = false
    player.walkCycle = 0
  else
    player.x = (player.x or 0) + vx * slowDt60
    player.y = (player.y or 0) + vy * slowDt60
    player.walkCycle = (player.walkCycle or 0) + 0.22 * slowDt60
  end

  local ab = world and world.arenaBounds
  if ab and ab.type == "circle" then
    local acx = ab.cx or 0
    local acy = ab.cy or 0
    local maxR = (ab.radius or 620) - (player.radius or 14) - 2
    local pdx = (player.x or 0) - acx
    local pdy = (player.y or 0) - acy
    local pDist = sqrt(pdx * pdx + pdy * pdy)
    if pDist > maxR and pDist > 1e-4 then
      player.x = acx + (pdx / pDist) * maxR
      player.y = acy + (pdy / pDist) * maxR
    end
  end

  if (player.orbitals or 0) > 0 then
    local oSpd = player.evolvedOrbitals and 0.13 or 0.068
    player.orbitalAngle = ((player.orbitalAngle or 0) + oSpd * slowDt60) % TAU
  end
  if (player.axeCount or 0) > 0 and (player.axeDrawTimer or 0) <= 0 then
    local spin = (player.axeSpinSpeed or 0.085) * (((player.berserkTimer or 0) > 0) and 2.0 or 1.0)
    player.axeAngle = ((player.axeAngle or 0) - spin * slowDt60) % TAU
  end
end

function M.updateSpawnIntro(world, player, cam, dt60, audioMod, tFrameNow, depsOverride)
  if not M.isBossSpawnIntroActive(world) then return false end
  local boss = world.currentBoss
  local deps = depsOverride or spawnIntroDeps or {}
  local slowDt60 = dt60 * M.SLOW_MO_SCALE

  boss.introAnimFrame = (boss.introAnimFrame or tFrameNow or 0) + dt60
  world.frameCount = (world.frameCount or 0) + slowDt60

  updatePlayerSlowMoStasis(world, player, dt60, slowDt60, tFrameNow)

  if world.waveAnnouncement then
    world.waveAnnouncement.timer = (world.waveAnnouncement.timer or 0) - dt60
    if world.waveAnnouncement.timer <= 0 then
      world.waveAnnouncement = nil
    end
  end

  if deps.environment and deps.environment.advanceTransition then
    deps.environment.advanceTransition(dt60 * (1.0 - M.SLOW_MO_SCALE))
  end

  if deps.bossRegistry and deps.bossRegistry.updateBoss then
    deps.bossRegistry.updateBoss(world, player, boss, dt60, deps.combat, deps.bossHazards, audioMod, cam)
  end

  if deps.bossHazards then
    if deps.bossHazards.update then
      deps.bossHazards.update(world, player, dt60, deps.combat, audioMod, cam)
    end
    if deps.bossHazards.syncFollowingTelegraphs then
      deps.bossHazards.syncFollowingTelegraphs(world)
    end
  end

  enemyDeaths.updateDyingEnemies(world, dt60 * 0.65)

  if deps.fieldEffects and deps.fieldEffects.update then
    deps.fieldEffects.update(world, player, slowDt60, deps.combat, deps.onEnemyKilled, audioMod)
  end
  if deps.projectiles and deps.projectiles.update then
    deps.projectiles.update(world, player, slowDt60, deps.combat, deps.onEnemyKilled, nil, cam)
  end
  local rings = world.pulseRings
  if rings then
    for i = #rings, 1, -1 do
      rings[i].life = (rings[i].life or 0) - slowDt60
      if rings[i].life <= 0 then
        table.remove(rings, i)
      end
    end
  end
  if deps.environment and deps.environment.updateBloodSplats then
    deps.environment.updateBloodSplats(slowDt60 / 60)
  end
  if deps.groundCracks and deps.groundCracks.updateGroundCraters then
    deps.groundCracks.updateGroundCraters(slowDt60)
  end
  if deps.barks and deps.barks.update then
    deps.barks.update(world, dt60 / 60, cam, audioMod)
  end

  return true
end

function M.runSpawnIntroSlowMoUnitTest(worldMod, playerMod, spawner, cam, environment)
  local ok, err = pcall(function()
    local mockCam = {
      x = -640, y = -360, viewW = 1280, viewH = 720, zoom = 1.0, baseZoom = 1.0,
      camViewW = 1280, camViewH = 720,
      cinematic = { isCinematic = false, returningToPlayer = false, letterboxProgress = 0 },
      triggerShake = function() end,
    }
    for bossId = 1, 5 do
      local w = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })
      playerMod.reset("KNIGHT")
      local p = playerMod.player
      p.vx = 4.2
      p.vy = -2.5
      p.pushVx = 10
      p.pushVy = 0
      p.isMoving = true
      p.walkCycle = 1.2
      p.orbitals = 2
      p.axeCount = 2
      p.axeDrawTimer = 0
      p.orbitalAngle = 0
      p.axeAngle = 0
      local startOrb = p.orbitalAngle
      local startAxe = p.axeAngle
      w.particles = { { x = 0, y = 0, vx = 10, vy = 0, life = 100, maxLife = 100 } }
      w.pulseRings = { { x = 0, y = 0, radius = 40, life = 32, maxLife = 32 } }
      w.bullets = { { type = "HAMMER_SLAM", x = 0, y = 0, radius = 76, life = 22, maxLife = 22 } }
      local startSec = w.seconds or 0
      local startX, startY = p.x, p.y

      local b = spawner.spawnBoss(w, p, bossId, nil, mockCam, spawnIntroDeps and spawnIntroDeps.combat)
      assert(M.isBossSpawnIntroActive(w) == true, "Boss " .. bossId .. " must start in SPAWN_INTRO")
      local startIntro = b.introTimer
      local startAnim = 100

      for f = 1, 60 do
        assert(M.updateSpawnIntro(w, p, mockCam, 1.0, nil, startAnim + f - 1) == true, "updateSpawnIntro must return true for boss " .. bossId)
      end

      local dx, dy = p.x - startX, p.y - startY
      local disp = sqrt(dx * dx + dy * dy)
      assert(disp < 10, "Boss " .. bossId .. " player displacement too large during SPAWN_INTRO: " .. tostring(disp))
      assert(p.vx == 0 and p.vy == 0 and p.pushVx == 0 and p.pushVy == 0, "Boss " .. bossId .. " player velocities did not damp to 0")
      assert(p.isMoving == false and p.walkCycle == 0, "Boss " .. bossId .. " player did not halt walk state")
      assert((p.iFrames or 0) >= 60 and (p.bossIFrames or 0) >= 60, "Boss " .. bossId .. " player not protected during SPAWN_INTRO")
      assert(abs((w.frameCount or 0) - 60 * M.SLOW_MO_SCALE) < 1e-3, "Boss " .. bossId .. " world.frameCount not slowed to 0.15x")
      assert(abs((startIntro - b.introTimer) - 60) < 1e-3, "Boss " .. bossId .. " introTimer did not advance at 1.0x")
      assert(abs((b.introAnimFrame or 0) - (startAnim + 60)) < 1e-3, "Boss " .. bossId .. " introAnimFrame did not advance at 1.0x")
      assert(w.particles[1] and abs(w.particles[1].life - 91) < 1e-3, "Boss " .. bossId .. " particle life did not decay at 0.15x")
      assert(w.pulseRings[1] and abs(w.pulseRings[1].life - 23) < 1e-3, "Boss " .. bossId .. " pulseRing life did not decay at 0.15x")
      assert(w.bullets[1] and abs(w.bullets[1].life - 13) < 1e-3, "Boss " .. bossId .. " HAMMER_SLAM life did not decay at 0.15x")
      assert(p.orbitalAngle ~= startOrb and p.axeAngle ~= startAxe, "Boss " .. bossId .. " orbitals/axes did not slowly rotate")
      local expectedOrb = (startOrb + 0.068 * 60 * M.SLOW_MO_SCALE) % TAU
      local expectedAxe = (startAxe - 0.085 * 60 * M.SLOW_MO_SCALE) % TAU
      assert(abs(p.orbitalAngle - expectedOrb) < 1e-3, "Boss " .. bossId .. " orbitalAngle rate mismatch")
      assert(abs(p.axeAngle - expectedAxe) < 1e-3, "Boss " .. bossId .. " axeAngle rate mismatch")
      assert((w.seconds or 0) == startSec, "Boss " .. bossId .. " match seconds advanced during SPAWN_INTRO")

      local guard = 0
      while b.actionState == "SPAWN_INTRO" and guard < 700 do
        guard = guard + 1
        M.updateSpawnIntro(w, p, mockCam, 1.0, nil, startAnim + 60 + guard)
      end
      assert(b.actionState ~= "SPAWN_INTRO", "Boss " .. bossId .. " remained stuck in SPAWN_INTRO")
      local expectedState = (bossId == 4) and "IDLE" or "CHASE"
      assert(b.actionState == expectedState, "Boss " .. bossId .. " expected state " .. expectedState .. ", got " .. tostring(b.actionState))
      assert(b.isTargetable == true, "Boss " .. bossId .. " not targetable after SPAWN_INTRO")
      assert(M.isBossSpawnIntroActive(w) == false, "Boss " .. bossId .. " spawn intro predicate stayed true")
    end

    -- Verify environment crossfade finishes in 85 frames when combining 0.15x tFrame + 0.85x advanceTransition
    environment.setThemeImmediate("CEMETERY")
    environment.transitionTo("VAMPIRE", 85, mockCam, 0)
    for _ = 1, 85 do
      environment.advanceTransition(1.0 - M.SLOW_MO_SCALE)
      environment.advanceTransition(M.SLOW_MO_SCALE)
    end
    local _, curTheme, prog = environment.getTransitionState()
    assert(curTheme == "VAMPIRE" and abs(prog - 1.0) < 1e-4, "Biome crossfade did not complete in 85 frames: " .. tostring(prog))
  end)
  playerMod.reset("KNIGHT")
  environment.setThemeImmediate("CEMETERY")
  if not ok then print("[UNIT BOSS_SPAWN_INTRO_SLOWMO ERR]", tostring(err)) end
  return ok
end

local function getBossCinematicFocus(boss)
  if boss and boss.bossId == 3 and boss.throneState == "REASSEMBLING" and boss.throneX ~= nil and boss.throneY ~= nil then
    return boss.throneX, boss.throneY, false
  end
  if boss and boss.bossId == 5 and boss.segments and #boss.segments >= 12 then
    local segs = boss.segments
    local sumX, sumY, cnt = 0, 0, 0
    for i = 1, 12 do
      local s = segs[i]
      if s and not s.submerged then
        sumX = sumX + (s.sx or s.x or 0)
        sumY = sumY + (s.sy or s.y or 0)
        cnt = cnt + 1
      end
    end
    if cnt > 0 then
      return sumX / cnt, sumY / cnt, true
    end
  end
  return (boss and boss.x) or 0, (boss and boss.y) or 0, false
end

function M.update(world, player, cam, dt60, audioMod, combat, bossHazards)
  if not world or not world.currentBoss then return false end
  local boss = world.currentBoss

  -- 1. Check if a new phase cinematic should start
  if not world.phaseCinematic then
    local st = boss.actionState or ""
    if boss.hp <= 0 or st == "DEATH_COLLAPSE" or st == "SPAWN_INTRO" or st:find("TRANSITION") then
      return false
    end
    if boss.bossId == 5 then
      if boss.isSubmerged == true
        or st == "DUNE_LEAP"
        or st == "LEAP_EXIT"
        or st == "BURROW_DIVE"
        or st == "BURROW_CHASE"
        or st == "BREACH_WINDUP"
        or st == "CATACLYSM_WINDUP"
        or st == "CATACLYSM_BREACH_WINDUP"
        or st == "CATACLYSM_DIVE"
        or st == "CATACLYSM_BURROW_REPOSITION"
        or st == "CATACLYSM_LEAP" then
        return false
      end
    end
    local seqList = SEQUENCES[boss.bossId]
    if not seqList then return false end
    local ratio = boss.hp / max(1, boss.maxHp)
    local completed = boss.cinematicCompletedPhase or 1
    for i = 1, #seqList do
      local s = seqList[i]
      if completed < s.phase and not boss[s.flag] then
        local hit = s.strict and (ratio < s.hpRatio) or (ratio <= s.hpRatio)
        if hit then
          if boss.bossId == 5 then
            boss.quicksandMaw = nil
            boss.desertCataclysm = nil
            boss.isCataclysmActive = false
            boss.damageMitigation = 0
            boss.isExposed = false
            boss.damageTakenMult = 1.0
            local apophisMod = package.loaded["src.entities.bosses.apophis"]
            if apophisMod and apophisMod.clearPropsForTransition then
              apophisMod.clearPropsForTransition(world, boss, combat)
            end
          elseif boss.bossId == 3 and s.phase == 3 then
            local reaperMod = package.loaded["src.entities.bosses.supremeReaper"]
            if reaperMod and reaperMod.prepareThroneTransition then
              reaperMod.prepareThroneTransition(world, boss, player, combat)
            end
          end
          world.phaseCinematic = {
            boss = boss,
            phase = s.phase,
            titleKey = s.titleKey,
            title = i18n.t(s.titleKey),
            color = s.color,
            hex = s.hex,
            duration = s.duration,
            elapsed = 0,
            morphProgress = 0,
            climaxTriggered = false,
            startedAudio = false,
            cameraInitialized = false,
          }
          boss.phaseCinematic = world.phaseCinematic
          boss.transformationProgress = 0
          if boss.bossId == 5 then
            boss.morphProgress = 0
            boss._ecdiseBaseCaptured = false
          end
          break
        end
      end
    end
  end

  local pc = world.phaseCinematic
  if not pc then return false end

  if not pc.startedAudio then
    pc.startedAudio = true
    if audioMod and audioMod.play then audioMod.play("charge") end
  end

  pc.elapsed = pc.elapsed + dt60
  local p = min(1, pc.elapsed / max(1, pc.duration))
  local morph = 0
  if p >= 0.20 and p <= 0.75 then
    local t = (p - 0.20) / 0.55
    morph = t * t * (3 - 2 * t)
  elseif p > 0.75 then
    morph = 1.0
  end
  pc.morphProgress = morph
  boss.phaseCinematic = pc
  boss.transformationProgress = morph
  if boss.bossId == 5 then
    boss.morphProgress = morph
    local apophisMod = package.loaded["src.entities.bosses.apophis"]
    if apophisMod and apophisMod.applyEcdiseCinematicPose then
      apophisMod.applyEcdiseCinematicPose(boss, p, morph, (world.frameCount or 0) + floor(pc.elapsed))
    end
  elseif boss.bossId == 3 and pc.phase == 3 then
    local reaperMod = package.loaded["src.entities.bosses.supremeReaper"]
    if reaperMod and reaperMod.applyThroneCinematicPose then
      reaperMod.applyThroneCinematicPose(world, boss, p, morph, (world.frameCount or 0) + floor(pc.elapsed), audioMod, cam, combat)
    end
  end
  boss.morphPhase = pc.phase

  local fx, fy, isApophisBody = getBossCinematicFocus(boss)

  -- Damping boss drift during transformation
  local damp = 0.85 ^ dt60
  boss.vx = (boss.vx or 0) * damp
  boss.vy = (boss.vy or 0) * damp
  boss.pushVx = (boss.pushVx or 0) * damp
  boss.pushVy = (boss.pushVy or 0) * damp

  -- 75% Climax burst
  if p >= 0.75 and not pc.climaxTriggered then
    pc.climaxTriggered = true
    if cam and cam.triggerShake then cam.triggerShake(14) end
    if audioMod and audioMod.play then
      audioMod.play((boss.bossId == 5) and "worm_breach_roar" or "boss")
    end
    if bossHazards and bossHazards.addShockwave then
      bossHazards.addShockwave(world, {
        x = fx, y = fy,
        radius = 18, maxRadius = 320, speed = 4.8,
        damage = 0, color = pc.hex
      })
    end
    if combat and combat.addHitParticles then
      combat.addHitParticles(world, fx, fy, pc.hex, 26)
      if boss.bossId == 5 then
        combat.addHitParticles(world, fx, fy, "#ddb474", 16)
        combat.addHitParticles(world, fx, fy, "#c8ffcb", 10)
      end
    end
  end

  -- Protect player & focus camera smoothly
  if player then
    player.iFrames = max(player.iFrames or 0, 60)
    player.bossIFrames = max(player.bossIFrames or 0, 60)
  end
  if cam then
    if not pc.cameraInitialized then
      pc.cameraInitialized = true
      cam.cinematic.panX = (cam.x or 0) + (cam.camViewW or 0) * 0.5
      cam.cinematic.panY = (cam.y or 0) + (cam.camViewH or 0) * 0.5
      cam.cinematic.bossZoom = cam.zoom or cam.baseZoom or 1.25
      cam.cinematic.returnTimer = 0
      cam.cinematic.returnOffsetX = 0
      cam.cinematic.returnOffsetY = 0
    end
    cam.cinematic.isCinematic = true
    cam.cinematic.returningToPlayer = false
    local zoomBoost = isApophisBody and 0.22 or 0.35
    local targetZoom = (cam.baseZoom or 1.25) * (1 + zoomBoost * sin(p * PI))
    local pan = 1 - (0.94 ^ dt60)
    cam.cinematic.panX = cam.cinematic.panX + (fx - cam.cinematic.panX) * pan
    cam.cinematic.panY = cam.cinematic.panY + (fy - cam.cinematic.panY) * pan
    cam.cinematic.bossZoom = targetZoom
    cam.setZoom(targetZoom)
    if cam.followTarget then
      cam.followTarget(cam.cinematic.panX, cam.cinematic.panY)
    else
      cam.x = cam.cinematic.panX - cam.camViewW * 0.5
      cam.y = cam.cinematic.panY - cam.camViewH * 0.5
    end
    cam.cinematic.letterboxProgress = cam.cinematic.letterboxProgress + (1 - cam.cinematic.letterboxProgress) * pan
    if cam.decayShake then cam.decayShake(dt60 * 0.5) end
  end

  if pc.elapsed >= pc.duration then
    boss.cinematicCompletedPhase = pc.phase
    boss.transformationProgress = 1.0
    if boss.bossId == 5 then
      boss.morphProgress = 1.0
      boss._ecdiseBaseCaptured = false
    end
    boss.phaseCinematic = nil
    world.phaseCinematic = nil
    if cam then
      local cx = cam.cinematic.panX or ((cam.x or 0) + (cam.camViewW or 0) * 0.5)
      local cy = cam.cinematic.panY or ((cam.y or 0) + (cam.camViewH or 0) * 0.5)
      cam.cinematic.isCinematic = true
      cam.cinematic.returningToPlayer = false
      cam.resetZoom()
      cam.cinematic.bossZoom = cam.zoom
      cam.cinematic.panX = cx
      cam.cinematic.panY = cy
      if cam.followTarget then
        cam.followTarget(cx, cy)
      else
        cam.x = cx - cam.camViewW * 0.5
        cam.y = cy - cam.camViewH * 0.5
      end
    end
    return false
  end

  return true
end

function M.draw(world, cam, _fonts, viewW, viewH)
  if not world or not world.phaseCinematic then return end
  local pc = world.phaseCinematic
  local boss = pc.boss
  if not boss then return end

  local p = min(1, max(0, (pc.elapsed or 0) / max(1, pc.duration or 160)))
  local morph = pc.morphProgress or 0
  local zoom = (cam and cam.zoom) or 1
  local focusX, focusY, isApophisBody = getBossCinematicFocus(boss)
  local bx = cam and ((focusX - (cam.x or 0)) * zoom) or (viewW * 0.5)
  local by = cam and ((focusY - (cam.y or 0)) * zoom) or (viewH * 0.5)
  local col = pc.color or { 232/255, 67/255, 147/255 }
  local sinP = sin(p * PI)

  vg.push()
  vg.setIdentity()

  -- 1. Radial theater spotlight vignette focused on boss
  local vigA = sinP * 0.42
  local maxR = max(viewW, viewH) * 0.75
  G_VIG.x0, G_VIG.y0, G_VIG.r0 = bx, by, max(1, (isApophisBody and 135 or 80) * zoom)
  G_VIG.x1, G_VIG.y1, G_VIG.r1 = bx, by, max(2, maxR)
  G_VIG.colors[2][4] = vigA * 0.50
  G_VIG.colors[3][4] = vigA * 0.95
  vg.setFillGradient(G_VIG)
  vg.fillRect(0, 0, viewW, viewH)
  vg.setFillGradient(nil)

  -- 2. Slow-motion radial metamorphosis aura
  local isBoss3 = (boss.bossId == 3)
  local baseRad = isApophisBody and 96 or (boss.radius or 45)
  local auraR = max(12, baseRad * zoom * (1.1 + morph * 0.9 + sin((pc.elapsed or 0) * 0.08) * 0.15))
  G_AURA.x0, G_AURA.y0, G_AURA.r0 = bx, by, 10
  G_AURA.x1, G_AURA.y1, G_AURA.r1 = bx, by, auraR
  local c1, c2 = G_AURA.colors[1], G_AURA.colors[2]
  local aScale = isBoss3 and 0.44 or 1.0
  c1[1], c1[2], c1[3], c1[4] = col[1], col[2], col[3], 0.45 * sinP * aScale
  c2[1], c2[2], c2[3], c2[4] = col[1], col[2], col[3], 0.20 * sinP * aScale
  vg.setFillGradient(G_AURA)
  vg.fillCircle(bx, by, auraR, 38)
  vg.setFillGradient(nil)

  -- 3. Two counter-rotating dashed runic rings
  if morph > 0.05 and morph < 0.95 then
    local ringA = sin(morph * PI) * (isBoss3 and 0.32 or 0.65)
    local ringRot = (pc.elapsed or 0) * 0.025
    local ringR = auraR * 1.05

    vg.push()
    vg.translate(bx, by)
    vg.rotate(ringRot)
    vg.setStrokeColor(col[1], col[2], col[3], ringA)
    vg.setLineWidth(1.8)
    vg.setLineDash(D_12_8)
    vg.strokeCircle(0, 0, ringR, 40)

    vg.rotate(-ringRot * 2)
    vg.setStrokeColor(1, 1, 1, ringA * 0.75)
    vg.setLineWidth(1.2)
    vg.setLineDash(D_6_6)
    vg.strokeCircle(0, 0, ringR * 0.78, 36)
    vg.setLineDash(nil)
    vg.pop()
  end

  -- 4. Smoothstep cinematic typography & divider line
  local textAlpha = 1.0
  if p < 0.15 then textAlpha = p / 0.15
  elseif p > 0.80 then textAlpha = max(0, (1 - p) / 0.20) end
  textAlpha = textAlpha * textAlpha * (3 - 2 * textAlpha)

  local isCompact = viewH < 520 or viewW < 600
  local cy = viewH * (isCompact and 0.81 or 0.77)

  local lineW = min(isCompact and 160 or 240, viewW * 0.50) * min(1.0, p * 2.5)
  vg.setStrokeColor(col[1], col[2], col[3], 0.70 * textAlpha)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(viewW * 0.5 - lineW * 0.5, cy + 18)
  vg.lineTo(viewW * 0.5 + lineW * 0.5, cy + 18)
  vg.stroke()

  vg.setFillColor(1, 1, 1, textAlpha)
  vg.fillCircle(viewW * 0.5, cy + 18, 2.5, 10)
  vg.pop()

  local badgeFont = theme.font("outfit", isCompact and 10 or 12, 700)
  local badgeText = i18n.t("match.canvas.phase", { number = pc.phase or 2 }):gsub("\226\151\134", ""):match("^%s*(.-)%s*$") or ""
  local badgeTrack = 3
  local badgeW = theme.measureTrackedText(badgeText, badgeFont, badgeTrack)
  local badgeBaseY = cy - (isCompact and 18 or 22)
  local byBadge = badgeBaseY - badgeFont:getBaseline()
  local badgeMidY = badgeBaseY - badgeFont:getAscent() * 0.42

  local function drawDiamond(cx, cyD, rx, ry)
    vg.beginPath()
    vg.moveTo(cx, cyD - ry)
    vg.lineTo(cx + rx, cyD)
    vg.lineTo(cx, cyD + ry)
    vg.lineTo(cx - rx, cyD)
    vg.closePath()
    vg.fill()
  end

  vg.push()
  vg.setIdentity()
  for _, sx in ipairs({ -1, 1 }) do
    local dx = viewW * 0.5 + sx * (badgeW * 0.5 + 12)
    vg.setFillColor(col[1], col[2], col[3], 0.45 * textAlpha)
    drawDiamond(dx, badgeMidY, 5.5, 5.5)
    vg.setFillColor(1, 1, 1, textAlpha)
    drawDiamond(dx, badgeMidY, 3.8, 3.8)
  end
  vg.pop()

  local lg = love.graphics
  theme.drawTrackedText(badgeText, 0, byBadge + 1, viewW, badgeFont, { col[1], col[2], col[3], 0.45 * textAlpha }, "center", badgeTrack)
  theme.drawTrackedText(badgeText, 0, byBadge, viewW, badgeFont, { 1, 1, 1, textAlpha }, "center", badgeTrack)

  local titleText = pc.titleKey and i18n.t(pc.titleKey) or tostring(pc.title or "")
  local fSize = max(16, min(isCompact and 24 or 32, floor(viewW / 22)))
  local tFont = theme.font("cinzel", fSize, 700)
  while tFont:getWidth(titleText) > viewW * 0.88 and fSize > 14 do
    fSize = fSize - 1
    tFont = theme.font("cinzel", fSize, 700)
  end
  lg.setFont(tFont)
  local ty = cy + 6 - tFont:getBaseline()
  lg.setColor(0, 0, 0, 0.72 * textAlpha)
  lg.printf(titleText, 2, ty + 2, viewW, "center")
  lg.setColor(col[1], col[2], col[3], 0.32 * textAlpha)
  lg.printf(titleText, -1, ty, viewW, "center")
  lg.printf(titleText, 1, ty, viewW, "center")
  lg.setColor(col[1], col[2], col[3], textAlpha)
  lg.printf(titleText, 0, ty, viewW, "center")
  lg.setColor(1, 1, 1, 1)
end

return M
