-- Ignis (MAGE) procedural GPU vector renderer + unified Storm Staff model.
local vg = require("src.render.vg")
local mat = require("src.render.heroes.skinMaterials")
local ignisUlt = require("src.render.ignisUlt")

local math_sin = math.sin
local math_cos = math.cos
local math_atan2 = math.atan2
local math_abs = math.abs
local math_sqrt = math.sqrt
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

-- Deep obsidian-plum velvet folds (high contrast against crimson & burnished gold)
local volcanicFoldStops = vg.compileStops({
  { 0.0, "#090710" },
  { 0.28, "#1c1425" },
  { 0.50, "#342038" },
  { 0.72, "#16101e" },
  { 1.0, "#0b0812" }
})
local stormHaloStops = vg.compileStops({
  { 0.0, "#fff3c2a6" },
  { 0.42, "#ff8c2860" },
  { 1.0, "#e54b1600" }
})
local evolvedHaloStops = vg.compileStops({
  { 0.0, "#fff6d6b8" },
  { 0.40, "#ff553370" },
  { 1.0, "#a8181000" }
})
local stormHaloGrad = vg.radialGradientCompiled(0, 0, 0.4, 0, 0, 8, stormHaloStops)
local evolvedHaloGrad = vg.radialGradientCompiled(0, 0, 0.4, 0, 0, 10, evolvedHaloStops)
local volcanicFoldGrad = vg.linearGradientCompiled(0, 0, 10, 10, volcanicFoldStops)

-- Preallocated scratch buffers (zero per-frame allocations)
local animOut = {}
local armSegPts = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local STAFF_CORE_Y = -18.2
local STAFF_CANVAS_W = 24
local STAFF_CANVAS_H = 40
local STAFF_ANCHOR_X = 12
local STAFF_ANCHOR_Y = 24
local DEFAULT_CCOL_KEY = {}
local staffBodyCache = {}
local stormHaloCanvasCache = {}
local EVOLVED_RUNE_YS = { -9.6, -7.0, -4.6 }

function M.onLowMemory()
  for _, row in pairs(staffBodyCache) do
    for k, c in pairs(row) do
      c:release()
      row[k] = nil
    end
  end
  for k, c in pairs(stormHaloCanvasCache) do
    c:release()
    stormHaloCanvasCache[k] = nil
  end
end

local function getStormHaloCanvas(isEvolved)
  local key = isEvolved and 2 or 1
  if stormHaloCanvasCache[key] then return stormHaloCanvasCache[key] end
  local c = love.graphics.newCanvas(48, 48, { msaa = 0, dpiscale = 2 })
  c:setFilter("linear", "linear")
  local lg = love.graphics
  local prevC = lg.getCanvas()
  local prevSh = lg.getShader()
  local prevSx, prevSy, prevSw, prevSh2 = lg.getScissor()
  local prevB, prevA = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setShader()
  lg.setCanvas({ c, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  vg.push()
  vg.setIdentity()
  vg.translate(24, 24)
  local halo = isEvolved and evolvedHaloGrad or stormHaloGrad
  halo.r0 = 1.0
  halo.r1 = 20
  vg.setFillGradient(halo)
  vg.fillCircle(0, 0, 20, 24)
  vg.setFillGradient(nil)
  vg.pop()
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh2) else lg.setScissor() end
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  vg.syncGraphicsState()
  stormHaloCanvasCache[key] = c
  return c
end

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function torsoToWorld(shiftX, shiftY, tilt, lx, ly)
  local dx = lx
  local dy = ly - 6
  local c = math_cos(tilt)
  local s = math_sin(tilt)
  return shiftX + dx * c - dy * s, 6 + shiftY + dx * s + dy * c
end

local function staffLocalToWorld(hx, hy, ang, lx, ly)
  local c = math_cos(ang)
  local s = math_sin(ang)
  return hx + lx * c - ly * s, hy + lx * s + ly * c
end

-- Analytic 2-bone IK solver returning elbow position (ex, ey).
local function solveElbow(sx, sy, hx, hy, l1, l2, bendSign)
  local dx = hx - sx
  local dy = hy - sy
  local dSq = dx * dx + dy * dy
  local maxReach = l1 + l2 - 0.1
  local minReach = math_abs(l1 - l2) + 0.1
  local d = math_sqrt(dSq)
  if d < 1e-4 then
    return sx + l1 * 0.5, sy + l1 * 0.5
  end
  if d > maxReach then d = maxReach end
  if d < minReach then d = minReach end
  local ux = dx / math_sqrt(dSq)
  local uy = dy / math_sqrt(dSq)
  local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
  local hSq = l1 * l1 - a * a
  local h = hSq > 0 and math_sqrt(hSq) or 0
  return sx + ux * a - uy * h * bendSign, sy + uy * a + ux * h * bendSign
end

local function drawDiamondSpark(cx, cy, rx, ry, color, alpha)
  if alpha then
    vg.push()
    vg.mulAlpha(alpha)
  end
  vg.setFillColor(color)
  vg.beginPath()
  vg.moveTo(cx, cy - ry)
  vg.lineTo(cx + rx, cy)
  vg.lineTo(cx, cy + ry)
  vg.lineTo(cx - rx, cy)
  vg.closePath()
  vg.fill()
  if alpha then
    vg.pop()
  end
end

local function drawVolcanicCloth(clipFn, x, y, width, height, wave, detailed)
  if not detailed then
    -- Fast gameplay path (scale=1): skips MSAA stencil clip
    volcanicFoldGrad.x0, volcanicFoldGrad.y0 = x, y
    volcanicFoldGrad.x1, volcanicFoldGrad.y1 = x + width, y + height * 0.15
    vg.setFillGradient(volcanicFoldGrad)
    local insetX = x + width * 0.16
    local spanW = width * 0.68
    for i = 0, 2 do
      local fx = insetX + i * (spanW * 0.40)
      vg.beginPath()
      vg.moveTo(fx, y + 1.2)
      vg.lineTo(fx + wave * 0.5 - 1.0, y + height - 2.6)
      vg.lineTo(fx + wave * 0.5 + 1.3, y + height - 2.6)
      vg.lineTo(fx + 1.2, y + 1.2)
      vg.closePath()
      vg.fill()
    end
    vg.setFillGradient(nil)
    vg.setStrokeColor("#d4a25e")
    vg.setLineWidth(0.45)
    vg.beginPath()
    for i = 0, 3 do
      local sx = insetX + i * (spanW * 0.30)
      vg.moveTo(sx, y + height - 3.6)
      vg.lineTo(sx + 0.85, y + height - 3.2)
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
    for i = 0, 2 do
      local fx = x + width * (0.14 + i * 0.30)
      vg.beginPath()
      vg.moveTo(fx, y)
      vg.bezierCurveTo(fx - 0.8, y + height * 0.42, fx + wave - 2.2, y + height * 0.72, fx + wave - 1.4, y + height)
      vg.lineTo(fx + wave + 2.0, y + height)
      vg.quadraticCurveTo(fx + 2.4, y + height * 0.48, fx + 1.1, y)
      vg.closePath()
      vg.fill()
    end
    vg.setFillGradient(nil)

    -- Subtle scorched hem & fine gold stitch accents
    vg.setFillColor("#0d091488")
    vg.fillRect(x - 2, y + height - 2.6, width + 4, 3.6)
    vg.setStrokeColor("#d4a25ecc")
    vg.setLineWidth(0.36)
    vg.beginPath()
    for i = 0, 5 do
      local sx = x + width * (0.08 + i * 0.16)
      vg.moveTo(sx, y + height - 2.8)
      vg.lineTo(sx + 1.0, y + height - 2.4)
    end
    vg.stroke()
  end)
end

