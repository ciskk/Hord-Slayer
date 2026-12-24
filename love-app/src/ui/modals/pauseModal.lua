-- Temporal Stasis Pause Modal 1:1 (Desktop 3-Pillar Bento + Mobile 57px Sigil, Hero+4-Stat Card, Tabs)
-- Features: cascade animation, (+X%) damage bonus, real scrollable Pillars 2 & 3 w/ scrollbars,
-- readyPulse cyan glow on ready synergies, live DPR resolution line, gothic language dropdown, Desktop keycaps.

local theme = require("src.ui.theme")
local icons = require("src.ui.icons")
local vectorIcons = require("src.ui.vectorIcons")
local widgets = require("src.ui.widgets")
local modalWidgets = require("src.ui.modals.modalWidgets")
local i18n = require("src.core.i18n")
local audio = require("src.core.audio")
local input = require("src.core.input")
local progression = require("src.systems.progression")
local graphicsQuality = require("src.core.graphicsQuality")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local sin = math.sin

local activeTab = "battle" -- desktop: "battle"|"settings"; mobile: "equip"|"synergies"|"settings"
local homeSettingsOpen = false
local clock = 0
local openTime = 0
local langDropdownOpen = false

-- Scroll states (for Pillars 2 & 3 and Mobile lists)
local scrollArsenal = 0
local scrollSynergies = 0
local scrollSettings = 0
local maxScrollArsenal = 0
local maxScrollSynergies = 0
local maxScrollSettings = 0
local boundsArsenal = nil
local boundsSynergies = nil
local boundsSettings = nil
local touchDrag = { active = false, target = nil, lastY = 0 }

function M.open(world, audioMod)
  if not world or world.isPaused then return end
  world.isPaused = true
  activeTab = "battle"
  openTime = 0
  langDropdownOpen = false
  scrollArsenal = 0
  scrollSynergies = 0
  scrollSettings = 0
  if audioMod and audioMod.setFilterMode then audioMod.setFilterMode("stasis") end
  if audioMod and audioMod.play then audioMod.play("stasis_enter", 0.9, { noJitter = true }) end
end

function M.close(world, audioMod)
  if not world or not world.isPaused then return end
  world.isPaused = false
  langDropdownOpen = false
  world.postScreenSlowMoTimer = 18
  if audioMod and audioMod.setFilterMode then audioMod.setFilterMode("normal") end
  if audioMod and audioMod.play then audioMod.play("stasis_exit", 0.9, { noJitter = true }) end
end

function M.setTab(tab)
  activeTab = tab or "battle"
  langDropdownOpen = false
  scrollSettings = 0
end

function M.getActiveTab()
  return activeTab
end

function M.setDeterministicTime(t)
  clock = t or 2.0
  openTime = t or 2.0
end

function M.setLanguageDropdownOpen(v)
  langDropdownOpen = (v == true)
end

function M.isLanguageDropdownOpen()
  return langDropdownOpen
end

function M.handleEscape()
  if langDropdownOpen then
    langDropdownOpen = false
    return true
  end
  return false
end

function M.openHomeSettings(opts)
  homeSettingsOpen = true
  langDropdownOpen = false
  scrollSettings = 0
  openTime = 0
  if not (opts and opts.noAudio) and audio and audio.play then
    audio.play("click", 0.75, { noJitter = true })
  end
end

function M.closeHomeSettings()
  homeSettingsOpen = false
  langDropdownOpen = false
end

function M.isHomeSettingsOpen()
  return homeSettingsOpen
end

function M.handleHomeSettingsEscape()
  if langDropdownOpen then
    langDropdownOpen = false
    return true
  end
  if homeSettingsOpen then
    homeSettingsOpen = false
    return true
  end
  return false
end

local function pointInRect(x, y, r)
  return r and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function M.mousemoved(_x, _y)
  -- Reserved for hover transitions
end

function M.wheelmoved(x, y, _dx, dy)
  local mx, my = x or 0, y or 0
  local step = -(dy or 0) * 28
  if pointInRect(mx, my, boundsArsenal) then
    scrollArsenal = max(0, min(maxScrollArsenal, scrollArsenal + step))
    return true
  elseif pointInRect(mx, my, boundsSynergies) then
    scrollSynergies = max(0, min(maxScrollSynergies, scrollSynergies + step))
    return true
  elseif pointInRect(mx, my, boundsSettings) and maxScrollSettings > 2 and not langDropdownOpen then
    scrollSettings = max(0, min(maxScrollSettings, scrollSettings + step))
    return true
  end
  return false
end

function M.touchpressed(_id, x, y)
  if pointInRect(x, y, boundsArsenal) then
    touchDrag.active = true; touchDrag.target = "arsenal"; touchDrag.lastY = y
    return true
  elseif pointInRect(x, y, boundsSynergies) then
    touchDrag.active = true; touchDrag.target = "synergies"; touchDrag.lastY = y
    return true
  elseif pointInRect(x, y, boundsSettings) and maxScrollSettings > 2 and not langDropdownOpen then
    touchDrag.active = true; touchDrag.target = "settings"; touchDrag.lastY = y
    return true
  end
  return false
end

function M.touchmoved(_id, _x, y)
  if not touchDrag.active then return false end
  local dy = (touchDrag.lastY or y) - y
  touchDrag.lastY = y
  if touchDrag.target == "arsenal" then
    scrollArsenal = max(0, min(maxScrollArsenal, scrollArsenal + dy))
    return true
  elseif touchDrag.target == "synergies" then
    scrollSynergies = max(0, min(maxScrollSynergies, scrollSynergies + dy))
    return true
  elseif touchDrag.target == "settings" then
    scrollSettings = max(0, min(maxScrollSettings, scrollSettings + dy))
    return true
  end
  return false
end

function M.touchreleased(_id)
  local was = touchDrag.active
  touchDrag.active = false
  touchDrag.target = nil
  return was
end

function M.update(dt)
  local d = dt or 0.016
  clock = clock + d
  openTime = openTime + d
end

local function computeDmgBonusPct(player)
  local pct = floor(((player.damagePercentBonus or 0) * 100) + 0.5)
  if pct == 0 and player.damageMetaMult and player.damageMetaMult > 1.0 then
    pct = floor((player.damageMetaMult - 1.0) * 100 + 0.5)
  end
  return pct
end

local function drawWeaponCard(x, y, w, h, wItem, isMobile)
  local lg = love.graphics
  local C = theme.C
  local bc = wItem.evolved and C.astroGold or C.cyan
  local icKey = wItem.evolved and ("evolved_" .. tostring(wItem.type):lower()) or tostring(wItem.type):lower()
  lg.setColor(0.04, 0.06, 0.105, 0.94)
  lg.rectangle("fill", x, y, w, h, 8, 8)
  lg.setColor(bc[1], bc[2], bc[3], wItem.evolved and 0.72 or 0.42)
  lg.setLineWidth(wItem.evolved and 1.3 or 1.0)
  lg.rectangle("line", x, y, w, h, 8, 8)

  -- Framed icon pedestal
  lg.setColor(0.03, 0.045, 0.08, 0.95)
  lg.rectangle("fill", x + 10, y + (h - 28) * 0.5, 28, 28, 6, 6)
  lg.setColor(bc[1], bc[2], bc[3], 0.42)
  lg.setLineWidth(1.0)
  lg.rectangle("line", x + 10, y + (h - 28) * 0.5, 28, 28, 6, 6)
  icons.drawCard(icKey, x + 24, y + h * 0.5, 22, 1, 1, 1, 1)

  -- Weapon name (evolved-aware)
  lg.setFont(theme.font("cinzel", isMobile and 10.5 or 11.5))
  lg.setColor(wItem.evolved and C.astroGold[1] or C.textPrimary[1], wItem.evolved and C.astroGold[2] or C.textPrimary[2], wItem.evolved and C.astroGold[3] or C.textPrimary[3], 1)
  local nm = modalWidgets.resolveWeaponDisplayName(wItem, i18n.t("items." .. theme.itemKey(wItem.type) .. ".name"))
  if wItem.evolved then
    nm = i18n.t("evolutions.evolved_" .. tostring(wItem.type):lower() .. ".name")
  end
  lg.print(nm:upper(), x + 48, y + (h - 14) * 0.5)

  -- Right side: Nv. X + 5 diamond pips
  local maxL = wItem.maxLevel or 5
  local lvl = wItem.level or 1
  local pipGap = 10
  local pipsW = maxL * pipGap
  local pipStartX = x + w - 14 - pipsW + 5
  local pipY = y + h * 0.5
  for p = 1, maxL do
    local px = pipStartX + (p - 1) * pipGap
    if p <= lvl then
      lg.setColor(bc[1], bc[2], bc[3], 0.96)
      lg.polygon("fill", px, pipY - 3.6, px + 3.6, pipY, px, pipY + 3.6, px - 3.6, pipY)
    else
      lg.setColor(0.32, 0.38, 0.50, 0.55)
      lg.polygon("fill", px, pipY - 2.8, px + 2.8, pipY, px, pipY + 2.8, px - 2.8, pipY)
    end
  end
  local lvlTxt = wItem.evolved and i18n.t("match.pause.weaponEvolved"):upper() or ("Nv. " .. tostring(lvl))
  lg.setFont(theme.font("outfit", 10.5))
  lg.setColor(bc[1], bc[2], bc[3], 0.95)
  lg.printf(lvlTxt, x + 48, y + (h - 13) * 0.5, (pipStartX - (x + 48)) - 12, "right")
