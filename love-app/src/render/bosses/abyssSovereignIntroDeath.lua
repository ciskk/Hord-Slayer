-- love-app/src/render/bosses/abyssSovereignIntroDeath.lua
-- 1:1 GPU vector port of Abyss Sovereign's 4-Act SPAWN_INTRO (introEffects.js 409L)
-- and 4-Act DEATH_COLLAPSE (render.js:77-299).

local vg = require("src.render.vg")

local M = {}

local math_sin = math.sin
local math_cos = math.cos
local math_min = math.min
local math_max = math.max
local math_floor = math.floor
local math_sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

M.INTRO_DURATION = 560
M.INTRO_TIMING = {
  emerge = 0.18,
  limbs = 0.40,
  gaze = 0.56,
  title = 0.58,
  charge = 0.73,
  release = 0.84,
  settle = 0.93,
  titleEnd = 0.97,
}

local function clamp01(v)
  if v < 0 then return 0 elseif v > 1 then return 1 end
  return v
end

local function introEase(v)
  local t = clamp01(v)
  return t * t * (3 - 2 * t)
end
M.introEase = introEase

local function envelope(p, start, attack, release, finish)
  return introEase((p - start) / attack) * (1 - introEase((p - release) / (finish - release)))
end

function M.getIntroFraming(width, height, radius, baseZoom, progress)
  local scale = (radius or 40) / 52
  local approach = 1.04 + introEase((progress - 0.24) / 0.38) * 0.12
  local isPortrait = (height or 720) > (width or 1280)
  local fY = isPortrait and 0.54 or 0.56
  local fit = math_min(
    (width - 40) / (480 * scale),
    (height * (fY - 0.24) - 12) / (200 * scale),
    (height * (0.89 - fY) - 12) / (155 * scale)
  )
  return math_max(0.4, math_min(baseZoom * approach, fit)), fY
end

-- Reusable dynamic gradient descriptors (zero GC per frame)
local G_SOFT = vg.radialGradient(0, 0, 0, 0, 0, 1, {
  { 0.00, { 1, 1, 1, 1 } },
  { 0.24, { 1, 1, 1, 0.72 } },
  { 0.60, { 1, 1, 1, 0.23 } },
  { 0.88, { 1, 1, 1, 0.025 } },
  { 1.00, { 1, 1, 1, 0 } },
})
G_SOFT.stopsId = nil

local G_RIFT_RIM = vg.linearGradientCompiled(0, -1, 0, 1, vg.compileStops({
  { 0.00, { 146/255, 232/255, 235/255, 0 } },
  { 0.22, { 103/255, 199/255, 210/255, 1 } },
  { 0.50, { 228/255, 1.00, 1.00, 1 } },
  { 0.78, { 173/255, 131/255, 207/255, 1 } },
  { 1.00, { 146/255, 232/255, 235/255, 0 } },
}))

local G_FILAMENT = vg.linearGradientCompiled(0, 12, 0, -100, vg.compileStops({
  { 0.00, { 186/255, 251/255, 244/255, 0 } },
  { 0.16, { 221/255, 1.00, 250/255, 0.9 } },
  { 0.50, { 111/255, 225/255, 229/255, 0.65 } },
  { 1.00, { 130/255, 142/255, 213/255, 0 } },
}))

local G_BLAST = vg.radialGradient(0, 0, 10, 0, 0, 100, {
  { 0.00, { 1, 1, 1, 0.98 } },
  { 0.25, { 241/255, 196/255, 15/255, 0.92 } },
  { 0.65, { 0, 206/255, 201/255, 0.50 } },
  { 1.00, { 0, 0, 0, 0 } },
})
G_BLAST.stopsId = nil

