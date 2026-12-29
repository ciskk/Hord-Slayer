-- love-app/src/render/bosses/bossBanners.lua
-- Unified Gothic-Ink GPU vector Boss Intro Banners (all 5 bosses: 1..5)
-- and Wave Transition Banner. Zero per-frame GC allocations.

local vg = require("src.render.vg")
local i18n = require("src.core.i18n")
local theme = require("src.ui.theme")

local M = {}

local math_sin = math.sin
local math_min = math.min
local math_max = math.max
local math_floor = math.floor

local SIDES = { -1, 1 }
local RIVET_MULTS = { -1, 1 }
local LAYOUT_SCRATCH = {}
local TMP_COL_BLACK = { 0, 0, 0, 1 }
local TMP_COL_SHADOW = { 0, 0, 0, 1 }
local TMP_COL_TITLE = { 1, 1, 1, 1 }
local TMP_COL_SUB = { 1, 1, 1, 1 }

local function clamp01(v)
  if v < 0 then return 0 elseif v > 1 then return 1 end
  return v
end

local function smoothstep(v)
  local t = clamp01(v)
  return t * t * (3 - 2 * t)
end

local function getSafeTop()
  if love.window and love.window.getSafeArea then
    local _, sy, _, sh = love.window.getSafeArea()
    local _, wh = love.graphics.getDimensions()
    if sy and sh and wh and wh > 0 and sy > 0 then
      return sy
    end
  end
  return 0
end

local function getHudMode(viewW, viewH)
  if viewW > viewH and viewH <= 520 then
    return "landscape_short"
  elseif viewW <= 760 or viewH > viewW then
    return "portrait"
  end
  return "desktop"
end

-- Exact bottom coordinate of hud.lua's top container + Boss HP bar
local function getHudBottom(viewW, viewH)
  local mode = getHudMode(viewW, viewH)
  local safeTop = getSafeTop()
  if mode == "landscape_short" then
    return math_max(6, safeTop + 2) + 68
  elseif mode == "portrait" then
    return math_max(8, safeTop + 2) + 115
  end
  return math_max(16, safeTop + 2) + 82
end

local function drawDiamond(cx, cy, rx, ry)
  vg.beginPath()
  vg.moveTo(cx, cy - ry)
  vg.lineTo(cx + rx, cy)
  vg.lineTo(cx, cy + ry)
  vg.lineTo(cx - rx, cy)
  vg.closePath()
end

local function drawFourPointStar(cx, cy, rOuter, rInner)
  drawDiamond(cx, cy, rOuter, rInner); vg.fill()
  drawDiamond(cx, cy, rInner, rOuter); vg.fill()
end

-- Crisp vector golden heraldic fleur-de-lis (used by Wave Transition Banner)
local function drawFleurDeLis(cx, cy, sz, r, g, b, a)
  vg.setFillColor(r, g, b, a)
  vg.beginPath()
  vg.moveTo(cx, cy - sz)
  vg.quadraticCurveTo(cx + sz * 0.42, cy - sz * 0.25, cx, cy + sz * 0.35, 6)
  vg.quadraticCurveTo(cx - sz * 0.42, cy - sz * 0.25, cx, cy - sz, 6)
  vg.closePath()
  vg.fill()
  vg.beginPath()
  vg.moveTo(cx - sz * 0.08, cy + sz * 0.25)
  vg.quadraticCurveTo(cx - sz * 0.85, cy - sz * 0.15, cx - sz * 0.62, cy - sz * 0.42, 6)
  vg.quadraticCurveTo(cx - sz * 0.28, cy - sz * 0.08, cx - sz * 0.08, cy + sz * 0.25, 6)
  vg.closePath()
  vg.fill()
  vg.beginPath()
  vg.moveTo(cx + sz * 0.08, cy + sz * 0.25)
  vg.quadraticCurveTo(cx + sz * 0.85, cy - sz * 0.15, cx + sz * 0.62, cy - sz * 0.42, 6)
  vg.quadraticCurveTo(cx + sz * 0.28, cy - sz * 0.08, cx + sz * 0.08, cy + sz * 0.25, 6)
  vg.closePath()
  vg.fill()
  vg.fillRect(cx - sz * 0.52, cy + sz * 0.20, sz * 1.04, sz * 0.18)
  vg.beginPath()
  vg.moveTo(cx - sz * 0.18, cy + sz * 0.38)
  vg.lineTo(cx + sz * 0.18, cy + sz * 0.38)
  vg.lineTo(cx, cy + sz * 0.88)
  vg.closePath()
  vg.fill()
end

-- Helper to build paired Wide (Desktop / Landscape Short) and Portrait (390x844) horizontal fade gradients
local function makeBgGradWide(r0, g0, b0, r1, g1, b1, r2, g2, b2, r3, g3, b3)
  return vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
    { 0.00, { r0/255, g0/255, b0/255, 0.00 } },
    { 0.09, { r1/255, g1/255, b1/255, 0.22 } },
    { 0.22, { r2/255, g2/255, b2/255, 0.91 } },
    { 0.50, { r3/255, g3/255, b3/255, 0.98 } },
    { 0.78, { r2/255, g2/255, b2/255, 0.91 } },
    { 0.91, { r1/255, g1/255, b1/255, 0.22 } },
    { 1.00, { r0/255, g0/255, b0/255, 0.00 } },
  }))
end

local function makeBgGradPortrait(r0, g0, b0, r1, g1, b1, r2, g2, b2, r3, g3, b3)
  return vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
    { 0.00, { r0/255, g0/255, b0/255, 0.00 } },
    { 0.05, { r1/255, g1/255, b1/255, 0.24 } },
    { 0.14, { r2/255, g2/255, b2/255, 0.92 } },
    { 0.50, { r3/255, g3/255, b3/255, 0.98 } },
    { 0.86, { r2/255, g2/255, b2/255, 0.92 } },
    { 0.95, { r1/255, g1/255, b1/255, 0.24 } },
    { 1.00, { r0/255, g0/255, b0/255, 0.00 } },
  }))
end

local function makeBorderGradWide(r0, g0, b0, r1, g1, b1, r2, g2, b2)
  return vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
    { 0.00, { r0/255, g0/255, b0/255, 0.00 } },
    { 0.12, { r0/255, g0/255, b0/255, 0.62 } },
    { 0.28, { r1/255, g1/255, b1/255, 0.95 } },
    { 0.50, { r2/255, g2/255, b2/255, 1.00 } },
    { 0.72, { r1/255, g1/255, b1/255, 0.95 } },
    { 0.88, { r0/255, g0/255, b0/255, 0.62 } },
    { 1.00, { r0/255, g0/255, b0/255, 0.00 } },
  }))