end

local function drawSynergyRow(x, y, w, h, syn)
  local lg = love.graphics
  local C = theme.C
  local isReady = syn.isReady and not syn.isEvolved
  local readyPulse = isReady and (0.68 + 0.32 * sin(clock * 4.2)) or 0
  local bc = syn.isEvolved and C.astroGold or (isReady and C.cyan or { 0.28, 0.34, 0.44, 0.65 })
  local bg = syn.isEvolved and { 0.14, 0.10, 0.04, 0.92 } or (isReady and { 0.04, 0.14, 0.17, 0.94 } or { 0.04, 0.055, 0.095, 0.90 })

  if isReady then
    lg.setColor(0, 0.96, 0.83, 0.16 * readyPulse)
    lg.rectangle("fill", x - 2, y - 2, w + 4, h + 4, 9, 9)
  end
  lg.setColor(bg[1], bg[2], bg[3], bg[4])
  lg.rectangle("fill", x, y, w, h, 7, 7)
  lg.setColor(bc[1], bc[2], bc[3], isReady and (0.72 + 0.28 * readyPulse) or (syn.isEvolved and 0.85 or 0.42))
  lg.setLineWidth((isReady or syn.isEvolved) and 1.3 or 1.0)
  lg.rectangle("line", x, y, w, h, 7, 7)

  lg.setFont(theme.font("cinzel", 10.5))
  lg.setColor(syn.isEvolved and C.astroGold[1] or (isReady and C.cyan[1] or C.textPrimary[1]),
              syn.isEvolved and C.astroGold[2] or (isReady and C.cyan[2] or C.textPrimary[2]),
              syn.isEvolved and C.astroGold[3] or (isReady and C.cyan[3] or C.textPrimary[3]),
              (syn.hasWeapon or syn.isEvolved or isReady) and 1.0 or 0.82)
  lg.print(i18n.t("evolutions." .. syn.id .. ".name"):upper(), x + 12, y + (h - 14) * 0.5)

  local sub
  if syn.isEvolved then
    sub = i18n.t("match.pause.evolved"):upper()
  elseif isReady then
    sub = i18n.t("match.pause.ready"):upper()
  else
    sub = i18n.t("evolutions." .. syn.id .. ".reqText"):upper()
  end
  local fSub = theme.font("cinzel", 8.5)
  lg.setFont(fSub)
  local sc = syn.isEvolved and C.astroGold or (isReady and C.cyan or C.textMuted)
  lg.setColor(sc[1], sc[2], sc[3], (isReady or syn.isEvolved) and 1.0 or 0.88)
  lg.printf(sub, x + 12, y + (h - 11) * 0.5, w - 24, "right")
end

local function drawScrollbar(x, y, h, scrollVal, maxScroll, col)
  if maxScroll <= 2 then return end
  local lg = love.graphics
  lg.setColor(col[1], col[2], col[3], 0.14)
  lg.rectangle("fill", x, y, 4, h, 2, 2)
  local thumbH = max(24, h * (h / (h + maxScroll)))
  local thumbY = y + (scrollVal / maxScroll) * (h - thumbH)
  lg.setColor(col[1], col[2], col[3], 0.72)
  lg.rectangle("fill", x, thumbY, 4, thumbH, 2, 2)
end

local function drawCyanTab(id, x, y, w, h, label, active, fontSize, onClick)
  local lg = love.graphics
  local C = theme.C
  local hit = widgets.registerRect(id, x, y, w, h, onClick)
  if active then
    lg.setColor(0.0, 0.706, 0.667, hit.hovered and 0.28 or 0.22)
    lg.rectangle("fill", x, y, w, h, 7, 7)
    lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.94)
    lg.setLineWidth(1.4)
    lg.rectangle("line", x, y, w, h, 7, 7)
  else
    lg.setColor(hit.hovered and 0.08 or 0.045, hit.hovered and 0.10 or 0.06, hit.hovered and 0.16 or 0.11, 0.92)
    lg.rectangle("fill", x, y, w, h, 7, 7)
    lg.setColor(0.28, 0.36, 0.48, hit.hovered and 0.75 or 0.48)
    lg.setLineWidth(1.0)
    lg.rectangle("line", x, y, w, h, 7, 7)
  end
  local f = theme.font("cinzel", fontSize or 10)
  lg.setFont(f)
  local tc = active and C.cyan or C.textSecondary
  lg.setColor(tc[1], tc[2], tc[3], active and 1.0 or 0.88)
  lg.printf(label, x + 4, y + (h - f:getHeight()) * 0.5, w - 8, "center")
end

-- Persistent Mobile Hero + 4-stat compact bar (matches orig_v1_modal_pause_mobile_390x844.png)
local function drawMobileHeroStrip(x, y, w, player, playerMod)
  local lg = love.graphics
  local C = theme.C
  local hk = player.characterKey or "KNIGHT"
  local hr, hg, hb = theme.hexToRgb(theme.HERO_COLORS[hk] or "#00f5d4", 1)
  local h = 104
  lg.setColor(0.04, 0.055, 0.095, 0.94)
  lg.rectangle("fill", x, y, w, h, 10, 10)
  lg.setColor(0.28, 0.36, 0.48, 0.55)
  lg.setLineWidth(1.0)
  lg.rectangle("line", x, y, w, h, 10, 10)

  -- Icon pedestal + name + Nv. X + HP bar
  lg.setColor(0.03, 0.08, 0.11, 0.95)
  lg.rectangle("fill", x + 10, y + 10, 32, 32, 7, 7)
  lg.setColor(hr, hg, hb, 0.75)
  lg.rectangle("line", x + 10, y + 10, 32, 32, 7, 7)
  vectorIcons.drawHeroEmblem(hk, x + 26, y + 26, 20, { hr, hg, hb }, 1)

  lg.setFont(theme.font("cinzel", 12))
  lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 1)
  lg.print(modalWidgets.upperPt(modalWidgets.resolveHeroDisplayName(hk, playerMod)), x + 50, y + 10)
  lg.setFont(theme.font("outfit", 10.5))
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.printf(i18n.t("match.pause.level", { number = player.level or 1 }), x + 50, y + 11, w - 62, "right")

  local hpTxt = tostring(floor(player.hp or 0)) .. " / " .. tostring(floor(player.maxHp or 0)) .. " HP"
  local fHp = theme.font("outfit", 9.5)
  lg.setFont(fHp)
  local hpTxtW = fHp:getWidth(hpTxt)
  local barW = w - 62 - hpTxtW - 8
  local hpRat = max(0, min(1, (player.hp or 0) / max(1, player.maxHp or 1)))
  lg.setColor(0.10, 0.06, 0.08, 0.95)
  lg.rectangle("fill", x + 50, y + 31, barW, 6, 3, 3)
  lg.setColor(0.92, 0.28, 0.34, 0.96)
  lg.rectangle("fill", x + 50, y + 31, barW * hpRat, 6, 3, 3)
  lg.setColor(C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], 0.95)
  lg.print(hpTxt, x + 50 + barW + 8, y + 27)

  -- 4-stat compact tiles
  local dmgPct = computeDmgBonusPct(player)
  local cdStr = (player.weapons and player.weapons[1]) and string.format("%.2fs", (player.weapons[1].cooldown or 30) / 60):gsub("%.", ",") or "0,50s"
  local stats = {
    { lbl = i18n.t("match.stat.damage"):upper(), val = tostring(player.damage or 0), sub = "(+" .. dmgPct .. "%)", col = C.crimsonBright },
    { lbl = i18n.t("match.stat.crit"):upper(),   val = tostring(floor((player.critChance or 0) * 100 + 0.5)) .. "%", col = C.astroGold },
    { lbl = i18n.t("match.stat.speed"):upper(),  val = string.format("%.1f", player.baseSpeed or 3.2), col = C.cyan },
    { lbl = "RECARGA",                           val = cdStr, col = C.textPrimary },
  }
  local gap = 6
  local tw = (w - 20 - gap * 3) / 4
  for i, st in ipairs(stats) do
    local sx = x + 10 + (i - 1) * (tw + gap)
    local sy = y + 50
    lg.setColor(0.03, 0.045, 0.08, 0.92)
    lg.rectangle("fill", sx, sy, tw, 44, 6, 6)
    lg.setColor(0.24, 0.30, 0.42, 0.5)
    lg.rectangle("line", sx, sy, tw, 44, 6, 6)
    lg.setFont(theme.font("cinzel", 7.5))
    lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.95)
    lg.print(st.lbl, sx + 6, sy + 6)
    lg.setFont(theme.font("outfit", 11.5))
    lg.setColor(st.col[1], st.col[2], st.col[3], 1)
    lg.print(st.val, sx + 6, sy + 22)
    if st.sub then
      lg.setFont(theme.font("outfit", 8.5))
      lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.9)
      lg.print(st.sub, sx + 6 + theme.font("outfit", 11.5):getWidth(st.val) + 3, sy + 25)
    end
  end
  return h
