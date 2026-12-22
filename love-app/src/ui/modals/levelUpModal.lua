-- Gothic Tarot Level-Up Upgrade Modal 1:1 (Desktop 3-Col + Mobile 390x844 Stack)
-- Honors upgrades.json rarity ("card-common" / "card-rare" / "card-legendary" / "card-cursed"),
-- decouples synergy pill ("+ PEÇA DE FUSÃO"), adds #boss-reward-banner, cascade, glass sheen,
-- displays ALL pres.effects on Mobile, cards.duration note, and purple reroll button w/ [ R ].

local theme = require("src.ui.theme")
local icons = require("src.ui.icons")
local widgets = require("src.ui.widgets")
local modalWidgets = require("src.ui.modals.modalWidgets")
local i18n = require("src.core.i18n")
local upgradePresentation = require("src.ui.upgradePresentation")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local sin = math.sin

local clock = 0
local openTime = 0

function M.reset()
  clock = 0
  openTime = 0
end

function M.setDeterministicTime(t)
  clock = t or 2.0
  openTime = t or 2.0
end

function M.update(dt)
  local d = dt or 0.016
  clock = clock + d
  openTime = openTime + d
end

-- Exact rarity styling matching CSS upgrades.css:
-- card-common -> slate-blue; card-rare -> cyan; card-legendary -> pulsing gold; card-cursed/destiny -> pulsing void-purple.
-- Synergy ingredient ONLY attaches "+ PEÇA DE FUSÃO" gold pill and NEVER overrides border rarity!
function M.resolveRarityStyle(opt, player, playerMod)
  if not opt then opt = {} end
  local isSyn = (not opt.isDestinyCard) and playerMod and playerMod.isSynergyIngredient and playerMod.isSynergyIngredient(opt.id, player)
  local r = tostring(opt.rarity or "card-common")
  local isDestiny = opt.isDestinyCard or (r == "card-cursed") or (opt.category == "DESTINY")

  if isDestiny then
    local pulse = 0.78 + 0.22 * sin(clock * 3.8)
    return {
      rarity = "card-cursed",
      fill = { 0.11, 0.045, 0.18, 0.96 },
      hoverFill = { 0.17, 0.07, 0.26, 0.99 },
      border = { 0.75, 0.42, 1.0, 0.65 + 0.30 * pulse },
      iconBorder = { 0.78, 0.48, 1.0, 0.85 },
      accent = theme.C.amethystLight,
      effectCol = { 0.42, 0.94, 0.62, 1 },
      isDestiny = true,
      isSynergy = false,
      pulseGlow = 0.24 * pulse,
    }
  elseif r == "card-legendary" or r == "legendary" then
    local pulse = 0.75 + 0.25 * sin(clock * 3.2)
    return {
      rarity = "card-legendary",
      fill = { 0.10, 0.078, 0.042, 0.96 },
      hoverFill = { 0.16, 0.12, 0.055, 0.99 },
      border = { 1.0, 0.82, 0.36, 0.72 + 0.26 * pulse },
      iconBorder = { 1.0, 0.82, 0.38, 0.85 },
      accent = theme.C.astroGold,
      effectCol = { 1.0, 0.85, 0.42, 1 },
      isDestiny = false,
      isSynergy = isSyn,
      pulseGlow = 0.26 * pulse,
    }
  elseif r == "card-rare" or r == "rare" then
    return {
      rarity = "card-rare",
      fill = { 0.045, 0.072, 0.125, 0.96 },
      hoverFill = { 0.068, 0.115, 0.185, 0.99 },
      border = { 0.0, 0.90, 0.78, 0.68 },
      iconBorder = { 0.0, 0.96, 0.83, 0.72 },
      accent = theme.C.cyan,
      effectCol = { 0.0, 0.96, 0.83, 1 },
      isDestiny = false,
      isSynergy = isSyn,
      pulseGlow = 0.14,
    }
  else
    -- card-common: cool slate-blue border, gold effect delta text (matches PODER BRUTO in orig)
    return {
      rarity = "card-common",
      fill = { 0.065, 0.078, 0.125, 0.95 },
      hoverFill = { 0.095, 0.115, 0.18, 0.99 },
      border = { 0.46, 0.52, 0.66, 0.45 },
      iconBorder = { 0.48, 0.55, 0.68, 0.40 },
      accent = theme.C.textSecondary,
      effectCol = { 1.0, 0.82, 0.40, 1 },
      isDestiny = false,
      isSynergy = isSyn,
      pulseGlow = 0.06,
    }
  end
end

local function drawLightningBolt(cx, cy, h, col, alpha)
  local lg = love.graphics
  local s = h / 14
  lg.setColor(col[1], col[2], col[3], alpha or 1)
  lg.polygon("fill",
    cx + 1.5 * s, cy - 6.5 * s,
    cx - 4.2 * s, cy + 0.8 * s,
    cx - 0.3 * s, cy + 0.8 * s,
    cx - 1.5 * s, cy + 6.5 * s,
    cx + 4.2 * s, cy - 0.8 * s,
    cx + 0.3 * s, cy - 0.8 * s
  )
