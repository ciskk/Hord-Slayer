-- 1:1 HTML5 Parity Level-Up Upgrade Modal (#upgrade-modal — css/screens/upgrades.css + upgradeModal.js)
-- Supports Desktop 3-Col, Mobile Portrait 390x844 Stack (natural per-card height), Boss Reward Banner,
-- Destiny Pact trade-offs, Fusion Ingredient badge, locale-aware deltas, intrinsic vertical centering, and autofit.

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

-- Precompiled static vg gradients (zero per-frame allocations)
local CARD_BG_STOPS = vg.compileStops({
  { 0.0,  { 26 / 255, 32 / 255, 54 / 255, 0.85 } },
  { 0.60, { 14 / 255, 18 / 255, 30 / 255, 0.94 } },
  { 1.0,  {  6 / 255,  8 / 255, 14 / 255, 0.98 } },
})

local CARD_CURSED_BG_STOPS = vg.compileStops({
  { 0.0,  { 48 / 255, 16 / 255, 68 / 255, 0.92 } },
  { 0.60, { 22 / 255,  8 / 255, 34 / 255, 0.96 } },
  { 1.0,  { 10 / 255,  4 / 255, 16 / 255, 0.99 } },
})

local CARD_SHEEN_STOPS = vg.compileStops({
  { 0.0, { 1, 1, 1, 0.08 } },
  { 1.0, { 1, 1, 1, 0.00 } },
})

local CARD_HOVER_STOPS = vg.compileStops({
  { 0.0, { 1, 1, 1, 0.12 } },
  { 0.6, { 1, 1, 1, 0.02 } },
  { 1.0, { 1, 1, 1, 0.00 } },
})

local CARD_RARE_WASH_STOPS = vg.compileStops({
  { 0.0, { 0, 245 / 255, 212 / 255, 0.09 } },
  { 1.0, { 0, 245 / 255, 212 / 255, 0.00 } },
})

local CARD_LEGEND_WASH_STOPS = vg.compileStops({
  { 0.0, { 1, 209 / 255, 102 / 255, 0.11 } },
  { 1.0, { 1, 209 / 255, 102 / 255, 0.00 } },
})

local CARD_CURSED_WASH_STOPS = vg.compileStops({
  { 0.0, { 168 / 255, 85 / 255, 247 / 255, 0.16 } },
  { 1.0, { 168 / 255, 85 / 255, 247 / 255, 0.00 } },
})

local PEDESTAL_CORE_STOPS = vg.compileStops({
  { 0.0, { 16 / 255, 22 / 255, 38 / 255, 0.90 } },
  { 1.0, {  6 / 255,  8 / 255, 14 / 255, 0.95 } },
})

local PEDESTAL_CURSED_STOPS = vg.compileStops({
  { 0.0,  { 168 / 255, 85 / 255, 247 / 255, 0.25 } },
  { 0.75, {  10 / 255,  5 / 255,  20 / 255, 0.95 } },
  { 1.0,  {  10 / 255,  5 / 255,  20 / 255, 0.95 } },
})

local REROLL_BTN_STOPS = vg.compileStops({
  { 0.0,  "#8e44ad" },
  { 0.50, "#5e2776" },
  { 1.0,  "#3e1250" },
})

local AUTOSKIP_BTN_STOPS = vg.compileStops({
  { 0.0, { 245 / 255, 158 / 255, 11 / 255, 0.25 } },
  { 1.0, { 217 / 255, 119 / 255,  6 / 255, 0.35 } },
})

local FUSION_TAG_STOPS = vg.compileStops({
  { 0.0, { 241 / 255, 196 / 255, 15 / 255, 0.28 } },
  { 1.0, { 230 / 255, 126 / 255, 34 / 255, 0.32 } },
})

local BOSS_BANNER_STOPS = vg.compileStops({
  { 0.0, { 241 / 255, 196 / 255,  15 / 255, 0.20 } },
  { 1.0, { 142 / 255,  68 / 255, 173 / 255, 0.26 } },
})

local GOLD_EYE_L_STOPS = vg.compileStops({
  { 0.0, { 1, 209 / 255, 102 / 255, 0.00 } },
  { 1.0, { 1, 209 / 255, 102 / 255, 0.55 } },
})

local GOLD_EYE_R_STOPS = vg.compileStops({
  { 0.0, { 1, 209 / 255, 102 / 255, 0.55 } },
  { 1.0, { 1, 209 / 255, 102 / 255, 0.00 } },
})

-- Exact rarity styling matching css/screens/upgrades.css
-- Synergy ingredient ONLY attaches "+ PEÇA DE FUSÃO" tag and NEVER overrides border rarity!
function M.resolveRarityStyle(opt, player, playerMod)
  if not opt then opt = {} end
  local isSyn = (not opt.isDestinyCard) and playerMod and playerMod.isSynergyIngredient and playerMod.isSynergyIngredient(opt.id, player)
  local r = tostring(opt.rarity or "card-common")
  local isDestiny = opt.isDestinyCard or (r == "card-cursed") or (opt.category == "DESTINY")

  if isDestiny then
    local p = 0.5 + 0.5 * sin(clock * pi / 2.6)
    return {
      rarity = "card-cursed",
      border = { 168 / 255 + 48 / 255 * p, 85 / 255 + 95 / 255 * p, 247 / 255 + 7 / 255 * p, 0.60 + 0.35 * p },
      hoverBorder = { 216 / 255, 180 / 255, 254 / 255, 1.0 },
      pedestalBorder = { 216 / 255, 180 / 255, 254 / 255, 0.85 },
      ringColor = { 192 / 255, 132 / 255, 252 / 255, 0.75 },
      badgeCol = { 192 / 255, 132 / 255, 252 / 255, 1 },
      effectCol = { 46 / 255, 204 / 255, 113 / 255, 1 },
      pillBorder = { 168 / 255, 85 / 255, 247 / 255, 0.45 },
      outerGlow = { 168 / 255, 85 / 255, 247 / 255, 0.28 + 0.22 * p },
      pedestalGlow = { 168 / 255, 85 / 255, 247 / 255, 0.42 },
      innerWash = CARD_CURSED_WASH_STOPS,
      isDestiny = true,
      isSynergy = false,
      accent = { 192 / 255, 132 / 255, 252 / 255, 1 },
    }
  elseif r == "card-legendary" or r == "legendary" then
    local p = 0.5 + 0.5 * sin(clock * pi / 2.8)
    return {
      rarity = "card-legendary",
      border = { 1.0, 209 / 255, 102 / 255, 0.55 + 0.40 * p },
      hoverBorder = { 1.0, 209 / 255, 102 / 255, 1.0 },
      pedestalBorder = { 1.0, 209 / 255, 102 / 255, 0.80 },
      ringColor = { 1.0, 209 / 255, 102 / 255, 0.60 },
      badgeCol = { 1.0, 209 / 255, 102 / 255, 1 },
      effectCol = { 1.0, 209 / 255, 102 / 255, 1 },
      pillBorder = { 1.0, 209 / 255, 102 / 255, 0.40 },
      outerGlow = { 1.0, 209 / 255, 102 / 255, 0.22 + 0.20 * p },
      pedestalGlow = { 1.0, 209 / 255, 102 / 255, 0.35 },
      innerWash = CARD_LEGEND_WASH_STOPS,
      isDestiny = false,
      isSynergy = isSyn,
      accent = { 1.0, 209 / 255, 102 / 255, 1 },
    }
  elseif r == "card-rare" or r == "rare" then
    return {
      rarity = "card-rare",
      border = { 0.0, 245 / 255, 212 / 255, 0.45 },
      hoverBorder = { 0.0, 245 / 255, 212 / 255, 0.85 },
      pedestalBorder = { 0.0, 245 / 255, 212 / 255, 0.60 },
      ringColor = { 0.0, 245 / 255, 212 / 255, 0.45 },
      badgeCol = { 0.0, 245 / 255, 212 / 255, 1 },
      effectCol = { 0.0, 245 / 255, 212 / 255, 1 },
      pillBorder = { 0.0, 245 / 255, 212 / 255, 0.30 },
      outerGlow = { 0.0, 245 / 255, 212 / 255, 0.18 },
      pedestalGlow = { 0.0, 245 / 255, 212 / 255, 0.25 },
      innerWash = CARD_RARE_WASH_STOPS,
      isDestiny = false,
      isSynergy = isSyn,
      accent = { 0.0, 245 / 255, 212 / 255, 1 },
    }
  else
    return {
      rarity = "card-common",
      border = { 148 / 255, 163 / 255, 184 / 255, 0.32 },
      hoverBorder = { 148 / 255, 163 / 255, 184 / 255, 0.65 },
      pedestalBorder = { 148 / 255, 163 / 255, 184 / 255, 0.35 },
      ringColor = { 1.0, 1.0, 1.0, 0.20 },
      badgeCol = { 148 / 255, 163 / 255, 184 / 255, 1 },
      effectCol = { 1.0, 209 / 255, 102 / 255, 1 },
      pillBorder = { 1.0, 1.0, 1.0, 0.10 },
      outerGlow = nil,
      pedestalGlow = nil,
      innerWash = nil,
      isDestiny = false,
      isSynergy = isSyn,
      accent = { 148 / 255, 163 / 255, 184 / 255, 1 },
    }
  end
end

local function drawLightningIcon(cx, cy, h, col, alpha)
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

-- Rounded card surface with exact HTML5 radial backdrop, top glass sheen & outer drop/rarity glow
local function drawTarotCardSurface(x, y, w, h, st, hovered, alpha)
  local rad = 14

  -- Outer dark drop shadow (0 16px 45px rgba(0,0,0,0.82))
  lg.setColor(0, 0, 0, 0.20 * alpha)
  lg.rectangle("fill", x - 5, y + 7, w + 10, h + 10, rad + 5, rad + 5)
  lg.setColor(0, 0, 0, 0.34 * alpha)
  lg.rectangle("fill", x - 1, y + 5, w + 2, h + 4, rad + 2, rad + 2)

  -- Soft outer rarity glow (subtle diffused bloom, never thickening the crisp 1.5px border)
  local glowCol = st.outerGlow
  if hovered then
    glowCol = glowCol or { 148 / 255, 163 / 255, 184 / 255, 0.22 }
  end
  if glowCol and glowCol[4] > 0.01 then
    local ga = glowCol[4] * (hovered and 1.35 or 1.0) * alpha
    lg.setColor(glowCol[1], glowCol[2], glowCol[3], min(0.08, ga * 0.16))
    lg.rectangle("fill", x - 9, y - 9, w + 18, h + 18, rad + 9, rad + 9)
    lg.setColor(glowCol[1], glowCol[2], glowCol[3], min(0.11, ga * 0.24))
    lg.rectangle("fill", x - 4, y - 4, w + 8, h + 8, rad + 4, rad + 4)
    lg.setColor(glowCol[1], glowCol[2], glowCol[3], min(0.14, ga * 0.34))
    lg.rectangle("fill", x - 1.5, y - 1.5, w + 3, h + 3, rad + 1.5, rad + 1.5)
  end

  -- Radial card fill + smooth top glass sheen + inner rarity wash (zero stencil artifact fallback: pure clipped vg)
  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)

  local cxR = x + w * 0.5
  local cyR = y + h * 0.15
  local radG = max(w * 0.78, h * 0.92)
  local bgGrad = vg.radialGradientCompiled(cxR, cyR, 0, cxR, cyR, radG, st.isDestiny and CARD_CURSED_BG_STOPS or CARD_BG_STOPS)
  vg.setFillGradient(bgGrad)
  vg.roundRect("fill", x, y, w, h, rad)
  vg.setFillGradient(nil)

  -- Inner top rarity glow wash
  if st.innerWash then
    local wGrad = vg.radialGradientCompiled(cxR, y + h * 0.22, 0, cxR, y + h * 0.22, max(w, h) * 0.68, st.innerWash)
    vg.setFillGradient(wGrad)
    vg.roundRect("fill", x, y, w, h, rad)
    vg.setFillGradient(nil)
  end

  -- Smooth vertical top glass sheen (.upgrade-card-pro::before: 0..45%)
  vg.clip(function()
    vg.beginPath()
    vg.roundRectPath(x, y, w, h, rad)
    vg.closePath()
  end, function()
    local sheenGrad = vg.linearGradientCompiled(x, y, x, y + h * 0.45, CARD_SHEEN_STOPS)
    vg.setFillGradient(sheenGrad)
    vg.fillRect(x, y, w, h * 0.45)
    vg.setFillGradient(nil)

    if hovered then
      local hGrad = vg.radialGradientCompiled(cxR, cyR, 0, cxR, cyR, max(w, h) * 0.85, CARD_HOVER_STOPS)
      vg.setFillGradient(hGrad)
      vg.fillRect(x, y, w, h)
      vg.setFillGradient(nil)
    end
  end)

  vg.setAlpha(1)
  vg.pop()

  -- Crisp 1.5px rounded border
  local bc = hovered and st.hoverBorder or st.border
  lg.setColor(bc[1], bc[2], bc[3], (bc[4] or 0.5) * alpha)
  lg.setLineWidth(1.5)
  lg.rectangle("line", x, y, w, h, rad, rad)
  lg.setLineWidth(1)