end

-- Gothic Golden Dropdown Language Widget (matches orig_v1_modal_pause_mobile_390x844.png!)
local function drawLanguageDropdown(x, y, w, h, idPrefix)
  local lg = love.graphics
  local C = theme.C
  local curLang = i18n.getLanguage()
  local langs = i18n.getLanguages()
  local curObj = langs[1]
  for _, l in ipairs(langs) do
    if l.code == curLang then curObj = l; break end
  end

  local hit = widgets.registerRect(idPrefix .. "_lang_dd", x, y, w, h, function()
    langDropdownOpen = not langDropdownOpen
  end)
  -- Trigger bar with gold border
  lg.setColor(hit.hovered and 0.10 or 0.055, hit.hovered and 0.09 or 0.06, 0.08, 0.96)
  lg.rectangle("fill", x, y, w, h, 8, 8)
  lg.setColor(0.92, 0.76, 0.36, langDropdownOpen and 1.0 or 0.75)
  lg.setLineWidth(1.2)
  lg.rectangle("line", x, y, w, h, 8, 8)

  -- Globe icon + Language label + [PT] badge + rotating chevron
  modalWidgets.drawGlobeIcon(x + 20, y + h * 0.5, 14, C.astroGold, 0.95)
  lg.setFont(theme.font("cinzel", 11.5))
  lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 1)
  lg.print(theme.utf8Upper(tostring(curObj and curObj.label or "PORTUGUÊS")), x + 36, y + (h - 14) * 0.5)

  -- Right short badge + chevron
  local shortTxt = theme.utf8Upper(tostring(curObj and curObj.short or "PT"))
  local bw = 30
  local bx = x + w - 58
  lg.setColor(0.18, 0.14, 0.06, 0.92)
  lg.rectangle("fill", bx, y + (h - 20) * 0.5, bw, 20, 4, 4)
  lg.setColor(0.92, 0.76, 0.36, 0.65)
  lg.setLineWidth(1.0)
  lg.rectangle("line", bx, y + (h - 20) * 0.5, bw, 20, 4, 4)
  lg.setFont(theme.font("mono", 9.5))
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.printf(shortTxt, bx, y + (h - 12) * 0.5, bw, "center")

  -- Vector chevron (rotates 180° when open)
  local chX, chY = x + w - 16, y + h * 0.5
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.95)
  lg.setLineWidth(1.6)
  if langDropdownOpen then
    lg.line(chX - 4.5, chY + 2.5, chX, chY - 2.5, chX + 4.5, chY + 2.5)
  else
    lg.line(chX - 4.5, chY - 2.5, chX, chY + 2.5, chX + 4.5, chY - 2.5)
  end

  -- Expanded floating menu (4 options)
  if langDropdownOpen then
    local menuY = y + h + 4
    local itemH = 34
    local menuH = #langs * itemH + 8
    -- Draw on top of bottom border safely (if near bottom, pop upward!)
    if menuY + menuH > lg.getHeight() - 62 then
      menuY = y - menuH - 4
    end
    lg.setColor(0.04, 0.05, 0.09, 0.98)
    lg.rectangle("fill", x, menuY, w, menuH, 8, 8)
    lg.setColor(0.92, 0.76, 0.36, 0.85)
    lg.setLineWidth(1.2)
    lg.rectangle("line", x, menuY, w, menuH, 8, 8)
    for idx, l in ipairs(langs) do
      local iy = menuY + 4 + (idx - 1) * itemH
      local sel = (curLang == l.code)
      local ihit = widgets.registerRect(idPrefix .. "_lang_opt_" .. l.code, x + 4, iy, w - 8, itemH, function()
        i18n.setLanguage(l.code)
        progression.setSetting("language", l.code)
        langDropdownOpen = false
      end)
      if sel or ihit.hovered then
        lg.setColor(sel and 0.16 or 0.09, sel and 0.14 or 0.11, sel and 0.06 or 0.17, 0.95)
        lg.rectangle("fill", x + 4, iy, w - 8, itemH, 5, 5)
      end
      lg.setFont(theme.font("cinzel", 10.5))
      lg.setColor(sel and C.astroGold[1] or C.textPrimary[1], sel and C.astroGold[2] or C.textPrimary[2], sel and C.astroGold[3] or C.textPrimary[3], 1)
      lg.print(theme.utf8Upper(tostring(l.label)), x + 16, iy + 10)
      lg.setFont(theme.font("mono", 9.5))
      lg.setColor(sel and C.astroGold[1] or C.textMuted[1], sel and C.astroGold[2] or C.textMuted[2], sel and C.astroGold[3] or C.textMuted[3], 0.95)
      lg.printf(theme.utf8Upper(tostring(l.short)), x + 16, iy + 11, w - 32, "right")
    end
  end
end

