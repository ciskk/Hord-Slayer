-- Reusable 1:1 Astrolábio das Almas vector primitives, icons & offscreen caches
-- Zero-GC gradient descriptors, pre-compiled stops, zero missing TTF glyphs.

local lg = love.graphics
local theme = require("src.ui.theme")
local widgets = require("src.ui.widgets")
local vg = require("src.render.vg")
local csw = require("src.ui.screens.charSelectWidgets")

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local floor = math.floor
local ceil = math.ceil
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

local M = {}

-- Pre-compiled gradient stops (zero allocations per frame)
local function makeDesc(kind, stops)
  local c = vg.compileStops(stops)
  return {
    type = kind, -- 1 = linear, 2 = radial
    x0 = 0, y0 = 0, x1 = 0, y1 = 0,
    r0 = 0, r1 = 1,
    stopCount = c.stopCount,
    stops = c.stops,
    colors = c.colors,
    stopsId = c.stopsId,
  }
end

local GRAD_BG = makeDesc(2, {
  { 0.00, { 26/255, 14/255, 52/255, 0.72 } },
  { 0.55, { 8/255,  16/255, 36/255, 0.88 } },
  { 1.00, { 4/255,  5/255,  8/255,  0.98 } },
})

local GRAD_VP_BASE = makeDesc(2, {
  { 0.00, { 18/255, 28/255, 54/255, 0.42 } },
  { 1.00, { 5/255,  8/255,  18/255, 0.94 } },
})

local GRAD_NEB_GUERRA = makeDesc(2, {
  { 0.00, { 231/255, 76/255, 60/255, 0.17 } },
  { 1.00, { 231/255, 76/255, 60/255, 0.00 } },
})

local GRAD_NEB_DESTINO = makeDesc(2, {
  { 0.00, { 168/255, 85/255, 247/255, 0.19 } },
  { 1.00, { 168/255, 85/255, 247/255, 0.00 } },
})

local GRAD_NEB_EGIDE = makeDesc(2, {
  { 0.00, { 46/255, 204/255, 113/255, 0.17 } },
  { 1.00, { 46/255, 204/255, 113/255, 0.00 } },
})

local GRAD_NEB_CYAN = makeDesc(2, {
  { 0.00, { 0/255, 245/255, 212/255, 0.12 } },
  { 1.00, { 0/255, 245/255, 212/255, 0.00 } },
})

local GRAD_PILLAR = makeDesc(2, {
  { 0.00, { 26/255, 14/255, 52/255, 0.74 } },
  { 0.60, { 8/255,  16/255, 32/255, 0.88 } },
  { 1.00, { 4/255,  5/255,  8/255,  0.96 } },
})

local GRAD_DOSSIER = makeDesc(2, {
  { 0.00, { 22/255, 16/255, 44/255, 0.88 } },
  { 0.60, { 8/255,  14/255, 28/255, 0.95 } },
  { 1.00, { 4/255,  6/255,  12/255, 0.98 } },
})

local GRAD_CORE = makeDesc(2, {
  { 0.00, { 36/255, 22/255, 60/255, 1.00 } },
  { 0.70, { 12/255, 18/255, 36/255, 1.00 } },
  { 1.00, { 4/255,  6/255,  14/255, 1.00 } },
})

local GRAD_NODE_DEFAULT = makeDesc(2, {
  { 0.00, { 28/255, 39/255, 68/255, 1.00 } },
  { 1.00, { 10/255, 15/255, 30/255, 1.00 } },
})

local GRAD_NODE_MAX_GUERRA = makeDesc(2, {
  { 0.00, { 68/255, 20/255, 20/255, 1.00 } },
  { 1.00, { 22/255, 7/255,  7/255,  1.00 } },
})

local GRAD_NODE_MAX_EGIDE = makeDesc(2, {
  { 0.00, { 14/255, 52/255, 34/255, 1.00 } },
  { 1.00, { 6/255,  23/255, 15/255, 1.00 } },
})

local GRAD_NODE_MAX_DESTINO = makeDesc(2, {
  { 0.00, { 47/255, 20/255, 66/255, 1.00 } },
  { 1.00, { 18/255, 6/255,  26/255, 1.00 } },
})

local GRAD_SOCKET = makeDesc(2, {
  { 0.00, { 30/255, 40/255, 70/255, 1.00 } },
  { 1.00, { 10/255, 14/255, 28/255, 1.00 } },
})

local GRAD_FORGE_READY = makeDesc(1, {
  { 0.00, { 255/255, 243/255, 176/255, 1.00 } },
  { 0.22, { 255/255, 209/255, 102/255, 1.00 } },
  { 0.55, { 243/255, 156/255, 18/255,  1.00 } },
  { 0.82, { 230/255, 126/255, 34/255,  1.00 } },
  { 1.00, { 211/255, 84/255,  0/255,   1.00 } },
})

local GRAD_FORGE_DISABLED = makeDesc(1, {
  { 0.00, { 26/255, 35/255, 58/255, 0.94 } },
  { 1.00, { 13/255, 18/255, 32/255, 0.97 } },
})

