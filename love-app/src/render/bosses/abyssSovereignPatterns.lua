-- love-app/src/render/bosses/abyssSovereignPatterns.lua
-- 1:1 GPU vector port of Abyss Sovereign's arena patterns (arenaPatternsRender.js 287L)
-- and all attack/telegraph/zone/barrier renderers from render.js.

local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local i18n = require("src.core.i18n")
local theme = require("src.ui.theme")
local hazardsRenderer = require("src.render.hazardsRenderer")

local M = {}

local SINGULARITY_HALO_STOPS = vg.compileStops({
  { 0.0, "rgba(0, 206, 201, 0.85)" },
  { 0.45, "rgba(232, 67, 147, 0.48)" },
  { 0.82, "rgba(142, 68, 173, 0.16)" },
  { 1.0, "rgba(142, 68, 173, 0)" },
})
local scratchSingRadGrad = {
  type = 2, x0 = 0, y0 = 0, x1 = 0, y1 = 0, r0 = 0, r1 = 1,
  stopCount = 0, stops = nil, colors = nil, stopsId = 0,
}
local function useSingRadGrad(x0, y0, r0, x1, y1, r1, compiled)
  scratchSingRadGrad.x0, scratchSingRadGrad.y0 = x0, y0
  scratchSingRadGrad.r0 = math.max(0, r0 or 0)
  scratchSingRadGrad.x1, scratchSingRadGrad.y1 = x1, y1
  scratchSingRadGrad.r1 = math.max(0.001, r1 or 0.001)
  scratchSingRadGrad.stopCount = compiled.stopCount
  scratchSingRadGrad.stops = compiled.stops
  scratchSingRadGrad.colors = compiled.colors
  scratchSingRadGrad.stopsId = compiled.stopsId
  vg.setFillGradient(scratchSingRadGrad)
end

local function strokeCleanCircle(cx, cy, r, segs)
  if not r or r <= 0.05 then return end
  local n = segs or 20
  local step = (math.pi * 2) / n
  vg.beginPath()
  for i = 0, n - 1 do
    local a = i * step
    local px, py = cx + math.cos(a) * r, cy + math.sin(a) * r
    if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  vg.closePath()
  vg.stroke()
end

local function strokeCleanEllipse(cx, cy, rx, ry, rot, segs)
  if not rx or not ry or rx <= 0.05 or ry <= 0.05 then return end
  local n = segs or 24
  local step = (math.pi * 2) / n
  local cr, sr = math.cos(rot or 0), math.sin(rot or 0)
  vg.beginPath()
  for i = 0, n - 1 do
    local a = i * step
    local lx, ly = math.cos(a) * rx, math.sin(a) * ry
    local px, py = cx + lx * cr - ly * sr, cy + lx * sr + ly * cr
    if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  vg.closePath()
  vg.stroke()
end

local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_floor = math.floor
local math_sqrt = math.sqrt
local math_atan2 = math.atan2
local PI = math.pi
local TAU = PI * 2
local SECTOR = PI / 3

local D_4_10 = { 4, 10 }
local D_5_4 = { 5, 4 }
local D_6_4 = { 6, 4 }
local D_6_5 = { 6, 5 }
local D_6_6 = { 6, 6 }
local D_8_6 = { 8, 6 }
local D_10_8 = { 10, 8 }
local D_12_8 = { 12, 8 }
local D_12_10 = { 12, 10 }
local D_14_5 = { 14, 5 }
local D_14_7 = { 14, 7 }

local function clamp01(v)
  if v < 0 then return 0 elseif v > 1 then return 1 end
  return v
end

local function hexRgb(hex)
  if hex == "#00cec9" then return 0, 206/255, 201/255 end
  if hex == "#81ecec" then return 129/255, 236/255, 236/255 end
  if hex == "#e84393" then return 232/255, 67/255, 147/255 end
  if hex == "#ff7675" then return 255/255, 118/255, 117/255 end
  if hex == "#fd79a8" then return 253/255, 121/255, 168/255 end
  if hex == "#8e44ad" then return 142/255, 68/255, 173/255 end
  if hex == "#a29bfe" then return 162/255, 155/255, 254/255 end
  if hex == "#f1c40f" then return 241/255, 196/255, 15/255 end
  if hex == "#2ecc71" then return 46/255, 204/255, 113/255 end
  if hex == "#e056fd" then return 224/255, 86/255, 253/255 end
  if hex == "#00d2d3" then return 0, 210/255, 211/255 end
  if type(hex) == "string" and #hex == 7 and hex:sub(1, 1) == "#" then
    local r = tonumber(hex:sub(2, 3), 16) or 255
    local g = tonumber(hex:sub(4, 5), 16) or 255
    local b = tonumber(hex:sub(6, 7), 16) or 255
    return r / 255, g / 255, b / 255
  end
  return 1, 1, 1
end

local function phaseRgb(phase)
  if phase == 3 then return 0, 206/255, 201/255 end
  if phase == 2 then return 232/255, 67/255, 147/255 end
  return 142/255, 68/255, 173/255
end

local function phaseGlowRgb(phase)
  if phase == 3 then return 129/255, 236/255, 236/255 end
  if phase == 2 then return 255/255, 118/255, 117/255 end
  return 162/255, 155/255, 254/255
end

-- Dynamic gradient descriptors (mutated in-place, zero GC per frame)
local G_ECLIPSE = vg.radialGradient(0, 0, 1, 0, 0, 100, {
  { 0.00, { 1.00, 182/255, 91/255, 0.2 } },
  { 0.25, { 64/255, 12/255, 87/255, 0.28 } },
  { 0.75, { 145/255, 40/255, 180/255, 0.2 } },
  { 1.00, { 245/255, 127/255, 65/255, 0.25 } },
})
G_ECLIPSE.stopsId = nil

local G_PARALLAX = vg.linearGradient(0, 0, 0, 100, {
  { 0.00, { 71/255, 236/255, 1.00, 0.2 } },
  { 0.12, { 65/255, 104/255, 181/255, 0.23 } },
  { 0.60, { 59/255, 25/255, 105/255, 0.24 } },
  { 1.00, { 5/255, 10/255, 29/255, 0.08 } },
})
G_PARALLAX.stopsId = nil

local G_HORIZON = vg.radialGradient(0, 0, 0, 0, 0, 100, {
  { 0.00, { 7/255, 2/255, 20/255, 0.30 } },
  { 0.45, { 104/255, 22/255, 112/255, 0.22 } },
  { 0.60, { 1.00, 88/255, 143/255, 0.25 } },
  { 0.82, { 92/255, 30/255, 143/255, 0.18 } },
  { 1.00, { 32/255, 7/255, 73/255, 0.20 } },
})
G_HORIZON.stopsId = nil

local G_CONSTELLATION = vg.radialGradient(0, 0, 0, 0, 0, 80, {
  { 0.00, { 4/255, 7/255, 25/255, 0.65 } },
  { 0.35, { 128/255, 47/255, 179/255, 0.32 } },
  { 0.80, { 25/255, 14/255, 57/255, 0.24 } },
  { 1.00, { 211/255, 99/255, 248/255, 0.38 } },
})
G_CONSTELLATION.stopsId = nil

local G_HEAL_STOPS = vg.compileStops({
  { 0.00, { 46/255, 204/255, 113/255, 0.45 } },
  { 0.65, { 26/255, 188/255, 156/255, 0.22 } },
  { 0.90, { 241/255, 196/255, 15/255, 0.15 } },
  { 1.00, { 46/255, 204/255, 113/255, 0.0 } },
})
local G_HEAL = vg.radialGradientCompiled(0, 0, 8, 0, 0, 73, G_HEAL_STOPS)

local G_RAD3 = vg.radialGradient(0, 0, 1, 0, 0, 30, {
  { 0.0, { 1, 1, 1, 1 } },
  { 0.5, { 1, 1, 1, 0.5 } },
  { 1.0, { 0, 0, 0, 0 } },
})
G_RAD3.stopsId = nil

local G_RAD4 = vg.radialGradient(0, 0, 1, 0, 0, 40, {
  { 0.00, { 1, 1, 1, 1 } },
  { 0.35, { 1, 1, 1, 0.8 } },
  { 0.75, { 1, 1, 1, 0.4 } },
  { 1.00, { 0, 0, 0, 0 } },
})
G_RAD4.stopsId = nil

local G_RAD5 = vg.radialGradient(0, 0, 3, 0, 0, 60, {
  { 0.00, { 1, 1, 1, 1 } },
  { 0.25, { 1, 1, 1, 0.95 } },
  { 0.55, { 1, 1, 1, 0.75 } },
  { 0.85, { 142/255, 68/255, 173/255, 0.4 } },
  { 1.00, { 0, 0, 0, 0 } },
})
G_RAD5.stopsId = nil

local G_LIN3 = vg.linearGradient(0, 0, 0, 100, {
  { 0.0, { 1, 1, 1, 1 } },
  { 0.5, { 1, 1, 1, 0.5 } },
  { 1.0, { 1, 1, 1, 0 } },
})
G_LIN3.stopsId = nil

local G_LIN4 = vg.linearGradient(-40, 0, 10, 0, {
  { 0.00, { 1, 1, 1, 0 } },
  { 0.35, { 1, 1, 1, 1 } },
  { 0.85, { 1, 1, 1, 1 } },
  { 1.00, { 1, 1, 1, 1 } },
})
G_LIN4.stopsId = nil

local function setStop(grad, idx, r, g, b, a)
  local c = grad.colors[idx]
  c[1], c[2], c[3], c[4] = r, g, b, a
end

-- Hole-free annulus sector path builder (simple closed polygon)
local function buildSectorPath(inner, outer, a0, a1, segs)
  segs = segs or 20
  vg.beginPath()
  vg.arc(0, 0, outer, a0, a1, false, segs)
  vg.arc(0, 0, inner, a1, a0, true, segs)
  vg.closePath()
end

local function fillAnnulus(inner, outer, a0, a1, segs)
  if a1 - a0 >= TAU - 0.01 then
    buildSectorPath(inner, outer, 0, PI, segs or 24)
    vg.fill()
    buildSectorPath(inner, outer, PI, TAU, segs or 24)
    vg.fill()
  else
    buildSectorPath(inner, outer, a0, a1, segs or 18)
    vg.fill()
  end
end

local function strokeAnnulus(inner, outer, a0, a1, segs)
  if a1 - a0 >= TAU - 0.01 then
    vg.strokeCircle(0, 0, outer, 44)
    vg.strokeCircle(0, 0, inner, 36)
  else
    buildSectorPath(inner, outer, a0, a1, segs or 18)
    vg.stroke()
  end
end

-- Zero-cost 3-pass glow matching arenaPatternsRender.js strokeLight
local function strokeLight(strokeFn, colorHex, coreHex, width, strength)
  strength = strength or 1
  local prevA = vg.getAlpha()
  local a = prevA * strength
  local cr, cg, cb = hexRgb(colorHex)
  local kr, kg, kb = hexRgb(coreHex)

  vg.setStrokeColor(cr, cg, cb, 1)
  vg.setLineWidth(width * 5)
  vg.setAlpha(a * 0.12)
  strokeFn()

  vg.setAlpha(a * 0.36)
  vg.setLineWidth(width * 2.2)
  strokeFn()

  vg.setAlpha(a)
  vg.setStrokeColor(kr, kg, kb, 1)
  vg.setLineWidth(width)
  strokeFn()

  vg.setAlpha(prevA)
end

local function drawStar(x, y, size, r, g, b, a)
  vg.setFillColor(r, g, b, a or 1)
  vg.beginPath()
  vg.moveTo(x, y - size)
  vg.lineTo(x + size * 0.22, y - size * 0.22)
  vg.lineTo(x + size * 0.65, y)
  vg.lineTo(x + size * 0.22, y + size * 0.22)
  vg.lineTo(x, y + size)
  vg.lineTo(x - size * 0.22, y + size * 0.22)
  vg.lineTo(x - size * 0.65, y)
  vg.lineTo(x - size * 0.22, y - size * 0.22)
  vg.closePath()
  vg.fill()
end