local function drawStormCore(cx, cy, t, castCharge, isEvolved, corona, core)
  vg.push()
  vg.translate(cx, cy)
  local charge = clamp(castCharge or 0, 0, 1)
  local pulse = (1 + charge * 0.24) * (1 + math_sin(t * 0.14) * 0.07 + math_sin(t * 0.31) * 0.03)
  vg.scale(pulse, pulse)

  local rHalo = (isEvolved and 9.5 or 7.6) + charge * 2.8
  local haloSc = rHalo / 20
  vg.drawCanvas(getStormHaloCanvas(isEvolved), 24, 24, haloSc, haloSc)

  -- Outer tilted astrolabe ring(s)
  vg.setStrokeColor(isEvolved and "#ffe28a" or "#f4cb89")
  vg.setLineWidth(isEvolved and 0.65 or 0.55)
  vg.strokeEllipse(0, 0, isEvolved and 6.2 or 5.3, 2.0, -0.42 + math_sin(t * 0.045) * 0.28, 22)
  if isEvolved then
    vg.setStrokeColor("#ff9966")
    vg.setLineWidth(0.5)
    vg.strokeEllipse(0, 0, 5.8, 1.85, 0.55 - math_sin(t * 0.055) * 0.25, 22)
  end

  -- Layered living flame tongues
  for i = 0, 2 do
    local sway = math_sin(t * 0.18 + i * 2.1) * 1.4 + math_sin(t * 0.31 + i) * 0.5
    local fh = (isEvolved and 8.2 or 6.8) + charge * 2.6 + math_sin(t * 0.22 + i) * 1.3
    ignisUlt.drawIgnisFlame((i - 1) * 1.65, 2.2, 1.9, fh, sway, i == 1 and corona or "#b82924")
  end
  ignisUlt.drawIgnisFlame(0, 2.1, 1.75, 5.8 + charge * 1.6, math_sin(t * 0.24) * 0.8, "#ffdf8c")
  ignisUlt.drawIgnisFlame(-0.15, 1.2, 0.95, 3.8 + charge * 0.8, math_sin(t * 0.19) * 0.4, core)

  -- Crisp diamond rising embers (no blocky squares)
  for i = 0, 2 do
    local p = ((t + i * 19) % 48) / 48
    local ex = math_sin(t * 0.09 + i * 2.3) * (2.4 + p * 2.4)
    local ey = -1.5 - p * (9.5 + charge * 3.0)
    drawDiamondSpark(ex, ey, 0.48, 0.95, isEvolved and "#ffe79e" or "#ffd98c", math_sin(p * math_pi) * (0.75 + charge * 0.2))
  end

  -- Ignition sigil crescent ahead of StormCore on active thrust/launch
  if charge > 0.35 then
    local sigA = math_min(1, (charge - 0.35) / 0.45)
    vg.setStrokeColor(1, 232/255, 160/255, sigA * 0.9)
    vg.setLineWidth(1.05)
    vg.beginPath()
    vg.arc(4.2, 0, 4.6 + math_sin(t * 0.28) * 0.5, -math_pi * 0.48, math_pi * 0.48, false, 16)
    vg.stroke()
    vg.setStrokeColor(1, 1, 1, sigA * 0.85)
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.arc(4.2, 0, 3.2, -math_pi * 0.38, math_pi * 0.38, false, 12)
    vg.stroke()
  end

  vg.pop()
end

local function drawStaffChassis(cCol, isEvolved, isDetailed)
  local goldTrim = isEvolved and "#f5b041" or (cCol.staffGold or cCol.trimGold or "#d4a454")
  local goldLight = isEvolved and "#fff1b8" or (cCol.trimGoldLight or "#f5dfa4")
  local goldDark = isEvolved and "#8f4210" or "#6e4d23"
  local shaftDark = isEvolved and "#210c0a" or "#0d0a12"
  local shaftMid = isEvolved and "#5e1d18" or "#261b2e"
  local shaftLight = isEvolved and "#b0422a" or "#4c3552"
  local shaftSpec = isEvolved and "#f0a470" or "#8c6f94"
  local rubyCol = cCol.amuletRuby or "#ff4757"

  -- 1. Tapered Obsidian-Ironwood Shaft (upper -11.5..-2.2, lower +2.8..+10.4)
  vg.setFillGradient(mat.skinGradient(-1.45, -11.5, 2.9, 0, shaftDark, shaftMid, shaftLight))
  vg.fillPolygon({ { -1.45, -11.5 }, { 1.45, -11.5 }, { 1.15, -2.2 }, { -1.15, -2.2 } })
  vg.setFillGradient(mat.skinGradient(-1.25, 2.8, 2.5, 0, shaftDark, shaftMid, shaftLight))
  vg.fillPolygon({ { -1.15, 2.8 }, { 1.15, 2.8 }, { 1.25, 10.4 }, { -1.25, 10.4 } })
  mat.skinLine({ { -0.42, -11.2 }, { -0.32, -2.5 } }, shaftSpec, 0.42)
  mat.skinLine({ { -0.32, 3.1 }, { -0.35, 10.0 } }, shaftSpec, 0.4)
  -- Diagonal arcane gold filigree inlays
  mat.skinLine({ { -1.25, -9.2 }, { 1.22, -7.8 } }, goldTrim, 0.42)
  mat.skinLine({ { -1.18, -5.6 }, { 1.15, -4.4 } }, goldTrim, 0.42)
  mat.skinLine({ { -1.15, 5.2 }, { 1.18, 6.4 } }, goldTrim, 0.42)
  mat.skinLine({ { -1.18, 7.8 }, { 1.20, 9.0 } }, goldTrim, 0.42)

  -- 2. Crimson-Gold Wrapped Grip (y = -2.2..+2.8)
  vg.setFillGradient(mat.skinGradient(-1.35, -2.2, 2.7, 0, "#3d0b14", "#9b111e", "#d9383a"))
  vg.fillRect(-1.3, -2.2, 2.6, 5.0)
  for i = 0, 3 do
    local wy = -1.6 + i * 1.15
    mat.skinLine({ { -1.28, wy - 0.15 }, { 1.28, wy + 0.48 } }, goldTrim, 0.42)
    mat.skinLine({ { -1.22, wy - 0.36 }, { 1.22, wy + 0.22 } }, goldLight, 0.22)
  end

  -- Beveled Gold Collar Rings
  local function drawCollar(cy, ch, hw)
    vg.setFillGradient(mat.skinGradient(-hw, cy, hw * 2, ch, goldDark, goldTrim, goldLight))
    vg.fillRect(-hw, cy, hw * 2, ch)
    vg.setFillColor(goldLight)
    vg.fillRect(-hw + 0.2, cy, hw * 2 - 0.4, 0.28)
    vg.setFillColor(goldDark)
    vg.fillRect(-hw, cy + ch - 0.24, hw * 2, 0.24)
  end
  drawCollar(-2.9, 0.9, 1.75)
  drawCollar(2.6, 0.9, 1.75)
  drawCollar(10.2, 0.9, 1.75)

  -- 3. Sculpted Faceted Bottom Ferrule (y = 10.2..13.2)
  vg.setFillColor(goldLight)
  vg.fillPolygon({ { -1.55, 11.1 }, { 0, 11.1 }, { 0, 13.2 } })
  vg.setFillColor(goldDark)
  vg.fillPolygon({ { 0, 11.1 }, { 1.55, 11.1 }, { 0, 13.2 } })
  mat.skinLine({ { -1.55, 11.1 }, { 0, 13.2 }, { 1.55, 11.1 } }, goldTrim, 0.36)

  -- 4. Solar Chalice & Twin Convex Curved Prongs (y = -11.5..-20.2)
  local chaliceGrad = mat.skinGradient(-4.3, -14.0, 8.6, 2.5, goldDark, goldTrim, goldLight)
  mat.skinPolygon({ { -4.3, -14.0 }, { 4.3, -14.0 }, { 1.6, -11.5 }, { -1.6, -11.5 } }, chaliceGrad, goldDark, 0.42)
  vg.setFillColor(goldLight)
  vg.fillPolygon({ { -4.1, -14.0 }, { 4.1, -14.0 }, { 3.4, -13.3 }, { -3.4, -13.3 } })
  vg.setFillColor("#240d16")
  vg.fillPolygon({ { -1.6, -13.2 }, { 1.6, -13.2 }, { 1.0, -11.9 }, { -1.0, -11.9 } })
  if isDetailed then
    mat.skinGem(0, -12.6, 1.05, "#8a1829", "#ff8c75", goldLight)
  else
    drawDiamondSpark(0, -12.6, 0.72, 0.92, rubyCol, 1.0)
  end

  -- Center gold/ruby focal tooth
  mat.skinPolygon({ { -1.2, -14.0 }, { 1.2, -14.0 }, { 0, -16.1 } }, chaliceGrad, goldLight, 0.32)

  -- Twin outer curved solar prongs (decomposed into 2 strictly convex quads per side)
  for _, side in ipairs({ -1, 1 }) do
    mat.skinPolygon({
      { side * 3.1, -13.6 }, { side * 4.4, -13.6 },
      { side * 6.0, -16.8 }, { side * 4.6, -16.8 }
    }, chaliceGrad, goldDark, 0.38)
    mat.skinPolygon({
      { side * 4.6, -16.8 }, { side * 6.0, -16.8 },
      { side * 4.4, -20.2 }, { side * 3.6, -19.6 }
    }, chaliceGrad, goldLight, 0.35)
    mat.skinLine({ { side * 3.8, -14.2 }, { side * 5.0, -16.8 }, { side * 4.0, -19.4 } }, goldLight, 0.38)

    if isEvolved then
      -- Flanking solar wing-flanges on evolved staff (convex blades)
      mat.skinPolygon({
        { side * 5.3, -15.3 }, { side * 7.7, -16.5 },
        { side * 6.9, -18.6 }, { side * 5.2, -17.1 }
      }, mat.skinGradient(side < 0 and -7.7 or 5.2, -18.6, 2.5, 3.3, "#9e3410", "#f39c12", "#fff1b8"), goldLight, 0.35)
    end
  end
