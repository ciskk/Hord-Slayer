-- Shared 1:1 Gothic Match Modals vector widgets, offscreen-cached backdrops,
-- precompiled vg gradients (zero GC), sigils, octagon panels, and cascade helpers.

local lg = love.graphics
local theme = require("src.ui.theme")
local vectorIcons = require("src.ui.vectorIcons")
local widgets = require("src.ui.widgets")
local vg = require("src.render.vg")
local i18n = require("src.core.i18n")

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local floor = math.floor
local abs = math.abs
local pi = math.pi

local M = {}

-- Precompiled radial backdrop gradients (zero per-frame allocations)
local BACKDROP_DEFS = {
  levelup = {
    bg = { 0, 0, 0, 0 },
    farthestCorner = true,
    stops1 = vg.compileStops({
      { 0.0,  { 35 / 255, 24 / 255,  8 / 255, 0.46 } },
      { 0.55, { 14 / 255, 18 / 255, 32 / 255, 0.70 } },
      { 1.0,  {  4 / 255,  5 / 255,  8 / 255, 0.88 } },
    }),
    stops2 = nil,
    c1 = { 0.50, 0.25, 0.65 },
    c2 = { 0.50, 0.50, 0.50 },
    vignette = { 0, 0, 0, 0 },
    stasisVeil = {
      dot = { 255 / 255, 209 / 255, 102 / 255, 0.0375 },
      line = { 241 / 255, 196 / 255, 15 / 255, 0.015 },
      dotStep = 26,
      lineStep = 52,
    },
  },
  chest_miniboss = {
    bg = { 0, 0, 0, 0 },
    farthestCorner = true,
    stops1 = vg.compileStops({
      { 0.0,  { 8 / 255, 28 / 255, 48 / 255, 0.48 } },
      { 0.55, { 6 / 255, 16 / 255, 32 / 255, 0.72 } },
      { 1.0,  { 4 / 255,  6 / 255, 12 / 255, 0.90 } },
    }),
    stops2 = nil,
    c1 = { 0.50, 0.28, 0.65 },
    c2 = { 0.50, 0.50, 0.50 },
    vignette = { 0, 0, 0, 0 },
    stasisVeil = {
      dot = { 0, 245 / 255, 212 / 255, 0.045 },
      line = { 9 / 255, 132 / 255, 227 / 255, 0.015 },
      dotStep = 26,
      lineStep = 52,
    },
  },
  chest_boss = {
    bg = { 0, 0, 0, 0 },
    farthestCorner = true,
    stops1 = vg.compileStops({
      { 0.0,  { 36 / 255, 16 / 255, 10 / 255, 0.48 } },
      { 0.55, { 18 / 255, 10 / 255, 24 / 255, 0.72 } },
      { 1.0,  {  4 / 255,  5 / 255,  8 / 255, 0.90 } },
    }),
    stops2 = nil,
    c1 = { 0.50, 0.28, 0.65 },
    c2 = { 0.50, 0.50, 0.50 },
    vignette = { 0, 0, 0, 0 },
    stasisVeil = {
      dot = { 255 / 255, 209 / 255, 102 / 255, 0.045 },
      line = { 231 / 255, 76 / 255, 60 / 255, 0.015 },
      dotStep = 26,
      lineStep = 52,
    },
  },
  chest_altar = {
    bg = { 0, 0, 0, 0 },
    farthestCorner = true,
    stops1 = vg.compileStops({
      { 0.0,  { 55 / 255, 12 / 255, 16 / 255, 0.62 } },
      { 0.55, { 26 / 255,  6 / 255, 12 / 255, 0.82 } },
      { 1.0,  {  4 / 255,  5 / 255,  8 / 255, 0.94 } },
    }),
    stops2 = nil,
    c1 = { 0.50, 0.28, 0.65 },
    c2 = { 0.50, 0.50, 0.50 },
    vignette = { 0, 0, 0, 0 },
    stasisVeil = {
      dot = { 255 / 255, 56 / 255, 56 / 255, 0.060 },
      line = { 255 / 255, 56 / 255, 56 / 255, 0.0225 },
      dotStep = 26,
      lineStep = 52,
    },
  },
  pause = {
    bg = { 0.028, 0.022, 0.036, 0.74 },
    stops1 = vg.compileStops({
      { 0.0, { 0.75, 0.62, 0.36, 0.10 } },
      { 0.50, { 0.18, 0.14, 0.26, 0.08 } },
      { 1.0, { 0.02, 0.015, 0.03, 0.0 } },
    }),
    stops2 = vg.compileStops({
      { 0.0, { 0.08, 0.14, 0.24, 0.14 } },
      { 0.65, { 0.02, 0.03, 0.06, 0.05 } },
      { 1.0, { 0.0, 0.0, 0.0, 0.0 } },
    }),
    c1 = { 0.50, 0.14, 0.52 },
    c2 = { 0.50, 0.88, 0.62 },
    vignette = { 0.012, 0.008, 0.02, 0.56 },
  },
  gameover = {
    bg = { 0.016, 0.0, 0.008, 0.0 },
    stops1 = vg.compileStops({
      { 0.0,  { 12/255, 3/255, 5/255, 0.40 } },
      { 0.55, {  8/255, 2/255, 4/255, 0.58 } },
      { 1.0,  {  4/255, 0/255, 2/255, 0.78 } },
    }),
    stops2 = vg.compileStops({
      { 0.0, { 0.0, 0.0, 0.0, 0.0 } },
      { 1.0, { 0.0, 0.0, 0.0, 0.0 } },
    }),
    c1 = { 0.50, 0.50, 0.62 },
    c2 = { 0.50, 0.50, 0.50 },
    vignette = { 0.0, 0.0, 0.0, 0.0 },
  },
  victory = {
    bg = { 0.028, 0.022, 0.012, 0.78 },
    stops1 = vg.compileStops({
      { 0.0, { 1.0, 0.84, 0.36, 0.22 } },
      { 0.45, { 0.62, 0.42, 0.12, 0.12 } },
      { 1.0, { 0.04, 0.025, 0.01, 0.0 } },
    }),
    stops2 = vg.compileStops({
      { 0.0, { 0.22, 0.62, 0.56, 0.12 } },
      { 0.65, { 0.05, 0.12, 0.12, 0.05 } },
      { 1.0, { 0.0, 0.0, 0.0, 0.0 } },
    }),
    c1 = { 0.50, 0.20, 0.52 },
    c2 = { 0.50, 0.84, 0.60 },
    vignette = { 0.02, 0.015, 0.006, 0.60 },
  },
}

