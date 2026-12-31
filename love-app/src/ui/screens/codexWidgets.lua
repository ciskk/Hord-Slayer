-- Shared 1:1 Codex Widgets for Bestiary, Achievements & Journey Sanctuary
-- Offscreen-cached cosmic backdrops, zero-GC gradient descriptors, crisp vector icons,
-- 2-layer Bestiary specimen pedestal (+ horned silhouette + 20 motes),
-- and Journey Tarot pedestal (+ 24 motes + live hero model).

local lg = love.graphics
local json = require("src.core.json")
local theme = require("src.ui.theme")
local widgets = require("src.ui.widgets")
local vectorIcons = require("src.ui.vectorIcons")
local vg = require("src.render.vg")
local csw = require("src.ui.screens.charSelectWidgets")
local aw = require("src.ui.screens.astrolabeWidgets")
local hordeRenderer = require("src.render.hordeRenderer")
local bossRegistry = require("src.entities.bosses.bossRegistry")
local apophisRenderer = require("src.render.bosses.apophisRenderer")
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

-- Shared 5-point star row (zero missing ★ / ☆ glyphs, zero per-call alloc)
local STAR_PTS = {}
local function drawStar5Poly(cx, cy, rOut, rIn, filled, col, alpha)
  for i = 0, 9 do
    local a = -PI * 0.5 + i * (PI / 5)
    local r = (i % 2 == 0) and rOut or rIn
    local idx = i * 2 + 1
    STAR_PTS[idx] = cx + cos(a) * r
    STAR_PTS[idx + 1] = cy + sin(a) * r
  end
  if filled then
    -- Convex triangle fan around center (no triangulation artifacts)
    lg.setColor(col[1], col[2], col[3], alpha)
    for i = 1, 17, 2 do
      lg.polygon("fill", cx, cy, STAR_PTS[i], STAR_PTS[i + 1], STAR_PTS[i + 2], STAR_PTS[i + 3])
    end
    lg.polygon("fill", cx, cy, STAR_PTS[19], STAR_PTS[20], STAR_PTS[1], STAR_PTS[2])
  else
    lg.setColor(col[1], col[2], col[3], alpha * 0.38)
    lg.setLineWidth(1.0)
    lg.polygon("line", STAR_PTS)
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
  elseif kind == "sand_fangs" then
    lg.setLineWidth(2.1)
    lg.arc("line", "open", 11.2, 12, 7.6, PI * 0.62, PI * 1.38, 12)
    lg.arc("line", "open", 12.8, 12, 7.6, -PI * 0.38, PI * 0.38, 12)
    lg.polygon("fill", 5.8, 6.2, 9.6, 8.8, 7.2, 10.6)
    lg.polygon("fill", 18.2, 6.2, 14.4, 8.8, 16.8, 10.6)
    lg.polygon("fill", 5.8, 17.8, 9.6, 15.2, 7.2, 13.4)
    lg.polygon("fill", 18.2, 17.8, 14.4, 15.2, 16.8, 13.4)
    lg.polygon("fill", 12, 8.2, 14.8, 12, 12, 15.8, 9.2, 12)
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
    radius = bId == 4 and 46 or (bId == 2 and 40 or (bId == 5 and 44 or (bId == 3 and 36 or 34))),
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
  if bId == 5 then
    boss.isSubmerged = false
    boss.morphProgress = 0
    boss.jawOpen = 0.60
    boss.quicksandMaw = nil
    boss.desertCataclysm = nil
    boss.isCataclysmActive = false
    boss.bodyHitNodes = {}
    if boss.craterA then boss.craterA.open = 0; boss.craterA.targetOpen = 0 end
    if boss.craterB then boss.craterB.open = 0; boss.craterB.targetOpen = 0 end
  end
  _bossMocks[bId] = boss
  return boss
end

local GRAD_CHAMBER_SCRIM = makeDesc(1, {
  { 0.00, { 4/255, 6/255, 12/255, 0.00 } },
  { 0.55, { 4/255, 6/255, 12/255, 0.54 } },
  { 1.00, { 4/255, 6/255, 12/255, 0.90 } },
})

local GRAD_BOTTOM_FADE = makeDesc(1, {
  { 0.00, { 6/255, 10/255, 22/255, 0.00 } },
  { 0.65, { 6/255, 10/255, 22/255, 0.68 } },
  { 1.00, { 6/255, 10/255, 22/255, 0.94 } },
})
M.GRAD_BOTTOM_FADE = GRAD_BOTTOM_FADE

local GRAD_CHAMBER_NEBULA = makeDesc(2, {
  { 0.00, { 18/255, 32/255, 68/255, 0.50 } },
  { 0.55, { 8/255,  14/255, 32/255, 0.28 } },
  { 1.00, { 4/255,   6/255, 12/255, 0.00 } },
})