-- =========================================================================
-- 1. ARENA PATTERNS (arenaPatternsRender.js 1:1)
-- =========================================================================
local function drawEclipse(p, t, charge, flare)
  local R = p.radius or 500
  local inner = math_max(2, p.innerRadius or 100)
  for sector = 0, 2 do
    local start = (p.angle or 0) + sector * TAU / 3
    local finish = start + SECTOR
    vg.push()

    G_ECLIPSE.r0 = inner
    G_ECLIPSE.r1 = math_max(inner + 1, R)
    setStop(G_ECLIPSE, 1, 1.0, 182/255, 91/255, 0.14 + flare * 0.35)
    setStop(G_ECLIPSE, 2, 64/255, 12/255, 87/255, 0.28)
    setStop(G_ECLIPSE, 3, 145/255, 40/255, 180/255, 0.16 + charge * 0.16)
    setStop(G_ECLIPSE, 4, 245/255, 127/255, 65/255, 0.23 + flare * 0.35)
    vg.setFillGradient(G_ECLIPSE)
    buildSectorPath(inner, R, start, finish, 20)
    vg.fill()
    vg.setFillGradient(nil)

    local function strokeSec()
      buildSectorPath(inner, R, start, finish, 20)
      vg.stroke()
    end
    strokeLight(strokeSec, "#b84de8", p.active and "#fff3bf" or "#df91e9", p.active and 2.5 or 1.3, 1)

    vg.clip(function()
      buildSectorPath(inner, R, start, finish, 20)
      vg.fill()
    end, function()
      -- Solar corona rays clipped inside lethal sector
      for ray = 0, 14 do
        local a = start + (ray + 0.5) / 15 * SECTOR
        local wave = 0.5 + 0.5 * math_sin(ray * 2.7 + t * 0.07)
        local len = (R - inner) * (0.25 + wave * 0.62)
        vg.setStrokeColor(247/255, 164/255, 97/255, 0.12 + charge * 0.2 + flare * 0.3)
        vg.setLineWidth((ray % 3 == 0) and 2.3 or 0.8)
        vg.beginPath()
        vg.moveTo(math_cos(a) * (R - 8), math_sin(a) * (R - 8))
        vg.lineTo(math_cos(a + 0.012) * (R - len), math_sin(a + 0.012) * (R - len))
        vg.stroke()
      end
      -- 3 concentric moving bands
      for band = 0, 2 do
        local u = (band / 3 + t * 0.003) % 1
        local r = inner + (R - inner) * u
        vg.setStrokeColor(233/255, 141/255, 1.0, 0.10 + flare * 0.16)
        vg.setLineWidth(1.5)
        vg.beginPath()
        vg.arc(0, 0, r, start, finish, false, 18)
        vg.stroke()
      end
      -- 7 crown shards suspended near outer rim
      for shard = 0, 6 do
        local a = start + (shard + 0.5) / 7 * SECTOR
        local r = R - 18
        vg.push()
        vg.rotate(a)
        vg.setFillColor(37/255, 17/255, 46/255, 1)
        vg.beginPath()
        vg.moveTo(r - 20 - charge * 9, 0)
        vg.lineTo(r, -5)
        vg.lineTo(r + 7, 0)
        vg.lineTo(r, 5)
        vg.closePath()
        vg.fill()
        strokeLight(function()
          vg.beginPath()
          vg.moveTo(r - 20 - charge * 9, 0)
          vg.lineTo(r, -5)
          vg.lineTo(r + 7, 0)
          vg.lineTo(r, 5)
          vg.closePath()
          vg.stroke()
        end, "#e79849", "#f4d3a0", 0.9, 0.7 + flare * 0.3)
        vg.pop()
      end
    end)

    vg.pop()
  end
end

local function drawParallax(p, t, charge, flare)
  vg.push()
  vg.rotate(p.angle or 0)
  local R = p.radius or 500
  local W = p.halfWidth or 120
  local span = math_max(1, R - W)
  for _, side in ipairs({ -1, 1 }) do
    vg.push()
    vg.scale(1, side)
    vg.clip(function()
      vg.fillRect(-R, W, R * 2, span)
    end, function()
      G_PARALLAX.x0, G_PARALLAX.y0 = 0, W
      G_PARALLAX.x1, G_PARALLAX.y1 = 0, R
      setStop(G_PARALLAX, 1, 71/255, 236/255, 1.0, 0.15 + charge * 0.13 + flare * 0.25)
      vg.setFillGradient(G_PARALLAX)
      vg.fillRect(-R, W, R * 2, span)
      vg.setFillGradient(nil)

      for i = 0, 15 do
        local x = -R + i * R / 7.5
        local reach = 45 + ((i * 47) % 170)
        vg.setStrokeColor(117/255, 177/255, 1.0, 0.14 + flare * 0.3)
        vg.setLineWidth((i % 3 == 0) and 1.8 or 0.8)
        vg.beginPath()
        vg.moveTo(x - 30, W + reach)
        vg.lineTo(x + 17, W + reach * 0.50)
        vg.lineTo(x - 9, W + 16)
        vg.lineTo(x + 12, W)
        vg.stroke()
        local u = (t * 0.022 + i * 0.317) % 1
        drawStar(x - 9 + u * 21, W + 12 + (1 - u) * reach, 2 + flare * 4, 181/255, 247/255, 1.0, 1)
      end
    end)
    vg.pop()

    strokeLight(function()
      vg.beginPath()
      vg.moveTo(-R, side * W)
      vg.lineTo(R, side * W)
      vg.stroke()
    end, "#377fea", "#bdfbff", 1.5 + flare * 2, 1)

    strokeLight(function()
      vg.beginPath()
      for j = 0, 36 do
        local x = -R + j * (R * 2) / 36
        local y = side * (W + 5 + math_abs(math_sin(j * 2.8 + t * 0.13)) * (3 + charge * 6))
        if j == 0 then vg.moveTo(x, y) else vg.lineTo(x, y) end
      end
      vg.stroke()
    end, "#5c5df0", "#7bd9ff", 0.8 + flare, 1)
  end
  vg.pop()
end

local function drawHorizon(p, t, charge, flare)
  local outward = ((p.step or 0) % 2) ~= 0
  local R = p.radius or 500
  local boundary = p.splitRadius or (R * 0.6)
  local low = outward and 0 or boundary
  local high = outward and boundary or R

  local function fillZone()
    if outward then
      vg.fillCircle(0, 0, boundary, 44)
    else
      -- Split full 360° annulus into 2 simple half-annulus polygons (no holes!)
      buildSectorPath(boundary, R, 0, PI, 24)
      vg.fill()
      buildSectorPath(boundary, R, PI, TAU, 24)
      vg.fill()
    end
  end

  G_HORIZON.r0 = 0
  G_HORIZON.r1 = math_max(1, R)
  setStop(G_HORIZON, 3, 1.0, 88/255, 143/255, 0.2 + charge * 0.17 + flare * 0.2)
  vg.setFillGradient(G_HORIZON)
  fillZone()
  vg.setFillGradient(nil)

  vg.clip(fillZone, function()
    for band = 0, 4 do
      local u = (band / 5 + t * 0.006) % 1
      local r = math_max(1, low + (high - low) * (outward and u or (1 - u)))
      vg.setStrokeColor(235/255, 105/255, 197/255, math_sin(u * PI) * (0.18 + charge * 0.18 + flare * 0.3))
      vg.setLineWidth(1.2 + u * 3)
      vg.strokeCircle(0, 0, r, 36)
    end
    for i = 0, 31 do
      local a = i * TAU / 32 + t * 0.004
      local u = (i * 0.381 + t * 0.009) % 1
      local r = low + (high - low) * (outward and u or (1 - u))
      local tail = math_max(low + 1, math_min(high, r + (outward and -15 or 15)))
      vg.setStrokeColor(1.0, 177/255, 204/255, 0.45)
      vg.setLineWidth(1)
      vg.beginPath()
      vg.moveTo(math_cos(a - 0.02) * tail, math_sin(a - 0.02) * tail)
      vg.lineTo(math_cos(a) * r, math_sin(a) * r)
      vg.stroke()
      drawStar(math_cos(a) * r, math_sin(a) * r, 1.5 + flare * 3, 1.0, 193/255, 228/255, 1)
    end
  end)

  strokeLight(function()
    vg.strokeCircle(0, 0, boundary, 44)
  end, "#da387e", "#ffccdb", 1.8 + flare * 2, 1)

  vg.setStrokeColor(219/255, 146/255, 237/255, 1)
  vg.setLineWidth(1)
  for i = 0, 7 do
    local a = i * TAU / 8 - t * 0.003
    vg.beginPath()
    vg.arc(0, 0, boundary + (outward and -7 or 7), a, a + 0.40, false, 10)
    vg.stroke()
  end
end

local function drawConstellation(p, t, charge, flare)
  local marks = p.marks or {}
  local stepIdx = (p.step or 0) + 1 -- 1-indexed in Lua
  if stepIdx <= #marks then
    vg.setStrokeColor(113/255, 173/255, 219/255, 0.22)
    vg.setLineWidth(1)
    vg.beginPath()
    for i = stepIdx, #marks do
      local m = marks[i]
      if i == stepIdx then vg.moveTo(m.x - p.x, m.y - p.y)
      else vg.lineTo(m.x - p.x, m.y - p.y) end
    end
    vg.stroke()
  end

  for i = #marks, stepIdx, -1 do
    local m = marks[i]
    local isNext = (not p.recording) and (i == stepIdx)
    local firing = isNext and p.active
    local colHex = isNext and "#cd61f5" or "#419fc2"
    local lightHex = firing and "#fff1dc" or (isNext and "#f0b6ff" or "#92d9ed")
    local lr, lg, lb = hexRgb(lightHex)
    local mr = m.radius or 66

    vg.push()
    vg.translate(m.x - p.x, m.y - p.y)
    if not isNext then vg.setAlpha(vg.getAlpha() * 0.52) end

    G_CONSTELLATION.r1 = math_max(1, mr)
    if firing then
      setStop(G_CONSTELLATION, 1, 1.0, 228/255, 245/255, 0.35 + flare * 0.45)
    else
      setStop(G_CONSTELLATION, 1, 4/255, 7/255, 25/255, 0.65)
    end
    if isNext then
      setStop(G_CONSTELLATION, 2, 128/255, 47/255, 179/255, 0.32)
      setStop(G_CONSTELLATION, 4, 211/255, 99/255, 248/255, 0.38)
    else
      setStop(G_CONSTELLATION, 2, 25/255, 55/255, 84/255, 0.30)
      setStop(G_CONSTELLATION, 4, 81/255, 168/255, 194/255, 0.13)
    end
    vg.setFillGradient(G_CONSTELLATION)
    vg.fillCircle(0, 0, mr, 28)
    vg.setFillGradient(nil)

    strokeLight(function()
      vg.strokeCircle(0, 0, mr, 28)
    end, colHex, lightHex, firing and 2.8 or 1.2, 1)

    vg.setStrokeColor(lr, lg, lb, 1)
    vg.setLineWidth(0.8)
    for ring = 0, 1 do
      local rotation = t * 0.012 * (ring == 1 and -1 or 1) + (i - 1)
      local rr = mr * (ring == 1 and 0.72 or 0.90)
      for arc = 0, 2 do
        local a = rotation + arc * TAU / 3
        vg.beginPath()
        vg.arc(0, 0, rr, a, a + 1.25, false, 12)
        vg.stroke()
      end
    end

    if isNext then
      vg.setStrokeColor(233/255, 164/255, 1.0, 0.5)
    else
      vg.setStrokeColor(107/255, 190/255, 215/255, 0.3)
    end
    vg.setLineWidth(1.0)
    vg.beginPath()
    for v = 0, 6 do
      local a = v * TAU / 6 + t * 0.003
      local r = mr * 0.52
      if v == 0 then vg.moveTo(math_cos(a) * r, math_sin(a) * r)
      else vg.lineTo(math_cos(a) * r, math_sin(a) * r) end
    end
    vg.closePath()
    vg.stroke()

    drawStar(0, 0, firing and (14 + flare * 14) or (isNext and (6 + charge * 6) or 4), lr, lg, lb, 1)
    for mote = 0, 5 do
      local a = mote * TAU / 6 - t * 0.01
      local r = mr * (firing and (0.42 + (1 - flare) * 0.5) or 0.79)
      drawStar(math_cos(a) * r, math_sin(a) * r, firing and 4 or 2, lr, lg, lb, 1)
    end

    vg.pop()
  end
