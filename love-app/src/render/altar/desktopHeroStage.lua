-- Desktop & Mobile 3D Altar Stage (1:1 port of src/render/desktopHeroStage.js).
-- Offscreen-cached cosmic backdrop (nebula, starfield, per-hero constellation, 3 gothic arches,
-- basalt pillars w/ carved capitals & rim light), 3-layer counter-rotating Arcane Rosette with
-- spring recoil, 4-step sculpted basalt dais, dynamic breathing floor runes/ley-lines, and
-- ground mist reacting to vacuum suction & impact expulsion.

local vg = require("src.render.vg")

local math_cos = math.cos
local math_sin = math.sin
local math_abs = math.abs
local math_floor = math.floor
local math_ceil = math.ceil
local math_max = math.max
local math_min = math.min
local math_sqrt = math.sqrt
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

-- Exact 1-based conversion of CONSTELLATIONS from desktopHeroStage.js:71-92
local CONSTELLATIONS = {
  KNIGHT = {
    nodes = { { -22, -32 }, { 0, -35 }, { 22, -32 }, { 20, -18 }, { -20, -18 }, { 0, -18 }, { 0, 8 }, { 0, 24 } },
    edges = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 1 }, { 2, 6 }, { 6, 7 }, { 7, 8 } }
  },
  MAGE = {
    nodes = { { 0, -38 }, { -14, -20 }, { 14, -20 }, { -26, -4 }, { 26, -4 }, { -10, 14 }, { 10, 14 }, { 0, 26 } },
    edges = { { 1, 2 }, { 1, 3 }, { 2, 4 }, { 3, 5 }, { 4, 6 }, { 5, 7 }, { 6, 8 }, { 7, 8 }, { 2, 3 }, { 6, 7 } }
  },
  ROGUE = {
    nodes = { { -26, -28 }, { -13, -12 }, { 0, 2 }, { 13, 16 }, { 22, 26 }, { 26, -28 }, { 13, -12 }, { -13, 16 }, { -22, 26 } },
    edges = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 6, 7 }, { 7, 3 }, { 3, 8 }, { 8, 9 } }
  },
  BARBARIAN = {
    nodes = { { -28, -26 }, { -15, -16 }, { 0, -6 }, { 15, -16 }, { 28, -26 }, { -18, 6 }, { 18, 6 }, { 0, 24 } },
    edges = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 6, 3 }, { 7, 3 }, { 6, 7 }, { 3, 8 } }
  },
  ALCHEMIST = {
    nodes = { { 0, -34 }, { -6, -30 }, { 6, -30 }, { 0, -16 }, { -22, 6 }, { 22, 6 }, { 0, 18 } },
    edges = { { 2, 3 }, { 1, 4 }, { 4, 5 }, { 4, 6 }, { 5, 7 }, { 6, 7 }, { 5, 6 } }
  }
}

M.CONSTELLATIONS = CONSTELLATIONS

-- Helpers
local rgbCache = {}
local function hexToRgb(hex)
  if type(hex) ~= "string" then return 1, 1, 1 end
  local cached = rgbCache[hex]
  if cached then return cached[1], cached[2], cached[3] end
  local clean = hex:gsub("^#", "")
  if #clean == 3 then
    clean = clean:sub(1, 1):rep(2) .. clean:sub(2, 2):rep(2) .. clean:sub(3, 3):rep(2)
  end
  local r = (tonumber(clean:sub(1, 2), 16) or 255) / 255
  local g = (tonumber(clean:sub(3, 4), 16) or 255) / 255
  local b = (tonumber(clean:sub(5, 6), 16) or 255) / 255
  rgbCache[hex] = { r, g, b }
  return r, g, b
end

local tmpRgba = { 1, 1, 1, 1 }
local function rgbaHex(hex, a)
  local r, g, b = hexToRgb(hex)
  tmpRgba[1], tmpRgba[2], tmpRgba[3], tmpRgba[4] = r, g, b, a
  return tmpRgba
end

-- Safe offscreen canvas baker: clears scissor, enables stencil=true, restores state cleanly.
local function bakeCanvas(existing, w, h, drawFn)
  local tw = math_max(1, math_ceil(w))
  local th = math_max(1, math_ceil(h))
  local canvas = existing
  if not canvas or canvas:getWidth() ~= tw or canvas:getHeight() ~= th then
    canvas = love.graphics.newCanvas(tw, th, { msaa = 0, dpiscale = 1 })
    canvas:setFilter("linear", "linear")
  end
  local prevCanvas = love.graphics.getCanvas()
  local sx, sy, sw, sh = love.graphics.getScissor()
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setCanvas({ canvas, stencil = true })
  love.graphics.clear(0, 0, 0, 0)
  vg.push()
  vg.setIdentity()
  vg.setAlpha(1)
  vg.setFillGradient(nil)
  vg.setStrokeGradient(nil)
  vg.setLineDash(nil)
  drawFn()
  vg.setFillGradient(nil)
  vg.setStrokeGradient(nil)
  vg.setLineDash(nil)
  vg.pop()
  love.graphics.setCanvas(prevCanvas)
  love.graphics.pop()
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha", "alphamultiply")
  if sx then
    love.graphics.setScissor(sx, sy, sw, sh)
  else
    love.graphics.setScissor()
  end
  return canvas
end

local function blitCanvas(canvas, x, y, w, h, alpha, rot, ox, oy, sx, sy)
  if not canvas then return end
  local a = alpha or 1
  if a <= 0.004 then return end
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha", "premultiplied")
  love.graphics.setColor(a, a, a, a)
  if rot then
    love.graphics.draw(canvas, x, y, rot, sx or 1, sy or 1, ox or 0, oy or 0)
  elseif w and h then
    local cw, ch = canvas:getWidth(), canvas:getHeight()
    love.graphics.draw(canvas, x, y, 0, w / cw, h / ch)
  else
    love.graphics.draw(canvas, x, y)
  end
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setColor(1, 1, 1, 1)
end

-- Puff sprite cache (256x256 radial gradient sprites, zero per-frame allocations)
local puffCache = {}
local function getPuffSprite(hexColor)
  local key = hexColor or "#ffffff"
  local sprite = puffCache[key]
  if sprite then return sprite end
  local size = 128
  local half = size * 0.5
  local r, g, b = hexToRgb(key)
  sprite = bakeCanvas(nil, size, size, function()
    local grad = vg.radialGradient(half, half, 0, half, half, half, {
      { 0.0, { r, g, b, 1.0 } },
      { 0.35, { r, g, b, 1.0 } },
      { 1.0, { r, g, b, 0.0 } }
    })
    vg.setFillGradient(grad)
    vg.fillRect(0, 0, size, size)
    vg.setFillGradient(nil)
  end)
  puffCache[key] = sprite
  return sprite
end

