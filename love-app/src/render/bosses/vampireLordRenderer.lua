-- Boss 1: Lorde Vampírico — 1:1 GPU Vector Renderer
-- Faithful port of src/entities/bosses/vampireLord/render.js (world-space; screen banner stays in bossRegistry for Fase V17).

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local floor = math.floor
local random = math.random
local PI = math.pi
local TAU = PI * 2

-- ============================================================================
-- Pre-compiled gradient palettes & reusable descriptors (zero per-frame alloc)
-- ============================================================================
local function makeLinDesc(compiled)
  return {
    type = 1, x0 = 0, y0 = 0, x1 = 1, y1 = 0, r0 = 0, r1 = 0,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId
  }
end

local function makeRadDesc(compiled)
  return {
    type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
    stopCount = compiled.stopCount, stops = compiled.stops,
    colors = compiled.colors, stopsId = compiled.stopsId
  }
end

local function setLin(g, x0, y0, x1, y1)
  g.x0, g.y0, g.x1, g.y1 = x0, y0, x1, y1
  return g
end

local function setRad(g, x0, y0, r0, x1, y1, r1)
  g.x0, g.y0, g.r0, g.x1, g.y1, g.r1 = x0, y0, max(0, r0), x1, y1, max(0.001, r1)
  return g
end

local G_SEAL_GLOW = makeRadDesc(vg.compileStops({
  { 0.0, "rgba(255, 23, 68, 0.45)" },
  { 0.5, "rgba(142, 68, 173, 0.25)" },
  { 1.0, "rgba(0, 0, 0, 0)" },
}))

local G_RIFT = makeLinDesc(vg.compileStops({
  { 0.0, "rgba(255, 23, 68, 0)" },
  { 0.5, "rgba(255, 23, 68, 0.95)" },
  { 1.0, "rgba(255, 23, 68, 0)" },
}))

local G_ACT2_COL = makeLinDesc(vg.compileStops({
  { 0.0, "rgba(10, 1, 3, 0)" },
  { 0.2, "rgba(28, 2, 8, 0.85)" },
  { 0.5, "rgba(74, 5, 18, 0.95)" },
  { 0.8, "rgba(28, 2, 8, 0.85)" },
  { 1.0, "rgba(10, 1, 3, 0)" },
}))

local G_CROWN_SPIKE_NORMAL = makeLinDesc(vg.compileStops({
  { 0.0, "#141416" },
  { 0.5, "#323438" },
  { 1.0, "#f1c40f" },
}))
local G_CROWN_SPIKE_ENR = makeLinDesc(vg.compileStops({
  { 0.0, "#350610" },
  { 0.5, "#700c22" },
  { 1.0, "#ff1744" },
}))
local G_CROWN_SPIKE_VULN = makeLinDesc(vg.compileStops({
  { 0.0, "#0d0407" },
  { 0.5, "#240a12" },
  { 1.0, "#634c02" },
}))

local G_RUBY_GLOW_NORMAL = makeRadDesc(vg.compileStops({
  { 0.0, "rgba(231, 76, 60, 0.7)" },
  { 1.0, "rgba(0, 0, 0, 0)" },
}))
local G_RUBY_GLOW_ENR = makeRadDesc(vg.compileStops({
  { 0.0, "rgba(255, 0, 55, 0.85)" },
  { 1.0, "rgba(0, 0, 0, 0)" },
}))

local G_SEC_WING = makeRadDesc(vg.compileStops({
  { 0.0, "rgba(255, 23, 68, 0.75)" },
  { 0.5, "rgba(180, 15, 45, 0.85)" },
  { 1.0, "rgba(45, 3, 10, 0.9)" },
}))

local G_SSS_VULN = makeRadDesc(vg.compileStops({
  { 0.0, "rgba(45, 10, 20, 0.8)" },
  { 0.4, "rgba(25, 4, 10, 0.85)" },
  { 1.0, "rgba(12, 2, 5, 0.95)" },
}))
local G_SSS_ENR = makeRadDesc(vg.compileStops({
  { 0.0, "rgba(255, 40, 80, 0.92)" },
  { 0.35, "rgba(210, 15, 45, 0.90)" },
  { 0.75, "rgba(120, 8, 26, 0.92)" },
  { 1.0, "rgba(40, 3, 9, 0.98)" },
}))
local G_SSS_NORMAL = makeRadDesc(vg.compileStops({
  { 0.0, "rgba(255, 23, 68, 0.82)" },
  { 0.35, "rgba(150, 10, 35, 0.86)" },
  { 0.75, "rgba(74, 5, 18, 0.90)" },
  { 1.0, "rgba(22, 2, 6, 0.95)" },
}))

local G_WING_SHADE = makeLinDesc(vg.compileStops({
  { 0.0, "rgba(10, 1, 3, 0.85)" },
  { 1.0, "rgba(10, 1, 3, 0.2)" },
}))

local G_CUIRASS_NORMAL = makeLinDesc(vg.compileStops({
  { 0.0, "#2b0716" },
  { 0.5, "#18040d" },
  { 1.0, "#0c0206" },
}))
local G_CUIRASS_ENR = makeLinDesc(vg.compileStops({
  { 0.0, "#4a0815" },
  { 0.5, "#340510" },
  { 1.0, "#0c0206" },
}))
local G_CUIRASS_VULN = makeLinDesc(vg.compileStops({
  { 0.0, "#2b0716" },
  { 0.5, "#100307" },
  { 1.0, "#0c0206" },
}))

local G_BLOOD_SCYTHE = makeRadDesc(vg.compileStops({
  { 0.0, "#ffffff" },
  { 0.2, "#ff1744" },
  { 0.6, "#a30022" },
  { 1.0, "rgba(50, 2, 10, 0.9)" },
}))

local G_GROUND_MIST_NORMAL = makeRadDesc(vg.compileStops({
  { 0.0, "rgba(142, 68, 173, 0.38)" },
  { 0.65, "rgba(74, 5, 18, 0.18)" },
  { 1.0, "rgba(0, 0, 0, 0)" },
}))
local G_GROUND_MIST_ENR = makeRadDesc(vg.compileStops({
  { 0.0, "rgba(192, 57, 43, 0.48)" },
  { 0.65, "rgba(104, 8, 29, 0.25)" },
  { 1.0, "rgba(0, 0, 0, 0)" },
}))

local DASH_SEAL = { 8, 6 }

local CROWN_SPIKES = {
  { x = -11, w = 3.5, h = 8,  slant = -2 },
  { x = -6,  w = 4.0, h = 14, slant = -1 },
  { x = 0,   w = 5.0, h = 20, slant = 0 },
  { x = 6,   w = 4.0, h = 14, slant = 1 },
  { x = 11,  w = 3.5, h = 8,  slant = 2 },
}

local JABOT_TIERS = {
  { w = 16, h = 7,  yOff = 0, col = "#dcdde1", vulnCol = "#718093" },
  { w = 12, h = 13, yOff = 4, col = "#f5f6fa", vulnCol = "#8395a7" },
  { w = 8,  h = 18, yOff = 9, col = "#ffffff", vulnCol = "#95a5a6" },
}

-- ============================================================================
-- Helper: crisp stylized bat silhouette & 2-segment articulated bat
-- ============================================================================
local function drawBatShape(bx, by, halfSpan, topY, botY, flap)
  vg.beginPath()
  vg.moveTo(bx, by)
  vg.lineTo(bx - halfSpan, by + topY + flap)
  vg.lineTo(bx - 2, by + botY)
  vg.lineTo(bx + 2, by + botY)
  vg.lineTo(bx + halfSpan, by + topY + flap)
  vg.closePath()
  vg.fill()
end

local function drawArticulatedBat(bx, by, halfSpan, flap, tilt, alpha, bodyCol, eyeCol, rimCol)
  local a = (alpha ~= nil) and alpha or 1.0
  if a <= 0.005 then return end
  local hs = max(2, halfSpan or 8)
  local fl = flap or 0
  local elX = hs * 0.48
  local elY = -hs * 0.42 + fl * 0.55
  local tipX = hs
  local tipY = -hs * 0.14 + fl
  local m1X = hs * 0.62
  local m1Y = hs * 0.24 + fl * 0.42
  local m2X = hs * 0.28
  local m2Y = hs * 0.16 + fl * 0.16
  local headTop = -hs * 0.30
  local tailY = hs * 0.34

  vg.push()
  vg.translate(bx, by)
  if tilt and tilt ~= 0 then vg.rotate(tilt) end
  if a < 0.999 then vg.mulAlpha(a) end

  vg.setFillColor(bodyCol or "#0a0104")
  vg.beginPath()
  -- Head & pointed ears
  vg.moveTo(0, -hs * 0.14)
  vg.lineTo(-hs * 0.14, headTop)
  vg.lineTo(-hs * 0.18, -hs * 0.08)
  -- Left articulated wing (2-segment leading edge + 2 scalloped trailing cuts)
  vg.lineTo(-elX, elY)
  vg.lineTo(-tipX, tipY)
  vg.quadraticCurveTo(-hs * 0.78, hs * 0.08 + fl * 0.58, -m1X, m1Y)
  vg.quadraticCurveTo(-hs * 0.44, hs * 0.08 + fl * 0.28, -m2X, m2Y)
  vg.quadraticCurveTo(-hs * 0.16, hs * 0.26, 0, tailY)
  -- Right articulated wing (mirrored)
  vg.quadraticCurveTo(hs * 0.16, hs * 0.26, m2X, m2Y)
  vg.quadraticCurveTo(hs * 0.44, hs * 0.08 + fl * 0.28, m1X, m1Y)
  vg.quadraticCurveTo(hs * 0.78, hs * 0.08 + fl * 0.58, tipX, tipY)
  vg.lineTo(elX, elY)
  vg.lineTo(hs * 0.18, -hs * 0.08)
  vg.lineTo(hs * 0.14, headTop)
  vg.closePath()
  vg.fill()

  if rimCol then
    vg.setStrokeColor(rimCol)
    vg.setLineWidth(max(0.65, hs * 0.075))
    vg.beginPath()
    vg.moveTo(-tipX, tipY); vg.lineTo(-elX, elY); vg.lineTo(-hs * 0.18, -hs * 0.08)
    vg.moveTo(tipX, tipY); vg.lineTo(elX, elY); vg.lineTo(hs * 0.18, -hs * 0.08)
    vg.stroke()
  end

  if eyeCol then
    local er = max(0.7, hs * 0.08)
    vg.setFillColor(eyeCol)
    vg.fillRect(-hs * 0.11 - er * 0.5, -hs * 0.10, er, er)
    vg.fillRect(hs * 0.11 - er * 0.5, -hs * 0.10, er, er)
  end

  vg.pop()
end

