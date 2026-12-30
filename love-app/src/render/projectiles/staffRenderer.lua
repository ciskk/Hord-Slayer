-- Procedural Flame Comet Ribbon & Solar Orb renderer for Staff projectiles.
local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")

local math_sin = math.sin
local math_cos = math.cos
local math_atan2 = math.atan2
local math_max = math.max
local math_min = math.min

local M = {}

local MAX_TRAIL_PTS = 32
local trailAllX = {}
local trailAllY = {}
local trailLeftX = {}
local trailLeftY = {}
local trailRightX = {}
local trailRightY = {}

local tailStopsNormal = vg.compileStops({
  { 0.0, "rgba(230, 126, 34, 0.85)" },
  { 0.45, "rgba(230, 80, 20, 0.55)" },
  { 1.0, "rgba(180, 30, 10, 0)" }
})
local tailStopsEvolved = vg.compileStops({
  { 0.0, "rgba(231, 76, 60, 0.85)" },
  { 0.45, "rgba(214, 48, 49, 0.55)" },
  { 1.0, "rgba(180, 30, 10, 0)" }
})
local coreStops = vg.compileStops({
  { 0.0, "rgba(255, 240, 150, 0.95)" },
  { 0.35, "rgba(241, 196, 15, 0.8)" },
  { 0.8, "rgba(230, 126, 34, 0.35)" },
  { 1.0, "rgba(231, 76, 60, 0)" }
})
local haloStopsNormal = vg.compileStops({
  { 0.0, "rgba(243, 156, 18, 0.60)" },
  { 0.55, "rgba(230, 126, 34, 0.30)" },
  { 1.0, "rgba(230, 80, 20, 0)" }
})
local haloStopsEvolved = vg.compileStops({
  { 0.0, "rgba(231, 76, 60, 0.60)" },
  { 0.55, "rgba(192, 57, 43, 0.30)" },
  { 1.0, "rgba(230, 80, 20, 0)" }
})

local simpleOrbSprites = {}
local coronaSprites = {}
local SIMPLE_ORB_SIZE = 128

-- Pre-allocated triangle-strip Mesh for flame comet ribbons (zero-GC, zero-triangulate)
local ribbonMesh = nil
local ribbonVerts = {}
for i = 1, MAX_TRAIL_PTS * 2 do
  ribbonVerts[i] = { 0, 0, 0, 0, 1, 1, 1, 1 }
end

local function ensureRibbonMesh()
  if ribbonMesh then return ribbonMesh end
  if not love or not love.graphics or not love.graphics.newMesh then return nil end
  ribbonMesh = love.graphics.newMesh(MAX_TRAIL_PTS * 2, "strip", "stream")
  return ribbonMesh
end

local function bakeCoronaSprite(stops)
  local sz = 64
  local id = love.image.newImageData(sz, sz)
  local c = (sz - 1) * 0.5
  local invR = 1 / c
  local nStops = #stops
  id:mapPixel(function(x, y)
    local dx = (x - c) * invR
    local dy = (y - c) * invR
    local d = math.sqrt(dx * dx + dy * dy)
    if d >= 1.0 then return 1, 1, 1, 0 end
    local s0, s1 = stops[1], stops[nStops]
    for i = 1, nStops - 1 do
      if d >= stops[i][1] and d <= stops[i + 1][1] then
        s0, s1 = stops[i], stops[i + 1]
        break
      end
    end
    local span = s1[1] - s0[1]
    local t = (span > 1e-6) and ((d - s0[1]) / span) or 0
    return s0[2] + (s1[2] - s0[2]) * t,
           s0[3] + (s1[3] - s0[3]) * t,
           s0[4] + (s1[4] - s0[4]) * t,
           s0[5] + (s1[5] - s0[5]) * t
  end)
  local img = love.graphics.newImage(id)
  img:setFilter("linear", "linear")
  img:setWrap("clamp", "clamp")
  id:release()
  return img
end

local function getCoronaSprite(isEvolved)
  local idx = isEvolved and 2 or 1
  if coronaSprites[idx] then return coronaSprites[idx] end
  if isEvolved then
    coronaSprites[2] = bakeCoronaSprite({
      { 0.00, 231 / 255, 76 / 255, 60 / 255, 0.60 },
      { 0.55, 192 / 255, 57 / 255, 43 / 255, 0.30 },
      { 1.00, 230 / 255, 80 / 255, 20 / 255, 0.00 },
    })
  else
    coronaSprites[1] = bakeCoronaSprite({
      { 0.00, 243 / 255, 156 / 255, 18 / 255, 0.60 },
      { 0.55, 230 / 255, 126 / 255, 34 / 255, 0.30 },
      { 1.00, 230 / 255, 80 / 255, 20 / 255, 0.00 },
    })
  end
  return coronaSprites[idx]