BACKDROP_DEFS.chest = BACKDROP_DEFS.chest_boss

local VIG_STOPS = vg.compileStops({
  { 0.0, { 0, 0, 0, 0 } },
  { 0.55, { 0, 0, 0, 0.12 } },
  { 1.0, { 0, 0, 0, 0.78 } },
})

local _gradDesc = {
  type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1,
  stopCount = 3, stops = nil, colors = nil, stopsId = 0,
}

local function applyCompiledRadial(x0, y0, r0, x1, y1, r1, comp)
  _gradDesc.type = 2
  _gradDesc.x0 = x0; _gradDesc.y0 = y0; _gradDesc.r0 = max(0, r0 or 0)
  _gradDesc.x1 = x1; _gradDesc.y1 = y1; _gradDesc.r1 = max(0.001, r1 or 0.001)
  _gradDesc.stopCount = comp.stopCount
  _gradDesc.stops = comp.stops
  _gradDesc.colors = comp.colors
  _gradDesc.stopsId = comp.stopsId
  vg.setFillGradient(_gradDesc)
end

local _backdropCache = {}

function M.clearCache()
  for k, entry in pairs(_backdropCache) do
    if entry.canvas then entry.canvas:release() end
    _backdropCache[k] = nil
  end
end

-- Safe offscreen-cached atmospheric modal backdrop (never breaks active stencil)
function M.drawModalBackdrop(viewW, viewH, variant, alphaMul)
  local drawA = (alphaMul == nil) and 1.0 or max(0, min(1, alphaMul))
  if drawA <= 0.004 then return end
  local key = tostring(variant or "pause")
  local def = BACKDROP_DEFS[key] or BACKDROP_DEFS.pause
  local cw = max(1, floor(viewW + 0.5))
  local ch = max(1, floor(viewH + 0.5))
  local entry = _backdropCache[key]
  if not entry or entry.w ~= cw or entry.h ~= ch then
    if entry and entry.canvas then entry.canvas:release() end
    local canvas = lg.newCanvas(cw, ch, { msaa = 0 })
    canvas:setFilter("linear", "linear")
    local prevC = lg.getCanvas()
    local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
    local prevBlend, prevAlphaMode = lg.getBlendMode()
    local pr, pg, pb, pa = lg.getColor()

    lg.push("all")
    lg.setScissor()
    lg.setCanvas({ canvas, stencil = true })
    lg.clear(0, 0, 0, 0)
    lg.origin()
    lg.setBlendMode("alpha", "alphamultiply")

    vg.push()
    vg.setIdentity()

    -- Base dim veil
    if (def.bg[4] or 0) > 0.001 then
      lg.setColor(def.bg[1], def.bg[2], def.bg[3], def.bg[4])
      lg.rectangle("fill", 0, 0, cw, ch)
    end

    -- Primary radial ambient wash
    local cx1 = cw * def.c1[1]
    local cy1 = ch * def.c1[2]
    local r1
    if def.farthestCorner then
      local dx = max(cx1, cw - cx1)
      local dy = max(cy1, ch - cy1)
      r1 = math.sqrt(dx * dx + dy * dy)
    else
      r1 = max(cw, ch) * def.c1[3]
    end
    applyCompiledRadial(cx1, cy1, 0, cx1, cy1, r1, def.stops1)
    vg.fillRect(0, 0, cw, ch)

    -- Secondary lower radial wash
    if def.stops2 then
      local r2 = max(cw, ch) * def.c2[3]
      applyCompiledRadial(cw * def.c2[1], ch * def.c2[2], 0, cw * def.c2[1], ch * def.c2[2], r2, def.stops2)
      vg.fillRect(0, 0, cw, ch)
    end

    -- Soft dark edge vignette
    if (def.vignette[4] or 0) > 0.001 then
      local rv = max(cw, ch) * 0.72
      applyCompiledRadial(cw * 0.5, ch * 0.48, min(cw, ch) * 0.25, cw * 0.5, ch * 0.48, rv, VIG_STOPS)
      vg.setAlpha(def.vignette[4])
      vg.fillRect(0, 0, cw, ch)
      vg.setAlpha(1)
    end
    vg.setFillGradient(nil)

    vg.beginPath()
    vg.pop()

    -- Optional .chest-stasis-veil (26x26 dot grid + 52px horizontal hairlines)
    if def.stasisVeil then
      local sv = def.stasisVeil
      local lineStep = sv.lineStep or 52
      local dotStep = sv.dotStep or 26
      lg.setColor(sv.line[1], sv.line[2], sv.line[3], sv.line[4])
      for ly = 0, ch, lineStep do
        lg.rectangle("fill", 0, ly, cw, 1)
      end
      lg.setColor(sv.dot[1], sv.dot[2], sv.dot[3], sv.dot[4])
      for dy = dotStep * 0.5, ch, dotStep do
        for dx = dotStep * 0.5, cw, dotStep do
          lg.circle("fill", dx, dy, 1.0, 8)
        end
      end
      lg.setColor(1, 1, 1, 1)
    end
    lg.pop()

    -- Safely restore previous canvas WITH stencil = true
    if prevC then
      lg.setCanvas({ prevC, stencil = true })
    else
      lg.setCanvas()
    end
    if prevSx then
      lg.setScissor(prevSx, prevSy, prevSw, prevSh)
    else
      lg.setScissor()
    end
    lg.setBlendMode(prevBlend, prevAlphaMode)
    lg.setColor(pr, pg, pb, pa)

    entry = { canvas = canvas, w = cw, h = ch }
    _backdropCache[key] = entry
  end

  local prevBlend, prevAlphaMode = lg.getBlendMode()
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(drawA, drawA, drawA, drawA)
  lg.draw(entry.canvas, 0, 0)
  lg.setBlendMode(prevBlend, prevAlphaMode)
  lg.setColor(1, 1, 1, 1)
