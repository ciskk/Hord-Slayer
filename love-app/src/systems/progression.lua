-- Persistent Meta-Progression, Save/Load (save_v1.json), Astrolabe Talents,
-- Bestiary (46 entries), Achievements (26 entries), Hero Records & Victory Evaluation.

local json = require("src.core.json")

local M = {}

local floor = math.floor
local max = math.max
local min = math.min

local SAVE_PATH = "save_v1.json"
local SAVE_DELAY = 1.5
local LOW_PRIO_SAVE_DELAY = 15.0

local talentsData = {}
local talentsById = {}
local achievementsData = {}
local achievementsById = {}
local heroUnlockMap = {
  MAGE = "hero_ignis",
  ROGUE = "hero_kael",
  BARBARIAN = "hero_kragdor",
  BERSERKER = "hero_kragdor",
  ALCHEMIST = "hero_valeria"
}
local bestiaryData = {}
local bestiaryById = {}
local itemsData = {}

local inMemoryOnly = false
local dirty = false
local urgentDirty = false
local deferCombatFlush = false
local lastSavedEncoded = nil
local flushTimer = 0
local store = nil

local function defaultStore()
  return {
    version = 1,
    gold = 0,
    talents = {},
    achievements = {},
    achievementsSeen = {},
    bestiary = {},
    bestiarySeen = {},
    seenBossIntros = {},
    lifetimeStats = {
      totalKills = 0,
      highestWave = 1,
      bossesDefeated = {},
      totalEvolutions = 0,
      runsPlayed = 0,
      totalChestsOpened = 0,
      maxSurvivalSeconds = 0,
      highestLevel = 1,
      highestScore = 0,
      singleRunMaxKills = 0,
      maxEvolvedWeaponsInRun = 0
    },
    heroRecords = {},
    bestRun = nil,
    settings = {
      language = "pt-BR",
      volume = 0.7,
      muted = false,
      joystickMode = "floating",
      graphicsQuality = "native",
      visualQuality = "medium"
    }
  }
end

local function loadJsonAsset(path)
  local raw = love.filesystem.read(path)
  assert(raw, "Missing progression asset: " .. path)
  return json.decode(raw)
end