end

local function drawRibbonMesh(numPts, isInner, isEvolved, vgAlpha)
  local mesh = ensureRibbonMesh()
  if not mesh or numPts < 2 or vgAlpha <= 0.002 then return end
  local denom = numPts - 1
  local vIdx = 1
  for i = 1, numPts do
    local t = (i - 1) / denom
    local r, g, b, a
    if isInner then
      if t < 0.35 then
        local u = t / 0.35
        r = 1.0 + (241 / 255 - 1.0) * u
        g = 240 / 255 + (196 / 255 - 240 / 255) * u
        b = 150 / 255 + (15 / 255 - 150 / 255) * u
        a = 0.95 + (0.80 - 0.95) * u
      elseif t < 0.80 then
        local u = (t - 0.35) / 0.45
        r = 241 / 255 + (230 / 255 - 241 / 255) * u
        g = 196 / 255 + (126 / 255 - 196 / 255) * u
        b = 15 / 255 + (34 / 255 - 15 / 255) * u
        a = 0.80 + (0.35 - 0.80) * u
      else
        local u = (t - 0.80) / 0.20
        r = 230 / 255 + (231 / 255 - 230 / 255) * u
        g = 126 / 255 + (76 / 255 - 126 / 255) * u
        b = 34 / 255 + (60 / 255 - 34 / 255) * u
        a = 0.35 * (1 - u)
      end
    elseif isEvolved then
      if t < 0.45 then
        local u = t / 0.45
        r = 231 / 255 + (214 / 255 - 231 / 255) * u
        g = 76 / 255 + (48 / 255 - 76 / 255) * u
        b = 60 / 255 + (49 / 255 - 60 / 255) * u
        a = 0.85 + (0.55 - 0.85) * u
      else
        local u = (t - 0.45) / 0.55
        r = 214 / 255 + (180 / 255 - 214 / 255) * u
        g = 48 / 255 + (30 / 255 - 48 / 255) * u
        b = 49 / 255 + (10 / 255 - 49 / 255) * u
        a = 0.55 * (1 - u)
      end
    else
      if t < 0.45 then
        local u = t / 0.45
        r = 230 / 255
        g = 126 / 255 + (80 / 255 - 126 / 255) * u
        b = 34 / 255 + (20 / 255 - 34 / 255) * u
        a = 0.85 + (0.55 - 0.85) * u
      else
        local u = (t - 0.45) / 0.55
        r = 230 / 255 + (180 / 255 - 230 / 255) * u
        g = 80 / 255 + (30 / 255 - 80 / 255) * u
        b = 20 / 255 + (10 / 255 - 20 / 255) * u
        a = 0.55 * (1 - u)
      end
    end
    local effA = a * vgAlpha
    local lx, ly, rx, ry
    if isInner then
      local cx, cy = trailAllX[i], trailAllY[i]
      lx = cx + (trailLeftX[i] - cx) * 0.65
      ly = cy + (trailLeftY[i] - cy) * 0.65
      rx = cx + (trailRightX[i] - cx) * 0.65
      ry = cy + (trailRightY[i] - cy) * 0.65
    else
      lx, ly = trailLeftX[i], trailLeftY[i]
      rx, ry = trailRightX[i], trailRightY[i]
    end
    local tlx, tly = vg.transformPoint(lx, ly)
    local trx, try = vg.transformPoint(rx, ry)
    local vl = ribbonVerts[vIdx]
    vl[1], vl[2] = tlx, tly
    vl[5], vl[6], vl[7], vl[8] = r, g, b, effA
    vIdx = vIdx + 1
    local vr = ribbonVerts[vIdx]
    vr[1], vr[2] = trx, try
    vr[5], vr[6], vr[7], vr[8] = r, g, b, effA
    vIdx = vIdx + 1
  end
  local vCount = vIdx - 1
  mesh:setVertices(ribbonVerts, 1, vCount)
  mesh:setDrawRange(1, vCount)
  local lg = love.graphics
  local prevShader = lg.getShader()
  local prevBlend, prevAlphaBlend = lg.getBlendMode()
  if prevShader then lg.setShader() end
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  lg.draw(mesh)
  if prevShader then lg.setShader(prevShader) end
  lg.setBlendMode(prevBlend, prevAlphaBlend)
end

