-- Gothic Reliquary Chest Opening Modal 1:1 HTML5 Parity (MINI_BOSS, BOSS, LEGENDARY_ALTAR)
-- Exact match to index.html:1250-1312, css/screens/chest.css, src/ui/modals/chestModal.js
-- and orig_v1_modal_chest_1280x720.png.

local lg = love.graphics
local utf8 = require("utf8")
local theme = require("src.ui.theme")
local icons = require("src.ui.icons")
local widgets = require("src.ui.widgets")
local modalWidgets = require("src.ui.modals.modalWidgets")
local i18n = require("src.core.i18n")
local upgradePresentation = require("src.ui.upgradePresentation")
local vg = require("src.render.vg")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local cos = math.cos
local sin = math.sin
local pi = math.pi
local random = math.random
local TAU = pi * 2

local function rgba(r, g, b, a)
  return { r / 255, g / 255, b / 255, a == nil and 1 or a }
end

-- Exact conic-gradient angular stops from css/screens/chest.css:147-247
local CONIC_STOPS = {
  MINI_BOSS = {
    outer = {
      {   0, {   0, 245, 212, 0.00 } },
      {  25, {   0, 245, 212, 0.22 } },
      {  50, {   0, 245, 212, 0.00 } },
      {  80, {   9, 132, 227, 0.25 } },
      { 110, {   9, 132, 227, 0.00 } },
      { 140, {   0, 245, 212, 0.22 } },
      { 170, {   0, 245, 212, 0.00 } },
      { 210, {   9, 132, 227, 0.25 } },
      { 240, {   9, 132, 227, 0.00 } },
      { 280, {   0, 245, 212, 0.22 } },
      { 320, {   0, 245, 212, 0.00 } },
      { 345, {   9, 132, 227, 0.25 } },
      { 360, {   9, 132, 227, 0.00 } },
    },
    inner = {
      {   0, {   0, 245, 212, 0.00 } },
      {  30, {   0, 245, 212, 0.35 } },
      {  70, {   0, 245, 212, 0.00 } },
      { 120, {   9, 132, 227, 0.35 } },
      { 160, {   9, 132, 227, 0.00 } },
      { 210, {   0, 245, 212, 0.35 } },
      { 260, {   0, 245, 212, 0.00 } },
      { 310, {   9, 132, 227, 0.35 } },
      { 360, {   9, 132, 227, 0.00 } },
    },
  },
  BOSS = {
    outer = {
      {   0, { 255, 209, 102, 0.00 } },
      {  25, { 255, 209, 102, 0.28 } },
      {  50, { 255, 209, 102, 0.00 } },
      {  80, { 231,  76,  60, 0.26 } },
      { 110, { 231,  76,  60, 0.00 } },
      { 140, { 255, 209, 102, 0.28 } },
      { 170, { 255, 209, 102, 0.00 } },
      { 210, { 231,  76,  60, 0.26 } },
      { 240, { 231,  76,  60, 0.00 } },
      { 280, { 255, 209, 102, 0.28 } },
      { 320, { 255, 209, 102, 0.00 } },
      { 345, { 231,  76,  60, 0.26 } },
      { 360, { 231,  76,  60, 0.00 } },
    },
    inner = {
      {   0, { 255, 209, 102, 0.00 } },
      {  30, { 255, 209, 102, 0.40 } },
      {  70, { 255, 209, 102, 0.00 } },
      { 120, { 241, 196,  15, 0.40 } },
      { 160, { 241, 196,  15, 0.00 } },
      { 210, { 231,  76,  60, 0.35 } },
      { 260, { 231,  76,  60, 0.00 } },
      { 310, { 255, 209, 102, 0.40 } },
      { 360, { 255, 209, 102, 0.00 } },
    },
  },
  LEGENDARY_ALTAR = {
    outer = {
      {   0, { 255,  56,  56, 0.00 } },
      {  25, { 255,  56,  56, 0.35 } },
      {  50, { 255,  56,  56, 0.00 } },
      {  80, { 231,  76,  60, 0.32 } },
      { 110, { 231,  76,  60, 0.00 } },
      { 140, { 255,  56,  56, 0.35 } },
      { 170, { 255,  56,  56, 0.00 } },
      { 210, { 231,  76,  60, 0.32 } },
      { 240, { 231,  76,  60, 0.00 } },
      { 280, { 255,  56,  56, 0.35 } },
      { 320, { 255,  56,  56, 0.00 } },
      { 345, { 231,  76,  60, 0.32 } },
      { 360, { 231,  76,  60, 0.00 } },
    },
    inner = {
      {   0, { 255,  71,  87, 0.00 } },
      {  30, { 255,  71,  87, 0.45 } },
      {  70, { 255,  71,  87, 0.00 } },
      { 120, { 255,  56,  56, 0.45 } },
      { 160, { 255,  56,  56, 0.00 } },
      { 210, { 231,  76,  60, 0.40 } },
      { 260, { 231,  76,  60, 0.00 } },
      { 310, { 255,  71,  87, 0.45 } },
      { 360, { 255,  71,  87, 0.00 } },
    },
  },
}

-- CSS grayscale(0.7) helper for disabled/revealing CTA button
local function desaturateColor(col, amount)
  local amt = amount or 0.7
  local lum = col[1] * 0.2126 + col[2] * 0.7152 + col[3] * 0.0722
  return {
    col[1] + (lum - col[1]) * amt,
    col[2] + (lum - col[2]) * amt,
    col[3] + (lum - col[3]) * amt,
    col[4] or 1,
  }
end

