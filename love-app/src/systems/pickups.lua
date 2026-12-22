-- Pickups System: 4-Tier XP Gems, HEART/MAGNET/CLOCK/GOLD Drops, 2.5D Bouncing Chests & Destructible Props
-- 1:1 parity with src/systems/pickups.js & src/entities/enemies/spawner.js:spawnProp

local environment = require("src.render.environment")
local groundCracks = require("src.render.groundCracks")
local combat = require("src.systems.combat")
local i18n = require("src.core.i18n")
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
    radius = cfg.radius,
    color = cfg.color,
    value = xp,
    tier = cfg.tier,
    isSuper = not not (isSuper or cfg.isSuper),
    forcedPull = not not forcedPull,
    magnetized = not not forcedPull,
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
  local dr = {
    x = x,
    y = y,
    kind = normKind,
    type = normKind,
    radius = 8,
    value = value or 1,
    life = 1200,
    maxLife = 1200,
    bobPhase = random() * TAU,
    magnetized = false,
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

  -- 2. Field Drops (HEART / MAGNET / CLOCK / GOLD) with 20s expiration
  local drops = world.drops
  for i = #drops, 1, -1 do
    local dr = drops[i]
    dr.life = (dr.life ~= nil and dr.life or 1200) - dt60
    if dr.life <= 0 then
      table.remove(drops, i)
    else
      dr.bobPhase = (dr.bobPhase or 0) + 0.08 * dt60
      local dx = player.x - dr.x
      local dy = player.y - dr.y
      local sumR = pr + (dr.radius or 8)
      local d2 = dx * dx + dy * dy
      local dk = dr.kind or dr.type
      if d2 <= sumR * sumR then
        if dk == "HEART" or dk == "HP" then
          local healAmt
          if (dr.value or 1) > 1 then
            healAmt = floor(player.maxHp * 0.25 * (player.healingMultiplier or 1.0) + 0.5)
          else
            healAmt = floor(35 * (player.healingMultiplier or 1.0) + 0.5)
          end
          player.hp = min(player.maxHp, player.hp + healAmt)
          combat.addDamageText(world, player.x, player.y, "+" .. tostring(healAmt) .. " HP", "#2ecc71", false)
          if audioMod and audioMod.play then audioMod.play("gem") end
        elseif dk == "MAGNET" then
          local gems = world.gems or {}
          for j = 1, #gems do
            gems[j].forcedPull = true
            gems[j].magnetized = true
          end
          combat.addDamageText(world, player.x, player.y, i18n.t("match.combat.magnet"), "#00d2d3", true)
          if audioMod and audioMod.play then audioMod.play("chest") end
        elseif dk == "CLOCK" then
          world.freezeTimer = 240
          combat.addDamageText(world, player.x, player.y, i18n.t("match.combat.freeze"), "#3498db", true)
          if audioMod and audioMod.play then audioMod.play("freeze") end
        elseif dk == "GOLD" then
          local gain = max(1, floor((dr.value or 5) * (player.goldMultiplier or 1.0) + 0.5))
          world.goldEarned = (world.goldEarned or 0) + gain
          if audioMod and audioMod.play then audioMod.play("click") end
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

  -- 4. Compress distant XP gems & pull/collect active gems
  local gems = world.gems
  compressGems(gems, player)
  local writeIdx = 1
  for i = 1, #gems do
    local g = gems[i]
    local dx = player.x - g.x
    local dy = player.y - g.y
    local d2 = dx * dx + dy * dy
    local gr = g.radius or 4.5
    if d2 <= magnetR2 or g.forcedPull or g.magnetized then
      local d = max(1, sqrt(d2))
      local pullSpd = g.forcedPull and 14 or 7.5
      g.x = g.x + (dx / d) * pullSpd * dt60
      g.y = g.y + (dy / d) * pullSpd * dt60
    end
    local collectR = pr + gr
    if d2 <= collectR * collectR then
      playerMod.gainXp(world, g.value, audioMod, opts)
      if audioMod and audioMod.play then audioMod.play("gem") end
    else
      gems[writeIdx] = g
      writeIdx = writeIdx + 1
    end
  end
  for i = writeIdx, #gems do gems[i] = nil end
end

return M
