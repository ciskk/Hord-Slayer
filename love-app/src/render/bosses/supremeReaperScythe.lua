-- love-app/src/render/bosses/supremeReaperScythe.lua
-- 1:1 GPU vector port of Thanatos's monumental scythes:
--   drawOrnateScythe (render.js:1528-2064)
--   drawOffhandScythe (render.js:3196-3210)
--   drawBoomerangScythe (render.js:3302-3393)
--   drawUnarmedSoulFlames (render.js:3215-3297)

local vg = require("src.render.vg")

local M = {}

local math_sin = math.sin
local math_cos = math.cos
local math_atan2 = math.atan2
local math_floor = math.floor
local math_max = math.max
local PI = math.pi
local TAU = PI * 2

-- Pre-compiled static gradients (zero per-frame GC)
local G = {
  orbCyan = vg.compileStops({ { 0, "#81ecec" }, { 0.7, "#00cec9" }, { 1, "#008b8b" } }),
  orbRed = vg.compileStops({ { 0, "#ff6b81" }, { 0.7, "#ff4757" }, { 1, "#780016" } }),
  orbVuln = vg.compileStops({ { 0, "#7f8c8d" }, { 0.7, "#636e72" }, { 1, "#2d3436" } }),
  plasmaP2 = vg.compileStops({
    { 0, "rgba(255, 118, 117, 0.9)" },
    { 0.5, "rgba(192, 57, 43, 0.7)" },
    { 1, "rgba(142, 68, 173, 0)" },
  }),
  plasmaP3 = vg.compileStops({
    { 0, "rgba(255, 255, 255, 0.95)" },
    { 0.5, "rgba(255, 71, 87, 0.85)" },
    { 1, "rgba(142, 68, 173, 0)" },
  }),
  edgeSteel = vg.compileStops({
    { 0.0, "#53708a" },
    { 0.3, "#94bfd6" },
    { 0.7, "#dff9fb" },
    { 1.0, "#ffffff" },
  }),
  handFlame = vg.compileStops({
    { 0, "#ffffff" },
    { 0.3, "#81ecec" },
    { 0.7, "#00cec9" },
    { 1, "rgba(0, 206, 201, 0)" },
  }),
  grindSaw = vg.compileStops({
    { 0, "rgba(255, 255, 255, 0.85)" },
    { 0.35, "rgba(129, 236, 236, 0.65)" },
    { 0.75, "rgba(0, 206, 201, 0.45)" },
    { 1.0, "rgba(0, 206, 201, 0)" },
  }),
}

-- Reusable gradient descriptors
local descLin = vg.linearGradientCompiled(0, 0, 1, 0, G.edgeSteel)
local descRad = vg.radialGradientCompiled(0, 0, 0, 0, 0, 1, G.orbCyan)

local function useLinGrad(x0, y0, x1, y1, compiled)
  descLin.x0, descLin.y0, descLin.x1, descLin.y1 = x0, y0, x1, y1
  descLin.stopCount = compiled.stopCount
  descLin.stops = compiled.stops
  descLin.colors = compiled.colors
  descLin.stopsId = compiled.stopsId
  vg.setFillGradient(descLin)
end

local function useRadGrad(x0, y0, r0, x1, y1, r1, compiled)
  descRad.x0, descRad.y0, descRad.r0 = x0, y0, math_max(0, r0 or 0)
  descRad.x1, descRad.y1, descRad.r1 = x1, y1, math_max(0.001, r1 or 0.001)
  descRad.stopCount = compiled.stopCount
  descRad.stops = compiled.stops
  descRad.colors = compiled.colors
  descRad.stopsId = compiled.stopsId
  vg.setFillGradient(descRad)
end

local X_POSITIONS = { -55, -40, 2, 17, 56 }
local COLLAR_Y = { -72, -18, 36 }
local GLINTS = { { -25, -116 }, { -41, -88 }, { -68, -96 }, { -92, -88 }, { -122, -76 }, { -148, -52 }, { -170, -16 } }
local GHOST_BOSS = { scytheAngle = 0, scytheGlow = 0.5, crankAngle = 0 }
local SPINNING_BOSS = { scytheAngle = 0, scytheGlow = 0.8, crankAngle = 0 }
local DASH_12_8 = { 12, 8 }
local DASH_8_6 = { 8, 6 }
local DASH_2_2 = { 2, 2 }

