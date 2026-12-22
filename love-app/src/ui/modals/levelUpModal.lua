-- Tarô Arcano 2.0 — Neo-Arcane Level-Up Upgrade Modal (Desktop 1280x720..1920x1080 & Mobile 390x844)
-- Unified chamfered geometry, cached offer presentation (zero per-frame player cloning),
-- compact Arsenal build strip, explicit evolution fusion targets, NEW WEAPON badge,
-- geometric level pips, contextual duration disclaimer, accidental-click guard,
-- smooth hover/focus interpolation, keyboard navigation, and 4-language i18n parity.

local theme = require("src.ui.theme")
local icons = require("src.ui.icons")
local widgets = require("src.ui.widgets")
local modalWidgets = require("src.ui.modals.modalWidgets")
local vg = require("src.render.vg")
local i18n = require("src.core.i18n")
local upgradePresentation = require("src.ui.upgradePresentation")

local M = {}

local lg = love.graphics
local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil
local sin = math.sin
local pi = math.pi

-- Modal state
local clock = 0
local openTime = 0
local inputGuard = 0
local deterministicMode = false
local focusIdx = 0
local hoverT = { 0, 0, 0 }
local hoverRaw = { false, false, false }
local cachedOffer = nil

-- Reusable scratch polygon buffers (zero per-frame allocations)
local _octa = { 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0 }
local _octaIn = { 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0 }
local _cham = { 0,0, 0,0, 0,0, 0,0, 0,0, 0,0 }

-- Palette constants
local COL_WHITE   = { 1, 1, 1 }
local COL_GOLD    = { 1.0, 209 / 255, 102 / 255 }
local COL_AMBER   = { 245 / 255, 158 / 255, 11 / 255 }
local COL_CYAN    = { 0.0, 245 / 255, 212 / 255 }
local COL_PURPLE  = { 192 / 255, 132 / 255, 252 / 255 }
local COL_VIOLET  = { 168 / 255, 85 / 255, 247 / 255 }
local COL_GREEN   = { 46 / 255, 204 / 255, 113 / 255 }
local COL_CRIMSON = { 1.0, 92 / 255, 108 / 255 }
local COL_SLATE   = { 184 / 255, 199 / 255, 220 / 255 }
local COL_MUTED   = { 148 / 255, 163 / 255, 184 / 255 }
local COL_DIM     = { 100 / 255, 116 / 255, 139 / 255 }
local COL_HP_LOW  = { 1.0, 71 / 255, 87 / 255 }

local BASE_WEAPON_CARD_ICONS = {
  HAMMER   = "hammer_crush",
  SWORD    = "sword_extra",
  STAFF    = "staff_projectiles",
  POTION   = "potion_volley",
  AXE      = "axe_extra",
  AURA     = "aura",
  ORBITALS = "orbitals",
}

local PASSIVE_ICON_KEYS = {
  dmg           = "dmg",
  armor         = "armor",
  wings         = "wings",
  frost_passive = "frost_passive",
  crit          = "crit",
  haste         = "haste",
  ult_cooldown  = "ult_cooldown",
  magnet        = "magnet",
}

-- Precompiled static vg gradients (zero per-frame stop compilation)
local CARD_BG_STOPS = vg.compileStops({
  { 0.0,  { 16 / 255, 22 / 255, 38 / 255, 0.94 } },
  { 0.55, { 10 / 255, 14 / 255, 26 / 255, 0.96 } },
  { 1.0,  {  6 / 255,  9 / 255, 17 / 255, 0.99 } },
})

local CARD_CURSED_BG_STOPS = vg.compileStops({
  { 0.0,  { 34 / 255, 14 / 255, 50 / 255, 0.95 } },
  { 0.58, { 18 / 255,  8 / 255, 30 / 255, 0.97 } },
  { 1.0,  {  9 / 255,  4 / 255, 16 / 255, 0.99 } },
})

local WASH_COMMON_STOPS = vg.compileStops({
  { 0.0, { 148 / 255, 163 / 255, 184 / 255, 0.07 } },
  { 1.0, { 148 / 255, 163 / 255, 184 / 255, 0.00 } },
})

local WASH_RARE_STOPS = vg.compileStops({
  { 0.0, { 0.0, 245 / 255, 212 / 255, 0.13 } },
  { 1.0, { 0.0, 245 / 255, 212 / 255, 0.00 } },
})

local WASH_LEGEND_STOPS = vg.compileStops({
  { 0.0, { 1.0, 209 / 255, 102 / 255, 0.15 } },
  { 1.0, { 1.0, 209 / 255, 102 / 255, 0.00 } },
})

local WASH_CURSED_STOPS = vg.compileStops({
  { 0.0, { 168 / 255, 85 / 255, 247 / 255, 0.20 } },
  { 1.0, { 168 / 255, 85 / 255, 247 / 255, 0.00 } },
})

local REROLL_BTN_STOPS = vg.compileStops({
  { 0.0,  { 48 / 255, 22 / 255, 70 / 255, 0.96 } },
  { 0.55, { 30 / 255, 13 / 255, 48 / 255, 0.97 } },
  { 1.0,  { 18 / 255,  8 / 255, 30 / 255, 0.99 } },
})

local AUTO_BTN_STOPS = vg.compileStops({
  { 0.0, { 245 / 255, 158 / 255, 11 / 255, 0.24 } },
  { 1.0, { 180 / 255,  83 / 255,  9 / 255, 0.30 } },
})

local FUSION_BG_STOPS = vg.compileStops({
  { 0.0, { 255 / 255, 209 / 255, 102 / 255, 0.20 } },
  { 1.0, { 230 / 255, 126 / 255,  34 / 255, 0.14 } },
})

local FUSION_READY_STOPS = vg.compileStops({
  { 0.0, { 0.0, 245 / 255, 212 / 255, 0.24 } },
  { 1.0, { 255 / 255, 209 / 255, 102 / 255, 0.22 } },
})

local BOSS_BANNER_STOPS = vg.compileStops({
  { 0.0, { 241 / 255, 196 / 255,  15 / 255, 0.20 } },
  { 1.0, { 108 / 255,  52 / 255, 131 / 255, 0.28 } },
})

local GOLD_EYE_L_STOPS = vg.compileStops({
  { 0.0, { 1, 209 / 255, 102 / 255, 0.00 } },
  { 1.0, { 1, 209 / 255, 102 / 255, 0.58 } },
})

local GOLD_EYE_R_STOPS = vg.compileStops({
  { 0.0, { 1, 209 / 255, 102 / 255, 0.58 } },
  { 1.0, { 1, 209 / 255, 102 / 255, 0.00 } },
})

-- Static rarity presets (zero per-frame nested table allocations)
local RARITY_PRESETS = {
  ["card-common"] = {
    rarity = "card-common",
    isDestiny = false,
    border = { 148 / 255, 163 / 255, 184 / 255, 0.38 },
    hoverBorder = { 226 / 255, 199 / 255, 133 / 255, 0.88 },
    pedestalBorder = { 148 / 255, 163 / 255, 184 / 255, 0.42 },
    topRail = { 184 / 255, 199 / 255, 220 / 255, 0.72 },
    badgeCol = { 184 / 255, 199 / 255, 220 / 255, 1 },
    effectCol = { 244 / 255, 211 / 255, 128 / 255, 1 },
    accent = { 226 / 255, 199 / 255, 133 / 255, 1 },
    ledgerBorder = { 148 / 255, 163 / 255, 184 / 255, 0.24 },
    innerWash = WASH_COMMON_STOPS,
    labelKey = "match.upgrade.rarityCommon",
  },
  ["card-rare"] = {
    rarity = "card-rare",
    isDestiny = false,
    border = { 0.0, 245 / 255, 212 / 255, 0.52 },
    hoverBorder = { 0.0, 245 / 255, 212 / 255, 0.98 },
    pedestalBorder = { 0.0, 245 / 255, 212 / 255, 0.68 },
    topRail = { 0.0, 245 / 255, 212 / 255, 0.95 },
    badgeCol = { 0.0, 245 / 255, 212 / 255, 1 },
    effectCol = { 0.0, 245 / 255, 212 / 255, 1 },
    accent = { 0.0, 245 / 255, 212 / 255, 1 },
    ledgerBorder = { 0.0, 245 / 255, 212 / 255, 0.30 },
    innerWash = WASH_RARE_STOPS,
    labelKey = "match.upgrade.rarityRare",
  },
  ["card-legendary"] = {
    rarity = "card-legendary",
    isDestiny = false,
    border = { 1.0, 209 / 255, 102 / 255, 0.66 },
    hoverBorder = { 1.0, 224 / 255, 138 / 255, 1.0 },
    pedestalBorder = { 1.0, 209 / 255, 102 / 255, 0.85 },
    topRail = { 1.0, 209 / 255, 102 / 255, 1.0 },
    badgeCol = { 1.0, 209 / 255, 102 / 255, 1 },
    effectCol = { 1.0, 209 / 255, 102 / 255, 1 },
    accent = { 1.0, 209 / 255, 102 / 255, 1 },
    ledgerBorder = { 1.0, 209 / 255, 102 / 255, 0.36 },
    innerWash = WASH_LEGEND_STOPS,
    labelKey = "match.upgrade.rarityLegendary",
  },
  ["card-cursed"] = {
    rarity = "card-cursed",
    isDestiny = true,
    border = { 192 / 255, 132 / 255, 252 / 255, 0.68 },
    hoverBorder = { 233 / 255, 213 / 255, 255 / 255, 1.0 },
    pedestalBorder = { 216 / 255, 180 / 255, 254 / 255, 0.82 },
    topRail = { 1.0, 71 / 255, 87 / 255, 0.92 },
    badgeCol = { 216 / 255, 180 / 255, 254 / 255, 1 },
    effectCol = { 46 / 255, 204 / 255, 113 / 255, 1 },
    accent = { 192 / 255, 132 / 255, 252 / 255, 1 },
    ledgerBorder = { 168 / 255, 85 / 255, 247 / 255, 0.38 },
    innerWash = WASH_CURSED_STOPS,
    labelKey = "match.upgrade.rarityCursed",
  },
}

-- =============================================================================
-- PUBLIC LIFECYCLE & INPUT GUARD API
-- =============================================================================