end

function M.drawArenaPattern(e, frameCount)
  local p = e.arenaPattern
  if not p or e.phaseCinematic or e.actionState == "PHASE_TRANSITION" or e.actionState == "DEATH_COLLAPSE" then
    return
  end
  local t = p.visualTime or frameCount or 0
  local warn = math_max(1, p.warning or 1)
  local actDur = math_max(1, p.activeDuration or 18)
  local charge = p.recording and 0 or (p.active and 1 or math_min(1, (p.elapsed or 0) / warn))
  local flare = p.active and (math_max(0, 1 - (p.elapsed or 0) / actDur) ^ 0.6) or 0
  local R = p.radius or 500

  vg.push()
  vg.translate((p.x or 0), (p.y or 0))
  vg.setLineDash(nil)
  vg.clip(function()
    vg.fillCircle(0, 0, R, 52)
  end, function()
    if p.skill == "ECLIPSE_SECTORS" then
      drawEclipse(p, t, charge, flare)
    elseif p.skill == "PARALLAX_CORRIDOR" then
      drawParallax(p, t, charge, flare)
    elseif p.skill == "HORIZON_PULSE" then
      drawHorizon(p, t, charge, flare)
    elseif p.skill == "MEMORY_CONSTELLATION" then
      drawConstellation(p, t, charge, flare)
    end
  end)
  vg.pop()
end

-- =========================================================================
-- 2. HEALING ZONES (render.js:576-668)
-- =========================================================================
function M.drawHealingZones(e, frameCount)
  local zones = e.healingZones
  if not zones or #zones == 0 then return end
  local monoFont = theme.font("mono", 9, 700)

  for i = 1, #zones do
    local zone = zones[i]
    local R = zone.radius or 73
    local lifeRatio = math_max(0, (zone.life or 0) / math_max(1, zone.maxLife or 420))
    local zx, zy = zone.x or 0, zone.y or 0

    vg.push()
    vg.translate(zx, zy)

    -- 1. Radial emerald/gold halo on ground
    local pulse = math_sin(frameCount * 0.14 + (i - 1) * 2) * 4
    local gr = math_max(9, R + pulse)
    G_HEAL.r0 = 8
    G_HEAL.r1 = gr
    vg.setFillGradient(G_HEAL)
    vg.fillCircle(0, 0, gr, 32)
    vg.setFillGradient(nil)

    -- 2. Sacred runic border ring (double halo, zero blur)
    vg.setStrokeColor(46/255, 204/255, 113/255, 0.35)
    vg.setLineWidth(zone.playerInside and 5.5 or 4.0)
    vg.strokeCircle(0, 0, R, 36)

    if zone.playerInside then
      vg.setStrokeColor(1, 1, 1, 1)
      vg.setLineWidth(3.0)
    else
      vg.setStrokeColor(46/255, 204/255, 113/255, 0.85)
      vg.setLineWidth(2.2)
    end
    vg.strokeCircle(0, 0, R, 36)

    -- 3. Circular countdown gauge OUTSIDE the green ring (R + 4)
    if lifeRatio > 0.005 then
      vg.setStrokeColor(241/255, 196/255, 15/255, 1)
      vg.setLineWidth(3.2)
      vg.beginPath()
      vg.arc(0, 0, R + 4, -PI * 0.5, -PI * 0.5 + TAU * lifeRatio, false, 36)
      vg.stroke()
    end

    -- 4. 4 orbiting celestial glyphs
    local rot = frameCount * 0.035
    vg.push()
    vg.rotate(rot)
    for g = 0, 3 do
      local ga = g * PI * 0.5
      local gx = math_cos(ga) * (R * 0.65)
      local gy = math_sin(ga) * (R * 0.65)
      if g % 2 == 0 then vg.setFillColor(46/255, 204/255, 113/255, 1)
      else vg.setFillColor(241/255, 196/255, 15/255, 1) end
      vg.fillCircle(gx, gy, 2.5, 10)
    end
    vg.pop()

    -- 5. Sacred healing cross in center
    if zone.playerInside then vg.setFillColor(1, 1, 1, 1)
    else vg.setFillColor(46/255, 204/255, 113/255, 1) end
    local cSize = math_floor(R * 0.26 + 0.5)
    local cThick = 5.5
    vg.fillRect(-cSize * 0.5, -cThick * 0.5, cSize, cThick)
    vg.fillRect(-cThick * 0.5, -cSize * 0.5, cThick, cSize)

    -- 6. 4 ascending sparkles
    for sp = 0, 3 do
      local spP = (frameCount * 0.04 + sp * 0.25) % 1
      local spAng = sp * 1.57
      local spDist = (R * 0.4) * (1 - spP * 0.3)
      local spX = math_cos(spAng) * spDist
      local spY = math_sin(spAng) * spDist - spP * 35
      local spA = math_sin(spP * PI)
      if sp % 2 == 0 then vg.setFillColor(46/255, 204/255, 113/255, spA)
      else vg.setFillColor(241/255, 196/255, 15/255, spA) end
      vg.fillCircle(spX, spY, 2, 8)
    end

    vg.pop()

    -- 7. World-space label drawn via love.graphics (inherits active camera transform!)
    local secondsLeft = string.format("%.1f", math_max(0, (zone.life or 0) / 60))
    local label = i18n.t("match.canvas.heal", { seconds = secondsLeft })
    love.graphics.setFont(monoFont)
    local ly = zy - R - 10 - monoFont:getHeight() * 0.5
    love.graphics.setColor(0, 0, 0, 1)
    love.graphics.printf(label, zx - 110 + 1, ly + 1, 220, "center")
    if zone.playerInside then
      love.graphics.setColor(1, 1, 1, 1)
    else
      love.graphics.setColor(46/255, 204/255, 113/255, 1)
    end
    love.graphics.printf(label, zx - 110, ly, 220, "center")
  end
end

-- =========================================================================
-- 3. HORIZON BARRIER (render.js:2815-2849)
-- =========================================================================
function M.drawHorizonBarrier(e, frameCount)
  if (e.phase or 1) < 2 then return end
  local cx = e.arenaCenterX or e.x or 0
  local cy = e.arenaCenterY or e.y or 0
  local pulseR = (e.arenaRadius or 520) + (e.horizonPulse or 0) * 3

  vg.push()
  vg.translate(cx, cy)

  if e.phase == 3 then
    vg.setStrokeColor(0, 206/255, 201/255, 0.65)
  else
    vg.setStrokeColor(232/255, 67/255, 147/255, 0.65)
  end
  vg.setLineWidth(4)
  vg.strokeCircle(0, 0, pulseR, 56)

  vg.setStrokeColor(1, 1, 1, 0.45)
  vg.setLineWidth(2)
  vg.setLineDash(D_12_10)
  vg.strokeCircle(0, 0, pulseR - 6, 56)
  vg.setLineDash(nil)

  if e.phase == 3 then
    vg.setFillColor(0, 210/255, 211/255, 1)
  else
    vg.setFillColor(232/255, 67/255, 147/255, 1)
  end
  for r = 0, 11 do
    local rAng = (r * TAU / 12) + frameCount * 0.005
    vg.fillRect(math_cos(rAng) * pulseR - 3, math_sin(rAng) * pulseR - 3, 6, 6)
  end

  if (e.barrierContact or 0) > 0.02 then
    local ba = e.barrierContactAngle or 0
    vg.setStrokeColor(1, 1, 1, e.barrierContact * 0.9)
    vg.setLineWidth(4.5)
    vg.beginPath()
    vg.arc(0, 0, pulseR, ba - 0.25, ba + 0.25, false, 12)
    vg.stroke()
  end

  vg.pop()
end

-- =========================================================================
-- 4. INEXORABLE HARVEST (render.js:2258-2399)
-- =========================================================================
function M.drawInexorableHarvest(e, frameCount)
  local H = e.harvestState
  if not H or not H.tiles or #H.tiles == 0 then return end

  local mainCol = H.color or "#00cec9"
  local mr, mg, mb = hexRgb(mainCol)

  for i = 1, #H.tiles do
    local t = H.tiles[i]
    local s = t.size or 100
    local tx, ty = t.x or 0, t.y or 0
    local tcx = t.cx or (tx + s * 0.5)
    local tcy = t.cy or (ty + s * 0.5)
    local st = t.state or "IDLE"

    if st == "IDLE" then
      vg.setStrokeColor(mr, mg, mb, 0.08)
      vg.setLineWidth(1.0)
      vg.strokeRect(tx, ty, s, s)
    elseif st == "WARNING" then
      local p = clamp01(1 - (t.stateTimer or 0) / math_max(1, t.maxTimer or 1))
      local pulse = math_sin(frameCount * 0.3 + (i - 1)) * 0.2 + 0.8

      vg.setFillColor(mr, mg, mb, (0.10 + p * 0.28) * pulse)
      vg.fillRect(tx, ty, s, s)

      vg.setStrokeColor(mr, mg, mb, (0.5 + p * 0.5) * pulse)
      vg.setLineWidth(2.0 + p * 1.5)
      vg.strokeRect(tx + 1, ty + 1, s - 2, s - 2)

      -- 4 ornamental corner brackets
      local cL = s * 0.22
      vg.setStrokeColor(1, 1, 1, 1)
      vg.setLineWidth(1.5)
      vg.beginPath()
      vg.moveTo(tx, ty + cL); vg.lineTo(tx, ty); vg.lineTo(tx + cL, ty)
      vg.moveTo(tx + s - cL, ty); vg.lineTo(tx + s, ty); vg.lineTo(tx + s, ty + cL)
      vg.moveTo(tx, ty + s - cL); vg.lineTo(tx, ty + s); vg.lineTo(tx + cL, ty + s)
      vg.moveTo(tx + s - cL, ty + s); vg.lineTo(tx + s, ty + s); vg.lineTo(tx + s, ty + s - cL)
      vg.stroke()

      -- Rotating central runic seal
      vg.push()
      vg.translate(tcx, tcy)
      vg.rotate(frameCount * 0.04 + p * 2.2)
      local sealR = s * 0.32
      vg.setStrokeColor(mr, mg, mb, 1)
      vg.setLineWidth(1.2)
      vg.strokeCircle(0, 0, sealR, 20)

      vg.beginPath()
      for pt = 0, 3 do
        local pa = pt * PI * 0.5
        local px = math_cos(pa) * (sealR * 0.85)
        local py = math_sin(pa) * (sealR * 0.85)
        if pt == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
      end
      vg.closePath()
      vg.stroke()

      local shrinkR = math_max(2, sealR * (1 - p))
      vg.setStrokeColor(1, 1, 1, 1)
      vg.setLineWidth(1.8)
      vg.strokeCircle(0, 0, shrinkR, 18)

      vg.setFillColor(1, 1, 1, 1)
      vg.fillCircle(0, 0, 2.5 + p * 2, 10)
      vg.pop()
    elseif st == "ACTIVE" then
      local actP = clamp01(1 - (t.stateTimer or 0) / math_max(1, t.maxTimer or 1))
      local alpha = math_max(0, 1 - actP * 0.8)

      vg.setFillColor(1, 1, 1, 0.75 * alpha)
      vg.fillRect(tx, ty, s, s)

      G_LIN3.x0, G_LIN3.y0 = 0, ty + s
      G_LIN3.x1, G_LIN3.y1 = 0, ty - s * 2.5
      G_LIN3.stops[2] = 0.4
      setStop(G_LIN3, 1, mr, mg, mb, 0.85 * alpha)
      setStop(G_LIN3, 2, mr, mg, mb, 0.45 * alpha)
      setStop(G_LIN3, 3, 1, 1, 1, 0)
      vg.setFillGradient(G_LIN3)
      vg.fillRect(tx + s * 0.1, ty - s * 2.5, s * 0.8, s * 3.5)
      vg.setFillGradient(nil)

      vg.setStrokeColor(1, 1, 1, 1)
      vg.setLineWidth(3.0 * alpha)
      vg.beginPath()
      vg.moveTo(tcx, ty); vg.lineTo(tcx, ty + s)
      vg.moveTo(tx, tcy); vg.lineTo(tx + s, tcy)
      vg.stroke()

      vg.setStrokeColor(mr, mg, mb, 1)
      vg.setLineWidth(3.5 * alpha)
      vg.strokeRect(tx, ty, s, s)
    elseif st == "MIASMA" then
      local mP = clamp01((t.stateTimer or 0) / math_max(1, t.maxTimer or 1))
      local alpha = mP * 0.28

      vg.setFillColor(mr, mg, mb, alpha)
      vg.fillRect(tx + 2, ty + 2, s - 4, s - 4)

      vg.push()
      vg.translate(tcx, tcy)
      vg.rotate(frameCount * 0.02 + (i - 1))
      vg.setStrokeColor(mr, mg, mb, alpha * 1.5)
      vg.setLineWidth(1.0)
      vg.beginPath()
      vg.arc(0, 0, s * 0.3, 0, PI * 1.5, false, 14)
      vg.stroke()
      vg.pop()
    end
  end
