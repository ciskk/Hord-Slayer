-- Grimório de Conquistas & Santuário da Maior Jornada
-- PC / Desktop (viewW >= 720): Neo-Arcane 2.0 Chamfered Widescreen Redesign
-- Mobile (viewW < 720): Legacy layout preserved with data/i18n fixes.

local lg = love.graphics
local theme = require("src.ui.theme")
local widgets = require("src.ui.widgets")
local i18n = require("src.core.i18n")
local audio = require("src.core.audio")
local icons = require("src.ui.icons")
local vectorIcons = require("src.ui.vectorIcons")
local vg = require("src.render.vg")
local heroIndex = require("src.render.heroes.index")
local progression = require("src.systems.progression")
local csw = require("src.ui.screens.charSelectWidgets")
local cw = require("src.ui.screens.codexWidgets")

local M = {}

local max = math.max
local min = math.min
local abs = math.abs
local sin = math.sin
local cos = math.cos
local floor = math.floor
local ceil = math.ceil
local PI = math.pi

local TABS = { "JOURNEY", "ALL", "hero", "combat", "boss", "arsenal", "mastery" }
local CAT_TABS = { "ALL", "hero", "combat", "boss", "arsenal", "mastery" }
local SORT_ORDER = { "default", "progress", "reward", "tier" }
local STATUS_ORDER = { "all", "pending", "done" }
local HERO_ORDER = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }
local HERO_SHORT_NAME = {
  KNIGHT = "Roland",
  MAGE = "Ignis",
  ROGUE = "Kael",
  BARBARIAN = "Kragdor",
  ALCHEMIST = "Valéria",
}

local BOSS_ACH_MAP = {
  boss_vampire = 1,
  boss_sandworm = 5,
  boss_monolith = 2,
  boss_reaper = 3,
  abyss_conqueror = 4,
}

local TIER_RANK = {
  heroic = 1,
  legendary = 2,
  primordial = 3,
}

-- Tier palette (preserved for V22 unit assertions)
local TIER_COLORS = {
  heroic     = { 162/255, 155/255, 254/255 }, -- #a29bfe
  legendary  = { 255/255, 209/255, 102/255 }, -- #ffd166
  primordial = { 0/255,   245/255, 212/255 }, -- #00f5d4
}

local CAT_COLORS = {
  hero    = { 162/255, 155/255, 254/255 }, -- #a29bfe
  combat  = { 255/255, 118/255, 117/255 }, -- #ff7675
  boss    = { 255/255, 209/255, 102/255 }, -- #ffd166
  arsenal = { 0/255,   245/255, 212/255 }, -- #00f5d4
  mastery = { 192/255, 132/255, 252/255 }, -- #c084fc
}

local PASSIVE_THEME = {
  dmg           = { icon = "bolt",         col = { 255/255, 118/255, 117/255 } },
  armor         = { icon = "armor",        col = { 0/255,   245/255, 212/255 } },
  wings         = { icon = "wings",        col = { 116/255, 185/255, 255/255 } },
  frost_passive = { icon = "frost",        col = { 129/255, 236/255, 236/255 } },
  orbitals      = { icon = "orbitals",     col = { 255/255, 234/255, 167/255 } },
  aura          = { icon = "aura",         col = { 253/255, 203/255, 110/255 } },
  crit          = { icon = "crit",         col = { 253/255, 121/255, 168/255 } },
  haste         = { icon = "cooldown",     col = { 162/255, 155/255, 254/255 } },
  ult_cooldown  = { icon = "ult_cooldown", col = { 192/255, 132/255, 252/255 } },
  magnet        = { icon = "magnet",       col = { 250/255, 177/255, 160/255 } },
}

local BASE_WEAPON_CARD_ICONS = {
  HAMMER   = "hammer_crush",
  SWORD    = "sword_extra",
  STAFF    = "staff_projectiles",
  POTION   = "potion_volley",
  AXE      = "axe_extra",
  AURA     = "aura",
  ORBITALS = "orbitals",
}

local ARSENAL_SHOWCASE = {
  first_evolution     = { "evolved_sword" },
  evolutions_10       = { "evolved_staff", "evolved_hammer", "evolved_potion" },
  max_weapons_evolved = { "evolved_hammer", "evolved_aura", "evolved_orbitals" },
  chests_opened_15    = { "soul_transmutation" },
}

local COL_WHITE  = { 1, 1, 1 }
local COL_CYAN   = { 0/255,   245/255, 212/255 }
local COL_GOLD   = { 255/255, 209/255, 102/255 }
local COL_LAV    = { 162/255, 155/255, 254/255 }
local COL_PURPLE = { 192/255, 132/255, 252/255 }
local COL_GREEN  = { 46/255,  204/255, 113/255 }
local COL_RUBY   = { 255/255, 71/255,  87/255  }
local COL_RUBY_L = { 255/255, 118/255, 117/255 }
local COL_AMBER  = { 243/255, 156/255, 18/255  }
local COL_MUTED  = { 148/255, 163/255, 184/255 }
local COL_DIM    = { 100/255, 116/255, 139/255 }
local COL_SLATE  = { 203/255, 213/255, 225/255 }
local COL_TEXT   = { 241/255, 245/255, 249/255 }
local COL_BODY   = { 216/255, 226/255, 238/255 }

-- Deterministic subtle chamber motes (zero per-frame alloc)
local CHAMBER_MOTES = {}
do
  local seed = 913741
  local function rnd()
    seed = (seed * 1664525 + 1013904223) % 4294967296
    return seed / 4294967296
  end
  for i = 1, 18 do
    CHAMBER_MOTES[i] = {
      u = (rnd() - 0.5) * 1.9,
      phase = rnd(),
      speed = 0.14 + rnd() * 0.24,
      size = 1.2 + rnd() * 1.9,
      maxH = 0.35 + rnd() * 0.45,
    }
  end
end

-- Reusable scratch buffers to keep draw loops allocation-free
local _workList = {}
local _progById = {}
local _tabWidths = {}
local _heroColors = {}
for _, hk in ipairs(HERO_ORDER) do
  local r, g, b = theme.hexToRgb(theme.HERO_COLORS[hk] or "#f1c40f", 1)
  _heroColors[hk] = { r, g, b }
end

local activeTab = "JOURNEY"
local lastAchTab = "ALL"
local sortMode = "default"     -- "default" | "progress" | "reward" | "tier"
local statusFilter = "all"     -- "all" | "pending" | "done"
local selectedAchId = "hero_ignis"
local listScroll, listMaxScroll = 0, 0
local dossierScroll, dossierMaxScroll = 0, 0
local journeyScroll, journeyMaxScroll = 0, 0
local scrollToSelected = false
local tarotFacing = 1
local achHeroFacing = 1
local clock = 0
local deterministicTime = nil
local lastMouseX, lastMouseY = 0, 0
local listBox = { x = 0, y = 0, w = 200, h = 200 }
local dossierBox = { x = 0, y = 0, w = 0, h = 0 }
local stageBox = { x = 0, y = 0, w = 0, h = 0 }
local pointerId = nil
local pointerMode = nil
local pointerStartX, pointerStartY = 0, 0
local pointerLastX, pointerLastY = 0, 0
local pointerDragMoved = 0
local stageSwipeDx = 0
local isMobileList = false
local onCloseCb = nil

local function curClock()
  return deterministicTime ~= nil and deterministicTime or clock
end

local function inRect(r, x, y)
  return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