local GRAD_RETURN = makeDesc(1, {
  { 0.00, { 0/255,   245/255, 212/255, 1.00 } },
  { 0.60, { 9/255,   132/255, 227/255, 1.00 } },
  { 1.00, { 0/255,   206/255, 201/255, 1.00 } },
})

local GRAD_INFO_CARD = makeDesc(1, {
  { 0.00, { 14/255, 20/255, 38/255, 0.90 } },
  { 1.00, { 8/255,  12/255, 24/255, 0.95 } },
})

local GRAD_TAB_ALL = makeDesc(1, {
  { 0.00, { 0/255,   245/255, 212/255, 0.24 } },
  { 1.00, { 9/255,   132/255, 227/255, 0.28 } },
})

local GRAD_TAB_GUERRA = makeDesc(1, {
  { 0.00, { 231/255, 76/255,  60/255,  0.26 } },
  { 1.00, { 192/255, 57/255,  43/255,  0.24 } },
})

local GRAD_TAB_EGIDE = makeDesc(1, {
  { 0.00, { 46/255,  204/255, 113/255, 0.26 } },
  { 1.00, { 39/255,  174/255, 96/255,  0.24 } },
})

local GRAD_TAB_DESTINO = makeDesc(1, {
  { 0.00, { 168/255, 85/255,  247/255, 0.26 } },
  { 1.00, { 142/255, 68/255,  173/255, 0.24 } },
})

local GRAD_DRAWER_BG = makeDesc(2, {
  { 0.00, { 26/255, 16/255, 48/255, 0.96 } },
  { 0.70, { 8/255,  14/255, 28/255, 0.98 } },
  { 1.00, { 4/255,  6/255,  12/255, 1.00 } },
})

M.GRAD_PILLAR = GRAD_PILLAR
M.GRAD_DOSSIER = GRAD_DOSSIER
M.GRAD_INFO_CARD = GRAD_INFO_CARD
M.GRAD_TAB_ALL = GRAD_TAB_ALL
M.GRAD_TAB_GUERRA = GRAD_TAB_GUERRA
M.GRAD_TAB_EGIDE = GRAD_TAB_EGIDE
M.GRAD_TAB_DESTINO = GRAD_TAB_DESTINO
M.GRAD_DRAWER_BG = GRAD_DRAWER_BG

local DASH_OUTER = { 6, 6 }
local DASH_INNER = { 2, 5 }
local DASH_LOCKED = { 2, 4 }
local DASH_AVAIL = { 5, 4 }
local DASH_ACTIVE = { 8, 4 }
local DASH_CORE = { 4, 4 }
local DASH_NODE_LOCK = { 3, 3 }

-- Offscreen caches
local _bgCanvas = nil
local _bgW, _bgH = 0, 0
local _nebulaCanvas = nil
local _nebW, _nebH = 0, 0

-- Deterministic subtle dust stars for the star map
local DUST_STARS = {}
do
  local seed = 918273
  local function rnd()
    seed = (seed * 1664525 + 1013904223) % 4294967296
    return seed / 4294967296
  end
  for i = 1, 56 do
    DUST_STARS[i] = {
      u = rnd(),
      v = rnd(),
      r = 0.6 + rnd() * 1.15,
      a = 0.10 + rnd() * 0.28,
      tint = (i % 5 == 0) and { 0, 0.96, 0.83 }
          or ((i % 7 == 0) and { 0.75, 0.52, 0.99 }
          or ((i % 11 == 0) and { 1, 0.82, 0.40 } or { 0.85, 0.90, 1.0 })),
    }
  end
end

local function bakeBackdrop(viewW, viewH)
  if _bgCanvas then _bgCanvas:release() end
  _bgW, _bgH = max(1, floor(viewW)), max(1, floor(viewH))
  _bgCanvas = lg.newCanvas(_bgW, _bgH, { msaa = 0, dpiscale = 1 })

  local prevCanvas = lg.getCanvas()
  local sx, sy, sw, sh = lg.getScissor()
  lg.setScissor()
  lg.setCanvas({ _bgCanvas, stencil = true })
  lg.clear(0, 0, 0, 1)

  vg.push()
  vg.setIdentity()
  local cx, cy = _bgW * 0.5, _bgH * 0.25
  local maxR = max(_bgW, _bgH) * 0.78
  GRAD_BG.x0, GRAD_BG.y0, GRAD_BG.r0 = cx, cy, 0
  GRAD_BG.x1, GRAD_BG.y1, GRAD_BG.r1 = cx, cy, maxR
  vg.setFillGradient(GRAD_BG)
  vg.beginPath()
  vg.rect(0, 0, _bgW, _bgH)
  vg.fill()
  vg.setFillGradient(nil)
  vg.pop()

  -- Celestial veil mesh (.astrolabe-stasis-veil): 28x28 dots + 56px horizontal hairlines
  lg.setColor(0, 245/255, 212/255, 0.048)
  for y = 14, _bgH, 28 do
    for x = 14, _bgW, 28 do
      lg.rectangle("fill", x, y, 1.5, 1.5)
    end
  end
  lg.setColor(168/255, 85/255, 247/255, 0.025)
  lg.setLineWidth(1)
  for y = 56, _bgH, 56 do
    lg.line(0, y + 0.5, _bgW, y + 0.5)
  end

  lg.setCanvas(prevCanvas)
  if sx then lg.setScissor(sx, sy, sw, sh) else lg.setScissor() end
