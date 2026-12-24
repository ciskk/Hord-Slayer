-- Gothic Neo-Arcane Vector Icon Library (ported 1:1 from HTML5 SVG sources via vg.lua)
-- Zero circular dependency with theme.lua (depends only on src.render.vg).

local vg = require("src.render.vg")

local M = {}

local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local max = math.max
local min = math.min
local abs = math.abs
local PI = math.pi
local TAU = PI * 2

local hexCache = {}

local function parseHex(hex)
  local c = hexCache[hex]
  if c then return c[1], c[2], c[3] end
  local clean = hex:gsub("^#", "")
  local r = (tonumber(clean:sub(1, 2), 16) or 255) / 255
  local g = (tonumber(clean:sub(3, 4), 16) or 255) / 255
  local b = (tonumber(clean:sub(5, 6), 16) or 255) / 255
  c = { r, g, b }
  hexCache[hex] = c
  return r, g, b
end

local function unpackColor(color, alphaMul)
  local am = alphaMul or 1
  if type(color) == "table" then
    return color[1] or 1, color[2] or 1, color[3] or 1, (color[4] or 1) * am
  elseif type(color) == "string" then
    local r, g, b = parseHex(color)
    return r, g, b, am
  end
  return 1, 1, 1, am
end

local function beginIcon(cx, cy, size, viewBoxSize)
  local s = (size or viewBoxSize) / viewBoxSize
  vg.push()
  vg.clearShadow()
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)
  vg.setBlendMode("alpha")
  vg.translate(cx - viewBoxSize * 0.5 * s, cy - viewBoxSize * 0.5 * s)
  vg.scale(s, s)
  vg.setLineCap("round")
  vg.setLineJoin("round")
  return s
end

local function endIcon()
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.setLineWidth(1)
end

local function strokeLine(x1, y1, x2, y2)
  vg.beginPath()
  vg.moveTo(x1, y1)
  vg.lineTo(x2, y2)
  vg.stroke()
end

-- Convex triangle-fan fill around center (cx, cy) for starburst / non-convex star polygons
local function fillStarFan(cx, cy, pts)
  local n = #pts
  if n < 6 then return end
  for i = 1, n - 2, 2 do
    vg.beginPath()
    vg.moveTo(cx, cy)
    vg.lineTo(pts[i], pts[i + 1])
    vg.lineTo(pts[i + 2], pts[i + 3])
    vg.closePath()
    vg.fill()
  end
  vg.beginPath()
  vg.moveTo(cx, cy)
  vg.lineTo(pts[n - 1], pts[n])
  vg.lineTo(pts[1], pts[2])
  vg.closePath()
  vg.fill()
end

local function drawPoly(pts, mode)
  vg.beginPath()
  vg.moveTo(pts[1], pts[2])
  for i = 3, #pts, 2 do
    vg.lineTo(pts[i], pts[i + 1])
  end
  vg.closePath()
  if mode == "fill" then
    vg.fill()
  else
    vg.stroke()
  end
end

local function drawOpenPoly(pts)
  vg.beginPath()
  vg.moveTo(pts[1], pts[2])
  for i = 3, #pts, 2 do
    vg.lineTo(pts[i], pts[i + 1])
  end
  vg.stroke()
end

-- =========================================================
-- 1. HERO EMBLEMS (HERO_EMBLEMS_SVG, 24x24)
-- =========================================================

M.HERO_EMBLEM_KEYS = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }

local knightBannerPts = { 3.5, 5.5, 5.5, 4.5, 18.5, 4.5, 20.5, 5.5, 20.5, 11.0, 18.5, 12.0, 5.5, 12.0, 3.5, 11.0 }
local barbarianStarTop = { 12, 1.2, 13.8, 4.5, 10.2, 4.5 }
local barbarianTipBot  = { 12, 23.5, 10.2, 21.5, 13.8, 21.5 }
local rogueBladeR      = { 21, 3, 12.5, 8.5, 15.5, 11.5 }
local rogueBladeL      = { 3, 3, 11.5, 8.5, 8.5, 11.5 }