end

-- Exact icon pedestal (.card-icon-pedestal + rotating dashed ring + rounded square core)
local function drawIconPedestal(cx, cy, size, st, cardId, isMobile, alpha)
  local coreRad = isMobile and 10 or 12
  local half = size * 0.5
  local bx, by = cx - half, cy - half

  -- Soft outer pedestal glow (rare / legendary / cursed)
  if st.pedestalGlow then
    local pg = st.pedestalGlow
    lg.setColor(pg[1], pg[2], pg[3], pg[4] * 0.30 * alpha)
    lg.rectangle("fill", bx - 6, by - 6, size + 12, size + 12, coreRad + 6, coreRad + 6)
    lg.setColor(pg[1], pg[2], pg[3], pg[4] * 0.50 * alpha)
    lg.rectangle("fill", bx - 2.5, by - 2.5, size + 5, size + 5, coreRad + 2.5, coreRad + 2.5)
  end

  -- Rotating dashed outer circular ring (24s clockwise)
  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)
  local rc = st.ringColor
  vg.setStrokeColor(rc[1], rc[2], rc[3], rc[4] or 0.3)
  vg.setLineWidth(1.2)
  vg.dashedCircle(cx, cy, half + 4, 4.0, 3.0, clock * (pi * 2 / 24.0))

  -- Rounded square core with radial gradient
  local pGrad = vg.radialGradientCompiled(cx, cy, 0, cx, cy, half * 1.25, st.isDestiny and PEDESTAL_CURSED_STOPS or PEDESTAL_CORE_STOPS)
  vg.setFillGradient(pGrad)
  vg.roundRect("fill", bx, by, size, size, coreRad)
  vg.setFillGradient(nil)
  vg.setAlpha(1)
  vg.pop()

  -- Core border (1.5px)
  local pb = st.pedestalBorder
  lg.setColor(pb[1], pb[2], pb[3], (pb[4] or 0.4) * alpha)
  lg.setLineWidth(1.5)
  lg.rectangle("line", bx, by, size, size, coreRad, coreRad)
  lg.setLineWidth(1)

  -- Subtle icon shadow + card icon (74% of core)
  local iconSz = size * 0.74
  icons.drawCard(cardId, cx, cy + 1.5, iconSz, 0, 0, 0, 0.35 * alpha)
  icons.drawCard(cardId, cx, cy, iconSz, 1, 1, 1, alpha)
