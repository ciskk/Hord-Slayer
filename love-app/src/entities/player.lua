-- Player Entity: Hero stats from characters.json, dt60 kinetic movement, 5 ULTs + VFX hooks,
-- RPG progression (level, xp, weapons, passives, evolutions) and Sandbox compatibility.
local json = require("src.core.json")
local ignisUlt = require("src.render.ignisUlt")
local kaelUlt = require("src.render.kaelUlt")
local kragdorUlt = require("src.render.kragdorUlt")
local groundCracks = require("src.render.groundCracks")
local arenaObstacles = require("src.world.arenaObstacles")

local math_sin = math.sin
local math_cos = math.cos
local math_atan2 = math.atan2
local math_sqrt = math.sqrt
local math_abs = math.abs
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_pi = math.pi
local math_random = math.random
local TAU = math_pi * 2

local M = {}

M.HERO_KEYS = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }

local charactersData = nil
local upgradesData = nil

local function loadCharacters()
  if not charactersData then
    local raw = assert(love.filesystem.read("assets/data/characters.json"))
    charactersData = json.decode(raw)
  end
  return charactersData
end

local function loadUpgrades()
  if not upgradesData then
    local raw = assert(love.filesystem.read("assets/data/upgrades.json"))
    upgradesData = json.decode(raw)
  end
  return upgradesData
end

local selectedHeroKey = "KNIGHT"
local sandboxZeroCd = false

local player = {
  x = 0,
  y = 0,
  radius = 14,
  facing = 1,
  speed = 3.2,
  baseSpeed = 3.2,
  hp = 120,
  maxHp = 120,
  hpRegen = 0,
  regenTimer = 0,
  armor = 0,
  phoenixRevives = 0,
  goldMultiplier = 1.0,
  rerolls = 0,
  damage = 25,
  baseDamage = 25,
  damageMetaMult = 1.0,
  damagePercentBonus = 0,
  level = 1,
  xp = 0,
  nextXp = 20,
  cooldownReduction = 0,
  critChance = 0.10,
  critMult = 1.5,
  nonCritDamageMult = 1.0,
  magnet = 65,
  characterKey = "KNIGHT",
  selectedHeroKey = "KNIGHT",
  weapons = {},
  passives = {},
  iFrames = 0,
  bossIFrames = 0,
  iFramesDurationMult = 1.0,
  damageTakenMultiplier = 1.0,
  healingMultiplier = 1.0,
  knockbackReceived = 1.0,
  knockbackDealt = 1.0,
  dashDuration = 0,
  dashVx = 0,
  dashVy = 0,
  rolandTrailDistance = 0,
  rolandImpactCooldown = 0,
  knightShieldBashTimer = 0,
  skillCd = 0,
  skillMaxCd = 420,
  ultCooldownCount = 0,
  pushVx = 0,
  pushVy = 0,
  ignisDashDuration = 0,
  ignisFireTrailTimer = 0,
  ignisDashVx = 0,
  ignisDashVy = 0,
  ignisBeamTimer = 0,
  ignisBeamMax = 144,
  ignisBeamAngle = 0,
  ignisBeamTickTimer = 0,
  ignisBeamTrailTimer = 0,
  ignisBeamScorchActive = false,
  axeCount = 0,
  axeSpinSpeed = 0.085,
  axeAngle = 0,
  axeRadius = 56,
  axeDamageMult = 1.0,
  axeSpeedCount = 0,
  axeRadiusCount = 0,
  axeHitCount = 0,
  axeBossHealCd = 0,
  axeDrawTimer = 0,
  axeDrawMax = 58,
  axeDrawSfxPlayed = false,
  evolvedAxe = false,
  auraLvl = 0,
  auraTimer = 0,
  auraTickFlash = 0,
  evolvedAura = false,
  orbitals = 0,
  orbitalAngle = 0,
  orbitalRadius = 72,
  orbitalDamageMult = 1.0,
  evolvedOrbitals = false,
  potionThrowTimer = 0,
  potionThrowMax = 24,
  isThrowingPotion = false,
  evolvedPotion = false,
  evolvedSword = false,
  evolvedStaff = false,
  evolvedHammer = false,
  hasWingsPassive = false,
  hasPowerPassive = false,
  hasArmorPassive = false,
  staffPierceBonus = 0,
  slowChance = 0,
  slowDurationBonus = 0,
  frostCardCount = 0,
  damageCardCount = 0,
  armorCardCount = 0,
  wingsCardCount = 0,
  critCardCount = 0,
  hasteCardCount = 0,
  magnetCardCount = 0,
  projectiles = 1,
  destinyPacts = {},
  staffCastTimer = 0,
  hammerAttackTimer = 0,
  hammerAttackMax = 32,
  swordAttackTimer = 0,
  swordAttackMax = 22,
  swordComboHand = 0,
  alchemistSkillTimer = 0,
  alchemistBuffTimer = 0,
  alchemistPuddleBuffTimer = 0,
  alchemistSkillDisoriented = false,
  kaelCritBuffTimer = 0,
  kaelConfusePending = false,
  kragdorRoarPending = false,
  ignisDashEndBlastPending = false,
  ignisDashEndBlastNow = false,
  ignisDashSeq = 0,
  ignisPhoenixPushPending = false,
  ignisBeamFireSfxPending = false,
  tempShield = 0,
  tempShieldTimer = 0,
  isMoving = false,
  walkCycle = 0,
  tFrame = 0,
  vx = 0,
  vy = 0,
  lastStepX = 0,
  lastStepY = 0,
  berserkTimer = 0,
  thermalSpeedBuffTimer = 0,
  roarOriginX = 0,
  roarOriginY = 0,
  invisTimer = 0,
  isPhasing = false,
  evolvedAll = false
}

M.player = player

function M.getCharacters()
  return loadCharacters()
end

function M.getCharacter(heroKey)
  local chars = loadCharacters()
  return chars[heroKey] or chars.KNIGHT
end

function M.getSelectedHeroKey()
  return selectedHeroKey
end

function M.setZeroCd(flag)
  sandboxZeroCd = not not flag
  if sandboxZeroCd then player.skillCd = 0 end
end

function M.isZeroCd()
  return sandboxZeroCd
end

local function findWeapon(p, wtype)
  if not p.weapons then return nil end
  for i = 1, #p.weapons do
    if p.weapons[i].type == wtype then return p.weapons[i] end
  end
  return nil
end

M.findWeapon = findWeapon

local function reducedCooldown(cur, factor, minFloor)
  return math_min(cur, math_max(minFloor, math_floor(cur * factor)))
end

local function hasteImprovesCooldown(p)
  if (p.cooldownReduction or 0) >= 0.55 then return false end
  for i = 1, #(p.weapons or {}) do
    local w = p.weapons[i]
    if reducedCooldown(w.cooldown or 30, 0.95, 10) < (w.cooldown or 30) then
      return true
    end
  end
  return false
end

M.reducedCooldown = reducedCooldown
M.hasteImprovesCooldown = hasteImprovesCooldown

function M.potionRadius(weapon, evolved)
  return 42 * (1 + ((weapon and weapon.potencyCount) or 0) * 0.05) * (evolved and 1.45 or 1.0)
end

function M.swordFlightSpeed(weapon, evolved)
  return (evolved and 12.0 or 9.2) * ((weapon and weapon.flightSpeedBonus) or 1.0)
end

function M.getNextLevelXp(level)
  return math_max(1, math_floor(12 + ((level or 1) * 7) + math_floor((level or 1) ^ 1.6) + 0.5))
end

function M.effectiveDamage(p)
  p = p or player
  return math_floor((p.baseDamage or 25) * (p.damageMetaMult or 1.0) * (1 + (p.damagePercentBonus or 0)) + 0.5)
end