local function stripStars(s)
  if type(s) ~= "string" then return "" end
  return (s:gsub("✦", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function firstPart(s)
  if type(s) ~= "string" then return "" end
  return (s:match("^([^,]+)") or s):gsub("^%s+", ""):gsub("%s+$", "")
end

local function printAutoFit(font, text, x, y, maxW, r, g, b, a, align)
  lg.setFont(font)
  lg.setColor(r, g, b, a or 1)
  local rw = font:getWidth(text)
  if rw > maxW and maxW > 8 then
    local sx = maxW / rw
    local drawX = x
    if align == "center" then drawX = x + (maxW - rw * sx) * 0.5
    elseif align == "right" then drawX = x + maxW - rw * sx end
    lg.print(text, drawX, y, 0, sx, 1)
  else
    lg.printf(text, x, y, maxW, align or "left")
  end
end

local function trFallback(key, fb)
  local v = i18n.t(key)
  if v and v ~= key then return v end
  return fb
end

function M.getTierColor(tierId)
  return TIER_COLORS[tierId] or TIER_COLORS.heroic
end

function M.setDeterministicTime(t)
  deterministicTime = t
  if t ~= nil then clock = t end
end

function M.setOnClose(cb)
  onCloseCb = cb
end

function M.selectAchievement(id)
  if selectedAchId ~= id then
    selectedAchId = id
    dossierScroll = 0
    achHeroFacing = 1
  end
  scrollToSelected = true
end

function M.open(initialTab)
  progression.markAllAchievementsSeen()
  activeTab = initialTab or "JOURNEY"
  if activeTab ~= "JOURNEY" then
    lastAchTab = activeTab
  end
  listScroll = 0
  dossierScroll = 0
  journeyScroll = 0
  scrollToSelected = false
  tarotFacing = 1
  achHeroFacing = 1
  if activeTab ~= "JOURNEY" then
    local list = progression.getAchievements()
    if list[1] then selectedAchId = list[1].id end
  end
end

function M.update(dt)
  if deterministicTime == nil then
    clock = clock + dt
  end
end

local function buildFilteredAchievements()
  local all = progression.getAchievements()
  local n = 0
  for i = 1, #all do
    local a = all[i]
    local prog = progression.getAchievementProgress(a)
    _progById[a.id] = prog
    local catOk = (activeTab == "ALL") or (a.category == activeTab)
    local stOk = (statusFilter == "all")
      or (statusFilter == "done" and prog.unlocked)
      or (statusFilter == "pending" and not prog.unlocked)
    if catOk and stOk then
      n = n + 1
      _workList[n] = a
    end
  end
  for i = n + 1, #_workList do
    _workList[i] = nil
  end

  if sortMode == "progress" then
    table.sort(_workList, function(a, b)
      local pa, pb = _progById[a.id], _progById[b.id]
      if pa.unlocked ~= pb.unlocked then return not pa.unlocked end
      if pa.ratio ~= pb.ratio then return pa.ratio > pb.ratio end
      return (a.rewardGold or 0) > (b.rewardGold or 0)
    end)
  elseif sortMode == "reward" then
    table.sort(_workList, function(a, b)
      local ra, rb = (a.rewardGold or 0), (b.rewardGold or 0)
      if ra ~= rb then return ra > rb end
      return a.id < b.id
    end)
  elseif sortMode == "tier" then
    table.sort(_workList, function(a, b)
      local ta, tb = (TIER_RANK[a.tierId] or 1), (TIER_RANK[b.tierId] or 1)
      if ta ~= tb then return ta > tb end
      return (a.rewardGold or 0) > (b.rewardGold or 0)
    end)
  end

  return _workList
end

local function tabLabel(id)
  if id == "JOURNEY" then return i18n.t("contentUI.greatestJourney")
  elseif id == "ALL" then return i18n.t("contentUI.allAchievements", { value1 = #progression.getAchievements() })
  elseif id == "hero" then return i18n.t("contentUI.heroes", { value1 = 5 })
  elseif id == "combat" then return i18n.t("contentUI.combatCount", { value1 = 6 })
  elseif id == "boss" then
    local bossAchN = 0
    for _, a in ipairs(progression.getAchievements()) do
      if a.category == "boss" then bossAchN = bossAchN + 1 end
    end
    return i18n.t("contentUI.bosses", { value1 = bossAchN })
  elseif id == "arsenal" then return i18n.t("contentUI.arsenalCount", { value1 = 4 })
  elseif id == "mastery" then return i18n.t("contentUI.codexCount", { value1 = 4 })
  end
  return id
end

local function catShort(cat)
  if cat == "hero" then return i18n.t("contentUI.hero")
  elseif cat == "combat" then return i18n.t("contentUI.combat")
  elseif cat == "boss" then return i18n.t("contentUI.boss")
  elseif cat == "arsenal" then return i18n.t("contentUI.arsenal")
  else return i18n.t("contentUI.codex") end
end

local function catFull(cat)
  if cat == "hero" then return i18n.t("contentUI.championAwakening")
  elseif cat == "combat" then return i18n.t("contentUI.combatFeat")
  elseif cat == "boss" then return i18n.t("contentUI.bossPurification")
  elseif cat == "arsenal" then return i18n.t("contentUI.arsenalTransmutation")
  else return i18n.t("contentUI.destinyCodex") end
end

local function tierLabel(tierId)
  local key = "content.tiers." .. tostring(tierId or "heroic")
  local val = i18n.t(key)
  if val and val ~= key then return theme.utf8Upper(val) end
  return theme.utf8Upper(i18n.t("contentUI.heroic"))
end

local function sortLabel(mode)
  if mode == "progress" then return theme.utf8Upper(trFallback("contentUI.sortProgress", "PROGRESSO"))
  elseif mode == "reward" then return theme.utf8Upper(trFallback("contentUI.sortReward", "RECOMPENSA"))
  elseif mode == "tier" then return theme.utf8Upper(trFallback("contentUI.sortTier", "TIER"))
  else return theme.utf8Upper(trFallback("contentUI.sortDefault", "PADRÃO")) end
end

local function statusFilterLabel(st)
  if st == "pending" then return theme.utf8Upper(trFallback("contentUI.filterPending", "PENDENTES"))
  elseif st == "done" then return theme.utf8Upper(trFallback("contentUI.filterDone", "CONCLUÍDAS"))
  else return theme.utf8Upper(trFallback("contentUI.filterAll", "TODAS")) end
end

local function formatAchievementRequirement(ach, prog)
  local id = ach.id
  local target = prog.target or ach.target or 1
  if id == "survive_10m" or id == "survive_15m" then
    return theme.formatClock(target)
  elseif id == "hero_ignis" or id == "boss_vampire" or id == "boss_sandworm" or id == "hero_kael" or id == "boss_monolith" or id == "boss_reaper" or id == "abyss_conqueror" then
    return tostring(target) .. " " .. trFallback("contentUI.unitBoss", "Chefe")
  elseif id == "all_bosses_slain" then
    return tostring(target) .. " " .. trFallback("contentUI.unitBosses", "Chefes")
  elseif id == "all_heroes_unlocked" then
    return tostring(target) .. " " .. trFallback("contentUI.unitHeroes", "Heróis")
  elseif id == "hero_kragdor" or id == "first_blood" or id == "kills_10k" or id == "kills_25k" or id == "single_run_kills_2k" then
    return i18n.formatNumber(target) .. " " .. trFallback("contentUI.unitKills", "Abates")
  elseif id == "hero_valeria" or id == "first_evolution" or id == "evolutions_10" or id == "max_weapons_evolved" then
    return tostring(target) .. " " .. trFallback(target == 1 and "contentUI.unitFusion" or "contentUI.unitFusions", target == 1 and "Fusão" or "Fusões")
  elseif id == "chests_opened_15" then
    return tostring(target) .. " " .. trFallback("contentUI.unitChests", "Baús")
  elseif id == "bestiary_15" or id == "bestiary_35" then
    return tostring(target) .. " " .. trFallback("contentUI.unitSpecimens", "Espécimes")
  elseif id == "wave_5_reached" then
    return i18n.t("contentUI.wave", { value1 = target })
  elseif id == "reach_level_30" then
    return i18n.t("contentUI.level", { value1 = target })
  elseif id == "score_100k" then
    return i18n.formatNumber(target) .. " " .. i18n.t("contentUI.points")
  end
  return i18n.formatNumber(target)
end

local function formatAchievementFraction(ach, prog)
  local id = ach.id
  local cur = prog.current or 0
  local target = prog.target or ach.target or 1
  if id == "survive_10m" or id == "survive_15m" then
    return theme.formatClock(cur) .. " / " .. theme.formatClock(target)
  end
  return i18n.formatNumber(cur) .. " / " .. i18n.formatNumber(target)
end

-- Resolve evolved weapon name, vector fallback icon, and HD 192x192 card_icons.png key
local function resolveSavedWeapon(w)
  local wType = tostring(w.type or w.id or "HAMMER")
  local wUpper = wType:upper()
  local itemsData = progression.getItemsData and progression.getItemsData() or nil
  local iconKey = wType:lower()
  if itemsData and itemsData.weaponIcons then
    iconKey = itemsData.weaponIcons[wUpper] or iconKey
  end
  local cardIconKey = w.evolved and ("evolved_" .. wType:lower()) or (BASE_WEAPON_CARD_ICONS[wUpper] or wType:lower())
  if w.evolved and itemsData and itemsData.synergies then
    for _, syn in ipairs(itemsData.synergies) do
      if tostring(syn.weaponId):upper() == wUpper then
        local evoKey = "evolutions." .. tostring(syn.id) .. ".name"
        local evoName = i18n.t(evoKey)
        if evoName and evoName ~= evoKey then
          return evoName, iconKey, cardIconKey
        end
      end
    end
  end
  local baseKey = "items." .. theme.itemKey(wType) .. ".name"
  local baseName = i18n.t(baseKey)
  return (baseName ~= baseKey and baseName) or w.name or wType, iconKey, cardIconKey
end

-- Resolve passive name, localized bonus string (detail > value > count), and HD card_icons.png key
local function resolveSavedPassive(p)
  if type(p) == "table" then
    local pid = tostring(p.id or "dmg")
    local nameKey = "items." .. theme.itemKey(pid) .. ".name"
    local nm = i18n.t(nameKey)
    if nm == nameKey then nm = p.name or pid end
    local valStr = ""
    if type(p.detail) == "string" and p.detail ~= "" then
      valStr = p.detail
    elseif p.value ~= nil then
      local num = (p.signed and p.value >= 0 and "+" or "") .. i18n.formatNumber(p.value)
      valStr = i18n.t("content.savedValue." .. tostring(p.unit or "number"), { value = num })
    elseif p.count ~= nil then
      valStr = i18n.t("contentUI.level", { value1 = p.count })
    end
    return pid, nm, valStr, pid
  elseif type(p) == "string" then
    return "dmg", p, "", "dmg"
  end
  return "dmg", tostring(p), "", "dmg"
end

local function closeScreen()
  audio.play("click", 0.50, { noJitter = true })
  if onCloseCb then onCloseCb() end
end

local function cycleSortMode()
  local idx = 1
  for i, m in ipairs(SORT_ORDER) do
    if m == sortMode then idx = i; break end
  end
  sortMode = SORT_ORDER[(idx % #SORT_ORDER) + 1]
  listScroll = 0
  dossierScroll = 0
  scrollToSelected = true
  audio.play("click", 0.55, { noJitter = true })
end

local function cycleStatusFilter()
  local idx = 1
  for i, s in ipairs(STATUS_ORDER) do
    if s == statusFilter then idx = i; break end
  end
  statusFilter = STATUS_ORDER[(idx % #STATUS_ORDER) + 1]
  listScroll = 0
  dossierScroll = 0
  scrollToSelected = true
  audio.play("click", 0.55, { noJitter = true })
end

local function stepTab(delta)
  local idx = 1
  for i, t in ipairs(TABS) do
    if t == activeTab then idx = i; break end
  end
  idx = ((idx - 1 + delta) % #TABS) + 1
  activeTab = TABS[idx]
  if activeTab ~= "JOURNEY" then
    lastAchTab = activeTab
  end
  listScroll = 0
  dossierScroll = 0
  journeyScroll = 0
  scrollToSelected = true
  audio.play("click", 0.55, { noJitter = true })
end

local function stepAchievement(delta)
  if activeTab == "JOURNEY" then return end
  local list = buildFilteredAchievements()
  if #list == 0 then return end
  local idx = 1
  for i, a in ipairs(list) do
    if a.id == selectedAchId then idx = i; break end
  end
  idx = ((idx - 1 + delta) % #list) + 1
  selectedAchId = list[idx].id
  dossierScroll = 0
  achHeroFacing = 1
  scrollToSelected = true
  audio.play("click", 0.45, { noJitter = true })
end

local function drawRotateButton(id, x, y, w, h, cut, accentCol, S, onClick)
  local hit = widgets.registerRect(id, x, y, w, h, onClick)
  local f = theme.font("cinzel", max(8.5, 7.6 * S), 800)
  local flipLbl = theme.utf8Upper(i18n.t("characterSelect.rotate"))
  if hit.hovered then
    lg.setColor(20/255, 32/255, 52/255, 0.90)
  else
    lg.setColor(8/255, 14/255, 26/255, 0.86)
  end
  theme.drawChamferRect("fill", x, y, w, h, cut)
  if hit.hovered then
    lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.86)
  else
    lg.setColor(1, 1, 1, 0.22)
  end
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", x, y, w, h, cut)
  local iconCol = hit.hovered and COL_WHITE or COL_SLATE
  vectorIcons.drawNavIcon("pose_rotate", x + floor(11 * S + 0.5), y + h * 0.5, floor(10.5 * S + 0.5), iconCol, 1)
  lg.setFont(f)
  lg.setColor(iconCol[1], iconCol[2], iconCol[3], 1)
  lg.print(flipLbl, x + floor(20 * S + 0.5), y + (h - f:getHeight()) * 0.5)
end

-- ============================================================================
-- DESKTOP 2.0: CHAMBER ARTWORK FOR CONSECRATION ALTAR
-- ============================================================================
local function drawAchievementChamberVisual(selAch, prog, px, py, pw, ph, S, tm, opts)
  local function sc(v) return floor(v * S + 0.5) end
  local isCompact = opts and opts.compact == true
  local cx = px + pw * 0.5
  local cy = py + ph * (isCompact and 0.57 or 0.62)
  local tc = M.getTierColor(selAch.tierId)
  local accentR, accentG, accentB = tc[1], tc[2], tc[3]
  if selAch.heroKey and _heroColors[selAch.heroKey] then
    local hc = _heroColors[selAch.heroKey]
    accentR, accentG, accentB = hc[1], hc[2], hc[3]
  elseif BOSS_ACH_MAP[selAch.id] and theme.BOSS_COLORS[BOSS_ACH_MAP[selAch.id]] then
    accentR, accentG, accentB = theme.hexToRgb(theme.BOSS_COLORS[BOSS_ACH_MAP[selAch.id]], 1)
  end

  local cut = sc(8)
  vg.push()
  vg.setIdentity()
  vg.clip(function()
    vg.beginPath()
    vg.moveTo(px + cut, py); vg.lineTo(px + pw - cut, py); vg.lineTo(px + pw, py + cut)
    vg.lineTo(px + pw, py + ph - cut); vg.lineTo(px + pw - cut, py + ph); vg.lineTo(px + cut, py + ph)
    vg.lineTo(px, py + ph - cut); vg.lineTo(px, py + cut); vg.closePath()
  end, function()
    cw.GRAD_PREVIEW_ACH.x0, cw.GRAD_PREVIEW_ACH.y0, cw.GRAD_PREVIEW_ACH.r0 = cx, py + ph * 0.50, 0
    cw.GRAD_PREVIEW_ACH.x1, cw.GRAD_PREVIEW_ACH.y1, cw.GRAD_PREVIEW_ACH.r1 = cx, py + ph * 0.50, max(pw, ph) * 0.72
    vg.setFillGradient(cw.GRAD_PREVIEW_ACH)
    vg.fillRect(px, py, pw, ph)
    vg.setFillGradient(nil)

    cw.GRAD_CHAMBER_NEBULA.x0, cw.GRAD_CHAMBER_NEBULA.y0, cw.GRAD_CHAMBER_NEBULA.r0 = cx, py + ph * 0.28, 0
    cw.GRAD_CHAMBER_NEBULA.x1, cw.GRAD_CHAMBER_NEBULA.y1, cw.GRAD_CHAMBER_NEBULA.r1 = cx, py + ph * 0.28, max(pw * 0.45, ph * 0.55)
    vg.setFillGradient(cw.GRAD_CHAMBER_NEBULA)
    vg.fillRect(px, py, pw, ph)
    vg.setFillGradient(nil)

    cw.drawGothicArches(px, py, pw, ph, cx)
  end)
  vg.pop()

  local clipped = theme.setSafeScissor(px + 2, py + 2, pw - 4, ph - 4)
  if clipped then
    local pulseMul = 0.85 + 0.15 * sin(tm * 1.8)
    local gr, gg, gb = prog.unlocked and accentR or COL_LAV[1], prog.unlocked and accentG or COL_LAV[2], prog.unlocked and accentB or COL_LAV[3]
    cw.drawSoftChamberGlow(cx, py + ph * 0.44, max(sc(110), ph * 0.52), gr, gg, gb, pulseMul)

    -- 2-tier sculpted basalt pedestal shared with Bestiary/Tarot
    local rx = isCompact and min(pw * 0.28, sc(94)) or min(pw * 0.22, sc(118))
    local ry = rx * 0.27
    lg.setColor(gr, gg, gb, 0.10)
    lg.ellipse("fill", cx, cy + sc(4), rx * 1.28, ry * 1.32, 44)
    lg.setColor(11/255, 16/255, 25/255, 1)
    lg.ellipse("fill", cx, cy + sc(6), rx * 1.06, ry * 1.08, 44)
    lg.setColor(44/255, 56/255, 72/255, 0.90)
    lg.setLineWidth(1.6)
    lg.ellipse("line", cx, cy + sc(6), rx * 1.06, ry * 1.08, 44)
    lg.setColor(19/255, 26/255, 38/255, 1)
    lg.ellipse("fill", cx, cy, rx, ry, 44)
    lg.setColor(gr, gg, gb, prog.unlocked and 0.58 or 0.34)
    lg.setLineWidth(1.3)
    lg.ellipse("line", cx, cy, rx, ry, 44)

    -- Perspective dashed runic ring
    vg.push()
    vg.setIdentity()
    vg.translate(cx, cy)
    vg.scale(1, 0.27)
    vg.rotate(tm * 0.75)
    vg.setLineDash({ 8, 12 })
    vg.setLineDashOffset(0)
    vg.setStrokeColor(gr, gg, gb, prog.unlocked and 0.62 or 0.34)
    vg.setLineWidth(1.4)
    vg.strokeCircle(0, 0, rx * 0.82, 44)
    vg.setLineDash(nil)
    vg.pop()

    -- Subtle floating motes
    local spanY = ph * 0.58
    for i = 1, #CHAMBER_MOTES do
      local m = CHAMBER_MOTES[i]
      local p = (m.phase + tm * m.speed * 0.55) % 1
      local my = cy + sc(2) - p * spanY * m.maxH * 1.35
      local ma = max(0, sin(p * PI) * (prog.unlocked and 0.62 or 0.30))
      lg.setColor(gr, gg, gb, ma)
      lg.rectangle("fill", cx + m.u * rx * 1.45, my, m.size * S, m.size * S)
    end

    local bossId = BOSS_ACH_MAP[selAch.id]
    local arsenalIcons = ARSENAL_SHOWCASE[selAch.id]

    if selAch.heroKey then
      -- Live procedural hero on pedestal
      local hScale = isCompact and max(1.85, min(2.85, ph / 82)) or max(2.2, min(4.3, ph / 76))
      local bob = sin(tm * 2.8) * (isCompact and 1.6 or 2.0)
      lg.setColor(0, 0, 0, 0.56)
      lg.ellipse("fill", cx, cy - sc(1), max(sc(18), rx * 0.36), max(sc(5), ry * 0.34), 24)
      heroIndex.renderHeroModel(selAch.heroKey, {
        x = cx,
        y = cy - hScale * (isCompact and 13.8 or 14.5) + bob,
        facing = achHeroFacing,
        scale = hScale,
        tFrame = tm * 60,
        evolvedHammer = prog.unlocked,
        evolvedPotion = prog.unlocked,
        showShadow = false,
      })
      if not prog.unlocked then
        lg.setColor(6/255, 8/255, 16/255, 0.48)
        lg.rectangle("fill", px, py, pw, ph)
        vectorIcons.drawNavIcon("lock", cx, py + ph * 0.44, sc(26), COL_MUTED, 0.88)
      end

    elseif selAch.id == "all_heroes_unlocked" then
      -- 5 hero emblems in a gentle arc around the primordial crown
      local arcR = min(pw * 0.28, ph * 0.34, sc(142))
      local arcCy = py + ph * 0.48
      for i = 1, #HERO_ORDER do
        local hk = HERO_ORDER[i]
        local unlocked = progression.isHeroUnlocked(hk)
        local ang = -PI * 0.82 + (i - 1) * (PI * 0.64 / 4)
        local ex = cx + cos(ang) * arcR
        local ey = arcCy + sin(ang) * arcR * 0.68
        local hc = _heroColors[hk]
        local sz = sc(40)
        lg.setColor(8/255, 12/255, 22/255, 0.90)
        theme.drawChamferRect("fill", ex - sz * 0.5, ey - sz * 0.5, sz, sz, sc(7))
        lg.setColor(unlocked and hc[1] or COL_DIM[1], unlocked and hc[2] or COL_DIM[2], unlocked and hc[3] or COL_DIM[3], unlocked and 0.85 or 0.30)
        lg.setLineWidth(unlocked and 1.3 or 1.0)
        theme.drawChamferRect("line", ex - sz * 0.5, ey - sz * 0.5, sz, sz, sc(7))
        vectorIcons.drawHeroEmblem(hk, ex, ey, sc(22), unlocked and hc or COL_DIM, unlocked and 1 or 0.42)
      end
      local centerSz = sc(54)
      lg.setColor(6/255, 10/255, 20/255, 0.94)
      theme.drawChamferRect("fill", cx - centerSz * 0.5, arcCy - sc(4) - centerSz * 0.5, centerSz, centerSz, sc(10))
      lg.setColor(gr, gg, gb, 0.90)
      lg.setLineWidth(1.5)
      theme.drawChamferRect("line", cx - centerSz * 0.5, arcCy - sc(4) - centerSz * 0.5, centerSz, centerSz, sc(10))
      cw.drawIcon("boss_crown", cx, arcCy - sc(4), sc(28), prog.unlocked and COL_CYAN or COL_MUTED, 1)

    elseif bossId then
      if prog.unlocked then
        cw.drawBossChamberPreview(bossId, cx, cy, pw * 0.92, ph * 0.88, 1, tm)
      else
        cw.drawHornedSilhouette(cx, cy - sc(4), max(0.95, min(1.55, ph / 195)), tm, nil, true)
      end

    elseif selAch.id == "all_bosses_slain" then
      local ls = progression.getLifetimeStats()
      local defeated = ls.bossesDefeated or {}
      local rowY = py + ph * (isCompact and 0.30 or 0.42)
      local bossOrder = { 1, 5, 2, 3, 4 }
      local stepX = min(sc(isCompact and 62 or 74), pw * (isCompact and 0.17 or 0.145))
      local boxSz = sc(isCompact and 38 or 44)
      for idx = 1, #bossOrder do
        local bId = bossOrder[idx]
        local isDef = false
        for i = 1, #defeated do
          if defeated[i] == bId then isDef = true; break end
        end
        local bx = cx + (idx - 3) * stepX
        local br, bg, bb = theme.hexToRgb(theme.BOSS_COLORS[bId] or "#c084fc", 1)
        lg.setColor(8/255, 12/255, 22/255, 0.90)
        theme.drawChamferRect("fill", bx - boxSz * 0.5, rowY - boxSz * 0.5, boxSz, boxSz, sc(8))
        if isDef then
          lg.setColor(br, bg, bb, 0.88)
          lg.setLineWidth(1.4)
        else
          lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.30)
          lg.setLineWidth(1.0)
        end
        theme.drawChamferRect("line", bx - boxSz * 0.5, rowY - boxSz * 0.5, boxSz, boxSz, sc(8))
        cw.drawIcon("boss_crown", bx, rowY, sc(isCompact and 19 or 22), isDef and { br, bg, bb } or COL_DIM, isDef and 1 or 0.38)
      end
      local trY = isCompact and (cy - sc(2)) or (cy - sc(14))
      cw.drawIcon("trophy", cx, trY, sc(isCompact and 26 or 30), prog.unlocked and COL_GOLD or COL_MUTED, 1)

    elseif arsenalIcons then
      local nIcons = #arsenalIcons
      local mainY = py + ph * 0.41 + sin(tm * 2.1) * sc(2.5)
      if nIcons == 1 then
        local sz = min(sc(104), ph * 0.44)
        local sock = sz + sc(16)
        lg.setColor(8/255, 12/255, 22/255, 0.86)
        theme.drawChamferRect("fill", cx - sock * 0.5, mainY - sock * 0.5, sock, sock, sc(12))
        lg.setColor(gr, gg, gb, prog.unlocked and 0.78 or 0.34)
        lg.setLineWidth(1.4)
        theme.drawChamferRect("line", cx - sock * 0.5, mainY - sock * 0.5, sock, sock, sc(12))
        icons.drawCard(arsenalIcons[1], cx, mainY, sz, 1, 1, 1, prog.unlocked and 1 or 0.45)
      else
        local stepX = min(sc(96), pw * 0.19)
        local baseSz = min(sc(72), ph * 0.31)
        for i = 1, nIcons do
          local off = i - (nIcons + 1) * 0.5
          local ix = cx + off * stepX
          local iy = mainY + (abs(off) > 0.2 and sc(8) or -sc(8))
          local sz = abs(off) > 0.2 and baseSz * 0.88 or baseSz * 1.06
          local sock = sz + sc(12)
          lg.setColor(8/255, 12/255, 22/255, 0.88)
          theme.drawChamferRect("fill", ix - sock * 0.5, iy - sock * 0.5, sock, sock, sc(10))
          lg.setColor(gr, gg, gb, (abs(off) > 0.2 and 0.46 or 0.82) * (prog.unlocked and 1 or 0.45))
          lg.setLineWidth(abs(off) > 0.2 and 1.1 or 1.4)
          theme.drawChamferRect("line", ix - sock * 0.5, iy - sock * 0.5, sock, sock, sc(10))
          icons.drawCard(arsenalIcons[i], ix, iy, sz, 1, 1, 1, prog.unlocked and 1 or 0.45)
        end
      end

    else
      -- Octagonal chamfered reliquary with fine filigree & enlarged crisp vector icon
      local relY = py + ph * 0.41 + sin(tm * 2.0) * sc(2.0)
      local relSz = min(sc(92), ph * 0.38)
      local outerSz = relSz + sc(16)
      lg.setColor(gr, gg, gb, prog.unlocked and 0.24 or 0.12)
      lg.setLineWidth(1.0)
      theme.drawChamferRect("line", cx - outerSz * 0.5, relY - outerSz * 0.5, outerSz, outerSz, sc(20))
      lg.setColor(8/255, 12/255, 24/255, 0.92)
      theme.drawChamferRect("fill", cx - relSz * 0.5, relY - relSz * 0.5, relSz, relSz, sc(16))
      lg.setColor(gr, gg, gb, prog.unlocked and 0.92 or 0.42)
      lg.setLineWidth(1.8)
      theme.drawChamferRect("line", cx - relSz * 0.5, relY - relSz * 0.5, relSz, relSz, sc(16))
      cw.drawIcon(selAch.icon or "trophy", cx, relY, sc(42), prog.unlocked and tc or COL_MUTED, prog.unlocked and 1 or 0.72)
    end

    -- Bottom identity scrim so monumental title + description read crisply
    local scrimH = floor(min(ph * (isCompact and 0.48 or 0.44), sc(isCompact and 100 or 126)) + 0.5)
    vg.push()
    vg.setIdentity()
    cw.GRAD_CHAMBER_SCRIM.x0, cw.GRAD_CHAMBER_SCRIM.y0 = cx, py + ph - scrimH
    cw.GRAD_CHAMBER_SCRIM.x1, cw.GRAD_CHAMBER_SCRIM.y1 = cx, py + ph
    vg.setFillGradient(cw.GRAD_CHAMBER_SCRIM)
    vg.fillRect(px, py + ph - scrimH, pw, scrimH)
    vg.setFillGradient(nil)
    vg.pop()
  end
  theme.setSafeScissor()

  -- Crisp chamfered outer + subtle inner filigree border
  lg.setColor(accentR, accentG, accentB, prog.unlocked and 0.48 or 0.28)
  lg.setLineWidth(1.3)
  theme.drawChamferRect("line", px, py, pw, ph, cut)
  lg.setColor(1, 1, 1, 0.07)
  lg.setLineWidth(0.9)
  theme.drawChamferRect("line", px + 3, py + 3, pw - 6, ph - 6, max(4, cut - 3))
  lg.setLineWidth(1)
end

-- ============================================================================
-- DESKTOP 2.0: JOURNEY MONUMENT (Tarot Card + 3-Band Bento Sanctuary)
-- ============================================================================
local function drawJourneyDesktop(bx, by, bw, bh, S, tm)
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(9, v * S) end

  local best = progression.getBestRun()
  local ls = progression.getLifetimeStats()
  local pCut = sc(10)

  -- Empty state
  if not best then
    lg.setColor(0, 0, 0, 0.50)
    theme.drawChamferRect("fill", bx, by + 5, bw, bh, pCut)
    lg.setColor(9/255, 14/255, 26/255, 0.90)
    theme.drawChamferRect("fill", bx, by, bw, bh, pCut)
    lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.28)
    lg.setLineWidth(1.2)
    theme.drawChamferRect("line", bx, by, bw, bh, pCut)
    csw.drawFadeRule(bx + sc(40), by + 1.5, bw - sc(80), COL_LAV, "center", 0.85)
    vg.push()
    vg.setIdentity()
    cw.drawGothicArches(bx, by, bw, bh, bx + bw * 0.5)
    vg.pop()
    local cx, cy = bx + bw * 0.5, by + bh * 0.41
    cw.drawSoftChamberGlow(cx, cy, sc(110), COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.85)
    local sockSz = sc(64)
    lg.setColor(12/255, 16/255, 28/255, 0.92)
    theme.drawChamferRect("fill", cx - sockSz * 0.5, cy - sockSz * 0.5, sockSz, sockSz, sc(12))
    lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.45)
    theme.drawChamferRect("line", cx - sockSz * 0.5, cy - sockSz * 0.5, sockSz, sockSz, sc(12))
    cw.drawIcon("trophy", cx, cy, sc(28), COL_MUTED, 0.92)
    lg.setFont(theme.font("cinzel", fs(9.5), 800))
    lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.95)
    lg.printf(theme.utf8Upper(i18n.t("contentUI.monument")), bx + sc(40), cy + sc(46), bw - sc(80), "center")
    lg.setFont(theme.font("deco", fs(20), 900))
    lg.setColor(COL_TEXT[1], COL_TEXT[2], COL_TEXT[3], 0.96)
    lg.printf(theme.utf8Upper(i18n.t("contentUI.noChronicle")), bx + sc(40), cy + sc(66), bw - sc(80), "center")
    theme.drawWrappedText(i18n.t("contentUI.chronicleHint"), bx + bw * 0.22, cy + sc(102), bw * 0.56, theme.font("outfit", fs(12), 400), COL_MUTED, "center", 3)
    return
  end

  local isVic = not not best.isVictory
  local frameCol = isVic and COL_GOLD or COL_RUBY_L
  local hk = best.heroKey or "KNIGHT"
  local hc = _heroColors[hk] or COL_GOLD
  local cDef = heroIndex.getCharacter(hk)

  local colGap = sc(14)
  local tW = floor(min(sc(420), max(sc(310), bw * 0.305)))
  local rX = bx + tW + colGap
  local rW = bw - tW - colGap

  -- ==========================================================================
  -- LEFT COLUMN: MONUMENTAL TAROT CARD (Single chamfered frame — zero nesting)
  -- ==========================================================================
  lg.setColor(0, 0, 0, 0.54)
  theme.drawChamferRect("fill", bx, by + 5, tW, bh, pCut)
  lg.setColor(10/255, 13/255, 24/255, 0.94)
  theme.drawChamferRect("fill", bx, by, tW, bh, pCut)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.62)
  lg.setLineWidth(1.5)
  theme.drawChamferRect("line", bx, by, tW, bh, pCut)
  csw.drawFadeRule(bx + sc(26), by + 1.5, tW - sc(52), frameCol, "center", 0.92)
  lg.setLineWidth(1)

  -- Subtle corner 4-point stars
  csw.drawStar4(bx + sc(14), by + sc(14), sc(4.2), frameCol, 0.88)
  csw.drawStar4(bx + tW - sc(14), by + sc(14), sc(4.2), frameCol, 0.88)
  csw.drawStar4(bx + sc(14), by + bh - sc(14), sc(4.2), frameCol, 0.88)
  csw.drawStar4(bx + tW - sc(14), by + bh - sc(14), sc(4.2), frameCol, 0.88)

  local tPad = sc(16)
  local heroName = theme.utf8Upper(cDef.name or hk)
  local heroTitle = i18n.t("heroes." .. hk .. ".title")
  local eyF = theme.font("cinzel", fs(7.8), 800)
  local eyTxt = theme.utf8Upper(stripStars(i18n.t("contentUI.supremeCodex")))
  lg.setFont(eyF)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.88)
  lg.printf(eyTxt, bx + tPad, by + sc(15), tW - tPad * 2, "center")

  local tnF = theme.font("deco", fs(22), 900)
  theme.drawShadowedText(heroName, bx + tPad, by + sc(30), tW - tPad * 2, tnF, { hc[1], hc[2], hc[3], 1 }, "center", {
    tracking = 1.0 * S,
    dropShadow = { dx = 2, dy = 2, alpha = 0.88 },
    glow = { color = hc, radius = 2.5, alpha = 0.24, passes = 4 },
  })

  local tsF = theme.font("italic", fs(11.6), 400)
  lg.setFont(tsF)
  lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.92)
  lg.printf(heroTitle, bx + tPad, by + sc(30) + tnF:getHeight() + sc(2), tW - tPad * 2, "center")

  local winTop = by + sc(30) + tnF:getHeight() + tsF:getHeight() + sc(14)
  local quoteH = sc(38)
  local winH = max(sc(180), by + bh - quoteH - sc(8) - winTop)
  cw.drawTarotPedestal(bx + tPad, winTop, tW - tPad * 2, winH, hk, isVic, tm, {
    heroStage = true,
    chamferCut = sc(8),
    facing = tarotFacing,
  })

  -- Discrete Rotate button inside top-right of Tarot stage
  local rotF = theme.font("cinzel", max(8.5, 7.6 * S), 800)
  local rotLbl = theme.utf8Upper(i18n.t("characterSelect.rotate"))
  local rotW = sc(20) + rotF:getWidth(rotLbl) + sc(12)
  local rotH = sc(23)
  drawRotateButton("ach_tarot_flip", bx + tW - tPad - rotW - sc(10), winTop + sc(10), rotW, rotH, sc(4), frameCol, S, function()
    tarotFacing = -tarotFacing
    audio.play("click", 0.45, { noJitter = true })
  end)

  local qTxt = "“" .. (isVic and i18n.t("contentUI.victoryQuote") or i18n.t("contentUI.defeatQuote")) .. "”"
  local qF = theme.font("italic", fs(11.2), 400)
  printAutoFit(qF, qTxt, bx + tPad, winTop + winH + sc(12), tW - tPad * 2, COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.94, "center")

  -- ==========================================================================
  -- RIGHT COLUMN: 3-BAND BENTO SANCTUARY (zero dead space in 720p & 1080p!)
  -- ==========================================================================
  local bandGap = sc(12)
  local b1H = floor(bh * 0.34)
  local b2H = floor(bh * 0.35)
  local b3H = bh - b1H - b2H - bandGap * 2
  local b1Y = by
  local b2Y = b1Y + b1H + bandGap
  local b3Y = b2Y + b2H + bandGap

  -- BAND 1: Header + 3x2 Metrics Grid
  lg.setColor(0, 0, 0, 0.50)
  theme.drawChamferRect("fill", rX, b1Y + 4, rW, b1H, pCut)
  lg.setColor(9/255, 14/255, 26/255, 0.92)
  theme.drawChamferRect("fill", rX, b1Y, rW, b1H, pCut)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.32)
  lg.setLineWidth(1.2)
  theme.drawChamferRect("line", rX, b1Y, rW, b1H, pCut)
  csw.drawFadeRule(rX + sc(22), b1Y + 1.5, rW - sc(44), frameCol, "center", 0.90)

  local pad = sc(14)
  local pulseG = 0.72 + 0.28 * sin(tm * 2.5)
  local hdrRowY = b1Y + sc(12)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.32 * pulseG)
  lg.circle("fill", rX + pad + sc(4), hdrRowY + sc(11), sc(7.5), 14)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 1)
  lg.circle("fill", rX + pad + sc(4), hdrRowY + sc(11), sc(3.8), 14)
  local mhF = theme.font("cinzel", fs(12.6), 900)
  lg.setFont(mhF)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 1)
  lg.print(theme.utf8Upper(i18n.t("contentUI.monument")), rX + pad + sc(16), hdrRowY + sc(11) - mhF:getHeight() * 0.5)

  -- Right side of Band 1 header: Fate badge + passive recorded date (only if best.date exists!)
  local fateTxt = theme.utf8Upper(isVic and i18n.t("content.record.victory") or i18n.t("content.record.defeat"))
  local fF = theme.font("cinzel", fs(9.8), 900)
  local fW = sc(12) + sc(13) + sc(6) + fF:getWidth(fateTxt) + sc(12)
  local fH = sc(24)
  local fX = rX + rW - pad - fW
  local fY = hdrRowY + sc(11) - fH * 0.5
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.18)
  theme.drawChamferRect("fill", fX, fY, fW, fH, sc(4))
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.88)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", fX, fY, fW, fH, sc(4))
  cw.drawIcon(isVic and "boss_crown" or "skull", fX + sc(14), fY + fH * 0.5, sc(12), frameCol, 1)
  lg.setFont(fF)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 1)
  lg.print(fateTxt, fX + sc(25), fY + (fH - fF:getHeight()) * 0.5)

  if type(best.date) == "string" and best.date ~= "" then
    local dTxt = i18n.t("contentUI.recordedOn", { value1 = best.date })
    local dF = theme.font("outfit", fs(10.0), 500)
    local dW = dF:getWidth(dTxt)
    local dX = fX - sc(16) - dW
    cw.drawIcon("timer", dX - sc(9), fY + fH * 0.5, sc(11), COL_LAV, 0.90)
    lg.setFont(dF)
    lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.96)
    lg.print(dTxt, dX, fY + (fH - dF:getHeight()) * 0.5)
  end

  local divY = b1Y + sc(42)
  lg.setColor(1, 1, 1, 0.09)
  lg.line(rX + pad, divY, rX + rW - pad, divY)

  local mGap = sc(10)
  local gridTop = divY + sc(10)
  local gridH = b1Y + b1H - pad - gridTop
  local mW = (rW - pad * 2 - mGap * 2) / 3
  local mH = (gridH - mGap) * 0.5
  local mlF = theme.font("outfit", fs(8.0), 800)
  local mvHeroF = theme.font("cinzel", fs(18.5), 900)
  local mvF = theme.font("mono", fs(15.2), 700)
  local uf = theme.font("outfit", fs(8.4), 800)

  local function drawMetricCell(ci, ri, icon, lbl, val, unit, vCol, bgCol, isHero)
    local px = rX + pad + ci * (mW + mGap)
    local py = gridTop + ri * (mH + mGap)
    local cCut = sc(6)
    if isHero then
      cw.fillLinearRoundRect(px, py, mW, mH, 6, cw.GRAD_SCORE_PILL)
      lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.62)
      lg.setLineWidth(1.2)
      theme.drawChamferRect("line", px, py, mW, mH, cCut)
    else
      lg.setColor(12/255, 17/255, 30/255, 0.88)
      theme.drawChamferRect("fill", px, py, mW, mH, cCut)
      lg.setColor(1, 1, 1, 0.12)
      lg.setLineWidth(1.0)
      theme.drawChamferRect("line", px, py, mW, mH, cCut)
    end
    local ibSz = min(sc(38), mH - sc(16))
    local ibX, ibY = px + sc(11), py + (mH - ibSz) * 0.5
    lg.setColor(bgCol[1], bgCol[2], bgCol[3], 0.14)
    theme.drawChamferRect("fill", ibX, ibY, ibSz, ibSz, sc(5))
    lg.setColor(bgCol[1], bgCol[2], bgCol[3], 0.42)
    theme.drawChamferRect("line", ibX, ibY, ibSz, ibSz, sc(5))
    cw.drawIcon(icon, ibX + ibSz * 0.5, ibY + ibSz * 0.5, ibSz * 0.44, bgCol, 1)

    local tx = ibX + ibSz + sc(11)
    local availW = (px + mW - sc(10)) - tx
    local lblY = py + (mH - (mlF:getHeight() + (isHero and mvHeroF:getHeight() or mvF:getHeight()) + sc(2))) * 0.5
    printAutoFit(mlF, theme.utf8Upper(lbl), tx, lblY, availW, isHero and COL_GOLD[1] or COL_MUTED[1], isHero and COL_GOLD[2] or COL_MUTED[2], isHero and COL_GOLD[3] or COL_MUTED[3], 0.96, "left")
    local valFont = isHero and mvHeroF or mvF
    local valY = lblY + mlF:getHeight() + sc(2)
    if unit then
      local uw = uf:getWidth(unit) + sc(5)
      printAutoFit(valFont, val, tx, valY, max(20, availW - uw), vCol[1], vCol[2], vCol[3], 1, "left")
      local vw = min(availW - uw, valFont:getWidth(val))
      lg.setFont(uf)
      lg.setColor(212/255, 175/255, 55/255, 0.92)
      lg.print(unit, tx + vw + sc(5), valY + valFont:getHeight() - uf:getHeight() - sc(2))
    else
      printAutoFit(valFont, val, tx, valY, availW, vCol[1], vCol[2], vCol[3], 1, "left")
    end
  end

  drawMetricCell(0, 0, "trophy",      i18n.t("contentUI.legendScore"),    i18n.formatNumber(best.score or 0), i18n.t("contentUI.points"), COL_GOLD, COL_GOLD, true)
  drawMetricCell(1, 0, "timer",       i18n.t("contentUI.survival"),       theme.formatClock(best.seconds or 0), nil, COL_TEXT, COL_AMBER, false)
  drawMetricCell(2, 0, "wave_swords", i18n.t("contentUI.highestHorde"),   i18n.t("wave.title", { number = best.wave or 1 }), nil, COL_CYAN, COL_CYAN, false)
  drawMetricCell(0, 1, "skull",       i18n.t("contentUI.totalKills"),     i18n.formatNumber(best.kills or 0), nil, COL_RUBY_L, COL_RUBY, false)
  drawMetricCell(1, 1, "sparkle",     i18n.t("contentUI.ascension"),      i18n.t("contentUI.level", { value1 = best.level or 1 }), nil, COL_PURPLE, COL_PURPLE, false)
  drawMetricCell(2, 1, "soul_coin",   i18n.t("contentUI.soulsCollected"), "+" .. i18n.formatNumber(best.souls or 0), nil, COL_GOLD, COL_GOLD, false)

  -- Helper for chamfered section card with left accent bar
  local function drawSectionCard(cx, cy, w, h, accentCol, iconKind, titleStr)
    local cCut = sc(8)
    lg.setColor(0, 0, 0, 0.45)
    theme.drawChamferRect("fill", cx, cy + 4, w, h, cCut)
    lg.setColor(10/255, 16/255, 30/255, 0.88)
    theme.drawChamferRect("fill", cx, cy, w, h, cCut)
    lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.28)
    lg.setLineWidth(1.1)
    theme.drawChamferRect("line", cx, cy, w, h, cCut)
    lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.86)
    lg.rectangle("fill", cx, cy + cCut + 1, 3, max(8, h - (cCut + 1) * 2))
    cw.drawIcon(iconKind, cx + sc(18), cy + sc(17), sc(12.5), accentCol, 1)
    local hf = theme.font("cinzel", fs(9.2), 900)
    printAutoFit(hf, theme.utf8Upper(titleStr), cx + sc(30), cy + sc(17) - hf:getHeight() * 0.5, w - sc(42), COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.98, "left")
    lg.setColor(1, 1, 1, 0.08)
    lg.line(cx + sc(12), cy + sc(31), cx + w - sc(12), cy + sc(31))
  end

  -- BAND 2: Build Consagrada (Arsenal 52% | Bênçãos 48%)
  local b2LeftW = floor((rW - bandGap) * 0.52)
  local b2RightW = rW - bandGap - b2LeftW
  local b2RightX = rX + b2LeftW + bandGap

  drawSectionCard(rX, b2Y, b2LeftW, b2H, COL_GOLD, "sword", i18n.t("contentUI.arsenalConsecrated"))
  local weaps = best.weapons or {}
  local wAreaX, wAreaY = rX + sc(12), b2Y + sc(39)
  local wAreaW, wAreaH = b2LeftW - sc(24), b2H - sc(49)
  if #weaps == 0 then
    lg.setFont(theme.font("italic", fs(10.5), 400))
    lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
    lg.printf(i18n.t("contentUI.noWeapons"), wAreaX, wAreaY + wAreaH * 0.35, wAreaW, "center")
  elseif theme.setSafeScissor(wAreaX - 1, wAreaY - 1, wAreaW + 2, wAreaH + 2) then
    local cols = (#weaps == 1) and 1 or 2
    local gapW = sc(8)
    local slotW = (wAreaW - (cols - 1) * gapW) / cols
    local slotH = min(sc(52), max(sc(40), (wAreaH - gapW * 2) / max(1, min(3, ceil(#weaps / cols)))))
    local wnF = theme.font("cinzel", fs(9.4), 800)
    local wlF = theme.font("outfit", fs(8.4), 600)
    local ftF = theme.font("outfit", fs(7.2), 800)
    local fusTxt = theme.utf8Upper(i18n.t("contentUI.fusion"))
    for i = 1, #weaps do
      local w = weaps[i]
      local ci = (i - 1) % cols
      local ri = floor((i - 1) / cols)
      local sx = wAreaX + ci * (slotW + gapW)
      local sy = wAreaY + ri * (slotH + gapW)
      if sy > wAreaY + wAreaH then break end
      local wName, _, cardKey = resolveSavedWeapon(w)
      local isEvo = not not w.evolved
      if isEvo then
        cw.fillLinearRoundRect(sx, sy, slotW, slotH, 6, cw.GRAD_WPN_EVO)
        lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.80)
      else
        lg.setColor(12/255, 16/255, 28/255, 0.90)
        theme.drawChamferRect("fill", sx, sy, slotW, slotH, sc(5))
        lg.setColor(1, 1, 1, 0.14)
      end
      lg.setLineWidth(1.0)
      theme.drawChamferRect("line", sx, sy, slotW, slotH, sc(5))

      local icSz = min(sc(34), slotH - sc(12))
      local ixW, iyW = sx + sc(8), sy + (slotH - icSz) * 0.5
      lg.setColor(5/255, 7/255, 14/255, 0.90)
      theme.drawChamferRect("fill", ixW, iyW, icSz, icSz, sc(4))
      lg.setColor(isEvo and COL_GOLD[1] or 1, isEvo and COL_GOLD[2] or 1, isEvo and COL_GOLD[3] or 1, isEvo and 0.78 or 0.14)
      theme.drawChamferRect("line", ixW, iyW, icSz, icSz, sc(4))
      icons.drawCard(cardKey, ixW + icSz * 0.5, iyW + icSz * 0.5, icSz * 0.86, 1, 1, 1, 1)

      local txW = ixW + icSz + sc(8)
      local maxTW = (sx + slotW - sc(8)) - txW
      printAutoFit(wnF, theme.utf8Upper(wName), txW, sy + sc(7), maxTW, COL_TEXT[1], COL_TEXT[2], COL_TEXT[3], 0.98, "left")
      local lvlTxt = i18n.t("contentUI.level", { value1 = w.level or 1 })
      lg.setFont(wlF)
      lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.95)
      lg.print(lvlTxt, txW, sy + slotH - wlF:getHeight() - sc(7))
      if isEvo then
        local fW2 = sc(10) + ftF:getWidth(fusTxt) + sc(8)
        local fx = txW + wlF:getWidth(lvlTxt) + sc(6)
        local fy = sy + slotH - sc(19)
        if fx + fW2 <= sx + slotW - sc(6) then
          lg.setColor(241/255, 196/255, 15/255, 0.20)
          theme.drawChamferRect("fill", fx, fy, fW2, sc(14), sc(3))
          lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.52)
          theme.drawChamferRect("line", fx, fy, fW2, sc(14), sc(3))
          csw.drawStar4(fx + sc(7), fy + sc(7), sc(2.8), COL_GOLD, 1)
          lg.setFont(ftF)
          lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
          lg.print(fusTxt, fx + sc(13), fy + (sc(14) - ftF:getHeight()) * 0.5)
        end
      end
    end
    theme.setSafeScissor()
  end

  local passives = best.passives or {}
  drawSectionCard(b2RightX, b2Y, b2RightW, b2H, COL_CYAN, "sparkle", i18n.t("contentUI.activeTransmutations", { value1 = #passives }))
  local pAreaX, pAreaY = b2RightX + sc(12), b2Y + sc(39)
  local pAreaW, pAreaH = b2RightW - sc(24), b2H - sc(49)
  if #passives == 0 then
    lg.setFont(theme.font("italic", fs(10.5), 400))
    lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
    lg.printf(i18n.t("contentUI.noCollectedBlessings"), pAreaX, pAreaY + pAreaH * 0.35, pAreaW, "center")
  elseif theme.setSafeScissor(pAreaX - 1, pAreaY - 1, pAreaW + 2, pAreaH + 2) then
    local pCols = 2
    local pGap = sc(7)
    local chipW = (pAreaW - pGap) * 0.5
    local chipH = min(sc(38), max(sc(30), (pAreaH - pGap * 3) / 4))
    local pnF = theme.font("outfit", fs(9.2), 600)
    local pvF = theme.font("mono", fs(8.6), 700)
    for i = 1, #passives do
      local ci = (i - 1) % pCols
      local ri = floor((i - 1) / pCols)
      local px = pAreaX + ci * (chipW + pGap)
      local py = pAreaY + ri * (chipH + pGap)
      if py + chipH > pAreaY + pAreaH + 2 then break end
      local pid, pName, pVal, pCardKey = resolveSavedPassive(passives[i])
      local pt = PASSIVE_THEME[pid] or PASSIVE_THEME.dmg
      lg.setColor(12/255, 16/255, 28/255, 0.88)
      theme.drawChamferRect("fill", px, py, chipW, chipH, sc(5))
      lg.setColor(pt.col[1], pt.col[2], pt.col[3], 0.36)
      lg.setLineWidth(1.0)
      theme.drawChamferRect("line", px, py, chipW, chipH, sc(5))

      local icSz = min(sc(22), chipH - sc(8))
      icons.drawCard(pCardKey, px + sc(8) + icSz * 0.5, py + chipH * 0.5, icSz, 1, 1, 1, 1)

      local valW = (pVal ~= "") and (pvF:getWidth(pVal) + sc(10)) or 0
      local nameX = px + sc(13) + icSz
      local maxNW = max(sc(30), (px + chipW - sc(8) - (valW > 0 and (valW + sc(5)) or 0)) - nameX)
      printAutoFit(pnF, pName, nameX, py + (chipH - pnF:getHeight()) * 0.5, maxNW, COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.98, "left")

      if valW > 0 then
        local vx = px + chipW - sc(6) - valW
        local vh = max(sc(18), chipH - sc(10))
        local vy = py + (chipH - vh) * 0.5
        lg.setColor(241/255, 196/255, 15/255, 0.14)
        theme.drawChamferRect("fill", vx, vy, valW, vh, sc(3))
        lg.setFont(pvF)
        lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
        lg.printf(pVal, vx, vy + (vh - pvF:getHeight()) * 0.5, valW, "center")
      end
    end
    theme.setSafeScissor()
  end

  -- BAND 3: Legado da Conta (Marcos Históricos 48% | Panteão dos Campeões 52%)
  local b3LeftW = floor((rW - bandGap) * 0.48)
  local b3RightW = rW - bandGap - b3LeftW
  local b3RightX = rX + b3LeftW + bandGap

  drawSectionCard(rX, b3Y, b3LeftW, b3H, COL_LAV, "keystone", i18n.t("contentUI.milestones"))
  local lAreaX, lAreaY = rX + sc(12), b3Y + sc(39)
  local lAreaW, lAreaH = b3LeftW - sc(24), b3H - sc(49)
  local lGap = sc(7)
  local lcW = (lAreaW - lGap * 2) / 3
  local lcH = (lAreaH - lGap) * 0.5
  local llF = theme.font("outfit", fs(7.6), 800)
  local lvF = theme.font("mono", fs(13.2), 700)

  local function drawMilestoneCell(ci, ri, lbl, val, vCol)
    local cx = lAreaX + ci * (lcW + lGap)
    local cy = lAreaY + ri * (lcH + lGap)
    lg.setColor(7/255, 11/255, 22/255, 0.80)
    theme.drawChamferRect("fill", cx, cy, lcW, lcH, sc(5))
    lg.setColor(1, 1, 1, 0.08)
    theme.drawChamferRect("line", cx, cy, lcW, lcH, sc(5))
    local cleanLbl = theme.utf8Upper(tostring(lbl):gsub(":%s*$", ""))
    local blockH = llF:getHeight() + lvF:getHeight() + sc(2)
    local ty = cy + (lcH - blockH) * 0.5
    printAutoFit(llF, cleanLbl, cx + sc(6), ty, lcW - sc(12), COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.94, "center")
    printAutoFit(lvF, val, cx + sc(6), ty + llF:getHeight() + sc(2), lcW - sc(12), vCol[1], vCol[2], vCol[3], 1, "center")
  end

  drawMilestoneCell(0, 0, i18n.t("contentUI.totalKills"),      i18n.formatNumber(ls.totalKills or 0),        COL_RUBY_L)
  drawMilestoneCell(1, 0, i18n.t("contentUI.maxKills"),        i18n.formatNumber(ls.singleRunMaxKills or 0), COL_RUBY)
  drawMilestoneCell(2, 0, i18n.t("contentUI.timeRecord"),      theme.formatClock(ls.maxSurvivalSeconds or 0), COL_AMBER)
  drawMilestoneCell(0, 1, i18n.t("contentUI.openedChests"),    i18n.formatNumber(ls.totalChestsOpened or 0), COL_GOLD)
  drawMilestoneCell(1, 1, trFallback("contentUI.totalEvolutions", "FUSÕES"), i18n.formatNumber(ls.totalEvolutions or 0), COL_CYAN)
  drawMilestoneCell(2, 1, trFallback("contentUI.runsPlayed", "PARTIDAS"),    i18n.formatNumber(ls.runsPlayed or 0),      COL_LAV)

  -- Right: Panteão dos Campeões (5 hero record mini-columns)
  drawSectionCard(b3RightX, b3Y, b3RightW, b3H, COL_PURPLE, "boss_crown", trFallback("contentUI.heroPantheon", "PANTEÃO DOS CAMPEÕES"))
  local pntX, pntY = b3RightX + sc(10), b3Y + sc(39)
  local pntW, pntH = b3RightW - sc(20), b3H - sc(49)
  local hGap = sc(6)
  local hColW = (pntW - hGap * 4) / 5
  local hnF = theme.font("cinzel", fs(8.2), 800)
  local hsF = theme.font("mono", fs(8.0), 700)
  local htF = theme.font("outfit", fs(7.6), 600)

  for i = 1, #HERO_ORDER do
    local hk2 = HERO_ORDER[i]
    local hx = pntX + (i - 1) * (hColW + hGap)
    local hUnlocked = progression.isHeroUnlocked(hk2)
    local rec = progression.getHeroRecord(hk2)
    local hasRuns = rec and (rec.runsPlayed or 0) > 0
    local hCol = _heroColors[hk2]

    lg.setColor(hasRuns and 12/255 or 7/255, hasRuns and 17/255 or 10/255, hasRuns and 30/255 or 18/255, hasRuns and 0.90 or 0.62)
    theme.drawChamferRect("fill", hx, pntY, hColW, pntH, sc(5))
    if hasRuns then
      lg.setColor(hCol[1], hCol[2], hCol[3], (rec.victories or 0) > 0 and 0.56 or 0.28)
    else
      lg.setColor(1, 1, 1, hUnlocked and 0.10 or 0.06)
    end
    lg.setLineWidth(1.0)
    theme.drawChamferRect("line", hx, pntY, hColW, pntH, sc(5))

    local hCx = hx + hColW * 0.5
    local emY = pntY + pntH * 0.27
    local emSz = min(sc(22), pntH * 0.24)
    if hUnlocked then
      vectorIcons.drawHeroEmblem(hk2, hCx, emY, emSz, hasRuns and hCol or COL_MUTED, hasRuns and 1 or 0.52)
    else
      vectorIcons.drawNavIcon("lock", hCx, emY, emSz * 0.80, COL_DIM, 0.72)
    end

    printAutoFit(hnF, theme.utf8Upper(HERO_SHORT_NAME[hk2]), hx + sc(4), pntY + pntH * 0.48, hColW - sc(8), hUnlocked and (hasRuns and COL_TEXT[1] or COL_MUTED[1]) or COL_DIM[1], hUnlocked and (hasRuns and COL_TEXT[2] or COL_MUTED[2]) or COL_DIM[2], hUnlocked and (hasRuns and COL_TEXT[3] or COL_MUTED[3]) or COL_DIM[3], 1, "center")

    if hasRuns then
      if (rec.victories or 0) > 0 then
        local vStr = i18n.t("contentUI.victoriesShort", { value1 = rec.victories })
        if vStr == "contentUI.victoriesShort" then vStr = tostring(rec.victories) .. "V" end
        printAutoFit(hsF, vStr, hx + sc(4), pntY + pntH * 0.65, hColW - sc(8), COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1, "center")
      else
        local wStr = i18n.t("contentUI.wave", { value1 = rec.highestWave or 1 })
        printAutoFit(hsF, wStr, hx + sc(4), pntY + pntH * 0.65, hColW - sc(8), COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.96, "center")
      end
      printAutoFit(htF, theme.formatClock(rec.bestSeconds or 0), hx + sc(4), pntY + pntH * 0.80, hColW - sc(8), COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.90, "center")
    elseif hUnlocked then
      printAutoFit(htF, trFallback("contentUI.noRunsYet", "Sem partidas"), hx + sc(4), pntY + pntH * 0.69, hColW - sc(8), COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.90, "center")
    else
      printAutoFit(htF, trFallback("contentUI.lockedShort", "Selado"), hx + sc(4), pntY + pntH * 0.69, hColW - sc(8), COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.78, "center")
    end
  end
end

-- ============================================================================
-- DESKTOP 2.0: MAIN DRAW
-- ============================================================================
local function drawDesktopLayout(viewW, viewH)
  local tm = curClock()
  local S = max(0.84, min(1.30, min(viewW / 1440, viewH / 840)))
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(9, v * S) end

  local achs = progression.getAchievements()
  local compCount, earnedGold = 0, 0
  for i = 1, #achs do
    local a = achs[i]
    if progression.isAchievementUnlocked(a.id) then
      compCount = compCount + 1
      earnedGold = earnedGold + (a.rewardGold or 0)
    end
  end
  local totalAchs = max(1, #achs)
  local pct = floor((compCount / totalAchs) * 100 + 0.5)
  local heroesAwake = progression.getUnlockedHeroCount()

  -- 1. Cached cosmic backdrop
  cw.drawCodexBackdrop(viewW, viewH, "achievements")

  -- 2. Unified Chamfered Top Bar (56*S — zero redundant bottom footer!)
  local hdrH = sc(56)
  local hdrY = sc(10)
  local barBottom = hdrY + hdrH
  local padX = sc(20)

  lg.setColor(6/255, 10/255, 22/255, 0.88)
  lg.rectangle("fill", 0, 0, viewW, barBottom)
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.24)
  lg.setLineWidth(1.2)
  lg.line(0, barBottom, viewW, barBottom)
  csw.drawFadeRule(padX, barBottom, min(sc(420), viewW * 0.36), COL_LAV, "right_to_left", 0.92)
  lg.setLineWidth(1)

  -- Left cluster: Chamfered Back Button + Divider + Title
  local bh = sc(36)
  local by = hdrY + floor((hdrH - bh) * 0.5)
  local bCut = sc(6)
  local altarLbl = theme.utf8Upper(trFallback("contentUI.altarShort", "ALTAR"))
  local backF = theme.font("cinzel", fs(10.0), 800)
  local escF = theme.font("outfit", fs(7.6), 800)
  local escW = escF:getWidth("ESC") + sc(8)
  local backW = sc(12) + sc(12) + sc(5) + backF:getWidth(altarLbl) + sc(8) + escW + sc(10)
  local backHit = widgets.registerRect("ach_back", padX, by, backW, bh, closeScreen)
  if backHit.hovered then
    lg.setColor(24/255, 22/255, 52/255, 0.96)
  else
    lg.setColor(10/255, 16/255, 32/255, 0.94)
  end
  theme.drawChamferRect("fill", padX, by, backW, bh, bCut)
  if backHit.hovered then
    lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.96)
  else
    lg.setColor(180/255, 186/255, 224/255, 0.32)
  end
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", padX, by, backW, bh, bCut)
  local bCol = backHit.hovered and COL_WHITE or COL_SLATE
  vectorIcons.drawNavIcon("chevron_left", padX + sc(15), by + bh * 0.5, sc(12), bCol, 1)
  lg.setFont(backF)
  lg.setColor(bCol[1], bCol[2], bCol[3], 1)
  lg.print(altarLbl, padX + sc(26), by + (bh - backF:getHeight()) * 0.5)
  local escX = padX + backW - escW - sc(8)
  local escH = sc(16)
  local escY = by + floor((bh - escH) * 0.5)
  lg.setColor(0, 0, 0, 0.48)
  theme.drawChamferRect("fill", escX, escY, escW, escH, sc(3))
  lg.setColor(1, 1, 1, 0.18)
  theme.drawChamferRect("line", escX, escY, escW, escH, sc(3))
  lg.setFont(escF)
  lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.95)
  lg.printf("ESC", escX, escY + (escH - escF:getHeight()) * 0.5, escW, "center")

  local divX = padX + backW + sc(14)
  lg.setColor(1, 1, 1, 0.12)
  lg.line(divX, by + sc(6), divX, by + bh - sc(6))

  local titleX = divX + sc(14)
  local eyF = theme.font("cinzel", fs(7.6), 800)
  local titleF = theme.font("deco", fs(15.2), 900)
  local eyTxt = theme.utf8Upper((i18n.t("contentUI.achievementsEyebrow"):match("^[^•]+") or "CÓDICE ANCESTRAL")):gsub("%s+$", "")
  local titleTxt = theme.utf8Upper(i18n.t("contentUI.achievementGrimoire"))
  local tBlockH = eyF:getHeight() + sc(1) + titleF:getHeight()
  local tTopY = hdrY + floor((hdrH - tBlockH) * 0.5)
  lg.setFont(eyF)
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.90)
  lg.print(eyTxt, titleX, tTopY)
  theme.drawShadowedText(titleTxt, titleX, tTopY + eyF:getHeight() + sc(1), nil, titleF, { 1, 1, 1, 1 }, "left", {
    tracking = 0.8 * S,
    dropShadow = { dx = 1, dy = 2, alpha = 0.85 },
    glow = { color = COL_LAV, radius = 2.0, alpha = 0.24, passes = 4 },
  })
  local leftClusterEnd = titleX + theme.measureTrackedText(titleTxt, titleF, 0.8 * S)

  -- Right cluster: Passive Meta Telemetry (NO button borders!)
  local rx = viewW - padX
  local knF = theme.font("cinzel", fs(12.8), 900)
  local klF = theme.font("outfit", fs(7.2), 800)
  local heroValStr = heroesAwake .. "/5"
  local heroLblStr = theme.utf8Upper(trFallback("contentUI.unitHeroes", "HERÓIS"))
  local heroIconSz = sc(12)
  local heroBlockW = heroIconSz + sc(5) + max(knF:getWidth(heroValStr), klF:getWidth(heroLblStr))
  local hLeft = rx - heroBlockW
  cw.drawIcon("boss_crown", hLeft + heroIconSz * 0.5, hdrY + hdrH * 0.5, heroIconSz, COL_CYAN, 1)
  lg.setFont(knF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
  lg.print(heroValStr, hLeft + heroIconSz + sc(5), hdrY + hdrH * 0.5 - knF:getHeight() * 0.65)
  lg.setFont(klF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.92)
  lg.print(heroLblStr, hLeft + heroIconSz + sc(5), hdrY + hdrH * 0.5 + sc(4))

  local rDiv1 = hLeft - sc(12)
  lg.setColor(1, 1, 1, 0.12)
  lg.line(rDiv1, by + sc(6), rDiv1, by + bh - sc(6))

  local soulValStr = "+" .. i18n.formatNumber(earnedGold)
  local soulLblStr = theme.utf8Upper(i18n.t("contentUI.souls"))
  local soulBlockW = heroIconSz + sc(5) + max(knF:getWidth(soulValStr), klF:getWidth(soulLblStr))
  local sLeft = rDiv1 - sc(12) - soulBlockW
  cw.drawIcon("star5", sLeft + heroIconSz * 0.5, hdrY + hdrH * 0.5, heroIconSz, COL_GOLD, 1)
  lg.setFont(knF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
  lg.print(soulValStr, sLeft + heroIconSz + sc(5), hdrY + hdrH * 0.5 - knF:getHeight() * 0.65)
  lg.setFont(klF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.92)
  lg.print(soulLblStr, sLeft + heroIconSz + sc(5), hdrY + hdrH * 0.5 + sc(4))

  local rDiv2 = sLeft - sc(12)
  lg.setColor(1, 1, 1, 0.12)
  lg.line(rDiv2, by + sc(6), rDiv2, by + bh - sc(6))

  local compValStr = compCount .. "/" .. #achs
  local cvF = theme.font("cinzel", fs(11.4), 900)
  local cpStr = pct .. "%"
  local cpF = theme.font("mono", fs(8.4), 700)
  local barMiniW = sc(72)
  local progBlockW = max(barMiniW + sc(6) + cpF:getWidth(cpStr), cvF:getWidth(compValStr) + sc(6) + klF:getWidth(theme.utf8Upper(i18n.t("contentUI.completedPlural"))))
  local pLeft = rDiv2 - sc(12) - progBlockW
  lg.setFont(cvF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 1)
  lg.print(compValStr, pLeft, hdrY + sc(10))
  lg.setFont(klF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.92)
  lg.print(theme.utf8Upper(i18n.t("contentUI.completedPlural")), pLeft + cvF:getWidth(compValStr) + sc(6), hdrY + sc(13))
  csw.drawLaserBar(pLeft, hdrY + sc(32), barMiniW, sc(6), compCount / totalAchs, { 108/255, 92/255, 231/255 }, COL_LAV)
  lg.setFont(cpF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.96)
  lg.print(cpStr, pLeft + barMiniW + sc(6), hdrY + sc(29))
  local rightClusterStart = pLeft

  -- Center cluster: 2 clean Mode Tabs (MAIOR JORNADA | CONQUISTAS (25))
  local availTabsW = max(sc(200), (rightClusterStart - sc(14)) - (leftClusterEnd + sc(14)))
  local mTabF = theme.font("cinzel", fs(9.2), 800)
  local modeLbl1 = theme.utf8Upper(i18n.t("contentUI.greatestJourney"))
  local modeLbl2 = theme.utf8Upper(trFallback("contentUI.achievementsShort", "CONQUISTAS")) .. " (" .. tostring(#achs) .. ")"
  local mPad, mGap, mSide = sc(4), sc(4), sc(14)
  local mw1 = mSide * 2 + sc(10) + mTabF:getWidth(modeLbl1)
  local mw2 = mSide * 2 + sc(10) + mTabF:getWidth(modeLbl2)
  if mw1 + mw2 + mGap + mPad * 2 > availTabsW then
    local shrink = (availTabsW - mPad * 2 - mGap) / max(1, mw1 + mw2)
    mw1 = floor(mw1 * shrink)
    mw2 = floor(mw2 * shrink)
  end
  local modeBarW = mw1 + mw2 + mGap + mPad * 2
  local modeBarH = sc(36)
  local modeBarX = floor(leftClusterEnd + sc(14) + (availTabsW - modeBarW) * 0.5)
  local modeBarY = hdrY + floor((hdrH - modeBarH) * 0.5)

  lg.setColor(8/255, 13/255, 26/255, 0.90)
  theme.drawChamferRect("fill", modeBarX, modeBarY, modeBarW, modeBarH, sc(6))
  lg.setColor(1, 1, 1, 0.16)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", modeBarX, modeBarY, modeBarW, modeBarH, sc(6))

  local function drawModeTab(id, tx, tw, lbl, col, isAct, onClick)
    local ty, th = modeBarY + mPad, modeBarH - mPad * 2
    local hit = widgets.registerRect(id, tx, ty, tw, th, onClick)
    if isAct then
      lg.setColor(col[1] * 0.20 + 0.04, col[2] * 0.20 + 0.04, col[3] * 0.20 + 0.07, 0.96)
      theme.drawChamferRect("fill", tx, ty, tw, th, sc(4))
      lg.setColor(col[1], col[2], col[3], 0.88)
      lg.setLineWidth(1.1)
      theme.drawChamferRect("line", tx, ty, tw, th, sc(4))
      lg.setColor(col[1], col[2], col[3], 1)
      lg.rectangle("fill", tx + sc(6), ty + th - 2.5, tw - sc(12), 2.5)
    elseif hit.hovered then
      lg.setColor(1, 1, 1, 0.07)
      theme.drawChamferRect("fill", tx, ty, tw, th, sc(4))
    end
    local dotSpace = sc(9)
    local maxLW = tw - sc(8) - dotSpace
    local rw = mTabF:getWidth(lbl)
    local sxScale = (rw > maxLW) and (maxLW / rw) or 1
    local sx = tx + (tw - (dotSpace + rw * sxScale)) * 0.5
    local cy = ty + th * 0.5
    lg.setColor(col[1], col[2], col[3], isAct and 1 or 0.55)
    lg.circle("fill", sx + sc(2.5), cy, sc(2.5), 10)
    lg.setFont(mTabF)
    if isAct then lg.setColor(1, 1, 1, 1)
    elseif hit.hovered then lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
    else lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1) end
    lg.print(lbl, sx + dotSpace, cy - mTabF:getHeight() * 0.5, 0, sxScale, 1)
  end

  drawModeTab("ach_mode_journey", modeBarX + mPad, mw1, modeLbl1, COL_GOLD, activeTab == "JOURNEY", function()
    if activeTab ~= "JOURNEY" then
      activeTab = "JOURNEY"
      audio.play("click", 0.55, { noJitter = true })
    end
  end)
  drawModeTab("ach_mode_codex", modeBarX + mPad + mw1 + mGap, mw2, modeLbl2, COL_LAV, activeTab ~= "JOURNEY", function()
    if activeTab == "JOURNEY" then
      activeTab = lastAchTab or "ALL"
      listScroll = 0
      scrollToSelected = true
      audio.play("click", 0.55, { noJitter = true })
    end
  end)
  lg.setLineWidth(1)

  -- 3. Main Body (Widescreen full width — zero dead margins!)
  local stageW = viewW - padX * 2
  local bodyY = barBottom + sc(12)
  local bodyH = viewH - bodyY - sc(14)

  if activeTab == "JOURNEY" then
    dossierBox.x, dossierBox.y, dossierBox.w, dossierBox.h = 0, 0, 0, 0
    listBox.x, listBox.y, listBox.w, listBox.h = 0, 0, 0, 0
    drawJourneyDesktop(padX, bodyY, stageW, bodyH, S, tm)
    return
  end

  -- ==========================================================================
  -- ACHIEVEMENTS MODE: Category Sub-Bar + Sort/Status Controls
  -- ==========================================================================
  local subBarH = sc(32)
  local subY = bodyY
  local subPad, subGap = sc(3), sc(5)

  -- Right utility controls: Status Filter + Sort Mode
  local uf = theme.font("outfit", fs(8.2), 800)
  local statusLbl = statusFilterLabel(statusFilter)
  local statusW = uf:getWidth(statusLbl) + sc(22)
  local sortTxt = theme.utf8Upper(trFallback("contentUI.orderPrefix", "ORDEM:")) .. " " .. sortLabel(sortMode)
  local sortW = uf:getWidth(sortTxt) + sc(22)
  local utilTotalW = statusW + sc(6) + sortW

  local stX = padX + stageW - statusW
  local stHit = widgets.registerRect("ach_filter_status", stX, subY, statusW, subBarH, cycleStatusFilter)
  local stAct = (statusFilter ~= "all")
  local stCol = (statusFilter == "done") and COL_GREEN or ((statusFilter == "pending") and COL_GOLD or COL_LAV)
  if stAct then
    lg.setColor(stCol[1] * 0.22 + 0.03, stCol[2] * 0.22 + 0.04, stCol[3] * 0.22 + 0.06, 0.94)
  elseif stHit.hovered then
    lg.setColor(22/255, 28/255, 50/255, 0.94)
  else
    lg.setColor(10/255, 16/255, 30/255, 0.90)
  end
  theme.drawChamferRect("fill", stX, subY, statusW, subBarH, sc(5))
  if stAct then lg.setColor(stCol[1], stCol[2], stCol[3], 0.82)
  elseif stHit.hovered then lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.50)
  else lg.setColor(1, 1, 1, 0.16) end
  theme.drawChamferRect("line", stX, subY, statusW, subBarH, sc(5))
  lg.setFont(uf)
  if stAct then lg.setColor(stCol[1], stCol[2], stCol[3], 1)
  else lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.96) end
  lg.printf(statusLbl, stX, subY + (subBarH - uf:getHeight()) * 0.5, statusW, "center")

  local soX = stX - sc(6) - sortW
  local soHit = widgets.registerRect("ach_sort", soX, subY, sortW, subBarH, cycleSortMode)
  if soHit.hovered then
    lg.setColor(24/255, 30/255, 52/255, 0.94)
  else
    lg.setColor(10/255, 16/255, 30/255, 0.90)
  end
  theme.drawChamferRect("fill", soX, subY, sortW, subBarH, sc(5))
  if soHit.hovered then lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.72)
  else lg.setColor(1, 1, 1, 0.16) end
  theme.drawChamferRect("line", soX, subY, sortW, subBarH, sc(5))
  lg.setFont(uf)
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.96)
  lg.printf(sortTxt, soX, subY + (subBarH - uf:getHeight()) * 0.5, sortW, "center")

  -- Left 6 Category Tabs (auto-fit so zero overlap even in long French strings at 720p)
  local availCatW = stageW - utilTotalW - sc(14)
  local catF = theme.font("cinzel", fs(8.6), 800)
  local sumCatW = 0
  for i = 1, #CAT_TABS do
    local lbl = theme.utf8Upper(tabLabel(CAT_TABS[i]))
    local w = sc(20) + sc(9) + catF:getWidth(lbl)
    _tabWidths[i] = w
    sumCatW = sumCatW + w + (i < #CAT_TABS and subGap or 0)
  end
  if sumCatW + subPad * 2 > availCatW then
    local shrink = (availCatW - subPad * 2 - subGap * (#CAT_TABS - 1)) / max(1, sumCatW - subGap * (#CAT_TABS - 1))
    for i = 1, #CAT_TABS do
      _tabWidths[i] = floor(_tabWidths[i] * shrink)
    end
  end
  local ctx = padX
  for i = 1, #CAT_TABS do
    local tid = CAT_TABS[i]
    local tw = _tabWidths[i]
    local isAct = (activeTab == tid)
    local cCol = (tid == "ALL") and COL_LAV or (CAT_COLORS[tid] or COL_LAV)
    local hit = widgets.registerRect("ach_tab_" .. tid, ctx, subY, tw, subBarH, function()
      activeTab = tid
      lastAchTab = tid
      listScroll = 0
      scrollToSelected = true
      audio.play("click", 0.55, { noJitter = true })
    end)
    if isAct then
      lg.setColor(cCol[1] * 0.22 + 0.03, cCol[2] * 0.22 + 0.04, cCol[3] * 0.22 + 0.07, 0.96)
      theme.drawChamferRect("fill", ctx, subY, tw, subBarH, sc(5))
      lg.setColor(cCol[1], cCol[2], cCol[3], 0.88)
      lg.setLineWidth(1.1)
      theme.drawChamferRect("line", ctx, subY, tw, subBarH, sc(5))
      lg.setColor(cCol[1], cCol[2], cCol[3], 1)
      lg.rectangle("fill", ctx + sc(6), subY + subBarH - 2.5, tw - sc(12), 2.5)
    elseif hit.hovered then
      lg.setColor(20/255, 26/255, 46/255, 0.86)
      theme.drawChamferRect("fill", ctx, subY, tw, subBarH, sc(5))
      lg.setColor(1, 1, 1, 0.22)
      theme.drawChamferRect("line", ctx, subY, tw, subBarH, sc(5))
    else
      lg.setColor(8/255, 13/255, 26/255, 0.84)
      theme.drawChamferRect("fill", ctx, subY, tw, subBarH, sc(5))
      lg.setColor(1, 1, 1, 0.12)
      theme.drawChamferRect("line", ctx, subY, tw, subBarH, sc(5))
    end
    local lbl = theme.utf8Upper(tabLabel(tid))
    local dotSpace = sc(9)
    local rw = catF:getWidth(lbl)
    local maxLW = tw - sc(10) - dotSpace
    local sxScale = (rw > maxLW) and (maxLW / rw) or 1
    local sx = ctx + (tw - (dotSpace + rw * sxScale)) * 0.5
    local cy = subY + subBarH * 0.5
    lg.setColor(cCol[1], cCol[2], cCol[3], isAct and 1 or 0.58)
    lg.circle("fill", sx + sc(2.4), cy, sc(2.4), 10)
    lg.setFont(catF)
    if isAct then lg.setColor(1, 1, 1, 1)
    elseif hit.hovered then lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
    else lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1) end
    lg.print(lbl, sx + dotSpace, cy - catF:getHeight() * 0.5, 0, sxScale, 1)
    ctx = ctx + tw + subGap
  end
  lg.setLineWidth(1)

  -- ==========================================================================
  -- 2-PILLAR BENTO: 31% GLORY ROSTER | 69% CONSECRATION ALTAR
  -- ==========================================================================
  local gridY = subY + subBarH + sc(10)
  local gridH = viewH - gridY - sc(14)
  local colGap = sc(14)
  local rosW = floor(min(sc(412), max(sc(322), stageW * 0.305)))
  local rosX, rosY, rosH = padX, gridY, gridH
  local dosX, dosY, dosW, dosH = padX + rosW + colGap, gridY, stageW - rosW - colGap, gridH
  listBox.x, listBox.y, listBox.w, listBox.h = rosX, rosY, rosW, rosH
  dossierBox.x, dossierBox.y, dossierBox.w, dossierBox.h = dosX, dosY, dosW, dosH

  local list = buildFilteredAchievements()
  local selAch = nil
  for i = 1, #list do
    if list[i].id == selectedAchId then selAch = list[i]; break end
  end
  if not selAch and list[1] then
    selAch = list[1]
    selectedAchId = selAch.id
  end

  local pCut = sc(10)
  local pPad = sc(14)

  -- LEFT PILLAR: ROL DE GLÓRIAS & FEITOS
  lg.setColor(0, 0, 0, 0.52)
  theme.drawChamferRect("fill", rosX, rosY + 5, rosW, rosH, pCut)
  lg.setColor(9/255, 14/255, 26/255, 0.90)
  theme.drawChamferRect("fill", rosX, rosY, rosW, rosH, pCut)
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.24)
  lg.setLineWidth(1.2)
  theme.drawChamferRect("line", rosX, rosY, rosW, rosH, pCut)
  csw.drawFadeRule(rosX + sc(22), rosY + 1.5, rosW - sc(44), COL_LAV, "center", 0.92)

  local phF = theme.font("cinzel", fs(9.8), 900)
  lg.setFont(phF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 1)
  lg.print(theme.utf8Upper(i18n.t("contentUI.gloryRoster")), rosX + pPad, rosY + sc(11))
  local cntTxt = tostring(#list) .. " / " .. tostring(#achs)
  local cf = theme.font("mono", fs(8.4), 700)
  local cwPill = cf:getWidth(cntTxt) + sc(14)
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.12)
  theme.drawChamferRect("fill", rosX + rosW - pPad - cwPill, rosY + sc(9), cwPill, sc(18), sc(4))
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.34)
  theme.drawChamferRect("line", rosX + rosW - pPad - cwPill, rosY + sc(9), cwPill, sc(18), sc(4))
  lg.setFont(cf); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.98)
  lg.printf(cntTxt, rosX + rosW - pPad - cwPill, rosY + sc(9) + (sc(18) - cf:getHeight()) * 0.5, cwPill, "center")

  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.16)
  lg.line(rosX + pPad, rosY + sc(34), rosX + rosW - pPad, rosY + sc(34))

  local hintH = sc(24)
  local lx = rosX + pPad
  local ly = rosY + sc(42)
  local lw = rosW - pPad * 2
  local lh = rosY + rosH - hintH - sc(4) - ly
  local rowH = sc(58)
  local rowGap = sc(6)
  local totalH = max(0, #list * (rowH + rowGap) - rowGap)
  listMaxScroll = max(0, totalH - lh)

  if scrollToSelected and selAch then
    for idx = 1, #list do
      if list[idx].id == selAch.id then
        local topE = (idx - 1) * (rowH + rowGap)
        if topE < listScroll or topE + rowH > listScroll + lh then
          listScroll = max(0, min(listMaxScroll, topE - lh * 0.32))
        end
        break
      end
    end
    scrollToSelected = false
  end
  listScroll = max(0, min(listMaxScroll, listScroll))

  if #list == 0 then
    theme.drawWrappedText(trFallback("contentUI.noMatchingAchievements", "Nenhuma conquista corresponde a este filtro."), lx + sc(16), ly + lh * 0.42, lw - sc(32), theme.font("outfit", fs(11), 500), COL_MUTED, "center", 3)
  elseif theme.setSafeScissor(lx - 2, ly, lw + 4, lh) then
    local cardW = (listMaxScroll > 0) and (lw - sc(8)) or lw
    local rCut = sc(6)
    local nameF = theme.font("cinzel", fs(10.0), 800)
    local pillF = theme.font("outfit", fs(6.8), 800)
    local rewF  = theme.font("outfit", fs(7.8), 700)
    local tierMiniF = theme.font("cinzel", fs(7.0), 800)
    local monoF = theme.font("mono", fs(7.8), 700)

    for idx = 1, #list do
      local a = list[idx]
      local ry = ly + (idx - 1) * (rowH + rowGap) - listScroll
      if ry + rowH >= ly - 2 and ry <= ly + lh + 2 then
        local prog = _progById[a.id]
        local isSel = (a.id == selectedAchId)
        local tc = M.getTierColor(a.tierId)
        local cCol = CAT_COLORS[a.category] or COL_LAV

        local hy1, hy2 = max(ly, ry), min(ly + lh, ry + rowH)
        local hit = (hy2 > hy1) and widgets.registerRect("ach_row_" .. a.id, lx, hy1, cardW, hy2 - hy1, function()
          if pointerDragMoved <= 10 and selectedAchId ~= a.id then
            selectedAchId = a.id
            achHeroFacing = 1
            audio.play("click", 0.50, { noJitter = true })
          end
        end) or { hovered = false }

        -- Calm Neo-Arcane surfaces: tier-accented obsidian (NO neon green wall!)
        if isSel then
          lg.setColor(tc[1] * 0.16 + 0.04, tc[2] * 0.16 + 0.05, tc[3] * 0.16 + 0.10, 0.96)
          theme.drawChamferRect("fill", lx, ry, cardW, rowH, rCut)
          lg.setColor(tc[1], tc[2], tc[3], 0.96)
          lg.setLineWidth(1.3)
          theme.drawChamferRect("line", lx, ry, cardW, rowH, rCut)
          lg.setColor(tc[1], tc[2], tc[3], 1)
          lg.rectangle("fill", lx, ry + rCut, 3.2, max(8, rowH - rCut * 2))
        elseif prog.unlocked then
          if hit.hovered then
            lg.setColor(22/255, 28/255, 48/255, 0.92)
          else
            lg.setColor(12/255, 17/255, 29/255, 0.86)
          end
          theme.drawChamferRect("fill", lx, ry, cardW, rowH, rCut)
          lg.setColor(tc[1], tc[2], tc[3], hit.hovered and 0.62 or 0.26)
          lg.setLineWidth(1.0)
          theme.drawChamferRect("line", lx, ry, cardW, rowH, rCut)
          lg.setColor(tc[1], tc[2], tc[3], 0.72)
          lg.rectangle("fill", lx, ry + rCut + 2, 2.2, max(6, rowH - (rCut + 2) * 2))
        else
          if hit.hovered then
            lg.setColor(19/255, 24/255, 42/255, 0.86)
          else
            lg.setColor(10/255, 13/255, 24/255, 0.64)
          end
          theme.drawChamferRect("fill", lx, ry, cardW, rowH, rCut)
          lg.setColor(1, 1, 1, hit.hovered and 0.24 or 0.08)
          lg.setLineWidth(1.0)
          theme.drawChamferRect("line", lx, ry, cardW, rowH, rCut)
        end
        lg.setLineWidth(1)

        -- Icon socket
        local avSz = sc(38)
        local ax, ay = lx + sc(9), ry + floor((rowH - avSz) * 0.5)
        lg.setColor(5/255, 8/255, 16/255, 0.92)
        theme.drawChamferRect("fill", ax, ay, avSz, avSz, sc(5))
        if prog.unlocked then
          lg.setColor(tc[1], tc[2], tc[3], isSel and 0.92 or 0.48)
          lg.setLineWidth(1.2)
        else
          lg.setColor(1, 1, 1, isSel and 0.42 or 0.14)
          lg.setLineWidth(1.0)
        end
        theme.drawChamferRect("line", ax, ay, avSz, avSz, sc(5))
        cw.drawIcon(a.icon or "trophy", ax + avSz * 0.5, ay + avSz * 0.5, sc(16), prog.unlocked and (isSel and COL_WHITE or tc) or COL_MUTED, prog.unlocked and 1 or 0.70)

        local ix2 = ax + avSz + sc(10)
        local rightEdge = lx + cardW - sc(9)

        -- Top-right: Checkmark (if done) + Category badge (only on ALL tab)
        local topRightUsed = 0
        if prog.unlocked then
          cw.drawIcon("check", rightEdge - sc(6), ry + sc(15), sc(10), COL_GREEN, 1)
          topRightUsed = sc(16)
        end
        if activeTab == "ALL" then
          local cTxt = theme.utf8Upper(catShort(a.category))
          local cpW = pillF:getWidth(cTxt) + sc(10)
          local cpX = rightEdge - topRightUsed - cpW
          local cpY = ry + sc(8)
          lg.setColor(cCol[1], cCol[2], cCol[3], 0.12)
          theme.drawChamferRect("fill", cpX, cpY, cpW, sc(14), sc(3))
          lg.setColor(cCol[1], cCol[2], cCol[3], 0.36)
          theme.drawChamferRect("line", cpX, cpY, cpW, sc(14), sc(3))
          lg.setFont(pillF); lg.setColor(cCol[1], cCol[2], cCol[3], 0.96)
          lg.printf(cTxt, cpX, cpY + (sc(14) - pillF:getHeight()) * 0.5, cpW, "center")
          topRightUsed = topRightUsed + cpW + sc(6)
        end

        -- Auto-fitted title (ZERO overlap with badges!)
        local titleMaxW = max(sc(50), rightEdge - topRightUsed - ix2 - sc(4))
        local titleStr = theme.utf8Upper(i18n.t("achievements." .. a.id .. ".title"))
        local tr, tg, tb = COL_SLATE[1], COL_SLATE[2], COL_SLATE[3]
        if isSel then tr, tg, tb = 1, 1, 1
        elseif prog.unlocked then tr, tg, tb = COL_TEXT[1], COL_TEXT[2], COL_TEXT[3] end
        printAutoFit(nameF, titleStr, ix2, ry + sc(8), titleMaxW, tr, tg, tb, 1, "left")

        if prog.unlocked then
          -- Clean bottom metadata row (reward left + tier label right — no neon bar!)
          local rwY = ry + rowH - sc(22)
          if a.heroKey then
            local hNm = firstPart(i18n.t("achievements." .. a.id .. ".heroTitle"))
            cw.drawIcon("keystone", ix2 + sc(5), rwY + sc(7), sc(9.5), COL_LAV, 0.96)
            lg.setFont(rewF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.96)
            lg.print(hNm, ix2 + sc(14), rwY + sc(7) - rewF:getHeight() * 0.5)
          else
            local rTxt = i18n.t("contentUI.soulsReward", { value1 = i18n.formatNumber(a.rewardGold or 0) })
            cw.drawIcon("soul_coin", ix2 + sc(5), rwY + sc(7), sc(9.5), COL_GOLD, 0.96)
            lg.setFont(rewF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.96)
            lg.print(rTxt, ix2 + sc(14), rwY + sc(7) - rewF:getHeight() * 0.5)
          end
          local tTxt = tierLabel(a.tierId)
          printAutoFit(tierMiniF, tTxt, rightEdge - sc(90), rwY + sc(7) - tierMiniF:getHeight() * 0.5, sc(90), tc[1], tc[2], tc[3], 0.88, "right")
        else
          -- Pending: crisp laser progress bar + percentage + fraction
          local railY = ry + sc(29)
          local pctStr = tostring(floor(prog.ratio * 100 + 0.5)) .. "%"
          local pctW = monoF:getWidth(pctStr) + sc(6)
          local railW = max(sc(40), rightEdge - ix2 - pctW)
          csw.drawLaserBar(ix2, railY, railW, sc(5.5), prog.ratio, { 108/255, 92/255, 231/255 }, COL_CYAN)
          lg.setFont(monoF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.92)
          lg.printf(pctStr, rightEdge - pctW, railY - sc(3), pctW, "right")

          local rwY = ry + rowH - sc(18)
          if a.heroKey then
            local hNm = firstPart(i18n.t("achievements." .. a.id .. ".heroTitle"))
            lg.setFont(rewF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.82)
            lg.print(hNm, ix2, rwY)
          else
            local rTxt = i18n.t("contentUI.soulsReward", { value1 = i18n.formatNumber(a.rewardGold or 0) })
            lg.setFont(rewF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.86)
            lg.print(rTxt, ix2, rwY)
          end
          printAutoFit(monoF, formatAchievementFraction(a, prog), rightEdge - sc(110), rwY, sc(110), COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.94, "right")
        end
      end
    end

    -- Slim scrollbar with track
    if listMaxScroll > 0 then
      local sbH = max(sc(28), (lh - 4) * (lh / totalH))
      local sbY = ly + 2 + (listScroll / listMaxScroll) * (lh - 4 - sbH)
      lg.setColor(1, 1, 1, 0.08)
      lg.rectangle("fill", lx + lw - 3, ly, 3.5, lh, 2, 2)
      lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.66)
      lg.rectangle("fill", lx + lw - 3, sbY, 3.5, sbH, 2, 2)
    end
    theme.setSafeScissor()
  end

  local hLbl = theme.utf8Upper(trFallback("contentUI.navHintAch", "↑ / ↓ NAVEGAR  •  TAB ABA"))
  local hf = theme.font("outfit", fs(7.6), 700)
  lg.setFont(hf); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.92)
  lg.printf(hLbl, rosX + pPad, rosY + rosH - hintH + sc(4), rosW - pPad * 2, "center")

  -- ==========================================================================
  -- RIGHT PILLAR: ALTAR DE CONSAGRAÇÃO (Full height — zero dead abyss!)
  -- ==========================================================================
  if not selAch then return end
  local prog = _progById[selAch.id] or progression.getAchievementProgress(selAch)
  local tc = M.getTierColor(selAch.tierId)
  local tLbl = tierLabel(selAch.tierId)
  local cCol = CAT_COLORS[selAch.category] or COL_LAV

  lg.setColor(0, 0, 0, 0.52)
  theme.drawChamferRect("fill", dosX, dosY + 5, dosW, dosH, pCut)
  lg.setColor(9/255, 14/255, 26/255, 0.92)
  theme.drawChamferRect("fill", dosX, dosY, dosW, dosH, pCut)
  lg.setColor(tc[1], tc[2], tc[3], prog.unlocked and 0.34 or 0.22)
  lg.setLineWidth(1.2)
  theme.drawChamferRect("line", dosX, dosY, dosW, dosH, pCut)
  csw.drawFadeRule(dosX + sc(22), dosY + 1.5, dosW - sc(44), tc, "center", 0.92)

  local dx = dosX + pPad
  local dy = dosY + pPad
  local dw = dosW - pPad * 2
  local innerH = dosH - pPad * 2
  local secGap = sc(12)

  -- 1. Top Half (~50%): Consecration Chamber
  local stageH = floor(innerH * 0.50)
  drawAchievementChamberVisual(selAch, prog, dx, dy, dw, stageH, S, tm)

  -- Overlay Top-Left: SINGLE Category Badge
  local catPillTxt = theme.utf8Upper(catFull(selAch.category))
  local cpF = theme.font("cinzel", fs(8.4), 800)
  local cpW = sc(12) + cpF:getWidth(catPillTxt) + sc(12)
  local cpH = sc(24)
  lg.setColor(6/255, 10/255, 18/255, 0.88)
  theme.drawChamferRect("fill", dx + sc(12), dy + sc(12), cpW, cpH, sc(4))
  lg.setColor(cCol[1], cCol[2], cCol[3], 0.68)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", dx + sc(12), dy + sc(12), cpW, cpH, sc(4))
  lg.setFont(cpF); lg.setColor(cCol[1], cCol[2], cCol[3], 1)
  lg.printf(catPillTxt, dx + sc(12), dy + sc(12) + (cpH - cpF:getHeight()) * 0.5, cpW, "center")

  -- Overlay Top-Right: SINGLE Status Badge (+ Rotate button for Hero achievements)
  local spTxt = theme.utf8Upper(prog.unlocked and i18n.t("contentUI.gloriousCompletion") or i18n.t("contentUI.inProgress"))
  local spCol = prog.unlocked and COL_GREEN or COL_GOLD
  local spF = theme.font("outfit", fs(8.2), 800)
  local spW = sc(10) + sc(12) + sc(5) + spF:getWidth(spTxt) + sc(10)
  local spX = dx + dw - spW - sc(12)
  lg.setColor(6/255, 10/255, 18/255, 0.90)
  theme.drawChamferRect("fill", spX, dy + sc(12), spW, cpH, sc(4))
  lg.setColor(spCol[1], spCol[2], spCol[3], 0.68)
  theme.drawChamferRect("line", spX, dy + sc(12), spW, cpH, sc(4))
  cw.drawIcon(prog.unlocked and "check" or "timer", spX + sc(13), dy + sc(12) + cpH * 0.5, sc(10), spCol, 1)
  lg.setFont(spF); lg.setColor(spCol[1], spCol[2], spCol[3], 1)
  lg.print(spTxt, spX + sc(23), dy + sc(12) + (cpH - spF:getHeight()) * 0.5)

  if selAch.heroKey then
    local rotF = theme.font("cinzel", max(8.5, 7.6 * S), 800)
    local rotLbl = theme.utf8Upper(i18n.t("characterSelect.rotate"))
    local rotW = sc(20) + rotF:getWidth(rotLbl) + sc(12)
    drawRotateButton("ach_hero_flip", dx + dw - sc(12) - rotW, dy + sc(12) + cpH + sc(7), rotW, sc(23), sc(4), tc, S, function()
      achHeroFacing = -achHeroFacing
      audio.play("click", 0.45, { noJitter = true })
    end)
  end

  -- Overlay Bottom: Monumental Title + SINGLE Tier Badge + Description
  local nmF = theme.font("deco", fs(22), 900)
  local descF = theme.font("outfit", fs(11.4), 500)
  local aName = theme.utf8Upper(i18n.t("achievements." .. selAch.id .. ".title"))
  local descStr = i18n.t("achievements." .. selAch.id .. ".description", { target = i18n.formatNumber(prog.target) })

  local tierF = theme.font("cinzel", fs(8.8), 800)
  local tbW = tierF:getWidth(tLbl) + sc(22)
  local tbH = sc(24)
  local descBottomY = dy + stageH - sc(14)
  local _, dLines = descF:getWrap(descStr, dw - sc(32))
  local descBlockH = min(2, max(1, #dLines)) * descF:getHeight() * 1.25
  local descY = descBottomY - descBlockH
  local titleY = descY - nmF:getHeight() - sc(5)
  local maxTitleW = dw - tbW - sc(44)
  local rawNW = theme.measureTrackedText(aName, nmF, 0.9 * S)
  if rawNW > maxTitleW then
    local sx = maxTitleW / rawNW
    lg.setFont(nmF)
    lg.setColor(0, 0, 0, 0.88); lg.print(aName, dx + sc(18), titleY + 2, 0, sx, 1)
    lg.setColor(prog.unlocked and tc[1] or 1, prog.unlocked and tc[2] or 1, prog.unlocked and tc[3] or 1, 1)
    lg.print(aName, dx + sc(16), titleY, 0, sx, 1)
  else
    theme.drawShadowedText(aName, dx + sc(16), titleY, maxTitleW, nmF, prog.unlocked and { tc[1], tc[2], tc[3], 1 } or { 1, 1, 1, 1 }, "left", {
      tracking = 0.9 * S,
      dropShadow = { dx = 2, dy = 2, alpha = 0.90 },
      glow = { color = tc, radius = 2.8, alpha = 0.30, passes = 4 },
    })
  end

  local tbX = dx + dw - tbW - sc(14)
  local tbY = titleY + floor((nmF:getHeight() - tbH) * 0.5)
  lg.setColor(6/255, 10/255, 18/255, 0.86)
  theme.drawChamferRect("fill", tbX, tbY, tbW, tbH, sc(4))
  lg.setColor(tc[1], tc[2], tc[3], 0.72)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", tbX, tbY, tbW, tbH, sc(4))
  lg.setFont(tierF); lg.setColor(tc[1], tc[2], tc[3], 1)
  lg.printf(tLbl, tbX, tbY + (tbH - tierF:getHeight()) * 0.5, tbW, "center")

  theme.drawWrappedText(descStr, dx + sc(16), descY, dw - sc(32), descF, COL_BODY, "left", 2)

  -- 2. Middle Strip (~15%): Progress & Rewards Bar
  local stripY = dy + stageH + secGap
  local stripH = max(sc(66), floor(innerH * 0.145))
  local cCut = sc(8)
  lg.setColor(10/255, 16/255, 30/255, 0.88)
  theme.drawChamferRect("fill", dx, stripY, dw, stripH, cCut)
  lg.setColor(tc[1], tc[2], tc[3], 0.28)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", dx, stripY, dw, stripH, cCut)
  lg.setColor(tc[1], tc[2], tc[3], 0.84)
  lg.rectangle("fill", dx, stripY + cCut + 1, 3, max(8, stripH - (cCut + 1) * 2))

  local progSecW = floor(dw * 0.54)
  local rewSecW = floor(dw * 0.23)
  local unlSecW = dw - progSecW - rewSecW
  local sLblF = theme.font("outfit", fs(7.8), 800)
  local sValF = theme.font("cinzel", fs(12.6), 900)
  local sMonoF = theme.font("mono", fs(10.0), 700)

  -- Left section: Human-readable requirement + laser progress bar
  local pPad = sc(16)
  local reqStr = formatAchievementRequirement(selAch, prog)
  local fracStr = formatAchievementFraction(selAch, prog)
  local pctTxt = tostring(floor(prog.ratio * 100 + 0.5)) .. "%"
  lg.setFont(sLblF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.96)
  lg.print(theme.utf8Upper(i18n.t("contentUI.progress")) .. "  •  " .. theme.utf8Upper(reqStr), dx + pPad, stripY + sc(12))
  printAutoFit(sMonoF, fracStr .. "  (" .. pctTxt .. ")", dx + pPad, stripY + sc(11), progSecW - pPad * 2, prog.unlocked and COL_GREEN[1] or COL_CYAN[1], prog.unlocked and COL_GREEN[2] or COL_CYAN[2], prog.unlocked and COL_GREEN[3] or COL_CYAN[3], 1, "right")
  csw.drawLaserBar(dx + pPad, stripY + floor(stripH * 0.56), progSecW - pPad * 2, sc(10), prog.ratio, prog.unlocked and { 46/255, 204/255, 113/255 } or { 108/255, 92/255, 231/255 }, prog.unlocked and COL_GREEN or COL_CYAN)

  -- Dividers
  lg.setColor(1, 1, 1, 0.09)
  lg.line(dx + progSecW, stripY + sc(12), dx + progSecW, stripY + stripH - sc(12))
  lg.line(dx + progSecW + rewSecW, stripY + sc(12), dx + progSecW + rewSecW, stripY + stripH - sc(12))

  -- Center section: Reward
  local rwX = dx + progSecW + sc(14)
  local sLblY = stripY + sc(12)
  local sLblMidY = sLblY + sLblF:getHeight() * 0.5
  local sValY = stripY + floor(stripH * 0.52) - sc(2)
  cw.drawIcon("soul_coin", rwX + sc(6), sLblMidY, sc(11), COL_GOLD, 1)
  lg.setFont(sLblF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.96)
  lg.print(theme.utf8Upper(i18n.t("contentUI.reward")), rwX + sc(16), sLblY)
  local rewStr = i18n.t("contentUI.soulsReward", { value1 = i18n.formatNumber(selAch.rewardGold or 0) })
  printAutoFit(sValF, rewStr, rwX, sValY, rewSecW - sc(24), COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1, "left")

  -- Right section: Unlock
  local ulX = dx + progSecW + rewSecW + sc(14)
  local unlCol = selAch.heroKey and COL_LAV or COL_MUTED
  cw.drawIcon("keystone", ulX + sc(6), sLblMidY, sc(11), selAch.heroKey and COL_LAV or COL_PURPLE, 1)
  lg.setFont(sLblF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.96)
  lg.print(theme.utf8Upper(i18n.t("contentUI.unlock")), ulX + sc(16), sLblY)
  local unlStr = selAch.heroKey and firstPart(i18n.t("achievements." .. selAch.id .. ".heroTitle")) or i18n.t("contentUI.glory")
  printAutoFit(sValF, unlStr, ulX, sValY, unlSecW - sc(24), unlCol[1], unlCol[2], unlCol[3], 1, "left")

  -- 3. Bottom Area (~35%): 2-Column Lore & Tactics Grid (fills full height!)
  local botY = stripY + stripH + secGap
  local botH = (dosY + dosH - pPad) - botY
  local botGap = sc(12)
  local leftW = floor((dw - botGap) * 0.50)
  local rightW = dw - botGap - leftW
  local rightX = dx + leftW + botGap

  local function drawInfoColumn(cx, cy, w, h, accentCol, iconKind, titleStr, statusOk, statusTxt, statusCol, bodyTxt, isItalic)
    lg.setColor(10/255, 16/255, 30/255, 0.86)
    theme.drawChamferRect("fill", cx, cy, w, h, cCut)
    lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.30)
    lg.setLineWidth(1.1)
    theme.drawChamferRect("line", cx, cy, w, h, cCut)
    lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.86)
    lg.rectangle("fill", cx, cy + cCut + 1, 3, max(8, h - (cCut + 1) * 2))

    cw.drawIcon(iconKind, cx + sc(18), cy + sc(18), sc(13), accentCol, 1)
    local hF = theme.font("cinzel", fs(9.2), 900)
    printAutoFit(hF, theme.utf8Upper(titleStr), cx + sc(30), cy + sc(18) - hF:getHeight() * 0.5, w - sc(160), COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.98, "left")

    local sf = theme.font("outfit", fs(7.8), 800)
    local stClean = theme.utf8Upper(statusTxt)
    local sW = sf:getWidth(stClean) + sc(22)
    local sH = sc(18)
    local sX = cx + w - sW - sc(12)
    local sY = cy + sc(9)
    lg.setColor(statusCol[1], statusCol[2], statusCol[3], 0.14)
    theme.drawChamferRect("fill", sX, sY, sW, sH, sc(3))
    lg.setColor(statusCol[1], statusCol[2], statusCol[3], 0.44)
    theme.drawChamferRect("line", sX, sY, sW, sH, sc(3))
    cw.drawIcon(statusOk and (iconKind == "sword" and "sparkle" or "check") or "lock", sX + sc(8), sY + sH * 0.5, sc(9), statusCol, 1)
    lg.setFont(sf); lg.setColor(statusCol[1], statusCol[2], statusCol[3], 1)
    lg.print(stClean, sX + sc(16), sY + (sH - sf:getHeight()) * 0.5)

    lg.setColor(1, 1, 1, 0.08)
    lg.line(cx + sc(12), cy + sc(33), cx + w - sc(12), cy + sc(33))

    local bF = theme.font(isItalic and "italic" or "outfit", fs(12.0), isItalic and 400 or 500)
    local maxLines = max(2, floor((h - sc(54)) / (bF:getHeight() * 1.32)))
    theme.drawWrappedText(bodyTxt, cx + sc(16), cy + sc(45), w - sc(32), bF, isItalic and { 216/255, 226/255, 240/255, 0.96 } or COL_BODY, "left", maxLines)
  end

  local loreTxt = "“" .. i18n.t("achievements." .. selAch.id .. ".lore") .. "”"
  drawInfoColumn(
    dx, botY, leftW, botH, COL_GOLD, "scroll",
    i18n.t("contentUI.ancestralLore"),
    prog.unlocked,
    prog.unlocked and i18n.t("contentUI.immortalized") or i18n.t("contentUI.onTrial"),
    prog.unlocked and COL_GREEN or COL_GOLD,
    loreTxt, true
  )
  drawInfoColumn(
    rightX, botY, rightW, botH, COL_CYAN, "sword",
    i18n.t("contentUI.combatGuidance"),
    true,
    i18n.t("contentUI.recommendation"),
    COL_CYAN,
    i18n.t("achievements." .. selAch.id .. ".tactics"), false
  )
  lg.setLineWidth(1)