local function glow(cx, cy, rx, ry, hexColor, alpha)
  if (alpha or 0) <= 0.005 then return end
  local sprite = getPuffSprite(hexColor)
  local sw, sh = sprite:getWidth(), sprite:getHeight()
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha", "premultiplied")
  local a = math_max(0, math_min(1, alpha))
  love.graphics.setColor(a, a, a, a)
  love.graphics.draw(sprite, cx - rx, cy - ry, 0, (rx * 2) / sw, (ry * 2) / sh)
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setColor(1, 1, 1, 1)
end

-- Single-subpath front cylindrical stone face (avoids stacking two vg.ellipse calls)
local function buildFrontFacePath(cx, y, rx, ry, depth, segs)
  segs = segs or 28
  vg.beginPath()
  for i = 0, segs do
    local a = (i / segs) * math_pi
    local px = cx + math_cos(a) * rx
    local py = y + depth + math_sin(a) * ry
    if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
  end
  for i = segs, 0, -1 do
    local a = (i / segs) * math_pi
    local px = cx + math_cos(a) * rx
    local py = y + math_sin(a) * ry
    vg.lineTo(px, py)
  end
  vg.closePath()
end

local function drawRune(x, y, size, variant)
  vg.beginPath()
  vg.moveTo(x, y - size)
  vg.lineTo(x - size * 0.6, y)
  vg.lineTo(x, y + size)
  vg.lineTo(x + size * 0.6, y)
  vg.closePath()
  vg.stroke()

  vg.beginPath()
  if variant % 2 == 0 then
    vg.moveTo(x, y - size * 1.4)
    vg.lineTo(x, y + size * 1.4)
  else
    vg.moveTo(x - size, y)
    vg.lineTo(x + size, y)
  end
  vg.stroke()
end

-- Deterministic starfield (exact LCG matching desktopHeroStage.js:94-140)
local function drawCosmicStarfield(width, height, colors, heroKey)
  local seed = 1337
  local hk = heroKey or ""
  for i = 1, #hk do
    seed = (seed * 31 + hk:byte(i)) % 4294967296
  end
  local function nextRand()
    seed = (seed * 1664525 + 1013904223) % 4294967296
    return seed / 4294967296
  end

  local isPortrait = width < height
  local starCount = isPortrait and 52 or 42
  local prim = colors.primary or "#f1c40f"

  for i = 0, starCount - 1 do
    local sx = width * (isPortrait and (0.06 + nextRand() * 0.88) or (0.18 + nextRand() * 0.64))
    local sy = height * (isPortrait and (0.02 + nextRand() * 0.72) or (0.04 + nextRand() * 0.64))
    local r = 0.55 + nextRand() * 1.15
    local alpha = 0.25 + nextRand() * 0.65

    local starColor = "#ffffff"
    local roll = nextRand()
    if roll > 0.72 then
      starColor = prim
    elseif roll > 0.48 then
      starColor = "#93c5fd"
    elseif roll > 0.32 then
      starColor = "#ddd6fe"
    end

    vg.setFillColor(rgbaHex(starColor, alpha))
    vg.fillCircle(sx, sy, r, 10)

    if i < 3 then
      vg.setStrokeColor(rgbaHex(starColor, alpha * 0.45))
      vg.setLineWidth(0.6)
      vg.beginPath()
      vg.moveTo(sx - 4.5, sy); vg.lineTo(sx + 4.5, sy)
      vg.moveTo(sx, sy - 4.5); vg.lineTo(sx, sy + 4.5)
      vg.stroke()
    end
  end
end

local function drawHeroConstellation(width, height, colors, heroKey)
  local cfg = CONSTELLATIONS[heroKey] or CONSTELLATIONS.KNIGHT
  local cx = width * 0.5
  local isPortrait = width < height
  local cy = height * (isPortrait and 0.22 or 0.28)
  local scale = isPortrait
    and math_min(width * 0.0026, height * 0.0020)
    or math_min(width * 0.0017, height * 0.0022)
  scale = math_max(scale, 0.75)

  local prim = colors.primary or "#f1c40f"

  -- Dual-pass astral filaments
  vg.setStrokeColor(1, 1, 1, 0.085)
  vg.setLineWidth(0.85)
  for i = 1, #cfg.edges do
    local e = cfg.edges[i]
    local p1, p2 = cfg.nodes[e[1]], cfg.nodes[e[2]]
    if p1 and p2 then
      vg.beginPath()
      vg.moveTo(cx + p1[1] * scale, cy + p1[2] * scale)
      vg.lineTo(cx + p2[1] * scale, cy + p2[2] * scale)
      vg.stroke()
    end
  end

  vg.setStrokeColor(rgbaHex(prim, 0.12))
  vg.setLineWidth(1.4)
  for i = 1, #cfg.edges do
    local e = cfg.edges[i]
    local p1, p2 = cfg.nodes[e[1]], cfg.nodes[e[2]]
    if p1 and p2 then
      vg.beginPath()
      vg.moveTo(cx + p1[1] * scale, cy + p1[2] * scale)
      vg.lineTo(cx + p2[1] * scale, cy + p2[2] * scale)
      vg.stroke()
    end
  end

  -- Constellation star nodes
  for i = 1, #cfg.nodes do
    local n = cfg.nodes[i]
    local px = cx + n[1] * scale
    local py = cy + n[2] * scale
    vg.setFillColor(rgbaHex(prim, 0.27))
    vg.fillCircle(px, py, 3.2, 12)
    vg.setFillColor(1, 1, 1, 1)
    vg.fillCircle(px, py, 1.25, 10)
  end
end