function M.drawHeroEmblem(heroKey, cx, cy, size, color, alpha)
  local r, g, b, a = unpackColor(color, alpha)
  local key = tostring(heroKey or "KNIGHT"):upper()
  if key == "PALADIN" then key = "KNIGHT"
  elseif key == "WARRIOR" then key = "ROGUE" end

  beginIcon(cx, cy, size or 24, 24)
  vg.setStrokeColor(r, g, b, a)
  vg.setFillColor(r, g, b, a)
  vg.setLineWidth(1.8)

  if key == "KNIGHT" then
    drawPoly({ 12, 1.2, 13.8, 4.5, 10.2, 4.5 }, "fill")
    vg.setFillColor(r, g, b, a * 0.18)
    drawPoly(knightBannerPts, "fill")
    vg.setFillColor(r, g, b, a)
    drawPoly(knightBannerPts, "line")
    strokeLine(6.5, 4.5, 6.5, 12)
    strokeLine(17.5, 4.5, 17.5, 12)
    vg.setLineWidth(1.6)
    strokeLine(12, 5.8, 12, 10.8)
    strokeLine(9.5, 8.3, 14.5, 8.3)
    vg.roundRect("fill", 9.8, 12, 4.4, 2, 0.5)
    vg.setLineWidth(2.4)
    strokeLine(12, 14, 12, 21.5)
    vg.setLineWidth(1.3)
    strokeLine(10, 16.5, 14, 16.5)
    strokeLine(10, 19, 14, 19)
    vg.fillCircle(12, 22, 1.5, 14)

  elseif key == "MAGE" then
    strokeLine(12, 2, 12, 22)
    vg.strokeCircle(12, 5, 3, 18)
    vg.beginPath()
    vg.moveTo(8, 8)
    vg.bezierCurveTo(8, 12, 16, 12, 16, 16, 12)
    vg.stroke()
    drawPoly({ 12, 1, 15, 4, 9, 4 }, "fill")
    strokeLine(7, 3, 9, 5)
    strokeLine(17, 3, 15, 5)

  elseif key == "ROGUE" then
    -- Right dagger
    vg.setFillColor(r, g, b, a * 0.25)
    drawPoly(rogueBladeR, "fill")
    vg.setLineWidth(1.8)
    drawPoly(rogueBladeR, "line")
    vg.setLineWidth(1.2)
    strokeLine(20, 4, 14, 10)
    vg.setLineWidth(2.0)
    strokeLine(10.8, 6.8, 17.2, 13.2)
    vg.setLineWidth(2.2)
    strokeLine(14, 10, 6.5, 17.5)
    vg.setFillColor(r, g, b, a)
    vg.fillCircle(5.5, 18.5, 1.5, 14)

    -- Left dagger
    vg.setFillColor(r, g, b, a * 0.25)
    drawPoly(rogueBladeL, "fill")
    vg.setLineWidth(1.8)
    drawPoly(rogueBladeL, "line")
    vg.setLineWidth(1.2)
    strokeLine(4, 4, 10, 10)
    vg.setLineWidth(2.0)
    strokeLine(13.2, 6.8, 6.8, 13.2)
    vg.setLineWidth(2.2)
    strokeLine(10, 10, 17.5, 17.5)
    vg.setFillColor(r, g, b, a)
    vg.fillCircle(18.5, 18.5, 1.5, 14)

    vg.fillCircle(12, 3.5, 0.9, 10)
    vg.fillCircle(12, 20.5, 0.9, 10)

  elseif key == "BARBARIAN" then
    drawPoly(barbarianStarTop, "fill")
    -- Left axe wing (approx convex crescent drawn cleanly)
    local function pathLeftBlade()
      vg.beginPath()
      vg.moveTo(10.5, 5.5)
      vg.bezierCurveTo(7.5, 4.8, 4.5, 4.2, 2.5, 3.5, 8)
      vg.bezierCurveTo(1.3, 6.7, 1.3, 10.3, 2.5, 13.5, 10)
      vg.bezierCurveTo(4.5, 12.8, 7.5, 12.2, 10.5, 11.5, 8)
      vg.closePath()
    end
    local function pathRightBlade()
      vg.beginPath()
      vg.moveTo(13.5, 5.5)
      vg.bezierCurveTo(16.5, 4.8, 19.5, 4.2, 21.5, 3.5, 8)
      vg.bezierCurveTo(22.7, 6.7, 22.7, 10.3, 21.5, 13.5, 10)
      vg.bezierCurveTo(19.5, 12.8, 16.5, 12.2, 13.5, 11.5, 8)
      vg.closePath()
    end
    vg.setFillColor(r, g, b, a * 0.22)
    pathLeftBlade(); vg.fill()
    pathRightBlade(); vg.fill()
    vg.setLineWidth(1.8)
    pathLeftBlade(); vg.stroke()
    pathRightBlade(); vg.stroke()

    vg.setFillColor(r, g, b, a)
    vg.roundRect("fill", 9.8, 5.2, 4.4, 6.3, 0.6)
    vg.setLineWidth(2.4)
    strokeLine(12, 11.5, 12, 21.5)
    vg.setLineWidth(1.3)
    strokeLine(10, 14, 14, 16.5)
    strokeLine(14, 14, 10, 16.5)
    strokeLine(10, 17.5, 14, 20)
    strokeLine(14, 17.5, 10, 20)
    drawPoly(barbarianTipBot, "fill")

  elseif key == "ALCHEMIST" then
    strokeLine(9, 3, 15, 3)
    strokeLine(10, 3, 10, 7)
    strokeLine(14, 3, 14, 7)
    vg.beginPath()
    vg.moveTo(10, 7)
    vg.lineTo(5, 18)
    vg.bezierCurveTo(4.0, 20.1, 5.1, 21.5, 7.2, 21.5, 8)
    vg.lineTo(16.8, 21.5)
    vg.bezierCurveTo(18.9, 21.5, 20.0, 20.1, 19, 18, 8)
    vg.lineTo(14, 7)
    vg.stroke()

    vg.setStrokeColor(r, g, b, a * 0.8)
    vg.beginPath()
    vg.moveTo(7, 15)
    vg.bezierCurveTo(9.5, 13.8, 14.5, 13.8, 17, 15, 10)
    vg.stroke()

    vg.setFillColor(r, g, b, a)
    vg.fillCircle(10, 18, 1.2, 12)
    vg.fillCircle(14.5, 16.5, 0.8, 10)
    vg.fillCircle(12, 13.5, 0.9, 10)
  else
    -- Fallback geometric crest
    drawPoly({ 12, 2, 20, 7, 20, 17, 12, 22, 4, 17, 4, 7 }, "line")
    vg.fillCircle(12, 12, 3, 14)
  end

  endIcon()
end

-- =========================================================
-- 2. SKILL AOE MICRO-DIAGRAMS (SKILL_AOE_PATTERNS, 32x32)
-- =========================================================

M.SKILL_AOE_KEYS = { "KNIGHT", "MAGE", "ROGUE", "BARBARIAN", "ALCHEMIST" }

M.SKILL_AOE_META = {
  KNIGHT    = { type = "CONE",             tag = "CONE FRONTAL" },
  MAGE      = { type = "SOLAR_BEAM",       tag = "FEIXE SOLAR" },
  ROGUE     = { type = "PIERCING_LINE",    tag = "FEIXE LINEAR" },
  BARBARIAN = { type = "RADIAL_SHOCKWAVE", tag = "ONDA RADIAL" },
  ALCHEMIST = { type = "GROUND_ZONE",      tag = "ZONA DE POÇA" },
}

local dash2 = { 2, 2 }
local dash15 = { 1.5, 1.5 }
local barbStarPoly = { 16, 3, 19, 11, 28, 7, 23, 15, 29, 21, 20, 21, 19, 29, 14, 23, 5, 26, 9, 18, 3, 12, 12, 12 }

