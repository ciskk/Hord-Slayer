-- Sir Roland (KNIGHT) procedural GPU vector renderer + Holy Hammer model.
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local rolandUlt = require("src.render.rolandUlt")

local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_sqrt = math.sqrt
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local function drawConsecratedPlate(bob, t)
  vg.push()
  vg.translate(0, bob)
  for i = 0, 2 do
    local x = -5 + i * 1.5
    mat.skinLine({ { x, -13.5 }, { x - 0.5, -11 }, { x + 0.5, -8 } }, "#253040", 0.75)
    mat.skinLine({ { x + 0.45, -13.5 }, { x, -11 }, { x + 1, -8 } }, "#d9c8a2", 0.35)
    mat.skinLine({ { 5.5, -3 + i * 1.7 }, { 11.7 - i * 0.4, -1.5 + i * 1.7 } }, "#364251", 0.75)
    mat.skinLine({ { 5.5, -3.4 + i * 1.7 }, { 11.7 - i * 0.4, -1.9 + i * 1.7 } }, "#ffe1a1", 0.4)
  end
  for _, side in ipairs({ -1, 1 }) do
    mat.skinLine({ { side * 7, -3 }, { side * 6, 0 }, { side * 6, 3 } }, "#e5ba60", 0.7)
    mat.skinLine({ { side * 8, -2 }, { side * 7, 1 }, { side * 7, 3 } }, "#fff0ca", 0.35)
    mat.skinLine({ { side * 9, -3 }, { side * 10, -1 }, { side * 11, -3 } }, "#fff0bc", 0.7)
  end
  mat.skinLine({ { -1, -14 }, { 0, -12 }, { 1, -14 }, { 2, -12 }, { 3, -14 }, { 4, -12 }, { 5, -13 } }, "#ffdf85", 0.65)
  mat.skinLine({ { -1, -11.3 }, { 6, -11.3 } }, "#f5d07b", 0.7)
  vg.mulAlpha(0.5 + math_sin(t * 0.23) * 0.2)
  mat.skinLine({ { -5, -14.5 }, { 0, -15 }, { 6, -13.8 } }, "#fff9e3", 0.85)
  mat.skinLine({ { 6, -5.7 }, { 12, -4 } }, "#fff9e3", 1)
  vg.setFillColor("#fff0b9")
  vg.fillRect(-0.6, -3, 1.2, 5)
  vg.fillRect(-2, -1.7, 4, 1)
  vg.pop()
end

function M.drawHammer(cCol, isEvolved, runeGlowMult, isDetailed)
  runeGlowMult = runeGlowMult or 1.0
  local hammerWood = cCol.hammerWood or "#3d271d"
  local hammerSteel = isEvolved and "#3d1c06" or (cCol.hammerSteel or "#57606f")
  local hammerSteelLight = isEvolved and "#e67e22" or (cCol.hammerSteelLight or "#8395a7")
  local hammerSteelDark = isEvolved and "#30170a" or (cCol.hammerSteelDark or "#26303e")
  local hammerGold = isEvolved and "#f39c12" or (cCol.hammerGold or "#f1c40f")
  local hammerGoldLight = isEvolved and "#ffeaa7" or (cCol.hammerGoldLight or "#ffeaa7")
  local hammerRune = isEvolved and "#ff7675" or (cCol.hammerRune or "#f1c40f")
  local hammerRuneGlow = isEvolved and "#ffffff" or (cCol.hammerRuneGlow or "#ffffff")
  local steelHighlight = cCol.armorHighlight or "#ffffff"
  local leatherDark = cCol.leatherDark or "#1e130c"
  local leatherLight = cCol.leatherLight or "#785234"
  local forgedGold = mat.skinGradient(-9, -13, 18, 4, isEvolved and "#9b4c13" or (cCol.trimDark or "#866232"), hammerGold, hammerGoldLight)

  -- Shaft
  vg.setFillGradient(mat.skinGradient(-2, 0, 4, 0, leatherDark, hammerWood, leatherLight))
  vg.fillRect(-2, -4, 4, 32)
  vg.setStrokeColor(leatherDark)
  vg.setLineWidth(1)
  vg.beginPath()
  vg.moveTo(-2, 4); vg.lineTo(2, 7)
  vg.moveTo(-2, 12); vg.lineTo(2, 15)
  vg.moveTo(-2, 20); vg.lineTo(2, 23)
  vg.stroke()
  mat.skinLine({ { -1.2, 1 }, { -1.2, 26 } }, leatherLight, 0.35)
  if isDetailed then
    for _, y in ipairs({ 5, 13, 21 }) do
      mat.skinLine({ { -1.4, y }, { 1.4, y + 2.1 } }, "#b38b5a", 0.35)
      mat.skinLine({ { -0.5, y + 0.4 }, { 0, y + 1 } }, hammerGoldLight, 0.25)
    end
  end

  -- Pommel & collar
  vg.setFillColor(hammerSteel); vg.fillRect(-2.5, 27, 5, 3.5)
  vg.setFillColor(hammerGold); vg.fillRect(-2, 29, 4, 1.5)
  vg.setFillColor(hammerGoldLight); vg.fillRect(-0.5, 29, 1.2, 1.5)
  vg.setFillColor(hammerGold); vg.fillRect(-4, -3, 8, 2.5)
  vg.setFillColor(hammerGoldLight); vg.fillRect(-3, -3, 6, 0.8)

  -- Main head
  vg.setFillGradient(mat.skinGradient(-9, -15, 18, 8, hammerSteelDark, hammerSteel, hammerSteelLight))
  vg.fillRect(-9, -15, 18, 12)
  for _, side in ipairs({ -1, 1 }) do
    mat.skinPolygon({
      { side * 8, -14 }, { side * 11, -12 }, { side * 11, -6 }, { side * 8, -4 }
    }, hammerSteel, hammerGold, 0.65)
    mat.skinLine({ { side * 9, -11 }, { side * 10, -10 }, { side * 9, -7 } }, hammerGoldLight, 0.55)
  end

  -- Top bevel & specular ridge
  vg.setFillColor(hammerSteelLight)
  vg.fillPolygon({ { -9, -15 }, { 9, -15 }, { 8, -12 }, { -8, -12 } })
  vg.setStrokeColor(steelHighlight)
  vg.setLineWidth(0.8)
  vg.polyline({ { -7.5, -14.8 }, { 7.5, -14.8 } })

  -- Gold reinforcement bands
  vg.setFillGradient(forgedGold)
  vg.fillRect(-10, -13, 20, 2.6)
  vg.fillRect(-10, -7.5, 20, 2.6)
  vg.fillRect(-2, -15, 4, 12)

  vg.setFillColor(hammerGoldLight)
  vg.fillRect(-10, -13, 20, 0.8)
  vg.fillRect(-10, -7.5, 20, 0.8)

  for _, side in ipairs({ -1, 1 }) do
    mat.skinLine({ { side * 7.8, -9.7 }, { side * 7.8, -8.1 }, { side * 3.1, -8.1 } }, hammerSteelDark, 0.5)
    mat.skinLine({ { side * 7.3, -9.6 }, { side * 3.2, -9.6 } }, hammerSteelLight, 0.4)
    vg.setFillColor(hammerGoldLight)
    vg.fillRect(side * 7.5 - 0.35, -12.4, 0.7, 0.7)
    vg.fillRect(side * 7.5 - 0.35, -6.8, 0.7, 0.7)
    if isDetailed then
      mat.skinLine({ { side * 3.6, -9.2 }, { side * 4.8, -8.5 }, { side * 6.2, -9.2 } }, hammerGoldLight, 0.3)
      mat.skinLine({ { side * 4.8, -9.5 }, { side * 4.8, -8.4 } }, hammerSteelDark, 0.3)
    end
  end

  -- Holy Rune & Cross
  vg.setFillColor(241/255, 196/255, 15/255, math_min(1, 0.45 * runeGlowMult))
  vg.fillCircle(0, -9.5, 5.5, 18)
  vg.setFillColor(hammerRune)
  vg.fillRect(-0.9, -12.5, 1.8, 6)
  vg.fillRect(-2.7, -10.4, 5.4, 1.8)
  vg.setFillColor(hammerRuneGlow)
  vg.fillRect(-0.4, -9.9, 0.8, 0.8)

  -- Top spike
  vg.setFillColor(hammerSteelLight)
  vg.fillPolygon({ { 0, -20 }, { 3.0, -15 }, { -3.0, -15 } })
