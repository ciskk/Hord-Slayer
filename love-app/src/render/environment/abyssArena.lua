-- Surreal Abyss Arena (Boss 4): 5 animated layers + reactive containment barrier.
local mathCore = require("src.core.math")
local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")

local math_cos = math.cos
local math_sin = math.sin
local math_sqrt = math.sqrt
local math_atan2 = math.atan2
local math_floor = math.floor
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local math_random = math.random
local TAU = math_pi * 2

local abyssArena = {}

local STARFIELD_SIZE = 1024
local starCanvas = nil
local starQuad = nil
local cascadeCanvas = nil
local accGradCache = nil
local accGradR = -1
local floorGradCache = nil
local floorGradKey = ""
local coreGradCache = nil
local coreGradKey = ""

local chainX = {}
local chainY = {}
local lastState = { x = 0, y = 0, radius = 620, phase = 1 }

local function ensureAssets()
  if not starCanvas then
    starCanvas = love.graphics.newCanvas(STARFIELD_SIZE, STARFIELD_SIZE, { msaa = 0, dpiscale = 1 })
    starCanvas:setWrap("repeat", "repeat")
    starCanvas:setFilter("linear", "linear")
    local prevCanvas = love.graphics.getCanvas()
    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setScissor()
    love.graphics.setCanvas(starCanvas)
    love.graphics.clear(4/255, 1/255, 8/255, 1)
    vg.reset()
    for i = 0, 47 do
      local h1 = mathCore.terrainHash(i * 13, i * 37, 0)
      local h2 = mathCore.terrainHash(i * 71, i * 19, 0)
      local sx = math_floor(h1 * 3200) % STARFIELD_SIZE
      local sy = math_floor(h2 * 3200) % STARFIELD_SIZE
      local isCyan = (i % 3 == 0)
      local r = (i % 5 == 0) and 2.2 or 1.2
      if isCyan then
        vg.setFillColor(0, 206/255, 201/255, 0.28)
      else
        vg.setFillColor(232/255, 67/255, 147/255, 0.22)
      end
      vg.fillCircle(sx, sy, r * 2.2, 12)
      if isCyan then
        vg.setFillColor(0, 206/255, 201/255, 0.85)
      else
        vg.setFillColor(232/255, 67/255, 147/255, 0.80)
      end
      vg.fillCircle(sx, sy, r, 10)
    end
    love.graphics.setCanvas(prevCanvas)
    love.graphics.pop()
    starQuad = love.graphics.newQuad(0, 0, 1280, 720, STARFIELD_SIZE, STARFIELD_SIZE)
  end

  if not cascadeCanvas then
    cascadeCanvas = love.graphics.newCanvas(8, 64, { msaa = 0 })
    cascadeCanvas:setFilter("linear", "linear")
    local prevCanvas = love.graphics.getCanvas()
    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setScissor()
    love.graphics.setCanvas(cascadeCanvas)
    love.graphics.clear(0, 0, 0, 0)
    vg.reset()
    vg.setFillGradient(vg.linearGradient(0, 0, 0, 64, {
      { 0.0, "rgba(0, 206, 201, 0.85)" },
      { 0.5, "rgba(232, 67, 147, 0.50)" },
      { 1.0, "rgba(10, 3, 20, 0)" }
    }))
    vg.fillRect(0, 0, 8, 64)
    love.graphics.setCanvas(prevCanvas)
    love.graphics.pop()
  end
end

local function getAccretionGrad(R)
  if accGradCache and accGradR == R then return accGradCache end
  accGradR = R
  accGradCache = vg.radialGradient(0, 0, R * 0.9, 0, 0, R * 2.3, {
    { 0.0, "rgba(108, 92, 231, 0.28)" },
    { 0.35, "rgba(232, 67, 147, 0.20)" },
    { 0.70, "rgba(0, 206, 201, 0.14)" },
    { 1.0, "rgba(4, 1, 8, 0)" }
  })
  return accGradCache
end

local function getFloorGrad(cx, cy, R)
  local key = cx .. "_" .. cy .. "_" .. R
  if floorGradCache and floorGradKey == key then return floorGradCache end
  floorGradKey = key
  floorGradCache = vg.radialGradient(cx, cy, 0, cx, cy, R, {
    { 0.0, "#1c0c2e" },
    { 0.50, "#12071f" },
    { 0.85, "#0b0313" },
    { 1.0, "#050109" }
  })
  return floorGradCache
end