function M.reset()
  clock = 0
  openTime = 0
  inputGuard = 0
  deterministicMode = false
  focusIdx = 0
  hoverT[1], hoverT[2], hoverT[3] = 0, 0, 0
  hoverRaw[1], hoverRaw[2], hoverRaw[3] = false, false, false
  cachedOffer = nil
end

function M.onOpen()
  openTime = 0
  inputGuard = 0.28
  deterministicMode = false
  focusIdx = 0
  hoverT[1], hoverT[2], hoverT[3] = 0, 0, 0
  hoverRaw[1], hoverRaw[2], hoverRaw[3] = false, false, false
  cachedOffer = nil
end

M.onChoicesChanged = M.onOpen

function M.setDeterministicTime(t)
  deterministicMode = true
  clock = t or 2.0
  openTime = t or 2.0
  inputGuard = 0
  focusIdx = 0
  hoverT[1], hoverT[2], hoverT[3] = 0, 0, 0
  hoverRaw[1], hoverRaw[2], hoverRaw[3] = false, false, false
  cachedOffer = nil
end

function M.canAcceptInput()
  return deterministicMode or (inputGuard <= 0)
end

function M.moveFocus(delta, count)
  local n = max(0, count or 0)
  if n == 0 then focusIdx = 0; return 0 end
  if focusIdx <= 0 or focusIdx > n then
    focusIdx = (delta >= 0) and 1 or n
  else
    focusIdx = ((focusIdx - 1 + delta) % n) + 1
  end
  return focusIdx
end

function M.getFocusIndex()
  return focusIdx
end

function M.update(dt)
  local d = dt or 0.016
  clock = clock + d
  openTime = openTime + d
  if inputGuard > 0 then
    inputGuard = max(0, inputGuard - d)
  end
  local k = min(1, d * 14)
  for i = 1, 3 do
    local target = (hoverRaw[i] or focusIdx == i) and 1 or 0
    hoverT[i] = hoverT[i] + (target - hoverT[i]) * k
    if hoverT[i] < 0.002 and target == 0 then hoverT[i] = 0 end
    if hoverT[i] > 0.998 and target == 1 then hoverT[i] = 1 end
  end
end

-- Preserves exact contract tested in main.lua (phase_v23_match_modals):
-- synergy ingredient NEVER overrides rarity border!
function M.resolveRarityStyle(opt, player, playerMod)
  if not opt then opt = {} end
  local r = tostring(opt.rarity or "card-common")
  local isDestiny = opt.isDestinyCard or (r == "card-cursed") or (opt.category == "DESTINY")
  local preset
  if isDestiny then
    preset = RARITY_PRESETS["card-cursed"]
  elseif r == "card-legendary" or r == "legendary" then
    preset = RARITY_PRESETS["card-legendary"]
  elseif r == "card-rare" or r == "rare" then
    preset = RARITY_PRESETS["card-rare"]
  else
    preset = RARITY_PRESETS["card-common"]
  end

  local isSyn = false
  local synTargets = nil
  if not isDestiny and playerMod then
    if playerMod.isSynergyIngredient then
      isSyn = not not playerMod.isSynergyIngredient(opt.id, player)
    end
    if isSyn and playerMod.getSynergyTargets then
      synTargets = playerMod.getSynergyTargets(opt.id, player)
    end
  end

  return {
    rarity = preset.rarity,
    isDestiny = preset.isDestiny,
    isSynergy = isSyn,
    synergyTargets = synTargets,
    border = preset.border,
    hoverBorder = preset.hoverBorder,
    pedestalBorder = preset.pedestalBorder,
    topRail = preset.topRail,
    badgeCol = preset.badgeCol,
    effectCol = preset.effectCol,
    accent = preset.accent,
    ledgerBorder = preset.ledgerBorder,
    innerWash = preset.innerWash,
    labelKey = preset.labelKey,
  }
end

-- =============================================================================
-- GEOMETRY & SMALL VECTOR HELPERS
-- =============================================================================

local function buildOcta(buf, x, y, w, h, cut)
  local c = min(cut, min(w, h) * 0.35)
  buf[1],  buf[2]  = x + c,     y
  buf[3],  buf[4]  = x + w - c, y
  buf[5],  buf[6]  = x + w,     y + c
  buf[7],  buf[8]  = x + w,     y + h - c
  buf[9],  buf[10] = x + w - c, y + h
  buf[11], buf[12] = x + c,     y + h
  buf[13], buf[14] = x,         y + h - c
  buf[15], buf[16] = x,         y + c
end

local function buildChamfer(buf, x, y, w, h, cut)
  local c = min(cut, min(w, h) * 0.38)
  buf[1],  buf[2]  = x + c,     y
  buf[3],  buf[4]  = x + w,     y
  buf[5],  buf[6]  = x + w,     y + h - c
  buf[7],  buf[8]  = x + w - c, y + h
  buf[9],  buf[10] = x,         y + h
  buf[11], buf[12] = x,         y + c
end

local function fillVertsVg(buf, n)
  vg.beginPath()
  vg.moveTo(buf[1], buf[2])
  for i = 3, n, 2 do
    vg.lineTo(buf[i], buf[i + 1])
  end
  vg.closePath()
  vg.fill()
end

local function stripLeadingEmoji(str)
  if not str then return "" end
  local out = tostring(str):gsub("^%s*⚡%s*", ""):gsub("^%s*✨%s*", "")
  return out
end

local function drawLightningGlyph(cx, cy, h, col, alpha)
  local s = h / 14
  lg.setColor(col[1], col[2], col[3], alpha or 1)
  lg.polygon("fill",
    cx + 1.5 * s, cy - 6.5 * s,
    cx - 4.0 * s, cy + 0.8 * s,
    cx - 0.3 * s, cy + 0.8 * s,
    cx - 1.5 * s, cy + 6.5 * s,
    cx + 4.0 * s, cy - 0.8 * s,
    cx + 0.3 * s, cy - 0.8 * s
  )
end

local function drawDiamondGlyph(cx, cy, r, col, alpha)
  lg.setColor(col[1], col[2], col[3], alpha or 1)
  lg.polygon("fill", cx, cy - r, cx + r, cy, cx, cy + r, cx - r, cy)
end

local function drawCornerTicks(x, y, w, h, cut, col, alpha)
  local len = max(5, cut * 0.65)
  lg.setColor(col[1], col[2], col[3], alpha)
  lg.setLineWidth(1.2)
  -- Top edge corners
  lg.line(x + cut, y + 3, x + cut + len, y + 3)
  lg.line(x + w - cut - len, y + 3, x + w - cut, y + 3)
  -- Bottom edge corners
  lg.line(x + cut, y + h - 3, x + cut + len, y + h - 3)
  lg.line(x + w - cut - len, y + h - 3, x + w - cut, y + h - 3)
  lg.setLineWidth(1)
end

