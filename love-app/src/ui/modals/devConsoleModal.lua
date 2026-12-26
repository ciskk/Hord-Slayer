-- Hidden Developer Console (Authentic Chord: W + 5)
-- Full 5-tab organized parity with HTML5 src/systems/devtools.js (zero emoji glyph artifacts).

local theme = require("src.ui.theme")
local widgets = require("src.ui.widgets")
local devTools = require("src.systems.devTools")
local progression = require("src.systems.progression")
local bossRegistry = require("src.entities.bosses.bossRegistry")
local waves = require("src.systems.waves")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil
local sin = math.sin
local lower = string.lower
local format = string.format

local openFlag = false
local pausedByConsole = false
local handlers = {}

-- Scroll & input state per tab
local tabScroll = { encounters = 0, levels = 0, cheats = 0, waves = 0, perf = 0 }
local curMaxScroll = 0
local scrollBox = { x = 0, y = 0, w = 100, h = 100 }
local searchFocused = false
local dragTouchId = nil
local dragLastY = 0
local blinkClock = 0

-- Palette
local COL_AMETHYST = { 192 / 255, 132 / 255, 252 / 255 } -- #c084fc
local COL_GOLD     = { 255 / 255, 209 / 255, 102 / 255 } -- #ffd166
local COL_CYAN     = {   0 / 255, 245 / 255, 212 / 255 } -- #00f5d4
local COL_GREEN    = {  46 / 255, 204 / 255, 113 / 255 } -- #2ecc71
local COL_RED      = { 255 / 255,  71 / 255,  87 / 255 } -- #ff4757
local COL_CRIMSON  = { 255 / 255,  56 / 255,  56 / 255 } -- #ff3838
local COL_ORANGE   = { 243 / 255, 156 / 255,  18 / 255 } -- #f39c12
local COL_TEXT     = { 238 / 255, 242 / 255, 248 / 255 }
local COL_MUTED    = { 156 / 255, 168 / 255, 186 / 255 }
local COL_BG_DARK  = {  10 / 255,  12 / 255,  20 / 255, 0.96 }
local COL_CARD     = {  17 / 255,  21 / 255,  34 / 255, 0.94 }
local COL_CARD_ACT = {  26 / 255,  38 / 255,  32 / 255, 0.96 }
local COL_BORDER   = {  52 / 255,  62 / 255,  88 / 255, 0.85 }

local TABS = {
  { id = "encounters", label = "1. ENCONTROS" },
  { id = "levels",     label = "2. NÍVEIS & ARSENAL" },
  { id = "cheats",     label = "3. SANDBOX & CHEATS" },
  { id = "waves",      label = "4. MUNDO & SAVES" },
  { id = "perf",       label = "5. TELEMETRIA" },
}

local MINIBOSS_ORDER = {
  "ZOMBIE_ALPHA", "PHALANX_LEADER", "BLOOD_GARGOYLE", "SEISMIC_SMASHER",
  "ARTILLERY_MECH", "FIRE_INCINERATOR", "BROOD_MATRIARCH", "SPECTRAL_STALKER",
  "HIGH_OCCULTIST", "RUNIC_WARDEN", "RUST_COLOSSUS", "SIEGE_CAPTAIN",
  "MOBILE_HIVE", "QUANTUM_SLICER", "VOID_PRECURSOR", "CHAOS_HERALD",
}

local MINIBOSS_CATS = {
  { id = "all",    label = "Todos (16)" },
  { id = "dash",   label = "Rápidos / Dash" },
  { id = "tank",   label = "Tanque" },
  { id = "ranged", label = "Artilharia" },
  { id = "chaos",  label = "Caos / Invoc." },
}

local BIOME_BUTTONS = {
  { id = "CEMETERY",  label = "Cemitério", col = { 104 / 255, 168 / 255, 86 / 255 } },
  { id = "DESERT",    label = "Deserto",   col = { 216 / 255, 174 / 255, 92 / 255 } },
  { id = "ASHLANDS",  label = "Cinzas",    col = { 208 / 255, 128 / 255, 76 / 255 } },
  { id = "HIGHLANDS", label = "Montanhas", col = { 142 / 255, 158 / 255, 178 / 255 } },
  { id = "SANCTUARY", label = "Santuário", col = { 162 / 255, 155 / 255, 254 / 255 } },
  { id = "SANDWORM",  label = "Fosso",     col = { 196 / 255, 146 / 255, 82 / 255 } },
}

local function hexToRgb(hex)
  if type(hex) ~= "string" then return 0.75, 0.55, 0.98 end
  local h = hex:gsub("#", "")
  if #h ~= 6 then return 0.75, 0.55, 0.98 end
  local r = tonumber(h:sub(1, 2), 16) or 192
  local g = tonumber(h:sub(3, 4), 16) or 132
  local b = tonumber(h:sub(5, 6), 16) or 252
  return r / 255, g / 255, b / 255
end

local function formatPtInt(n)
  local s = tostring(floor((tonumber(n) or 0) + 0.5))
  local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
  if out:sub(1, 1) == "." then out = out:sub(2) end
  return out
end

function M.setHandlers(h)
  handlers = h or {}
end

function M.isOpen()
  return openFlag
end

function M.setTab(tabId)
  for i = 1, #TABS do
    if TABS[i].id == tabId then
      devTools.state.activeTab = tabId
      tabScroll[tabId] = 0
      searchFocused = false
      return true
    end
  end
  return false
end

function M.toggle(world)
  openFlag = not openFlag
  searchFocused = false
  if openFlag then
    if world and not world.isPaused then
      pausedByConsole = true
      if handlers.onPauseSync then handlers.onPauseSync(true) end
    else
      pausedByConsole = false
    end
  else
    if pausedByConsole and handlers.onPauseSync then
      handlers.onPauseSync(false)
    end
    pausedByConsole = false
  end
end

function M.open(world)
  if not openFlag then M.toggle(world) end
end

function M.close(world)
  if openFlag then
    openFlag = false
    searchFocused = false
    if pausedByConsole and handlers.onPauseSync then
      handlers.onPauseSync(false)
    end
    pausedByConsole = false
  end
end

function M.keypressed(key, world)
  if not openFlag then return false end
  if key == "escape" then
    if searchFocused then
      searchFocused = false
    else
      M.close(world)
    end
    return true
  end
  if searchFocused then
    if key == "backspace" then
      local s = devTools.state.minibossSearch or ""
      if #s > 0 then
        -- UTF-8 safe single-character chop
        local byteOff = #s
        while byteOff > 1 and s:byte(byteOff) >= 128 and s:byte(byteOff) <= 191 do
          byteOff = byteOff - 1
        end
        devTools.state.minibossSearch = s:sub(1, byteOff - 1)
      end
      return true
    elseif key == "return" or key == "kpenter" then
      searchFocused = false
      return true
    end
    return true
  end
  local n = tonumber(key)
  if n and n >= 1 and n <= #TABS then
    M.setTab(TABS[n].id)
    return true
  end
  return false
end

function M.textinput(text)
  if not openFlag or not searchFocused then return false end
  if type(text) == "string" and #text > 0 then
    local cur = devTools.state.minibossSearch or ""
    if #cur < 28 then
      devTools.state.minibossSearch = cur .. text
    end
  end
  return true
end

function M.wheelmoved(_wx, wy)
  if not openFlag then return false end
  local tab = devTools.state.activeTab or "encounters"
  local cur = tabScroll[tab] or 0
  tabScroll[tab] = max(0, min(curMaxScroll, cur - (wy or 0) * 44))
  return true
end

function M.touchpressed(id, x, y)
  if not openFlag then return false end
  if x >= scrollBox.x and x <= scrollBox.x + scrollBox.w and y >= scrollBox.y and y <= scrollBox.y + scrollBox.h then
    dragTouchId = id
    dragLastY = y
    return true
  end
  return false
end

function M.touchmoved(id, _x, y)
  if not openFlag or dragTouchId ~= id then return false end
  local dy = y - dragLastY
  dragLastY = y
  local tab = devTools.state.activeTab or "encounters"
  local cur = tabScroll[tab] or 0
  tabScroll[tab] = max(0, min(curMaxScroll, cur - dy))
  return true
end

function M.touchreleased(id)
  if dragTouchId == id then
    dragTouchId = nil
  end
end

-- Clipping-aware interactive helpers (never intercept clicks outside scroll viewport)
local function registerClippedHit(id, x, y, w, h, onClick, opts)
  local vTop = scrollBox.y
  local vBot = scrollBox.y + scrollBox.h
  local cy0 = max(y, vTop)
  local cy1 = min(y + h, vBot)
  if cy1 <= cy0 then
    return { hovered = false, pressed = false }
  end
  return widgets.registerRect(id, x, cy0, w, cy1 - cy0, onClick, opts)
