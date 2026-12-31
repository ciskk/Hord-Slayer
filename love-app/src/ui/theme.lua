-- Gothic Neo-Arcane Theme, Pre-cached Static Fonts, Tracking/Shadows & GPU Primitives
local utf8 = require("utf8")
local vg = require("src.render.vg")
local vectorIcons = require("src.ui.vectorIcons")

local M = {}

local cos = math.cos
local sin = math.sin
local max = math.max
local min = math.min
local floor = math.floor
local TAU = math.pi * 2

M.C = {
  void          = { 0.039, 0.047, 0.063, 1 }, -- #0a0c10
  sceneBg       = { 0.016, 0.020, 0.031, 1 }, -- #040508
  panel         = { 0.055, 0.075, 0.125, 0.92 }, -- #0e1320
  panelDark     = { 0.028, 0.038, 0.072, 0.96 },
  card          = { 0.094, 0.114, 0.180, 0.94 }, -- #181d2e
  cardHover     = { 0.118, 0.141, 0.231, 0.98 }, -- #1e243b
  borderSubtle  = { 0.137, 0.161, 0.239, 1 }, -- #23293d
  borderStrong  = { 0.200, 0.239, 0.349, 1 }, -- #333d59
  gold          = { 0.945, 0.769, 0.059, 1 }, -- #f1c40f
  astroGold     = { 1.000, 0.820, 0.400, 1 }, -- #ffd166
  bronze        = { 0.831, 0.604, 0.114, 1 }, -- #d49a1d
  cyan          = { 0.000, 0.961, 0.831, 1 }, -- #00f5d4
  spectralCyan  = { 0.000, 0.808, 0.788, 1 }, -- #00cec9
  blue          = { 0.035, 0.518, 0.890, 1 }, -- #0984e3
  crimson       = { 0.906, 0.298, 0.235, 1 }, -- #e74c3c
  crimsonBright = { 1.000, 0.278, 0.341, 1 }, -- #ff4757
  crimsonDark   = { 0.545, 0.000, 0.000, 1 }, -- #8b0000
  purple        = { 0.608, 0.349, 0.714, 1 }, -- #9b59b6
  amethyst      = { 0.659, 0.333, 0.969, 1 }, -- #a855f7
  amethystLight = { 0.753, 0.518, 0.988, 1 }, -- #c084fc
  green         = { 0.180, 0.800, 0.443, 1 }, -- #2ecc71
  amber         = { 1.000, 0.647, 0.008, 1 }, -- #ffa502
  textPrimary   = { 0.945, 0.961, 0.976, 1 }, -- #f1f5f9
  textSecondary = { 0.796, 0.835, 0.882, 1 }, -- #cbd5e1
  textMuted     = { 0.580, 0.639, 0.722, 1 }, -- #94a3b8
  textDim       = { 0.392, 0.455, 0.545, 1 }, -- #64748b
}

M.HERO_COLORS = {
  KNIGHT    = "#f1c40f",
  MAGE      = "#ff7675",
  ROGUE     = "#c084fc",
  BARBARIAN = "#e74c3c",
  ALCHEMIST = "#9b59b6",
}

M.BOSS_COLORS = {
  [1] = "#d63031",
  [2] = "#e67e22",
  [3] = "#00cec9",
  [4] = "#e056fd",
  [5] = "#d4a656",
}

local hexCache = {}
function M.hexToRgb(hex, alpha)
  if type(hex) ~= "string" then
    return 1, 1, 1, alpha or 1
  end
  local c = hexCache[hex]
  if not c then
    local clean = hex:gsub("^#", "")
    local r = tonumber(clean:sub(1, 2), 16) or 255
    local g = tonumber(clean:sub(3, 4), 16) or 255
    local b = tonumber(clean:sub(5, 6), 16) or 255
    c = { r / 255, g / 255, b / 255 }
    hexCache[hex] = c
  end
  return c[1], c[2], c[3], alpha or 1
end

local UTF8_UPPER_MAP = {
  ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["ä"] = "Ä",
  ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ë"] = "Ë",
  ["í"] = "Í", ["ì"] = "Ì", ["î"] = "Î", ["ï"] = "Ï",
  ["ó"] = "Ó", ["ò"] = "Ò", ["ô"] = "Ô", ["õ"] = "Õ", ["ö"] = "Ö",
  ["ú"] = "Ú", ["ù"] = "Ù", ["û"] = "Û", ["ü"] = "Ü",
  ["ç"] = "Ç", ["ñ"] = "Ñ", ["œ"] = "Œ", ["æ"] = "Æ",
}

function M.utf8Upper(str)
  local s = tostring(str or ""):upper()
  for lo, up in pairs(UTF8_UPPER_MAP) do
    s = s:gsub(lo, up)
  end
  return s
end

-- Crisp convex 8-vertex chamfered rectangle (zero allocations)
function M.drawChamferRect(mode, x, y, w, h, cut)
  local c = min(cut or 8, w * 0.45, h * 0.45)
  if c < 0 then c = 0 end
  love.graphics.polygon(
    mode,
    x + c, y,
    x + w - c, y,
    x + w, y + c,
    x + w, y + h - c,
    x + w - c, y + h,
    x + c, y + h,
    x, y + h - c,
    x, y + c
  )
end

local FONT_FILES = {
  deco         = "assets/fonts/CinzelDecorative-Black.ttf",
  deco_bold    = "assets/fonts/CinzelDecorative-Bold.ttf",
  cinzel       = "assets/fonts/Cinzel-Bold.ttf",
  cinzel_semi  = "assets/fonts/Cinzel-SemiBold.ttf",
  cinzel_bold  = "assets/fonts/Cinzel-Bold.ttf",
  cinzel_extra = "assets/fonts/Cinzel-ExtraBold.ttf",
  outfit       = "assets/fonts/Outfit-Medium.ttf",
  outfit_reg   = "assets/fonts/Outfit-Regular.ttf",
  outfit_semi  = "assets/fonts/Outfit-SemiBold.ttf",
  outfit_bold  = "assets/fonts/Outfit-Bold.ttf",
  outfit_extra = "assets/fonts/Outfit-ExtraBold.ttf",
  italic       = "assets/fonts/PlusJakartaSans-Italic.ttf",
  italic_bold  = "assets/fonts/PlusJakartaSans-SemiBoldItalic.ttf",
  mono         = "assets/fonts/JetBrainsMono-Medium.ttf",
  mono_bold    = "assets/fonts/JetBrainsMono-Bold.ttf",
  inter_bold   = "assets/fonts/Inter-Bold.ttf",
}
M.FONT_FILES = FONT_FILES