local function measureWrappedHeight(font, text, maxW, lineMul)
  if not text or text == "" then return 0, 0 end
  local _, lines = font:getWrap(text, max(24, maxW))
  local n = max(1, #lines)
  return n * font:getHeight() * (lineMul or 1.32), n
end

local function resolveCardCategory(opt, isDestiny)
  if isDestiny then return "DESTINY" end
  local c = tostring(opt.category or "PASSIVE"):upper()
  if c == "WEAPON" or c == "PASSIVE" or c == "UTILITY" then return c end
  return "PASSIVE"
end

local function resolveCategoryIconKey(cat)
  if cat == "WEAPON" then return "sword"
  elseif cat == "UTILITY" then return "heart"
  elseif cat == "DESTINY" then return "skull"
  end
  return "sun_spark"
end

local function getCategoryText(cat)
  local key = "content.categories.PASSIVE"
  if cat == "WEAPON" then key = "content.categories.WEAPON"
  elseif cat == "UTILITY" then key = "content.categories.UTILITY"
  elseif cat == "DESTINY" then key = "content.categories.PACT"
  end
  return theme.utf8Upper(i18n.t(key))
end

local function resolveSubtitle(opt, st, pres, cat)
  local rawBadge = theme.utf8Upper(i18n.t("upgrades." .. tostring(opt.id or "") .. ".badge"))
  local rarLbl = theme.utf8Upper(i18n.t(st.labelKey or "match.upgrade.rarityCommon"))
  if st.isDestiny then
    return rarLbl, COL_PURPLE, false
  end
  if pres and pres.isNewUnlock then
    return theme.utf8Upper(i18n.t("match.upgrade.newWeapon")) .. "  •  " .. rawBadge, COL_CYAN, true
  end
  if cat == "WEAPON" then
    return rawBadge .. "  •  " .. rarLbl, st.badgeCol, false
  end
  -- Eliminates PASSIVA / PASSIVA redundancy by showing Rarity (COMUM / RARA / LENDÁRIA)
  return rarLbl, st.badgeCol, false
end

local function resolveFusionTag(st)
  if not st or not st.isSynergy then return nil, false end
  local targets = st.synergyTargets
  if targets and #targets > 0 then
    local chosen = targets[1]
    for i = 1, #targets do
      if targets[i].willBeReady then chosen = targets[i]; break end
    end
    local evoName = theme.utf8Upper(i18n.t("evolutions." .. chosen.evoId .. ".name"))
    local extra = (#targets > 1) and (" +" .. tostring(#targets - 1)) or ""
    if chosen.willBeReady then
      return theme.utf8Upper(i18n.t("match.upgrade.fusionReady", { name = evoName })) .. extra, true
    end
    return theme.utf8Upper(i18n.t("match.upgrade.fusionTo", { name = evoName })) .. extra, false
  end
  return theme.utf8Upper(i18n.t("content.fusionIngredient")), false
end

local function splitEffects(pres)
  local all, bonus, penalty = pres.effects or {}, {}, {}
  for i = 1, #all do
    local eff = all[i]
    if eff.kind == "penalty" then
      penalty[#penalty + 1] = eff
    else
      bonus[#bonus + 1] = eff
    end
  end
  return all, bonus, penalty
end

-- =============================================================================
-- OFFER CACHE (ELIMINATES PER-FRAME PLAYER CLONING & STYLE ALLOCATIONS)
-- =============================================================================

local function buildOfferCache(choices, player, playerMod, pending, viewW, viewH)
  local lang = i18n.getLanguage and i18n.getLanguage() or "pt-BR"
  local cards = {}
  local hasDurationNote = false

  for idx = 1, #choices do
    local c = choices[idx]
    local st = M.resolveRarityStyle(c, player, playerMod)
    local pres = upgradePresentation.getUpgradePresentation(c.id, player)
    local effAll, effBonus, effPenalty = splitEffects(pres)
    local cat = resolveCardCategory(c, st.isDestiny)
    local cTitle = theme.utf8Upper(i18n.t("upgrades." .. c.id .. ".title"))
    local cDesc = i18n.t("upgrades." .. c.id .. ".description")
    local subText, subCol, isNew = resolveSubtitle(c, st, pres, cat)
    local fusionText, fusionReady = resolveFusionTag(st)
    local progTxt = (pres.progress and pres.progress ~= "") and pres.progress or ""

    if st.isDestiny or c.id == "heal" or c.id == "blessing" then
      hasDurationNote = true
    end

    if st.isDestiny then
      if #effBonus == 0 then
        effBonus = { { text = i18n.t("upgrades." .. c.id .. ".bonusText"), kind = "bonus" } }
      end
      if #effPenalty == 0 then
        effPenalty = { { text = i18n.t("upgrades." .. c.id .. ".penaltyText"), kind = "penalty" } }
      end
    end

    cards[idx] = {
      opt = c,
      idx = idx,
      st = st,
      pres = pres,
      cat = cat,
      catIcon = resolveCategoryIconKey(cat),
      catText = getCategoryText(cat),
      title = cTitle,
      subText = subText,
      subCol = subCol,
      isNew = isNew,
      fusionText = fusionText,
      fusionReady = fusionReady,
      desc = cDesc,
      progress = progTxt,
      effAll = effAll,
      effBonus = effBonus,
      effPenalty = effPenalty,
      lvlCur = pres.levelCurrent,
      lvlNext = pres.levelNext,
      lvlMax = pres.levelMax,
      -- layout metrics filled by measureOfferLayout()
      pillH = 0, bonusH = 0, penaltyH = 0, natH = 0,
    }
  end

  local eq = (playerMod and playerMod.getPauseEquipment) and playerMod.getPauseEquipment(player) or { weapons = {}, passives = {} }
  local hp = max(0, floor((player.hp or 0) + 0.5))
  local maxHp = max(1, floor((player.maxHp or 1) + 0.5))

  return {
    choicesRef = choices,
    lang = lang,
    playerLevel = player.level or 1,
    pending = pending,
    playerHp = hp,
    playerMaxHp = maxHp,
    cards = cards,
    buildSnap = eq,
    hasDurationNote = hasDurationNote,
    layoutKey = "",
    layout = nil,
  }
end

local function measureOfferLayout(offer, viewW, viewH, bossCtx, hasReroll, hasAuto)
  local isMobile = (viewW < 680)
  local key = table.concat({
    tostring(viewW), tostring(viewH), bossCtx and "B" or "N",
    hasReroll and "R" or "n", hasAuto and "A" or "n", tostring(offer.pending),
  }, "|")
  if offer.layoutKey == key and offer.layout then
    return offer.layout
  end

  local S = isMobile and 1.0 or max(0.92, min(1.28, min(viewW / 1280, viewH / 720)))
  local numCards = max(1, #offer.cards)

  local sigilR = isMobile and (bossCtx and 0 or 16) or floor(34 * S + 0.5)
  local titleSz = isMobile and max(18, min(22, floor(viewW * 0.052))) or floor(31 * S + 0.5)
  local eyeSz = isMobile and 9.5 or max(10.5, floor(11 * S + 0.5))
  local subSz = isMobile and 10.5 or max(11.5, floor(12 * S + 0.5))
  local chipLblSz = isMobile and 8.5 or max(9, floor(9.5 * S + 0.5))
  local chipValSz = isMobile and 10.5 or max(11, floor(11.5 * S + 0.5))

  local fEye = theme.font("cinzel", eyeSz, 800)
  local fTitle = theme.font("deco", titleSz, 900)
  local fSub = theme.font("outfit", subSz, 400)
  local fChipLbl = theme.font("cinzel", chipLblSz, 800)
  local fChipVal = theme.font("cinzel", chipValSz, 800)
  local fCat = theme.font("cinzel", isMobile and 8.5 or max(9, floor(9.5 * S + 0.5)), 800)
  local fCardTitle = theme.font("cinzel", isMobile and 13 or max(14, floor(14.5 * S + 0.5)), 800)
  local fBadge = theme.font("outfit", isMobile and 9 or max(9.5, floor(9.5 * S + 0.5)), 800)
  local fFusion = theme.font("outfit", isMobile and 8.5 or max(9, floor(9.5 * S + 0.5)), 800)
  local fDesc = theme.font("outfit", isMobile and 10.2 or max(11, floor(11.5 * S + 0.5)), 400)
  local fEff = theme.font("outfit", isMobile and 10.2 or max(11, floor(11.2 * S + 0.5)), 800)
  local fProg = theme.font("outfit", isMobile and 9.5 or max(10.5, floor(10.5 * S + 0.5)), 700)
  local fDisc = theme.font("outfit", isMobile and 9.8 or max(10.5, floor(11 * S + 0.5)), 400)
  local fPillLbl = theme.font("outfit", max(8.5, floor(fEff:getHeight() * 0.72)), 800)

  local gridGap = isMobile and 8 or floor(18 * S + 0.5)
  local cardW
  if isMobile then
    cardW = min(368, viewW - 24)
  else
    local maxRowW = min(viewW * 0.92, floor(1180 * S))
    cardW = floor((maxRowW - gridGap * (numCards - 1)) / numCards)
    cardW = max(280, min(420, cardW))
  end
  local cardCut = isMobile and 9 or floor(12 * S + 0.5)
  local pedSize = isMobile and 42 or floor(62 * S + 0.5)
  local padX = isMobile and 11 or floor(16 * S + 0.5)
  local effLineStep = fEff:getHeight() + (isMobile and 2 or 3)
  local stripH = isMobile and 28 or floor(34 * S + 0.5)
  local chipH = isMobile and 23 or floor(26 * S + 0.5)
  local rerollH = isMobile and 42 or floor(42 * S + 0.5)
  local bossH = bossCtx and (isMobile and 58 or floor(68 * S + 0.5)) or 0
  local fusionH = isMobile and 18 or floor(21 * S + 0.5)
  local pipsH = isMobile and 14 or floor(16 * S + 0.5)

  local maxDesktopCardH = floor(295 * S + 0.5)
  local totalMobileCardsH = 0

  for idx = 1, #offer.cards do
    local d = offer.cards[idx]
    local innerW = cardW - padX * 2
    if d.st.isDestiny then
      d.bonusH = 8 + fPillLbl:getHeight() + 3 + max(1, #d.effBonus) * effLineStep
      d.penaltyH = 8 + fPillLbl:getHeight() + 3 + max(1, #d.effPenalty) * effLineStep
      d.pillH = 0
    else
      d.pillH = 10 + max(1, #d.effAll) * effLineStep
      d.bonusH, d.penaltyH = 0, 0
    end

    local tradeH = d.st.isDestiny and (d.bonusH + 5 + d.penaltyH) or d.pillH
    local hasFoot = (d.progress ~= "") or (d.lvlMax ~= nil)
    local footH = hasFoot and (6 + pipsH) or 0
    local fusH = d.fusionText and (fusionH + 6) or 0

    if isMobile then
      local descH = measureWrappedHeight(fDesc, d.desc, innerW, 1.24)
      d.natH = 9 + 16 + 5 + pedSize + 6 + descH + 6 + (d.fusionText and (fusionH + 5) or 0) + tradeH + footH + 10
      totalMobileCardsH = totalMobileCardsH + d.natH + (idx > 1 and gridGap or 0)
    else
      local titleH = measureWrappedHeight(fCardTitle, d.title, innerW, 1.18)
      local descH = measureWrappedHeight(fDesc, d.desc, innerW, 1.30)
      local ctaH = floor(18 * S + 0.5)
      d.natH = floor(13 * S) + 18 + floor(8 * S) + pedSize + floor(10 * S)
        + titleH + 3 + fBadge:getHeight() + floor(7 * S) + descH + floor(10 * S)
        + fusH + tradeH + footH + ctaH + floor(10 * S)
      if d.natH > maxDesktopCardH then maxDesktopCardH = d.natH end
    end
  end

  local discKey = "cards.duration"
  local discTxt = i18n.t(discKey)
  if discTxt == discKey then discTxt = "" end
  local discMaxW = isMobile and min(viewW - 28, 360) or floor(680 * S)
  local showDisc = offer.hasDurationNote and (discTxt ~= "")
  local discH = showDisc and measureWrappedHeight(fDisc, discTxt, discMaxW, 1.25) or 0

  local showSub = (not isMobile) and (not bossCtx)
  local subGap = showSub and (fSub:getHeight() + floor(8 * S)) or (isMobile and 6 or floor(8 * S))

  local stageH = 0
  if bossH > 0 then stageH = stageH + bossH + (isMobile and 7 or floor(11 * S)) end
  if sigilR > 0 then stageH = stageH + sigilR * 2 + (isMobile and 6 or floor(9 * S)) end
  stageH = stageH + fEye:getHeight() + 3
  stageH = stageH + fTitle:getHeight() + subGap
  stageH = stageH + chipH + (isMobile and 8 or floor(12 * S))
  stageH = stageH + stripH + (isMobile and 9 or floor(14 * S))
  if isMobile then
    stageH = stageH + totalMobileCardsH + 10
  else
    stageH = stageH + maxDesktopCardH + floor(16 * S)
  end
  if showDisc then stageH = stageH + discH + (isMobile and 8 or floor(10 * S)) end
  if hasReroll or hasAuto then stageH = stageH + rerollH end

  local layout = {
    isMobile = isMobile, S = S,
    sigilR = sigilR, bossH = bossH,
    cardW = cardW, cardCut = cardCut, gridGap = gridGap,
    pedSize = pedSize, padX = padX,
    stripH = stripH, chipH = chipH, rerollH = rerollH,
    fusionH = fusionH, pipsH = pipsH, effLineStep = effLineStep,
    maxDesktopCardH = maxDesktopCardH,
    showDisc = showDisc, discTxt = discTxt, discMaxW = discMaxW, discH = discH,
    showSub = showSub,
    stageH = stageH,
    fEye = fEye, fTitle = fTitle, fSub = fSub,
    fChipLbl = fChipLbl, fChipVal = fChipVal,
    fCat = fCat, fCardTitle = fCardTitle, fBadge = fBadge, fFusion = fFusion,
    fDesc = fDesc, fEff = fEff, fProg = fProg, fDisc = fDisc, fPillLbl = fPillLbl,
  }
  offer.layoutKey = key
  offer.layout = layout
  return layout
end

-- =============================================================================
-- NEO-ARCANE 2.0 DRAWING HELPERS
-- =============================================================================

local function drawLevelUpEyebrow(text, cx, y, maxW, font, alpha)
  local txtW = theme.measureTrackedText(text, font, 1.8)
  local lineW = max(16, min(68, (maxW - txtW) * 0.5 - 12))
  local midY = y + font:getHeight() * 0.5
  local startX = cx - txtW * 0.5
  local gap = 10

  if lineW > 8 then
    vg.push(); vg.setIdentity(); vg.setAlpha(alpha)
    local lG = vg.linearGradientCompiled(startX - gap - lineW, midY, startX - gap, midY, GOLD_EYE_L_STOPS)
    vg.setStrokeGradient(lG)
    vg.setLineWidth(1.0)
    vg.beginPath(); vg.moveTo(startX - gap - lineW, midY); vg.lineTo(startX - gap, midY); vg.stroke()
    local rStart = cx + txtW * 0.5 + gap
    local rG = vg.linearGradientCompiled(rStart, midY, rStart + lineW, midY, GOLD_EYE_R_STOPS)
    vg.setStrokeGradient(rG)
    vg.beginPath(); vg.moveTo(rStart, midY); vg.lineTo(rStart + lineW, midY); vg.stroke()
    vg.setStrokeGradient(nil)
    vg.pop()
    drawDiamondGlyph(startX - gap - 1, midY, 2.2, COL_GOLD, 0.85 * alpha)
    drawDiamondGlyph(cx + txtW * 0.5 + gap + 1, midY, 2.2, COL_GOLD, 0.85 * alpha)
  end

  theme.drawTrackedText(text, startX, y, nil, font, { COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], alpha }, "left", 1.8)
  return font:getHeight()
end

local function drawMetaChip(x, y, w, h, lbl, val, valCol, fLbl, fVal, alpha)
  buildChamfer(_cham, x, y, w, h, 6)
  lg.setColor(8 / 255, 13 / 255, 25 / 255, 0.88 * alpha)
  lg.polygon("fill", _cham)
  lg.setColor(1, 1, 1, 0.14 * alpha)
  lg.setLineWidth(1.0)
  lg.polygon("line", _cham)
  -- Bottom subtle gold accent line
  lg.setColor(valCol[1], valCol[2], valCol[3], 0.42 * alpha)
  lg.line(x + 8, y + h - 1, x + w - 10, y + h - 1)

  local lblW = theme.measureTrackedText(lbl, fLbl, 1.0)
  local gap = 6
  local valW = fVal:getWidth(val)
  local sx = x + (w - (lblW + gap + valW)) * 0.5
  theme.drawTrackedText(lbl, sx, y + (h - fLbl:getHeight()) * 0.5 + 0.5, nil, fLbl, { 168 / 255, 182 / 255, 204 / 255, alpha }, "left", 1.0)
  lg.setFont(fVal)
  lg.setColor(valCol[1], valCol[2], valCol[3], alpha)
  lg.print(val, sx + lblW + gap, y + (h - fVal:getHeight()) * 0.5 + 0.5)
end

local function drawBuildStrip(x, y, w, h, offer, L, alpha)
  local isMob = L.isMobile
  local cut = isMob and 6 or 7
  buildChamfer(_cham, x, y, w, h, cut)
  lg.setColor(8 / 255, 13 / 255, 24 / 255, 0.84 * alpha)
  lg.polygon("fill", _cham)
  lg.setColor(1, 1, 1, 0.12 * alpha)
  lg.setLineWidth(1.0)
  lg.polygon("line", _cham)
  -- Top subtle metallic sheen
  lg.setColor(1, 1, 1, 0.05 * alpha)
  lg.line(x + cut, y + 1, x + w - 2, y + 1)

  local fLbl = theme.font("cinzel", isMob and 8 or max(8.5, floor(9 * L.S)), 800)
  local fVal = theme.font("outfit", isMob and 9.5 or max(10, floor(10.5 * L.S)), 800)
  local midY = y + h * 0.5
  local cx = x + (isMob and 8 or 12)

  -- Optional label on Desktop
  if not isMob then
    local bLbl = theme.utf8Upper(i18n.t("match.upgrade.buildLabel"))
    theme.drawTrackedText(bLbl, cx, midY - fLbl:getHeight() * 0.5 + 0.5, nil, fLbl, { COL_DIM[1], COL_DIM[2], COL_DIM[3], alpha }, "left", 1.2)
    cx = cx + theme.measureTrackedText(bLbl, fLbl, 1.2) + 10
    lg.setColor(1, 1, 1, 0.12 * alpha)
    lg.line(cx, y + 7, cx, y + h - 7)
    cx = cx + 10
  end

  -- HP indicator
  local hpRatio = offer.playerHp / offer.playerMaxHp
  local hpCol = (hpRatio <= 0.30) and COL_HP_LOW or ((hpRatio <= 0.60) and COL_GOLD or COL_GREEN)
  local hpIconSz = isMob and 11 or 13
  icons.drawUi("heart", cx + hpIconSz * 0.5, midY, hpIconSz, hpCol[1], hpCol[2], hpCol[3], alpha)
  cx = cx + hpIconSz + 4
  local hpStr = tostring(offer.playerHp) .. "/" .. tostring(offer.playerMaxHp)
  lg.setFont(fVal)
  lg.setColor(hpCol[1], hpCol[2], hpCol[3], alpha)
  lg.print(hpStr, cx, midY - fVal:getHeight() * 0.5)
  cx = cx + fVal:getWidth(hpStr) + (isMob and 8 or 12)

  lg.setColor(1, 1, 1, 0.12 * alpha)
  lg.line(cx, y + 6, cx, y + h - 6)
  cx = cx + (isMob and 7 or 10)

  -- Equipped weapons (with mini HD card icon + level / star if evolved)
  local weapons = (offer.buildSnap and offer.buildSnap.weapons) or {}
  local wIconSz = isMob and 15 or floor(19 * L.S)
  local maxWShow = isMob and min(4, #weapons) or min(7, #weapons)
  for i = 1, maxWShow do
    local wItem = weapons[i]
    local cardKey = BASE_WEAPON_CARD_ICONS[wItem.type]
    local boxS = wIconSz + 2
    lg.setColor(14 / 255, 20 / 255, 36 / 255, 0.90 * alpha)
    lg.rectangle("fill", cx, midY - boxS * 0.5, boxS, boxS, 3, 3)
    lg.setColor(wItem.evolved and COL_GOLD[1] or COL_CYAN[1], wItem.evolved and COL_GOLD[2] or COL_CYAN[2], wItem.evolved and COL_GOLD[3] or COL_CYAN[3], (wItem.evolved and 0.72 or 0.35) * alpha)
    lg.setLineWidth(1.0)
    lg.rectangle("line", cx, midY - boxS * 0.5, boxS, boxS, 3, 3)
    if cardKey and icons.hasCard(cardKey) then
      icons.drawCard(cardKey, cx + boxS * 0.5, midY, wIconSz - 2, 1, 1, 1, alpha)
    else
      icons.drawUi(wItem.type, cx + boxS * 0.5, midY, wIconSz - 3, 1, 1, 1, alpha)
    end
    cx = cx + boxS + 3
    local lvlTxt = wItem.evolved and "★" or ("N" .. tostring(wItem.level or 1))
    local lc = wItem.evolved and COL_GOLD or COL_SLATE
    lg.setFont(fVal)
    lg.setColor(lc[1], lc[2], lc[3], alpha)
    lg.print(lvlTxt, cx, midY - fVal:getHeight() * 0.5)
    cx = cx + fVal:getWidth(lvlTxt) + (isMob and 6 or 9)
  end

  -- Active passives (grouped right next to weapons on Desktop for clean scan flow)
  local passives = (offer.buildSnap and offer.buildSnap.passives) or {}
  if #passives > 0 then
    local rightEdge = x + w - (isMob and 8 or 12)
    local pIconSz = isMob and 13 or floor(17 * L.S)
    if isMob then
      local pSum = "+" .. tostring(#passives) .. "P"
      local pw = fVal:getWidth(pSum)
      if rightEdge - pw > cx + 4 then
        lg.setFont(fVal)
        lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], alpha)
        lg.print(pSum, rightEdge - pw, midY - fVal:getHeight() * 0.5)
      end
    else
      if cx + 10 < rightEdge then
        lg.setColor(1, 1, 1, 0.12 * alpha)
        lg.line(cx, y + 7, cx, y + h - 7)
        cx = cx + 10
      end
      local showP = min(7, #passives)
      local extraP = #passives - showP
      for i = 1, showP do
        local pItem = passives[i]
        local cntStr = "×" .. tostring(pItem.count or 1)
        local cw = fVal:getWidth(cntStr)
        local itemW = pIconSz + 3 + cw
        if cx + itemW > rightEdge - 24 then
          extraP = #passives - (i - 1)
          break
        end
        local ck = PASSIVE_ICON_KEYS[pItem.id] or pItem.id
        if icons.hasCard(ck) then
          icons.drawCard(ck, cx + pIconSz * 0.5, midY, pIconSz, 1, 1, 1, alpha * 0.96)
        else
          icons.drawUi(ck, cx + pIconSz * 0.5, midY, pIconSz - 2, 1, 1, 1, alpha * 0.96)
        end
        lg.setFont(fVal)
        lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.92 * alpha)
        lg.print(cntStr, cx + pIconSz + 3, midY - fVal:getHeight() * 0.5)
        cx = cx + itemW + 10
      end
      if extraP > 0 and cx + 18 <= rightEdge then
        lg.setFont(fVal)
        lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], alpha)
        lg.print("+" .. tostring(extraP), cx, midY - fVal:getHeight() * 0.5)
      end
    end
  end
end

local function drawTarotSurface(x, y, w, h, cut, st, tHov, alpha)
  -- Soft grounded drop shadow
  buildOcta(_octa, x, y + 6, w, h, cut)
  lg.setColor(0, 0, 0, (0.48 + 0.16 * tHov) * alpha)
  lg.polygon("fill", _octa)

  -- Main obsidian / abyssal amethyst chamfered body (native LÖVE polygon — ultra fast at 1080p!)
  buildOcta(_octa, x, y, w, h, cut)
  if st.isDestiny then
    lg.setColor(24 / 255, 10 / 255, 38 / 255, 0.96 * alpha)
  else
    lg.setColor(10 / 255, 14 / 255, 25 / 255, 0.96 * alpha)
  end
  lg.polygon("fill", _octa)

  -- Crisp upper rarity tint band (clipped cleanly to upper half of chamfer)
  local washH = floor(h * 0.38)
  local tc = st.topRail
  local washA = st.isDestiny and 0.14 or (st.rarity == "card-legendary" and 0.11 or (st.rarity == "card-rare" and 0.09 or 0.04))
  washA = washA * (0.9 + 0.35 * tHov) * alpha
  local wc = min(cut, washH * 0.45)
  lg.setColor(tc[1], tc[2], tc[3], washA)
  lg.polygon("fill",
    x + wc, y,
    x + w - wc, y,
    x + w, y + wc,
    x + w, y + washH * 0.55,
    x, y + washH * 0.55,
    x, y + wc
  )
  lg.setColor(tc[1], tc[2], tc[3], washA * 0.42)
  lg.rectangle("fill", x, y + washH * 0.55, w, washH * 0.45)

  -- Subtle lower depth band for obsidian weight
  lg.setColor(4 / 255, 6 / 255, 12 / 255, 0.38 * alpha)
  lg.polygon("fill",
    x, y + h - cut - h * 0.22,
    x + w, y + h - cut - h * 0.22,
    x + w, y + h - cut,
    x + w - cut, y + h,
    x + cut, y + h,
    x, y + h - cut
  )

  -- Inner inset hairline frame
  buildOcta(_octaIn, x + 4, y + 4, w - 8, h - 8, max(4, cut - 3))
  lg.setColor(1, 1, 1, (0.055 + 0.045 * tHov) * alpha)
  lg.setLineWidth(1.0)
  lg.polygon("line", _octaIn)

  -- Outer rarity border (interpolated smoothly on hover/focus)
  local br = st.border[1] + (st.hoverBorder[1] - st.border[1]) * tHov
  local bg = st.border[2] + (st.hoverBorder[2] - st.border[2]) * tHov
  local bb = st.border[3] + (st.hoverBorder[3] - st.border[3]) * tHov
  local ba = (st.border[4] + (st.hoverBorder[4] - st.border[4]) * tHov) * alpha
  if st.isDestiny or st.rarity == "card-legendary" then
    local pulse = 0.5 + 0.5 * sin(clock * pi / 2.6)
    ba = min(1.0, ba * (0.86 + 0.22 * pulse))
  end
  lg.setColor(br, bg, bb, ba)
  lg.setLineWidth(1.25 + 0.65 * tHov)
  lg.polygon("line", _octa)

  -- Luminous rarity top rail (Neo-Arcane signature accent)
  local tr = st.topRail
  lg.setColor(tr[1], tr[2], tr[3], min(1.0, (tr[4] + 0.2 * tHov) * alpha))
  lg.setLineWidth(2.4 + 0.6 * tHov)
  lg.line(x + cut + 1, y + 1.2, x + w - cut - 1, y + 1.2)
  lg.setLineWidth(1)

  -- Crisp metallic corner ticks
  drawCornerTicks(x, y, w, h, cut, { br, bg, bb }, (0.28 + 0.35 * tHov) * alpha)
end

local function drawIconPedestal(cx, cy, size, st, cardId, alpha)
  local half = size * 0.5
  local x, y = cx - half, cy - half
  local cut = max(5, floor(size * 0.19 + 0.5))
  buildOcta(_octa, x, y, size, size, cut)
  lg.setColor(5 / 255, 8 / 255, 16 / 255, 0.94 * alpha)
  lg.polygon("fill", _octa)

  -- Inner subtle octagon ring
  buildOcta(_octaIn, x + 3, y + 3, size - 6, size - 6, max(3, cut - 2))
  lg.setColor(st.pedestalBorder[1], st.pedestalBorder[2], st.pedestalBorder[3], 0.22 * alpha)
  lg.setLineWidth(1.0)
  lg.polygon("line", _octaIn)

  -- Outer chamfered pedestal frame
  lg.setColor(st.pedestalBorder[1], st.pedestalBorder[2], st.pedestalBorder[3], st.pedestalBorder[4] * alpha)
  lg.setLineWidth(1.4)
  lg.polygon("line", _octa)
  lg.setLineWidth(1)

  -- Crisp HD card icon (192x192 atlas)
  local iconSize = floor(size * 0.72 + 0.5)
  icons.drawCard(cardId, cx, cy, iconSize, 1, 1, 1, alpha)
end

local function drawFusionRibbon(x, y, w, h, text, isReady, font, alpha)
  buildChamfer(_cham, x, y, w, h, 5)
  vg.push(); vg.setIdentity(); vg.setAlpha(alpha)
  local fg = vg.linearGradientCompiled(x, y, x + w, y, isReady and FUSION_READY_STOPS or FUSION_BG_STOPS)
  vg.setFillGradient(fg)
  fillVertsVg(_cham, 12)
  vg.setFillGradient(nil)
  vg.pop()

  local bc = isReady and COL_CYAN or COL_GOLD
  lg.setColor(bc[1], bc[2], bc[3], (isReady and 0.85 or 0.65) * alpha)
  lg.setLineWidth(1.1)
  lg.polygon("line", _cham)
  lg.setLineWidth(1)

  -- Small diamond star + text centered
  local txtW = theme.measureTrackedText(text, font, 0.5)
  local totalW = 9 + txtW
  local sx = x + max(6, (w - totalW) * 0.5)
  drawDiamondGlyph(sx + 2.5, y + h * 0.5, 2.8, bc, alpha)
  local tc = isReady and COL_WHITE or COL_GOLD
  theme.drawTrackedText(text, sx + 9, y + (h - font:getHeight()) * 0.5 + 0.5, max(20, w - 18), font, { tc[1], tc[2], tc[3], alpha }, "left", 0.5)
end

local function drawEffectLedger(x, y, w, h, effs, accentCol, labelTxt, textCol, font, fLabel, align, alpha)
  buildChamfer(_cham, x, y, w, h, 5)
  lg.setColor(6 / 255, 9 / 255, 18 / 255, 0.88 * alpha)
  lg.polygon("fill", _cham)
  lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.28 * alpha)
  lg.setLineWidth(1.0)
  lg.polygon("line", _cham)

  -- Left semantic accent bar
  lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.90 * alpha)
  lg.rectangle("fill", x + 1, y + 5, 2.5, max(6, h - 10))

  local cy = y + 4
  if labelTxt and labelTxt ~= "" then
    lg.setFont(fLabel)
    lg.setColor(accentCol[1], accentCol[2], accentCol[3], alpha)
    lg.printf(theme.utf8Upper(labelTxt), x + 9, cy, w - 14, align or "center")
    cy = cy + fLabel:getHeight() + 3
  end
  local lineStep = font:getHeight() + (align == "left" and 2 or 3)
  for i = 1, #effs do
    local eff = effs[i]
    local ec = (eff.kind == "penalty") and COL_CRIMSON or textCol
    modalWidgets.drawEffectTextWithArrow(font, eff.text or "", x + 9, cy, w - 14, align or "center", ec, ec, alpha)
    cy = cy + lineStep
  end
end

local function drawLevelPipsAndProgress(x, y, w, h, curLvl, nextLvl, maxLvl, progTxt, font, accentCol, align, alpha)
  local midY = y + h * 0.5
  local hasPips = (maxLvl and maxLvl > 0 and maxLvl <= 6)
  local pipSize = 6
  local pipGap = 5
  local pipsW = hasPips and (maxLvl * pipSize + (maxLvl - 1) * pipGap) or 0
  local txtW = (progTxt and progTxt ~= "") and font:getWidth(progTxt) or 0
  local sep = (hasPips and txtW > 0) and 8 or 0
  local totalW = pipsW + sep + txtW
  local sx = (align == "left") and x or (x + (w - totalW) * 0.5)

  if hasPips then
    local c = curLvl or 0
    local n = nextLvl or c
    for i = 1, maxLvl do
      local px = sx + (i - 1) * (pipSize + pipGap) + pipSize * 0.5
      local r = pipSize * 0.5 + 0.5
      if i <= c then
        drawDiamondGlyph(px, midY, r, accentCol, 0.95 * alpha)
      elseif i <= n then
        drawDiamondGlyph(px, midY, r + 0.6, COL_WHITE, 0.95 * alpha)
        drawDiamondGlyph(px, midY, r * 0.55, accentCol, 1.0 * alpha)
      else
        lg.setColor(1, 1, 1, 0.22 * alpha)
        lg.setLineWidth(1.0)
        lg.polygon("line", px, midY - r, px + r, midY, px, midY + r, px - r, midY)
      end
    end
    sx = sx + pipsW + sep
  end

  if txtW > 0 then
    lg.setFont(font)
    lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.90 * alpha)
    lg.print(progTxt, sx, midY - font:getHeight() * 0.5)
  end
end

local function drawBossBanner(pivotX, curY, bw, bossH, bossCtx, isMobile, alpha)
  local bx = pivotX - bw * 0.5
  buildOcta(_octa, bx, curY, bw, bossH, 9)
  vg.push(); vg.setIdentity(); vg.setAlpha(alpha)
  local bg = vg.linearGradientCompiled(bx, curY, bx + bw, curY + bossH, BOSS_BANNER_STOPS)
  vg.setFillGradient(bg)
  fillVertsVg(_octa, 16)
  vg.setFillGradient(nil)
  vg.pop()
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.72 * alpha)
  lg.setLineWidth(1.4)
  lg.polygon("line", _octa)
  lg.setLineWidth(1)

  local bDefTxt = theme.utf8Upper(i18n.t("match.upgrade.bossDefeated"))
  local fBD = theme.font("cinzel", isMobile and 8 or 9.5, 800)
  local bpW = theme.measureTrackedText(bDefTxt, fBD, 1.2) + 30
  local bpH = isMobile and 16 or 18
  local bpX = pivotX - bpW * 0.5
  buildChamfer(_cham, bpX, curY + 6, bpW, bpH, 4)
  lg.setColor(241 / 255, 196 / 255, 15 / 255, 0.24 * alpha)
  lg.polygon("fill", _cham)
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.55 * alpha)
  lg.polygon("line", _cham)
  icons.drawUi("boss_crown", bpX + 11, curY + 6 + bpH * 0.5, 10, COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], alpha)
  theme.drawTrackedText(bDefTxt, bpX + 20, curY + 6 + (bpH - fBD:getHeight()) * 0.5 + 0.5, nil, fBD, { COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], alpha }, "left", 1.2)

  local bName = theme.utf8Upper(tostring(bossCtx.bossName or ""))
  local bTitle = i18n.t("match.upgrade.victory", { boss = bName })
  local fBT = theme.font("cinzel", isMobile and 12 or 14.5, 800)
  theme.drawShadowedText(bTitle, bx + 10, curY + (isMobile and 24 or 27), bw - 20, fBT, { 1, 1, 1, alpha }, "center", {
    dropShadow = { dx = 0, dy = 2, alpha = 0.85 },
    glow = { color = COL_GOLD, radius = 2.0, alpha = 0.38, passes = 4 },
    tracking = 1.1,
  })

  local curChoice = (bossCtx.chosenCount or 0) + 1
  local remB = max(0, (bossCtx.pending or 1) - 1)
  local totalB = max(bossCtx.totalCount or (bossCtx.pending or 1), (bossCtx.chosenCount or 0) + (bossCtx.pending or 1))
  local cntTxt = i18n.t("match.upgrade.counter", { total = totalB, current = curChoice, remaining = remB })
  local fCnt = theme.font("outfit", isMobile and 9.5 or 11, 700)
  lg.setFont(fCnt)
  lg.setColor(243 / 255, 156 / 255, 18 / 255, alpha)
  lg.printf(cntTxt, bx + 10, curY + bossH - (isMobile and 16 or 18), bw - 20, "center")
