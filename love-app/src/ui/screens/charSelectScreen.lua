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
local MOBILE_TABS = { "arsenal", "stats", "bio" }

local OPT_PANEL = { gradient = "obsidian", shadow = { dy = 6, alpha = 0.58 }, insetHighlight = 0.12 }

local selectedHeroKey = "KNIGHT"
local poseMode = "idle" -- "idle" | "combat" | "skill"
local facing = 1
local langDropdownOpen = false
local lockedModalHeroKey = nil
local mobileSheetState = "peek" -- "peek" | "half"
local mobileTab = "arsenal" -- "arsenal" | "stats" | "bio"
local carouselScrollX = 0
local clock = 0

-- Gesture states
local stageDragActive, stageDragStartX, stageDragDist = false, 0, 0
local stageRect = { x = 0, y = 0, w = 0, h = 0 }
local sheetDragActive, sheetDragStartY, sheetDragDist = false, 0, 0
local sheetHandleRect = { x = 0, y = 0, w = 0, h = 0 }
local swipeActive, swipeStartX, swipeStartY = false, 0, 0
local swipeRect = { x = 0, y = 0, w = 0, h = 0 }
local carouselDragActive, carouselDragLastX = false, 0
local carouselRect = { x = 0, y = 0, w = 0, h = 0 }

local stageAccentRgb = { 1, 1, 1, 1 }

local callbacks = {
  onStartRun = nil,
  onOpenTalents = nil,
  onOpenBestiary = nil,
  onOpenAchievements = nil,
}

function M.setCallbacks(cb) callbacks = cb or {} end
function M.getSelectedHeroKey() return selectedHeroKey end
function M.getMobileSheetState() return mobileSheetState end
function M.getMobileTab() return mobileTab end
function M.isLockedModalOpen() return lockedModalHeroKey ~= nil end
function M.isLangDropdownOpen() return langDropdownOpen end
function M.setLangDropdownOpen(v) langDropdownOpen = not not v end

function M.setSelectedHeroKey(hk, opts)
  opts = opts or {}
  if not HERO_BARS[hk] then hk = "KNIGHT" end
  selectedHeroKey = hk
  characterPreview.setHero(hk, opts)
end

function M.setMobileSheetState(st)
  mobileSheetState = (st == "half") and "half" or "peek"
end

function M.setMobileTab(tab)
  if tab == "arsenal" or tab == "stats" or tab == "bio" then
    mobileTab = tab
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
  lg.print(i18n.t("settings.language.label"):upper(), dx + 24, dy + 8)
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

local function drawRelicButton(id, x, y, w, h, label, iconName, hoverColor, pipOn, pipKind, onClick)
  local hit = widgets.registerRect(id, x, y, w, h, onClick)
  local lift = hit.hovered and -1.5 or 0
  local by = y + lift
  local fill = hit.hovered and { hoverColor[1] * 0.14 + 0.04, hoverColor[2] * 0.14 + 0.05, hoverColor[3] * 0.14 + 0.09, 0.94 } or { 12/255, 18/255, 34/255, 0.72 }
  local bd = hit.hovered and hoverColor or { 1, 1, 1, 0.13 }
  local fg = hit.hovered and hoverColor or { 200/255, 214/255, 229/255, 1 }

  if hit.hovered then
    lg.setColor(hoverColor[1], hoverColor[2], hoverColor[3], 0.22)
    lg.rectangle("fill", x - 2, by - 2, w + 4, h + 4, 10, 10)
  end
  lg.setColor(0, 0, 0, 0.45)
  lg.rectangle("fill", x, by + 3, w, h, 9, 9)
  lg.setColor(fill[1], fill[2], fill[3], fill[4])
  lg.rectangle("fill", x, by, w, h, 9, 9)
  lg.setColor(bd[1], bd[2], bd[3], bd[4] or 1)
  lg.setLineWidth(1.2)
  lg.rectangle("line", x, by, w, h, 9, 9)
  lg.setLineWidth(1)

  local f = theme.font("cinzel", 10.5, 800)
  local iconSz = 13.5
  local hasLbl = (label and label ~= "")
  if hasLbl then
    local tw = iconSz + 6 + f:getWidth(label)
    local sx = x + (w - tw) * 0.5
    vectorIcons.drawNavIcon(iconName, sx + iconSz * 0.5, by + h * 0.5, iconSz, fg, 1)
    lg.setFont(f)
    lg.setColor(fg[1], fg[2], fg[3], 1)
    lg.print(label, sx + iconSz + 6, by + (h - f:getHeight()) * 0.5)
  else
    vectorIcons.drawNavIcon(iconName, x + w * 0.5, by + h * 0.5, 13.5, fg, 1)
  end

  if pipOn then
    csw.drawRelicPip(x + w - 2, by + 2, hoverColor, pipKind, clock, not hasLbl)
  end
end