local function drawGroundMistAndShadow(R, bob, fc, isEnraged, opts)
  local alpha = (opts and opts.alpha ~= nil) and opts.alpha or 1.0
  if alpha <= 0.005 then return end
  local faded = alpha < 0.999
  if faded then
    vg.push()
    vg.mulAlpha(alpha)
  end

  local mistPulse = sin(fc * 0.08) * 6
  local mistR = R * 1.15 + mistPulse
  vg.setFillGradient(setRad(isEnraged and G_GROUND_MIST_ENR or G_GROUND_MIST_NORMAL, 0, 42, 8, 0, 42, mistR))
  vg.fillEllipse(0, 42, mistR, 16, 0, 28)
  vg.setFillGradient(nil)

  vg.setFillColor("rgba(0, 0, 0, 0.58)")
  vg.fillEllipse(0, 42, max(2, R * 0.75 - bob * 0.4), 11, 0, 22)

  if faded then
    vg.pop()
  end
end

-- ============================================================================
-- 1. Summoning Circle & 4-Act Spawn Intro
-- ============================================================================
local function drawSummoningCircle(e, progress, fc)
  local R = (e.radius or 38) * 2.4
  local sealScale = min(1.0, progress * 2.2)
  local curR = R * sealScale
  if curR < 1 then return end
  local rot = fc * 0.02

  vg.push()
  vg.translate(0, 36)
  vg.scale(1, 0.46)

  -- Radial seal glow
  vg.setFillGradient(setRad(G_SEAL_GLOW, 0, 0, min(10, curR * 0.2), 0, 0, curR * 1.3))
  vg.fillCircle(0, 0, curR * 1.3, 40)
  vg.setFillGradient(nil)

  -- Outer crimson ring
  vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.4 + progress * 0.55)
  vg.setLineWidth(3.2)
  vg.strokeCircle(0, 0, curR, 40)

  -- Counter-rotating dashed inner ring
  vg.setStrokeColor("rgba(255, 107, 129, 0.75)")
  vg.setLineWidth(1.8)
  vg.setLineDash(DASH_SEAL)
  vg.setLineDashOffset(rot * 18)
  vg.strokeCircle(0, 0, curR * 0.82, 36)
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)

  -- Rotating 5-point pentagram & 8 orbiting rune squares
  vg.push()
  vg.rotate(rot)
  vg.setStrokeColor("rgba(255, 23, 68, 0.85)")
  vg.setLineWidth(2.4)
  vg.beginPath()
  local starR = curR * 0.78
  for i = 0, 4 do
    local a1 = (i * 2 * TAU) / 5 - PI * 0.5
    local a2 = ((i + 1) * 2 * TAU) / 5 - PI * 0.5
    if i == 0 then vg.moveTo(cos(a1) * starR, sin(a1) * starR) end
    vg.lineTo(cos(a2) * starR, sin(a2) * starR)
  end
  vg.stroke()

  for g = 0, 7 do
    local ga = (g * TAU) / 8 - rot * 1.5
    local gx = cos(ga) * curR * 0.92
    local gy = sin(ga) * curR * 0.92
    vg.setFillColor("#ff1744")
    vg.fillRect(gx - 2.5, gy - 2.5, 5, 5)
    vg.setStrokeColor("#ffffff")
    vg.setLineWidth(1.0)
    vg.strokeRect(gx - 2.5, gy - 2.5, 5, 5)
  end
  vg.pop()

  -- 8 radial blood channels
  vg.setStrokeColor("rgba(255, 71, 87, 0.65)")
  vg.setLineWidth(1.6)
  for c = 0, 7 do
    local cAng = (c * TAU) / 8 + rot * 0.4
    vg.beginPath()
    vg.moveTo(0, 0)
    vg.lineTo(cos(cAng) * curR, sin(cAng) * curR)
    vg.stroke()
  end

  vg.pop()
end

-- ============================================================================
-- 2. Crown, Jabot, Wings, Cape, Armor, Head, Claws & Blood Scythe
-- ============================================================================
local function drawImperialCrown(headY, _bob, fc, isVuln, isEnraged, opts)
  vg.push()
  local dim = isVuln or (opts and opts.dim)
  local rubyFlare = (opts and opts.rubyFlare) or 0
  local crownBaseY = headY - 15
  local pulse = sin(fc * (isEnraged and 0.22 or 0.12))

  local goldTrim = dim and "#634c02" or (isEnraged and "#ff4757" or "#f1c40f")
  local ironBase = dim and "#0d0407" or (isEnraged and "#350610" or "#141416")
  local spikeGrad = dim and G_CROWN_SPIKE_VULN or (isEnraged and G_CROWN_SPIKE_ENR or G_CROWN_SPIKE_NORMAL)

  -- 1. Gothic diadem arch
  vg.setFillColor(ironBase)
  vg.beginPath()
  vg.moveTo(-13, crownBaseY)
  vg.quadraticCurveTo(0, crownBaseY - 3, 13, crownBaseY)
  vg.lineTo(11, crownBaseY + 4)
  vg.quadraticCurveTo(0, crownBaseY + 1, -11, crownBaseY + 4)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.6)
  vg.stroke()

  -- 2. Five metallic gothic fleurons
  for i = 1, 5 do
    local sp = CROWN_SPIKES[i]
    local h = sp.h + ((i == 3 and isEnraged) and 3 or 0)
    local tipX = sp.x + sp.slant
    local tipY = crownBaseY - h

    vg.setFillGradient(setLin(spikeGrad, sp.x, crownBaseY, tipX, tipY))
    vg.beginPath()
    vg.moveTo(sp.x - sp.w * 0.5, crownBaseY)
    vg.lineTo(tipX, tipY)
    vg.lineTo(sp.x + sp.w * 0.5, crownBaseY)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)

    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(1.1)
    vg.stroke()

    if i == 3 then
      vg.setFillColor("#ffffff")
      vg.fillRect(tipX - 1, tipY - 1, 2, 2)
    end
  end

  -- 3. Central imperial ruby
  local rubyY = crownBaseY + 1
  local rubyR = 3.2 + pulse * (isEnraged and 0.6 or 0.3) + rubyFlare * 1.6

  vg.setFillGradient(setRad(isEnraged and G_RUBY_GLOW_ENR or G_RUBY_GLOW_NORMAL, 0, rubyY, 1, 0, rubyY, rubyR * 2.6))
  vg.fillCircle(0, rubyY, rubyR * 2.6, 18)
  vg.setFillGradient(nil)

  vg.setFillColor(goldTrim)
  vg.fillCircle(0, rubyY, rubyR + 1.2, 16)

  vg.setFillColor(dim and "#4a0815" or (isEnraged and "#ff0037" or "#ff1744"))
  vg.fillCircle(0, rubyY, rubyR, 14)

  vg.setFillColor("#ffffff")
  if rubyFlare > 0 then
    local gl = 1.4 + rubyFlare * 1.4
    vg.fillRect(-gl * 0.5, rubyY - gl * 0.6, gl, gl)
  else
    vg.fillRect(-1, rubyY - 1.5, 1.4, 1.4)
  end

  if isEnraged and floor(fc) % 4 == 0 then
    local sparkX = (random() - 0.5) * 26
    local sparkY = crownBaseY - 10 - random() * 12
    vg.setFillColor("#ff7675")
    vg.fillRect(sparkX, sparkY, 1.8, 1.8)
  end

  vg.pop()
end

local function drawAristocraticJabot(bob, fc, isVuln, isEnraged, opts)
  vg.push()
  local dim = isVuln or (opts and opts.dim)
  local jY = -20 + bob
  local sway = sin(fc * 0.12) * 1.5
  local goldTrim = dim and "#634c02" or (isEnraged and "#ff4757" or "#f1c40f")

  -- 1. Three ruffled silk tiers
  for i = 1, 3 do
    local t = JABOT_TIERS[i]
    local topY = jY + t.yOff
    local botY = jY + t.yOff + t.h

    vg.setFillColor(dim and t.vulnCol or t.col)
    vg.beginPath()
    vg.moveTo(-t.w * 0.5, topY)
    vg.quadraticCurveTo(-t.w * 0.6 + sway * 0.4, (topY + botY) * 0.5, -t.w * 0.2 + sway, botY)
    vg.lineTo(t.w * 0.2 + sway, botY)
    vg.quadraticCurveTo(t.w * 0.6 + sway * 0.4, (topY + botY) * 0.5, t.w * 0.5, topY)
    vg.closePath()
    vg.fill()

    -- Crisp lace outline on tier contour
    vg.setStrokeColor("rgba(255, 255, 255, 0.6)")
    vg.setLineWidth(0.8)
    vg.stroke()

    -- Center fold shadow line
    vg.setStrokeColor("rgba(47, 53, 66, 0.35)")
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(sway * 0.5, topY)
    vg.lineTo(sway, botY)
    vg.stroke()
  end

  -- 2. Twin curved gold chains
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(-7, jY + 4)
  vg.quadraticCurveTo(0, jY + 12, 7, jY + 4)
  vg.stroke()
  vg.beginPath()
  vg.moveTo(-9, jY + 6)
  vg.quadraticCurveTo(0, jY + 16, 9, jY + 6)
  vg.stroke()

  -- 3. Oval cameo brooch with mini-skull motif
  vg.setFillColor(goldTrim)
  vg.fillEllipse(0, jY + 2, 4.2, 3.2, 0, 16)
  vg.setFillColor(isEnraged and "#ff0037" or "#800020")
  vg.fillEllipse(0, jY + 2, 3.0, 2.2, 0, 14)

  vg.setFillColor("#f5f6fa")
  vg.fillRect(-1, jY + 1, 2, 1.6)
  vg.fillRect(-0.6, jY + 2.6, 1.2, 0.8)

  vg.pop()
end

