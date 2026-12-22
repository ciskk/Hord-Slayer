-- Ignis (MAGE) procedural GPU vector renderer.
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local ignisUlt = require("src.render.ignisUlt")

local math_sin = math.sin
local math_cos = math.cos
local math_atan2 = math.atan2
local math_abs = math.abs
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local volcanicFoldStops = vg.compileStops({
  { 0.0, "#0c0b13" },
  { 0.3, "#513344" },
  { 0.48, "#8f5b56" },
  { 0.62, "#251b2c" },
  { 1.0, "#100d19" }
})
local stormHaloStops = vg.compileStops({
  { 0.0, "#fff1b89c" },
  { 0.4, "#ff922855" },
  { 1.0, "#e54b1600" }
})
local stormHaloGrad = vg.radialGradientCompiled(0, -1, 0.5, 0, -1, 8, stormHaloStops)
local volcanicFoldGrad = vg.linearGradientCompiled(0, 0, 10, 10, volcanicFoldStops)

local function drawVolcanicCloth(clipFn, x, y, width, height, wave, detailed)
  if not detailed then
    -- Fast gameplay path (scale=1): skips expensive MSAA stencil vg.clip & concave triangulations
    volcanicFoldGrad.x0, volcanicFoldGrad.y0 = x, y
    volcanicFoldGrad.x1, volcanicFoldGrad.y1 = x + width, y + height * 0.15
    vg.setFillGradient(volcanicFoldGrad)
    local insetX = x + width * 0.18
    local spanW = width * 0.64
    for i = 0, 2 do
      local fx = insetX + i * (spanW * 0.42)
      vg.beginPath()
      vg.moveTo(fx, y + 1.5)
      vg.lineTo(fx + wave * 0.55 - 1.2, y + height - 3.5)
      vg.lineTo(fx + wave * 0.55 + 1.4, y + height - 3.5)
      vg.lineTo(fx + 1.4, y + 1.5)
      vg.closePath()
      vg.fill()
    end
    vg.setFillGradient(nil)
    vg.setStrokeColor("#bd825a")
    vg.setLineWidth(0.5)
    vg.beginPath()
    for i = 0, 4 do
      local sx = insetX + i * (spanW * 0.24)
      vg.moveTo(sx, y + height - 4.5 + (i % 2) * 0.5)
      vg.lineTo(sx + 0.9, y + height - 4.0 + (i % 2) * 0.5)
    end
    vg.stroke()
    return
  end

  local function maskFn()
    clipFn()
    vg.fill()
  end
  vg.clip(maskFn, function()
    volcanicFoldGrad.x0, volcanicFoldGrad.y0 = x, y
    volcanicFoldGrad.x1, volcanicFoldGrad.y1 = x + width, y + height * 0.15
    vg.setFillGradient(volcanicFoldGrad)
    for i = 0, 3 do
      local fx = x + i * width / 4
      vg.beginPath()
      vg.moveTo(fx, y)
      vg.bezierCurveTo(fx - 1, y + height * 0.4, fx + wave - 3, y + height * 0.7, fx + wave - 2, y + height)
      vg.lineTo(fx + wave + 2.5, y + height)
      vg.quadraticCurveTo(fx + 3, y + height * 0.5, fx + 1, y)
      vg.fill()
    end

    -- Scorched hem with broken copper stitches and ash grains
    vg.setFillColor("#140f18")
    vg.beginPath()
    vg.moveTo(x - 5, y + height - 2)
    for i = 0, 10 do
      vg.lineTo(x + i * width / 10, y + height - 2 - (i % 3) * 0.8)
    end
    vg.lineTo(x + width + 5, y + height + 5)
    vg.lineTo(x - 5, y + height + 5)
    vg.fill()

    vg.setStrokeColor("#bd825a")
    vg.setLineWidth(detailed and 0.35 or 0.5)
    vg.beginPath()
    for i = 0, 6 do
      local sx = x + i * width / 7
      vg.moveTo(sx, y + height - 4 + (i % 2) * 0.6)
      vg.lineTo(sx + 0.8, y + height - 3.5 + (i % 2) * 0.6)
    end
    vg.stroke()

    if detailed then
      vg.setStrokeColor("#daa17b33")
      vg.setLineWidth(0.22)
      vg.beginPath()
      for i = 0, 15 do
        local ty = y + i * height / 16
        vg.moveTo(x, ty)
        vg.lineTo(x + width, ty + 1.5)
      end
      vg.stroke()
      vg.setFillColor("#bc947066")
      for i = 0, 21 do
        vg.fillRect(x + ((i * 7.31) % width), y + ((i * 3.17) % height), 0.35, 0.55)
      end
    end
  end)
end