end

local function makeBorderGradPortrait(r0, g0, b0, r1, g1, b1, r2, g2, b2)
  return vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
    { 0.00, { r0/255, g0/255, b0/255, 0.00 } },
    { 0.07, { r0/255, g0/255, b0/255, 0.58 } },
    { 0.18, { r1/255, g1/255, b1/255, 0.95 } },
    { 0.50, { r2/255, g2/255, b2/255, 1.00 } },
    { 0.82, { r1/255, g1/255, b1/255, 0.95 } },
    { 0.93, { r0/255, g0/255, b0/255, 0.58 } },
    { 1.00, { r0/255, g0/255, b0/255, 0.00 } },
  }))
end

local function makeInnerGrad(r0, g0, b0, r1, g1, b1, aMid, aSide)
  return vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
    { 0.00, { r0/255, g0/255, b0/255, 0.00 } },
    { 0.20, { r0/255, g0/255, b0/255, aSide or 0.44 } },
    { 0.50, { r1/255, g1/255, b1/255, aMid or 0.78 } },
    { 0.80, { r0/255, g0/255, b0/255, aSide or 0.44 } },
    { 1.00, { r0/255, g0/255, b0/255, 0.00 } },
  }))
end

-- Pre-compiled static gradients (zero GC per frame)
local G_INNER_GOLD_1 = makeInnerGrad(241, 196, 15, 255, 234, 167, 0.78, 0.45)
local G_INNER_GOLD_25 = makeInnerGrad(245, 196, 94, 255, 234, 167, 0.76, 0.44)
local G_INNER_CYAN_3 = makeInnerGrad(129, 236, 236, 216, 255, 255, 0.76, 0.42)
local G_INNER_CELESTIAL_4 = makeInnerGrad(217, 192, 140, 255, 240, 204, 0.78, 0.45)

local G_SHADOW_STRIP_WIDE = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, { 0, 0, 0, 0.00 } },
  { 0.14, { 0, 0, 0, 0.18 } },
  { 0.28, { 0, 0, 0, 0.36 } },
  { 0.50, { 0, 0, 0, 0.44 } },
  { 0.72, { 0, 0, 0, 0.36 } },
  { 0.86, { 0, 0, 0, 0.18 } },
  { 1.00, { 0, 0, 0, 0.00 } },
}))

local G_SHADOW_STRIP_PORTRAIT = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, { 0, 0, 0, 0.00 } },
  { 0.08, { 0, 0, 0, 0.20 } },
  { 0.18, { 0, 0, 0, 0.38 } },
  { 0.50, { 0, 0, 0, 0.46 } },
  { 0.82, { 0, 0, 0, 0.38 } },
  { 0.92, { 0, 0, 0, 0.20 } },
  { 1.00, { 0, 0, 0, 0.00 } },
}))

local G_SHEEN_WIDE = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, { 1, 1, 1, 0.00 } },
  { 0.24, { 1, 1, 1, 0.06 } },
  { 0.50, { 1, 1, 1, 0.10 } },
  { 0.76, { 1, 1, 1, 0.06 } },
  { 1.00, { 1, 1, 1, 0.00 } },
}))

local G_SHEEN_PORTRAIT = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, { 1, 1, 1, 0.00 } },
  { 0.16, { 1, 1, 1, 0.06 } },
  { 0.50, { 1, 1, 1, 0.10 } },
  { 0.84, { 1, 1, 1, 0.06 } },
  { 1.00, { 1, 1, 1, 0.00 } },
}))

local G_BOSS_THEMES = {
  [1] = {
    bg = makeBgGradWide(12, 1, 3, 24, 2, 7, 38, 4, 11, 64, 5, 18),
    bgPortrait = makeBgGradPortrait(12, 1, 3, 24, 2, 7, 38, 4, 11, 64, 5, 18),
    border = makeBorderGradWide(255, 23, 68, 255, 23, 68, 255, 107, 129),
    borderPortrait = makeBorderGradPortrait(255, 23, 68, 255, 23, 68, 255, 107, 129),
    inner = G_INNER_GOLD_1,
    rivet = { 255/255, 23/255, 68/255 },
    rivetFrame = { 28/255, 4/255, 10/255 },
    crestRim = { 241/255, 196/255, 15/255 },
    crestCore = { 255/255, 23/255, 68/255 },
    titleCol = { 1, 249/255, 245/255 },
    shadow = { 255/255, 23/255, 68/255, 0.36 },
    subCol = { 241/255, 196/255, 15/255 },
    titleKey = "match.canvas.vampire",
    subKey = "match.canvas.vampireSub",
  },
  [2] = {
    bg = makeBgGradWide(12, 7, 5, 26, 13, 7, 38, 18, 8, 56, 24, 8),
    bgPortrait = makeBgGradPortrait(12, 7, 5, 26, 13, 7, 38, 18, 8, 56, 24, 8),
    border = makeBorderGradWide(230, 126, 34, 230, 126, 34, 255, 190, 85),
    borderPortrait = makeBorderGradPortrait(230, 126, 34, 230, 126, 34, 255, 190, 85),
    inner = G_INNER_GOLD_25,
    rivet = { 230/255, 126/255, 34/255 },
    rivetFrame = { 22/255, 16/255, 12/255 },
    crestRim = { 243/255, 156/255, 18/255 },
    crestCore = { 255/255, 121/255, 63/255 },
    titleCol = { 1, 250/255, 243/255 },
    shadow = { 230/255, 126/255, 34/255, 0.36 },
    subCol = { 245/255, 196/255, 94/255 },
    titleKey = "match.canvas.monolith",
    subKey = "match.canvas.monolithSub",
  },
  [3] = {
    bg = makeBgGradWide(2, 5, 9, 4, 12, 20, 6, 19, 29, 10, 31, 46),
    bgPortrait = makeBgGradPortrait(2, 5, 9, 4, 12, 20, 6, 19, 29, 10, 31, 46),
    border = makeBorderGradWide(0, 206, 201, 0, 206, 201, 129, 236, 236),
    borderPortrait = makeBorderGradPortrait(0, 206, 201, 0, 206, 201, 129, 236, 236),
    inner = G_INNER_CYAN_3,
    rivet = { 0, 206/255, 201/255 },
    rivetFrame = { 6/255, 18/255, 26/255 },
    crestRim = { 129/255, 236/255, 236/255 },
    crestCore = { 0, 206/255, 201/255 },
    titleCol = { 244/255, 1, 1 },
    shadow = { 0, 206/255, 201/255, 0.36 },
    subCol = { 129/255, 236/255, 236/255 },
    titleKey = "match.canvas.reaper",
    subKey = "match.canvas.reaperSub",
  },
  [4] = {
    bg = makeBgGradWide(7, 3, 18, 16, 6, 32, 24, 9, 44, 42, 15, 74),
    bgPortrait = makeBgGradPortrait(7, 3, 18, 16, 6, 32, 24, 9, 44, 42, 15, 74),
    border = makeBorderGradWide(155, 89, 182, 224, 86, 253, 255, 214, 255),
    borderPortrait = makeBorderGradPortrait(155, 89, 182, 224, 86, 253, 255, 214, 255),
    inner = G_INNER_CELESTIAL_4,
    rivet = { 224/255, 86/255, 253/255 },
    rivetFrame = { 18/255, 8/255, 34/255 },
    crestRim = { 237/255, 213/255, 158/255 },
    crestCore = { 224/255, 86/255, 253/255 },
    titleCol = { 248/255, 244/255, 1 },
    shadow = { 192/255, 100/255, 245/255, 0.36 },
    subCol = { 237/255, 213/255, 158/255 },
    titleKey = "match.canvas.sovereign",
    subKey = "match.canvas.voidLord",
  },
  [5] = {
    bg = makeBgGradWide(13, 9, 5, 28, 19, 9, 46, 30, 15, 66, 43, 20),
    bgPortrait = makeBgGradPortrait(13, 9, 5, 28, 19, 9, 46, 30, 15, 66, 43, 20),
    border = makeBorderGradWide(212, 166, 86, 232, 197, 136, 250, 232, 174),
    borderPortrait = makeBorderGradPortrait(212, 166, 86, 232, 197, 136, 250, 232, 174),
    inner = G_INNER_GOLD_25,
    rivet = { 232/255, 197/255, 136/255 },
    rivetFrame = { 28/255, 18/255, 10/255 },
    crestRim = { 232/255, 197/255, 136/255 },
    crestCore = { 200/255, 245/255, 96/255 },
    titleCol = { 1, 250/255, 240/255 },
    shadow = { 212/255, 166/255, 86/255, 0.36 },
    subCol = { 232/255, 197/255, 136/255 },
    titleKey = "match.canvas.sandworm",
    subKey = "match.canvas.sandwormSub",
  },
}

