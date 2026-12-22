-- Reusable 1:1 Altar dos Condenados vector primitives & widgets
-- (zero missing TTF glyphs: stars, diamonds, triangles, runic circuit, laser bars, relic pips, catalyst CTA).

local lg = love.graphics
local theme = require("src.ui.theme")
local vectorIcons = require("src.ui.vectorIcons")
local widgets = require("src.ui.widgets")
local vg = require("src.render.vg")

local sin = math.sin
local max = math.max
local min = math.min
local floor = math.floor

local M = {}

-- Crisp convex 4-point star (2 crossed narrow diamonds — safe triangulation, replaces missing ✦)
function M.drawStar4(cx, cy, r, col, alpha)
  local a = alpha or (col and col[4]) or 1
  local w = r * 0.28
  lg.setColor(col[1], col[2], col[3], a)
  lg.polygon("fill", cx, cy - r, cx + w, cy, cx, cy + r, cx - w, cy)
  lg.polygon("fill", cx - r, cy, cx, cy - w, cx + r, cy, cx, cy + w)
end

-- Crisp filled/empty diamond (replaces missing ◆ / ◇)
function M.drawDiamond(cx, cy, r, filled, col, alpha)
  local a = alpha or (col and col[4]) or 1
  if filled then
    lg.setColor(col[1], col[2], col[3], a)
    lg.polygon("fill", cx, cy - r, cx + r * 0.85, cy, cx, cy + r, cx - r * 0.85, cy)
  else
    lg.setColor(col[1], col[2], col[3], a * 0.55)
    lg.setLineWidth(1.0)
    lg.polygon("line", cx, cy - r, cx + r * 0.85, cy, cx, cy + r, cx - r * 0.85, cy)
  end
end

function M.drawDifficultyDiamonds(cx, cy, count, maxCount, col, spacing, r)
  maxCount = maxCount or 3
  spacing = spacing or 10
  r = r or 3.6
  for i = 1, maxCount do
    local dx = cx + (i - 1) * spacing
    local filled = (i <= count)
    M.drawDiamond(dx, cy, r, filled, filled and col or { 0.42, 0.48, 0.58 }, filled and 0.96 or 0.72)
  end
end

-- Crisp triangle chevron (replaces missing ▲ / ▼ / ▾)
function M.drawTriangle(cx, cy, r, dir, col, alpha)
  local a = alpha or (col and col[4]) or 1
  lg.setColor(col[1], col[2], col[3], a)
  if dir == "up" then
    lg.polygon("fill", cx, cy - r * 0.75, cx + r, cy + r * 0.65, cx - r, cy + r * 0.65)
  else
    lg.polygon("fill", cx - r, cy - r * 0.65, cx + r, cy - r * 0.65, cx, cy + r * 0.75)
  end
end

-- Horizontal fade rule line
function M.drawFadeRule(x, y, w, col, mode, alpha)
  local a = alpha or 0.65
  local segs = 12
  local sw = w / segs
  lg.setLineWidth(1.0)
  for i = 0, segs - 1 do
    local t = (i + 0.5) / segs
    local fa
    if mode == "left_to_right" then
      fa = t
    elseif mode == "right_to_left" then
      fa = 1 - t
    else
      fa = 1 - math.abs(t - 0.5) * 2
    end
    lg.setColor(col[1], col[2], col[3], a * fa)
    lg.line(x + i * sw, y, x + (i + 1) * sw, y)
  end
end

-- Exact .sigil-runic-circuit from characterSelectModal.js:1301-1308 (viewBox 200x64)
function M.drawRunicCircuit(x, y, w, h, col, alpha)
  local sx, sy = w / 200, h / 64
  local r, g, b = col[1], col[2], col[3]
  lg.setColor(r, g, b, alpha)
  lg.setLineWidth(1.2)
  lg.line(x + 80 * sx, y + 2 * sy, x + 140 * sx, y + 2 * sy, x + 160 * sx, y + 18 * sy, x + 198 * sx, y + 18 * sy)
  lg.setLineWidth(1.0)
  lg.line(x + 125 * sx, y + 2 * sy, x + 138 * sx, y + 14 * sy, x + 138 * sx, y + 46 * sy, x + 152 * sx, y + 62 * sy, x + 198 * sx, y + 62 * sy)
  lg.circle("fill", x + 198 * sx, y + 18 * sy, 2.0)
  lg.circle("fill", x + 198 * sx, y + 62 * sy, 2.0)
  lg.circle("fill", x + 80 * sx, y + 2 * sy, 1.5)
  local gx, gy = x + 180 * sx, y + 42 * sy
  lg.setLineWidth(0.9)
  lg.polygon("line", gx, gy - 5 * sy, gx + 5 * sx, gy, gx, gy + 5 * sy, gx - 5 * sx, gy)