local function drawGothicPillar(x, y, w, h, isLeft, colors)
  local innerEdgeX = isLeft and (x + w) or x
  local outerEdgeX = isLeft and x or (x + w)
  local prim = colors.primary or "#f1c40f"

  -- Basalt shaft
  local shaftGrad = vg.linearGradient(outerEdgeX, 0, innerEdgeX, 0, {
    { 0.0, "#04060b" },
    { 0.35, "#0b111a" },
    { 0.70, "#111824" },
    { 1.0, "#090e18" }
  })
  vg.setFillGradient(shaftGrad)
  vg.fillRect(x, y, w, h)
  vg.setFillGradient(nil)

  -- 4 vertical flutes
  local facetW = w / 4
  for f = 1, 3 do
    local fx = x + f * facetW
    vg.setStrokeColor("#020409d0")
    vg.setLineWidth(1.6)
    vg.beginPath(); vg.moveTo(fx, y); vg.lineTo(fx, y + h); vg.stroke()
    vg.setStrokeColor("#8fa3be18")
    vg.setLineWidth(0.7)
    vg.beginPath(); vg.moveTo(fx + 1, y); vg.lineTo(fx + 1, y + h); vg.stroke()
  end

  -- Horizontal masonry joints every ~42px
  local numBlocks = math_ceil(h / 42)
  for b = 1, numBlocks - 1 do
    local by = y + b * 42
    vg.setStrokeColor("#020409b0")
    vg.setLineWidth(1.3)
    vg.beginPath(); vg.moveTo(x, by); vg.lineTo(x + w, by); vg.stroke()
    vg.setStrokeColor("#94a7c014")
    vg.setLineWidth(0.6)
    vg.beginPath(); vg.moveTo(x, by + 1); vg.lineTo(x + w, by + 1); vg.stroke()
  end

  -- Carved gothic capital at 0.32*h
  local capY = y + h * 0.32
  local capH = 18
  local capX = x - (isLeft and 0 or 4)
  local capW = w + 4
  local capGrad = vg.linearGradient(x, capY, x + w, capY, {
    { 0.0, "#151f2e" },
    { 0.5, "#222f42" },
    { 1.0, "#111926" }
  })
  vg.setFillGradient(capGrad)
  vg.fillRect(capX, capY, capW, capH)
  vg.setFillGradient(nil)
  vg.setStrokeColor("#384a60")
  vg.setLineWidth(1.2)
  vg.strokeRect(capX, capY, capW, capH)

  vg.setStrokeColor(rgbaHex(prim, 0.27))
  vg.setLineWidth(1.0)
  vg.beginPath(); vg.moveTo(capX, capY + capH * 0.5); vg.lineTo(capX + capW, capY + capH * 0.5); vg.stroke()

  -- Inner rim light
  local pr, pg, pb = hexToRgb(prim)
  local rimX = isLeft and (x + w - 16) or x
  local rimGrad = vg.linearGradient(innerEdgeX + (isLeft and -16 or 16), 0, innerEdgeX, 0, {
    { 0.0, { pr, pg, pb, 0.0 } },
    { 0.7, { pr, pg, pb, 0.04 } },
    { 1.0, { pr, pg, pb, 0.19 } }
  })
  vg.setFillGradient(rimGrad)
  vg.fillRect(rimX, y, 16, h)
  vg.setFillGradient(nil)

  vg.setStrokeColor(rgbaHex(prim, 0.33))
  vg.setLineWidth(1.0)
  vg.beginPath(); vg.moveTo(innerEdgeX, y); vg.lineTo(innerEdgeX, y + h); vg.stroke()
end

local function drawBackdropStone(width, height, colors, heroKey)
  local cx = width * 0.5
  local isPortrait = width < height
  local prim = colors.primary or "#f1c40f"
  local sec = colors.secondary or prim

  -- 1. Cosmic void gradient
  local bgGrad = vg.linearGradient(0, 0, 0, height, {
    { 0.0, "#020307" },
    { 0.35, "#050a16" },
    { 0.70, "#060610" },
    { 1.0, "#030408" }
  })
  vg.setFillGradient(bgGrad)
  vg.fillRect(0, 0, width, height)
  vg.setFillGradient(nil)

  -- 2. Procedural cosmic nebula glows (cool indigo depth behind warm armor silhouettes)
  local nebY = height * (isPortrait and 0.28 or 0.36)
  glow(cx, nebY, width * (isPortrait and 0.46 or 0.40), height * 0.40, "#0c1a3a", 0.62)
  glow(cx - width * 0.04, nebY - height * 0.04, width * 0.30, height * 0.30, "#0a1530", 0.52)
  glow(cx + width * 0.05, nebY + height * 0.03, width * 0.24, height * 0.24, sec, 0.07)
  glow(cx, nebY, width * 0.20, height * 0.20, prim, 0.05)

  -- 3. Starfield & Per-Hero Constellation
  drawCosmicStarfield(width, height, colors, heroKey)
  drawHeroConstellation(width, height, colors, heroKey)

  -- 4. Three Pointed Gothic Bézier Arches
  local archGrad = vg.linearGradient(0, height * 0.05, 0, height * 0.80, {
    { 0.0, "#2c3c5000" },
    { 0.25, "#2c3c50" },
    { 0.65, "#192638" },
    { 1.0, "#19263800" }
  })
  for i = 2, 0, -1 do
    local halfW = width * (0.22 + i * 0.12)
    local springY = height * (0.32 + i * 0.05)

    vg.beginPath()
    vg.moveTo(cx - halfW, height * 0.78)
    vg.lineTo(cx - halfW, springY)
    vg.bezierCurveTo(cx - halfW, springY * 0.55, cx - halfW * 0.20, height * 0.08, cx, height * 0.05)
    vg.bezierCurveTo(cx + halfW * 0.20, height * 0.08, cx + halfW, springY * 0.55, cx + halfW, springY)
    vg.lineTo(cx + halfW, height * 0.78)

    vg.setAlpha(0.38 - i * 0.08)
    vg.setStrokeGradient(archGrad)
    vg.setLineWidth(7 - i * 2)
    vg.stroke()

    vg.setStrokeGradient(nil)
    vg.setStrokeColor("#8fa3be")
    vg.setAlpha(0.14 - i * 0.035)
    vg.setLineWidth(1.0)
    vg.stroke()
    vg.setAlpha(1)
  end
  vg.setStrokeGradient(nil)

  -- 5. Basalt Gothic Pillars
  local pillarW = isPortrait and math_min(28, width * 0.075) or math_max(44, width * 0.125)
  drawGothicPillar(0, 0, pillarW, height * 0.85, true, colors)
  drawGothicPillar(width - pillarW, 0, pillarW, height * 0.85, false, colors)

  -- 6. Depth halos (cool slate rim contrast behind hero silhouette)
  local haloY = height * (isPortrait and 0.36 or 0.43)
  glow(cx, haloY, width * 0.34, height * 0.36, "#4f6f9c", 0.11)
  glow(cx, haloY, width * 0.29, height * 0.32, prim, 0.055)
  glow(cx, height * 0.18, width * (isPortrait and 0.20 or 0.13), height * 0.42, prim, 0.032)

  -- Horizontal dark edge vignette
  local edgeGrad = vg.linearGradient(0, 0, width, 0, {
    { 0.0, "#040508" },
    { 0.08, "#04050899" },
    { 0.18, "#04050800" },
    { 0.82, "#04050800" },
    { 0.92, "#04050899" },
    { 1.0, "#040508" }
  })
  vg.setFillGradient(edgeGrad)
  vg.fillRect(0, 0, width, height)
  vg.setFillGradient(nil)
end

-- Multi-slot caches so QA mosaics rendering all 5 heroes don't thrash a single slot
local backdropCaches = {}
local rosetteCaches = {}
local daisCaches = {}
local MAX_CACHE_ENTRIES = 36