local function drawDesktopTopBar(viewW, accentRgb, hr, hg, hb)
  local C = theme.C
  local padX = 20
  local hdrY, hdrH = 8, 50
  local hdrW = viewW - padX * 2

  -- Sleek dark translucent bar with single bottom accent line (no heavy rounded outer border!)
  lg.setColor(6/255, 10/255, 22/255, 0.72)
  lg.rectangle("fill", padX, hdrY, hdrW, hdrH, 10, 10)
  lg.setColor(0, 245/255, 212/255, 0.18)
  lg.setLineWidth(1.5)
  lg.line(padX + 6, hdrY + hdrH, padX + hdrW - 6, hdrY + hdrH)
  -- Left hero-colored glowing underline (.char-scene-header::after)
  csw.drawFadeRule(padX + 6, hdrY + hdrH, min(260, hdrW * 0.25), accentRgb, "right_to_left", 0.95)
  lg.setLineWidth(1)

  -- Brand Group: Eyebrow (lines + star4 + SINTONIA ANCESTRAL) + Pure white ALTAR DOS CONDENADOS
  local ef = theme.font("cinzel", 9.0, 800)
  local eyeTxt = i18n.t("characterSelect.eyebrow"):upper()
  local ex = padX + 14
  local ey = hdrY + 6
  csw.drawFadeRule(ex, ey + 6, 26, accentRgb, "left_to_right", 0.85)
  csw.drawStar4(ex + 34, ey + 6, 4.5, accentRgb, 0.96)
  theme.drawTrackedText(eyeTxt, ex + 44, ey, nil, ef, accentRgb, "left", 2.0)
  local eyeEnd = ex + 44 + ef:getWidth(eyeTxt) + #eyeTxt * 1.4
  csw.drawFadeRule(eyeEnd + 6, ey + 6, 26, accentRgb, "right_to_left", 0.85)

  local tf = theme.font("deco", 19, 900)
  local titleTxt = i18n.t("characterSelect.title"):upper()
  lg.setFont(tf)
  lg.setColor(0, 0, 0, 0.85)
  lg.print(titleTxt, ex + 2, hdrY + 23)
  lg.setColor(hr, hg, hb, 0.28)
  lg.print(titleTxt, ex - 1, hdrY + 20)
  lg.print(titleTxt, ex + 1, hdrY + 20)
  lg.setColor(1, 1, 1, 1)
  lg.print(titleTxt, ex, hdrY + 20)

  -- Utilities (right-to-left: Astrolábio, Conquistas, Bestiário, Almas, Idioma)
  local unseenBest = progression.getUnseenBestiaryCount()
  local unseenAch = progression.getUnseenAchievementsCount()
  local canTalent = progression.canAffordAnyMetaUpgrade()
  local langs = i18n.getLanguages()
  local curLang = i18n.getLanguage()
  local curLangName = "Português"
  for _, l in ipairs(langs) do
    if l.code == curLang then curLangName = l.label; break end
  end

  local rx = padX + hdrW - 12
  local bh = 32
  local by = hdrY + (hdrH - bh) * 0.5

  local talW = 132
  rx = rx - talW
  drawRelicButton("nav_talents", rx, by, talW, bh, i18n.t("characterSelect.talents"):upper(), "astrolabe_star", C.astroGold, canTalent, "talents", function()
    if callbacks.onOpenTalents then callbacks.onOpenTalents() end
  end)

  rx = rx - 8
  local achW = 134
  rx = rx - achW
  drawRelicButton("nav_ach", rx, by, achW, bh, i18n.t("characterSelect.achievements"):upper(), "achievements_star", C.amethystLight, unseenAch > 0, "achievements", function()
    if callbacks.onOpenAchievements then callbacks.onOpenAchievements("JOURNEY") end
  end)

  rx = rx - 8
  local bestW = 122
  rx = rx - bestW
  drawRelicButton("nav_bestiary", rx, by, bestW, bh, i18n.t("characterSelect.bestiary"):upper(), "bestiary_book", C.cyan, unseenBest > 0, "bestiary", function()
    if callbacks.onOpenBestiary then callbacks.onOpenBestiary() end
  end)

  -- Souls Capsule: [✦ ALMAS 1.250]
  rx = rx - 12
  local soulsLbl = i18n.t("characterSelect.souls"):upper()
  local soulsVal = i18n.formatNumber(progression.getGold())
  local lf = theme.font("outfit", 9, 800)
  local vf = theme.font("cinzel", 12.5, 800)
  local soulsW = max(108, 30 + lf:getWidth(soulsLbl) + 7 + vf:getWidth(soulsVal) + 14)
  rx = rx - soulsW
  lg.setColor(8/255, 14/255, 28/255, 0.88)
  lg.rectangle("fill", rx, by, soulsW, bh, 16, 16)
  lg.setColor(255/255, 209/255, 102/255, 0.38)
  lg.setLineWidth(1.2)
  lg.rectangle("line", rx, by, soulsW, bh, 16, 16)
  vectorIcons.drawNavIcon("souls_star", rx + 16, by + bh * 0.5, 14, C.astroGold, 1)
  lg.setFont(lf)
  lg.setColor(140/255, 148/255, 168/255, 1)
  lg.print(soulsLbl, rx + 29, by + (bh - lf:getHeight()) * 0.5 + 1)
  lg.setFont(vf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(soulsVal, rx + 29 + lf:getWidth(soulsLbl) + 7, by + (bh - vf:getHeight()) * 0.5)

  -- Full Language Capsule: [🌐 PORTUGUÊS ▾]
  rx = rx - 10
  local langF = theme.font("cinzel", 9.8, 800)
  local langTxt = curLangName:upper()
  local langW = max(108, 28 + langF:getWidth(langTxt) + 22)
  rx = rx - langW
  local langHit = widgets.registerRect("lang_btn", rx, by, langW, bh, function()
    langDropdownOpen = not langDropdownOpen
  end)
  lg.setColor(8/255, 14/255, 28/255, langHit.hovered and 0.96 or 0.86)
  lg.rectangle("fill", rx, by, langW, bh, 16, 16)
  lg.setColor(255/255, 209/255, 102/255, (langHit.hovered or langDropdownOpen) and 0.72 or 0.32)
  lg.setLineWidth(1.2)
  lg.rectangle("line", rx, by, langW, bh, 16, 16)
  vectorIcons.drawNavIcon("globe", rx + 15, by + bh * 0.5, 14, C.astroGold, 0.95)
  lg.setFont(langF)
  lg.setColor(0.92, 0.94, 0.97, 1)
  lg.print(langTxt, rx + 28, by + (bh - langF:getHeight()) * 0.5)
  csw.drawTriangle(rx + langW - 13, by + bh * 0.5, 3.6, langDropdownOpen and "up" or "down", { 0.78, 0.84, 0.92 }, 0.9)
  lg.setLineWidth(1)

  return { x = rx, y = by + bh, w = langW }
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
  lg.print(i18n.t("characterSelect.archetypes"):upper(), x + 14, hdrY)

  local badgeTxt = i18n.t("characterSelect.awakened", { current = getUnlockedCount(), total = #HERO_ORDER }):upper()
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
    local archTag = i18n.t("heroes." .. hk .. ".title"):upper()
    lg.setFont(theme.font("outfit", 8.2, 800))
    if isSel or hit.hovered then
      lg.setColor(isUnl and ar or 1, isUnl and ag or 0.56, isUnl and ab or 0.56, 0.95)
    else
      lg.setColor(100/255, 116/255, 139/255, 0.95)
    end
    lg.print(archTag, tx, cy + 11)

    lg.setFont(theme.font("cinzel", 13.5, 800))
    if isSel then
      lg.setColor(1, 1, 1, 1)
    elseif isUnl then
      lg.setColor(241/255, 245/255, 249/255, 0.96)
    else
      lg.setColor(186/255, 194/255, 206/255, 0.85)
    end
    lg.print((def.name or hk):upper(), tx, cy + 23)

    if isUnl then
      lg.setFont(theme.font("outfit", 9.0, 600))
      lg.setColor(148/255, 163/255, 184/255, 0.95)
      lg.print(i18n.t("heroes." .. hk .. ".role"), tx, cy + 43)
      csw.drawDifficultyDiamonds(px + cw - 30, cy + 49, def.difficulty or 1, 3, accentCol, 9, 3.2)
    else
      vectorIcons.drawNavIcon("lock", tx + 5, cy + 49, 9.5, { 1, 118/255, 117/255 }, 0.95)
      lg.setFont(theme.font("outfit", 8.5, 800))
      lg.setColor(1, 118/255, 117/255, 0.96)
      lg.print(i18n.t("characterSelect.locked"):upper(), tx + 13, cy + 43)
    end
  end

  -- Footer: ▲ ▼ NAVEGAR
  local ftrY = y + h - 30
  lg.setColor(1, 1, 1, 0.06)
  lg.setLineWidth(1)
  lg.line(x + 14, ftrY, x + w - 14, ftrY)
  local navTxt = i18n.t("characterSelect.navigate"):gsub("[▲▼]", ""):gsub("^%s+", ""):upper()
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
-- DESKTOP ALA 2: ARCHETYPE BEACON (.char-archetype-beacon)
-- ============================================================================

local function drawArchetypeBeacon(centerX, centerW, by, heroKey, unlocked)
  local r, g, b = theme.hexToRgb(theme.HERO_COLORS[heroKey] or "#f1c40f", 1)
  local col = unlocked and { r, g, b } or { 1, 159/255, 159/255 }
  local bdCol = unlocked and { r, g, b, 0.85 } or { 1, 118/255, 117/255, 0.55 }
  local txt = i18n.t("heroes." .. heroKey .. ".title"):upper()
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
-- DESKTOP ALA 3: HOLOGRAPHIC DOSSIER (character-select.css:1088-2254)
-- ============================================================================

local function drawLoadoutCard(x, y, w, h, tag, chipTxt, chipIsCooldown, title, desc, iconKind, heroKey, accentRgb, showAoe)
  local C = theme.C
  lg.setColor(14/255, 22/255, 42/255, 0.76)
  lg.rectangle("fill", x, y, w, h, 8, 8)
  lg.setColor(0, 245/255, 212/255, 0.20)
  lg.setLineWidth(1.0)
  lg.rectangle("line", x, y, w, h, 8, 8)

  -- Square icon box (28x28)
  local ibx, iby, ibs = x + 10, y + 8, 28
  lg.setColor(0, 0, 0, 0.56)
  lg.rectangle("fill", ibx, iby, ibs, ibs, 6, 6)
  lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.9)
  lg.setLineWidth(1.2)
  lg.rectangle("line", ibx, iby, ibs, ibs, 6, 6)
  if iconKind == "weapon" then
    vectorIcons.drawHeroEmblem(heroKey, ibx + ibs * 0.5, iby + ibs * 0.5, 16, accentRgb, 1)
  elseif iconKind == "skill" then
    vectorIcons.drawNavIcon("pose_power", ibx + ibs * 0.5, iby + ibs * 0.5, 14, accentRgb, 1)
  else
    vectorIcons.drawNavIcon("pose_idle", ibx + ibs * 0.5, iby + ibs * 0.5, 14, accentRgb, 1)
  end

  local rightReserve = showAoe and 86 or 10
  local ix = ibx + ibs + 9
  local iw = w - (ix - x) - rightReserve

  -- Header line: tag + optional chip
  lg.setFont(theme.font("cinzel", 7.8, 800))
  lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.95)
  lg.print(tag:upper(), ix, y + 8)

  if chipTxt and chipTxt ~= "" then
    local cf = theme.font("outfit", 8.2, 800)
    local cw = cf:getWidth(chipTxt) + (chipIsCooldown and 22 or 12)
    local ch = 15
    local cx = ix + iw - cw
    local cy = y + 6
    lg.setColor(0, 0, 0, 0.52)
    lg.rectangle("fill", cx, cy, cw, ch, 4, 4)
    if chipIsCooldown then
      lg.setColor(0, 245/255, 212/255, 0.40)
      lg.rectangle("line", cx, cy, cw, ch, 4, 4)
      vectorIcons.drawNavIcon("stopwatch", cx + 8, cy + ch * 0.5, 9.5, C.cyan, 1)
      lg.setFont(cf)
      lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 1)
      lg.print(chipTxt, cx + 16, cy + (ch - cf:getHeight()) * 0.5)
    else
      lg.setColor(1, 1, 1, 0.14)
      lg.rectangle("line", cx, cy, cw, ch, 4, 4)
      lg.setFont(cf)
      lg.setColor(203/255, 213/255, 225/255, 0.98)
      lg.printf(chipTxt, cx, cy + (ch - cf:getHeight()) * 0.5, cw, "center")
    end
  end

  -- Title
  lg.setFont(theme.font("cinzel", 11.5, 800))
  lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 1)
  lg.print(title, ix, y + 20)

  -- Exclusive AOE micro-diagram box (.skill-aoe-cluster) on right side of skill card
  if showAoe then
    local aw, ah = 76, 40
    local ax, ay = x + w - aw - 7, y + 6
    lg.setColor(8/255, 12/255, 24/255, 0.88)
    lg.rectangle("fill", ax, ay, aw, ah, 7, 7)
    lg.setColor(1, 1, 1, 0.14)
    lg.rectangle("line", ax, ay, aw, ah, 7, 7)
    vectorIcons.drawSkillAoePattern(heroKey, ax + aw * 0.5, ay + 14.5, 22, accentRgb, 0.98)
    local aoeTag = i18n.t("heroes." .. heroKey .. ".aoe.tag"):upper()
    local af = theme.font("outfit", 6.6, 800)
    local maxTagW = aw - 6
    local rawW = af:getWidth(aoeTag)
    local sx = (rawW > maxTagW) and (maxTagW / rawW) or 1
    lg.setFont(af)
    lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.98)
    lg.print(aoeTag, ax + (aw - rawW * sx) * 0.5, ay + 27.5, 0, sx, 1)
  end

  -- Description (full width below icon row / AOE cluster)
  theme.drawWrappedText(desc, x + 10, y + (showAoe and 49 or 40), w - 20, theme.font("outfit", 9.3, 500), { 148/255, 163/255, 184/255, 1 }, "left", 2)
  lg.setLineWidth(1)
end