end

-- ============================================================================
-- MOBILE PORTRAIT 2.0 (< 720px — Neo-Arcane Touch Sanctuary & Codex)
-- ============================================================================
local function drawMobileBottomFadeAndBar(dosX, dosY, dosW, dosH, contentW, totalContentH, scrollVal, maxScrollVal, barCol, sc)
  if maxScrollVal <= 4 then return end
  if scrollVal < maxScrollVal - 6 then
    local fadeH = sc(24)
    vg.push()
    vg.setIdentity()
    cw.GRAD_BOTTOM_FADE.x0, cw.GRAD_BOTTOM_FADE.y0 = dosX, dosY + dosH - fadeH
    cw.GRAD_BOTTOM_FADE.x1, cw.GRAD_BOTTOM_FADE.y1 = dosX, dosY + dosH
    vg.setFillGradient(cw.GRAD_BOTTOM_FADE)
    vg.fillRect(dosX, dosY + dosH - fadeH, contentW, fadeH)
    vg.setFillGradient(nil)
    vg.pop()
  end
  local sbW = max(2, sc(3))
  local sbX = dosX + dosW - sbW
  local sbTrackY = dosY + sc(4)
  local sbTrackH = dosH - sc(8)
  local thumbRatio = max(0.14, min(1, dosH / max(1, totalContentH)))
  local thumbH = sbTrackH * thumbRatio
  local thumbY = sbTrackY + (scrollVal / max(1, maxScrollVal)) * (sbTrackH - thumbH)
  lg.setColor(1, 1, 1, 0.08)
  lg.rectangle("fill", sbX, sbTrackY, sbW, sbTrackH, sbW * 0.5, sbW * 0.5)
  lg.setColor(barCol[1], barCol[2], barCol[3], 0.68)
  lg.rectangle("fill", sbX, thumbY, sbW, thumbH, sbW * 0.5, sbW * 0.5)