local GRAD_CHAMBER_BACKLIGHT = nil
local _lastBacklightKey = ""
local function drawSoftChamberGlow(cx, cy, r, cr, cg, cb, alpha)
  local key = floor(cr * 255) .. ":" .. floor(cg * 255) .. ":" .. floor(cb * 255)
  if not GRAD_CHAMBER_BACKLIGHT or _lastBacklightKey ~= key then
    _lastBacklightKey = key
    GRAD_CHAMBER_BACKLIGHT = makeDesc(2, {
      { 0.00, { cr, cg, cb, 0.34 } },
      { 0.42, { cr, cg, cb, 0.14 } },
      { 0.78, { cr, cg, cb, 0.04 } },
      { 1.00, { cr, cg, cb, 0.00 } },
    })
  end
  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)
  GRAD_CHAMBER_BACKLIGHT.x0, GRAD_CHAMBER_BACKLIGHT.y0, GRAD_CHAMBER_BACKLIGHT.r0 = cx, cy, 0
  GRAD_CHAMBER_BACKLIGHT.x1, GRAD_CHAMBER_BACKLIGHT.y1, GRAD_CHAMBER_BACKLIGHT.r1 = cx, cy, r
  vg.setFillGradient(GRAD_CHAMBER_BACKLIGHT)
  vg.fillCircle(cx, cy, r, 40)
  vg.setFillGradient(nil)
  vg.pop()
end
M.drawSoftChamberGlow = drawSoftChamberGlow

-- 3 faint gothic pointed arches echoing the Altar architecture
local function drawGothicArches(px, py, pw, ph, stageCx)
  local cx = stageCx or (px + pw * 0.5)
  local baseY = py + ph
  for i = 2, 0, -1 do
    local halfW = pw * (0.19 + i * 0.12)
    local apexY = py + ph * (0.04 + (2 - i) * 0.05)
    local springY = py + ph * (0.44 + i * 0.05)
    vg.setStrokeColor(115 / 255, 148 / 255, 198 / 255, 0.06 + (2 - i) * 0.03)
    vg.setLineWidth(1.2)
    vg.beginPath()
    vg.moveTo(cx - halfW, baseY)
    vg.lineTo(cx - halfW, springY)
    vg.quadraticCurveTo(cx - halfW, apexY + ph * 0.12, cx, apexY)
    vg.quadraticCurveTo(cx + halfW, apexY + ph * 0.12, cx + halfW, springY)
    vg.lineTo(cx + halfW, baseY)
    vg.stroke()
  end
end
M.drawGothicArches = drawGothicArches
M.GRAD_CHAMBER_NEBULA = GRAD_CHAMBER_NEBULA
M.GRAD_CHAMBER_SCRIM = GRAD_CHAMBER_SCRIM

