-- Boss 1: Lorde Vampírico — 1:1 GPU Vector Renderer
-- Faithful port of src/entities/bosses/vampireLord/render.js (world-space; screen banner stays in bossRegistry for Fase V17).

local vg = require("src.render.vg")
local deathAnimation = require("src.render.deathAnimation")
local vampireLordIntro = require("src.render.bosses.vampireLordIntro")
local vampireMistDashRenderer = require("src.render.bosses.vampireMistDashRenderer")

local M = {}

local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt
local atan2 = math.atan2
local max = math.max
local min = math.min
local floor = math.floor
local random = math.random
local PI = math.pi
local TAU = PI * 2

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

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

-- Reusable anatomical opts tables (zero per-frame allocations)
local OPTS_WING  = { dim = false, veinGlow = 0, droopY = 0 }
local OPTS_CAPE  = { dim = false, capeOpen = 1.0, hideOrbitBats = false }
local OPTS_ARMOR = { dim = false, heartGlow = 1.0, heartPulse = 0, trimGlow = 0 }
local OPTS_HEAD  = { dim = false, headTilt = 0, eyeLit = 1.0, eyeFlare = 0, fangDrop = 0, rubyFlare = 0 }
local OPTS_ARMS  = {
  dim = false, spread = nil, reach = nil, liftY = nil,
  rightLiftY = 0, rightReachX = 0, clawGlow = 0,
  reveal = 0, leftReveal = nil, rightReveal = nil,
  rightGrip = nil, cleaveProg = 0,
}
local OPTS_SCYTHE = {
  progress = 0, alpha = 1.0, rotOffset = 0, scaleMult = 1.0,
  gripX = nil, gripY = nil, drawGripFingers = false, gripAlpha = 1.0,
  isEnraged = false, dim = false, isCleaving = false, isFollowThrough = false,
}

local G_CROWN_SPIKE_NORMAL = makeLinDesc(vg.compileStops({
  { 0.0, "#141416" },
  { 0.5, "#323438" },
  { 1.0, "#f1c40f" },
}))
local G_CROWN_SPIKE_ENR = makeLinDesc(vg.compileStops({
  { 0.0, "#24040c" },
  { 0.55, "#6b2a14" },
  { 1.0, "#ffb84d" },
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
  { 0.0, "rgba(255, 42, 85, 0.90)" },
  { 0.42, "rgba(186, 14, 46, 0.90)" },
  { 0.82, "rgba(74, 4, 18, 0.94)" },
  { 1.0, "rgba(22, 2, 7, 0.98)" },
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
  { 0.0, "#380512" },
  { 0.5, "#1f030b" },
  { 1.0, "#0b0105" },
}))
local G_CUIRASS_VULN = makeLinDesc(vg.compileStops({
  { 0.0, "#2b0716" },
  { 0.5, "#100307" },
  { 1.0, "#0c0206" },
}))

local G_SCYTHE_BLADE_NORMAL = makeRadDesc(vg.compileStops({
  { 0.0, "#ff8fa3" },
  { 0.25, "#ff1744" },
  { 0.65, "#9e0824" },
  { 1.0, "#3d020d" },
}))
local G_SCYTHE_BLADE_ENR = makeRadDesc(vg.compileStops({
  { 0.0, "#ffe0b2" },
  { 0.22, "#ff3358" },
  { 0.62, "#c40c2c" },
  { 1.0, "#4a020f" },
}))
local G_SCYTHE_BLADE_VULN = makeRadDesc(vg.compileStops({
  { 0.0, "#b8a0a8" },
  { 0.4, "#6e1c2b" },
  { 1.0, "#24060c" },
}))
local G_SCYTHE_TRAIL = makeLinDesc(vg.compileStops({
  { 0.0, "rgba(255, 23, 68, 0)" },
  { 0.55, "rgba(224, 18, 58, 0.52)" },
  { 0.90, "rgba(255, 130, 150, 0.78)" },
  { 1.0, "rgba(255, 255, 255, 0.88)" },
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

local G_HEART_RUBY_NORMAL = makeRadDesc(vg.compileStops({
  { 0.0, "#ff7675" },
  { 0.45, "#ff1744" },
  { 1.0, "#6e081c" },
}))
local G_HEART_RUBY_ENR = makeRadDesc(vg.compileStops({
  { 0.0, "#ffb8b8" },
  { 0.4, "#ff0037" },
  { 1.0, "#590212" },
}))

local CROWN_SPIKES = {
  { x = -11, w = 3.5, h = 8,  slant = -2 },
  { x = -6,  w = 4.0, h = 14, slant = -1 },
  { x = 0,   w = 5.0, h = 20, slant = 0 },
  { x = 6,   w = 4.0, h = 14, slant = 1 },
  { x = 11,  w = 3.5, h = 8,  slant = 2 },
}

local JABOT_TIERS = {
  { w = 12.5, h = 4.6, yOff = 1.0, col = "#cfd4dc", vulnCol = "#6c7a89" },
  { w = 9.2,  h = 6.2, yOff = 3.2, col = "#eef1f6", vulnCol = "#8395a7" },
}

-- ============================================================================
-- Helper: crisp stylized bat silhouette & 2-segment articulated bat
-- ============================================================================
local function drawBatShape(bx, by, halfSpan, topY, botY, flap)
  vg.beginPath()
  vg.moveTo(bx, by)
  vg.lineTo(bx - halfSpan, by + topY + flap)
  vg.lineTo(bx - 2, by + botY)
  vg.closePath()
  vg.moveTo(bx, by)
  vg.lineTo(bx - 2, by + botY)
  vg.lineTo(bx + 2, by + botY)
  vg.closePath()
  vg.moveTo(bx, by)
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
  local m2X = hs * 0.24
  local m2Y = hs * 0.16 + fl * 0.14
  local headTop = -hs * 0.30
  local tailY = hs * 0.32
  local bodyW = hs * 0.18

  vg.push()
  vg.translate(bx, by)
  if tilt and tilt ~= 0 then vg.rotate(tilt) end
  if a < 0.999 then vg.mulAlpha(a) end

  -- Strictly convex multi-part gothic bat (zero concave triangulation / pcall overhead)
  vg.setFillColor(bodyCol or "#0a0104")
  vg.beginPath()
  -- Central torso diamond
  vg.moveTo(0, -hs * 0.20)
  vg.lineTo(bodyW, 0)
  vg.lineTo(0, tailY)
  vg.lineTo(-bodyW, 0)
  vg.closePath()
  -- Left wing inner panel (convex quad)
  vg.moveTo(-bodyW * 0.6, -hs * 0.08)
  vg.lineTo(-elX, elY)
  vg.lineTo(-m2X, m2Y)
  vg.lineTo(-bodyW * 0.5, hs * 0.20)
  vg.closePath()
  -- Left wing outer panel (convex triangle)
  vg.moveTo(-elX, elY)
  vg.lineTo(-tipX, tipY)
  vg.lineTo(-m1X, m1Y)
  vg.closePath()
  -- Left wing inner scallop bridge (convex triangle)
  vg.moveTo(-elX, elY)
  vg.lineTo(-m1X, m1Y)
  vg.lineTo(-m2X, m2Y)
  vg.closePath()
  -- Right wing inner panel (convex quad)
  vg.moveTo(bodyW * 0.6, -hs * 0.08)
  vg.lineTo(elX, elY)
  vg.lineTo(m2X, m2Y)
  vg.lineTo(bodyW * 0.5, hs * 0.20)
  vg.closePath()
  -- Right wing outer panel (convex triangle)
  vg.moveTo(elX, elY)
  vg.lineTo(tipX, tipY)
  vg.lineTo(m1X, m1Y)
  vg.closePath()
  -- Right wing inner scallop bridge (convex triangle)
  vg.moveTo(elX, elY)
  vg.lineTo(m1X, m1Y)
  vg.lineTo(m2X, m2Y)
  vg.closePath()
  -- Pointed ears (convex triangles)
  vg.moveTo(-bodyW * 0.35, -hs * 0.14)
  vg.lineTo(-hs * 0.14, headTop)
  vg.lineTo(-bodyW * 0.9, -hs * 0.04)
  vg.closePath()
  vg.moveTo(bodyW * 0.35, -hs * 0.14)
  vg.lineTo(hs * 0.14, headTop)
  vg.lineTo(bodyW * 0.9, -hs * 0.04)
  vg.closePath()
  vg.fill()

  if rimCol then
    vg.setStrokeColor(rimCol)
    vg.setLineWidth(max(0.65, hs * 0.075))
    vg.beginPath()
    vg.moveTo(-tipX, tipY); vg.lineTo(-elX, elY); vg.lineTo(-bodyW, -hs * 0.08)
    vg.moveTo(tipX, tipY); vg.lineTo(elX, elY); vg.lineTo(bodyW, -hs * 0.08)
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
-- 2. Crown, Jabot, Wings, Cape, Armor, Head, Claws & Blood Scythe
-- ============================================================================
local function drawImperialCrown(headY, _bob, fc, isVuln, isEnraged, opts)
  vg.push()
  local dim = isVuln or (opts and opts.dim)
  local rubyFlare = (opts and opts.rubyFlare) or 0
  local crownBaseY = headY - 14
  local pulse = sin(fc * (isEnraged and 0.22 or 0.12))

  local goldTrim = dim and "#5a4608" or (isEnraged and "#d98a2b" or "#f1c40f")
  local ironBase = dim and "#0d0407" or (isEnraged and "#24040c" or "#141416")
  local spikeGrad = dim and G_CROWN_SPIKE_VULN or (isEnraged and G_CROWN_SPIKE_ENR or G_CROWN_SPIKE_NORMAL)

  -- Subtle awakened crimson-gold gothic arc behind crown points in Phase 2 (zero blurry halo)
  if isEnraged and not dim then
    local arcCy = crownBaseY + 2
    vg.setStrokeColor(1, 30 / 255, 68 / 255, 0.72)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.arc(0, arcCy, 21, -PI * 0.84, -PI * 0.16, false, 18)
    vg.stroke()

    vg.setStrokeColor(1, 192 / 255, 92 / 255, 0.55)
    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.arc(0, arcCy, 18.5, -PI * 0.80, -PI * 0.20, false, 16)
    vg.stroke()

    for k = 0, 2 do
      local ang = -PI * 0.72 + k * (PI * 0.22) + sin(fc * 0.06 + k * 2.1) * 0.04
      local mx = cos(ang) * 21.5
      local my = arcCy + sin(ang) * 21.5
      local dr = 1.6 + sin(fc * 0.14 + k * 1.9) * 0.45
      vg.setFillColor(k == 1 and "#ffe8cc" or "#ffc05c")
      vg.beginPath()
      vg.moveTo(mx, my - dr * 1.25); vg.lineTo(mx + dr * 0.85, my)
      vg.lineTo(mx, my + dr * 1.25); vg.lineTo(mx - dr * 0.85, my)
      vg.closePath()
      vg.fill()
    end
  end

  -- 1. Gothic diadem arch (2 strictly convex quads meeting at center)
  vg.setFillColor(ironBase)
  vg.beginPath()
  vg.moveTo(-13, crownBaseY)
  vg.lineTo(0, crownBaseY - 2)
  vg.lineTo(0, crownBaseY + 2.2)
  vg.lineTo(-11, crownBaseY + 4)
  vg.closePath()
  vg.moveTo(0, crownBaseY - 2)
  vg.lineTo(13, crownBaseY)
  vg.lineTo(11, crownBaseY + 4)
  vg.lineTo(0, crownBaseY + 2.2)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.55)
  vg.beginPath()
  vg.moveTo(-13, crownBaseY)
  vg.lineTo(0, crownBaseY - 2)
  vg.lineTo(13, crownBaseY)
  vg.lineTo(11, crownBaseY + 4)
  vg.lineTo(0, crownBaseY + 2.2)
  vg.lineTo(-11, crownBaseY + 4)
  vg.closePath()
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
      if isEnraged and not dim then
        vg.setFillColor("#ff3b60")
        vg.beginPath()
        vg.moveTo(tipX, tipY - 3.6); vg.lineTo(tipX + 2.2, tipY)
        vg.lineTo(tipX, tipY + 3.6); vg.lineTo(tipX - 2.2, tipY)
        vg.closePath()
        vg.fill()
        vg.setFillColor("#ffe8cc")
        vg.beginPath()
        vg.moveTo(tipX, tipY - 2.2); vg.lineTo(tipX + 1.1, tipY)
        vg.lineTo(tipX, tipY + 2.2); vg.lineTo(tipX - 1.1, tipY)
        vg.closePath()
        vg.fill()
      else
        vg.setFillColor("#ffffff")
        vg.fillRect(tipX - 1, tipY - 1, 2, 2)
      end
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

  -- Two deterministic rising diamond embers above the awakened crown (zero random flicker)
  if isEnraged and not dim then
    for k = 0, 1 do
      local ph = (fc * 0.022 + k * 0.5) % 1.0
      local ex = ((k == 0) and -12 or 12) + sin(fc * 0.09 + k * 3.1) * 4.5
      local ey = crownBaseY - 8 - ph * 18
      local dr = (1 - ph * 0.55) * 1.9
      vg.setFillColor(1, k == 0 and 192 / 255 or 71 / 255, k == 0 and 92 / 255 or 96 / 255, (1 - ph) * 0.85)
      vg.beginPath()
      vg.moveTo(ex, ey - dr * 1.3); vg.lineTo(ex + dr * 0.8, ey)
      vg.lineTo(ex, ey + dr * 1.3); vg.lineTo(ex - dr * 0.8, ey)
      vg.closePath()
      vg.fill()
    end
  end

  vg.pop()
end

local function drawAristocraticJabot(bob, fc, isVuln, isEnraged, opts)
  vg.push()
  local dim = isVuln or (opts and opts.dim)
  local jY = -19 + bob
  local sway = sin(fc * 0.12) * 1.1
  local goldTrim = dim and "#5a4608" or (isEnraged and "#d98a2b" or "#d4a928")

  -- 0. Dark recessed collar / neck shadow separating pale chin from white silk jabot
  vg.setFillColor("#0d0206")
  vg.beginPath()
  vg.moveTo(-9, -20 + bob)
  vg.lineTo(9, -20 + bob)
  vg.lineTo(0, -10.5 + bob)
  vg.closePath()
  vg.fill()

  -- 1. Two compact ruffled silk tiers perched at collarbone (leaves Heart Reliquary fully visible)
  for i = 1, #JABOT_TIERS do
    local t = JABOT_TIERS[i]
    local topY = jY + t.yOff
    local botY = jY + t.yOff + t.h

    vg.setFillColor(dim and t.vulnCol or t.col)
    vg.beginPath()
    vg.moveTo(-t.w * 0.5, topY)
    vg.quadraticCurveTo(-t.w * 0.56 + sway * 0.35, (topY + botY) * 0.5, -t.w * 0.20 + sway * 0.7, botY)
    vg.lineTo(t.w * 0.20 + sway * 0.7, botY)
    vg.quadraticCurveTo(t.w * 0.56 + sway * 0.35, (topY + botY) * 0.5, t.w * 0.5, topY)
    vg.closePath()
    vg.fill()

    -- Crisp lace outline on tier contour
    vg.setStrokeColor("rgba(255, 255, 255, 0.50)")
    vg.setLineWidth(0.7)
    vg.stroke()

    -- Center fold shadow line
    vg.setStrokeColor("rgba(47, 53, 66, 0.38)")
    vg.setLineWidth(0.9)
    vg.beginPath()
    vg.moveTo(sway * 0.35, topY)
    vg.lineTo(sway * 0.7, botY)
    vg.stroke()
  end

  -- 2. Single delicate gold collar chain linking shoulder clasps
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(-11, -18 + bob)
  vg.quadraticCurveTo(0, -10.8 + bob, 11, -18 + bob)
  vg.stroke()

  -- 3. Oval cameo brooch with mini-skull motif (clear of goat beard above & heart ring below)
  local bY = -14.0 + bob
  vg.setFillColor(goldTrim)
  vg.fillEllipse(0, bY, 3.4, 2.5, 0, 16)
  vg.setFillColor(isEnraged and "#ff0037" or "#800020")
  vg.fillEllipse(0, bY, 2.4, 1.7, 0, 14)

  vg.setFillColor("#f5f6fa")
  vg.fillRect(-0.8, bY - 0.85, 1.6, 1.2)
  vg.fillRect(-0.45, bY + 0.35, 0.9, 0.6)

  vg.pop()
end

-- Zero-GC tapered convex wing bone + subtle leading-edge highlight
local function drawTaperedBone(x0, y0, x1, y1, w0, w1, fillCol, hiCol)
  local dx, dy = x1 - x0, y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.001 then return end
  local nx, ny = -dy / len, dx / len
  local h0, h1 = w0 * 0.5, w1 * 0.5
  vg.setFillColor(fillCol)
  vg.beginPath()
  vg.moveTo(x0 + nx * h0, y0 + ny * h0)
  vg.lineTo(x1 + nx * h1, y1 + ny * h1)
  vg.lineTo(x1 - nx * h1, y1 - ny * h1)
  vg.lineTo(x0 - nx * h0, y0 - ny * h0)
  vg.closePath()
  vg.fill()
  if hiCol then
    local off0 = h0 * 0.55
    local off1 = h1 * 0.55
    if ny > 0 then
      off0 = -off0
      off1 = -off1
    end
    vg.setStrokeColor(hiCol)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(x0 + nx * off0, y0 + ny * off0)
    vg.lineTo(x1 + nx * off1, y1 + ny * off1)
    vg.stroke()
  end
end

-- Zero-GC sharp curved bony talon replacing circular pin-tip dots (strictly convex base quad + tip triangle)
local function drawWingClawTalon(bx, by, tx, ty, baseHalfW, len, baseCol, tipCol)
  local dx, dy = tx - bx, ty - by
  local d = sqrt(dx * dx + dy * dy)
  if d < 0.001 then return end
  local ux, uy = dx / d, dy / d
  local nx, ny = -uy, ux
  local midX = tx + ux * (len * 0.48) + nx * (baseHalfW * 0.16)
  local midY = ty + uy * (len * 0.48) + ny * (baseHalfW * 0.16)
  local tipX = tx + ux * len + nx * (baseHalfW * 0.58)
  local tipY = ty + uy * len + ny * (baseHalfW * 0.58)
  local b1x, b1y = tx - ux * 1.4 + nx * baseHalfW, ty - uy * 1.4 + ny * baseHalfW
  local b2x, b2y = tx - ux * 1.4 - nx * baseHalfW, ty - uy * 1.4 - ny * baseHalfW
  local m1x, m1y = midX + nx * (baseHalfW * 0.52), midY + ny * (baseHalfW * 0.52)
  local m2x, m2y = midX - nx * (baseHalfW * 0.52), midY - ny * (baseHalfW * 0.52)

  vg.setFillColor(baseCol)
  vg.beginPath()
  vg.moveTo(b1x, b1y)
  vg.lineTo(m1x, m1y)
  vg.lineTo(m2x, m2y)
  vg.lineTo(b2x, b2y)
  vg.closePath()
  vg.fill()

  vg.beginPath()
  vg.moveTo(m1x, m1y)
  vg.lineTo(tipX, tipY)
  vg.lineTo(m2x, m2y)
  vg.closePath()
  vg.fill()

  if tipCol then
    vg.setStrokeColor(tipCol)
    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.moveTo(b2x, b2y)
    vg.lineTo(m2x, m2y)
    vg.lineTo(tipX, tipY)
    vg.stroke()
  end
end

local function drawSecondaryWings(_flap, span, fc, _opts)
  local secFlap = sin(fc * 0.28 + 0.8) * 9
  local s = span * 0.78

  for side = -1, 1, 2 do
    vg.push()
    vg.scale(side, 1)
    vg.translate(0, 6)

    -- Swept outward & downward clearly beneath the raised primary wings (true quad-wing silhouette)
    local rootX, rootY = -10, 12
    local elbowX = -50 * s
    local elbowY = (20 + secFlap * 0.55) * s
    local tip1X = -110 * s
    local tip1Y = (24 + secFlap * 1.10) * s
    local tip2X = -94 * s
    local tip2Y = (60 + secFlap * 0.85) * s
    local tip3X = -60 * s
    local tip3Y = (88 + secFlap * 0.50) * s

    -- Rich arterial crimson membrane fading dark toward outer tips
    vg.setFillGradient(setRad(G_SEC_WING, elbowX * 0.82, elbowY, 5 * s, elbowX, elbowY + 12 * s, 72 * s))
    vg.beginPath()
    vg.moveTo(rootX, rootY)
    vg.lineTo(elbowX, elbowY)
    vg.lineTo(tip1X, tip1Y)
    vg.quadraticCurveTo(tip1X + 16 * s, (tip1Y + tip2Y) * 0.5, tip2X, tip2Y)
    vg.quadraticCurveTo(tip2X + 16 * s, (tip2Y + tip3Y) * 0.5 + 4 * s, tip3X, tip3Y)
    vg.quadraticCurveTo(tip3X + 18 * s, tip3Y - 12 * s, rootX, rootY + 34)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)

    -- Subtle root fold shadow
    vg.setFillGradient(setLin(G_WING_SHADE, rootX, rootY, elbowX, elbowY))
    vg.beginPath()
    vg.moveTo(rootX, rootY)
    vg.lineTo(elbowX, elbowY)
    vg.lineTo(tip2X, tip2Y)
    vg.quadraticCurveTo(tip3X + 16 * s, tip3Y - 12 * s, rootX, rootY + 34)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)

    -- Pulsing arterial blood veins + warm amber leading filament
    vg.setStrokeColor("rgba(255, 80, 102, 0.78)")
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(elbowX, elbowY)
    vg.quadraticCurveTo(elbowX - 24 * s, elbowY + 8 * s, tip1X, tip1Y)
    vg.moveTo(elbowX, elbowY)
    vg.quadraticCurveTo(elbowX - 14 * s, elbowY + 28 * s, tip2X, tip2Y)
    vg.moveTo(elbowX * 0.65, elbowY * 0.75 + 8 * s)
    vg.quadraticCurveTo(elbowX + 8 * s, elbowY + 42 * s, tip3X, tip3Y)
    vg.stroke()

    vg.setStrokeColor("rgba(255, 192, 92, 0.45)")
    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.moveTo(elbowX * 0.85, elbowY * 0.9 + 2 * s)
    vg.quadraticCurveTo(elbowX - 20 * s, elbowY + 6 * s, tip1X + 4 * s, tip1Y)
    vg.stroke()

    -- Tapered dark bones with burned-gold crest highlight
    drawTaperedBone(rootX, rootY, elbowX, elbowY, 4.2, 3.0, "#2e040e", "#e08e36")
    drawTaperedBone(elbowX, elbowY, tip1X, tip1Y, 3.0, 1.1, "#2e040e", "#e08e36")
    drawTaperedBone(elbowX, elbowY, tip2X, tip2Y, 2.5, 1.0, "#2e040e", nil)
    drawTaperedBone(elbowX, elbowY, tip3X, tip3Y, 2.1, 0.9, "#2e040e", nil)

    -- Elbow knuckle + downward-angled spur
    local kr = max(1.8, 2.6 * s)
    vg.setFillColor("#2e040e")
    vg.beginPath()
    vg.moveTo(elbowX, elbowY - kr); vg.lineTo(elbowX + kr, elbowY)
    vg.lineTo(elbowX, elbowY + kr); vg.lineTo(elbowX - kr, elbowY)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("#e08e36")
    vg.setLineWidth(0.85)
    vg.stroke()

    vg.setFillColor("#2e040e")
    vg.beginPath()
    vg.moveTo(elbowX - 2 * s, elbowY + 1.5)
    vg.lineTo(elbowX - 8 * s, elbowY + 10 * s)
    vg.lineTo(elbowX + 2.5 * s, elbowY + 1.0)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("#e85a3c")
    vg.setLineWidth(1.0)
    vg.stroke()

    -- Three sharp clawed talons in burned-gold/crimson with warm glint
    drawWingClawTalon(elbowX, elbowY, tip1X, tip1Y, 1.85, max(4.0, 7.0 * s), "#e85a3c", "#ffe0b2")
    drawWingClawTalon(elbowX, elbowY, tip2X, tip2Y, 1.65, max(3.6, 6.2 * s), "#e85a3c", "#ffe0b2")
    drawWingClawTalon(elbowX, elbowY, tip3X, tip3Y, 1.50, max(3.2, 5.6 * s), "#e85a3c", "#ffe0b2")

    vg.pop()
  end