end

local function drawRerollButton(id, rx, ry, rw, rh, remCount, isMobile, onReroll, alpha, hX, hY, hW, hH)
  local hit = widgets.registerRect(id, hX, hY, hW, hH, function()
    if onReroll and M.canAcceptInput() then onReroll() end
  end)
  local hov = hit.hovered
  local by = ry + (hov and -1.5 or 0)
  local cut = 7

  buildChamfer(_cham, rx, by, rw, rh, cut)
  vg.push(); vg.setIdentity(); vg.setAlpha(alpha)
  local rg = vg.linearGradientCompiled(rx, by, rx + rw, by + rh, REROLL_BTN_STOPS)
  vg.setFillGradient(rg)
  fillVertsVg(_cham, 12)
  vg.setFillGradient(nil)
  vg.pop()

  lg.setColor(192 / 255, 132 / 255, 252 / 255, (hov and 0.98 or 0.72) * alpha)
  lg.setLineWidth(hov and 1.6 or 1.2)
  lg.polygon("line", _cham)
  lg.setColor(1, 1, 1, (hov and 0.24 or 0.14) * alpha)
  lg.line(rx + cut, by + 1, rx + rw - 2, by + 1)
  lg.setLineWidth(1)

  local lbl = theme.utf8Upper(i18n.t("match.upgrade.reroll"))
  local remTxt = isMobile and tostring(remCount) or (tostring(remCount) .. " " .. i18n.t("match.upgrade.remaining"))
  local lf = theme.font("cinzel", isMobile and 11 or 12.5, 800)
  local rf = theme.font("outfit", isMobile and 10 or 10.5, 800)
  local hf = theme.font("outfit", 10, 800)

  local lblDisplay = isMobile and (lbl:match("^(%S+)") or lbl) or lbl
  if isMobile then
    local firstWord = lbl:match("^(%S+)")
    lblDisplay = firstWord or lbl
  end
  local lw = theme.measureTrackedText(lblDisplay, lf, isMobile and 1.0 or 1.4)
  local remW = rf:getWidth(remTxt) + (isMobile and 14 or 16)
  local hkStr = "[R]"
  local hkW = isMobile and 0 or hf:getWidth(hkStr)
  local contentW = 15 + 7 + lw + 10 + remW + (hkW > 0 and (10 + hkW) or 0)
  local ix = rx + (rw - contentW) * 0.5

  icons.drawUi("dice", ix + 7.5, by + rh * 0.5, 14, 1, 1, 1, alpha)
  theme.drawTrackedText(lblDisplay, ix + 22, by + (rh - lf:getHeight()) * 0.5 + 0.5, nil, lf, { 1, 1, 1, alpha }, "left", isMobile and 1.0 or 1.4)

  local px = ix + 22 + lw + 10
  local py = by + (rh - 20) * 0.5
  buildChamfer(_cham, px, py, remW, 20, 4)
  lg.setColor(0, 0, 0, 0.45 * alpha)
  lg.polygon("fill", _cham)
  lg.setColor(192 / 255, 132 / 255, 252 / 255, 0.45 * alpha)
  lg.polygon("line", _cham)
  lg.setFont(rf)
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], alpha)
  lg.printf(remTxt, px, py + (20 - rf:getHeight()) * 0.5, remW, "center")

  if hkW > 0 then
    lg.setFont(hf)
    lg.setColor(1, 1, 1, 0.72 * alpha)
    lg.print(hkStr, px + remW + 10, by + (rh - hf:getHeight()) * 0.5)
  end
