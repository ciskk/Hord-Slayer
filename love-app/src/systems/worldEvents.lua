-- Blood Altar World Event & Synergy Channeling (src/systems/worldEvents.js)
-- Spawns 95-119s (+160-209s thereafter), hold [F] for 1.0s inside 65px -> 10s survive ritual inside 190px (2.0x speed, 1.5x spawn) -> LEGENDARY_ALTAR chest!

local pickups = require("src.systems.pickups")
local arenaObstacles = require("src.world.arenaObstacles")

local M = {}

local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local max = math.max
local min = math.min
local floor = math.floor
local random = math.random
local TAU = math.pi * 2

function M.isBossBlockedByWorldEvent()
  -- Parity with upstream JS (worldEvents.js:76): dismisses altar on boss spawn instead of blocking boss
  return false
end

function M.getEnemySpeedMult(world)
  if world and world.activeBloodAltar and world.activeBloodAltar.state == "ACTIVE" then
    return 2.0
  end
  return 1.0
end

function M.getSpawnRateMult(world)
  if world and world.activeBloodAltar and world.activeBloodAltar.state == "ACTIVE" then
    return 1.5
  end
  return 1.0
end

function M.dismissBloodAltar(world, combat)
  if not world or not world.activeBloodAltar then return end
  local a = world.activeBloodAltar
  if combat and combat.addHitParticles then
    combat.addHitParticles(world, a.x, a.y, "#ff3838", 14)
  end
  world.activeBloodAltar = nil
  local sec = floor(world.seconds or 0)
  if (world.nextAltarSpawnSeconds or 0) - sec < 60 then
    world.nextAltarSpawnSeconds = sec + 85 + random(0, 34)
  end
end

function M.spawnBloodAltar(world, player, distOverride, audioMod)
  if not world or not player or world.activeBloodAltar then return nil end
  local ang = random() * TAU
  local dist = distOverride or (580 + random() * 140)
  local ax, ay = arenaObstacles.findClearPosition(world.arenaTheme, player.x + cos(ang) * dist, player.y + sin(ang) * dist, 34)
  local altar = {
    x = ax,
    y = ay,
    radius = 26,
    interactRadius = 65,
    ritualRadius = 190,
    state = "SPAWNED", -- SPAWNED -> ACTIVE -> COMPLETED | FAILED
    lifeTime = 120,
    channelProgress = 0,
    timer = 10.0,
    maxTimer = 10.0,
    outOfCircleGrace = 1.5,
    maxGrace = 1.5,
    isWarning = false,
    runesAngle = 0,
    fadeTimer = 0,
    fadeAlpha = 1.0,
    warnSfxAcc = 0,
    channelFxAcc = 0,
    ringFxAcc = 0,
  }
  world.activeBloodAltar = altar
  if audioMod and audioMod.play then audioMod.play("warp") end
  return altar
end