end

-- Easing & Cascade timing helpers
function M.easeOutCubic(t)
  local x = max(0, min(1, t or 0))
  local inv = 1 - x
  return 1 - inv * inv * inv
end

function M.easeOutBack(t)
  local x = max(0, min(1, t or 0))
  local c1 = 1.70158
  local c3 = c1 + 1
  local xm = x - 1
  return 1 + c3 * xm * xm * xm + c1 * xm * xm
end

-- Exact cubic-bezier(0.175, 0.885, 0.32, 1.275) approximation for elastic chest lid
function M.easeElasticLid(t)
  local x = max(0, min(1, t or 0))
  local c1 = 2.05
  local c3 = c1 + 1
  local xm = x - 1
  return 1 + c3 * xm * xm * xm + c1 * xm * xm
end

function M.cascade(t, delay, duration, rise)
  local d = max(0.001, duration or 0.42)
  local raw = ((t or 0) - (delay or 0)) / d
  local p = M.easeOutCubic(raw)
  local dy = (rise or 16) * (1 - p)
  return p, dy
end

-- UTF-8 Portuguese uppercase helper (fixes "2 BêNçãOS" -> "2 BÊNÇÃOS")
local PT_UPPER_MAP = {
  ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["ä"] = "Ä",
  ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ë"] = "Ë",
  ["í"] = "Í", ["ì"] = "Ì", ["î"] = "Î", ["ï"] = "Ï",
  ["ó"] = "Ó", ["ò"] = "Ò", ["ô"] = "Ô", ["õ"] = "Õ", ["ö"] = "Ö",
  ["ú"] = "Ú", ["ù"] = "Ù", ["û"] = "Û", ["ü"] = "Ü",
  ["ç"] = "Ç", ["ñ"] = "Ñ",
}

function M.upperPt(s)
  local str = tostring(s or ""):upper()
  for lo, up in pairs(PT_UPPER_MAP) do
    str = str:gsub(lo, up)
  end
  return str
end

-- Resolve hero display name from characters.json (fixes raw "HEROES.KNIGHT.NAME")
function M.resolveHeroDisplayName(heroKey, playerMod)
  local hk = tostring(heroKey or "KNIGHT")
  if playerMod and playerMod.getCharacters then
    local chars = playerMod.getCharacters()
    if chars and chars[hk] and chars[hk].name and chars[hk].name ~= "" then
      return chars[hk].name
    end
  end
  local fallbacks = {
    KNIGHT = "Sir Roland",
    MAGE = "Ignis",
    ROGUE = "Kael",
    BARBARIAN = "Kragdor",
    ALCHEMIST = "Valéria",
  }
  return fallbacks[hk] or hk
end

-- Crisp vector speaker icon (ui_icons.json has no "volume")
function M.drawSpeakerIcon(cx, cy, size, col, alpha)
  local a = alpha or 1
  local s = (size or 14) / 14
  lg.setColor(col[1], col[2], col[3], a)
  lg.polygon("fill",
    cx - 5.5 * s, cy - 2.3 * s,
    cx - 2.8 * s, cy - 2.3 * s,
    cx + 0.5 * s, cy - 5.0 * s,
    cx + 0.5 * s, cy + 5.0 * s,
    cx - 2.8 * s, cy + 2.3 * s,
    cx - 5.5 * s, cy + 2.3 * s
  )
  lg.setLineWidth(max(1.0, 1.2 * s))
  lg.arc("line", "open", cx + 0.8 * s, cy, 3.0 * s, -0.75, 0.75)
  lg.arc("line", "open", cx + 0.8 * s, cy, 5.2 * s, -0.68, 0.68)
end

-- Crisp vector globe icon (ui_icons.json has no "globe")
function M.drawGlobeIcon(cx, cy, size, col, alpha)
  local a = alpha or 1
  local r = (size or 14) * 0.46
  lg.setColor(col[1], col[2], col[3], a)
  lg.setLineWidth(1.2)
  lg.circle("line", cx, cy, r)
  lg.ellipse("line", cx, cy, r * 0.48, r)
  lg.line(cx - r * 0.96, cy, cx + r * 0.96, cy)
  lg.line(cx - r * 0.78, cy - r * 0.48, cx + r * 0.78, cy - r * 0.48)
  lg.line(cx - r * 0.78, cy + r * 0.48, cx + r * 0.78, cy + r * 0.48)
end

-- Weapon display name resolver supporting evolved weapons (e.g., Martelo dos Titãs, Santuário Celestial)
function M.resolveWeaponDisplayName(w, fallback)
  if not w then return fallback or "" end
  if w.evolved and w.evolvedNameKey then
    local tr = i18n.t(w.evolvedNameKey)
    if tr and tr ~= w.evolvedNameKey then return tr end
  end
  if w.evolved and w.evolvedName and w.evolvedName ~= "" then
    return w.evolvedName
  end
  if w.nameKey then
    local tr = i18n.t(w.nameKey)
    if tr and tr ~= w.nameKey then return tr end
  end
  if w.id then
    if w.evolved then
      local evoKey = "weapon." .. tostring(w.id) .. ".evolved"
      local evoTr = i18n.t(evoKey)
      if evoTr and evoTr ~= evoKey then return evoTr end
    end
    local wKey = "weapon." .. tostring(w.id) .. ".name"
    local wTr = i18n.t(wKey)
    if wTr and wTr ~= wKey then return wTr end
  end
  return w.name or fallback or tostring(w.id or "")