local function drawTelemetryPanel(x, y, w, heroKey, unlocked)
  local C = theme.C
  local h = 132
  lg.setColor(10/255, 16/255, 32/255, 0.76)
  lg.rectangle("fill", x, y, w, h, 10, 10)
  lg.setColor(1, 1, 1, 0.09)
  lg.setLineWidth(1.2)
  lg.rectangle("line", x, y, w, h, 10, 10)

  local padX = 12
  -- MATRIZ DE COMBATE header + resonance fade line
  local mtf = theme.font("cinzel", 9.0, 900)
  local mTitle = i18n.t("characterSelect.combatMatrix"):upper()
  lg.setFont(mtf)
  lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 1)
  lg.print(mTitle, x + padX, y + 9)
  local lx = x + padX + mtf:getWidth(mTitle) + 10
  if lx < x + w - padX then
    csw.drawFadeRule(lx, y + 14.5, (x + w - padX) - lx, C.cyan, "right_to_left", 0.35)
  end

  -- 2x2 laser stat bars
  local bars = HERO_BARS[heroKey] or HERO_BARS.KNIGHT
  local items = {
    { k = "dano", lbl = i18n.t("characterSelect.damage"):upper() },
    { k = "area", lbl = i18n.t("characterSelect.area"):upper() },
    { k = "vel",  lbl = i18n.t("characterSelect.speed"):upper() },
    { k = "res",  lbl = i18n.t("characterSelect.resilience"):upper() },
  }
  local colW = (w - padX * 2 - 14) * 0.5
  local lf = theme.font("outfit", 8.5, 900)
  local vf = theme.font("outfit", 8.8, 800)
  for idx, it in ipairs(items) do
    local ci = (idx - 1) % 2
    local ri = floor((idx - 1) / 2)
    local bx = x + padX + ci * (colW + 14)
    local by = y + 29 + ri * 19
    local sc = STAT_COLORS[it.k]
    lg.setFont(lf)
    lg.setColor(sc.label[1], sc.label[2], sc.label[3], 1)
    lg.print(it.lbl, bx, by + 1)

    local trX = bx + 35
    local trW = colW - 60
    csw.drawLaserBar(trX, by + 2, trW, 8, bars[it.k] / 5, sc.from, sc.to)

    lg.setFont(vf)
    lg.setColor(241/255, 245/255, 249/255, 0.96)
    lg.printf(bars[it.k] .. "/5", bx + colW - 22, by + 0.5, 22, "right")
  end

  -- Divider
  local rTop = y + 71
  lg.setColor(1, 1, 1, 0.08)
  lg.setLineWidth(1)
  lg.line(x + padX, rTop, x + w - padX, rTop)

  -- REGISTRO DE BATALHA header + runs pill
  local rec = progression.getHeroRecord(heroKey)
  local runsN = rec and (rec.runsPlayed or 0) or 0
  local bestS = rec and (rec.bestSeconds or 0) or 0
  local maxK = rec and (rec.maxKills or 0) or 0
  local stKey = unlocked and (progression.getHeroStatusKey(heroKey) or "awake") or "locked"
  local stTxt = i18n.t("progression.heroStatus." .. stKey):upper()
  local runsStr = (runsN == 0) and i18n.t("characterSelect.runs.zero") or i18n.t("characterSelect.runs.other", { count = runsN })

  lg.setFont(theme.font("cinzel", 8.2, 900))
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(i18n.t("characterSelect.battleRecord"):upper(), x + padX, rTop + 7)

  local rf = theme.font("cinzel", 7.2, 800)
  local rw = rf:getWidth(runsStr) + 12
  lg.setColor(1, 1, 1, 0.06)
  lg.rectangle("fill", x + w - padX - rw, rTop + 6, rw, 14, 4, 4)
  lg.setFont(rf)
  lg.setColor(148/255, 163/255, 184/255, 0.95)
  lg.printf(runsStr:upper(), x + w - padX - rw, rTop + 8, rw, "center")

  -- 3 Equal sub-cards
  local gap = 6
  local cw = (w - padX * 2 - gap * 2) / 3
  local cy = rTop + 25
  local ch = 30
  local stCol = STATUS_COLORS[stKey] or C.cyan
  local cols = {
    { lbl = i18n.t("characterSelect.bestTime"):upper(), val = theme.formatClock(bestS), vCol = (bestS > 0) and C.astroGold or { 0.94, 0.96, 0.98 } },
    { lbl = i18n.t("characterSelect.maxKills"):upper(), val = i18n.formatNumber(maxK), vCol = (maxK > 0) and C.crimsonBright or { 0.94, 0.96, 0.98 } },
    { lbl = i18n.t("characterSelect.status"):upper(),   val = stTxt, vCol = stCol },
  }
  for i, it in ipairs(cols) do
    local sx = x + padX + (i - 1) * (cw + gap)
    lg.setColor(6/255, 10/255, 20/255, 0.68)
    lg.rectangle("fill", sx, cy, cw, ch, 6, 6)
    lg.setColor(1, 1, 1, 0.08)
    lg.rectangle("line", sx, cy, cw, ch, 6, 6)
    lg.setFont(theme.font("outfit", 7.0, 800))
    lg.setColor(100/255, 116/255, 139/255, 1)
    lg.printf(it.lbl, sx + 2, cy + 4, cw - 4, "center")
    lg.setFont(theme.font("cinzel", 10.0, 900))
    lg.setColor(it.vCol[1], it.vCol[2], it.vCol[3], 1)
    lg.printf(it.val, sx + 2, cy + 14.5, cw - 4, "center")
  end
  return h
end

local function drawSealOrLoreBox(x, y, w, heroKey, unlocked, accentRgb, maxLines)
  if not unlocked then
    local achId, prog, achTitle, achDesc = getAchievementInfo(heroKey)
    local h = 84
    widgets.registerRect("dossier_seal_banner", x, y, w, h, function()
      lockedModalHeroKey = heroKey
    end)
    vg.push(); vg.setIdentity()
    local g = vg.linearGradient(x, y, x + w, y + h, {
      { 0.0, { 42/255, 14/255, 26/255, 0.94 } },
      { 1.0, { 20/255, 8/255, 16/255, 0.96 } }
    })
    vg.setFillGradient(g)
    vg.roundRect("fill", x, y, w, h, 10)
    vg.setFillGradient(nil)
    vg.pop()
    lg.setColor(1, 118/255, 117/255, 0.48)
    lg.setLineWidth(1.2)
    lg.rectangle("line", x, y, w, h, 10, 10)
    vectorIcons.drawNavIcon("lock", x + 16, y + 17, 13, { 1, 118/255, 117/255 }, 1)
    lg.setFont(theme.font("cinzel", 7.2, 800))
    lg.setColor(1, 118/255, 117/255, 1)
    lg.print(i18n.t("characterSelect.unlockRequirement"):upper(), x + 28, y + 8)
    lg.setFont(theme.font("cinzel", 11, 800))
    lg.setColor(theme.C.astroGold[1], theme.C.astroGold[2], theme.C.astroGold[3], 1)
    lg.print(achTitle:upper(), x + 28, y + 18)

    local ratioTxt = i18n.formatNumber(prog.current) .. "/" .. i18n.formatNumber(prog.target)
    local rf = theme.font("cinzel", 7.8, 900)
    local rw = rf:getWidth(ratioTxt) + 14
    lg.setColor(1, 118/255, 117/255, 0.16)
    lg.rectangle("fill", x + w - rw - 10, y + 10, rw, 16, 8, 8)
    lg.setColor(1, 118/255, 117/255, 0.45)
    lg.rectangle("line", x + w - rw - 10, y + 10, rw, 16, 8, 8)
    lg.setFont(rf)
    lg.setColor(theme.C.astroGold[1], theme.C.astroGold[2], theme.C.astroGold[3], 1)
    lg.printf(ratioTxt, x + w - rw - 10, y + 13, rw, "center")

    theme.drawWrappedText(achDesc, x + 12, y + 36, w - 24, theme.font("outfit", 9.3, 500), { 226/255, 232/255, 240/255, 1 }, "left", 2)
    -- Progress track
    lg.setColor(4/255, 6/255, 10/255, 0.9)
    lg.rectangle("fill", x + 12, y + h - 13, w - 24, 5, 3, 3)
    if prog.ratio > 0.005 then
      csw.drawLaserBar(x + 12, y + h - 13, w - 24, 5, prog.ratio, { 1, 118/255, 117/255 }, theme.C.astroGold)
    end
    lg.setLineWidth(1)
    return h
  end

  local loreTxt = "“" .. i18n.t("heroes." .. heroKey .. ".lore") .. "”"
  local h = (maxLines and maxLines > 3) and 82 or 52
  lg.setColor(0, 0, 0, 0.36)
  lg.rectangle("fill", x, y, w, h, 7, 7)
  lg.setColor(accentRgb[1], accentRgb[2], accentRgb[3], 0.92)
  lg.rectangle("fill", x, y, 2.5, h, 1, 1)
  theme.drawWrappedText(loreTxt, x + 12, y + 8, w - 22, theme.font("italic", 10.0, 400), { 148/255, 163/255, 184/255, 1 }, "left", maxLines or 3)
  return h
end

