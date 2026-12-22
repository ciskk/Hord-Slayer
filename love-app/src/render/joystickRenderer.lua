-- Screen-space Virtual Joystick Renderer: Floating ("Astrolábio Espectral") & Dynamic ("Selo Rúnico de Tensão").
local vg = require("src.render.vg")

local math_cos = math.cos
local math_sin = math.sin
local math_sqrt = math.sqrt
local math_atan2 = math.atan2
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local math_random = math.random

local joystickRenderer = {}

local MAX_TRAIL = 5
local MAX_PARTICLES = 24

local vis = {
  alpha = 0,
  scale = 0.9,
  lastStartX = 0,
  lastStartY = 0,
  curX = 0,
  curY = 0,
  angle = 0,
  wasSaturated = false,
  ghostTrails = {},
  particles = {}
}

local function spawnSaturationBurst(x, y, isDynamic)
  local count = isDynamic and 8 or 6
  for _ = 1, count do
    if #vis.particles >= MAX_PARTICLES then break end
    local ang = math_random() * math_pi * 2
    local spd = 1.2 + math_random() * 2.8
    local color
    if isDynamic then
      color = (math_random() > 0.5) and { 241/255, 196/255, 15/255 } or { 231/255, 76/255, 60/255 }
    else
      color = (math_random() > 0.5) and { 0, 206/255, 201/255 } or { 1, 234/255, 167/255 }
    end
    vis.particles[#vis.particles + 1] = {
      x = x, y = y,
      vx = math_cos(ang) * spd,
      vy = math_sin(ang) * spd,
      life = 1.0,
      decay = 0.045 + math_random() * 0.035,
      color = color,
      size = 1.8 + math_random() * 1.8
    }
  end
end

local function updateParticles(dt60)
  local drag = 0.93 ^ dt60
  for i = #vis.particles, 1, -1 do
    local p = vis.particles[i]
    p.x = p.x + p.vx * dt60
    p.y = p.y + p.vy * dt60
    p.vx = p.vx * drag
    p.vy = p.vy * drag
    p.life = p.life - p.decay * dt60
    if p.life <= 0 then
      table.remove(vis.particles, i)
    end
  end
end