function M.drawSkillAoePattern(heroKey, cx, cy, size, color, alpha)
  local r, g, b, a = unpackColor(color, alpha)
  local key = tostring(heroKey or "KNIGHT"):upper()

  beginIcon(cx, cy, size or 32, 32)
  vg.setStrokeColor(r, g, b, a)
  vg.setFillColor(r, g, b, a)

  if key == "KNIGHT" then
    vg.setLineDash(dash2)
    vg.setLineWidth(0.7)
    vg.setStrokeColor(r, g, b, a * 0.25)
    vg.beginPath(); vg.arc(16, 24, 18, -PI * 0.92, -PI * 0.08, false, 24); vg.stroke()
    vg.setStrokeColor(r, g, b, a * 0.30)
    vg.beginPath(); vg.arc(16, 24, 10, -PI * 0.92, -PI * 0.08, false, 20); vg.stroke()
    vg.setLineDash(dash15)
    vg.setLineWidth(0.6)
    vg.setStrokeColor(r, g, b, a * 0.35)
    strokeLine(16, 24, 16, 4)

    vg.setLineDash(nil)
    local a0 = atan2(7 - 24, 5 - 16)
    local a1 = atan2(7 - 24, 27 - 16)
    local rad = 20.25
    local function pathCone()
      vg.beginPath()
      vg.moveTo(16, 24)
      vg.arc(16, 24, rad, a0, a1, false, 20)
      vg.closePath()
    end
    vg.setFillColor(r, g, b, a * 0.22)
    pathCone(); vg.fill()
    vg.setStrokeColor(r, g, b, a)
    vg.setLineWidth(1.4)
    pathCone(); vg.stroke()

    vg.setLineWidth(0.8)
    vg.setStrokeColor(r, g, b, a * 0.5)
    strokeLine(16, 21, 9, 11)
    strokeLine(16, 21, 23, 11)

    vg.setLineWidth(1.3)
    vg.setStrokeColor(r, g, b, a)
    drawOpenPoly({ 13, 13, 16, 9, 19, 13 })

    vg.setFillColor(1, 1, 1, a)
    vg.fillCircle(16, 24, 2.2, 14)
    vg.setLineWidth(1.0)
    vg.strokeCircle(16, 24, 2.2, 14)

  elseif key == "MAGE" then
    -- Compact 360° Phoenix push ring at origin
    vg.setLineDash(dash2)
    vg.setLineWidth(0.85)
    vg.setStrokeColor(r, g, b, a * 0.55)
    vg.strokeCircle(8, 16, 5.8, 18)
    vg.setLineDash(nil)
    vg.setLineWidth(1.0)
    vg.setStrokeColor(r, g, b, a * 0.25)
    vg.strokeCircle(8, 16, 3.8, 14)

    -- Wide continuous Solar Plasma Beam radiating right
    vg.setFillColor(r, g, b, a * 0.26)
    vg.roundRect("fill", 8, 11.2, 21, 9.6, 2.2)
    vg.setStrokeColor(r, g, b, a)
    vg.setLineWidth(1.25)
    vg.roundRect("line", 8, 11.2, 21, 9.6, 2.2)

    -- Bright core spine & directional chevrons
    vg.setFillColor(1, 1, 1, a * 0.92)
    vg.roundRect("fill", 8.5, 14.9, 19.5, 2.2, 1.0)
    vg.setLineWidth(1.1)
    vg.setStrokeColor(r, g, b, a * 0.85)
    drawOpenPoly({ 18, 13.0, 21.5, 16, 18, 19.0 })
    drawOpenPoly({ 23.5, 13.0, 27, 16, 23.5, 19.0 })

    vg.setFillColor(1, 1, 1, a)
    vg.fillCircle(8, 16, 2.2, 14)
    vg.setLineWidth(1.0)
    vg.strokeCircle(8, 16, 2.2, 14)

  elseif key == "ROGUE" then
    vg.setLineDash(dash15)
    vg.setLineWidth(0.6)
    vg.setStrokeColor(r, g, b, a * 0.25)
    strokeLine(8, 16, 24, 16)
    vg.setLineDash(nil)
    vg.setLineWidth(0.7)
    vg.setStrokeColor(r, g, b, a * 0.30)
    strokeLine(16, 28, 16, 4)

    vg.setFillColor(r, g, b, a * 0.22)
    vg.roundRect("fill", 13, 5, 6, 21, 3)
    vg.setStrokeColor(r, g, b, a)
    vg.setLineWidth(1.3)
    vg.roundRect("line", 13, 5, 6, 21, 3)

    vg.setLineWidth(1.4)
    drawOpenPoly({ 12, 11, 16, 5, 20, 11 })
    vg.setLineWidth(1.1)
    vg.setStrokeColor(r, g, b, a * 0.75)
    drawOpenPoly({ 13, 17, 16, 12, 19, 17 })

    vg.setLineWidth(0.9)
    vg.setStrokeColor(r, g, b, a * 0.5)
    strokeLine(7, 13, 10, 13)
    strokeLine(22, 13, 25, 13)
    vg.setLineWidth(0.8)
    vg.setStrokeColor(r, g, b, a * 0.4)
    strokeLine(9, 19, 11, 19)
    strokeLine(21, 19, 23, 19)

    vg.setFillColor(1, 1, 1, a)
    vg.fillCircle(16, 26, 2.2, 14)
    vg.setStrokeColor(r, g, b, a)
    vg.setLineWidth(1.0)
    vg.strokeCircle(16, 26, 2.2, 14)

  elseif key == "BARBARIAN" then
    vg.setLineDash(dash2)
    vg.setLineWidth(0.6)
    vg.setStrokeColor(r, g, b, a * 0.30)
    vg.strokeCircle(16, 16, 13, 28)

    vg.setLineDash(nil)
    vg.setFillColor(r, g, b, a * 0.22)
    fillStarFan(16, 16, barbStarPoly)
    vg.setStrokeColor(r, g, b, a)
    vg.setLineWidth(1.3)
    drawPoly(barbStarPoly, "line")

    vg.setLineWidth(1.0)
    vg.setStrokeColor(r, g, b, a * 0.6)
    strokeLine(16, 16, 16, 6)
    strokeLine(16, 16, 25, 16)
    strokeLine(16, 16, 16, 26)
    strokeLine(16, 16, 7, 16)

    vg.setFillColor(1, 1, 1, a)
    vg.fillCircle(16, 16, 2.5, 14)
    vg.setStrokeColor(r, g, b, a)
    vg.setLineWidth(1.2)
    vg.strokeCircle(16, 16, 2.5, 14)

  else -- ALCHEMIST
    vg.setLineDash(dash2)
    vg.setLineWidth(0.6)
    vg.setStrokeColor(r, g, b, a * 0.25)
    vg.strokeEllipse(16, 18, 14, 9, 0, 28)

    vg.setLineDash(nil)
    vg.setFillColor(r, g, b, a * 0.24)
    vg.fillEllipse(16, 18, 11, 6.5, 0, 26)
    vg.setStrokeColor(r, g, b, a)
    vg.setLineWidth(1.3)
    vg.strokeEllipse(16, 18, 11, 6.5, 0, 26)

    vg.setFillColor(r, g, b, a * 0.8)
    vg.fillCircle(12, 16, 1.4, 12)
    vg.fillCircle(19, 17, 1.6, 12)
    vg.setFillColor(r, g, b, a * 0.9)
    vg.fillCircle(15, 19.5, 1.2, 12)

    vg.setStrokeColor(r, g, b, a * 0.75)
    vg.setLineWidth(0.9)
    vg.strokeCircle(16, 11, 1.5, 12)
    vg.setStrokeColor(r, g, b, a * 0.6)
    vg.setLineWidth(0.8)
    vg.strokeCircle(21, 13, 1.2, 12)
    vg.strokeCircle(11, 12, 1.0, 12)

    vg.setStrokeColor(r, g, b, a * 0.5)
    vg.beginPath()
    vg.moveTo(16, 13)
    vg.quadraticCurveTo(15, 10, 16, 7, 8)
    vg.stroke()

    vg.setFillColor(1, 1, 1, a)
    vg.fillCircle(16, 18, 2.0, 14)
    vg.setStrokeColor(r, g, b, a)
    vg.setLineWidth(1.0)
    vg.strokeCircle(16, 18, 2.0, 14)
  end

  endIcon()