local function applyMockBossPose(boss, tm)
  if boss.bossId == 2 then
    local sway = sin(tm * 2.0)
    local breath = sin(tm * 2.6)
    local breathVel = cos(tm * 2.6)
    boss.waistLean = 0.04 + sway * 0.025
    boss.bodyLean = boss.waistLean
    boss.waistTwistX = 1.6 + sway * 1.4
    boss.hipSway = -1.0 - sway * 1.4
    boss.shoulderShrug = breath * 1.4
    boss.headTilt = 0.025 + sin(tm * 2.0 - 0.5) * 0.018
    boss.coreOpen = 0.58 + breath * 0.06
    boss.eyeLookX = 0.32
    boss.eyeLookY = 0.08
    boss.rimFlash = 0
    boss.plateAngle = tm * 0.90

    if boss.wings then
      for i = 1, 6 do
        local w = boss.wings[i]
        if w then
          local tier = ((i - 1) % 3) + 1
          w.flare = sin(tm * 1.9 + tier * 0.65) * 0.045
          w.heat = 0.30 + breath * 0.05
          w.zDepth = 1.0
        end
      end
    end

    if boss.spine then
      boss.spine.tier1X = sway * 0.8
      boss.spine.tier2X = sway * 1.3
      boss.spine.spireX = sway * 1.8
      boss.spine.finialLagY = sin(tm * 2.6 - 0.8) * 1.6
      boss.spine.gap = 0.35 + breath * 0.35
    end

    if boss.chains then
      local cl, cr = boss.chains.left, boss.chains.right
      if cl then
        cl.ang1 = sin(tm * 2.1) * 0.075
        cl.ang2 = sin(tm * 2.1 - 0.55) * 0.11
        cl.slack = 0
      end
      if cr then
        cr.ang1 = -sin(tm * 2.1 + 0.3) * 0.075
        cr.ang2 = -sin(tm * 2.1 - 0.25) * 0.11
        cr.slack = 0
      end
    end

    if boss.eye then
      boss.eye.slitOpen = 0.78 + breath * 0.04
      boss.eye.lookX = 0.32
      boss.eye.lookY = 0.08
      boss.eye.flare = 0.18 + sin(tm * 3.1) * 0.07
      boss.eye.crackGlow = 0
    end

    if boss.gauntlets then
      local gl, gr = boss.gauntlets.left, boss.gauntlets.right
      if gl then
        gl.x = -78; gl.y = 30; gl.lift = -4 + breath * 3.2
        gl.rot = 0.10 + sway * 0.045; gl.grip = 0.18; gl.heat = 0.28
        gl.pose = "DORSAL"; gl.spread = 0.68; gl.curl = 0.20; gl.palmScale = 1.0
        gl.wristLagX = -cos(tm * 2.0) * 0.6; gl.wristLagY = -breathVel * 1.5
      end
      if gr then
        gr.x = 84; gr.y = 22; gr.lift = 10 - breath * 3.2
        gr.rot = -0.14 + sway * 0.045; gr.grip = 0.36; gr.heat = 0.36
        gr.pose = "PALM_UP"; gr.spread = 0.56; gr.curl = 0.34; gr.palmScale = -1.0
        gr.wristLagX = cos(tm * 2.0) * 0.6; gr.wristLagY = breathVel * 1.5
      end
    end
  elseif boss.bossId == 3 then
    local sway = sin(tm * 1.8)
    local breath = sin(tm * 2.4)
    boss.actionState = "IDLE"
    boss.isEnraged = false
    boss.isPhase3 = false
    boss.hasDualScythes = false
    boss.isVulnerable = false
    boss.isUnarmed = false
    boss.collapseProgress = 0
    boss.wingSpan = 0.72 + breath * 0.06
    boss.wingFlap = sin(tm * 2.1 - 0.4) * 0.045
    boss.scytheAngle = -0.32 + sway * 0.055
    boss.scytheGlow = 0.35 + (breath + 1) * 0.22
    boss.crankAngle = sin(tm * 1.45 - 0.65) * 0.18
    boss.scalesTilt = sin(tm * 1.7) * 0.12
    boss.astrolabeAngle = tm * 0.55
    boss.haloAngle = tm * 0.42
    boss.eyePulse = 0.55 + (sin(tm * 3.0) + 1) * 0.18
    boss.jawDrop = 0.10 + (breath + 1) * 0.06
    boss.tilt = sway * 0.035
    boss.headTilt = -sway * 0.025
    boss.clothWavePhase = (tm * 0.35) % 1
    if boss.lanterns and #boss.lanterns > 0 then
      local n = #boss.lanterns
      for i = 1, n do
        local l = boss.lanterns[i]
        if l then
          l.active = true
          l.dead = false
          l.isTargetable = false
          l.hitFlash = 0
          l.dist = 104
          l.radius = 15
          l.angle = 0.20 + tm * 0.42 + (i - 1) * (TAU / max(1, n))
          l.orbitAngle = l.angle
          l.sway = sin(tm * 2.4 + i * 2.1) * 2.6
          l.flickerPhase = i * 2.1
        end
      end
    end
  elseif boss.bossId == 5 then
    boss.isSubmerged = false
    boss.actionState = "CHASE"
    boss.phase = 1
    boss.morphProgress = 0
    boss.jawOpen = 0.45 + 0.38 * (sin(tm * 2.4) * 0.5 + 0.5)
    boss.sensoryPulse = 0.25 + 0.35 * (sin(tm * 2.4) * 0.5 + 0.5)
    if boss.craterA then boss.craterA.open = 0; boss.craterA.targetOpen = 0 end
    if boss.craterB then boss.craterB.open = 0; boss.craterB.targetOpen = 0 end
    if boss.segments then
      apophisRenderer.buildPoseChain(boss.segments, "coil_s", {
        x = -4 * (boss.facing or 1), y = 0, facing = boss.facing or 1, phase = tm * 1.45, scale = 1.0,
      })
    end
  end
end
M.applyMockBossPose = applyMockBossPose

-- Reusable Boss preview renderer for Achievements & Codex chambers
function M.drawBossChamberPreview(bossId, cx, cy, pw, ph, facing, tm)
  local bId = tonumber(bossId) or 1
  local boss = getMockBoss({
    id = "BOSS_" .. tostring(bId),
    bossId = bId,
    color = theme.BOSS_COLORS[bId] or "#c084fc",
  })
  local baseScale = (bId == 2 and 0.68) or (bId == 3 and 0.66) or (bId == 4 and 0.68) or (bId == 5 and 0.58) or 0.84
  local offsetY = (bId == 2 and -52) or (bId == 3 and -54) or (bId == 4 and -46) or (bId == 5 and -34) or -42
  local finalScale = baseScale * max(0.72, min(1.55, min(ph / 210, pw / 340)))
  boss.floatBob = sin(tm * 2.7) * 3.2
  boss.x, boss.y, boss.facing = 0, 0, facing or 1
  boss.actionState = "IDLE"
  boss.tFrame = tm * 60
  applyMockBossPose(boss, tm)
  lg.push()
  lg.translate(cx, cy + offsetY * finalScale)
  lg.scale(finalScale, finalScale)
  pcall(bossRegistry.drawBoss, boss, tm * 60, nil)
  lg.pop()