local function drawDossierWing(x, y, w, h, heroKey, showCTA)
  local C = theme.C
  local cDef = heroIndex.getCharacter(heroKey)
  local unlocked = progression.isHeroUnlocked(heroKey)
  local accentRgb = getHeroColor(heroKey, unlocked)
  local hr, hg, hb = accentRgb[1], accentRgb[2], accentRgb[3]
  local pad = 14

  theme.drawRoundedPanel(x, y, w, h, 14, nil, { 0, 245/255, 212/255, 0.22 }, 1.2, OPT_PANEL)
  -- Top glowing hero-colored accent strip (.char-dossier-wing::before)
  csw.drawFadeRule(x + 22, y + 1.5, w - 44, accentRgb, "center", 0.95)
  csw.drawFadeRule(x + 22, y + 2.5, w - 44, accentRgb, "center", 0.55)

  local curY = y + 11
  local innerW = w - pad * 2
  local ix = x + pad

  -- 1. Identity Monolith
  lg.setFont(theme.font("cinzel", 9.0, 900))
  lg.setColor(hr, hg, hb, 0.98)
  lg.print(i18n.t("heroes." .. heroKey .. ".title"):upper(), ix, curY)

  local diff = cDef.difficulty or 1
  local diffKey = (diff == 1) and "beginner" or ((diff == 2) and "balanced" or "advanced")
  local diffLbl = i18n.t("characterSelect.difficulty." .. diffKey)
  local df = theme.font("outfit", 8.8, 800)
  lg.setFont(df)
  lg.setColor(100/255, 116/255, 139/255, 1)
  local dRight = x + w - pad - 30
  lg.print(diffLbl, dRight - df:getWidth(diffLbl) - 4, curY)
  csw.drawDifficultyDiamonds(dRight + 4, curY + 5.5, diff, 3, accentRgb, 10, 3.6)

  curY = curY + 13
  local nf = theme.font("deco", 22, 900)
  lg.setFont(nf)
  lg.setColor(hr, hg, hb, 0.28)
  lg.print((cDef.name or heroKey):upper(), ix - 1, curY)
  lg.print((cDef.name or heroKey):upper(), ix + 1, curY)
  lg.setColor(1, 1, 1, 1)
  lg.print((cDef.name or heroKey):upper(), ix, curY)
  curY = curY + 29

  lg.setColor(0, 245/255, 212/255, 0.16)
  lg.line(ix, curY, ix + innerW, curY)
  curY = curY + 9

  -- 2. Combat Triad (3 stacked cards)
  local wType = i18n.t("heroes." .. heroKey .. ".weapon.type")
  local cdStr = csw.formatCooldown(cDef.stats and cDef.stats.skillCooldownMax)
  local cardH = 72
  local skillCardH = 82
  local gap = 7

  drawLoadoutCard(ix, curY, innerW, cardH,
    i18n.t("characterSelect.startingWeapon"), wType, false,
    i18n.t("heroes." .. heroKey .. ".weapon.name"),
    i18n.t("heroes." .. heroKey .. ".weapon.description"),
    "weapon", heroKey, accentRgb, false)
  curY = curY + cardH + gap

  drawLoadoutCard(ix, curY, innerW, skillCardH,
    i18n.t("characterSelect.ancestralPower"), cdStr, true,
    i18n.t("heroes." .. heroKey .. ".skill.name"),
    i18n.t("heroes." .. heroKey .. ".skill.description"),
    "skill", heroKey, accentRgb, true)
  curY = curY + skillCardH + gap

  drawLoadoutCard(ix, curY, innerW, cardH,
    i18n.t("characterSelect.passiveBlessing"), nil, false,
    i18n.t("heroes." .. heroKey .. ".passive.name"),
    i18n.t("heroes." .. heroKey .. ".passive.description"),
    "passive", heroKey, accentRgb, false)
  curY = curY + cardH + 10

  -- 3. Unified Telemetry Cluster (MATRIZ DE COMBATE + REGISTRO DE BATALHA)
  local th = drawTelemetryPanel(ix, curY, innerW, heroKey, unlocked)
  curY = curY + th + 10

  -- 4. Lore quote or Primordial Seal Banner
  drawSealOrLoreBox(ix, curY, innerW, heroKey, unlocked, accentRgb, 3)

  -- 5. Catalytic Ignition CTA (.btn-ignition-catalyst)
  if showCTA ~= false then
    local ctaH = 44
    local ctaY = y + h - ctaH - 12
    local ctaLabel = unlocked and i18n.t("characterSelect.start"):upper() or i18n.t("characterSelect.sealActive"):upper()
    local hotkey = unlocked and i18n.t("controls.space"):upper() or i18n.t("characterSelect.requirements"):upper()
    csw.drawCatalystCTA("start_run_btn", ix, ctaY, innerW, ctaH, ctaLabel, accentRgb, function()
      M.triggerStartAction()
    end, { locked = not unlocked, fontSize = 11.5, hotkey = hotkey, clock = clock })
  end
end

-- ============================================================================
-- LOCKED HERO MODAL: SELO PRIMORDIAL (orig_v1_altar_locked_modal_1280x720.png)
-- ============================================================================