-- Static polygon definitions (color keys resolved per palette state)
local BACK_RUBY_FACETS = {
  { pts = { { 14, -96 }, { 32, -101 }, { 50, -78 }, { 30, -82 } }, c = "bright", h = "high" },
  { pts = { { 32, -101 }, { 46, -90 }, { 56, -60 }, { 50, -78 } }, c = "high", h = "dark" },
  { pts = { { 30, -82 }, { 50, -78 }, { 56, -60 }, { 38, -68 } }, c = "mid", h = "deep" },
}

local STALACTITES = {
  { pts = { { -32, -74 }, { -36, -58 }, { -40, -74 } }, c = "mid", h = "bright" },
  { pts = { { -38, -74 }, { -43, -44 }, { -48, -74 } }, c = "dark", h = "high" },
  { pts = { { -46, -74 }, { -51, -56 }, { -56, -74 } }, c = "mid", h = "bright" },
  { pts = { { -54, -74 }, { -58, -65 }, { -62, -74 } }, c = "deep", h = "mid" },
}

local BASE_RUBY_FACETS = {
  { pts = { { -10, -96 }, { -25, -116 }, { -41, -108 }, { -26, -94 } }, c = "bright", h = "high" },
  { pts = { { -12, -88 }, { -26, -94 }, { -41, -88 }, { -23, -80 } }, c = "mid", h = "bright" },
  { pts = { { -14, -80 }, { -23, -80 }, { -41, -88 }, { -32, -74 } }, c = "dark", h = "mid" },
  { pts = { { -41, -108 }, { -48, -102 }, { -50, -86 }, { -41, -88 } }, c = "deep", h = "dark" },
}

local RUBY_FACETS = {
  { pts = { { -48, -102 }, { -68, -96 }, { -70, -82 }, { -50, -86 } }, c = "bright", h = "high" },
  { pts = { { -68, -96 }, { -92, -88 }, { -94, -74 }, { -70, -82 } }, c = "mid", h = "bright" },
  { pts = { { -92, -88 }, { -122, -76 }, { -120, -58 }, { -94, -74 } }, c = "bright", h = "glint" },
  { pts = { { -122, -76 }, { -148, -52 }, { -144, -34 }, { -120, -58 } }, c = "mid", h = "bright" },
  { pts = { { -148, -52 }, { -170, -16 }, { -160, -2 }, { -144, -34 } }, c = "dark", h = "mid" },
  { pts = { { -170, -16 }, { -182, 20 }, { -174, 28 }, { -160, -2 } }, c = "bright", h = "high" },
}

local PAL_NORMAL = {
  deep = "#45040d", dark = "#780c1b", mid = "#b7152b",
  bright = "#e8253b", high = "#ff4d61", glint = "#ffa8b5",
  tealMain = "#00cec9", tealGlow = "#81ecec", orb = G.orbCyan,
}
local PAL_ENRAGED = {
  deep = "#45040d", dark = "#780c1b", mid = "#b7152b",
  bright = "#e8253b", high = "#ff4d61", glint = "#ffa8b5",
  tealMain = "#ff4757", tealGlow = "#ff6b81", orb = G.orbRed,
}
local PAL_VULN = {
  deep = "#2d3436", dark = "#4b5766", mid = "#636e72",
  bright = "#8a99a8", high = "#b2bec3", glint = "#dfe6e9",
  tealMain = "#636e72", tealGlow = "#7f8c8d", orb = G.orbVuln,
}

local function drawFacetList(list, pal, strokeW)
  vg.setLineWidth(strokeW)
  for i = 1, #list do
    local f = list[i]
    local pts = f.pts
    vg.setFillColor(pal[f.c])
    vg.beginPath()
    vg.moveTo(pts[1][1], pts[1][2])
    for p = 2, #pts do
      vg.lineTo(pts[p][1], pts[p][2])
    end
    vg.closePath()
    vg.fill()
    vg.setStrokeColor(pal[f.h])
    vg.stroke()
  end
end

