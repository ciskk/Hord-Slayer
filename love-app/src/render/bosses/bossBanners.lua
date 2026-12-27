-- love-app/src/render/bosses/bossBanners.lua
-- 1:1 GPU vector port of all 4 Boss Intro Banners (vampireLord, abyssalMonolith,
-- supremeReaper, abyssSovereign/introEffects.js) and the Wave Transition Banner (renderer.js).

local vg = require("src.render.vg")
local i18n = require("src.core.i18n")
local theme = require("src.ui.theme")

local M = {}

local math_sin = math.sin
local math_min = math.min
local math_max = math.max
local math_floor = math.floor

local function clamp01(v)
  if v < 0 then return 0 elseif v > 1 then return 1 end
  return v
end

local function smoothstep(v)
  local t = clamp01(v)
  return t * t * (3 - 2 * t)
end

local function envelope(p, start, attack, release, finish)
  return smoothstep((p - start) / attack) * (1 - smoothstep((p - release) / (finish - release)))
end

local function getHudBottom(viewW, viewH)
  local isVertical = (viewH > viewW) or (viewW < 640)
  local isCompactH = viewH < 520
  if isVertical then return 118 end
  if isCompactH then return 84 end
  return 106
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

-- Crisp vector golden heraldic fleur-de-lis (replaces TTF glyph)
local function drawFleurDeLis(cx, cy, sz, r, g, b, a)
  vg.setFillColor(r, g, b, a)
  -- Center petal
  vg.beginPath()
  vg.moveTo(cx, cy - sz)
  vg.quadraticCurveTo(cx + sz * 0.42, cy - sz * 0.25, cx, cy + sz * 0.35, 6)
  vg.quadraticCurveTo(cx - sz * 0.42, cy - sz * 0.25, cx, cy - sz, 6)
  vg.closePath()
  vg.fill()
  -- Left petal
  vg.beginPath()
  vg.moveTo(cx - sz * 0.08, cy + sz * 0.25)
  vg.quadraticCurveTo(cx - sz * 0.85, cy - sz * 0.15, cx - sz * 0.62, cy - sz * 0.42, 6)
  vg.quadraticCurveTo(cx - sz * 0.28, cy - sz * 0.08, cx - sz * 0.08, cy + sz * 0.25, 6)
  vg.closePath()
  vg.fill()
  -- Right petal
  vg.beginPath()
  vg.moveTo(cx + sz * 0.08, cy + sz * 0.25)
  vg.quadraticCurveTo(cx + sz * 0.85, cy - sz * 0.15, cx + sz * 0.62, cy - sz * 0.42, 6)
  vg.quadraticCurveTo(cx + sz * 0.28, cy - sz * 0.08, cx + sz * 0.08, cy + sz * 0.25, 6)
  vg.closePath()
  vg.fill()
  -- Crossbar band + base stem
  vg.fillRect(cx - sz * 0.52, cy + sz * 0.20, sz * 1.04, sz * 0.18)
  vg.beginPath()
  vg.moveTo(cx - sz * 0.18, cy + sz * 0.38)
  vg.lineTo(cx + sz * 0.18, cy + sz * 0.38)
  vg.lineTo(cx, cy + sz * 0.88)
  vg.closePath()
  vg.fill()
end

-- Pre-compiled static gradients (zero GC per frame)
local G_INNER_GOLD_12 = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, { 241/255, 196/255, 15/255, 0 } },
  { 0.20, { 241/255, 196/255, 15/255, 0.45 } },
  { 0.50, { 1, 234/255, 167/255, 0.75 } },
  { 0.80, { 241/255, 196/255, 15/255, 0.45 } },
  { 1.00, { 241/255, 196/255, 15/255, 0 } },
}))

local G_INNER_GOLD_3 = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, { 241/255, 196/255, 15/255, 0 } },
  { 0.20, { 241/255, 196/255, 15/255, 0.40 } },
  { 0.50, { 1, 234/255, 167/255, 0.70 } },
  { 0.80, { 241/255, 196/255, 15/255, 0.40 } },
  { 1.00, { 241/255, 196/255, 15/255, 0 } },
}))