end

-- Rotated diamond notification pip (character-select.css:292-391)
function M.drawRelicPip(cx, cy, color, kind, clock, compact)
  local pulse = ((clock or 0) * 0.5) % 1
  local baseSz = compact and 8 or 10
  local ringR = (compact and 5 or 7) * (0.6 + pulse * 1.4)
  lg.setColor(color[1], color[2], color[3], (1 - pulse) * 0.72)
  lg.setLineWidth(1.3)
  lg.circle("line", cx, cy, ringR)

  local dy = sin((clock or 0) * 2.8) * 1.4
  local r = baseSz * 0.62
  lg.setColor(color[1], color[2], color[3], 0.45)
  lg.circle("fill", cx, cy + dy, r + 3.2)

  lg.setColor(color[1], color[2], color[3], 1)
  lg.polygon("fill", cx, cy + dy - r, cx + r, cy + dy, cx, cy + dy + r, cx - r, cy + dy)
  lg.setColor(1, 1, 1, 0.96)
  lg.setLineWidth(1.0)
  lg.polygon("line", cx, cy + dy - r, cx + r, cy + dy, cx, cy + dy + r, cx - r, cy + dy)

  if kind == "talents" then
    lg.setColor(0.18, 0.10, 0.01, 0.92)
    lg.circle("fill", cx, cy + dy, compact and 1.6 or 2.0)
  else
    lg.setColor(0.04, 0.06, 0.12, 0.9)
    M.drawStar4(cx, cy + dy, compact and 2.1 or 2.7, { 0.06, 0.04, 0.10 }, 0.9)
  end
  lg.setLineWidth(1)
end

-- Gradient bar (horizontal) using smooth multi-slice fill (zero allocation)
function M.drawLaserBar(x, y, w, h, ratio, colFrom, colTo)
  ratio = max(0, min(1, ratio or 0))
  -- Track
  lg.setColor(0, 0, 0, 0.62)
  lg.rectangle("fill", x, y, w, h, 4, 4)
  lg.setColor(1, 1, 1, 0.08)
  lg.setLineWidth(1.0)
  lg.rectangle("line", x, y, w, h, 4, 4)

  if ratio > 0.005 then
    local fw = max(4, w * ratio)
    -- Subtle outer glow
    lg.setColor(colTo[1], colTo[2], colTo[3], 0.22)
    lg.rectangle("fill", x - 1, y - 1, fw + 2, h + 2, 4, 4)
    local slices = 10
    local sw = fw / slices
    for i = 0, slices - 1 do
      local t = (i + 0.5) / slices
      local r = colFrom[1] + (colTo[1] - colFrom[1]) * t
      local g = colFrom[2] + (colTo[2] - colFrom[2]) * t
      local b = colFrom[3] + (colTo[3] - colFrom[3]) * t
      lg.setColor(r, g, b, 0.98)
      local rad = (i == 0 or i == slices - 1) and 3 or 0
      lg.rectangle("fill", x + i * sw, y + 0.5, sw + 0.6, h - 1, rad, rad)
    end
    -- Specular top highlight
    lg.setColor(1, 1, 1, 0.24)
    lg.rectangle("fill", x + 2, y + 1, max(0, fw - 4), 1.5, 1, 1)
  end

  -- 4 dark pip dividers at 20/40/60/80%
  lg.setColor(0, 0, 0, 0.52)
  lg.setLineWidth(1.0)
  for p = 1, 4 do
    local px = x + w * (p * 0.2)
    lg.line(px, y, px, y + h)
  end
end

-- Diagonal clipped shimmer sweep (zero allocation)
function M.drawShimmerSweep(x, y, w, h, r, clock, period, color, alpha)
  period = period or 3.2
  local phase = ((clock or 0) % period) / (period * 0.35)
  if phase < 0 or phase > 1 then return end
  local sx = x - w * 0.55 + phase * (w * 2.1)
  local sw = w * 0.38
  local skew = h * 0.36
  lg.push("all")
  lg.intersectScissor(floor(x), floor(y), math.ceil(w), math.ceil(h))
  local c = color or { 1, 1, 1 }
  local a = alpha or 0.32
  lg.setColor(c[1], c[2], c[3], a * 0.45)
  lg.polygon("fill", sx, y + h, sx + skew, y, sx + skew + sw, y, sx + sw, y + h)
  lg.setColor(c[1], c[2], c[3], a)
  lg.polygon("fill", sx + sw * 0.28, y + h, sx + skew + sw * 0.28, y, sx + skew + sw * 0.72, y, sx + sw * 0.72, y + h)
  lg.pop()