end

-- 4-corner chamfered octagonal panel (used in Level-Up cards, Chest cards, Victory/Game Over frames)
function M.drawOctagonPanel(x, y, w, h, cut, fillCol, borderCol, lineW, sheenAlpha)
  cut = max(4, min(cut or 12, min(w, h) * 0.25))
  local pts = {
    x + cut, y,
    x + w - cut, y,
    x + w, y + cut,
    x + w, y + h - cut,
    x + w - cut, y + h,
    x + cut, y + h,
    x, y + h - cut,
    x, y + cut,
  }
  if fillCol then
    lg.setColor(fillCol[1], fillCol[2], fillCol[3], fillCol[4] or 1)
    lg.polygon("fill", pts)
  end
  if sheenAlpha and sheenAlpha > 0 then
    lg.setColor(1, 1, 1, sheenAlpha)
    lg.polygon("fill",
      x + cut, y,
      x + w - cut, y,
      x + w, y + cut,
      x + w, y + h * 0.34,
      x, y + h * 0.44,
      x, y + cut
    )
  end
  if borderCol and (lineW or 1) > 0 then
    lg.setColor(borderCol[1], borderCol[2], borderCol[3], borderCol[4] or 1)
    lg.setLineWidth(lineW or 1.4)
    lg.polygon("line", pts)
  end
  return pts
end