local function pruneCache(tbl)
  local n = 0
  for _ in pairs(tbl) do n = n + 1 end
  if n > MAX_CACHE_ENTRIES then
    local oldestKey, oldestStamp = nil, math.huge
    for k, v in pairs(tbl) do
      if v.stamp < oldestStamp then
        oldestStamp = v.stamp
        oldestKey = k
      end
    end
    if oldestKey then tbl[oldestKey] = nil end
  end
end
local cacheStamp = 0

local flashStopsTmp = {
  { 0.0, { 1, 1, 1, 0.33 } },
  { 0.45, { 1, 1, 1, 0.15 } },
  { 1.0, { 0, 0, 0, 0 } }
}

function M.drawDesktopStageBackground(x, y, width, height, colors, timeSec, heroKey, offsetX, offsetY, flashAlpha)
  if width <= 0 or height <= 0 then return end
  colors = colors or { primary = "#f1c40f", secondary = "#f39c12" }
  heroKey = heroKey or "KNIGHT"
  offsetX = offsetX or 0
  offsetY = offsetY or 0
  flashAlpha = flashAlpha or 0
  timeSec = timeSec or 0

  local overscan = 16
  local cacheW = math_ceil(width + overscan * 2)
  local cacheH = math_ceil(height + overscan * 2)
  local prim = colors.primary or "#f1c40f"
  local key = cacheW .. ":" .. cacheH .. ":" .. prim .. ":" .. heroKey

  cacheStamp = cacheStamp + 1
  local entry = backdropCaches[key]
  if not entry then
    local canvas = bakeCanvas(nil, cacheW, cacheH, function()
      drawBackdropStone(cacheW, cacheH, colors, heroKey)
    end)
    entry = { canvas = canvas, w = cacheW, h = cacheH, stamp = cacheStamp }
    backdropCaches[key] = entry
    pruneCache(backdropCaches)
  else
    entry.stamp = cacheStamp
  end

  local prevSx, prevSy, prevSw, prevSh = love.graphics.getScissor()
  love.graphics.intersectScissor(math_floor(x), math_floor(y), math_ceil(width), math_ceil(height))

  blitCanvas(entry.canvas, x + offsetX - overscan, y + offsetY - overscan, cacheW, cacheH, 1)

  -- Atmospheric transition flash
  if flashAlpha > 0.01 then
    local pr, pg, pb = hexToRgb(prim)
    local sr, sg, sb = hexToRgb(colors.secondary or prim)
    flashStopsTmp[1][2][1], flashStopsTmp[1][2][2], flashStopsTmp[1][2][3], flashStopsTmp[1][2][4] = pr, pg, pb, 0.33
    flashStopsTmp[2][2][1], flashStopsTmp[2][2][2], flashStopsTmp[2][2][3], flashStopsTmp[2][2][4] = sr, sg, sb, 0.15
    vg.push()
    vg.setIdentity()
    vg.setAlpha(math_min(0.65, flashAlpha))
    local grad = vg.radialGradient(x + width * 0.5, y + height * 0.38, 10, x + width * 0.5, y + height * 0.44, math_max(width, height) * 0.75, flashStopsTmp)
    vg.setFillGradient(grad)
    vg.fillRect(x, y, width, height)
    vg.setFillGradient(nil)
    vg.pop()
  end

  -- Breathing halo & drifting astral dust
  local cx = x + width * 0.5 + offsetX * 0.3
  local cy = y + height * 0.39 + offsetY * 0.3
  glow(cx, cy, width * 0.38, height * 0.34, prim, 0.045 + math_sin(timeSec * 0.28) * 0.012)

  for i = 0, 13 do
    local phase = i * 2.39996
    local progress = (i / 14 + timeSec * (0.008 + (i % 3) * 0.0015)) % 1
    local px = x + width * (0.12 + ((i * 0.618034) % 1) * 0.76) + math_sin(timeSec * 0.19 + phase) * 12 + offsetX * 0.4
    local py = y + height * (0.84 - progress * 0.7) + offsetY * 0.4
    local alpha = math_sin(progress * math_pi) * (0.13 + (i % 4) * 0.04)
    glow(px, py, 4, 4, prim, alpha * 0.35)
    vg.push()
    vg.setIdentity()
    vg.setAlpha(alpha)
    vg.setFillColor((i % 3 == 0) and "#cbd5df" or prim)
    vg.fillCircle(px, py, 0.7 + (i % 3) * 0.25, 8)
    vg.pop()
  end

  if prevSx then
    love.graphics.setScissor(prevSx, prevSy, prevSw, prevSh)
  else
    love.graphics.setScissor()
  end
end

