-- Pickups Renderer: 1:1 port of propsRenderer.js, pickupsRenderer.js,
-- particles/damageTexts from renderer.js, and miniboss radar from mobsRenderer.js.

local graphicsQuality = require("src.core.graphicsQuality")
local deathAnimation = require("src.render.deathAnimation")
local vg = require("src.render.vg")
local theme = require("src.ui.theme")

local M = {}

local cos = math.cos
local sin = math.sin
local abs = math.abs
local atan2 = math.atan2
local sqrt = math.sqrt
local max = math.max
local min = math.min
local floor = math.floor
local PI = math.pi
local TAU = PI * 2

local hexCache = {}
local function hexToRgb(hex)
  if type(hex) ~= "string" then return 1, 1, 1 end
  local cached = hexCache[hex]
  if cached then return cached[1], cached[2], cached[3] end
  local h = hex:gsub("#", "")
  local r, g, b = 1, 1, 1
  if #h == 6 then
    r = tonumber(h:sub(1, 2), 16) / 255
    g = tonumber(h:sub(3, 4), 16) / 255
    b = tonumber(h:sub(5, 6), 16) / 255
  end
  hexCache[hex] = { r, g, b }
  return r, g, b
end

local function rgbTable(hex)
  local r, g, b = hexToRgb(hex)
  return { r, g, b, 1 }
end

-- Pre-compiled static linear gradient stop tables per chest tier
local CHEST_WOOD_STOPS = {
  ALTAR  = vg.compileStops({ { 0, rgbTable("#3d0c11") }, { 0.5, rgbTable("#25070a") }, { 1, rgbTable("#120305") } }),
  MINI   = vg.compileStops({ { 0, rgbTable("#542d18") }, { 0.5, rgbTable("#3a1e0f") }, { 1, rgbTable("#241208") } }),
  NORMAL = vg.compileStops({ { 0, rgbTable("#542d18") }, { 0.5, rgbTable("#3a1e0f") }, { 1, rgbTable("#241208") } }),
}

local CHEST_LID_STOPS = {
  ALTAR  = vg.compileStops({ { 0, rgbTable("#5c1017") }, { 0.5, rgbTable("#3b0a0e") }, { 1, rgbTable("#1c0507") } }),
  MINI   = vg.compileStops({ { 0, rgbTable("#47535e") }, { 0.5, rgbTable("#2f3640") }, { 1, rgbTable("#1e272e") } }),
  NORMAL = vg.compileStops({ { 0, rgbTable("#733c1d") }, { 0.5, rgbTable("#542d18") }, { 1, rgbTable("#33190c") } }),
}

local CRIT_OUTLINE_DIRS = {
  { -1.25, 0 }, { 1.25, 0 }, { 0, -1.25 }, { 0, 1.25 },
  { -0.9, -0.9 }, { 0.9, -0.9 }, { -0.9, 0.9 }, { 0.9, 0.9 },
}

-- Pre-compiled static beam gradients for drawPlayerChestArrows (zero per-frame GC)
local ARROW_BEAM_STOPS = {
  ALTAR = vg.compileStops({
    { 0.0,  { 1, 1, 1, 0.05 } },
    { 0.4,  { 192 / 255, 57 / 255, 43 / 255, 0.5 } },
    { 0.85, { 1, 56 / 255, 56 / 255, 1.0 } },
    { 1.0,  { 1, 1, 1, 1.0 } },
  }),
  MINI = vg.compileStops({
    { 0.0,  { 1, 1, 1, 0.05 } },
    { 0.4,  { 9 / 255, 132 / 255, 227 / 255, 0.45 } },
    { 0.85, { 0, 206 / 255, 201 / 255, 1.0 } },
    { 1.0,  { 1, 1, 1, 1.0 } },
  }),
  BOSS = vg.compileStops({
    { 0.0,  { 1, 1, 1, 0.05 } },
    { 0.4,  { 230 / 255, 126 / 255, 34 / 255, 0.45 } },
    { 0.85, { 241 / 255, 196 / 255, 15 / 255, 1.0 } },
    { 1.0,  { 1, 1, 1, 1.0 } },
  }),
}
local arrowBeamGrad = {
  type = 1, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 0,
  stopCount = 4, stops = nil, colors = nil, stopsId = 0,
}

local chestWoodGrad = {
  type = 1, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 0,
  stopCount = 3, stops = nil, colors = nil, stopsId = 0,
}
local chestLidGrad = {
  type = 1, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 0,
  stopCount = 3, stops = nil, colors = nil, stopsId = 0,
}

local function roundRectCustomPath(x, y, w, h, tl, tr, br, bl)
  vg.beginPath()
  vg.moveTo(x + tl, y)
  vg.lineTo(x + w - tr, y)
  vg.quadraticCurveTo(x + w, y, x + w, y + tr, 6)
  vg.lineTo(x + w, y + h - br)
  vg.quadraticCurveTo(x + w, y + h, x + w - br, y + h, 6)
  vg.lineTo(x + bl, y + h)
  vg.quadraticCurveTo(x, y + h, x, y + h - bl, 6)
  vg.lineTo(x, y + tl)
  vg.quadraticCurveTo(x, y, x + tl, y, 6)
  vg.closePath()
end

-- Lazy pre-baked 48x48 soft radial glow texture (zero stepped rings, single draw call)
local _softGlowImg = nil
local function getSoftGlowImg()
  if _softGlowImg then return _softGlowImg end
  if not love.image or not love.graphics then return nil end
  local sz = 48
  local id = love.image.newImageData(sz, sz)
  local c = (sz - 1) * 0.5
  local invR = 1 / 23
  id:mapPixel(function(x, y)
    local dx, dy = x - c, y - c
    local d = sqrt(dx * dx + dy * dy) * invR
    if d >= 1 then return 1, 1, 1, 0 end
    local a = (1 - d)
    a = a * a * (1 - 0.15 * d)
    return 1, 1, 1, a
  end)
  _softGlowImg = love.graphics.newImage(id)
  _softGlowImg:setFilter("linear", "linear")
  id:release()
  return _softGlowImg
end

local function drawSoftGlow(x, y, radius, r, g, b, alpha)
  local img = getSoftGlowImg()
  if not img then return end
  local lg = love.graphics
  local s = radius / 24
  lg.setColor(r, g, b, alpha)
  lg.draw(img, x, y, 0, s, s, 24, 24)
end

local function drawStar4(cx, cy, s, r, g, b, a)
  local lg = love.graphics
  local w = s * 0.28
  lg.setColor(r, g, b, a)
  lg.polygon("fill", cx, cy - s, cx + w, cy, cx, cy + s, cx - w, cy)
  lg.polygon("fill", cx - s, cy, cx, cy - w, cx + s, cy, cx, cy + w)
end

local function drawFlightTrail(x0, y0, x1, y1, r, g, b, outerW)
  local dx, dy = x1 - x0, y1 - y0
  if dx * dx + dy * dy < 9 then return end
  local lg = love.graphics
  lg.setLineWidth(outerW or 4.0)
  lg.setColor(r, g, b, 0.36)
  lg.line(x0, y0, x1, y1)
  lg.setLineWidth((outerW or 4.0) * 0.42)
  lg.setColor(1, 1, 1, 0.78)
  lg.line(x0, y0, x1, y1)
  lg.setLineWidth(1)
end

-- Helper to get view bounds from optional cam
local function getBounds(cam)
  if cam and cam.x and cam.camViewW then
    return cam.x - 100, cam.x + cam.camViewW + 100, cam.y - 100, cam.y + cam.camViewH + 100
  end
  return nil, nil, nil, nil