-- Draws text replacing Unicode arrow "→" with a crisp vector triangle arrow (no missing TTF glyph)
function M.drawEffectTextWithArrow(font, text, x, y, maxW, align, baseCol, newCol, alpha)
  local a = alpha or 1
  local s = tostring(text or "")
  local sepS, sepE = s:find("→", 1, true)
  if not sepS then
    sepS, sepE = s:find("->", 1, true)
  end
  lg.setFont(font)
  if not sepS then
    lg.setColor(baseCol[1], baseCol[2], baseCol[3], (baseCol[4] or 1) * a)
    lg.printf(s, x, y, maxW, align or "left")
    return font:getHeight()
  end
  local left = s:sub(1, sepS - 1):gsub("%s+$", "")
  local right = s:sub(sepE + 1):gsub("^%s+", "")
  local lw = font:getWidth(left)
  local rw = font:getWidth(right)
  local gap = 3.5
  local arrowW = 7.5
  local totalW = lw + gap + arrowW + gap + rw
  local fh = font:getHeight()
  if totalW > maxW then
    -- Fallback to wrapped plain ASCII arrow if line is very narrow
    lg.setColor(baseCol[1], baseCol[2], baseCol[3], (baseCol[4] or 1) * a)
    lg.printf(left .. " > " .. right, x, y, maxW, align or "left")
    local _, lines = font:getWrap(left .. " > " .. right, maxW)
    return max(1, #lines) * fh
  end
  local sx = x
  if align == "center" then
    sx = x + (maxW - totalW) * 0.5
  elseif align == "right" then
    sx = x + (maxW - totalW)
  end
  lg.setColor(baseCol[1], baseCol[2], baseCol[3], (baseCol[4] or 1) * a)
  lg.print(left, sx, y)
  local ax = sx + lw + gap
  local ay = y + fh * 0.52
  lg.setColor(newCol[1], newCol[2], newCol[3], (newCol[4] or 1) * a)
  lg.setLineWidth(1.35)
  lg.line(ax, ay, ax + arrowW - 1.5, ay)
  lg.polygon("fill", ax + arrowW, ay, ax + arrowW - 3.6, ay - 2.6, ax + arrowW - 3.6, ay + 2.6)
  lg.print(right, ax + arrowW + gap, y)
  return fh
end

-- Crisp 4-point star
function M.drawStar4(cx, cy, r, col, alpha)
  local a = alpha or (col and col[4]) or 1
  local w = r * 0.28
  lg.setColor(col[1], col[2], col[3], a)
  lg.polygon("fill", cx, cy - r, cx + w, cy, cx, cy + r, cx - w, cy)
  lg.polygon("fill", cx - r, cy, cx, cy - w, cx + r, cy, cx, cy + w)
end

-- Vector 5-point star (solid or hollow) for Victory rating row
function M.drawStar5(cx, cy, r, filled, col, alpha)
  local a = alpha or 1
  local pts = {}
  local inner = r * 0.44
  for i = 0, 9 do
    local ang = -pi * 0.5 + i * pi / 5
    local rad = (i % 2 == 0) and r or inner
    pts[#pts + 1] = cx + cos(ang) * rad
    pts[#pts + 1] = cy + sin(ang) * rad
  end
  if filled then
    lg.setColor(col[1], col[2], col[3], a)
    local tris = love.math.triangulate(pts)
    for i = 1, #tris do
      lg.polygon("fill", tris[i])
    end
    lg.setColor(1, 0.96, 0.80, a * 0.65)
    lg.setLineWidth(1.0)
    lg.polygon("line", pts)
  else
    lg.setColor(col[1], col[2], col[3], a * 0.35)
    lg.setLineWidth(1.2)
    lg.polygon("line", pts)
  end
end

local LEVELUP_MIST_STOPS = vg.compileStops({
  { 0.0,  "rgba(255, 209, 102, 0.34)" },
  { 0.45, "rgba(241, 196, 15, 0.22)" },
  { 0.78, "rgba(241, 196, 15, 0)" },
  { 1.0,  "rgba(241, 196, 15, 0)" },
})

local LEVELUP_CORE_STOPS = vg.compileStops({
  { 0.0,  "rgba(255, 255, 255, 1.0)" },
  { 0.35, "rgba(255, 209, 102, 0.95)" },
  { 0.72, "rgba(211, 84, 0, 0.38)" },
  { 1.0,  "rgba(211, 84, 0, 0)" },
})

local LEVELUP_RUNE_STOPS = vg.compileStops({
  { 0.0, "#ffd166" },
  { 0.5, "#67e8cb" },
  { 1.0, "#f1c40f" },
})

-- 1) Level-Up 8-Layer Golden Ascension Sigil (1:1 HTML5 index.html:1170-1207 + upgrades.css:144-199)
function M.drawLevelUpSigil(cx, cy, r, clock, alpha)
  local a = alpha or 1
  if a <= 0.004 then return end
  local t = clock or 0
  local s = r / 50
  local breathe = 0.5 - 0.5 * cos(t * (pi / 3.0))
  local rotOuter = t * (pi * 2 / 28.0)
  local rotInner = -t * (pi * 2 / 20.0)
  local lev = 0.5 - 0.5 * cos(t * (pi / 3.4))
  local sy = cy - 4.0 * lev * (r / 38.4)
  local tilt = (1.5 * pi / 180) * lev

  vg.push()
  vg.setIdentity()

  -- Layer 1: .levelup-sigil-mist radial glow
  local mistR = (r + 14) * (0.92 + 0.24 * breathe)
  vg.setAlpha((0.45 + 0.45 * breathe) * a)
  applyCompiledRadial(cx, cy, 0, cx, cy, mistR, LEVELUP_MIST_STOPS)
  vg.fillCircle(cx, cy, mistR, 36)
  vg.setFillGradient(nil)

  -- Layer 2: .levelup-sigil-halo-outer (dashed gold ring + soft aura)
  vg.setAlpha(0.14 * a)
  vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, 1)
  vg.setLineWidth(max(3.5, 5.5 * s))
  vg.strokeCircle(cx, cy, r + 9, 48)
  vg.setAlpha(0.08 * a)
  vg.setStrokeColor(0, 245 / 255, 212 / 255, 1)
  vg.setLineWidth(max(1.8, 2.4 * s))
  vg.strokeCircle(cx, cy, r + 6, 48)
  vg.setAlpha(0.42 * a)
  vg.setStrokeColor(255 / 255, 209 / 255, 102 / 255, 1)
  vg.setLineWidth(1.4)
  vg.dashedCircle(cx, cy, r + 9, 5.0, 4.2, rotOuter)

  -- Layer 3: .levelup-sigil-halo-inner (dotted cyan ring)
  vg.setAlpha(0.42 * a)
  vg.setStrokeColor(0, 245 / 255, 212 / 255, 1)
  vg.setLineWidth(1.0)
  vg.dashedCircle(cx, cy, r + 4, 1.5, 3.4, rotInner)

  -- Floating SVG group
  vg.translate(cx, sy)
  vg.rotate(tilt)

  -- Shared linear rune gradient across (-r, -r) -> (+r, +r)
  local runeGrad = vg.linearGradientCompiled(-r, -r, r, r, LEVELUP_RUNE_STOPS)

  -- Layer 4: Outer dashed SVG rune ring (r * 0.88)
  vg.setAlpha(0.68 * a)
  vg.setStrokeGradient(runeGrad)
  vg.setLineWidth(max(1.0, 1.35 * s))
  vg.dashedCircle(0, 0, r * 0.88, max(2.2, 6 * s), max(1.4, 3 * s), 0)
  vg.setStrokeGradient(nil)

  -- Layer 5: Inner thin solid gold circle (r * 0.74)
  vg.setAlpha(0.50 * a)
  vg.setStrokeColor(255 / 255, 209 / 255, 102 / 255, 1)
  vg.setLineWidth(max(0.8, 0.9 * s))
  vg.strokeCircle(0, 0, r * 0.74, 48)

  -- Layer 6: 4 cardinal ticks (N, S, E, W)
  vg.setAlpha(0.95 * a)
  vg.setStrokeColor(255 / 255, 209 / 255, 102 / 255, 1)
  vg.setLineWidth(max(1.4, 2.0 * s))
  vg.setLineCap("round")
  local t0, t1 = r * 0.78, r * 0.94
  vg.beginPath(); vg.moveTo(0, -t0); vg.lineTo(0, -t1); vg.stroke()
  vg.beginPath(); vg.moveTo(0, t0); vg.lineTo(0, t1); vg.stroke()
  vg.beginPath(); vg.moveTo(-t0, 0); vg.lineTo(-t1, 0); vg.stroke()
  vg.beginPath(); vg.moveTo(t0, 0); vg.lineTo(t1, 0); vg.stroke()

  -- Layer 7: Double nested TALL diamonds
  vg.setAlpha(0.80 * a)
  vg.setStrokeGradient(runeGrad)
  vg.setLineWidth(max(1.1, 1.5 * s))
  vg.setLineJoin("miter")
  vg.beginPath()
  vg.moveTo(0, -0.72 * r)
  vg.lineTo(0.64 * r, 0)
  vg.lineTo(0, 0.72 * r)
  vg.lineTo(-0.64 * r, 0)
  vg.closePath()
  vg.stroke()
  vg.setStrokeGradient(nil)

  vg.setAlpha(0.55 * a)
  vg.setStrokeColor(255 / 255, 209 / 255, 102 / 255, 1)
  vg.setLineWidth(max(0.8, 1.0 * s))
  vg.beginPath()
  vg.moveTo(0, -0.52 * r)
  vg.lineTo(0.44 * r, 0)
  vg.lineTo(0, 0.52 * r)
  vg.lineTo(-0.44 * r, 0)
  vg.closePath()
  vg.stroke()

  -- Layer 8: Radiant core + pure white center diamond
  local coreR = r * 0.24
  vg.setAlpha(a)
  applyCompiledRadial(0, 0, 0, 0, 0, coreR, LEVELUP_CORE_STOPS)
  vg.fillCircle(0, 0, coreR, 28)
  vg.setFillGradient(nil)

  vg.setFillColor(1, 1, 1, 1)
  vg.beginPath()
  vg.moveTo(0, -0.12 * r)
  vg.lineTo(0.12 * r, 0)
  vg.lineTo(0, 0.12 * r)
  vg.lineTo(-0.12 * r, 0)
  vg.closePath()
  vg.fill()

  vg.setStrokeGradient(nil)
  vg.setFillGradient(nil)
  vg.setAlpha(1)
  vg.pop()
  lg.setColor(1, 1, 1, 1)
  lg.setLineWidth(1)
end

-- 2) Pause Stasis Sigil 1:1 (cyan arcane double concentric ring + rotated diamond + star core)
function M.drawPauseSigil(cx, cy, size, clock, alpha)
  local a = alpha or 1
  local r = size * 0.5
  local rot = (clock or 0) * 0.22
  local pulse = 0.86 + 0.14 * sin((clock or 0) * 2.4)

  -- Soft cyan aura
  lg.setColor(0.0, 0.92, 0.84, 0.10 * pulse * a)
  lg.circle("fill", cx, cy, r * 1.25)
  lg.setColor(0.03, 0.08, 0.11, 0.78 * a)
  lg.circle("fill", cx, cy, r * 0.94)

  -- Outer faint segmented dashed ring
  lg.setColor(0.0, 0.96, 0.83, 0.36 * a)
  lg.setLineWidth(1.1)
  local segs = 18
  for i = 0, segs - 1 do
    local a0 = rot + (i / segs) * pi * 2
    local a1 = a0 + (pi * 2 / segs) * 0.52
    lg.arc("line", "open", cx, cy, r * 1.02, a0, a1)
  end

  -- Inner solid cyan ring
  lg.setColor(0.0, 0.96, 0.83, 0.62 * a)
  lg.setLineWidth(1.2)
  lg.circle("line", cx, cy, r * 0.84)

  -- 4 cardinal ticks
  for i = 0, 3 do
    local ang = i * pi * 0.5
    lg.setColor(1.0, 0.82, 0.40, 0.72 * a)
    lg.setLineWidth(1.1)
    lg.line(
      cx + cos(ang) * r * 0.70, cy + sin(ang) * r * 0.70,
      cx + cos(ang) * r * 0.96, cy + sin(ang) * r * 0.96
    )
  end

  -- Nested rotated gold/cyan diamond frame
  local dr1 = r * 0.60
  lg.setColor(1.0, 0.84, 0.42, 0.65 * a)
  lg.setLineWidth(1.1)
  lg.polygon("line", cx, cy - dr1, cx + dr1, cy, cx, cy + dr1, cx - dr1, cy)
  local dr2 = r * 0.44
  lg.setColor(0.0, 0.96, 0.83, 0.32 * a)
  lg.polygon("fill", cx, cy - dr2, cx + dr2, cy, cx, cy + dr2, cx - dr2, cy)
  lg.setColor(0.0, 0.96, 0.83, 0.85 * a)
  lg.polygon("line", cx, cy - dr2, cx + dr2, cy, cx, cy + dr2, cx - dr2, cy)

  -- Glowing central cyan star core
  lg.setColor(0.60, 1.0, 0.96, 0.98 * a)
  lg.circle("fill", cx, cy, max(2.2, r * 0.14) * pulse)
  M.drawStar4(cx, cy, r * 0.28 * pulse, { 0.75, 1.0, 0.98 }, 0.92 * a)
