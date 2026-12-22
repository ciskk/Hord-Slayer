-- Immediate-mode UI hit-region, button, slider & hover SFX manager
local theme = require("src.ui.theme")
local icons = require("src.ui.icons")
local vectorIcons = require("src.ui.vectorIcons")
local vg = require("src.render.vg")

local M = {}

local max = math.max
local min = math.min
local sin = math.sin
local cos = math.cos
local floor = math.floor
local TAU = math.pi * 2

local regions = {}
local regionCount = 0
local hoveredId = nil
local prevHoveredId = nil
local activeSlider = nil
local activeSliderTouchId = nil
local audioRef = nil
local mouseX, mouseY = -999, -999
local touchActiveMode = false
local isTouchDown = false
local animClock = 0

function M.setAudio(audioMod)
  audioRef = audioMod
end

function M.beginFrame(mx, my, dt)
  animClock = animClock + (dt or 0.016)
  if not touchActiveMode then
    mouseX = mx or love.mouse.getX()
    mouseY = my or love.mouse.getY()
  end
  regionCount = 0
end

local function pointInRect(px, py, r)
  return px >= r.x and px <= (r.x + r.w) and py >= r.y and py <= (r.y + r.h)
end

function M.endFrame()
  local topHover = nil
  if not touchActiveMode or isTouchDown then
    for i = regionCount, 1, -1 do
      local r = regions[i]
      if not r.disabled and pointInRect(mouseX, mouseY, r) then
        topHover = r.id
        break
      end
    end
  end
  hoveredId = topHover
  prevHoveredId = hoveredId
end

function M.isHovered(id)
  return hoveredId == id
end

local function allocRegion()
  regionCount = regionCount + 1
  local reg = regions[regionCount]
  if not reg then
    reg = {}
    regions[regionCount] = reg
  end
  return reg
end

function M.registerBlocker(id, x, y, w, h, onClick)
  local reg = allocRegion()
  reg.id = id
  reg.x = x; reg.y = y; reg.w = w; reg.h = h
  reg.onClick = onClick
  reg.onRelease = nil
  reg.isSlider = false
  reg.disabled = false
  reg.silent = true
end

function M.registerRect(id, x, y, w, h, onClick, opts)
  local reg = allocRegion()
  reg.id = id
  reg.x = x; reg.y = y; reg.w = w; reg.h = h
  reg.onClick = onClick
  reg.onRelease = nil
  reg.isSlider = false
  reg.disabled = opts and not not opts.disabled or false
  reg.silent = opts and not not opts.silent or false
  local hov = (not reg.disabled) and (not touchActiveMode or isTouchDown) and pointInRect(mouseX, mouseY, reg)
  return { hovered = hov, pressed = hov and (love.mouse.isDown(1) or isTouchDown) }
end

function M.getClock()
  return animClock
end