end

local function drawMobileSectionCard(cx, cy, w, h, accentCol, iconKind, titleStr, statusOk, statusTxt, statusCol, sc, fs)
  local cCut = sc(8)
  lg.setColor(10/255, 16/255, 30/255, 0.88)
  theme.drawChamferRect("fill", cx, cy, w, h, cCut)
  lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.28)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", cx, cy, w, h, cCut)
  lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.86)
  lg.rectangle("fill", cx, cy + cCut + 1, 3, max(8, h - (cCut + 1) * 2))

  cw.drawIcon(iconKind, cx + sc(17), cy + sc(16), sc(11.5), accentCol, 1)
  local hf = theme.font("cinzel", fs(8.5), 900)
  local maxTitleW = w - sc(40)
  if statusTxt and statusTxt ~= "" then
    local sf = theme.font("outfit", fs(7.3), 800)
    local stClean = theme.utf8Upper(statusTxt)
    local sw = sf:getWidth(stClean) + sc(20)
    local sh = sc(16)
    local sx = cx + w - sw - sc(10)
    local sy = cy + sc(8)
    maxTitleW = max(sc(50), sx - (cx + sc(29)) - sc(6))
    local sCol = statusCol or (statusOk and COL_CYAN or COL_RUBY)
    lg.setColor(sCol[1], sCol[2], sCol[3], 0.14)
    theme.drawChamferRect("fill", sx, sy, sw, sh, sc(3))
    lg.setColor(sCol[1], sCol[2], sCol[3], 0.44)
    theme.drawChamferRect("line", sx, sy, sw, sh, sc(3))
    cw.drawIcon(statusOk and (iconKind == "sword" and "sparkle" or "check") or "lock", sx + sc(7.5), sy + sh * 0.5, sc(8.5), sCol, 1)
    lg.setFont(sf); lg.setColor(sCol[1], sCol[2], sCol[3], 1)
    lg.print(stClean, sx + sc(15), sy + (sh - sf:getHeight()) * 0.5)
  end
  printAutoFit(hf, theme.utf8Upper(titleStr), cx + sc(28), cy + sc(16) - hf:getHeight() * 0.5, maxTitleW, COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.98, "left")
  lg.setColor(1, 1, 1, 0.08)
  lg.line(cx + sc(11), cy + sc(29), cx + w - sc(11), cy + sc(29))