local G_WAVE_BG = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, { 10/255, 12/255, 16/255, 0 } },
  { 0.14, { 12/255, 14/255, 20/255, 0.25 } },
  { 0.28, { 14/255, 18/255, 28/255, 0.90 } },
  { 0.50, { 16/255, 20/255, 32/255, 0.96 } },
  { 0.72, { 14/255, 18/255, 28/255, 0.90 } },
  { 0.86, { 12/255, 14/255, 20/255, 0.25 } },
  { 1.00, { 10/255, 12/255, 16/255, 0 } },
}))

local G_WAVE_BORDER = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, { 241/255, 196/255, 15/255, 0 } },
  { 0.20, { 241/255, 196/255, 15/255, 0.65 } },
  { 0.50, { 1, 234/255, 167/255, 1.0 } },
  { 0.80, { 241/255, 196/255, 15/255, 0.65 } },
  { 1.00, { 241/255, 196/255, 15/255, 0 } },
}))

function M.getBossThemeKeys(bid)
  local th = G_BOSS_THEMES[bid] or G_BOSS_THEMES[1]
  return th.titleKey, th.subKey
end

-- Unified deterministic metrics identical for all 5 bosses (zero allocations when using scratch/out)
function M.computeBannerLayout(viewW, viewH, opts, out)
  local L = out or LAYOUT_SCRATCH
  local mode = getHudMode(viewW, viewH)
  local hudHidden = not not (opts and opts.hudHidden)
  local hudBottom = (opts and opts.hudBottom) or getHudBottom(viewW, viewH)
  local letterboxBottom = math_floor(viewH * 0.11)
  local topAnchor = hudHidden and letterboxBottom or math_max(hudBottom, letterboxBottom)
  local bannerH, topGap, totalW, borderW, innerPadY, innerSpanFrac, rivetOffFrac, crestScale
  local textMaxW, titleSize, titleMinSize, titleTrack, titleYOff
  local subSize, subMinSize, subTrack, subYOff, starR, ruleLen

  if mode == "portrait" then
    bannerH = 80
    topGap = hudHidden
      and math_floor(math_max(20, math_min(32, viewH * 0.032)))
      or math_floor(math_max(26, math_min(40, viewH * 0.041)))
    totalW = math_min(viewW - 16, 460)
    borderW = 2.0
    innerPadY = 5.0
    innerSpanFrac = 0.40
    rivetOffFrac = 0.37
    crestScale = 0.82
    textMaxW = totalW - 60
    titleSize = 24
    titleMinSize = 15
    titleTrack = 0.7
    titleYOff = 29
    subSize = 10
    subMinSize = 8.5
    subTrack = 2.2
    subYOff = 57
    starR = 3.2
    ruleLen = 8
  elseif mode == "landscape_short" then
    bannerH = 62
    topGap = 12
    totalW = math_min(viewW - 48, 740)
    borderW = 1.8
    innerPadY = 4.0
    innerSpanFrac = 0.36
    rivetOffFrac = 0.34
    crestScale = 0.76
    textMaxW = totalW * 0.68
    titleSize = 20
    titleMinSize = 14
    titleTrack = 1.1
    titleYOff = 23
    subSize = 9.5
    subMinSize = 8.0
    subTrack = 2.6
    subYOff = 45
    starR = 3.2
    ruleLen = 8
  else
    bannerH = 96
    topGap = math_floor(math_max(28, math_min(44, viewH * 0.036)))
    totalW = math_min(viewW - 48, 1140)
    borderW = 2.4
    innerPadY = 5.5
    innerSpanFrac = 0.34
    rivetOffFrac = 0.33
    crestScale = 1.00
    textMaxW = totalW * 0.64
    titleSize = 34
    titleMinSize = 18
    titleTrack = 1.6
    titleYOff = 35
    subSize = 12.5
    subMinSize = 9.5
    subTrack = 5.0
    subYOff = 70
    starR = 4.2
    ruleLen = 12
  end

  local by = (opts and opts.overrideY) or (topAnchor + topGap)
  local centerX = viewW * 0.5

  L.mode = mode
  L.isPortrait = (mode == "portrait")
  L.hudBottom = hudBottom
  L.letterboxBottom = letterboxBottom
  L.topAnchor = topAnchor
  L.bannerH = bannerH
  L.topGap = topGap
  L.by = by
  L.centerX = centerX
  L.centerY = by + bannerH * 0.5
  L.totalW = totalW
  L.startX = centerX - totalW * 0.5
  L.endX = centerX + totalW * 0.5
  L.borderW = borderW
  L.innerPadY = innerPadY
  L.innerSpanFrac = innerSpanFrac
  L.rivetOffFrac = rivetOffFrac
  L.crestScale = crestScale
  L.textMaxW = textMaxW
  L.titleSize = titleSize
  L.titleMinSize = titleMinSize
  L.titleTrack = titleTrack
  L.titleYOff = titleYOff
  L.subSize = subSize
  L.subMinSize = subMinSize
  L.subTrack = subTrack
  L.subYOff = subYOff
  L.starR = starR
  L.ruleLen = ruleLen
  return L