local STYLES = {
  primary_gold = {
    shape  = "rounded", radius = 9,
    fill   = { 0.85, 0.65, 0.14, 0.96 },
    hover  = { 0.98, 0.78, 0.24, 1.00 },
    border = { 1.00, 0.86, 0.45, 1.00 },
    text   = { 0.03, 0.04, 0.06, 1.00 },
    inset  = 0.52,
    glow   = { color = { 1.00, 0.82, 0.35 }, alpha = 0.28 },
    shadow = { dy = 5, alpha = 0.55 },
    shimmer = true,
    grad   = { type = "linear", diag = true, stops3 = { { 1.00, 0.88, 0.38, 0.98 }, { 0.86, 0.62, 0.11, 0.98 }, { 0.96, 0.77, 0.16, 0.98 } } },
  },
  primary_cyan = {
    shape  = "rounded", radius = 9,
    fill   = { 0.02, 0.76, 0.74, 0.95 },
    hover  = { 0.08, 0.94, 0.86, 1.00 },
    border = { 0.50, 1.00, 0.95, 1.00 },
    text   = { 0.02, 0.04, 0.06, 1.00 },
    inset  = 0.48,
    glow   = { color = { 0.00, 0.96, 0.83 }, alpha = 0.28 },
    shadow = { dy = 5, alpha = 0.55 },
    shimmer = true,
    grad   = { type = "linear", diag = true, stops3 = { { 0.05, 0.98, 0.86, 0.98 }, { 0.00, 0.72, 0.74, 0.98 }, { 0.02, 0.86, 0.82, 0.98 } } },
  },
  crimson = {
    shape  = "rounded", radius = 9,
    fill   = { 0.22, 0.05, 0.08, 0.92 },
    hover  = { 0.40, 0.09, 0.12, 0.98 },
    border = { 0.91, 0.30, 0.24, 0.58 },
    text   = { 1.00, 0.52, 0.52, 1.00 },
    inset  = 0.16,
    shadow = { dy = 4, alpha = 0.45 },
    grad   = { type = "linear", diag = false, from = { 0.26, 0.06, 0.10, 0.90 }, to = { 0.14, 0.03, 0.06, 0.94 } },
  },
  amethyst = {
    shape  = "rounded", radius = 9,
    fill   = { 0.369, 0.153, 0.463, 0.96 },
    hover  = { 0.480, 0.220, 0.600, 1.00 },
    border = { 0.745, 0.475, 0.875, 0.95 },
    text   = { 1.00, 1.00, 1.00, 1.00 },
    inset  = 0.34,
    glow   = { color = { 0.66, 0.33, 0.97 }, alpha = 0.30 },
    shadow = { dy = 5, alpha = 0.50 },
    grad   = { type = "linear", diag = true, stops3 = { { 0.557, 0.267, 0.678, 0.96 }, { 0.369, 0.153, 0.463, 0.96 }, { 0.243, 0.071, 0.314, 0.98 } } },
  },
  relic = {
    shape  = "rounded", radius = 9,
    fill   = { 0.045, 0.068, 0.130, 0.88 },
    hover  = { 0.085, 0.130, 0.225, 0.96 },
    border = { 1.00, 1.00, 1.00, 0.18 },
    text   = { 0.84, 0.88, 0.94, 1.00 },
    inset  = 0.14,
    shadow = { dy = 4, alpha = 0.45 },
    grad   = { type = "linear", diag = false, from = { 0.060, 0.088, 0.160, 0.86 }, to = { 0.030, 0.048, 0.095, 0.94 } },
  },
  ghost = {
    shape  = "rounded", radius = 8,
    fill   = { 0.065, 0.088, 0.148, 0.84 },
    hover  = { 0.115, 0.155, 0.245, 0.94 },
    border = { 0.28, 0.35, 0.48, 0.68 },
    text   = { 0.86, 0.91, 0.96, 1.00 },
    inset  = 0.12,
    grad   = { type = "linear", diag = false, from = { 0.080, 0.105, 0.175, 0.84 }, to = { 0.045, 0.062, 0.110, 0.90 } },
  },
  tab = {
    shape  = "chamfer", cut = 6,
    fill   = { 0.055, 0.076, 0.132, 0.84 },
    hover  = { 0.095, 0.130, 0.215, 0.94 },
    border = { 0.22, 0.27, 0.38, 0.70 },
    text   = { 0.66, 0.73, 0.83, 1.00 },
    inset  = 0.10,
    grad   = { type = "linear", diag = false, from = { 0.068, 0.092, 0.152, 0.84 }, to = { 0.042, 0.058, 0.102, 0.90 } },
  },
  tab_active = {
    shape  = "chamfer", cut = 6,
    fill   = { 0.115, 0.175, 0.275, 0.96 },
    hover  = { 0.145, 0.215, 0.335, 1.00 },
    border = { 1.00, 0.82, 0.40, 0.92 },
    text   = { 1.00, 0.90, 0.58, 1.00 },
    inset  = 0.24,
    glow   = { color = { 1.00, 0.82, 0.40 }, alpha = 0.18 },
    grad   = { type = "linear", diag = false, from = { 0.135, 0.195, 0.305, 0.96 }, to = { 0.080, 0.130, 0.220, 0.98 } },
  },
}