end

local function drawMiniTagIcon(x, y, category, col, alpha)
  local lg = love.graphics
  lg.setColor(col[1], col[2], col[3], (alpha or 1) * 0.78)
  if category == "WEAPON" then
    lg.setLineWidth(1.2)
    lg.line(x - 3, y + 3, x + 3, y - 3)
    lg.line(x - 1.5, y - 1, x + 1, y + 1.5)
  else
    modalWidgets.drawStar4(x, y, 3.2, col, (alpha or 1) * 0.78)
  end
end

local function drawFusionPill(cx, y, alpha)
  local lg = love.graphics
  local f = theme.font("cinzel", 8.5)
  local label = "+ PEÇA DE FUSÃO"
  lg.setFont(f)
  local tw = f:getWidth(label)
  local pw = tw + 22
  local ph = 18
  local px = cx - pw * 0.5
  -- Outer golden halo
  lg.setColor(1.0, 0.78, 0.22, 0.16 * alpha)
  lg.rectangle("fill", px - 3, y - 3, pw + 6, ph + 6, ph * 0.5 + 3, ph * 0.5 + 3)
  lg.setColor(0.24, 0.16, 0.04, 0.96 * alpha)
  lg.rectangle("fill", px, y, pw, ph, ph * 0.5, ph * 0.5)
  lg.setColor(1.0, 0.82, 0.36, 0.92 * alpha)
  lg.setLineWidth(1.1)
  lg.rectangle("line", px, y, pw, ph, ph * 0.5, ph * 0.5)
  lg.setColor(1.0, 0.90, 0.56, alpha)
  lg.printf(label, px, y + 3.5, pw, "center")
end

local function drawDestinyPill(cx, y, text, alpha)
  local lg = love.graphics
  local f = theme.font("cinzel", 8.5)
  lg.setFont(f)
  local tw = f:getWidth(text)
  local pw = tw + 20
  local ph = 18
  local px = cx - pw * 0.5
  lg.setColor(0.22, 0.08, 0.34, 0.96 * alpha)
  lg.rectangle("fill", px, y, pw, ph, ph * 0.5, ph * 0.5)
  lg.setColor(0.78, 0.48, 1.0, 0.90 * alpha)
  lg.setLineWidth(1.1)
  lg.rectangle("line", px, y, pw, ph, ph * 0.5, ph * 0.5)
  lg.setColor(0.92, 0.82, 1.0, alpha)
  lg.printf(text, px, y + 3.5, pw, "center")
end

local function drawIconFrame(cx, cy, size, st, alpha)
  local lg = love.graphics
  local r = size * 0.5
  local pad = 7
  local box = size + pad * 2
  local bx, by = cx - box * 0.5, cy - box * 0.5
  -- Outer soft glow for rare/legendary/destiny
  if st.pulseGlow and st.pulseGlow > 0.08 then
    lg.setColor(st.iconBorder[1], st.iconBorder[2], st.iconBorder[3], st.pulseGlow * 0.55 * alpha)
    lg.rectangle("fill", bx - 4, by - 4, box + 8, box + 8, 14, 14)
  end
  lg.setColor(0.03, 0.035, 0.06, 0.94 * alpha)
  lg.rectangle("fill", bx, by, box, box, 11, 11)
  lg.setColor(st.iconBorder[1], st.iconBorder[2], st.iconBorder[3], (st.iconBorder[4] or 0.7) * alpha)
  lg.setLineWidth(1.3)
  lg.rectangle("line", bx, by, box, box, 11, 11)
  -- Faint inner stippled corner ring
  lg.setColor(st.iconBorder[1], st.iconBorder[2], st.iconBorder[3], 0.25 * alpha)
  lg.setLineWidth(0.9)
  lg.rectangle("line", bx + 3, by + 3, box - 6, box - 6, 9, 9)
  return r
end