-- 3-layer Arcane Rosette cache
local function getRosetteLayers(radius, prim)
  local intR = math_max(16, math_floor(radius + 0.5))
  local key = intR .. ":" .. prim
  cacheStamp = cacheStamp + 1
  local cached = rosetteCaches[key]
  if cached then
    cached.stamp = cacheStamp
    return cached
  end

  local pad = 16
  local size = (intR + pad) * 2
  local half = size * 0.5

  -- Ring 1: Outer double ring + 16 ticks + 8 geometric rune glyphs
  local c1 = bakeCanvas(nil, size, size, function()
    vg.translate(half, half)
    vg.setStrokeColor(rgbaHex(prim, 0.33))
    vg.setLineWidth(1.6)
    vg.strokeCircle(0, 0, intR, 64)

    vg.setStrokeColor(rgbaHex(prim, 0.19))
    vg.setLineWidth(1.0)
    vg.strokeCircle(0, 0, intR * 0.92, 64)

    vg.setStrokeColor(rgbaHex(prim, 0.25))
    vg.setLineWidth(1.0)
    for i = 0, 15 do
      local a = (i / 16) * TAU
      local ca, sa = math_cos(a), math_sin(a)
      vg.beginPath()
      vg.moveTo(ca * intR * 0.92, sa * intR * 0.92)
      vg.lineTo(ca * intR, sa * intR)
      vg.stroke()
    end

    local runeR = intR * 0.96
    local runeSize = math_max(3, intR * 0.035)
    for i = 0, 7 do
      local a = (i / 8) * TAU + math_pi / 16
      vg.push()
      vg.translate(math_cos(a) * runeR, math_sin(a) * runeR)
      vg.rotate(a + math_pi * 0.5)
      vg.setStrokeColor(rgbaHex(prim, 0.46))
      vg.setLineWidth(1.0)
      if i % 2 == 0 then
        vg.beginPath()
        vg.moveTo(0, -runeSize); vg.lineTo(runeSize * 0.6, 0)
        vg.lineTo(0, runeSize); vg.lineTo(-runeSize * 0.6, 0)
        vg.closePath(); vg.stroke()
        vg.beginPath()
        vg.moveTo(0, -runeSize * 1.3); vg.lineTo(0, runeSize * 1.3)
        vg.stroke()
      else
        vg.beginPath()
        vg.moveTo(-runeSize * 0.7, -runeSize * 0.7)
        vg.lineTo(0, runeSize * 0.8)
        vg.lineTo(runeSize * 0.7, -runeSize * 0.7)
        vg.stroke()
        vg.beginPath()
        vg.moveTo(0, -runeSize * 0.9); vg.lineTo(0, runeSize * 0.8)
        vg.stroke()
      end
      vg.pop()
    end
  end)

  -- Ring 2: Counter-rotating gothic octagram + 8 rays + star nodes + 8 cusped arches
  local c2 = bakeCanvas(nil, size, size, function()
    vg.translate(half, half)
    local starOut = intR * 0.82
    local starIn = intR * 0.52

    vg.setStrokeColor(1, 1, 1, 0.14)
    vg.setLineWidth(1.3)
    for sq = 0, 1 do
      local off = (sq * math_pi) / 4
      vg.beginPath()
      for p = 0, 3 do
        local a = (p / 4) * TAU + off
        local px, py = math_cos(a) * starOut, math_sin(a) * starOut
        if p == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
      end
      vg.closePath()
      vg.stroke()
    end

    for p = 0, 7 do
      local a = (p / 8) * TAU
      local ca, sa = math_cos(a), math_sin(a)
      vg.setStrokeColor(rgbaHex(prim, 0.15))
      vg.setLineWidth(0.9)
      vg.beginPath()
      vg.moveTo(ca * starIn, sa * starIn)
      vg.lineTo(ca * starOut, sa * starOut)
      vg.stroke()

      vg.setFillColor(rgbaHex(prim, 0.38))
      vg.fillCircle(ca * starOut, sa * starOut, 2.8, 10)
      vg.setFillColor(1, 1, 1, 1)
      vg.fillCircle(ca * starOut, sa * starOut, 1.1, 8)
    end

    vg.setStrokeColor(rgbaHex(prim, 0.21))
    vg.setLineWidth(1.0)
    for p = 0, 7 do
      local a1 = (p / 8) * TAU
      local a2 = ((p + 1) / 8) * TAU
      local midA = (a1 + a2) * 0.5
      local midR = starIn * 1.18
      vg.beginPath()
      vg.moveTo(math_cos(a1) * starIn, math_sin(a1) * starIn)
      vg.quadraticCurveTo(math_cos(midA) * midR, math_sin(midA) * midR, math_cos(a2) * starIn, math_sin(a2) * starIn)
      vg.stroke()
    end
  end)

  -- Ring 3: Inner sacred circle (0.44*R) + 12 gear ticks + innermost circle (0.28*R)
  local c3 = bakeCanvas(nil, size, size, function()
    vg.translate(half, half)
    local innerR = intR * 0.44
    local rayLen = intR * 0.08
    vg.setStrokeColor(rgbaHex(prim, 0.27))
    vg.setLineWidth(1.2)
    vg.strokeCircle(0, 0, innerR, 48)

    vg.setStrokeColor(rgbaHex(prim, 0.31))
    vg.setLineWidth(1.0)
    for i = 0, 11 do
      local a = (i / 12) * TAU
      local ca, sa = math_cos(a), math_sin(a)
      vg.beginPath()
      vg.moveTo(ca * (innerR - rayLen), sa * (innerR - rayLen))
      vg.lineTo(ca * innerR, sa * innerR)
      vg.stroke()
    end

    vg.setStrokeColor(1, 1, 1, 0.20)
    vg.setLineWidth(0.8)
    vg.strokeCircle(0, 0, intR * 0.28, 36)
  end)

  local entry = { c1 = c1, c2 = c2, c3 = c3, size = size, half = half, stamp = cacheStamp }
  rosetteCaches[key] = entry
  pruneCache(rosetteCaches)
  return entry
end

function M.drawArcaneRosette(cx, cy, radius, colors, timeSec, heroKey, recoilAngle, scale)
  if not radius or radius <= 10 then return end
  colors = colors or { primary = "#f1c40f" }
  timeSec = timeSec or 0
  recoilAngle = recoilAngle or 0
  local s = scale or 1
  local prim = colors.primary or "#00f5d4"
  local pulse = 0.88 + 0.12 * math_sin(timeSec * 1.8)

  -- Volumetric cool-indigo backing + subtle primary halo for clean silhouette separation
  glow(cx, cy, radius * 1.18 * s, radius * 1.18 * s, "#162848", 0.16)
  glow(cx, cy, radius * 1.08 * s, radius * 1.08 * s, prim, 0.05)

  local layers = getRosetteLayers(radius, prim)
  if not layers then return end
  local half = layers.half

  local rot1 = timeSec * 0.035 + recoilAngle
  local rot2 = -timeSec * 0.022 - recoilAngle * 1.5
  local rot3 = timeSec * 0.015 + recoilAngle * 0.8

  blitCanvas(layers.c1, cx, cy, nil, nil, 1, rot1, half, half, s, s)
  blitCanvas(layers.c2, cx, cy, nil, nil, pulse, rot2, half, half, s, s)
  blitCanvas(layers.c3, cx, cy, nil, nil, pulse, rot3, half, half, s, s)
end