end

-- Exclusive Gothic-Ink heraldic crests (±26..27px x ±11px envelope at scale 1.0)
local function drawBossCrest(bid, cx, cy, sc)
  vg.push()
  vg.translate(cx, cy)
  vg.scale(sc, sc)

  if bid == 1 then
    -- Vampire Lord: Gothic bat wings + 3-point crown + blood ruby diamond
    for i = 1, 2 do
      local s = SIDES[i]
      -- Main swept bat wing membrane
      vg.beginPath()
      vg.moveTo(s * 7, -1)
      vg.quadraticCurveTo(s * 15, -10.5, s * 26, -5.5, 6)
      vg.quadraticCurveTo(s * 20, -2.5, s * 21, 2.5, 5)
      vg.quadraticCurveTo(s * 15, 0.5, s * 13.5, 5.2, 5)
      vg.quadraticCurveTo(s * 9.5, 2.2, s * 7.5, 4.0, 4)
      vg.closePath()
      vg.setFillColor(59/255, 6/255, 18/255, 1); vg.fill()
      vg.setStrokeColor(20/255, 2/255, 6/255, 1); vg.setLineWidth(1.3); vg.stroke()
      -- Crimson inner bevel rib
      vg.beginPath()
      vg.moveTo(s * 8.5, -1.5)
      vg.quadraticCurveTo(s * 15.5, -8.2, s * 24, -5.0, 5)
      vg.quadraticCurveTo(s * 16.5, -3.5, s * 9, 1.0, 5)
      vg.closePath()
      vg.setFillColor(168/255, 22/255, 50/255, 0.90); vg.fill()
      -- Gold wing-spar claw tip
      vg.setStrokeColor(241/255, 196/255, 15/255, 0.95); vg.setLineWidth(1.0)
      vg.beginPath()
      vg.moveTo(s * 8, -2); vg.quadraticCurveTo(s * 16, -9.2, s * 25.5, -5.6, 5)
      vg.stroke()
      vg.setFillColor(255/255, 234/255, 167/255, 1)
      vg.fillCircle(s * 25.5, -5.6, 1.15, 8)
    end
    -- Mini 3-point gothic crown above central diamond
    vg.beginPath()
    vg.moveTo(-6.5, -5.5); vg.lineTo(-7.2, -10.2); vg.lineTo(-3.2, -7.8)
    vg.lineTo(0, -12.0); vg.lineTo(3.2, -7.8); vg.lineTo(7.2, -10.2); vg.lineTo(6.5, -5.5)
    vg.closePath()
    vg.setFillColor(241/255, 196/255, 15/255, 1); vg.fill()
    vg.setStrokeColor(26/255, 6/255, 8/255, 1); vg.setLineWidth(1.1); vg.stroke()
    -- Obsidian-gold central diamond + blood ruby
    vg.setFillColor(28/255, 4/255, 10/255, 1)
    drawDiamond(0, 0, 11.2, 9.0); vg.fill()
    vg.setStrokeColor(241/255, 196/255, 15/255, 1); vg.setLineWidth(1.55); vg.stroke()
    vg.setFillColor(255/255, 23/255, 68/255, 1)
    drawDiamond(0, 0, 5.2, 4.4); vg.fill()
    vg.setFillColor(255/255, 214/255, 224/255, 0.96)
    vg.fillCircle(-1.2, -1.2, 1.5, 10)

  elseif bid == 2 then
    -- Abyssal Monolith: Tectonic basalt plates + magma fissures + obelisk cap + molten core
    for i = 1, 2 do
      local s = SIDES[i]
      -- Lower flanking basalt shard
      vg.beginPath()
      vg.moveTo(s * 7.5, 1.5); vg.lineTo(s * 18.5, 6.2); vg.lineTo(s * 16.0, 1.8); vg.lineTo(s * 9.0, -0.5)
      vg.closePath()
      vg.setFillColor(30/255, 38/255, 46/255, 1); vg.fill()
      vg.setStrokeColor(15/255, 19/255, 24/255, 1); vg.setLineWidth(1.2); vg.stroke()
      -- Main faceted basalt wing plate
      vg.beginPath()
      vg.moveTo(s * 8.0, -3.5); vg.lineTo(s * 19.5, -7.8); vg.lineTo(s * 26.2, -1.2)
      vg.lineTo(s * 20.5, 2.2); vg.lineTo(s * 9.2, 1.2)
      vg.closePath()
      vg.setFillColor(38/255, 47/255, 56/255, 1); vg.fill()
      vg.setStrokeColor(15/255, 19/255, 24/255, 1); vg.setLineWidth(1.3); vg.stroke()
      -- Upper chamfered slate highlight
      vg.beginPath()
      vg.moveTo(s * 8.8, -3.3); vg.lineTo(s * 19.0, -6.9); vg.lineTo(s * 24.4, -1.8); vg.lineTo(s * 11.2, -0.8)
      vg.closePath()
      vg.setFillColor(74/255, 88/255, 102/255, 0.92); vg.fill()
      -- Incandescent magma fissure vein
      vg.setStrokeColor(255/255, 121/255, 63/255, 0.95); vg.setLineWidth(1.2)
      vg.beginPath()
      vg.moveTo(s * 10.5, -0.8); vg.lineTo(s * 16.5, -2.5); vg.lineTo(s * 22.8, -1.0)
      vg.stroke()
    end
    -- Stepped obelisk capstone at top
    vg.beginPath()
    vg.moveTo(-6.2, -6.0); vg.lineTo(-4.0, -9.8); vg.lineTo(0, -12.2)
    vg.lineTo(4.0, -9.8); vg.lineTo(6.2, -6.0)
    vg.closePath()
    vg.setFillColor(46/255, 56/255, 68/255, 1); vg.fill()
    vg.setStrokeColor(15/255, 19/255, 24/255, 1); vg.setLineWidth(1.2); vg.stroke()
    vg.setStrokeColor(245/255, 196/255, 94/255, 0.85); vg.setLineWidth(0.9)
    vg.beginPath(); vg.moveTo(-3.2, -9.0); vg.lineTo(0, -11.0); vg.lineTo(3.2, -9.0); vg.stroke()
    -- Central basalt diamond + amber rim + molten sun-core
    vg.setFillColor(24/255, 30/255, 36/255, 1)
    drawDiamond(0, 0, 11.4, 9.2); vg.fill()
    vg.setStrokeColor(243/255, 156/255, 18/255, 1); vg.setLineWidth(1.6); vg.stroke()
    vg.setFillColor(255/255, 121/255, 63/255, 1)
    vg.fillCircle(0, 0, 4.1, 14)
    vg.setFillColor(1, 240/255, 166/255, 0.96)
    vg.fillCircle(-0.9, -0.9, 1.8, 10)

  elseif bid == 3 then
    -- Thanatos (Reaper): Twin crescent spectral scythe blades + lower plume + lantern spire + soul core
    for i = 1, 2 do
      local s = SIDES[i]
      -- Lower spectral cloak plume
      vg.beginPath()
      vg.moveTo(s * 7.5, 1.8)
      vg.quadraticCurveTo(s * 14.5, 7.6, s * 18.8, 3.8, 5)
      vg.quadraticCurveTo(s * 13.0, 3.2, s * 8.0, 0.0, 5)
      vg.closePath()
      vg.setFillColor(21/255, 70/255, 82/255, 0.95); vg.fill()
      vg.setStrokeColor(4/255, 13/255, 20/255, 1); vg.setLineWidth(1.2); vg.stroke()
      -- Twin outward-curving crescent scythe blade
      vg.beginPath()
      vg.moveTo(s * 8.2, -2.6)
      vg.quadraticCurveTo(s * 19.2, -10.4, s * 27.0, -3.2, 7)
      vg.quadraticCurveTo(s * 20.4, -3.6, s * 14.0, 1.4, 6)
      vg.lineTo(s * 9.0, 0.5)
      vg.closePath()
      vg.setFillColor(184/255, 242/255, 242/255, 1); vg.fill()
      vg.setStrokeColor(4/255, 13/255, 20/255, 1); vg.setLineWidth(1.3); vg.stroke()
      -- Inner teal bevel shadow along scythe spine
      vg.beginPath()
      vg.moveTo(s * 9.4, 0.2)
      vg.quadraticCurveTo(s * 16.5, -2.8, s * 25.0, -3.0, 6)
      vg.quadraticCurveTo(s * 18.2, -5.0, s * 9.2, -1.6, 5)
      vg.closePath()
      vg.setFillColor(21/255, 70/255, 82/255, 0.88); vg.fill()
    end
    -- Lantern finial spire above central diamond
    vg.beginPath()
    vg.moveTo(-4.0, -6.5); vg.lineTo(0, -12.6); vg.lineTo(4.0, -6.5)
    vg.closePath()
    vg.setFillColor(10/255, 28/255, 38/255, 1); vg.fill()
    vg.setStrokeColor(129/255, 236/255, 236/255, 1); vg.setLineWidth(1.2); vg.stroke()
    vg.setFillColor(0, 206/255, 201/255, 1)
    vg.fillCircle(0, -8.8, 1.4, 8)
    -- Central iron-teal diamond + soul flame core
    vg.setFillColor(8/255, 24/255, 34/255, 1)
    drawDiamond(0, 0, 11.4, 9.2); vg.fill()
    vg.setStrokeColor(129/255, 236/255, 236/255, 1); vg.setLineWidth(1.55); vg.stroke()
    vg.setFillColor(0, 206/255, 201/255, 1)
    drawDiamond(0, 0, 4.6, 5.2); vg.fill()
    vg.setFillColor(1, 1, 1, 0.98)
    vg.fillCircle(-0.7, -1.0, 1.65, 10)

  elseif bid == 4 then
    -- Abyss Sovereign: Celestial astrolabe/eclipse wings + halo arcs + singularity eye
    for i = 1, 2 do
      local s = SIDES[i]
      -- Lower segmented eclipse vane
      vg.beginPath()
      vg.moveTo(s * 7.8, 2.0)
      vg.quadraticCurveTo(s * 14.5, 8.2, s * 19.6, 3.6, 5)
      vg.quadraticCurveTo(s * 13.8, 3.0, s * 8.2, 0.2, 5)
      vg.closePath()
      vg.setFillColor(42/255, 16/255, 69/255, 1); vg.fill()
      vg.setStrokeColor(11/255, 4/255, 22/255, 1); vg.setLineWidth(1.2); vg.stroke()
      -- Upper crescent astrolabe wing
      vg.beginPath()
      vg.moveTo(s * 8.0, -2.2)
      vg.quadraticCurveTo(s * 17.5, -10.2, s * 27.0, -1.8, 7)
      vg.quadraticCurveTo(s * 19.0, -2.4, s * 11.0, 2.0, 6)
      vg.closePath()
      vg.setFillColor(42/255, 16/255, 69/255, 1); vg.fill()
      vg.setStrokeColor(11/255, 4/255, 22/255, 1); vg.setLineWidth(1.3); vg.stroke()
      -- Amethyst inner bevel
      vg.beginPath()
      vg.moveTo(s * 9.6, -1.6)
      vg.quadraticCurveTo(s * 17.8, -7.8, s * 24.8, -2.0, 6)
      vg.quadraticCurveTo(s * 17.2, -3.4, s * 10.6, 0.4, 5)
      vg.closePath()
      vg.setFillColor(169/255, 100/255, 204/255, 0.90); vg.fill()
      -- Celestial gold wing-tip star point
      vg.setFillColor(240/255, 217/255, 167/255, 1)
      drawDiamond(s * 26.2, -1.8, 2.4, 2.4); vg.fill()
      vg.setStrokeColor(11/255, 4/255, 22/255, 1); vg.setLineWidth(0.8); vg.stroke()
    end
    -- Fine eclipse halo arcs embracing top and bottom
    vg.setStrokeColor(237/255, 213/255, 158/255, 0.95); vg.setLineWidth(1.1)
    vg.beginPath()
    vg.moveTo(-7.2, -6.2); vg.quadraticCurveTo(0, -13.0, 7.2, -6.2, 8)
    vg.stroke()
    vg.beginPath()
    vg.moveTo(-6.0, 6.2); vg.quadraticCurveTo(0, 11.4, 6.0, 6.2, 8)
    vg.stroke()
    vg.setFillColor(255/255, 240/255, 204/255, 1)
    drawDiamond(0, -10.8, 2.0, 2.6); vg.fill()
    -- Central singularity diamond + cosmic horizontal iris + cyan star pupil
    vg.setFillColor(18/255, 8/255, 34/255, 1)
    drawDiamond(0, 0, 11.5, 9.2); vg.fill()
    vg.setStrokeColor(237/255, 213/255, 158/255, 1); vg.setLineWidth(1.55); vg.stroke()
    vg.setFillColor(224/255, 86/255, 253/255, 1)
    vg.fillEllipse(0, 0, 6.0, 3.2, 0, 16)
    vg.setFillColor(168/255, 255/255, 250/255, 1)
    drawDiamond(0, 0, 1.8, 3.8); vg.fill()
    vg.setFillColor(1, 1, 1, 0.98)
    vg.fillCircle(-0.8, -0.9, 1.3, 10)

  else
    -- Boss 5 (Apophis): Gothic-Ink 4-mandible sandstone crest + acid-gold core
    for i = 1, 2 do
      local s = SIDES[i]
      vg.beginPath()
      vg.moveTo(s * 8, -3)
      vg.quadraticCurveTo(s * 20, -9, s * 25, -1, 6)
      vg.quadraticCurveTo(s * 16, -2, s * 9, 2, 6)
      vg.closePath()
      vg.setFillColor(239/255, 226/255, 196/255, 1); vg.fill()
      vg.setStrokeColor(26/255, 18/255, 10/255, 1); vg.setLineWidth(1.3); vg.stroke()
      vg.beginPath()
      vg.moveTo(s * 10, 1)
      vg.quadraticCurveTo(s * 18, -2, s * 24, -1, 5)
      vg.quadraticCurveTo(s * 16, -3, s * 9, -1, 5)
      vg.closePath()
      vg.setFillColor(191/255, 160/255, 106/255, 0.85); vg.fill()

      vg.beginPath()
      vg.moveTo(s * 7, 2)
      vg.quadraticCurveTo(s * 14, 8, s * 17, 4, 5)
      vg.quadraticCurveTo(s * 12, 3, s * 7, 0, 5)
      vg.closePath()
      vg.setFillColor(239/255, 226/255, 196/255, 1); vg.fill()
      vg.setStrokeColor(26/255, 18/255, 10/255, 1); vg.setLineWidth(1.2); vg.stroke()
    end
    vg.setFillColor(38/255, 25/255, 13/255, 1)
    drawDiamond(0, 0, 11.2, 9.0); vg.fill()
    vg.setStrokeColor(232/255, 197/255, 136/255, 1); vg.setLineWidth(1.6); vg.stroke()
    vg.setFillColor(200/255, 245/255, 96/255, 1)
    vg.fillCircle(0, 0, 3.9, 14)
    vg.setFillColor(1, 248/255, 204/255, 0.96)
    vg.fillCircle(-0.9, -0.9, 1.55, 10)
  end

  vg.pop()