local function drawSecondaryWings(_flap, span, fc)
  local secFlap = sin(fc * 0.28 + 0.8) * 10
  local secSpan = span * 0.72

  for s = -1, 1, 2 do
    vg.push()
    vg.scale(s, 1)
    vg.translate(0, 14)

    local rootX, rootY = -6, 0
    local elbowX = -38 * secSpan
    local elbowY = (-25 + secFlap) * secSpan
    local tip1X = -72 * secSpan
    local tip1Y = (-10 + secFlap * 1.2) * secSpan
    local tip2X = -65 * secSpan
    local tip2Y = (28 + secFlap * 0.9) * secSpan
    local tip3X = -45 * secSpan
    local tip3Y = (58 + secFlap * 0.5) * secSpan

    -- Translucent crimson membrane
    vg.setFillGradient(setRad(G_SEC_WING, elbowX, elbowY, 5 * secSpan, elbowX, elbowY, 65 * secSpan))
    vg.beginPath()
    vg.moveTo(rootX, rootY)
    vg.lineTo(elbowX, elbowY)
    vg.lineTo(tip1X, tip1Y)
    vg.quadraticCurveTo(tip1X + 10 * secSpan, tip1Y + 20 * secSpan, tip2X, tip2Y)
    vg.quadraticCurveTo(tip2X + 8 * secSpan, tip2Y + 16 * secSpan, tip3X, tip3Y)
    vg.quadraticCurveTo(tip3X + 10 * secSpan, tip3Y - 10 * secSpan, rootX, rootY + 30)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)

    -- Blood veins
    vg.setStrokeColor("rgba(255, 71, 87, 0.7)")
    vg.setLineWidth(1.4)
    vg.beginPath()
    vg.moveTo(elbowX, elbowY)
    vg.quadraticCurveTo(elbowX - 5, elbowY + 15, tip1X, tip1Y)
    vg.moveTo(elbowX, elbowY)
    vg.quadraticCurveTo(elbowX, elbowY + 30, tip2X, tip2Y)
    vg.moveTo(elbowX * 0.6, elbowY * 0.6 + 5)
    vg.quadraticCurveTo(elbowX + 10, elbowY + 45, tip3X, tip3Y)
    vg.stroke()

    -- Bones
    vg.setStrokeColor("#590a18")
    vg.setLineWidth(3.0)
    vg.beginPath()
    vg.moveTo(rootX, rootY); vg.lineTo(elbowX, elbowY); vg.lineTo(tip1X, tip1Y)
    vg.moveTo(elbowX, elbowY); vg.lineTo(tip2X, tip2Y)
    vg.moveTo(elbowX, elbowY); vg.lineTo(tip3X, tip3Y)
    vg.stroke()

    -- Bone rim highlight
    vg.setStrokeColor("#c0392b")
    vg.setLineWidth(1.2)
    vg.beginPath()
    vg.moveTo(rootX, rootY - 1)
    vg.lineTo(elbowX, elbowY - 1)
    vg.lineTo(tip1X + 2, tip1Y - 1)
    vg.stroke()

    -- Clawed digit tips (separate calls to avoid subpath chords)
    local d1x, d1y, d2x, d2y, d3x, d3y = tip1X, tip1Y, tip2X, tip2Y, tip3X, tip3Y
    vg.setFillColor("#ff4757")
    vg.fillCircle(d1x, d1y, 2.2, 10)
    vg.fillCircle(d2x, d2y, 2.2, 10)
    vg.fillCircle(d3x, d3y, 2.2, 10)
    vg.setFillColor("#ffffff")
    vg.fillRect(d1x - 0.8, d1y - 0.8, 1.6, 1.6)
    vg.fillRect(d2x - 0.8, d2y - 0.8, 1.6, 1.6)
    vg.fillRect(d3x - 0.8, d3y - 0.8, 1.6, 1.6)

    vg.pop()
  end
end

local function drawSingleWing(side, flap, span, isVuln, isEnraged, fc, opts)
  vg.push()
  vg.scale(side, 1)

  local dim = isVuln or (opts and opts.dim)
  local veinGlow = (opts and opts.veinGlow) or 0
  local hasVeinGlow = (not dim) and (veinGlow > 0)
  local boneCol = dim and "#1a0b12" or (isEnraged and "#590a18" or "#1a040b")
  local boneHighlight = dim and "#3a1b25" or (isEnraged and "#ff4757" or "#b38f4d")
  local veinCol = dim and "rgba(70, 10, 20, 0.3)" or (isEnraged and "rgba(255, 71, 87, 0.85)" or "rgba(231, 76, 60, 0.55)")

  local rootX, rootY = -8, -18
  local elbowX = -52 * span
  local elbowY = (-62 + flap) * span
  local tip1X = -98 * span
  local tip1Y = (-50 + flap * 1.35) * span
  local tip2X = -92 * span
  local tip2Y = (-2 + flap * 1.05) * span
  local tip3X = -72 * span
  local tip3Y = (36 + flap * 0.7) * span
  local tip4X = -44 * span
  local tip4Y = (64 + flap * 0.3) * span

  -- 1. 4-phalanx scalloped wing membrane with Subsurface Scattering radial gradient
  local sssGrad = dim and G_SSS_VULN or (isEnraged and G_SSS_ENR or G_SSS_NORMAL)
  vg.setFillGradient(setRad(sssGrad, elbowX * 0.7, elbowY * 0.6, 8, elbowX, elbowY, 115 * span))
  vg.beginPath()
  vg.moveTo(rootX, rootY)
  vg.lineTo(elbowX, elbowY)
  vg.lineTo(tip1X, tip1Y)
  vg.quadraticCurveTo(tip1X + 14 * span, tip1Y + 24 * span, tip2X, tip2Y)
  vg.quadraticCurveTo(tip2X + 12 * span, tip2Y + 20 * span, tip3X, tip3Y)
  vg.quadraticCurveTo(tip3X + 14 * span, tip3Y + 18 * span, tip4X, tip4Y)
  vg.quadraticCurveTo(tip4X + 15 * span, tip4Y - 12 * span, rootX, rootY + 40)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)

  -- 2. Fold depth shadow gradient
  vg.setFillGradient(setLin(G_WING_SHADE, rootX, rootY, elbowX, elbowY))
  vg.beginPath()
  vg.moveTo(rootX, rootY)
  vg.lineTo(elbowX, elbowY)
  vg.lineTo(tip2X, tip2Y)
  vg.quadraticCurveTo(tip3X + 10 * span, tip3Y + 16 * span, tip4X, tip4Y)
  vg.quadraticCurveTo(tip4X + 14 * span, tip4Y - 12 * span, rootX, rootY + 40)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)

  -- 3. Pulsing primary vein network + secondary capillaries
  vg.push()
  vg.mulAlpha(sin(fc * 0.15) * 0.3 + 0.7)
  if hasVeinGlow then
    vg.setStrokeColor(1, 40 / 255, 80 / 255, min(1, 0.55 + veinGlow * 0.40))
    vg.setLineWidth(1.3 + veinGlow * 1.1)
  else
    vg.setStrokeColor(veinCol)
    vg.setLineWidth(isEnraged and 2.2 or 1.3)
  end
  vg.beginPath()
  vg.moveTo(elbowX * 0.6, elbowY * 0.6)
  vg.quadraticCurveTo(elbowX - 12 * span, elbowY + 5, tip1X, tip1Y)
  vg.moveTo(elbowX, elbowY)
  vg.quadraticCurveTo(elbowX - 8 * span, elbowY + 25 * span, tip2X, tip2Y)
  vg.moveTo(elbowX, elbowY)
  vg.quadraticCurveTo(elbowX + 4 * span, elbowY + 45 * span, tip3X, tip3Y)
  vg.moveTo(elbowX * 0.5, elbowY * 0.5 + 10)
  vg.quadraticCurveTo(elbowX + 14 * span, elbowY + 65 * span, tip4X, tip4Y)
  vg.moveTo(elbowX - 25 * span, elbowY + 15 * span)
  vg.lineTo(elbowX - 45 * span, elbowY + 28 * span)
  vg.moveTo(elbowX + 5 * span, elbowY + 30 * span)
  vg.lineTo(elbowX - 15 * span, elbowY + 48 * span)
  vg.stroke()
  vg.pop()

  -- 4. Primary bone structure
  vg.setStrokeColor(boneCol)
  vg.setLineWidth(4.0)
  vg.beginPath()
  vg.moveTo(rootX, rootY); vg.lineTo(elbowX, elbowY); vg.lineTo(tip1X, tip1Y)
  vg.moveTo(elbowX, elbowY); vg.lineTo(tip2X, tip2Y)
  vg.moveTo(elbowX, elbowY); vg.lineTo(tip3X, tip3Y)
  vg.moveTo(elbowX, elbowY); vg.lineTo(tip4X, tip4Y)
  vg.stroke()

  -- 5. Metallic / mineral rim-light along top bone edge
  vg.setStrokeColor(boneHighlight)
  vg.setLineWidth(1.6)
  vg.beginPath()
  vg.moveTo(rootX, rootY - 1)
  vg.lineTo(elbowX, elbowY - 1)
  vg.lineTo(tip1X + 2 * span, tip1Y - 1)
  vg.stroke()

  -- 6. Elbow spur & 4 clawed digit tips with specular glint
  local clawCol = isEnraged and "#ff4757" or (dim and "#7f8c8d" or "#f1c40f")
  vg.setFillColor(clawCol)
  vg.beginPath()
  vg.moveTo(elbowX, elbowY - 3)
  vg.lineTo(elbowX - 12 * span, elbowY - 14)
  vg.lineTo(elbowX + 3 * span, elbowY + 2)
  vg.closePath()
  vg.fill()

  vg.fillCircle(tip1X, tip1Y, 3.0, 12)
  vg.fillCircle(tip2X, tip2Y, 3.0, 12)
  vg.fillCircle(tip3X, tip3Y, 3.0, 12)
  vg.fillCircle(tip4X, tip4Y, 3.0, 12)
  vg.setFillColor("#ffffff")
  vg.fillRect(tip1X - 1, tip1Y - 1, 2, 2)
  vg.fillRect(tip2X - 1, tip2Y - 1, 2, 2)
  vg.fillRect(tip3X - 1, tip3Y - 1, 2, 2)
  vg.fillRect(tip4X - 1, tip4Y - 1, 2, 2)

  vg.pop()
end