-- Stone pedestal stair (4-step dais)
local function drawStoneStair(x, y, rx, ry, depth, tier, colors)
  local prim = colors.primary or "#f1c40f"

  -- Vertical cylindrical face
  buildFrontFacePath(x, y, rx, ry, depth, 28)
  local faceGrad = vg.linearGradient(x - rx, 0, x + rx, 0, {
    { 0.0, "#060910" },
    { 0.35, "#111925" },
    { 0.65, "#0c131e" },
    { 1.0, "#05070d" }
  })
  vg.setFillGradient(faceGrad)
  vg.fill()
  vg.setFillGradient(nil)

  vg.clip(function()
    buildFrontFacePath(x, y, rx, ry, depth, 28)
  end, function()
    glow(x - rx * 0.12, y + ry, rx * 0.8, depth * 2, prim, 0.10 / (1 + tier * 0.18))
    local joints = 18
    for j = 1, joints - 1 do
      local a = math_pi * ((j + (tier % 2) * 0.5) / joints)
      local px = x + math_cos(a) * rx
      local py = y + math_sin(a) * ry
      vg.setStrokeColor("#02040ae0")
      vg.setLineWidth(1.8)
      vg.beginPath(); vg.moveTo(px, py); vg.lineTo(px, py + depth); vg.stroke()
      vg.setStrokeColor("#98abc21b")
      vg.setLineWidth(0.7)
      vg.beginPath(); vg.moveTo(px + 2, py + 2); vg.lineTo(px + 2, py + depth - 2); vg.stroke()

      if tier == 0 and j % 3 == 1 and math_sin(a) > 0.45 then
        local runeX = x + math_cos(a + 0.055) * rx
        local runeY = y + math_sin(a + 0.055) * ry + depth * 0.53
        vg.setStrokeColor(rgbaHex(prim, 0.32))
        vg.setLineWidth(0.8)
        drawRune(runeX, runeY, math_min(3.5, depth * 0.23), j + tier)
      end
    end
  end)

  -- Top basalt slab
  local topGrad = vg.linearGradient(x - rx * 0.6, y - ry, x + rx * 0.5, y + ry, {
    { 0.0, "#202b39" },
    { 0.48, "#1d2835" },
    { 1.0, "#121b27" }
  })
  vg.setFillGradient(topGrad)
  vg.fillEllipse(x, y, rx, ry, 0, 44)
  vg.setFillGradient(nil)

  vg.clip(function()
    vg.beginPath()
    vg.ellipse(x, y, rx, ry, 0, 0, TAU, false, 44)
    vg.closePath()
  end, function()
    glow(x, y - ry * 0.2, rx * 0.95, ry * 1.8, prim, 0.09 / (1 + tier * 0.2))
    for j = 0, 27 do
      local a = (j / 28) * TAU + (tier % 2) * 0.08
      vg.setStrokeColor("#02050b85")
      vg.setLineWidth(1.0)
      vg.beginPath()
      vg.moveTo(x + math_cos(a) * rx * 0.73, y + math_sin(a) * ry * 0.73)
      vg.lineTo(x + math_cos(a + 0.005) * rx, y + math_sin(a + 0.005) * ry)
      vg.stroke()

      local sd = math_sin(j * 73.13 + tier * 17.7)
      local px = x + math_cos(a + 0.05) * rx * 0.94
      local py = y + math_sin(a + 0.05) * ry * 0.94
      vg.setStrokeColor(sd > 0 and "#8b9fb822" or "#02050b80")
      vg.setLineWidth(0.65)
      vg.beginPath()
      vg.moveTo(px, py)
      vg.lineTo(px + 6 + sd * 5, py + 1.5)
      vg.lineTo(px + 10 + sd * 4, py + 1)
      vg.stroke()
    end
  end)

  -- Double bevel rim
  local rimGrad = vg.linearGradient(x - rx, y, x + rx, y, {
    { 0.0, "#74869d12" },
    { 0.35, "#b8c7d352" },
    { 0.7, "#697c9332" },
    { 1.0, "#45566d08" }
  })
  vg.setStrokeGradient(rimGrad)
  vg.setLineWidth(1.5)
  vg.strokeEllipse(x, y, rx, ry, 0, 44)
  vg.setStrokeGradient(nil)

  vg.setStrokeColor(rgbaHex(prim, tier == 0 and 0.47 or 0.07))
  vg.setLineWidth(tier == 0 and 1.5 or 0.8)
  vg.strokeEllipse(x, y, rx * 0.976, ry * 0.976, 0, 44)

  vg.setStrokeColor("#020309bb")
  vg.setLineWidth(2.5)
  vg.beginPath()
  vg.ellipse(x, y + depth, rx, ry, 0, 0.02, math_pi - 0.02, false, 28)
  vg.stroke()
end

local DAIS_PROGRESS = { 0, 0.20, 0.52, 1.0 }

function M.drawDesktopDais(x, y, width, height, cx, footY, rx, ry, colors, heroKey, scale, wideCanvas, dstFootY)
  if width <= 0 or height <= 0 then return end
  colors = colors or { primary = "#f1c40f" }
  local prim = colors.primary or "#f1c40f"
  local s = scale or 1
  local useWide = (wideCanvas == true)
  local intRx = math_floor(rx + 0.5)
  local intRy = math_floor(ry + 0.5)
  local cw, ch, anchorX, anchorY, key

  if useWide then
    cw = math_ceil(width * 1.70)
    ch = math_ceil(height)
    anchorX = math_floor(cw * 0.5 + 0.5)
    anchorY = math_floor((footY - y) + 0.5)
    key = "wide:" .. cw .. ":" .. ch .. ":" .. anchorY .. ":" .. intRx .. ":" .. intRy .. ":" .. prim
  else
    cw = math_ceil(width)
    ch = math_ceil(height)
    anchorX = math_floor((cx - x) + 0.5)
    anchorY = math_floor((footY - y) + 0.5)
    key = cw .. ":" .. ch .. ":" .. anchorX .. ":" .. anchorY .. ":" .. intRx .. ":" .. intRy .. ":" .. prim
  end

  cacheStamp = cacheStamp + 1
  local entry = daisCaches[key]
  if not entry then
    local canvas = bakeCanvas(nil, cw, ch, function()
      local remaining = math_max(40, ch - anchorY - intRy + 24)
      local baseRx = math_max(intRx * 2.5, (useWide and width or cw) * 0.68)
      for i = 3, 0, -1 do
        local p = DAIS_PROGRESS[i + 1]
        local stepRx = intRx + (baseRx - intRx) * p
        local stepRy = intRy + remaining * 0.42 * p
        local stepY = anchorY + remaining * 0.58 * p
        local depth = math_min(26, remaining * 0.085) * (1 + i * 0.16)
        drawStoneStair(anchorX, stepY, stepRx, stepRy, depth, i, colors)

        -- Contact drop shadow below each lip
        local sw = math_max(3, depth * 0.35)
        vg.setStrokeColor("#01030970")
        vg.setLineWidth(sw)
        vg.beginPath()
        vg.ellipse(anchorX, stepY + depth + sw * 0.4, stepRx, stepRy, 0, 0, math_pi, false, 28)
        vg.stroke()
      end

      -- Peripheral dark edge gradient (skip on wide scalable canvas so edges never pull inward)
      if not useWide then
        local shade = vg.linearGradient(0, 0, cw, 0, {
          { 0.0, "#020409aa" },
          { 0.23, "#02040900" },
          { 0.77, "#02040900" },
          { 1.0, "#020409aa" }
        })
        vg.setFillGradient(shade)
        vg.fillRect(0, anchorY - intRy, cw, ch - anchorY + intRy)
        vg.setFillGradient(nil)
      end
    end)
    entry = { canvas = canvas, w = cw, h = ch, anchorX = anchorX, anchorY = anchorY, stamp = cacheStamp }
    daisCaches[key] = entry
    pruneCache(daisCaches)
  else
    entry.stamp = cacheStamp
  end

  local prevSx, prevSy, prevSw, prevSh = love.graphics.getScissor()
  love.graphics.intersectScissor(math_floor(x), math_floor(y), math_ceil(width), math_ceil(height))
  if useWide then
    blitCanvas(entry.canvas, cx, dstFootY or footY, nil, nil, 1, 0, anchorX, anchorY, s, s)
  else
    blitCanvas(entry.canvas, x, y, cw, ch, 1)
  end
  if prevSx then
    love.graphics.setScissor(prevSx, prevSy, prevSw, prevSh)
  else
    love.graphics.setScissor()
  end