local G_BOSS_THEMES = {
  [1] = {
    bg = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
      { 0.00, { 12/255, 1/255, 3/255, 0 } },
      { 0.12, { 20/255, 2/255, 6/255, 0.22 } },
      { 0.28, { 38/255, 4/255, 11/255, 0.90 } },
      { 0.50, { 64/255, 5/255, 18/255, 0.98 } },
      { 0.72, { 38/255, 4/255, 11/255, 0.90 } },
      { 0.88, { 20/255, 2/255, 6/255, 0.22 } },
      { 1.00, { 12/255, 1/255, 3/255, 0 } },
    })),
    border = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
      { 0.00, { 1, 23/255, 68/255, 0 } },
      { 0.18, { 1, 23/255, 68/255, 0.65 } },
      { 0.35, { 1, 23/255, 68/255, 0.95 } },
      { 0.50, { 1, 107/255, 129/255, 1.0 } },
      { 0.65, { 1, 23/255, 68/255, 0.95 } },
      { 0.82, { 1, 23/255, 68/255, 0.65 } },
      { 1.00, { 1, 23/255, 68/255, 0 } },
    })),
    inner = G_INNER_GOLD_12,
    rivet = { 1, 23/255, 68/255 },
    shadow = { 1, 23/255, 68/255, 0.50 },
    subCol = { 241/255, 196/255, 15/255 },
    titleKey = "match.canvas.vampire",
    subKey = "match.canvas.vampireSub",
    height = 96,
  },
  [2] = {
    bg = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
      { 0.00, { 12/255, 6/255, 4/255, 0 } },
      { 0.12, { 25/255, 12/255, 6/255, 0.22 } },
      { 0.28, { 40/255, 16/255, 6/255, 0.90 } },
      { 0.50, { 54/255, 18/255, 6/255, 0.98 } },
      { 0.72, { 40/255, 16/255, 6/255, 0.90 } },
      { 0.88, { 25/255, 12/255, 6/255, 0.22 } },
      { 1.00, { 12/255, 6/255, 4/255, 0 } },
    })),
    border = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
      { 0.00, { 230/255, 126/255, 34/255, 0 } },
      { 0.18, { 230/255, 126/255, 34/255, 0.65 } },
      { 0.35, { 230/255, 126/255, 34/255, 0.95 } },
      { 0.50, { 243/255, 156/255, 18/255, 1.0 } },
      { 0.65, { 230/255, 126/255, 34/255, 0.95 } },
      { 0.82, { 230/255, 126/255, 34/255, 0.65 } },
      { 1.00, { 230/255, 126/255, 34/255, 0 } },
    })),
    inner = G_INNER_GOLD_12,
    rivet = { 230/255, 126/255, 34/255 },
    shadow = { 230/255, 126/255, 34/255, 0.50 },
    subCol = { 241/255, 196/255, 15/255 },
    titleKey = "match.canvas.monolith",
    subKey = "match.canvas.monolithSub",
    height = 98,
  },
  [3] = {
    bg = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
      { 0.00, { 2/255, 5/255, 9/255, 0 } },
      { 0.12, { 4/255, 10/255, 16/255, 0.22 } },
      { 0.28, { 6/255, 18/255, 28/255, 0.90 } },
      { 0.50, { 9/255, 28/255, 40/255, 0.98 } },
      { 0.72, { 6/255, 18/255, 28/255, 0.90 } },
      { 0.88, { 4/255, 10/255, 16/255, 0.22 } },
      { 1.00, { 2/255, 5/255, 9/255, 0 } },
    })),
    border = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
      { 0.00, { 0, 206/255, 201/255, 0 } },
      { 0.18, { 0, 206/255, 201/255, 0.65 } },
      { 0.35, { 0, 206/255, 201/255, 0.95 } },
      { 0.50, { 129/255, 236/255, 236/255, 1.0 } },
      { 0.65, { 0, 206/255, 201/255, 0.95 } },
      { 0.82, { 0, 206/255, 201/255, 0.65 } },
      { 1.00, { 0, 206/255, 201/255, 0 } },
    })),
    inner = G_INNER_GOLD_3,
    rivet = { 0, 206/255, 201/255 },
    shadow = { 0, 206/255, 201/255, 0.50 },
    subCol = { 129/255, 236/255, 236/255 },
    topKey = "match.canvas.reaperTop",
    titleKey = "match.canvas.reaper",
    subKey = "match.canvas.reaperSub",
    height = 100,
  },
  [5] = {
    bg = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
      { 0.00, { 13/255, 9/255, 5/255, 0 } },
      { 0.12, { 27/255, 18/255, 9/255, 0.24 } },
      { 0.28, { 46/255, 30/255, 15/255, 0.90 } },
      { 0.50, { 66/255, 43/255, 20/255, 0.98 } },
      { 0.72, { 46/255, 30/255, 15/255, 0.90 } },
      { 0.88, { 27/255, 18/255, 9/255, 0.24 } },
      { 1.00, { 13/255, 9/255, 5/255, 0 } },
    })),
    border = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
      { 0.00, { 212/255, 166/255, 86/255, 0 } },
      { 0.18, { 212/255, 166/255, 86/255, 0.65 } },
      { 0.35, { 232/255, 197/255, 136/255, 0.95 } },
      { 0.50, { 250/255, 232/255, 174/255, 1.0 } },
      { 0.65, { 232/255, 197/255, 136/255, 0.95 } },
      { 0.82, { 212/255, 166/255, 86/255, 0.65 } },
      { 1.00, { 212/255, 166/255, 86/255, 0 } },
    })),
    inner = G_INNER_GOLD_12,
    rivet = { 232/255, 197/255, 136/255 },
    shadow = { 212/255, 166/255, 86/255, 0.52 },
    subCol = { 232/255, 197/255, 136/255 },
    titleKey = "match.canvas.sandworm",
    subKey = "match.canvas.sandwormSub",
    height = 98,
  },
}

