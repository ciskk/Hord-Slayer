-- Grimório de Conquistas & Santuário da Maior Jornada (1:1 HTML5 parity)
-- 7 Tabs: JOURNEY (Tarot Sanctuary), ALL (25), hero (5), combat (6), boss (6), arsenal (4), mastery (4).

local lg = love.graphics
local theme = require("src.ui.theme")
local widgets = require("src.ui.widgets")
local i18n = require("src.core.i18n")
local heroIndex = require("src.render.heroes.index")
local progression = require("src.systems.progression")
local csw = require("src.ui.screens.charSelectWidgets")
local cw = require("src.ui.screens.codexWidgets")

local M = {}

local max = math.max
local min = math.min
local abs = math.abs
local sin = math.sin
local floor = math.floor

local TABS = { "JOURNEY", "ALL", "hero", "combat", "boss", "arsenal", "mastery" }

-- Corrected HTML5 tier palette (achievements.css:371-387)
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
  dmg          = { icon = "bolt",         col = { 255/255, 118/255, 117/255 }, bd = { 255/255, 118/255, 117/255, 0.38 } },
  armor        = { icon = "armor",        col = { 0/255,   245/255, 212/255 }, bd = { 0/255,   245/255, 212/255, 0.38 } },
  wings        = { icon = "wings",        col = { 116/255, 185/255, 255/255 }, bd = { 116/255, 185/255, 255/255, 0.38 } },
  frost_passive= { icon = "frost",        col = { 129/255, 236/255, 236/255 }, bd = { 129/255, 236/255, 236/255, 0.38 } },
  orbitals     = { icon = "orbitals",     col = { 255/255, 234/255, 167/255 }, bd = { 255/255, 234/255, 167/255, 0.38 } },
  aura         = { icon = "aura",         col = { 253/255, 203/255, 110/255 }, bd = { 253/255, 203/255, 110/255, 0.38 } },
  crit         = { icon = "crit",         col = { 253/255, 121/255, 168/255 }, bd = { 253/255, 121/255, 168/255, 0.38 } },
  haste        = { icon = "cooldown",     col = { 162/255, 155/255, 254/255 }, bd = { 162/255, 155/255, 254/255, 0.38 } },
  ult_cooldown = { icon = "ult_cooldown", col = { 192/255, 132/255, 252/255 }, bd = { 192/255, 132/255, 252/255, 0.38 } },
  magnet       = { icon = "magnet",       col = { 250/255, 177/255, 160/255 }, bd = { 250/255, 177/255, 160/255, 0.38 } },
}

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

local activeTab = "JOURNEY"
local selectedAchId = "hero_ignis"
local listScroll, listMaxScroll = 0, 0
local clock = 0
local deterministicTime = nil
local listBox = { x = 0, y = 0, w = 200, h = 200 }
local listTouchId = nil
local listTouchLastX, listTouchLastY = 0, 0
local listDragMoved = 0
local isMobileList = false
local onCloseCb = nil

local function curClock()
  return deterministicTime ~= nil and deterministicTime or clock
end

