-- Bestiário das Trevas
-- PC / Desktop (viewW >= 720): Neo-Arcane 2.0 Chamfered Redesign (Containment Chamber + 2-Col Tactical Dossier)
-- Mobile (viewW < 720): Legacy layout preserved untouched for a dedicated future pass.

local lg = love.graphics
local theme = require("src.ui.theme")
local vectorIcons = require("src.ui.vectorIcons")
local widgets = require("src.ui.widgets")
local i18n = require("src.core.i18n")
local audio = require("src.core.audio")
local progression = require("src.systems.progression")
local csw = require("src.ui.screens.charSelectWidgets")
local cw = require("src.ui.screens.codexWidgets")
local vg = require("src.render.vg")

local M = {}

local max = math.max
local min = math.min
local abs = math.abs
local floor = math.floor
local ceil = math.ceil
local sqrt = math.sqrt

local CAT_ORDER = { "ALL", "HORDE", "MINIBOSS", "BOSS" }
local SORT_ORDER = { "discovered", "default", "kills", "threat" }

-- Real HTML5 category palette
local CAT_COLORS = {
  BOSS     = { 192/255, 132/255, 252/255 }, -- #c084fc
  MINIBOSS = { 255/255, 209/255, 102/255 }, -- #ffd166
  HORDE    = { 46/255,  204/255, 113/255 }, -- #2ecc71
  UNKNOWN  = { 255/255, 118/255, 117/255 }, -- #ff7675
}

-- Category stat normalization ceilings (derived from assets/data/bestiary.json)
local CATEGORY_STAT_MAX = {
  HORDE    = { hp = 850,    dmg = 56,  spd = 3.25 },
  MINIBOSS = { hp = 3080,   dmg = 62,  spd = 3.25 },
  BOSS     = { hp = 309400, dmg = 365, spd = 3.25 },
}

local COL_CYAN   = { 0/255,   245/255, 212/255 }
local COL_GOLD   = { 255/255, 209/255, 102/255 }
local COL_PURPLE = { 192/255, 132/255, 252/255 }
local COL_LAV    = { 162/255, 155/255, 254/255 }
local COL_RUBY   = { 255/255, 118/255, 117/255 }
local COL_GREEN  = { 46/255,  204/255, 113/255 }
local COL_MUTED  = { 148/255, 163/255, 184/255 }
local COL_DIM    = { 100/255, 116/255, 139/255 }
local COL_SLATE  = { 203/255, 213/255, 225/255 }
local COL_QUOTE  = { 216/255, 180/255, 254/255 }

local activeCategory = "ALL" -- "ALL" | "HORDE" | "MINIBOSS" | "BOSS"
local sortMode = "discovered" -- "discovered" | "default" | "kills" | "threat"
local hideUnknown = false
local selectedId = "ZOMBIE"
local previewFacing = 1
local previewZoom = 1.0
local listScroll, listMaxScroll = 0, 0
local dossierScroll, dossierMaxScroll = 0, 0
local scrollToSelected = false
local clock = 0
local deterministicTime = nil
local lastMouseX, lastMouseY = 0, 0
local listBox = { x = 0, y = 0, w = 200, h = 200 }
local dossierBox = { x = 0, y = 0, w = 200, h = 200 }
local stageBox = { x = 0, y = 0, w = 0, h = 0 }
local pointerId = nil
local pointerMode = nil -- "list" | "dossier" | "stage_pending" | "stage_swipe" | "stage_scroll"
local pointerStartX, pointerStartY = 0, 0
local pointerLastX, pointerLastY = 0, 0
local pointerDragMoved = 0
local stageSwipeDx = 0
local isMobileList = false
local onCloseCb = nil

local GRAD_BOTTOM_FADE
do
  local c = vg.compileStops({
    { 0.00, { 6/255, 10/255, 22/255, 0.00 } },
    { 0.65, { 6/255, 10/255, 22/255, 0.68 } },
    { 1.00, { 6/255, 10/255, 22/255, 0.94 } },
  })
  GRAD_BOTTOM_FADE = {
    type = 1, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = c.stopCount, stops = c.stops, colors = c.colors, stopsId = c.stopsId,
  }
end

local function curClock()
  return deterministicTime ~= nil and deterministicTime or clock
end

function M.getCategoryPalette()
  return CAT_COLORS
end

function M.setDeterministicTime(t)
  deterministicTime = t
  if t ~= nil then clock = t end
end

function M.setOnClose(cb)
  onCloseCb = cb
end

local function closeBestiary()
  cw.releaseBestiaryHdCache()
  if onCloseCb then onCloseCb() end
end

local function resetPreviewTransforms()
  previewFacing = 1
  previewZoom = 1.0
  dossierScroll = 0
end