end

-- =========================================================================
-- 5. THRESHOLD BEAMS & TELEGRAPHS (render.js:2108-2251)
-- =========================================================================
function M.drawThresholdBeamTelegraphs(e, frameCount)
  if e.actionState ~= "WINDUP" or e.currentSkill ~= "THRESHOLD_BEAMS" then return end
  local ph = e.phase or 1
  local count = ph == 3 and 5 or (ph == 2 and 4 or 3)
  local baseAngle = e.aimAngle or 0
  local spread = count >= 5 and 0.44 or (count == 4 and 0.36 or 0.28)
  local progress = clamp01(1 - (e.windupTimer or 0) / math_max(1, e.windupMax or 44))
  local rayLen = e.arenaRadius or 620
  local br, bg, bb = phaseRgb(ph)
  local gr, gg, gb = phaseGlowRgb(ph)
  local R = e.radius or 40

  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  for i = 0, count - 1 do
    local offset = (count == 1) and 0 or (i - (count - 1) * 0.5) * (spread * 2 / (count - 1))
    local ang = baseAngle + offset
    local cosA, sinA = math_cos(ang), math_sin(ang)
    local pulse = math_sin(frameCount * 0.4 + i) * 0.2 + 0.8
    local alpha = (0.25 + progress * 0.65) * pulse

    vg.setStrokeColor(br, bg, bb, alpha * 0.4)
    vg.setLineWidth(math_max(0.5, 10 * progress))
    vg.beginPath()
    vg.moveTo(cosA * R, sinA * R)
    vg.lineTo(cosA * rayLen, sinA * rayLen)
    vg.stroke()

    vg.setStrokeColor(gr, gg, gb, 1)
    vg.setLineWidth(2 + progress * 1.5)
    vg.setLineDash(D_12_8)
    vg.setLineDashOffset(-frameCount * 2.5)
    vg.beginPath()
    vg.moveTo(cosA * R, sinA * R)
    vg.lineTo(cosA * rayLen, sinA * rayLen)
    vg.stroke()
    vg.setLineDash(nil)
    vg.setLineDashOffset(0)

    local tipX = cosA * (R + 30 + progress * 80)
    local tipY = sinA * (R + 30 + progress * 80)
    vg.setFillColor(1, 1, 1, 1)
    vg.fillCircle(tipX, tipY, 2.5 + progress * 2.5, 10)
  end
  vg.pop()
end

function M.drawThresholdBeams(e, frameCount)
  local beams = e.thresholdBeams
  if not beams or #beams == 0 then return end
  for i = 1, #beams do
    local b = beams[i]
    local vx, vy = b.vx or 0, b.vy or 0
    local spd = b.speed or math_sqrt(vx * vx + vy * vy)
    if spd < 0.01 then spd = 3.7 end
    local ang = math_atan2(vy, vx)
    local r = b.radius or 11
    local gr, gg, gb = hexRgb(b.glowColor or "#00cec9")
    local cr, cg, cb = hexRgb(b.color or "#8e44ad")

    -- 1. Ribbon trail
    local trail = b.trail
    if trail and #trail > 1 then
      local tLen = #trail
      for t = 2, tLen do
        local p1, p2 = trail[t - 1], trail[t]
        local frac = t / tLen
        vg.setStrokeColor(gr, gg, gb, frac * 0.65)
        vg.setLineWidth(math_max(1, frac * r * 1.6))
        vg.beginPath()
        vg.moveTo(p1.x, p1.y)
        vg.lineTo(p2.x, p2.y)
        vg.stroke()
      end
    end

    -- 2. Spear head
    vg.push()
    vg.translate(b.x or 0, b.y or 0)
    vg.rotate(ang)

    local haloR = math_max(2, r * 2.0 + math_sin(frameCount * 0.35 + (i - 1) * 2) * 2)
    G_RAD4.x0, G_RAD4.y0, G_RAD4.r0 = 0, 0, 2
    G_RAD4.x1, G_RAD4.y1, G_RAD4.r1 = 0, 0, haloR
    G_RAD4.stops[2], G_RAD4.stops[3] = 0.35, 0.75
    setStop(G_RAD4, 1, 1, 1, 1, 1)
    setStop(G_RAD4, 2, gr, gg, gb, 1)
    setStop(G_RAD4, 3, cr, cg, cb, 1)
    setStop(G_RAD4, 4, 0, 0, 0, 0)
    vg.setFillGradient(G_RAD4)
    vg.fillCircle(0, 0, haloR, 18)
    vg.setFillGradient(nil)

    local beamLen = math_max(r * 2.4, spd * 4.5)
    G_LIN4.x0, G_LIN4.y0 = -beamLen, 0
    G_LIN4.x1, G_LIN4.y1 = r * 1.2, 0
    G_LIN4.stops[2], G_LIN4.stops[3] = 0.35, 0.85
    setStop(G_LIN4, 1, 1, 1, 1, 0)
    setStop(G_LIN4, 2, cr, cg, cb, 1)
    setStop(G_LIN4, 3, gr, gg, gb, 1)
    setStop(G_LIN4, 4, 1, 1, 1, 1)
    vg.setFillGradient(G_LIN4)
    vg.beginPath()
    vg.moveTo(r * 1.2, 0)
    vg.lineTo(-beamLen, -r * 0.7)
    vg.lineTo(-beamLen, r * 0.7)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)

    vg.setFillColor(1, 1, 1, 1)
    vg.fillEllipse(0, 0, r * 0.75, r * 0.45, 0, 14)

    local sparkCount = math_min((b.bounces or 0) + 1, 5)
    for s = 0, sparkCount - 1 do
      local sAng = frameCount * 0.22 + (s * TAU) / sparkCount
      vg.fillRect(math_cos(sAng) * (r * 1.3) - 1.2, math_sin(sAng) * (r * 0.8) - 1.2, 2.4, 2.4)
    end
    vg.pop()
  end
end

-- =========================================================================
-- 6. SOULSLIKE AOE TELEGRAPH (render.js:2456-2544)
-- =========================================================================
function M.drawSoulslikeAoETelegraph(cx, cy, maxRadius, ratio, cr, cg, cb, frameCount, label, tickCount)
  local r = clamp01(ratio)
  local currentR = maxRadius * r
  local isImminent = r >= 0.78
  local pulse = math_sin((frameCount or 0) * (isImminent and 0.45 or 0.18))
  tickCount = tickCount or 16

  vg.push()
  vg.translate(cx, cy)

  vg.setStrokeColor(cr, cg, cb, 0.55 + pulse * 0.25)
  vg.setLineWidth(isImminent and 2.8 or 2.0)
  vg.setLineDash(D_8_6)
  vg.setLineDashOffset(-(frameCount or 0) * 0.8)
  vg.strokeCircle(0, 0, maxRadius, 44)
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)

  vg.setStrokeColor(cr, cg, cb, 0.7 + pulse * 0.2)
  vg.setLineWidth(1.6)
  for i = 0, tickCount - 1 do
    local ang = (i * TAU) / tickCount
    local isCard = (i % math_max(1, math_floor(tickCount / 4)) == 0)
    local tLen = isCard and 10 or 5
    vg.beginPath()
    vg.moveTo(math_cos(ang) * (maxRadius - tLen), math_sin(ang) * (maxRadius - tLen))
    vg.lineTo(math_cos(ang) * (maxRadius + 2), math_sin(ang) * (maxRadius + 2))
    vg.stroke()
  end

  if currentR > 1 then
    G_RAD3.x0, G_RAD3.y0, G_RAD3.r0 = 0, 0, 8
    G_RAD3.x1, G_RAD3.y1, G_RAD3.r1 = 0, 0, math_max(9, maxRadius)
    G_RAD3.stops[2] = 0.75
    setStop(G_RAD3, 1, cr, cg, cb, (isImminent and 0.42 or 0.26) + pulse * 0.08)
    setStop(G_RAD3, 2, cr, cg, cb, isImminent and 0.28 or 0.16)
    setStop(G_RAD3, 3, cr, cg, cb, 0.04)
    vg.setFillGradient(G_RAD3)
    vg.fillCircle(0, 0, currentR, 36)
    vg.setFillGradient(nil)

    if isImminent then vg.setStrokeColor(1, 1, 1, 1)
    else vg.setStrokeColor(cr, cg, cb, 0.95) end
    vg.setLineWidth(isImminent and 3.0 or 2.2)
    vg.strokeCircle(0, 0, currentR, 36)
  end

  if isImminent then
    local strobeA = (math_floor((frameCount or 0) / 4) % 2 == 0) and 0.32 or 0.06
    vg.setFillColor(1, 1, 1, strobeA)
    vg.fillCircle(0, 0, maxRadius, 40)

    local rippleR = maxRadius * (0.75 + (((frameCount or 0) * 0.06) % 0.25))
    vg.setStrokeColor(1, 1, 1, 0.75)
    vg.setLineWidth(1.5)
    vg.strokeCircle(0, 0, rippleR, 36)
  end

  vg.pop()

  if label and r > 0.15 then
    local fnt = theme.font("cinzel", 9, 700)
    love.graphics.setFont(fnt)
    local ly = cy - maxRadius - 12 - fnt:getHeight() * 0.5
    love.graphics.setColor(0, 0, 0, 0.8)
    love.graphics.printf(label, cx - 120 + 1, ly + 1, 240, "center")
    if isImminent then love.graphics.setColor(1, 1, 1, 1)
    else love.graphics.setColor(cr, cg, cb, 0.9) end
    love.graphics.printf(label, cx - 120, ly, 240, "center")
  end
end

-- =========================================================================
-- 7. CYCLONE / SPIRAL TELEGRAPHS & PROJECTILES (render.js:2549-2670)
-- =========================================================================
local function drawCycloneTelegraph(e, frameCount)
  if e.actionState ~= "WINDUP" or e.currentSkill ~= "ABYSSAL_CYCLONE" then return end
  local p = clamp01(1 - (e.windupTimer or 0) / math_max(1, e.windupMax or 38))
  local len = 340 * p
  local pr, pg, pb = phaseRgb(e.phase or 1)
  local halfW = 48

  vg.push()
  vg.translate(e.x or 0, e.y or 0)
  vg.rotate(e.cycloneAngle or 0)

  vg.setFillColor(pr, pg, pb, 0.12 + p * 0.22)
  vg.fillRect(0, -halfW, len, halfW * 2)

  vg.setStrokeColor(1, 1, 1, 1)
  vg.setLineWidth(1.6)
  vg.setLineDash(D_10_8)
  vg.setLineDashOffset(-frameCount * 3)
  vg.beginPath()
  vg.moveTo(0, -halfW); vg.lineTo(len, -halfW)
  vg.moveTo(0, halfW); vg.lineTo(len, halfW)
  vg.stroke()
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)

  vg.setFillColor(pr, pg, pb, 1)
  vg.beginPath()
  vg.moveTo(len + 25, 0)
  vg.lineTo(len, -halfW * 1.2)
  vg.lineTo(len, halfW * 1.2)
  vg.closePath()
  vg.fill()
  vg.pop()
end