local function stripStars(s)
  if type(s) ~= "string" then return "" end
  return (s:gsub("✦", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function firstPart(s)
  if type(s) ~= "string" then return "" end
  return (s:match("^([^,]+)") or s):gsub("^%s+", ""):gsub("%s+$", "")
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
  selectedAchId = id
end

function M.open(initialTab)
  progression.markAllAchievementsSeen()
  activeTab = initialTab or "JOURNEY"
  listScroll = 0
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

local function filteredAchievements()
  local all = progression.getAchievements()
  if activeTab == "ALL" then return all end
  local out = {}
  for _, a in ipairs(all) do
    if a.category == activeTab then
      out[#out + 1] = a
    end
  end
  return out
end

local function tabLabel(id)
  if id == "JOURNEY" then return i18n.t("contentUI.greatestJourney")
  elseif id == "ALL" then return i18n.t("contentUI.allAchievements", { value1 = 25 })
  elseif id == "hero" then return i18n.t("contentUI.heroes", { value1 = 5 })
  elseif id == "combat" then return i18n.t("contentUI.combatCount", { value1 = 6 })
  elseif id == "boss" then return i18n.t("contentUI.bosses", { value1 = 6 })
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
  if val and val ~= key then return val:upper() end
  return i18n.t("contentUI.heroic"):upper()
end

-- Resolve evolved weapon name from items.json synergies
local function resolveSavedWeapon(w)
  local wType = tostring(w.type or w.id or "HAMMER")
  local itemsData = progression.getItemsData and progression.getItemsData() or nil
  local iconKey = wType:lower()
  if itemsData and itemsData.weaponIcons then
    iconKey = itemsData.weaponIcons[wType:upper()] or iconKey
  end
  if w.evolved and itemsData and itemsData.synergies then
    for _, syn in ipairs(itemsData.synergies) do
      if tostring(syn.weaponId):upper() == wType:upper() then
        local evoKey = "evolutions." .. tostring(syn.id) .. ".name"
        local evoName = i18n.t(evoKey)
        if evoName and evoName ~= evoKey then
          return evoName, iconKey
        end
      end
    end
  end
  local baseKey = "items." .. theme.itemKey(wType) .. ".name"
  local baseName = i18n.t(baseKey)
  return (baseName ~= baseKey and baseName) or w.name or wType, iconKey
end

local function resolveSavedPassive(p)
  if type(p) == "table" then
    local pid = tostring(p.id or "dmg")
    local nameKey = "items." .. theme.itemKey(pid) .. ".name"
    local nm = i18n.t(nameKey)
    if nm == nameKey then nm = p.name or pid end
    local valStr = ""
    if p.value ~= nil then
      local num = (p.signed and p.value >= 0 and "+" or "") .. i18n.formatNumber(p.value)
      valStr = i18n.t("content.savedValue." .. tostring(p.unit or "number"), { value = num })
    elseif p.count ~= nil then
      valStr = "Nv. " .. tostring(p.count)
    end
    return pid, nm, valStr
  elseif type(p) == "string" then
    return "dmg", p, ""
  end
  return "dmg", tostring(p), ""
end

-- =========================================================
-- JOURNEY SANCTUARY (Monumento à Maior Jornada 1:1)
-- =========================================================
local function drawJourneyMonument(bx, by, bw, bh, isMobile, tm)
  local best = progression.getBestRun()
  local ls = progression.getLifetimeStats()

  -- Outer Sanctuary Pillar
  cw.fillGradRoundRect(bx, by, bw, bh, 12, cw.GRAD_PILLAR_ACH, bx + bw * 0.5, by + bh * 0.15, 0, bx + bw * 0.5, by + bh * 0.15, max(bw, bh) * 0.78)
  lg.setColor(162/255, 155/255, 254/255, 0.28)
  lg.setLineWidth(1.2)
  lg.rectangle("line", bx, by, bw, bh, 12, 12)
  lg.setLineWidth(1)

  local pPadX, pPadY, pHdrH = isMobile and 8 or 14, isMobile and 6 or 9, isMobile and 18 or 24
  local phF = theme.font("cinzel", isMobile and 8.0 or 10.0, 800)
  lg.setFont(phF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 1)
  lg.print(i18n.t("contentUI.recordShrine"):upper(), bx + pPadX, by + pPadY + (pHdrH - phF:getHeight()) * 0.5 - 2)

  local arcTxt = i18n.t("contentUI.supremeArcana"):upper()
  local af = theme.font("cinzel", isMobile and 7.2 or 8.5, 800)
  local awW = af:getWidth(arcTxt) + 16
  local awH = isMobile and 15 or 18
  cw.drawChamferPanel(bx + bw - pPadX - awW, by + pPadY + (pHdrH - awH) * 0.5 - 2, awW, awH, 4, { 255/255, 209/255, 102/255, 0.14 }, { 255/255, 209/255, 102/255, 0.55 }, 1, nil)
  lg.setFont(af); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
  lg.printf(arcTxt, bx + bw - pPadX - awW, by + pPadY + (pHdrH - awH) * 0.5 - 2 + (awH - af:getHeight()) * 0.5, awW, "center")

  lg.setColor(162/255, 155/255, 254/255, 0.20)
  lg.setLineWidth(1.5)
  lg.line(bx + pPadX, by + pPadY + pHdrH, bx + bw - pPadX, by + pPadY + pHdrH)
  lg.setLineWidth(1)

  local mx = bx + pPadX
  local my = by + pPadY + pHdrH + 8
  local mw = bw - pPadX * 2
  local mh = bh - pPadY * 2 - pHdrH - 8

  if not best then
    lg.setColor(10/255, 12/255, 20/255, 0.65)
    lg.rectangle("fill", mx, my, mw, mh, 12, 12)
    lg.setColor(162/255, 155/255, 254/255, 0.32)
    lg.rectangle("line", mx, my, mw, mh, 12, 12)
    local cx, cy = mx + mw * 0.5, my + mh * 0.38
    lg.setColor(18/255, 22/255, 34/255, 0.90)
    lg.circle("fill", cx, cy, 26, 28)
    lg.setColor(162/255, 155/255, 254/255, 0.35)
    lg.circle("line", cx, cy, 26, 28)
    cw.drawIcon("soul_coin", cx, cy, 24, COL_DIM, 0.9)
    lg.setFont(theme.font("cinzel", 9.0, 800)); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 1)
    lg.printf(i18n.t("contentUI.monument"):upper(), mx + 20, cy + 38, mw - 40, "center")
    lg.setFont(theme.font("deco", isMobile and 14 or 18, 900)); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
    lg.printf(i18n.t("contentUI.noChronicle"):upper(), mx + 20, cy + 54, mw - 40, "center")
    theme.drawWrappedText(i18n.t("contentUI.chronicleHint"), mx + 40, cy + 82, mw - 80, theme.font("outfit", 11, 400), COL_DIM, "center", 3)
    return
  end

  local isVic = not not best.isVictory
  local frameCol = isVic and { 241/255, 196/255, 15/255 } or { 231/255, 76/255, 60/255 }
  local cardBd = isVic and { 212/255, 175/255, 55/255 } or { 192/255, 57/255, 43/255 }
  local hk = best.heroKey or "KNIGHT"
  local hr, hg, hb = theme.hexToRgb(theme.HERO_COLORS[hk] or "#f1c40f", 1)
  local cDef = heroIndex.getCharacter(hk)

  -- Monument Inner Gold/Crimson Box
  cw.fillGradRoundRect(mx, my, mw, mh, 12, cw.GRAD_MONUMENT, mx + mw * 0.5, my + mh * 0.10, 0, mx + mw * 0.5, my + mh * 0.5, max(mw, mh) * 0.72)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.54)
  lg.setLineWidth(1.5)
  lg.rectangle("line", mx, my, mw, mh, 12, 12)
  lg.setLineWidth(1)

  local iPad = isMobile and 10 or 18
  local topH = isMobile and 34 or 42
  local ix, iy, iw = mx + iPad, my + iPad * 0.75, mw - iPad * 2

  -- Monument Header Row
  local pulseG = 0.72 + 0.28 * sin(tm * 2.5)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.35 * pulseG)
  lg.circle("fill", ix + 5, iy + 16, 8, 14)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 1)
  lg.circle("fill", ix + 5, iy + 16, 4.2, 14)

  lg.setFont(theme.font("cinzel", isMobile and 7.0 or 8.2, 800))
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 1)
  lg.print(i18n.t("contentUI.recordSanctuary"):upper(), ix + 18, iy + 2)
  lg.setFont(theme.font("cinzel", isMobile and 12 or 16, 900))
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
  lg.print(i18n.t("contentUI.monument"):upper(), ix + 18, iy + (isMobile and 12 or 14))

  -- Date chip & Victory/Defeat badge (top-right)
  local fateTxt = (isVic and i18n.t("content.record.victory") or i18n.t("content.record.defeat")):upper()
  local fF = theme.font("cinzel", isMobile and 9.0 or 11.5, 900)
  local fW = 14 + 14 + 6 + fF:getWidth(fateTxt) + 12
  local fH = isMobile and 24 or 28
  local fX = ix + iw - fW
  local fY = iy + (topH - fH) * 0.5 - 2
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.22)
  lg.rectangle("fill", fX, fY, fW, fH, 6, 6)
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.95)
  lg.setLineWidth(1.2)
  lg.rectangle("line", fX, fY, fW, fH, 6, 6)
  lg.setLineWidth(1)
  cw.drawIcon(isVic and "boss_crown" or "skull", fX + 16, fY + fH * 0.5, 13, isVic and COL_GOLD or COL_RUBY_L, 1)
  lg.setFont(fF); lg.setColor(isVic and COL_GOLD[1] or COL_RUBY_L[1], isVic and COL_GOLD[2] or COL_RUBY_L[2], isVic and COL_GOLD[3] or COL_RUBY_L[3], 1)
  lg.print(fateTxt, fX + 27, fY + (fH - fF:getHeight()) * 0.5)

  if not isMobile then
    local dateStr = best.date or "14/12/2026"
    local dTxt = i18n.t("contentUI.recordedOn", { value1 = dateStr })
    local dF = theme.font("outfit", 10.5, 500)
    local dW = 12 + 12 + 6 + dF:getWidth(dTxt) + 10
    local dH = 26
    local dX = fX - 10 - dW
    local dY = fY + 1
    lg.setColor(162/255, 155/255, 254/255, 0.12)
    lg.rectangle("fill", dX, dY, dW, dH, 6, 6)
    lg.setColor(162/255, 155/255, 254/255, 0.28)
    lg.rectangle("line", dX, dY, dW, dH, 6, 6)
    cw.drawIcon("timer", dX + 14, dY + dH * 0.5, 11, COL_LAV, 1)
    lg.setFont(dF); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
    lg.print(dTxt, dX + 24, dY + (dH - dF:getHeight()) * 0.5)
  end

  local divY = iy + topH
  lg.setColor(frameCol[1], frameCol[2], frameCol[3], 0.28)
  lg.line(ix, divY, ix + iw, divY)

  -- Main Split: Left Tarot Card | Right Details
  local gY = divY + (isMobile and 8 or 14)
  local gH = my + mh - iPad * 0.85 - gY
  local tW = isMobile and iw or min(334, floor(iw * 0.285))
  local tH = isMobile and 170 or gH
  local rx = isMobile and ix or (ix + tW + 22)
  local ry = isMobile and (gY + tH + 10) or gY
  local rw = isMobile and iw or (iw - tW - 22)
  local rh = isMobile and (gH - tH - 10) or gH

  -- LEFT: TAROT HERO CARD
  cw.fillGradRoundRect(ix, gY, tW, tH, 12, cw.GRAD_TAROT_CARD, ix + tW * 0.5, gY + tH * 0.15, 0, ix + tW * 0.5, gY + tH * 0.5, max(tW, tH) * 0.72)
  lg.setColor(cardBd[1], cardBd[2], cardBd[3], 0.98)
  lg.setLineWidth(2.0)
  lg.rectangle("line", ix, gY, tW, tH, 12, 12)
  lg.setLineWidth(1)

  -- 4 vector corner stars ✦ (TL/TR/BL/BR)
  csw.drawStar4(ix + 11, gY + 11, 4.5, cardBd, 0.92)
  csw.drawStar4(ix + tW - 11, gY + 11, 4.5, cardBd, 0.92)
  csw.drawStar4(ix + 11, gY + tH - 11, 4.5, cardBd, 0.92)
  csw.drawStar4(ix + tW - 11, gY + tH - 11, 4.5, cardBd, 0.92)

  if isMobile then
    cw.drawTarotPedestal(ix + 10, gY + 10, 128, tH - 20, hk, isVic, tm)
    lg.setFont(theme.font("cinzel", 7.8, 800)); lg.setColor(cardBd[1], cardBd[2], cardBd[3], 1)
    lg.print(stripStars(i18n.t("contentUI.supremeCodex")):upper(), ix + 150, gY + 26)
    lg.setFont(theme.font("deco", 18, 900)); lg.setColor(hr, hg, hb, 1)
    lg.print((cDef.name or hk):upper(), ix + 150, gY + 42)
    lg.setFont(theme.font("italic", 11, 400)); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
    lg.print(i18n.t("heroes." .. hk .. ".title"), ix + 150, gY + 68)
    theme.drawWrappedText('"' .. (isVic and i18n.t("contentUI.victoryQuote") or i18n.t("contentUI.defeatQuote")) .. '"', ix + 150, gY + 100, tW - 166, theme.font("italic", 10, 400), COL_SLATE, "left", 3)
  else
    -- Desktop Tarot Card Header
    local eyTxt = stripStars(i18n.t("contentUI.supremeCodex")):upper()
    local teF = theme.font("cinzel", 8.2, 800)
    local teW = teF:getWidth(eyTxt)
    local teX = ix + (tW - teW) * 0.5
    csw.drawStar4(teX - 9, gY + 22, 3.6, cardBd, 0.95)
    lg.setFont(teF); lg.setColor(cardBd[1], cardBd[2], cardBd[3], 1)
    lg.print(eyTxt, teX, gY + 17)
    csw.drawStar4(teX + teW + 9, gY + 22, 3.6, cardBd, 0.95)

    local tnF = theme.font("deco", 22, 900)
    lg.setFont(tnF); lg.setColor(hr, hg, hb, 1)
    lg.printf((cDef.name or hk):upper(), ix + 12, gY + 32, tW - 24, "center")
    local tsF = theme.font("italic", 12, 400)
    lg.setFont(tsF); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
    lg.printf(i18n.t("heroes." .. hk .. ".title"), ix + 12, gY + 58, tW - 24, "center")

    local winY = gY + 84
    local winH = tH - 84 - 46
    cw.drawTarotPedestal(ix + 16, winY, tW - 32, winH, hk, isVic, tm)

    local qTxt = '"' .. (isVic and i18n.t("contentUI.victoryQuote") or i18n.t("contentUI.defeatQuote")) .. '"'
    local qF = theme.font("italic", 11.2, 400)
    lg.setFont(qF); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
    lg.printf(qTxt, ix + 18, winY + winH + 14, tW - 36, "center")
  end

  -- RIGHT: 6 METRIC PILLS (3x2 desktop / 2x3 mobile)
  local metrics = {
    { icon = "trophy",      lbl = i18n.t("contentUI.legendScore"),    val = i18n.formatNumber(best.score or 0), unit = i18n.t("contentUI.points"), col = COL_GOLD,   bgCol = { 241/255, 196/255, 15/255 }, hero = true },
    { icon = "timer",       lbl = i18n.t("contentUI.survival"),       val = theme.formatClock(best.seconds or 0), col = { 241/255, 245/255, 249/255 }, bgCol = COL_AMBER },
    { icon = "wave_swords", lbl = i18n.t("contentUI.highestHorde"),   val = i18n.t("wave.title", { number = best.wave or 1 }), col = COL_CYAN, bgCol = COL_CYAN },
    { icon = "skull",       lbl = i18n.t("contentUI.totalKills"),     val = i18n.formatNumber(best.kills or 0), col = COL_RUBY,   bgCol = COL_RUBY },
    { icon = "sparkle",     lbl = i18n.t("contentUI.ascension"),      val = i18n.t("contentUI.level", { value1 = best.level or 1 }), col = COL_PURPLE, bgCol = COL_PURPLE },
    { icon = "soul_coin",   lbl = i18n.t("contentUI.soulsCollected"), val = "+" .. i18n.formatNumber(best.souls or 0), col = COL_GOLD, bgCol = { 241/255, 196/255, 15/255 } },
  }
  local mCols = isMobile and 2 or 3
  local mGap = isMobile and 6 or 12
  local mW = (rw - (mCols - 1) * mGap) / mCols
  local mH = isMobile and 44 or 64
  local mlF = theme.font("outfit", isMobile and 7.2 or 8.8, 800)
  for idx, m in ipairs(metrics) do
    local ci = (idx - 1) % mCols
    local ri = floor((idx - 1) / mCols)
    local px = rx + ci * (mW + mGap)
    local py = ry + ri * (mH + (isMobile and 6 or 12))
    if m.hero then
      cw.fillLinearRoundRect(px, py, mW, mH, 9, cw.GRAD_SCORE_PILL)
      lg.setColor(241/255, 196/255, 15/255, 0.56)
      lg.setLineWidth(1.3)
      lg.rectangle("line", px, py, mW, mH, 9, 9)
      lg.setLineWidth(1)
    else
      lg.setColor(14/255, 18/255, 30/255, 0.88)
      lg.rectangle("fill", px, py, mW, mH, 9, 9)
      lg.setColor(162/255, 155/255, 254/255, 0.20)
      lg.setLineWidth(1.0)
      lg.rectangle("line", px, py, mW, mH, 9, 9)
    end
    local ibSz = isMobile and 28 or 38
    local ibX, ibY = px + (isMobile and 8 or 14), py + (mH - ibSz) * 0.5
    lg.setColor(m.bgCol[1], m.bgCol[2], m.bgCol[3], 0.16)
    lg.rectangle("fill", ibX, ibY, ibSz, ibSz, 8, 8)
    lg.setColor(m.bgCol[1], m.bgCol[2], m.bgCol[3], 0.40)
    lg.rectangle("line", ibX, ibY, ibSz, ibSz, 8, 8)
    cw.drawIcon(m.icon, ibX + ibSz * 0.5, ibY + ibSz * 0.5, isMobile and 12 or 15, m.bgCol, 1)

    local tx = ibX + ibSz + (isMobile and 7 or 11)
    lg.setFont(mlF); lg.setColor(m.hero and COL_GOLD[1] or COL_MUTED[1], m.hero and COL_GOLD[2] or COL_MUTED[2], m.hero and COL_GOLD[3] or COL_MUTED[3], 1)
    lg.print(m.lbl:upper(), tx, py + (isMobile and 8 or 14))
    local mvF = theme.font("cinzel", m.hero and (isMobile and 13 or 19) or (isMobile and 12 or 16.5), 900)
    lg.setFont(mvF); lg.setColor(m.col[1], m.col[2], m.col[3], 1)
    lg.print(m.val, tx, py + (isMobile and 21 or 29))
    if m.unit and not isMobile then
      local uf = theme.font("outfit", 8.5, 800)
      lg.setFont(uf); lg.setColor(212/255, 175/255, 55/255, 0.92)
      lg.print(m.unit, tx + mvF:getWidth(m.val) + 5, py + 37)
    end
  end

  local cy = ry + (isMobile and 3 or 2) * (mH + (isMobile and 6 or 12)) + (isMobile and 4 or 10)

  -- ARSENAL CONSAGRADO
  cw.drawIcon("sword", rx + 6, cy + 7, 11.5, COL_GOLD, 1)
  local shF = theme.font("cinzel", isMobile and 9.5 or 11.5, 800)
  lg.setFont(shF); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
  lg.print(i18n.t("contentUI.arsenalConsecrated"):upper(), rx + 18, cy + 1)
  lg.setColor(1, 1, 1, 0.09)
  lg.line(rx, cy + 19, rx + rw, cy + 19)
  cy = cy + 27

  local weaps = best.weapons or {}
  local wx = rx
  local wCardH = isMobile and 38 or 48
  local wNameF = theme.font("cinzel", isMobile and 9.5 or 11.5, 800)
  local wLvlF = theme.font("outfit", isMobile and 8.5 or 9.5, 700)
  local fTagF = theme.font("outfit", 7.8, 800)
  for _, w in ipairs(weaps) do
    local wName, wIcon = resolveSavedWeapon(w)
    local isEvo = not not w.evolved
    local lvlTxt = i18n.t("contentUI.level", { value1 = w.level or 1 })
    local fusTxt = i18n.t("contentUI.fusion"):upper()
    local fusW = isEvo and (10 + 10 + fTagF:getWidth(fusTxt) + 8) or 0
    local subW = wLvlF:getWidth(lvlTxt) + (isEvo and (6 + fusW) or 0)
    local cardW = max(140, 12 + 34 + 10 + max(wNameF:getWidth(wName:upper()), subW) + 14)
    if wx + cardW > rx + rw + 2 then break end

    if isEvo then
      cw.fillLinearRoundRect(wx, cy, cardW, wCardH, 8, cw.GRAD_WPN_EVO)
      lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.95)
    else
      lg.setColor(12/255, 16/255, 26/255, 0.90)
      lg.rectangle("fill", wx, cy, cardW, wCardH, 8, 8)
      lg.setColor(1, 1, 1, 0.14)
    end
    lg.setLineWidth(1.1)
    lg.rectangle("line", wx, cy, cardW, wCardH, 8, 8)
    lg.setLineWidth(1)

    local bSz = isMobile and 24 or 32
    local bxW, byW = wx + 10, cy + (wCardH - bSz) * 0.5
    lg.setColor(4/255, 6/255, 12/255, 0.88)
    lg.rectangle("fill", bxW, byW, bSz, bSz, 6, 6)
    lg.setColor(isEvo and COL_GOLD[1] or 1, isEvo and COL_GOLD[2] or 1, isEvo and COL_GOLD[3] or 1, isEvo and 0.92 or 0.15)
    lg.rectangle("line", bxW, byW, bSz, bSz, 6, 6)
    cw.drawIcon(wIcon, bxW + bSz * 0.5, byW + bSz * 0.5, isMobile and 12 or 14, isEvo and COL_GOLD or COL_SLATE, 1)

    local txW = bxW + bSz + 9
    lg.setFont(wNameF); lg.setColor(241/255, 245/255, 249/255, 1)
    lg.print(wName:upper(), txW, cy + (isMobile and 6 or 9))
    lg.setFont(wLvlF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
    lg.print(lvlTxt, txW, cy + (isMobile and 20 or 26))
    if isEvo then
      local fx = txW + wLvlF:getWidth(lvlTxt) + 6
      local fy = cy + (isMobile and 18 or 24)
      lg.setColor(241/255, 196/255, 15/255, 0.20)
      lg.rectangle("fill", fx, fy, fusW, 15, 4, 4)
      lg.setColor(241/255, 196/255, 15/255, 0.48)
      lg.rectangle("line", fx, fy, fusW, 15, 4, 4)
      csw.drawStar4(fx + 8, fy + 7.5, 3.2, COL_GOLD, 1)
      lg.setFont(fTagF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
      lg.print(fusTxt, fx + 15, fy + (15 - fTagF:getHeight()) * 0.5)
    end
    wx = wx + cardW + 10
  end
  cy = cy + wCardH + (isMobile and 10 or 18)

  -- BÊNÇÃOS & TRANSMUTAÇÕES ATIVAS (RESTORED!)
  local passives = best.passives or {}
  cw.drawIcon("sparkle", rx + 6, cy + 7, 11.5, COL_CYAN, 1)
  lg.setFont(shF); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
  lg.print(i18n.t("contentUI.activeTransmutations", { value1 = #passives }):upper(), rx + 18, cy + 1)
  lg.setColor(1, 1, 1, 0.09)
  lg.line(rx, cy + 19, rx + rw, cy + 19)
  cy = cy + 27

  if #passives == 0 then
    lg.setFont(theme.font("italic", 10, 400)); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
    lg.print(i18n.t("contentUI.noCollectedBlessings"), rx, cy)
  else
    local px = rx
    local pChipH = isMobile and 24 or 30
    local pnF = theme.font("outfit", isMobile and 9.0 or 10.5, 600)
    local pvF = theme.font("cinzel", isMobile and 8.0 or 8.8, 800)
    for _, p in ipairs(passives) do
      local pid, pName, pVal = resolveSavedPassive(p)
      local pt = PASSIVE_THEME[pid] or { icon = "sparkle", col = COL_GOLD, bd = { 1, 0.82, 0.4, 0.35 } }
      local valBoxW = (pVal ~= "") and (pvF:getWidth(pVal) + 12) or 0
      local chipW = 10 + 14 + pnF:getWidth(pName) + (valBoxW > 0 and (7 + valBoxW) or 0) + 10
      if px + chipW > rx + rw then
        px = rx
        cy = cy + pChipH + 6
      end
      lg.setColor(12/255, 16/255, 26/255, 0.86)
      lg.rectangle("fill", px, cy, chipW, pChipH, 6, 6)
      lg.setColor(pt.bd[1], pt.bd[2], pt.bd[3], pt.bd[4])
      lg.rectangle("line", px, cy, chipW, pChipH, 6, 6)
      cw.drawIcon(pt.icon, px + 14, cy + pChipH * 0.5, 11.5, pt.col, 1)
      lg.setFont(pnF); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
      lg.print(pName, px + 24, cy + (pChipH - pnF:getHeight()) * 0.5)
      if valBoxW > 0 then
        local vx = px + 24 + pnF:getWidth(pName) + 7
        lg.setColor(241/255, 196/255, 15/255, 0.16)
        lg.rectangle("fill", vx, cy + 5, valBoxW, pChipH - 10, 4, 4)
        lg.setFont(pvF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
        lg.printf(pVal, vx, cy + 5 + (pChipH - 10 - pvF:getHeight()) * 0.5, valBoxW, "center")
      end
      px = px + chipW + 8
    end
  end

  -- MARCOS HISTÓRICOS DA CONTA (colored strip pinned to bottom)
  local stripH = isMobile and 48 or 42
  local sy = my + mh - iPad * 0.85 - stripH
  lg.setColor(10/255, 12/255, 20/255, 0.90)
  lg.rectangle("fill", rx, sy, rw, stripH, 8, 8)
  lg.setColor(162/255, 155/255, 254/255, 0.24)
  lg.rectangle("line", rx, sy, rw, stripH, 8, 8)

  local ltF = theme.font("cinzel", isMobile and 8.5 or 10.2, 800)
  local lbF = theme.font("outfit", isMobile and 8.5 or 10.2, 700)
  local lvF = theme.font("cinzel", isMobile and 9.5 or 11.2, 800)
  cw.drawIcon("keystone", rx + 18, sy + stripH * 0.5, 12.5, COL_LAV, 1)
  lg.setFont(ltF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 1)
  lg.print(i18n.t("contentUI.milestones"):upper(), rx + 29, sy + (stripH - ltF:getHeight()) * 0.5)

  if not isMobile then
    local benchItems = {
      { lbl = i18n.t("contentUI.maxKills"),     val = i18n.formatNumber(ls.singleRunMaxKills or 0),     col = COL_RUBY },
      { lbl = i18n.t("contentUI.timeRecord"),   val = theme.formatClock(ls.maxSurvivalSeconds or 0),    col = COL_AMBER },
      { lbl = i18n.t("contentUI.openedChests"), val = i18n.formatNumber(ls.totalChestsOpened or 0),     col = COL_GOLD },
    }
    local bxR = rx + rw - 16
    for i = #benchItems, 1, -1 do
      local bi = benchItems[i]
      local vw = lvF:getWidth(bi.val)
      local lw = lbF:getWidth(bi.lbl)
      bxR = bxR - vw
      lg.setFont(lvF); lg.setColor(bi.col[1], bi.col[2], bi.col[3], 1)
      lg.print(bi.val, bxR, sy + (stripH - lvF:getHeight()) * 0.5)
      bxR = bxR - 6 - lw
      lg.setFont(lbF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
      lg.print(bi.lbl, bxR, sy + (stripH - lbF:getHeight()) * 0.5)
      bxR = bxR - 18
    end
  end
end

-- =========================================================
-- MAIN DRAW
-- =========================================================
function M.draw(viewW, viewH)
  local tm = curClock()
  local isMobile = (viewW < 720)
  local achs = progression.getAchievements()
  local compCount, earnedGold = 0, 0
  for _, a in ipairs(achs) do
    if progression.isAchievementUnlocked(a.id) then
      compCount = compCount + 1
      earnedGold = earnedGold + (a.rewardGold or 0)
    end
  end
  local pct = floor((compCount / max(1, #achs)) * 100 + 0.5)
  local heroesAwake = progression.getUnlockedHeroCount()

  -- 1. Cached cosmic backdrop
  cw.drawCodexBackdrop(viewW, viewH, "achievements")

  local padX = isMobile and 8 or 12
  local stageW = min(viewW - padX * 2, 1216)
  local stageX = floor((viewW - stageW) * 0.5)

  -- 2. Monumental Header
  local curY = isMobile and 6 or 9
  local eyTxt = i18n.t("contentUI.achievementsEyebrow"):upper()
  local eyF = theme.font("cinzel", isMobile and 7.0 or 9.2, 800)
  local lineW = isMobile and 16 or 42
  local eyTotalW = min(stageW, lineW * 2 + 16 + eyF:getWidth(eyTxt))
  local eyX = (viewW - eyTotalW) * 0.5
  csw.drawFadeRule(eyX, curY + eyF:getHeight() * 0.5, lineW, COL_LAV, "left_to_right", 0.55)
  lg.setFont(eyF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.96)
  lg.printf(eyTxt, eyX + lineW + 8, curY, max(20, eyTotalW - lineW * 2 - 16), "center")
  csw.drawFadeRule(eyX + eyTotalW - lineW, curY + eyF:getHeight() * 0.5, lineW, COL_LAV, "right_to_left", 0.55)
  curY = curY + eyF:getHeight() + (isMobile and 2 or 3)

  local titleTxt = i18n.t("contentUI.achievementGrimoire"):upper()
  local titleF = theme.font("deco", isMobile and 15 or 22, 900)
  lg.setFont(titleF)
  lg.setColor(0, 0, 0, 0.90); lg.printf(titleTxt, 2, curY + 2.5, viewW, "center")
  lg.setColor(9/255, 132/255, 227/255, 0.36); lg.printf(titleTxt, -1, curY - 0.5, viewW, "center")
  lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.44); lg.printf(titleTxt, 1, curY + 0.5, viewW, "center")
  lg.setColor(1, 1, 1, 1); lg.printf(titleTxt, 0, curY, viewW, "center")
  curY = curY + titleF:getHeight() + 1

  if not isMobile then
    local subF = theme.font("outfit", 10.5, 400)
    lg.setFont(subF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
    lg.printf(i18n.t("contentUI.achievementsSubtitle"), 0, curY, viewW, "center")
    curY = curY + subF:getHeight() + 4
  else
    curY = curY + 3
  end

  -- 4 Global Meta Chips
  local chipH = isMobile and 19 or 22
  local chipGap = isMobile and 4 or 8
  local clF = theme.font("outfit", isMobile and 6.6 or 7.6, 800)
  local cvF = theme.font("cinzel", isMobile and 8.2 or 10.5, 800)
  local chips = {
    { lbl = i18n.t("contentUI.completedPlural"):upper(), val = compCount .. " / " .. #achs, col = COL_LAV,    icon = nil },
    { lbl = i18n.t("contentUI.earnedSouls"):upper(),     val = "+" .. i18n.formatNumber(earnedGold), col = COL_GOLD, icon = "star5" },
    { lbl = i18n.t("contentUI.completion"):upper(),      val = pct .. "%", col = COL_PURPLE, icon = nil },
    { lbl = i18n.t("contentUI.awakenedHeroes"):upper(),  val = heroesAwake .. " / 5", col = COL_CYAN, icon = "boss_crown" },
  }
  local function drawChip(cx, cy, ch)
    local iw = ch.icon and 14 or 0
    local w = 10 + iw + clF:getWidth(ch.lbl) + 5 + cvF:getWidth(ch.val) + 10
    cw.drawChamferPanel(cx, cy, w, chipH, 6, { 8/255, 14/255, 28/255, 0.88 }, { COL_LAV[1], COL_LAV[2], COL_LAV[3], 0.30 }, 1, nil)
    local tx = cx + 10
    if ch.icon then
      cw.drawIcon(ch.icon, tx + 4.5, cy + chipH * 0.5, 10, ch.col, 1)
      tx = tx + 14
    end
    lg.setFont(clF); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
    lg.print(ch.lbl, tx, cy + (chipH - clF:getHeight()) * 0.5 + 0.5)
    lg.setFont(cvF); lg.setColor(ch.col[1], ch.col[2], ch.col[3], 1)
    lg.print(ch.val, tx + clF:getWidth(ch.lbl) + 5, cy + (chipH - cvF:getHeight()) * 0.5)
    return w
  end
  if isMobile then
    local w1 = 10 + clF:getWidth(chips[1].lbl) + 5 + cvF:getWidth(chips[1].val) + 10
    local w2 = 10 + 14 + clF:getWidth(chips[2].lbl) + 5 + cvF:getWidth(chips[2].val) + 10
    local r1x = (viewW - (w1 + chipGap + w2)) * 0.5
    drawChip(r1x, curY, chips[1]); drawChip(r1x + w1 + chipGap, curY, chips[2])
    curY = curY + chipH + 4
    local w3 = 10 + clF:getWidth(chips[3].lbl) + 5 + cvF:getWidth(chips[3].val) + 10
    local w4 = 10 + 14 + clF:getWidth(chips[4].lbl) + 5 + cvF:getWidth(chips[4].val) + 10
    local r2x = (viewW - (w3 + chipGap + w4)) * 0.5
    drawChip(r2x, curY, chips[3]); drawChip(r2x + w3 + chipGap, curY, chips[4])
    curY = curY + chipH + 5
  else
    local totalW = 0
    for i, ch in ipairs(chips) do
      totalW = totalW + (10 + (ch.icon and 14 or 0) + clF:getWidth(ch.lbl) + 5 + cvF:getWidth(ch.val) + 10) + (i < #chips and chipGap or 0)
    end
    local cx = (viewW - totalW) * 0.5
    for _, ch in ipairs(chips) do
      cx = cx + drawChip(cx, curY, ch) + chipGap
    end
    curY = curY + chipH + 7
  end

  -- 3. Segmented Tabs Bar (7 tabs)
  local tabH = isMobile and 24 or 28
  local tabPad, tGap = 3, 3
  local tabF = theme.font("cinzel", isMobile and 6.8 or 8.8, 800)
  if isMobile then
    local r1W = floor((stageW - 3 * 4) / 4)
    for i = 1, 4 do
      local tid = TABS[i]
      local isAct = (activeTab == tid)
      local tx = stageX + (i - 1) * (r1W + 4)
      widgets.registerRect("ach_tab_" .. tid, tx, curY, r1W, tabH, function() activeTab = tid; listScroll = 0 end)
      if isAct then
        cw.fillLinearRoundRect(tx, curY, r1W, tabH, 6, tid == "JOURNEY" and cw.GRAD_TAB_JOURNEY or cw.GRAD_TAB_ACH)
        lg.setColor(tid == "JOURNEY" and COL_GOLD or COL_LAV)
        lg.rectangle("line", tx, curY, r1W, tabH, 6, 6)
      else
        lg.setColor(4/255, 8/255, 18/255, 0.78); lg.rectangle("fill", tx, curY, r1W, tabH, 6, 6)
        lg.setColor(162/255, 155/255, 254/255, 0.22); lg.rectangle("line", tx, curY, r1W, tabH, 6, 6)
      end
      lg.setFont(tabF); lg.setColor(isAct and (tid == "JOURNEY" and COL_GOLD or COL_LAV) or COL_DIM)
      lg.printf(tabLabel(tid):upper(), tx, curY + (tabH - tabF:getHeight()) * 0.5, r1W, "center")
    end
    curY = curY + tabH + 4
    local r2W = floor((stageW - 2 * 4) / 3)
    for i = 5, 7 do
      local tid = TABS[i]
      local isAct = (activeTab == tid)
      local tx = stageX + (i - 5) * (r2W + 4)
      widgets.registerRect("ach_tab_" .. tid, tx, curY, r2W, tabH, function() activeTab = tid; listScroll = 0 end)
      if isAct then
        cw.fillLinearRoundRect(tx, curY, r2W, tabH, 6, cw.GRAD_TAB_ACH)
        lg.setColor(COL_LAV); lg.rectangle("line", tx, curY, r2W, tabH, 6, 6)
      else
        lg.setColor(4/255, 8/255, 18/255, 0.78); lg.rectangle("fill", tx, curY, r2W, tabH, 6, 6)
        lg.setColor(162/255, 155/255, 254/255, 0.22); lg.rectangle("line", tx, curY, r2W, tabH, 6, 6)
      end
      lg.setFont(tabF); lg.setColor(isAct and COL_LAV or COL_DIM)
      lg.printf(tabLabel(tid):upper(), tx, curY + (tabH - tabF:getHeight()) * 0.5, r2W, "center")
    end
    curY = curY + tabH + 6
  else
    local tws, barInnerW = {}, 0
    for i, tid in ipairs(TABS) do
      local w = 10 + 5 + 5 + tabF:getWidth(tabLabel(tid):upper()) + 10
      tws[i] = w
      barInnerW = barInnerW + w + (i < #TABS and tGap or 0)
    end
    local barW = barInnerW + tabPad * 2
    local barX = (viewW - barW) * 0.5
    lg.setColor(4/255, 8/255, 18/255, 0.80); lg.rectangle("fill", barX, curY, barW, tabH, 8, 8)
    lg.setColor(162/255, 155/255, 254/255, 0.24); lg.setLineWidth(1.1); lg.rectangle("line", barX, curY, barW, tabH, 8, 8); lg.setLineWidth(1)
    local tx = barX + tabPad
    for i, tid in ipairs(TABS) do
      local tw = tws[i]
      local isAct = (activeTab == tid)
      local isJ = (tid == "JOURNEY")
      local hit = widgets.registerRect("ach_tab_" .. tid, tx, curY + tabPad, tw, tabH - tabPad * 2, function()
        activeTab = tid
        listScroll = 0
      end)
      local aCol = isJ and COL_GOLD or COL_LAV
      if isAct then
        cw.fillLinearRoundRect(tx, curY + tabPad, tw, tabH - tabPad * 2, 6, isJ and cw.GRAD_TAB_JOURNEY or cw.GRAD_TAB_ACH)
        lg.setColor(aCol[1], aCol[2], aCol[3], 0.62); lg.setLineWidth(1.1)
        lg.rectangle("line", tx, curY + tabPad, tw, tabH - tabPad * 2, 6, 6); lg.setLineWidth(1)
      elseif hit.hovered then
        lg.setColor(1, 1, 1, 0.05); lg.rectangle("fill", tx, curY + tabPad, tw, tabH - tabPad * 2, 6, 6)
      end
      local lbl = tabLabel(tid):upper()
      local sx = tx + (tw - (10 + tabF:getWidth(lbl))) * 0.5
      local cy = curY + tabH * 0.5
      lg.setColor(isAct and aCol[1] or (isJ and COL_GOLD[1] or 1), isAct and aCol[2] or (isJ and COL_GOLD[2] or 1), isAct and aCol[3] or (isJ and COL_GOLD[3] or 1), isAct and 1 or (isJ and 0.35 or 0.22))
      lg.circle("fill", sx + 2.2, cy, 2.2, 12)
      lg.setFont(tabF); lg.setColor(isAct and aCol or (hit.hovered and COL_SLATE or COL_DIM))
      lg.print(lbl, sx + 10, cy - tabF:getHeight() * 0.5)
      tx = tx + tw + tGap
    end
    curY = curY + tabH + 8
  end

  -- 4. Body (Journey Sanctuary OR 2-Pillar Achievements Bento)
  local footerH = isMobile and 34 or 36
  local bodyH = viewH - curY - footerH - (isMobile and 11 or 16)

  if activeTab == "JOURNEY" then
    drawJourneyMonument(stageX, curY, stageW, bodyH, isMobile, tm)
  else
    local list = filteredAchievements()
    local selAch = list[1]
    for _, a in ipairs(list) do
      if a.id == selectedAchId then selAch = a; break end
    end
    if selAch then selectedAchId = selAch.id end

    local rosX, rosY, rosW, rosH, dosX, dosY, dosW, dosH
    isMobileList = isMobile
    if isMobile then
      rosX, rosY, rosW, rosH = stageX, curY, stageW, 60
      dosX, dosY, dosW, dosH = stageX, curY + 66, stageW, bodyH - 66
    else
      rosW = floor(stageW * 0.41)
      rosX, rosY, rosH = stageX, curY, bodyH
      dosX, dosY, dosW, dosH = stageX + rosW + 10, curY, stageW - rosW - 10, bodyH
    end
    listBox.x, listBox.y, listBox.w, listBox.h = rosX, rosY, rosW, rosH
    local pPadX, pPadY, pHdrH = isMobile and 8 or 12, isMobile and 6 or 9, isMobile and 18 or 24

    -- PILAR 1: ROL DE GLÓRIAS & FEITOS
    cw.fillGradRoundRect(rosX, rosY, rosW, rosH, 12, cw.GRAD_PILLAR_ACH, rosX + rosW * 0.5, rosY + rosH * 0.15, 0, rosX + rosW * 0.5, rosY + rosH * 0.15, max(rosW, rosH) * 0.78)
    lg.setColor(162/255, 155/255, 254/255, 0.25); lg.setLineWidth(1.2); lg.rectangle("line", rosX, rosY, rosW, rosH, 12, 12); lg.setLineWidth(1)

    if isMobile then
      local cwItem, cGap = 128, 6
      listMaxScroll = max(0, #list * (cwItem + cGap) - (rosW - 16))
      listScroll = max(0, min(listScroll, listMaxScroll))
      if theme.setSafeScissor(rosX + 4, rosY + 4, rosW - 8, rosH - 8) then
        local nf = theme.font("outfit", 8.5, 800)
        for idx, a in ipairs(list) do
          local ex = rosX + 8 + (idx - 1) * (cwItem + cGap) - listScroll
          if ex + cwItem >= rosX + 4 and ex <= rosX + rosW - 4 then
            local prog = progression.getAchievementProgress(a)
            local isSel = (a.id == selectedAchId)
            widgets.registerRect("m_ach_" .. a.id, ex, rosY + 8, cwItem, rosH - 16, function()
              if listDragMoved <= 10 then selectedAchId = a.id end
            end)
            lg.setColor(prog.unlocked and 14/255 or 12/255, prog.unlocked and 32/255 or 18/255, prog.unlocked and 30/255 or 34/255, 0.90)
            lg.rectangle("fill", ex, rosY + 8, cwItem, rosH - 16, 7, 7)
            local bc = isSel and (prog.unlocked and COL_GREEN or COL_LAV) or (prog.unlocked and { 46/255, 204/255, 113/255, 0.45 } or { 1, 1, 1, 0.14 })
            lg.setColor(bc[1], bc[2], bc[3], bc[4] or 1); lg.rectangle("line", ex, rosY + 8, cwItem, rosH - 16, 7, 7)
            lg.setFont(nf); lg.setColor(prog.unlocked and COL_GOLD or COL_SLATE)
            lg.printf(i18n.t("achievements." .. a.id .. ".title"), ex + 4, rosY + 22, cwItem - 8, "center")
          end
        end
        theme.setSafeScissor()
      end
    else
      local phF = theme.font("cinzel", 10.0, 800)
      lg.setFont(phF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 1)
      lg.print(i18n.t("contentUI.gloryRoster"):upper(), rosX + pPadX, rosY + pPadY + (pHdrH - phF:getHeight()) * 0.5 - 2)
      local fTxt = tabLabel(activeTab):upper()
      local bf = theme.font("outfit", 8.8, 800)
      local bw = bf:getWidth(fTxt) + 14
      lg.setColor(0, 245/255, 212/255, 0.14); lg.rectangle("fill", rosX + rosW - pPadX - bw, rosY + pPadY + 1, bw, 18, 4, 4)
      lg.setColor(0, 245/255, 212/255, 0.36); lg.rectangle("line", rosX + rosW - pPadX - bw, rosY + pPadY + 1, bw, 18, 4, 4)
      lg.setFont(bf); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
      lg.printf(fTxt, rosX + rosW - pPadX - bw, rosY + pPadY + 1 + (18 - bf:getHeight()) * 0.5, bw, "center")
      lg.setColor(162/255, 155/255, 254/255, 0.20); lg.setLineWidth(1.5)
      lg.line(rosX + pPadX, rosY + pPadY + pHdrH, rosX + rosW - pPadX, rosY + pPadY + pHdrH); lg.setLineWidth(1)

      local lx, ly = rosX + pPadX, rosY + pPadY + pHdrH + 6
      local lw, lh = rosW - pPadX * 2, rosH - pPadY * 2 - pHdrH - 6
      local rowH, gap = 58, 5
      local totalH = #list * (rowH + gap) - gap
      listMaxScroll = max(0, totalH - lh)
      listScroll = max(0, min(listMaxScroll, listScroll))

      if theme.setSafeScissor(lx - 1, ly, lw + 2, lh) then
        local cardW = lw - 7
        local nameF = theme.font("cinzel", 10.2, 800)
        local pillF = theme.font("outfit", 7.2, 800)
        local rewF  = theme.font("outfit", 7.8, 800)
        for idx, a in ipairs(list) do
          local ry = ly + (idx - 1) * (rowH + gap) - listScroll
          if ry + rowH >= ly - 2 and ry <= ly + lh + 2 then
            local prog = progression.getAchievementProgress(a)
            local isSel = (a.id == selectedAchId)
            local cCol = CAT_COLORS[a.category] or COL_LAV
            local hy1, hy2 = max(ly, ry), min(ly + lh, ry + rowH)
            local hit = (hy2 > hy1) and widgets.registerRect("ach_row_" .. a.id, lx, hy1, cardW, hy2 - hy1, function()
              if listDragMoved <= 10 then selectedAchId = a.id end
            end) or { hovered = false }

            if prog.unlocked then
              cw.fillLinearRoundRect(lx, ry, cardW, rowH, 7, isSel and cw.GRAD_CARD_ACH_DONE_ACT or cw.GRAD_CARD_ACH_DONE)
              lg.setColor(COL_GREEN[1], COL_GREEN[2], COL_GREEN[3], isSel and 1 or 0.42)
            elseif isSel then
              cw.fillLinearRoundRect(lx, ry, cardW, rowH, 7, cw.GRAD_CARD_ACH_ACT)
              lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 1)
            else
              lg.setColor(hit.hovered and 18/255 or 12/255, hit.hovered and 28/255 or 18/255, hit.hovered and 54/255 or 34/255, 0.72)
              lg.rectangle("fill", lx, ry, cardW, rowH, 7, 7)
              lg.setColor(hit.hovered and COL_LAV[1] or 1, hit.hovered and COL_LAV[2] or 1, hit.hovered and COL_LAV[3] or 1, hit.hovered and 0.44 or 0.09)
            end
            lg.setLineWidth(isSel and 1.3 or 1.0)
            lg.rectangle("line", lx, ry, cardW, rowH, 7, 7)
            if isSel then
              local eCol = prog.unlocked and COL_GREEN or COL_LAV
              lg.setColor(eCol[1], eCol[2], eCol[3], 1)
              lg.rectangle("fill", lx, ry + 2, 3.2, rowH - 4, 1.5, 1.5)
            end
            lg.setLineWidth(1)

            -- Avatar socket 34x34
            local ax, ay = lx + 9, ry + (rowH - 34) * 0.5
            lg.setColor(prog.unlocked and 46/255 or 4/255, prog.unlocked and 204/255 or 6/255, prog.unlocked and 113/255 or 14/255, prog.unlocked and 0.16 or 0.85)
            lg.rectangle("fill", ax, ay, 34, 34, 6, 6)
            lg.setColor(prog.unlocked and COL_GREEN[1] or COL_LAV[1], prog.unlocked and COL_GREEN[2] or COL_LAV[2], prog.unlocked and COL_GREEN[3] or COL_LAV[3], prog.unlocked and 0.96 or 0.36)
            lg.setLineWidth(1.4); lg.rectangle("line", ax, ay, 34, 34, 6, 6); lg.setLineWidth(1)
            cw.drawIcon(a.icon or "trophy", ax + 17, ay + 17, 15, prog.unlocked and COL_GOLD or COL_LAV, 1)

            local ix2 = ax + 42
            local rightEdge = lx + cardW - 9
            -- Category pill top-right
            local cTxt = catShort(a.category):upper()
            local cpW = pillF:getWidth(cTxt) + 10
            lg.setColor(cCol[1], cCol[2], cCol[3], 0.16); lg.rectangle("fill", rightEdge - cpW, ry + 6, cpW, 13, 3, 3)
            lg.setColor(cCol[1], cCol[2], cCol[3], 0.42); lg.rectangle("line", rightEdge - cpW, ry + 6, cpW, 13, 3, 3)
            lg.setFont(pillF); lg.setColor(cCol[1], cCol[2], cCol[3], 1)
            lg.printf(cTxt, rightEdge - cpW, ry + 6 + (13 - pillF:getHeight()) * 0.5, cpW, "center")

            -- Title
            lg.setFont(nameF); lg.setColor(prog.unlocked and COL_GOLD or { 241/255, 245/255, 249/255 })
            lg.print(i18n.t("achievements." .. a.id .. ".title"):upper(), ix2, ry + 7)

            -- Progress rail (4px)
            local rW = rightEdge - ix2
            local railY = ry + 26
            lg.setColor(6/255, 8/255, 14/255, 0.92); lg.rectangle("fill", ix2, railY, rW, 4.5, 2, 2)
            if prog.ratio > 0.005 then
              cw.fillLinearRoundRect(ix2, railY, max(4, rW * prog.ratio), 4.5, 2, prog.unlocked and cw.GRAD_ACH_PROG_DONE or cw.GRAD_ACH_PROG_PEND)
            end
            lg.setColor(1, 1, 1, 0.08); lg.rectangle("line", ix2, railY, rW, 4.5, 2, 2)

            -- Reward pill bottom-left
            local rwY = ry + 36
            if a.heroKey then
              local hNm = firstPart(i18n.t("achievements." .. a.id .. ".heroTitle"))
              local rW2 = 10 + 11 + rewF:getWidth(hNm) + 6
              lg.setColor(162/255, 155/255, 254/255, 0.14); lg.rectangle("fill", ix2, rwY, rW2, 15, 3, 3)
              lg.setColor(162/255, 155/255, 254/255, 0.42); lg.rectangle("line", ix2, rwY, rW2, 15, 3, 3)
              cw.drawIcon("keystone", ix2 + 8, rwY + 7.5, 9, COL_LAV, 1)
              lg.setFont(rewF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 1)
              lg.print(hNm, ix2 + 16, rwY + (15 - rewF:getHeight()) * 0.5)
            else
              local rTxt = i18n.t("contentUI.soulsReward", { value1 = i18n.formatNumber(a.rewardGold or 0) })
              local rW2 = 10 + 11 + rewF:getWidth(rTxt) + 6
              lg.setColor(241/255, 196/255, 15/255, 0.14); lg.rectangle("fill", ix2, rwY, rW2, 15, 3, 3)
              lg.setColor(241/255, 196/255, 15/255, 0.42); lg.rectangle("line", ix2, rwY, rW2, 15, 3, 3)
              cw.drawIcon("soul_coin", ix2 + 8, rwY + 7.5, 9, COL_GOLD, 1)
              lg.setFont(rewF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
              lg.print(rTxt, ix2 + 16, rwY + (15 - rewF:getHeight()) * 0.5)
            end

            -- Status badge bottom-right
            if prog.unlocked then
              local stTxt = i18n.t("contentUI.completed"):upper()
              local stW = 10 + 10 + rewF:getWidth(stTxt) + 6
              local stX = rightEdge - stW
              lg.setColor(46/255, 204/255, 113/255, 0.18); lg.rectangle("fill", stX, rwY, stW, 15, 3, 3)
              lg.setColor(COL_GREEN[1], COL_GREEN[2], COL_GREEN[3], 1); lg.rectangle("line", stX, rwY, stW, 15, 3, 3)
              cw.drawIcon("check", stX + 8, rwY + 7.5, 8.5, COL_GREEN, 1)
              lg.setFont(rewF); lg.setColor(COL_GREEN[1], COL_GREEN[2], COL_GREEN[3], 1)
              lg.print(stTxt, stX + 15, rwY + (15 - rewF:getHeight()) * 0.5)
            else
              local pTxt = tostring(floor(prog.ratio * 100 + 0.5)) .. "%"
              lg.setFont(rewF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
              lg.printf(pTxt, rightEdge - 48, rwY + (15 - rewF:getHeight()) * 0.5, 48, "right")
            end
          end
        end

        if listMaxScroll > 0 then
          local sbH = max(28, (lh - 4) * (lh / totalH))
          local sbY = ly + 2 + (listScroll / listMaxScroll) * (lh - 4 - sbH)
          lg.setColor(162/255, 155/255, 254/255, 0.36)
          lg.rectangle("fill", lx + lw - 3, sbY, 3.5, sbH, 1.5, 1.5)
        end
        theme.setSafeScissor()
      end
    end

    -- PILAR 2: ALTAR DE CONSAGRAÇÃO (DOSSIER)
    if selAch then
      local prog = progression.getAchievementProgress(selAch)
      local tc = M.getTierColor(selAch.tierId)
      local tLbl = tierLabel(selAch.tierId)
      local cCol = CAT_COLORS[selAch.category] or COL_LAV

      cw.fillGradRoundRect(dosX, dosY, dosW, dosH, 12, cw.GRAD_PILLAR_ACH, dosX + dosW * 0.5, dosY + dosH * 0.15, 0, dosX + dosW * 0.5, dosY + dosH * 0.15, max(dosW, dosH) * 0.78)
      lg.setColor(162/255, 155/255, 254/255, 0.25); lg.setLineWidth(1.2); lg.rectangle("line", dosX, dosY, dosW, dosH, 12, 12); lg.setLineWidth(1)

      local phF = theme.font("cinzel", isMobile and 8.0 or 10.0, 800)
      lg.setFont(phF); lg.setColor(COL_LAV[1], COL_LAV[2], COL_LAV[3], 1)
      lg.print(i18n.t("contentUI.consecrationAltar"):upper(), dosX + pPadX, dosY + pPadY + (pHdrH - phF:getHeight()) * 0.5 - 2)
      local af = theme.font("cinzel", isMobile and 7.2 or 8.5, 800)
      local awW = af:getWidth(tLbl) + 16
      local awH = isMobile and 15 or 18
      cw.drawChamferPanel(dosX + dosW - pPadX - awW, dosY + pPadY + (pHdrH - awH) * 0.5 - 2, awW, awH, 4, { tc[1], tc[2], tc[3], 0.16 }, { tc[1], tc[2], tc[3], 0.52 }, 1, nil)
      lg.setFont(af); lg.setColor(tc[1], tc[2], tc[3], 1)
      lg.printf(tLbl, dosX + dosW - pPadX - awW, dosY + pPadY + (pHdrH - awH) * 0.5 - 2 + (awH - af:getHeight()) * 0.5, awW, "center")
      lg.setColor(162/255, 155/255, 254/255, 0.20); lg.setLineWidth(1.5)
      lg.line(dosX + pPadX, dosY + pPadY + pHdrH, dosX + dosW - pPadX, dosY + pPadY + pHdrH); lg.setLineWidth(1)

      local dx = dosX + pPadX
      local y = dosY + pPadY + pHdrH + (isMobile and 5 or 7)
      local dw = dosW - pPadX * 2

      -- 1. Preview Viewport with glowing sigil
      local pvH = isMobile and 104 or 132
      cw.fillGradRoundRect(dx, y, dw, pvH, 10, cw.GRAD_PREVIEW_ACH, dx + dw * 0.5, y + pvH * 0.65, 0, dx + dw * 0.5, y + pvH * 0.65, max(dw, pvH) * 0.68)
      local ambCol = prog.unlocked and COL_GREEN or COL_LAV
      local cx, cy = dx + dw * 0.5, y + pvH * 0.5
      lg.setColor(ambCol[1], ambCol[2], ambCol[3], 0.11 + 0.05 * sin(tm * 1.8))
      lg.circle("fill", cx, cy, 58, 32)
      local sigCol = prog.unlocked and COL_GOLD or COL_LAV
      local sigR = isMobile and 30 or 38
      lg.setColor(sigCol[1], sigCol[2], sigCol[3], 0.22); lg.circle("fill", cx, cy, sigR + 9, 32)
      lg.setColor(8/255, 10/255, 20/255, 0.88); lg.circle("fill", cx, cy, sigR, 32)
      lg.setColor(sigCol[1], sigCol[2], sigCol[3], 0.96); lg.setLineWidth(2.0); lg.circle("line", cx, cy, sigR, 32); lg.setLineWidth(1)
      cw.drawIcon(selAch.icon or "trophy", cx, cy, isMobile and 28 or 34, sigCol, 1)

      -- Category pill top-left & Status pill top-right
      local cfP = theme.font("cinzel", 7.6, 800)
      local catTxt = catFull(selAch.category):upper()
      local cpW = cfP:getWidth(catTxt) + 14
      cw.drawChamferPanel(dx + 8, y + 7, cpW, 18, 4, { cCol[1], cCol[2], cCol[3], 0.14 }, { cCol[1], cCol[2], cCol[3], 0.45 }, 1, nil)
      lg.setFont(cfP); lg.setColor(cCol[1], cCol[2], cCol[3], 1)
      lg.printf(catTxt, dx + 8, y + 7 + (18 - cfP:getHeight()) * 0.5, cpW, "center")

      local spTxt = prog.unlocked and i18n.t("contentUI.gloriousCompletion") or i18n.t("contentUI.inProgress")
      local spCol = prog.unlocked and COL_GREEN or COL_GOLD
      local spF = theme.font("outfit", 8.0, 800)
      local spW = 10 + 12 + spF:getWidth(spTxt) + 8
      local spX = dx + dw - spW - 8
      cw.drawChamferPanel(spX, y + 7, spW, 18, 4, prog.unlocked and { 6/255, 18/255, 12/255, 0.92 } or { 18/255, 16/255, 6/255, 0.92 }, { spCol[1], spCol[2], spCol[3], 0.55 }, 1, nil)
      cw.drawIcon(prog.unlocked and "check" or "timer", spX + 10, y + 16, 9.5, spCol, 1)
      lg.setFont(spF); lg.setColor(spCol[1], spCol[2], spCol[3], 1)
      lg.print(spTxt, spX + 19, y + 7 + (18 - spF:getHeight()) * 0.5)

      lg.setColor(162/255, 155/255, 254/255, 0.30); lg.setLineWidth(1.2); lg.rectangle("line", dx, y, dw, pvH, 10, 10); lg.setLineWidth(1)
      y = y + pvH + 9

      -- 2. Title + Tier Badge + Description
      local nmF = theme.font("deco", isMobile and 15 or 19, 900)
      local tCol = prog.unlocked and COL_GOLD or { 241/255, 245/255, 249/255 }
      local aName = i18n.t("achievements." .. selAch.id .. ".title"):upper()
      lg.setFont(nmF)
      lg.setColor(0, 0, 0, 0.85); lg.print(aName, dx + 2, y + 2)
      lg.setColor(tCol[1], tCol[2], tCol[3], 0.32); lg.print(aName, dx + 0.8, y + 0.8)
      lg.setColor(tCol[1], tCol[2], tCol[3], 1); lg.print(aName, dx, y)

      local tbW = af:getWidth(tLbl) + 16
      lg.setColor(tc[1], tc[2], tc[3], 0.14); lg.rectangle("fill", dx + dw - tbW, y + 2, tbW, 18, 5, 5)
      lg.setColor(tc[1], tc[2], tc[3], 0.48); lg.rectangle("line", dx + dw - tbW, y + 2, tbW, 18, 5, 5)
      lg.setFont(af); lg.setColor(tc[1], tc[2], tc[3], 1)
      lg.printf(tLbl, dx + dw - tbW, y + 2 + (18 - af:getHeight()) * 0.5, tbW, "center")
      y = y + nmF:getHeight() + 2

      local descStr = i18n.t("achievements." .. selAch.id .. ".description", { target = i18n.formatNumber(prog.target) })
      local dh = theme.drawWrappedText(descStr, dx, y, dw, theme.font("outfit", isMobile and 9.5 or 10.5, 400), COL_SLATE, "left", 2)
      y = y + dh + 8

      -- 3. 4 Biometric Stat Cards
      local bios = {
        { icon = "execute",   icCol = COL_LAV,    lbl = i18n.t("contentUI.requirement"), val = i18n.formatNumber(prog.target), vCol = { 241/255, 245/255, 249/255 } },
        { icon = "timer",     icCol = COL_CYAN,   lbl = i18n.t("contentUI.progress"),    val = prog.unlocked and i18n.t("contentUI.done") or (floor(prog.ratio * 100 + 0.5) .. "%"), vCol = prog.unlocked and COL_GREEN or COL_CYAN },
        { icon = "soul_coin", icCol = COL_GOLD,   lbl = i18n.t("contentUI.reward"),      val = i18n.t("contentUI.soulsReward", { value1 = i18n.formatNumber(selAch.rewardGold or 0) }), vCol = COL_GOLD },
        { icon = "keystone",  icCol = COL_PURPLE, lbl = i18n.t("contentUI.unlock"),      val = selAch.heroKey and firstPart(i18n.t("achievements." .. selAch.id .. ".heroTitle")) or i18n.t("contentUI.glory"), vCol = selAch.heroKey and COL_PURPLE or COL_MUTED },
      }
      local cols = isMobile and 2 or 4
      local bgap = 5
      local bW = (dw - (cols - 1) * bgap) / cols
      local bH = 40
      local blF = theme.font("outfit", 7.5, 800)
      local bvF = theme.font("outfit", isMobile and 9.8 or 10.6, 800)
      for idx, b in ipairs(bios) do
        local ci = (idx - 1) % cols
        local ri = floor((idx - 1) / cols)
        local bx = dx + ci * (bW + bgap)
        local by = y + ri * (bH + 5)
        lg.setColor(12/255, 18/255, 34/255, 0.72); lg.rectangle("fill", bx, by, bW, bH, 6, 6)
        lg.setColor(1, 1, 1, 0.08); lg.rectangle("line", bx, by, bW, bH, 6, 6)
        cw.drawIcon(b.icon, bx + 12, by + 11, 9.5, b.icCol, 1)
        lg.setFont(blF); lg.setColor(140/255, 148/255, 168/255, 1)
        lg.print(b.lbl:upper(), bx + 20, by + 6)
        lg.setFont(bvF); lg.setColor(b.vCol[1], b.vCol[2], b.vCol[3], 1)
        lg.printf(tostring(b.val), bx + 8, by + 20, bW - 14, "left")
      end
      y = y + (isMobile and 90 or 48)

      -- 4. Lore & Tactics Cards
      if not isMobile then
        local function drawInfoCard(boxY, borderCol, iconKind, iconCol, titleStr, statusOk, statusTxt, bodyTxt)
          local bf2 = theme.font("outfit", 10.0, 400)
          local _, lines = bf2:getWrap(bodyTxt, dw - 24)
          local boxH = 26 + max(1, #lines) * bf2:getHeight() + 8
          lg.setColor(14/255, 18/255, 30/255, 0.78); lg.rectangle("fill", dx, boxY, dw, boxH, 7, 7)
          lg.setColor(borderCol[1], borderCol[2], borderCol[3], 0.28); lg.rectangle("line", dx, boxY, dw, boxH, 7, 7)
          cw.drawIcon(iconKind, dx + 16, boxY + 13, 11.5, iconCol, 1)
          local hf = theme.font("cinzel", 8.8, 800)
          lg.setFont(hf); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
          lg.print(titleStr:upper(), dx + 27, boxY + 8)
          local sf = theme.font("outfit", 8.0, 800)
          local tw = sf:getWidth(statusTxt)
          cw.drawIcon(statusOk and (iconKind == "sword" and "sparkle" or "check") or "lock", dx + dw - tw - 18, boxY + 13, 9.0, statusOk and (iconKind == "sword" and COL_CYAN or COL_GREEN) or COL_RUBY_L, 1)
          lg.setFont(sf); lg.setColor(statusOk and COL_CYAN or COL_RUBY_L)
          lg.print(statusTxt, dx + dw - tw - 10, boxY + 8)
          lg.setColor(1, 1, 1, 0.07); lg.line(dx + 10, boxY + 23, dx + dw - 10, boxY + 23)
          lg.setFont(bf2); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
          lg.printf(bodyTxt, dx + 11, boxY + 28, dw - 22, "left")
          return boxH
        end

        local loreTxt = '"' .. i18n.t("achievements." .. selAch.id .. ".lore") .. '"'
        local lh = drawInfoCard(y, COL_GOLD, "scroll", COL_GOLD, i18n.t("contentUI.ancestralLore"), prog.unlocked, prog.unlocked and i18n.t("contentUI.immortalized") or i18n.t("contentUI.onTrial"), loreTxt)
        y = y + lh + 7
        drawInfoCard(y, COL_CYAN, "sword", COL_CYAN, i18n.t("contentUI.combatGuidance"), true, i18n.t("contentUI.recommendation"), i18n.t("achievements." .. selAch.id .. ".tactics"))
      end
    end
  end

  -- 5. Footer Return Button (lavender-indigo-cyan gradient)
  local retW = min(isMobile and stageW or 400, stageW)
  local retX = (viewW - retW) * 0.5
  local retY = viewH - footerH - (isMobile and 6 or 8)
  cw.drawReturnButton("ach_back", retX, retY, retW, footerH, i18n.t("contentUI.return"):upper(), isMobile and nil or "[ESC]", "achievements", tm, function()
    if onCloseCb then onCloseCb() end
  end)
end

function M.wheelmoved(_, dy)
  if dy == 0 then return end
  listScroll = max(0, min(listMaxScroll, listScroll - dy * 48))
end

function M.touchpressed(id, x, y)
  if x >= listBox.x and x <= listBox.x + listBox.w and y >= listBox.y and y <= listBox.y + listBox.h then
    listTouchId = id
    listTouchLastX, listTouchLastY = x, y
    listDragMoved = 0
  end
end

function M.touchmoved(id, x, y)
  if listTouchId ~= id then return end
  local dx = x - listTouchLastX
  local dy = y - listTouchLastY
  listDragMoved = listDragMoved + abs(dx) + abs(dy)
  local delta = isMobileList and dx or dy
  listScroll = max(0, min(listMaxScroll, listScroll - delta))
  listTouchLastX, listTouchLastY = x, y
end

function M.touchreleased(id)
  if listTouchId == id then listTouchId = nil end
end

function M.keypressed(key)
  if key == "escape" then
    if onCloseCb then onCloseCb() end
    return true
  end
  return false
end

return M