local function drawLockedModal(viewW, viewH, heroKey, interactive)
  local C = theme.C
  if interactive ~= false then
    widgets.registerBlocker("char_locked_blocker", 0, 0, viewW, viewH, function()
      lockedModalHeroKey = nil
    end)
  end
  lg.setColor(3/255, 5/255, 9/255, 0.94)
  lg.rectangle("fill", 0, 0, viewW, viewH)

  local mw = min(viewW - 28, 430)
  local mh = 352
  local mx = floor((viewW - mw) * 0.5 + 0.5)
  local my = floor((viewH - mh) * 0.5 + 0.5)
  local hr, hg, hb = theme.hexToRgb(theme.HERO_COLORS[heroKey] or "#ff7675", 1)
  local achId, prog, achTitle, achDesc = getAchievementInfo(heroKey)
  local pct = floor(prog.ratio * 100 + 0.5)

  -- Outer crimson aura
  lg.setColor(1, 118/255, 117/255, 0.12)
  lg.rectangle("fill", mx - 12, my - 12, mw + 24, mh + 24, 24, 24)
  lg.setColor(1, 118/255, 117/255, 0.18)
  lg.rectangle("fill", mx - 5, my - 5, mw + 10, mh + 10, 20, 20)

  -- Monolithic gradient card
  vg.push(); vg.setIdentity()
  local cardGrad = vg.linearGradient(mx, my, mx + mw * 0.25, my + mh, {
    { 0.0, { 28/255, 13/255, 20/255, 0.98 } },
    { 0.55, { 15/255, 17/255, 26/255, 0.99 } },
    { 1.0, { 9/255, 10/255, 16/255, 1.0 } }
  })
  vg.setFillGradient(cardGrad)
  vg.roundRect("fill", mx, my, mw, mh, 18)
  vg.setFillGradient(nil)
  vg.pop()

  -- Top shimmer strip (#ff7675 -> #ffd166 -> transparent)
  csw.drawFadeRule(mx + 30, my + 1.5, (mw - 60) * 0.5, { 1, 118/255, 117/255 }, "left_to_right", 0.9)
  csw.drawFadeRule(mx + 30 + (mw - 60) * 0.5, my + 1.5, (mw - 60) * 0.5, C.astroGold, "right_to_left", 0.9)

  lg.setColor(1, 118/255, 117/255, 0.58)
  lg.setLineWidth(1.5)
  lg.rectangle("line", mx, my, mw, mh, 18, 18)
  lg.setLineWidth(1)

  -- Circular close (X) button
  local cbx, cby, cbr = mx + mw - 44, my + 14, 16
  local cHit = { hovered = false }
  if interactive ~= false then
    cHit = widgets.registerRect("locked_close_x", cbx, cby, cbr * 2, cbr * 2, function()
      lockedModalHeroKey = nil
    end)
  end
  lg.setColor(1, 118/255, 117/255, cHit.hovered and 0.28 or 0.12)
  lg.circle("fill", cbx + cbr, cby + cbr, cbr)
  lg.setColor(1, 118/255, 117/255, cHit.hovered and 0.95 or 0.38)
  lg.setLineWidth(1.1)
  lg.circle("line", cbx + cbr, cby + cbr, cbr)
  vectorIcons.drawNavIcon("close", cbx + cbr, cby + cbr, 13, cHit.hovered and { 1, 1, 1 } or { 1, 159/255, 159/255 }, 1)

  -- Eyebrow row
  local eyeTxt = i18n.t("characterSelect.sealHeading"):upper()
  local ef = theme.font("cinzel", 8.2, 800)
  local etw = ef:getWidth(eyeTxt)
  local ey = my + 24
  local eStart = mx + (mw - etw) * 0.5
  csw.drawFadeRule(mx + 20, ey + 5, max(12, eStart - mx - 38), { 1, 118/255, 117/255 }, "left_to_right", 0.55)
  csw.drawStar4(eStart - 10, ey + 5, 3.2, { 1, 118/255, 117/255 }, 0.95)
  lg.setFont(ef)
  lg.setColor(1, 118/255, 117/255, 1)
  lg.print(eyeTxt, eStart, ey)
  csw.drawStar4(eStart + etw + 10, ey + 5, 3.2, { 1, 118/255, 117/255 }, 0.95)
  csw.drawFadeRule(eStart + etw + 18, ey + 5, max(12, (mx + mw - 50) - (eStart + etw + 18)), { 1, 118/255, 117/255 }, "right_to_left", 0.55)

  -- Hero identity row
  local idY = my + 48
  csw.drawCrestMedallion(mx + 50, idY + 30, 28, heroKey, { hr, hg, hb }, false, true, true)

  local cDef = heroIndex.getCharacter(heroKey)
  local tx = mx + 92
  lg.setFont(theme.font("cinzel", 9.5, 800))
  lg.setColor(hr, hg, hb, 1)
  lg.print(i18n.t("heroes." .. heroKey .. ".title"):upper(), tx, idY + 2)
  lg.setFont(theme.font("deco", 22, 900))
  lg.setColor(1, 1, 1, 1)
  lg.print((cDef.name or heroKey):upper(), tx, idY + 15)

  -- Status pill: [● SELO PRIMORDIAL ATIVO [0/1]]
  local spTxt = i18n.t("characterSelect.sealActive"):upper()
  local ratioTxt = i18n.formatNumber(prog.current) .. "/" .. i18n.formatNumber(prog.target)
  local spf = theme.font("cinzel", 8.0, 800)
  local rpf = theme.font("cinzel", 8.5, 900)
  local rChipW = rpf:getWidth(ratioTxt) + 10
  local pillW = 22 + spf:getWidth(spTxt) + 8 + rChipW + 8
  local pillY = idY + 46
  lg.setColor(1, 118/255, 117/255, 0.15)
  lg.rectangle("fill", tx, pillY, pillW, 20, 10, 10)
  lg.setColor(1, 118/255, 117/255, 0.48)
  lg.rectangle("line", tx, pillY, pillW, 20, 10, 10)
  local dotA = 0.5 + 0.5 * sin(clock * 3.5)
  lg.setColor(1, 118/255, 117/255, dotA)
  lg.circle("fill", tx + 11, pillY + 10, 3.2)
  lg.setFont(spf)
  lg.setColor(1, 159/255, 159/255, 1)
  lg.print(spTxt, tx + 20, pillY + 5)
  local rcx = tx + pillW - rChipW - 4
  lg.setColor(0, 0, 0, 0.48)
  lg.rectangle("fill", rcx, pillY + 3, rChipW, 14, 4, 4)
  lg.setColor(255/255, 209/255, 102/255, 0.38)
  lg.rectangle("line", rcx, pillY + 3, rChipW, 14, 4, 4)
  lg.setFont(rpf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.printf(ratioTxt, rcx, pillY + 5, rChipW, "center")

  -- Divider
  local divY = idY + 78
  lg.setColor(1, 118/255, 117/255, 0.22)
  lg.line(mx + 20, divY, mx + mw - 20, divY)

  -- Objective section card
  local obX, obY, obW, obH = mx + 20, divY + 12, mw - 40, 142
  vg.push(); vg.setIdentity()
  local og = vg.linearGradient(obX, obY, obX + obW, obY + obH, {
    { 0.0, { 42/255, 14/255, 24/255, 0.72 } },
    { 1.0, { 20/255, 9/255, 16/255, 0.88 } }
  })
  vg.setFillGradient(og)
  vg.roundRect("fill", obX, obY, obW, obH, 12)
  vg.setFillGradient(nil)
  vg.pop()
  lg.setColor(1, 118/255, 117/255, 0.42)
  lg.setLineWidth(1.2)
  lg.rectangle("line", obX, obY, obW, obH, 12, 12)

  csw.drawStar4(obX + 20, obY + 20, 5.5, C.astroGold, 1)
  lg.setFont(theme.font("cinzel", 11.5, 800))
  lg.setColor(241/255, 245/255, 249/255, 1)
  lg.print(achTitle:upper(), obX + 32, obY + 13)

  -- HERÓICO pill
  local tierTxt = i18n.t("characterSelect.heroic"):upper()
  local tf = theme.font("outfit", 8.5, 900)
  local tw = tf:getWidth(tierTxt) + 16
  lg.setColor(255/255, 209/255, 102/255, 0.16)
  lg.rectangle("fill", obX + obW - tw - 12, obY + 11, tw, 18, 4, 4)
  lg.setColor(255/255, 209/255, 102/255, 0.42)
  lg.rectangle("line", obX + obW - tw - 12, obY + 11, tw, 18, 4, 4)
  lg.setFont(tf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.printf(tierTxt, obX + obW - tw - 12, obY + 14.5, tw, "center")

  -- Description
  theme.drawWrappedText(achDesc, obX + 14, obY + 38, obW - 28, theme.font("outfit", 11.2, 500), { 248/255, 250/255, 252/255, 1 }, "left", 3)

  -- SINTONIA CÓSMICA sub-card
  local prX, prY, prW, prH = obX + 12, obY + obH - 56, obW - 24, 44
  lg.setColor(6/255, 8/255, 14/255, 0.68)
  lg.rectangle("fill", prX, prY, prW, prH, 9, 9)
  lg.setColor(1, 118/255, 117/255, 0.24)
  lg.rectangle("line", prX, prY, prW, prH, 9, 9)

  csw.drawStar4(prX + 14, prY + 14, 3.6, { 1, 118/255, 117/255 }, 0.95)
  lg.setFont(theme.font("cinzel", 8.8, 800))
  lg.setColor(1, 159/255, 159/255, 1)
  lg.print(i18n.t("characterSelect.attunement"):upper(), prX + 23, prY + 9)

  local curTgt = i18n.formatNumber(prog.current) .. " / " .. i18n.formatNumber(prog.target)
  local pctStr = pct .. "%"
  local vf = theme.font("cinzel", 9.0, 800)
  local pf = theme.font("outfit", 8.2, 900)
  local pctW = pf:getWidth(pctStr) + 10
  local boxW = vf:getWidth(curTgt) + 10 + pctW + 10
  local boxX = prX + prW - boxW - 10
  lg.setColor(255/255, 209/255, 102/255, 0.10)
  lg.rectangle("fill", boxX, prY + 5, boxW, 18, 5, 5)
  lg.setColor(255/255, 209/255, 102/255, 0.34)
  lg.rectangle("line", boxX, prY + 5, boxW, 18, 5, 5)
  lg.setFont(vf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(curTgt, boxX + 6, prY + 9)
  local pxChip = boxX + boxW - pctW - 3
  lg.setColor(1, 118/255, 117/255, 0.22)
  lg.rectangle("fill", pxChip, prY + 7, pctW, 14, 4, 4)
  lg.setColor(1, 118/255, 117/255, 0.36)
  lg.rectangle("line", pxChip, prY + 7, pctW, 14, 4, 4)
  lg.setFont(pf)
  lg.setColor(1, 159/255, 159/255, 1)
  lg.printf(pctStr, pxChip, prY + 9, pctW, "center")

  csw.drawLaserBar(prX + 10, prY + 29, prW - 20, 7, prog.ratio, { 1, 118/255, 117/255 }, C.astroGold)

  -- Footer action buttons
  local fY = obY + obH + 14
  local fH = 42
  local codexW = floor((mw - 50) * 0.44)
  local okW = (mw - 50) - codexW
  local codexX = mx + 20
  local okX = codexX + codexW + 10

  local cdHit = { hovered = false }
  if interactive ~= false then
    cdHit = widgets.registerRect("locked_codex", codexX, fY, codexW, fH, function()
      lockedModalHeroKey = nil
      if callbacks.onOpenAchievements then callbacks.onOpenAchievements("hero") end
    end)
  end
  lg.setColor(cdHit.hovered and 45/255 or 30/255, cdHit.hovered and 34/255 or 24/255, cdHit.hovered and 70/255 or 45/255, 0.94)
  lg.rectangle("fill", codexX, fY, codexW, fH, 10, 10)
  lg.setColor(162/255, 155/255, 254/255, cdHit.hovered and 1 or 0.48)
  lg.setLineWidth(1.2)
  lg.rectangle("line", codexX, fY, codexW, fH, 10, 10)
  local cdf = theme.font("cinzel", 9.8, 800)
  local cdLbl = i18n.t("characterSelect.viewCodex"):upper()
  local cdTw = 18 + cdf:getWidth(cdLbl)
  local cdSx = codexX + (codexW - cdTw) * 0.5
  vectorIcons.drawNavIcon("achievements_star", cdSx + 6, fY + fH * 0.5, 12.5, { 220/255, 221/255, 225/255 }, 1)
  lg.setFont(cdf)
  lg.setColor(cdHit.hovered and 1 or 220/255, cdHit.hovered and 1 or 221/255, cdHit.hovered and 1 or 225/255, 1)
  lg.print(cdLbl, cdSx + 18, fY + (fH - cdf:getHeight()) * 0.5)

  local okHit = { hovered = false }
  if interactive ~= false then
    okHit = widgets.registerRect("locked_close", okX, fY, okW, fH, function()
      lockedModalHeroKey = nil
    end)
  end
  vg.push(); vg.setIdentity()
  local okG = vg.linearGradient(okX, fY, okX + okW, fY + fH, {
    { 0.0, { 80/255, 18/255, 30/255, 0.96 } },
    { 0.5, { 150/255, 25/255, 45/255, 0.96 } },
    { 1.0, { 70/255, 14/255, 25/255, 0.96 } }
  })
  vg.setFillGradient(okG)
  vg.roundRect("fill", okX, fY, okW, fH, 10)
  vg.setFillGradient(nil)
  vg.pop()
  csw.drawShimmerSweep(okX, fY, okW, fH, 10, clock, 3.2, { 1, 1, 1 }, 0.25)
  lg.setColor(1, 118/255, 117/255, okHit.hovered and 1 or 0.72)
  lg.setLineWidth(1.5)
  lg.rectangle("line", okX, fY, okW, fH, 10, 10)

  local okf = theme.font("cinzel", 10.2, 800)
  local okLbl = i18n.t("characterSelect.understood"):upper()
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
  lg.rectangle("fill", hkx, fY + 12, hkW, 18, 4, 4)
  lg.setColor(1, 118/255, 117/255, 0.45)
  lg.rectangle("line", hkx, fY + 12, hkW, 18, 4, 4)
  lg.setFont(hkf)
  lg.setColor(1, 184/255, 184/255, 1)
  lg.printf(hkTxt, hkx, fY + 15.5, hkW, "center")
  lg.setLineWidth(1)
end

-- ============================================================================
-- MOBILE PORTRAIT (390x844, portrait.css:127-1050)
-- ============================================================================

local function drawMobileLayout(viewW, viewH)
  local C = theme.C
  local safe = theme.getSafeInsets()
  local unlocked = progression.isHeroUnlocked(selectedHeroKey)
  local accentRgb = getHeroColor(selectedHeroKey, unlocked)
  local hr, hg, hb = accentRgb[1], accentRgb[2], accentRgb[3]
  local cDef = heroIndex.getCharacter(selectedHeroKey)

  local topPad = max(10, safe.top + 4)
  local topH = 44
  local sheetH = (mobileSheetState == "half") and min(442, floor(viewH * 0.525)) or (172 + floor(safe.bottom * 0.4))
  local stageH = viewH - sheetH + 22
  stageRect.x, stageRect.y, stageRect.w, stageRect.h = 0, 0, viewW, stageH

  -- 1. Full-bleed cosmic 3D stage behind top bar & bottom sheet
  characterPreview.draw(0, 0, viewW, stageH, { isMobile = true, locked = not unlocked, isHeroLocked = isHeroLockedFn })

  -- 2. Translucent Mobile Glass Top Bar
  lg.setColor(6/255, 11/255, 24/255, 0.80)
  lg.rectangle("fill", 0, 0, viewW, topPad + topH)
  lg.setColor(0, 245/255, 212/255, 0.20)
  lg.setLineWidth(1.2)
  lg.line(0, topPad + topH, viewW, topPad + topH)
  csw.drawFadeRule(0, topPad + topH, 120, accentRgb, "right_to_left", 0.9)

  local unseenBest = progression.getUnseenBestiaryCount()
  local unseenAch = progression.getUnseenAchievementsCount()
  local canTalent = progression.canAffordAnyMetaUpgrade()
  local langs = i18n.getLanguages()
  local curLang = i18n.getLanguage()
  local curLangShort = "PT"
  for _, l in ipairs(langs) do if l.code == curLang then curLangShort = l.short; break end end

  local by = topPad + 6
  local bh = 30
  local ux = 8
  drawRelicButton("m_nav_bestiary", ux, by, 32, bh, "", "bestiary_book", C.cyan, unseenBest > 0, "bestiary", function()
    if callbacks.onOpenBestiary then callbacks.onOpenBestiary() end
  end)
  ux = ux + 36
  drawRelicButton("m_nav_ach", ux, by, 32, bh, "", "achievements_star", C.amethystLight, unseenAch > 0, "achievements", function()
    if callbacks.onOpenAchievements then callbacks.onOpenAchievements("JOURNEY") end
  end)
  ux = ux + 36
  local talLbl = i18n.t("characterSelect.talents"):upper()
  local mtf = theme.font("cinzel", 8.8, 800)
  local mTalW = min(124, max(108, mtf:getWidth(talLbl) + 38))
  widgets.registerRect("m_nav_talents", ux, by, mTalW, bh, function()
    if callbacks.onOpenTalents then callbacks.onOpenTalents() end
  end)
  lg.setColor(34/255, 25/255, 10/255, 0.90)
  lg.rectangle("fill", ux, by, mTalW, bh, 9, 9)
  lg.setColor(255/255, 209/255, 102/255, 0.58)
  lg.setLineWidth(1.2)
  lg.rectangle("line", ux, by, mTalW, bh, 9, 9)
  local mtw = 13 + 6 + mtf:getWidth(talLbl)
  local msx = ux + (mTalW - mtw) * 0.5
  vectorIcons.drawNavIcon("astrolabe_star", msx + 6.5, by + bh * 0.5, 13, C.astroGold, 1)
  lg.setFont(mtf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(talLbl, msx + 19, by + (bh - mtf:getHeight()) * 0.5)
  if canTalent then
    csw.drawRelicPip(ux + mTalW - 2, by + 2, C.astroGold, "talents", clock, true)
  end

  -- Right: [🌐 PT ▾] [✦ 2.400]
  local soulsStr = i18n.formatNumber(progression.getGold())
  local sf = theme.font("cinzel", 11, 800)
  local sPillW = max(66, sf:getWidth(soulsStr) + 30)
  local sPillX = viewW - 8 - sPillW
  lg.setColor(8/255, 14/255, 28/255, 0.90)
  lg.rectangle("fill", sPillX, by, sPillW, bh, 15, 15)
  lg.setColor(255/255, 209/255, 102/255, 0.42)
  lg.rectangle("line", sPillX, by, sPillW, bh, 15, 15)
  vectorIcons.drawNavIcon("souls_star", sPillX + 13, by + bh * 0.5, 12, C.astroGold, 1)
  lg.setFont(sf)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(soulsStr, sPillX + 24, by + (bh - sf:getHeight()) * 0.5)

  local langW = 54
  local langX = sPillX - 6 - langW
  widgets.registerRect("m_lang_btn", langX, by, langW, bh, function()
    langDropdownOpen = not langDropdownOpen
  end)
  lg.setColor(8/255, 14/255, 28/255, 0.88)
  lg.rectangle("fill", langX, by, langW, bh, 15, 15)
  lg.setColor(255/255, 209/255, 102/255, 0.34)
  lg.rectangle("line", langX, by, langW, bh, 15, 15)
  vectorIcons.drawNavIcon("globe", langX + 13, by + bh * 0.5, 12, C.astroGold, 0.95)
  lg.setFont(theme.font("cinzel", 9.0, 800))
  lg.setColor(0.94, 0.96, 0.98, 1)
  lg.print(curLangShort, langX + 23, by + (bh - 10) * 0.5)
  csw.drawTriangle(langX + langW - 9, by + bh * 0.5, 2.8, "down", { 0.8, 0.86, 0.92 }, 0.9)

  -- 3. Floating Stage Chevrons
  local chevY = topPad + topH + (viewH - sheetH - (topPad + topH)) * ((mobileSheetState == "peek") and 0.45 or 0.82)
  widgets.drawButton("m_prev", 10, chevY - 18, 36, 36, "", "ghost", function() M.stepHero(-1) end, { shape = "circle", vectorIcon = "chevron_left", iconSize = 17 })
  widgets.drawButton("m_next", viewW - 46, chevY - 18, 36, 36, "", "ghost", function() M.stepHero(1) end, { shape = "circle", vectorIcon = "chevron_right", iconSize = 17 })

  -- 4. Right Column: 4 Circular Pose Buttons (Active = solid hero fill + dark icon!)
  local pColX = viewW - 46
  local poseBtns = {
    { id = "mp_flip", icon = "pose_rotate", act = function() facing = characterPreview.flipFacing() end, active = false },
    { id = "mp_idle", icon = "pose_idle",   act = function() M.setPoseMode("idle") end, active = (poseMode == "idle") },
    { id = "mp_atk",  icon = "pose_attack", act = function() M.setPoseMode("combat") end, active = (poseMode == "combat") },
    { id = "mp_skl",  icon = "pose_power",  act = function() M.setPoseMode("skill") end, active = (poseMode == "skill") },
  }
  for idx, pb in ipairs(poseBtns) do
    local pby = topPad + topH + 10 + (idx - 1) * 44
    widgets.registerRect(pb.id, pColX, pby, 36, 36, pb.act)
    if pb.active then
      lg.setColor(hr, hg, hb, 0.28)
      lg.circle("fill", pColX + 18, pby + 18, 22)
      lg.setColor(hr, hg, hb, 1)
      lg.circle("fill", pColX + 18, pby + 18, 18)
      lg.setColor(1, 1, 1, 0.95)
      lg.setLineWidth(1.4)
      lg.circle("line", pColX + 18, pby + 18, 18)
      vectorIcons.drawNavIcon(pb.icon, pColX + 18, pby + 18, 16, { 4/255, 9/255, 20/255 }, 1)
    else
      lg.setColor(10/255, 16/255, 32/255, 0.84)
      lg.circle("fill", pColX + 18, pby + 18, 18)
      lg.setColor(1, 1, 1, 0.20)
      lg.setLineWidth(1.2)
      lg.circle("line", pColX + 18, pby + 18, 18)
      vectorIcons.drawNavIcon(pb.icon, pColX + 18, pby + 18, 16, { 226/255, 232/255, 240/255 }, 0.96)
    end
  end

  -- 5. Floating Scrollable Hero Carousel (visible ONLY in peek mode)
  local sy = viewH - sheetH
  if mobileSheetState == "peek" then
    local carY = sy - 54
    local pillW, pillH, pillGap = 116, 44, 8
    local totalW = #HERO_ORDER * pillW + (#HERO_ORDER - 1) * pillGap
    local maxScroll = max(0, totalW - (viewW - 20))
    carouselScrollX = max(0, min(maxScroll, carouselScrollX))
    carouselRect.x, carouselRect.y, carouselRect.w, carouselRect.h = 0, carY, viewW, pillH

    lg.push("all")
    lg.intersectScissor(8, floor(carY - 4), viewW - 16, pillH + 8)
    for i, hk in ipairs(HERO_ORDER) do
      local px = 10 + (i - 1) * (pillW + pillGap) - carouselScrollX
      local isSel = (hk == selectedHeroKey)
      local isUnl = progression.isHeroUnlocked(hk)
      local ar, ag, ab = theme.hexToRgb(theme.HERO_COLORS[hk] or "#f1c40f", 1)
      local def = heroIndex.getCharacter(hk)
      widgets.registerRect("m_pill_" .. hk, px, carY, pillW, pillH, function()
        M.setSelectedHeroKey(hk)
      end)
      lg.setColor(isSel and 14/255 or 10/255, isSel and 24/255 or 16/255, isSel and 46/255 or 32/255, isSel and 0.95 or 0.84)
      lg.rectangle("fill", px, carY, pillW, pillH, 22, 22)
      lg.setColor(isSel and ar or 1, isSel and ag or 1, isSel and ab or 1, isSel and 0.95 or 0.14)
      lg.setLineWidth(1.2)
      lg.rectangle("line", px, carY, pillW, pillH, 22, 22)
      csw.drawCrestMedallion(px + 22, carY + pillH * 0.5, 15, hk, { ar, ag, ab }, isUnl, isSel, false)
      lg.setFont(theme.font("cinzel", 9.2, 800))
      lg.setColor(1, 1, 1, isUnl and 0.98 or 0.72)
      lg.print((def.name or hk):match("%S+$"):upper(), px + 42, carY + 10)
      if isUnl then
        csw.drawDifficultyDiamonds(px + 46, carY + 30, def.difficulty or 1, 3, { ar, ag, ab }, 8, 2.6)
      else
        lg.setFont(theme.font("outfit", 7.2, 800))
        lg.setColor(1, 118/255, 117/255, 0.95)
        lg.print(i18n.t("characterSelect.locked"):upper(), px + 42, carY + 25)
      end
    end
    lg.pop()
  end

  -- 6. Anchored Draggable Bottom Sheet
  if mobileSheetState == "half" then
    lg.setColor(hr, hg, hb, 0.22)
    lg.rectangle("fill", -4, sy - 6, viewW + 8, sheetH + 20, 26, 26)
  end
  vg.push(); vg.setIdentity()
  local sg = vg.linearGradient(0, sy, 0, viewH, {
    { 0.0, { 8/255, 14/255, 28/255, 0.97 } },
    { 1.0, { 4/255, 7/255, 16/255, 0.99 } }
  })
  vg.setFillGradient(sg)
  vg.roundRect("fill", 0, sy, viewW, sheetH + 22, 22)
  vg.setFillGradient(nil)
  vg.pop()
  lg.setColor(mobileSheetState == "half" and hr or 0, mobileSheetState == "half" and hg or 245/255, mobileSheetState == "half" and hb or 212/255, mobileSheetState == "half" and 0.92 or 0.24)
  lg.setLineWidth(1.3)
  lg.rectangle("line", 0, sy, viewW, sheetH + 22, 22, 22)
  lg.setLineWidth(1)

  -- Handle Zone (click or vertical drag toggles peek/half)
  sheetHandleRect.x, sheetHandleRect.y, sheetHandleRect.w, sheetHandleRect.h = 0, sy, viewW, 30
  widgets.registerRect("m_sheet_toggle", 0, sy, viewW, 28, function()
    mobileSheetState = (mobileSheetState == "peek") and "half" or "peek"
  end)
  lg.setColor(1, 1, 1, 0.34)
  lg.rectangle("fill", viewW * 0.5 - 18, sy + 7, 36, 4, 2, 2)
  local hTxt = i18n.t("characterSelect.details"):upper()
  local hf = theme.font("cinzel", 7.8, 800)
  local htw = hf:getWidth(hTxt) + 38
  local hsx = viewW * 0.5 - htw * 0.5
  csw.drawStar4(hsx, sy + 20, 3.0, accentRgb, 0.72)
  lg.setFont(hf)
  lg.setColor(118/255, 132/255, 152/255, 0.95)
  lg.print(hTxt, hsx + 10, sy + 15)
  csw.drawTriangle(hsx + 20 + hf:getWidth(hTxt), sy + 20, 3.2, (mobileSheetState == "peek") and "up" or "down", accentRgb, 0.95)
  csw.drawStar4(hsx + htw, sy + 20, 3.0, accentRgb, 0.72)

  -- Compact identity monolith
  local idY = sy + 32
  lg.setFont(theme.font("cinzel", 8.2, 900))
  lg.setColor(hr, hg, hb, 0.98)
  lg.print(i18n.t("heroes." .. selectedHeroKey .. ".title"):upper(), 12, idY)

  local diff = cDef.difficulty or 1
  local diffKey = (diff == 1) and "beginner" or ((diff == 2) and "balanced" or "advanced")
  local diffLbl = i18n.t("characterSelect.difficulty." .. diffKey)
  local df = theme.font("outfit", 8.2, 800)
  lg.setFont(df)
  lg.setColor(100/255, 116/255, 139/255, 1)
  lg.print(diffLbl, viewW - 42 - df:getWidth(diffLbl) - 4, idY)
  csw.drawDifficultyDiamonds(viewW - 38, idY + 5, diff, 3, accentRgb, 9, 3.0)

  lg.setFont(theme.font("deco", 18, 900))
  lg.setColor(1, 1, 1, 1)
  lg.print((cDef.name or selectedHeroKey):upper(), 12, idY + 12)
  lg.setFont(theme.font("outfit", 9.0, 500))
  lg.setColor(148/255, 163/255, 184/255, 0.95)
  lg.print(i18n.t("characterSelect.role") .. " " .. i18n.t("heroes." .. selectedHeroKey .. ".role"), 12, idY + 34)
  lg.setColor(0, 245/255, 212/255, 0.14)
  lg.line(12, idY + 48, viewW - 12, idY + 48)

  -- Half-mode: 3 pill tabs w/ circular dots + slide content
  if mobileSheetState == "half" then
    local pillsY = idY + 54
    local pillLabels = {
      { id = "arsenal", lbl = i18n.t("characterSelect.arsenal"):upper() },
      { id = "stats",   lbl = i18n.t("characterSelect.attributes"):upper() },
      { id = "bio",     lbl = i18n.t("characterSelect.biography"):upper() },
    }
    local pf = theme.font("cinzel", 8.2, 800)
    local pWidths, totalPW = {}, 8
    for i, tb in ipairs(pillLabels) do
      local pw = 18 + pf:getWidth(tb.lbl) + 18
      pWidths[i] = pw
      totalPW = totalPW + pw + (i > 1 and 4 or 0)
    end
    local capX = floor((viewW - totalPW) * 0.5 + 0.5)
    lg.setColor(4/255, 8/255, 18/255, 0.86)
    lg.rectangle("fill", capX, pillsY, totalPW, 26, 13, 13)
    lg.setColor(1, 1, 1, 0.10)
    lg.rectangle("line", capX, pillsY, totalPW, 26, 13, 13)

    local tx = capX + 4
    for i, tb in ipairs(pillLabels) do
      local pw = pWidths[i]
      local isAct = (mobileTab == tb.id)
      widgets.registerRect("m_tab_" .. tb.id, tx, pillsY + 2, pw, 22, function()
        mobileTab = tb.id
      end)
      if isAct then
        lg.setColor(1, 1, 1, 0.10)
        lg.rectangle("fill", tx, pillsY + 2, pw, 22, 11, 11)
        lg.setColor(hr, hg, hb, 0.9)
        lg.rectangle("line", tx, pillsY + 2, pw, 22, 11, 11)
        lg.setColor(hr, hg, hb, 1)
        lg.circle("fill", tx + 11, pillsY + 13, 3.0)
        lg.setColor(1, 1, 1, 1)
      else
        lg.setColor(51/255, 65/255, 85/255, 1)
        lg.circle("fill", tx + 11, pillsY + 13, 2.5)
        lg.setColor(100/255, 116/255, 139/255, 0.95)
      end
      lg.setFont(pf)
      lg.print(tb.lbl, tx + 19, pillsY + 2 + (22 - pf:getHeight()) * 0.5)
      tx = tx + pw + 4
    end

    -- Swipeable slide pane content
    local panY = pillsY + 33
    local panH = (viewH - 58 - floor(safe.bottom * 0.35)) - panY
    swipeRect.x, swipeRect.y, swipeRect.w, swipeRect.h = 10, panY, viewW - 20, max(60, panH)

    if mobileTab == "arsenal" then
      local wType = i18n.t("heroes." .. selectedHeroKey .. ".weapon.type")
      local cdStr = csw.formatCooldown(cDef.stats and cDef.stats.skillCooldownMax)
      local cH = max(62, floor((panH - 12) / 3))
      drawLoadoutCard(12, panY, viewW - 24, cH,
        i18n.t("characterSelect.startingWeapon"), wType, false,
        i18n.t("heroes." .. selectedHeroKey .. ".weapon.name"),
        i18n.t("heroes." .. selectedHeroKey .. ".weapon.description"),
        "weapon", selectedHeroKey, accentRgb, false)
      drawLoadoutCard(12, panY + cH + 6, viewW - 24, cH,
        i18n.t("characterSelect.ancestralPower"), cdStr, true,
        i18n.t("heroes." .. selectedHeroKey .. ".skill.name"),
        i18n.t("heroes." .. selectedHeroKey .. ".skill.description"),
        "skill", selectedHeroKey, accentRgb, true)
      drawLoadoutCard(12, panY + (cH + 6) * 2, viewW - 24, cH,
        i18n.t("characterSelect.passiveBlessing"), nil, false,
        i18n.t("heroes." .. selectedHeroKey .. ".passive.name"),
        i18n.t("heroes." .. selectedHeroKey .. ".passive.description"),
        "passive", selectedHeroKey, accentRgb, false)
    elseif mobileTab == "stats" then
      drawTelemetryPanel(12, panY + 4, viewW - 24, selectedHeroKey, unlocked)
    else
      drawSealOrLoreBox(12, panY + 4, viewW - 24, selectedHeroKey, unlocked, accentRgb, 5)
    end
  end

  -- Mobile CTA
  local ctaY = viewH - 54 - floor(safe.bottom * 0.35)
  local ctaLabel = unlocked and i18n.t("characterSelect.start"):upper() or i18n.t("characterSelect.sealActive"):upper()
  csw.drawCatalystCTA("m_start_btn", 12, ctaY, viewW - 24, 44, ctaLabel, accentRgb, function()
    M.triggerStartAction()
  end, { locked = not unlocked, fontSize = 11.5, hideHotkey = true, clock = clock })

  if langDropdownOpen then
    drawLanguageDropdown(langX, by + bh, langW, viewW, viewH, true)
  end
end

-- ============================================================================
-- DESKTOP PEDESTAL CONSOLE (.char-pedestal-console — V19)
-- ============================================================================

local function drawPedestalConsole(centerX, centerW, conY, hr, hg, hb)
  local f = theme.font("cinzel", 10, 700)
  local flipLbl = i18n.t("characterSelect.rotate"):upper()
  local idleLbl = i18n.t("characterSelect.idle"):upper()
  local atkLbl = i18n.t("characterSelect.attack"):upper()
  local sklLbl = i18n.t("characterSelect.power"):upper()

  local iconSz, gapIcon, padBtnX = 12.5, 5, 12
  local flipW = ceil(padBtnX * 2 + iconSz + gapIcon + f:getWidth(flipLbl) + 4)
  local poseItems = {
    { id = "pose_idle",   mode = "idle",   icon = "pose_idle",   lbl = idleLbl },
    { id = "pose_combat", mode = "combat", icon = "pose_attack", lbl = atkLbl },
    { id = "pose_skill",  mode = "skill",  icon = "pose_power",  lbl = sklLbl },
  }
  local poseWidths, clusterW = {}, 0
  for i, it in ipairs(poseItems) do
    local pw = ceil(padBtnX * 2 + iconSz + gapIcon + f:getWidth(it.lbl) + 2)
    poseWidths[i] = pw
    clusterW = clusterW + pw + (i > 1 and 4 or 0)
  end

  local dividerGap, padX, conH = 8, 10, 38
  local conW = min(centerW - 10, padX * 2 + flipW + dividerGap * 2 + 1 + clusterW)
  local conX = floor(centerX + (centerW - conW) * 0.5 + 0.5)
  local innerY, innerH = conY + 5, conH - 10

  lg.setColor(0, 0, 0, 0.55)
  lg.rectangle("fill", conX - 2, conY + 5, conW + 4, conH, 20, 20)
  lg.setColor(6/255, 10/255, 22/255, 0.92)
  lg.rectangle("fill", conX, conY, conW, conH, 20, 20)
  lg.setColor(178/255, 195/255, 215/255, 0.24)
  lg.setLineWidth(1.2)
  lg.rectangle("line", conX, conY, conW, conH, 20, 20)
  lg.setColor(1, 1, 1, 0.07)
  lg.setLineWidth(1.0)
  lg.line(conX + 20, conY + 1.5, conX + conW - 20, conY + 1.5)

  local bx = conX + padX
  local flipHit = widgets.registerRect("pose_flip", bx, innerY, flipW, innerH, function()
    facing = characterPreview.flipFacing()
  end)
  lg.setColor(flipHit.hovered and hr or 14/255, flipHit.hovered and hg or 20/255, flipHit.hovered and hb or 36/255, flipHit.hovered and 0.16 or 0.52)
  lg.rectangle("fill", bx, innerY, flipW, innerH, 14, 14)
  lg.setColor(flipHit.hovered and hr or 1, flipHit.hovered and hg or 1, flipHit.hovered and hb or 1, flipHit.hovered and 0.72 or 0.12)
  lg.rectangle("line", bx, innerY, flipW, innerH, 14, 14)
  local fCol = flipHit.hovered and { 1, 1, 1, 1 } or { 200/255, 214/255, 229/255, 0.96 }
  local flipStart = bx + (flipW - (iconSz + gapIcon + f:getWidth(flipLbl))) * 0.5
  vectorIcons.drawNavIcon("pose_rotate", flipStart + iconSz * 0.5, innerY + innerH * 0.5, iconSz, fCol, 1)
  lg.setFont(f)
  lg.setColor(fCol[1], fCol[2], fCol[3], 1)
  lg.print(flipLbl, flipStart + iconSz + gapIcon, innerY + (innerH - f:getHeight()) * 0.5)

  local divX = bx + flipW + dividerGap
  lg.setColor(1, 1, 1, 0.14)
  lg.line(divX, conY + 10, divX, conY + conH - 10)

  local tx = divX + dividerGap + 1
  for i, it in ipairs(poseItems) do
    local pw = poseWidths[i]
    local isActive = (poseMode == it.mode)
    local hit = widgets.registerRect(it.id, tx, innerY, pw, innerH, function()
      M.setPoseMode(it.mode)
    end)
    if isActive then
      lg.setColor(1, 1, 1, 0.09)
      lg.rectangle("fill", tx, innerY, pw, innerH, 14, 14)
      lg.setColor(1, 1, 1, 0.16)
      lg.rectangle("line", tx, innerY, pw, innerH, 14, 14)
    elseif hit.hovered then
      lg.setColor(1, 1, 1, 0.04)
      lg.rectangle("fill", tx, innerY, pw, innerH, 14, 14)
    end
    local sx = tx + (pw - (iconSz + gapIcon + f:getWidth(it.lbl))) * 0.5
    if isActive then
      lg.setColor(hr, hg, hb, 0.28)
      lg.circle("fill", sx + iconSz * 0.5, innerY + innerH * 0.5, 9)
      vectorIcons.drawNavIcon(it.icon, sx + iconSz * 0.5, innerY + innerH * 0.5, iconSz, { hr, hg, hb, 1 }, 1)
      lg.setColor(248/255, 250/255, 252/255, 1)
    else
      local ic = hit.hovered and { 203/255, 213/255, 225/255, 0.95 } or { 100/255, 116/255, 139/255, 0.95 }
      vectorIcons.drawNavIcon(it.icon, sx + iconSz * 0.5, innerY + innerH * 0.5, iconSz, ic, 1)
      lg.setColor(ic[1], ic[2], ic[3], hit.hovered and 0.95 or 0.78)
    end
    lg.setFont(f)
    lg.print(it.lbl, sx + iconSz + gapIcon, innerY + (innerH - f:getHeight()) * 0.5)
    tx = tx + pw + 4
  end
  lg.setLineWidth(1)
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
    local padX = 20
    local bodyY = 66
    local bodyH = viewH - bodyY - 12
    local leftW = floor(min(305, max(255, viewW * 0.235)))
    local rightW = floor(min(412, max(360, viewW * 0.32)))
    local centerX = padX + leftW + 14
    local centerW = viewW - padX * 2 - leftW - rightW - 28
    local rightX = centerX + centerW + 14

    -- 1. Center 3D Stage (fills center seamlessly behind wings)
    local stageX, stageY, stageW, stageH = centerX - 14, bodyY - 8, centerW + 28, viewH - (bodyY - 8)
    stageRect.x, stageRect.y, stageRect.w, stageRect.h = stageX, stageY, stageW, stageH
    characterPreview.draw(stageX, stageY, stageW, stageH, { isMobile = false, locked = not unlocked, isHeroLocked = isHeroLockedFn })

    -- 2. Archetype Beacon pill + Prev/Next chevrons + Pedestal Console Capsule
    drawArchetypeBeacon(centerX, centerW, bodyY + 4, selectedHeroKey, unlocked)
    widgets.drawButton("hero_prev", centerX + 12, bodyY + bodyH * 0.5 - 22, 42, 42, "", "ghost", function()
      M.stepHero(-1)
    end, { shape = "circle", vectorIcon = "chevron_left", iconSize = 18 })
    widgets.drawButton("hero_next", centerX + centerW - 54, bodyY + bodyH * 0.5 - 22, 42, 42, "", "ghost", function()
      M.stepHero(1)
    end, { shape = "circle", vectorIcon = "chevron_right", iconSize = 18 })
    drawPedestalConsole(centerX, centerW, viewH - 50, hr, hg, hb)

    -- 3. Left Wing (Roster) & Right Wing (Dossier)
    drawRosterWing(padX, bodyY, leftW, bodyH, true)
    drawDossierWing(rightX, bodyY, rightW, bodyH, selectedHeroKey, true)

    -- 4. Top Bar (drawn above wings so dropdown & pips layer cleanly)
    local langAnchor = drawDesktopTopBar(viewW, stageAccentRgb, hr, hg, hb)
    if langDropdownOpen then
      drawLanguageDropdown(langAnchor.x, langAnchor.y, langAnchor.w, viewW, viewH, false)
    end
  end

  if lockedModalHeroKey then
    drawLockedModal(viewW, viewH, lockedModalHeroKey, true)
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
  if lockedModalHeroKey or langDropdownOpen then return false end
  if sheetHandleRect.w > 0 and pointIn(x, y, sheetHandleRect) then
    sheetDragActive, sheetDragStartY, sheetDragDist = true, y, 0
    return true
  end
  if mobileSheetState == "peek" and carouselRect.w > 0 and pointIn(x, y, carouselRect) then
    carouselDragActive, carouselDragLastX = true, x
    return true
  end
  if mobileSheetState == "half" and swipeRect.w > 0 and pointIn(x, y, swipeRect) then
    swipeActive, swipeStartX, swipeStartY = true, x, y
    return true
  end
  if x >= stageRect.x + 56 and x <= stageRect.x + stageRect.w - 56 and y >= stageRect.y + 52 and y <= stageRect.y + stageRect.h - 56 then
    stageDragActive, stageDragStartX, stageDragDist = true, x, 0
    return true
  end
  return false
end

local function handlePointerMove(x, y)
  if stageRect.w > 0 and stageRect.h > 0 then
    local nx = (x - (stageRect.x + stageRect.w * 0.5)) / (stageRect.w * 0.5)
    local ny = (y - (stageRect.y + stageRect.h * 0.5)) / (stageRect.h * 0.5)
    characterPreview.setParallax(nx, ny)
  end
  if sheetDragActive then
    sheetDragDist = y - sheetDragStartY
    return true
  end
  if carouselDragActive then
    carouselScrollX = max(0, carouselScrollX - (x - carouselDragLastX))
    carouselDragLastX = x
    return true
  end
  if stageDragActive then
    local dx = x - stageDragStartX
    stageDragDist = stageDragDist + abs(dx)
    if abs(dx) > 22 then
      characterPreview.setFacing(dx > 0 and 1 or -1)
      facing = characterPreview.getFacing()
      stageDragStartX = x
    end
    return true
  end
  return false
end

local function handlePointerUp(x, y)
  if sheetDragActive then
    sheetDragActive = false
    if sheetDragDist < -32 then
      mobileSheetState = "half"
    elseif sheetDragDist > 32 then
      mobileSheetState = "peek"
    end
    return true
  end
  if carouselDragActive then
    carouselDragActive = false
    return true
  end
  if swipeActive then
    swipeActive = false
    local dx = x - swipeStartX
    local dy = y - swipeStartY
    if abs(dx) > 40 and abs(dx) > abs(dy) * 1.25 then
      local idx = 1
      for i, t in ipairs(MOBILE_TABS) do if t == mobileTab then idx = i; break end end
      idx = max(1, min(#MOBILE_TABS, idx + (dx < 0 and 1 or -1)))
      mobileTab = MOBILE_TABS[idx]
    end
    return true
  end
  if stageDragActive then
    stageDragActive = false
    if not lockedModalHeroKey and stageDragDist < 6 then
      characterPreview.triggerAttack(false)
    end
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
  elseif key == "space" or key == "return" or key == "kpenter" then
    M.triggerStartAction()
    return true
  end
  return false
end

return M