local btnPanelOpts = {}
local btnShimOpts = { t = 0, period = 3.2, alpha = 0.48 }

function M.drawButton(id, x, y, w, h, label, styleName, onClick, opts)
  opts = opts or {}
  local state = M.registerRect(id, x, y, w, h, onClick, opts)
  local st = STYLES[styleName or "ghost"] or STYLES.ghost
  local fill = state.hovered and st.hover or st.fill
  local border = opts.borderColor or st.border
  local textCol = opts.textColor or st.text
  if opts.customFill then
    fill = state.hovered and (opts.customHover or opts.customFill) or opts.customFill
  end
  if opts.disabled then
    fill = { 0.08, 0.09, 0.12, 0.65 }
    border = { 0.22, 0.24, 0.30, 0.45 }
    textCol = { 0.48, 0.52, 0.60, 0.75 }
  end

  local lift = (state.hovered and not opts.disabled and not opts.noLift) and -1.5 or 0
  local shape = opts.shape or st.shape or "rounded"
  btnPanelOpts.shadow = (not opts.disabled) and (opts.shadow ~= nil and opts.shadow or st.shadow) or nil
  btnPanelOpts.glow = (not opts.disabled) and (opts.glow or (state.hovered and border and { color = border, alpha = 0.25 } or st.glow)) or nil
  btnPanelOpts.insetHighlight = (not opts.disabled) and (opts.insetHighlight ~= nil and opts.insetHighlight or st.inset) or nil
  btnPanelOpts.gradient = (not opts.disabled) and (opts.gradient or (opts.customFill and "vertical" or st.grad)) or nil
  btnPanelOpts.glassSheen = opts.glassSheen
  btnPanelOpts.topGlow = opts.topGlow

  local useShim = (not opts.disabled) and ((opts.shimmer ~= nil) and opts.shimmer or st.shimmer)
  if useShim then
    btnShimOpts.t = (type(useShim) == "table" and useShim.t) or animClock
    btnShimOpts.period = (type(useShim) == "table" and useShim.period) or 3.2
    btnShimOpts.alpha = (type(useShim) == "table" and useShim.alpha) or 0.46
    btnShimOpts.phase = (type(useShim) == "table" and useShim.phase) or nil
    btnShimOpts.color = (type(useShim) == "table" and useShim.color) or nil
    btnPanelOpts.shimmer = btnShimOpts
  else
    btnPanelOpts.shimmer = nil
  end

  local bw = opts.borderW or 1.3
  if shape == "chamfer" then
    theme.drawChamferedPanel(x, y + lift, w, h, opts.cut or st.cut or 6, fill, border, bw, btnPanelOpts)
  elseif shape == "octagon" then
    theme.drawOctagonPanel(x, y + lift, w, h, opts.cut or 9, fill, border, bw, btnPanelOpts)
  elseif shape == "circle" then
    local rad = min(w, h) * 0.5
    theme.drawRoundedPanel(x, y + lift, w, h, rad, fill, border, bw, btnPanelOpts)
  elseif shape == "pill" then
    local rad = h * 0.5
    theme.drawRoundedPanel(x, y + lift, w, h, rad, fill, border, bw, btnPanelOpts)
  else
    local rad = opts.radius or st.radius or 9
    theme.drawRoundedPanel(x, y + lift, w, h, rad, fill, border, bw, btnPanelOpts)
  end

  local hasIcon = (opts.vectorIcon ~= nil) or (opts.icon ~= nil)
  local padX = hasIcon and 28 or 10
  if hasIcon then
    local ix = label and label ~= "" and (x + 18) or (x + w * 0.5)
    local icCol = opts.iconColor or textCol
    if opts.vectorIcon then
      vectorIcons.drawNavIcon(opts.vectorIcon, ix, y + lift + h * 0.5, opts.iconSize or 16, icCol, icCol[4] or 1)
    else
      icons.drawUi(opts.icon, ix, y + lift + h * 0.5, opts.iconSize or 16, icCol[1], icCol[2], icCol[3], icCol[4] or 1)
    end
  end

  if label and label ~= "" then
    local f = opts.font or theme.font("cinzel", opts.fontSize or 12, opts.fontWeight or 700)
    love.graphics.setFont(f)
    love.graphics.setColor(textCol[1], textCol[2], textCol[3], textCol[4] or 1)
    local tx = hasIcon and (x + padX) or (x + 6)
    local tw = hasIcon and (w - padX - 8) or (w - 12)
    if opts.hotkey and not opts.hideHotkey then tw = tw - 48 end
    local align = opts.align or (hasIcon and "left" or "center")
    local ty = y + lift + (h - f:getHeight()) * 0.5
    love.graphics.printf(label, tx, ty, max(10, tw), align)
  end

  if opts.hotkey and not opts.hideHotkey then
    local hf = theme.font("mono", 9, 500)
    love.graphics.setFont(hf)
    local tag = "[" .. opts.hotkey .. "]"
    local hw = hf:getWidth(tag) + 8
    local hx = x + w - hw - 8
    local hy = y + lift + (h - 16) * 0.5
    love.graphics.setColor(0, 0, 0, 0.30)
    love.graphics.rectangle("fill", hx, hy, hw, 16, 4, 4)
    love.graphics.setColor(textCol[1], textCol[2], textCol[3], 0.85)
    love.graphics.printf(tag, hx, hy + 2, hw, "center")
  end

  if opts.pip then
    theme.drawNotificationPip(x + w - 8, y + lift + 8, 4.5, opts.pipColor or theme.C.astroGold, animClock, opts.pipKind)
  end

  return state
