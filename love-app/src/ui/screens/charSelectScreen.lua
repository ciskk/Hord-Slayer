-- Altar dos Condenados (Character Select / Home Screen)
-- 1:1 parity for Desktop (1280x720), Mobile Portrait (390x844) & Locked Hero Modal (Selo Primordial).

local lg = love.graphics
local theme = require("src.ui.theme")
local vectorIcons = require("src.ui.vectorIcons")
local widgets = require("src.ui.widgets")
local vg = require("src.render.vg")
local i18n = require("src.core.i18n")
local audio = require("src.core.audio")
local heroIndex = require("src.render.heroes.index")
local progression = require("src.systems.progression")
local characterPreview = require("src.render.altar.characterPreview")
local csw = require("src.ui.screens.charSelectWidgets")
local pauseModal = require("src.ui.modals.pauseModal")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil
local sin = math.sin
local abs = math.abs

local HERO_ORDER = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }
local HERO_BARS = {
  KNIGHT    = { dano = 3, area = 4, vel = 1, res = 5 },
  MAGE      = { dano = 5, area = 3, vel = 3, res = 2 },
  ROGUE     = { dano = 4, area = 2, vel = 5, res = 2 },
  BARBARIAN = { dano = 5, area = 4, vel = 2, res = 4 },
  ALCHEMIST = { dano = 3, area = 5, vel = 3, res = 2 },
}
local HERO_UNLOCK_ACH = {
  MAGE = "hero_ignis",
  ROGUE = "hero_kael",
  BARBARIAN = "hero_kragdor",
  ALCHEMIST = "hero_valeria",
}
local STAT_COLORS = {
  dano = { from = { 179/255, 18/255, 36/255 }, to = { 255/255, 71/255, 87/255 }, label = { 255/255, 71/255, 87/255 } },
  area = { from = { 211/255, 84/255, 0/255 },  to = { 255/255, 165/255, 2/255 }, label = { 255/255, 165/255, 2/255 } },
  vel  = { from = { 9/255, 132/255, 227/255 }, to = { 0/255, 245/255, 212/255 }, label = { 0/255, 245/255, 212/255 } },
  res  = { from = { 108/255, 92/255, 231/255 }, to = { 168/255, 85/255, 247/255 }, label = { 168/255, 85/255, 247/255 } },
}
local STATUS_COLORS = {
  locked      = { 100/255, 116/255, 139/255 },
  awake       = { 0/255, 245/255, 212/255 },
  fighter     = { 56/255, 239/255, 125/255 },
  veteran     = { 56/255, 189/255, 248/255 },
  consecrated = { 255/255, 209/255, 102/255 },
  victorious  = { 243/255, 156/255, 18/255 },
  legendary   = { 243/255, 156/255, 18/255 },
}
local MOBILE_TABS = { "combat", "record" }

local OPT_PANEL = { gradient = "obsidian", shadow = { dy = 6, alpha = 0.58 }, insetHighlight = 0.12 }

local selectedHeroKey = "KNIGHT"
local poseMode = "idle" -- "idle" | "combat" | "skill"
local dossierTab = "combat" -- "combat" | "record"
local facing = 1
local langDropdownOpen = false
local lockedModalHeroKey = nil
local mobileSheetState = "peek" -- "peek" | "half"
local mobileSheetAnim = 0 -- 0 = peek, 1 = half (spring-driven, supports subtle overshoot)
local mobileSheetVel = 0
local mobileSheetTarget = 0
local mobileTab = "combat" -- "combat" | "record"
local mobilePaneScroll = 0
local mobilePaneMaxScroll = 0
local clock = 0

-- Gesture states
local stageDragActive, stageDragStartX, stageDragStartY, stageDragDist = false, 0, 0, 0
local stageSwipeCommitted = false
local stageRect = { x = 0, y = 0, w = 0, h = 0 }
local sheetDragActive, sheetDragStartY, sheetDragLastY, sheetDragDist = false, 0, 0, 0
local sheetDragStartAnim, sheetDragVelY, sheetDragLastClock = 0, 0, 0
local sheetTravelPx = 340
local sheetHandleRect = { x = 0, y = 0, w = 0, h = 0 }
local lastPointerX, lastPointerY = -999, -999
local paneDragActive, paneDragStartX, paneDragStartY, paneDragLastY = false, 0, 0, 0
local swipeRect = { x = 0, y = 0, w = 0, h = 0 }

local stageAccentRgb = { 1, 1, 1, 1 }

local callbacks = {
  onStartRun = nil,
  onOpenTalents = nil,
  onOpenBestiary = nil,
  onOpenAchievements = nil,
  onOpenSettings = nil,
  onQuit = nil,
}

function M.setCallbacks(cb) callbacks = cb or {} end
function M.getSelectedHeroKey() return selectedHeroKey end
function M.getDossierTab() return dossierTab end
function M.setDossierTab(tab)
  if tab == "combat" or tab == "record" then
    dossierTab = tab
  end
end
function M.getMobileSheetState() return mobileSheetState end
function M.getMobileSheetAnim() return mobileSheetAnim end
function M.setMobileSheetAnim(v)
  local nv = tonumber(v) or 0
  mobileSheetAnim = max(-0.2, min(1.2, nv))
  mobileSheetVel = 0
  mobileSheetTarget = (mobileSheetAnim >= 0.5) and 1 or 0
  mobileSheetState = (mobileSheetTarget >= 0.5) and "half" or "peek"
end
function M.getMobileTab() return mobileTab end
function M.isLockedModalOpen() return lockedModalHeroKey ~= nil end
function M.isLangDropdownOpen() return langDropdownOpen end
function M.setLangDropdownOpen(v) langDropdownOpen = not not v end

local function animateMobileSheetTo(nextState, playSfx)
  local st = (nextState == "half") and "half" or "peek"
  local changed = (st ~= mobileSheetState)
  if st == "peek" then mobilePaneScroll = 0 end
  mobileSheetState = st
  mobileSheetTarget = (st == "half") and 1 or 0
  if playSfx and changed then
    audio.play("card_hover", 0.55, { noJitter = true })
  end
end

function M.setSelectedHeroKey(hk, opts)
  opts = opts or {}
  if not HERO_BARS[hk] then hk = "KNIGHT" end
  selectedHeroKey = hk
  mobilePaneScroll = 0
  characterPreview.setHero(hk, opts)
end

function M.setMobileSheetState(st, opts)
  local nextState = (st == "half") and "half" or "peek"
  if opts and opts.animate then
    animateMobileSheetTo(nextState, opts.playSfx ~= false)
  else
    if nextState == "peek" then mobilePaneScroll = 0 end
    mobileSheetState = nextState
    mobileSheetTarget = (nextState == "half") and 1 or 0
    mobileSheetAnim = mobileSheetTarget
    mobileSheetVel = 0
  end
end

function M.setMobileTab(tab)
  if tab == "combat" or tab == "arsenal" then
    mobileTab = "combat"
    mobilePaneScroll = 0
  elseif tab == "record" or tab == "stats" or tab == "bio" then
    mobileTab = "record"
    mobilePaneScroll = 0
  end
end

function M.setPoseMode(mode, opts)
  if mode == "idle" or mode == "combat" or mode == "skill" then
    poseMode = mode
    characterPreview.setPose(mode, opts)
  end
end

function M.setDeterministicStageTime(sec, poseFrame)
  clock = sec or 0
  characterPreview.setDeterministicTime(sec, poseFrame)
end

function M.getStagePreview() return characterPreview end
function M.openLockedHeroModal(hk) lockedModalHeroKey = hk or selectedHeroKey end
function M.closeLockedHeroModal() lockedModalHeroKey = nil end