end

local function drawChargeGrip(cCol, evolved, bob, t, isDetailed)
  local weight = math_sin(t * 0.38)
  vg.push()
  vg.translate(2 + weight * 0.35, 4 + bob)
  vg.rotate(0.95 + weight * 0.045)
  vg.translate(0, -15)
  M.drawHammer(cCol, evolved, 1.5 + math_sin(t * 0.25) * 0.35, isDetailed)
  vg.setStrokeColor(1, 217/255, 129/255, 0.25)
  vg.setLineWidth(4)
  vg.strokeRect(-10, -14, 20, 10)
  vg.setStrokeColor("#fff0c4")
  vg.setLineWidth(0.65)
  vg.beginPath()
  for i = 0, 2 do
    local x = -6 + i * 6
    vg.moveTo(x, -11); vg.lineTo(x, -7)
    vg.moveTo(x - 1.5, -10); vg.lineTo(x, -9); vg.lineTo(x + 1.5, -10)
  end
  vg.stroke()
  local glint = ((t * 0.7) % 16) - 8
  vg.setStrokeColor(1, 250/255, 226/255, 0.8)
  vg.polyline({ { glint, -13.5 }, { glint + 1.5, -5 } })
  for _, y in ipairs({ 12, 22 }) do
    vg.setFillColor("#354151"); vg.fillRect(-4, y - 2, 8, 5)
    vg.setFillColor("#b6c4cd"); vg.fillRect(-3.5, y - 2, 7, 2.5)
    vg.setFillColor("#edc776"); vg.fillRect(-4, y + 2, 8, 1)
    vg.setStrokeColor("#526174"); vg.setLineWidth(0.6)
    vg.beginPath()
    vg.moveTo(-1, y - 2); vg.lineTo(-1, y + 1)
    vg.moveTo(1, y - 2); vg.lineTo(1, y + 1)
    vg.stroke()
  end
  vg.pop()
end