local function drawFluidCape(bob, fc, isVuln, isEnraged, opts)
  local dim = isVuln or (opts and opts.dim)
  local capeOpen = (opts and opts.capeOpen) or 1.0
  local hideBats = opts and opts.hideOrbitBats
  local isPartial = capeOpen < 0.999
  local sx = isPartial and (0.52 + 0.48 * capeOpen) or 1.0
  local collarX = isPartial and (0.72 + 0.28 * capeOpen) or 1.0
  local collarY = isPartial and (0.88 + 0.12 * capeOpen) or 1.0
  local waveMul = isPartial and (0.25 + 0.75 * capeOpen) or 1.0

  local wave1 = sin(fc * 0.12) * 9 * waveMul
  local wave2 = cos(fc * 0.15) * 8 * waveMul
  local wave3 = sin(fc * 0.19) * 6 * waveMul

  local capeOuter = dim and "#140206" or (isEnraged and "#3d040f" or "#140207")
  local capeInner = dim and "#380511" or (isEnraged and "#b80f2d" or "#72081d")
  local goldTrim = dim and "#634c02" or (isEnraged and "#ff4757" or "#f1c40f")

  -- 1. Dracula high gothic collar
  local cTopY = -26 + (-68 + 26) * collarY + bob
  local cMidY = -26 + (-42 + 26) * collarY + bob
  local cBackY = -26 + (-40 + 26) * collarY + bob
  local ciTopY = -26 + (-62 + 26) * collarY + bob
  vg.setFillColor("#0a0104")
  vg.beginPath()
  vg.moveTo(-18 * collarX, -26 + bob)
  vg.lineTo(-40 * collarX, cTopY)
  vg.lineTo(-24 * collarX, cMidY)
  vg.lineTo(-12 * collarX, cBackY)
  vg.lineTo(12 * collarX, cBackY)
  vg.lineTo(24 * collarX, cMidY)
  vg.lineTo(40 * collarX, cTopY)
  vg.lineTo(18 * collarX, -26 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(2.4)
  vg.stroke()

  -- Inner crimson collar lining
  vg.setFillColor(capeInner)
  vg.beginPath()
  vg.moveTo(-16 * collarX, -28 + bob)
  vg.lineTo(-34 * collarX, ciTopY)
  vg.lineTo(-10 * collarX, cMidY)
  vg.lineTo(10 * collarX, cMidY)
  vg.lineTo(34 * collarX, ciTopY)
  vg.lineTo(16 * collarX, -28 + bob)
  vg.closePath()
  vg.fill()

  -- 2. Billowing inner crimson damask lining
  vg.setFillColor(capeInner)
  vg.beginPath()
  vg.moveTo(-26 * sx, -18 + bob)
  vg.bezierCurveTo((-52 + wave1) * sx, 24 + bob, (-38 + wave2) * sx, 64 + bob, (-14 + wave3) * sx, 74 + bob)
  vg.lineTo((14 + wave3) * sx, 74 + bob)
  vg.bezierCurveTo((38 + wave2) * sx, 64 + bob, (52 + wave1) * sx, 24 + bob, 26 * sx, -18 + bob)
  vg.closePath()
  vg.fill()

  -- Subtle damask arabesques
  vg.setStrokeColor(isEnraged and "rgba(255, 71, 87, 0.25)" or "rgba(241, 196, 15, 0.2)")
  vg.setLineWidth(1.0)
  vg.beginPath()
  for d = -20, 20, 10 do
    vg.moveTo((d + wave2 * 0.3) * sx, 15 + bob)
    vg.lineTo((d * 0.7 + wave3 * 0.5) * sx, 55 + bob)
  end
  vg.stroke()

  -- 3. Scalloped bat-wing obsidian outer cape + gold imperial trim
  vg.setFillColor(capeOuter)
  vg.beginPath()
  vg.moveTo(-28 * sx, -18 + bob)
  vg.bezierCurveTo((-56 + wave1) * sx, 26 + bob, (-42 + wave2) * sx, 66 + bob, (-26 + wave1) * sx, 76 + bob)
  vg.quadraticCurveTo((-15 + wave2) * sx, 68 + bob, (-6 + wave3) * sx, 78 + bob)
  vg.quadraticCurveTo(0, 70 + bob, (6 + wave3) * sx, 78 + bob)
  vg.quadraticCurveTo((15 + wave2) * sx, 68 + bob, (26 + wave1) * sx, 76 + bob)
  vg.bezierCurveTo((42 + wave2) * sx, 66 + bob, (56 + wave1) * sx, 26 + bob, 28 * sx, -18 + bob)
  vg.closePath()
  vg.fill()

  -- 4. Gold embroidered trim along outer edge (open top matching render.js)
  vg.setLineJoin("round")
  vg.setLineCap("round")
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(2.4)
  vg.beginPath()
  vg.moveTo(-28 * sx, -18 + bob)
  vg.bezierCurveTo((-56 + wave1) * sx, 26 + bob, (-42 + wave2) * sx, 66 + bob, (-26 + wave1) * sx, 76 + bob)
  vg.quadraticCurveTo((-15 + wave2) * sx, 68 + bob, (-6 + wave3) * sx, 78 + bob)
  vg.quadraticCurveTo(0, 70 + bob, (6 + wave3) * sx, 78 + bob)
  vg.quadraticCurveTo((15 + wave2) * sx, 68 + bob, (26 + wave1) * sx, 76 + bob)
  vg.bezierCurveTo((42 + wave2) * sx, 66 + bob, (56 + wave1) * sx, 26 + bob, 28 * sx, -18 + bob)
  vg.stroke()
  vg.setLineJoin("miter")
  vg.setLineCap("butt")

  -- 5. Three orbiting spectral bats shedding from the cape hem
  if not hideBats then
    local batTime = fc * 0.08
    vg.setFillColor(isEnraged and "#ff4757" or "#080104")
    for b = 0, 2 do
      local bOff = b * (TAU / 3)
      local bFlap = sin(fc * 0.45 + b) * 4
      local baseX = (b == 0 and -38) or (b == 1 and 38) or 0
      local bx = baseX + cos(batTime + bOff) * 14
      local by = 52 + bob + sin(batTime * 1.6 + bOff) * 16
      drawBatShape(bx, by, 6, -4, 3, bFlap)
    end
  end
end

local function drawCocoonFrontWrap(bob, fc, capeOpen, isDim)
  local open = max(0, min(1, capeOpen or 1.0))
  local closeAmt = 1 - open
  if closeAmt <= 0.01 then return end

  local outerUnder = isDim and "#080103" or "#0b0105"
  local outerOver = isDim and "#0d0206" or "#140308"
  local innerCol = isDim and "#2b040c" or "#640719"
  local goldTrim = isDim and "#7a5e14" or "#f1c40f"
  local sway = sin(fc * 0.11) * (1.0 + 2.2 * open)

  vg.push()
  vg.mulAlpha(min(1, closeAmt * 1.45))

  -- Tapered aristocratic cloak silhouette: left flap underneath, right flap sweeping cleanly across chest
  local partTop = 24 * open
  local partMid = 30 * open
  local partBot = 30 * open
  local outerWaistX = 29 + 11 * open
  local outerBotX = 21 + 12 * open

  -- Under-flap (left side, slightly tucked beneath center when closed)
  local lTop = -partTop + 6 * closeAmt + sway * 0.25
  local lMid = -partMid + 8 * closeAmt - sway * 0.45
  local lBot = -partBot + 2 * closeAmt - sway * 0.70
  local loMid = -outerWaistX - sway * 0.35
  local loBot = -outerBotX - sway * 0.55

  vg.setFillColor(innerCol)
  vg.beginPath()
  vg.moveTo(-26, -24 + bob)
  vg.lineTo(lTop + 3.5, -21 + bob)
  vg.quadraticCurveTo(lMid + 4.5, 22 + bob, lBot + 4.5, 68 + bob)
  vg.lineTo(lBot - 2, 68 + bob)
  vg.quadraticCurveTo(lMid - 2, 22 + bob, lTop - 2, -21 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(outerUnder)
  vg.beginPath()
  vg.moveTo(-26, -24 + bob)
  vg.lineTo(lTop, -21 + bob)
  vg.quadraticCurveTo(lMid, 22 + bob, lBot, 68 + bob)
  vg.quadraticCurveTo((lBot + loBot) * 0.5, 74 + bob, loBot, 66 + bob)
  vg.quadraticCurveTo(loMid, 22 + bob, -26, -24 + bob)
  vg.closePath()
  vg.fill()

  -- Gold trim on under-flap only visible once parting begins (avoids messy double-gold overlap)
  if open > 0.18 then
    vg.setStrokeColor(goldTrim, min(1, (open - 0.18) * 3.0))
    vg.setLineWidth(1.5)
    vg.setLineJoin("round")
    vg.setLineCap("round")
    vg.beginPath()
    vg.moveTo(lTop, -21 + bob)
    vg.quadraticCurveTo(lMid, 22 + bob, lBot, 68 + bob)
    vg.stroke()
    vg.setLineJoin("miter")
    vg.setLineCap("butt")
  end

  -- Dramatic swept top flap (right side draping diagonally over chest with crisp shadow edge)
  local rTop = partTop - 10 * closeAmt + sway * 0.25
  local rMid = partMid - 14 * closeAmt + sway * 0.50
  local rBot = partBot - 4 * closeAmt + sway * 0.78
  local roMid = outerWaistX + sway * 0.35
  local roBot = outerBotX + sway * 0.55

  -- Soft fold shadow cast by the overlapping right flap onto the left
  vg.setStrokeColor(0, 0, 0, 0.58 * closeAmt)
  vg.setLineWidth(4.5)
  vg.beginPath()
  vg.moveTo(rTop - 1.5, -21 + bob)
  vg.quadraticCurveTo(rMid - 2.0, 22 + bob, rBot - 1.5, 68 + bob)
  vg.stroke()

  -- Inner crimson damask fold edge
  vg.setFillColor(innerCol)
  vg.beginPath()
  vg.moveTo(26, -24 + bob)
  vg.lineTo(rTop - 3.6, -21 + bob)
  vg.quadraticCurveTo(rMid - 4.6, 22 + bob, rBot - 4.0, 68 + bob)
  vg.lineTo(rBot + 2, 68 + bob)
  vg.quadraticCurveTo(rMid + 2, 22 + bob, rTop + 2, -21 + bob)
  vg.closePath()
  vg.fill()

  -- Obsidian outer swept cloak
  vg.setFillColor(outerOver)
  vg.beginPath()
  vg.moveTo(26, -24 + bob)
  vg.lineTo(rTop, -21 + bob)
  vg.quadraticCurveTo(rMid, 22 + bob, rBot, 68 + bob)
  vg.quadraticCurveTo((rBot + roBot) * 0.5, 74 + bob, roBot, 66 + bob)
  vg.quadraticCurveTo(roMid, 22 + bob, 26, -24 + bob)
  vg.closePath()
  vg.fill()

  -- Subtle diagonal drapery crease lines for 3D silk tension
  vg.setStrokeColor(isDim and "#1f0810" or "#2d0713")
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(22, -14 + bob); vg.quadraticCurveTo(rMid + 14, 14 + bob, roBot - 5, 58 + bob)
  vg.moveTo(16, -8 + bob);  vg.quadraticCurveTo(rMid + 6,  20 + bob, rBot + 9,  62 + bob)
  vg.stroke()

  -- Single imperial gold embroidered seam sweeping down the front
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.75)
  vg.setLineJoin("round")
  vg.setLineCap("round")
  vg.beginPath()
  vg.moveTo(rTop, -21 + bob)
  vg.quadraticCurveTo(rMid, 22 + bob, rBot, 68 + bob)
  vg.stroke()
  vg.setLineJoin("miter")
  vg.setLineCap("butt")

  vg.pop()
end

local function drawGothicArmor(bob, fc, isVuln, isEnraged, opts)
  local dim = isVuln or (opts and opts.dim)
  local heartGlow = (opts and opts.heartGlow ~= nil) and opts.heartGlow or (dim and 0 or 1)
  local heartPulse = (opts and opts.heartPulse) or 0
  local trimGlow = (opts and opts.trimGlow) or 0
  local goldTrim = dim and "#634c02" or (isEnraged and "#ff4757" or "#f1c40f")
  local darkGold = dim and "#3d2e01" or (isEnraged and "#c0392b" or "#b78b02")
  local cuirassGrad = dim and G_CUIRASS_VULN or (isEnraged and G_CUIRASS_ENR or G_CUIRASS_NORMAL)

  -- 1. 2.5D volumetric obsidian cuirass
  vg.setFillGradient(setLin(cuirassGrad, 0, -28 + bob, 0, 28 + bob))
  vg.beginPath()
  vg.moveTo(-25, -26 + bob)
  vg.lineTo(25, -26 + bob)
  vg.lineTo(19, 18 + bob)
  vg.lineTo(0, 29 + bob)
  vg.lineTo(-19, 18 + bob)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)

  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(2.4)
  vg.stroke()

  -- Anatomical inner bevel plate
  vg.setFillColor("rgba(10, 1, 4, 0.65)")
  vg.beginPath()
  vg.moveTo(-16, -24 + bob)
  vg.lineTo(0, -18 + bob)
  vg.lineTo(16, -24 + bob)
  vg.lineTo(13, 14 + bob)
  vg.lineTo(0, 24 + bob)
  vg.lineTo(-13, 14 + bob)
  vg.closePath()
  vg.fill()

  -- 2. Boiling blood fissures (P2 Enraged)
  if isEnraged and not dim then
    vg.setStrokeColor("rgba(255, 0, 85, 0.85)")
    vg.setLineWidth(1.8)
    vg.beginPath()
    vg.moveTo(0, -8 + bob); vg.lineTo(-14, -18 + bob); vg.lineTo(-20, -12 + bob)
    vg.moveTo(0, -8 + bob); vg.lineTo(14, -18 + bob); vg.lineTo(20, -12 + bob)
    vg.moveTo(0, -8 + bob); vg.lineTo(-6, 12 + bob)
    vg.moveTo(0, -8 + bob); vg.lineTo(6, 12 + bob)
    vg.stroke()

    vg.setStrokeColor("#ffffff")
    vg.setLineWidth(0.8)
    vg.stroke()
  end

  -- 3. Three-blade segmented gargoyle pauldrons + upper gold spike
  for s = -1, 1, 2 do
    vg.push()
    vg.scale(s, 1)

    -- Blade 1 (upper)
    vg.setFillColor(isEnraged and "#5a071a" or "#2e0817")
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(2.0)
    vg.beginPath()
    vg.moveTo(18, -32 + bob)
    vg.lineTo(46, -44 + bob)
    vg.lineTo(42, -22 + bob)
    vg.lineTo(22, -18 + bob)
    vg.closePath()
    vg.fill()
    vg.stroke()

    -- Upper extra spike
    vg.setFillColor(goldTrim)
    vg.beginPath()
    vg.moveTo(40, -38 + bob)
    vg.lineTo(50, -48 + bob)
    vg.lineTo(44, -32 + bob)
    vg.closePath()
    vg.fill()

    -- Blade 2 (middle)
    vg.setFillColor(isEnraged and "#450614" or "#220612")
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(2.0)
    vg.beginPath()
    vg.moveTo(20, -20 + bob)
    vg.lineTo(44, -22 + bob)
    vg.lineTo(38, -8 + bob)
    vg.lineTo(18, -8 + bob)
    vg.closePath()
    vg.fill()
    vg.stroke()

    -- Blade 3 (lower articulation)
    vg.setFillColor(isEnraged and "#33040e" or "#17030c")
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(2.0)
    vg.beginPath()
    vg.moveTo(20, -8 + bob)
    vg.lineTo(38, -8 + bob)
    vg.lineTo(32, 4 + bob)
    vg.lineTo(18, 4 + bob)
    vg.closePath()
    vg.fill()
    vg.stroke()

    vg.pop()
  end

  -- 4. Chest gold filigrees
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.6)
  vg.beginPath()
  vg.moveTo(-14, -18 + bob); vg.lineTo(0, -6 + bob); vg.lineTo(14, -18 + bob)
  vg.moveTo(-10, -6 + bob); vg.lineTo(0, 8 + bob); vg.lineTo(10, -6 + bob)
  vg.stroke()

  if trimGlow > 0.02 then
    vg.setStrokeColor(1, 216 / 255, 107 / 255, min(1, trimGlow * 0.72))
    vg.setLineWidth(1.4)
    vg.beginPath()
    vg.moveTo(-14, -18 + bob); vg.lineTo(0, -6 + bob); vg.lineTo(14, -18 + bob)
    vg.moveTo(-10, -6 + bob); vg.lineTo(0, 8 + bob); vg.lineTo(10, -6 + bob)
    vg.stroke()
  end

  -- 5. Gyroscopic Heart Reliquary (double Lub-Dub beat)
  local tHeart = (fc * (isEnraged and 0.24 or 0.13)) % TAU
  local s1 = sin(tHeart)
  local s2 = sin(tHeart + 0.35)
  local beat = (s1 * s1 * s1 * s1 * s1 * s1 * s1 * s1) * 2.5 + (s2 * s2 * s2 * s2 * s2 * s2 * s2 * s2) * 1.6
  local gemR = 5.2 + (dim and 0 or beat) + heartPulse

  if heartGlow > 0.05 then
    local fadeHeart = heartGlow < 0.999
    if fadeHeart then
      vg.push()
      vg.mulAlpha(min(1, heartGlow))
    end
    vg.setFillGradient(setRad(isEnraged and G_RUBY_GLOW_ENR or G_RUBY_GLOW_NORMAL, 0, -8 + bob, 2, 0, -8 + bob, gemR * 2.5))
    vg.fillCircle(0, -8 + bob, gemR * 2.5, 18)
    vg.setFillGradient(nil)
    if fadeHeart then
      vg.pop()
    end
  end

  -- Rotating gyroscopic ring + 4 cardinal rivets
  vg.push()
  vg.translate(0, -8 + bob)
  vg.rotate(fc * 0.04)
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.2)
  vg.strokeCircle(0, 0, gemR + 3.5, 22)
  vg.setFillColor(goldTrim)
  local rr = gemR + 3.5
  for q = 0, 3 do
    local qAng = q * PI * 0.5
    vg.fillRect(cos(qAng) * rr - 1, sin(qAng) * rr - 1, 2, 2)
  end
  vg.pop()

  -- Bezel, faceted ruby & specular dot
  vg.setFillColor(darkGold)
  vg.fillCircle(0, -8 + bob, gemR + 1.8, 16)
  if heartGlow > 0.05 then
    vg.setFillColor(isEnraged and "#ff0037" or "#ff1744")
    vg.fillCircle(0, -8 + bob, gemR, 16)
    vg.setStrokeColor(1, 1, 1, min(1, heartGlow))
    vg.setLineWidth(1.2)
    vg.strokeCircle(0, -8 + bob, gemR, 16)
    vg.setFillColor(1, 1, 1, min(1, heartGlow))
    vg.fillRect(-1.5, -10 + bob, 2, 2)
  else
    vg.setFillColor("#4a0815")
    vg.fillCircle(0, -8 + bob, gemR, 16)
    vg.setStrokeColor("#ffffff")
    vg.setLineWidth(1.2)
    vg.strokeCircle(0, -8 + bob, gemR, 16)
    vg.setFillColor("#ffffff")
    vg.fillRect(-1.5, -10 + bob, 2, 2)
  end

  -- 6. Noble belt & runic buckle
  vg.setFillColor("#0b0205")
  vg.fillRect(-16, 14 + bob, 32, 6)
  vg.setFillColor(goldTrim)
  vg.fillRect(-7, 13 + bob, 14, 8)
  vg.setStrokeColor("#0a0104")
  vg.setLineWidth(1.0)
  vg.strokeRect(-5, 15 + bob, 10, 4)