local function softGlow(x, y, rx, ry, r, g, b, opacity)
  if opacity <= 0 or rx <= 0 or ry <= 0 then return end
  vg.push()
  vg.translate(x, y)
  vg.scale(rx, ry)
  local c = G_SOFT.colors
  c[1][1], c[1][2], c[1][3], c[1][4] = r, g, b, opacity
  c[2][1], c[2][2], c[2][3], c[2][4] = r, g, b, opacity * 0.72
  c[3][1], c[3][2], c[3][3], c[3][4] = r, g, b, opacity * 0.23
  c[4][1], c[4][2], c[4][3], c[4][4] = r, g, b, opacity * 0.025
  c[5][1], c[5][2], c[5][3], c[5][4] = r, g, b, 0
  vg.setFillGradient(G_SOFT)
  vg.fillRect(-1, -1, 2, 2)
  vg.setFillGradient(nil)
  vg.pop()
end

local function drawCrossStar(x, y, size)
  vg.beginPath()
  vg.moveTo(x - size, y); vg.lineTo(x + size, y)
  vg.moveTo(x, y - size); vg.lineTo(x, y + size)
  vg.stroke()
end

local function drawDiamond(x, y, size)
  vg.beginPath()
  vg.moveTo(x, y - size)
  vg.lineTo(x + size * 0.55, y)
  vg.lineTo(x, y + size)
  vg.lineTo(x - size * 0.55, y)
  vg.closePath()
  vg.fill()
  vg.stroke()
end

local function drawRift(p, time)
  local visible = envelope(p, 0.015, 0.10, 0.22, 0.44)
  if visible <= 0 then return end
  local open = introEase(p / 0.22)
  local h = 25 + open * 128
  local w = 2 + open * 22
  local prevA = vg.getAlpha()
  vg.push()
  vg.setAlpha(prevA * visible)

  softGlow(0, 0, w * 4.5, h * 1.35, 103/255, 63/255, 182/255, 0.42)
  softGlow(0, 0, w * 2.5, h * 1.1, 52/255, 205/255, 207/255, 0.60)
  softGlow(0, 0, w, h, 2/255, 3/255, 12/255, 1)

  G_RIFT_RIM.x0, G_RIFT_RIM.y0 = 0, -h
  G_RIFT_RIM.x1, G_RIFT_RIM.y1 = 0, h
  vg.setStrokeGradient(G_RIFT_RIM)
  local baseA = vg.getAlpha()
  for _, side in ipairs({ -1, 1 }) do
    vg.beginPath()
    for i = 0, 28 do
      local t = i / 28
      local edge = math_sin(t * PI)
      local x = side * (w * edge + math_sin(t * 29 + time * 0.035) * 2.5 * edge)
      local y = (t * 2 - 1) * h
      if i == 0 then vg.moveTo(x, y) else vg.lineTo(x, y) end
    end
    vg.setAlpha(baseA * 0.45)
    vg.setLineWidth(4)
    vg.stroke()
    vg.setAlpha(baseA)
    vg.setLineWidth(1)
    vg.stroke()
  end
  vg.setStrokeGradient(nil)
  vg.pop()
end

local function drawPrimordialPillar(p, time)
  local T = M.INTRO_TIMING
  local visible = envelope(p, T.charge, 0.08, 0.87, 0.975)
  if visible <= 0 then return end
  local erupt = introEase((p - T.release) / 0.035)
  local height = 125 + erupt * 105
  local width = 10 + erupt * 16

  vg.push()
  vg.setAlpha(vg.getAlpha() * visible)

  softGlow(0, -height * 0.44, width * 3, height * 0.58, 90/255, 63/255, 161/255, 0.40)
  softGlow(0, -height * 0.44, width * 1.6, height * 0.55, 87/255, 215/255, 217/255, 0.56)
  softGlow(0, -height * 0.43, 4 + erupt * 3, height * 0.55, 221/255, 1.0, 250/255, 0.95)
  softGlow(0, 0, 95, 57, 130/255, 229/255, 225/255, 0.40 + erupt * 0.22)

  G_FILAMENT.x0, G_FILAMENT.y0 = 0, 12
  G_FILAMENT.x1, G_FILAMENT.y1 = 0, -height
  vg.setStrokeGradient(G_FILAMENT)
  vg.setLineWidth(1.1)
  for strand = 0, 3 do
    vg.beginPath()
    for step = 0, 32 do
      local t = step / 32
      local x = math_sin(t * 12 + strand * PI * 0.5 - time * 0.045) * width * math_sin(t * PI)
      local y = 12 - t * (height + 12)
      if step == 0 then vg.moveTo(x, y) else vg.lineTo(x, y) end
    end
    vg.stroke()
  end

  local baseA = vg.getAlpha()
  for i = 0, 6 do
    local t = (time * 0.007 + i / 7) % 1
    vg.setAlpha(baseA * math_sin(t * PI) * 0.55)
    vg.strokeEllipse(0, -height * t, width * (0.6 + t), 3 + t * 3, 0, 22)
  end
  vg.setStrokeGradient(nil)
  vg.pop()
