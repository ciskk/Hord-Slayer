-- Valéria (ALCHEMIST) procedural GPU vector renderer.
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local valeriaUlt = require("src.render.valeriaUlt")

local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

function M.draw(charDef, state, opts)
  opts = opts or {}
  state = state or {}

  local bob = opts.bob or 0
  local legSwing = opts.legSwing or 0
  local tFrame = opts.tFrame or 0
  local isMoving = opts.isMoving or false
  local walkCycle = opts.walkCycle or 0
  local scale = opts.scale or 1
  local isThrowing = opts.isThrowing or false
  local isAlchemistSkill = opts.isAlchemistSkill or false
  local alchemistSkillTimer = opts.alchemistSkillTimer or 0

  local cCol = (charDef and charDef.color) or {}
  local coatCol = cCol.coat or "#112920"
  local coatDark = cCol.coatDark or "#081611"
  local coatLight = cCol.coatLight or "#165b45"
  local coatHigh = cCol.coatHighlight or "#1d6f54"
  local trimGold = cCol.trimGold or "#f39c12"
  local brassCol = cCol.brass or "#d4a373"
  local brassBright = cCol.brassBright or "#f5cd79"
  local brassDark = cCol.brassDark or "#8a5d3b"
  local brassGlint = cCol.brassGlint or "#ffffff"
  local copperCol = cCol.copper or "#b87333"
  local copperLight = cCol.copperLight or "#d98845"
  local leatherCol = cCol.leather or "#2c1e18"
  local leatherDark = cCol.leatherDark or "#17100d"
  local leatherStitch = cCol.leatherStitch or "#4a3525"
  local hairBase = cCol.hair or "#3a134a"
  local hairMid = cCol.hairMid or "#6a258a"
  local hairHigh = cCol.hairHighlight or "#a55eea"
  local skinTone = cCol.skin or "#fae1cb"
  local skinShadow = cCol.skinShadow or "#e0b08a"
  local eyeCol = cCol.eyeGlow or "#00ffcc"
  local lensCol = cCol.lens or "#00ffcc"
  local acidBase = state.evolvedPotion and (cCol.acidEvolved or "#a29bfe") or (cCol.acid or "#9b59b6")
  local acidGlow = state.evolvedPotion and (cCol.acidEvolvedGlow or "#e056fd") or (cCol.acidGlow or "#d6a2e8")
  local reagentPurple = cCol.reagentPurple or "#8e44ad"
  local reagentAmber = cCol.reagentAmber or "#f39c12"

  local hairSway = isMoving and (math_sin(walkCycle) * 4.5) or (math_sin(tFrame * 0.08) * 1.8)
  local coatSway = isMoving and (math_sin(walkCycle * 1.1) * 3.5) or (math_sin(tFrame * 0.07) * 1.4)
  local isOvercharged = isAlchemistSkill or (alchemistSkillTimer > 0)
  local pressure = valeriaUlt.getValeriaPressure(alchemistSkillTimer, isAlchemistSkill)
  local isDetailed = scale >= 1.5
  local velvetMaterial = mat.skinGradient(-12, bob, 21, 10, coatDark, coatLight, "#508b71")
  local agedBrass = mat.skinGradient(-8, -5 + bob, 16, 8, brassDark, brassCol, "#e4c997")

  -- 0. Caustic Rim Light
  vg.push()
  vg.setStrokeColor(isOvercharged and "rgba(224, 86, 253, 0.65)" or "rgba(155, 89, 182, 0.40)")
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.moveTo(-6, 2 + bob)
  vg.lineTo(-14 - math_abs(coatSway * 1.0), 16 + bob)
  vg.lineTo(-8 - math_abs(coatSway * 0.5), 18 + bob)
  vg.stroke()
  vg.pop()

  -- 1. Volatile Reagent ULT ground seal + rear vapor
  if isOvercharged then
    valeriaUlt.drawValeriaSeal(tFrame, pressure, isDetailed)
    valeriaUlt.drawValeriaVapor(tFrame, bob, pressure, false, state.effectHeadroom)
  end

  -- 2. Posterior viridian tailcoat
  vg.setFillColor(coatDark)
  vg.beginPath()
  vg.moveTo(-5, 2 + bob)
  vg.lineTo(-14 - math_abs(coatSway * 1.0), 16 + bob)
  vg.lineTo(-8 - math_abs(coatSway * 0.5), 18 + bob)
  vg.lineTo(-2, 16 + bob)
  vg.lineTo(3, 2 + bob)
  vg.closePath()
  vg.fill()

  local function buildOuterCoatPath()
    vg.beginPath()
    vg.moveTo(-5, 1 + bob)
    vg.lineTo(-12 - math_abs(coatSway * 0.9), 15 + bob)
    vg.lineTo(-7 - math_abs(coatSway * 0.5), 17 + bob)
    vg.lineTo(-2, 15 + bob)
    vg.lineTo(3, 1 + bob)
    vg.closePath()
  end

  vg.setFillGradient(velvetMaterial)
  buildOuterCoatPath()
  vg.fill()

  valeriaUlt.drawValeriaReactiveCloth(function()
    buildOuterCoatPath()
    vg.fill()
  end, tFrame, pressure, isDetailed, bob, coatSway)

  vg.setFillColor(coatHigh)
  vg.beginPath()
  vg.moveTo(-4, 2 + bob)
  vg.lineTo(-10 - math_abs(coatSway * 0.8), 14 + bob)
  vg.lineTo(-6 - math_abs(coatSway * 0.4), 15 + bob)
  vg.lineTo(-2, 13 + bob)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(brassCol)
  vg.setLineWidth(1.3)
  vg.beginPath()
  vg.moveTo(-12 - math_abs(coatSway * 0.9), 15 + bob)
  vg.lineTo(-7 - math_abs(coatSway * 0.5), 17 + bob)
  vg.lineTo(-2, 15 + bob)
  vg.stroke()

  mat.skinSprig(-8 - math_abs(coatSway * 0.5), 14 + bob, 8, 0.24, "#c3b484", isDetailed)
  if isDetailed then
    mat.skinLine({
      { -11 - math_abs(coatSway * 0.8), 14 + bob },
      { -7 - math_abs(coatSway * 0.5), 16 + bob },
      { -3, 14 + bob }
    }, "#83b498", 0.3)
  end

  vg.setFillColor(brassGlint)
  vg.fillRect(-7.5 - math_abs(coatSway * 0.5), 16.5 + bob, 1.2, 1.2)

  -- 3. Dorsal Alembic Tank, Copper Coil & Manometer
  vg.push()
  vg.translate(-7.5, -2 + bob)

  vg.setFillColor(leatherDark)
  vg.fillRect(-2.2, -5.5, 4.4, 15.0)
  vg.setFillColor(brassCol)
  vg.fillRect(-1.8, -4.5, 1.0, 1.0)
  vg.fillRect(-1.8, 7.5, 1.0, 1.0)

  vg.setFillColor("rgba(12, 25, 20, 0.94)")
  vg.beginPath()
  vg.roundRectPath(-3.5, -6.5, 6.2, 16.0, 2)
  vg.fill()
  vg.setStrokeColor(brassCol)
  vg.setLineWidth(1.1)
  vg.stroke()

  local slosh = math_sin(tFrame * 0.15) * 1.0
  vg.clip(function()
    vg.beginPath()
    vg.roundRectPath(-3.0, -1.5, 5.2, 10.5, { 0, 0, 1.5, 1.5 })
    vg.fill()
  end, function()
    vg.setFillColor(acidBase)
    vg.fillRect(-3.5, -1.2 + slosh, 6.2, 11.5)

    vg.setStrokeColor(acidGlow)
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(-3.5, -1.2 + slosh)
    vg.lineTo(2.7, -1.2 - slosh * 0.6)
    vg.stroke()

    local b1Y = 8.0 - ((tFrame * 0.32) % 9.5)
    local b2Y = 8.5 - (((tFrame + 14) * 0.24) % 9.5)
    local b3Y = 7.5 - (((tFrame + 28) * 0.38) % 9.5)
    vg.setFillColor("#ffffff")
    vg.fillCircle(-1.2, b1Y, 0.8)
    vg.fillCircle(0.8, b2Y, 0.6)
    vg.fillCircle(-0.2, b3Y, 0.5)
  end)

  vg.setStrokeColor("rgba(255, 255, 255, 0.75)")
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(-2.6, -5.2)
  vg.lineTo(-2.6, 8.2)
  vg.stroke()

  vg.setStrokeColor(copperCol)
  vg.setLineWidth(1.3)
  vg.beginPath()
  vg.moveTo(-3.2, -3.5)
  vg.lineTo(-4.5, -2.5)
  vg.lineTo(-3.2, -1.5)
  vg.moveTo(-3.2, 0.5)
  vg.lineTo(-4.5, 1.5)
  vg.lineTo(-3.2, 2.5)
  vg.moveTo(-3.2, 4.5)
  vg.lineTo(-4.5, 5.5)
  vg.lineTo(-3.2, 6.5)
  vg.stroke()

  vg.setStrokeColor(copperLight)
  vg.setLineWidth(0.7)
  vg.beginPath()
  vg.moveTo(-4.2, -2.5)
  vg.lineTo(-4.0, -2.3)
  vg.moveTo(-4.2, 1.5)
  vg.lineTo(-4.0, 1.7)
  vg.moveTo(-4.2, 5.5)
  vg.lineTo(-4.0, 5.7)
  vg.stroke()

  for _, jointY in ipairs({ -3.5, 0.5, 4.5 }) do
    mat.skinLine({ { -3.4, jointY - 0.3 }, { -2.8, jointY + 0.3 } }, "#6d9c85", 0.75)
    mat.skinLine({ { -4.5, jointY + 1 }, { -4, jointY + 1.5 } }, "#f0c393", 0.35)
  end
  if isDetailed then
    for tick = 0, 4 do
      mat.skinLine({ { 0.8, -4 + tick * 2 }, { 1.6, -4 + tick * 2 } }, "#e2dace99", 0.3)
    end
  end

  -- Brass Pressure Gauge (Manometer)
  vg.setFillColor(brassCol)
  vg.beginPath()
  vg.arc(3.0, 1.0, 2.8, 0, TAU)
  vg.fill()
  vg.setStrokeColor(brassDark)
  vg.setLineWidth(0.8)
  vg.stroke()

  vg.setFillColor("#ffffff")
  vg.fillCircle(3.0, 1.0, 2.0)

  vg.setStrokeColor("#e74c3c")
  vg.setLineWidth(0.6)
  vg.beginPath()
  vg.arc(3.0, 1.0, 1.5, -math_pi * 0.4, 0)
  vg.stroke()

  local needleVibe = math_sin(tFrame * 0.4) * 0.15
  local needleAng = isOvercharged and (-math_pi * 0.2 + needleVibe * 2.5) or (-math_pi * 0.75 + math_sin(tFrame * 0.1) * 0.5 + needleVibe)
  vg.setStrokeColor(isOvercharged and "#c0392b" or "#2c1e18")
  vg.setLineWidth(0.8)
  vg.beginPath()
  vg.moveTo(3.0, 1.0)
  vg.lineTo(3.0 + math_cos(needleAng) * 1.6, 1.0 + math_sin(needleAng) * 1.6)
  vg.stroke()

  vg.setFillColor(brassCol)
  vg.fillRect(2.7, 0.7, 0.6, 0.6)

  -- Exhaust Chimney
  vg.setFillColor(brassCol)
  vg.fillRect(-2.0, -9.0, 2.8, 3.0)
  vg.setFillColor(brassBright)
  vg.fillRect(-2.6, -10.0, 4.0, 1.3)
  vg.setFillColor(brassGlint)
  vg.fillRect(-2.0, -9.8, 2.8, 0.6)

  valeriaUlt.drawValeriaPressureRig(tFrame, pressure, isDetailed)

  local steamAlpha = 0.42
  if not isOvercharged then
    for st = 1, 2 do
      local stProg = (tFrame * 0.09 + st * 0.45) % 1
      local stX = -1.2 - (stProg * 6.5)
      local stY = -10.5 - (stProg * 8.5)
      vg.setFillColor({ 155 / 255, 89 / 255, 182 / 255, (1 - stProg) * steamAlpha })
      vg.fillCircle(stX, stY, 1.6 + stProg * 3.2)
    end
  end
  vg.pop()

  -- 4. Legs & Expedition Boots
  local legLeftX = -6.0 - legSwing * 0.35
  local legRightX = 1.5 + legSwing * 0.35

  vg.setFillColor(coatDark)
  vg.fillRect(legLeftX, 6.0 + bob, 4.5, 8.0)
  vg.fillRect(legRightX, 6.0 + bob, 4.5, 8.0)

  vg.setFillColor(leatherCol)
  vg.fillRect(legLeftX, 8.0 + bob, 4.5, 3.4)
  vg.fillRect(legRightX, 8.0 + bob, 4.5, 3.4)

  vg.setFillColor(brassCol)
  vg.fillRect(legLeftX + 1.2, 9.0 + bob, 2.0, 1.4)
  vg.fillRect(legRightX + 1.2, 9.0 + bob, 2.0, 1.4)
  vg.setFillColor(brassGlint)
  vg.fillRect(legLeftX + 1.6, 9.2 + bob, 0.8, 0.8)
  vg.fillRect(legRightX + 1.6, 9.2 + bob, 0.8, 0.8)

  vg.setFillColor(leatherDark)
  vg.fillRect(legLeftX - 0.5, 11.5 + bob, 5.5, 4.5)
  vg.fillRect(legRightX - 0.5, 11.5 + bob, 5.5, 4.5)

  vg.setFillColor(brassBright)
  vg.fillRect(legLeftX + 0.5, 12.0 + bob, 3.5, 1.2)
  vg.fillRect(legRightX + 0.5, 12.0 + bob, 3.5, 1.2)
  vg.fillRect(legLeftX + 0.5, 14.0 + bob, 3.0, 1.0)
  vg.fillRect(legRightX + 0.5, 14.0 + bob, 3.0, 1.0)

  vg.setFillColor(brassGlint)
  vg.fillRect(legLeftX + 1.5, 12.0 + bob, 1.0, 1.0)
  vg.fillRect(legRightX + 1.5, 12.0 + bob, 1.0, 1.0)

  -- 5. Rear Arm (Left)
  vg.setFillColor(coatCol)
  vg.fillRect(-9.5, -3 + bob, 4.0, 7.5)
  vg.setFillColor(leatherCol)
  vg.fillRect(-10.0, 1.5 + bob, 4.5, 3.5)
  vg.setFillColor(brassCol)
  vg.fillRect(-9.5, 2.0 + bob, 2.0, 1.5)
  vg.setFillColor(brassGlint)
  vg.fillRect(-9.2, 2.2 + bob, 0.8, 0.8)

  -- 6. Torso, Shoulder Capelet & Laced Corset
  vg.setFillGradient(velvetMaterial)
  vg.beginPath()
  vg.moveTo(-8.0, -5 + bob)
  vg.lineTo(8.0, -5 + bob)
  vg.lineTo(5.5, 6.5 + bob)
  vg.lineTo(-5.5, 6.5 + bob)
  vg.closePath()
  vg.fill()

  mat.skinLine({ { -6.5, -4.5 + bob }, { -4.5, 5.5 + bob } }, leatherStitch, 0.8)
  mat.skinLine({ { 6.5, -4.5 + bob }, { 4.5, 5.5 + bob } }, leatherStitch, 0.8)

  vg.setFillColor(leatherCol)
  vg.beginPath()
  vg.moveTo(-8.5, -5.5 + bob)
  vg.lineTo(8.5, -5.5 + bob)
  vg.lineTo(7.0, -1.0 + bob)
  vg.lineTo(-7.0, -1.0 + bob)
  vg.closePath()
  vg.fill()

  for _, side in ipairs({ -1, 1 }) do
    mat.skinPolygon({
      { side * 2.4, -5.4 + bob },
      { side * 7.6, -5 + bob },
      { side * 6.2, -0.6 + bob },
      { side * 3.1, 1 + bob }
    }, velvetMaterial, "#b6aa7e", 0.5)
    if isDetailed then
      mat.skinSprig(side * 5.4, -0.4 + bob, 3.6, side * 0.2, "#d7c694", true)
    end
  end

  vg.setFillColor(brassBright)
  vg.fillCircle(-5.5, -3.2 + bob, 1.1)
  vg.fillCircle(0, -3.2 + bob, 1.1)
  vg.fillCircle(5.5, -3.2 + bob, 1.1)
  vg.setFillColor(brassGlint)
  vg.fillRect(-5.8, -3.6 + bob, 0.7, 0.7)
  vg.fillRect(-0.3, -3.6 + bob, 0.7, 0.7)
  vg.fillRect(5.2, -3.6 + bob, 0.7, 0.7)

  vg.setFillColor(leatherDark)
  vg.beginPath()
  vg.moveTo(-5.0, -2.0 + bob)
  vg.lineTo(5.0, -2.0 + bob)
  vg.lineTo(4.0, 5.0 + bob)
  vg.lineTo(-4.0, 5.0 + bob)
  vg.closePath()
  vg.fill()

  mat.skinPolygon({
    { -4.5, -1.5 + bob },
    { -3.3, -1 + bob },
    { -2.8, 4.4 + bob },
    { -3.7, 4.4 + bob }
  }, "#674632")
  mat.skinPolygon({
    { 3.3, -1 + bob },
    { 4.5, -1.5 + bob },
    { 3.7, 4.4 + bob },
    { 2.8, 4.4 + bob }
  }, "#674632")

  vg.setStrokeColor(brassCol)
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(-2.4, -1.2 + bob)
  vg.lineTo(2.4, 0.8 + bob)
  vg.moveTo(2.4, -1.2 + bob)
  vg.lineTo(-2.4, 0.8 + bob)
  vg.moveTo(-2.4, 1.8 + bob)
  vg.lineTo(2.4, 3.8 + bob)
  vg.moveTo(2.4, 1.8 + bob)
  vg.lineTo(-2.4, 3.8 + bob)
  vg.stroke()

  vg.setFillColor(brassBright)
  vg.fillRect(-2.8, -1.6 + bob, 1.0, 1.0)
  vg.fillRect(2.0, -1.6 + bob, 1.0, 1.0)
  vg.fillRect(-2.8, 1.4 + bob, 1.0, 1.0)
  vg.fillRect(2.0, 1.4 + bob, 1.0, 1.0)

  -- 7. Bandolier & Triad of Chemical Vials
  mat.skinLine({ { -6.0, -4.5 + bob }, { 5.0, 4.5 + bob } }, "#3d271d", 2.4)
  mat.skinLine({ { -5.8, -4.8 + bob }, { 4.8, 4.2 + bob } }, leatherStitch, 0.8)

  local vials = {
    { x = -4.5, y = -3.5, h = 3.8, col = acidBase },
    { x = -1.5, y = -1.0, h = 3.8, col = reagentPurple },
    { x =  1.5, y =  1.5, h = 3.6, col = reagentAmber }
  }
  for _, v in ipairs(vials) do
    vg.setFillColor(v.col)
    vg.fillRect(v.x, v.y + bob, 2.2, v.h)
    vg.setFillColor("#ffffff")
    vg.fillRect(v.x + 0.4, v.y + 0.4 + bob, 0.6, v.h - 1.0)
    vg.setFillColor("#8b5a2b")
    vg.fillRect(v.x - 0.2, v.y - 1.0 + bob, 2.6, 1.2)
    vg.setStrokeColor(brassCol)
    vg.setLineWidth(0.8)
    vg.strokeRect(v.x, v.y + bob, 2.2, v.h)
  end

  if isDetailed then
    for vial = 0, 2 do
      local vx = -4.5 + vial * 3
      local vy = -1.8 + bob + vial * 2.5
      mat.skinPolygon({ { vx, vy }, { vx + 2.2, vy }, { vx + 2.2, vy + 1 }, { vx, vy + 1 } }, "#decda8")
      mat.skinLine({ { vx + 0.5, vy + 0.5 }, { vx + 1.7, vy + 0.5 } }, "#685546", 0.25)
      mat.skinGem(vx + 1, vy - 2, 0.45, "#623740", "#bc6a78", "#ad8963")
    end
  end

  -- Utility belt & hip round flask
  vg.setFillColor(leatherDark)
  vg.fillRect(-6.5, 4.5 + bob, 13.0, 3.4)
  vg.setFillGradient(agedBrass)
  vg.fillRect(-2.5, 4.0 + bob, 5.0, 4.4)
  vg.setFillColor(trimGold)
  vg.fillRect(-1.2, 5.0 + bob, 2.4, 2.4)
  vg.setFillColor(brassGlint)
  vg.fillRect(-2.0, 4.2 + bob, 1.0, 1.0)

  vg.setFillColor(acidBase)
  vg.fillCircle(5.2, 6.2 + bob, 2.5)
  vg.setStrokeColor("rgba(255, 255, 255, 0.85)")
  vg.setLineWidth(0.8)
  vg.beginPath()
  vg.arc(4.6, 5.6 + bob, 1.4, -math_pi * 0.7, 0)
  vg.stroke()
  vg.setFillColor(brassCol)
  vg.fillRect(4.2, 3.5 + bob, 2.0, 1.3)
  vg.setFillColor("#8b5a2b")
  vg.fillRect(4.4, 2.5 + bob, 1.6, 1.2)

  -- 8. Head, Expressive Face, Jade Eye & High Respirator Collar
  vg.setFillColor("#242d34")
  vg.beginPath()
  vg.moveTo(-4.5, -4.5 + bob)
  vg.lineTo(4.5, -4.5 + bob)
  vg.lineTo(3.5, -1.5 + bob)
  vg.lineTo(-3.5, -1.5 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(brassCol)
  vg.setLineWidth(1.0)
  vg.stroke()

  vg.setFillColor(brassCol)
  vg.fillRect(-5.2, -4.0 + bob, 1.8, 2.4)
  vg.setFillColor(brassBright)
  vg.fillRect(-5.0, -3.3 + bob, 1.4, 0.8)
  vg.setFillColor(copperCol)
  vg.fillRect(-5.2, -2.6 + bob, 1.8, 0.5)

  vg.setFillColor(skinTone)
  vg.fillCircle(0.5, -9.5 + bob, 5.8)

  vg.setFillColor(skinShadow)
  vg.beginPath()
  vg.arc(0.5, -9.5 + bob, 5.8, math_pi * 0.3, math_pi * 0.7)
  vg.fill()

  vg.setFillColor("#141e1b")
  vg.fillRect(2.0, -10.6 + bob, 3.4, 2.4)
  vg.setFillColor(eyeCol)
  vg.fillRect(2.6, -10.3 + bob, 2.2, 1.8)
  vg.setFillColor("#ffffff")
  vg.fillRect(3.8, -10.1 + bob, 0.9, 0.9)
  vg.fillRect(2.8, -9.5 + bob, 0.5, 0.5)

  mat.skinLine({ { 1.6, -11.8 + bob }, { 5.5, -10.6 + bob } }, hairBase, 1.4)

  -- 9. Steampunk Alchemist Goggles
  mat.skinLine({ { 0.5, -13.5 + bob }, { -5.5, -12.5 + bob } }, "#3d271d", 1.5)
  vg.setFillColor(brassBright)
  vg.fillRect(-4.5, -13.5 + bob, 1.2, 1.5)

  vg.setFillColor(brassCol)
  vg.setStrokeColor(brassDark)
  vg.setLineWidth(0.8)
  vg.fillCircle(2.6, -14.2 + bob, 2.7)
  vg.fillCircle(-1.6, -14.2 + bob, 2.4)
  vg.strokeCircle(-1.6, -14.2 + bob, 2.4)

  vg.setFillColor(brassBright)
  vg.fillRect(0.2, -14.8 + bob, 1.5, 1.3)

  vg.setFillColor(lensCol)
  vg.fillCircle(2.6, -14.2 + bob, 1.9)
  vg.fillCircle(-1.6, -14.2 + bob, 1.6)

  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(0.9)
  vg.beginPath()
  vg.moveTo(1.9, -15.2 + bob)
  vg.lineTo(3.3, -13.8 + bob)
  vg.moveTo(-2.2, -15.1 + bob)
  vg.lineTo(-1.0, -13.9 + bob)
  vg.stroke()
  vg.setFillColor("#ffffff")
  vg.fillRect(3.1, -14.8 + bob, 0.7, 0.7)
  vg.fillRect(-1.2, -14.8 + bob, 0.6, 0.6)

  if isDetailed then
    mat.skinLine({ { -4.8, -15.1 + bob }, { -4.1, -15.6 + bob } }, "#f2d5a4", 0.35)
    mat.skinLine({ { 2.8, -15.1 + bob }, { 3.5, -14.6 + bob } }, "#f2d5a4", 0.35)
  end

  -- 10. Violet Hair & Braided Long Tail with Brass Rings
  vg.setFillColor(hairBase)
  vg.beginPath()
  vg.arc(0, -11.5 + bob, 6.0, math_pi * 0.95, math_pi * 1.95)
  vg.fill()

  vg.setFillColor(hairMid)
  vg.beginPath()
  vg.moveTo(-4.5, -12.0 + bob)
  vg.quadraticCurveTo(-3.0, -8.0 + bob, -4.5, -5.0 + bob)
  vg.lineTo(-2.0, -5.0 + bob)
  vg.quadraticCurveTo(-1.0, -8.0 + bob, -2.5, -12.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(brassBright)
  vg.fillRect(-6.5, -13.5 + bob, 3.4, 3.2)
  vg.setFillColor(trimGold)
  vg.fillRect(-5.9, -12.9 + bob, 2.2, 2.0)
  vg.setFillColor(brassGlint)
  vg.fillRect(-6.2, -13.2 + bob, 0.8, 0.8)

  local wave1 = hairSway
  local wave2 = math_sin(tFrame * 0.1 + (isMoving and walkCycle or 0)) * 3.5

  vg.setFillColor(hairBase)
  vg.beginPath()
  vg.moveTo(-5.5, -13.0 + bob)
  vg.quadraticCurveTo(-12 - wave1 * 0.7, -14 + bob, -16 - math_abs(wave1 * 1.0), -6 + bob + wave1 * 0.6)
  vg.quadraticCurveTo(-14 - wave2 * 0.8, 3 + bob, -20 - math_abs(wave2 * 1.2), 8 + bob + wave2)
  vg.quadraticCurveTo(-12 - wave1 * 0.5, 0 + bob, -5.5, -10.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(hairMid)
  vg.beginPath()
  vg.moveTo(-5.5, -12.0 + bob)
  vg.quadraticCurveTo(-11 - wave1 * 0.6, -12 + bob, -15 - math_abs(wave1 * 0.8), -5 + bob + wave1 * 0.5)
  vg.quadraticCurveTo(-10 - wave1 * 0.4, -6 + bob, -5.5, -10.5 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(hairHigh)
  vg.fillRect(-10.5 - wave1 * 0.5, -9.0 + bob + wave1 * 0.3, 2.0, 1.0)
  vg.fillRect(-15.5 - wave2 * 0.6, 1.5 + bob + wave2 * 0.4, 2.0, 1.0)

  vg.setFillColor(brassBright)
  vg.fillRect(-11.5 - wave1 * 0.5, -10.0 + bob + wave1 * 0.3, 2.4, 2.4)
  vg.fillRect(-16.5 - wave2 * 0.6, 0.5 + bob + wave2 * 0.4, 2.4, 2.4)
  vg.fillRect(-19.5 - wave2 * 0.8, 6.5 + bob + wave2 * 0.8, 2.2, 2.2)
  vg.setFillColor(brassGlint)
  vg.fillRect(-11.0 - wave1 * 0.5, -9.8 + bob + wave1 * 0.3, 0.8, 0.8)
  vg.fillRect(-16.0 - wave2 * 0.6, 0.7 + bob + wave2 * 0.4, 0.8, 0.8)

  valeriaUlt.drawValeriaRespirator(bob, pressure, isDetailed)

  -- 11. Front Arm & Combat Poses
  if isThrowing then
    vg.push()
    vg.setFillColor(coatCol)
    vg.fillRect(2, -4 + bob, 9, 4.5)
    vg.setFillColor(leatherCol)
    vg.fillRect(8, -4.5 + bob, 4.5, 5.0)
    vg.setFillColor(brassCol)
    vg.fillRect(10, -4.2 + bob, 2.5, 1.8)

    mat.skinLine({ { 8.4, -1.2 + bob }, { 9.8, -1.6 + bob }, { 10.2, -0.5 + bob } }, "#789b6d", 0.7)

    vg.push()
    vg.translate(15, -4 + bob)
    vg.rotate(0.35)
    if isOvercharged then
      valeriaUlt.drawValeriaVolatileFlask(tFrame, pressure, state.evolvedPotion, isDetailed)
    else
      vg.setFillColor("rgba(155, 89, 182, 0.45)")
      vg.fillCircle(0, 0, 7.5)

      vg.setFillColor("rgba(240, 255, 250, 0.90)")
      vg.beginPath()
      vg.moveTo(-1.6, -4.5)
      vg.lineTo(1.6, -4.5)
      vg.lineTo(4.8, 4.2)
      vg.lineTo(-4.8, 4.2)
      vg.closePath()
      vg.fill()
      vg.setStrokeColor("rgba(255, 255, 255, 0.95)")
      vg.setLineWidth(1.0)
      vg.stroke()

      vg.setFillColor(acidBase)
      vg.beginPath()
      vg.moveTo(-3.6, 0)
      vg.lineTo(3.6, 0)
      vg.lineTo(4.2, 3.8)
      vg.lineTo(-4.2, 3.8)
      vg.closePath()
      vg.fill()

      mat.skinLine({ { -3.2, 0.5 }, { -4.0, 3.4 } }, "#ffffff", 0.9)

      vg.setFillColor("#8b5a2b")
      vg.fillRect(-1.6, -6.0, 3.2, 1.8)
    end
    vg.pop()

    vg.setFillColor(acidGlow)
    vg.fillCircle(17, -8 + bob, 1.3)
    vg.fillCircle(19, -2 + bob, 1.6)
    vg.fillCircle(14, 2 + bob, 1.1)
    vg.pop()
  elseif isOvercharged then
    vg.setFillColor(coatCol)
    vg.fillRect(3, -5 + bob, 7, 4.2)
    vg.setFillColor(leatherCol)
    vg.fillRect(8, -6 + bob, 4.5, 4.5)
    vg.setFillColor(brassCol)
    vg.fillRect(9.5, -5.8 + bob, 2.4, 1.5)

    mat.skinLine({ { 8.4, -3.2 + bob }, { 9.8, -3.6 + bob }, { 10.2, -2.5 + bob } }, "#789b6d", 0.7)

    vg.push()
    vg.translate(14, -8 + bob + math_sin(tFrame * 0.075) * 0.5)
    vg.rotate(-0.12 + math_sin(tFrame * 0.06) * 0.04)
    valeriaUlt.drawValeriaVolatileFlask(tFrame, pressure, state.evolvedPotion, isDetailed)
    vg.pop()
  else
    vg.setFillColor(coatCol)
    vg.fillRect(3.0, -3 + bob, 4.5, 7.0)
    vg.setFillColor(leatherCol)
    vg.fillRect(3.0, 2.5 + bob, 4.5, 3.5)
    vg.setFillColor(brassCol)
    vg.fillRect(3.5, 3.0 + bob, 2.2, 1.6)
    vg.setFillColor(brassGlint)
    vg.fillRect(3.8, 3.2 + bob, 0.8, 0.8)

    mat.skinLine({ { 3.3, 4.8 + bob }, { 4.6, 4.2 + bob }, { 5, 5.3 + bob } }, "#789b6d", 0.7)
    if isDetailed then
      mat.skinLine({ { 3.5, 2.8 + bob }, { 3.5, 4.3 + bob } }, "#b7986c", 0.3)
    end

    vg.push()
    vg.translate(6.5, 5.5 + bob)

    vg.setFillColor("rgba(240, 255, 250, 0.88)")
    vg.beginPath()
    vg.moveTo(-2.2, -5.2)
    vg.lineTo(2.2, -5.2)
    vg.lineTo(5.4, 5.0)
    vg.lineTo(-5.4, 5.0)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("rgba(255, 255, 255, 0.95)")
    vg.setLineWidth(1.1)
    vg.stroke()

    vg.setFillColor(brassCol)
    vg.fillRect(-2.3, -4.6, 4.6, 1.5)
    vg.setFillColor("#8b5a2b")
    vg.fillRect(-1.7, -6.6, 3.4, 2.2)

    local fSlosh = math_sin(tFrame * 0.12) * 0.8
    vg.setFillColor(acidBase)
    vg.beginPath()
    vg.moveTo(-3.6, 0.5 + fSlosh)
    vg.lineTo(3.6, 0.5 - fSlosh)
    vg.lineTo(4.6, 4.4)
    vg.lineTo(-4.6, 4.4)
    vg.closePath()
    vg.fill()

    mat.skinLine({ { -3.6, 0.5 + fSlosh }, { 3.6, 0.5 - fSlosh } }, acidGlow, 0.8)
    mat.skinLine({ { -3.3, 1.0 }, { -4.4, 4.0 } }, "#ffffff", 1.0)

    mat.skinPolygon({ { -0.9, 1.4 }, { 2.2, 1.4 }, { 2.6, 3.7 }, { -1.3, 3.7 } }, "#e5d3ae", "#9e855d", 0.35)
    mat.skinLine({ { 0.6, 1.9 }, { 1.3, 3 }, { 0, 3 }, { 0.6, 1.9 } }, "#67416b", 0.4)
    if isDetailed then
      mat.skinLine({ { 2, -2.4 }, { 2.5, -1.1 } }, "#cadfd0", 0.3)
    end

    local vaporY = -7.5 - ((tFrame * 0.15) % 4)
    vg.setFillColor("rgba(214, 162, 232, 0.50)")
    vg.fillCircle(0, vaporY, 1.0)
    vg.pop()
  end

  if isOvercharged then
    vg.push()
    vg.mulAlpha(pressure)
    mat.skinLine({ { 7.6, -5 + bob }, { 6.8, -1 + bob }, { 4.8, 5 + bob } }, "#dca9e7", 0.55)
    mat.skinLine({ { -10 - coatSway * 0.3, 13 + bob }, { -7 - coatSway * 0.3, 16 + bob }, { -3, 14 + bob } }, "#be94d0", 0.6)
    mat.skinLine({ { -4, -15.7 + bob }, { -2.4, -16.1 + bob } }, "#ead3ed", 0.45)
    vg.pop()
    valeriaUlt.drawValeriaVapor(tFrame, bob, pressure, true)
  end
end

return M