end

local function drawJourneyMonumentMobile(dosX, dosY, dosW, dosH, S, tm)
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(7.5, v * S) end

  dossierBox.x, dossierBox.y, dossierBox.w, dossierBox.h = dosX, dosY, dosW, dosH
  listBox.x, listBox.y, listBox.w, listBox.h = 0, 0, 0, 0
  stageBox.x, stageBox.y, stageBox.w, stageBox.h = 0, 0, 0, 0

  local best = progression.getBestRun()
  local ls = progression.getLifetimeStats()

  -- Empty state
  if not best then
    journeyMaxScroll = 0
    journeyScroll = 0
    local pCut = sc(10)
    lg.setColor(9/255, 14/255, 26/255, 0.90)
    theme.drawChamferRect("fill", dosX, dosY, dosW, dosH, pCut)
    lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.28)
    lg.setLineWidth(1.1)
    theme.drawChamferRect("line", dosX, dosY, dosW, dosH, pCut)
    csw.drawFadeRule(dosX + sc(24), dosY + 1.5, dosW - sc(48), COL_LAV, "center", 0.85)
    vg.push()
    vg.setIdentity()
    cw.drawGothicArches(dosX, dosY, dosW, dosH, dosX + dosW * 0.5)
    vg.pop()
    local cx, cy = dosX + dosW * 0.5, dosY + dosH * 0.40
    cw.drawSoftChamberGlow(cx, cy, sc(82), COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.82)
    local sockSz = sc(54)
    lg.setColor(12/255, 16/255, 28/255, 0.92)
    theme.drawChamferRect("fill", cx - sockSz * 0.5, cy - sockSz * 0.5, sockSz, sockSz, sc(10))
    lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.45)
    theme.drawChamferRect("line", cx - sockSz * 0.5, cy - sockSz * 0.5, sockSz, sockSz, sc(10))
    cw.drawIcon("trophy", cx, cy, sc(24), COL_MUTED, 0.92)
    lg.setFont(theme.font("cinzel", fs(8.5), 800))
    lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.95)
    lg.printf(theme.utf8Upper(i18n.t("contentUI.monument")), dosX + sc(16), cy + sc(40), dosW - sc(32), "center")
    lg.setFont(theme.font("deco", fs(15), 900))
    lg.setColor(COL_TEXT[1], COL_TEXT[2], COL_TEXT[3], 0.96)
    lg.printf(theme.utf8Upper(i18n.t("contentUI.noChronicle")), dosX + sc(16), cy + sc(58), dosW - sc(32), "center")
    theme.drawWrappedText(i18n.t("contentUI.chronicleHint"), dosX + sc(22), cy + sc(96), dosW - sc(44), theme.font("outfit", fs(10.5), 400), COL_MUTED, "center", 4)
    return
  end

  local isVic = not not best.isVictory
  local frameCol = isVic and COL_GOLD or COL_RUBY_L
  local hk = best.heroKey or "KNIGHT"
  local hc = _heroColors[hk] or COL_GOLD
  local cDef = heroIndex.getCharacter(hk)
  local weaps = best.weapons or {}
  local passives = best.passives or {}

  -- Measure full vertical scroll stack before scissoring
  local gap = sc(8)
  local tarotH = sc(178)
  local metH = sc(158)
  local wSlotH, wGap = sc(46), sc(6)
  local wRows = max(1, ceil(#weaps / 2))
  local arsH = sc(38) + ((#weaps == 0) and sc(34) or (wRows * wSlotH + max(0, wRows - 1) * wGap)) + sc(10)
  local pChipH, pGap = sc(32), sc(6)
  local pRows = max(1, ceil(#passives / 2))
  local pasH = sc(38) + ((#passives == 0) and sc(32) or (pRows * pChipH + max(0, pRows - 1) * pGap)) + sc(10)
  local milH = sc(126)
  local panH = sc(118)
  local totalContentH = tarotH + gap + metH + gap + arsH + gap + pasH + gap + milH + gap + panH + sc(10)

  journeyMaxScroll = max(0, totalContentH - dosH)
  journeyScroll = max(0, min(journeyMaxScroll, journeyScroll))
  local contentW = dosW - sc(6)
  local cardW = (journeyMaxScroll > 4) and contentW or dosW

  if theme.setSafeScissor(dosX - 1, dosY, dosW + 2, dosH) then
    local y = dosY - journeyScroll
    local cCut = sc(8)

    -- 1. Horizontal Compact Tarot Card (single chamfered frame — zero nesting!)
    lg.setColor(10/255, 13/255, 24/255, 0.94)
    theme.drawChamferRect("fill", dosX, y, cardW, tarotH, cCut)
    lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.58)
    lg.setLineWidth(1.3)
    theme.drawChamferRect("line", dosX, y, cardW, tarotH, cCut)
    csw.drawFadeRule(dosX + sc(18), y + 1.5, cardW - sc(36), frameCol, "center", 0.90)
    lg.setLineWidth(1)

    local pedW = floor(cardW * 0.42)
    local pedX, pedY, pedH = dosX + sc(8), y + sc(8), tarotH - sc(16)
    cw.drawTarotPedestal(pedX, pedY, pedW, pedH, hk, isVic, tm, {
      heroStage = true,
      compactStage = true,
      chamferCut = sc(6),
      facing = tarotFacing,
    })

    local infoX = pedX + pedW + sc(10)
    local infoW = (dosX + cardW - sc(10)) - infoX

    -- Top row: Fate badge (left) + Rotate button (right)
    local badgeH = sc(20)
    local badgeY = y + sc(10)
    local fateTxt = theme.utf8Upper(isVic and i18n.t("content.record.victory") or i18n.t("content.record.defeat"))
    local fF = theme.font("cinzel", fs(7.6), 900)
    local fW = sc(8) + sc(10) + sc(4) + fF:getWidth(fateTxt) + sc(8)
    lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.18)
    theme.drawChamferRect("fill", infoX, badgeY, fW, badgeH, sc(4))
    lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.85)
    theme.drawChamferRect("line", infoX, badgeY, fW, badgeH, sc(4))
    cw.drawIcon(isVic and "boss_crown" or "skull", infoX + sc(11), badgeY + badgeH * 0.5, sc(9.5), frameCol, 1)
    lg.setFont(fF); lg.setColor(frameCol[1], frameCol[2], frameCol[3], 1)
    lg.print(fateTxt, infoX + sc(20), badgeY + (badgeH - fF:getHeight()) * 0.5)

    local rotF = theme.font("outfit", fs(7.2), 800)
    local rotLbl = theme.utf8Upper(i18n.t("characterSelect.rotate"))
    local rotW = sc(17) + rotF:getWidth(rotLbl) + sc(9)
    local rotX = dosX + cardW - sc(10) - rotW
    if rotX > infoX + fW + sc(4) then
      local rotVis = (badgeY >= dosY and badgeY + badgeH <= dosY + dosH)
      local rotHit = rotVis and widgets.registerRect("ach_m_tarot_flip", rotX, badgeY, rotW, badgeH, function()
        if pointerDragMoved <= 10 then
          tarotFacing = -tarotFacing
          audio.play("click", 0.45, { noJitter = true })
        end
      end) or { hovered = false }
      lg.setColor(rotHit.hovered and 20/255 or 8/255, rotHit.hovered and 30/255 or 14/255, rotHit.hovered and 52/255 or 26/255, 0.88)
      theme.drawChamferRect("fill", rotX, badgeY, rotW, badgeH, sc(4))
      lg.setColor(rotHit.hovered and frameCol[1] or 1, rotHit.hovered and frameCol[2] or 1, rotHit.hovered and frameCol[3] or 1, rotHit.hovered and 0.85 or 0.24)
      theme.drawChamferRect("line", rotX, badgeY, rotW, badgeH, sc(4))
      vectorIcons.drawNavIcon("pose_rotate", rotX + sc(9), badgeY + badgeH * 0.5, sc(9), rotHit.hovered and COL_WHITE or COL_SLATE, 1)
      lg.setFont(rotF); lg.setColor(rotHit.hovered and COL_WHITE or COL_SLATE)
      lg.print(rotLbl, rotX + sc(16), badgeY + (badgeH - rotF:getHeight()) * 0.5)
    end

    local eyF = theme.font("cinzel", fs(6.8), 800)
    local eyY = badgeY + badgeH + sc(9)
    printAutoFit(eyF, theme.utf8Upper(stripStars(i18n.t("contentUI.supremeCodex"))), infoX, eyY, infoW, frameCol[1], frameCol[2], frameCol[3], 0.84, "left")

    local nmF = theme.font("deco", fs(17.5), 900)
    local nmY = eyY + eyF:getHeight() + sc(3)
    printAutoFit(nmF, theme.utf8Upper(cDef.name or hk), infoX + 1, nmY + 1.5, infoW, 0, 0, 0, 0.88, "left")
    printAutoFit(nmF, theme.utf8Upper(cDef.name or hk), infoX, nmY, infoW, hc[1], hc[2], hc[3], 1, "left")

    local tiF = theme.font("italic", fs(10.0), 400)
    local tiY = nmY + nmF:getHeight() + sc(1)
    printAutoFit(tiF, i18n.t("heroes." .. hk .. ".title"), infoX, tiY, infoW, COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.94, "left")

    local nextY = tiY + tiF:getHeight() + sc(8)
    if type(best.date) == "string" and best.date ~= "" then
      local dF = theme.font("outfit", fs(8.0), 600)
      cw.drawIcon("timer", infoX + sc(5), nextY + dF:getHeight() * 0.5, sc(9), COL_LAV, 0.92)
      printAutoFit(dF, i18n.t("contentUI.recordedOn", { value1 = best.date }), infoX + sc(13), nextY, infoW - sc(13), COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.95, "left")
      nextY = nextY + dF:getHeight() + sc(7)
    end

    local qTxt = "“" .. (isVic and i18n.t("contentUI.victoryQuote") or i18n.t("contentUI.defeatQuote")) .. "”"
    theme.drawWrappedText(qTxt, infoX, nextY, infoW, theme.font("italic", fs(9.2), 400), COL_SLATE, "left", 2)

    y = y + tarotH + gap

    -- 2. Metrics Grid (2x3)
    local mGap = sc(6)
    local mW = (cardW - mGap) * 0.5
    local mH = (metH - mGap * 2) / 3
    local mlF = theme.font("outfit", fs(7.1), 800)
    local mvHeroF = theme.font("cinzel", fs(14.5), 900)
    local mvF = theme.font("mono", fs(12.6), 700)
    local function drawMobileMetric(ci, ri, icon, lbl, val, vCol, bgCol, isHero)
      local px = dosX + ci * (mW + mGap)
      local py = y + ri * (mH + mGap)
      local mCut = sc(6)
      if isHero then
        cw.fillLinearRoundRect(px, py, mW, mH, 6, cw.GRAD_SCORE_PILL)
        lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.62)
        lg.setLineWidth(1.1)
      else
        lg.setColor(11/255, 16/255, 29/255, 0.90)
        theme.drawChamferRect("fill", px, py, mW, mH, mCut)
        lg.setColor(1, 1, 1, 0.12)
        lg.setLineWidth(1.0)
      end
      theme.drawChamferRect("line", px, py, mW, mH, mCut)
      local ibSz = sc(28)
      local ibX, ibY = px + sc(8), py + (mH - ibSz) * 0.5
      lg.setColor(bgCol[1], bgCol[2], bgCol[3], 0.14)
      theme.drawChamferRect("fill", ibX, ibY, ibSz, ibSz, sc(4))
      lg.setColor(bgCol[1], bgCol[2], bgCol[3], 0.42)
      theme.drawChamferRect("line", ibX, ibY, ibSz, ibSz, sc(4))
      cw.drawIcon(icon, ibX + ibSz * 0.5, ibY + ibSz * 0.5, sc(12.5), bgCol, 1)
      local tx = ibX + ibSz + sc(8)
      local tw = (px + mW - sc(6)) - tx
      local vf = isHero and mvHeroF or mvF
      local ly = py + (mH - (mlF:getHeight() + vf:getHeight() + sc(1))) * 0.5
      printAutoFit(mlF, theme.utf8Upper(lbl), tx, ly, tw, isHero and COL_GOLD[1] or COL_MUTED[1], isHero and COL_GOLD[2] or COL_MUTED[2], isHero and COL_GOLD[3] or COL_MUTED[3], 0.96, "left")
      printAutoFit(vf, val, tx, ly + mlF:getHeight() + sc(1), tw, vCol[1], vCol[2], vCol[3], 1, "left")
    end

    drawMobileMetric(0, 0, "trophy",      i18n.t("contentUI.legendScore"),    i18n.formatNumber(best.score or 0), COL_GOLD, COL_GOLD, true)
    drawMobileMetric(1, 0, "timer",       i18n.t("contentUI.survival"),       theme.formatClock(best.seconds or 0), COL_TEXT, COL_AMBER, false)
    drawMobileMetric(0, 1, "wave_swords", i18n.t("contentUI.highestHorde"),   i18n.t("wave.title", { number = best.wave or 1 }), COL_CYAN, COL_CYAN, false)
    drawMobileMetric(1, 1, "skull",       i18n.t("contentUI.totalKills"),     i18n.formatNumber(best.kills or 0), COL_RUBY_L, COL_RUBY, false)
    drawMobileMetric(0, 2, "sparkle",     i18n.t("contentUI.ascension"),      i18n.t("contentUI.level", { value1 = best.level or 1 }), COL_PURPLE, COL_PURPLE, false)
    drawMobileMetric(1, 2, "soul_coin",   i18n.t("contentUI.soulsCollected"), "+" .. i18n.formatNumber(best.souls or 0), COL_GOLD, COL_GOLD, false)
    y = y + metH + gap

    -- 3. Arsenal Consagrado (2-column grid showing 100% of weapons + HD icons!)
    drawMobileSectionCard(dosX, y, cardW, arsH, COL_GOLD, "sword", i18n.t("contentUI.arsenalConsecrated"), true, nil, nil, sc, fs)
    if #weaps == 0 then
      lg.setFont(theme.font("italic", fs(9.5), 400))
      lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
      lg.printf(i18n.t("contentUI.noWeapons"), dosX + sc(12), y + sc(44), cardW - sc(24), "center")
    else
      local cols = (#weaps == 1) and 1 or 2
      local innerW = cardW - sc(22)
      local slotW = (innerW - (cols - 1) * wGap) / cols
      local wnF = theme.font("cinzel", fs(8.0), 800)
      local wlF = theme.font("outfit", fs(7.6), 600)
      local ftF = theme.font("outfit", fs(6.6), 800)
      local fusTxt = theme.utf8Upper(i18n.t("contentUI.fusion"))
      for i = 1, #weaps do
        local w = weaps[i]
        local ci = (i - 1) % cols
        local ri = floor((i - 1) / cols)
        local sx = dosX + sc(11) + ci * (slotW + wGap)
        local sy = y + sc(37) + ri * (wSlotH + wGap)
        local wName, _, cardKey = resolveSavedWeapon(w)
        local isEvo = not not w.evolved
        if isEvo then
          cw.fillLinearRoundRect(sx, sy, slotW, wSlotH, 5, cw.GRAD_WPN_EVO)
          lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.80)
        else
          lg.setColor(12/255, 16/255, 28/255, 0.90)
          theme.drawChamferRect("fill", sx, sy, slotW, wSlotH, sc(5))
          lg.setColor(1, 1, 1, 0.14)
        end
        lg.setLineWidth(1.0)
        theme.drawChamferRect("line", sx, sy, slotW, wSlotH, sc(5))
        local icSz = sc(28)
        local ixW, iyW = sx + sc(7), sy + (wSlotH - icSz) * 0.5
        lg.setColor(5/255, 7/255, 14/255, 0.90)
        theme.drawChamferRect("fill", ixW, iyW, icSz, icSz, sc(4))
        lg.setColor(isEvo and COL_GOLD[1] or 1, isEvo and COL_GOLD[2] or 1, isEvo and COL_GOLD[3] or 1, isEvo and 0.78 or 0.14)
        theme.drawChamferRect("line", ixW, iyW, icSz, icSz, sc(4))
        icons.drawCard(cardKey, ixW + icSz * 0.5, iyW + icSz * 0.5, icSz * 0.86, 1, 1, 1, 1)

        local txW = ixW + icSz + sc(6)
        local maxTW = (sx + slotW - sc(6)) - txW
        printAutoFit(wnF, theme.utf8Upper(wName), txW, sy + sc(6), maxTW, COL_TEXT[1], COL_TEXT[2], COL_TEXT[3], 0.98, "left")
        local lvlTxt = i18n.t("contentUI.level", { value1 = w.level or 1 })
        lg.setFont(wlF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.95)
        lg.print(lvlTxt, txW, sy + wSlotH - wlF:getHeight() - sc(7))
        if isEvo then
          local fW2 = sc(9) + ftF:getWidth(fusTxt) + sc(6)
          local fx = txW + wlF:getWidth(lvlTxt) + sc(4)
          local fy = sy + wSlotH - sc(18)
          if fx + fW2 <= sx + slotW - sc(4) then
            lg.setColor(241/255, 196/255, 15/255, 0.20)
            theme.drawChamferRect("fill", fx, fy, fW2, sc(13), sc(3))
            lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.52)
            theme.drawChamferRect("line", fx, fy, fW2, sc(13), sc(3))
            csw.drawStar4(fx + sc(6), fy + sc(6.5), sc(2.4), COL_GOLD, 1)
            lg.setFont(ftF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
            lg.print(fusTxt, fx + sc(11), fy + (sc(13) - ftF:getHeight()) * 0.5)
          end
        end
      end
    end
    y = y + arsH + gap

    -- 4. Bênçãos & Transmutações Ativas (2-column grid + HD icons!)
    drawMobileSectionCard(dosX, y, cardW, pasH, COL_CYAN, "sparkle", i18n.t("contentUI.activeTransmutations", { value1 = #passives }), true, nil, nil, sc, fs)
    if #passives == 0 then
      lg.setFont(theme.font("italic", fs(9.5), 400))
      lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
      lg.printf(i18n.t("contentUI.noCollectedBlessings"), dosX + sc(12), y + sc(44), cardW - sc(24), "center")
    else
      local innerW = cardW - sc(22)
      local chipW = (innerW - pGap) * 0.5
      local pnF = theme.font("outfit", fs(8.2), 600)
      local pvF = theme.font("mono", fs(7.8), 700)
      for i = 1, #passives do
        local ci = (i - 1) % 2
        local ri = floor((i - 1) / 2)
        local px = dosX + sc(11) + ci * (chipW + pGap)
        local py = y + sc(37) + ri * (pChipH + pGap)
        local pid, pName, pVal, pCardKey = resolveSavedPassive(passives[i])
        local pt = PASSIVE_THEME[pid] or PASSIVE_THEME.dmg
        lg.setColor(12/255, 16/255, 28/255, 0.88)
        theme.drawChamferRect("fill", px, py, chipW, pChipH, sc(5))
        lg.setColor(pt.col[1], pt.col[2], pt.col[3], 0.36)
        theme.drawChamferRect("line", px, py, chipW, pChipH, sc(5))
        local icSz = sc(19)
        icons.drawCard(pCardKey, px + sc(6) + icSz * 0.5, py + pChipH * 0.5, icSz, 1, 1, 1, 1)
        local valW = (pVal ~= "") and (pvF:getWidth(pVal) + sc(8)) or 0
        local nameX = px + sc(10) + icSz
        local maxNW = max(sc(26), (px + chipW - sc(6) - (valW > 0 and (valW + sc(4)) or 0)) - nameX)
        printAutoFit(pnF, pName, nameX, py + (pChipH - pnF:getHeight()) * 0.5, maxNW, COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.98, "left")
        if valW > 0 then
          local vx = px + chipW - sc(5) - valW
          local vh = pChipH - sc(10)
          local vy = py + sc(5)
          lg.setColor(241/255, 196/255, 15/255, 0.14)
          theme.drawChamferRect("fill", vx, vy, valW, vh, sc(3))
          lg.setFont(pvF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
          lg.printf(pVal, vx, vy + (vh - pvF:getHeight()) * 0.5, valW, "center")
        end
      end
    end
    y = y + pasH + gap

    -- 5. Marcos Históricos da Conta (3x2 grid — finally populated!)
    drawMobileSectionCard(dosX, y, cardW, milH, COL_LAV, "keystone", i18n.t("contentUI.milestones"), true, nil, nil, sc, fs)
    local lGap = sc(6)
    local lcW = (cardW - sc(22) - lGap * 2) / 3
    local lcH = (milH - sc(46) - lGap) * 0.5
    local llF = theme.font("outfit", fs(6.8), 800)
    local lvF = theme.font("mono", fs(11.6), 700)
    local function drawMobileMilestone(ci, ri, lbl, val, vCol)
      local cx = dosX + sc(11) + ci * (lcW + lGap)
      local cy = y + sc(36) + ri * (lcH + lGap)
      lg.setColor(7/255, 11/255, 22/255, 0.84)
      theme.drawChamferRect("fill", cx, cy, lcW, lcH, sc(5))
      lg.setColor(1, 1, 1, 0.08)
      theme.drawChamferRect("line", cx, cy, lcW, lcH, sc(5))
      local cleanLbl = theme.utf8Upper(tostring(lbl):gsub(":%s*$", ""))
      local bh = llF:getHeight() + lvF:getHeight() + sc(2)
      local ty = cy + (lcH - bh) * 0.5
      printAutoFit(llF, cleanLbl, cx + sc(4), ty, lcW - sc(8), COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.94, "center")
      printAutoFit(lvF, val, cx + sc(4), ty + llF:getHeight() + sc(2), lcW - sc(8), vCol[1], vCol[2], vCol[3], 1, "center")
    end
    drawMobileMilestone(0, 0, i18n.t("contentUI.totalKills"),      i18n.formatNumber(ls.totalKills or 0),        COL_RUBY_L)
    drawMobileMilestone(1, 0, i18n.t("contentUI.maxKills"),        i18n.formatNumber(ls.singleRunMaxKills or 0), COL_RUBY)
    drawMobileMilestone(2, 0, i18n.t("contentUI.timeRecord"),      theme.formatClock(ls.maxSurvivalSeconds or 0), COL_AMBER)
    drawMobileMilestone(0, 1, i18n.t("contentUI.openedChests"),    i18n.formatNumber(ls.totalChestsOpened or 0), COL_GOLD)
    drawMobileMilestone(1, 1, trFallback("contentUI.totalEvolutions", "FUSÕES"), i18n.formatNumber(ls.totalEvolutions or 0), COL_CYAN)
    drawMobileMilestone(2, 1, trFallback("contentUI.runsPlayed", "PARTIDAS"),    i18n.formatNumber(ls.runsPlayed or 0),      COL_LAV)
    y = y + milH + gap

    -- 6. Panteão dos Campeões (5 hero record mini-columns)
    drawMobileSectionCard(dosX, y, cardW, panH, COL_PURPLE, "boss_crown", trFallback("contentUI.heroPantheon", "PANTEÃO DOS CAMPEÕES"), true, nil, nil, sc, fs)
    local hGap = sc(5)
    local pntW = cardW - sc(20)
    local hColW = (pntW - hGap * 4) / 5
    local pntY, pntH = y + sc(36), panH - sc(45)
    local hnF = theme.font("cinzel", fs(7.2), 800)
    local hsF = theme.font("mono", fs(7.4), 700)
    local htF = theme.font("outfit", fs(6.8), 600)
    for i = 1, #HERO_ORDER do
      local hk2 = HERO_ORDER[i]
      local hx = dosX + sc(10) + (i - 1) * (hColW + hGap)
      local hUnlocked = progression.isHeroUnlocked(hk2)
      local rec = progression.getHeroRecord(hk2)
      local hasRuns = rec and (rec.runsPlayed or 0) > 0
      local hCol = _heroColors[hk2]
      lg.setColor(hasRuns and 12/255 or 7/255, hasRuns and 17/255 or 10/255, hasRuns and 30/255 or 18/255, hasRuns and 0.90 or 0.62)
      theme.drawChamferRect("fill", hx, pntY, hColW, pntH, sc(5))
      if hasRuns then
        lg.setColor(hCol[1], hCol[2], hCol[3], (rec.victories or 0) > 0 and 0.56 or 0.28)
      else
        lg.setColor(1, 1, 1, hUnlocked and 0.10 or 0.06)
      end
      theme.drawChamferRect("line", hx, pntY, hColW, pntH, sc(5))
      local hCx = hx + hColW * 0.5
      if hUnlocked then
        vectorIcons.drawHeroEmblem(hk2, hCx, pntY + pntH * 0.25, sc(17), hasRuns and hCol or COL_MUTED, hasRuns and 1 or 0.52)
      else
        vectorIcons.drawNavIcon("lock", hCx, pntY + pntH * 0.25, sc(14), COL_DIM, 0.72)
      end
      printAutoFit(hnF, theme.utf8Upper(HERO_SHORT_NAME[hk2]), hx + sc(2), pntY + pntH * 0.45, hColW - sc(4), hUnlocked and (hasRuns and COL_TEXT[1] or COL_MUTED[1]) or COL_DIM[1], hUnlocked and (hasRuns and COL_TEXT[2] or COL_MUTED[2]) or COL_DIM[2], hUnlocked and (hasRuns and COL_TEXT[3] or COL_MUTED[3]) or COL_DIM[3], 1, "center")
      if hasRuns then
        if (rec.victories or 0) > 0 then
          local vStr = i18n.t("contentUI.victoriesShort", { value1 = rec.victories })
          if vStr == "contentUI.victoriesShort" then vStr = tostring(rec.victories) .. "V" end
          printAutoFit(hsF, vStr, hx + sc(2), pntY + pntH * 0.64, hColW - sc(4), COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1, "center")
        else
          printAutoFit(hsF, i18n.t("contentUI.wave", { value1 = rec.highestWave or 1 }), hx + sc(2), pntY + pntH * 0.64, hColW - sc(4), COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.96, "center")
        end
        printAutoFit(htF, theme.formatClock(rec.bestSeconds or 0), hx + sc(2), pntY + pntH * 0.80, hColW - sc(4), COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.90, "center")
      elseif hUnlocked then
        printAutoFit(htF, trFallback("contentUI.noRunsYet", "Sem partidas"), hx + sc(2), pntY + pntH * 0.68, hColW - sc(4), COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.88, "center")
      else
        printAutoFit(htF, trFallback("contentUI.lockedShort", "Selado"), hx + sc(2), pntY + pntH * 0.68, hColW - sc(4), COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.78, "center")
      end
    end

    theme.setSafeScissor()
  end

  drawMobileBottomFadeAndBar(dosX, dosY, dosW, dosH, cardW, totalContentH, journeyScroll, journeyMaxScroll, frameCol, sc)
end

local function drawMobileHeaderAndModes(viewW, stageX, stageW, S, sc, fs, achs, compCount, earnedGold)
  local padX = stageX
  local totalAchs = max(1, #achs)
  local pct = compCount / totalAchs

  -- A. Unified Neo-Arcane Top Bar (50*S — reclaims ~110px over legacy header + footer!)
  local hdrH = sc(50)
  lg.setColor(6/255, 10/255, 22/255, 0.90)
  lg.rectangle("fill", 0, 0, viewW, hdrH)
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.24)
  lg.setLineWidth(1.1)
  lg.line(0, hdrH, viewW, hdrH)
  csw.drawFadeRule(padX, hdrH, stageW * 0.72, COL_LAV, "right_to_left", 0.85)
  lg.setLineWidth(1)

  -- Left: Chamfered < ALTAR back button
  local backW, backH = sc(70), sc(34)
  local backY = floor((hdrH - backH) * 0.5)
  local bCut = sc(6)
  local altarLbl = theme.utf8Upper(trFallback("contentUI.altarShort", "ALTAR"))
  local backHit = widgets.registerRect("ach_back", padX, backY, backW, backH, closeScreen)
  lg.setColor(backHit.hovered and 24/255 or 10/255, backHit.hovered and 22/255 or 16/255, backHit.hovered and 52/255 or 32/255, 0.94)
  theme.drawChamferRect("fill", padX, backY, backW, backH, bCut)
  lg.setColor(backHit.hovered and COL_LAV[1] or 180/255, backHit.hovered and COL_LAV[2] or 186/255, backHit.hovered and COL_LAV[3] or 224/255, backHit.hovered and 0.96 or 0.34)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", padX, backY, backW, backH, bCut)
  local bCol = backHit.hovered and COL_WHITE or COL_SLATE
  vectorIcons.drawNavIcon("chevron_left", padX + sc(12), backY + backH * 0.5, sc(11), bCol, 1)
  local backF = theme.font("cinzel", fs(8.8), 800)
  printAutoFit(backF, altarLbl, padX + sc(21), backY + (backH - backF:getHeight()) * 0.5, backW - sc(26), bCol[1], bCol[2], bCol[3], 1, "left")

  -- Right: Compact Telemetry Chip (25/25 + bar + ★ +13.500)
  local statW, statH = sc(88), sc(34)
  local statX = viewW - padX - statW
  local statY = backY
  lg.setColor(8/255, 14/255, 28/255, 0.92)
  theme.drawChamferRect("fill", statX, statY, statW, statH, bCut)
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.28)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", statX, statY, statW, statH, bCut)
  local stValF = theme.font("cinzel", fs(8.4), 900)
  local stSubF = theme.font("mono", fs(7.4), 700)
  printAutoFit(stValF, compCount .. "/" .. #achs, statX + sc(6), statY + sc(3), statW - sc(12), COL_LAV[1], COL_LAV[2], COL_LAV[3], 1, "center")
  local miniBarX, miniBarY, miniBarW, miniBarH = statX + sc(10), statY + sc(16), statW - sc(20), max(2, sc(3))
  lg.setColor(1, 1, 1, 0.12)
  lg.rectangle("fill", miniBarX, miniBarY, miniBarW, miniBarH, 1, 1)
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.94)
  lg.rectangle("fill", miniBarX, miniBarY, max(2, miniBarW * pct), miniBarH, 1, 1)
  local sStr = "+" .. i18n.formatNumber(earnedGold)
  local sIconSz = sc(8.5)
  local sStartX = statX + (statW - (sIconSz + sc(3) + stSubF:getWidth(sStr))) * 0.5
  cw.drawIcon("star5", sStartX + sIconSz * 0.5, statY + sc(26), sIconSz, COL_GOLD, 1)
  lg.setFont(stSubF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.98)
  lg.print(sStr, sStartX + sIconSz + sc(3), statY + sc(21))

  -- Center: Eyebrow + Monumental Title safely fitted between Back & Telemetry
  local ctrX = padX + backW + sc(8)
  local ctrW = max(60, statX - ctrX - sc(8))
  local eyTxt = theme.utf8Upper((i18n.t("contentUI.achievementsEyebrow"):match("^[^•]+") or "CÓDICE ANCESTRAL")):gsub("%s+$", "")
  local eyF = theme.font("cinzel", fs(6.6), 800)
  printAutoFit(eyF, eyTxt, ctrX, sc(9), ctrW, COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.90, "center")
  local titleTxt = theme.utf8Upper(i18n.t("contentUI.achievementGrimoire"))
  local titleF = theme.font("deco", fs(11.6), 900)
  local titleY = sc(22)
  printAutoFit(titleF, titleTxt, ctrX + 1, titleY + 1.5, ctrW, 0, 0, 0, 0.90, "center")
  printAutoFit(titleF, titleTxt, ctrX, titleY + 0.5, ctrW, COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.34, "center")
  printAutoFit(titleF, titleTxt, ctrX, titleY, ctrW, 1, 1, 1, 1, "center")

  local curY = hdrH + sc(6)

  -- B. Primary 2-Mode Segmented Capsule (MAIOR JORNADA | CONQUISTAS (25))
  local modeH, modePad, modeGap = sc(30), sc(3), sc(3)
  local halfW = floor((stageW - modePad * 2 - modeGap) * 0.5)
  local modeF = theme.font("cinzel", fs(7.6), 700)
  lg.setColor(5/255, 9/255, 20/255, 0.88)
  theme.drawChamferRect("fill", stageX, curY, stageW, modeH, sc(6))
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.22)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", stageX, curY, stageW, modeH, sc(6))

  local function drawMobileModeBtn(id, tx, tw, lbl, col, isAct, onClick)
    local ty, th = curY + modePad, modeH - modePad * 2
    local hit = widgets.registerRect(id, tx, ty, tw, th, onClick)
    if isAct then
      lg.setColor(col[1], col[2], col[3], 0.19)
      theme.drawChamferRect("fill", tx, ty, tw, th, sc(4))
      lg.setColor(col[1], col[2], col[3], 0.80)
      lg.setLineWidth(1.1)
      theme.drawChamferRect("line", tx, ty, tw, th, sc(4))
      lg.setColor(col[1], col[2], col[3], 0.96)
      lg.rectangle("fill", tx + sc(8), ty + th - 2, max(8, tw - sc(16)), 2)
    elseif hit.hovered then
      lg.setColor(1, 1, 1, 0.06)
      theme.drawChamferRect("fill", tx, ty, tw, th, sc(4))
    end
    local dotSpace = sc(8)
    local rw = modeF:getWidth(lbl)
    local maxLW = tw - sc(10) - dotSpace
    local sxScale = (rw > maxLW) and (maxLW / rw) or 1
    local sx = floor(tx + (tw - (dotSpace + rw * sxScale)) * 0.5 + 0.5)
    local cy = floor(ty + th * 0.5 + 0.5)
    lg.setColor(col[1], col[2], col[3], isAct and 1 or 0.52)
    lg.circle("fill", sx + sc(2.2), cy, sc(2.2), 10)
    lg.setFont(modeF)
    if isAct then lg.setColor(1, 1, 1, 1) else lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.90) end
    lg.print(lbl, sx + dotSpace, floor(cy - modeF:getHeight() * 0.5 + 0.5), 0, sxScale, 1)
  end

  local mLbl1 = theme.utf8Upper(i18n.t("contentUI.greatestJourney"))
  local mLbl2 = theme.utf8Upper(trFallback("contentUI.achievementsShort", "CONQUISTAS")) .. " (" .. tostring(#achs) .. ")"
  drawMobileModeBtn("ach_m_mode_journey", stageX + modePad, halfW, mLbl1, COL_GOLD, activeTab == "JOURNEY", function()
    if activeTab ~= "JOURNEY" then
      activeTab = "JOURNEY"
      journeyScroll = 0
      audio.play("click", 0.5, { noJitter = true })
    end
  end)
  drawMobileModeBtn("ach_m_mode_codex", stageX + modePad + halfW + modeGap, stageW - modePad * 2 - modeGap - halfW, mLbl2, COL_LAV, activeTab ~= "JOURNEY", function()
    if activeTab == "JOURNEY" then
      activeTab = lastAchTab or "ALL"
      listScroll = 0
      dossierScroll = 0
      scrollToSelected = true
      audio.play("click", 0.5, { noJitter = true })
    end
  end)
  curY = curY + modeH + sc(6)
  return curY
end

local function drawMobileAchievementDossier(dosX, dosY, dosW, dosH, selAch, S, sc, fs, tm)
  dossierBox.x, dossierBox.y, dossierBox.w, dossierBox.h = dosX, dosY, dosW, dosH
  stageBox.x, stageBox.y, stageBox.w, stageBox.h = 0, 0, 0, 0

  if not selAch then
    dossierMaxScroll = 0
    dossierScroll = 0
    lg.setColor(9/255, 14/255, 26/255, 0.90)
    theme.drawChamferRect("fill", dosX, dosY, dosW, dosH, sc(8))
    lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.24)
    theme.drawChamferRect("line", dosX, dosY, dosW, dosH, sc(8))
    theme.drawWrappedText(trFallback("contentUI.noMatchingAchievements", "Nenhuma conquista corresponde a este filtro."), dosX + sc(20), dosY + dosH * 0.42, dosW - sc(40), theme.font("outfit", fs(11), 500), COL_MUTED, "center", 3)
    return
  end

  local prog = _progById[selAch.id] or progression.getAchievementProgress(selAch)
  local tc = M.getTierColor(selAch.tierId)
  local tLbl = tierLabel(selAch.tierId)
  local cCol = CAT_COLORS[selAch.category] or COL_LAV

  local gap = sc(8)
  local stageH = sc(212)
  local progH = sc(94)
  local contentW = dosW - sc(6)
  local loreTxt = "“" .. i18n.t("achievements." .. selAch.id .. ".lore") .. "”"
  local tacTxt = i18n.t("achievements." .. selAch.id .. ".tactics")
  local loreF = theme.font("italic", fs(10.5), 400)
  local tacF = theme.font("outfit", fs(10.5), 500)
  local _, lLines = loreF:getWrap(loreTxt, contentW - sc(26))
  local _, tLines = tacF:getWrap(tacTxt, contentW - sc(26))
  local loreBoxH = sc(38) + max(1, #lLines) * loreF:getHeight() * 1.24 + sc(14)
  local tacBoxH = sc(38) + max(1, #tLines) * tacF:getHeight() * 1.24 + sc(14)
  local totalContentH = stageH + gap + progH + gap + loreBoxH + gap + tacBoxH + sc(10)

  dossierMaxScroll = max(0, totalContentH - dosH)
  dossierScroll = max(0, min(dossierMaxScroll, dossierScroll))
  local cardW = (dossierMaxScroll > 4) and contentW or dosW

  if theme.setSafeScissor(dosX - 1, dosY, dosW + 2, dosH) then
    local y = dosY - dossierScroll

    -- 1. Consecration Chamber (swipeable left/right!)
    local visTop = max(dosY, y)
    local visBot = min(dosY + dosH, y + stageH)
    if visBot > visTop then
      stageBox.x, stageBox.y, stageBox.w, stageBox.h = dosX, visTop, cardW, visBot - visTop
    end
    local stageDrawX = dosX + ((pointerMode == "stage_swipe") and (stageSwipeDx * 0.22) or 0)
    drawAchievementChamberVisual(selAch, prog, stageDrawX, y, cardW, stageH, S, tm, { compact = true })

    -- Top-left: single category pill
    local catPillTxt = theme.utf8Upper(catFull(selAch.category))
    local cpF = theme.font("cinzel", fs(7.2), 800)
    local cpH = sc(20)
    local cpW = sc(9) + cpF:getWidth(catPillTxt) + sc(9)
    lg.setColor(6/255, 10/255, 18/255, 0.88)
    theme.drawChamferRect("fill", dosX + sc(9), y + sc(9), cpW, cpH, sc(4))
    lg.setColor(cCol[1], cCol[2], cCol[3], 0.68)
    theme.drawChamferRect("line", dosX + sc(9), y + sc(9), cpW, cpH, sc(4))
    lg.setFont(cpF); lg.setColor(cCol[1], cCol[2], cCol[3], 1)
    lg.printf(catPillTxt, dosX + sc(9), y + sc(9) + (cpH - cpF:getHeight()) * 0.5, cpW, "center")

    -- Top-right: single status pill (+ Rotate for Hero achievements)
    local spTxt = theme.utf8Upper(prog.unlocked and i18n.t("contentUI.gloriousCompletion") or i18n.t("contentUI.inProgress"))
    local spCol = prog.unlocked and COL_GREEN or COL_GOLD
    local spF = theme.font("outfit", fs(7.2), 800)
    local spW = sc(8) + sc(10) + sc(4) + spF:getWidth(spTxt) + sc(8)
    local spX = dosX + cardW - spW - sc(9)
    lg.setColor(6/255, 10/255, 18/255, 0.90)
    theme.drawChamferRect("fill", spX, y + sc(9), spW, cpH, sc(4))
    lg.setColor(spCol[1], spCol[2], spCol[3], 0.68)
    theme.drawChamferRect("line", spX, y + sc(9), spW, cpH, sc(4))
    cw.drawIcon(prog.unlocked and "check" or "timer", spX + sc(11), y + sc(9) + cpH * 0.5, sc(9), spCol, 1)
    lg.setFont(spF); lg.setColor(spCol[1], spCol[2], spCol[3], 1)
    lg.print(spTxt, spX + sc(19), y + sc(9) + (cpH - spF:getHeight()) * 0.5)

    if selAch.heroKey then
      local ctlY = y + sc(9) + cpH + sc(6)
      local ctlH = sc(21)
      local ctlF = theme.font("outfit", fs(7.4), 800)
      local flipLbl = theme.utf8Upper(i18n.t("characterSelect.rotate"))
      local flipW = sc(11) + sc(4) + ctlF:getWidth(flipLbl) + sc(11)
      local flipX = dosX + cardW - sc(9) - flipW
      local ctlVisible = (ctlY >= dosY and ctlY + ctlH <= dosY + dosH)
      local flipHit = ctlVisible and widgets.registerRect("ach_m_hero_flip", flipX, ctlY, flipW, ctlH, function()
        if pointerDragMoved <= 10 then
          achHeroFacing = -achHeroFacing
          audio.play("click", 0.45, { noJitter = true })
        end
      end) or { hovered = false }
      lg.setColor(flipHit.hovered and 20/255 or 8/255, flipHit.hovered and 32/255 or 14/255, flipHit.hovered and 52/255 or 26/255, 0.88)
      theme.drawChamferRect("fill", flipX, ctlY, flipW, ctlH, sc(4))
      lg.setColor(flipHit.hovered and tc[1] or 1, flipHit.hovered and tc[2] or 1, flipHit.hovered and tc[3] or 1, flipHit.hovered and 0.85 or 0.24)
      theme.drawChamferRect("line", flipX, ctlY, flipW, ctlH, sc(4))
      vectorIcons.drawNavIcon("pose_rotate", flipX + sc(10), ctlY + ctlH * 0.5, sc(9.5), flipHit.hovered and COL_WHITE or COL_SLATE, 1)
      lg.setFont(ctlF); lg.setColor(flipHit.hovered and COL_WHITE or COL_SLATE)
      lg.print(flipLbl, flipX + sc(18), ctlY + (ctlH - ctlF:getHeight()) * 0.5)
    end

    -- Bottom scrim overlay: Title + single Tier badge + Description
    local nmF = theme.font("deco", fs(17.2), 900)
    local descF = theme.font("outfit", fs(9.8), 500)
    local aName = theme.utf8Upper(i18n.t("achievements." .. selAch.id .. ".title"))
    local descStr = i18n.t("achievements." .. selAch.id .. ".description", { target = i18n.formatNumber(prog.target) })
    local tierF = theme.font("cinzel", fs(7.6), 800)
    local tbW = tierF:getWidth(tLbl) + sc(16)
    local tbH = sc(20)
    local _, dLines = descF:getWrap(descStr, cardW - sc(24))
    local descBlockH = min(2, max(1, #dLines)) * descF:getHeight() * 1.18
    local descY = y + stageH - sc(10) - descBlockH
    local titleY = descY - nmF:getHeight() - sc(3)
    local maxTitleW = cardW - tbW - sc(32)
    printAutoFit(nmF, aName, dosX + sc(13), titleY + 1.5, maxTitleW, 0, 0, 0, 0.90, "left")
    printAutoFit(nmF, aName, dosX + sc(12), titleY, maxTitleW, prog.unlocked and tc[1] or 1, prog.unlocked and tc[2] or 1, prog.unlocked and tc[3] or 1, 1, "left")

    local tbX = dosX + cardW - tbW - sc(10)
    local tbY = titleY + floor((nmF:getHeight() - tbH) * 0.5)
    lg.setColor(6/255, 10/255, 18/255, 0.88)
    theme.drawChamferRect("fill", tbX, tbY, tbW, tbH, sc(4))
    lg.setColor(tc[1], tc[2], tc[3], 0.72)
    theme.drawChamferRect("line", tbX, tbY, tbW, tbH, sc(4))
    lg.setFont(tierF); lg.setColor(tc[1], tc[2], tc[3], 1)
    lg.printf(tLbl, tbX, tbY + (tbH - tierF:getHeight()) * 0.5, tbW, "center")
    theme.drawWrappedText(descStr, dosX + sc(12), descY, cardW - sc(24), descF, COL_BODY, "left", 2)

    y = y + stageH + gap

    -- 2. Progress & Rewards Card
    local cCut = sc(8)
    lg.setColor(10/255, 16/255, 30/255, 0.88)
    theme.drawChamferRect("fill", dosX, y, cardW, progH, cCut)
    lg.setColor(tc[1], tc[2], tc[3], 0.28)
    theme.drawChamferRect("line", dosX, y, cardW, progH, cCut)
    lg.setColor(tc[1], tc[2], tc[3], 0.86)
    lg.rectangle("fill", dosX, y + cCut + 1, 3, max(8, progH - (cCut + 1) * 2))

    local pPad = sc(12)
    local pLblF = theme.font("outfit", fs(7.5), 800)
    local pMonoF = theme.font("mono", fs(8.8), 700)
    local reqStr = formatAchievementRequirement(selAch, prog)
    local fracStr = formatAchievementFraction(selAch, prog)
    local pctTxt = tostring(floor(prog.ratio * 100 + 0.5)) .. "%"
    lg.setFont(pLblF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.96)
    lg.print(theme.utf8Upper(i18n.t("contentUI.progress")) .. "  •  " .. theme.utf8Upper(reqStr), dosX + pPad, y + sc(10))
    printAutoFit(pMonoF, fracStr .. " (" .. pctTxt .. ")", dosX + pPad, y + sc(9), cardW - pPad * 2, prog.unlocked and COL_GREEN[1] or COL_CYAN[1], prog.unlocked and COL_GREEN[2] or COL_CYAN[2], prog.unlocked and COL_GREEN[3] or COL_CYAN[3], 1, "right")
    csw.drawLaserBar(dosX + pPad, y + sc(28), cardW - pPad * 2, sc(8), prog.ratio, prog.unlocked and { 46/255, 204/255, 113/255 } or { 108/255, 92/255, 231/255 }, prog.unlocked and COL_GREEN or COL_CYAN)

    lg.setColor(1, 1, 1, 0.08)
    lg.line(dosX + pPad, y + sc(45), dosX + cardW - pPad, y + sc(45))

    local halfCW = (cardW - pPad * 2 - sc(12)) * 0.5
    local midDivX = dosX + cardW * 0.5
    lg.line(midDivX, y + sc(52), midDivX, y + progH - sc(10))
    local vF = theme.font("cinzel", fs(10.8), 900)
    local subLblY = y + sc(53)
    local subValY = y + sc(68)
    cw.drawIcon("soul_coin", dosX + pPad + sc(5), subLblY + pLblF:getHeight() * 0.5, sc(9.5), COL_GOLD, 1)
    lg.setFont(pLblF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.96)
    lg.print(theme.utf8Upper(i18n.t("contentUI.reward")), dosX + pPad + sc(14), subLblY)
    printAutoFit(vF, i18n.t("contentUI.soulsReward", { value1 = i18n.formatNumber(selAch.rewardGold or 0) }), dosX + pPad, subValY, halfCW, COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1, "left")

    local ulX = midDivX + sc(10)
    local unlCol = selAch.heroKey and COL_LAV or COL_MUTED
    cw.drawIcon("keystone", ulX + sc(5), subLblY + pLblF:getHeight() * 0.5, sc(9.5), selAch.heroKey and COL_LAV or COL_PURPLE, 1)
    lg.setFont(pLblF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.96)
    lg.print(theme.utf8Upper(i18n.t("contentUI.unlock")), ulX + sc(14), subLblY)
    local unlStr = selAch.heroKey and firstPart(i18n.t("achievements." .. selAch.id .. ".heroTitle")) or i18n.t("contentUI.glory")
    printAutoFit(vF, unlStr, ulX, subValY, halfCW, unlCol[1], unlCol[2], unlCol[3], 1, "left")

    y = y + progH + gap

    -- 3. Crônica de Lore Ancestral
    drawMobileSectionCard(dosX, y, cardW, loreBoxH, COL_GOLD, "scroll", i18n.t("contentUI.ancestralLore"), prog.unlocked, prog.unlocked and i18n.t("contentUI.immortalized") or i18n.t("contentUI.onTrial"), prog.unlocked and COL_GREEN or COL_GOLD, sc, fs)
    lg.setFont(loreF); lg.setColor(216/255, 226/255, 240/255, 0.96)
    lg.printf(loreTxt, dosX + sc(13), y + sc(37), cardW - sc(26), "left")
    y = y + loreBoxH + gap

    -- 4. Diretriz Tática de Combate
    drawMobileSectionCard(dosX, y, cardW, tacBoxH, COL_CYAN, "sword", i18n.t("contentUI.combatGuidance"), true, i18n.t("contentUI.recommendation"), COL_CYAN, sc, fs)
    lg.setFont(tacF); lg.setColor(COL_BODY[1], COL_BODY[2], COL_BODY[3], 0.98)
    lg.printf(tacTxt, dosX + sc(13), y + sc(37), cardW - sc(26), "left")

    theme.setSafeScissor()
  end

  drawMobileBottomFadeAndBar(dosX, dosY, dosW, dosH, cardW, totalContentH, dossierScroll, dossierMaxScroll, COL_LAV, sc)
end

local function drawMobileAchievementsBody(viewH, stageX, stageW, curY, S, sc, fs, tm)

  -- C. Single-Row Proportional 6-Category Capsule (ZERO line wrapping!)
  local catH, catPad, catGap = sc(28), sc(2), sc(2)
  local catF = theme.font("cinzel", fs(6.8), 800)
  local availCatW = stageW - catPad * 2 - catGap * (#CAT_TABS - 1)
  local natSum = 0
  for i = 1, #CAT_TABS do
    local tid = CAT_TABS[i]
    local lbl = (tid == "ALL") and theme.utf8Upper(trFallback("contentUI.filterAll", "TODAS")) or theme.utf8Upper(catShort(tid))
    local w = max(sc(42), catF:getWidth(lbl) + sc(10))
    _tabWidths[i] = w
    natSum = natSum + w
  end
  lg.setColor(5/255, 9/255, 20/255, 0.86)
  theme.drawChamferRect("fill", stageX, curY, stageW, catH, sc(5))
  lg.setColor(1, 1, 1, 0.14)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", stageX, curY, stageW, catH, sc(5))

  local ctx, usedW = stageX + catPad, 0
  for i = 1, #CAT_TABS do
    local tid = CAT_TABS[i]
    local tw = (i == #CAT_TABS) and (availCatW - usedW) or floor((_tabWidths[i] / natSum) * availCatW + 0.5)
    usedW = usedW + tw
    local isAct = (activeTab == tid)
    local cCol = (tid == "ALL") and COL_LAV or (CAT_COLORS[tid] or COL_LAV)
    local lbl = (tid == "ALL") and theme.utf8Upper(trFallback("contentUI.filterAll", "TODAS")) or theme.utf8Upper(catShort(tid))
    widgets.registerRect("ach_tab_" .. tid, ctx, curY + catPad, tw, catH - catPad * 2, function()
      activeTab = tid
      lastAchTab = tid
      listScroll = 0
      dossierScroll = 0
      scrollToSelected = true
      audio.play("click", 0.5, { noJitter = true })
    end)
    if isAct then
      lg.setColor(cCol[1], cCol[2], cCol[3], 0.20)
      theme.drawChamferRect("fill", ctx, curY + catPad, tw, catH - catPad * 2, sc(4))
      lg.setColor(cCol[1], cCol[2], cCol[3], 0.78)
      theme.drawChamferRect("line", ctx, curY + catPad, tw, catH - catPad * 2, sc(4))
      lg.setColor(cCol[1], cCol[2], cCol[3], 0.96)
      lg.rectangle("fill", ctx + sc(4), curY + catH - catPad - 2, max(6, tw - sc(8)), 2)
    end
    printAutoFit(catF, lbl, ctx + sc(2), curY + (catH - catF:getHeight()) * 0.5, tw - sc(4), isAct and 1 or COL_MUTED[1], isAct and 1 or COL_MUTED[2], isAct and 1 or COL_MUTED[3], isAct and 1 or 0.88, "center")
    ctx = ctx + tw + catGap
  end
  curY = curY + catH + sc(6)

  -- D. Compact Sort & Status Filter Strip
  local fltH, fltGap, fltCut = sc(25), sc(6), sc(5)
  local sortW = floor((stageW - fltGap) * 0.58)
  local stW = stageW - fltGap - sortW
  local fltF = theme.font("outfit", fs(7.8), 700)

  local sortHit = widgets.registerRect("ach_m_sort", stageX, curY, sortW, fltH, cycleSortMode)
  lg.setColor(sortHit.hovered and 24/255 or 10/255, sortHit.hovered and 30/255 or 16/255, sortHit.hovered and 52/255 or 30/255, 0.90)
  theme.drawChamferRect("fill", stageX, curY, sortW, fltH, fltCut)
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], sortHit.hovered and 0.70 or 0.24)
  theme.drawChamferRect("line", stageX, curY, sortW, fltH, fltCut)
  local sLbl = theme.utf8Upper(trFallback("contentUI.orderPrefix", "ORDEM:")) .. " " .. sortLabel(sortMode)
  printAutoFit(fltF, sLbl, stageX + sc(6), curY + (fltH - fltF:getHeight()) * 0.5, sortW - sc(12), COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.96, "center")

  local stX = stageX + sortW + fltGap
  local stAct = (statusFilter ~= "all")
  local stCol = (statusFilter == "done") and COL_GREEN or ((statusFilter == "pending") and COL_GOLD or COL_LAV)
  local stHit = widgets.registerRect("ach_m_status", stX, curY, stW, fltH, cycleStatusFilter)
  if stAct then
    lg.setColor(stCol[1] * 0.22 + 0.03, stCol[2] * 0.22 + 0.04, stCol[3] * 0.22 + 0.06, 0.94)
  else
    lg.setColor(stHit.hovered and 22/255 or 10/255, stHit.hovered and 28/255 or 16/255, stHit.hovered and 50/255 or 30/255, 0.90)
  end
  theme.drawChamferRect("fill", stX, curY, stW, fltH, fltCut)
  lg.setColor(stCol[1], stCol[2], stCol[3], stAct and 0.84 or 0.24)
  theme.drawChamferRect("line", stX, curY, stW, fltH, fltCut)
  printAutoFit(fltF, statusFilterLabel(statusFilter), stX + sc(6), curY + (fltH - fltF:getHeight()) * 0.5, stW - sc(12), stAct and stCol[1] or COL_SLATE[1], stAct and stCol[2] or COL_SLATE[2], stAct and stCol[3] or COL_SLATE[3], 0.98, "center")
  curY = curY + fltH + sc(6)

  -- E. Icon-Rich Horizontal Achievement Carousel
  local list = buildFilteredAchievements()
  local selAch, selIdx = nil, 1
  for i = 1, #list do
    if list[i].id == selectedAchId then selAch = list[i]; selIdx = i; break end
  end
  if not selAch and list[1] then
    selAch = list[1]; selIdx = 1; selectedAchId = selAch.id
  end

  local rosX, rosY, rosW, rosH = stageX, curY, stageW, sc(74)
  listBox.x, listBox.y, listBox.w, listBox.h = rosX, rosY, rosW, rosH

  local cwItem, cGap, cPad = sc(96), sc(6), sc(5)
  local cardH = rosH - cPad * 2
  local cardY = rosY + cPad
  local innerRosW = rosW - cPad * 2
  local totalRowW = #list * cwItem + max(0, #list - 1) * cGap
  listMaxScroll = max(0, totalRowW - innerRosW)
  if scrollToSelected then
    local selCenter = (selIdx - 1) * (cwItem + cGap) + cwItem * 0.5
    listScroll = max(0, min(listMaxScroll, selCenter - innerRosW * 0.5))
    scrollToSelected = false
  end
  listScroll = max(0, min(listMaxScroll, listScroll))

  lg.setColor(7/255, 12/255, 24/255, 0.90)
  theme.drawChamferRect("fill", rosX, rosY, rosW, rosH, sc(7))
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.22)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", rosX, rosY, rosW, rosH, sc(7))

  if #list > 0 and theme.setSafeScissor(rosX + 3, rosY + 3, rosW - 6, rosH - 6) then
    local nf = theme.font("outfit", fs(7.5), 800)
    local subF = theme.font("mono", fs(6.8), 700)
    local cCut = sc(5)
    for idx = 1, #list do
      local a = list[idx]
      local ex = rosX + cPad + (idx - 1) * (cwItem + cGap) - listScroll
      if ex + cwItem >= rosX + 2 and ex <= rosX + rosW - 2 then
        local prog = _progById[a.id]
        local tc = M.getTierColor(a.tierId)
        local isSel = (a.id == selectedAchId)
        widgets.registerRect("m_ach_" .. a.id, ex, cardY, cwItem, cardH, function()
          if pointerDragMoved <= 10 and selectedAchId ~= a.id then
            selectedAchId = a.id
            dossierScroll = 0
            achHeroFacing = 1
            audio.play("click", 0.45, { noJitter = true })
          end
        end)
        if isSel then
          lg.setColor(tc[1] * 0.18 + 6/255, tc[2] * 0.18 + 10/255, tc[3] * 0.18 + 22/255, 0.96)
        else
          lg.setColor(11/255, 16/255, 30/255, prog.unlocked and 0.90 or 0.72)
        end
        theme.drawChamferRect("fill", ex, cardY, cwItem, cardH, cCut)
        -- Top tier accent bar
        lg.setColor(tc[1], tc[2], tc[3], isSel and 0.96 or (prog.unlocked and 0.56 or 0.24))
        lg.rectangle("fill", ex + sc(5), cardY + 1, cwItem - sc(10), 2)
        lg.setColor(tc[1], tc[2], tc[3], isSel and 0.96 or (prog.unlocked and 0.34 or 0.14))
        lg.setLineWidth(isSel and 1.3 or 1.0)
        theme.drawChamferRect("line", ex, cardY, cwItem, cardH, cCut)
        lg.setLineWidth(1)

        -- Icon socket
        local avCx, avCy = ex + cwItem * 0.5, cardY + sc(18)
        local sockSz = sc(24)
        lg.setColor(5/255, 8/255, 16/255, 0.92)
        theme.drawChamferRect("fill", avCx - sockSz * 0.5, avCy - sockSz * 0.5, sockSz, sockSz, sc(4))
        lg.setColor(tc[1], tc[2], tc[3], prog.unlocked and 0.62 or 0.22)
        theme.drawChamferRect("line", avCx - sockSz * 0.5, avCy - sockSz * 0.5, sockSz, sockSz, sc(4))
        cw.drawIcon(a.icon or "trophy", avCx, avCy, sc(12.5), prog.unlocked and (isSel and COL_WHITE or tc) or COL_MUTED, prog.unlocked and 1 or 0.68)

        if prog.unlocked then
          cw.drawIcon("check", ex + cwItem - sc(9), cardY + sc(10), sc(8.5), COL_GREEN, 1)
        end

        -- Auto-fitted single-line name
        printAutoFit(nf, i18n.t("achievements." .. a.id .. ".title"), ex + sc(4), cardY + sc(33), cwItem - sc(8), isSel and 1 or (prog.unlocked and COL_TEXT[1] or COL_SLATE[1]), isSel and 1 or (prog.unlocked and COL_TEXT[2] or COL_SLATE[2]), isSel and 1 or (prog.unlocked and COL_TEXT[3] or COL_SLATE[3]), 1, "center")

        -- Bottom cue: reward if done, laser bar + % if pending
        if prog.unlocked then
          local rwStr = a.heroKey and firstPart(i18n.t("achievements." .. a.id .. ".heroTitle")) or ("+" .. i18n.formatNumber(a.rewardGold or 0))
          local rc = a.heroKey and COL_LAV or COL_GOLD
          printAutoFit(subF, rwStr, ex + sc(4), cardY + cardH - sc(13), cwItem - sc(8), rc[1], rc[2], rc[3], 0.92, "center")
        else
          local barW = cwItem - sc(32)
          csw.drawLaserBar(ex + sc(6), cardY + cardH - sc(10), barW, sc(4), prog.ratio, { 108/255, 92/255, 231/255 }, COL_CYAN)
          lg.setFont(subF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.92)
          lg.printf(tostring(floor(prog.ratio * 100 + 0.5)) .. "%", ex + cwItem - sc(26), cardY + cardH - sc(13), sc(22), "right")
        end
      end
    end
    if listScroll > 4 then
      lg.setColor(7/255, 12/255, 24/255, 0.55)
      lg.rectangle("fill", rosX + 3, rosY + 3, sc(14), rosH - 6)
    end
    if listScroll < listMaxScroll - 4 then
      lg.setColor(7/255, 12/255, 24/255, 0.55)
      lg.rectangle("fill", rosX + rosW - sc(17), rosY + 3, sc(14), rosH - 6)
    end
    theme.setSafeScissor()
  end

  -- F. Scrollable Consecration Chamber + Progress + Lore + Tactics
  local dosX, dosY, dosW = stageX, rosY + rosH + sc(6), stageW
  local dosH = max(140, viewH - dosY - sc(8))
  drawMobileAchievementDossier(dosX, dosY, dosW, dosH, selAch, S, sc, fs, tm)
end

local function drawMobileLayout(viewW, viewH)
  local tm = curClock()
  local S = max(0.86, min(1.18, viewW / 390))
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(7.5, v * S) end

  local achs = progression.getAchievements()
  local compCount, earnedGold = 0, 0
  for i = 1, #achs do
    local a = achs[i]
    if progression.isAchievementUnlocked(a.id) then
      compCount = compCount + 1
      earnedGold = earnedGold + (a.rewardGold or 0)
    end
  end

  cw.drawCodexBackdrop(viewW, viewH, "achievements")
  local stageX = sc(8)
  local stageW = viewW - stageX * 2
  local curY = drawMobileHeaderAndModes(viewW, stageX, stageW, S, sc, fs, achs, compCount, earnedGold)

  if activeTab == "JOURNEY" then
    drawJourneyMonumentMobile(stageX, curY, stageW, max(160, viewH - curY - sc(8)), S, tm)
  else
    drawMobileAchievementsBody(viewH, stageX, stageW, curY, S, sc, fs, tm)
  end
end

-- ============================================================================
-- DISPATCH & INPUT
-- ============================================================================
function M.draw(viewW, viewH)
  if viewW < 720 then
    isMobileList = true
    drawMobileLayout(viewW, viewH)
  else
    isMobileList = false
    drawDesktopLayout(viewW, viewH)
  end
end

local function beginPointerDrag(id, x, y)
  pointerId = id
  pointerStartX, pointerStartY = x, y
  pointerLastX, pointerLastY = x, y
  pointerDragMoved = 0
  stageSwipeDx = 0
  if isMobileList then
    if activeTab == "JOURNEY" then
      pointerMode = inRect(dossierBox, x, y) and "journey" or nil
    elseif inRect(listBox, x, y) then
      pointerMode = "list"
    elseif stageBox.w > 0 and inRect(stageBox, x, y) then
      pointerMode = "stage_pending"
    elseif inRect(dossierBox, x, y) then
      pointerMode = "dossier"
    else
      pointerMode = nil
    end
  else
    pointerMode = (activeTab ~= "JOURNEY" and inRect(listBox, x, y)) and "list" or nil
  end
end

local function movePointerDrag(id, x, y)
  if pointerId ~= id or not pointerMode then return end
  local dx = x - pointerLastX
  local dy = y - pointerLastY
  pointerDragMoved = pointerDragMoved + abs(dx) + abs(dy)
  if pointerMode == "list" then
    local delta = isMobileList and dx or dy
    listScroll = max(0, min(listMaxScroll, listScroll - delta))
  elseif pointerMode == "journey" then
    journeyScroll = max(0, min(journeyMaxScroll, journeyScroll - dy))
  elseif pointerMode == "dossier" or pointerMode == "stage_scroll" then
    dossierScroll = max(0, min(dossierMaxScroll, dossierScroll - dy))
  elseif pointerMode == "stage_pending" then
    local totX = x - pointerStartX
    local totY = y - pointerStartY
    if abs(totX) > 12 and abs(totX) > abs(totY) * 1.25 then
      pointerMode = "stage_swipe"
      stageSwipeDx = totX
    elseif abs(totY) > 10 and abs(totY) >= abs(totX) then
      pointerMode = "stage_scroll"
      dossierScroll = max(0, min(dossierMaxScroll, dossierScroll - totY))
    end
  elseif pointerMode == "stage_swipe" then
    stageSwipeDx = x - pointerStartX
  end
  pointerLastX, pointerLastY = x, y
end

local function endPointerDrag(id)
  if pointerId ~= id then return end
  if pointerMode == "stage_swipe" and abs(stageSwipeDx) > 42 then
    stepAchievement(stageSwipeDx < 0 and 1 or -1)
  end
  pointerId = nil
  pointerMode = nil
  stageSwipeDx = 0
end

function M.mousepressed(x, y, btn)
  lastMouseX, lastMouseY = x, y
  if btn == 1 then
    beginPointerDrag("mouse", x, y)
  end
end

function M.mousemoved(x, y)
  lastMouseX, lastMouseY = x, y
  if pointerId == "mouse" then
    movePointerDrag("mouse", x, y)
  end
end

function M.mousereleased(_, _, btn)
  if btn == 1 then
    endPointerDrag("mouse")
  end
end

function M.wheelmoved(_, dy)
  if dy == 0 then return end
  if activeTab == "JOURNEY" then
    if isMobileList then
      journeyScroll = max(0, min(journeyMaxScroll, journeyScroll - dy * 44))
    end
    return
  end
  if isMobileList and inRect(dossierBox, lastMouseX, lastMouseY) then
    dossierScroll = max(0, min(dossierMaxScroll, dossierScroll - dy * 40))
  elseif inRect(listBox, lastMouseX, lastMouseY) then
    listScroll = max(0, min(listMaxScroll, listScroll - dy * 48))
  end
end

function M.touchpressed(id, x, y)
  lastMouseX, lastMouseY = x, y
  beginPointerDrag(id, x, y)
end

function M.touchmoved(id, x, y)
  lastMouseX, lastMouseY = x, y
  movePointerDrag(id, x, y)
end

function M.touchreleased(id)
  endPointerDrag(id)
end

function M.keypressed(key)
  if key == "escape" then
    closeScreen()
    return true
  elseif key == "up" or key == "w" then
    stepAchievement(-1)
    return true
  elseif key == "down" or key == "s" then
    stepAchievement(1)
    return true
  elseif key == "tab" or key == "right" or key == "d" then
    stepTab(1)
    return true
  elseif key == "left" or key == "a" then
    stepTab(-1)
    return true
  elseif key == "r" then
    if activeTab == "JOURNEY" then
      tarotFacing = -tarotFacing
      audio.play("click", 0.45, { noJitter = true })
      return true
    else
      achHeroFacing = -achHeroFacing
      audio.play("click", 0.45, { noJitter = true })
      return true
    end
  end
  return false
end

return M