end

-- Horned dark silhouette for undiscovered Bestiary specimens (bestiaryPreview.js:252-321)
local function drawHornedSilhouette(cx, cy, sc, tm, lockedLabel, hideLabel)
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

  -- Lock icon + NÃO CATALOGADO label below pedestal (suppressed in heroStage mode)
  if not hideLabel then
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
end
M.drawHornedSilhouette = drawHornedSilhouette
local _hdMeta = nil
local _hdMetaTried = false
local _hdCache = {}
local _hdUseClock = 0
local HD_CACHE_MAX = 3

local function ensureHdMeta()
  if _hdMetaTried then return _hdMeta end
  _hdMetaTried = true
  local path = "assets/data/bestiary_hd_atlas.json"
  if not love.filesystem.getInfo(path) then return nil end
  local raw = love.filesystem.read(path)
  if not raw then return nil end
  local ok, decoded = pcall(json.decode, raw)
  if ok and type(decoded) == "table" and type(decoded.creatures) == "table" then
    _hdMeta = decoded
  end
  return _hdMeta
end

local function getHdEntry(id)
  local metaRoot = ensureHdMeta()
  if not metaRoot then return nil end
  local meta = metaRoot.creatures[id]
  if not meta then return nil end

  _hdUseClock = _hdUseClock + 1
  local cached = _hdCache[id]
  if cached then
    cached.lastUsed = _hdUseClock
    return cached
  end

  if not love.filesystem.getInfo(meta.file) then return nil end

  -- Evict least-recently-used texture if cache is full
  local count = 0
  local oldestId, oldestTick = nil, math.huge
  for k, v in pairs(_hdCache) do
    count = count + 1
    if v.lastUsed < oldestTick then
      oldestTick = v.lastUsed
      oldestId = k
    end
  end
  if count >= HD_CACHE_MAX and oldestId then
    local old = _hdCache[oldestId]
    _hdCache[oldestId] = nil
    if old and old.img then pcall(old.img.release, old.img) end
  end

  local okImg, img = pcall(lg.newImage, meta.file, { mipmaps = true })
  if not okImg or not img then return nil end
  img:setFilter("linear", "linear")
  pcall(img.setMipmapFilter, img, "linear")

  local imgW, imgH = img:getDimensions()
  local cell = meta.cellSize or 512
  local cols = max(1, meta.cols or 1)
  local frames = max(1, meta.frames or 1)
  local quads = {}
  for i = 0, frames - 1 do
    local col = i % cols
    local row = floor(i / cols)
    quads[i + 1] = lg.newQuad(col * cell, row * cell, cell, cell, imgW, imgH)
  end

  local rec = { img = img, quads = quads, meta = meta, lastUsed = _hdUseClock }
  _hdCache[id] = rec
  return rec
end

function M.releaseBestiaryHdCache()
  for k, v in pairs(_hdCache) do
    if v and v.img then pcall(v.img.release, v.img) end
    _hdCache[k] = nil
  end
end

function M.drawBestiaryHdCreature(id, isMiniBoss, cx, cy, targetRadius, tm)
  local key = tostring(id)
  local rec = getHdEntry(key)
  if not rec then
    return hordeRenderer.drawPreviewCreature(id, isMiniBoss, cx, cy, targetRadius, (tm or 0) * 60, false)
  end
  local meta = rec.meta
  local frameIdx = 1
  if (meta.frames or 1) > 1 then
    frameIdx = (floor((tm or 0) * (meta.animSpeed or 4.8)) % meta.frames) + 1
  end
  local denom = max(1, (meta.baseRadius or 14) * (meta.scaleFactor or 1))
  local s = (targetRadius or 28) / denom
  lg.setColor(1, 1, 1, 1)
  lg.draw(rec.img, rec.quads[frameIdx], cx, cy, 0, s, s, meta.ox or 256, meta.oy or 256)
  return true
end

-- Compact monster avatar renderer for Bestiary roster rows
function M.drawPreviewMiniCreature(entry, cx, cy, size, tm)
  if not entry then return end
  if entry.category == "BOSS" then
    local r, g, b = theme.hexToRgb(entry.color or "#c084fc", 1)
    aw.drawIcon("keystone_crown", cx, cy, size * 0.62, { r, g, b }, 1)
    return
  end
  local isMb = (entry.category == "MINIBOSS")
  local tRad = size * (isMb and 0.42 or 0.38)
  local clipped = theme.setSafeScissor(cx - size * 0.48, cy - size * 0.48, size * 0.96, size * 0.96)
  if clipped then
    pcall(hordeRenderer.drawPreviewCreature, entry.id, isMb, cx, cy, tRad, (tm or 0) * 60, false)
  end
  theme.setSafeScissor()
