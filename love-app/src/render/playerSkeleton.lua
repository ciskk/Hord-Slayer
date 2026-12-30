-- Articulated Hero Skeleton & Coagulating Crimson Blood Pool (Zero-GC)
-- Renders grounded 2.5D prostrate remains with hero-specific torn garments & broken relics
-- for KNIGHT (Roland), BARBARIAN (Kragdor), MAGE (Ignis), ALCHEMIST (Valéria), and ROGUE (Kael).

local vg = require("src.render.vg")
local heroIndex = require("src.render.heroes.index")

local M = {}

local min = math.min
local max = math.max
local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

-- Pre-compiled gradients (zero GC per frame)
local BLOOD_OUTER_STOPS = vg.compileStops({
  { 0.00, "rgba(74, 10, 16, 0.88)" },
  { 0.55, "rgba(54, 6, 12, 0.72)" },
  { 0.88, "rgba(28, 3, 7, 0.42)" },
  { 1.00, "rgba(18, 2, 5, 0.00)" },
})

local BLOOD_CORE_STOPS = vg.compileStops({
  { 0.00, "rgba(128, 18, 24, 0.82)" },
  { 0.48, "rgba(86, 10, 16, 0.76)" },
  { 0.82, "rgba(42, 4, 9, 0.58)" },
  { 1.00, "rgba(24, 2, 6, 0.00)" },
})

local BLOOD_DRY_STOPS = vg.compileStops({
  { 0.00, "rgba(46, 12, 16, 0.90)" },
  { 0.62, "rgba(30, 8, 11, 0.74)" },
  { 1.00, "rgba(14, 3, 6, 0.00)" },
})

local BLOOD_SHEEN_STOPS = vg.compileStops({
  { 0.00, "rgba(255, 195, 190, 0.28)" },
  { 0.55, "rgba(220, 90, 95, 0.12)" },
  { 1.00, "rgba(180, 40, 48, 0.00)" },
})

local EMBER_GLOW_STOPS = {
  KNIGHT = vg.compileStops({
    { 0.00, "rgba(155, 245, 255, 0.95)" },
    { 0.40, "rgba(48, 221, 224, 0.55)" },
    { 1.00, "rgba(48, 221, 224, 0.00)" },
  }),
  BARBARIAN = vg.compileStops({
    { 0.00, "rgba(255, 210, 140, 0.95)" },
    { 0.40, "rgba(235, 92, 52, 0.58)" },
    { 1.00, "rgba(192, 57, 43, 0.00)" },
  }),
  MAGE = vg.compileStops({
    { 0.00, "rgba(255, 240, 185, 0.95)" },
    { 0.40, "rgba(243, 130, 28, 0.58)" },
    { 1.00, "rgba(210, 60, 20, 0.00)" },
  }),
  ALCHEMIST = vg.compileStops({
    { 0.00, "rgba(210, 255, 238, 0.95)" },
    { 0.40, "rgba(0, 230, 185, 0.54)" },
    { 1.00, "rgba(0, 180, 140, 0.00)" },
  }),
  ROGUE = vg.compileStops({
    { 0.00, "rgba(235, 210, 255, 0.95)" },
    { 0.40, "rgba(168, 85, 247, 0.58)" },
    { 1.00, "rgba(96, 38, 175, 0.00)" },
  }),
}

-- Shared bone palette (aged parchment-to-ivory with sepulchral shadow)
local BONE_SHADOW = "#5c5144"
local BONE_DARK   = "#7e7160"
local BONE_MID    = "#c2b39b"
local BONE_LIGHT  = "#ebe2d0"
local BONE_SPEC   = "#faf5ea"
local CAVITY_COL  = "#150c10"
local DRIED_BLOOD = "rgba(86, 12, 18, 0.62)"
local AO_SHADOW   = "rgba(8, 4, 7, 0.55)"
local AO_SOFT     = "rgba(8, 4, 7, 0.34)"

-- Deterministic satellite blood droplets (local offset from corpse center)
local BLOOD_DROPLETS = {
  { dx = -22, dy =  4, rx = 3.2, ry = 1.9, rot =  0.22 },
  { dx = -16, dy =  9, rx = 2.4, ry = 1.4, rot = -0.15 },
  { dx =  -9, dy = -8, rx = 2.8, ry = 1.5, rot =  0.40 },
  { dx =   4, dy = -9, rx = 2.1, ry = 1.2, rot = -0.25 },
  { dx =  17, dy = -7, rx = 2.6, ry = 1.5, rot =  0.18 },
  { dx =  24, dy =  2, rx = 3.0, ry = 1.7, rot = -0.30 },
  { dx =  15, dy =  9, rx = 2.5, ry = 1.3, rot =  0.12 },
  { dx =   1, dy = 11, rx = 3.4, ry = 1.8, rot = -0.08 },
}

-- Pre-allocated bone segment scratch table (zero GC)
local boneQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local boneHiQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }

local function fillQuad4(q, x1, y1, x2, y2, x3, y3, x4, y4)
  q[1][1], q[1][2] = x1, y1
  q[2][1], q[2][2] = x2, y2
  q[3][1], q[3][2] = x3, y3
  q[4][1], q[4][2] = x4, y4
end

local function drawPoly(pts, fillCol, strokeCol, lw)
  vg.beginPath()
  for i = 1, #pts do
    local p = pts[i]
    if i == 1 then vg.moveTo(p[1], p[2]) else vg.lineTo(p[1], p[2]) end
  end
  vg.closePath()
  if fillCol then
    vg.setFillColor(fillCol)
    vg.fill()
  end
  if strokeCol then
    vg.setStrokeColor(strokeCol)
    vg.setLineWidth(lw or 0.6)
    vg.stroke()
  end
end