local function drawSpiralStreamTelegraph(e, frameCount)
  if e.actionState ~= "WINDUP" or e.currentSkill ~= "FOUR_COIL_SPIRAL" then return end
  local p = clamp01(1 - (e.windupTimer or 0) / math_max(1, e.windupMax or 44))
  local pr, pg, pb = phaseRgb(e.phase or 1)
  local maxR = math_max(50, (e.arenaRadius or 620) - 18)
  local acx = e.arenaCenterX or e.x or 0
  local acy = e.arenaCenterY or e.y or 0

  vg.push()
  vg.translate(acx, acy)

  local centerPulse = 20 + math_sin(frameCount * 0.25) * 6
  G_RAD3.x0, G_RAD3.y0, G_RAD3.r0 = 0, 0, 0
  G_RAD3.x1, G_RAD3.y1, G_RAD3.r1 = 0, 0, centerPulse * 2.2
  G_RAD3.stops[2] = 0.4
  setStop(G_RAD3, 1, 1, 1, 1, 0.5 * p)
  setStop(G_RAD3, 2, pr, pg, pb, 0.35 * p)
  setStop(G_RAD3, 3, pr, pg, pb, 0)
  vg.setFillGradient(G_RAD3)
  vg.fillCircle(0, 0, centerPulse * 2.2, 24)
  vg.setFillGradient(nil)

  local totalCoils = 4
  local drawAngleMax = totalCoils * TAU * p
  local baseAngle = e.spiralBaseAngle or 0

  vg.setStrokeColor(pr, pg, pb, 0.35 + p * 0.45)
  vg.setLineWidth(2.4)
  vg.setLineDash(D_8_6)
  vg.setLineDashOffset(-frameCount * 2.5)
  vg.beginPath()
  local steps = 100
  for s = 0, steps do
    local frac = s / steps
    local ang = baseAngle + frac * drawAngleMax
    local r = frac * maxR * p
    if s == 0 then vg.moveTo(math_cos(ang) * r, math_sin(ang) * r)
    else vg.lineTo(math_cos(ang) * r, math_sin(ang) * r) end
  end
  vg.stroke()

  vg.setStrokeColor(1, 1, 1, 0.18 + p * 0.22)
  vg.setLineWidth(1.0)
  vg.setLineDash(D_4_10)
  vg.setLineDashOffset(0)
  for c = 1, totalCoils do
    vg.strokeCircle(0, 0, (c / totalCoils) * maxR * p, 36)
  end
  vg.setLineDash(nil)
  vg.pop()
end

function M.drawSpiralProjectiles(e, frameCount)
  local blades = e.spiralBlades
  if not blades or #blades == 0 then return end
  for i = 1, #blades do
    local b = blades[i]
    vg.push()
    vg.translate(b.x or 0, b.y or 0)
    hazardsRenderer.drawAbyssalBolt(math_atan2(b.vy or 0, b.vx or 0), b.radius or 5.5)
    vg.pop()
  end
end