end

local function drawAutoButton(id, ax, ay, aw, ah, label, isCompact, onAutoSkip, alpha, hX, hY, hW, hH)
  local hit = widgets.registerRect(id, hX, hY, hW, hH, function()
    if onAutoSkip and M.canAcceptInput() then onAutoSkip() end
  end)
  local hov = hit.hovered
  local by = ay + (hov and -1.5 or 0)
  local cut = 6

  buildChamfer(_cham, ax, by, aw, ah, cut)
  vg.push(); vg.setIdentity(); vg.setAlpha(alpha)
  local g = vg.linearGradientCompiled(ax, by, ax + aw, by + ah, AUTO_BTN_STOPS)
  vg.setFillGradient(g)
  fillVertsVg(_cham, 12)
  vg.setFillGradient(nil)
  vg.pop()

  lg.setColor(245 / 255, 158 / 255, 11 / 255, (hov and 0.95 or 0.65) * alpha)
  lg.setLineWidth(hov and 1.4 or 1.1)
  lg.polygon("line", _cham)
  lg.setLineWidth(1)

  local f = theme.font("outfit", isCompact and 10.5 or 10, 800)
  local cleanLbl = theme.utf8Upper(stripLeadingEmoji(label))
  local tw = theme.measureTrackedText(cleanLbl, f, 0.6)
  local contentW = 11 + 5 + tw
  local sx = ax + (aw - contentW) * 0.5
  drawLightningGlyph(sx + 5, by + ah * 0.5, 11, { 253 / 255, 224 / 255, 71 / 255 }, alpha)
  theme.drawTrackedText(cleanLbl, sx + 15, by + (ah - f:getHeight()) * 0.5 + 0.5, nil, f, { 253 / 255, 230 / 255, 138 / 255, alpha }, "left", 0.6)
