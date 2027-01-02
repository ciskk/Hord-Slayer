-- Boss 3: Thanatos, o Ceifador Supremo (src/entities/bosses/supremeReaper/*)
-- 3 Phases (100% -> <60% -> <30% Throne & Dual Scythes), Spirit Lanterns + Lattice, Purgatory Chains 4-Anchor Cage,
-- Death Toll rings w/ 3 safe gaps, active skills (dt60 accumulators) & procedural Reaper render.

local bossPhaseCinematic = require("src.systems.bossPhaseCinematic")
local mats = require("src.render.bosses.supremeReaperMaterials")
local supremeReaperRenderer = require("src.render.bosses.supremeReaperRenderer")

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

local SCISSOR_ORB_OFFSETS = { -1.05, -0.72, 0.72, 1.05 }
local ORBIT_ORB_OFFSETS = { -0.35, 0.0, 0.35 }
local THRONE_SKILLS = {
  "THRONE_DUAL_SWEEP",
  "THRONE_SCISSOR_GUILLOTINE",
  "DEATH_TOLL",
  "THRONE_WELL_RING",
  "THRONE_ORBIT_SCYTHES",
}

M.CONFIG = {
  bossId = 3,
  name = "Thanatos, o Ceifador Supremo",
  title = "CEIFADOR SUPREMO",
  subtitle = "THANATOS, ARAUTO DO VÉU",
  hp = 165000,
  radius = 64,
  speed = 2.1,
  damage = 246,
  xp = 2400,
  color = "#00cec9",
  introDuration = 360,
  deathDuration = mats.DEATH_DURATION,
}

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end
local smoothstep = mats.smoothstep
local seg = mats.seg

local function resetAttackAnim(e)
  local a = e and e.attackAnim
  if not a then return end
  a.active = false
  a.skill = nil
  a.phase = "NONE"
  a.t = 0
  a.elapsed = 0
  a.duration = 1
  a.step = 1
  a.aimLocal = 0
  a.spinAngle = 0
  a.spinSpeed = 0
  a.pulseTimer = 0
  a.pulseDur = 18
  a.blend = 0
  a.holdAfter = 0
end

local function setAttackAnim(e, skill, phase, duration, step)
  local a = e and e.attackAnim
  if not a then return end
  a.active = true
  a.skill = skill
  a.phase = phase
  a.elapsed = 0
  a.t = 0
  a.duration = max(1, duration or 1)
  a.step = step or 1
  if a.blend < 0.35 then a.blend = 0.35 end
  local f = ((e.facing or 1) < 0) and -1 or 1
  local aim = e.aimAngle or 0
  local localAng = atan2(sin(aim), cos(aim) * f)
  a.aimLocal = max(-1.2, min(1.2, localAng))
end

local function triggerAnimPulse(e, dur)
  local a = e and e.attackAnim
  if not a then return end
  a.pulseDur = max(1, dur or 16)
  a.pulseTimer = a.pulseDur
end

local function updateAttackAnim(e, dt60)
  local a = e and e.attackAnim
  if not a then return end
  if a.pulseTimer > 0 then
    a.pulseTimer = max(0, a.pulseTimer - dt60)
  end
  if not a.active then
    if a.blend > 0 then a.blend = max(0, a.blend - 0.10 * dt60) end
    return
  end
  a.elapsed = a.elapsed + dt60
  a.t = clamp01(a.elapsed / max(1, a.duration))
  if a.skill == "VORTEX_HARVEST" and a.phase == "CHANNEL" then
    a.spinSpeed = a.spinSpeed + (0.62 - a.spinSpeed) * min(1, 0.04 * dt60)
    a.spinAngle = (a.spinAngle or 0) + a.spinSpeed * dt60
  end
  if a.phase == "RECOVER" then
    a.blend = max(0, 1.0 - a.t)
    if a.t >= 1.0 then
      resetAttackAnim(e)
    end
  else
    if a.blend < 1.0 then
      a.blend = min(1.0, a.blend + 0.20 * dt60)
    end
  end
end

local function cancelBossCleaves(world, e)
  local tels = world and world.bossTelegraphs
  if not tels or not e then return end
  for j = #tels, 1, -1 do
    local t = tels[j]
    if t and t.boss == e and t.type == "SCYTHE_CLEAVE" then
      table.remove(tels, j)
    end
  end
end

local function emitDeathLightFlash(x, y, radius, r, g, b, intensity, duration)
  local ls = package.loaded["src.render.lightingSystem"]
  if ls and ls.addImpactFlash then
    ls.addImpactFlash(x, y, radius, r, g, b, intensity, duration)
  end
end

function M.cleanupEntities(world, e, combatMod)
  if not e then return end
  if e.lanterns then
    for j = 1, #e.lanterns do
      local l = e.lanterns[j]
      if l then
        l.active = false
        l.isTargetable = false
        l.hp = 0
        l.dead = true
        l.deathProcessed = true
      end
    end
  end
  e.lanterns = {}
  if e.purgatoryChains and e.purgatoryChains.anchors then
    for j = 1, #e.purgatoryChains.anchors do
      local a = e.purgatoryChains.anchors[j]
      if a then
        a.active = false
        a.isTargetable = false
        a.hp = 0
        a.dead = true
        a.deathProcessed = true
      end
    end
  end
  e.purgatoryChains = nil
  e.sinnerShadow = nil
  e.soulTether = nil
  e.tetherActive = false
  e.tetherTension = 0
  e.boomerangScythe = nil
  e.deathToll = nil
  e.wallOfRestless = nil
  e.rangedAttack = nil
  e.blinkTarget = nil
  e.soulWells = {}
  e.triadClones = {}
  e.soulShards = {}
  e.veilCleaves = {}
  e.delayedActions = {}
  e.ghostTrail = {}
  e.afterImages = {}
  e.afterimages = e.afterImages
  e.eyeTrails = {}
  resetAttackAnim(e)
  e.cleaveStep = 0
  e.blinkStrikePhase = 0
  e.triadPhase = 0
  e.boomerangLaunchAnimTimer = 0
  e.wallLaunchAnimTimer = 0
  e.throneSweepStep = 0
  e.throneScissorStep = 0
  e.throneNextCooldown = nil
  if e.throneOrbitScythes then
    e.throneOrbitScythes.active = false
    e.throneOrbitScythes.timer = 0
    e.throneOrbitScythes.orbAcc = 0
  end
  e._tetherOriginX = nil
  e._tetherOriginY = nil
  if e.stepPuffs then
    for j = 1, #e.stepPuffs do
      e.stepPuffs[j].active = false
      e.stepPuffs[j].life = 0
    end
  end
  if e.introThroneDebris then
    e.introThroneDebris.active = false
    e.introThroneDebris.fade = 0
  end
  e.glideMistAcc = 0

  if world then
    if world.enemyBullets then
      for j = #world.enemyBullets, 1, -1 do
        local b = world.enemyBullets[j]
        if b and (b.owner == e or b.bossId == 3) then table.remove(world.enemyBullets, j) end
      end
    end
    if world.bossProjectiles then
      for j = #world.bossProjectiles, 1, -1 do
        local bp = world.bossProjectiles[j]
        if bp and (bp.owner == e or bp.bossId == 3 or bp.type == "SOUL_SCYTHE") then table.remove(world.bossProjectiles, j) end
      end
    end
    if world.bossTelegraphs then
      for j = #world.bossTelegraphs, 1, -1 do
        local t = world.bossTelegraphs[j]
        if t and t.boss == e then table.remove(world.bossTelegraphs, j) end
      end
    end
    if world.bossShockwaves then
      for j = #world.bossShockwaves, 1, -1 do
        local sw = world.bossShockwaves[j]
        if sw and sw.isReaperWave then table.remove(world.bossShockwaves, j) end
      end
    end
    local enemies = world.enemies
    if enemies then
      for j = 1, #enemies do
        local m = enemies[j]
        if m and m ~= e and not m.dead and (m.parentBoss == e or m.baseType == "LANTERNA" or m.baseType == "PURGATORY_ANCHOR") then
          m.active = false
          m.isTargetable = false
          m.hp = 0
          m.dead = true
          m.deathProcessed = true
          if combatMod and combatMod.addHitParticles then
            combatMod.addHitParticles(world, m.x or e.x, m.y or e.y, "#00cec9", 5)
          end
        end
      end
    end
  end
end

local function distToSeg(px, py, x1, y1, x2, y2)
  local vx, vy = x2 - x1, y2 - y1
  local l2 = vx * vx + vy * vy
  if l2 <= 0.0001 then return sqrt((px - x1)^2 + (py - y1)^2) end
  local t = max(0, min(1, ((px - x1) * vx + (py - y1) * vy) / l2))
  local projX, projY = x1 + t * vx, y1 + t * vy
  return sqrt((px - projX)^2 + (py - projY)^2)
end

local function spawnLanterns(e, world, count, hp)
  e.lanterns = {}
  local isIntro = (e.actionState == "SPAWN_INTRO")
  local dist = mats.LANTERN_ORBIT_DIST
  local oy = mats.LANTERN_ORBIT_Y
  local asp = mats.LANTERN_ORBIT_ASPECT
  for i = 1, count do
    local ang = ((i - 1) / count) * TAU
    local o = {
      id = (e.id or 3000) * 100 + i,
      baseType = "LANTERNA",
      type = "LANTERNA",
      isBossSubTarget = true,
      parentBoss = e,
      active = true,
      isTargetable = not isIntro,
      orbitAngle = ang,
      angle = ang,
      dist = dist,
      sway = 0,
      flickerPhase = i * 2.1,
      x = e.x + cos(ang) * dist,
      y = e.y + oy + sin(ang) * dist * asp,
      vx = 0, vy = 0,
      radius = 16,
      hp = hp,
      maxHp = hp,
      color = "#00cec9",
      facing = 1,
      hitFlash = 0,
      knockbackMult = 0,
      dead = false,
      xp = 0,
    }
    e.lanterns[i] = o
    if world and world.enemies then
      world.enemies[#world.enemies + 1] = o
    end
  end
  if world and world.grid and world.grid.rebuild then
    world.grid:rebuild(world.enemies)
  end
end

-- 1:1 port of src/entities/bosses/supremeReaper/rangedAttacks.js
local REAPER_RANGED = {
  SOUL_LANCES = { name = "Lanças do Sepulcro", warning = 64, duration = 174, color = "#a9ede1", damage = 0.32 },
  GRAVE_CROSS = { name = "Cruz do Juízo", warning = 78, duration = 48, color = "#e3afef", damage = 0.46 },
  WAILING_RING = { name = "Coro dos Condenados", warning = 72, duration = 250, color = "#ffb579", damage = 0.36 },
}

local function cancelReaperRanged(e)
  e.rangedAttack = nil
end

local function beginReaperRanged(e, player, skill)
  local cfg = REAPER_RANGED[skill]
  if not cfg then return end
  local px, py = player and player.x or (e.x + 260), player and player.y or e.y
  local angle = atan2(py - e.y, px - e.x)
  local phase = e.isPhase3 and 3 or (e.isEnraged and 2 or 1)
  local rColor = cfg.color
  if skill == "SOUL_LANCES" then
    rColor = (phase == 3) and "#f0c878" or ((phase == 2) and "#ff7b8a" or cfg.color)
  elseif skill == "GRAVE_CROSS" then
    rColor = (phase == 3) and "#f0b878" or cfg.color
  elseif skill == "WAILING_RING" then
    rColor = (phase >= 2) and "#ff6b7a" or cfg.color
  end
  local attack = {
    skill = skill,
    name = cfg.name,
    warning = cfg.warning,
    duration = cfg.duration,
    color = rColor,
    damage = cfg.damage,
    x = e.x,
    y = e.y,
    angle = angle,
    elapsed = -cfg.warning,
    lines = {},
    bolts = {},
    gap = angle + 0.65,
    phase = phase,
  }
  if skill == "SOUL_LANCES" then
    local count = (phase == 1) and 3 or 5
    local waves = (phase == 3) and 3 or 2
    for i = 0, count - 1 do
      local a = angle + (i - (count - 1) * 0.5) * 0.19
      attack.lines[#attack.lines + 1] = { x = e.x, y = e.y, angle = a, length = 1100, width = 16 }
      for wave = 0, waves - 1 do
        attack.bolts[#attack.bolts + 1] = { angle = a, delay = wave * 22, speed = 9, start = 38, radius = 8, range = 1100, hit = false }
      end
    end
  elseif skill == "GRAVE_CROSS" then
    local dist = min(900, sqrt((px - e.x)^2 + (py - e.y)^2))
    local cx, cy = e.x + cos(angle) * dist, e.y + sin(angle) * dist
    for i = 0, 1 do
      local a = angle + PI * 0.25 + i * PI * 0.5
      attack.lines[#attack.lines + 1] = {
        x = cx - cos(a) * 430,
        y = cy - sin(a) * 430,
        angle = a,
        length = 860,
        width = (phase == 3) and 42 or 34,
        delay = i * 22,
        hit = false,
      }
    end
  else
    local count = (phase == 1) and 36 or 48
    for i = 0, count - 1 do
      local offset = (i / count) * TAU
      if abs(atan2(sin(offset), cos(offset))) >= PI / 12 then
        attack.bolts[#attack.bolts + 1] = { angle = attack.gap + offset, delay = 0, speed = 4.33, start = 70, radius = 11, range = 1100, hit = false }
      end
    end
  end
  e.rangedAttack = attack
  e.currentSkill = skill
  e.lastUsedSkill = skill
  e.aimAngle = angle
  e.facing = (cos(angle) >= 0) and 1 or -1
  e.actionState = "WINDUP_RANGED"
  e.actionTimer = cfg.warning
  setAttackAnim(e, skill, "WINDUP", cfg.warning, 1)
end

local function updateReaperRanged(world, e, dt60, player, combat, bossHazards, audioMod, cam)
  local a = e.rangedAttack
  if not a then return end
  if e.hp <= 0 or e.isVulnerable or (e.actionState ~= "WINDUP_RANGED" and e.actionState ~= "RANGED_ATTACK") then
    cancelReaperRanged(e)
    resetAttackAnim(e)
    return
  end
  local previous = a.elapsed
  a.elapsed = a.elapsed + max(0, dt60)
  e.actionTimer = max(0, -a.elapsed)
  if a.skill == "SOUL_LANCES" or (a.skill == "WAILING_RING" and previous < 0) then
    a.x = e.x
    a.y = e.y
    if a.lines then
      for i = 1, #a.lines do
        a.lines[i].x = e.x
        a.lines[i].y = e.y
      end
    end
  end
  if a.elapsed < 0 then return end
  e.actionState = "RANGED_ATTACK"
  if previous < 0 and audioMod and audioMod.play then audioMod.play("boss") end
  if a.skill == "SOUL_LANCES" then
    local waves = (a.phase == 3) and 3 or 2
    for wv = 0, waves - 1 do
      local wt = wv * 22
      if previous < wt and a.elapsed >= wt then
        setAttackAnim(e, "SOUL_LANCES", "STRIKE", 18, wv + 1)
        triggerAnimPulse(e, 16)
        if audioMod and audioMod.play then audioMod.play("vamp_scythe_draw") end
      end
    end
  elseif a.skill == "GRAVE_CROSS" then
    if previous < 0 and a.elapsed >= 0 then
      setAttackAnim(e, "GRAVE_CROSS", "STRIKE", 20, 1)
      if audioMod and audioMod.play then audioMod.play("axe_cleave") end
    elseif previous < 22 and a.elapsed >= 22 then
      setAttackAnim(e, "GRAVE_CROSS", "STRIKE", 22, 2)
      if audioMod and audioMod.play then audioMod.play("axe_cleave") end
    end
  elseif a.skill == "WAILING_RING" then
    if previous < 0 and a.elapsed >= 0 then
      setAttackAnim(e, "WAILING_RING", "CHANNEL", min(75, a.duration or 75), 1)
    end
  end
  local baseDmg = e.dmg or M.CONFIG.damage
  local function hitTarget(target)
    if not target.hit and player and player.hp > 0 and (player.bossIFrames or 0) <= 0 then
      target.hit = true
      if bossHazards and bossHazards.applyHazardDamage then
        bossHazards.applyHazardDamage(world, player, floor(baseDmg * a.damage + 0.5), {
          source = a.skill, attacker = e, bossIFrames = 22, audioMod = audioMod, cam = cam
        }, combat)
      end
    end
  end
  if a.skill == "GRAVE_CROSS" then
    for i = 1, #a.lines do
      local line = a.lines[i]
      if a.elapsed >= (line.delay or 0) and previous < (line.delay or 0) + 12 then
        local ex = line.x + cos(line.angle) * line.length
        local ey = line.y + sin(line.angle) * line.length
        if player and distToSeg(player.x, player.y, line.x, line.y, ex, ey) <= line.width * 0.5 + (player.radius or 0) then
          hitTarget(line)
        end
      end
    end
  end
  for i = 1, #a.bolts do
    local b = a.bolts[i]
    if not b.hit and a.elapsed >= (b.delay or 0) then
      if b.ox == nil then
        b.ox = e.x
        b.oy = e.y
      end
      local bx, by = b.ox, b.oy
      local oldDist = b.start + max(0, previous - (b.delay or 0)) * b.speed
      if oldDist <= b.range then
        local newDist = min(b.range, b.start + (a.elapsed - (b.delay or 0)) * b.speed)
        local dx, dy = cos(b.angle), sin(b.angle)
        if player and distToSeg(player.x, player.y, bx + dx * oldDist, by + dy * oldDist, bx + dx * newDist, by + dy * newDist) <= b.radius + (player.radius or 0) then
          hitTarget(b)
        end
      end
    end
  end
  if a.elapsed >= a.duration then
    local prevSk = a.skill
    cancelReaperRanged(e)
    setAttackAnim(e, prevSk, "RECOVER", 16, 1)
    e.actionState = "POST_ATTACK_RECOVERY"
    e.actionTimer = e.isPhase3 and 12 or 18
  end
end

M.beginReaperRanged = beginReaperRanged
M.updateReaperRanged = updateReaperRanged
M.cancelReaperRanged = cancelReaperRanged

local function selectNextSkill(e, dist, player)
  local enr = e.isEnraged
  local isP3 = e.isPhase3
  local knightOrBarb = player and (player.characterKey == "KNIGHT" or player.characterKey == "BARBARIAN")
  local w = {}

  if dist < 170 then
    w.DOUBLE_CLEAVE = 45; w.VORTEX_HARVEST = 25; w.SOUL_SCYTHES = 10; w.SOUL_WELLS = 15; w.VEIL_CLEAVE = 16
    if not e.soulTether then w.SOUL_TETHER = 25 end
    if enr then w.PHANTOM_TRIAD_SLASH = 35 end
    if not e.purgatoryChains then w.PURGATORY_CHAINS = knightOrBarb and (enr and 45 or 36) or (enr and 35 or 26) end
  elseif dist <= 280 then
    w.PHANTOM_BLINK = 35; w.SOUL_SCYTHES = 30; w.SOUL_WELLS = 30; w.VEIL_CLEAVE = enr and 36 or 28; w.DEATH_TOLL = 26
    w.PURGATORY_CHAINS = (not e.purgatoryChains) and (enr and 32 or 24) or nil
    if dist <= 260 and not e.soulTether then w.SOUL_TETHER = 20 end
    if dist <= 270 then w.VORTEX_HARVEST = 20 end
    if enr then w.SCYTHE_BOOMERANG = 35; w.PHANTOM_TRIAD_SLASH = 30; w.WALL_OF_RESTLESS = isP3 and 45 or 28 end
  else
    w.PHANTOM_BLINK = 40; w.SOUL_SCYTHES = 35; w.SOUL_WELLS = 30; w.DEATH_TOLL = enr and 38 or 30; w.VEIL_CLEAVE = 22
    w.PURGATORY_CHAINS = (not e.purgatoryChains) and (enr and 35 or 25) or nil
    if enr then w.SCYTHE_BOOMERANG = 45; w.WALL_OF_RESTLESS = isP3 and 50 or 32 end
  end

  if dist >= 220 then w.SOUL_LANCES = 42 end
  if dist >= 280 then w.GRAVE_CROSS = 38 end
  if dist >= 240 then w.WAILING_RING = 34 end

  if player and player.hp and player.maxHp then
    local pr = player.hp / max(1, player.maxHp)
    if pr > 0.70 then
      if w.SOUL_LANCES then w.SOUL_LANCES = w.SOUL_LANCES * 1.45 end
      if w.GRAVE_CROSS then w.GRAVE_CROSS = w.GRAVE_CROSS * 1.40 end
      if w.WAILING_RING then w.WAILING_RING = w.WAILING_RING * 1.35 end
      if w.PURGATORY_CHAINS then w.PURGATORY_CHAINS = w.PURGATORY_CHAINS * 1.40 end
    elseif pr < 0.35 then
      if w.PHANTOM_BLINK then w.PHANTOM_BLINK = w.PHANTOM_BLINK * 1.55 end
      if w.DOUBLE_CLEAVE then w.DOUBLE_CLEAVE = w.DOUBLE_CLEAVE * 1.45 end
    end
  end

  local control = { SOUL_LANCES = true, GRAVE_CROSS = true, WAILING_RING = true, PURGATORY_CHAINS = true, WALL_OF_RESTLESS = true }
  if e.lastUsedSkill and control[e.lastUsedSkill] then w[e.lastUsedSkill] = nil end
  if e.soulTether or dist > 900 then
    for k in pairs(control) do w[k] = nil end
  end
  if e.lastUsedSkill and w[e.lastUsedSkill] then w[e.lastUsedSkill] = w[e.lastUsedSkill] * 0.20 end

  local total = 0
  for _, v in pairs(w) do total = total + v end
  if total <= 0 then return "SOUL_SCYTHES" end
  local roll, acc = random() * total, 0
  for k, v in pairs(w) do
    acc = acc + v
    if roll <= acc then return k end
  end
  return "DOUBLE_CLEAVE"
end

function M.init(e, world)
  e.bossId = 3
  e.name = M.CONFIG.name
  e.bannerTitle = M.CONFIG.title
  e.bannerSubtitle = M.CONFIG.subtitle
  e.actionState = "SPAWN_INTRO"
  e.introDuration = M.CONFIG.introDuration
  e.introTimer = M.CONFIG.introDuration
  e.isTargetable = false
  e.isVulnerable = false
  e.isEnraged = false
  e.hasEnraged = false
  e.isPhase3 = false
  e.hasDualScythes = false
  e.lanternAngularSpeed = 0.026
  e.cinematicCompletedPhase = 1
  e.transformationProgress = 0
  e.skillCooldown = 75
  e.titleTimer = 0
  e.titleMaxTimer = 180
  e.delayedActions = {}
  e.soulWells = {}
  e.triadClones = {}
  e.soulShards = {}
  e.veilCleaves = {}
  e.afterImages = {}
  e.afterimages = e.afterImages
  e.eyeTrails = {}
  e.attackAnim = {
    active = false, skill = nil, phase = "NONE", t = 0, elapsed = 0,
    duration = 1, step = 1, aimLocal = 0, spinAngle = 0, spinSpeed = 0,
    pulseTimer = 0, pulseDur = 18, blend = 0, holdAfter = 0,
  }
  e.cleaveStep = 0
  e.blinkStrikePhase = 0
  e.triadPhase = 0
  e.boomerangLaunchAnimTimer = 0
  e.wallLaunchAnimTimer = 0
  e.throneSweepStep = 0
  e.throneScissorStep = 0
  e.throneNextCooldown = nil
  if e.throneOrbitScythes then
    e.throneOrbitScythes.active = false
    e.throneOrbitScythes.timer = 0
    e.throneOrbitScythes.orbAcc = 0
  end
  e._tetherOriginX = nil
  e._tetherOriginY = nil
  if e.stepPuffs then
    for j = 1, #e.stepPuffs do
      e.stepPuffs[j].active = false
      e.stepPuffs[j].life = 0
    end
  end
  if e.introThroneDebris then
    e.introThroneDebris.active = false
    e.introThroneDebris.fade = 0
  end
  e.glideMistAcc = 0
  e.ghostTrail = {}
  e.ghostTrailAcc = 0
  e.soulTether = nil
  e.tetherActive = false
  e.tetherTimer = 0
  e.tetherTension = 0
  e.tetherMaxDist = 310
  e.boomerangScythe = nil
  e.deathToll = nil
  e.purgatoryChains = nil
  e.wallOfRestless = nil
  e.sinnerShadow = nil
  e.rangedAttack = nil
  e.blinkTarget = nil
  e.isUnarmed = false
  e.unarmedDartTimer = 30
  e.knockbackMult = 0.10
  e.floatBob = 0
  e.walkPhase = 0
  e.walkPrevPhase = 0
  e.moveSpeedNorm = 0
  e.walkFwdNorm = 0
  e.walkVertNorm = 0
  e.stepPuffs = {
    { active = false, x = 0, y = 0, life = 0, maxLife = 22, side = 1, scale = 1.0, dark = false },
    { active = false, x = 0, y = 0, life = 0, maxLife = 22, side = 1, scale = 1.0, dark = false },
    { active = false, x = 0, y = 0, life = 0, maxLife = 22, side = 1, scale = 1.0, dark = false },
    { active = false, x = 0, y = 0, life = 0, maxLife = 22, side = 1, scale = 1.0, dark = false },
    { active = false, x = 0, y = 0, life = 0, maxLife = 22, side = 1, scale = 1.0, dark = false },
    { active = false, x = 0, y = 0, life = 0, maxLife = 22, side = 1, scale = 1.0, dark = false },
  }
  e.stepPuffCursor = 1
  e.glideMistAcc = 0
  e.introThroneDebris = { active = false, x = 0, y = 0, facing = 1, fade = 0, dur = 150 }
  e.wingSpan = 0.20
  e.wingTargetSpan = 0.20
  e.wingFlap = 0
  e.scytheAngle = 0
  e.scytheTargetAngle = 0
  e.prevScytheAngle = 0
  e.crankAngle = 0
  e.crankVelocity = 0
  e.prevBossX = e.x or 0
  e.prevBossY = e.y or 0
  e.scytheGlow = 0
  e.eyePulse = 0
  e.jawDrop = 0
  e.jawTarget = 0
  e.haloAngle = 0
  e.astrolabeAngle = 0
  e.astrolabeSpeed = 0.035
  e.scalesTilt = 0
  e.scalesTiltVelocity = 0
  e.clothWavePhase = 0
  e.phase3Glow = 0
  e.tilt = 0
  e.tiltTarget = 0
  e.collapseProgress = 0
  e.introAct = 1
  e.introBeatThroneBell = false
  e.introBeatRiseStep = false
  e.introBeatCollapse = false
  e.introBeatCollapse2 = false
  e.introBeatTitle = false
  e.introBeatLanterns = false
  e.introBeatFinal = false
  e.hasTriggeredTitle = false
  e.isThronePhase = false
  e.throneState = nil
  e.throneX = nil
  e.throneY = nil
  e.throneStartX = nil
  e.throneStartY = nil
  e.throneProgress = 0
  e.throneSitBlend = 0
  e.throneLookBias = 0
  e.thronePullIntensity = 0
  e.thronePlayerDist = 0
  e.throneFieldPhase = 0
  e.diedOnThrone = false
  e.throneSweepStep = 0
  e.throneSweepDir = 1
  e.throneScissorStep = 0
  e.throneWellToggle = false
  e.throneNextCooldown = nil
  e.throneOrbitScythes = { active = false, timer = 0, maxTimer = 160, baseAngle = 0, angle = 0, radius = 135, orbAcc = 0 }
  e._throneBeatCrack = false
  e._throneBeatWave1 = false
  e._throneBeatWave2 = false
  e._throneBeatSit = false
  e._throneBeatSeal = false
  spawnLanterns(e, world, 3, 4000)
end

function M.skipIntro(world, player, e, audioMod, _cam)
  if not e or e.dead or e.actionState ~= "SPAWN_INTRO" then return false end
  e.introBeatThroneBell = true
  e.introBeatRiseStep = true
  e.introBeatCollapse = true
  e.introBeatCollapse2 = true
  e.introBeatTitle = true
  e.introBeatLanterns = true
  e.introBeatFinal = true
  e.hasTriggeredTitle = true
  e.introAct = 5
  e.introTimer = 0
  e.titleTimer = 0

  e.walkPhase = 0
  e.walkPrevPhase = 0
  e.moveSpeedNorm = 0
  e.walkFwdNorm = 0
  e.walkVertNorm = 0
  e.glideMistAcc = 0
  if e.introThroneDebris then
    e.introThroneDebris.active = false
    e.introThroneDebris.fade = 0
  end
  e.tilt = 0
  e.tiltTarget = 0
  e.jawDrop = 0
  e.jawTarget = 0
  e.scytheAngle = 0
  e.scytheTargetAngle = 0
  resetAttackAnim(e)
  e.cleaveStep = 0
  e.blinkStrikePhase = 0
  e.triadPhase = 0
  e.boomerangLaunchAnimTimer = 0
  e.wallLaunchAnimTimer = 0

  local env = package.loaded["src.render.environment"]
  if env and env.setTransitionProgress then
    env.setTransitionProgress(1.0, world and world.frameCount or 0)
  end

  local lanterns = e.lanterns or {}
  for i = 1, #lanterns do
    lanterns[i].isTargetable = true
  end
  e.isTargetable = true

  if e.pendingCollapse or #lanterns == 0 then
    e.pendingCollapse = false
    e.actionState = "RECOVERY"
    e.recoveryTimer = 120
    e.isVulnerable = true
  else
    e.actionState = "CHASE"
    e.isVulnerable = false
    e.skillCooldown = max(e.skillCooldown or 0, 50)
  end

  if player then
    player.iFrames = max(player.iFrames or 0, 75)
    player.bossIFrames = max(player.bossIFrames or 0, 75)
  end
  if audioMod and audioMod.play then
    audioMod.play("bell_toll")
  end
  return true
end

local function breakPurgatoryChains(e, world, stunned, combat, audioMod, cam)
  if not e.purgatoryChains then return end
  local anchors = e.purgatoryChains.anchors or {}
  for i = 1, #anchors do
    if anchors[i] then
      anchors[i].dead = true
      anchors[i].hp = 0
    end
  end
  e.purgatoryChains = nil
  e.sinnerShadow = nil
  cancelBossCleaves(world, e)
  if audioMod and audioMod.play then audioMod.play("shatter") end
  if cam and cam.triggerShake then cam.triggerShake(14) end
  if stunned then
    e.actionState = "RECOVERY"
    e.recoveryTimer = 72
    e.isVulnerable = true
    setAttackAnim(e, "PARRICIDE_STUN", "STRIKE", 20, 1)
    combat.addDamageText(world, e.x, e.y - e.radius - 20, "PARRICÍDIO!", "#00cec9", true)
  else
    resetAttackAnim(e)
    e.actionState = "POST_ATTACK_RECOVERY"
    e.actionTimer = 18
  end
end

local function updateSubsystems(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  local baseDmg = e.dmg or M.CONFIG.damage
  local fc = world.frameCount or 0

  -- 1. Lanterns orbit, Spirit Lattice lasers & Soul Shards
  local activeL = {}
  local lanterns = e.lanterns or {}
  local bob = e.isVulnerable and 10 or (e.floatBob or 0)
  for i = #lanterns, 1, -1 do
    local l = lanterns[i]
    if l.active and not l.dead and l.hp > 0 then
      l.orbitAngle = (l.orbitAngle or l.angle or 0) + (e.lanternAngularSpeed or 0.026) * dt60
      l.angle = l.orbitAngle
      l.dist = l.dist or mats.LANTERN_ORBIT_DIST
      l.sway = sin(fc * 0.09 + i * 1.9) * 3.2
      l.x = e.x + cos(l.orbitAngle) * l.dist
      l.y = e.y + mats.LANTERN_ORBIT_Y + sin(l.orbitAngle) * l.dist * mats.LANTERN_ORBIT_ASPECT + bob + l.sway
      activeL[#activeL + 1] = l
    elseif l.active and (l.dead or l.hp <= 0) then
      l.active = false
      local backlash = floor(e.maxHp * 0.05 + 0.5)
      e.hp = max(1, e.hp - backlash)
      e.hitFlash = 6
      combat.addDamageText(world, e.x, e.y - e.radius - 10, tostring(backlash), "#00cec9", true)
      if audioMod and audioMod.play then audioMod.play("shatter") end
      e.soulShards[#e.soulShards + 1] = { x = l.x, y = l.y, life = 900, radius = 12, bobOffset = i * 1.7 }
    end
  end

  if #activeL == 0 and #lanterns > 0 and e.actionState ~= "RECOVERY" and e.actionState ~= "ENRAGE_TRANSITION"
    and not e.isThronePhase and e.actionState ~= "THRONE_TRANSITION" then
    e.lanterns = {}
    if e.actionState == "SPAWN_INTRO" then
      e.pendingCollapse = true
    else
      cancelBossCleaves(world, e)
      resetAttackAnim(e)
      e.actionState = "RECOVERY"
      e.recoveryTimer = 120
      e.isVulnerable = true
      if audioMod and audioMod.play then audioMod.play("boss") end
      if cam and cam.triggerShake then cam.triggerShake(14) end
    end
  elseif #activeL >= 2 and e.actionState ~= "SPAWN_INTRO" then
    -- Spirit Lattice beams between adjacent active lanterns
    for i = 1, #activeL do
      local a, b = activeL[i], activeL[(i % #activeL) + 1]
      local d = distToSeg(player.x, player.y, a.x, a.y, b.x, b.y)
      if d <= 7 + (player.radius or 14) and (player.bossIFrames or 0) <= 0 and bossHazards and bossHazards.applyHazardDamage then
        bossHazards.applyHazardDamage(world, player, floor(baseDmg * 0.20 + 0.5), {
          source = "SPIRIT_LATTICE", attacker = e, bossIFrames = 22, audioMod = audioMod, cam = cam
        }, combat)
        if audioMod and audioMod.play then audioMod.play("forcefield") end
      end
    end
  end

  -- 2. Soul Shards pickups (+15 HP + 20% speed for 180f)
  for i = #e.soulShards, 1, -1 do
    local s = e.soulShards[i]
    s.life = s.life - dt60
    local dx, dy = player.x - s.x, player.y - s.y
    local d2 = dx * dx + dy * dy
    if d2 < (140 * 140) and d2 > 1 then
      local d = sqrt(d2)
      s.x = s.x + (dx / d) * 4.2 * dt60
      s.y = s.y + (dy / d) * 4.2 * dt60
    end
    if d2 < ((player.radius or 14) + 12)^2 then
      player.hp = min(player.maxHp, player.hp + 15)
      player.soulSpeedBuffTimer = 180
      combat.addDamageText(world, player.x, player.y - 22, "+15 HP & VELOCIDADE!", "#00cec9", true)
      if audioMod and audioMod.play then audioMod.play("gem") end
      table.remove(e.soulShards, i)
    elseif s.life <= 0 then
      table.remove(e.soulShards, i)
    end
  end

  -- 3. Soul Tether (dt60 drain every 15f, breakable at 310px)
  if e.soulTether then
    local th = e.soulTether
    th.timer = th.timer - dt60
    th.drainAcc = (th.drainAcc or 0) + dt60
    local dx, dy = e.x - player.x, e.y - player.y
    local d = max(1, sqrt(dx * dx + dy * dy))
    e.tetherActive = true
    e.tetherMaxDist = 310
    e.tetherTension = max(0, min(1, d / 310))
    player.x = player.x + (dx / d) * 0.65 * dt60
    player.y = player.y + (dy / d) * 0.65 * dt60
    if th.drainAcc >= 15 then
      th.drainAcc = th.drainAcc - 15
      bossHazards.applyHazardDamage(world, player, 5, { source = "SOUL_TETHER", bossIFrames = 15, iFrames = 15, audioMod = audioMod }, combat)
      e.hp = min(e.maxHp, e.hp + 45)
    end
    if d > 310 then
      -- Tether snapped! Smooth impulse (~32px glide, no instant teleport snap)
      e.pushVx = (e.pushVx or 0) + (dx / d) * 5.8
      e.pushVy = (e.pushVy or 0) + (dy / d) * 5.8
      e.soulTether = nil
      e.tetherActive = false
      e.tetherTension = 0
      if audioMod and audioMod.play then audioMod.play("warp") end
      if cam and cam.triggerShake then cam.triggerShake(9) end
    elseif th.timer <= 0 then
      e.soulTether = nil
      e.tetherActive = false
      e.tetherTension = 0
    end
  else
    e.tetherActive = false
    e.tetherTension = 0
  end

  -- 4. Soul Wells (delayed detonation + dt60 miasma)
  for i = #e.soulWells, 1, -1 do
    local w = e.soulWells[i]
    if not w.detonated then
      w.fuse = (w.fuse or w.timer or 36) - dt60
      if w.timer ~= nil then w.timer = w.fuse end
      if w.maxTimer ~= nil then w.maxTimer = w.maxTimer or w.maxFuse or 44 end
      if w.fuse <= 0 then
        w.detonated = true
        w.miasmaLife = 140
        w.miasmaTimer = 140
        w.miasmaAcc = 0
        if audioMod and audioMod.play then audioMod.play("shatter") end
        if cam and cam.triggerShake then cam.triggerShake(7) end
        combat.addHitParticles(world, w.x, w.y, "#00cec9", 12)
        if (player.x - w.x)^2 + (player.y - w.y)^2 <= (w.radius or 44)^2 then
          bossHazards.applyHazardDamage(world, player, floor(baseDmg * 0.44 + 0.5), { source = "SOUL_WELL", attacker = e, bossIFrames = 22, audioMod = audioMod, cam = cam }, combat)
        end
      end
    else
      w.miasmaLife = (w.miasmaLife or w.miasmaTimer or 140) - dt60
      w.miasmaTimer = w.miasmaLife
      w.miasmaAcc = (w.miasmaAcc or 0) + dt60
      if w.miasmaAcc >= 20 then
        w.miasmaAcc = w.miasmaAcc - 20
        if (player.x - w.x)^2 + (player.y - w.y)^2 <= (w.radius or 44)^2 then
          bossHazards.applyHazardDamage(world, player, 6, { source = "SOUL_WELL_MIASMA", attacker = e, bossIFrames = 18, audioMod = audioMod }, combat)
        end
      end
      if w.miasmaLife <= 0 then table.remove(e.soulWells, i) end
    end
  end

  -- 5. Veil Cleaves (pull + explosion into 8 shards)
  for i = #e.veilCleaves, 1, -1 do
    local vc = e.veilCleaves[i]
    local vcLen = vc.length or vc.len or 580
    local vcW = vc.width or vc.w or 114
    if not vc.detonated and not vc.exploded then
      vc.fuse = (vc.fuse or vc.timer or 68) - dt60
      vc.timer = vc.fuse
      vc.maxTimer = vc.maxTimer or vc.maxFuse or 68
      local dx, dy = player.x - vc.x, player.y - vc.y
      local ca, sa = cos(vc.angle), sin(vc.angle)
      local proj = dx * ca + dy * sa
      local perp = -dx * sa + dy * ca
      if abs(proj) <= 0.55 * vcLen and abs(perp) > 4 and abs(perp) < 160 then
        local pull = (e.isEnraged and 0.70 or 0.45) * (perp > 0 and -1 or 1)
        player.x = player.x - sa * pull * dt60
        player.y = player.y + ca * pull * dt60
      end
      if vc.fuse <= 0 then
        vc.detonated = true
        vc.exploded = true
        vc.fade = 24
        vc.fadeTimer = 24
        if audioMod and audioMod.play then audioMod.play("shatter") end
        if cam and cam.triggerShake then cam.triggerShake(14) end
        bossHazards.addShockwave(world, { x = vc.x, y = vc.y, radius = 20, maxRadius = 260, speed = 8.5, damage = floor(baseDmg * 0.28 + 0.5), isReaperWave = true })
        if abs(proj) <= vcLen * 0.5 and abs(perp) <= vcW * 0.5 then
          bossHazards.applyHazardDamage(world, player, floor(baseDmg * 0.38 + 0.5), { source = "VEIL_CLEAVE", attacker = e, bossIFrames = 22, audioMod = audioMod, cam = cam }, combat)
        end
        for s = -1.5, 1.5, 1 do
          local ox, oy = vc.x + ca * (s * 120), vc.y + sa * (s * 120)
          for dir = -1, 1, 2 do
            local na = vc.angle + dir * (PI * 0.5)
            world.enemyBullets[#world.enemyBullets + 1] = {
              x = ox, y = oy, vx = cos(na) * 5.2, vy = sin(na) * 5.2, angle = na,
              radius = 6.5, dmg = floor(baseDmg * 0.22 + 0.5), life = 65, color = "#00cec9", kind = "REAPER_SOUL_ORB", isBoss = true, bossId = 3, owner = e
            }
          end
        end
      end
    else
      vc.fade = (vc.fade or vc.fadeTimer or 24) - dt60
      vc.fadeTimer = vc.fade
      if vc.fade <= 0 then table.remove(e.veilCleaves, i) end
    end
  end

  -- 6. Triad Clones (guilhotina sincronizada com o Thanatos real)
  for i = #e.triadClones, 1, -1 do
    local cl = e.triadClones[i]
    if not cl.slashed then
      cl.timer = cl.timer - dt60
      if not cl.telegraphed then
        cl.slashAngle = atan2(player.y - cl.y, player.x - cl.x)
      end
      if cl.timer <= 0 then
        cl.slashed = true
        cl.strikeTimer = cl.strikeMaxTimer or 20
        cl.fadeTimer = 22
        if not cl.telegraphed then
          bossHazards.addTelegraph(world, {
            type = "SCYTHE_CLEAVE", x = cl.x, y = cl.y, angle = cl.slashAngle,
            radius = 175, arcHalf = PI * 0.50, timer = 1, maxTimer = 1, damage = floor(baseDmg * 0.32 + 0.5), color = "#00cec9"
          })
        end
        if audioMod and audioMod.play then audioMod.play("crit") end
      end
    else
      cl.strikeTimer = max(0, (cl.strikeTimer or 0) - dt60)
      cl.fadeTimer = (cl.fadeTimer or 22) - dt60
      cl.alpha = max(0, cl.fadeTimer / 22)
      if cl.fadeTimer <= 0 then table.remove(e.triadClones, i) end
    end
  end

  -- 7. Purgatory Chains 4-Anchor Cage & Sinner Shadow
  if e.purgatoryChains then
    local pc = e.purgatoryChains
    pc.timer = pc.timer - dt60
    local anchors = pc.anchors
    local anyBroken = false
    for i = 1, 4 do
      if anchors[i] and (anchors[i].dead or anchors[i].hp <= 0) then
        anyBroken = true
        e.soulShards[#e.soulShards + 1] = { x = anchors[i].x, y = anchors[i].y, life = 900, radius = 12 }
        break
      end
    end
    -- Check Shattered Link Dash escape
    if not anyBroken then
      local si = (pc.shatteredLinkIndex or 0) + 1
      local a1, a2 = anchors[si], anchors[(si % 4) + 1]
      if a1 and a2 and ((player.dashDuration or 0) > 0 or (player.ignisDashDuration or 0) > 0 or (player.invisTimer or 0) > 0 or (player.iFrames or 0) > 8) then
        if distToSeg(player.x, player.y, a1.x, a1.y, a2.x, a2.y) <= (player.radius or 14) + 20 then
          anyBroken = true
        end
      end
    end
    -- Enforce radial cage containment
    local pdx, pdy = player.x - pc.cx, player.y - pc.cy
    local pDist = sqrt(pdx * pdx + pdy * pdy)
    local maxR = pc.radius - (player.radius or 14) - 4
    if pDist > maxR and pDist > 0.01 then
      player.x = pc.cx + (pdx / pDist) * maxR
      player.y = pc.cy + (pdy / pDist) * maxR
    end
    -- Boss inside cage chases & cleaves
    local dx, dy = player.x - e.x, player.y - e.y
    local dist = max(1, sqrt(dx * dx + dy * dy))
    if dist > 105 then
      local spd = min(3.40, (e.speed or 2.1) * 1.10)
      e.x = e.x + (dx / dist) * spd * dt60
      e.y = e.y + (dy / dist) * spd * dt60
    end
    pc.cleaveCd = (pc.cleaveCd or 40) - dt60
    if (pc.pendingCleaveTimer or 0) > 0 then
      pc.pendingCleaveTimer = pc.pendingCleaveTimer - dt60
      if pc.pendingCleaveTimer <= 0 then
        pc.pendingCleaveTimer = 0
        setAttackAnim(e, "PURGATORY_CLEAVE", "STRIKE", 14, 1)
        if audioMod and audioMod.play then audioMod.play("axe_cleave") end
        -- Cleave Parricide check on anchors sincronizado ao impacto da lâmina
        for i = 1, 4 do
          local an = anchors[i]
          if an and not an.dead and (an.x - e.x)^2 + (an.y - e.y)^2 <= 185 * 185 then
            an.hp = 0; an.dead = true
            breakPurgatoryChains(e, world, true, combat, audioMod, cam)
            return
          end
        end
      end
    elseif dist <= 145 and pc.cleaveCd <= 0 then
      local tCleave = e.isEnraged and 36 or 44
      pc.cleaveCd = e.isEnraged and 55 or 72
      pc.pendingCleaveTimer = tCleave
      local aim = atan2(dy, dx)
      e.aimAngle = aim
      e.facing = (cos(aim) >= 0) and 1 or -1
      setAttackAnim(e, "PURGATORY_CLEAVE", "WINDUP", tCleave, 1)
      bossHazards.addTelegraph(world, {
        type = "SCYTHE_CLEAVE", x = e.x, y = e.y, angle = aim, radius = 180, arcHalf = PI * 0.55,
        timer = tCleave, maxTimer = tCleave, damage = floor(baseDmg * 0.45 + 0.5), color = "#8e44ad",
        boss = e, followBoss = true
      })
    end

    -- Sinner Shadow fixed-60Hz history + trail + puddle drop
    if e.sinnerShadow then
      local ss = e.sinnerShadow
      ss.active = true
      ss.trail = ss.trail or {}
      ss.sampleAcc = (ss.sampleAcc or 0) + dt60
      if ss.sampleAcc >= 1.0 then
        ss.sampleAcc = ss.sampleAcc - 1.0
        ss.history[#ss.history + 1] = { x = player.x, y = player.y }
        if #ss.history > 90 then
          local pt = table.remove(ss.history, 1)
          ss.x, ss.y = pt.x, pt.y
          ss.shadowX, ss.shadowY = pt.x, pt.y
          ss.trail[#ss.trail + 1] = { x = pt.x, y = pt.y, life = 70, maxLife = 70 }
          if #ss.trail > 18 then table.remove(ss.trail, 1) end
        end
      end
      for ti = #ss.trail, 1, -1 do
        ss.trail[ti].life = ss.trail[ti].life - dt60
        if ss.trail[ti].life <= 0 then table.remove(ss.trail, ti) end
      end
      ss.puddleAcc = (ss.puddleAcc or 0) + dt60
      if ss.puddleAcc >= 5 and ss.x then
        ss.puddleAcc = ss.puddleAcc - 5
        world.acidPuddles[#world.acidPuddles + 1] = {
          x = ss.x, y = ss.y, radius = 12 + (player.radius or 14), life = 70, maxLife = 70,
          isEnemy = true, dmg = floor(baseDmg * 0.15 + 0.5), tickTimer = 0, color = "#8e44ad"
        }
      end
    end

    if anyBroken then
      breakPurgatoryChains(e, world, false, combat, audioMod, cam)
    elseif pc.timer <= 0 then
      breakPurgatoryChains(e, world, false, combat, audioMod, cam)
    end
  end

  -- 8. Delayed actions
  for i = #e.delayedActions, 1, -1 do
    local da = e.delayedActions[i]
    da.timer = da.timer - dt60
    if da.timer <= 0 then da.fn(); table.remove(e.delayedActions, i) end
  end
end

local function executeSkill(world, player, e, combat, bossHazards, audioMod, cam)
  local baseDmg = e.dmg or M.CONFIG.damage
  local aim = e.aimAngle or atan2(player.y - e.y, player.x - e.x)
  local enr = e.isEnraged
  local isP3 = e.isPhase3
  local sk = e.currentSkill

  if sk == "DOUBLE_CLEAVE" then
    local t1 = enr and 34 or 42
    e.actionState = "DOUBLE_CLEAVE_ACTIVE"
    e.cleaveStep = 1
    e.actionTimer = t1
    bossHazards.addTelegraph(world, {
      type = "SCYTHE_CLEAVE", x = e.x, y = e.y, angle = aim, radius = 180, arcHalf = PI * 0.52,
      timer = t1, maxTimer = t1, damage = floor(baseDmg * 0.35 + 0.5),
      color = isP3 and "#d9a84c" or (enr and "#ff4757" or "#00cec9"),
      boss = e, followBoss = true
    })
    setAttackAnim(e, "DOUBLE_CLEAVE", "WINDUP", t1, 1)

  elseif sk == "SOUL_SCYTHES" then
    local count = isP3 and 7 or (enr and 5 or 3)
    local arc = enr and (0.65 * PI) or (0.45 * PI)
    local scColor = isP3 and "#d9a84c" or (enr and "#ff4757" or "#00cec9")
    for k = 0, count - 1 do
      local a = aim + (k / max(1, count - 1) - 0.5) * arc
      bossHazards.addBossProjectile(world, {
        type = "SOUL_SCYTHE", x = e.x + cos(a) * 24, y = e.y + sin(a) * 24,
        vx = cos(a) * 6.5, vy = sin(a) * 6.5, radius = 20,
        damage = floor(baseDmg * 0.28 + 0.5), life = 140, maxLife = 140, angle = a, color = scColor
      })
    end
    setAttackAnim(e, "SOUL_SCYTHES", "STRIKE", 16, 1)
    if audioMod and audioMod.play then audioMod.play("shoot"); audioMod.play("vamp_scythe_draw") end
    e.actionState = "POST_ATTACK_RECOVERY"; e.actionTimer = 16

  elseif sk == "SOUL_TETHER" then
    e.soulTether = { timer = 160, drainAcc = 0 }
    e.tetherActive = true
    e.tetherTimer = 160
    e.tetherMaxDist = 310
    e.tetherTension = 0
    setAttackAnim(e, "SOUL_TETHER", "STRIKE", 14, 1)
    if audioMod and audioMod.play then audioMod.play("boss"); audioMod.play("vamp_scythe_draw") end
    e.actionState = "CHASE"; e.skillCooldown = 18

  elseif sk == "VORTEX_HARVEST" then
    local dur = enr and 75 or 95
    e.actionState = "VORTEX_HARVEST"
    e.actionTimer = dur
    setAttackAnim(e, "VORTEX_HARVEST", "CHANNEL", dur, 1)
    if e.attackAnim then
      e.attackAnim.spinSpeed = 0.24
      e.attackAnim.spinAngle = 0
    end
    if audioMod and audioMod.play then audioMod.play("boss") end

  elseif sk == "PHANTOM_BLINK" then
    local bt = e.blinkTarget
    local tx, ty, cleaveAim
    if bt then
      tx, ty = bt.x, bt.y
      cleaveAim = bt.cleaveAngle or atan2(player.y - ty, player.x - tx)
    else
      local lead = enr and 26 or 18
      local px, py = player.x + (player.vx or 0) * lead, player.y + (player.vy or 0) * lead
      local flank = atan2(e.y - py, e.x - px) + ((random() < 0.5) and 0.32 * PI or -0.32 * PI)
      tx, ty = px + cos(flank) * 195, py + sin(flank) * 195
      cleaveAim = atan2(player.y - ty, player.x - tx)
    end
    local oldX, oldY = e.x, e.y
    local oldFacing = e.facing or 1
    e.afterImages = e.afterImages or {}
    e.afterImages[#e.afterImages + 1] = { x = oldX, y = oldY, facing = oldFacing, life = 22, maxLife = 22, alpha = 0.7 }
    if (enr or isP3) then
      e.eyeTrails = e.eyeTrails or {}
      local eyeOffY = mats.SKULL_LOCAL_Y * mats.BODY_SCALE
      for k = 0, 2 do
        local f = k / 2
        e.eyeTrails[#e.eyeTrails + 1] = {
          x = oldX + (tx - oldX) * f,
          y = oldY + (ty - oldY) * f + eyeOffY,
          facing = oldFacing,
          life = 14,
          maxLife = 14,
        }
        if #e.eyeTrails > 8 then table.remove(e.eyeTrails, 1) end
      end
    end
    e.x, e.y = tx, ty
    e.prevBossX, e.prevBossY = tx, ty
    e.pushVx, e.pushVy = 0, 0
    e.aimAngle = cleaveAim
    e.facing = (cos(cleaveAim) >= 0) and 1 or -1
    e.blinkTarget = nil
    e.scytheGlow = 1.0
    local telTimer = enr and 28 or 34
    bossHazards.addTelegraph(world, {
      type = "SCYTHE_CLEAVE", x = e.x, y = e.y, angle = cleaveAim, radius = 170, arcHalf = PI * 0.50,
      timer = telTimer, maxTimer = telTimer, damage = floor(baseDmg * 0.55 + 0.5),
      color = isP3 and "#d9a84c" or (enr and "#ff4757" or "#00cec9"),
      boss = e, followBoss = true
    })
    if audioMod and audioMod.play then audioMod.play("boss") end
    e.actionState = "BLINK_STRIKE_ACTIVE"
    e.blinkStrikePhase = 1
    e.actionTimer = telTimer
    setAttackAnim(e, "PHANTOM_BLINK", "WINDUP", telTimer, 2)

  elseif sk == "SCYTHE_BOOMERANG" then
    e.actionState = "BOOMERANG_ACTIVE"
    e.isUnarmed = true
    e.scytheGlow = 0
    e.unarmedDartTimer = 30
    e.actionTimer = 180
    e.boomerangLaunchAnimTimer = 10
    local maxD = max(220, min(520, sqrt((player.x - e.x)^2 + (player.y - e.y)^2) + 60))
    e.boomerangScythe = {
      active = true, x = e.x, y = e.y, sx = e.x, sy = e.y,
      moveAngle = aim, angle = 0, phase = "OUT", state = "OUT",
      maxDist = maxD, timer = 0, rot = 0, radius = 34, dartAcc = 0
    }
    setAttackAnim(e, "SCYTHE_BOOMERANG", "STRIKE", 10, 1)
    if audioMod and audioMod.play then audioMod.play("vamp_scythe_draw") end

  elseif sk == "SOUL_WELLS" then
    local cnt = enr and 6 or 5
    for w = 0, cnt - 1 do
      local wx, wy
      if w == 0 then wx, wy = player.x, player.y
      elseif w == 1 then wx, wy = player.x + (player.vx or 0) * 16, player.y + (player.vy or 0) * 16
      else
        local a = w * (TAU / (cnt - 1))
        local d = 110 + random() * 90
        wx, wy = player.x + cos(a) * d, player.y + sin(a) * d
      end
      local fz = 36 + w * 4
      e.soulWells[#e.soulWells + 1] = { x = wx, y = wy, radius = 44, fuse = fz, maxFuse = fz, timer = fz, maxTimer = fz, detonated = false }
    end
    setAttackAnim(e, "SOUL_WELLS", "STRIKE", 16, 1)
    if audioMod and audioMod.play then audioMod.play("singularity"); audioMod.play("altar_stone_thud") end
    e.actionState = "POST_ATTACK_RECOVERY"; e.actionTimer = 16

  elseif sk == "PHANTOM_TRIAD_SLASH" then
    local baseA = atan2(e.y - player.y, e.x - player.x)
    e.x, e.y = player.x + cos(baseA) * 215, player.y + sin(baseA) * 215
    e.prevBossX, e.prevBossY = e.x, e.y
    e.pushVx, e.pushVy = 0, 0
    local realAim = atan2(player.y - e.y, player.x - e.x)
    e.aimAngle = realAim
    e.facing = (cos(realAim) >= 0) and 1 or -1
    bossHazards.addTelegraph(world, {
      type = "SCYTHE_CLEAVE", x = e.x, y = e.y, angle = realAim,
      radius = 185, arcHalf = PI * 0.50, timer = 36, maxTimer = 36, damage = floor(baseDmg * 0.40 + 0.5), color = "#ff4757",
      boss = e, followBoss = true
    })
    for c = 1, 2 do
      local ca = baseA + c * (TAU / 3)
      local cx, cy = player.x + cos(ca) * 215, player.y + sin(ca) * 215
      local clAim = atan2(player.y - cy, player.x - cx)
      bossHazards.addTelegraph(world, {
        type = "SCYTHE_CLEAVE", x = cx, y = cy, angle = clAim,
        radius = 175, arcHalf = PI * 0.50, timer = 36, maxTimer = 36, damage = floor(baseDmg * 0.32 + 0.5), color = "#00cec9",
        boss = e, followBoss = false
      })
      e.triadClones[#e.triadClones + 1] = {
        x = cx, y = cy, slashAngle = clAim,
        timer = 36, maxTimer = 36, strikeTimer = 0, strikeMaxTimer = 20,
        telegraphed = true, slashed = false, fadeTimer = 22, alpha = 0.95
      }
    end
    e.actionState = "TRIAD_SLASH_ACTIVE"
    e.triadPhase = 1
    e.actionTimer = 36
    setAttackAnim(e, "PHANTOM_TRIAD_SLASH", "WINDUP", 36, 1)
    if audioMod and audioMod.play then audioMod.play("warp") end

  elseif sk == "SOUL_LANCES" or sk == "GRAVE_CROSS" or sk == "WAILING_RING" then
    beginReaperRanged(e, player, sk)
    if audioMod and audioMod.play then audioMod.play("charge") end

  elseif sk == "DEATH_TOLL" then
    e.actionState = "DEATH_TOLL_ACTIVE"
    e.deathToll = {
      active = true, x = e.x, y = e.y - 200, bellAlpha = 1.0, bellScale = 1.0,
      chimeCount = 0, maxChimes = 3, timer = 10, interval = 63,
      chimesLeft = 3, nextChimeTimer = 10, rings = {}
    }
    setAttackAnim(e, "DEATH_TOLL", "CHANNEL", 60, 1)
    if audioMod and audioMod.play then audioMod.play("singularity") end

  elseif sk == "VEIL_CLEAVE" then
    local rifts = enr and { aim, aim + PI * 0.5 } or { aim }
    for _, ra in ipairs(rifts) do
      e.veilCleaves[#e.veilCleaves + 1] = {
        x = player.x, y = player.y, angle = ra,
        len = 580, length = 580, w = 114, width = 114,
        fuse = 68, maxFuse = 68, timer = 68, maxTimer = 68,
        detonated = false, exploded = false, fade = 24, fadeTimer = 24,
        isEnraged = enr or isP3
      }
    end
    setAttackAnim(e, "VEIL_CLEAVE", "STRIKE", 18, 1)
    if audioMod and audioMod.play then audioMod.play("warp"); audioMod.play("axe_cleave") end
    e.actionState = "POST_ATTACK_RECOVERY"; e.actionTimer = 18

  elseif sk == "PURGATORY_CHAINS" then
    local cx, cy = (e.x + player.x) * 0.5, (e.y + player.y) * 0.5
    local rad = 554
    local anchors = {}
    for i = 1, 4 do
      local a = (i - 1) * (PI * 0.5) + PI * 0.25
      local an = {
        id = i - 1, baseType = "PURGATORY_ANCHOR", type = "PURGATORY_ANCHOR",
        isBossSubTarget = true, isTargetable = true, active = true, parentBoss = e,
        x = cx + cos(a) * rad, y = cy + sin(a) * rad,
        vx = 0, vy = 0, radius = 22, hp = 3000, maxHp = 3000, color = "#8e44ad", facing = 1, hitFlash = 0, knockbackMult = 0, dead = false, xp = 0
      }
      anchors[i] = an
      world.enemies[#world.enemies + 1] = an
    end
    world.grid:rebuild(world.enemies)
    e.purgatoryChains = { active = true, cx = cx, cy = cy, radius = rad, anchors = anchors, timer = 720, maxTimer = 720, shatteredLinkIndex = random(0, 3), cleaveCd = 40, pendingCleaveTimer = 0 }
    e.sinnerShadow = { active = true, history = {}, trail = {}, sampleAcc = 0, puddleAcc = 0 }
    setAttackAnim(e, "PURGATORY_CHAINS", "STRIKE", 20, 1)
    if audioMod and audioMod.play then audioMod.play("boss"); audioMod.play("axe_cleave") end
    e.actionState = "PURGATORY_CHAINS_ACTIVE"

  elseif sk == "WALL_OF_RESTLESS" then
    e.actionState = "WALL_OF_RESTLESS_ACTIVE"
    local ox, oy = e.x - cos(aim) * 120, e.y - sin(aim) * 120
    local g1 = -280 + (random() - 0.5) * 80
    local g2 = 280 + (random() - 0.5) * 80
    e.wallOfRestless = {
      active = true, x = ox, y = oy, angle = aim, dirAngle = aim,
      len = 1400, length = 1400, thick = 52, width = 52, thickness = 52,
      life = 480, maxLife = 480, fadeTimer = 30, shardAcc = 0,
      gap1 = g1, gap2 = g2,
      safeGates = { { centerOffset = g1, width = 90 }, { centerOffset = g2, width = 90 } }
    }
    e.wallLaunchAnimTimer = 18
    setAttackAnim(e, "WALL_OF_RESTLESS", "STRIKE", 18, 1)
    if audioMod and audioMod.play then audioMod.play("boss"); audioMod.play("axe_cleave") end
  end
end

local function clampToThroneArena(world, x, y)
  local tx, ty = x or 0, y or 0
  local ab = world and world.arenaBounds
  if ab and ab.type == "circle" then
    local acx = ab.cx or 0
    local acy = ab.cy or 0
    local maxR = max(0, (ab.radius or 620) - 260)
    local dx = tx - acx
    local dy = ty - acy
    local d = sqrt(dx * dx + dy * dy)
    if d > maxR and d > 1e-4 then
      tx = acx + (dx / d) * maxR
      ty = acy + (dy / d) * maxR
    end
  end
  return tx, ty
end

function M.prepareThroneTransition(world, boss, _player, _combat)
  if not boss then return end

  -- Cancela ataques ativos e âncoras de Purgatory Chains sem acionar RECOVERY
  if boss.purgatoryChains and boss.purgatoryChains.anchors then
    for j = 1, #boss.purgatoryChains.anchors do
      local a = boss.purgatoryChains.anchors[j]
      if a then
        a.active = false
        a.isTargetable = false
        a.hp = 0
        a.dead = true
        a.deathProcessed = true
      end
    end
  end
  boss.purgatoryChains = nil
  boss.sinnerShadow = nil
  boss.soulTether = nil
  boss.tetherActive = false
  boss.tetherTension = 0
  boss.boomerangScythe = nil
  boss.isUnarmed = false
  boss.rangedAttack = nil
  boss.deathToll = nil
  boss.wallOfRestless = nil
  boss.veilCleaves = {}
  boss.triadClones = {}
  boss.blinkTarget = nil
  boss.delayedActions = {}
  boss.cleaveStep = 0
  boss.blinkStrikePhase = 0
  boss.triadPhase = 0
  boss.boomerangLaunchAnimTimer = 0
  boss.wallLaunchAnimTimer = 0
  boss.throneSweepStep = 0
  boss.throneScissorStep = 0
  boss.throneNextCooldown = nil
  if boss.throneOrbitScythes then
    boss.throneOrbitScythes.active = false
    boss.throneOrbitScythes.timer = 0
    boss.throneOrbitScythes.orbAcc = 0
  end
  boss._tetherOriginX = nil
  boss._tetherOriginY = nil
  resetAttackAnim(boss)

  -- Absorve/dissolve lanternas remanescentes sem backlash de HP nem RECOVERY
  if boss.lanterns then
    for j = 1, #boss.lanterns do
      local l = boss.lanterns[j]
      if l then
        l.active = false
        l.isTargetable = false
        l.hp = 0
        l.dead = true
        l.deathProcessed = true
      end
    end
  end
  boss.lanterns = {}

  if boss.introThroneDebris then
    boss.introThroneDebris.active = false
    boss.introThroneDebris.fade = 0
  end

  if world then
    if world.bossTelegraphs then
      for j = #world.bossTelegraphs, 1, -1 do
        local t = world.bossTelegraphs[j]
        if t and t.boss == boss then table.remove(world.bossTelegraphs, j) end
      end
    end
    if world.bossProjectiles then
      for j = #world.bossProjectiles, 1, -1 do
        local bp = world.bossProjectiles[j]
        if bp and (bp.owner == boss or bp.bossId == 3 or bp.type == "SOUL_SCYTHE") then
          table.remove(world.bossProjectiles, j)
        end
      end
    end
    if world.enemyBullets then
      for j = #world.enemyBullets, 1, -1 do
        local b = world.enemyBullets[j]
        if b and (b.owner == boss or b.bossId == 3) then table.remove(world.enemyBullets, j) end
      end
    end
    local enemies = world.enemies
    if enemies then
      for j = 1, #enemies do
        local m = enemies[j]
        if m and m ~= boss and not m.dead and (m.parentBoss == boss or m.baseType == "LANTERNA" or m.baseType == "PURGATORY_ANCHOR") then
          m.active = false
          m.isTargetable = false
          m.hp = 0
          m.dead = true
          m.deathProcessed = true
        end
      end
    end
  end

  local tx, ty = clampToThroneArena(world, boss.x, boss.y)
  boss.throneX = tx
  boss.throneY = ty
  boss.throneStartX = boss.x or tx
  boss.throneStartY = boss.y or ty
  boss.throneState = "REASSEMBLING"
  boss.throneProgress = 0.0
  boss.throneSitBlend = 0.0
  boss.throneLookBias = 0.0
  boss.thronePullIntensity = 0.0
  boss.facing = 1
  boss.knockbackMult = 0
  boss.pushVx = 0
  boss.pushVy = 0
  boss.vx = 0
  boss.vy = 0
  boss.moveSpeedNorm = 0
  boss.isVulnerable = false
  boss.pendingCollapse = false
  boss.actionState = "THRONE_TRANSITION"
  boss._throneBeatCrack = false
  boss._throneBeatWave1 = false
  boss._throneBeatWave2 = false
  boss._throneBeatSit = false
  boss._throneBeatSeal = false
end

function M.applyThroneCinematicPose(world, boss, p, _morph, _fc, audioMod, cam, combat)
  if not boss then return end
  local prog = clamp01(p or 0.0)
  boss.throneProgress = prog
  boss.facing = 1
  boss.pushVx = 0
  boss.pushVy = 0
  boss.vx = 0
  boss.vy = 0
  boss.moveSpeedNorm = 0

  local tx = boss.throneX or boss.x or 0
  local ty = boss.throneY or boss.y or 0
  local sx = boss.throneStartX or tx
  local sy = boss.throneStartY or ty
  local groundY = ty + mats.FOOT_LOCAL_Y * mats.BODY_SCALE

  -- 0.00..0.45: fendas douradas e emersão dos ossos quebrados
  if prog >= 0.06 and not boss._throneBeatCrack then
    boss._throneBeatCrack = true
    if audioMod and audioMod.play then audioMod.play("monolith_porcelain_crack") end
    if cam and cam.triggerShake then cam.triggerShake(6) end
    if combat and combat.addHitParticles then
      combat.addHitParticles(world, tx, groundY, "#d9a84c", 12)
    end
  end
  -- 0.22..0.72: remontagem escalonada em 4 ondas
  if prog >= 0.28 and not boss._throneBeatWave1 then
    boss._throneBeatWave1 = true
    if audioMod and audioMod.play then audioMod.play("altar_stone_thud") end
    if cam and cam.triggerShake then cam.triggerShake(7) end
    if combat and combat.addHitParticles then
      combat.addHitParticles(world, tx, groundY, "#d9a84c", 14)
    end
  end
  if prog >= 0.50 and not boss._throneBeatWave2 then
    boss._throneBeatWave2 = true
    if audioMod and audioMod.play then audioMod.play("monolith_porcelain_crack") end
    if cam and cam.triggerShake then cam.triggerShake(8) end
    if combat and combat.addHitParticles then
      combat.addHitParticles(world, tx, ty + 20, "#dfc17a", 16)
    end
  end

  -- 0.45..0.75: Thanatos desliza até (throneX, throneY) e se senta
  if prog < 0.45 then
    boss.x = sx
    boss.y = sy
    boss.throneSitBlend = 0.0
  elseif prog < 0.75 then
    local uSlide = smoothstep(seg(prog, 0.45, 0.75))
    boss.x = sx + (tx - sx) * uSlide
    boss.y = sy + (ty - sy) * uSlide
    boss.throneSitBlend = smoothstep(seg(prog, 0.50, 0.75))
  else
    boss.x = tx
    boss.y = ty
    boss.throneSitBlend = 1.0
  end
  boss.prevBossX = boss.x
  boss.prevBossY = boss.y

  if prog >= 0.70 and not boss._throneBeatSit then
    boss._throneBeatSit = true
    if audioMod and audioMod.play then audioMod.play("altar_stone_thud") end
    if cam and cam.triggerShake then cam.triggerShake(9) end
  end

  -- 0.75: Clímax — selo do Trono e manifestação das 2 foices flanqueando o chefe
  if prog >= 0.75 and not boss._throneBeatSeal then
    boss._throneBeatSeal = true
    boss.hasDualScythes = true
    if audioMod and audioMod.play then audioMod.play("bell_toll") end
    if cam and cam.triggerShake then cam.triggerShake(16) end
    emitDeathLightFlash(tx, ty, 380, 0.85, 0.66, 0.30, 0.76, 26)
  end

  -- 0.85..1.00: estabilização dos anéis gravitacionais
  if prog >= 0.85 then
    boss.thronePullIntensity = smoothstep(seg(prog, 0.85, 1.00)) * 0.35
  else
    boss.thronePullIntensity = 0.0
  end
end

local function updateThroneGravityPull(_world, player, e, dt60)
  if not e or not e.isThronePhase or e.throneState ~= "SEATED" or e.actionState == "DEATH_COLLAPSE" then
    return
  end
  if not player or (player.hp or 0) <= 0 then
    return
  end

  if e.throneX ~= nil and e.throneY ~= nil then
    e.x = e.throneX
    e.y = e.throneY
    e.prevBossX = e.x
    e.prevBossY = e.y
  end
  e.pushVx = 0
  e.pushVy = 0
  e.vx = 0
  e.vy = 0
  e.facing = 1
  e.moveSpeedNorm = 0

  -- Acompanhamento suave do olhar em direção ao jogador sem espelhar o trono
  local targetBias = max(-1.0, min(1.0, ((player.x or 0) - (e.x or 0)) / 280.0))
  e.throneLookBias = (e.throneLookBias or 0.0) + (targetBias - (e.throneLookBias or 0.0)) * min(1.0, 0.10 * dt60)

  local dx = (e.x or 0) - (player.x or 0)
  local dy = (e.y or 0) - (player.y or 0)
  local dist = sqrt(dx * dx + dy * dy)

  -- Curva elástica contínua em 4 faixas (px/frame a 60Hz, ZERO dano direto)
  local pull = 0.0
  if dist > 130.0 then
    if dist <= 240.0 then
      local u = (dist - 130.0) / 110.0
      pull = 0.45 + (1.15 - 0.45) * u
    elseif dist <= 400.0 then
      local u = (dist - 240.0) / 160.0
      pull = 1.15 + (u ^ 1.6) * 3.15
    else
      pull = 4.30 + min(3.80, (dist - 400.0) * 0.035)
    end
  end

  if (player.dashDuration or 0) > 0 or (player.ignisDashDuration or 0) > 0 or (player.invisTimer or 0) > 0 then
    pull = pull * 0.35
  end

  if pull > 0.0 and dist > 1e-4 then
    local step = min(pull * dt60, max(0.0, dist - 130.0))
    player.x = (player.x or 0) + (dx / dist) * step
    player.y = (player.y or 0) + (dy / dist) * step
  end

  e.thronePullIntensity = clamp01((dist - 130.0) / 270.0)
  e.thronePlayerDist = dist
  e.throneFieldPhase = (e.throneFieldPhase or 0.0) + dt60 * (1.0 + e.thronePullIntensity * 1.4)
end

local function selectThroneSkill(e, dist, _player)
  local last = e.lastUsedSkill
  local total = 0
  for i = 1, #THRONE_SKILLS do
    local sk = THRONE_SKILLS[i]
    if sk ~= last then
      local w
      if sk == "THRONE_DUAL_SWEEP" then w = (dist < 280) and 42 or 32
      elseif sk == "THRONE_SCISSOR_GUILLOTINE" then w = 28
      elseif sk == "DEATH_TOLL" then w = 26
      elseif sk == "THRONE_WELL_RING" then w = 24
      else w = 26 end
      total = total + w
    end
  end
  if total <= 0 then return "THRONE_DUAL_SWEEP" end
  local roll = random() * total
  local acc = 0
  for i = 1, #THRONE_SKILLS do
    local sk = THRONE_SKILLS[i]
    if sk ~= last then
      local w
      if sk == "THRONE_DUAL_SWEEP" then w = (dist < 280) and 42 or 32
      elseif sk == "THRONE_SCISSOR_GUILLOTINE" then w = 28
      elseif sk == "DEATH_TOLL" then w = 26
      elseif sk == "THRONE_WELL_RING" then w = 24
      else w = 26 end
      acc = acc + w
      if roll <= acc then return sk end
    end
  end
  return "THRONE_DUAL_SWEEP"
end

local function executeThroneSkill(world, _player, e, sk, aim, _combat, bossHazards, audioMod, _cam)
  local baseDmg = e.dmg or M.CONFIG.damage
  e.currentSkill = sk
  e.lastUsedSkill = sk
  e.aimAngle = aim
  e.facing = 1

  if sk == "THRONE_DUAL_SWEEP" then
    e.actionState = "THRONE_DUAL_SWEEP_ACTIVE"
    e.throneSweepDir = (random() < 0.5) and 1 or -1
    e.throneSweepStep = 1
    e.actionTimer = 40
    bossHazards.addTelegraph(world, {
      type = "SCYTHE_CLEAVE", x = e.x, y = e.y, angle = aim,
      radius = 245, arcHalf = 1.44, timer = 40, maxTimer = 40,
      damage = floor(baseDmg * 0.38 + 0.5), color = "#d9a84c",
      boss = e, followBoss = true,
    })
    setAttackAnim(e, "THRONE_DUAL_SWEEP", "WINDUP", 40, 1)

  elseif sk == "THRONE_SCISSOR_GUILLOTINE" then
    e.actionState = "THRONE_SCISSOR_ACTIVE"
    e.throneScissorStep = 1
    e.actionTimer = 44
    bossHazards.addTelegraph(world, {
      type = "SCYTHE_CLEAVE", x = e.x, y = e.y, angle = aim - 0.42,
      radius = 310, arcHalf = 0.32, timer = 44, maxTimer = 44,
      damage = floor(baseDmg * 0.44 + 0.5), color = "#ff4757",
      boss = e, followBoss = true,
    })
    bossHazards.addTelegraph(world, {
      type = "SCYTHE_CLEAVE", x = e.x, y = e.y, angle = aim + 0.42,
      radius = 310, arcHalf = 0.32, timer = 44, maxTimer = 44,
      damage = floor(baseDmg * 0.44 + 0.5), color = "#ff4757",
      boss = e, followBoss = true,
    })
    setAttackAnim(e, "THRONE_SCISSOR_GUILLOTINE", "WINDUP", 44, 1)

  elseif sk == "DEATH_TOLL" then
    e.actionState = "DEATH_TOLL_ACTIVE"
    e.deathToll = {
      active = true, x = e.x, y = e.y - 235, bellAlpha = 1.0, bellScale = 1.0,
      chimeCount = 0, maxChimes = 3, timer = 10, interval = 63,
      chimesLeft = 3, nextChimeTimer = 10, rings = {},
    }
    setAttackAnim(e, "DEATH_TOLL", "CHANNEL", 60, 1)
    if audioMod and audioMod.play then audioMod.play("singularity") end

  elseif sk == "THRONE_WELL_RING" then
    e.throneWellToggle = not e.throneWellToggle
    local isInner = e.throneWellToggle
    local cnt = isInner and 6 or 8
    local ringR = isInner and 160 or 285
    local wellR = isInner and 44 or 48
    local stepMul = isInner and 3 or 2
    local baseAng = random() * TAU
    for i = 1, cnt do
      local a = baseAng + ((i - 1) / cnt) * TAU
      local wx = e.x + cos(a) * ringR
      local wy = e.y + sin(a) * ringR
      local fz = 48 + i * stepMul
      e.soulWells[#e.soulWells + 1] = {
        x = wx, y = wy, radius = wellR,
        fuse = fz, maxFuse = fz, timer = fz, maxTimer = fz,
        detonated = false,
      }
    end
    setAttackAnim(e, "THRONE_WELL_RING", "STRIKE", 24, 1)
    if audioMod and audioMod.play then
      audioMod.play("singularity")
      audioMod.play("altar_stone_thud")
    end
    e.actionState = "POST_ATTACK_RECOVERY"
    e.actionTimer = 24
    e.throneNextCooldown = 32

  elseif sk == "THRONE_ORBIT_SCYTHES" then
    e.actionState = "THRONE_ORBIT_ACTIVE"
    if not e.throneOrbitScythes then
      e.throneOrbitScythes = { active = false, timer = 0, maxTimer = 160, baseAngle = 0, angle = 0, radius = 135, orbAcc = 0 }
    end
    local orb = e.throneOrbitScythes
    orb.active = true
    orb.timer = 160
    orb.maxTimer = 160
    orb.baseAngle = aim
    orb.angle = aim
    orb.radius = 135
    orb.orbAcc = 0
    setAttackAnim(e, "THRONE_ORBIT_SCYTHES", "CHANNEL", 160, 1)
    if audioMod and audioMod.play then
      audioMod.play("vamp_scythe_draw")
      audioMod.play("boss")
    end
  end
end

local function updateThroneCombat(world, player, e, dt60, dx, dy, dist, combat, bossHazards, audioMod, cam)
  local baseDmg = e.dmg or M.CONFIG.damage
  local st = e.actionState
  e.isTargetable = true
  e.isVulnerable = false
  e.facing = 1

  if st == "THRONE_IDLE" then
    e.skillCooldown = (e.skillCooldown or 30) - dt60
    if e.skillCooldown <= 0 then
      local sk = selectThroneSkill(e, dist, player)
      local aim = atan2(dy, dx)
      executeThroneSkill(world, player, e, sk, aim, combat, bossHazards, audioMod, cam)
    end
    return

  elseif st == "THRONE_DUAL_SWEEP_ACTIVE" then
    e.actionTimer = (e.actionTimer or 0) - dt60
    if e.throneSweepStep == 1 and e.actionTimer <= 0 then
      setAttackAnim(e, "THRONE_DUAL_SWEEP", "STRIKE", 12, 1)
      if audioMod and audioMod.play then
        audioMod.play("axe_cleave")
        audioMod.play("vamp_scythe_draw")
      end
      if cam and cam.triggerShake then cam.triggerShake(8) end
      e.throneSweepStep = 15
      e.actionTimer = 12
    elseif e.throneSweepStep == 15 and e.actionTimer <= 0 then
      local aim2 = (e.aimAngle or atan2(dy, dx)) + 1.35 * (e.throneSweepDir or 1)
      e.aimAngle = aim2
      bossHazards.addTelegraph(world, {
        type = "SCYTHE_CLEAVE", x = e.x, y = e.y, angle = aim2,
        radius = 265, arcHalf = 1.52, timer = 28, maxTimer = 28,
        damage = floor(baseDmg * 0.42 + 0.5), color = "#ff4757",
        boss = e, followBoss = true,
      })
      setAttackAnim(e, "THRONE_DUAL_SWEEP", "WINDUP", 28, 2)
      e.throneSweepStep = 2
      e.actionTimer = 28
    elseif e.throneSweepStep == 2 and e.actionTimer <= 0 then
      setAttackAnim(e, "THRONE_DUAL_SWEEP", "STRIKE", 12, 2)
      if audioMod and audioMod.play then audioMod.play("axe_cleave") end
      if cam and cam.triggerShake then cam.triggerShake(10) end
      e.throneSweepStep = 25
      e.actionTimer = 12
    elseif e.throneSweepStep == 25 and e.actionTimer <= 0 then
      setAttackAnim(e, "THRONE_DUAL_SWEEP", "RECOVER", 18, 2)
      e.throneSweepStep = 0
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = 18
      e.throneNextCooldown = 28
    end
    return

  elseif st == "THRONE_SCISSOR_ACTIVE" then
    e.actionTimer = (e.actionTimer or 0) - dt60
    if e.throneScissorStep == 1 and e.actionTimer <= 0 then
      local aim = e.aimAngle or atan2(dy, dx)
      setAttackAnim(e, "THRONE_SCISSOR_GUILLOTINE", "STRIKE", 16, 1)
      if audioMod and audioMod.play then
        audioMod.play("axe_cleave")
        audioMod.play("tombstone_slam")
      end
      if cam and cam.triggerShake then cam.triggerShake(12) end
      local orbDmg = floor(baseDmg * 0.24 + 0.5)
      for k = 1, #SCISSOR_ORB_OFFSETS do
        local a = aim + SCISSOR_ORB_OFFSETS[k]
        world.enemyBullets[#world.enemyBullets + 1] = {
          x = e.x + cos(a) * 48, y = e.y + sin(a) * 48,
          vx = cos(a) * 3.8, vy = sin(a) * 3.8,
          radius = 7, dmg = orbDmg, life = 140,
          color = "#d9a84c", kind = "REAPER_SOUL_ORB", isBoss = true, bossId = 3, owner = e,
        }
      end
      e.throneScissorStep = 2
      e.actionTimer = 16
    elseif e.throneScissorStep == 2 and e.actionTimer <= 0 then
      setAttackAnim(e, "THRONE_SCISSOR_GUILLOTINE", "RECOVER", 20, 1)
      e.throneScissorStep = 0
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = 20
      e.throneNextCooldown = 30
    end
    return

  elseif st == "THRONE_ORBIT_ACTIVE" then
    local orb = e.throneOrbitScythes
    if not orb or not orb.active then
      e.actionState = "THRONE_IDLE"
      e.skillCooldown = 28
      return
    end
    orb.timer = max(0, orb.timer - dt60)
    local u = 1.0 - (orb.timer / max(1, orb.maxTimer or 160))
    orb.angle = orb.angle + 0.068 * dt60
    orb.radius = 135 + sin(u * PI) * 170

    -- Colisão das 2 foices opostas (angle e angle + PI) com o jogador
    local hitR = 34 + (player.radius or 14)
    local hitR2 = hitR * hitR
    local orbScytheDmg = floor(baseDmg * 0.30 + 0.5)
    for si = 0, 1 do
      local ang = orb.angle + si * PI
      local sx = e.x + cos(ang) * orb.radius
      local sy = e.y + sin(ang) * orb.radius
      local pdx = (player.x or 0) - sx
      local pdy = (player.y or 0) - sy
      if (pdx * pdx + pdy * pdy) <= hitR2 and (player.bossIFrames or 0) <= 0 then
        bossHazards.applyHazardDamage(world, player, orbScytheDmg, {
          source = "THRONE_ORBIT_SCYTHES", attacker = e, bossIFrames = 24, audioMod = audioMod, cam = cam,
        }, combat)
        break
      end
    end

    -- Rajada periódica de 3 orbes lentos a cada 56f
    orb.orbAcc = (orb.orbAcc or 0) + dt60
    if orb.orbAcc >= 56 then
      orb.orbAcc = orb.orbAcc - 56
      triggerAnimPulse(e, 14)
      local aim = atan2(dy, dx)
      local orbDmg = floor(baseDmg * 0.22 + 0.5)
      for k = 1, #ORBIT_ORB_OFFSETS do
        local a = aim + ORBIT_ORB_OFFSETS[k]
        world.enemyBullets[#world.enemyBullets + 1] = {
          x = e.x + cos(a) * 44, y = e.y + sin(a) * 44,
          vx = cos(a) * 3.9, vy = sin(a) * 3.9,
          radius = 6.5, dmg = orbDmg, life = 135,
          color = "#d9a84c", kind = "REAPER_SOUL_ORB", isBoss = true, bossId = 3, owner = e,
        }
      end
      if audioMod and audioMod.play then audioMod.play("shoot") end
    end

    if orb.timer <= 0 then
      orb.active = false
      setAttackAnim(e, "THRONE_ORBIT_SCYTHES", "RECOVER", 18, 1)
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = 18
      e.throneNextCooldown = 30
    end
    return

  elseif st == "POST_ATTACK_RECOVERY" then
    e.actionTimer = (e.actionTimer or 0) - dt60
    if e.actionTimer <= 0 then
      e.actionState = "THRONE_IDLE"
      e.skillCooldown = e.throneNextCooldown or 30
      e.throneNextCooldown = nil
    end
    return
  end

  -- Fallback seguro para nunca escapar para CHASE enquanto entronizado
  e.actionState = "THRONE_IDLE"
  e.skillCooldown = max(12, e.skillCooldown or 24)
end

function M.update(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if not e or e.dead then return end

  -- 0. DEATH_COLLAPSE (360f / 6.0s em 4 atos próprios)
  if (e.hp or 0) <= 0 and e.actionState ~= "DEATH_COLLAPSE" then
    e.hp = 0
    e.actionState = "DEATH_COLLAPSE"
    e.deathMaxTimer = M.CONFIG.deathDuration or 360
    e.deathTimer = e.deathMaxTimer
    e.deathProgress = 0
    e.defeatProgress = 0
    e.deathAct = 1
    e.deathSeed = floor(random() * 10000)
    e.deathPoolsLaid = true
    e.isTargetable = false
    e.isVulnerable = false
    e.titleTimer = 0
    e.deathBeatAct1Crack = false
    e.deathBeatScytheSlam = false
    e.deathBeatMaskCrack = false
    e.deathBeatSouls = false
    e.deathBeatFade = false

    local angles = {}
    if e.lanterns then
      for i = 1, #e.lanterns do
        local l = e.lanterns[i]
        if l and l.active and not l.dead then
          angles[#angles + 1] = l.angle or l.orbitAngle or (((i - 1) / max(1, #e.lanterns)) * TAU)
        end
      end
    end
    if #angles == 0 then
      angles[1], angles[2], angles[3] = 0.2, 2.3, 4.4
    end
    e.deathLanternAngles = angles

    e.diedOnThrone = (e.isThronePhase == true or e.throneState == "SEATED")
    if e.diedOnThrone then
      e.facing = 1
      e.x = (e.throneX ~= nil) and e.throneX or e.x
      e.y = (e.throneY ~= nil) and e.throneY or e.y
      e.prevBossX = e.x
      e.prevBossY = e.y
      e.pushVx = 0
      e.pushVy = 0
      e.vx = 0
      e.vy = 0
    end

    M.cleanupEntities(world, e, combat)
    if player then
      player.iFrames = max(player.iFrames or 0, 90)
      player.bossIFrames = max(player.bossIFrames or 0, 90)
    end
    if audioMod and audioMod.play then audioMod.play("shatter") end
    if cam and cam.triggerShake then cam.triggerShake(14) end
    emitDeathLightFlash(e.x, e.y, 290, 0.22, 0.90, 0.94, 0.85, 22)
    return
  elseif e.actionState == "DEATH_COLLAPSE" then
    e.isTargetable = false
    e.isVulnerable = false
    if e.diedOnThrone then
      e.facing = 1
    end
    if player then
      player.iFrames = max(player.iFrames or 0, 75)
      player.bossIFrames = max(player.bossIFrames or 0, 75)
    end
    local maxT = max(1, e.deathMaxTimer or M.CONFIG.deathDuration or 360)
    e.deathTimer = max(0, (e.deathTimer or maxT) - dt60)
    local p = clamp01(1 - (e.deathTimer / maxT))
    e.deathProgress = p
    e.defeatProgress = p

    if p < 0.25 then
      e.deathAct = 1
      if cam and cam.triggerShake then cam.triggerShake(1.4 + 2.6 * (p / 0.25)) end
      if p >= 0.08 and not e.deathBeatAct1Crack then
        e.deathBeatAct1Crack = true
        if audioMod and audioMod.play then audioMod.play("monolith_porcelain_crack") end
        if cam and cam.triggerShake then cam.triggerShake(8) end
      end
    elseif p < 0.55 then
      e.deathAct = 2
      if p >= 0.27 and not e.deathBeatScytheSlam then
        e.deathBeatScytheSlam = true
        if audioMod and audioMod.play then
          audioMod.play("tombstone_slam")
          audioMod.play("bell_toll")
        end
        if cam and cam.triggerShake then cam.triggerShake(18) end
        if combat and combat.addHitParticles then
          combat.addHitParticles(world, e.x + (e.facing or 1) * 122, e.y + 130, "#00cec9", 18)
          combat.addHitParticles(world, e.x + (e.facing or 1) * 122, e.y + 130, "#dfc17a", 10)
        end
        emitDeathLightFlash(e.x + (e.facing or 1) * 122, e.y + 128, 380, 0.22, 0.76, 0.82, 0.68, 26)
      end
      if p >= 0.42 and not e.deathBeatMaskCrack then
        e.deathBeatMaskCrack = true
        if audioMod and audioMod.play then audioMod.play("death_collapse") end
        if cam and cam.triggerShake then cam.triggerShake(11) end
      end
    elseif p < 0.82 then
      e.deathAct = 3
      if p >= 0.56 and not e.deathBeatSouls then
        e.deathBeatSouls = true
        if audioMod and audioMod.play then
          audioMod.play("death_evaporate")
          audioMod.play("singularity")
        end
        if cam and cam.triggerShake then cam.triggerShake(9) end
      end
    else
      e.deathAct = 4
      if p >= 0.84 and not e.deathBeatFade then
        e.deathBeatFade = true
        if audioMod and audioMod.play then audioMod.play("forcefield") end
        if cam and cam.triggerShake then cam.triggerShake(3) end
      end
    end

    if e.deathTimer <= 0 then
      e.deathProgress = 1.0
      e.defeatProgress = 1.0
      e.actionState = "DEAD"
      e.dead = true
      M.cleanupEntities(world, e, combat)
    end
    return
  end
  if (e.titleTimer or 0) > 0 then e.titleTimer = max(0, e.titleTimer - dt60) end
  local hpRatio = (player.hp or 100) / max(1, player.maxHp or 100)
  e.scalesTilt = (e.scalesTilt or 0) + ((hpRatio - 0.5) * 0.8 - (e.scalesTilt or 0)) * min(1, 0.1 * dt60)
  -- Procedural visual state updates
  local lerpK = min(1, 0.12 * dt60)
  e.wingSpan = (e.wingSpan or 1.0) + ((e.wingTargetSpan or 1.0) - (e.wingSpan or 1.0)) * lerpK
  e.wingFlap = sin((world.frameCount or 0) * 0.10) * 0.08
  e.prevScytheAngle = e.scytheAngle or 0.0
  e.scytheAngle = (e.scytheAngle or 0.0) + ((e.scytheTargetAngle or 0.0) - (e.scytheAngle or 0.0)) * lerpK
  e.crankAngle = ((e.crankAngle or 0) + ((e.scytheAngle - e.prevScytheAngle) * 2.2)) * (0.92 ^ dt60)
  e.scytheGlow = max(0, (e.scytheGlow or 0) - 0.02 * dt60)
  e.eyePulse = (sin((world.frameCount or 0) * 0.14) + 1) * 0.5
  e.jawDrop = (e.jawDrop or 0) + ((e.jawTarget or (e.isEnraged and 0.18 or 0)) - (e.jawDrop or 0)) * lerpK
  e.haloAngle = (e.haloAngle or 0) + (e.isPhase3 and 0.04 or 0.018) * dt60
  e.astrolabeAngle = (e.astrolabeAngle or 0) + (e.astrolabeSpeed or 0.04) * dt60
  updateAttackAnim(e, dt60)

  -- Deslocamento local (facing-aware) com proteção contra picos de teleporte
  local moveDx = (e.x or 0) - (e.prevBossX or e.x or 0)
  local moveDy = (e.y or 0) - (e.prevBossY or e.y or 0)
  e.prevBossX, e.prevBossY = e.x or 0, e.y or 0
  local moveDist = sqrt(moveDx * moveDx + moveDy * moveDy)
  if moveDist > 40 then
    moveDx, moveDy, moveDist = 0, 0, 0
  end
  local facing = ((e.facing or 1) < 0) and -1 or 1
  local refSpd = max(0.01, (e.speed or 2.1) * dt60)
  local targetNorm = clamp01(moveDist / refSpd)
  local targetFwd = max(-1, min(1, (moveDx * facing) / refSpd))
  local targetVert = max(-1, min(1, moveDy / refSpd))
  local curNorm = e.moveSpeedNorm or 0
  local normLerp = min(1, ((targetNorm > curNorm) and 0.16 or 0.12) * dt60)
  e.moveSpeedNorm = curNorm + (targetNorm - curNorm) * normLerp
  e.walkFwdNorm = (e.walkFwdNorm or 0) + (targetFwd - (e.walkFwdNorm or 0)) * normLerp
  e.walkVertNorm = (e.walkVertNorm or 0) + (targetVert - (e.walkVertNorm or 0)) * normLerp

  -- Respiração suave só quando parado; durante a marcha a curva vertical vem da pelve IK
  e.floatBob = sin((world.frameCount or 0) * 0.055) * 2.2 * (1.0 - clamp01(e.moveSpeedNorm or 0))
  local clothRate = 0.014 + (e.moveSpeedNorm or 0) * ((e.isEnraged or e.isPhase3) and 0.028 or 0.018)
  e.clothWavePhase = ((e.clothWavePhase or 0) + clothRate * dt60) % 1.0

  -- Cadência espectral e rastro contínuo de névoa fria (mantém walkPhase por retrocompatibilidade)
  local phaseRate = e.isPhase3 and 0.037 or (e.isEnraged and 0.039 or 0.042)
  local prevP = e.walkPhase or 0
  local rawNextP = prevP + moveDist * phaseRate
  e.walkPrevPhase = prevP
  e.walkPhase = rawNextP % TAU

  if (e.moveSpeedNorm or 0) >= 0.22
    and not e.isVulnerable and not e.isThronePhase
    and e.actionState ~= "SPAWN_INTRO" and e.actionState ~= "DEATH_COLLAPSE" then
    e.glideMistAcc = (e.glideMistAcc or 0) + dt60
    if e.glideMistAcc >= 18 then
      e.glideMistAcc = e.glideMistAcc - 18
      local trailLocalX = -8.0 * clamp01(e.moveSpeedNorm or 0)
      local pxWorld = (e.x or 0) + trailLocalX * facing * mats.BODY_SCALE
      local pyWorld = (e.y or 0) + (mats.FOOT_LOCAL_Y - 1.5) * mats.BODY_SCALE

      if not e.stepPuffs then
        e.stepPuffs = {
          { active = false, x = 0, y = 0, life = 0, maxLife = 24, side = 1, scale = 1.0, dark = false },
          { active = false, x = 0, y = 0, life = 0, maxLife = 24, side = 1, scale = 1.0, dark = false },
          { active = false, x = 0, y = 0, life = 0, maxLife = 24, side = 1, scale = 1.0, dark = false },
          { active = false, x = 0, y = 0, life = 0, maxLife = 24, side = 1, scale = 1.0, dark = false },
          { active = false, x = 0, y = 0, life = 0, maxLife = 24, side = 1, scale = 1.0, dark = false },
          { active = false, x = 0, y = 0, life = 0, maxLife = 24, side = 1, scale = 1.0, dark = false },
        }
        e.stepPuffCursor = 1
      end
      local idx = e.stepPuffCursor or 1
      local pf = e.stepPuffs[idx]
      pf.active = true
      pf.x = pxWorld
      pf.y = pyWorld
      pf.life = 24
      pf.maxLife = 24
      pf.side = -facing
      pf.scale = e.isEnraged and 1.12 or 0.96
      pf.dark = (e.isEnraged or e.isPhase3) == true
      e.stepPuffCursor = (idx % #e.stepPuffs) + 1
    end
  else
    e.glideMistAcc = 0
  end

  if e.stepPuffs then
    for pi = 1, #e.stepPuffs do
      local pf = e.stepPuffs[pi]
      if pf.active then
        pf.life = pf.life - dt60
        if pf.life <= 0 then
          pf.active = false
          pf.life = 0
        end
      end
    end
  end

  if e.introThroneDebris and e.introThroneDebris.active then
    local dur = max(1, e.introThroneDebris.dur or 150)
    e.introThroneDebris.fade = (e.introThroneDebris.fade or 0) + (dt60 / dur)
    if e.introThroneDebris.fade >= 1.0 then
      e.introThroneDebris.fade = 1.0
      e.introThroneDebris.active = false
    end
  end

  -- Inclinação corporal passa para pose.torsoLean (pivô na cintura, sempre p/ frente)
  e.tiltTarget = 0
  e.tilt = (e.tilt or 0) + (e.tiltTarget - (e.tilt or 0)) * lerpK
  e.collapseProgress = e.isVulnerable and min(1, (e.collapseProgress or 0) + 0.05 * dt60) or max(0, (e.collapseProgress or 0) - 0.08 * dt60)
  if e.afterImages then
    for ai = #e.afterImages, 1, -1 do
      e.afterImages[ai].life = e.afterImages[ai].life - dt60
      if e.afterImages[ai].life <= 0 then table.remove(e.afterImages, ai) end
    end
  end

  -- Ghost trail somente durante deslocamento real (fim do oval empilhado no centro)
  e.ghostTrailAcc = (e.ghostTrailAcc or 0) + dt60
  local canEmitGhost = (not e.isThronePhase)
    and e.throneState ~= "SEATED" and e.throneState ~= "REASSEMBLING"
    and e.actionState ~= "SPAWN_INTRO" and e.actionState ~= "DEATH_COLLAPSE" and e.actionState ~= "RECOVERY"
    and ((e.moveSpeedNorm or 0) > 0.25 or moveDist > 1.2)
  if e.ghostTrailAcc >= 3 then
    e.ghostTrailAcc = e.ghostTrailAcc - 3
    if canEmitGhost then
      local gtList = e.ghostTrail
      local prevPt = gtList[#gtList]
      local farEnough = true
      if prevPt then
        local gdx, gdy = (e.x or 0) - prevPt.x, (e.y or 0) - prevPt.y
        farEnough = (gdx * gdx + gdy * gdy) >= 100
      end
      if farEnough then
        gtList[#gtList + 1] = { x = e.x, y = e.y, facing = facing, life = 18, alpha = 0.35, enraged = e.isEnraged or e.isPhase3 }
        if #gtList > 8 then table.remove(gtList, 1) end
      end
    end
  end
  for i = #e.ghostTrail, 1, -1 do
    local gt = e.ghostTrail[i]
    gt.life = gt.life - dt60
    gt.alpha = max(0, (gt.life / 18) * 0.35)
    if gt.life <= 0 then table.remove(e.ghostTrail, i) end
  end

  -- Eye trails ativos em P2/P3 durante movimento ou golpe (2 fios finos de brasa rubi)
  e.eyeTrails = e.eyeTrails or {}
  for i = #e.eyeTrails, 1, -1 do
    local pt = e.eyeTrails[i]
    pt.life = (pt.life or 0) - dt60
    if pt.life <= 0 then table.remove(e.eyeTrails, i) end
  end
  local isStrikingAnim = e.attackAnim and e.attackAnim.active and e.attackAnim.phase == "STRIKE"
  if (e.isEnraged or e.isPhase3) and not e.isVulnerable
    and e.actionState ~= "SPAWN_INTRO" and e.actionState ~= "DEATH_COLLAPSE"
    and (moveDist > 1.0 or isStrikingAnim) then
    e.eyeTrailAcc = (e.eyeTrailAcc or 0) + dt60
    if e.eyeTrailAcc >= 2 then
      e.eyeTrailAcc = e.eyeTrailAcc - 2
      e.eyeTrails[#e.eyeTrails + 1] = {
        x = e.x,
        y = e.y + mats.SKULL_LOCAL_Y * mats.BODY_SCALE,
        facing = facing,
        life = 14,
        maxLife = 14,
      }
      if #e.eyeTrails > 8 then table.remove(e.eyeTrails, 1) end
    end
  end

  local ratio = e.hp / max(1, e.maxHp)
  if e.actionState ~= "SPAWN_INTRO" then
    if ratio < 0.60 and not e.hasEnraged and bossPhaseCinematic.isBossPhaseReady(e, 2) then
      e.hasEnraged = true; e.isEnraged = true; e.speed = M.CONFIG.speed * 1.32; e.lanternAngularSpeed = 0.026 * 1.5
      e.isVulnerable = false; e.actionState = "ENRAGE_TRANSITION"; e.actionTimer = 65
      cancelBossCleaves(world, e)
      setAttackAnim(e, "ENRAGE_TRANSITION", "CHANNEL", 65, 1)
      breakPurgatoryChains(e, world, false, combat, audioMod, cam)
      bossHazards.addShockwave(world, { x = e.x, y = e.y, radius = 18, maxRadius = 340, speed = 6.5, damage = floor((e.dmg or 246) * 0.42 + 0.5), isReaperWave = true, color = "#ff4757", colorRgb = "255, 71, 87" })
      if e.lanterns then
        for _, l in ipairs(e.lanterns) do l.dead = true; l.hp = 0; l.active = false end
      end
      spawnLanterns(e, world, 4, 4800)
      if cam and cam.triggerShake then cam.triggerShake(18) end
      if audioMod and audioMod.play then audioMod.play("boss") end
      return
    elseif ratio < 0.30 and not e.isPhase3 and bossPhaseCinematic.isBossPhaseReady(e, 3) then
      -- Fallback seguro caso disparado sem bossPhaseCinematic (ex.: testes unitários)
      if e.throneX == nil or e.throneY == nil or e.throneState ~= "REASSEMBLING" then
        M.prepareThroneTransition(world, e, player, combat)
      end
      e.isPhase3 = true
      e.isEnraged = true
      e.hasEnraged = true
      e.isThronePhase = true
      e.hasDualScythes = true
      e.throneState = "SEATED"
      e.throneSitBlend = 1.0
      e.throneProgress = 1.0
      e.x = e.throneX or e.x
      e.y = e.throneY or e.y
      e.prevBossX = e.x
      e.prevBossY = e.y
      e.facing = 1
      e.knockbackMult = 0
      e.speed = 0
      e.pushVx = 0
      e.pushVy = 0
      e.moveSpeedNorm = 0
      e.isVulnerable = false
      e.actionState = "THRONE_IDLE"
      e.skillCooldown = 36
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, { x = e.x, y = e.y, radius = 22, maxRadius = 420, speed = 8.0, damage = 0, isReaperWave = true, color = "#d9a84c", colorRgb = "217, 168, 76" })
      end
      if cam and cam.triggerShake then cam.triggerShake(18) end
      if audioMod and audioMod.play then audioMod.play("bell_toll") end
      return
    end
  end

  updateSubsystems(world, player, e, dt60, combat, bossHazards, audioMod, cam)
  if e.isThronePhase and e.throneState == "SEATED" then
    updateThroneGravityPull(world, player, e, dt60)
    if e.actionState ~= "DEATH_TOLL_ACTIVE" or not e.deathToll then
      local tdx, tdy = player.x - e.x, player.y - e.y
      local tdist = max(1, sqrt(tdx * tdx + tdy * tdy))
      updateThroneCombat(world, player, e, dt60, tdx, tdy, tdist, combat, bossHazards, audioMod, cam)
      return
    end
  end

  local dx, dy = player.x - e.x, player.y - e.y
  local dist = max(1, sqrt(dx * dx + dy * dy))
  local st = e.actionState

  if st == "SPAWN_INTRO" then
    e.isTargetable = false
    local dur = max(1, e.introDuration or M.CONFIG.introDuration or 360)
    e.introTimer = max(0, (e.introTimer or dur) - dt60)
    local p = clamp01(1 - (e.introTimer / dur))

    e.walkPhase = 0; e.walkPrevPhase = 0; e.moveSpeedNorm = 0; e.walkFwdNorm = 0; e.walkVertNorm = 0
    e.tilt = 0; e.tiltTarget = 0
    e.jawDrop = 0; e.jawTarget = 0
    e.scytheAngle = 0; e.scytheTargetAngle = 0

    if p < 0.22 then e.introAct = 1
    elseif p < 0.46 then e.introAct = 2
    elseif p < 0.74 then e.introAct = 3
    elseif p < 0.90 then e.introAct = 4
    else e.introAct = 5 end

    local facing = ((e.facing or 1) < 0) and -1 or 1
    local slamX = e.x + facing * (45.0 * mats.BODY_SCALE)
    local slamY = e.y + mats.FOOT_LOCAL_Y * mats.BODY_SCALE

    if p >= 0.04 and not e.introBeatThroneBell then
      e.introBeatThroneBell = true
      if audioMod and audioMod.play then audioMod.play("bell_toll") end
    end
    if p >= 0.26 and not e.introBeatRiseStep then
      e.introBeatRiseStep = true
      if audioMod and audioMod.play then
        audioMod.play("reaper_step")
        audioMod.play("altar_stone_thud")
      end
      if cam and cam.triggerShake then cam.triggerShake(5) end
    end
    if p >= 0.46 and not e.introBeatCollapse then
      e.introBeatCollapse = true
      if audioMod and audioMod.play then
        audioMod.play("tombstone_slam")
        audioMod.play("monolith_porcelain_crack")
      end
      if cam and cam.triggerShake then cam.triggerShake(15) end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, slamX, slamY, "#dfc17a", 14)
        combat.addHitParticles(world, slamX, slamY, "#00cec9", 8)
      end
      emitDeathLightFlash(slamX, slamY, 350, 0.85, 0.72, 0.36, 0.74, 24)
    end
    if p >= 0.56 and not e.introBeatCollapse2 then
      e.introBeatCollapse2 = true
      if audioMod and audioMod.play then audioMod.play("monolith_porcelain_crack") end
      if cam and cam.triggerShake then cam.triggerShake(7) end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, e.x, slamY, "#dfc17a", 10)
      end
    end
    if p >= 0.62 and not e.introBeatTitle then
      e.introBeatTitle = true
      e.titleTimer = 175
      e.titleMaxTimer = 175
      e.hasTriggeredTitle = true
      if audioMod and audioMod.play then audioMod.play("bell_toll") end
    end
    if p >= 0.74 and not e.introBeatLanterns then
      e.introBeatLanterns = true
      if audioMod and audioMod.play then
        audioMod.play("vamp_scythe_draw")
        audioMod.play("shatter")
      end
      if cam and cam.triggerShake then cam.triggerShake(12) end
      if combat and combat.addHitParticles then
        combat.addHitParticles(world, e.x, e.y - 36, "#00cec9", 12)
      end
      emitDeathLightFlash(e.x, e.y - 36, 380, 0.22, 0.88, 0.94, 0.72, 24)
    end
    if p >= 0.90 and not e.introBeatFinal then
      e.introBeatFinal = true
      if audioMod and audioMod.play then
        audioMod.play("bell_toll")
        audioMod.play("boss")
      end
      if cam and cam.triggerShake then cam.triggerShake(14) end
      if bossHazards and bossHazards.addShockwave then
        bossHazards.addShockwave(world, { x = e.x, y = e.y + 128, radius = 20, maxRadius = 360, speed = 9.0, damage = 0, isReaperWave = true, color = "#00cec9", colorRgb = "0, 206, 201" })
      end
    end

    if e.introTimer <= 0 then
      if e.introThroneDebris then
        e.introThroneDebris.active = true
        e.introThroneDebris.x = e.x or 0
        e.introThroneDebris.y = e.y or 0
        e.introThroneDebris.facing = facing
        e.introThroneDebris.fade = 0.45
        e.introThroneDebris.dur = 150
      end
      for i = 1, #(e.lanterns or {}) do e.lanterns[i].isTargetable = true end
      e.isTargetable = true
      if e.pendingCollapse or #(e.lanterns or {}) == 0 then
        e.pendingCollapse = false; e.actionState = "RECOVERY"; e.recoveryTimer = 120; e.isVulnerable = true
      else
        e.actionState = "CHASE"; e.skillCooldown = 75
      end
    end
    return

  elseif st == "THRONE_TRANSITION" or st == "THRONE_IDLE" then
    e.facing = 1
    e.pushVx = 0
    e.pushVy = 0
    e.moveSpeedNorm = 0
    e.isTargetable = (st ~= "THRONE_TRANSITION")
    if st == "THRONE_IDLE" and e.throneX ~= nil and e.throneY ~= nil then
      e.x = e.throneX
      e.y = e.throneY
      e.prevBossX = e.x
      e.prevBossY = e.y
    end
    return

  elseif st == "ENRAGE_TRANSITION" then
    e.actionTimer = e.actionTimer - dt60
    if e.actionTimer <= 0 then resetAttackAnim(e); e.actionState = "CHASE"; e.skillCooldown = 25 end
    return

  elseif st == "RECOVERY" then
    e.isVulnerable = true; e.recoveryTimer = e.recoveryTimer - dt60
    if e.recoveryTimer <= 0 then
      resetAttackAnim(e)
      e.isVulnerable = false; e.actionState = "CHASE"; e.skillCooldown = e.isEnraged and 12 or 18
      if audioMod and audioMod.play then audioMod.play("boss") end
    end
    return

  elseif st == "POST_ATTACK_RECOVERY" then
    e.actionTimer = e.actionTimer - dt60 * (e.isPhase3 and 1.5 or 1.0)
    if e.actionTimer <= 0 then
      if e.isThronePhase then
        e.actionState = "THRONE_IDLE"
        e.skillCooldown = e.throneNextCooldown or 30
        e.throneNextCooldown = nil
      else
        e.actionState = "CHASE"; e.skillCooldown = e.isPhase3 and 8 or (e.isEnraged and 12 or 18)
      end
    end
    return

  elseif st == "DOUBLE_CLEAVE_ACTIVE" then
    e.actionTimer = (e.actionTimer or 0) - dt60
    if e.cleaveStep == 1 and e.actionTimer <= 0 then
      local aim = e.aimAngle or atan2(dy, dx)
      e.pushVx = (e.pushVx or 0) + cos(aim) * 3.2
      e.pushVy = (e.pushVy or 0) + sin(aim) * 3.2
      setAttackAnim(e, "DOUBLE_CLEAVE", "STRIKE", 10, 1)
      if audioMod and audioMod.play then audioMod.play("axe_cleave"); audioMod.play("vamp_scythe_draw") end
      e.cleaveStep = 15
      e.actionTimer = 10
    elseif e.cleaveStep == 15 and e.actionTimer <= 0 then
      local aim2 = (e.aimAngle or atan2(dy, dx)) + 0.38 * (e.facing or 1)
      local t2 = e.isEnraged and 26 or 32
      e.aimAngle = aim2
      bossHazards.addTelegraph(world, {
        type = "SCYTHE_CLEAVE", x = e.x, y = e.y, angle = aim2, radius = 215, arcHalf = PI * 0.55,
        timer = t2, maxTimer = t2, damage = floor((e.dmg or 246) * 0.42 + 0.5), color = "#ff4757",
        boss = e, followBoss = true
      })
      setAttackAnim(e, "DOUBLE_CLEAVE", "WINDUP", t2, 2)
      e.cleaveStep = 2
      e.actionTimer = t2
    elseif e.cleaveStep == 2 and e.actionTimer <= 0 then
      local aim2 = e.aimAngle or atan2(dy, dx)
      e.pushVx = (e.pushVx or 0) + cos(aim2) * 3.6
      e.pushVy = (e.pushVy or 0) + sin(aim2) * 3.6
      setAttackAnim(e, "DOUBLE_CLEAVE", "STRIKE", 12, 2)
      if audioMod and audioMod.play then audioMod.play("axe_cleave") end
      e.cleaveStep = 25
      e.actionTimer = 12
    elseif e.cleaveStep == 25 and e.actionTimer <= 0 then
      setAttackAnim(e, "DOUBLE_CLEAVE", "RECOVER", 16, 2)
      e.cleaveStep = 0
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = 16
    end
    return

  elseif st == "BLINK_STRIKE_ACTIVE" then
    e.actionTimer = (e.actionTimer or 0) - dt60
    if e.blinkStrikePhase == 1 and e.actionTimer <= 0 then
      local aim = e.aimAngle or atan2(dy, dx)
      e.pushVx = (e.pushVx or 0) + cos(aim) * 3.4
      e.pushVy = (e.pushVy or 0) + sin(aim) * 3.4
      setAttackAnim(e, "PHANTOM_BLINK", "STRIKE", 12, 2)
      if audioMod and audioMod.play then audioMod.play("vamp_scythe_draw"); audioMod.play("axe_cleave") end
      e.blinkStrikePhase = 2
      e.actionTimer = 12
    elseif e.blinkStrikePhase == 2 and e.actionTimer <= 0 then
      setAttackAnim(e, "PHANTOM_BLINK", "RECOVER", 16, 2)
      e.blinkStrikePhase = 0
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = 16
    end
    return

  elseif st == "TRIAD_SLASH_ACTIVE" then
    e.actionTimer = (e.actionTimer or 0) - dt60
    if e.triadPhase == 1 and e.actionTimer <= 0 then
      setAttackAnim(e, "PHANTOM_TRIAD_SLASH", "STRIKE", 14, 1)
      if audioMod and audioMod.play then audioMod.play("axe_cleave") end
      e.triadPhase = 2
      e.actionTimer = 14
    elseif e.triadPhase == 2 and e.actionTimer <= 0 then
      setAttackAnim(e, "PHANTOM_TRIAD_SLASH", "RECOVER", 16, 1)
      e.triadPhase = 0
      e.actionState = "POST_ATTACK_RECOVERY"
      e.actionTimer = 16
    end
    return

  elseif st == "VORTEX_HARVEST" then
    e.actionTimer = e.actionTimer - dt60
    if dist > 40 and dist < 360 then
      local pull = e.isEnraged and 1.20 or 0.90
      player.x = player.x - (dx / dist) * pull * dt60
      player.y = player.y - (dy / dist) * pull * dt60
    end
    if e.actionTimer <= 0 then
      local dmg = floor((e.dmg or 246) * 0.55 + 0.5)
      bossHazards.addShockwave(world, { x = e.x, y = e.y, radius = 18, maxRadius = 330, speed = 6.5, damage = dmg, isReaperWave = true })
      local cnt = e.isEnraged and 16 or 12
      for k = 0, cnt - 1 do
        local a = k * (TAU / cnt)
        world.enemyBullets[#world.enemyBullets + 1] = {
          x = e.x + cos(a) * 80, y = e.y + sin(a) * 80, vx = cos(a) * 4.6, vy = sin(a) * 4.6,
          radius = 7, dmg = floor((e.dmg or 246) * 0.28 + 0.5), life = 120, color = "#00cec9", kind = "REAPER_SOUL_ORB", isBoss = true, bossId = 3, owner = e
        }
      end
      setAttackAnim(e, "VORTEX_HARVEST", "STRIKE", 22, 1)
      if audioMod and audioMod.play then audioMod.play("boss"); audioMod.play("tombstone_slam") end
      e.actionState = "POST_ATTACK_RECOVERY"; e.actionTimer = 22
    end
    return

  elseif st == "BOOMERANG_ACTIVE" and e.boomerangScythe then
    local bs = e.boomerangScythe
    e.actionTimer = e.actionTimer - dt60
    if (e.boomerangLaunchAnimTimer or 0) > 0 then
      e.boomerangLaunchAnimTimer = max(0, e.boomerangLaunchAnimTimer - dt60)
      if e.boomerangLaunchAnimTimer <= 0 then
        setAttackAnim(e, "SCYTHE_BOOMERANG", "UNARMED_CAST", 180, 1)
      end
    end
    if dist > 120 then
      e.x = e.x + (dx / dist) * (e.speed * 0.70) * dt60
      e.y = e.y + (dy / dist) * (e.speed * 0.70) * dt60
    end
    bs.dartAcc = (bs.dartAcc or 0) + dt60
    if bs.dartAcc >= (e.isEnraged and 24 or 32) then
      bs.dartAcc = 0
      triggerAnimPulse(e, 14)
      local aim = atan2(dy, dx)
      for s = -1, 1, 2 do
        local a = aim + s * 0.25
        world.enemyBullets[#world.enemyBullets + 1] = {
          x = e.x, y = e.y, vx = cos(a) * 4.4, vy = sin(a) * 4.4, radius = 6.5,
          dmg = floor((e.dmg or 246) * 0.22 + 0.5), life = 110, color = "#00cec9", kind = "REAPER_SOUL_ORB", isBoss = true, bossId = 3, owner = e
        }
      end
    end
    if bs.phase == "OUT" then
      bs.rot = bs.rot + 0.38 * dt60
      bs.angle = bs.rot
      local mAng = bs.moveAngle or 0
      bs.x = bs.x + cos(mAng) * 9.5 * dt60; bs.y = bs.y + sin(mAng) * 9.5 * dt60
      if sqrt((bs.x - bs.sx)^2 + (bs.y - bs.sy)^2) >= bs.maxDist then bs.phase = "GRINDING"; bs.state = "GRINDING"; bs.timer = 42 end
    elseif bs.phase == "GRINDING" then
      bs.rot = bs.rot + 0.65 * dt60; bs.angle = bs.rot; bs.timer = bs.timer - dt60
      if bs.timer <= 0 then bs.phase = "RETURNING"; bs.state = "RETURNING" end
    else
      bs.rot = bs.rot + 0.45 * dt60; bs.angle = bs.rot
      local ra = atan2(e.y - bs.y, e.x - bs.x)
      bs.x = bs.x + cos(ra) * 11.875 * dt60; bs.y = bs.y + sin(ra) * 11.875 * dt60
      if (e.x - bs.x)^2 + (e.y - bs.y)^2 <= 42 * 42 then
        e.boomerangScythe = nil; e.isUnarmed = false; e.actionState = "POST_ATTACK_RECOVERY"; e.actionTimer = 14
        setAttackAnim(e, "SCYTHE_BOOMERANG", "CATCH", 14, 1)
        if audioMod and audioMod.play then audioMod.play("vamp_scythe_draw") end
        return
      end
    end
    bs.active = true
    e.unarmedDartTimer = max(0, (e.unarmedDartTimer or 30) - dt60)
    if bs.dartAcc == 0 then e.unarmedDartTimer = 0 end
    if (player.x - bs.x)^2 + (player.y - bs.y)^2 <= (34 + (player.radius or 14))^2 then
      bossHazards.applyHazardDamage(world, player, floor((e.dmg or 246) * 0.25 + 0.5), { source = "SCYTHE_BOOMERANG", bossIFrames = 20, audioMod = audioMod, cam = cam }, combat)
    end
    if e.actionTimer <= 0 then
      e.boomerangScythe = nil; e.isUnarmed = false; e.actionState = "CHASE"; e.skillCooldown = 14
      setAttackAnim(e, "SCYTHE_BOOMERANG", "CATCH", 14, 1)
    end
    return

  elseif st == "DEATH_TOLL_ACTIVE" and e.deathToll then
    local dtObj = e.deathToll
    if dtObj.active then
      dtObj.x = e.x; dtObj.y = e.y - (e.isThronePhase and 235 or 200)
    end
    if (dtObj.chimesLeft or 0) > 0 then
      dtObj.nextChimeTimer = (dtObj.nextChimeTimer or 0) - dt60
      if dtObj.nextChimeTimer <= 0 then
        local idx = 4 - dtObj.chimesLeft
        dtObj.chimesLeft = dtObj.chimesLeft - 1
        dtObj.chimeCount = idx
        dtObj.nextChimeTimer = 63
        dtObj.rings[#dtObj.rings + 1] = {
          x = e.x, y = e.y, r = 25, radius = 25, maxR = 680, maxRadius = 680,
          safeOffset = idx * 1.1, baseGapAngle = idx * 1.1, gapCount = 3, gapHalfWidth = 0.585, hitPlayer = false
        }
        setAttackAnim(e, "DEATH_TOLL", "STRIKE", 24, idx)
        if audioMod and audioMod.play then audioMod.play("boss"); audioMod.play("altar_stone_thud"); audioMod.play("bell_toll") end
        if cam and cam.triggerShake then cam.triggerShake(10 + idx * 2) end
      end
    end
    if e.attackAnim and e.attackAnim.skill == "DEATH_TOLL" and e.attackAnim.phase == "STRIKE" and e.attackAnim.t >= 0.99 then
      setAttackAnim(e, "DEATH_TOLL", "CHANNEL", 40, dtObj.chimeCount or 1)
    end
    for i = #dtObj.rings, 1, -1 do
      local rg = dtObj.rings[i]
      local curR = (rg.radius or rg.r or 25) + 4.03 * dt60
      rg.r = curR
      if rg.radius ~= nil then rg.radius = curR end
      rg.x = e.x
      rg.y = e.y
      local rx, ry = e.x, e.y
      local maxR = rg.maxRadius or rg.maxR or 680
      local pDist = sqrt((player.x - rx)^2 + (player.y - ry)^2)
      if abs(pDist - curR) <= (player.radius or 14) + 12 and (player.bossIFrames or 0) <= 0 then
        local pa = atan2(player.y - ry, player.x - rx)
        local inGap = false
        local baseG = rg.baseGapAngle or rg.safeOffset or 0
        for g = 0, 2 do
          local ga = baseG + g * (TAU / 3)
          local diff = pa - ga
          while diff > PI do diff = diff - TAU end
          while diff < -PI do diff = diff + TAU end
          if abs(diff) <= 0.585 then inGap = true; break end
        end
        if not inGap then
          rg.hitPlayer = true
          player.judgmentSlowTimer = 150
          bossHazards.applyHazardDamage(world, player, floor((e.dmg or 246) * 0.22 + 0.5), { source = "DEATH_TOLL", attacker = e, bossIFrames = 24, audioMod = audioMod, cam = cam }, combat)
        end
      end
      if curR >= maxR then table.remove(dtObj.rings, i) end
    end
    if (dtObj.chimesLeft or 0) <= 0 and #dtObj.rings == 0 then
      setAttackAnim(e, "DEATH_TOLL", "RECOVER", 16, 3)
      e.deathToll = nil
      if e.isThronePhase then
        e.actionState = "THRONE_IDLE"
        e.skillCooldown = 28
      else
        e.actionState = "POST_ATTACK_RECOVERY"; e.actionTimer = e.isEnraged and 14 or 18
      end
    end
    return

  elseif st == "WALL_OF_RESTLESS_ACTIVE" and e.wallOfRestless then
    local wl = e.wallOfRestless
    wl.life = wl.life - dt60
    if (e.wallLaunchAnimTimer or 0) > 0 then
      e.wallLaunchAnimTimer = max(0, e.wallLaunchAnimTimer - dt60)
      if e.wallLaunchAnimTimer <= 0 then
        setAttackAnim(e, "WALL_OF_RESTLESS", "CHANNEL", 120, 1)
      end
    end
    wl.x = wl.x + cos(wl.angle) * 3.5 * dt60
    wl.y = wl.y + sin(wl.angle) * 3.5 * dt60
    local ca, sa = cos(wl.angle), sin(wl.angle)
    local pdx, pdy = player.x - wl.x, player.y - wl.y
    local fwd = pdx * ca + pdy * sa
    local lat = -pdx * sa + pdy * ca
    if abs(fwd) <= wl.thick * 0.5 + (player.radius or 14) and abs(lat) <= wl.len * 0.5 then
      if abs(lat - wl.gap1) > 45 and abs(lat - wl.gap2) > 45 then
        bossHazards.applyHazardDamage(world, player, floor((e.dmg or 246) * 0.42 + 0.5), { source = "WALL_OF_RESTLESS", attacker = e, bossIFrames = 24, audioMod = audioMod, cam = cam }, combat)
        player.x = player.x + ca * 24; player.y = player.y + sa * 24
      end
    end
    wl.shardAcc = (wl.shardAcc or 0) + dt60
    if wl.shardAcc >= (e.isPhase3 and 34 or 46) then
      wl.shardAcc = 0
      triggerAnimPulse(e, 16)
      local aim = atan2(dy, dx)
      world.enemyBullets[#world.enemyBullets + 1] = {
        x = e.x, y = e.y, vx = cos(aim) * 5.2, vy = sin(aim) * 5.2, angle = aim,
        radius = 7.5, dmg = floor((e.dmg or 246) * 0.24 + 0.5), life = 110, color = "#a29bfe", kind = "ASTRAL_SCYTHE_SHARD", isBoss = true, bossId = 3, owner = e
      }
      if audioMod and audioMod.play then audioMod.play("shoot") end
    end
    if wl.life <= 0 then
      setAttackAnim(e, "WALL_OF_RESTLESS", "RECOVER", 16, 1)
      e.wallOfRestless = nil; e.actionState = "POST_ATTACK_RECOVERY"; e.actionTimer = e.isPhase3 and 12 or 16
    end
    return

  elseif st == "PURGATORY_CHAINS_ACTIVE" then
    return

  elseif st == "WINDUP_RANGED" or st == "RANGED_ATTACK" then
    updateReaperRanged(world, e, dt60, player, combat, bossHazards, audioMod, cam)
    return

  elseif st == "BLINK_AIM" then
    e.actionTimer = (e.actionTimer or 0) - dt60
    if e.actionTimer <= 0 then
      executeSkill(world, player, e, combat, bossHazards, audioMod, cam)
    end
    return

  elseif st == "WINDUP" or st:sub(1, 7) == "WINDUP_" then
    e.actionTimer = e.actionTimer - dt60
    if e.actionTimer <= 0 then
      executeSkill(world, player, e, combat, bossHazards, audioMod, cam)
    end
    return
  end

  -- CHASE
  e.isTargetable = true
  e.isVulnerable = false
  local activeCnt = #(e.lanterns or {})
  local maxSpd = (e.isEnraged or e.isPhase3) and 3.35 or 3.15
  local curSpd = min(maxSpd, (e.speed or 2.1) * (1 + 0.04 * activeCnt)) * (((e.slowTimer or 0) > 0) and 0.82 or 1.0)
  if dist > 118 then
    e.x = e.x + (dx / dist) * curSpd * dt60
    e.y = e.y + (dy / dist) * curSpd * dt60
  end
  if abs(dx) > 2 then e.facing = (dx >= 0) and 1 or -1 end

  e.skillCooldown = (e.skillCooldown or 40) - dt60 * (1 + 0.20 * activeCnt)
  if e.skillCooldown <= 0 then
    local sk = selectNextSkill(e, dist, player)
    e.currentSkill = sk
    e.lastUsedSkill = sk
    e.aimAngle = atan2(dy, dx)
    e.facing = cos(e.aimAngle) >= 0 and 1 or -1
    local enr = e.isEnraged
    if sk == "SOUL_LANCES" or sk == "GRAVE_CROSS" or sk == "WAILING_RING" then
      beginReaperRanged(e, player, sk)
      if audioMod and audioMod.play then audioMod.play("charge") end
    elseif sk == "DOUBLE_CLEAVE" then
      executeSkill(world, player, e, combat, bossHazards, audioMod, cam)
    elseif sk == "PHANTOM_BLINK" then
      local lead = enr and 26 or 18
      local px, py = player.x + (player.vx or 0) * lead, player.y + (player.vy or 0) * lead
      local flank = atan2(e.y - py, e.x - px) + ((random() < 0.5) and 0.32 * PI or -0.32 * PI)
      local tx, ty = px + cos(flank) * 195, py + sin(flank) * 195
      e.blinkTarget = { x = tx, y = ty, angle = flank, cleaveAngle = atan2(py - ty, px - tx) }
      e.actionState = "BLINK_AIM"
      e.actionTimer = enr and 36 or 46
      setAttackAnim(e, "PHANTOM_BLINK", "WINDUP", e.actionTimer, 1)
    else
      e.actionTimer = (sk == "PHANTOM_TRIAD_SLASH") and (enr and 18 or 24) or (enr and 36 or 44)
      if sk == "SCYTHE_BOOMERANG" then e.actionState = "WINDUP_BOOMERANG"
      elseif sk == "SOUL_WELLS" then e.actionState = "WINDUP_SOUL_WELLS"
      elseif sk == "PHANTOM_TRIAD_SLASH" then e.actionState = "WINDUP_TRIAD_SLASH"
      elseif sk == "DEATH_TOLL" then e.actionState = "WINDUP_DEATH_TOLL"
      elseif sk == "VEIL_CLEAVE" then e.actionState = "WINDUP_VEIL_CLEAVE"
      elseif sk == "PURGATORY_CHAINS" then e.actionState = "WINDUP_PURGATORY_CHAINS"
      elseif sk == "WALL_OF_RESTLESS" then e.actionState = "WINDUP_WALL_OF_RESTLESS"
      else e.actionState = "WINDUP" end
      setAttackAnim(e, sk, "WINDUP", e.actionTimer, 1)
    end
  end
end

function M.draw(e, frameCount, world)
  supremeReaperRenderer.draw(e, frameCount, world)
end

function M.runDeathUnitTest(worldMod, playerMod, spawner, cam, environment, combat)
  local prevTheme = environment.getTheme()
  environment.setThemeImmediate("REAPER")
  local w = worldMod.new({ arenaTheme = "REAPER", sandboxMode = true })
  local p = { x = -120, y = 0, radius = 14, hp = 500, maxHp = 500, iFrames = 0, bossIFrames = 0, characterKey = "KNIGHT" }
  local boss = spawner.spawnBoss(w, p, 3, nil, cam, combat)
  w.currentBoss = boss
  boss.actionState = "CHASE"
  boss.isTargetable = true
  boss.soulWells = { { x = 0, y = 0, radius = 44, fuse = 20, detonated = false } }
  boss.boomerangScythe = { active = true, x = 50, y = 0 }
  w.bossProjectiles = { { owner = boss, bossId = 3, type = "SOUL_SCYTHE", x = 30, y = 0 } }
  w.enemyBullets = { { owner = boss, bossId = 3, x = 10, y = 0 } }

  local sfxLog = {}
  local mockAudio = { play = function(name) sfxLog[name] = (sfxLog[name] or 0) + 1 end }

  -- Trigger death
  boss.hp = 0
  M.update(w, p, boss, 1.0, combat, nil, mockAudio, cam)
  assert(boss.actionState == "DEATH_COLLAPSE", "Boss 3 must enter DEATH_COLLAPSE on hp=0")
  assert(boss.dead ~= true, "Boss 3 must remain not dead during DEATH_COLLAPSE")
  assert(#(boss.lanterns or {}) == 0 and #(boss.soulWells or {}) == 0 and boss.boomerangScythe == nil, "cleanupEntities must clear sub-entities")
  assert(#w.bossProjectiles == 0 and #w.enemyBullets == 0, "cleanupEntities must clear Boss 3 projectiles/bullets")
  assert(p.iFrames >= 75 and p.bossIFrames >= 75, "player must receive iFrames during DEATH_COLLAPSE")

  for _ = 1, 370 do
    if boss.dead then break end
    M.update(w, p, boss, 1.0, combat, nil, mockAudio, cam)
  end
  assert(boss.dead == true and boss.actionState == "DEAD", "Boss 3 must finish in DEAD state after 360f")
  assert(boss.deathProgress == 1.0, "Boss 3 deathProgress must end at 1.0")
  local reqSfx = { "shatter", "monolith_porcelain_crack", "tombstone_slam", "bell_toll", "death_collapse", "death_evaporate", "singularity", "forcefield" }
  for i = 1, #reqSfx do
    assert((sfxLog[reqSfx[i]] or 0) >= 1, "Missing Boss 3 death SFX beat: " .. reqSfx[i])
  end
  environment.setThemeImmediate(prevTheme)
  print("[UNIT BOSS4 FASE5 LIFECYCLE] OK death=360f sfx=8/8 cleanup=OK iFrames>=75")
  return true
end

function M.runIntroUnitTest(worldMod, playerMod, spawner, cam, environment, combat)
  local prevTheme = environment.getTheme()
  environment.setThemeImmediate("REAPER")
  local w = worldMod.new({ arenaTheme = "REAPER", sandboxMode = true })
  local p = { x = -120, y = 0, radius = 14, hp = 500, maxHp = 500, iFrames = 0, bossIFrames = 0, characterKey = "KNIGHT" }
  local boss = spawner.spawnBoss(w, p, 3, nil, cam, combat)
  w.currentBoss = boss
  local sfxLog = {}
  local mockAudio = { play = function(name) sfxLog[name] = (sfxLog[name] or 0) + 1 end }

  for _ = 1, 370 do
    if boss.actionState ~= "SPAWN_INTRO" then break end
    M.update(w, p, boss, 1.0, combat, nil, mockAudio, cam)
  end
  assert(boss.actionState == "CHASE", "Boss 3 must transition to CHASE after 360f intro")
  assert(boss.isTargetable == true, "Boss 3 must be targetable after intro")
  assert(boss.hasTriggeredTitle == true, "Boss 3 intro must trigger title banner")
  assert(boss.introBeatThroneBell == true, "Missing introBeatThroneBell")
  assert(boss.introBeatRiseStep == true, "Missing introBeatRiseStep")
  assert(boss.introBeatCollapse == true, "Missing introBeatCollapse")
  assert(boss.introBeatCollapse2 == true, "Missing introBeatCollapse2")
  assert(boss.introBeatTitle == true, "Missing introBeatTitle")
  assert(boss.introBeatLanterns == true, "Missing introBeatLanterns")
  assert(boss.introBeatFinal == true, "Missing introBeatFinal")
  for i = 1, #(boss.lanterns or {}) do
    assert(boss.lanterns[i].isTargetable == true, "Lantern " .. i .. " must be targetable after intro")
  end
  assert((sfxLog.vamp_scythe_draw or 0) >= 1, "Expected >=1 vamp_scythe_draw SFX in intro")
  assert((sfxLog.reaper_step or 0) >= 1, "Expected >=1 reaper_step SFX in intro")
  assert((sfxLog.tombstone_slam or 0) >= 1, "Expected >=1 tombstone_slam SFX in intro")
  assert((sfxLog.bell_toll or 0) >= 3, "Expected >=3 bell_toll SFX in intro")
  assert((sfxLog.monolith_porcelain_crack or 0) >= 2, "Expected >=2 monolith_porcelain_crack SFX in intro")
  assert((sfxLog.altar_stone_thud or 0) >= 1, "Expected >=1 altar_stone_thud SFX in intro")
  assert((sfxLog.shatter or 0) >= 1, "Expected >=1 shatter SFX in intro")
  assert((sfxLog.boss or 0) >= 1, "Expected >=1 boss SFX in intro")

  -- Continuidade dos destroços do Trono pós-intro (fade 0.45 -> 1.0 em ~150f)
  assert(boss.introThroneDebris and boss.introThroneDebris.active == true, "introThroneDebris must be active right after intro")
  assert(abs((boss.introThroneDebris.fade or 0) - 0.45) < 1e-4, "introThroneDebris fade must start at 0.45")
  boss.skillCooldown = 9999
  for _ = 1, 20 do
    M.update(w, p, boss, 1.0, combat, nil, mockAudio, cam)
  end
  assert(boss.introThroneDebris.active == true and (boss.introThroneDebris.fade or 0) > 0.55, "introThroneDebris must keep fading during early CHASE")
  for _ = 1, 130 do
    M.update(w, p, boss, 1.0, combat, nil, mockAudio, cam)
  end
  assert(boss.introThroneDebris.active == false and (boss.introThroneDebris.fade or 0) >= 1.0, "introThroneDebris must finish fading cleanly within ~150f")

  -- Skip intro test
  local w2 = worldMod.new({ arenaTheme = "REAPER", sandboxMode = true })
  local p2 = { x = -120, y = 0, radius = 14, hp = 500, maxHp = 500, iFrames = 0, bossIFrames = 0, characterKey = "KNIGHT" }
  local boss2 = spawner.spawnBoss(w2, p2, 3, nil, cam, combat)
  w2.currentBoss = boss2
  for _ = 1, 60 do
    M.update(w2, p2, boss2, 1.0, combat, nil, mockAudio, cam)
  end
  assert(M.skipIntro(w2, p2, boss2, mockAudio, cam) == true, "skipIntro must return true during SPAWN_INTRO")
  assert(boss2.actionState == "CHASE", "skipIntro must transition to CHASE")
  assert(boss2.isTargetable == true, "skipIntro must make boss targetable")
  assert(boss2.titleTimer == 0, "skipIntro must clear titleTimer")
  assert((boss2.skillCooldown or 0) >= 45, "skipIntro must give skillCooldown breather")
  assert((p2.iFrames or 0) >= 75 and (p2.bossIFrames or 0) >= 75, "skipIntro must grant player grace iFrames")
  assert(boss2.introThroneDebris and boss2.introThroneDebris.active == false, "skipIntro must clear introThroneDebris")
  for i = 1, #(boss2.lanterns or {}) do
    assert(boss2.lanterns[i].isTargetable == true, "Lantern " .. i .. " must be targetable after skipIntro")
  end
  assert(M.skipIntro(w2, p2, boss2, mockAudio, cam) == false, "skipIntro must return false once in CHASE")

  environment.setThemeImmediate(prevTheme)
  print("[UNIT BOSS4 INTRO LIFECYCLE] OK 360f sfx=7beats debrisFade=OK skip=OK")
  return true
end

function M.runAttacksUnitTest(worldMod, playerMod, spawner, cam, environment, combat, bossHazards)
  local prevTheme = environment.getTheme()
  environment.setThemeImmediate("REAPER")
  local mockAudio = { play = function() end }

  -- 1. SCYTHE_BOOMERANG: trajetória real OUT (>= maxDist-12) -> GRINDING -> RETURNING -> CATCH
  do
    local w = worldMod.new({ arenaTheme = "REAPER", sandboxMode = true })
    local p = { x = 320, y = 0, radius = 14, hp = 500, maxHp = 500, iFrames = 9999, bossIFrames = 9999, characterKey = "KNIGHT" }
    local b = spawner.spawnBoss(w, p, 3, nil, cam, combat)
    w.currentBoss = b
    b.x, b.y = 0, 0; b.actionState = "CHASE"; b.isTargetable = true; b.isEnraged = true; b.hasEnraged = true; b.cinematicCompletedPhase = 2
    b.currentSkill = "SCYTHE_BOOMERANG"; b.aimAngle = 0
    executeSkill(w, p, b, combat, bossHazards, mockAudio, cam)
    assert(b.boomerangScythe ~= nil and b.boomerangScythe.moveAngle == 0, "Boomerang must preserve moveAngle")
    local maxReached = 0
    local sawGrind, sawReturn, caught = false, false, false
    for _ = 1, 200 do
      if not b.boomerangScythe then
        caught = true
        break
      end
      local d = sqrt((b.boomerangScythe.x - b.boomerangScythe.sx)^2 + (b.boomerangScythe.y - b.boomerangScythe.sy)^2)
      if d > maxReached then maxReached = d end
      if b.boomerangScythe.phase == "GRINDING" then sawGrind = true end
      if b.boomerangScythe.phase == "RETURNING" then sawReturn = true end
      M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
    end
    assert(maxReached >= 320, "Boomerang did not travel far enough (bug regression!): " .. tostring(maxReached))
    assert(sawGrind and sawReturn and caught, "Boomerang did not complete GRINDING -> RETURNING -> CATCH")
    assert(b.isUnarmed == false and b.attackAnim.phase == "CATCH", "Boomerang catch did not reset armed state/anim")
  end

  -- 2. DOUBLE_CLEAVE sincronizado + cancelamento seguro em RECOVERY
  do
    local w = worldMod.new({ arenaTheme = "REAPER", sandboxMode = true })
    local p = { x = 140, y = 0, radius = 14, hp = 500, maxHp = 500, iFrames = 9999, bossIFrames = 9999, characterKey = "KNIGHT" }
    local b = spawner.spawnBoss(w, p, 3, nil, cam, combat)
    w.currentBoss = b
    b.x, b.y = 0, 0; b.actionState = "CHASE"; b.isTargetable = true; b.cinematicCompletedPhase = 3
    b.currentSkill = "DOUBLE_CLEAVE"; b.aimAngle = 0
    executeSkill(w, p, b, combat, bossHazards, mockAudio, cam)
    assert(b.actionState == "DOUBLE_CLEAVE_ACTIVE" and b.cleaveStep == 1, "DOUBLE_CLEAVE must enter DOUBLE_CLEAVE_ACTIVE step 1")
    local sawHit1Strike, sawHit2Windup, sawHit2Strike = false, false, false
    for _ = 1, 140 do
      M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
      local a = b.attackAnim
      if a.skill == "DOUBLE_CLEAVE" and a.step == 1 and a.phase == "STRIKE" then sawHit1Strike = true end
      if a.skill == "DOUBLE_CLEAVE" and a.step == 2 and a.phase == "WINDUP" then sawHit2Windup = true end
      if a.skill == "DOUBLE_CLEAVE" and a.step == 2 and a.phase == "STRIKE" then sawHit2Strike = true end
      if b.actionState == "CHASE" then break end
    end
    assert(sawHit1Strike and sawHit2Windup and sawHit2Strike, "DOUBLE_CLEAVE did not play synchronized Hit1/Hit2 states")
    assert(#(b.delayedActions or {}) == 0, "DOUBLE_CLEAVE must not use orphan delayedActions")

    -- Interrupção no meio do combo por quebra de lanternas
    b.currentSkill = "DOUBLE_CLEAVE"; b.aimAngle = 0
    executeSkill(w, p, b, combat, bossHazards, mockAudio, cam)
    for i = 1, #(b.lanterns or {}) do b.lanterns[i].hp = 0; b.lanterns[i].dead = true end
    M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
    assert(b.actionState == "RECOVERY" and b.attackAnim.active == false, "Lantern break must cancel DOUBLE_CLEAVE cleanly")
    local leftover = 0
    for i = 1, #(w.bossTelegraphs or {}) do
      if w.bossTelegraphs[i].boss == b and w.bossTelegraphs[i].type == "SCYTHE_CLEAVE" then leftover = leftover + 1 end
    end
    assert(leftover == 0, "Lantern break must cancel pending SCYTHE_CLEAVE telegraphs")
  end

  -- 3. PHANTOM_BLINK & PHANTOM_TRIAD_SLASH sincronizados + PURGATORY_CHAINS Parricídio
  do
    local w = worldMod.new({ arenaTheme = "REAPER", sandboxMode = true })
    local p = { x = 220, y = 0, radius = 14, hp = 500, maxHp = 500, iFrames = 9999, bossIFrames = 9999, characterKey = "KNIGHT" }
    local b = spawner.spawnBoss(w, p, 3, nil, cam, combat)
    w.currentBoss = b
    b.x, b.y = 0, 0; b.actionState = "CHASE"; b.isTargetable = true; b.isEnraged = true; b.hasEnraged = true; b.cinematicCompletedPhase = 2

    b.currentSkill = "PHANTOM_BLINK"; b.aimAngle = 0
    executeSkill(w, p, b, combat, bossHazards, mockAudio, cam)
    assert(b.actionState == "BLINK_STRIKE_ACTIVE", "PHANTOM_BLINK must enter BLINK_STRIKE_ACTIVE")
    for _ = 1, 70 do
      M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
      if b.actionState == "CHASE" then break end
    end

    b.currentSkill = "PHANTOM_TRIAD_SLASH"; b.aimAngle = 0
    executeSkill(w, p, b, combat, bossHazards, mockAudio, cam)
    assert(b.actionState == "TRIAD_SLASH_ACTIVE" and #b.triadClones == 2, "PHANTOM_TRIAD_SLASH must spawn 2 clones & enter TRIAD_SLASH_ACTIVE")
    assert(b.triadClones[1].telegraphed == true, "Triad clones must spawn telegraphs in sync")
    local sawTriadStrike = false
    for _ = 1, 70 do
      M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
      if b.attackAnim.skill == "PHANTOM_TRIAD_SLASH" and b.attackAnim.phase == "STRIKE" then sawTriadStrike = true end
      if b.actionState == "CHASE" then break end
    end
    assert(sawTriadStrike, "PHANTOM_TRIAD_SLASH must play STRIKE")

    b.currentSkill = "PURGATORY_CHAINS"; b.aimAngle = 0
    executeSkill(w, p, b, combat, bossHazards, mockAudio, cam)
    assert(b.purgatoryChains ~= nil, "PURGATORY_CHAINS must initialize cage")
    -- Posiciona âncora ao alcance do cleave interno e valida Parricídio sincronizado
    b.purgatoryChains.shatteredLinkIndex = 2
    b.purgatoryChains.anchors[1].x = b.x + 100
    b.purgatoryChains.anchors[1].y = b.y
    b.purgatoryChains.cleaveCd = 0
    p.iFrames = 0; p.x = b.x + 80; p.y = b.y
    local sawParricide = false
    for _ = 1, 60 do
      M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
      if b.actionState == "RECOVERY" and b.isVulnerable then sawParricide = true; break end
    end
    assert(sawParricide, "PURGATORY_CHAINS cleave must trigger Parricide stun when anchor is in range")
  end

  environment.setThemeImmediate(prevTheme)
  print("[UNIT BOSS4 ATTACKS LIFECYCLE] OK boomerang=OUT/GRIND/RET/CATCH double_cleave=SYNC/CANCEL blink/triad/parricide=OK")
  return true
end

function M.runPhase3ThroneUnitTest(worldMod, playerMod, spawner, cam, environment, combat, bossHazards)
  local prevTheme = environment.getTheme()
  environment.setThemeImmediate("REAPER")
  local mockAudio = { play = function() end }

  -- 1. Limiares 0.60 (P2) e 0.30 (P3)
  local w = worldMod.new({ arenaTheme = "REAPER", sandboxMode = true })
  local p = { x = 200, y = 0, radius = 14, hp = 500, maxHp = 500, iFrames = 9999, bossIFrames = 9999, dashDuration = 0, characterKey = "KNIGHT" }
  local b = spawner.spawnBoss(w, p, 3, nil, cam, combat)
  w.currentBoss = b
  b.x, b.y = 0, 0
  b.actionState = "CHASE"
  b.isTargetable = true
  b.cinematicCompletedPhase = 3
  b.skillCooldown = 9999

  b.hp = floor(b.maxHp * 0.62)
  M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
  assert(not b.hasEnraged and not b.isEnraged, "Boss 3 must stay P1 above 60% HP")

  b.hp = floor(b.maxHp * 0.59)
  M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
  assert(b.hasEnraged == true and b.isEnraged == true and not b.isPhase3, "Boss 3 must enter P2 below 60% HP")

  b.hp = floor(b.maxHp * 0.32)
  b.skillCooldown = 9999
  M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
  assert(not b.isPhase3 and not b.isThronePhase, "Boss 3 must stay P2 above 30% HP")

  b.hp = floor(b.maxHp * 0.29)
  M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
  assert(b.isPhase3 == true and b.isThronePhase == true and b.throneState == "SEATED", "Boss 3 must enter P3 seated throne below 30% HP")
  assert(b.actionState == "THRONE_IDLE" and b.facing == 1 and b.knockbackMult == 0, "Seated throne must lock THRONE_IDLE, facing=1, knockbackMult=0")

  -- 2. prepareThroneTransition: absorve lanternas sem RECOVERY + clamp radial + facing=1
  do
    local w2 = worldMod.new({ arenaTheme = "REAPER", sandboxMode = true })
    w2.arenaBounds = { type = "circle", cx = 0, cy = 0, radius = 900 }
    local p2 = { x = 220, y = 0, radius = 14, hp = 500, maxHp = 500, iFrames = 9999, bossIFrames = 9999, characterKey = "KNIGHT" }
    local b2 = spawner.spawnBoss(w2, p2, 3, nil, cam, combat)
    w2.currentBoss = b2
    b2.x = 1200; b2.y = 0; b2.facing = -1; b2.actionState = "CHASE"
    M.prepareThroneTransition(w2, b2, p2, combat)
    assert(b2.throneState == "REASSEMBLING", "prepareThroneTransition must set throneState=REASSEMBLING")
    assert(b2.facing == 1 and b2.knockbackMult == 0, "prepareThroneTransition must lock facing=1 and knockbackMult=0")
    assert(#(b2.lanterns or {}) == 0, "prepareThroneTransition must absorb lanterns")
    assert(b2.actionState ~= "RECOVERY" and b2.isVulnerable == false, "prepareThroneTransition must not trigger RECOVERY")
    local radDist = sqrt((b2.throneX or 0)^2 + (b2.throneY or 0)^2)
    assert(radDist <= (900 - 260 + 1), "throneX/Y must clamp to radius - 260, got " .. tostring(radDist))

    -- 3. applyThroneCinematicPose 0 -> 1 sem erro e travado em throneX/Y
    for i = 0, 20 do
      local pr = i / 20
      M.applyThroneCinematicPose(w2, b2, pr, pr, i, mockAudio, cam, combat)
    end
    assert(b2.hasDualScythes == true, "applyThroneCinematicPose must enable dual scythes")
    assert(b2.throneSitBlend == 1.0, "applyThroneCinematicPose must finish with throneSitBlend=1.0")
    assert(abs(b2.x - b2.throneX) < 1e-4 and abs(b2.y - b2.throneY) < 1e-4, "applyThroneCinematicPose must seat boss at throneX/Y")
    assert(b2.facing == 1, "applyThroneCinematicPose must lock facing=1")
  end

  -- 4. Curva de puxão gravitacional elástico (4 faixas, dash 0.35x, ZERO dano passivo)
  b.throneX = 0; b.throneY = 0; b.x = 0; b.y = 0
  b.actionState = "THRONE_IDLE"; b.skillCooldown = 9999
  p.hp = 500; p.maxHp = 500; p.iFrames = 0; p.bossIFrames = 0; p.dashDuration = 0

  p.x = 110; p.y = 0
  M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
  assert(abs(p.x - 110) < 1e-5 and p.hp == 500, "Dead-zone (<=130px) must exert zero pull and zero damage")

  p.x = 200; p.y = 0; b.skillCooldown = 9999
  M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
  local pull200 = 200 - p.x
  assert(pull200 > 0.60 and pull200 < 1.20 and p.hp == 500, "Moderate pull at 200px out of range: " .. tostring(pull200))

  p.x = 380; p.y = 0; b.skillCooldown = 9999
  M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
  local pull380 = 380 - p.x
  assert(pull380 >= 3.2 and p.hp == 500, "Strong pull at 380px must be >=3.2 px/f, got " .. tostring(pull380))

  p.x = 380; p.y = 0; p.dashDuration = 12; b.skillCooldown = 9999
  M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
  local pullDash = 380 - p.x
  assert(abs(pullDash - pull380 * 0.35) < 0.05 and p.hp == 500, "Dash pull must be 0.35x, got " .. tostring(pullDash))
  p.dashDuration = 0

  p.x = 420; p.y = 0
  for _ = 1, 60 do
    b.skillCooldown = 9999
    M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
  end
  assert(p.hp == 500, "Gravity pull must deal zero passive damage")
  assert(p.x >= 130 - 1e-4, "Gravity pull must never drag player past 130px dead-zone, got " .. tostring(p.x))

  -- 5. Execução e retorno a THRONE_IDLE das 5 skills de Trono
  for i = 1, #THRONE_SKILLS do
    local sk = THRONE_SKILLS[i]
    b.actionState = "THRONE_IDLE"; b.skillCooldown = 9999
    b.x = 0; b.y = 0; b.throneX = 0; b.throneY = 0
    p.x = 240; p.y = 0; p.iFrames = 9999; p.bossIFrames = 9999
    executeThroneSkill(w, p, b, sk, 0, combat, bossHazards, mockAudio, cam)
    assert(b.actionState ~= "THRONE_IDLE", sk .. " must leave THRONE_IDLE")
    if sk == "THRONE_ORBIT_SCYTHES" then
      assert(b.throneOrbitScythes and b.throneOrbitScythes.active == true, "THRONE_ORBIT_SCYTHES must activate orbit scythes")
    end
    for _ = 1, 480 do
      M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
      if b.actionState == "THRONE_IDLE" then break end
    end
    assert(b.actionState == "THRONE_IDLE", sk .. " must return to THRONE_IDLE, got " .. tostring(b.actionState))
    assert(b.facing == 1, sk .. " must keep facing=1")
    assert(#(b.delayedActions or {}) == 0, sk .. " must not leave orphan delayedActions")
    if sk == "THRONE_ORBIT_SCYTHES" then
      assert(b.throneOrbitScythes.active == false, "THRONE_ORBIT_SCYTHES must deactivate orbit scythes on finish")
    end
  end

  -- 6. diedOnThrone == true e limpeza de throneOrbitScythes no DEATH_COLLAPSE
  b.actionState = "THRONE_IDLE"; b.skillCooldown = 9999
  executeThroneSkill(w, p, b, "THRONE_ORBIT_SCYTHES", 0, combat, bossHazards, mockAudio, cam)
  assert(b.throneOrbitScythes and b.throneOrbitScythes.active == true, "Expected orbit scythes active before death")
  b.hp = 0
  M.update(w, p, b, 1.0, combat, bossHazards, mockAudio, cam)
  assert(b.actionState == "DEATH_COLLAPSE", "Boss 3 must enter DEATH_COLLAPSE on hp=0")
  assert(b.diedOnThrone == true, "Boss 3 defeated while seated must set diedOnThrone=true")
  assert(b.facing == 1, "Enthroned death must lock facing=1")
  assert(b.throneOrbitScythes.active == false, "DEATH_COLLAPSE must deactivate throneOrbitScythes")

  environment.setThemeImmediate(prevTheme)
  print("[UNIT BOSS4 P3 THRONE LIFECYCLE] OK thresholds=0.60/0.30 clamp=OK pull=4bands/0dmg skills=5/5 death=OK")
  return true
end

return M