function M.stepHero(delta)
  local idx = 1
  for i, k in ipairs(HERO_ORDER) do
    if k == selectedHeroKey then idx = i; break end
  end
  idx = ((idx - 1 + delta) % #HERO_ORDER) + 1
  M.setSelectedHeroKey(HERO_ORDER[idx])
end

function M.triggerStartAction()
  if progression.isHeroUnlocked(selectedHeroKey) then
    audio.play("warp", 0.9, { noJitter = true })
    if callbacks.onStartRun then callbacks.onStartRun(selectedHeroKey) end
  else
    lockedModalHeroKey = selectedHeroKey
    audio.play("click", 0.75, { noJitter = true })
  end
end

function M.update(dt)
  clock = clock + dt
  characterPreview.update(dt)
  facing = characterPreview.getFacing()

  if not sheetDragActive then
    local diff = mobileSheetTarget - mobileSheetAnim
    if abs(diff) > 0.001 or abs(mobileSheetVel) > 0.005 then
      local stiffness, damping = 260, 26
      local stepDt = min(dt, 0.05) * 0.5
      for _ = 1, 2 do
        local force = (mobileSheetTarget - mobileSheetAnim) * stiffness - mobileSheetVel * damping
        mobileSheetVel = mobileSheetVel + force * stepDt
        mobileSheetAnim = mobileSheetAnim + mobileSheetVel * stepDt
      end
      if abs(mobileSheetTarget - mobileSheetAnim) < 0.0015 and abs(mobileSheetVel) < 0.008 then
        mobileSheetAnim = mobileSheetTarget
        mobileSheetVel = 0
      end
    end
  end
end

local function isHeroLockedFn(hk)
  return not progression.isHeroUnlocked(hk)
end

local function getHeroColor(hk, unlocked)
  if unlocked == false then
    return { 116/255, 125/255, 140/255, 1 }
  end
  local r, g, b = theme.hexToRgb(theme.HERO_COLORS[hk] or "#f1c40f", 1)
  return { r, g, b, 1 }
end

local function getUnlockedCount()
  local n = 0
  for _, hk in ipairs(HERO_ORDER) do
    if progression.isHeroUnlocked(hk) then n = n + 1 end
  end
  return n
end

local function getAchievementInfo(heroKey)
  local achId = HERO_UNLOCK_ACH[heroKey]
  if not achId then return nil, { current = 0, target = 1, ratio = 0 }, "", "" end
  local achObj = nil
  for _, a in ipairs(progression.getAchievements()) do
    if a.id == achId then achObj = a; break end
  end
  local prog = achObj and progression.getAchievementProgress(achObj) or { current = 0, target = 1, ratio = 0 }
  local title = i18n.t("achievements." .. achId .. ".title")
  local desc = i18n.t("achievements." .. achId .. ".description", { target = prog.target })
  return achId, prog, title, desc
end

-- ============================================================================
-- DESKTOP TOP BAR (character-select.css:82-370)
-- ============================================================================

local function drawLanguageDropdown(anchorX, anchorY, anchorW, viewW, viewH, alignRight)
  local langs = i18n.getLanguages()
  local curLang = i18n.getLanguage()
  widgets.registerBlocker("char_lang_blocker", 0, 0, viewW, viewH, function()
    langDropdownOpen = false
  end)
  local dw, rowH, hdrH = 152, 30, 26
  local dh = hdrH + #langs * rowH + 10
  local dx = alignRight and (anchorX + anchorW - dw) or max(8, anchorX + anchorW - dw)
  if dx < 8 then dx = 8 end
  local dy = anchorY + 4

  -- Shadow + panel
  lg.setColor(0, 0, 0, 0.72)
  lg.rectangle("fill", dx + 2, dy + 5, dw, dh, 10, 10)
  lg.setColor(6/255, 10/255, 22/255, 0.98)
  lg.rectangle("fill", dx, dy, dw, dh, 10, 10)
  lg.setColor(255/255, 209/255, 102/255, 0.42)
  lg.setLineWidth(1.2)
  lg.rectangle("line", dx, dy, dw, dh, 10, 10)

  -- Header
  csw.drawStar4(dx + 14, dy + hdrH * 0.5, 4, theme.C.astroGold, 0.95)
  lg.setFont(theme.font("cinzel", 9, 800))
  lg.setColor(theme.C.astroGold[1], theme.C.astroGold[2], theme.C.astroGold[3], 0.95)
  lg.print(theme.utf8Upper(i18n.t("settings.language.label")), dx + 24, dy + 8)
  lg.setColor(1, 1, 1, 0.10)
  lg.line(dx + 8, dy + hdrH, dx + dw - 8, dy + hdrH)

  for idx, l in ipairs(langs) do
    local ry = dy + hdrH + 4 + (idx - 1) * rowH
    local isSel = (l.code == curLang)
    local hit = widgets.registerRect("lang_opt_" .. l.code, dx + 6, ry, dw - 12, rowH - 3, function()
      i18n.setLanguage(l.code)
      progression.setSetting("language", l.code)
      langDropdownOpen = false
    end)
    if isSel then
      lg.setColor(255/255, 209/255, 102/255, 0.14)
      lg.rectangle("fill", dx + 6, ry, dw - 12, rowH - 3, 6, 6)
      lg.setColor(255/255, 209/255, 102/255, 0.55)
      lg.rectangle("line", dx + 6, ry, dw - 12, rowH - 3, 6, 6)
    elseif hit.hovered then
      lg.setColor(1, 1, 1, 0.06)
      lg.rectangle("fill", dx + 6, ry, dw - 12, rowH - 3, 6, 6)
    end
    -- Badge
    lg.setColor(0, 0, 0, 0.5)
    lg.rectangle("fill", dx + 12, ry + 5, 24, 17, 4, 4)
    lg.setFont(theme.font("outfit", 8.5, 900))
    lg.setColor(isSel and theme.C.astroGold[1] or 0.72, isSel and theme.C.astroGold[2] or 0.78, isSel and theme.C.astroGold[3] or 0.86, 1)
    lg.printf(l.short, dx + 12, ry + 8, 24, "center")
    lg.setFont(theme.font("outfit", 11, isSel and 700 or 500))
    lg.setColor(isSel and 1 or 0.82, isSel and 1 or 0.86, isSel and 1 or 0.92, 1)
    lg.print(l.label, dx + 42, ry + 6)
    if isSel then
      csw.drawStar4(dx + dw - 18, ry + (rowH - 3) * 0.5, 3.8, theme.C.astroGold, 1)
    end
  end
  lg.setLineWidth(1)
end

local function computeUiScale(viewW, viewH)
  return max(0.92, min(1.32, min(viewW / 1280, viewH / 720)))
end

local function drawRelicButton(id, x, y, w, h, label, iconName, hoverColor, pipOn, pipKind, onClick, opts)
  opts = opts or {}
  local hit = widgets.registerRect(id, x, y, w, h, onClick)
  local lift = hit.hovered and -1.5 or 0
  local by = y + lift
  local cut = opts.cut or 6
  local emphasized = opts.emphasized == true
  local baseFill = emphasized and { 42/255, 30/255, 10/255, 0.90 } or { 12/255, 18/255, 34/255, 0.78 }
  local fill = hit.hovered and { hoverColor[1] * 0.16 + 0.04, hoverColor[2] * 0.16 + 0.05, hoverColor[3] * 0.16 + 0.09, 0.96 } or baseFill
  local baseBd = emphasized and { hoverColor[1], hoverColor[2], hoverColor[3], 0.68 } or { 1, 1, 1, 0.18 }
  local bd = hit.hovered and hoverColor or baseBd
  local fg = (hit.hovered or emphasized) and hoverColor or { 218/255, 228/255, 240/255, 1 }

  if hit.hovered or emphasized then
    lg.setColor(hoverColor[1], hoverColor[2], hoverColor[3], hit.hovered and 0.22 or 0.10)
    theme.drawChamferRect("fill", x - 2, by - 2, w + 4, h + 4, cut + 1)
  end
  lg.setColor(0, 0, 0, 0.48)
  theme.drawChamferRect("fill", x, by + 3, w, h, cut)
  lg.setColor(fill[1], fill[2], fill[3], fill[4])
  theme.drawChamferRect("fill", x, by, w, h, cut)
  lg.setColor(bd[1], bd[2], bd[3], bd[4] or 1)
  lg.setLineWidth(emphasized and 1.3 or 1.1)
  theme.drawChamferRect("line", x, by, w, h, cut)
  lg.setLineWidth(1)

  local f = theme.font("cinzel", opts.fontSize or 10.5, 800)
  local iconSz = opts.iconSize or 14
  local hasLbl = (label and label ~= "")
  if hasLbl then
    local tw = iconSz + 6 + f:getWidth(label)
    local sx = x + (w - tw) * 0.5
    vectorIcons.drawNavIcon(iconName, sx + iconSz * 0.5, by + h * 0.5, iconSz, fg, 1)
    lg.setFont(f)
    lg.setColor(fg[1], fg[2], fg[3], 1)
    lg.print(label, sx + iconSz + 6, by + (h - f:getHeight()) * 0.5)
  else
    vectorIcons.drawNavIcon(iconName, x + w * 0.5, by + h * 0.5, iconSz, fg, 1)
  end

  if pipOn then
    csw.drawRelicPip(x + w - 2, by + 2, hoverColor, pipKind, clock, not hasLbl)
  end
end

local function drawDesktopTopBar(viewW, accentRgb, hr, hg, hb, S)
  local C = theme.C
  S = S or 1
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(9.5, v * S) end

  local padX = sc(20)
  local hdrY, hdrH = sc(10), sc(56)
  local hdrW = viewW - padX * 2
  local cut = sc(10)

  -- Sleek chamfered dark obsidian bar with hero-colored lower accent rule
  lg.setColor(6/255, 10/255, 22/255, 0.84)
  theme.drawChamferRect("fill", padX, hdrY, hdrW, hdrH, cut)
  lg.setColor(1, 1, 1, 0.08)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", padX, hdrY, hdrW, hdrH, cut)
  lg.setColor(0, 245/255, 212/255, 0.20)
  lg.setLineWidth(1.4)
  lg.line(padX + cut, hdrY + hdrH, padX + hdrW - cut, hdrY + hdrH)
  csw.drawFadeRule(padX + cut, hdrY + hdrH, min(sc(300), hdrW * 0.28), accentRgb, "right_to_left", 0.95)
  lg.setLineWidth(1)

  -- Left Brand Group: HORD SLAYER + ALTAR DOS CONDENADOS subtitle
  local bx = padX + sc(18)
  local tf = theme.font("deco", fs(18.5), 900)
  local brandTxt = theme.utf8Upper(i18n.t("characterSelect.brandTitle"))
  if brandTxt == "CHARACTERSELECT.BRANDTITLE" then brandTxt = "HORD SLAYER" end
  lg.setFont(tf)
  lg.setColor(0, 0, 0, 0.88)
  lg.print(brandTxt, bx + 2, hdrY + sc(11))
  lg.setColor(hr, hg, hb, 0.28)
  lg.print(brandTxt, bx - 1, hdrY + sc(9))
  lg.print(brandTxt, bx + 1, hdrY + sc(9))
  lg.setColor(1, 1, 1, 1)
  lg.print(brandTxt, bx, hdrY + sc(9))

  local subF = theme.font("cinzel", fs(9.0), 800)
  local subTxt = theme.utf8Upper(i18n.t("characterSelect.title"))
  csw.drawStar4(bx + sc(4), hdrY + sc(41), sc(3.5), accentRgb, 0.95)
  theme.drawTrackedText(subTxt, bx + sc(12), hdrY + sc(35), nil, subF, { hr, hg, hb, 0.92 }, "left", 1.5 * S)

  -- Right Utilities (right-to-left: [Exit] [Settings] | Souls readout | [Achievements] [Bestiary] [Astrolabe*])
  local unseenBest = progression.getUnseenBestiaryCount()
  local unseenAch = progression.getUnseenAchievementsCount()
  local canTalent = progression.canAffordAnyMetaUpgrade()

  local rx = padX + hdrW - sc(14)
  local bh = sc(34)
  local by = hdrY + floor((hdrH - bh) * 0.5)
  local btnCut = sc(6)
  local btnFontSz = fs(10.5)
  local iconSz = sc(14.5)

  -- Quit button (desktop only)
  if love._os ~= "Android" then
    local qSz = bh
    rx = rx - qSz
    drawRelicButton("nav_quit", rx, by, qSz, bh, "", "power_exit", C.crimsonBright, false, nil, function()
      if callbacks.onQuit then callbacks.onQuit() else love.event.quit() end
    end, { cut = btnCut, iconSize = iconSz })
    rx = rx - sc(8)
  end

  -- Settings button (opens reused pauseModal settings grid)
  local sSz = bh
  rx = rx - sSz
  drawRelicButton("nav_settings", rx, by, sSz, bh, "", "settings_gear", C.cyan, false, nil, function()
    if callbacks.onOpenSettings then callbacks.onOpenSettings() end
  end, { cut = btnCut, iconSize = iconSz })

  -- Subtle vertical divider
  rx = rx - sc(12)
  lg.setColor(1, 1, 1, 0.14)
  lg.line(rx, by + sc(6), rx, by + bh - sc(6))
  rx = rx - sc(14)

  -- Passive Souls economy readout (NO button border — clearly data, not a button!)
  local soulsLbl = theme.utf8Upper(i18n.t("characterSelect.souls"))
  local soulsVal = i18n.formatNumber(progression.getGold())
  local vf = theme.font("cinzel", fs(13.5), 900)
  local lf = theme.font("outfit", fs(9.0), 800)
  local soulsTextW = max(vf:getWidth(soulsVal), lf:getWidth(soulsLbl))
  local soulsBlockW = sc(22) + soulsTextW
  rx = rx - soulsBlockW
  vectorIcons.drawNavIcon("souls_star", rx + sc(8), by + bh * 0.5, sc(15), C.astroGold, 1)
  lg.setFont(vf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(soulsVal, rx + sc(22), by + sc(2))
  lg.setFont(lf)
  lg.setColor(168/255, 178/255, 196/255, 0.92)
  lg.print(soulsLbl, rx + sc(22), by + sc(19))

  -- Subtle vertical divider
  rx = rx - sc(14)
  lg.setColor(1, 1, 1, 0.14)
  lg.line(rx, by + sc(6), rx, by + bh - sc(6))
  rx = rx - sc(12)

  -- Meta-progression buttons (Astrolabe emphasized as primary gold progression hub)
  local navF = theme.font("cinzel", btnFontSz, 800)
  local achLbl = theme.utf8Upper(i18n.t("characterSelect.achievements"))
  local bestLbl = theme.utf8Upper(i18n.t("characterSelect.bestiary"))
  local talLbl = theme.utf8Upper(i18n.t("characterSelect.talents"))

  local achW = max(sc(126), ceil(navF:getWidth(achLbl) + iconSz + sc(26)))
  rx = rx - achW
  drawRelicButton("nav_ach", rx, by, achW, bh, achLbl, "achievements_star", C.amethystLight, unseenAch > 0, "achievements", function()
    if callbacks.onOpenAchievements then callbacks.onOpenAchievements("JOURNEY") end
  end, { cut = btnCut, fontSize = btnFontSz, iconSize = iconSz })

  rx = rx - sc(8)
  local bestW = max(sc(114), ceil(navF:getWidth(bestLbl) + iconSz + sc(26)))
  rx = rx - bestW
  drawRelicButton("nav_bestiary", rx, by, bestW, bh, bestLbl, "bestiary_book", C.cyan, unseenBest > 0, "bestiary", function()
    if callbacks.onOpenBestiary then callbacks.onOpenBestiary() end
  end, { cut = btnCut, fontSize = btnFontSz, iconSize = iconSz })

  rx = rx - sc(8)
  local talW = max(sc(134), ceil(navF:getWidth(talLbl) + iconSz + sc(28)))
  rx = rx - talW
  drawRelicButton("nav_talents", rx, by, talW, bh, talLbl, "astrolabe_star", C.astroGold, canTalent, "talents", function()
    if callbacks.onOpenTalents then callbacks.onOpenTalents() end
  end, { cut = btnCut, fontSize = btnFontSz, iconSize = iconSz, emphasized = true })

  return { x = rx, y = by + bh, w = sc(120) }
end

-- ============================================================================
-- DESKTOP ALA 1: ROSTER WING (character-select.css:411-855)
-- ============================================================================

local function drawRosterWing(x, y, w, h, interactive)
  local C = theme.C
  theme.drawRoundedPanel(x, y, w, h, 14, nil, { 0, 245/255, 212/255, 0.22 }, 1.2, OPT_PANEL)

  -- Header: ARQUÉTIPOS (cyan) + X/5 DESPERTOS badge
  local hdrY = y + 12
  lg.setFont(theme.font("cinzel", 11, 800))
  lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 1)
  lg.print(theme.utf8Upper(i18n.t("characterSelect.archetypes")), x + 14, hdrY)

  local badgeTxt = theme.utf8Upper(i18n.t("characterSelect.awakened", { current = getUnlockedCount(), total = #HERO_ORDER }))
  local bf = theme.font("cinzel", 8.5, 800)
  local bw = bf:getWidth(badgeTxt) + 14
  local bx = x + w - 14 - bw
  lg.setColor(255/255, 209/255, 102/255, 0.14)
  lg.rectangle("fill", bx, hdrY - 1, bw, 17, 4, 4)
  lg.setColor(255/255, 209/255, 102/255, 0.38)
  lg.setLineWidth(1.0)
  lg.rectangle("line", bx, hdrY - 1, bw, 17, 4, 4)
  lg.setFont(bf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.printf(badgeTxt, bx, hdrY + 2.5, bw, "center")

  lg.setColor(0, 245/255, 212/255, 0.16)
  lg.line(x + 14, hdrY + 23, x + w - 14, hdrY + 23)

  -- 5 fixed 64px obsidian plates (never stretched to the bottom!)
  local cardGap = 9
  local cardH = 64
  local listTop = hdrY + 33
  for i, hk in ipairs(HERO_ORDER) do
    local isSel = (hk == selectedHeroKey)
    local isUnl = progression.isHeroUnlocked(hk)
    local def = heroIndex.getCharacter(hk)
    local ar, ag, ab = theme.hexToRgb(theme.HERO_COLORS[hk] or "#f1c40f", 1)
    local accentCol = { ar, ag, ab }
    local cy = listTop + (i - 1) * (cardH + cardGap)
    local cx = x + 13
    local cw = w - 26

    local hit = { hovered = false }
    if interactive ~= false then
      hit = widgets.registerRect("hero_" .. hk, cx, cy, cw, cardH, function()
        if hk == selectedHeroKey and not isUnl then
          lockedModalHeroKey = hk
          audio.play("click", 0.75, { noJitter = true })
        else
          M.setSelectedHeroKey(hk)
        end
      end)
    end
    local shiftX = isSel and 4 or (hit.hovered and 3 or 0)
    local px = cx + shiftX

    -- Base fill & border
    if isSel then
      lg.setColor(isUnl and ar or 1, isUnl and ag or 0.46, isUnl and ab or 0.46, 0.24)
      lg.rectangle("fill", px - 3, cy - 3, cw + 6, cardH + 6, 12, 12)
      local bg = isUnl and { 0.08 + ar * 0.10, 0.11 + ag * 0.10, 0.20 + ab * 0.10, 0.96 } or { 45/255, 14/255, 25/255, 0.96 }
      lg.setColor(bg[1], bg[2], bg[3], bg[4])
      lg.rectangle("fill", px, cy, cw, cardH, 10, 10)
    else
      local bg = isUnl and { 12/255, 17/255, 30/255, hit.hovered and 0.95 or 0.92 } or { 20/255, 11/255, 17/255, hit.hovered and 0.95 or 0.84 }
      lg.setColor(bg[1], bg[2], bg[3], bg[4])
      lg.rectangle("fill", px, cy, cw, cardH, 10, 10)
    end

    -- Engraved Runic Circuit (.sigil-runic-circuit)
    local circuitCol = isUnl and accentCol or { 1, 118/255, 117/255 }
    local circuitAlpha = isSel and 0.92 or (hit.hovered and 0.68 or 0.22)
    lg.push("all")
    lg.intersectScissor(floor(px), floor(cy), ceil(cw), ceil(cardH))
    csw.drawRunicCircuit(px, cy, cw, cardH, circuitCol, circuitAlpha)
    lg.pop()

    -- Top micro-chamfer highlight
    local hiCol = isSel and (isUnl and accentCol or { 1, 0.46, 0.46 }) or { 1, 1, 1 }
    csw.drawFadeRule(px + 12, cy + 1, cw - 24, hiCol, "center", isSel and 0.9 or (hit.hovered and 0.55 or 0.22))

    -- Outer border
    local bdCol = isUnl and accentCol or { 1, 118/255, 117/255 }
    local bdAlpha = isSel and 0.98 or (hit.hovered and 0.55 or (isUnl and 0.12 or 0.24))
    lg.setColor(isSel and bdCol[1] or (hit.hovered and bdCol[1] or (isUnl and 1 or 1)), isSel and bdCol[2] or (hit.hovered and bdCol[2] or (isUnl and 1 or 0.46)), isSel and bdCol[3] or (hit.hovered and bdCol[3] or (isUnl and 1 or 0.46)), bdAlpha)
    lg.setLineWidth(isSel and 1.5 or 1.2)
    lg.rectangle("line", px, cy, cw, cardH, 10, 10)

    -- Active left focus needle
    if isSel then
      lg.setColor(bdCol[1], bdCol[2], bdCol[3], 1)
      lg.rectangle("fill", px, cy + 2, 3.5, cardH - 4, 2, 2)
    end

    -- Heraldic circular crest medallion (38x38)
    csw.drawCrestMedallion(px + 31, cy + cardH * 0.5, 19, hk, accentCol, isUnl, isSel, false)

    -- 3-line identity block
    local tx = px + 60
    local tw = cw - 70
    local archTag = theme.utf8Upper(i18n.t("heroes." .. hk .. ".title"))
    lg.setFont(theme.font("outfit", 8.2, 800))
    if isSel or hit.hovered then
      lg.setColor(isUnl and ar or 1, isUnl and ag or 0.62, isUnl and ab or 0.62, 0.96)
    else
      lg.setColor(isUnl and 148/255 or 196/255, isUnl and 163/255 or 146/255, isUnl and 184/255 or 156/255, 0.95)
    end
    lg.print(archTag, tx, cy + 11)

    lg.setFont(theme.font("cinzel", 13.5, 800))
    if isSel then
      lg.setColor(1, 1, 1, 1)
    elseif isUnl then
      lg.setColor(241/255, 245/255, 249/255, 0.96)
    else
      lg.setColor(214/255, 222/255, 232/255, 0.92)
    end
    lg.print(theme.utf8Upper(def.name or hk), tx, cy + 23)

    if isUnl then
      lg.setFont(theme.font("outfit", 9.0, 600))
      lg.setColor(148/255, 163/255, 184/255, 0.95)
      lg.print(i18n.t("heroes." .. hk .. ".role"), tx, cy + 43)
      csw.drawDifficultyDiamonds(px + cw - 30, cy + 49, def.difficulty or 1, 3, accentCol, 9, 3.2)
    else
      vectorIcons.drawNavIcon("lock", tx + 5, cy + 49, 9.5, { 1, 148/255, 148/255 }, 0.98)
      lg.setFont(theme.font("outfit", 8.5, 800))
      lg.setColor(1, 152/255, 152/255, 0.98)
      lg.print(theme.utf8Upper(i18n.t("characterSelect.locked")), tx + 13, cy + 43)
    end
  end

  -- Footer: ▲ ▼ NAVEGAR
  local ftrY = y + h - 30
  lg.setColor(1, 1, 1, 0.06)
  lg.setLineWidth(1)
  lg.line(x + 14, ftrY, x + w - 14, ftrY)
  local navTxt = theme.utf8Upper(i18n.t("characterSelect.navigate"):gsub("[▲▼]", ""):gsub("^%s+", ""))
  local nf = theme.font("outfit", 9.8, 700)
  local ntw = 24 + nf:getWidth(navTxt)
  local nsx = x + (w - ntw) * 0.5
  local ncy = ftrY + 15
  csw.drawTriangle(nsx + 4, ncy, 3.5, "up", { 125/255, 142/255, 166/255 }, 0.9)
  csw.drawTriangle(nsx + 14, ncy, 3.5, "down", { 125/255, 142/255, 166/255 }, 0.9)
  lg.setFont(nf)
  lg.setColor(125/255, 142/255, 166/255, 0.95)
  lg.print(navTxt, nsx + 23, ncy - nf:getHeight() * 0.5)
end

-- ============================================================================
-- DESKTOP HORIZONTAL HERO DOCK (replaces empty left sidebar)
-- ============================================================================

local function drawHorizontalHeroDock(areaX, areaW, dockY, S)
  local C = theme.C
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(9, v * S) end

  local dockW = min(areaW - sc(24), sc(780))
  local dockX = floor(areaX + (areaW - dockW) * 0.5)
  local headerH = sc(22)
  local gap = sc(10)
  local cardW = floor((dockW - gap * (#HERO_ORDER - 1)) / #HERO_ORDER)
  local cardH = sc(84)

  -- Subtle header strip: ARQUÉTIPOS [1/5 DESPERTOS]  ...  ← / → TROCAR ARQUÉTIPO
  local hf = theme.font("cinzel", fs(9.8), 800)
  local archLbl = theme.utf8Upper(i18n.t("characterSelect.archetypes"))
  lg.setFont(hf)
  lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.95)
  lg.print(archLbl, dockX + sc(2), dockY + sc(2))

  local badgeTxt = theme.utf8Upper(i18n.t("characterSelect.awakened", { current = getUnlockedCount(), total = #HERO_ORDER }))
  local bf = theme.font("cinzel", fs(8.6), 800)
  local bw = bf:getWidth(badgeTxt) + sc(14)
  local bx = dockX + hf:getWidth(archLbl) + sc(12)
  local bh = sc(17)
  lg.setColor(255/255, 209/255, 102/255, 0.14)
  theme.drawChamferRect("fill", bx, dockY, bw, bh, sc(4))
  lg.setColor(255/255, 209/255, 102/255, 0.45)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", bx, dockY, bw, bh, sc(4))
  lg.setFont(bf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.printf(badgeTxt, bx, dockY + (bh - bf:getHeight()) * 0.5, bw, "center")

  local hintTxt = theme.utf8Upper(i18n.t("characterSelect.navigateHorizontal"))
  if hintTxt == "CHARACTERSELECT.NAVIGATEHORIZONTAL" then hintTxt = "← / → TROCAR ARQUÉTIPO" end
  local hintF = theme.font("outfit", fs(9.5), 700)
  lg.setFont(hintF)
  lg.setColor(168/255, 182/255, 202/255, 0.92)
  lg.printf(hintTxt, dockX, dockY + sc(2), dockW - sc(2), "right")

  -- 5 horizontal chamfered hero plates
  local cardsY = dockY + headerH
  local totalRowW = cardW * #HERO_ORDER + gap * (#HERO_ORDER - 1)
  local startX = floor(dockX + (dockW - totalRowW) * 0.5)
  local cut = sc(8)

  for i, hk in ipairs(HERO_ORDER) do
    local isSel = (hk == selectedHeroKey)
    local isUnl = progression.isHeroUnlocked(hk)
    local def = heroIndex.getCharacter(hk)
    local ar, ag, ab = theme.hexToRgb(theme.HERO_COLORS[hk] or "#f1c40f", 1)
    local accentCol = { ar, ag, ab }
    local cx = startX + (i - 1) * (cardW + gap)

    local hit = widgets.registerRect("dock_hero_" .. hk, cx, cardsY, cardW, cardH, function()
      if hk == selectedHeroKey and not isUnl then
        lockedModalHeroKey = hk
        audio.play("click", 0.75, { noJitter = true })
      else
        M.setSelectedHeroKey(hk)
      end
    end)

    local lift = isSel and -3 or (hit.hovered and -1.5 or 0)
    local py = cardsY + lift

    -- Outer glow on active
    if isSel then
      lg.setColor(isUnl and ar or 1, isUnl and ag or 0.52, isUnl and ab or 0.52, 0.24)
      theme.drawChamferRect("fill", cx - 3, py - 3, cardW + 6, cardH + 6, cut + 2)
    end
    -- Drop shadow
    lg.setColor(0, 0, 0, 0.62)
    theme.drawChamferRect("fill", cx, py + 4, cardW, cardH, cut)

    -- Card background (readable slate-wine for locked cards, deep obsidian-tinted for unlocked)
    if isSel then
      if isUnl then
        lg.setColor(0.06 + ar * 0.11, 0.09 + ag * 0.11, 0.18 + ab * 0.10, 0.96)
      else
        lg.setColor(52/255, 20/255, 32/255, 0.96)
      end
    elseif isUnl then
      lg.setColor(12/255, 18/255, 32/255, hit.hovered and 0.96 or 0.90)
    else
      lg.setColor(28/255, 16/255, 24/255, hit.hovered and 0.96 or 0.88)
    end
    theme.drawChamferRect("fill", cx, py, cardW, cardH, cut)

    -- Top focus bar on active
    if isSel then
      local tc = isUnl and accentCol or { 1, 148/255, 148/255 }
      lg.setColor(tc[1], tc[2], tc[3], 1)
      lg.rectangle("fill", cx + cut, py, cardW - cut * 2, 3)
    end

    -- Border
    local bdCol = isUnl and accentCol or { 1, 148/255, 148/255 }
    local bdAlpha = isSel and 0.98 or (hit.hovered and 0.65 or (isUnl and 0.24 or 0.36))
    lg.setColor(bdCol[1], bdCol[2], bdCol[3], bdAlpha)
    lg.setLineWidth(isSel and 1.5 or 1.1)
    theme.drawChamferRect("line", cx, py, cardW, cardH, cut)

    -- Medallion centered above name (generous clearance for lock badge)
    local medR = sc(14.5)
    csw.drawCrestMedallion(cx + cardW * 0.5, py + sc(23), medR, hk, accentCol, isUnl, isSel, false)

    -- Name (UTF-8 uppercase)
    local shortName = theme.utf8Upper((def.name or hk):match("%S+$") or hk)
    local nf = theme.font("cinzel", fs(11.2), 800)
    lg.setFont(nf)
    if isSel then
      lg.setColor(1, 1, 1, 1)
    elseif isUnl then
      lg.setColor(238/255, 244/255, 250/255, 0.96)
    else
      lg.setColor(218/255, 226/255, 236/255, 0.94)
    end
    lg.printf(shortName, cx + sc(4), py + sc(48), cardW - sc(8), "center")

    -- Bottom row: difficulty diamonds for unlocked, lock + achievement progress for locked
    if isUnl then
      local diff = def.difficulty or 1
      local dSpacing = sc(9.5)
      local dStartX = cx + cardW * 0.5 - ((3 - 1) * dSpacing) * 0.5
      csw.drawDifficultyDiamonds(dStartX, py + sc(70), diff, 3, accentCol, dSpacing, sc(3.1))
    else
      local _, prog = getAchievementInfo(hk)
      local reqTxt = (prog and prog.target and prog.target > 0)
        and (i18n.formatNumber(prog.current) .. "/" .. i18n.formatNumber(prog.target))
        or theme.utf8Upper(i18n.t("characterSelect.locked"))
      local rf = theme.font("outfit", fs(9.0), 800)
      local lIconSz = sc(9.5)
      local tw = lIconSz + sc(4) + rf:getWidth(reqTxt)
      local rx = cx + (cardW - tw) * 0.5
      vectorIcons.drawNavIcon("lock", rx + lIconSz * 0.5, py + sc(70), lIconSz, { 1, 162/255, 162/255 }, 1)
      lg.setFont(rf)
      lg.setColor(1, 168/255, 168/255, 0.98)
      lg.print(reqTxt, rx + lIconSz + sc(4), py + sc(70) - rf:getHeight() * 0.5)
    end
  end
  lg.setLineWidth(1)
  return headerH + cardH
end

-- ============================================================================
-- DESKTOP ALA 2: ARCHETYPE BEACON (kept exported for legacy QA sheet)
-- ============================================================================

local function drawArchetypeBeacon(centerX, centerW, by, heroKey, unlocked)
  local r, g, b = theme.hexToRgb(theme.HERO_COLORS[heroKey] or "#f1c40f", 1)
  local col = unlocked and { r, g, b } or { 1, 159/255, 159/255 }
  local bdCol = unlocked and { r, g, b, 0.85 } or { 1, 118/255, 117/255, 0.55 }
  local txt = theme.utf8Upper(i18n.t("heroes." .. heroKey .. ".title"))
  local f = theme.font("cinzel", 11, 900)
  local tw = f:getWidth(txt) + #txt * 1.6 + (unlocked and 0 or 16)
  local pw = max(128, tw + 38)
  local ph = 28
  local px = floor(centerX + (centerW - pw) * 0.5 + 0.5)

  if not unlocked then
    widgets.registerRect("stage_beacon_lock", px, by, pw, ph, function()
      lockedModalHeroKey = heroKey
    end)
  end

  -- Soft outer halo
  lg.setColor(col[1], col[2], col[3], 0.16)
  lg.rectangle("fill", px - 4, by - 3, pw + 8, ph + 6, 17, 17)
  lg.setColor(0, 0, 0, 0.72)
  lg.rectangle("fill", px, by + 3, pw, ph, 14, 14)
  lg.setColor(6/255, 10/255, 22/255, 0.86)
  lg.rectangle("fill", px, by, pw, ph, 14, 14)
  lg.setColor(bdCol[1], bdCol[2], bdCol[3], bdCol[4])
  lg.setLineWidth(1.2)
  lg.rectangle("line", px, by, pw, ph, 14, 14)
  lg.setLineWidth(1)

  if unlocked then
    theme.drawTrackedText(txt, px, by + (ph - f:getHeight()) * 0.5, pw, f, col, "center", 1.6)
  else
    theme.drawTrackedText(txt, px - 7, by + (ph - f:getHeight()) * 0.5, pw, f, col, "center", 1.6)
    vectorIcons.drawNavIcon("lock", px + pw - 16, by + ph * 0.5, 11, { 1, 118/255, 117/255 }, 1)
  end
end

-- ============================================================================
-- DESKTOP ALA 3: TABBED DOSSIER (COMBATE | REGISTRO & LORE)
-- ============================================================================

local function drawLoadoutCard(x, y, w, h, tag, chipTxt, chipIsCooldown, title, desc, iconKind, heroKey, accentRgb, showAoe, S, alphaMul)
  local C = theme.C
  S = S or 1
  local a = alphaMul or 1
  if a <= 0.01 then return end
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(9, v * S) end
  local cut = sc(6)

  lg.setColor(12/255, 19/255, 36/255, 0.84 * a)
  theme.drawChamferRect("fill", x, y, w, h, cut)
  lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.24 * a)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", x, y, w, h, cut)
  -- Left accent tick
  lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.78 * a)
  lg.rectangle("fill", x, y + cut + 1, 2.5, max(8, h - (cut + 1) * 2))

  -- Square chamfered icon box
  local ibs = sc(30)
  local ibx, iby = x + sc(10), y + sc(9)
  lg.setColor(0, 0, 0, 0.58 * a)
  theme.drawChamferRect("fill", ibx, iby, ibs, ibs, sc(5))
  lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.85 * a)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", ibx, iby, ibs, ibs, sc(5))
  if iconKind == "weapon" then
    vectorIcons.drawHeroEmblem(heroKey, ibx + ibs * 0.5, iby + ibs * 0.5, sc(17), accentRgb, a)
  elseif iconKind == "skill" then
    vectorIcons.drawNavIcon("pose_power", ibx + ibs * 0.5, iby + ibs * 0.5, sc(15), accentRgb, a)
  else
    vectorIcons.drawNavIcon("pose_idle", ibx + ibs * 0.5, iby + ibs * 0.5, sc(15), accentRgb, a)
  end

  local aoeW = sc(96)
  local rightReserve = showAoe and (aoeW + sc(14)) or sc(10)
  local ix = ibx + ibs + sc(10)
  local iw = w - (ix - x) - rightReserve

  -- Header line: tag + optional chip
  lg.setFont(theme.font("cinzel", fs(8.8), 800))
  lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.96 * a)
  lg.print(theme.utf8Upper(tag), ix, y + sc(8))

  if chipTxt and chipTxt ~= "" then
    local cf = theme.font("outfit", fs(8.8), 800)
    local cw = cf:getWidth(chipTxt) + (chipIsCooldown and sc(22) or sc(12))
    local ch = sc(17)
    local cx = ix + iw - cw
    local cy = y + sc(6)
    lg.setColor(0, 0, 0, 0.56 * a)
    theme.drawChamferRect("fill", cx, cy, cw, ch, sc(3))
    if chipIsCooldown then
      lg.setColor(0, 245/255, 212/255, 0.45 * a)
      theme.drawChamferRect("line", cx, cy, cw, ch, sc(3))
      vectorIcons.drawNavIcon("stopwatch", cx + sc(8.5), cy + ch * 0.5, sc(10), C.cyan, a)
      lg.setFont(cf)
      lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], a)
      lg.print(chipTxt, cx + sc(16), cy + (ch - cf:getHeight()) * 0.5)
    else
      lg.setColor(1, 1, 1, 0.18 * a)
      theme.drawChamferRect("line", cx, cy, cw, ch, sc(3))
      lg.setFont(cf)
      lg.setColor(218/255, 228/255, 240/255, 0.98 * a)
      lg.printf(chipTxt, cx, cy + (ch - cf:getHeight()) * 0.5, cw, "center")
    end
  end

  -- Title
  lg.setFont(theme.font("cinzel", fs(12.2), 800))
  lg.setColor(1, 1, 1, 0.98 * a)
  lg.print(title, ix, y + sc(22))

  -- Exclusive AOE micro-diagram box (wider so CONE FRONTAL never squishes)
  if showAoe then
    local ah = sc(44)
    local ax, ay = x + w - aoeW - sc(8), y + sc(7)
    lg.setColor(6/255, 10/255, 22/255, 0.90 * a)
    theme.drawChamferRect("fill", ax, ay, aoeW, ah, sc(5))
    lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.25 * a)
    theme.drawChamferRect("line", ax, ay, aoeW, ah, sc(5))
    vectorIcons.drawSkillAoePattern(heroKey, ax + aoeW * 0.5, ay + sc(15.5), sc(22), accentRgb, 0.98 * a)
    local aoeTag = theme.utf8Upper(i18n.t("heroes." .. heroKey .. ".aoe.tag"))
    local af = theme.font("outfit", fs(7.8), 800)
    local maxTagW = aoeW - sc(8)
    local rawW = af:getWidth(aoeTag)
    local sx = (rawW > maxTagW) and (maxTagW / rawW) or 1
    lg.setFont(af)
    lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.98 * a)
    lg.print(aoeTag, ax + (aoeW - rawW * sx) * 0.5, ay + sc(30), 0, sx, 1)
  end

  -- Description (larger, readable contrast)
  local descY = y + (showAoe and sc(56) or sc(46))
  local descMaxLines = (h - (descY - y) > sc(34)) and 3 or 2
  theme.drawWrappedText(desc, x + sc(12), descY, w - sc(22), theme.font("outfit", fs(11.0), 500), { 208/255, 218/255, 232/255, 0.98 * a }, "left", descMaxLines)
  lg.setLineWidth(1)
end

-- Disciplined Combat Matrix (hero accent / amber gold palette instead of rainbow neon)
local function drawCombatMatrixCard(x, y, w, h, heroKey, unlocked, accentRgb, S, alphaMul)
  local C = theme.C
  S = S or 1
  local a = alphaMul or 1
  if a <= 0.01 then return h end
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(9, v * S) end
  local cut = sc(8)

  lg.setColor(10/255, 16/255, 32/255, 0.82 * a)
  theme.drawChamferRect("fill", x, y, w, h, cut)
  lg.setColor(1, 1, 1, 0.12 * a)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", x, y, w, h, cut)

  local padX = sc(14)
  local mtf = theme.font("cinzel", fs(9.5), 900)
  local mTitle = theme.utf8Upper(i18n.t("characterSelect.combatMatrix"))
  lg.setFont(mtf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], a)
  lg.print(mTitle, x + padX, y + sc(10))
  local lx = x + padX + mtf:getWidth(mTitle) + sc(10)
  if lx < x + w - padX then
    csw.drawFadeRule(lx, y + sc(16), (x + w - padX) - lx, C.astroGold, "right_to_left", 0.35 * a)
  end

  local bars = HERO_BARS[heroKey] or HERO_BARS.KNIGHT
  local items = {
    { k = "dano", lbl = theme.utf8Upper(i18n.t("characterSelect.damage")) },
    { k = "area", lbl = theme.utf8Upper(i18n.t("characterSelect.area")) },
    { k = "vel",  lbl = theme.utf8Upper(i18n.t("characterSelect.speed")) },
    { k = "res",  lbl = theme.utf8Upper(i18n.t("characterSelect.resilience")) },
  }
  local barFrom = unlocked and { max(0.18, accentRgb[1] * 0.62), max(0.14, accentRgb[2] * 0.50), max(0.08, accentRgb[3] * 0.32) } or { 0.30, 0.34, 0.42 }
  local barTo = unlocked and { min(1, accentRgb[1] * 0.85 + 0.15), min(1, accentRgb[2] * 0.85 + 0.15), min(1, accentRgb[3] * 0.80 + 0.12) } or { 0.58, 0.64, 0.72 }

  local colW = (w - padX * 2 - sc(18)) * 0.5
  local rowGap = max(sc(22), floor((h - sc(38)) * 0.5))
  local rowStartY = y + sc(32)
  local lf = theme.font("outfit", fs(9.4), 800)
  local vf = theme.font("mono", fs(9.6), 700)
  local lblW = sc(38)
  local valW = sc(26)
  for idx, it in ipairs(items) do
    local ci = (idx - 1) % 2
    local ri = floor((idx - 1) / 2)
    local bx = x + padX + ci * (colW + sc(18))
    local by = rowStartY + ri * rowGap
    lg.setFont(lf)
    lg.setColor(226/255, 232/255, 240/255, 0.96 * a)
    lg.print(it.lbl, bx, by + sc(1))

    local trX = bx + lblW
    local trW = max(sc(30), colW - lblW - valW - sc(4))
    if a > 0.99 then
      csw.drawLaserBar(trX, by + sc(2.5), trW, sc(10), bars[it.k] / 5, barFrom, barTo)
    else
      lg.setColor(0, 0, 0, 0.68 * a)
      lg.rectangle("fill", trX, by + sc(2.5), trW, sc(10), 2, 2)
      local fw = max(4, trW * (bars[it.k] / 5))
      lg.setColor(barTo[1], barTo[2], barTo[3], 0.96 * a)
      lg.rectangle("fill", trX, by + sc(2.5) + 0.5, fw, sc(10) - 1, 2, 2)
      lg.setColor(1, 1, 1, 0.14 * a)
      lg.rectangle("line", trX, by + sc(2.5), trW, sc(10), 2, 2)
    end

    lg.setFont(vf)
    lg.setColor(unlocked and C.astroGold[1] or 0.78, unlocked and C.astroGold[2] or 0.82, unlocked and C.astroGold[3] or 0.88, 0.98 * a)
    lg.printf(bars[it.k] .. "/5", bx + colW - valW, by + sc(1), valW, "right")
  end
  lg.setLineWidth(1)
  return h
end

-- Legacy combined telemetry painter kept exported for compatibility
local function drawTelemetryPanel(x, y, w, heroKey, unlocked)
  local C = theme.C
  local h = 132
  lg.setColor(10/255, 16/255, 32/255, 0.76)
  lg.rectangle("fill", x, y, w, h, 10, 10)
  lg.setColor(1, 1, 1, 0.09)
  lg.setLineWidth(1.2)
  lg.rectangle("line", x, y, w, h, 10, 10)

  local padX = 12
  local mtf = theme.font("cinzel", 9.0, 900)
  local mTitle = theme.utf8Upper(i18n.t("characterSelect.combatMatrix"))
  lg.setFont(mtf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(mTitle, x + padX, y + 9)
  local lx = x + padX + mtf:getWidth(mTitle) + 10
  if lx < x + w - padX then
    csw.drawFadeRule(lx, y + 14.5, (x + w - padX) - lx, C.astroGold, "right_to_left", 0.35)
  end

  local bars = HERO_BARS[heroKey] or HERO_BARS.KNIGHT
  local accentRgb = getHeroColor(heroKey, unlocked)
  local items = {
    { k = "dano", lbl = theme.utf8Upper(i18n.t("characterSelect.damage")) },
    { k = "area", lbl = theme.utf8Upper(i18n.t("characterSelect.area")) },
    { k = "vel",  lbl = theme.utf8Upper(i18n.t("characterSelect.speed")) },
    { k = "res",  lbl = theme.utf8Upper(i18n.t("characterSelect.resilience")) },
  }
  local colW = (w - padX * 2 - 14) * 0.5
  local lf = theme.font("outfit", 8.5, 900)
  local vf = theme.font("outfit", 8.8, 800)
  for idx, it in ipairs(items) do
    local ci = (idx - 1) % 2
    local ri = floor((idx - 1) / 2)
    local bx = x + padX + ci * (colW + 14)
    local by = y + 29 + ri * 19
    lg.setFont(lf)
    lg.setColor(226/255, 232/255, 240/255, 1)
    lg.print(it.lbl, bx, by + 1)

    local trX = bx + 35
    local trW = colW - 60
    csw.drawLaserBar(trX, by + 2, trW, 8, bars[it.k] / 5, { accentRgb[1] * 0.65, accentRgb[2] * 0.52, accentRgb[3] * 0.35 }, accentRgb)

    lg.setFont(vf)
    lg.setColor(241/255, 245/255, 249/255, 0.96)
    lg.printf(bars[it.k] .. "/5", bx + colW - 22, by + 0.5, 22, "right")
  end

  local rTop = y + 71
  lg.setColor(1, 1, 1, 0.08)
  lg.setLineWidth(1)
  lg.line(x + padX, rTop, x + w - padX, rTop)

  local rec = progression.getHeroRecord(heroKey)
  local runsN = rec and (rec.runsPlayed or 0) or 0
  local bestS = rec and (rec.bestSeconds or 0) or 0
  local maxK = rec and (rec.maxKills or 0) or 0
  local stKey = unlocked and (progression.getHeroStatusKey(heroKey) or "awake") or "locked"
  local stTxt = theme.utf8Upper(i18n.t("progression.heroStatus." .. stKey))
  local runsStr = (runsN == 0) and i18n.t("characterSelect.runs.zero") or i18n.t("characterSelect.runs.other", { count = runsN })

  lg.setFont(theme.font("cinzel", 8.2, 900))
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(theme.utf8Upper(i18n.t("characterSelect.battleRecord")), x + padX, rTop + 7)

  local rf = theme.font("cinzel", 7.2, 800)
  local rw = rf:getWidth(runsStr) + 12
  lg.setColor(1, 1, 1, 0.06)
  lg.rectangle("fill", x + w - padX - rw, rTop + 6, rw, 14, 4, 4)
  lg.setFont(rf)
  lg.setColor(148/255, 163/255, 184/255, 0.95)
  lg.printf(theme.utf8Upper(runsStr), x + w - padX - rw, rTop + 8, rw, "center")

  local gap = 6
  local cw = (w - padX * 2 - gap * 2) / 3
  local cy = rTop + 25
  local ch = 30
  local stCol = STATUS_COLORS[stKey] or C.cyan
  local cols = {
    { lbl = theme.utf8Upper(i18n.t("characterSelect.bestTime")), val = theme.formatClock(bestS), vCol = (bestS > 0) and C.astroGold or { 0.94, 0.96, 0.98 } },
    { lbl = theme.utf8Upper(i18n.t("characterSelect.maxKills")), val = i18n.formatNumber(maxK), vCol = (maxK > 0) and { 1.0, 0.58, 0.52 } or { 0.94, 0.96, 0.98 } },
    { lbl = theme.utf8Upper(i18n.t("characterSelect.status")),   val = stTxt, vCol = stCol },
  }
  for i, it in ipairs(cols) do
    local sx = x + padX + (i - 1) * (cw + gap)
    lg.setColor(6/255, 10/255, 20/255, 0.68)
    lg.rectangle("fill", sx, cy, cw, ch, 6, 6)
    lg.setColor(1, 1, 1, 0.08)
    lg.rectangle("line", sx, cy, cw, ch, 6, 6)
    lg.setFont(theme.font("outfit", 7.0, 800))
    lg.setColor(148/255, 163/255, 184/255, 1)
    lg.printf(it.lbl, sx + 2, cy + 4, cw - 4, "center")
    lg.setFont(theme.font("cinzel", 10.0, 900))
    lg.setColor(it.vCol[1], it.vCol[2], it.vCol[3], 1)
    lg.printf(it.val, sx + 2, cy + 14.5, cw - 4, "center")
  end
  return h
end

local function drawSealOrLoreBox(x, y, w, heroKey, unlocked, accentRgb, maxLines, S, fixedH, alphaMul)
  S = S or 1
  local a = alphaMul or 1
  if a <= 0.01 then return fixedH or floor(86 * S + 0.5) end
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(9, v * S) end
  if not unlocked then
    local _, prog, achTitle, achDesc = getAchievementInfo(heroKey)
    local h = fixedH or sc(86)
    local cut = sc(8)
    if a > 0.35 then
      widgets.registerRect("dossier_seal_banner", x, y, w, h, function()
        lockedModalHeroKey = heroKey
      end)
    end
    vg.push(); vg.setIdentity()
    local g = vg.linearGradient(x, y, x + w, y + h, {
      { 0.0, { 48/255, 18/255, 30/255, 0.95 * a } },
      { 1.0, { 24/255, 10/255, 20/255, 0.96 * a } }
    })
    vg.setFillGradient(g)
    vg.beginPath()
    vg.moveTo(x + cut, y); vg.lineTo(x + w - cut, y); vg.lineTo(x + w, y + cut)
    vg.lineTo(x + w, y + h - cut); vg.lineTo(x + w - cut, y + h); vg.lineTo(x + cut, y + h)
    vg.lineTo(x, y + h - cut); vg.lineTo(x, y + cut); vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)
    vg.pop()
    lg.setColor(1, 148/255, 148/255, 0.56 * a)
    lg.setLineWidth(1.2)
    theme.drawChamferRect("line", x, y, w, h, cut)
    vectorIcons.drawNavIcon("lock", x + sc(18), y + sc(19), sc(13), { 1, 152/255, 152/255 }, a)
    lg.setFont(theme.font("cinzel", fs(8.0), 800))
    lg.setColor(1, 168/255, 168/255, a)
    lg.print(theme.utf8Upper(i18n.t("characterSelect.unlockRequirement")), x + sc(31), y + sc(9))
    lg.setFont(theme.font("cinzel", fs(11.2), 800))
    lg.setColor(theme.C.astroGold[1], theme.C.astroGold[2], theme.C.astroGold[3], a)
    lg.print(theme.utf8Upper(achTitle), x + sc(31), y + sc(21))

    local ratioTxt = i18n.formatNumber(prog.current) .. "/" .. i18n.formatNumber(prog.target)
    local rf = theme.font("mono", fs(8.6), 700)
    local rw = rf:getWidth(ratioTxt) + sc(14)
    lg.setColor(1, 118/255, 117/255, 0.18 * a)
    theme.drawChamferRect("fill", x + w - rw - sc(10), y + sc(10), rw, sc(18), sc(4))
    lg.setColor(1, 148/255, 148/255, 0.52 * a)
    theme.drawChamferRect("line", x + w - rw - sc(10), y + sc(10), rw, sc(18), sc(4))
    lg.setFont(rf)
    lg.setColor(theme.C.astroGold[1], theme.C.astroGold[2], theme.C.astroGold[3], a)
    lg.printf(ratioTxt, x + w - rw - sc(10), y + sc(10) + (sc(18) - rf:getHeight()) * 0.5, rw, "center")

    theme.drawWrappedText(achDesc, x + sc(12), y + sc(41), w - sc(24), theme.font("outfit", fs(10.0), 500), { 232/255, 238/255, 245/255, a }, "left", 2)
    lg.setColor(4/255, 6/255, 10/255, 0.9 * a)
    lg.rectangle("fill", x + sc(12), y + h - sc(12), w - sc(24), sc(5), 2, 2)
    if prog.ratio > 0.005 then
      if a > 0.99 then
        csw.drawLaserBar(x + sc(12), y + h - sc(12), w - sc(24), sc(5), prog.ratio, { 1, 130/255, 130/255 }, theme.C.astroGold)
      else
        lg.setColor(theme.C.astroGold[1], theme.C.astroGold[2], theme.C.astroGold[3], a)
        lg.rectangle("fill", x + sc(12), y + h - sc(12), max(4, (w - sc(24)) * prog.ratio), sc(5), 2, 2)
      end
    end
    lg.setLineWidth(1)
    return h
  end

  local loreTxt = "“" .. i18n.t("heroes." .. heroKey .. ".lore") .. "”"
  local h = fixedH or ((maxLines and maxLines > 3) and sc(108) or sc(60))
  lg.setColor(8/255, 12/255, 24/255, 0.56 * a)
  theme.drawChamferRect("fill", x, y, w, h, sc(6))
  lg.setColor(1, 1, 1, 0.08 * a)
  theme.drawChamferRect("line", x, y, w, h, sc(6))
  lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.92 * a)
  lg.rectangle("fill", x, y + sc(6), 3, max(10, h - sc(12)))
  theme.drawWrappedText(loreTxt, x + sc(14), y + sc(12), w - sc(26), theme.font("italic", fs(11.8), 400), { 214/255, 222/255, 232/255, 0.98 * a }, "left", maxLines or 4)
  return h
end

local function drawDossierWing(x, y, w, h, heroKey, showCTA, S)
  local C = theme.C
  S = S or 1
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(9, v * S) end

  local cDef = heroIndex.getCharacter(heroKey)
  local unlocked = progression.isHeroUnlocked(heroKey)
  local accentRgb = getHeroColor(heroKey, unlocked)
  local hr, hg, hb = accentRgb[1], accentRgb[2], accentRgb[3]
  local pad = sc(16)
  local cut = sc(10)

  -- Chamfered obsidian dossier container
  lg.setColor(0, 0, 0, 0.55)
  theme.drawChamferRect("fill", x - 1, y + 6, w + 2, h, cut)
  lg.setColor(9/255, 14/255, 26/255, 0.92)
  theme.drawChamferRect("fill", x, y, w, h, cut)
  lg.setColor(0, 245/255, 212/255, 0.22)
  lg.setLineWidth(1.2)
  theme.drawChamferRect("line", x, y, w, h, cut)
  csw.drawFadeRule(x + sc(22), y + 1.5, w - sc(44), accentRgb, "center", 0.95)
  csw.drawFadeRule(x + sc(22), y + 2.5, w - sc(44), accentRgb, "center", 0.55)

  local curY = y + sc(13)
  local innerW = w - pad * 2
  local ix = x + pad

  -- 1. Identity Header (Archetype + Difficulty legend + properly tracked Hero Name)
  lg.setFont(theme.font("cinzel", fs(9.5), 900))
  lg.setColor(hr, hg, hb, 0.98)
  lg.print(theme.utf8Upper(i18n.t("heroes." .. heroKey .. ".title")), ix, curY)

  local diff = cDef.difficulty or 1
  local diffKey = (diff == 1) and "beginner" or ((diff == 2) and "balanced" or "advanced")
  local diffShort = theme.utf8Upper(i18n.t("characterSelect.difficultyShort"))
  if diffShort == "CHARACTERSELECT.DIFFICULTYSHORT" then diffShort = "DIF." end
  local diffLbl = diffShort .. " " .. theme.utf8Upper(i18n.t("characterSelect.difficulty." .. diffKey))
  local df = theme.font("outfit", fs(9.2), 800)
  lg.setFont(df)
  lg.setColor(186/255, 198/255, 216/255, 0.96)
  local dSpacing = sc(9.5)
  local dRight = x + w - pad - dSpacing * 2.5
  lg.print(diffLbl, dRight - df:getWidth(diffLbl) - sc(6), curY)
  csw.drawDifficultyDiamonds(dRight + sc(2), curY + df:getHeight() * 0.5, diff, 3, accentRgb, dSpacing, sc(3.4))

  curY = curY + sc(15)
  local nf = theme.font("deco", fs(21), 900)
  local heroName = theme.utf8Upper(cDef.name or heroKey)
  theme.drawTrackedText(heroName, ix - 1, curY, nil, nf, { hr, hg, hb, 0.26 }, "left", 1.8 * S)
  theme.drawTrackedText(heroName, ix + 1, curY, nil, nf, { hr, hg, hb, 0.26 }, "left", 1.8 * S)
  theme.drawTrackedText(heroName, ix, curY, nil, nf, { 1, 1, 1, 1 }, "left", 1.8 * S)
  curY = curY + sc(31)

  -- 2. Two-Tab Switcher: COMBATE | REGISTRO & LORE
  local tabH = sc(32)
  local tabGap = sc(6)
  local tabW = floor((innerW - tabGap) * 0.5)
  local tabs = {
    { id = "combat", lbl = theme.utf8Upper(i18n.t("characterSelect.tabCombat")) },
    { id = "record", lbl = theme.utf8Upper(i18n.t("characterSelect.tabRecord")) },
  }
  if tabs[1].lbl == "CHARACTERSELECT.TABCOMBAT" then tabs[1].lbl = "COMBATE" end
  if tabs[2].lbl == "CHARACTERSELECT.TABRECORD" then tabs[2].lbl = "REGISTRO & LORE" end

  local tf = theme.font("cinzel", fs(9.8), 800)
  for idx, tb in ipairs(tabs) do
    local tx = ix + (idx - 1) * (tabW + tabGap)
    local active = (dossierTab == tb.id)
    local hit = widgets.registerRect("dossier_tab_" .. tb.id, tx, curY, tabW, tabH, function()
      dossierTab = tb.id
    end)
    if active then
      lg.setColor(hr * 0.18 + 0.04, hg * 0.18 + 0.05, hb * 0.18 + 0.08, 0.96)
      theme.drawChamferRect("fill", tx, curY, tabW, tabH, sc(5))
      lg.setColor(hr, hg, hb, 0.92)
      lg.setLineWidth(1.3)
      theme.drawChamferRect("line", tx, curY, tabW, tabH, sc(5))
      lg.setColor(hr, hg, hb, 1)
      lg.rectangle("fill", tx + sc(8), curY + tabH - 2.5, tabW - sc(16), 2.5)
      lg.setColor(1, 1, 1, 1)
    else
      lg.setColor(12/255, 18/255, 32/255, hit.hovered and 0.92 or 0.72)
      theme.drawChamferRect("fill", tx, curY, tabW, tabH, sc(5))
      lg.setColor(1, 1, 1, hit.hovered and 0.28 or 0.14)
      lg.setLineWidth(1.0)
      theme.drawChamferRect("line", tx, curY, tabW, tabH, sc(5))
      lg.setColor(200/255, 212/255, 228/255, hit.hovered and 1 or 0.86)
    end
    lg.setFont(tf)
    lg.printf(tb.lbl, tx, curY + (tabH - tf:getHeight()) * 0.5, tabW, "center")
  end
  lg.setLineWidth(1)
  curY = curY + tabH + sc(12)

  -- Calculate exact body area above CTA so zero dead space exists
  local ctaH = (showCTA ~= false) and sc(48) or 0
  local ctaBottomPad = (showCTA ~= false) and sc(14) or sc(12)
  local bodyEndY = y + h - ctaH - ctaBottomPad - ((showCTA ~= false) and sc(12) or 0)
  local availH = max(sc(220), bodyEndY - curY)

  if dossierTab == "combat" then
    -- Tab 1: Combat Triad + Combat Matrix (+ Seal banner if locked)
    local wType = i18n.t("heroes." .. heroKey .. ".weapon.type")
    local cdStr = csw.formatCooldown(cDef.stats and cDef.stats.skillCooldownMax)
    local sealH = (not unlocked) and sc(82) or 0
    local gap = unlocked and sc(9) or sc(7)
    local matrixH = unlocked and min(sc(138), max(sc(102), floor(availH * 0.285))) or sc(94)
    local cardsBudget = availH - matrixH - sealH - gap * (unlocked and 3 or 4)
    local cardH = max(sc(76), floor(cardsBudget * 0.32))
    local skillCardH = max(sc(86), cardsBudget - cardH * 2)

    drawLoadoutCard(ix, curY, innerW, cardH,
      i18n.t("characterSelect.startingWeapon"), wType, false,
      i18n.t("heroes." .. heroKey .. ".weapon.name"),
      i18n.t("heroes." .. heroKey .. ".weapon.description"),
      "weapon", heroKey, accentRgb, false, S)
    curY = curY + cardH + gap

    drawLoadoutCard(ix, curY, innerW, skillCardH,
      i18n.t("characterSelect.ancestralPower"), cdStr, true,
      i18n.t("heroes." .. heroKey .. ".skill.name"),
      i18n.t("heroes." .. heroKey .. ".skill.description"),
      "skill", heroKey, accentRgb, true, S)
    curY = curY + skillCardH + gap

    drawLoadoutCard(ix, curY, innerW, cardH,
      i18n.t("characterSelect.passiveBlessing"), nil, false,
      i18n.t("heroes." .. heroKey .. ".passive.name"),
      i18n.t("heroes." .. heroKey .. ".passive.description"),
      "passive", heroKey, accentRgb, false, S)
    curY = curY + cardH + gap

    drawCombatMatrixCard(ix, curY, innerW, matrixH, heroKey, unlocked, accentRgb, S)
    curY = curY + matrixH + gap

    if not unlocked then
      drawSealOrLoreBox(ix, curY, innerW, heroKey, false, accentRgb, 2, S, max(sc(76), bodyEndY - curY))
    end
  else
    -- Tab 2: Battle Record (high contrast) + Lore Chronicle + Guidance/Seal
    local rec = progression.getHeroRecord(heroKey)
    local runsN = rec and (rec.runsPlayed or 0) or 0
    local bestS = rec and (rec.bestSeconds or 0) or 0
    local maxK = rec and (rec.maxKills or 0) or 0
    local stKey = unlocked and (progression.getHeroStatusKey(heroKey) or "awake") or "locked"
    local stTxt = theme.utf8Upper(i18n.t("progression.heroStatus." .. stKey))
    local runsStr = theme.utf8Upper((runsN == 0) and i18n.t("characterSelect.runs.zero") or i18n.t("characterSelect.runs.other", { count = runsN }))

    local gap = sc(12)
    local recCardH = min(sc(142), max(sc(118), floor(availH * 0.31)))
    local loreH = min(sc(168), max(sc(112), floor(availH * 0.34)))

    -- Battle Record Panel
    lg.setColor(10/255, 16/255, 32/255, 0.84)
    theme.drawChamferRect("fill", ix, curY, innerW, recCardH, sc(8))
    lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.28)
    lg.setLineWidth(1.1)
    theme.drawChamferRect("line", ix, curY, innerW, recCardH, sc(8))

    lg.setFont(theme.font("cinzel", fs(10.0), 900))
    lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
    lg.print(theme.utf8Upper(i18n.t("characterSelect.battleRecord")), ix + sc(14), curY + sc(12))

    local rf = theme.font("mono", fs(8.6), 700)
    local rw = rf:getWidth(runsStr) + sc(14)
    local rh = sc(19)
    lg.setColor(1, 1, 1, 0.08)
    theme.drawChamferRect("fill", ix + innerW - sc(14) - rw, curY + sc(10), rw, rh, sc(4))
    lg.setFont(rf)
    lg.setColor(218/255, 228/255, 240/255, 0.96)
    lg.printf(runsStr, ix + innerW - sc(14) - rw, curY + sc(10) + (rh - rf:getHeight()) * 0.5, rw, "center")

    local subGap = sc(8)
    local subW = (innerW - sc(28) - subGap * 2) / 3
    local subY = curY + sc(40)
    local subH = recCardH - sc(54)
    local stCol = STATUS_COLORS[stKey] or C.cyan
    local cols = {
      { lbl = theme.utf8Upper(i18n.t("characterSelect.bestTime")), val = theme.formatClock(bestS), vCol = (bestS > 0) and C.astroGold or { 0.94, 0.96, 0.98 } },
      { lbl = theme.utf8Upper(i18n.t("characterSelect.maxKills")), val = i18n.formatNumber(maxK), vCol = (maxK > 0) and { 1.0, 0.60, 0.54 } or { 0.94, 0.96, 0.98 } },
      { lbl = theme.utf8Upper(i18n.t("characterSelect.status")),   val = stTxt, vCol = stCol },
    }
    for idx, it in ipairs(cols) do
      local sx = ix + sc(14) + (idx - 1) * (subW + subGap)
      lg.setColor(6/255, 10/255, 20/255, 0.78)
      theme.drawChamferRect("fill", sx, subY, subW, subH, sc(6))
      lg.setColor(1, 1, 1, 0.12)
      theme.drawChamferRect("line", sx, subY, subW, subH, sc(6))
      local slf = theme.font("outfit", fs(8.2), 800)
      lg.setFont(slf)
      lg.setColor(180/255, 192/255, 210/255, 0.96)
      lg.printf(it.lbl, sx + sc(4), subY + sc(12), subW - sc(8), "center")
      local vfSz = (idx == 3) and fs(11.5) or fs(15.5)
      local svf = theme.font("cinzel", vfSz, 900)
      lg.setFont(svf)
      lg.setColor(it.vCol[1], it.vCol[2], it.vCol[3], 1)
      local valDraw = it.val
      local rawVW = svf:getWidth(valDraw)
      local maxVW = subW - sc(8)
      if rawVW > maxVW then
        local vsx = maxVW / rawVW
        lg.print(valDraw, sx + (subW - rawVW * vsx) * 0.5, subY + subH * 0.56 - svf:getHeight() * 0.4, 0, vsx, 1)
      else
        lg.printf(valDraw, sx + sc(4), subY + subH * 0.56 - svf:getHeight() * 0.4, subW - sc(8), "center")
      end
    end
    curY = curY + recCardH + gap

    -- Lore Chronicle Panel
    local loreBoxH = unlocked and loreH or max(sc(96), floor(availH - recCardH - sc(98) - gap * 2))
    drawSealOrLoreBox(ix, curY, innerW, heroKey, true, accentRgb, 7, S, loreBoxH)
    curY = curY + loreBoxH + gap

    -- Guidance or Primordial Seal
    if unlocked then
      local gh = max(sc(76), bodyEndY - curY)
      lg.setColor(10/255, 16/255, 32/255, 0.78)
      theme.drawChamferRect("fill", ix, curY, innerW, gh, sc(8))
      lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.24)
      theme.drawChamferRect("line", ix, curY, innerW, gh, sc(8))
      csw.drawStar4(ix + sc(18), curY + sc(19), sc(4.5), accentRgb, 0.95)
      lg.setFont(theme.font("cinzel", fs(9.5), 900))
      lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 1)
      lg.print(theme.utf8Upper(i18n.t("characterSelect.guidance")), ix + sc(29), curY + sc(12))
      theme.drawWrappedText(i18n.t("characterSelect.guidanceText"), ix + sc(14), curY + sc(34), innerW - sc(28), theme.font("outfit", fs(10.8), 500), { 208/255, 218/255, 232/255, 0.96 }, "left", 4)
    else
      drawSealOrLoreBox(ix, curY, innerW, heroKey, false, accentRgb, 2, S, max(sc(86), bodyEndY - curY))
    end
  end

  -- 5. Chamfered Primary CTA anchored flush to bottom of Dossier
  if showCTA ~= false then
    local ctaY = y + h - ctaH - ctaBottomPad
    local ctaLabel = unlocked and theme.utf8Upper(i18n.t("characterSelect.start")) or theme.utf8Upper(i18n.t("characterSelect.viewRequirement"))
    if ctaLabel == "CHARACTERSELECT.VIEWREQUIREMENT" then ctaLabel = "VER REQUISITO" end
    local hotkey = unlocked and theme.utf8Upper(i18n.t("controls.space")) or nil
    csw.drawCatalystCTA("start_run_btn", ix, ctaY, innerW, ctaH, ctaLabel, accentRgb, function()
      M.triggerStartAction()
    end, { locked = not unlocked, fontSize = fs(13.5), hotkey = hotkey, clock = clock })
  end