end

local function drawKeycap(x, y, idx, isActive, alpha)
  local kStr = "[" .. tostring(idx) .. "]"
  local fk = theme.font("outfit", 10, 800)
  local kw = fk:getWidth(kStr) + 12
  local kh = 18
  buildChamfer(_cham, x - kw, y, kw, kh, 4)
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], (isActive and 0.28 or 0.12) * alpha)
  lg.polygon("fill", _cham)
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], (isActive and 0.95 or 0.38) * alpha)
  lg.setLineWidth(isActive and 1.2 or 1.0)
  lg.polygon("line", _cham)
  lg.setLineWidth(1)
  lg.setFont(fk)
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], (isActive and 1.0 or 0.88) * alpha)
  lg.printf(kStr, x - kw, y + (kh - fk:getHeight()) * 0.5, kw, "center")
end

local function drawDesktopCards(offer, L, pivotX, gridY, toScreenRect, onPick)
  local cards = offer.cards
  local cardW, cardH, gap = L.cardW, L.maxDesktopCardH, L.gridGap
  local totalW = #cards * cardW + max(0, #cards - 1) * gap
  local startX = pivotX - totalW * 0.5
  local padX = L.padX
  local innerW = cardW - padX * 2
  local S = L.S
  local selectTxt = theme.utf8Upper(i18n.t("match.upgrade.selectHint"))
  local fCta = theme.font("cinzel", max(8.5, floor(9 * S)), 800)

  for i = 1, #cards do
    local d = cards[i]
    local cAlpha, cDy = modalWidgets.cascade(openTime, 0.06 + (i - 1) * 0.045, 0.34, 18)
    local x = startX + (i - 1) * (cardW + gap)
    local hX, hY, hW, hH = toScreenRect(x, gridY, cardW, cardH)
    local hit = widgets.registerRect("upg_card_" .. d.idx, hX, hY, hW, hH, function()
      if onPick and M.canAcceptInput() then onPick(d.idx) end
    end)
    hoverRaw[i] = hit.hovered
    if hit.hovered and focusIdx ~= 0 and focusIdx ~= i then focusIdx = 0 end
    local tHov = hoverT[i]
    local lift = -7 * tHov * S
    local y = gridY + cDy + lift
    local st = d.st

    drawTarotSurface(x, y, cardW, cardH, L.cardCut, st, tHov, cAlpha)

    -- Header bar: Category left, keycap right
    local hdrY = y + floor(13 * S)
    local catCol = st.isDestiny and COL_PURPLE or COL_MUTED
    icons.drawUi(d.catIcon, x + padX + 5.5, hdrY + 6.5, 11, catCol[1], catCol[2], catCol[3], cAlpha)
    theme.drawTrackedText(d.catText, x + padX + 16, hdrY + 1, nil, L.fCat, { catCol[1], catCol[2], catCol[3], cAlpha }, "left", 1.1)
    drawKeycap(x + cardW - padX, hdrY - 2, d.idx, tHov > 0.2, cAlpha)

    -- Octagonal pedestal + HD icon
    local pedCY = hdrY + 20 + floor(6 * S) + L.pedSize * 0.5
    drawIconPedestal(x + cardW * 0.5, pedCY, L.pedSize, st, d.opt.id, cAlpha)

    -- Title + non-redundant Subtitle (NEW WEAPON / WEAPON • RARITY / RARITY)
    local ty = pedCY + L.pedSize * 0.5 + floor(10 * S)
    theme.drawTrackedText(d.title, x + padX, ty, innerW, L.fCardTitle, { 1, 1, 1, cAlpha }, "center", 0.7)
    local titleH = measureWrappedHeight(L.fCardTitle, d.title, innerW, 1.18)
    local by = ty + titleH + 3
    if d.isNew then
      local nwW = min(innerW, theme.measureTrackedText(d.subText, L.fBadge, 0.9) + 18)
      local nwX = x + (cardW - nwW) * 0.5
      buildChamfer(_cham, nwX, by - 1, nwW, L.fBadge:getHeight() + 4, 4)
      lg.setColor(0.0, 245 / 255, 212 / 255, 0.16 * cAlpha)
      lg.polygon("fill", _cham)
      lg.setColor(0.0, 245 / 255, 212 / 255, 0.58 * cAlpha)
      lg.polygon("line", _cham)
    end
    theme.drawTrackedText(d.subText, x + padX, by + (d.isNew and 1 or 0), innerW, L.fBadge, { d.subCol[1], d.subCol[2], d.subCol[3], cAlpha }, "center", 0.9)

    -- Description
    local descY = by + L.fBadge:getHeight() + floor(8 * S)
    theme.drawWrappedText(d.desc, x + padX, descY, innerW, L.fDesc, { COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], cAlpha }, "center", 4)

    -- Bottom-anchored Ledger + Fusion Ribbon + Level Pips + Hover CTA
    local ctaArea = floor(18 * S)
    local botY = y + cardH - floor(8 * S) - ctaArea
    local hasFoot = (d.progress ~= "") or (d.lvlMax ~= nil)
    if hasFoot then
      botY = botY - L.pipsH
      drawLevelPipsAndProgress(x + padX, botY, innerW, L.pipsH, d.lvlCur, d.lvlNext, d.lvlMax, d.progress, L.fProg, st.accent, "center", cAlpha)
      botY = botY - 6
    end

    local ledgerTopY
    if st.isDestiny then
      local py = botY - d.penaltyH
      drawEffectLedger(x + padX, py, innerW, d.penaltyH, d.effPenalty, COL_CRIMSON, i18n.t("cards.penalty"), COL_CRIMSON, L.fEff, L.fPillLbl, "center", cAlpha)
      local pby = py - 5 - d.bonusH
      drawEffectLedger(x + padX, pby, innerW, d.bonusH, d.effBonus, COL_GREEN, i18n.t("cards.benefit"), COL_GREEN, L.fEff, L.fPillLbl, "center", cAlpha)
      ledgerTopY = pby
    else
      local py = botY - d.pillH
      drawEffectLedger(x + padX, py, innerW, d.pillH, d.effAll, st.accent, nil, st.effectCol, L.fEff, L.fPillLbl, "center", cAlpha)
      ledgerTopY = py
    end

    if d.fusionText then
      drawFusionRibbon(x + padX, ledgerTopY - L.fusionH - 6, innerW, L.fusionH, d.fusionText, d.fusionReady, L.fFusion, cAlpha)
    end

    -- Subtle hover/focus selection CTA on bottom edge
    if tHov > 0.05 then
      local ctaY = y + cardH - ctaArea - floor(4 * S)
      theme.drawTrackedText(selectTxt, x + padX, ctaY + (ctaArea - fCta:getHeight()) * 0.5, innerW, fCta, { st.hoverBorder[1], st.hoverBorder[2], st.hoverBorder[3], tHov * cAlpha }, "center", 1.8)
    end
  end

  return gridY + cardH + floor(16 * S)