end

local RUNE_COUNTS = { 0, 5, 7, 9 }

function M.drawDesktopFloorRunes(cx, footY, rx, ry, colors, timeSec, heroKey, surgeProgress, runeOverload, stageWidth, stageHeight, stageTopY, scale)
  if rx <= 1 or ry <= 1 then return end
  colors = colors or { primary = "#f1c40f", secondary = "#f39c12" }
  local prim = colors.primary or "#00f5d4"
  local sec = colors.secondary or prim
  local time = timeSec or 0
  local s = scale or 1
  surgeProgress = surgeProgress or 0
  runeOverload = runeOverload or 0
  local width = stageWidth or (rx * 4)
  local bottomY = (stageTopY or 0) + (stageHeight or (ry * 12))
  local remaining = math_max(40 * s, bottomY - footY - ry + 24 * s)
  local baseRx = math_max(rx * 2.5, width * 0.68)

  -- 3.2s breathing cycle
  local breath = 0.44 + 0.38 * math_sin(time * 1.96)
  local overloadIntensity = (runeOverload > 0) and math_sin(runeOverload * math_pi) or 0

  -- Reactive Surge / Overload Wave
  local surgeDist = 0
  local surgeAlpha = 0
  local effectiveSurge = math_max(surgeProgress, runeOverload)
  if effectiveSurge > 0 and effectiveSurge <= 1 then
    surgeDist = effectiveSurge * baseRx * 1.15
    surgeAlpha = math_sin(effectiveSurge * math_pi)
    local waveAspect = (ry / rx) * (1 + (surgeDist / baseRx) * 0.42)
    local waveY = footY + (surgeDist / baseRx) * remaining * 0.55

    vg.push()
    vg.setIdentity()
    vg.setAlpha(surgeAlpha * 0.65)
    vg.setStrokeColor(prim)
    vg.setLineWidth(math_max(0.5, 4.5 * surgeAlpha))
    vg.strokeEllipse(cx, waveY, surgeDist, surgeDist * waveAspect, 0, 44)

    vg.setAlpha(surgeAlpha * 0.95)
    vg.setStrokeColor(1, 1, 1, 1)
    vg.setLineWidth(math_max(0.5, 2.4 * surgeAlpha))
    vg.strokeEllipse(cx, waveY, surgeDist, surgeDist * waveAspect, 0, 44)
    vg.pop()
  end

  -- Contact volumetric glow under boots
  local contactGlowAlpha = 0.06 + breath * 0.08 + (surgeAlpha > 0 and surgeAlpha * 0.20 or 0) + overloadIntensity * 0.35
  glow(cx, footY - ry * 0.08, rx * 0.75, ry * 1.4, overloadIntensity > 0.3 and "#ffffff" or prim, contactGlowAlpha)

  if runeOverload > 0 and runeOverload < 0.45 then
    glow(cx, footY, rx * 0.9, ry * 1.6, "#ffffff", overloadIntensity * 0.85)
    glow(cx, footY, rx * 1.1, ry * 1.8, prim, overloadIntensity * 0.55)
  end

  vg.push()
  vg.setIdentity()

  local outerR = rx * 0.88
  local innerR = rx * 0.72
  local aspect = ry / rx

  -- Outer & inner concentric rings
  vg.setStrokeColor((runeOverload > 0 and runeOverload < 0.5) and "#ffffff" or prim)
  vg.setLineWidth((runeOverload > 0 and runeOverload < 0.5) and 2.4 or 1.4)
  vg.setAlpha(math_min(1, 0.20 + breath * 0.36 + (surgeAlpha > 0 and surgeAlpha * 0.35 or 0) + overloadIntensity * 0.45))
  vg.strokeEllipse(cx, footY, outerR, outerR * aspect, 0, 44)

  vg.setStrokeColor(sec)
  vg.setLineWidth(1.0)
  vg.setAlpha(0.16 + breath * 0.26)
  vg.strokeEllipse(cx, footY, innerR, innerR * aspect, 0, 40)

  -- 16 radial ticks
  local rot1 = time * 0.012
  vg.setStrokeColor(prim)
  vg.setLineWidth(1.0)
  vg.setAlpha(0.14 + breath * 0.28)
  for k = 0, 15 do
    local a = (k / 16) * TAU + rot1
    local ca, sa = math_cos(a), math_sin(a)
    vg.beginPath()
    vg.moveTo(cx + ca * innerR, footY + sa * innerR * aspect)
    vg.lineTo(cx + ca * outerR, footY + sa * outerR * aspect)
    vg.stroke()
  end

  -- 8 cardinal & collateral rune glyphs
  local runeOrbit = rx * 0.80
  local rSize = math_max(3.0, rx * 0.038)
  for k = 0, 7 do
    local a = (k / 8) * TAU + rot1 + math_pi / 16
    local gx = cx + math_cos(a) * runeOrbit
    local gy = footY + math_sin(a) * runeOrbit * aspect
    local gDist = math_sqrt((gx - cx) ^ 2 + ((gy - footY) / aspect) ^ 2)
    local gSurge = (surgeDist > 0) and math_max(0, 1 - math_abs(gDist - surgeDist) / 30) or 0
    local gIntensity = math_min(1, 0.25 + breath * 0.50 + gSurge * 0.85)

    vg.setStrokeColor(gSurge > 0.3 and "#ffffff" or prim)
    vg.setLineWidth(gSurge > 0.3 and 1.5 or 1.0)
    vg.setAlpha(gIntensity)
    if k % 2 == 0 then
      vg.beginPath()
      vg.moveTo(gx, gy - rSize * aspect); vg.lineTo(gx + rSize * 0.6, gy)
      vg.lineTo(gx, gy + rSize * aspect); vg.lineTo(gx - rSize * 0.6, gy)
      vg.closePath(); vg.stroke()
      vg.beginPath()
      vg.moveTo(gx, gy - rSize * 1.3 * aspect); vg.lineTo(gx, gy + rSize * 1.3 * aspect)
      vg.stroke()
    else
      vg.beginPath()
      vg.moveTo(gx - rSize * 0.6, gy - rSize * 0.6 * aspect)
      vg.lineTo(gx, gy + rSize * 0.7 * aspect)
      vg.lineTo(gx + rSize * 0.6, gy - rSize * 0.6 * aspect)
      vg.stroke()
      vg.beginPath()
      vg.moveTo(gx, gy - rSize * 0.9 * aspect); vg.lineTo(gx, gy + rSize * 0.7 * aspect)
      vg.stroke()
    end

    vg.setFillColor(gSurge > 0.3 and "#ffffff" or prim)
    vg.setAlpha(math_min(1, gIntensity * 1.2))
    vg.fillCircle(gx, gy, 1.4, 8)
  end

  -- Sacred inscribed octagram
  local octR = rx * 0.52
  local rot2 = -time * 0.008
  vg.setLineWidth(1.0)
  for sq = 0, 1 do
    local sqOff = rot2 + (sq * math_pi) / 4
    vg.setStrokeColor(sq == 0 and prim or sec)
    vg.setAlpha(0.16 + breath * 0.28)
    vg.beginPath()
    for p = 0, 3 do
      local a = (p / 4) * TAU + sqOff
      local px = cx + math_cos(a) * octR
      local py = footY + math_sin(a) * octR * aspect
      if p == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.closePath()
    vg.stroke()
  end

  -- 8 flowing ether ley-lines
  for k = 0, 7 do
    local a = (k / 8) * TAU
    local ca, sa = math_cos(a), math_sin(a)
    local startR = rx * 0.32
    local endR = rx * 0.94
    vg.setStrokeColor(prim)
    vg.setLineWidth(0.8)
    vg.setAlpha(0.12 + breath * 0.22)
    vg.beginPath()
    vg.moveTo(cx + ca * startR, footY + sa * startR * aspect)
    vg.lineTo(cx + ca * endR, footY + sa * endR * aspect)
    vg.stroke()

    local flow = (time * 0.22 + k * 0.125) % 1
    local flowR = startR + (endR - startR) * flow
    local fx = cx + ca * flowR
    local fy = footY + sa * flowR * aspect
    local flowAlpha = math_sin(flow * math_pi) * (0.35 + breath * 0.40)

    vg.setFillColor(1, 1, 1, 1)
    vg.setAlpha(flowAlpha)
    vg.fillCircle(fx, fy, 1.4, 8)
    vg.setFillColor(prim)
    vg.setAlpha(flowAlpha * 0.6)
    vg.fillCircle(fx, fy, 2.8, 10)
  end

  -- Inner delimiting ring
  vg.setStrokeColor(rgbaHex(prim, 0.33))
  vg.setLineWidth(1.1)
  vg.setAlpha(0.25 + breath * 0.35)
  vg.strokeEllipse(cx, footY, rx * 0.32, ry * 0.32, 0, 28)

  -- Carved glowing runes on front faces of tiers 1..3
  for i = 1, 3 do
    local p = DAIS_PROGRESS[i + 1]
    local stepRx = rx + (baseRx - rx) * p
    local stepRy = ry + remaining * 0.42 * p
    local stepY = footY + remaining * 0.58 * p
    local depth = math_min(26 * s, remaining * 0.085) * (1 + i * 0.16)
    local tierBreath = 0.28 + 0.32 * math_sin(time * 1.96 - i * 0.72)

    vg.setStrokeColor(prim)
    vg.setLineWidth(1.0)
    vg.setAlpha(tierBreath * 0.70)
    vg.beginPath()
    vg.ellipse(cx, stepY, stepRx * 0.985, stepRy * 0.985, 0, math_pi * 0.18, math_pi * 0.82, false, 20)
    vg.stroke()

    local numRunes = RUNE_COUNTS[i + 1]
    local sAspect = stepRy / stepRx
    for r = 0, numRunes - 1 do
      local ga = math_pi * (0.24 + (r / (numRunes - 1)) * 0.52)
      local gx = cx + math_cos(ga) * stepRx
      local gy = stepY + math_sin(ga) * stepRy + depth * 0.50
      local stepDist = math_sqrt((gx - cx) ^ 2 + ((gy - footY) / sAspect) ^ 2)
      local stepSurge = (surgeDist > 0) and math_max(0, 1 - math_abs(stepDist - surgeDist) / 32) or 0
      local stepAlpha = math_min(1, tierBreath + stepSurge * 0.92)

      vg.setStrokeColor(stepSurge > 0.35 and "#ffffff" or prim)
      vg.setLineWidth(stepSurge > 0.35 and 1.5 or 1.0)
      vg.setAlpha(stepAlpha)
      drawRune(gx, gy, math_min(3.8 * s, depth * 0.25), r + i * 3)

      vg.setFillColor(stepSurge > 0.35 and "#ffffff" or prim)
      vg.setAlpha(math_min(1, stepAlpha * 1.15))
      vg.fillCircle(gx, gy, math_max(0.8, 1.2 * s), 8)
    end
  end

  vg.pop()