local G_B4_GLOW = vg.radialGradientCompiled(0, 0, 0, 0, 0, 1, vg.compileStops({
  { 0.00, { 3/255, 5/255, 14/255, 0.96 } },
  { 0.24, { 3/255, 5/255, 14/255, 0.69 } },
  { 0.60, { 3/255, 5/255, 14/255, 0.22 } },
  { 0.88, { 3/255, 5/255, 14/255, 0.025 } },
  { 1.00, { 3/255, 5/255, 14/255, 0 } },
}))

local G_B4_RULE = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, { 146/255, 207/255, 209/255, 0 } },
  { 0.28, { 146/255, 207/255, 209/255, 0.65 } },
  { 0.50, { 221/255, 198/255, 157/255, 0.90 } },
  { 0.72, { 146/255, 207/255, 209/255, 0.65 } },
  { 1.00, { 146/255, 207/255, 209/255, 0 } },
}))

local G_B4_LETTER = vg.linearGradientCompiled(0, -16, 0, 16, vg.compileStops({
  { 0.00, { 1, 1, 1, 1 } },
  { 0.50, { 227/255, 246/255, 238/255, 1 } },
  { 1.00, { 180/255, 199/255, 201/255, 1 } },
}))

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

-- Boss 4 title card (introEffects.js:363-409)
local function drawBoss4Banner(boss, viewW, viewH)
  local p
  if boss.actionState == "SPAWN_INTRO" and (boss.introDuration or 0) > 0 then
    p = clamp01(1 - (boss.introTimer or 0) / boss.introDuration)
  else
    local maxT = math_max(1, boss.titleMaxTimer or 210)
    local tp = clamp01(1 - (boss.titleTimer or 0) / maxT)
    p = 0.58 + tp * (0.97 - 0.58)
  end

  local alpha = envelope(p, 0.58, 0.07, 0.91, 0.97)
  if alpha <= 0.001 then return end

  local compact = viewH < 520
  local available = math_max(1, math_min(620, viewW - 48))
  local cx = viewW * 0.5
  local cy = viewH * 0.79 + (1 - smoothstep((p - 0.58) / 0.07)) * 8

  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)

  -- Soft radial backdrop glow
  vg.push()
  vg.translate(cx, cy)
  vg.scale(math_min(viewW * 0.48, 430), compact and 40 or 56)
  vg.setFillGradient(G_B4_GLOW)
  vg.fillRect(-1, -1, 2, 2)
  vg.setFillGradient(nil)
  vg.pop()

  -- Expanding split horizontal rule + center diamond
  local ruleY = cy - (compact and 32 or 42)
  local spread = smoothstep((p - 0.58) / 0.10)
  G_B4_RULE.x0, G_B4_RULE.y0 = cx - available * 0.5, 0
  G_B4_RULE.x1, G_B4_RULE.y1 = cx + available * 0.5, 0
  vg.setStrokeGradient(G_B4_RULE)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(cx - available * 0.5 * spread, ruleY)
  vg.lineTo(cx - 8, ruleY)
  vg.moveTo(cx + 8, ruleY)
  vg.lineTo(cx + available * 0.5 * spread, ruleY)
  vg.stroke()
  vg.setStrokeGradient(nil)

  vg.setFillColor(223/255, 201/255, 167/255, 1)
  drawDiamond(cx, ruleY, 1.65, 3)
  vg.fill()
  vg.setStrokeColor(1, 240/255, 204/255, 1)
  vg.setLineWidth(1.0)
  vg.stroke()
  vg.pop()

  -- Typography
  local lg = love.graphics
  local catFont = theme.font("mono", compact and 8 or 10, 500)
  lg.setFont(catFont)
  lg.setColor(163/255, 200/255, 206/255, alpha)
  local catText = i18n.t("match.canvas.cataclysm")
  lg.printf(catText, cx - available * 0.5, cy - (compact and 19 or 24) - catFont:getHeight() * 0.5, available, "center")

  local title = i18n.t("creatures.BOSS_4.name"):upper()
  local fSize = compact and 24 or 32
  local tFont = theme.font("cinzel", fSize, 600)
  while tFont:getWidth(title) > available and fSize > 14 do
    fSize = fSize - 1
    tFont = theme.font("cinzel", fSize, 600)
  end
  lg.setFont(tFont)
  local ty = cy - tFont:getHeight() * 0.5
  lg.setColor(0, 0, 0, 0.90 * alpha)
  lg.printf(title, cx - available * 0.5, ty + 2, available, "center")
  lg.setColor(227/255, 246/255, 238/255, alpha)
  lg.printf(title, cx - available * 0.5, ty, available, "center")

  local subFont = theme.font("italic", compact and 10 or 12, 400)
  lg.setFont(subFont)
  lg.setColor(206/255, 191/255, 166/255, alpha)
  lg.printf(i18n.t("match.canvas.voidLord"), cx - available * 0.5, cy + (compact and 20 or 27) - subFont:getHeight() * 0.5, available, "center")
  lg.setColor(1, 1, 1, 1)