end

local function drawHeadAndFace(bob, fc, isVuln, isEnraged, opts)
  local headY = (isVuln and -22 or -32) + bob
  local silhouetteDim = (opts and opts.dim) and not isVuln
  local headTilt = (opts and opts.headTilt) or 0
  local eyeLit = (opts and opts.eyeLit ~= nil) and opts.eyeLit or (isVuln and 0 or 1)
  local eyeFlare = (opts and opts.eyeFlare) or 0
  local extraFang = (opts and opts.fangDrop) or 0

  if headTilt ~= 0 then
    vg.push()
    vg.translate(0, headY + 14)
    vg.rotate(headTilt)
    vg.translate(0, -(headY + 14))
  end

  -- 1. Flowing rear platinum hair locks
  local hairSway = sin(fc * 0.14) * 5.0
  vg.setFillColor(silhouetteDim and "#747d8c" or "#dfe4ea")
  vg.beginPath()
  vg.moveTo(-10, headY - 15)
  vg.quadraticCurveTo(-30 + hairSway, headY - 8, -42 + hairSway * 1.4, headY + 18)
  vg.lineTo(-26, headY + 6)
  vg.quadraticCurveTo(-16, headY - 2, -6, headY - 12)
  vg.closePath()
  vg.fill()

  vg.beginPath()
  vg.moveTo(10, headY - 15)
  vg.quadraticCurveTo(30 - hairSway, headY - 8, 40 - hairSway * 1.4, headY + 18)
  vg.lineTo(26, headY + 6)
  vg.quadraticCurveTo(16, headY - 2, 6, headY - 12)
  vg.closePath()
  vg.fill()

  -- 2. Faceted 2.5D pale aristocratic face
  vg.setFillColor(isVuln and "#8395a7" or (silhouetteDim and "#535c6e" or "#ecf0f1"))
  vg.beginPath()
  vg.moveTo(0, headY - 17)
  vg.lineTo(14, headY - 4)
  vg.lineTo(9, headY + 13)
  vg.lineTo(0, headY + 19)
  vg.lineTo(-9, headY + 13)
  vg.lineTo(-14, headY - 4)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#2f3542")
  vg.setLineWidth(1.4)
  vg.stroke()

  -- Chin / jaw shadow
  vg.setFillColor("rgba(47, 53, 66, 0.22)")
  vg.beginPath()
  vg.moveTo(-9, headY + 13)
  vg.lineTo(0, headY + 19)
  vg.lineTo(9, headY + 13)
  vg.lineTo(0, headY + 13)
  vg.closePath()
  vg.fill()

  -- 3. Frontal platinum bangs
  vg.setFillColor(silhouetteDim and "#8395a7" or "#f5f6fa")
  vg.beginPath()
  vg.moveTo(-13, headY - 17)
  vg.lineTo(5, headY - 7)
  vg.lineTo(-2, headY - 3)
  vg.lineTo(-15, headY - 11)
  vg.closePath()
  vg.fill()

  vg.beginPath()
  vg.moveTo(13, headY - 17)
  vg.lineTo(-2, headY - 8)
  vg.lineTo(3, headY - 4)
  vg.lineTo(14, headY - 12)
  vg.closePath()
  vg.fill()

  -- 4. Imperial gothic crown
  drawImperialCrown(headY, bob, fc, isVuln, isEnraged, opts)

  -- 5. Glowing demonic eyes + curved ether smoke trails + feline vertical slits
  if eyeLit <= 0.02 then
    vg.setFillColor(isVuln and "#590a18" or "#2a040c")
    vg.fillEllipse(-6, headY - 1, 3.8, isVuln and 2.2 or 2.0, 0.2, 12)
    vg.fillEllipse(6, headY - 1, 3.8, isVuln and 2.2 or 2.0, -0.2, 12)
  else
    local eA = min(1, eyeLit)
    local flareLen = (isEnraged and 24 or 12) + eyeFlare * 18
    local flarePulse = sin(fc * 0.3) * 2.5
    if isEnraged then
      vg.setStrokeColor(1, 0, 85 / 255, 0.75 * eA)
      vg.setLineWidth(2.5)
    else
      vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.55 * eA)
      vg.setLineWidth(1.8)
    end
    vg.beginPath()
    vg.moveTo(-6, headY - 1)
    vg.quadraticCurveTo(-14 - flarePulse, headY - 8, -6 - flareLen - flarePulse, headY - 4 - flarePulse * 0.5)
    vg.moveTo(6, headY - 1)
    vg.quadraticCurveTo(14 + flarePulse, headY - 8, 6 + flareLen + flarePulse, headY - 4 - flarePulse * 0.5)
    vg.stroke()

    -- Separate fillEllipse calls to avoid connecting chords
    if isEnraged then
      vg.setFillColor(1, 0, 85 / 255, eA)
    else
      vg.setFillColor(1, 23 / 255, 68 / 255, eA)
    end
    vg.fillEllipse(-6, headY - 1, 3.8, 2.2, 0.2, 12)
    vg.fillEllipse(6, headY - 1, 3.8, 2.2, -0.2, 12)

    vg.setFillColor(10 / 255, 1 / 255, 4 / 255, eA)
    vg.fillRect(-6.5, headY - 2.8, 1.3, 3.6)
    vg.fillRect(5.2, headY - 2.8, 1.3, 3.6)
    vg.setFillColor(1, 1, 1, eA)
    vg.fillRect(-5.5, headY - 2.2, 1.2, 1.2)
    vg.fillRect(6.2, headY - 2.2, 1.2, 1.2)
  end

  -- 6. Aristocratic vampire fangs
  local fangDrop = (isEnraged and 2 or 0) + extraFang
  vg.setFillColor("#ffffff")
  vg.beginPath()
  vg.moveTo(-4, headY + 10)
  vg.lineTo(-2.5, headY + 14 + fangDrop)
  vg.lineTo(-1.5, headY + 10)
  vg.closePath()
  vg.fill()

  vg.beginPath()
  vg.moveTo(1.5, headY + 10)
  vg.lineTo(2.5, headY + 14 + fangDrop)
  vg.lineTo(4, headY + 10)
  vg.closePath()
  vg.fill()

  if headTilt ~= 0 then
    vg.pop()
  end
