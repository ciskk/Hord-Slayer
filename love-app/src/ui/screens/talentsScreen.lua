-- Astrolábio das Almas & Forja do Destino (1:1 HTML5 parity)
-- 14 nodes, 77 total ranks across Guerra, Égide, Destino constellations.
-- Desktop: 2-pillar Bento Grid (Star Map + Forge / Blessings Codex).
-- Mobile Portrait: stacked vertical layout + Blessings Compendium Modal Drawer.

local lg = love.graphics
local theme = require("src.ui.theme")
local vectorIcons = require("src.ui.vectorIcons")
local widgets = require("src.ui.widgets")
local i18n = require("src.core.i18n")
local progression = require("src.systems.progression")
local csw = require("src.ui.screens.charSelectWidgets")
local aw = require("src.ui.screens.astrolabeWidgets")
local vg = require("src.render.vg")

local M = {}

local cos = math.cos
local sin = math.sin
local abs = math.abs
local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil
local sqrt = math.sqrt
local TAU = math.pi * 2

-- Exact ASTROLABE_NODE_COORDS from talentsModal.js:132-152 (0..1 of viewport)
local NODE_COORDS = {
  -- Guerra (NW & N)
  damage    = { 0.38, 0.34 },
  crit      = { 0.23, 0.25 },
  cooldown  = { 0.44, 0.18 },
  execute   = { 0.14, 0.15 },
  -- Égide (SW & S)
  hp        = { 0.35, 0.64 },
  armor     = { 0.20, 0.68 },
  speed     = { 0.40, 0.82 },
  regen     = { 0.16, 0.84 },
  phoenix   = { 0.28, 0.93 },
  -- Destino (E & NE/SE)
  magnet    = { 0.65, 0.50 },
  gold      = { 0.77, 0.34 },
  xp        = { 0.77, 0.66 },
  reroll    = { 0.89, 0.23 },
  transmute = { 0.89, 0.77 },
}

local BRANCH_COLORS = {
  guerra  = { 231/255, 76/255,  60/255  }, -- #e74c3c
  egide   = { 46/255,  204/255, 113/255 }, -- #2ecc71
  destino = { 168/255, 85/255,  247/255 }, -- #a855f7
}

local BRANCH_TAB_TEXT = {
  all     = { 0/255,   245/255, 212/255 }, -- #00f5d4
  guerra  = { 255/255, 118/255, 117/255 }, -- #ff7675
  egide   = { 85/255,  239/255, 196/255 }, -- #55efc4
  destino = { 214/255, 162/255, 232/255 }, -- #d6a2e8
}

local BRANCH_CONST_ICON = {
  guerra  = "const_guerra",
  egide   = "const_egide",
  destino = "const_destino",
}

local BRANCH_GRAD = {
  all     = aw.GRAD_TAB_ALL,
  guerra  = aw.GRAD_TAB_GUERRA,
  egide   = aw.GRAD_TAB_EGIDE,
  destino = aw.GRAD_TAB_DESTINO,
}

local CONSTELLATION_ORDER = {
  { id = "guerra",  key = "contentUI.warConstellation",     col = BRANCH_COLORS.guerra },
  { id = "egide",   key = "contentUI.aegisConstellation",   col = BRANCH_COLORS.egide },
  { id = "destino", key = "contentUI.destinyConstellation", col = BRANCH_COLORS.destino },
}

local COL_CYAN     = { 0/255,   245/255, 212/255 }
local COL_GOLD     = { 255/255, 209/255, 102/255 }
local COL_PURPLE   = { 192/255, 132/255, 252/255 }
local COL_CRIMSON  = { 255/255, 118/255, 117/255 }
local COL_GREEN    = { 46/255,  204/255, 113/255 }
local COL_WHITE    = { 1, 1, 1 }
local COL_RUNE     = { 237/255, 242/255, 250/255 }
local COL_MUTED    = { 148/255, 163/255, 184/255 }
local COL_DIM      = { 100/255, 116/255, 139/255 }
local COL_SLATE    = { 203/255, 213/255, 225/255 }
local COL_LOCK_BD  = { 30/255,  38/255,  56/255  }
local COL_DARK_TXT = { 4/255,   5/255,   8/255   }

local selectedNodeId = "damage"
local activeBranch = "all" -- "all" | "guerra" | "egide" | "destino"
local forgeTab = "forge"   -- "forge" | "blessings"
local mobileBlessingsOpen = false

local clock = 0
local deterministicTime = nil

-- Pan & Zoom state (current + smooth target)
local panScale, panTx, panTy = 1.0, 0, 0
local targetScale, targetTx, targetTy = 1.0, 0, 0
local MIN_SCALE, MAX_SCALE = 0.5, 2.8

local isDraggingMap = false
local dragStartX, dragStartY = 0, 0
local dragInitTx, dragInitTy = 0, 0
local dragMoved = 0
local mapTouches = {}
local pinchStartDist = nil
local pinchStartMidX, pinchStartMidY = 0, 0
local pinchStartScale, pinchStartTx, pinchStartTy = 1.0, 0, 0

local lastMouseX, lastMouseY = 0, 0
local mapBox = { x = 0, y = 0, w = 400, h = 400 }
local forgeBox = { x = 0, y = 0, w = 400, h = 400 }
local forgeScroll, forgeMaxScroll = 0, 0
local blessScroll, blessMaxScroll = 0, 0
local drawerScroll, drawerMaxScroll = 0, 0
local drawerBox = { x = 0, y = 0, w = 0, h = 0 }

local onCloseCb = nil

-- Helpers
local function stripLeadingStar(str)
  if type(str) ~= "string" then return "" end
  return (str:gsub("^✦%s*", ""):gsub("^%*%s*", ""))
end

local function curClock()
  return deterministicTime ~= nil and deterministicTime or clock
end

function M.setOnClose(cb)
  onCloseCb = cb
end

function M.setDeterministicTime(t)
  deterministicTime = t
  if t ~= nil then clock = t end
end

function M.selectNode(id, shouldFocus)
  if NODE_COORDS[id] then
    selectedNodeId = id
    forgeScroll = 0
    if shouldFocus then
      M.focusNode(id)
    end
  end
end

function M.setForgeTab(tab)
  if tab == "forge" or tab == "blessings" then
    forgeTab = tab
    if tab == "blessings" then blessScroll = 0 else forgeScroll = 0 end
  end
end

function M.setMobileBlessingsOpen(flag)
  mobileBlessingsOpen = not not flag
  if mobileBlessingsOpen then drawerScroll = 0 end
end

function M.isMobileBlessingsOpen()
  return mobileBlessingsOpen
end

function M.setBranch(branch, autoFocus)
  if branch == "all" or branch == "guerra" or branch == "egide" or branch == "destino" then
    activeBranch = branch
    if autoFocus then
      if branch == "all" then
        M.recenter()
      else
        for _, t in ipairs(progression.getTalents()) do
          if t.constellation == branch then
            selectedNodeId = t.id
            M.focusNode(t.id)
            break
          end
        end
      end
    end
  end
end

function M.getPanZoom()
  return { scale = panScale, tx = panTx, ty = panTy, targetScale = targetScale, targetTx = targetTx, targetTy = targetTy }
end

function M.recenter(immediate)
  targetScale, targetTx, targetTy = 1.0, 0, 0
  if immediate then
    panScale, panTx, panTy = 1.0, 0, 0
  end
end

function M.focusNode(nodeId, immediate)
  local c = NODE_COORDS[nodeId]
  if not c then return end
  local vpW, vpH = mapBox.w, mapBox.h
  if vpW <= 10 or vpH <= 10 then return end
  local tx0 = c[1] * vpW
  local ty0 = c[2] * vpH
  targetScale = max(1.15, min(MAX_SCALE, panScale))
  targetTx = (vpW * 0.5) - (tx0 * targetScale)
  targetTy = (vpH * 0.5) - (ty0 * targetScale)
  if immediate then
    panScale, panTx, panTy = targetScale, targetTx, targetTy
  end
end

function M.open(defaultNodeId)
  if defaultNodeId and NODE_COORDS[defaultNodeId] then
    selectedNodeId = defaultNodeId
  end
  activeBranch = "all"
  forgeTab = "forge"
  mobileBlessingsOpen = false
  forgeScroll, blessScroll, drawerScroll = 0, 0, 0
  M.recenter(true)
end

function M.update(dt)
  if deterministicTime == nil then
    clock = clock + dt
  end
  if not isDraggingMap and not pinchStartDist then
    local k = min(1, dt * 10)
    panScale = panScale + (targetScale - panScale) * k
    panTx = panTx + (targetTx - panTx) * k
    panTy = panTy + (targetTy - panTy) * k
    if abs(targetScale - panScale) < 0.0008 then panScale = targetScale end
    if abs(targetTx - panTx) < 0.1 then panTx = targetTx end
    if abs(targetTy - panTy) < 0.1 then panTy = targetTy end
  end
end

local function formatTalentStatValue(id, lvl)
  if id == "damage" then return i18n.formatNumber(lvl * 5)
  elseif id == "crit" then return i18n.formatNumber(lvl * 2)
  elseif id == "cooldown" then return i18n.formatNumber(lvl * 2)
  elseif id == "execute" then return i18n.formatNumber(lvl * 8)
  elseif id == "hp" then return i18n.formatNumber(lvl * 4)
  elseif id == "armor" then return i18n.formatNumber(lvl)
  elseif id == "speed" then return i18n.formatNumber(lvl * 2.5)
  elseif id == "regen" then return i18n.formatNumber(lvl * 0.5)
  elseif id == "phoenix" then return lvl > 0 and i18n.t("talents.phoenix.value1") or i18n.t("talents.phoenix.value2")
  elseif id == "magnet" then return i18n.formatNumber(lvl * 20)
  elseif id == "gold" then return i18n.formatNumber(lvl * 5)
  elseif id == "xp" then return i18n.formatNumber(lvl * 4)
  elseif id == "reroll" then return i18n.formatNumber(lvl)
  elseif id == "transmute" then return lvl > 0 and i18n.t("talents.transmute.value1") or i18n.t("talents.transmute.value2")
  end
  return tostring(lvl)
end

local function formatNodeReadout(id, lvl)
  if id == "phoenix" or id == "transmute" then
    return formatTalentStatValue(id, lvl)
  end
  return i18n.t("talents." .. id .. ".value1", { value1 = formatTalentStatValue(id, lvl) })
end

local function branchCounts(constName)
  local cur, tot = 0, 0
  for _, t in ipairs(progression.getTalents()) do
    if t.constellation == constName then
      cur = cur + progression.getTalentLevel(t.id)
      tot = tot + (t.maxLvl or 1)
    end
  end
  return cur, tot
end