end

function M.drawBackdrop(viewW, viewH)
  local w, h = max(1, floor(viewW)), max(1, floor(viewH))
  if not _bgCanvas or _bgW ~= w or _bgH ~= h then
    bakeBackdrop(w, h)
  end
  lg.setShader()
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(1, 1, 1, 1)
  lg.draw(_bgCanvas, 0, 0)
  lg.setBlendMode("alpha", "alphamultiply")
end

local function bakeNebula(vpW, vpH)
  if _nebulaCanvas then _nebulaCanvas:release() end
  _nebW, _nebH = max(1, floor(vpW)), max(1, floor(vpH))
  _nebulaCanvas = lg.newCanvas(_nebW, _nebH, { msaa = 0, dpiscale = 1 })

  local prevCanvas = lg.getCanvas()
  local sx, sy, sw, sh = lg.getScissor()
  lg.setScissor()
  lg.setCanvas({ _nebulaCanvas, stencil = true })
  lg.clear(6/255, 10/255, 20/255, 0.94)

  vg.push()
  vg.setIdentity()

  -- Base radial vignette
  GRAD_VP_BASE.x0, GRAD_VP_BASE.y0, GRAD_VP_BASE.r0 = _nebW * 0.5, _nebH * 0.5, 0
  GRAD_VP_BASE.x1, GRAD_VP_BASE.y1, GRAD_VP_BASE.r1 = _nebW * 0.5, _nebH * 0.5, max(_nebW, _nebH) * 0.62
  vg.setFillGradient(GRAD_VP_BASE)
  vg.beginPath(); vg.rect(0, 0, _nebW, _nebH); vg.fill()

  local function blob(desc, u, v, rFrac)
    local bx, by = _nebW * u, _nebH * v
    local br = max(_nebW, _nebH) * rFrac
    desc.x0, desc.y0, desc.r0 = bx, by, 0
    desc.x1, desc.y1, desc.r1 = bx, by, br
    vg.setFillGradient(desc)
    vg.beginPath(); vg.rect(0, 0, _nebW, _nebH); vg.fill()
  end

  -- Exact 4 nebula radial blobs from talents.css:545-548
  blob(GRAD_NEB_GUERRA,  0.25, 0.30, 0.45)
  blob(GRAD_NEB_DESTINO, 0.75, 0.30, 0.48)
  blob(GRAD_NEB_EGIDE,   0.35, 0.75, 0.45)
  blob(GRAD_NEB_CYAN,    0.50, 0.50, 0.40)

  vg.setFillGradient(nil)
  vg.pop()

  -- Subtle celestial dust stars
  for i = 1, #DUST_STARS do
    local s = DUST_STARS[i]
    lg.setColor(s.tint[1], s.tint[2], s.tint[3], s.a)
    lg.circle("fill", s.u * _nebW, s.v * _nebH, s.r, 8)
  end

  lg.setCanvas(prevCanvas)
  if sx then lg.setScissor(sx, sy, sw, sh) else lg.setScissor() end
end

function M.drawNebula(vpX, vpY, vpW, vpH, clock)
  local w, h = max(1, floor(vpW)), max(1, floor(vpH))
  if not _nebulaCanvas or _nebW ~= w or _nebH ~= h then
    bakeNebula(w, h)
  end
  local breath = 0.84 + 0.14 * sin((clock or 0) * 0.52)
  lg.setShader()
  lg.setColor(6/255, 10/255, 20/255, 0.94)
  lg.rectangle("fill", vpX, vpY, vpW, vpH, 8, 8)
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(breath, breath, breath, breath)
  lg.draw(_nebulaCanvas, vpX, vpY)
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
end

-- Helper to fill rounded rect with a compiled gradient descriptor
function M.fillGradRoundRect(x, y, w, h, r, desc, x0, y0, r0, x1, y1, r1)
  vg.push()
  vg.setIdentity()
  desc.x0 = x0 or (x + w * 0.5)
  desc.y0 = y0 or (y + h * 0.15)
  desc.r0 = r0 or 0
  desc.x1 = x1 or (x + w * 0.5)
  desc.y1 = y1 or (y + h * 0.15)
  desc.r1 = r1 or max(w, h) * 0.8
  vg.setFillGradient(desc)
  vg.roundRect("fill", x, y, w, h, r)
  vg.setFillGradient(nil)
  vg.pop()
end