-- Sculpted long bone (femur / tibia / humerus / radius) with shaded shaft & condyle ends
local function drawBoneSegment(x0, y0, x1, y1, r0, r1, isShadowed)
  local dx = x1 - x0
  local dy = y1 - y0
  local len = sqrt(dx * dx + dy * dy)
  if len < 0.25 then return end
  local nx = -dy / len
  local ny = dx / len

  local baseCol = isShadowed and BONE_DARK or BONE_MID
  local hiCol = isShadowed and BONE_MID or BONE_LIGHT
  local w0 = r0 * 0.72
  local w1 = r1 * 0.72

  -- Ground AO right under the bone
  vg.setStrokeColor(AO_SOFT)
  vg.setLineWidth((r0 + r1) * 0.95)
  vg.beginPath()
  vg.moveTo(x0, y0 + 1.35)
  vg.lineTo(x1, y1 + 1.35)
  vg.stroke()

  -- Subtle dark bone contour
  vg.setStrokeColor(BONE_SHADOW)
  vg.setLineWidth((r0 + r1) * 0.76)
  vg.beginPath()
  vg.moveTo(x0, y0)
  vg.lineTo(x1, y1)
  vg.stroke()

  -- Shaft body
  fillQuad4(boneQuad,
    x0 + nx * w0, y0 + ny * w0,
    x1 + nx * w1, y1 + ny * w1,
    x1 - nx * w1, y1 - ny * w1,
    x0 - nx * w0, y0 - ny * w0
  )
  vg.setFillColor(baseCol)
  vg.fillPolygon(boneQuad)

  -- Top-edge ivory highlight ridge
  fillQuad4(boneHiQuad,
    x0 - nx * (w0 * 0.9), y0 - ny * (w0 * 0.9),
    x1 - nx * (w1 * 0.9), y1 - ny * (w1 * 0.9),
    x1 - nx * (w1 * 0.1), y1 - ny * (w1 * 0.1),
    x0 - nx * (w0 * 0.1), y0 - ny * (w0 * 0.1)
  )
  vg.setFillColor(hiCol)
  vg.fillPolygon(boneHiQuad)

  -- Joint condyles (double-knuckle tips)
  local ux, uy = dx / len, dy / len
  vg.setFillColor(baseCol)
  vg.fillCircle(x0 - ux * 0.2 + nx * r0 * 0.42, y0 - uy * 0.2 + ny * r0 * 0.42, r0 * 0.56, 8)
  vg.fillCircle(x0 - ux * 0.2 - nx * r0 * 0.42, y0 - uy * 0.2 - ny * r0 * 0.42, r0 * 0.56, 8)
  vg.fillCircle(x1 + ux * 0.2 + nx * r1 * 0.42, y1 + uy * 0.2 + ny * r1 * 0.42, r1 * 0.56, 8)
  vg.fillCircle(x1 + ux * 0.2 - nx * r1 * 0.42, y1 + uy * 0.2 - ny * r1 * 0.42, r1 * 0.56, 8)

  vg.setFillColor(hiCol)
  vg.fillCircle(x0 - nx * r0 * 0.42, y0 - ny * r0 * 0.42, r0 * 0.34, 6)
  vg.fillCircle(x1 - nx * r1 * 0.42, y1 - ny * r1 * 0.42, r1 * 0.34, 6)

  -- Tiny crisp specular gleam on mid shaft
  if not isShadowed and len > 5 then
    vg.setStrokeColor(BONE_SPEC)
    vg.setLineWidth(0.45)
    vg.beginPath()
    vg.moveTo(x0 + dx * 0.24 - nx * (w0 * 0.48), y0 + dy * 0.24 - ny * (w0 * 0.48))
    vg.lineTo(x0 + dx * 0.68 - nx * (w1 * 0.48), y0 + dy * 0.68 - ny * (w1 * 0.48))
    vg.stroke()
  end
end

-- Pre-allocated cloak/garment scrap polygons
local SCRAP_KNIGHT_CAPE = {
  { -15, -4 }, { -7, -9 }, { 3, -7 }, { 10, -10 }, { 13, -3 },
  { 11, 5 }, { 4, 8 }, { -4, 6 }, { -12, 9 }, { -19, 4 }, { -17, -1 },
}
local SCRAP_KNIGHT_TABARD = {
  { -4, -3 }, { 4, -4 }, { 6, 3 }, { -1, 5 }, { -6, 2 },
}
local SCRAP_BARB_HIDE = {
  { -16, -6 }, { -8, -11 }, { 2, -8 }, { 11, -8 }, { 13, -1 },
  { 9, 7 }, { 0, 9 }, { -9, 7 }, { -18, 5 }, { -19, -1 },
}
local SCRAP_BARB_FUR = {
  { -10, -8 }, { -4, -12 }, { 3, -10 }, { 7, -6 }, { 2, -3 }, { -6, -4 },
}
local SCRAP_MAGE_ROBE = {
  { -18, -3 }, { -10, -9 }, { 2, -9 }, { 11, -6 }, { 12, 2 },
  { 6, 9 }, { -5, 10 }, { -15, 7 }, { -21, 2 },
}
local SCRAP_MAGE_LINING = {
  { -9, -5 }, { 4, -6 }, { 7, 3 }, { -4, 5 }, { -11, 1 },
}
local SCRAP_ALCH_COAT = {
  { -16, -4 }, { -7, -9 }, { 4, -8 }, { 11, -4 }, { 9, 5 },
  { 2, 8 }, { -9, 7 }, { -18, 3 },
}
local SCRAP_ROGUE_CLOAK = {
  { -19, -2 }, { -11, -8 }, { -2, -9 }, { 8, -7 }, { 12, -1 },
  { 7, 7 }, { -1, 6 }, { -8, 10 }, { -16, 6 }, { -22, 3 },
}
local SCRAP_ROGUE_TRIM = {
  { -12, 4 }, { -5, 2 }, { 3, 5 }, { -2, 8 }, { -9, 8 },
}

-- Ground contact AO under corpse & scattered bones
local function drawSkeletonContactAO()
  vg.setFillColor(AO_SHADOW)
  vg.fillEllipse(-11, 3.2, 6.2, 2.8, 0.12, 12)  -- pelvis
  vg.fillEllipse(1, 2.4, 8.6, 4.6, -0.10, 14)   -- ribcage
  vg.fillEllipse(12.2, -0.6, 5.2, 3.4, 0.18, 12) -- skull
  vg.fillEllipse(6.5, 6.8, 5.5, 1.8, 0.25, 10)  -- outstretched arm
  vg.fillEllipse(-18.5, 4.5, 4.5, 1.6, -0.18, 10) -- left leg
end