local function getCoreGrad(cx, cy, r)
  local key = cx .. "_" .. cy .. "_" .. r
  if coreGradCache and coreGradKey == key then return coreGradCache end
  coreGradKey = key
  coreGradCache = vg.radialGradient(cx, cy, 0, cx, cy, r, {
    { 0.0, "#ffffff" },
    { 0.20, "#00cec9" },
    { 0.55, "#8e44ad" },
    { 0.85, "#2c0e3e" },
    { 1.0, "rgba(10, 2, 20, 0)" }
  })
  return coreGradCache
end

function abyssArena.getState(player, activeBoss)
  if activeBoss and (activeBoss.bossId == 4 or activeBoss.arenaCenterX ~= nil) then
    lastState.x = activeBoss.arenaCenterX or 0
    lastState.y = activeBoss.arenaCenterY or 0
    lastState.radius = activeBoss.arenaRadius or 620
    lastState.phase = activeBoss.phase or 1
  elseif lastState.x == 0 and lastState.y == 0 and player then
    lastState.x = player.x
    lastState.y = player.y
  end
  return lastState
end

function abyssArena.setState(x, y, radius, phase)
  lastState.x = x or 0
  lastState.y = y or 0
  lastState.radius = radius or 620
  lastState.phase = phase or 1
end

function abyssArena.reset()
  lastState.x = 0
  lastState.y = 0
  lastState.radius = 620
  lastState.phase = 1
  accGradCache, accGradR = nil, -1
  floorGradCache, floorGradKey = nil, ""
  coreGradCache, coreGradKey = nil, ""
end