end

local function drawSingleWing(side, flap, span, isVuln, isEnraged, fc, opts)
  vg.push()
  vg.scale(side, 1)

  local dim = isVuln or (opts and opts.dim)
  local veinGlow = (opts and opts.veinGlow) or 0
  local droopY = (opts and opts.droopY) or 0
  local hasVeinGlow = (not dim) and (veinGlow > 0)
  local boneCol = dim and "#1a0b12" or (isEnraged and "#380512" or "#1a040b")
  local boneHighlight = dim and "#3a1b25" or (isEnraged and "#d98a2b" or "#b38f4d")
  local veinCol = dim and "rgba(70, 10, 20, 0.3)" or (isEnraged and "rgba(255, 71, 87, 0.85)" or "rgba(231, 76, 60, 0.55)")

  local yLift = (isEnraged and not dim) and (-9 * span) or 0
  local rootX, rootY = -8, -18
  local elbowX = -52 * span
  local elbowY = (-62 + flap) * span + yLift + droopY * 0.95
  local tip1X = -98 * span
  local tip1Y = (-50 + flap * 1.35) * span + yLift + droopY * 1.45
  local tip2X = -92 * span
  local tip2Y = (-2 + flap * 1.05) * span + yLift + droopY * 1.05
  local tip3X = -72 * span
  local tip3Y = (36 + flap * 0.7) * span + yLift + droopY * 0.65
  local tip4X = -44 * span
  local tip4Y = (64 + flap * 0.3) * span + yLift + droopY * 0.30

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

  -- 4 & 5. Tapered bone structure with metallic/mineral rim highlight
  drawTaperedBone(rootX, rootY, elbowX, elbowY, 5.4, 4.0, boneCol, boneHighlight)
  drawTaperedBone(elbowX, elbowY, tip1X, tip1Y, 3.8, 1.2, boneCol, boneHighlight)
  drawTaperedBone(elbowX, elbowY, tip2X, tip2Y, 3.2, 1.1, boneCol, nil)
  drawTaperedBone(elbowX, elbowY, tip3X, tip3Y, 2.8, 1.0, boneCol, nil)
  drawTaperedBone(elbowX, elbowY, tip4X, tip4Y, 2.4, 0.9, boneCol, nil)

  -- Dark bone knuckle diamond at elbow joint
  local kr = max(2.0, 3.2 * span)
  vg.setFillColor(boneCol)
  vg.beginPath()
  vg.moveTo(elbowX, elbowY - kr)
  vg.lineTo(elbowX + kr, elbowY)
  vg.lineTo(elbowX, elbowY + kr)
  vg.lineTo(elbowX - kr, elbowY)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(boneHighlight)
  vg.setLineWidth(0.9)
  vg.stroke()

  -- 6. Sculpted elbow spur & 4 sharp bony digit talons with specular glint
  local clawCol = isEnraged and "#d98a2b" or (dim and "#636e72" or "#d4a928")
  local clawHi = dim and "#9aa5b1" or (isEnraged and "#ffe0b2" or "#fff3d1")

  -- Elbow spur (dark bone core + bright outer claw edge)
  vg.setFillColor(boneCol)
  vg.beginPath()
  vg.moveTo(elbowX - 1.5 * span, elbowY - 2.0)
  vg.lineTo(elbowX - 13 * span, elbowY - 15 + droopY * 0.35)
  vg.lineTo(elbowX + 2.8 * span, elbowY + 0.5)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(clawCol)
  vg.setLineWidth(1.25)
  vg.beginPath()
  vg.moveTo(elbowX - 1.5 * span, elbowY - 2.0)
  vg.lineTo(elbowX - 13 * span, elbowY - 15 + droopY * 0.35)
  vg.lineTo(elbowX + 2.8 * span, elbowY + 0.5)
  vg.stroke()

  local talonLen = max(4.0, 7.5 * span)
  drawWingClawTalon(elbowX, elbowY, tip1X, tip1Y, 2.2, talonLen, clawCol, clawHi)
  drawWingClawTalon(elbowX, elbowY, tip2X, tip2Y, 2.0, talonLen * 0.92, clawCol, clawHi)
  drawWingClawTalon(elbowX, elbowY, tip3X, tip3Y, 1.85, talonLen * 0.86, clawCol, clawHi)
  drawWingClawTalon(elbowX, elbowY, tip4X, tip4Y, 1.7, talonLen * 0.80, clawCol, clawHi)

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

  local wave1 = sin(fc * 0.12) * 8 * waveMul
  local wave2 = cos(fc * 0.15) * 7 * waveMul
  local wave3 = sin(fc * 0.19) * 5 * waveMul

  local capeOuter = dim and "#140206" or (isEnraged and "#26030b" or "#140207")
  local capeInner = dim and "#380511" or (isEnraged and "#b80f2d" or "#72081d")
  local goldTrim = dim and "#5a4608" or (isEnraged and "#d98a2b" or "#cfa222")
  local goldBright = dim and "#7c6314" or (isEnraged and "#ffc05c" or "#f5d469")
  local seamCol = dim and "#20050c" or (isEnraged and "#5c141c" or "#23050f")

  -- 1. Dracula high gothic collar (slightly lowered peak so crown breathes cleanly)
  local cTopY = -26 + (-61 + 26) * collarY + bob
  local cMidY = -26 + (-41 + 26) * collarY + bob
  local cBackY = -26 + (-39 + 26) * collarY + bob
  local ciTopY = -26 + (-56 + 26) * collarY + bob
  vg.setFillColor("#0a0104")
  vg.beginPath()
  vg.moveTo(-18 * collarX, -26 + bob)
  vg.lineTo(-37 * collarX, cTopY)
  vg.lineTo(-22 * collarX, cMidY)
  vg.lineTo(-12 * collarX, cBackY)
  vg.lineTo(12 * collarX, cBackY)
  vg.lineTo(22 * collarX, cMidY)
  vg.lineTo(37 * collarX, cTopY)
  vg.lineTo(18 * collarX, -26 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.5)
  vg.stroke()

  -- Inner crimson collar lining
  vg.setFillColor(capeInner)
  vg.beginPath()
  vg.moveTo(-16 * collarX, -28 + bob)
  vg.lineTo(-32 * collarX, ciTopY)
  vg.lineTo(-10 * collarX, cMidY)
  vg.lineTo(10 * collarX, cMidY)
  vg.lineTo(32 * collarX, ciTopY)
  vg.lineTo(16 * collarX, -28 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#0a0104")
  vg.setLineWidth(1.0)
  vg.stroke()

  -- 2. Billowing inner crimson damask lining (tailored silhouette)
  vg.setFillColor(capeInner)
  vg.beginPath()
  vg.moveTo(-25 * sx, -18 + bob)
  vg.bezierCurveTo((-43 + wave1) * sx, 24 + bob, (-33 + wave2) * sx, 62 + bob, (-15 + wave3) * sx, 74 + bob)
  vg.lineTo((15 + wave3) * sx, 74 + bob)
  vg.bezierCurveTo((33 + wave2) * sx, 62 + bob, (43 + wave1) * sx, 24 + bob, 25 * sx, -18 + bob)
  vg.closePath()
  vg.fill()

  -- Subtle damask arabesques
  vg.setStrokeColor(isEnraged and "rgba(255, 71, 87, 0.25)" or "rgba(241, 196, 15, 0.20)")
  vg.setLineWidth(1.0)
  vg.beginPath()
  for d = -18, 18, 9 do
    vg.moveTo((d + wave2 * 0.3) * sx, 16 + bob)
    vg.lineTo((d * 0.7 + wave3 * 0.5) * sx, 56 + bob)
  end
  vg.stroke()

  -- 3. Scalloped bat-wing obsidian outer cape (more tailored aristocratic drape)
  vg.setFillColor(capeOuter)
  vg.beginPath()
  vg.moveTo(-26 * sx, -18 + bob)
  vg.bezierCurveTo((-46 + wave1) * sx, 26 + bob, (-37 + wave2) * sx, 64 + bob, (-25 + wave1) * sx, 75 + bob)
  vg.quadraticCurveTo((-15 + wave2) * sx, 68 + bob, (-6 + wave3) * sx, 78 + bob)
  vg.quadraticCurveTo(0, 70 + bob, (6 + wave3) * sx, 78 + bob)
  vg.quadraticCurveTo((15 + wave2) * sx, 68 + bob, (25 + wave1) * sx, 75 + bob)
  vg.bezierCurveTo((37 + wave2) * sx, 64 + bob, (46 + wave1) * sx, 26 + bob, 26 * sx, -18 + bob)
  vg.closePath()
  vg.fill()

  -- Subtle 3D vertical drapery creases (breaks flat dark silhouette)
  vg.push()
  vg.mulAlpha(0.65)
  vg.setStrokeColor(seamCol)
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(-18 * sx, -6 + bob)
  vg.quadraticCurveTo((-28 + wave1 * 0.55) * sx, 30 + bob, (-21 + wave1 * 0.8) * sx, 69 + bob)
  vg.moveTo(-9 * sx, 10 + bob)
  vg.quadraticCurveTo((-13 + wave2 * 0.45) * sx, 40 + bob, (-8 + wave3 * 0.8) * sx, 72 + bob)
  vg.moveTo(9 * sx, 10 + bob)
  vg.quadraticCurveTo((13 + wave2 * 0.45) * sx, 40 + bob, (8 + wave3 * 0.8) * sx, 72 + bob)
  vg.moveTo(18 * sx, -6 + bob)
  vg.quadraticCurveTo((28 + wave1 * 0.55) * sx, 30 + bob, (21 + wave1 * 0.8) * sx, 69 + bob)
  vg.stroke()
  vg.pop()

  -- 4. Refined gold embroidered trim along outer edge (open top + subtle bright thread)
  vg.setLineJoin("round")
  vg.setLineCap("round")
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.65)
  vg.beginPath()
  vg.moveTo(-26 * sx, -18 + bob)
  vg.bezierCurveTo((-46 + wave1) * sx, 26 + bob, (-37 + wave2) * sx, 64 + bob, (-25 + wave1) * sx, 75 + bob)
  vg.quadraticCurveTo((-15 + wave2) * sx, 68 + bob, (-6 + wave3) * sx, 78 + bob)
  vg.quadraticCurveTo(0, 70 + bob, (6 + wave3) * sx, 78 + bob)
  vg.quadraticCurveTo((15 + wave2) * sx, 68 + bob, (25 + wave1) * sx, 75 + bob)
  vg.bezierCurveTo((37 + wave2) * sx, 64 + bob, (46 + wave1) * sx, 26 + bob, 26 * sx, -18 + bob)
  vg.stroke()

  vg.push()
  vg.mulAlpha(0.45)
  vg.setStrokeColor(goldBright)
  vg.setLineWidth(0.8)
  vg.stroke()
  vg.pop()

  vg.setLineJoin("miter")
  vg.setLineCap("butt")

  -- 5. Three articulated orbiting bats shedding from the cape hem
  if not hideBats then
    local batTime = fc * 0.08
    local bBody = isEnraged and "#24030b" or "#090105"
    local bRim = isEnraged and "rgba(255, 118, 117, 0.55)" or "rgba(255, 78, 96, 0.42)"
    for b = 0, 2 do
      local bOff = b * (TAU / 3)
      local bFlap = sin(fc * 0.45 + b) * 3.4
      local baseX = (b == 0 and -36) or (b == 1 and 36) or 0
      local bx = baseX + cos(batTime + bOff) * 13
      local by = 52 + bob + sin(batTime * 1.6 + bOff) * 15
      drawArticulatedBat(bx, by, 5.8, bFlap, sin(batTime + bOff) * 0.22, 0.92, bBody, "#ff1744", bRim)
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
  local goldTrim = dim and "#5a4608" or (isEnraged and "#d98a2b" or "#d9ae2b")
  local goldBright = dim and "#7c6314" or (isEnraged and "#ffc05c" or "#f5d469")
  local seamCol = dim and "#241908" or (isEnraged and "#5c141c" or "#6e5315")
  local darkGold = dim and "#3d2e01" or (isEnraged and "#7a3b0e" or "#8c690d")
  local cuirassGrad = dim and G_CUIRASS_VULN or (isEnraged and G_CUIRASS_ENR or G_CUIRASS_NORMAL)
  local heartY = 2 + bob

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

  -- Subtle base perimeter seam + selective V-edge imperial trim (no heavy yellow box wireframe)
  vg.setStrokeColor(seamCol)
  vg.setLineWidth(1.5)
  vg.stroke()

  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.3)
  vg.beginPath()
  vg.moveTo(-25, -26 + bob)
  vg.lineTo(-19, 18 + bob)
  vg.lineTo(0, 29 + bob)
  vg.lineTo(19, 18 + bob)
  vg.lineTo(25, -26 + bob)
  vg.stroke()

  -- Anatomical inner bevel plate
  vg.setFillColor("rgba(10, 1, 4, 0.65)")
  vg.beginPath()
  vg.moveTo(-16, -22 + bob)
  vg.lineTo(0, -14 + bob)
  vg.lineTo(16, -22 + bob)
  vg.lineTo(13, 14 + bob)
  vg.lineTo(0, 24 + bob)
  vg.lineTo(-13, 14 + bob)
  vg.closePath()
  vg.fill()

  -- 2. Sculpted 3-layer arterial blood fissures radiating from Heart Reliquary (P2 Enraged)
  if isEnraged and not dim then
    vg.setLineCap("round")
    vg.setLineJoin("round")
    -- Layer 1: contained arterial glow
    vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.42)
    vg.setLineWidth(3.0)
    vg.beginPath()
    vg.moveTo(0, heartY); vg.lineTo(-9, -6 + bob); vg.lineTo(-15, -14 + bob); vg.lineTo(-22, -20 + bob)
    vg.moveTo(0, heartY); vg.lineTo(9, -6 + bob);  vg.lineTo(15, -14 + bob);  vg.lineTo(22, -20 + bob)
    vg.moveTo(0, heartY); vg.lineTo(-12, 1 + bob); vg.lineTo(-19, -2 + bob)
    vg.moveTo(0, heartY); vg.lineTo(12, 1 + bob);  vg.lineTo(19, -2 + bob)
    vg.moveTo(0, heartY); vg.lineTo(-6, 10 + bob); vg.lineTo(-10, 17 + bob)
    vg.moveTo(0, heartY); vg.lineTo(6, 10 + bob);  vg.lineTo(10, 17 + bob)
    vg.stroke()

    -- Layer 2: live arterial crimson fissure
    vg.setStrokeColor("#ff1e4d")
    vg.setLineWidth(1.45)
    vg.stroke()

    -- Layer 3: hot amber-white core strictly on proximal chest branches near the heart
    vg.setStrokeColor("#ffd8a8")
    vg.setLineWidth(0.7)
    vg.beginPath()
    vg.moveTo(0, heartY); vg.lineTo(-9, -6 + bob)
    vg.moveTo(0, heartY); vg.lineTo(9, -6 + bob)
    vg.moveTo(0, heartY); vg.lineTo(-12, 1 + bob)
    vg.moveTo(0, heartY); vg.lineTo(12, 1 + bob)
    vg.moveTo(0, heartY); vg.lineTo(-6, 10 + bob)
    vg.moveTo(0, heartY); vg.lineTo(6, 10 + bob)
    vg.stroke()
    vg.setLineCap("butt")
    vg.setLineJoin("miter")
  end

  -- 3. Three-blade segmented gargoyle pauldrons + upper forged spur (clean edge hierarchy)
  local spurFill = dim and "#2b2109" or (isEnraged and "#5a0e1d" or "#3e2f0a")
  for s = -1, 1, 2 do
    vg.push()
    vg.scale(s, 1)

    -- Blade 1 (upper)
    vg.setFillColor(isEnraged and "#5a071a" or "#2e0817")
    vg.beginPath()
    vg.moveTo(18, -32 + bob)
    vg.lineTo(46, -44 + bob)
    vg.lineTo(42, -22 + bob)
    vg.lineTo(22, -18 + bob)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("#0a0104")
    vg.setLineWidth(1.2)
    vg.stroke()
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(18, -32 + bob)
    vg.lineTo(46, -44 + bob)
    vg.lineTo(42, -22 + bob)
    vg.stroke()
    vg.push()
    vg.mulAlpha(0.65)
    vg.setStrokeColor(goldBright)
    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.moveTo(20, -32.2 + bob)
    vg.lineTo(45, -43.2 + bob)
    vg.stroke()
    vg.pop()

    -- Upper extra spur (dark bronze/obsidian with sharp lit top edge)
    vg.setFillColor(spurFill)
    vg.beginPath()
    vg.moveTo(40, -38 + bob)
    vg.lineTo(50, -48 + bob)
    vg.lineTo(44, -32 + bob)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("#0a0104")
    vg.setLineWidth(0.9)
    vg.stroke()
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(1.15)
    vg.beginPath()
    vg.moveTo(40, -38 + bob)
    vg.lineTo(50, -48 + bob)
    vg.stroke()
    vg.setStrokeColor(goldBright)
    vg.setLineWidth(0.8)
    vg.beginPath()
    vg.moveTo(46, -44 + bob)
    vg.lineTo(50, -48 + bob)
    vg.stroke()

    -- Blade 2 (middle)
    vg.setFillColor(isEnraged and "#450614" or "#220612")
    vg.beginPath()
    vg.moveTo(20, -20 + bob)
    vg.lineTo(44, -22 + bob)
    vg.lineTo(38, -8 + bob)
    vg.lineTo(18, -8 + bob)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("#0a0104")
    vg.setLineWidth(1.2)
    vg.stroke()
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(20, -20 + bob)
    vg.lineTo(44, -22 + bob)
    vg.lineTo(38, -8 + bob)
    vg.stroke()

    -- Blade 3 (lower articulation)
    vg.setFillColor(isEnraged and "#33040e" or "#17030c")
    vg.beginPath()
    vg.moveTo(20, -8 + bob)
    vg.lineTo(38, -8 + bob)
    vg.lineTo(32, 4 + bob)
    vg.lineTo(18, 4 + bob)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("#0a0104")
    vg.setLineWidth(1.2)
    vg.stroke()
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(38, -8 + bob)
    vg.lineTo(32, 4 + bob)
    vg.lineTo(18, 4 + bob)
    vg.stroke()

    vg.pop()
  end

  -- 4. Chest gold filigrees framing the uncovered Heart Reliquary
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.15)
  vg.beginPath()
  vg.moveTo(-14, -14 + bob); vg.lineTo(0, -7 + bob); vg.lineTo(14, -14 + bob)
  vg.moveTo(-15, -4 + bob);  vg.lineTo(-10, 8 + bob)
  vg.moveTo(15, -4 + bob);   vg.lineTo(10, 8 + bob)
  vg.stroke()

  if trimGlow > 0.02 then
    vg.setStrokeColor(1, 216 / 255, 107 / 255, min(1, trimGlow * 0.72))
    vg.setLineWidth(1.3)
    vg.beginPath()
    vg.moveTo(-14, -14 + bob); vg.lineTo(0, -7 + bob); vg.lineTo(14, -14 + bob)
    vg.moveTo(-15, -4 + bob);  vg.lineTo(-10, 8 + bob)
    vg.moveTo(15, -4 + bob);   vg.lineTo(10, 8 + bob)
    vg.stroke()
  end

  -- 5. Gyroscopic Heart Reliquary (fully visible at chest center, double Lub-Dub beat)
  local tHeart = (fc * (isEnraged and 0.24 or 0.13)) % TAU
  local s1 = sin(tHeart)
  local s2 = sin(tHeart + 0.35)
  local beat = (s1 * s1 * s1 * s1 * s1 * s1 * s1 * s1) * 2.2 + (s2 * s2 * s2 * s2 * s2 * s2 * s2 * s2) * 1.4
  local gemR = 5.0 + (dim and 0 or beat) + heartPulse

  if heartGlow > 0.05 then
    local fadeHeart = heartGlow < 0.999
    if fadeHeart then
      vg.push()
      vg.mulAlpha(min(1, heartGlow))
    end
    vg.setFillGradient(setRad(isEnraged and G_RUBY_GLOW_ENR or G_RUBY_GLOW_NORMAL, 0, heartY, 2, 0, heartY, gemR * 2.5))
    vg.fillCircle(0, heartY, gemR * 2.5, 18)
    vg.setFillGradient(nil)
    if fadeHeart then
      vg.pop()
    end
  end

  -- Rotating gyroscopic ring(s) + 4 cardinal diamond rivets (second counter-rotating overload arc ring in P2)
  vg.push()
  vg.translate(0, heartY)
  if isEnraged and not dim then
    vg.push()
    vg.rotate(-fc * 0.065)
    local orr = gemR + 5.8
    vg.setStrokeColor(1, 42 / 255, 85 / 255, 0.82)
    vg.setLineWidth(1.15)
    vg.setLineCap("round")
    vg.beginPath()
    vg.arc(0, 0, orr, 0.25, 2.35, false, 14)
    vg.stroke()
    vg.beginPath()
    vg.arc(0, 0, orr, PI + 0.25, PI + 2.35, false, 14)
    vg.stroke()
    vg.setLineCap("butt")
    vg.pop()
  end
  vg.rotate(fc * (isEnraged and 0.075 or 0.04))
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.1)
  vg.strokeCircle(0, 0, gemR + 3.2, 22)
  vg.setFillColor(goldBright)
  local rr = gemR + 3.2
  local dr = 1.45
  for q = 0, 3 do
    local qAng = q * PI * 0.5
    local rx, ry = cos(qAng) * rr, sin(qAng) * rr
    vg.beginPath()
    vg.moveTo(rx, ry - dr)
    vg.lineTo(rx + dr, ry)
    vg.lineTo(rx, ry + dr)
    vg.lineTo(rx - dr, ry)
    vg.closePath()
    vg.fill()
  end
  vg.pop()

  -- Bezel & faceted ruby gem
  vg.setFillColor(darkGold)
  vg.fillCircle(0, heartY, gemR + 1.6, 16)
  if heartGlow > 0.05 then
    vg.setFillGradient(setRad(isEnraged and G_HEART_RUBY_ENR or G_HEART_RUBY_NORMAL, -gemR * 0.25, heartY - gemR * 0.25, 0.5, 0, heartY, gemR))
    vg.fillCircle(0, heartY, gemR, 16)
    vg.setFillGradient(nil)
    vg.setStrokeColor(1, 240 / 255, 244 / 255, min(1, heartGlow * 0.85))
    vg.setLineWidth(1.0)
    vg.strokeCircle(0, heartY, gemR, 16)
    -- Upper faceted crown glint
    vg.setFillColor(1, 214 / 255, 222 / 255, min(1, heartGlow * 0.65))
    vg.beginPath()
    vg.moveTo(0, heartY - gemR * 0.72)
    vg.lineTo(gemR * 0.52, heartY - gemR * 0.14)
    vg.lineTo(0, heartY + gemR * 0.18)
    vg.lineTo(-gemR * 0.52, heartY - gemR * 0.14)
    vg.closePath()
    vg.fill()
    vg.setFillColor(1, 1, 1, min(1, heartGlow * 0.95))
    vg.beginPath()
    vg.moveTo(-gemR * 0.18, heartY - gemR * 0.54)
    vg.lineTo(gemR * 0.08, heartY - gemR * 0.28)
    vg.lineTo(-gemR * 0.18, heartY - gemR * 0.02)
    vg.lineTo(-gemR * 0.44, heartY - gemR * 0.28)
    vg.closePath()
    vg.fill()
  else
    vg.setFillColor("#4a0815")
    vg.fillCircle(0, heartY, gemR, 16)
    vg.setStrokeColor("rgba(255, 255, 255, 0.55)")
    vg.setLineWidth(1.0)
    vg.strokeCircle(0, heartY, gemR, 16)
    vg.setFillColor("rgba(255, 214, 222, 0.45)")
    vg.beginPath()
    vg.moveTo(0, heartY - gemR * 0.65)
    vg.lineTo(gemR * 0.44, heartY - gemR * 0.15)
    vg.lineTo(0, heartY + gemR * 0.15)
    vg.lineTo(-gemR * 0.44, heartY - gemR * 0.15)
    vg.closePath()
    vg.fill()
  end

  -- 6. Noble belt & chamfered gothic buckle with tiny central ruby
  vg.setFillColor("#0b0205")
  vg.fillRect(-16, 15 + bob, 32, 5.5)
  local bkY = 17.75 + bob
  vg.setFillColor(goldTrim)
  vg.beginPath()
  vg.moveTo(-5.5, bkY - 3.6)
  vg.lineTo(5.5, bkY - 3.6)
  vg.lineTo(7.4, bkY)
  vg.lineTo(5.5, bkY + 3.6)
  vg.lineTo(-5.5, bkY + 3.6)
  vg.lineTo(-7.4, bkY)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#0a0104")
  vg.setLineWidth(0.95)
  vg.stroke()

  vg.setFillColor("#140308")
  vg.beginPath()
  vg.moveTo(-3.6, bkY - 2.0)
  vg.lineTo(3.6, bkY - 2.0)
  vg.lineTo(4.8, bkY)
  vg.lineTo(3.6, bkY + 2.0)
  vg.lineTo(-3.6, bkY + 2.0)
  vg.lineTo(-4.8, bkY)
  vg.closePath()
  vg.fill()

  vg.setFillColor(dim and "#4a0815" or (isEnraged and "#ff0037" or "#ff1744"))
  vg.fillCircle(0, bkY, 1.5, 8)