local function drawTornGarments(heroKey, cCol)
  cCol = cCol or {}
  if heroKey == "KNIGHT" then
    local cape = cCol.cape or "#502575"
    local capeInner = cCol.capeInner or "#28143e"
    local tabard = cCol.tabard or "#f2e8d2"
    local tabardSh = cCol.tabardShadow or "#bbae95"
    local crossCol = cCol.tabardCross or "#b73530"
    drawPoly(SCRAP_KNIGHT_CAPE, capeInner, "#1b0d2c", 0.7)
    vg.push()
    vg.translate(0.8, -0.6)
    vg.scale(0.88, 0.85)
    drawPoly(SCRAP_KNIGHT_CAPE, cape, nil)
    vg.pop()
    -- Shredded ivory tabard scrap with weathered crimson cross
    drawPoly(SCRAP_KNIGHT_TABARD, tabard, tabardSh, 0.6)
    vg.setFillColor(crossCol)
    vg.fillRect(-1.0, -1.6, 1.8, 4.8)
    vg.fillRect(-2.8, -0.1, 5.4, 1.5)
    -- Dried crimson splatter on tabard edge
    vg.setFillColor(DRIED_BLOOD)
    vg.fillEllipse(2.6, 1.9, 2.6, 1.6, 0.3, 10)
  elseif heroKey == "BARBARIAN" then
    local cape = cCol.cape or "#7f1d1d"
    local capeInner = cCol.capeInner or "#1e110c"
    local furBase = cCol.furBase or "#36211a"
    local furHi = cCol.furHighlight or "#5d3a2d"
    drawPoly(SCRAP_BARB_HIDE, capeInner, "#120906", 0.7)
    vg.push()
    vg.translate(0.4, -0.4)
    vg.scale(0.86, 0.86)
    drawPoly(SCRAP_BARB_HIDE, cape, nil)
    vg.pop()
    -- Jagged wolf-fur mantle tuft under neck
    drawPoly(SCRAP_BARB_FUR, furBase, "#1c100b", 0.6)
    vg.setStrokeColor(furHi)
    vg.setLineWidth(0.7)
    vg.beginPath()
    vg.moveTo(-7, -7); vg.lineTo(-4, -9.5)
    vg.moveTo(-2, -6.5); vg.lineTo(0, -9.5)
    vg.moveTo(2.5, -5.5); vg.lineTo(4.5, -7.5)
    vg.stroke()
  elseif heroKey == "MAGE" then
    local robe = cCol.robe or "#19141e"
    local inner = cCol.robeInner or "#9b111e"
    local trim = cCol.trimGold or "#c79256"
    drawPoly(SCRAP_MAGE_ROBE, robe, "#09060d", 0.7)
    drawPoly(SCRAP_MAGE_LINING, inner, nil)
    -- Burnished gold robe trim line (tattered seam)
    vg.setStrokeColor(trim)
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.moveTo(-14, 5.5); vg.lineTo(-6, 8.2); vg.lineTo(4, 7.6)
    vg.moveTo(-10, -7.4); vg.lineTo(1, -7.6)
    vg.stroke()
  elseif heroKey == "ALCHEMIST" then
    local coat = cCol.coat or "#1b4438"
    local coatDark = cCol.coatDark or "#081611"
    local leather = cCol.leather or "#2c1e18"
    local trim = cCol.trim or "#d4a373"
    drawPoly(SCRAP_ALCH_COAT, coatDark, "#050d0a", 0.7)
    vg.push()
    vg.translate(0.6, -0.3)
    vg.scale(0.84, 0.84)
    drawPoly(SCRAP_ALCH_COAT, coat, nil)
    vg.pop()
    -- Leather harness belt strap across chest scrap
    vg.setStrokeColor(leather)
    vg.setLineWidth(1.5)
    vg.beginPath()
    vg.moveTo(-6, -6.5); vg.lineTo(2.5, 5.5)
    vg.stroke()
    vg.setStrokeColor(trim)
    vg.setLineWidth(0.6)
    vg.beginPath()
    vg.moveTo(-13, 4.2); vg.lineTo(-1, 6.2)
    vg.stroke()
  else -- ROGUE
    local cape = cCol.capeBase or "#141021"
    local eth = cCol.capeEthereal or "#6b21a8"
    local edge = cCol.cowlHighlight or "#3f3358"
    drawPoly(SCRAP_ROGUE_CLOAK, cape, "#07050e", 0.7)
    drawPoly(SCRAP_ROGUE_TRIM, eth, nil)
    vg.setStrokeColor(edge)
    vg.setLineWidth(0.65)
    vg.beginPath()
    vg.moveTo(-17, -1); vg.lineTo(-10, -6.2); vg.lineTo(-2, -7.2)
    vg.moveTo(-14, 5.2); vg.lineTo(-8, 8.2)
    vg.stroke()
  end
end

-- Pelvis bowl & splayed lower leg bones
local function drawPelvisAndLegs()
  -- Rear / upper leg (bent awkwardly back)
  drawBoneSegment(-10.5, 0.2, -16.8, -3.4, 1.55, 1.35, true)
  vg.setFillColor(BONE_MID)
  vg.fillCircle(-17.0, -3.4, 1.1, 6) -- patella
  drawBoneSegment(-17.0, -3.4, -22.8, -0.4, 1.25, 1.0, true)

  -- Front / lower leg (slightly dislodged, stretched outward)
  drawBoneSegment(-11.2, 3.0, -18.8, 4.8, 1.65, 1.4, false)
  vg.setFillColor(BONE_LIGHT)
  vg.fillCircle(-19.2, 4.9, 1.15, 6) -- patella
  drawBoneSegment(-19.6, 5.4, -26.2, 7.6, 1.3, 1.05, false)

  -- Tiny foot bones / tattered boot heel scrap
  vg.setFillColor("#221916")
  vg.fillEllipse(-27.2, 8.2, 2.5, 1.5, 0.32, 8)
  vg.setFillColor(BONE_MID)
  vg.fillCircle(-26.1, 7.6, 0.9, 6)

  -- Sculpted iliac pelvis bowl
  vg.setFillColor(BONE_SHADOW)
  vg.beginPath()
  vg.moveTo(-13.8, -1.6)
  vg.bezierCurveTo(-11.6, -4.4, -6.8, -3.2, -7.2, 0.4, 8)
  vg.bezierCurveTo(-6.2, 4.0, -10.8, 5.8, -13.6, 3.6, 8)
  vg.closePath()
  vg.fill()

  vg.setFillColor(BONE_MID)
  vg.beginPath()
  vg.moveTo(-13.0, -1.2)
  vg.bezierCurveTo(-11.2, -3.6, -7.5, -2.5, -8.0, 0.4, 8)
  vg.bezierCurveTo(-7.2, 3.4, -10.8, 4.8, -12.9, 3.1, 8)
  vg.closePath()
  vg.fill()

  -- Iliac dark hollows (obturator foramina)
  vg.setFillColor(CAVITY_COL)
  vg.fillEllipse(-11.0, -0.3, 1.15, 0.9, -0.25, 8)
  vg.fillEllipse(-10.8, 2.5, 1.15, 0.85, 0.25, 8)

  -- Pelvic crest highlight
  vg.setStrokeColor(BONE_LIGHT)
  vg.setLineWidth(0.75)
  vg.beginPath()
  vg.moveTo(-12.6, -1.4)
  vg.lineTo(-9.6, -2.1)
  vg.stroke()