end

-- 2-corner diagonal chamfer meta chip (clip-path: polygon(6px 0, 100% 0, 100% calc(100% - 6px), calc(100% - 6px) 100%, 0 100%, 0 6px))
local function drawMetaChip(x, y, w, h, lbl, val, valCol, fLbl, fVal, alpha)
  local c = 6
  -- Subtle golden shadow
  lg.setColor(241 / 255, 196 / 255, 15 / 255, 0.08 * alpha)
  lg.polygon("fill",
    x + c - 2, y - 2, x + w + 2, y - 2, x + w + 2, y + h - c + 2,
    x + w - c + 2, y + h + 2, x - 2, y + h + 2, x - 2, y + c - 2
  )
  -- Dark fill + gold-tinted border
  lg.setColor(10 / 255, 16 / 255, 30 / 255, 0.85 * alpha)
  lg.polygon("fill",
    x + c, y, x + w, y, x + w, y + h - c,
    x + w - c, y + h, x, y + h, x, y + c
  )
  lg.setColor(1.0, 209 / 255, 102 / 255, 0.32 * alpha)
  lg.setLineWidth(1.0)
  lg.polygon("line",
    x + c, y, x + w, y, x + w, y + h - c,
    x + w - c, y + h, x, y + h, x, y + c
  )

  local lw = theme.measureTrackedText(lbl, fLbl, 1.0)
  local vw = fVal:getWidth(val)
  local gap = 7
  local sx = x + (w - (lw + gap + vw)) * 0.5
  theme.drawTrackedText(lbl, sx, y + (h - fLbl:getHeight()) * 0.5 + 0.5, nil, fLbl, { 100 / 255, 116 / 255, 139 / 255, alpha }, "left", 1.0)
  lg.setFont(fVal)
  lg.setColor(valCol[1], valCol[2], valCol[3], alpha)
  lg.print(val, sx + lw + gap, y + (h - fVal:getHeight()) * 0.5)
end

-- Exact synergy/cursed indicator tag (rounded rect r=4px, NOT a capsule)
local function drawSynergyOrPactTag(cx, y, isDestiny, isMobile, alpha)
  local f = theme.font("cinzel", isMobile and 8.5 or 9.0, 800)
  local txt = isDestiny and theme.utf8Upper(i18n.t("content.cursedPact")) or theme.utf8Upper(i18n.t("content.fusionIngredient"))
  if txt:find("CONTENT%.") then
    txt = isDestiny and "PACTO AMALDIÇOADO" or "PEÇA DE FUSÃO"
  end
  local padX = isMobile and 6 or 8
  local iconSz = 10
  local gap = 4
  local tw = theme.measureTrackedText(txt, f, 0.8)
  local pw = padX * 2 + iconSz + gap + tw
  local ph = isMobile and 17 or 19
  local px = cx - pw * 0.5
  local rad = 4

  if isDestiny then
    lg.setColor(147 / 255, 51 / 255, 234 / 255, 0.25 * alpha)
    lg.rectangle("fill", px, y, pw, ph, rad, rad)
    lg.setColor(192 / 255, 132 / 255, 252 / 255, 0.60 * alpha)
    lg.setLineWidth(1.0)
    lg.rectangle("line", px, y, pw, ph, rad, rad)
    icons.drawUi("pact", px + padX + iconSz * 0.5, y + ph * 0.5, iconSz, 192 / 255, 132 / 255, 252 / 255, alpha)
    theme.drawTrackedText(txt, px + padX + iconSz + gap, y + (ph - f:getHeight()) * 0.5 + 0.5, nil, f, { 233 / 255, 213 / 255, 1.0, alpha }, "left", 0.8)
  else
    local pulse = 0.5 + 0.5 * sin(clock * pi)
    lg.setColor(241 / 255, 196 / 255, 15 / 255, (0.14 + 0.10 * pulse) * alpha)
    lg.rectangle("fill", px - 3, y - 3, pw + 6, ph + 6, rad + 3, rad + 3)

    vg.push(); vg.setIdentity(); vg.setAlpha(alpha)
    local g = vg.linearGradientCompiled(px, y, px + pw, y, FUSION_TAG_STOPS)
    vg.setFillGradient(g)
    vg.roundRect("fill", px, y, pw, ph, rad)
    vg.setFillGradient(nil)
    vg.pop()

    lg.setColor(241 / 255, 196 / 255, 15 / 255, (0.45 + 0.45 * pulse) * alpha)
    lg.setLineWidth(1.0)
    lg.rectangle("line", px, y, pw, ph, rad, rad)
    icons.drawUi("sparkle", px + padX + iconSz * 0.5, y + ph * 0.5, iconSz, 1.0, 209 / 255, 102 / 255, alpha)
    theme.drawTrackedText(txt, px + padX + iconSz + gap, y + (ph - f:getHeight()) * 0.5 + 0.5, nil, f, { 1.0, 209 / 255, 102 / 255, alpha }, "left", 0.8)
  end
  return pw, ph
end

-- Exact HTML5 eyebrow (thin gold fade rules + tiny pulsing node + tracked Cinzel #ffd166, NO diamonds)
local function drawLevelUpEyebrow(text, cx, y, maxW, isMobile, alpha)
  local fSize = isMobile and 10 or 11.5
  local tr = isMobile and 2.0 or 3.2
  local f = theme.font("cinzel", fSize, 800)
  local txtW = theme.measureTrackedText(text, f, tr)
  local dotR = 2.4
  local gap = 9
  local innerW = dotR * 2 + 7 + txtW
  local lineW = max(16, min((min(maxW, 520) - innerW - gap * 2) * 0.5, isMobile and 42 or 90))
  local midY = y + f:getHeight() * 0.5
  local startX = cx - innerW * 0.5

  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)
  local lG = vg.linearGradientCompiled(startX - gap - lineW, midY, startX - gap, midY, GOLD_EYE_L_STOPS)
  vg.setFillGradient(lG)
  vg.fillRect(startX - gap - lineW, midY - 0.5, lineW, 1.1)
  local rStart = startX + innerW + gap
  local rG = vg.linearGradientCompiled(rStart, midY, rStart + lineW, midY, GOLD_EYE_R_STOPS)
  vg.setFillGradient(rG)
  vg.fillRect(rStart, midY - 0.5, lineW, 1.1)
  vg.setFillGradient(nil)
  vg.pop()

  -- Pulsing golden node (.void-pulsing-node — subtle warm gold dot)
  local pulse = 0.70 + 0.30 * sin(clock * 3.5)
  lg.setColor(1.0, 209 / 255, 102 / 255, 0.14 * pulse * alpha)
  lg.circle("fill", startX + dotR, midY, dotR + 2.0)
  lg.setColor(1.0, 209 / 255, 102 / 255, 0.75 * pulse * alpha)
  lg.circle("fill", startX + dotR, midY, dotR * 0.75)

  -- Glow + crisp text
  local tx = startX + dotR * 2 + 7
  theme.drawTrackedText(text, tx, y + 1, nil, f, { 1.0, 209 / 255, 102 / 255, 0.28 * alpha }, "left", tr)
  theme.drawTrackedText(text, tx, y, nil, f, { 1.0, 209 / 255, 102 / 255, alpha }, "left", tr)
  return f:getHeight()
end