end

-- Zero-GC swept ringed goat horns framing the imperial crown (strictly convex quads + tip triangle)
local function drawGoatHorns(headY, _fc, isVuln, isEnraged, silhouetteDim)
  local dim = isVuln or silhouetteDim
  local hornDark = dim and "#151218" or (isEnraged and "#24060d" or "#1c1824")
  local hornMid = dim and "#2b2532" or (isEnraged and "#4a0f1c" or "#363042")
  local hornRidge = dim and "#4a4354" or (isEnraged and "#d98a2b" or "#9e96aa")
  local hornTipRim = dim and "#635b6e" or (isEnraged and "#ffc05c" or "#d4c8b8")
  local hs = (isEnraged and not dim) and 1.12 or 1.0

  local pivotX = 8.5
  local pivotY = headY - 12.5

  local u0x = pivotX + (7.5 - pivotX) * hs
  local u0y = pivotY + (-15.0 - (-12.5)) * hs
  local l0x = pivotX + (12.5 - pivotX) * hs
  local l0y = pivotY + (-10.0 - (-12.5)) * hs

  local u1x = pivotX + (14.5 - pivotX) * hs
  local u1y = pivotY + (-23.0 - (-12.5)) * hs
  local l1x = pivotX + (18.5 - pivotX) * hs
  local l1y = pivotY + (-17.5 - (-12.5)) * hs

  local u2x = pivotX + (24.0 - pivotX) * hs
  local u2y = pivotY + (-27.2 - (-12.5)) * hs
  local l2x = pivotX + (26.0 - pivotX) * hs
  local l2y = pivotY + (-22.0 - (-12.5)) * hs

  local u3x = pivotX + (31.5 - pivotX) * hs
  local u3y = pivotY + (-26.2 - (-12.5)) * hs
  local l3x = pivotX + (31.0 - pivotX) * hs
  local l3y = pivotY + (-22.4 - (-12.5)) * hs

  local t4x = pivotX + (36.5 - pivotX) * hs
  local t4y = pivotY + (-19.8 - (-12.5)) * hs

  local m0x, m0y = (u0x + l0x) * 0.5, (u0y + l0y) * 0.5
  local m1x, m1y = (u1x + l1x) * 0.5, (u1y + l1y) * 0.5
  local m2x, m2y = (u2x + l2x) * 0.5, (u2y + l2y) * 0.5
  local m3x, m3y = (u3x + l3x) * 0.5, (u3y + l3y) * 0.5

  for side = -1, 1, 2 do
    vg.push()
    vg.scale(side, 1)

    -- Full dark horn silhouette (3 strictly convex quads + tip triangle)
    vg.setFillColor(hornDark)
    vg.beginPath()
    vg.moveTo(u0x, u0y); vg.lineTo(u1x, u1y); vg.lineTo(l1x, l1y); vg.lineTo(l0x, l0y); vg.closePath()
    vg.moveTo(u1x, u1y); vg.lineTo(u2x, u2y); vg.lineTo(l2x, l2y); vg.lineTo(l1x, l1y); vg.closePath()
    vg.moveTo(u2x, u2y); vg.lineTo(u3x, u3y); vg.lineTo(l3x, l3y); vg.lineTo(l2x, l2y); vg.closePath()
    vg.moveTo(u3x, u3y); vg.lineTo(t4x, t4y); vg.lineTo(l3x, l3y); vg.closePath()
    vg.fill()

    -- Upper lit horn facet (3 convex quads + upper tip triangle)
    vg.setFillColor(hornMid)
    vg.beginPath()
    vg.moveTo(u0x, u0y); vg.lineTo(u1x, u1y); vg.lineTo(m1x, m1y); vg.lineTo(m0x, m0y); vg.closePath()
    vg.moveTo(u1x, u1y); vg.lineTo(u2x, u2y); vg.lineTo(m2x, m2y); vg.lineTo(m1x, m1y); vg.closePath()
    vg.moveTo(u2x, u2y); vg.lineTo(u3x, u3y); vg.lineTo(m3x, m3y); vg.lineTo(m2x, m2y); vg.closePath()
    vg.moveTo(u3x, u3y); vg.lineTo(t4x, t4y); vg.lineTo(m3x, m3y); vg.closePath()
    vg.fill()

    -- Five transverse growth ridges (unmistakable caprine ringed horn silhouette)
    vg.setStrokeColor(hornRidge)
    vg.setLineWidth(1.25)
    vg.beginPath()
    vg.moveTo(u0x + (u1x - u0x) * 0.45, u0y + (u1y - u0y) * 0.45)
    vg.lineTo(l0x + (l1x - l0x) * 0.45, l0y + (l1y - l0y) * 0.45)
    vg.moveTo(u1x, u1y); vg.lineTo(l1x, l1y)
    vg.moveTo(u1x + (u2x - u1x) * 0.52, u1y + (u2y - u1y) * 0.52)
    vg.lineTo(l1x + (l2x - l1x) * 0.52, l1y + (l2y - l1y) * 0.52)
    vg.moveTo(u2x, u2y); vg.lineTo(l2x, l2y)
    vg.moveTo(u2x + (u3x - u2x) * 0.55, u2y + (u3y - u2y) * 0.55)
    vg.lineTo(l2x + (l3x - l2x) * 0.55, l2y + (l3y - l2y) * 0.55)
    vg.stroke()

    -- Phase 2 awakened crimson arterial seam along central ridge
    if isEnraged and not dim then
      vg.setStrokeColor("#ff2a55")
      vg.setLineWidth(1.05)
      vg.beginPath()
      vg.moveTo(m0x, m0y); vg.lineTo(m1x, m1y); vg.lineTo(m2x, m2y); vg.lineTo(m3x, m3y); vg.lineTo(t4x, t4y)
      vg.stroke()
    end

    -- Outer dark ink perimeter + upper crest specular glint
    vg.setStrokeColor("#0b0308")
    vg.setLineWidth(1.2)
    vg.beginPath()
    vg.moveTo(u0x, u0y); vg.lineTo(u1x, u1y); vg.lineTo(u2x, u2y); vg.lineTo(u3x, u3y)
    vg.lineTo(t4x, t4y)
    vg.lineTo(l3x, l3y); vg.lineTo(l2x, l2y); vg.lineTo(l1x, l1y); vg.lineTo(l0x, l0y)
    vg.stroke()

    vg.setStrokeColor(hornTipRim)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(u0x, u0y); vg.lineTo(u1x, u1y); vg.lineTo(u2x, u2y); vg.lineTo(u3x, u3y); vg.lineTo(t4x, t4y)
    vg.stroke()

    vg.pop()
  end
end

-- Zero-GC symmetric swept caprine ears with gothic wine-plum inner pinna & gold cuff
local function drawCaprineEars(headY, fc, isVuln, isEnraged, silhouetteDim)
  local dim = isVuln or silhouetteDim
  local furLit = isVuln and "#8b98a8" or (silhouetteDim and "#5c6475" or "#f2f4f8")
  local furShade = isVuln and "#535d6c" or (silhouetteDim and "#363c4a" or "#adb6c6")
  local earInner = isVuln and "#3d222c" or (silhouetteDim and "#28151d" or (isEnraged and "#7a142c" or "#5a1b2b"))
  local earInnerRim = isVuln and "#56323e" or (silhouetteDim and "#3a202a" or (isEnraged and "#b82442" or "#8c3348"))
  local furOutline = dim and "#12131a" or "#1e202b"
  local goldTrim = dim and "#5a4608" or (isEnraged and "#d98a2b" or "#d4a928")

  local earSway = sin(fc * 0.09) * 1.4
  local earDroop = isVuln and 5.5 or (isEnraged and -2.2 or 0)

  local e0tx, e0ty = 9.5, headY - 9.0
  local e0bx, e0by = 9.5, headY - 3.5
  local e1tx, e1ty = 19.5, headY - 9.2 + earDroop * 0.25
  local e1bx, e1by = 17.5, headY - 1.8 + earDroop * 0.35
  local e2tx, e2ty = 28.5, headY - 4.2 + earDroop * 0.65 + earSway * 0.4
  local e2bx, e2by = 24.5, headY + 1.8 + earDroop * 0.70 + earSway * 0.4
  local e3x, e3y   = 34.5, headY + 5.2 + earDroop + earSway

  local sh0x, sh0y = e0tx * 0.35 + e0bx * 0.65, e0ty * 0.35 + e0by * 0.65
  local sh1x, sh1y = e1tx * 0.35 + e1bx * 0.65, e1ty * 0.35 + e1by * 0.65
  local sh2x, sh2y = e2tx * 0.35 + e2bx * 0.65, e2ty * 0.35 + e2by * 0.65

  -- Inner ear cavity quad
  local in0x, in0y = 12.8, headY - 5.4
  local in1x, in1y = 20.2, headY - 5.0 + earDroop * 0.30
  local in2x, in2y = 26.5, headY + 0.5 + earDroop * 0.65 + earSway * 0.35
  local in3x, in3y = 17.8, headY - 1.6 + earDroop * 0.35

  -- Gold cuff crossing outer ear third
  local cTopX = e1tx + (e2tx - e1tx) * 0.44
  local cTopY = e1ty + (e2ty - e1ty) * 0.44
  local cBotX = e1bx + (e2bx - e1bx) * 0.44
  local cBotY = e1by + (e2by - e1by) * 0.44

  for side = -1, 1, 2 do
    vg.push()
    vg.scale(side, 1)

    -- Full pale goat ear silhouette (2 convex quads + pointed tip triangle)
    vg.setFillColor(furLit)
    vg.beginPath()
    vg.moveTo(e0tx, e0ty); vg.lineTo(e1tx, e1ty); vg.lineTo(e1bx, e1by); vg.lineTo(e0bx, e0by); vg.closePath()
    vg.moveTo(e1tx, e1ty); vg.lineTo(e2tx, e2ty); vg.lineTo(e2bx, e2by); vg.lineTo(e1bx, e1by); vg.closePath()
    vg.moveTo(e2tx, e2ty); vg.lineTo(e3x, e3y); vg.lineTo(e2bx, e2by); vg.closePath()
    vg.fill()

    -- Underside shadow band (strictly convex quads + lower tip triangle)
    vg.setFillColor(furShade)
    vg.beginPath()
    vg.moveTo(sh0x, sh0y); vg.lineTo(sh1x, sh1y); vg.lineTo(e1bx, e1by); vg.lineTo(e0bx, e0by); vg.closePath()
    vg.moveTo(sh1x, sh1y); vg.lineTo(sh2x, sh2y); vg.lineTo(e2bx, e2by); vg.lineTo(e1bx, e1by); vg.closePath()
    vg.moveTo(sh2x, sh2y); vg.lineTo(e3x, e3y); vg.lineTo(e2bx, e2by); vg.closePath()
    vg.fill()

    -- Gothic wine-plum inner pinna cavity + upper ridge highlight
    vg.setFillColor(earInner)
    vg.beginPath()
    vg.moveTo(in0x, in0y); vg.lineTo(in1x, in1y); vg.lineTo(in2x, in2y); vg.lineTo(in3x, in3y); vg.closePath()
    vg.fill()
    vg.setStrokeColor(earInnerRim)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(in0x, in0y); vg.lineTo(in1x, in1y); vg.lineTo(in2x, in2y)
    vg.stroke()

    -- Crisp dark perimeter outline separating white ear from armor & wings
    vg.setStrokeColor(furOutline)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(e0tx, e0ty); vg.lineTo(e1tx, e1ty); vg.lineTo(e2tx, e2ty)
    vg.lineTo(e3x, e3y)
    vg.lineTo(e2bx, e2by); vg.lineTo(e1bx, e1by); vg.lineTo(e0bx, e0by)
    vg.stroke()

    -- Aristocratic gold ear cuff
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(1.25)
    vg.beginPath()
    vg.moveTo(cTopX, cTopY - 0.6)
    vg.lineTo(cBotX, cBotY + 0.6)
    vg.stroke()

    vg.pop()
  end
end