end

-- Spine + dark blood-stained ribcage + 5 curved rib pairs (2 cracked/snapped) + clavicles
local function drawSpineAndRibcage()
  -- Dark cavity inside ribcage (congealed crimson & deep shadow)
  vg.setFillColor(CAVITY_COL)
  vg.fillEllipse(0.6, 0.4, 6.8, 4.4, -0.10, 14)
  vg.setFillColor(DRIED_BLOOD)
  vg.fillEllipse(0.2, 0.8, 5.0, 3.0, -0.08, 12)

  -- Gently curved thoracolumbar spine vertebrae from pelvis (-7.8, 1.2) to neck (7.6, -0.5)
  for v = 0, 7 do
    local t = v / 7
    local vx = -7.8 + t * 15.4
    local vy = 1.2 - t * 1.7 + sin(t * PI) * 0.45
    vg.setFillColor(BONE_SHADOW)
    vg.fillCircle(vx, vy + 0.35, 1.25, 6)
    vg.setFillColor(BONE_MID)
    vg.fillCircle(vx, vy, 1.05, 6)
    vg.setFillColor(BONE_LIGHT)
    vg.fillCircle(vx - 0.15, vy - 0.25, 0.45, 5)
  end

  -- 5 pairs of curved ribs wrapping around the dark cavity
  local ribCount = 5
  for r = 0, ribCount - 1 do
    local t = r / (ribCount - 1)
    local rx = -3.8 + t * 9.0
    local ry = 0.6 - t * 1.1
    local span = 4.6 - t * 0.55 + ((r == 1 or r == 2) and 0.65 or 0)

    -- Upper rib arc
    local upperBroken = (r == 2)
    vg.setStrokeColor(BONE_SHADOW)
    vg.setLineWidth(1.55)
    vg.beginPath()
    vg.moveTo(rx, ry - 0.3)
    if upperBroken then
      vg.lineTo(rx - 0.8, ry - span * 0.72)
    else
      vg.quadraticCurveTo(rx - 1.6, ry - span * 0.92, rx + 0.8, ry - span * 0.95, 8)
    end
    vg.stroke()

    vg.setStrokeColor(BONE_LIGHT)
    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.moveTo(rx, ry - 0.4)
    if upperBroken then
      vg.lineTo(rx - 0.7, ry - span * 0.68)
    else
      vg.quadraticCurveTo(rx - 1.4, ry - span * 0.86, rx + 0.7, ry - span * 0.90, 8)
    end
    vg.stroke()

    -- Lower rib arc (front-lit ivory)
    local lowerBroken = (r == 1)
    vg.setStrokeColor(BONE_SHADOW)
    vg.setLineWidth(1.65)
    vg.beginPath()
    vg.moveTo(rx, ry + 0.3)
    if lowerBroken then
      vg.lineTo(rx - 0.6, ry + span * 0.64)
    else
      vg.quadraticCurveTo(rx - 1.4, ry + span * 0.92, rx + 1.0, ry + span * 0.92, 8)
    end
    vg.stroke()

    vg.setStrokeColor(BONE_LIGHT)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(rx, ry + 0.2)
    if lowerBroken then
      vg.lineTo(rx - 0.5, ry + span * 0.60)
    else
      vg.quadraticCurveTo(rx - 1.25, ry + span * 0.86, rx + 0.9, ry + span * 0.88, 8)
    end
    vg.stroke()
  end

  -- Sternum plate tying the front ribs
  drawBoneSegment(1.2, -3.5, 5.4, -3.8, 0.95, 1.05, false)

  -- Clavicles
  drawBoneSegment(6.4, -0.8, 5.8, -5.6, 0.95, 0.85, true)
  drawBoneSegment(6.8, -0.2, 6.2, 4.4, 1.0, 0.9, false)
end

-- Two skeletal arms: rear bent back, front outstretched desperately toward fallen weapon
local function drawArms()
  -- Rear arm (upper shoulder -> bent elbow -> loose hand)
  drawBoneSegment(5.8, -5.5, 1.0, -9.2, 1.25, 1.05, true)
  drawBoneSegment(0.6, -9.3, -4.6, -7.8, 1.0, 0.85, true)
  vg.setStrokeColor(BONE_MID)
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(-4.8, -7.8); vg.lineTo(-6.8, -8.6)
  vg.moveTo(-4.8, -7.5); vg.lineTo(-6.9, -7.2)
  vg.moveTo(-4.6, -7.2); vg.lineTo(-6.4, -6.0)
  vg.stroke()

  -- Front arm (outstretched reaching right toward dropped weapon)
  drawBoneSegment(6.2, 4.4, 11.4, 6.4, 1.35, 1.12, false)
  drawBoneSegment(11.6, 6.5, 16.9, 8.2, 1.1, 0.92, false)
  -- Palm bone + splayed reaching fingers
  vg.setFillColor(BONE_MID)
  vg.fillEllipse(17.7, 8.5, 1.5, 1.05, 0.25, 8)
  vg.setStrokeColor(BONE_LIGHT)
  vg.setLineWidth(0.65)
  vg.beginPath()
  vg.moveTo(18.6, 7.8); vg.lineTo(20.6, 7.2)
  vg.moveTo(19.0, 8.3); vg.lineTo(21.4, 8.4)
  vg.moveTo(18.9, 8.9); vg.lineTo(21.2, 9.6)
  vg.moveTo(18.5, 9.3); vg.lineTo(20.3, 10.6)
  vg.stroke()
end