local function drawStormCore(y, t, casting, corona, core)
  vg.push()
  vg.translate(0, y)
  local pulse = 1 + math_sin(t * 0.13) * 0.08 + math_sin(t * 0.31) * 0.04
  vg.scale(pulse, pulse)
  local rHalo = casting and 11 or 8
  stormHaloGrad.r1 = rHalo
  vg.setFillGradient(stormHaloGrad)
  vg.fillCircle(0, -1, rHalo)
  vg.setFillGradient(nil)
  for i = 0, 2 do
    local sway = math_sin(t * 0.17 + i * 2.1) * 2 + math_sin(t * 0.29 + i) * 0.7
    ignisUlt.drawIgnisFlame((i - 1) * 2.2, 2, 2.5, (casting and 11 or 8) + math_sin(t * 0.21 + i) * 2, sway, i == 1 and corona or "#ce4432")
  end
  ignisUlt.drawIgnisFlame(0, 2, 2.2, 7, math_sin(t * 0.23), "#ffdf8c")
  ignisUlt.drawIgnisFlame(-0.2, 1, 1, 4.6, math_sin(t * 0.19) * 0.5, core)
  vg.setStrokeColor("#f4cb89")
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.ellipse(0, 0, 5.7, 2.3, -0.4 + math_sin(t * 0.035) * 0.25, 0.1, 5.6)
  vg.stroke()
  for i = 0, 2 do
    local p = ((t + i * 17) % 52) / 52
    vg.push()
    vg.mulAlpha(math_sin(p * math_pi))
    vg.setFillColor("#ffe3a3")
    vg.fillRect(math_sin(t * 0.08 + i * 2.4) * (3 + p * 3), -2 - p * 14, 0.7, 1.3)
    vg.pop()
  end
  vg.pop()
end

local function drawPyrosphere(orbX, orbY, tailLen, angle, sparkSeed, tFrame, orbGlow, flameMid, orbCore, radiusOuter, radiusMid, radiusFreq)
  vg.push()
  local tailTipX = orbX + math_cos(angle) * tailLen
  local tailTipY = orbY + math_sin(angle) * tailLen

  -- Crimson outer tail
  vg.setFillColor("rgba(231, 76, 60, 0.65)")
  vg.beginPath()
  vg.moveTo(orbX - 2.5, orbY)
  vg.quadraticCurveTo(orbX + math_cos(angle) * (tailLen * 0.5), orbY + math_sin(angle) * (tailLen * 0.5), tailTipX, tailTipY)
  vg.quadraticCurveTo(orbX, orbY + 2.5, orbX + 2.5, orbY)
  vg.closePath()
  vg.fill()

  -- Gold inner tail
  vg.setFillColor("rgba(241, 196, 15, 0.85)")
  vg.beginPath()
  vg.moveTo(orbX - 1.4, orbY)
  vg.quadraticCurveTo(orbX + math_cos(angle) * (tailLen * 0.4), orbY + math_sin(angle) * (tailLen * 0.4), tailTipX * 0.7 + orbX * 0.3, tailTipY * 0.7 + orbY * 0.3)
  vg.quadraticCurveTo(orbX, orbY + 1.4, orbX + 1.4, orbY)
  vg.closePath()
  vg.fill()

  -- Spark
  local sparkProg = (((tFrame + sparkSeed) * 0.4) % 6) / 6
  local sparkX = tailTipX + math_cos(angle) * (sparkProg * 4) + math_sin(tFrame * 0.3 + (sparkSeed > 0 and 1 or 0)) * 1.2
  local sparkY = tailTipY + math_sin(angle) * (sparkProg * 4) - sparkProg * 3
  vg.setFillColor("#ffffff")
  vg.fillRect(sparkX, sparkY, 1.2, 1.2)

  -- Core
  vg.setFillColor(orbGlow)
  vg.fillCircle(orbX, orbY, radiusOuter + math_sin(tFrame * radiusFreq) * 0.8)
  vg.setFillColor(flameMid)
  vg.fillCircle(orbX, orbY, radiusMid)
  vg.setFillColor(orbCore)
  vg.fillCircle(orbX - 0.4, orbY - 0.4, 1.3)
  vg.pop()
end