local TIER_THEMES = {
  MINI_BOSS = {
    backdrop      = "chest_miniboss",
    eyebrowKey    = "match.chest.miniEyebrow",
    titleKey      = "match.chest.mini",
    subKey        = "match.chest.miniSub",
    eyebrowCol    = rgba(0, 245, 212, 1),
    eyebrowGlow   = rgba(0, 245, 212, 0.50),
    eyebrowLine   = rgba(0, 245, 212, 0.50),
    titleGlowA    = rgba(0, 245, 212, 0.70),
    titleGlowB    = rgba(9, 132, 227, 0.50),
    ambientStops  = vg.compileStops({
      { 0.00, rgba(0, 245, 212, 0.35) },
      { 0.50, rgba(9, 132, 227, 0.20) },
      { 0.75, rgba(9, 132, 227, 0.00) },
      { 1.00, rgba(9, 132, 227, 0.00) },
    }),
    lidStops      = vg.compileStops({
      { 0.0, rgba(16, 48, 74, 1) },
      { 1.0, rgba(8, 26, 44, 1) },
    }),
    lidBorder     = rgba(0, 245, 212, 1),
    lidBorderW    = 1.8,
    lidGlow       = rgba(0, 245, 212, 0.40),
    lidSpecAlpha  = 0.30,
    baseStops     = vg.compileStops({
      { 0.0, rgba(9, 28, 48, 1) },
      { 1.0, rgba(5, 13, 24, 1) },
    }),
    baseBorder    = rgba(9, 132, 227, 1),
    baseBorderW   = 1.8,
    baseInset     = rgba(0, 245, 212, 0.25),
    lockBg        = rgba(4, 9, 20, 1),
    lockBorder    = rgba(0, 245, 212, 1),
    lockBorderW   = 1.5,
    lockGlow      = rgba(0, 245, 212, 0.50),
    gemCol        = rgba(0, 245, 212, 1),
    gemHaloA      = rgba(0, 245, 212, 0.65),
    gemHaloB      = rgba(0, 245, 212, 0.00),
    gemPulsePeriod = 0,
    gleamStops    = vg.compileStops({
      { 0.00, rgba(255, 255, 255, 0.95) },
      { 0.45, rgba(0, 245, 212, 0.80) },
      { 0.85, rgba(0, 245, 212, 0.00) },
      { 1.00, rgba(0, 245, 212, 0.00) },
    }),
    ctaStops      = vg.compileStops({
      { 0.00, rgba(0, 245, 212, 1) },
      { 0.60, rgba(9, 132, 227, 1) },
      { 1.00, rgba(0, 206, 201, 1) },
    }),
    ctaDisStops   = vg.compileStops({
      { 0.00, desaturateColor(rgba(0, 245, 212, 1), 0.7) },
      { 0.60, desaturateColor(rgba(9, 132, 227, 1), 0.7) },
      { 1.00, desaturateColor(rgba(0, 206, 201, 1), 0.7) },
    }),
    ctaBorder     = rgba(0, 245, 212, 1),
    ctaDisBorder  = desaturateColor(rgba(0, 245, 212, 1), 0.7),
    ctaText       = rgba(4, 5, 8, 1),
    ctaHotkey     = rgba(4, 5, 8, 0.80),
    ctaGlow       = rgba(0, 245, 212, 0.38),
    ctaGlowHover  = rgba(0, 245, 212, 0.60),
    ctaInsetAlpha = 0.60,
    isMini        = true,
  },
  BOSS = {
    backdrop      = "chest_boss",
    eyebrowKey    = "match.chest.bossEyebrow",
    titleKey      = "match.chest.boss",
    subKey        = "match.chest.bossSub",
    eyebrowCol    = rgba(255, 209, 102, 1),
    eyebrowGlow   = rgba(255, 209, 102, 0.50),
    eyebrowLine   = rgba(255, 209, 102, 0.55),
    titleGlowA    = rgba(241, 196, 15, 0.75),
    titleGlowB    = rgba(231, 76, 60, 0.55),
    ambientStops  = vg.compileStops({
      { 0.00, rgba(255, 209, 102, 0.45) },
      { 0.50, rgba(231, 76, 60, 0.25) },
      { 0.75, rgba(231, 76, 60, 0.00) },
      { 1.00, rgba(231, 76, 60, 0.00) },
    }),
    lidStops      = vg.compileStops({
      { 0.0, rgba(89, 37, 18, 1) },
      { 1.0, rgba(46, 15, 6, 1) },
    }),
    lidBorder     = rgba(255, 209, 102, 1),
    lidBorderW    = 2.0,
    lidGlow       = rgba(255, 209, 102, 0.50),
    lidSpecAlpha  = 0.40,
    baseStops     = vg.compileStops({
      { 0.0, rgba(56, 18, 6, 1) },
      { 1.0, rgba(23, 4, 2, 1) },
    }),
    baseBorder    = rgba(231, 76, 60, 1),
    baseBorderW   = 2.0,
    baseInset     = rgba(255, 209, 102, 0.35),
    lockBg        = rgba(20, 4, 2, 1),
    lockBorder    = rgba(255, 209, 102, 1),
    lockBorderW   = 1.8,
    lockGlow      = rgba(241, 196, 15, 0.60),
    gemCol        = rgba(255, 71, 87, 1),
    gemHaloA      = rgba(255, 71, 87, 0.75),
    gemHaloB      = rgba(255, 209, 102, 0.00),
    gemPulsePeriod = 2.4,
    gleamStops    = vg.compileStops({
      { 0.00, rgba(255, 255, 255, 0.95) },
      { 0.45, rgba(255, 215, 0, 0.70) },
      { 0.85, rgba(255, 215, 0, 0.00) },
      { 1.00, rgba(255, 215, 0, 0.00) },
    }),
    ctaStops      = vg.compileStops({
      { 0.00, rgba(255, 209, 102, 1) },
      { 0.60, rgba(230, 126, 34, 1) },
      { 1.00, rgba(211, 84, 0, 1) },
    }),
    ctaDisStops   = vg.compileStops({
      { 0.00, desaturateColor(rgba(255, 209, 102, 1), 0.7) },
      { 0.60, desaturateColor(rgba(230, 126, 34, 1), 0.7) },
      { 1.00, desaturateColor(rgba(211, 84, 0, 1), 0.7) },
    }),
    ctaBorder     = rgba(255, 209, 102, 1),
    ctaDisBorder  = desaturateColor(rgba(255, 209, 102, 1), 0.7),
    ctaText       = rgba(4, 5, 8, 1),
    ctaHotkey     = rgba(4, 5, 8, 0.80),
    ctaGlow       = rgba(241, 196, 15, 0.42),
    ctaGlowHover  = rgba(241, 196, 15, 0.65),
    ctaInsetAlpha = 0.60,
    isMini        = false,
  },
  LEGENDARY_ALTAR = {
    backdrop      = "chest_altar",
    eyebrowKey    = "match.chest.altarEyebrow",
    titleKey      = "match.chest.altar",
    subKey        = "match.chest.altarSub",
    eyebrowCol    = rgba(255, 56, 56, 1),
    eyebrowGlow   = rgba(255, 56, 56, 0.60),
    eyebrowLine   = rgba(255, 56, 56, 0.65),
    titleGlowA    = rgba(255, 56, 56, 0.85),
    titleGlowB    = rgba(192, 57, 43, 0.65),
    ambientStops  = vg.compileStops({
      { 0.00, rgba(255, 56, 56, 0.55) },
      { 0.50, rgba(192, 57, 43, 0.30) },
      { 0.75, rgba(192, 57, 43, 0.00) },
      { 1.00, rgba(192, 57, 43, 0.00) },
    }),
    lidStops      = vg.compileStops({
      { 0.0, rgba(77, 16, 26, 1) },
      { 1.0, rgba(32, 5, 11, 1) },
    }),
    lidBorder     = rgba(255, 56, 56, 1),
    lidBorderW    = 2.0,
    lidGlow       = rgba(255, 56, 56, 0.65),
    lidSpecAlpha  = 0.45,
    baseStops     = vg.compileStops({
      { 0.0, rgba(44, 8, 16, 1) },
      { 1.0, rgba(19, 3, 6, 1) },
    }),
    baseBorder    = rgba(255, 56, 56, 1),
    baseBorderW   = 2.0,
    baseInset     = rgba(255, 56, 56, 0.45),
    lockBg        = rgba(21, 3, 6, 1),
    lockBorder    = rgba(255, 56, 56, 1),
    lockBorderW   = 1.8,
    lockGlow      = rgba(255, 56, 56, 0.70),
    gemCol        = rgba(255, 23, 68, 1),
    gemHaloA      = rgba(255, 23, 68, 0.80),
    gemHaloB      = rgba(255, 82, 82, 0.00),
    gemPulsePeriod = 1.8,
    gleamStops    = vg.compileStops({
      { 0.00, rgba(255, 255, 255, 0.95) },
      { 0.45, rgba(255, 56, 56, 0.80) },
      { 0.85, rgba(255, 56, 56, 0.00) },
      { 1.00, rgba(255, 56, 56, 0.00) },
    }),
    ctaStops      = vg.compileStops({
      { 0.00, rgba(255, 71, 87, 1) },
      { 0.60, rgba(192, 57, 43, 1) },
      { 1.00, rgba(116, 11, 23, 1) },
    }),
    ctaDisStops   = vg.compileStops({
      { 0.00, desaturateColor(rgba(255, 71, 87, 1), 0.7) },
      { 0.60, desaturateColor(rgba(192, 57, 43, 1), 0.7) },
      { 1.00, desaturateColor(rgba(116, 11, 23, 1), 0.7) },
    }),
    ctaBorder     = rgba(255, 107, 129, 1),
    ctaDisBorder  = desaturateColor(rgba(255, 107, 129, 1), 0.7),
    ctaText       = rgba(255, 255, 255, 1),
    ctaHotkey     = rgba(255, 255, 255, 0.84),
    ctaGlow       = rgba(255, 56, 56, 0.50),
    ctaGlowHover  = rgba(255, 56, 56, 0.72),
    ctaInsetAlpha = 0.40,
    isMini        = false,
  },
}

-- Precompiled card & pill gradients (zero GC)
local NORMAL_CARD_STOPS = vg.compileStops({
  { 0.0, rgba(20, 26, 42, 0.85) },
  { 1.0, rgba(12, 16, 26, 0.94) },
})
local LEG_CARD_STOPS = vg.compileStops({
  { 0.0, rgba(241, 196, 15, 0.22) },
  { 1.0, rgba(26, 18, 36, 0.95) },
})
local LEG_PILL_STOPS = vg.compileStops({
  { 0.0, rgba(255, 209, 102, 1) },
  { 1.0, rgba(230, 126, 34, 1) },
})
local SHIMMER_STOPS = vg.compileStops({
  { 0.0, { 1, 1, 1, 0.0 } },
  { 0.5, { 1, 1, 1, 0.42 } },
  { 1.0, { 1, 1, 1, 0.0 } },
})
local EYE_LINE_LEFT_STOPS = {}
local EYE_LINE_RIGHT_STOPS = {}
for key, th in pairs(TIER_THEMES) do
  local ec = th.eyebrowLine
  EYE_LINE_LEFT_STOPS[key] = vg.compileStops({
    { 0.0, { ec[1], ec[2], ec[3], 0.0 } },
    { 0.5, { ec[1], ec[2], ec[3], ec[4] } },
    { 1.0, { ec[1], ec[2], ec[3], 0.0 } },
  })
  EYE_LINE_RIGHT_STOPS[key] = EYE_LINE_LEFT_STOPS[key]
end

-- Reusable gradient descriptors (ALWAYS keep r0 = 0, r1 = 0 for linear!)
local _linGrad = { type = 1, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 0, stopCount = 2, stops = nil, colors = nil, stopsId = 0 }
local _radGrad = { type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1, stopCount = 2, stops = nil, colors = nil, stopsId = 0 }

local function setLinGrad(x0, y0, x1, y1, comp)
  _linGrad.type = 1
  _linGrad.x0 = x0; _linGrad.y0 = y0; _linGrad.r0 = 0
  _linGrad.x1 = x1; _linGrad.y1 = y1; _linGrad.r1 = 0
  _linGrad.stopCount = comp.stopCount
  _linGrad.stops = comp.stops
  _linGrad.colors = comp.colors
  _linGrad.stopsId = comp.stopsId
  vg.setFillGradient(_linGrad)
end

local function setRadGrad(x0, y0, r1, comp)
  _radGrad.type = 2
  _radGrad.x0 = x0; _radGrad.y0 = y0; _radGrad.r0 = 0
  _radGrad.x1 = x0; _radGrad.y1 = y0; _radGrad.r1 = max(0.001, r1)
  _radGrad.stopCount = comp.stopCount
  _radGrad.stops = comp.stops
  _radGrad.colors = comp.colors
  _radGrad.stopsId = comp.stopsId
  vg.setFillGradient(_radGrad)