-- Detailed tilted cranium with hairline crack, jawbone, nasal cavity, teeth & optional dying eye ember
local function drawSkull(heroKey, emberGlow, tFrame)
  -- Detached / ajar lower jawbone resting slightly to the side-front
  vg.push()
  vg.translate(14.8, 2.7)
  vg.rotate(0.42)
  vg.setFillColor(BONE_SHADOW)
  vg.fillEllipse(0, 0.5, 2.6, 1.55, 0, 10)
  vg.setFillColor(BONE_MID)
  vg.beginPath()
  vg.moveTo(-2.5, -0.5)
  vg.lineTo(2.4, -0.5)
  vg.lineTo(1.7, 1.2)
  vg.lineTo(-1.7, 1.2)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(CAVITY_COL)
  vg.setLineWidth(0.5)
  vg.beginPath()
  vg.moveTo(-1.2, -0.5); vg.lineTo(-1.2, 0.5)
  vg.moveTo(-0.3, -0.5); vg.lineTo(-0.3, 0.5)
  vg.moveTo(0.6, -0.5);  vg.lineTo(0.6, 0.5)
  vg.moveTo(1.5, -0.5);  vg.lineTo(1.5, 0.5)
  vg.stroke()
  vg.pop()

  -- Cranium rotated sideways/tilted toward viewer
  vg.push()
  vg.translate(12.2, -1.2)
  vg.rotate(0.32)

  -- Dark skull outline / under-shadow
  vg.setFillColor(BONE_SHADOW)
  vg.beginPath()
  vg.arc(0, -1.0, 5.15, PI * 0.85, PI * 0.15, false, 18)
  vg.lineTo(3.4, 2.4)
  vg.lineTo(2.2, 3.8)
  vg.lineTo(-2.2, 3.8)
  vg.lineTo(-3.4, 2.4)
  vg.closePath()
  vg.fill()

  -- Mid ivory cranium mass
  vg.setFillColor(BONE_MID)
  vg.beginPath()
  vg.arc(0, -1.1, 4.65, PI * 0.88, PI * 0.12, false, 18)
  vg.lineTo(3.0, 2.0)
  vg.lineTo(1.9, 3.4)
  vg.lineTo(-1.9, 3.4)
  vg.lineTo(-3.0, 2.0)
  vg.closePath()
  vg.fill()

  -- Top-left cranial highlight dome
  vg.setFillColor(BONE_LIGHT)
  vg.fillEllipse(-1.1, -2.5, 3.0, 2.2, -0.35, 12)
  vg.setFillColor(BONE_SPEC)
  vg.fillEllipse(-1.6, -3.4, 1.5, 0.9, -0.45, 8)

  -- Sculpted cheekbone ridges
  vg.setFillColor(BONE_LIGHT)
  vg.fillEllipse(-2.1, 0.9, 1.0, 0.55, 0.2, 8)
  vg.fillEllipse(2.1, 0.9, 1.0, 0.55, -0.2, 8)

  -- Deep recessed eye sockets
  vg.setFillColor(CAVITY_COL)
  vg.fillEllipse(-1.65, -0.35, 1.35, 1.45, -0.16, 10)
  vg.fillEllipse(1.65, -0.35, 1.35, 1.45, 0.16, 10)

  -- Faint dying soul ember deep inside recessed sockets (subtle gothic pinpoint, never cartoonish)
  local eg = emberGlow or 0
  if eg > 0.015 then
    local flicker = 0.72 + 0.28 * sin((tFrame or 0) * 0.17)
    local ea = min(1, eg * 0.58 * flicker)
    local stops = EMBER_GLOW_STOPS[heroKey] or EMBER_GLOW_STOPS.KNIGHT
    vg.push()
    vg.mulAlpha(ea)
    vg.setFillGradient(vg.radialGradientCompiled(-1.65, -0.25, 0.08, -1.65, -0.25, 1.35, stops))
    vg.fillCircle(-1.65, -0.25, 1.35, 8)
    vg.setFillGradient(vg.radialGradientCompiled(1.65, -0.25, 0.08, 1.65, -0.25, 1.35, stops))
    vg.fillCircle(1.65, -0.25, 1.35, 8)
    vg.setFillColor("#fff6eb")
    vg.fillCircle(-1.65, -0.25, 0.30, 5)
    vg.fillCircle(1.65, -0.25, 0.30, 5)
    vg.pop()
  end

  -- Triangular nasal cavity
  vg.setFillColor(CAVITY_COL)
  vg.beginPath()
  vg.moveTo(0, 0.45)
  vg.lineTo(-0.75, 1.75)
  vg.lineTo(0.75, 1.75)
  vg.closePath()
  vg.fill()

  -- Upper teeth ridge dividers
  vg.setStrokeColor(CAVITY_COL)
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.moveTo(-1.3, 2.35); vg.lineTo(-1.3, 3.45)
  vg.moveTo(-0.45, 2.35); vg.lineTo(-0.45, 3.55)
  vg.moveTo(0.45, 2.35);  vg.lineTo(0.45, 3.55)
  vg.moveTo(1.3, 2.35);   vg.lineTo(1.3, 3.45)
  vg.stroke()

  -- Hairline brow fracture crack
  vg.setStrokeColor(BONE_SHADOW)
  vg.setLineWidth(0.55)
  vg.beginPath()
  vg.moveTo(0.9, -4.4)
  vg.lineTo(0.4, -2.9)
  vg.lineTo(1.1, -1.9)
  vg.lineTo(0.7, -1.2)
  vg.stroke()

  vg.pop()
end