end

-- Bosses 1, 2, 3 fade-wing banners
function M.drawBossTitleBanner(boss, viewW, viewH, frameCount, opts)
  if not boss or (boss.titleTimer or 0) <= 0 then return end
  local bid = boss.bossId or 1
  if bid == 4 then
    drawBoss4Banner(boss, viewW, viewH)
    return
  end

  local th = G_BOSS_THEMES[bid] or G_BOSS_THEMES[1]
  local maxT = math_max(1, boss.titleMaxTimer or 180)
  local tp = 1 - math_max(0, boss.titleTimer / maxT)
  local inEase = smoothstep(tp / 0.18)
  local outEase = smoothstep((1 - tp) / 0.22)
  local alpha = inEase * outEase
  if alpha <= 0.001 then return end

  local fc = frameCount or 0
  local isVertical = (viewH > viewW) or (viewW < 640)
  local isCompactH = viewH < 520
  local hudBottom = (opts and opts.hudBottom) or getHudBottom(viewW, viewH)

  local centerX = viewW * 0.5
  local contentW = isVertical and math_min(viewW - 24, 380)
    or (isCompactH and math_min(viewW - 48, 680) or math_min(viewW - 64, 880))
  local bannerH = isVertical and 62 or (isCompactH and 58 or th.height)
  local fadeWing = isVertical and 50 or math_max(160, viewW * 0.22)
  local totalW = contentW + fadeWing * 2
  local startX = centerX - totalW * 0.5
  local endX = centerX + totalW * 0.5

  local calcY = math_floor(viewH * 0.5 - bannerH - (isVertical and 45 or (isCompactH and 20 or 75)) + 0.5)
  if bid == 5 then
    calcY = hudBottom + (isVertical and 20 or (isCompactH and 6 or 10))
  elseif bid == 1 or bid == 2 then
    calcY = hudBottom + (isVertical and 22 or (isCompactH and 8 or 12))
  end
  local by = (opts and opts.overrideY) or math_max(hudBottom + 8, calcY)
  local centerY = by + bannerH * 0.5

  local animOffsetY = (1 - inEase) * -12 + (1 - outEase) * -8 + math_sin(fc * 0.04) * 1.5
  local animScaleX = (0.93 + 0.07 * inEase) * (1.0 + (1 - outEase) * 0.025)
  if opts and opts.static then
    animOffsetY, animScaleX, alpha = 0, 1.0, 1.0
  end

  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)
  vg.translate(centerX, centerY + animOffsetY)
  vg.scale(animScaleX, 1.0)
  vg.translate(-centerX, -centerY)

  -- 1. 7-stop velvet background with extended fade wings
  th.bg.x0, th.bg.y0, th.bg.x1, th.bg.y1 = startX, by, endX, by
  vg.setFillGradient(th.bg)
  vg.fillRect(startX, by, totalW, bannerH)
  vg.setFillGradient(nil)

  -- 2. Tapered neon top & bottom borders
  local lineStart = startX + fadeWing * 0.25
  local lineEnd = endX - fadeWing * 0.25
  th.border.x0, th.border.y0, th.border.x1, th.border.y1 = lineStart, by, lineEnd, by
  vg.setStrokeGradient(th.border)
  vg.setLineWidth(isVertical and 2.0 or (bid == 1 and 2.6 or 2.8))
  vg.beginPath()
  vg.moveTo(lineStart, by); vg.lineTo(lineEnd, by)
  vg.moveTo(lineStart, by + bannerH); vg.lineTo(lineEnd, by + bannerH)
  vg.stroke()
  vg.setStrokeGradient(nil)

  -- 3. Inner gold hairline borders
  local innerStart = centerX - contentW * 0.44
  local innerEnd = centerX + contentW * 0.44
  local innerPadY = isVertical and 3.5 or 5
  th.inner.x0, th.inner.y0, th.inner.x1, th.inner.y1 = innerStart, by, innerEnd, by
  vg.setStrokeGradient(th.inner)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.moveTo(innerStart, by + innerPadY); vg.lineTo(innerEnd, by + innerPadY)
  vg.moveTo(innerStart, by + bannerH - innerPadY); vg.lineTo(innerEnd, by + bannerH - innerPadY)
  vg.stroke()
  vg.setStrokeGradient(nil)

  -- 4. 4 heraldic diamond rivets
  vg.setFillColor(th.rivet[1], th.rivet[2], th.rivet[3], 1)
  for _, ox in ipairs({ -contentW * 0.42, contentW * 0.42 }) do
    drawDiamond(centerX + ox + 3, by, 3, 3); vg.fill()
    drawDiamond(centerX + ox + 3, by + bannerH, 3, 3); vg.fill()
  end

  -- 5. Top-center exclusive crest per boss
  if bid == 1 then
    vg.setFillColor(241/255, 196/255, 15/255, 1)
    drawDiamond(centerX, by, 10, 8); vg.fill()
    vg.setFillColor(1, 23/255, 68/255, 1)
    vg.fillCircle(centerX, by, 3.5, 14)
  elseif bid == 2 then
    vg.setFillColor(30/255, 39/255, 46/255, 1)
    drawDiamond(centerX, by, 12, 10); vg.fill()
    vg.setStrokeColor(243/255, 156/255, 18/255, 1)
    vg.setLineWidth(1.6)
    vg.stroke()
    vg.setFillColor(1, 121/255, 63/255, 1)
    vg.fillCircle(centerX, by, 3.5, 14)
  elseif bid == 3 then
    vg.setStrokeColor(0, 206/255, 201/255, 0.85)
    vg.setLineWidth(1.6)
    vg.beginPath()
    vg.moveTo(centerX - 12, by - 1); vg.lineTo(centerX - 26, by - 6); vg.lineTo(centerX - 18, by + 2)
    vg.moveTo(centerX + 12, by - 1); vg.lineTo(centerX + 26, by - 6); vg.lineTo(centerX + 18, by + 2)
    vg.stroke()
    vg.setFillColor(241/255, 196/255, 15/255, 1)
    drawDiamond(centerX, by - 1, 12, 9); vg.fill()
    vg.setFillColor(0, 206/255, 201/255, 1)
    vg.fillCircle(centerX, by - 1, 4.0, 14)
    vg.setFillColor(1, 1, 1, 1)
    vg.fillCircle(centerX, by - 1, 1.8, 10)
  elseif bid == 5 then
    -- Exclusive Gothic-Ink 4-mandible sandstone crest + acid-gold core
    for _, side in ipairs({ -1, 1 }) do
      -- Upper curved mandible pincer
      vg.beginPath()
      vg.moveTo(centerX + side * 8, by - 3)
      vg.quadraticCurveTo(centerX + side * 20, by - 9, centerX + side * 25, by - 1, 6)
      vg.quadraticCurveTo(centerX + side * 16, by - 2, centerX + side * 9, by + 2, 6)
      vg.closePath()
      vg.setFillColor(239/255, 226/255, 196/255, 1); vg.fill()
      vg.setStrokeColor(26/255, 18/255, 10/255, 1); vg.setLineWidth(1.3); vg.stroke()
      -- Inner bevel shade on upper mandible
      vg.beginPath()
      vg.moveTo(centerX + side * 10, by + 1)
      vg.quadraticCurveTo(centerX + side * 18, by - 2, centerX + side * 24, by - 1, 5)
      vg.quadraticCurveTo(centerX + side * 16, by - 3, centerX + side * 9, by - 1, 5)
      vg.closePath()
      vg.setFillColor(191/255, 160/255, 106/255, 0.85); vg.fill()

      -- Lower curved mandible pincer
      vg.beginPath()
      vg.moveTo(centerX + side * 7, by + 2)
      vg.quadraticCurveTo(centerX + side * 14, by + 8, centerX + side * 17, by + 4, 5)
      vg.quadraticCurveTo(centerX + side * 12, by + 3, centerX + side * 7, by + 0, 5)
      vg.closePath()
      vg.setFillColor(239/255, 226/255, 196/255, 1); vg.fill()
      vg.setStrokeColor(26/255, 18/255, 10/255, 1); vg.setLineWidth(1.2); vg.stroke()
    end
    vg.setFillColor(38/255, 25/255, 13/255, 1)
    drawDiamond(centerX, by, 11, 9); vg.fill()
    vg.setStrokeColor(232/255, 197/255, 136/255, 1); vg.setLineWidth(1.6); vg.stroke()
    vg.setFillColor(200/255, 245/255, 96/255, 1)
    vg.fillCircle(centerX, by, 3.8, 14)
    vg.setFillColor(1, 248/255, 204/255, 0.95)
    vg.fillCircle(centerX - 0.9, by - 0.9, 1.5, 10)
  end

  vg.pop()

  -- 6. Typography (rendered directly at translated screen coordinates with alpha)
  local lg = love.graphics
  local tyBase = by + animOffsetY
  if bid == 3 then
    local topFont = theme.font("cinzel", isVertical and 8.5 or 10.5, 800)
    local topText = i18n.t(th.topKey)
    theme.drawTrackedText(topText, centerX - contentW * 0.5, tyBase + (isVertical and 15 or 20) - topFont:getHeight() * 0.5, contentW, topFont, { 129/255, 236/255, 236/255, 0.80 * alpha }, "center", isVertical and 2 or 4)

    local tSize = isVertical and 20 or 32
    local tFont = theme.font("cinzel", tSize, 900)
    local titleText = i18n.t(th.titleKey)
    while tFont:getWidth(titleText) > contentW - 24 and tSize > 14 do
      tSize = tSize - 1
      tFont = theme.font("cinzel", tSize, 900)
    end
    local titleY = tyBase + (isVertical and 34 or 50) - tFont:getHeight() * 0.5
    lg.setFont(tFont)
    lg.setColor(th.shadow[1], th.shadow[2], th.shadow[3], th.shadow[4] * alpha)
    lg.printf(titleText, centerX - contentW * 0.5 + 1, titleY + 1.5, contentW, "center")
    lg.setColor(1, 1, 1, alpha)
    lg.printf(titleText, centerX - contentW * 0.5, titleY, contentW, "center")

    local subFont = theme.font("cinzel", isVertical and 9 or 12, 700)
    local subText = i18n.t(th.subKey):gsub("\226\156\166", ""):match("^%s*(.-)%s*$") or ""
    local subTrack = isVertical and 2 or 5
    while subTrack > 1 and theme.measureTrackedText(subText, subFont, subTrack) > contentW - 44 do
      subTrack = subTrack - 0.5
    end
    local subMidY = tyBase + (isVertical and 51 or 78)
    local subW = theme.measureTrackedText(subText, subFont, subTrack)
    theme.drawTrackedText(subText, centerX - contentW * 0.5, subMidY - subFont:getHeight() * 0.5, contentW, subFont, { th.subCol[1], th.subCol[2], th.subCol[3], alpha }, "center", subTrack)

    vg.push()
    vg.setIdentity()
    vg.setAlpha(alpha)
    vg.setFillColor(th.subCol[1], th.subCol[2], th.subCol[3], 1)
    local starOff = subW * 0.5 + 11
    local starR = isVertical and 4.0 or 5.0
    drawFourPointStar(centerX - starOff, subMidY, starR, starR * 0.34)
    drawFourPointStar(centerX + starOff, subMidY, starR, starR * 0.34)
    vg.pop()
  else
    local tSize = isVertical and 21 or 34
    local tFont = theme.font("cinzel", tSize, 900)
    local titleText = i18n.t(th.titleKey)
    while tFont:getWidth(titleText) > contentW - 24 and tSize > 14 do
      tSize = tSize - 1
      tFont = theme.font("cinzel", tSize, 900)
    end
    local titleY = tyBase + (isVertical and 23 or 37) - tFont:getHeight() * 0.5
    lg.setFont(tFont)
    lg.setColor(th.shadow[1], th.shadow[2], th.shadow[3], th.shadow[4] * alpha)
    lg.printf(titleText, centerX - contentW * 0.5 + 1, titleY + 1.5, contentW, "center")
    lg.setColor(1, 1, 1, alpha)
    lg.printf(titleText, centerX - contentW * 0.5, titleY, contentW, "center")

    local subFont = theme.font("cinzel", isVertical and 10 or 13, 700)
    local subText = i18n.t(th.subKey)
    local subTrack = isVertical and 3 or 6
    while subTrack > 0.8 and theme.measureTrackedText(subText, subFont, subTrack) > contentW - 24 do
      subTrack = subTrack - 0.5
    end
    theme.drawTrackedText(subText, centerX - contentW * 0.5, tyBase + (isVertical and 45 or 71) - subFont:getHeight() * 0.5, contentW, subFont, { th.subCol[1], th.subCol[2], th.subCol[3], alpha }, "center", subTrack)
  end
  lg.setColor(1, 1, 1, 1)
end

-- Wave Transition Announcement Banner (renderer.js:1284-1394)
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
  local waveTitle = i18n.t("match.wave." .. tostring(wa.index or 1)):upper()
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