-- =========================================================================
-- 8. WINDUP & CASTING SKILLS (render.js:2875-3543, 3775-3836)
-- =========================================================================
function M.drawWindupsAndCasting(e, frameCount)
  local ex, ey = e.x or 0, e.y or 0
  local R = e.radius or 40
  local ph = e.phase or 1
  local st = e.actionState
  local isWindup = (st == "WINDUP")
  local isCasting = (st == "CASTING")
  local sk = e.currentSkill

  drawCycloneTelegraph(e, frameCount)
  drawSpiralStreamTelegraph(e, frameCount)

  -- P3 Singularity Charging Pulse
  if ph == 3 and e.isSingularityChargingPulse then
    M.drawSoulslikeAoETelegraph(ex, ey, (e.arenaRadius or 380) * 0.68, e.singularityChargeRatio or 0, 0, 206/255, 201/255, frameCount, "PULSO DE SINGULARIDADE", 16)
  end

  -- VOID_CRUCIFIX WINDUP
  if isWindup and sk == "VOID_CRUCIFIX" then
    local ratio = clamp01(1 - (e.windupTimer or 0) / math_max(1, e.windupMax or 50))
    local beamAngle = e.beamAngle or 0
    local isImminent = (e.windupTimer or 99) <= 14
    local strobe = isImminent and math_sin(frameCount * 0.6) > 0
    local isP3 = (ph == 3)
    local br, bg, bb = isP3 and 0 or 232/255, isP3 and 206/255 or 67/255, isP3 and 201/255 or 147/255

    vg.push()
    vg.translate(ex, ey)
    local chargeR = 12 + ratio * 24
    G_RAD3.x0, G_RAD3.y0, G_RAD3.r0 = 0, 0, 4
    G_RAD3.x1, G_RAD3.y1, G_RAD3.r1 = 0, 0, math_max(5, chargeR)
    G_RAD3.stops[2] = 0.4
    setStop(G_RAD3, 1, 1, 1, 1, 1)
    setStop(G_RAD3, 2, br, bg, bb, 0.8)
    setStop(G_RAD3, 3, 0, 0, 0, 0)
    vg.setFillGradient(G_RAD3)
    vg.fillCircle(0, 0, chargeR, 20)
    vg.setFillGradient(nil)

    for arm = 0, 3 do
      local rayAng = beamAngle + arm * PI * 0.5
      local cosA, sinA = math_cos(rayAng), math_sin(rayAng)
      local perpX, perpY = -sinA, cosA
      local len = 1300
      local halfW = 20 * ratio

      vg.setFillColor(br, bg, bb, strobe and 0.22 or 0.08)
      vg.beginPath()
      vg.moveTo(perpX * halfW, perpY * halfW)
      vg.lineTo(cosA * len + perpX * halfW, sinA * len + perpY * halfW)
      vg.lineTo(cosA * len - perpX * halfW, sinA * len - perpY * halfW)
      vg.lineTo(-perpX * halfW, -perpY * halfW)
      vg.closePath()
      vg.fill()

      if strobe then vg.setStrokeColor(1, 1, 1, 1) else vg.setStrokeColor(br, bg, bb, 0.8) end
      vg.setLineWidth(strobe and 3.0 or 1.8)
      vg.setLineDash(D_14_7)
      vg.setLineDashOffset(-frameCount * 2.0)
      vg.beginPath()
      vg.moveTo(0, 0)
      vg.lineTo(cosA * len, sinA * len)
      vg.stroke()
      vg.setLineDash(nil)
      vg.setLineDashOffset(0)
    end
    vg.pop()
  end

  -- VOID_CRUCIFIX CASTING (uses e.beamAngle — 0° horizontal/vertical!)
  if isCasting and sk == "VOID_CRUCIFIX" then
    local len = 1300
    local isP3 = (ph == 3)
    local pr, pg, pb = isP3 and 0 or 232/255, isP3 and 206/255 or 67/255, isP3 and 201/255 or 147/255
    local sr, sg, sb = isP3 and 129/255 or 224/255, isP3 and 236/255 or 86/255, isP3 and 236/255 or 253/255
    local ar, ag, ab = isP3 and 129/255 or 253/255, isP3 and 236/255 or 121/255, isP3 and 236/255 or 168/255
    local beamAngle = e.beamAngle or 0

    vg.push()
    vg.translate(ex, ey)
    for arm = 0, 3 do
      local rayAng = beamAngle + arm * PI * 0.5
      local cosA, sinA = math_cos(rayAng), math_sin(rayAng)
      local perpX, perpY = -sinA, cosA

      -- 1. Atmospheric ionization halo
      local haloW = 42 + math_sin(frameCount * 0.35 + arm * 1.5) * 4
      vg.setStrokeColor(pr, pg, pb, 0.24 + math_sin(frameCount * 0.2 + arm) * 0.06)
      vg.setLineWidth(haloW)
      vg.beginPath()
      vg.moveTo(0, 0); vg.lineTo(cosA * len, sinA * len)
      vg.stroke()

      -- 2. Mid plasma sheath
      local plasmaW = 20 + math_sin(frameCount * 0.5 + arm) * 3
      vg.setStrokeColor(sr, sg, sb, 0.65)
      vg.setLineWidth(plasmaW)
      vg.beginPath()
      vg.moveTo(0, 0); vg.lineTo(cosA * len, sinA * len)
      vg.stroke()

      -- 3. Double plasma helix
      local segs = 22
      vg.setStrokeColor(sr, sg, sb, 0.85)
      vg.setLineWidth(2.4)
      vg.beginPath()
      for s = 0, segs do
        local d = (s / segs) * len
        local wave = math_sin(d * 0.032 - frameCount * 0.35 + arm) * 10
        local wx = cosA * d + perpX * wave
        local wy = sinA * d + perpY * wave
        if s == 0 then vg.moveTo(wx, wy) else vg.lineTo(wx, wy) end
      end
      vg.stroke()

      vg.setStrokeColor(pr, pg, pb, 0.75)
      vg.setLineWidth(1.8)
      vg.beginPath()
      for s = 0, segs do
        local d = (s / segs) * len
        local wave = -math_sin(d * 0.032 - frameCount * 0.35 + arm) * 10
        local wx = cosA * d + perpX * wave
        local wy = sinA * d + perpY * wave
        if s == 0 then vg.moveTo(wx, wy) else vg.lineTo(wx, wy) end
      end
      vg.stroke()

      -- 4. Superheated white core
      vg.setStrokeColor(1, 1, 1, 1)
      vg.setLineWidth(5.5)
      vg.beginPath()
      vg.moveTo(0, 0); vg.lineTo(cosA * len, sinA * len)
      vg.stroke()

      -- 5. High-speed pulse nodes
      for n = 0, 3 do
        local nodeProg = (frameCount * 0.05 + n * 0.25 + arm * 0.07) % 1.0
        local nDist = nodeProg * len
        local nx, ny = cosA * nDist, sinA * nDist
        vg.setStrokeColor(1, 1, 1, 1)
        vg.setLineWidth(8.5)
        vg.beginPath()
        vg.moveTo(nx, ny); vg.lineTo(nx + cosA * 42, ny + sinA * 42)
        vg.stroke()
      end

      -- 6. Transverse electrical arc
      local arcSeed = math_floor(frameCount * 0.35) + arm * 5
      if arcSeed % 2 == 0 then
        local arcDist = ((arcSeed * 179) % (len - 250)) + 80
        local arcSide = (arcSeed % 4 > 1) and 1 or -1
        local abx, aby = cosA * arcDist, sinA * arcDist
        local arcLen = 16 + (arcSeed % 14)
        vg.setStrokeColor(ar, ag, ab, 1)
        vg.setLineWidth(1.6)
        vg.beginPath()
        vg.moveTo(abx, aby)
        vg.lineTo(abx + perpX * (arcSide * arcLen * 0.6) + cosA * 8, aby + perpY * (arcSide * arcLen * 0.6) + sinA * 8)
        vg.lineTo(abx + perpX * (arcSide * arcLen), aby + perpY * (arcSide * arcLen))
        vg.stroke()
      end
    end

    -- 7. Central emitter flare
    local emitR = 36 + math_sin(frameCount * 0.4) * 6
    G_RAD4.x0, G_RAD4.y0, G_RAD4.r0 = 0, 0, 4
    G_RAD4.x1, G_RAD4.y1, G_RAD4.r1 = 0, 0, math_max(5, emitR)
    G_RAD4.stops[2], G_RAD4.stops[3] = 0.35, 0.70
    setStop(G_RAD4, 1, 1, 1, 1, 1)
    setStop(G_RAD4, 2, pr, pg, pb, 0.95)
    setStop(G_RAD4, 3, sr, sg, sb, 0.6)
    setStop(G_RAD4, 4, 0, 0, 0, 0)
    vg.setFillGradient(G_RAD4)
    vg.fillCircle(0, 0, emitR, 22)
    vg.setFillGradient(nil)

    -- 8. Inversion flash
    if (e.inversionFlashTimer or 0) > 0 then
      local invR_ratio = 1 - (e.inversionFlashTimer / 18)
      local invR = 20 + invR_ratio * 160
      local invA = math_max(0, 1 - invR_ratio)
      vg.setStrokeColor(1, 1, 1, invA)
      vg.setLineWidth(4.0)
      vg.strokeCircle(0, 0, invR, 36)
      vg.setStrokeColor(1, 118/255, 117/255, invA * 0.8)
      vg.setLineWidth(2.5)
      vg.strokeCircle(0, 0, math_max(1, invR - 8), 32)
    end
    vg.pop()
  end

  -- DIMENSIONAL_CLEAVE WINDUP
  if isWindup and sk == "DIMENSIONAL_CLEAVE" then
    local isLocked = e.cleaveLocked
    local isP3 = (ph == 3)
    local baseAng = e.cleaveAngle or 0
    local ratio = clamp01(1 - (e.windupTimer or 0) / math_max(1, e.windupMax or 48))
    local isImminent = (e.windupTimer or 99) <= 10
    local strobe = isImminent and math_sin(frameCount * 0.7) > 0
    local beamLen = 1500
    local sideSpread = isP3 and math_min(0.28, math_max(0.05, ratio * 0.7) * 0.28) or 0
    local angles = isP3 and { baseAng, baseAng - sideSpread, baseAng + sideSpread } or { baseAng }

    vg.push()
    vg.translate(ex, ey)

    if isP3 and ratio > 0.25 then
      for bridge = 1, 5 do
        local bDist = bridge * 220
        local cx, cy = math_cos(baseAng) * bDist, math_sin(baseAng) * bDist
        for _, s in ipairs({ -sideSpread, sideSpread }) do
          local sx, sy = math_cos(baseAng + s) * bDist, math_sin(baseAng + s) * bDist
          if math_sin(frameCount * 0.35 + bridge) > 0.15 then
            vg.setStrokeColor(0, 206/255, 201/255, 0.45 * ratio)
            vg.setLineWidth(1.3)
            vg.beginPath()
            vg.moveTo(cx, cy)
            vg.lineTo((cx + sx) * 0.5 + math_sin(bridge * 2.1) * 14, (cy + sy) * 0.5 + math_cos(bridge * 2.1) * 14)
            vg.lineTo(sx, sy)
            vg.stroke()
          end
        end
      end
    end

    for l = 1, #angles do
      local ang = angles[l]
      local cosA, sinA = math_cos(ang), math_sin(ang)
      local perpX, perpY = -sinA, cosA
      local isMain = (l == 1)
      local halfVW = (isMain and (isP3 and 35 or 54) or 23) * math_min(1, ratio * 1.5)
      if halfVW > 2 then
        if isLocked then
          vg.setFillColor(232/255, 67/255, 147/255, strobe and 0.28 or 0.14)
        elseif isP3 then
          vg.setFillColor(0, 206/255, 201/255, isMain and (0.05 + ratio * 0.09) or (0.03 + ratio * 0.06))
        else
          vg.setFillColor(232/255, 67/255, 147/255, 0.04 + ratio * 0.08)
        end
        vg.beginPath()
        vg.moveTo(perpX * halfVW, perpY * halfVW)
        vg.lineTo(cosA * beamLen + perpX * halfVW, sinA * beamLen + perpY * halfVW)
        vg.lineTo(cosA * beamLen - perpX * halfVW, sinA * beamLen - perpY * halfVW)
        vg.lineTo(-perpX * halfVW, -perpY * halfVW)
        vg.closePath()
        vg.fill()
      end

      if isLocked then
        if isMain then
          if strobe then vg.setStrokeColor(1, 1, 1, 1)
          elseif isP3 then vg.setStrokeColor(0, 206/255, 201/255, 1)
          else vg.setStrokeColor(232/255, 67/255, 147/255, 1) end
        else
          vg.setStrokeColor(232/255, 67/255, 147/255, 0.85)
        end
      else
        if isMain then
          if isP3 then vg.setStrokeColor(0, 206/255, 201/255, 0.9)
          else vg.setStrokeColor(232/255, 67/255, 147/255, 0.9) end
        else
          vg.setStrokeColor(0, 206/255, 201/255, 0.55)
        end
      end
      vg.setLineWidth(isLocked and (isMain and 3.5 or 2.0) or (isMain and 2.4 or 1.5))
      vg.setLineDash(isLocked and D_14_5 or D_8_6)
      vg.setLineDashOffset(-frameCount * 2.8)
      vg.beginPath()
      vg.moveTo(0, 0); vg.lineTo(cosA * beamLen, sinA * beamLen)
      vg.stroke()
      vg.setLineDash(nil)
      vg.setLineDashOffset(0)

      if isMain or isP3 then
        local nc = isMain and 5 or 3
        for n = 0, nc - 1 do
          local nP = (frameCount * 0.045 + n * 0.2 + (l - 1) * 0.1) % 1.0
          local nD = (1 - nP) * beamLen * 0.75
          local nA = math_sin(nP * PI) * 0.85
          local nS = (isMain and 3.8 or 2.6) + (1 - nP) * 2.5
          if isP3 then vg.setFillColor(0, 206/255, 201/255, nA)
          else vg.setFillColor(232/255, 67/255, 147/255, nA) end
          vg.fillCircle(cosA * nD, sinA * nD, nS, 10)
        end
      end
    end

    local chargeR = 14 + ratio * 30 + math_sin(frameCount * 0.45) * 5
    G_RAD4.x0, G_RAD4.y0, G_RAD4.r0 = 0, 0, 3
    G_RAD4.x1, G_RAD4.y1, G_RAD4.r1 = 0, 0, math_max(4, chargeR)
    G_RAD4.stops[2], G_RAD4.stops[3] = 0.3, 0.7
    setStop(G_RAD4, 1, 1, 1, 1, 1)
    if isP3 then
      setStop(G_RAD4, 2, 0, 206/255, 201/255, 0.95)
      setStop(G_RAD4, 3, 129/255, 236/255, 236/255, 0.55)
    else
      setStop(G_RAD4, 2, 232/255, 67/255, 147/255, 0.95)
      setStop(G_RAD4, 3, 142/255, 68/255, 173/255, 0.50)
    end
    setStop(G_RAD4, 4, 0, 0, 0, 0)
    vg.setFillGradient(G_RAD4)
    vg.fillCircle(0, 0, chargeR, 20)
    vg.setFillGradient(nil)

    if isP3 then
      vg.setFillColor(1, 1, 1, 1)
      for l = 1, #angles do
        vg.fillCircle(math_cos(angles[l]) * chargeR * 0.75, math_sin(angles[l]) * chargeR * 0.75, 3.5, 10)
      end
    end
    if ratio > 0.45 then
      vg.setStrokeColor(1, 1, 1, (ratio - 0.45) * 2 * 0.9)
      vg.setLineWidth(2.8)
      vg.beginPath()
      vg.arc(0, 0, chargeR + 6, baseAng - (isP3 and 0.55 or 0.35), baseAng + (isP3 and 0.55 or 0.35), false, 14)
      vg.stroke()
    end
    vg.pop()
  end

  -- SINGULARITY_IMPLOSION WINDUP (3 Acts)
  if isWindup and sk == "SINGULARITY_IMPLOSION" then
    local ix, iy = e.implosionX or ex, e.implosionY or ey
    local IR = e.implosionMaxRadius or 175
    local elapsed = (e.windupMax or 101) - (e.windupTimer or 0)
    local isReleased = e.implosionReleased
    local isLocked = e.implosionLocked

    vg.push()
    vg.translate(ix, iy)

    if isReleased then
      local flashA = 0.28 + math_sin(frameCount * 0.4) * 0.12
      G_RAD4.x0, G_RAD4.y0, G_RAD4.r0 = 0, 0, 10
      G_RAD4.x1, G_RAD4.y1, G_RAD4.r1 = 0, 0, IR
      G_RAD4.stops[2], G_RAD4.stops[3] = 0.45, 0.85
      setStop(G_RAD4, 1, 5/255, 2/255, 12/255, 0.85)
      setStop(G_RAD4, 2, 224/255, 86/255, 253/255, flashA)
      setStop(G_RAD4, 3, 0, 206/255, 201/255, flashA * 0.7)
      setStop(G_RAD4, 4, 0, 0, 0, 0)
      vg.setFillGradient(G_RAD4)
    elseif isLocked then
      G_RAD4.x0, G_RAD4.y0, G_RAD4.r0 = 0, 0, 10
      G_RAD4.x1, G_RAD4.y1, G_RAD4.r1 = 0, 0, IR
      G_RAD4.stops[2], G_RAD4.stops[3] = 0.50, 0.90
      setStop(G_RAD4, 1, 5/255, 2/255, 12/255, 0.80)
      setStop(G_RAD4, 2, 142/255, 68/255, 173/255, 0.32)
      setStop(G_RAD4, 3, 0, 206/255, 201/255, 0.12)
      setStop(G_RAD4, 4, 0, 0, 0, 0)
      vg.setFillGradient(G_RAD4)
    else
      G_RAD3.x0, G_RAD3.y0, G_RAD3.r0 = 0, 0, 10
      G_RAD3.x1, G_RAD3.y1, G_RAD3.r1 = 0, 0, IR
      G_RAD3.stops[2] = 0.60
      setStop(G_RAD3, 1, 5/255, 2/255, 12/255, 0.65)
      setStop(G_RAD3, 2, 142/255, 68/255, 173/255, 0.18)
      setStop(G_RAD3, 3, 0, 0, 0, 0)
      vg.setFillGradient(G_RAD3)
    end
    vg.fillCircle(0, 0, IR, 40)
    vg.setFillGradient(nil)

    if isReleased then
      if math_sin(frameCount * 0.5) > 0 then vg.setStrokeColor(1, 1, 1, 1)
      else vg.setStrokeColor(0, 206/255, 201/255, 1) end
      vg.setLineWidth(3.5)
      vg.strokeCircle(0, 0, IR, 40)
      vg.setStrokeColor(232/255, 67/255, 147/255, 0.85)
      vg.setLineWidth(1.5)
      vg.setLineDash(D_8_6)
      vg.strokeCircle(0, 0, IR + 4, 40)
      vg.setLineDash(nil)
    elseif isLocked then
      vg.setStrokeColor(224/255, 86/255, 253/255, 0.85)
      vg.setLineWidth(2.5)
      vg.strokeCircle(0, 0, IR, 40)
      vg.setFillColor(0, 206/255, 201/255, 1)
      for rn = 0, 5 do
        local rA = rn * TAU / 6 + frameCount * 0.03
        vg.fillCircle(math_cos(rA) * IR, math_sin(rA) * IR, 3.5, 10)
      end
    else
      vg.setStrokeColor(142/255, 68/255, 173/255, 0.65)
      vg.setLineWidth(2.0)
      vg.setLineDash(D_6_6)
      vg.strokeCircle(0, 0, IR, 40)
      vg.setLineDash(nil)
    end

    if (e.implosionSnapRing or 0) > 0 then
      local sr = e.implosionSnapRing
      local sA = math_max(0, 1 - sr / (IR * 1.5))
      vg.setStrokeColor(1, 1, 1, sA)
      vg.setLineWidth(3.0)
      vg.strokeCircle(0, 0, sr, 40)
      vg.setStrokeColor(0, 206/255, 201/255, sA * 0.7)
      vg.setLineWidth(1.5)
      vg.strokeCircle(0, 0, math_max(1, sr - 8), 36)
    end

    -- 3 spiral accretion arms
    local spinSpd = isReleased and 0.14 or (isLocked and 0.08 or 0.04)
    for a = 0, 2 do
      local baseA = a * TAU / 3 + frameCount * spinSpd
      if a % 2 == 0 then vg.setStrokeColor(0, 206/255, 201/255, isReleased and 0.75 or 0.5)
      else vg.setStrokeColor(224/255, 86/255, 253/255, isReleased and 0.75 or 0.5) end
      vg.setLineWidth(isReleased and 2.2 or 1.6)
      vg.beginPath()
      for s = 0, 20 do
        local t = s / 20
        local d = 16 + (IR - 16) * t
        local sa = baseA + (1 - t) * 2.6
        if s == 0 then vg.moveTo(math_cos(sa) * d, math_sin(sa) * d)
        else vg.lineTo(math_cos(sa) * d, math_sin(sa) * d) end
      end
      vg.stroke()
    end

    if not isReleased then
      for p = 0, 7 do
        local pP = ((frameCount * 2.4 + p * 32) % IR) / IR
        local pD = IR * (1 - pP)
        local pA = p * 2.399 + pP * 3.0 + frameCount * 0.04
        if p % 2 == 0 then vg.setFillColor(129/255, 236/255, 236/255, 1)
        else vg.setFillColor(224/255, 86/255, 253/255, 1) end
        vg.fillCircle(math_cos(pA) * pD, math_sin(pA) * pD, 1.8 + (1 - pP) * 1.2, 8)
      end
    end

    local coreR, cjx, cjy = 16 + math_sin(frameCount * 0.15) * 2, 0, 0
    if isReleased then
      local cp = clamp01((elapsed - 70) / 65)
      coreR = math_max(4, 18 * (1 - cp * 0.8))
      cjx = (math_sin(frameCount * 1.9) + math_cos(frameCount * 2.7)) * 2.2
      cjy = (math_cos(frameCount * 2.1) + math_sin(frameCount * 1.7)) * 2.2
    end
    G_RAD3.x0, G_RAD3.y0, G_RAD3.r0 = cjx, cjy, coreR * 0.8
    G_RAD3.x1, G_RAD3.y1, G_RAD3.r1 = cjx, cjy, math_max(coreR + 1, coreR * 1.9)
    G_RAD3.stops[2] = 0.30
    setStop(G_RAD3, 1, 1, 1, 1, 1)
    if isReleased then setStop(G_RAD3, 2, 224/255, 86/255, 253/255, 1)
    else setStop(G_RAD3, 2, 0, 206/255, 201/255, 1) end
    setStop(G_RAD3, 3, 0, 0, 0, 0)
    vg.setFillGradient(G_RAD3)
    vg.fillCircle(cjx, cjy, coreR * 1.9, 20)
    vg.setFillGradient(nil)

    vg.setFillColor(5/255, 2/255, 10/255, 1)
    vg.fillCircle(cjx, cjy, coreR, 18)
    if isReleased then vg.setStrokeColor(1, 1, 1, 1)
    else vg.setStrokeColor(129/255, 236/255, 236/255, 1) end
    vg.setLineWidth(isReleased and 2.5 or 1.8)
    vg.strokeCircle(cjx, cjy, coreR, 18)

    vg.pop()
  end

  -- WARP_AIM
  if st == "WARP_AIM" then
    local tx, ty = e.warpTargetX or ex, e.warpTargetY or ey
    local ratio = clamp01(1 - (e.windupTimer or 0) / math_max(1, e.windupMax or 42))
    local warpR = e.warpTelegraphRadius or 150
    M.drawSoulslikeAoETelegraph(tx, ty, warpR, ratio, 232/255, 67/255, 147/255, frameCount, "COLAPSO DE TELEPORTE", 16)
    if e.warpLanded and (e.warpImpactTimer or 0) > 0 then
      vg.setFillColor(1, 1, 1, 0.40 * (e.warpImpactTimer / 14))
      vg.fillCircle(tx, ty, warpR, 36)
    end
  end

  -- RELATIVISTIC_SALVO
  if isWindup and sk == "RELATIVISTIC_SALVO" then
    local ratio = clamp01(1 - (e.windupTimer or 0) / math_max(1, e.windupMax or 1))
    local sAng = e.salvoSpiralAngle or 0
    local chargeR = math_max(12, R * 1.8 * (1 - ratio))
    vg.push()
    vg.translate(ex, ey)
    vg.setStrokeColor(0, 206/255, 201/255, 0.8)
    vg.setLineWidth(2.4)
    vg.setLineDash(D_8_6)
    vg.strokeCircle(0, 0, chargeR, 28)
    vg.setLineDash(nil)
    vg.setStrokeColor(0, 206/255, 201/255, 0.35 + ratio * 0.5)
    vg.setLineWidth(2.0)
    vg.beginPath()
    vg.moveTo(0, 0); vg.lineTo(math_cos(sAng) * 450, math_sin(sAng) * 450)
    vg.stroke()
    for n = 0, 4 do
      local nA = sAng + n * TAU / 5 + frameCount * 0.12
      if n % 2 == 0 then vg.setFillColor(0, 206/255, 201/255, 1)
      else vg.setFillColor(232/255, 67/255, 147/255, 1) end
      vg.fillCircle(math_cos(nA) * chargeR * 0.85, math_sin(nA) * chargeR * 0.85, 3.5, 10)
    end
    vg.pop()
  elseif isCasting and sk == "RELATIVISTIC_SALVO" then
    local sAng = e.salvoSpiralAngle or 0
    vg.setFillColor(0, 206/255, 201/255, 0.7)
    vg.fillCircle(ex + math_cos(sAng) * R * 0.85, ey + math_sin(sAng) * R * 0.85, 12 + math_sin(frameCount * 0.4) * 6, 16)
  end

  -- ABYSSAL_RIFTS
  if isWindup and sk == "ABYSSAL_RIFTS" then
    local ratio = clamp01(1 - (e.windupTimer or 0) / math_max(1, e.windupMax or 1))
    local gR = R * (1.2 + ratio * 0.8)
    vg.push()
    vg.translate(ex, ey)
    vg.setStrokeColor(232/255, 67/255, 147/255, 0.4 + ratio * 0.55)
    vg.setLineWidth(2.2)
    vg.setLineDash(D_10_8)
    vg.strokeEllipse(0, R * 0.9, gR, gR * 0.45, frameCount * 0.05, 32)
    vg.setLineDash(nil)
    vg.setLineWidth(1.6)
    for f = 0, 5 do
      local fA = f * TAU / 6 + frameCount * 0.02
      if f % 2 == 0 then vg.setStrokeColor(0, 206/255, 201/255, 1)
      else vg.setStrokeColor(232/255, 67/255, 147/255, 1) end
      vg.beginPath()
      vg.moveTo(0, R * 0.9)
      vg.lineTo(math_cos(fA) * gR * 0.9, R * 0.9 + math_sin(fA) * gR * 0.405)
      vg.stroke()
    end
    vg.pop()
  end

  -- ASTRAL_BARRAGE
  if isWindup and sk == "ASTRAL_BARRAGE" then
    local ratio = clamp01(1 - (e.windupTimer or 0) / math_max(1, e.windupMax or 1))
    local beamW = 16 + ratio * 20
    local beamH = 380
    vg.push()
    vg.translate(ex, ey)
    G_LIN3.x0, G_LIN3.y0 = 0, 0
    G_LIN3.x1, G_LIN3.y1 = 0, -beamH
    G_LIN3.stops[2] = 0.5
    setStop(G_LIN3, 1, 0, 206/255, 201/255, 0.9)
    setStop(G_LIN3, 2, 232/255, 67/255, 147/255, 0.65)
    setStop(G_LIN3, 3, 1, 1, 1, 0)
    vg.setFillGradient(G_LIN3)
    vg.fillRect(-beamW * 0.5, -beamH, beamW, beamH)
    vg.setFillGradient(nil)
    vg.setFillColor(1, 1, 1, 1)
    vg.fillRect(-2, -beamH, 4, beamH)
    vg.setStrokeColor(1, 1, 1, 1)
    vg.setLineWidth(2.0)
    vg.strokeEllipse(0, -beamH * ratio, 28, 9, 0, 24)
    vg.pop()
  end