local function totalCounts()
  local cur, tot, activeNodes = 0, 0, 0
  local talents = progression.getTalents()
  for _, t in ipairs(talents) do
    local lv = progression.getTalentLevel(t.id)
    cur = cur + lv
    tot = tot + (t.maxLvl or 1)
    if lv > 0 then activeNodes = activeNodes + 1 end
  end
  return cur, tot, activeNodes, #talents
end

local function constellationLabel(id)
  if id == "guerra" then return i18n.t("contentUI.warConstellation")
  elseif id == "egide" then return i18n.t("contentUI.aegisConstellation")
  elseif id == "destino" then return i18n.t("contentUI.destinyConstellation")
  end
  return i18n.t("contentUI.astralConstellation")
end

local function nodeScreenPos(id, vpX, vpY, vpW, vpH)
  local c = NODE_COORDS[id] or { 0.5, 0.5 }
  return vpX + panTx + (c[1] * vpW) * panScale, vpY + panTy + (c[2] * vpH) * panScale
end

-- Draw a single 3D circular astrolabe node (exact talents.css:755-918)
local function drawAstrolabeNode(t, nx, ny, vpX, vpY, vpW, vpH, isMobile, tm)
  local bCol = BRANCH_COLORS[t.constellation] or COL_GOLD
  local lvl = progression.getTalentLevel(t.id)
  local maxL = t.maxLvl or 1
  local isMax = lvl >= maxL
  local unlocked = progression.isTalentUnlocked(t.id)
  local isLocked = not unlocked
  local isInvested = lvl > 0
  local isSel = (t.id == selectedNodeId)
  local dimmed = (activeBranch ~= "all" and activeBranch ~= t.constellation)

  local baseD = t.isKeystone and (isMobile and 50 or 54) or (isMobile and 44 or 48)
  local baseR = baseD * 0.5 * panScale
  local ns = panScale * (isSel and 1.24 or 1.0)
  local r = baseR * (isSel and 1.24 or 1.0)

  -- Register hitbox clamped inside viewport
  local rx1 = max(vpX + 2, nx - r)
  local ry1 = max(vpY + 2, ny - r)
  local rx2 = min(vpX + vpW - 2, nx + r)
  local ry2 = min(vpY + vpH - 2, ny + r)
  if rx2 > rx1 and ry2 > ry1 then
    widgets.registerRect("tal_node_" .. t.id, rx1, ry1, rx2 - rx1, ry2 - ry1, function()
      if dragMoved <= 6 then
        selectedNodeId = t.id
        forgeTab = "forge"
        forgeScroll = 0
      end
    end)
  end

  local nodeAlpha = dimmed and 0.18 or (isLocked and 0.44 or 1.0)

  -- 1. Drop shadow & glow halos (drawn behind node body)
  if not dimmed then
    if isSel then
      lg.setColor(bCol[1], bCol[2], bCol[3], 0.18)
      lg.circle("fill", nx, ny, r + 16 * panScale, 36)
      lg.setColor(bCol[1], bCol[2], bCol[3], 0.28)
      lg.circle("fill", nx, ny, r + 9 * panScale, 36)
      lg.setColor(1, 1, 1, 0.26)
      lg.circle("fill", nx, ny, r + 4 * panScale, 36)
    elseif isMax then
      lg.setColor(bCol[1], bCol[2], bCol[3], 0.24)
      lg.circle("fill", nx, ny, r + 10 * panScale, 32)
    elseif isInvested then
      lg.setColor(bCol[1], bCol[2], bCol[3], 0.22)
      lg.circle("fill", nx, ny, r + 7 * panScale, 30)
    end
  end
  lg.setColor(0, 0, 0, 0.65 * nodeAlpha)
  lg.circle("fill", nx, ny + 4 * ns, r, 28)

  -- 2. Keystone crown pulse ring (.keystone-crown-glow)
  if t.isKeystone and not dimmed then
    local pulse = 0.5 - 0.5 * cos(tm * (TAU / 2.5))
    local kr = r + (5 + pulse * 4) * ns
    local ka = (0.36 + pulse * 0.54) * (isLocked and 0.55 or 1.0)
    lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], ka)
    lg.setLineWidth(1.5 * panScale)
    lg.circle("line", nx, ny, kr, 36)
    lg.setLineWidth(1)
  end

  -- 3. Selected node orbital ring (.astrolabe-node.active::after)
  if isSel and not dimmed then
    local op = 0.5 - 0.5 * cos(tm * (TAU / 3.0))
    local orad = r + (6 + op * 3) * ns
    lg.setColor(bCol[1], bCol[2], bCol[3], 0.58 + op * 0.40)
    lg.setLineWidth(1.6 * panScale)
    lg.circle("line", nx, ny, orad, 36)
    lg.setLineWidth(1)
  end

  -- 4. 3D Radial Sphere Fill
  local gradDesc = aw.getNodeGrad(t.constellation, isMax)
  vg.push()
  vg.setIdentity()
  gradDesc.x0 = nx - r * 0.30
  gradDesc.y0 = ny - r * 0.40
  gradDesc.r0 = 0
  gradDesc.x1 = nx
  gradDesc.y1 = ny
  gradDesc.r1 = r * 1.15
  vg.setAlpha(nodeAlpha)
  vg.setFillGradient(gradDesc)
  vg.fillCircle(nx, ny, r, 32)
  vg.setFillGradient(nil)
  vg.setAlpha(1)
  vg.pop()

  -- Top specular sheen
  lg.setColor(1, 1, 1, 0.14 * nodeAlpha)
  lg.arc("line", "open", nx, ny, r - 1.4, -2.55, -0.59, 16)

  -- 5. Border (white if selected, dashed if locked, gold if keystone, branch color if invested)
  local lw = (isSel and 2.3 or (t.isKeystone and 2.4 or 1.8)) * panScale
  if isSel then
    lg.setColor(1, 1, 1, dimmed and 0.35 or 1)
    lg.setLineWidth(lw)
    lg.circle("line", nx, ny, r, 34)
  elseif isLocked then
    local lockBd = t.isKeystone and { COL_GOLD[1], COL_GOLD[2], COL_GOLD[3] } or COL_LOCK_BD
    aw.strokeDashedCircle(nx, ny, r, lockBd, dimmed and 0.16 or (t.isKeystone and 0.52 or 0.72), lw)
  else
    local bdCol = t.isKeystone and COL_GOLD or (isMax and BRANCH_TAB_TEXT[t.constellation] or (isInvested and bCol or { 1, 1, 1 }))
    local bdA = dimmed and 0.16 or (isInvested and 0.96 or (t.isKeystone and 0.95 or 0.24))
    lg.setColor(bdCol[1], bdCol[2], bdCol[3], bdA)
    lg.setLineWidth(lw)
    lg.circle("line", nx, ny, r, 34)
  end
  lg.setLineWidth(1)

  -- 6. Rune icon inside node (above level readout)
  local iconSz = (isMobile and 17.5 or 19.5) * ns
  local iconY = ny - 5.2 * ns
  if isInvested and not dimmed then
    vectorIcons.drawTalentRune(t.id, nx, iconY, iconSz * 1.12, bCol, 0.38)
  end
  vectorIcons.drawTalentRune(t.id, nx, iconY, iconSz, COL_RUNE, nodeAlpha * (isLocked and 0.78 or 0.98))

  -- 7. Level readout or padlock INSIDE the circle (below rune)
  if isLocked then
    vectorIcons.drawNavIcon("lock", nx, ny + 11.2 * ns, 9.5 * ns, { 140/255, 148/255, 168/255 }, nodeAlpha * 0.95)
  else
    local fSize = max(6.5, (isMobile and 7.5 or 8.0) * ns)
    local rf = theme.font("mono", fSize, 800)
    lg.setFont(rf)
    local rStr = tostring(lvl) .. "/" .. tostring(maxL)
    local txtCol = isInvested and COL_GOLD or COL_MUTED
    lg.setColor(txtCol[1], txtCol[2], txtCol[3], nodeAlpha)
    lg.printf(rStr, nx - r, ny + 7.2 * ns, r * 2, "center")
  end
end