end

-- ============================================================================
-- LOCKED HERO MODAL: SELO PRIMORDIAL (orig_v1_altar_locked_modal_1280x720.png)
-- ============================================================================

local function drawLockedModal(viewW, viewH, heroKey, interactive)
  local C = theme.C
  local isMobile = (viewW < 720)
  if interactive ~= false then
    widgets.registerBlocker("char_locked_blocker", 0, 0, viewW, viewH, function()
      lockedModalHeroKey = nil
    end)
  end
  lg.setColor(3/255, 5/255, 9/255, 0.94)
  lg.rectangle("fill", 0, 0, viewW, viewH)

  local mw = min(viewW - (isMobile and 24 or 28), 430)
  local mh = isMobile and 348 or 354
  local mx = floor((viewW - mw) * 0.5 + 0.5)
  local my = floor((viewH - mh) * 0.5 + 0.5)
  local cut = 12
  local hr, hg, hb = theme.hexToRgb(theme.HERO_COLORS[heroKey] or "#ff7675", 1)
  local _, prog, achTitle, achDesc = getAchievementInfo(heroKey)
  local pct = floor(prog.ratio * 100 + 0.5)

  if interactive ~= false then
    widgets.registerBlocker("char_locked_panel", mx, my, mw, mh, function() end)
  end

  -- Outer crimson chamfered aura
  lg.setColor(1, 118/255, 117/255, 0.12)
  theme.drawChamferRect("fill", mx - 10, my - 10, mw + 20, mh + 20, cut + 4)
  lg.setColor(1, 118/255, 117/255, 0.18)
  theme.drawChamferRect("fill", mx - 4, my - 4, mw + 8, mh + 8, cut + 2)

  -- Monolithic chamfered gradient card
  vg.push(); vg.setIdentity()
  local cardGrad = vg.linearGradient(mx, my, mx + mw * 0.25, my + mh, {
    { 0.0, { 30/255, 14/255, 22/255, 0.98 } },
    { 0.55, { 14/255, 17/255, 27/255, 0.99 } },
    { 1.0, { 8/255, 10/255, 17/255, 1.0 } }
  })
  vg.setFillGradient(cardGrad)
  vg.beginPath()
  vg.moveTo(mx + cut, my); vg.lineTo(mx + mw - cut, my); vg.lineTo(mx + mw, my + cut)
  vg.lineTo(mx + mw, my + mh - cut); vg.lineTo(mx + mw - cut, my + mh); vg.lineTo(mx + cut, my + mh)
  vg.lineTo(mx, my + mh - cut); vg.lineTo(mx, my + cut); vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)
  vg.pop()

  -- Top shimmer strip (#ff7675 -> #ffd166 -> transparent)
  csw.drawFadeRule(mx + 26, my + 1.5, (mw - 52) * 0.5, { 1, 118/255, 117/255 }, "left_to_right", 0.92)
  csw.drawFadeRule(mx + 26 + (mw - 52) * 0.5, my + 1.5, (mw - 52) * 0.5, C.astroGold, "right_to_left", 0.92)

  lg.setColor(1, 140/255, 140/255, 0.62)
  lg.setLineWidth(1.4)
  theme.drawChamferRect("line", mx, my, mw, mh, cut)
  lg.setColor(1, 1, 1, 0.08)
  lg.setLineWidth(0.9)
  theme.drawChamferRect("line", mx + 3, my + 3, mw - 6, mh - 6, max(4, cut - 3))
  lg.setLineWidth(1)

  -- Chamfered close (X) button
  local cbs = 30
  local cbx, cby = mx + mw - cbs - 14, my + 14
  local cHit = { hovered = false }
  if interactive ~= false then
    cHit = widgets.registerRect("locked_close_x", cbx, cby, cbs, cbs, function()
      lockedModalHeroKey = nil
    end)
  end
  lg.setColor(1, 118/255, 117/255, cHit.hovered and 0.30 or 0.14)
  theme.drawChamferRect("fill", cbx, cby, cbs, cbs, 6)
  lg.setColor(1, 140/255, 140/255, cHit.hovered and 0.95 or 0.45)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", cbx, cby, cbs, cbs, 6)
  vectorIcons.drawNavIcon("close", cbx + cbs * 0.5, cby + cbs * 0.5, 12.5, cHit.hovered and { 1, 1, 1 } or { 1, 174/255, 174/255 }, 1)

  -- Eyebrow row (cleanly bounded away from the top-right close X button)
  local eyeTxt = theme.utf8Upper(i18n.t("characterSelect.sealHeading"))
  local ef = theme.font("cinzel", isMobile and 7.2 or 8.2, 800)
  local eyeAreaLeft = mx + 18
  local eyeAreaRight = cbx - 8
  local eyeAreaW = eyeAreaRight - eyeAreaLeft
  local etw = ef:getWidth(eyeTxt)
  local eyeSx = (etw > eyeAreaW - 22) and ((eyeAreaW - 22) / etw) or 1
  local drawEtw = etw * eyeSx
  local ey = my + 24
  local eStart = eyeAreaLeft + (eyeAreaW - drawEtw) * 0.5
  if eStart - 16 > eyeAreaLeft then
    csw.drawFadeRule(eyeAreaLeft, ey + 4.5, (eStart - 14) - eyeAreaLeft, { 1, 118/255, 117/255 }, "left_to_right", 0.55)
  end
  csw.drawStar4(eStart - 8, ey + 4.5, 2.8, { 1, 118/255, 117/255 }, 0.95)
  lg.setFont(ef)
  lg.setColor(1, 148/255, 148/255, 1)
  lg.print(eyeTxt, eStart, ey, 0, eyeSx, 1)
  csw.drawStar4(eStart + drawEtw + 8, ey + 4.5, 2.8, { 1, 118/255, 117/255 }, 0.95)
  if eStart + drawEtw + 14 < eyeAreaRight then
    csw.drawFadeRule(eStart + drawEtw + 14, ey + 4.5, eyeAreaRight - (eStart + drawEtw + 14), { 1, 118/255, 117/255 }, "right_to_left", 0.55)
  end

  -- Hero identity row
  local idY = my + 48
  csw.drawCrestMedallion(mx + 48, idY + 30, 26, heroKey, { hr, hg, hb }, false, true, true)

  local cDef = heroIndex.getCharacter(heroKey)
  local tx = mx + 88
  lg.setFont(theme.font("cinzel", 9.5, 800))
  lg.setColor(hr, hg, hb, 1)
  lg.print(theme.utf8Upper(i18n.t("heroes." .. heroKey .. ".title")), tx, idY + 2)
  local nmF = theme.font("deco", isMobile and 18 or 22, 900)
  theme.drawTrackedText(theme.utf8Upper(cDef.name or heroKey), tx, idY + 15, nil, nmF, { 1, 1, 1, 1 }, "left", 1.4)

  -- Status tag: [● SELO PRIMORDIAL ATIVO [0/1]]
  local spTxt = theme.utf8Upper(i18n.t("characterSelect.sealActive"))
  local ratioTxt = i18n.formatNumber(prog.current) .. "/" .. i18n.formatNumber(prog.target)
  local spf = theme.font("cinzel", isMobile and 7.4 or 8.0, 800)
  local rpf = theme.font("mono", 8.5, 700)
  local rChipW = rpf:getWidth(ratioTxt) + 10
  local pillW = min(mx + mw - tx - 16, 20 + spf:getWidth(spTxt) + 8 + rChipW + 8)
  local pillY = idY + 46
  lg.setColor(1, 118/255, 117/255, 0.16)
  theme.drawChamferRect("fill", tx, pillY, pillW, 20, 4)
  lg.setColor(1, 140/255, 140/255, 0.50)
  theme.drawChamferRect("line", tx, pillY, pillW, 20, 4)
  local dotA = 0.5 + 0.5 * sin(clock * 3.5)
  lg.setColor(1, 118/255, 117/255, dotA)
  lg.circle("fill", tx + 10, pillY + 10, 3.0)
  lg.setFont(spf)
  lg.setColor(1, 174/255, 174/255, 1)
  lg.print(spTxt, tx + 18, pillY + (20 - spf:getHeight()) * 0.5)
  local rcx = tx + pillW - rChipW - 3
  lg.setColor(0, 0, 0, 0.52)
  theme.drawChamferRect("fill", rcx, pillY + 3, rChipW, 14, 3)
  lg.setColor(255/255, 209/255, 102/255, 0.42)
  theme.drawChamferRect("line", rcx, pillY + 3, rChipW, 14, 3)
  lg.setFont(rpf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.printf(ratioTxt, rcx, pillY + 3 + (14 - rpf:getHeight()) * 0.5, rChipW, "center")

  -- Divider
  local divY = idY + 78
  lg.setColor(1, 118/255, 117/255, 0.22)
  lg.line(mx + 18, divY, mx + mw - 18, divY)

  -- Objective section card (chamfered)
  local obCut = 8
  local obX, obY, obW, obH = mx + 18, divY + 12, mw - 36, 142
  vg.push(); vg.setIdentity()
  local og = vg.linearGradient(obX, obY, obX + obW, obY + obH, {
    { 0.0, { 46/255, 16/255, 26/255, 0.80 } },
    { 1.0, { 20/255, 9/255, 18/255, 0.92 } }
  })
  vg.setFillGradient(og)
  vg.beginPath()
  vg.moveTo(obX + obCut, obY); vg.lineTo(obX + obW - obCut, obY); vg.lineTo(obX + obW, obY + obCut)
  vg.lineTo(obX + obW, obY + obH - obCut); vg.lineTo(obX + obW - obCut, obY + obH); vg.lineTo(obX + obCut, obY + obH)
  vg.lineTo(obX, obY + obH - obCut); vg.lineTo(obX, obY + obCut); vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)
  vg.pop()
  lg.setColor(1, 140/255, 140/255, 0.48)
  lg.setLineWidth(1.2)
  theme.drawChamferRect("line", obX, obY, obW, obH, obCut)

  csw.drawStar4(obX + 19, obY + 20, 5.2, C.astroGold, 1)
  lg.setFont(theme.font("cinzel", isMobile and 10.5 or 11.5, 800))
  lg.setColor(241/255, 245/255, 249/255, 1)
  lg.print(theme.utf8Upper(achTitle), obX + 31, obY + 13)

  -- HERÓICO chip
  local tierTxt = theme.utf8Upper(i18n.t("characterSelect.heroic"))
  local tf = theme.font("outfit", 8.5, 900)
  local tw = tf:getWidth(tierTxt) + 14
  lg.setColor(255/255, 209/255, 102/255, 0.16)
  theme.drawChamferRect("fill", obX + obW - tw - 12, obY + 11, tw, 18, 4)
  lg.setColor(255/255, 209/255, 102/255, 0.45)
  theme.drawChamferRect("line", obX + obW - tw - 12, obY + 11, tw, 18, 4)
  lg.setFont(tf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.printf(tierTxt, obX + obW - tw - 12, obY + 11 + (18 - tf:getHeight()) * 0.5, tw, "center")

  -- Description
  theme.drawWrappedText(achDesc, obX + 14, obY + 38, obW - 28, theme.font("outfit", isMobile and 10.6 or 11.2, 500), { 244/255, 248/255, 252/255, 1 }, "left", 3)

  -- SINTONIA CÓSMICA sub-card
  local prX, prY, prW, prH = obX + 12, obY + obH - 56, obW - 24, 44
  lg.setColor(6/255, 8/255, 14/255, 0.72)
  theme.drawChamferRect("fill", prX, prY, prW, prH, 6)
  lg.setColor(1, 140/255, 140/255, 0.28)
  theme.drawChamferRect("line", prX, prY, prW, prH, 6)

  csw.drawStar4(prX + 13, prY + 14, 3.5, { 1, 118/255, 117/255 }, 0.95)
  lg.setFont(theme.font("cinzel", isMobile and 8.0 or 8.8, 800))
  lg.setColor(1, 168/255, 168/255, 1)
  lg.print(theme.utf8Upper(i18n.t("characterSelect.attunement")), prX + 22, prY + 9)

  local curTgt = i18n.formatNumber(prog.current) .. " / " .. i18n.formatNumber(prog.target)
  local pctStr = pct .. "%"
  local vf = theme.font("mono", 8.6, 700)
  local pf = theme.font("outfit", 8.2, 900)
  local pctW = pf:getWidth(pctStr) + 10
  local boxW = vf:getWidth(curTgt) + 10 + pctW + 8
  local boxX = prX + prW - boxW - 8
  lg.setColor(255/255, 209/255, 102/255, 0.10)
  theme.drawChamferRect("fill", boxX, prY + 5, boxW, 18, 4)
  lg.setColor(255/255, 209/255, 102/255, 0.36)
  theme.drawChamferRect("line", boxX, prY + 5, boxW, 18, 4)
  lg.setFont(vf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(curTgt, boxX + 6, prY + 5 + (18 - vf:getHeight()) * 0.5)
  local pxChip = boxX + boxW - pctW - 2
  lg.setColor(1, 118/255, 117/255, 0.22)
  theme.drawChamferRect("fill", pxChip, prY + 7, pctW, 14, 3)
  lg.setColor(1, 140/255, 140/255, 0.42)
  theme.drawChamferRect("line", pxChip, prY + 7, pctW, 14, 3)
  lg.setFont(pf)
  lg.setColor(1, 174/255, 174/255, 1)
  lg.printf(pctStr, pxChip, prY + 7 + (14 - pf:getHeight()) * 0.5, pctW, "center")

  csw.drawLaserBar(prX + 10, prY + 29, prW - 20, 7, prog.ratio, { 1, 118/255, 117/255 }, C.astroGold)

  -- Footer action buttons (chamfered)
  local fY = obY + obH + 14
  local fH = 42
  local fCut = 6
  local codexW = floor((mw - 46) * 0.46)
  local okW = (mw - 46) - codexW
  local codexX = mx + 18
  local okX = codexX + codexW + 10

  local cdHit = { hovered = false }
  if interactive ~= false then
    cdHit = widgets.registerRect("locked_codex", codexX, fY, codexW, fH, function()
      lockedModalHeroKey = nil
      if callbacks.onOpenAchievements then callbacks.onOpenAchievements("hero") end
    end)
  end
  lg.setColor(cdHit.hovered and 45/255 or 28/255, cdHit.hovered and 34/255 or 22/255, cdHit.hovered and 70/255 or 46/255, 0.94)
  theme.drawChamferRect("fill", codexX, fY, codexW, fH, fCut)
  lg.setColor(162/255, 155/255, 254/255, cdHit.hovered and 1 or 0.52)
  lg.setLineWidth(1.2)
  theme.drawChamferRect("line", codexX, fY, codexW, fH, fCut)
  local cdf = theme.font("cinzel", isMobile and 9.0 or 9.8, 800)
  local cdLbl = theme.utf8Upper(i18n.t("characterSelect.viewCodex"))
  local cdTw = 17 + cdf:getWidth(cdLbl)
  local cdSx = codexX + (codexW - cdTw) * 0.5
  vectorIcons.drawNavIcon("achievements_star", cdSx + 6, fY + fH * 0.5, 12, { 226/255, 228/255, 236/255 }, 1)
  lg.setFont(cdf)
  lg.setColor(cdHit.hovered and 1 or 226/255, cdHit.hovered and 1 or 228/255, cdHit.hovered and 1 or 236/255, 1)
  lg.print(cdLbl, cdSx + 17, fY + (fH - cdf:getHeight()) * 0.5)

  local okHit = { hovered = false }
  if interactive ~= false then
    okHit = widgets.registerRect("locked_close", okX, fY, okW, fH, function()
      lockedModalHeroKey = nil
    end)
  end
  vg.push(); vg.setIdentity()
  local okG = vg.linearGradient(okX, fY, okX + okW, fY + fH, {
    { 0.0, { 84/255, 20/255, 32/255, 0.96 } },
    { 0.5, { 148/255, 28/255, 48/255, 0.96 } },
    { 1.0, { 72/255, 16/255, 28/255, 0.96 } }
  })
  vg.setFillGradient(okG)
  vg.beginPath()
  vg.moveTo(okX + fCut, fY); vg.lineTo(okX + okW - fCut, fY); vg.lineTo(okX + okW, fY + fCut)
  vg.lineTo(okX + okW, fY + fH - fCut); vg.lineTo(okX + okW - fCut, fY + fH); vg.lineTo(okX + fCut, fY + fH)
  vg.lineTo(okX, fY + fH - fCut); vg.lineTo(okX, fY + fCut); vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)
  vg.pop()
  csw.drawShimmerSweep(okX, fY, okW, fH, 0, clock, 3.2, { 1, 1, 1 }, 0.22)
  lg.setColor(1, 138/255, 138/255, okHit.hovered and 1 or 0.72)
  lg.setLineWidth(1.4)
  theme.drawChamferRect("line", okX, fY, okW, fH, fCut)

  local okf = theme.font("cinzel", isMobile and 9.8 or 10.2, 800)
  local okLbl = theme.utf8Upper(i18n.t("characterSelect.understood"))
  if isMobile then
    lg.setFont(okf)
    lg.setColor(1, 1, 1, 1)
    lg.printf(okLbl, okX, fY + (fH - okf:getHeight()) * 0.5, okW, "center")
  else
    local hkTxt = "[ESC]"
    local hkf = theme.font("outfit", 8.5, 800)
    local hkW = hkf:getWidth(hkTxt) + 10
    local okTotal = okf:getWidth(okLbl) + 8 + hkW
    local okSx = okX + (okW - okTotal) * 0.5
    lg.setFont(okf)
    lg.setColor(1, 1, 1, 1)
    lg.print(okLbl, okSx, fY + (fH - okf:getHeight()) * 0.5)
    local hkx = okSx + okf:getWidth(okLbl) + 8
    lg.setColor(1, 118/255, 117/255, 0.25)
    theme.drawChamferRect("fill", hkx, fY + 12, hkW, 18, 4)
    lg.setColor(1, 140/255, 140/255, 0.45)
    theme.drawChamferRect("line", hkx, fY + 12, hkW, 18, 4)
    lg.setFont(hkf)
    lg.setColor(1, 204/255, 204/255, 1)
    lg.printf(hkTxt, hkx, fY + 12 + (18 - hkf:getHeight()) * 0.5, hkW, "center")
  end
  lg.setLineWidth(1)
end

-- ============================================================================
-- MOBILE PORTRAIT (390x844 — Chamfered Arcane Redesign, Thumb-Zone UX)
-- ============================================================================

local function formatCompactProgress(current, target)
  local c = tonumber(current) or 0
  local t = tonumber(target) or 0
  local function shortNum(n)
    if n >= 1000 and n % 1000 == 0 then
      return tostring(floor(n / 1000)) .. "K"
    elseif n >= 1000 then
      return string.format("%.1fK", n / 1000)
    end
    return tostring(n)
  end
  return shortNum(c) .. "/" .. shortNum(t)
end

local function drawMobilePoseBar(viewW, conY, conH, hr, hg, hb, mS)
  local function msc(v) return floor(v * mS + 0.5) end
  local function mfs(v) return max(8.0, v * mS) end

  local flipLbl = ""
  local idleLbl = theme.utf8Upper(i18n.t("characterSelect.idle"))
  local atkLbl  = theme.utf8Upper(i18n.t("characterSelect.attack"))
  local sklLbl  = theme.utf8Upper(i18n.t("characterSelect.power"))

  local f = theme.font("cinzel", mfs(8.4), 800)
  local iconSz = msc(12.5)
  local gapIcon = msc(5)
  local padBtnX = msc(10)
  local cut = msc(5)
  local groupGap = msc(8)

  local flipW = msc(38)
  local poseItems = {
    { id = "mp_idle", mode = "idle",   icon = "pose_idle",   lbl = idleLbl },
    { id = "mp_atk",  mode = "combat", icon = "pose_attack", lbl = atkLbl },
    { id = "mp_skl",  mode = "skill",  icon = "pose_power",  lbl = sklLbl },
  }
  local poseWidths, clusterW = {}, msc(6)
  for i, it in ipairs(poseItems) do
    local pw = ceil(padBtnX * 2 + iconSz + gapIcon + f:getWidth(it.lbl))
    poseWidths[i] = pw
    clusterW = clusterW + pw + (i > 1 and msc(3) or 0)
  end

  local maxAllowed = viewW - msc(24)
  if flipW + groupGap + clusterW > maxAllowed then
    local shrink = (maxAllowed - flipW - groupGap - msc(12)) / max(1, clusterW - msc(12))
    clusterW = msc(6)
    for i = 1, #poseItems do
      poseWidths[i] = max(msc(64), floor(poseWidths[i] * shrink))
      clusterW = clusterW + poseWidths[i] + (i > 1 and msc(3) or 0)
    end
  end

  local totalW = flipW + groupGap + clusterW
  local startX = floor((viewW - totalW) * 0.5 + 0.5)

  -- Group A: Independent Rotate button (camera control)
  local flipHit = widgets.registerRect("mp_flip", startX, conY, flipW, conH, function()
    facing = characterPreview.flipFacing()
  end)
  lg.setColor(0, 0, 0, 0.56)
  theme.drawChamferRect("fill", startX, conY + 2, flipW, conH, cut)
  lg.setColor(flipHit.hovered and (hr * 0.16 + 0.04) or 10/255, flipHit.hovered and (hg * 0.16 + 0.05) or 16/255, flipHit.hovered and (hb * 0.16 + 0.09) or 30/255, 0.92)
  theme.drawChamferRect("fill", startX, conY, flipW, conH, cut)
  lg.setColor(flipHit.hovered and hr or 200/255, flipHit.hovered and hg or 214/255, flipHit.hovered and hb or 230/255, flipHit.hovered and 0.94 or 0.34)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", startX, conY, flipW, conH, cut)
  vectorIcons.drawNavIcon("pose_rotate", startX + flipW * 0.5, conY + conH * 0.5, msc(14), flipHit.hovered and { 1, 1, 1, 1 } or { 226/255, 234/255, 244/255, 0.98 }, 1)

  -- Group B: Segmented Animation Pose selector
  local gx = startX + flipW + groupGap
  lg.setColor(0, 0, 0, 0.56)
  theme.drawChamferRect("fill", gx, conY + 2, clusterW, conH, cut)
  lg.setColor(8/255, 13/255, 26/255, 0.92)
  theme.drawChamferRect("fill", gx, conY, clusterW, conH, cut)
  lg.setColor(200/255, 214/255, 230/255, 0.30)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", gx, conY, clusterW, conH, cut)

  local tx = gx + msc(3)
  local innerY, innerH = conY + msc(3), conH - msc(6)
  for i, it in ipairs(poseItems) do
    local pw = poseWidths[i]
    local isActive = (poseMode == it.mode)
    local hit = widgets.registerRect(it.id, tx, innerY, pw, innerH, function()
      M.setPoseMode(it.mode)
    end)
    if isActive then
      lg.setColor(hr * 0.24 + 0.04, hg * 0.24 + 0.05, hb * 0.24 + 0.08, 0.96)
      theme.drawChamferRect("fill", tx, innerY, pw, innerH, msc(4))
      lg.setColor(hr, hg, hb, 0.95)
      lg.setLineWidth(1.1)
      theme.drawChamferRect("line", tx, innerY, pw, innerH, msc(4))
    elseif hit.hovered then
      lg.setColor(1, 1, 1, 0.08)
      theme.drawChamferRect("fill", tx, innerY, pw, innerH, msc(4))
    end
    local lblW = f:getWidth(it.lbl)
    local contentW = iconSz + gapIcon + lblW
    local sx = tx + (pw - contentW) * 0.5
    if isActive then
      vectorIcons.drawNavIcon(it.icon, sx + iconSz * 0.5, innerY + innerH * 0.5, iconSz, { hr, hg, hb, 1 }, 1)
      lg.setColor(1, 1, 1, 1)
    else
      local ic = hit.hovered and { 1, 1, 1, 1 } or { 203/255, 213/255, 225/255, 0.94 }
      vectorIcons.drawNavIcon(it.icon, sx + iconSz * 0.5, innerY + innerH * 0.5, iconSz, ic, 1)
      lg.setColor(ic[1], ic[2], ic[3], ic[4])
    end
    lg.setFont(f)
    lg.print(it.lbl, sx + iconSz + gapIcon, innerY + (innerH - f:getHeight()) * 0.5)
    tx = tx + pw + msc(3)
  end
  lg.setLineWidth(1)
  return flipLbl
end

local function easeOutCubic(u)
  if u <= 0 then return 0 end
  if u >= 1 then return 1 end
  local inv = 1 - u
  return 1 - inv * inv * inv
end

local function cascadeProgress(t, t0, t1)
  return easeOutCubic((t - t0) / max(0.001, t1 - t0))
end

local function drawMobileHeroDock(viewW, dockY, dockH, mS, alphaMul, interactive)
  local a = alphaMul or 1
  if a <= 0.01 then return end
  local function msc(v) return floor(v * mS + 0.5) end
  local function mfs(v) return max(8.0, v * mS) end

  local padX = msc(10)
  local gap = msc(6)
  local dockW = viewW - padX * 2
  local cardW = floor((dockW - gap * (#HERO_ORDER - 1)) / #HERO_ORDER)
  local totalRowW = cardW * #HERO_ORDER + gap * (#HERO_ORDER - 1)
  local startX = floor((viewW - totalRowW) * 0.5)
  local cut = msc(6)

  for i, hk in ipairs(HERO_ORDER) do
    local isSel = (hk == selectedHeroKey)
    local isUnl = progression.isHeroUnlocked(hk)
    local def = heroIndex.getCharacter(hk)
    local ar, ag, ab = theme.hexToRgb(theme.HERO_COLORS[hk] or "#f1c40f", 1)
    local accentCol = { ar, ag, ab }
    local cx = startX + (i - 1) * (cardW + gap)

    local hit = { hovered = false }
    if interactive ~= false then
      hit = widgets.registerRect("m_dock_" .. hk, cx, dockY, cardW, dockH, function()
        if hk == selectedHeroKey and not isUnl then
          lockedModalHeroKey = hk
          audio.play("click", 0.75, { noJitter = true })
        else
          M.setSelectedHeroKey(hk)
        end
      end)
    end

    local lift = isSel and -2 or (hit.hovered and -1 or 0)
    local py = dockY + lift

    if isSel then
      lg.setColor(isUnl and ar or 1, isUnl and ag or 0.52, isUnl and ab or 0.52, 0.24 * a)
      theme.drawChamferRect("fill", cx - 2, py - 2, cardW + 4, dockH + 4, cut + 1)
    end
    lg.setColor(0, 0, 0, 0.62 * a)
    theme.drawChamferRect("fill", cx, py + 3, cardW, dockH, cut)

    if isSel then
      if isUnl then
        lg.setColor(0.06 + ar * 0.11, 0.09 + ag * 0.11, 0.18 + ab * 0.10, 0.96 * a)
      else
        lg.setColor(54/255, 20/255, 34/255, 0.96 * a)
      end
    elseif isUnl then
      lg.setColor(11/255, 17/255, 30/255, (hit.hovered and 0.96 or 0.90) * a)
    else
      lg.setColor(30/255, 16/255, 26/255, (hit.hovered and 0.96 or 0.90) * a)
    end
    theme.drawChamferRect("fill", cx, py, cardW, dockH, cut)

    if isSel then
      local tc = isUnl and accentCol or { 1, 152/255, 152/255 }
      lg.setColor(tc[1], tc[2], tc[3], a)
      lg.rectangle("fill", cx + cut, py, cardW - cut * 2, 2.5)
    end

    local bdCol = isUnl and accentCol or { 1, 152/255, 152/255 }
    local bdAlpha = (isSel and 0.98 or (hit.hovered and 0.65 or (isUnl and 0.26 or 0.38))) * a
    lg.setColor(bdCol[1], bdCol[2], bdCol[3], bdAlpha)
    lg.setLineWidth(isSel and 1.4 or 1.0)
    theme.drawChamferRect("line", cx, py, cardW, dockH, cut)

    -- Medallion centered above name
    local medR = msc(13.5)
    if a > 0.25 then
      csw.drawCrestMedallion(cx + cardW * 0.5, py + msc(21), medR, hk, accentCol, isUnl, isSel, false)
    end

    -- Name (UTF-8 uppercase with safe auto-fit so KRAGDOR/VALÉRIA never overflow)
    local shortName = theme.utf8Upper((def.name or hk):match("%S+$") or hk)
    local nf = theme.font("cinzel", mfs(8.4), 800)
    local maxNW = cardW - msc(6)
    local rawNW = nf:getWidth(shortName)
    local nsx = (rawNW > maxNW) and (maxNW / rawNW) or 1
    lg.setFont(nf)
    if isSel then
      lg.setColor(1, 1, 1, a)
    elseif isUnl then
      lg.setColor(238/255, 244/255, 250/255, 0.96 * a)
    else
      lg.setColor(220/255, 228/255, 238/255, 0.94 * a)
    end
    lg.print(shortName, cx + (cardW - rawNW * nsx) * 0.5, py + msc(42), 0, nsx, 1)

    -- Bottom row: difficulty diamonds OR lock + compact progress
    if isUnl then
      local diff = def.difficulty or 1
      local dSpacing = msc(8)
      local dStartX = cx + cardW * 0.5 - ((3 - 1) * dSpacing) * 0.5
      if a > 0.25 then
        csw.drawDifficultyDiamonds(dStartX, py + msc(62), diff, 3, accentCol, dSpacing, msc(2.6))
      end
    else
      local _, prog = getAchievementInfo(hk)
      local reqTxt = (prog and prog.target and prog.target > 0)
        and formatCompactProgress(prog.current, prog.target)
        or "0/1"
      local rf = theme.font("outfit", mfs(8.0), 800)
      local lIconSz = msc(8.5)
      local rawTW = lIconSz + msc(3) + rf:getWidth(reqTxt)
      local maxTW = cardW - msc(6)
      local tsx = (rawTW > maxTW) and (maxTW / rawTW) or 1
      local rx = cx + (cardW - rawTW * tsx) * 0.5
      vectorIcons.drawNavIcon("lock", rx + (lIconSz * 0.5) * tsx, py + msc(62), lIconSz * tsx, { 1, 166/255, 166/255 }, a)
      lg.setFont(rf)
      lg.setColor(1, 174/255, 174/255, 0.98 * a)
      lg.print(reqTxt, rx + (lIconSz + msc(3)) * tsx, py + msc(62) - rf:getHeight() * 0.5, 0, tsx, 1)
    end
  end
  lg.setLineWidth(1)
end

local function drawMobileLayout(viewW, viewH)
  local C = theme.C
  local safe = theme.getSafeInsets()
  local mS = max(0.90, min(1.25, viewW / 390))
  local function msc(v) return floor(v * mS + 0.5) end
  local function mfs(v) return max(8.5, v * mS) end

  local unlocked = progression.isHeroUnlocked(selectedHeroKey)
  local accentRgb = getHeroColor(selectedHeroKey, unlocked)
  local hr, hg, hb = accentRgb[1], accentRgb[2], accentRgb[3]
  local cDef = heroIndex.getCharacter(selectedHeroKey)

  local topPad = max(msc(10), safe.top + 4)
  local topH = msc(48)
  local topBarEnd = topPad + topH

  local rawT = mobileSheetAnim
  local t = max(0, min(1, rawT))
  local ctaH = msc(48)
  local ctaBotPad = msc(12) + floor(safe.bottom * 0.45)

  local peekSheetH = msc(144) + floor(safe.bottom * 0.45)
  local halfSheetH = min(msc(492), floor(viewH * 0.58))
  sheetTravelPx = max(180, halfSheetH - peekSheetH)

  local sheetH = peekSheetH + (halfSheetH - peekSheetH) * rawT
  local sy = viewH - sheetH

  local dockH = msc(76)
  local peekSy = viewH - peekSheetH
  local peekDockY = peekSy - msc(8) - dockH
  local peekConH = msc(34)
  local peekConY = peekDockY - msc(8) - peekConH
  local peekTopReserve = topBarEnd + msc(44)
  local peekBottomReserve = (viewH - peekConY) + msc(6)

  local halfConH = msc(32)
  local halfConY = (viewH - halfSheetH) - msc(8) - halfConH
  local halfTopReserve = topBarEnd + msc(6)
  local halfBottomReserve = (viewH - halfConY) + msc(6)

  local conH = floor(peekConH + (halfConH - peekConH) * t + 0.5)
  local dockGapLift = (dockH + msc(8)) * (1 - easeOutCubic(min(1, t * 1.35)))
  local conY = floor(sy - msc(8) - conH - dockGapLift + 0.5)

  local dockAlpha = max(0, min(1, 1 - t * 2.3))
  local dockY = floor(sy - msc(8) - dockH + t * msc(24) + 0.5)

  local peekMetrics = characterPreview.computeStageMetrics(viewW, viewH, true, peekBottomReserve, peekTopReserve)
  local halfMetrics = characterPreview.computeStageMetrics(viewW, viewH, true, halfBottomReserve, halfTopReserve)
  local cameraScale = 1.0 - 0.36 * t
  local cameraLiftY = -t * floor(peekMetrics.centerY - halfMetrics.centerY + 0.5)
  local liveHeroCenterY = peekMetrics.centerY + cameraLiftY

  stageRect.x, stageRect.y, stageRect.w, stageRect.h = 0, topBarEnd, viewW, max(100, conY - topBarEnd)

  -- 1. Full-bleed cosmic 3D stage (canonical peek reserves + zero-bake camera zoom/lift + wideDais)
  characterPreview.draw(0, 0, viewW, viewH, {
    isMobile = true,
    locked = not unlocked,
    isHeroLocked = isHeroLockedFn,
    topReserve = peekTopReserve,
    bottomReserve = peekBottomReserve,
    cameraScale = cameraScale,
    cameraLiftY = cameraLiftY,
    wideDais = true,
  })

  -- Brand signature over stage top (fades & lifts smoothly as sheet rises)
  local brandAlpha = max(0, min(1, 1 - t * 2.2))
  if brandAlpha > 0.02 then
    local brandY = topBarEnd + msc(7) - floor(t * msc(14))
    local brandTxt = theme.utf8Upper(i18n.t("characterSelect.brandTitle"))
    if brandTxt == "CHARACTERSELECT.BRANDTITLE" then brandTxt = "HORD SLAYER" end
    local bf = theme.font("deco", mfs(16.5), 900)
    theme.drawTrackedText(brandTxt, 0, brandY + 2, viewW, bf, { 0, 0, 0, 0.80 * brandAlpha }, "center", 1.5 * mS)
    theme.drawTrackedText(brandTxt, 0, brandY, viewW, bf, { 1, 1, 1, 0.98 * brandAlpha }, "center", 1.5 * mS)

    local subTxt = theme.utf8Upper(i18n.t("characterSelect.title"))
    local sf = theme.font("cinzel", mfs(8.0), 800)
    local subW = theme.measureTrackedText(subTxt, sf, 1.3 * mS)
    local subY = brandY + msc(21)
    csw.drawStar4(viewW * 0.5 - subW * 0.5 - msc(9), subY + sf:getHeight() * 0.5, msc(2.8), accentRgb, 0.9 * brandAlpha)
    theme.drawTrackedText(subTxt, 0, subY, viewW, sf, { hr, hg, hb, 0.92 * brandAlpha }, "center", 1.3 * mS)
    csw.drawStar4(viewW * 0.5 + subW * 0.5 + msc(9), subY + sf:getHeight() * 0.5, msc(2.8), accentRgb, 0.9 * brandAlpha)
  end

  -- 2. Chamfered Mobile Top Bar (Astrolabe + Bestiary + Achievements | Passive Souls | Settings)
  lg.setColor(6/255, 10/255, 22/255, 0.86)
  lg.rectangle("fill", 0, 0, viewW, topBarEnd)
  lg.setColor(0, 245/255, 212/255, 0.20)
  lg.setLineWidth(1.2)
  lg.line(0, topBarEnd, viewW, topBarEnd)
  csw.drawFadeRule(0, topBarEnd, min(msc(180), viewW * 0.5), accentRgb, "right_to_left", 0.92)
  lg.setLineWidth(1)

  local unseenBest = progression.getUnseenBestiaryCount()
  local unseenAch = progression.getUnseenAchievementsCount()
  local canTalent = progression.canAffordAnyMetaUpgrade()

  local bh = msc(36)
  local by = topPad + floor((topH - bh) * 0.5)
  local btnCut = msc(5)
  local gap = msc(6)

  -- Left cluster: Astrolabe (primary gold), Bestiary, Achievements
  local ux = msc(10)
  local talLbl = theme.utf8Upper(i18n.t("characterSelect.talents"))
  local talF = theme.font("cinzel", mfs(8.8), 800)
  local talW = min(msc(126), max(msc(102), ceil(msc(14) + msc(5) + talF:getWidth(talLbl) + msc(16))))
  drawRelicButton("m_nav_talents", ux, by, talW, bh, talLbl, "astrolabe_star", C.astroGold, canTalent, "talents", function()
    if callbacks.onOpenTalents then callbacks.onOpenTalents() end
  end, { cut = btnCut, fontSize = mfs(8.8), iconSize = msc(13), emphasized = true })
  ux = ux + talW + gap

  drawRelicButton("m_nav_bestiary", ux, by, bh, bh, "", "bestiary_book", C.cyan, unseenBest > 0, "bestiary", function()
    if callbacks.onOpenBestiary then callbacks.onOpenBestiary() end
  end, { cut = btnCut, iconSize = msc(14.5) })
  ux = ux + bh + gap

  drawRelicButton("m_nav_ach", ux, by, bh, bh, "", "achievements_star", C.amethystLight, unseenAch > 0, "achievements", function()
    if callbacks.onOpenAchievements then callbacks.onOpenAchievements("JOURNEY") end
  end, { cut = btnCut, iconSize = msc(14.5) })

  -- Right cluster: Settings gear + divider + Passive Souls readout (NO button border!)
  local rx = viewW - msc(10) - bh
  drawRelicButton("m_nav_settings", rx, by, bh, bh, "", "settings_gear", C.cyan, false, nil, function()
    if callbacks.onOpenSettings then callbacks.onOpenSettings() end
  end, { cut = btnCut, iconSize = msc(15) })

  rx = rx - msc(9)
  lg.setColor(1, 1, 1, 0.14)
  lg.line(rx, by + msc(7), rx, by + bh - msc(7))
  rx = rx - msc(8)

  local soulsStr = i18n.formatNumber(progression.getGold())
  local svf = theme.font("cinzel", mfs(12.2), 900)
  local sIconSz = msc(13)
  local soulsBlockW = sIconSz + msc(4) + svf:getWidth(soulsStr)
  local sLeft = max(ux + bh + msc(6), rx - soulsBlockW)
  vectorIcons.drawNavIcon("souls_star", sLeft + sIconSz * 0.5, by + bh * 0.5, sIconSz, C.astroGold, 1)
  lg.setFont(svf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(soulsStr, sLeft + sIconSz + msc(4), by + (bh - svf:getHeight()) * 0.5)

  -- 3. Thumb-zone horizontal Pose Console & fading 5-hero chamfered dock
  drawMobilePoseBar(viewW, conY, conH, hr, hg, hb, mS)
  if dockAlpha > 0.02 then
    drawMobileHeroDock(viewW, dockY, dockH, mS, dockAlpha, t < 0.30)
  end

  -- 4. Animated Chamfered Bottom Sheet (spring-driven + border/aura lerp + rotating chevron)
  local shCut = msc(14)
  if t > 0.02 then
    lg.setColor(hr, hg, hb, 0.20 * t)
    theme.drawChamferRect("fill", -2, sy - 4, viewW + 4, max(sheetH, 0) + 12, shCut + 2)
  end
  vg.push(); vg.setIdentity()
  local sg = vg.linearGradient(0, sy, 0, viewH, {
    { 0.0, { 10/255, 15/255, 28/255, 0.97 } },
    { 1.0, { 5/255, 8/255, 18/255, 0.99 } }
  })
  vg.setFillGradient(sg)
  vg.beginPath()
  vg.moveTo(shCut, sy)
  vg.lineTo(viewW - shCut, sy)
  vg.lineTo(viewW, sy + shCut)
  vg.lineTo(viewW, viewH + 2)
  vg.lineTo(0, viewH + 2)
  vg.lineTo(0, sy + shCut)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)
  vg.pop()

  local bdR = 0 + hr * t
  local bdG = (245/255) * (1 - t) + hg * t
  local bdB = (212/255) * (1 - t) + hb * t
  local bdA = 0.30 + 0.56 * t
  lg.setColor(bdR, bdG, bdB, bdA)
  lg.setLineWidth(1.3)
  lg.line(0, sy + shCut, shCut, sy, viewW - shCut, sy, viewW, sy + shCut)
  csw.drawFadeRule(shCut + msc(8), sy + 1.5, viewW - (shCut + msc(8)) * 2, accentRgb, "center", 0.65 + 0.30 * t)
  lg.setLineWidth(1)

  -- Tactile Handle & Header Drag Zone (82px tall — NO instant widgets.registerRect!)
  sheetHandleRect.x, sheetHandleRect.y, sheetHandleRect.w, sheetHandleRect.h = 0, sy, viewW, msc(82)
  local handleHovered = sheetDragActive or (
    lastPointerX >= sheetHandleRect.x and lastPointerX <= sheetHandleRect.x + sheetHandleRect.w
    and lastPointerY >= sheetHandleRect.y and lastPointerY <= sheetHandleRect.y + sheetHandleRect.h
  )
  local pillW = msc(handleHovered and 48 or 40)
  lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], handleHovered and 0.96 or (0.48 + 0.28 * t))
  lg.rectangle("fill", viewW * 0.5 - pillW * 0.5, sy + msc(6), pillW, handleHovered and 4.0 or 3.5, 2, 2)

  local hTxt = theme.utf8Upper(i18n.t("characterSelect.details"))
  local hf = theme.font("cinzel", mfs(8.6), 800)
  local htw = hf:getWidth(hTxt) + msc(36)
  local hsx = viewW * 0.5 - htw * 0.5
  csw.drawStar4(hsx, sy + msc(22), msc(2.8), accentRgb, 0.85)
  lg.setFont(hf)
  lg.setColor(handleHovered and 1 or 203/255, handleHovered and 1 or 213/255, handleHovered and 1 or 225/255, 0.98)
  lg.print(hTxt, hsx + msc(9), sy + msc(22) - hf:getHeight() * 0.5)
  -- Continuously rotating chevron (0 = UP in peek, pi = DOWN in half)
  local chCx, chCy, chR = hsx + msc(18) + hf:getWidth(hTxt), sy + msc(22), msc(3.5)
  lg.push()
  lg.translate(chCx, chCy)
  lg.rotate(t * math.pi)
  csw.drawTriangle(0, 0, chR, "up", accentRgb, 0.98)
  lg.pop()
  csw.drawStar4(hsx + htw, sy + msc(22), msc(2.8), accentRgb, 0.85)

  -- Compact Identity Header (properly tracked SIR ROLAND, high-contrast difficulty)
  local pad = msc(14)
  local innerW = viewW - pad * 2
  local idY = sy + msc(36)
  lg.setFont(theme.font("cinzel", mfs(8.6), 900))
  lg.setColor(hr, hg, hb, 0.98)
  lg.print(theme.utf8Upper(i18n.t("heroes." .. selectedHeroKey .. ".title")), pad, idY)

  local diff = cDef.difficulty or 1
  local diffKey = (diff == 1) and "beginner" or ((diff == 2) and "balanced" or "advanced")
  local diffShort = theme.utf8Upper(i18n.t("characterSelect.difficultyShort"))
  if diffShort == "CHARACTERSELECT.DIFFICULTYSHORT" then diffShort = "DIF." end
  local diffLbl = diffShort .. " " .. theme.utf8Upper(i18n.t("characterSelect.difficulty." .. diffKey))
  local df = theme.font("outfit", mfs(8.4), 800)
  lg.setFont(df)
  lg.setColor(188/255, 200/255, 218/255, 0.96)
  local dSpacing = msc(8.5)
  local dRight = viewW - pad - dSpacing * 2.5
  lg.print(diffLbl, dRight - df:getWidth(diffLbl) - msc(5), idY)
  csw.drawDifficultyDiamonds(dRight + msc(2), idY + df:getHeight() * 0.5, diff, 3, accentRgb, dSpacing, msc(2.9))

  local nmY = idY + msc(13)
  local nmF = theme.font("deco", mfs(18), 900)
  local heroName = theme.utf8Upper(cDef.name or selectedHeroKey)
  theme.drawTrackedText(heroName, pad - 1, nmY, nil, nmF, { hr, hg, hb, 0.24 }, "left", 1.4 * mS)
  theme.drawTrackedText(heroName, pad, nmY, nil, nmF, { 1, 1, 1, 1 }, "left", 1.4 * mS)

  -- Right-aligned compact role label on same row as hero name
  local roleTxt = i18n.t("heroes." .. selectedHeroKey .. ".role")
  local rf = theme.font("outfit", mfs(9.6), 600)
  lg.setFont(rf)
  lg.setColor(180/255, 194/255, 212/255, 0.95)
  local nameW = theme.measureTrackedText(heroName, nmF, 1.4 * mS)
  if pad + nameW + msc(12) + rf:getWidth(roleTxt) <= viewW - pad then
    lg.printf(roleTxt, pad, nmY + (nmF:getHeight() - rf:getHeight()) * 0.55, innerW, "right")
  end

  local ctaY = viewH - ctaH - ctaBotPad

  -- Expanded content with staggered easeOutCubic cascade reveal
  local tabsP = cascadeProgress(t, 0.16, 0.54)
  if tabsP > 0.01 then
    local tabsY = nmY + msc(28) + floor(msc(14) * (1 - tabsP) + 0.5)
    local tabInteractive = (t > 0.55)
    lg.setColor(0, 245/255, 212/255, 0.14 * tabsP)
    lg.line(pad, tabsY - msc(5), viewW - pad, tabsY - msc(5))

    local tabH = msc(30)
    local tabGap = msc(6)
    local tabW = floor((innerW - tabGap) * 0.5)
    local tabDefs = {
      { id = "combat", lbl = theme.utf8Upper(i18n.t("characterSelect.tabCombat")) },
      { id = "record", lbl = theme.utf8Upper(i18n.t("characterSelect.tabRecord")) },
    }
    if tabDefs[1].lbl == "CHARACTERSELECT.TABCOMBAT" then tabDefs[1].lbl = "COMBATE" end
    if tabDefs[2].lbl == "CHARACTERSELECT.TABRECORD" then tabDefs[2].lbl = "REGISTRO & LORE" end

    local tf = theme.font("cinzel", mfs(9.0), 800)
    for idx, tb in ipairs(tabDefs) do
      local tx = pad + (idx - 1) * (tabW + tabGap)
      local active = (mobileTab == tb.id)
      local hit = { hovered = false }
      if tabInteractive then
        hit = widgets.registerRect("m_tab_" .. tb.id, tx, tabsY, tabW, tabH, function()
          mobileTab = tb.id
          mobilePaneScroll = 0
        end)
      end
      if active then
        lg.setColor(hr * 0.20 + 0.04, hg * 0.20 + 0.05, hb * 0.20 + 0.08, 0.96 * tabsP)
        theme.drawChamferRect("fill", tx, tabsY, tabW, tabH, msc(5))
        lg.setColor(hr, hg, hb, 0.92 * tabsP)
        lg.setLineWidth(1.2)
        theme.drawChamferRect("line", tx, tabsY, tabW, tabH, msc(5))
        lg.setColor(hr, hg, hb, tabsP)
        lg.rectangle("fill", tx + msc(8), tabsY + tabH - 2.5, tabW - msc(16), 2.5)
        lg.setColor(1, 1, 1, tabsP)
      else
        lg.setColor(12/255, 18/255, 32/255, (hit.hovered and 0.92 or 0.74) * tabsP)
        theme.drawChamferRect("fill", tx, tabsY, tabW, tabH, msc(5))
        lg.setColor(1, 1, 1, (hit.hovered and 0.28 or 0.14) * tabsP)
        lg.setLineWidth(1.0)
        theme.drawChamferRect("line", tx, tabsY, tabW, tabH, msc(5))
        lg.setColor(198/255, 210/255, 226/255, 0.90 * tabsP)
      end
      lg.setFont(tf)
      lg.printf(tb.lbl, tx, tabsY + (tabH - tf:getHeight()) * 0.5, tabW, "center")
    end
    lg.setLineWidth(1)

    local panY = tabsY + tabH + msc(10)
    local panH = max(0, (ctaY - msc(10)) - panY)
    if t > 0.65 and panH > 20 then
      swipeRect.x, swipeRect.y, swipeRect.w, swipeRect.h = pad, panY, innerW, panH
    else
      swipeRect.x, swipeRect.y, swipeRect.w, swipeRect.h = 0, 0, 0, 0
    end

    if panH > 6 then
      local p1 = cascadeProgress(t, 0.22, 0.58)
      local p2 = cascadeProgress(t, 0.32, 0.70)
      local p3 = cascadeProgress(t, 0.42, 0.82)
      local p4 = cascadeProgress(t, 0.52, 0.94)
      local cGap = msc(8)
      local contentW = innerW
      local contentH = 0
      if mobileTab == "combat" then
        local c1H, c2H, c3H, mH = msc(82), msc(96), msc(82), msc(96)
        local sH = (not unlocked) and msc(86) or 0
        contentH = c1H + c2H + c3H + mH + (sH > 0 and (sH + cGap) or 0) + cGap * 3 + msc(6)
        mobilePaneMaxScroll = max(0, contentH - panH)
        mobilePaneScroll = max(0, min(mobilePaneMaxScroll, mobilePaneScroll))
        if mobilePaneMaxScroll > 0 then contentW = innerW - msc(8) end

        local wType = i18n.t("heroes." .. selectedHeroKey .. ".weapon.type")
        local cdStr = csw.formatCooldown(cDef.stats and cDef.stats.skillCooldownMax)
        local curY = panY - mobilePaneScroll

        lg.push("all")
        lg.intersectScissor(0, floor(panY), viewW, ceil(panH))
        drawLoadoutCard(pad, curY + floor(msc(16) * (1 - p1) + 0.5), contentW, c1H,
          i18n.t("characterSelect.startingWeapon"), wType, false,
          i18n.t("heroes." .. selectedHeroKey .. ".weapon.name"),
          i18n.t("heroes." .. selectedHeroKey .. ".weapon.description"),
          "weapon", selectedHeroKey, accentRgb, false, mS * 0.90, p1)
        curY = curY + c1H + cGap

        drawLoadoutCard(pad, curY + floor(msc(16) * (1 - p2) + 0.5), contentW, c2H,
          i18n.t("characterSelect.ancestralPower"), cdStr, true,
          i18n.t("heroes." .. selectedHeroKey .. ".skill.name"),
          i18n.t("heroes." .. selectedHeroKey .. ".skill.description"),
          "skill", selectedHeroKey, accentRgb, true, mS * 0.90, p2)
        curY = curY + c2H + cGap

        drawLoadoutCard(pad, curY + floor(msc(16) * (1 - p3) + 0.5), contentW, c3H,
          i18n.t("characterSelect.passiveBlessing"), nil, false,
          i18n.t("heroes." .. selectedHeroKey .. ".passive.name"),
          i18n.t("heroes." .. selectedHeroKey .. ".passive.description"),
          "passive", selectedHeroKey, accentRgb, false, mS * 0.90, p3)
        curY = curY + c3H + cGap

        drawCombatMatrixCard(pad, curY + floor(msc(16) * (1 - p4) + 0.5), contentW, mH, selectedHeroKey, unlocked, accentRgb, mS * 0.92, p4)
        curY = curY + mH + cGap

        if not unlocked then
          drawSealOrLoreBox(pad, curY + floor(msc(16) * (1 - p4) + 0.5), contentW, selectedHeroKey, false, accentRgb, 2, mS * 0.90, sH, p4)
        end
        lg.pop()
      else
        local rec = progression.getHeroRecord(selectedHeroKey)
        local runsN = rec and (rec.runsPlayed or 0) or 0
        local bestS = rec and (rec.bestSeconds or 0) or 0
        local maxK = rec and (rec.maxKills or 0) or 0
        local stKey = unlocked and (progression.getHeroStatusKey(selectedHeroKey) or "awake") or "locked"
        local stTxt = theme.utf8Upper(i18n.t("progression.heroStatus." .. stKey))
        local runsStr = theme.utf8Upper((runsN == 0) and i18n.t("characterSelect.runs.zero") or i18n.t("characterSelect.runs.other", { count = runsN }))

        local recH, loreH, guideH = msc(112), msc(104), msc(88)
        contentH = recH + loreH + guideH + cGap * 2 + msc(4)
        mobilePaneMaxScroll = max(0, contentH - panH)
        mobilePaneScroll = max(0, min(mobilePaneMaxScroll, mobilePaneScroll))
        if mobilePaneMaxScroll > 0 then contentW = innerW - msc(8) end

        local curY = panY - mobilePaneScroll
        lg.push("all")
        lg.intersectScissor(0, floor(panY), viewW, ceil(panH))

        -- Battle Record Panel (p1)
        if p1 > 0.01 then
          local rY = curY + floor(msc(16) * (1 - p1) + 0.5)
          lg.setColor(10/255, 16/255, 32/255, 0.84 * p1)
          theme.drawChamferRect("fill", pad, rY, contentW, recH, msc(7))
          lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.28 * p1)
          lg.setLineWidth(1.1)
          theme.drawChamferRect("line", pad, rY, contentW, recH, msc(7))
          lg.setFont(theme.font("cinzel", mfs(9.2), 900))
          lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], p1)
          lg.print(theme.utf8Upper(i18n.t("characterSelect.battleRecord")), pad + msc(12), rY + msc(10))

          local rbf = theme.font("mono", mfs(7.8), 700)
          local rbw = rbf:getWidth(runsStr) + msc(12)
          local rbh = msc(17)
          lg.setColor(1, 1, 1, 0.08 * p1)
          theme.drawChamferRect("fill", pad + contentW - msc(12) - rbw, rY + msc(8), rbw, rbh, msc(3))
          lg.setFont(rbf)
          lg.setColor(220/255, 230/255, 242/255, 0.96 * p1)
          lg.printf(runsStr, pad + contentW - msc(12) - rbw, rY + msc(8) + (rbh - rbf:getHeight()) * 0.5, rbw, "center")

          local subGap = msc(6)
          local subW = (contentW - msc(24) - subGap * 2) / 3
          local subY = rY + msc(32)
          local subH = recH - msc(42)
          local stCol = STATUS_COLORS[stKey] or C.cyan
          local cols = {
            { lbl = theme.utf8Upper(i18n.t("characterSelect.bestTime")), val = theme.formatClock(bestS), vCol = (bestS > 0) and C.astroGold or { 0.94, 0.96, 0.98 } },
            { lbl = theme.utf8Upper(i18n.t("characterSelect.maxKills")), val = i18n.formatNumber(maxK), vCol = (maxK > 0) and { 1.0, 0.60, 0.54 } or { 0.94, 0.96, 0.98 } },
            { lbl = theme.utf8Upper(i18n.t("characterSelect.status")),   val = stTxt, vCol = stCol },
          }
          for idx, it in ipairs(cols) do
            local sx = pad + msc(12) + (idx - 1) * (subW + subGap)
            lg.setColor(6/255, 10/255, 20/255, 0.78 * p1)
            theme.drawChamferRect("fill", sx, subY, subW, subH, msc(5))
            lg.setColor(1, 1, 1, 0.12 * p1)
            theme.drawChamferRect("line", sx, subY, subW, subH, msc(5))
            local slf = theme.font("outfit", mfs(7.4), 800)
            lg.setFont(slf)
            lg.setColor(186/255, 198/255, 214/255, 0.96 * p1)
            lg.printf(it.lbl, sx + 3, subY + msc(10), subW - 6, "center")
            local svf = theme.font("cinzel", (idx == 3) and mfs(10.0) or mfs(13.5), 900)
            lg.setFont(svf)
            lg.setColor(it.vCol[1], it.vCol[2], it.vCol[3], p1)
            local rawVW = svf:getWidth(it.val)
            local maxVW = subW - 6
            if rawVW > maxVW then
              local vsx = maxVW / rawVW
              lg.print(it.val, sx + (subW - rawVW * vsx) * 0.5, subY + subH * 0.58 - svf:getHeight() * 0.4, 0, vsx, 1)
            else
              lg.printf(it.val, sx + 3, subY + subH * 0.58 - svf:getHeight() * 0.4, subW - 6, "center")
            end
          end
        end
        curY = curY + recH + cGap

        drawSealOrLoreBox(pad, curY + floor(msc(16) * (1 - p2) + 0.5), contentW, selectedHeroKey, true, accentRgb, 5, mS * 0.90, loreH, p2)
        curY = curY + loreH + cGap

        if unlocked then
          if p3 > 0.01 then
            local gY = curY + floor(msc(16) * (1 - p3) + 0.5)
            lg.setColor(10/255, 16/255, 32/255, 0.78 * p3)
            theme.drawChamferRect("fill", pad, gY, contentW, guideH, msc(7))
            lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.26 * p3)
            theme.drawChamferRect("line", pad, gY, contentW, guideH, msc(7))
            csw.drawStar4(pad + msc(16), gY + msc(17), msc(4.0), accentRgb, 0.95 * p3)
            lg.setFont(theme.font("cinzel", mfs(8.8), 900))
            lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], p3)
            lg.print(theme.utf8Upper(i18n.t("characterSelect.guidance")), pad + msc(26), gY + msc(11))
            theme.drawWrappedText(i18n.t("characterSelect.guidanceText"), pad + msc(12), gY + msc(30), contentW - msc(24), theme.font("outfit", mfs(9.8), 500), { 208/255, 218/255, 232/255, 0.96 * p3 }, "left", 3)
          end
        else
          drawSealOrLoreBox(pad, curY + floor(msc(16) * (1 - p3) + 0.5), contentW, selectedHeroKey, false, accentRgb, 2, mS * 0.90, guideH, p3)
        end
        lg.pop()
      end

      -- Slim scrollbar indicator when pane overflows
      if mobilePaneMaxScroll > 0 and p1 > 0.05 then
        local sbX = viewW - pad - 2
        local sbH = panH
        local thumbH = max(msc(26), floor(sbH * (panH / contentH)))
        local thumbY = panY + floor((sbH - thumbH) * (mobilePaneScroll / mobilePaneMaxScroll))
        lg.setColor(1, 1, 1, 0.10 * p1)
        lg.rectangle("fill", sbX, panY, 3, sbH, 2, 2)
        lg.setColor(hr, hg, hb, 0.72 * p1)
        lg.rectangle("fill", sbX, thumbY, 3, thumbH, 2, 2)
      end
    end
  else
    swipeRect.x, swipeRect.y, swipeRect.w, swipeRect.h = 0, 0, 0, 0
  end

  -- 5. Mobile Chamfered CTA (JOGAR / VER REQUISITO)
  local ctaLabel = unlocked and theme.utf8Upper(i18n.t("characterSelect.start")) or theme.utf8Upper(i18n.t("characterSelect.viewRequirement"))
  if ctaLabel == "CHARACTERSELECT.VIEWREQUIREMENT" then ctaLabel = "VER REQUISITO" end
  csw.drawCatalystCTA("m_start_btn", pad, ctaY, innerW, ctaH, ctaLabel, accentRgb, function()
    M.triggerStartAction()
  end, { locked = not unlocked, fontSize = mfs(12.5), hideHotkey = true, clock = clock })