end

-- Reusable custom rounded-rect path (tl, tr, br, bl) via native vg.roundRectPath
local function pathRoundRectCustom(x, y, w, h, tl, tr, br, bl)
  vg.beginPath()
  vg.roundRectPath(x, y, w, h, { tl, tr, br, bl })
end

-- Open-top U-shaped border path (matches CSS border-top: none on .relic-base-graphic)
local function pathOpenTopBase(x, y, w, h, r)
  vg.beginPath()
  vg.moveTo(x, y)
  vg.lineTo(x, y + h - r)
  vg.quadraticCurveTo(x, y + h, x + r, y + h, 8)
  vg.lineTo(x + w - r, y + h)
  vg.quadraticCurveTo(x + w, y + h, x + w, y + h - r, 8)
  vg.lineTo(x + w, y)
end

-- Lazy smooth CSS conic-gradient LUT shader + unit quad mesh (zero canvas switching!)
local _conicShader = nil
local _conicShaderTried = false
local _conicMesh = nil
local _conicLuts = {}

local CONIC_SHADER_SRC = [[
extern Image lut;
extern float angleOffset;
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
  vec2 p = uv - vec2(0.5);
  float r = length(p);
  float mask = 1.0 - smoothstep(0.492, 0.500, r);
  float a = atan(p.x, -p.y);
  float u = fract(a / 6.28318530718 - angleOffset);
  vec4 c = Texel(lut, vec2(u, 0.5));
  return vec4(c.rgb, c.a * mask) * color;
}
]]

local function ensureConicResources()
  if _conicShaderTried then return _conicShader, _conicMesh end
  _conicShaderTried = true
  if not love or not love.image or not lg.newShader or not lg.newMesh then
    return nil, nil
  end
  local okS, sh = pcall(lg.newShader, CONIC_SHADER_SRC)
  if not okS or not sh then
    _conicShader = nil
    return nil, nil
  end
  local okM, mesh = pcall(lg.newMesh, {
    { -0.5, -0.5, 0, 0, 1, 1, 1, 1 },
    {  0.5, -0.5, 1, 0, 1, 1, 1, 1 },
    {  0.5,  0.5, 1, 1, 1, 1, 1, 1 },
    { -0.5,  0.5, 0, 1, 1, 1, 1, 1 },
  }, "fan", "static")
  if not okM or not mesh then
    _conicShader = nil
    return nil, nil
  end
  _conicShader = sh
  _conicMesh = mesh
  return sh, mesh
end

local function sampleConicStops(stops, deg)
  local n = #stops
  local i = 1
  while i < n and deg > stops[i + 1][1] do
    i = i + 1
  end
  local s0 = stops[i]
  local s1 = stops[min(n, i + 1)]
  local span = s1[1] - s0[1]
  local f = (span > 0.0001) and max(0, min(1, (deg - s0[1]) / span)) or 0
  local c0, c1 = s0[2], s1[2]
  local a0, a1 = c0[4], c1[4]
  -- Interpolate in premultiplied alpha space so fades to transparent stay vibrant
  local pr = (c0[1] / 255) * a0 * (1 - f) + (c1[1] / 255) * a1 * f
  local pg = (c0[2] / 255) * a0 * (1 - f) + (c1[2] / 255) * a1 * f
  local pb = (c0[3] / 255) * a0 * (1 - f) + (c1[3] / 255) * a1 * f
  local a = a0 * (1 - f) + a1 * f
  if a > 0.0001 then
    return pr / a, pg / a, pb / a, a
  else
    -- Copy nearest non-zero stop RGB so linear filtering never blends black
    local ref = (a0 >= a1) and c0 or c1
    return ref[1] / 255, ref[2] / 255, ref[3] / 255, 0
  end
end

local function getConicLut(tier, layer)
  local key = tier .. "_" .. layer
  local img = _conicLuts[key]
  if img then return img end
  local stopsTbl = CONIC_STOPS[tier] or CONIC_STOPS.BOSS
  local stops = stopsTbl[layer]
  local w = 360
  local data = love.image.newImageData(w, 1)
  for x = 0, w - 1 do
    local deg = (x / w) * 360
    local r, g, b, a = sampleConicStops(stops, deg)
    data:setPixel(x, 0, r, g, b, a)
  end
  img = lg.newImage(data)
  img:setWrap("repeat", "clamp")
  img:setFilter("linear", "linear")
  data:release()
  _conicLuts[key] = img
  return img
end

local function drawConicFallback(cx, cy, diameter, tier, layer, angleOffset, alpha)
  local stopsTbl = CONIC_STOPS[tier] or CONIC_STOPS.BOSS
  local stops = stopsTbl[layer]
  local radius = diameter * 0.5
  local segs = 72
  local rotRad = angleOffset * TAU
  for i = 0, segs - 1 do
    local deg = ((i + 0.5) / segs) * 360
    local r, g, b, a = sampleConicStops(stops, deg)
    if a > 0.004 then
      local a0 = (i / segs) * TAU + rotRad - pi * 0.5
      local a1 = ((i + 1) / segs) * TAU + rotRad - pi * 0.5
      lg.setColor(r, g, b, a * alpha)
      lg.arc("fill", "pie", cx, cy, radius, a0, a1, 2)
    end
  end
end