end

-- Unified Boss Title Banner (all 5 bosses share identical geometry, proportions & Gothic-Ink polish)
function M.drawBossTitleBanner(boss, viewW, viewH, frameCount, opts)
  if not boss or (boss.titleTimer or 0) <= 0 then return end
  local bid = boss.bossId or 1
  local th = G_BOSS_THEMES[bid] or G_BOSS_THEMES[1]

  local maxT = math_max(1, boss.titleMaxTimer or ((bid == 4) and 210 or 180))
  local tp = clamp01(1 - math_max(0, boss.titleTimer or 0) / maxT)
  local inEase = smoothstep(tp / 0.16)
  local outEase = smoothstep((1 - tp) / 0.22)
  local alpha = inEase * outEase

  local fc = frameCount or 0
  local L = M.computeBannerLayout(viewW, viewH, opts, LAYOUT_SCRATCH)

  local animOffsetY = (1 - inEase) * -10 + (1 - outEase) * -6 + math_sin(fc * 0.04) * 1.2
  local animScaleX = (0.94 + 0.06 * inEase) * (1.0 + (1 - outEase) * 0.02)
  if opts and opts.static then
    animOffsetY, animScaleX, alpha = 0, 1.0, 1.0
  end
  if alpha <= 0.001 then return end

  local centerX = L.centerX
  local centerY = L.centerY
  local startX = L.startX
  local endX = L.endX
  local totalW = L.totalW
  local by = L.by
  local bannerH = L.bannerH
  local isPortrait = L.isPortrait

  local bgGrad = isPortrait and th.bgPortrait or th.bg
  local borderGrad = isPortrait and th.borderPortrait or th.border
  local shadowGrad = isPortrait and G_SHADOW_STRIP_PORTRAIT or G_SHADOW_STRIP_WIDE
  local sheenGrad = isPortrait and G_SHEEN_PORTRAIT or G_SHEEN_WIDE

  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)
  vg.translate(centerX, centerY + animOffsetY)
  vg.scale(animScaleX, 1.0)
  vg.translate(-centerX, -centerY)

  -- 1. Outer architectural drop shadow strips (fade to 0 horizontally, zero hard edges)
  shadowGrad.x0, shadowGrad.y0, shadowGrad.x1, shadowGrad.y1 = startX, by, endX, by
  vg.setFillGradient(shadowGrad)
  vg.fillRect(startX, by - 4, totalW, 4)
  vg.fillRect(startX, by + bannerH, totalW, 6)
  vg.setFillGradient(nil)

  -- 2. 7-stop velvet background with contained fade wings
  bgGrad.x0, bgGrad.y0, bgGrad.x1, bgGrad.y1 = startX, by, endX, by
  vg.setFillGradient(bgGrad)
  vg.fillRect(startX, by, totalW, bannerH)
  vg.setFillGradient(nil)

  -- 3. Subtle inner top specular hairline sheen
  sheenGrad.x0, sheenGrad.y0, sheenGrad.x1, sheenGrad.y1 = startX, by, endX, by
  vg.setFillGradient(sheenGrad)
  vg.fillRect(startX, by + 1.8, totalW, 1.0)
  vg.setFillGradient(nil)

  -- 4. Tapered top & bottom accent borders (contained inside [startX, endX])
  borderGrad.x0, borderGrad.y0, borderGrad.x1, borderGrad.y1 = startX, by, endX, by
  vg.setStrokeGradient(borderGrad)
  vg.setLineWidth(L.borderW)
  vg.beginPath()
  vg.moveTo(startX, by); vg.lineTo(endX, by)
  vg.moveTo(startX, by + bannerH); vg.lineTo(endX, by + bannerH)
  vg.stroke()
  vg.setStrokeGradient(nil)

  -- 5. Inner hairline frame borders
  local innerHalf = totalW * L.innerSpanFrac
  local innerStart = centerX - innerHalf
  local innerEnd = centerX + innerHalf
  local innerPadY = L.innerPadY
  th.inner.x0, th.inner.y0, th.inner.x1, th.inner.y1 = innerStart, by, innerEnd, by
  vg.setStrokeGradient(th.inner)
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(innerStart, by + innerPadY); vg.lineTo(innerEnd, by + innerPadY)
  vg.moveTo(innerStart, by + bannerH - innerPadY); vg.lineTo(innerEnd, by + bannerH - innerPadY)
  vg.stroke()
  vg.setStrokeGradient(nil)

  -- 6. 4 strictly symmetrical faceted diamond rivets
  local rivetOff = totalW * L.rivetOffFrac
  local rvOuter = isPortrait and 3.6 or 4.2
  local rvInner = isPortrait and 2.0 or 2.4
  local rvCol = th.rivet
  local rvFrm = th.rivetFrame
  for i = 1, 2 do
    local rx = centerX + RIVET_MULTS[i] * rivetOff
    -- Top rivet
    vg.setFillColor(rvFrm[1], rvFrm[2], rvFrm[3], 1)
    drawDiamond(rx, by, rvOuter, rvOuter); vg.fill()
    vg.setStrokeColor(th.crestRim[1], th.crestRim[2], th.crestRim[3], 0.85)
    vg.setLineWidth(0.9); vg.stroke()
    vg.setFillColor(rvCol[1], rvCol[2], rvCol[3], 1)
    drawDiamond(rx, by, rvInner, rvInner); vg.fill()
    -- Bottom rivet
    vg.setFillColor(rvFrm[1], rvFrm[2], rvFrm[3], 1)
    drawDiamond(rx, by + bannerH, rvOuter, rvOuter); vg.fill()
    vg.setStrokeColor(th.crestRim[1], th.crestRim[2], th.crestRim[3], 0.85)
    vg.setLineWidth(0.9); vg.stroke()
    vg.setFillColor(rvCol[1], rvCol[2], rvCol[3], 1)
    drawDiamond(rx, by + bannerH, rvInner, rvInner); vg.fill()
  end

  -- 7. Bottom-center counterweight diamond for vertical symmetry
  local cSc = L.crestScale
  vg.push()
  vg.translate(centerX, by + bannerH)
  vg.scale(cSc, cSc)
  vg.setFillColor(rvFrm[1], rvFrm[2], rvFrm[3], 1)
  drawDiamond(0, 0, 6.5, 4.5); vg.fill()
  vg.setStrokeColor(th.crestRim[1], th.crestRim[2], th.crestRim[3], 0.95)
  vg.setLineWidth(1.2); vg.stroke()
  vg.setFillColor(th.crestCore[1], th.crestCore[2], th.crestCore[3], 1)
  vg.fillCircle(0, 0, 1.8, 10)
  vg.pop()

  -- 8. Exclusive Gothic-Ink heraldic crest at top-center
  drawBossCrest(bid, centerX, by, cSc)

  vg.pop()

  -- 9. Unified 2-line monumental typography + flanking subtitle filigree
  local lg = love.graphics
  local tyBase = by + animOffsetY
  local textMaxW = L.textMaxW
  local boxX = centerX - textMaxW * 0.5

  -- Title (cinzel 900, UTF-8 uppercase, shrinks tracking first then font size)
  local titleText = theme.utf8Upper(i18n.t(th.titleKey))
  local tSize = L.titleSize
  local tTrack = L.titleTrack
  local tFont = theme.font("cinzel", tSize, 900)
  while tTrack > 0 and theme.measureTrackedText(titleText, tFont, tTrack) > textMaxW do
    tTrack = math_max(0, tTrack - 0.4)
  end
  while tSize > L.titleMinSize and theme.measureTrackedText(titleText, tFont, tTrack) > textMaxW do
    tSize = tSize - 1
    tFont = theme.font("cinzel", tSize, 900)
  end
  local titleY = tyBase + L.titleYOff - tFont:getHeight() * 0.5
  TMP_COL_BLACK[4] = 0.88 * alpha
  TMP_COL_SHADOW[1], TMP_COL_SHADOW[2], TMP_COL_SHADOW[3], TMP_COL_SHADOW[4] = th.shadow[1], th.shadow[2], th.shadow[3], th.shadow[4] * alpha
  TMP_COL_TITLE[1], TMP_COL_TITLE[2], TMP_COL_TITLE[3], TMP_COL_TITLE[4] = th.titleCol[1], th.titleCol[2], th.titleCol[3], alpha
  theme.drawTrackedText(titleText, boxX, titleY + 2, textMaxW, tFont, TMP_COL_BLACK, "center", tTrack)
  theme.drawTrackedText(titleText, boxX, titleY + 1, textMaxW, tFont, TMP_COL_SHADOW, "center", tTrack)
  theme.drawTrackedText(titleText, boxX, titleY, textMaxW, tFont, TMP_COL_TITLE, "center", tTrack)

  -- Subtitle (cinzel 700, UTF-8 uppercase, tracked with flanking 4-point stars + micro-rules)
  local subText = theme.utf8Upper(i18n.t(th.subKey))
  local subMaxW = math_max(40, textMaxW - 36)
  local sSize = L.subSize
  local sTrack = L.subTrack
  local subFont = theme.font("cinzel", sSize, 700)
  while sTrack > 0.6 and theme.measureTrackedText(subText, subFont, sTrack) > subMaxW do
    sTrack = math_max(0.6, sTrack - 0.5)
  end
  while sSize > L.subMinSize and theme.measureTrackedText(subText, subFont, sTrack) > subMaxW do
    sSize = sSize - 1
    subFont = theme.font("cinzel", sSize, 700)
  end
  local subW = theme.measureTrackedText(subText, subFont, sTrack)
  local subMidY = tyBase + L.subYOff
  local subY = subMidY - subFont:getHeight() * 0.5
  TMP_COL_BLACK[4] = 0.82 * alpha
  TMP_COL_SUB[1], TMP_COL_SUB[2], TMP_COL_SUB[3], TMP_COL_SUB[4] = th.subCol[1], th.subCol[2], th.subCol[3], alpha
  theme.drawTrackedText(subText, boxX, subY + 1, textMaxW, subFont, TMP_COL_BLACK, "center", sTrack)
  theme.drawTrackedText(subText, boxX, subY, textMaxW, subFont, TMP_COL_SUB, "center", sTrack)

  local starOff = subW * 0.5 + (isPortrait and 9 or 12)
  local starR = L.starR
  local ruleLen = L.ruleLen
  local drawRule = (subW + (starOff - subW * 0.5 + starR + 5 + ruleLen) * 2) <= (textMaxW + 10)
  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)
  for i = 1, 2 do
    local s = SIDES[i]
    local sx = centerX + s * starOff
    vg.setFillColor(th.subCol[1], th.subCol[2], th.subCol[3], 1)
    drawFourPointStar(sx, subMidY, starR, starR * 0.34)
    if drawRule then
      local r0 = sx + s * (starR + 4)
      local r1 = r0 + s * ruleLen
      vg.setStrokeColor(th.subCol[1], th.subCol[2], th.subCol[3], 0.58)
      vg.setLineWidth(1.0)
      vg.beginPath()
      vg.moveTo(r0, subMidY)
      vg.lineTo(r1, subMidY)
      vg.stroke()
    end
  end
  vg.pop()
  lg.setColor(1, 1, 1, 1)
