-- Shared 1:1 Codex Widgets for Bestiary, Achievements & Journey Sanctuary
-- Offscreen-cached cosmic backdrops, zero-GC gradient descriptors, crisp vector icons,
-- 2-layer Bestiary specimen pedestal (+ horned silhouette + 20 motes),
-- and Journey Tarot pedestal (+ 24 motes + live hero model).

local lg = love.graphics
local theme = require("src.ui.theme")
local widgets = require("src.ui.widgets")
local vectorIcons = require("src.ui.vectorIcons")
local vg = require("src.render.vg")
local csw = require("src.ui.screens.charSelectWidgets")
local aw = require("src.ui.screens.astrolabeWidgets")
local hordeRenderer = require("src.render.hordeRenderer")
local bossRegistry = require("src.entities.bosses.bossRegistry")
local heroIndex = require("src.render.heroes.index")

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local abs = math.abs
local floor = math.floor
local PI = math.pi
local TAU = PI * 2

local M = {}

local function makeDesc(kind, stops)
  local c = vg.compileStops(stops)
  return {
    type = kind,
    x0 = 0, y0 = 0, x1 = 0, y1 = 0,
    r0 = 0, r1 = 1,
    stopCount = c.stopCount,
    stops = c.stops,
    colors = c.colors,
    stopsId = c.stopsId,
  }
end

local GRAD_BG_BEST = makeDesc(2, {
  { 0.00, { 24/255, 12/255, 50/255, 0.56 } },
  { 0.55, { 8/255,  18/255, 36/255, 0.78 } },
  { 1.00, { 4/255,  5/255,  8/255,  0.94 } },
})

local GRAD_BG_ACH = makeDesc(2, {
  { 0.00, { 26/255, 14/255, 52/255, 0.58 } },
  { 0.55, { 8/255,  16/255, 34/255, 0.80 } },
  { 1.00, { 4/255,  5/255,  8/255,  0.95 } },
})

local GRAD_PILLAR_BEST = makeDesc(2, {
  { 0.00, { 24/255, 12/255, 50/255, 0.72 } },
  { 0.60, { 8/255,  16/255, 32/255, 0.86 } },
  { 1.00, { 4/255,  5/255,  8/255,  0.95 } },
})

local GRAD_PILLAR_ACH = makeDesc(2, {
  { 0.00, { 26/255, 14/255, 52/255, 0.74 } },
  { 0.60, { 8/255,  16/255, 32/255, 0.88 } },
  { 1.00, { 4/255,  5/255,  8/255,  0.96 } },
})

local GRAD_PREVIEW_BEST = makeDesc(2, {
  { 0.00, { 26/255, 34/255, 56/255, 0.82 } },
  { 0.60, { 10/255, 14/255, 26/255, 0.96 } },
  { 1.00, { 4/255,  6/255,  10/255, 0.99 } },
})

local GRAD_PREVIEW_ACH = makeDesc(2, {
  { 0.00, { 30/255, 20/255, 58/255, 0.82 } },
  { 0.60, { 10/255, 14/255, 28/255, 0.96 } },
  { 1.00, { 4/255,  6/255,  12/255, 0.99 } },
})

local GRAD_MONUMENT = makeDesc(2, {
  { 0.00, { 35/255, 24/255, 60/255, 0.95 } },
  { 0.55, { 16/255, 12/255, 28/255, 0.98 } },
  { 1.00, { 6/255,  5/255,  12/255, 1.00 } },
})

local GRAD_TAROT_CARD = makeDesc(2, {
  { 0.00, { 24/255, 18/255, 40/255, 1.00 } },
  { 0.70, { 12/255, 9/255,  21/255, 1.00 } },
  { 1.00, { 5/255,  4/255,  10/255, 1.00 } },
})

local GRAD_TAROT_WIN = makeDesc(2, {
  { 0.00, { 22/255, 16/255, 36/255, 0.95 } },
  { 0.75, { 8/255,  7/255,  14/255, 0.99 } },
  { 1.00, { 4/255,  3/255,  8/255,  1.00 } },
})

local GRAD_TAROT_AURA_VIC = makeDesc(2, {
  { 0.00, { 241/255, 196/255, 15/255, 0.28 } },
  { 0.40, { 0/255,   245/255, 212/255, 0.10 } },
  { 0.80, { 10/255,  8/255,   20/255, 0.05 } },
  { 1.00, { 0, 0, 0, 0 } },
})

local GRAD_TAROT_AURA_DEF = makeDesc(2, {
  { 0.00, { 231/255, 76/255, 60/255, 0.28 } },
  { 0.45, { 139/255, 0, 0, 0.12 } },
  { 0.80, { 10/255,  5/255,  12/255, 0.05 } },
  { 1.00, { 0, 0, 0, 0 } },
})