end

-- =========================================================
-- 3. ASTROLABE 14 TALENT RUNES (TALENT_RUNES_SVG, 24x24)
-- =========================================================

M.TALENT_RUNE_KEYS = {
  "damage", "crit", "cooldown", "execute",
  "hp", "armor", "speed", "regen", "phoenix",
  "magnet", "gold", "xp", "reroll", "transmute",
}

local runeStar4 = { 12, 1, 15, 9, 23, 12, 15, 15, 12, 23, 9, 15, 1, 12, 9, 9 }
local runeStar8 = { 12, 6, 14, 10, 18, 12, 14, 14, 12, 18, 10, 14, 6, 12, 10, 10 }
local runeHexHp = { 12, 2, 20, 8, 18, 17, 12, 22, 6, 17, 4, 8 }
local runeTransmuteHex = { 3, 8, 12, 3, 21, 8, 21, 18, 12, 23, 3, 18 }

function M.drawTalentRune(talentId, cx, cy, size, color, alpha)
  local r, g, b, a = unpackColor(color, alpha)
  local id = tostring(talentId or "damage")

  beginIcon(cx, cy, size or 24, 24)
  vg.setStrokeColor(r, g, b, a)
  vg.setFillColor(r, g, b, a)
  vg.setLineWidth(1.8)

  if id == "damage" then
    drawPoly(runeStar4, "line")
    vg.fillCircle(12, 12, 3, 16)

  elseif id == "crit" then
    vg.strokeCircle(12, 12, 8, 24)
    strokeLine(12, 2, 12, 6)
    strokeLine(12, 18, 12, 22)
    strokeLine(2, 12, 6, 12)
    strokeLine(18, 12, 22, 12)
    vg.fillCircle(12, 12, 2, 14)

  elseif id == "cooldown" then
    drawPoly({ 6, 2, 18, 2, 12, 12 }, "line")
    drawPoly({ 12, 12, 18, 22, 6, 22 }, "line")
    strokeLine(6, 2, 18, 2)
    strokeLine(6, 22, 18, 22)

  elseif id == "execute" then
    drawPoly({ 14, 2, 18, 6, 10, 14, 6, 10 }, "line")
    drawPoly({ 6, 14, 2, 18, 6, 22, 10, 18 }, "line")
    strokeLine(18, 6, 22, 2)

  elseif id == "hp" then
    drawPoly(runeHexHp, "line")
    strokeLine(12, 2, 12, 22)
    strokeLine(4, 8, 20, 8)

  elseif id == "armor" then
    vg.beginPath()
    vg.moveTo(12, 2)
    vg.lineTo(4, 5)
    vg.lineTo(4, 11.09)
    vg.bezierCurveTo(4, 16.14, 7.41, 20.85, 12, 22, 8)
    vg.bezierCurveTo(16.59, 20.85, 20, 16.14, 20, 11.09, 8)
    vg.lineTo(20, 5)
    vg.closePath()
    vg.stroke()
    drawOpenPoly({ 9, 10, 12, 13, 15, 10 })

  elseif id == "speed" then
    drawOpenPoly({ 4, 14, 10, 8, 14, 12, 20, 6 })
    drawOpenPoly({ 14, 6, 20, 6, 20, 12 })
    strokeLine(2, 18, 10, 18)

  elseif id == "regen" then
    strokeLine(12, 2, 12, 22)
    vg.beginPath()
    vg.moveTo(17, 5)
    vg.lineTo(9.5, 5)
    vg.arc(9.5, 8.5, 3.5, -PI * 0.5, PI * 0.5, true, 12)
    vg.lineTo(14.5, 12)
    vg.arc(14.5, 15.5, 3.5, -PI * 0.5, PI * 0.5, false, 12)
    vg.lineTo(6, 19)
    vg.stroke()
    vg.setLineDash(dash2)
    vg.strokeCircle(12, 12, 6, 20)

  elseif id == "phoenix" then
    vg.beginPath()
    vg.moveTo(12, 3)
    vg.bezierCurveTo(10.5, 5, 9, 7, 9, 10, 8)
    vg.bezierCurveTo(9, 12.5, 10.5, 14, 12, 16, 8)
    vg.bezierCurveTo(13.5, 14, 15, 12.5, 15, 10, 8)
    vg.bezierCurveTo(15, 7, 13.5, 5, 12, 3, 8)
    vg.stroke()
    vg.beginPath()
    vg.moveTo(5, 10)
    vg.bezierCurveTo(7, 9, 9, 9, 11, 11, 6)
    vg.bezierCurveTo(10, 14, 8, 15, 5, 15, 6)
    vg.closePath()
    vg.stroke()
    vg.beginPath()
    vg.moveTo(19, 10)
    vg.bezierCurveTo(17, 9, 15, 9, 13, 11, 6)
    vg.bezierCurveTo(14, 14, 16, 15, 19, 15, 6)
    vg.closePath()
    vg.stroke()

  elseif id == "magnet" then
    vg.beginPath()
    vg.moveTo(5, 3)
    vg.lineTo(5, 9)
    vg.arc(12, 9, 7, PI, 0, true, 18)
    vg.lineTo(19, 3)
    vg.stroke()
    strokeLine(3, 7, 7, 7)
    strokeLine(17, 7, 21, 7)

  elseif id == "gold" then
    vg.strokeCircle(12, 12, 9, 24)
    drawPoly(runeStar8, "line")

  elseif id == "xp" then
    vg.beginPath()
    vg.moveTo(2, 4)
    vg.lineTo(2, 20)
    vg.bezierCurveTo(6, 20, 8, 22, 12, 22, 8)
    vg.bezierCurveTo(16, 22, 18, 20, 22, 20, 8)
    vg.lineTo(22, 4)
    vg.bezierCurveTo(18, 4, 16, 6, 12, 6, 8)
    vg.bezierCurveTo(8, 6, 6, 4, 2, 4, 8)
    vg.closePath()
    vg.stroke()
    strokeLine(12, 6, 12, 22)

  elseif id == "reroll" then
    vg.roundRect("line", 3, 3, 18, 18, 4)
    vg.fillCircle(8, 8, 1.5, 12)
    vg.fillCircle(16, 8, 1.5, 12)
    vg.fillCircle(12, 12, 1.5, 12)
    vg.fillCircle(8, 16, 1.5, 12)
    vg.fillCircle(16, 16, 1.5, 12)

  else -- transmute
    drawPoly(runeTransmuteHex, "line")
    strokeLine(12, 3, 12, 23)
    strokeLine(3, 8, 21, 8)
    vg.setFillColor(0.945, 0.769, 0.059, a)
    vg.fillCircle(12, 13, 3, 16)
  end

  endIcon()