end

-- ============================================================================
-- DESKTOP PEDESTAL CONSOLE (2 separated chamfered groups: Camera | Pose)
-- ============================================================================

local function drawPedestalConsole(centerX, centerW, conY, hr, hg, hb, S)
  S = S or 1
  local function sc(v) return floor(v * S + 0.5) end
  local function fs(v) return max(9, v * S) end

  local f = theme.font("cinzel", fs(9.8), 800)
  local flipLbl = theme.utf8Upper(i18n.t("characterSelect.rotate"))
  local idleLbl = theme.utf8Upper(i18n.t("characterSelect.idle"))
  local atkLbl = theme.utf8Upper(i18n.t("characterSelect.attack"))
  local sklLbl = theme.utf8Upper(i18n.t("characterSelect.power"))

  local iconSz, gapIcon, padBtnX = sc(13), sc(6), sc(14)
  local conH = sc(36)
  local cut = sc(6)
  local groupGap = sc(12)

  local flipW = ceil(padBtnX * 2 + iconSz + gapIcon + f:getWidth(flipLbl) + sc(2))
  local poseItems = {
    { id = "pose_idle",   mode = "idle",   icon = "pose_idle",   lbl = idleLbl },
    { id = "pose_combat", mode = "combat", icon = "pose_attack", lbl = atkLbl },
    { id = "pose_skill",  mode = "skill",  icon = "pose_power",  lbl = sklLbl },
  }
  local poseWidths, clusterW = {}, sc(8)
  for i, it in ipairs(poseItems) do
    local pw = ceil(padBtnX * 2 + iconSz + gapIcon + f:getWidth(it.lbl))
    poseWidths[i] = pw
    clusterW = clusterW + pw + (i > 1 and sc(4) or 0)
  end

  local totalW = flipW + groupGap + clusterW
  local startX = floor(centerX + (centerW - totalW) * 0.5 + 0.5)

  -- Group A: Independent Camera Rotate toggle
  local flipHit = widgets.registerRect("pose_flip", startX, conY, flipW, conH, function()
    facing = characterPreview.flipFacing()
  end)
  lg.setColor(0, 0, 0, 0.55)
  theme.drawChamferRect("fill", startX, conY + 3, flipW, conH, cut)
  lg.setColor(flipHit.hovered and (hr * 0.16 + 0.04) or 10/255, flipHit.hovered and (hg * 0.16 + 0.05) or 16/255, flipHit.hovered and (hb * 0.16 + 0.09) or 30/255, 0.92)
  theme.drawChamferRect("fill", startX, conY, flipW, conH, cut)
  lg.setColor(flipHit.hovered and hr or 200/255, flipHit.hovered and hg or 214/255, flipHit.hovered and hb or 230/255, flipHit.hovered and 0.92 or 0.30)
  lg.setLineWidth(1.2)
  theme.drawChamferRect("line", startX, conY, flipW, conH, cut)

  local fCol = flipHit.hovered and { 1, 1, 1, 1 } or { 226/255, 234/255, 244/255, 0.98 }
  local flipStart = startX + (flipW - (iconSz + gapIcon + f:getWidth(flipLbl))) * 0.5
  vectorIcons.drawNavIcon("pose_rotate", flipStart + iconSz * 0.5, conY + conH * 0.5, iconSz, fCol, 1)
  lg.setFont(f)
  lg.setColor(fCol[1], fCol[2], fCol[3], 1)
  lg.print(flipLbl, flipStart + iconSz + gapIcon, conY + (conH - f:getHeight()) * 0.5)

  -- Group B: Segmented Animation Pose selector (high-contrast inactive states!)
  local gx = startX + flipW + groupGap
  lg.setColor(0, 0, 0, 0.55)
  theme.drawChamferRect("fill", gx, conY + 3, clusterW, conH, cut)
  lg.setColor(8/255, 13/255, 26/255, 0.92)
  theme.drawChamferRect("fill", gx, conY, clusterW, conH, cut)
  lg.setColor(200/255, 214/255, 230/255, 0.28)
  lg.setLineWidth(1.2)
  theme.drawChamferRect("line", gx, conY, clusterW, conH, cut)

  local tx = gx + sc(4)
  local innerY, innerH = conY + sc(4), conH - sc(8)
  for i, it in ipairs(poseItems) do
    local pw = poseWidths[i]
    local isActive = (poseMode == it.mode)
    local hit = widgets.registerRect(it.id, tx, innerY, pw, innerH, function()
      M.setPoseMode(it.mode)
    end)
    if isActive then
      lg.setColor(hr * 0.22 + 0.04, hg * 0.22 + 0.05, hb * 0.22 + 0.08, 0.96)
      theme.drawChamferRect("fill", tx, innerY, pw, innerH, sc(4))
      lg.setColor(hr, hg, hb, 0.95)
      lg.setLineWidth(1.1)
      theme.drawChamferRect("line", tx, innerY, pw, innerH, sc(4))
    elseif hit.hovered then
      lg.setColor(1, 1, 1, 0.08)
      theme.drawChamferRect("fill", tx, innerY, pw, innerH, sc(4))
    end
    local sx = tx + (pw - (iconSz + gapIcon + f:getWidth(it.lbl))) * 0.5
    if isActive then
      vectorIcons.drawNavIcon(it.icon, sx + iconSz * 0.5, innerY + innerH * 0.5, iconSz, { hr, hg, hb, 1 }, 1)
      lg.setColor(1, 1, 1, 1)
    else
      local ic = hit.hovered and { 1, 1, 1, 1 } or { 203/255, 213/255, 225/255, 0.92 }
      vectorIcons.drawNavIcon(it.icon, sx + iconSz * 0.5, innerY + innerH * 0.5, iconSz, ic, 1)
      lg.setColor(ic[1], ic[2], ic[3], ic[4])
    end
    lg.setFont(f)
    lg.print(it.lbl, sx + iconSz + gapIcon, innerY + (innerH - f:getHeight()) * 0.5)
    tx = tx + pw + sc(4)
  end
  lg.setLineWidth(1)
  return conH