-- Build rewards list (1:1 parity with src/ui/modals/chestModal.js:100-241)
local function buildRewards(player, playerMod, tier, progressionMod, audioMod, opts)
  if opts and opts.deterministicRewards then
    return opts.deterministicRewards, opts.transmuted == true
  end

  local rewards = {}

  -- Up to 1 ready Evolution on BOSS or LEGENDARY_ALTAR
  if tier == "BOSS" or tier == "LEGENDARY_ALTAR" then
    local ready = playerMod.getReadyEvolutions(player)
    if #ready > 0 then
      local evoId = ready[1]
      rewards[#rewards + 1] = {
        id = evoId,
        iconKey = evoId,
        title = i18n.t("evolutions." .. evoId .. ".name"),
        badge = i18n.t("match.chest.evolution"),
        subLabel = i18n.t("match.chest.power"),
        desc = i18n.t("evolutions." .. evoId .. ".description"),
        isLegendary = true,
        isEvolution = true,
        apply = function()
          playerMod.applyEvolutionById(evoId, player)
          if progressionMod and progressionMod.recordRunProgress then
            progressionMod.recordRunProgress({ evolution = true }, audioMod)
          end
        end
      }
    end
  end

  local count = (tier == "MINI_BOSS") and ((random() < 0.25) and 2 or 1) or 2
  local picked = playerMod.generateUpgradeChoices(player, count, { allowDestiny = false, excludeHeal = (tier == "LEGENDARY_ALTAR") })
  for _, c in ipairs(picked) do
    local cid = c.id
    local pres = upgradePresentation.getUpgradePresentation(cid, player)
    local deltaLines = {}
    for _, eff in ipairs(pres.effects or {}) do
      if eff.text and eff.text ~= "" then
        deltaLines[#deltaLines + 1] = eff.text
      end
    end
    rewards[#rewards + 1] = {
      id = cid,
      iconKey = cid,
      title = i18n.t("upgrades." .. cid .. ".title"),
      badge = i18n.t("upgrades." .. cid .. ".badge"),
      deltaLines = deltaLines,
      desc = i18n.t("upgrades." .. cid .. ".description"),
      isLegendary = false,
      hasLiveDelta = (#deltaLines > 0),
      apply = function()
        playerMod.applyUpgradeEffect(cid, player)
      end
    }
  end

  -- LEGENDARY_ALTAR bonus ancestral tribute
  if tier == "LEGENDARY_ALTAR" then
    local tributeGold = floor(40 * (player.goldMultiplier or 1.0) + 0.5)
    rewards[#rewards + 1] = {
      id = "blood_tribute",
      iconKey = "blood_tribute",
      title = i18n.t("match.chest.tribute"),
      badge = i18n.t("match.chest.bloodGift"),
      deltaLines = { i18n.t("match.chest.tributeStat") },
      desc = i18n.t("match.chest.tributeDesc", { gold = tributeGold }),
      isLegendary = true,
      hasLiveDelta = true,
      apply = function(world)
        player.hp = player.maxHp
        if world then world.goldEarned = (world.goldEarned or 0) + tributeGold end
      end
    }
  elseif #rewards == 0 then
    local fg = floor(25 * (player.goldMultiplier or 1.0) + 0.5)
    rewards[#rewards + 1] = {
      id = "blessing",
      iconKey = "blessing",
      title = i18n.t("match.chest.fortune"),
      badge = i18n.t("match.chest.fortuneBadge"),
      deltaLines = { i18n.t("match.chest.fortuneStat") },
      desc = i18n.t("match.chest.fortuneDesc", { gold = fg }),
      isLegendary = false,
      hasLiveDelta = true,
      apply = function(world)
        player.hp = min(player.maxHp, player.hp + 100)
        if world then world.goldEarned = (world.goldEarned or 0) + fg end
      end
    }
  end

  -- Cosmic Transmutation Keystone (isLegendary = false matching chestModal.js:217,230)
  local transmuteTriggered = false
  if (player.doubleChestChance or 0) > 0 and random() < player.doubleChestChance then
    transmuteTriggered = true
    local extra = playerMod.generateUpgradeChoices(player, 1, { allowDestiny = false, excludeHeal = true })
    if extra[1] then
      local cid = extra[1].id
      local bonusGold = floor(25 * (player.goldMultiplier or 1.0) + 0.5)
      rewards[#rewards + 1] = {
        id = cid,
        iconKey = cid,
        title = i18n.t("upgrades." .. cid .. ".title"),
        badge = i18n.t("match.chest.astral"),
        deltaLines = { "+" .. bonusGold .. " Ouro" },
        desc = i18n.t("upgrades." .. cid .. ".description"),
        isLegendary = false,
        hasLiveDelta = true,
        apply = function(world)
          playerMod.applyUpgradeEffect(cid, player)
          if world then world.goldEarned = (world.goldEarned or 0) + bonusGold end
        end
      }
    else
      local bonusSouls = floor(40 * (player.goldMultiplier or 1.0) + 0.5)
      rewards[#rewards + 1] = {
        id = "soul_transmutation",
        iconKey = "soul_transmutation",
        title = i18n.t("match.chest.souls"),
        badge = i18n.t("match.chest.astral"),
        deltaLines = { i18n.t("match.chest.soulsStat") },
        desc = i18n.t("match.chest.soulsDesc", { gold = bonusSouls }),
        isLegendary = false,
        hasLiveDelta = true,
        apply = function(world)
          if world then world.goldEarned = (world.goldEarned or 0) + bonusSouls end
        end
      }
    end
  end

  return rewards, transmuteTriggered
end

local function finishClose(world, state, audioMod, cam)
  if state.tier == "BOSS" and state.onBossChestCollected then
    state.onBossChestCollected(world, state.worldMod)
    if cam and cam.triggerShake then cam.triggerShake(8) end
    if audioMod and audioMod.play then audioMod.play("level", 0.9, { noJitter = true }) end
  end
  world.chestModal = nil
  world.postScreenSlowMoTimer = 18
end

function M.open(world, player, playerMod, tier, audioMod, cam, progressionMod, onBossChestCollected, worldMod, opts)
  if not world or world.chestModal then return end
  tier = (tier == "BOSS" or tier == "LEGENDARY_ALTAR") and tier or "MINI_BOSS"

  local rewards, transmuted = buildRewards(player, playerMod, tier, progressionMod, audioMod, opts)
  if not (opts and opts.skipStats) and progressionMod and progressionMod.recordRunProgress then
    progressionMod.recordRunProgress({ chestOpened = true }, audioMod)
  end
  if audioMod and audioMod.play then
    audioMod.play("chest_fanfare", 1.0, { noJitter = true })
  end

  world.chestModal = {
    tier = tier,
    t = 0,
    openAnim = 0,
    opened = false,
    revealedCount = 0,
    revealTimes = {},
    nextRevealAt = 0.42,
    allRevealed = false,
    closing = false,
    closeTimer = 0,
    closeAudio = nil,
    closeCam = nil,
    transmuted = transmuted,
    rewards = rewards,
    onBossChestCollected = onBossChestCollected,
    worldMod = worldMod,
  }
end

function M.setDeterministicTime(world, t, revealedCount, allRevealed, lockRevealing)
  local state = world and world.chestModal
  if not state then return end
  state.t = t or 1.4
  state.opened = state.t >= 0.42
  state.openAnim = state.opened and min(1, (state.t - 0.42) / 0.65) or 0
  state.closing = false
  state.closeTimer = 0
  if revealedCount ~= nil then
    state.revealedCount = min(#state.rewards, max(0, revealedCount))
  end
  state.revealTimes = state.revealTimes or {}
  for i = 1, state.revealedCount do
    state.revealTimes[i] = state.t - 1.0
  end
  if allRevealed ~= nil then
    state.allRevealed = allRevealed
  else
    state.allRevealed = (state.revealedCount >= #state.rewards)
  end
  state.lockRevealingPreview = (lockRevealing == true)
end

local function revealNext(world, state, audioMod, cam)
  local idx = state.revealedCount + 1
  local rw = state.rewards[idx]
  if not rw then
    state.allRevealed = true
    return
  end
  state.revealedCount = idx
  state.revealTimes = state.revealTimes or {}
  state.revealTimes[idx] = state.t
  if rw.apply then rw.apply(world) end
  if rw.isLegendary then
    if audioMod and audioMod.play then audioMod.play("evolution", 1.0, { noJitter = true }) end
    if cam and cam.triggerShake then cam.triggerShake(14) end
    state.nextRevealAt = state.t + 0.50
  else
    if audioMod and audioMod.play then audioMod.play("card_hover", 0.9, { noJitter = true }) end
    state.nextRevealAt = state.t + 0.34
  end
  if state.revealedCount >= #state.rewards then
    state.allRevealed = true
  end
end

function M.fastForwardOrClaim(world, audioMod, cam, opts)
  local state = world and world.chestModal
  if not state or state.closing then return end
  if not state.allRevealed then
    state.opened = true
    state.openAnim = 1
    state.revealTimes = state.revealTimes or {}
    local instant = opts and opts.instant
    while state.revealedCount < #state.rewards do
      local idx = state.revealedCount + 1
      state.revealedCount = idx
      state.revealTimes[idx] = instant and (state.t - 1.0) or state.t
      if state.rewards[idx] and state.rewards[idx].apply then
        state.rewards[idx].apply(world)
      end
    end
    state.allRevealed = true
    if audioMod and audioMod.play then audioMod.play("card_hover", 0.9, { noJitter = true }) end
    if cam and cam.triggerShake then cam.triggerShake(state.tier == "MINI_BOSS" and 4 or 8) end
    return
  end

  if opts and opts.immediate then
    finishClose(world, state, audioMod, cam)
    return
  end
  state.closing = true
  state.closeTimer = 0
  state.closeAudio = audioMod
  state.closeCam = cam
end

function M.update(world, dt, audioMod, cam)
  local state = world and world.chestModal
  if not state then return end
  local d = dt or 0.016
  if state.closing then
    state.closeTimer = (state.closeTimer or 0) + d
    if state.closeTimer >= 0.22 then
      finishClose(world, state, audioMod or state.closeAudio, cam or state.closeCam)
    end
    return
  end
  state.t = state.t + d
  if not state.opened and state.t >= 0.42 then
    state.opened = true
    if cam and cam.triggerShake then cam.triggerShake(state.tier == "MINI_BOSS" and 6 or 10) end
  end
  if state.opened then
    state.openAnim = min(1, (state.openAnim or 0) + d / 0.65)
  end
  if state.opened and not state.allRevealed and not state.lockRevealingPreview and state.t >= state.nextRevealAt then
    revealNext(world, state, audioMod, cam)
  end
end

-- Exact dual counter-rotating CSS conic-gradient god-rays + breathing ambient glow
local function drawGodRaysAndGlow(cx, cy, tier, th, isMobile, t, modalAlpha)
  local outerDia = isMobile and 200 or 260
  local innerDia = isMobile and 150 or 190
  local outerScale = 1.0 - 0.05 * cos(t * TAU / 20.0)
  local innerScale = 1.0 + 0.05 * cos(t * TAU / 13.0)
  local outerAngle = t / 20.0
  local innerAngle = 0.5 - t / 13.0
  local outerA = 0.55 * modalAlpha
  local innerA = 0.75 * modalAlpha

  -- 1) Conic god-ray discs (shader + premultiplied LUT, fallback to pie fan)
  local sh, mesh = ensureConicResources()
  if sh and mesh then
    local prevShader = lg.getShader()
    local prevBlend, prevAlphaMode = lg.getBlendMode()
    lg.setBlendMode("alpha", "alphamultiply")
    lg.setShader(sh)

    sh:send("lut", getConicLut(tier, "outer"))
    sh:send("angleOffset", outerAngle)
    lg.setColor(1, 1, 1, outerA)
    local oSz = outerDia * outerScale
    lg.draw(mesh, cx, cy, 0, oSz, oSz)

    sh:send("lut", getConicLut(tier, "inner"))
    sh:send("angleOffset", innerAngle)
    lg.setColor(1, 1, 1, innerA)
    local iSz = innerDia * innerScale
    lg.draw(mesh, cx, cy, 0, iSz, iSz)

    lg.setShader(prevShader)
    lg.setBlendMode(prevBlend, prevAlphaMode)
    lg.setColor(1, 1, 1, 1)
  else
    drawConicFallback(cx, cy, outerDia * outerScale, tier, "outer", outerAngle, outerA)
    drawConicFallback(cx, cy, innerDia * innerScale, tier, "inner", innerAngle, innerA)
  end

  -- 2) Soft radial breathing ambient glow (.chest-ambient-glow)
  local glowPhase = 0.5 - 0.5 * cos(t * pi / 2.8)
  local glowScale = 0.90 + 0.28 * glowPhase
  local glowAlpha = (0.50 + 0.40 * glowPhase) * modalAlpha
  local gw = (isMobile and 170 or 210) * glowScale
  local gh = (isMobile and 126 or 150) * glowScale
  local gAspect = gh / gw

  vg.push()
  vg.setIdentity()
  vg.setAlpha(glowAlpha)
  vg.translate(cx, cy)
  vg.scale(1, gAspect)
  setRadGrad(0, 0, gw * 0.5, th.ambientStops)
  vg.beginPath()
  vg.ellipse(0, 0, gw * 0.5, gw * 0.5, 0, 0, TAU, false, 40)
  vg.fill()
  vg.setFillGradient(nil)
  vg.beginPath()
  vg.pop()
end

-- Exact @keyframes chestRumble (0.4s loop)
local function sampleRumble(t)
  local p = (t % 0.4) / 0.4
  if p < 0.25 then
    local f = p / 0.25
    return -2 * f, 1 * f, (-1.5 * f) * pi / 180
  elseif p < 0.5 then
    local f = (p - 0.25) / 0.25
    return -2 + 4 * f, 1 - 2 * f, (-1.5 + 3.0 * f) * pi / 180
  elseif p < 0.75 then
    local f = (p - 0.5) / 0.25
    return 2 - 3.5 * f, -1, (1.5 - 2.5 * f) * pi / 180
  else
    local f = (p - 0.75) / 0.25
    return -1.5 + 1.5 * f, -1 + 1 * f, (-1.0 + 1.0 * f) * pi / 180
  end
end

-- Exact 2.5D reliquary chest monument (chest.css:292-544)
local function drawChestMonument(cx, cy, th, isMobile, opened, openAnim, t, modalAlpha)
  local lidW = isMobile and 72 or 86
  local lidH = isMobile and 20 or 24
  local baseW = isMobile and 64 or 78
  local baseH = isMobile and 36 or 42
  local monH = isMobile and 54 or 64
  local lockW = th.isMini and (isMobile and 14 or 16) or (isMobile and 18 or 20)
  local lockH = th.isMini and (isMobile and 16 or 18) or (isMobile and 20 or 22)
  local gemR = th.isMini and (isMobile and 2.8 or 3.0) or (isMobile and 3.6 or 4.0)

  local baseTop = monH * 0.5 - baseH
  local baseLeft = -baseW * 0.5

  local rx, ry, rot = 0, 0, 0
  local ease = 0
  local levY = 0
  if opened then
    ease = modalWidgets.easeElasticLid(openAnim or 1)
    local openAge = max(0, t - 0.42)
    levY = -4 * (0.5 - 0.5 * cos(openAge * pi / 3.0))
  else
    rx, ry, rot = sampleRumble(t)
  end

  vg.push()
  vg.setIdentity()
  vg.setAlpha(modalAlpha)
  vg.translate(cx + rx, cy + ry + levY)
  if rot ~= 0 then vg.rotate(rot) end

  -- 1) Soft dark drop shadow below base
  vg.setFillColor(0, 0, 0, 0.25)
  vg.beginPath()
  vg.ellipse(0, baseTop + baseH + 8, baseW * 0.62, 9, 0, 0, TAU, false, 28)
  vg.fill()
  vg.setFillColor(0, 0, 0, 0.42)
  vg.beginPath()
  vg.ellipse(0, baseTop + baseH + 4, baseW * 0.50, 6, 0, 0, TAU, false, 24)
  vg.fill()

  -- 2) Base box fill ([2, 2, 9, 9]) + subtle inner inset glow
  setLinGrad(0, baseTop, 0, baseTop + baseH, th.baseStops)
  pathRoundRectCustom(baseLeft, baseTop, baseW, baseH, 2, 2, 9, 9)
  vg.fill()
  vg.setFillGradient(nil)

  vg.setStrokeColor(th.baseInset[1], th.baseInset[2], th.baseInset[3], th.baseInset[4] * 0.55)
  vg.setLineWidth(5)
  pathRoundRectCustom(baseLeft + 2.5, baseTop + 2.5, baseW - 5, baseH - 5, 1, 1, 7, 7)
  vg.stroke()

  -- 3) Lock mechanism (top: 4px inside base, strictly BELOW open top edge)
  local lx = -lockW * 0.5
  local ly = baseTop + 4
  -- Soft outer lock glow
  vg.setStrokeColor(th.lockGlow[1], th.lockGlow[2], th.lockGlow[3], th.lockGlow[4] * 0.35)
  vg.setLineWidth(5)
  vg.beginPath()
  vg.roundRectPath(lx - 1, ly - 1, lockW + 2, lockH + 2, 5)
  vg.stroke()
  -- Dark lock body + crisp tier border
  vg.setFillColor(th.lockBg[1], th.lockBg[2], th.lockBg[3], 1)
  vg.beginPath()
  vg.roundRectPath(lx, ly, lockW, lockH, 4)
  vg.fill()
  vg.setStrokeColor(th.lockBorder[1], th.lockBorder[2], th.lockBorder[3], 1)
  vg.setLineWidth(th.lockBorderW)
  vg.stroke()

  -- Glowing circular gem core (eyeGleamPulse for BOSS/ALTAR)
  local gcx, gcy = 0, ly + lockH * 0.5
  local gemScale, gemAlpha = 1.0, 1.0
  if th.gemPulsePeriod > 0 then
    local gp = 0.5 - 0.5 * cos(t * pi / th.gemPulsePeriod)
    gemScale = 0.85 + 0.35 * gp
    gemAlpha = 0.55 + 0.45 * gp
  end
  vg.setFillColor(th.gemHaloA[1], th.gemHaloA[2], th.gemHaloA[3], th.gemHaloA[4] * 0.40 * gemAlpha)
  vg.beginPath()
  vg.ellipse(gcx, gcy, gemR * 2.1 * gemScale, gemR * 2.1 * gemScale, 0, 0, TAU, false, 18)
  vg.fill()
  vg.setFillColor(th.gemCol[1], th.gemCol[2], th.gemCol[3], gemAlpha)
  vg.beginPath()
  vg.ellipse(gcx, gcy, gemR * gemScale, gemR * gemScale, 0, 0, TAU, false, 18)
  vg.fill()

  -- 4) Opened inner gleam (clipped strictly BELOW baseTop, z-index: 4 over lock!)
  if opened then
    local glEase = max(0, min(1, ease))
    local glPulse = 0.5 - 0.5 * cos(max(0, t - 0.42) * pi / 1.8)
    local glAlpha = (0.70 + 0.30 * glPulse) * glEase * modalAlpha
    local glSX = 0.92 + 0.16 * glPulse
    local glRX = (baseW * 0.46) * glSX
    local glRY = isMobile and 14 or 16
    local glMaxX = baseW * 0.5 - 1

    vg.push()
    vg.setIdentity()
    vg.setAlpha(glAlpha)
    vg.translate(cx + rx, cy + ry + levY)
    if rot ~= 0 then vg.rotate(rot) end
    vg.translate(0, baseTop)
    local aspect = glRY / max(1, glRX)
    vg.scale(1, aspect)
    setRadGrad(0, 0, glRX, th.gleamStops)
    -- Half-rect strictly y >= 0 so gleam NEVER spills above baseTop
    local halfW = min(glRX, glMaxX)
    vg.beginPath()
    vg.moveTo(-halfW, 0)
    vg.lineTo(halfW, 0)
    vg.lineTo(halfW, glRX)
    vg.lineTo(-halfW, glRX)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)
    vg.beginPath()
    vg.pop()
  end

  -- 5) Open-top U-shaped base border (border-top: none — NO top edge line!)
  vg.setStrokeColor(th.baseBorder[1], th.baseBorder[2], th.baseBorder[3], 1)
  vg.setLineWidth(th.baseBorderW)
  pathOpenTopBase(baseLeft, baseTop, baseW, baseH, 9)
  vg.stroke()

  -- 6) Articulated Lid (hinged at bottom center: transform-origin 50% 100%)
  local lidHingeY = baseTop + 2
  local lidLift = -16 * ease
  local lidScale = 1.0 + 0.06 * ease
  local lidScaleY = (1.0 - 0.3572 * max(0, min(1.2, ease))) * lidScale

  vg.translate(0, lidHingeY + lidLift)
  vg.scale(lidScale, max(0.35, lidScaleY))

  local lidLeft = -lidW * 0.5
  local lidTop = -lidH

  -- Soft outer lid glow (matching box-shadow: 0 0 18px)
  vg.setLineJoin("round")
  vg.setStrokeColor(th.lidGlow[1], th.lidGlow[2], th.lidGlow[3], th.lidGlow[4] * 0.35)
  vg.setLineWidth(6)
  pathRoundRectCustom(lidLeft - 1, lidTop - 1, lidW + 2, lidH + 2, 11, 11, 4, 4)
  vg.stroke()

  -- Lid fill vertical gradient ([10, 10, 3, 3])
  setLinGrad(0, lidTop, 0, 0, th.lidStops)
  pathRoundRectCustom(lidLeft, lidTop, lidW, lidH, 10, 10, 3, 3)
  vg.fill()
  vg.setFillGradient(nil)

  -- Subtle 1px top inner specular highlight (strictly inside border)
  vg.setStrokeColor(1, 1, 1, th.lidSpecAlpha)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(lidLeft + 10, lidTop + 2.2)
  vg.lineTo(lidLeft + lidW - 10, lidTop + 2.2)
  vg.stroke()

  -- Lid crisp closed border
  vg.setStrokeColor(th.lidBorder[1], th.lidBorder[2], th.lidBorder[3], 1)
  vg.setLineWidth(th.lidBorderW)
  pathRoundRectCustom(lidLeft, lidTop, lidW, lidH, 10, 10, 3, 3)
  vg.stroke()
  -- Ensure top rim stays crisp and continuous across anisotropic lid scale
  vg.setLineCap("round")
  vg.beginPath()
  vg.moveTo(lidLeft + 10, lidTop)
  vg.lineTo(lidLeft + lidW - 10, lidTop)
  vg.stroke()

  vg.beginPath()
  vg.pop()