local function drawFloatingMode(startX, startY, curX, curY, radius, dist, angle, mag, isSat, idlePulse, tFrame)
  local dx = curX - startX
  local dy = curY - startY

  -- 1. Ghost Trails
  local trailLen = #vis.ghostTrails
  for i = 1, trailLen do
    local pt = vis.ghostTrails[i]
    local trailAlpha = pt.alpha * (1 - (i - 1) / trailLen) * 0.35
    if trailAlpha > 0.01 then
      vg.setStrokeColor(0, 206/255, 201/255, trailAlpha)
      vg.setLineWidth(1)
      vg.strokeCircle(pt.x, pt.y, radius * (0.88 - (i - 1) * 0.08), 28)
    end
  end

  -- 2. Background Gradient Disc
  local bgStops
  if isSat then
    bgStops = {
      { 0.0, { 18/255, 22/255, 34/255, 0.65 } },
      { 0.7, { 12/255, 18/255, 28/255, 0.42 } },
      { 1.0, { 241/255, 196/255, 15/255, 0 } }
    }
  else
    bgStops = {
      { 0.0, { 10/255, 18/255, 30/255, 0.58 } },
      { 0.7, { 6/255, 14/255, 24/255, 0.35 } },
      { 1.0, { 0, 206/255, 201/255, 0 } }
    }
  end
  vg.setFillGradient(vg.radialGradient(startX, startY, 4, startX, startY, radius + 6, bgStops))
  vg.fillCircle(startX, startY, radius + 5, 32)

  -- 3. Outer & Inner Rings
  if isSat then
    vg.setStrokeColor(1, 234/255, 167/255, 0.85)
    vg.setLineWidth(2.2)
  else
    vg.setStrokeColor(0, 206/255, 201/255, 0.32 + mag * 0.35)
    vg.setLineWidth(1.6)
  end
  vg.strokeCircle(startX, startY, radius, 36)

  if isSat then
    vg.setStrokeColor(241/255, 196/255, 15/255, 0.25)
  else
    vg.setStrokeColor(116/255, 185/255, 1, 0.18)
  end
  vg.setLineWidth(1)
  vg.strokeCircle(startX, startY, radius * 0.72, 32)

  -- 4. 4 Rotating Cardinal Markers
  vg.push()
  vg.translate(startX, startY)
  vg.rotate(tFrame * 0.006 + angle * 0.18)
  for i = 0, 3 do
    vg.rotate(math_pi * 0.5)
    if isSat then
      vg.setStrokeColor(241/255, 196/255, 15/255, 1)
    else
      vg.setStrokeColor(0, 206/255, 201/255, 0.55)
    end
    vg.setLineWidth(1.6)
    vg.polyline({ { radius - 5, 0 }, { radius + 3, 0 } })
    if i % 2 == 0 then
      if isSat then vg.setFillColor(1, 1, 1, 1) else vg.setFillColor(0, 206/255, 201/255, 1) end
      vg.fillCircle(radius + 5, 0, 1.6, 10)
    end
  end
  vg.pop()

  -- 5. Deadzone Orb
  local deadR = radius * 0.14 + idlePulse * 0.6
  if isSat then
    vg.setFillColor(241/255, 196/255, 15/255, 0.08)
  else
    vg.setFillColor(0, 206/255, 201/255, 0.08)
  end
  vg.fillCircle(startX, startY, deadR, 18)
  vg.setStrokeColor(1, 1, 1, 0.22)
  vg.setLineWidth(1)
  vg.strokeCircle(startX, startY, deadR, 18)

  -- 6. Tapered Plasma Cone Beam
  if mag > 0.06 and dist > 3 then
    local nx, ny = dx / dist, dy / dist
    local perpX, perpY = -ny, nx
    local baseW, tipW = 7, 2.2
    local beamStops = isSat
      and { { 0, { 241/255, 196/255, 15/255, 0.12 } }, { 1, { 1, 234/255, 167/255, 0.65 } } }
      or  { { 0, { 9/255, 132/255, 227/255, 0.08 } }, { 1, { 0, 206/255, 201/255, 0.60 } } }
    vg.setFillGradient(vg.linearGradient(startX, startY, curX, curY, beamStops))
    vg.fillPolygon({
      { startX + perpX * baseW, startY + perpY * baseW },
      { curX + perpX * tipW, curY + perpY * tipW },
      { curX - perpX * tipW, curY - perpY * tipW },
      { startX - perpX * baseW, startY - perpY * baseW }
    })

    if isSat then
      vg.setStrokeColor(1, 1, 1, 0.85)
    else
      vg.setStrokeColor(129/255, 236/255, 236/255, 0.75)
    end
    vg.setLineWidth(1.2)
    vg.polyline({ { startX, startY }, { curX, curY } })
  end

  -- 7. Knob
  local baseKnobR = isSat and 22 or 19
  local haloR = baseKnobR + 10 + (isSat and 4 or 0)
  local haloStops = isSat
    and { { 0, { 241/255, 196/255, 15/255, 0.42 } }, { 1, { 241/255, 196/255, 15/255, 0 } } }
    or  { { 0, { 0, 206/255, 201/255, 0.35 } }, { 1, { 0, 206/255, 201/255, 0 } } }
  vg.setFillGradient(vg.radialGradient(curX, curY, baseKnobR - 3, curX, curY, haloR, haloStops))
  vg.fillCircle(curX, curY, haloR, 28)

  local sphereStops = isSat
    and {
      { 0.0, "#ffffff" }, { 0.3, "#f1c40f" }, { 0.7, "#d35400" }, { 1.0, "#571800" }
    }
    or {
      { 0.0, "#ffffff" }, { 0.3, "#74b9ff" }, { 0.7, "#0984e3" }, { 1.0, "#151e29" }
    }
  vg.setFillGradient(vg.radialGradient(curX - 3, curY - 3, 2, curX, curY, baseKnobR, sphereStops))
  vg.fillCircle(curX, curY, baseKnobR, 28)

  if isSat then
    vg.setStrokeColor(1, 1, 1, 1)
  else
    vg.setStrokeColor(223/255, 230/255, 233/255, 0.85)
  end
  vg.setLineWidth(1.6)
  vg.strokeCircle(curX, curY, baseKnobR, 28)

  if mag > 0.12 then
    vg.push()
    vg.translate(curX, curY)
    vg.rotate(angle)
    if isSat then vg.setStrokeColor("#ffffff") else vg.setStrokeColor("#00cec9") end
    vg.setLineWidth(2.0)
    vg.polyline({
      { baseKnobR - 3, -5 },
      { baseKnobR + 4, 0 },
      { baseKnobR - 3, 5 }
    })
    vg.pop()
  end
end