end

-- ============================================================================
-- MAIN DRAW
-- ============================================================================

function M.draw(viewW, viewH)
  local C = theme.C
  local isMobile = (viewW < 720)
  local unlocked = progression.isHeroUnlocked(selectedHeroKey)
  local hr, hg, hb = theme.hexToRgb(theme.HERO_COLORS[selectedHeroKey] or "#f1c40f", 1)
  stageAccentRgb[1], stageAccentRgb[2], stageAccentRgb[3], stageAccentRgb[4] = hr, hg, hb, 1

  lg.setColor(C.sceneBg[1], C.sceneBg[2], C.sceneBg[3], 1)
  lg.rectangle("fill", 0, 0, viewW, viewH)

  if isMobile then
    drawMobileLayout(viewW, viewH)
  else
    local S = computeUiScale(viewW, viewH)
    local function sc(v) return floor(v * S + 0.5) end

    local padX = sc(20)
    local hdrY = sc(10)
    local hdrH = sc(56)
    local bodyY = hdrY + hdrH + sc(10)
    local bodyH = viewH - bodyY - sc(16)
    local rightW = floor(min(sc(436), max(sc(370), viewW * 0.33)))
    local rightX = viewW - padX - rightW
    -- Keep 3D stage, pose console, and hero dock mathematically centered on the exact same X axis
    local stageX, stageY, stageW, stageH = 0, hdrY + hdrH - sc(4), rightX, viewH - (hdrY + hdrH - sc(4))
    local stageAreaX = sc(12)
    local stageAreaW = stageW - sc(24)

    -- Reserve bottom space inside stage for pedestal controls + horizontal hero dock
    local dockTotalH = sc(22) + sc(84)
    local conH = sc(36)
    local dockY = viewH - sc(16) - dockTotalH
    local conY = dockY - sc(12) - conH
    local bottomReserve = (viewH - conY) + sc(12)

    -- 1. Expanded Full-Bleed 3D Stage (fills entire left/center canvas)
    stageRect.x, stageRect.y, stageRect.w, stageRect.h = stageX, stageY, stageW, max(120, conY - stageY)
    characterPreview.draw(stageX, stageY, stageW, stageH, {
      isMobile = false,
      locked = not unlocked,
      isHeroLocked = isHeroLockedFn,
      bottomReserve = bottomReserve,
    })

    -- 2. Separated Pedestal Controls & Horizontal Hero Dock
    drawPedestalConsole(stageAreaX, stageAreaW, conY, hr, hg, hb, S)
    drawHorizontalHeroDock(stageAreaX, stageAreaW, dockY, S)

    -- 3. Right Wing: Tabbed Dossier (COMBATE | REGISTRO & LORE) + Chamfered JOGAR CTA
    drawDossierWing(rightX, bodyY, rightW, bodyH, selectedHeroKey, true, S)

    -- 4. Top Bar (HORD SLAYER + Meta-Progression + Souls + Settings + Quit)
    drawDesktopTopBar(viewW, stageAccentRgb, hr, hg, hb, S)
  end

  if lockedModalHeroKey then
    drawLockedModal(viewW, viewH, lockedModalHeroKey, true)
  end
  if pauseModal.isHomeSettingsOpen() then
    pauseModal.drawHomeSettings(viewW, viewH)
  end