-- 6-vertex top-left & bottom-right chamfer panel matching CSS clip-path
function M.drawChamferPanel(x, y, w, h, cut, fillCol, borderCol, lineW, gradDesc)
  local c = min(cut or 6, min(w, h) * 0.45)
  if gradDesc then
    vg.push()
    vg.setIdentity()
    gradDesc.x0, gradDesc.y0 = x, y
    gradDesc.x1, gradDesc.y1 = x + w, y + h
    vg.setFillGradient(gradDesc)
    vg.beginPath()
    vg.moveTo(x + c, y)
    vg.lineTo(x + w, y)
    vg.lineTo(x + w, y + h - c)
    vg.lineTo(x + w - c, y + h)
    vg.lineTo(x, y + h)
    vg.lineTo(x, y + c)
    vg.closePath()
    vg.fill()
    vg.setFillGradient(nil)
    vg.pop()
  elseif fillCol then
    lg.setColor(fillCol[1], fillCol[2], fillCol[3], fillCol[4] or 1)
    lg.polygon("fill", x + c, y, x + w, y, x + w, y + h - c, x + w - c, y + h, x, y + h, x, y + c)
  end
  if borderCol then
    lg.setColor(borderCol[1], borderCol[2], borderCol[3], borderCol[4] or 1)
    lg.setLineWidth(lineW or 1)
    lg.polygon("line", x + c, y, x + w, y, x + w, y + h - c, x + w - c, y + h, x, y + h, x, y + c)
    lg.setLineWidth(1)
  end
end

-- Crisp 24x24 vector icons (zero missing TTF glyphs)
function M.drawIcon(kind, cx, cy, size, col, alpha)
  local r, g, b = col[1], col[2], col[3]
  local a = (alpha or 1) * (col[4] or 1)
  local s = (size or 16) / 24

  lg.push()
  lg.translate(cx - 12 * s, cy - 12 * s)
  lg.scale(s, s)
  lg.setColor(r, g, b, a)

  if kind == "bolt" or kind == "stat_dmg" then
    if kind == "stat_dmg" then
      lg.polygon("fill", 12, 1, 15, 9, 12, 12, 9, 9)
      lg.polygon("fill", 23, 12, 15, 15, 12, 12, 15, 9)
      lg.polygon("fill", 12, 23, 9, 15, 12, 12, 15, 15)
      lg.polygon("fill", 1, 12, 9, 9, 12, 12, 9, 15)
    else
      -- Split bolt into two convex triangles for clean triangulation
      lg.polygon("fill", 13, 1, 4, 14, 12, 14)
      lg.polygon("fill", 13, 1, 12, 14, 13, 9)
      lg.polygon("fill", 11, 10, 20, 9, 9, 23)
      lg.polygon("fill", 11, 10, 13, 9, 20, 9)
    end
  elseif kind == "codex" then
    lg.setLineWidth(2.0)
    lg.rectangle("line", 5, 3, 14, 18, 2, 2)
    lg.line(9, 8, 15, 8)
    lg.line(9, 12, 15, 12)
    lg.line(9, 16, 13, 16)
  elseif kind == "purify" then
    lg.setLineWidth(2.2)
    lg.arc("line", "open", 12, 12, 7.6, -0.35, TAU - 1.15, 20)
    lg.line(18.5, 4, 19, 8.8, 14.2, 8.8)
  elseif kind == "consecration" then
    lg.setLineWidth(1.9)
    lg.circle("line", 12, 12, 9, 22)
    lg.polygon("fill", 12, 6, 13.6, 10.4, 12, 12, 10.4, 10.4)
    lg.polygon("fill", 18, 12, 13.6, 13.6, 12, 12, 13.6, 10.4)
    lg.polygon("fill", 12, 18, 10.4, 13.6, 12, 12, 13.6, 13.6)
    lg.polygon("fill", 6, 12, 10.4, 10.4, 12, 12, 10.4, 13.6)
  elseif kind == "soul_gem" then
    lg.setLineWidth(2.1)
    lg.polygon("line", 12, 1.5, 17.5, 6.2, 17.5, 17.8, 12, 22.5, 6.5, 17.8, 6.5, 6.2)
    lg.polygon("fill", 12, 5.5, 15, 8.5, 15, 15.5, 12, 18.5, 9, 15.5, 9, 8.5)
  elseif kind == "const_guerra" then
    lg.setLineWidth(2.4)
    lg.line(5, 19, 19, 5)
    lg.line(19, 19, 5, 5)
    lg.setLineWidth(2.0)
    lg.line(14.5, 4.5, 19.5, 9.5)
    lg.line(4.5, 9.5, 9.5, 4.5)
    lg.line(4.5, 14.5, 9.5, 19.5)
    lg.line(14.5, 19.5, 19.5, 14.5)
  elseif kind == "const_egide" then
    lg.setLineWidth(2.0)
    lg.polygon("line", 12, 2.5, 20, 6, 19, 14, 12, 21.5, 5, 14, 4, 6)
    lg.circle("fill", 12, 11.5, 3.0, 14)
  elseif kind == "const_destino" then
    lg.setLineWidth(1.9)
    lg.circle("line", 12, 12, 5.8, 20)
    lg.circle("fill", 12, 12, 2.4, 12)
    lg.push()
    lg.translate(12, 12)
    lg.rotate(-0.52)
    lg.ellipse("line", 0, 0, 10.2, 3.6, 22)
    lg.pop()
  elseif kind == "keystone_crown" then
    lg.setLineWidth(1.9)
    lg.polygon("line", 3.5, 6, 8.5, 10.5, 12, 3.5, 15.5, 10.5, 20.5, 6, 18.8, 16.5, 5.2, 16.5)
    lg.rectangle("fill", 5, 17, 14, 3.8, 1, 1)
    lg.circle("fill", 12, 12.2, 2.0, 12)
  elseif kind == "arrow_right" then
    lg.setLineWidth(2.5)
    lg.line(4, 12, 20, 12)
    lg.line(14, 6.5, 20, 12, 14, 17.5)
  elseif kind == "locate" then
    lg.setLineWidth(2.2)
    lg.circle("line", 12, 12, 4.2, 16)
    lg.line(12, 2, 12, 6.5)
    lg.line(12, 17.5, 12, 22)
    lg.line(2, 12, 6.5, 12)
    lg.line(17.5, 12, 22, 12)
  elseif kind == "stat_crit" then
    lg.setLineWidth(2.1)
    lg.circle("line", 12, 12, 7.2, 20)
    lg.circle("fill", 12, 12, 2.4, 12)
  elseif kind == "stat_hp" then
    lg.circle("fill", 8.2, 8.8, 4.4, 14)
    lg.circle("fill", 15.8, 8.8, 4.4, 14)
    lg.polygon("fill", 4.1, 10.4, 19.9, 10.4, 12, 20.5)
  elseif kind == "stat_armor" then
    lg.setLineWidth(2.1)
    lg.polygon("line", 12, 2.5, 19.8, 5.8, 19.8, 11.8, 12, 21.2, 4.2, 11.8, 4.2, 5.8)
  elseif kind == "stat_spd" then
    lg.setLineWidth(2.3)
    lg.line(5, 18, 10.5, 12, 15.5, 13, 19.5, 6.5)
    lg.line(14.5, 6.5, 19.5, 6.5, 19.5, 11.5)
    lg.circle("fill", 14.5, 5.2, 2.0, 12)
  elseif kind == "stat_util" then
    lg.setLineWidth(2.0)
    lg.circle("line", 12, 12, 8.2, 20)
    lg.polygon("fill", 12, 6.2, 13.5, 10.5, 12, 12, 10.5, 10.5)
    lg.polygon("fill", 17.8, 12, 13.5, 13.5, 12, 12, 13.5, 10.5)
    lg.polygon("fill", 12, 17.8, 10.5, 13.5, 12, 12, 13.5, 13.5)
    lg.polygon("fill", 6.2, 12, 10.5, 10.5, 12, 12, 10.5, 13.5)
  elseif kind == "sparkle" then
    lg.polygon("fill", 12, 2, 13.9, 10.1, 12, 12, 10.1, 10.1)
    lg.polygon("fill", 22, 12, 13.9, 13.9, 12, 12, 13.9, 10.1)
    lg.polygon("fill", 12, 22, 10.1, 13.9, 12, 12, 13.9, 13.9)
    lg.polygon("fill", 2, 12, 10.1, 10.1, 12, 12, 10.1, 13.9)
  end

  lg.pop()
  lg.setLineWidth(1)