local function drawDynamicMode(startX, startY, curX, curY, radius, dist, angle, mag, isSat)
  -- 1. Background Runic Seal
  local bgStops
  if isSat then
    bgStops = {
      { 0.0, { 40/255, 14/255, 18/255, 0.65 } },
      { 0.7, { 25/255, 10/255, 12/255, 0.45 } },
      { 1.0, { 231/255, 76/255, 60/255, 0 } }
    }
  else
    bgStops = {
      { 0.0, { 24/255, 14/255, 18/255, 0.55 } },
      { 0.7, { 16/255, 12/255, 16/255, 0.38 } },
      { 1.0, { 241/255, 196/255, 15/255, 0 } }
    }
  end
  vg.setFillGradient(vg.radialGradient(startX, startY, 4, startX, startY, radius + 6, bgStops))
  vg.fillCircle(startX, startY, radius + 6, 32)

  -- 2. Outer Ring + Dashed Inner Ring
  if isSat then
    vg.setStrokeColor(231/255, 76/255, 60/255, 0.95)
    vg.setLineWidth(2.6)
  else
    vg.setStrokeColor(241/255, 196/255, 15/255, 0.45)
    vg.setLineWidth(2.0)
  end
  vg.strokeCircle(startX, startY, radius, 36)

  if isSat then
    vg.setStrokeColor(1, 118/255, 117/255, 0.35)
  else
    vg.setStrokeColor(241/255, 196/255, 15/255, 0.22)
  end
  vg.setLineWidth(1)
  vg.dashedCircle(startX, startY, radius * 0.82, 4, 4, 0)

  -- 3. 8 Static Runic Nodes
  vg.push()
  vg.translate(startX, startY)
  for i = 0, 7 do
    local theta = i * math_pi * 0.25
    local nx = math_cos(theta) * radius
    local ny = math_sin(theta) * radius
    if isSat then vg.setFillColor("#ff7675") else vg.setFillColor("#f1c40f") end
    vg.fillCircle(nx, ny, (i % 2 == 0) and 2.6 or 1.8, 10)
    if isSat then
      vg.setStrokeColor(231/255, 76/255, 60/255, 0.22)
    else
      vg.setStrokeColor(241/255, 196/255, 15/255, 0.12)
    end
    vg.setLineWidth(0.8)
    vg.polyline({ { 0, 0 }, { nx * 0.65, ny * 0.65 } })
  end
  vg.pop()

  -- 4. Deadzone
  local deadR = radius * 0.14
  vg.setFillColor(231/255, 76/255, 60/255, 0.15)
  vg.fillCircle(startX, startY, deadR, 18)
  if isSat then
    vg.setStrokeColor("#ff7675")
  else
    vg.setStrokeColor(241/255, 196/255, 15/255, 0.55)
  end
  vg.setLineWidth(1.2)
  vg.strokeCircle(startX, startY, deadR, 18)

  -- 5. Elastic Tether
  if mag > 0.06 and dist > 3 then
    local stretchRatio = math_min(1.0, dist / radius)
    local tetherWidth = math_max(1.4, 3.8 - stretchRatio * 2.2)
    local tetherStops = isSat
      and { { 0, "#f1c40f" }, { 0.5, "#e74c3c" }, { 1, "#ff7675" } }
      or  {
        { 0, { 241/255, 196/255, 15/255, 0.3 } },
        { 0.5, { 230/255, 126/255, 34/255, 0.6 } },
        { 1, { 231/255, 76/255, 60/255, 0.85 } }
      }
    vg.setStrokeGradient(vg.linearGradient(startX, startY, curX, curY, tetherStops))
    vg.setLineWidth(tetherWidth)
    vg.polyline({ { startX, startY }, { curX, curY } })

    for n = 1, 3 do
      local t = n / 4
      local px = startX + (curX - startX) * t
      local py = startY + (curY - startY) * t
      if isSat then vg.setFillColor("#ffeaa7") else vg.setFillColor("#f39c12") end
      vg.fillCircle(px, py, 1.5, 10)
    end
  end

  -- 6. Ruby Knob
  local baseKnobR = isSat and 22 or 19
  local haloR = baseKnobR + 11 + (isSat and 4 or 0)
  local haloStops = isSat
    and {
      { 0, { 231/255, 76/255, 60/255, 0.52 } },
      { 0.6, { 241/255, 196/255, 15/255, 0.22 } },
      { 1, { 231/255, 76/255, 60/255, 0 } }
    }
    or {
      { 0, { 230/255, 126/255, 34/255, 0.38 } },
      { 1, { 230/255, 126/255, 34/255, 0 } }
    }
  vg.setFillGradient(vg.radialGradient(curX, curY, baseKnobR - 3, curX, curY, haloR, haloStops))
  vg.fillCircle(curX, curY, haloR, 28)

  local rubyStops = isSat
    and { { 0, "#ffffff" }, { 0.25, "#ff7675" }, { 0.65, "#d63031" }, { 1, "#2d0a0b" } }
    or  { { 0, "#ffeaa7" }, { 0.3, "#e67e22" }, { 0.7, "#c0392b" }, { 1, "#240a0c" } }
  vg.setFillGradient(vg.radialGradient(curX - 3, curY - 3, 2, curX, curY, baseKnobR, rubyStops))
  vg.fillCircle(curX, curY, baseKnobR, 28)

  vg.setStrokeColor(isSat and "#ff7675" or "#f1c40f")
  vg.setLineWidth(1.9)
  vg.strokeCircle(curX, curY, baseKnobR, 28)

  if mag > 0.12 then
    vg.push()
    vg.translate(curX, curY)
    vg.rotate(angle)
    vg.setFillColor(isSat and "#ffffff" or "#f1c40f")
    vg.fillPolygon({
      { baseKnobR + 5, 0 },
      { baseKnobR - 3, -5 },
      { baseKnobR - 1, 0 },
      { baseKnobR - 3, 5 }
    })
    vg.pop()
  end
