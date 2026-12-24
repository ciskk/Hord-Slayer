-- Kragdor Nordic Bearded Axe (Skeggöx) — unified forged model.
-- Pivot at (0, 0): throat/socket where blade meets shaft.
-- Orientation: cutting edge at -X (leads counterclockwise orbit), back spur at +X,
-- spear tip at -Y, shaft/pommel at +Y.
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")

local math_sin = math.sin
local math_max = math.max
local math_min = math.min

local M = {}

local function drawPoly(pts)
  vg.beginPath()
  vg.moveTo(pts[1][1], pts[1][2])
  for i = 2, #pts do
    vg.lineTo(pts[i][1], pts[i][2])
  end
  vg.closePath()
end

local function fillQuad(x1, y1, x2, y2, x3, y3, x4, y4)
  vg.beginPath()
  vg.moveTo(x1, y1)
  vg.lineTo(x2, y2)
  vg.lineTo(x3, y3)
  vg.lineTo(x4, y4)
  vg.closePath()
  vg.fill()
end

local function fillTri(x1, y1, x2, y2, x3, y3)
  vg.beginPath()
  vg.moveTo(x1, y1)
  vg.lineTo(x2, y2)
  vg.lineTo(x3, y3)
  vg.closePath()
  vg.fill()
end

local function drawBeveledCollar(y, h, hw, darkCol, midCol, lightCol, strokeCol)
  vg.setFillGradient(mat.skinGradient(-hw, y, hw * 2, h, darkCol, midCol, lightCol))
  vg.fillRect(-hw, y, hw * 2, h)
  vg.setFillColor(lightCol)
  vg.fillRect(-hw + 0.25, y, hw * 2 - 0.5, 0.30)
  vg.setFillColor(darkCol)
  vg.fillRect(-hw, y + h - 0.26, hw * 2, 0.26)
  if strokeCol then
    vg.setStrokeColor(strokeCol)
    vg.setLineWidth(0.32)
    vg.strokeRect(-hw, y, hw * 2, h)
  end
end