end

-- Catalytic Ignition CTA (.btn-ignition-catalyst) with 4 convex corner stars & shimmer
function M.drawCatalystCTA(id, x, y, w, h, label, accentRgb, onClick, opts)
  opts = opts or {}
  local locked = not not opts.locked
  local clock = opts.clock or widgets.getClock()
  local hit = widgets.registerRect(id, x, y, w, h, onClick)
  local rad = h * 0.5
  local lift = hit.hovered and -2 or 0
  local by = y + lift

  local cA = locked and { 65/255, 16/255, 26/255 } or accentRgb
  local cB = locked and { 150/255, 25/255, 45/255 } or { accentRgb[1] * 0.74, accentRgb[2] * 0.74, accentRgb[3] * 0.74 }
  local glowCol = locked and { 1, 118/255, 117/255 } or accentRgb

  -- Outer glow halo
  local ga = hit.hovered and 0.42 or 0.22
  lg.setColor(glowCol[1], glowCol[2], glowCol[3], ga * 0.45)
  lg.rectangle("fill", x - 5, by - 4, w + 10, h + 8, rad + 4, rad + 4)
  lg.setColor(glowCol[1], glowCol[2], glowCol[3], ga)
  lg.rectangle("fill", x - 2, by - 2, w + 4, h + 4, rad + 2, rad + 2)

  -- Drop shadow
  lg.setColor(0, 0, 0, 0.72)
  lg.rectangle("fill", x, by + 5, w, h, rad, rad)

  -- Gradient body
  vg.push()
  vg.setIdentity()
  local g = vg.linearGradient(x, by, x + w, by + h, {
    { 0.0, { cA[1], cA[2], cA[3], 1 } },
    { 0.5, { cB[1], cB[2], cB[3], 1 } },
    { 1.0, { cA[1], cA[2], cA[3], 1 } }
  })
  vg.setFillGradient(g)
  vg.beginPath()
  vg.roundRect("fill", x, by, w, h, rad)
  vg.setFillGradient(nil)
  vg.pop()

  -- Hover brightness lift
  if hit.hovered then
    lg.setColor(1, 1, 1, 0.14)
    lg.rectangle("fill", x, by, w, h, rad, rad)
  end

  -- Shimmer sweep
  M.drawShimmerSweep(x, by, w, h, rad, clock, 3.2, locked and { 1, 0.46, 0.46 } or { 1, 1, 1 }, locked and 0.30 or 0.42)

  -- Top specular line + border
  lg.setColor(1, 1, 1, locked and 0.25 or 0.55)
  lg.setLineWidth(1.0)
  lg.line(x + rad, by + 1.5, x + w - rad, by + 1.5)
  lg.setColor(glowCol[1], glowCol[2], glowCol[3], 0.95)
  lg.setLineWidth(1.5)
  lg.rectangle("line", x, by, w, h, rad, rad)
  lg.setLineWidth(1)

  -- 4 corner convex stars (like .corner-spark)
  local spCol = locked and { 1, 234/255, 167/255 } or { 1, 1, 1 }
  local spScale = hit.hovered and 6.2 or 4.6
  local spA = 0.72 + 0.28 * sin(clock * 2.2)
  M.drawStar4(x + 3, by + 3, spScale, spCol, spA)
  M.drawStar4(x + w - 3, by + 3, spScale * 0.9, spCol, spA)
  M.drawStar4(x + 3, by + h - 3, spScale * 0.85, spCol, spA * 0.85)
  M.drawStar4(x + w - 3, by + h - 3, spScale, spCol, spA)

  -- Label & hotkey hint
  local f = theme.font("cinzel", opts.fontSize or 12, 900)
  local textCol = locked and { 1, 184/255, 184/255 } or { 4/255, 5/255, 8/255 }
  lg.setFont(f)

  if opts.hideHotkey then
    local totalW = f:getWidth(label) + (locked and 20 or 0)
    local sx = x + (w - totalW) * 0.5
    if locked then
      vectorIcons.drawNavIcon("lock", sx + 7, by + h * 0.5, 13, { 1, 118/255, 117/255 }, 1)
      sx = sx + 20
    end
    lg.setColor(textCol[1], textCol[2], textCol[3], 1)
    lg.print(label, sx, by + (h - f:getHeight()) * 0.5)
  else
    local lx = x + 22
    if locked then
      vectorIcons.drawNavIcon("lock", lx + 6, by + h * 0.5, 13, { 1, 118/255, 117/255 }, 1)
      lx = lx + 20
    end
    lg.setColor(textCol[1], textCol[2], textCol[3], 1)
    lg.print(label, lx, by + (h - f:getHeight()) * 0.5)

    local hk = opts.hotkey
    if hk and hk ~= "" then
      local hf = theme.font("outfit", 9.5, 900)
      local hkw = hf:getWidth(hk) + 14
      local hkh = 20
      local hkx = x + w - hkw - 16
      local hky = by + (h - hkh) * 0.5
      if locked then
        lg.setColor(1, 118/255, 117/255, 0.22)
        lg.rectangle("fill", hkx, hky, hkw, hkh, 4, 4)
        lg.setColor(1, 118/255, 117/255, 0.45)
        lg.rectangle("line", hkx, hky, hkw, hkh, 4, 4)
        lg.setColor(1, 234/255, 167/255, 1)
      else
        lg.setColor(1, 1, 1, 0.30)
        lg.rectangle("fill", hkx, hky, hkw, hkh, 4, 4)
        lg.setColor(0, 0, 0, 0.16)
        lg.rectangle("line", hkx, hky, hkw, hkh, 4, 4)
        lg.setColor(4/255, 5/255, 8/255, 0.88)
      end
      lg.setFont(hf)
      lg.printf(hk, hkx, hky + (hkh - hf:getHeight()) * 0.5, hkw, "center")
    end
  end
  lg.setLineWidth(1)
  return hit