local function filteredEntries(preserveCatalogOrder)
  local all = progression.getBestiaryEntries()
  local byCat = {}
  for idx, e in ipairs(all) do
    if activeCategory == "ALL" or e.category == activeCategory then
      byCat[#byCat + 1] = { entry = e, origIdx = idx }
    end
  end

  if preserveCatalogOrder then
    local out = {}
    for i = 1, #byCat do out[i] = byCat[i].entry end
    return out
  end

  -- Apply "Hide ???" filter, falling back gracefully if 0 discovered in current category
  local working = byCat
  if hideUnknown then
    local onlyDisc = {}
    for i = 1, #byCat do
      if progression.isCreatureDiscovered(byCat[i].entry.id) then
        onlyDisc[#onlyDisc + 1] = byCat[i]
      end
    end
    if #onlyDisc > 0 then
      working = onlyDisc
    end
  end

  -- Apply sort order without mutating progression table
  if sortMode == "discovered" then
    table.sort(working, function(a, b)
      local da = progression.isCreatureDiscovered(a.entry.id)
      local db = progression.isCreatureDiscovered(b.entry.id)
      if da ~= db then return da end
      local ka = progression.getCreatureKills(a.entry.id)
      local kb = progression.getCreatureKills(b.entry.id)
      if ka ~= kb then return ka > kb end
      return a.origIdx < b.origIdx
    end)
  elseif sortMode == "kills" then
    table.sort(working, function(a, b)
      local ka = progression.getCreatureKills(a.entry.id)
      local kb = progression.getCreatureKills(b.entry.id)
      if ka ~= kb then return ka > kb end
      local da = progression.isCreatureDiscovered(a.entry.id)
      local db = progression.isCreatureDiscovered(b.entry.id)
      if da ~= db then return da end
      return a.origIdx < b.origIdx
    end)
  elseif sortMode == "threat" then
    table.sort(working, function(a, b)
      local ta = a.entry.threat or 1
      local tb = b.entry.threat or 1
      if ta ~= tb then return ta > tb end
      local da = progression.isCreatureDiscovered(a.entry.id)
      local db = progression.isCreatureDiscovered(b.entry.id)
      if da ~= db then return da end
      return a.origIdx < b.origIdx
    end)
  end

  local out = {}
  for i = 1, #working do out[i] = working[i].entry end
  return out
end

function M.open(defaultId)
  progression.markAllBestiarySeen()
  listScroll = 0
  hideUnknown = false
  sortMode = "discovered"
  resetPreviewTransforms()
  if defaultId then
    selectedId = defaultId
    scrollToSelected = true
  else
    local list = filteredEntries(false)
    if list[1] then selectedId = list[1].id end
    scrollToSelected = true
  end
end

function M.selectCreature(id)
  if selectedId ~= id then
    selectedId = id
    resetPreviewTransforms()
  end
  scrollToSelected = true
end

function M.setCategory(cat)
  activeCategory = cat or "ALL"
  listScroll = 0
  dossierScroll = 0
  scrollToSelected = true
end

function M.setPreviewFacing(f)
  previewFacing = (f == -1) and -1 or 1
end

function M.update(dt)
  if deterministicTime == nil then
    clock = clock + dt
  end
end

local function catColor(cat)
  return CAT_COLORS[cat] or CAT_COLORS.HORDE
end

local function catIcon(cat)
  if cat == "BOSS" then return "boss_crown"
  elseif cat == "MINIBOSS" then return "bolt"
  else return "skull" end
end

local function catBadgeText(cat)
  if cat == "BOSS" then return i18n.t("contentUI.boss")
  elseif cat == "MINIBOSS" then return i18n.t("contentUI.miniboss")
  else return i18n.t("contentUI.horde") end
end

local function catFullBadgeText(cat, discovered)
  if not discovered then return i18n.t("contentUI.unknown") end
  if cat == "BOSS" then return i18n.t("contentUI.supremeBoss")
  elseif cat == "MINIBOSS" then return i18n.t("contentUI.miniboss")
  else return i18n.t("contentUI.hordeSwarm") end
end

local function collectQuotes(id)
  local out = {}
  for i = 0, 5 do
    local key = "creatures." .. id .. ".quotes." .. tostring(i)
    local val = i18n.t(key)
    if val and val ~= "" and val ~= key then
      out[#out + 1] = val
    else
      break
    end
  end
  return out
end

-- Strips literal *asterisks* from localized arena quotes and wraps in clean typographic quotes
local function cleanQuote(str)
  local s = tostring(str or "")
  s = s:gsub("^%s*%*+", ""):gsub("%*+%s*$", "")
  s = s:gsub("^%s+", ""):gsub("%s+$", "")
  s = s:gsub("^“", ""):gsub("”$", "")
  s = s:gsub('^"', ""):gsub('"$', "")
  return "“" .. s .. "”"
end

local function entryHexColor(entry, discovered)
  if not discovered then return COL_RUBY end
  if entry.color then
    local r, g, b = theme.hexToRgb(entry.color, 1)
    return { r, g, b }
  end
  return catColor(entry.category)
end

local function formatSpeed(entry)
  local lbl = i18n.t("creatures." .. entry.id .. ".speedLabel")
  if entry.speedValue ~= nil then
    local vStr = i18n.formatNumber(entry.speedValue)
    return i18n.t("content.speed", { label = lbl, value = vStr })
  end
  return lbl
end

local function sortLabel(mode)
  local key = "contentUI.sortDiscovered"
  if mode == "default" then key = "contentUI.sortDefault"
  elseif mode == "kills" then key = "contentUI.sortKills"
  elseif mode == "threat" then key = "contentUI.sortThreat" end
  local tr = i18n.t(key)
  if tr == key then
    if mode == "default" then return "PADRÃO"
    elseif mode == "kills" then return "ABATES"
    elseif mode == "threat" then return "AMEAÇA"
    else return "DESCOBERTOS" end
  end
  return theme.utf8Upper(tr)
end

local function cycleSortMode()
  local idx = 1
  for i, m in ipairs(SORT_ORDER) do
    if m == sortMode then idx = i; break end
  end
  sortMode = SORT_ORDER[(idx % #SORT_ORDER) + 1]
  listScroll = 0
  scrollToSelected = true
  audio.play("click", 0.55, { noJitter = true })
end

local function stepCategory(delta)
  local idx = 1
  for i, c in ipairs(CAT_ORDER) do
    if c == activeCategory then idx = i; break end
  end
  idx = ((idx - 1 + delta) % #CAT_ORDER) + 1
  activeCategory = CAT_ORDER[idx]
  listScroll = 0
  dossierScroll = 0
  scrollToSelected = true
  audio.play("click", 0.55, { noJitter = true })
end

local function stepSpecimen(delta)
  local list = filteredEntries(false)
  if #list == 0 then return end
  local idx = 1
  for i, e in ipairs(list) do
    if e.id == selectedId then idx = i; break end
  end
  idx = ((idx - 1 + delta) % #list) + 1
  selectedId = list[idx].id
  resetPreviewTransforms()
  scrollToSelected = true
  audio.play("click", 0.45, { noJitter = true })
end

local function inRect(r, x, y)
  return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

local function printAutoFit(font, text, x, y, maxW, col, align)
  lg.setFont(font)
  lg.setColor(col[1], col[2], col[3], col[4] or 1)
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

-- ============================================================================
-- PC / DESKTOP 2.0 (Chamfered Neo-Arcane Widescreen Layout)
-- ============================================================================

local function drawDesktopLayout(viewW, viewH)
  local tm = curClock()
  local S = max(0.84, min(1.30, min(viewW / 1440, viewH / 840)))
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(9, v * S) end

  -- 1. Cached cosmic backdrop
  cw.drawCodexBackdrop(viewW, viewH, "bestiary")

  local allEntries = progression.getBestiaryEntries()
  local totalCount = #allEntries
  local discCount = progression.getDiscoveredBestiaryCount()
  local totalKills = progression.getTotalBestiaryKills()
  local pct = floor((discCount / max(1, totalCount)) * 100 + 0.5)
  local hordeN, miniN, bossN = 0, 0, 0
  for _, e in ipairs(allEntries) do
    if e.category == "HORDE" then hordeN = hordeN + 1
    elseif e.category == "MINIBOSS" then miniN = miniN + 1
    elseif e.category == "BOSS" then bossN = bossN + 1 end
  end

  -- 2. Unified Chamfered Top Bar
  local hdrH = sc(56)
  local hdrY = sc(10)
  local barBottom = hdrY + hdrH
  local padX = sc(20)

  lg.setColor(6/255, 10/255, 22/255, 0.88)
  lg.rectangle("fill", 0, 0, viewW, barBottom)
  lg.setColor(0, 245/255, 212/255, 0.22)
  lg.setLineWidth(1.2)
  lg.line(0, barBottom, viewW, barBottom)
  csw.drawFadeRule(padX, barBottom, min(sc(420), viewW * 0.36), COL_CYAN, "right_to_left", 0.92)
  lg.setLineWidth(1)

  -- Left cluster: Chamfered Back Button + Divider + Title
  local bh = sc(36)
  local by = hdrY + floor((hdrH - bh) * 0.5)
  local bCut = sc(6)
  local altarLbl = theme.utf8Upper(i18n.t("contentUI.altarShort"))
  if altarLbl == "CONTENTUI.ALTARSHORT" then altarLbl = "ALTAR" end
  local backF = theme.font("cinzel", fs(10.0), 800)
  local escF = theme.font("outfit", fs(7.6), 800)
  local escW = escF:getWidth("ESC") + sc(8)
  local backW = sc(12) + sc(12) + sc(5) + backF:getWidth(altarLbl) + sc(8) + escW + sc(10)
  local backHit = widgets.registerRect("best_back", padX, by, backW, bh, function()
    closeBestiary()
  end)
  lg.setColor(backHit.hovered and 18/255 or 10/255, backHit.hovered and 36/255 or 18/255, backHit.hovered and 52/255 or 34/255, 0.94)
  theme.drawChamferRect("fill", padX, by, backW, bh, bCut)
  lg.setColor(backHit.hovered and COL_CYAN[1] or 180/255, backHit.hovered and COL_CYAN[2] or 204/255, backHit.hovered and COL_CYAN[3] or 224/255, backHit.hovered and 0.96 or 0.32)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", padX, by, backW, bh, bCut)
  local bCol = backHit.hovered and { 1, 1, 1 } or COL_SLATE
  vectorIcons.drawNavIcon("chevron_left", padX + sc(15), by + bh * 0.5, sc(12), bCol, 1)
  lg.setFont(backF); lg.setColor(bCol[1], bCol[2], bCol[3], 1)
  lg.print(altarLbl, padX + sc(26), by + (bh - backF:getHeight()) * 0.5)
  local escX = padX + backW - escW - sc(8)
  local escH = sc(16)
  local escY = by + floor((bh - escH) * 0.5)
  lg.setColor(0, 0, 0, 0.48)
  theme.drawChamferRect("fill", escX, escY, escW, escH, sc(3))
  lg.setColor(1, 1, 1, 0.18)
  theme.drawChamferRect("line", escX, escY, escW, escH, sc(3))
  lg.setFont(escF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.95)
  lg.printf("ESC", escX, escY + (escH - escF:getHeight()) * 0.5, escW, "center")

  local divX = padX + backW + sc(14)
  lg.setColor(1, 1, 1, 0.12)
  lg.line(divX, by + sc(6), divX, by + bh - sc(6))

  local titleX = divX + sc(14)
  local eyF = theme.font("cinzel", fs(7.6), 800)
  local titleF = theme.font("deco", fs(16.8), 900)
  local eyTxt = theme.utf8Upper(i18n.t("contentUI.bestiaryEyebrow"):match("^[^•]+") or "CÓDICE ANCESTRAL"):gsub("%s+$", "")
  local titleTxt = theme.utf8Upper(i18n.t("contentUI.darkBestiary"))
  local tBlockH = eyF:getHeight() + sc(1) + titleF:getHeight()
  local tTopY = hdrY + floor((hdrH - tBlockH) * 0.5)
  lg.setFont(eyF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.90)
  lg.print(eyTxt, titleX, tTopY)
  theme.drawShadowedText(titleTxt, titleX, tTopY + eyF:getHeight() + sc(1), nil, titleF, { 1, 1, 1, 1 }, "left", {
    tracking = 1.0 * S,
    dropShadow = { dx = 1, dy = 2, alpha = 0.85 },
    glow = { color = COL_CYAN, radius = 2.0, alpha = 0.24, passes = 4 },
  })
  local leftClusterEnd = titleX + theme.measureTrackedText(titleTxt, titleF, 1.0 * S)

  -- Right cluster: Passive Cataloging Progress & Kills (NO button borders!)
  local rx = viewW - padX
  local killNumStr = i18n.formatNumber(totalKills)
  local knF = theme.font("cinzel", fs(13.2), 900)
  local klF = theme.font("outfit", fs(7.4), 800)
  local killsW = max(knF:getWidth(killNumStr), klF:getWidth("ABATES"))
  local ksIconSz = sc(12)
  local killsBlockW = ksIconSz + sc(5) + killsW
  local kLeft = rx - killsBlockW
  cw.drawIcon("star5", kLeft + ksIconSz * 0.5, hdrY + hdrH * 0.5, ksIconSz, COL_GOLD, 1)
  lg.setFont(knF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
  lg.print(killNumStr, kLeft + ksIconSz + sc(5), hdrY + hdrH * 0.5 - knF:getHeight() * 0.65)
  lg.setFont(klF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.92)
  lg.print("ABATES", kLeft + ksIconSz + sc(5), hdrY + hdrH * 0.5 + sc(4))

  local rDivX = kLeft - sc(14)
  lg.setColor(1, 1, 1, 0.12)
  lg.line(rDivX, by + sc(6), rDivX, by + bh - sc(6))

  local catValStr = discCount .. "/" .. totalCount
  local cvF = theme.font("cinzel", fs(11.6), 900)
  local cpStr = pct .. "%"
  local cpF = theme.font("mono", fs(8.6), 700)
  local barMiniW = sc(78)
  local progBlockW = max(barMiniW + sc(6) + cpF:getWidth(cpStr), cvF:getWidth(catValStr) + sc(6) + klF:getWidth(theme.utf8Upper(i18n.t("contentUI.catalogued"))))
  local pLeft = rDivX - sc(14) - progBlockW
  lg.setFont(cvF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
  lg.print(catValStr, pLeft, hdrY + sc(10))
  lg.setFont(klF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.92)
  lg.print(theme.utf8Upper(i18n.t("contentUI.catalogued")), pLeft + cvF:getWidth(catValStr) + sc(6), hdrY + sc(13))
  csw.drawLaserBar(pLeft, hdrY + sc(32), barMiniW, sc(6), discCount / max(1, totalCount), { 0, 148/255, 198/255 }, COL_CYAN)
  lg.setFont(cpF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.96)
  lg.print(cpStr, pLeft + barMiniW + sc(6), hdrY + sc(29))
  local rightClusterStart = pLeft

  -- Center cluster: Segmented Chamfered Category Tabs (guaranteed zero overlap with left/right!)
  local tabDefs = {
    { id = "ALL",      lbl = theme.utf8Upper(i18n.t("contentUI.allCreatures",  { value1 = totalCount })), col = COL_CYAN },
    { id = "HORDE",    lbl = theme.utf8Upper(i18n.t("contentUI.hordes",        { value1 = hordeN })),     col = COL_GREEN },
    { id = "MINIBOSS", lbl = theme.utf8Upper(i18n.t("contentUI.minibosses",    { value1 = miniN })),      col = COL_GOLD },
    { id = "BOSS",     lbl = theme.utf8Upper(i18n.t("contentUI.supremeBosses", { value1 = bossN })),      col = COL_PURPLE },
  }
  local availTabsW = max(sc(260), (rightClusterStart - sc(16)) - (leftClusterEnd + sc(16)))
  local tabF = theme.font("cinzel", fs(9.2), 800)
  local tabPad, tGap = sc(4), sc(4)
  local tabSide = sc(12)
  local tws, tabsInnerW = {}, 0
  for i, td in ipairs(tabDefs) do
    local w = tabSide * 2 + sc(10) + tabF:getWidth(td.lbl)
    tws[i] = w
    tabsInnerW = tabsInnerW + w + (i < 4 and tGap or 0)
  end
  if tabsInnerW + tabPad * 2 > availTabsW then
    -- Shorten boss label first if narrow (720p), then scale paddings cleanly
    tabDefs[4].lbl = "CHEFES (" .. tostring(bossN) .. ")"
    tabsInnerW = 0
    for i, td in ipairs(tabDefs) do
      local w = sc(18) + sc(9) + tabF:getWidth(td.lbl)
      tws[i] = w
      tabsInnerW = tabsInnerW + w + (i < 4 and tGap or 0)
    end
  end
  if tabsInnerW + tabPad * 2 > availTabsW then
    local shrink = (availTabsW - tabPad * 2 - tGap * 3) / max(1, tabsInnerW - tGap * 3)
    tabsInnerW = 0
    for i = 1, 4 do
      tws[i] = floor(tws[i] * shrink)
      tabsInnerW = tabsInnerW + tws[i] + (i < 4 and tGap or 0)
    end
  end
  local tabBarW = tabsInnerW + tabPad * 2
  local tabBarH = sc(36)
  local tabBarX = floor(leftClusterEnd + sc(16) + (availTabsW - tabBarW) * 0.5)
  local tabBarY = hdrY + floor((hdrH - tabBarH) * 0.5)

  lg.setColor(8/255, 13/255, 26/255, 0.90)
  theme.drawChamferRect("fill", tabBarX, tabBarY, tabBarW, tabBarH, sc(6))
  lg.setColor(1, 1, 1, 0.16)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", tabBarX, tabBarY, tabBarW, tabBarH, sc(6))

  local tx = tabBarX + tabPad
  local tInnerY, tInnerH = tabBarY + tabPad, tabBarH - tabPad * 2
  for i, td in ipairs(tabDefs) do
    local tw = tws[i]
    local isAct = (activeCategory == td.id)
    local hit = widgets.registerRect("best_tab_" .. td.id, tx, tInnerY, tw, tInnerH, function()
      activeCategory = td.id
      listScroll = 0
      dossierScroll = 0
      scrollToSelected = true
      audio.play("click", 0.55, { noJitter = true })
    end)
    if isAct then
      lg.setColor(td.col[1] * 0.22 + 0.03, td.col[2] * 0.22 + 0.04, td.col[3] * 0.22 + 0.07, 0.96)
      theme.drawChamferRect("fill", tx, tInnerY, tw, tInnerH, sc(4))
      lg.setColor(td.col[1], td.col[2], td.col[3], 0.88)
      lg.setLineWidth(1.1)
      theme.drawChamferRect("line", tx, tInnerY, tw, tInnerH, sc(4))
      lg.setColor(td.col[1], td.col[2], td.col[3], 1)
      lg.rectangle("fill", tx + sc(6), tInnerY + tInnerH - 2.5, tw - sc(12), 2.5)
    elseif hit.hovered then
      lg.setColor(1, 1, 1, 0.07)
      theme.drawChamferRect("fill", tx, tInnerY, tw, tInnerH, sc(4))
    end
    local tc = isAct and { 1, 1, 1 } or (hit.hovered and COL_SLATE or COL_MUTED)
    local lblW = tabF:getWidth(td.lbl)
    local dotSpace = sc(9)
    local maxLblW = tw - sc(8) - dotSpace
    local sx_scale = (lblW > maxLblW) and (maxLblW / lblW) or 1
    local drawContentW = dotSpace + lblW * sx_scale
    local sx = tx + (tw - drawContentW) * 0.5
    local cy = tInnerY + tInnerH * 0.5
    lg.setColor(td.col[1], td.col[2], td.col[3], isAct and 1 or 0.55)
    lg.circle("fill", sx + sc(2.5), cy, sc(2.5), 10)
    lg.setFont(tabF); lg.setColor(tc[1], tc[2], tc[3], 1)
    lg.print(td.lbl, sx + dotSpace, cy - tabF:getHeight() * 0.5, 0, sx_scale, 1)
    tx = tx + tw + tGap
  end
  lg.setLineWidth(1)

  -- 3. Main Widescreen Bento Layout (zero dead space on 1080p/720p!)
  local bodyY = barBottom + sc(14)
  local bodyH = viewH - bodyY - sc(16)
  local stageW = viewW - padX * 2
  local colGap = sc(14)
  local rosW = floor(min(sc(408), max(sc(312), stageW * 0.29)))
  local rosX, rosY, rosH = padX, bodyY, bodyH
  local dosX, dosY, dosW, dosH = padX + rosW + colGap, bodyY, stageW - rosW - colGap, bodyH
  listBox.x, listBox.y, listBox.w, listBox.h = rosX, rosY, rosW, rosH
  dossierBox.x, dossierBox.y, dossierBox.w, dossierBox.h = dosX, dosY, dosW, dosH

  local list = filteredEntries(false)
  local curEntry = nil
  for _, e in ipairs(list) do
    if e.id == selectedId then curEntry = e; break end
  end
  if not curEntry and list[1] then
    curEntry = list[1]
    selectedId = curEntry.id
  end

  local pCut = sc(10)
  local pPad = sc(14)

  -- ==========================================================================
  -- LEFT PILLAR: SPECIMEN INDEX (sort + hide ??? + real sprite avatars)
  -- ==========================================================================
  lg.setColor(0, 0, 0, 0.52)
  theme.drawChamferRect("fill", rosX, rosY + 5, rosW, rosH, pCut)
  lg.setColor(9/255, 14/255, 26/255, 0.90)
  theme.drawChamferRect("fill", rosX, rosY, rosW, rosH, pCut)
  lg.setColor(0, 245/255, 212/255, 0.24)
  lg.setLineWidth(1.2)
  theme.drawChamferRect("line", rosX, rosY, rosW, rosH, pCut)
  csw.drawFadeRule(rosX + sc(22), rosY + 1.5, rosW - sc(44), COL_CYAN, "center", 0.92)

  -- Header Row
  local phF = theme.font("cinzel", fs(10.0), 900)
  lg.setFont(phF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
  lg.print(theme.utf8Upper(i18n.t("contentUI.specimenRoster")), rosX + pPad, rosY + sc(11))
  local cntTxt = tostring(#list) .. " " .. (activeCategory == "ALL" and ("/ " .. totalCount) or "ITENS")
  local cf = theme.font("mono", fs(8.6), 700)
  local cwPill = cf:getWidth(cntTxt) + sc(14)
  lg.setColor(0, 245/255, 212/255, 0.12)
  theme.drawChamferRect("fill", rosX + rosW - pPad - cwPill, rosY + sc(9), cwPill, sc(18), sc(4))
  lg.setColor(0, 245/255, 212/255, 0.34)
  theme.drawChamferRect("line", rosX + rosW - pPad - cwPill, rosY + sc(9), cwPill, sc(18), sc(4))
  lg.setFont(cf); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.98)
  lg.printf(cntTxt, rosX + rosW - pPad - cwPill, rosY + sc(9) + (sc(18) - cf:getHeight()) * 0.5, cwPill, "center")

  -- Utility Row: Sort button + Hide Unknown toggle
  local utilY = rosY + sc(34)
  local utilH = sc(24)
  local utilW = rosW - pPad * 2
  local hideLbl = theme.utf8Upper(i18n.t("contentUI.hideUnknown"))
  if hideLbl == "CONTENTUI.HIDEUNKNOWN" then hideLbl = "OCULTAR ???" end
  local uf = theme.font("outfit", fs(8.2), 800)
  local hideW = uf:getWidth(hideLbl) + sc(22)
  local sortW = utilW - hideW - sc(6)

  local sortHit = widgets.registerRect("best_sort", rosX + pPad, utilY, sortW, utilH, function()
    cycleSortMode()
  end)
  lg.setColor(sortHit.hovered and 20/255 or 12/255, sortHit.hovered and 30/255 or 18/255, sortHit.hovered and 52/255 or 34/255, 0.92)
  theme.drawChamferRect("fill", rosX + pPad, utilY, sortW, utilH, sc(4))
  lg.setColor(sortHit.hovered and COL_GOLD[1] or 1, sortHit.hovered and COL_GOLD[2] or 1, sortHit.hovered and COL_GOLD[3] or 1, sortHit.hovered and 0.65 or 0.16)
  theme.drawChamferRect("line", rosX + pPad, utilY, sortW, utilH, sc(4))
  lg.setFont(uf); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.95)
  local sTxt = "ORDEM: " .. sortLabel(sortMode)
  printAutoFit(uf, sTxt, rosX + pPad + sc(8), utilY + (utilH - uf:getHeight()) * 0.5, sortW - sc(16), { COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.96 }, "left")

  local hideX = rosX + pPad + sortW + sc(6)
  local hideHit = widgets.registerRect("best_hide_unk", hideX, utilY, hideW, utilH, function()
    hideUnknown = not hideUnknown
    listScroll = 0
    scrollToSelected = true
    audio.play("click", 0.55, { noJitter = true })
  end)
  if hideUnknown then
    lg.setColor(0, 245/255, 212/255, 0.22)
  else
    lg.setColor(hideHit.hovered and 20/255 or 12/255, hideHit.hovered and 30/255 or 18/255, hideHit.hovered and 52/255 or 34/255, 0.92)
  end
  theme.drawChamferRect("fill", hideX, utilY, hideW, utilH, sc(4))
  lg.setColor(hideUnknown and COL_CYAN[1] or 1, hideUnknown and COL_CYAN[2] or 1, hideUnknown and COL_CYAN[3] or 1, hideUnknown and 0.85 or (hideHit.hovered and 0.40 or 0.16))
  theme.drawChamferRect("line", hideX, utilY, hideW, utilH, sc(4))
  lg.setFont(uf); lg.setColor(hideUnknown and COL_CYAN[1] or COL_SLATE[1], hideUnknown and COL_CYAN[2] or COL_SLATE[2], hideUnknown and COL_CYAN[3] or COL_SLATE[3], 0.96)
  lg.printf(hideLbl, hideX, utilY + (utilH - uf:getHeight()) * 0.5, hideW, "center")

  lg.setColor(0, 245/255, 212/255, 0.16)
  lg.line(rosX + pPad, utilY + utilH + sc(8), rosX + rosW - pPad, utilY + utilH + sc(8))

  -- List Area
  local hintH = sc(24)
  local lx = rosX + pPad
  local ly = utilY + utilH + sc(14)
  local lw = rosW - pPad * 2
  local lh = rosY + rosH - hintH - sc(4) - ly
  local rowH = sc(54)
  local rowGap = sc(6)
  local totalH = max(0, #list * (rowH + rowGap) - rowGap)
  listMaxScroll = max(0, totalH - lh)

  if scrollToSelected and curEntry then
    for idx, e in ipairs(list) do
      if e.id == curEntry.id then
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

  if theme.setSafeScissor(lx - 2, ly, lw + 4, lh) then
    local nameF = theme.font("cinzel", fs(10.6), 800)
    local unkF  = theme.font("italic", fs(10.4), 400)
    local subF  = theme.font("outfit", fs(8.8), 500)
    local pillF = theme.font("outfit", fs(7.2), 800)
    local cardW = (listMaxScroll > 0) and (lw - sc(8)) or lw
    local rCut = sc(6)

    for idx, e in ipairs(list) do
      local ry = ly + (idx - 1) * (rowH + rowGap) - listScroll
      if ry + rowH >= ly - 2 and ry <= ly + lh + 2 then
        local disc = progression.isCreatureDiscovered(e.id)
        local loreOk = progression.isCreatureLoreUnlocked(e)
        local kills = progression.getCreatureKills(e.id)
        local reqK = (e.category == "HORDE") and 10 or 1
        local isSel = (e.id == selectedId)
        local ec = entryHexColor(e, disc)
        local cCol = catColor(e.category)

        local hy1, hy2 = max(ly, ry), min(ly + lh, ry + rowH)
        local hit = (hy2 > hy1) and widgets.registerRect("best_row_" .. e.id, lx, hy1, cardW, hy2 - hy1, function()
          if pointerDragMoved <= 10 then
            if selectedId ~= e.id then
              selectedId = e.id
              resetPreviewTransforms()
              audio.play("click", 0.50, { noJitter = true })
            end
          end
        end) or { hovered = false }

        -- Card surface: discovered pops, undiscovered stays quiet charcoal!
        if isSel then
          if disc then
            lg.setColor(ec[1] * 0.16 + 0.04, ec[2] * 0.16 + 0.06, ec[3] * 0.16 + 0.11, 0.96)
          else
            lg.setColor(44/255, 18/255, 28/255, 0.94)
          end
          theme.drawChamferRect("fill", lx, ry, cardW, rowH, rCut)
          lg.setColor(disc and ec[1] or COL_RUBY[1], disc and ec[2] or COL_RUBY[2], disc and ec[3] or COL_RUBY[3], 0.96)
          lg.setLineWidth(1.3)
          theme.drawChamferRect("line", lx, ry, cardW, rowH, rCut)
          lg.setColor(disc and ec[1] or COL_RUBY[1], disc and ec[2] or COL_RUBY[2], disc and ec[3] or COL_RUBY[3], 1)
          lg.rectangle("fill", lx, ry + rCut, 3.2, max(8, rowH - rCut * 2))
        elseif not disc then
          lg.setColor(10/255, 14/255, 24/255, hit.hovered and 0.72 or 0.48)
          theme.drawChamferRect("fill", lx, ry, cardW, rowH, rCut)
          lg.setColor(1, 1, 1, hit.hovered and 0.18 or 0.06)
          lg.setLineWidth(1.0)
          theme.drawChamferRect("line", lx, ry, cardW, rowH, rCut)
        else
          lg.setColor(hit.hovered and 20/255 or 13/255, hit.hovered and 30/255 or 19/255, hit.hovered and 54/255 or 36/255, 0.86)
          theme.drawChamferRect("fill", lx, ry, cardW, rowH, rCut)
          lg.setColor(ec[1], ec[2], ec[3], hit.hovered and 0.56 or 0.22)
          lg.setLineWidth(1.0)
          theme.drawChamferRect("line", lx, ry, cardW, rowH, rCut)
          lg.setColor(ec[1], ec[2], ec[3], 0.65)
          lg.rectangle("fill", lx, ry + rCut + 2, 2.2, max(6, rowH - (rCut + 2) * 2))
        end
        lg.setLineWidth(1)

        -- Avatar box (real monster sprite when discovered!)
        local avSz = sc(38)
        local ax, ay = lx + sc(9), ry + floor((rowH - avSz) * 0.5)
        lg.setColor(4/255, 7/255, 14/255, disc and 0.90 or 0.65)
        theme.drawChamferRect("fill", ax, ay, avSz, avSz, sc(5))
        if disc then
          lg.setColor(ec[1], ec[2], ec[3], isSel and 0.88 or 0.46)
          lg.setLineWidth(1.2)
          theme.drawChamferRect("line", ax, ay, avSz, avSz, sc(5))
          cw.drawPreviewMiniCreature(e, ax + avSz * 0.5, ay + avSz * 0.5, avSz, tm)
        else
          lg.setColor(COL_RUBY[1], COL_RUBY[2], COL_RUBY[3], isSel and 0.55 or 0.22)
          lg.setLineWidth(1.0)
          theme.drawChamferRect("line", ax, ay, avSz, avSz, sc(5))
          cw.drawIcon("lock", ax + avSz * 0.5, ay + avSz * 0.5, sc(13), COL_MUTED, isSel and 0.95 or 0.55)
        end

        -- Right column: optional category tag (only in ALL tab) + threat stars
        local rightW = sc(56)
        local thr = e.threat or 1
        if disc and activeCategory == "ALL" then
          local cLbl = theme.utf8Upper(catBadgeText(e.category))
          local cpW = pillF:getWidth(cLbl) + sc(10)
          local cpX = lx + cardW - cpW - sc(9)
          local cpY = ry + sc(8)
          rightW = max(rightW, cpW + sc(14))
          lg.setColor(cCol[1], cCol[2], cCol[3], 0.14)
          theme.drawChamferRect("fill", cpX, cpY, cpW, sc(14), sc(3))
          lg.setColor(cCol[1], cCol[2], cCol[3], 0.38)
          theme.drawChamferRect("line", cpX, cpY, cpW, sc(14), sc(3))
          lg.setFont(pillF); lg.setColor(cCol[1], cCol[2], cCol[3], 0.96)
          lg.printf(cLbl, cpX, cpY + (sc(14) - pillF:getHeight()) * 0.5, cpW, "center")
        elseif not disc then
          -- Quiet category dot instead of repetitive loud badge
          lg.setColor(cCol[1], cCol[2], cCol[3], 0.52)
          lg.circle("fill", lx + cardW - sc(13), ry + sc(15), sc(3.0), 10)
        end
        cw.drawStarRow(lx + cardW - sc(12) - (thr - 1) * sc(9.5), ry + rowH - sc(14), thr, thr, sc(3.4), sc(9.5), disc and COL_GOLD or COL_DIM, disc and 0.95 or 0.55)

        -- Left text column (name + kills + lore chip)
        local infoX = ax + avSz + sc(10)
        local infoW = max(sc(60), (lx + cardW - rightW) - infoX)
        if disc then
          local nm = theme.utf8Upper(i18n.t("creatures." .. e.id .. ".name"))
          printAutoFit(nameF, nm, infoX, ry + sc(8), infoW, isSel and { 1, 1, 1, 1 } or { 238/255, 244/255, 250/255, 0.96 }, "left")
          local subStr = i18n.t("bestiary.kills", { count = kills })
          lg.setFont(subF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.95)
          lg.print(subStr, infoX, ry + rowH - sc(19))

          -- Compact Lore research chip right beside kill count
          local lX = infoX + subF:getWidth(subStr) + sc(8)
          if lX + sc(32) < infoX + infoW then
            if loreOk then
              lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.14)
              theme.drawChamferRect("fill", lX, ry + rowH - sc(20), sc(36), sc(13), sc(3))
              lg.setFont(pillF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.98)
              lg.printf("LORE", lX, ry + rowH - sc(20) + (sc(13) - pillF:getHeight()) * 0.5, sc(36), "center")
            else
              local pTxt = kills .. "/" .. reqK
              local pW = pillF:getWidth(pTxt) + sc(8)
              lg.setColor(0, 245/255, 212/255, 0.12)
              theme.drawChamferRect("fill", lX, ry + rowH - sc(20), pW, sc(13), sc(3))
              lg.setFont(pillF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.92)
              lg.printf(pTxt, lX, ry + rowH - sc(20) + (sc(13) - pillF:getHeight()) * 0.5, pW, "center")
            end
          end
        else
          lg.setFont(unkF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], isSel and 0.92 or 0.58)
          lg.print("???", infoX, ry + sc(8))
          lg.setFont(subF); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], isSel and 0.90 or 0.65)
          lg.print(i18n.t("contentUI.uncatalogued"), infoX, ry + rowH - sc(19))
        end
      end
    end

    -- Slim cyan scrollbar
    if listMaxScroll > 0 then
      local sbH = max(sc(28), (lh - 4) * (lh / totalH))
      local sbY = ly + 2 + (listScroll / listMaxScroll) * (lh - 4 - sbH)
      lg.setColor(1, 1, 1, 0.08)
      lg.rectangle("fill", lx + lw - 3, ly, 3.5, lh, 2, 2)
      lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.62)
      lg.rectangle("fill", lx + lw - 3, sbY, 3.5, sbH, 2, 2)
    end
    theme.setSafeScissor()
  end

  -- Bottom keyboard navigation hint
  local hLbl = theme.utf8Upper(i18n.t("contentUI.navHint"))
  if hLbl == "CONTENTUI.NAVHINT" then hLbl = "↑ / ↓ NAVEGAR  •  TAB CATEGORIA" end
  local hf = theme.font("outfit", fs(7.6), 700)
  lg.setFont(hf); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.90)
  lg.printf(hLbl, rosX + pPad, rosY + rosH - hintH + sc(4), rosW - pPad * 2, "center")

  -- ==========================================================================
  -- RIGHT PILLAR: MONUMENTAL CONTAINMENT CHAMBER + 2-COL TACTICAL DOSSIER
  -- ==========================================================================
  if curEntry then
    local discovered = progression.isCreatureDiscovered(curEntry.id)
    local loreUnlocked = progression.isCreatureLoreUnlocked(curEntry)
    local kills = progression.getCreatureKills(curEntry.id)
    local reqKills = (curEntry.category == "HORDE") and 10 or 1
    local ec = entryHexColor(curEntry, discovered)
    local cCol = catColor(curEntry.category)
    local archCol = discovered and ec or COL_RUBY

    lg.setColor(0, 0, 0, 0.52)
    theme.drawChamferRect("fill", dosX, dosY + 5, dosW, dosH, pCut)
    lg.setColor(9/255, 14/255, 26/255, 0.92)
    theme.drawChamferRect("fill", dosX, dosY, dosW, dosH, pCut)
    lg.setColor(archCol[1], archCol[2], archCol[3], 0.28)
    lg.setLineWidth(1.2)
    theme.drawChamferRect("line", dosX, dosY, dosW, dosH, pCut)
    csw.drawFadeRule(dosX + sc(22), dosY + 1.5, dosW - sc(44), archCol, "center", 0.92)

    local dx = dosX + pPad
    local dy = dosY + pPad
    local dw = dosW - pPad * 2
    local innerH = dosH - pPad * 2

    -- Top Half: Containment Chamber (~56% height for monumental creature presence & tighter dossier cards)
    local stageH = floor(innerH * 0.56)
    local stageCut = sc(8)
    cw.drawBestiaryPedestal(dx, dy, dw, stageH, curEntry, discovered, tm, i18n.t("contentUI.uncataloguedTitle"), {
      heroStage = true,
      chamferCut = stageCut,
      facing = previewFacing,
      zoom = previewZoom,
      uiScale = S,
      hideLockedLabel = true,
    })

    -- Overlay Top-Left: SINGLE Category Badge (no duplication!)
    local catPillTxt = theme.utf8Upper(catFullBadgeText(curEntry.category, discovered))
    local cpF = theme.font("cinzel", fs(8.6), 800)
    local cpW = sc(12) + sc(13) + sc(5) + cpF:getWidth(catPillTxt) + sc(10)
    local cpH = sc(24)
    lg.setColor(6/255, 10/255, 18/255, 0.88)
    theme.drawChamferRect("fill", dx + sc(12), dy + sc(12), cpW, cpH, sc(4))
    lg.setColor(archCol[1], archCol[2], archCol[3], 0.72)
    lg.setLineWidth(1.1)
    theme.drawChamferRect("line", dx + sc(12), dy + sc(12), cpW, cpH, sc(4))
    cw.drawIcon(discovered and catIcon(curEntry.category) or "lock", dx + sc(24), dy + sc(12) + cpH * 0.5, sc(12), discovered and cCol or COL_RUBY, 1)
    lg.setFont(cpF); lg.setColor(archCol[1], archCol[2], archCol[3], 1)
    lg.print(catPillTxt, dx + sc(35), dy + sc(12) + (cpH - cpF:getHeight()) * 0.5)

    -- Overlay Top-Right: Hunt & Research Readout + Rotate/Zoom inspection buttons
    local kpTxt = discovered and theme.utf8Upper(i18n.t("bestiary.kills", { count = kills })) or theme.utf8Upper(i18n.t("contentUI.uncataloguedTitle"))
    local kpCol = discovered and COL_GOLD or COL_RUBY
    local kpF = theme.font("outfit", fs(8.8), 800)
    local kpW = sc(10) + sc(13) + sc(5) + kpF:getWidth(kpTxt) + sc(10)
    local kpX = dx + dw - kpW - sc(12)
    lg.setColor(6/255, 10/255, 18/255, 0.88)
    theme.drawChamferRect("fill", kpX, dy + sc(12), kpW, cpH, sc(4))
    lg.setColor(kpCol[1], kpCol[2], kpCol[3], 0.52)
    theme.drawChamferRect("line", kpX, dy + sc(12), kpW, cpH, sc(4))
    cw.drawIcon(discovered and "wave_swords" or "lock", kpX + sc(15), dy + sc(12) + cpH * 0.5, sc(11.5), discovered and COL_CYAN or COL_RUBY, 1)
    lg.setFont(kpF); lg.setColor(kpCol[1], kpCol[2], kpCol[3], 1)
    lg.print(kpTxt, kpX + sc(25), dy + sc(12) + (cpH - kpF:getHeight()) * 0.5)

    if discovered then
      local ctlY = dy + sc(12) + cpH + sc(7)
      local ctlH = sc(23)
      local ctlF = theme.font("cinzel", fs(7.6), 800)
      local zoomLbl = (previewZoom > 1.1) and "ZOOM 1.4×" or "ZOOM 1.0×"
      local zoomW = ctlF:getWidth(zoomLbl) + sc(16)
      local flipLbl = theme.utf8Upper(i18n.t("characterSelect.rotate"))
      local flipW = sc(12) + sc(5) + ctlF:getWidth(flipLbl) + sc(14)

      local zoomX = dx + dw - sc(12) - zoomW
      local flipX = zoomX - sc(6) - flipW

      local fAct = (previewFacing == -1)
      local flipHit = widgets.registerRect("best_flip", flipX, ctlY, flipW, ctlH, function()
        previewFacing = -previewFacing
        audio.play("click", 0.45, { noJitter = true })
      end)
      lg.setColor(fAct and archCol[1] * 0.25 or (flipHit.hovered and 20/255 or 8/255), fAct and archCol[2] * 0.25 or (flipHit.hovered and 32/255 or 14/255), fAct and archCol[3] * 0.25 or (flipHit.hovered and 52/255 or 26/255), fAct and 0.88 or 0.86)
      theme.drawChamferRect("fill", flipX, ctlY, flipW, ctlH, sc(4))
      lg.setColor((fAct or flipHit.hovered) and archCol[1] or 1, (fAct or flipHit.hovered) and archCol[2] or 1, (fAct or flipHit.hovered) and archCol[3] or 1, flipHit.hovered and 0.85 or (fAct and 0.78 or 0.22))
      theme.drawChamferRect("line", flipX, ctlY, flipW, ctlH, sc(4))
      vectorIcons.drawNavIcon("pose_rotate", flipX + sc(12), ctlY + ctlH * 0.5, sc(11), (fAct or flipHit.hovered) and { 1, 1, 1 } or COL_SLATE, 1)
      lg.setFont(ctlF); lg.setColor((fAct or flipHit.hovered) and 1 or COL_SLATE[1], (fAct or flipHit.hovered) and 1 or COL_SLATE[2], (fAct or flipHit.hovered) and 1 or COL_SLATE[3], 1)
      lg.print(flipLbl, flipX + sc(22), ctlY + (ctlH - ctlF:getHeight()) * 0.5)

      local zoomHit = widgets.registerRect("best_zoom", zoomX, ctlY, zoomW, ctlH, function()
        previewZoom = (previewZoom > 1.1) and 1.0 or 1.35
        audio.play("click", 0.45, { noJitter = true })
      end)
      local zAct = previewZoom > 1.1
      lg.setColor(zAct and archCol[1] * 0.25 or (zoomHit.hovered and 20/255 or 8/255), zAct and archCol[2] * 0.25 or (zoomHit.hovered and 32/255 or 14/255), zAct and archCol[3] * 0.25 or (zoomHit.hovered and 52/255 or 26/255), 0.88)
      theme.drawChamferRect("fill", zoomX, ctlY, zoomW, ctlH, sc(4))
      lg.setColor((zAct or zoomHit.hovered) and archCol[1] or 1, (zAct or zoomHit.hovered) and archCol[2] or 1, (zAct or zoomHit.hovered) and archCol[3] or 1, (zAct or zoomHit.hovered) and 0.85 or 0.22)
      theme.drawChamferRect("line", zoomX, ctlY, zoomW, ctlH, sc(4))
      lg.setFont(ctlF); lg.setColor((zAct or zoomHit.hovered) and 1 or COL_SLATE[1], (zAct or zoomHit.hovered) and 1 or COL_SLATE[2], (zAct or zoomHit.hovered) and 1 or COL_SLATE[3], 1)
      lg.printf(zoomLbl, zoomX, ctlY + (ctlH - ctlF:getHeight()) * 0.5, zoomW, "center")
    end

    -- Overlay Bottom-Left: Monumental Creature Name + Italic Epithet
    local dName = discovered and theme.utf8Upper(i18n.t("creatures." .. curEntry.id .. ".name")) or "???"
    local dTitle = discovered and i18n.t("creatures." .. curEntry.id .. ".title") or i18n.t("contentUI.hiddenSpecimen")
    local nmF = theme.font("deco", fs(22), 900)
    local tiF = theme.font("italic", fs(11.6), 400)
    local threatBadgeW = sc(108)
    local maxNameW = dw - threatBadgeW - sc(38)
    local nameBaseY = dy + stageH - nmF:getHeight() - tiF:getHeight() - sc(16)
    local rawNW = theme.measureTrackedText(dName, nmF, 1.0 * S)
    if rawNW > maxNameW then
      local sx = maxNameW / rawNW
      lg.setFont(nmF)
      lg.setColor(0, 0, 0, 0.88); lg.print(dName, dx + sc(18), nameBaseY + 2, 0, sx, 1)
      lg.setColor(archCol[1], archCol[2], archCol[3], 0.35); lg.print(dName, dx + sc(16), nameBaseY + 0.8, 0, sx, 1)
      lg.setColor(1, 1, 1, 1); lg.print(dName, dx + sc(16), nameBaseY, 0, sx, 1)
    else
      theme.drawShadowedText(dName, dx + sc(16), nameBaseY, maxNameW, nmF, { 1, 1, 1, 1 }, "left", {
        tracking = 1.0 * S,
        dropShadow = { dx = 2, dy = 2, alpha = 0.90 },
        glow = { color = archCol, radius = 3.0, alpha = 0.32, passes = 4 },
      })
    end
    lg.setFont(tiF); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.92)
    lg.print(dTitle, dx + sc(16), nameBaseY + nmF:getHeight() + sc(2))

    -- Overlay Bottom-Right: Chamfered Threat Rating Badge
    local thrH = sc(38)
    local thrX = dx + dw - threatBadgeW - sc(14)
    local thrY = dy + stageH - thrH - sc(12)
    lg.setColor(6/255, 10/255, 18/255, 0.82)
    theme.drawChamferRect("fill", thrX, thrY, threatBadgeW, thrH, sc(5))
    lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.36)
    theme.drawChamferRect("line", thrX, thrY, threatBadgeW, thrH, sc(5))
    local thLbl = theme.utf8Upper(i18n.t("contentUI.threat"))
    if thLbl == "CONTENTUI.THREAT" then thLbl = "AMEAÇA" end
    local thF = theme.font("outfit", fs(7.6), 800)
    lg.setFont(thF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.92)
    lg.printf(thLbl .. " " .. tostring(curEntry.threat or 1) .. "/5", thrX, thrY + sc(5), threatBadgeW, "center")
    cw.drawStarRow(thrX + sc(22), thrY + sc(25), curEntry.threat or 1, 5, sc(4.4), sc(16), COL_GOLD, 1)

    -- ========================================================================
    -- BOTTOM HALF: 2-COLUMN TACTICAL DOSSIER (fills remaining 52% height!)
    -- ========================================================================
    local botGap = sc(12)
    local botY = dy + stageH + botGap
    local botH = (dosY + dosH - pPad) - botY
    local leftW = floor((dw - botGap) * 0.48)
    local rightW = dw - botGap - leftW
    local rightX = dx + leftW + botGap
    local cCut = sc(8)

    local function drawDossierCard(cx, cy, w, h, accentCol, iconKind, titleStr, statusOk, statusTxt, statusCol)
      lg.setColor(10/255, 16/255, 30/255, 0.84)
      theme.drawChamferRect("fill", cx, cy, w, h, cCut)
      lg.setColor(accentCol[1], accentCol[2], accentCol[3], statusOk == false and 0.14 or 0.30)
      lg.setLineWidth(1.1)
      theme.drawChamferRect("line", cx, cy, w, h, cCut)
      -- Crisp left accent bar
      lg.setColor(accentCol[1], accentCol[2], accentCol[3], statusOk == false and 0.28 or 0.86)
      lg.rectangle("fill", cx, cy + cCut + 1, 3, max(8, h - (cCut + 1) * 2))

      cw.drawIcon(iconKind, cx + sc(18), cy + sc(17), sc(13), statusOk == false and COL_MUTED or accentCol, 1)
      local hf = theme.font("cinzel", fs(9.2), 900)
      lg.setFont(hf); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.98)
      lg.print(theme.utf8Upper(titleStr), cx + sc(30), cy + sc(11))

      if statusTxt and statusTxt ~= "" then
        local sf = theme.font("outfit", fs(8.0), 800)
        local sw = sf:getWidth(statusTxt) + sc(22)
        local sh = sc(17)
        local sx = cx + w - sw - sc(12)
        local sy = cy + sc(9)
        local sCol = statusCol or (statusOk and COL_CYAN or COL_RUBY)
        lg.setColor(sCol[1], sCol[2], sCol[3], 0.14)
        theme.drawChamferRect("fill", sx, sy, sw, sh, sc(3))
        lg.setColor(sCol[1], sCol[2], sCol[3], 0.42)
        theme.drawChamferRect("line", sx, sy, sw, sh, sc(3))
        cw.drawIcon(statusOk and (iconKind == "sword" and "sparkle" or "check") or "lock", sx + sc(8), sy + sh * 0.5, sc(9), sCol, 1)
        lg.setFont(sf); lg.setColor(sCol[1], sCol[2], sCol[3], 1)
        lg.print(statusTxt, sx + sc(16), sy + (sh - sf:getHeight()) * 0.5)
      end

      lg.setColor(1, 1, 1, 0.08)
      lg.line(cx + sc(12), cy + sc(31), cx + w - sc(12), cy + sc(31))
    end

    -- LEFT SUB-COLUMN 1: Biometrics Matrix with category-normalized bars
    local bioH = floor(botH * 0.54)
    local bioTitle = theme.utf8Upper(i18n.t("contentUI.biometrics"))
    if bioTitle == "CONTENTUI.BIOMETRICS" then bioTitle = "BIOMETRIA DO ESPÉCIME" end
    drawDossierCard(dx, botY, leftW, bioH, COL_GOLD, "heart", bioTitle, discovered, nil, nil)

    local maxDef = CATEGORY_STAT_MAX[curEntry.category] or CATEGORY_STAT_MAX.HORDE
    local hpRatio = discovered and (curEntry.category == "BOSS" and max(0.16, min(1, sqrt((curEntry.hp or 1) / maxDef.hp))) or max(0.12, min(1, (curEntry.hp or 0) / maxDef.hp))) or 0
    local dmgRatio = discovered and max(0.12, min(1, (curEntry.damage or 0) / maxDef.dmg)) or 0
    local spdRatio = discovered and max(0.12, min(1, (curEntry.speedValue or 0) / maxDef.spd)) or 0

    local bioRows = {
      { icon = "heart", lbl = theme.utf8Upper(i18n.t("contentUI.baseHealth")),    val = discovered and i18n.formatNumber(curEntry.hp or 0) or "???",     ratio = hpRatio,  from = { 179/255, 28/255, 48/255 }, to = COL_RUBY },
      { icon = "sword", lbl = theme.utf8Upper(i18n.t("contentUI.contactDamage")), val = discovered and i18n.formatNumber(curEntry.damage or 0) or "???", ratio = dmgRatio, from = { 198/255, 118/255, 16/255 }, to = COL_GOLD },
      { icon = "boot",  lbl = theme.utf8Upper(i18n.t("contentUI.speed")),         val = discovered and formatSpeed(curEntry) or "???",                   ratio = spdRatio, from = { 9/255, 132/255, 227/255 }, to = COL_CYAN },
    }
    local roleBarH = sc(34)
    local rowsTop = botY + sc(40)
    local rowsAvail = max(sc(60), (botY + bioH - roleBarH - sc(16)) - rowsTop)
    local stepY = rowsAvail / #bioRows
    local blF = theme.font("outfit", fs(8.6), 800)
    local bvF = theme.font("mono", fs(9.4), 700)
    for idx, br in ipairs(bioRows) do
      local ry = rowsTop + (idx - 1) * stepY
      cw.drawIcon(br.icon, dx + sc(18), ry + sc(8), sc(11), discovered and br.to or COL_DIM, 1)
      lg.setFont(blF); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], discovered and 0.96 or 0.58)
      lg.print(br.lbl, dx + sc(29), ry + sc(2))
      lg.setFont(bvF); lg.setColor(discovered and br.to[1] or COL_DIM[1], discovered and br.to[2] or COL_DIM[2], discovered and br.to[3] or COL_DIM[3], 1)
      lg.printf(br.val, dx + sc(14), ry + sc(1), leftW - sc(28), "right")
      csw.drawLaserBar(dx + sc(14), ry + sc(19), leftW - sc(28), sc(7), br.ratio, discovered and br.from or { 0.25, 0.28, 0.34 }, discovered and br.to or { 0.45, 0.48, 0.55 })
    end

    -- Tactical Role Strip inside bottom of Biometrics Card
    local rlX, rlY, rlW = dx + sc(12), botY + bioH - roleBarH - sc(10), leftW - sc(24)
    lg.setColor(6/255, 10/255, 20/255, 0.80)
    theme.drawChamferRect("fill", rlX, rlY, rlW, roleBarH, sc(5))
    lg.setColor(archCol[1], archCol[2], archCol[3], 0.28)
    theme.drawChamferRect("line", rlX, rlY, rlW, roleBarH, sc(5))
    cw.drawIcon("execute", rlX + sc(16), rlY + roleBarH * 0.5, sc(12), discovered and COL_LAV or COL_DIM, 1)
    lg.setFont(blF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.95)
    lg.print(theme.utf8Upper(i18n.t("contentUI.tacticalRole")), rlX + sc(28), rlY + (roleBarH - blF:getHeight()) * 0.5)
    local roleVal = discovered and i18n.t("creatures." .. curEntry.id .. ".role") or "???"
    local rvF = theme.font("cinzel", fs(10.6), 800)
    printAutoFit(rvF, roleVal, rlX + sc(120), rlY + (roleBarH - rvF:getHeight()) * 0.5, rlW - sc(132), discovered and { 1, 1, 1, 1 } or { COL_DIM[1], COL_DIM[2], COL_DIM[3], 1 }, "right")

    -- LEFT SUB-COLUMN 2: Tactical Weakness Card
    local tacY = botY + bioH + sc(10)
    local tacH = botH - bioH - sc(10)
    local tacText = loreUnlocked and i18n.t("creatures." .. curEntry.id .. ".tactics") or i18n.t("contentUI.unknownWeakness")
    local tStat = theme.utf8Upper(loreUnlocked and i18n.t("contentUI.revealed") or i18n.t("contentUI.locked"))
    drawDossierCard(dx, tacY, leftW, tacH, COL_CYAN, "sword", i18n.t("contentUI.weaknessTactics"), loreUnlocked, tStat, loreUnlocked and COL_CYAN or COL_RUBY)
    local bodyF = theme.font(loreUnlocked and "outfit" or "italic", fs(11.4), loreUnlocked and 500 or 400)
    theme.drawWrappedText(tacText, dx + sc(14), tacY + sc(41), leftW - sc(28), bodyF, loreUnlocked and { 216/255, 226/255, 238/255, 0.98 } or { COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.95 }, "left", max(2, floor((tacH - sc(50)) / (bodyF:getHeight() * 1.25))))

    -- RIGHT SUB-COLUMN 1: Profane Origins Card
    local quotes = collectQuotes(curEntry.id)
    local hasQuotes = (#quotes > 0)
    local loreH = hasQuotes and floor(botH * 0.47) or botH
    local loreText = loreUnlocked and i18n.t("creatures." .. curEntry.id .. ".microLore")
      or (discovered and i18n.t("contentUI.remainingLore", { count = max(1, reqKills - kills) }) or i18n.t("contentUI.unknownCreature"))
    local lStat = loreUnlocked and theme.utf8Upper(i18n.t("contentUI.decrypted"))
      or (discovered and (kills .. "/" .. reqKills .. " ABATES") or theme.utf8Upper(i18n.t("contentUI.locked")))
    drawDossierCard(rightX, botY, rightW, loreH, COL_GOLD, "scroll", i18n.t("contentUI.profaneOrigins"), loreUnlocked, lStat, loreUnlocked and COL_GREEN or (discovered and COL_GOLD or COL_RUBY))
    theme.drawWrappedText(loreText, rightX + sc(14), botY + sc(41), rightW - sc(28), bodyF, loreUnlocked and { 216/255, 226/255, 238/255, 0.98 } or { COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.95 }, "left", max(2, floor((loreH - (discovered and not loreUnlocked and sc(68) or sc(50))) / (bodyF:getHeight() * 1.25))))

    -- Progress bar inside Profane Origins card when discovered but lore still needs more kills
    if discovered and not loreUnlocked then
      local prX, prY, prW = rightX + sc(14), botY + loreH - sc(20), rightW - sc(28)
      csw.drawLaserBar(prX, prY, prW, sc(7), max(0.03, min(1, kills / max(1, reqKills))), { 198/255, 118/255, 16/255 }, COL_GOLD)
    end

    -- RIGHT SUB-COLUMN 2: Arena Echoes (clean typographic quotes — ZERO literal *asterisks*!)
    if hasQuotes then
      local qY = botY + loreH + sc(10)
      local qH = botH - loreH - sc(10)
      drawDossierCard(rightX, qY, rightW, qH, COL_LAV, "quote", i18n.t("contentUI.echoes"), loreUnlocked, nil, nil)
      local qF = theme.font("italic", fs(10.8), 400)
      local itemY = qY + sc(40)
      local maxQY = qY + qH - sc(8)
      if theme.setSafeScissor(rightX + sc(10), qY + sc(34), rightW - sc(20), qH - sc(40)) then
        if loreUnlocked then
          for _, q in ipairs(quotes) do
            local cleaned = cleanQuote(q)
            local _, ql = qF:getWrap(cleaned, rightW - sc(44))
            local stripH = max(1, #ql) * qF:getHeight() + sc(12)
            if itemY + 6 > maxQY then break end
            lg.setColor(162/255, 155/255, 254/255, 0.08)
            theme.drawChamferRect("fill", rightX + sc(12), itemY, rightW - sc(24), stripH, sc(4))
            lg.setColor(archCol[1], archCol[2], archCol[3], 0.72)
            lg.rectangle("fill", rightX + sc(12), itemY + 2, 2.5, stripH - 4)
            lg.setFont(qF); lg.setColor(COL_QUOTE[1], COL_QUOTE[2], COL_QUOTE[3], 0.98)
            lg.printf(cleaned, rightX + sc(22), itemY + sc(6), rightW - sc(42), "left")
            itemY = itemY + stripH + sc(6)
          end
        else
          lg.setColor(1, 1, 1, 0.14)
          lg.rectangle("fill", rightX + sc(12), itemY, 2.5, qF:getHeight() + sc(8))
          lg.setFont(qF); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.95)
          lg.print(i18n.t("contentUI.sealedEchoes"), rightX + sc(22), itemY + sc(4))
        end
        theme.setSafeScissor()
      end
    end
  end
  lg.setLineWidth(1)
end

-- ============================================================================
-- MOBILE PORTRAIT 2.0 (< 720px — Neo-Arcane Containment Chamber & Touch UX)
-- ============================================================================

local function drawMobileLayout(viewW, viewH)
  local tm = curClock()
  local S = max(0.86, min(1.18, viewW / 390))
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(7.5, v * S) end

  local allEntries = progression.getBestiaryEntries()
  local totalCount = #allEntries
  local discCount = progression.getDiscoveredBestiaryCount()
  local totalKills = progression.getTotalBestiaryKills()
  local pct = discCount / max(1, totalCount)

  local hordeN, miniN, bossN = 0, 0, 0
  for _, e in ipairs(allEntries) do
    if e.category == "HORDE" then hordeN = hordeN + 1
    elseif e.category == "MINIBOSS" then miniN = miniN + 1
    elseif e.category == "BOSS" then bossN = bossN + 1 end
  end

  cw.drawCodexBackdrop(viewW, viewH, "bestiary")

  local padX = sc(8)
  local stageW = viewW - padX * 2
  local stageX = padX

  -- A. Unified Neo-Arcane Top Bar (reclaims ~95px over legacy header + footer)
  local hdrH = sc(50)
  lg.setColor(6/255, 10/255, 22/255, 0.90)
  lg.rectangle("fill", 0, 0, viewW, hdrH)
  lg.setColor(0, 245/255, 212/255, 0.22)
  lg.setLineWidth(1.1)
  lg.line(0, hdrH, viewW, hdrH)
  csw.drawFadeRule(padX, hdrH, stageW * 0.72, COL_CYAN, "right_to_left", 0.85)
  lg.setLineWidth(1)

  -- Left: Chamfered < ALTAR back button
  local backW, backH = sc(70), sc(34)
  local backY = floor((hdrH - backH) * 0.5)
  local bCut = sc(6)
  local altarLbl = theme.utf8Upper(i18n.t("contentUI.altarShort"))
  if altarLbl == "CONTENTUI.ALTARSHORT" then altarLbl = "ALTAR" end
  local backHit = widgets.registerRect("best_back", padX, backY, backW, backH, function()
    closeBestiary()
  end)
  lg.setColor(backHit.hovered and 18/255 or 10/255, backHit.hovered and 36/255 or 18/255, backHit.hovered and 52/255 or 34/255, 0.94)
  theme.drawChamferRect("fill", padX, backY, backW, backH, bCut)
  lg.setColor(backHit.hovered and COL_CYAN[1] or 180/255, backHit.hovered and COL_CYAN[2] or 204/255, backHit.hovered and COL_CYAN[3] or 224/255, backHit.hovered and 0.96 or 0.34)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", padX, backY, backW, backH, bCut)
  local bCol = backHit.hovered and { 1, 1, 1 } or COL_SLATE
  vectorIcons.drawNavIcon("chevron_left", padX + sc(12), backY + backH * 0.5, sc(11), bCol, 1)
  local backF = theme.font("cinzel", fs(9.0), 800)
  printAutoFit(backF, altarLbl, padX + sc(21), backY + (backH - backF:getHeight()) * 0.5, backW - sc(26), { bCol[1], bCol[2], bCol[3], 1 }, "left")

  -- Right: Compact Telemetry Chip (X/45 + bar + ★ kills)
  local statW, statH = sc(84), sc(34)
  local statX = viewW - padX - statW
  local statY = backY
  lg.setColor(8/255, 14/255, 28/255, 0.92)
  theme.drawChamferRect("fill", statX, statY, statW, statH, bCut)
  lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.28)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", statX, statY, statW, statH, bCut)
  local stValF = theme.font("cinzel", fs(8.6), 900)
  local stSubF = theme.font("outfit", fs(7.6), 800)
  local catRatioTxt = discCount .. "/" .. totalCount
  printAutoFit(stValF, catRatioTxt, statX + sc(6), statY + sc(3), statW - sc(12), { COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1 }, "center")
  local miniBarX, miniBarY, miniBarW, miniBarH = statX + sc(10), statY + sc(16), statW - sc(20), max(2, sc(3))
  lg.setColor(1, 1, 1, 0.12)
  lg.rectangle("fill", miniBarX, miniBarY, miniBarW, miniBarH, 1, 1)
  lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.94)
  lg.rectangle("fill", miniBarX, miniBarY, max(2, miniBarW * pct), miniBarH, 1, 1)
  local kStr = i18n.formatNumber(totalKills)
  local kTxtW = stSubF:getWidth(kStr)
  local kIconSz = sc(8.5)
  local kStartX = statX + (statW - (kIconSz + sc(3) + kTxtW)) * 0.5
  cw.drawIcon("star5", kStartX + kIconSz * 0.5, statY + sc(26), kIconSz, COL_GOLD, 1)
  lg.setFont(stSubF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.98)
  lg.print(kStr, kStartX + kIconSz + sc(3), statY + sc(21))

  -- Center: Eyebrow + Monumental Title fitted safely between Back & Telemetry
  local ctrX = padX + backW + sc(6)
  local ctrW = max(60, statX - ctrX - sc(6))
  local eyTxt = theme.utf8Upper(i18n.t("contentUI.bestiaryEyebrow"))
  local eyF = theme.font("cinzel", fs(6.6), 800)
  printAutoFit(eyF, eyTxt, ctrX, sc(9), ctrW, { COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.90 }, "center")
  local titleTxt = theme.utf8Upper(i18n.t("contentUI.darkBestiary"))
  local titleF = theme.font("deco", fs(13.2), 900)
  local titleY = sc(21)
  printAutoFit(titleF, titleTxt, ctrX + 1, titleY + 1.5, ctrW, { 0, 0, 0, 0.90 }, "center")
  printAutoFit(titleF, titleTxt, ctrX, titleY + 0.5, ctrW, { COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.34 }, "center")
  printAutoFit(titleF, titleTxt, ctrX, titleY, ctrW, { 1, 1, 1, 1 }, "center")

  local curY = hdrH + sc(6)

  -- B. Proportional 4-Tab Category Capsule (ZERO line wrapping!)
  local bossesLbl = i18n.t("contentUI.bossesShort", { value1 = bossN })
  if bossesLbl == "contentUI.bossesShort" then bossesLbl = "CHEFES (" .. tostring(bossN) .. ")" end
  local tabDefs = {
    { id = "ALL",      lbl = theme.utf8Upper(i18n.t("contentUI.allCreatures", { value1 = totalCount })), col = COL_CYAN },
    { id = "HORDE",    lbl = theme.utf8Upper(i18n.t("contentUI.hordes",       { value1 = hordeN })),     col = COL_GREEN },
    { id = "MINIBOSS", lbl = theme.utf8Upper(i18n.t("contentUI.minibosses",   { value1 = miniN })),      col = COL_GOLD },
    { id = "BOSS",     lbl = theme.utf8Upper(bossesLbl),                                                 col = COL_PURPLE },
  }
  local tabH, tabPad, tGap = sc(30), sc(3), sc(3)
  local tabF = theme.font("cinzel", fs(7.6), 800)
  local availTabW = stageW - tabPad * 2 - tGap * 3
  local natSum = 0
  local natW = {}
  for i, td in ipairs(tabDefs) do
    local w = max(sc(46), tabF:getWidth(td.lbl) + sc(14))
    natW[i] = w
    natSum = natSum + w
  end
  lg.setColor(5/255, 9/255, 20/255, 0.88)
  theme.drawChamferRect("fill", stageX, curY, stageW, tabH, sc(6))
  lg.setColor(0, 245/255, 212/255, 0.22)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", stageX, curY, stageW, tabH, sc(6))

  local tx = stageX + tabPad
  local usedW = 0
  for i, td in ipairs(tabDefs) do
    local tw = (i == #tabDefs) and (availTabW - usedW) or floor((natW[i] / natSum) * availTabW + 0.5)
    usedW = usedW + tw
    local isAct = (activeCategory == td.id)
    local tCut = sc(4)
    local hit = widgets.registerRect("best_tab_" .. td.id, tx, curY + tabPad, tw, tabH - tabPad * 2, function()
      activeCategory = td.id
      listScroll = 0
      dossierScroll = 0
      scrollToSelected = true
      audio.play("click", 0.5, { noJitter = true })
    end)
    if isAct then
      lg.setColor(td.col[1], td.col[2], td.col[3], 0.19)
      theme.drawChamferRect("fill", tx, curY + tabPad, tw, tabH - tabPad * 2, tCut)
      lg.setColor(td.col[1], td.col[2], td.col[3], 0.78)
      lg.setLineWidth(1.1)
      theme.drawChamferRect("line", tx, curY + tabPad, tw, tabH - tabPad * 2, tCut)
      lg.setColor(td.col[1], td.col[2], td.col[3], 0.96)
      lg.rectangle("fill", tx + sc(6), curY + tabH - tabPad - 2, max(6, tw - sc(12)), 2)
    elseif hit.hovered then
      lg.setColor(1, 1, 1, 0.06)
      theme.drawChamferRect("fill", tx, curY + tabPad, tw, tabH - tabPad * 2, tCut)
    end
    local tc = isAct and { 1, 1, 1, 1 } or (hit.hovered and { COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1 } or { COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.88 })
    printAutoFit(tabF, td.lbl, tx + sc(3), curY + (tabH - tabF:getHeight()) * 0.5, tw - sc(6), tc, "center")
    tx = tx + tw + tGap
  end
  curY = curY + tabH + sc(6)

  -- C. Compact Sort & Hide-Unknown Strip
  local fltH = sc(25)
  local fltGap = sc(6)
  local sortW = floor((stageW - fltGap) * 0.60)
  local hideW = stageW - fltGap - sortW
  local fltCut = sc(5)
  local fltF = theme.font("outfit", fs(8.0), 700)

  local sortHit = widgets.registerRect("best_m_sort", stageX, curY, sortW, fltH, function()
    cycleSortMode()
  end)
  lg.setColor(sortHit.hovered and 18/255 or 10/255, sortHit.hovered and 30/255 or 16/255, sortHit.hovered and 48/255 or 30/255, 0.90)
  theme.drawChamferRect("fill", stageX, curY, sortW, fltH, fltCut)
  lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], sortHit.hovered and 0.65 or 0.24)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", stageX, curY, sortW, fltH, fltCut)
  local sLbl = "ORDEM: " .. sortLabel(sortMode)
  printAutoFit(fltF, sLbl, stageX + sc(8), curY + (fltH - fltF:getHeight()) * 0.5, sortW - sc(16), { COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1 }, "center")

  local hideX = stageX + sortW + fltGap
  local hideLbl = theme.utf8Upper(i18n.t("contentUI.hideUnknown"))
  if hideLbl == "CONTENTUI.HIDEUNKNOWN" then hideLbl = "OCULTAR ???" end
  local hideHit = widgets.registerRect("best_m_hide", hideX, curY, hideW, fltH, function()
    hideUnknown = not hideUnknown
    listScroll = 0
    scrollToSelected = true
    audio.play("click", 0.5, { noJitter = true })
  end)
  lg.setColor(hideUnknown and 0/255 or (hideHit.hovered and 18/255 or 10/255), hideUnknown and 62/255 or (hideHit.hovered and 30/255 or 16/255), hideUnknown and 68/255 or (hideHit.hovered and 48/255 or 30/255), 0.92)
  theme.drawChamferRect("fill", hideX, curY, hideW, fltH, fltCut)
  lg.setColor(hideUnknown and COL_CYAN[1] or 1, hideUnknown and COL_CYAN[2] or 1, hideUnknown and COL_CYAN[3] or 1, hideUnknown and 0.85 or (hideHit.hovered and 0.35 or 0.16))
  theme.drawChamferRect("line", hideX, curY, hideW, fltH, fltCut)
  printAutoFit(fltF, hideLbl, hideX + sc(8), curY + (fltH - fltF:getHeight()) * 0.5, hideW - sc(16), hideUnknown and { COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1 } or { COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1 }, "center")
  curY = curY + fltH + sc(6)

  -- D. Avatar-Rich Horizontal Specimen Carousel (respects sortMode & hideUnknown!)
  local list = filteredEntries(false)
  local curEntry, curIdx = nil, 1
  for i, e in ipairs(list) do
    if e.id == selectedId then curEntry = e; curIdx = i; break end
  end
  if not curEntry and list[1] then
    curEntry = list[1]; curIdx = 1; selectedId = curEntry.id
  end

  local rosX, rosY, rosW, rosH = stageX, curY, stageW, sc(74)
  listBox.x, listBox.y, listBox.w, listBox.h = rosX, rosY, rosW, rosH
  isMobileList = true

  local cwItem, cGap, cPad = sc(88), sc(6), sc(6)
  local cardH = rosH - cPad * 2
  local cardY = rosY + cPad
  local innerRosW = rosW - cPad * 2
  local totalRowW = #list * cwItem + max(0, #list - 1) * cGap
  listMaxScroll = max(0, totalRowW - innerRosW)
  if scrollToSelected then
    local selCenter = (curIdx - 1) * (cwItem + cGap) + cwItem * 0.5
    listScroll = max(0, min(listMaxScroll, selCenter - innerRosW * 0.5))
    scrollToSelected = false
  end
  listScroll = max(0, min(listMaxScroll, listScroll))

  lg.setColor(7/255, 12/255, 24/255, 0.90)
  theme.drawChamferRect("fill", rosX, rosY, rosW, rosH, sc(7))
  lg.setColor(0, 245/255, 212/255, 0.22)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", rosX, rosY, rosW, rosH, sc(7))

  if theme.setSafeScissor(rosX + 3, rosY + 3, rosW - 6, rosH - 6) then
    local nf = theme.font("outfit", fs(7.9), 800)
    local cCut = sc(5)
    for idx, e in ipairs(list) do
      local ex = rosX + cPad + (idx - 1) * (cwItem + cGap) - listScroll
      if ex + cwItem >= rosX + 2 and ex <= rosX + rosW - 2 then
        local disc = progression.isCreatureDiscovered(e.id)
        local loreOk = disc and progression.isCreatureLoreUnlocked(e)
        local isSel = (e.id == selectedId)
        local ec = entryHexColor(e, disc)
        local cCol = catColor(e.category)
        widgets.registerRect("m_best_" .. e.id, ex, cardY, cwItem, cardH, function()
          if pointerDragMoved <= 10 then
            if selectedId ~= e.id then
              selectedId = e.id
              resetPreviewTransforms()
              audio.play("click", 0.45, { noJitter = true })
            end
          end
        end)
        if isSel then
          lg.setColor(ec[1] * 0.20 + 6/255, ec[2] * 0.20 + 12/255, ec[3] * 0.20 + 22/255, 0.96)
        else
          lg.setColor(12/255, 18/255, 34/255, 0.88)
        end
        theme.drawChamferRect("fill", ex, cardY, cwItem, cardH, cCut)
        -- Top category accent bar
        lg.setColor(disc and ec[1] or COL_RUBY[1], disc and ec[2] or COL_RUBY[2], disc and ec[3] or COL_RUBY[3], isSel and 0.95 or (disc and 0.50 or 0.28))
        lg.rectangle("fill", ex + sc(5), cardY + 1, cwItem - sc(10), 2)
        lg.setColor(isSel and ec[1] or (disc and cCol[1] or COL_RUBY[1]), isSel and ec[2] or (disc and cCol[2] or COL_RUBY[2]), isSel and ec[3] or (disc and cCol[3] or COL_RUBY[3]), isSel and 0.96 or 0.28)
        lg.setLineWidth(isSel and 1.4 or 1.0)
        theme.drawChamferRect("line", ex, cardY, cwItem, cardH, cCut)
        lg.setLineWidth(1)

        -- Avatar or locked badge
        local avCx, avCy = ex + cwItem * 0.5, cardY + sc(22)
        if disc then
          cw.drawPreviewMiniCreature(e, avCx, avCy, sc(32), tm)
        else
          lg.setColor(255/255, 71/255, 87/255, 0.12)
          theme.drawChamferRect("fill", avCx - sc(12), avCy - sc(11), sc(24), sc(22), sc(4))
          lg.setColor(255/255, 71/255, 87/255, 0.34)
          theme.drawChamferRect("line", avCx - sc(12), avCy - sc(11), sc(24), sc(22), sc(4))
          vectorIcons.drawNavIcon("lock", avCx, avCy, sc(12), COL_RUBY, 0.92)
        end

        -- Single-line name
        local nm = disc and i18n.t("creatures." .. e.id .. ".name") or "???"
        printAutoFit(nf, nm, ex + sc(4), cardY + sc(38), cwItem - sc(8), isSel and { 1, 1, 1, 1 } or (disc and { ec[1], ec[2], ec[3], 0.95 } or { COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.85 }), "center")

        -- Compact threat stars + lore indicator dot
        local thr = max(1, min(5, e.threat or 1))
        local starsW = (thr - 1) * sc(7.5)
        cw.drawStarRow(avCx - starsW * 0.5, cardY + cardH - sc(8), thr, thr, sc(2.6), sc(7.5), COL_GOLD, isSel and 1.0 or 0.78)
        if loreOk then
          lg.setColor(COL_GREEN[1], COL_GREEN[2], COL_GREEN[3], 0.95)
          lg.circle("fill", ex + cwItem - sc(7), cardY + sc(8), sc(2.4), 10)
        end
      end
    end
    -- Subtle edge fade cues when carousel scrolls off-screen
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

  -- E. Full-Width Scrollable Specimen Stage + Tactical Dossier
  local dosX, dosY, dosW = stageX, rosY + rosH + sc(6), stageW
  local dosH = max(120, viewH - dosY - sc(8))
  dossierBox.x, dossierBox.y, dossierBox.w, dossierBox.h = dosX, dosY, dosW, dosH
  stageBox.x, stageBox.y, stageBox.w, stageBox.h = 0, 0, 0, 0

  if not curEntry then return end

  local discovered = progression.isCreatureDiscovered(curEntry.id)
  local loreUnlocked = progression.isCreatureLoreUnlocked(curEntry)
  local kills = progression.getCreatureKills(curEntry.id)
  local reqKills = (curEntry.category == "HORDE") and 10 or 1
  local ec = entryHexColor(curEntry, discovered)
  local cCol = catColor(curEntry.category)
  local archCol = discovered and ec or COL_RUBY

  -- Measure full vertical stack before scissoring
  local gap = sc(8)
  local stageH = sc(228)
  local bioH = sc(146)
  local bodyF = theme.font(loreUnlocked and "outfit" or "italic", fs(10.3), loreUnlocked and 500 or 400)
  local loreText = loreUnlocked and i18n.t("creatures." .. curEntry.id .. ".microLore")
    or (discovered and i18n.t("contentUI.remainingLore", { count = max(1, reqKills - kills) }) or i18n.t("contentUI.unknownCreature"))
  local tacText = loreUnlocked and i18n.t("creatures." .. curEntry.id .. ".tactics") or i18n.t("contentUI.unknownWeakness")
  local contentW = dosW - sc(7) -- reserve clean right gutter for slim scrollbar
  local _, lLines = bodyF:getWrap(loreText, contentW - sc(26))
  local _, tLines = bodyF:getWrap(tacText, contentW - sc(26))
  local loreBarExtra = (discovered and not loreUnlocked) and sc(16) or 0
  local loreBoxH = sc(38) + max(1, #lLines) * bodyF:getHeight() * 1.15 + sc(12) + loreBarExtra
  local tacBoxH = sc(38) + max(1, #tLines) * bodyF:getHeight() * 1.15 + sc(12)

  local quotes = collectQuotes(curEntry.id)
  local hasQuotes = (#quotes > 0)
  local qF = theme.font("italic", fs(9.8), 400)
  local qItemsH = 0
  if hasQuotes then
    if loreUnlocked then
      for _, q in ipairs(quotes) do
        local cleaned = cleanQuote(q)
        local _, ql = qF:getWrap(cleaned, contentW - sc(46))
        qItemsH = qItemsH + max(1, #ql) * qF:getHeight() * 1.14 + sc(14)
      end
    else
      qItemsH = qF:getHeight() + sc(12)
    end
  end
  local qBoxH = hasQuotes and (sc(36) + qItemsH + sc(8)) or 0
  local totalContentH = stageH + gap + bioH + gap + tacBoxH + gap + loreBoxH + (hasQuotes and (gap + qBoxH) or 0) + sc(10)

  dossierMaxScroll = max(0, totalContentH - dosH)
  dossierScroll = max(0, min(dossierMaxScroll, dossierScroll))
  local cardW = (dossierMaxScroll > 4) and contentW or dosW

  local cCut = sc(8)
  local function drawMobileDossierCard(cy, h, accentCol, iconKind, titleStr, statusOk, statusTxt, statusCol)
    lg.setColor(10/255, 16/255, 30/255, 0.88)
    theme.drawChamferRect("fill", dosX, cy, cardW, h, cCut)
    lg.setColor(accentCol[1], accentCol[2], accentCol[3], statusOk == false and 0.16 or 0.30)
    lg.setLineWidth(1.0)
    theme.drawChamferRect("line", dosX, cy, cardW, h, cCut)
    lg.setColor(accentCol[1], accentCol[2], accentCol[3], statusOk == false and 0.28 or 0.88)
    lg.rectangle("fill", dosX, cy + cCut + 1, 3, max(8, h - (cCut + 1) * 2))

    cw.drawIcon(iconKind, dosX + sc(17), cy + sc(16), sc(12), statusOk == false and COL_MUTED or accentCol, 1)
    local hf = theme.font("cinzel", fs(8.6), 900)
    local maxTitleW = cardW - sc(40)
    if statusTxt and statusTxt ~= "" then
      local sf = theme.font("outfit", fs(7.5), 800)
      local sw = sf:getWidth(statusTxt) + sc(20)
      local sh = sc(16)
      local sx = dosX + cardW - sw - sc(10)
      local sy = cy + sc(8)
      maxTitleW = max(60, sx - (dosX + sc(30)) - sc(6))
      local sCol = statusCol or (statusOk and COL_CYAN or COL_RUBY)
      lg.setColor(sCol[1], sCol[2], sCol[3], 0.14)
      theme.drawChamferRect("fill", sx, sy, sw, sh, sc(3))
      lg.setColor(sCol[1], sCol[2], sCol[3], 0.44)
      theme.drawChamferRect("line", sx, sy, sw, sh, sc(3))
      cw.drawIcon(statusOk and (iconKind == "sword" and "sparkle" or "check") or "lock", sx + sc(7.5), sy + sh * 0.5, sc(8.5), sCol, 1)
      lg.setFont(sf); lg.setColor(sCol[1], sCol[2], sCol[3], 1)
      lg.print(statusTxt, sx + sc(15), sy + (sh - sf:getHeight()) * 0.5)
    end
    printAutoFit(hf, theme.utf8Upper(titleStr), dosX + sc(28), cy + sc(10), maxTitleW, { COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.98 }, "left")
    lg.setColor(1, 1, 1, 0.08)
    lg.line(dosX + sc(11), cy + sc(29), dosX + cardW - sc(11), cy + sc(29))
  end

  if theme.setSafeScissor(dosX - 1, dosY, dosW + 2, dosH) then
    local y = dosY - dossierScroll

    -- 1. Neo-Arcane 2.0 Containment Chamber (HD 512x512 sprites + feathered glow + swipe!)
    local visTop = max(dosY, y)
    local visBot = min(dosY + dosH, y + stageH)
    if visBot > visTop then
      stageBox.x, stageBox.y, stageBox.w, stageBox.h = dosX, visTop, cardW, visBot - visTop
    end

    local stageDrawX = dosX + ((pointerMode == "stage_swipe") and (stageSwipeDx * 0.22) or 0)
    cw.drawBestiaryPedestal(stageDrawX, y, cardW, stageH, curEntry, discovered, tm, i18n.t("contentUI.uncataloguedTitle"), {
      heroStage = true,
      compactStage = true,
      chamferCut = sc(8),
      facing = previewFacing,
      zoom = previewZoom,
      uiScale = S,
      hideLockedLabel = true,
    })

    -- Top-left: single category badge
    local catPillTxt = theme.utf8Upper(catFullBadgeText(curEntry.category, discovered))
    local cpF = theme.font("cinzel", fs(7.6), 800)
    local cpH = sc(21)
    local cpW = sc(10) + sc(11) + sc(4) + cpF:getWidth(catPillTxt) + sc(9)
    lg.setColor(6/255, 10/255, 18/255, 0.88)
    theme.drawChamferRect("fill", dosX + sc(9), y + sc(9), cpW, cpH, sc(4))
    lg.setColor(archCol[1], archCol[2], archCol[3], 0.72)
    theme.drawChamferRect("line", dosX + sc(9), y + sc(9), cpW, cpH, sc(4))
    cw.drawIcon(discovered and catIcon(curEntry.category) or "lock", dosX + sc(19), y + sc(9) + cpH * 0.5, sc(10.5), discovered and cCol or COL_RUBY, 1)
    lg.setFont(cpF); lg.setColor(archCol[1], archCol[2], archCol[3], 1)
    lg.print(catPillTxt, dosX + sc(29), y + sc(9) + (cpH - cpF:getHeight()) * 0.5)

    -- Top-right: kills badge
    local kpTxt = discovered and theme.utf8Upper(i18n.t("bestiary.kills", { count = kills })) or theme.utf8Upper(i18n.t("contentUI.uncataloguedTitle"))
    local kpCol = discovered and COL_GOLD or COL_RUBY
    local kpF = theme.font("outfit", fs(7.9), 800)
    local kpW = sc(9) + sc(11) + sc(4) + kpF:getWidth(kpTxt) + sc(9)
    local kpX = dosX + cardW - kpW - sc(9)
    lg.setColor(6/255, 10/255, 18/255, 0.88)
    theme.drawChamferRect("fill", kpX, y + sc(9), kpW, cpH, sc(4))
    lg.setColor(kpCol[1], kpCol[2], kpCol[3], 0.52)
    theme.drawChamferRect("line", kpX, y + sc(9), kpW, cpH, sc(4))
    cw.drawIcon(discovered and "wave_swords" or "lock", kpX + sc(13), y + sc(9) + cpH * 0.5, sc(10.2), discovered and COL_CYAN or COL_RUBY, 1)
    lg.setFont(kpF); lg.setColor(kpCol[1], kpCol[2], kpCol[3], 1)
    lg.print(kpTxt, kpX + sc(22), y + sc(9) + (cpH - kpF:getHeight()) * 0.5)

    -- Top-right secondary controls: Rotate & Zoom (only when visible inside dossierBox)
    if discovered then
      local ctlY = y + sc(9) + cpH + sc(6)
      local ctlH = sc(21)
      local ctlF = theme.font("outfit", fs(7.6), 800)
      local zoomLbl = (previewZoom > 1.1) and "1.4x" or "1.0x"
      local zoomW = max(sc(40), ctlF:getWidth(zoomLbl) + sc(16))
      local flipLbl = theme.utf8Upper(i18n.t("characterSelect.rotate"))
      local flipW = sc(11) + sc(4) + ctlF:getWidth(flipLbl) + sc(12)
      local zoomX = dosX + cardW - sc(9) - zoomW
      local flipX = zoomX - sc(5) - flipW
      local ctlVisible = (ctlY >= dosY and ctlY + ctlH <= dosY + dosH)

      local fAct = (previewFacing == -1)
      local flipHit = ctlVisible and widgets.registerRect("best_flip", flipX, ctlY, flipW, ctlH, function()
        if pointerDragMoved <= 10 then
          previewFacing = -previewFacing
          audio.play("click", 0.45, { noJitter = true })
        end
      end) or { hovered = false }
      lg.setColor(fAct and archCol[1] * 0.25 or (flipHit.hovered and 20/255 or 8/255), fAct and archCol[2] * 0.25 or (flipHit.hovered and 32/255 or 14/255), fAct and archCol[3] * 0.25 or (flipHit.hovered and 52/255 or 26/255), fAct and 0.88 or 0.86)
      theme.drawChamferRect("fill", flipX, ctlY, flipW, ctlH, sc(4))
      lg.setColor((fAct or flipHit.hovered) and archCol[1] or 1, (fAct or flipHit.hovered) and archCol[2] or 1, (fAct or flipHit.hovered) and archCol[3] or 1, flipHit.hovered and 0.85 or (fAct and 0.78 or 0.24))
      theme.drawChamferRect("line", flipX, ctlY, flipW, ctlH, sc(4))
      vectorIcons.drawNavIcon("pose_rotate", flipX + sc(10), ctlY + ctlH * 0.5, sc(9.5), (fAct or flipHit.hovered) and { 1, 1, 1 } or COL_SLATE, 1)
      lg.setFont(ctlF); lg.setColor((fAct or flipHit.hovered) and 1 or COL_SLATE[1], (fAct or flipHit.hovered) and 1 or COL_SLATE[2], (fAct or flipHit.hovered) and 1 or COL_SLATE[3], 1)
      lg.print(flipLbl, flipX + sc(18), ctlY + (ctlH - ctlF:getHeight()) * 0.5)

      local zAct = previewZoom > 1.1
      local zoomHit = ctlVisible and widgets.registerRect("best_zoom", zoomX, ctlY, zoomW, ctlH, function()
        if pointerDragMoved <= 10 then
          previewZoom = zAct and 1.0 or 1.35
          audio.play("click", 0.45, { noJitter = true })
        end
      end) or { hovered = false }
      lg.setColor(zAct and archCol[1] * 0.25 or (zoomHit.hovered and 20/255 or 8/255), zAct and archCol[2] * 0.25 or (zoomHit.hovered and 32/255 or 14/255), zAct and archCol[3] * 0.25 or (zoomHit.hovered and 52/255 or 26/255), 0.88)
      theme.drawChamferRect("fill", zoomX, ctlY, zoomW, ctlH, sc(4))
      lg.setColor((zAct or zoomHit.hovered) and archCol[1] or 1, (zAct or zoomHit.hovered) and archCol[2] or 1, (zAct or zoomHit.hovered) and archCol[3] or 1, (zAct or zoomHit.hovered) and 0.85 or 0.24)
      theme.drawChamferRect("line", zoomX, ctlY, zoomW, ctlH, sc(4))
      lg.setFont(ctlF); lg.setColor((zAct or zoomHit.hovered) and 1 or COL_SLATE[1], (zAct or zoomHit.hovered) and 1 or COL_SLATE[2], (zAct or zoomHit.hovered) and 1 or COL_SLATE[3], 1)
      lg.printf(zoomLbl, zoomX, ctlY + (ctlH - ctlF:getHeight()) * 0.5, zoomW, "center")
    end

    -- Bottom-left inside dark scrim: Monumental Name + Italic Epithet
    local dName = discovered and theme.utf8Upper(i18n.t("creatures." .. curEntry.id .. ".name")) or "???"
    local dTitle = discovered and i18n.t("creatures." .. curEntry.id .. ".title") or i18n.t("contentUI.hiddenSpecimen")
    local nmF = theme.font("deco", fs(17.5), 900)
    local tiF = theme.font("italic", fs(9.8), 400)
    local threatBadgeW = sc(86)
    local maxNameW = cardW - threatBadgeW - sc(30)
    local nameBaseY = y + stageH - nmF:getHeight() - tiF:getHeight() - sc(12)
    printAutoFit(nmF, dName, dosX + sc(13), nameBaseY + 1.5, maxNameW, { 0, 0, 0, 0.90 }, "left")
    printAutoFit(nmF, dName, dosX + sc(12), nameBaseY + 0.6, maxNameW, { archCol[1], archCol[2], archCol[3], 0.36 }, "left")
    printAutoFit(nmF, dName, dosX + sc(12), nameBaseY, maxNameW, { 1, 1, 1, 1 }, "left")
    printAutoFit(tiF, dTitle, dosX + sc(12), nameBaseY + nmF:getHeight() + sc(1), maxNameW, { COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.92 }, "left")

    -- Bottom-right inside dark scrim: Threat Rating Badge
    local thrH = sc(33)
    local thrX = dosX + cardW - threatBadgeW - sc(10)
    local thrY = y + stageH - thrH - sc(9)
    lg.setColor(6/255, 10/255, 18/255, 0.84)
    theme.drawChamferRect("fill", thrX, thrY, threatBadgeW, thrH, sc(5))
    lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.38)
    theme.drawChamferRect("line", thrX, thrY, threatBadgeW, thrH, sc(5))
    local thLbl = theme.utf8Upper(i18n.t("contentUI.threat"))
    if thLbl == "CONTENTUI.THREAT" then thLbl = "AMEAÇA" end
    local thF = theme.font("outfit", fs(7.2), 800)
    lg.setFont(thF); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.94)
    lg.printf(thLbl .. " " .. tostring(curEntry.threat or 1) .. "/5", thrX, thrY + sc(4), threatBadgeW, "center")
    cw.drawStarRow(thrX + sc(17), thrY + sc(22), curEntry.threat or 1, 5, sc(3.8), sc(13), COL_GOLD, 1)

    y = y + stageH + gap

    -- 2. Biometrics Matrix with category-normalized Laser Bars + Tactical Role Bar
    local bioTitle = theme.utf8Upper(i18n.t("contentUI.biometrics"))
    if bioTitle == "CONTENTUI.BIOMETRICS" then bioTitle = "BIOMETRIA DO ESPÉCIME" end
    drawMobileDossierCard(y, bioH, COL_GOLD, "heart", bioTitle, discovered, nil, nil)

    local maxDef = CATEGORY_STAT_MAX[curEntry.category] or CATEGORY_STAT_MAX.HORDE
    local hpRatio = discovered and (curEntry.category == "BOSS" and max(0.16, min(1, sqrt((curEntry.hp or 1) / maxDef.hp))) or max(0.12, min(1, (curEntry.hp or 0) / maxDef.hp))) or 0
    local dmgRatio = discovered and max(0.12, min(1, (curEntry.damage or 0) / maxDef.dmg)) or 0
    local spdRatio = discovered and max(0.12, min(1, (curEntry.speedValue or 0) / maxDef.spd)) or 0

    local bioRows = {
      { icon = "heart", lbl = theme.utf8Upper(i18n.t("contentUI.baseHealth")),    val = discovered and i18n.formatNumber(curEntry.hp or 0) or "???",     ratio = hpRatio,  from = { 179/255, 28/255, 48/255 }, to = COL_RUBY },
      { icon = "sword", lbl = theme.utf8Upper(i18n.t("contentUI.contactDamage")), val = discovered and i18n.formatNumber(curEntry.damage or 0) or "???", ratio = dmgRatio, from = { 198/255, 118/255, 16/255 }, to = COL_GOLD },
      { icon = "boot",  lbl = theme.utf8Upper(i18n.t("contentUI.speed")),         val = discovered and formatSpeed(curEntry) or "???",                   ratio = spdRatio, from = { 9/255, 132/255, 227/255 }, to = COL_CYAN },
    }
    local roleBarH = sc(27)
    local blF = theme.font("outfit", fs(7.9), 800)
    local bvF = theme.font("mono", fs(8.6), 700)
    local rowStep = sc(24)
    local rowsTop = y + sc(35)
    for idx, br in ipairs(bioRows) do
      local ry = rowsTop + (idx - 1) * rowStep
      cw.drawIcon(br.icon, dosX + sc(16), ry + sc(7), sc(10), discovered and br.to or COL_DIM, 1)
      lg.setFont(blF); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], discovered and 0.96 or 0.58)
      lg.print(br.lbl, dosX + sc(26), ry + sc(1))
      lg.setFont(bvF); lg.setColor(discovered and br.to[1] or COL_DIM[1], discovered and br.to[2] or COL_DIM[2], discovered and br.to[3] or COL_DIM[3], 1)
      lg.printf(br.val, dosX + sc(12), ry + sc(0.5), cardW - sc(24), "right")
      csw.drawLaserBar(dosX + sc(12), ry + sc(15), cardW - sc(24), sc(5.5), br.ratio, discovered and br.from or { 0.25, 0.28, 0.34 }, discovered and br.to or { 0.45, 0.48, 0.55 })
    end

    local rlX, rlY, rlW = dosX + sc(11), y + bioH - roleBarH - sc(8), cardW - sc(22)
    lg.setColor(6/255, 10/255, 20/255, 0.84)
    theme.drawChamferRect("fill", rlX, rlY, rlW, roleBarH, sc(5))
    lg.setColor(archCol[1], archCol[2], archCol[3], 0.28)
    theme.drawChamferRect("line", rlX, rlY, rlW, roleBarH, sc(5))
    cw.drawIcon("execute", rlX + sc(13), rlY + roleBarH * 0.5, sc(11), discovered and COL_LAV or COL_DIM, 1)
    lg.setFont(blF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.95)
    lg.print(theme.utf8Upper(i18n.t("contentUI.tacticalRole")), rlX + sc(24), rlY + (roleBarH - blF:getHeight()) * 0.5)
    local roleVal = discovered and i18n.t("creatures." .. curEntry.id .. ".role") or "???"
    local rvF = theme.font("cinzel", fs(9.2), 800)
    printAutoFit(rvF, roleVal, rlX + sc(112), rlY + (roleBarH - rvF:getHeight()) * 0.5, rlW - sc(122), discovered and { 1, 1, 1, 1 } or { COL_DIM[1], COL_DIM[2], COL_DIM[3], 1 }, "right")

    y = y + bioH + gap

    -- 3. Weakness & Tactical Conduct Card
    local tStat = theme.utf8Upper(loreUnlocked and i18n.t("contentUI.revealed") or i18n.t("contentUI.locked"))
    drawMobileDossierCard(y, tacBoxH, COL_CYAN, "sword", i18n.t("contentUI.weaknessTactics"), loreUnlocked, tStat, loreUnlocked and COL_CYAN or COL_RUBY)
    lg.setFont(bodyF)
    lg.setColor(loreUnlocked and 216/255 or COL_DIM[1], loreUnlocked and 226/255 or COL_DIM[2], loreUnlocked and 238/255 or COL_DIM[3], loreUnlocked and 0.98 or 0.95)
    lg.printf(tacText, dosX + sc(13), y + sc(36), cardW - sc(26), "left")
    y = y + tacBoxH + gap

    -- 4. Profane Origins Card (+ Golden Progress Bar when discovered & lore locked)
    local lStat = loreUnlocked and theme.utf8Upper(i18n.t("contentUI.decrypted"))
      or (discovered and (kills .. "/" .. reqKills .. " ABATES") or theme.utf8Upper(i18n.t("contentUI.locked")))
    drawMobileDossierCard(y, loreBoxH, COL_GOLD, "scroll", i18n.t("contentUI.profaneOrigins"), loreUnlocked, lStat, loreUnlocked and COL_GREEN or (discovered and COL_GOLD or COL_RUBY))
    lg.setFont(bodyF)
    lg.setColor(loreUnlocked and 216/255 or COL_DIM[1], loreUnlocked and 226/255 or COL_DIM[2], loreUnlocked and 238/255 or COL_DIM[3], loreUnlocked and 0.98 or 0.95)
    lg.printf(loreText, dosX + sc(13), y + sc(36), cardW - sc(26), "left")
    if discovered and not loreUnlocked then
      csw.drawLaserBar(dosX + sc(13), y + loreBoxH - sc(16), cardW - sc(26), sc(6), max(0.03, min(1, kills / max(1, reqKills))), { 198/255, 118/255, 16/255 }, COL_GOLD)
    end
    y = y + loreBoxH + gap

    -- 5. Arena Echoes Card (clean typographic quotes — ZERO literal *asterisks*!)
    if hasQuotes then
      drawMobileDossierCard(y, qBoxH, COL_LAV, "quote", i18n.t("contentUI.echoes"), loreUnlocked, nil, nil)
      local qy = y + sc(36)
      if loreUnlocked then
        for _, q in ipairs(quotes) do
          local cleaned = cleanQuote(q)
          local _, ql = qF:getWrap(cleaned, cardW - sc(46))
          local qh = max(1, #ql) * qF:getHeight() * 1.14 + sc(10)
          lg.setColor(162/255, 155/255, 254/255, 0.09)
          theme.drawChamferRect("fill", dosX + sc(11), qy, cardW - sc(22), qh, sc(4))
          lg.setColor(archCol[1], archCol[2], archCol[3], 0.72)
          lg.rectangle("fill", dosX + sc(11), qy + 2, 2.5, qh - 4)
          lg.setFont(qF); lg.setColor(COL_QUOTE[1], COL_QUOTE[2], COL_QUOTE[3], 0.98)
          lg.printf(cleaned, dosX + sc(20), qy + sc(5), cardW - sc(40), "left")
          qy = qy + qh + sc(4)
        end
      else
        lg.setColor(1, 1, 1, 0.14)
        lg.rectangle("fill", dosX + sc(11), qy, 2.5, qF:getHeight() + sc(6))
        lg.setFont(qF); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 0.95)
        lg.print(i18n.t("contentUI.sealedEchoes"), dosX + sc(20), qy + sc(3))
      end
    end

    theme.setSafeScissor()
  end

  -- Scroll Affordances: bottom fade scrim + slim translucent cyan scrollbar in dedicated gutter
  if dossierMaxScroll > 4 then
    if dossierScroll < dossierMaxScroll - 6 then
      local fadeH = sc(22)
      vg.push()
      vg.setIdentity()
      GRAD_BOTTOM_FADE.x0, GRAD_BOTTOM_FADE.y0 = dosX, dosY + dosH - fadeH
      GRAD_BOTTOM_FADE.x1, GRAD_BOTTOM_FADE.y1 = dosX, dosY + dosH
      vg.setFillGradient(GRAD_BOTTOM_FADE)
      vg.fillRect(dosX, dosY + dosH - fadeH, cardW, fadeH)
      vg.setFillGradient(nil)
      vg.pop()
    end
    local sbW = max(2, sc(3))
    local sbX = dosX + dosW - sbW
    local sbTrackY = dosY + sc(4)
    local sbTrackH = dosH - sc(8)
    local thumbRatio = max(0.14, min(1, dosH / max(1, totalContentH)))
    local thumbH = sbTrackH * thumbRatio
    local thumbY = sbTrackY + (dossierScroll / max(1, dossierMaxScroll)) * (sbTrackH - thumbH)
    lg.setColor(1, 1, 1, 0.08)
    lg.rectangle("fill", sbX, sbTrackY, sbW, sbTrackH, sbW * 0.5, sbW * 0.5)
    lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.62)
    lg.rectangle("fill", sbX, thumbY, sbW, thumbH, sbW * 0.5, sbW * 0.5)
  end
end

-- ============================================================================
-- DISPATCH & INPUT
-- ============================================================================

function M.draw(viewW, viewH)
  if viewW < 720 then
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
  if inRect(listBox, x, y) then
    pointerMode = "list"
  elseif isMobileList and stageBox.w > 0 and inRect(stageBox, x, y) then
    pointerMode = "stage_pending"
  elseif inRect(dossierBox, x, y) then
    pointerMode = "dossier"
  else
    pointerMode = nil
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
    stepSpecimen(stageSwipeDx < 0 and 1 or -1)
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
  if inRect(dossierBox, lastMouseX, lastMouseY) then
    dossierScroll = max(0, min(dossierMaxScroll, dossierScroll - dy * 38))
  else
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
    closeBestiary()
    return true
  elseif key == "up" or key == "w" then
    stepSpecimen(-1)
    return true
  elseif key == "down" or key == "s" then
    stepSpecimen(1)
    return true
  elseif key == "tab" or key == "right" or key == "d" then
    stepCategory(1)
    return true
  elseif key == "left" or key == "a" then
    stepCategory(-1)
    return true
  elseif key == "r" then
    previewFacing = -previewFacing
    audio.play("click", 0.45, { noJitter = true })
    return true
  end
  return false
end

return M