end

-- =========================================================================
-- 9. SUPERNOVA ORBS & SINGULARITY ORBS
-- =========================================================================
function M.drawSupernovaOrbs(e, frameCount)
  local orbs = e.supernovaOrbs
  if not orbs or #orbs == 0 then return end
  local ex, ey = e.x or 0, e.y or 0
  local dangerR = e.supernovaDangerRadius or 220
  local ratio = clamp01(1 - (e.windupTimer or 0) / math_max(1, e.windupMax or 58))
  M.drawSoulslikeAoETelegraph(ex, ey, dangerR, ratio, 224/255, 86/255, 253/255, frameCount, "SUPERNOVA CÓSMICA", 18)

  local orbRot = frameCount * 0.03
  local n = #orbs
  vg.push()
  vg.translate(ex, ey)

  vg.setStrokeColor(224/255, 86/255, 253/255, 0.55)
  vg.setLineWidth(1.8)
  vg.beginPath()
  for o = 1, n do
    local oA = (orbs[o].baseAngle or 0) + orbRot
    local ox, oy = math_cos(oA) * (orbs[o].dist or dangerR), math_sin(oA) * (orbs[o].dist or dangerR)
    if o == 1 then vg.moveTo(ox, oy) else vg.lineTo(ox, oy) end
  end
  vg.closePath()
  vg.stroke()

  vg.setStrokeColor(0, 206/255, 201/255, 0.35)
  vg.setLineWidth(1.2)
  for o = 1, n do
    local oA = (orbs[o].baseAngle or 0) + orbRot
    local ox, oy = math_cos(oA) * (orbs[o].dist or dangerR), math_sin(oA) * (orbs[o].dist or dangerR)
    vg.beginPath()
    vg.moveTo(0, 0); vg.lineTo(ox, oy)
    vg.stroke()
  end

  for o = 1, n do
    local oA = (orbs[o].baseAngle or 0) + orbRot
    local ox, oy = math_cos(oA) * (orbs[o].dist or dangerR), math_sin(oA) * (orbs[o].dist or dangerR)
    local oPulse = 5 + math_sin(frameCount * 0.2 + (o - 1)) * 2
    vg.setFillColor(1, 1, 1, 1)
    vg.fillCircle(ox, oy, 3, 10)
    if (o - 1) % 2 == 0 then vg.setStrokeColor(0, 206/255, 201/255, 1)
    else vg.setStrokeColor(232/255, 67/255, 147/255, 1) end
    vg.setLineWidth(2)
    vg.strokeCircle(ox, oy, oPulse, 14)
  end
  vg.pop()
end

function M.drawSingularityOrbs(e, frameCount)
  if (e.phase or 1) ~= 3 or not e.singularityOrbs or #e.singularityOrbs == 0 then return end
  local simpleEffects = graphicsQuality.isPerformance()
  local fc = frameCount or 0
  for i = 1, #e.singularityOrbs do
    local orb = e.singularityOrbs[i]
    if orb.curX ~= nil and orb.curY ~= nil then
      local pulse = 1.0 + math_sin(fc * 0.18 + i * 1.7) * 0.08
      local spinA = fc * 0.09 + i * 1.15
      vg.push()
      vg.translate(orb.curX, orb.curY)
      if not simpleEffects then
        useSingRadGrad(0, 0, 2.5, 0, 0, 18.5 * pulse, SINGULARITY_HALO_STOPS)
        vg.fillCircle(0, 0, 18.5 * pulse, 18)
        vg.setFillGradient(nil)
      end
      -- Tilted spinning accretion disk ellipses (seamless magenta outer + cyan inner)
      vg.setLineJoin("bevel")
      vg.setStrokeColor(232 / 255, 67 / 255, 147 / 255, 0.90)
      vg.setLineWidth(1.5)
      strokeCleanEllipse(0, 0, 13.5 * pulse, 5.0 * pulse, spinA, 24)
      vg.setStrokeColor(0, 206 / 255, 201 / 255, 0.92)
      vg.setLineWidth(1.1)
      strokeCleanEllipse(0, 0, 10.6 * pulse, 3.8 * pulse, spinA + 0.55, 22)
      -- Counter-rotating photon arcs (skipped in Low mode)
      if not simpleEffects then
        vg.push()
        vg.rotate(-fc * 0.14 - i * 0.9)
        vg.setLineCap("round")
        vg.setStrokeColor("#81ecec"); vg.setLineWidth(1.15)
        vg.beginPath(); vg.arc(0, 0, 8.4 * pulse, -0.65, 0.85, false, 12); vg.stroke()
        vg.setStrokeColor("#fd79a8"); vg.setLineWidth(1.0)
        vg.beginPath(); vg.arc(0, 0, 8.4 * pulse, PI - 0.65, PI + 0.85, false, 12); vg.stroke()
        vg.pop()
      end
      -- Event horizon core + seamless luminous cyan photon ring + specular arc
      vg.setFillColor("#05020a")
      vg.fillCircle(0, 0, 5.4, 20)
      vg.setStrokeColor("#00cec9")
      vg.setLineWidth(1.75)
      strokeCleanCircle(0, 0, 5.4, 22)
      vg.setLineCap("round")
      vg.setStrokeColor("#ffffff")
      vg.setLineWidth(0.95)
      vg.beginPath()
      vg.arc(0, 0, 5.3, -PI * 0.75, -PI * 0.15, false, 12)
      vg.stroke()
      vg.pop()
    end
  end
end