end

-- Rotating armillary rings & faded celestial axes
function M.drawArmillaryRings(cx, cy, vpW, vpH, scale, clock, alphaMul)
  local am = alphaMul or 1
  local sc = scale or 1
  local base = min(vpW, vpH)

  -- Horizontal & Vertical fade axes
  local hw = vpW * 0.45 * sc
  local hh = vpH * 0.45 * sc
  local segs = 10
  lg.setLineWidth(1)
  for i = 0, segs - 1 do
    local t0 = i / segs
    local t1 = (i + 1) / segs
    local fa = (1 - math.abs((t0 + t1) * 0.5 - 0.5) * 2) * 0.13 * am
    lg.setColor(0, 245/255, 212/255, fa)
    lg.line(cx - hw + hw * 2 * t0, cy, cx - hw + hw * 2 * t1, cy)
    lg.line(cx, cy - hh + hh * 2 * t0, cx, cy - hh + hh * 2 * t1)
  end

  local rOuter = min(base * 0.42, 240) * sc
  local rMid   = min(base * 0.30, 170) * sc
  local rInner = min(base * 0.18, 100) * sc

  vg.push()
  vg.setIdentity()

  -- Outer ring: dashed cyan, CW 120s
  vg.setLineDash(DASH_OUTER)
  vg.setLineDashOffset((clock or 0) * 6)
  vg.setStrokeColor(0, 245/255, 212/255, 0.18 * am)
  vg.setLineWidth(1.05)
  vg.strokeCircle(cx, cy, rOuter, 72)

  -- Mid ring: solid subtle gold + brighter side arcs, CCW 90s
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)
  vg.setStrokeColor(255/255, 209/255, 102/255, 0.12 * am)
  vg.setLineWidth(1.0)
  vg.strokeCircle(cx, cy, rMid, 64)

  local aMid = -((clock or 0) * (TAU / 90))
  vg.setStrokeColor(255/255, 209/255, 102/255, 0.30 * am)
  vg.setLineWidth(1.25)
  vg.beginPath(); vg.arc(cx, cy, rMid, aMid - 0.55, aMid + 0.55, false, 20); vg.stroke()
  vg.beginPath(); vg.arc(cx, cy, rMid, aMid + PI - 0.55, aMid + PI + 0.55, false, 20); vg.stroke()

  -- Inner ring: dotted amethyst, CW 60s
  vg.setLineDash(DASH_INNER)
  vg.setLineDashOffset(-(clock or 0) * 4)
  vg.setStrokeColor(168/255, 85/255, 247/255, 0.24 * am)
  vg.setLineWidth(1.1)
  vg.strokeCircle(cx, cy, rInner, 52)

  vg.setLineDash(nil)
  vg.setLineDashOffset(0)
  vg.pop()