end

-- Catalytic Ignition CTA Button (.btn-ignition-catalyst: 24px pill + arcane flames + 4 corner sparks + 4 embers + diagonal shimmer)
local catStopA = { 1, 1, 1, 1 }
local catStopB = { 0.7, 0.7, 0.7, 1 }
local catStopC = { 1, 1, 1, 1 }
local catGrad = { type = "linear", diag = true, stops3 = { catStopA, catStopB, catStopC } }
local catGlowCol = { 1, 0.8, 0.3 }
local catGlow = { color = catGlowCol, alpha = 0.42 }
local catShadow = { dy = 5, alpha = 0.72 }
local catShimCol = { 1, 1, 1 }
local catShim = { t = 0, period = 3.2, alpha = 0.55, color = catShimCol }
local catPanelOpts = {
  shadow = catShadow,
  glow = catGlow,
  insetHighlight = 0.58,
  gradient = catGrad,
  shimmer = catShim,
}
local catBorderCol = { 1, 1, 1, 1 }
local catTextCol = { 0.016, 0.020, 0.031, 1 }
local EMBER_POS = { 0.20, 0.45, 0.68, 0.86 }
local EMBER_DELAY = { 0.1, 0.8, 1.5, 2.2 }
local SPARK_DELAY = { 0.0, 0.7, 1.4, 2.1 }
local sparkPts = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }

local function drawCornerStarSpark(cx, cy, sz, col, alpha)
  local lg = love.graphics
  lg.setColor(col[1], col[2], col[3], alpha * 0.45)
  lg.circle("fill", cx, cy, sz * 1.4, 10)
  local rIn = sz * 0.28
  sparkPts[1],  sparkPts[2]  = cx, cy - sz
  sparkPts[3],  sparkPts[4]  = cx + rIn, cy - rIn
  sparkPts[5],  sparkPts[6]  = cx + sz, cy
  sparkPts[7],  sparkPts[8]  = cx + rIn, cy + rIn
  sparkPts[9],  sparkPts[10] = cx, cy + sz
  sparkPts[11], sparkPts[12] = cx - rIn, cy + rIn
  sparkPts[13], sparkPts[14] = cx - sz, cy
  sparkPts[15], sparkPts[16] = cx - rIn, cy - rIn
  lg.setColor(1, 1, 1, min(1, alpha * 1.1))
  lg.polygon("fill", sparkPts)
end