end

local function drawClawsAndArms(bob, fc, isVuln, isEnraged, isWindup, isChanneling, e, opts)
  local dim = isVuln or (opts and opts.dim)
  local armCol = dim and "#140308" or (isEnraged and "#380512" or "#220815")
  local clawCol = dim and "#7f1d1d" or (isEnraged and "#f1c40f" or "#ff4757")
  local accentCol = dim and "#634c02" or (isEnraged and "#ff4757" or "#f1c40f")

  local spread = (opts and opts.spread ~= nil) and opts.spread or (e and (e.armSpread or 0) or 0)
  local isCasting = isWindup and e and (e.currentSkill == "SWARM" or e.currentSkill == "PINCER_SHOT" or e.currentSkill == "CRIMSON_CAGE")
  local reach = (opts and opts.reach ~= nil) and opts.reach or (((isWindup or isChanneling) and 15 or 0) + spread * 12)
  local liftY = (opts and opts.liftY ~= nil) and opts.liftY or (isCasting and (-22 - sin(fc * 0.25) * 4) or (spread * -8))
  local rLiftOff = (opts and opts.rightLiftY) or 0
  local rReachOff = (opts and opts.rightReachX) or 0
  local clawGlow = (opts and opts.clawGlow ~= nil) and opts.clawGlow or (isWindup and 1.0 or 0)
  local armDrop = isVuln and 14 or 0

  -- 1. Left defensive / casting arm + elbow guard
  local lElbowX = -32 - reach * 0.65
  local lElbowY = -2 + bob + armDrop + liftY * 0.6
  local lHandX = -40 - reach * 0.72
  local lHandY = 8 + bob + armDrop + liftY
  vg.setStrokeColor(dim and "#14030a" or (isEnraged and "#28030b" or "#14030a"))
  vg.setLineWidth(4.0)
  vg.beginPath()
  vg.moveTo(-18, -16 + bob)
  vg.lineTo(lElbowX, lElbowY)
  vg.lineTo(lHandX, lHandY)
  vg.stroke()

  vg.setFillColor(accentCol)
  vg.fillCircle(lElbowX, lElbowY, 2.5, 10)

  -- 2. Right dueling / casting arm + pointed couter
  local rElbowX = 36 + reach + rReachOff * 0.65
  local rElbowY = -2 + bob + armDrop + liftY * 0.65 + rLiftOff * 0.6
  local rHandX = 46 + reach + rReachOff
  local rHandY = 8 + bob + armDrop + liftY + rLiftOff
  vg.setStrokeColor(armCol)
  vg.setLineWidth(5.0)
  vg.beginPath()
  vg.moveTo(18, -16 + bob)
  vg.lineTo(rElbowX, rElbowY)
  vg.lineTo(rHandX, rHandY)
  vg.stroke()

  vg.setFillColor(accentCol)
  vg.beginPath()
  vg.moveTo(rElbowX, rElbowY - 3)
  vg.lineTo(rElbowX + 6, rElbowY)
  vg.lineTo(rElbowX, rElbowY + 3)
  vg.closePath()
  vg.fill()

  -- Glowing crimson wrist casting rings on spell windup
  if isCasting then
    local ringR = 7 + sin(fc * 0.35) * 2
    vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.88)
    vg.setLineWidth(1.6)
    vg.strokeCircle(lHandX, lHandY, ringR, 14)
    vg.strokeCircle(rHandX, rHandY, ringR, 14)
  end

  -- 3. Four elongated crystal blood claws + white tips
  local cX = rHandX
  local cY = rHandY
  vg.setStrokeColor(clawCol)
  vg.setLineWidth(2.6)
  vg.beginPath()
  vg.moveTo(cX - 1, cY - 5);   vg.lineTo(cX + 14, cY - 9)
  vg.moveTo(cX, cY - 1.5);     vg.lineTo(cX + 18, cY - 2)
  vg.moveTo(cX, cY + 2);       vg.lineTo(cX + 17, cY + 3)
  vg.moveTo(cX - 1, cY + 5.5); vg.lineTo(cX + 14, cY + 9)
  vg.stroke()

  vg.setFillColor("#ffffff")
  vg.fillRect(cX + 13, cY - 9.5, 2, 2)
  vg.fillRect(cX + 17, cY - 2.5, 2, 2)
  vg.fillRect(cX + 16, cY + 2.5, 2, 2)
  vg.fillRect(cX + 13, cY + 8.5, 2, 2)

  -- Charging blood orb on windup
  if clawGlow > 0.02 then
    local cgA = min(1, clawGlow)
    local orbScale = (cgA < 0.999 or clawGlow > 1.001) and (0.45 + 0.55 * min(1.3, clawGlow)) or 1.0
    local orbPulse = (sin(fc * 0.3) + 1) * 2.5
    if isEnraged then
      vg.setFillColor(1, 71 / 255, 87 / 255, 0.85 * cgA)
    else
      vg.setFillColor(231 / 255, 76 / 255, 60 / 255, 0.75 * cgA)
    end
    vg.fillCircle(cX + 16, cY, (6 + orbPulse) * orbScale, 16)
    vg.setFillColor(1, 1, 1, cgA)
    vg.fillCircle(cX + 16, cY, 2.8 * orbScale, 10)
  end
end

local function drawBloodScythe(e, bob, _fc, opts)
  local alpha = (opts and opts.alpha ~= nil) and opts.alpha or 1.0
  if alpha <= 0.01 then return end
  local cleaveProg = (opts and opts.progress ~= nil) and opts.progress or (e and e.cleaveProgress or 0)
  local rotOff = (opts and opts.rotOffset) or 0
  local scMult = (opts and opts.scaleMult) or 1.0
  local scytheScale = (0.65 + cleaveProg * 0.55) * scMult

  vg.push()
  if alpha < 0.999 then vg.mulAlpha(alpha) end
  vg.translate(36, 4 + bob)
  vg.rotate(-0.6 + cleaveProg * 1.8 + rotOff)
  vg.scale(scytheScale, scytheScale)

  -- Long obsidian shaft + gold filigree
  vg.setStrokeColor("#120206")
  vg.setLineWidth(4.0)
  vg.beginPath()
  vg.moveTo(-10, 45)
  vg.lineTo(15, -65)
  vg.stroke()

  vg.setStrokeColor("#f1c40f")
  vg.setLineWidth(1.4)
  vg.beginPath()
  vg.moveTo(-6, 35)
  vg.lineTo(12, -55)
  vg.stroke()

  -- Colossal curved crystalline blood blade
  vg.setFillGradient(setRad(G_BLOOD_SCYTHE, 15, -65, 5, 15, -65, 75))
  vg.beginPath()
  vg.moveTo(15, -65)
  vg.quadraticCurveTo(65, -85, 75, -20)
  vg.quadraticCurveTo(45, -55, 15, -55)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)

  -- Incandescent white cutting edge
  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(2.2)
  vg.beginPath()
  vg.moveTo(15, -65)
  vg.quadraticCurveTo(65, -85, 75, -20)
  vg.stroke()

  -- Translucent crimson cleave trail at climax
  if cleaveProg > 0.6 then
    vg.setStrokeColor("rgba(255, 23, 68, 0.65)")
    vg.setLineWidth(8.0)
    vg.beginPath()
    vg.arc(0, 0, 75, -1.2, 0.4, false, 20)
    vg.stroke()
  end

  vg.pop()
end