end

-- Destructible scenery props removed intentionally.

-- Pass 1 (drawn BEFORE puddles & gems, matching renderer.js:271-273)
function M.drawPropsDropsChests(world, frameCount, cam)
  if not world then return end
  local lg = love.graphics
  local fc = frameCount or 0
  local vL, vR, vT, vB = getBounds(cam)

  -- 1. Field Drops (HEART / GOLD only; MAGNET & CLOCK removed) with <5s blink, bounce, 3D spin & heartbeat
  local drops = world.drops or {}
  local simpleEffects = graphicsQuality.isPerformance()
  for i = 1, #drops do
    local d = drops[i]
    if not vL or (d.x >= vL and d.x <= vR and d.y >= vT and d.y <= vB) then
      local life = (d.life ~= nil) and d.life or 1200
      if not (life < 300 and (floor(life / 10) % 2 == 0)) then
        local kind = d.kind or d.type or "HEART"
        local dx, dy = d.x, d.y
        if kind == "HEART" or kind == "HP" then
          local isLarge = (d.value or 1) > 1
          local phase = d.bobPhase or ((dx or 0) * 0.05)
          local z = min(0, d.z or 0)
          local bob = sin(fc * 0.10 + phase) * 1.6
          local cy = dy + bob + z
          local cyc = (fc * 0.055 + phase) % TAU
          local b1 = max(0, sin(cyc))
          local b2 = max(0, sin(cyc - 0.55))
          b1 = b1 * b1; b1 = b1 * b1; b1 = b1 * b1
          b2 = b2 * b2; b2 = b2 * b2; b2 = b2 * b2 * b2
          local beat = b1 * 0.14 + b2 * 0.09
          local sc = (isLarge and 1.24 or 1.0) * (1 + beat)

          if d.magnetized and d.pullStage == "PULL" and d.trailX then
            drawFlightTrail(d.trailX, d.trailY, dx, cy, 1, 71 / 255, 87 / 255, isLarge and 5.2 or 4.0)
          end

          -- Ground contact shadow scaled by air height
          local hOff = max(0, -z - bob)
          local shSc = max(0.45, 1 - hOff * 0.025) * (isLarge and 1.22 or 1.0)
          lg.setColor(0, 0, 0, 0.34 * shSc)
          lg.ellipse("fill", dx, dy + 8.0, 6.2 * shSc, 2.2 * shSc, 14)

          -- Soft radial luminescence (single draw call)
          if not simpleEffects then
            drawSoftGlow(dx, cy, (isLarge and 22 or 17) * (1 + beat * 0.8), 1.0, 0.18, 0.30, isLarge and 0.36 or 0.28)
          end

          lg.push()
          lg.translate(dx, cy)
          lg.scale(sc, sc)

          -- Gothic sculpted 8-point crystal heart contour (convex fan around (0, -0.2))
          -- Optional golden outer trim for large hearts (25% HP)
          if isLarge then
            lg.setColor(1, 209 / 255, 102 / 255, 0.95)
            lg.setLineWidth(3.0)
            lg.polygon("line", 0, -3.1, -3.2, -5.8, -6.4, -3.2, -5.6, 0.9, 0, 6.5, 5.6, 0.9, 6.4, -3.2, 3.2, -5.8)
          end

          -- Dark gothic ink silhouette
          lg.setColor(12 / 255, 16 / 255, 26 / 255, 1)
          lg.setLineWidth(isLarge and 1.5 or 2.2)
          lg.polygon("line", 0, -3.1, -3.2, -5.8, -6.4, -3.2, -5.6, 0.9, 0, 6.5, 5.6, 0.9, 6.4, -3.2, 3.2, -5.8)

          -- Upper-left lit crimson facet (#ff5c7a)
          lg.setColor(1.0, 0.36, 0.48, 1)
          lg.polygon("fill", 0, -0.2, -6.4, -3.2, -3.2, -5.8, 0, -3.1)
          -- Lower-left ruby facet (#e02447)
          lg.setColor(0.88, 0.14, 0.28, 1)
          lg.polygon("fill", 0, -0.2, 0, 6.5, -5.6, 0.9, -6.4, -3.2)
          -- Upper-right medium ruby facet (#d61f45)
          lg.setColor(0.84, 0.12, 0.27, 1)
          lg.polygon("fill", 0, -0.2, 0, -3.1, 3.2, -5.8, 6.4, -3.2)
          -- Lower-right deep wine shadow facet (#8f1128)
          lg.setColor(0.56, 0.07, 0.16, 1)
          lg.polygon("fill", 0, -0.2, 6.4, -3.2, 5.6, 0.9, 0, 6.5)

          -- Inner crisp facet highlight shard + specular glint
          lg.setColor(1.0, 0.62, 0.70, 0.90)
          lg.polygon("fill", -0.6, -2.1, -2.8, -3.7, -3.8, -1.7, -1.2, 0.8)
          lg.setColor(1, 1, 1, 0.96)
          lg.polygon("fill", -2.9, -4.3, -1.7, -3.6, -2.4, -2.4, -3.6, -3.1)

          -- Crisp center vertical ridge seam
          lg.setColor(1, 1, 1, 0.22)
          lg.setLineWidth(0.75)
          lg.line(0, -3.0, 0, 6.1)

          if isLarge and not simpleEffects then
            local gPhase = sin(fc * 0.20 + phase)
            if gPhase > 0.15 then
              drawStar4(3.4, -3.8, 2.8 * gPhase, 1, 0.95, 0.78, 0.95)
            end
          end
          lg.pop()

          -- Subtle rising vital spark hovering above heart
          if not simpleEffects then
            local mp = (fc * 0.025 + phase) % 1
            local mx = dx + sin(mp * TAU + phase) * 5.0
            local my = cy - 4 - mp * 9.0
            local ma = (1 - mp) * 0.85
            lg.setColor(isLarge and 1 or 1, isLarge and 0.86 or 0.45, isLarge and 0.48 or 0.54, ma)
            lg.rectangle("fill", mx - 0.8, my - 0.8, 1.6, 1.6)
          end
          lg.setLineWidth(1)

        elseif kind == "GOLD" then
          local isLarge = (d.value or 4) >= 12
          local sc = isLarge and 1.28 or 1.0
          local phase = d.bobPhase or ((dx or 0) * 0.05)
          local spinAng = fc * 0.105 + (d.spinPhase or ((dx or 0) * 0.07))
          local cosA = cos(spinAng)
          local sinA = sin(spinAng)
          local faceSX = max(0.16, abs(cosA))
          local z = min(0, d.z or 0)
          local bob = sin(fc * 0.12 + phase) * 1.5
          local cy = dy + bob + z

          if d.magnetized and d.pullStage == "PULL" and d.trailX then
            drawFlightTrail(d.trailX, d.trailY, dx, cy, 1, 0.82, 0.25, isLarge and 4.8 or 3.6)
          end

          -- Dynamic contact shadow tracking both 3D spin width & air height
          local hOff = max(0, -z - bob)
          local shSc = max(0.45, 1 - hOff * 0.025)
          lg.setColor(0, 0, 0, 0.34 * shSc)
          lg.ellipse("fill", dx, dy + 7.2 * sc, (2.6 + faceSX * 2.9) * sc * shSc, 2.0 * sc * shSc, 14)

          if not simpleEffects then
            drawSoftGlow(dx, cy, (isLarge and 20 or 14), 1.0, 0.79, 0.18, isLarge and 0.36 or 0.22)
          end

          local rx = 5.4 * sc * faceSX
          local ry = 5.4 * sc
          local edgeOff = (1 - faceSX) * 2.2 * sc * (sinA >= 0 and 1 or -1)
          local fx = dx + edgeOff * 0.45
          local bx = dx - edgeOff * 0.55

          -- Outer #0c101a ink silhouette behind extruded rim + face
          lg.setColor(12 / 255, 16 / 255, 26 / 255, 1)
          lg.ellipse("fill", bx, cy, rx + 1.05, ry + 1.05, 18)
          lg.ellipse("fill", fx, cy, rx + 1.05, ry + 1.05, 18)

          -- Extruded milled bronze-gold 3D edge thickness
          if faceSX < 0.94 then
            lg.setColor(140 / 255, 82 / 255, 4 / 255, 1)
            lg.ellipse("fill", bx, cy, rx, ry, 18)
            -- Connecting top/bottom extruded rim bridge
            lg.rectangle("fill", min(bx, fx), cy - ry, abs(fx - bx), ry * 2)
            -- Bright vertical metallic milled edge rib highlight
            lg.setColor(235 / 255, 172 / 255, 34 / 255, 0.85)
            lg.setLineWidth(max(0.8, 1.0 * sc))
            lg.line(bx, cy - ry * 0.72, bx, cy + ry * 0.72)
          end

          -- Outer dark-gold rim bevel (#b86f04)
          lg.setColor(184 / 255, 111 / 255, 4 / 255, 1)
          lg.ellipse("fill", fx, cy, rx, ry, 18)

          -- Rich metallic gold face (#f5c518)
          local frx, fry = rx * 0.86, ry * 0.86
          lg.setColor(245 / 255, 197 / 255, 24 / 255, 1)
          lg.ellipse("fill", fx, cy, frx, fry, 18)

          -- Sunlit upper-left metallic sheen half (#fff099)
          lg.setColor(1.0, 0.94, 0.60, 0.62)
          lg.polygon("fill", fx, cy - fry, fx - frx * 0.85, cy - fry * 0.35, fx - frx * 0.45, cy + fry * 0.45, fx + frx * 0.45, cy - fry * 0.55)

          -- Inner recessed bevel ring (#a66304)
          if faceSX > 0.28 then
            lg.setColor(166 / 255, 99 / 255, 4 / 255, 0.92)
            lg.setLineWidth(0.85)
            lg.ellipse("line", fx, cy, rx * 0.66, ry * 0.66, 16)
          end

          -- Foreshortened central royal crest diamond (double diamond on Imperial coins)
          if faceSX > 0.26 then
            local dw = 2.0 * sc * faceSX
            local dh = 2.8 * sc
            lg.setColor(1, 244 / 255, 184 / 255, 1)
            lg.polygon("fill", fx, cy - dh, fx + dw, cy, fx, cy + dh, fx - dw, cy)
            if isLarge then
              lg.setColor(1, 1, 1, 0.95)
              lg.polygon("fill", fx, cy - dh * 0.52, fx + dw * 0.52, cy, fx, cy + dh * 0.52, fx - dw * 0.52, cy)
            end
          end

          -- Traveling specular flash & star glint when facing camera
          if faceSX > 0.72 and not simpleEffects then
            local sheen = (sin(fc * 0.14 + phase) + 1) * 0.5
            if sheen > 0.45 then
              lg.setColor(1, 1, 1, (sheen - 0.45) * 1.15)
              lg.setLineWidth(1.1)
              lg.line(fx - frx * 0.55, cy + fry * 0.38, fx + frx * 0.48, cy - fry * 0.48)
            end
            if isLarge and sheen > 0.35 then
              drawStar4(fx - frx * 0.42, cy - fry * 0.55, 3.0 * sheen, 1, 1, 1, 0.96)
            else
              lg.setColor(1, 1, 1, 0.92)
              lg.circle("fill", fx - frx * 0.35, cy - fry * 0.40, 0.9, 8)
            end
          end
          lg.setLineWidth(1)
        end
      end
    end
  end

  -- 3. 2.5D Tiered Treasure Chests w/ 6 Rotating Radial God Rays (pickupsRenderer.js:57-184)
  local chests = world.chests or {}
  for i = 1, #chests do
    local ch = chests[i]
    if not vL or (ch.x >= vL and ch.x <= vR and ch.y >= vT and ch.y <= vB) then
      local z = min(0, ch.z or 0)
      local tier = ch.tier or (ch.isGoldChest and "BOSS" or "MINI_BOSS")
      local isMini = (tier == "MINI_BOSS")
      local isAltarChest = (tier == "LEGENDARY_ALTAR")
      local isResting = (ch.isResting == nil) and true or ch.isResting
      local bw = isMini and 22 or 26
      local bh = isMini and 16 or 19
      local hw, hh = bw * 0.5, bh * 0.5
      local rad = ch.radius or (isMini and 15 or 18)
      local pulseOff = ch.pulseOffset or 0
      local tierKey = isAltarChest and "ALTAR" or (isMini and "MINI" or "NORMAL")

      -- A. Dynamic elliptical ground shadow scaled by air height
      local shadowScale = max(0.3, 1 - abs(z) / 90)
      local shadowAlpha = max(0.12, 0.45 * shadowScale)
      lg.setColor(0, 0, 0, shadowAlpha)
      lg.ellipse("fill", ch.x, ch.y + 4, (rad + 3) * shadowScale, ((rad + 3) * 0.42) * shadowScale, 24)

      -- B. 6 Rotating Radial Pie God Rays & Pulsing Halo when resting
      if isResting then
        local rayR, rayG, rayB, rayA
        local glowR, glowG, glowB, glowA
        if isAltarChest then
          rayR, rayG, rayB, rayA = 1, 56 / 255, 56 / 255, 0.12
          glowR, glowG, glowB, glowA = 1, 56 / 255, 56 / 255, 0.35
        elseif isMini then
          rayR, rayG, rayB, rayA = 52 / 255, 152 / 255, 219 / 255, 0.07
          glowR, glowG, glowB, glowA = 52 / 255, 152 / 255, 219 / 255, 0.22
        else
          rayR, rayG, rayB, rayA = 241 / 255, 196 / 255, 15 / 255, 0.08
          glowR, glowG, glowB, glowA = 241 / 255, 196 / 255, 15 / 255, 0.25
        end
        local angleRot = fc * 0.012 + pulseOff
        lg.push()
        lg.translate(ch.x, ch.y + 2)
        lg.rotate(angleRot)
        lg.setColor(rayR, rayG, rayB, rayA)
        local rayLen = rad + 18
        for r = 0, 5 do
          local rayA0 = (r * TAU) / 6
          lg.arc("fill", "pie", 0, 0, rayLen, rayA0 - 0.22, rayA0 + 0.22, 10)
        end
        lg.pop()

        local pulse = sin(fc * 0.08 + pulseOff) * 2.2
        lg.setColor(glowR, glowG, glowB, glowA)
        lg.circle("fill", ch.x, ch.y + 2, rad + 3 + pulse, 28)
      end

      -- C. 2.5D Chest Geometry
      vg.push()
      vg.setIdentity()
      vg.setAlpha(1)
      vg.translate(ch.x, ch.y + z)

      -- Reinforced wood box with static linear gradient (zero GC)
      local woodComp = CHEST_WOOD_STOPS[tierKey]
      chestWoodGrad.x0, chestWoodGrad.y0 = -hw, -hh
      chestWoodGrad.x1, chestWoodGrad.y1 = -hw, hh
      chestWoodGrad.stopCount = woodComp.stopCount
      chestWoodGrad.stops = woodComp.stops
      chestWoodGrad.colors = woodComp.colors
      chestWoodGrad.stopsId = woodComp.stopsId
      vg.setFillGradient(chestWoodGrad)
      vg.beginPath()
      vg.roundRectPath(-hw, -hh + 3, bw, bh - 3, 3)
      vg.fill()
      vg.setFillGradient(nil)
      vg.setStrokeColor(isAltarChest and "#740b17" or "#1a0b04")
      vg.setLineWidth(1)
      vg.stroke()

      -- Rounded lid with custom top/bottom corners [4, 4, 1, 1]
      local lidComp = CHEST_LID_STOPS[tierKey]
      chestLidGrad.x0, chestLidGrad.y0 = -hw, -hh - 4
      chestLidGrad.x1, chestLidGrad.y1 = -hw, -hh + 5
      chestLidGrad.stopCount = lidComp.stopCount
      chestLidGrad.stops = lidComp.stops
      chestLidGrad.colors = lidComp.colors
      chestLidGrad.stopsId = lidComp.stopsId
      vg.setFillGradient(chestLidGrad)
      roundRectCustomPath(-hw - 1, -hh - 3, bw + 2, 7, 4, 4, 1, 1)
      vg.fill()
      vg.setFillGradient(nil)
      vg.setStrokeColor(isAltarChest and "#c0392b" or (isMini and "#718093" or "#8d4b24"))
      vg.setLineWidth(1)
      vg.stroke()

      -- Vertical steel straps + rivets (zero GC)
      local strapCol = isAltarChest and "#c0392b" or (isMini and "#718093" or "#d35400")
      local rivetCol = isAltarChest and "#ff7675" or (isMini and "#dcdde1" or "#f1c40f")
      local strapOff = hw * 0.52
      for s = -1, 1, 2 do
        local sx = s * strapOff
        vg.setFillColor(strapCol)
        vg.fillRect(sx - 1.5, -hh - 3, 3, bh + 3)
        vg.setFillColor(rivetCol)
        vg.fillCircle(sx, -hh - 1, 1, 8)
        vg.fillCircle(sx, hh - 2, 1, 8)
      end

      -- Horizontal lid trim bar
      vg.setFillColor(isAltarChest and "#ff4757" or (isMini and "#bdc3c7" or "#f1c40f"))
      vg.fillRect(-hw - 1, -hh + 3, bw + 2, 2)

      -- Crest lockplate
      vg.setFillColor(isAltarChest and "#962d22" or (isMini and "#95a5a6" or "#f39c12"))
      vg.beginPath()
      vg.roundRectPath(-3.5, -hh + 2, 7, 7, 2)
      vg.fill()
      vg.setStrokeColor(isAltarChest and "#ff7675" or (isMini and "#dcdde1" or "#f1c40f"))
      vg.setLineWidth(0.8)
      vg.stroke()

      -- Mystic lock gem + specular glint
      vg.setFillColor(isAltarChest and "#ff3838" or (isMini and "#00cec9" or "#e74c3c"))
      vg.fillCircle(0, -hh + 5.5, 1.8, 10)
      vg.setFillColor("#ffffff")
      vg.fillCircle(-0.6, -hh + 4.9, 0.7, 8)

      vg.beginPath()
      vg.pop()
    end
  end

  lg.setColor(1, 1, 1, 1)
end

-- Pass 2 (drawn AFTER puddles & Ignis/Kael ground, matching renderer.js:283)
function M.drawGems(world, frameCount, cam)
  if not world or not world.gems or #world.gems == 0 then return end
  local lg = love.graphics
  local fc = frameCount or 0
  local gems = world.gems
  local gemCount = #gems
  local simpleEffects = graphicsQuality.isPerformance()
  local vL, vR, vT, vB = getBounds(cam)

  for i = 1, gemCount do
    local g = gems[i]
    local gx, gy = g.x, g.y
    if not vL or (gx >= vL and gx <= vR and gy >= vT and gy <= vB) then
      local isSuper = not not (g.isSuper or g.isSuperOrb or (g.tier == 4))
      local baseColor = g.color
      if not baseColor then
        if isSuper then baseColor = "#e056fd"
        elseif g.tier == 3 then baseColor = "#f1c40f"
        elseif g.tier == 2 then baseColor = "#2ecc71"
        else baseColor = "#00d2d3" end
      end
      local isGold = (not isSuper) and (g.tier == 3 or baseColor == "#f1c40f")
      local isGreen = (not isSuper) and (not isGold) and (g.tier == 2 or baseColor == "#2ecc71")
      local br, bg, bb = hexToRgb(baseColor)
      local baseR = g.radius or (isSuper and 10.5 or (isGold and 6.5 or (isGreen and 5.0 or 3.5)))

      if simpleEffects then
        local rx = baseR * 0.95
        local ry = baseR * 1.35
        -- Crisp gothic #0c101a outline for readability on any terrain
        lg.setColor(12 / 255, 16 / 255, 26 / 255, 0.95)
        lg.setLineWidth(2.0)
        lg.polygon("line", gx, gy - ry, gx + rx, gy, gx, gy + ry, gx - rx, gy)
        if isGold then
          lg.setColor(214 / 255, 137 / 255, 16 / 255, 1)
          lg.polygon("fill", gx, gy - ry, gx - rx, gy, gx, gy + ry)
          lg.setColor(255 / 255, 229 / 255, 102 / 255, 1)
          lg.polygon("fill", gx, gy - ry, gx + rx, gy, gx, gy + ry)
        else
          lg.setColor(br, bg, bb, 1)
          lg.polygon("fill", gx, gy - ry, gx + rx, gy, gx, gy + ry, gx - rx, gy)
        end
        if isSuper or isGold then
          lg.setColor(1, isGold and 0.95 or 1, isGold and 0.69 or 1, 0.95)
          lg.setLineWidth(1.0)
          lg.polygon("line", gx, gy - ry, gx + rx, gy, gx, gy + ry, gx - rx, gy)
        end
      else
        local pulseOff = g.pulseOffset or (i * 0.7)
        local z = min(0, g.z or 0)
        local bob = sin(fc * 0.10 + pulseOff) * (isSuper and 1.8 or 1.25)
        local cy = gy + bob + z
        local pulse = sin(fc * 0.15 + pulseOff) * (isSuper and 1.4 or 0.7)
        local rad = max(3.2, baseR + pulse)
        local rx = rad * 0.95
        local ry = rad * 1.32

        local hrGlow, hgGlow, hbGlow = br, bg, bb
        if isSuper then hrGlow, hgGlow, hbGlow = 224 / 255, 86 / 255, 253 / 255
        elseif isGold then hrGlow, hgGlow, hbGlow = 241 / 255, 196 / 255, 15 / 255
        elseif isGreen then hrGlow, hgGlow, hbGlow = 46 / 255, 204 / 255, 113 / 255
        else hrGlow, hgGlow, hbGlow = 0, 210 / 255, 211 / 255 end

        -- 1. Luminous flight streak when magnetized & accelerating toward player
        if g.magnetized and g.pullStage == "PULL" and g.trailX then
          drawFlightTrail(g.trailX, g.trailY, gx, cy, hrGlow, hgGlow, hbGlow, isSuper and 5.6 or (isGold and 4.2 or 3.0))
        end

        -- 2. Ground contact shadow scaled by levitation & bounce height
        local hOff = max(0, -z - bob)
        local shSc = max(0.42, 1 - hOff * 0.03)
        lg.setColor(0, 0, 0, 0.30 * shSc)
        lg.ellipse("fill", gx, gy + baseR * 1.18, baseR * 0.85 * shSc, baseR * 0.30 * shSc, 12)

        -- 3. Smooth pre-baked radial luminescence (1 draw call — zero stepped rings!)
        drawSoftGlow(gx, cy, rad * (isSuper and 2.55 or 2.2), hrGlow, hgGlow, hbGlow, isSuper and 0.42 or (isGold and 0.34 or 0.28))

        if isSuper then
          -- Tier 4: Super Orbe Violeta — Dual counter-rotating orbital rings + octagonal faceted prism
          local ringR1 = rad * 1.65
          local ringR2 = rad * 1.32
          local ang1 = fc * 0.11 + pulseOff
          local ang2 = -fc * 0.15 + pulseOff
          lg.setColor(243 / 255, 164 / 255, 252 / 255, 0.50)
          lg.setLineWidth(1.0)
          lg.circle("line", gx, cy, ringR1, 24)
          lg.setColor(1, 1, 1, 0.42)
          lg.setLineWidth(0.85)
          lg.ellipse("line", gx, cy, ringR2, ringR2 * 0.48, 22)

          -- 3 orbiting stars
          if gemCount <= 55 then
            for sIdx = 0, 2 do
              local sa = ang1 + sIdx * (TAU / 3)
              drawStar4(gx + cos(sa) * ringR1, cy + sin(sa) * ringR1, 2.2, 1, 1, 1, 0.95)
            end
            local sa2 = ang2
            lg.setColor(0.95, 0.72, 1, 0.95)
            lg.circle("fill", gx + cos(sa2) * ringR2, cy + sin(sa2) * ringR2 * 0.48, 1.4, 8)
          end

          -- Faceted octagonal prism with #0c101a gothic ink outline
          local ox1, oy1 = rx * 0.58, ry * 0.72
          local p0x, p0y = gx, cy - ry
          local p1x, p1y = gx + ox1, cy - oy1
          local p2x, p2y = gx + rx, cy
          local p3x, p3y = gx + ox1, cy + oy1
          local p4x, p4y = gx, cy + ry
          local p5x, p5y = gx - ox1, cy + oy1
          local p6x, p6y = gx - rx, cy
          local p7x, p7y = gx - ox1, cy - oy1

          lg.setColor(12 / 255, 16 / 255, 26 / 255, 1)
          lg.setLineWidth(2.6)
          lg.polygon("line", p0x, p0y, p1x, p1y, p2x, p2y, p3x, p3y, p4x, p4y, p5x, p5y, p6x, p6y, p7x, p7y)

          -- 4-quadrant prism shading
          lg.setColor(0.82, 0.36, 0.98, 1)
          lg.polygon("fill", gx, cy, p6x, p6y, p7x, p7y, p0x, p0y)
          lg.setColor(0.98, 0.72, 1.0, 1)
          lg.polygon("fill", gx, cy, p0x, p0y, p1x, p1y, p2x, p2y)
          lg.setColor(0.56, 0.14, 0.74, 1)
          lg.polygon("fill", gx, cy, p4x, p4y, p5x, p5y, p6x, p6y)
          lg.setColor(0.76, 0.25, 0.92, 1)
          lg.polygon("fill", gx, cy, p2x, p2y, p3x, p3y, p4x, p4y)

          -- Inner ridge rim + incandescent star core
          lg.setColor(1, 0.90, 1, 0.92)
          lg.setLineWidth(1.1)
          lg.polygon("line", p0x, p0y, p1x, p1y, p2x, p2y, p3x, p3y, p4x, p4y, p5x, p5y, p6x, p6y, p7x, p7y)
          drawStar4(gx, cy, rad * 0.62, 1, 1, 1, 0.98)

        elseif isGold then
          -- Tier 3: Ouro — Royal 4-facet diamond + thin golden ring + 2 orbiting sparkles
          local ringR = rad * 1.48
          lg.setColor(1, 232 / 255, 128 / 255, 0.38)
          lg.setLineWidth(0.9)
          lg.circle("line", gx, cy, ringR, 20)
          if gemCount <= 55 then
            local orbAng = fc * 0.10 + pulseOff
            lg.setColor(1, 245 / 255, 192 / 255, 0.95)
            lg.circle("fill", gx + cos(orbAng) * ringR, cy + sin(orbAng) * ringR, 1.35, 8)
            lg.circle("fill", gx + cos(orbAng + PI) * ringR, cy + sin(orbAng + PI) * ringR, 1.15, 8)
          end

          lg.setColor(12 / 255, 16 / 255, 26 / 255, 1)
          lg.setLineWidth(2.4)
          lg.polygon("line", gx, cy - ry, gx + rx, cy, gx, cy + ry, gx - rx, cy)

          lg.setColor(1.0, 0.90, 0.43, 1)
          lg.polygon("fill", gx, cy - ry, gx - rx, cy, gx, cy)
          lg.setColor(1.0, 0.97, 0.80, 1)
          lg.polygon("fill", gx, cy - ry, gx + rx, cy, gx, cy)
          lg.setColor(0.72, 0.43, 0.01, 1)
          lg.polygon("fill", gx, cy + ry, gx - rx, cy, gx, cy)
          lg.setColor(0.90, 0.61, 0.00, 1)
          lg.polygon("fill", gx, cy + ry, gx + rx, cy, gx, cy)

          lg.setColor(1, 243 / 255, 176 / 255, 0.65)
          lg.setLineWidth(0.75)
          lg.line(gx, cy - ry, gx, cy + ry)
          lg.setColor(184 / 255, 109 / 255, 3 / 255, 0.55)
          lg.line(gx - rx, cy, gx + rx, cy)

          lg.setColor(1, 243 / 255, 176 / 255, 0.95)
          lg.setLineWidth(1.05)
          lg.polygon("line", gx, cy - ry, gx + rx, cy, gx, cy + ry, gx - rx, cy)

          local crx, cry = rx * 0.36, ry * 0.36
          lg.setColor(1, 1, 1, 0.96)
          lg.polygon("fill", gx, cy - cry * 0.72, gx + crx * 0.72, cy, gx, cy + cry * 0.72, gx - crx * 0.72, cy)

        elseif isGreen then
          -- Tier 2: Esmeralda — 6-vertex elongated hexagonal crystal with 4 shaded facets
          local hx = rx * 0.92
          local hy = ry * 0.44
          local p0x, p0y = gx, cy - ry
          local p1x, p1y = gx + hx, cy - hy
          local p2x, p2y = gx + hx, cy + hy
          local p3x, p3y = gx, cy + ry
          local p4x, p4y = gx - hx, cy + hy
          local p5x, p5y = gx - hx, cy - hy

          lg.setColor(12 / 255, 16 / 255, 26 / 255, 1)
          lg.setLineWidth(2.3)
          lg.polygon("line", p0x, p0y, p1x, p1y, p2x, p2y, p3x, p3y, p4x, p4y, p5x, p5y)

          lg.setColor(0.48, 0.93, 0.62, 1) -- top-left #7bed9f
          lg.polygon("fill", gx, cy, p5x, p5y, p0x, p0y)
          lg.setColor(0.72, 1.0, 0.82, 1) -- top-right #b8ffd0
          lg.polygon("fill", gx, cy, p0x, p0y, p1x, p1y)
          lg.setColor(0.11, 0.54, 0.31, 1) -- bottom-left #1b8a4e
          lg.polygon("fill", gx, cy, p3x, p3y, p4x, p4y, p5x, p5y)
          lg.setColor(0.18, 0.80, 0.44, 1) -- bottom-right #2ecc71
          lg.polygon("fill", gx, cy, p1x, p1y, p2x, p2y, p3x, p3y)

          lg.setColor(0.85, 1.0, 0.92, 0.85)
          lg.setLineWidth(0.9)
          lg.polygon("line", p0x, p0y, p1x, p1y, p2x, p2y, p3x, p3y, p4x, p4y, p5x, p5y)
          lg.setColor(1, 1, 1, 0.92)
          lg.polygon("fill", gx, cy - ry * 0.40, gx + hx * 0.36, cy, gx, cy + ry * 0.40, gx - hx * 0.36, cy)

        else
          -- Tier 1: Ciano — Crisp 4-facet ether shard with #0c101a gothic ink outline
          lg.setColor(12 / 255, 16 / 255, 26 / 255, 1)
          lg.setLineWidth(2.2)
          lg.polygon("line", gx, cy - ry, gx + rx, cy, gx, cy + ry, gx - rx, cy)

          lg.setColor(0.49, 0.98, 1.0, 1) -- top-left #7ef9ff
          lg.polygon("fill", gx, cy - ry, gx - rx, cy, gx, cy)
          lg.setColor(0.78, 1.0, 1.0, 1) -- top-right #c8ffff
          lg.polygon("fill", gx, cy - ry, gx + rx, cy, gx, cy)
          lg.setColor(0.0, 0.55, 0.55, 1) -- bottom-left #008b8d
          lg.polygon("fill", gx, cy + ry, gx - rx, cy, gx, cy)
          lg.setColor(0.0, 0.77, 0.78, 1) -- bottom-right #00c4c7
          lg.polygon("fill", gx, cy + ry, gx + rx, cy, gx, cy)

          lg.setColor(0.86, 1.0, 1.0, 0.85)
          lg.setLineWidth(0.85)
          lg.polygon("line", gx, cy - ry, gx + rx, cy, gx, cy + ry, gx - rx, cy)
          lg.setColor(1, 1, 1, 0.96)
          lg.polygon("fill", gx, cy - ry * 0.36, gx + rx * 0.36, cy, gx, cy + ry * 0.36, gx - rx * 0.36, cy)
        end

        -- 4. 4-point star sparkle glint (LOD capped above 38 gems)
        local allowGlint = gemCount <= 38 or isSuper or isGold or ((i - 1) % 3 == 0)
        local glintPhase = allowGlint and sin(fc * 0.22 + pulseOff) or -1
        if glintPhase > 0.30 then
          local gs = (isSuper and 4.6 or (isGold and 3.8 or 2.8)) * glintPhase
          drawStar4(gx - rx * 0.24, cy - ry * 0.38, gs, 1, 1, 1, 0.98)
        end
      end
    end
  end

  lg.setLineWidth(1)
  lg.setColor(1, 1, 1, 1)
end

-- Backward-compatible helper calling both ground passes
function M.drawGroundItems(world, frameCount, cam)
  M.drawPropsDropsChests(world, frameCount, cam)
  M.drawGems(world, frameCount, cam)
end

-- Pre-allocated 1x1 white pixel SpriteBatch for square/cross particles (1 GPU draw call)
local particleTex = nil
local particleBatch = nil
local MAX_PARTICLE_QUADS = 512

local function ensureParticleBatch()
  if particleBatch then return particleBatch end
  local id = love.image.newImageData(1, 1)
  id:setPixel(0, 0, 1, 1, 1, 1)
  particleTex = love.graphics.newImage(id)
  id:release()
  particleBatch = love.graphics.newSpriteBatch(particleTex, MAX_PARTICLE_QUADS, "stream")
  return particleBatch
end

-- World-space overlay FX: pulse rings, batched particles, font-grouped parabolic damage texts (renderer.js:1230-1261)
function M.drawOverlayFX(world, fontSmall, cam)
  if not world then return end
  local fxAlpha = deathAnimation.getProjectileFadeAlpha(world)
  if fxAlpha <= 0.001 then return end
  local lg = love.graphics

  local vLeft, vRight, vTop, vBottom
  if cam and cam.x and cam.camViewW then
    vLeft = cam.x - 60
    vRight = cam.x + cam.camViewW + 60
    vTop = cam.y - 60
    vBottom = cam.y + cam.camViewH + 60
  end

  -- 1. Pulse rings (Valeria ULT etc.)
  local rings = world.pulseRings or {}
  for i = 1, #rings do
    local r = rings[i]
    local frac = 1 - min(1, max(0, (r.life or 0) / max(1, r.maxLife or 32)))
    local cr, cg, cb = hexToRgb(r.color or "#a55eea")
    lg.setColor(cr, cg, cb, (1 - frac) * 0.78 * fxAlpha)
    lg.setLineWidth(4 * (1 - frac) + 1.5)
    lg.circle("line", r.x, r.y, (r.radius or 120) * frac)
  end
  lg.setLineWidth(1)

  -- 2. Crisp particles (1 SpriteBatch draw call for square & cross sparks + rare diamond fallback)
  local parts = world.particles or {}
  if #parts > 0 then
    local batch = ensureParticleBatch()
    batch:clear()
    local bCount = 0
    local hasDiamonds = false
    for i = 1, #parts do
      local p = parts[i]
      if not vLeft or (p.x >= vLeft and p.x <= vRight and p.y >= vTop and p.y <= vBottom) then
        local shape = p.shape
        if shape == "diamond" then
          hasDiamonds = true
        elseif shape == "cross" then
          if bCount + 4 <= MAX_PARTICLE_QUADS then
            local cr, cg, cb = hexToRgb(p.color or "#ff6b6b")
            local a = max(0, min(1, (p.life or 1) / max(1, p.maxLife or 24))) * fxAlpha
            local sz = (p.size or 4.2) * (0.65 + 0.35 * a)
            local arm = sz * 0.34
            batch:setColor(12 / 255, 16 / 255, 26 / 255, a * 0.85)
            batch:add(p.x - sz - 0.6, p.y - arm - 0.6, 0, (sz + 0.6) * 2, (arm + 0.6) * 2)
            batch:add(p.x - arm - 0.6, p.y - sz - 0.6, 0, (arm + 0.6) * 2, (sz + 0.6) * 2)
            batch:setColor(cr, cg, cb, a)
            batch:add(p.x - sz, p.y - arm, 0, sz * 2, arm * 2)
            batch:add(p.x - arm, p.y - sz, 0, arm * 2, sz * 2)
            bCount = bCount + 4
          end
        else
          if bCount + 1 <= MAX_PARTICLE_QUADS then
            local cr, cg, cb = hexToRgb(p.color or "#ff6b6b")
            batch:setColor(cr, cg, cb, fxAlpha)
            batch:add(p.x, p.y, 0, 3, 3)
            bCount = bCount + 1
          end
        end
      end
    end
    if bCount > 0 then
      lg.setColor(1, 1, 1, 1)
      lg.draw(batch)
    end
    if hasDiamonds then
      for i = 1, #parts do
        local p = parts[i]
        if p.shape == "diamond" and (not vLeft or (p.x >= vLeft and p.x <= vRight and p.y >= vTop and p.y <= vBottom)) then
          local cr, cg, cb = hexToRgb(p.color or "#ff6b6b")
          local a = max(0, min(1, (p.life or 1) / max(1, p.maxLife or 18))) * fxAlpha
          local sz = (p.size or 3.0) * (0.5 + 0.5 * a)
          lg.setColor(cr, cg, cb, a)
          lg.polygon("fill", p.x, p.y - sz, p.x + sz * 0.7, p.y, p.x, p.y + sz, p.x - sz * 0.7, p.y)
          lg.setColor(1, 1, 1, a * 0.75)
          lg.polygon("fill", p.x, p.y - sz * 0.45, p.x + sz * 0.32, p.y, p.x, p.y + sz * 0.45, p.x - sz * 0.32, p.y)
        end
      end
    end
  end

  -- 3. Centered parabolic damage numbers (font-grouped: at most 2 setFont calls + cached widths)
  local texts = world.damageTexts or {}
  if #texts > 0 then
    local prevFont = lg.getFont()
    local critFont = theme.font("outfit", 32, 700)
    local normFont = theme.font("outfit", 24, 700)
    local critDirs = (#texts > 8) and 4 or #CRIT_OUTLINE_DIRS
    local normHH = normFont:getHeight() * 0.25
    local critHH = critFont:getHeight() * 0.25
    local hasCrits = false

    -- Pass A: Normal damage texts (1 setFont call)
    local normFontSet = false
    for i = 1, #texts do
      local dt = texts[i]
      if dt.isCrit then
        hasCrits = true
      elseif not vLeft or (dt.x >= vLeft and dt.x <= vRight and dt.y >= vTop and dt.y <= vBottom) then
        local maxL = max(1, dt.maxLife or 30)
        local alpha = max(0, (dt.life or 0) / maxL) * fxAlpha
        if alpha > 0.01 then
          if not normFontSet then
            lg.setFont(normFont)
            normFontSet = true
          end
          local txt = dt._txt
          if txt == nil then
            txt = tostring(dt.text or "")
            dt._txt = txt
            dt._hw = normFont:getWidth(txt) * 0.25
          end
          local cr, cg, cb = hexToRgb(dt.color or "#ffffff")
          lg.setColor(cr, cg, cb, alpha)
          lg.print(txt, dt.x - dt._hw, dt.y - normHH, 0, 0.5, 0.5)
        end
      end
    end

    -- Pass B: Critical damage texts (1 setFont call + symmetric 4-tap outline when busy)
    if hasCrits then
      local critFontSet = false
      for i = 1, #texts do
        local dt = texts[i]
        if dt.isCrit and (not vLeft or (dt.x >= vLeft and dt.x <= vRight and dt.y >= vTop and dt.y <= vBottom)) then
          local maxL = max(1, dt.maxLife or 38)
          local alpha = max(0, (dt.life or 0) / maxL) * fxAlpha
          if alpha > 0.01 then
            if not critFontSet then
              lg.setFont(critFont)
              critFontSet = true
            end
            local txt = dt._txt
            if txt == nil then
              txt = tostring(dt.text or "")
              dt._txt = txt
              dt._hw = critFont:getWidth(txt) * 0.25
            end
            local cr, cg, cb = hexToRgb(dt.color or "#f1c40f")
            local dx, dy = dt.x - dt._hw, dt.y - critHH
            lg.setColor(211 / 255, 84 / 255, 0, alpha) -- #d35400
            for dIdx = 1, critDirs do
              local d = CRIT_OUTLINE_DIRS[dIdx]
              lg.print(txt, dx + d[1], dy + d[2], 0, 0.5, 0.5)
            end
            lg.setColor(cr, cg, cb, alpha)
            lg.print(txt, dx, dy, 0, 0.5, 0.5)
          end
        end
      end
    end
    if prevFont then lg.setFont(prevFont) end
  end

  lg.setColor(1, 1, 1, 1)
end

-- Orbiting Diegetic Chest & Blood Altar Arrows near Player (pickupsRenderer.js:318-410)
function M.drawPlayerChestArrows(world, player, frameCount)
  if not world or not player then return end
  local fc = frameCount or 0
  local chList = world.chests or {}
  local numChests = #chList
  local altar = (not world.bossMode and not world.currentBoss) and world.activeBloodAltar or nil
  local hasAltar = altar and (altar.state == "SPAWNED" or altar.state == "ACTIVE")
  local totalTargets = numChests + (hasAltar and 1 or 0)
  if totalTargets == 0 then return end

  for i = 1, totalTargets do
    local target = (i <= numChests) and chList[i] or altar
    local tier = (i <= numChests) and (target.tier or "BOSS") or "ALTAR"
    local dx = target.x - player.x
    local dy = target.y - player.y
    local dist = sqrt(dx * dx + dy * dy)
    if dist > 0 then
      local proximityAlpha = max(0, min(1, (dist - 40) / 30))
      if proximityAlpha > 0.005 then
        local angle = atan2(dy, dx)
        local isAltar = (tier == "ALTAR" or tier == "LEGENDARY_ALTAR")
        local isMini = (tier == "MINI_BOSS")
        local primaryHex = isAltar and "#ff3838" or (isMini and "#00cec9" or "#f1c40f")
        local midCol = isAltar and { 192 / 255, 57 / 255, 43 / 255, 0.5 }
          or (isMini and { 9 / 255, 132 / 255, 227 / 255, 0.45 }
          or { 230 / 255, 126 / 255, 34 / 255, 0.45 })
        local pr, pg, pb = hexToRgb(primaryHex)
        local glowAlpha = isAltar and 0.95 or (isMini and 0.85 or 0.9)
        local trailAlpha = (0.55 + sin(fc * 0.12) * 0.25) * proximityAlpha

        local startR = 18
        local orbitR = 44 + sin(fc * 0.15) * 3.5
        local x1 = player.x + cos(angle) * startR
        local y1 = player.y + sin(angle) * startR
        local x2 = player.x + cos(angle) * (orbitR - 6)
        local y2 = player.y + sin(angle) * (orbitR - 6)

        -- 1. Pre-compiled 4-stop linear gradient light beam (zero GC)
        vg.push()
        vg.setIdentity()
        vg.setAlpha(trailAlpha)
        local comp = isAltar and ARROW_BEAM_STOPS.ALTAR or (isMini and ARROW_BEAM_STOPS.MINI or ARROW_BEAM_STOPS.BOSS)
        arrowBeamGrad.x0, arrowBeamGrad.y0 = x1, y1
        arrowBeamGrad.x1, arrowBeamGrad.y1 = x2, y2
        arrowBeamGrad.stopCount = comp.stopCount
        arrowBeamGrad.stops = comp.stops
        arrowBeamGrad.colors = comp.colors
        arrowBeamGrad.stopsId = comp.stopsId
        vg.setStrokeGradient(arrowBeamGrad)
        vg.setLineWidth(isMini and 2.2 or 2.8)
        vg.setLineCap("round")
        vg.beginPath()
        vg.moveTo(x1, y1)
        vg.lineTo(x2, y2)
        vg.stroke()
        vg.setStrokeGradient(nil)
        vg.beginPath()
        vg.pop()

        -- 2. Runic spear chevron on orbit
        local ax = player.x + cos(angle) * orbitR
        local ay = player.y + sin(angle) * orbitR
        local arrowAlpha = (0.9 + sin(fc * 0.18) * 0.1) * proximityAlpha
        local lg = love.graphics
        lg.push()
        lg.translate(ax, ay)
        lg.rotate(angle)

        -- Outer glow stroke
        lg.setColor(pr, pg, pb, glowAlpha * arrowAlpha)
        lg.setLineWidth(3.6)
        lg.polygon("line", 11, 0, -7, -7, -3, 0, -7, 7)

        -- Body fill + white border
        lg.setColor(pr, pg, pb, arrowAlpha)
        lg.polygon("fill", 11, 0, -7, -7, -3, 0, -7, 7)
        lg.setColor(1, 1, 1, arrowAlpha)
        lg.setLineWidth(1.2)
        lg.polygon("line", 11, 0, -7, -7, -3, 0, -7, 7)

        -- Center navigation rune dot
        lg.circle("fill", -1, 0, 1.8, 10)
        lg.pop()
      end
    end
  end
  love.graphics.setLineWidth(1)
  love.graphics.setColor(1, 1, 1, 1)
end

-- Screen-space offscreen radar for Chests, Blood Altar (SPAWNED/ACTIVE) & Minibosses
-- Matches pickupsRenderer.js:417-535 + mobsRenderer.js:55-100
function M.drawScreenRadar(world, player, cam, viewW, viewH, frameCount)
  -- Support legacy 4-arg call (world, cam, viewW, viewH)
  if viewH == nil and cam ~= nil and type(player) == "table" and player.camViewW then
    viewH = viewW
    viewW = cam
    cam = player
    player = nil
  end
  if not world or not cam then return end
  local lg = love.graphics
  local fc = frameCount or 0
  local zoom = cam.zoom or 1
  local centerX = viewW * 0.5
  local centerY = viewH * 0.5
  local refX = (player and player.x) or (cam.x + (cam.camViewW or viewW) * 0.5)
  local refY = (player and player.y) or (cam.y + (cam.camViewH or viewH) * 0.5)

  local prevFont = lg.getFont()
  local badgeFont = theme.font("outfit", 18, 700) -- drawn at 0.5x -> crisp 9px bold

  local function drawTargetRadar(wx, wy, tier)
    local sx = (wx - cam.x) * zoom
    local sy = (wy - cam.y) * zoom
    local pad = 46
    if sx >= pad and sx <= viewW - pad and sy >= pad and sy <= viewH - pad then
      return
    end
    local angle = atan2(sy - centerY, sx - centerX)
    local clampX = max(pad, min(viewW - pad, sx))
    local clampY = max(pad, min(viewH - pad, sy))
    local isAltar = (tier == "ALTAR" or tier == "LEGENDARY_ALTAR")
    local isMini = (tier == "MINI_BOSS")
    local pr, pg, pb
    local glowA
    if isAltar then
      pr, pg, pb, glowA = 1, 56 / 255, 56 / 255, 0.95
    elseif isMini then
      pr, pg, pb, glowA = 0, 206 / 255, 201 / 255, 0.85
    else
      pr, pg, pb, glowA = 241 / 255, 196 / 255, 15 / 255, 0.9
    end

    local pulse = sin(fc * 0.16) * 3
    local distM = max(1, floor(sqrt((wx - refX) ^ 2 + (wy - refY) ^ 2) / 22 + 0.5))

    -- Outer directional arrow
    lg.push()
    lg.translate(clampX, clampY)
    lg.rotate(angle)
    lg.setColor(pr, pg, pb, 1)
    lg.polygon("fill", 11 + pulse, 0, -7, -8, -3, 0, -7, 8)
    lg.setColor(1, 1, 1, 1)
    lg.setLineWidth(1.6)
    lg.polygon("line", 11 + pulse, 0, -7, -8, -3, 0, -7, 8)
    lg.circle("fill", -1, 0, 2, 10)
    lg.pop()

    -- Badge displaced INWARD toward screen center (never clipped at edge)
    local bx = clampX - cos(angle) * 26
    local by = clampY - sin(angle) * 26
    local txt = tostring(distM) .. "m"

    if isAltar then
      vg.push()
      vg.setIdentity()
      vg.translate(bx, by)
      vg.setFillColor("rgba(26, 6, 12, 0.94)")
      vg.roundRect("fill", -29, -10, 58, 20, 5)
      vg.setStrokeColor("#ff3838")
      vg.setLineWidth(1.5)
      vg.roundRect("stroke", -29, -10, 58, 20, 5)
      -- Bézier vector blood drop icon
      vg.setFillColor("#ff3838")
      vg.beginPath()
      vg.moveTo(-19, -4)
      vg.bezierCurveTo(-22, 0, -22, 4, -19, 4, 8)
      vg.bezierCurveTo(-16, 4, -16, 0, -19, -4, 8)
      vg.closePath()
      vg.fill()
      vg.beginPath()
      vg.pop()

      lg.setFont(badgeFont)
      lg.setColor(1, 1, 1, 1)
      lg.print(txt, bx - 11, by - badgeFont:getHeight() * 0.25 + 0.5, 0, 0.5, 0.5)
    else
      lg.setColor(10 / 255, 10 / 255, 16 / 255, 0.88)
      lg.rectangle("fill", bx - 22, by - 10, 44, 20, 5, 5)
      lg.setColor(pr, pg, pb, glowA)
      lg.setLineWidth(1.4)
      lg.rectangle("line", bx - 22, by - 10, 44, 20, 5, 5)

      lg.setFont(badgeFont)
      lg.setColor(pr, pg, pb, 1)
      local tw = badgeFont:getWidth(txt) * 0.25
      local th = badgeFont:getHeight() * 0.25
      lg.print(txt, bx - tw, by - th + 0.5, 0, 0.5, 0.5)
    end
  end

  local chests = world.chests or {}
  for i = 1, #chests do
    local ch = chests[i]
    drawTargetRadar(ch.x, ch.y, ch.tier or (ch.isGoldChest and "BOSS" or "MINI_BOSS"))
  end

  local altar = (not world.bossMode and not world.currentBoss) and world.activeBloodAltar or nil
  if altar and (altar.state == "SPAWNED" or altar.state == "ACTIVE") then
    drawTargetRadar(altar.x, altar.y, "ALTAR")
  end

  -- Miniboss offscreen threat arrows (mobsRenderer.js:55-100)
  local mobAlpha = deathAnimation.getMobFadeAlpha(world)
  if mobAlpha > 0.001 then
    local enemies = world.enemies or {}
    local mbPad = 42
    for i = 1, #enemies do
      local mb = enemies[i]
      if mb and not mb.dead and mb.isMiniBoss and (mb.hp or 0) > 0 then
        local sx = (mb.x - cam.x) * zoom
        local sy = (mb.y - cam.y) * zoom
        if sx < mbPad or sx > viewW - mbPad or sy < mbPad or sy > viewH - mbPad then
          local angle = atan2(sy - centerY, sx - centerX)
          local clampX = max(mbPad, min(viewW - mbPad, sx))
          local clampY = max(mbPad, min(viewH - mbPad, sy))
          local pulse = sin(fc * 0.2) * 3
          local r, g, b = hexToRgb(mb.color or "#f39c12")
          lg.push()
          lg.translate(clampX, clampY)
          lg.rotate(angle)
          lg.setColor(r, g, b, mobAlpha)
          lg.polygon("fill", 10 + pulse, 0, -8, -9, -4, 0, -8, 9)
          lg.setColor(1, 1, 1, mobAlpha)
          lg.setLineWidth(1.5)
          lg.polygon("line", 10 + pulse, 0, -8, -9, -4, 0, -8, 9)
          lg.circle("fill", -1, 0, 2, 10)
          lg.pop()
        end
      end
    end
  end

  if prevFont then lg.setFont(prevFont) end
  lg.setLineWidth(1)
  lg.setColor(1, 1, 1, 1)
end

return M