local function drawHeadAndFace(bob, fc, isVuln, isEnraged, opts)
  local headY = (isVuln and -31 or -36) + bob
  local silhouetteDim = (opts and opts.dim) and not isVuln
  local headTilt = (opts and opts.headTilt) or 0
  local eyeLit = (opts and opts.eyeLit ~= nil) and opts.eyeLit or (isVuln and 0 or 1)
  local eyeFlare = (opts and opts.eyeFlare) or 0
  local extraFang = (opts and opts.fangDrop) or 0

  local dim = isVuln or silhouetteDim
  local furLit = isVuln and "#8b98a8" or (silhouetteDim and "#5c6475" or "#f2f4f8")
  local furShade = isVuln and "#535d6c" or (silhouetteDim and "#363c4a" or "#adb6c6")
  local furOutline = dim and "#12131a" or "#1e202b"
  local beardLit = isVuln and "#707b8c" or (silhouetteDim and "#4d5566" or "#dfe5ee")
  local beardShade = isVuln and "#485161" or (silhouetteDim and "#313745" or "#9aa5b8")
  local noseCol = dim and "#151218" or "#261c28"
  local mawCol = dim and "#1a060b" or "#2b050f"
  local fangDrop = (isEnraged and 2.0 or 0) + extraFang

  if headTilt ~= 0 then
    vg.push()
    vg.translate(0, headY + 14)
    vg.rotate(headTilt)
    vg.translate(0, -(headY + 14))
  end

  -- 1. Swept ringed goat horns framing the imperial crown
  drawGoatHorns(headY, fc, isVuln, isEnraged, silhouetteDim)

  -- 2. Symmetric swept caprine ears with wine-plum inner pinna & gold cuff
  drawCaprineEars(headY, fc, isVuln, isEnraged, silhouetteDim)

  -- 3. Pointed imperial goat beard (terminates at y = -18.2, clear of cameo brooch)
  vg.setFillColor(beardLit)
  vg.beginPath()
  vg.moveTo(-4.8, headY + 11.6)
  vg.lineTo(0, headY + 12.6)
  vg.lineTo(0, headY + 17.8)
  vg.closePath()
  vg.fill()

  vg.setFillColor(beardShade)
  vg.beginPath()
  vg.moveTo(0, headY + 12.6)
  vg.lineTo(4.8, headY + 11.6)
  vg.lineTo(0, headY + 17.8)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(furOutline)
  vg.setLineWidth(1.15)
  vg.beginPath()
  vg.moveTo(-4.8, headY + 11.6)
  vg.lineTo(0, headY + 17.8)
  vg.lineTo(4.8, headY + 11.6)
  vg.stroke()

  -- 4. Faceted 2.5D caprine skull & muzzle (strictly convex decagon)
  vg.setFillColor(furLit)
  vg.beginPath()
  vg.moveTo(0, headY - 14.5)
  vg.lineTo(11.5, headY - 11.0)
  vg.lineTo(14.2, headY - 3.2)
  vg.lineTo(10.2, headY + 5.2)
  vg.lineTo(6.0, headY + 11.2)
  vg.lineTo(0, headY + 13.5)
  vg.lineTo(-6.0, headY + 11.2)
  vg.lineTo(-10.2, headY + 5.2)
  vg.lineTo(-14.2, headY - 3.2)
  vg.lineTo(-11.5, headY - 11.0)
  vg.closePath()
  vg.fill()

  -- Lateral cheek & muzzle shadow planes (strictly convex quads)
  vg.setFillColor(furShade)
  vg.beginPath()
  vg.moveTo(-14.2, headY - 3.2)
  vg.lineTo(-5.0, headY + 2.5)
  vg.lineTo(-6.0, headY + 11.2)
  vg.lineTo(-10.2, headY + 5.2)
  vg.closePath()
  vg.moveTo(14.2, headY - 3.2)
  vg.lineTo(10.2, headY + 5.2)
  vg.lineTo(6.0, headY + 11.2)
  vg.lineTo(5.0, headY + 2.5)
  vg.closePath()
  vg.fill()

  -- Central illuminated nasal ridge (strictly convex hexagon) + bridge lines
  vg.setFillColor(isVuln and "#9ca8b8" or (silhouetteDim and "#6b7485" or "#fafbfe"))
  vg.beginPath()
  vg.moveTo(0, headY - 5.5)
  vg.lineTo(3.0, headY + 0.5)
  vg.lineTo(2.2, headY + 6.0)
  vg.lineTo(0, headY + 7.2)
  vg.lineTo(-2.2, headY + 6.0)
  vg.lineTo(-3.0, headY + 0.5)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor("rgba(47, 53, 66, 0.30)")
  vg.setLineWidth(0.95)
  vg.beginPath()
  vg.moveTo(-3.0, headY + 0.5); vg.lineTo(-2.2, headY + 6.0)
  vg.moveTo(3.0, headY + 0.5);  vg.lineTo(2.2, headY + 6.0)
  vg.stroke()

  -- Cast shadow under crown diadem (strictly inside skull perimeter)
  vg.setFillColor("rgba(30, 32, 43, 0.28)")
  vg.beginPath()
  vg.moveTo(-10.5, headY - 11.2)
  vg.lineTo(0, headY - 14.0)
  vg.lineTo(10.5, headY - 11.2)
  vg.lineTo(7.5, headY - 9.4)
  vg.lineTo(-7.5, headY - 9.4)
  vg.closePath()
  vg.fill()

  -- Frontal caprine crown tuft (strictly inside forehead)
  vg.setFillColor(isVuln and "#6e7989" or (silhouetteDim and "#495162" or "#d5dce8"))
  vg.beginPath()
  vg.moveTo(0, headY - 13.5)
  vg.lineTo(6.0, headY - 9.2)
  vg.lineTo(0, headY - 4.8)
  vg.lineTo(-6.0, headY - 9.2)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("rgba(30, 32, 43, 0.35)")
  vg.setLineWidth(0.85)
  vg.stroke()

  -- Chin under-shadow inside skull perimeter
  vg.setFillColor("rgba(30, 32, 43, 0.24)")
  vg.beginPath()
  vg.moveTo(-6.0, headY + 11.2)
  vg.lineTo(6.0, headY + 11.2)
  vg.lineTo(0, headY + 13.5)
  vg.closePath()
  vg.fill()

  -- Crisp skull perimeter outline
  vg.setStrokeColor(furOutline)
  vg.setLineWidth(1.45)
  vg.beginPath()
  vg.moveTo(0, headY - 14.5)
  vg.lineTo(11.5, headY - 11.0)
  vg.lineTo(14.2, headY - 3.2)
  vg.lineTo(10.2, headY + 5.2)
  vg.lineTo(6.0, headY + 11.2)
  vg.lineTo(0, headY + 13.5)
  vg.lineTo(-6.0, headY + 11.2)
  vg.lineTo(-10.2, headY + 5.2)
  vg.lineTo(-14.2, headY - 3.2)
  vg.lineTo(-11.5, headY - 11.0)
  vg.closePath()
  vg.stroke()

  -- 5. Angular caprine V nostrils, shaded maw & crisp vampire fangs
  vg.setStrokeColor(noseCol)
  vg.setLineWidth(1.25)
  vg.beginPath()
  vg.moveTo(-3.2, headY + 5.6); vg.lineTo(-1.0, headY + 7.0)
  vg.moveTo(3.2, headY + 5.6);  vg.lineTo(1.0, headY + 7.0)
  vg.moveTo(0, headY + 7.0);    vg.lineTo(0, headY + 8.8)
  vg.stroke()

  local mouthOpen = 1.05 + fangDrop * 0.62
  vg.setFillColor(mawCol)
  vg.fillEllipse(0, headY + 9.2 + mouthOpen * 0.30, 4.4, mouthOpen, 0, 12)
  vg.setStrokeColor(noseCol)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(-4.8, headY + 9.5)
  vg.lineTo(0, headY + 8.7)
  vg.lineTo(4.8, headY + 9.5)
  vg.stroke()

  -- Vampire fangs backed by dark maw with thin crisp ink border
  vg.setFillColor("#ffffff")
  vg.beginPath()
  vg.moveTo(-3.7, headY + 8.9)
  vg.lineTo(-2.4, headY + 12.6 + fangDrop)
  vg.lineTo(-1.3, headY + 9.0)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(furOutline)
  vg.setLineWidth(0.65)
  vg.stroke()

  vg.setFillColor("#ffffff")
  vg.beginPath()
  vg.moveTo(1.3, headY + 9.0)
  vg.lineTo(2.4, headY + 12.6 + fangDrop)
  vg.lineTo(3.7, headY + 8.9)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(furOutline)
  vg.setLineWidth(0.65)
  vg.stroke()

  -- 6. Imperial gothic crown (seated cleanly between horn bases)
  drawImperialCrown(headY, bob, fc, isVuln, isEnraged, opts)

  -- 7. Glowing demonic goat eyes (horizontal caprine pupils & temple-swept ether trails)
  vg.setStrokeColor("#1b1622")
  vg.setLineWidth(1.6)
  vg.beginPath()
  vg.moveTo(-10.5, headY - 4.0); vg.lineTo(-2.0, headY - 1.2)
  vg.moveTo(10.5, headY - 4.0);  vg.lineTo(2.0, headY - 1.2)
  vg.stroke()

  if eyeLit <= 0.02 then
    vg.setFillColor(isVuln and "#590a18" or "#2a040c")
    vg.fillEllipse(-6, headY - 1, 3.8, 2.0, 0.24, 12)
    vg.fillEllipse(6, headY - 1, 3.8, 2.0, -0.24, 12)
  else
    local eA = min(1, eyeLit)
    local flareLen = (isEnraged and 24 or 12) + eyeFlare * 18
    local flarePulse = sin(fc * 0.3) * 2.5
    if isEnraged then
      vg.setStrokeColor(1, 0, 85 / 255, 0.78 * eA)
      vg.setLineWidth(2.4)
    else
      vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.58 * eA)
      vg.setLineWidth(1.75)
    end
    -- Trails sweep upward along temples from outer eye corners (never bisect white ears)
    vg.beginPath()
    vg.moveTo(-9.4, headY - 1.8)
    vg.quadraticCurveTo(-15.0 - flarePulse, headY - 7.5, -9.4 - flareLen * 0.72 - flarePulse, headY - 9.2 - flarePulse * 0.4)
    vg.moveTo(9.4, headY - 1.8)
    vg.quadraticCurveTo(15.0 + flarePulse, headY - 7.5, 9.4 + flareLen * 0.72 + flarePulse, headY - 9.2 - flarePulse * 0.4)
    vg.stroke()

    if isEnraged then
      vg.setFillColor(1, 0, 85 / 255, eA)
    else
      vg.setFillColor(1, 23 / 255, 68 / 255, eA)
    end
    vg.fillEllipse(-6, headY - 1, 4.0, 2.2, 0.24, 12)
    vg.fillEllipse(6, headY - 1, 4.0, 2.2, -0.24, 12)

    -- Horizontal rectangular caprine pupils + specular glint
    for side = -1, 1, 2 do
      vg.push()
      vg.translate(side * 6, headY - 1)
      vg.rotate(-side * 0.24)
      vg.setFillColor(10 / 255, 1 / 255, 4 / 255, eA)
      vg.fillRect(-2.1, -0.62, 4.2, 1.24)
      vg.setFillColor(1, 1, 1, eA)
      vg.fillRect(side * 0.4 - 0.5, -1.45, 1.15, 0.95)
      vg.pop()
    end
  end

  if headTilt ~= 0 then
    vg.pop()
  end
end

-- Zero-GC emerging aristocratic hand with velvet sleeve, gothic cuff, pale palm, thumb & 4 curved tapered claws
local function drawEmergingAristocraticArm(side, rev, reach, liftY, dim, isEnraged, isCasting, clawGlow, fc, bob)
  if rev <= 0.01 then return end
  local sleeveCol = dim and "#120307" or (isEnraged and "#3a0613" or "#1f040c")
  local cuffCol = dim and "#140409" or (isEnraged and "#28050f" or "#16050b")
  local goldTrim = dim and "#5a4608" or (isEnraged and "#d98a2b" or "#d4a928")
  local palmCol = dim and "#6d7684" or "#dce2ea"
  local palmShade = "rgba(35, 25, 42, 0.35)"
  local palmLine = "#2a1d28"
  local fingerBaseCol = dim and "#7b8492" or "#e6ebf2"
  local clawTipCol = dim and "#7f1d1d" or (isEnraged and "#ff3b60" or "#ff244e")

  local slitX = 24
  local slitY = -4 + bob + liftY * 0.25
  local ext = (12 + reach * 0.65) * rev
  local wristX = slitX + ext
  local wristY = 3 + bob + liftY * 0.78
  local dx, dy = wristX - slitX, wristY - slitY
  local len = sqrt(dx * dx + dy * dy)
  local ux, uy = 1, 0
  if len > 0.001 then
    ux, uy = dx / len, dy / len
  end
  local nx, ny = -uy, ux
  local handAng = atan2(uy, ux)

  vg.push()
  vg.scale(side, 1)
  if rev < 0.999 then
    vg.mulAlpha(min(1, rev * 1.35))
  end

  -- 1. Dark slit shadow tucked against cape edge
  vg.setStrokeColor(0, 0, 0, 0.52)
  vg.setLineWidth(2.6)
  vg.beginPath()
  vg.moveTo(slitX - 1, slitY - 6.5)
  vg.lineTo(slitX - 1, slitY + 6.5)
  vg.stroke()

  -- 2. Velvet aristocratic forearm sleeve tapering 10 -> 6.2 px
  vg.setFillColor(sleeveCol)
  vg.beginPath()
  vg.moveTo(slitX + nx * 5.0, slitY + ny * 5.0)
  vg.lineTo(wristX + nx * 3.1, wristY + ny * 3.1)
  vg.lineTo(wristX - nx * 3.1, wristY - ny * 3.1)
  vg.lineTo(slitX - nx * 5.0, slitY - ny * 5.0)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#0a0104")
  vg.setLineWidth(0.95)
  vg.stroke()

  -- Transform into hand frame oriented along forearm (+X outward toward fingertips)
  vg.push()
  vg.translate(wristX, wristY)
  vg.rotate(handAng)

  -- 3. Ornate gothic cuff / vambrace with rear elbow point
  vg.setFillColor(cuffCol)
  vg.beginPath()
  vg.moveTo(-8.5, 0)
  vg.lineTo(-2.5, -4.6)
  vg.lineTo(3.2, -4.0)
  vg.lineTo(3.2, 4.0)
  vg.lineTo(-2.5, 4.6)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.25)
  vg.stroke()

  -- 4. Pale aristocratic palm (convex pentagon for unmistakable silhouette contrast)
  vg.setFillColor(palmCol)
  vg.beginPath()
  vg.moveTo(2.8, -3.5)
  vg.lineTo(9.2, -4.3)
  vg.lineTo(11.6, 0.0)
  vg.lineTo(8.8, 4.5)
  vg.lineTo(2.8, 3.6)
  vg.closePath()
  vg.fill()
  vg.setFillColor(palmShade)
  vg.beginPath()
  vg.moveTo(2.8, 1.0)
  vg.lineTo(11.6, 0.0)
  vg.lineTo(8.8, 4.5)
  vg.lineTo(2.8, 3.6)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(palmLine)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(2.8, -3.5)
  vg.lineTo(9.2, -4.3)
  vg.lineTo(11.6, 0.0)
  vg.lineTo(8.8, 4.5)
  vg.lineTo(2.8, 3.6)
  vg.closePath()
  vg.stroke()

  -- 5. Distinct opposing thumb (immediately reads as a hand, never thorns/fork)
  vg.setFillColor(fingerBaseCol)
  vg.beginPath()
  vg.moveTo(4.2, 3.0)
  vg.lineTo(8.2, 6.2)
  vg.lineTo(5.6, 7.6)
  vg.lineTo(2.8, 4.2)
  vg.closePath()
  vg.fill()
  vg.setFillColor(clawTipCol)
  vg.beginPath()
  vg.moveTo(8.2, 6.2)
  vg.lineTo(11.2, 8.6)
  vg.lineTo(6.6, 7.4)
  vg.closePath()
  vg.fill()

  -- 6. Four fanned curved vampiric fingers with tapered crimson claws
  for fi = 1, 4 do
    local baseY, fAng, fLen, cLen
    if fi == 1 then
      baseY, fAng, fLen, cLen = -3.4, -0.42, 6.4, 5.4
    elseif fi == 2 then
      baseY, fAng, fLen, cLen = -1.2, -0.15, 7.6, 6.2
    elseif fi == 3 then
      baseY, fAng, fLen, cLen = 1.2, 0.12, 7.2, 5.8
    else
      baseY, fAng, fLen, cLen = 3.2, 0.38, 5.8, 4.8
    end
    local bx, by = 9.0, baseY
    local ca, sa = cos(fAng), sin(fAng)
    local nxF, nyF = -sa, ca
    local kx, ky = bx + ca * fLen, by + sa * fLen
    -- Slight inward hook at claw tip
    local tAng = fAng + 0.18
    local tx, ty = kx + cos(tAng) * cLen, ky + sin(tAng) * cLen

    -- Pale phalanx segment
    vg.setFillColor(fingerBaseCol)
    vg.beginPath()
    vg.moveTo(bx + nxF * 1.15, by + nyF * 1.15)
    vg.lineTo(kx + nxF * 0.80, ky + nyF * 0.80)
    vg.lineTo(kx - nxF * 0.80, ky - nyF * 0.80)
    vg.lineTo(bx - nxF * 1.15, by - nyF * 1.15)
    vg.closePath()
    vg.fill()

    -- Tapered crimson claw tip
    vg.setFillColor(clawTipCol)
    vg.beginPath()
    vg.moveTo(kx + nxF * 0.82, ky + nyF * 0.82)
    vg.lineTo(tx, ty)
    vg.lineTo(kx - nxF * 0.82, ky - nyF * 0.82)
    vg.closePath()
    vg.fill()
  end

  -- 7. Casting runic wrist arcs anchored on the hand
  if isCasting then
    local ringR = 6.5 + sin(fc * 0.35) * 1.5
    local spin = fc * 0.09
    vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.86)
    vg.setLineWidth(1.3)
    vg.beginPath()
    vg.arc(3.0, 0, ringR, spin, spin + 1.85, false, 10)
    vg.stroke()
    vg.beginPath()
    vg.arc(3.0, 0, ringR, spin + PI, spin + PI + 1.85, false, 10)
    vg.stroke()
  end

  -- 8. Charging blood orb centered cleanly in the palm
  if clawGlow > 0.02 then
    local cgA = min(1, clawGlow)
    local orbScale = (cgA < 0.999 or clawGlow > 1.001) and (0.45 + 0.55 * min(1.3, clawGlow)) or 1.0
    local orbPulse = (sin(fc * 0.3) + 1) * 1.8
    if isEnraged then
      vg.setFillColor(1, 71 / 255, 87 / 255, 0.80 * cgA)
    else
      vg.setFillColor(231 / 255, 76 / 255, 60 / 255, 0.72 * cgA)
    end
    vg.fillCircle(8.0, 0, (4.8 + orbPulse) * orbScale, 14)
    vg.setFillColor(1, 1, 1, cgA * 0.95)
    vg.fillCircle(8.0, 0, 2.2 * orbScale, 10)
  end

  vg.pop()
  vg.pop()
end

-- Zero-GC shared grip anchor so emerging right arm and Blood Scythe always stay locked together
local function computeScytheGrip(bob, rev, reach, liftY, rReachOff, rLiftOff, cleaveProg)
  local r = clamp01(rev or 1.0)
  local cp = clamp01(cleaveProg or 0.5)
  local slitX = 24
  local slitY = -3 + bob + (liftY or 0) * 0.22
  local swingArc = sin(cp * PI)
  local gripX = slitX + (19 + (reach or 0) * 0.28 + (rReachOff or 0) * 0.45 + swingArc * 4.0) * r
  local gripY = 2 + bob + (liftY or 0) * 0.45 + (rLiftOff or 0) * 0.65 - swingArc * 5.0
  return slitX, slitY, gripX, gripY
end