end

-- Helper: tracked text width + word wrapping for monumental title
local function measureTracked(font, str, tracking)
  if not str or str == "" then return 0 end
  if tracking <= 0.01 then return font:getWidth(str) end
  local w = 0
  local n = 0
  local ok = pcall(function()
    for _, cp in utf8.codes(str) do
      local ch = utf8.char(cp)
      w = w + font:getWidth(ch)
      n = n + 1
    end
  end)
  if not ok or n == 0 then return font:getWidth(str) end
  return w + max(0, n - 1) * tracking
end

local function wrapTrackedLines(font, str, maxW, tracking)
  local lines = {}
  local cur = ""
  for word in tostring(str or ""):gmatch("%S+") do
    local cand = (cur == "") and word or (cur .. " " .. word)
    if cur ~= "" and measureTracked(font, cand, tracking) > maxW then
      lines[#lines + 1] = cur
      cur = word
    else
      cur = cand
    end
  end
  if cur ~= "" then lines[#lines + 1] = cur end
  if #lines == 0 then lines[1] = "" end
  return lines
end

local function printTrackedCentered(font, str, cx, y, tracking, col)
  lg.setFont(font)
  lg.setColor(col[1], col[2], col[3], col[4] or 1)
  if tracking <= 0.01 then
    local tw = font:getWidth(str)
    lg.print(str, cx - tw * 0.5, y)
    return
  end
  local totalW = measureTracked(font, str, tracking)
  local x = cx - totalW * 0.5
  for _, cp in utf8.codes(str) do
    local ch = utf8.char(cp)
    lg.print(ch, x, y)
    x = x + font:getWidth(ch) + tracking
  end
end

-- Draw custom eyebrow: thin fading 1px lines left & right + tracked uppercase text
local function drawChestEyebrow(tier, th, text, cx, y, maxW, isMobile, modalAlpha)
  local f = theme.font("cinzel", isMobile and 9.5 or 11, 800)
  local tracking = isMobile and 1.6 or 2.4
  local textW = measureTracked(f, text, tracking)
  local gap = 10
  local lineW = max(16, (maxW - textW - gap * 2) * 0.5)
  local lineY = y + f:getHeight() * 0.5
  local comp = EYE_LINE_LEFT_STOPS[tier] or EYE_LINE_LEFT_STOPS.BOSS

  vg.push()
  vg.setIdentity()
  vg.setAlpha(modalAlpha)
  setLinGrad(cx - textW * 0.5 - gap - lineW, lineY, cx - textW * 0.5 - gap, lineY, comp)
  vg.fillRect(cx - textW * 0.5 - gap - lineW, lineY, lineW, 1)
  setLinGrad(cx + textW * 0.5 + gap, lineY, cx + textW * 0.5 + gap + lineW, lineY, comp)
  vg.fillRect(cx + textW * 0.5 + gap, lineY, lineW, 1)
  vg.setFillGradient(nil)
  vg.beginPath()
  vg.pop()

  local eg = th.eyebrowGlow
  printTrackedCentered(f, text, cx, y, tracking, { eg[1], eg[2], eg[3], eg[4] * 0.45 * modalAlpha })
  local ec = th.eyebrowCol
  printTrackedCentered(f, text, cx, y, tracking, { ec[1], ec[2], ec[3], modalAlpha })
  return f:getHeight()
end

-- Pre-measure a reward card height so the stage stays vertically centered with zero jump
local function measureCard(rw, listW, titleFont, badgeFont, statFont, descFont, pillFont)
  local isLeg = (rw.isLegendary == true)
  local txOff = 14 + 38 + 12 -- padX(14) + icon(38) + gap(12)
  local tw = listW - txOff - 14
  local dLines = rw.deltaLines or {}
  if not rw.deltaLines and rw.hasLiveDelta and rw.desc and rw.desc ~= "" then
    dLines = { rw.desc }
  end
  local descStr = tostring(rw.desc or "")
  local descLines = {}
  if descStr ~= "" then
    local _, wrapped = descFont:getWrap(descStr, tw)
    local n = min(3, #wrapped)
    for i = 1, n do descLines[i] = wrapped[i] end
  end

  local contentH = 0
  if isLeg then
    contentH = contentH + 16 + 3 -- pill(16) + gap(3)
  end
  contentH = contentH + titleFont:getHeight() -- title row
  local showSubLabel = isLeg and (rw.isEvolution == true or (rw.subLabel and rw.subLabel ~= ""))
  if showSubLabel then
    contentH = contentH + 2 + statFont:getHeight()
  elseif #dLines > 0 then
    contentH = contentH + 2 + min(2, #dLines) * (statFont:getHeight() + 1)
  end
  if #descLines > 0 then
    contentH = contentH + 2 + #descLines * floor(descFont:getHeight() * 1.15 + 0.5)
  end
  local cardH = max(isLeg and 82 or 62, 18 + contentH) -- padY(9) * 2
  return cardH, tw, dLines, descLines
end

function M.draw(world, viewW, viewH, audioMod, cam)
  local state = world and world.chestModal
  if not state then return end
  local isMobile = (viewW <= 640)
  local th = TIER_THEMES[state.tier] or TIER_THEMES.BOSS
  local t = state.t or 0

  -- Open (0.30s easeOutCubic) & close (0.22s linear) transitions
  local openP = modalWidgets.easeOutCubic(min(1, t / 0.30))
  local closeP = state.closing and (1 - min(1, (state.closeTimer or 0) / 0.22)) or 1
  local modalAlpha = max(0, min(1, openP * closeP))
  local modalScale = 0.985 + 0.015 * modalAlpha

  -- 1) Tier-specific translucent radial backdrop + baked .chest-stasis-veil
  modalWidgets.drawModalBackdrop(viewW, viewH, th.backdrop, modalAlpha)

  -- Fonts (cached by theme.font)
  local titleFont = theme.font("deco", isMobile and 22 or 30, 900)
  local subFont = theme.font("outfit", isMobile and 11 or 12, 400)
  local subBoldFont = theme.font("outfit", isMobile and 11 or 12, 800)
  local cardTitleFont = theme.font("cinzel", 13, 800)
  local cardBadgeFont = theme.font("outfit", 9, 700)
  local cardStatFont = theme.font("outfit", 10.5, 800)
  local cardDescFont = theme.font("outfit", 10, 400)
  local pillFont = theme.font("cinzel", 9, 900)
  local btnFont = theme.font("cinzel", isMobile and 12.5 or 13, 900)
  local hkFont = theme.font("outfit", 9.5, 800)

  -- Pre-measure intrinsic stage layout (matches CSS flexbox vertical centering)
  local cx = viewW * 0.5
  local relicStageH = isMobile and 96 or 120
  local gap = isMobile and 9 or 11
  local eyebrowH = isMobile and 13 or 15
  local titleMaxW = min(viewW - 28, 460)
  local titleTracking = isMobile and 1.5 or 2.6
  local titleStr = modalWidgets.upperPt(i18n.t(th.titleKey))
  local titleLines = wrapTrackedLines(titleFont, titleStr, titleMaxW, titleTracking)
  local titleLineH = floor((isMobile and 22 or 30) * 1.15 + 0.5)
  local titleBlockH = #titleLines * titleLineH
  local subStr = i18n.t(th.subKey)
  local subH = subFont:getHeight() + 2
  local headerH = eyebrowH + 3 + titleBlockH + 4 + subH

  local listW = isMobile and min(viewW - 24, 380) or min(viewW - 28, 420)
  local cardGap = 8
  local cardMetrics = {}
  local rewardsTotalH = 0
  for i = 1, #state.rewards do
    local ch, tw, dLines, descLines = measureCard(state.rewards[i], listW, cardTitleFont, cardBadgeFont, cardStatFont, cardDescFont, pillFont)
    cardMetrics[i] = { h = ch, tw = tw, dLines = dLines, descLines = descLines }
    rewardsTotalH = rewardsTotalH + ch + (i > 1 and cardGap or 0)
  end
  rewardsTotalH = max(80, rewardsTotalH)

  local btnW = isMobile and listW or min(viewW - 28, 400)
  local btnH = isMobile and 42 or 40
  local stageH = relicStageH + gap + headerH + (gap + 2) + rewardsTotalH + (gap + 4) + btnH

  -- Auto-fit uniformly if stage exceeds viewport height
  local fitScale = 1.0
  local maxStageH = viewH - 20
  if stageH > maxStageH then
    fitScale = max(0.70, maxStageH / stageH)
  end
  local stageScale = modalScale * fitScale
  local stageTop = -stageH * 0.5

  lg.push()
  lg.translate(cx, viewH * 0.5)
  lg.scale(stageScale, stageScale)

  -- Local coordinate center X = 0
  local curY = stageTop

  -- 2) Relic Stage: conic god-rays + breathing ambient glow + 2.5D reliquary chest
  local monCY = curY + relicStageH * 0.5
  drawGodRaysAndGlow(0, monCY, state.tier, th, isMobile, t, modalAlpha)
  drawChestMonument(0, monCY + (isMobile and 4 or 6), th, isMobile, state.opened, state.openAnim or (state.opened and 1 or 0), t, modalAlpha)
  curY = curY + relicStageH + gap

  -- 3) Header group (eyebrow + monumental 2-line white glowing title + subtitle)
  drawChestEyebrow(state.tier, th, modalWidgets.upperPt(i18n.t(th.eyebrowKey)), 0, curY, min(viewW - 28, 480), isMobile, modalAlpha)
  curY = curY + eyebrowH + 3

  for li = 1, #titleLines do
    local line = titleLines[li]
    local ly = curY + (li - 1) * titleLineH
    local gB, gA = th.titleGlowB, th.titleGlowA
    -- Outer soft glow halo
    for dx = -4, 4, 4 do
      for dy = -3, 3, 3 do
        if dx ~= 0 or dy ~= 0 then
          printTrackedCentered(titleFont, line, dx, ly + dy, titleTracking, { gB[1], gB[2], gB[3], gB[4] * 0.16 * modalAlpha })
        end
      end
    end
    -- Tight inner tier glow halo
    printTrackedCentered(titleFont, line, -1.5, ly, titleTracking, { gA[1], gA[2], gA[3], gA[4] * 0.28 * modalAlpha })
    printTrackedCentered(titleFont, line,  1.5, ly, titleTracking, { gA[1], gA[2], gA[3], gA[4] * 0.28 * modalAlpha })
    printTrackedCentered(titleFont, line, 0, ly - 1.5, titleTracking, { gA[1], gA[2], gA[3], gA[4] * 0.28 * modalAlpha })
    printTrackedCentered(titleFont, line, 0, ly + 1.5, titleTracking, { gA[1], gA[2], gA[3], gA[4] * 0.28 * modalAlpha })
    -- Crisp dark drop shadow (2, 3)
    printTrackedCentered(titleFont, line, 2, ly + 3, titleTracking, { 0, 0, 0, 0.90 * modalAlpha })
    -- Pure white foreground
    printTrackedCentered(titleFont, line, 0, ly, titleTracking, { 1, 1, 1, modalAlpha })
  end
  curY = curY + titleBlockH + 4

  -- Subtitle (+ golden cosmic transmutation tag when triggered)
  if state.transmuted then
    local txTag = "  ✦ " .. i18n.t("match.chest.transmute")
    local w1 = subFont:getWidth(subStr)
    local w2 = subBoldFont:getWidth(txTag)
    local sx = -(w1 + w2) * 0.5
    lg.setFont(subFont)
    lg.setColor(148 / 255, 163 / 255, 184 / 255, modalAlpha)
    lg.print(subStr, sx, curY)
    lg.setFont(subBoldFont)
    lg.setColor(1, 209 / 255, 102 / 255, modalAlpha)
    lg.print(txTag, sx + w1, curY)
  else
    lg.setFont(subFont)
    lg.setColor(148 / 255, 163 / 255, 184 / 255, modalAlpha)
    lg.printf(subStr, -listW * 0.6, curY, listW * 1.2, "center")
  end
  curY = curY + subH + (gap + 2)

  -- 4) Stacked Reward Cards (smooth 0.35s reveal + hover lift)
  local listLeft = -listW * 0.5
  local revealTimes = state.revealTimes or {}
  local cardY = curY

  -- Compute screen-space rect for mouse hover hit tests
  local function toScreenRect(lx, ly, lw, lh)
    return cx + lx * stageScale, viewH * 0.5 + ly * stageScale, lw * stageScale, lh * stageScale
  end

  local mx, my = 0, 0
  if love.mouse and love.mouse.getPosition then
    mx, my = love.mouse.getPosition()
  end

  for idx = 1, state.revealedCount do
    local rw = state.rewards[idx]
    local m = cardMetrics[idx]
    local isLeg = (rw.isLegendary == true)
    local cardH = m.h
    local revealAt = revealTimes[idx] or (t - 1.0)
    local revP = modalWidgets.easeOutCubic(min(1, max(0, (t - revealAt) / 0.35)))
    local cardA = revP * modalAlpha
    local dy = 16 * (1 - revP)
    local revSc = 0.94 + 0.06 * revP

    -- Subtle hover lift (-2px, scale 1.01) when settled
    local sx, sy, sw, sh = toScreenRect(listLeft, cardY, listW, cardH)
    local hovered = (revP >= 0.98 and not state.closing and mx >= sx and mx <= sx + sw and my >= sy and my <= sy + sh)
    local hoverDY = hovered and -2 or 0
    local hoverSc = hovered and 1.01 or 1.0
    local finalSc = revSc * hoverSc

    local ccx = 0
    local ccy = cardY + cardH * 0.5 + dy + hoverDY

    lg.push()
    lg.translate(ccx, ccy)
    lg.scale(finalSc, finalSc)

    local cl = -listW * 0.5
    local ct = -cardH * 0.5

    vg.push()
    vg.setIdentity()
    vg.setAlpha(cardA)
    -- Apply matching screen transform inside vg? No, vg draws directly in active OpenGL matrix!
    -- Drop shadow or pulsing legendary golden aura
    if isLeg then
      local legPulse = 0.5 - 0.5 * cos(t * pi / 2.5)
      local auraA = 0.22 + 0.20 * legPulse
      -- Stroked outer golden aura strictly OUTSIDE the card perimeter (matches CSS box-shadow)
      vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, auraA * 0.16)
      vg.setLineWidth(14 + 6 * legPulse)
      vg.beginPath()
      vg.roundRectPath(cl - 5, ct - 5, listW + 10, cardH + 10, 15)
      vg.stroke()
      vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, auraA * 0.30)
      vg.setLineWidth(8 + 3 * legPulse)
      vg.beginPath()
      vg.roundRectPath(cl - 2, ct - 2, listW + 4, cardH + 4, 12)
      vg.stroke()

      -- Dark obsidian card base so backdrop/aura NEVER bleeds through translucent top-left
      vg.setFillColor(18 / 255, 14 / 255, 24 / 255, 0.94)
      vg.beginPath()
      vg.roundRectPath(cl, ct, listW, cardH, 10)
      vg.fill()

      -- 135deg linear gradient fill matching chest.css:767
      setLinGrad(cl, ct, cl + listW, ct + cardH, LEG_CARD_STOPS)
      vg.beginPath()
      vg.roundRectPath(cl, ct, listW, cardH, 10)
      vg.fill()
      vg.setFillGradient(nil)

      -- Soft golden inset wash
      vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, 0.08)
      vg.setLineWidth(4)
      vg.beginPath()
      vg.roundRectPath(cl + 2, ct + 2, listW - 4, cardH - 4, 8)
      vg.stroke()

      -- Pulsing 1.8px border #f39c12 <-> #ffd166
      local br = (243 + (255 - 243) * legPulse) / 255
      local bg = (156 + (209 - 156) * legPulse) / 255
      local bb = (18 + (102 - 18) * legPulse) / 255
      vg.setStrokeColor(br, bg, bb, 1)
      vg.setLineWidth(1.8)
      vg.beginPath()
      vg.roundRectPath(cl, ct, listW, cardH, 10)
      vg.stroke()
    else
      -- Soft dark card drop shadow
      vg.setFillColor(0, 0, 0, 0.45)
      vg.beginPath()
      vg.roundRectPath(cl, ct + 6, listW, cardH, 10)
      vg.fill()

      -- Radial gradient fill centered at (50%, 15%)
      setRadGrad(0, ct + cardH * 0.15, listW * 0.65, NORMAL_CARD_STOPS)
      vg.beginPath()
      vg.roundRectPath(cl, ct, listW, cardH, 10)
      vg.fill()
      vg.setFillGradient(nil)

      -- 1px subtle border (0.10 -> 0.25 on hover)
      vg.setStrokeColor(1, 1, 1, hovered and 0.25 or 0.10)
      vg.setLineWidth(1.0)
      vg.beginPath()
      vg.roundRectPath(cl, ct, listW, cardH, 10)
      vg.stroke()
    end

    -- Left icon box (38x38, 8px radius)
    local iconX = cl + 14
    local iconY = -19
    vg.setFillColor(0, 0, 0, 0.45)
    vg.beginPath()
    vg.roundRectPath(iconX, iconY, 38, 38, 8)
    vg.fill()
    vg.setStrokeColor(1, 1, 1, 0.15)
    vg.setLineWidth(1.0)
    vg.stroke()

    vg.beginPath()
    vg.pop()

    icons.drawCard(rw.iconKey, iconX + 19, iconY + 19, 28, 1, 1, 1, cardA)

    -- Text column
    local tx = iconX + 38 + 12
    local tw = m.tw
    local ty = ct + 9

    if isLeg then
      -- 4px radius gradient tag: EVOLUÇÃO LENDÁRIA
      local legLbl = modalWidgets.upperPt(i18n.t("match.chest.legendary"))
      local pw = pillFont:getWidth(legLbl) + 24
      local ph = 16
      vg.push()
      vg.setIdentity()
      vg.setAlpha(cardA)
      setLinGrad(tx, ty, tx + pw, ty, LEG_PILL_STOPS)
      vg.beginPath()
      vg.roundRectPath(tx, ty, pw, ph, 4)
      vg.fill()
      vg.setFillGradient(nil)
      vg.beginPath()
      vg.pop()

      modalWidgets.drawStar4(tx + 9, ty + ph * 0.5, 3.6, { 4 / 255, 5 / 255, 8 / 255 }, cardA)
      lg.setFont(pillFont)
      lg.setColor(4 / 255, 5 / 255, 8 / 255, cardA)
      lg.print(legLbl, tx + 16, ty + (ph - pillFont:getHeight()) * 0.5 + 0.5)
      ty = ty + ph + 3

      -- Right badge aligned with title
      lg.setFont(cardBadgeFont)
      lg.setColor(148 / 255, 163 / 255, 184 / 255, cardA)
      lg.printf(modalWidgets.upperPt(tostring(rw.badge or "")), tx, ty + 2.5, tw, "right")

      -- Legendary title in #ffd166 gold with subtle gold glow
      local tStr = modalWidgets.upperPt(tostring(rw.title or ""))
      lg.setFont(cardTitleFont)
      lg.setColor(241 / 255, 196 / 255, 15 / 255, 0.35 * cardA)
      lg.print(tStr, tx, ty + 1)
      lg.setColor(1, 209 / 255, 102 / 255, cardA)
      lg.print(tStr, tx, ty)
      ty = ty + cardTitleFont:getHeight() + 2

      -- Gold subLabel (for evolutions / explicit subLabel) OR golden delta lines (e.g. blood_tribute)
      local showSubLabel = (rw.isEvolution == true or (rw.subLabel and rw.subLabel ~= ""))
      if showSubLabel then
        local sLbl = modalWidgets.upperPt(tostring(rw.subLabel or i18n.t("match.chest.power")))
        lg.setFont(cardStatFont)
        lg.setColor(1, 209 / 255, 102 / 255, cardA)
        lg.print(sLbl, tx, ty)
        ty = ty + cardStatFont:getHeight() + 2
      elseif #m.dLines > 0 then
        for i = 1, min(2, #m.dLines) do
          modalWidgets.drawEffectTextWithArrow(cardStatFont, m.dLines[i], tx, ty, tw, "left",
            { 1, 209 / 255, 102 / 255 }, { 1, 209 / 255, 102 / 255 }, cardA)
          ty = ty + cardStatFont:getHeight() + 1
        end
        ty = ty + 1
      end
    else
      -- Normal Card: white title left, gray badge right
      lg.setFont(cardBadgeFont)
      lg.setColor(148 / 255, 163 / 255, 184 / 255, cardA)
      lg.printf(modalWidgets.upperPt(tostring(rw.badge or "")), tx, ty + 2.5, tw, "right")

      lg.setFont(cardTitleFont)
      lg.setColor(1, 1, 1, cardA)
      lg.print(modalWidgets.upperPt(tostring(rw.title or "")), tx, ty)
      ty = ty + cardTitleFont:getHeight() + 2

      if #m.dLines > 0 then
        for i = 1, min(2, #m.dLines) do
          modalWidgets.drawEffectTextWithArrow(cardStatFont, m.dLines[i], tx, ty, tw, "left",
            { 1, 209 / 255, 102 / 255 }, { 1, 209 / 255, 102 / 255 }, cardA)
          ty = ty + cardStatFont:getHeight() + 1
        end
        ty = ty + 1
      end
    end

    -- Description lines (#94a3b8)
    lg.setFont(cardDescFont)
    lg.setColor(148 / 255, 163 / 255, 184 / 255, cardA)
    local dLineStep = floor(cardDescFont:getHeight() * 1.15 + 0.5)
    for i = 1, #m.descLines do
      lg.print(m.descLines[i], tx, ty + (i - 1) * dLineStep)
    end

    lg.pop()
    cardY = cardY + cardH + cardGap
  end

  -- 5) Bottom Claim / Fast-Forward CTA Button (exact 3-tier diagonal gradients)
  local btnY = curY + rewardsTotalH + (gap + 4)
  local btnLeft = -btnW * 0.5
  local sbX, sbY, sbW, sbH = toScreenRect(btnLeft, btnY, btnW, btnH)
  local hit = widgets.registerRect("chest_claim_btn", sbX, sbY, sbW, sbH, function()
    if not state.closing then
      M.fastForwardOrClaim(world, audioMod, cam)
    end
  end)

  local isReady = (state.allRevealed == true)
  local btnHover = (isReady and not state.closing and hit.hovered)
  local btnLift = btnHover and -2 or 0
  local btnAlpha = (isReady and 1.0 or 0.45) * modalAlpha
  local btnTop = btnY + btnLift

  vg.push()
  vg.setIdentity()
  vg.setAlpha(btnAlpha)

  if isReady then
    local gCol = btnHover and th.ctaGlowHover or th.ctaGlow
    local gSpread = btnHover and 6 or 3
    vg.setStrokeColor(gCol[1], gCol[2], gCol[3], gCol[4] * 0.22)
    vg.setLineWidth(10 + gSpread)
    vg.beginPath()
    vg.roundRectPath(btnLeft - 3, btnTop - 1, btnW + 6, btnH + 6, 12)
    vg.stroke()
    vg.setStrokeColor(gCol[1], gCol[2], gCol[3], gCol[4] * 0.42)
    vg.setLineWidth(5)
    vg.beginPath()
    vg.roundRectPath(btnLeft - 1, btnTop + 1, btnW + 2, btnH + 2, 10)
    vg.stroke()
  end

  -- 135deg diagonal tier gradient (desaturated when revealing)
  setLinGrad(btnLeft, btnTop, btnLeft + btnW, btnTop + btnH, isReady and th.ctaStops or th.ctaDisStops)
  vg.beginPath()
  vg.roundRectPath(btnLeft, btnTop, btnW, btnH, 9)
  vg.fill()
  vg.setFillGradient(nil)

  -- Subtle hover brighten
  if btnHover then
    vg.setFillColor(1, 1, 1, 0.10)
    vg.beginPath()
    vg.roundRectPath(btnLeft, btnTop, btnW, btnH, 9)
    vg.fill()
  end

  -- Diagonal shimmer sweep when ready
  if isReady then
    local shPhase = (t % 3.0) / 3.0
    if shPhase < 0.55 then
      local p = shPhase / 0.55
      local sw = btnW * 0.38
      local sx = btnLeft - sw + (btnW + sw * 2) * p
      local c0 = max(btnLeft, sx)
      local c1 = min(btnLeft + btnW, sx + sw)
      if c1 > c0 then
        setLinGrad(sx, btnTop, sx + sw, btnTop, SHIMMER_STOPS)
        vg.beginPath()
        vg.roundRectPath(c0, btnTop + 1, c1 - c0, btnH - 2, 6)
        vg.fill()
        vg.setFillGradient(nil)
      end
    end
    -- Top 1px inner white highlight
    vg.setStrokeColor(1, 1, 1, th.ctaInsetAlpha)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(btnLeft + 9, btnTop + 1.5)
    vg.lineTo(btnLeft + btnW - 9, btnTop + 1.5)
    vg.stroke()
  end

  -- 1.5px tier border
  local bc = isReady and th.ctaBorder or th.ctaDisBorder
  vg.setStrokeColor(bc[1], bc[2], bc[3], 1)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.roundRectPath(btnLeft, btnTop, btnW, btnH, 9)
  vg.stroke()

  vg.beginPath()
  vg.pop()

  -- Button text & 4-pt star (left-aligned + plain right hotkey on desktop; centered on mobile)
  local lbl = modalWidgets.upperPt(i18n.t(isReady and "match.chest.claim" or "match.chest.revealing"))
  local hkStr = i18n.t("match.common.keys")
  local tc = th.ctaText
  local hkc = th.ctaHotkey
  local btnCY = btnTop + btnH * 0.5
  local lblW = btnFont:getWidth(lbl)

  if isMobile then
    local totalW = 14 + lblW
    local ix = -totalW * 0.5
    modalWidgets.drawStar4(ix + 5, btnCY, 4.2, tc, btnAlpha)
    lg.setFont(btnFont)
    lg.setColor(tc[1], tc[2], tc[3], btnAlpha)
    lg.print(lbl, ix + 15, btnCY - btnFont:getHeight() * 0.5 + 0.5)
  else
    local padX = 18
    modalWidgets.drawStar4(btnLeft + padX + 5, btnCY, 4.2, tc, btnAlpha)
    lg.setFont(btnFont)
    lg.setColor(tc[1], tc[2], tc[3], btnAlpha)
    lg.print(lbl, btnLeft + padX + 16, btnCY - btnFont:getHeight() * 0.5 + 0.5)

    local hkW = hkFont:getWidth(hkStr)
    lg.setFont(hkFont)
    lg.setColor(hkc[1], hkc[2], hkc[3], hkc[4] * btnAlpha)
    lg.print(hkStr, btnLeft + btnW - padX - hkW, btnCY - hkFont:getHeight() * 0.5 + 0.5)
  end

  lg.pop()
  lg.setColor(1, 1, 1, 1)
end

return M