-- Hero-specific broken relic resting near skull / shoulder for instant hero recognition
local function drawHeroBrokenRelic(heroKey, cCol)
  cCol = cCol or {}
  if heroKey == "KNIGHT" then
    -- Cracked Steel & Gold Great Helm tilted past the skull + bent purple plume
    local steel = cCol.armor or "#7e92a7"
    local steelHi = cCol.armorLight or "#cbdbe5"
    local steelDk = cCol.armorDark or "#293544"
    local gold = cCol.trim or "#c6a05b"
    local goldHi = cCol.trimLight or "#f7dfa5"
    local plume = cCol.plume or "#8242a2"
    local plumeHi = cCol.plumeHigh or "#b383da"

    -- Dented gold-trimmed pauldron near clavicle
    vg.push()
    vg.translate(5.5, -5.8)
    vg.rotate(-0.48)
    vg.setFillColor(AO_SHADOW)
    vg.fillEllipse(0, 1.4, 4.4, 2.6, 0, 10)
    vg.setFillColor(steelDk)
    vg.fillEllipse(0, 0, 4.2, 2.6, 0, 10)
    vg.setFillColor(steel)
    vg.fillEllipse(-0.3, -0.4, 3.4, 2.0, 0, 10)
    vg.setStrokeColor(gold)
    vg.setLineWidth(0.85)
    vg.strokeEllipse(0, 0, 4.1, 2.5, 0, 12)
    vg.pop()

    -- Tilted Great Helm
    vg.push()
    vg.translate(16.8, -8.8)
    vg.rotate(0.78)
    vg.setFillColor(AO_SHADOW)
    vg.fillEllipse(0.6, 2.0, 5.8, 3.5, 0, 12)
    -- Bent purple plume trailing behind helm
    vg.setFillColor(plume)
    vg.beginPath()
    vg.moveTo(-1.0, -4.4)
    vg.bezierCurveTo(-5.8, -7.8, -9.8, -5.0, -11.0, -1.5, 8)
    vg.bezierCurveTo(-8.2, -2.5, -4.8, -2.6, -0.6, -2.2, 8)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor(plumeHi)
    vg.setLineWidth(0.7)
    vg.beginPath()
    vg.moveTo(-1.6, -4.0); vg.quadraticCurveTo(-5.8, -6.0, -9.4, -2.8, 6)
    vg.stroke()

    -- Steel helm body
    vg.setFillColor(steelDk)
    vg.beginPath()
    vg.roundRectPath(-4.4, -4.4, 8.8, 8.2, 2.2)
    vg.fill()
    vg.setFillColor(steel)
    vg.beginPath()
    vg.roundRectPath(-3.9, -4.0, 7.6, 7.2, 1.8)
    vg.fill()
    vg.setFillColor(steelHi)
    vg.fillRect(-3.1, -3.2, 2.4, 5.4)
    -- Gold cross visor slit
    vg.setFillColor(gold)
    vg.fillRect(-3.9, -0.9, 7.8, 1.25)
    vg.fillRect(-0.65, -3.9, 1.3, 7.4)
    vg.setFillColor(CAVITY_COL)
    vg.fillRect(-3.2, -0.55, 6.4, 0.55)
    vg.setStrokeColor(goldHi)
    vg.setLineWidth(0.45)
    vg.beginPath()
    vg.moveTo(-3.4, -3.8); vg.lineTo(3.4, -3.8)
    vg.stroke()
    -- Diagonal crack dent
    vg.setStrokeColor(CAVITY_COL)
    vg.setLineWidth(0.7)
    vg.beginPath()
    vg.moveTo(1.2, -4.2); vg.lineTo(0.4, -1.8); vg.lineTo(1.8, -0.2)
    vg.stroke()
    vg.pop()

  elseif heroKey == "BARBARIAN" then
    -- Split iron horned war helm + snapped horn + weathered wolf-skull pauldron
    local iron = cCol.iron or "#47535e"
    local bone = cCol.bone or "#e2d7c5"
    local boneLt = cCol.boneLight or "#f5eee1"
    local hornTip = cCol.hornTip or "#2b221a"
    local brass = cCol.brass or "#bc925a"

    -- Wolf-skull pauldron at clavicle
    vg.push()
    vg.translate(5.2, -6.2)
    vg.rotate(-0.35)
    vg.setFillColor(AO_SHADOW)
    vg.fillEllipse(0, 1.4, 3.8, 2.4, 0, 10)
    vg.setFillColor(bone)
    vg.fillEllipse(0, 0, 3.5, 2.2, 0, 10)
    vg.setFillColor(CAVITY_COL)
    vg.fillCircle(-1.1, -0.1, 0.65, 6)
    vg.fillCircle(1.0, -0.1, 0.65, 6)
    vg.pop()

    -- Snapped horn lying separately nearby
    vg.push()
    vg.translate(21.4, -4.0)
    vg.rotate(0.55)
    vg.setFillColor(AO_SOFT)
    vg.fillEllipse(0, 1.0, 3.4, 1.0, 0, 8)
    vg.beginPath()
    vg.moveTo(-3.2, 0.8); vg.lineTo(3.4, -0.2); vg.lineTo(-2.8, -1.0); vg.closePath()
    vg.setFillColor(boneLt); vg.fill()
    vg.setFillColor(hornTip)
    vg.beginPath()
    vg.moveTo(1.2, -0.45); vg.lineTo(3.4, -0.2); vg.lineTo(1.2, 0.25); vg.closePath()
    vg.fill()
    vg.pop()

    -- Split iron war helm band
    vg.push()
    vg.translate(15.2, -8.4)
    vg.rotate(-0.35)
    vg.setFillColor(AO_SHADOW)
    vg.fillEllipse(0, 1.8, 5.0, 2.6, 0, 10)
    -- Intact curved horn
    vg.setFillColor(bone)
    vg.beginPath()
    vg.moveTo(-3.8, -0.6)
    vg.quadraticCurveTo(-7.8, -2.5, -8.0, -6.2, 8)
    vg.quadraticCurveTo(-5.8, -3.4, -2.8, -2.0, 8)
    vg.closePath()
    vg.fill()
    vg.setFillColor(hornTip)
    vg.fillCircle(-7.9, -5.8, 0.8, 6)
    -- Iron dome
    vg.setFillColor(iron)
    vg.beginPath()
    vg.arc(0, 0, 4.4, PI, 0, false, 12)
    vg.closePath()
    vg.fill()
    vg.setFillColor(brass)
    vg.fillRect(-4.6, -0.8, 9.2, 1.6)
    vg.setStrokeColor(CAVITY_COL)
    vg.setLineWidth(0.95)
    vg.beginPath()
    vg.moveTo(0.8, -4.4); vg.lineTo(0.0, -1.5); vg.lineTo(0.6, 0.6)
    vg.stroke()
    vg.pop()

  elseif heroKey == "MAGE" then
    -- Scorched golden flame-crest circlet askew + dimmed ruby amulet on ribcage
    local gold = cCol.trimGold or "#c79256"
    local goldHi = cCol.trimGoldLight or "#f0cc95"
    local ruby = cCol.amuletRuby or "#ff4757"
    local hairDk = cCol.hairDark or "#781a0e"

    -- Scorched ash tuft beneath head
    vg.setFillColor(hairDk)
    vg.fillEllipse(10.8, -4.2, 4.2, 1.9, -0.35, 10)

    -- Flame-crest circlet tilted off the cranium
    vg.push()
    vg.translate(15.6, -7.8)
    vg.rotate(0.62)
    vg.setFillColor(AO_SHADOW)
    vg.fillEllipse(0, 1.2, 4.8, 1.9, 0, 10)
    vg.setStrokeColor(gold)
    vg.setLineWidth(1.35)
    vg.beginPath()
    vg.moveTo(-4.4, 0.8); vg.quadraticCurveTo(0, -1.4, 4.4, 0.8, 8)
    vg.stroke()
    -- Three sharp flame tines
    vg.setFillColor(goldHi)
    vg.beginPath()
    vg.moveTo(-1.8, -0.4); vg.lineTo(-2.4, -3.2); vg.lineTo(-0.7, -0.8)
    vg.lineTo(0.0, -4.8); vg.lineTo(0.9, -0.8); vg.lineTo(2.4, -3.0); vg.lineTo(1.8, -0.3)
    vg.closePath()
    vg.fill()
    vg.setFillColor(ruby)
    vg.fillCircle(0, -0.9, 1.0, 8)
    vg.pop()

    -- Dimmed ruby amulet resting inside the broken ribs
    vg.push()
    vg.translate(2.4, 0.2)
    vg.setStrokeColor(gold)
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(2.4, -3.5); vg.lineTo(0, 0); vg.lineTo(-2.2, -3.0)
    vg.stroke()
    vg.setFillColor("#5c161e")
    vg.fillCircle(0, 0, 1.9, 8)
    vg.setFillColor(ruby)
    vg.fillCircle(-0.2, -0.2, 1.15, 8)
    vg.setFillColor("#ffc5c5")
    vg.fillCircle(-0.5, -0.5, 0.35, 6)
    vg.pop()

  elseif heroKey == "ALCHEMIST" then
    -- Cracked brass steampunk goggles + scattered amethyst glass shards
    local brass = cCol.brass or "#bc966a"
    local brassHi = cCol.brassBright or "#ead0a1"
    local brassDk = cCol.brassDark or "#8a5d3b"
    local lens = cCol.lens or "#00ffcc"

    -- Shattered reagent shards
    vg.setFillColor("rgba(180, 120, 230, 0.72)")
    vg.beginPath(); vg.moveTo(5.8, 7.6); vg.lineTo(7.8, 6.9); vg.lineTo(6.9, 8.8); vg.closePath(); vg.fill()
    vg.beginPath(); vg.moveTo(1.4, -7.2); vg.lineTo(3.1, -6.4); vg.lineTo(2.0, -5.6); vg.closePath(); vg.fill()
    vg.setFillColor("rgba(235, 220, 255, 0.85)")
    vg.fillCircle(8.4, 8.1, 0.6, 5)

    -- Brass steampunk goggles resting askew beside skull
    vg.push()
    vg.translate(14.8, -7.4)
    vg.rotate(0.46)
    vg.setFillColor(AO_SHADOW)
    vg.fillEllipse(0, 1.4, 5.4, 2.2, 0, 10)
    -- Leather strap curling off
    vg.setStrokeColor(cCol.leather or "#2c1e18")
    vg.setLineWidth(1.2)
    vg.beginPath()
    vg.moveTo(-4.4, 0.2); vg.quadraticCurveTo(-7.6, -1.8, -9.2, 0.8, 8)
    vg.stroke()
    -- Bridge bar
    vg.setFillColor(brassDk)
    vg.fillRect(-1.4, -0.7, 2.8, 1.4)
    -- Left lens (shattered / dark)
    vg.setFillColor(brass)
    vg.fillCircle(-2.9, 0, 2.35, 10)
    vg.setFillColor(CAVITY_COL)
    vg.fillCircle(-2.9, 0, 1.55, 10)
    vg.setStrokeColor("rgba(180, 255, 235, 0.65)")
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(-4.0, -0.9); vg.lineTo(-2.7, 0.2); vg.lineTo(-1.8, -0.7)
    vg.moveTo(-2.7, 0.2); vg.lineTo(-2.9, 1.4)
    vg.stroke()
    -- Right lens (dull glowing teal glass)
    vg.setFillColor(brass)
    vg.fillCircle(2.9, 0, 2.35, 10)
    vg.setFillColor("#0d443c")
    vg.fillCircle(2.9, 0, 1.55, 10)
    vg.setFillColor(lens)
    vg.fillCircle(2.5, -0.4, 0.85, 8)
    vg.setFillColor("#eafff9")
    vg.fillCircle(2.2, -0.7, 0.35, 6)
    -- Brass rim specular glint
    vg.setStrokeColor(brassHi)
    vg.setLineWidth(0.45)
    vg.strokeCircle(2.9, 0, 2.2, 10)
    vg.pop()

  else -- ROGUE
    -- Torn shadow-assassin cowl mask + chipped obsidian-silver shoulder guard
    local mask = cCol.maskBase or "#11121c"
    local silver = cCol.silverPlate or "#64748b"
    local silverHi = cCol.silverHighlight or "#cbd5e1"
    local purple = cCol.gemPurple or "#a855f7"

    -- Chipped shoulder plate near clavicle
    vg.push()
    vg.translate(5.0, -6.0)
    vg.rotate(-0.42)
    vg.setFillColor(AO_SHADOW)
    vg.fillEllipse(0, 1.3, 4.0, 2.3, 0, 10)
    vg.beginPath()
    vg.moveTo(-3.6, 1.4); vg.lineTo(-2.2, -2.0); vg.lineTo(2.4, -1.6); vg.lineTo(3.8, 1.4); vg.closePath()
    vg.setFillColor(mask); vg.fill()
    vg.setStrokeColor(silver); vg.setLineWidth(0.75); vg.stroke()
    vg.setFillColor(purple)
    vg.fillCircle(0.2, -0.2, 0.9, 6)
    vg.pop()

    -- Torn face mask strap resting beside cranium
    vg.push()
    vg.translate(16.6, -7.0)
    vg.rotate(0.58)
    vg.setFillColor(AO_SHADOW)
    vg.fillEllipse(0, 1.2, 4.2, 2.0, 0, 10)
    vg.beginPath()
    vg.moveTo(-3.6, -1.8); vg.lineTo(3.8, -1.2); vg.lineTo(2.2, 2.2); vg.lineTo(-2.0, 2.0); vg.closePath()
    vg.setFillColor(mask); vg.fill()
    vg.setStrokeColor(silverHi); vg.setLineWidth(0.55); vg.stroke()
    vg.setStrokeColor(purple)
    vg.setLineWidth(0.8)
    vg.beginPath()
    vg.moveTo(-3.5, -0.4); vg.lineTo(-7.2, -1.2)
    vg.stroke()
    vg.pop()
  end