-- Back layer of right arm gripping the scythe shaft (sleeve + gothic cuff + pale palm behind shaft)
local function drawEmergingScytheArm(rev, slitX, slitY, gripX, gripY, dim, isEnraged)
  if rev <= 0.01 then return end
  local sleeveCol = dim and "#120307" or (isEnraged and "#3a0613" or "#1f040c")
  local cuffCol = dim and "#140409" or (isEnraged and "#28050f" or "#16050b")
  local goldTrim = dim and "#5a4608" or (isEnraged and "#d98a2b" or "#d4a928")
  local palmCol = dim and "#6d7684" or "#dce2ea"
  local palmLine = "#2a1d28"

  local dx, dy = gripX - slitX, gripY - slitY
  local len = sqrt(dx * dx + dy * dy)
  local ux, uy = 1, 0
  if len > 0.001 then
    ux, uy = dx / len, dy / len
  end
  local nx, ny = -uy, ux
  local wristX = gripX - ux * 5.5
  local wristY = gripY - uy * 5.5
  local handAng = atan2(uy, ux)

  vg.push()
  if rev < 0.999 then
    vg.mulAlpha(min(1, rev * 1.35))
  end

  -- 1. Dark slit shadow tucked against cape edge
  vg.setStrokeColor(0, 0, 0, 0.52)
  vg.setLineWidth(2.6)
  vg.beginPath()
  vg.moveTo(slitX - 1, slitY - 6.5)
  vg.lineTo(slitX - 1, slitY + 6.5)
  vg.stroke()

  -- 2. Velvet aristocratic forearm sleeve tapering 10 -> 6.2 px
  vg.setFillColor(sleeveCol)
  vg.beginPath()
  vg.moveTo(slitX + nx * 5.0, slitY + ny * 5.0)
  vg.lineTo(wristX + nx * 3.1, wristY + ny * 3.1)
  vg.lineTo(wristX - nx * 3.1, wristY - ny * 3.1)
  vg.lineTo(slitX - nx * 5.0, slitY - ny * 5.0)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#0a0104")
  vg.setLineWidth(0.95)
  vg.stroke()

  -- 3. Ornate gothic cuff / vambrace at wrist
  vg.push()
  vg.translate(wristX, wristY)
  vg.rotate(handAng)
  vg.setFillColor(cuffCol)
  vg.beginPath()
  vg.moveTo(-8.2, 0)
  vg.lineTo(-2.2, -4.6)
  vg.lineTo(3.2, -4.0)
  vg.lineTo(3.2, 4.0)
  vg.lineTo(-2.2, 4.6)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.25)
  vg.stroke()
  vg.pop()

  -- 4. Pale aristocratic palm backing directly behind the scythe shaft
  vg.push()
  vg.translate(gripX, gripY)
  vg.rotate(handAng)
  vg.setFillColor(palmCol)
  vg.beginPath()
  vg.moveTo(-3.4, -4.8)
  vg.lineTo(3.8, -4.4)
  vg.lineTo(4.6, 0.0)
  vg.lineTo(3.8, 4.6)
  vg.lineTo(-3.4, 4.8)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(palmLine)
  vg.setLineWidth(0.95)
  vg.stroke()
  vg.pop()

  vg.pop()
end

-- Front layer of right hand wrapped firmly across the vertical scythe shaft (scale 1.0)
local function drawScytheGripFingers(dim, isEnraged, gripAlpha)
  local a = clamp01(gripAlpha or 1.0)
  if a <= 0.02 then return end
  local fingerCol = dim and "#7b8492" or "#e6ebf2"
  local fingerLine = "#2a1d28"
  local clawCol = dim and "#7f1d1d" or (isEnraged and "#ff5c72" or "#ff244e")

  vg.push()
  if a < 0.999 then
    vg.mulAlpha(a)
  end

  -- 4 stacked curled pale phalanges crossing right -> left in front of the shaft (x = 0)
  for fi = 1, 4 do
    local fy = -4.0 + (fi - 1) * 2.65
    local fwL = (fi == 4) and -2.9 or -3.4
    local fwR = (fi == 1 or fi == 4) and 3.4 or 3.8
    vg.setFillColor(fingerCol)
    vg.beginPath()
    vg.moveTo(fwR, fy - 1.15)
    vg.lineTo(fwL, fy - 1.05)
    vg.lineTo(fwL, fy + 1.05)
    vg.lineTo(fwR, fy + 1.15)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor(fingerLine)
    vg.setLineWidth(0.8)
    vg.stroke()

    -- Tiny tapered crimson claw tip hooking around the left edge of the shaft
    vg.setFillColor(clawCol)
    vg.beginPath()
    vg.moveTo(fwL + 0.1, fy - 0.95)
    vg.lineTo(fwL - 2.1, fy + 0.35)
    vg.lineTo(fwL + 0.1, fy + 0.95)
    vg.closePath()
    vg.fill()
  end

  -- Opposing thumb crossing diagonally across upper fingers
  vg.setFillColor(fingerCol)
  vg.beginPath()
  vg.moveTo(3.4, -4.8)
  vg.lineTo(-1.8, -2.5)
  vg.lineTo(-2.6, -1.2)
  vg.lineTo(2.9, -3.1)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(fingerLine)
  vg.setLineWidth(0.8)
  vg.stroke()

  vg.setFillColor(clawCol)
  vg.beginPath()
  vg.moveTo(-1.8, -2.5)
  vg.lineTo(-4.0, -1.1)
  vg.lineTo(-2.6, -1.2)
  vg.closePath()
  vg.fill()

  vg.pop()
end

local function drawClawsAndArms(bob, fc, isVuln, isEnraged, isWindup, isChanneling, e, opts)
  local leftRev, rightRev = 0.0, 0.0
  if opts and (opts.reveal ~= nil or opts.leftReveal ~= nil or opts.rightReveal ~= nil) then
    local baseRev = clamp01(opts.reveal or 0)
    leftRev = (opts.leftReveal ~= nil) and clamp01(opts.leftReveal) or baseRev
    rightRev = (opts.rightReveal ~= nil) and clamp01(opts.rightReveal) or baseRev
  elseif e == nil then
    leftRev, rightRev = 1.0, 1.0
  else
    local active = isWindup or isChanneling or e.isCleaving
    leftRev = (active and e.currentSkill ~= "CLEAVE" and not e.isCleaving) and 1.0 or 0.0
    rightRev = active and 1.0 or 0.0
  end
  if leftRev <= 0.01 and rightRev <= 0.01 then return end

  local dim = isVuln or (opts and opts.dim)
  local spread = (opts and opts.spread ~= nil) and opts.spread or (e and (e.armSpread or 0) or 0)
  local isCasting = isChanneling or (isWindup and e and (e.currentSkill == "SWARM" or e.currentSkill == "PINCER_SHOT" or e.currentSkill == "CRIMSON_CAGE" or e.currentSkill == "BLOOD_BURST" or e.currentSkill == "SPIRAL_BARRAGE"))
  local reach = (opts and opts.reach ~= nil) and opts.reach or (((isWindup or isChanneling) and 15 or 0) + spread * 12)
  local liftY = (opts and opts.liftY ~= nil) and opts.liftY or (isCasting and (-20 - sin(fc * 0.25) * 4) or (spread * -8))
  local rLiftOff = (opts and opts.rightLiftY) or 0
  local rReachOff = (opts and opts.rightReachX) or 0
  local clawGlow = (opts and opts.clawGlow ~= nil) and opts.clawGlow or (isWindup and 1.0 or 0)

  if leftRev > 0.01 then
    drawEmergingAristocraticArm(-1, leftRev, reach * 0.90, liftY, dim, isEnraged, isCasting, clawGlow, fc, bob)
  end
  if rightRev > 0.01 then
    if opts and opts.rightGrip == "SCYTHE" then
      local slitX, slitY, gripX, gripY = computeScytheGrip(bob, rightRev, reach, liftY, rReachOff, rLiftOff, opts.cleaveProg)
      drawEmergingScytheArm(rightRev, slitX, slitY, gripX, gripY, dim, isEnraged)
    else
      drawEmergingAristocraticArm(1, rightRev, reach + rReachOff, liftY + rLiftOff, dim, isEnraged, isCasting, clawGlow, fc, bob)
    end
  end
end

local function drawBloodScythe(e, bob, _fc, opts)
  local alpha = (opts and opts.alpha ~= nil) and opts.alpha or 1.0
  if alpha <= 0.01 then return end
  local cleaveProg = (opts and opts.progress ~= nil) and opts.progress or (e and e.cleaveProgress or 0)
  local rotOff = (opts and opts.rotOffset) or 0
  local scMult = (opts and opts.scaleMult) or 1.0
  local isEnraged = (opts and opts.isEnraged ~= nil) and opts.isEnraged or (e and e.isEnraged or false)
  local dim = (opts and opts.dim ~= nil) and opts.dim or false
  local isFollowThrough = (opts and opts.isFollowThrough == true)
  local gripX = (opts and opts.gripX ~= nil) and opts.gripX or 44
  local gripY = (opts and opts.gripY ~= nil) and opts.gripY or (2 + bob)

  local scytheAng, scytheScale
  if isFollowThrough then
    local slashT = 1 - clamp01(cleaveProg)
    scytheAng = 0.48 + slashT * 1.02 + rotOff
    scytheScale = (1.12 - slashT * 0.14) * scMult
  else
    scytheAng = -0.58 + cleaveProg * 1.20 + rotOff
    scytheScale = (0.72 + cleaveProg * 0.44) * scMult
  end

  local goldTrim = dim and "#5a4608" or (isEnraged and "#d98a2b" or "#d4a928")
  local goldBright = dim and "#7c6314" or (isEnraged and "#ffc05c" or "#f5d469")
  local darkGold = dim and "#3d2e01" or (isEnraged and "#7a3b0e" or "#8c690d")
  local shaftEdge = dim and "#28141c" or (isEnraged and "#781428" or "#3d1422")
  local bladeGrad = dim and G_SCYTHE_BLADE_VULN or (isEnraged and G_SCYTHE_BLADE_ENR or G_SCYTHE_BLADE_NORMAL)
  local facetDark = dim and "#2b0c12" or (isEnraged and "#7a071d" or "#6e0619")
  local facetMid = dim and "#541824" or (isEnraged and "#d91439" or "#c90e32")
  local facetBright = dim and "#782b3a" or (isEnraged and "#ff4769" or "#ff2a55")
  local edgeGlowCol = dim and "#b8909c" or (isEnraged and "#ffd4b8" or "#ff9bb0")

  vg.push()
  if alpha < 0.999 then vg.mulAlpha(alpha) end
  vg.translate(gripX, gripY)
  vg.rotate(scytheAng)

  vg.push()
  vg.scale(scytheScale, scytheScale)

  -- 1. Tapered obsidian shaft centered cleanly on x = 0 (passes directly through the fist)
  vg.setFillColor("#120206")
  vg.beginPath()
  vg.moveTo(-2.6, -62)
  vg.lineTo(2.6, -62)
  vg.lineTo(1.7, 44)
  vg.lineTo(-1.7, 44)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(shaftEdge)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(2.4, -60)
  vg.lineTo(1.5, 42)
  vg.stroke()

  -- Delicate center gold filigree
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(0, -52)
  vg.lineTo(0, 36)
  vg.stroke()

  -- Subtle diagonal grip wrap right under the hand
  vg.setStrokeColor(isEnraged and "#a81834" or "#4f1022")
  vg.setLineWidth(0.95)
  vg.beginPath()
  vg.moveTo(-2.1, -7); vg.lineTo(2.1, -4)
  vg.moveTo(-2.1, -2); vg.lineTo(2.1, 1)
  vg.moveTo(-2.0, 3);  vg.lineTo(2.0, 6)
  vg.stroke()

  -- Three gothic gold collar bands embracing the shaft
  for bi = 1, 3 do
    local by = (bi == 1 and 24) or (bi == 2 and -18) or -50
    local hw = (bi == 1 and 2.8) or (bi == 2 and 3.1) or 3.6
    vg.setFillColor(goldTrim)
    vg.beginPath()
    vg.moveTo(-hw, by - 2.0)
    vg.lineTo(hw, by - 2.0)
    vg.lineTo(hw - 0.3, by + 2.0)
    vg.lineTo(-hw + 0.3, by + 2.0)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("#0a0104")
    vg.setLineWidth(0.75)
    vg.stroke()
  end

  -- 2. Gothic counterweight pommel (y = +41 .. +59)
  vg.setFillColor(goldTrim)
  vg.beginPath()
  vg.moveTo(-3.4, 41.5)
  vg.lineTo(3.4, 41.5)
  vg.lineTo(2.6, 46.0)
  vg.lineTo(-2.6, 46.0)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#0a0104")
  vg.setLineWidth(0.75)
  vg.stroke()

  vg.setFillColor(facetDark)
  vg.beginPath()
  vg.moveTo(-2.8, 46.0)
  vg.lineTo(0, 46.0)
  vg.lineTo(0, 59.0)
  vg.closePath()
  vg.fill()
  vg.setFillColor(facetBright)
  vg.beginPath()
  vg.moveTo(0, 46.0)
  vg.lineTo(2.8, 46.0)
  vg.lineTo(0, 59.0)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(-2.8, 46.0); vg.lineTo(0, 59.0); vg.lineTo(2.8, 46.0)
  vg.stroke()

  -- 3. Monumental crystalline blood blade (strictly convex faceted dual-bevel construction)
  vg.setFillGradient(setRad(bladeGrad, 18, -64, 4, 42, -46, 62))
  -- Quad 1 (root)
  vg.beginPath()
  vg.moveTo(2, -67); vg.lineTo(18, -73); vg.lineTo(17, -58); vg.lineTo(5, -54)
  vg.closePath(); vg.fill()
  -- Quad 2 (crest)
  vg.beginPath()
  vg.moveTo(18, -73); vg.lineTo(36, -73); vg.lineTo(31, -59); vg.lineTo(17, -58)
  vg.closePath(); vg.fill()
  -- Quad 3 (shoulder)
  vg.beginPath()
  vg.moveTo(36, -73); vg.lineTo(53, -64); vg.lineTo(45, -53); vg.lineTo(31, -59)
  vg.closePath(); vg.fill()
  -- Quad 4 (drop)
  vg.beginPath()
  vg.moveTo(53, -64); vg.lineTo(67, -45); vg.lineTo(58, -39); vg.lineTo(45, -53)
  vg.closePath(); vg.fill()
  -- Tip triangle
  vg.beginPath()
  vg.moveTo(67, -45); vg.lineTo(76, -14); vg.lineTo(58, -39)
  vg.closePath(); vg.fill()
  vg.setFillGradient(nil)

  -- Sculpted inner dark / outer bright crystal facets along bevel ridge
  vg.setFillColor(facetDark)
  vg.beginPath()
  vg.moveTo(5, -54); vg.lineTo(17, -58); vg.lineTo(17.5, -65.5); vg.lineTo(3.4, -60.5)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(31, -59); vg.lineTo(45, -53); vg.lineTo(49.2, -58.8); vg.lineTo(33.8, -66.5)
  vg.closePath(); vg.fill()

  vg.setFillColor(facetMid)
  vg.beginPath()
  vg.moveTo(17, -58); vg.lineTo(31, -59); vg.lineTo(33.8, -66.5); vg.lineTo(17.5, -65.5)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(45, -53); vg.lineTo(58, -39); vg.lineTo(62.8, -42.2); vg.lineTo(49.2, -58.8)
  vg.closePath(); vg.fill()

  -- Crisp translucent specular crystal bevel highlights on outer upper facets
  vg.setFillColor("rgba(255, 200, 212, 0.36)")
  vg.beginPath()
  vg.moveTo(2, -67); vg.lineTo(18, -73); vg.lineTo(17.5, -65.5); vg.lineTo(3.4, -60.5)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(36, -73); vg.lineTo(53, -64); vg.lineTo(49.2, -58.8); vg.lineTo(33.8, -66.5)
  vg.closePath(); vg.fill()

  vg.setFillColor(facetBright)
  vg.beginPath()
  vg.moveTo(67, -45); vg.lineTo(76, -14); vg.lineTo(62.8, -42.2)
  vg.closePath(); vg.fill()

  -- Bevel ridge hairline separating dark/lit crystal planes
  vg.setStrokeColor(dim and "rgba(220, 200, 210, 0.4)" or "rgba(255, 214, 224, 0.65)")
  vg.setLineWidth(0.95)
  vg.beginPath()
  vg.moveTo(3.4, -60.5)
  vg.lineTo(17.5, -65.5)
  vg.lineTo(33.8, -66.5)
  vg.lineTo(49.2, -58.8)
  vg.lineTo(62.8, -42.2)
  vg.lineTo(76, -14)
  vg.stroke()

  -- Three subtle vampiric crystalline inner teeth along concave underside
  vg.setFillColor(facetMid)
  vg.beginPath()
  vg.moveTo(11, -56); vg.lineTo(17, -58); vg.lineTo(12, -48)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(23, -58.5); vg.lineTo(29, -59); vg.lineTo(24, -50)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(35, -57.5); vg.lineTo(41, -55); vg.lineTo(38, -48)
  vg.closePath(); vg.fill()

  -- Outer incandescent cutting edge + white core + diamond tip glint
  vg.setLineCap("round")
  vg.setLineJoin("round")
  vg.setStrokeColor(edgeGlowCol)
  vg.setLineWidth(2.4)
  vg.beginPath()
  vg.moveTo(2, -67)
  vg.lineTo(18, -73)
  vg.lineTo(36, -73)
  vg.lineTo(53, -64)
  vg.lineTo(67, -45)
  vg.lineTo(76, -14)
  vg.stroke()

  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(1.15)
  vg.stroke()

  -- Subtle underside outline for dark separation
  vg.setStrokeColor("#3a040e")
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(5, -54)
  vg.lineTo(17, -58)
  vg.lineTo(31, -59)
  vg.lineTo(45, -53)
  vg.lineTo(58, -39)
  vg.lineTo(76, -14)
  vg.stroke()

  -- Diamond micro-glint at blade tip
  if not dim then
    vg.setFillColor("#ffffff")
    vg.beginPath()
    vg.moveTo(76, -18.5); vg.lineTo(78.8, -14); vg.lineTo(76, -9.5); vg.lineTo(73.2, -14)
    vg.closePath(); vg.fill()
  end

  -- 4. Dynamic blade wake strictly behind outer crescent curvature
  if isFollowThrough or cleaveProg > 0.58 then
    vg.setStrokeGradient(setLin(G_SCYTHE_TRAIL, 26, -82, 76, -14))
    vg.setLineWidth(4.5)
    vg.beginPath()
    vg.moveTo(28, -80)
    vg.quadraticCurveTo(58, -58, 76, -14)
    vg.stroke()
    vg.setStrokeGradient(nil)

    vg.setStrokeColor(1, 214 / 255, 222 / 255, 0.72)
    vg.setLineWidth(1.6)
    vg.beginPath()
    vg.moveTo(34, -78)
    vg.quadraticCurveTo(60, -56, 76, -14)
    vg.stroke()
  end
  vg.setLineCap("butt")
  vg.setLineJoin("miter")

  -- 5. Winged gothic socket guard + curved counterweight rear beak + faceted ruby (over blade root)
  -- Rear counterweight beak (convex quad + tip triangle)
  vg.setFillColor("#160309")
  vg.beginPath()
  vg.moveTo(-4, -66); vg.lineTo(-10, -70); vg.lineTo(-10, -63); vg.lineTo(-4, -58)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(-10, -70); vg.lineTo(-17, -69); vg.lineTo(-10, -63)
  vg.closePath(); vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(-4, -66); vg.lineTo(-10, -70); vg.lineTo(-17, -69)
  vg.stroke()

  -- Socket central wrought-iron plate
  vg.setFillColor("#160309")
  vg.beginPath()
  vg.moveTo(-4.8, -68)
  vg.lineTo(0, -73)
  vg.lineTo(5.6, -68)
  vg.lineTo(7.4, -58)
  vg.lineTo(0, -53)
  vg.lineTo(-4.8, -57)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.3)
  vg.stroke()

  -- Mini wrought-iron claws clasping the blade root
  vg.setFillColor(goldTrim)
  vg.beginPath()
  vg.moveTo(3.6, -68); vg.lineTo(11.5, -72.5); vg.lineTo(6.2, -65.5)
  vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(5.2, -57.5); vg.lineTo(11.8, -55.0); vg.lineTo(6.8, -59.8)
  vg.closePath(); vg.fill()

  -- Central faceted ruby gem at (0, -63)
  vg.setFillColor(darkGold)
  vg.beginPath()
  vg.moveTo(0, -67.8); vg.lineTo(4.2, -63); vg.lineTo(0, -58.2); vg.lineTo(-4.2, -63)
  vg.closePath(); vg.fill()
  vg.setFillColor(dim and "#5a1a28" or (isEnraged and "#ff3358" or "#ff1744"))
  vg.beginPath()
  vg.moveTo(0, -66.6); vg.lineTo(3.1, -63); vg.lineTo(0, -59.4); vg.lineTo(-3.1, -63)
  vg.closePath(); vg.fill()
  vg.setFillColor(goldBright)
  vg.beginPath()
  vg.moveTo(-0.5, -65.6); vg.lineTo(0.8, -63.8); vg.lineTo(-0.5, -62.2); vg.lineTo(-1.8, -63.8)
  vg.closePath(); vg.fill()

  vg.pop() -- end scytheScale

  -- 6. Front fist fingers wrapped around the shaft at scale 1.0 (never distorts with blade scale!)
  if opts and opts.drawGripFingers then
    drawScytheGripFingers(dim, isEnraged, opts.gripAlpha or 1.0)
  end

  vg.pop()