local function drawSettingsGrid(bx, by, bw, bh, isMobile, viewW, viewH)
  local lg = love.graphics
  local C = theme.C
  local settings = progression.getSettings()
  local curVol = audio.getVolume()
  local isMuted = audio.isMuted()
  local joyMode = input.getJoystickMode()
  local rw, rh, scaleF = graphicsQuality.getRenderDimensions(viewW, viewH)
  local renderTxt = i18n.t("match.settings.rendering", {
    width = rw,
    height = rh,
    scale = string.format("%.2f", scaleF):gsub("%.", ","),
  })

  local curVis = graphicsQuality.getVisualQuality()
  local curRes = graphicsQuality.getResolution()
  local visTipKey = (curVis == "low") and "match.settings.qualityLowTip"
    or ((curVis == "high") and "match.settings.qualityHighTip" or "match.settings.qualityMediumTip")
  local visTipTxt = i18n.t(visTipKey)

  if isMobile then
    local contentH = 372
    local cardH = min(bh, contentH + 20)
    lg.setColor(0.035, 0.048, 0.085, 0.92)
    lg.rectangle("fill", bx, by, bw, cardH, 12, 12)
    lg.setColor(0.24, 0.32, 0.44, 0.55)
    lg.setLineWidth(1.0)
    lg.rectangle("line", bx, by, bw, cardH, 12, 12)

    boundsSettings = { x = bx, y = by, w = bw, h = cardH }
    maxScrollSettings = max(0, contentH - (cardH - 20))
    scrollSettings = max(0, min(scrollSettings, maxScrollSettings))

    local useScissor = (maxScrollSettings > 2 and not langDropdownOpen)
    local prevSx, prevSy, prevSw, prevSh
    if useScissor then
      prevSx, prevSy, prevSw, prevSh = lg.getScissor()
      lg.setScissor(bx + 2, by + 6, bw - 4, cardH - 12)
    end

    local pad = 10
    local innerW = bw - pad * 2
    local py = by + 10 - (useScissor and scrollSettings or 0)

    -- 1. Volume Card
    lg.setColor(0.045, 0.06, 0.105, 0.94)
    lg.rectangle("fill", bx + pad, py, innerW, 62, 8, 8)
    lg.setColor(0.24, 0.30, 0.42, 0.5)
    lg.rectangle("line", bx + pad, py, innerW, 62, 8, 8)
    modalWidgets.drawSpeakerIcon(bx + pad + 16, py + 18, 13, C.cyan, 0.95)
    lg.setFont(theme.font("cinzel", 10.5))
    lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 1)
    lg.print(theme.utf8Upper(i18n.t("match.settings.volume")), bx + pad + 30, py + 11)
    lg.setFont(theme.font("outfit", 11))
    lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 1)
    lg.printf(isMuted and "MUDO" or (floor(curVol * 100 + 0.5) .. "%"), bx + pad, py + 11, innerW - 12, "right")
    widgets.drawSlider("pause_vol_m", bx + pad + 12, py + 32, innerW - 24, 22, curVol, 0, 1, function(v)
      audio.setVolume(v)
      progression.setSetting("volume", v, true)
    end, C.cyan, function() progression.flush() end)
    py = py + 68

    -- 2. Graphics Quality Card (Baixo / Médio / Alto)
    lg.setColor(0.045, 0.06, 0.105, 0.94)
    lg.rectangle("fill", bx + pad, py, innerW, 88, 8, 8)
    lg.setColor(0.24, 0.30, 0.42, 0.5)
    lg.rectangle("line", bx + pad, py, innerW, 88, 8, 8)
    lg.setFont(theme.font("cinzel", 10))
    lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
    lg.print(theme.utf8Upper(i18n.t("match.settings.quality")), bx + pad + 12, py + 10)
    local vOpts = {
      { id = "low",    lbl = theme.utf8Upper(i18n.t("match.settings.qualityLow")) },
      { id = "medium", lbl = theme.utf8Upper(i18n.t("match.settings.qualityMedium")) },
      { id = "high",   lbl = theme.utf8Upper(i18n.t("match.settings.qualityHigh")) },
    }
    local vGap = 4
    local vw = (innerW - 20 - vGap * 2) / 3
    for idx, vo in ipairs(vOpts) do
      local active = (curVis == vo.id)
      drawCyanTab("pm_v_" .. vo.id, bx + pad + 10 + (idx - 1) * (vw + vGap), py + 30, vw, 32, vo.lbl, active, 9, function()
        graphicsQuality.setVisualQuality(vo.id)
        progression.setSetting("visualQuality", vo.id)
      end)
    end
    lg.setFont(theme.font("outfit", 8.5))
    lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.92)
    lg.printf(visTipTxt, bx + pad + 8, py + 66, innerW - 16, "center")
    py = py + 94

    -- 3. Resolution Card + live DPR line
    lg.setColor(0.045, 0.06, 0.105, 0.94)
    lg.rectangle("fill", bx + pad, py, innerW, 86, 8, 8)
    lg.setColor(0.24, 0.30, 0.42, 0.5)
    lg.rectangle("line", bx + pad, py, innerW, 86, 8, 8)
    lg.setFont(theme.font("cinzel", 10))
    lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 1)
    lg.print(theme.utf8Upper(i18n.t("match.settings.resolution")), bx + pad + 12, py + 10)
    local qOpts = {
      { id = "performance", lbl = theme.utf8Upper(i18n.t("match.settings.performance")) },
      { id = "native",      lbl = theme.utf8Upper(i18n.t("match.settings.native")) },
      { id = "high",        lbl = theme.utf8Upper(i18n.t("match.settings.high")) },
    }
    local qGap = 4
    local qw = (innerW - 20 - qGap * 2) / 3
    for idx, qo in ipairs(qOpts) do
      local active = (curRes == qo.id)
      drawCyanTab("pm_q_" .. qo.id, bx + pad + 10 + (idx - 1) * (qw + qGap), py + 30, qw, 32, qo.lbl, active, 8, function()
        graphicsQuality.setResolution(qo.id)
        progression.setSetting("graphicsQuality", qo.id)
      end)
    end
    lg.setFont(theme.font("outfit", 8.8))
    lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.92)
    lg.printf(renderTxt, bx + pad + 8, py + 66, innerW - 16, "center")
    py = py + 92

    -- 4. Joystick Card
    lg.setColor(0.045, 0.06, 0.105, 0.94)
    lg.rectangle("fill", bx + pad, py, innerW, 70, 8, 8)
    lg.setColor(0.24, 0.30, 0.42, 0.5)
    lg.rectangle("line", bx + pad, py, innerW, 70, 8, 8)
    lg.setFont(theme.font("cinzel", 10))
    lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 1)
    lg.print(theme.utf8Upper(i18n.t("match.settings.joystick")), bx + pad + 12, py + 10)
    lg.setFont(theme.font("cinzel", 9))
    lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 1)
    lg.printf(theme.utf8Upper(i18n.t("match.settings." .. (joyMode == "dynamic" and "dynamic" or "floating"))), bx + pad, py + 10, innerW - 12, "right")
    local jGap = 6
    local jw = (innerW - 20 - jGap) * 0.5
    drawCyanTab("pm_joy_float", bx + pad + 10, py + 30, jw, 32, modalWidgets.upperPt(i18n.t("match.settings.floating")), (joyMode == "floating"), 9.5, function()
      input.setJoystickMode("floating")
      progression.setSetting("joystickMode", "floating")
    end)
    drawCyanTab("pm_joy_dyn", bx + pad + 10 + jw + jGap, py + 30, jw, 32, modalWidgets.upperPt(i18n.t("match.settings.dynamic")), (joyMode == "dynamic"), 9.5, function()
      input.setJoystickMode("dynamic")
      progression.setSetting("joystickMode", "dynamic")
    end)
    py = py + 76

    -- 5. Gothic Language Dropdown (drawn last so floating menu overlays cards cleanly)
    drawLanguageDropdown(bx + pad, py, innerW, 42, "pm")

    if useScissor then
      if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
      drawScrollbar(bx + bw - 6, by + 10, cardH - 20, scrollSettings, maxScrollSettings, C.cyan)
    end
    return
  end

  -- Desktop 3-column Settings Grid
  maxScrollSettings = 0
  local colW = (bw - 28) / 3
  local c1x, c2x, c3x = bx, bx + colW + 14, bx + (colW + 14) * 2

  -- Col 1: Audio & Immersion
  theme.drawRoundedPanel(c1x, by, colW, bh, 12, { 0.04, 0.058, 0.105, 0.94 }, { 0, 0.96, 0.83, 0.34 }, 1.2, { gradient = "obsidian", shadow = { dy = 6, alpha = 0.55 }, insetHighlight = 0.14 })
  lg.setFont(theme.font("cinzel", 12))
  lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 1)
  lg.print(theme.utf8Upper(i18n.t("match.pause.audio")), c1x + 18, by + 16)
  lg.setFont(theme.font("outfit", 12))
  lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 1)
  lg.print(i18n.t("match.settings.volume") .. ": " .. (isMuted and "MUDO" or (floor(curVol * 100 + 0.5) .. "%")), c1x + 18, by + 54)
  widgets.drawSlider("pause_vol_d", c1x + 18, by + 80, colW - 36, 26, curVol, 0, 1, function(v)
    audio.setVolume(v)
    progression.setSetting("volume", v, true)
  end, C.cyan, function() progression.flush() end)
  widgets.drawButton("pause_mute_d", c1x + 18, by + 122, colW - 36, 36, isMuted and "REATIVAR ÁUDIO" or "SILENCIAR ÁUDIO", isMuted and "crimson" or "ghost", function()
    local m = audio.toggleMute()
    progression.setSetting("muted", m)
  end, { fontSize = 10.5 })
  theme.drawWrappedText(i18n.t("match.settings.audioTip"), c1x + 18, by + 178, colW - 36, theme.font("outfit", 11), C.textMuted, "left", 4)

  -- Col 2: Visual Quality + Resolution + Joystick
  theme.drawRoundedPanel(c2x, by, colW, bh, 12, { 0.04, 0.058, 0.105, 0.94 }, { 1, 0.82, 0.4, 0.34 }, 1.2, { gradient = "obsidian", shadow = { dy = 6, alpha = 0.55 }, insetHighlight = 0.14 })
  lg.setFont(theme.font("cinzel", 12))
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(theme.utf8Upper(i18n.t("match.pause.video")), c2x + 18, by + 16)

  -- Block 1: Visual Quality (Baixo / Médio / Alto)
  lg.setFont(theme.font("cinzel", 10))
  lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 1)
  lg.print(theme.utf8Upper(i18n.t("match.settings.quality")), c2x + 18, by + 44)
  local vOpts = {
    { id = "low",    lbl = theme.utf8Upper(i18n.t("match.settings.qualityLow")) },
    { id = "medium", lbl = theme.utf8Upper(i18n.t("match.settings.qualityMedium")) },
    { id = "high",   lbl = theme.utf8Upper(i18n.t("match.settings.qualityHigh")) },
  }
  local gap3 = 6
  local bw3 = (colW - 36 - gap3 * 2) / 3
  for idx, vo in ipairs(vOpts) do
    drawCyanTab("pv_" .. vo.id, c2x + 18 + (idx - 1) * (bw3 + gap3), by + 64, bw3, 34, vo.lbl, (curVis == vo.id), 9.5, function()
      graphicsQuality.setVisualQuality(vo.id)
      progression.setSetting("visualQuality", vo.id)
    end)
  end
  theme.drawWrappedText(visTipTxt, c2x + 18, by + 104, colW - 36, theme.font("outfit", 10), C.textMuted, "center", 2)

  -- Divider 1
  lg.setColor(1, 1, 1, 0.08)
  lg.setLineWidth(1.0)
  lg.line(c2x + 18, by + 144, c2x + colW - 18, by + 144)

  -- Block 2: Display Resolution
  lg.setFont(theme.font("cinzel", 10))
  lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 1)
  lg.print(theme.utf8Upper(i18n.t("match.settings.resolution")), c2x + 18, by + 154)
  local qOpts = {
    { id = "performance", lbl = theme.utf8Upper(i18n.t("match.settings.performance")) },
    { id = "native",      lbl = theme.utf8Upper(i18n.t("match.settings.native")) },
    { id = "high",        lbl = theme.utf8Upper(i18n.t("match.settings.high")) },
  }
  for idx, qo in ipairs(qOpts) do
    drawCyanTab("pq_" .. qo.id, c2x + 18 + (idx - 1) * (bw3 + gap3), by + 174, bw3, 34, qo.lbl, (curRes == qo.id), 8.5, function()
      graphicsQuality.setResolution(qo.id)
      progression.setSetting("graphicsQuality", qo.id)
    end)
  end
  lg.setFont(theme.font("outfit", 10))
  lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.92)
  lg.printf(renderTxt, c2x + 18, by + 214, colW - 36, "center")

  -- Divider 2
  lg.setColor(1, 1, 1, 0.08)
  lg.setLineWidth(1.0)
  lg.line(c2x + 18, by + 238, c2x + colW - 18, by + 238)

  -- Block 3: Joystick Mode
  lg.setFont(theme.font("cinzel", 10))
  lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 1)
  lg.print(theme.utf8Upper(i18n.t("match.settings.joystick")), c2x + 18, by + 248)
  local jw = (colW - 44) * 0.5
  drawCyanTab("pd_joy_float", c2x + 18, by + 268, jw, 34, modalWidgets.upperPt(i18n.t("match.settings.floating")), (joyMode == "floating"), 10, function()
    input.setJoystickMode("floating")
    progression.setSetting("joystickMode", "floating")
  end)
  drawCyanTab("pd_joy_dyn", c2x + 26 + jw, by + 268, jw, 34, modalWidgets.upperPt(i18n.t("match.settings.dynamic")), (joyMode == "dynamic"), 10, function()
    input.setJoystickMode("dynamic")
    progression.setSetting("joystickMode", "dynamic")
  end)

  -- Col 3: Language Dropdown & Keyboard Keycaps
  theme.drawRoundedPanel(c3x, by, colW, bh, 12, { 0.04, 0.058, 0.105, 0.94 }, { 0.66, 0.33, 0.97, 0.36 }, 1.2, { gradient = "obsidian", shadow = { dy = 6, alpha = 0.55 }, insetHighlight = 0.14 })
  lg.setFont(theme.font("cinzel", 12))
  lg.setColor(C.amethystLight[1], C.amethystLight[2], C.amethystLight[3], 1)
  lg.print(theme.utf8Upper(i18n.t("match.pause.controls")), c3x + 18, by + 16)
  drawLanguageDropdown(c3x + 18, by + 50, colW - 36, 44, "pd")

  lg.setFont(theme.font("cinzel", 11))
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 1)
  lg.print(theme.utf8Upper(i18n.t("match.pause.keyGuideTitle")), c3x + 18, by + 124)
  local keys = {
    { k = "WASD", d = i18n.t("match.pause.move") },
    { k = "ESPAÇO", d = i18n.t("match.pause.action") },
    { k = "ESC / P", d = i18n.t("match.pause.resume") },
    { k = "R", d = i18n.t("match.upgrade.reroll") },
    { k = "F3", d = "Telemetria FPS" },
  }
  local fKey = theme.font("mono", 9.5)
  local fDesc = theme.font("outfit", 11)
  for idx, row in ipairs(keys) do
    local ky = by + 150 + (idx - 1) * 32
    local kw = modalWidgets.drawKeycap(c3x + 18, ky, row.k, fKey, 1)
    lg.setFont(fDesc)
    lg.setColor(C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], 0.95)
    lg.print(row.d, c3x + 28 + kw, ky + 4)
  end