end

local function drawMobileCards(offer, L, pivotX, curY, toScreenRect, onPick)
  local cards = offer.cards
  local cardW, gap, padX = L.cardW, L.gridGap, L.padX
  local innerW = cardW - padX * 2
  local startX = pivotX - cardW * 0.5

  for i = 1, #cards do
    local d = cards[i]
    local cAlpha, cDy = modalWidgets.cascade(openTime, 0.05 + (i - 1) * 0.04, 0.30, 12)
    local hX, hY, hW, hH = toScreenRect(startX, curY, cardW, d.natH)
    local hit = widgets.registerRect("m_upg_card_" .. d.idx, hX, hY, hW, hH, function()
      if onPick and M.canAcceptInput() then onPick(d.idx) end
    end)
    hoverRaw[i] = hit.hovered
    local y = curY + cDy
    local st = d.st

    drawTarotSurface(startX, y, cardW, d.natH, L.cardCut, st, hoverT[i], cAlpha)

    -- Row 1: Category left (+ optional small new indicator right)
    local catCol = st.isDestiny and COL_PURPLE or COL_MUTED
    icons.drawUi(d.catIcon, startX + padX + 5, y + 17, 10, catCol[1], catCol[2], catCol[3], cAlpha)
    theme.drawTrackedText(d.catText, startX + padX + 14, y + 11.5, nil, L.fCat, { catCol[1], catCol[2], catCol[3], cAlpha }, "left", 1.0)
    if d.isNew then
      local nwTxt = theme.utf8Upper(i18n.t("match.upgrade.newWeapon"))
      local nwW = theme.measureTrackedText(nwTxt, L.fFusion, 0.7) + 12
      local nwX = startX + cardW - padX - nwW
      buildChamfer(_cham, nwX, y + 9, nwW, 16, 4)
      lg.setColor(0.0, 245 / 255, 212 / 255, 0.18 * cAlpha)
      lg.polygon("fill", _cham)
      lg.setColor(0.0, 245 / 255, 212 / 255, 0.65 * cAlpha)
      lg.polygon("line", _cham)
      theme.drawTrackedText(nwTxt, nwX, y + 12, nwW, L.fFusion, { COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], cAlpha }, "center", 0.7)
    end

    -- Row 2: Octagonal pedestal left + Title & Subtitle right
    local pedCY = y + 30 + L.pedSize * 0.5
    drawIconPedestal(startX + padX + L.pedSize * 0.5, pedCY, L.pedSize, st, d.opt.id, cAlpha)

    local tx = startX + padX + L.pedSize + 11
    local tw = cardW - (tx - startX) - padX
    theme.drawTrackedText(d.title, tx, pedCY - 13, tw, L.fCardTitle, { 1, 1, 1, cAlpha }, "left", 0.6)
    theme.drawTrackedText(d.subText, tx, pedCY + 4, tw, L.fBadge, { d.subCol[1], d.subCol[2], d.subCol[3], cAlpha }, "left", 0.8)

    -- Row 3: Description
    local descY = y + 30 + L.pedSize + 6
    local descH = measureWrappedHeight(L.fDesc, d.desc, innerW, 1.24)
    theme.drawWrappedText(d.desc, startX + padX, descY, innerW, L.fDesc, { COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], cAlpha }, "left", 3)

    local effY = descY + descH + 6
    if d.fusionText then
      drawFusionRibbon(startX + padX, effY, innerW, L.fusionH, d.fusionText, d.fusionReady, L.fFusion, cAlpha)
      effY = effY + L.fusionH + 5
    end

    -- Row 4: Effect ledger(s)
    if st.isDestiny then
      drawEffectLedger(startX + padX, effY, innerW, d.bonusH, d.effBonus, COL_GREEN, i18n.t("cards.benefit"), COL_GREEN, L.fEff, L.fPillLbl, "left", cAlpha)
      drawEffectLedger(startX + padX, effY + d.bonusH + 5, innerW, d.penaltyH, d.effPenalty, COL_CRIMSON, i18n.t("cards.penalty"), COL_CRIMSON, L.fEff, L.fPillLbl, "left", cAlpha)
      effY = effY + d.bonusH + 5 + d.penaltyH
    else
      drawEffectLedger(startX + padX, effY, innerW, d.pillH, d.effAll, st.accent, nil, st.effectCol, L.fEff, L.fPillLbl, "left", cAlpha)
      effY = effY + d.pillH
    end

    if (d.progress ~= "") or (d.lvlMax ~= nil) then
      drawLevelPipsAndProgress(startX + padX, effY + 5, innerW, L.pipsH, d.lvlCur, d.lvlNext, d.lvlMax, d.progress, L.fProg, st.accent, "left", cAlpha)
    end

    curY = curY + d.natH + gap
  end
  return curY - gap + 10
end

-- =============================================================================
-- MAIN DRAW ENTRYPOINT
-- =============================================================================