local function drawHeaderChips(viewW, chipY, level, pending, isMobile, onAutoSkip, alpha)
  local lg = love.graphics
  local C = theme.C
  local fLbl = theme.font("cinzel", 9.5)
  local fVal = theme.font("outfit", 11)

  -- Build chips
  local ascLbl = modalWidgets.upperPt(i18n.t("match.upgrade.ascension"))
  local ascVal = i18n.t("match.common.level", { number = level or 1 })
  if ascLbl:find("Nv%.") or ascLbl:find("{") then ascLbl = "ASCENSÃO" end
  local bWord = (pending == 1) and i18n.t("match.upgrade.blessings.one", { count = pending }) or i18n.t("match.upgrade.blessings.other", { count = pending })
  local qLbl = modalWidgets.upperPt(i18n.t("match.upgrade.queue"))
  local qVal = modalWidgets.upperPt(bWord)
  if qLbl:find("{") then qLbl = "FILA" end

  lg.setFont(fLbl); local aLW = fLbl:getWidth(ascLbl)
  lg.setFont(fVal); local aVW = fVal:getWidth(ascVal)
  local chip1W = aLW + aVW + 28
  local chipH = 26

  local chip2W = 0
  if pending > 1 then
    lg.setFont(fLbl); local qLW = fLbl:getWidth(qLbl)
    lg.setFont(fVal); local qVW = fVal:getWidth(qVal)
    chip2W = qLW + qVW + 28
  end

  local autoW = 0
  local autoText = "Auto-Completar (" .. tostring(pending) .. ")"
  if pending > 1 and onAutoSkip then
    lg.setFont(theme.font("outfit", 10.5))
    autoW = theme.font("outfit", 10.5):getWidth(autoText) + 34
  end

  local gap = 10
  if not isMobile then
    local totalW = chip1W + (chip2W > 0 and (gap + chip2W) or 0) + (autoW > 0 and (gap + autoW) or 0)
    local x = (viewW - totalW) * 0.5
    -- Chip 1: ASCENSÃO Nv. 5
    lg.setColor(0.055, 0.075, 0.125, 0.92 * alpha)
    lg.rectangle("fill", x, chipY, chip1W, chipH, 5, 5)
    lg.setColor(0.28, 0.36, 0.48, 0.65 * alpha)
    lg.setLineWidth(1.0)
    lg.rectangle("line", x, chipY, chip1W, chipH, 5, 5)
    lg.setFont(fLbl); lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], alpha)
    lg.print(ascLbl, x + 10, chipY + 7)
    lg.setFont(fVal); lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], alpha)
    lg.print(ascVal, x + 18 + aLW, chipY + 6)
    x = x + chip1W + gap

    if chip2W > 0 then
      lg.setColor(0.065, 0.075, 0.125, 0.92 * alpha)
      lg.rectangle("fill", x, chipY, chip2W, chipH, 5, 5)
      lg.setColor(0.42, 0.38, 0.28, 0.65 * alpha)
      lg.rectangle("line", x, chipY, chip2W, chipH, 5, 5)
      lg.setFont(fLbl); lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], alpha)
      lg.print(qLbl, x + 10, chipY + 7)
      lg.setFont(fVal); lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], alpha)
      lg.print(qVal, x + 18 + fLbl:getWidth(qLbl), chipY + 6)
      x = x + chip2W + gap
    end

    if autoW > 0 then
      local hit = widgets.registerRect("lvl_auto_skip", x, chipY, autoW, chipH, onAutoSkip)
      lg.setColor(hit.hovered and 0.26 or 0.18, hit.hovered and 0.18 or 0.12, 0.04, 0.92 * alpha)
      lg.rectangle("fill", x, chipY, autoW, chipH, 5, 5)
      lg.setColor(1.0, 0.78, 0.28, (hit.hovered and 1.0 or 0.80) * alpha)
      lg.setLineWidth(1.1)
      lg.rectangle("line", x, chipY, autoW, chipH, 5, 5)
      drawLightningBolt(x + 14, chipY + chipH * 0.5, 11, C.astroGold, alpha)
      lg.setFont(theme.font("outfit", 10.5))
      lg.setColor(1.0, 0.88, 0.52, alpha)
      lg.print(autoText, x + 24, chipY + 6)
    end
    return chipY + chipH
  else
    -- Mobile: Row 1 = ASCENSÃO + FILA; Row 2 = Auto-Completar centered
    local row1W = chip1W + (chip2W > 0 and (gap + chip2W) or 0)
    local x = (viewW - row1W) * 0.5
    lg.setColor(0.055, 0.075, 0.125, 0.92 * alpha)
    lg.rectangle("fill", x, chipY, chip1W, chipH, 5, 5)
    lg.setColor(0.28, 0.36, 0.48, 0.65 * alpha)
    lg.setLineWidth(1.0)
    lg.rectangle("line", x, chipY, chip1W, chipH, 5, 5)
    lg.setFont(fLbl); lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], alpha)
    lg.print(ascLbl, x + 10, chipY + 7)
    lg.setFont(fVal); lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], alpha)
    lg.print(ascVal, x + 18 + aLW, chipY + 6)
    x = x + chip1W + gap
    if chip2W > 0 then
      lg.setColor(0.065, 0.075, 0.125, 0.92 * alpha)
      lg.rectangle("fill", x, chipY, chip2W, chipH, 5, 5)
      lg.setColor(0.42, 0.38, 0.28, 0.65 * alpha)
      lg.rectangle("line", x, chipY, chip2W, chipH, 5, 5)
      lg.setFont(fLbl); lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], alpha)
      lg.print(qLbl, x + 10, chipY + 7)
      lg.setFont(fVal); lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], alpha)
      lg.print(qVal, x + 18 + fLbl:getWidth(qLbl), chipY + 6)
    end
    local nextY = chipY + chipH
    if autoW > 0 then
      local ay = nextY + 8
      local ax = (viewW - autoW) * 0.5
      local hit = widgets.registerRect("lvl_auto_skip", ax, ay, autoW, chipH, onAutoSkip)
      lg.setColor(hit.hovered and 0.26 or 0.18, hit.hovered and 0.18 or 0.12, 0.04, 0.92 * alpha)
      lg.rectangle("fill", ax, ay, autoW, chipH, chipH * 0.5, chipH * 0.5)
      lg.setColor(1.0, 0.78, 0.28, (hit.hovered and 1.0 or 0.82) * alpha)
      lg.setLineWidth(1.1)
      lg.rectangle("line", ax, ay, autoW, chipH, chipH * 0.5, chipH * 0.5)
      drawLightningBolt(ax + 14, ay + chipH * 0.5, 11, C.astroGold, alpha)
      lg.setFont(theme.font("outfit", 10.5))
      lg.setColor(1.0, 0.88, 0.52, alpha)
      lg.print(autoText, ax + 24, ay + 6)
      nextY = ay + chipH
    end
    return nextY
  end