end

function M.drawBackdrop(radius, progress)
  local p = clamp01(progress)
  local time = p * M.INTRO_DURATION
  local visibility = envelope(p, 0, 0.06, 0.90, 1)
  if visibility <= 0 then return end

  vg.push()
  local sc = (radius or 40) / 52
  vg.scale(sc, sc)
  local baseA = vg.getAlpha() * visibility
  vg.setAlpha(baseA)

  softGlow(0, 12, 225, 185, 4/255, 3/255, 16/255, 0.88)
  softGlow(-28, 0, 180, 124, 75/255, 39/255, 114/255, 0.28)
  softGlow(24, 12, 162, 104, 33/255, 115/255, 132/255, 0.22)
  softGlow(0, 52, 205, 68, 62/255, 197/255, 193/255, 0.24)
  drawRift(p, time)
  drawPrimordialPillar(p, time)

  -- 38 drifting dust motes
  local easeDust = introEase(p / 0.16)
  vg.setLineWidth(0.7)
  for i = 0, 37 do
    local orbit = i * 2.39996 + time * ((i % 2 == 1) and 0.0008 or -0.0012)
    local dist = 110 + ((i * 37) % 113)
    local tw = (0.5 + 0.5 * math_sin(time * 0.022 + i * 1.7)) ^ 3
    vg.setAlpha(baseA * (0.12 + tw * 0.48) * easeDust)
    if i % 4 ~= 0 then vg.setStrokeColor(144/255, 198/255, 210/255, 1)
    else vg.setStrokeColor(221/255, 197/255, 163/255, 1) end
    drawCrossStar(math_cos(orbit) * dist, math_sin(orbit) * dist * 0.64 - 10, (i % 7 == 0) and 2.5 or 1.1)
  end
  vg.setAlpha(baseA)

  -- 3 inscribed ground astrolabe rings with glyphs
  vg.push()
  vg.translate(0, 52)
  vg.scale(1, 0.36)
  for ring = 0, 2 do
    local inscribe = introEase((p - ring * 0.035) / 0.20)
    local r = 110 + ring * 24
    vg.push()
    vg.rotate(time * (ring == 1 and -0.0025 or 0.002))
    if ring == 1 then
      vg.setStrokeColor(169/255, 154/255, 204/255, 1)
      vg.setLineWidth(1)
    else
      vg.setStrokeColor(76/255, 170/255, 169/255, 1)
      vg.setLineWidth(1.6)
    end
    if inscribe > 0.005 then
      vg.beginPath()
      vg.arc(0, 0, r, -PI * 0.5, -PI * 0.5 + TAU * inscribe, false, 44)
      vg.stroke()
    end
    for i = 0, 23 do
      local glyph = introEase((inscribe - i / 24) * 24)
      if glyph > 0 then
        vg.push()
        vg.rotate(i * TAU / 24)
        vg.translate(r, 0)
        vg.setAlpha(baseA * glyph)
        vg.beginPath()
        vg.moveTo(-4, -5); vg.lineTo(3, 0); vg.lineTo(-4, 5)
        vg.moveTo(0, -6); vg.lineTo(0, 6)
        if i % 3 == 0 then vg.moveTo(4, -4); vg.lineTo(4, 4) end
        vg.stroke()
        vg.pop()
      end
    end
    vg.pop()
  end
  vg.pop()

  -- Act I radial fractures
  local fracture = envelope(p, 0.06, 0.15, 0.29, 0.48)
  if fracture > 0 then
    vg.setAlpha(baseA * fracture)
    for i = 0, 9 do
      local ang = i * TAU / 10 + 0.15
      local len = (95 + (i % 3) * 24) * introEase((p - 0.06 - (i % 3) * 0.02) / 0.15)
      vg.push()
      vg.rotate(ang)
      vg.beginPath()
      vg.moveTo(10, 0); vg.lineTo(len * 0.38, -6); vg.lineTo(len * 0.62, 5); vg.lineTo(len, -3)
      vg.moveTo(len * 0.62, 5); vg.lineTo(len * 0.76, 19)
      vg.setStrokeColor(82/255, 39/255, 103/255, 1); vg.setLineWidth(5); vg.stroke()
      if i % 2 == 1 then vg.setStrokeColor(189/255, 129/255, 179/255, 1)
      else vg.setStrokeColor(140/255, 216/255, 210/255, 1) end
      vg.setLineWidth(0.85); vg.stroke()
      vg.pop()
    end
  end

  -- Act I inward suction streaks
  local suction = envelope(p, 0.015, 0.10, 0.38, 0.56)
  if suction > 0 then
    local sBase = baseA * suction
    vg.setLineWidth(0.9)
    for i = 0, 31 do
      local life = (p * 2.8 + i / 32) % 1
      local ang = i * 2.39996 + life * 1.8
      local r = 205 * (1 - life) + 13
      local x, y = math_cos(ang) * r, math_sin(ang) * r * 0.67
      vg.setAlpha(sBase * math_sin(life * PI) * 0.7)
      if i % 3 ~= 0 then vg.setStrokeColor(136/255, 196/255, 208/255, 1)
      else vg.setStrokeColor(181/255, 136/255, 191/255, 1) end
      vg.beginPath()
      vg.moveTo(x, y)
      vg.quadraticCurveTo(x * 0.94 - y * 0.12, y * 0.94 + x * 0.08, x * 0.82, y * 0.82)
      vg.stroke()
      drawCrossStar(x, y, (i % 5 == 0) and 3 or 1.4)
    end
  end

  -- Act II celestial cage & mineral fragments
  local assembly = envelope(p, 0.18, 0.12, 0.45, 0.62)
  if assembly > 0 then
    vg.setAlpha(baseA * assembly)
    local build = introEase((p - 0.18) / 0.27)
    vg.push()
    vg.translate(0, (1 - build) * 32)
    vg.setStrokeColor(134/255, 201/255, 208/255, 1)
    vg.setLineWidth(0.8)
    for i = 0, 6 do
      local ang = i * PI / 7 + time * 0.003
      vg.beginPath()
      vg.ellipse(0, 0, 62 + (i % 2) * 5, 14 + i * 3, ang, 0, TAU * build, false, 28)
      vg.stroke()
    end
    vg.pop()

    for i = 0, 11 do
      local ang = i * TAU / 12 + time * 0.002
      local r = 132 - build * 43
      local x = math_cos(ang) * r
      local y = 50 + math_sin(ang) * r * 0.35 - build * (42 + (i % 3) * 15)
      vg.setStrokeColor(106/255, 197/255, 197/255, 0.3)
      vg.beginPath(); vg.moveTo(x, y + 22); vg.lineTo(x, y + 5); vg.stroke()
      vg.push()
      vg.translate(x, y); vg.rotate(ang + build)
      vg.setFillColor(20/255, 17/255, 36/255, 1)
      if i % 2 == 1 then vg.setStrokeColor(170/255, 140/255, 187/255, 1)
      else vg.setStrokeColor(134/255, 201/255, 208/255, 1) end
      drawDiamond(0, 0, 5 + (i % 3) * 2)
      vg.beginPath(); vg.moveTo(0, -4); vg.lineTo(0, 4); vg.stroke()
      vg.pop()
    end
  end

  -- Act III 9 constellations & counter-rotating segmented crown
  local coronation = envelope(p, 0.40, 0.14, 0.83, 0.98)
  if coronation > 0 then
    local cBase = baseA * coronation
    for i = 0, 8 do
      local bloom = introEase((p - 0.40 - i * 0.015) / 0.16)
      if bloom > 0 then
        vg.push()
        vg.rotate(i * TAU / 9 - PI * 0.5 + math_sin(time * 0.009) * 0.025)
        vg.setAlpha(cBase * bloom * 0.65)
        local reach = 76 + bloom * 54
        if i % 3 ~= 0 then vg.setStrokeColor(120/255, 185/255, 195/255, 1)
        else vg.setStrokeColor(188/255, 140/255, 191/255, 1) end
        vg.setLineWidth(0.8)
        vg.beginPath()
        vg.moveTo(62, 0); vg.lineTo(reach - 23, -12); vg.lineTo(reach, 0); vg.lineTo(reach - 13, 16)
        vg.stroke()
        drawCrossStar(reach, 0, 4)
        vg.setFillColor(201/255, 233/255, 232/255, 1)
        vg.fillCircle(reach - 23, -12, 1.7, 8)
        vg.pop()
      end
    end
    vg.push()
    vg.setAlpha(cBase)
    vg.rotate(-time * 0.002)
    vg.setStrokeColor(182/255, 167/255, 207/255, 1)
    vg.setLineWidth(1.1)
    for i = 0, 15 do
      local ang = i * TAU / 16
      vg.beginPath()
      vg.arc(0, 0, 91, ang + 0.04, ang + 0.26, false, 8)
      vg.stroke()
      drawCrossStar(math_cos(ang) * 99, math_sin(ang) * 99, (i % 4 == 0) and 3.8 or 1.8)
    end
    vg.pop()
  end

  vg.pop()