end

function joystickRenderer.update(stick, dt60)
  local isDynamic = stick.mode == "dynamic"
  if stick.active then
    local aFac = 1 - (1 - 0.28) ^ dt60
    local sFac = 1 - (1 - 0.22) ^ dt60
    local cFac = 1 - (1 - 0.75) ^ dt60
    vis.alpha = vis.alpha + (1.0 - vis.alpha) * aFac
    vis.scale = vis.scale + (1.0 - vis.scale) * sFac
    if vis.curX == 0 and vis.curY == 0 then
      vis.curX, vis.curY = stick.curX, stick.curY
      vis.lastStartX, vis.lastStartY = stick.startX, stick.startY
    else
      vis.curX = vis.curX + (stick.curX - vis.curX) * cFac
      vis.curY = vis.curY + (stick.curY - vis.curY) * cFac
    end

    if not isDynamic then
      local mdx = stick.startX - vis.lastStartX
      local mdy = stick.startY - vis.lastStartY
      if (mdx * mdx + mdy * mdy) > 16 then
        table.insert(vis.ghostTrails, 1, { x = vis.lastStartX, y = vis.lastStartY, alpha = 0.4 })
        if #vis.ghostTrails > MAX_TRAIL then
          table.remove(vis.ghostTrails)
        end
      end
    end
    vis.lastStartX = stick.startX
    vis.lastStartY = stick.startY

    if not vis.wasSaturated and stick.isSaturated then
      spawnSaturationBurst(stick.curX, stick.curY, isDynamic)
    end
    vis.wasSaturated = stick.isSaturated
  else
    local aFac = 1 - (1 - 0.16) ^ dt60
    local sFac = 1 - (1 - 0.18) ^ dt60
    local cFac = 1 - (1 - 0.25) ^ dt60
    vis.alpha = vis.alpha + (0.0 - vis.alpha) * aFac
    vis.scale = vis.scale + (0.88 - vis.scale) * sFac
    vis.curX = vis.curX + (stick.startX - vis.curX) * cFac
    vis.curY = vis.curY + (stick.startY - vis.curY) * cFac
    vis.wasSaturated = false

    if #vis.ghostTrails > 0 then
      local decay = 0.85 ^ dt60
      for i = 1, #vis.ghostTrails do
        vis.ghostTrails[i].alpha = vis.ghostTrails[i].alpha * decay
      end
      if vis.ghostTrails[1].alpha < 0.02 then
        vis.ghostTrails = {}
      end
    end
  end

  updateParticles(dt60)
end

function joystickRenderer.draw(stick, tFrame)
  if vis.alpha < 0.008 and #vis.particles == 0 then return end

  local isDynamic = stick.mode == "dynamic"
  local startX, startY = stick.startX, stick.startY
  local curX, curY = vis.curX, vis.curY
  local radius = stick.radius or 48
  local isSat = stick.isSaturated
  local mag = stick.normMag or 0
  local dx = curX - startX
  local dy = curY - startY
  local dist = math_sqrt(dx * dx + dy * dy)
  local angle = dist > 0.001 and math_atan2(dy, dx) or vis.angle
  vis.angle = angle

  local idlePulse = math_sin((tFrame or 0) * 0.06)

  vg.reset()
  vg.push()
  vg.setAlpha(math_max(0, math_min(1, vis.alpha)))

  if math_abs(vis.scale - 1.0) > 0.005 then
    vg.translate(startX, startY)
    vg.scale(vis.scale, vis.scale)
    vg.translate(-startX, -startY)
  end

  if isDynamic then
    drawDynamicMode(startX, startY, curX, curY, radius, dist, angle, mag, isSat)
  else
    drawFloatingMode(startX, startY, curX, curY, radius, dist, angle, mag, isSat, idlePulse, tFrame or 0)
  end

  for i = 1, #vis.particles do
    local p = vis.particles[i]
    vg.setFillColor(p.color[1], p.color[2], p.color[3], math_max(0, math_min(1, p.life * vis.alpha)))
    vg.fillCircle(p.x, p.y, p.size * p.life, 10)
  end

  vg.pop()
end

return joystickRenderer