end

function M.draw(world, player, playerMod, viewW, viewH, onResume, onAbandon)
  if not world or not world.isPaused then return end
  local lg = love.graphics
  local C = theme.C
  local isMobile = (viewW < 760)
  local eq = playerMod.getPauseEquipment(player)

  boundsArsenal = nil
  boundsSynergies = nil
  boundsSettings = nil

  -- Offscreen-cached atmospheric backdrop (lets blur_stasis.glsl show through)
  modalWidgets.drawModalBackdrop(viewW, viewH, "pause")

  local hAlpha, hDy = modalWidgets.cascade(openTime, 0.0, 0.34, 12)
  local pad = isMobile and 12 or 26
  local boxW = min(1228, viewW - pad * 2)
  local boxX = (viewW - boxW) * 0.5
  local curY = (isMobile and 16 or 24) + hDy

  -- Stasis Sigil (57px on Mobile AND 64px on Desktop!)
  local sigilSz = isMobile and 57 or 64
  modalWidgets.drawPauseSigil(viewW * 0.5, curY + sigilSz * 0.5, sigilSz, clock, hAlpha)
  curY = curY + sigilSz + (isMobile and 4 or 8)

  -- Title + Subtitle
  if not isMobile then
    local topTag = world.bossMode and i18n.t("match.pause.boss"):upper() or i18n.t("match.pause.wave", { number = world.waveLevel or 1 }):upper()
    lg.setFont(theme.font("cinzel", 10))
    lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.92 * hAlpha)
    lg.printf(topTag, boxX, curY, boxW, "center")
    curY = curY + 16
  end
  theme.drawShadowedText(i18n.t("match.pause.title"):upper(), boxX, curY, boxW, theme.font("deco", isMobile and 20 or 28, 900), { 1.0, 0.98, 0.94, hAlpha }, "center", {
    preset = "cyanTitle", glowColor = C.cyan, tracking = 1.2
  })
  curY = curY + (isMobile and 25 or 34)
  if not isMobile then
    lg.setFont(theme.font("outfit", 11))
    lg.setColor(C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], 0.85 * hAlpha)
    lg.printf(i18n.t("match.pause.sub"), boxX, curY, boxW, "center")
    curY = curY + 18
  end

  -- Meta Chips Row (TEMPO, ONDA, GOLD)
  local timeStr = theme.formatClock(world.seconds or 0)
  local waveStr = tostring(world.waveLevel or 1)
  local goldStr = i18n.formatNumber((progression.getGold() or 0) + (world.goldEarned or 0))
  local fMeta = theme.font("outfit", 11)
  local fMetaLbl = theme.font("cinzel", 8.5)
  local c1W = fMetaLbl:getWidth("TEMPO") + fMeta:getWidth(timeStr) + 28
  local c2W = fMetaLbl:getWidth("ONDA") + fMeta:getWidth(waveStr) + 28
  local c3W = 20 + fMeta:getWidth(goldStr) + 18
  local mGap = 8
  local mx = viewW * 0.5 - (c1W + c2W + c3W + mGap * 2) * 0.5
  local mh = 22
  local function metaChip(x, w, lbl, val, col)
    lg.setColor(0.05, 0.07, 0.12, 0.92 * hAlpha)
    lg.rectangle("fill", x, curY, w, mh, 5, 5)
    lg.setColor(0.28, 0.36, 0.48, 0.55 * hAlpha)
    lg.rectangle("line", x, curY, w, mh, 5, 5)
    if lbl ~= "" then
      lg.setFont(fMetaLbl); lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], hAlpha)
      lg.print(lbl, x + 10, curY + 6)
      lg.setFont(fMeta); lg.setColor(col[1], col[2], col[3], hAlpha)
      lg.print(val, x + 16 + fMetaLbl:getWidth(lbl), curY + 4)
    else
      icons.drawUi("soul_coin", x + 14, curY + mh * 0.5, 13, C.astroGold[1], C.astroGold[2], C.astroGold[3], hAlpha)
      lg.setFont(fMeta); lg.setColor(col[1], col[2], col[3], hAlpha)
      lg.print(val, x + 26, curY + 4)
    end
  end
  metaChip(mx, c1W, "TEMPO", timeStr, C.cyan); mx = mx + c1W + mGap
  metaChip(mx, c2W, "ONDA", waveStr, C.textPrimary); mx = mx + c2W + mGap
  metaChip(mx, c3W, "", goldStr, C.astroGold)
  curY = curY + mh + 10

  -- Navigation Tabs
  if isMobile then
    if activeTab ~= "equip" and activeTab ~= "synergies" and activeTab ~= "settings" then
      activeTab = "equip"
    end
    local tw = (boxW - 12) / 3
    drawCyanTab("pt_eq", boxX, curY, tw, 32, modalWidgets.upperPt(i18n.t("match.pause.equipment")), activeTab == "equip", 9.5, function() activeTab = "equip"; langDropdownOpen = false end)
    drawCyanTab("pt_syn", boxX + tw + 6, curY, tw, 32, modalWidgets.upperPt(i18n.t("match.pause.synergies")), activeTab == "synergies", 9.5, function() activeTab = "synergies"; langDropdownOpen = false end)
    drawCyanTab("pt_set", boxX + (tw + 6) * 2, curY, tw, 32, modalWidgets.upperPt(i18n.t("match.pause.settings")), activeTab == "settings", 9.5, function() activeTab = "settings"; langDropdownOpen = false end)
    curY = curY + 40
    -- Persistent Mobile Hero + 4-stat strip ABOVE tab body!
    local stripH = drawMobileHeroStrip(boxX, curY, boxW, player, playerMod)
    curY = curY + stripH + 10
  else
    if activeTab ~= "battle" and activeTab ~= "settings" then activeTab = "battle" end
    local tw1, tw2 = 216, 128
    local sx = viewW * 0.5 - (tw1 + tw2 + 12) * 0.5
    drawCyanTab("pt_bat", sx, curY, tw1, 34, modalWidgets.upperPt(i18n.t("match.pause.battle")), activeTab == "battle", 10.5, function() activeTab = "battle"; langDropdownOpen = false end)
    drawCyanTab("pt_set", sx + tw1 + 12, curY, tw2, 34, modalWidgets.upperPt(i18n.t("match.pause.settings")), activeTab == "settings", 10.5, function() activeTab = "settings"; langDropdownOpen = false end)
    curY = curY + 48
  end

  local footerH = isMobile and 58 or 66
  local bodyH = max(200, viewH - curY - footerH - 8)

  if activeTab == "settings" then
    drawSettingsGrid(boxX, curY, boxW, bodyH, isMobile, viewW, viewH)
  elseif isMobile then
    if activeTab == "equip" then
      lg.setColor(0.035, 0.048, 0.085, 0.92)
      lg.rectangle("fill", boxX, curY, boxW, bodyH, 12, 12)
      lg.setColor(0, 0.96, 0.83, 0.30)
      lg.rectangle("line", boxX, curY, boxW, bodyH, 12, 12)
      boundsArsenal = { x = boxX, y = curY, w = boxW, h = bodyH }
      local innerH = #eq.weapons * 52 + (#eq.passives > 0 and (24 + #eq.passives * 36) or 0) + 16
      maxScrollArsenal = max(0, innerH - (bodyH - 20))
      scrollArsenal = min(scrollArsenal, maxScrollArsenal)
      lg.setScissor(boxX + 4, curY + 8, boxW - 8, bodyH - 16)
      local ey = curY + 12 - scrollArsenal
      for _, wItem in ipairs(eq.weapons) do
        drawWeaponCard(boxX + 12, ey, boxW - 24, 46, wItem, true)
        ey = ey + 52
      end
      if #eq.passives > 0 then
        lg.setFont(theme.font("cinzel", 9.5))
        lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.95)
        lg.print(i18n.t("match.pause.passives"):upper(), boxX + 14, ey + 4)
        ey = ey + 20
        for _, ps in ipairs(eq.passives) do
          lg.setColor(0.045, 0.065, 0.115, 0.92)
          lg.rectangle("fill", boxX + 12, ey, boxW - 24, 30, 6, 6)
          lg.setColor(0.26, 0.34, 0.46, 0.50)
          lg.rectangle("line", boxX + 12, ey, boxW - 24, 30, 6, 6)
          lg.setFont(theme.font("outfit", 10.5))
          lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 1)
          lg.print(i18n.t("items." .. ps.id .. ".name") .. ": " .. tostring(ps.detail) .. " (Nv. " .. tostring(ps.count) .. ")", boxX + 22, ey + 8)
          ey = ey + 36
        end
      end
      lg.setScissor()
      drawScrollbar(boxX + boxW - 8, curY + 10, bodyH - 20, scrollArsenal, maxScrollArsenal, C.cyan)
    else
      lg.setColor(0.035, 0.048, 0.085, 0.92)
      lg.rectangle("fill", boxX, curY, boxW, bodyH, 12, 12)
      lg.setColor(0, 0.96, 0.83, 0.30)
      lg.rectangle("line", boxX, curY, boxW, bodyH, 12, 12)
      boundsSynergies = { x = boxX, y = curY, w = boxW, h = bodyH }
      local innerH = #eq.synergies * 46 + 16
      maxScrollSynergies = max(0, innerH - (bodyH - 20))
      scrollSynergies = min(scrollSynergies, maxScrollSynergies)
      lg.setScissor(boxX + 4, curY + 8, boxW - 8, bodyH - 16)
      local sy = curY + 12 - scrollSynergies
      for _, syn in ipairs(eq.synergies) do
        drawSynergyRow(boxX + 12, sy, boxW - 24, 40, syn)
        sy = sy + 46
      end
      lg.setScissor()
      drawScrollbar(boxX + boxW - 8, curY + 10, bodyH - 20, scrollSynergies, maxScrollSynergies, C.cyan)
    end
  else
    -- DESKTOP 3-COLUMN BENTO (3-stage cascade)
    local c1W = floor(boxW * 0.285)
    local c2W = floor(boxW * 0.39)
    local c3W = boxW - c1W - c2W - 28
    local c1X, c2X, c3X = boxX, boxX + c1W + 14, boxX + c1W + c2W + 28

    -- Pillar 1: Archetype & Biometrics
    local p1A, p1Dy = modalWidgets.cascade(openTime, 0.06, 0.34, 14)
    local p1Y = curY + p1Dy
    local hk = player.characterKey or "KNIGHT"
    local hr, hg, hb = theme.hexToRgb(theme.HERO_COLORS[hk] or "#00f5d4", 1)
    theme.drawRoundedPanel(c1X, p1Y, c1W, bodyH, 12, { 0.035, 0.050, 0.092, 0.94 * p1A }, { 0, 0.96, 0.83, 0.32 * p1A }, 1.2, { gradient = "obsidian", shadow = { dy = 6, alpha = 0.55 }, insetHighlight = 0.14 })
    lg.setFont(theme.font("cinzel", 11))
    lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.95 * p1A)
    lg.print(i18n.t("match.pause.biometrics"):upper(), c1X + 16, p1Y + 14)
    -- Right hero title pill (e.g. O PALADINO)
    local hTitle = i18n.t("heroes." .. hk .. ".title"):upper()
    local fHt = theme.font("cinzel", 8.5)
    lg.setFont(fHt)
    local htw = fHt:getWidth(hTitle) + 18
    lg.setColor(0.18, 0.14, 0.05, 0.92 * p1A)
    lg.rectangle("fill", c1X + c1W - htw - 14, p1Y + 11, htw, 20, 4, 4)
    lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.65 * p1A)
    lg.rectangle("line", c1X + c1W - htw - 14, p1Y + 11, htw, 20, 4, 4)
    lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], p1A)
    lg.printf(hTitle, c1X + c1W - htw - 14, p1Y + 16, htw, "center")

    -- Hero Identity Card w/ vectorIcons.drawHeroEmblem + HP Bar
    local idY = p1Y + 42
    lg.setColor(0.04, 0.06, 0.11, 0.92 * p1A)
    lg.rectangle("fill", c1X + 14, idY, c1W - 28, 72, 8, 8)
    lg.setColor(hr, hg, hb, 0.35 * p1A)
    lg.rectangle("line", c1X + 14, idY, c1W - 28, 72, 8, 8)
    lg.setColor(0.02, 0.08, 0.11, 0.95 * p1A)
    lg.rectangle("fill", c1X + 26, idY + 12, 46, 46, 8, 8)
    lg.setColor(hr, hg, hb, 0.8 * p1A)
    lg.rectangle("line", c1X + 26, idY + 12, 46, 46, 8, 8)
    vectorIcons.drawHeroEmblem(hk, c1X + 49, idY + 35, 28, { hr, hg, hb }, p1A)
    lg.setFont(theme.font("cinzel", 14))
    lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], p1A)
    lg.print(modalWidgets.upperPt(modalWidgets.resolveHeroDisplayName(hk, playerMod)), c1X + 82, idY + 12)
    lg.setFont(theme.font("outfit", 11))
    lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], p1A)
    lg.print(i18n.t("match.pause.level", { number = player.level or 1 }), c1X + 82, idY + 31)
    local hpRat = max(0, min(1, (player.hp or 0) / max(1, player.maxHp or 1)))
    local hpTxt = floor(player.hp or 0) .. " / " .. floor(player.maxHp or 0) .. " HP"
    local hpW = c1W - 110 - 68
    lg.setColor(0.10, 0.05, 0.07, 0.95 * p1A)
    lg.rectangle("fill", c1X + 82, idY + 51, max(40, hpW), 6, 3, 3)
    lg.setColor(0.92, 0.28, 0.34, 0.96 * p1A)
    lg.rectangle("fill", c1X + 82, idY + 51, max(40, hpW) * hpRat, 6, 3, 3)
    lg.setFont(theme.font("outfit", 9.5))
    lg.setColor(C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], p1A)
    lg.printf(hpTxt, c1X + 82, idY + 47, c1W - 108, "right")

    -- Combat Parameters 2x3 grid
    lg.setFont(theme.font("cinzel", 9.5))
    lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.92 * p1A)
    lg.printf(i18n.t("match.pause.combat"):upper(), c1X + 14, idY + 84, c1W - 28, "center")

    local dmgPct = computeDmgBonusPct(player)
    local cdStr = (player.weapons and player.weapons[1]) and string.format("%.1f s", (player.weapons[1].cooldown or 30) / 60):gsub("%.", ",") or string.format("%.1f s", (player.skillMaxCd or 420) / 60):gsub("%.", ",")
    local totalSouls = (progression.getGold() or 0) + (world.goldEarned or 0)
    local stats = {
      { lbl = i18n.t("match.stat.damage"), val = tostring(player.damage or 0), sub = "(+" .. dmgPct .. "%)", col = C.crimsonBright, icon = "damage" },
      { lbl = i18n.t("match.stat.crit"),   val = tostring(floor((player.critChance or 0) * 100 + 0.5)) .. "%", col = C.astroGold, icon = "crit" },
      { lbl = i18n.t("match.stat.speed"),  val = string.format("%.1f", player.baseSpeed or 3.2), col = C.cyan, icon = "boot" },
      { lbl = "RECARGA",                   val = cdStr, col = C.textPrimary, icon = "cooldown" },
      { lbl = i18n.t("match.stat.magnet"), val = tostring(floor(player.magnet or 85)) .. "px", col = C.textPrimary, icon = "magnet" },
      { lbl = i18n.t("match.stat.souls"),  val = i18n.formatNumber(totalSouls), col = C.astroGold, icon = "soul_coin" },
    }
    local sw = (c1W - 36) * 0.5
    local sh = 54
    for idx, st in ipairs(stats) do
      local ci = (idx - 1) % 2
      local ri = floor((idx - 1) / 2)
      local sx = c1X + 14 + ci * (sw + 8)
      local sy = idY + 104 + ri * (sh + 8)
      lg.setColor(0.04, 0.058, 0.105, 0.92 * p1A)
      lg.rectangle("fill", sx, sy, sw, sh, 7, 7)
      lg.setColor(0.24, 0.30, 0.42, 0.52 * p1A)
      lg.rectangle("line", sx, sy, sw, sh, 7, 7)
      icons.drawUi(st.icon, sx + 14, sy + 16, 12, st.col[1], st.col[2], st.col[3], 0.9 * p1A)
      lg.setFont(theme.font("cinzel", 8.5))
      lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.95 * p1A)
      lg.print(st.lbl:upper(), sx + 25, sy + 10)
      lg.setFont(theme.font("outfit", 14))
      lg.setColor(st.col[1], st.col[2], st.col[3], p1A)
      lg.print(st.val, sx + 12, sy + 28)
      if st.sub then
        lg.setFont(theme.font("outfit", 10))
        lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.9 * p1A)
        lg.print(st.sub, sx + 15 + theme.font("outfit", 14):getWidth(st.val), sy + 32)
      end
    end

    -- Pillar 2: Equipped Arsenal (SCROLLABLE Weapons + Passives + Pacts)
    local p2A, p2Dy = modalWidgets.cascade(openTime, 0.12, 0.34, 14)
    local p2Y = curY + p2Dy
    theme.drawRoundedPanel(c2X, p2Y, c2W, bodyH, 12, { 0.035, 0.050, 0.092, 0.94 * p2A }, { 0, 0.96, 0.83, 0.32 * p2A }, 1.2, { gradient = "obsidian", shadow = { dy = 6, alpha = 0.55 }, insetHighlight = 0.14 })
    lg.setFont(theme.font("cinzel", 11))
    lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.95 * p2A)
    lg.print(i18n.t("match.pause.arsenal"):upper(), c2X + 16, p2Y + 14)
    local wCount = #eq.weapons
    local wcTxt = (wCount == 1) and i18n.t("match.pause.weapons.one", { count = wCount }) or i18n.t("match.pause.weapons.other", { count = wCount })
    local fWc = theme.font("cinzel", 8.5)
    lg.setFont(fWc)
    local wcW = fWc:getWidth(wcTxt) + 16
    lg.setColor(0.03, 0.14, 0.18, 0.90 * p2A)
    lg.rectangle("fill", c2X + c2W - wcW - 14, p2Y + 11, wcW, 20, 4, 4)
    lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.6 * p2A)
    lg.rectangle("line", c2X + c2W - wcW - 14, p2Y + 11, wcW, 20, 4, 4)
    lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], p2A)
    lg.printf(wcTxt, c2X + c2W - wcW - 14, p2Y + 16, wcW, "center")

    local scTop2 = p2Y + 42
    local scH2 = bodyH - 54
    boundsArsenal = { x = c2X, y = scTop2, w = c2W, h = scH2 }
    local contentH2 = #eq.weapons * 52
      + (#eq.passives > 0 and (26 + #eq.passives * 46) or 0)
      + (#eq.pacts > 0 and (26 + #eq.pacts * 44) or 0)
    maxScrollArsenal = max(0, contentH2 - scH2)
    scrollArsenal = min(scrollArsenal, maxScrollArsenal)

    local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
    lg.setScissor(c2X + 4, scTop2, c2W - 8, scH2)
    local ey = scTop2 - scrollArsenal
    for _, wItem in ipairs(eq.weapons) do
      drawWeaponCard(c2X + 14, ey, c2W - 28 - (maxScrollArsenal > 2 and 8 or 0), 46, wItem, false)
      ey = ey + 52
    end
    if #eq.passives > 0 then
      lg.setFont(theme.font("cinzel", 9.5))
      lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.92 * p2A)
      lg.printf(i18n.t("match.pause.passives"):upper(), c2X + 14, ey + 6, c2W - 28, "center")
      ey = ey + 24
      for _, ps in ipairs(eq.passives) do
        local rw = c2W - 28 - (maxScrollArsenal > 2 and 8 or 0)
        lg.setColor(0.04, 0.058, 0.105, 0.92 * p2A)
        lg.rectangle("fill", c2X + 14, ey, rw, 40, 7, 7)
        lg.setColor(0.24, 0.30, 0.42, 0.50 * p2A)
        lg.rectangle("line", c2X + 14, ey, rw, 40, 7, 7)
        icons.drawCard(ps.id, c2X + 30, ey + 20, 20, 1, 1, 1, p2A)
        lg.setFont(theme.font("outfit", 10.5))
        lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], p2A)
        lg.print(i18n.t("items." .. ps.id .. ".name") .. ":", c2X + 46, ey + 6)
        lg.setFont(theme.font("outfit", 10.5))
        lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], p2A)
        lg.print(tostring(ps.detail) .. "  (Nv. " .. tostring(ps.count) .. ")", c2X + 46, ey + 21)
        ey = ey + 46
      end
    end
    if #eq.pacts > 0 then
      lg.setFont(theme.font("cinzel", 9.5))
      lg.setColor(C.amethystLight[1], C.amethystLight[2], C.amethystLight[3], 0.95 * p2A)
      lg.printf(i18n.t("match.pause.pacts"):upper(), c2X + 14, ey + 6, c2W - 28, "center")
      ey = ey + 24
      for _, dp in ipairs(eq.pacts) do
        local rw = c2W - 28 - (maxScrollArsenal > 2 and 8 or 0)
        lg.setColor(0.14, 0.05, 0.22, 0.92 * p2A)
        lg.rectangle("fill", c2X + 14, ey, rw, 38, 7, 7)
        lg.setColor(C.amethystLight[1], C.amethystLight[2], C.amethystLight[3], 0.72 * p2A)
        lg.rectangle("line", c2X + 14, ey, rw, 38, 7, 7)
        lg.setFont(theme.font("outfit", 9.5))
        lg.setColor(0.45, 0.95, 0.65, p2A)
        lg.print(i18n.t("upgrades." .. dp.id .. ".title") .. ": " .. i18n.t("upgrades." .. dp.id .. ".bonusText"), c2X + 24, ey + 5)
        lg.setColor(1.0, 0.48, 0.48, p2A)
        lg.print(i18n.t("upgrades." .. dp.id .. ".penaltyText"), c2X + 24, ey + 20)
        ey = ey + 44
      end
    end
    if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
    drawScrollbar(c2X + c2W - 9, scTop2, scH2, scrollArsenal, maxScrollArsenal, C.cyan)

    -- Pillar 3: Synergies Matrix (SCROLLABLE + readyPulse)
    local p3A, p3Dy = modalWidgets.cascade(openTime, 0.18, 0.34, 14)
    local p3Y = curY + p3Dy
    theme.drawRoundedPanel(c3X, p3Y, c3W, bodyH, 12, { 0.035, 0.050, 0.092, 0.94 * p3A }, { 0, 0.96, 0.83, 0.32 * p3A }, 1.2, { gradient = "obsidian", shadow = { dy = 6, alpha = 0.55 }, insetHighlight = 0.14 })
    lg.setFont(theme.font("cinzel", 11))
    lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.95 * p3A)
    lg.print(i18n.t("match.pause.synergies"):upper(), c3X + 16, p3Y + 14)
    local synBadge = i18n.t("match.pause.synergies"):upper()
    local fSb = theme.font("cinzel", 8.5)
    lg.setFont(fSb)
    local sbw = fSb:getWidth(synBadge) + 16
    lg.setColor(0.16, 0.10, 0.24, 0.90 * p3A)
    lg.rectangle("fill", c3X + c3W - sbw - 14, p3Y + 11, sbw, 20, 4, 4)
    lg.setColor(C.amethystLight[1], C.amethystLight[2], C.amethystLight[3], 0.65 * p3A)
    lg.rectangle("line", c3X + c3W - sbw - 14, p3Y + 11, sbw, 20, 4, 4)
    lg.setColor(C.amethystLight[1], C.amethystLight[2], C.amethystLight[3], p3A)
    lg.printf(synBadge, c3X + c3W - sbw - 14, p3Y + 16, sbw, "center")

    local scTop3 = p3Y + 42
    local scH3 = bodyH - 54
    boundsSynergies = { x = c3X, y = scTop3, w = c3W, h = scH3 }
    local contentH3 = #eq.synergies * 44
    maxScrollSynergies = max(0, contentH3 - scH3)
    scrollSynergies = min(scrollSynergies, maxScrollSynergies)

    local psx3, psy3, psw3, psh3 = lg.getScissor()
    lg.setScissor(c3X + 4, scTop3, c3W - 8, scH3)
    local sy = scTop3 - scrollSynergies
    for _, syn in ipairs(eq.synergies) do
      drawSynergyRow(c3X + 12, sy, c3W - 24 - (maxScrollSynergies > 2 and 8 or 0), 38, syn)
      sy = sy + 44
    end
    if psx3 then lg.setScissor(psx3, psy3, psw3, psh3) else lg.setScissor() end
    drawScrollbar(c3X + c3W - 9, scTop3, scH3, scrollSynergies, maxScrollSynergies, C.cyan)
  end

  -- Footer: RESUME BATTLE + LEAVE ARENA
  local footW = isMobile and boxW or min(viewW - 40, 580)
  local footX = (viewW - footW) * 0.5
  local footY = viewH - (isMobile and 54 or 58)
  local resW = floor(footW * (isMobile and 0.58 or 0.58))
  local abW = footW - resW - 10
  widgets.drawButton("pause_resume", footX, footY, resW, 44, modalWidgets.upperPt(i18n.t("match.pause.resume")), "primary_cyan", onResume, {
    shape = "rounded", radius = 8, fontSize = isMobile and 11 or 12, hotkey = (not isMobile) and "ESC" or nil
  })
  widgets.drawButton("pause_abandon", footX + resW + 10, footY, abW, 44, i18n.t("match.pause.abandon"):upper(), "crimson", onAbandon, {
    shape = "rounded", radius = 8, fontSize = isMobile and 10 or 11
  })