-- ============================================================================
-- 3. Special States (Intro, Teleport, Mist Dash, Vulnerability Glyph)
-- ============================================================================
local function drawVampireSpawnIntro(e, fc)
  local introMax = max(1, e.introDuration or 300)
  local progress = min(1.0, max(0, 1 - ((e.introTimer or 0) / introMax)))

  drawSummoningCircle(e, progress, fc)

  -- Act 1: Crimson Rift (0.00 <= progress < 0.24)
  if progress < 0.24 then
    local act1Prog = progress / 0.24
    local riftH = 80 * act1Prog
    local riftW = 8 + sin(fc * 0.3) * 4

    vg.push()
    vg.setStrokeGradient(setLin(G_RIFT, 0, -riftH, 0, riftH))
    vg.setLineWidth(riftW)
    vg.beginPath()
    vg.moveTo(0, -riftH + 20)
    vg.lineTo(0, riftH + 20)
    vg.stroke()
    vg.setStrokeGradient(nil)

    vg.setStrokeColor("#ffffff")
    vg.setLineWidth(2.0)
    vg.beginPath()
    vg.moveTo(0, -riftH * 0.7 + 20)
    vg.lineTo(0, riftH * 0.7 + 20)
    vg.stroke()
    vg.pop()
    return
  end

  -- Act 2: Darkness Vortex, 14 Spiral Bats & Spectral Eyes (0.24 <= progress < 0.50)
  if progress < 0.50 then
    local act2Prog = (progress - 0.24) / 0.26
    local colHeight = 150 * act2Prog
    local colWidth = 45 + sin(fc * 0.2) * 8

    vg.push()
    vg.setFillGradient(setLin(G_ACT2_COL, -colWidth, 0, colWidth, 0))
    vg.fillRect(-colWidth, -colHeight + 30, colWidth * 2, colHeight)
    vg.setFillGradient(nil)

    vg.setStrokeColor("rgba(255, 23, 68, 0.7)")
    vg.setLineWidth(2.0)
    vg.strokeRect(-colWidth, -colHeight + 30, colWidth * 2, colHeight)

    -- 14 ascending spiral bats
    vg.setFillColor("#0a0104")
    for b = 0, 13 do
      local bProg = (fc * 0.04 + b / 14) % 1
      local bY = 30 - bProg * (colHeight + 30)
      local bAngle = bProg * PI * 6 + b
      local bX = sin(bAngle) * (colWidth * 0.85)
      local flap = sin(fc * 0.6 + b) * 5
      drawBatShape(bX, bY, 6, -4, 3, flap)
    end

    -- Forming silhouette & blazing eyes
    vg.mulAlpha(act2Prog * 0.8)
    vg.setFillColor("#060002")
    vg.fillEllipse(0, 0, 24, 42, 0, 24)

    if act2Prog > 0.35 then
      local eyeFlare = sin(fc * 0.3) * 3
      vg.setFillColor("#ff0037")
      vg.fillEllipse(-6, -14, 4 + eyeFlare * 0.5, 2.5, 0.2, 12)
      vg.fillEllipse(6, -14, 4 + eyeFlare * 0.5, 2.5, -0.2, 12)

      vg.setStrokeColor("rgba(255, 23, 68, 0.85)")
      vg.setLineWidth(2.5)
      vg.beginPath()
      vg.moveTo(-6, -14); vg.lineTo(-28 - eyeFlare * 2, -18)
      vg.moveTo(6, -14);  vg.lineTo(28 + eyeFlare * 2, -18)
      vg.stroke()

      vg.setFillColor("#ffffff")
      vg.fillRect(-7, -15, 2, 2)
      vg.fillRect(5, -15, 2, 2)
    end
    vg.pop()
    return
  end

  -- Act 3 (0.50..0.76): Wing Unfold & Mist / Act 4 (0.76..1.00): Predatory Roar
  local wingProg = (progress - 0.50) / 0.50
  local wingSpan = 0.3 + min(1.0, wingProg * 1.6) * 1.15
  local flap = sin(fc * 0.2) * 12 * (1 - wingProg * 0.3)
  local bob = sin(fc * 0.1) * 3

  vg.push()
  if progress < 0.76 then
    local mistAlpha = max(0, 1 - (progress - 0.5) / 0.26)
    vg.setFillColor(20 / 255, 2 / 255, 8 / 255, mistAlpha * 0.55)
    vg.fillEllipse(0, 0, 50, 70, 0, 24)
  end

  drawSingleWing(-1, flap, wingSpan, false, false, fc)
  drawSingleWing(1, flap, wingSpan, false, false, fc)

  drawFluidCape(bob, fc, false, false)
  drawGothicArmor(bob, fc, false, false)
  drawAristocraticJabot(bob, fc, false, false)
  drawHeadAndFace(bob, fc, false, false)
  drawClawsAndArms(bob, fc, false, false, progress >= 0.76, false)
  vg.pop()
end

local function drawTeleportDeparture(e, fc)
  local maxT = max(1, e.teleportMaxTimer or 50)
  local progress = max(0, min(1, 1 - ((e.teleportResolveTimer or 0) / maxT)))
  -- Only dissolve boss dark cloak/wing silhouette into soft translucent black mist during p < 0.28.
  -- The 32 directed small black bats fly from origin -> destination in hazardsRenderer.drawProjectiles.
  if progress >= 0.28 then return end
  local dProg = progress / 0.28
  local alpha = max(0, 1 - dProg)
  if alpha <= 0.005 then return end

  local R = e.radius or 38
  vg.push()
  vg.mulAlpha(alpha)

  -- Soft translucent black mist puffs rising from the dissolving cloak
  for m = 0, 4 do
    local mx = sin(fc * 0.18 + m * 1.7) * (12 + dProg * 28)
    local my = -dProg * (18 + m * 9) + cos(m * 2.3) * 10
    local mr = R * (0.65 + dProg * 0.45) * (0.7 + (m % 3) * 0.22)
    vg.setFillColor(8 / 255, 2 / 255, 12 / 255, 0.26 * (1 - dProg * 0.5))
    vg.fillCircle(mx, my, mr, 16)
  end

  -- Dissolving dark winged cloak silhouette shrinking into mist
  local s = 1 - dProg * 0.42
  vg.scale(s, s)
  vg.setFillColor(9 / 255, 2 / 255, 12 / 255, 0.85 * alpha)
  vg.beginPath()
  vg.moveTo(0, -40)
  vg.quadraticCurveTo(-56, -54, -74, -14)
  vg.quadraticCurveTo(-42, 24, -22, 46)
  vg.lineTo(22, 46)
  vg.quadraticCurveTo(42, 24, 74, -14)
  vg.quadraticCurveTo(56, -54, 0, -40)
  vg.closePath()
  vg.fill()

  vg.pop()
end

local function drawMistAfterImages(e)
  local list = e.afterImages or e.afterimages
  if not list or #list == 0 then return end
  local ex, ey = e.x or 0, e.y or 0
  for i = 1, #list do
    local ai = list[i]
    local lifeFrac = max(0, (ai.life or 0) / max(1, ai.maxLife or 14))
    local aiAlpha = lifeFrac * 0.42
    if aiAlpha > 0.005 then
      vg.push()
      vg.translate((ai.x or ex) - ex, (ai.y or ey) - ey)
      vg.scale(ai.facing or e.facing or 1, 1)
      vg.mulAlpha(aiAlpha)
      -- Obsidian/crimson winged cloak silhouette dissolving into mist
      vg.setFillColor("#0a020d")
      vg.beginPath()
      vg.moveTo(0, -34)
      vg.quadraticCurveTo(-44, -46, -60, -10)
      vg.quadraticCurveTo(-34, 18, -18, 40)
      vg.lineTo(18, 40)
      vg.quadraticCurveTo(34, 18, 60, -10)
      vg.quadraticCurveTo(44, -46, 0, -34)
      vg.closePath()
      vg.fill()
      vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.35 * lifeFrac)
      vg.setLineWidth(1.4)
      vg.stroke()
      -- 2 tiny trailing black bats
      drawBatShape(-28, -18 + (1 - lifeFrac) * 8, 5.5, -3.5, 2.5, sin(i * 2.1 + lifeFrac * 10) * 3)
      drawBatShape(26, 6 - (1 - lifeFrac) * 10, 5.0, -3.0, 2.2, cos(i * 1.7 + lifeFrac * 10) * 3)
      vg.pop()
    end
  end
end

local VORTEX_COLS = {
  "rgba(142, 68, 173, 0.45)",
  "rgba(180, 15, 45, 0.45)",
  "rgba(255, 23, 68, 0.35)",
  "rgba(15, 1, 4, 0.65)",
}

local function drawMistVortex(e, fc)
  local t = fc * 0.18
  local R = e.radius or 38

  -- 4 layered volumetric vortex ellipses
  for c = 0, 3 do
    local rOff = sin(t + c * 1.6) * 6
    vg.setFillColor(VORTEX_COLS[c + 1])
    vg.fillEllipse(
      (c - 1.5) * 10,
      (c % 2 == 0) and 5 or -5,
      max(1, R * 1.05 + rOff),
      max(1, R * 0.70 - rOff * 0.5),
      t * 0.5,
      22
    )
  end

  -- 8 orbital spectral bats with twin glowing eyes
  for i = 0, 7 do
    local phase = t * 2.2 + i * (TAU / 8)
    local bx = cos(phase) * (R * 0.85)
    local by = sin(phase) * (R * 0.50)
    local flap = sin(fc * 0.5 + i) * 6

    vg.setFillColor("#0a0104")
    drawBatShape(bx, by, 8, -5, 4, flap)
    vg.setFillColor("#ff1744")
    vg.fillRect(bx - 1.5, by - 1, 1.4, 1.4)
    vg.fillRect(bx + 0.5, by - 1, 1.4, 1.4)
  end
end

local function drawVulnerabilityGliph(e, fc)
  local pulse = sin(fc * 0.18) * 3
  local R = (e.radius or 38) * 0.95 + pulse

  vg.setFillColor("rgba(241, 196, 15, 0.15)")
  vg.fillEllipse(0, 40, R, 15, 0, 28)
  vg.setStrokeColor("#f1c40f")
  vg.setLineWidth(2.2)
  vg.strokeEllipse(0, 40, R, 15, 0, 28)

  local rot = fc * 0.025
  vg.setLineWidth(1.8)
  for k = 0, 4 do
    local a = rot + (k * TAU / 5)
    local rx = cos(a) * R
    local ry = 40 + sin(a) * 15
    vg.beginPath()
    vg.moveTo(rx - 3, ry - 3); vg.lineTo(rx + 3, ry + 3)
    vg.moveTo(rx + 3, ry - 3); vg.lineTo(rx - 3, ry + 3)
    vg.stroke()
  end
end