local function getSimpleOrbSprite(isEvolved)
  local idx = isEvolved and 2 or 1
  if simpleOrbSprites[idx] then return simpleOrbSprites[idx] end
  local prevCanvas = love.graphics.getCanvas()
  local off = love.graphics.newCanvas(SIMPLE_ORB_SIZE, SIMPLE_ORB_SIZE, { msaa = 0, dpiscale = 1 })
  off:setFilter("linear", "linear")
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setCanvas(off)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setBlendMode("alpha", "alphamultiply")

  vg.push()
  vg.setIdentity()
  vg.translate(SIMPLE_ORB_SIZE * 0.5, SIMPLE_ORB_SIZE * 0.5)
  local radius = SIMPLE_ORB_SIZE * 0.25
  local halo = vg.radialGradient(0, 0, radius * 0.35, 0, 0, radius * 1.85, {
    { 0.0, isEvolved and "rgba(231, 76, 60, 0.6)" or "rgba(243, 156, 18, 0.6)" },
    { 1.0, "rgba(230, 80, 20, 0)" }
  })
  vg.setFillGradient(halo)
  vg.fillCircle(0, 0, radius * 1.85)
  vg.setFillColor(isEvolved and "#e74c3c" or "#e67e22")
  vg.fillEllipse(0, 0, radius * 1.15, radius * 0.8, 0)
  vg.setFillColor("#f1c40f")
  vg.fillEllipse(0, 0, radius * 0.8, radius * 0.5, 0)
  vg.setFillColor("#ffffff")
  vg.fillEllipse(radius * 0.18, 0, radius * 0.4, radius * 0.28, 0)
  if isEvolved then
    vg.setStrokeColor("#f1c40f")
    vg.setLineWidth(3)
    vg.strokeEllipse(0, 0, radius * 1.55, radius * 0.48, 0.35)
  end
  vg.pop()

  love.graphics.setCanvas(prevCanvas)
  love.graphics.pop()
  simpleOrbSprites[idx] = off
  return off
end