function M.drawCatalystButton(id, x, y, w, h, label, accentRgb, onClick, opts)
  opts = opts or {}
  local state = M.registerRect(id, x, y, w, h, onClick, opts)
  local lg = love.graphics
  local t = opts.t or animClock
  local locked = (opts.locked == true)
  local ar = (accentRgb and accentRgb[1]) or 0.945
  local ag = (accentRgb and accentRgb[2]) or 0.769
  local ab = (accentRgb and accentRgb[3]) or 0.059
  if locked then
    ar, ag, ab = 1.0, 0.463, 0.459 -- #ff7675
  end

  local lift = (state.hovered and not opts.disabled and not opts.noLift) and -1.8 or 0
  local by = y + lift
  local pillR = min(24, h * 0.5)
  local flamePulse = 0.5 + 0.5 * sin(t * (TAU / 4.0))

  -- Layer 1: Arcane Flames outer rim (.btn-arcane-flames)
  local flameExp = 2.0 + 1.5 * flamePulse + (state.hovered and 1.2 or 0)
  local flameA = (locked and 0.26 or 0.36) + (state.hovered and 0.14 or 0)
  lg.setColor(ar, ag, ab, flameA * 0.42)
  lg.rectangle("fill", x - flameExp * 1.8, by - flameExp * 1.6, w + flameExp * 3.6, h + flameExp * 3.2, pillR + flameExp * 1.8, pillR + flameExp * 1.8)
  lg.setColor(min(1, ar + 0.25), min(1, ag + 0.25), min(1, ab + 0.25), flameA * 0.65)
  lg.setLineWidth(1.6)
  lg.rectangle("line", x - 1.5, by - 1.5, w + 3, h + 3, pillR + 1.5, pillR + 1.5)
  lg.setLineWidth(1)

  -- Layer 2: 135deg gradient pill + drop shadow + glow + inset highlight + shimmer sweep
  if locked then
    catStopA[1], catStopA[2], catStopA[3], catStopA[4] = 0.36, 0.07, 0.12, 0.96
    catStopB[1], catStopB[2], catStopB[3], catStopB[4] = 0.18, 0.03, 0.07, 0.98
    catStopC[1], catStopC[2], catStopC[3], catStopC[4] = 0.30, 0.06, 0.10, 0.96
    catShimCol[1], catShimCol[2], catShimCol[3] = 1.0, 0.46, 0.46
    catShim.alpha = 0.45
    catPanelOpts.insetHighlight = 0.28
  else
    local boost = state.hovered and 1.12 or 1.0
    catStopA[1], catStopA[2], catStopA[3], catStopA[4] = min(1, ar * boost), min(1, ag * boost), min(1, ab * boost), 0.98
    catStopB[1], catStopB[2], catStopB[3], catStopB[4] = min(1, ar * 0.72 * boost), min(1, ag * 0.72 * boost), min(1, ab * 0.72 * boost), 0.98
    catStopC[1], catStopC[2], catStopC[3], catStopC[4] = min(1, (ar * 0.85 + 0.15) * boost), min(1, (ag * 0.85 + 0.15) * boost), min(1, (ab * 0.85 + 0.15) * boost), 0.98
    catShimCol[1], catShimCol[2], catShimCol[3] = 1, 1, 1
    catShim.alpha = state.hovered and 0.68 or 0.54
    catPanelOpts.insetHighlight = 0.58
  end
  catGlowCol[1], catGlowCol[2], catGlowCol[3] = ar, ag, ab
  catGlow.alpha = state.hovered and 0.55 or (locked and 0.25 or 0.38)
  catShim.t = t
  catShim.phase = opts.shimmerPhase
  catBorderCol[1], catBorderCol[2], catBorderCol[3], catBorderCol[4] = ar, ag, ab, locked and 0.82 or 1.0

  theme.drawRoundedPanel(x, by, w, h, pillR, catStopA, catBorderCol, 1.5, catPanelOpts)

  -- Layer 3: Inner radial catalyst glow
  lg.setColor(min(1, ar + 0.35), min(1, ag + 0.35), min(1, ab + 0.35), (locked and 0.14 or 0.22) + (state.hovered and 0.12 or 0))
  lg.ellipse("fill", x + w * 0.5, by + h * 0.5, w * 0.36, h * 0.38, 24)

  -- Layer 4: 4 Rising Ember Sparks (.btn-ember-drift)
  for i = 1, 4 do
    local ph = ((t + EMBER_DELAY[i]) % 2.6) / 2.6
    local alpha = 0
    if ph < 0.2 then
      alpha = (ph / 0.2) * 0.95
    elseif ph < 0.6 then
      alpha = 0.95 - ((ph - 0.2) / 0.4) * 0.25
    else
      alpha = 0.70 * (1 - (ph - 0.6) / 0.4)
    end
    if locked then alpha = alpha * 0.55 end
    if alpha > 0.03 then
      local ex = x + w * EMBER_POS[i] + sin(ph * TAU) * 3.0
      local ey = by + h - 3 - ph * 32
      local sc = 0.4 + 0.7 * sin(min(1, ph * 2.5) * math.pi * 0.5)
      lg.setColor(ar, ag, ab, alpha * 0.55)
      lg.circle("fill", ex, ey, 4.2 * sc, 10)
      lg.setColor(1, 1, 1, alpha)
      lg.circle("fill", ex, ey, 1.8 * sc, 8)
    end
  end

  -- Layer 5: 4 Corner Sparks (.btn-corner-sparks)
  local cornerCoords = {
    { x + 2, by + 2 },
    { x + w - 2, by + 2 },
    { x + 2, by + h - 2 },
    { x + w - 2, by + h - 2 },
  }
  for i = 1, 4 do
    local sPh = 0.5 + 0.5 * sin((t + SPARK_DELAY[i]) * (TAU / 2.8))
    local sSz = (3.6 + 1.4 * sPh) * (state.hovered and 1.25 or 1.0)
    local sAl = (0.58 + 0.38 * sPh) * (locked and 0.68 or 1.0)
    drawCornerStarSpark(cornerCoords[i][1], cornerCoords[i][2], sSz, { ar, ag, ab }, sAl)
  end

  -- Layer 6: Bold tracked Cinzel text + Keycap badge
  local f = opts.font or theme.font("cinzel", opts.fontSize or 13, 800)
  local txt = tostring(label or ""):upper()
  local tx = x + 18
  local tw = w - 36
  if opts.hotkey then tw = tw - 54 end
  if locked then
    catTextCol[1], catTextCol[2], catTextCol[3], catTextCol[4] = 1.0, 0.85, 0.85, 1.0
  else
    catTextCol[1], catTextCol[2], catTextCol[3], catTextCol[4] = 0.016, 0.020, 0.031, 1.0
  end
  local ty = by + (h - f:getHeight()) * 0.5
  theme.drawTrackedText(txt, tx, ty, max(20, tw), f, catTextCol, opts.hotkey and "left" or "center", 1.2)

  if opts.hotkey and not opts.hideHotkey then
    local hf = theme.font("mono", 9.5, 700)
    lg.setFont(hf)
    local tag = tostring(opts.hotkey):upper()
    local hw = hf:getWidth(tag) + 12
    local hx = x + w - hw - 14
    local hy = by + (h - 18) * 0.5
    if locked then
      lg.setColor(1.0, 0.46, 0.46, 0.22)
      lg.rectangle("fill", hx, hy, hw, 18, 4, 4)
      lg.setColor(1.0, 0.46, 0.46, 0.45)
      lg.rectangle("line", hx, hy, hw, 18, 4, 4)
      lg.setColor(1.0, 0.92, 0.65, 1.0)
    else
      lg.setColor(1, 1, 1, 0.30)
      lg.rectangle("fill", hx, hy, hw, 18, 4, 4)
      lg.setColor(0, 0, 0, 0.16)
      lg.rectangle("line", hx, hy, hw, 18, 4, 4)
      lg.setColor(0.016, 0.020, 0.031, 0.88)
    end
    lg.printf(tag, hx, hy + 2.5, hw, "center")
  end

  lg.setColor(1, 1, 1, 1)
  return state