function M.update(world, player, dt60, combat, audioMod, cam, isChannelHeld)
  if not world or not player then return end
  local dtSec = dt60 / 60

  -- Dismiss cleanly if boss encounter started
  if world.bossMode or world.currentBoss then
    if world.activeBloodAltar then
      M.dismissBloodAltar(world, combat)
    end
    return
  end

  -- Scheduled spawn check
  if not world.activeBloodAltar and not world.sandboxMode and not world.isGameOver then
    local sec = floor(world.seconds or 0)
    if sec >= (world.nextAltarSpawnSeconds or 100) then
      M.spawnBloodAltar(world, player, nil, audioMod)
      world.nextAltarSpawnSeconds = sec + 160 + random(0, 49)
    end
  end

  local altar = world.activeBloodAltar
  if not altar then return end

  altar.runesAngle = altar.runesAngle + 0.018 * dt60
  local dx = player.x - altar.x
  local dy = player.y - altar.y
  local dist = sqrt(dx * dx + dy * dy)

  if altar.state == "SPAWNED" then
    altar.lifeTime = altar.lifeTime - dtSec
    if dist <= altar.interactRadius and isChannelHeld then
      altar.channelProgress = min(1.0, altar.channelProgress + dtSec / 1.0)
      altar.channelFxAcc = altar.channelFxAcc + dt60
      if altar.channelFxAcc >= 10 then
        altar.channelFxAcc = 0
        if combat then combat.addHitParticles(world, altar.x, altar.y - 24, "#ff3838", 2) end
      end
      if altar.channelProgress >= 1.0 then
        altar.state = "ACTIVE"
        altar.timer = 10.0
        altar.outOfCircleGrace = 1.5
        altar.channelProgress = 0
        if cam and cam.triggerShake then cam.triggerShake(14) end
        if audioMod and audioMod.play then audioMod.play("warp") end
        if combat then combat.addDamageText(world, altar.x, altar.y - 45, "PACTO DE SANGUE SELADO!", "#ff3838", true) end
      end
    else
      altar.channelProgress = max(0, altar.channelProgress - dtSec * 2.5)
    end
    if altar.lifeTime <= 0 then
      world.activeBloodAltar = nil
    end

  elseif altar.state == "ACTIVE" then
    altar.timer = altar.timer - dtSec
    altar.ringFxAcc = altar.ringFxAcc + dt60
    if altar.ringFxAcc >= 6 then
      altar.ringFxAcc = 0
      local pa = random() * TAU
      if combat then
        combat.addHitParticles(world, altar.x + cos(pa) * altar.ritualRadius, altar.y + sin(pa) * altar.ritualRadius, altar.isWarning and "#ff3838" or "#e74c3c", 1)
      end
    end

    if dist > altar.ritualRadius then
      altar.isWarning = true
      altar.outOfCircleGrace = altar.outOfCircleGrace - dtSec
      altar.warnSfxAcc = altar.warnSfxAcc + dt60
      if altar.warnSfxAcc >= 18 then
        altar.warnSfxAcc = 0
        if audioMod and audioMod.play then audioMod.play("hit") end
      end
      if altar.outOfCircleGrace <= 0 then
        altar.state = "FAILED"
        altar.fadeTimer = 2.0
        if cam and cam.triggerShake then cam.triggerShake(8) end
        if audioMod and audioMod.play then audioMod.play("kill") end
        if combat then combat.addDamageText(world, altar.x, altar.y - 40, "PACTO QUEBRADO!", "#8e44ad", true) end
        return
      end
    else
      altar.isWarning = false
      altar.outOfCircleGrace = min(1.5, altar.outOfCircleGrace + dtSec * 0.9)
    end

    if altar.timer <= 0 then
      altar.state = "COMPLETED"
      altar.fadeTimer = 3.0
      if cam and cam.triggerShake then cam.triggerShake(16) end
      if audioMod and audioMod.play then audioMod.play("chest_fanfare") end
      if combat then combat.addDamageText(world, altar.x, altar.y - 50, "DESAFIO CUMPRIDO!", "#ffd166", true) end

      -- 340px victory blast hitting non-boss, non-miniboss enemies
      for i = 1, #(world.enemies or {}) do
        local e = world.enemies[i]
        if e and not e.dead and not e.isBoss and not e.isMiniBoss and not e.isBossSubTarget then
          local ex, ey = e.x - altar.x, e.y - altar.y
          local ed2 = ex * ex + ey * ey
          if ed2 <= 340 * 340 then
            local ed = max(1, sqrt(ed2))
            e.pushVx = (e.pushVx or 0) + (ex / ed) * 22
            e.pushVy = (e.pushVy or 0) + (ey / ed) * 22
            e.hp = e.hp - 180
            e.hitFlash = 6
            if combat then combat.addHitParticles(world, e.x, e.y, "#ffd166", 4) end
          end
        end
      end
      pickups.spawnChest(world, altar.x, altar.y, true, "LEGENDARY_ALTAR")
    end

  else -- COMPLETED or FAILED
    altar.fadeTimer = altar.fadeTimer - dtSec
    altar.fadeAlpha = max(0, min(1, altar.fadeTimer / 2.0))
    if altar.fadeTimer <= 0 then
      world.activeBloodAltar = nil
    end
  end
end

return M