function abyssArena.render(cam, tFrame, player, activeBoss)
  ensureAssets()
  local frameInt = math_floor(tFrame or 0)
  local arena = abyssArena.getState(player, activeBoss)
  local cx, cy, R, phase = arena.x, arena.y, arena.radius, arena.phase
  local px = player and player.x or cx
  local py = player and player.y or cy
  local pRad = player and (player.radius or 14) or 14
  local camX, camY = cam.x, cam.y
  local camW, camH = cam.camViewW, cam.camViewH

  -- ==========================================
  -- LAYER 1: COSMIC VOID & ACCRETION DISK
  -- ==========================================
  starQuad:setViewport(camX * 0.08, camY * 0.08, camW, camH)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(starCanvas, starQuad, camX, camY)

  vg.reset()
  for i = 0, 3 do
    local sx = camX + ((mathCore.terrainHash(i * 43, i * 79, 0) * 3200 - camX * 0.08) % camW + camW) % camW
    local sy = camY + ((mathCore.terrainHash(i * 61, i * 29, 0) * 3200 - camY * 0.08) % camH + camH) % camH
    local tw = math_sin(tFrame * 0.07 + i * 1.8) * 0.45 + 0.55
    if i % 2 == 0 then
      vg.setFillColor(0, 206/255, 201/255, 0.85 * tw)
    else
      vg.setFillColor(232/255, 67/255, 147/255, 0.80 * tw)
    end
    vg.fillCircle(sx, sy, 2.4 * tw, 12)
  end

  -- Accretion Disk
  vg.push()
  vg.translate(cx, cy)
  vg.rotate(-0.25)
  vg.setFillGradient(getAccretionGrad(R))
  vg.fillEllipse(0, 0, R * 2.3, R * 0.88, 0, 48)
  local accAngle = tFrame * 0.004
  for a = 0, 3 do
    local streamAngle = accAngle + a * math_pi * 0.5
    if a % 2 == 0 then
      vg.setStrokeColor(0, 206/255, 201/255, 0.35)
    else
      vg.setStrokeColor(232/255, 67/255, 147/255, 0.30)
    end
    vg.setLineWidth(3.5)
    vg.beginPath()
    vg.ellipse(0, 0, R * 1.55 + math_sin(tFrame * 0.02 + a) * 20, R * 1.55 * 0.38, streamAngle, 0, math_pi, false, 32)
    vg.stroke()
  end
  vg.pop()

  -- Drifting Ruin Debris
  for i = 0, 9 do
    local baseAngle = (i * TAU) / 10 + 0.3
    local driftDist = R + 220 + (i * 45) % 320
    local floatX = cx + math_cos(baseAngle) * driftDist + math_sin(tFrame * 0.01 + i) * 15
    local floatY = cy + math_sin(baseAngle) * driftDist + math_cos(tFrame * 0.012 + i) * 12
    local debSize = 22 + (i % 4) * 10
    vg.push()
    vg.translate(floatX, floatY)
    vg.rotate(tFrame * 0.003 * ((i % 2 == 0) and 1 or -1) + i)
    vg.setFillColor("#0e0618")
    vg.beginPath()
    vg.moveTo(-debSize * 0.6, -debSize * 0.4)
    vg.lineTo(debSize * 0.8, -debSize * 0.2)
    vg.lineTo(debSize * 0.5, debSize * 0.7)
    vg.lineTo(-debSize * 0.7, debSize * 0.5)
    vg.closePath()
    vg.fill()
    if i % 2 == 0 then
      vg.setStrokeColor(0, 206/255, 201/255, 0.45)
    else
      vg.setStrokeColor(224/255, 86/255, 253/255, 0.4)
    end
    vg.setLineWidth(1.2)
    vg.stroke()
    vg.pop()
  end

  -- 6 Orbital Obelisks + Connecting Plasma Lines
  for ob = 0, 5 do
    local obAngle = (ob * TAU) / 6 + tFrame * 0.0015
    local obDist = R + 480 + (ob % 3) * 60
    local obX = cx + math_cos(obAngle) * obDist
    local obY = cy + math_sin(obAngle) * obDist
    vg.push()
    vg.translate(obX, obY)
    vg.rotate(obAngle + math_pi * 0.5)
    vg.setFillColor("#06020c")
    if ob % 2 == 0 then
      vg.setStrokeColor(0, 206/255, 201/255, 0.6)
    else
      vg.setStrokeColor(232/255, 67/255, 147/255, 0.6)
    end
    vg.setLineWidth(1.4)
    vg.beginPath()
    vg.moveTo(0, -32); vg.lineTo(8, 0); vg.lineTo(5, 32); vg.lineTo(-5, 32); vg.lineTo(-8, 0)
    vg.closePath()
    vg.fill()
    vg.stroke()
    vg.setFillColor(ob % 2 == 0 and "#00cec9" or "#e84393")
    vg.fillCircle(0, 0, 2.5, 10)
    vg.pop()
  end

  if phase == 3 then
    vg.setStrokeColor(0, 206/255, 201/255, 0.18)
  else
    vg.setStrokeColor(232/255, 67/255, 147/255, 0.15)
  end
  vg.setLineWidth(1.0)
  vg.beginPath()
  for ob = 0, 5 do
    local a1 = (ob * TAU) / 6 + tFrame * 0.0015
    local d1 = R + 480 + (ob % 3) * 60
    local a2 = (((ob + 1) % 6) * TAU) / 6 + tFrame * 0.0015
    local d2 = R + 480 + ((ob + 1) % 3) * 60
    vg.moveTo(cx + math_cos(a1) * d1, cy + math_sin(a1) * d1)
    vg.lineTo(cx + math_cos(a2) * d2, cy + math_sin(a2) * d2)
  end
  vg.stroke()

  -- 3 Colossal Cosmic Eyes
  local cosmicEyes = {
    { angle = -0.85, dist = R + 340, size = 48 },
    { angle = 1.15,  dist = R + 400, size = 62 },
    { angle = 2.8,   dist = R + 360, size = 54 }
  }
  for eIdx = 1, 3 do
    local ce = cosmicEyes[eIdx]
    local ex = cx + math_cos(ce.angle) * ce.dist
    local ey = cy + math_sin(ce.angle) * ce.dist
    local openAmt = math_max(0.08, math_sin(tFrame * 0.02 + (eIdx - 1) * 4))
    if openAmt > 0.1 then
      vg.push()
      vg.translate(ex, ey)
      vg.rotate(ce.angle + math_pi * 0.5)
      vg.setFillGradient(vg.radialGradient(0, 0, 4, 0, 0, ce.size * 1.2, {
        { 0.0, "rgba(232, 67, 147, 0.35)" },
        { 0.6, "rgba(108, 92, 231, 0.15)" },
        { 1.0, "rgba(4, 1, 8, 0)" }
      }))
      vg.fillCircle(0, 0, ce.size * 1.2, 28)
      vg.setStrokeColor(0, 206/255, 201/255, 0.7)
      vg.setLineWidth(1.8)
      vg.strokeEllipse(0, 0, ce.size, ce.size * 0.45 * openAmt, 0, 28)

      local pdx, pdy = px - ex, py - ey
      local pDist = math_sqrt(pdx * pdx + pdy * pdy)
      if pDist < 1 then pDist = 1 end
      local pupOff = math_min(ce.size * 0.25, pDist * 0.04)
      local pupAng = math_atan2(pdy, pdx) - (ce.angle + math_pi * 0.5)
      local ppx = math_cos(pupAng) * pupOff
      local ppy = math_sin(pupAng) * pupOff * openAmt
      vg.setFillColor("#00cec9")
      vg.fillCircle(ppx, ppy, ce.size * 0.18, 16)
      vg.setFillColor("#05020c")
      vg.fillEllipse(ppx, ppy, ce.size * 0.07, ce.size * 0.15 * openAmt, 0, 14)
      vg.pop()
    end
  end

  -- ==========================================
  -- LAYER 2: 2.5D PRECIPICE & CASCADES
  -- ==========================================
  local cliffDepth = 28
  vg.setFillColor("#0a0314")
  vg.beginPath()
  vg.arc(cx, cy, R, 0, math_pi, false, 48)
  vg.lineTo(cx - R, cy + cliffDepth)
  vg.arc(cx, cy + cliffDepth, R, math_pi, 0, true, 48)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor(232/255, 67/255, 147/255, 0.4)
  vg.setLineWidth(1.5)
  vg.beginPath()
  vg.arc(cx, cy + cliffDepth * 0.5, R - 2, 0.15, math_pi - 0.15, false, 44)
  vg.stroke()

  vg.setStrokeColor(0, 206/255, 201/255, 0.35)
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.arc(cx, cy + cliffDepth * 0.8, R - 4, 0.3, math_pi - 0.3, false, 40)
  vg.stroke()

  -- 16 Cascades
  love.graphics.setBlendMode("alpha", "premultiplied")
  for c = 0, 15 do
    local cAngle = (c * TAU) / 16 + 0.1
    local lipX = cx + math_cos(cAngle) * R
    local lipY = cy + math_sin(cAngle) * R
    local flowLen = 42 + math_sin(tFrame * 0.1 + c * 2) * 16
    local streamAlpha = 0.35 + math_sin(tFrame * 0.08 + c) * 0.2
    love.graphics.setColor(streamAlpha, streamAlpha, streamAlpha, streamAlpha)
    love.graphics.draw(cascadeCanvas, lipX - 3, lipY, 0, 6 / 8, flowLen / 64)
  end
  love.graphics.setBlendMode("alpha", "alphamultiply")
  for c = 0, 15 do
    if (frameInt + c * 3) % 4 == 0 then
      local cAngle = (c * TAU) / 16 + 0.1
      local lipX = cx + math_cos(cAngle) * R
      local lipY = cy + math_sin(cAngle) * R
      vg.setFillColor("#81ecec")
      vg.fillCircle(lipX + (math_random() * 6 - 3), lipY + (math_random() * 4), 1.5, 8)
    end
  end

  -- 8 Abyssal Tendrils
  for t = 0, 7 do
    local tAngle = (t * TAU) / 8 + 0.2
    local baseTx = cx + math_cos(tAngle) * R
    local baseTy = cy + math_sin(tAngle) * R + cliffDepth
    local tWave = math_sin(tFrame * 0.04 + t * 1.5) * 12
    local tLen = 35 + math_cos(tFrame * 0.03 + t) * 15
    if t % 2 == 0 then
      vg.setStrokeColor(108/255, 92/255, 231/255, 0.35)
    else
      vg.setStrokeColor(232/255, 67/255, 147/255, 0.3)
    end
    vg.setLineWidth(2.2)
    vg.beginPath()
    vg.moveTo(baseTx, baseTy)
    vg.quadraticCurveTo(baseTx + tWave, baseTy + tLen * 0.5, baseTx + tWave * 1.6, baseTy + tLen, 8)
    vg.stroke()
  end

  -- ==========================================
  -- LAYER 3: OBSIDIAN MIRROR FLOOR (STENCIL CLIPPED)
  -- ==========================================
  local function clipFloor()
    vg.fillCircle(cx, cy, R, 64)
  end

  vg.clip(clipFloor, function()
    vg.setFillGradient(getFloorGrad(cx, cy, R))
    vg.fillRect(cx - R - 5, cy - R - 5, (R + 5) * 2, (R + 5) * 2)

    if graphicsQuality.config().enableAbyssExtras then
      local nebX = cx + math_sin(tFrame * 0.01) * 80
      local nebY = cy + math_cos(tFrame * 0.01) * 80
      vg.setFillGradient(vg.radialGradient(nebX, nebY, 20, cx, cy, R * 0.7, {
        { 0.0, "rgba(108, 92, 231, 0.22)" },
        { 0.5, "rgba(232, 67, 147, 0.12)" },
        { 1.0, "rgba(0, 0, 0, 0)" }
      }))
      vg.fillRect(cx - R, cy - R, R * 2, R * 2)
    end

    -- 16 Radial Plate Seams
    vg.setStrokeColor(1, 1, 1, 0.05)
    vg.setLineWidth(1.2)
    vg.beginPath()
    for s = 0, 15 do
      local sAngle = (s * TAU) / 16
      vg.moveTo(cx + math_cos(sAngle) * (R * 0.25), cy + math_sin(sAngle) * (R * 0.25))
      vg.lineTo(cx + math_cos(sAngle) * (R * 0.98), cy + math_sin(sAngle) * (R * 0.98))
    end
    vg.stroke()

    -- 12 Plasma Channels + Pulse Dots
    local pulseOff = (tFrame * 1.2) % (R * 0.72)
    local startDist = R * 0.26
    local endDist = R * 0.96
    if phase == 3 then
      vg.setStrokeColor(0, 206/255, 201/255, 0.22)
    else
      vg.setStrokeColor(232/255, 67/255, 147/255, 0.18)
    end
    vg.setLineWidth(1.6)
    vg.beginPath()
    for m = 0, 11 do
      local mAngle = (m * TAU) / 12
      vg.moveTo(cx + math_cos(mAngle) * startDist, cy + math_sin(mAngle) * startDist)
      vg.lineTo(cx + math_cos(mAngle) * endDist, cy + math_sin(mAngle) * endDist)
    end
    vg.stroke()

    local curPulseDist = startDist + pulseOff
    if curPulseDist < endDist then
      vg.setFillColor(phase == 3 and "#00cec9" or "#e84393")
      for m = 0, 11 do
        local mAngle = (m * TAU) / 12
        vg.fillCircle(cx + math_cos(mAngle) * curPulseDist, cy + math_sin(mAngle) * curPulseDist, 2.2, 8)
      end
    end

    -- 12 Constellation Nodes
    local cNodes = {}
    for cn = 0, 11 do
      local ca = (cn * TAU) / 12 + tFrame * 0.0015
      local cd = R * (0.38 + ((cn * 7) % 5) * 0.08)
      cNodes[cn + 1] = { cx + math_cos(ca) * cd, cy + math_sin(ca) * cd }
    end
    vg.setStrokeColor(162/255, 155/255, 1, 0.12)
    vg.setLineWidth(0.9)
    vg.beginPath()
    for cn = 0, 11 do
      local n1 = cNodes[cn + 1]
      local n2 = cNodes[((cn + 3) % 12) + 1]
      vg.moveTo(n1[1], n1[2])
      vg.lineTo(n2[1], n2[2])
    end
    vg.stroke()
    for cn = 0, 11 do
      local n = cNodes[cn + 1]
      local nPulse = math_sin(tFrame * 0.06 + cn) * 0.4 + 0.6
      if cn % 2 == 0 then
        vg.setFillColor(0, 206/255, 201/255, 0.6 * nPulse)
      else
        vg.setFillColor(232/255, 67/255, 147/255, 0.5 * nPulse)
      end
      vg.fillCircle(n[1], n[2], 1.8, 8)
    end

    -- Gravitational Wave Ring
    local waveR = (tFrame * 0.6) % (R * 0.85)
    local waveA = math_max(0, 0.25 * (1 - waveR / (R * 0.85)))
    if phase == 3 then
      vg.setStrokeColor(0, 206/255, 201/255, waveA)
    else
      vg.setStrokeColor(224/255, 86/255, 253/255, waveA)
    end
    vg.setLineWidth(1.4)
    vg.strokeCircle(cx, cy, waveR, 48)

    -- Astronomical Entropy Clock: Ring 1
    local ring1R = R * 0.84
    local rot1 = -tFrame * 0.003
    vg.setStrokeColor(217/255, 128/255, 250/255, 0.35)
    vg.setLineWidth(2)
    vg.strokeCircle(cx, cy, ring1R, 64)
    vg.setStrokeColor(217/255, 128/255, 250/255, 0.2)
    vg.setLineWidth(1)
    vg.strokeCircle(cx, cy, ring1R - 10, 64)

    vg.setStrokeColor(0, 206/255, 201/255, 0.6)
    vg.setLineWidth(2)
    vg.beginPath()
    for g = 0, 33, 3 do
      local ga = rot1 + (g * TAU) / 36
      vg.moveTo(cx + math_cos(ga) * (ring1R - 8), cy + math_sin(ga) * (ring1R - 8))
      vg.lineTo(cx + math_cos(ga) * ring1R, cy + math_sin(ga) * ring1R)
    end
    vg.stroke()

    vg.setStrokeColor(217/255, 128/255, 250/255, 0.35)
    vg.setLineWidth(1)
    vg.beginPath()
    for g = 0, 35 do
      if g % 3 ~= 0 then
        local ga = rot1 + (g * TAU) / 36
        vg.moveTo(cx + math_cos(ga) * (ring1R - 8), cy + math_sin(ga) * (ring1R - 8))
        vg.lineTo(cx + math_cos(ga) * ring1R, cy + math_sin(ga) * ring1R)
      end
    end
    vg.stroke()

    -- Ring 2: Octagram
    local ring2R = R * 0.56
    local rot2 = tFrame * 0.005
    vg.setStrokeColor(0, 206/255, 201/255, 0.4)
    vg.setLineWidth(1.8)
    vg.strokeCircle(cx, cy, ring2R, 56)

    for star = 0, 1 do
      local off = rot2 + star * (math_pi / 8)
      if star == 0 then
        vg.setStrokeColor(0, 206/255, 201/255, 0.45)
      else
        vg.setStrokeColor(232/255, 67/255, 147/255, 0.35)
      end
      vg.setLineWidth(1.4)
      vg.beginPath()
      for pt = 0, 8 do
        local pa = off + (pt * TAU) / 8
        local vx, vy = cx + math_cos(pa) * ring2R, cy + math_sin(pa) * ring2R
        if pt == 0 then vg.moveTo(vx, vy) else vg.lineTo(vx, vy) end
      end
      vg.stroke()
    end

    -- Ring 3: Inner Singularity Vortex
    local ring3R = R * 0.28
    local spPulse = math_sin(tFrame * 0.08) * 4
    vg.setStrokeColor(224/255, 86/255, 253/255, 0.6)
    vg.setLineWidth(2.2)
    vg.strokeCircle(cx, cy, ring3R + spPulse, 44)

    vg.setStrokeColor(0, 206/255, 201/255, 0.35)
    vg.setLineWidth(1.2)
    for spIdx = 0, 3 do
      local spBase = tFrame * 0.02 + spIdx * (math_pi * 0.5)
      vg.beginPath()
      for step = 0, 23 do
        local sr = ring3R * (1 - step / 24)
        local sa = spBase + step * 0.25
        local sx, sy = cx + math_cos(sa) * sr, cy + math_sin(sa) * sr
        if step == 0 then vg.moveTo(sx, sy) else vg.lineTo(sx, sy) end
      end
      vg.stroke()
    end

    -- Central Singularity Core
    vg.setFillGradient(getCoreGrad(cx, cy, ring3R * 0.65))
    vg.fillCircle(cx, cy, ring3R * 0.65, 36)
    vg.setFillColor("#030006")
    vg.fillCircle(cx, cy, 18, 24)
    vg.setStrokeColor("#00cec9")
    vg.setLineWidth(2)
    vg.strokeCircle(cx, cy, 18, 24)

    -- 6 Blinking Floor Eyes
    local floorEyes = {
      { angle = 0.5, distRatio = 0.44 },
      { angle = 1.6, distRatio = 0.68 },
      { angle = 2.7, distRatio = 0.48 },
      { angle = 3.8, distRatio = 0.72 },
      { angle = 4.9, distRatio = 0.42 },
      { angle = 5.7, distRatio = 0.65 }
    }
    for fe = 1, 6 do
      local eye = floorEyes[fe]
      local fx = cx + math_cos(eye.angle) * (R * eye.distRatio)
      local fy = cy + math_sin(eye.angle) * (R * eye.distRatio)
      local blinkVal = math_sin(tFrame * 0.04 + (fe - 1) * 2.2)
      if blinkVal > -0.7 then
        local openH = math_max(2, (blinkVal + 0.7) * 7)
        vg.setFillColor("#06010a")
        vg.fillEllipse(fx, fy, 16, openH, eye.angle, 18)
        vg.setStrokeColor(phase == 3 and "#00cec9" or "#e84393")
        vg.setLineWidth(1.4)
        vg.strokeEllipse(fx, fy, 16, openH, eye.angle, 18)

        local pdx, pdy = px - fx, py - fy
        local pLen = math_sqrt(pdx * pdx + pdy * pdy)
        if pLen < 1 then pLen = 1 end
        local pupShift = math_min(6, pLen * 0.03)
        local pAng = math_atan2(pdy, pdx)
        local ipx, ipy = fx + math_cos(pAng) * pupShift, fy + math_sin(pAng) * pupShift

        vg.setFillColor(phase == 3 and "#00cec9" or "#fd79a8")
        vg.fillCircle(ipx, ipy, 4, 12)
        vg.setFillColor("#000000")
        vg.fillEllipse(ipx, ipy, 1.4, openH * 0.5, 0, 10)

        if phase >= 2 then
          if phase == 3 then
            vg.setStrokeColor(0, 206/255, 201/255, 0.5)
          else
            vg.setStrokeColor(232/255, 67/255, 147/255, 0.4)
          end
          vg.setLineWidth(1.2)
          vg.polyline({ { fx, fy + openH }, { fx + math_sin(fe - 1) * 4, fy + openH + 14 } })
        end
      end
    end
  end)

  -- ==========================================
  -- LAYER 4: 12 MONOLITHS & PLASMA CHAINS
  -- ==========================================
  local monolithPos = {}
  for i = 0, 11 do
    local mAngle = (i * TAU) / 12
    monolithPos[i + 1] = {
      x = cx + math_cos(mAngle) * (R - 4),
      y = cy + math_sin(mAngle) * (R - 4)
    }
  end

  local plasmaGlow = (phase == 3) and "#00cec9" or (phase == 2 and "#e84393" or "#a29bfe")
  local throttledFrame = math_floor(tFrame * 0.5) * 2
  local arcLen = R * (TAU / 12)

  local ptIdx = 1
  for i = 1, 12 do
    local curr = monolithPos[i]
    local nxt = monolithPos[(i % 12) + 1]
    local dx, dy = nxt.x - curr.x, nxt.y - curr.y
    local normX, normY = -dy / arcLen, dx / arcLen
    chainX[ptIdx], chainY[ptIdx] = curr.x, curr.y - 18
    ptIdx = ptIdx + 1
    for s = 1, 5 do
      local frac = s / 6
      local jitter = math_sin(throttledFrame * 0.4 + (i - 1) * 5 + s * 3) * 6
      chainX[ptIdx] = curr.x + dx * frac + normX * jitter
      chainY[ptIdx] = curr.y + dy * frac - 18 + normY * jitter
      ptIdx = ptIdx + 1
    end
    chainX[ptIdx], chainY[ptIdx] = nxt.x, nxt.y - 18
    ptIdx = ptIdx + 1
  end

  vg.beginPath()
  for i = 0, 11 do
    local st = i * 7 + 1
    vg.moveTo(chainX[st], chainY[st])
    for p = 1, 6 do
      vg.lineTo(chainX[st + p], chainY[st + p])
    end
  end
  if phase == 3 then
    vg.setStrokeColor(0, 206/255, 201/255, 0.85)
  elseif phase == 2 then
    vg.setStrokeColor(232/255, 67/255, 147/255, 0.85)
  else
    vg.setStrokeColor(186/255, 120/255, 1, 0.85)
  end
  vg.setLineWidth(2.2)
  vg.stroke()

  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(0.8)
  vg.stroke()

  for i = 1, 12 do
    local m = monolithPos[i]
    local dPlayer = math_sqrt((px - m.x) * (px - m.x) + (py - m.y) * (py - m.y))
    local isWarning = dPlayer < 90
    vg.setFillColor("#0a0314")
    vg.setStrokeColor(isWarning and "#ff7675" or plasmaGlow)
    vg.setLineWidth(1.5)
    vg.beginPath()
    vg.moveTo(m.x - 7, m.y + 4)
    vg.lineTo(m.x - 4, m.y - 28)
    vg.lineTo(m.x, m.y - 36)
    vg.lineTo(m.x + 4, m.y - 28)
    vg.lineTo(m.x + 7, m.y + 4)
    vg.closePath()
    vg.fill()
    vg.stroke()

    vg.setFillColor(0, 0, 0, 0.4)
    vg.fillPolygon({
      { m.x, m.y - 36 }, { m.x + 4, m.y - 28 }, { m.x + 7, m.y + 4 }, { m.x, m.y + 2 }
    })

    local runePulse = math_sin(tFrame * 0.12 + (i - 1)) * 0.35 + 0.65
    vg.setFillColor(isWarning and "#ff7675" or (phase == 3 and "#00cec9" or "#e84393"))
    vg.fillEllipse(m.x - 1, m.y - 14, 2, 7 * runePulse, 0, 12)

    local capHover = math_sin(tFrame * 0.15 + (i - 1)) * 2.5
    vg.setFillColor(isWarning and "#ff7675" or plasmaGlow)
    vg.fillPolygon({
      { m.x, m.y - 42 + capHover },
      { m.x + 3.5, m.y - 37 + capHover },
      { m.x, m.y - 39 + capHover },
      { m.x - 3.5, m.y - 37 + capHover }
    })

    if isWarning and (frameInt + (i - 1)) % 3 == 0 then
      vg.setFillColor("#ff7675")
      vg.fillCircle(m.x + (math_random() * 16 - 8), m.y - 20 + (math_random() * 16 - 8), 1.6, 8)
    end
  end

  -- ==========================================
  -- LAYER 4.5: REACTIVE BOUNDARY BARRIER
  -- ==========================================
  local barrierR = R - pRad - 2
  local pvx, pvy = px - cx, py - cy
  local pDistC = math_sqrt(pvx * pvx + pvy * pvy)
  if pDistC < 1 then pDistC = 1 end
  local distToBarrier = barrierR - pDistC
  local contactInt = activeBoss and (activeBoss.barrierContact or 0) or 0

  if distToBarrier < 95 or contactInt > 0.05 then
    local pAng = math_atan2(pvy, pvx)
    local proxRatio = math_min(1.0, math_max(0, 1.0 - distToBarrier / 95))
    local totalInt = math_min(1.0, proxRatio * 0.55 + contactInt * 0.85)
    local arcSpan = 0.46
    local a0, a1 = pAng - arcSpan, pAng + arcSpan

    vg.beginPath()
    vg.arc(cx, cy, barrierR, a0, a1, false, 28)
    if phase == 3 then
      vg.setStrokeColor(0, 206/255, 201/255, totalInt * 0.75)
    elseif phase == 2 then
      vg.setStrokeColor(232/255, 67/255, 147/255, totalInt * 0.75)
    else
      vg.setStrokeColor(186/255, 120/255, 1, totalInt * 0.75)
    end
    vg.setLineWidth(4 + contactInt * 4)
    vg.stroke()

    vg.setStrokeColor(1, 1, 1, totalInt * 0.9)
    vg.setLineWidth(1.8)
    vg.stroke()

    for hx = 0, 6 do
      local hxAng = a0 + (hx / 6) * (arcSpan * 2)
      local cellX = cx + math_cos(hxAng) * (barrierR - 4)
      local cellY = cy + math_sin(hxAng) * (barrierR - 4)
      local hexPulse = math_sin(tFrame * 0.2 + hx) * 0.3 + 0.7
      if phase == 3 then
        vg.setStrokeColor(0, 206/255, 201/255, totalInt * 0.5 * hexPulse)
      else
        vg.setStrokeColor(232/255, 67/255, 147/255, totalInt * 0.5 * hexPulse)
      end
      vg.setLineWidth(1.2)
      vg.beginPath()
      for s = 0, 5 do
        local sAng = (s * math_pi) / 3 + tFrame * 0.02
        local sx, sy = cellX + math_cos(sAng) * 9, cellY + math_sin(sAng) * 9
        if s == 0 then vg.moveTo(sx, sy) else vg.lineTo(sx, sy) end
      end
      vg.closePath()
      vg.stroke()
    end

    if contactInt > 0.1 then
      local contactX = cx + math_cos(pAng) * barrierR
      local contactY = cy + math_sin(pAng) * barrierR
      vg.setLineWidth(1.5)
      for r = 1, 3 do
        local ripR = (tFrame * 2.2 + r * 16) % 48
        if ripR > 0.5 then
          local ripAlpha = math_max(0, 1 - ripR / 48) * contactInt * 0.7
          if phase == 3 then
            vg.setStrokeColor(129/255, 236/255, 236/255, ripAlpha)
          else
            vg.setStrokeColor(1, 121/255, 168/255, ripAlpha)
          end
          vg.strokeCircle(contactX, contactY, ripR, 28)
        end
      end
    end
  end

  -- ==========================================
  -- LAYER 5: BROKEN DRIFTING PLATES (R < 610)
  -- ==========================================
  if R < 610 then
    local chunkCount = phase == 3 and 12 or 8
    for ch = 0, chunkCount - 1 do
      local chAng = (ch * TAU) / chunkCount + math_sin(ch * 7)
      local breakDist = R + 42 + (620 - R) * 0.35 + math_sin(tFrame * 0.02 + ch * 1.5) * 10
      local chX = cx + math_cos(chAng) * breakDist
      local chY = cy + math_sin(chAng) * breakDist
      local tilt = chAng + math_sin(tFrame * 0.015 + ch) * 0.2
      vg.push()
      vg.translate(chX, chY)
      vg.rotate(tilt)
      vg.setFillColor("#0d0519")
      if phase == 3 then
        vg.setStrokeColor(0, 206/255, 201/255, 0.45)
      else
        vg.setStrokeColor(232/255, 67/255, 147/255, 0.4)
      end
      vg.setLineWidth(1.3)
      vg.beginPath()
      vg.moveTo(-24, -14); vg.lineTo(26, -18); vg.lineTo(32, 16); vg.lineTo(-18, 22)
      vg.closePath()
      vg.fill()
      vg.stroke()
      vg.setStrokeColor(phase == 3 and "#00cec9" or "#e84393")
      vg.setLineWidth(1)
      vg.polyline({ { -10, -5 }, { 12, 6 }, { 24, 2 } })
      vg.pop()
    end
  end
end

return abyssArena
