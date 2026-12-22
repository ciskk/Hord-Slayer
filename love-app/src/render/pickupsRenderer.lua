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

  -- 1. Field Drops (pickupsRenderer.js:18-55) with <5s blink
  local drops = world.drops or {}
  for i = 1, #drops do
    local d = drops[i]
    if not vL or (d.x >= vL and d.x <= vR and d.y >= vT and d.y <= vB) then
      local life = (d.life ~= nil) and d.life or 1200
      if not (life < 300 and (floor(life / 10) % 2 == 0)) then
        local kind = d.kind or d.type or "HEART"
        local dx, dy = d.x, d.y
        if kind == "HEART" or kind == "HP" then
          lg.setColor(231 / 255, 76 / 255, 60 / 255, 1) -- #e74c3c
          lg.circle("fill", dx - 3, dy - 2, 4, 14)
          lg.circle("fill", dx + 3, dy - 2, 4, 14)
          lg.polygon("fill", dx - 7, dy - 1, dx + 7, dy - 1, dx, dy + 7)
        elseif kind == "MAGNET" then
          -- Upward horseshoe arch matching Canvas2D arc(0, 0, 6, Math.PI, 0)
          lg.setColor(52 / 255, 152 / 255, 219 / 255, 1) -- #3498db
          lg.setLineWidth(3)
          lg.arc("line", "open", dx, dy, 6, PI, TAU, 16)
          lg.setLineWidth(1)
        elseif kind == "CLOCK" then
          lg.setColor(0, 210 / 255, 211 / 255, 1) -- #00d2d3
          lg.circle("fill", dx, dy, 7, 18)
        elseif kind == "GOLD" then
          local bob = sin(fc * 0.14 + (d.x or 0) * 0.05) * 1.4
          local cy = dy + bob
          -- Ground contact shadow
          lg.setColor(0, 0, 0, 0.30)
          lg.ellipse("fill", dx, dy + 6.5, 5.2, 2.0, 14)
          -- Outer milled dark-gold rim (#9e6104)
          lg.setColor(158 / 255, 97 / 255, 4 / 255, 1)
          lg.circle("fill", dx, cy, 6.2, 18)
          -- Rich metallic gold face (#f1c40f)
          lg.setColor(241 / 255, 196 / 255, 15 / 255, 1)
          lg.circle("fill", dx, cy, 5.2, 18)
          -- Upper-left subtle warm gold sheen half
          lg.setColor(255 / 255, 224 / 255, 102 / 255, 0.55)
          lg.arc("fill", "pie", dx, cy, 5.0, PI * 0.85, PI * 1.85, 12)
          -- Inner recessed bevel ring (#c77c06)
          lg.setColor(199 / 255, 124 / 255, 6 / 255, 0.95)
          lg.setLineWidth(0.9)
          lg.circle("line", dx, cy, 3.8, 16)
          -- Central embossed royal diamond crest (#ffe985)
          lg.setColor(1, 233 / 255, 133 / 255, 1)
          lg.polygon("fill", dx, cy - 2.6, dx + 1.9, cy, dx, cy + 2.6, dx - 1.9, cy)
          -- Animated diagonal specular sheen band
          local sheen = (sin(fc * 0.12 + (d.y or 0) * 0.04) + 1) * 0.5
          if sheen > 0.35 then
            lg.setColor(1, 1, 1, (sheen - 0.35) * 0.85)
            lg.setLineWidth(1.2)
            lg.line(dx - 2.6, cy + 1.9, dx + 2.1, cy - 2.6)
          end
          -- Crisp upper-left glint dot
          lg.setColor(1, 1, 1, 0.95)
          lg.circle("fill", dx - 1.8, cy - 2.0, 0.9, 8)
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

  local haloSegs = (gemCount > 60) and 12 or 22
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
      local br, bg, bb = hexToRgb(baseColor)
      local baseR = g.radius or (isSuper and 10.5 or (baseColor == "#f1c40f" and 6.5 or (baseColor == "#2ecc71" and 5.0 or 3.5)))

      if simpleEffects then
        local rx = baseR * 0.95
        local ry = baseR * 1.35
        if not isSuper and baseColor == "#f1c40f" then
          -- Crisp 2-tone faceted golden crystal in performance mode
          lg.setColor(214 / 255, 137 / 255, 16 / 255, 1) -- #d68910
          lg.polygon("fill", gx, gy - ry, gx - rx, gy, gx, gy + ry)
          lg.setColor(255 / 255, 229 / 255, 102 / 255, 1) -- #ffe566
          lg.polygon("fill", gx, gy - ry, gx + rx, gy, gx, gy + ry)
          lg.setColor(1, 243 / 255, 176 / 255, 1) -- #fff3b0
          lg.setLineWidth(1.2)
          lg.polygon("line", gx, gy - ry, gx + rx, gy, gx, gy + ry, gx - rx, gy)
          lg.setLineWidth(1)
        else
          lg.setColor(br, bg, bb, 1)
          lg.polygon("fill", gx, gy - ry, gx + rx, gy, gx, gy + ry, gx - rx, gy)
          if isSuper then
            lg.setColor(1, 1, 1, 1)
            lg.setLineWidth(1.3)
            lg.polygon("line", gx, gy - ry, gx + rx, gy, gx, gy + ry, gx - rx, gy)
          end
        end
      else
        local pulseOff = g.pulseOffset or (i * 0.7)
        local isGold = (not isSuper) and (baseColor == "#f1c40f")
        local pulse = sin(fc * 0.16 + pulseOff) * (isSuper and 2.2 or 1.2)
        local rad = max(3, baseR + pulse)

        -- 1. Smooth feathered 3-layer soft luminescence (replaces harsh flat circle)
        local hrGlow, hgGlow, hbGlow = br, bg, bb
        if isSuper then
          hrGlow, hgGlow, hbGlow = 224 / 255, 86 / 255, 253 / 255
        elseif isGold then
          hrGlow, hgGlow, hbGlow = 241 / 255, 196 / 255, 15 / 255
        elseif baseColor == "#2ecc71" then
          hrGlow, hgGlow, hbGlow = 46 / 255, 204 / 255, 113 / 255
        else
          hrGlow, hgGlow, hbGlow = 0, 210 / 255, 211 / 255
        end
        lg.setColor(hrGlow, hgGlow, hbGlow, isSuper and 0.11 or 0.09)
        lg.circle("fill", gx, gy, rad * 2.1, haloSegs)
        lg.setColor(hrGlow, hgGlow, hbGlow, isSuper and 0.18 or 0.15)
        lg.circle("fill", gx, gy, rad * 1.6, haloSegs)
        lg.setColor(hrGlow, hgGlow, hbGlow, isSuper and 0.26 or 0.22)
        lg.circle("fill", gx, gy, rad * 1.2, haloSegs)

        local rx = rad * 0.95
        local ry = rad * 1.35

        if isGold then
          -- Subtle rotating thin golden energy ring + 2 orbiting sparkles (LOD-safe)
          local ringR = rad * 1.48
          lg.setColor(1, 232 / 255, 128 / 255, 0.36)
          lg.setLineWidth(0.9)
          lg.circle("line", gx, gy, ringR, 20)
          if gemCount <= 55 then
            local orbAng = fc * 0.10 + pulseOff
            lg.setColor(1, 245 / 255, 192 / 255, 0.92)
            lg.circle("fill", gx + cos(orbAng) * ringR, gy + sin(orbAng) * ringR, 1.35, 8)
            lg.circle("fill", gx + cos(orbAng + PI) * ringR, gy + sin(orbAng + PI) * ringR, 1.15, 8)
          end

          -- 2. 4-facet royal-cut golden crystal diamond
          -- Top-left facet (#ffe66d)
          lg.setColor(1.0, 0.90, 0.43, 1)
          lg.polygon("fill", gx, gy - ry, gx - rx, gy, gx, gy)
          -- Top-right facet (#fff8cc)
          lg.setColor(1.0, 0.97, 0.80, 1)
          lg.polygon("fill", gx, gy - ry, gx + rx, gy, gx, gy)
          -- Bottom-left facet (#b86d03)
          lg.setColor(0.72, 0.43, 0.01, 1)
          lg.polygon("fill", gx, gy + ry, gx - rx, gy, gx, gy)
          -- Bottom-right facet (#e69c00)
          lg.setColor(0.90, 0.61, 0.00, 1)
          lg.polygon("fill", gx, gy + ry, gx + rx, gy, gx, gy)

          -- Crisp internal facet bevel ridges
          lg.setColor(1, 243 / 255, 176 / 255, 0.65)
          lg.setLineWidth(0.8)
          lg.line(gx, gy - ry, gx, gy + ry)
          lg.setColor(184 / 255, 109 / 255, 3 / 255, 0.55)
          lg.line(gx - rx, gy, gx + rx, gy)

          -- Warm gold outer rim (#fff3b0)
          lg.setColor(1, 243 / 255, 176 / 255, 0.95)
          lg.setLineWidth(1.3)
          lg.polygon("line", gx, gy - ry, gx + rx, gy, gx, gy + ry, gx - rx, gy)

          -- Incandescent white-gold core diamond
          local crx, cry = rx * 0.36, ry * 0.36
          lg.setColor(1, 242 / 255, 166 / 255, 0.92)
          lg.polygon("fill", gx, gy - cry, gx + crx, gy, gx, gy + cry, gx - crx, gy)
          lg.setColor(1, 1, 1, 1)
          lg.polygon("fill", gx, gy - cry * 0.58, gx + crx * 0.58, gy, gx, gy + cry * 0.58, gx - crx * 0.58, gy)
        else
          -- 2. Two-tone faceted crystal diamond (cyan/green/super)
          -- Left facet (base color)
          lg.setColor(br, bg, bb, 1)
          lg.polygon("fill", gx, gy - ry, gx - rx, gy, gx, gy + ry)
          -- Right facet (brighter highlight)
          local hr, hg, hb
          if isSuper then hr, hg, hb = 243 / 255, 164 / 255, 252 / 255
          elseif baseColor == "#2ecc71" then hr, hg, hb = 85 / 255, 239 / 255, 196 / 255
          else hr, hg, hb = 129 / 255, 236 / 255, 236 / 255 end
          lg.setColor(hr, hg, hb, 1)
          lg.polygon("fill", gx, gy - ry, gx + rx, gy, gx, gy + ry)

          -- Crisp white outer border
          lg.setColor(1, 1, 1, isSuper and 1.0 or 0.85)
          lg.setLineWidth(1.3)
          lg.polygon("line", gx, gy - ry, gx + rx, gy, gx, gy + ry, gx - rx, gy)

          -- Incandescent white inner core ellipse
          lg.setColor(1, 1, 1, 1)
          lg.ellipse("fill", gx, gy, rx * 0.32, ry * 0.32, 12)
        end

        -- 3. 4-point star sparkle glint (LOD capped above 35 gems)
        local allowGlint = gemCount <= 35 or isSuper or isGold or ((i - 1) % 3 == 0)
        local glintPhase = allowGlint and sin(fc * 0.22 + pulseOff) or -1
        if glintPhase > 0.3 then
          local gs = (isSuper and 4.5 or (isGold and 3.8 or 3.0)) * glintPhase
          local gcx = gx - rx * 0.22
          local gcy = gy - ry * 0.35
          lg.setColor(1, 1, 1, 1)
          lg.polygon("fill", gcx, gcy - gs, gcx + gs * 0.28, gcy, gcx, gcy + gs, gcx - gs * 0.28, gcy)
          lg.polygon("fill", gcx - gs, gcy, gcx, gcy - gs * 0.28, gcx + gs, gcy, gcx, gcy + gs * 0.28)
        end

        -- 4. Super gem orbital spark & ring
        if isSuper then
          local sparkAng = fc * 0.14 + pulseOff
          local sparkDist = rad * 1.8
          lg.setColor(1, 1, 1, 1)
          lg.circle("fill", gx + cos(sparkAng) * sparkDist, gy + sin(sparkAng) * sparkDist, 1.6, 10)
          lg.setColor(1, 1, 1, 0.45)
          lg.setLineWidth(0.9)
          lg.circle("line", gx, gy, sparkDist, 24)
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

-- World-space overlay FX: pulse rings, crisp 3x3 particles, parabolic centered damage texts (renderer.js:1230-1261)
function M.drawOverlayFX(world, fontSmall)
  if not world then return end
  local fxAlpha = deathAnimation.getProjectileFadeAlpha(world)
  if fxAlpha <= 0.001 then return end
  local lg = love.graphics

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

  -- 2. Crisp 3x3 square hit particles (renderer.js:1239-1240)
  local parts = world.particles or {}
  for i = 1, #parts do
    local p = parts[i]
    local cr, cg, cb = hexToRgb(p.color or "#ff6b6b")
    lg.setColor(cr, cg, cb, fxAlpha)
    lg.rectangle("fill", p.x, p.y, 3, 3)
  end

  -- 3. Centered parabolic damage numbers (bold 16px crit w/ #d35400 outline / bold 12px normal)
  local texts = world.damageTexts or {}
  if #texts > 0 then
    local prevFont = lg.getFont()
    local critFont = theme.font("outfit", 32, 700)
    local normFont = theme.font("outfit", 24, 700)
    local critDirs = (#texts > 18) and 4 or #CRIT_OUTLINE_DIRS
    for i = 1, #texts do
      local dt = texts[i]
      local maxL = max(1, dt.maxLife or (dt.isCrit and 38 or 30))
      local alpha = max(0, (dt.life or 0) / maxL) * fxAlpha
      if alpha > 0.01 then
        local txt = tostring(dt.text or "")
        local cr, cg, cb = hexToRgb(dt.color or (dt.isCrit and "#f1c40f" or "#ffffff"))
        if dt.isCrit then
          lg.setFont(critFont)
          local hw = critFont:getWidth(txt) * 0.25
          local hh = critFont:getHeight() * 0.25
          local dx, dy = dt.x - hw, dt.y - hh
          lg.setColor(211 / 255, 84 / 255, 0, alpha) -- #d35400
          for dIdx = 1, critDirs do
            local d = CRIT_OUTLINE_DIRS[dIdx]
            lg.print(txt, dx + d[1], dy + d[2], 0, 0.5, 0.5)
          end
          lg.setColor(cr, cg, cb, alpha)
          lg.print(txt, dx, dy, 0, 0.5, 0.5)
        else
          lg.setFont(normFont)
          local hw = normFont:getWidth(txt) * 0.25
          local hh = normFont:getHeight() * 0.25
          lg.setColor(cr, cg, cb, alpha)
          lg.print(txt, dt.x - hw, dt.y - hh, 0, 0.5, 0.5)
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