-- ============================================================================
-- 4. Master Entry Point
-- ============================================================================
function M.draw(e, frameCount, world)
  if not e then return end
  local mobAlpha = world and deathAnimation.getMobFadeAlpha(world) or 1.0
  if mobAlpha <= 0.005 then return end

  local fc = frameCount or 0
  local R = e.radius or 38
  local st = e.actionState

  vg.push()
  vg.setIdentity()
  vg.setAlpha(mobAlpha)
  vg.setLineCap("butt")
  vg.setLineJoin("miter")
  vg.translate(e.x or 0, e.y or 0)

  -- Special world-space states (before facing scale for afterImages)
  if st == "SPAWN_INTRO" then
    vg.scale(e.facing or 1, 1)
    drawVampireSpawnIntro(e, fc)
    vg.pop()
    love.graphics.setColor(1, 1, 1, 1)
    return
  end

  -- Helper: draw persistent world-space Crimson Bat Cage + Cleave Slash Arcs (stays visible during chained MIST_DASH!)
  local function drawWorldCageAndArcs()
    if e.crimsonCage then
      local cage = e.crimsonCage
      local cr = cage.radius or 160
      local gAng = cage.gapAngle or 0
      local gHalf = cage.gapHalf or 0.64
      local aStart = gAng + gHalf
      local aEnd = gAng + TAU - gHalf
      local fade = min(1, (cage.life or 0) / 14)

      vg.push()
      vg.translate(cage.x - e.x, cage.y - e.y)
      vg.setStrokeColor(1, 23 / 255, 68 / 255, (0.58 + sin(fc * 0.25) * 0.16) * fade)
      vg.setLineWidth(4.0)
      vg.beginPath()
      vg.arc(0, 0, cr, aStart, aEnd, false, 36)
      vg.stroke()

      vg.setStrokeColor(1, 160 / 255, 175 / 255, 0.55 * fade)
      vg.setLineWidth(1.4)
      vg.beginPath()
      vg.arc(0, 0, cr, aStart, aEnd, false, 36)
      vg.stroke()

      local bats = cage.batCount or 14
      for b = 0, bats - 1 do
        local frac = (bats > 1) and (b / (bats - 1)) or 0
        local ba = aStart + (aEnd - aStart) * frac
        local bx = cos(ba) * cr
        local by = sin(ba) * cr + sin(fc * 0.35 + b) * 3
        local flap = sin(fc * 0.6 + b * 1.1) * 4
        vg.setFillColor(1, 23 / 255, 68 / 255, 0.92 * fade)
        drawBatShape(bx, by, 7.5, -4, 3.5, flap)
        vg.setFillColor(1, 220 / 255, 225 / 255, 0.85 * fade)
        vg.fillCircle(bx, by - 1, 1.3, 6)
      end

      for _, sg in ipairs({ -1, 1 }) do
        local ga = gAng + sg * (gHalf - 0.08)
        vg.setFillColor(1, 218 / 255, 110 / 255, 0.92 * fade)
        vg.fillCircle(cos(ga) * cr, sin(ga) * cr, 4.0, 10)
      end
      local tipX, tipY = cos(gAng) * (cr + 12), sin(gAng) * (cr + 12)
      vg.setStrokeColor(1, 232 / 255, 148 / 255, 0.85 * fade)
      vg.setLineWidth(2.0)
      vg.beginPath()
      vg.moveTo(tipX - cos(gAng - 0.65) * 10, tipY - sin(gAng - 0.65) * 10)
      vg.lineTo(tipX, tipY)
      vg.lineTo(tipX - cos(gAng + 0.65) * 10, tipY - sin(gAng + 0.65) * 10)
      vg.stroke()
      vg.pop()
    end

    if e.slashArcs and #e.slashArcs > 0 then
      for i = 1, #e.slashArcs do
        local sa = e.slashArcs[i]
        local p = max(0, min(1, (sa.life or 0) / max(1, sa.maxLife or 24)))
        vg.push()
        vg.translate((sa.x or e.x) - e.x, (sa.y or e.y) - e.y)
        local sr = (sa.radius or 132) * (0.94 + (1 - p) * 0.14)
        local a0 = (sa.angle or 0) - (sa.arcHalf or PI * 0.42)
        local a1 = (sa.angle or 0) + (sa.arcHalf or PI * 0.42)
        vg.setStrokeColor(1, 23 / 255, 68 / 255, p * 0.72)
        vg.setLineWidth(14 * p + 2)
        vg.beginPath()
        vg.arc(0, 0, sr, a0, a1, false, 24)
        vg.stroke()
        vg.setStrokeColor(1, 1, 1, p * 0.90)
        vg.setLineWidth(3.6 * p + 0.8)
        vg.beginPath()
        vg.arc(0, 0, sr + 3, a0, a1, false, 24)
        vg.stroke()
        vg.pop()
      end
    end
  end

  drawWorldCageAndArcs()

  if st == "TELEPORTING" then
    vg.scale(e.facing or 1, 1)
    drawTeleportDeparture(e, fc)
    vg.pop()
    love.graphics.setColor(1, 1, 1, 1)
    return
  end

  if e.mistState == "DASHING" then
    drawMistAfterImages(e)
    vg.scale(e.facing or 1, 1)
    drawMistVortex(e, fc)
    vg.pop()
    love.graphics.setColor(1, 1, 1, 1)
    return
  end

  vg.scale(e.facing or 1, 1)

  local pc = e.phaseCinematic
    or (world and world.phaseCinematic and world.phaseCinematic.boss == e and world.phaseCinematic or nil)
  local morph = pc and (pc.morphProgress or 0) or (e.transformationProgress or 0)
  local isVuln = not not e.isVulnerable
  local isEnraged = (not not e.isEnraged) or (morph > 0.05)
  local isWindup = (st == "WINDUP")
  local isChanneling = (st == "CHANNELING_SPIRAL")
  local bob = isVuln and 12 or (e.floatBob or 0)

  -- 1. Ground miasma / contact shadow or Vulnerability Glyph
  if isVuln then
    drawVulnerabilityGliph(e, fc)
  else
    drawGroundMistAndShadow(R, bob, fc, isEnraged, nil)

    if isEnraged and floor(fc) % 3 == 0 then
      local sparkX = (random() - 0.5) * 55
      local sparkY = 32 - random() * 45 + bob
      vg.setFillColor((random() < 0.5) and "#ff4757" or "#ffa502")
      vg.fillRect(sparkX, sparkY, 2.5, 2.5)
    end
  end

  -- 2. Wing dynamics & Hexa-Alar metamorphosis
  local flapRate = isEnraged and (pc and (0.16 + 0.12 * morph) or 0.28) or 0.16
  local wingFlap = isVuln and 0 or sin(fc * flapRate) * 14
  local enragedSpan = pc and (1.0 + 0.28 * morph) or 1.28
  local wingSpan = 1.0
  if isVuln then
    wingSpan = 0.55
  elseif (e.wingBurstTimer or 0) > 0 then
    wingSpan = 1.72
  elseif isWindup and e.currentSkill == "REPULSION" then
    wingSpan = 0.62
  elseif isEnraged then
    wingSpan = enragedSpan
  elseif isChanneling then
    wingSpan = 1.40
  elseif e.currentSkill == "REPULSION" then
    wingSpan = 1.50
  elseif e.isWingPrepping then
    wingSpan = 1.35
  end

  -- Dynamic torso lean around lower pivot (0, 12)
  local lean = e.animLean or 0
  if lean ~= 0 and not isVuln then
    vg.translate(0, 12)
    vg.rotate(lean)
    vg.translate(0, -12)
  end

  -- Gargoyle summon crimson halo flash behind crown/chest
  if (e.summonFlashTimer or 0) > 0 then
    local sf = (e.summonFlashTimer or 0) / 24
    vg.setStrokeColor(1, 23 / 255, 68 / 255, sf * 0.92)
    vg.setLineWidth(3.2)
    vg.strokeCircle(0, -14 + bob, 44 + (1 - sf) * 28, 28)
    vg.setFillColor(1, 23 / 255, 68 / 255, sf * 0.22)
    vg.fillCircle(0, -14 + bob, 40, 24)
  end

  if isWindup or isChanneling then
    vg.translate((random() - 0.5) * 2.5, (random() - 0.5) * 2.5)
  end

  -- Secondary lower wings (P2 Hexa-Alar)
  local secWingScale = pc and min(1.0, morph * 1.35) or (isEnraged and 1.0 or 0)
  if secWingScale > 0.01 and not isVuln then
    drawSecondaryWings(wingFlap, wingSpan * secWingScale, fc)
  end

  -- Crimson electric arcs during slow-motion wing sprouting
  if pc and morph > 0.12 and morph < 0.92 then
    local arcAlpha = sin(morph * PI) * 0.75
    vg.setStrokeColor(1, 23 / 255, 68 / 255, arcAlpha)
    vg.setLineWidth(2.0)
    for side = -1, 1, 2 do
      vg.beginPath()
      vg.arc(side * 18, -12 + bob, 34 * morph, -0.6 * PI, 0.2 * PI, false, 16)
      vg.stroke()
    end
  end

  -- Primary bat wings
  drawSingleWing(-1, wingFlap, wingSpan, isVuln, isEnraged, fc)
  drawSingleWing(1, wingFlap, wingSpan, isVuln, isEnraged, fc)

  -- PINCER_SHOT charging orbs on both wings (separate calls)
  if (e.isWingPrepping and e.currentSkill == "PINCER_SHOT") or (isWindup and e.currentSkill == "PINCER_SHOT") then
    local orbPulse = (sin(fc * 0.3) + 1) * 2.4
    local orbR = 5 + orbPulse
    vg.setFillColor("#ff1744")
    vg.fillCircle(-58, -45 + bob, orbR, 16)
    vg.fillCircle(58, -45 + bob, orbR, 16)
    vg.setStrokeColor("#ffffff")
    vg.setLineWidth(1.6)
    vg.strokeCircle(-58, -45 + bob, orbR, 16)
    vg.strokeCircle(58, -45 + bob, orbR, 16)
  end

  -- REPULSION gale aura
  if isWindup and e.currentSkill == "REPULSION" then
    local repPulse = (sin(fc * 0.4) + 1) * 3
    vg.setStrokeColor("rgba(255, 23, 68, 0.85)")
    vg.setLineWidth(2.8)
    vg.strokeCircle(0, -10 + bob, 52 + repPulse, 28)
  end

  -- CHANNELING_SPIRAL rotating chest runic sigil
  if isChanneling then
    vg.push()
    vg.translate(0, -8 + bob)
    vg.rotate(fc * 0.12)
    vg.setStrokeColor("rgba(255, 23, 68, 0.8)")
    vg.setLineWidth(2.0)
    vg.strokeCircle(0, 0, 20, 24)
    vg.beginPath()
    for k = 0, 3 do
      local a = k * PI * 0.5
      vg.moveTo(cos(a) * 20, sin(a) * 20)
      vg.lineTo(cos(a + PI) * 20, sin(a + PI) * 20)
    end
    vg.stroke()
    vg.pop()
  end

  -- MIST_BRAKE expanding concentric warning ring
  if st == "MIST_BRAKE" then
    local brakePulse = ((e.actionTimer or 0) / 20) * 28
    vg.setStrokeColor("rgba(231, 76, 60, 0.9)")
    vg.setLineWidth(2.8)
    vg.strokeCircle(0, bob, R + brakePulse, 28)
  end

  -- 3. Layered body draw order
  drawFluidCape(bob, fc, isVuln, isEnraged)
  drawGothicArmor(bob, fc, isVuln, isEnraged)
  drawAristocraticJabot(bob, fc, isVuln, isEnraged)
  drawHeadAndFace(bob, fc, isVuln, isEnraged)
  drawClawsAndArms(bob, fc, isVuln, isEnraged, isWindup, isChanneling, e)

  -- 4. Crystallized Blood Scythe on CLEAVE
  if (isWindup and e.currentSkill == "CLEAVE") or e.isCleaving then
    drawBloodScythe(e, bob, fc)
  end

  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

-- Reusable anatomical parts exported for vampireLordIntro.lua (zero-GC)
M.PARTS = {
  drawGroundMistAndShadow = drawGroundMistAndShadow,
  drawSingleWing = drawSingleWing,
  drawSecondaryWings = drawSecondaryWings,
  drawFluidCape = drawFluidCape,
  drawCocoonFrontWrap = drawCocoonFrontWrap,
  drawGothicArmor = drawGothicArmor,
  drawAristocraticJabot = drawAristocraticJabot,
  drawImperialCrown = drawImperialCrown,
  drawHeadAndFace = drawHeadAndFace,
  drawClawsAndArms = drawClawsAndArms,
  drawBloodScythe = drawBloodScythe,
  drawArticulatedBat = drawArticulatedBat,
  drawBatShape = drawBatShape,
}

function M.getParts()
  return M.PARTS
end

local vampireLordIntro = require("src.render.bosses.vampireLordIntro")
vampireLordIntro.bindParts(M.PARTS)

return M