end

function M.drawDesktopGroundMist(x, y, width, height, footY, colors, timeSec, displacement)
  if width <= 0 or height <= 0 then return end
  colors = colors or { primary = "#f1c40f" }
  local prim = colors.primary or "#f1c40f"
  timeSec = timeSec or 0
  displacement = displacement or 0

  local bottomY = y + height
  local floorHeight = math_max(24, bottomY - footY)

  local prevSx, prevSy, prevSw, prevSh = love.graphics.getScissor()
  love.graphics.intersectScissor(math_floor(x), math_floor(y), math_ceil(width), math_ceil(height))

  for band = 0, 2 do
    for i = 0, 3 do
      local phase = i * 2.4 + band * 1.8
      local mx = x + width * (0.08 + i * 0.28) + math_sin(timeSec * 0.10 + phase) * width * 0.08
      local my = footY + floorHeight * (0.32 + band * 0.27) + math_cos(timeSec * 0.13 + phase) * floorHeight * 0.035
      local mistH = math_max(9, math_min(44, floorHeight * (0.065 + band * 0.018)))
      local alpha = (0.12 + band * 0.045) * (0.85 + math_sin(timeSec * 0.16 + phase) * 0.15)

      if displacement > 0 then
        local pushDir = (mx >= x + width * 0.5) and 1 or -1
        mx = mx + pushDir * displacement * width * 0.44
        alpha = alpha * math_max(0.05, 1 - displacement * 0.85)
      elseif displacement < 0 then
        local pullDir = (mx >= x + width * 0.5) and -1 or 1
        mx = mx + pullDir * math_abs(displacement) * width * 0.22
        alpha = alpha * (1 + math_abs(displacement) * 0.4)
      end

      glow(mx, my, width * (0.22 + (i % 2) * 0.06), mistH, "#a0b3c6", alpha)
      glow(mx + width * 0.06, my - mistH * 0.35, width * 0.17, mistH * 0.65, prim, alpha * 0.22)
    end
  end

  if prevSx then
    love.graphics.setScissor(prevSx, prevSy, prevSw, prevSh)
  else
    love.graphics.setScissor()
  end
end

function M.getCacheStats()
  local bc, rc, dc = 0, 0, 0
  for _ in pairs(backdropCaches) do bc = bc + 1 end
  for _ in pairs(rosetteCaches) do rc = rc + 1 end
  for _ in pairs(daisCaches) do dc = dc + 1 end
  return { backdrop = bc, rosette = rc, dais = dc }
end

function M.clearCaches()
  backdropCaches = {}
  rosetteCaches = {}
  daisCaches = {}
  puffCache = {}
end

return M