end

-- Wave Transition Announcement Banner (inherits corrected getHudBottom)
function M.drawWaveAnnouncement(world, viewW, viewH, opts)
  local wa = world and world.waveAnnouncement
  if not wa or (wa.timer or 0) <= 0 then return end
  local maxT = math_max(1, wa.maxTimer or 180)
  local progress = clamp01(1 - wa.timer / maxT)
  local inEase = smoothstep(progress / 0.16)
  local outEase = smoothstep((1 - progress) / 0.18)
  local alpha = inEase * outEase
  if opts and opts.static then
    inEase, outEase, alpha = 1, 1, 1
  end
  if alpha <= 0.001 then return end

  local isCompactH = viewH < 520
  local hudBottom = (opts and opts.hudBottom) or getHudBottom(viewW, viewH)
  local bannerW = math_min(560, math_floor(viewW * 0.92))
  local bannerH = isCompactH and 42 or 52
  local bx = (viewW - bannerW) * 0.5
  local safeTop = hudBottom + (isCompactH and 8 or 14)
  local by = (opts and opts.overrideY) or math_max(safeTop, math_floor(viewH * (isCompactH and 0.12 or 0.15)))
  local fadeWing = isCompactH and 50 or 120
  local totalW = bannerW + fadeWing * 2
  local startX = bx - fadeWing
  local endX = bx + bannerW + fadeWing
  local animOffsetY = (1 - inEase) * -8 + (1 - outEase) * -6
  local tyBase = by + animOffsetY

  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)

  G_WAVE_BG.x0, G_WAVE_BG.y0, G_WAVE_BG.x1, G_WAVE_BG.y1 = startX, tyBase, endX, tyBase
  vg.setFillGradient(G_WAVE_BG)
  vg.fillRect(startX, tyBase, totalW, bannerH)
  vg.setFillGradient(nil)

  G_WAVE_BORDER.x0, G_WAVE_BORDER.y0, G_WAVE_BORDER.x1, G_WAVE_BORDER.y1 = startX, tyBase, endX, tyBase
  vg.setStrokeGradient(G_WAVE_BORDER)
  vg.setLineWidth(1.6)
  vg.beginPath()
  vg.moveTo(startX + fadeWing * 0.3, tyBase); vg.lineTo(endX - fadeWing * 0.3, tyBase)
  vg.moveTo(startX + fadeWing * 0.3, tyBase + bannerH); vg.lineTo(endX - fadeWing * 0.3, tyBase + bannerH)
  vg.stroke()
  vg.setStrokeGradient(nil)

  -- Title text auto-scaling + flanking vector fleur-de-lis
  local waveTitle = theme.utf8Upper(i18n.t("match.wave." .. tostring(wa.index or 1)))
  local fSize = isCompactH and 14 or 18
  local tFont = theme.font("cinzel", fSize, 700)
  local maxTextW = bannerW - 72
  while tFont:getWidth(waveTitle) > maxTextW and fSize > 11 do
    fSize = fSize - 1
    tFont = theme.font("cinzel", fSize, 700)
  end
  local textW = tFont:getWidth(waveTitle)
  local titleX = viewW * 0.5
  local titleMidY = tyBase + (isCompactH and 15 or 20)
  local iconOff = textW * 0.5 + 14
  drawFleurDeLis(titleX - iconOff, titleMidY, isCompactH and 6 or 7.5, 241/255, 196/255, 15/255, 1)
  drawFleurDeLis(titleX + iconOff, titleMidY, isCompactH and 6 or 7.5, 241/255, 196/255, 15/255, 1)
  vg.pop()

  local lg = love.graphics
  local ty = titleMidY - tFont:getHeight() * 0.5
  lg.setFont(tFont)
  lg.setColor(0, 0, 0, 0.85 * alpha)
  lg.printf(waveTitle, 0, ty + 1.5, viewW + 2, "center")
  lg.setColor(241/255, 196/255, 15/255, 0.35 * alpha)
  lg.printf(waveTitle, 0, ty + 1, viewW, "center")
  lg.setColor(241/255, 196/255, 15/255, alpha)
  lg.printf(waveTitle, 0, ty, viewW, "center")

  if (not isCompactH) or viewH > 370 then
    local subFont = theme.font("italic", 10.5, 400)
    local subText = i18n.t("match.canvas.survive")
    local sy = tyBase + (isCompactH and 29 or 37) - subFont:getHeight() * 0.5
    lg.setFont(subFont)
    lg.setColor(0, 0, 0, 0.70 * alpha)
    lg.printf(subText, 1, sy + 1, viewW, "center")
    lg.setColor(223/255, 228/255, 234/255, alpha)
    lg.printf(subText, 0, sy, viewW, "center")
  end
  lg.setColor(1, 1, 1, 1)
end

return M