function M.drawOrnateScythe(e, bob, isVuln, isEnraged, collapseProg, frameCount, withCrimsonAura)
  bob = bob or 0
  collapseProg = collapseProg or 0
  local fc = frameCount or (e and e.clothWavePhase and math_floor(e.clothWavePhase * 30)) or 0
  local isGlow = (e and e.scytheGlow and e.scytheGlow > 0) or false
  local pal = isVuln and PAL_VULN or (isEnraged and PAL_ENRAGED or PAL_NORMAL)
  local tealMain = pal.tealMain
  local tealGlow = pal.tealGlow
  local metalDark = "#141a1f"
  local metalPlates = "#222d36"
  local metalRim = "#374754"
  local strapColor = "#3d4d5a"
  local steelSilver = "#dff9fb"
  local steelEdge = "#ffffff"

  vg.push()
  vg.translate(36, -10 + bob + collapseProg * 14)
  vg.rotate((e and e.scytheAngle) or -0.45)

  -- 1A. Coupler disc at end of shaft (y = 70)
  vg.setFillColor(metalPlates)
  vg.fillCircle(0, 70, 7.5, 20)
  vg.setStrokeColor(tealMain)
  vg.setLineWidth(1.8)
  vg.strokeCircle(0, 70, 7.5, 20)

  -- 1B. Articulated inertial crank arm (pivot at 0, 70)
  vg.push()
  vg.translate(0, 70)
  vg.rotate((e and e.crankAngle) or 0)

  if withCrimsonAura then vg.setShadow(10, "rgba(255, 71, 87, 0.55)", 0, 0) end
  vg.setFillColor(metalPlates)
  vg.beginPath()
  vg.moveTo(2, 0)
  vg.lineTo(-10, 15)
  vg.lineTo(-10, 52)
  vg.lineTo(-24, 60)
  vg.lineTo(-26, 54)
  vg.lineTo(-15, 48)
  vg.lineTo(-15, 13)
  vg.lineTo(-2, -2)
  vg.closePath()
  vg.fill()
  if withCrimsonAura then vg.clearShadow() end
  vg.setStrokeColor(tealMain)
  vg.setLineWidth(1.6)
  vg.stroke()

  -- 7 triangular saw teeth
  vg.setFillColor(metalPlates)
  vg.setStrokeColor(tealMain)
  vg.setLineWidth(1.2)
  local toothH = 4.8
  for s = 0, 6 do
    local ty = 16 + s * toothH
    vg.beginPath()
    vg.moveTo(-10, ty)
    vg.lineTo(-2.5, ty + toothH * 0.4)
    vg.lineTo(-10, ty + toothH)
    vg.closePath()
    vg.fill()
    vg.stroke()
  end

  -- 1C. Pommel orb at tip of crank
  if withCrimsonAura then vg.setShadow(12, "rgba(255, 71, 87, 0.65)", 0, 0) end
  useRadGrad(-25.5, 58.5, 1, -24, 60, 5.5, pal.orb)
  vg.fillCircle(-24, 60, 5.5, 18)
  vg.setFillGradient(nil)
  if withCrimsonAura then vg.clearShadow() end
  vg.setStrokeColor(metalDark)
  vg.setLineWidth(1.2)
  vg.strokeCircle(-24, 60, 5.5, 18)

  vg.pop()

  -- Coupler axis pin
  vg.setFillColor(metalDark)
  vg.fillCircle(0, 70, 3.5, 14)
  vg.setStrokeColor(tealMain)
  vg.setLineWidth(1.0)
  vg.strokeCircle(0, 70, 3.5, 14)

  -- 2. Main shaft with X-straps and 3 square collars
  if withCrimsonAura then vg.setShadow(10, "rgba(255, 71, 87, 0.55)", 0, 0) end
  vg.setFillColor(metalDark)
  vg.fillRect(-3.2, -92, 6.4, 162)
  if withCrimsonAura then vg.clearShadow() end
  vg.setStrokeColor(metalRim)
  vg.setLineWidth(0.8)
  vg.strokeRect(-3.2, -92, 6.4, 162)

  vg.setStrokeColor(strapColor)
  vg.setLineWidth(1.8)
  for i = 1, #X_POSITIONS do
    local py = X_POSITIONS[i]
    vg.beginPath()
    vg.moveTo(-4, py - 4); vg.lineTo(4, py + 4)
    vg.moveTo(-4, py + 4); vg.lineTo(4, py - 4)
    vg.stroke()
  end

  for i = 1, #COLLAR_Y do
    local cy = COLLAR_Y[i]
    vg.setFillColor(metalPlates)
    vg.fillRect(-5.5, cy - 4.5, 11, 9)
    vg.setStrokeColor(tealMain)
    vg.setLineWidth(1.4)
    vg.strokeRect(-5.5, cy - 4.5, 11, 9)
    vg.setFillColor(tealGlow)
    vg.fillRect(-1.5, cy - 1.5, 3, 3)
  end

  -- Scales of the Damned suspended from top collar (-72)
  vg.push()
  vg.translate(0, -72)
  vg.setStrokeColor("rgba(241, 196, 15, 0.65)")
  vg.setLineWidth(1.0)
  vg.setLineDash(DASH_2_2)
  vg.beginPath()
  vg.moveTo(0, 4); vg.lineTo(0, 18)
  vg.stroke()
  vg.setLineDash(nil)

  vg.translate(0, 18)
  vg.rotate((e and e.scalesTilt) or 0)

  vg.setStrokeColor("#f39c12")
  vg.setLineWidth(1.4)
  vg.beginPath()
  vg.moveTo(-11, 0); vg.lineTo(11, 0)
  vg.moveTo(-11, 0); vg.lineTo(-11, 5)
  vg.moveTo(11, 0); vg.lineTo(11, 5)
  vg.stroke()
  vg.setFillColor("#ffffff")
  vg.fillRect(-1, -1, 2, 2)

  -- Left pan (Life / Cyan)
  vg.setFillColor("#00cec9")
  vg.beginPath()
  vg.arc(-11, 6, 2.5, 0, PI, false, 10)
  vg.closePath()
  vg.fill()

  -- Right pan (Death / Crimson)
  vg.setFillColor("#ff4757")
  vg.beginPath()
  vg.arc(11, 6, 2.5, 0, PI, false, 10)
  vg.closePath()
  vg.fill()
  vg.pop()

  -- 3. Upper socket block & rotating runic astrolabe
  vg.setFillColor(metalPlates)
  vg.beginPath()
  vg.moveTo(-7.5, -86)
  vg.lineTo(-6.5, -100)
  vg.lineTo(6.5, -100)
  vg.lineTo(7.5, -86)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor(tealMain)
  vg.setLineWidth(1.6)
  vg.stroke()

  vg.push()
  vg.translate(0, -93)
  vg.rotate((e and e.astrolabeAngle) or 0)
  vg.setStrokeColor(tealMain)
  vg.setLineWidth(1.4)
  vg.strokeCircle(0, 0, 10, 20)
  for a = 0, 3 do
    local aa = a * (PI * 0.5)
    local ca, sa = math_cos(aa), math_sin(aa)
    vg.beginPath()
    vg.moveTo(ca * 8, sa * 8)
    vg.lineTo(ca * 13, sa * 13)
    vg.stroke()
  end
  vg.pop()

  vg.setFillColor(tealGlow)
  vg.fillRect(-2, -95, 4, 4)

  -- 50% scale block for monumental blade and rear counter-blade
  vg.push()
  vg.translate(0, -94)
  vg.scale(0.5, 0.5)
  vg.translate(0, 94)

  -- 4. Rear counter-blade
  if withCrimsonAura then vg.setShadow(12, "rgba(255, 71, 87, 0.55)", 0, 0) end
  vg.setFillColor(metalPlates)
  vg.beginPath()
  vg.moveTo(6.5, -100)
  vg.bezierCurveTo(28, -110, 52, -88, 62, -34)
  vg.bezierCurveTo(48, -54, 28, -74, 7.5, -86)
  vg.closePath()
  vg.fill()
  if withCrimsonAura then vg.clearShadow() end
  vg.setStrokeColor(metalDark)
  vg.setLineWidth(3.0)
  vg.stroke()

  drawFacetList(BACK_RUBY_FACETS, pal, 1.6)

  vg.setLineCap("round")
  vg.setStrokeColor(steelSilver)
  vg.setLineWidth(3.6)
  vg.beginPath()
  vg.moveTo(62, -34)
  vg.bezierCurveTo(48, -54, 28, -74, 7.5, -86)
  vg.stroke()
  vg.setStrokeColor(steelEdge)
  vg.setLineWidth(1.8)
  vg.stroke()
  vg.setFillColor(steelEdge)
  vg.fillRect(60, -36, 4, 4)

  -- Enraged / Phase 3 secondary plasma blade
  local isP3 = (e and e.isPhase3) or false
  if isEnraged or isP3 then
    useLinGrad(62, -34, 125, 42, isP3 and G.plasmaP3 or G.plasmaP2)
    vg.beginPath()
    vg.moveTo(62, -34)
    vg.quadraticCurveTo(95, -10, 125, 42)
    vg.quadraticCurveTo(80, 15, 48, -54)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)

    vg.setStrokeColor("#ffffff")
    vg.setLineWidth(isP3 and 3.4 or 2.2)
    vg.beginPath()
    vg.moveTo(62, -34)
    vg.quadraticCurveTo(95, -10, 125, 42)
    vg.stroke()

    vg.setStrokeColor(isP3 and "#ff7675" or "#ff4757")
    vg.setLineWidth(1.6)
    vg.beginPath()
    vg.moveTo(125, 42)
    vg.lineTo(135 + math_sin(fc * 0.4) * 6, 52)
    vg.stroke()
  end

  -- 5A. 4 Ruby stalactites under junction
  drawFacetList(STALACTITES, pal, 1.8)

  -- 5B. Main blade body (domed crest, 3 dorsal spikes, crescent curve, lower barb)
  if withCrimsonAura then vg.setShadow(12, "rgba(255, 71, 87, 0.55)", 0, 0) end
  vg.setFillColor(metalPlates)
  vg.beginPath()
  vg.moveTo(-6.5, -100)
  vg.quadraticCurveTo(-16, -116, -28, -124)
  vg.quadraticCurveTo(-38, -120, -46, -114)
  vg.quadraticCurveTo(-49, -122, -52, -126)
  vg.lineTo(-58, -118)
  vg.lineTo(-64, -112)
  vg.quadraticCurveTo(-68, -120, -73, -122)
  vg.lineTo(-80, -112)
  vg.lineTo(-87, -106)
  vg.quadraticCurveTo(-91, -114, -96, -114)
  vg.lineTo(-103, -104)
  vg.lineTo(-110, -96)
  vg.bezierCurveTo(-140, -86, -170, -58, -186, -14)
  vg.bezierCurveTo(-196, 20, -194, 44, -186, 58)
  vg.bezierCurveTo(-182, 36, -174, 14, -164, -8)
  vg.bezierCurveTo(-148, -38, -118, -62, -60, -74)
  vg.lineTo(-40, -74)
  vg.lineTo(-24, -70)
  vg.lineTo(-16, -60)
  vg.lineTo(-10, -72)
  vg.lineTo(-7.5, -86)
  vg.closePath()
  vg.fill()
  if withCrimsonAura then vg.clearShadow() end
  vg.setStrokeColor(metalDark)
  vg.setLineWidth(3.6)
  vg.stroke()

  -- Beveled crest trim
  vg.setStrokeColor(metalRim)
  vg.setLineWidth(2.4)
  vg.beginPath()
  vg.moveTo(-6.5, -100)
  vg.quadraticCurveTo(-16, -116, -28, -124)
  vg.quadraticCurveTo(-38, -120, -46, -114)
  vg.stroke()

  -- 5C & 5D. 10 Faceted ruby crystals (4 base + 6 channel)
  drawFacetList(BASE_RUBY_FACETS, pal, 1.6)
  drawFacetList(RUBY_FACETS, pal, 1.6)

  -- Specular jewel glints
  vg.setFillColor(pal.glint)
  for i = 1, #GLINTS do
    local g = GLINTS[i]
    vg.fillRect(g[1] - 2, g[2] - 2, 4, 4)
  end

  -- Liquid energy stream along blade channel
  vg.setLineCap("round")
  vg.setStrokeColor(isEnraged and "rgba(255, 118, 117, 0.75)" or "rgba(129, 236, 236, 0.75)")
  vg.setLineWidth(2.4)
  vg.beginPath()
  vg.moveTo(-48, -102)
  vg.bezierCurveTo(-90, -90, -140, -50, -182, 20)
  vg.stroke()
  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(1.0)
  vg.stroke()

  -- 5E. Beveled metallic razor cutting edge
  vg.setLineJoin("round")
  useLinGrad(-60, -74, -186, 58, G.edgeSteel)
  vg.beginPath()
  vg.moveTo(-186, 58)
  vg.bezierCurveTo(-182, 36, -174, 14, -164, -8)
  vg.bezierCurveTo(-148, -38, -118, -62, -60, -74)
  vg.bezierCurveTo(-110, -68, -140, -42, -156, -14)
  vg.bezierCurveTo(-168, 12, -176, 36, -186, 58)
  vg.closePath()
  vg.fill()
  vg.setFillGradient(nil)
  vg.setStrokeColor(metalDark)
  vg.setLineWidth(2.4)
  vg.stroke()

  vg.setStrokeColor(isGlow and "#ffffff" or steelSilver)
  vg.setLineWidth(isGlow and 5.2 or 3.6)
  vg.beginPath()
  vg.moveTo(-186, 58)
  vg.bezierCurveTo(-182, 36, -174, 14, -164, -8)
  vg.bezierCurveTo(-148, -38, -118, -62, -60, -74)
  vg.stroke()
  vg.setStrokeColor(steelEdge)
  vg.setLineWidth(isGlow and 2.6 or 1.8)
  vg.stroke()
  vg.setLineJoin("miter")

  -- 5F. Diamond tip glint at (-186, 58)
  vg.setFillColor(steelEdge)
  vg.beginPath()
  vg.moveTo(-186, 51)
  vg.lineTo(-181, 58)
  vg.lineTo(-186, 65)
  vg.lineTo(-191, 58)
  vg.closePath()
  vg.fill()

  vg.pop() -- end 50% blade scale
  vg.pop()