function M.checkEvolutions(p)
  p = p or player
  local triggered = {}
  local wHammer = findWeapon(p, "HAMMER")
  if wHammer and (wHammer.count or 1) >= 3 and p.hasArmorPassive and not p.evolvedHammer then
    p.evolvedHammer = true
    triggered[#triggered + 1] = "EVOLVED_HAMMER"
  end
  local wSword = findWeapon(p, "SWORD")
  if wSword and (wSword.count or 1) >= 4 and p.hasWingsPassive and not p.evolvedSword then
    p.evolvedSword = true
    triggered[#triggered + 1] = "EVOLVED_SWORD"
  end
  local wStaff = findWeapon(p, "STAFF")
  if wStaff and (wStaff.count or 1) >= 3 and p.hasPowerPassive and not p.evolvedStaff then
    p.evolvedStaff = true
    triggered[#triggered + 1] = "EVOLVED_STAFF"
  end
  local wPotion = findWeapon(p, "POTION")
  if wPotion and (wPotion.count or 1) >= 3 and (p.slowChance or 0) >= 0.15 and not p.evolvedPotion then
    p.evolvedPotion = true
    triggered[#triggered + 1] = "EVOLVED_POTION"
  end
  if (p.axeCount or 0) >= 3 and p.hasPowerPassive and not p.evolvedAxe then
    p.evolvedAxe = true
    triggered[#triggered + 1] = "EVOLVED_AXE"
  end
  if (p.auraLvl or 0) >= 5 and p.hasArmorPassive and not p.evolvedAura then
    p.evolvedAura = true
    triggered[#triggered + 1] = "EVOLVED_AURA"
  end
  if (p.orbitals or 0) >= 3 and p.hasWingsPassive and not p.evolvedOrbitals then
    p.evolvedOrbitals = true
    triggered[#triggered + 1] = "EVOLVED_ORBITALS"
  end
  return triggered
end

function M.getReadyEvolutions(p)
  p = p or player
  local ready = {}
  local wHammer = findWeapon(p, "HAMMER")
  if wHammer and (wHammer.count or 1) >= 3 and p.hasArmorPassive and not p.evolvedHammer then
    ready[#ready + 1] = "evolved_hammer"
  end
  local wSword = findWeapon(p, "SWORD")
  if wSword and (wSword.count or 1) >= 4 and p.hasWingsPassive and not p.evolvedSword then
    ready[#ready + 1] = "evolved_sword"
  end
  local wStaff = findWeapon(p, "STAFF")
  if wStaff and (wStaff.count or 1) >= 3 and p.hasPowerPassive and not p.evolvedStaff then
    ready[#ready + 1] = "evolved_staff"
  end
  local wPotion = findWeapon(p, "POTION")
  if wPotion and (wPotion.count or 1) >= 3 and (p.slowChance or 0) >= 0.15 and not p.evolvedPotion then
    ready[#ready + 1] = "evolved_potion"
  end
  if (p.axeCount or 0) >= 3 and p.hasPowerPassive and not p.evolvedAxe then
    ready[#ready + 1] = "evolved_axe"
  end
  if (p.auraLvl or 0) >= 5 and p.hasArmorPassive and not p.evolvedAura then
    ready[#ready + 1] = "evolved_aura"
  end
  if (p.orbitals or 0) >= 3 and p.hasWingsPassive and not p.evolvedOrbitals then
    ready[#ready + 1] = "evolved_orbitals"
  end
  return ready
end

function M.applyEvolutionById(evoId, p)
  p = p or player
  if evoId == "evolved_hammer" then
    p.evolvedHammer = true
    local w = findWeapon(p, "HAMMER")
    if w then w.count = 4 end
  elseif evoId == "evolved_sword" then
    p.evolvedSword = true
  elseif evoId == "evolved_staff" then
    p.evolvedStaff = true
    local w = findWeapon(p, "STAFF")
    if w then w.count = 4 end
  elseif evoId == "evolved_potion" then
    p.evolvedPotion = true
    local w = findWeapon(p, "POTION")
    if w then w.count = 5; p.projectiles = 5 end
  elseif evoId == "evolved_axe" then
    p.evolvedAxe = true
    p.axeCount = 4
    p.axeSpinSpeed = (p.axeSpinSpeed or 0.085) + 0.01
  elseif evoId == "evolved_aura" then
    p.evolvedAura = true
  elseif evoId == "evolved_orbitals" then
    p.evolvedOrbitals = true
  end
  return evoId
end

function M.isSynergyIngredient(upgradeId, p)
  p = p or player
  if upgradeId == "armor" then
    local wH = findWeapon(p, "HAMMER")
    if (wH and not p.evolvedHammer) or ((p.auraLvl or 0) > 0 and not p.evolvedAura) then return true end
  elseif upgradeId == "wings" then
    local wS = findWeapon(p, "SWORD")
    if (wS and not p.evolvedSword) or ((p.orbitals or 0) > 0 and not p.evolvedOrbitals) then return true end
  elseif upgradeId == "dmg" then
    local wSt = findWeapon(p, "STAFF")
    if (wSt and not p.evolvedStaff) or ((p.axeCount or 0) > 0 and not p.evolvedAxe) then return true end
  elseif upgradeId == "frost_passive" then
    local wP = findWeapon(p, "POTION")
    if wP and not p.evolvedPotion then return true end
  elseif upgradeId == "hammer_crush" then return p.hasArmorPassive and not p.evolvedHammer
  elseif upgradeId == "sword_extra" then return p.hasWingsPassive and not p.evolvedSword
  elseif upgradeId == "staff_projectiles" then return p.hasPowerPassive and not p.evolvedStaff
  elseif upgradeId == "potion_volley" then return (p.slowChance or 0) >= 0.15 and not p.evolvedPotion
  elseif upgradeId == "axe_extra" then return p.hasPowerPassive and not p.evolvedAxe
  elseif upgradeId == "aura" then return p.hasArmorPassive and not p.evolvedAura
  elseif upgradeId == "orbitals" then return p.hasWingsPassive and not p.evolvedOrbitals
  end
  return false
end

function M.getSynergyTargets(upgradeId, p)
  p = p or player
  local targets = {}
  local function pushTarget(evoId, weaponId, passiveId, willBeReady)
    targets[#targets + 1] = {
      evoId = evoId,
      weaponId = weaponId,
      passiveId = passiveId,
      willBeReady = willBeReady == true,
    }
  end
  if upgradeId == "armor" then
    local wH = findWeapon(p, "HAMMER")
    if wH and not p.evolvedHammer then
      pushTarget("evolved_hammer", "HAMMER", "armor", (wH.count or 1) >= 3)
    end
    if (p.auraLvl or 0) > 0 and not p.evolvedAura then
      pushTarget("evolved_aura", "AURA", "armor", (p.auraLvl or 0) >= 5)
    end
  elseif upgradeId == "wings" then
    local wS = findWeapon(p, "SWORD")
    if wS and not p.evolvedSword then
      pushTarget("evolved_sword", "SWORD", "wings", (wS.count or 1) >= 4)
    end
    if (p.orbitals or 0) > 0 and not p.evolvedOrbitals then
      pushTarget("evolved_orbitals", "ORBITALS", "wings", (p.orbitals or 0) >= 3)
    end
  elseif upgradeId == "dmg" then
    local wSt = findWeapon(p, "STAFF")
    if wSt and not p.evolvedStaff then
      pushTarget("evolved_staff", "STAFF", "dmg", (wSt.count or 1) >= 3)
    end
    if (p.axeCount or 0) > 0 and not p.evolvedAxe then
      pushTarget("evolved_axe", "AXE", "dmg", (p.axeCount or 0) >= 3)
    end
  elseif upgradeId == "frost_passive" then
    local wP = findWeapon(p, "POTION")
    if wP and not p.evolvedPotion then
      pushTarget("evolved_potion", "POTION", "frost_passive", (wP.count or 1) >= 3 and ((p.slowChance or 0) + 0.06) >= 0.15)
    end
  elseif upgradeId == "hammer_crush" then
    if p.hasArmorPassive and not p.evolvedHammer then
      local wH = findWeapon(p, "HAMMER")
      pushTarget("evolved_hammer", "HAMMER", "armor", ((wH and wH.count or 1) + 1) >= 3)
    end
  elseif upgradeId == "sword_extra" then
    if p.hasWingsPassive and not p.evolvedSword then
      local wS = findWeapon(p, "SWORD")
      pushTarget("evolved_sword", "SWORD", "wings", ((wS and wS.count or 1) + 1) >= 4)
    end
  elseif upgradeId == "staff_projectiles" then
    if p.hasPowerPassive and not p.evolvedStaff then
      local wSt = findWeapon(p, "STAFF")
      pushTarget("evolved_staff", "STAFF", "dmg", ((wSt and wSt.count or 1) + 1) >= 3)
    end
  elseif upgradeId == "potion_volley" then
    if (p.slowChance or 0) >= 0.15 and not p.evolvedPotion then
      local wP = findWeapon(p, "POTION")
      pushTarget("evolved_potion", "POTION", "frost_passive", ((wP and wP.count or 1) + 1) >= 3)
    end
  elseif upgradeId == "axe_extra" then
    if p.hasPowerPassive and not p.evolvedAxe then
      pushTarget("evolved_axe", "AXE", "dmg", ((p.axeCount or 0) + 1) >= 3)
    end
  elseif upgradeId == "aura" then
    if p.hasArmorPassive and not p.evolvedAura then
      pushTarget("evolved_aura", "AURA", "armor", ((p.auraLvl or 0) + 1) >= 5)
    end
  elseif upgradeId == "orbitals" then
    if p.hasWingsPassive and not p.evolvedOrbitals then
      pushTarget("evolved_orbitals", "ORBITALS", "wings", ((p.orbitals or 0) + 1) >= 3)
    end
  end
  return targets
end

function M.isInUninterruptibleState(p)
  p = p or player
  local beamOpening = (p.ignisBeamTimer or 0) > (ignisUlt.CFG.totalDuration - ignisUlt.CFG.ignitionFrames)
  return (p.dashDuration or 0) > 0 or beamOpening or (p.invisTimer or 0) > 0
end

function M.getPauseEquipment(p)
  p = p or player
  local weapons = {}
  local added = {}
  local evoMap = {
    HAMMER = p.evolvedHammer,
    SWORD = p.evolvedSword,
    STAFF = p.evolvedStaff,
    POTION = p.evolvedPotion,
    AXE = p.evolvedAxe,
    AURA = p.evolvedAura,
    ORBITALS = p.evolvedOrbitals
  }
  local maxMap = { HAMMER = 4, SWORD = 5, STAFF = 5, POTION = 4, AXE = 3, AURA = 5, ORBITALS = 3 }
  for _, w in ipairs(p.weapons or {}) do
    weapons[#weapons + 1] = {
      type = w.type,
      level = w.count or 1,
      maxLevel = maxMap[w.type] or 5,
      evolved = not not evoMap[w.type]
    }
    added[w.type] = true
  end
  if (p.axeCount or 0) > 0 and not added.AXE then
    weapons[#weapons + 1] = { type = "AXE", level = p.axeCount, maxLevel = 3, evolved = not not p.evolvedAxe }
    added.AXE = true
  end
  if (p.auraLvl or 0) > 0 and not added.AURA then
    weapons[#weapons + 1] = { type = "AURA", level = p.auraLvl, maxLevel = 5, evolved = not not p.evolvedAura }
    added.AURA = true
  end
  if (p.orbitals or 0) > 0 and not added.ORBITALS then
    weapons[#weapons + 1] = { type = "ORBITALS", level = p.orbitals, maxLevel = 3, evolved = not not p.evolvedOrbitals }
    added.ORBITALS = true
  end

  local passives = {}
  local function pushPassive(id, count, detail)
    if (count or 0) > 0 then
      passives[#passives + 1] = { id = id, count = count, detail = detail }
    end
  end
  pushPassive("dmg", p.damageCardCount or 0, "+" .. tostring((p.damageCardCount or 0) * 5) .. "%")
  pushPassive("armor", p.armorCardCount or 0, "+" .. tostring((p.armorCardCount or 0) * 30) .. " HP")
  pushPassive("wings", p.wingsCardCount or 0, "+" .. string.format("%.2f", (p.wingsCardCount or 0) * 0.18))
  pushPassive("frost_passive", p.frostCardCount or 0, tostring(math_floor((p.slowChance or 0) * 100 + 0.5)) .. "%")
  pushPassive("crit", p.critCardCount or 0, tostring(math_floor((p.critChance or 0) * 100 + 0.5)) .. "%")
  pushPassive("haste", p.hasteCardCount or 0, "-" .. tostring(math_floor((p.cooldownReduction or 0) * 100 + 0.5)) .. "%")
  pushPassive("ult_cooldown", p.ultCooldownCount or 0, string.format("%.1fs", (p.skillMaxCd or 420) / 60))
  pushPassive("magnet", p.magnetCardCount or 0, tostring(math_floor(p.magnet or 85)) .. "px")

  local wH = findWeapon(p, "HAMMER")
  local wS = findWeapon(p, "SWORD")
  local wSt = findWeapon(p, "STAFF")
  local wP = findWeapon(p, "POTION")
  local synergies = {
    { id = "evolved_hammer", weaponId = "HAMMER", passiveId = "armor", hasWeapon = wH ~= nil, isReady = wH ~= nil and (wH.count or 1) >= 3 and not not p.hasArmorPassive, isEvolved = not not p.evolvedHammer },
    { id = "evolved_sword", weaponId = "SWORD", passiveId = "wings", hasWeapon = wS ~= nil, isReady = wS ~= nil and (wS.count or 1) >= 4 and not not p.hasWingsPassive, isEvolved = not not p.evolvedSword },
    { id = "evolved_staff", weaponId = "STAFF", passiveId = "dmg", hasWeapon = wSt ~= nil, isReady = wSt ~= nil and (wSt.count or 1) >= 3 and not not p.hasPowerPassive, isEvolved = not not p.evolvedStaff },
    { id = "evolved_potion", weaponId = "POTION", passiveId = "frost_passive", hasWeapon = wP ~= nil, isReady = wP ~= nil and (wP.count or 1) >= 3 and (p.slowChance or 0) >= 0.15, isEvolved = not not p.evolvedPotion },
    { id = "evolved_axe", weaponId = "AXE", passiveId = "dmg", hasWeapon = (p.axeCount or 0) > 0, isReady = (p.axeCount or 0) >= 3 and not not p.hasPowerPassive, isEvolved = not not p.evolvedAxe },
    { id = "evolved_aura", weaponId = "AURA", passiveId = "armor", hasWeapon = (p.auraLvl or 0) > 0, isReady = (p.auraLvl or 0) >= 5 and not not p.hasArmorPassive, isEvolved = not not p.evolvedAura },
    { id = "evolved_orbitals", weaponId = "ORBITALS", passiveId = "wings", hasWeapon = (p.orbitals or 0) > 0, isReady = (p.orbitals or 0) >= 3 and not not p.hasWingsPassive, isEvolved = not not p.evolvedOrbitals },
  }
  table.sort(synergies, function(a, b)
    local function rank(s)
      if s.isReady and not s.isEvolved then return 1 end
      if s.hasWeapon and not s.isEvolved then return 2 end
      if s.isEvolved then return 3 end
      return 4
    end
    return rank(a) < rank(b)
  end)

  return {
    weapons = weapons,
    passives = passives,
    pacts = p.destinyPacts or {},
    synergies = synergies
  }
end

function M.setEvolved(flag)
  local ev = not not flag
  player.evolvedAll = ev
  player.evolvedHammer = ev
  player.evolvedStaff = ev
  player.evolvedSword = ev
  player.evolvedAxe = ev
  player.evolvedPotion = ev
  player.evolvedAura = ev
  player.evolvedOrbitals = ev
  if selectedHeroKey == "BARBARIAN" then
    local st = M.getCharacter("BARBARIAN").stats or {}
    player.axeCount = ev and 3 or (st.axeCount or 1)
  end
end

function M.reset(heroKey, opts)
  opts = opts or {}
  local chars = loadCharacters()
  if not chars[heroKey] then heroKey = "KNIGHT" end
  selectedHeroKey = heroKey
  local c = chars[heroKey]
  local st = c.stats or {}

  player.characterKey = heroKey
  player.selectedHeroKey = heroKey
  player.x = 0
  player.y = 0
  player.radius = 14
  player.facing = 1
  player.isMoving = false
  player.walkCycle = 0
  player.tFrame = 0
  player.vx = 0
  player.vy = 0
  player.lastStepX = 0
  player.lastStepY = 0
  player.pushVx = 0
  player.pushVy = 0

  local meta = opts.meta or {}
  local hpMult = opts.hpMult or meta.hpMult or 1.0
  local dmgMult = opts.damageMult or meta.damageMult or 1.0
  local spdMult = opts.speedMult or meta.speedMult or 1.0
  local critBonus = opts.critBonus or meta.critBonus or 0
  local magnetBonus = opts.magnetBonus or meta.magnetBonus or 0
  local cdrBonus = opts.cooldownReduction or meta.cooldownReduction or 0
  local executeBonus = opts.executeBonus or meta.executeBonus or 0
  local regenBonus = opts.hpRegen or meta.regenBonus or 0
  local armorBonus = opts.armor or meta.armorBonus or 0
  local phoenixRevives = opts.phoenixRevives or meta.phoenixRevives or 0
  local goldMult = opts.goldMult or meta.goldMult or 1.0
  local xpMult = opts.xpMult or meta.xpMult or 1.0
  local rerolls = opts.rerolls or meta.rerolls or 0
  local doubleChestChance = opts.doubleChestChance or meta.doubleChestChance or 0

  player.level = 1
  player.xp = 0
  player.nextXp = 20
  player.maxHp = math_floor((st.maxHp or 120) * hpMult + 0.5)
  player.hp = player.maxHp
  player.hpRegen = regenBonus
  player.regenTimer = 0
  player.armor = armorBonus
  player.phoenixRevives = phoenixRevives
  player.goldMultiplier = goldMult
  player.xpMultiplier = xpMult
  player.rerolls = rerolls
  player.doubleChestChance = doubleChestChance
  player.executeBonus = executeBonus

  player.baseSpeed = (st.speed or 3.2) * spdMult
  player.speed = player.baseSpeed
  player.baseDamage = st.damage or 25
  player.damageMetaMult = dmgMult
  player.damagePercentBonus = 0
  player.damage = M.effectiveDamage(player)
  player.cooldownReduction = cdrBonus
  player.critChance = (st.critChance or 0.10) + critBonus
  player.critMult = 1.5
  player.nonCritDamageMult = 1.0
  player.magnet = (st.magnet or 65) + magnetBonus
  player.knockbackReceived = st.knockbackReceived ~= nil and st.knockbackReceived or 1.0
  player.knockbackDealt = st.knockbackDealt ~= nil and st.knockbackDealt or 1.0

  player.iFrames = 0
  player.bossIFrames = 0
  player.iFramesDurationMult = 1.0
  player.damageTakenMultiplier = 1.0
  player.healingMultiplier = 1.0
  player.dashDuration = 0
  player.dashVx = 0
  player.dashVy = 0
  player.rolandTrailDistance = 0
  player.rolandImpactCooldown = 0
  player.knightShieldBashTimer = 0
  player.ignisDashDuration = 0
  player.ignisFireTrailTimer = 0
  player.ignisDashVx = 0
  player.ignisDashVy = 0
  player.ignisBeamTimer = 0
  player.ignisBeamMax = ignisUlt.CFG.totalDuration
  player.ignisBeamAngle = 0
  player.ignisBeamTickTimer = 0
  player.ignisBeamTrailTimer = 0
  player.ignisBeamScorchActive = false
  player.berserkTimer = 0
  player.roarOriginX = 0
  player.roarOriginY = 0
  player.invisTimer = 0
  player.isPhasing = false
  player.alchemistSkillTimer = 0
  player.alchemistBuffTimer = 0
  player.alchemistPuddleBuffTimer = 0
  player.thermalSpeedBuffTimer = 0
  player.alchemistSkillDisoriented = false
  player.kaelCritBuffTimer = 0
  player.kaelConfusePending = false
  player.kragdorRoarPending = false
  player.ignisDashEndBlastPending = false
  player.ignisDashEndBlastNow = false
  player.ignisDashSeq = 0
  player.ignisPhoenixPushPending = false
  player.ignisBeamFireSfxPending = false
  player.tempShield = 0
  player.tempShieldTimer = 0
  player.staffCastTimer = 0
  player.hammerAttackTimer = 0
  player.hammerAttackMax = 32
  player.swordAttackTimer = 0
  player.swordAttackMax = 22
  player.swordComboHand = 0
  player.potionThrowTimer = 0
  player.potionThrowMax = 24
  player.isThrowingPotion = false

  player.evolvedAll = false
  player.evolvedHammer = false
  player.evolvedSword = false
  player.evolvedStaff = false
  player.evolvedPotion = false
  player.evolvedAxe = false
  player.evolvedAura = false
  player.evolvedOrbitals = false
  player.hasWingsPassive = false
  player.hasPowerPassive = false
  player.hasArmorPassive = false
  player.staffPierceBonus = 0
  player.slowChance = 0
  player.slowDurationBonus = 0
  player.frostCardCount = 0
  player.damageCardCount = 0
  player.armorCardCount = 0
  player.wingsCardCount = 0
  player.critCardCount = 0
  player.hasteCardCount = 0
  player.magnetCardCount = 0
  player.projectiles = 1
  player.destinyPacts = {}
  player.passives = {}

  player.auraLvl = st.auraLvl or 0
  player.auraTimer = 0
  player.auraTickFlash = 0
  player.orbitals = st.orbitals or 0
  player.orbitalAngle = 0
  player.orbitalRadius = 72
  player.orbitalDamageMult = 1.0
  player.axeCount = st.axeCount or 0
  player.axeAngle = 0
  player.axeSpinSpeed = 0.085
  player.axeRadius = 56
  player.axeDamageMult = 1.0
  player.axeSpeedCount = 0
  player.axeRadiusCount = 0
  player.axeHitCount = 0
  player.axeBossHealCd = 0
  player.axeDrawTimer = 0
  player.axeDrawMax = 58
  player.axeDrawSfxPlayed = false

  player.weapons = {}
  local sw = c.startingWeapon or "HAMMER"
  if sw == "HAMMER" then
    player.weapons[1] = { type = "HAMMER", cooldown = 48, timer = 24, damageMult = 1.0, count = 1, impactCount = 0 }
  elseif sw == "SWORD" then
    player.weapons[1] = { type = "SWORD", cooldown = 26, timer = 10, damageMult = 1.0, count = 1, flightSpeedBonus = 1.0, swordSpeedCount = 0 }
  elseif sw == "STAFF" then
    player.weapons[1] = { type = "STAFF", cooldown = 32, timer = 10, damageMult = 1.0, count = 1 }
  elseif sw == "AXE" then
    player.axeCount = math_max(1, player.axeCount)
    player.axeDamageMult = 1.0
  elseif sw == "POTION" then
    player.weapons[1] = { type = "POTION", cooldown = 65, timer = 20, damageMult = 1.0, count = 1, potencyCount = 0 }
  end

  player.skillMaxCd = math_max(60, math_floor((st.skillCooldownMax or 420) * (1 - cdrBonus) + 0.5))
  player.skillCd = 0

  ignisUlt.clearIgnisStepEffects()
  kaelUlt.clearKaelPhaseEffects()
  groundCracks.clearGroundCraters()
end

function M.applyUpgradeEffect(id, state)
  state = state or player
  if id == "axe_speed" then
    state.axeSpeedCount = (state.axeSpeedCount or 0) + 1
    state.axeSpinSpeed = (state.axeSpinSpeed or 0.085) + 0.005
    state.axeDamageMult = (state.axeDamageMult or 1.0) + 0.04
  elseif id == "axe_extra" then
    if not state.evolvedAxe and (state.axeCount or 0) > 0 then
      state.axeCount = math_min(3, (state.axeCount or 1) + 1)
    end
  elseif id == "axe_radius" then
    state.axeRadiusCount = (state.axeRadiusCount or 0) + 1
    state.axeRadius = math_min(120, (state.axeRadius or 56) + 6)
    state.axeDamageMult = (state.axeDamageMult or 1.0) + 0.10
  elseif id == "potion_volley" then
    local w = findWeapon(state, "POTION")
    if w then
      w.count = math_min(4, (w.count or 1) + 1)
      state.projectiles = w.count
    end
  elseif id == "potion_potency" then
    local w = findWeapon(state, "POTION")
    if w then
      w.damageMult = (w.damageMult or 1.0) + 0.05
      w.potencyCount = (w.potencyCount or 0) + 1
    end
  elseif id == "staff_projectiles" then
    local w = findWeapon(state, "STAFF")
    if w then w.count = math_min(5, (w.count or 1) + 1) end
  elseif id == "staff_pierce" then
    state.staffPierceBonus = math_min(3, (state.staffPierceBonus or 0) + 1)
    local w = findWeapon(state, "STAFF")
    if w then w.damageMult = (w.damageMult or 1.0) + 0.08 end
  elseif id == "sword_extra" then
    local w = findWeapon(state, "SWORD")
    if w then
      w.count = math_min(5, (w.count or 1) + 1)
      state.projectiles = w.count
    end
  elseif id == "sword_speed" then
    local w = findWeapon(state, "SWORD")
    if w then
      w.damageMult = (w.damageMult or 1.0) + 0.08
      w.swordSpeedCount = (w.swordSpeedCount or 0) + 1
      w.flightSpeedBonus = (w.flightSpeedBonus or 1.0) + 0.06
    end
  elseif id == "hammer_crush" then
    local w = findWeapon(state, "HAMMER")
    if w then
      w.count = math_min(4, (w.count or 1) + 1)
      w.damageMult = (w.damageMult or 1.0) + 0.30
    end
  elseif id == "hammer_impact" then
    local w = findWeapon(state, "HAMMER")
    if w then
      w.damageMult = (w.damageMult or 1.0) + 0.12
      w.impactCount = (w.impactCount or 0) + 1
    end
  elseif id == "frost_passive" then
    state.frostCardCount = (state.frostCardCount or 0) + 1
    state.slowChance = math_min(0.75, (state.slowChance or 0) + 0.06)
    state.slowDurationBonus = (state.slowDurationBonus or 0) + 0.25
  elseif id == "dmg" then
    state.damagePercentBonus = (state.damagePercentBonus or 0) + 0.05
    state.damageCardCount = (state.damageCardCount or 0) + 1
    state.hasPowerPassive = true
  elseif id == "haste" then
    state.hasteCardCount = (state.hasteCardCount or 0) + 1
    if hasteImprovesCooldown(state) then
      state.cooldownReduction = math_min(0.55, (state.cooldownReduction or 0) + 0.05)
      for i = 1, #state.weapons do
        state.weapons[i].cooldown = reducedCooldown(state.weapons[i].cooldown, 0.95, 10)
      end
    else
      for i = 1, #state.weapons do
        state.weapons[i].damageMult = (state.weapons[i].damageMult or 1.0) + 0.06
      end
    end
  elseif id == "ult_cooldown" then
    state.ultCooldownCount = (state.ultCooldownCount or 0) + 1
    state.skillMaxCd = math_max(60, math_floor(state.skillMaxCd * 0.95 + 0.5))
    state.skillCd = math_min(state.skillCd, state.skillMaxCd)
  elseif id == "wings" then
    state.wingsCardCount = (state.wingsCardCount or 0) + 1
    state.baseSpeed = state.baseSpeed + 0.18
    state.speed = (state.invisTimer > 0) and (state.baseSpeed * 2) or state.baseSpeed
    state.hasWingsPassive = true
  elseif id == "crit" then
    state.critCardCount = (state.critCardCount or 0) + 1
    state.critChance = math_max(state.critChance, math_min(0.85, state.critChance + 0.04))
    state.critMult = state.critMult + 0.10
  elseif id == "magnet" then
    state.magnetCardCount = (state.magnetCardCount or 0) + 1
    state.magnet = state.magnet + 30
  elseif id == "aura" then
    state.auraLvl = math_min(5, (state.auraLvl or 0) + 1)
  elseif id == "orbitals" then
    state.orbitals = math_min(3, (state.orbitals or 0) + 1)
  elseif id == "armor" then
    state.armorCardCount = (state.armorCardCount or 0) + 1
    state.maxHp = state.maxHp + 30
    state.hp = state.hp + 30
    state.hasArmorPassive = true
  elseif id == "heal" then
    state.hp = math_min(state.maxHp, state.hp + state.maxHp * 0.65 * (state.healingMultiplier or 1.0))
  elseif id == "blessing" then
    state.hp = math_min(state.maxHp, state.hp + state.maxHp * 0.35 * (state.healingMultiplier or 1.0))
  elseif id == "destiny_berserker" then
    state.damagePercentBonus = (state.damagePercentBonus or 0) + 0.65
    state.maxHp = math_min(state.maxHp, math_max(35, math_floor(state.maxHp * 0.50 + 0.5)))
    state.hp = math_min(state.hp, state.maxHp)
    state.destinyPacts[#state.destinyPacts + 1] = { id = id }
  elseif id == "destiny_titan" then
    state.maxHp = state.maxHp + 195
    state.hp = state.hp + 195
    state.baseSpeed = math_min(state.baseSpeed, math_max(1.2, state.baseSpeed * 0.70))
    state.speed = (state.invisTimer > 0) and (state.baseSpeed * 2) or state.baseSpeed
    state.destinyPacts[#state.destinyPacts + 1] = { id = id }
  elseif id == "destiny_arcane_frenzy" then
    state.cooldownReduction = math_min(0.65, (state.cooldownReduction or 0) + 0.15)
    for i = 1, #state.weapons do
      state.weapons[i].cooldown = reducedCooldown(state.weapons[i].cooldown, 0.70, 8)
    end
    state.iFramesDurationMult = (state.iFramesDurationMult or 1.0) * 0.5
    state.damageTakenMultiplier = (state.damageTakenMultiplier or 1.0) * 1.25
    state.destinyPacts[#state.destinyPacts + 1] = { id = id }
  elseif id == "destiny_midas" then
    state.goldMultiplier = (state.goldMultiplier or 1.0) * 2.0
    state.magnet = state.magnet + 150
    state.damageTakenMultiplier = (state.damageTakenMultiplier or 1.0) * 1.30
    state.destinyPacts[#state.destinyPacts + 1] = { id = id }
  elseif id == "destiny_executioner" then
    state.critChance = math_min(0.95, (state.critChance or 0.15) + 0.35)
    state.critMult = (state.critMult or 1.5) + 0.70
    state.nonCritDamageMult = (state.nonCritDamageMult or 1.0) * 0.60
    state.destinyPacts[#state.destinyPacts + 1] = { id = id }
  elseif id == "destiny_spectral" then
    state.baseSpeed = state.baseSpeed * 1.35
    state.speed = (state.invisTimer > 0) and (state.baseSpeed * 2) or state.baseSpeed
    state.healingMultiplier = (state.healingMultiplier or 1.0) * 0.40
    state.destinyPacts[#state.destinyPacts + 1] = { id = id }
  elseif id == "destiny_temporal_rift" then
    state.skillMaxCd = math_min(state.skillMaxCd, math_max(120, math_floor(state.skillMaxCd * 0.60 + 0.5)))
    state.skillCd = math_min(state.skillCd, state.skillMaxCd)
    state.damagePercentBonus = (state.damagePercentBonus or 0) - 0.25
    state.destinyPacts[#state.destinyPacts + 1] = { id = id }
  end
  state.damage = M.effectiveDamage(state)
  return {}
end

function M.generateUpgradeChoices(p, count, opts)
  p = p or player
  count = count or 3
  opts = opts or {}
  local allowDestiny = (opts.allowDestiny ~= false)
  local excludeHeal = not not opts.excludeHeal
  local upg = loadUpgrades()
  local pool = {}
  local cards = upg.upgrades or upg.UPGRADE_CARDS or {}
  for i = 1, #cards do
    local c = cards[i]
    local valid = true
    if c.heroOnly and c.heroOnly ~= p.characterKey then valid = false end
    if c.category == "DESTINY_PACT" or c.isDestinyCard then valid = false end
    if excludeHeal and c.id == "heal" then valid = false end
    if c.id:sub(1, 4) == "axe_" and (p.axeCount or 0) <= 0 then valid = false end
    if c.id:sub(1, 7) == "potion_" and not findWeapon(p, "POTION") then valid = false end
    if c.id:sub(1, 6) == "staff_" and not findWeapon(p, "STAFF") then valid = false end
    if c.id:sub(1, 6) == "sword_" and not findWeapon(p, "SWORD") then valid = false end
    if c.id:sub(1, 7) == "hammer_" and not findWeapon(p, "HAMMER") then valid = false end
    if c.id == "axe_extra" and (p.evolvedAxe or (p.axeCount or 0) >= 3 or (p.axeCount or 0) <= 0) then valid = false end
    if c.id == "axe_radius" and (p.axeRadius or 56) >= 120 then valid = false end
    if c.id == "aura" and (p.auraLvl or 0) >= 5 then valid = false end
    if c.id == "orbitals" and (p.orbitals or 0) >= 3 then valid = false end
    if c.id == "crit" and (p.critChance or 0.1) >= 0.85 then valid = false end
    if c.id == "frost_passive" and (p.slowChance or 0) >= 0.75 then valid = false end
    if c.id == "ult_cooldown" and (p.skillMaxCd or 420) <= 60 then valid = false end
    if c.id == "potion_volley" then
      local w = findWeapon(p, "POTION")
      if not w or p.evolvedPotion or (w.count or 1) >= 4 then valid = false end
    end
    if c.id == "staff_projectiles" then
      local w = findWeapon(p, "STAFF")
      if not w or p.evolvedStaff or (w.count or 1) >= 5 then valid = false end
    end
    if c.id == "staff_pierce" and (p.staffPierceBonus or 0) >= 3 then valid = false end
    if c.id == "sword_extra" then
      local w = findWeapon(p, "SWORD")
      if not w or p.evolvedSword or (w.count or 1) >= 5 then valid = false end
    end
    if c.id == "hammer_crush" then
      local w = findWeapon(p, "HAMMER")
      if not w or p.evolvedHammer or (w.count or 1) >= 4 then valid = false end
    end
    if valid then
      pool[#pool + 1] = c
    end
  end

  local picked = {}
  local used = {}
  local n = #pool
  for _ = 1, math_min(count, n) do
    local tries = 0
    local idx
    repeat
      idx = math_random(1, n)
      tries = tries + 1
    until not used[idx] or tries > 40
    if not used[idx] then
      used[idx] = true
      picked[#picked + 1] = pool[idx]
    end
  end

  -- Destiny Pact Cards: Level >= 4, 22% chance to include 1 unowned one-time pact card (never in chests)
  if allowDestiny and (p.level or 1) >= 4 and (opts.forceDestiny or math_random() < 0.22) then
    local owned = {}
    for _, dp in ipairs(p.destinyPacts or {}) do
      owned[dp.id] = true
    end
    local availDestiny = {}
    for _, dc in ipairs(upg.destinyCards or {}) do
      if not owned[dc.id] then
        if dc.id ~= "destiny_temporal_rift" or (p.skillMaxCd or 420) > 120 then
          availDestiny[#availDestiny + 1] = dc
        end
      end
    end
    if #availDestiny > 0 then
      local chosen = availDestiny[math_random(1, #availDestiny)]
      if #picked >= count then
        picked[math_random(1, #picked)] = chosen
      else
        picked[#picked + 1] = chosen
      end
    end
  end

  return picked
end

function M.gainXp(world, amount, audioMod, opts)
  opts = opts or {}
  local scaled = math_max(1, math_floor((amount or 0) * (player.xpMultiplier or 1.0) + 0.5))
  player.xp = (player.xp or 0) + scaled
  local leveledUp = false
  while player.xp >= player.nextXp do
    player.xp = player.xp - player.nextXp
    player.level = player.level + 1
    player.nextXp = M.getNextLevelXp(player.level)
    leveledUp = true
    if opts.autoPick then
      local ch = M.generateUpgradeChoices(player, 1)
      if ch[1] then
        M.applyUpgradeEffect(ch[1].id, player)
      end
    elseif world then
      world.pendingLevelUps = (world.pendingLevelUps or 0) + 1
    end
  end
  if leveledUp and audioMod and audioMod.play then
    audioMod.play("level")
  end
  if world and (world.pendingLevelUps or 0) > 0 and not world.isLevelUpOpen and not opts.autoPick then
    if M.isInUninterruptibleState(player) then
      world.xpQueuedPulseTimer = 0.65
    else
      world.isLevelUpOpen = true
      world.levelUpChoices = M.generateUpgradeChoices(player, 3)
    end
  end
  return leveledUp
end

local _densestNearby = {}
local _densestCandidates = {}
for s = 1, 36 do
  _densestCandidates[s] = ((s - 1) * TAU) / 36 - math_pi
end

local function isValidUltTarget(e)
  if not e or e.dead or (e.hp or 0) <= 0 or e.isTargetable == false or (e.emergeTimer or 0) > 0 then
    return false
  end
  if e.isBoss and (e.actionState == "SPAWN_INTRO" or e.actionState == "DEATH_COLLAPSE" or e.isTargetable == false or e.mistState == "DASHING") then
    return false
  end
  if e.isBossSubTarget then
    local pb = e.parentBoss
    if e.active == false or e.isTargetable == false or (pb and (pb.actionState == "SPAWN_INTRO" or pb.actionState == "DEATH_COLLAPSE" or pb.isTargetable == false)) then
      return false
    end
  end
  return true
end

function M.findDensestEnemyDirection(p, enemies, opts, corridorLen)
  if not enemies or #enemies == 0 or not p then return nil end

  local px, py = p.x, p.y
  local focusBoss = (opts == true) or (type(opts) == "table" and opts.focusBoss == true)
  if focusBoss then
    local bestBoss = nil
    local bestBossDistSq = math.huge
    for i = 1, #enemies do
      local e = enemies[i]
      if e and e.isBoss and isValidUltTarget(e) then
        local dx = e.x - px
        local dy = e.y - py
        local dSq = dx * dx + dy * dy
        if dSq < bestBossDistSq then
          bestBossDistSq = dSq
          bestBoss = e
        end
      end
    end
    if bestBoss then
      if bestBossDistSq > 1e-6 then
        return math_atan2(bestBoss.y - py, bestBoss.x - px)
      end
      return (p.facing == -1) and math_pi or 0
    end
  end

  local PRIMARY_RANGE = 850
  local PRIMARY_RANGE_SQ = PRIMARY_RANGE * PRIMARY_RANGE

  local nearbyCount = 0
  local nearestEnemy = nil
  local nearestDistSq = math.huge

  for i = 1, #enemies do
    local e = enemies[i]
    if isValidUltTarget(e) and not e.isBossBodyNode then
      local dx = e.x - px
      local dy = e.y - py
      local dSq = dx * dx + dy * dy

      if dSq < nearestDistSq then
        nearestDistSq = dSq
        nearestEnemy = e
      end

      if dSq <= PRIMARY_RANGE_SQ then
        nearbyCount = nearbyCount + 1
        local slot = _densestNearby[nearbyCount]
        if not slot then
          slot = {}
          _densestNearby[nearbyCount] = slot
        end
        slot.dx = dx
        slot.dy = dy
        slot.dist = math_max(math_sqrt(dSq), 1)
        slot.weight = e.isBoss and 6.0 or (e.isMiniBoss and 3.5 or 1.0)
      end
    end
  end

  if nearbyCount == 0 then
    if nearestEnemy then
      return math_atan2(nearestEnemy.y - py, nearestEnemy.x - px)
    end
    return nil
  end

  if nearbyCount == 1 then
    local only = _densestNearby[1]
    return math_atan2(only.dy, only.dx)
  end

  -- 36 uniform radial angles (pre-populated in slots 1..36) + direct angles to up to 30 nearby targets
  local candCount = 36
  local directSampleCount = math_min(nearbyCount, 30)
  for i = 1, directSampleCount do
    local n = _densestNearby[i]
    candCount = candCount + 1
    _densestCandidates[candCount] = math_atan2(n.dy, n.dx)
  end

  local dashLen = corridorLen or 380
  local bestAngle = nil
  local maxScore = -1

  for a = 1, candCount do
    local ang = _densestCandidates[a]
    local cosA = math_cos(ang)
    local sinA = math_sin(ang)

    local score = 0
    for i = 1, nearbyCount do
      local n = _densestNearby[i]
      local proj = n.dx * cosA + n.dy * sinA

      if proj >= -20 then
        local perp = math_abs(-n.dx * sinA + n.dy * cosA)

        -- Zone 1: Direct dash impact corridor
        if proj <= dashLen + 40 and perp <= 75 then
          score = score + n.weight * (3.0 - (perp / 75) * 1.5) * (1.0 - (math_max(0, proj) / (dashLen + 100)) * 0.3)
        -- Zone 2: Nearby flank / shockwave collateral
        elseif proj <= dashLen + 100 and perp <= 160 then
          score = score + n.weight * 1.2 * (1.0 - (perp - 75) / 85)
        -- Zone 3: Forward horde cluster beyond dash end
        elseif proj > dashLen + 40 and perp <= proj * 0.7 then
          score = score + n.weight * 0.9 * (1.0 - math_min(proj - dashLen, 450) / 450) * (1.0 - perp / (proj * 0.7))
        end

        -- Frontal cone bonus (angle < 60 deg)
        local dot = proj / n.dist
        if dot > 0.5 then
          score = score + n.weight * 0.4 * dot * (1.0 / (1.0 + n.dist / 350))
        end
      end
    end

    if score > maxScore then
      maxScore = score
      bestAngle = ang
    end
  end

  if maxScore > 0 and bestAngle ~= nil then
    return bestAngle
  end

  if nearestEnemy then
    return math_atan2(nearestEnemy.y - py, nearestEnemy.x - px)
  end

  return nil
end

local function safePlaySfx(audioMod, key)
  if audioMod and audioMod.play then
    audioMod.play(key)
  end
end

function M.getAimDirection(opts, cam, inputState, enemies)
  -- 1. Explicit cursor coordinates (right-click) with 20px screen-space deadzone
  if opts and not opts.ignoreCursor and type(opts.cursorX) == "number" and type(opts.cursorY) == "number" and cam then
    local dx, dy
    if cam.worldToScreen then
      local pScreenX, pScreenY = cam.worldToScreen(player.x, player.y)
      dx = opts.cursorX - pScreenX
      dy = opts.cursorY - pScreenY
    else
      local wx, wy = cam.screenToWorld(opts.cursorX, opts.cursorY)
      local zoom = cam.zoom or 1
      dx = (wx - player.x) * zoom
      dy = (wy - player.y) * zoom
    end
    if dx * dx + dy * dy > 400 then
      return math_atan2(dy, dx)
    end
  end

  -- 2. Active movement direction (joystick / WASD)
  if inputState then
    local ix = inputState.x or 0
    local iy = inputState.y or 0
    if ix * ix + iy * iy > 0.0025 then
      return math_atan2(iy, ix)
    end
  end

  -- 3. Stationary auto-aim toward the boss (Sir Roland) or densest enemy corridor
  local enemyList = enemies or (opts and opts.enemies)
  if enemyList then
    local focusBoss = (opts and opts.focusBoss ~= nil) and opts.focusBoss or (selectedHeroKey == "KNIGHT")
    local densestAngle = M.findDensestEnemyDirection(player, enemyList, focusBoss)
    if densestAngle ~= nil then
      return densestAngle
    end
  end

  -- 4. Default fallback when no valid enemies exist
  return (player.facing == -1) and math_pi or 0
end

function M.triggerSkill(opts, cam, inputState, audioMod, bullets, enemies)
  if player.skillCd > 0 and not sandboxZeroCd then
    return false
  end

  if selectedHeroKey == "KNIGHT" then
    player.dashDuration = 24
    player.rolandTrailDistance = 0
    player.rolandImpactCooldown = 0
    player.iFrames = 50
    player.bossIFrames = 50
    local moveAng = M.getAimDirection(opts, cam, inputState, enemies)
    player.dashVx = math_cos(moveAng) * 16
    player.dashVy = math_sin(moveAng) * 16
    if math_abs(player.dashVx) > 0.1 then
      player.facing = (player.dashVx >= 0) and 1 or -1
    end
    safePlaySfx(audioMod, "holy_charge")
    if cam and cam.triggerShake then cam.triggerShake(9) end

  elseif selectedHeroKey == "MAGE" then
    -- Zero-mouse aiming: ALWAYS lock onto active Boss, else densest mob corridor (ignoring cursor).
    local enemyList = enemies or (opts and opts.enemies)
    local beamAng = nil
    if enemyList then
      beamAng = M.findDensestEnemyDirection(player, enemyList, true, ignisUlt.CFG.beamLength)
    end
    if beamAng == nil and inputState then
      local ix, iy = inputState.x or 0, inputState.y or 0
      if ix * ix + iy * iy > 0.0025 then
        beamAng = math_atan2(iy, ix)
      end
    end
    if beamAng == nil then
      beamAng = (player.facing == -1) and math_pi or 0
    end

    if player.ignisBeamScorchActive then
      ignisUlt.endBeamScorch()
      player.ignisBeamScorchActive = false
    end
    player.ignisBeamTimer = ignisUlt.CFG.totalDuration
    player.ignisBeamMax = ignisUlt.CFG.totalDuration
    player.ignisBeamAngle = beamAng
    player.ignisBeamTickTimer = 0
    player.ignisBeamTrailTimer = 0
    player.ignisPhoenixPushPending = true
    player.ignisBeamFireSfxPending = true
    player.ignisDashDuration = 0
    player.iFrames = 26
    player.bossIFrames = 26
    if math_abs(math_cos(beamAng)) > 0.05 then
      player.facing = (math_cos(beamAng) >= 0) and 1 or -1
    end
    safePlaySfx(audioMod, "charge")
    safePlaySfx(audioMod, "flame_dash")
    if cam and cam.triggerShake then cam.triggerShake(8) end
    ignisUlt.triggerPhoenixIgnition(player.x, player.y, player.facing)

  elseif selectedHeroKey == "ROGUE" then
    player.invisTimer = kaelUlt.KAEL_ULT.duration
    player.kaelCritBuffTimer = kaelUlt.KAEL_ULT.duration
    player.kaelConfusePending = true
    player.iFrames = 20
    player.isPhasing = true
    safePlaySfx(audioMod, "smoke_bomb")
    kaelUlt.beginKaelPhase(player.x, player.y, player.facing)

  elseif selectedHeroKey == "BARBARIAN" then
    player.berserkTimer = kragdorUlt.CFG.duration
    if (player.axeDrawTimer or 0) > 0 then
      player.axeDrawTimer = 0
      player.axeDrawSfxPlayed = true
    end
    player.kragdorRoarPending = true
    player.roarOriginX = player.x
    player.roarOriginY = player.y
    player.iFrames = 25
    safePlaySfx(audioMod, "barbarian_roar")
    if cam and cam.triggerShake then cam.triggerShake(12) end

  elseif selectedHeroKey == "ALCHEMIST" then
    player.alchemistSkillTimer = 300
    player.alchemistBuffTimer = 300
    player.alchemistSkillDisoriented = false
    player.alchemistSkillParticlesPending = true
    player.iFrames = 30
    player.tempShield = 25
    player.tempShieldTimer = 240
    safePlaySfx(audioMod, "potion_shatter")
    if cam and cam.triggerShake then cam.triggerShake(10) end

    if bullets then
      local flaskCount = 5
      local gravity = 0.22
      local flightFrames = 24
      for f = 0, flaskCount - 1 do
        local fAng = (f * (TAU / flaskCount)) + (math_random() * 0.4 - 0.2)
        local targetDist = 110 + math_random() * 40
        local targetX = player.x + math_cos(fAng) * targetDist
        local targetY = player.y + math_sin(fAng) * targetDist
        local dx = targetX - player.x
        local dy = targetY - player.y
        bullets[#bullets + 1] = {
          type = "POTION",
          x = player.x,
          y = player.y,
          vx = dx / flightFrames,
          vy = (dy / flightFrames) - (0.5 * gravity * flightFrames),
          gravity = gravity,
          targetX = targetX,
          targetY = targetY,
          radius = 8,
          damage = player.damage * 0.70,
          life = flightFrames,
          maxLife = flightFrames,
          angle = 0,
          puddleRadius = 62.4,
          puddleDuration = player.evolvedPotion and 340 or 280,
          isEvolved = player.evolvedPotion,
          trail = {},
          trailAcc = 0,
        }
      end
    end
  end

  player.skillCd = sandboxZeroCd and 0 or player.skillMaxCd
  return true
end

function M.triggerSandboxAttack(cam, inputState, audioMod, bullets, cursorOpts)
  if not bullets then return end
  local aimAng = M.getAimDirection(cursorOpts, cam, inputState)
  if math_abs(math_cos(aimAng)) > 0.1 then
    player.facing = math_cos(aimAng) >= 0 and 1 or -1
  end

  if selectedHeroKey == "KNIGHT" then
    local evolved = not not player.evolvedHammer
    local impactDist = 46
    local cx = player.x + math_cos(aimAng) * impactDist
    local cy = player.y + math_sin(aimAng) * impactDist
    bullets[#bullets + 1] = {
      type = "HAMMER_SLAM",
      x = cx,
      y = cy,
      angle = aimAng,
      life = 22,
      maxLife = 22
    }
    player.hammerAttackMax = 32
    player.hammerAttackTimer = 32
    groundCracks.addGroundCrater(cx, cy, aimAng, evolved and 70 or 54, 1, evolved, player.damage)
    safePlaySfx(audioMod, "hammer_slam")
    if cam and cam.triggerShake then cam.triggerShake(4) end

  elseif selectedHeroKey == "MAGE" then
    local evolved = not not player.evolvedStaff
    local spd = 10
    bullets[#bullets + 1] = {
      type = "STAFF",
      x = player.x + math_cos(aimAng) * 14,
      y = player.y - 4 + math_sin(aimAng) * 14,
      vx = math_cos(aimAng) * spd,
      vy = math_sin(aimAng) * spd,
      angle = aimAng,
      radius = evolved and 11 or 9,
      isEvolved = evolved,
      life = 60,
      maxLife = 60,
      pierce = 2,
      hitIds = {},
      trail = {},
      trailAcc = 0
    }
    player.staffCastTimer = 16
    safePlaySfx(audioMod, "fire_cast")

  elseif selectedHeroKey == "ROGUE" then
    local evolved = not not player.evolvedSword
    local r = evolved and 64 or 48
    bullets[#bullets + 1] = {
      type = "SWORD",
      x = player.x,
      y = player.y,
      angle = aimAng,
      radius = r,
      isEvolved = evolved,
      isSpectral = player.invisTimer > 0,
      life = 52,
      maxLife = 52,
      trail = {},
      trailAcc = 0,
    }
    player.swordAttackTimer = 22
    player.swordAttackMax = 22
    player.swordComboHand = ((player.swordComboHand or 0) + 1) % 2
    safePlaySfx(audioMod, "blade_throw")

  elseif selectedHeroKey == "BARBARIAN" then
    safePlaySfx(audioMod, "axe_cleave")

  elseif selectedHeroKey == "ALCHEMIST" then
    local gravity = 0.22
    local flightFrames = 24
    local dist = 125
    local targetX = player.x + math_cos(aimAng) * dist
    local targetY = player.y + math_sin(aimAng) * dist
    local dx = targetX - player.x
    local dy = targetY - player.y
    bullets[#bullets + 1] = {
      type = "POTION",
      x = player.x,
      y = player.y,
      vx = dx / flightFrames,
      vy = (dy / flightFrames) - (0.5 * gravity * flightFrames),
      gravity = gravity,
      targetX = targetX,
      targetY = targetY,
      radius = 8,
      damage = player.damage,
      life = flightFrames,
      maxLife = flightFrames,
      angle = 0,
      puddleRadius = 62.4,
      puddleDuration = player.evolvedPotion and 340 or 280,
      isEvolved = player.evolvedPotion,
      trail = {},
      trailAcc = 0,
    }
    player.potionThrowTimer = 24
    player.potionThrowMax = 24
    safePlaySfx(audioMod, "potion_throw")
  end
end

function M.update(dt60, tFrame, inputState, cam, audioMod, bullets, acidPuddles, arenaBounds, pulseRings, arenaTheme)
  player.tFrame = tFrame
  local prevStepX, prevStepY = player.x, player.y

  if player.iFrames > 0 then player.iFrames = math_max(0, player.iFrames - dt60) end
  if player.bossIFrames > 0 then player.bossIFrames = math_max(0, player.bossIFrames - dt60) end
  if player.skillCd > 0 then
    player.skillCd = sandboxZeroCd and 0 or math_max(0, player.skillCd - dt60)
  end
  if player.staffCastTimer > 0 then player.staffCastTimer = math_max(0, player.staffCastTimer - dt60) end
  if (player.hammerAttackTimer or 0) > 0 then player.hammerAttackTimer = math_max(0, player.hammerAttackTimer - dt60) end
  if (player.swordAttackTimer or 0) > 0 then player.swordAttackTimer = math_max(0, player.swordAttackTimer - dt60) end
  if player.potionThrowTimer > 0 then player.potionThrowTimer = math_max(0, player.potionThrowTimer - dt60) end
  if player.alchemistSkillTimer > 0 then player.alchemistSkillTimer = math_max(0, player.alchemistSkillTimer - dt60) end

  -- HP Regeneration passive
  if (player.hpRegen or 0) > 0 and player.hp > 0 and player.hp < player.maxHp then
    player.regenTimer = (player.regenTimer or 0) + dt60
    if player.regenTimer >= 60 then
      player.regenTimer = player.regenTimer - 60
      player.hp = math_min(player.maxHp, player.hp + player.hpRegen * (player.healingMultiplier or 1.0))
    end
  end

  if (player.kaelCritBuffTimer or 0) > 0 then
    player.kaelCritBuffTimer = math_max(0, player.kaelCritBuffTimer - dt60)
  end
  if (player.alchemistPuddleBuffTimer or 0) > 0 then
    player.alchemistPuddleBuffTimer = math_max(0, player.alchemistPuddleBuffTimer - dt60)
  end

  if player.invisTimer > 0 then
    player.invisTimer = math_max(0, player.invisTimer - dt60)
    player.isPhasing = player.invisTimer > 0
  else
    player.isPhasing = false
  end

  if player.berserkTimer > 0 then
    player.berserkTimer = math_max(0, player.berserkTimer - dt60)
  end

  if selectedHeroKey == "ALCHEMIST" then
    if player.alchemistBuffTimer > 0 then
      player.alchemistBuffTimer = math_max(0, player.alchemistBuffTimer - dt60)
    end
    if player.tempShieldTimer > 0 then
      player.tempShieldTimer = math_max(0, player.tempShieldTimer - dt60)
      if player.tempShieldTimer <= 0 then player.tempShield = 0 end
    end

    if player.alchemistSkillTimer > 0 and not player.alchemistSkillDisoriented then
      player.alchemistSkillDisoriented = true
      player.iFrames = math_max(player.iFrames, 36)
      player.bossIFrames = math_max(player.bossIFrames, 36)
      if cam and cam.triggerShake then cam.triggerShake(5) end
      safePlaySfx(audioMod, "acid")
      if pulseRings then
        pulseRings[#pulseRings + 1] = {
          x = player.x,
          y = player.y,
          radius = 120,
          life = 32,
          maxLife = 32,
          color = "#a55eea"
        }
      end
    elseif player.alchemistSkillTimer <= 0 then
      player.alchemistSkillDisoriented = false
    end
  end

  -- Orbital angle & Aura visual decay
  if player.orbitals > 0 then
    local oSpd = player.evolvedOrbitals and 0.13 or 0.068
    player.orbitalAngle = (player.orbitalAngle + oSpd * dt60) % TAU
  end
  if player.auraTickFlash > 0 then
    player.auraTickFlash = math_max(0, player.auraTickFlash - 0.08 * dt60)
  end
  if player.axeCount > 0 then
    if selectedHeroKey == "BARBARIAN" and (player.axeDrawTimer or 0) > 0 then
      local drawMax = math_max(1, player.axeDrawMax or 58)
      player.axeDrawTimer = math_max(0, player.axeDrawTimer - dt60)
      local drawP = 1 - (player.axeDrawTimer / drawMax)
      if drawP < 0.60 then
        player.axeAngle = (player.facing >= 0) and 0 or math_pi
      else
        if not player.axeDrawSfxPlayed then
          player.axeDrawSfxPlayed = true
          player.axeAngle = (player.facing >= 0) and 0 or math_pi
          safePlaySfx(audioMod, "axe_cleave")
        end
        local spin = (player.axeSpinSpeed or 0.085) * ((player.berserkTimer > 0) and 2.0 or 1.0)
        player.axeAngle = (player.axeAngle - spin * dt60) % TAU
      end
    else
      local spin = (player.axeSpinSpeed or 0.085) * ((player.berserkTimer > 0) and 2.0 or 1.0)
      player.axeAngle = (player.axeAngle - spin * dt60) % TAU
    end
  end

  if (player.soulSpeedBuffTimer or 0) > 0 then player.soulSpeedBuffTimer = math_max(0, player.soulSpeedBuffTimer - dt60) end
  if (player.thermalSpeedBuffTimer or 0) > 0 then player.thermalSpeedBuffTimer = math_max(0, player.thermalSpeedBuffTimer - dt60) end
  if (player.judgmentSlowTimer or 0) > 0 then player.judgmentSlowTimer = math_max(0, player.judgmentSlowTimer - dt60) end

  local currentSpeed = player.baseSpeed
  if player.invisTimer > 0 then currentSpeed = currentSpeed * 2.0 end
  if player.alchemistBuffTimer > 0 or (player.alchemistPuddleBuffTimer or 0) > 0 then currentSpeed = currentSpeed * 1.15 end
  if player.berserkTimer > 0 then currentSpeed = currentSpeed * 1.20 end
  if (player.soulSpeedBuffTimer or 0) > 0 then currentSpeed = currentSpeed * 1.20 end
  if (player.thermalSpeedBuffTimer or 0) > 0 then currentSpeed = currentSpeed * 1.22 end
  if (player.judgmentSlowTimer or 0) > 0 then currentSpeed = currentSpeed * 0.75 end
  local isIgnisBeaming = (player.ignisBeamTimer or 0) > 0
  if isIgnisBeaming then
    currentSpeed = currentSpeed * ignisUlt.CFG.moveSpeedMult
  end
  player.speed = currentSpeed

  local ix = inputState and inputState.x or 0
  local iy = inputState and inputState.y or 0
  local wasKaelPhasing = (player.invisTimer > 0) or player.isPhasing

  if player.dashDuration > 0 then
    local prevDash = player.dashDuration
    player.dashDuration = player.dashDuration - dt60
    player.rolandImpactCooldown = math_max(0, (player.rolandImpactCooldown or 0) - dt60)

    local inputLen = math_sqrt(ix * ix + iy * iy)
    if inputLen > 0.05 then
      local targetAng = math_atan2(iy, ix)
      local curAng = math_atan2(player.dashVy or 0, player.dashVx or 1)
      local diff = targetAng - curAng
      while diff < -math_pi do diff = diff + TAU end
      while diff > math_pi do diff = diff - TAU end
      local maxTurn = 0.23 * dt60
      local turn = math_max(-maxTurn, math_min(maxTurn, diff))
      local nextAng = curAng + turn
      player.dashVx = math_cos(nextAng) * 16
      player.dashVy = math_sin(nextAng) * 16
      if math_abs(player.dashVx) > 0.1 then
        player.facing = (player.dashVx >= 0) and 1 or -1
      end
    end

    player.vx = player.dashVx
    player.vy = player.dashVy
    local sx, sy = player.x, player.y
    player.x = player.x + player.dashVx * dt60
    player.y = player.y + player.dashVy * dt60

    local dx, dy = player.x - sx, player.y - sy
    local chargeDistance = math_sqrt(dx * dx + dy * dy)
    if chargeDistance > 0.001 then
      local chargeAngle = math_atan2(player.dashVy, player.dashVx)
      local carry = player.rolandTrailDistance or 0
      local d = 28 - carry
      local stamps = 0
      while d <= chargeDistance and stamps < 8 do
        local ratio = d / chargeDistance
        groundCracks.addConsecratedTrail(sx + dx * ratio, sy + dy * ratio + 13, chargeAngle)
        d = d + 28
        stamps = stamps + 1
      end
      player.rolandTrailDistance = (carry + chargeDistance) % 28
    end

    if prevDash > 12 and player.dashDuration <= 12 then
      groundCracks.addRolandShockwave(player.x, player.y + 10, 64)
    end
    if player.dashDuration <= 0 then
      if cam and cam.triggerShake then cam.triggerShake(13) end
      safePlaySfx(audioMod, "boss")
      groundCracks.addRolandShockwave(player.x, player.y + 10, 90)
    end

  else
    if isIgnisBeaming then
      player.ignisBeamTimer = math_max(0, (player.ignisBeamTimer or 0) - dt60)
      local bCos = math_cos(player.ignisBeamAngle or 0)
      if math_abs(bCos) > 0.05 then
        player.facing = (bCos >= 0) and 1 or -1
      end
    end
    player.isMoving = (ix * ix + iy * iy) > 0.01
    if player.isMoving then
      player.walkCycle = player.walkCycle + (isIgnisBeaming and 0.14 or 0.22) * dt60
      if not isIgnisBeaming and math_abs(ix) > 0.05 then
        player.facing = (ix > 0) and 1 or -1
      end
    else
      player.walkCycle = 0
    end

    local targetVx = ix * player.speed
    local targetVy = iy * player.speed
    if player.isMoving then
      local reversingX = (targetVx > 0 and player.vx < 0) or (targetVx < 0 and player.vx > 0)
      local reversingY = (targetVy > 0 and player.vy < 0) or (targetVy < 0 and player.vy > 0)
      local factorX = reversingX and (1 - (0.04 ^ dt60)) or (1 - (0.20 ^ dt60))
      local factorY = reversingY and (1 - (0.04 ^ dt60)) or (1 - (0.20 ^ dt60))
      player.vx = player.vx + (targetVx - player.vx) * factorX
      player.vy = player.vy + (targetVy - player.vy) * factorY
    else
      local stopFactor = 1 - (0.12 ^ dt60)
      player.vx = player.vx * (1 - stopFactor)
      player.vy = player.vy * (1 - stopFactor)
      if math_abs(player.vx) < 0.02 then player.vx = 0 end
      if math_abs(player.vy) < 0.02 then player.vy = 0 end
    end

    player.x = player.x + player.vx * dt60
    player.y = player.y + player.vy * dt60
  end

  player.x = player.x + player.pushVx * dt60
  player.y = player.y + player.pushVy * dt60
  local friction = 0.80 ^ dt60
  player.pushVx = player.pushVx * friction
  player.pushVy = player.pushVy * friction
  if math_abs(player.pushVx) < 0.05 then player.pushVx = 0 end
  if math_abs(player.pushVy) < 0.05 then player.pushVy = 0 end

  if arenaObstacles.isThemeEnabled(arenaTheme) and (player.invisTimer or 0) <= 0 then
    local nx, ny, hit, nvx, nvy = arenaObstacles.resolveCircle(arenaTheme, player.x, player.y, player.radius or 14, player.vx, player.vy)
    if hit then
      local dxH, dyH = nx - player.x, ny - player.y
      local dH = math_sqrt(dxH * dxH + dyH * dyH)
      player.x, player.y = nx, ny
      player.vx, player.vy = nvx, nvy
      if dH > 0.0001 then
        local normX, normY = dxH / dH, dyH / dH
        local pDot = player.pushVx * normX + player.pushVy * normY
        if pDot < 0 then
          player.pushVx = player.pushVx - pDot * normX
          player.pushVy = player.pushVy - pDot * normY
        end
        local dDot = (player.dashVx or 0) * normX + (player.dashVy or 0) * normY
        if dDot < 0 then
          player.dashVx = (player.dashVx or 0) - dDot * normX
          player.dashVy = (player.dashVy or 0) - dDot * normY
        end
      end
    end
  end

  if arenaBounds and arenaBounds.type == "circle" then
    local acx = arenaBounds.cx or 0
    local acy = arenaBounds.cy or 0
    local ar = arenaBounds.radius or 620
    local maxR = ar - (player.radius or 14) - 2
    local pdx = player.x - acx
    local pdy = player.y - acy
    local pDist = math_sqrt(pdx * pdx + pdy * pdy)
    if pDist < 1e-4 then pDist = 1 end
    if pDist > maxR then
      local nx, ny = pdx / pDist, pdy / pDist
      player.x = acx + nx * maxR
      player.y = acy + ny * maxR
      local vDot = player.vx * nx + player.vy * ny
      if vDot > 0 then
        player.vx = player.vx - vDot * nx
        player.vy = player.vy - vDot * ny
      end
      local pushDot = player.pushVx * nx + player.pushVy * ny
      if pushDot > 0 then
        player.pushVx = player.pushVx - pushDot * nx
        player.pushVy = player.pushVy - pushDot * ny
      end
      local dashDot = (player.dashVx or 0) * nx + (player.dashVy or 0) * ny
      if dashDot > 0 then
        player.dashVx = (player.dashVx or 0) - dashDot * nx
        player.dashVy = (player.dashVy or 0) - dashDot * ny
      end
      arenaBounds.barrierHit = true
      arenaBounds.barrierAngle = math_atan2(pdy, pdx)
    end
  end

  player.lastStepX = player.x - prevStepX
  player.lastStepY = player.y - prevStepY

  if wasKaelPhasing then
    kaelUlt.traceKaelPhase(player.x, player.y, player.invisTimer <= 0, player.facing, player.isMoving)
  end

  groundCracks.updateGroundCraters(dt60)

  -- Note: when running inside Phase 2 main loop, projectiles.lua owns bullets & acidPuddles;
  -- only tick pulseRings here (and bullets/acidPuddles if sandboxFallback flag set).
  if optsFallback and bullets then
    -- handled by projectiles.lua in full game loop
  end

  if pulseRings then
    for i = #pulseRings, 1, -1 do
      local r = pulseRings[i]
      r.life = r.life - dt60
      if r.life <= 0 then
        table.remove(pulseRings, i)
      end
    end
  end
end

return M