end

-- ============================================================================
-- 3. Special States (Teleport, Mist Dash, Vulnerability Glyph)
-- ============================================================================
local function drawTeleportDeparture(e, fc)
  local maxT = max(1, e.teleportMaxTimer or 50)
  local progress = max(0, min(1, 1 - ((e.teleportResolveTimer or 0) / maxT)))
  -- Dissolve into obsidian mist ribbons + 5 escaping articulated bats up to p < 0.48
  -- (32 directed small black bats continue from origin -> destination in hazardsRenderer.drawProjectiles)
  if progress >= 0.48 then return end

  local R = e.radius or 38
  vg.setLineCap("round")

  -- Phase A: Gothic convex silhouette dissolving upward into mist (p < 0.34)
  if progress < 0.34 then
    local dProg = progress / 0.34
    local bodyA = (1 - dProg) * (1 - dProg * 0.35)
    if bodyA > 0.01 then
      -- 3 soft rising obsidian mist puffs
      for m = 0, 2 do
        local mx = sin(fc * 0.16 + m * 2.1) * (10 + dProg * 22)
        local my = -dProg * (16 + m * 10) + cos(m * 1.9) * 8
        local mr = R * (0.58 + dProg * 0.38) * (0.76 + m * 0.16)
        vg.setFillColor(8 / 255, 2 / 255, 12 / 255, 0.24 * bodyA)
        vg.fillCircle(mx, my, mr, 16)
      end

      vg.push()
      vg.mulAlpha(bodyA)
      vg.scale(1 - 0.36 * dProg, 1 + 0.26 * dProg)

      -- Central cloak (convex pentagon)
      vg.setFillColor("#080105")
      vg.beginPath()
      vg.moveTo(-18, -16)
      vg.lineTo(18, -16)
      vg.lineTo(22, 42)
      vg.lineTo(0, 48)
      vg.lineTo(-22, 42)
      vg.closePath()
      vg.fill()
      vg.setStrokeColor(158 / 255, 10 / 255, 38 / 255, 0.42 * bodyA)
      vg.setLineWidth(1.2)
      vg.stroke()

      -- High collar & wing slices rising on both sides (strictly convex quads + tip triangles)
      local wingLift = -dProg * 14
      local wingS = 1 - dProg * 0.28
      for side = -1, 1, 2 do
        vg.push()
        vg.scale(side, 1)

        -- Dracula high collar (convex quad)
        vg.setFillColor("#090106")
        vg.beginPath()
        vg.moveTo(10, -16)
        vg.lineTo(26, -42)
        vg.lineTo(20, -14)
        vg.lineTo(10, -8)
        vg.closePath()
        vg.fill()

        -- Inner wing slice (convex quad)
        vg.setFillColor("#0b0107")
        vg.beginPath()
        vg.moveTo(14, -14 + wingLift * 0.4)
        vg.lineTo(48 * wingS, -30 + wingLift)
        vg.lineTo(42 * wingS, 8 + wingLift * 0.7)
        vg.lineTo(16, 16 + wingLift * 0.3)
        vg.closePath()
        vg.fill()

        -- Outer wingtip blade (triangle)
        vg.beginPath()
        vg.moveTo(48 * wingS, -30 + wingLift)
        vg.lineTo(70 * wingS, -10 + wingLift * 1.15)
        vg.lineTo(42 * wingS, 8 + wingLift * 0.7)
        vg.closePath()
        vg.fill()

        vg.setStrokeColor(158 / 255, 10 / 255, 38 / 255, 0.42 * bodyA)
        vg.setLineWidth(1.1)
        vg.beginPath()
        vg.moveTo(14, -14 + wingLift * 0.4)
        vg.lineTo(48 * wingS, -30 + wingLift)
        vg.lineTo(70 * wingS, -10 + wingLift * 1.15)
        vg.stroke()

        vg.pop()
      end

      -- Lingering crimson eyes fading upward
      local eyeY = -24 - dProg * 14
      vg.setFillColor(1, 23 / 255, 68 / 255, bodyA * 0.92)
      vg.fillEllipse(-5.5, eyeY, 3.4, 1.6, 0.2, 10)
      vg.fillEllipse(5.5, eyeY, 3.4, 1.6, -0.2, 10)
      vg.pop()
    end
  end

  -- Phase B: 4 vertical obsidian/crimson mist ribbons & 5 escaping articulated bats (p < 0.48)
  local wProg = progress / 0.48
  local wAlpha = clamp01(1 - wProg)
  if wAlpha > 0.01 then
    for k = 0, 3 do
      local bx0 = -24 + k * 16
      local by0 = 36 - wProg * 28
      local wave = sin(fc * 0.22 + k * 1.7) * (8 + wProg * 10)
      local tx = bx0 + wave * 0.75 + (k - 1.5) * wProg * 14
      local ty = -34 - wProg * (34 + (k % 2) * 14)

      vg.beginPath()
      vg.moveTo(bx0, by0)
      vg.quadraticCurveTo(bx0 + wave, (by0 + ty) * 0.5, tx, ty)
      vg.setStrokeColor(14 / 255, 3 / 255, 16 / 255, 0.72 * wAlpha)
      vg.setLineWidth(5.5 * (1 - wProg * 0.45))
      vg.stroke()
      vg.setStrokeColor(186 / 255, 18 / 255, 52 / 255, 0.58 * wAlpha)
      vg.setLineWidth(1.5)
      vg.stroke()
    end

    for b = 0, 4 do
      local ang = -PI * 0.5 + (b - 2) * 0.46 + sin(fc * 0.14 + b) * 0.08
      local dist = 10 + wProg * (48 + (b % 2) * 18)
      local bx = cos(ang) * dist
      local by = -6 + sin(ang) * dist
      local hs = 5.4 + (b % 3) * 0.9
      local flap = sin(fc * 0.62 + b * 1.5) * 4.2
      drawArticulatedBat(bx, by, hs, flap, ang + PI * 0.5, wAlpha * 0.94, "#0a0106", "#ff1744", "rgba(255, 78, 96, 0.50)")
    end
  end

  vg.setLineCap("butt")
end

-- Zero-GC cracked antique-gold gothic vulnerability seal (isometric projection, strictly convex shards)
local function drawVulnerabilityGliph(e, fc)
  local R = (e.radius or 38) * 1.54 + sin(fc * 0.14) * 1.6
  local rot = fc * 0.012 + sin(fc * 0.06) * 0.05

  vg.setLineCap("round")
  vg.push()
  vg.translate(0, 72)
  vg.scale(1, 0.38)

  -- 1. Drained contact shadow & muted antique amber wash
  vg.setFillColor(8 / 255, 3 / 255, 10 / 255, 0.46)
  vg.fillCircle(0, 0, R * 1.06, 28)
  vg.setFillColor(218 / 255, 165 / 255, 32 / 255, 0.10)
  vg.fillCircle(0, 0, R * 0.94, 24)

  -- 2. Outer broken ring split into 4 iron-backed antique-gold arcs
  local segSpan = PI * 0.5
  for k = 0, 3 do
    local a0 = rot + k * segSpan + 0.13
    local a1 = rot + (k + 1) * segSpan - 0.13
    vg.setStrokeColor(28 / 255, 18 / 255, 6 / 255, 0.85)
    vg.setLineWidth(4.6)
    vg.beginPath()
    vg.arc(0, 0, R, a0, a1, false, 10)
    vg.stroke()

    vg.setStrokeColor(230 / 255, 184 / 255, 56 / 255, 0.92)
    vg.setLineWidth(2.2)
    vg.beginPath()
    vg.arc(0, 0, R, a0, a1, false, 10)
    vg.stroke()

    vg.setStrokeColor(1, 241 / 255, 184 / 255, 0.72)
    vg.setLineWidth(0.9)
    vg.beginPath()
    vg.arc(0, 0, R - 1.5, a0 + 0.04, a1 - 0.04, false, 10)
    vg.stroke()
  end

  -- 3. Inner fragmented ring (offset from outer breaks)
  local innerR = R * 0.64
  vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, 0.52)
  vg.setLineWidth(1.2)
  for k = 0, 3 do
    local a0 = rot + k * segSpan + 0.32
    local a1 = rot + (k + 1) * segSpan - 0.28
    vg.beginPath()
    vg.arc(0, 0, innerR, a0, a1, false, 8)
    vg.stroke()
  end

  -- 4. Four cardinal jagged radial fracture cracks + convex gold spark diamond
  for k = 0, 3 do
    local a = rot + k * segSpan
    local ca, sa = cos(a), sin(a)
    local nx, ny = -sa, ca
    local p1x, p1y = ca * (R * 0.48), sa * (R * 0.48)
    local p2x, p2y = ca * (R * 0.76) + nx * 4.5, sa * (R * 0.76) + ny * 4.5
    local p3x, p3y = ca * (R * 1.03) - nx * 3.8, sa * (R * 1.03) - ny * 3.8
    local p4x, p4y = ca * (R * 1.24) + nx * 2.2, sa * (R * 1.24) + ny * 2.2

    vg.beginPath()
    vg.moveTo(p1x, p1y)
    vg.lineTo(p2x, p2y)
    vg.lineTo(p3x, p3y)
    vg.lineTo(p4x, p4y)
    vg.setStrokeColor(26 / 255, 13 / 255, 4 / 255, 0.82)
    vg.setLineWidth(3.0)
    vg.stroke()
    vg.setStrokeColor(1, 234 / 255, 167 / 255, 0.92)
    vg.setLineWidth(1.3)
    vg.stroke()

    local dx, dy = ca * R, sa * R
    local sr = 4.0
    vg.setFillColor(1, 234 / 255, 167 / 255, 0.95)
    vg.beginPath()
    vg.moveTo(dx, dy - sr)
    vg.lineTo(dx + sr * 0.85, dy)
    vg.lineTo(dx, dy + sr)
    vg.lineTo(dx - sr * 0.85, dy)
    vg.closePath()
    vg.fill()
  end

  vg.pop()

  -- 5. Four tiny antique-gold dust motes rising vertically from the fracture breaks
  for k = 0, 3 do
    local ph = (fc * 0.016 + k * 0.25) % 1.0
    local a = rot + k * segSpan
    local ex = cos(a) * R
    local ey = 72 + sin(a) * R * 0.38 - ph * 40
    local dr = (1 - ph * 0.5) * 2.0
    vg.setFillColor(1, 224 / 255, 130 / 255, (1 - ph) * 0.85)
    vg.beginPath()
    vg.moveTo(ex, ey - dr * 1.25)
    vg.lineTo(ex + dr * 0.85, ey)
    vg.lineTo(ex, ey + dr * 1.25)
    vg.lineTo(ex - dr * 0.85, ey)
    vg.closePath()
    vg.fill()
  end

  vg.setLineCap("butt")
end

-- Helper: draw persistent world-space Crimson Bat Cage + Cleave Slash Arcs (stays visible during chained MIST_DASH!)
local function drawWorldCageAndArcs(e, fc)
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

    for sg = -1, 1, 2 do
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
    vg.setLineCap("round")
    for i = 1, #e.slashArcs do
      local sa = e.slashArcs[i]
      local p = max(0, min(1, (sa.life or 0) / max(1, sa.maxLife or 24)))
      vg.push()
      vg.translate((sa.x or e.x) - e.x, (sa.y or e.y) - e.y)
      local sr = (sa.radius or 132) * (0.94 + (1 - p) * 0.14)
      local a0 = (sa.angle or 0) - (sa.arcHalf or PI * 0.42)
      local a1 = (sa.angle or 0) + (sa.arcHalf or PI * 0.42)
      vg.setStrokeColor(122 / 255, 10 / 255, 32 / 255, p * 0.55)
      vg.setLineWidth(5 * p + 1)
      vg.beginPath()
      vg.arc(0, 0, sr - 10, a0, a1, false, 24)
      vg.stroke()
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
    vg.setLineCap("butt")
  end
end

-- Zero-GC Phase 2 Hexa-Alar metamorphosis & ENRAGE_TRANSITION FX (fracture rings, sprouting wing filaments, rising embers)
local function drawEnrageMorphFx(bob, fc, intensity, prog)
  local a = clamp01(intensity or 0)
  if a <= 0.01 then return end
  local p = clamp01(prog or 0)
  local cy = 2 + bob

  -- 1. Counter-rotating crimson & burned-gold fracture arc rings centered on Heart Reliquary
  local r1 = 22 + p * 34
  local r2 = 16 + p * 26
  vg.setLineCap("round")
  vg.push()
  vg.translate(0, cy)
  vg.push()
  vg.rotate(fc * 0.08)
  vg.setStrokeColor(1, 30 / 255, 77 / 255, 0.85 * a)
  vg.setLineWidth(1.8)
  vg.beginPath()
  vg.arc(0, 0, r1, 0.18, 2.05, false, 16)
  vg.stroke()
  vg.beginPath()
  vg.arc(0, 0, r1, PI + 0.18, PI + 2.05, false, 16)
  vg.stroke()
  vg.pop()

  vg.push()
  vg.rotate(-fc * 0.055)
  vg.setStrokeColor(1, 192 / 255, 92 / 255, 0.78 * a)
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.arc(0, 0, r2, 0.45, 2.35, false, 14)
  vg.stroke()
  vg.beginPath()
  vg.arc(0, 0, r2, PI + 0.45, PI + 2.35, false, 14)
  vg.stroke()
  vg.pop()
  vg.pop()

  -- 2. Four arterial wing-sprouting filaments (2 per side) following lower secondary wing growth
  local reach = 30 + p * 52
  for side = -1, 1, 2 do
    for k = 0, 1 do
      local sx = side * 18
      local sy = 8 + bob + k * 9
      local tx = side * (18 + reach * (k == 0 and 1.0 or 0.76))
      local ty = (k == 0 and (18 + sin(fc * 0.25 + side) * 6) or (46 + p * 18)) + bob
      local mx = (sx + tx) * 0.5
      local my = (sy + ty) * 0.5 + (k == 0 and -12 or 8)

      vg.beginPath()
      vg.moveTo(sx, sy)
      vg.quadraticCurveTo(mx, my, tx, ty)
      vg.setStrokeColor(122 / 255, 10 / 255, 32 / 255, 0.65 * a)
      vg.setLineWidth(2.8)
      vg.stroke()
      vg.setStrokeColor(1, 42 / 255, 85 / 255, 0.88 * a)
      vg.setLineWidth(1.2)
      vg.stroke()
      vg.setStrokeColor(1, 224 / 255, 178 / 255, 0.72 * a)
      vg.setLineWidth(0.6)
      vg.stroke()
    end
  end
  vg.setLineCap("butt")

  -- 3. Six deterministic diamond embers rising smoothly around torso
  for k = 0, 5 do
    local ph = (fc * 0.024 + k * 0.166) % 1.0
    local ang = k * (TAU / 6) + fc * 0.03
    local ex = cos(ang) * (24 + ph * 28)
    local ey = cy + 28 - ph * 76
    local dr = (1 - ph * 0.5) * 2.5
    vg.setFillColor(1, (k % 2 == 0) and 192 / 255 or 59 / 255, (k % 2 == 0) and 92 / 255 or 96 / 255, (1 - ph) * 0.90 * a)
    vg.beginPath()
    vg.moveTo(ex, ey - dr * 1.35); vg.lineTo(ex + dr * 0.85, ey)
    vg.lineTo(ex, ey + dr * 1.35); vg.lineTo(ex - dr * 0.85, ey)
    vg.closePath()
    vg.fill()
  end
end

-- Zero-GC gothic crimson & gold rose sigil for CHANNELING_SPIRAL (strictly convex petals & droplets)
local function drawSpiralRosette(bob, fc, isEnraged)
  vg.push()
  vg.translate(0, 4 + bob)

  -- Outer soft crimson aura & thin antique/burned-gold rim
  vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.38)
  vg.setLineWidth(2.6)
  vg.strokeCircle(0, 0, 22.5, 28)

  if isEnraged then
    vg.setStrokeColor(1, 192 / 255, 92 / 255, 0.86)
  else
    vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, 0.78)
  end
  vg.setLineWidth(1.15)
  vg.strokeCircle(0, 0, 21.5, 28)

  -- 8 rotating ogival petals (alternating long & short convex diamonds)
  local rot1 = fc * 0.055
  for k = 0, 7 do
    local a = rot1 + k * (TAU / 8)
    local ca, sa = cos(a), sin(a)
    local nx, ny = -sa, ca
    local isLong = (k % 2 == 0)
    local rIn = 10.5
    local rMid = isLong and 17.0 or 14.5
    local rOut = isLong and 24.0 or 18.5
    local hw = isLong and 2.6 or 2.0

    vg.beginPath()
    vg.moveTo(ca * rIn, sa * rIn)
    vg.lineTo(ca * rMid + nx * hw, sa * rMid + ny * hw)
    vg.lineTo(ca * rOut, sa * rOut)
    vg.lineTo(ca * rMid - nx * hw, sa * rMid - ny * hw)
    vg.closePath()
    vg.setFillColor(150 / 255, 10 / 255, 35 / 255, 0.38)
    vg.fill()
    if isLong then
      vg.setStrokeColor(1, 42 / 255, 85 / 255, 0.86)
    elseif isEnraged then
      vg.setStrokeColor(1, 192 / 255, 92 / 255, 0.78)
    else
      vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, 0.72)
    end
    vg.setLineWidth(1.0)
    vg.stroke()
  end

  -- Counter-rotating 4-point inner star (4 separate convex needles, keeps ruby heart visible)
  local rot2 = -fc * 0.09
  vg.setLineWidth(0.85)
  for k = 0, 3 do
    local a = rot2 + k * (PI * 0.5)
    local ca, sa = cos(a), sin(a)
    local nx, ny = -sa, ca
    vg.beginPath()
    vg.moveTo(ca * 6.5, sa * 6.5)
    vg.lineTo(ca * 10.8 + nx * 1.85, sa * 10.8 + ny * 1.85)
    vg.lineTo(ca * 15.5, sa * 15.5)
    vg.lineTo(ca * 10.8 - nx * 1.85, sa * 10.8 - ny * 1.85)
    vg.closePath()
    vg.setFillColor(1, 220 / 255, 228 / 255, 0.75)
    vg.fill()
    vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.90)
    vg.stroke()
  end

  -- 4 orbiting arterial blood droplets (convex 4-vertex tangent teardrops + glint)
  local rot3 = fc * 0.11
  local rOrb = 26.8 + sin(fc * 0.18) * 1.8
  for k = 0, 3 do
    local a = rot3 + k * (PI * 0.5)
    local ox, oy = cos(a) * rOrb, sin(a) * rOrb
    local tx, ty = -sin(a), cos(a)
    local rx, ry = cos(a), sin(a)
    vg.setFillColor("#ff1744")
    vg.beginPath()
    vg.moveTo(ox + tx * 3.8, oy + ty * 3.8)
    vg.lineTo(ox + rx * 1.85, oy + ry * 1.85)
    vg.lineTo(ox - tx * 2.6, oy - ty * 2.6)
    vg.lineTo(ox - rx * 1.85, oy - ry * 1.85)
    vg.closePath()
    vg.fill()
    vg.setFillColor("#ffe6ec")
    vg.fillCircle(ox + tx * 1.1, oy + ty * 1.1, 1.1, 6)
  end

  vg.pop()
end