-- =========================================================================
-- 10. ACTIVE SOVEREIGN ATTACKS (render.js:1743-2090)
-- =========================================================================
function M.drawActiveSovereignAttacks(e, frameCount)
  local list = e.activeAttacks
  if not list or #list == 0 then return end
  local ex, ey = e.x or 0, e.y or 0

  for i = 1, #list do
    local atk = list[i]
    local progress = clamp01(1 - (atk.timer or 0) / math_max(1, atk.maxTimer or 1))
    local alpha = math_max(0, 1 - progress)

    if atk.type == "DIMENSIONAL_SLASH" then
      local angles = atk.angles or { e.cleaveAngle or 0 }
      local isTriple = #angles > 1
      local len = atk.length or 1500
      local mainW = atk.width or 108
      local sideW = atk.sideWidth or (mainW * 0.65)

      vg.push()
      vg.translate(ex, ey)

      -- 1. Cross-dimensional resonance arcs (triple slash)
      if isTriple then
        local cA, lA, rA = angles[1], angles[2], angles[3]
        for b = 1, 8 do
          local bD = (b / 9) * len * math_min(1, progress * 1.5)
          local cx, cy = math_cos(cA) * bD, math_sin(cA) * bD
          for _, sA in ipairs({ lA, rA }) do
            if sA then
              local sx, sy = math_cos(sA) * bD, math_sin(sA) * bD
              local jx = math_sin(b * 3.7 + frameCount * 0.5) * 22 * alpha
              local jy = math_cos(b * 3.1 + frameCount * 0.5) * 22 * alpha
              if b % 2 == 0 then vg.setStrokeColor(0, 206/255, 201/255, alpha * 0.85)
              else vg.setStrokeColor(232/255, 67/255, 147/255, alpha * 0.75) end
              vg.setLineWidth(math_max(0.5, 2.0 * alpha))
              vg.beginPath()
              vg.moveTo(cx, cy)
              vg.lineTo((cx + sx) * 0.5 + jx, (cy + sy) * 0.5 + jy)
              vg.lineTo(sx, sy)
              vg.stroke()
            end
          end
        end
      end

      -- 2. Individual slashes
      for a = 1, #angles do
        local ang = angles[a]
        local cosA, sinA = math_cos(ang), math_sin(ang)
        local perpX, perpY = -sinA, cosA
        local tipX, tipY = cosA * len, sinA * len
        local isMain = (a == 1)
        local beamW = isMain and mainW or sideW

        -- Abyssal ground scorch
        vg.setStrokeColor(5/255, 2/255, 12/255, alpha * 0.85)
        vg.setLineWidth(math_max(1, beamW * 0.65))
        vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(tipX, tipY); vg.stroke()

        -- Volumetric ionization halo
        local haloW = beamW * (1 - progress * 0.22) + math_sin(frameCount * 0.35 + (a - 1) * 2) * 6
        if isTriple then
          vg.setStrokeColor(0, 206/255, 201/255, alpha * (isMain and 0.5 or 0.35))
        else
          vg.setStrokeColor(232/255, 67/255, 147/255, alpha * 0.48)
        end
        vg.setLineWidth(math_max(1, haloW))
        vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(tipX, tipY); vg.stroke()

        -- Mid plasma sheath
        if isTriple and isMain then
          vg.setStrokeColor(129/255, 236/255, 236/255, alpha * 0.8)
        elseif isTriple then
          vg.setStrokeColor(224/255, 86/255, 253/255, alpha * 0.65)
        else
          vg.setStrokeColor(224/255, 86/255, 253/255, alpha * 0.75)
        end
        vg.setLineWidth(math_max(1, beamW * 0.48))
        vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(tipX, tipY); vg.stroke()

        -- Mach shock diamonds
        local machCount = isMain and (isTriple and 6 or 8) or 4
        vg.setFillColor(1, 1, 1, alpha * 0.85)
        for m = 1, machCount do
          local mD = (m / (machCount + 1)) * len
          local mx, my = cosA * mD, sinA * mD
          local dW = (beamW * 0.38) * alpha
          local dL = 16 * alpha
          vg.beginPath()
          vg.moveTo(mx - cosA * dL, my - sinA * dL)
          vg.lineTo(mx + perpX * dW, my + perpY * dW)
          vg.lineTo(mx + cosA * dL, my + sinA * dL)
          vg.lineTo(mx - perpX * dW, my - perpY * dW)
          vg.closePath()
          vg.fill()
        end

        -- Double helix ribbons
        local segs = isMain and 22 or 16
        local wAmp = (isMain and (isTriple and 12 or 16) or 8) * alpha
        if isTriple then vg.setStrokeColor(0, 206/255, 201/255, alpha * 0.9)
        else vg.setStrokeColor(1, 1, 1, alpha * 0.9) end
        vg.setLineWidth(isMain and 2.6 or 1.8)
        vg.beginPath()
        for s = 0, segs do
          local d = (s / segs) * len
          local w = math_sin(d * 0.03 - frameCount * 0.45 + (a - 1) * 1.5) * wAmp
          if s == 0 then vg.moveTo(cosA * d + perpX * w, sinA * d + perpY * w)
          else vg.lineTo(cosA * d + perpX * w, sinA * d + perpY * w) end
        end
        vg.stroke()

        if isTriple then vg.setStrokeColor(224/255, 86/255, 253/255, alpha * 0.75)
        else vg.setStrokeColor(232/255, 67/255, 147/255, alpha * 0.75) end
        vg.setLineWidth(isMain and 2.0 or 1.5)
        vg.beginPath()
        for s = 0, segs do
          local d = (s / segs) * len
          local w = -math_sin(d * 0.03 - frameCount * 0.45 + (a - 1) * 1.5) * wAmp
          if s == 0 then vg.moveTo(cosA * d + perpX * w, sinA * d + perpY * w)
          else vg.lineTo(cosA * d + perpX * w, sinA * d + perpY * w) end
        end
        vg.stroke()

        -- White core
        vg.setStrokeColor(1, 1, 1, alpha)
        vg.setLineWidth(math_max(4, beamW * 0.22))
        vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(tipX, tipY); vg.stroke()

        -- Energy pulse nodes
        local nC = isMain and 5 or 3
        vg.setStrokeColor(1, 1, 1, 1)
        vg.setLineWidth(math_max(1, (isMain and 10 or 6) * alpha))
        for n = 0, nC - 1 do
          local nD = ((frameCount * 0.065 + n * 0.22 + (a - 1) * 0.09) % 1.0) * len
          local nLen = isMain and 52 or 32
          vg.beginPath()
          vg.moveTo(cosA * nD, sinA * nD)
          vg.lineTo(cosA * (nD + nLen), sinA * (nD + nLen))
          vg.stroke()
        end
      end

      -- 3. Epicenter flare
      local flareR = math_max(6, (isTriple and 74 or 58) * (1 - progress * 0.85))
      G_RAD5.x0, G_RAD5.y0, G_RAD5.r0 = 0, 0, 3
      G_RAD5.x1, G_RAD5.y1, G_RAD5.r1 = 0, 0, flareR
      setStop(G_RAD5, 1, 1, 1, 1, 1)
      if isTriple then
        setStop(G_RAD5, 2, 0, 206/255, 201/255, 0.95)
        setStop(G_RAD5, 3, 129/255, 236/255, 236/255, 0.75)
      else
        setStop(G_RAD5, 2, 232/255, 67/255, 147/255, 0.95)
        setStop(G_RAD5, 3, 224/255, 86/255, 253/255, 0.75)
      end
      setStop(G_RAD5, 4, 142/255, 68/255, 173/255, 0.4)
      setStop(G_RAD5, 5, 0, 0, 0, 0)
      vg.setFillGradient(G_RAD5)
      vg.fillCircle(0, 0, flareR, 24)
      vg.setFillGradient(nil)

      if progress < 0.45 then
        local rR = (progress / 0.45) * (isTriple and 98 or 75)
        vg.setStrokeColor(1, 1, 1, (1 - progress / 0.45) * 0.8)
        vg.setLineWidth(3.0)
        vg.strokeCircle(0, 0, math_max(1, rR), 28)
      end
      vg.pop()

    elseif atk.type == "VOID_IMPLOSION_CORE" then
      local ax, ay = atk.x or ex, atk.y or ey
      local R = atk.radius or 175
      local burstR = math_max(1, R * math_min(1, progress * 1.35))
      vg.push()
      vg.translate(ax, ay)

      G_RAD4.x0, G_RAD4.y0, G_RAD4.r0 = 0, 0, 0
      G_RAD4.x1, G_RAD4.y1, G_RAD4.r1 = 0, 0, burstR
      G_RAD4.stops[2], G_RAD4.stops[3] = 0.4, 0.85
      setStop(G_RAD4, 1, 5/255, 2/255, 12/255, alpha * 0.95)
      setStop(G_RAD4, 2, 142/255, 68/255, 173/255, alpha * 0.75)
      setStop(G_RAD4, 3, 0, 206/255, 201/255, alpha * 0.45)
      setStop(G_RAD4, 4, 0, 0, 0, 0)
      vg.setFillGradient(G_RAD4)
      vg.fillCircle(0, 0, burstR, 36)
      vg.setFillGradient(nil)

      local ringR = math_max(1, R * math_min(1, progress * 1.12))
      vg.setStrokeColor(1, 1, 1, alpha * 0.95)
      vg.setLineWidth(math_max(0.5, 4.0 * alpha))
      vg.strokeCircle(0, 0, ringR, 36)
      vg.setStrokeColor(224/255, 86/255, 253/255, alpha * 0.85)
      vg.setLineWidth(math_max(0.5, 2.5 * alpha))
      vg.strokeCircle(0, 0, math_max(1, ringR - 5), 32)

      vg.setStrokeColor(0, 206/255, 201/255, alpha * 0.9)
      vg.setLineWidth(math_max(0.5, 1.8 * alpha))
      for r = 0, 11 do
        local ra = r * TAU / 12 + math_sin(r * 3.1) * 0.15
        local reach = R * (0.65 + 0.45 * math_sin(r * 4.7 + frameCount * 0.1))
        vg.beginPath()
        vg.moveTo(0, 0)
        vg.lineTo(math_cos(ra) * reach * 0.5 + math_sin(r * 2.3) * 10, math_sin(ra) * reach * 0.5 + math_cos(r * 2.9) * 10)
        vg.lineTo(math_cos(ra) * reach, math_sin(ra) * reach)
        vg.stroke()
      end

      vg.setFillColor(1, 1, 1, 1)
      vg.fillCircle(0, 0, math_max(2, 22 * (1 - progress)), 16)
      vg.pop()

    elseif atk.type == "SUPERNOVA_FLASH" then
      local flashR = math_max(1, (atk.maxR or 420) * progress)
      vg.push()
      vg.translate(atk.followBoss and ex or (atk.x or ex), atk.followBoss and ey or (atk.y or ey))
      vg.setFillColor(1, 1, 1, alpha * 0.5)
      vg.fillCircle(0, 0, math_max(1, flashR * 0.35), 28)
      vg.setStrokeColor(232/255, 67/255, 147/255, alpha * 0.75)
      vg.setLineWidth(math_max(0.5, 6 * (1 - progress)))
      vg.strokeCircle(0, 0, flashR, 40)
      vg.pop()

    elseif atk.type == "FALLING_ASTRAL_METEOR" then
      local sx, sy = atk.startX or ex, atk.startY or (ey - 480)
      local tx, ty = atk.targetX or ex, atk.targetY or ey
      local curX = sx + (tx - sx) * progress
      local curY = sy + (ty - sy) * progress
      G_LIN3.x0, G_LIN3.y0 = sx, sy
      G_LIN3.x1, G_LIN3.y1 = curX, curY
      G_LIN3.stops[2] = 0.7
      setStop(G_LIN3, 1, 232/255, 67/255, 147/255, 0)
      setStop(G_LIN3, 2, 0, 206/255, 201/255, 0.6)
      setStop(G_LIN3, 3, 1, 1, 1, 1)
      vg.setStrokeGradient(G_LIN3)
      vg.setLineWidth(4)
      vg.beginPath()
      vg.moveTo(curX - (tx - sx) * 0.35, curY - (ty - sy) * 0.35)
      vg.lineTo(curX, curY)
      vg.stroke()
      vg.setStrokeGradient(nil)
      vg.setFillColor(1, 1, 1, 1)
      vg.fillCircle(curX, curY, 5.5, 12)
    end
  end
end

return M