end

function M.drawForeground(radius, progress)
  local p = clamp01(progress)
  if p <= 0 or p >= 1 then return end
  local T = M.INTRO_TIMING
  local baseA = vg.getAlpha()

  vg.push()
  local sc = (radius or 40) / 52
  vg.scale(sc, sc)

  -- Dome assembly scan glint
  local scan = envelope(p, 0.29, 0.08, 0.47, 0.55)
  if scan > 0 then
    vg.setAlpha(baseA * scan * 0.65)
    local y = 45 - introEase((p - 0.29) / 0.23) * 100
    local w = math_sqrt(math_max(0, 1 - (y / 58) ^ 2)) * 57
    vg.setStrokeColor(183/255, 238/255, 231/255, 1)
    vg.setLineWidth(1)
    if w > 1 then
      vg.beginPath()
      vg.ellipse(0, y, w, 5, 0, 0, PI, false, 20)
      vg.stroke()
    end
    drawCrossStar(w, y, 4); drawCrossStar(-w, y, 4)
  end

  -- First open gaze horizontal glint
  local gaze = envelope(p, T.gaze, 0.07, 0.68, 0.77)
  if gaze > 0 then
    vg.setAlpha(baseA * gaze * 0.65)
    softGlow(0, 0, 118, 13, 115/255, 218/255, 220/255, 0.45)
    softGlow(0, 0, 100, 2.5, 225/255, 1.0, 247/255, 0.95)
  end

  -- Act IV charge rings
  local charge = envelope(p, T.charge, 0.03, T.release - 0.025, T.release)
  if charge > 0 then
    vg.setAlpha(baseA * charge * 0.6)
    vg.setLineWidth(1.2)
    for i = 0, 2 do
      local r = 24 + (1 - introEase((p - T.charge) / 0.11)) * (80 + i * 20)
      if i == 1 then vg.setStrokeColor(208/255, 157/255, 200/255, 1)
      else vg.setStrokeColor(152/255, 223/255, 223/255, 1) end
      vg.strokeEllipse(0, 0, r, r * (0.48 + i * 0.16), i * 0.7, 32)
    end
  end

  -- Act IV release shockwaves & dispersing crown diamonds
  local release = (p - T.release) / (1 - T.release)
  if release >= 0 then
    vg.setAlpha(baseA)
    softGlow(0, 0, 135, 105, 191/255, 247/255, 237/255, math_sin(clamp01(release * 3) * PI) * 0.32)
    for ring = 0, 2 do
      local age = clamp01((release - ring * 0.13) / (1 - ring * 0.13))
      if age > 0 and age < 1 then
        vg.setAlpha(baseA * math_sin(age * PI) * (1 - age) * 0.85)
        local r = 35 + math_sqrt(age) * (210 - ring * 25)
        if ring == 1 then vg.setStrokeColor(207/255, 157/255, 200/255, 1)
        else vg.setStrokeColor(164/255, 238/255, 235/255, 1) end
        vg.setLineWidth(math_max(0.5, 2 - age))
        vg.strokeEllipse(0, 12, r, r * 0.53, 0, 36)
        local tickH = math_sin(age * PI) * 12
        for i = 0, 17 do
          local ang = i * TAU / 18 + ring * 0.12
          local x, y = math_cos(ang) * r, 12 + math_sin(ang) * r * 0.53
          vg.beginPath(); vg.moveTo(x * 0.94, y); vg.lineTo(x, y - tickH); vg.stroke()
        end
      end
    end
    for i = 0, 23 do
      local age = clamp01((release - (i % 4) * 0.035) / 0.86)
      if age > 0 and age < 1 then
        local ang = i * 2.39996
        local r = 65 + introEase(age) * (110 + (i % 3) * 18)
        vg.push()
        vg.setAlpha(baseA * math_sin(age * PI) * (1 - age) * 0.8)
        vg.translate(math_cos(ang) * r, math_sin(ang) * r * 0.65)
        vg.rotate(ang + age)
        vg.setFillColor(21/255, 44/255, 55/255, 1)
        if i % 3 ~= 0 then vg.setStrokeColor(164/255, 226/255, 228/255, 1)
        else vg.setStrokeColor(212/255, 187/255, 161/255, 1) end
        vg.setLineWidth(0.8)
        drawDiamond(0, 0, (3 + (i % 3)) * (1 - age * 0.75))
        vg.pop()
      end
    end
  end
  vg.pop()