end

-- Exposes isolated wing/modal painters for V20 QA sheet
M.drawDesktopTopBar = drawDesktopTopBar
M.drawRosterWing = drawRosterWing
M.drawArchetypeBeacon = drawArchetypeBeacon
M.drawDossierWing = drawDossierWing
M.drawLockedModal = drawLockedModal

-- ============================================================================
-- POINTER, TOUCH & KEYBOARD INPUT
-- ============================================================================

local function pointIn(px, py, r)
  return px >= r.x and px <= (r.x + r.w) and py >= r.y and py <= (r.y + r.h)
end

local function handlePointerDown(x, y)
  lastPointerX, lastPointerY = x, y
  if lockedModalHeroKey or langDropdownOpen or pauseModal.isHomeSettingsOpen() then return false end
  if sheetHandleRect.w > 0 and pointIn(x, y, sheetHandleRect) then
    sheetDragActive = true
    sheetDragStartY = y
    sheetDragLastY = y
    sheetDragDist = 0
    sheetDragStartAnim = mobileSheetAnim
    sheetDragVelY = 0
    sheetDragLastClock = clock
    mobileSheetVel = 0
    return true
  end
  if mobileSheetState == "half" and swipeRect.w > 0 and pointIn(x, y, swipeRect) then
    paneDragActive, paneDragStartX, paneDragStartY, paneDragLastY = true, x, y, y
    return true
  end
  local edgeM = (stageRect.w < 720) and 18 or 56
  if x >= stageRect.x + edgeM and x <= stageRect.x + stageRect.w - edgeM and y >= stageRect.y + 12 and y <= stageRect.y + stageRect.h - 12 then
    stageDragActive = true
    stageDragStartX = x
    stageDragStartY = y
    stageDragDist = 0
    stageSwipeCommitted = false
    return true
  end
  return false