end

-- Exact nested mirror transform matching render.js:3196-3210
function M.drawOffhandScythe(e, bob, isVuln, isEnraged, collapseProg, frameCount)
  local fc = frameCount or 0
  bob = bob or 0
  collapseProg = collapseProg or 0
  vg.push()
  vg.translate(-36, -6 + bob + collapseProg * 14)
  vg.scale(-1, 1)
  local offAngle = -((e and e.scytheAngle) or -0.45) * 0.75 + math_sin(fc * 0.12) * 0.25
  vg.rotate(offAngle)

  -- Selective crimson halo on the 5 primary silhouette shapes (keeps details crisp & >=120 FPS)
  M.drawOrnateScythe(e, 0, isVuln, true, 0, fc, true)
  vg.pop()
end

-- World-space boomerang scythe (render.js:3302-3393)
function M.drawBoomerangScythe(e, frameCount)
  local S = e and e.boomerangScythe
  if not S or not S.active then return end
  local fc = frameCount or 0
  local r = S.radius or 34

  vg.push()
  vg.translate(S.x or 0, S.y or 0)

  -- 1. Spectral motion-blur ghosts
  for ghost = 2, 1, -1 do
    vg.push()
    vg.rotate((S.angle or 0) - ghost * 0.28)
    vg.mulAlpha(0.16 / ghost)
    vg.translate(-36 * 0.7, 10 * 0.7)
    vg.scale(0.7, 0.7)
    M.drawOrnateScythe(GHOST_BOSS, 0, false, false, 0, fc)
    vg.pop()
  end

  -- 2. Dashed rotational speed ring
  vg.setStrokeColor("rgba(0, 206, 201, 0.45)")
  vg.setLineWidth(2.4)
  vg.setLineDash(DASH_12_8)
  vg.setLineDashOffset(-fc * 4)
  vg.strokeCircle(0, 0, r, 28)
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)

  -- 3. Grinding saw disc
  if S.state == "GRINDING" then
    local grindR = r + math_sin(fc * 0.4) * 4
    useRadGrad(0, 0, 4, 0, 0, grindR, G.grindSaw)
    vg.fillCircle(0, 0, grindR, 28)
    vg.setFillGradient(nil)

    vg.setStrokeColor("#ffffff")
    vg.setLineWidth(2.2)
    local tRot = fc * 0.45
    vg.beginPath()
    for t = 0, 11 do
      local ta = tRot + (t * TAU) / 12
      local ca, sa = math_cos(ta), math_sin(ta)
      vg.moveTo(ca * (grindR * 0.6), sa * (grindR * 0.6))
      vg.lineTo(ca * grindR, sa * grindR)
    end
    vg.stroke()
  end

  -- 4. Returning slipstream
  if S.state == "RETURNING" then
    local toBossAng = math_atan2((e.y or 0) - (S.y or 0), (e.x or 0) - (S.x or 0))
    vg.setStrokeColor("rgba(0, 206, 201, 0.55)")
    vg.setLineWidth(3.2)
    vg.setLineDash(DASH_8_6)
    vg.setLineDashOffset(-fc * 3)
    vg.beginPath()
    vg.moveTo(0, 0)
    vg.lineTo(math_cos(toBossAng) * 60, math_sin(toBossAng) * 60)
    vg.stroke()
    vg.setLineDash(nil)
    vg.setLineDashOffset(0)
  end

  -- 5. Spinning ornate scythe at 0.7x scale
  vg.push()
  vg.rotate(S.angle or 0)
  vg.translate(-36 * 0.7, 10 * 0.7)
  vg.scale(0.7, 0.7)
  SPINNING_BOSS.scytheGlow = (S.state == "GRINDING") and 1.0 or 0.8
  SPINNING_BOSS.crankAngle = math_sin(fc * 0.3) * 0.5
  M.drawOrnateScythe(SPINNING_BOSS, 0, false, false, 0, fc)
  vg.pop()

  vg.pop()