end

-- Cosmic filament line with locked / available / active (animated dash flow)
function M.drawFilament(x1, y1, x2, y2, state, branchCol, dimmed, clock)
  local dimMul = dimmed and 0.12 or 1.0

  vg.push()
  vg.setIdentity()
  vg.setLineCap("round")

  if state == "active" then
    -- Wide soft glow pass
    vg.setLineDash(nil)
    vg.setStrokeColor(branchCol[1], branchCol[2], branchCol[3], 0.22 * dimMul)
    vg.setLineWidth(5.4)
    vg.beginPath(); vg.moveTo(x1, y1); vg.lineTo(x2, y2); vg.stroke()

    -- Flowing dashed core (1.8s cycle over 24px -> 13.33px/s)
    vg.setLineDash(DASH_ACTIVE)
    vg.setLineDashOffset(-((clock or 0) * 13.33) % 24)
    vg.setStrokeColor(branchCol[1], branchCol[2], branchCol[3], 0.98 * dimMul)
    vg.setLineWidth(2.3)
    vg.beginPath(); vg.moveTo(x1, y1); vg.lineTo(x2, y2); vg.stroke()
  elseif state == "available" then
    vg.setLineDash(DASH_AVAIL)
    vg.setLineDashOffset(0)
    vg.setStrokeColor(51/255, 78/255, 104/255, 0.78 * dimMul)
    vg.setLineWidth(1.8)
    vg.beginPath(); vg.moveTo(x1, y1); vg.lineTo(x2, y2); vg.stroke()
  else
    vg.setLineDash(DASH_LOCKED)
    vg.setLineDashOffset(0)
    vg.setStrokeColor(22/255, 32/255, 50/255, 0.42 * dimMul)
    vg.setLineWidth(1.1)
    vg.beginPath(); vg.moveTo(x1, y1); vg.lineTo(x2, y2); vg.stroke()
  end

  vg.setLineDash(nil)
  vg.setLineDashOffset(0)
  vg.pop()
end

-- Central 84x84 (mobile 58x58) Essence Core Sphere
function M.drawEssenceCore(cx, cy, r, goldStr, essenceLabel, clock, isMobile)
  local sc = isMobile and (r / 29) or (r / 42)
  local ringR = r + (isMobile and 5 or 8) * sc

  -- Soft outer cyan aura
  lg.setColor(0, 245/255, 212/255, 0.08)
  lg.circle("fill", cx, cy, r + 14 * sc, 36)
  lg.setColor(0, 245/255, 212/255, 0.14)
  lg.circle("fill", cx, cy, r + 6 * sc, 36)

  -- Dashed rotating outer ring (22s period)
  vg.push()
  vg.setIdentity()
  vg.setLineDash(DASH_CORE)
  vg.setLineDashOffset(-((clock or 0) * (ringR * TAU / 22)))
  vg.setStrokeColor(0, 245/255, 212/255, 0.48)
  vg.setLineWidth(1.15)
  vg.strokeCircle(cx, cy, ringR, 44)
  vg.setLineDash(nil)
  vg.setLineDashOffset(0)

  -- Radial core sphere
  GRAD_CORE.x0, GRAD_CORE.y0, GRAD_CORE.r0 = cx, cy, 0
  GRAD_CORE.x1, GRAD_CORE.y1, GRAD_CORE.r1 = cx, cy, r
  vg.setFillGradient(GRAD_CORE)
  vg.fillCircle(cx, cy, r, 40)
  vg.setFillGradient(nil)
  vg.pop()

  -- Inner glow border
  lg.setColor(0, 245/255, 212/255, 0.22)
  lg.setLineWidth(4.0)
  lg.circle("line", cx, cy, r - 2.0, 40)
  lg.setColor(0, 245/255, 212/255, 0.78)
  lg.setLineWidth(1.8)
  lg.circle("line", cx, cy, r, 40)
  lg.setLineWidth(1)

  -- Label & value
  local lf = theme.font("outfit", max(6, (isMobile and 6.5 or 8.0) * sc), 800)
  lg.setFont(lf)
  lg.setColor(0, 245/255, 212/255, 0.96)
  lg.printf(essenceLabel, cx - r, cy - (isMobile and 12 or 16) * sc, r * 2, "center")

  local vf = theme.font("cinzel", max(8, (isMobile and 9.5 or 11.5) * sc), 900)
  local iconSz = (isMobile and 9.5 or 11.5) * sc
  local gap = 3 * sc
  local tw = iconSz + gap + vf:getWidth(goldStr)
  local sx = cx - tw * 0.5
  local vy = cy + (isMobile and 1 or 2) * sc
  M.drawIcon("soul_gem", sx + iconSz * 0.5, vy + vf:getHeight() * 0.48, iconSz, { 241/255, 196/255, 15/255 }, 1)
  lg.setFont(vf)
  lg.setColor(0, 245/255, 212/255, 0.35)
  lg.print(goldStr, sx + iconSz + gap + 0.8, vy + 0.8)
  lg.setColor(1, 1, 1, 1)
  lg.print(goldStr, sx + iconSz + gap, vy)