-- Draw Forge Panel (Mode 1 of Pillar 2)
local function drawForgePanel(px, py, pw, ph, sel, isMobile, audioMod, tm)
  local bCol = BRANCH_COLORS[sel.constellation] or COL_GOLD
  local lvl = progression.getTalentLevel(sel.id)
  local maxL = sel.maxLvl or 1
  local isMax = lvl >= maxL
  local unlocked = progression.isTalentUnlocked(sel.id)
  local cost = progression.getTalentCost(sel.id, lvl)
  local gold = progression.getGold()
  local canAfford = unlocked and not isMax and gold >= cost

  local btnH = isMobile and 36 or 42
  local footerH = btnH + (isMobile and 10 or 16)
  local scrollX, scrollY, scrollW, scrollH = px, py, pw, max(40, ph - footerH)

  -- Calculate total content height to clamp scroll smoothly
  local padX = isMobile and 2 or 2
  local contentW = pw - (isMobile and 4 or 8)
  local showH = isMobile and 56 or 72
  local cardPad = isMobile and 6 or 10
  local descF = theme.font("outfit", isMobile and 9.5 or 11.0, 400)
  local _, descLines = descF:getWrap(i18n.t("talents." .. sel.id .. ".description"), contentW - cardPad * 2)
  local card1H = (isMobile and 22 or 26) + max(1, #descLines) * descF:getHeight() + cardPad
  local card2H = isMobile and 68 or 86
  local loreTxt = i18n.t("talents." .. sel.id .. ".lore")
  local hasLore = (loreTxt and loreTxt ~= "" and loreTxt ~= ("talents." .. sel.id .. ".lore"))
  local loreF = theme.font("italic", isMobile and 9.0 or 10.0, 400)
  local loreQ = hasLore and ('"' .. loreTxt .. '"') or ""
  local loreLines = {}
  if hasLore then
    local _, wrapped = loreF:getWrap(loreQ, contentW - cardPad * 2 - 12)
    loreLines = wrapped or {}
  end
  local card3H = hasLore and ((isMobile and 20 or 24) + max(1, #loreLines) * loreF:getHeight() + cardPad) or 0
  local gap = isMobile and 5 or 8
  local totalH = showH + gap + card1H + gap + card2H + (hasLore and (gap + card3H) or 0) + 4
  forgeMaxScroll = max(0, totalH - scrollH)
  forgeScroll = max(0, min(forgeMaxScroll, forgeScroll))

  local clipped = theme.setSafeScissor(scrollX - 1, scrollY, scrollW + 2, scrollH)
  if clipped then
    local cy = scrollY - forgeScroll

    -- 1. Showcase Header
    local pillF = theme.font("cinzel", isMobile and 7.5 or 8.5, 800)
    local constTxt = constellationLabel(sel.constellation):upper()
    local cIcon = BRANCH_CONST_ICON[sel.constellation] or "const_guerra"
    local pillW = 12 + 12 + 5 + pillF:getWidth(constTxt) + 10
    local pillH = isMobile and 17 or 19
    lg.setColor(0, 0, 0, 0.55)
    lg.rectangle("fill", px + padX, cy, pillW, pillH, 4, 4)
    lg.setColor(bCol[1], bCol[2], bCol[3], 0.92)
    lg.setLineWidth(1.0)
    lg.rectangle("line", px + padX, cy, pillW, pillH, 4, 4)
    aw.drawIcon(cIcon, px + padX + 12, cy + pillH * 0.5, isMobile and 10 or 12, bCol, 1)
    lg.setFont(pillF)
    lg.print(constTxt, px + padX + 22, cy + (pillH - pillF:getHeight()) * 0.5)

    local rowY = cy + pillH + (isMobile and 4 or 7)
    local sockSz = isMobile and 36 or 48
    local sockR = isMobile and 8 or 12

    -- Socket glow + radial gradient + rune icon
    lg.setColor(bCol[1], bCol[2], bCol[3], 0.22)
    lg.rectangle("fill", px + padX - 2, rowY - 2, sockSz + 4, sockSz + 4, sockR + 2, sockR + 2)
    aw.fillGradRoundRect(px + padX, rowY, sockSz, sockSz, sockR, aw.getNodeGrad("default", false),
      px + padX + sockSz * 0.35, rowY + sockSz * 0.3, 0,
      px + padX + sockSz * 0.5, rowY + sockSz * 0.5, sockSz * 0.8)
    lg.setColor(bCol[1], bCol[2], bCol[3], 0.95)
    lg.setLineWidth(1.8)
    lg.rectangle("line", px + padX, rowY, sockSz, sockSz, sockR, sockR)
    lg.setLineWidth(1)
    vectorIcons.drawTalentRune(sel.id, px + padX + sockSz * 0.5, rowY + sockSz * 0.5, isMobile and 19 or 26, bCol, 1)

    -- Talent Title (auto-scaled so long names never clip) + Subtitle
    local tx = px + padX + sockSz + (isMobile and 8 or 12)
    local availTW = contentW - sockSz - (isMobile and 12 or 16)
    local tStr = i18n.t("talents." .. sel.id .. ".name"):upper()
    local nSz = isMobile and 13 or 17
    local nf = theme.font("deco", nSz, 900)
    while nf:getWidth(tStr) > availTW and nSz > 11 do
      nSz = nSz - 1
      nf = theme.font("deco", nSz, 900)
    end
    lg.setFont(nf)
    local nameY = rowY + (isMobile and 2 or 5)
    lg.setColor(bCol[1], bCol[2], bCol[3], 0.38)
    lg.print(tStr, tx + 1, nameY + 1)
    lg.setColor(1, 1, 1, 1)
    lg.print(tStr, tx, nameY)

    local subF = theme.font("outfit", isMobile and 8.0 or 10.0, 400)
    lg.setFont(subF)
    lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
    lg.print(i18n.t("contentUI.permanentChannel"), tx, nameY + nf:getHeight() + 1)

    -- Subtle divider under showcase header
    local divY = cy + showH - 2
    lg.setColor(1, 1, 1, 0.08)
    lg.setLineWidth(1)
    lg.line(px + padX, divY, px + contentW, divY)

    -- 2. Card 1: BÊNÇÃO CÓSMICA
    local c1y = cy + showH + gap
    aw.drawChamferPanel(px + padX, c1y, contentW, card1H, 8, nil, { 0, 245/255, 212/255, 0.18 }, 1, aw.GRAD_INFO_CARD)
    local tagF = theme.font("cinzel", isMobile and 7.5 or 8.5, 800)
    lg.setFont(tagF)
    lg.setColor(bCol[1], bCol[2], bCol[3], 0.96)
    lg.print(i18n.t("contentUI.cosmicBlessing"):upper(), px + padX + cardPad, c1y + 7)

    local stLbl = i18n.t("talents." .. sel.id .. ".statLabel"):upper()
    local sbF = theme.font("outfit", isMobile and 7.5 or 8.5, 800)
    local sbW = sbF:getWidth(stLbl) + 14
    local sbH = isMobile and 14 or 16
    local sbX = px + contentW - sbW - cardPad + 2
    lg.setColor(0, 0, 0, 0.55)
    lg.rectangle("fill", sbX, c1y + 6, sbW, sbH, 4, 4)
    lg.setColor(bCol[1], bCol[2], bCol[3], 0.45)
    lg.setLineWidth(1)
    lg.rectangle("line", sbX, c1y + 6, sbW, sbH, 4, 4)
    lg.setFont(sbF)
    lg.setColor(bCol[1], bCol[2], bCol[3], 1)
    lg.printf(stLbl, sbX, c1y + 6 + (sbH - sbF:getHeight()) * 0.5, sbW, "center")

    lg.setFont(descF)
    lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
    lg.printf(i18n.t("talents." .. sel.id .. ".description"), px + padX + cardPad, c1y + (isMobile and 21 or 25), contentW - cardPad * 2, "left")

    -- 3. Card 2: TRANSCENDÊNCIA (ATUAL -> PRÓXIMO + segmented meter)
    local c2y = c1y + card1H + gap
    aw.drawChamferPanel(px + padX, c2y, contentW, card2H, 8, nil, { 0, 245/255, 212/255, 0.18 }, 1, aw.GRAD_INFO_CARD)
    lg.setFont(tagF)
    lg.setColor(bCol[1], bCol[2], bCol[3], 0.96)
    lg.print(i18n.t("contentUI.transcendence"):upper(), px + padX + cardPad, c2y + 7)

    local lvlTag = isMax and i18n.t("contentUI.peak") or i18n.t("contentUI.levelProgress", { value1 = lvl, value2 = maxL })
    local ltCol = isMax and COL_GOLD or COL_CYAN
    local ltF = theme.font("mono", isMobile and 7.5 or 8.5, 800)
    local ltW = ltF:getWidth(lvlTag) + 14
    local ltH = isMobile and 14 or 16
    local ltX = px + contentW - ltW - cardPad + 2
    lg.setColor(ltCol[1], ltCol[2], ltCol[3], 0.12)
    lg.rectangle("fill", ltX, c2y + 6, ltW, ltH, 4, 4)
    lg.setColor(ltCol[1], ltCol[2], ltCol[3], 0.44)
    lg.rectangle("line", ltX, c2y + 6, ltW, ltH, 4, 4)
    lg.setFont(ltF)
    lg.setColor(ltCol[1], ltCol[2], ltCol[3], 1)
    lg.printf(lvlTag, ltX, c2y + 6 + (ltH - ltF:getHeight()) * 0.5, ltW, "center")

    -- Comparison inner box
    local compX = px + padX + cardPad
    local compY = c2y + (isMobile and 23 or 27)
    local compW = contentW - cardPad * 2
    local compH = isMobile and 30 or 38
    lg.setColor(6/255, 10/255, 22/255, 0.72)
    lg.rectangle("fill", compX, compY, compW, compH, 6, 6)
    lg.setColor(1, 1, 1, 0.06)
    lg.rectangle("line", compX, compY, compW, compH, 6, 6)

    local lblF = theme.font("outfit", isMobile and 6.8 or 8.0, 800)
    local valF = theme.font("mono", isMobile and 10.5 or 12.0, 800)
    local curStr = formatNodeReadout(sel.id, lvl)
    local nextStr = isMax and i18n.t("contentUI.max") or formatNodeReadout(sel.id, lvl + 1)

    lg.setFont(lblF)
    lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
    lg.print(i18n.t("contentUI.current"):upper(), compX + 10, compY + 4)
    lg.printf(i18n.t("contentUI.next"):upper(), compX, compY + 4, compW - 10, "right")

    lg.setFont(valF)
    lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 1)
    lg.print(curStr, compX + 10, compY + (isMobile and 14 or 17))
    -- Vector arrow right
    aw.drawIcon("arrow_right", compX + compW * 0.5, compY + compH * 0.5, isMobile and 11 or 13, bCol, 0.95)
    -- Next value bright emerald green w/ soft glow
    lg.setColor(COL_GREEN[1], COL_GREEN[2], COL_GREEN[3], 0.35)
    lg.printf(nextStr, compX + 0.8, compY + (isMobile and 14.8 or 17.8), compW - 10, "right")
    lg.setColor(COL_GREEN[1], COL_GREEN[2], COL_GREEN[3], 1)
    lg.printf(nextStr, compX, compY + (isMobile and 14 or 17), compW - 10, "right")

    -- Segmented crystal meter (maxLvl cells, max width 18px)
    local meterY = compY + compH + (isMobile and 6 or 8)
    local pGap = 4
    local cellW = min(18, (compW - (maxL - 1) * pGap) / max(1, maxL))
    for i = 1, maxL do
      local mx = compX + (i - 1) * (cellW + pGap)
      local filled = (i <= lvl)
      if filled then
        lg.setColor(bCol[1], bCol[2], bCol[3], 0.35)
        lg.rectangle("fill", mx - 1, meterY - 1, cellW + 2, 8, 2, 2)
        lg.setColor(bCol[1], bCol[2], bCol[3], 0.98)
      else
        lg.setColor(1, 1, 1, 0.11)
      end
      lg.rectangle("fill", mx, meterY, cellW, 6, 2, 2)
    end

    -- 4. Card 3: GRIMÓRIO DO VÁCUO (Lore)
    if hasLore then
      local c3y = c2y + card2H + gap
      aw.drawChamferPanel(px + padX, c3y, contentW, card3H, 8, nil, { 0, 245/255, 212/255, 0.16 }, 1, aw.GRAD_INFO_CARD)
      lg.setFont(tagF)
      lg.setColor(bCol[1], bCol[2], bCol[3], 0.92)
      lg.print(i18n.t("contentUI.voidGrimoire"):upper(), px + padX + cardPad, c3y + 7)

      local lqY = c3y + (isMobile and 20 or 24)
      local lqH = max(14, #loreLines * loreF:getHeight())
      lg.setColor(bCol[1], bCol[2], bCol[3], 0.92)
      lg.rectangle("fill", px + padX + cardPad, lqY, 2, lqH)
      lg.setFont(loreF)
      lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.98)
      lg.printf(loreQ, px + padX + cardPad + 10, lqY, contentW - cardPad * 2 - 12, "left")
    end

    -- Thin scrollbar if overflowing
    if forgeMaxScroll > 0 then
      local sbTrackH = scrollH - 4
      local sbH = max(24, sbTrackH * (scrollH / totalH))
      local sbY = scrollY + 2 + (forgeScroll / forgeMaxScroll) * (sbTrackH - sbH)
      lg.setColor(0, 245/255, 212/255, 0.34)
      lg.rectangle("fill", px + pw - 4, sbY, 3, sbH, 1.5, 1.5)
    end
  end
  theme.setSafeScissor()

  -- 5. Fixed Bottom Forge CTA
  local footY = py + ph - footerH
  lg.setColor(1, 1, 1, 0.08)
  lg.setLineWidth(1)
  lg.line(px, footY, px + pw, footY)
  local btnY = footY + (footerH - btnH) * 0.5 + 1

  local state, lbl, costStr
  if isMax then
    state = "max"
    lbl = i18n.t("contentUI.peakReached"):upper()
  elseif not unlocked then
    state = "locked"
    local pName = sel.parent and i18n.t("talents." .. tostring(sel.parent) .. ".name"):upper() or i18n.t("contentUI.parentNode"):upper()
    lbl = i18n.t("contentUI.requires", { value1 = pName }):upper()
  elseif not canAfford then
    state = "insufficient"
    lbl = i18n.t("contentUI.missingSouls", { value1 = i18n.formatNumber(cost), value2 = i18n.formatNumber(cost - gold) }):upper()
  else
    state = "ready"
    lbl = i18n.t("contentUI.forgeSoulsBullet"):upper()
    costStr = i18n.formatNumber(cost)
  end

  aw.drawForgeHeroButton("tal_buy", px, btnY, pw, btnH, state, lbl, costStr, tm, function()
    progression.buyTalent(sel.id, audioMod)
  end)
end

-- Draw Desktop Integrated Blessings Codex (Mode 2 of Pillar 2 — NO overlap bug!)
local function drawDesktopBlessingsCodex(px, py, pw, ph)
  local talents = progression.getTalents()
  local contentW = pw - 8

  -- Precompute summary chips
  local dmgLv   = progression.getTalentLevel("damage")
  local critLv  = progression.getTalentLevel("crit")
  local hpLv    = progression.getTalentLevel("hp")
  local armLv   = progression.getTalentLevel("armor")
  local spdLv   = progression.getTalentLevel("speed")
  local goldLv  = progression.getTalentLevel("gold")

  local chips = {
    { icon = "stat_dmg",   txt = i18n.t("contentUI.damageBonus", { value1 = i18n.formatNumber(dmgLv * 5) }),     fg = COL_CRIMSON, bg = { 255/255, 118/255, 117/255, 0.10 }, bd = { 255/255, 118/255, 117/255, 0.34 } },
    { icon = "stat_crit",  txt = i18n.t("contentUI.critBonus",   { value1 = i18n.formatNumber(critLv * 2) }),    fg = COL_CRIMSON, bg = { 255/255, 118/255, 117/255, 0.10 }, bd = { 255/255, 118/255, 117/255, 0.34 } },
    { icon = "stat_hp",    txt = i18n.t("contentUI.hpBonus",     { value1 = i18n.formatNumber(hpLv * 4) }),      fg = { 85/255, 239/255, 196/255 }, bg = { 85/255, 239/255, 196/255, 0.10 }, bd = { 85/255, 239/255, 196/255, 0.34 } },
    { icon = "stat_armor", txt = i18n.t("contentUI.armorBonus",  { value1 = i18n.formatNumber(armLv) }),         fg = { 85/255, 239/255, 196/255 }, bg = { 85/255, 239/255, 196/255, 0.10 }, bd = { 85/255, 239/255, 196/255, 0.34 } },
    { icon = "stat_spd",   txt = i18n.t("contentUI.speedBonus",  { value1 = i18n.formatNumber(spdLv * 2.5) }),   fg = { 255/255, 234/255, 167/255 }, bg = { 255/255, 234/255, 167/255, 0.10 }, bd = { 255/255, 234/255, 167/255, 0.34 } },
    { icon = "stat_util",  txt = i18n.t("contentUI.soulBonus",   { value1 = i18n.formatNumber(goldLv * 5) }),    fg = { 162/255, 155/255, 254/255 }, bg = { 162/255, 155/255, 254/255, 0.10 }, bd = { 162/255, 155/255, 254/255, 0.34 } },
  }

  local chipF = theme.font("outfit", 9.0, 800)
  local chipLayout = {}
  local stripPad = 8
  local stripMaxW = contentW - stripPad * 2
  local cx, cy = 0, 0
  local chipH, chipGap = 20, 5
  for _, ch in ipairs(chips) do
    local cw = 8 + 11 + 5 + chipF:getWidth(ch.txt) + 8
    if cx > 0 and cx + cw > stripMaxW then
      cx = 0
      cy = cy + chipH + chipGap
    end
    chipLayout[#chipLayout + 1] = { ch = ch, ox = cx, oy = cy, w = cw }
    cx = cx + cw + chipGap
  end
  local stripH = stripPad * 2 + cy + chipH

  -- Group active talents by constellation
  local groups = {}
  local totalActive = 0
  for _, cMeta in ipairs(CONSTELLATION_ORDER) do
    local cAll, cAct = 0, {}
    for _, t in ipairs(talents) do
      if t.constellation == cMeta.id then
        cAll = cAll + 1
        local lv = progression.getTalentLevel(t.id)
        if lv > 0 then
          cAct[#cAct + 1] = { t = t, lv = lv }
          totalActive = totalActive + 1
        end
      end
    end
    if #cAct > 0 then
      groups[#groups + 1] = { meta = cMeta, total = cAll, active = cAct }
    end
  end

  local headerH = 52
  local cardH = 42
  local cardGap = 6
  local grpTitleH = 20
  local totalH = headerH + 10 + stripH + 12
  if totalActive == 0 then
    totalH = totalH + 150
  else
    for gi, g in ipairs(groups) do
      totalH = totalH + grpTitleH + #g.active * cardH + (#g.active - 1) * cardGap + (gi < #groups and 12 or 8)
    end
  end
  blessMaxScroll = max(0, totalH - ph)
  blessScroll = max(0, min(blessMaxScroll, blessScroll))

  local clipped = theme.setSafeScissor(px - 1, py, pw + 2, ph)
  if clipped then
    local y = py - blessScroll

    -- Header
    local eyF = theme.font("cinzel", 8.0, 800)
    lg.setFont(eyF)
    lg.setColor(COL_PURPLE[1], COL_PURPLE[2], COL_PURPLE[3], 1)
    lg.print(i18n.t("contentUI.celestialCodex"):upper(), px + 2, y)

    local tiF = theme.font("cinzel", 14.0, 900)
    lg.setFont(tiF)
    lg.setColor(241/255, 245/255, 249/255, 1)
    lg.print(i18n.t("contentUI.activeBlessings"):upper(), px + 2, y + 12)

    local dsF = theme.font("outfit", 9.5, 400)
    lg.setFont(dsF)
    lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
    lg.print(i18n.t("contentUI.bonusSum"), px + 2, y + 31)

    lg.setColor(1, 1, 1, 0.08)
    lg.setLineWidth(1)
    lg.line(px + 2, y + headerH - 2, px + contentW, y + headerH - 2)
    y = y + headerH + 8

    -- Summary Strip (6 global chips)
    lg.setColor(8/255, 14/255, 26/255, 0.78)
    lg.rectangle("fill", px + 2, y, contentW - 2, stripH, 8, 8)
    lg.setColor(192/255, 132/255, 252/255, 0.24)
    lg.setLineWidth(1)
    lg.rectangle("line", px + 2, y, contentW - 2, stripH, 8, 8)
    for _, cl in ipairs(chipLayout) do
      local ch = cl.ch
      local bx, by = px + 2 + stripPad + cl.ox, y + stripPad + cl.oy
      lg.setColor(ch.bg[1], ch.bg[2], ch.bg[3], ch.bg[4])
      lg.rectangle("fill", bx, by, cl.w, chipH, 4, 4)
      lg.setColor(ch.bd[1], ch.bd[2], ch.bd[3], ch.bd[4])
      lg.rectangle("line", bx, by, cl.w, chipH, 4, 4)
      aw.drawIcon(ch.icon, bx + 11, by + chipH * 0.5, 11, ch.fg, 1)
      lg.setFont(chipF)
      lg.setColor(ch.fg[1], ch.fg[2], ch.fg[3], 1)
      lg.print(ch.txt, bx + 20, by + (chipH - chipF:getHeight()) * 0.5)
    end
    y = y + stripH + 12

    if totalActive == 0 then
      local cxMid = px + contentW * 0.5
      aw.drawIcon("sparkle", cxMid, y + 32, 28, COL_PURPLE, 0.55)
      local nf = theme.font("outfit", 11, 700)
      lg.setFont(nf)
      lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
      lg.printf(i18n.t("contentUI.noBlessings"), px + 18, y + 58, contentW - 36, "center")
      theme.drawWrappedText(i18n.t("contentUI.forgeHint"), px + 20, y + 78, contentW - 40, theme.font("outfit", 10, 400), COL_DIM, "center", 3)
    else
      local gtF = theme.font("cinzel", 9.5, 800)
      local nameF = theme.font("outfit", 11.0, 800)
      local statF = theme.font("outfit", 9.5, 700)
      local pillF = theme.font("mono", 8.5, 800)

      for _, g in ipairs(groups) do
        local col = g.meta.col
        local gTitle = i18n.t(g.meta.key):upper()
        local gCount = "(" .. #g.active .. "/" .. g.total .. ")"
        lg.setFont(gtF)
        lg.setColor(col[1], col[2], col[3], 1)
        lg.print(gTitle, px + 4, y + 2)
        local cntX = px + 4 + gtF:getWidth(gTitle) + 6
        lg.setColor(col[1], col[2], col[3], 0.78)
        lg.print(gCount, cntX, y + 2)
        local lineStart = cntX + gtF:getWidth(gCount) + 8
        if lineStart < px + contentW - 4 then
          lg.setColor(1, 1, 1, 0.09)
          lg.line(lineStart, y + 8, px + contentW, y + 8)
        end
        y = y + grpTitleH

        for _, item in ipairs(g.active) do
          local t, lv = item.t, item.lv
          local locSz = 24
          local locX = px + contentW - locSz - 8
          local locY = y + (cardH - locSz) * 0.5

          local cardHit = (y + cardH > py and y < py + ph) and widgets.registerRect("bless_card_" .. t.id, px + 2, max(py, y), contentW - 2, min(y + cardH, py + ph) - max(py, y), function()
            selectedNodeId = t.id
            M.focusNode(t.id)
            forgeTab = "forge"
            forgeScroll = 0
          end) or { hovered = false }

          lg.setColor(cardHit.hovered and 18/255 or 12/255, cardHit.hovered and 30/255 or 20/255, cardHit.hovered and 54/255 or 36/255, 0.90)
          lg.rectangle("fill", px + 2, y, contentW - 2, cardH, 6, 6)
          lg.setColor(cardHit.hovered and 0 or 1, cardHit.hovered and 245/255 or 1, cardHit.hovered and 212/255 or 1, cardHit.hovered and 0.42 or 0.07)
          lg.setLineWidth(1)
          lg.rectangle("line", px + 2, y, contentW - 2, cardH, 6, 6)

          -- Icon wrap 28x28
          local ix, iy = px + 10, y + (cardH - 28) * 0.5
          lg.setColor(1, 1, 1, 0.05)
          lg.rectangle("fill", ix, iy, 28, 28, 5, 5)
          lg.setColor(col[1], col[2], col[3], 0.34)
          lg.rectangle("line", ix, iy, 28, 28, 5, 5)
          vectorIcons.drawTalentRune(t.id, ix + 14, iy + 14, 17, col, 1)

          -- Level pill & Locate button
          local lvTxt = i18n.t("contentUI.compactLevelProgress", { value1 = lv, value2 = t.maxLvl or 1 })
          local lvW = pillF:getWidth(lvTxt) + 12
          local lvX = locX - 6 - lvW
          local lvY = y + (cardH - 18) * 0.5
          lg.setColor(1, 1, 1, 0.07)
          lg.rectangle("fill", lvX, lvY, lvW, 18, 9, 9)
          lg.setFont(pillF)
          lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
          lg.printf(lvTxt, lvX, lvY + (18 - pillF:getHeight()) * 0.5, lvW, "center")

          -- Locate button 24x24
          local locHit = (y + cardH > py and y < py + ph) and widgets.registerRect("bless_loc_" .. t.id, locX, locY, locSz, locSz, function()
            selectedNodeId = t.id
            M.focusNode(t.id)
            forgeTab = "forge"
            forgeScroll = 0
          end) or { hovered = false }
          lg.setColor(locHit.hovered and 0 or 0, locHit.hovered and 245/255 or 245/255, locHit.hovered and 212/255 or 212/255, locHit.hovered and 1 or 0.12)
          lg.rectangle("fill", locX, locY, locSz, locSz, 4, 4)
          lg.setColor(0, 245/255, 212/255, locHit.hovered and 1 or 0.38)
          lg.rectangle("line", locX, locY, locSz, locSz, 4, 4)
          aw.drawIcon("locate", locX + locSz * 0.5, locY + locSz * 0.5, 13, locHit.hovered and COL_DARK_TXT or COL_CYAN, 1)

          -- Name & Bonus text
          local infoX = ix + 36
          local infoW = max(40, lvX - infoX - 8)
          lg.setFont(nameF)
          lg.setColor(241/255, 245/255, 249/255, 1)
          lg.print(i18n.t("talents." .. t.id .. ".name"), infoX, y + 7)
          lg.setFont(statF)
          lg.setColor(col[1], col[2], col[3], 1)
          lg.print(formatNodeReadout(t.id, lv), infoX, y + 23)

          y = y + cardH + cardGap
        end
        y = y + 6
      end
    end

    if blessMaxScroll > 0 then
      local sbTrackH = ph - 4
      local sbH = max(24, sbTrackH * (ph / totalH))
      local sbY = py + 2 + (blessScroll / blessMaxScroll) * (sbTrackH - sbH)
      lg.setColor(0, 245/255, 212/255, 0.34)
      lg.rectangle("fill", px + pw - 3, sbY, 3, sbH, 1.5, 1.5)
    end
  end
  theme.setSafeScissor()
end

-- Draw Mobile Blessings Compendium Drawer (.blessings-summary-drawer)
local function drawMobileBlessingsDrawer(viewW, viewH, tm)
  local talents = progression.getTalents()
  lg.setColor(4/255, 6/255, 12/255, 0.90)
  lg.rectangle("fill", 0, 0, viewW, viewH)

  local pad = 12
  local dw = viewW - pad * 2
  local dh = min(viewH - 36, 740)
  local dx = pad
  local dy = (viewH - dh) * 0.5
  drawerBox.x, drawerBox.y, drawerBox.w, drawerBox.h = dx, dy, dw, dh

  aw.fillGradRoundRect(dx, dy, dw, dh, 14, aw.GRAD_DRAWER_BG, dx + dw * 0.5, dy + dh * 0.1, 0, dx + dw * 0.5, dy + dh * 0.5, max(dw, dh) * 0.8)
  lg.setColor(0, 245/255, 212/255, 0.38)
  lg.setLineWidth(1.5)
  lg.rectangle("line", dx, dy, dw, dh, 14, 14)
  lg.setLineWidth(1)

  -- Header
  local eyF = theme.font("cinzel", 8.5, 800)
  lg.setFont(eyF)
  lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
  lg.printf(i18n.t("contentUI.celestialCodex"):upper(), dx + 12, dy + 12, dw - 24, "center")

  local tiF = theme.font("deco", 14, 900)
  local tiTxt = i18n.t("contentUI.accountBlessings"):upper()
  local tw = 16 + 6 + tiF:getWidth(tiTxt)
  local sx = dx + (dw - tw) * 0.5
  aw.drawIcon("codex", sx + 8, dy + 35, 14, COL_CYAN, 1)
  lg.setFont(tiF)
  lg.setColor(1, 1, 1, 1)
  lg.print(tiTxt, sx + 22, dy + 27)

  local subF = theme.font("outfit", 9.0, 400)
  lg.setFont(subF)
  lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
  lg.printf(i18n.t("contentUI.consolidatedSum"), dx + 14, dy + 47, dw - 28, "center")

  local listTop = dy + 72
  lg.setColor(0, 245/255, 212/255, 0.20)
  lg.line(dx + 14, listTop - 6, dx + dw - 14, listTop - 6)

  local closeH = 38
  local listH = dh - (listTop - dy) - closeH - 22
  local cols = 2
  local gap = 7
  local cardW = floor((dw - 28 - gap) / cols)
  local cardH = 44
  local rows = ceil(#talents / cols)
  local totalH = rows * cardH + (rows - 1) * gap
  drawerMaxScroll = max(0, totalH - listH)
  drawerScroll = max(0, min(drawerMaxScroll, drawerScroll))

  local clipped = theme.setSafeScissor(dx + 10, listTop, dw - 20, listH)
  if clipped then
    local nF = theme.font("outfit", 7.8, 800)
    local vF = theme.font("mono", 10.0, 800)
    local sF = theme.font("outfit", 7.5, 400)
    for i, t in ipairs(talents) do
      local colIdx = (i - 1) % cols
      local rowIdx = floor((i - 1) / cols)
      local cx = dx + 14 + colIdx * (cardW + gap)
      local cy = listTop + rowIdx * (cardH + gap) - drawerScroll
      if cy + cardH >= listTop - 4 and cy <= listTop + listH + 4 then
        local lv = progression.getTalentLevel(t.id)
        local inv = lv > 0
        local bCol = inv and (BRANCH_COLORS[t.constellation] or COL_CYAN) or { 51/255, 65/255, 85/255 }
        aw.drawChamferPanel(cx, cy, cardW, cardH, 6, { 14/255, 20/255, 36/255, 0.80 }, { 1, 1, 1, 0.08 }, 1, nil)
        lg.setColor(bCol[1], bCol[2], bCol[3], 1)
        lg.rectangle("fill", cx, cy + 5, 3.5, cardH - 10)
        vectorIcons.drawTalentRune(t.id, cx + 17, cy + cardH * 0.5, 16, inv and bCol or COL_DIM, inv and 1 or 0.72)

        local lblTxt = i18n.t("talents." .. t.id .. ".name"):upper()
        local lblMaxW = cardW - 36
        lg.setFont(nF)
        if nF:getWidth(lblTxt) > lblMaxW then
          while #lblTxt > 4 and nF:getWidth(lblTxt .. "..") > lblMaxW do
            while #lblTxt > 1 and lblTxt:byte(#lblTxt) >= 128 and lblTxt:byte(#lblTxt) < 192 do
              lblTxt = lblTxt:sub(1, #lblTxt - 1)
            end
            lblTxt = lblTxt:sub(1, #lblTxt - 1)
          end
          lblTxt = lblTxt .. ".."
        end
        lg.setColor(140/255, 155/255, 178/255, 1)
        lg.print(lblTxt, cx + 30, cy + 8)
        local valStr = inv and formatNodeReadout(t.id, lv) or i18n.t("contentUI.inactive")
        lg.setFont(vF)
        lg.setColor(inv and bCol[1] or COL_DIM[1], inv and bCol[2] or COL_DIM[2], inv and bCol[3] or COL_DIM[3], 1)
        lg.print(valStr, cx + 30, cy + 21)
        lg.setFont(sF)
        lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
        lg.printf("(" .. lv .. "/" .. (t.maxLvl or 1) .. ")", cx, cy + 24, cardW - 6, "right")
      end
    end
  end
  theme.setSafeScissor()

  -- Bottom divider + Close button
  local fLineY = dy + dh - closeH - 14
  lg.setColor(1, 1, 1, 0.08)
  lg.line(dx + 14, fLineY, dx + dw - 14, fLineY)
  aw.drawReturnAltarButton("tal_drawer_close", dx + 14, dy + dh - closeH - 8, dw - 28, closeH, i18n.t("contentUI.closeCompendium"):upper(), nil, tm, function()
    mobileBlessingsOpen = false
  end)
end

-- Main Draw
function M.draw(viewW, viewH, audioMod)
  local tm = curClock()
  local isMobile = (viewW < 720)
  local talents = progression.getTalents()
  local totalSpent, totalMax, activeCount, totalNodes = totalCounts()
  local gold = progression.getGold()
  local spentGold = progression.getTotalSpentGold()

  -- 1. Cosmic Backdrop + Stasis Veil Mesh (offscreen-cached)
  aw.drawBackdrop(viewW, viewH)

  local padX = isMobile and 8 or 12
  local stageW = min(viewW - padX * 2, 1228)
  local stageX = floor((viewW - stageW) * 0.5)

  -- 2. Monumental Header
  local curY = isMobile and 6 or 9
  local eyTxt = i18n.t("contentUI.talentsEyebrow"):upper()
  local eyF = theme.font("cinzel", isMobile and 7.2 or 9.2, 800)
  local eyW = eyF:getWidth(eyTxt)
  local lineW = isMobile and 18 or 48
  local eyTotalW = min(stageW, lineW * 2 + 18 + eyW)
  local eyX = (viewW - eyTotalW) * 0.5
  csw.drawFadeRule(eyX, curY + eyF:getHeight() * 0.5, lineW, COL_CYAN, "left_to_right", 0.55)
  lg.setFont(eyF)
  lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 0.96)
  lg.printf(eyTxt, eyX + lineW + 9, curY, max(20, eyTotalW - lineW * 2 - 18), "center")
  csw.drawFadeRule(eyX + eyTotalW - lineW, curY + eyF:getHeight() * 0.5, lineW, COL_CYAN, "right_to_left", 0.55)
  curY = curY + eyF:getHeight() + (isMobile and 2 or 3)

  local titleTxt = i18n.t("contentUI.astrolabe"):upper()
  local titleF = theme.font("deco", isMobile and 16 or 22, 900)
  lg.setFont(titleF)
  lg.setColor(0, 0, 0, 0.90)
  lg.printf(titleTxt, 2, curY + 2.5, viewW, "center")
  lg.setColor(168/255, 85/255, 247/255, 0.34)
  lg.printf(titleTxt, -1, curY - 0.5, viewW, "center")
  lg.setColor(0, 245/255, 212/255, 0.42)
  lg.printf(titleTxt, 1, curY + 0.5, viewW, "center")
  lg.setColor(1, 1, 1, 1)
  lg.printf(titleTxt, 0, curY, viewW, "center")
  curY = curY + titleF:getHeight() + (isMobile and 1 or 1)

  if not isMobile then
    local subF = theme.font("outfit", 10.5, 400)
    lg.setFont(subF)
    lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
    lg.printf(i18n.t("contentUI.astrolabeSubtitle"), 0, curY, viewW, "center")
    curY = curY + subF:getHeight() + 5
  else
    curY = curY + 3
  end

  -- 4 Global Meta Chips Row (chamfered 6px)
  local chipH = isMobile and 20 or 23
  local chipGap = isMobile and 4 or 8
  local clF = theme.font("outfit", isMobile and 6.8 or 7.8, 800)
  local cvF = theme.font("cinzel", isMobile and 8.5 or 10.6, 800)
  local caF = theme.font("cinzel", isMobile and 7.2 or 9.2, 800)

  local goldStr = i18n.formatNumber(gold)
  local consStr = totalSpent .. " / " .. totalMax
  local blesStr = activeCount .. " / " .. totalNodes
  local purLbl = isMobile and i18n.t("contentUI.purify"):upper() or i18n.t("contentUI.reset"):upper()

  local function chipW(lbl, val)
    return 10 + (isMobile and 10 or 12) + 5 + clF:getWidth(lbl) + 5 + cvF:getWidth(val) + 10
  end
  local cw1 = chipW(i18n.t("contentUI.souls"):upper(), goldStr)
  local cw2 = chipW(i18n.t("contentUI.consecration"):upper(), consStr)
  local cw3 = chipW(i18n.t("contentUI.blessings"):upper(), blesStr)
  local cw4 = 10 + (isMobile and 10 or 12) + 5 + caF:getWidth(purLbl) + 10

  local rowTotalW = cw1 + cw2 + cw3 + cw4 + chipGap * 3
  local rowX = (viewW - rowTotalW) * 0.5
  local rowY = curY
  if isMobile and rowTotalW > stageW then
    -- Two compact rows on narrow phones
    local r1W = cw1 + cw2 + chipGap
    local r2W = cw3 + cw4 + chipGap
    local r1X = (viewW - r1W) * 0.5
    local r2X = (viewW - r2W) * 0.5
    local function drawMetaChip(cx, cy, w, lbl, val, col, iconKind)
      aw.drawChamferPanel(cx, cy, w, chipH, 5, { 8/255, 14/255, 28/255, 0.88 }, { col[1], col[2], col[3], 0.36 }, 1, nil)
      aw.drawIcon(iconKind, cx + 12, cy + chipH * 0.5, 10, col, 1)
      lg.setFont(clF); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
      lg.print(lbl, cx + 22, cy + (chipH - clF:getHeight()) * 0.5 + 0.5)
      lg.setFont(cvF); lg.setColor(col[1], col[2], col[3], 1)
      lg.print(val, cx + 22 + clF:getWidth(lbl) + 5, cy + (chipH - cvF:getHeight()) * 0.5)
    end
    drawMetaChip(r1X, rowY, cw1, i18n.t("contentUI.souls"):upper(), goldStr, COL_GOLD, "stat_dmg")
    drawMetaChip(r1X + cw1 + chipGap, rowY, cw2, i18n.t("contentUI.consecration"):upper(), consStr, COL_CYAN, "consecration")
    drawMetaChip(r2X, rowY + chipH + 4, cw3, i18n.t("contentUI.blessings"):upper(), blesStr, COL_PURPLE, "sparkle")
    local rx4, ry4 = r2X + cw3 + chipGap, rowY + chipH + 4
    local hitP = widgets.registerRect("tal_reset", rx4, ry4, cw4, chipH, spentGold > 0 and function() progression.resetMetaTree(audioMod) end or nil)
    aw.drawChamferPanel(rx4, ry4, cw4, chipH, 5, hitP.hovered and { 60/255, 18/255, 22/255, 0.92 } or { 12/255, 20/255, 38/255, 0.90 }, { 231/255, 76/255, 60/255, spentGold > 0 and 0.45 or 0.22 }, 1.1, nil)
    aw.drawIcon("purify", rx4 + 12, ry4 + chipH * 0.5, 10, COL_CRIMSON, spentGold > 0 and 1 or 0.5)
    lg.setFont(caF); lg.setColor(COL_CRIMSON[1], COL_CRIMSON[2], COL_CRIMSON[3], spentGold > 0 and 1 or 0.5)
    lg.print(purLbl, rx4 + 22, ry4 + (chipH - caF:getHeight()) * 0.5)
    curY = ry4 + chipH + 6
  else
    local function drawMetaChip(cx, w, lbl, val, col, iconKind)
      aw.drawChamferPanel(cx, rowY, w, chipH, 6, { 8/255, 14/255, 28/255, 0.88 }, { col[1], col[2], col[3], 0.36 }, 1, nil)
      aw.drawIcon(iconKind, cx + 14, rowY + chipH * 0.5, 11.5, col, 1)
      lg.setFont(clF); lg.setColor(COL_DIM[1], COL_DIM[2], COL_DIM[3], 1)
      lg.print(lbl, cx + 26, rowY + (chipH - clF:getHeight()) * 0.5 + 0.5)
      lg.setFont(cvF); lg.setColor(col[1], col[2], col[3], 1)
      lg.print(val, cx + 26 + clF:getWidth(lbl) + 5, rowY + (chipH - cvF:getHeight()) * 0.5)
    end
    drawMetaChip(rowX, cw1, i18n.t("contentUI.souls"):upper(), goldStr, COL_GOLD, "stat_dmg")
    drawMetaChip(rowX + cw1 + chipGap, cw2, i18n.t("contentUI.consecration"):upper(), consStr, COL_CYAN, "consecration")
    drawMetaChip(rowX + cw1 + cw2 + chipGap * 2, cw3, i18n.t("contentUI.blessings"):upper(), blesStr, COL_PURPLE, "sparkle")

    local rx4 = rowX + cw1 + cw2 + cw3 + chipGap * 3
    local hitP = widgets.registerRect("tal_reset", rx4, rowY, cw4, chipH, spentGold > 0 and function() progression.resetMetaTree(audioMod) end or nil)
    aw.drawChamferPanel(rx4, rowY, cw4, chipH, 6, hitP.hovered and { 60/255, 18/255, 22/255, 0.94 } or { 12/255, 20/255, 38/255, 0.92 }, { 231/255, 76/255, 60/255, spentGold > 0 and (hitP.hovered and 0.95 or 0.44) or 0.24 }, 1.2, nil)
    aw.drawIcon("purify", rx4 + 14, rowY + chipH * 0.5, 11.5, COL_CRIMSON, spentGold > 0 and 1 or 0.52)
    lg.setFont(caF); lg.setColor(COL_CRIMSON[1], COL_CRIMSON[2], COL_CRIMSON[3], spentGold > 0 and 1 or 0.52)
    lg.print(purLbl, rx4 + 26, rowY + (chipH - caF:getHeight()) * 0.5)
    curY = rowY + chipH + (isMobile and 6 or 7)
  end

  -- 3. Segmented Constellation Tabs Bar
  local cG, tG = branchCounts("guerra")
  local cE, tE = branchCounts("egide")
  local cD, tD = branchCounts("destino")
  local tabDefs = {
    { id = "all",     lbl = i18n.t(isMobile and "contentUI.planetariumShort" or "contentUI.planetarium"):upper(), badge = nil },
    { id = "guerra",  lbl = i18n.t("contentUI.war"):upper(),     badge = isMobile and (cG .. "/" .. tG) or i18n.t("contentUI.levels", { value1 = cG, value2 = tG }) },
    { id = "egide",   lbl = i18n.t("contentUI.aegis"):upper(),   badge = isMobile and (cE .. "/" .. tE) or i18n.t("contentUI.levels", { value1 = cE, value2 = tE }) },
    { id = "destino", lbl = i18n.t("contentUI.destiny"):upper(), badge = isMobile and (cD .. "/" .. tD) or i18n.t("contentUI.levels", { value1 = cD, value2 = tD }) },
  }
  local tabH = isMobile and 26 or 28
  local tabPad = 3
  local tGap = 4
  local tabF = theme.font("cinzel", isMobile and 7.5 or 9.2, 800)
  local tbF = theme.font("mono", isMobile and 6.5 or 8.0, 700)

  local tabWidths = {}
  local barInnerW = 0
  if isMobile then
    barInnerW = stageW - tabPad * 2 - tGap * 3
    local each = floor(barInnerW / 4)
    for i = 1, 4 do tabWidths[i] = each end
    barInnerW = each * 4 + tGap * 3
  else
    for i, td in ipairs(tabDefs) do
      local w = 12 + 5 + 6 + tabF:getWidth(td.lbl) + (td.badge and (6 + tbF:getWidth(td.badge) + 8) or 0) + 12
      tabWidths[i] = w
      barInnerW = barInnerW + w + (i < 4 and tGap or 0)
    end
  end
  local barW = barInnerW + tabPad * 2
  local barX = (viewW - barW) * 0.5
  local barY = curY
  lg.setColor(4/255, 8/255, 18/255, 0.85)
  lg.rectangle("fill", barX, barY, barW, tabH, 8, 8)
  lg.setColor(0, 245/255, 212/255, 0.24)
  lg.setLineWidth(1.2)
  lg.rectangle("line", barX, barY, barW, tabH, 8, 8)
  lg.setLineWidth(1)

  local tx = barX + tabPad
  for i, td in ipairs(tabDefs) do
    local tw = tabWidths[i]
    local isAct = (activeBranch == td.id)
    local hit = widgets.registerRect("tal_tab_" .. td.id, tx, barY + tabPad, tw, tabH - tabPad * 2, function()
      M.setBranch(td.id, true)
    end)
    local aCol = BRANCH_COLORS[td.id] or COL_CYAN
    local txtCol = isAct and (BRANCH_TAB_TEXT[td.id] or COL_CYAN) or (hit.hovered and COL_SLATE or COL_DIM)
    if isAct then
      aw.fillGradRoundRect(tx, barY + tabPad, tw, tabH - tabPad * 2, 6, BRANCH_GRAD[td.id], tx, barY, 0, tx + tw, barY + tabH, 1)
      lg.setColor(aCol[1], aCol[2], aCol[3], 0.62)
      lg.setLineWidth(1.1)
      lg.rectangle("line", tx, barY + tabPad, tw, tabH - tabPad * 2, 6, 6)
      lg.setLineWidth(1)
    elseif hit.hovered then
      lg.setColor(1, 1, 1, 0.05)
      lg.rectangle("fill", tx, barY + tabPad, tw, tabH - tabPad * 2, 6, 6)
    end

    local dotCol = isAct and aCol or { 1, 1, 1 }
    local dotA = isAct and 1 or 0.22
    local cw = 5 + 5 + tabF:getWidth(td.lbl) + (td.badge and (5 + tbF:getWidth(td.badge) + 7) or 0)
    local sx = tx + max(3, (tw - cw) * 0.5)
    local cy = barY + tabH * 0.5
    if isAct then
      lg.setColor(dotCol[1], dotCol[2], dotCol[3], 0.35)
      lg.circle("fill", sx + 2.5, cy, 4.5, 12)
    end
    lg.setColor(dotCol[1], dotCol[2], dotCol[3], dotA)
    lg.circle("fill", sx + 2.5, cy, 2.5, 12)

    lg.setFont(tabF)
    lg.setColor(txtCol[1], txtCol[2], txtCol[3], 1)
    lg.print(td.lbl, sx + 10, cy - tabF:getHeight() * 0.5)
    if td.badge then
      local bx = sx + 10 + tabF:getWidth(td.lbl) + 5
      local bw = tbF:getWidth(td.badge) + 7
      local bh = isMobile and 12 or 14
      lg.setColor(1, 1, 1, 0.07)
      lg.rectangle("fill", bx, cy - bh * 0.5, bw, bh, 3, 3)
      lg.setFont(tbF)
      lg.setColor(txtCol[1], txtCol[2], txtCol[3], isAct and 0.90 or 0.72)
      lg.printf(td.badge, bx, cy - tbF:getHeight() * 0.5, bw, "center")
    end
    tx = tx + tw + tGap
  end
  curY = barY + tabH + (isMobile and 5 or 8)

  -- 4. Bento Grid (2 Pillars Desktop / Stacked Vertical Mobile)
  local footerH = isMobile and 34 or 36
  local footerGap = isMobile and 5 or 8
  local bodyH = viewH - curY - footerH - footerGap - (isMobile and 6 or 8)
  local p1X, p1Y, p1W, p1H
  local p2X, p2Y, p2W, p2H
  if isMobile then
    p1W, p1H = stageW, floor(bodyH * 0.54)
    p1X, p1Y = stageX, curY
    p2W, p2H = stageW, bodyH - p1H - 6
    p2X, p2Y = stageX, p1Y + p1H + 6
  else
    local gap = 10
    p2W = max(360, min(450, floor(stageW * 0.365)))
    p1W = stageW - p2W - gap
    p1X, p1Y, p1H = stageX, curY, bodyH
    p2X, p2Y, p2H = stageX + p1W + gap, curY, bodyH
  end

  local pPadX = isMobile and 8 or 13
  local pPadY = isMobile and 6 or 9
  local pHdrH = isMobile and 22 or 26

  -- PILAR 1: O PALCO DO PLANETÁRIO CÓSMICO
  aw.fillGradRoundRect(p1X, p1Y, p1W, p1H, 12, aw.GRAD_PILLAR, p1X + p1W * 0.5, p1Y + p1H * 0.15, 0, p1X + p1W * 0.5, p1Y + p1H * 0.15, max(p1W, p1H) * 0.78)
  lg.setColor(0, 245/255, 212/255, 0.24)
  lg.setLineWidth(1.2)
  lg.rectangle("line", p1X, p1Y, p1W, p1H, 12, 12)
  lg.setLineWidth(1)

  -- Pillar 1 Header
  local phF = theme.font("cinzel", isMobile and 8.0 or 10.0, 800)
  lg.setFont(phF)
  lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
  lg.print(i18n.t("contentUI.starMap"):upper(), p1X + pPadX, p1Y + pPadY + (pHdrH - phF:getHeight()) * 0.5 - 2)

  local badgeCol = BRANCH_COLORS[activeBranch] or COL_CYAN
  local badgeStr = (activeBranch == "all") and i18n.t("contentUI.planetarium") or constellationLabel(activeBranch)
  badgeStr = badgeStr:upper()
  local bf = theme.font("cinzel", isMobile and 7.2 or 8.5, 800)
  local bw = bf:getWidth(badgeStr) + 16
  local bh = isMobile and 15 or 18
  local bx = p1X + p1W - pPadX - bw
  local by = p1Y + pPadY + (pHdrH - bh) * 0.5 - 2
  aw.drawChamferPanel(bx, by, bw, bh, 4, { badgeCol[1], badgeCol[2], badgeCol[3], 0.15 }, { badgeCol[1], badgeCol[2], badgeCol[3], 0.45 }, 1, nil)
  lg.setFont(bf)
  lg.setColor(badgeCol[1], badgeCol[2], badgeCol[3], 1)
  lg.printf(badgeStr, bx, by + (bh - bf:getHeight()) * 0.5, bw, "center")

  lg.setColor(0, 245/255, 212/255, 0.18)
  lg.setLineWidth(1.5)
  lg.line(p1X + pPadX, p1Y + pPadY + pHdrH, p1X + p1W - pPadX, p1Y + pPadY + pHdrH)
  lg.setLineWidth(1)

  -- Viewport area
  local vpX = p1X + pPadX
  local vpY = p1Y + pPadY + pHdrH + (isMobile and 4 or 6)
  local vpW = p1W - pPadX * 2
  local vpH = p1H - pPadY * 2 - pHdrH - (isMobile and 4 or 6)
  mapBox.x, mapBox.y, mapBox.w, mapBox.h = vpX, vpY, vpW, vpH

  local vpClip = theme.setSafeScissor(vpX, vpY, vpW, vpH)
  if vpClip then
    aw.drawNebula(vpX, vpY, vpW, vpH, tm)

    local coreX = vpX + panTx + vpW * 0.5 * panScale
    local coreY = vpY + panTy + vpH * 0.5 * panScale

    -- Armillary rings + axes
    aw.drawArmillaryRings(coreX, coreY, vpW, vpH, panScale, tm, isMobile and 0.55 or 1.0)

    -- Cosmic filaments
    for _, t in ipairs(talents) do
      local x1, y1
      if not t.parent then
        x1, y1 = coreX, coreY
      else
        x1, y1 = nodeScreenPos(t.parent, vpX, vpY, vpW, vpH)
      end
      local x2, y2 = nodeScreenPos(t.id, vpX, vpY, vpW, vpH)
      local lvl = progression.getTalentLevel(t.id)
      local unlocked = progression.isTalentUnlocked(t.id)
      local fState = (lvl > 0) and "active" or (unlocked and "available" or "locked")
      local dimmed = (activeBranch ~= "all" and activeBranch ~= t.constellation)
      aw.drawFilament(x1, y1, x2, y2, fState, BRANCH_COLORS[t.constellation] or COL_CYAN, dimmed, tm)
    end

    -- Central Essence Core Sphere (84x84 desktop / 58x58 mobile)
    local coreR = (isMobile and 29 or 42) * panScale
    aw.drawEssenceCore(coreX, coreY, coreR, goldStr, i18n.t("contentUI.essence"):upper(), tm, isMobile)

    -- 14 Talent Nodes (selected node drawn LAST for highest z-order)
    local selTalent = nil
    for _, t in ipairs(talents) do
      if t.id == selectedNodeId then
        selTalent = t
      else
        local nx, ny = nodeScreenPos(t.id, vpX, vpY, vpW, vpH)
        drawAstrolabeNode(t, nx, ny, vpX, vpY, vpW, vpH, isMobile, tm)
      end
    end
    if selTalent then
      local nx, ny = nodeScreenPos(selTalent.id, vpX, vpY, vpW, vpH)
      drawAstrolabeNode(selTalent, nx, ny, vpX, vpY, vpW, vpH, isMobile, tm)
    end

    -- Viewport border
    lg.setColor(1, 1, 1, 0.07)
    lg.setLineWidth(1)
    lg.rectangle("line", vpX + 0.5, vpY + 0.5, vpW - 1, vpH - 1, 8, 8)

    -- Floating bottom hint pill (Desktop only — zero missing ✦ glyph!)
    if not isMobile then
      local hTxt = stripLeadingStar(i18n.t("contentUI.desktopMapHint")):upper()
      local hf = theme.font("outfit", 8.8, 700)
      local hw = 10 + 10 + 6 + hf:getWidth(hTxt) + 12
      local hh = 21
      local hx = vpX + (vpW - hw) * 0.5
      local hy = vpY + vpH - hh - 8
      lg.setColor(0, 0, 0, 0.55)
      lg.rectangle("fill", hx, hy + 2, hw, hh, hh * 0.5, hh * 0.5)
      lg.setColor(6/255, 10/255, 20/255, 0.84)
      lg.rectangle("fill", hx, hy, hw, hh, hh * 0.5, hh * 0.5)
      lg.setColor(1, 1, 1, 0.10)
      lg.rectangle("line", hx, hy, hw, hh, hh * 0.5, hh * 0.5)
      csw.drawStar4(hx + 15, hy + hh * 0.5, 4.0, COL_MUTED, 0.96)
      lg.setFont(hf)
      lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 1)
      lg.print(hTxt, hx + 25, hy + (hh - hf:getHeight()) * 0.5)
    end
  end
  theme.setSafeScissor()

  -- PILAR 2: DOSSIÊ & ALTAR DA FORJA / CÓDICE DE BÊNÇÃOS
  forgeBox.x, forgeBox.y, forgeBox.w, forgeBox.h = p2X, p2Y, p2W, p2H
  aw.fillGradRoundRect(p2X, p2Y, p2W, p2H, 12, aw.GRAD_DOSSIER, p2X + p2W * 0.5, p2Y + p2H * 0.10, 0, p2X + p2W * 0.5, p2Y + p2H * 0.10, max(p2W, p2H) * 0.82)
  lg.setColor(0, 245/255, 212/255, 0.26)
  lg.setLineWidth(1.2)
  lg.rectangle("line", p2X, p2Y, p2W, p2H, 12, 12)
  lg.setLineWidth(1)

  -- Pillar 2 Header Tabs (FORJA | BÊNÇÃOS 7/14) + Right Tier/Keystone Badge
  local sel = progression.getTalent(selectedNodeId) or talents[1]
  local gtX = p2X + pPadX
  local gtY = p2Y + pPadY - 1
  local gtH = isMobile and 20 or 23
  local mTabF = theme.font("cinzel", isMobile and 8.0 or 9.6, 800)
  local mBadgeF = theme.font("outfit", isMobile and 7.2 or 8.2, 800)
  local fTabLbl = i18n.t("contentUI.forge"):upper()
  local bTabLbl = i18n.t("contentUI.blessings"):upper()
  local bBadgeStr = activeCount .. "/" .. totalNodes
  local fTabW = 8 + 11 + 5 + mTabF:getWidth(fTabLbl) + 9
  local bTabW = 8 + 11 + 5 + mTabF:getWidth(bTabLbl) + 6 + mBadgeF:getWidth(bBadgeStr) + 10 + 7
  local grpW = 4 + fTabW + 3 + bTabW

  lg.setColor(8/255, 14/255, 26/255, 0.72)
  lg.rectangle("fill", gtX, gtY, grpW, gtH, 6, 6)
  lg.setColor(1, 1, 1, 0.08)
  lg.rectangle("line", gtX, gtY, grpW, gtH, 6, 6)

  local isForgeActive = (forgeTab == "forge" or isMobile)
  local fHit = widgets.registerRect("ftab_forge", gtX + 2, gtY + 2, fTabW, gtH - 4, function()
    forgeTab = "forge"
    forgeScroll = 0
  end)
  if isForgeActive then
    lg.setColor(0, 245/255, 212/255, 0.16)
    lg.rectangle("fill", gtX + 2, gtY + 2, fTabW, gtH - 4, 4, 4)
    lg.setColor(0, 245/255, 212/255, 0.44)
    lg.rectangle("line", gtX + 2, gtY + 2, fTabW, gtH - 4, 4, 4)
  end
  local fc = isForgeActive and COL_CYAN or (fHit.hovered and COL_SLATE or COL_MUTED)
  aw.drawIcon("bolt", gtX + 13, gtY + gtH * 0.5, 10.5, fc, 1)
  lg.setFont(mTabF)
  lg.setColor(fc[1], fc[2], fc[3], 1)
  lg.print(fTabLbl, gtX + 22, gtY + (gtH - mTabF:getHeight()) * 0.5)

  local bx2 = gtX + 2 + fTabW + 3
  local isBlessActive = (forgeTab == "blessings" and not isMobile)
  local bHit = widgets.registerRect("ftab_bless", bx2, gtY + 2, bTabW, gtH - 4, function()
    if isMobile then
      mobileBlessingsOpen = true
      drawerScroll = 0
    else
      forgeTab = "blessings"
      blessScroll = 0
    end
  end)
  if isBlessActive then
    lg.setColor(0, 245/255, 212/255, 0.16)
    lg.rectangle("fill", bx2, gtY + 2, bTabW, gtH - 4, 4, 4)
    lg.setColor(0, 245/255, 212/255, 0.44)
    lg.rectangle("line", bx2, gtY + 2, bTabW, gtH - 4, 4, 4)
  end
  local bc = isBlessActive and COL_CYAN or (bHit.hovered and COL_SLATE or COL_MUTED)
  aw.drawIcon("codex", bx2 + 12, gtY + gtH * 0.5, 10.5, bc, 1)
  lg.setFont(mTabF)
  lg.setColor(bc[1], bc[2], bc[3], 1)
  lg.print(bTabLbl, bx2 + 21, gtY + (gtH - mTabF:getHeight()) * 0.5)
  local bpX = bx2 + 21 + mTabF:getWidth(bTabLbl) + 5
  local bpW = mBadgeF:getWidth(bBadgeStr) + 9
  local bpH = gtH - 8
  lg.setColor(0, 245/255, 212/255, 0.20)
  lg.rectangle("fill", bpX, gtY + 4, bpW, bpH, bpH * 0.5, bpH * 0.5)
  lg.setFont(mBadgeF)
  lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], 1)
  lg.printf(bBadgeStr, bpX, gtY + 4 + (bpH - mBadgeF:getHeight()) * 0.5, bpW, "center")

  -- Right tier / keystone badge
  local isKey = sel.isKeystone == true
  local trTxt = isKey and i18n.t("contentUI.keystone"):upper() or i18n.t("contentUI.tier", { value1 = sel.tier or 1 }):upper()
  local trCol = isKey and COL_GOLD or COL_CYAN
  local trF = theme.font("cinzel", isMobile and 7.0 or 8.2, 800)
  local trW = 8 + (isKey and 15 or 0) + trF:getWidth(trTxt) + 9
  local trH = isMobile and 16 or 19
  local trX = p2X + p2W - pPadX - trW
  local trY = gtY + (gtH - trH) * 0.5
  aw.drawChamferPanel(trX, trY, trW, trH, 4, { trCol[1], trCol[2], trCol[3], 0.14 }, { trCol[1], trCol[2], trCol[3], 0.48 }, 1, nil)
  if isKey then
    aw.drawIcon("keystone_crown", trX + 12, trY + trH * 0.5, 11.5, COL_GOLD, 1)
    lg.setFont(trF); lg.setColor(trCol[1], trCol[2], trCol[3], 1)
    lg.print(trTxt, trX + 21, trY + (trH - trF:getHeight()) * 0.5)
  else
    lg.setFont(trF); lg.setColor(trCol[1], trCol[2], trCol[3], 1)
    lg.printf(trTxt, trX, trY + (trH - trF:getHeight()) * 0.5, trW, "center")
  end

  local hdrLineY = p2Y + pPadY + pHdrH
  lg.setColor(0, 245/255, 212/255, 0.18)
  lg.setLineWidth(1.5)
  lg.line(p2X + pPadX, hdrLineY, p2X + p2W - pPadX, hdrLineY)
  lg.setLineWidth(1)

  -- Pillar 2 body
  local bodyX = p2X + pPadX
  local bodyY = hdrLineY + (isMobile and 5 or 9)
  local bodyW = p2W - pPadX * 2
  local bodyH2 = p2Y + p2H - pPadY - bodyY
  if forgeTab == "blessings" and not isMobile then
    drawDesktopBlessingsCodex(bodyX, bodyY, bodyW, bodyH2)
  else
    drawForgePanel(bodyX, bodyY, bodyW, bodyH2, sel, isMobile, audioMod, tm)
  end

  -- 5. Bottom Return Button (< RETORNAR AO ALTAR [ESC])
  local retW = min(isMobile and stageW or 400, stageW)
  local retX = (viewW - retW) * 0.5
  local retY = viewH - footerH - (isMobile and 6 or 8)
  aw.drawReturnAltarButton("tal_back", retX, retY, retW, footerH, i18n.t("contentUI.return"):upper(), isMobile and nil or "[ESC]", tm, function()
    if onCloseCb then onCloseCb() end
  end)

  -- 6. Mobile Blessings Compendium Drawer Modal
  if mobileBlessingsOpen then
    drawMobileBlessingsDrawer(viewW, viewH, tm)
  end
end

-- =========================================================
-- Input Handlers (Pan, Cursor-anchored Zoom, Pinch, Scroll)
-- =========================================================

local function inRect(r, x, y)
  return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

local function touchPinchState()
  local a, b
  for _, v in pairs(mapTouches) do
    if not a then a = v else b = v; break end
  end
  if a and b then
    local dist = sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
    return dist, (a.x + b.x) * 0.5, (a.y + b.y) * 0.5
  end
  return nil
end

function M.mousepressed(x, y, button)
  lastMouseX, lastMouseY = x, y
  if mobileBlessingsOpen then return end
  if button == 1 and inRect(mapBox, x, y) then
    isDraggingMap = true
    dragStartX, dragStartY = x, y
    dragInitTx, dragInitTy = panTx, panTy
    dragMoved = 0
  end
end

function M.mousemoved(x, y)
  lastMouseX, lastMouseY = x, y
  if isDraggingMap then
    local dx = x - dragStartX
    local dy = y - dragStartY
    dragMoved = sqrt(dx * dx + dy * dy)
    if dragMoved > 6 then
      panTx = dragInitTx + dx
      panTy = dragInitTy + dy
      targetTx, targetTy = panTx, panTy
    end
  end
end

function M.mousereleased()
  isDraggingMap = false
end

function M.wheelmoved(_, dy)
  if dy == 0 then return end
  if mobileBlessingsOpen then
    drawerScroll = max(0, min(drawerMaxScroll, drawerScroll - dy * 34))
    return
  end
  if inRect(forgeBox, lastMouseX, lastMouseY) then
    if forgeTab == "blessings" then
      blessScroll = max(0, min(blessMaxScroll, blessScroll - dy * 34))
    else
      forgeScroll = max(0, min(forgeMaxScroll, forgeScroll - dy * 34))
    end
    return
  end
  -- Zoom anchored at cursor inside star map
  local cursorX = lastMouseX - mapBox.x
  local cursorY = lastMouseY - mapBox.y
  if not inRect(mapBox, lastMouseX, lastMouseY) then
    cursorX = mapBox.w * 0.5
    cursorY = mapBox.h * 0.5
  end
  local factor = dy > 0 and 1.14 or (1 / 1.14)
  local newScale = max(MIN_SCALE, min(MAX_SCALE, targetScale * factor))
  if abs(newScale - targetScale) > 0.001 then
    local actual = newScale / targetScale
    targetTx = cursorX - actual * (cursorX - targetTx)
    targetTy = cursorY - actual * (cursorY - targetTy)
    targetScale = newScale
  end
end

function M.touchpressed(id, x, y)
  lastMouseX, lastMouseY = x, y
  if mobileBlessingsOpen then return end
  if inRect(mapBox, x, y) then
    mapTouches[id] = { x = x, y = y }
    dragMoved = 0
    local d, mx, my = touchPinchState()
    if d then
      pinchStartDist = d
      pinchStartMidX = mx - mapBox.x
      pinchStartMidY = my - mapBox.y
      pinchStartScale = panScale
      pinchStartTx, pinchStartTy = panTx, panTy
    end
  end
end

function M.touchmoved(id, x, y)
  local prev = mapTouches[id]
  if not prev then return end
  local dx = x - prev.x
  local dy = y - prev.y
  prev.x, prev.y = x, y
  dragMoved = dragMoved + abs(dx) + abs(dy)
  local count = 0
  for _ in pairs(mapTouches) do count = count + 1 end
  if count >= 2 then
    local d, mx, my = touchPinchState()
    if d and pinchStartDist and pinchStartDist > 8 then
      local curMidX = mx - mapBox.x
      local curMidY = my - mapBox.y
      local newScale = max(MIN_SCALE, min(MAX_SCALE, pinchStartScale * (d / pinchStartDist)))
      local actual = newScale / pinchStartScale
      panTx = curMidX - actual * (pinchStartMidX - pinchStartTx)
      panTy = curMidY - actual * (pinchStartMidY - pinchStartTy)
      panScale = newScale
      targetTx, targetTy, targetScale = panTx, panTy, panScale
    end
  else
    panTx = panTx + dx
    panTy = panTy + dy
    targetTx, targetTy = panTx, panTy
  end
end

function M.touchreleased(id)
  mapTouches[id] = nil
  local d = touchPinchState()
  if not d then pinchStartDist = nil end
  isDraggingMap = false
end

function M.keypressed(key)
  if key == "escape" then
    if mobileBlessingsOpen then
      mobileBlessingsOpen = false
      return true
    end
    if onCloseCb then onCloseCb() end
    return true
  end
  return false
end

return M