local function drawSimpleStaffBullet(b, maxPoints)
  local radius = b.radius or 9
  local trail = b.trail
  local histCount = trail and math_min(math_max(0, maxPoints - 1), #trail) or 0
  if histCount > 0 then
    vg.push()
    vg.setStrokeColor(b.isEvolved and "rgba(231, 76, 60, 0.7)" or "rgba(230, 126, 34, 0.7)")
    vg.setLineWidth(math_max(1.2, radius * 0.8))
    vg.setLineCap("round")
    vg.setLineJoin("round")
    vg.beginPath()
    vg.moveTo(b.x, b.y)
    for i = 1, histCount do
      vg.lineTo(trail[i].x, trail[i].y)
    end
    vg.stroke()
    vg.pop()
  end

  local sprite = getSimpleOrbSprite(b.isEvolved == true)
  local drawScale = (radius * 4) / SIMPLE_ORB_SIZE
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha", "premultiplied")
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(sprite, b.x, b.y, b.angle or 0, drawScale, drawScale, SIMPLE_ORB_SIZE * 0.5, SIMPLE_ORB_SIZE * 0.5)
  love.graphics.setBlendMode("alpha", "alphamultiply")
end

function M.drawStaffBullet(b, frameCount)
  if graphicsQuality.isPerformance() then
    drawSimpleStaffBullet(b, 5)
    return
  end
  local rad = b.radius or 9
  local spin = (frameCount or 0) * 0.25

  -- 1. Continuous Flame Comet Ribbon
  local trail = b.trail
  if trail and #trail > 0 then
    vg.push()
    local trailLen = #trail
    local numPts = math_min(MAX_TRAIL_PTS, trailLen + 1)
    trailAllX[1] = b.x
    trailAllY[1] = b.y
    for t = 1, trailLen do
      if t + 1 > MAX_TRAIL_PTS then break end
      trailAllX[t + 1] = trail[t].x
      trailAllY[t + 1] = trail[t].y
    end

    if numPts >= 2 then
      for t = 0, numPts - 1 do
        local idx = t + 1
        local ptx = trailAllX[idx]
        local pty = trailAllY[idx]
        local denom = (numPts - 1 > 0) and (numPts - 1) or 1
        local progress = t / denom
        local taper = (1 - progress) ^ 0.82
        local currentW = (rad * 1.35) * taper

        local segAngle = b.angle or 0
        if t < numPts - 1 then
          segAngle = math_atan2(trailAllY[idx + 1] - pty, trailAllX[idx + 1] - ptx)
        elseif t > 0 then
          segAngle = math_atan2(pty - trailAllY[idx - 1], ptx - trailAllX[idx - 1])
        end

        local wave = math_sin(frameCount * 0.42 + t * 1.3) * (rad * 0.35 * taper)
        local perpX = -math_sin(segAngle)
        local perpY = math_cos(segAngle)

        trailLeftX[idx] = ptx + perpX * (currentW + wave)
        trailLeftY[idx] = pty + perpY * (currentW + wave)
        trailRightX[idx] = ptx - perpX * (currentW - wave)
        trailRightY[idx] = pty - perpY * (currentW - wave)
      end

      -- A. Outer flame mantle ribbon (zero-GC triangle strip Mesh, zero triangulate)
      local vgAlpha = vg.getAlpha()
      drawRibbonMesh(numPts, false, b.isEvolved == true, vgAlpha)

      -- B. Inner golden fire ribbon (zero-GC triangle strip Mesh)
      drawRibbonMesh(numPts, true, b.isEvolved == true, vgAlpha)

      -- C. High-fusion white plasma spine
      vg.setStrokeColor(1, 1, 1, 0.9)
      vg.setLineWidth(math_max(1.2, rad * 0.35))
      vg.setLineCap("round")
      vg.setLineJoin("round")
      vg.beginPath()
      vg.moveTo(b.x, b.y)
      local spineCut = math_min(numPts, 6)
      for i = 2, spineCut do
        vg.lineTo(trailAllX[i], trailAllY[i])
      end
      vg.stroke()

      -- D. Wake embers & sparks (zero-GC scalar color calls)
      for t = 1, numPts - 1, 2 do
        local idx = t + 1
        local ptx = trailAllX[idx]
        local pty = trailAllY[idx]
        local progress = t / numPts
        local sparkAngle = frameCount * 0.35 + t * 2.3
        local sparkDist = (rad * 0.85) * math_sin(sparkAngle)
        local sx = ptx + math_cos(sparkAngle) * sparkDist
        local sy = pty + math_sin(sparkAngle) * sparkDist
        local sSize = math_max(0.8, rad * 0.28 * (1 - progress))
        local alpha = 0.85 * (1 - progress)
        if t % 2 == 0 then
          vg.setFillColor(1, 1, 1, alpha)
        else
          vg.setFillColor(241 / 255, 196 / 255, 15 / 255, alpha)
        end
        vg.fillCircle(sx, sy, sSize)
      end
    end
    vg.pop()
  end

  vg.push()
  vg.translate(b.x, b.y)
  vg.rotate(b.angle or 0)

  -- 2. Radial Thermal Corona (pre-baked 64x64 sprite, zero gradient.glsl toggle)
  local coronaR = rad * 1.85
  local coronaTex = getCoronaSprite(b.isEvolved == true)
  local cx, cy = vg.transformPoint(0, 0)
  local rx, ry = vg.transformPoint(1, 0)
  local worldScale = math.sqrt((rx - cx) * (rx - cx) + (ry - cy) * (ry - cy))
  local lg = love.graphics
  local prevShader = lg.getShader()
  local prevBlend, prevAlphaBlend = lg.getBlendMode()
  if prevShader then lg.setShader() end
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, vg.getAlpha())
  local cs = (coronaR * worldScale) / 32
  lg.draw(coronaTex, cx, cy, 0, cs, cs, 32, 32)
  lg.setColor(1, 1, 1, 1)
  if prevShader then lg.setShader(prevShader) end
  lg.setBlendMode(prevBlend, prevAlphaBlend)
  vg.setFillGradient(nil)

  -- 3. Teardrop flame shell
  vg.setFillColor(b.isEvolved and "#e74c3c" or "#e67e22")
  vg.beginPath()
  vg.moveTo(rad * 1.5, 0)
  vg.quadraticCurveTo(rad * 0.2, -rad * 1.3, -rad * 1.4, -rad * 0.45)
  vg.lineTo(-rad * 1.85, 0)
  vg.lineTo(-rad * 1.4, rad * 0.45)
  vg.quadraticCurveTo(rad * 0.2, rad * 1.3, rad * 1.5, 0)
  vg.closePath()
  vg.fill()

  -- 4. Golden inner mantle
  vg.setFillColor("#f1c40f")
  vg.fillEllipse(0, 0, rad * 0.95, rad * 0.72, 0)

  -- 5. Solar white fusion core
  vg.setFillColor("#ffffff")
  vg.fillEllipse(rad * 0.18, 0, rad * 0.52, rad * 0.40, 0)

  -- 6. Orbital plasma rings
  if b.isEvolved then
    vg.setStrokeColor("rgba(255, 255, 255, 0.92)")
    vg.setLineWidth(1.8)
    vg.strokeEllipse(0, 0, rad * 1.6, rad * 0.55, spin)

    vg.setStrokeColor("#f1c40f")
    vg.setLineWidth(1.8)
    vg.strokeEllipse(0, 0, rad * 1.6, rad * 0.55, -spin)
  else
    vg.setStrokeColor("rgba(255, 235, 120, 0.85)")
    vg.setLineWidth(1.5)
    vg.strokeEllipse(0, 0, rad * 1.35, rad * 0.48, spin)
  end

  vg.pop()
end

return M