end

-- =========================================================
-- 4. NAVIGATION, POSE, SKULL, CROWN, BLOOD DROP (24x24)
-- =========================================================

M.NAV_ICON_KEYS = {
  "globe", "souls_star", "astrolabe_star", "bestiary_book", "achievements_star",
  "chevron_left", "chevron_right", "chevron_up", "chevron_down",
  "close", "back_arrow", "play", "pause", "home",
  "sound_on", "sound_off", "warning", "lock", "check", "stopwatch",
  "pose_rotate", "pose_idle", "pose_attack", "pose_power",
  "skull", "horned_skull", "death_skull", "crown", "winged_crown", "blood_drop",
}

local star5Outline = { 12, 2, 15, 8, 21, 9, 17, 14, 18, 20, 12, 17, 6, 20, 7, 14, 3, 9, 9, 8 }

local function drawCrownGlyph(r, g, b, a)
  -- Linear highlight top->gold->amber layered via polygon strips + outline
  vg.setFillColor(1.0, 0.94, 0.65, a)
  drawPoly({ 4, 8, 8.5, 11, 12, 4, 15.5, 11, 20, 8, 18, 18, 6, 18 }, "fill")
  vg.setFillColor(r, g, b, a * 0.72)
  drawPoly({ 5.2, 13, 18.8, 13, 18, 18, 6, 18 }, "fill")
  vg.setStrokeColor(1.0, 0.94, 0.72, a)
  vg.setLineWidth(0.7)
  drawPoly({ 4, 8, 8.5, 11, 12, 4, 15.5, 11, 20, 8, 18, 18, 6, 18 }, "line")
  vg.setStrokeColor(1.0, 0.82, 0.40, a)
  vg.setLineWidth(1.2)
  strokeLine(6, 20, 18, 20)
  strokeLine(7, 16, 17, 16)
  vg.setFillColor(0.208, 0.141, 0.243, a)
  drawPoly({ 12, 11, 13.5, 13, 12, 15, 10.5, 13 }, "fill")
  vg.setFillColor(1.0, 0.94, 0.72, a)
  drawPoly({ 12, 1, 13, 2, 12, 3, 11, 2 }, "fill")
  drawPoly({ 2.5, 5.5, 3.5, 6.5, 2.5, 7.5, 1.5, 6.5 }, "fill")
  drawPoly({ 21.5, 5.5, 22.5, 6.5, 21.5, 7.5, 20.5, 6.5 }, "fill")
end

