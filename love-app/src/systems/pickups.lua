-- Pickups System: 4-Tier XP Gems, HEART/MAGNET/CLOCK/GOLD Drops, 2.5D Bouncing Chests & Destructible Props
-- 1:1 parity with src/systems/pickups.js & src/entities/enemies/spawner.js:spawnProp

local environment = require("src.render.environment")
local groundCracks = require("src.render.groundCracks")
local combat = require("src.systems.combat")
local graphicsQuality = require("src.core.graphicsQuality")
local arenaObstacles = require("src.world.arenaObstacles")

local M = {}

local sqrt = math.sqrt
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor
local cos = math.cos
local sin = math.sin
local random = math.random
local TAU = math.pi * 2

local MAX_GEMS = 160
local MAX_DROPS = 90
local MAX_PROPS = 14

local function spawnPickupParticles(world, x, y, color, count, shape, opts)
  if not world or not world.particles then return end
  local list = world.particles
  local maxP = graphicsQuality.getMaxParticles()
  if #list >= maxP then return end
  local n = min(count or 3, maxP - #list)
  opts = opts or {}
  local spdMin = opts.spdMin or 1.4
  local spdMax = opts.spdMax or 3.6
  local lifeMin = opts.lifeMin or 14
  local lifeSpan = max(0, (opts.lifeMax or 20) - lifeMin)
  local size = opts.size or 3.0
  local drag = opts.drag
  local vyAccel = opts.vyAccel
  local baseVy = opts.baseVy or 0
  local spreadX = opts.spreadX or 0
  local spreadY = opts.spreadY or 0
  for _ = 1, n do
    local ang = random() * TAU
    local spd = spdMin + random() * (spdMax - spdMin)
    local life = lifeMin + floor(random() * (lifeSpan + 1))
    list[#list + 1] = {
      x = x + (spreadX > 0 and (random() - 0.5) * spreadX or 0),
      y = y + (spreadY > 0 and (random() - 0.5) * spreadY or 0),
      vx = cos(ang) * spd,
      vy = sin(ang) * spd + baseVy,
      life = life,
      maxLife = life,
      size = size,
      shape = shape,
      drag = drag,
      vyAccel = vyAccel,
      color = color or "#ffd166",
    }
  end
end

local function spawnPickupRing(world, x, y, radius, color, life)
  if not world or not world.pulseRings then return end
  local rings = world.pulseRings
  if #rings >= 24 then return end
  local l = life or 16
  rings[#rings + 1] = {
    x = x,
    y = y,
    radius = radius or 28,
    color = color or "#ffd166",
    life = l,
    maxLife = l,
    didDamage = true, -- never trigger Alchemist ULT ring hook
  }
end

local function addOrMergeGoldText(world, x, y, gain)
  if not world or not world.damageTexts then return end
  local list = world.damageTexts
  local n = #list
  local startIdx = max(1, n - 3)
  for i = n, startIdx, -1 do
    local t = list[i]
    if t and t.isGoldGain and (t.life or 0) > 12 then
      t.goldAmount = (t.goldAmount or 0) + gain
      t.text = "+" .. tostring(t.goldAmount)
      t.x = x
      t.y = y - 10
      t.vx = 0
      t.vy = -2.2
      t.life = 28
      t.maxLife = 28
      return
    end
  end
  if n >= graphicsQuality.getMaxDamageTexts() then
    list[1] = list[n]
    list[n] = nil
    n = n - 1
  end
  list[n + 1] = {
    x = x,
    y = y - 10,
    vx = 0,
    vy = -2.2,
    text = "+" .. tostring(gain),
    color = "#ffd166",
    isCrit = false,
    isGoldGain = true,
    goldAmount = gain,
    life = 28,
    maxLife = 28,
  }
end

function M.getGemConfig(xp)
  xp = xp or 1
  if xp >= 50 then
    return { radius = 10.5, color = "#e056fd", isSuper = true, tier = 4 }
  elseif xp >= 6 then
    return { radius = 6.5, color = "#f1c40f", isSuper = false, tier = 3 }
  elseif xp >= 3 then
    return { radius = 5.0, color = "#2ecc71", isSuper = false, tier = 2 }
  else
    return { radius = 3.5, color = "#00d2d3", isSuper = false, tier = 1 }
  end
end

function M.spawnGem(world, x, y, value, isSuper, forcedPull)
  if not world or not world.gems then return nil end
  local gems = world.gems
  local xp = value or 1

  if not isSuper then
    local checkCount = min(#gems, 14)
    for k = #gems, #gems - checkCount + 1, -1 do
      local existing = gems[k]
      if existing and not existing.isSuper then
        local dx = existing.x - x
        local dy = existing.y - y
        if dx * dx + dy * dy <= 38 * 38 then
          existing.value = (existing.value or 0) + xp
          local cfg = M.getGemConfig(existing.value)
          existing.radius = cfg.radius
          existing.color = cfg.color
          existing.isSuper = cfg.isSuper
          existing.tier = cfg.tier
          if forcedPull then
            existing.forcedPull = true
            existing.magnetized = true
          end
          return existing
        end
      end
    end
  end

  if #gems >= MAX_GEMS then
    local target = gems[random(1, #gems)]
    target.value = (target.value or 0) + xp
    local cfg = M.getGemConfig(target.value)
    target.radius = cfg.radius
    target.color = cfg.color
    target.isSuper = cfg.isSuper
    target.tier = cfg.tier
    return target
  end

  local cfg = M.getGemConfig(xp)
  local gem = {
    x = x,
    y = y,
    z = 0,
    vz = forcedPull and 0 or -(2.1 + random() * 1.4),
    bVx = forcedPull and 0 or (random() - 0.5) * 1.35,
    bVy = forcedPull and 0 or (random() - 0.5) * 1.35,
    isResting = not not forcedPull,
    radius = cfg.radius,
    color = cfg.color,
    value = xp,
    tier = cfg.tier,
    isSuper = not not (isSuper or cfg.isSuper),
    forcedPull = not not forcedPull,
    magnetized = not not forcedPull,
    pullStage = forcedPull and "PULL" or nil,
    recoilTimer = 0,
    recoilDirX = 0,
    recoilDirY = 0,
    pullSpeed = forcedPull and 12 or 0,
    trailX = x,
    trailY = y,
    pulseOffset = random() * TAU,
    speed = forcedPull and 14 or 0,
  }
  gems[#gems + 1] = gem
  return gem
end

function M.spawnDrop(world, x, y, kind, value)
  if not world or not world.drops then return nil end
  if #world.drops >= MAX_DROPS then return nil end
  local normKind = kind or "HEART"
  if normKind == "HP" then normKind = "HEART" end
  if normKind ~= "HEART" and normKind ~= "GOLD" then
    return nil
  end
  local dr = {
    x = x,
    y = y,
    z = 0,
    vz = -(2.6 + random() * 1.3),
    bVx = (random() - 0.5) * 1.5,
    bVy = (random() - 0.5) * 1.5,
    isResting = false,
    kind = normKind,
    type = normKind,
    radius = 8,
    value = value or (normKind == "GOLD" and 4 or 1),
    life = 1200,
    maxLife = 1200,
    bobPhase = random() * TAU,
    spinPhase = random() * TAU,
    magnetized = false,
    pullStage = nil,
    recoilTimer = 0,
    recoilDirX = 0,
    recoilDirY = 0,
    pullSpeed = 0,
    trailX = x,
    trailY = y,
  }
  world.drops[#world.drops + 1] = dr
  return dr
end

function M.spawnChest(world, x, y, isGoldChest, tier, opts)
  if not world or not world.chests then return nil end
  opts = opts or {}
  local resolvedTier = tier or (isGoldChest and "BOSS" or "MINI_BOSS")
  x, y = arenaObstacles.findClearPosition(world.arenaTheme, x, y, 22)
  if resolvedTier == "NORMAL" then resolvedTier = "BOSS" end
  local isMini = (resolvedTier == "MINI_BOSS")
  local isResting = not not opts.isResting
  local ch = {
    x = x,
    y = y,
    z = opts.z or 0,
    vz = isResting and 0 or (opts.vz or (isMini and -4.5 or -5.8)),
    gravity = 0.32,
    bounce = 0.52,
    radius = isMini and 15 or 18,
    isGoldChest = not not isGoldChest or (resolvedTier == "LEGENDARY_ALTAR") or (resolvedTier == "BOSS"),
    tier = resolvedTier,
    isResting = isResting,
    sparkleTimer = 0,
    opened = false,
    pulseOffset = random() * TAU,
    pulsePhase = 0,
  }
  world.chests[#world.chests + 1] = ch
  return ch
end

function M.spawnProp(_world, _player)
  -- Destructible scenery crates/props removed intentionally.
  return nil
end

function M.spawnInitialProps(world, _centerX, _centerY)
  if not world then return end
  world.worldProps = {}
end

local function compressGems(gems, player)
  if #gems <= 70 then return end
  local offscreen = {}
  local keepDistSq = 720 * 720
  for i = #gems, 1, -1 do
    local g = gems[i]
    local dx = g.x - player.x
    local dy = g.y - player.y
    if dx * dx + dy * dy > keepDistSq then
      offscreen[#offscreen + 1] = i
    end
  end
  if #offscreen >= 10 then
    local accXp = 0
    local first = gems[offscreen[1]]
    local tx, ty = first.x, first.y
    for j = 1, #offscreen do
      accXp = accXp + (gems[offscreen[j]].value or 1)
    end
    local remIdx = #offscreen
    local writeIdx = 1
    for readIdx = 1, #gems do
      if remIdx >= 1 and readIdx == offscreen[remIdx] then
        remIdx = remIdx - 1
      else
        gems[writeIdx] = gems[readIdx]
        writeIdx = writeIdx + 1
      end
    end
    for i = writeIdx, #gems do gems[i] = nil end
    local cfg = M.getGemConfig(accXp)
    gems[#gems + 1] = {
      x = tx, y = ty,
      radius = cfg.radius, color = cfg.color, value = accXp,
      tier = cfg.tier, isSuper = cfg.isSuper,
      pulseOffset = random() * TAU, magnetized = false, speed = 0,
    }
  end
end

function M.purgeWorldForFinalBoss(world, player, cx, cy, arenaR)
  if not world then return end
  local totalXp = 0
  for i = 1, #(world.gems or {}) do
    totalXp = totalXp + (world.gems[i].value or 1)
  end
  world.gems = {}
  if totalXp > 0 and player then
    local cfg = M.getGemConfig(totalXp)
    world.gems[1] = {
      x = player.x * 0.75 + (cx or player.x) * 0.25,
      y = player.y * 0.75 + (cy or player.y) * 0.25,
      value = totalXp,
      radius = max(12, cfg.radius),
      color = "#00cec9",
      tier = 4,
      isSuper = true,
      isSuperOrb = true,
      forcedPull = false,
      magnetized = false,
      pulseOffset = 0,
      speed = 0,
    }
  end
  world.worldProps = {}
  world.drops = {}
  world.acidPuddles = {}
  world.dyingEnemies = {}
  environment.clearBloodSplats()
  groundCracks.clearGroundCraters()
  for i = 1, #(world.chests or {}) do
    local ch = world.chests[i]
    local dx, dy = ch.x - (cx or 0), ch.y - (cy or 0)
    local d = sqrt(dx * dx + dy * dy)
    local lim = max(120, (arenaR or 620) - 100)
    if d > lim and d > 0.01 then
      ch.x = (cx or 0) + (dx / d) * lim
      ch.y = (cy or 0) + (dy / d) * lim
      ch.z = 0
      ch.vz = 0
      ch.isResting = true
    end
  end
end

function M.update(world, player, playerMod, dt60, audioMod, worldMod, opts)
  if not world or not player then return end
  local pr = player.radius or 14
  local magnetR = player.magnet or 65
  local magnetR2 = magnetR * magnetR

  -- 1. World Props disabled (keep empty so legacy/stale props never persist)
  if world.worldProps and #world.worldProps > 0 then
    world.worldProps = {}
  end

  -- 2. Field Drops (HEART / GOLD only; MAGNET & CLOCK removed) with bounce, short magnet & 20s expiration
  local dropMagnetR = min(96, max(58, magnetR * 0.62))
  local dropMagnetR2 = dropMagnetR * dropMagnetR
  local drops = world.drops
  for i = #drops, 1, -1 do
    local dr = drops[i]
    local dk = dr.kind or dr.type
    if dk == "HP" then dk = "HEART" end
    dr.life = (dr.life ~= nil and dr.life or 1200) - dt60
    if dr.life <= 0 or (dk ~= "HEART" and dk ~= "GOLD") then
      table.remove(drops, i)
    else
      dr.bobPhase = (dr.bobPhase or 0) + 0.08 * dt60
      -- Parabolic spawn bounce while not resting or magnetized
      if not dr.isResting and not dr.magnetized and ((dr.vz and dr.vz ~= 0) or (dr.z or 0) < 0) then
        dr.x = dr.x + (dr.bVx or 0) * dt60
        dr.y = dr.y + (dr.bVy or 0) * dt60
        dr.z = (dr.z or 0) + (dr.vz or 0) * dt60
        dr.vz = (dr.vz or 0) + 0.28 * dt60
        if dr.z >= 0 then
          dr.z = 0
          if abs(dr.vz) > 1.0 then
            dr.vz = -dr.vz * 0.42
            dr.bVx = (dr.bVx or 0) * 0.45
            dr.bVy = (dr.bVy or 0) * 0.45
          else
            dr.vz = 0; dr.bVx = 0; dr.bVy = 0; dr.isResting = true
          end
        end
      end

      local dx = player.x - dr.x
      local dy = player.y - dr.y
      local sumR = pr + (dr.radius or 8)
      local d2 = dx * dx + dy * dy

      -- Short magnetic pull with anticipation recoil + acceleration for Hearts & Coins
      if d2 <= dropMagnetR2 or dr.magnetized then
        local d = max(0.001, sqrt(d2))
        if not dr.magnetized then
          dr.magnetized = true
          dr.isResting = true
          dr.z = 0
          dr.trailX = dr.x
          dr.trailY = dr.y
          dr.pullStage = (d2 <= sumR * sumR) and "PULL" or "RECOIL"
          dr.recoilTimer = 5
          dr.recoilDirX = -dx / d
          dr.recoilDirY = -dy / d
          dr.pullSpeed = 3.2
        end
        if dr.pullStage == "RECOIL" then
          local kick = 2.0 * max(0, (dr.recoilTimer or 0) / 5) * dt60
          dr.x = dr.x + (dr.recoilDirX or 0) * kick
          dr.y = dr.y + (dr.recoilDirY or 0) * kick
          dr.recoilTimer = (dr.recoilTimer or 0) - dt60
          if dr.recoilTimer <= 0 then
            dr.pullStage = "PULL"
          end
        else
          local lag = min(1, 0.34 * dt60)
          dr.trailX = (dr.trailX or dr.x) + (dr.x - (dr.trailX or dr.x)) * lag
          dr.trailY = (dr.trailY or dr.y) + (dr.y - (dr.trailY or dr.y)) * lag
          dr.pullSpeed = min(10.5, (dr.pullSpeed or 3.2) + 0.72 * dt60)
          local step = min(d, dr.pullSpeed * dt60)
          dr.x = dr.x + (dx / d) * step
          dr.y = dr.y + (dy / d) * step
        end
        dx = player.x - dr.x
        dy = player.y - dr.y
        d2 = dx * dx + dy * dy
      end

      if d2 <= sumR * sumR then
        if dk == "HEART" then
          local healAmt
          if (dr.value or 1) > 1 then
            healAmt = floor(player.maxHp * 0.25 * (player.healingMultiplier or 1.0) + 0.5)
          else
            healAmt = floor(35 * (player.healingMultiplier or 1.0) + 0.5)
          end
          player.hp = min(player.maxHp, player.hp + healAmt)
          combat.addDamageText(world, player.x, player.y, "+" .. tostring(healAmt) .. " HP", "#2ecc71", false)
          spawnPickupRing(world, player.x, player.y, 42, "#2ecc71", 18)
          spawnPickupParticles(world, player.x, player.y, "#2ecc71", 3, "cross", {
            spdMin = 0.8, spdMax = 2.0, baseVy = -1.4, vyAccel = -0.05, drag = 0.94,
            lifeMin = 22, lifeMax = 28, size = 4.6, spreadX = 16, spreadY = 12,
          })
          spawnPickupParticles(world, player.x, player.y, "#55efc4", 2, "cross", {
            spdMin = 0.6, spdMax = 1.6, baseVy = -1.6, vyAccel = -0.06, drag = 0.94,
            lifeMin = 20, lifeMax = 26, size = 3.8, spreadX = 14, spreadY = 10,
          })
          spawnPickupParticles(world, player.x, player.y, "#ff4757", 3, "diamond", {
            spdMin = 1.6, spdMax = 3.2, drag = 0.90, lifeMin = 16, lifeMax = 22, size = 3.0,
          })
          if audioMod and audioMod.play then
            if not audioMod.play("heal", 0.88) then audioMod.play("gem") end
          end
        elseif dk == "GOLD" then
          local gain = max(1, floor((dr.value or 5) * (player.goldMultiplier or 1.0) + 0.5))
          world.goldEarned = (world.goldEarned or 0) + gain
          addOrMergeGoldText(world, player.x, player.y, gain)
          spawnPickupRing(world, player.x, player.y, 24, "#f1c40f", 12)
          spawnPickupParticles(world, player.x, player.y, "#ffd166", 3, "diamond", {
            spdMin = 1.8, spdMax = 3.6, drag = 0.90, lifeMin = 14, lifeMax = 20, size = 3.2,
          })
          spawnPickupParticles(world, player.x, player.y, "#fff3b0", 2, "diamond", {
            spdMin = 1.2, spdMax = 2.6, drag = 0.88, lifeMin = 12, lifeMax = 18, size = 2.6,
          })
          if audioMod and audioMod.play then
            audioMod.play("card_select", 0.52, { pitch = 1.35, noJitter = true })
          end
        end
        table.remove(drops, i)
      end
    end
  end

  -- 3. Treasure Chests (2.5D Ballistic Bounce Physics + Resting Sparkles)
  local chests = world.chests
  for i = #chests, 1, -1 do
    local ch = chests[i]
    ch.pulsePhase = (ch.pulsePhase or 0) + 0.06 * dt60
    local sparkCol = (ch.tier == "MINI_BOSS") and "#3498db" or ((ch.tier == "LEGENDARY_ALTAR") and "#ff3838" or "#f1c40f")

    if not ch.isResting then
      ch.z = (ch.z or 0) + (ch.vz or 0) * dt60
      ch.vz = (ch.vz or 0) + (ch.gravity or 0.32) * dt60
      if ch.z >= 0 then
        ch.z = 0
        if abs(ch.vz) > 1.1 then
          ch.vz = -ch.vz * (ch.bounce or 0.52)
          combat.addHitParticles(world, ch.x, ch.y, sparkCol, 4)
          if audioMod and audioMod.play then audioMod.play("hit") end
        else
          ch.vz = 0
          ch.isResting = true
          combat.addHitParticles(world, ch.x, ch.y, sparkCol, 8)
        end
      end
    else
      ch.sparkleTimer = (ch.sparkleTimer or 0) + dt60
      if ch.sparkleTimer > 35 then
        ch.sparkleTimer = 0
        combat.addHitParticles(world, ch.x + (random() - 0.5) * 16, ch.y + (random() - 0.5) * 12, sparkCol, 1)
      end
    end

    if ch.isResting or abs(ch.z or 0) < 5 then
      local dx = player.x - ch.x
      local dy = player.y - ch.y
      local touchR = pr + (ch.radius or 18)
      if dx * dx + dy * dy <= touchR * touchR then
        local tier = ch.tier or "BOSS"
        if tier == "NORMAL" then tier = "BOSS" end
        if opts and opts.onOpenChestModal then
          table.remove(chests, i)
          opts.onOpenChestModal(tier, ch)
          break
        end
        local goldBonus = (tier == "LEGENDARY_ALTAR") and 40 or ((tier == "BOSS") and 50 or (ch.isGoldChest and 45 or 20))
        world.goldEarned = (world.goldEarned or 0) + floor(goldBonus * (player.goldMultiplier or 1.0))
        if tier == "LEGENDARY_ALTAR" then
          player.hp = player.maxHp
        else
          player.hp = min(player.maxHp, player.hp + floor(player.maxHp * 0.20))
        end
        local pickCount = (tier == "LEGENDARY_ALTAR" or tier == "BOSS") and 2 or 1
        local picked = playerMod.generateUpgradeChoices(player, pickCount, { allowDestiny = false, excludeHeal = (tier == "LEGENDARY_ALTAR") })
        local evoText = nil
        for pIdx = 1, #picked do
          local evos = playerMod.applyUpgradeEffect(picked[pIdx].id, player)
          if evos and #evos > 0 then evoText = evos[1] end
        end
        if tier == "BOSS" and opts and opts.onBossChestCollected then
          opts.onBossChestCollected(world, worldMod)
        end
        if worldMod and worldMod.announce then
          if evoText then
            worldMod.announce(world, "ARMA EVOLUÍDA: " .. evoText, { 1.0, 0.84, 0.25 }, 3.2)
          elseif tier == "LEGENDARY_ALTAR" then
            worldMod.announce(world, "BAÚ DO ALTAR! HP CHEIO + " .. tostring(goldBonus) .. " OURO", { 1.0, 0.84, 0.25 }, 2.6)
          else
            worldMod.announce(world, "BAÚ ENCONTRADO! +" .. tostring(goldBonus) .. " OURO", { 0.96, 0.78, 0.25 }, 2.2)
          end
        end
        if audioMod and audioMod.play then audioMod.play(evoText and "evolution" or "chest_fanfare") end
        table.remove(chests, i)
      end
    end
  end

  -- 4. Compress distant XP gems & bounce / anticipation recoil / accelerate / collect active gems
  local gems = world.gems
  compressGems(gems, player)
  local writeIdx = 1
  for i = 1, #gems do
    local g = gems[i]
    if not g.isResting and not g.magnetized and ((g.vz and g.vz ~= 0) or (g.z or 0) < 0) then
      g.x = g.x + (g.bVx or 0) * dt60
      g.y = g.y + (g.bVy or 0) * dt60
      g.z = (g.z or 0) + (g.vz or 0) * dt60
      g.vz = (g.vz or 0) + 0.25 * dt60
      if g.z >= 0 then
        g.z = 0
        if abs(g.vz) > 0.95 then
          g.vz = -g.vz * 0.40
          g.bVx = (g.bVx or 0) * 0.45
          g.bVy = (g.bVy or 0) * 0.45
        else
          g.vz = 0; g.bVx = 0; g.bVy = 0; g.isResting = true
        end
      end
    end

    local dx = player.x - g.x
    local dy = player.y - g.y
    local d2 = dx * dx + dy * dy
    local gr = g.radius or 4.5
    local collectR = pr + gr
    if d2 <= magnetR2 or g.forcedPull or g.magnetized then
      local d = max(0.001, sqrt(d2))
      if not g.magnetized then
        g.magnetized = true
        g.isResting = true
        g.z = 0
        g.trailX = g.x
        g.trailY = g.y
        g.pullStage = (d2 <= collectR * collectR) and "PULL" or "RECOIL"
        g.recoilTimer = g.forcedPull and 3 or 6
        g.recoilDirX = -dx / d
        g.recoilDirY = -dy / d
        g.pullSpeed = g.forcedPull and 11 or 3.5
      end
      if g.pullStage == "RECOIL" then
        local denom = g.forcedPull and 3 or 6
        local kick = 2.2 * max(0, (g.recoilTimer or 0) / denom) * dt60
        g.x = g.x + (g.recoilDirX or 0) * kick
        g.y = g.y + (g.recoilDirY or 0) * kick
        g.recoilTimer = (g.recoilTimer or 0) - dt60
        if g.recoilTimer <= 0 then
          g.pullStage = "PULL"
        end
      else
        local lag = min(1, 0.30 * dt60)
        g.trailX = (g.trailX or g.x) + (g.x - (g.trailX or g.x)) * lag
        g.trailY = (g.trailY or g.y) + (g.y - (g.trailY or g.y)) * lag
        local maxSpd = g.forcedPull and 18 or 13.5
        local accel = g.forcedPull and 0.95 or 0.78
        g.pullSpeed = min(maxSpd, (g.pullSpeed or 5) + accel * dt60)
        local step = min(d, g.pullSpeed * dt60)
        g.x = g.x + (dx / d) * step
        g.y = g.y + (dy / d) * step
      end
      dx = player.x - g.x
      dy = player.y - g.y
      d2 = dx * dx + dy * dy
    end

    if d2 <= collectR * collectR then
      playerMod.gainXp(world, g.value, audioMod, opts)
      if audioMod and audioMod.play then audioMod.play("gem") end
      local isSuper = not not (g.isSuper or g.isSuperOrb or (g.tier == 4))
      local isGold = (not isSuper) and (g.tier == 3 or g.color == "#f1c40f")
      local pCount = isSuper and 7 or (isGold and 4 or 2)
      local pColor = g.color or (isSuper and "#e056fd" or (isGold and "#f1c40f" or "#00d2d3"))
      spawnPickupParticles(world, player.x, player.y, pColor, pCount, "diamond", {
        spdMin = isSuper and 2.0 or 1.4,
        spdMax = isSuper and 4.4 or 3.1,
        drag = 0.88,
        lifeMin = isSuper and 18 or 14,
        lifeMax = isSuper and 22 or 18,
        size = isSuper and 3.8 or (isGold and 3.1 or 2.6),
      })
      if isSuper then
        spawnPickupRing(world, player.x, player.y, 48, pColor, 18)
      elseif isGold then
        spawnPickupRing(world, player.x, player.y, 28, pColor, 12)
      end
    else
      gems[writeIdx] = g
      writeIdx = writeIdx + 1
    end
  end
  for i = writeIdx, #gems do gems[i] = nil end
end

return M