-- Zero-GC PINCER_SHOT wing charge locked directly to drawSingleWing elbow coordinates
local function drawPincerWingCharge(side, span, flap, yLift, fc, isEnraged)
  local rootX, rootY = -8, -18
  local elbowX = -52 * span
  local elbowY = (-62 + flap) * span + yLift
  local tip1X = -98 * span
  local tip1Y = (-50 + flap * 1.35) * span + yLift
  local midTipX = elbowX + (tip1X - elbowX) * 0.40
  local midTipY = elbowY + (tip1Y - elbowY) * 0.40
  local pulse = (sin(fc * 0.30) + 1) * 0.5

  vg.push()
  vg.scale(side, 1)
  vg.setLineCap("round")

  -- 1. Arterial energy conduit running along upper wing bone into elbow focus
  vg.beginPath()
  vg.moveTo(rootX, rootY)
  vg.lineTo(elbowX, elbowY)
  vg.lineTo(midTipX, midTipY)
  vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.72)
  vg.setLineWidth(2.8)
  vg.stroke()
  vg.setStrokeColor(1, 230 / 255, 236 / 255, 0.86)
  vg.setLineWidth(0.95)
  vg.stroke()

  -- 2. Counter-rotating twin micro-arcs framing elbow focus
  local rOut = 10.2 + pulse * 2.2
  local rIn = 7.4 + pulse * 1.4
  local sOut = fc * 0.11
  local sIn = -fc * 0.14
  vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.90)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.arc(elbowX, elbowY, rOut, sOut, sOut + 1.9, false, 10)
  vg.stroke()
  vg.beginPath()
  vg.arc(elbowX, elbowY, rOut, sOut + PI, sOut + PI + 1.9, false, 10)
  vg.stroke()

  if isEnraged then
    vg.setStrokeColor(1, 192 / 255, 92 / 255, 0.90)
  else
    vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, 0.84)
  end
  vg.setLineWidth(0.95)
  vg.beginPath()
  vg.arc(elbowX, elbowY, rIn, sIn, sIn + 1.7, false, 8)
  vg.stroke()
  vg.beginPath()
  vg.arc(elbowX, elbowY, rIn, sIn + PI, sIn + PI + 1.7, false, 8)
  vg.stroke()

  -- 3. Soft translucent halo & 4-point flare from TWO crossed convex diamonds (zero triangulate)
  vg.setFillColor(1, 23 / 255, 68 / 255, 0.28)
  vg.fillCircle(elbowX, elbowY, 9.5 + pulse * 1.8, 14)

  local arm1 = 12.5 + pulse * 2.8
  local hw1 = 2.8
  vg.setFillColor(1, 23 / 255, 68 / 255, 0.94)
  vg.beginPath()
  vg.moveTo(elbowX, elbowY - arm1); vg.lineTo(elbowX + hw1, elbowY)
  vg.lineTo(elbowX, elbowY + arm1); vg.lineTo(elbowX - hw1, elbowY)
  vg.closePath()
  vg.fill()
  vg.beginPath()
  vg.moveTo(elbowX - arm1, elbowY); vg.lineTo(elbowX, elbowY - hw1)
  vg.lineTo(elbowX + arm1, elbowY); vg.lineTo(elbowX, elbowY + hw1)
  vg.closePath()
  vg.fill()

  local arm2 = 6.2 + pulse * 1.4
  local hw2 = 1.5
  vg.setFillColor(1, 224 / 255, 232 / 255, 0.96)
  vg.beginPath()
  vg.moveTo(elbowX, elbowY - arm2); vg.lineTo(elbowX + hw2, elbowY)
  vg.lineTo(elbowX, elbowY + arm2); vg.lineTo(elbowX - hw2, elbowY)
  vg.closePath()
  vg.fill()
  vg.beginPath()
  vg.moveTo(elbowX - arm2, elbowY); vg.lineTo(elbowX, elbowY - hw2)
  vg.lineTo(elbowX + arm2, elbowY); vg.lineTo(elbowX, elbowY + hw2)
  vg.closePath()
  vg.fill()

  vg.setFillColor("#ffffff")
  vg.fillCircle(elbowX, elbowY, 2.4 + pulse * 0.5, 10)

  -- 4. Small outward directional chevron telegraphing flanking salvo
  local cx = elbowX - 13 - pulse * 2.5
  local cy = elbowY + 2
  vg.setStrokeColor(isEnraged and "#ffc05c" or "#f5d469")
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.moveTo(cx + 4.5, cy - 4.0)
  vg.lineTo(cx - 2.0, cy)
  vg.lineTo(cx + 4.5, cy + 4.0)
  vg.stroke()

  vg.setLineCap("butt")
  vg.pop()
end

-- Zero-GC differentiated spell windup focal cues for SWARM, CRIMSON_CAGE & BLOOD_BURST
local function drawCastSpellCue(skill, bob, fc, isEnraged)
  vg.setLineCap("round")
  if skill == "SWARM" then
    for side = -1, 1, 2 do
      local ph = fc * 0.35 + side
      local bx = side * (50 + sin(ph) * 5)
      local by = -4 + bob + cos(fc * 0.40 + side) * 7
      local arcAng = (side == 1) and -0.4 or (PI + 0.4)
      vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.65)
      vg.setLineWidth(1.4)
      vg.beginPath()
      vg.arc(bx - side * 5, by + 3, 9.5, arcAng - 0.85, arcAng + 0.45, false, 8)
      vg.stroke()
      drawArticulatedBat(bx, by, 6.2, sin(fc * 0.55 + side) * 3.8, side * 0.22, 0.94, "#140309", "#ff1744", "rgba(255, 92, 114, 0.55)")
    end
  elseif skill == "CRIMSON_CAGE" then
    local cy = -24 + bob
    local r = 36
    local goldR, goldG, goldB = 241 / 255, 196 / 255, 15 / 255
    if isEnraged then goldR, goldG, goldB = 1, 192 / 255, 92 / 255 end
    -- Two elevated gothic crescent arcs flanking shoulders/palms with open top escape gap
    for side = -1, 1, 2 do
      local a0 = (side == 1) and -0.78 or (PI - 0.82)
      local a1 = (side == 1) and 0.82 or (PI + 0.78)
      vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.82)
      vg.setLineWidth(2.6)
      vg.beginPath()
      vg.arc(0, cy, r, a0, a1, false, 12)
      vg.stroke()
      vg.setStrokeColor(goldR, goldG, goldB, 0.82)
      vg.setLineWidth(1.0)
      vg.beginPath()
      vg.arc(0, cy, r + 2.2, a0 + 0.08, a1 - 0.08, false, 12)
      vg.stroke()

      local bAng = a0 + (a1 - a0) * ((sin(fc * 0.14 + side) + 1) * 0.5)
      local bx = cos(bAng) * r
      local by = cy + sin(bAng) * r
      drawArticulatedBat(bx, by, 4.6, sin(fc * 0.55 + side) * 2.8, 0, 0.92, "#19030a", "#ff1744", "rgba(255, 224, 178, 0.45)")
    end
  elseif skill == "BLOOD_BURST" then
    local pulse = (sin(fc * 0.35) + 1) * 0.5
    -- Two arterial tendrils pulsing from lowered palms down toward the ground
    for side = -1, 1, 2 do
      local px = side * 44
      local py = 15 + bob
      local gx = side * (38 + pulse * 4)
      local gy = 70
      local mx = side * (46 + sin(fc * 0.30 + side) * 3)
      local my = 46 + bob * 0.3
      vg.beginPath()
      vg.moveTo(px, py)
      vg.quadraticCurveTo(mx, my, gx, gy)
      vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.82)
      vg.setLineWidth(2.6)
      vg.stroke()
      vg.setStrokeColor(1, 200 / 255, 130 / 255, 0.78)
      vg.setLineWidth(0.9)
      vg.stroke()
    end
    -- Cracked isometric pressure ring on the ground telegraphing geysers
    vg.push()
    vg.translate(0, 72)
    vg.scale(1, 0.36)
    local gr = 52 + sin(fc * 0.35) * 4
    vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.88)
    vg.setLineWidth(2.4)
    for k = 0, 3 do
      local a0 = k * (PI * 0.5) + 0.16
      local a1 = (k + 1) * (PI * 0.5) - 0.16
      vg.beginPath()
      vg.arc(0, 0, gr, a0, a1, false, 8)
      vg.stroke()
    end
    vg.setStrokeColor(1, 192 / 255, 92 / 255, 0.75)
    vg.setLineWidth(1.0)
    vg.strokeCircle(0, 0, gr * 0.68, 18)
    vg.pop()
  end
  vg.setLineCap("butt")
end

-- Zero-GC gothic suction vortex for REPULSION windup (arms stay tucked inside cloak)
local function drawRepulsionWindupFx(bob, fc, isEnraged)
  local pulse = sin(fc * 0.35)
  local rOut = 54 - pulse * 5
  local rIn = 40 - pulse * 4
  local goldR, goldG, goldB = 241 / 255, 196 / 255, 15 / 255
  if isEnraged then goldR, goldG, goldB = 1, 192 / 255, 92 / 255 end

  vg.push()
  vg.translate(0, 2 + bob)
  vg.setLineCap("round")

  -- Subtle dark suction halo
  vg.setFillColor(12 / 255, 2 / 255, 8 / 255, 0.24)
  vg.fillCircle(0, 0, 50, 24)

  -- Contracting 4-segment tensioned outer crimson ring & inner gold ring
  local rot = -fc * 0.08
  for k = 0, 3 do
    local a0 = rot + k * (PI * 0.5) + 0.14
    local a1 = rot + (k + 1) * (PI * 0.5) - 0.14
    vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.88)
    vg.setLineWidth(2.2)
    vg.beginPath()
    vg.arc(0, 0, rOut, a0, a1, false, 10)
    vg.stroke()

    vg.setStrokeColor(goldR, goldG, goldB, 0.78)
    vg.setLineWidth(1.15)
    vg.beginPath()
    vg.arc(0, 0, rIn, a0 + 0.08, a1 - 0.08, false, 8)
    vg.stroke()
  end

  -- 4 spiraling inward gothic wind ribbons
  for k = 0, 3 do
    local a = fc * 0.14 + k * (PI * 0.5)
    local sx, sy = cos(a) * 62, sin(a) * 62
    local ma = a + 0.62
    local mx, my = cos(ma) * 38, sin(ma) * 38
    local ea = a + 1.05
    local ex, ey = cos(ea) * 18, sin(ea) * 18
    vg.beginPath()
    vg.moveTo(sx, sy)
    vg.quadraticCurveTo(mx, my, ex, ey)
    vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.80)
    vg.setLineWidth(2.4)
    vg.stroke()
    if isEnraged then
      vg.setStrokeColor(1, 214 / 255, 148 / 255, 0.78)
    else
      vg.setStrokeColor(1, 224 / 255, 232 / 255, 0.78)
    end
    vg.setLineWidth(0.85)
    vg.stroke()
  end

  vg.setLineCap("butt")
  vg.pop()
end