end

function M.drawSlider(id, x, y, w, h, value, minV, maxV, onChange, accentColor, onRelease)
  local c = accentColor or theme.C.cyan
  local ratio = max(0, min(1, ((value or minV) - minV) / max(1e-6, (maxV - minV))))
  local reg = allocRegion()
  reg.id = id; reg.x = x; reg.y = y; reg.w = w; reg.h = h
  reg.isSlider = true
  reg.minV = minV; reg.maxV = maxV
  reg.onChange = onChange
  reg.onRelease = onRelease
  reg.onClick = nil
  reg.disabled = false
  reg.silent = true
  local cy = y + h * 0.5
  love.graphics.setColor(0.05, 0.07, 0.12, 0.95)
  love.graphics.rectangle("fill", x, cy - 4, w, 8, 4, 4)
  love.graphics.setColor(c[1], c[2], c[3], 0.85)
  love.graphics.rectangle("fill", x, cy - 4, w * ratio, 8, 4, 4)
  love.graphics.setColor(0.25, 0.32, 0.45, 0.8)
  love.graphics.rectangle("line", x, cy - 4, w, 8, 4, 4)

  local kx = x + w * ratio
  love.graphics.setColor(c[1], c[2], c[3], 0.30)
  love.graphics.circle("fill", kx, cy, 11)
  love.graphics.setColor(0.95, 0.97, 1.0, 1)
  love.graphics.circle("fill", kx, cy, 7)
  love.graphics.setColor(c[1], c[2], c[3], 1)
  love.graphics.setLineWidth(2)
  love.graphics.circle("line", kx, cy, 7)
  love.graphics.setLineWidth(1)