end

local function handlePointerMove(x, y)
  lastPointerX, lastPointerY = x, y
  if stageRect.w > 0 and stageRect.h > 0 then
    local nx = (x - (stageRect.x + stageRect.w * 0.5)) / (stageRect.w * 0.5)
    local ny = (y - (stageRect.y + stageRect.h * 0.5)) / (stageRect.h * 0.5)
    characterPreview.setParallax(nx, ny)
  end
  if sheetDragActive then
    local dy = y - sheetDragStartY
    local stepDy = y - sheetDragLastY
    local dtStep = max(1/120, clock - sheetDragLastClock)
    sheetDragLastClock = clock
    sheetDragLastY = y
    sheetDragDist = dy
    local instVel = stepDy / dtStep
    sheetDragVelY = sheetDragVelY * 0.55 + instVel * 0.45

    local raw = sheetDragStartAnim - (dy / max(1, sheetTravelPx))
    if raw < 0 then
      raw = raw * 0.16
    elseif raw > 1 then
      raw = 1 + (raw - 1) * 0.16
    end
    mobileSheetAnim = raw
    return true
  end
  if paneDragActive then
    local dyTotal = abs(y - paneDragStartY)
    local dxTotal = abs(x - paneDragStartX)
    if dyTotal > 6 and dyTotal >= dxTotal then
      mobilePaneScroll = max(0, min(mobilePaneMaxScroll, mobilePaneScroll + (paneDragLastY - y)))
    end
    paneDragLastY = y
    return true
  end
  if stageDragActive then
    local dx = x - stageDragStartX
    local dy = y - stageDragStartY
    stageDragDist = max(stageDragDist, abs(dx) + abs(dy))
    if not stageSwipeCommitted and abs(dx) >= 48 and abs(dx) > abs(dy) * 1.15 then
      stageSwipeCommitted = true
      M.stepHero(dx < 0 and 1 or -1)
    end
    return true
  end
  return false