local function drawAutoSkipBtn(id, x, y, w, h, label, onAutoSkip, alpha, hitX, hitY, hitW, hitH)
  local hit = widgets.registerRect(id, hitX or x, hitY or y, hitW or w, hitH or h, onAutoSkip)
  local hov = hit.hovered
  local rad = 6
  if hov then
    lg.setColor(245 / 255, 158 / 255, 11 / 255, 0.36 * alpha)
    lg.rectangle("fill", x - 3, y - 3, w + 6, h + 6, rad + 3, rad + 3)
    lg.setColor(245 / 255, 158 / 255, 11 / 255, alpha)
    lg.rectangle("fill", x, y, w, h, rad, rad)
  else
    lg.setColor(245 / 255, 158 / 255, 11 / 255, 0.16 * alpha)
    lg.rectangle("fill", x - 2, y - 2, w + 4, h + 4, rad + 2, rad + 2)
    vg.push(); vg.setIdentity(); vg.setAlpha(alpha)
    local g = vg.linearGradientCompiled(x, y, x + w, y + h, AUTOSKIP_BTN_STOPS)
    vg.setFillGradient(g)
    vg.roundRect("fill", x, y, w, h, rad)
    vg.setFillGradient(nil)
    vg.pop()
  end
  lg.setColor(245 / 255, 158 / 255, 11 / 255, alpha)
  lg.setLineWidth(1.0)
  lg.rectangle("line", x, y, w, h, rad, rad)

  local f = theme.font("outfit", 10, 800)
  local txtCol = hov and { 0, 0, 0, alpha } or { 1.0, 209 / 255, 102 / 255, alpha }
  local tw = f:getWidth(label)
  local sx = x + (w - (11 + 5 + tw)) * 0.5
  drawLightningIcon(sx + 5, y + h * 0.5, 10, txtCol, alpha)
  lg.setFont(f)
  lg.setColor(txtCol[1], txtCol[2], txtCol[3], alpha)
  lg.print(label, sx + 16, y + (h - f:getHeight()) * 0.5)
end

local function resolveCardCategory(opt, isDestiny)
  if isDestiny then return "PACT" end
  local cat = tostring(opt.category or "PASSIVE"):upper()
  if cat == "WEAPON" then return "WEAPON" end
  if cat == "UTILITY" then return "UTILITY" end
  return "PASSIVE"
end

local function resolveCategoryIconKey(cat)
  if cat == "PACT" then return "pact" end
  if cat == "WEAPON" then return "sword" end
  if cat == "UTILITY" then return "heal" end
  return "aura"
end

local function getCategoryText(cat)
  local key = "content.categories." .. cat
  local tr = i18n.t(key)
  if not tr or tr == key then
    if cat == "WEAPON" then return "ARMA"
    elseif cat == "UTILITY" then return "UTILIDADE"
    elseif cat == "PACT" then return "PACTO"
    else return "PASSIVA" end
  end
  return theme.utf8Upper(tr)
end

local function drawCategoryTag(x, y, cat, isDestiny, alpha)
  local iconKey = resolveCategoryIconKey(cat)
  local label = getCategoryText(cat)
  local f = theme.font("cinzel", 9.5, 800)
  local tw = theme.measureTrackedText(label, f, 1.0)
  if isDestiny then
    local pw = tw + 24
    local ph = 18
    lg.setColor(168 / 255, 85 / 255, 247 / 255, 0.20 * alpha)
    lg.rectangle("fill", x, y, pw, ph, 4, 4)
    lg.setColor(192 / 255, 132 / 255, 252 / 255, 0.50 * alpha)
    lg.setLineWidth(1.0)
    lg.rectangle("line", x, y, pw, ph, 4, 4)
    icons.drawUi(iconKey, x + 9, y + ph * 0.5, 10, 192 / 255, 132 / 255, 252 / 255, alpha)
    theme.drawTrackedText(label, x + 18, y + (ph - f:getHeight()) * 0.5 + 0.5, nil, f, { 216 / 255, 180 / 255, 254 / 255, alpha }, "left", 1.0)
  else
    icons.drawUi(iconKey, x + 5, y + 6, 10, 148 / 255, 163 / 255, 184 / 255, alpha)
    theme.drawTrackedText(label, x + 15, y + 6 - f:getHeight() * 0.5 + 0.5, nil, f, { 148 / 255, 163 / 255, 184 / 255, alpha }, "left", 1.0)
  end
end