function M.draw(world, player, playerMod, viewW, viewH, onPick, onReroll, onAutoSkip)
  if not world or not world.isLevelUpOpen or not world.levelUpChoices then return end
  local choices = world.levelUpChoices
  local pending = world.pendingLevelUps or 1
  local bossCtx = world.bossRewardContext
  if bossCtx then bossCtx.pending = pending end
  local langNow = i18n.getLanguage and i18n.getLanguage() or "pt-BR"

  -- Auto-refresh offer cache ONLY when choices/language/level change (zero per-frame cloning!)
  if (not cachedOffer)
    or cachedOffer.choicesRef ~= choices
    or cachedOffer.lang ~= langNow
    or cachedOffer.playerLevel ~= (player.level or 1)
  then
    local isNewOffer = (not cachedOffer) or cachedOffer.choicesRef ~= choices
    if isNewOffer and not deterministicMode then
      openTime = 0
      inputGuard = 0.28
      focusIdx = 0
      hoverT[1], hoverT[2], hoverT[3] = 0, 0, 0
      hoverRaw[1], hoverRaw[2], hoverRaw[3] = false, false, false
    end
    cachedOffer = buildOfferCache(choices, player, playerMod, pending, viewW, viewH)
  else
    cachedOffer.pending = pending
    cachedOffer.playerHp = max(0, floor((player.hp or 0) + 0.5))
    cachedOffer.playerMaxHp = max(1, floor((player.maxHp or 1) + 0.5))
  end

  local hasReroll = (player.rerolls or 0) > 0 and onReroll ~= nil
  local hasAuto = (pending > 1) and onAutoSkip ~= nil
  local L = measureOfferLayout(cachedOffer, viewW, viewH, bossCtx, hasReroll, hasAuto)
  local isMobile = L.isMobile
  local S = L.S

  -- 1. Atmospheric backdrop over blur_stasis.glsl
  modalWidgets.drawModalBackdrop(viewW, viewH, "levelup")

  -- Vertical centering & graceful autofit
  local availH = viewH - (isMobile and 18 or 26)
  local fitScale = (L.stageH > availH and L.stageH > 0) and (availH / L.stageH) or 1.0
  local baseY = max(isMobile and 9 or 13, (viewH - L.stageH * fitScale) * 0.5)
  local pivotX = viewW * 0.5

  local function toScreenRect(rx, ry, rw, rh)
    if fitScale == 1.0 then return rx, ry, rw, rh end
    return pivotX + (rx - pivotX) * fitScale, baseY + (ry - baseY) * fitScale, rw * fitScale, rh * fitScale
  end

  local hAlpha, hDy = modalWidgets.cascade(openTime, 0.0, 0.30, 10)
  lg.push()
  if fitScale ~= 1.0 then
    lg.translate(pivotX, baseY)
    lg.scale(fitScale, fitScale)
    lg.translate(-pivotX, -baseY)
  end

  local curY = baseY + hDy

  -- 2. Boss Reward Banner (optional)
  if bossCtx and L.bossH > 0 then
    local bw = isMobile and min(viewW - 24, 368) or min(viewW - 60, floor(540 * S))
    drawBossBanner(pivotX, curY, bw, L.bossH, bossCtx, isMobile, hAlpha)
    curY = curY + L.bossH + (isMobile and 7 or floor(11 * S))
  end

  -- 3. Arcane Ascension Sigil
  if L.sigilR > 0 then
    modalWidgets.drawLevelUpSigil(pivotX, curY + L.sigilR, L.sigilR, clock, hAlpha)
    curY = curY + L.sigilR * 2 + (isMobile and 6 or floor(9 * S))
  end

  -- 4. Eyebrow, Title & Subtitle
  local eyeTxt = theme.utf8Upper(i18n.t(bossCtx and "match.upgrade.bossEyebrow" or "match.upgrade.eyebrow"))
  local eyeH = drawLevelUpEyebrow(eyeTxt, pivotX, curY, isMobile and (viewW - 24) or floor(580 * S), L.fEye, hAlpha)
  curY = curY + eyeH + 3

  local titleTxt = theme.utf8Upper(i18n.t("match.upgrade.title"))
  theme.drawShadowedText(titleTxt, 12, curY, viewW - 24, L.fTitle, { 1, 1, 1, hAlpha }, "center", {
    tracking = isMobile and 1.6 or (3.0 * S),
    dropShadow = { dx = 2, dy = 3, alpha = 0.88 },
    glow = { color = COL_GOLD, radius = 3.6, alpha = 0.42, passes = 6 },
  })
  curY = curY + L.fTitle:getHeight()

  if L.showSub then
    local bWord = (pending == 1) and i18n.t("match.upgrade.blessings.one", { count = pending }) or i18n.t("match.upgrade.blessings.other", { count = pending })
    local subTxt = i18n.t("match.upgrade.sub") .. (pending > 1 and ("  •  " .. bWord) or "")
    curY = curY + 2
    lg.setFont(L.fSub)
    lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.90 * hAlpha)
    lg.printf(subTxt, pivotX - floor(340 * S), curY, floor(680 * S), "center")
    curY = curY + L.fSub:getHeight() + floor(8 * S)
  else
    curY = curY + (isMobile and 6 or floor(8 * S))
  end

  -- 5. Meta Chips Row (ASCENSÃO + FILA — unified chamfered geometry)
  local ascLbl = theme.utf8Upper(i18n.t("match.upgrade.ascension"))
  local ascVal = i18n.t("match.common.level", { number = player.level or 1 })
  local qLbl = theme.utf8Upper(i18n.t("match.upgrade.queue"))
  local qVal = theme.utf8Upper((pending == 1) and i18n.t("match.upgrade.blessings.one", { count = pending }) or i18n.t("match.upgrade.blessings.other", { count = pending }))
  local chip1W = theme.measureTrackedText(ascLbl, L.fChipLbl, 1.0) + 6 + L.fChipVal:getWidth(ascVal) + (isMobile and 20 or 26)
  local chip2W = (pending > 1) and (theme.measureTrackedText(qLbl, L.fChipLbl, 1.0) + 6 + L.fChipVal:getWidth(qVal) + (isMobile and 20 or 26)) or 0
  local chipGap = 10
  local rowW = chip1W + (chip2W > 0 and (chipGap + chip2W) or 0)
  local chipX = pivotX - rowW * 0.5
  drawMetaChip(chipX, curY, chip1W, L.chipH, ascLbl, ascVal, COL_CYAN, L.fChipLbl, L.fChipVal, hAlpha)
  if chip2W > 0 then
    drawMetaChip(chipX + chip1W + chipGap, curY, chip2W, L.chipH, qLbl, qVal, COL_GOLD, L.fChipLbl, L.fChipVal, hAlpha)
  end
  curY = curY + L.chipH + (isMobile and 8 or floor(12 * S))

  -- 6. Compact Build Strip (ARSENAL — HP, equipped weapons, passives)
  local stripW = isMobile and L.cardW or (#cachedOffer.cards * L.cardW + max(0, #cachedOffer.cards - 1) * L.gridGap)
  drawBuildStrip(pivotX - stripW * 0.5, curY, stripW, L.stripH, cachedOffer, L, hAlpha)
  curY = curY + L.stripH + (isMobile and 9 or floor(14 * S))

  -- 7. Tarot Cards Grid / Stack
  if isMobile then
    curY = drawMobileCards(cachedOffer, L, pivotX, curY, toScreenRect, onPick)
  else
    curY = drawDesktopCards(cachedOffer, L, pivotX, curY, toScreenRect, onPick)
  end

  -- 8. Contextual Duration Note (only for Pact / Heal / Gold cards)
  if L.showDisc then
    lg.setFont(L.fDisc)
    lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.85 * hAlpha)
    lg.printf(L.discTxt, pivotX - L.discMaxW * 0.5, curY, L.discMaxW, "center")
    curY = curY + L.discH + (isMobile and 8 or floor(10 * S))
  end

  -- 9. Footer Action Bar (Thumb-zone unified on Mobile; centered obsidian/amethyst on Desktop)
  if hasReroll or hasAuto then
    local actGap = 10
    if isMobile then
      local sx = pivotX - L.cardW * 0.5
      if hasReroll and hasAuto then
        local rw = floor((L.cardW - actGap) * 0.62)
        local aw = L.cardW - actGap - rw
        local hx1, hy1, hw1, hh1 = toScreenRect(sx, curY, rw, L.rerollH)
        drawRerollButton("upg_reroll", sx, curY, rw, L.rerollH, player.rerolls, true, onReroll, hAlpha, hx1, hy1, hw1, hh1)
        local autoTxt = i18n.t("match.upgrade.autoCompact", { count = pending })
        local hx2, hy2, hw2, hh2 = toScreenRect(sx + rw + actGap, curY, aw, L.rerollH)
        drawAutoButton("lvl_auto_skip", sx + rw + actGap, curY, aw, L.rerollH, autoTxt, true, onAutoSkip, hAlpha, hx2, hy2, hw2, hh2)
      elseif hasReroll then
        local hx1, hy1, hw1, hh1 = toScreenRect(sx, curY, L.cardW, L.rerollH)
        drawRerollButton("upg_reroll", sx, curY, L.cardW, L.rerollH, player.rerolls, true, onReroll, hAlpha, hx1, hy1, hw1, hh1)
      else
        local autoTxt = i18n.t("match.upgrade.auto", { count = pending })
        local hx2, hy2, hw2, hh2 = toScreenRect(sx, curY, L.cardW, L.rerollH)
        drawAutoButton("lvl_auto_skip", sx, curY, L.cardW, L.rerollH, autoTxt, true, onAutoSkip, hAlpha, hx2, hy2, hw2, hh2)
      end
    else
      local rw = hasReroll and floor(370 * S) or 0
      local autoTxt = hasAuto and i18n.t("match.upgrade.auto", { count = pending }) or ""
      local fAutoTmp = theme.font("outfit", 10, 800)
      local aw = hasAuto and max(165, floor(theme.measureTrackedText(theme.utf8Upper(stripLeadingEmoji(autoTxt)), fAutoTmp, 0.6) + 44)) or 0
      local totalActW = rw + aw + ((hasReroll and hasAuto) and actGap or 0)
      local ax = pivotX - totalActW * 0.5
      if hasReroll then
        local hx1, hy1, hw1, hh1 = toScreenRect(ax, curY, rw, L.rerollH)
        drawRerollButton("upg_reroll", ax, curY, rw, L.rerollH, player.rerolls, false, onReroll, hAlpha, hx1, hy1, hw1, hh1)
        ax = ax + rw + actGap
      end
      if hasAuto then
        local hx2, hy2, hw2, hh2 = toScreenRect(ax, curY, aw, L.rerollH)
        drawAutoButton("lvl_auto_skip", ax, curY, aw, L.rerollH, autoTxt, false, onAutoSkip, hAlpha, hx2, hy2, hw2, hh2)
      end
    end
  end

  lg.pop()
end

return M