end

function M.draw(world, player, playerMod, viewW, viewH, onPick, onReroll, onAutoSkip)
  if not world or not world.isLevelUpOpen or not world.levelUpChoices then return end
  local lg = love.graphics
  local C = theme.C
  local isMobile = (viewW < 680)
  local choices = world.levelUpChoices
  local pending = world.pendingLevelUps or 1
  local bossCtx = world.bossRewardContext

  -- Offscreen-cached atmospheric radial backdrop (preserves blur_stasis.glsl underneath)
  modalWidgets.drawModalBackdrop(viewW, viewH, "levelup")

  local hAlpha, hDy = modalWidgets.cascade(openTime, 0.0, 0.35, 12)
  local curY = (isMobile and 18 or 34) + hDy

  -- Boss Reward Banner (#boss-reward-banner) if triggered by defeating a boss
  if bossCtx then
    local bw = min(viewW - 32, 460)
    local bx = (viewW - bw) * 0.5
    local bText = i18n.t("match.upgrade.victory", { boss = tostring(bossCtx.bossName or ""):upper() })
    lg.setColor(0.24, 0.16, 0.03, 0.90 * hAlpha)
    lg.rectangle("fill", bx, curY, bw, 24, 12, 12)
    lg.setColor(1.0, 0.82, 0.38, 0.85 * hAlpha)
    lg.setLineWidth(1.2)
    lg.rectangle("line", bx, curY, bw, 24, 12, 12)
    lg.setFont(theme.font("cinzel", 9.5))
    lg.setColor(1.0, 0.92, 0.65, hAlpha)
    lg.printf(bText, bx + 10, curY + 6, bw - 20, "center")
    curY = curY + 30
  end

  -- Ascension Sigil (BOTH Desktop and Mobile!)
  local sigilR = isMobile and 26 or 30
  modalWidgets.drawLevelUpSigil(viewW * 0.5, curY + sigilR, sigilR, clock, hAlpha)
  curY = curY + sigilR * 2 + (isMobile and 8 or 10)

  -- Eyebrow + Deco Title + Subtitle
  local eyebrowKey = bossCtx and "match.upgrade.bossEyebrow" or "match.upgrade.eyebrow"
  local subKey = bossCtx and "match.upgrade.bossSub" or "match.upgrade.sub"
  theme.drawEyebrow(i18n.t(eyebrowKey):upper(), 16, curY, viewW - 32, C.astroGold, clock, {
    align = "center", fontSize = isMobile and 9.5 or 10.5, tracking = 1.6, lineW = isMobile and 28 or 48
  })
  curY = curY + (isMobile and 16 or 18)

  theme.drawShadowedText(i18n.t("match.upgrade.title"):upper(), 12, curY, viewW - 24, theme.font("deco", isMobile and 21 or 28, 900), { 1.0, 0.96, 0.86, hAlpha }, "center", {
    preset = "goldTitle", tracking = 1.2
  })
  curY = curY + (isMobile and 30 or 38)

  local bWord = (pending == 1) and i18n.t("match.upgrade.blessings.one", { count = pending }) or i18n.t("match.upgrade.blessings.other", { count = pending })
  local subTxt = i18n.t(subKey) .. "  •  " .. bWord
  lg.setFont(theme.font("outfit", isMobile and 10.5 or 11.5))
  lg.setColor(C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], 0.88 * hAlpha)
  lg.printf(subTxt, 16, curY, viewW - 32, "center")
  local _, subLines = theme.font("outfit", isMobile and 10.5 or 11.5):getWrap(subTxt, viewW - 32)
  curY = curY + max(1, #subLines) * (isMobile and 14 or 16) + 8

  -- Chips Row (ASCENSÃO, FILA, Auto-Completar)
  curY = drawHeaderChips(viewW, curY, player.level or 1, pending, isMobile, onAutoSkip, hAlpha)

  local cardsTop = curY + (isMobile and 14 or 18)
  local hasReroll = (player.rerolls or 0) > 0 and onReroll ~= nil
  local disclaimerH = isMobile and 34 or 24
  local footerReserve = (hasReroll and (isMobile and 58 or 64) or 14) + disclaimerH + 10
  local availH = max(200, viewH - cardsTop - footerReserve)

  if not isMobile then
    -- DESKTOP 3-COLUMN TAROT GRID
    local cardW = min(318, floor((viewW - 112) / 3))
    local gap = 20
    local cardH = min(318, max(272, availH - 22))
    local totalW = #choices * cardW + max(0, #choices - 1) * gap
    local startX = (viewW - totalW) * 0.5
    local startY = cardsTop + max(0, (availH - cardH) * 0.34)

    for idx, c in ipairs(choices) do
      local cAlpha, cDy = modalWidgets.cascade(openTime, 0.08 + (idx - 1) * 0.07, 0.36, 18)
      local st = M.resolveRarityStyle(c, player, playerMod)
      local cx = startX + (idx - 1) * (cardW + gap)
      local hit = widgets.registerRect("upg_card_" .. idx, cx, startY, cardW, cardH, function()
        if onPick then onPick(idx) end
      end)
      local lift = hit.hovered and -6 or 0
      local cy = startY + cDy + lift
      local fill = hit.hovered and st.hoverFill or st.fill

      -- Soft outer border glow on hovered / rare / legendary / destiny
      local glowA = hit.hovered and 0.34 or st.pulseGlow
      if glowA > 0.08 then
        lg.setColor(st.border[1], st.border[2], st.border[3], glowA * 0.55 * cAlpha)
        lg.rectangle("fill", cx - 4, cy - 4, cardW + 8, cardH + 8, 13, 13)
      end

      -- Octagonal 4-corner card
      local borderCol = { st.border[1], st.border[2], st.border[3], (st.border[4] or 0.7) * cAlpha }
      local fillCol = { fill[1], fill[2], fill[3], (fill[4] or 0.96) * cAlpha }
      modalWidgets.drawOctagonPanel(cx, cy, cardW, cardH, 10, fillCol, borderCol, hit.hovered and 2.1 or 1.4, 0.06 * cAlpha)

      -- Top Header Bar: Category mini-icon + Category + [1] keycap
      local catLabel = (c.category == "WEAPON" and i18n.t("match.upgrade.catWeapon")) or i18n.t("match.upgrade.catPassive")
      if not catLabel or catLabel:find("match%.upgrade%.") then
        catLabel = (c.category == "WEAPON") and "ARMA" or "PASSIVA"
      end
      if st.isDestiny then catLabel = "PACTO" end
      drawMiniTagIcon(cx + 18, cy + 19, c.category, st.accent, cAlpha)
      lg.setFont(theme.font("cinzel", 9))
      lg.setColor(st.accent[1], st.accent[2], st.accent[3], 0.85 * cAlpha)
      lg.print(catLabel:upper(), cx + 27, cy + 13)

      -- Right gold hotkey badge [1]
      local kStr = "[" .. tostring(idx) .. "]"
      local kf = theme.font("mono", 10)
      lg.setFont(kf)
      local kw = kf:getWidth(kStr) + 12
      lg.setColor(0.14, 0.11, 0.05, 0.90 * cAlpha)
      lg.rectangle("fill", cx + cardW - kw - 12, cy + 11, kw, 19, 4, 4)
      lg.setColor(0.95, 0.78, 0.34, 0.65 * cAlpha)
      lg.setLineWidth(1.0)
      lg.rectangle("line", cx + cardW - kw - 12, cy + 11, kw, 19, 4, 4)
      lg.setColor(1.0, 0.86, 0.44, cAlpha)
      lg.printf(kStr, cx + cardW - kw - 12, cy + 13, kw, "center")

      -- Decoupled Fusion Pill / Destiny Pact Pill
      if st.isDestiny then
        drawDestinyPill(cx + cardW * 0.5, cy + 10, i18n.t("upgrades." .. c.id .. ".badge"):upper(), cAlpha)
      elseif st.isSynergy then
        drawFusionPill(cx + cardW * 0.5, cy + 10, cAlpha)
      end

      -- Icon Frame & Icon
      local pedY = cy + 74
      drawIconFrame(cx + cardW * 0.5, pedY, 44, st, cAlpha)
      icons.drawCard(c.id, cx + cardW * 0.5, pedY, 42, 1, 1, 1, cAlpha)

      -- Card Title + Colored Badge Subtitle
      lg.setFont(theme.font("cinzel", 14.5))
      lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], cAlpha)
      lg.printf(modalWidgets.upperPt(i18n.t("upgrades." .. c.id .. ".title")), cx + 14, cy + 118, cardW - 28, "center")

      local badgeTxt = modalWidgets.upperPt(i18n.t("upgrades." .. c.id .. ".badge"))
      lg.setFont(theme.font("cinzel", 9.5))
      lg.setColor(st.accent[1], st.accent[2], st.accent[3], 0.95 * cAlpha)
      lg.printf(badgeTxt, cx + 14, cy + 139, cardW - 28, "center")

      if st.isDestiny then
        local pres = upgradePresentation.getUpgradePresentation(c.id, player)
        local bonusLines, penaltyLines = {}, {}
        for _, eff in ipairs(pres.effects or {}) do
          if eff.kind == "penalty" then
            penaltyLines[#penaltyLines + 1] = eff.text
          else
            bonusLines[#bonusLines + 1] = eff.text
          end
        end
        local boonTxt = (#bonusLines > 0) and table.concat(bonusLines, "\n") or i18n.t("upgrades." .. c.id .. ".bonusText")
        local curseTxt = (#penaltyLines > 0) and table.concat(penaltyLines, "\n") or i18n.t("upgrades." .. c.id .. ".penaltyText")
        local pW = cardW - 28
        local by = cy + 174
        local boxH = floor((cy + cardH - 16 - by - 8) * 0.5)
        theme.drawRoundedPanel(cx + 14, by, pW, boxH, 7, { 0.06, 0.22, 0.13, 0.68 * cAlpha }, { C.green[1], C.green[2], C.green[3], 0.85 * cAlpha }, 1.1)
        lg.setFont(theme.font("cinzel", 8.5))
        lg.setColor(C.green[1], C.green[2], C.green[3], cAlpha)
        lg.print(i18n.t("cards.benefit"):upper(), cx + 22, by + 6)
        theme.drawWrappedText(boonTxt, cx + 22, by + 19, pW - 16, theme.font("outfit", 10.5), { 0.92, 0.96, 0.94, cAlpha }, "left", 2)

        local py2 = by + boxH + 8
        theme.drawRoundedPanel(cx + 14, py2, pW, boxH, 7, { 0.24, 0.06, 0.08, 0.72 * cAlpha }, { C.crimsonBright[1], C.crimsonBright[2], C.crimsonBright[3], 0.85 * cAlpha }, 1.1)
        lg.setFont(theme.font("cinzel", 8.5))
        lg.setColor(1.0, 0.48, 0.48, cAlpha)
        lg.print(i18n.t("cards.penalty"):upper(), cx + 22, py2 + 6)
        theme.drawWrappedText(curseTxt, cx + 22, py2 + 19, pW - 16, theme.font("outfit", 10.5), { 0.96, 0.90, 0.92, cAlpha }, "left", 2)
      else
        local pres = upgradePresentation.getUpgradePresentation(c.id, player)
        local desc = i18n.t("upgrades." .. c.id .. ".description")
        local fDesc = theme.font("outfit", 11)
        theme.drawWrappedText(desc, cx + 18, cy + 160, cardW - 36, fDesc, { C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], 0.92 * cAlpha }, "center", 4)

        -- Bottom Live Effect Delta Box
        local effs = pres.effects or {}
        local effH = max(36, #effs * 18 + ((pres.progress and pres.progress ~= "") and 16 or 12))
        local py = cy + cardH - 16 - effH
        lg.setColor(0.025, 0.035, 0.065, 0.90 * cAlpha)
        lg.rectangle("fill", cx + 14, py, cardW - 28, effH, 7, 7)
        lg.setColor(st.border[1], st.border[2], st.border[3], 0.42 * cAlpha)
        lg.setLineWidth(1.0)
        lg.rectangle("line", cx + 14, py, cardW - 28, effH, 7, 7)

        if #effs > 0 then
          local lineY = py + (effH - #effs * 17 - ((pres.progress and pres.progress ~= "") and 14 or 0)) * 0.5
          local fEff = theme.font("outfit", 11)
          for _, eff in ipairs(effs) do
            local ec = (eff.kind == "penalty") and { 1.0, 0.48, 0.48, 1 } or st.effectCol
            modalWidgets.drawEffectTextWithArrow(fEff, eff.text, cx + 18, lineY, cardW - 36, "center", ec, ec, cAlpha)
            lineY = lineY + 17
          end
          if pres.progress and pres.progress ~= "" then
            lg.setFont(theme.font("outfit", 9.5))
            lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.9 * cAlpha)
            lg.printf(pres.progress, cx + 18, lineY + 1, cardW - 36, "center")
          end
        else
          lg.setFont(theme.font("outfit", 10.5))
          lg.setColor(st.effectCol[1], st.effectCol[2], st.effectCol[3], cAlpha)
          lg.printf((pres.progress ~= "" and pres.progress or catLabel), cx + 18, py + effH * 0.5 - 6, cardW - 36, "center")
        end
      end
    end
  else
    -- MOBILE PORTRAIT 390x844 STACKED CARDS (shows ALL pres.effects!)
    local cardW = min(366, viewW - 22)
    local startX = (viewW - cardW) * 0.5
    local gap = 10
    local cardH = min(176, floor((availH - gap * max(0, #choices - 1)) / max(1, #choices)))

    for idx, c in ipairs(choices) do
      local cAlpha, cDy = modalWidgets.cascade(openTime, 0.06 + (idx - 1) * 0.06, 0.34, 14)
      local st = M.resolveRarityStyle(c, player, playerMod)
      local cy = cardsTop + (idx - 1) * (cardH + gap) + cDy
      local hit = widgets.registerRect("m_upg_card_" .. idx, startX, cardsTop + (idx - 1) * (cardH + gap), cardW, cardH, function()
        if onPick then onPick(idx) end
      end)
      local fill = hit.hovered and st.hoverFill or st.fill
      modalWidgets.drawOctagonPanel(startX, cy, cardW, cardH, 9,
        { fill[1], fill[2], fill[3], (fill[4] or 0.96) * cAlpha },
        { st.border[1], st.border[2], st.border[3], (st.border[4] or 0.7) * cAlpha },
        1.4, 0.05 * cAlpha)

      -- Top row: Category mini-icon + label (+ Fusion Pill if synergy)
      local catLabel = (c.category == "WEAPON") and "ARMA" or (st.isDestiny and "PACTO" or "PASSIVA")
      drawMiniTagIcon(startX + 16, cy + 14, c.category, st.accent, cAlpha)
      lg.setFont(theme.font("cinzel", 8.5))
      lg.setColor(st.accent[1], st.accent[2], st.accent[3], 0.85 * cAlpha)
      lg.print(catLabel, startX + 24, cy + 8)
      if st.isSynergy then
        drawFusionPill(startX + cardW - 68, cy + 6, cAlpha)
      elseif st.isDestiny then
        drawDestinyPill(startX + cardW - 68, cy + 6, i18n.t("upgrades." .. c.id .. ".badge"):upper(), cAlpha)
      end

      -- Icon + Title + Badge
      drawIconFrame(startX + 42, cy + 48, 34, st, cAlpha)
      icons.drawCard(c.id, startX + 42, cy + 48, 32, 1, 1, 1, cAlpha)
      lg.setFont(theme.font("cinzel", 13.5))
      lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], cAlpha)
      lg.printf(modalWidgets.upperPt(i18n.t("upgrades." .. c.id .. ".title")), startX + 76, cy + 32, cardW - 88, "left")
      lg.setFont(theme.font("cinzel", 9))
      lg.setColor(st.accent[1], st.accent[2], st.accent[3], 0.95 * cAlpha)
      lg.print(modalWidgets.upperPt(i18n.t("upgrades." .. c.id .. ".badge")), startX + 76, cy + 50)

      if st.isDestiny then
        local halfW = (cardW - 30) * 0.5
        local py = cy + 78
        local ph = cardH - 88
        theme.drawRoundedPanel(startX + 11, py, halfW, ph, 6, { 0.06, 0.22, 0.13, 0.72 * cAlpha }, { C.green[1], C.green[2], C.green[3], 0.85 * cAlpha }, 1)
        lg.setFont(theme.font("cinzel", 8))
        lg.setColor(C.green[1], C.green[2], C.green[3], cAlpha)
        lg.print(i18n.t("cards.benefit"):upper(), startX + 17, py + 4)
        theme.drawWrappedText(i18n.t("upgrades." .. c.id .. ".bonusText"), startX + 17, py + 16, halfW - 12, theme.font("outfit", 9.5), C.textPrimary, "left", 3)

        theme.drawRoundedPanel(startX + 19 + halfW, py, halfW, ph, 6, { 0.24, 0.06, 0.08, 0.72 * cAlpha }, { C.crimsonBright[1], C.crimsonBright[2], C.crimsonBright[3], 0.85 * cAlpha }, 1)
        lg.setFont(theme.font("cinzel", 8))
        lg.setColor(1, 0.5, 0.5, cAlpha)
        lg.print(i18n.t("cards.penalty"):upper(), startX + 25 + halfW, py + 4)
        theme.drawWrappedText(i18n.t("upgrades." .. c.id .. ".penaltyText"), startX + 25 + halfW, py + 16, halfW - 12, theme.font("outfit", 9.5), C.textPrimary, "left", 3)
      else
        local pres = upgradePresentation.getUpgradePresentation(c.id, player)
        local desc = i18n.t("upgrades." .. c.id .. ".description")
        theme.drawWrappedText(desc, startX + 13, cy + 78, cardW - 26, theme.font("outfit", 10.5), { C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], 0.92 * cAlpha }, "left", 2)

        -- ALL effects rendered (no truncation to effects[1]!)
        local effs = pres.effects or {}
        if #effs > 0 then
          local boxH = min(cardH - 114, max(28, #effs * 17 + 10))
          local ey = cy + cardH - boxH - 10
          lg.setColor(0.025, 0.035, 0.065, 0.92 * cAlpha)
          lg.rectangle("fill", startX + 11, ey, cardW - 22, boxH, 6, 6)
          lg.setColor(st.border[1], st.border[2], st.border[3], 0.42 * cAlpha)
          lg.setLineWidth(1.0)
          lg.rectangle("line", startX + 11, ey, cardW - 22, boxH, 6, 6)
          local ly = ey + max(4, (boxH - #effs * 16) * 0.5)
          local fEff = theme.font("outfit", 10.5)
          for _, eff in ipairs(effs) do
            if ly + 13 <= ey + boxH then
              local ec = (eff.kind == "penalty") and { 1.0, 0.48, 0.48, 1 } or st.effectCol
              modalWidgets.drawEffectTextWithArrow(fEff, eff.text, startX + 19, ly, cardW - 38, "left", ec, ec, cAlpha)
              ly = ly + 16
            end
          end
        end
      end
    end
  end

  -- Duration disclaimer (cards.duration)
  local discKey = "cards.duration"
  local discTxt = i18n.t(discKey)
  if discTxt == discKey then
    discTxt = "Melhorias e pactos duram até o fim da partida. Curas são imediatas; o ouro é permanente."
  end
  local discY = viewH - (hasReroll and (isMobile and 92 or 84) or 28)
  lg.setFont(theme.font("outfit", isMobile and 10 or 10.5))
  lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.88 * hAlpha)
  lg.printf(discTxt, 18, discY, viewW - 36, "center")

  -- Purple Reroll Button with remaining count pill + [ R ] keycap (Desktop only)
  if hasReroll then
    local rw = isMobile and min(346, viewW - 32) or 410
    local rh = 42
    local rx = (viewW - rw) * 0.5
    local ry = viewH - (isMobile and 56 or 58)
    local hit = widgets.registerRect("upg_reroll", rx, ry, rw, rh, onReroll)
    local hoverMul = hit.hovered and 1.15 or 1.0
    -- Outer amethyst glow
    lg.setColor(0.66, 0.28, 0.96, (hit.hovered and 0.30 or 0.18) * hAlpha)
    lg.rectangle("fill", rx - 4, ry - 4, rw + 8, rh + 8, 12, 12)
    lg.setColor(min(1, 0.42 * hoverMul), min(1, 0.18 * hoverMul), min(1, 0.64 * hoverMul), 0.96 * hAlpha)
    lg.rectangle("fill", rx, ry, rw, rh, 8, 8)
    -- Top sheen
    lg.setColor(1, 1, 1, 0.10 * hAlpha)
    lg.rectangle("fill", rx + 2, ry + 2, rw - 4, rh * 0.45, 7, 7)
    lg.setColor(0.78, 0.50, 1.0, (hit.hovered and 1.0 or 0.82) * hAlpha)
    lg.setLineWidth(1.4)
    lg.rectangle("line", rx, ry, rw, rh, 8, 8)

    local lbl = i18n.t("match.upgrade.reroll"):upper()
    local remTxt = tostring(player.rerolls) .. " " .. i18n.t("match.upgrade.remaining")
    local lf = theme.font("cinzel", isMobile and 11 or 12)
    local rf = theme.font("outfit", 10)
    lg.setFont(lf); local lw = lf:getWidth(lbl)
    lg.setFont(rf); local remW = rf:getWidth(remTxt) + 16
    local keyW = isMobile and 0 or 38
    local innerW = 20 + lw + 10 + remW + (keyW > 0 and (10 + keyW) or 0)
    local ix = rx + (rw - innerW) * 0.5
    icons.drawUi("dice", ix + 8, ry + rh * 0.5, 16, 0.96, 0.92, 1, hAlpha)
    lg.setFont(lf); lg.setColor(1, 1, 1, hAlpha)
    lg.print(lbl, ix + 22, ry + (rh - lf:getHeight()) * 0.5)
    local px = ix + 22 + lw + 10
    lg.setColor(0.10, 0.04, 0.16, 0.78 * hAlpha)
    lg.rectangle("fill", px, ry + 10, remW, 22, 11, 11)
    lg.setColor(0.84, 0.64, 1.0, 0.35 * hAlpha)
    lg.rectangle("line", px, ry + 10, remW, 22, 11, 11)
    lg.setFont(rf); lg.setColor(0.94, 0.86, 1.0, hAlpha)
    lg.printf(remTxt, px, ry + 14, remW, "center")
    if keyW > 0 then
      modalWidgets.drawKeycap(px + remW + 10, ry + 11, "R", theme.font("mono", 10), hAlpha)
    end
  end
end

return M