end

function M.drawHomeSettings(viewW, viewH)
  if not homeSettingsOpen then return end
  boundsSettings = nil
  local lg = love.graphics
  local C = theme.C
  local isMobile = (viewW < 760)

  widgets.registerBlocker("home_settings_blocker", 0, 0, viewW, viewH, function()
    if langDropdownOpen then
      langDropdownOpen = false
    else
      M.closeHomeSettings()
    end
  end)

  modalWidgets.drawModalBackdrop(viewW, viewH, "pause")

  local padOuter = isMobile and 12 or 24
  local boxW = min(1140, viewW - padOuter * 2)
  local boxH = isMobile and min(viewH - 28, 560) or min(540, viewH - 72)
  local boxX = floor((viewW - boxW) * 0.5)
  local boxY = floor((viewH - boxH) * 0.5)

  -- Inner blocker stops clicks inside panel from closing modal
  widgets.registerBlocker("home_settings_panel", boxX, boxY, boxW, boxH, function()
    if langDropdownOpen then langDropdownOpen = false end
  end)

  local cut = isMobile and 10 or 14
  lg.setColor(0, 0, 0, 0.72)
  theme.drawChamferRect("fill", boxX - 2, boxY + 8, boxW + 4, boxH, cut)
  lg.setColor(0.028, 0.040, 0.078, 0.97)
  theme.drawChamferRect("fill", boxX, boxY, boxW, boxH, cut)
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.48)
  lg.setLineWidth(1.4)
  theme.drawChamferRect("line", boxX, boxY, boxW, boxH, cut)
  lg.setColor(1, 1, 1, 0.08)
  lg.setLineWidth(1.0)
  theme.drawChamferRect("line", boxX + 4, boxY + 4, boxW - 8, boxH - 8, max(4, cut - 3))

  -- Header
  local hdrH = isMobile and 50 or 58
  local iconX = boxX + (isMobile and 26 or 32)
  local hdrCY = boxY + hdrH * 0.5
  vectorIcons.drawNavIcon("settings_gear", iconX, hdrCY, isMobile and 18 or 22, C.astroGold, 0.98)
  local tf = theme.font("deco", isMobile and 15 or 20, 900)
  lg.setFont(tf)
  lg.setColor(1, 0.98, 0.94, 1)
  lg.print(theme.utf8Upper(i18n.t("match.pause.settings")), iconX + (isMobile and 18 or 22), hdrCY - tf:getHeight() * 0.5)

  -- Close X button
  local closeSz = isMobile and 30 or 34
  local closeX = boxX + boxW - closeSz - 16
  local closeY = boxY + floor((hdrH - closeSz) * 0.5)
  local closeHit = widgets.registerRect("home_settings_close", closeX, closeY, closeSz, closeSz, function()
    M.closeHomeSettings()
  end)
  lg.setColor(closeHit.hovered and 0.35 or 0.06, closeHit.hovered and 0.10 or 0.08, closeHit.hovered and 0.12 or 0.14, 0.92)
  theme.drawChamferRect("fill", closeX, closeY, closeSz, closeSz, 6)
  lg.setColor(closeHit.hovered and 1 or C.textMuted[1], closeHit.hovered and 0.45 or C.textMuted[2], closeHit.hovered and 0.45 or C.textMuted[3], closeHit.hovered and 0.95 or 0.45)
  lg.setLineWidth(1.1)
  theme.drawChamferRect("line", closeX, closeY, closeSz, closeSz, 6)
  vectorIcons.drawNavIcon("close", closeX + closeSz * 0.5, closeY + closeSz * 0.5, 13, closeHit.hovered and { 1, 0.72, 0.72 } or C.textSecondary, 1)

  -- Divider under header
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.22)
  lg.setLineWidth(1.0)
  lg.line(boxX + 18, boxY + hdrH, boxX + boxW - 18, boxY + hdrH)

  -- Body: reused drawSettingsGrid
  local footH = isMobile and 56 or 62
  local innerX = boxX + (isMobile and 12 or 20)
  local innerY = boxY + hdrH + (isMobile and 10 or 16)
  local innerW = boxW - (isMobile and 24 or 40)
  local innerH = boxH - hdrH - footH - (isMobile and 20 or 30)
  drawSettingsGrid(innerX, innerY, innerW, innerH, isMobile, viewW, viewH)

  -- Footer: Close button
  local btnW = isMobile and min(innerW, 200) or 220
  local btnH = isMobile and 38 or 40
  local btnX = floor(boxX + (boxW - btnW) * 0.5)
  local btnY = boxY + boxH - btnH - (isMobile and 12 or 14)
  local btnHit = widgets.registerRect("home_settings_done", btnX, btnY, btnW, btnH, function()
    M.closeHomeSettings()
  end)
  lg.setColor(btnHit.hovered and 0.08 or 0.05, btnHit.hovered and 0.22 or 0.14, btnHit.hovered and 0.28 or 0.20, 0.96)
  theme.drawChamferRect("fill", btnX, btnY, btnW, btnH, 8)
  lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], btnHit.hovered and 1.0 or 0.70)
  lg.setLineWidth(1.3)
  theme.drawChamferRect("line", btnX, btnY, btnW, btnH, 8)
  local bf = theme.font("cinzel", 11.5, 800)
  local doneLbl = isMobile and "FECHAR" or "FECHAR  [ESC]"
  lg.setFont(bf)
  lg.setColor(1, 1, 1, 1)
  lg.printf(doneLbl, btnX, btnY + (btnH - bf:getHeight()) * 0.5, btnW, "center")
  lg.setLineWidth(1)
end

return M