end

-- =========================================================================
-- SPAWN_INTRO MASTER (render.js:24-65)
-- =========================================================================
function M.drawMajesticSpawnIntro(e, _frameCount, drawParts)
  local R = e.radius or 40
  local introMax = math_max(1, e.introDuration or M.INTRO_DURATION)
  local progress = clamp01(1 - (e.introTimer or 0) / introMax)
  local time = progress * introMax
  local T = M.INTRO_TIMING

  vg.push()
  vg.translate(e.x or 0, e.y or 0)

  M.drawBackdrop(R, progress)

  local emerge = introEase((progress - T.emerge) / 0.26)
  if emerge > 0 then
    local bloom = introEase((progress - T.limbs) / 0.29)
    local gaze = introEase((progress - T.gaze) / 0.14)
    local settle = introEase((progress - T.settle) / (1 - T.settle))
    local charge = introEase((progress - T.charge) / 0.08) * (1 - introEase((progress - T.release) / 0.07))
    local scale = (0.58 + emerge * 0.42) * (1 - charge * 0.035)
    local floatY = math_sin(time * 0.032) * 2 * emerge * (1 - settle)
    local dormant = (1 - gaze) * 0.85
    local prevAperture = e.eyeAperture
    local prevPulse = e.corePulse
    e.eyeAperture = gaze
    e.corePulse = math_sin(time * 0.12)

    local baseA = vg.getAlpha() * introEase((progress - T.emerge) / 0.09)
    vg.push()
    vg.translate(0, (1 - emerge) * R * 0.65 + floatY)
    vg.scale(scale, scale)
    vg.setAlpha(baseA)

    drawParts.limbs(e, R, time, false, false, false, bloom, "DORSAL")

    local cg = introEase((progress - 0.27) / 0.18)
    vg.push()
    vg.scale(1, math_max(0.001, cg))
    vg.setAlpha(baseA * cg)
    drawParts.spikes(e, R, time)
    vg.pop()

    drawParts.dome(e, R, time, false, false, e.phase or 1, dormant)
    drawParts.limbs(e, R, time, false, false, false, bloom, "VENTRAL")
    drawParts.eye(e, R, time, false, false, false, e.phase or 1, dormant)

    vg.pop()
    e.eyeAperture = prevAperture
    e.corePulse = prevPulse
  end

  M.drawForeground(R, progress)
  vg.pop()