function M.draw(cCol, opts)
  cCol = cCol or {}
  opts = opts or {}
  local isEvolved = opts.isEvolved == true
  local isBerserk = opts.isBerserk == true
  local isDetailed = opts.isDetailed == true
  local pulse = opts.runePulse or 0.5

  -- Material palettes across Normal / Berserk / Evolved
  local woodDark = isEvolved and "#1d0f0a" or "#1c120d"
  local woodMid = isEvolved and "#381c12" or (cCol.axeWood or "#3d271d")
  local woodLight = isEvolved and "#66331e" or "#5c3b29"

  local leatherDark = cCol.leatherDark or "#1a120e"
  local leatherMid = isEvolved and "#4a1f16" or "#472c1e"
  local leatherLight = isEvolved and "#7a3626" or "#734a31"

  local ironDark = isEvolved and "#241108" or "#242b33"
  local ironMid = isEvolved and "#522814" or (cCol.iron or "#47535e")
  local ironLight = isEvolved and "#9c4b22" or "#7c8d9c"

  local brassDark = isEvolved and "#7a3408" or "#6e4b22"
  local brassMid = isEvolved and "#e69a28" or (cCol.brass or "#bc925a")
  local brassLight = isEvolved and "#ffeaa7" or "#ecd29c"

  local steelDark = isEvolved and "#2c130a" or (isBerserk and "#3a1e1a" or "#35404a")
  local steelMid = isEvolved and "#783113" or (isBerserk and "#693226" or (cCol.axeSteel or "#63727d"))
  local steelLight = isEvolved and "#d96c29" or (isBerserk and "#b85c42" or (cCol.axeSteelLight or "#a8b6bf"))
  local bevelMid = isEvolved and "#ff9f43" or (isBerserk and "#f08556" or "#c2ced6")
  local edgeCol = isEvolved and "#fff1b8" or (isBerserk and "#ffe5ae" or (cCol.axeEdge or "#e8dec3"))
  local edgeCore = (isEvolved or isBerserk) and "#fffaf0" or "#ffffff"

  local runeGlowA = math_min(1.0, math_max(0.25, 0.55 + pulse * 0.45))

  vg.push()

  -- 1. Carbonized ash-wood shaft (tapered y = -6.0 .. +20.5)
  vg.setFillGradient(mat.skinGradient(-2.0, 0, 4.0, 0, woodDark, woodMid, woodLight))
  fillQuad(-2.0, -6.0, 2.0, -6.0, 1.55, 6.0, -1.55, 6.0)
  vg.setFillGradient(mat.skinGradient(-1.85, 10, 3.7, 0, woodDark, woodMid, woodLight))
  fillQuad(-1.55, 6.0, 1.55, 6.0, 1.85, 20.5, -1.85, 20.5)

  -- Subtle wood grain line
  vg.setStrokeColor(woodLight)
  vg.setLineWidth(isDetailed and 0.35 or 0.28)
  vg.beginPath()
  vg.moveTo(-0.55, 2.0); vg.lineTo(-0.45, 19.8)
  vg.stroke()
  vg.setStrokeColor(woodDark)
  vg.setLineWidth(0.4)
  vg.beginPath()
  vg.moveTo(-2.0, -6.0); vg.lineTo(-1.55, 6.0); vg.lineTo(-1.85, 20.5)
  vg.moveTo(2.0, -6.0); vg.lineTo(1.55, 6.0); vg.lineTo(1.85, 20.5)
  vg.stroke()

  -- 2. Two leather grip wrap zones (y = 6.5..12.2 and 14.0..19.4)
  local function drawWrapZone(yTop, yBot, wTop, wBot, steps)
    vg.setFillGradient(mat.skinGradient(-wBot, yTop, wBot * 2, 0, leatherDark, leatherMid, leatherLight))
    fillQuad(-wTop, yTop, wTop, yTop, wBot, yBot, -wBot, yBot)
    local stepH = (yBot - yTop) / steps
    for i = 0, steps - 1 do
      local wy = yTop + i * stepH
      local t0 = i / steps
      local t1 = (i + 1) / steps
      local hw0 = wTop + (wBot - wTop) * t0
      local hw1 = wTop + (wBot - wTop) * t1
      vg.setStrokeColor(leatherDark)
      vg.setLineWidth(0.55)
      vg.beginPath()
      vg.moveTo(-hw0, wy + 0.2); vg.lineTo(hw1, wy + stepH - 0.1)
      vg.stroke()
      vg.setStrokeColor(leatherLight)
      vg.setLineWidth(0.32)
      vg.beginPath()
      vg.moveTo(-hw0 + 0.2, wy); vg.lineTo(hw1 - 0.2, wy + stepH - 0.35)
      vg.stroke()
    end
  end
  drawWrapZone(6.6, 12.4, 1.62, 1.72, 4)
  drawWrapZone(13.8, 19.4, 1.74, 1.88, 4)

  -- 3. Three beveled iron/bronze collars delimiting grips
  drawBeveledCollar(5.4, 1.2, 2.05, ironDark, ironMid, ironLight, ironDark)
  drawBeveledCollar(12.4, 1.3, 2.00, brassDark, brassMid, brassLight, leatherDark)
  drawBeveledCollar(19.4, 1.2, 2.22, ironDark, ironMid, ironLight, ironDark)

  -- 4. Faceted Nordic pommel (y = 20.6 .. 24.4)
  vg.setFillGradient(mat.skinGradient(-2.6, 20.6, 5.2, 1.5, ironDark, ironMid, ironLight))
  fillQuad(-2.15, 20.6, 2.15, 20.6, 2.65, 21.8, -2.65, 21.8)
  -- Two-plane diamond point (left lit, right shadow)
  vg.setFillColor(ironLight)
  fillTri(-2.65, 21.8, 0, 21.8, 0, 24.4)
  vg.setFillColor(ironDark)
  fillTri(0, 21.8, 2.65, 21.8, 0, 24.4)
  vg.setStrokeColor(brassMid)
  vg.setLineWidth(0.4)
  vg.beginPath()
  vg.moveTo(-2.65, 21.8); vg.lineTo(0, 24.4); vg.lineTo(2.65, 21.8)
  vg.stroke()
  if isDetailed then
    mat.skinGem(0, 21.8, 1.05, isEvolved and "#8a2210" or "#6e4214", isEvolved and "#ffcf70" or brassLight, brassMid)
  else
    vg.setFillColor(brassLight)
    fillQuad(0, 21.0, 0.72, 21.8, 0, 22.6, -0.72, 21.8)
  end

  -- 5. Top spear tip (y = -6.8 .. -11.4, evolved -12.6)
  local tipY = isEvolved and -12.8 or -11.2
  vg.setFillColor(steelLight)
  fillTri(-1.95, -6.8, 0, -6.8, 0, tipY)
  vg.setFillColor(steelDark)
  fillTri(0, -6.8, 1.95, -6.8, 0, tipY)
  vg.setStrokeColor(isEvolved and brassLight or edgeCol)
  vg.setLineWidth(0.35)
  vg.beginPath()
  vg.moveTo(-1.85, -7.0); vg.lineTo(0, tipY); vg.lineTo(1.85, -7.0)
  vg.stroke()

  -- 6. Forged rear spur / counterweight (+X: x = +1.9 .. +7.6)
  local spurTipX = isEvolved and 8.4 or 7.4
  local spurTipY = isEvolved and -4.2 or -3.8
  -- Upper lit facet
  vg.setFillGradient(mat.skinGradient(1.8, -5.8, spurTipX - 1.8, 2.2, steelMid, steelLight, bevelMid))
  fillTri(1.9, -5.8, spurTipX, spurTipY, 2.0, -3.2)
  -- Lower shadowed facet
  vg.setFillColor(steelDark)
  fillTri(2.0, -3.2, spurTipX, spurTipY, 1.9, -0.9)
  vg.setStrokeColor(ironDark)
  vg.setLineWidth(0.45)
  vg.beginPath()
  vg.moveTo(1.9, -5.8); vg.lineTo(spurTipX, spurTipY); vg.lineTo(1.9, -0.9)
  vg.stroke()
  vg.setStrokeColor(edgeCol)
  vg.setLineWidth(0.38)
  vg.beginPath()
  vg.moveTo(2.4, -5.3); vg.lineTo(spurTipX - 0.3, spurTipY)
  vg.stroke()

  -- 7. Bearded Skeggöx blade (-X) decomposed into strictly convex forged facets
  -- 7a. Upper cheek wing
  vg.setFillGradient(mat.skinGradient(-15.5, -14.8, 13.7, 12.2, steelDark, steelMid, steelLight))
  fillQuad(-1.8, -6.4, -13.6, -14.8, -15.9, -7.8, -1.8, -2.5)
  -- 7b. Central fuller / rune housing
  vg.setFillGradient(mat.skinGradient(-16.0, -7.8, 14.2, 8.2, steelDark, steelMid, steelDark))
  fillQuad(-1.8, -2.5, -15.9, -7.8, -15.4, -0.2, -1.8, 0.2)
  -- 7c. Lower bearded sweep (2 triangles meeting along forged crease -> strictly convex!)
  vg.setFillGradient(mat.skinGradient(-15.6, -0.2, 13.8, 6.2, steelDark, steelMid, steelLight))
  fillTri(-1.8, 0.2, -15.4, -0.2, -12.3, 5.8)
  vg.setFillGradient(mat.skinGradient(-18.2, -0.2, 5.8, 10.8, steelDark, steelMid, steelLight))
  fillTri(-15.4, -0.2, -17.9, 10.6, -12.3, 5.8)

  -- Subtle forged crease lines separating blade planes
  vg.setStrokeColor(isEvolved and "#3b1508" or "#263038")
  vg.setLineWidth(0.42)
  vg.beginPath()
  vg.moveTo(-1.8, -2.5); vg.lineTo(-15.5, -7.5)
  vg.moveTo(-1.8, 0.2); vg.lineTo(-15.0, -0.1)
  vg.moveTo(-12.3, 5.8); vg.lineTo(-15.1, 0.1)
  vg.stroke()

  -- 7d. Secondary light metallic bevel strip parallel to cutting edge
  vg.setFillColor(bevelMid)
  fillQuad(-11.4, -13.2, -13.6, -14.8, -15.9, -7.8, -13.2, -7.1)
  fillQuad(-13.2, -7.1, -15.9, -7.8, -15.4, -0.2, -12.8, -0.1)
  fillQuad(-12.8, -0.1, -15.4, -0.2, -17.9, 10.6, -15.2, 8.6)

  -- Dark forged spine border
  vg.setStrokeColor(ironDark)
  vg.setLineWidth(isDetailed and 0.65 or 0.72)
  vg.beginPath()
  vg.moveTo(-1.8, -6.4)
  vg.lineTo(-13.6, -14.8)
  vg.lineTo(-15.9, -7.8)
  vg.lineTo(-15.4, -0.2)
  vg.lineTo(-17.9, 10.6)
  vg.lineTo(-12.3, 5.8)
  vg.lineTo(-1.8, 0.2)
  vg.stroke()

  -- Evolved flaming bronze wing flanges on upper & lower horns
  if isEvolved then
    local flangeGrad = mat.skinGradient(-19.5, -16.8, 7.5, 5.5, brassDark, "#f39c12", "#fff1b8")
    vg.setFillGradient(flangeGrad)
    fillTri(-12.4, -13.9, -15.0, -17.4, -14.8, -11.4)
    vg.setFillGradient(flangeGrad)
    fillTri(-16.2, 9.2, -19.2, 13.4, -14.2, 7.4)
    vg.setStrokeColor("#fff3c4")
    vg.setLineWidth(0.42)
    vg.beginPath()
    vg.moveTo(-12.8, -14.2); vg.lineTo(-15.0, -17.4)
    vg.moveTo(-16.6, 9.5); vg.lineTo(-19.2, 13.4)
    vg.stroke()
  end

  -- 7e. Wide curved cutting edge + thin continuous specular sheen
  if isBerserk or isEvolved then
    vg.setStrokeColor(isBerserk and 255/255 or 255/255, isBerserk and 110/255 or 165/255, isBerserk and 70/255 or 48/255, 0.42 * runeGlowA)
    vg.setLineWidth(2.8)
    vg.beginPath()
    vg.moveTo(-13.6, -14.8)
    vg.lineTo(-15.9, -7.8)
    vg.quadraticCurveTo(-15.1, -0.2, -17.9, 10.6)
    vg.stroke()
  end

  vg.setStrokeColor(edgeCol)
  vg.setLineWidth(isDetailed and 1.35 or 1.6)
  vg.setLineCap("round")
  vg.setLineJoin("round")
  vg.beginPath()
  vg.moveTo(-13.6, -14.8)
  vg.lineTo(-15.9, -7.8)
  vg.quadraticCurveTo(-15.1, -0.2, -17.9, 10.6)
  vg.stroke()

  vg.setStrokeColor(edgeCore)
  vg.setLineWidth(isDetailed and 0.65 or 0.72)
  vg.beginPath()
  vg.moveTo(-14.1, -13.0)
  vg.lineTo(-15.75, -7.7)
  vg.quadraticCurveTo(-15.0, -1.5, -16.8, 5.2)
  vg.stroke()

  -- Two tiny battle nicks along the blade edge in detailed view
  if isDetailed then
    vg.setStrokeColor(ironDark)
    vg.setLineWidth(0.45)
    vg.beginPath()
    vg.moveTo(-15.8, -5.0); vg.lineTo(-14.8, -4.6)
    vg.moveTo(-16.1, 3.0); vg.lineTo(-15.1, 2.7)
    vg.stroke()
  end

  -- 8. Engraved Nordic Rune on blade body (3 states)
  if isEvolved then
    -- Volcanic glowing fissures + core rune
    vg.setStrokeColor(255/255, 110/255, 50/255, 0.55 * runeGlowA)
    vg.setLineWidth(2.0)
    vg.beginPath()
    vg.moveTo(-11.2, -9.2); vg.lineTo(-7.8, -4.2); vg.lineTo(-11.2, 0.4)
    vg.moveTo(-8.8, -4.5); vg.lineTo(-4.8, -3.2)
    vg.stroke()

    vg.setStrokeColor("#ffe899")
    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.moveTo(-11.2, -9.2); vg.lineTo(-7.8, -4.2); vg.lineTo(-11.2, 0.4)
    vg.moveTo(-11.2, -5.8); vg.lineTo(-7.8, -4.2); vg.lineTo(-4.8, -3.2)
    vg.moveTo(-9.6, -7.1); vg.lineTo(-9.6, -1.4)
    vg.stroke()
  elseif isBerserk then
    -- Glowing ember crimson-gold rune
    vg.setStrokeColor(255/255, 94/255, 87/255, 0.58 * runeGlowA)
    vg.setLineWidth(2.2)
    vg.beginPath()
    vg.moveTo(-10.8, -8.5); vg.lineTo(-7.8, -4.4); vg.lineTo(-10.8, -0.3)
    vg.moveTo(-9.4, -7.4); vg.lineTo(-9.4, -1.4)
    vg.stroke()

    vg.setStrokeColor("#fff1c2")
    vg.setLineWidth(0.8)
    vg.beginPath()
    vg.moveTo(-10.8, -8.5); vg.lineTo(-7.8, -4.4); vg.lineTo(-10.8, -0.3)
    vg.moveTo(-9.4, -7.4); vg.lineTo(-9.4, -1.4)
    vg.stroke()
  else
    -- Subtle inlaid Nordic Othala/Ansuz rune in dark bronze
    vg.setStrokeColor("#212931")
    vg.setLineWidth(1.0)
    vg.beginPath()
    vg.moveTo(-10.6, -8.2); vg.lineTo(-7.8, -4.5); vg.lineTo(-10.6, -0.8)
    vg.moveTo(-9.2, -7.2); vg.lineTo(-9.2, -1.8)
    vg.stroke()
    vg.setStrokeColor(brassMid)
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(-10.6, -8.2); vg.lineTo(-7.8, -4.5); vg.lineTo(-10.6, -0.8)
    vg.moveTo(-9.2, -7.2); vg.lineTo(-9.2, -1.8)
    vg.stroke()
  end

  -- 9. Socket sleeve & metallic langet reinforcement straps wrapping the upper shaft
  vg.setFillGradient(mat.skinGradient(-2.6, -6.8, 5.2, 7.6, ironDark, ironMid, ironLight))
  fillQuad(-2.5, -6.8, 2.5, -6.8, 2.25, 0.8, -2.25, 0.8)
  vg.setFillColor(brassDark)
  fillQuad(-2.6, -6.8, 2.6, -6.8, 2.6, -5.8, -2.6, -5.8)
  vg.setFillColor(brassLight)
  fillQuad(-2.5, -6.8, 2.5, -6.8, 2.5, -6.4, -2.5, -6.4)
  vg.setFillColor(brassMid)
  fillQuad(-2.35, 0.1, 2.35, 0.1, 2.3, 1.0, -2.3, 1.0)

  -- Vertical langet straps down to y = 5.5
  for _, side in ipairs({ -1, 1 }) do
    vg.setFillGradient(mat.skinGradient(side < 0 and -1.95 or 0.95, 0.8, 1.0, 4.7, ironDark, ironMid, ironLight))
    fillQuad(side * 1.0, 0.8, side * 1.95, 0.8, side * 1.72, 5.4, side * 0.92, 5.4)
    vg.setFillColor(brassLight)
    vg.fillCircle(side * 1.38, 2.3, 0.34, 6)
    vg.fillCircle(side * 1.32, 4.2, 0.32, 6)
  end

  -- Socket bronze rivets
  vg.setFillColor(brassLight)
  vg.fillCircle(-0.9, -4.2, 0.42, 6)
  vg.fillCircle(0.9, -4.2, 0.42, 6)
  vg.fillCircle(-0.9, -1.5, 0.40, 6)
  vg.fillCircle(0.9, -1.5, 0.40, 6)

  if isDetailed then
    vg.setStrokeColor(brassMid)
    vg.setLineWidth(0.32)
    vg.beginPath()
    vg.moveTo(-2.25, 0.8); vg.lineTo(-2.5, -6.8); vg.lineTo(2.5, -6.8); vg.lineTo(2.25, 0.8)
    vg.stroke()
  end

  vg.pop()
end

return M