function M.drawNavIcon(name, cx, cy, size, color, alpha)
  local r, g, b, a = unpackColor(color, alpha)
  local id = tostring(name or "souls_star")
  local vb = (id == "winged_crown") and 36 or 24

  beginIcon(cx, cy, size or 20, vb)
  vg.setStrokeColor(r, g, b, a)
  vg.setFillColor(r, g, b, a)
  vg.setLineWidth(1.9)

  if id == "globe" then
    vg.setLineWidth(1.7)
    vg.beginPath()
    vg.moveTo(12, 2)
    vg.arc(12, 10.5, 8.5, -PI * 0.5, PI * 0.5, false, 18)
    vg.bezierCurveTo(10.8, 19, 9.6, 18.7, 8.4, 18.2, 6)
    vg.lineTo(4, 21.5)
    vg.lineTo(5.2, 16.5)
    vg.bezierCurveTo(4.0, 14.8, 3.5, 12.8, 3.5, 10.5, 6)
    vg.arc(12, 10.5, 8.5, PI, -PI * 0.5, false, 12)
    vg.stroke()
    strokeLine(3.5, 10.5, 20.5, 10.5)
    strokeLine(12, 2, 12, 19)
    vg.strokeEllipse(12, 10.5, 4.5, 8.5, 0, 22)
    vg.beginPath(); vg.moveTo(5.5, 6.5); vg.quadraticCurveTo(12, 8.5, 18.5, 6.5, 10); vg.stroke()
    vg.beginPath(); vg.moveTo(5.5, 14.5); vg.quadraticCurveTo(12, 12.5, 18.5, 14.5, 10); vg.stroke()

  elseif id == "souls_star" or id == "astrolabe_star" then
    vg.setLineWidth(2.0)
    drawPoly(runeStar4, "line")
    vg.fillCircle(12, 12, 3, 14)

  elseif id == "bestiary_book" then
    vg.setLineWidth(2.0)
    vg.beginPath()
    vg.moveTo(4, 19.5)
    vg.arc(6.5, 19.5, 2.5, PI, PI * 1.5, false, 10)
    vg.lineTo(20, 17)
    vg.stroke()
    vg.beginPath()
    vg.moveTo(6.5, 2)
    vg.lineTo(20, 2)
    vg.lineTo(20, 22)
    vg.lineTo(6.5, 22)
    vg.arc(6.5, 19.5, 2.5, PI * 0.5, PI, false, 10)
    vg.lineTo(4, 4.5)
    vg.arc(6.5, 4.5, 2.5, PI, PI * 1.5, false, 10)
    vg.stroke()
    vg.fillCircle(12, 9, 2, 12)

  elseif id == "achievements_star" then
    vg.setLineWidth(1.9)
    drawPoly(star5Outline, "line")
    vg.fillCircle(12, 12, 3, 14)

  elseif id == "chevron_left" then
    vg.setLineWidth(2.2)
    drawOpenPoly({ 15, 18, 9, 12, 15, 6 })

  elseif id == "chevron_right" then
    vg.setLineWidth(2.2)
    drawOpenPoly({ 9, 18, 15, 12, 9, 6 })

  elseif id == "chevron_up" then
    vg.setLineWidth(2.2)
    drawOpenPoly({ 6, 15, 12, 9, 18, 15 })

  elseif id == "chevron_down" then
    vg.setLineWidth(2.2)
    drawOpenPoly({ 6, 9, 12, 15, 18, 9 })

  elseif id == "close" then
    vg.setLineWidth(2.2)
    strokeLine(5, 5, 19, 19)
    strokeLine(19, 5, 5, 19)

  elseif id == "back_arrow" then
    vg.setLineWidth(2.2)
    strokeLine(19, 12, 5, 12)
    drawOpenPoly({ 11, 6, 5, 12, 11, 18 })

  elseif id == "play" then
    drawPoly({ 6, 4, 19, 12, 6, 20 }, "fill")

  elseif id == "pause" then
    vg.roundRect("fill", 5, 4, 4.5, 16, 1.5)
    vg.roundRect("fill", 14.5, 4, 4.5, 16, 1.5)

  elseif id == "home" then
    vg.setLineWidth(2.0)
    drawOpenPoly({ 3, 10.5, 12, 3, 21, 10.5 })
    drawOpenPoly({ 5, 9, 5, 20, 10, 20, 10, 14, 14, 14, 14, 20, 19, 20, 19, 9 })

  elseif id == "sound_on" then
    drawPoly({ 4, 9, 8, 9, 13, 5, 13, 19, 8, 15, 4, 15 }, "fill")
    vg.setLineWidth(1.8)
    vg.beginPath(); vg.arc(13.5, 12, 4, -0.75, 0.75, false, 12); vg.stroke()
    vg.beginPath(); vg.arc(13.5, 12, 7.2, -0.82, 0.82, false, 14); vg.stroke()

  elseif id == "sound_off" then
    drawPoly({ 4, 9, 8, 9, 13, 5, 13, 19, 8, 15, 4, 15 }, "fill")
    vg.setLineWidth(2.0)
    strokeLine(16, 9, 21, 14)
    strokeLine(21, 9, 16, 14)

  elseif id == "warning" then
    drawPoly({ 12, 2, 1, 21, 23, 21 }, "fill")
    vg.setFillColor(0.031, 0.055, 0.110, a)
    vg.roundRect("fill", 11, 9.5, 2, 5.2, 0.8)
    vg.fillCircle(12, 17.8, 1.25, 12)

  elseif id == "lock" then
    vg.setLineWidth(2.1)
    vg.beginPath()
    vg.moveTo(7.5, 10)
    vg.lineTo(7.5, 7)
    vg.arc(12, 7, 4.5, PI, 0, false, 14)
    vg.lineTo(16.5, 10)
    vg.stroke()
    vg.roundRect("fill", 4.5, 10, 15, 11.5, 2.2)
    vg.setFillColor(0.05, 0.06, 0.10, a)
    vg.fillCircle(12, 14.5, 1.7, 12)
    vg.fillRect(11.1, 15.2, 1.8, 3.2)

  elseif id == "check" then
    vg.setLineWidth(2.5)
    drawOpenPoly({ 4, 12, 9, 17, 20, 6 })

  elseif id == "stopwatch" then
    vg.setLineWidth(1.9)
    vg.strokeCircle(12, 13.5, 7.8, 24)
    strokeLine(12, 9.5, 12, 13.5)
    strokeLine(12, 13.5, 15, 15.5)
    vg.fillRect(9.5, 2, 5, 2)
    strokeLine(17.5, 5.5, 19.5, 7.5)

  elseif id == "pose_rotate" then
    vg.setLineWidth(2.2)
    vg.beginPath(); vg.arc(12, 12, 8.8, 0, -2.68, true, 18); vg.lineTo(3, 8); vg.stroke()
    drawOpenPoly({ 3, 3, 3, 8, 8, 8 })
    vg.beginPath(); vg.arc(12, 12, 8.8, PI, PI - 2.68, true, 18); vg.lineTo(21, 16); vg.stroke()
    drawOpenPoly({ 21, 21, 21, 16, 16, 16 })

  elseif id == "pose_idle" then
    vg.setLineWidth(2.0)
    vg.beginPath()
    vg.moveTo(12, 2)
    vg.lineTo(4, 5)
    vg.lineTo(4, 11)
    vg.bezierCurveTo(4, 16.2, 7.4, 21.1, 12, 22.5, 8)
    vg.bezierCurveTo(16.6, 21.1, 20, 16.2, 20, 11, 8)
    vg.lineTo(20, 5)
    vg.closePath()
    vg.stroke()
    vg.fillCircle(12, 11, 2.5, 14)

  elseif id == "pose_attack" then
    vg.setLineWidth(2.0)
    drawOpenPoly({ 14.5, 17.5, 3, 6, 3, 3, 6, 3, 17.5, 14.5 })
    drawOpenPoly({ 13, 19, 19, 21, 21, 15, 18.5, 12.5 })
    drawOpenPoly({ 9.5, 17.5, 21, 6, 21, 3, 18, 3, 6.5, 14.5 })
    strokeLine(3, 21, 6, 18)
    strokeLine(21, 21, 18, 18)

  elseif id == "pose_power" then
    vg.setLineWidth(1.0)
    local bolt = { 13, 2, 3, 14, 12, 14, 11, 22, 21, 10, 12, 10 }
    fillStarFan(12, 12, bolt)
    drawPoly(bolt, "line")

  elseif id == "skull" then
    vg.fillCircle(12, 10, 7.8, 22)
    vg.roundRect("fill", 7.6, 15.5, 8.8, 4.5, 0.8)
    vg.setFillColor(0.071, 0.086, 0.133, a)
    vg.fillCircle(9, 10, 1.8, 12)
    vg.fillCircle(15, 10, 1.8, 12)
    vg.setStrokeColor(0.071, 0.086, 0.133, a)
    vg.setLineWidth(1.4)
    strokeLine(10, 17.8, 10, 20.2)
    strokeLine(14, 17.8, 14, 20.2)

  elseif id == "horned_skull" then
    -- Horns in crimson (#c0392b or tint)
    vg.setFillColor(0.753, 0.224, 0.169, a)
    vg.beginPath()
    vg.moveTo(3, 4); vg.quadraticCurveTo(5.5, 9, 9, 10); vg.quadraticCurveTo(7.5, 6, 3, 4, 8); vg.closePath(); vg.fill()
    vg.beginPath()
    vg.moveTo(21, 4); vg.quadraticCurveTo(18.5, 9, 15, 10); vg.quadraticCurveTo(16.5, 6, 21, 4, 8); vg.closePath(); vg.fill()
    vg.setFillColor(0.945, 0.949, 0.965, a)
    vg.fillCircle(12, 10.8, 7.6, 22)
    vg.roundRect("fill", 7.8, 16, 8.4, 4.8, 0.8)
    vg.setFillColor(1.0, 0.09, 0.267, a)
    vg.fillCircle(9.2, 11.5, 1.6, 12)
    vg.fillCircle(14.8, 11.5, 1.6, 12)
    vg.setFillColor(0.118, 0.153, 0.180, a)
    drawPoly({ 12, 13.5, 11, 15.5, 13, 15.5 }, "fill")
    strokeLine(9.8, 18, 9.8, 21)
    strokeLine(12, 18, 12, 21)
    strokeLine(14.2, 18, 14.2, 21)

  elseif id == "death_skull" then
    -- Monumental floating crimson-lit skull & crossed bones (death-sigil-icon parity)
    -- 1. Crossed femurs behind skull with epiphyses
    local boneAlpha = a * 0.92
    local function drawBone(ang)
      vg.push()
      vg.translate(12, 17.8)
      vg.rotate(ang)
      vg.setFillColor(0.96, 0.86, 0.86, boneAlpha)
      vg.roundRect("fill", -9.2, -1.05, 18.4, 2.1, 0.8)
      vg.fillCircle(-8.8, -1.05, 1.45, 12)
      vg.fillCircle(-8.8, 1.05, 1.45, 12)
      vg.fillCircle(8.8, -1.05, 1.45, 12)
      vg.fillCircle(8.8, 1.05, 1.45, 12)
      vg.setFillColor(0.910, 0.255, 0.094, boneAlpha * 0.45)
      vg.roundRect("fill", -7.5, 0.1, 15.0, 0.95, 0.4)
      vg.pop()
    end
    drawBone(0.46)
    drawBone(-0.46)

    -- 2. Outer crimson shadow halo on cranium
    vg.setShadow(3.2, { 0.91, 0.25, 0.10, 0.55 * a }, 0, 0.6)
    -- Cranium dome + cheekbones + mandible (layered white -> rose -> ember gradient)
    vg.setFillColor(1, 1, 1, a)
    vg.fillEllipse(12, 9.6, 6.8, 6.2, 0, 26)
    vg.fillEllipse(8.2, 12.6, 2.5, 2.0, 0.2, 16)
    vg.fillEllipse(15.8, 12.6, 2.5, 2.0, -0.2, 16)
    vg.clearShadow()

    -- Mandible gradient layers (white -> #ff9b9b -> #e84118)
    vg.setFillColor(1.0, 0.72, 0.72, a)
    vg.roundRect("fill", 8.1, 14.2, 7.8, 3.2, 1.2)
    vg.setFillColor(0.910, 0.255, 0.094, a * 0.95)
    vg.roundRect("fill", 8.7, 16.5, 6.6, 2.3, 1.1)

    -- Brow highlight
    vg.setStrokeColor(1, 0.96, 0.96, a * 0.85)
    vg.setLineWidth(0.75)
    vg.beginPath()
    vg.arc(12, 9.2, 5.4, -2.55, -0.59, false, 16)
    vg.stroke()

    -- Deep eye sockets + burning eye gleam
    vg.setFillColor(0.11, 0.03, 0.05, a)
    vg.fillEllipse(9.2, 10.8, 2.15, 1.85, -0.18, 16)
    vg.fillEllipse(14.8, 10.8, 2.15, 1.85, 0.18, 16)
    vg.setFillColor(1.0, 0.28, 0.34, a)
    vg.fillCircle(9.2, 10.9, 0.85, 12)
    vg.fillCircle(14.8, 10.9, 0.85, 12)
    vg.setFillColor(1.0, 0.92, 0.65, a)
    vg.fillCircle(9.1, 10.7, 0.38, 10)
    vg.fillCircle(14.9, 10.7, 0.38, 10)

    -- Nasal cavity (inverted heart / spade)
    vg.setFillColor(0.11, 0.03, 0.05, a)
    drawPoly({ 12, 12.1, 10.9, 14.3, 12, 14.0, 13.1, 14.3 }, "fill")

    -- Teeth slits
    vg.setStrokeColor(0.14, 0.03, 0.05, a * 0.92)
    vg.setLineWidth(0.65)
    strokeLine(9.5, 15.3, 9.5, 17.8)
    strokeLine(10.75, 15.2, 10.75, 18.0)
    strokeLine(12.0, 15.1, 12.0, 18.0)
    strokeLine(13.25, 15.2, 13.25, 18.0)
    strokeLine(14.5, 15.3, 14.5, 17.8)

  elseif id == "crown" then
    drawCrownGlyph(r, g, b, a)

  elseif id == "winged_crown" then
    -- vb = 36: center (18, 18), wings left/right tilted +-12 deg + rune ring + crown center
    local ang = 0.21
    -- Left tapered wing
    vg.push()
    vg.translate(18, 18)
    vg.rotate(-ang)
    vg.setFillColor(1.0, 0.82, 0.40, a * 0.10)
    drawPoly({ -16.5, -2.5, -6.5, -3.2, -6.5, 3.2, -14.5, 2.2 }, "fill")
    vg.setStrokeColor(1.0, 0.82, 0.40, a * 0.55)
    vg.setLineWidth(0.75)
    strokeLine(-16.5, -2.8, -6.5, -3.2)
    vg.setStrokeColor(1.0, 0.82, 0.40, a * 0.28)
    strokeLine(-14.5, 2.4, -6.5, 3.2)
    vg.pop()

    -- Right tapered wing
    vg.push()
    vg.translate(18, 18)
    vg.rotate(ang)
    vg.setFillColor(1.0, 0.82, 0.40, a * 0.10)
    drawPoly({ 6.5, -3.2, 16.5, -2.5, 14.5, 2.2, 6.5, 3.2 }, "fill")
    vg.setStrokeColor(1.0, 0.82, 0.40, a * 0.55)
    vg.setLineWidth(0.75)
    strokeLine(6.5, -3.2, 16.5, -2.8)
    vg.setStrokeColor(1.0, 0.82, 0.40, a * 0.28)
    strokeLine(6.5, 3.2, 14.5, 2.4)
    vg.pop()

    -- Outer faint halo ring + top/bottom gleam diamonds
    vg.setStrokeColor(1.0, 0.82, 0.40, a * 0.45)
    vg.setLineWidth(0.7)
    vg.strokeCircle(18, 18, 9.8, 28)
    vg.setLineDash({ 1.5, 1.5 })
    vg.setStrokeColor(1.0, 0.82, 0.40, a * 0.25)
    vg.strokeCircle(18, 18, 11.4, 28)
    vg.setLineDash(nil)

    vg.setFillColor(1.0, 0.945, 0.74, a)
    drawPoly({ 18, 5.2, 18.9, 6.1, 18, 7.0, 17.1, 6.1 }, "fill")
    drawPoly({ 18, 29.0, 18.9, 29.9, 18, 30.8, 17.1, 29.9 }, "fill")

    -- Central 24x24 crown scaled down slightly inside ring
    vg.push()
    vg.translate(18, 18)
    vg.scale(0.68, 0.68)
    vg.translate(-12, -12)
    vg.setShadow(3, { 0.945, 0.769, 0.059, 0.45 * a }, 0, 0)
    drawCrownGlyph(r, g, b, a)
    vg.clearShadow()
    vg.pop()

  elseif id == "blood_drop" then
    -- Organic Bezier droplet from bloodAltarRenderer.js & index.html
    vg.beginPath()
    vg.moveTo(12, 2.2)
    vg.bezierCurveTo(6.2, 9.6, 5.0, 12.2, 5.0, 15.2, 12)
    vg.arc(12, 15.2, 7.0, PI, 0, true, 16)
    vg.bezierCurveTo(19.0, 12.2, 17.8, 9.6, 12, 2.2, 12)
    vg.closePath()
    vg.fill()

    -- Inner crescent specular highlight
    vg.setStrokeColor(1, 0.85, 0.85, a * 0.72)
    vg.setLineWidth(1.5)
    vg.beginPath()
    vg.moveTo(8.8, 15.2)
    vg.arc(12, 15.2, 3.2, PI, PI * 1.48, false, 10)
    vg.stroke()
  elseif id == "settings_gear" or id == "gear" then
    vg.setLineWidth(1.9)
    vg.strokeCircle(12, 12, 3.3, 16)
    vg.strokeCircle(12, 12, 6.8, 20)
    vg.setLineWidth(2.3)
    for i = 0, 7 do
      local ang = (i * PI) / 4
      local ca, sa = math.cos(ang), math.sin(ang)
      strokeLine(12 + ca * 6.6, 12 + sa * 6.6, 12 + ca * 9.6, 12 + sa * 9.6)
    end

  elseif id == "power_exit" or id == "exit" then
    vg.setLineWidth(2.1)
    vg.beginPath()
    vg.arc(12, 12.6, 7.4, -PI * 0.28, PI * 1.28, false, 20)
    vg.stroke()
    strokeLine(12, 3.2, 12, 11.4)

  else
    -- Unknown icon graceful diamond fallback
    drawPoly({ 12, 4, 20, 12, 12, 20, 4, 12 }, "fill")
  end

  endIcon()
end

-- =========================================================
-- 5. RELIC NOTIFICATION PIP (.relic-notification-pip)
-- =========================================================

local PIP_THEMES = {
  bestiary = {
    ring = { 0.000, 0.961, 0.831 }, -- #00f5d4
    body = { 0.035, 0.518, 0.890 }, -- #0984e3
    glow = { 0.000, 0.961, 0.831 },
    icon = { 0.016, 0.071, 0.118 }, -- #04121e
  },
  achievements = {
    ring = { 0.753, 0.518, 0.988 }, -- #c084fc
    body = { 0.659, 0.333, 0.969 }, -- #a855f7
    glow = { 0.753, 0.518, 0.988 },
    icon = { 0.102, 0.031, 0.149 }, -- #1a0826
  },
  talents = {
    ring = { 1.000, 0.820, 0.400 }, -- #ffd166
    body = { 0.945, 0.769, 0.059 }, -- #f1c40f
    glow = { 1.000, 0.820, 0.400 },
    icon = { 0.169, 0.094, 0.008 }, -- #2b1802
  },
}

local microStar4 = { 0, -3.4, 0.9, -0.9, 3.4, 0, 0.9, 0.9, 0, 3.4, -0.9, 0.9, -3.4, 0, -0.9, -0.9 }
local microStar5 = { 0, -3.3, 1.0, -1.1, 3.2, -0.8, 1.6, 0.9, 2.0, 3.1, 0, 1.9, -2.0, 3.1, -1.6, 0.9, -3.2, -0.8, -1.0, -1.1 }

function M.drawNotificationPip(cx, cy, kind, t, scale, overrideColor)
  local spec = PIP_THEMES[kind or "talents"] or PIP_THEMES.talents
  local ringCol = overrideColor or spec.ring
  local bodyCol = overrideColor or spec.body
  local glyphCol = spec.icon
  local sc = scale or 1
  local tm = t or 0

  -- relicPipFloat 2.2s ease-in-out vertical bobbing
  local bob = sin(tm * (TAU / 2.2)) * 1.6 * sc
  local px, py = cx, cy + bob

  -- relicPipRingPulse 2.0s cycle
  local ringPhase = (tm / 2.0) % 1.0
  local ringRadius = (4.2 + ringPhase * 7.8) * sc
  local ringAlpha = max(0, (1.0 - ringPhase) * 0.92)

  vg.push()
  vg.clearShadow()
  vg.setLineDash(nil)
  vg.setBlendMode("alpha")

  -- Expanding outer pulse ring
  if ringAlpha > 0.02 then
    vg.setStrokeColor(ringCol[1], ringCol[2], ringCol[3], ringAlpha)
    vg.setLineWidth(1.4 * sc)
    vg.strokeCircle(px, py, ringRadius, 22)
  end

  -- Soft glow + rotated 45deg diamond body (10x10 CSS base -> radius ~7.07)
  local half = 5.0 * sc
  vg.push()
  vg.translate(px, py)
  vg.rotate(PI * 0.25)
  vg.setShadow(5 * sc, { ringCol[1], ringCol[2], ringCol[3], 0.72 }, 0, 0)
  vg.setFillColor(bodyCol[1], bodyCol[2], bodyCol[3], 1)
  vg.roundRect("fill", -half, -half, half * 2, half * 2, 1.8 * sc)
  vg.clearShadow()
  -- Subtle bright highlight bevel on top-left corner
  vg.setFillColor(1, 1, 1, 0.42)
  vg.roundRect("fill", -half * 0.72, -half * 0.72, half * 0.78, half * 0.78, 1.0 * sc)
  vg.setStrokeColor(1, 1, 1, 0.95)
  vg.setLineWidth(1.0 * sc)
  vg.roundRect("line", -half, -half, half * 2, half * 2, 1.8 * sc)
  vg.pop()

  -- Unrotated micro-glyph in center
  vg.push()
  vg.translate(px, py)
  vg.scale(sc, sc)
  vg.setFillColor(glyphCol[1], glyphCol[2], glyphCol[3], 0.95)
  if kind == "bestiary" then
    fillStarFan(0, 0, microStar4)
  elseif kind == "achievements" then
    fillStarFan(0, 0, microStar5)
  else
    vg.fillCircle(0, 0, 2.2, 12)
  end
  vg.pop()

  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.setLineWidth(1)
end

return M