end

-- Node body helper (returns gradient descriptor for maxed/default)
function M.getNodeGrad(constellation, isMax)
  if isMax then
    if constellation == "guerra" then return GRAD_NODE_MAX_GUERRA
    elseif constellation == "egide" then return GRAD_NODE_MAX_EGIDE
    elseif constellation == "destino" then return GRAD_NODE_MAX_DESTINO end
  end
  return GRAD_NODE_DEFAULT
end

-- Draw dashed circle helper for locked nodes
function M.strokeDashedCircle(cx, cy, r, col, alpha, lw)
  vg.push()
  vg.setIdentity()
  vg.setLineDash(DASH_NODE_LOCK)
  vg.setLineDashOffset(0)
  vg.setStrokeColor(col[1], col[2], col[3], alpha)
  vg.setLineWidth(lw or 1.6)
  vg.strokeCircle(cx, cy, r, 32)
  vg.setLineDash(nil)
  vg.pop()
end

-- Gold hero CTA: FUNDIR ALMAS • [gem] cost (or disabled states)
function M.drawForgeHeroButton(id, x, y, w, h, state, labelText, costStr, clock, onClick)
  local isReady = (state == "ready")
  local hit = widgets.registerRect(id, x, y, w, h, isReady and onClick or nil)
  local lift = (isReady and hit.hovered) and -2 or 0
  local by = y + lift
  local rad = 8

  -- Outer glow
  if isReady then
    local ga = hit.hovered and 0.42 or 0.24
    lg.setColor(243/255, 156/255, 18/255, ga * 0.42)
    lg.rectangle("fill", x - 5, by - 4, w + 10, h + 8, rad + 4, rad + 4)
    lg.setColor(255/255, 209/255, 102/255, ga)
    lg.rectangle("fill", x - 2, by - 2, w + 4, h + 4, rad + 2, rad + 2)
  end

  -- Drop shadow
  lg.setColor(0, 0, 0, 0.55)
  lg.rectangle("fill", x, by + 3, w, h, rad, rad)

  -- Gradient body
  local desc = isReady and GRAD_FORGE_READY or GRAD_FORGE_DISABLED
  vg.push()
  vg.setIdentity()
  desc.x0, desc.y0 = x, by
  desc.x1, desc.y1 = x + w, by + h
  vg.setFillGradient(desc)
  vg.roundRect("fill", x, by, w, h, rad)
  vg.setFillGradient(nil)
  vg.pop()

  if isReady then
    if hit.hovered then
      lg.setColor(1, 1, 1, 0.14)
      lg.rectangle("fill", x, by, w, h, rad, rad)
    end
    csw.drawShimmerSweep(x, by, w, h, rad, clock, 3.0, { 1, 1, 1 }, 0.48)
    lg.setColor(1, 1, 1, 0.65)
    lg.setLineWidth(1.0)
    lg.line(x + rad, by + 1.2, x + w - rad, by + 1.2)
    lg.setColor(255/255, 209/255, 102/255, 1)
    lg.setLineWidth(1.5)
    lg.rectangle("line", x, by, w, h, rad, rad)
  else
    lg.setColor(1, 1, 1, 0.10)
    lg.setLineWidth(1.0)
    lg.line(x + rad, by + 1.2, x + w - rad, by + 1.2)
    lg.setColor(1, 1, 1, 0.15)
    lg.setLineWidth(1.4)
    lg.rectangle("line", x, by, w, h, rad, rad)
  end
  lg.setLineWidth(1)

  -- Content centered
  local fSize = min(13, max(10, floor(w * 0.032)))
  local f = theme.font("cinzel", fSize, 900)
  lg.setFont(f)
  local txtCol = isReady and { 4/255, 5/255, 8/255 } or { 148/255, 163/255, 184/255 }

  if isReady then
    local iconSz = 14
    local gemSz = 13
    local lblW = f:getWidth(labelText)
    local costW = costStr and f:getWidth(costStr) or 0
    local totalW = iconSz + 6 + lblW + (costStr and (6 + gemSz + 4 + costW) or 0)
    local sx = x + (w - totalW) * 0.5
    local cy = by + h * 0.5
    M.drawIcon("bolt", sx + iconSz * 0.5, cy, iconSz, txtCol, 1)
    lg.setColor(txtCol[1], txtCol[2], txtCol[3], 1)
    lg.print(labelText, sx + iconSz + 6, cy - f:getHeight() * 0.5)
    if costStr then
      local gx = sx + iconSz + 6 + lblW + 6
      M.drawIcon("soul_gem", gx + gemSz * 0.5, cy, gemSz, { 61/255, 30/255, 0 }, 0.96)
      lg.setColor(txtCol[1], txtCol[2], txtCol[3], 1)
      lg.print(costStr, gx + gemSz + 4, cy - f:getHeight() * 0.5)
    end
  elseif state == "locked" then
    local lblW = f:getWidth(labelText)
    local maxTxtW = w - 42
    local drawF = f
    if lblW > maxTxtW then
      drawF = theme.font("cinzel", 9.5, 800)
      lblW = drawF:getWidth(labelText)
    end
    local iconSz = 13
    local totalW = iconSz + 6 + lblW
    local sx = x + (w - totalW) * 0.5
    local cy = by + h * 0.5
    local vectorIcons = require("src.ui.vectorIcons")
    vectorIcons.drawNavIcon("lock", sx + iconSz * 0.5, cy, iconSz, txtCol, 0.92)
    lg.setFont(drawF)
    lg.setColor(txtCol[1], txtCol[2], txtCol[3], 0.95)
    lg.print(labelText, sx + iconSz + 6, cy - drawF:getHeight() * 0.5)
  elseif state == "max" then
    local lblW = f:getWidth(labelText)
    local iconSz = 13
    local totalW = iconSz + 6 + lblW + 6 + iconSz
    local sx = x + (w - totalW) * 0.5
    local cy = by + h * 0.5
    M.drawIcon("sparkle", sx + iconSz * 0.5, cy, iconSz, theme.C.astroGold, 0.9)
    lg.setColor(theme.C.astroGold[1], theme.C.astroGold[2], theme.C.astroGold[3], 0.92)
    lg.print(labelText, sx + iconSz + 6, cy - f:getHeight() * 0.5)
    M.drawIcon("sparkle", sx + iconSz + 6 + lblW + 6 + iconSz * 0.5, cy, iconSz, theme.C.astroGold, 0.9)
  else
    -- insufficient souls
    local drawF = (f:getWidth(labelText) > w - 40) and theme.font("cinzel", 10, 800) or f
    local lblW = drawF:getWidth(labelText)
    local iconSz = 13
    local totalW = iconSz + 6 + lblW
    local sx = x + (w - totalW) * 0.5
    local cy = by + h * 0.5
    M.drawIcon("soul_gem", sx + iconSz * 0.5, cy, iconSz, theme.C.astroGold, 0.95)
    lg.setFont(drawF)
    lg.setColor(txtCol[1], txtCol[2], txtCol[3], 0.95)
    lg.print(labelText, sx + iconSz + 6, cy - drawF:getHeight() * 0.5)
  end