function M.draw(charDef, state, opts)
  opts = opts or {}
  local bob = opts.bob or 0
  local legSwing = opts.legSwing or 0
  local capeWave = opts.capeWave or 0
  local tFrame = opts.tFrame or 0
  local isMoving = opts.isMoving or false
  local walkCycle = opts.walkCycle or 0
  local scale = opts.scale or 1
  local isCasting = opts.isCasting or false
  local isDashing = opts.isDashing or false

  state = state or {}
  local cCol = (charDef and charDef.color) or {}
  local robeBase = cCol.robe or "#19141e"
  local robeDark = cCol.robeDark or "#0f0c13"
  local robeHigh = cCol.robeHighlight or "#2e2436"
  local robeIn = cCol.robeInner or "#9b111e"
  local corsetCol = cCol.corset or "#2c111c"
  local goldTrim = cCol.trimGold or "#f1c40f"
  local goldLight = cCol.trimGoldLight or "#ffeaa7"
  local sashCol = cCol.sash or "#e67e22"
  local sashGold = cCol.sashGold or "#f39c12"
  local rubyCol = cCol.amuletRuby or "#ff4757"
  local rubyGlow = cCol.amuletGlow or "rgba(255, 71, 87, 0.6)"
  local skinCol = cCol.skin or "#fbe4d8"
  local skinShadow = cCol.skinShadow or "#e0b8a4"
  local hairDark = cCol.hairDark or "#781a0e"
  local hairMid = cCol.hairMid or "#c0392b"
  local hairLight = cCol.hairLight or "#e67e22"
  local hairHighlight = cCol.hairHighlight or "#f39c12"
  local flameRoot = cCol.flameRoot or "#b33939"
  local flameMid = cCol.flameMid or "#e67e22"
  local flameBright = cCol.flameBright or "#f1c40f"
  local flameTip = cCol.flameTip or "#ffffff"
  local orbCore = cCol.orbCore or "#ffffff"
  local orbGlow = cCol.orbGlow or "rgba(243, 156, 18, 0.65)"
  local staffWood = state.evolvedStaff and "#581c18" or (cCol.staffWood or "#1c1417")
  local staffGold = state.evolvedStaff and "#ff7675" or (cCol.staffGold or "#f1c40f")
  local coronaCol = state.evolvedStaff and "#e74c3c" or (cCol.staffCorona or "#f39c12")
  local isDetailed = scale >= 1.5
  local volcanicSilk = mat.skinGradient(-12, bob, 22, 10, robeDark, "#342337", "#674050")
  local copperMetal = mat.skinGradient(-6, -5 + bob, 14, 9, "#542936", "#a76240", "#efb978")

  -- Heat compression shell during Passo Igneo dash
  if isDashing then
    local vx = (state.ignisDashVx or 15.5) * (state.facing or 1)
    local vy = state.ignisDashVy or 0
    vg.push()
    vg.translate(0, bob)
    vg.rotate(math_atan2(vy, vx))
    vg.setFillColor("#ff6b2f33")
    vg.beginPath()
    vg.moveTo(10, -8)
    vg.quadraticCurveTo(-8, -11, -28, 0)
    vg.quadraticCurveTo(-8, 10, 10, 8)
    vg.quadraticCurveTo(17, 0, 10, -8)
    vg.fill()
    vg.setStrokeColor("#ffd399aa")
    vg.setLineWidth(0.8)
    vg.beginPath()
    vg.ellipse(6, 0, 7, 13, 0, -1.2, 1.2)
    vg.stroke()
    vg.pop()
  end

  -- 0. Posterior solar plasma orb (left pyrosphere)
  local orb1Y = -12 + bob + math_sin(tFrame * 0.08) * 2.8
  local orb1X = -13 + math_cos(tFrame * 0.07) * 2.0
  local o1TailLen = isDashing and 12 or (isMoving and 8 or 5)
  local o1Angle = isDashing and math_pi or (isMoving and (math_pi * 0.85) or (-math_pi * 0.5 + math_sin(tFrame * 0.15) * 0.35))
  drawPyrosphere(orb1X, orb1Y, o1TailLen, o1Angle, 0, tFrame, orbGlow, flameMid, orbCore, 4.4, 2.6, 0.2)

  -- 1. Imperial Phoenix mantle (double-layered obsidian & crimson cape)
  vg.setFillColor(robeIn)
  vg.beginPath()
  vg.moveTo(-4, -2 + bob)
  vg.lineTo(-16 - math_abs(capeWave * 1.2), 17 + bob)
  vg.lineTo(-9 - math_abs(capeWave * 0.7), 12 + bob)
  vg.lineTo(-13 - math_abs(capeWave * 1.1), 19 + bob)
  vg.lineTo(-2, 16 + bob)
  vg.lineTo(2, -2 + bob)
  vg.closePath()
  vg.fill()

  local function buildOuterCapePath()
    vg.beginPath()
    vg.moveTo(-4, -3 + bob)
    vg.lineTo(-14 - math_abs(capeWave * 1.0), 15 + bob)
    vg.lineTo(-8 - math_abs(capeWave * 0.6), 11 + bob)
    vg.lineTo(-11 - math_abs(capeWave * 0.9), 17 + bob)
    vg.lineTo(-1, 15 + bob)
    vg.lineTo(3, -3 + bob)
    vg.closePath()
  end

  vg.setFillGradient(volcanicSilk)
  buildOuterCapePath()
  vg.fill()

  drawVolcanicCloth(buildOuterCapePath, -15 - math_abs(capeWave), -3 + bob, 19 + math_abs(capeWave), 21, -math_abs(capeWave), isDetailed)

  vg.setStrokeColor(robeDark)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.moveTo(-3, -1 + bob)
  vg.lineTo(-7 - math_abs(capeWave * 0.7), 13 + bob)
  vg.stroke()

  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.3)
  vg.stroke()

  vg.setStrokeColor(goldLight)
  vg.setLineWidth(0.6)
  vg.beginPath()
  vg.moveTo(-13.5 - math_abs(capeWave * 1.0), 14.5 + bob)
  vg.lineTo(-8 - math_abs(capeWave * 0.6), 10.5 + bob)
  vg.lineTo(-10.5 - math_abs(capeWave * 0.9), 16.5 + bob)
  vg.stroke()

  local emberCapY = 16.5 + bob - ((tFrame * 0.25) % 4)
  vg.setFillColor(rubyCol)
  vg.fillRect(-11 - math_abs(capeWave * 0.9), 17 + bob, 1.4, 1.4)
  vg.setFillColor(flameBright)
  vg.fillRect(-11.5 - math_abs(capeWave * 0.9), emberCapY, 1.0, 1.0)

  for feather = 0, 2 do
    local fx = -11 + feather * 3.1 - math_abs(capeWave) * (1 - feather * 0.2)
    local fy = 13 + bob - feather * 0.6
    mat.skinPolygon({
      { fx - 1.5, fy - 7 },
      { fx + 1.6, fy - 6 },
      { fx + 1, fy },
      { fx - 0.5, fy + 3 },
      { fx - 2, fy - 0.5 }
    }, volcanicSilk, "#986748", 0.4)
    mat.skinLine({ { fx, fy - 5 }, { fx - 0.4, fy + 1.4 } }, "#c58c60", 0.4)
    if isDetailed then
      mat.skinSprig(fx - 0.3, fy + 0.5, 4.5, 0.07, "#a17256", false)
    end
  end

  -- 2. Dorsal Storm Staff holster (when not casting)
  if not isCasting then
    vg.push()
    vg.translate(-2, -3 + bob)
    vg.rotate(-0.52)

    vg.setFillColor(staffWood)
    vg.fillRect(-1.8, -14, 3.6, 38)
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(-1.8, -4)
    vg.lineTo(1.8, -1)
    vg.moveTo(-1.8, 6)
    vg.lineTo(1.8, 9)
    vg.moveTo(-1.8, 16)
    vg.lineTo(1.8, 19)
    vg.stroke()

    vg.setFillColor(staffGold)
    vg.fillRect(-2.4, 23, 4.8, 3.5)
    vg.setFillColor(goldLight)
    vg.fillRect(-1.2, 23.5, 2.4, 1.2)

    vg.setFillColor(staffGold)
    vg.beginPath()
    vg.moveTo(-5.5, -13)
    vg.lineTo(5.5, -13)
    vg.lineTo(4.5, -19)
    vg.lineTo(1.0, -15)
    vg.lineTo(0, -17)
    vg.lineTo(-1.0, -15)
    vg.lineTo(-4.5, -19)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor(goldLight)
    vg.setLineWidth(0.8)
    vg.stroke()

    drawStormCore(-19.5, tFrame, false, coronaCol, orbCore)
    vg.pop()
  end

  -- 3. Legs & arcane pointed battle boots
  local legLeftX = -5.5 - legSwing * 0.35
  local legRightX = 1.2 + legSwing * 0.35

  vg.setFillColor(robeDark)
  vg.fillRect(legLeftX, 6 + bob, 4.2, 7.5)
  vg.fillRect(legRightX, 6 + bob, 4.2, 7.5)

  vg.setFillColor("#1c1417")
  vg.fillRect(legLeftX - 0.8, 11 + bob, 5.4, 4.5)
  vg.fillRect(legRightX - 0.8, 11 + bob, 5.4, 4.5)

  vg.setFillColor(goldTrim)
  vg.fillRect(legLeftX - 0.5, 10.5 + bob, 4.8, 1.6)
  vg.fillRect(legRightX - 0.5, 10.5 + bob, 4.8, 1.6)
  vg.setFillColor(goldLight)
  vg.fillRect(legLeftX, 10.8 + bob, 2.0, 0.8)
  vg.fillRect(legRightX, 10.8 + bob, 2.0, 0.8)

  vg.setFillColor(goldTrim)
  vg.fillRect(legLeftX + 3.0, 13.8 + bob, 1.8, 1.4)
  vg.fillRect(legRightX + 3.0, 13.8 + bob, 1.8, 1.4)

  -- 4. Draped obsidian tunic, copper corset & solar silk obi
  local function buildTunicPath()
    vg.beginPath()
    vg.moveTo(-7.5, -5 + bob)
    vg.lineTo(7.5, -5 + bob)
    vg.lineTo(5.5, 8 + bob)
    vg.lineTo(-5.5, 8 + bob)
    vg.closePath()
  end

  vg.setFillGradient(volcanicSilk)
  buildTunicPath()
  vg.fill()

  drawVolcanicCloth(buildTunicPath, -7.5, -5 + bob, 15, 13, capeWave * 0.15, isDetailed)

  vg.setFillColor(robeDark)
  vg.beginPath()
  vg.moveTo(-7.5, -5 + bob)
  vg.lineTo(-5.0, -5 + bob)
  vg.lineTo(-4.0, 8 + bob)
  vg.lineTo(-5.5, 8 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(robeHigh)
  vg.fillRect(-2, -4 + bob, 4, 11)

  -- Tailored corset
  vg.setFillGradient(mat.skinGradient(-5, bob, 10, 0, "#1a1522", corsetCol, "#63414c"))
  vg.beginPath()
  vg.moveTo(-5.5, -4 + bob)
  vg.lineTo(5.5, -4 + bob)
  vg.lineTo(4.2, 5 + bob)
  vg.lineTo(-4.2, 5 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(0.9)
  vg.stroke()

  for _, side in ipairs({ -1, 1 }) do
    mat.skinPolygon({
      { side * 2, -3 + bob },
      { side * 4.6, -3 + bob },
      { side * 3.6, 3.8 + bob },
      { side * 2.1, 3.8 + bob }
    }, copperMetal, "#dfad70", 0.4)
    mat.skinPolygon({
      { side * 2.7, -2 + bob },
      { side * 3.7, -2 + bob },
      { side * 3, 2.7 + bob }
    }, "#231e2a")
    if isDetailed then
      mat.skinLine({
        { side * 3, -1.5 + bob },
        { side * 2.8, 0.4 + bob },
        { side * 3.2, 1 + bob }
      }, "#be7d55", 0.3)
    end
  end

  -- Magma Heart chest amulet
  local amuletPulse = math_sin(tFrame * 0.15) * 0.3 + 0.7
  vg.setFillColor(rubyGlow)
  vg.fillCircle(0, -1.0 + bob, 4.5 * amuletPulse)

  vg.setFillColor(goldTrim)
  vg.beginPath()
  vg.moveTo(0, -3.2 + bob)
  vg.lineTo(2.2, -1.0 + bob)
  vg.lineTo(0, 1.2 + bob)
  vg.lineTo(-2.2, -1.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(rubyCol)
  vg.beginPath()
  vg.moveTo(0, -2.5 + bob)
  vg.lineTo(1.5, -1.0 + bob)
  vg.lineTo(0, 0.5 + bob)
  vg.lineTo(-1.5, -1.0 + bob)
  vg.closePath()
  vg.fill()
  vg.setFillColor("#ffffff")
  vg.fillRect(-0.4, -1.6 + bob, 0.8, 0.8)

  mat.skinGem(0, -1 + bob, 1.65, "#a42b44", "#ffb66d", "#f3ca83")

  -- Split embroidered skirt panels below sash
  for _, side in ipairs({ -1, 1 }) do
    local sway = capeWave * 0.18
    local function buildPanelPath()
      vg.beginPath()
      vg.moveTo(side * 2.4, 5 + bob)
      vg.lineTo(side * 5.6, 5 + bob)
      vg.lineTo(side * 7 + sway, 12 + bob)
      vg.lineTo(side * 4.2 + sway, 15 + bob)
      vg.lineTo(side * 2.7, 10 + bob)
      vg.closePath()
    end
    vg.setFillGradient(volcanicSilk)
    buildPanelPath()
    vg.fill()
    vg.setStrokeColor("#b27a51")
    vg.setLineWidth(0.5)
    vg.stroke()

    drawVolcanicCloth(buildPanelPath, side < 0 and (-8 + sway) or 2, 5 + bob, 6, 10, sway, isDetailed)
    mat.skinSprig(side * 4.7 + sway, 12 + bob, 5, side * 0.2, "#d6a16a", isDetailed)
  end

  -- Solar silk obi & ritual ribbon
  vg.setFillColor(sashCol)
  vg.fillRect(-6, 4.5 + bob, 12, 3.2)

  vg.beginPath()
  vg.moveTo(-2.5, 6.5 + bob)
  vg.lineTo(1.5, 6.5 + bob)
  vg.lineTo(1.0, 14.5 + bob)
  vg.lineTo(-0.5, 16.0 + bob)
  vg.lineTo(-2.0, 14.5 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(sashGold)
  vg.fillRect(-1.4, 8.5 + bob, 1.8, 4.0)
  vg.fillRect(-2.0, 9.8 + bob, 3.0, 1.2)

  vg.setFillColor(goldTrim)
  vg.fillRect(-2.6, 4.0 + bob, 5.2, 4.0)
  vg.setFillColor(goldLight)
  vg.fillRect(-1.2, 4.8 + bob, 2.4, 2.4)
  vg.setFillColor(rubyCol)
  vg.fillRect(-0.6, 5.4 + bob, 1.2, 1.2)

  -- 5. Living flame hair mantle
  local flameSway = isMoving and (math_sin(walkCycle) * 3.5) or (math_sin(tFrame * 0.12) * 2.0)

  vg.setFillColor(flameRoot)
  vg.beginPath()
  vg.moveTo(-4, -10 + bob)
  vg.quadraticCurveTo(-11 - flameSway * 0.7, -6 + bob, -15 - math_abs(flameSway * 1.0), 0 + bob + flameSway)
  vg.quadraticCurveTo(-13 - flameSway * 0.4, 7 + bob, -17 - math_abs(flameSway * 1.1), 12 + bob + flameSway * 1.2)
  vg.quadraticCurveTo(-9 - flameSway * 0.3, 5 + bob, -3, -3 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(flameMid)
  vg.beginPath()
  vg.moveTo(-3.5, -9.5 + bob)
  vg.quadraticCurveTo(-9 - flameSway * 0.6, -5 + bob, -12 - math_abs(flameSway * 0.8), 1 + bob + flameSway * 0.8)
  vg.quadraticCurveTo(-10 - flameSway * 0.3, 8 + bob, -14 - math_abs(flameSway * 0.9), 10 + bob + flameSway)
  vg.quadraticCurveTo(-7 - flameSway * 0.2, 4 + bob, -2.5, -4 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(flameBright)
  vg.beginPath()
  vg.moveTo(-3, -9 + bob)
  vg.quadraticCurveTo(-7 - flameSway * 0.5, -3 + bob, -9 - math_abs(flameSway * 0.6), 3 + bob + flameSway * 0.6)
  vg.lineTo(-6, 2 + bob)
  vg.closePath()
  vg.fill()

  local fSparkY = 9 + bob - ((tFrame * 0.35) % 8)
  vg.setFillColor(flameTip)
  vg.fillRect(-15 - math_abs(flameSway * 1.0), 12 + bob + flameSway, 1.8, 1.8)
  vg.fillRect(-16 - math_abs(flameSway * 0.9), fSparkY, 1.2, 1.2)

  -- 6. Arcane fanned pauldrons
  vg.setFillColor(robeBase)
  vg.beginPath()
  vg.moveTo(-7, -5 + bob)
  vg.lineTo(-13, -2 + bob)
  vg.lineTo(-12, -8 + bob)
  vg.lineTo(-6, -6 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.2)
  vg.stroke()
  vg.setFillColor(goldLight)
  vg.fillRect(-11, -7 + bob, 3, 1)

  vg.setFillColor(robeBase)
  vg.beginPath()
  vg.moveTo(5.0, -3.5 + bob)
  vg.lineTo(13.0, -1.0 + bob)
  vg.lineTo(11.0, -6.5 + bob)
  vg.lineTo(4.5, -4.5 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.0)
  vg.stroke()
  vg.setFillColor(goldLight)
  vg.fillRect(7.5, -6.0 + bob, 3.0, 1.0)

  for _, side in ipairs({ -1, 1 }) do
    for plate = 0, 2 do
      local px = side * (6 + plate * 1.5)
      local py = -4 + bob + plate * 0.7
      mat.skinPolygon({
        { px - side * 1.4, py - 2 },
        { px + side * 1.2, py - 2.4 },
        { px + side * 2, py + 1.8 },
        { px, py + 0.8 }
      }, "#302530", "#c38b59", 0.5)
      if isDetailed then
        mat.skinLine({ { px, py - 1.3 }, { px + side * 0.7, py + 0.5 } }, "#f1c594", 0.3)
      end
    end
  end

  -- 7. High crimson collar & neck
  vg.setFillColor(robeIn)
  vg.beginPath()
  vg.moveTo(-4.5, -5.0 + bob)
  vg.lineTo(-6.5, -11.0 + bob)
  vg.lineTo(-3.5, -7.5 + bob)
  vg.lineTo(-2.0, -5.0 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(0.9)
  vg.stroke()

  vg.setFillColor(skinCol)
  vg.fillRect(-0.8, -6.8 + bob, 3.6, 2.2)
  vg.setFillColor(skinShadow)
  vg.fillRect(-0.8, -5.6 + bob, 3.6, 1.0)

  -- 8. Back flowing flame mane under collar
  vg.setFillColor(flameRoot)
  vg.beginPath()
  vg.moveTo(-2.5, -12.0 + bob)
  vg.quadraticCurveTo(-7.0 - flameSway * 0.5, -10.0 + bob, -11.0 - math_abs(flameSway * 0.8), -3.0 + bob + flameSway * 0.4)
  vg.quadraticCurveTo(-13.0 - flameSway * 0.4, 4.0 + bob, -15.0 - math_abs(flameSway * 1.0), 9.0 + bob + flameSway)
  vg.quadraticCurveTo(-8.0 - flameSway * 0.2, 5.0 + bob, -2.5, -2.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(flameMid)
  vg.beginPath()
  vg.moveTo(-2.0, -11.0 + bob)
  vg.quadraticCurveTo(-5.5 - flameSway * 0.4, -9.0 + bob, -9.0 - math_abs(flameSway * 0.6), -2.0 + bob + flameSway * 0.3)
  vg.quadraticCurveTo(-10.0 - flameSway * 0.3, 5.0 + bob, -12.5 - math_abs(flameSway * 0.8), 8.0 + bob + flameSway)
  vg.quadraticCurveTo(-6.5 - flameSway * 0.2, 4.0 + bob, -2.0, -3.0 + bob)
  vg.closePath()
  vg.fill()

  -- 9. Head, delicate sorceress face, solar eyes
  vg.setFillColor(skinCol)
  vg.fillCircle(0.6, -9.5 + bob, 5.6)

  vg.setFillColor(skinShadow)
  vg.beginPath()
  vg.arc(0.6, -9.5 + bob, 5.6, math_pi * 0.28, math_pi * 0.72)
  vg.fill()

  vg.setFillColor("rgba(231, 76, 60, 0.18)")
  vg.fillEllipse(3.2, -8.6 + bob, 1.5, 0.8, 0)

  -- Ear & ruby earring
  vg.setFillColor(skinCol)
  vg.fillEllipse(-2.5, -9.2 + bob, 1.2, 1.5, -0.15)
  vg.setFillColor(skinShadow)
  vg.fillEllipse(-2.3, -9.2 + bob, 0.6, 0.9, -0.15)

  vg.setFillColor(goldTrim)
  vg.fillRect(-2.8, -7.8 + bob, 1.0, 1.2)
  vg.setFillColor(rubyCol)
  vg.beginPath()
  vg.moveTo(-2.3, -6.6 + bob)
  vg.lineTo(-1.5, -5.5 + bob)
  vg.lineTo(-2.3, -4.4 + bob)
  vg.lineTo(-3.1, -5.5 + bob)
  vg.closePath()
  vg.fill()
  vg.setFillColor("#ffffff")
  vg.fillRect(-2.4, -5.8 + bob, 0.6, 0.6)

  -- Radiant almond eye
  vg.setFillColor("#ffffff")
  vg.fillEllipse(3.6, -9.8 + bob, 2.0, 1.5, -0.05)

  vg.setFillColor("#e67e22")
  vg.fillCircle(3.9, -9.8 + bob, 1.3)
  vg.setFillColor("#f1c40f")
  vg.fillCircle(4.1, -9.8 + bob, 0.75)

  vg.setStrokeColor("#140c0a")
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(1.6, -10.0 + bob)
  vg.quadraticCurveTo(3.6, -11.5 + bob, 5.8, -9.6 + bob)
  vg.stroke()

  vg.setFillColor("#ffffff")
  vg.fillRect(4.1, -10.4 + bob, 0.8, 0.8)
  vg.fillRect(3.2, -9.5 + bob, 0.4, 0.4)

  vg.setStrokeColor(hairDark)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.moveTo(1.8, -12.0 + bob)
  vg.quadraticCurveTo(3.6, -13.0 + bob, 5.5, -11.2 + bob)
  vg.stroke()

  vg.setFillColor("#d63031")
  vg.fillRect(3.2, -7.0 + bob, 1.8, 0.8)
  vg.setFillColor("#ff7675")
  vg.fillRect(3.8, -7.0 + bob, 0.7, 0.4)

  mat.skinPolygon({
    { 4.6, -9 + bob },
    { 5, -6.8 + bob },
    { 3.4, -5.5 + bob },
    { 2.8, -6 + bob }
  }, "#f7b77a66")

  -- 10. Voluminous crimson hair & bangs
  vg.setFillColor(hairDark)
  vg.beginPath()
  vg.arc(0.2, -11.5 + bob, 6.2, math_pi * 0.95, math_pi * 1.95)
  vg.fill()

  vg.setFillColor(hairMid)
  vg.beginPath()
  vg.moveTo(-4.2, -11.8 + bob)
  vg.quadraticCurveTo(-3.0, -8.0 + bob, -4.2, -5.0 + bob)
  vg.lineTo(-2.2, -5.0 + bob)
  vg.quadraticCurveTo(-1.2, -8.0 + bob, -2.5, -11.8 + bob)
  vg.closePath()
  vg.fill()

  vg.beginPath()
  vg.moveTo(-1.2, -14.8 + bob)
  vg.quadraticCurveTo(0.0, -13.2 + bob, 0.8, -12.4 + bob)
  vg.lineTo(1.5, -14.0 + bob)
  vg.closePath()
  vg.fill()

  vg.beginPath()
  vg.moveTo(1.2, -15.0 + bob)
  vg.quadraticCurveTo(2.2, -13.5 + bob, 2.8, -12.5 + bob)
  vg.quadraticCurveTo(3.2, -13.6 + bob, 3.8, -14.5 + bob)
  vg.closePath()
  vg.fill()

  mat.skinLine({ { 1.6, -14.5 + bob }, { 2.6, -12.8 + bob } }, hairLight, 0.8)
  vg.setFillColor(hairHighlight)
  vg.fillRect(2.0, -13.6 + bob, 0.8, 0.8)

  -- 11. Solar Sorceress Diadem
  vg.setFillColor(goldTrim)
  vg.beginPath()
  vg.moveTo(-0.5, -15.0 + bob)
  vg.lineTo(1.8, -16.8 + bob)
  vg.lineTo(4.0, -15.2 + bob)
  vg.lineTo(3.4, -14.4 + bob)
  vg.lineTo(1.8, -15.8 + bob)
  vg.lineTo(0.0, -14.4 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldLight)
  vg.setLineWidth(0.5)
  vg.stroke()

  vg.setFillColor(rubyCol)
  vg.beginPath()
  vg.moveTo(1.8, -17.2 + bob)
  vg.lineTo(2.5, -16.2 + bob)
  vg.lineTo(1.8, -15.2 + bob)
  vg.lineTo(1.1, -16.2 + bob)
  vg.closePath()
  vg.fill()
  vg.setFillColor("#ffffff")
  vg.fillRect(1.6, -16.6 + bob, 0.6, 0.6)

  if isDetailed then
    mat.skinGem(1, -15.5 + bob, 1.05, "#962a38", "#ffd08a", "#e4ad6b")
    for strand = 0, 2 do
      mat.skinLine({
        { -4 + strand * 1.4, -16 + bob },
        { -5 + strand * 1.3, -13.6 + bob },
        { -4.8 + strand * 1.2, -11.8 + bob }
      }, "#ed9b6888", 0.3)
    end
  end

  if not state.isDying then
    vg.push()
    for i = 0, 6 do
      local p = ((tFrame + i * 13.7) % 96) / 96
      vg.push()
      vg.mulAlpha(math_sin(p * math_pi) * 0.65)
      vg.setFillColor(i % 3 == 0 and "#ffe7b0" or "#f88b4b")
      local ex = math_sin(i * 2.4 + tFrame * 0.018) * (17 + (i % 3) * 3)
      vg.fillRect(ex + math_sin(p * 7 + i) * 2, 17 + bob - p * 49, 0.7 + (i % 2) * 0.3, 1.3)
      vg.pop()
    end
    vg.pop()
  end

  -- 12. Rear embers
  local fSparkY2 = 9 + bob - (((tFrame + 10) * 0.35) % 8)
  vg.setFillColor(flameTip)
  vg.fillRect(-14 - math_abs(flameSway * 1.0), 10 + bob + flameSway, 1.5, 1.5)
  vg.fillRect(-15 - math_abs(flameSway * 0.9), fSparkY2, 1.0, 1.0)

  -- 13. Anterior solar plasma orb (right pyrosphere)
  local orb2Y = -14 + bob + math_sin(tFrame * 0.08 + math_pi) * 2.8
  local orb2X = 13 + math_cos(tFrame * 0.07 + math_pi) * 2.0
  local o2TailLen = isDashing and 13 or (isMoving and 8.5 or 5.5)
  local o2Angle = isDashing and math_pi or (isMoving and (math_pi * 0.82) or (-math_pi * 0.5 + math_sin(tFrame * 0.15 + 2) * 0.35))
  drawPyrosphere(orb2X, orb2Y, o2TailLen, o2Angle, 12, tFrame, orbGlow, flameMid, orbCore, 4.6, 2.7, 0.22)

  -- 14. Arm, gauntlet & active casting pose vs relaxed rest pose
  if isCasting then
    vg.setFillColor(robeBase)
    vg.fillRect(2, -4 + bob, 8, 4.2)
    vg.setFillColor(goldTrim)
    vg.fillRect(8, -4.2 + bob, 2.2, 4.6)
    vg.setFillColor(skinCol)
    vg.fillRect(9.5, -3.8 + bob, 3.2, 3.4)

    vg.push()
    vg.translate(12, -2 + bob)
    vg.rotate(0.25)

    vg.setFillColor(staffWood)
    vg.fillRect(-1.6, -18, 3.2, 38)
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(-1.6, -10)
    vg.lineTo(1.6, -7)
    vg.moveTo(-1.6, 2)
    vg.lineTo(1.6, 5)
    vg.stroke()

    vg.setFillColor(staffGold)
    vg.fillRect(-2.4, -18, 4.8, 5.0)

    local cPulse = math_sin(tFrame * 0.23) * 0.8
    drawStormCore(-22, tFrame, true, coronaCol, orbCore)

    vg.setStrokeColor("rgba(255, 234, 167, 0.85)")
    vg.setLineWidth(1.4)
    vg.beginPath()
    vg.arc(6, -22, 6.0 + cPulse, -math_pi * 0.5, math_pi * 0.5)
    vg.stroke()

    vg.pop()
  else
    vg.setFillColor(robeBase)
    vg.fillRect(5, -2 + bob, 4.2, 7.5)
    vg.setFillColor(goldTrim)
    vg.fillRect(5, 2 + bob, 4.2, 2.4)
    vg.setFillColor(goldLight)
    vg.fillRect(5.5, 2.2 + bob, 2.0, 1.0)
    vg.setFillColor(skinCol)
    vg.fillRect(5.5, 4.4 + bob, 3.2, 2.8)

    local fTipY = 7.5 + bob + math_sin(tFrame * 0.2) * 1.0
    vg.setFillColor(flameBright)
    vg.fillRect(6.2, fTipY, 1.4, 1.4)
    vg.setFillColor("#ffffff")
    vg.fillRect(6.5, fTipY + 0.2, 0.8, 0.8)
  end
end

return M