local GRAD_RET_BEST = makeDesc(1, {
  { 0.00, { 0/255,   245/255, 212/255, 1.00 } },
  { 0.60, { 9/255,   132/255, 227/255, 1.00 } },
  { 1.00, { 0/255,   206/255, 201/255, 1.00 } },
})

local GRAD_RET_ACH = makeDesc(1, {
  { 0.00, { 162/255, 155/255, 254/255, 1.00 } },
  { 0.60, { 108/255, 92/255,  231/255, 1.00 } },
  { 1.00, { 0/255,   206/255, 201/255, 1.00 } },
})

local GRAD_TAB_BEST = makeDesc(1, {
  { 0.00, { 0/255,   245/255, 212/255, 0.20 } },
  { 1.00, { 9/255,   132/255, 227/255, 0.26 } },
})

local GRAD_TAB_ACH = makeDesc(1, {
  { 0.00, { 162/255, 155/255, 254/255, 0.24 } },
  { 1.00, { 9/255,   132/255, 227/255, 0.28 } },
})

local GRAD_TAB_JOURNEY = makeDesc(1, {
  { 0.00, { 255/255, 209/255, 102/255, 0.26 } },
  { 1.00, { 241/255, 196/255, 15/255,  0.16 } },
})

local GRAD_SCORE_PILL = makeDesc(1, {
  { 0.00, { 42/255, 30/255, 14/255, 0.78 } },
  { 1.00, { 18/255, 14/255, 28/255, 0.92 } },
})

local GRAD_WPN_EVO = makeDesc(1, {
  { 0.00, { 241/255, 196/255, 15/255, 0.16 } },
  { 1.00, { 12/255,  16/255,  26/255, 0.95 } },
})

local GRAD_ACH_PROG_DONE = makeDesc(1, {
  { 0.00, { 46/255, 204/255, 113/255, 1.00 } },
  { 1.00, { 0/255,  245/255, 212/255, 1.00 } },
})

local GRAD_ACH_PROG_PEND = makeDesc(1, {
  { 0.00, { 162/255, 155/255, 254/255, 1.00 } },
  { 1.00, { 0/255,   245/255, 212/255, 1.00 } },
})

local GRAD_PED_AURA = makeDesc(2, {
  { 0.00, { 1, 1, 1, 0.22 } },
  { 0.70, { 1, 1, 1, 0.04 } },
  { 1.00, { 1, 1, 1, 0.00 } },
})

local GRAD_CARD_BEST_ACT = makeDesc(1, {
  { 0.00, { 0/255,  245/255, 212/255, 0.16 } },
  { 1.00, { 14/255, 22/255,  42/255,  0.90 } },
})

local GRAD_CARD_ACH_DONE = makeDesc(1, {
  { 0.00, { 46/255, 204/255, 113/255, 0.11 } },
  { 1.00, { 10/255, 18/255,  28/255,  0.88 } },
})

local GRAD_CARD_ACH_DONE_ACT = makeDesc(1, {
  { 0.00, { 46/255, 204/255, 113/255, 0.22 } },
  { 1.00, { 12/255, 24/255,  36/255,  0.92 } },
})

local GRAD_CARD_ACH_ACT = makeDesc(1, {
  { 0.00, { 162/255, 155/255, 254/255, 0.18 } },
  { 1.00, { 14/255,  22/255,  42/255,  0.92 } },
})

M.GRAD_PILLAR_BEST = GRAD_PILLAR_BEST
M.GRAD_PILLAR_ACH = GRAD_PILLAR_ACH
M.GRAD_PREVIEW_BEST = GRAD_PREVIEW_BEST
M.GRAD_PREVIEW_ACH = GRAD_PREVIEW_ACH
M.GRAD_MONUMENT = GRAD_MONUMENT
M.GRAD_TAROT_CARD = GRAD_TAROT_CARD
M.GRAD_TAROT_WIN = GRAD_TAROT_WIN
M.GRAD_TAB_BEST = GRAD_TAB_BEST
M.GRAD_TAB_ACH = GRAD_TAB_ACH
M.GRAD_TAB_JOURNEY = GRAD_TAB_JOURNEY
M.GRAD_SCORE_PILL = GRAD_SCORE_PILL
M.GRAD_WPN_EVO = GRAD_WPN_EVO
M.GRAD_ACH_PROG_DONE = GRAD_ACH_PROG_DONE
M.GRAD_ACH_PROG_PEND = GRAD_ACH_PROG_PEND
M.GRAD_CARD_BEST_ACT = GRAD_CARD_BEST_ACT
M.GRAD_CARD_ACH_DONE = GRAD_CARD_ACH_DONE
M.GRAD_CARD_ACH_DONE_ACT = GRAD_CARD_ACH_DONE_ACT
M.GRAD_CARD_ACH_ACT = GRAD_CARD_ACH_ACT