local FALLBACK_FILES = {
  deco         = "assets/fonts/CinzelDecorative-Bold.ttf",
  deco_bold    = "assets/fonts/CinzelDecorative-Black.ttf",
  cinzel       = "assets/fonts/Cinzel.ttf",
  cinzel_semi  = "assets/fonts/Cinzel.ttf",
  cinzel_bold  = "assets/fonts/Cinzel.ttf",
  cinzel_extra = "assets/fonts/Cinzel.ttf",
  outfit       = "assets/fonts/Outfit.ttf",
  outfit_reg   = "assets/fonts/Outfit.ttf",
  outfit_semi  = "assets/fonts/Outfit.ttf",
  outfit_bold  = "assets/fonts/Outfit.ttf",
  outfit_extra = "assets/fonts/Outfit.ttf",
  italic       = "assets/fonts/Outfit-Regular.ttf",
  italic_bold  = "assets/fonts/Outfit-SemiBold.ttf",
  mono         = "assets/fonts/Outfit-Medium.ttf",
  mono_bold    = "assets/fonts/Outfit-Bold.ttf",
  inter_bold   = "assets/fonts/Outfit-Bold.ttf",
}

local fontCache = {}
for k, _ in pairs(FONT_FILES) do
  fontCache[k] = {}
end

local PRESET_SIZES = {
  deco   = { 14, 16, 18, 20, 22, 24, 26, 30, 38 },
  cinzel = { 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 26 },
  outfit = { 9, 10, 11, 12, 13, 14, 15, 16, 18, 20 },
  italic = { 10, 11, 12, 13, 14, 15 },
  mono       = { 9, 10, 11, 12, 14, 16 },
  inter_bold = { 13, 14, 15, 16, 17, 18 },
}

local function loadFontExact(famKey, sz)
  local pool = fontCache[famKey]
  if not pool then
    famKey = "outfit"
    pool = fontCache.outfit
  end
  if pool[sz] then return pool[sz] end
  local path = FONT_FILES[famKey]
  local chosen = (path and love.filesystem.getInfo(path)) and path or FALLBACK_FILES[famKey]
  if chosen and love.filesystem.getInfo(chosen) then
    pool[sz] = love.graphics.newFont(chosen, sz)
  else
    pool[sz] = love.graphics.newFont(sz)
  end
  return pool[sz]
end

local fontsReady = false
function M.initFonts()
  if fontsReady then return end
  fontsReady = true
  for fam, sizes in pairs(PRESET_SIZES) do
    for _, sz in ipairs(sizes) do
      loadFontExact(fam, sz)
    end
  end
end

local function resolveFamilyKey(fam, weight)
  local f = fam or "outfit"
  if not weight then
    return FONT_FILES[f] and f or "outfit"
  end
  local w = tonumber(weight) or 500
  if f == "deco" then
    return (w <= 750) and "deco_bold" or "deco"
  elseif f == "cinzel" or f:sub(1, 6) == "cinzel" then
    if w <= 620 then return "cinzel_semi"
    elseif w >= 780 then return "cinzel_extra"
    else return "cinzel" end
  elseif f == "outfit" or f:sub(1, 6) == "outfit" then
    if w <= 440 then return "outfit_reg"
    elseif w <= 540 then return "outfit"
    elseif w <= 640 then return "outfit_semi"
    elseif w <= 740 then return "outfit_bold"
    else return "outfit_extra" end
  elseif f == "italic" then
    return (w >= 550) and "italic_bold" or "italic"
  elseif f == "mono" then
    return (w >= 650) and "mono_bold" or "mono"
  elseif f == "inter" or f == "inter_bold" then
    return "inter_bold"
  end
  return FONT_FILES[f] and f or "outfit"
end

function M.font(fam, targetSize, weight)
  if not fontsReady then M.initFonts() end
  local famKey = resolveFamilyKey(fam, weight)
  local sz = max(8, floor((targetSize or 12) + 0.5))
  return loadFontExact(famKey, sz)
end

