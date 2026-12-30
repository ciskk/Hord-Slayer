-- Unified Boss Hazards Engine: bossShockwaves, bossTelegraphs (11 types), bossProjectiles (boomerang/homing)
-- Routes ALL player damage cleanly through combat.applyPlayerDamage with OSP + shield + armor + phoenix protection.

local M = {}

local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor
local random = math.random
local PI = math.pi
local TAU = PI * 2

function M.addShockwave(world, opts)
  if not world or not world.bossShockwaves then return nil end
  local list = world.bossShockwaves
  local sw = {
    x = opts.x or 0,
    y = opts.y or 0,
    radius = opts.radius or 16,
    maxRadius = opts.maxRadius or 240,
    speed = opts.speed or 5.5,
    damage = opts.damage or 0,
    knockback = opts.knockback or 0,
    spawnGrace = opts.spawnGrace or 0,
    color = opts.color or "#e67e22",
    colorRgb = opts.colorRgb,
    isReaperWave = not not opts.isReaperWave,
    isSpectral = not not opts.isSpectral,
    thickness = opts.thickness,
    aspectY = opts.aspectY,
    visualHidden = not not opts.visualHidden,
    hitPlayer = false,
  }
  list[#list + 1] = sw
  return sw
end

local BOSS_FOLLOW_TYPES = {
  SCYTHE_CLEAVE = true,
  MIST_DASH_LANE = true,
  REPULSION = true,
  DIMENSIONAL_CLEAVE = true,
}

function M.addTelegraph(world, opts)
  if not world or not world.bossTelegraphs then return nil end
  local list = world.bossTelegraphs
  local tp = opts.type or "DEFAULT"
  local followBoss = opts.followBoss
  if followBoss == nil then
    followBoss = (opts.boss ~= nil) and (BOSS_FOLLOW_TYPES[tp] == true)
  end
  local t = {
    type = tp,
    x = opts.x or 0,
    y = opts.y or 0,
    originX = opts.originX or opts.x or 0,
    originY = opts.originY or opts.y or 0,
    startX = opts.startX,
    startY = opts.startY,
    radius = opts.radius or 60,
    length = opts.length or 320,
    width = opts.width or 68,
    angle = opts.angle or 0,
    arcHalf = opts.arcHalf or (PI * 0.52),
    timer = opts.timer or 45,
    maxTimer = opts.maxTimer or opts.timer or 45,
    damage = opts.damage or 40,
    color = opts.color or "#e74c3c",
    boss = opts.boss,
    followBoss = followBoss,
    offsetX = opts.offsetX or 0,
    offsetY = opts.offsetY or 0,
    nodeIndex = opts.nodeIndex or 0,
    seed = opts.seed or 0,
    spawnLavaPuddle = not not opts.spawnLavaPuddle,
    puddleRadius = opts.puddleRadius,
    puddleLife = opts.puddleLife,
    puddleDmg = opts.puddleDmg,
    lockFraction = opts.lockFraction,
    locked = not not opts.locked,
    isPhase2 = not not opts.isPhase2,
    morph = opts.morph or 0,
    sweepDir = opts.sweepDir,
    gapAng = opts.gapAng,
    gapHalf = opts.gapHalf,
    windupFrames = opts.windupFrames,
    ringFrames = opts.ringFrames,
  }
  list[#list + 1] = t
  return t
end

function M.addBossProjectile(world, opts)
  if not world or not world.bossProjectiles then return nil end
  local list = world.bossProjectiles
  local bp = {
    type = opts.type or "SOUL_SCYTHE",
    x = opts.x or 0,
    y = opts.y or 0,
    vx = opts.vx or 0,
    vy = opts.vy or 0,
    radius = opts.radius or 20,
    damage = opts.damage or 40,
    life = opts.life or 140,
    maxLife = opts.maxLife or opts.life or 140,
    angle = opts.angle or 0,
    color = opts.color or "#00cec9",
    isReturning = false,
    speed = opts.speed,
    turnRate = opts.turnRate,
    spinSpeed = opts.spinSpeed,
    owner = opts.owner,
    startX = opts.startX or opts.x or 0,
    startY = opts.startY or opts.y or 0,
    startZ = opts.startZ or 0,
    targetX = opts.targetX or opts.x or 0,
    targetY = opts.targetY or opts.y or 0,
    arcHeight = opts.arcHeight or 90,
    arcZ = opts.startZ or 0,
    impactRadius = opts.impactRadius or 44,
    puddleRadius = opts.puddleRadius or 44,
    puddleLife = opts.puddleLife or 240,
    puddleDmg = opts.puddleDmg or 11,
    isPhase2 = not not opts.isPhase2,
  }
  list[#list + 1] = bp
  return bp
end

function M.applyHazardDamage(world, player, rawDmg, opts, combat)
  if not world or not player or not combat or player.hp <= 0 then return 0 end
  opts = opts or {}
  if not opts.ignoreIFrames and (player.bossIFrames or 0) > 0 then
    return 0
  end
  local dmg = rawDmg or 0
  -- One-shot protection (>= 90% HP cannot die from single boss hazard hit -> clamp 80% maxHp)
  if (player.hp / max(1, player.maxHp or 100)) >= 0.90 and dmg >= player.hp then
    dmg = floor((player.maxHp or 100) * 0.80)
    opts.bossIFrames = max(opts.bossIFrames or 20, 36)
  end
  return combat.applyPlayerDamage(world, player, dmg, {
    source = opts.source or "BOSS_HAZARD",
    attacker = opts.attacker,
    bossIFrames = opts.bossIFrames or 20,
    iFrames = opts.iFrames or 20,
    knockback = opts.knockback or 0,
    knockbackOriginX = opts.knockbackOriginX,
    knockbackOriginY = opts.knockbackOriginY,
    noKnockback = (opts.knockback or 0) <= 0,
    audioMod = opts.audioMod,
    cam = opts.cam,
    shake = opts.shake or 8,
    oneShotCap = true,
  })
end

function M.applyBossPatternDamage(world, player, rawDmg, boss, opts, combat)
  if not world or not player or player.hp <= 0 then return 0 end
  if (player.bossIFrames or 0) > 0 or (player.dashDuration or 0) > 0 or (player.ignisDashDuration or 0) > 0 or (player.invisTimer or 0) > 0 then
    return 0
  end
  opts = opts or {}
  opts.bossIFrames = opts.bossIFrames or 26
  opts.attacker = boss
  opts.source = opts.source or ("BOSS_PATTERN_" .. tostring(boss and boss.bossId or 0))
  return M.applyHazardDamage(world, player, rawDmg, opts, combat)
end

function M.syncFollowingTelegraphs(world)
  local tels = world and world.bossTelegraphs
  if not tels then return end
  for i = #tels, 1, -1 do
    local tel = tels[i]
    if tel and tel.followBoss and tel.boss then
      if tel.boss.dead or (tel.boss.hp or 0) <= 0 then
        table.remove(tels, i)
      else
        tel.x = (tel.boss.x or tel.x) + (tel.offsetX or 0)
        tel.y = (tel.boss.y or tel.y) + (tel.offsetY or 0)
      end
    end
  end
end

local function spawnLavaPuddle(world, x, y, radius, life, dmg)
  if world and world.acidPuddles and #world.acidPuddles < 48 then
    local l = life or 210
    world.acidPuddles[#world.acidPuddles + 1] = {
      x = x, y = y,
      radius = radius or 34,
      life = l,
      maxLife = l,
      isFire = true,
      isEnemy = true,
      isMonolithLava = true,
      seed = ((x * 12.9898 + y * 78.233) % 100),
      dmg = dmg or 12,
      tickTimer = 0,
    }
  end
end

local function triggerTelegraph(world, player, tel, combat, audioMod, cam)
  if tel.followBoss and tel.boss and not tel.boss.dead then
    tel.x = (tel.boss.x or tel.x) + (tel.offsetX or 0)
    tel.y = (tel.boss.y or tel.y) + (tel.offsetY or 0)
  end
  local tp = tel.type
  if tp == "MIST_DASH_LANE" or tp == "FUSE_INDICATOR" or tp == "REPULSION"
    or tp == "SAND_BOIL_BREACH" or tp == "SAND_LEAP_LAND" or tp == "SAND_COIL_LANE"
    or tp == "SAND_TAIL_SWEEP" or tp == "SAND_RING_GAP" then
    return
  end

  local dx = player.x - tel.x
  local dy = player.y - tel.y
  local dist = sqrt(dx * dx + dy * dy)

  if tp == "VAMPIRE_TELEPORT" then
    if tel.boss and not tel.boss.dead then
      local b = tel.boss
      b.x = tel.x
      b.y = tel.y
      b.mistState = "IDLE"
      b.isTeleporting = false
      -- Combo 1: TELEPORT chains straight into a readable CLEAVE!
      local enr = b.isEnraged
      b.currentSkill = "CLEAVE"
      b.lastUsedSkill = "CLEAVE"
      b.aimAngle = atan2(player.y - tel.y, player.x - tel.x)
      b.facing = (cos(b.aimAngle) >= 0) and 1 or -1
      b.actionState = "WINDUP"
      b.actionTimer = enr and 28 or 38
      M.addTelegraph(world, {
        type = "SCYTHE_CLEAVE", x = b.x, y = b.y, angle = b.aimAngle,
        radius = 135, arcHalf = PI * 0.38, timer = b.actionTimer, maxTimer = b.actionTimer,
        damage = floor((b.dmg or 49) * 0.55 + 0.5), color = "#ff4757", boss = b, followBoss = true,
        knockback = 22
      })
    end
    if cam and cam.triggerShake then cam.triggerShake(10) end
    if audioMod and audioMod.play then audioMod.play("boss") end
    combat.addHitParticles(world, tel.x, tel.y, "#160510", 12)
    combat.addHitParticles(world, tel.x, tel.y, "#ff1744", 8)
    if dist < (tel.radius or 72) then
      M.applyHazardDamage(world, player, tel.damage, {
        source = "VAMPIRE_TELEPORT", attacker = { x = tel.x, y = tel.y }, bossIFrames = 22, knockback = 28, audioMod = audioMod, cam = cam
      }, combat)
    end
  elseif tp == "BLOOD_BURST_GEYSER" then
    if cam and cam.triggerShake then cam.triggerShake(6) end
    if audioMod and audioMod.play then audioMod.play("acid") end
    combat.addHitParticles(world, tel.x, tel.y, "#ff1744", 16)
    for k = 0, 4 do
      local a = k * (TAU / 5) + random() * 0.3
      local spd = 3.6 + random() * 1.2
      world.enemyBullets[#world.enemyBullets + 1] = {
        x = tel.x, y = tel.y, vx = cos(a) * spd, vy = sin(a) * spd,
        radius = 6.5, dmg = floor((tel.damage or 17) * 0.6 + 0.5), life = 85,
        color = "#ff1744", kind = "BLOOD_DAGGER", isBoss = true, bossId = tel.boss and tel.boss.bossId or 1, owner = tel.boss, knockback = 10.5
      }
    end
    if dist < (tel.radius or 42) then
      M.applyHazardDamage(world, player, tel.damage, {
        source = "BLOOD_BURST_GEYSER", attacker = { x = tel.x, y = tel.y }, bossIFrames = 22, knockback = 22, audioMod = audioMod, cam = cam
      }, combat)
    end
  elseif tp == "DIMENSIONAL_CLEAVE" then
    local halfLen = (tel.length or 1300) * 0.5
    local ca, sa = cos(tel.angle or 0), sin(tel.angle or 0)
    local proj = dx * ca + dy * sa
    local perpDist = abs(-dx * sa + dy * ca)
    if cam and cam.triggerShake then cam.triggerShake(14) end
    if audioMod and audioMod.play then audioMod.play("warp") end
    combat.addHitParticles(world, player.x, player.y, "#00cec9", 14)
    if abs(proj) <= halfLen and perpDist <= (tel.width or 34) then
      M.applyHazardDamage(world, player, tel.damage, { source = "DIMENSIONAL_CLEAVE", bossIFrames = 24, audioMod = audioMod, cam = cam }, combat)
    end
  elseif tp == "ASTRAL_METEOR_SEAL" then
    if cam and cam.triggerShake then cam.triggerShake(14) end
    if audioMod and audioMod.play then audioMod.play("singularity") end
    combat.addHitParticles(world, tel.x, tel.y, "#e84393", 16)
    M.addShockwave(world, {
      x = tel.x, y = tel.y, radius = 12, maxRadius = tel.radius or 65, speed = 5.5,
      damage = floor((tel.damage or 100) * 0.35 + 0.5), color = "#e84393", colorRgb = "232, 67, 147"
    })
    if dist < (tel.radius or 65) then
      M.applyHazardDamage(world, player, tel.damage, { source = "ASTRAL_METEOR_SEAL", bossIFrames = 22, audioMod = audioMod, cam = cam }, combat)
    end
  elseif tp == "SCYTHE_CLEAVE" then
    if cam and cam.triggerShake then cam.triggerShake(14) end
    if audioMod and audioMod.play then audioMod.play("boss") end
    combat.addHitParticles(world, tel.x, tel.y, tel.color or "#00cec9", 14)
    local ang = atan2(dy, dx)
    local diff = ang - (tel.angle or 0)
    while diff > PI do diff = diff - TAU end
    while diff < -PI do diff = diff + TAU end
    if dist < (tel.radius or 135) and abs(diff) <= (tel.arcHalf or PI * 0.52) then
      local kb = tel.knockback or ((tel.boss and tel.boss.bossId == 1) and 22 or 8)
      M.applyHazardDamage(world, player, tel.damage, {
        source = "SCYTHE_CLEAVE", attacker = tel.boss or { x = tel.x, y = tel.y }, bossIFrames = 24, knockback = kb, audioMod = audioMod, cam = cam
      }, combat)
    end
  elseif tp == "FALLING_ROCK" then
    if cam and cam.triggerShake then cam.triggerShake(10) end
    if audioMod and audioMod.play then audioMod.play("altar_stone_thud") end
    local gcMod = package.loaded["src.render.groundCracks"]
    if gcMod and gcMod.addGroundCrater then
      gcMod.addGroundCrater(tel.x, tel.y + 6, random() * TAU, (tel.radius or 44) * 1.15, 2, false, 0)
    end
    local lsMod = package.loaded["src.render.lightingSystem"]
    if lsMod and lsMod.addImpactFlash then
      lsMod.addImpactFlash(tel.x, tel.y, 195, 1.0, 0.64, 0.24, 0.80, 18)
    end
    combat.addHitParticles(world, tel.x, tel.y, "#241d2e", 10)
    combat.addHitParticles(world, tel.x, tel.y, "#ff9436", 12)
    M.addShockwave(world, {
      x = tel.x, y = tel.y, radius = 10, maxRadius = (tel.radius or 44) + 12, speed = 4.2,
      damage = floor((tel.damage or 65) * 0.3 + 0.5), color = "#e67e22"
    })
    if tel.spawnLavaPuddle then
      spawnLavaPuddle(world, tel.x, tel.y, tel.puddleRadius or 36, tel.puddleLife or 210, tel.puddleDmg or 12)
    end
    if dist < (tel.radius or 44) then
      M.applyHazardDamage(world, player, tel.damage, { source = "FALLING_ROCK", bossIFrames = 22, audioMod = audioMod, cam = cam }, combat)
    end
  elseif tp == "FISSURE_NODE" then
    if cam and cam.triggerShake then cam.triggerShake(5) end
    local ni = tel.nodeIndex or 0
    if ni == 1 or ni == 4 or ni == 7 or ni == 10 or ni == 13 then
      if audioMod and audioMod.play then audioMod.play("fire_hit") end
    end
    combat.addHitParticles(world, tel.x, tel.y, "#f39c12", 8)
    if tel.spawnLavaPuddle then
      spawnLavaPuddle(world, tel.x, tel.y, tel.puddleRadius or 24, tel.puddleLife or 180, tel.puddleDmg or 11)
    end
    if dist < (tel.radius or 30) then
      M.applyHazardDamage(world, player, tel.damage, { source = "FISSURE_NODE", bossIFrames = 20, audioMod = audioMod, cam = cam }, combat)
    end
  elseif tp == "ABYSSAL_VOID_RIFT" then
    if cam and cam.triggerShake then cam.triggerShake(8) end
    if audioMod and audioMod.play then audioMod.play("singularity") end
    combat.addHitParticles(world, tel.x, tel.y, "#00cec9", 16)
    M.addShockwave(world, {
      x = tel.x, y = tel.y, radius = 8, maxRadius = (tel.radius or 52) + 14, speed = 6.0,
      damage = floor((tel.damage or 100) * 0.35 + 0.5), color = "#00cec9", colorRgb = "0, 206, 201"
    })
    if dist < (tel.radius or 52) then
      M.applyHazardDamage(world, player, tel.damage, { source = "ABYSSAL_VOID_RIFT", bossIFrames = 22, audioMod = audioMod, cam = cam }, combat)
    end
  else
    if cam and cam.triggerShake then cam.triggerShake(10) end
    if audioMod and audioMod.play then audioMod.play("boss") end
    M.addShockwave(world, {
      x = tel.x, y = tel.y, radius = 12, maxRadius = tel.radius or 75, speed = 4.5,
      damage = floor((tel.damage or 40) * 0.35 + 0.5), color = tel.color or "#e74c3c"
    })
    if dist < (tel.radius or 75) then
      M.applyHazardDamage(world, player, tel.damage, { source = "BOSS_TELEGRAPH", bossIFrames = 22, audioMod = audioMod, cam = cam }, combat)
    end
  end
end

function M.update(world, player, dt60, combat, audioMod, cam)
  if not world or not player then return end
  local boss = world.currentBoss

  -- 1. bossShockwaves
  local waves = world.bossShockwaves or {}
  for i = #waves, 1, -1 do
    local sw = waves[i]
    sw.radius = sw.radius + (sw.speed or 5) * dt60
    if (sw.spawnGrace or 0) > 0 then
      sw.spawnGrace = sw.spawnGrace - dt60
    elseif not sw.hitPlayer then
      local dx = player.x - sw.x
      local dy = player.y - sw.y
      local sDist = sqrt(dx * dx + dy * dy)
      local hitDist = sDist
      if sw.aspectY and sw.aspectY > 0.1 and sw.aspectY ~= 1 then
        local sy = dy / sw.aspectY
        hitDist = sqrt(dx * dx + sy * sy)
      end
      if abs(hitDist - sw.radius) < 16 and (player.bossIFrames or 0) <= 0 and (player.invisTimer or 0) <= 0 and not player.isPhasing and (player.dashDuration or 0) <= 0 and (player.ignisDashDuration or 0) <= 0 then
        sw.hitPlayer = true
        if (sw.knockback or 0) > 0 and sDist > 0.1 then
          local kb = sw.knockback * (player.knockbackReceived or 1.0)
          player.pushVx = (player.pushVx or 0) + (dx / sDist) * kb
          player.pushVy = (player.pushVy or 0) + (dy / sDist) * kb
        end
        if (sw.damage or 0) > 0 then
          M.applyHazardDamage(world, player, sw.damage, { source = "BOSS_SHOCKWAVE", bossIFrames = 24, audioMod = audioMod, cam = cam }, combat)
        else
          player.iFrames = max(player.iFrames or 0, 14)
          local heavyKb = (sw.knockback or 0) >= 50
          if (sw.knockback or 0) > 0 and combat and combat.addHitParticles then
            combat.addHitParticles(world, player.x, player.y, sw.color or "#e8c588", heavyKb and 10 or 6)
          end
          if cam and cam.triggerShake then cam.triggerShake(heavyKb and 11 or 7) end
          if audioMod and audioMod.play then audioMod.play("forcefield") end
        end
      end
    end

    local removeWave = sw.radius >= (sw.maxRadius or 240)
    if not removeWave and boss and (boss.isFinalBoss or boss.arenaRadius) and (sw.damage or 0) > 0 then
      if sw.radius >= (boss.arenaRadius or 620) + 30 then
        removeWave = true
      end
    end
    if removeWave then
      table.remove(waves, i)
    end
  end

  -- 2. bossTelegraphs
  M.syncFollowingTelegraphs(world)
  local tels = world.bossTelegraphs or {}
  for i = #tels, 1, -1 do
    local tel = tels[i]
    tel.timer = tel.timer - dt60
    if tel.timer <= 0 then
      triggerTelegraph(world, player, tel, combat, audioMod, cam)
      table.remove(tels, i)
    end
  end

  -- 3. bossProjectiles (piercing boomerang SOUL_SCYTHE & homing MONOLITH_ORB)
  local bps = world.bossProjectiles or {}
  for i = #bps, 1, -1 do
    local bp = bps[i]
    bp.life = bp.life - dt60
    if bp.type == "BILE_SHARD" then
      bp.angle = atan2(bp.vy or 0, bp.vx or 1)
    elseif bp.type == "SANDSTONE_SHARD" then
      bp.angle = (bp.angle or 0) + (bp.spinSpeed or 0.14) * dt60
    else
      bp.angle = (bp.angle or 0) + 0.3 * dt60
    end

    if bp.type == "BILE_LOB" then
      local u = min(1, max(0, 1 - bp.life / max(1, bp.maxLife or 40)))
      bp.x = bp.startX + (bp.targetX - bp.startX) * u
      bp.y = bp.startY + (bp.targetY - bp.startY) * u
      bp.arcZ = (bp.startZ or 0) * (1 - u) + sin(u * PI) * (bp.arcHeight or 90)
      if bp.life <= 0 then
        local tx, ty = bp.targetX or bp.x, bp.targetY or bp.y
        local ir = bp.impactRadius or 44
        local dx, dy = player.x - tx, player.y - ty
        if dx * dx + dy * dy <= (ir + (player.radius or 14))^2 then
          M.applyHazardDamage(world, player, bp.damage, {
            source = "BILE_LOB", attacker = bp.owner, bossIFrames = 20, audioMod = audioMod, cam = cam, shake = 5
          }, combat)
        end
        if world.acidPuddles and #world.acidPuddles < 48 then
          local pl = bp.puddleLife or 240
          world.acidPuddles[#world.acidPuddles + 1] = {
            x = tx, y = ty,
            radius = bp.puddleRadius or 44,
            life = pl, maxLife = pl,
            isEnemy = true, isCaustic = true, isApophisBile = true,
            color = "#44f05c", dmg = bp.puddleDmg or 11, tickTimer = 0, owner = bp.owner,
          }
        end
        if combat and combat.addHitParticles then
          combat.addHitParticles(world, tx, ty, "#44f05c", 8)
          combat.addHitParticles(world, tx, ty, "#12852a", 5)
        end
        if audioMod and audioMod.play then audioMod.play("acid") end
      end
    else
      if bp.type == "MONOLITH_ORB" then
        local spd = bp.speed or 2.65
        local turnRate = (bp.turnRate or 0.032) * dt60
        local curAng = atan2(bp.vy or 0, bp.vx or 1)
        local targetAng = atan2(player.y - bp.y, player.x - bp.x)
        local diff = targetAng - curAng
        while diff > PI do diff = diff - TAU end
        while diff < -PI do diff = diff + TAU end
        local newAng = curAng + max(-turnRate, min(turnRate, diff))
        bp.vx = cos(newAng) * spd
        bp.vy = sin(newAng) * spd
      elseif bp.type == "SOUL_SCYTHE" then
        if bp.life < (bp.maxLife or 140) * 0.5 then
          if not bp.isReturning then
            bp.isReturning = true
            bp.damage = floor((bp.damage or 40) * 0.75 + 0.5)
          end
          local tx = boss and boss.x or player.x
          local ty = boss and boss.y or player.y
          local ang = atan2(ty - bp.y, tx - bp.x)
          bp.vx = cos(ang) * 4.8
          bp.vy = sin(ang) * 4.8
        end
      end

      bp.x = bp.x + (bp.vx or 0) * dt60
      bp.y = bp.y + (bp.vy or 0) * dt60

      local ocBoss = (boss and boss.bossId == 5 and not boss.dead and boss) or (bp.owner and bp.owner.bossId == 5 and not bp.owner.dead and bp.owner) or nil
      if (bp.type == "SANDSTONE_SHARD" or bp.type == "BILE_SHARD") and ocBoss and ocBoss.outcrops and #ocBoss.outcrops > 0 then
        local apophisMod = package.loaded["src.entities.bosses.apophis"]
        if apophisMod and apophisMod.tryAbsorbProjectileByOutcrops and apophisMod.tryAbsorbProjectileByOutcrops(world, ocBoss, bp, combat, M, audioMod, cam) then
          bp.life = 0
        end
      end

      if bp.life > 0 and (player.bossIFrames or 0) <= 0 and (player.invisTimer or 0) <= 0 and not player.isPhasing then
        local dx = player.x - bp.x
        local dy = player.y - bp.y
        local rSum = (player.radius or 14) + (bp.radius or 20)
        if dx * dx + dy * dy < rSum * rSum then
          local dealt = M.applyHazardDamage(world, player, bp.damage, { source = bp.type or "BOSS_PROJ", attacker = bp.owner, bossIFrames = 18, audioMod = audioMod, cam = cam }, combat)
          if bp.type == "MONOLITH_ORB" then
            combat.addHitParticles(world, bp.x, bp.y, "#f39c12", 10)
            if audioMod and audioMod.play then audioMod.play("fire_hit") end
            bp.life = 0
          elseif (bp.type == "SANDSTONE_SHARD" or bp.type == "BILE_SHARD") and (dealt > 0 or (player.iFrames or 0) <= 0) then
            local pCol = (bp.type == "BILE_SHARD") and "#44f05c" or "#ddb474"
            local sfx = (bp.type == "BILE_SHARD") and "acid" or "altar_stone_thud"
            combat.addHitParticles(world, bp.x, bp.y, pCol, 6)
            if audioMod and audioMod.play then audioMod.play(sfx, 0.60, { pitch = 1.12 }) end
            bp.life = 0
          end
        end
      end
    end

    local expired = bp.life <= 0
    if not expired and boss and boss.arenaRadius then
      local dx = bp.x - (boss.arenaCenterX or boss.x)
      local dy = bp.y - (boss.arenaCenterY or boss.y)
      if dx * dx + dy * dy > ((boss.arenaRadius or 620) + 40)^2 then
        expired = true
      end
    end
    if expired then
      table.remove(bps, i)
    end
  end
end

return M