end

-- Lazy-loaded exact baked HTML5 death skull SVG + precompiled radial gradients
local deathSkullImg = nil
local deathSkullChecked = false
local function getDeathSkullImage()
  if not deathSkullChecked then
    deathSkullChecked = true
    if love.filesystem.getInfo("assets/images/death_skull.png") then
      deathSkullImg = lg.newImage("assets/images/death_skull.png")
      deathSkullImg:setFilter("linear", "linear")
    end
  end
  return deathSkullImg
end

local DEATH_PHANTOM_MIST_STOPS = vg.compileStops({
  { 0.0,  "rgba(231, 76, 60, 0.22)" },
  { 0.45, "rgba(139, 0, 0, 0.15)" },
  { 0.72, "rgba(0, 0, 0, 0)" },
  { 1.0,  "rgba(0, 0, 0, 0)" },
})

local DEATH_SIGIL_MIST_STOPS = vg.compileStops({
  { 0.0,  "rgba(255, 71, 87, 0.38)" },
  { 0.40, "rgba(192, 57, 43, 0.30)" },
  { 0.75, "rgba(12, 3, 5, 0)" },
  { 1.0,  "rgba(12, 3, 5, 0)" },
})

local DEATH_HALO_INNER_STOPS = vg.compileStops({
  { 0.0,  "rgba(255, 71, 87, 0.18)" },
  { 0.70, "rgba(231, 76, 60, 0.10)" },
  { 1.0,  "rgba(255, 71, 87, 0.22)" },
})

local DEATH_EYE_GLOW_STOPS = vg.compileStops({
  { 0.0,  "rgba(255, 209, 102, 0.95)" },
  { 0.35, "rgba(255, 71, 87, 0.65)" },
  { 1.0,  "rgba(255, 71, 87, 0)" },
})