-- UTF-8 glyph cache for zero-alloc tracked text measurement & drawing
local glyphCache = {}
local glyphCacheCount = 0
local GLOW_DIRS = {
  { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
  { 0.707, 0.707 }, { -0.707, 0.707 }, { 0.707, -0.707 }, { -0.707, -0.707 },
}

local function getGlyphList(str)
  local entry = glyphCache[str]
  if entry then return entry end
  if glyphCacheCount >= 256 then
    glyphCache = {}
    glyphCacheCount = 0
  end
  local chars = {}
  local pos = 1
  local len = #str
  while pos <= len do
    local nextPos = utf8.offset(str, 2, pos)
    if nextPos then
      chars[#chars + 1] = str:sub(pos, nextPos - 1)
      pos = nextPos
    else
      chars[#chars + 1] = str:sub(pos)
      break
    end
  end
  glyphCache[str] = chars
  glyphCacheCount = glyphCacheCount + 1
  return chars
end

local trackedTextCache = {}
local trackedTextCacheCount = 0
local TRACKED_TEXT_CACHE_LIMIT = 160

local function getTrackedTextEntry(str, font, tr)
  local t1 = trackedTextCache[font]
  if t1 then
    local t2 = t1[tr]
    if t2 then
      local entry = t2[str]
      if entry then return entry end
    end
  end
  if trackedTextCacheCount >= TRACKED_TEXT_CACHE_LIMIT then
    for _, byTr in pairs(trackedTextCache) do
      for _, byStr in pairs(byTr) do
        for _, entry in pairs(byStr) do
          if entry.text then entry.text:release() end
        end
      end
    end
    trackedTextCache = {}
    trackedTextCacheCount = 0
  end
  local chars = getGlyphList(str)
  local n = #chars
  local txtObj = love.graphics.newText(font)
  local total = 0
  local prev = nil
  for i = 1, n do
    local ch = chars[i]
    if prev then
      total = total + font:getKerning(prev, ch) + tr
    end
    txtObj:add(ch, total, 0)
    total = total + font:getWidth(ch)
    prev = ch
  end
  local entry = { text = txtObj, width = total }
  t1 = trackedTextCache[font]
  if not t1 then
    t1 = {}
    trackedTextCache[font] = t1
  end
  local t2 = t1[tr]
  if not t2 then
    t2 = {}
    t1[tr] = t2
  end
  t2[str] = entry
  trackedTextCacheCount = trackedTextCacheCount + 1
  return entry
end

function M.measureTrackedText(text, font, tracking)
  local str = tostring(text or "")
  if str == "" then return 0 end
  font = font or M.font("outfit", 12)
  local tr = tracking or 0
  if tr == 0 then
    return font:getWidth(str)
  end
  return getTrackedTextEntry(str, font, tr).width
end

local trackedShadowCache = {}
local trackedShadowCacheCount = 0
local TRACKED_SHADOW_CACHE_LIMIT = 200

local function getTrackedShadowEntry(str, font, tr, rQ, gQ, bQ, shQ)
  local key = tostring(tr) .. "|" .. tostring(rQ) .. "|" .. tostring(gQ) .. "|" .. tostring(bQ) .. "|" .. tostring(shQ) .. "|" .. str
  local byFont = trackedShadowCache[font]
  if byFont then
    local entry = byFont[key]
    if entry then return entry end
  end
  if trackedShadowCacheCount >= TRACKED_SHADOW_CACHE_LIMIT then
    for _, tbl in pairs(trackedShadowCache) do
      for _, entry in pairs(tbl) do
        if entry.text then entry.text:release() end
      end
    end
    trackedShadowCache = {}
    trackedShadowCacheCount = 0
    byFont = nil
  end
  local chars = getGlyphList(str)
  local n = #chars
  local txtObj = love.graphics.newText(font)
  local shCol = { 0, 0, 0, shQ / 100 }
  local fgCol = { rQ / 100, gQ / 100, bQ / 100, 1 }
  local coloredPair = { shCol, "" }
  local total = 0
  local prev = nil
  for i = 1, n do
    local ch = chars[i]
    if prev then
      total = total + font:getKerning(prev, ch) + tr
    end
    coloredPair[1] = shCol
    coloredPair[2] = ch
    txtObj:add(coloredPair, total, 1)
    coloredPair[1] = fgCol
    txtObj:add(coloredPair, total, 0)
    total = total + font:getWidth(ch)
    prev = ch
  end
  local entry = { text = txtObj, width = total }
  if not byFont then
    byFont = {}
    trackedShadowCache[font] = byFont
  end
  byFont[key] = entry
  trackedShadowCacheCount = trackedShadowCacheCount + 1
  return entry
end

function M.drawTrackedTextShadowed(text, x, y, maxW, font, color, align, tracking, shadowAlpha)
  local str = tostring(text or "")
  if str == "" then return end
  font = font or M.font("outfit", 12)
  local r = (color and color[1]) or 1
  local g = (color and color[2]) or 1
  local b = (color and color[3]) or 1
  local a = (color and color[4]) or 1
  local shA = shadowAlpha or 0.92
  local tr = tracking or 0
  if tr == 0 then
    love.graphics.setFont(font)
    love.graphics.setColor(0, 0, 0, shA * a)
    if maxW then love.graphics.printf(str, x, y + 1, maxW, align or "left")
    else love.graphics.print(str, x, y + 1) end
    love.graphics.setColor(r, g, b, a)
    if maxW then love.graphics.printf(str, x, y, maxW, align or "left")
    else love.graphics.print(str, x, y) end
    return
  end
  local rQ = math.floor(r * 100 + 0.5)
  local gQ = math.floor(g * 100 + 0.5)
  local bQ = math.floor(b * 100 + 0.5)
  local shQ = math.floor(shA * 100 + 0.5)
  local entry = getTrackedShadowEntry(str, font, tr, rQ, gQ, bQ, shQ)
  local startX = x
  if maxW then
    local al = align or "left"
    if al == "center" then
      startX = x + (maxW - entry.width) * 0.5
    elseif al == "right" then
      startX = x + (maxW - entry.width)
    end
  end
  love.graphics.setColor(1, 1, 1, a)
  love.graphics.draw(entry.text, startX, y)
end

function M.drawTrackedText(text, x, y, maxW, font, color, align, tracking)
  local str = tostring(text or "")
  if str == "" then return end
  font = font or M.font("outfit", 12)
  if color then
    love.graphics.setColor(color[1], color[2], color[3], color[4] or 1)
  end
  local tr = tracking or 0
  if tr == 0 then
    love.graphics.setFont(font)
    if maxW then
      love.graphics.printf(str, x, y, maxW, align or "left")
    else
      love.graphics.print(str, x, y)
    end
    return
  end
  local entry = getTrackedTextEntry(str, font, tr)
  local totalW = entry.width
  local startX = x
  if maxW then
    local al = align or "left"
    if al == "center" then
      startX = x + (maxW - totalW) * 0.5
    elseif al == "right" then
      startX = x + (maxW - totalW)
    end
  end
  love.graphics.draw(entry.text, startX, y)
end

M.TEXT_SHADOWS = {
  goldTitle = {
    dropShadow = { dx = 0, dy = 2, alpha = 0.92, color = { 0, 0, 0 } },
    glow       = { color = { 1.0, 0.82, 0.40 }, radius = 3.2, alpha = 0.24, passes = 8 },
  },
  crimsonTitle = {
    dropShadow = { dx = 0, dy = 2, alpha = 0.95, color = { 0, 0, 0 } },
    glow       = { color = { 0.91, 0.30, 0.24 }, radius = 3.8, alpha = 0.32, passes = 8 },
  },
  cyanTitle = {
    dropShadow = { dx = 0, dy = 2, alpha = 0.90, color = { 0, 0, 0 } },
    glow       = { color = { 0.0, 0.96, 0.83 }, radius = 3.0, alpha = 0.26, passes = 8 },
  },
  heroTitle = {
    dropShadow = { dx = 0, dy = 2, alpha = 0.90, color = { 0, 0, 0 } },
    glow       = { color = { 1.0, 0.85, 0.45 }, radius = 2.6, alpha = 0.22, passes = 8 },
  },
  eyebrow = {
    dropShadow = { dx = 0, dy = 1, alpha = 0.85, color = { 0, 0, 0 } },
    glow       = { color = { 0.0, 0.96, 0.83 }, radius = 1.8, alpha = 0.16, passes = 4 },
  },
  subtle = {
    dropShadow = { dx = 0, dy = 1.5, alpha = 0.85, color = { 0, 0, 0 } },
  },
}

local shadowColTmp = { 0, 0, 0, 1 }
function M.drawShadowedText(text, x, y, maxW, font, color, align, opts)
  local str = tostring(text or "")
  if str == "" then return end
  opts = opts or M.TEXT_SHADOWS.subtle
  local p = opts.preset and M.TEXT_SHADOWS[opts.preset] or opts
  local drop = opts.dropShadow or p.dropShadow
  local g = opts.glow or p.glow
  local shadows = opts.shadows or p.shadows
  font = font or M.font("cinzel", 14)
  local tr = opts.tracking or 0
  local baseA = (color and color[4]) or 1

  -- Outer glow layers
  if g and g.alpha and g.alpha > 0.005 then
    local gc = opts.glowColor or g.color or color or M.C.astroGold
    local rad = g.radius or 3.0
    local passes = g.passes or 8
    local rings = (passes >= 8) and 2 or 1
    for ring = rings, 1, -1 do
      local rMul = (ring == 2) and 1.0 or 0.55
      local dirs = (ring == 2) and 8 or 4
      local ringA = (g.alpha * baseA) / (rings * dirs * 0.55)
      shadowColTmp[1], shadowColTmp[2], shadowColTmp[3], shadowColTmp[4] = gc[1], gc[2], gc[3], min(1, ringA)
      for d = 1, dirs do
        local dir = GLOW_DIRS[d]
        M.drawTrackedText(str, x + dir[1] * rad * rMul, y + dir[2] * rad * rMul, maxW, font, shadowColTmp, align, tr)
      end
    end
  end

  -- Custom multi-shadows list
  if shadows then
    for _, sh in ipairs(shadows) do
      local sc = sh.color or { 0, 0, 0 }
      shadowColTmp[1], shadowColTmp[2], shadowColTmp[3], shadowColTmp[4] = sc[1], sc[2], sc[3], (sh.alpha or 0.8) * baseA
      M.drawTrackedText(str, x + (sh.dx or 0), y + (sh.dy or 1.5), maxW, font, shadowColTmp, align, tr)
    end
  end

  -- Crisp dark drop shadow
  if drop then
    local ds = drop
    local sc = ds.color or { 0, 0, 0 }
    shadowColTmp[1], shadowColTmp[2], shadowColTmp[3], shadowColTmp[4] = sc[1], sc[2], sc[3], (ds.alpha or 0.88) * baseA
    M.drawTrackedText(str, x + (ds.dx or 0), y + (ds.dy or 2), maxW, font, shadowColTmp, align, tr)
  end

  -- Primary text
  M.drawTrackedText(str, x, y, maxW, font, color, align, tr)
end

local chamferVerts = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local chamferShadowVerts = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local octaVerts = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local octaShadowVerts = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local starVerts = {}
for i = 1, 20 do starVerts[i] = 0 end

-- Gradient stop cache & reusable gradient descriptors (zero per-frame alloc)
local MAX_GRAD_CACHE = 128
local gradCache = {}
local gradCacheCount = 0
local gradDesc = {
  type = 1, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 0,
  stopCount = 2, stops = nil, colors = nil, stopsId = 0,
}
local canonObsidian, canonTarot, canonSheen = nil, nil, nil
local tmpStops2 = { { 0, { 1, 1, 1, 1 } }, { 1, { 0, 0, 0, 1 } } }
local tmpStops3 = { { 0, { 1, 1, 1, 1 } }, { 0.5, { 1, 1, 1, 1 } }, { 1, { 0, 0, 0, 1 } } }

local function qByte(v)
  local n = floor((v or 0) * 255 + 0.5)
  if n < 0 then return 0 elseif n > 255 then return 255 end
  return n
end

local function ensureCanonicalGradients()
  if canonObsidian then return end
  canonObsidian = vg.compileStops({
    { 0.00, { 0.055, 0.078, 0.149, 0.92 } },
    { 0.60, { 0.031, 0.055, 0.110, 0.94 } },
    { 1.00, { 0.016, 0.024, 0.055, 0.97 } },
  })
  canonTarot = vg.compileStops({
    { 0.00, { 0.102, 0.125, 0.212, 0.90 } },
    { 0.60, { 0.055, 0.071, 0.118, 0.95 } },
    { 1.00, { 0.024, 0.031, 0.055, 0.98 } },
  })
  canonSheen = vg.compileStops({
    { 0.00, { 1.0, 1.0, 1.0, 0.09 } },
    { 1.00, { 1.0, 1.0, 1.0, 0.00 } },
  })
end

local function getOrCompile2(key, r0, g0, b0, a0, r1, g1, b1, a1, midFrac)
  local hit = gradCache[key]
  if hit then return hit end
  if gradCacheCount >= MAX_GRAD_CACHE then
    gradCache = {}
    gradCacheCount = 0
  end
  tmpStops2[1][1] = midFrac or 0.0
  local c0 = tmpStops2[1][2]
  c0[1], c0[2], c0[3], c0[4] = r0, g0, b0, a0
  tmpStops2[2][1] = 1.0
  local c1 = tmpStops2[2][2]
  c1[1], c1[2], c1[3], c1[4] = r1, g1, b1, a1
  local comp = vg.compileStops(tmpStops2)
  gradCache[key] = comp
  gradCacheCount = gradCacheCount + 1
  return comp
end

local function getOrCompile3(key, p0, r0, g0, b0, a0, p1, r1, g1, b1, a1, p2, r2, g2, b2, a2)
  local hit = gradCache[key]
  if hit then return hit end
  if gradCacheCount >= MAX_GRAD_CACHE then
    gradCache = {}
    gradCacheCount = 0
  end
  tmpStops3[1][1] = p0
  local c0 = tmpStops3[1][2]
  c0[1], c0[2], c0[3], c0[4] = r0, g0, b0, a0
  tmpStops3[2][1] = p1
  local c1 = tmpStops3[2][2]
  c1[1], c1[2], c1[3], c1[4] = r1, g1, b1, a1
  tmpStops3[3][1] = p2
  local c2 = tmpStops3[3][2]
  c2[1], c2[2], c2[3], c2[4] = r2, g2, b2, a2
  local comp = vg.compileStops(tmpStops3)
  gradCache[key] = comp
  gradCacheCount = gradCacheCount + 1
  return comp
end

local function getTintedRadialStops(fillColor)
  local r = fillColor[1] or 0.08
  local g = fillColor[2] or 0.10
  local b = fillColor[3] or 0.18
  local a = fillColor[4] or 0.94
  local br, bg, bb, ba = qByte(r), qByte(g), qByte(b), qByte(a)
  local key = string.format("rad3_%d_%d_%d_%d", br, bg, bb, ba)
  return getOrCompile3(
    key,
    0.00, min(1, r * 1.28 + 0.025), min(1, g * 1.28 + 0.025), min(1, b * 1.28 + 0.03), max(0.75, a * 0.96),
    0.60, r, g, b, a,
    1.00, r * 0.58, g * 0.58, b * 0.62, min(1, a + 0.03)
  )
end

local function getVertical2Stops(fillColor)
  local r = fillColor[1] or 0.08
  local g = fillColor[2] or 0.10
  local b = fillColor[3] or 0.18
  local a = fillColor[4] or 0.94
  local key = string.format("v2_%d_%d_%d_%d", qByte(r), qByte(g), qByte(b), qByte(a))
  return getOrCompile2(
    key,
    min(1, r * 1.18 + 0.015), min(1, g * 1.18 + 0.015), min(1, b * 1.18 + 0.02), a,
    r * 0.78, g * 0.78, b * 0.82, min(1, a + 0.02),
    0.0
  )
end

local function getLinear2Stops(c0, c1)
  local r0, g0, b0, a0 = c0[1] or 1, c0[2] or 1, c0[3] or 1, c0[4] or 1
  local r1, g1, b1, a1 = c1[1] or 0, c1[2] or 0, c1[3] or 0, c1[4] or 1
  local key = string.format("l2_%d_%d_%d_%d_%d_%d_%d_%d",
    qByte(r0), qByte(g0), qByte(b0), qByte(a0),
    qByte(r1), qByte(g1), qByte(b1), qByte(a1))
  return getOrCompile2(key, r0, g0, b0, a0, r1, g1, b1, a1, 0.0)
end

local function getLinear3Stops(c0, c1, c2)
  local r0, g0, b0, a0 = c0[1] or 1, c0[2] or 1, c0[3] or 1, c0[4] or 1
  local r1, g1, b1, a1 = c1[1] or 0.5, c1[2] or 0.5, c1[3] or 0.5, c1[4] or 1
  local r2, g2, b2, a2 = c2[1] or 1, c2[2] or 1, c2[3] or 1, c2[4] or 1
  local key = string.format("l3_%d_%d_%d_%d_%d_%d_%d_%d_%d_%d_%d_%d",
    qByte(r0), qByte(g0), qByte(b0), qByte(a0),
    qByte(r1), qByte(g1), qByte(b1), qByte(a1),
    qByte(r2), qByte(g2), qByte(b2), qByte(a2))
  return getOrCompile3(key, 0.0, r0, g0, b0, a0, 0.5, r1, g1, b1, a1, 1.0, r2, g2, b2, a2)
end

local function bindLinearGrad(x0, y0, x1, y1, compiled)
  gradDesc.type = 1
  gradDesc.x0, gradDesc.y0 = x0, y0
  gradDesc.x1, gradDesc.y1 = x1, y1
  gradDesc.r0, gradDesc.r1 = 0, 0
  gradDesc.stopCount = compiled.stopCount
  gradDesc.stops = compiled.stops
  gradDesc.colors = compiled.colors
  gradDesc.stopsId = compiled.stopsId
  vg.setFillGradient(gradDesc)
end

local function bindRadialGrad(cx, cy, r0, r1, compiled)
  gradDesc.type = 2
  gradDesc.x0, gradDesc.y0 = cx, cy
  gradDesc.x1, gradDesc.y1 = cx, cy
  gradDesc.r0, gradDesc.r1 = r0, max(1, r1)
  gradDesc.stopCount = compiled.stopCount
  gradDesc.stops = compiled.stops
  gradDesc.colors = compiled.colors
  gradDesc.stopsId = compiled.stopsId
  vg.setFillGradient(gradDesc)
end

-- Scratch state for zero-closure vg.clip passes
local clipState = {
  mode = "round", x = 0, y = 0, w = 0, h = 0, cut = 0,
  sheenAlpha = 0.08,
  sx = 0, bandW = 0, skew = 0,
  sr = 1, sg = 1, sb = 1, sa = 0.45,
}

local function fillVertsPath(verts, nFloats)
  vg.beginPath()
  vg.moveTo(verts[1], verts[2])
  for i = 3, nFloats, 2 do
    vg.lineTo(verts[i], verts[i + 1])
  end
  vg.closePath()
end

local function buildChamferVerts(verts, x, y, w, h, cut)
  local c = min(cut or 7, min(w, h) * 0.35)
  verts[1],  verts[2]  = x + c, y
  verts[3],  verts[4]  = x + w, y
  verts[5],  verts[6]  = x + w, y + h - c
  verts[7],  verts[8]  = x + w - c, y + h
  verts[9],  verts[10] = x, y + h
  verts[11], verts[12] = x, y + c
  return c
end

local function buildOctaVerts(verts, x, y, w, h, cut)
  local c = min(cut or 9, min(w, h) * 0.35)
  verts[1],  verts[2]  = x + c, y
  verts[3],  verts[4]  = x + w - c, y
  verts[5],  verts[6]  = x + w, y + c
  verts[7],  verts[8]  = x + w, y + h - c
  verts[9],  verts[10] = x + w - c, y + h
  verts[11], verts[12] = x + c, y + h
  verts[13], verts[14] = x, y + h - c
  verts[15], verts[16] = x, y + c
  return c
end

local function stencilShapeFn()
  if clipState.mode == "round" then
    vg.beginPath()
    vg.roundRectPath(clipState.x, clipState.y, clipState.w, clipState.h, clipState.cut)
  elseif clipState.mode == "octagon" then
    buildOctaVerts(octaVerts, clipState.x, clipState.y, clipState.w, clipState.h, clipState.cut)
    fillVertsPath(octaVerts, 16)
  else
    buildChamferVerts(chamferVerts, clipState.x, clipState.y, clipState.w, clipState.h, clipState.cut)
    fillVertsPath(chamferVerts, 12)
  end
end

local function sheenContentFn()
  local key = string.format("sheen_%d", qByte(clipState.sheenAlpha))
  local comp = getOrCompile2(key, 1, 1, 1, clipState.sheenAlpha, 1, 1, 1, 0, 0.0)
  vg.setIdentity()
  vg.clearShadow()
  vg.setAlpha(1)
  vg.setBlendMode("alpha")
  local shH = clipState.h * 0.45
  bindLinearGrad(clipState.x, clipState.y, clipState.x, clipState.y + shH, comp)
  vg.fillRect(clipState.x, clipState.y, clipState.w, shH)
  vg.setFillGradient(nil)
end

local function shimmerContentFn()
  local r, g, b, a = clipState.sr, clipState.sg, clipState.sb, clipState.sa
  local key = string.format("shim_%d_%d_%d_%d", qByte(r), qByte(g), qByte(b), qByte(a))
  local comp = getOrCompile3(key, 0.0, r, g, b, 0.0, 0.5, r, g, b, a, 1.0, r, g, b, 0.0)
  local sx = clipState.sx
  local bw = clipState.bandW
  local sk = clipState.skew
  local y0 = clipState.y - 2
  local y1 = clipState.y + clipState.h + 2
  vg.setIdentity()
  vg.clearShadow()
  vg.setAlpha(1)
  vg.setBlendMode("alpha")
  bindLinearGrad(sx, y0, sx + bw, y0, comp)
  vg.beginPath()
  vg.moveTo(sx + sk, y0)
  vg.lineTo(sx + sk + bw, y0)
  vg.lineTo(sx + bw, y1)
  vg.lineTo(sx, y1)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)
end

function M.setSafeScissor(x, y, w, h)
  if not x then
    love.graphics.setScissor()
    return false
  end
  local winW, winH = love.graphics.getDimensions()
  if winW <= 0 or winH <= 0 or w <= 0 or h <= 0 then
    return false
  end
  local sx = max(0, floor(x))
  local sy = max(0, floor(y))
  local ex = min(winW, floor(x + w + 0.5))
  local ey = min(winH, floor(y + h + 0.5))
  local sw, sh = ex - sx, ey - sy
  if sw <= 0 or sh <= 0 then
    return false
  end
  love.graphics.setScissor(sx, sy, sw, sh)
  return true
end

function M.getSafeInsets()
  if love.window and love.window.getSafeArea then
    local sx, sy, sw, sh = love.window.getSafeArea()
    local ww, wh = love.graphics.getDimensions()
    if sx and sy and sw and sh and ww > 0 and wh > 0 then
      return {
        left = max(0, sx),
        top = max(0, sy),
        right = max(0, ww - (sx + sw)),
        bottom = max(0, wh - (sy + sh)),
      }
    end
  end
  return { left = 0, top = 0, right = 0, bottom = 0 }
end

-- Shimmer sweep (.btn-shimmer-sweep diagonal -22deg beam over 3.2s)
function M.drawShimmerSweep(clipFn, x, y, w, h, t, opts)
  if w <= 8 or h <= 6 then return end
  local period = (opts and opts.period) or 3.2
  local activeFrac = (opts and opts.activeFrac) or 0.36
  local tm = (t or 0)
  if opts and opts.phase then
    tm = opts.phase * period
  end
  local cyc = (tm % period) / period
  if cyc >= activeFrac then return end
  local u = cyc / activeFrac
  local bandW = max(24, w * 0.44)
  local skew = h * 0.404
  local sx = (x - bandW - skew) + u * (w + bandW * 2 + skew * 2)
  local col = (opts and opts.color) or nil
  clipState.x, clipState.y, clipState.w, clipState.h = x, y, w, h
  clipState.sx = sx
  clipState.bandW = bandW
  clipState.skew = skew
  clipState.sr = (col and col[1]) or 1
  clipState.sg = (col and col[2]) or 1
  clipState.sb = (col and col[3]) or 1
  clipState.sa = (opts and opts.alpha) or (col and col[4]) or 0.48
  vg.clip(clipFn or stencilShapeFn, shimmerContentFn)
  love.graphics.setColor(1, 1, 1, 1)
end

local function setupGradientFill(x, y, w, h, fillColor, gradOpt)
  ensureCanonicalGradients()
  if type(gradOpt) == "table" and gradOpt.type == "linear" then
    local comp = gradOpt.stops3
      and getLinear3Stops(gradOpt.stops3[1], gradOpt.stops3[2], gradOpt.stops3[3])
      or getLinear2Stops(gradOpt.from or fillColor, gradOpt.to or fillColor)
    local x0 = gradOpt.x0 or x
    local y0 = gradOpt.y0 or y
    local x1 = gradOpt.x1 or (gradOpt.diag and (x + w) or x)
    local y1 = gradOpt.y1 or (y + h)
    bindLinearGrad(x0, y0, x1, y1, comp)
  elseif type(gradOpt) == "table" and gradOpt.type == "radial" then
    local comp = gradOpt.stops3
      and getLinear3Stops(gradOpt.stops3[1], gradOpt.stops3[2], gradOpt.stops3[3])
      or getTintedRadialStops(fillColor or { 0.08, 0.11, 0.19, 0.94 })
    local cx = gradOpt.cx or (x + w * 0.5)
    local cy = gradOpt.cy or (y + h * 0.22)
    local rr = gradOpt.r or max(w, h) * 0.78
    bindRadialGrad(cx, cy, 0, rr, comp)
  elseif gradOpt == "obsidian" then
    bindRadialGrad(x + w * 0.5, y + h * 0.15, 0, max(w, h) * 0.85, canonObsidian)
  elseif gradOpt == "tarot" then
    bindRadialGrad(x + w * 0.5, y + h * 0.15, 0, max(w, h) * 0.85, canonTarot)
  elseif gradOpt == "vertical" and fillColor then
    bindLinearGrad(x, y, x, y + h, getVertical2Stops(fillColor))
  elseif fillColor then
    bindRadialGrad(x + w * 0.5, y + h * 0.18, 0, max(w, h) * 0.80, getTintedRadialStops(fillColor))
  end
end

local function drawPolyShadowAndGlow(sVerts, x, y, w, h, cut, buildFn, shadowOpt, glowOpt)
  local lg = love.graphics
  if shadowOpt then
    local dy = (type(shadowOpt) == "table" and shadowOpt.dy) or 6
    local alpha = (type(shadowOpt) == "table" and shadowOpt.alpha) or 0.55
    buildFn(sVerts, x - 6, y + dy - 4, w + 12, h + 10, cut + 3)
    lg.setColor(0, 0, 0, alpha * 0.28)
    lg.polygon("fill", sVerts)
    buildFn(sVerts, x - 2, y + dy * 0.65 - 1, w + 4, h + 4, cut + 1)
    lg.setColor(0, 0, 0, alpha * 0.45)
    lg.polygon("fill", sVerts)
  end
  if glowOpt and glowOpt.color then
    local gc = glowOpt.color
    local ga = glowOpt.alpha or (gc[4] or 0.35)
    buildFn(sVerts, x - 5, y - 5, w + 10, h + 10, cut + 3)
    lg.setColor(gc[1], gc[2], gc[3], ga * 0.28)
    lg.polygon("fill", sVerts)
    buildFn(sVerts, x - 2, y - 2, w + 4, h + 4, cut + 1.5)
    lg.setColor(gc[1], gc[2], gc[3], ga * 0.52)
    lg.polygon("fill", sVerts)
  end
end

local function finishOptsLayers(mode, x, y, w, h, cut, opts)
  local lg = love.graphics
  if not opts then return end
  if opts.glassSheen then
    clipState.mode, clipState.x, clipState.y, clipState.w, clipState.h, clipState.cut = mode, x, y, w, h, cut
    clipState.sheenAlpha = (type(opts.glassSheen) == "number") and opts.glassSheen or 0.08
    vg.clip(stencilShapeFn, sheenContentFn)
  end
  if opts.shimmer then
    clipState.mode, clipState.x, clipState.y, clipState.w, clipState.h, clipState.cut = mode, x, y, w, h, cut
    local st = (type(opts.shimmer) == "table") and opts.shimmer or nil
    M.drawShimmerSweep(stencilShapeFn, x, y, w, h, st and st.t or 0, st)
  end
  if opts.insetHighlight then
    local ia = (type(opts.insetHighlight) == "number") and opts.insetHighlight or 0.16
    local pad = (mode == "round") and max(4, cut * 0.72) or (cut + 2)
    local endPad = (mode == "chamfer") and 4 or pad
    if w > pad + endPad + 4 then
      lg.setColor(1, 1, 1, ia)
      lg.setLineWidth(1.0)
      lg.line(x + pad, y + 1.2, x + w - endPad, y + 1.2)
    end
  end
  if opts.topGlow then
    local gc = opts.topGlow
    local pad = (mode == "round") and max(4, cut * 0.72) or (cut + 2)
    local endPad = (mode == "chamfer") and 4 or pad
    if w > pad + endPad + 4 then
      lg.setColor(gc[1], gc[2], gc[3], (gc[4] or 1) * 0.55)
      lg.setLineWidth(1.5)
      lg.line(x + pad, y + 1.0, x + w - endPad, y + 1.0)
    end
  end
end

-- Chamfered 2-corner panel matching CSS polygon(c 0, 100% 0, 100% h-c, w-c 100%, 0 100%, 0 c)
function M.drawChamferedPanel(x, y, w, h, cut, fillColor, borderColor, borderW, opts)
  local c = min(cut or 7, min(w, h) * 0.35)
  local lg = love.graphics
  if opts and (opts.shadow or opts.glow) then
    drawPolyShadowAndGlow(chamferShadowVerts, x, y, w, h, c, buildChamferVerts, opts.shadow, opts.glow)
  end
  buildChamferVerts(chamferVerts, x, y, w, h, c)
  if opts and opts.gradient then
    vg.push()
    vg.setIdentity()
    vg.clearShadow()
    vg.setAlpha(1)
    vg.setBlendMode("alpha")
    setupGradientFill(x, y, w, h, fillColor, opts.gradient)
    fillVertsPath(chamferVerts, 12)
    vg.fill()
    vg.setFillGradient(nil)
    vg.pop()
  elseif fillColor then
    lg.setColor(fillColor[1], fillColor[2], fillColor[3], fillColor[4] or 1)
    lg.polygon("fill", chamferVerts)
  end
  finishOptsLayers("chamfer", x, y, w, h, c, opts)
  if borderColor then
    lg.setColor(borderColor[1], borderColor[2], borderColor[3], borderColor[4] or 1)
    lg.setLineWidth(borderW or 1.2)
    lg.polygon("line", chamferVerts)
  end
  lg.setLineWidth(1)
  lg.setColor(1, 1, 1, 1)
end

-- Symmetrical 4-corner octagon panel matching .upgrade-card-pro (9px chamfer all corners)
function M.drawOctagonPanel(x, y, w, h, cut, fillColor, borderColor, borderW, opts)
  local c = min(cut or 9, min(w, h) * 0.35)
  local lg = love.graphics
  if opts and (opts.shadow or opts.glow) then
    drawPolyShadowAndGlow(octaShadowVerts, x, y, w, h, c, buildOctaVerts, opts.shadow, opts.glow)
  end
  buildOctaVerts(octaVerts, x, y, w, h, c)
  if opts and opts.gradient then
    vg.push()
    vg.setIdentity()
    vg.clearShadow()
    vg.setAlpha(1)
    vg.setBlendMode("alpha")
    setupGradientFill(x, y, w, h, fillColor, opts.gradient)
    fillVertsPath(octaVerts, 16)
    vg.fill()
    vg.setFillGradient(nil)
    vg.pop()
  elseif fillColor then
    lg.setColor(fillColor[1], fillColor[2], fillColor[3], fillColor[4] or 1)
    lg.polygon("fill", octaVerts)
  end
  finishOptsLayers("octagon", x, y, w, h, c, opts)
  if borderColor then
    lg.setColor(borderColor[1], borderColor[2], borderColor[3], borderColor[4] or 1)
    lg.setLineWidth(borderW or 1.2)
    lg.polygon("line", octaVerts)
  end
  lg.setLineWidth(1)
  lg.setColor(1, 1, 1, 1)
end

function M.drawRoundedPanel(x, y, w, h, r, fillColor, borderColor, borderW, opts)
  local rad = min(r or 8, min(w, h) * 0.5)
  local lg = love.graphics
  if opts then
    if opts.shadow then
      local dy = (type(opts.shadow) == "table" and opts.shadow.dy) or 6
      local alpha = (type(opts.shadow) == "table" and opts.shadow.alpha) or 0.55
      lg.setColor(0, 0, 0, alpha * 0.28)
      lg.rectangle("fill", x - 6, y + dy - 4, w + 12, h + 10, rad + 4, rad + 4)
      lg.setColor(0, 0, 0, alpha * 0.45)
      lg.rectangle("fill", x - 2, y + dy * 0.65 - 1, w + 4, h + 4, rad + 1.5, rad + 1.5)
    end
    if opts.glow and opts.glow.color then
      local gc = opts.glow.color
      local ga = opts.glow.alpha or (gc[4] or 0.35)
      lg.setColor(gc[1], gc[2], gc[3], ga * 0.26)
      lg.rectangle("fill", x - 5, y - 5, w + 10, h + 10, rad + 4, rad + 4)
      lg.setColor(gc[1], gc[2], gc[3], ga * 0.50)
      lg.rectangle("fill", x - 2, y - 2, w + 4, h + 4, rad + 2, rad + 2)
    end
  end

  if opts and opts.gradient then
    vg.push()
    vg.setIdentity()
    vg.clearShadow()
    vg.setAlpha(1)
    vg.setBlendMode("alpha")
    setupGradientFill(x, y, w, h, fillColor, opts.gradient)
    vg.roundRect("fill", x, y, w, h, rad)
    vg.setFillGradient(nil)
    vg.pop()
  elseif fillColor then
    lg.setColor(fillColor[1], fillColor[2], fillColor[3], fillColor[4] or 1)
    lg.rectangle("fill", x, y, w, h, rad, rad)
  end

  finishOptsLayers("round", x, y, w, h, rad, opts)

  if borderColor then
    lg.setColor(borderColor[1], borderColor[2], borderColor[3], borderColor[4] or 1)
    lg.setLineWidth(borderW or 1.2)
    lg.rectangle("line", x, y, w, h, rad, rad)
  end
  lg.setLineWidth(1)
  lg.setColor(1, 1, 1, 1)
end

local sigilDiamondPts = { 0, 0, 0, 0, 0, 0, 0, 0 }
local function drawPulsingDiamondSigil(cx, cy, r, c, pulse)
  local lg = love.graphics
  if r <= 1 then return end
  lg.setColor(c[1], c[2], c[3], 0.24 * pulse)
  lg.circle("fill", cx, cy, r * 1.9, 12)
  local s = r * (0.88 + 0.18 * pulse)
  sigilDiamondPts[1], sigilDiamondPts[2] = cx, cy - s
  sigilDiamondPts[3], sigilDiamondPts[4] = cx + s, cy
  sigilDiamondPts[5], sigilDiamondPts[6] = cx, cy + s
  sigilDiamondPts[7], sigilDiamondPts[8] = cx - s, cy
  lg.setColor(c[1], c[2], c[3], 0.96)
  lg.polygon("fill", sigilDiamondPts)
  lg.setColor(1, 1, 1, 0.72 * pulse)
  lg.circle("fill", cx, cy, s * 0.28, 8)
end

-- Gothic eyebrow header: fading gradient rules + pulsing ✦ sigils + tracked shadowed heading
function M.drawEyebrow(text, x, y, maxW, color, t, opts)
  opts = opts or {}
  local str = tostring(text or "")
  if str == "" then return 0 end
  local c = color or M.C.astroGold
  local align = opts.align or "center"
  local fSize = opts.fontSize or 9.5
  local fWeight = opts.weight or 800
  local tracking = opts.tracking or 1.8
  local lineW = opts.lineW or 38
  local showSigil = (opts.sigil ~= false)
  local f = M.font("cinzel", fSize, fWeight)
  local textW = M.measureTrackedText(str, f, tracking)
  local pulse = 0.80 + 0.20 * sin((t or 0) * (TAU / 2.8))
  local midY = y + f:getHeight() * 0.5
  local sigilW = showSigil and 14 or 0
  local gap = 7

  local keyL = string.format("eyL_%d_%d_%d_%d", qByte(c[1]), qByte(c[2]), qByte(c[3]), qByte(c[4] or 1))
  local keyR = string.format("eyR_%d_%d_%d_%d", qByte(c[1]), qByte(c[2]), qByte(c[3]), qByte(c[4] or 1))
  local compL = getOrCompile2(keyL, c[1], c[2], c[3], 0.0, c[1], c[2], c[3], (c[4] or 1) * 0.65, 0.0)
  local compR = getOrCompile2(keyR, c[1], c[2], c[3], (c[4] or 1) * 0.65, c[1], c[2], c[3], 0.0, 0.0)

  vg.push()
  vg.setIdentity()
  vg.clearShadow()
  vg.setAlpha(1)
  vg.setBlendMode("alpha")

  if align == "left" then
    local rx = x
    if lineW > 0 then
      local lw = min(lineW, 28)
      bindLinearGrad(rx, midY, rx + lw, midY, compL)
      vg.fillRect(rx, midY - 0.5, lw, 1.1)
      vg.setFillGradient(nil)
      rx = rx + lw + gap
    end
    if showSigil then
      drawPulsingDiamondSigil(rx + 4, midY, 3.6, c, pulse)
      rx = rx + sigilW
    end
    M.drawShadowedText(str, rx, y, nil, f, c, "left", { preset = "eyebrow", glowColor = c, tracking = tracking })
    rx = rx + textW + gap
    local remW = maxW and min(lineW, (x + maxW) - rx) or lineW
    if remW > 8 then
      bindLinearGrad(rx, midY, rx + remW, midY, compR)
      vg.fillRect(rx, midY - 0.5, remW, 1.1)
      vg.setFillGradient(nil)
    end
  else
    local cx = x + (maxW or (textW + lineW * 2 + 40)) * 0.5
    local innerHalf = textW * 0.5 + gap + sigilW
    local availSide = maxW and max(8, (maxW * 0.5 - innerHalf - gap)) or lineW
    local sideLineW = min(lineW, availSide)
    if sideLineW >= 8 then
      local lx0 = cx - innerHalf - gap - sideLineW
      bindLinearGrad(lx0, midY, lx0 + sideLineW, midY, compL)
      vg.fillRect(lx0, midY - 0.5, sideLineW, 1.1)
      local rx0 = cx + innerHalf + gap
      bindLinearGrad(rx0, midY, rx0 + sideLineW, midY, compR)
      vg.fillRect(rx0, midY - 0.5, sideLineW, 1.1)
      vg.setFillGradient(nil)
    end
    if showSigil then
      drawPulsingDiamondSigil(cx - textW * 0.5 - gap - 4, midY, 3.4, c, pulse)
      drawPulsingDiamondSigil(cx + textW * 0.5 + gap + 4, midY, 3.4, c, pulse)
    end
    M.drawShadowedText(str, x, y, maxW, f, c, "center", { preset = "eyebrow", glowColor = c, tracking = tracking })
  end

  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
  return f:getHeight()
end

function M.drawGlowingLine(x1, y1, x2, y2, color, alpha, width)
  local a = alpha or 0.45
  love.graphics.setColor(color[1], color[2], color[3], a * 0.35)
  love.graphics.setLineWidth((width or 1.5) * 2.5)
  love.graphics.line(x1, y1, x2, y2)
  love.graphics.setColor(color[1], color[2], color[3], a)
  love.graphics.setLineWidth(width or 1.5)
  love.graphics.line(x1, y1, x2, y2)
  love.graphics.setLineWidth(1)
end

function M.drawSigilRing(cx, cy, radius, t, color, alpha)
  local c = color or M.C.astroGold
  local a = alpha or 0.75
  love.graphics.setColor(c[1], c[2], c[3], a * 0.35)
  love.graphics.setLineWidth(1.2)
  love.graphics.circle("line", cx, cy, radius)

  -- Dashed outer rotating segments
  local segs = 12
  love.graphics.setColor(c[1], c[2], c[3], a)
  love.graphics.setLineWidth(1.6)
  for i = 0, segs - 1 do
    local a1 = (i / segs) * TAU + t * 0.45
    local a2 = a1 + (TAU / segs) * 0.48
    love.graphics.arc("line", "open", cx, cy, radius * 0.84, a1, a2)
  end
  -- Counter-rotating inner 4 diamonds
  for i = 0, 3 do
    local ang = (i / 4) * TAU - t * 0.7
    local dx = cx + cos(ang) * (radius * 0.62)
    local dy = cy + sin(ang) * (radius * 0.62)
    love.graphics.polygon("fill", dx, dy - 3, dx + 3, dy, dx, dy + 3, dx - 3, dy)
  end
  love.graphics.setLineWidth(1)
end

function M.drawNotificationPip(cx, cy, size, color, t, kind)
  vectorIcons.drawNotificationPip(cx, cy, kind or "talents", t, (size or 5) / 5, kind and nil or color)
end

function M.drawDifficultyPips(x, y, diff, maxDiff, accentRgb)
  local n = maxDiff or 3
  local c = accentRgb or M.C.astroGold
  for i = 1, n do
    local px = x + (i - 1) * 14
    local py = y
    if i <= (diff or 1) then
      love.graphics.setColor(c[1], c[2], c[3], 0.95)
      love.graphics.polygon("fill", px, py - 5, px + 5, py, px, py + 5, px - 5, py)
    else
      love.graphics.setColor(0.45, 0.50, 0.60, 0.55)
      love.graphics.setLineWidth(1.2)
      love.graphics.polygon("line", px, py - 4.5, px + 4.5, py, px, py + 4.5, px - 4.5, py)
    end
  end
  love.graphics.setLineWidth(1)
end

function M.drawSegmentedBar(x, y, w, h, value, maxValue, fillRgb)
  local n = maxValue or 5
  local gap = 4
  local segW = (w - gap * (n - 1)) / n
  for i = 1, n do
    local sx = x + (i - 1) * (segW + gap)
    if i <= (value or 0) then
      love.graphics.setColor(fillRgb[1], fillRgb[2], fillRgb[3], 0.25)
      love.graphics.rectangle("fill", sx - 1, y - 1, segW + 2, h + 2, 2, 2)
      love.graphics.setColor(fillRgb[1], fillRgb[2], fillRgb[3], 0.95)
      love.graphics.rectangle("fill", sx, y, segW, h, 2, 2)
    else
      love.graphics.setColor(0.16, 0.20, 0.29, 0.7)
      love.graphics.rectangle("fill", sx, y, segW, h, 2, 2)
    end
  end
end

function M.formatClock(seconds)
  local s = max(0, floor(seconds or 0))
  local m = floor(s / 60)
  local rem = s % 60
  return string.format("%02d:%02d", m, rem)
end

function M.itemKey(rawType)
  local s = tostring(rawType or "")
  if s == "AURA" or s == "ORBITALS" then
    return s:lower()
  end
  return s
end

function M.drawStar(cx, cy, outerR, fillColor, lineColor)
  local lg = love.graphics
  local innerR = outerR * 0.45
  for i = 0, 9 do
    local a = (i / 10) * TAU - math.pi * 0.5
    local r = (i % 2 == 0) and outerR or innerR
    starVerts[i * 2 + 1] = cx + cos(a) * r
    starVerts[i * 2 + 2] = cy + sin(a) * r
  end
  if fillColor then
    lg.setColor(fillColor[1], fillColor[2], fillColor[3], fillColor[4] or 1)
    lg.polygon("fill", starVerts)
  end
  if lineColor then
    lg.setColor(lineColor[1], lineColor[2], lineColor[3], lineColor[4] or 1)
    lg.setLineWidth(1)
    lg.polygon("line", starVerts)
  end
end

function M.drawWrappedText(text, x, y, maxW, font, color, align, maxLines)
  if not text or text == "" then return 0 end
  font = font or M.font("outfit", 12)
  love.graphics.setFont(font)
  local _, lines = font:getWrap(tostring(text), max(20, maxW))
  local lineH = font:getHeight() * 1.15
  local count = maxLines and min(#lines, maxLines) or #lines
  if color then
    love.graphics.setColor(color[1], color[2], color[3], color[4] or 1)
  end
  for i = 1, count do
    local ln = lines[i]
    if maxLines and i == count and #lines > maxLines then
      -- Trim safely on UTF-8 codepoint boundaries (never slice mid-sequence)
      local cut = #ln
      local trimmed = 0
      while cut > 0 and trimmed < 3 do
        cut = cut - 1
        while cut > 0 do
          local b = ln:byte(cut + 1)
          if b and b >= 0x80 and b < 0xC0 then
            cut = cut - 1
          else
            break
          end
        end
        trimmed = trimmed + 1
      end
      if cut > 0 then ln = ln:sub(1, cut) .. "..." end
    end
    love.graphics.printf(ln, x, y + (i - 1) * lineH, maxW, align or "left")
  end
  return count * lineH
end

return M