end

-- Helper to format cooldown cleanly (7s, 6s, 4.9s, 10s, 6.5s)
function M.formatCooldown(frames)
  local sec = (frames or 420) / 60
  if math.abs(sec - floor(sec + 0.5)) < 0.05 then
    return string.format("%ds", floor(sec + 0.5))
  end
  return string.format("%.1fs", sec)
end

-- Heraldic circular medallion for Roster Cards & Locked Modal
function M.drawCrestMedallion(cx, cy, radius, heroKey, accentCol, unlocked, active, lockedModal)
  if lockedModal then
    lg.setColor(1, 118/255, 117/255, 0.22)
    lg.circle("fill", cx, cy, radius + 6)
    lg.setColor(45/255, 14/255, 25/255, 0.96)
    lg.circle("fill", cx, cy, radius)
    lg.setColor(1, 118/255, 117/255, 0.78)
    lg.setLineWidth(1.8)
    lg.circle("line", cx, cy, radius)
    vectorIcons.drawHeroEmblem(heroKey, cx, cy, radius * 1.15, { 1, 1, 1 }, 0.98)
    local lx, ly = cx + radius * 0.72, cy + radius * 0.72
    lg.setColor(20/255, 7/255, 10/255, 1)
    lg.circle("fill", lx, ly, 10)
    lg.setColor(1, 118/255, 117/255, 1)
    lg.setLineWidth(1.4)
    lg.circle("line", lx, ly, 10)
    vectorIcons.drawNavIcon("lock", lx, ly, 10, { 1, 118/255, 117/255 }, 1)
    lg.setLineWidth(1)
    return
  end

  if active and unlocked then
    lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.24)
    lg.circle("fill", cx, cy, radius + 5)
  end
  lg.setColor(14/255, 20/255, 36/255, 0.98)
  lg.circle("fill", cx, cy, radius)
  lg.setColor(6/255, 9/255, 16/255, 0.7)
  lg.circle("fill", cx, cy, radius * 0.78)

  local bdCol = unlocked and accentCol or { 75/255, 85/255, 99/255 }
  lg.setColor(bdCol[1], bdCol[2], bdCol[3], (active and 1) or (unlocked and 0.85 or 0.7))
  lg.setLineWidth(1.5)
  lg.circle("line", cx, cy, radius)

  local embCol = (active and unlocked) and { 1, 1, 1 } or (unlocked and accentCol or { 0.48, 0.52, 0.60 })
  vectorIcons.drawHeroEmblem(heroKey, cx, cy, radius * 1.15, embCol, unlocked and 0.98 or 0.65)

  if not unlocked then
    local lx, ly = cx + radius * 0.74, cy + radius * 0.74
    lg.setColor(24/255, 10/255, 18/255, 1)
    lg.circle("fill", lx, ly, 7.5)
    lg.setColor(1, 118/255, 117/255, 1)
    lg.setLineWidth(1.0)
    lg.circle("line", lx, ly, 7.5)
    vectorIcons.drawNavIcon("lock", lx, ly, 8.5, { 1, 118/255, 117/255 }, 1)
  end
  lg.setLineWidth(1)
end

return M