function M.draw(charDef, state, opts)
  local dashDuration = state.dashDuration or 0
  local dashAge = dashDuration > 0 and (24 - dashDuration) or ((opts.tFrame or 0) % 24)
  local dashVx = (state.dashVx ~= nil and state.dashVx or (state.facing or 1)) * (state.facing or 1)
  local dashVy = state.dashVy or 0
  local dashSpeed = math_sqrt(dashVx * dashVx + dashVy * dashVy)
  if dashSpeed < 1e-6 then dashSpeed = 1 end
  local dashX, dashY = dashVx / dashSpeed, dashVy / dashSpeed

  local cCol = charDef.color or {}
  local bob = opts.bob or 0
  local legSwing = opts.legSwing or 0
  local capeWave = opts.capeWave or 0
  local tFrame = opts.tFrame or 0
  local isMoving = opts.isMoving
  local walkCycle = opts.walkCycle or 0
  local scale = opts.scale or 1
  local isDashing = opts.isDashing
  local isRetaliating = opts.isRetaliating
  local isHammerAttacking = opts.isHammerAttacking
  local evolvedHammer = opts.evolvedHammer
  local hammerProgress = opts.hammerProgress or -1

  local steelMid = cCol.armor or "#718093"
  local steelLight = cCol.armorLight or "#dcdde1"
  local steelHighlight = cCol.armorHighlight or "#ffffff"
  local steelDark = cCol.armorDark or "#2f3640"
  local goldTrim = cCol.trim or "#fbc531"
  local goldLight = cCol.trimLight or "#ffeaa7"
  local goldDark = cCol.trimDark or "#c79810"
  local goldGlint = cCol.goldGlint or "#ffffff"
  local plumeCol = cCol.plume or "#8e44ad"
  local plumeHigh = cCol.plumeHigh or "#a55eea"
  local plumeGlint = cCol.plumeGlint or "#d9b7f0"
  local capeShadow = cCol.capeShadow or "#210f35"
  local capeHighlight = cCol.capeHighlight or "#73548d"
  local tabardCol = cCol.tabard or "#f5f6fa"
  local tabardShadow = cCol.tabardShadow or "#dcdde1"
  local tabardHighlight = cCol.tabardHighlight or "#fff4dd"
  local tabardCross = cCol.tabardCross or "#c23616"
  local tabardGold = cCol.tabardGold or "#f1c40f"
  local crossShadow = cCol.tabardCrossShadow or "#782b35"
  local crossLight = cCol.tabardCrossLight or "#d95d46"
  local leather = cCol.leather or "#231711"
  local leatherLight = cCol.leatherLight or "#785234"
  local leatherDark = cCol.leatherDark or "#1c130d"
  local eyeGlow = cCol.eyeGlow or "#00d2d3"
  local isDetailed = scale >= 1.5

  local polishedSteel = mat.skinGradient(-9, -15 + bob, 24, 12, steelDark, steelMid, steelLight)
  local polishedGold = mat.skinGradient(-6, -15 + bob, 18, 12, goldDark, goldTrim, goldLight)

  if isDashing then
    if dashY < -0.3 then rolandUlt.drawRolandBarrier(dashX, dashY, dashAge, bob) end
    vg.push()
    vg.translate(0, 2)
    vg.transform(1, 0, -0.13 * dashX, 0.96, 0, 0)
    bob = bob * 0.35
  end

  -- 1. Double Velvet Cape
  vg.setFillColor(cCol.capeInner or "#2c1045")
  vg.fillPolygon({
    { -5, -2 + bob },
    { -17 - math_abs(capeWave * 1.2), 17 + bob },
    { -10 - math_abs(capeWave * 0.7), 19 + bob },
    { -3, 17 + bob },
    { 2, -2 + bob }
  })

  local function capeOuterPath()
    vg.beginPath()
    vg.moveTo(-5, -3 + bob)
    vg.lineTo(-15 - math_abs(capeWave * 1.1), 15 + bob)
    vg.lineTo(-9 - math_abs(capeWave * 0.6), 17 + bob)
    vg.lineTo(-2, 16 + bob)
    vg.lineTo(3, -3 + bob)
    vg.closePath()
  end

  vg.setFillGradient(mat.skinGradient(-17, bob, 18, 10, capeShadow, cCol.cape or "#481b6d", capeHighlight))
  capeOuterPath()
  vg.fill()

  vg.clip(function() capeOuterPath(); vg.fill() end, function()
    mat.skinLine({ { -4, -1 + bob }, { -10 - math_abs(capeWave * 0.8), 13.8 + bob } }, capeHighlight, 0.7)
    mat.skinLine({ { -6, 1 + bob }, { -13 - math_abs(capeWave), 14 + bob } }, capeShadow, 1.4)
    if isDetailed then
      mat.skinLine({ { -5.5, 3 + bob }, { -8 - math_abs(capeWave * 0.6), 13.8 + bob } }, "#c39bd52e", 0.35)
      for i = 0, 4 do
        local x = -12.6 + i * 1.7 - math_abs(capeWave * (0.8 - i * 0.1))
        mat.skinLine({ { x, 14.5 + bob }, { x + 0.4, 14.1 + bob } }, goldLight, 0.3)
      end
    end
  end)

  vg.beginPath()
  vg.moveTo(-4, -1 + bob)
  vg.lineTo(-8 - math_abs(capeWave * 0.8), 16 + bob)
  vg.setStrokeColor(capeShadow); vg.setLineWidth(1.2); vg.stroke()
  vg.setStrokeColor(goldTrim); vg.setLineWidth(1.3); vg.stroke()

  vg.setStrokeColor(goldLight); vg.setLineWidth(0.6)
  vg.polyline({
    { -14 - math_abs(capeWave * 1.1), 14.5 + bob },
    { -9 - math_abs(capeWave * 0.6), 16.2 + bob },
    { -2.5, 15.2 + bob }
  })
  mat.skinSprig(-10 - math_abs(capeWave * 0.7), 14 + bob, 8, -0.32, "#bda275", isDetailed)
  if isDetailed then
    mat.skinLine({ { -13 - math_abs(capeWave), 13 + bob }, { -10 - math_abs(capeWave * 0.6), 15 + bob }, { -4, 14 + bob } }, "#e6cc91", 0.3)
  end

  -- 2. Dorsal Holstered Hammer
  if not isHammerAttacking and not isDashing then
    vg.push()
    vg.translate(-2, -3 + bob)
    vg.rotate(-0.58)
    M.drawHammer(cCol, evolvedHammer, math_sin(tFrame * 0.1) * 0.3 + 0.7, isDetailed)
    vg.pop()
  end

  -- 3. Armored Legs, Greaves, Poleyns, Sabatons
  local legLeftX = -7 - legSwing * 0.4
  local legRightX = 1.5 + legSwing * 0.4

  vg.setFillColor(steelDark)
  vg.fillRect(legLeftX, 6 + bob, 5, 8)
  vg.fillRect(legRightX, 6 + bob, 5, 8)
  vg.setFillGradient(polishedSteel)
  vg.fillRect(legLeftX + 0.5, 7 + bob, 4, 6.5)
  vg.fillRect(legRightX + 0.5, 7 + bob, 4, 6.5)
  vg.setFillColor(steelLight)
  vg.fillRect(legLeftX + 1.2, 7 + bob, 1.8, 6.5)
  vg.fillRect(legRightX + 1.2, 7 + bob, 1.8, 6.5)
  vg.setFillColor(steelHighlight)
  vg.fillRect(legLeftX + 1.6, 7.5 + bob, 0.7, 5.5)
  vg.fillRect(legRightX + 1.6, 7.5 + bob, 0.7, 5.5)

  for _, lx in ipairs({ legLeftX, legRightX }) do
    vg.setFillColor(steelDark)
    vg.fillPolygon({ { lx + 2.5, 5 + bob }, { lx + 5, 7.5 + bob }, { lx + 2.5, 10 + bob }, { lx, 7.5 + bob } })
    vg.setFillColor(goldTrim)
    vg.fillPolygon({ { lx + 2.5, 5.5 + bob }, { lx + 4.5, 7.5 + bob }, { lx + 2.5, 9.5 + bob }, { lx + 0.5, 7.5 + bob } })
    vg.setFillColor(goldLight)
    vg.fillRect(lx + 2, 7 + bob, 1.2, 1.2)

    vg.setFillColor(steelDark); vg.fillRect(lx - 1, 12.5 + bob, 6.5, 3.5)
    vg.setFillColor(steelLight); vg.fillRect(lx + 0.8, 13 + bob, 4.2, 1.8)
    vg.setFillColor(steelHighlight); vg.fillRect(lx + 3.2, 13.2 + bob, 1.8, 0.9)

    mat.skinLine({ { lx + 0.4, 14 + bob }, { lx + 4.7, 14 + bob } }, "#526174", 0.5)
    if isDetailed then
      mat.skinLine({ { lx + 1, 11 + bob }, { lx + 2.5, 10 + bob }, { lx + 3.5, 11 + bob } }, goldDark, 0.35)
      mat.skinLine({ { lx + 1, 15 + bob }, { lx + 1, 13 + bob } }, "#526174", 0.35)
      mat.skinLine({ { lx + 3.5, 10.5 + bob }, { lx + 3.5, 12 + bob } }, steelDark, 0.35)
      mat.skinLine({ { lx + 3.9, 10.5 + bob }, { lx + 3.9, 12 + bob } }, steelLight, 0.25)
      mat.skinLine({ { lx + 0.5, 15 + bob }, { lx + 4.7, 15 + bob } }, steelMid, 0.4)
    end
  end

  -- 4. Gothic Cuirass & Tabard
  vg.setFillGradient(polishedSteel)
  vg.fillPolygon({ { -9, -5 + bob }, { 9, -5 + bob }, { 6.5, 7 + bob }, { -6.5, 7 + bob } })
  for _, side in ipairs({ -1, 1 }) do
    mat.skinLine({ { side * 7.8, -4 + bob }, { side * 6.3, 3.4 + bob } }, goldDark, 0.8)
    mat.skinLine({ { side * 7.4, -4 + bob }, { side * 6, 3.4 + bob } }, goldLight, 0.35)
    if isDetailed then
      vg.setFillColor(steelHighlight)
      vg.fillRect(side * 7.3 - 0.25, -3.2 + bob, 0.5, 0.5)
      vg.fillRect(side * 6.4 - 0.25, 2 + bob, 0.5, 0.5)
    end
  end
  vg.setFillColor(steelDark)
  vg.beginPath()
  vg.moveTo(-6.5, 4.5 + bob); vg.lineTo(6.5, 4.5 + bob); vg.lineTo(6.5, 7 + bob); vg.lineTo(-6.5, 7 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(steelDark); vg.setLineWidth(1.4); vg.stroke()

  -- Gorget
  vg.setFillColor(steelLight); vg.fillRect(-5, -6.5 + bob, 10, 2.2)
  vg.setStrokeColor(goldTrim); vg.setLineWidth(0.9); vg.strokeRect(-5, -6.5 + bob, 10, 2.2)

  -- Tabard
  vg.setFillGradient(mat.skinGradient(-5, bob, 10, 0, tabardShadow, tabardCol, tabardHighlight))
  vg.fillPolygon({ { -5.2, -5 + bob }, { 5.2, -5 + bob }, { 4.2, 8.5 + bob }, { -4.2, 8.5 + bob } })
  vg.setFillColor(tabardShadow)
  vg.fillPolygon({ { -5.2, -5 + bob }, { -3.8, -5 + bob }, { -3.0, 8.5 + bob }, { -4.2, 8.5 + bob } })
  vg.fillPolygon({ { 5.2, -5 + bob }, { 3.8, -5 + bob }, { 3.0, 8.5 + bob }, { 4.2, 8.5 + bob } })
  if isDetailed then
    for _, side in ipairs({ -1, 1 }) do
      mat.skinLine({ { side * 4.6, -4.5 + bob }, { side * 3.8, 7.8 + bob } }, "#8b775355", 0.3)
      mat.skinLine({ { side * 3.7, 1.8 + bob }, { side * 3.2, 7.8 + bob } }, tabardHighlight, 0.35)
    end
    mat.skinLine({ { -3.5, 8 + bob }, { 3.5, 8 + bob } }, goldTrim, 0.35)
  end

  -- Heraldic Cross & Shield
  vg.setFillGradient(mat.skinGradient(-4.3, -4.4 + bob, 8.6, 8, goldDark, tabardGold, goldLight))
  vg.fillRect(-1.7, -4.4 + bob, 3.4, 10.8)
  vg.fillRect(-4.3, -2.0 + bob, 8.6, 3.4)
  vg.setFillGradient(mat.skinGradient(-3.8, -4 + bob, 7.6, 8, crossShadow, tabardCross, crossLight))
  vg.fillRect(-1.2, -4.0 + bob, 2.4, 10)
  vg.fillRect(-3.8, -1.5 + bob, 7.6, 2.4)
  vg.setFillColor(goldLight); vg.fillRect(-0.5, -0.7 + bob, 1.0, 0.8)

  mat.skinPolygon(
    { { -3.4, -3.5 + bob }, { 3.4, -3.5 + bob }, { 2.7, 1.6 + bob }, { 0, 3.5 + bob }, { -2.7, 1.6 + bob } },
    mat.skinGradient(-3.4, -3.5 + bob, 6.8, 6, crossShadow, tabardCross, "#bb5a4b"),
    tabardGold, 0.55
  )
  mat.skinLine({ { 0, -2.6 + bob }, { 0, 2 + bob } }, "#f3dd9d", 0.85)
  mat.skinLine({ { -1.9, -1 + bob }, { 1.9, -1 + bob } }, "#f3dd9d", 0.85)
  if isDetailed then
    mat.skinLine({ { -2.8, -3 + bob }, { 2.8, -3 + bob }, { 2.2, 1.1 + bob } }, goldLight, 0.3)
    mat.skinSprig(-3.3, 3 + bob, 4.2, -0.18, "#ac8e54", true)
    mat.skinSprig(3.3, 3 + bob, 4.2, 0.18, "#ac8e54", true)
    vg.setStrokeColor("#acb6c1"); vg.setLineWidth(0.32)
    for _, sx in ipairs({ -7, 6 }) do
      for row = 0, 4 do
        vg.beginPath()
        vg.arc(sx + (row % 2) * 0.4, bob - 3 + row * 1.15, 0.55, 0, math_pi * 1.8, false, 10)
        vg.stroke()
      end
    end
  end

  -- Belt, Diagonal Baldric, Buckle & Oath Parchment
  vg.setFillGradient(mat.skinGradient(-7, 4.5 + bob, 0, 3.2, leatherLight, leather, leatherDark))
  vg.fillRect(-7, 4.5 + bob, 14, 3.2)
  vg.setStrokeColor(leather); vg.setLineWidth(2.4)
  vg.polyline({ { -6, -4 + bob }, { 5, 5 + bob } })
  mat.skinLine({ { -5.9, -4.5 + bob }, { 5.3, 4.6 + bob } }, leatherLight, 0.45)
  if isDetailed then
    mat.skinLine({ { -6.3, 5 + bob }, { -3.3, 5 + bob } }, leatherLight, 0.3)
    mat.skinLine({ { 3.3, 5 + bob }, { 6.3, 5 + bob } }, leatherLight, 0.3)
    for i = 0, 3 do
      local x = -4.8 + i * 2.4
      local y = -3 + i * 1.96 + bob
      mat.skinLine({ { x, y }, { x + 0.3, y - 0.35 } }, "#d3b57b", 0.25)
    end
  end
  vg.setFillColor(steelLight)
  vg.fillRect(-3, -1.8 + bob, 1.2, 1.2)
  vg.fillRect(1, 1.6 + bob, 1.2, 1.2)

  vg.setFillGradient(polishedGold); vg.fillRect(-2.8, 4.0 + bob, 5.6, 4.2)
  vg.setFillColor(leatherDark); vg.fillRect(-1.5, 4.8 + bob, 3.0, 2.4)
  vg.setFillColor(goldLight); vg.fillRect(-0.5, 4.8 + bob, 1.0, 2.4)
  vg.setFillColor(goldGlint); vg.fillRect(-2.2, 4.2 + bob, 1.2, 1.0)

  mat.skinPolygon({ { -6, 6 + bob }, { -3.7, 6 + bob }, { -3.2, 11 + bob }, { -4.6, 10.4 + bob }, { -5.7, 11 + bob } }, "#d9c5a0", "#776448", 0.4)
  mat.skinGem(-5, 6 + bob, 1.35, "#712639", "#c8605c", goldDark)
  if isDetailed then
    mat.skinLine({ { -5, 8 + bob }, { -4, 8.2 + bob } }, "#806c52", 0.3)
    mat.skinLine({ { -4.8, 9 + bob }, { -3.9, 9.2 + bob } }, "#806c52", 0.3)
  end

  -- 5. Rear Arm & Pauldron
  vg.setFillColor(steelDark); vg.fillRect(-11, -3 + bob, 4, 8)
  vg.setFillColor(steelMid); vg.fillRect(-10.5, -2 + bob, 3.5, 6)
  vg.setFillGradient(polishedGold)
  vg.beginPath()
  vg.moveTo(-7, -6 + bob); vg.lineTo(-14, -3 + bob); vg.lineTo(-13, 2 + bob); vg.lineTo(-8, 0 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(steelDark); vg.setLineWidth(1.2); vg.stroke()
  vg.setFillColor(goldLight); vg.fillRect(-12, -4.5 + bob, 4, 1)
  if isDetailed then
    mat.skinLine({ { -12.9, -2.5 + bob }, { -12.3, 0.7 + bob }, { -9, 0.2 + bob } }, goldDark, 0.45)
    mat.skinLine({ { -12.5, -2.5 + bob }, { -11.9, 0.1 + bob }, { -9, -0.3 + bob } }, goldLight, 0.3)
  end

  -- 6. Greathelm
  local function helmPath()
    vg.beginPath()
    vg.moveTo(-5.5, -6 + bob)
    vg.lineTo(6.5, -6 + bob)
    vg.lineTo(7.5, -14 + bob)
    vg.lineTo(-4.5, -15.5 + bob)
    vg.lineTo(-7.0, -9 + bob)
    vg.closePath()
  end
  vg.setFillGradient(polishedSteel)
  helmPath()
  vg.fill()
  vg.setStrokeColor(steelDark); vg.setLineWidth(1.4); vg.stroke()

  vg.clip(function() helmPath(); vg.fill() end, function()
    mat.skinPolygon({ { -4.3, -14.8 + bob }, { 6.7, -13.5 + bob }, { 6.2, -12.4 + bob }, { -4.8, -13.7 + bob } }, "#edf6ff28")
    if isDetailed then
      mat.skinLine({ { -3.3, -14.5 + bob }, { 5.6, -13.4 + bob } }, steelLight, 0.35)
      mat.skinLine({ { -3, -7 + bob }, { 0.6, -7 + bob } }, steelLight, 0.35)
    end
  end)

  vg.setFillGradient(mat.skinGradient(-7, -12 + bob, 5.5, 0, steelDark, "#425369", steelMid))
  vg.fillPolygon({ { -5.5, -6 + bob }, { -1.5, -6 + bob }, { -1.5, -14.5 + bob }, { -4.5, -15.5 + bob }, { -7.0, -9 + bob } })
  vg.setFillColor(steelLight)
  vg.fillPolygon({ { -1.2, -15.5 + bob }, { 2.8, -15 + bob }, { 2.2, -6 + bob }, { -0.8, -6 + bob } })
  vg.setStrokeColor(steelHighlight); vg.setLineWidth(0.8)
  vg.polyline({ { 0.5, -15.2 + bob }, { 0.5, -6.5 + bob } })

  -- Brass visor cross
  vg.setFillColor("#151b23"); vg.fillRect(0.5, -13.8 + bob, 6.2, 7.8)
  vg.setFillGradient(polishedGold); vg.fillRect(1.5, -13.5 + bob, 2.2, 7.5)
  vg.setFillColor(goldLight); vg.fillRect(1.8, -13.5 + bob, 0.9, 7.5)
  vg.setFillGradient(polishedGold); vg.fillRect(-2.5, -10.5 + bob, 9.2, 2.4)
  vg.setFillColor(goldLight); vg.fillRect(-2.5, -10.5 + bob, 9.2, 0.8)
  vg.setFillColor(goldGlint)
  vg.fillRect(2.0, -13.2 + bob, 1.0, 1.0)
  vg.fillRect(2.0, -6.8 + bob, 1.0, 1.0)
  vg.fillRect(-2.2, -10.0 + bob, 1.0, 1.0)

  if isDetailed then
    mat.skinLine({ { 2.9, -12.9 + bob }, { 2.9, -11.1 + bob } }, goldDark, 0.3)
    mat.skinLine({ { 2.9, -7.8 + bob }, { 2.9, -7.2 + bob } }, goldDark, 0.3)
    for _, y in ipairs({ -12.7, -8 }) do
      vg.setFillColor(steelDark); vg.fillRect(-3.5, y + bob, 0.85, 0.85)
      vg.setFillColor(steelLight); vg.fillRect(-3.4, y + bob, 0.4, 0.4)
    end
  end

  -- Eye slit
  local glowCol = isDashing and "#ffffff" or eyeGlow
  vg.setFillColor("#080d13"); vg.fillRect(2.6, -10.4 + bob, 4.0, 1.8)
  vg.setFillColor(glowCol); vg.fillRect(2.8, -10.1 + bob, 3.6, 1.2)
  vg.setFillColor("#ffffff"); vg.fillRect(4.6, -10.1 + bob, 1.5, 1.2)

  vg.setFillColor(steelDark)
  vg.fillRect(4.8, -7.8 + bob, 0.9, 0.9)
  vg.fillRect(6.0, -7.8 + bob, 0.9, 0.9)
  vg.fillRect(5.4, -6.5 + bob, 0.9, 0.9)

  -- Plume
  local plumeSway = isMoving and math_sin(walkCycle) * 3.2 or math_sin(tFrame * 0.08) * 1.6
  vg.setFillGradient(mat.skinGradient(-15 - plumeSway, -19 + bob, 12, 5, cCol.capeInner or "#2c1045", plumeCol, plumeHigh))
  vg.beginPath()
  vg.moveTo(-3, -15 + bob)
  vg.quadraticCurveTo(-9 - plumeSway, -22 + bob, -17 - math_abs(plumeSway * 1.3), -15 + bob + plumeSway, 10)
  vg.quadraticCurveTo(-9 - plumeSway * 0.5, -13.5 + bob, -4, -13.5 + bob, 10)
  vg.closePath()
  vg.fill()

  local function upperPlumePath()
    vg.beginPath()
    vg.moveTo(-2.5, -15.5 + bob)
    vg.quadraticCurveTo(-7 - plumeSway * 0.9, -20.5 + bob, -14 - math_abs(plumeSway * 1.1), -17 + bob + plumeSway * 0.8, 10)
    vg.quadraticCurveTo(-6 - plumeSway * 0.4, -15 + bob, -3.5, -14.2 + bob, 10)
    vg.closePath()
  end
  vg.setFillGradient(mat.skinGradient(-13 - plumeSway, -19 + bob, 11, 4, plumeCol, plumeHigh, plumeGlint))
  upperPlumePath()
  vg.fill()

  if isDetailed then
    vg.clip(function() upperPlumePath(); vg.fill() end, function()
      mat.skinLine({ { -13 - math_abs(plumeSway * 1.1), -17.1 + bob + plumeSway * 0.8 }, { -7 - plumeSway * 0.5, -16.7 + bob }, { -3.4, -15 + bob } }, plumeGlint, 0.35)
      for i = 0, 4 do
        mat.skinLine({ { -4 - i * 1.5 - plumeSway * 0.4, -16 + bob }, { -5 - i * 1.7 - plumeSway * 0.6, -18 + bob + i * 0.25 } }, plumeGlint, 0.3)
        mat.skinLine({ { -4.3 - i * 1.5 - plumeSway * 0.4, -15.7 + bob }, { -5.4 - i * 1.7 - plumeSway * 0.6, -17.5 + bob + i * 0.25 } }, plumeCol, 0.25)
      end
    end)
  end

  vg.setFillColor(plumeGlint)
  vg.fillCircle(-2.8, -14.8 + bob, 1.0, 10)

  if isDetailed then
    for i = 0, 4 do
      mat.skinLine({ { -4 - i * 1.5 - plumeSway * 0.4, -16 + bob }, { -5 - i * 1.7 - plumeSway * 0.6, -18 + bob + i * 0.25 } }, plumeGlint, 0.35)
    end
    mat.skinLine({ { -4, -13 + bob }, { -5, -10 + bob }, { -3, -8 + bob } }, "#95a8b9", 0.4)
    mat.skinLine({ { -3.8, -12.7 + bob }, { -4.5, -10 + bob } }, "#182231", 0.35)
  end

  -- 7. Front Pauldron
  vg.setFillGradient(polishedSteel)
  vg.fillPolygon({ { 5, -6 + bob }, { 13.5, -4 + bob }, { 11.5, 2.5 + bob }, { 4, 0 + bob } })
  vg.setFillGradient(mat.skinGradient(4.5, -6 + bob, 9, 3, steelMid, steelLight, steelHighlight))
  vg.beginPath()
  vg.moveTo(5, -6 + bob); vg.lineTo(13.5, -4 + bob); vg.lineTo(12.0, -1.5 + bob); vg.lineTo(4.5, -3.5 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(goldTrim); vg.setLineWidth(1.6); vg.stroke()
  vg.setFillColor(steelHighlight); vg.fillRect(9, -4.5 + bob, 3, 1)

  mat.skinPolygon({ { 5, -1 + bob }, { 12, 0 + bob }, { 10.5, 3.3 + bob }, { 5.4, 1.5 + bob } }, polishedSteel, goldDark, 0.65)
  mat.skinGem(9, -2 + bob, 1.5, "#72521e", "#e6cd80", goldLight)
  if isDetailed then
    mat.skinLine({ { 5.8, -2.8 + bob }, { 11.8, -1.2 + bob } }, goldDark, 0.45)
    mat.skinLine({ { 6, -3.2 + bob }, { 12, -1.6 + bob } }, goldLight, 0.3)
    mat.skinLine({ { 6.3, -4.3 + bob }, { 7, -3.8 + bob }, { 7.8, -4 + bob } }, steelMid, 0.3)
    vg.setFillColor(goldGlint)
    vg.fillRect(5.6, -3.8 + bob, 0.55, 0.55)
    vg.fillRect(11.6, -2.3 + bob, 0.55, 0.55)
    mat.skinSprig(7, 0.8 + bob, 3, -0.65, "#e5ddc4", true)
    mat.skinLine({ { 10, 1 + bob }, { 11, 1.3 + bob } }, "#e9edf0", 0.4)
  end

  -- 8. Arms & Hammer Grip
  if isDashing then
    drawConsecratedPlate(bob, tFrame)
    mat.skinLine({ { -9, 0 + bob }, { -6, 5 + bob }, { 2, 7 + bob } }, steelDark, 4.5)
    mat.skinLine({ { 9, 0 + bob }, { 7, 3 + bob }, { 4, 4 + bob } }, steelLight, 4)
    drawChargeGrip(cCol, evolvedHammer, bob, tFrame, isDetailed)
  elseif isHammerAttacking then
    local p = math_max(0, math_min(1, hammerProgress))
    local hX, hY, hAngle = 0, 0, 0
    local runeGlow = 1.0
    local showSmear = false
    local smearAlpha = 0

    if p < 0.32 then
      local tWind = p / 0.32
      hX = -2 + tWind * 6
      hY = -8 - tWind * 14
      hAngle = -0.75 - tWind * 0.95
      runeGlow = 1.0 + math_sin(tWind * math_pi) * 1.5
      vg.setFillColor(1, 235/255, 150/255, 0.15 + tWind * 0.35)
      vg.fillCircle(hX - 2, hY - 14, 14 + tWind * 6, 22)

      vg.setFillColor(steelDark); vg.fillRect(-2, -8 + bob, 5, 5)
      vg.setFillColor(steelMid); vg.fillRect(-1, -12 + bob, 4.5, 6)
      vg.setFillColor(goldTrim); vg.fillRect(0, -14 + bob, 3, 3)

      vg.setFillColor(steelMid); vg.fillRect(5, -6 + bob, 5, 5)
      vg.setFillColor(steelLight); vg.fillRect(6, -11 + bob, 4.5, 6.5)
      vg.setFillColor(steelDark); vg.fillRect(6.5, -15 + bob, 4.5, 4.5)
      vg.setFillColor(goldTrim); vg.fillRect(7.5, -15 + bob, 3.5, 3.0)
      vg.setFillColor(goldLight); vg.fillRect(8.5, -14.5 + bob, 1.5, 1.5)
    elseif p < 0.58 then
      local tSlam = (p - 0.32) / 0.26
      local easeSlam = tSlam ^ 2.2
      hX = 4 + easeSlam * 16
      hY = -22 + easeSlam * 34
      hAngle = -1.70 + easeSlam * 2.82
      runeGlow = 2.0
      if tSlam < 0.85 then
        showSmear = true
        smearAlpha = 1.0 - tSlam
      else
        -- Deterministic vibration at impact (smooth at 120-240 FPS)
        hX = hX + math_sin(tFrame * 2.7) * 1.0
        hY = hY + math_cos(tFrame * 3.1) * 1.0
      end
      vg.setFillColor(steelDark); vg.fillRect(3, -4 + bob + easeSlam * 4, 4.5, 6)
      vg.setFillColor(goldTrim); vg.fillRect(4, 1 + bob + easeSlam * 6, 3, 3)
      vg.setFillColor(steelMid); vg.fillRect(7, -4 + bob + easeSlam * 6, 5, 7)
      vg.setFillColor(steelLight); vg.fillRect(8, -3 + bob + easeSlam * 6, 2, 6)
      vg.setFillColor(steelDark); vg.fillRect(9, 2 + bob + easeSlam * 8, 4.5, 4.5)
      vg.setFillColor(goldTrim); vg.fillRect(9.5, 3 + bob + easeSlam * 8, 3.5, 3.0)
      vg.setFillColor(goldLight); vg.fillRect(10.5, 3.5 + bob + easeSlam * 8, 1.5, 1.5)
    else
      local tRec = (p - 0.58) / 0.42
      if tRec < 0.40 then
        hX, hY, hAngle = 20, 12, 1.12
        runeGlow = 1.2 - tRec
        vg.setFillColor(steelMid); vg.fillRect(6, bob, 5, 6)
        vg.setFillColor(steelDark); vg.fillRect(8, 5 + bob, 4.5, 4)
        vg.setFillColor(goldTrim); vg.fillRect(9, 6 + bob, 3, 2.5)
      else
        local tRet = (tRec - 0.40) / 0.60
        local easeRet = math_sin(tRet * math_pi * 0.5)
        hX = 20 - easeRet * 22
        hY = 12 - easeRet * 15
        hAngle = 1.12 - easeRet * 1.70
        vg.setFillColor(steelMid); vg.fillRect(6, -2 + bob, 4.5, 7.5)
        vg.setFillColor(steelLight); vg.fillRect(7, -1.5 + bob, 1.8, 6.5)
        vg.setFillColor(steelDark); vg.fillRect(6.5, 3 + bob, 4.5, 3.5)
        vg.setFillColor(goldTrim); vg.fillRect(7.5, 4 + bob, 2.2, 2.0)
      end
    end

    if showSmear then
      if evolvedHammer then
        vg.setStrokeColor(243/255, 156/255, 18/255, smearAlpha * 0.85)
      else
        vg.setStrokeColor(241/255, 196/255, 15/255, smearAlpha * 0.75)
      end
      vg.setLineWidth(11)
      vg.beginPath(); vg.arc(hX - 8, hY - 6, 26, hAngle - 1.0, hAngle + 0.15, false, 20); vg.stroke()

      vg.setStrokeColor(1, 1, 1, smearAlpha * 0.95)
      vg.setLineWidth(5)
      vg.beginPath(); vg.arc(hX - 8, hY - 6, 26, hAngle - 0.8, hAngle + 0.05, false, 18); vg.stroke()
    end

    vg.push()
    vg.translate(hX, hY + bob)
    vg.rotate(hAngle)
    M.drawHammer(cCol, evolvedHammer, runeGlow, isDetailed)
    vg.pop()
  else
    vg.setFillColor(steelMid); vg.fillRect(6, -2 + bob, 4.5, 7.5)
    vg.setFillColor(steelLight); vg.fillRect(7, -1.5 + bob, 1.8, 6.5)
    vg.setFillColor(steelHighlight); vg.fillRect(7.5, -1.0 + bob, 0.7, 5.0)
    vg.setFillColor(steelDark); vg.fillRect(6.5, 3 + bob, 4.5, 3.5)
    vg.setFillColor(goldTrim); vg.fillRect(7.5, 4 + bob, 2.2, 2.0)
    vg.setFillColor(goldLight); vg.fillRect(8.0, 4.2 + bob, 1.0, 1.0)
    if isDetailed then
      mat.skinLine({ { 6.7, 0.4 + bob }, { 9.9, 0.4 + bob } }, steelDark, 0.4)
      mat.skinLine({ { 6.9, 0.8 + bob }, { 9.8, 0.8 + bob } }, steelLight, 0.3)
      mat.skinLine({ { 9.3, 3.4 + bob }, { 9.3, 5.9 + bob } }, steelMid, 0.35)
      mat.skinLine({ { 10.1, 3.4 + bob }, { 10.1, 5.9 + bob } }, steelMid, 0.35)
    end
  end

  if isDashing then
    vg.pop()
    if dashY >= -0.3 then rolandUlt.drawRolandBarrier(dashX, dashY, dashAge, bob) end
  end

  if isRetaliating then
    if isDashing then
      vg.setStrokeColor(1, 220/255, 137/255, 0.65)
    else
      vg.setStrokeColor(0, 206/255, 201/255, 0.85)
    end
    vg.setLineWidth(2.2)
    vg.beginPath()
    for g = 0, 5 do
      local ga = (g * math_pi / 3) + tFrame * 0.05
      local gx = math_cos(ga) * 20
      local gy = math_sin(ga) * 20 + bob
      if g == 0 then vg.moveTo(gx, gy) else vg.lineTo(gx, gy) end
    end
    vg.closePath()
    vg.stroke()
  end
end

return M