end

-- Unarmed necromantic hand flames (render.js:3215-3297)
function M.drawUnarmedSoulFlames(e, bob, frameCount)
  if not e or not e.isUnarmed then return end
  local fc = frameCount or 0
  bob = bob or 0
  local h0x, h0y = 32, -8 + bob
  local h1x, h1y = -22, 2 + bob

  -- 1. Electric arc connecting both hands
  if math_floor(fc) % 2 == 0 then
    local jx = math_sin(fc * 1.73) * 4
    local jy = math_cos(fc * 2.19) * 4
    vg.setStrokeColor("rgba(129, 236, 236, 0.85)")
    vg.setLineWidth(1.8)
    vg.beginPath()
    vg.moveTo(h1x, h1y)
    vg.lineTo((h0x + h1x) * 0.5 + jx, (h0y + h1y) * 0.5 + jy)
    vg.lineTo(h0x, h0y)
    vg.stroke()
  end

  -- 2. Soul flame spheres on palms
  for i = 0, 1 do
    local hx = (i == 0) and h0x or h1x
    local hy = (i == 0) and h0y or h1y
    local pulse = math_sin(fc * 0.22 + i * 2) * 3
    local flameR = 14 + pulse

    useRadGrad(hx, hy, 1, hx, hy, flameR, G.handFlame)
    vg.fillCircle(hx, hy, flameR, 20)
    vg.setFillGradient(nil)

    vg.setFillColor("rgba(129, 236, 236, 0.65)")
    vg.beginPath()
    vg.moveTo(hx - 5, hy)
    vg.quadraticCurveTo(hx + math_sin(fc * 0.3 + i) * 4, hy - 14 - pulse, hx, hy - 20 - pulse)
    vg.quadraticCurveTo(hx + 5, hy - 10, hx + 5, hy)
    vg.closePath()
    vg.fill()

    vg.setFillColor("#ffffff")
    for p = 0, 1 do
      local pAng = fc * 0.15 + p * PI + i
      vg.fillRect(hx + math_cos(pAng) * 11 - 1.5, hy + math_sin(pAng) * 11 - 1.5, 3, 3)
    end
  end

  -- 3. Soul dart muzzle flash
  if e.unarmedDartTimer ~= nil and e.unarmedDartTimer <= 6 then
    vg.setFillColor("#ffffff")
    vg.fillCircle(h0x + 6, h0y, 12, 16)
    vg.setStrokeColor("#00cec9")
    vg.setLineWidth(3)
    vg.beginPath()
    vg.moveTo(h0x, h0y)
    vg.lineTo(h0x + 28, h0y)
    vg.stroke()
  end
end

return M