end

local function drawClippedButton(id, x, y, w, h, label, styleName, onClick, opts)
  local vTop = scrollBox.y
  local vBot = scrollBox.y + scrollBox.h
  if y + h < vTop - 2 or y > vBot + 2 then
    return { hovered = false, pressed = false }
  end
  -- If button straddles the viewport border, draw visually without registering out-of-bounds hit rect
  if y < vTop or (y + h) > vBot then
    local copyOpts = {}
    if opts then
      for k, v in pairs(opts) do copyOpts[k] = v end
    end
    copyOpts.disabled = false
    local state = widgets.drawButton(id .. "_vis", x, y, w, h, label, styleName, nil, {
      fontSize = copyOpts.fontSize, font = copyOpts.font, borderColor = copyOpts.borderColor,
      textColor = copyOpts.textColor, customFill = copyOpts.customFill, customHover = copyOpts.customHover,
      radius = copyOpts.radius, shape = copyOpts.shape, cut = copyOpts.cut, borderW = copyOpts.borderW,
      align = copyOpts.align, noLift = true, disabled = true,
    })
    return registerClippedHit(id, x, y, w, h, onClick, opts)
  end
  return widgets.drawButton(id, x, y, w, h, label, styleName, onClick, opts)
end

local function drawSectionHeader(x, y, w, title, subtitle)
  local lg = love.graphics
  lg.setColor(COL_AMETHYST[1], COL_AMETHYST[2], COL_AMETHYST[3], 0.90)
  lg.rectangle("fill", x, y + 3, 3, 14, 1.5, 1.5)
  local tf = theme.font("cinzel", 11, 700)
  lg.setFont(tf)
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.96)
  lg.print(title, x + 9, y + 1)
  if subtitle and subtitle ~= "" then
    local tw = tf:getWidth(title)
    local sf = theme.font("outfit", 10, 400)
    if x + 18 + tw + sf:getWidth(subtitle) < x + w then
      lg.setFont(sf)
      lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.85)
      lg.print(subtitle, x + 18 + tw, y + 2)
    end
  end
  lg.setColor(1, 1, 1, 0.08)
  lg.rectangle("fill", x, y + 20, w, 1)
  return y + 27
end

local function drawSmallPill(x, y, label, col, bgAlpha)
  local lg = love.graphics
  local f = theme.font("outfit", 9, 700)
  local pw = f:getWidth(label) + 12
  local ph = 16
  lg.setColor(col[1], col[2], col[3], bgAlpha or 0.16)
  lg.rectangle("fill", x, y, pw, ph, 4, 4)
  lg.setColor(col[1], col[2], col[3], 0.72)
  lg.setLineWidth(1)
  lg.rectangle("line", x, y, pw, ph, 4, 4)
  lg.setFont(f)
  lg.setColor(col[1], col[2], col[3], 1)
  lg.printf(label, x, y + (ph - f:getHeight()) * 0.5, pw, "center")
  return pw
end

local function drawToggleCard(id, x, y, w, h, title, desc, isOn, accent, onClick)
  local lg = love.graphics
  local hov = registerClippedHit(id, x, y, w, h, onClick).hovered
  local borderCol = isOn and COL_GREEN or (hov and accent or COL_BORDER)
  local fillCol = isOn and COL_CARD_ACT or (hov and { 24 / 255, 30 / 255, 48 / 255, 0.96 } or COL_CARD)
  theme.drawChamferedPanel(x, y, w, h, 7, fillCol, borderCol, isOn and 1.6 or 1.1)

  -- Left accent strip
  local stripC = isOn and COL_GREEN or accent
  lg.setColor(stripC[1], stripC[2], stripC[3], isOn and 0.95 or 0.55)
  lg.rectangle("fill", x + 3, y + 10, 3, h - 20, 1.5, 1.5)

  -- Title & description
  local tf = theme.font("outfit", 11.5, 700)
  lg.setFont(tf)
  lg.setColor(isOn and COL_GREEN[1] or COL_TEXT[1], isOn and COL_GREEN[2] or COL_TEXT[2], isOn and COL_GREEN[3] or COL_TEXT[3], 1)
  lg.print(title, x + 13, y + 8)

  local df = theme.font("outfit", 9.5, 400)
  lg.setFont(df)
  lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.92)
  lg.printf(desc, x + 13, y + 25, w - 98, "left")

  -- Right status badge
  local badgeW, badgeH = 72, 22
  local bx = x + w - badgeW - 10
  local by = y + (h - badgeH) * 0.5
  local bc = isOn and COL_GREEN or COL_RED
  lg.setColor(bc[1], bc[2], bc[3], isOn and 0.22 or 0.14)
  lg.rectangle("fill", bx, by, badgeW, badgeH, 5, 5)
  lg.setColor(bc[1], bc[2], bc[3], 0.85)
  lg.rectangle("line", bx, by, badgeW, badgeH, 5, 5)
  local bf = theme.font("outfit", 9, 800)
  lg.setFont(bf)
  lg.setColor(bc[1], bc[2], bc[3], 1)
  lg.printf(isOn and "LIGADO" or "DESLIGADO", bx, by + (badgeH - bf:getHeight()) * 0.5, badgeW, "center")
end

local function drawActionCard(id, x, y, w, h, title, desc, btnLabel, accent, onClick, isDanger)
  local lg = love.graphics
  local hov = registerClippedHit(id .. "_bg", x, y, w, h, onClick).hovered
  local borderCol = hov and (isDanger and COL_RED or accent) or COL_BORDER
  local fillCol = hov and { 24 / 255, 30 / 255, 48 / 255, 0.96 } or COL_CARD
  theme.drawChamferedPanel(x, y, w, h, 7, fillCol, borderCol, 1.1)

  local stripC = isDanger and COL_RED or accent
  lg.setColor(stripC[1], stripC[2], stripC[3], 0.85)
  lg.rectangle("fill", x + 3, y + 10, 3, h - 20, 1.5, 1.5)

  local tf = theme.font("outfit", 11, 700)
  lg.setFont(tf)
  lg.setColor(stripC[1] * 0.3 + COL_TEXT[1] * 0.7, stripC[2] * 0.3 + COL_TEXT[2] * 0.7, stripC[3] * 0.3 + COL_TEXT[3] * 0.7, 1)
  lg.printf(title, x + 13, y + 7, w - 104, "left")

  local df = theme.font("outfit", 9, 400)
  lg.setFont(df)
  lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.92)
  lg.printf(desc, x + 13, y + 23, w - 104, "left")

  local btnW, btnH = 82, 26
  local bx = x + w - btnW - 9
  local by = y + (h - btnH) * 0.5
  drawClippedButton(id, bx, by, btnW, btnH, btnLabel, isDanger and "crimson" or "ghost", onClick, {
    fontSize = 9,
    borderColor = isDanger and COL_RED or accent,
    textColor = isDanger and { 1, 0.65, 0.65 } or accent,
    noLift = true,
  })
end