end

local function updateSliderAt(reg, px)
  local ratio = max(0, min(1, (px - reg.x) / max(1, reg.w)))
  local val = reg.minV + (reg.maxV - reg.minV) * ratio
  if reg.onChange then reg.onChange(val) end
end

function M.handlePointerPressed(x, y, touchId)
  if touchId ~= nil then
    touchActiveMode = true
    isTouchDown = true
  else
    touchActiveMode = false
    isTouchDown = true
  end
  mouseX, mouseY = x, y
  for i = regionCount, 1, -1 do
    local r = regions[i]
    if not r.disabled and pointInRect(x, y, r) then
      if r.isSlider then
        activeSlider = r
        activeSliderTouchId = touchId
        updateSliderAt(r, x)
        return true
      elseif r.onClick then
        if not r.silent and audioRef and audioRef.play then
          audioRef.play("click", 0.65, { noJitter = true })
        end
        r.onClick()
        return true
      end
    end
  end
  return false
end

function M.handlePointerMoved(x, y, touchId)
  if touchId ~= nil then
    touchActiveMode = true
    if activeSlider and activeSliderTouchId == touchId then
      mouseX, mouseY = x, y
      updateSliderAt(activeSlider, x)
      return true
    end
    return false
  end
  touchActiveMode = false
  mouseX, mouseY = x, y
  if activeSlider and activeSliderTouchId == nil then
    updateSliderAt(activeSlider, x)
    return true
  end
  return false
end

function M.handlePointerReleased(touchId)
  if touchId ~= nil then
    if activeSlider and activeSliderTouchId == touchId then
      local relCb = activeSlider.onRelease
      activeSlider = nil
      activeSliderTouchId = nil
      isTouchDown = false
      mouseX, mouseY = -999, -999
      hoveredId, prevHoveredId = nil, nil
      if relCb then relCb() end
      return true
    end
    isTouchDown = false
    mouseX, mouseY = -999, -999
    hoveredId, prevHoveredId = nil, nil
    return false
  end
  isTouchDown = false
  if activeSlider and activeSliderTouchId == nil then
    local relCb = activeSlider.onRelease
    activeSlider = nil
    if relCb then relCb() end
    return true
  end
  return false
end

return M