M.fillGradRoundRect = aw.fillGradRoundRect
M.drawChamferPanel = aw.drawChamferPanel

-- Deterministic pedestal motes (Bestiary: 20 squares; Journey Tarot: 24 circles)
local PED_MOTES = {}
local TAROT_MOTES = {}
do
  local seed = 447711
  local function rnd()
    seed = (seed * 1664525 + 1013904223) % 4294967296
    return seed / 4294967296
  end
  for i = 1, 20 do
    PED_MOTES[i] = {
      x = (rnd() - 0.5) * 96,
      phase = rnd(),
      speed = 0.28 + rnd() * 0.45,
      size = 1.2 + rnd() * 2.2,
      maxH = 42 + rnd() * 48,
    }
  end
  for i = 1, 24 do
    TAROT_MOTES[i] = {
      u = (rnd() - 0.5) * 2.1,
      phase = rnd(),
      speed = 0.16 + rnd() * 0.30,
      size = 1.0 + rnd() * 2.1,
    }
  end
end

-- Offscreen caches for Bestiary / Achievements backdrops
local _bgCache = {}

local function bakeBackdrop(variant, w, h)
  local prev = _bgCache[variant]
  if prev and prev.canvas then prev.canvas:release() end
  local canvas = lg.newCanvas(w, h, { msaa = 0, dpiscale = 1 })
  local prevC = lg.getCanvas()
  local sx, sy, sw, sh = lg.getScissor()
  lg.setScissor()
  lg.setCanvas({ canvas, stencil = true })
  lg.clear(0, 0, 0, 1)

  local isAch = (variant == "achievements")
  local grad = isAch and GRAD_BG_ACH or GRAD_BG_BEST
  vg.push()
  vg.setIdentity()
  grad.x0, grad.y0, grad.r0 = w * 0.5, h * 0.30, 0
  grad.x1, grad.y1, grad.r1 = w * 0.5, h * 0.30, max(w, h) * 0.78
  vg.setFillGradient(grad)
  vg.beginPath(); vg.rect(0, 0, w, h); vg.fill()
  vg.setFillGradient(nil)
  vg.pop()

  -- 24x24 stasis veil dots + 48px horizontal hairlines
  if isAch then
    lg.setColor(162/255, 155/255, 254/255, 0.048)
  else
    lg.setColor(0, 245/255, 212/255, 0.038)
  end
  for y = 12, h, 24 do
    for x = 12, w, 24 do
      lg.rectangle("fill", x, y, 1.5, 1.5)
    end
  end
  lg.setColor(0, 245/255, 212/255, 0.020)
  lg.setLineWidth(1)
  for y = 48, h, 48 do
    lg.line(0, y + 0.5, w, y + 0.5)
  end

  if prevC then
    lg.setCanvas({ prevC, stencil = true })
  else
    lg.setCanvas()
  end
  if sx then lg.setScissor(sx, sy, sw, sh) else lg.setScissor() end
  _bgCache[variant] = { canvas = canvas, w = w, h = h }
end

function M.drawCodexBackdrop(viewW, viewH, variant)
  local w, h = max(1, floor(viewW)), max(1, floor(viewH))
  local key = (variant == "achievements") and "achievements" or "bestiary"
  local e = _bgCache[key]
  if not e or e.w ~= w or e.h ~= h then
    bakeBackdrop(key, w, h)
    e = _bgCache[key]
  end
  lg.setShader()
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(1, 1, 1, 1)
  lg.draw(e.canvas, 0, 0)
  lg.setBlendMode("alpha", "alphamultiply")
end

-- Helper to fill horizontal linear gradient rounded rect (zero allocation)
function M.fillLinearRoundRect(x, y, w, h, r, desc)
  vg.push()
  vg.setIdentity()
  desc.x0, desc.y0 = x, y
  desc.x1, desc.y1 = x + w, y + h
  vg.setFillGradient(desc)
  vg.roundRect("fill", x, y, w, h, r)
  vg.setFillGradient(nil)
  vg.pop()
end