end

local function handlePointerUp(x, y)
  if sheetDragActive then
    sheetDragActive = false
    if abs(sheetDragDist) < 10 then
      animateMobileSheetTo(mobileSheetState == "half" and "peek" or "half", true)
    else
      local velAnim = -sheetDragVelY / max(1, sheetTravelPx)
      local shouldOpen = (velAnim > 1.15) or (velAnim > -1.15 and mobileSheetAnim > 0.38)
      mobileSheetVel = max(-6, min(6, velAnim * 0.65))
      animateMobileSheetTo(shouldOpen and "half" or "peek", true)
    end
    return true
  end
  if paneDragActive then
    paneDragActive = false
    local dx = x - paneDragStartX
    local dy = y - paneDragStartY
    if abs(dx) > 42 and abs(dx) > abs(dy) * 1.35 then
      local idx = 1
      for i, tb in ipairs(MOBILE_TABS) do if tb == mobileTab then idx = i; break end end
      idx = max(1, min(#MOBILE_TABS, idx + (dx < 0 and 1 or -1)))
      mobileTab = MOBILE_TABS[idx]
      mobilePaneScroll = 0
    end
    return true
  end
  if stageDragActive then
    stageDragActive = false
    if not stageSwipeCommitted and not lockedModalHeroKey and stageDragDist < 10 then
      characterPreview.triggerAttack(false)
    end
    stageSwipeCommitted = false
    return true
  end
  return false
end

function M.wheelmoved(_wx, wy)
  if mobileSheetState == "half" and mobilePaneMaxScroll > 0 then
    mobilePaneScroll = max(0, min(mobilePaneMaxScroll, mobilePaneScroll - (wy or 0) * 32))
    return true
  end
  return false
end

function M.mousemoved(x, y) handlePointerMove(x, y) end
function M.mousepressed(x, y, btn) if btn ~= 1 then return false end; return handlePointerDown(x, y) end
function M.mousereleased(x, y) return handlePointerUp(x, y) end
function M.touchpressed(id, x, y) return handlePointerDown(x, y) end
function M.touchmoved(id, x, y) return handlePointerMove(x, y) end
function M.touchreleased(id, x, y) return handlePointerUp(x, y) end

function M.keypressed(key)
  if lockedModalHeroKey then
    if key == "escape" or key == "space" or key == "return" or key == "kpenter" then
      lockedModalHeroKey = nil
    end
    return true
  end
  if langDropdownOpen and key == "escape" then
    langDropdownOpen = false
    return true
  end
  if key == "left" or key == "a" or key == "up" then
    M.stepHero(-1)
    return true
  elseif key == "right" or key == "d" or key == "down" then
    M.stepHero(1)
    return true
  elseif key == "tab" then
    dossierTab = (dossierTab == "combat") and "record" or "combat"
    audio.play("click", 0.65, { noJitter = true })
    return true
  elseif key == "space" or key == "return" or key == "kpenter" then
    M.triggerStartAction()
    return true
  end
  return false
end

return M