end

-- 1:1 Bestiary Specimen Pedestal (legacy rounded mode for mobile + monumental heroStage mode for PC)
function M.drawBestiaryPedestal(px, py, pw, ph, entry, discovered, tm, lockedLabel, opts)
  local glowHex = (discovered and entry.color) or "#ff4757"
  local gr, gg, gb = theme.hexToRgb(glowHex, 1)

  if opts and opts.heroStage then
    local cut = opts.chamferCut or 10
    local facing = opts.facing or 1
    local zoom = opts.zoom or 1.0
    local uiS = opts.uiScale or 1.0
    local isCompactStage = (opts.compactStage == true) or (pw < 450)
    local stageCx = px + pw * 0.5
    local stageCy = py + ph * (isCompactStage and 0.60 or 0.70)
    local stageSc = isCompactStage
      and max(0.84, min(1.26, min(ph / 184, pw / 295)))
      or max(1.15, min(2.15, ph / 172))

    -- Chamfered cosmic backdrop
    vg.push()
    vg.setIdentity()
    vg.clip(function()
      vg.beginPath()
      vg.moveTo(px + cut, py); vg.lineTo(px + pw - cut, py); vg.lineTo(px + pw, py + cut)
      vg.lineTo(px + pw, py + ph - cut); vg.lineTo(px + pw - cut, py + ph); vg.lineTo(px + cut, py + ph)
      vg.lineTo(px, py + ph - cut); vg.lineTo(px, py + cut); vg.closePath()
    end, function()
      GRAD_PREVIEW_BEST.x0, GRAD_PREVIEW_BEST.y0, GRAD_PREVIEW_BEST.r0 = stageCx, py + ph * 0.54, 0
      GRAD_PREVIEW_BEST.x1, GRAD_PREVIEW_BEST.y1, GRAD_PREVIEW_BEST.r1 = stageCx, py + ph * 0.54, max(pw, ph) * 0.72
      vg.setFillGradient(GRAD_PREVIEW_BEST)
      vg.fillRect(px, py, pw, ph)
      vg.setFillGradient(nil)

      -- Cool indigo upper nebula
      GRAD_CHAMBER_NEBULA.x0, GRAD_CHAMBER_NEBULA.y0, GRAD_CHAMBER_NEBULA.r0 = stageCx, py + ph * 0.30, 0
      GRAD_CHAMBER_NEBULA.x1, GRAD_CHAMBER_NEBULA.y1, GRAD_CHAMBER_NEBULA.r1 = stageCx, py + ph * 0.30, max(pw * 0.45, ph * 0.55)
      vg.setFillGradient(GRAD_CHAMBER_NEBULA)
      vg.fillRect(px, py, pw, ph)
      vg.setFillGradient(nil)

      -- 3 faint gothic pointed arches echoing the Altar architecture
      drawGothicArches(px, py, pw, ph, stageCx)
    end)
    vg.pop()

    local clipped = theme.setSafeScissor(px + 2, py + 2, pw - 4, ph - 4)
    if clipped then
      local cx = stageCx
      local cy = stageCy
      local sc = stageSc

      -- Soft volumetric radial specimen backlight (smooth feathered falloff — zero hard ring!)
      local pulseMul = 0.84 + 0.16 * sin(tm * 1.8)
      drawSoftChamberGlow(cx, py + ph * (isCompactStage and 0.44 or 0.46), 118 * sc, gr, gg, gb, pulseMul)

      -- Soft elliptical ground aura
      lg.setColor(gr, gg, gb, 0.12)
      lg.ellipse("fill", cx, cy, 108 * sc, 33 * sc, 44)
      lg.setColor(gr, gg, gb, 0.05)
      lg.ellipse("fill", cx, cy, 134 * sc, 42 * sc, 44)

      -- Sculpted 2-tier basalt pedestal
      lg.setColor(11 / 255, 16 / 255, 25 / 255, 1)
      lg.ellipse("fill", cx, cy + 7 * sc, 90 * sc, 27 * sc, 48)
      lg.setColor(44 / 255, 56 / 255, 72 / 255, 0.92)
      lg.setLineWidth(max(1.8, 2.2 * sc * 0.6))
      lg.ellipse("line", cx, cy + 7 * sc, 90 * sc, 27 * sc, 48)

      lg.setColor(19 / 255, 26 / 255, 38 / 255, 1)
      lg.ellipse("fill", cx, cy, 82 * sc, 23 * sc, 48)
      lg.setColor(gr, gg, gb, 0.52)
      lg.setLineWidth(max(1.4, 1.5 * sc * 0.7))
      lg.ellipse("line", cx, cy, 82 * sc, 23 * sc, 48)
      lg.setColor(1, 1, 1, 0.10)
      lg.setLineWidth(1.0)
      lg.ellipse("line", cx, cy, 78 * sc, 21.5 * sc, 48)

      -- Rotating perspective dashed runic ring + 4 cardinal glowing pips
      local rPulse = (68 + sin(tm * 3.0) * 1.6) * sc
      local rot = tm * 0.85
      vg.push()
      vg.setIdentity()
      vg.translate(cx, cy)
      vg.scale(1, 0.28)
      vg.rotate(rot)
      vg.setLineDash({ 10 * sc * 0.7, 14 * sc * 0.7 })
      vg.setLineDashOffset(0)
      vg.setStrokeColor(gr, gg, gb, 0.68)
      vg.setLineWidth(1.5)
      vg.strokeCircle(0, 0, rPulse, 48)
      vg.setLineDash(nil)
      vg.setFillColor(gr, gg, gb, 0.92)
      for m = 0, 3 do
        local ang = m * (PI * 0.5)
        vg.fillRect(cos(ang) * rPulse - 2.6, sin(ang) * rPulse - 2.6, 5.2, 5.2)
      end
      vg.pop()

      -- 20 floating atmospheric motes across wider chamber
      for i = 1, #PED_MOTES do
        local m = PED_MOTES[i]
        local p = (m.phase + tm * m.speed * 0.36) % 1
        local my = cy - p * m.maxH * sc * 1.25
        local ma = max(0, (1 - p) * 0.72)
        lg.setColor(gr, gg, gb, ma)
        lg.rectangle("fill", cx + m.x * sc * 1.5, my, m.size * sc * 0.85, m.size * sc * 0.85)
      end

      -- Live specimen or horned dark silhouette
      if not discovered then
        drawHornedSilhouette(cx, cy - 6 * sc, sc * 1.05, tm, nil, opts.hideLockedLabel == true)
      elseif entry.category == "BOSS" then
        local boss = getMockBoss(entry)
        local bId = boss.bossId
        local baseScale = (bId == 2 and 0.68) or (bId == 3 and 0.66) or (bId == 4 and 0.68) or (bId == 5 and (isCompactStage and 0.54 or 0.62)) or 0.84
        local offsetY = (bId == 2 and -52) or (bId == 3 and -56) or (bId == 4 and -46) or (bId == 5 and (isCompactStage and -26 or -36)) or -42
        local finalScale = isCompactStage
          and (baseScale * max(0.72, min(1.18, min(ph / 225, pw / 340))) * zoom)
          or (baseScale * max(1.0, min(1.75, ph / 215)) * zoom)
        boss.floatBob = sin(tm * 2.7) * 3.2
        boss.x, boss.y, boss.facing = 0, 0, facing
        boss.actionState = "IDLE"
        boss.tFrame = tm * 60
        applyMockBossPose(boss, tm)
        lg.push()
        lg.translate(cx, cy + offsetY * finalScale)
        lg.scale(finalScale, finalScale)
        pcall(bossRegistry.drawBoss, boss, tm * 60, nil)
        lg.pop()
      else
        local isMb = (entry.category == "MINIBOSS")
        local tRad = (isCompactStage and (isMb and 40 or 33) or (isMb and 42 or 34)) * sc * zoom
        local liftY = (isCompactStage and 24 or 25) * sc * zoom
        -- Contact shadow directly under feet
        lg.setColor(0, 0, 0, 0.58)
        lg.ellipse("fill", cx, cy - 2 * sc, tRad * 0.72, tRad * 0.24, 24)
        lg.push()
        lg.translate(cx, cy - liftY)
        lg.scale(facing, 1)
        pcall(M.drawBestiaryHdCreature, entry.id, isMb, 0, 0, tRad, tm)
        lg.pop()
      end

      -- Bottom dark identity scrim so monumental creature name sits with high contrast
      local scrimH = floor(min(ph * (isCompactStage and 0.36 or 0.34), (isCompactStage and 74 or 92) * uiS) + 0.5)
      vg.push()
      vg.setIdentity()
      GRAD_CHAMBER_SCRIM.x0, GRAD_CHAMBER_SCRIM.y0 = cx, py + ph - scrimH
      GRAD_CHAMBER_SCRIM.x1, GRAD_CHAMBER_SCRIM.y1 = cx, py + ph
      vg.setFillGradient(GRAD_CHAMBER_SCRIM)
      vg.fillRect(px, py + ph - scrimH, pw, scrimH)
      vg.setFillGradient(nil)
      vg.pop()
    end
    theme.setSafeScissor()

    -- Crisp chamfered frame tinted by specimen color
    lg.setColor(gr, gg, gb, discovered and 0.42 or 0.38)
    lg.setLineWidth(1.3)
    theme.drawChamferRect("line", px, py, pw, ph, cut)
    lg.setColor(1, 1, 1, 0.08)
    lg.setLineWidth(0.9)
    theme.drawChamferRect("line", px + 3, py + 3, pw - 6, ph - 6, max(4, cut - 3))
    lg.setLineWidth(1)
    return
  end

  -- Legacy rounded viewport background (Mobile untouched)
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
      elseif bId == 3 then offsetY, bScale, bobAmp = -52, 0.64, 3.0
      elseif bId == 4 then offsetY, bScale, bobAmp = -44, 0.66, 3.0
      elseif bId == 5 then offsetY, bScale, bobAmp = -36, 0.54, 2.0 end
      local finalScale = bScale * (ph < 140 and 0.82 or 0.96)
      boss.floatBob = sin(tm * 2.7) * bobAmp
      boss.x, boss.y, boss.facing = 0, 0, (opts and opts.facing) or 1
      boss.actionState = "IDLE"
      boss.tFrame = tm * 60
      applyMockBossPose(boss, tm)
      lg.push()
      lg.translate(cx, cy + offsetY * finalScale)
      lg.scale(finalScale, finalScale)
      pcall(bossRegistry.drawBoss, boss, tm * 60, nil)
      lg.pop()
    else
      local isMb = (entry.category == "MINIBOSS")
      local tRad = (isMb and 28 or 24) * sc
      pcall(M.drawBestiaryHdCreature, entry.id, isMb, cx, cy - 20 * sc, tRad, tm)
    end
  end
  theme.setSafeScissor()

  lg.setColor(0, 245/255, 212/255, 0.28)
  lg.setLineWidth(1.2)
  lg.rectangle("line", px, py, pw, ph, 10, 10)
  lg.setLineWidth(1)
