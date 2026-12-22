-- Bestiário das Trevas (1:1 HTML5 parity)
-- 45 creatures across 4 tabs + 2-layer specimen pedestal + horned silhouette + 3 themed cards.

local lg = love.graphics
local theme = require("src.ui.theme")
local widgets = require("src.ui.widgets")
local i18n = require("src.core.i18n")
local progression = require("src.systems.progression")
local csw = require("src.ui.screens.charSelectWidgets")
local cw = require("src.ui.screens.codexWidgets")
local vg = require("src.render.vg")

local M = {}

local max = math.max
local min = math.min
local abs = math.abs
local floor = math.floor

-- Real HTML5 category palette (bestiaryModal.js:180-192 & bestiary.css:317-339, 501-517)
local CAT_COLORS = {
  BOSS     = { 192/255, 132/255, 252/255 }, -- #c084fc
  MINIBOSS = { 255/255, 209/255, 102/255 }, -- #ffd166
  HORDE    = { 46/255,  204/255, 113/255 }, -- #2ecc71
  UNKNOWN  = { 255/255, 118/255, 117/255 }, -- #ff7675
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
local selectedId = "ZOMBIE"
local listScroll, listMaxScroll = 0, 0
local dossierScroll, dossierMaxScroll = 0, 0
local scrollToSelected = false
local clock = 0
local deterministicTime = nil
local lastMouseX, lastMouseY = 0, 0
local listBox = { x = 0, y = 0, w = 200, h = 200 }
local dossierBox = { x = 0, y = 0, w = 200, h = 200 }
local listTouchId = nil
local listTouchLastX, listTouchLastY = 0, 0
local listDragMoved = 0
local isMobileList = false
local onCloseCb = nil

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

function M.open(defaultId)
  progression.markAllBestiarySeen()
  listScroll = 0
  dossierScroll = 0
  if defaultId then
    selectedId = defaultId
    scrollToSelected = true
  else
    local entries = progression.getBestiaryEntries()
    if entries[1] then selectedId = entries[1].id end
  end
end

function M.selectCreature(id)
  selectedId = id
  dossierScroll = 0
  scrollToSelected = true
end

function M.setCategory(cat)
  activeCategory = cat or "ALL"
  listScroll = 0
  dossierScroll = 0
  scrollToSelected = true
end

function M.update(dt)
  if deterministicTime == nil then
    clock = clock + dt
  end
end

local function filteredEntries()
  local all = progression.getBestiaryEntries()
  if activeCategory == "ALL" then return all end
  local out = {}
  for _, e in ipairs(all) do
    if e.category == activeCategory then
      out[#out + 1] = e
    end
  end
  return out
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

local function inRect(r, x, y)
  return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function M.draw(viewW, viewH)
  local tm = curClock()
  local isMobile = (viewW < 720)
  local allEntries = progression.getBestiaryEntries()
  local totalCount = #allEntries
  local discCount = progression.getDiscoveredBestiaryCount()
  local totalKills = progression.getTotalBestiaryKills()
  local pct = floor((discCount / max(1, totalCount)) * 100 + 0.5)

  -- 1. Cached cosmic backdrop + celestial veil
  cw.drawCodexBackdrop(viewW, viewH, "bestiary")

  local padX = isMobile and 8 or 12
  local stageW = min(viewW - padX * 2, 1216)
  local stageX = floor((viewW - stageW) * 0.5)

  -- 2. Monumental Header
  local curY = isMobile and 6 or 9
  local eyTxt = i18n.t("contentUI.bestiaryEyebrow"):upper()
  local eyF = theme.font("cinzel", isMobile and 7.2 or 9.2, 800)
  local lineW = isMobile and 18 or 42
  local eyTotalW = min(stageW, lineW * 2 + 16 + eyF:getWidth(eyTxt))
  local eyX = (viewW - eyTotalW) * 0.5
  csw.drawFadeRule(eyX, curY + eyF:getHeight() * 0.5, lineW, COL_CYAN, "left_to_right", 0.55)
  lg.setFont(eyF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.96)
  lg.printf(eyTxt, eyX + lineW + 8, curY, max(20, eyTotalW - lineW * 2 - 16), "center")
  csw.drawFadeRule(eyX + eyTotalW - lineW, curY + eyF:getHeight() * 0.5, lineW, COL_CYAN, "right_to_left", 0.55)
  curY = curY + eyF:getHeight() + (isMobile and 2 or 3)

  local titleTxt = i18n.t("contentUI.darkBestiary"):upper()
  local titleF = theme.font("deco", isMobile and 16 or 22, 900)
  lg.setFont(titleF)
  lg.setColor(0, 0, 0, 0.90)
  lg.printf(titleTxt, 2, curY + 2.5, viewW, "center")
  lg.setColor(9/255, 132/255, 227/255, 0.36)
  lg.printf(titleTxt, -1, curY - 0.5, viewW, "center")
  lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.44)
  lg.printf(titleTxt, 1, curY + 0.5, viewW, "center")
  lg.setColor(1, 1, 1, 1)
  lg.printf(titleTxt, 0, curY, viewW, "center")
  curY = curY + titleF:getHeight() + 1

  if not isMobile then
    local subF = theme.font("outfit", 10.5, 400)
    lg.setFont(subF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
    lg.printf(i18n.t("contentUI.bestiarySubtitle"), 0, curY, viewW, "center")
    curY = curY + subF:getHeight() + 4
  else
    curY = curY + 3
  end

  -- 3 Global Meta Chips
  local chipH = isMobile and 19 or 22
  local chipGap = isMobile and 5 or 8
  local clF = theme.font("outfit", isMobile and 6.8 or 7.8, 800)
  local cvF = theme.font("cinzel", isMobile and 8.5 or 10.6, 800)
  local chips = {
    { lbl = i18n.t("contentUI.catalogued"):upper(), val = discCount .. " / " .. totalCount, col = COL_CYAN, icon = nil },
    { lbl = i18n.t("contentUI.totalKills"):upper(), val = i18n.formatNumber(totalKills), col = COL_GOLD, icon = "star5" },
    { lbl = i18n.t("contentUI.completion"):upper(), val = pct .. "%", col = COL_PURPLE, icon = nil },
  }
  local totalChipsW = 0
  local cws = {}
  for i, ch in ipairs(chips) do
    local iw = ch.icon and 15 or 0
    local w = 10 + iw + clF:getWidth(ch.lbl) + 5 + cvF:getWidth(ch.val) + 10
    cws[i] = w
    totalChipsW = totalChipsW + w + (i < #chips and chipGap or 0)
  end
  local cx = (viewW - totalChipsW) * 0.5
  for i, ch in ipairs(chips) do
    local w = cws[i]
    cw.drawChamferPanel(cx, curY, w, chipH, 6, { 8/255, 14/255, 28/255, 0.88 }, { COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.30 }, 1, nil)
    local tx = cx + 10
    if ch.icon then
      cw.drawIcon(ch.icon, tx + 5, curY + chipH * 0.5, 10.5, ch.col, 1)
      tx = tx + 15
    end
    lg.setFont(clF); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
    lg.print(ch.lbl, tx, curY + (chipH - clF:getHeight()) * 0.5 + 0.5)
    lg.setFont(cvF); lg.setColor(ch.col[1], ch.col[2], ch.col[3], 1)
    lg.print(ch.val, tx + clF:getWidth(ch.lbl) + 5, curY + (chipH - cvF:getHeight()) * 0.5)
    cx = cx + w + chipGap
  end
  curY = curY + chipH + (isMobile and 5 or 7)

  -- 3. Segmented Category Tabs Bar (4 tabs)
  local hordeN, miniN, bossN = 0, 0, 0
  for _, e in ipairs(allEntries) do
    if e.category == "HORDE" then hordeN = hordeN + 1
    elseif e.category == "MINIBOSS" then miniN = miniN + 1
    elseif e.category == "BOSS" then bossN = bossN + 1 end
  end
  local tabDefs = {
    { id = "ALL",      lbl = i18n.t("contentUI.allCreatures",  { value1 = totalCount }):upper() },
    { id = "HORDE",    lbl = i18n.t("contentUI.hordes",        { value1 = hordeN }):upper() },
    { id = "MINIBOSS", lbl = i18n.t("contentUI.minibosses",    { value1 = miniN }):upper() },
    { id = "BOSS",     lbl = i18n.t("contentUI.supremeBosses", { value1 = bossN }):upper() },
  }
  local tabH = isMobile and 24 or 28
  local tabPad, tGap = 3, 4
  local tabF = theme.font("cinzel", isMobile and 6.8 or 9.2, 800)
  local tws, barInnerW = {}, 0
  if isMobile then
    local each = floor((stageW - tabPad * 2 - tGap * 3) / 4)
    for i = 1, 4 do tws[i] = each end
    barInnerW = each * 4 + tGap * 3
  else
    for i, td in ipairs(tabDefs) do
      local w = 12 + 5 + 5 + tabF:getWidth(td.lbl) + 12
      tws[i] = w
      barInnerW = barInnerW + w + (i < 4 and tGap or 0)
    end
  end
  local barW = barInnerW + tabPad * 2
  local barX = (viewW - barW) * 0.5
  lg.setColor(4/255, 8/255, 18/255, 0.80)
  lg.rectangle("fill", barX, curY, barW, tabH, 8, 8)
  lg.setColor(0, 245/255, 212/255, 0.22)
  lg.setLineWidth(1.1)
  lg.rectangle("line", barX, curY, barW, tabH, 8, 8)
  lg.setLineWidth(1)

  local tx = barX + tabPad
  for i, td in ipairs(tabDefs) do
    local tw = tws[i]
    local isAct = (activeCategory == td.id)
    local hit = widgets.registerRect("best_tab_" .. td.id, tx, curY + tabPad, tw, tabH - tabPad * 2, function()
      activeCategory = td.id
      listScroll = 0
      dossierScroll = 0
    end)
    if isAct then
      cw.fillLinearRoundRect(tx, curY + tabPad, tw, tabH - tabPad * 2, 6, cw.GRAD_TAB_BEST)
      lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.54)
      lg.setLineWidth(1.1)
      lg.rectangle("line", tx, curY + tabPad, tw, tabH - tabPad * 2, 6, 6)
      lg.setLineWidth(1)
    elseif hit.hovered then
      lg.setColor(1, 1, 1, 0.05)
      lg.rectangle("fill", tx, curY + tabPad, tw, tabH - tabPad * 2, 6, 6)
    end
    local tc = isAct and COL_CYAN or (hit.hovered and COL_SLATE or COL_DIM)
    local cwInner = (isMobile and 0 or 10) + tabF:getWidth(td.lbl)
    local sx = tx + max(2, (tw - cwInner) * 0.5)
    local cy = curY + tabH * 0.5
    if not isMobile then
      if isAct then
        lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.35)
        lg.circle("fill", sx + 2.2, cy, 4.2, 12)
      end
      lg.setColor(isAct and COL_CYAN[1] or 1, isAct and COL_CYAN[2] or 1, isAct and COL_CYAN[3] or 1, isAct and 1 or 0.22)
      lg.circle("fill", sx + 2.2, cy, 2.2, 12)
      sx = sx + 10
    end
    lg.setFont(tabF); lg.setColor(tc[1], tc[2], tc[3], 1)
    lg.print(td.lbl, sx, cy - tabF:getHeight() * 0.5)
    tx = tx + tw + tGap
  end
  curY = curY + tabH + (isMobile and 5 or 8)

  -- 4. Bento Grid (2 Pillars Desktop / Stacked Mobile)
  local footerH = isMobile and 34 or 36
  local bodyH = viewH - curY - footerH - (isMobile and 11 or 16)
  local list = filteredEntries()
  local curEntry = nil
  for _, e in ipairs(list) do
    if e.id == selectedId then curEntry = e; break end
  end
  if not curEntry and list[1] then
    curEntry = list[1]
    selectedId = curEntry.id
  end

  local rosX, rosY, rosW, rosH
  local dosX, dosY, dosW, dosH
  isMobileList = isMobile
  if isMobile then
    rosX, rosY, rosW, rosH = stageX, curY, stageW, 64
    dosX, dosY, dosW, dosH = stageX, curY + 70, stageW, bodyH - 70
  else
    rosW = floor(stageW * 0.41)
    rosX, rosY, rosH = stageX, curY, bodyH
    dosX, dosY, dosW, dosH = stageX + rosW + 10, curY, stageW - rosW - 10, bodyH
  end
  listBox.x, listBox.y, listBox.w, listBox.h = rosX, rosY, rosW, rosH
  dossierBox.x, dossierBox.y, dossierBox.w, dossierBox.h = dosX, dosY, dosW, dosH

  local pPadX = isMobile and 8 or 12
  local pPadY = isMobile and 6 or 9
  local pHdrH = isMobile and 18 or 24

  -- PILAR 1: ROL DE ESPÉCIMES
  cw.fillGradRoundRect(rosX, rosY, rosW, rosH, 12, cw.GRAD_PILLAR_BEST, rosX + rosW * 0.5, rosY + rosH * 0.15, 0, rosX + rosW * 0.5, rosY + rosH * 0.15, max(rosW, rosH) * 0.78)
  lg.setColor(0, 245/255, 212/255, 0.25)
  lg.setLineWidth(1.2)
  lg.rectangle("line", rosX, rosY, rosW, rosH, 12, 12)
  lg.setLineWidth(1)

  if isMobile then
    local cwItem, cGap = 112, 6
    listMaxScroll = max(0, #list * (cwItem + cGap) - (rosW - 16))
    listScroll = max(0, min(listScroll, listMaxScroll))
    if theme.setSafeScissor(rosX + 4, rosY + 4, rosW - 8, rosH - 8) then
      local nf = theme.font("outfit", 8.8, 800)
      for idx, e in ipairs(list) do
        local ex = rosX + 8 + (idx - 1) * (cwItem + cGap) - listScroll
        if ex + cwItem >= rosX + 4 and ex <= rosX + rosW - 4 then
          local disc = progression.isCreatureDiscovered(e.id)
          local isSel = (e.id == selectedId)
          local ec = entryHexColor(e, disc)
          local hit = widgets.registerRect("m_best_" .. e.id, ex, rosY + 8, cwItem, rosH - 16, function()
            if listDragMoved <= 10 then selectedId = e.id; dossierScroll = 0 end
          end)
          lg.setColor(isSel and 0 or 12/255, isSel and 60/255 or 18/255, isSel and 65/255 or 34/255, 0.88)
          lg.rectangle("fill", ex, rosY + 8, cwItem, rosH - 16, 7, 7)
          lg.setColor(isSel and COL_CYAN[1] or ec[1], isSel and COL_CYAN[2] or ec[2], isSel and COL_CYAN[3] or ec[3], isSel and 0.95 or 0.35)
          lg.rectangle("line", ex, rosY + 8, cwItem, rosH - 16, 7, 7)
          local nm = disc and i18n.t("creatures." .. e.id .. ".name") or "???"
          lg.setFont(nf); lg.setColor(disc and ec[1] or COL_MUTED[1], disc and ec[2] or COL_MUTED[2], disc and ec[3] or COL_MUTED[3], 1)
          lg.printf(nm, ex + 4, rosY + 18, cwItem - 8, "center")
          cw.drawStarRow(ex + cwItem * 0.5 - ((e.threat or 1) - 1) * 4.5, rosY + 42, e.threat or 1, e.threat or 1, 3.0, 9, COL_GOLD, 0.9)
        end
      end
      theme.setSafeScissor()
    end
  else
    -- Desktop Pillar 1 Header
    local phF = theme.font("cinzel", 10.0, 800)
    lg.setFont(phF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
    lg.print(i18n.t("contentUI.specimenRoster"):upper(), rosX + pPadX, rosY + pPadY + (pHdrH - phF:getHeight()) * 0.5 - 2)
    local fTxt = tabDefs[1].lbl
    for _, td in ipairs(tabDefs) do if td.id == activeCategory then fTxt = td.lbl; break end end
    local bf = theme.font("outfit", 8.8, 800)
    local bw = bf:getWidth(fTxt) + 14
    lg.setColor(0, 245/255, 212/255, 0.14)
    lg.rectangle("fill", rosX + rosW - pPadX - bw, rosY + pPadY + 1, bw, 18, 4, 4)
    lg.setColor(0, 245/255, 212/255, 0.36)
    lg.rectangle("line", rosX + rosW - pPadX - bw, rosY + pPadY + 1, bw, 18, 4, 4)
    lg.setFont(bf); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
    lg.printf(fTxt, rosX + rosW - pPadX - bw, rosY + pPadY + 1 + (18 - bf:getHeight()) * 0.5, bw, "center")
    lg.setColor(0, 245/255, 212/255, 0.18)
    lg.setLineWidth(1.5)
    lg.line(rosX + pPadX, rosY + pPadY + pHdrH, rosX + rosW - pPadX, rosY + pPadY + pHdrH)
    lg.setLineWidth(1)

    local lx, ly = rosX + pPadX, rosY + pPadY + pHdrH + 6
    local lw, lh = rosW - pPadX * 2, rosH - pPadY * 2 - pHdrH - 6
    local rowH, gap = 46, 5
    local totalH = #list * (rowH + gap) - gap
    listMaxScroll = max(0, totalH - lh)

    if scrollToSelected and curEntry then
      for idx, e in ipairs(list) do
        if e.id == curEntry.id then
          local topE = (idx - 1) * (rowH + gap)
          listScroll = max(0, min(listMaxScroll, topE - lh * 0.35))
          break
        end
      end
      scrollToSelected = false
    end
    listScroll = max(0, min(listMaxScroll, listScroll))

    if theme.setSafeScissor(lx - 1, ly, lw + 2, lh) then
      local nameF = theme.font("cinzel", 10.6, 800)
      local unkF  = theme.font("italic", 10.6, 700)
      local subF  = theme.font("outfit", 8.5, 400)
      local pillF = theme.font("outfit", 7.2, 800)
      local cardW = lw - 7

      for idx, e in ipairs(list) do
        local ry = ly + (idx - 1) * (rowH + gap) - listScroll
        if ry + rowH >= ly - 2 and ry <= ly + lh + 2 then
          local disc = progression.isCreatureDiscovered(e.id)
          local kills = progression.getCreatureKills(e.id)
          local isSel = (e.id == selectedId)
          local ec = entryHexColor(e, disc)
          local cCol = catColor(e.category)

          local hy1, hy2 = max(ly, ry), min(ly + lh, ry + rowH)
          local hit = (hy2 > hy1) and widgets.registerRect("best_row_" .. e.id, lx, hy1, cardW, hy2 - hy1, function()
            if listDragMoved <= 10 then selectedId = e.id; dossierScroll = 0 end
          end) or { hovered = false }

          -- Card fill + border
          if isSel then
            cw.fillLinearRoundRect(lx, ry, cardW, rowH, 7, cw.GRAD_CARD_BEST_ACT)
            lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.96)
            lg.setLineWidth(1.2)
            lg.rectangle("line", lx, ry, cardW, rowH, 7, 7)
            -- Active left edge bar
            lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
            lg.rectangle("fill", lx, ry + 2, 3.2, rowH - 4, 1.5, 1.5)
          elseif not disc then
            lg.setColor(10/255, 12/255, 18/255, 0.62)
            lg.rectangle("fill", lx, ry, cardW, rowH, 7, 7)
            vg.push(); vg.setIdentity()
            vg.setLineDash({ 4, 3 }); vg.setLineDashOffset(0)
            vg.setStrokeColor(255/255, 71/255, 87/255, hit.hovered and 0.58 or 0.30)
            vg.setLineWidth(1.0)
            vg.roundRect("line", lx + 0.5, ry + 0.5, cardW - 1, rowH - 1, 7)
            vg.setLineDash(nil); vg.pop()
          else
            lg.setColor(hit.hovered and 18/255 or 12/255, hit.hovered and 28/255 or 18/255, hit.hovered and 54/255 or 34/255, 0.72)
            lg.rectangle("fill", lx, ry, cardW, rowH, 7, 7)
            lg.setColor(hit.hovered and COL_CYAN[1] or 1, hit.hovered and COL_CYAN[2] or 1, hit.hovered and COL_CYAN[3] or 1, hit.hovered and 0.44 or 0.08)
            lg.setLineWidth(1.0)
            lg.rectangle("line", lx, ry, cardW, rowH, 7, 7)
          end
          lg.setLineWidth(1)

          local cardA = (not disc and not isSel) and 0.72 or 1.0
          -- Avatar 32x32
          local ax, ay = lx + 9, ry + (rowH - 32) * 0.5
          lg.setColor(4/255, 6/255, 12/255, 0.85)
          lg.rectangle("fill", ax, ay, 32, 32, 6, 6)
          lg.setColor(ec[1], ec[2], ec[3], (disc and 0.72 or 0.42) * cardA)
          lg.setLineWidth(1.4)
          lg.rectangle("line", ax, ay, 32, 32, 6, 6)
          lg.setLineWidth(1)
          if disc then
            cw.drawIcon(catIcon(e.category), ax + 16, ay + 16, 15, cCol, cardA)
          else
            cw.drawIcon("lock", ax + 16, ay + 16, 13, COL_RUBY, 0.92)
          end

          -- Category pill (top-right)
          local cLbl = catBadgeText(e.category):upper()
          local cpW = pillF:getWidth(cLbl) + 10
          local cpX = lx + cardW - cpW - 9
          local cpY = ry + 7
          lg.setColor(cCol[1], cCol[2], cCol[3], 0.16)
          lg.rectangle("fill", cpX, cpY, cpW, 13, 3, 3)
          lg.setColor(cCol[1], cCol[2], cCol[3], 0.42)
          lg.rectangle("line", cpX, cpY, cpW, 13, 3, 3)
          lg.setFont(pillF); lg.setColor(cCol[1], cCol[2], cCol[3], 1)
          lg.printf(cLbl, cpX, cpY + (13 - pillF:getHeight()) * 0.5, cpW, "center")

          -- Name (entry.color if discovered, italic ??? if locked)
          local infoX = ax + 40
          if disc then
            lg.setFont(nameF); lg.setColor(ec[1], ec[2], ec[3], cardA)
            lg.print(i18n.t("creatures." .. e.id .. ".name"), infoX, ry + 7)
          else
            lg.setFont(unkF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.90)
            lg.print("???", infoX, ry + 7)
          end

          -- Kills / Uncatalogued & Threat stars
          local subStr = disc and i18n.t("bestiary.kills", { count = kills }) or i18n.t("contentUI.uncatalogued")
          lg.setFont(subF); lg.setColor(140/255, 148/255, 168/255, cardA)
          lg.print(subStr, infoX, ry + 26)
          local thr = e.threat or 1
          cw.drawStarRow(lx + cardW - 12 - (thr - 1) * 9.5, ry + 31, thr, thr, 3.6, 9.5, COL_GOLD, 0.95 * cardA)
        end
      end

      -- Slim cyan scrollbar
      if listMaxScroll > 0 then
        local sbH = max(28, (lh - 4) * (lh / totalH))
        local sbY = ly + 2 + (listScroll / listMaxScroll) * (lh - 4 - sbH)
        lg.setColor(0, 245/255, 212/255, 0.36)
        lg.rectangle("fill", lx + lw - 3, sbY, 3.5, sbH, 1.5, 1.5)
      end
      theme.setSafeScissor()
    end
  end

  -- PILAR 2: DOSSIÊ DO ESPÉCIME
  if curEntry then
    local discovered = progression.isCreatureDiscovered(curEntry.id)
    local loreUnlocked = progression.isCreatureLoreUnlocked(curEntry)
    local kills = progression.getCreatureKills(curEntry.id)
    local reqKills = (curEntry.category == "HORDE") and 10 or 1
    local ec = entryHexColor(curEntry, discovered)
    local cCol = catColor(curEntry.category)

    cw.fillGradRoundRect(dosX, dosY, dosW, dosH, 12, cw.GRAD_PILLAR_BEST, dosX + dosW * 0.5, dosY + dosH * 0.15, 0, dosX + dosW * 0.5, dosY + dosH * 0.15, max(dosW, dosH) * 0.78)
    lg.setColor(0, 245/255, 212/255, 0.25)
    lg.setLineWidth(1.2)
    lg.rectangle("line", dosX, dosY, dosW, dosH, 12, 12)
    lg.setLineWidth(1)

    -- Pillar 2 Header
    local phF = theme.font("cinzel", isMobile and 8.0 or 10.0, 800)
    lg.setFont(phF); lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
    lg.print(i18n.t("contentUI.specimenDossier"):upper(), dosX + pPadX, dosY + pPadY + (pHdrH - phF:getHeight()) * 0.5 - 2)

    local archCol = discovered and cCol or COL_RUBY
    local archTxt = catFullBadgeText(curEntry.category, discovered):upper()
    local af = theme.font("cinzel", isMobile and 7.2 or 8.5, 800)
    local awW = af:getWidth(archTxt) + 16
    local awH = isMobile and 15 or 18
    local awX = dosX + dosW - pPadX - awW
    local awY = dosY + pPadY + (pHdrH - awH) * 0.5 - 2
    cw.drawChamferPanel(awX, awY, awW, awH, 4, { archCol[1], archCol[2], archCol[3], 0.15 }, { archCol[1], archCol[2], archCol[3], 0.45 }, 1, nil)
    lg.setFont(af); lg.setColor(archCol[1], archCol[2], archCol[3], 1)
    lg.printf(archTxt, awX, awY + (awH - af:getHeight()) * 0.5, awW, "center")

    lg.setColor(0, 245/255, 212/255, 0.18)
    lg.setLineWidth(1.5)
    lg.line(dosX + pPadX, dosY + pPadY + pHdrH, dosX + dosW - pPadX, dosY + pPadY + pHdrH)
    lg.setLineWidth(1)

    local dx = dosX + pPadX
    local dy = dosY + pPadY + pHdrH + (isMobile and 5 or 7)
    local dw = dosW - pPadX * 2
    local dh = dosH - pPadY * 2 - pHdrH - (isMobile and 5 or 7)

    -- Compute heights for smooth scrolling
    local pedH = isMobile and 120 or 146
    local idH = isMobile and 38 or 42
    local bioH = isMobile and 88 or 44
    local loreText = loreUnlocked and i18n.t("creatures." .. curEntry.id .. ".microLore")
      or (discovered and i18n.t("contentUI.remainingLore", { count = max(1, reqKills - kills) }) or i18n.t("contentUI.unknownCreature"))
    local tacText = loreUnlocked and i18n.t("creatures." .. curEntry.id .. ".tactics") or i18n.t("contentUI.unknownWeakness")
    local boxF = theme.font("outfit", isMobile and 9.5 or 10.5, 400)
    local _, lLines = boxF:getWrap(loreText, dw - 24)
    local _, tLines = boxF:getWrap(tacText, dw - 24)
    local loreBoxH = 26 + max(1, #lLines) * boxF:getHeight() + 8
    local tacBoxH = 26 + max(1, #tLines) * boxF:getHeight() + 8

    local quotes = collectQuotes(curEntry.id)
    local hasQuotes = (#quotes > 0)
    local qF = theme.font("italic", isMobile and 9.2 or 10.0, 400)
    local qItemsH = 0
    if hasQuotes then
      if loreUnlocked then
        for _, q in ipairs(quotes) do
          local _, ql = qF:getWrap(q, dw - 38)
          qItemsH = qItemsH + max(1, #ql) * qF:getHeight() + 9 + 4
        end
      else
        qItemsH = qF:getHeight() + 10
      end
    end
    local qBoxH = hasQuotes and (26 + qItemsH + 6) or 0
    local gap = 7
    local totalDosH = pedH + gap + idH + gap + bioH + gap + loreBoxH + gap + tacBoxH + (hasQuotes and (gap + qBoxH) or 0) + 4
    dossierMaxScroll = max(0, totalDosH - dh)
    dossierScroll = max(0, min(dossierMaxScroll, dossierScroll))

    if theme.setSafeScissor(dx - 1, dy, dw + 2, dh) then
      local y = dy - dossierScroll

      -- 1. Pedestal Viewport + Overlay Pills
      cw.drawBestiaryPedestal(dx, y, dw, pedH, curEntry, discovered, tm, i18n.t("contentUI.uncataloguedTitle"))

      local catPillTxt = (curEntry.category == "BOSS") and i18n.t("contentUI.supremeBoss")
        or ((curEntry.category == "MINIBOSS") and i18n.t("contentUI.miniboss") or i18n.t("contentUI.swarmHorde"))
      local cpF = theme.font("cinzel", 7.8, 800)
      local cpW = 10 + 14 + cpF:getWidth(catPillTxt) + 8
      cw.drawChamferPanel(dx + 8, y + 7, cpW, 18, 4, { 6/255, 10/255, 18/255, 0.88 }, { ec[1], ec[2], ec[3], 0.90 }, 1, nil)
      cw.drawIcon(catIcon(curEntry.category), dx + 17, y + 16, 10.5, cCol, 1)
      lg.setFont(cpF); lg.setColor(ec[1], ec[2], ec[3], 1)
      lg.print(catPillTxt, dx + 26, y + 7 + (18 - cpF:getHeight()) * 0.5)

      local kpTxt = discovered and i18n.t("bestiary.kills", { count = kills }) or i18n.t("contentUI.uncataloguedTitle")
      local kpCol = discovered and COL_GOLD or COL_RUBY
      local kpF = theme.font("outfit", 8.5, 800)
      local kpW = 10 + 14 + kpF:getWidth(kpTxt) + 8
      local kpX = dx + dw - kpW - 8
      cw.drawChamferPanel(kpX, y + 7, kpW, 18, 4, { 6/255, 10/255, 18/255, 0.88 }, { 255/255, 209/255, 102/255, 0.38 }, 1, nil)
      cw.drawIcon(discovered and "wave_swords" or "lock", kpX + 10, y + 16, 10.5, discovered and COL_CYAN or COL_RUBY, 1)
      lg.setFont(kpF); lg.setColor(kpCol[1], kpCol[2], kpCol[3], 1)
      lg.print(kpTxt, kpX + 19, y + 7 + (18 - kpF:getHeight()) * 0.5)
      y = y + pedH + gap

      -- 2. Monumental Identity + 5-star threat badge
      local dName = discovered and i18n.t("creatures." .. curEntry.id .. ".name"):upper() or "???"
      local dTitle = discovered and i18n.t("creatures." .. curEntry.id .. ".title") or i18n.t("contentUI.hiddenSpecimen")
      local nmF = theme.font("deco", isMobile and 15 or 19, 900)
      lg.setFont(nmF)
      lg.setColor(0, 0, 0, 0.88); lg.print(dName, dx + 2, y + 2)
      lg.setColor(ec[1], ec[2], ec[3], 0.35); lg.print(dName, dx + 0.8, y + 0.8)
      lg.setColor(ec[1], ec[2], ec[3], 1); lg.print(dName, dx, y)

      local sbW, sbH = 74, 21
      lg.setColor(255/255, 209/255, 102/255, 0.12)
      lg.rectangle("fill", dx + dw - sbW, y + 1, sbW, sbH, 5, 5)
      lg.setColor(255/255, 209/255, 102/255, 0.38)
      lg.rectangle("line", dx + dw - sbW, y + 1, sbW, sbH, 5, 5)
      cw.drawStarRow(dx + dw - sbW + 11, y + 11.5, curEntry.threat or 1, 5, 4.4, 13, COL_GOLD, 1)

      local tiF = theme.font("italic", isMobile and 9.5 or 10.5, 400)
      lg.setFont(tiF); lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
      lg.print(dTitle, dx, y + nmF:getHeight() + 1)
      y = y + idH + gap

      -- 3. 4 Biometrics Cards
      local bios = {
        { icon = "heart",   icCol = COL_RUBY,   lbl = i18n.t("contentUI.baseHealth"),    val = discovered and i18n.formatNumber(curEntry.hp or 0) or "???",     vCol = COL_RUBY },
        { icon = "sword",   icCol = COL_GOLD,   lbl = i18n.t("contentUI.contactDamage"), val = discovered and i18n.formatNumber(curEntry.damage or 0) or "???", vCol = COL_GOLD },
        { icon = "boot",    icCol = COL_CYAN,   lbl = i18n.t("contentUI.speed"),         val = discovered and formatSpeed(curEntry) or "???",                   vCol = COL_CYAN },
        { icon = "execute", icCol = COL_LAV,    lbl = i18n.t("contentUI.tacticalRole"),  val = discovered and i18n.t("creatures." .. curEntry.id .. ".role") or "???", vCol = COL_PURPLE },
      }
      local cols = isMobile and 2 or 4
      local bgap = 5
      local bW = (dw - (cols - 1) * bgap) / cols
      local bH = 42
      local blF = theme.font("outfit", 7.6, 800)
      local bvF = theme.font("outfit", isMobile and 10.0 or 11.0, 800)
      for idx, b in ipairs(bios) do
        local ci = (idx - 1) % cols
        local ri = floor((idx - 1) / cols)
        local bx = dx + ci * (bW + bgap)
        local by = y + ri * (bH + 5)
        lg.setColor(12/255, 18/255, 34/255, 0.72)
        lg.rectangle("fill", bx, by, bW, bH, 6, 6)
        lg.setColor(1, 1, 1, 0.08)
        lg.rectangle("line", bx, by, bW, bH, 6, 6)
        cw.drawIcon(b.icon, bx + 12, by + 11, 10.5, b.icCol, 1)
        lg.setFont(blF); lg.setColor(140/255, 148/255, 168/255, 1)
        lg.print(b.lbl:upper(), bx + 20, by + 6)
        lg.setFont(bvF); lg.setColor(b.vCol[1], b.vCol[2], b.vCol[3], 1)
        lg.printf(tostring(b.val), bx + 8, by + 20, bW - 14, "left")
      end
      y = y + bioH + gap

      -- 4. Card 1: CRÔNICA DE ORIGEM PROFANA
      local function drawThemedBox(boxY, boxH, borderCol, iconKind, iconCol, titleStr, statusOk, statusTxt, bodyTxt, bodyCol, bodyItalic)
        lg.setColor(loreUnlocked and 14/255 or 10/255, loreUnlocked and 18/255 or 12/255, loreUnlocked and 30/255 or 18/255, loreUnlocked and 0.78 or 0.56)
        lg.rectangle("fill", dx, boxY, dw, boxH, 7, 7)
        lg.setColor(loreUnlocked and borderCol[1] or 1, loreUnlocked and borderCol[2] or 1, loreUnlocked and borderCol[3] or 1, loreUnlocked and 0.28 or 0.09)
        lg.rectangle("line", dx, boxY, dw, boxH, 7, 7)
        cw.drawIcon(iconKind, dx + 16, boxY + 13, 12, iconCol, 1)
        local hf = theme.font("cinzel", 8.8, 800)
        lg.setFont(hf); lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
        lg.print(titleStr:upper(), dx + 27, boxY + 8)
        if statusTxt then
          local sf = theme.font("outfit", 8.0, 800)
          local sc = statusOk and COL_CYAN or COL_RUBY
          local tw = sf:getWidth(statusTxt)
          cw.drawIcon(statusOk and (iconKind == "sword" and "sparkle" or "check") or "lock", dx + dw - tw - 18, boxY + 13, 9.5, statusOk and (iconKind == "sword" and COL_CYAN or COL_GREEN) or COL_RUBY, 1)
          lg.setFont(sf); lg.setColor(sc[1], sc[2], sc[3], 1)
          lg.print(statusTxt, dx + dw - tw - 10, boxY + 8)
        end
        lg.setColor(1, 1, 1, 0.07)
        lg.line(dx + 10, boxY + 23, dx + dw - 10, boxY + 23)
        if bodyTxt then
          local bf2 = bodyItalic and theme.font("italic", isMobile and 9.5 or 10.5, 400) or boxF
          lg.setFont(bf2); lg.setColor(bodyCol[1], bodyCol[2], bodyCol[3], 1)
          lg.printf(bodyTxt, dx + 11, boxY + 28, dw - 22, "left")
        end
      end

      local lStat = loreUnlocked and i18n.t("contentUI.decrypted") or i18n.t("contentUI.requiredKills", { count = reqKills })
      drawThemedBox(y, loreBoxH, COL_GOLD, "scroll", COL_GOLD, i18n.t("contentUI.profaneOrigins"), loreUnlocked, lStat, loreText, loreUnlocked and COL_SLATE or COL_DIM, not loreUnlocked)
      y = y + loreBoxH + gap

      -- 5. Card 2: FRAQUEZA & CONDUTA TÁTICA
      local tStat = loreUnlocked and i18n.t("contentUI.revealed") or i18n.t("contentUI.locked")
      drawThemedBox(y, tacBoxH, COL_CYAN, "sword", COL_CYAN, i18n.t("contentUI.weaknessTactics"), loreUnlocked, tStat, tacText, loreUnlocked and COL_SLATE or COL_DIM, not loreUnlocked)
      y = y + tacBoxH + gap

      -- 6. Card 3: ECOS & CITAÇÕES DA ARENA (ALL quotes, NO double ""!)
      if hasQuotes then
        drawThemedBox(y, qBoxH, COL_LAV, "quote", COL_LAV, i18n.t("contentUI.echoes"), false, nil, nil, COL_DIM, false)
        local qy = y + 29
        if loreUnlocked then
          for _, q in ipairs(quotes) do
            local _, ql = qF:getWrap(q, dw - 38)
            local qh = max(1, #ql) * qF:getHeight() + 8
            lg.setColor(162/255, 155/255, 254/255, 0.08)
            lg.rectangle("fill", dx + 10, qy, dw - 20, qh, 4, 4)
            lg.setColor(162/255, 155/255, 254/255, 0.56)
            lg.rectangle("fill", dx + 10, qy, 2.2, qh)
            lg.setFont(qF); lg.setColor(COL_QUOTE[1], COL_QUOTE[2], COL_QUOTE[3], 1)
            lg.printf(q, dx + 18, qy + 4, dw - 36, "left")
            qy = qy + qh + 4
          end
        else
          lg.setColor(1, 1, 1, 0.12)
          lg.rectangle("fill", dx + 10, qy, 2, qF:getHeight() + 6)
          lg.setFont(qF); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
          lg.print(i18n.t("contentUI.sealedEchoes"), dx + 18, qy + 3)
        end
      end

      theme.setSafeScissor()
    end
  end

  -- 5. Footer Return Button
  local retW = min(isMobile and stageW or 400, stageW)
  local retX = (viewW - retW) * 0.5
  local retY = viewH - footerH - (isMobile and 6 or 8)
  cw.drawReturnButton("best_back", retX, retY, retW, footerH, i18n.t("contentUI.return"):upper(), isMobile and nil or "[ESC]", "bestiary", tm, function()
    if onCloseCb then onCloseCb() end
  end)
end

function M.wheelmoved(_, dy)
  if dy == 0 then return end
  if inRect(dossierBox, lastMouseX, lastMouseY) then
    dossierScroll = max(0, min(dossierMaxScroll, dossierScroll - dy * 38))
  else
    listScroll = max(0, min(listMaxScroll, listScroll - dy * 46))
  end
end

function M.touchpressed(id, x, y)
  lastMouseX, lastMouseY = x, y
  if inRect(listBox, x, y) then
    listTouchId = id
    listTouchLastX, listTouchLastY = x, y
    listDragMoved = 0
  end
end

function M.touchmoved(id, x, y)
  lastMouseX, lastMouseY = x, y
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