local function normalizeStore(raw)
  local s = defaultStore()
  if type(raw) ~= "table" then return s end
  s.version = raw.version or 1
  s.gold = max(0, floor(tonumber(raw.gold) or 0))
  if type(raw.talents) == "table" then
    for k, v in pairs(raw.talents) do
      s.talents[k] = max(0, floor(tonumber(v) or 0))
    end
  end
  if type(raw.achievements) == "table" then
    for _, id in ipairs(raw.achievements) do
      s.achievements[#s.achievements + 1] = id
    end
  end
  if type(raw.achievementsSeen) == "table" then
    for _, id in ipairs(raw.achievementsSeen) do
      s.achievementsSeen[#s.achievementsSeen + 1] = id
    end
  end
  if type(raw.bestiary) == "table" then
    for k, v in pairs(raw.bestiary) do
      s.bestiary[k] = max(0, floor(tonumber(v) or 0))
    end
  end
  if type(raw.bestiarySeen) == "table" then
    for _, id in ipairs(raw.bestiarySeen) do
      s.bestiarySeen[#s.bestiarySeen + 1] = id
    end
  end
  if type(raw.seenBossIntros) == "table" then
    for _, bid in ipairs(raw.seenBossIntros) do
      s.seenBossIntros[#s.seenBossIntros + 1] = tonumber(bid) or bid
    end
  end
  if type(raw.lifetimeStats) == "table" then
    local ls = s.lifetimeStats
    local r = raw.lifetimeStats
    ls.totalKills = max(0, floor(tonumber(r.totalKills) or 0))
    ls.highestWave = max(1, floor(tonumber(r.highestWave) or 1))
    ls.totalEvolutions = max(0, floor(tonumber(r.totalEvolutions) or 0))
    ls.runsPlayed = max(0, floor(tonumber(r.runsPlayed) or 0))
    ls.totalChestsOpened = max(0, floor(tonumber(r.totalChestsOpened) or 0))
    ls.maxSurvivalSeconds = max(0, floor(tonumber(r.maxSurvivalSeconds) or 0))
    ls.highestLevel = max(1, floor(tonumber(r.highestLevel) or 1))
    ls.highestScore = max(0, floor(tonumber(r.highestScore) or 0))
    ls.singleRunMaxKills = max(0, floor(tonumber(r.singleRunMaxKills) or 0))
    ls.maxEvolvedWeaponsInRun = max(0, floor(tonumber(r.maxEvolvedWeaponsInRun) or 0))
    if type(r.bossesDefeated) == "table" then
      for _, bid in ipairs(r.bossesDefeated) do
        ls.bossesDefeated[#ls.bossesDefeated + 1] = tonumber(bid) or bid
      end
    end
  end
  if type(raw.heroRecords) == "table" then
    for k, r in pairs(raw.heroRecords) do
      if type(r) == "table" then
        s.heroRecords[k] = {
          runsPlayed = max(0, floor(tonumber(r.runsPlayed) or 0)),
          victories = max(0, floor(tonumber(r.victories) or 0)),
          maxKills = max(0, floor(tonumber(r.maxKills) or 0)),
          bestSeconds = max(0, floor(tonumber(r.bestSeconds) or 0)),
          maxLevel = max(1, floor(tonumber(r.maxLevel) or 1)),
          highestWave = max(1, floor(tonumber(r.highestWave) or 1))
        }
      end
    end
  end
  if type(raw.bestRun) == "table" then
    s.bestRun = raw.bestRun
  end
  if type(raw.settings) == "table" then
    local st = s.settings
    local rs = raw.settings
    if rs.language then st.language = rs.language end
    if rs.volume ~= nil then st.volume = max(0, min(1, tonumber(rs.volume) or 0.7)) end
    if rs.muted ~= nil then st.muted = not not rs.muted end
    if rs.joystickMode == "floating" or rs.joystickMode == "dynamic" then st.joystickMode = rs.joystickMode end
    if rs.graphicsQuality == "performance" or rs.graphicsQuality == "native" or rs.graphicsQuality == "high" then
      st.graphicsQuality = rs.graphicsQuality
    end
    if rs.visualQuality == "low" or rs.visualQuality == "medium" or rs.visualQuality == "high" then
      st.visualQuality = rs.visualQuality
    elseif rs.graphicsQuality == "performance" then
      st.visualQuality = "low"
    end
  end
  return s
end

local function hasValue(arr, val)
  if not arr then return false end
  for i = 1, #arr do
    if arr[i] == val then return true end
  end
  return false
end

local function addUnique(arr, val)
  if not hasValue(arr, val) then
    arr[#arr + 1] = val
    return true
  end
  return false
end

function M.init(opts)
  opts = opts or {}
  inMemoryOnly = not not opts.inMemoryOnly

  talentsData = loadJsonAsset("assets/data/talents.json")
  talentsById = {}
  for _, t in ipairs(talentsData) do
    talentsById[t.id] = t
  end

  local achRoot = loadJsonAsset("assets/data/achievements.json")
  heroUnlockMap = achRoot.heroUnlockMap or heroUnlockMap
  achievementsData = achRoot.achievements or {}
  achievementsById = {}
  for _, a in ipairs(achievementsData) do
    achievementsById[a.id] = a
  end

  bestiaryData = loadJsonAsset("assets/data/bestiary.json")
  bestiaryById = {}
  for _, b in ipairs(bestiaryData) do
    bestiaryById[b.id] = b
  end

  itemsData = loadJsonAsset("assets/data/items.json")

  local loadedStore = nil
  lastSavedEncoded = nil
  if not inMemoryOnly then
    for _, path in ipairs({ SAVE_PATH, "save_v1.bak" }) do
      if love.filesystem.getInfo(path) then
        local rawStr = love.filesystem.read(path)
        if rawStr and #rawStr > 0 then
          local ok, decoded = pcall(json.decode, rawStr)
          if ok and type(decoded) == "table" then
            loadedStore = normalizeStore(decoded)
            if path == SAVE_PATH then
              lastSavedEncoded = rawStr
            end
            break
          end
        end
      end
    end
  end
  store = loadedStore or defaultStore()

  dirty = false
  urgentDirty = false
  deferCombatFlush = false
  flushTimer = 0
  return M
end

function M.resetInMemory()
  store = defaultStore()
  dirty = false
  urgentDirty = false
  lastSavedEncoded = nil
  flushTimer = 0
end

function M.setDeferredCombatFlush(flag)
  deferCombatFlush = not not flag
end

function M.isDirty()
  return dirty
end

function M.markDirty()
  dirty = true
  urgentDirty = true
  if flushTimer <= 0 or flushTimer > SAVE_DELAY then
    flushTimer = SAVE_DELAY
  end
end

function M.markDirtyLowPriority()
  dirty = true
  if not deferCombatFlush then
    if flushTimer <= 0 then
      flushTimer = LOW_PRIO_SAVE_DELAY
    end
  end
end

function M.flush()
  dirty = false
  urgentDirty = false
  flushTimer = 0
  if inMemoryOnly or not store then return true end
  local encoded = json.encode(store)
  if not encoded or #encoded == 0 then return false end
  if encoded == lastSavedEncoded then return true end
  if lastSavedEncoded and #lastSavedEncoded > 0 then
    love.filesystem.write("save_v1.bak", lastSavedEncoded)
  end
  local ok = love.filesystem.write(SAVE_PATH, encoded)
  if ok then
    lastSavedEncoded = encoded
  end
  return not not ok
end

function M.update(dtSec)
  if dirty and not inMemoryOnly then
    if deferCombatFlush and not urgentDirty then
      return
    end
    flushTimer = flushTimer - (dtSec or 0)
    if flushTimer <= 0 then
      M.flush()
    end
  end
end

-- Gold & Settings
function M.getGold()
  return store and store.gold or 0
end

function M.addGold(amount, mult)
  if not store then return 0 end
  local gain = max(0, floor((tonumber(amount) or 0) * (mult or 1) + 0.5))
  if gain > 0 then
    store.gold = store.gold + gain
    M.markDirty()
  end
  return gain
end

function M.setGold(amount)
  if not store then return 0 end
  store.gold = max(0, floor((tonumber(amount) or 0) + 0.5))
  M.markDirty()
  return store.gold
end

function M.getSettings()
  return store.settings
end

function M.setSetting(key, value, deferFlush)
  if not store or not store.settings then return end
  store.settings[key] = value
  if deferFlush then
    M.markDirty()
  else
    M.flush()
  end
end

-- Talents (14 nodes across guerra, egide, destino)
function M.getTalents()
  return talentsData
end

function M.getTalent(id)
  return talentsById[id]
end

function M.getTalentLevel(id)
  return (store and store.talents and store.talents[id]) or 0
end

function M.getTalentCost(id, atLevel)
  local t = talentsById[id]
  if not t then return 0 end
  local lvl = atLevel ~= nil and atLevel or M.getTalentLevel(id)
  return floor((t.costBase or 50) * ((t.costScale or 1.0) ^ lvl))
end

function M.isTalentUnlocked(id)
  local t = talentsById[id]
  if not t then return false end
  if not t.parent then return true end
  return M.getTalentLevel(t.parent) >= 1
end

function M.canAffordTalent(id)
  local t = talentsById[id]
  if not t then return false end
  local lvl = M.getTalentLevel(id)
  if lvl >= (t.maxLvl or 1) then return false end
  if not M.isTalentUnlocked(id) then return false end
  return (store.gold or 0) >= M.getTalentCost(id, lvl)
end

function M.canAffordAnyMetaUpgrade()
  for _, t in ipairs(talentsData) do
    if M.canAffordTalent(t.id) then return true end
  end
  return false
end

function M.buyTalent(id, audioMod)
  if not M.canAffordTalent(id) then return false, M.getTalentLevel(id) end
  local lvl = M.getTalentLevel(id)
  local cost = M.getTalentCost(id, lvl)
  store.gold = store.gold - cost
  store.talents[id] = lvl + 1
  M.flush()
  if audioMod and audioMod.play then
    audioMod.play("card_select", 1.0, { noJitter = true })
  end
  return true, lvl + 1
end

function M.getTotalSpentGold()
  local total = 0
  for _, t in ipairs(talentsData) do
    local lvl = M.getTalentLevel(t.id)
    for l = 0, lvl - 1 do
      total = total + M.getTalentCost(t.id, l)
    end
  end
  return total
end

function M.resetMetaTree(audioMod)
  local refund = M.getTotalSpentGold()
  store.gold = (store.gold or 0) + refund
  store.talents = {}
  M.flush()
  if refund > 0 and audioMod and audioMod.play then
    audioMod.play("chest", 1.0, { noJitter = true })
  end
  return refund
end

function M.getMetaBonuses()
  local l = M.getTalentLevel
  return {
    damageMult = 1 + l("damage") * 0.05,
    critBonus = l("crit") * 0.02,
    cooldownReduction = l("cooldown") * 0.02,
    executeBonus = l("execute") * 0.08,
    hpMult = 1 + l("hp") * 0.04,
    armorBonus = l("armor") * 1,
    speedMult = 1 + l("speed") * 0.025,
    regenBonus = l("regen") * 0.5,
    phoenixRevives = l("phoenix") * 1,
    magnetBonus = l("magnet") * 20,
    goldMult = 1 + l("gold") * 0.05,
    xpMult = 1 + l("xp") * 0.04,
    rerolls = l("reroll"),
    doubleChestChance = l("transmute") * 0.25
  }
end

-- Bestiary (46 creatures)
function M.getBestiaryEntries()
  return bestiaryData
end

function M.getBestiaryEntry(id)
  return bestiaryById[id]
end

function M.getCreatureKills(id)
  return (store and store.bestiary and store.bestiary[id]) or 0
end

function M.isCreatureDiscovered(id)
  return M.getCreatureKills(id) > 0
end

function M.isCreatureLoreUnlocked(entryOrId)
  local entry = type(entryOrId) == "table" and entryOrId or bestiaryById[entryOrId]
  if not entry then return false end
  local kills = M.getCreatureKills(entry.id)
  if entry.category == "HORDE" then
    return kills >= 10
  end
  return kills >= 1
end

function M.recordCreatureKill(id)
  if not store or not id or not bestiaryById[id] then return end
  store.bestiary[id] = (store.bestiary[id] or 0) + 1
  M.markDirtyLowPriority()
end

function M.getDiscoveredBestiaryCount()
  local count = 0
  for _, e in ipairs(bestiaryData) do
    if M.getCreatureKills(e.id) > 0 then
      count = count + 1
    end
  end
  return count
end

function M.getTotalBestiaryKills()
  local total = 0
  for _, e in ipairs(bestiaryData) do
    total = total + M.getCreatureKills(e.id)
  end
  return total
end

function M.getUnseenBestiaryCount()
  local n = 0
  for _, e in ipairs(bestiaryData) do
    if M.getCreatureKills(e.id) > 0 and not hasValue(store.bestiarySeen, e.id) then
      n = n + 1
    end
  end
  return n
end

function M.markAllBestiarySeen()
  local changed = false
  for _, e in ipairs(bestiaryData) do
    if M.getCreatureKills(e.id) > 0 then
      if addUnique(store.bestiarySeen, e.id) then changed = true end
    end
  end
  if changed then M.flush() end
end

-- Achievements & Hero Unlocks
function M.getAchievements()
  return achievementsData
end

function M.getLifetimeStats()
  return store.lifetimeStats
end

function M.getHeroRecords()
  return store.heroRecords
end

function M.getHeroRecord(heroKey)
  return store.heroRecords[heroKey]
end

function M.getBestRun()
  return store.bestRun
end

function M.isAchievementUnlocked(id)
  return hasValue(store.achievements, id)
end

function M.isHeroUnlocked(heroKey)
  if heroKey == "KNIGHT" or not heroKey then return true end
  local achId = heroUnlockMap[heroKey]
  if not achId then return true end
  return M.isAchievementUnlocked(achId)
end

function M.getUnlockedHeroCount()
  local c = 0
  for _, hk in ipairs({ "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }) do
    if M.isHeroUnlocked(hk) then c = c + 1 end
  end
  return c
end

function M.getAchievementProgress(ach)
  local ls = store.lifetimeStats
  local bosses = ls.bossesDefeated or {}
  local id = ach.id
  local target = ach.target or 1
  local cur = 0

  if id == "hero_ignis" or id == "boss_vampire" then
    cur = hasValue(bosses, 1) and 1 or 0
  elseif id == "boss_sandworm" then
    cur = hasValue(bosses, 5) and 1 or 0
  elseif id == "hero_kael" or id == "boss_monolith" then
    cur = hasValue(bosses, 2) and 1 or 0
  elseif id == "boss_reaper" then
    cur = hasValue(bosses, 3) and 1 or 0
  elseif id == "abyss_conqueror" then
    cur = hasValue(bosses, 4) and 1 or 0
  elseif id == "all_bosses_slain" then
    local cnt = 0
    for bid = 1, 5 do
      if hasValue(bosses, bid) then cnt = cnt + 1 end
    end
    cur = cnt
  elseif id == "hero_kragdor" or id == "first_blood" or id == "kills_10k" or id == "kills_25k" then
    cur = ls.totalKills or 0
  elseif id == "hero_valeria" or id == "first_evolution" or id == "evolutions_10" then
    cur = ls.totalEvolutions or 0
  elseif id == "all_heroes_unlocked" then
    cur = M.getUnlockedHeroCount()
  elseif id == "single_run_kills_2k" then
    cur = ls.singleRunMaxKills or 0
  elseif id == "survive_10m" or id == "survive_15m" then
    cur = ls.maxSurvivalSeconds or 0
  elseif id == "wave_5_reached" then
    cur = ls.highestWave or 1
  elseif id == "max_weapons_evolved" then
    cur = ls.maxEvolvedWeaponsInRun or 0
  elseif id == "chests_opened_15" then
    cur = ls.totalChestsOpened or 0
  elseif id == "bestiary_15" or id == "bestiary_35" then
    cur = M.getDiscoveredBestiaryCount()
  elseif id == "reach_level_30" then
    cur = ls.highestLevel or 1
  elseif id == "score_100k" then
    cur = ls.highestScore or 0
  end

  local unlocked = M.isAchievementUnlocked(id) or cur >= target
  return {
    current = unlocked and max(cur, target) or min(cur, target),
    target = target,
    ratio = min(1, max(0, (unlocked and target or cur) / max(1, target))),
    unlocked = unlocked
  }
end

local isEvaluating = false

function M.evaluateAchievements(audioMod)
  if isEvaluating or not store then return {} end
  isEvaluating = true
  local newlyUnlocked = {}

  for _ = 1, 2 do
    local anyThisPass = false
    for _, ach in ipairs(achievementsData) do
      if not M.isAchievementUnlocked(ach.id) then
        local prog = M.getAchievementProgress(ach)
        if prog.current >= prog.target then
          store.achievements[#store.achievements + 1] = ach.id
          local reward = ach.rewardGold or 0
          if reward > 0 then
            store.gold = store.gold + reward
          end
          newlyUnlocked[#newlyUnlocked + 1] = ach
          anyThisPass = true
        end
      end
    end
    if not anyThisPass then break end
  end

  if #newlyUnlocked > 0 then
    M.markDirty()
    if audioMod and audioMod.play then
      audioMod.play("chest_rare", 1.0, { noJitter = true })
    end
  end

  isEvaluating = false
  return newlyUnlocked
end

function M.getUnseenAchievementsCount()
  local n = 0
  for _, id in ipairs(store.achievements or {}) do
    if not hasValue(store.achievementsSeen, id) then
      n = n + 1
    end
  end
  return n
end

function M.markAllAchievementsSeen()
  local changed = false
  for _, id in ipairs(store.achievements or {}) do
    if addUnique(store.achievementsSeen, id) then changed = true end
  end
  if changed then M.flush() end
end

-- Hero progression status badge
function M.getHeroStatusKey(heroKey)
  if not M.isHeroUnlocked(heroKey) then return "locked" end
  local rec = store.heroRecords[heroKey]
  if not rec then return "awake" end
  if (rec.victories or 0) >= 3 then return "legendary" end
  if (rec.victories or 0) > 0 then return "victorious" end
  if (rec.bestSeconds or 0) >= 600 then return "consecrated" end
  if (rec.bestSeconds or 0) >= 300 then return "veteran" end
  if (rec.runsPlayed or 0) > 0 then return "fighter" end
  return "awake"
end

function M.computeRunScore(summary)
  local kills = floor(summary.kills or 0)
  local secs = floor(summary.seconds or 0)
  local lvl = max(1, floor(summary.level or 1))
  local bosses = floor(summary.bossesCount or 0)
  local vic = summary.isVictory and 5000 or 0
  return kills * 10 + secs * 15 + (lvl - 1) * 200 + bosses * 1500 + vic
end

function M.evaluateVictory(summary)
  local kills = summary.kills or 0
  local secs = max(1, summary.seconds or 1)
  local evolved = summary.evolvedCount or 0
  local base = 50
  local kpm = kills / max(1, secs / 60)
  local combat = min(1, kpm / 100) * 20
  local agility = (secs <= 720) and 20 or max(0, 20 * (1 - (secs - 720) / 600))
  local evo = min(2, evolved) * 5
  local score = floor(base + combat + agility + evo + 0.5)
  local grade, stars, color, titleKey
  if score >= 95 then
    grade = "S+"
    stars = 5
    color = "#ffe2a0"
    titleKey = "match.rank.Splus"
  elseif score >= 85 then
    grade = "S"
    stars = 4
    color = "#ffd166"
    titleKey = "match.rank.S"
  elseif score >= 70 then
    grade = "A+"
    stars = 3
    color = "#7ee8cc"
    titleKey = "match.rank.Aplus"
  else
    grade = "A"
    stars = 2
    color = "#b5c8f5"
    titleKey = "match.rank.A"
  end
  return { score = score, grade = grade, stars = stars, color = color, titleKey = titleKey }
end

function M.recordRunProgress(delta, audioMod)
  if not store or not delta then return {} end
  local ls = store.lifetimeStats
  if delta.wave and delta.wave > ls.highestWave then
    ls.highestWave = delta.wave
  end
  if delta.bossDefeated then
    addUnique(ls.bossesDefeated, delta.bossDefeated)
  end
  if delta.chestOpened then
    ls.totalChestsOpened = ls.totalChestsOpened + 1
  end
  if delta.evolution then
    ls.totalEvolutions = ls.totalEvolutions + 1
  end
  if delta.goldDelta and delta.goldDelta > 0 then
    store.gold = store.gold + floor(delta.goldDelta + 0.5)
  end
  M.markDirty()
  return M.evaluateAchievements(audioMod)
end

function M.recordRunEnd(summary, audioMod)
  local ls = store.lifetimeStats
  local kills = max(0, floor(summary.kills or 0))
  local secs = max(0, floor(summary.seconds or 0))
  local level = max(1, floor(summary.level or 1))
  local wave = max(1, floor(summary.wave or 1))
  local evolvedCount = max(0, floor(summary.evolvedCount or 0))
  local heroKey = summary.heroKey or "KNIGHT"
  local isVictory = not not summary.isVictory

  ls.runsPlayed = ls.runsPlayed + 1
  ls.totalKills = ls.totalKills + kills
  if kills > ls.singleRunMaxKills then ls.singleRunMaxKills = kills end
  if secs > ls.maxSurvivalSeconds then ls.maxSurvivalSeconds = secs end
  if level > ls.highestLevel then ls.highestLevel = level end
  if wave > ls.highestWave then ls.highestWave = wave end
  if evolvedCount > ls.maxEvolvedWeaponsInRun then ls.maxEvolvedWeaponsInRun = evolvedCount end

  local bossesList = {}
  if type(summary.bossesDefeated) == "table" then
    for bId, v in pairs(summary.bossesDefeated) do
      if type(bId) == "number" and v then
        bossesList[#bossesList + 1] = bId
        addUnique(ls.bossesDefeated, bId)
      elseif type(v) == "number" then
        bossesList[#bossesList + 1] = v
        addUnique(ls.bossesDefeated, v)
      end
    end
  end
  if isVictory then
    addUnique(ls.bossesDefeated, 4)
    if not hasValue(bossesList, 4) then bossesList[#bossesList + 1] = 4 end
  end

  local rec = store.heroRecords[heroKey]
  if not rec then
    rec = { runsPlayed = 0, victories = 0, maxKills = 0, bestSeconds = 0, maxLevel = 1, highestWave = 1 }
    store.heroRecords[heroKey] = rec
  end
  rec.runsPlayed = rec.runsPlayed + 1
  if isVictory then rec.victories = rec.victories + 1 end
  if kills > rec.maxKills then rec.maxKills = kills end
  if secs > rec.bestSeconds then rec.bestSeconds = secs end
  if level > rec.maxLevel then rec.maxLevel = level end
  if wave > rec.highestWave then rec.highestWave = wave end

  local score = M.computeRunScore({
    kills = kills,
    seconds = secs,
    level = level,
    bossesCount = #bossesList,
    isVictory = isVictory
  })
  if score > ls.highestScore then ls.highestScore = score end

  local isNewRecord = (not store.bestRun) or score > (store.bestRun.score or 0)
  if isNewRecord then
    store.bestRun = {
      heroKey = heroKey,
      seconds = secs,
      kills = kills,
      level = level,
      wave = wave,
      souls = floor(summary.goldEarned or 0),
      weapons = summary.weapons or {},
      passives = summary.passives or {},
      bossesDefeatedCount = #bossesList,
      isVictory = isVictory,
      score = score,
      date = os.date("%d/%m/%Y")
    }
  end

  local runGold = max(0, floor(summary.goldEarned or 0))
  if runGold > 0 then
    store.gold = store.gold + runGold
  end

  local victoryBonus = 0
  if isVictory then
    victoryBonus = floor(1500 * (summary.goldMultiplier or 1.0) + 0.5)
    store.gold = store.gold + victoryBonus
  end

  local newlyUnlocked = M.evaluateAchievements(audioMod)
  local achGold = 0
  for _, a in ipairs(newlyUnlocked) do
    achGold = achGold + (a.rewardGold or 0)
  end

  M.flush()

  return {
    isNewRecord = isNewRecord,
    score = score,
    newlyUnlocked = newlyUnlocked,
    achievementGold = achGold,
    victoryBonus = victoryBonus,
    runGold = floor(summary.goldEarned or 0),
    totalGoldAwarded = floor(summary.goldEarned or 0) + victoryBonus + achGold,
    victoryRank = isVictory and M.evaluateVictory({ kills = kills, seconds = secs, evolvedCount = evolvedCount }) or nil
  }
end

-- Items & Synergies lookup
function M.getItemsData()
  return itemsData
end

-- Dev Sandbox Helpers (used by W+5 console & QA tests)
function M.devUnlockAll(audioMod)
  local ls = store.lifetimeStats
  ls.totalKills = max(ls.totalKills, 30000)
  ls.totalEvolutions = max(ls.totalEvolutions, 12)
  ls.totalChestsOpened = max(ls.totalChestsOpened, 20)
  ls.highestWave = max(ls.highestWave, 10)
  ls.highestLevel = max(ls.highestLevel, 35)
  ls.maxSurvivalSeconds = max(ls.maxSurvivalSeconds, 950)
  ls.singleRunMaxKills = max(ls.singleRunMaxKills, 2640)
  ls.runsPlayed = max(ls.runsPlayed, 12)
  ls.maxEvolvedWeaponsInRun = max(ls.maxEvolvedWeaponsInRun, 5)
  ls.highestScore = max(ls.highestScore, 184250)
  for i = 1, 5 do addUnique(ls.bossesDefeated, i) end
  M.devUnlockAllBestiary()
  local unlocked = M.evaluateAchievements(audioMod)
  M.flush()
  return unlocked
end

function M.devUnlockAllBestiary()
  for _, e in ipairs(bestiaryData) do
    store.bestiary[e.id] = max(store.bestiary[e.id] or 0, (e.category == "HORDE") and 15 or 2)
  end
  M.markDirty()
end

function M.devSeedMockBestRun()
  store.bestRun = {
    heroKey = "KNIGHT",
    seconds = 742,
    kills = 2640,
    level = 28,
    wave = 10,
    souls = 1840,
    date = "14/12/2026",
    weapons = {
      { type = "HAMMER", level = 4, evolved = true },
      { type = "AURA", level = 5, evolved = true },
      { type = "ORBITALS", level = 3, evolved = true }
    },
    passives = {
      { id = "dmg", value = 45, unit = "percent", signed = true },
      { id = "armor", value = 90, unit = "health", signed = true },
      { id = "wings", value = 4.1, unit = "speed", signed = true }
    },
    bossesDefeatedCount = 5,
    isVictory = true,
    score = 184250
  }
  store.heroRecords.KNIGHT = {
    runsPlayed = 4, victories = 2, maxKills = 2640, bestSeconds = 742, maxLevel = 28, highestWave = 10
  }
  store.heroRecords.MAGE = {
    runsPlayed = 3, victories = 1, maxKills = 1890, bestSeconds = 680, maxLevel = 24, highestWave = 10
  }
  store.heroRecords.ROGUE = {
    runsPlayed = 2, victories = 0, maxKills = 1120, bestSeconds = 495, maxLevel = 18, highestWave = 7
  }
  M.flush()
end

function M.devResetAchievements()
  store.achievements = {}
  store.achievementsSeen = {}
  store.lifetimeStats = {
    totalKills = 0,
    highestWave = 1,
    bossesDefeated = {},
    totalEvolutions = 0,
    runsPlayed = 0,
    totalChestsOpened = 0,
    maxSurvivalSeconds = 0,
    highestLevel = 1,
    highestScore = 0,
    singleRunMaxKills = 0,
    maxEvolvedWeaponsInRun = 0,
  }
  store.heroRecords = {}
  store.bestRun = nil
  M.flush()
end

function M.devResetBestiary()
  store.bestiary = {}
  store.bestiarySeen = {}
  M.flush()
end

function M.hasSeenBossIntro(bossId)
  if not store or not bossId then return false end
  if hasValue(store.seenBossIntros, bossId) then return true end
  local bosses = store.lifetimeStats and store.lifetimeStats.bossesDefeated
  if hasValue(bosses, bossId) then return true end
  return M.getCreatureKills("BOSS_" .. tostring(bossId)) > 0
end

function M.markBossIntroSeen(bossId)
  if not store or not bossId then return end
  if not store.seenBossIntros then store.seenBossIntros = {} end
  if addUnique(store.seenBossIntros, bossId) then
    M.markDirty()
  end
end

return M