-- .death-phantom-backdrop (560px colossal spectral mist & rotating faint ring behind verdict)
function M.drawDeathPhantomBackdrop(viewW, viewH, clock, alpha)
  local a = alpha or 1
  if a <= 0.004 then return end
  local t = clock or 0
  local d = min(viewW * 0.88, 560)
  local cx = viewW * 0.5
  local cy = viewH * 0.04 + d * 0.5
  local breathe = 0.5 - 0.5 * cos(t * (pi / 4.5))
  local mistScale = 0.92 + 0.26 * breathe
  local mistAlpha = (0.50 + 0.42 * breathe) * a

  vg.push()
  vg.setIdentity()
  vg.setAlpha(mistAlpha)
  applyCompiledRadial(cx, cy, 0, cx, cy, d * 0.55 * mistScale, DEATH_PHANTOM_MIST_STOPS)
  vg.fillCircle(cx, cy, d * 0.55 * mistScale, 40)
  vg.setFillGradient(nil)
  vg.pop()

  -- Subtle outer 1px phantom halo ring
  lg.setColor(1.0, 71/255, 87/255, 0.12 * a)
  lg.setLineWidth(1.0)
  lg.circle("line", cx, cy, d * 0.45, 64)
end

-- 3) Monumental Game Over Death Sigil (1:1 HTML5 .death-sigil-wrap + death_skull.png + .death-eye-gleam)
function M.drawDeathSigil(cx, cy, size, clock, alpha)
  local a = alpha or 1
  if a <= 0.004 then return end
  local t = clock or 0
  local sc = (size or 172) / 172
  local r = size * 0.5

  -- phantomLevitate: 3.8s ease-in-out (0 -> -9px, 0deg -> 1.2deg)
  local lev = 0.5 - 0.5 * cos(t * (pi * 2 / 3.8))
  local bob = -9.0 * sc * lev
  local tilt = (1.2 * pi / 180) * lev
  local sy = cy + bob

  -- mistBreathe: 3s alternate
  local mb = 0.5 - 0.5 * cos(t * (pi / 3.0))
  local mistR = (r + 24 * sc) * (0.92 + 0.26 * mb)
  local mistA = (0.50 + 0.42 * mb) * a

  -- Layer 1: .death-sigil-mist
  vg.push()
  vg.setIdentity()
  vg.setAlpha(mistA)
  applyCompiledRadial(cx, sy, 0, cx, sy, mistR, DEATH_SIGIL_MIST_STOPS)
  vg.fillCircle(cx, sy, mistR, 36)
  vg.setFillGradient(nil)
  vg.pop()

  -- Layer 2: .death-sigil-rune-ring (dashed gold, reverse-rotating 38s)
  local runeR = r + 18 * sc
  local runeRot = -t * (pi * 2 / 38.0)
  lg.setColor(241/255, 196/255, 15/255, 0.38 * a)
  lg.setLineWidth(1.0)
  local segs = 40
  for i = 0, segs - 1 do
    local a0 = runeRot + (i / segs) * pi * 2
    local a1 = a0 + (pi * 2 / segs) * 0.46
    lg.arc("line", "open", cx, sy, runeR, a0, a1)
  end

  -- Layer 3: .death-sigil-halo (solid crimson ring + translucent disc + outer glow)
  local haloR = r + 10 * sc
  vg.push()
  vg.setIdentity()
  vg.setAlpha(a)
  applyCompiledRadial(cx, sy, 0, cx, sy, haloR, DEATH_HALO_INNER_STOPS)
  vg.fillCircle(cx, sy, haloR, 40)
  vg.setFillGradient(nil)
  vg.pop()
  lg.setColor(231/255, 76/255, 60/255, 0.22 * a)
  lg.setLineWidth(4.5 * sc)
  lg.circle("line", cx, sy, haloR, 48)
  lg.setColor(1.0, 71/255, 87/255, 0.45 * a)
  lg.setLineWidth(1.5)
  lg.circle("line", cx, sy, haloR, 48)

  -- Layer 4: Exact baked HTML5 SVG skull (.death-sigil-icon) with spectralGaze pulse (3.2s alternate)
  local gaze = 0.5 - 0.5 * cos(t * (pi / 3.2))
  local skullImg = getDeathSkullImage()
  if skullImg then
    local drawScale = (size / 364) -- inner SVG occupies 364x364 inside 512x512 canvas
    -- Subtle pulsing crimson backlight behind skull
    vg.push()
    vg.setIdentity()
    vg.setAlpha((0.18 + 0.16 * gaze) * a)
    applyCompiledRadial(cx, sy, 0, cx, sy, r * 0.92, DEATH_SIGIL_MIST_STOPS)
    vg.fillCircle(cx, sy, r * 0.92, 30)
    vg.setFillGradient(nil)
    vg.pop()

    lg.setColor(1, 1, 1, a)
    lg.draw(skullImg, cx, sy, tilt, drawScale, drawScale, 256, 256)
  else
    vectorIcons.drawNavIcon("death_skull", cx, sy, size * 0.86, nil, a)
  end

  -- Layer 5: .death-eye-gleam (left & right orbital eye gleams rotating with skull)
  local eyePulse = 0.5 - 0.5 * cos(t * (pi / 2.4))
  local eyeA = (0.55 + 0.45 * eyePulse) * a
  local eyeScale = 0.85 + 0.35 * eyePulse
  local offX = size * 0.095
  local offY = -size * 0.005
  local cosR, sinR = cos(tilt), sin(tilt)
  local coreR = ((size < 130) and 2.5 or 3.3) * eyeScale
  local glowR = coreR * 3.1

  for _, side in ipairs({ -1, 1 }) do
    local lx, ly = side * offX, offY
    local ex = cx + lx * cosR - ly * sinR
    local ey = sy + lx * sinR + ly * cosR
    vg.push()
    vg.setIdentity()
    vg.setAlpha(eyeA)
    applyCompiledRadial(ex, ey, 0, ex, ey, glowR, DEATH_EYE_GLOW_STOPS)
    vg.fillCircle(ex, ey, glowR, 18)
    vg.setFillGradient(nil)
    vg.pop()
    lg.setColor(1.0, 209/255, 102/255, eyeA)
    lg.circle("fill", ex, ey, coreR, 14)
  end
  lg.setColor(1, 1, 1, 1)