end

local function getStaffChassisCanvas(cCol, isEvolved, isDetailed)
  local ck = cCol or DEFAULT_CCOL_KEY
  local row = staffBodyCache[ck]
  if not row then
    row = {}
    staffBodyCache[ck] = row
  end
  local idx = (isEvolved and 2 or 0) + (isDetailed and 1 or 0) + 1
  if row[idx] then return row[idx] end

  local dpi = isDetailed and 6 or 4
  local c = love.graphics.newCanvas(STAFF_CANVAS_W, STAFF_CANVAS_H, { msaa = 0, dpiscale = dpi })
  c:setFilter("linear", "linear")
  local lg = love.graphics
  local prevC = lg.getCanvas()
  local prevSh = lg.getShader()
  local prevSx, prevSy, prevSw, prevSh2 = lg.getScissor()
  local prevB, prevA = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setShader()
  lg.setCanvas({ c, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  vg.push()
  vg.setIdentity()
  vg.translate(STAFF_ANCHOR_X, STAFF_ANCHOR_Y)
  drawStaffChassis(cCol or {}, isEvolved, isDetailed)
  vg.pop()
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh2) else lg.setScissor() end
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  vg.syncGraphicsState()
  row[idx] = c
  return c
end

-- Unified Storm Staff renderer (origin (0,0) = hand grip center; tip core at y = -18.2; ferrule tip at y = +13.2).
function M.drawStaff(cCol, isEvolved, tFrame, castCharge, isDetailed)
  cCol = cCol or {}
  tFrame = tFrame or 0
  castCharge = clamp(castCharge or 0, 0, 1)

  local coronaCol = isEvolved and "#ff5733" or (cCol.staffCorona or "#f39c12")
  local orbCore = cCol.orbCore or "#ffffff"

  -- 1-4. Pre-baked rigid chassis (shaft, inlays, grip, collars, ferrule, chalice, prongs, wing-flanges)
  vg.drawCanvas(getStaffChassisCanvas(cCol, isEvolved, isDetailed), STAFF_ANCHOR_X, STAFF_ANCHOR_Y, 1, 1)

  -- Evolved glowing ember-gold rune nodes down upper shaft (live pulsing, zero table alloc)
  if isEvolved then
    local rAlpha = 0.72 + castCharge * 0.28
    for i = 1, 3 do
      local ry = EVOLVED_RUNE_YS[i]
      drawDiamondSpark(0, ry, 0.72, 1.0, "#ffcf70", rAlpha)
      drawDiamondSpark(0, ry, 0.32, 0.50, "#ffffff", 0.9)
    end
  end

  -- 5. Living StormCore Flame centered at (0, -18.2)
  drawStormCore(0, STAFF_CORE_Y, tFrame, castCharge, isEvolved, coronaCol, orbCore)
end

local function drawPyrosphere(orbX, orbY, tailLen, angle, sparkSeed, tFrame, orbGlow, flameMid, orbCore, radiusOuter, radiusMid, radiusFreq)
  vg.push()
  local tailTipX = orbX + math_cos(angle) * tailLen
  local tailTipY = orbY + math_sin(angle) * tailLen

  -- Crimson outer flame tail
  vg.setFillColor("rgba(231, 76, 60, 0.58)")
  vg.beginPath()
  vg.moveTo(orbX - 1.9, orbY)
  vg.quadraticCurveTo(orbX + math_cos(angle) * (tailLen * 0.52), orbY + math_sin(angle) * (tailLen * 0.52), tailTipX, tailTipY)
  vg.quadraticCurveTo(orbX, orbY + 1.9, orbX + 1.9, orbY)
  vg.closePath()
  vg.fill()

  -- Gold inner flame tail
  vg.setFillColor("rgba(241, 196, 15, 0.80)")
  vg.beginPath()
  vg.moveTo(orbX - 1.0, orbY)
  vg.quadraticCurveTo(orbX + math_cos(angle) * (tailLen * 0.42), orbY + math_sin(angle) * (tailLen * 0.42), tailTipX * 0.72 + orbX * 0.28, tailTipY * 0.72 + orbY * 0.28)
  vg.quadraticCurveTo(orbX, orbY + 1.0, orbX + 1.0, orbY)
  vg.closePath()
  vg.fill()

  -- Rising diamond spark
  local sparkProg = (((tFrame + sparkSeed) * 0.4) % 7) / 7
  local sparkX = tailTipX + math_cos(angle) * (sparkProg * 3.2) + math_sin(tFrame * 0.3 + sparkSeed) * 1.0
  local sparkY = tailTipY + math_sin(angle) * (sparkProg * 3.2) - sparkProg * 2.5
  drawDiamondSpark(sparkX, sparkY, 0.55, 0.85, "#fff4c4", 1 - sparkProg * 0.6)

  -- Thin tilted rune ring around pyrosphere
  vg.setStrokeColor("rgba(247, 214, 128, 0.62)")
  vg.setLineWidth(0.55)
  vg.strokeEllipse(orbX, orbY, radiusOuter + 1.1, (radiusOuter + 1.1) * 0.36, -0.45 + math_sin(tFrame * 0.06 + sparkSeed) * 0.25, 18)

  -- Sleek plasma core
  vg.setFillColor(orbGlow)
  vg.fillCircle(orbX, orbY, radiusOuter + math_sin(tFrame * radiusFreq) * 0.55, 14)
  vg.setFillColor(flameMid)
  vg.fillCircle(orbX, orbY, radiusMid, 12)
  vg.setFillColor(orbCore)
  vg.fillCircle(orbX - 0.3, orbY - 0.3, 1.05, 10)
  vg.pop()
end

local function drawArmSegment(x0, y0, x1, y1, w0, w1, fillCol, hiCol, trimCol)
  local dx = x1 - x0
  local dy = y1 - y0
  local len = math_sqrt(dx * dx + dy * dy)
  if len < 0.25 then return end
  local nx = -dy / len
  local ny = dx / len

  armSegPts[1][1], armSegPts[1][2] = x0 + nx * w0, y0 + ny * w0
  armSegPts[2][1], armSegPts[2][2] = x1 + nx * w1, y1 + ny * w1
  armSegPts[3][1], armSegPts[3][2] = x1 - nx * w1, y1 - ny * w1
  armSegPts[4][1], armSegPts[4][2] = x0 - nx * w0, y0 - ny * w0
  vg.setFillColor(fillCol)
  vg.fillPolygon(armSegPts)

  if hiCol then
    armSegPts[1][1], armSegPts[1][2] = x0 - nx * w0, y0 - ny * w0
    armSegPts[2][1], armSegPts[2][2] = x1 - nx * w1, y1 - ny * w1
    armSegPts[3][1], armSegPts[3][2] = x1 - nx * (w1 * 0.15), y1 - ny * (w1 * 0.15)
    armSegPts[4][1], armSegPts[4][2] = x0 - nx * (w0 * 0.15), y0 - ny * (w0 * 0.15)
    vg.setFillColor(hiCol)
    vg.fillPolygon(armSegPts)
  end

  if trimCol then
    vg.setStrokeColor(trimCol)
    vg.setLineWidth(0.55)
    vg.beginPath()
    vg.moveTo(x0 + nx * w0, y0 + ny * w0)
    vg.lineTo(x1 + nx * w1, y1 + ny * w1)
    vg.stroke()
  end
end

local function drawPauldron(side, bob, robeIn, robeDark, robeBase, robeHigh, goldTrim, goldLight, rubyCol)
  -- Inner winged crimson layer
  vg.setFillColor(robeIn)
  vg.fillPolygon({
    { side * 5.2, -4.6 + bob }, { side * 11.4, -7.2 + bob },
    { side * 12.0, -3.8 + bob }, { side * 5.8, -2.0 + bob }
  })
  -- Outer obsidian fanned shell
  vg.setFillGradient(mat.skinGradient(side < 0 and -12.4 or 4.8, -7.8 + bob, 7.6, 5.2, robeDark, robeBase, robeHigh))
  vg.fillPolygon({
    { side * 4.8, -4.8 + bob }, { side * 10.8, -7.8 + bob },
    { side * 12.4, -4.5 + bob }, { side * 6.0, -2.6 + bob }
  })
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(0.9)
  vg.polyline({ { side * 4.8, -4.8 + bob }, { side * 10.8, -7.8 + bob }, { side * 12.4, -4.5 + bob }, { side * 6.0, -2.6 + bob } })
  mat.skinLine({ { side * 6.2, -5.0 + bob }, { side * 10.5, -6.9 + bob } }, goldLight, 0.42)
  drawDiamondSpark(side * 8.4, -4.8 + bob, 0.72, 0.95, rubyCol, 1.0)
end

local function drawIgnisUpperArm(sx, sy, ex, ey, robeDark, robeBase, robeHigh)
  drawArmSegment(sx, sy, ex, ey, 1.85, 1.65, robeBase, robeHigh, robeDark)
end

local function drawIgnisForearm(ex, ey, hx, hy, robeDark, robeBase, robeHigh, robeIn, goldTrim, goldLight)
  -- Continuous dark cloth fold bridging the elbow joint (no floating gold dot)
  vg.setFillColor(robeBase)
  vg.fillCircle(ex, ey, 1.65, 10)
  local dx = hx - ex
  local dy = hy - ey
  local len = math_sqrt(dx * dx + dy * dy)
  if len > 1.2 then
    local ux, uy = dx / len, dy / len
    local wx, wy = hx - ux * 0.85, hy - uy * 0.85
    drawArmSegment(ex, ey, wx, wy, 1.65, 1.95, robeBase, robeHigh, robeIn)
    -- Beveled gold cuff right behind the gripping fingers
    local cx0, cy0 = hx - ux * 1.85, hy - uy * 1.85
    drawArmSegment(cx0, cy0, hx - ux * 0.75, hy - uy * 0.75, 2.15, 2.1, goldTrim, goldLight, robeDark)
  else
    drawArmSegment(ex, ey, hx, hy, 1.65, 1.95, robeBase, robeHigh, robeIn)
  end
end

local function evalIgnisCast(opts, state, isCasting, isDashing, isMoving, walkCycle, tFrame, out)
  out = out or animOut
  local beamTimer = opts.ignisBeamTimer or (state and state.ignisBeamTimer) or 0
  local beamMax = opts.ignisBeamMax or (state and state.ignisBeamMax) or ignisUlt.CFG.totalDuration
  local beamAngle = opts.ignisBeamAngle or (state and state.ignisBeamAngle) or 0
  local isBeaming = beamTimer > 0
  local castP = -1
  if not isBeaming then
    if opts.castProgress ~= nil then
      castP = clamp(opts.castProgress, 0, 1)
    elseif isCasting then
      local norm = clamp((opts.staffCastTimer or 10) / 11, 0, 1)
      castP = 0.36 + (1 - norm) * 0.64
    end
  end

  local handX = 9.4
  local handY = 2.0
  local staffAngle = 0.06
  local bodyTilt = 0
  local bodyShiftX = 0
  local castCharge = 0
  local orbPull = 0
  local muzzleFlash = 0
  local dashSkew = 0

  if isBeaming then
    local age = beamMax - beamTimer
    local facing = opts.facing or (state and state.facing) or 1
    local aimLocal = (facing >= 0) and beamAngle or (math_pi - beamAngle)
    while aimLocal < -math_pi do aimLocal = aimLocal + TAU end
    while aimLocal > math_pi do aimLocal = aimLocal - TAU end
    aimLocal = clamp(aimLocal, -1.05, 1.05)

    if age < ignisUlt.CFG.ignitionFrames then
      local p = age / ignisUlt.CFG.ignitionFrames
      local e = 1 - (1 - p) ^ 2
      handX = 9.4 + (9.0 - 9.4) * e
      handY = 2.0 + (-2.6 - 2.0) * e
      staffAngle = 0.06 + (-0.20 - 0.06) * e
      bodyTilt = -0.07 * e
      bodyShiftX = -0.8 * e
      castCharge = 0.5 + 0.35 * e
      orbPull = 0.85 * e
    else
      handX = 11.4
      handY = -3.0 + math_sin(aimLocal) * 2.0
      staffAngle = 0.38 + aimLocal * 0.35
      bodyTilt = -0.07 + math_sin(tFrame * 0.65) * 0.015
      bodyShiftX = -0.8
      castCharge = 1.0
      orbPull = 0.90
      muzzleFlash = 0.85
    end
  elseif isDashing and castP < 0 then
    dashSkew = -0.14
    bodyTilt = 0.12
    bodyShiftX = 1.0
    handX = 9.0
    handY = 1.6
    staffAngle = -0.45
    castCharge = 0.45
  elseif castP >= 0 then
    if castP < 0.35 then
      local tC = castP / 0.35
      local eC = 1 - (1 - tC) ^ 2
      handX = 9.4 + (9.0 - 9.4) * eC
      handY = 2.0 + (-2.2 - 2.0) * eC
      staffAngle = 0.06 + (-0.18 - 0.06) * eC
      bodyTilt = -0.06 * eC
      bodyShiftX = -0.9 * eC
      castCharge = eC * 0.85
      orbPull = eC * 0.65
    elseif castP < 0.65 then
      local tT = (castP - 0.35) / 0.30
      local eT = 1 - (1 - tT) ^ 2.4
      handX = 9.0 + (13.8 - 9.0) * eT
      handY = -2.2 + (-2.6 - (-2.2)) * eT
      staffAngle = -0.18 + (0.32 - (-0.18)) * eT
      bodyTilt = -0.06 + (0.08 - (-0.06)) * eT
      bodyShiftX = -0.9 + (1.2 - (-0.9)) * eT
      castCharge = 1.0
      orbPull = 0.65 * (1 - eT * 0.6)
      muzzleFlash = math_sin(tT * math_pi)
    else
      local tR = (castP - 0.65) / 0.35
      local eR = 0.5 - 0.5 * math_cos(tR * math_pi)
      handX = 13.8 + (9.4 - 13.8) * eR
      handY = -2.6 + (2.0 - (-2.6)) * eR + 0.45 * math_sin(tR * math_pi)
      staffAngle = 0.32 + (0.06 - 0.32) * eR
      bodyTilt = 0.08 * (1 - eR)
      bodyShiftX = 1.2 * (1 - eR)
      castCharge = 1.0 - eR
      orbPull = 0.26 * (1 - eR)
    end
  else
    handX = 9.4 + (isMoving and math_sin(walkCycle) * 1.0 or 0)
    handY = 2.0 + (isMoving and math_abs(math_cos(walkCycle)) * 0.55 or math_sin(tFrame * 0.06) * 0.35)
    staffAngle = 0.06 + (isMoving and math_sin(walkCycle) * 0.06 or math_sin(tFrame * 0.05) * 0.025)
  end

  out.castP = castP
  out.handX = handX
  out.handY = handY
  out.staffAngle = staffAngle
  out.bodyTilt = bodyTilt
  out.bodyShiftX = bodyShiftX
  out.castCharge = castCharge
  out.orbPull = orbPull
  out.muzzleFlash = muzzleFlash
  out.dashSkew = dashSkew
  return out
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
  local robeBase = "#14101c"
  local robeDark = "#090710"
  local robeHigh = "#2a1e34"
  local robeIn = cCol.robeInner or "#9b111e"
  local corsetCol = "#210c17"
  local goldTrim = "#d6a452"
  local goldLight = "#fae0a4"
  local goldDark = "#704d21"
  local sashCol = "#9e2328"
  local rubyCol = cCol.amuletRuby or "#ff4757"
  local rubyGlow = "rgba(255, 71, 87, 0.42)"
  local skinCol = cCol.skin or "#fbe4d8"
  local skinShadow = "#dfaf97"
  local hairDark = "#68130d"
  local hairMid = "#b52f24"
  local hairLight = "#e66f24"
  local hairHighlight = "#f5b041"
  local flameRoot = "#8c1616"
  local flameMid = "#e65c1e"
  local flameBright = "#f5bc38"
  local orbCore = cCol.orbCore or "#ffffff"
  local orbGlow = "rgba(243, 156, 18, 0.52)"
  local isEvolved = not not state.evolvedStaff
  local isDetailed = scale >= 1.5
  local obsidianSilk = mat.skinGradient(-12, bob, 22, 12, robeDark, robeBase, robeHigh)

  local beamTimer = opts.ignisBeamTimer or state.ignisBeamTimer or 0
  local beamMax = opts.ignisBeamMax or state.ignisBeamMax or ignisUlt.CFG.totalDuration
  local isBeaming = beamTimer > 0
  local beamAge = beamMax - beamTimer

  local anim = evalIgnisCast(opts, state, isCasting, isDashing, isMoving, walkCycle, tFrame, animOut)
  local bodyTilt = anim.bodyTilt
  local bodyShiftX = anim.bodyShiftX
  local useUpperTransform = (bodyTilt ~= 0 or bodyShiftX ~= 0)

  if isBeaming then
    capeWave = capeWave + 6.5
  elseif isDashing then
    capeWave = capeWave + 5.5
  elseif anim.muzzleFlash > 0.05 then
    capeWave = capeWave + anim.muzzleFlash * 2.8
  end

  local tipX, tipY = staffLocalToWorld(anim.handX, anim.handY + bob, anim.staffAngle, 0, STAFF_CORE_Y)

  -- Phoenix Flame Wings unfurling behind Ignis during Julgamento Solar
  if isBeaming then
    ignisUlt.drawPhoenixWings(beamAge, beamMax, bob, tFrame)
  end

  -- Heat compression shell during Passo Igneo dash
  if isDashing then
    local vx = (state.ignisDashVx or 15.5) * (state.facing or 1)
    local vy = state.ignisDashVy or 0
    vg.push()
    vg.translate(0, bob)
    vg.rotate(math_atan2(vy, vx))
    vg.setFillColor("#ff6b2f2e")
    vg.beginPath()
    vg.moveTo(10, -8)
    vg.quadraticCurveTo(-8, -11, -28, 0)
    vg.quadraticCurveTo(-8, 10, 10, 8)
    vg.quadraticCurveTo(17, 0, 10, -8)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor("#ffd399aa")
    vg.setLineWidth(0.8)
    vg.beginPath()
    vg.ellipse(6, 0, 7, 13, 0, -1.2, 1.2)
    vg.stroke()
    vg.pop()
  end

  if anim.dashSkew ~= 0 then
    vg.push()
    vg.transform(1, 0, anim.dashSkew, 1, 0, 0)
  end

  -- 0. Posterior solar plasma orb (pulls toward StormCore during channel)
  local orb1RestX = -12.5 + math_cos(tFrame * 0.07) * 1.8
  local orb1RestY = -12.0 + bob + math_sin(tFrame * 0.08) * 2.4
  local orb1X = orb1RestX + (tipX - 5.0 - orb1RestX) * anim.orbPull
  local orb1Y = orb1RestY + (tipY - 2.0 - orb1RestY) * anim.orbPull
  local o1TailLen = isDashing and 11 or (isMoving and 7.5 or 4.5)
  local o1Angle = isDashing and math_pi or (isMoving and (math_pi * 0.85) or (-math_pi * 0.5 + math_sin(tFrame * 0.15) * 0.30))
  drawPyrosphere(orb1X, orb1Y, o1TailLen, o1Angle, 0, tFrame, orbGlow, flameMid, orbCore, 3.5, 2.0, 0.2)

  -- 1. Imperial Obsidian & Crimson Phoenix Mantle
  if useUpperTransform then
    vg.push()
    vg.translate(bodyShiftX, 6)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  local cw = math_abs(capeWave)
  -- Inner crimson lining (2 clean convex quads to avoid concave ear-clip gaps)
  vg.setFillColor(robeIn)
  vg.fillPolygon({ { -4.0, -2.5 + bob }, { 2.0, -2.5 + bob }, { -2.2, 15.2 + bob }, { -10.0 - cw * 0.72, 13.0 + bob } })
  vg.fillPolygon({ { -4.0, -2.5 + bob }, { -10.0 - cw * 0.72, 13.0 + bob }, { -12.2 - cw * 1.0, 17.6 + bob }, { -15.5 - cw * 1.15, 15.2 + bob } })

  -- Outer obsidian mantle (2 clean convex quads + stencil cloth sheen)
  vg.setFillGradient(obsidianSilk)
  vg.fillPolygon({ { -3.8, -3.4 + bob }, { 2.6, -3.4 + bob }, { -1.2, 14.2 + bob }, { -8.6 - cw * 0.65, 11.6 + bob } })
  vg.setFillGradient(obsidianSilk)
  vg.fillPolygon({ { -3.8, -3.4 + bob }, { -8.6 - cw * 0.65, 11.6 + bob }, { -10.6 - cw * 0.9, 16.0 + bob }, { -13.8 - cw * 1.0, 13.8 + bob } })

  local function buildOuterCapePath()
    vg.beginPath()
    vg.moveTo(-3.8, -3.4 + bob)
    vg.lineTo(-13.8 - cw * 1.0, 13.8 + bob)
    vg.lineTo(-8.6 - cw * 0.65, 11.6 + bob)
    vg.lineTo(-10.6 - cw * 0.9, 16.0 + bob)
    vg.lineTo(-1.2, 14.2 + bob)
    vg.lineTo(2.6, -3.4 + bob)
    vg.closePath()
  end
  drawVolcanicCloth(buildOuterCapePath, -14.5 - cw, -3.4 + bob, 17.5 + cw, 19.6, -cw * 0.6, isDetailed)

  -- Clean gold mantle trim
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(1.05)
  buildOuterCapePath()
  vg.stroke()
  vg.setStrokeColor(goldLight)
  vg.setLineWidth(0.45)
  vg.beginPath()
  vg.moveTo(-13.2 - cw * 1.0, 13.4 + bob)
  vg.lineTo(-8.6 - cw * 0.65, 11.2 + bob)
  vg.lineTo(-10.2 - cw * 0.9, 15.5 + bob)
  vg.stroke()
  drawDiamondSpark(-10.6 - cw * 0.9, 16.6 + bob, 0.72, 1.15, rubyCol, 0.92)
  if useUpperTransform then
    vg.pop()
  end

  -- 2. Rear Left Hand (gesturing with live flame wisp when idle/walking)
  if not isDashing then
    local lhx = -6.8 + math_sin(tFrame * 0.06) * 0.45 + bodyShiftX * 0.35
    local lhy = 4.6 + bob + math_cos(tFrame * 0.07) * 0.35
    vg.setFillColor(robeBase)
    vg.fillRect(lhx + 0.5, lhy - 4.2, 2.8, 4.4)
    vg.setFillColor(goldTrim)
    vg.fillRect(lhx + 0.3, lhy - 0.8, 3.0, 1.0)
    vg.setFillColor(skinCol)
    vg.fillCircle(lhx + 1.4, lhy + 1.0, 1.15, 8)
    local swayL = math_sin(tFrame * 0.22) * 0.7
    ignisUlt.drawIgnisFlame(lhx + 1.0, lhy + 0.2, 1.35, 3.1 + math_sin(tFrame * 0.25) * 0.6, swayL, flameMid)
    ignisUlt.drawIgnisFlame(lhx + 1.0, lhy + 0.1, 0.72, 1.9, swayL * 0.5, flameBright)
  end

  -- 3. Sculpted Legs & Arcane Pointed Battle Boots
  local legLeftX = -5.4 - legSwing * 0.35
  local legRightX = 1.4 + legSwing * 0.35
  for _, lx in ipairs({ legLeftX, legRightX }) do
    -- Tapered thigh/shin
    vg.setFillColor(robeDark)
    vg.fillPolygon({ { lx + 0.2, 6.2 + bob }, { lx + 4.1, 6.2 + bob }, { lx + 3.6, 11.4 + bob }, { lx + 0.5, 11.4 + bob } })
    -- Pointed obsidian boot
    vg.setFillGradient(mat.skinGradient(lx - 0.6, 11 + bob, 6.2, 4.5, "#0b0810", "#1c1524", "#362742"))
    vg.fillPolygon({
      { lx + 0.1, 10.6 + bob }, { lx + 3.9, 10.6 + bob },
      { lx + 4.8, 14.3 + bob }, { lx + 5.1, 15.5 + bob }, { lx - 0.6, 15.5 + bob }
    })
    -- Crimson turn-down collar & beveled gold shin band
    vg.setFillColor(robeIn)
    vg.fillRect(lx - 0.2, 10.1 + bob, 4.4, 1.0)
    vg.setFillColor(goldTrim)
    vg.fillRect(lx - 0.2, 11.0 + bob, 4.4, 1.1)
    vg.setFillColor(goldLight)
    vg.fillRect(lx + 0.2, 11.1 + bob, 1.9, 0.45)
    -- Sharp golden toe cap
    vg.setFillColor(goldTrim)
    vg.fillPolygon({ { lx + 3.3, 14.1 + bob }, { lx + 4.8, 14.3 + bob }, { lx + 5.1, 15.5 + bob }, { lx + 3.0, 15.5 + bob } })
    vg.setFillColor(goldLight)
    vg.fillRect(lx + 3.6, 14.4 + bob, 0.9, 0.5)
  end

  -- Upper body transform wrapper for casting / dash lean
  if useUpperTransform then
    vg.push()
    vg.translate(bodyShiftX, 6)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end

  -- 4. Draped Obsidian Tunic, Crimson-Gold Corset, Split Skirt & Solar Obi
  local function buildTunicPath()
    vg.beginPath()
    vg.moveTo(-7.2, -5.0 + bob)
    vg.lineTo(7.2, -5.0 + bob)
    vg.lineTo(5.2, 7.6 + bob)
    vg.lineTo(-5.2, 7.6 + bob)
    vg.closePath()
  end
  vg.setFillGradient(obsidianSilk)
  buildTunicPath()
  vg.fill()
  drawVolcanicCloth(buildTunicPath, -7.2, -5.0 + bob, 14.4, 12.6, capeWave * 0.12, isDetailed)

  -- Fitted crimson-obsidian corset with crisp gold boning
  vg.setFillGradient(mat.skinGradient(-5.2, -4.4 + bob, 10.4, 9.2, "#14080f", corsetCol, "#5e1524"))
  vg.fillPolygon({ { -5.3, -4.4 + bob }, { 5.3, -4.4 + bob }, { 4.1, 5.0 + bob }, { -4.1, 5.0 + bob } })
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(0.85)
  vg.polyline({ { -5.3, -4.4 + bob }, { -4.1, 5.0 + bob }, { 4.1, 5.0 + bob }, { 5.3, -4.4 + bob } })
  for _, side in ipairs({ -1, 1 }) do
    mat.skinLine({ { side * 3.8, -4.0 + bob }, { side * 2.7, 4.6 + bob } }, goldTrim, 0.55)
    mat.skinLine({ { side * 3.5, -4.0 + bob }, { side * 2.4, 4.6 + bob } }, goldLight, 0.25)
  end
  mat.skinLine({ { 0, -4.2 + bob }, { 0, 4.6 + bob } }, goldDark, 0.6)

  -- Magma Heart Chest Amulet (4-point gold starburst + faceted ruby)
  local amuletPulse = math_sin(tFrame * 0.15) * 0.25 + 0.75
  vg.setFillColor(rubyGlow)
  vg.fillCircle(0, -1.0 + bob, 3.6 * amuletPulse, 14)
  drawDiamondSpark(0, -1.0 + bob, 2.5, 2.8, goldTrim, 1.0)
  drawDiamondSpark(0, -1.0 + bob, 3.0, 0.85, goldLight, 0.9)
  if isDetailed then
    mat.skinGem(0, -1.0 + bob, 1.55, "#8a1829", "#ff8e6b", goldLight)
  else
    drawDiamondSpark(0, -1.0 + bob, 1.15, 1.35, rubyCol, 1.0)
    vg.setFillColor("#ffffff")
    vg.fillRect(-0.35, -1.45 + bob, 0.6, 0.6)
  end

  -- Clean Split Skirt Panels (crimson lining + obsidian outer + gold chevron border)
  for _, side in ipairs({ -1, 1 }) do
    local sway = capeWave * 0.16
    local function buildPanelPath()
      vg.beginPath()
      vg.moveTo(side * 2.1, 5.2 + bob)
      vg.lineTo(side * 5.6, 5.2 + bob)
      vg.lineTo(side * 6.9 + sway, 12.2 + bob)
      vg.lineTo(side * 4.4 + sway, 14.3 + bob)
      vg.lineTo(side * 2.5, 10.2 + bob)
      vg.closePath()
    end
    vg.setFillColor(robeIn)
    vg.fillPolygon({
      { side * 2.1, 5.6 + bob }, { side * 5.4, 5.6 + bob },
      { side * 6.6 + sway, 12.6 + bob }, { side * 4.2 + sway, 14.6 + bob }, { side * 2.4, 10.6 + bob }
    })
    vg.setFillGradient(obsidianSilk)
    buildPanelPath()
    vg.fill()
    drawVolcanicCloth(buildPanelPath, side < 0 and (-7.4 + sway) or 2.0, 5.2 + bob, 5.6, 9.2, sway, isDetailed)
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(0.58)
    buildPanelPath()
    vg.stroke()
    mat.skinLine({
      { side * 6.4 + sway, 11.4 + bob },
      { side * 4.4 + sway, 13.0 + bob },
      { side * 2.9, 10.1 + bob }
    }, goldLight, 0.42)
  end

  -- Crimson Waist Obi & Sleeker Ceremonial Ribbon (boots remain clearly visible)
  vg.setFillGradient(mat.skinGradient(-5.8, 4.4 + bob, 11.6, 2.8, "#540f17", sashCol, "#c93836"))
  vg.fillRect(-5.8, 4.4 + bob, 11.6, 2.8)
  vg.setFillColor(goldTrim)
  vg.fillRect(-5.8, 4.4 + bob, 11.6, 0.45)
  vg.fillRect(-5.8, 6.8 + bob, 11.6, 0.45)

  -- Sleek tapered ceremonial front ribbon
  local ribSway = capeWave * 0.14
  vg.setFillColor(sashCol)
  vg.fillPolygon({ { -1.25, 6.4 + bob }, { 1.25, 6.4 + bob }, { 0.95 + ribSway, 12.2 + bob }, { -0.95 + ribSway, 12.2 + bob } })
  vg.setFillColor(sashCol)
  vg.fillPolygon({ { -0.95 + ribSway, 12.2 + bob }, { 0.95 + ribSway, 12.2 + bob }, { ribSway, 14.0 + bob } })
  mat.skinLine({ { ribSway * 0.4, 7.6 + bob }, { ribSway * 0.9, 12.6 + bob } }, goldLight, 0.52)

  -- Faceted gold & ruby belt clasp
  vg.setFillColor(goldTrim)
  vg.fillRect(-2.1, 4.0 + bob, 4.2, 3.4)
  vg.setFillColor(goldLight)
  vg.fillRect(-1.5, 4.2 + bob, 3.0, 0.8)
  drawDiamondSpark(0, 5.7 + bob, 1.05, 1.2, rubyCol, 1.0)

  -- 5. Unified Sculpted Multi-Tier Living Flame Mane (replaces old duplicate flat masses)
  local flameSway = (isMoving and math_sin(walkCycle) * 3.2 or math_sin(tFrame * 0.12) * 1.9) + (isDashing and 6.5 or 0)
  local fs = math_abs(flameSway)
  -- Tier 1: Deep ruby flame locks
  vg.setFillColor(flameRoot)
  vg.beginPath()
  vg.moveTo(-3.6, -12.6 + bob)
  vg.quadraticCurveTo(-9.8 - flameSway * 0.5, -8.8 + bob, -14.2 - fs * 0.9, -2.6 + bob + flameSway * 0.4)
  vg.quadraticCurveTo(-12.2 - fs * 0.6, 5.0 + bob, -15.6 - fs * 1.05, 11.4 + bob + flameSway * 0.8)
  vg.quadraticCurveTo(-8.2 - fs * 0.35, 5.8 + bob, -2.4, -2.6 + bob)
  vg.closePath()
  vg.fill()

  -- Tier 2: Molten orange lock waves (staggered phase)
  local wave2 = math_sin(tFrame * 0.16 + 1.2) * 1.6 + (isDashing and 4.0 or 0)
  vg.setFillColor(flameMid)
  vg.beginPath()
  vg.moveTo(-3.0, -11.8 + bob)
  vg.quadraticCurveTo(-8.2 - wave2 * 0.45, -7.8 + bob, -11.8 - fs * 0.72, -1.2 + bob + wave2 * 0.45)
  vg.quadraticCurveTo(-10.4 - fs * 0.45, 5.2 + bob, -12.8 - fs * 0.85, 9.2 + bob + wave2 * 0.6)
  vg.quadraticCurveTo(-6.6 - fs * 0.25, 4.2 + bob, -2.2, -3.4 + bob)
  vg.closePath()
  vg.fill()

  -- Tier 3: Bright amber-gold upper lick + side curl
  local wave3 = math_sin(tFrame * 0.21 + 2.4) * 1.2 + (isDashing and 2.5 or 0)
  vg.setFillColor(flameBright)
  vg.beginPath()
  vg.moveTo(-2.6, -10.8 + bob)
  vg.quadraticCurveTo(-6.6 - wave3 * 0.5, -5.8 + bob, -9.2 - fs * 0.45, 1.4 + bob + wave3 * 0.4)
  vg.quadraticCurveTo(-6.2 - fs * 0.2, 2.8 + bob, -3.2, -3.0 + bob)
  vg.closePath()
  vg.fill()

  -- Upper crown crest flame tongue
  ignisUlt.drawIgnisFlame(-5.8 - fs * 0.25, -8.5 + bob, 2.2, 5.6 + math_sin(tFrame * 0.23) * 1.1, -flameSway * 0.45, flameMid)
  ignisUlt.drawIgnisFlame(-5.5 - fs * 0.22, -8.8 + bob, 1.1, 3.2, -flameSway * 0.3, flameBright)

  -- Delicate diamond hair embers (no chunky white squares)
  for e = 0, 2 do
    local ep = ((tFrame * 0.45 + e * 4.5) % 10) / 10
    local ex = -12.5 - fs * 0.72 - e * 1.4 + math_sin(tFrame * 0.14 + e * 2.2) * 1.4
    local ey = 9.0 + bob - ep * 12.0 - e * 2.4
    drawDiamondSpark(ex, ey, 0.52, 0.92, e == 0 and "#fff3c2" or "#ffae42", math_sin(ep * math_pi) * 0.9)
  end

  -- 6. Rear Fanned Arcane Pauldron & High Crimson-Gold Imperial Collar
  -- (Front right pauldron is drawn in Step 9 over the upper arm shoulder joint)
  drawPauldron(-1, bob, robeIn, robeDark, robeBase, robeHigh, goldTrim, goldLight, rubyCol)

  -- High flared crimson-lined imperial collar framing neck
  vg.setFillColor(robeIn)
  vg.fillPolygon({ { -4.4, -5.0 + bob }, { -6.6, -11.4 + bob }, { -3.0, -8.2 + bob }, { -1.6, -5.0 + bob } })
  vg.setStrokeColor(goldTrim)
  vg.setLineWidth(0.85)
  vg.polyline({ { -4.4, -5.0 + bob }, { -6.6, -11.4 + bob }, { -3.0, -8.2 + bob } })
  vg.setFillColor(robeBase)
  vg.fillPolygon({ { 2.2, -5.0 + bob }, { 4.2, -7.8 + bob }, { 5.2, -5.2 + bob } })
  mat.skinLine({ { 2.4, -5.2 + bob }, { 4.2, -7.6 + bob }, { 5.1, -5.2 + bob } }, goldTrim, 0.65)

  -- Neck
  vg.setFillColor(skinCol)
  vg.fillRect(-0.7, -6.6 + bob, 3.4, 2.1)
  vg.setFillColor(skinShadow)
  vg.fillRect(-0.7, -5.6 + bob, 3.4, 0.85)

  -- 7. Refined Stylized Face, Crimson Hair & Imposing Solar Diadem (Rosto A)
  -- Clean sculpted head/jaw silhouette (zero stray jaw blotches)
  vg.setFillColor(skinCol)
  vg.fillCircle(0.7, -9.8 + bob, 5.45, 22)
  vg.setFillColor(skinShadow)
  vg.beginPath()
  vg.arc(0.7, -9.8 + bob, 5.45, math_pi * 0.34, math_pi * 0.78, false, 14)
  vg.fill()

  -- Soft warm cheek blush
  vg.setFillColor("rgba(231, 76, 60, 0.20)")
  vg.fillEllipse(3.3, -8.6 + bob, 1.35, 0.72, 0, 10)

  -- Ear & ruby drop earring
  vg.setFillColor(skinCol)
  vg.fillEllipse(-2.6, -9.4 + bob, 1.1, 1.4, -0.15, 10)
  vg.setFillColor(skinShadow)
  vg.fillEllipse(-2.45, -9.4 + bob, 0.55, 0.8, -0.15, 8)
  vg.setFillColor(goldTrim)
  vg.fillRect(-2.85, -8.0 + bob, 0.75, 0.95)
  drawDiamondSpark(-2.48, -5.8 + bob, 0.82, 1.3, rubyCol, 1.0)
  vg.setFillColor("#ffffff")
  vg.fillRect(-2.65, -6.2 + bob, 0.4, 0.4)

  -- Expressive fiery almond eye
  vg.setFillColor("#fffaf2")
  vg.fillEllipse(3.55, -9.85 + bob, 1.95, 1.42, -0.06, 14)
  vg.setFillColor("#c94318")
  vg.fillCircle(3.9, -9.85 + bob, 1.25, 12)
  vg.setFillColor("#f5b935")
  vg.fillCircle(4.1, -9.85 + bob, 0.72, 10)
  vg.setFillColor("#240905")
  vg.fillCircle(4.2, -9.85 + bob, 0.34, 8)
  -- Crisp dark upper lash & inner accent
  vg.setStrokeColor("#140b0c")
  vg.setLineWidth(1.1)
  vg.beginPath()
  vg.moveTo(1.55, -10.05 + bob)
  vg.quadraticCurveTo(3.6, -11.55 + bob, 5.75, -9.75 + bob)
  vg.stroke()
  vg.setFillColor("#ffffff")
  vg.fillCircle(4.35, -10.35 + bob, 0.42, 8)
  vg.fillCircle(3.4, -9.55 + bob, 0.22, 6)
  -- Defined auburn brow
  vg.setStrokeColor(hairDark)
  vg.setLineWidth(1.05)
  vg.beginPath()
  vg.moveTo(1.75, -11.95 + bob)
  vg.quadraticCurveTo(3.7, -12.9 + bob, 5.5, -11.35 + bob)
  vg.stroke()
  -- Subtle confident lips
  vg.setFillColor("#c43b3f")
  vg.fillEllipse(3.9, -7.15 + bob, 1.0, 0.36, 0.05, 8)
  vg.setFillColor("#ff9a8b")
  vg.fillRect(3.6, -7.25 + bob, 0.6, 0.2)

  -- Sculpted Crimson Crown Hair, Cheek Lock & Sharp Swept Bangs
  vg.setFillGradient(mat.skinGradient(-5.8, -16.5 + bob, 11.4, 7.2, hairDark, hairMid, hairLight))
  vg.beginPath()
  vg.arc(0.3, -11.6 + bob, 6.0, math_pi * 0.92, math_pi * 1.98, false, 18)
  vg.closePath()
  vg.fill()

  -- Side cheek-framing lock
  vg.setFillColor(hairMid)
  vg.beginPath()
  vg.moveTo(-4.0, -12.2 + bob)
  vg.quadraticCurveTo(-2.8, -8.2 + bob, -4.1, -4.9 + bob)
  vg.lineTo(-2.4, -5.2 + bob)
  vg.quadraticCurveTo(-1.4, -8.2 + bob, -2.3, -12.2 + bob)
  vg.closePath()
  vg.fill()
  mat.skinLine({ { -3.1, -11.8 + bob }, { -2.8, -6.2 + bob } }, hairLight, 0.45)

  -- Sharp swept bangs (convex triangular locks)
  vg.setFillColor(hairDark)
  vg.fillPolygon({ { -1.6, -15.2 + bob }, { 1.6, -14.4 + bob }, { 0.3, -11.9 + bob } })
  vg.setFillColor(hairMid)
  vg.fillPolygon({ { 0.4, -15.4 + bob }, { 3.7, -14.5 + bob }, { 2.4, -11.9 + bob } })
  vg.setFillColor(hairLight)
  vg.fillPolygon({ { 2.6, -14.8 + bob }, { 5.4, -13.3 + bob }, { 4.3, -11.6 + bob } })
  mat.skinLine({ { 1.2, -14.9 + bob }, { 2.3, -12.4 + bob } }, hairHighlight, 0.65)
  if isDetailed then
    for strand = 0, 2 do
      mat.skinLine({
        { -3.8 + strand * 1.5, -16.0 + bob },
        { -4.6 + strand * 1.3, -13.8 + bob },
        { -4.3 + strand * 1.2, -12.2 + bob }
      }, "#f0a06488", 0.3)
    end
  end

  -- Imposing Solar Diadem (100% convex decomposition: curved brow band + 3 faceted sun rays + central ruby)
  local diademGrad = mat.skinGradient(-1.6, -18.8 + bob, 7.0, 4.4, goldDark, goldTrim, goldLight)
  mat.skinPolygon({
    { -1.6, -14.1 + bob }, { 4.4, -14.4 + bob },
    { 3.8, -15.3 + bob }, { -1.0, -15.0 + bob }
  }, diademGrad, goldDark, 0.35)
  -- Central tallest solar spire
  mat.skinPolygon({ { 0.7, -15.1 + bob }, { 2.7, -15.2 + bob }, { 1.85, -19.0 + bob } }, diademGrad, goldLight, 0.32)
  -- Left flanking ray
  mat.skinPolygon({ { -0.9, -14.9 + bob }, { 0.65, -15.1 + bob }, { -1.35, -17.6 + bob } }, diademGrad, goldLight, 0.28)
  -- Right flanking ray
  mat.skinPolygon({ { 2.75, -15.2 + bob }, { 4.15, -14.9 + bob }, { 5.0, -17.1 + bob } }, diademGrad, goldLight, 0.28)
  -- Central faceted ruby gem
  if isDetailed then
    mat.skinGem(1.75, -15.7 + bob, 1.15, "#8a1829", "#ff8e6b", goldLight)
  else
    drawDiamondSpark(1.75, -15.7 + bob, 0.85, 1.15, rubyCol, 1.0)
    vg.setFillColor("#ffffff")
    vg.fillRect(1.55, -16.1 + bob, 0.45, 0.45)
  end

  -- Delicate ambient floating diamond embers around silhouette
  if not state.isDying then
    for i = 0, 4 do
      local p = ((tFrame + i * 18.7) % 92) / 92
      local ex = math_sin(i * 2.4 + tFrame * 0.018) * (15 + (i % 3) * 2.5)
      local ey = 14 + bob - p * 40
      drawDiamondSpark(ex + math_sin(p * 6 + i) * 1.6, ey, 0.42, 0.82, i % 2 == 0 and "#ffe7b0" or "#f88b4b", math_sin(p * math_pi) * 0.62)
    end
  end

  if useUpperTransform then
    vg.pop()
  end

  -- 8 & 9. Anatomical Front Arm Z-Order: Upper Arm -> Right Pauldron -> Anterior Pyrosphere -> Forearm/Cuff -> Staff + Gripping Hand
  local fsx, fsy = torsoToWorld(bodyShiftX, 0, bodyTilt, 6.6, -2.8 + bob)
  local fhx, fhy = anim.handX, anim.handY + bob
  local ex, ey = solveElbow(fsx, fsy, fhx, fhy, 3.55, 3.65, 1)

  drawIgnisUpperArm(fsx, fsy, ex, ey, robeDark, robeBase, robeHigh)

  if useUpperTransform then
    vg.push()
    vg.translate(bodyShiftX, 6)
    vg.rotate(bodyTilt)
    vg.translate(0, -6)
  end
  drawPauldron(1, bob, robeIn, robeDark, robeBase, robeHigh, goldTrim, goldLight, rubyCol)
  if useUpperTransform then
    vg.pop()
  end

  -- Anterior Solar Pyrosphere (positioned clear of StormCore in idle; pulls in during channel)
  local orb2RestX = 16.5 + math_cos(tFrame * 0.07 + math_pi) * 1.4
  local orb2RestY = -9.6 + bob + math_sin(tFrame * 0.08 + math_pi) * 2.0
  local orb2X = orb2RestX + (tipX - 2.0 - orb2RestX) * anim.orbPull
  local orb2Y = orb2RestY + (tipY + 1.2 - orb2RestY) * anim.orbPull
  local o2TailLen = isDashing and 12 or (isMoving and 8.0 or 5.0)
  local o2Angle = isDashing and math_pi or (isMoving and (math_pi * 0.82) or (-math_pi * 0.5 + math_sin(tFrame * 0.15 + 2) * 0.30))
  drawPyrosphere(orb2X, orb2Y, o2TailLen, o2Angle, 12, tFrame, orbGlow, flameMid, orbCore, 3.6, 2.1, 0.22)

  drawIgnisForearm(ex, ey, fhx, fhy, robeDark, robeBase, robeHigh, robeIn, goldTrim, goldLight)

  vg.push()
  vg.translate(fhx, fhy)
  vg.rotate(anim.staffAngle)
  M.drawStaff(cCol, isEvolved, tFrame, anim.castCharge, isDetailed)
  -- Gripping hand wrapped over the crimson-gold grip at (0, 0)
  vg.setFillColor(skinCol)
  vg.fillRect(-1.85, -1.25, 3.7, 2.5)
  vg.setFillColor(skinShadow)
  vg.fillRect(-1.85, 0.55, 3.7, 0.7)
  vg.setStrokeColor("#9c6d5a")
  vg.setLineWidth(0.35)
  vg.beginPath()
  vg.moveTo(-1.55, -0.35); vg.lineTo(1.55, -0.35)
  vg.moveTo(-1.55, 0.45); vg.lineTo(1.55, 0.45)
  vg.stroke()
  vg.pop()

  if anim.dashSkew ~= 0 then
    vg.pop()
  end
end

return M