-- Zero-GC sweeping wing gale crescents for REPULSION burst (wingBurstTimer > 0)
local function drawRepulsionBurstFx(bob, _fc, wbFrac, isEnraged)
  local f = clamp01(wbFrac or 0)
  if f <= 0.01 then return end
  local exp = 1 - f
  local cy = -4 + bob
  local rOut = 46 + exp * 58
  local rIn = 38 + exp * 52

  vg.setLineCap("round")
  for side = -1, 1, 2 do
    local a0 = (side == 1) and -0.78 or (PI - 0.78)
    local a1 = (side == 1) and 0.78 or (PI + 0.78)

    vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.85 * f)
    vg.setLineWidth(3.6 * f + 0.8)
    vg.beginPath()
    vg.arc(0, cy, rOut, a0, a1, false, 14)
    vg.stroke()

    if isEnraged then
      vg.setStrokeColor(1, 214 / 255, 140 / 255, 0.82 * f)
    else
      vg.setStrokeColor(1, 232 / 255, 198 / 255, 0.82 * f)
    end
    vg.setLineWidth(1.4 * f + 0.4)
    vg.beginPath()
    vg.arc(0, cy, rIn, a0 + 0.12, a1 - 0.12, false, 12)
    vg.stroke()

    -- 2 convex diamond gale sparks riding the blast front
    for k = -1, 1, 2 do
      local sx = side * (48 + exp * 54)
      local sy = cy + k * (14 + exp * 18)
      local dr = 2.6 * f + 0.8
      vg.setFillColor(1, isEnraged and 192 / 255 or 232 / 255, isEnraged and 92 / 255 or 198 / 255, 0.90 * f)
      vg.beginPath()
      vg.moveTo(sx, sy - dr * 1.2)
      vg.lineTo(sx + dr * 0.9, sy)
      vg.lineTo(sx, sy + dr * 1.2)
      vg.lineTo(sx - dr * 0.9, sy)
      vg.closePath()
      vg.fill()
    end
  end
  vg.setLineCap("butt")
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
    vampireLordIntro.draw(e, fc)
    vg.pop()
    love.graphics.setColor(1, 1, 1, 1)
    return
  end

  local isShadowPass = (e._isShadowPass == true)
  if not isShadowPass then
    drawWorldCageAndArcs(e, fc)
  end

  if st == "TELEPORTING" then
    vg.scale(e.facing or 1, 1)
    drawTeleportDeparture(e, fc)
    vg.pop()
    love.graphics.setColor(1, 1, 1, 1)
    return
  end

  if e.mistState == "DASHING" then
    vampireMistDashRenderer.drawDash(e, fc)
    vg.pop()
    love.graphics.setColor(1, 1, 1, 1)
    return
  end

  local pc = e.phaseCinematic
    or (world and world.phaseCinematic and world.phaseCinematic.boss == e and world.phaseCinematic or nil)
  local morph = pc and (pc.morphProgress or 0) or (e.transformationProgress or 0)
  local isVuln = not not e.isVulnerable
  local isEnraged = (not not e.isEnraged) or (morph > 0.05)
  local isWindup = (st == "WINDUP")
  local isChanneling = (st == "CHANNELING_SPIRAL")
  local isPincerPrep = ((e.isWingPrepping and e.currentSkill == "PINCER_SHOT") or (isWindup and e.currentSkill == "PINCER_SHOT"))
  local isRepulsionWindup = (isWindup and e.currentSkill == "REPULSION")
  local wbFrac = clamp01((e.wingBurstTimer or 0) / 20)
  local isWingBurst = wbFrac > 0.01
  local isCleaveWindup = (isWindup and e.currentSkill == "CLEAVE")
  local isCleaveActive = isCleaveWindup or e.isCleaving
  local isCleaveFollowThrough = (e.isCleaving == true and st == "RECOVERY")
  local isPureVuln = isVuln and not isCleaveActive
  local cp = e.cleaveProgress or 0
  local vulnBlend = isPureVuln and 1.0 or (isCleaveFollowThrough and (1 - clamp01(cp * 2.1)) or 0.0)
  local isMorphing = (pc ~= nil and morph > 0.01 and morph < 0.99)
  local isEnrageTrans = (st == "ENRAGE_TRANSITION")
  local etp = isEnrageTrans and (e.enrageTransitionProgress or clamp01(1 - max(0, e.actionTimer or 0) / max(1, e.enrageTransitionDuration or 55))) or 0
  local mEnv = isMorphing and sin(morph * PI) or 0
  local roarEnv = isEnrageTrans and sin(clamp01(etp / 0.78) * PI) or 0
  local etFade = isEnrageTrans and (1 - etp) or 0

  local isMistWindup = (st == "WINDUP" and e.currentSkill == "MIST_DASH")
  local isMistPivot  = (st == "MIST_DASH_PAUSE" or e.mistState == "PIVOT")
  local isMistBrake  = (st == "MIST_BRAKE")
  local useMistOpts  = isMistWindup or isMistPivot or isMistBrake
  local wp = isMistWindup and ((e.mistWindupProgress ~= nil) and max(0, min(1, e.mistWindupProgress)) or max(0, min(1, 1 - (e.actionTimer or 0) / max(1, e.mistWindupDuration or 32)))) or 0
  local pp = isMistPivot and ((e.mistPauseProgress ~= nil) and max(0, min(1, e.mistPauseProgress)) or max(0, min(1, 1 - (e.actionTimer or 0) / max(1, e.mistPauseDuration or 16)))) or 0
  local bp = isMistBrake and ((e.mistBrakeProgress ~= nil) and max(0, min(1, e.mistBrakeProgress)) or max(0, min(1, 1 - (e.actionTimer or 0) / max(1, e.mistBrakeDuration or 20)))) or 0

  local vulnBob = 13 + sin(fc * 0.08) * 1.6
  local bob = isPureVuln and vulnBob
    or (isVuln and isCleaveFollowThrough and ((e.floatBob or 0) * 0.5 + vulnBob * vulnBlend) or (e.floatBob or 0))
  if isChanneling and not useMistOpts then
    bob = bob - 6 + sin(fc * 0.16) * 2.5
  elseif isMorphing and not useMistOpts then
    bob = bob - 10 * mEnv
  elseif isEnrageTrans and not useMistOpts then
    bob = bob - 7 * roarEnv
  end
  local bodyDim = isVuln and not (isCleaveFollowThrough and cp > 0.30)

  -- World-local back transition FX (BEFORE facing scale; skipped in shadow pass)
  if not isShadowPass then
    if isMistWindup then
      vampireMistDashRenderer.drawWindupMist(e, fc, wp, isEnraged)
    elseif isMistPivot then
      vampireMistDashRenderer.drawPivotFx(e, fc, pp, isEnraged)
    elseif isMistBrake then
      vampireMistDashRenderer.drawBrakeBackFx(e, fc, bp, isEnraged)
    end
  end

  vg.push()
  vg.scale(e.facing or 1, 1)

  -- Transition body choreography variables (zero-pop continuity)
  local capeOpen = 1.0
  local wingOpts, capeOpts, armorOpts, headOpts = nil, nil, nil, nil
  local reform, snap = 1.0, 0.0
  OPTS_WING.dim = false; OPTS_WING.veinGlow = 0; OPTS_WING.droopY = 0
  OPTS_CAPE.dim = false; OPTS_CAPE.capeOpen = 1.0; OPTS_CAPE.hideOrbitBats = false
  OPTS_ARMOR.dim = false; OPTS_ARMOR.heartGlow = 1.0; OPTS_ARMOR.heartPulse = 0; OPTS_ARMOR.trimGlow = 0
  OPTS_HEAD.dim = false; OPTS_HEAD.headTilt = 0; OPTS_HEAD.eyeLit = 1.0; OPTS_HEAD.eyeFlare = 0; OPTS_HEAD.fangDrop = 0; OPTS_HEAD.rubyFlare = 0
  OPTS_ARMS.dim = false; OPTS_ARMS.spread = nil; OPTS_ARMS.reach = nil; OPTS_ARMS.liftY = nil
  OPTS_ARMS.rightLiftY = 0; OPTS_ARMS.rightReachX = 0; OPTS_ARMS.clawGlow = 0
  OPTS_ARMS.reveal = 0; OPTS_ARMS.leftReveal = 0; OPTS_ARMS.rightReveal = 0
  OPTS_ARMS.rightGrip = nil; OPTS_ARMS.cleaveProg = 0
  if useMistOpts then

    if isMistWindup then
      capeOpen = 1 - 0.78 * wp
      OPTS_WING.veinGlow = 0.35 + 0.65 * wp
      OPTS_CAPE.capeOpen = capeOpen
      OPTS_CAPE.hideOrbitBats = true
      OPTS_ARMOR.heartPulse = 1.8 * wp
      OPTS_ARMOR.trimGlow = 0.65 * wp
      OPTS_HEAD.headTilt = 0.14 * wp
      OPTS_HEAD.eyeFlare = 0.70 + 1.10 * wp
      OPTS_HEAD.fangDrop = 2.0 * wp
      OPTS_HEAD.rubyFlare = 0.80 * wp
      OPTS_ARMS.spread = -0.45 * wp
      OPTS_ARMS.reach = -8 * wp
      OPTS_ARMS.liftY = 4 * wp
      OPTS_ARMS.clawGlow = 0
      vg.translate(-6 * wp, 0)
      if wp > 0.85 then
        local pre = (wp - 0.85) / 0.15
        vg.scale(1.0 + 0.14 * pre, 1.0 - 0.06 * pre)
        vg.mulAlpha(1.0 - 0.16 * pre)
      end
    elseif isMistPivot then
      local sWave = sin(pp * PI)
      capeOpen = 0.30 + 0.18 * sWave
      OPTS_WING.veinGlow = 0.72
      OPTS_CAPE.capeOpen = capeOpen
      OPTS_CAPE.hideOrbitBats = true
      OPTS_ARMOR.heartPulse = 2.0
      OPTS_ARMOR.trimGlow = 0.75
      OPTS_HEAD.headTilt = 0.16
      OPTS_HEAD.eyeFlare = 1.45
      OPTS_HEAD.rubyFlare = 1.0
      OPTS_HEAD.fangDrop = 1.6
      OPTS_ARMS.spread = -0.25
      OPTS_ARMS.reach = -4
      OPTS_ARMS.clawGlow = 0
      vg.mulAlpha(0.62 + 0.24 * sWave)
    elseif isMistBrake then
      reform = min(1, bp / 0.68); reform = reform * reform * (3 - 2 * reform)
      snap = max(0, (bp - 0.58) / 0.42); snap = snap * snap * (3 - 2 * snap)
      capeOpen = 0.18 + 0.56 * reform + 0.26 * snap
      OPTS_WING.veinGlow = 0.45 + 0.55 * snap
      OPTS_CAPE.capeOpen = capeOpen
      OPTS_CAPE.hideOrbitBats = reform < 0.75
      OPTS_ARMOR.heartPulse = 2.6 * snap
      OPTS_ARMOR.trimGlow = 0.90 * snap
      OPTS_HEAD.headTilt = 0.12 * (1 - reform) - 0.10 * snap
      OPTS_HEAD.eyeFlare = 0.85 + 1.25 * snap
      OPTS_HEAD.fangDrop = 2.6 * snap
      OPTS_HEAD.rubyFlare = 0.90 * snap
      OPTS_ARMS.spread = -0.35 * (1 - snap) + 0.95 * snap
      OPTS_ARMS.reach = -6 * (1 - snap) + 14 * snap
      OPTS_ARMS.liftY = 4 * (1 - snap) - 10 * snap
      OPTS_ARMS.clawGlow = 0
      OPTS_ARMS.reveal = snap
      OPTS_ARMS.leftReveal = snap
      OPTS_ARMS.rightReveal = snap
      vg.scale(0.86 + 0.14 * reform, 0.92 + 0.08 * reform)
      vg.mulAlpha(0.48 + 0.52 * reform)
    end
    wingOpts, capeOpts, armorOpts, headOpts = OPTS_WING, OPTS_CAPE, OPTS_ARMOR, OPTS_HEAD
  elseif isCleaveActive then
    local cleaveRev = isCleaveFollowThrough and clamp01(cp * 2.1) or 1.0
    local cReach = (isWindup and 15 or 0) + (e.armSpread or 0) * 12
    local cLiftY = (e.armSpread or 0) * -8
    OPTS_ARMS.dim = (not isCleaveFollowThrough) and bodyDim or false
    OPTS_ARMS.reach = cReach
    OPTS_ARMS.liftY = cLiftY
    OPTS_ARMS.leftReveal = 0.0
    OPTS_ARMS.rightReveal = cleaveRev
    OPTS_ARMS.rightGrip = "SCYTHE"
    OPTS_ARMS.cleaveProg = cp
    OPTS_ARMS.clawGlow = 0.0
    local _, _, gx, gy = computeScytheGrip(bob, cleaveRev, cReach, cLiftY, 0, 0, cp)
    OPTS_SCYTHE.progress = cp
    OPTS_SCYTHE.alpha = isCleaveFollowThrough and clamp01(cp * 2.1) or 1.0
    OPTS_SCYTHE.rotOffset = 0
    OPTS_SCYTHE.scaleMult = 1.0
    OPTS_SCYTHE.gripX = gx
    OPTS_SCYTHE.gripY = gy
    OPTS_SCYTHE.drawGripFingers = (cleaveRev > 0.05)
    OPTS_SCYTHE.gripAlpha = min(1, cleaveRev * 1.35)
    OPTS_SCYTHE.isEnraged = isEnraged
    OPTS_SCYTHE.dim = false
    OPTS_SCYTHE.isCleaving = not not e.isCleaving
    OPTS_SCYTHE.isFollowThrough = isCleaveFollowThrough
    if isCleaveFollowThrough then
      OPTS_WING.droopY = 28 * vulnBlend
      OPTS_HEAD.headTilt = 0.16 * vulnBlend
      wingOpts, headOpts = OPTS_WING, OPTS_HEAD
    end
  elseif isPureVuln then
    capeOpen = 0.68
    OPTS_WING.dim = true; OPTS_WING.droopY = 28
    OPTS_CAPE.dim = true; OPTS_CAPE.capeOpen = capeOpen; OPTS_CAPE.hideOrbitBats = true
    OPTS_ARMOR.dim = true; OPTS_ARMOR.heartGlow = 0.14 + max(0, sin(fc * 0.16)) * 0.24
    OPTS_HEAD.dim = true; OPTS_HEAD.headTilt = 0.16 + sin(fc * 0.08 + 0.5) * 0.02
    OPTS_HEAD.eyeLit = (sin(fc * 0.22) > 0.58) and 0.28 or 0.0
    OPTS_ARMS.leftReveal = 0; OPTS_ARMS.rightReveal = 0
    wingOpts, capeOpts, armorOpts, headOpts = OPTS_WING, OPTS_CAPE, OPTS_ARMOR, OPTS_HEAD
  elseif isMorphing then
    OPTS_WING.dim = false; OPTS_WING.veinGlow = 0.95 * mEnv
    OPTS_ARMOR.dim = false; OPTS_ARMOR.heartGlow = 1.0; OPTS_ARMOR.heartPulse = 3.2 * mEnv; OPTS_ARMOR.trimGlow = 0.95 * mEnv
    OPTS_HEAD.dim = false; OPTS_HEAD.headTilt = -0.10 * mEnv; OPTS_HEAD.eyeLit = 1.0; OPTS_HEAD.eyeFlare = 1.6 * mEnv; OPTS_HEAD.fangDrop = 2.4 * mEnv; OPTS_HEAD.rubyFlare = 1.2 * mEnv
    OPTS_ARMS.leftReveal = mEnv
    OPTS_ARMS.rightReveal = mEnv
    OPTS_ARMS.spread = 0.65 * mEnv
    OPTS_ARMS.liftY = -10 * mEnv
    OPTS_ARMS.clawGlow = 0.75 * mEnv
    wingOpts, armorOpts, headOpts = OPTS_WING, OPTS_ARMOR, OPTS_HEAD
  elseif isEnrageTrans then
    OPTS_WING.dim = false; OPTS_WING.veinGlow = 0.90 * etFade
    OPTS_ARMOR.dim = false; OPTS_ARMOR.heartGlow = 1.0; OPTS_ARMOR.heartPulse = 2.8 * etFade; OPTS_ARMOR.trimGlow = 0.85 * etFade
    OPTS_HEAD.dim = false; OPTS_HEAD.headTilt = -0.10 * roarEnv; OPTS_HEAD.eyeLit = 1.0; OPTS_HEAD.eyeFlare = 1.8 * etFade; OPTS_HEAD.fangDrop = 2.6 * roarEnv; OPTS_HEAD.rubyFlare = 1.1 * etFade
    OPTS_ARMS.leftReveal = roarEnv
    OPTS_ARMS.rightReveal = roarEnv
    OPTS_ARMS.spread = 0.85 * roarEnv
    OPTS_ARMS.liftY = -6 * roarEnv
    OPTS_ARMS.clawGlow = 0.65 * roarEnv
    wingOpts, armorOpts, headOpts = OPTS_WING, OPTS_ARMOR, OPTS_HEAD
  elseif isChanneling then
    OPTS_WING.veinGlow = 0.72
    OPTS_ARMOR.heartPulse = 1.8; OPTS_ARMOR.trimGlow = 0.72
    OPTS_HEAD.headTilt = -0.07; OPTS_HEAD.eyeFlare = 0.95; OPTS_HEAD.rubyFlare = 0.85
    OPTS_ARMS.leftReveal = 1.0; OPTS_ARMS.rightReveal = 1.0
    OPTS_ARMS.spread = 0.85; OPTS_ARMS.reach = 15
    OPTS_ARMS.liftY = -12 + sin(fc * 0.18) * 3; OPTS_ARMS.clawGlow = 0.70
    wingOpts, armorOpts, headOpts = OPTS_WING, OPTS_ARMOR, OPTS_HEAD
  elseif isPincerPrep then
    OPTS_WING.veinGlow = 0.85
    OPTS_ARMOR.heartPulse = 1.6; OPTS_ARMOR.trimGlow = 0.65
    OPTS_HEAD.headTilt = -0.05; OPTS_HEAD.eyeFlare = 0.85; OPTS_HEAD.rubyFlare = 0.70
    OPTS_ARMS.leftReveal = 1.0; OPTS_ARMS.rightReveal = 1.0
    OPTS_ARMS.spread = 0.75; OPTS_ARMS.reach = 13
    OPTS_ARMS.liftY = -14 - sin(fc * 0.25) * 3; OPTS_ARMS.clawGlow = 0.85
    wingOpts, armorOpts, headOpts = OPTS_WING, OPTS_ARMOR, OPTS_HEAD
  elseif isWindup and e.currentSkill == "SWARM" then
    OPTS_WING.veinGlow = 0.55; OPTS_ARMOR.heartPulse = 1.2; OPTS_HEAD.eyeFlare = 0.70
    OPTS_ARMS.leftReveal = 1.0; OPTS_ARMS.rightReveal = 1.0
    OPTS_ARMS.spread = 0.55; OPTS_ARMS.reach = 18
    OPTS_ARMS.liftY = -6 + sin(fc * 0.28) * 3; OPTS_ARMS.clawGlow = 0.80
    wingOpts, armorOpts, headOpts = OPTS_WING, OPTS_ARMOR, OPTS_HEAD
  elseif isWindup and e.currentSkill == "CRIMSON_CAGE" then
    OPTS_WING.veinGlow = 0.68; OPTS_ARMOR.heartPulse = 1.6; OPTS_ARMOR.trimGlow = 0.75
    OPTS_HEAD.headTilt = -0.09; OPTS_HEAD.eyeFlare = 0.95; OPTS_HEAD.rubyFlare = 0.80
    OPTS_ARMS.leftReveal = 1.0; OPTS_ARMS.rightReveal = 1.0
    OPTS_ARMS.spread = 0.90; OPTS_ARMS.reach = 15
    OPTS_ARMS.liftY = -24 - sin(fc * 0.22) * 3; OPTS_ARMS.clawGlow = 0.90
    wingOpts, armorOpts, headOpts = OPTS_WING, OPTS_ARMOR, OPTS_HEAD
  elseif isWindup and e.currentSkill == "BLOOD_BURST" then
    OPTS_WING.veinGlow = 0.88; OPTS_ARMOR.heartPulse = 2.2; OPTS_ARMOR.trimGlow = 0.85
    OPTS_HEAD.headTilt = 0.10; OPTS_HEAD.eyeFlare = 1.25; OPTS_HEAD.fangDrop = 1.8
    OPTS_ARMS.leftReveal = 1.0; OPTS_ARMS.rightReveal = 1.0
    OPTS_ARMS.spread = 0.65; OPTS_ARMS.reach = 15
    OPTS_ARMS.liftY = 12 + sin(fc * 0.32) * 2.5; OPTS_ARMS.clawGlow = 1.0
    wingOpts, armorOpts, headOpts = OPTS_WING, OPTS_ARMOR, OPTS_HEAD
  elseif isWindup and e.currentSkill == "SPIRAL_BARRAGE" then
    OPTS_WING.veinGlow = 0.45; OPTS_ARMOR.heartPulse = 1.0; OPTS_HEAD.eyeFlare = 0.65
    OPTS_ARMS.leftReveal = 1.0; OPTS_ARMS.rightReveal = 1.0
    OPTS_ARMS.spread = 0.65; OPTS_ARMS.reach = 13
    OPTS_ARMS.liftY = -10; OPTS_ARMS.clawGlow = 0.55
    wingOpts, armorOpts, headOpts = OPTS_WING, OPTS_ARMOR, OPTS_HEAD
  elseif isRepulsionWindup then
    capeOpen = 0.56
    OPTS_WING.veinGlow = 0.78
    OPTS_CAPE.capeOpen = capeOpen; OPTS_CAPE.hideOrbitBats = true
    OPTS_ARMOR.heartPulse = 2.4; OPTS_ARMOR.trimGlow = 0.80
    OPTS_HEAD.headTilt = 0.12; OPTS_HEAD.eyeFlare = 1.10; OPTS_HEAD.rubyFlare = 0.90; OPTS_HEAD.fangDrop = 1.4
    OPTS_ARMS.leftReveal = 0; OPTS_ARMS.rightReveal = 0
    wingOpts, capeOpts, armorOpts, headOpts = OPTS_WING, OPTS_CAPE, OPTS_ARMOR, OPTS_HEAD
  elseif isWingBurst then
    OPTS_WING.veinGlow = 0.95 * wbFrac
    OPTS_ARMOR.heartPulse = 2.6 * wbFrac; OPTS_ARMOR.trimGlow = 0.90 * wbFrac
    OPTS_HEAD.headTilt = -0.10 * wbFrac; OPTS_HEAD.eyeFlare = 1.5 * wbFrac; OPTS_HEAD.fangDrop = 2.4 * wbFrac; OPTS_HEAD.rubyFlare = 1.0 * wbFrac
    OPTS_ARMS.leftReveal = wbFrac; OPTS_ARMS.rightReveal = wbFrac
    OPTS_ARMS.spread = 0.95 * wbFrac; OPTS_ARMS.reach = 16 * wbFrac
    OPTS_ARMS.liftY = -10 * wbFrac; OPTS_ARMS.clawGlow = 0.45 * wbFrac
    wingOpts, armorOpts, headOpts = OPTS_WING, OPTS_ARMOR, OPTS_HEAD
  end
  local armsOpts = OPTS_ARMS

  -- 1. Ground miasma / contact shadow or Vulnerability Glyph
  if isVuln then
    drawVulnerabilityGliph(e, fc)
  elseif not isMistPivot then
    drawGroundMistAndShadow(R, bob, fc, isEnraged, nil)

    -- Three deterministic diamond embers rising smoothly along cloak/wings in Phase 2
    if isEnraged then
      for k = 0, 2 do
        local ph = (fc * 0.018 + k * 0.333) % 1.0
        local ex = ((k - 1) * 28) + sin(fc * 0.07 + k * 2.4) * 9
        local ey = 36 - ph * 64 + bob
        local dr = (1 - ph * 0.55) * 2.6
        vg.setFillColor(1, k == 1 and 192 / 255 or 59 / 255, k == 1 and 92 / 255 or 96 / 255, (1 - ph) * 0.78)
        vg.beginPath()
        vg.moveTo(ex, ey - dr * 1.3); vg.lineTo(ex + dr * 0.85, ey)
        vg.lineTo(ex, ey + dr * 1.3); vg.lineTo(ex - dr * 0.85, ey)
        vg.closePath()
        vg.fill()
      end
    end
  end

  -- 2. Wing dynamics & Hexa-Alar metamorphosis
  local flapRate = isEnraged and (pc and (0.16 + 0.12 * morph) or 0.28) or 0.16
  local wingFlap = isVuln and (sin(fc * 0.08) * 2.0) or (sin(fc * flapRate) * 14)
  local enragedSpan = pc and (1.0 + 0.28 * morph) or 1.28
  local baseSpan = isEnraged and enragedSpan or 1.0
  local wingSpan = 1.0
  if isVuln then
    wingSpan = 0.66
  elseif isMistWindup then
    wingSpan = baseSpan * (1 - 0.46 * (wp * wp))
  elseif isMistPivot then
    wingSpan = baseSpan * (0.62 + 0.14 * sin(pp * PI))
  elseif isMistBrake then
    local targetOpen = baseSpan * (isEnraged and 1.32 or 1.48)
    local midSpan = baseSpan * 0.96
    if bp < 0.55 then
      wingSpan = 0.58 + (midSpan - 0.58) * reform
    else
      wingSpan = midSpan + (targetOpen - midSpan) * snap
    end
  elseif isWingBurst then
    wingSpan = max(baseSpan, baseSpan + (1.72 - baseSpan) * wbFrac)
  elseif isRepulsionWindup then
    wingSpan = 0.62
  elseif isEnrageTrans then
    wingSpan = baseSpan * (1.22 + 0.22 * roarEnv)
  elseif isChanneling then
    wingSpan = max(baseSpan * 1.38, 1.38)
  elseif isPincerPrep then
    wingSpan = max(baseSpan * 1.32, 1.35)
  elseif isEnraged then
    wingSpan = enragedSpan
  elseif e.currentSkill == "REPULSION" then
    wingSpan = 1.50
  elseif e.isWingPrepping then
    wingSpan = 1.35
  end
  if isCleaveWindup then
    wingSpan = max(wingSpan, baseSpan * (1.06 + cp * 0.14))
  elseif e.isCleaving then
    wingSpan = max(wingSpan, baseSpan * 1.24)
  end

  -- Dynamic torso lean around lower pivot (0, 12)
  local lean = e.animLean or 0
  if isPureVuln then
    lean = 0.14 + sin(fc * 0.08) * 0.015
  elseif isMorphing and not useMistOpts then
    lean = -0.13 * mEnv
  elseif isEnrageTrans and not useMistOpts then
    lean = -0.12 * etFade
  elseif isChanneling and not useMistOpts and (lean > -0.001 and lean < 0.001) then
    lean = -0.09
  elseif isWindup and e.currentSkill == "BLOOD_BURST" and not useMistOpts and lean < 0.05 then
    lean = 0.11
  elseif isWingBurst and not useMistOpts then
    lean = -0.14 * wbFrac
  elseif isRepulsionWindup and not useMistOpts and (lean > -0.001 and lean < 0.001) then
    lean = 0.08
  end
  if lean ~= 0 then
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

  if isWindup then
    vg.translate((random() - 0.5) * 2.5, (random() - 0.5) * 2.5)
  elseif isChanneling then
    vg.translate((random() - 0.5) * 1.4, (random() - 0.5) * 1.4)
  end

  -- Secondary lower wings (P2 Hexa-Alar)
  local secWingScale = pc and min(1.0, morph * 1.35) or (isEnraged and 1.0 or 0)
  if isMistPivot then
    secWingScale = secWingScale * 0.58
  end
  if secWingScale > 0.01 and not isVuln then
    drawSecondaryWings(wingFlap, wingSpan * secWingScale, fc)
  end

  -- Arterial metamorphosis & wing-sprouting FX during morph / ENRAGE_TRANSITION
  if isMorphing then
    drawEnrageMorphFx(bob, fc, mEnv, morph)
  elseif isEnrageTrans then
    drawEnrageMorphFx(bob, fc, etFade, etp)
  end

  -- Primary bat wings
  drawSingleWing(-1, wingFlap, wingSpan, isVuln, isEnraged, fc, wingOpts)
  drawSingleWing(1, wingFlap, wingSpan, isVuln, isEnraged, fc, wingOpts)

  -- PINCER_SHOT arterial charges anchored to exact wing elbow joints
  if isPincerPrep then
    local pincerYLift = (isEnraged and not bodyDim) and (-9 * wingSpan) or 0
    drawPincerWingCharge(-1, wingSpan, wingFlap, pincerYLift, fc, isEnraged)
    drawPincerWingCharge(1, wingSpan, wingFlap, pincerYLift, fc, isEnraged)
  end

  -- REPULSION contracting suction vortex
  if isRepulsionWindup then
    drawRepulsionWindupFx(bob, fc, isEnraged)
  end

  -- 3. Layered body draw order
  drawFluidCape(bob, fc, isVuln, isEnraged, capeOpts)
  drawGothicArmor(bob, fc, isVuln, isEnraged, armorOpts)
  drawAristocraticJabot(bob, fc, isVuln, isEnraged, headOpts)
  if capeOpen < 0.98 then
    drawCocoonFrontWrap(bob, fc, capeOpen, bodyDim)
  end
  if isChanneling then
    drawSpiralRosette(bob, fc, isEnraged)
  end
  drawHeadAndFace(bob, fc, isVuln, isEnraged, headOpts)
  drawClawsAndArms(bob, fc, isVuln, isEnraged, isWindup, isChanneling, e, armsOpts)
  if isWingBurst then
    drawRepulsionBurstFx(bob, fc, wbFrac, isEnraged)
  end
  if isWindup and (e.currentSkill == "SWARM" or e.currentSkill == "CRIMSON_CAGE" or e.currentSkill == "BLOOD_BURST") then
    drawCastSpellCue(e.currentSkill, bob, fc, isEnraged)
  end

  -- 4. Crystallized Blood Scythe on CLEAVE
  if isCleaveActive then
    drawBloodScythe(e, bob, fc, OPTS_SCYTHE)
  end

  vg.pop()

  -- World-local front transition FX (AFTER closing body facing/alpha transform; skipped in shadow pass)
  if not isShadowPass then
    if isMistBrake then
      vampireMistDashRenderer.drawBrakeFrontFx(e, fc, bp, isEnraged)
    end
    if (e.mistBrakeBurstTimer or 0) > 0 then
      vampireMistDashRenderer.drawDaggerBurstFx(e, fc, min(1, (e.mistBrakeBurstTimer or 0) / 14), isEnraged)
    end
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
  computeScytheGrip = computeScytheGrip,
  drawArticulatedBat = drawArticulatedBat,
  drawBatShape = drawBatShape,
  drawVulnerabilityGliph = drawVulnerabilityGliph,
  drawSpiralRosette = drawSpiralRosette,
  drawPincerWingCharge = drawPincerWingCharge,
  drawCastSpellCue = drawCastSpellCue,
  drawTeleportDeparture = drawTeleportDeparture,
  drawRepulsionWindupFx = drawRepulsionWindupFx,
  drawRepulsionBurstFx = drawRepulsionBurstFx,
}

function M.getParts()
  return M.PARTS
end

vampireLordIntro.bindParts(M.PARTS)
vampireMistDashRenderer.bindParts(M.PARTS)

return M