end

-- Cyan return button: < RETORNAR AO ALTAR       [ESC]
function M.drawReturnAltarButton(id, x, y, w, h, label, hotkeyText, clock, onClick)
  local hit = widgets.registerRect(id, x, y, w, h, onClick)
  local lift = hit.hovered and -1.8 or 0
  local by = y + lift
  local rad = 8

  local ga = hit.hovered and 0.44 or 0.24
  lg.setColor(0, 245/255, 212/255, ga * 0.45)
  lg.rectangle("fill", x - 4, by - 3, w + 8, h + 6, rad + 3, rad + 3)

  lg.setColor(0, 0, 0, 0.55)
  lg.rectangle("fill", x, by + 3, w, h, rad, rad)

  vg.push()
  vg.setIdentity()
  GRAD_RETURN.x0, GRAD_RETURN.y0 = x, by
  GRAD_RETURN.x1, GRAD_RETURN.y1 = x + w, by + h
  vg.setFillGradient(GRAD_RETURN)
  vg.roundRect("fill", x, by, w, h, rad)
  vg.setFillGradient(nil)
  vg.pop()

  if hit.hovered then
    lg.setColor(1, 1, 1, 0.14)
    lg.rectangle("fill", x, by, w, h, rad, rad)
  end
  csw.drawShimmerSweep(x, by, w, h, rad, clock, 3.0, { 1, 1, 1 }, 0.36)

  lg.setColor(1, 1, 1, 0.55)
  lg.setLineWidth(1.0)
  lg.line(x + rad, by + 1.2, x + w - rad, by + 1.2)
  lg.setColor(0, 245/255, 212/255, 1)
  lg.setLineWidth(1.5)
  lg.rectangle("line", x, by, w, h, rad, rad)
  lg.setLineWidth(1)

  local vectorIcons = require("src.ui.vectorIcons")
  local f = theme.font("cinzel", min(12.5, max(10, floor(h * 0.34))), 900)
  local cy = by + h * 0.5
  local dark = { 4/255, 5/255, 8/255 }
  if hotkeyText then
    vectorIcons.drawNavIcon("chevron_left", x + 22, cy, 14, dark, 1)
    lg.setFont(f)
    lg.setColor(dark[1], dark[2], dark[3], 1)
    lg.print(label, x + 36, cy - f:getHeight() * 0.5)
    local hf = theme.font("outfit", 9.5, 800)
    lg.setFont(hf)
    lg.setColor(dark[1], dark[2], dark[3], 0.80)
    lg.print(hotkeyText, x + w - 18 - hf:getWidth(hotkeyText), cy - hf:getHeight() * 0.5)
  else
    local iconSz = 14
    local tw = iconSz + 6 + f:getWidth(label)
    local sx = x + (w - tw) * 0.5
    vectorIcons.drawNavIcon("chevron_left", sx + iconSz * 0.5, cy, iconSz, dark, 1)
    lg.setFont(f)
    lg.setColor(dark[1], dark[2], dark[3], 1)
    lg.print(label, sx + iconSz + 6, cy - f:getHeight() * 0.5)
  end
end

return M