end

-- Small detached bone splinters resting around the blood stain rim
local function drawLooseBoneSplinters()
  vg.setFillColor(BONE_MID)
  vg.beginPath(); vg.moveTo(-14, 11.2); vg.lineTo(-10.2, 10.6); vg.lineTo(-11.4, 12.1); vg.closePath(); vg.fill()
  vg.beginPath(); vg.moveTo(4.2, -9.2); vg.lineTo(7.4, -10.0); vg.lineTo(6.6, -8.3); vg.closePath(); vg.fill()
  vg.setFillColor(BONE_LIGHT)
  vg.fillEllipse(19.2, 11.6, 1.5, 0.7, 0.35, 6)
  vg.fillEllipse(-22.8, -5.6, 1.3, 0.65, -0.45, 6)
end

-- Helper: radial-gradient ellipse that feathers smoothly to alpha=0 along BOTH axes (no sharp oval clip!)
local function fillFeatheredEllipse(cx, cy, rx, ry, rot, stops, segs)
  if rx <= 0.1 or ry <= 0.1 then return end
  vg.push()
  vg.translate(cx, cy)
  if rot and rot ~= 0 then vg.rotate(rot) end
  vg.scale(1.0, ry / rx)
  vg.setFillGradient(vg.radialGradientCompiled(0, 0, rx * 0.05, 0, 0, rx, stops))
  vg.fillCircle(0, 0, rx, segs or 22)
  vg.pop()