end

-- =========================================================================
-- DEATH_COLLAPSE 4 ACTS (render.js:77-299)
-- =========================================================================
local FALL_SPIKES = {
  { x = -0.40, y = 0.70, len = 32, ang = 0.02,  w = 6.5, vx = -32, rot = -0.8 },
  { x = -0.16, y = 0.80, len = 48, ang = 0.00,  w = 8.5, vx = -14, rot = -0.4 },
  { x =  0.16, y = 0.80, len = 48, ang = 0.00,  w = 8.5, vx =  14, rot =  0.4 },
  { x =  0.40, y = 0.70, len = 32, ang = -0.02, w = 6.5, vx =  32, rot =  0.8 },
}

function M.drawMajesticDeathCollapse(e, frameCount, drawParts)
  local R = e.radius or 40
  local maxT = math_max(1, e.defeatMaxTimer or 540)
  local progress = clamp01(1 - (e.defeatTimer or 0) / maxT)

  vg.push()
  vg.translate(e.x or 0, e.y or 0)

  -- ACT 1: Fatal fracture & destabilization (0.00 .. 0.25)
  if progress < 0.25 then
    local act1 = progress / 0.25
    local sx = (math_sin(frameCount * 0.9) * 2.5 + math_cos(frameCount * 1.3) * 1.5) * (1 + act1 * 2)
    local sy = math_cos(frameCount * 0.8) * 2.0 * (1 + act1 * 2)
    vg.translate(sx, sy)

    local fallDist = (act1 * act1) * 110
    for i = 1, 4 do
      local sp = FALL_SPIKES[i]
      vg.push()
      vg.translate(sp.x * R + sp.vx * act1, sp.y * R + fallDist)
      vg.rotate(sp.ang + sp.rot * act1)
      local hw = sp.w * 0.5
      vg.setFillColor(10/255, 6/255, 20/255, 1)
      vg.beginPath()
      vg.moveTo(-hw, 0); vg.lineTo(0, sp.len); vg.lineTo(hw, 0); vg.closePath()
      vg.fill()
      vg.setStrokeColor(1, 1, 1, 1); vg.setLineWidth(1.6); vg.stroke()
      vg.setStrokeColor(0, 206/255, 201/255, 1); vg.setLineWidth(1.0)
      vg.beginPath(); vg.moveTo(0, 0); vg.lineTo(0, sp.len); vg.stroke()
      vg.pop()
    end

    drawParts.limbs(e, R, frameCount, true, false, false, 1, "ALL")

    local glitch = (act1 > 0.10) and (math_floor(frameCount) % 4 == 0)
    drawParts.dome(e, R, frameCount, glitch, true, 3, 0)

    local prevA = e.eyeAperture
    e.eyeAperture = 1.0
    drawParts.eye(e, R, frameCount, true, false, false, 3, 0)
    e.eyeAperture = prevA

    vg.setStrokeColor(1, 1, 1, 1)
    vg.setLineWidth(1.8)
    for l = 0, 2 do
      local lY = math_sin(frameCount * 0.5 + l * 2) * R * 0.7
      local lW = math_sin(frameCount * 0.6 + l) * (R * 1.1)
      vg.beginPath()
      vg.moveTo(0, lY); vg.lineTo(lW * 0.5, lY + 6); vg.lineTo(lW, lY - 4)
      vg.stroke()
    end

  -- ACT 2: Gravitational vacuum implosion (0.25 .. 0.55)
  elseif progress < 0.55 then
    local act2 = (progress - 0.25) / 0.30
    local implodeScale = math_max(0.04, 1.0 - (act2 ^ 1.6) * 0.96)
    local spinAng = act2 * PI * 4

    vg.setLineWidth(2.5)
    for r = 0, 3 do
      local rP = (act2 * 3 + r * 0.25) % 1
      local rR = math_max(2, (1 - rP) * R * 3.4)
      if r % 2 == 0 then vg.setStrokeColor(0, 206/255, 201/255, rP * 0.9)
      else vg.setStrokeColor(241/255, 196/255, 15/255, rP * 0.85) end
      vg.strokeCircle(0, 0, rR, 36)
    end

    vg.setLineWidth(2.0)
    for s = 0, 7 do
      local sA = s * TAU / 8 + act2 * 8
      local rL = (1 - act2) * 170
      if s % 2 == 0 then vg.setStrokeColor(1, 1, 1, 0.85)
      else vg.setStrokeColor(232/255, 67/255, 147/255, 0.75) end
      vg.beginPath()
      vg.moveTo(math_cos(sA) * rL, math_sin(sA) * rL)
      vg.lineTo(math_cos(sA + 0.35) * rL * 0.25, math_sin(sA + 0.35) * rL * 0.25)
      vg.stroke()
    end

    vg.push()
    vg.scale(implodeScale, implodeScale)
    vg.rotate(spinAng)
    drawParts.dome(e, R, frameCount, true, true, 3, 0)
    drawParts.eye(e, R, frameCount, true, false, false, 3, 0)
    drawParts.limbs(e, R, frameCount, true, false, false, 1, "ALL")
    vg.pop()

    local coreR = 10 + math_sin(frameCount * 0.5) * 4 + act2 * 14
    vg.setFillColor(1, 1, 1, 1)
    vg.fillCircle(0, 0, coreR, 24)
    vg.setStrokeColor(241/255, 196/255, 15/255, 1)
    vg.setLineWidth(3.5)
    vg.strokeCircle(0, 0, coreR, 24)

  -- ACT 3: Divine Supernova & rising stardust (0.55 .. 0.85) — NO BOSS BODY!
  elseif progress < 0.85 then
    local act3 = (progress - 0.55) / 0.30
    if act3 < 0.28 then
      local flashA = 1 - (act3 / 0.28)
      local coronaR = (act3 / 0.28) * (R * 7.5)
      G_BLAST.r0 = 10
      G_BLAST.r1 = math_max(12, coronaR)
      local c = G_BLAST.colors
      c[1][4] = flashA * 0.98
      c[2][4] = flashA * 0.92
      c[3][4] = flashA * 0.50
      c[4][4] = 0
      vg.setFillGradient(G_BLAST)
      vg.fillCircle(0, 0, math_max(1, coronaR), 44)
      vg.setFillGradient(nil)

      vg.setStrokeColor(1, 246/255, 169/255, flashA * 0.75)
      vg.setLineWidth(2.5)
      for sr = 0, 11 do
        local sA = sr * TAU / 12 + frameCount * 0.02
        vg.beginPath()
        vg.moveTo(0, 0)
        vg.lineTo(math_cos(sA) * coronaR * 1.25, math_sin(sA) * coronaR * 1.25)
        vg.stroke()
      end
    end

    for p = 0, 31 do
      local pSeed = p * 137.5
      local pT = (frameCount * 0.015 + p * 0.035) % 1
      local px = math_sin(pSeed) * (R * 2.8)
      local py = math_cos(pSeed) * (R * 1.4) - pT * 240
      local pA = math_sin(pT * PI) * (1 - act3 * 0.25)
      local mod = p % 3
      if mod == 0 then vg.setFillColor(241/255, 196/255, 15/255, pA)
      elseif mod == 1 then vg.setFillColor(1, 1, 1, pA)
      else vg.setFillColor(0, 206/255, 201/255, pA) end
      local pR = math_max(0.6, 2.2 + math_sin(frameCount * 0.2 + p) * 1.4)
      vg.fillCircle(px, py, pR, 8)
    end

  -- ACT 4: Farewell stardust fade-out (0.85 .. 1.00)
  else
    local act4 = (progress - 0.85) / 0.15
    for p = 0, 17 do
      local pSeed = p * 137.5
      local pT = (frameCount * 0.01 + p * 0.05) % 1
      local px = math_sin(pSeed) * (R * 2.4)
      local py = math_cos(pSeed) * (R * 1.2) - pT * 220
      local pA = math_sin(pT * PI) * (1 - act4) * 0.85
      vg.setFillColor(241/255, 196/255, 15/255, pA)
      vg.fillCircle(px, py, 2.5, 8)
    end
  end

  vg.pop()
end

return M
