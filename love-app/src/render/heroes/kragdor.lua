-- Kragdor (BARBARIAN) procedural GPU vector renderer.
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local kragdorUlt = require("src.render.kragdorUlt")
local kragdorAxe = require("src.render.heroes.kragdorAxe")

local math_sin = math.sin
local math_abs = math.abs
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

function M.draw(charDef, state, opts)
  opts = opts or {}
  local bob = opts.bob or 0
  local legSwing = opts.legSwing or 0
  local capeWave = opts.capeWave or 0
  local tFrame = opts.tFrame or 0
  local isMoving = opts.isMoving or false
  local walkCycle = opts.walkCycle or 0
  local scale = opts.scale or 1
  local isBerserk = opts.isBerserk or false
  local berserkTimer = opts.berserkTimer or 0

  local roarPose = isBerserk and kragdorUlt.getRoarPose(berserkTimer) or 0
  bob = bob + roarPose * 1.5
  capeWave = capeWave + roarPose * 3

  local cCol = (charDef and charDef.color) or {}
  local skinCol = cCol.skin or "#c67846"
  local skinShadow = cCol.skinShadow or "#8e4823"
  local skinHigh = cCol.skinHighlight or "#df8b56"
  local scarCol = cCol.scar or "#ba5338"
  local runeCol = isBerserk and "#ffe5ae" or "#b58652"
  local runeGlow = isBerserk and (cCol.tattooGlow or "#ff7675") or "rgba(243, 156, 18, 0.45)"
  local hairCol = cCol.hair or "#d35400"
  local hairDark = cCol.hairDark or "#962d1d"
  local hairHigh = cCol.hairHighlight or "#e67e22"
  local capeCol = cCol.cape or "#7f1d1d"
  local capeInner = cCol.capeInner or "#1e110c"
  local furBase = cCol.furBase or "#36211a"
  local furHigh = cCol.furHighlight or "#5d3a2d"
  local boneCol = cCol.bone or "#e2d7c5"
  local boneLight = cCol.boneLight or "#f5eee1"
  local boneDark = cCol.boneDark or "#a19582"
  local hornTip = cCol.hornTip or "#2b221a"
  local leatherDark = cCol.leatherDark or "#1a120e"
  local leatherMid = cCol.armor or "#2c1e18"
  local leatherLight = cCol.leatherLight or "#5a3a2a"
  local axeSteelLight = cCol.axeSteelLight or "#b2bec3"
  local ironCol = cCol.iron or "#47535e"
  local brassCol = cCol.brass or "#f39c12"
  local isDetailed = scale >= 1.5
  local hideMaterial = mat.skinGradient(-14, bob, 24, 13, "#1c181b", furBase, "#8b7561")

  if isBerserk then
    kragdorUlt.drawFury(berserkTimer, tFrame, bob, state and state.effectHeadroom)
  end

  -- 1. Heavy beast hide cape with serrated edge & rim light
  vg.setFillColor(capeInner)
  vg.beginPath()
  vg.moveTo(-6, -1 + bob)
  vg.lineTo(-16 - math_abs(capeWave * 1.2), 17 + bob)
  vg.lineTo(-8 - math_abs(capeWave * 0.7), 19 + bob)
  vg.lineTo(-1, 17 + bob)
  vg.lineTo(4, -1 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillGradient(mat.skinGradient(-16, bob, 19, 16, capeInner, capeCol, "#985653"))
  vg.beginPath()
  vg.moveTo(-6, -2 + bob)
  vg.lineTo(-15 - math_abs(capeWave * 1.1), 15 + bob)
  vg.lineTo(-11 - math_abs(capeWave * 0.8), 12 + bob)
  vg.lineTo(-13 - math_abs(capeWave * 1.0), 18 + bob)
  vg.lineTo(-7 - math_abs(capeWave * 0.6), 16 + bob)
  vg.lineTo(-9 - math_abs(capeWave * 0.7), 19 + bob)
  vg.lineTo(-2, 17 + bob)
  vg.lineTo(4, -2 + bob)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor("#3d0c0c")
  vg.setLineWidth(1.2)
  vg.stroke()

  vg.setStrokeColor(isBerserk and "rgba(255, 118, 117, 0.8)" or "rgba(231, 76, 60, 0.35)")
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(-15 - math_abs(capeWave * 1.1), 14 + bob)
  vg.lineTo(-13 - math_abs(capeWave * 1.0), 18 + bob)
  vg.lineTo(-9 - math_abs(capeWave * 0.7), 19 + bob)
  vg.stroke()

  for tuft = 0, 6 do
    local tx = -14 + tuft * 2.1 - math_abs(capeWave) * (1 - tuft * 0.12)
    local ty = 12 + bob + math_sin(tuft * 0.7) * 2
    mat.skinPolygon({
      { tx - 1.5, ty - 3 },
      { tx + 1.8, ty - 2 },
      { tx + 1.1, ty + 2.5 },
      { tx, ty + 1 },
      { tx - 1.1, ty + 3.3 }
    }, hideMaterial, "#241c19", 0.45)
    mat.skinLine({ { tx - 0.5, ty - 1.2 }, { tx, ty + 1.5 } }, "#bea58a", 0.45)
  end

  -- 2. Dorsal holstered colossus axe (shown at rest / preview)
  local showBackAxe
  if state and state.showDorsalAxe ~= nil then
    showBackAxe = state.showDorsalAxe
  else
    showBackAxe = not (state and state.isAxeOrbiting)
  end
  if showBackAxe then
    vg.push()
    vg.translate(-3, -2 + bob)
    vg.rotate(-0.55)
    kragdorAxe.draw(cCol, {
      isEvolved = state and not not state.evolvedAxe or false,
      isBerserk = isBerserk
    })
    vg.pop()
  end

  -- 3. Heavy legs, crossed leather laces & bear-fur boots
  local legLeftX = -7.5 - legSwing * 0.45
  local legRightX = 2.0 + legSwing * 0.45

  vg.setFillColor(leatherDark)
  vg.fillRect(legLeftX, 6.5 + bob, 5.5, 8.5)
  vg.fillRect(legRightX, 6.5 + bob, 5.5, 8.5)

  vg.setFillColor(leatherMid)
  vg.fillRect(legLeftX + 0.8, 7.0 + bob, 3.8, 8.0)
  vg.fillRect(legRightX + 0.8, 7.0 + bob, 3.8, 8.0)

  mat.skinLine({ { legLeftX, 8.5 + bob }, { legLeftX + 5.5, 11.5 + bob } }, "#8d5524", 1.4)
  mat.skinLine({ { legLeftX + 5.5, 8.5 + bob }, { legLeftX, 11.5 + bob } }, "#8d5524", 1.4)
  mat.skinLine({ { legRightX, 8.5 + bob }, { legRightX + 5.5, 11.5 + bob } }, "#8d5524", 1.4)
  mat.skinLine({ { legRightX + 5.5, 8.5 + bob }, { legRightX, 11.5 + bob } }, "#8d5524", 1.4)

  vg.setFillColor("#141210")
  vg.fillRect(legLeftX - 1.0, 12.5 + bob, 7.0, 4.0)
  vg.fillRect(legRightX - 1.0, 12.5 + bob, 7.0, 4.0)

  vg.setFillColor(ironCol)
  vg.fillRect(legLeftX - 0.5, 14.2 + bob, 5.5, 1.8)
  vg.fillRect(legRightX - 0.5, 14.2 + bob, 5.5, 1.8)

  vg.setFillColor("#ffffff")
  vg.fillRect(legLeftX + 0.2, 14.2 + bob, 1.2, 1.0)
  vg.fillRect(legRightX + 0.2, 14.2 + bob, 1.2, 1.0)

  for _, lx in ipairs({ legLeftX, legRightX }) do
    mat.skinPolygon({
      { lx + 0.5, 9.6 + bob },
      { lx + 3.7, 10 + bob },
      { lx + 3.5, 12.5 + bob },
      { lx + 0.8, 12.2 + bob }
    }, "#65503c", "#241e19", 0.4)
    if isDetailed then
      for stitch = 0, 2 do
        mat.skinLine({
          { lx + 1 + stitch * 0.9, 10 + bob },
          { lx + 0.8 + stitch * 0.9, 10.8 + bob }
        }, "#bc9a6c", 0.3)
      end
    end
  end

  -- 4. Muscular V-Taper torso
  vg.setFillGradient(mat.skinGradient(-11, -5 + bob, 23, 9, skinShadow, skinCol, "#e3a675"))
  vg.beginPath()
  vg.moveTo(-11.0, -5 + bob)
  vg.lineTo(11.0, -5 + bob)
  vg.lineTo(6.5, 7 + bob)
  vg.lineTo(-6.5, 7 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(skinShadow)
  vg.beginPath()
  vg.moveTo(-8.5, 0.5 + bob)
  vg.quadraticCurveTo(-4.5, 2.5 + bob, -0.5, 0.5 + bob)
  vg.lineTo(-0.5, 2.0 + bob)
  vg.quadraticCurveTo(-4.5, 3.8 + bob, -8.5, 1.8 + bob)
  vg.closePath()
  vg.fill()

  vg.beginPath()
  vg.moveTo(0.5, 0.5 + bob)
  vg.quadraticCurveTo(4.5, 2.5 + bob, 8.5, 0.5 + bob)
  vg.lineTo(8.5, 1.8 + bob)
  vg.quadraticCurveTo(4.5, 3.8 + bob, 0.5, 2.0 + bob)
  vg.closePath()
  vg.fill()

  vg.fillRect(-0.6, -3.5 + bob, 1.2, 7.5)

  vg.setFillColor(skinHigh)
  vg.fillRect(-8.0, -4.0 + bob, 6.5, 1.6)
  vg.fillRect(1.5, -4.0 + bob, 6.5, 1.6)

  -- Diagonal chest war scar + sutures
  vg.setStrokeColor(scarCol)
  vg.setLineWidth(1.3)
  vg.beginPath()
  vg.moveTo(-7.0, -3.5 + bob)
  vg.lineTo(-2.0, 1.5 + bob)
  vg.stroke()

  mat.skinLine({ { -6.0, -3.0 + bob }, { -4.8, -1.8 + bob } }, "#f5eee1", 0.8)
  mat.skinLine({ { -4.2, -1.0 + bob }, { -3.0, 0.2 + bob } }, "#f5eee1", 0.8)

  -- Runic tattoos
  local runeW = isBerserk and 1.6 or 1.0
  mat.skinLine({
    { -7, -2 + bob },
    { -3, 0 + bob },
    { -5, 3 + bob },
    { -1, 5 + bob }
  }, runeCol, runeW)
  mat.skinLine({
    { 1, -3 + bob },
    { 5, -1 + bob },
    { 3, 2 + bob }
  }, runeCol, runeW)

  if isBerserk then
    vg.push()
    vg.setFillColor(runeGlow)
    vg.fillRect(-4.5, -0.5 + bob, 3.2, 3.2)
    vg.fillRect(1.8, -1.5 + bob, 3.2, 3.2)
    vg.setFillColor("#ffffff")
    vg.fillRect(-3.5, 0.2 + bob, 1.5, 1.5)
    vg.fillRect(2.5, -0.8 + bob, 1.5, 1.5)
    vg.pop()
  end

  if isDetailed or isBerserk then
    local intensity = isBerserk and (0.65 + math_sin(tFrame * 0.12) * 0.25) or 0.55
    local ink = isBerserk and { 1, 215 / 255, 154 / 255, intensity } or "#835b3b"
    mat.skinLine({ { -7, -2 + bob }, { -8, -0.2 + bob }, { -6, 1 + bob } }, ink, 0.55)
    mat.skinLine({ { 5, -1 + bob }, { 7, -2.5 + bob }, { 7.5, -0.3 + bob } }, ink, 0.55)
    mat.skinLine({ { 3, 2 + bob }, { 5, 3 + bob }, { 4.3, 4 + bob } }, ink, 0.55)
  end

  -- Cross leather X-harness & bronze amber brooch
  mat.skinLine({ { -9.5, -4 + bob }, { 6.5, 6.5 + bob } }, leatherDark, 2.4)
  mat.skinLine({ { 9.5, -4 + bob }, { -6.5, 6.5 + bob } }, leatherDark, 2.4)
  mat.skinLine({ { -9.0, -4.5 + bob }, { 6.0, 6.0 + bob } }, leatherLight, 1.0)

  vg.setFillColor("#d35400")
  vg.beginPath()
  vg.arc(0, 1 + bob, 3.0, 0, TAU)
  vg.fill()
  vg.setStrokeColor(brassCol)
  vg.setLineWidth(1.0)
  vg.stroke()

  vg.setFillColor(isBerserk and "#ffffff" or "#f1c40f")
  vg.fillRect(-1.2, -0.2 + bob, 2.4, 2.4)
  vg.setFillColor("#ffffff")
  vg.fillRect(-0.6, -0.2 + bob, 1.0, 1.0)

  -- War belt & iron buckle
  vg.setFillColor(leatherDark)
  vg.fillRect(-7.5, 4.5 + bob, 15, 3.4)
  vg.setFillColor(leatherMid)
  vg.fillRect(-7.0, 5.0 + bob, 14, 1.2)

  vg.setFillColor(ironCol)
  vg.fillRect(-3.0, 3.8 + bob, 6.0, 4.6)
  vg.setFillColor(brassCol)
  vg.fillRect(-1.8, 4.6 + bob, 3.6, 3.0)
  vg.setFillColor(ironCol)
  vg.fillRect(-0.8, 5.2 + bob, 1.6, 1.8)

  mat.skinGem(0, 5.8 + bob, 1.6, "#69402a", "#d8b77b", "#ac8d59")

  -- 5. Back skull pauldron with ivory fang
  vg.setFillColor(boneCol)
  vg.beginPath()
  vg.moveTo(-11, -6 + bob)
  vg.quadraticCurveTo(-16, -4 + bob, -14, 1 + bob)
  vg.lineTo(-8, -1 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor("#14100d")
  vg.fillCircle(-11.5, -2.5 + bob, 1.8)

  vg.setFillColor(boneLight)
  vg.beginPath()
  vg.moveTo(-13, -3 + bob)
  vg.lineTo(-18, -7.5 + bob)
  vg.lineTo(-11, -6 + bob)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(boneDark)
  vg.setLineWidth(1.0)
  vg.stroke()

  vg.setFillColor("#ffffff")
  vg.fillRect(-17.5, -7.2 + bob, 1.4, 1.4)

  if isDetailed then
    mat.skinLine({ { -12.8, -5.3 + bob }, { -11.6, -4.5 + bob }, { -12.4, -3.8 + bob } }, "#8e7f6b", 0.35)
    mat.skinLine({ { -14, -2 + bob }, { -13.2, -1.2 + bob }, { -13.8, 0 + bob } }, "#8e7f6b", 0.35)
  end

  -- 6. Arms opening into war roar pose
  for _, side in ipairs({ -1, 1 }) do
    vg.push()
    vg.translate(side < 0 and -9.1 or 9.4, -3 + bob)
    vg.rotate(-side * roarPose * 1.7)
    vg.setFillColor(skinCol)
    vg.fillRect(-2.4, 0, 4.8, 8.5)
    vg.setFillColor(skinShadow)
    vg.fillRect(-2.4, 4, 4.8, 1.5)
    vg.setFillColor(skinHigh)
    vg.fillRect(side < 0 and -1.9 or 0.6, 0, 1.5, 4)
    if isBerserk then
      vg.setStrokeColor("#ffb477")
      vg.setLineWidth(0.9)
      vg.beginPath()
      vg.moveTo(-1.4, 2)
      vg.lineTo(0.8, 4.5)
      vg.stroke()
    end
    vg.setFillColor(leatherDark)
    vg.fillRect(-2.9, 5, 5.5, 4)
    vg.setFillColor(ironCol)
    vg.fillRect(-1.4, 5.8, 1.8, 1.8)
    vg.setFillColor("#ffffff")
    vg.fillRect(-0.9, 5.8, 0.8, 0.8)
    vg.pop()
  end

  -- 7. Savage wolf fur collar
  vg.setFillColor(furBase)
  vg.beginPath()
  vg.moveTo(-10.5, -6 + bob)
  vg.quadraticCurveTo(0, -2.5 + bob, 10.5, -6 + bob)
  vg.lineTo(8.5, -9.0 + bob)
  vg.quadraticCurveTo(0, -6.5 + bob, -8.5, -9.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(furHigh)
  vg.beginPath()
  vg.moveTo(-9.0, -6.5 + bob)
  vg.lineTo(-6.5, -4.5 + bob)
  vg.lineTo(-5.0, -6.5 + bob)
  vg.lineTo(-1.5, -4.0 + bob)
  vg.lineTo(0.5, -6.5 + bob)
  vg.lineTo(4.0, -4.2 + bob)
  vg.lineTo(6.5, -6.5 + bob)
  vg.lineTo(9.0, -5.5 + bob)
  vg.lineTo(7.5, -8.0 + bob)
  vg.quadraticCurveTo(0, -5.5 + bob, -8.0, -8.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(boneLight)
  vg.fillRect(-4.5, -5.5 + bob, 1.8, 1.2)
  vg.fillRect(2.5, -5.5 + bob, 1.8, 1.2)

  for _, side in ipairs({ -1, 1 }) do
    for tuft = 0, 3 do
      local tx = side * (5 + tuft * 1.65)
      local ty = -6.5 + bob + tuft * 0.6
      mat.skinPolygon({
        { tx - side * 1.6, ty - 2 },
        { tx + side * 0.8, ty - 1.8 },
        { tx + side * 1.5, ty + 2.5 },
        { tx, ty + 1.2 },
        { tx - side * 0.6, ty + 2.9 }
      }, hideMaterial, "#312723", 0.35)
      mat.skinLine({ { tx, ty - 0.9 }, { tx + side * 0.5, ty + 1.5 } }, "#c1aa91", 0.5)
      if isDetailed then
        mat.skinLine({ { tx - side * 0.6, ty - 0.6 }, { tx, ty + 1.8 } }, "#937f6b", 0.3)
      end
    end
  end

  -- 8. Head, furious eyes & cold breath
  vg.setFillColor(skinCol)
  vg.fillCircle(0.5, -9.5 + bob, 6.2)

  vg.setFillColor(skinShadow)
  vg.fillRect(-3.5, -12.0 + bob, 4.0, 1.8)

  if isBerserk then
    vg.setFillColor("#ffffff")
    vg.fillRect(1.8, -11.0 + bob, 3.8, 2.6)
    vg.setStrokeColor("#ff3838")
    vg.setLineWidth(1.2)
    vg.strokeRect(1.8, -11.0 + bob, 3.8, 2.6)

    local eyeSmoke = math_sin(tFrame * 0.3) * 1.5
    vg.setStrokeColor("rgba(255, 71, 87, 0.75)")
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(5.6, -10.0 + bob)
    vg.lineTo(8.5 + eyeSmoke, -12.0 + bob)
    vg.stroke()
  else
    vg.setFillColor("#1e140d")
    vg.fillRect(2.0, -10.5 + bob, 3.0, 2.2)
    vg.setFillColor("#f39c12")
    vg.fillRect(2.8, -10.2 + bob, 1.6, 1.6)
    vg.setFillColor("#ffffff")
    vg.fillRect(3.6, -10.2 + bob, 0.8, 0.8)
  end

  vg.setStrokeColor("#4a2810")
  vg.setLineWidth(1.6)
  vg.beginPath()
  vg.moveTo(1.2, -11.8 + bob)
  vg.lineTo(5.6, -10.5 + bob)
  vg.stroke()

  local breathCycle = (tFrame * 0.08) % 1
  if breathCycle < 0.5 then
    local bProg = breathCycle * 2
    local alpha = (1 - bProg) * (isBerserk and 0.65 or 0.35)
    vg.setFillColor({ 245 / 255, 238 / 255, 225 / 255, alpha })
    vg.fillCircle(5.5 + bProg * 5, -5.5 + bob - bProg * 3, 1.0 + bProg * 2.2)
  end

  -- 9. Braided red beard with bone clasp & mustache
  vg.setFillColor(hairDark)
  vg.beginPath()
  vg.moveTo(-2.5, -8.5 + bob)
  vg.lineTo(5.8, -8.5 + bob)
  vg.quadraticCurveTo(9.0, -3 + bob, 6.5, 1.5 + bob)
  vg.lineTo(1.5, 3.0 + bob)
  vg.quadraticCurveTo(0.0, -3 + bob, -2.5, -8.5 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(hairCol)
  vg.beginPath()
  vg.moveTo(-1.8, -8.0 + bob)
  vg.lineTo(5.0, -8.0 + bob)
  vg.quadraticCurveTo(8.0, -3 + bob, 5.5, 1.0 + bob)
  vg.lineTo(1.8, 2.2 + bob)
  vg.quadraticCurveTo(0.5, -3 + bob, -1.8, -8.0 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(hairCol)
  vg.beginPath()
  vg.moveTo(1.8, 1.5 + bob)
  vg.lineTo(5.2, 1.5 + bob)
  vg.lineTo(3.6, 6.5 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(boneCol)
  vg.fillRect(2.0, 2.2 + bob, 3.2, 2.2)
  vg.setFillColor(boneDark)
  vg.fillRect(2.0, 2.2 + bob, 3.2, 0.6)
  vg.setFillColor(brassCol)
  vg.fillRect(2.8, 2.8 + bob, 1.4, 1.0)

  vg.setFillColor(hairDark)
  vg.beginPath()
  vg.moveTo(0.8, -7.5 + bob)
  vg.lineTo(6.8, -5.8 + bob)
  vg.lineTo(2.5, -5.0 + bob)
  vg.closePath()
  vg.fill()
  vg.setFillColor(hairHigh)
  vg.fillRect(2.2, -6.8 + bob, 3.0, 1.0)

  for braid = 0, 3 do
    local by = -4.7 + bob + braid * 1.6
    mat.skinLine({ { 1.7, by - 0.7 }, { 3.7, by + 0.5 }, { 5.3, by - 0.5 } }, "#efb076", 0.6)
    mat.skinLine({ { 2, by }, { 3.7, by + 1 }, { 5.1, by + 0.1 } }, hairDark, 0.4)
  end
  if isDetailed then
    mat.skinLine({ { 2.4, 2.8 + bob }, { 2.9, 3.5 + bob }, { 3.4, 2.8 + bob } }, "#705f4e", 0.3)
  end

  -- 10. Flowing long wild hair
  local hairWave = isMoving and (math_sin(walkCycle) * 3.8) or (math_sin(tFrame * 0.08) * 1.8)
  vg.setFillColor(hairDark)
  vg.beginPath()
  vg.moveTo(-2, -12.5 + bob)
  vg.quadraticCurveTo(-9 - hairWave * 0.8, -13.5 + bob, -15 - math_abs(hairWave * 1.1), -6 + bob + hairWave * 0.6)
  vg.quadraticCurveTo(-8, -7 + bob, -4, -8 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(hairCol)
  vg.beginPath()
  vg.moveTo(-2, -12.0 + bob)
  vg.quadraticCurveTo(-8 - hairWave * 0.7, -12.5 + bob, -13 - math_abs(hairWave * 0.9), -5.5 + bob + hairWave * 0.5)
  vg.quadraticCurveTo(-7, -6.5 + bob, -3.5, -8 + bob)
  vg.closePath()
  vg.fill()

  vg.setFillColor(hairHigh)
  vg.fillRect(-6.5 - hairWave * 0.4, -10.5 + bob, 2.5, 1.2)

  -- 11. Iron diadem & sculpted ivory horns
  vg.setFillColor(ironCol)
  vg.fillRect(-5.5, -15.0 + bob, 11, 3.5)
  vg.setFillColor(axeSteelLight)
  vg.fillRect(-5.5, -15.0 + bob, 11, 1.0)
  vg.setFillColor(brassCol)
  vg.fillRect(-1.0, -14.5 + bob, 2.4, 2.4)
  vg.setFillColor(isBerserk and "#ffffff" or "#f1c40f")
  vg.fillRect(-0.4, -14.0 + bob, 1.2, 1.2)

  -- Left Horn
  vg.setFillColor(boneCol)
  vg.setStrokeColor(boneDark)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.moveTo(-5.0, -13.8 + bob)
  vg.quadraticCurveTo(-12.0, -17.0 + bob, -11.5, -23.0 + bob)
  vg.quadraticCurveTo(-7.5, -18.0 + bob, -3.2, -14.8 + bob)
  vg.closePath()
  vg.fill()
  vg.stroke()

  -- Right Horn
  vg.beginPath()
  vg.moveTo(3.2, -14.8 + bob)
  vg.quadraticCurveTo(7.5, -18.0 + bob, 11.5, -23.0 + bob)
  vg.quadraticCurveTo(12.0, -17.0 + bob, 5.0, -13.8 + bob)
  vg.closePath()
  vg.fill()
  vg.stroke()

  -- Horn dark tips
  vg.setFillColor(hornTip)
  vg.beginPath()
  vg.moveTo(-10.5, -20.5 + bob)
  vg.lineTo(-11.5, -23.0 + bob)
  vg.lineTo(-9.5, -20.0 + bob)
  vg.closePath()
  vg.fill()

  vg.beginPath()
  vg.moveTo(9.5, -20.0 + bob)
  vg.lineTo(11.5, -23.0 + bob)
  vg.lineTo(10.5, -20.5 + bob)
  vg.closePath()
  vg.fill()

  -- Horn growth ridges
  mat.skinLine({ { -8.0, -16.5 + bob }, { -5.5, -15.5 + bob } }, boneDark, 0.8)
  mat.skinLine({ { -9.5, -18.5 + bob }, { -7.5, -17.5 + bob } }, boneDark, 0.8)
  mat.skinLine({ { 5.5, -15.5 + bob }, { 8.0, -16.5 + bob } }, boneDark, 0.8)
  mat.skinLine({ { 7.5, -17.5 + bob }, { 9.5, -18.5 + bob } }, boneDark, 0.8)

  -- Specular highlights on horns
  vg.setFillColor("#ffffff")
  vg.fillRect(-10.0, -21.0 + bob, 1.2, 1.5)
  vg.fillRect(9.0, -21.0 + bob, 1.2, 1.5)

  -- Open roaring mouth & fangs
  if roarPose > 0.05 then
    vg.setFillColor("#28120f")
    vg.fillEllipse(2.4, -5.8 + bob, 2.0, 1.1 + roarPose * 1.3, -0.15)
    vg.setFillColor("#ffe5b8")
    vg.fillRect(0.8, -7 + bob, 3.1, 0.8)
  end
end

return M