end

-- Ground-plane expanding & coagulating crimson stain beneath both mobs and corpse/skeleton
function M.drawBloodPool(x, y, facing, spreadProgress, dryProgress, alpha)
  local sp = max(0, min(1, spreadProgress or 0))
  local a = max(0, min(1, alpha or 1.0))
  if sp <= 0.01 or a <= 0.005 then return end

  local dry = max(0, min(1, dryProgress or 0))
  local ease = 1 - (1 - sp) ^ 2.1
  local f = (facing and facing < 0) and -1 or 1
  local ox = x or 0
  local oy = (y or 0) + 7

  vg.push()
  vg.translate(ox, oy)
  vg.scale(f, 1)
  vg.mulAlpha(a)

  -- Outer darkened organic spreading stain (all lobes feathered smoothly along both X and Y axes)
  local mainRx = 18 + 26 * ease
  local mainRy = 10 + 13 * ease
  local outerStops = (dry > 0.55) and BLOOD_DRY_STOPS or BLOOD_OUTER_STOPS
  fillFeatheredEllipse(-1, 0.8, mainRx, mainRy, -0.07, outerStops, 24)
  fillFeatheredEllipse(-14 * ease, 2.8 * ease, mainRx * 0.60, mainRy * 0.64, 0.28, outerStops, 18)
  fillFeatheredEllipse(15 * ease, -2.2 * ease, mainRx * 0.56, mainRy * 0.58, -0.24, outerStops, 18)
  fillFeatheredEllipse(5 * ease, 6.2 * ease, mainRx * 0.46, mainRy * 0.50, 0.16, outerStops, 16)
  fillFeatheredEllipse(-6 * ease, -5.6 * ease, mainRx * 0.38, mainRy * 0.44, -0.18, outerStops, 14)

  -- Coagulated arterial crimson heart directly beneath ribcage & spine
  local coreStops = (dry > 0.72) and BLOOD_DRY_STOPS or BLOOD_CORE_STOPS
  local coreRx = 12 + 15 * ease
  local coreRy = 6.5 + 7.5 * ease
  vg.push()
  vg.mulAlpha(0.95 - dry * 0.18)
  fillFeatheredEllipse(1.5, 0.4, coreRx, coreRy, -0.08, coreStops, 20)
  fillFeatheredEllipse(-9 * ease, 1.8 * ease, coreRx * 0.52, coreRy * 0.54, 0.22, coreStops, 14)
  fillFeatheredEllipse(11 * ease, -1.0 * ease, coreRx * 0.44, coreRy * 0.48, -0.18, coreStops, 14)
  vg.pop()

  -- Satellite splatter droplets fanned outward as pool grows
  if ease > 0.22 then
    local dropA = min(1, (ease - 0.22) / 0.55)
    local dropCol = (dry > 0.55) and "rgba(42, 8, 12, 0.72)" or "rgba(74, 10, 16, 0.78)"
    vg.push()
    vg.mulAlpha(dropA)
    vg.setFillColor(dropCol)
    for i = 1, #BLOOD_DROPLETS do
      local d = BLOOD_DROPLETS[i]
      local sc = 0.5 + 0.55 * ease
      vg.fillEllipse(d.dx * ease, d.dy * ease, d.rx * sc, d.ry * sc, d.rot, 10)
    end
    vg.pop()
  end

  -- Soft wet specular meniscus sheen (dims smoothly as blood dries)
  local wet = max(0, 1.0 - dry * 1.15)
  if wet > 0.04 and ease > 0.2 then
    vg.push()
    vg.mulAlpha(wet * ease)
    fillFeatheredEllipse(-5.5, -2.5, 11.5 * ease, 4.4 * ease, -0.18, BLOOD_SHEEN_STOPS, 14)
    fillFeatheredEllipse(10.0 * ease, 1.8 * ease, 5.2 * ease, 2.0 * ease, 0.22, BLOOD_SHEEN_STOPS, 10)
    vg.pop()
  end

  vg.pop()
end

-- Articulated prostrate hero skeleton + torn garments + hero-specific broken relic
function M.drawSkeleton(heroKey, x, y, facing, opts)
  opts = opts or {}
  local a = max(0, min(1, opts.alpha or 1.0))
  if a <= 0.005 then return end

  local hk = heroKey or "KNIGHT"
  local charDef = opts.charDef or heroIndex.getCharacter(hk)
  local cCol = (charDef and charDef.color) or {}
  local f = (facing and facing < 0) and -1 or 1
  local sc = opts.scale or 1.0
  local ox = x or 0
  local oy = (y or 0) + 7

  vg.push()
  vg.translate(ox, oy)
  vg.scale(f * sc, sc)
  if a < 0.999 then vg.mulAlpha(a) end

  drawTornGarments(hk, cCol)
  drawSkeletonContactAO()
  drawLooseBoneSplinters()
  drawPelvisAndLegs()
  drawSpineAndRibcage()
  drawArms()
  drawSkull(hk, opts.emberGlow or 0, opts.tFrame or 0)
  drawHeroBrokenRelic(hk, cCol)

  vg.pop()
end

return M