-- =========================================================================
-- TAB 1: ENCONTROS & BOSSES
-- =========================================================================
local function drawEncountersTab(x, y, w, isMobile, world, worldMod)
  local lg = love.graphics
  local st = devTools.state
  local curY = y
  local boostN = st.selectedLevel or 25
  local modeLbl = (st.levelUpgradeMode == "auto") and "AUTO" or "TARÔ"

  -- Boost summary bar
  local barH = isMobile and 56 or 40
  theme.drawChamferedPanel(x, curY, w, barH, 6, { 26 / 255, 18 / 255, 42 / 255, 0.92 }, COL_AMETHYST, 1.1)
  local sf = theme.font("outfit", isMobile and 10 or 11, 700)
  lg.setFont(sf)
  lg.setColor(COL_TEXT[1], COL_TEXT[2], COL_TEXT[3], 1)
  lg.print(format("BOOST DE TESTE: +%d NÍVEIS (%s)", boostN, modeLbl), x + 12, curY + (isMobile and 7 or 12))

  local btnY = isMobile and (curY + 26) or (curY + 7)
  local adjW = isMobile and 112 or 126
  local oneHitW = isMobile and 138 or 158
  drawClippedButton("dev_go_levels", x + w - adjW - 8, btnY, adjW, 26, "Ajustar Níveis ->", "ghost", function()
    M.setTab("levels")
  end, { fontSize = 9, borderColor = COL_AMETHYST, textColor = COL_AMETHYST, noLift = true })

  local ohOn = st.oneHitBossPhase
  drawClippedButton("dev_quick_1hit", x + w - adjW - oneHitW - 16, btnY, oneHitW, 26,
    ohOn and "1-HIT FASE: LIGADO" or "1-HIT FASE: DESL.",
    "ghost",
    function() if handlers.toggleOneHitBoss then handlers.toggleOneHitBoss() end end,
    { fontSize = 9, borderColor = ohOn and COL_GREEN or COL_RED, textColor = ohOn and COL_GREEN or COL_RED, noLift = true }
  )
  curY = curY + barH + 12

  -- 1. Chefes Supremos (dinâmico via waves.BOSS_QUEUE)
  local queue = waves.BOSS_QUEUE or {}
  curY = drawSectionHeader(x, curY, w, format("CHEFES SUPREMOS (1 A %d)", #queue), "Encontros completos com mecânicas de fase")
  local cols = isMobile and 1 or 2
  local gap = 10
  local cw = (w - gap * (cols - 1)) / cols
  local ch = 78

  for i = 1, #queue do
    local bid = queue[i].id
    local cfg = bossRegistry.getConfig(bid)
    local ci = (i - 1) % cols
    local ri = floor((i - 1) / cols)
    local bx = x + ci * (cw + gap)
    local by = curY + ri * (ch + gap)
    local br, bg, bb = hexToRgb(cfg.color)
    local bCol = { br, bg, bb }

    theme.drawChamferedPanel(bx, by, cw, ch, 8, COL_CARD, { br, bg, bb, 0.72 }, 1.3)
    -- Boss encounter order badge
    lg.setColor(br, bg, bb, 0.22)
    lg.rectangle("fill", bx + 10, by + 10, 30, 28, 5, 5)
    lg.setColor(br, bg, bb, 0.9)
    lg.rectangle("line", bx + 10, by + 10, 30, 28, 5, 5)
    local idF = theme.font("cinzel", 12, 700)
    lg.setFont(idF)
    lg.printf("#" .. tostring(i), bx + 10, by + 10 + (28 - idF:getHeight()) * 0.5, 30, "center")

    local nmF = theme.font("cinzel", 11.5, 700)
    lg.setFont(nmF)
    lg.setColor(br, bg, bb, 1)
    lg.printf(cfg.name or ("Boss " .. bid), bx + 48, by + 8, cw - 58, "left")

    local stF = theme.font("outfit", 9.5, 400)
    lg.setFont(stF)
    lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
    lg.print(format("HP: %s  |  Dano: %d", formatPtInt(cfg.hp or 0), floor(cfg.damage or 0)), bx + 48, by + 26)
    if cfg.isFinalBoss then
      drawSmallPill(bx + cw - 78, by + 23, "BOSS FINAL", COL_AMETHYST, 0.22)
    end

    local actW = (cw - 26) * 0.5
    drawClippedButton("dev_b_cur_" .. bid, bx + 10, by + 44, actW, 25, "Nível Atual", "ghost", function()
      M.close(world)
      if handlers.launchBoss then handlers.launchBoss(bid, 0) end
    end, { fontSize = 9.5, borderColor = bCol, noLift = true })
    drawClippedButton("dev_b_bst_" .. bid, bx + 16 + actW, by + 44, actW, 25, format("+%d Nv (%s)", boostN, modeLbl), "ghost", function()
      M.close(world)
      if handlers.launchBoss then handlers.launchBoss(bid, boostN) end
    end, { fontSize = 9.5, borderColor = COL_GOLD, textColor = COL_GOLD, noLift = true })
  end
  curY = curY + ceil(#queue / cols) * (ch + gap) + 6

  -- 2. Minibosses de Elite Accordion (16 Arquétipos)
  local accH = 34
  local accOpen = st.minibossAccordionOpen
  local accRes = registerClippedHit("dev_mb_acc", x, curY, w, accH, function()
    st.minibossAccordionOpen = not st.minibossAccordionOpen
    searchFocused = false
  end)
  theme.drawChamferedPanel(x, curY, w, accH, 6, accRes.hovered and { 28 / 255, 34 / 255, 54 / 255, 0.96 } or COL_CARD, accOpen and COL_GOLD or COL_BORDER, 1.2)
  lg.setFont(theme.font("cinzel", 11, 700))
  lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 1)
  lg.print("MINIBOSSES DE ELITE  (16 ARQUÉTIPOS)", x + 12, curY + 10)
  lg.setFont(theme.font("outfit", 10, 700))
  lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
  lg.printf(accOpen and "Recolher [-]" or "Expandir [+]", x + w - 110, curY + 10, 98, "right")
  curY = curY + accH + 8

  if accOpen then
    -- Search input + Clear button
    local searchW = isMobile and w or min(280, w * 0.42)
    local sh = 28
    local sr = registerClippedHit("dev_mb_search", x, curY, searchW, sh, function()
      searchFocused = true
    end)
    lg.setColor(8 / 255, 10 / 255, 18 / 255, 0.95)
    lg.rectangle("fill", x, curY, searchW, sh, 5, 5)
    local sc = searchFocused and COL_CYAN or (sr.hovered and COL_AMETHYST or COL_BORDER)
    lg.setColor(sc[1], sc[2], sc[3], 0.9)
    lg.setLineWidth(searchFocused and 1.5 or 1.0)
    lg.rectangle("line", x, curY, searchW, sh, 5, 5)
    lg.setLineWidth(1)

    local sVal = st.minibossSearch or ""
    local sfnt = theme.font("outfit", 10.5, 400)
    lg.setFont(sfnt)
    if sVal == "" and not searchFocused then
      lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.72)
      lg.print("Buscar nome ou comportamento...", x + 10, curY + (sh - sfnt:getHeight()) * 0.5)
    else
      lg.setColor(COL_TEXT[1], COL_TEXT[2], COL_TEXT[3], 1)
      local cursor = (searchFocused and sin(blinkClock * 6) > 0) and "|" or ""
      lg.print(sVal .. cursor, x + 10, curY + (sh - sfnt:getHeight()) * 0.5)
    end
    if sVal ~= "" then
      drawClippedButton("dev_mb_clr", x + searchW - 26, curY + 3, 22, 22, "X", "ghost", function()
        st.minibossSearch = ""
      end, { fontSize = 9, noLift = true })
    end

    -- Category filter chips
    local chipX = isMobile and x or (x + searchW + 10)
    local chipY = isMobile and (curY + sh + 6) or curY
    local maxChipX = x + w
    local cf = theme.font("outfit", 9.2, 700)
    for i = 1, #MINIBOSS_CATS do
      local c = MINIBOSS_CATS[i]
      local chipW = cf:getWidth(c.label) + 20
      if chipX + chipW > maxChipX then
        chipX = isMobile and x or (x + searchW + 10)
        chipY = chipY + 28
      end
      local isAct = (st.minibossCategory == c.id)
      drawClippedButton("dev_cat_" .. c.id, chipX, chipY, chipW, 26, c.label, isAct and "tab_active" or "ghost", function()
        st.minibossCategory = c.id
      end, { font = cf, noLift = true })
      chipX = chipX + chipW + 5
    end
    curY = max(curY + sh, chipY + 26) + 8

    -- Filter miniboss list
    local mbData = (worldMod and worldMod.ENEMIES and worldMod.ENEMIES.miniBosses) or {}
    local query = lower((st.minibossSearch or ""):match("^%s*(.-)%s*$") or "")
    local cat = st.minibossCategory or "all"
    local filtered = {}
    for i = 1, #MINIBOSS_ORDER do
      local key = MINIBOSS_ORDER[i]
      local mb = mbData[key]
      if mb then
        local meta = devTools.MINIBOSS_META[key] or { cat = "other", label = mb.behavior or key }
        local okCat = (cat == "all") or (meta.cat == cat)
        local okQuery = true
        if query ~= "" then
          local hay = lower((mb.name or "") .. " " .. key .. " " .. (meta.label or "") .. " " .. (mb.behavior or ""))
          okQuery = (hay:find(query, 1, true) ~= nil)
        end
        if okCat and okQuery then
          filtered[#filtered + 1] = { key = key, data = mb, meta = meta }
        end
      end
    end

    if #filtered == 0 then
      lg.setFont(theme.font("outfit", 11, 400))
      lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
      lg.printf("Nenhum miniboss corresponde ao filtro atual.", x, curY + 12, w, "center")
      curY = curY + 44
    else
      local mbCols = isMobile and 1 or 2
      local mbGap = 8
      local mbW = (w - mbGap * (mbCols - 1)) / mbCols
      local mbH = 58
      for idx = 1, #filtered do
        local item = filtered[idx]
        local ci = (idx - 1) % mbCols
        local ri = floor((idx - 1) / mbCols)
        local mx = x + ci * (mbW + mbGap)
        local my = curY + ri * (mbH + mbGap)
        local mr, mg, mbc = hexToRgb(item.data.color)
        theme.drawChamferedPanel(mx, my, mbW, mbH, 6, COL_CARD, { mr, mg, mbc, 0.45 }, 1.0)
        lg.setColor(mr, mg, mbc, 1)
        lg.circle("fill", mx + 12, my + 16, 4.5, 12)
        lg.setFont(theme.font("outfit", 10.5, 700))
        lg.setColor(COL_TEXT[1], COL_TEXT[2], COL_TEXT[3], 1)
        lg.printf(item.data.name or item.key, mx + 22, my + 7, mbW - 140, "left")

        lg.setFont(theme.font("outfit", 8.8, 400))
        lg.setColor(mr, mg, mbc, 0.92)
        lg.print(item.meta.label, mx + 22, my + 24)

        lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
        lg.print(format("HP %s  |  Dano %d  |  %d Almas", formatPtInt(item.data.hp or 0), floor(item.data.damage or 0), floor(item.data.gold or 0)), mx + 22, my + 39)

        drawClippedButton("dev_mb_cur_" .. item.key, mx + mbW - 118, my + 16, 50, 26, "Atual", "ghost", function()
          M.close(world)
          if handlers.launchMiniboss then handlers.launchMiniboss(item.key, 0) end
        end, { fontSize = 8.5, noLift = true })
        drawClippedButton("dev_mb_bst_" .. item.key, mx + mbW - 64, my + 16, 56, 26, format("+%d Nv", boostN), "ghost", function()
          M.close(world)
          if handlers.launchMiniboss then handlers.launchMiniboss(item.key, boostN) end
        end, { fontSize = 8.5, borderColor = COL_GOLD, textColor = COL_GOLD, noLift = true })
      end
      curY = curY + ceil(#filtered / mbCols) * (mbH + mbGap)
    end
  end

  return curY - y
end

-- =========================================================================
-- TAB 2: NÍVEIS & ARSENAL
-- =========================================================================
local function drawLevelsTab(x, y, w, isMobile, world, playerMod)
  local lg = love.graphics
  local st = devTools.state
  local p = playerMod and playerMod.player or { level = 1 }
  local curY = y

  -- 1. Modo de atribuição
  curY = drawSectionHeader(x, curY, w, "MODO DE ATRIBUIÇÃO DE UPGRADES", "Automático ou seleção manual no Tarô")
  local mCols = isMobile and 1 or 2
  local mGap = 10
  local mw = (w - mGap * (mCols - 1)) / mCols
  local mh = 54
  local modes = {
    { id = "auto",   title = "AUTOMÁTICO (AUTO-BUILD)",   desc = "Sorteia e aplica bênçãos e upgrades instantaneamente." },
    { id = "manual", title = "MANUAL (TARÔ ARCANO)",      desc = "Enfileira cartas para você escolher com rerolls." },
  }
  for i = 1, 2 do
    local md = modes[i]
    local isAct = (st.levelUpgradeMode == md.id)
    local ci = (i - 1) % mCols
    local ri = floor((i - 1) / mCols)
    local mx = x + ci * (mw + mGap)
    local my = curY + ri * (mh + mGap)
    registerClippedHit("dev_mode_" .. md.id, mx, my, mw, mh, function()
      st.levelUpgradeMode = md.id
    end)
    theme.drawChamferedPanel(mx, my, mw, mh, 7, isAct and { 38 / 255, 24 / 255, 58 / 255, 0.96 } or COL_CARD, isAct and COL_GOLD or COL_BORDER, isAct and 1.6 or 1.0)
    lg.setFont(theme.font("cinzel", 10.5, 700))
    lg.setColor(isAct and COL_GOLD[1] or COL_TEXT[1], isAct and COL_GOLD[2] or COL_TEXT[2], isAct and COL_GOLD[3] or COL_TEXT[3], 1)
    lg.print(md.title, mx + 12, my + 10)
    lg.setFont(theme.font("outfit", 9.5, 400))
    lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.95)
    lg.printf(md.desc, mx + 12, my + 28, mw - 24, "left")
  end
  curY = curY + ceil(2 / mCols) * (mh + mGap) + 6

  -- 2. Seletor de níveis (Stepper + Slider + Presets)
  local sel = max(1, min(100, floor(st.selectedLevel or 25)))
  st.selectedLevel = sel
  local curLvl = p.level or 1
  curY = drawSectionHeader(x, curY, w, "PROGRESSÃO DO HERÓI", format("Nv. %d -> Nv. %d (+%d Níveis)", curLvl, curLvl + sel, sel))

  local panelH = 148
  theme.drawChamferedPanel(x, curY, w, panelH, 8, COL_CARD, COL_BORDER, 1.1)

  -- Stepper row
  local steps = { -10, -5, -1, 0, 1, 5, 10 }
  local dispW = isMobile and 92 or 128
  local stepBtnW = floor((w - 28 - dispW - 6 * 6) / 6)
  local sx = x + 14
  local sy = curY + 12
  for i = 1, #steps do
    local sVal = steps[i]
    if sVal == 0 then
      lg.setColor(8 / 255, 10 / 255, 18 / 255, 0.95)
      lg.rectangle("fill", sx, sy, dispW, 30, 5, 5)
      lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.85)
      lg.rectangle("line", sx, sy, dispW, 30, 5, 5)
      local df = theme.font("cinzel", 13, 700)
      lg.setFont(df)
      lg.printf("+" .. tostring(sel) .. " Nv", sx, sy + (30 - df:getHeight()) * 0.5, dispW, "center")
      sx = sx + dispW + 6
    else
      local lbl = (sVal > 0 and "+" or "") .. tostring(sVal)
      drawClippedButton("dev_step_" .. tostring(sVal), sx, sy, stepBtnW, 30, lbl, "ghost", function()
        st.selectedLevel = max(1, min(100, (st.selectedLevel or 25) + sVal))
      end, { fontSize = 10, noLift = true })
      sx = sx + stepBtnW + 6
    end
  end

  -- Slider row (guarded inside scroll viewport)
  local slY = curY + 50
  if slY >= scrollBox.y and slY + 22 <= scrollBox.y + scrollBox.h then
    widgets.drawSlider("dev_lvl_slider", x + 18, slY, w - 36, 20, sel, 1, 100, function(v)
      st.selectedLevel = max(1, min(100, floor(v + 0.5)))
    end, COL_GOLD)
  end

  -- Presets row
  local presets = { 1, 5, 10, 25, 50, 100 }
  local pGap = 6
  local pW = (w - 28 - pGap * (#presets - 1)) / #presets
  for i = 1, #presets do
    local pv = presets[i]
    local isAct = (sel == pv)
    drawClippedButton("dev_pre_" .. pv, x + 14 + (i - 1) * (pW + pGap), curY + 76, pW, 24, "+" .. pv, isAct and "tab_active" or "ghost", function()
      st.selectedLevel = pv
    end, { fontSize = 9.5, noLift = true })
  end

  -- Apply & Reset CTAs
  local resetW = isMobile and 112 or 154
  local applyW = w - 36 - resetW
  local applyLbl = (st.levelUpgradeMode == "auto")
    and format("APLICAR +%d NÍVEIS (AUTO)", sel)
    or format("INICIAR TARÔ (+%d BÊNÇÃOS)", sel)
  drawClippedButton("dev_apply_lvls", x + 14, curY + 108, applyW, 30, applyLbl,
    st.levelUpgradeMode == "auto" and "primary_cyan" or "primary_gold",
    function()
      if st.levelUpgradeMode == "manual" then M.close(world) end
      if handlers.applyLevels then handlers.applyLevels(sel, st.levelUpgradeMode) end
    end, { fontSize = 10, noLift = true })
  drawClippedButton("dev_reset_hero", x + 22 + applyW, curY + 108, resetW, 30, "Resetar p/ Nv. 1", "crimson", function()
    if handlers.resetHero then handlers.resetHero() end
  end, { fontSize = 9.5, noLift = true })

  curY = curY + panelH + 14

  -- 3. Forja Rápida de Arsenal & Sinergias
  curY = drawSectionHeader(x, curY, w, "FORJA RÁPIDA DE ARSENAL & SINERGIAS", "Atalhos diretos para evolução e builds")
  local armCols = isMobile and 1 or 2
  local armGap = 8
  local aw = (w - armGap * (armCols - 1)) / armCols
  local ah = 52
  local armCards = {
    { id = "maxw", title = "Maximizar Armas Ativas",    desc = "Eleva armas equipadas ao tier máximo.", btn = "Maximizar", col = COL_CYAN,     fn = function() if handlers.maxWeapons then handlers.maxWeapons() end end },
    { id = "fsyn", title = "Forjar Sinergia Pronta",    desc = "Aplica evolução pendente ou inicial.",  btn = "Forjar",    col = COL_GOLD,     fn = function() if handlers.forgeSynergy then handlers.forgeSynergy() end end },
    { id = "eval", title = "Evoluir Todas as Armas",    desc = "Alterna evolução global das armas.",    btn = (p.evolvedAll and "Desligar" or "Evoluir"), col = COL_AMETHYST, fn = function() if handlers.toggleEvolveAll then handlers.toggleEvolveAll() end end },
    { id = "bdef", title = "Super Vitalidade & Armadura", desc = "+250 HP Máximo e +8 Armadura.",       btn = "Reforçar",  col = COL_GREEN,    fn = function() if handlers.boostDefenses then handlers.boostDefenses() end end },
    { id = "rrol", title = "+10 Rerolls de Cartas",     desc = "Adiciona rolagens extras no Tarô.",     btn = "+10",       col = COL_CYAN,     fn = function() if handlers.addRerolls then handlers.addRerolls(10) end end },
    { id = "tr1",  title = "Abrir Tarô (1 Bênção)",     desc = "Abre imediatamente a escolha de carta.", btn = "Abrir Tarô", col = COL_GOLD,    fn = function() M.close(world); if handlers.openSingleTarot then handlers.openSingleTarot() end end },
  }
  for i = 1, #armCards do
    local c = armCards[i]
    local ci = (i - 1) % armCols
    local ri = floor((i - 1) / armCols)
    drawActionCard("dev_arm_" .. c.id, x + ci * (aw + armGap), curY + ri * (ah + armGap), aw, ah, c.title, c.desc, c.btn, c.col, c.fn, false)
  end
  curY = curY + ceil(#armCards / armCols) * (ah + armGap)

  return curY - y
end

-- =========================================================================
-- TAB 3: SANDBOX & CHEATS
-- =========================================================================
local function drawCheatsTab(x, y, w, isMobile, world)
  local lg = love.graphics
  local st = devTools.state
  local curY = y
  local cols = isMobile and 1 or 2
  local gap = 8
  local cw = (w - gap * (cols - 1)) / cols
  local ch = 54

  -- Categoria 1: Modificadores Contínuos
  curY = drawSectionHeader(x, curY, w, "MODIFICADORES & IMUNIDADES CONTÍNUAS", "Estados persistentes durante o teste")
  local toggles = {
    { id = "god",  title = "Modo Deus (Imortal)",           desc = "Imune a dano e mantém HP máximo cheio.",   on = st.godMode,         col = COL_GOLD,   fn = function() if handlers.toggleGodMode then handlers.toggleGodMode() end end },
    { id = "zcd",  title = "Sem Recarga (Zero CD)",         desc = "Habilidade ativa / ULT sempre disponível.", on = st.zeroCooldown,    col = COL_CYAN,   fn = function() if handlers.toggleZeroCd then handlers.toggleZeroCd() end end },
    { id = "1hit", title = "1-Hit Derrota Fase do Chefe",   desc = "Cada golpe avança imediatamente a fase.",  on = st.oneHitBossPhase, col = COL_RED,    fn = function() if handlers.toggleOneHitBoss then handlers.toggleOneHitBoss() end end },
  }
  for i = 1, #toggles do
    local t = toggles[i]
    local ci = (i - 1) % cols
    local ri = floor((i - 1) / cols)
    drawToggleCard("dev_tg_" .. t.id, x + ci * (cw + gap), curY + ri * (ch + gap), cw, ch, t.title, t.desc, t.on, t.col, t.fn)
  end
  curY = curY + ceil(#toggles / cols) * (ch + gap) + 8

  -- Categoria 2: Ações Imediatas de Arena
  curY = drawSectionHeader(x, curY, w, "AÇÕES IMEDIATAS DE ARENA", "Intervenções instantâneas no combate")
  local arenaActs = {
    { id = "mag",  title = "Super Ímã Global",          desc = "Puxa todos os cristais de XP e moedas.",    btn = "Puxar Tudo", col = COL_CYAN,  danger = false, fn = function() if handlers.superMagnet then handlers.superMagnet() end end },
    { id = "prg",  title = "Expurgar Inimigos Comuns",  desc = "Elimina todos os monstros fora chefes.",    btn = "Expurgar",   col = COL_RED,   danger = true,  fn = function() if handlers.purgeHorde then handlers.purgeHorde() end end },
    { id = "heal", title = "Restauração Completa",      desc = "Cura 100% da vida e limpa lentidão.",       btn = "Curar",      col = COL_GREEN, danger = false, fn = function() if handlers.healFull then handlers.healFull() end end },
    { id = "die",  title = "Simular Morte Dramática",   desc = "Dispara a cinemática completa de derrota.", btn = "Disparar",   col = COL_RED,   danger = true,  fn = function() M.close(world); if handlers.triggerDeath then handlers.triggerDeath() end end },
    { id = "vic",  title = "Simular Vitória Suprema",   desc = "Abre tela final de vitória com resumo.",    btn = "Vitória",    col = COL_GOLD,  danger = false, fn = function() M.close(world); if handlers.triggerVictory then handlers.triggerVictory() end end },
  }
  for i = 1, #arenaActs do
    local a = arenaActs[i]
    local ci = (i - 1) % cols
    local ri = floor((i - 1) / cols)
    drawActionCard("dev_act_" .. a.id, x + ci * (cw + gap), curY + ri * (ch + gap), cw, ch, a.title, a.desc, a.btn, a.col, a.fn, a.danger)
  end
  curY = curY + ceil(#arenaActs / cols) * (ch + gap) + 8

  -- Categoria 3: Eventos & Baús
  curY = drawSectionHeader(x, curY, w, "SIMULAÇÃO DE EVENTOS & BAÚS", "Altar de Sangue e relicários")
  local evActs = {
    { id = "alt", title = "Invocar Altar de Sangue",       desc = "Gera um monólito de 10s perto do herói.", btn = "Spawn Altar", col = COL_CRIMSON, fn = function() M.close(world); if handlers.spawnAltar then handlers.spawnAltar() end end },
    { id = "ca",  title = "Baú do Altar (Lendário)",       desc = "Abre o relicário lendário do altar.",     btn = "Baú Altar",   col = COL_CRIMSON, fn = function() M.close(world); if handlers.openChest then handlers.openChest("LEGENDARY_ALTAR") end end },
    { id = "cm",  title = "Baú de Miniboss (Safira)",      desc = "Abre o relicário espectral de elite.",    btn = "Baú Mini",    col = COL_CYAN,    fn = function() M.close(world); if handlers.openChest then handlers.openChest("MINI_BOSS") end end },
    { id = "cb",  title = "Baú de Chefe (Sarcófago)",      desc = "Abre o sarcófago áureo de evolução.",     btn = "Baú Boss",    col = COL_GOLD,    fn = function() M.close(world); if handlers.openChest then handlers.openChest("BOSS") end end },
  }
  for i = 1, #evActs do
    local a = evActs[i]
    local ci = (i - 1) % cols
    local ri = floor((i - 1) / cols)
    drawActionCard("dev_ev_" .. a.id, x + ci * (cw + gap), curY + ri * (ch + gap), cw, ch, a.title, a.desc, a.btn, a.col, a.fn, false)
  end
  curY = curY + ceil(#evActs / cols) * (ch + gap)
  return curY - y
end

-- =========================================================================
-- TAB 4: MUNDO & SAVES
-- =========================================================================
local function drawWavesTab(x, y, w, isMobile, world)
  local lg = love.graphics
  local st = devTools.state
  local curY = y

  -- 1. Velocidade da Simulação
  curY = drawSectionHeader(x, curY, w, "VELOCIDADE DA SIMULAÇÃO", "Acelere ou desacelere o tempo da partida")
  local spds = devTools.ALLOWED_SPEEDS
  local spLabels = { "0.5x (Slow)", "1.0x (Normal)", "1.5x (Ágil)", "2.0x (Rápido)", "3.0x (Ultra)" }
  local spGap = 6
  local spW = (w - spGap * (#spds - 1)) / #spds
  for i = 1, #spds do
    local sv = spds[i]
    local isAct = math.abs((st.gameSpeed or 1.0) - sv) < 0.05
    drawClippedButton("dev_spd_" .. tostring(i), x + (i - 1) * (spW + spGap), curY, spW, 30, spLabels[i],
      isAct and "tab_active" or "ghost",
      function() if handlers.setGameSpeed then handlers.setGameSpeed(sv) end end,
      { fontSize = isMobile and 8.5 or 9.5, noLift = true }
    )
  end
  curY = curY + 42

  -- 2. Salto de Ondas (1..10)
  local WAVE_SHORT_NAMES = {
    "Reconhecimento", "Revoada", "Dunas", "Praga Areias", "Forja Cinzas",
    "Cerco Basalto", "Rito Sombrio", "Cortejo", "Tempestade", "Julgamento",
  }
  curY = drawSectionHeader(x, curY, w, "SALTO DE ONDAS (WAVE WARP)", "Teletransporte o cronômetro para qualquer horda")
  local wCols = isMobile and 2 or 5
  local wGap = 6
  local ww = (w - wGap * (wCols - 1)) / wCols
  local wh = 44
  local wDefs = waves.WAVE_DEFS or {}
  for i = 1, 10 do
    local def = wDefs[i]
    local ci = (i - 1) % wCols
    local ri = floor((i - 1) / wCols)
    local bx = x + ci * (ww + wGap)
    local by = curY + ri * (wh + wGap)
    local isCur = (world and world.waveLevel == i)
    local hov = registerClippedHit("dev_wv_" .. i, bx, by, ww, wh, function()
      if handlers.warpWave then handlers.warpWave(i) end
    end).hovered
    local border = (i == 10) and COL_AMETHYST or (isCur and COL_GOLD or (hov and COL_CYAN or COL_BORDER))
    local titleCol = (i == 10) and COL_AMETHYST or (isCur and COL_GOLD or (hov and COL_CYAN or COL_TEXT))
    theme.drawChamferedPanel(bx, by, ww, wh, 5, isCur and { 38 / 255, 32 / 255, 18 / 255, 0.96 } or COL_CARD, border, isCur and 1.5 or 1.0)
    lg.setFont(theme.font("cinzel", 10, 700))
    lg.setColor(titleCol[1], titleCol[2], titleCol[3], 1)
    lg.printf(format("ONDA %d", i), bx, by + 6, ww, "center")
    lg.setFont(theme.font("outfit", 8.5, 400))
    lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.95)
    local sub = def and format("%ds  •  %s", def.startTime or 0, WAVE_SHORT_NAMES[i] or (def.name or "")) or ""
    lg.printf(sub, bx + 4, by + 24, ww - 8, "center")
  end
  curY = curY + ceil(10 / wCols) * (wh + wGap) + 8

  -- 3. Trocar Bioma / Arena + Economia
  curY = drawSectionHeader(x, curY, w, "BIOMA DA ARENA", "Troque o terreno instantaneamente (testa filtro do Verme)")
  local bCols = isMobile and 2 or 3
  local bGap = 8
  local bH = 28
  local bw = (w - bGap * (bCols - 1)) / bCols
  for i = 1, #BIOME_BUTTONS do
    local bm = BIOME_BUTTONS[i]
    local ci = (i - 1) % bCols
    local ri = floor((i - 1) / bCols)
    local isCur = (world and world.arenaTheme == bm.id)
    drawClippedButton("dev_bio_" .. bm.id, x + ci * (bw + bGap), curY + ri * (bH + 6), bw, bH, bm.label,
      isCur and "tab_active" or "ghost",
      function() if handlers.setArenaTheme then handlers.setArenaTheme(bm.id) end end,
      { fontSize = 9.5, borderColor = bm.col, noLift = true }
    )
  end
  curY = curY + ceil(#BIOME_BUTTONS / bCols) * (bH + 6) + 8

  curY = drawSectionHeader(x, curY, w, "ECONOMIA & COFRE", format("Almas persistentes atuais: %s", formatPtInt(progression.getGold and progression.getGold() or 0)))
  local eGap = 10
  local ew = (w - eGap) * 0.5
  drawClippedButton("dev_g1k", x, curY, ew, 34, "+1.000 ALMAS (COFRE)", "ghost", function()
    if handlers.addGold then handlers.addGold(1000) end
  end, { fontSize = 10, borderColor = COL_GOLD, textColor = COL_GOLD, noLift = true })
  drawClippedButton("dev_g5k", x + ew + eGap, curY, ew, 34, "+5.000 ALMAS (COFRE)", "primary_gold", function()
    if handlers.addGold then handlers.addGold(5000) end
  end, { fontSize = 10, noLift = true })
  curY = curY + 46

  -- 4. Metagame & Saves
  curY = drawSectionHeader(x, curY, w, "PROGRESSÃO, CONQUISTAS & BESTIÁRIO", "Controle completo de desbloqueios locais")
  local mCols = isMobile and 1 or 2
  local mGap = 8
  local mw = (w - mGap * (mCols - 1)) / mCols
  local mh = 52
  local metaCards = {
    { id = "uh", title = "Desbloquear Todos os Heróis",    desc = "Libera os 5 heróis e conquistas.",       btn = "Liberar",  col = COL_GREEN,    danger = false, fn = function() if handlers.unlockAllHeroes then handlers.unlockAllHeroes() end end },
    { id = "rh", title = "Resetar Bloqueios & Conquistas", desc = "Retorna ao estado de jogador novo.",     btn = "Resetar",  col = COL_RED,      danger = true,  fn = function() if handlers.resetAchievements then handlers.resetAchievements() end end },
    { id = "mb", title = "Forjar Melhor Run (Vitória)",    desc = "Grava vitória de Sir Roland no Tarô.",   btn = "Forjar",   col = COL_GOLD,     danger = false, fn = function() if handlers.mockBestRun then handlers.mockBestRun() end end },
    { id = "ub", title = format("Desbloquear Bestiário (%d)", #(progression.getBestiaryEntries and progression.getBestiaryEntries() or {})), desc = "Cataloga todas as criaturas e lores.", btn = "Catalogar", col = COL_CYAN,    danger = false, fn = function() if handlers.unlockAllBestiary then handlers.unlockAllBestiary() end end },
    { id = "rb", title = "Resetar Bestiário das Trevas",   desc = "Oculta criaturas em silhuetas.",          btn = "Ocultar",  col = COL_AMETHYST, danger = true,  fn = function() if handlers.resetBestiary then handlers.resetBestiary() end end },
  }
  for i = 1, #metaCards do
    local c = metaCards[i]
    local ci = (i - 1) % mCols
    local ri = floor((i - 1) / mCols)
    drawActionCard("dev_meta_" .. c.id, x + ci * (mw + mGap), curY + ri * (mh + mGap), mw, mh, c.title, c.desc, c.btn, c.col, c.fn, c.danger)
  end
  curY = curY + ceil(#metaCards / mCols) * (mh + mGap)
  return curY - y
end

-- =========================================================================
-- TAB 5: TELEMETRIA & BENCHMARK
-- =========================================================================
local function drawPerfTab(x, y, w, isMobile, world)
  local lg = love.graphics
  local stats = devTools.getTelemetryStats(world)
  local curY = y

  curY = drawSectionHeader(x, curY, w, "TELEMETRIA EM TEMPO REAL", "Percentis de frame, entidades e memória Lua")

  local kCols = isMobile and 2 or 4
  local kGap = 8
  local kw = (w - kGap * (kCols - 1)) / kCols
  local kh = 56
  local kpis = {
    { lbl = "FPS  (1% LOW)",      val = format("%.1f  (%.1f)", stats.fps, stats.fps1PctLow), col = (stats.fps >= 55) and COL_GREEN or COL_ORANGE },
    { lbl = "p50 / p95 / p99",    val = format("%.1f / %.1f / %.1f ms", stats.p50Ms, stats.p95Ms, stats.p99Ms), col = COL_GOLD },
    { lbl = "MOBS / PROJ / XP",   val = format("%d  /  %d  /  %d", stats.enemies, stats.bullets, stats.gems), col = COL_CYAN },
    { lbl = "LUA MEM  /  MODO",   val = format("%s KB  •  %s/%s", formatPtInt(stats.luaMemKB), tostring(stats.quality):upper(), tostring(stats.resolution or "native"):upper()), col = COL_AMETHYST },
  }
  for i = 1, #kpis do
    local k = kpis[i]
    local ci = (i - 1) % kCols
    local ri = floor((i - 1) / kCols)
    local kx = x + ci * (kw + kGap)
    local ky = curY + ri * (kh + kGap)
    theme.drawChamferedPanel(kx, ky, kw, kh, 6, COL_CARD, { k.col[1], k.col[2], k.col[3], 0.55 }, 1.1)
    lg.setFont(theme.font("outfit", 8.5, 700))
    lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.92)
    lg.printf(k.lbl, kx + 6, ky + 10, kw - 12, "center")
    lg.setFont(theme.font("outfit", isMobile and 11.5 or 12.5, 800))
    lg.setColor(k.col[1], k.col[2], k.col[3], 1)
    lg.printf(k.val, kx + 6, ky + 27, kw - 12, "center")
  end
  curY = curY + ceil(#kpis / kCols) * (kh + kGap) + 10

  -- Actions row
  curY = drawSectionHeader(x, curY, w, "DIAGNÓSTICO & BENCHMARKS", "Pressione F3 a qualquer momento para o overlay")
  local overlayOn = world and world.showPerfOverlay
  local hbOn = devTools.state.showObstacleHitboxes
  local bCols = isMobile and 2 or 3
  local bGap = 6
  local bw = (w - bGap * (bCols - 1)) / bCols
  local perfBtns = {
    { id = "f3",  lbl = overlayOn and "Overlay F3: ON" or "Overlay F3: OFF", col = overlayOn and COL_GREEN or COL_CYAN, fn = function() if handlers.togglePerfOverlay then handlers.togglePerfOverlay() end end },
    { id = "hb",  lbl = hbOn and "Hitboxes: ON" or "Hitboxes: OFF",          col = hbOn and COL_GREEN or COL_ORANGE,    fn = function() if handlers.toggleObstacleHitboxes then handlers.toggleObstacleHitboxes() end end },
    { id = "b10", lbl = "Benchmark 10s",  col = COL_GREEN,    fn = function() if handlers.startBenchmark then handlers.startBenchmark(10) end end },
    { id = "b30", lbl = "Benchmark 30s",  col = COL_CYAN,     fn = function() if handlers.startBenchmark then handlers.startBenchmark(30) end end },
    { id = "log", lbl = "Log Console",    col = COL_AMETHYST, fn = function() if handlers.logTelemetry then handlers.logTelemetry() end end },
    { id = "exp", lbl = "Exportar JSON",  col = COL_GOLD,     fn = function() if handlers.exportTelemetryJson then handlers.exportTelemetryJson() end end },
  }
  for i = 1, #perfBtns do
    local b = perfBtns[i]
    local ci = (i - 1) % bCols
    local ri = floor((i - 1) / bCols)
    drawClippedButton("dev_pf_" .. b.id, x + ci * (bw + bGap), curY + ri * 36, bw, 30, b.lbl, "ghost", b.fn, {
      fontSize = 9, borderColor = b.col, textColor = b.col, noLift = true
    })
  end
  curY = curY + ceil(#perfBtns / bCols) * 36 + 8

  -- Benchmark live status / last result box
  if stats.benchActive or stats.lastBenchmark then
    local bH = 38
    local bCol = stats.benchActive and COL_ORANGE or COL_GREEN
    theme.drawChamferedPanel(x, curY, w, bH, 6, { bCol[1] * 0.14, bCol[2] * 0.14, bCol[3] * 0.14, 0.9 }, bCol, 1.1)
    lg.setFont(theme.font("outfit", 10.5, 700))
    lg.setColor(bCol[1], bCol[2], bCol[3], 1)
    if stats.benchActive then
      lg.printf(format("COLETANDO BENCHMARK... restam %.1fs", stats.benchRemaining), x + 12, curY + 11, w - 24, "center")
    else
      local lb = stats.lastBenchmark
      lg.printf(format("ÚLTIMO BENCHMARK (%gs): FPS %.1f  |  1%% Low %.1f  |  avg %.2fms  |  p95 %.2fms  |  p99 %.2fms",
        lb.duration, lb.fps, lb.fps1PctLow, lb.avgMs, lb.p95Ms, lb.p99Ms), x + 12, curY + 11, w - 24, "center")
    end
    curY = curY + bH + 12
  end

  -- Stress scenarios
  curY = drawSectionHeader(x, curY, w, "CENÁRIOS DE ESTRESSE PADRONIZADOS", "Testes rápidos de carga e estabilidade")
  local sCols = isMobile and 1 or 2
  local sGap = 8
  local sw = (w - sGap * (sCols - 1)) / sCols
  local stressBtns = {
    { id = "h80", lbl = "+80 Zumbis & Rastejantes", col = COL_ORANGE,   fn = function() if handlers.stressHorde80 then handlers.stressHorde80() end end },
    { id = "smg", lbl = "Super Ímã (Massivo)",      col = COL_CYAN,     fn = function() if handlers.superMagnet then handlers.superMagnet() end end },
    { id = "b5",  lbl = "Boss Apófis (16 Segs)",    col = COL_GOLD,     fn = function() M.close(world); if handlers.launchBoss then handlers.launchBoss(5, devTools.state.selectedLevel) end end },
    { id = "b4",  lbl = "Boss Soberano do Abismo",  col = COL_AMETHYST, fn = function() M.close(world); if handlers.launchBoss then handlers.launchBoss(4, devTools.state.selectedLevel) end end },
  }
  for i = 1, #stressBtns do
    local b = stressBtns[i]
    local ci = (i - 1) % sCols
    local ri = floor((i - 1) / sCols)
    drawClippedButton("dev_str_" .. b.id, x + ci * (sw + sGap), curY + ri * 38, sw, 32, b.lbl, "ghost", b.fn, {
      fontSize = 9.5, borderColor = b.col, textColor = b.col, noLift = true
    })
  end
  curY = curY + ceil(#stressBtns / sCols) * 38

  return curY - y
end

-- =========================================================================
-- FLOATING DEV TOAST (drawn above HUD & Console)
-- =========================================================================
function M.drawToast(viewW, _viewH)
  local toast = devTools.getToast()
  if not toast then return end
  local lg = love.graphics
  local timer = toast.timer or 0
  local maxT = max(0.01, toast.maxTimer or 2.6)
  local elapsed = maxT - timer
  local alpha = 1
  if elapsed < 0.22 then alpha = elapsed / 0.22
  elseif timer < 0.35 then alpha = max(0, timer / 0.35) end
  if alpha <= 0.01 then return end

  local tf = theme.font("cinzel", 11, 700)
  local df = theme.font("outfit", 9.8, 400)
  local tw = max(tf:getWidth(toast.title or ""), toast.detail and df:getWidth(toast.detail) or 0) + 36
  local w = min(viewW - 32, max(230, tw))
  local h = toast.detail and 44 or 30
  local x = (viewW - w) * 0.5
  local y = 14 - (1 - alpha) * 10
  local col = toast.isWarning and COL_ORANGE or COL_AMETHYST

  theme.drawChamferedPanel(x, y, w, h, 7, { 12 / 255, 14 / 255, 24 / 255, 0.96 * alpha }, { col[1], col[2], col[3], 0.92 * alpha }, 1.4)
  lg.setFont(tf)
  lg.setColor(col[1], col[2], col[3], alpha)
  lg.printf(toast.title or "", x + 10, y + (toast.detail and 7 or 8), w - 20, "center")
  if toast.detail then
    lg.setFont(df)
    lg.setColor(COL_TEXT[1], COL_TEXT[2], COL_TEXT[3], 0.92 * alpha)
    lg.printf(toast.detail, x + 10, y + 24, w - 20, "center")
  end
  lg.setColor(1, 1, 1, 1)
end

-- =========================================================================
-- MAIN DRAW
-- =========================================================================
function M.draw(viewW, viewH, world, playerMod, worldMod)
  if not openFlag then return end
  blinkClock = blinkClock + (love.timer and love.timer.getDelta and love.timer.getDelta() or 0.016)
  local lg = love.graphics
  local st = devTools.state
  local isMobile = (viewW < 680)

  widgets.registerBlocker("dev_console_blocker", 0, 0, viewW, viewH, function()
    M.close(world)
  end)

  lg.setColor(0, 0, 0, 0.74)
  lg.rectangle("fill", 0, 0, viewW, viewH)

  local mw = min(viewW - 24, 920)
  local mh = min(viewH - 28, 610)
  local mx = (viewW - mw) * 0.5
  local my = (viewH - mh) * 0.5

  theme.drawChamferedPanel(mx, my, mw, mh, 11, COL_BG_DARK, COL_AMETHYST, 1.8)

  -- Header (52px)
  local headH = 52
  drawSmallPill(mx + 16, my + 10, "DEV CONSOLE", COL_AMETHYST, 0.22)
  drawSmallPill(mx + 106, my + 10, "W + 5", COL_GOLD, 0.20)
  lg.setFont(theme.font("cinzel", isMobile and 13 or 16, 700))
  lg.setColor(COL_AMETHYST[1], COL_AMETHYST[2], COL_AMETHYST[3], 1)
  lg.print("CONSOLE DE DESENVOLVEDOR", mx + 16, my + 29)

  -- Active cheat chips (top-right before close button)
  local closeW = isMobile and 66 or 124
  widgets.drawButton("dev_close", mx + mw - closeW - 14, my + 12, closeW, 28, isMobile and "X" or "FECHAR", "ghost", function()
    M.close(world)
  end, { fontSize = 9.5, hotkey = not isMobile and "ESC" or nil, borderColor = COL_AMETHYST })

  local chipRight = mx + mw - closeW - 22
  local activeBadges = {}
  if st.godMode then activeBadges[#activeBadges + 1] = { "DEUS", COL_GOLD } end
  if st.zeroCooldown then activeBadges[#activeBadges + 1] = { "ZERO CD", COL_CYAN } end
  if st.oneHitBossPhase then activeBadges[#activeBadges + 1] = { "1-HIT", COL_RED } end
  if math.abs((st.gameSpeed or 1.0) - 1.0) > 0.05 then
    activeBadges[#activeBadges + 1] = { format("%.1fx", st.gameSpeed), COL_GREEN }
  end
  for i = #activeBadges, 1, -1 do
    local b = activeBadges[i]
    local f = theme.font("outfit", 9, 700)
    local bw = f:getWidth(b[1]) + 12
    if chipRight - bw > mx + 260 then
      chipRight = chipRight - bw
      drawSmallPill(chipRight, my + 18, b[1], b[2], 0.20)
      chipRight = chipRight - 6
    end
  end

  -- Hero Status Strip (48px)
  local stripY = my + headH
  local stripH = 48
  lg.setColor(16 / 255, 19 / 255, 32 / 255, 0.96)
  lg.rectangle("fill", mx + 12, stripY, mw - 24, stripH, 6, 6)
  lg.setColor(COL_BORDER[1], COL_BORDER[2], COL_BORDER[3], 0.72)
  lg.setLineWidth(1)
  lg.rectangle("line", mx + 12, stripY, mw - 24, stripH, 6, 6)

  local p = playerMod and playerMod.player
  local heroKey = p and (p.selectedHeroKey or p.characterKey) or "KNIGHT"
  local heroChar = (playerMod and playerMod.getCharacter and playerMod.getCharacter(heroKey)) or { name = "Herói" }
  local hName = heroChar.name or "Herói"
  local hLvl = p and (p.level or 1) or 1
  local hHp = p and max(0, floor((p.hp or 0) + 0.5)) or 0
  local hMaxHp = p and max(1, floor((p.maxHp or 100) + 0.5)) or 100
  local hpRatio = max(0, min(1, hHp / hMaxHp))

  -- Monogram badge
  lg.setColor(COL_AMETHYST[1], COL_AMETHYST[2], COL_AMETHYST[3], 0.22)
  lg.rectangle("fill", mx + 20, stripY + 8, 32, 32, 6, 6)
  lg.setColor(COL_AMETHYST[1], COL_AMETHYST[2], COL_AMETHYST[3], 0.92)
  lg.rectangle("line", mx + 20, stripY + 8, 32, 32, 6, 6)
  local mf = theme.font("cinzel", 14, 700)
  lg.setFont(mf)
  lg.printf(hName:sub(1, 1):upper(), mx + 20, stripY + 8 + (32 - mf:getHeight()) * 0.5, 32, "center")

  lg.setFont(theme.font("cinzel", 11.5, 700))
  lg.setColor(COL_TEXT[1], COL_TEXT[2], COL_TEXT[3], 1)
  lg.print(hName, mx + 60, stripY + 7)
  local nameW = theme.font("cinzel", 11.5, 700):getWidth(hName)
  local lvlPW = drawSmallPill(mx + 68 + nameW, stripY + 6, "NV. " .. tostring(hLvl), COL_GOLD, 0.20)
  if not isMobile then
    drawSmallPill(mx + 74 + nameW + lvlPW, stripY + 6, st.levelUpgradeMode == "auto" and "MODO AUTO" or "MODO TARÔ",
      st.levelUpgradeMode == "auto" and COL_CYAN or COL_GOLD, 0.16)
  end

  -- HP bar
  local barX = mx + 60
  local barY = stripY + 29
  local barW = isMobile and (mw - 90) or min(230, mw * 0.30)
  lg.setColor(38 / 255, 14 / 255, 18 / 255, 0.95)
  lg.rectangle("fill", barX, barY, barW, 10, 3, 3)
  lg.setColor(231 / 255, 76 / 255, 60 / 255, 0.95)
  lg.rectangle("fill", barX, barY, barW * hpRatio, 10, 3, 3)
  lg.setFont(theme.font("outfit", 9.2, 700))
  lg.setColor(COL_TEXT[1], COL_TEXT[2], COL_TEXT[3], 0.95)
  lg.print(format("%d / %d HP", hHp, hMaxHp), barX + barW + 8, barY - 2)

  -- Right-aligned active weapons strip (desktop)
  if not isMobile and p and p.weapons and #p.weapons > 0 then
    local wx = mx + mw - 22
    for i = #p.weapons, 1, -1 do
      local wp = p.weapons[i]
      local txt = format("%s v%d", tostring(wp.type or "?"), wp.count or 1)
      local f = theme.font("outfit", 8.8, 700)
      local pw = f:getWidth(txt) + 12
      if wx - pw > barX + barW + 96 then
        wx = wx - pw
        drawSmallPill(wx, stripY + 16, txt, COL_CYAN, 0.14)
        wx = wx - 5
      end
    end
  end

  -- 5-Tab Bar (34px)
  local tabY = stripY + stripH + 8
  local tabH = 32
  local tabGap = 6
  local tabW = (mw - 24 - tabGap * (#TABS - 1)) / #TABS
  for i = 1, #TABS do
    local t = TABS[i]
    local isAct = (st.activeTab == t.id)
    local lbl = isMobile and tostring(i) or t.label
    widgets.drawButton("dev_tab_" .. t.id, mx + 12 + (i - 1) * (tabW + tabGap), tabY, tabW, tabH, lbl,
      isAct and "tab_active" or "tab",
      function() M.setTab(t.id) end,
      { fontSize = isMobile and 10.5 or 9.2, noLift = true }
    )
  end

  -- Scrollable Content Viewport
  local footH = 26
  local contentX = mx + 14
  local contentY = tabY + tabH + 8
  local contentW = mw - 36 -- room for scrollbar on right
  local contentH = max(80, (my + mh - footH) - contentY)

  scrollBox.x = contentX
  scrollBox.y = contentY
  scrollBox.w = contentW
  scrollBox.h = contentH

  local curTab = st.activeTab or "encounters"
  local curScroll = tabScroll[curTab] or 0

  lg.push("all")
  lg.setScissor(contentX - 2, contentY, contentW + 10, contentH)

  local totalH = 0
  if curTab == "encounters" then
    totalH = drawEncountersTab(contentX, contentY - curScroll, contentW, isMobile, world, worldMod)
  elseif curTab == "levels" then
    totalH = drawLevelsTab(contentX, contentY - curScroll, contentW, isMobile, world, playerMod)
  elseif curTab == "cheats" then
    totalH = drawCheatsTab(contentX, contentY - curScroll, contentW, isMobile, world)
  elseif curTab == "waves" then
    totalH = drawWavesTab(contentX, contentY - curScroll, contentW, isMobile, world)
  elseif curTab == "perf" then
    totalH = drawPerfTab(contentX, contentY - curScroll, contentW, isMobile, world)
  end

  lg.setScissor()
  lg.pop()

  curMaxScroll = max(0, totalH - contentH + 10)
  if curScroll > curMaxScroll then
    tabScroll[curTab] = curMaxScroll
  end

  -- Scrollbar thumb
  if curMaxScroll > 0 then
    local sbX = contentX + contentW + 4
    local sbW = 5
    lg.setColor(1, 1, 1, 0.08)
    lg.rectangle("fill", sbX, contentY, sbW, contentH, 2.5, 2.5)
    local ratio = contentH / (contentH + curMaxScroll)
    local thumbH = max(26, contentH * ratio)
    local thumbY = contentY + (contentH - thumbH) * (min(curScroll, curMaxScroll) / curMaxScroll)
    lg.setColor(COL_AMETHYST[1], COL_AMETHYST[2], COL_AMETHYST[3], 0.72)
    lg.rectangle("fill", sbX, thumbY, sbW, thumbH, 2.5, 2.5)
  end

  -- Footer
  lg.setColor(1, 1, 1, 0.07)
  lg.rectangle("fill", mx + 14, my + mh - footH, mw - 28, 1)
  lg.setFont(theme.font("outfit", 9.8, 400))
  lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.88)
  lg.printf("[W+5] Console  •  [1-5] Abas  •  [Roda/Arrastar] Rolar  •  [F3] Telemetria  •  [ESC] Fechar",
    mx + 14, my + mh - footH + 6, mw - 28, "center")
end

return M