end

-- 4) Victory 24-ray rotating sunburst (soft) + Winged Crown
function M.drawVictorySigil(cx, cy, size, isMobile, clock, alpha)
  local a = alpha or 1
  local t = clock or 0
  local r = size * 0.5
  local rayOuter = isMobile and (r * 3.0) or (r * 4.2)

  -- Soft 24-ray rotating golden sunburst behind crown (matches HTML5 subtle shimmer)
  local rays = 24
  local rot = t * 0.12
  for i = 0, rays - 1 do
    local ang0 = rot + (i / rays) * pi * 2
    local ang1 = ang0 + (pi / rays) * 0.70
    local rayAlpha = ((i % 2 == 0) and 0.045 or 0.022) * a
    local len = (i % 2 == 0) and rayOuter or (rayOuter * 0.76)
    lg.setColor(1.0, 0.84, 0.38, rayAlpha)
    lg.polygon("fill",
      cx, cy,
      cx + cos(ang0) * len, cy + sin(ang0) * len,
      cx + cos(ang1) * len, cy + sin(ang1) * len
    )
  end

  -- Soft inner golden aura
  local pulse = 0.88 + 0.12 * sin(t * 2.4)
  lg.setColor(1.0, 0.82, 0.34, 0.11 * pulse * a)
  lg.circle("fill", cx, cy, r * 1.55)
  lg.setColor(1.0, 0.90, 0.54, 0.14 * pulse * a)
  lg.circle("fill", cx, cy, r * 1.02)

  -- Extra flared ±12° ceremonial wings on Desktop
  if not isMobile then
    local wingSpan = size * 1.48
    local wingH = size * 0.32
    for _, side in ipairs({ -1, 1 }) do
      lg.push()
      lg.translate(cx, cy + size * 0.04)
      lg.rotate(side * 0.21)
      local x0 = side * (r * 0.80)
      local x1 = side * wingSpan
      lg.setColor(1.0, 0.82, 0.36, 0.07 * a)
      lg.polygon("fill", x0, -wingH * 0.52, x1, -wingH * 0.26, x1 * 0.90, wingH * 0.45, x0, wingH * 0.42)
      lg.setColor(1.0, 0.86, 0.44, 0.42 * a)
      lg.setLineWidth(1.1)
      lg.line(x0, -wingH * 0.52, x1, -wingH * 0.26)
      lg.setColor(1.0, 0.82, 0.36, 0.22 * a)
      lg.line(x0, 0, x1 * 0.94, wingH * 0.08)
      lg.line(x0, wingH * 0.42, x1 * 0.86, wingH * 0.42)
      lg.pop()
    end
  end

  -- Winged crown icon
  local iconSz = size * 1.28
  vectorIcons.drawNavIcon("winged_crown", cx, cy, iconSz, { 1.0, 0.84, 0.38, 1 }, a)
end

-- Sleek curved golden laurel bracket arcs flanking Victory grade badge
function M.drawLaurelArcs(cx, cy, r, col, alpha)
  local a = alpha or 1
  lg.setColor(col[1], col[2], col[3], 0.72 * a)
  lg.setLineWidth(1.6)
  -- Left and right sweeping curved bracket arcs
  lg.arc("line", "open", cx, cy - r * 0.16, r * 1.08, pi * 0.58, pi * 1.06)
  lg.arc("line", "open", cx, cy - r * 0.16, r * 1.08, -pi * 0.06, pi * 0.42)
  lg.setColor(col[1], col[2], col[3], 0.36 * a)
  lg.setLineWidth(1.0)
  lg.arc("line", "open", cx, cy - r * 0.16, r * 0.96, pi * 0.62, pi * 1.02)
  lg.arc("line", "open", cx, cy - r * 0.16, r * 0.96, -pi * 0.02, pi * 0.38)
end

-- Shared gothic pill badge
function M.drawPill(x, y, text, font, bgCol, borderCol, textCol, padX, padY, alpha)
  local a = alpha or 1
  padX = padX or 10
  padY = padY or 4
  lg.setFont(font)
  local tw = font:getWidth(text)
  local th = font:getHeight()
  local w = tw + padX * 2
  local h = th + padY * 2
  local r = h * 0.5
  lg.setColor(bgCol[1], bgCol[2], bgCol[3], (bgCol[4] or 0.9) * a)
  lg.rectangle("fill", x, y, w, h, r, r)
  if borderCol then
    lg.setColor(borderCol[1], borderCol[2], borderCol[3], (borderCol[4] or 0.7) * a)
    lg.setLineWidth(1.0)
    lg.rectangle("line", x, y, w, h, r, r)
  end
  lg.setColor(textCol[1], textCol[2], textCol[3], (textCol[4] or 1) * a)
  lg.print(text, x + padX, y + padY)
  return w, h
end

-- Shared Gothic Keycap badge ([R], [ESC], [WASD], etc.)
function M.drawKeycap(x, y, label, font, alpha)
  local a = alpha or 1
  lg.setFont(font)
  local padX = 7
  local padY = 3
  local w = max(22, font:getWidth(label) + padX * 2)
  local h = font:getHeight() + padY * 2
  lg.setColor(0.08, 0.08, 0.12, 0.95 * a)
  lg.rectangle("fill", x, y, w, h, 4, 4)
  lg.setColor(0.76, 0.64, 0.42, 0.55 * a)
  lg.setLineWidth(1.0)
  lg.rectangle("line", x, y, w, h, 4, 4)
  lg.setColor(0.95, 0.90, 0.78, 0.95 * a)
  lg.print(label, x + (w - font:getWidth(label)) * 0.5, y + padY)
  return w, h
end

return M