end

-- 1:1 Journey Tarot Pedestal (legacy rounded mode for mobile + monumental heroStage mode for PC)
function M.drawTarotPedestal(px, py, pw, ph, heroKey, isVictory, tm, opts)
  local rCol = isVictory and { 241/255, 196/255, 15/255 } or { 231/255, 76/255, 60/255 }
  local dCol = isVictory and { 212/255, 175/255, 55/255 } or { 192/255, 57/255, 43/255 }

  if opts and opts.heroStage then
    local cut = opts.chamferCut or 8
    local facing = opts.facing or 1
    local isCompact = (opts.compactStage == true)
    local cx = px + pw * 0.5
    local cy = isCompact and (py + ph * 0.80) or (py + ph * 0.72)
    local rx = isCompact and min(pw * 0.39, ph * 0.27) or min(pw * 0.36, ph * 0.25)
    local ry = rx * (isCompact and 0.30 or 0.32)
    local hScale = isCompact and max(1.75, min(2.95, min(pw / 50, ph / 64))) or max(2.1, min(5.4, min(pw / 66, ph / 86)))
    local glowR = max(rx * 1.95, ph * 0.42)

    vg.push()
    vg.setIdentity()
    vg.clip(function()
      vg.beginPath()
      vg.moveTo(px + cut, py); vg.lineTo(px + pw - cut, py); vg.lineTo(px + pw, py + cut)
      vg.lineTo(px + pw, py + ph - cut); vg.lineTo(px + pw - cut, py + ph); vg.lineTo(px + cut, py + ph)
      vg.lineTo(px, py + ph - cut); vg.lineTo(px, py + cut); vg.closePath()
    end, function()
      GRAD_TAROT_WIN.x0, GRAD_TAROT_WIN.y0, GRAD_TAROT_WIN.r0 = cx, py + ph * 0.52, 0
      GRAD_TAROT_WIN.x1, GRAD_TAROT_WIN.y1, GRAD_TAROT_WIN.r1 = cx, py + ph * 0.52, max(pw, ph) * 0.72
      vg.setFillGradient(GRAD_TAROT_WIN)
      vg.fillRect(px, py, pw, ph)
      vg.setFillGradient(nil)

      GRAD_CHAMBER_NEBULA.x0, GRAD_CHAMBER_NEBULA.y0, GRAD_CHAMBER_NEBULA.r0 = cx, py + ph * 0.28, 0
      GRAD_CHAMBER_NEBULA.x1, GRAD_CHAMBER_NEBULA.y1, GRAD_CHAMBER_NEBULA.r1 = cx, py + ph * 0.28, max(pw * 0.55, ph * 0.52)
      vg.setFillGradient(GRAD_CHAMBER_NEBULA)
      vg.fillRect(px, py, pw, ph)
      vg.setFillGradient(nil)

      drawGothicArches(px, py, pw, ph, cx)
    end)
    vg.pop()

    local clipped = theme.setSafeScissor(px + 2, py + 2, pw - 4, ph - 4)
    if clipped then
      local pulseMul = 0.86 + 0.14 * sin(tm * 1.9)
      drawSoftChamberGlow(cx, cy - hScale * 18, glowR, rCol[1], rCol[2], rCol[3], pulseMul)

      -- Soft elliptical ground aura
      lg.setColor(rCol[1], rCol[2], rCol[3], 0.11)
      lg.ellipse("fill", cx, cy + 4, rx * 1.24, ry * 1.28, 44)

      -- 2-tier sculpted basalt pedestal
      lg.setColor(11 / 255, 16 / 255, 25 / 255, 1)
      lg.ellipse("fill", cx, cy + 8, rx * 1.08, ry * 1.12, 48)
      lg.setColor(44 / 255, 56 / 255, 72 / 255, 0.92)
      lg.setLineWidth(1.8)
      lg.ellipse("line", cx, cy + 8, rx * 1.08, ry * 1.12, 48)

      lg.setColor(19 / 255, 26 / 255, 38 / 255, 1)
      lg.ellipse("fill", cx, cy, rx, ry, 48)
      lg.setColor(rCol[1], rCol[2], rCol[3], isVictory and 0.62 or 0.54)
      lg.setLineWidth(1.4)
      lg.ellipse("line", cx, cy, rx, ry, 48)
      lg.setColor(1, 1, 1, 0.10)
      lg.setLineWidth(1.0)
      lg.ellipse("line", cx, cy, rx * 0.94, ry * 0.92, 48)

      -- Rotating perspective dashed runic ring + 4 cardinal pips
      vg.push()
      vg.setIdentity()
      vg.translate(cx, cy)
      vg.scale(1, 0.32)
      vg.rotate(tm * 0.85)
      vg.setLineDash({ 7, 10 })
      vg.setLineDashOffset(0)
      vg.setStrokeColor(rCol[1], rCol[2], rCol[3], 0.60)
      vg.setLineWidth(1.5)
      vg.strokeCircle(0, 0, rx * 0.84, 48)
      vg.setLineDash(nil)
      vg.setFillColor(rCol[1], rCol[2], rCol[3], 0.92)
      for m = 0, 3 do
        local ang = m * (PI * 0.5)
        vg.fillRect(cos(ang) * rx * 0.84 - 2.4, sin(ang) * rx * 0.84 - 2.4, 4.8, 4.8)
      end
      vg.pop()

      -- 24 rising motes spanning full chamber height
      local mCol = isVictory and { 255/255, 209/255, 102/255 } or { 255/255, 118/255, 117/255 }
      local riseSpan = isCompact and max(72, ph * 0.55) or max(120, ph * 0.62)
      for i = 1, #TAROT_MOTES do
        local m = TAROT_MOTES[i]
        local p = (m.phase + tm * m.speed * 0.72) % 1
        local my = cy + 6 - p * riseSpan
        local fade = sin(p * PI) * 0.80
        lg.setColor(mCol[1], mCol[2], mCol[3], max(0, min(1, fade)))
        lg.rectangle("fill", cx + m.u * rx * 1.15, my, m.size * 0.95, m.size * 0.95)
      end

      -- Hero contact shadow + monumental live hero model centered on pedestal
      local idleBob = sin(tm * 2.8) * (isCompact and 1.8 or 2.4)
      local heroFootY = cy - hScale * (isCompact and 13.5 or 14.5) + idleBob
      lg.setColor(0, 0, 0, 0.58)
      lg.ellipse("fill", cx, cy - 2, max(16, rx * 0.42), max(5, ry * 0.34), 28)
      heroIndex.renderHeroModel(heroKey or "KNIGHT", {
        x = cx,
        y = heroFootY,
        facing = facing,
        scale = hScale,
        tFrame = tm * 60,
        evolvedHammer = isVictory,
        evolvedPotion = isVictory,
        auraLvl = isVictory and 1 or 0,
        showShadow = false,
      })

      -- Bottom dark scrim for quote contrast (omitted in compact mobile horizontal card)
      if not isCompact then
        local scrimH = min(ph * 0.24, 72)
        vg.push()
        vg.setIdentity()
        GRAD_CHAMBER_SCRIM.x0, GRAD_CHAMBER_SCRIM.y0 = cx, py + ph - scrimH
        GRAD_CHAMBER_SCRIM.x1, GRAD_CHAMBER_SCRIM.y1 = cx, py + ph
        vg.setFillGradient(GRAD_CHAMBER_SCRIM)
        vg.fillRect(px, py + ph - scrimH, pw, scrimH)
        vg.setFillGradient(nil)
        vg.pop()
      end
    end
    theme.setSafeScissor()

    lg.setColor(rCol[1], rCol[2], rCol[3], isVictory and 0.46 or 0.42)
    lg.setLineWidth(1.3)
    theme.drawChamferRect("line", px, py, pw, ph, cut)
    lg.setColor(1, 1, 1, 0.08)
    lg.setLineWidth(0.9)
    theme.drawChamferRect("line", px + 3, py + 3, pw - 6, ph - 6, max(4, cut - 3))
    lg.setLineWidth(1)
    return
  end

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