-- Shared 5-point star row (zero missing ★ / ☆ glyphs)
local function drawStar5Poly(cx, cy, rOut, rIn, filled, col, alpha)
  local pts = {}
  for i = 0, 9 do
    local a = -PI * 0.5 + i * (PI / 5)
    local r = (i % 2 == 0) and rOut or rIn
    pts[#pts + 1] = cx + cos(a) * r
    pts[#pts + 1] = cy + sin(a) * r
  end
  if filled then
    -- Convex triangle fan around center (no triangulation artifacts)
    lg.setColor(col[1], col[2], col[3], alpha)
    for i = 1, #pts - 2, 2 do
      lg.polygon("fill", cx, cy, pts[i], pts[i + 1], pts[i + 2], pts[i + 3])
    end
    lg.polygon("fill", cx, cy, pts[#pts - 1], pts[#pts], pts[1], pts[2])
  else
    lg.setColor(col[1], col[2], col[3], alpha * 0.38)
    lg.setLineWidth(1.0)
    lg.polygon("line", pts)
  end
end

function M.drawStarRow(startX, cy, filled, total, rOut, spacing, col, alpha)
  local a = alpha or 1
  local rIn = rOut * 0.44
  for i = 1, total do
    drawStar5Poly(startX + (i - 1) * spacing, cy, rOut, rIn, i <= filled, col, a)
  end
end

-- Crisp 24x24 vector icon suite covering every Bestiary / Achievements / Journey icon
function M.drawIcon(kind, cx, cy, size, col, alpha)
  local c = col or { 1, 1, 1 }
  local a = (alpha or 1) * (c[4] or 1)
  local s = (size or 16) / 24

  -- Delegate reused icons
  if kind == "lock" or kind == "check" or kind == "skull" or kind == "crown" then
    vectorIcons.drawNavIcon(kind, cx, cy, size, c, a); return
  elseif kind == "boss_crown" then
    aw.drawIcon("keystone_crown", cx, cy, size, c, a); return
  elseif kind == "keystone" then
    aw.drawIcon("keystone_crown", cx, cy, size, c, a); return
  elseif kind == "soul_coin" then
    aw.drawIcon("soul_gem", cx, cy, size, c, a); return
  elseif kind == "bolt" or kind == "damage" then
    aw.drawIcon("bolt", cx, cy, size, c, a); return
  elseif kind == "sparkle" or kind == "star_evolution" then
    aw.drawIcon("sparkle", cx, cy, size, c, a); return
  elseif kind == "heart" then
    aw.drawIcon("stat_hp", cx, cy, size, c, a); return
  elseif kind == "boot" or kind == "wings" then
    aw.drawIcon("stat_spd", cx, cy, size, c, a); return
  elseif kind == "execute" or kind == "crit" then
    aw.drawIcon("stat_crit", cx, cy, size, c, a); return
  elseif kind == "armor" then
    aw.drawIcon("stat_armor", cx, cy, size, c, a); return
  elseif kind == "scroll" then
    aw.drawIcon("codex", cx, cy, size, c, a); return
  elseif kind == "xp_tome" then
    vectorIcons.drawTalentRune("xp", cx, cy, size, c, a); return
  elseif kind == "transmute" then
    vectorIcons.drawTalentRune("transmute", cx, cy, size, c, a); return
  elseif kind == "magnet" then
    vectorIcons.drawTalentRune("magnet", cx, cy, size, c, a); return
  elseif kind == "cooldown" or kind == "ult_cooldown" then
    vectorIcons.drawTalentRune("cooldown", cx, cy, size, c, a); return
  elseif kind == "staff" then
    vectorIcons.drawHeroEmblem("MAGE", cx, cy, size, c, a); return
  elseif kind == "axe" then
    vectorIcons.drawHeroEmblem("BARBARIAN", cx, cy, size, c, a); return
  elseif kind == "potion" then
    vectorIcons.drawHeroEmblem("ALCHEMIST", cx, cy, size, c, a); return
  elseif kind == "hammer" then
    vectorIcons.drawHeroEmblem("KNIGHT", cx, cy, size, c, a); return
  elseif kind == "blood_drop" then
    vectorIcons.drawNavIcon("blood_drop", cx, cy, size, c, a); return
  elseif kind == "timer" then
    vectorIcons.drawNavIcon("stopwatch", cx, cy, size, c, a); return
  end

  lg.push()
  lg.translate(cx - 12 * s, cy - 12 * s)
  lg.scale(s, s)
  lg.setColor(c[1], c[2], c[3], a)

  if kind == "sword" then
    lg.setLineWidth(2.2)
    lg.line(6, 18, 19, 5)
    lg.line(15, 5, 19, 5, 19, 9)
    lg.line(5, 13, 11, 19)
    lg.line(4, 20, 7.5, 16.5)
  elseif kind == "wave_swords" then
    aw.drawIcon("const_guerra", 12, 12, 22, c, 1)
  elseif kind == "quote" then
    lg.rectangle("fill", 5, 8, 5, 5, 1, 1)
    lg.polygon("fill", 10, 13, 8, 17, 5.5, 17, 7.2, 13)
    lg.rectangle("fill", 14, 8, 5, 5, 1, 1)
    lg.polygon("fill", 19, 13, 17, 17, 14.5, 17, 16.2, 13)
  elseif kind == "trophy" then
    lg.setLineWidth(2.0)
    lg.polygon("line", 7, 4, 17, 4, 16, 12, 12, 15, 8, 12)
    lg.line(12, 15, 12, 19)
    lg.line(8, 20, 16, 20)
    lg.arc("line", "open", 6.5, 7.5, 2.8, PI * 0.5, PI * 1.5, 10)
    lg.arc("line", "open", 17.5, 7.5, 2.8, -PI * 0.5, PI * 0.5, 10)
  elseif kind == "aura" then
    lg.setLineWidth(1.9)
    lg.circle("line", 12, 12, 5.5, 18)
    lg.circle("fill", 12, 12, 2.2, 12)
    for i = 0, 7 do
      local ang = i * (TAU / 8)
      lg.line(12 + cos(ang) * 7.6, 12 + sin(ang) * 7.6, 12 + cos(ang) * 10.6, 12 + sin(ang) * 10.6)
    end
  elseif kind == "orbitals" then
    lg.setLineWidth(1.9)
    lg.rectangle("line", 6, 4, 12, 16, 1.5, 1.5)
    lg.line(9, 4, 9, 20)
    lg.line(12, 9, 15, 9)
    lg.line(12, 13, 15, 13)
  elseif kind == "frost" then
    lg.setLineWidth(1.9)
    for i = 0, 2 do
      local ang = i * (PI / 3)
      lg.line(12 - cos(ang) * 9, 12 - sin(ang) * 9, 12 + cos(ang) * 9, 12 + sin(ang) * 9)
    end
    lg.circle("fill", 12, 12, 2.0, 10)
  elseif kind == "star5" then
    drawStar5Poly(12, 12, 9.5, 4.2, false, c, 1)
    lg.circle("fill", 12, 12, 2.6, 12)
  else
    -- Graceful diamond fallback
    lg.polygon("fill", 12, 4, 20, 12, 12, 20, 4, 12)
  end

  lg.pop()
  lg.setLineWidth(1)
end

-- Return button matching Bestiary (cyan-blue) or Achievements (lavender-indigo-cyan)
function M.drawReturnButton(id, x, y, w, h, label, hotkeyText, variant, clock, onClick)
  local isAch = (variant == "achievements")
  local bdCol = isAch and { 162/255, 155/255, 254/255 } or { 0, 245/255, 212/255 }
  local desc = isAch and GRAD_RET_ACH or GRAD_RET_BEST
  local hit = widgets.registerRect(id, x, y, w, h, onClick)
  local lift = hit.hovered and -1.8 or 0
  local by = y + lift
  local rad = 8

  local ga = hit.hovered and 0.44 or 0.24
  lg.setColor(bdCol[1], bdCol[2], bdCol[3], ga * 0.48)
  lg.rectangle("fill", x - 4, by - 3, w + 8, h + 6, rad + 3, rad + 3)
  lg.setColor(0, 0, 0, 0.55)
  lg.rectangle("fill", x, by + 3, w, h, rad, rad)

  M.fillLinearRoundRect(x, by, w, h, rad, desc)
  if hit.hovered then
    lg.setColor(1, 1, 1, 0.14)
    lg.rectangle("fill", x, by, w, h, rad, rad)
  end
  csw.drawShimmerSweep(x, by, w, h, rad, clock, 3.0, { 1, 1, 1 }, 0.38)

  lg.setColor(1, 1, 1, 0.55)
  lg.setLineWidth(1.0)
  lg.line(x + rad, by + 1.2, x + w - rad, by + 1.2)
  lg.setColor(bdCol[1], bdCol[2], bdCol[3], 1)
  lg.setLineWidth(1.5)
  lg.rectangle("line", x, by, w, h, rad, rad)
  lg.setLineWidth(1)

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
    local tw = 14 + 6 + f:getWidth(label)
    local sx = x + (w - tw) * 0.5
    vectorIcons.drawNavIcon("chevron_left", sx + 7, cy, 14, dark, 1)
    lg.setFont(f)
    lg.setColor(dark[1], dark[2], dark[3], 1)
    lg.print(label, sx + 20, cy - f:getHeight() * 0.5)
  end
end

-- Mock boss entity cache (avoids re-initializing boss tables every frame)
local _bossMocks = {}
local function getMockBoss(entry)
  local bId = entry.bossId or tonumber(tostring(entry.id):match("(%d+)$")) or 1
  local cached = _bossMocks[bId]
  if cached then return cached end
  local boss = {
    x = 0, y = 0, bossId = bId,
    name = entry.id,
    radius = bId == 4 and 46 or (bId == 2 and 40 or (bId == 3 and 36 or 34)),
    facing = 1,
    color = entry.color or "#ff4757",
    hitFlash = 0, enraged = false, isEnraged = false, isVulnerable = false,
    attackTimer = 0, windupTimer = 0, actionState = "IDLE", currentSkill = nil,
    maxHp = 1000, hp = 1000, isBoss = true, isMiniBoss = false,
  }
  pcall(bossRegistry.initBoss, boss, nil)
  boss.actionState = "IDLE"
  boss.introTimer = 0
  boss.titleTimer = 0
  boss.hasTriggeredTitle = true
  boss.isTargetable = true
  boss.enraged = false
  boss.isEnraged = false
  boss.isVulnerable = false
  boss.phase = 1
  boss.floatBob = 0
  boss.portals = boss.portals or {}
  boss.orbitals = boss.orbitals or {}
  boss.lanterns = boss.lanterns or {}
  boss.anchors = boss.anchors or {}
  boss.thermalVents = {}
  boss.healingZones = {}
  boss.fissureWaves = {}
  boss.triadClones = {}
  boss.introBats = {}
  boss.soulWells = {}
  boss.arenaCenterX, boss.arenaCenterY, boss.arenaRadius = 0, 0, 400
  _bossMocks[bId] = boss
  return boss
end

-- Horned dark silhouette for undiscovered Bestiary specimens (bestiaryPreview.js:252-321)
local function drawHornedSilhouette(cx, cy, sc, tm, lockedLabel)
  local bob = sin(tm * 3.6) * 3.0
  local eyeGlow = sin(tm * 4.8) * 0.3 + 0.7
  local frame = floor(tm * 60)
  local isBlinking = (frame % 180) > 172

  vg.push()
  vg.setIdentity()
  vg.translate(cx, cy - 25 * sc + bob)
  vg.scale(sc, sc)

  -- Outer crimson cloak glow
  vg.setFillColor(255/255, 71/255, 87/255, 0.22)
  vg.fillEllipse(0, -4, 28, 36, 0, 28)

  -- Cloak body (#06070a)
  vg.setFillColor(6/255, 7/255, 10/255, 1)
  vg.beginPath()
  vg.moveTo(0, -32)
  vg.quadraticCurveTo(24, -20, 20, 20, 12)
  vg.quadraticCurveTo(0, 26, -20, 20, 10)
  vg.quadraticCurveTo(-24, -20, 0, -32, 12)
  vg.closePath()
  vg.fill()

  -- Two pointed ethereal horns (separate convex triangles)
  vg.beginPath()
  vg.moveTo(-6, -28); vg.lineTo(-18, -42); vg.lineTo(-3, -33); vg.closePath(); vg.fill()
  vg.beginPath()
  vg.moveTo(6, -28);  vg.lineTo(18, -42);  vg.lineTo(3, -33);  vg.closePath(); vg.fill()

  -- Demon crimson eyes + white vertical slits
  if not isBlinking then
    vg.setFillColor(255/255, 71/255, 87/255, eyeGlow * 0.38)
    vg.fillCircle(-7, -14, 6.2, 14)
    vg.fillCircle(7, -14, 6.2, 14)
    vg.setFillColor(255/255, 71/255, 87/255, eyeGlow)
    vg.fillEllipse(-7, -14, 3.0, 2.0, -0.2, 14)
    vg.fillEllipse(7, -14, 3.0, 2.0, 0.2, 14)
    vg.setFillColor(1, 1, 1, 0.96)
    vg.fillRect(-7.5, -15.5, 1.1, 3.0)
    vg.fillRect(6.4, -15.5, 1.1, 3.0)
  end
  vg.pop()

  -- Lock icon + NÃO CATALOGADO label below pedestal
  local lf = theme.font("cinzel", 8.5, 800)
  local txt = (lockedLabel or "NÃO CATALOGADO"):upper()
  local iconSz = 10
  local tw = iconSz + 5 + lf:getWidth(txt)
  local sx = cx - tw * 0.5
  local ly = cy + 23 * sc
  vectorIcons.drawNavIcon("lock", sx + iconSz * 0.5, ly, iconSz, { 255/255, 118/255, 117/255 }, 1)
  lg.setFont(lf)
  lg.setColor(0, 0, 0, 0.85)
  lg.print(txt, sx + iconSz + 5 + 1, ly - lf:getHeight() * 0.5 + 1)
  lg.setColor(255/255, 118/255, 117/255, 1)
  lg.print(txt, sx + iconSz + 5, ly - lf:getHeight() * 0.5)
end

-- 1:1 Bestiary Specimen Pedestal (2-layer dais + dashed ring + 20 motes + live entity)
function M.drawBestiaryPedestal(px, py, pw, ph, entry, discovered, tm, lockedLabel)
  local glowHex = (discovered and entry.color) or "#ff4757"
  local gr, gg, gb = theme.hexToRgb(glowHex, 1)

  -- Rounded viewport background
  aw.fillGradRoundRect(px, py, pw, ph, 10, GRAD_PREVIEW_BEST,
    px + pw * 0.5, py + ph * 0.65, 0,
    px + pw * 0.5, py + ph * 0.65, max(pw, ph) * 0.68)

  local clipped = theme.setSafeScissor(px + 1, py + 1, pw - 2, ph - 2)
  if clipped then
    local cx = px + pw * 0.5
    local cy = py + ph * 0.72
    local sc = (ph < 140) and 0.78 or 0.94

    -- Soft ambient backlight behind creature
    local pulseA = 0.24 + 0.10 * sin(tm * 1.8)
    lg.setColor(gr, gg, gb, pulseA * 0.42)
    lg.circle("fill", cx, py + ph * 0.46, 66 * sc, 36)
    lg.setColor(gr, gg, gb, pulseA * 0.65)
    lg.circle("fill", cx, py + ph * 0.46, 40 * sc, 32)

    -- Ground ellipse aura
    lg.setColor(gr, gg, gb, 0.18)
    lg.ellipse("fill", cx, cy, 80 * sc, 30 * sc, 36)
    lg.setColor(gr, gg, gb, 0.08)
    lg.ellipse("fill", cx, cy, 98 * sc, 36 * sc, 36)

    -- Layer 1: Dark stone base
    lg.setColor(15/255, 19/255, 26/255, 1)
    lg.ellipse("fill", cx, cy + 4 * sc, 66 * sc, 22 * sc, 40)
    lg.setColor(45/255, 52/255, 54/255, 1)
    lg.setLineWidth(2.4 * sc)
    lg.ellipse("line", cx, cy + 4 * sc, 66 * sc, 22 * sc, 40)

    -- Layer 2: Polished dais top
    lg.setColor(22/255, 28/255, 36/255, 1)
    lg.ellipse("fill", cx, cy, 64 * sc, 20 * sc, 40)
    lg.setColor(gr, gg, gb, 0.48)
    lg.setLineWidth(1.6 * sc)
    lg.ellipse("line", cx, cy, 64 * sc, 20 * sc, 40)
    lg.setLineWidth(1)

    -- Rotating dashed rune ring in perspective
    local rPulse = 52 + sin(tm * 3.0) * 1.5
    local rot = tm * 0.90
    vg.push()
    vg.setIdentity()
    vg.translate(cx, cy)
    vg.scale(sc, sc * 0.32)
    vg.rotate(rot)
    vg.setLineDash({ 8, 12 })
    vg.setLineDashOffset(0)
    vg.setStrokeColor(gr, gg, gb, 0.72)
    vg.setLineWidth(1.5)
    vg.strokeCircle(0, 0, rPulse, 44)
    vg.setLineDash(nil)
    vg.setFillColor(gr, gg, gb, 0.95)
    for m = 0, 3 do
      local ang = m * (PI * 0.5)
      vg.fillRect(cos(ang) * rPulse - 2.2, sin(ang) * rPulse - 2.2, 4.4, 4.4)
    end
    vg.pop()

    -- 20 floating square motes
    for i = 1, #PED_MOTES do
      local m = PED_MOTES[i]
      local p = (m.phase + tm * m.speed * 0.38) % 1
      local my = cy - p * m.maxH * sc
      local ma = max(0, (1 - p) * 0.80)
      lg.setColor(gr, gg, gb, ma)
      lg.rectangle("fill", cx + m.x * sc, my, m.size * sc, m.size * sc)
    end

    -- Specimen or horned silhouette
    if not discovered then
      drawHornedSilhouette(cx, cy, sc, tm, lockedLabel)
    elseif entry.category == "BOSS" then
      local boss = getMockBoss(entry)
      local bId = boss.bossId
      local offsetY, bScale, bobAmp = -40, 0.82, 3.5
      if bId == 2 then offsetY, bScale, bobAmp = -50, 0.66, 2.5
      elseif bId == 3 then offsetY, bScale, bobAmp = -46, 0.70, 3.5
      elseif bId == 4 then offsetY, bScale, bobAmp = -44, 0.66, 3.0 end
      local finalScale = bScale * (ph < 140 and 0.82 or 0.96)
      boss.floatBob = sin(tm * 2.7) * bobAmp
      boss.x, boss.y, boss.facing = 0, 0, 1
      boss.actionState = "IDLE"
      boss.tFrame = tm * 60
      lg.push()
      lg.translate(cx, cy + offsetY * finalScale)
      lg.scale(finalScale, finalScale)
      pcall(bossRegistry.drawBoss, boss, tm * 60, nil)
      lg.pop()
    else
      local isMb = (entry.category == "MINIBOSS")
      local tRad = (isMb and 28 or 24) * sc
      hordeRenderer.drawPreviewCreature(entry.id, isMb, cx, cy - 20 * sc, tRad, tm * 60, false)
    end
  end
  theme.setSafeScissor()

  lg.setColor(0, 245/255, 212/255, 0.28)
  lg.setLineWidth(1.2)
  lg.rectangle("line", px, py, pw, ph, 10, 10)
  lg.setLineWidth(1)
end

-- 1:1 Journey Tarot Pedestal (2.5D stone dais + dashed ring + 24 motes + live hero model)
function M.drawTarotPedestal(px, py, pw, ph, heroKey, isVictory, tm)
  local rCol = isVictory and { 241/255, 196/255, 15/255 } or { 231/255, 76/255, 60/255 }
  local dCol = isVictory and { 212/255, 175/255, 55/255 } or { 192/255, 57/255, 43/255 }

  aw.fillGradRoundRect(px, py, pw, ph, 9, GRAD_TAROT_WIN,
    px + pw * 0.5, py + ph * 0.6, 0,
    px + pw * 0.5, py + ph * 0.6, max(pw, ph) * 0.72)

  local clipped = theme.setSafeScissor(px + 2, py + 2, pw - 4, ph - 4)
  if clipped then
    local cx = px + pw * 0.5
    local cy = min(py + ph * 0.76, py + ph - 32)
    local rx = min(pw * 0.35, ph * 0.30)
    local ry = rx * 0.34

    -- Volumetric radial aura
    local aura = isVictory and GRAD_TAROT_AURA_VIC or GRAD_TAROT_AURA_DEF
    vg.push()
    vg.setIdentity()
    aura.x0, aura.y0, aura.r0 = cx, cy - 35, 8
    aura.x1, aura.y1, aura.r1 = cx, cy - 35, max(pw, ph) * 0.60
    vg.setFillGradient(aura)
    vg.beginPath(); vg.rect(px, py, pw, ph); vg.fill()
    vg.setFillGradient(nil)
    vg.pop()

    -- 2.5D elliptical stone pedestal
    lg.setColor(15/255, 17/255, 24/255, 1)
    lg.ellipse("fill", cx, cy + 9, rx, ry, 40)
    lg.setColor(rCol[1], rCol[2], rCol[3], isVictory and 0.78 or 0.68)
    lg.setLineWidth(1.8)
    lg.ellipse("line", cx, cy + 9, rx, ry, 40)
    lg.setLineWidth(1)

    -- Rotating dotted rune ring
    vg.push()
    vg.setIdentity()
    vg.translate(cx, cy)
    vg.scale(1, 0.34)
    vg.rotate(tm * 0.90)
    vg.setLineDash({ 4, 6 })
    vg.setLineDashOffset(0)
    vg.setStrokeColor(isVictory and 1 or 1, isVictory and 209/255 or 118/255, isVictory and 102/255 or 117/255, 0.52)
    vg.setLineWidth(1.6)
    vg.strokeCircle(0, 0, rx * 0.82, 40)
    vg.setLineDash(nil)
    vg.pop()

    -- 24 rising motes
    local mCol = isVictory and { 255/255, 209/255, 102/255 } or { 255/255, 118/255, 117/255 }
    for i = 1, #TAROT_MOTES do
      local m = TAROT_MOTES[i]
      local p = (m.phase + tm * m.speed) % 1
      local my = cy + 15 - p * 110
      local fade = sin(p * PI) * 0.85
      lg.setColor(mCol[1], mCol[2], mCol[3], max(0, min(1, fade)))
      lg.circle("fill", cx + m.u * rx, my - 25, m.size, 10)
    end

    -- Hero contact shadow + live hero model
    local idleBob = sin(tm * 3.0) * 2.2
    lg.setColor(0, 0, 0, 0.65)
    lg.ellipse("fill", cx, cy - 15 + idleBob, max(14, rx * 0.32), max(5, ry * 0.42), 24)
    local hScale = min(max(ph / 74, 1.45), 3.6)
    heroIndex.renderHeroModel(heroKey or "KNIGHT", {
      x = cx,
      y = cy - 30 + idleBob,
      facing = 1,
      scale = hScale,
      tFrame = tm * 60,
      evolvedHammer = isVictory,
      evolvedPotion = isVictory,
      auraLvl = isVictory and 1 or 0,
    })

    -- Inner dashed frame (inset 4px)
    vg.push()
    vg.setIdentity()
    vg.setLineDash({ 5, 5 })
    vg.setLineDashOffset(0)
    vg.setStrokeColor(dCol[1], dCol[2], dCol[3], 0.24)
    vg.setLineWidth(1.0)
    vg.roundRect("line", px + 5, py + 5, pw - 10, ph - 10, 6)
    vg.setLineDash(nil)
    vg.pop()
  end
  theme.setSafeScissor()

  lg.setColor(dCol[1], dCol[2], dCol[3], 0.38)
  lg.setLineWidth(1.2)
  lg.rectangle("line", px, py, pw, ph, 9, 9)
  lg.setLineWidth(1)
end

return M