local function measureWrappedHeight(font, text, maxW, lineMul)
  if not text or text == "" then return 0, 0 end
  local _, lines = font:getWrap(text, max(12, maxW))
  local n = max(1, #lines)
  return n * font:getHeight() * (lineMul or 1.35), n
end

local function splitEffects(pres)
  local all, bonus, penalty = pres.effects or {}, {}, {}
  for _, eff in ipairs(all) do
    if eff.kind == "penalty" then
      penalty[#penalty + 1] = eff
    else
      bonus[#bonus + 1] = eff
    end
  end
  return all, bonus, penalty
end

local function drawEffectPill(x, y, w, h, effs, bgCol, borderCol, labelTxt, textCol, font, align, alpha)
  lg.setColor(bgCol[1], bgCol[2], bgCol[3], (bgCol[4] or 0.85) * alpha)
  lg.rectangle("fill", x, y, w, h, 8, 8)
  -- Subtle inner top highlight
  lg.setColor(1, 1, 1, 0.05 * alpha)
  lg.line(x + 8, y + 1, x + w - 8, y + 1)
  lg.setColor(borderCol[1], borderCol[2], borderCol[3], (borderCol[4] or 0.35) * alpha)
  lg.setLineWidth(1.0)
  lg.rectangle("line", x, y, w, h, 8, 8)

  local padY = 5
  local cy = y + padY
  if labelTxt and labelTxt ~= "" then
    local lf = theme.font("outfit", max(9, floor(font:getHeight() * 0.72)), 800)
    lg.setFont(lf)
    lg.setColor(textCol[1], textCol[2], textCol[3], alpha)
    lg.printf(labelTxt, x + 8, cy, w - 16, align or "center")
    cy = cy + lf:getHeight() + 3
  end
  local lineStep = font:getHeight() + 3
  for _, eff in ipairs(effs) do
    local ec = (eff.kind == "penalty") and { 1.0, 107 / 255, 107 / 255, 1 } or textCol
    modalWidgets.drawEffectTextWithArrow(font, eff.text, x + 8, cy, w - 16, align or "center", ec, ec, alpha)
    cy = cy + lineStep
  end
end

function M.draw(world, player, playerMod, viewW, viewH, onPick, onReroll, onAutoSkip)
  if not world or not world.isLevelUpOpen or not world.levelUpChoices then return end
  local C = theme.C
  local isMobile = (viewW < 680)
  local choices = world.levelUpChoices
  local pending = world.pendingLevelUps or 1
  local bossCtx = world.bossRewardContext

  -- 1. Atmospheric radial backdrop + .levelup-stasis-veil (over postfx blur_stasis.glsl)
  modalWidgets.drawModalBackdrop(viewW, viewH, "levelup")

  -- Pre-fetch text & measure intrinsic layout (matches CSS .levelup-intrinsic-stage + autofit)
  local hideSigilSub = isMobile and (bossCtx ~= nil)
  local sigilR = isMobile and 22 or max(34, min(43, floor(viewW * 0.03 + 0.5)))
  local eyebrowKey = bossCtx and "match.upgrade.bossEyebrow" or "match.upgrade.eyebrow"
  local subKey = bossCtx and "match.upgrade.bossSub" or "match.upgrade.sub"
  local eyebrowTxt = theme.utf8Upper(i18n.t(eyebrowKey))
  local titleTxt = theme.utf8Upper(i18n.t("match.upgrade.title"))
  local bWord = (pending == 1) and i18n.t("match.upgrade.blessings.one", { count = pending }) or i18n.t("match.upgrade.blessings.other", { count = pending })
  local subTxt = i18n.t(subKey) .. (pending > 1 and (" • " .. bWord) or "")

  local fEye = theme.font("cinzel", isMobile and 10 or 11.5, 800)
  local titleSz = isMobile and max(18, min(24, floor(viewW * 0.052 + 0.5))) or max(24, min(34, floor(viewW * 0.026 + 0.5)))
  local fTitle = theme.font("deco", titleSz, 900)
  local fSub = theme.font("outfit", isMobile and 11 or 12, 400)
  local fChipLbl = theme.font("cinzel", 9.5, 800)
  local fChipVal = theme.font("cinzel", 11.5, 800)
  local fAuto = theme.font("outfit", 10, 800)
  local fDisc = theme.font("outfit", 11, 400)

  local ascLbl = theme.utf8Upper(i18n.t("match.upgrade.ascension"))
  local ascVal = i18n.t("match.common.level", { number = player.level or 1 })
  if ascLbl:find("NV%.") or ascLbl:find("{") then ascLbl = "ASCENSÃO" end
  local qLbl = theme.utf8Upper(i18n.t("match.upgrade.queue"))
  local qVal = theme.utf8Upper(bWord)
  if qLbl:find("{") then qLbl = "FILA" end
  local autoLbl = "Auto-Completar (" .. tostring(pending) .. ")"

  local chipH = 26
  local chip1W = theme.measureTrackedText(ascLbl, fChipLbl, 1.0) + 7 + fChipVal:getWidth(ascVal) + 26
  local chip2W = (pending > 1) and (theme.measureTrackedText(qLbl, fChipLbl, 1.0) + 7 + fChipVal:getWidth(qVal) + 26) or 0
  local autoW = (pending > 1 and onAutoSkip) and (11 + 5 + fAuto:getWidth(autoLbl) + 22) or 0
  local autoH = 23

  local discKey = "cards.duration"
  local discTxt = i18n.t(discKey)
  if discTxt == discKey then
    discTxt = "Melhorias e pactos duram até o fim da partida. Curas são imediatas; o ouro é permanente."
  end
  local hasReroll = (player.rerolls or 0) > 0 and onReroll ~= nil
  local rerollH = isMobile and 44 or 42

  -- Precompute card presentations & natural heights
  local cardData = {}
  local cardW = isMobile and min(380, floor(viewW * 0.90)) or min(320, floor((min(viewW * 0.96, 1120) - 60) / 3))
  local gridGap = isMobile and 8 or 18
  local pedSize = isMobile and 42 or max(56, min(68, floor(viewW * 0.052 + 0.5)))

  local fCat = theme.font("cinzel", 9.5, 800)
  local fCardTitle = theme.font("cinzel", isMobile and 13 or 14.5, 800)
  local fBadge = theme.font("outfit", 9.5, 700)
  local fDesc = theme.font("outfit", isMobile and 10.5 or 11.0, 400)
  local fEff = theme.font("outfit", isMobile and 10.5 or 11, 800)
  local fProg = theme.font("outfit", 11, 400)
  local fPillLbl = theme.font("outfit", max(9, floor(fEff:getHeight() * 0.72)), 800)
  local effLineStep = fEff:getHeight() + 3

  local maxDesktopCardH = 280
  local totalMobileCardsH = 0

  for idx, c in ipairs(choices) do
    local st = M.resolveRarityStyle(c, player, playerMod)
    local pres = upgradePresentation.getUpgradePresentation(c.id, player)
    local effAll, effBonus, effPenalty = splitEffects(pres)
    local cat = resolveCardCategory(c, st.isDestiny)
    local cTitle = theme.utf8Upper(i18n.t("upgrades." .. c.id .. ".title"))
    local cBadge = theme.utf8Upper(i18n.t("upgrades." .. c.id .. ".badge"))
    local cDesc = i18n.t("upgrades." .. c.id .. ".description")
    local progTxt = (pres.progress and pres.progress ~= "") and pres.progress or ""

    local pillH, bonusH, penaltyH = 0, 0, 0
    if st.isDestiny then
      local bCount = max(1, #effBonus)
      local pCount = max(1, #effPenalty)
      bonusH = 10 + fPillLbl:getHeight() + 3 + bCount * effLineStep
      penaltyH = 10 + fPillLbl:getHeight() + 3 + pCount * effLineStep
    else
      local eCount = max(1, #effAll)
      pillH = 10 + eCount * effLineStep
    end

    local d = {
      opt = c, idx = idx, st = st, pres = pres, cat = cat,
      title = cTitle, badge = cBadge, desc = cDesc, progress = progTxt,
      effAll = effAll, effBonus = effBonus, effPenalty = effPenalty,
      pillH = pillH, bonusH = bonusH, penaltyH = penaltyH,
    }

    if isMobile then
      local descH = measureWrappedHeight(fDesc, cDesc, cardW - 24, 1.32)
      local tradeH = st.isDestiny and (bonusH + 4 + penaltyH) or pillH
      local progH = (progTxt ~= "") and (6 + fProg:getHeight()) or 0
      d.natH = 10 + 18 + 6 + pedSize + 6 + descH + 6 + tradeH + progH + 10
      totalMobileCardsH = totalMobileCardsH + d.natH + (idx > 1 and gridGap or 0)
    else
      local titleH = measureWrappedHeight(fCardTitle, cTitle, cardW - 28, 1.22)
      local descH = measureWrappedHeight(fDesc, cDesc, cardW - 28, 1.35)
      local tradeH = st.isDestiny and (bonusH + 5 + penaltyH) or pillH
      local progH = (progTxt ~= "") and (6 + fProg:getHeight()) or 0
      d.natH = 14 + 16 + 8 + pedSize + 10 + titleH + 2 + fBadge:getHeight() + 6 + descH + 8 + tradeH + progH + 12
      if d.natH > maxDesktopCardH then maxDesktopCardH = d.natH end
    end
    cardData[idx] = d
  end

  -- Measure Boss Banner height if present
  local bossH = 0
  if bossCtx then
    bossH = isMobile and 64 or 72
  end

  local subMaxW = isMobile and min(viewW - 44, 330) or 680
  local subH = hideSigilSub and 0 or measureWrappedHeight(fSub, subTxt, subMaxW, 1.28)
  local discMaxW = isMobile and min(viewW - 32, 360) or 680
  local discH = measureWrappedHeight(fDisc, discTxt, discMaxW, 1.35)

  -- Sum total intrinsic stage height
  local stageH = 0
  if bossH > 0 then stageH = stageH + bossH + (isMobile and 8 or 12) end
  if not hideSigilSub then stageH = stageH + sigilR * 2 + (isMobile and 10 or 12) end
  stageH = stageH + fEye:getHeight() + 4
  stageH = stageH + fTitle:getHeight() + (hideSigilSub and 6 or 3)
  if not hideSigilSub then stageH = stageH + subH + (isMobile and 8 or 10) end
  if isMobile then
    stageH = stageH + chipH + ((autoW > 0) and (7 + autoH) or 0) + 12
    stageH = stageH + totalMobileCardsH + 14
  else
    stageH = stageH + chipH + 22
    stageH = stageH + maxDesktopCardH + 18
  end
  stageH = stageH + discH + (hasReroll and (12 + rerollH) or 0)

  -- Autofit scale if intrinsic stage exceeds viewport (e.g., 3 destiny cards on compact screen or boss banner)
  local availStageH = viewH - (isMobile and 20 or 28)
  local fitScale = (stageH > availStageH and stageH > 0) and (availStageH / stageH) or 1.0
  local scaledH = stageH * fitScale
  local baseY = max(isMobile and 10 or 14, (viewH - scaledH) * 0.5)

  -- Helper to map scaled stage coordinates into screen coordinates for widget hitboxes
  local pivotX = viewW * 0.5
  local function toScreenRect(rx, ry, rw, rh)
    if fitScale == 1.0 then return rx, ry, rw, rh end
    return pivotX + (rx - pivotX) * fitScale, baseY + (ry - baseY) * fitScale, rw * fitScale, rh * fitScale
  end

  local hAlpha, hDy = modalWidgets.cascade(openTime, 0.0, 0.35, 12)

  lg.push()
  if fitScale ~= 1.0 then
    lg.translate(pivotX, baseY)
    lg.scale(fitScale, fitScale)
    lg.translate(-pivotX, -baseY)
  end

  local curY = baseY + hDy

  -- 2. Boss Reward Banner (#boss-reward-banner)
  if bossCtx then
    local bw = isMobile and min(viewW - 24, 368) or min(viewW - 60, 520)
    local bx = pivotX - bw * 0.5
    vg.push(); vg.setIdentity(); vg.setAlpha(hAlpha)
    local bg = vg.linearGradientCompiled(bx, curY, bx + bw, curY + bossH, BOSS_BANNER_STOPS)
    vg.setFillGradient(bg)
    vg.roundRect("fill", bx, curY, bw, bossH, 12)
    vg.setFillGradient(nil)
    vg.pop()
    lg.setColor(241 / 255, 196 / 255, 15 / 255, 0.65 * hAlpha)
    lg.setLineWidth(1.5)
    lg.rectangle("line", bx, curY, bw, bossH, 12, 12)

    local bDefTxt = theme.utf8Upper(i18n.t("match.upgrade.bossDefeated"))
    local fBD = theme.font("cinzel", isMobile and 8.5 or 10, 800)
    local bpW = theme.measureTrackedText(bDefTxt, fBD, 1.3) + 34
    local bpH = 18
    local bpX = pivotX - bpW * 0.5
    lg.setColor(241 / 255, 196 / 255, 15 / 255, 0.25 * hAlpha)
    lg.rectangle("fill", bpX, curY + 7, bpW, bpH, 9, 9)
    lg.setColor(241 / 255, 196 / 255, 15 / 255, 0.50 * hAlpha)
    lg.setLineWidth(1.0)
    lg.rectangle("line", bpX, curY + 7, bpW, bpH, 9, 9)
    icons.drawUi("boss_crown", bpX + 12, curY + 7 + bpH * 0.5, 11, 241 / 255, 196 / 255, 15 / 255, hAlpha)
    theme.drawTrackedText(bDefTxt, bpX + 22, curY + 7 + (bpH - fBD:getHeight()) * 0.5 + 0.5, nil, fBD, { 241 / 255, 196 / 255, 15 / 255, hAlpha }, "left", 1.3)

    local bName = theme.utf8Upper(tostring(bossCtx.bossName or ""))
    local bTitle = i18n.t("match.upgrade.victory", { boss = bName })
    local fBT = theme.font("cinzel", isMobile and 12.5 or 15, 800)
    theme.drawShadowedText(bTitle, bx + 10, curY + 29, bw - 20, fBT, { 1, 1, 1, hAlpha }, "center", {
      dropShadow = { dx = 0, dy = 2, alpha = 0.85 }, glow = { color = { 241 / 255, 196 / 255, 15 / 255 }, radius = 2.5, alpha = 0.45, passes = 4 }, tracking = 1.2
    })

    local curChoice = (bossCtx.chosenCount or 0) + 1
    local totalB = max(bossCtx.totalCount or pending, (bossCtx.chosenCount or 0) + pending)
    local remB = max(0, pending - 1)
    local cntTxt = i18n.t("match.upgrade.counter", { total = totalB, current = curChoice, remaining = remB })
    lg.setFont(theme.font("outfit", isMobile and 10 or 12, 700))
    lg.setColor(243 / 255, 156 / 255, 18 / 255, hAlpha)
    lg.printf(cntTxt, bx + 10, curY + bossH - (isMobile and 17 or 19), bw - 20, "center")

    curY = curY + bossH + (isMobile and 8 or 12)
  end

  -- 3. 8-Layer Ascension Sigil
  if not hideSigilSub then
    modalWidgets.drawLevelUpSigil(pivotX, curY + sigilR, sigilR, clock, hAlpha)
    curY = curY + sigilR * 2 + (isMobile and 10 or 12)
  end

  -- 4. Eyebrow, Monumental Title & Subtitle
  local eyeH = drawLevelUpEyebrow(eyebrowTxt, pivotX, curY, isMobile and (viewW - 24) or 560, isMobile, hAlpha)
  curY = curY + eyeH + 4

  -- Layered warm gold/amber title shadow (matches CSS text-shadow: 0 0 18px gold, 0 0 35px orange, 2px 3px 6px black)
  theme.drawShadowedText(titleTxt, 12, curY, viewW - 24, fTitle, { 1, 1, 1, hAlpha }, "center", {
    tracking = isMobile and 1.8 or 3.4,
    dropShadow = { dx = 2, dy = 3, alpha = 0.90 },
    glow = { color = { 241 / 255, 196 / 255, 15 / 255 }, radius = 4.5, alpha = 0.50, passes = 8 },
  })
  curY = curY + fTitle:getHeight() + (hideSigilSub and 6 or 3)

  if not hideSigilSub then
    lg.setFont(fSub)
    lg.setColor(148 / 255, 163 / 255, 184 / 255, hAlpha)
    lg.printf(subTxt, pivotX - subMaxW * 0.5, curY, subMaxW, "center")
    curY = curY + subH + (isMobile and 8 or 10)
  end

  -- 5. Meta Chips Row (2-corner diagonal chamfer + Auto-Completar rounded amber button)
  local chipGap = 10
  if isMobile then
    local r1W = chip1W + (chip2W > 0 and (chipGap + chip2W) or 0)
    local cx = pivotX - r1W * 0.5
    drawMetaChip(cx, curY, chip1W, chipH, ascLbl, ascVal, { 0, 245 / 255, 212 / 255 }, fChipLbl, fChipVal, hAlpha)
    cx = cx + chip1W + chipGap
    if chip2W > 0 then
      drawMetaChip(cx, curY, chip2W, chipH, qLbl, qVal, { 1, 209 / 255, 102 / 255 }, fChipLbl, fChipVal, hAlpha)
    end
    curY = curY + chipH
    if autoW > 0 then
      local ax = pivotX - autoW * 0.5
      local ay = curY + 7
      local hX, hY, hW, hH = toScreenRect(ax, ay, autoW, autoH)
      drawAutoSkipBtn("lvl_auto_skip", ax, ay, autoW, autoH, autoLbl, onAutoSkip, hAlpha, hX, hY, hW, hH)
      curY = ay + autoH
    end
    curY = curY + 12
  else
    local totalW = chip1W + (chip2W > 0 and (chipGap + chip2W) or 0) + (autoW > 0 and (chipGap + autoW) or 0)
    local cx = pivotX - totalW * 0.5
    drawMetaChip(cx, curY, chip1W, chipH, ascLbl, ascVal, { 0, 245 / 255, 212 / 255 }, fChipLbl, fChipVal, hAlpha)
    cx = cx + chip1W + chipGap
    if chip2W > 0 then
      drawMetaChip(cx, curY, chip2W, chipH, qLbl, qVal, { 1, 209 / 255, 102 / 255 }, fChipLbl, fChipVal, hAlpha)
      cx = cx + chip2W + chipGap
    end
    if autoW > 0 then
      local ay = curY + floor((chipH - autoH) * 0.5 + 0.5)
      local hX, hY, hW, hH = toScreenRect(cx, ay, autoW, autoH)
      drawAutoSkipBtn("lvl_auto_skip", cx, ay, autoW, autoH, autoLbl, onAutoSkip, hAlpha, hX, hY, hW, hH)
    end
    curY = curY + chipH + 22
  end

  -- 6. Tarot Cards Grid / Stack
  if not isMobile then
    local totalGridW = #cardData * cardW + max(0, #cardData - 1) * gridGap
    local startX = pivotX - totalGridW * 0.5
    local gridY = curY

    for i, d in ipairs(cardData) do
      local cAlpha, cDy = modalWidgets.cascade(openTime, 0.10 + (i - 1) * 0.05, 0.42, 22)
      local x = startX + (i - 1) * (cardW + gridGap)
      local hX, hY, hW, hH = toScreenRect(x, gridY, cardW, maxDesktopCardH)
      local hit = widgets.registerRect("upg_card_" .. d.idx, hX, hY, hW, hH, function()
        if onPick then onPick(d.idx) end
      end)
      local lift = hit.hovered and -8 or 0
      local y = gridY + cDy + lift
      local st = d.st

      drawTarotCardSurface(x, y, cardW, maxDesktopCardH, st, hit.hovered, cAlpha)

      -- Card Header Bar (Category left, Synergy/Pact tag center, Hotkey [ N ] right)
      local hdrY = y + 14
      drawCategoryTag(x + 14, hdrY, d.cat, st.isDestiny, cAlpha)

      if st.isDestiny or st.isSynergy then
        drawSynergyOrPactTag(x + cardW * 0.5 + 2, hdrY - 2, st.isDestiny, false, cAlpha)
      end

      -- Hotkey badge: [ 1 ] (Outfit 800 10px, gold, r=4px)
      local kStr = "[ " .. tostring(d.idx) .. " ]"
      local fk = theme.font("outfit", 10, 800)
      local kw = fk:getWidth(kStr) + 14
      local kh = 18
      local kx = x + cardW - kw - 14
      local ky = hdrY - 1
      lg.setColor(1.0, 209 / 255, 102 / 255, 0.15 * cAlpha)
      lg.rectangle("fill", kx, ky, kw, kh, 4, 4)
      lg.setColor(1.0, 209 / 255, 102 / 255, 0.40 * cAlpha)
      lg.setLineWidth(1.0)
      lg.rectangle("line", kx, ky, kw, kh, 4, 4)
      lg.setFont(fk)
      lg.setColor(1.0, 209 / 255, 102 / 255, cAlpha)
      lg.printf(kStr, kx, ky + (kh - fk:getHeight()) * 0.5, kw, "center")

      -- Icon Pedestal
      local pedCY = y + 42 + pedSize * 0.5
      drawIconPedestal(x + cardW * 0.5, pedCY, pedSize, st, d.opt.id, false, cAlpha)

      -- Title + Rarity/Type Mini-Badge
      local ty = pedCY + pedSize * 0.5 + 12
      theme.drawTrackedText(d.title, x + 14, ty, cardW - 28, fCardTitle, { 1, 1, 1, cAlpha }, "center", 0.8)
      local titleH = measureWrappedHeight(fCardTitle, d.title, cardW - 28, 1.22)
      local by = ty + titleH + 2
      if st.rarity ~= "card-common" then
        theme.drawTrackedText(d.badge, x + 14, by + 0.5, cardW - 28, fBadge, { st.badgeCol[1], st.badgeCol[2], st.badgeCol[3], 0.32 * cAlpha }, "center", 1.0)
      end
      theme.drawTrackedText(d.badge, x + 14, by, cardW - 28, fBadge, { st.badgeCol[1], st.badgeCol[2], st.badgeCol[3], cAlpha }, "center", 1.0)

      -- Description (always rendered, including Destiny cards!)
      local descY = by + fBadge:getHeight() + 6
      theme.drawWrappedText(d.desc, x + 14, descY, cardW - 28, fDesc, { 148 / 255, 163 / 255, 184 / 255, cAlpha }, "center", 4)

      -- Bottom Anchored Stat Pill(s) + Progress Text below pill
      local progH = (d.progress ~= "") and (6 + fProg:getHeight()) or 0
      local botY = y + maxDesktopCardH - 14 - progH
      if st.isDestiny then
        local py = botY - d.penaltyH
        drawEffectPill(x + 14, py, cardW - 28, d.penaltyH,
          (#d.effPenalty > 0) and d.effPenalty or { { text = i18n.t("upgrades." .. d.opt.id .. ".penaltyText"), kind = "penalty" } },
          { 231 / 255, 76 / 255, 60 / 255, 0.16 }, { 231 / 255, 76 / 255, 60 / 255, 0.60 },
          i18n.t("cards.penalty"), { 1.0, 107 / 255, 107 / 255, 1 }, fEff, "center", cAlpha)
        local pby = py - 5 - d.bonusH
        drawEffectPill(x + 14, pby, cardW - 28, d.bonusH,
          (#d.effBonus > 0) and d.effBonus or { { text = i18n.t("upgrades." .. d.opt.id .. ".bonusText"), kind = "bonus" } },
          { 46 / 255, 204 / 255, 113 / 255, 0.14 }, { 46 / 255, 204 / 255, 113 / 255, 0.55 },
          i18n.t("cards.benefit"), { 46 / 255, 204 / 255, 113 / 255, 1 }, fEff, "center", cAlpha)
      else
        local py = botY - d.pillH
        drawEffectPill(x + 14, py, cardW - 28, d.pillH,
          d.effAll,
          { 8 / 255, 12 / 255, 22 / 255, 0.85 }, st.pillBorder,
          nil, st.effectCol, fEff, "center", cAlpha)
      end

      if d.progress ~= "" then
        modalWidgets.drawEffectTextWithArrow(fProg, d.progress, x + 14, botY + 6, cardW - 28, "center", { 181 / 255, 191 / 255, 210 / 255, 1 }, { 181 / 255, 191 / 255, 210 / 255, 1 }, cAlpha)
      end
    end
    curY = gridY + maxDesktopCardH + 18
  else
    -- MOBILE PORTRAIT STACK (natural per-card height — exact match with orig_v1_modal_levelup_mobile!)
    local startX = pivotX - cardW * 0.5
    for i, d in ipairs(cardData) do
      local cAlpha, cDy = modalWidgets.cascade(openTime, 0.08 + (i - 1) * 0.05, 0.36, 14)
      local hX, hY, hW, hH = toScreenRect(startX, curY, cardW, d.natH)
      local hit = widgets.registerRect("m_upg_card_" .. d.idx, hX, hY, hW, hH, function()
        if onPick then onPick(d.idx) end
      end)
      local y = curY + cDy
      local st = d.st

      drawTarotCardSurface(startX, y, cardW, d.natH, st, hit.hovered, cAlpha)

      -- Row 1: Category tag left + Synergy/Cursed tag right (NO hotkey badge on mobile)
      drawCategoryTag(startX + 12, y + 10, d.cat, st.isDestiny, cAlpha)
      if st.isDestiny or st.isSynergy then
        local txtTmp = st.isDestiny and theme.utf8Upper(i18n.t("content.cursedPact")) or theme.utf8Upper(i18n.t("content.fusionIngredient"))
        local fTag = theme.font("cinzel", 8.5, 800)
        local estW = theme.measureTrackedText(txtTmp, fTag, 0.8) + 26
        drawSynergyOrPactTag(startX + cardW - 12 - estW * 0.5, y + 8, st.isDestiny, true, cAlpha)
      end

      -- Row 2: Pedestal left + Title & Rarity badge right
      local pedCX = startX + 12 + pedSize * 0.5
      local pedCY = y + 32 + pedSize * 0.5
      drawIconPedestal(pedCX, pedCY, pedSize, st, d.opt.id, true, cAlpha)

      local tx = startX + 12 + pedSize + 12
      local tw = cardW - (tx - startX) - 12
      theme.drawTrackedText(d.title, tx, pedCY - 13, tw, fCardTitle, { 1, 1, 1, cAlpha }, "left", 0.7)
      theme.drawTrackedText(d.badge, tx, pedCY + 4, tw, fBadge, { st.badgeCol[1], st.badgeCol[2], st.badgeCol[3], cAlpha }, "left", 0.9)

      -- Row 3: Description full-width left-aligned
      local descY = y + 32 + pedSize + 6
      local descH = measureWrappedHeight(fDesc, d.desc, cardW - 24, 1.32)
      theme.drawWrappedText(d.desc, startX + 12, descY, cardW - 24, fDesc, { 148 / 255, 163 / 255, 184 / 255, cAlpha }, "left", 4)

      -- Row 4: Effect pill(s) full-width
      local effY = descY + descH + 6
      if st.isDestiny then
        drawEffectPill(startX + 12, effY, cardW - 24, d.bonusH,
          (#d.effBonus > 0) and d.effBonus or { { text = i18n.t("upgrades." .. d.opt.id .. ".bonusText"), kind = "bonus" } },
          { 46 / 255, 204 / 255, 113 / 255, 0.14 }, { 46 / 255, 204 / 255, 113 / 255, 0.55 },
          i18n.t("cards.benefit"), { 46 / 255, 204 / 255, 113 / 255, 1 }, fEff, "left", cAlpha)
        drawEffectPill(startX + 12, effY + d.bonusH + 4, cardW - 24, d.penaltyH,
          (#d.effPenalty > 0) and d.effPenalty or { { text = i18n.t("upgrades." .. d.opt.id .. ".penaltyText"), kind = "penalty" } },
          { 231 / 255, 76 / 255, 60 / 255, 0.16 }, { 231 / 255, 76 / 255, 60 / 255, 0.60 },
          i18n.t("cards.penalty"), { 1.0, 107 / 255, 107 / 255, 1 }, fEff, "left", cAlpha)
        effY = effY + d.bonusH + 4 + d.penaltyH
      else
        drawEffectPill(startX + 12, effY, cardW - 24, d.pillH,
          d.effAll,
          { 8 / 255, 12 / 255, 22 / 255, 0.85 }, st.pillBorder,
          nil, st.effectCol, fEff, "left", cAlpha)
        effY = effY + d.pillH
      end

      if d.progress ~= "" then
        modalWidgets.drawEffectTextWithArrow(fProg, d.progress, startX + 12, effY + 5, cardW - 24, "left", { 181 / 255, 191 / 255, 210 / 255, 1 }, { 181 / 255, 191 / 255, 210 / 255, 1 }, cAlpha)
      end

      curY = curY + d.natH + gridGap
    end
    curY = curY - gridGap + 14
  end

  -- 7. Duration Disclaimer Note (#upgrade-duration-note)
  lg.setFont(fDisc)
  lg.setColor(181 / 255, 191 / 255, 210 / 255, hAlpha)
  lg.printf(discTxt, pivotX - discMaxW * 0.5, curY, discMaxW, "center")
  curY = curY + discH + 12

  -- 8. Noble Purple Reroll Button (.btn-levelup-reroll)
  if hasReroll then
    local lbl = theme.utf8Upper(i18n.t("match.upgrade.reroll"))
    local remTxt = tostring(player.rerolls) .. " " .. i18n.t("match.upgrade.remaining")
    local lf = theme.font("cinzel", isMobile and 12.5 or 13.5, 800)
    local rf = theme.font("outfit", 10.5, 700)
    local hf = theme.font("outfit", 10, 800)
    local lw = theme.measureTrackedText(lbl, lf, 1.5)
    local remW = rf:getWidth(remTxt) + 18
    local hkStr = "[ R ]"
    local hkW = isMobile and 0 or hf:getWidth(hkStr)
    local contentW = 15 + 8 + lw + 12 + remW + (hkW > 0 and (12 + hkW) or 0)
    local rw = isMobile and cardW or max(400, ceil(contentW + 48))
    local rx = pivotX - rw * 0.5
    local ry = curY

    local hX, hY, hW, hH = toScreenRect(rx, ry, rw, rerollH)
    local hit = widgets.registerRect("upg_reroll", hX, hY, hW, hH, onReroll)
    local hov = hit.hovered
    local btnY = ry + (hov and -2 or 0)
    local rad = 9

    -- Outer amethyst glow (subtle warm purple bloom)
    lg.setColor(142 / 255, 68 / 255, 173 / 255, (hov and 0.28 or 0.14) * hAlpha)
    lg.rectangle("fill", rx - 6, btnY - 4, rw + 12, rerollH + 10, rad + 5, rad + 5)
    lg.setColor(142 / 255, 68 / 255, 173 / 255, (hov and 0.36 or 0.20) * hAlpha)
    lg.rectangle("fill", rx - 2, btnY - 1, rw + 4, rerollH + 4, rad + 2, rad + 2)

    -- 135deg purple gradient fill
    vg.push(); vg.setIdentity(); vg.setAlpha(hAlpha * 0.94)
    local rg = vg.linearGradientCompiled(rx, btnY, rx + rw, btnY + rerollH, REROLL_BTN_STOPS)
    vg.setFillGradient(rg)
    vg.roundRect("fill", rx, btnY, rw, rerollH, rad)
    vg.setFillGradient(nil)
    vg.pop()

    -- Top inset highlight + crisp #be79df border
    lg.setColor(1, 1, 1, 0.24 * hAlpha)
    lg.setLineWidth(1.0)
    lg.line(rx + rad, btnY + 1, rx + rw - rad, btnY + 1)
    lg.setColor(190 / 255, 121 / 255, 223 / 255, (hov and 1.0 or 0.85) * hAlpha)
    lg.setLineWidth(1.5)
    lg.rectangle("line", rx, btnY, rw, rerollH, rad, rad)
    lg.setLineWidth(1)

    local ix = rx + (rw - contentW) * 0.5
    icons.drawUi("dice", ix + 7.5, btnY + rerollH * 0.5, 15, 1, 1, 1, hAlpha)
    theme.drawTrackedText(lbl, ix + 23, btnY + (rerollH - lf:getHeight()) * 0.5 + 0.5, nil, lf, { 1, 1, 1, hAlpha }, "left", 1.5)

    local px = ix + 23 + lw + 12
    local py = btnY + (rerollH - 22) * 0.5
    lg.setColor(0, 0, 0, 0.45 * hAlpha)
    lg.rectangle("fill", px, py, remW, 22, 11, 11)
    lg.setColor(190 / 255, 121 / 255, 223 / 255, 0.40 * hAlpha)
    lg.setLineWidth(1.0)
    lg.rectangle("line", px, py, remW, 22, 11, 11)
    lg.setFont(rf)
    lg.setColor(1.0, 209 / 255, 102 / 255, hAlpha)
    lg.printf(remTxt, px, py + (22 - rf:getHeight()) * 0.5, remW, "center")

    if hkW > 0 then
      -- Plain text [ R ] matching CSS .reroll-hotkey-hint (NO boxed keycap!)
      lg.setFont(hf)
      lg.setColor(1, 1, 1, 0.70 * hAlpha)
      lg.print(hkStr, px + remW + 12, btnY + (rerollH - hf:getHeight()) * 0.5)
    end
  end

  lg.pop()
end

return M
