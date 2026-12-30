-- Ignis Passo Igneo (ULT): bounded, reusable world-space cosmetics. Times are 60 Hz frames.
local vg = require("src.render.vg")

local math_sin = math.sin
local math_cos = math.cos
local math_atan2 = math.atan2
local math_sqrt = math.sqrt
local math_floor = math.floor
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

M.CFG = {
  totalDuration = 144,   -- 2.4s at 60Hz
  ignitionFrames = 14,   -- 0.23s wings unfurl + 360 push + charge
  fadeFrames = 10,       -- 0.17s beam pinch & ash dissolve
  beamLength = 540,
  beamHalfWidth = 30,
  pushRadius = 115,
  tickInterval = 9,      -- ~13 ticks across 120 beam frames
  moveSpeedMult = 0.40,  -- 60% slower during ULT
  cooldownMax = 450,     -- 7.5s base cooldown
  scorchPersistFrames = 300, -- 5.0s post-ULT arena scorch persistence
  scorchGroundOffsetY = 12,  -- 2.5D ground projection offset below beam origin
}

local TRAIL_LIFE = 68
local SPACING = 16
local beamQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local plumeQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }

-- Pre-allocated continuous beam scorch trail pool (zero-GC, zero-triangulate)
local MAX_SCORCH_TRAILS = 3
local MAX_SCORCH_SAMPLES = 28
local SCORCH_SAMPLE_SPACING = 10
local CORRIDOR_SLICES = 20
local STATION_COUNT = CORRIDOR_SLICES + 1
local SCORCH_VERT_COUNT = STATION_COUNT * 2

local scorchMesh = nil
local scorchVerts = {}
for i = 1, SCORCH_VERT_COUNT do
  scorchVerts[i] = { 0, 0, 0, 0, 1, 1, 1, 1 }
end

local SCORCH_ORIGIN_STOPS = vg.compileStops({
  { 0.00, "rgba(18, 10, 9, 0.62)" },
  { 0.45, "rgba(26, 14, 12, 0.42)" },
  { 0.78, "rgba(38, 20, 16, 0.16)" },
  { 1.00, "rgba(38, 20, 16, 0.0)" },
})
local scorchOriginGrad = {
  type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1,
  stopCount = SCORCH_ORIGIN_STOPS.stopCount,
  stops = SCORCH_ORIGIN_STOPS.stops,
  colors = SCORCH_ORIGIN_STOPS.colors,
  stopsId = SCORCH_ORIGIN_STOPS.stopsId,
}

local scorchTrails = {}
for i = 1, MAX_SCORCH_TRAILS do
  local su, sv, sl = {}, {}, {}
  for k = 1, MAX_SCORCH_SAMPLES do
    su[k] = 0
    sv[k] = 0
    sl[k] = 0
  end
  local eu, evMin, evMax, enTop, enBot = {}, {}, {}, {}, {}
  for k = 1, STATION_COUNT do
    eu[k] = 0
    evMin[k] = 0
    evMax[k] = 0
    enTop[k] = 0
    enBot[k] = 0
  end
  scorchTrails[i] = {
    active = false,
    recording = false,
    stamp = 0,
    seed = 0,
    originX = 0,
    originY = 0,
    angle = 0,
    ca = 1,
    sa = 0,
    length = 540,
    halfWidth = 30,
    isEvolved = false,
    activeAge = 0,
    postAge = 0,
    maxPostLife = M.CFG.scorchPersistFrames,
    reachFrac = 0,
    sampleCount = 0,
    samplesU = su,
    samplesV = sv,
    samplesLen = sl,
    liveU = 0,
    liveV = 0,
    liveLen = 540,
    hasLive = false,
    envelopeDirty = false,
    minU = 0,
    maxU = 540,
    minV = 0,
    maxV = 0,
    worldMinX = 0,
    worldMaxX = 0,
    worldMinY = 0,
    worldMaxY = 0,
    envU = eu,
    envVMin = evMin,
    envVMax = evMax,
    envNoiseTop = enTop,
    envNoiseBot = enBot,
  }
end

local activeScorchSlot = nil
local scorchStamp = 0

local function smoothstep01(t)
  if t <= 0 then return 0 end
  if t >= 1 then return 1 end
  return t * t * (3 - 2 * t)
end

local function clampVal(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function updateScorchWorldBounds(s)
  local minU = s.minU - 36
  local maxU = s.maxU + 36
  local padV = s.halfWidth * 2.2
  local minV = s.minV - padV
  local maxV = s.maxV + padV
  local ox, oy = s.originX, s.originY
  local ca, sa = s.ca, s.sa

  local x1 = ox + ca * minU - sa * minV
  local y1 = oy + sa * minU + ca * minV
  local x2 = ox + ca * maxU - sa * minV
  local y2 = oy + sa * maxU + ca * minV
  local x3 = ox + ca * maxU - sa * maxV
  local y3 = oy + sa * maxU + ca * maxV
  local x4 = ox + ca * minU - sa * maxV
  local y4 = oy + sa * minU + ca * maxV

  s.worldMinX = math_min(x1, x2, x3, x4)
  s.worldMaxX = math_max(x1, x2, x3, x4)
  s.worldMinY = math_min(y1, y2, y3, y4)
  s.worldMaxY = math_max(y1, y2, y3, y4)
end

local function rebuildScorchEnvelope(s)
  local sc = s.sampleCount
  local useLive = s.recording and s.hasLive
  local total = sc + (useLive and 1 or 0)
  if total <= 0 then
    s.envelopeDirty = false
    return
  end

  local su = s.samplesU
  local sv = s.samplesV
  local sl = s.samplesLen

  local minU, maxU = math.huge, -math.huge
  local gMinV, gMaxV = math.huge, -math.huge
  for k = 1, total do
    local uk, vk, lk
    if k <= sc then
      uk, vk, lk = su[k], sv[k], sl[k]
    else
      uk, vk, lk = s.liveU, s.liveV, s.liveLen
    end
    if uk < minU then minU = uk end
    if uk + lk > maxU then maxU = uk + lk end
    if vk < gMinV then gMinV = vk end
    if vk > gMaxV then gMaxV = vk end
  end
  if maxU <= minU then maxU = minU + math_max(10, s.length) end

  s.minU = minU
  s.maxU = maxU
  s.minV = gMinV
  s.maxV = gMaxV

  local eu = s.envU
  local evMin = s.envVMin
  local evMax = s.envVMax
  local enTop = s.envNoiseTop
  local enBot = s.envNoiseBot
  local hw = s.halfWidth
  local seed = s.seed

  local spanStart = minU + 16
  local spanEnd = maxU - 24
  if spanEnd < spanStart then
    spanStart = minU + (maxU - minU) * 0.25
    spanEnd = minU + (maxU - minU) * 0.75
  end

  for i = 1, STATION_COUNT do
    local uPos
    if i == 1 then
      uPos = minU - 18
    elseif i == 2 then
      uPos = minU + 4
    elseif i == STATION_COUNT - 1 then
      uPos = maxU - 6
    elseif i == STATION_COUNT then
      uPos = maxU + 22
    else
      local f = (i - 3) / (STATION_COUNT - 5)
      uPos = spanStart + (spanEnd - spanStart) * f
    end
    eu[i] = uPos

    local uq = clampVal(uPos, minU, maxU)
    local vMin, vMax = math.huge, -math.huge

    if total == 1 then
      local u1, v1, l1 = su[1], sv[1], sl[1]
      if uq >= u1 - 0.5 and uq <= u1 + l1 + 0.5 then
        vMin, vMax = v1, v1
      end
    else
      for k = 1, total - 1 do
        local uA, vA, lA
        local uB, vB, lB
        if k <= sc then
          uA, vA, lA = su[k], sv[k], sl[k]
        else
          uA, vA, lA = s.liveU, s.liveV, s.liveLen
        end
        if (k + 1) <= sc then
          uB, vB, lB = su[k + 1], sv[k + 1], sl[k + 1]
        else
          uB, vB, lB = s.liveU, s.liveV, s.liveLen
        end

        local du = uB - uA
        local dEnd = du + (lB - lA)
        local tLo, tHi = 0.0, 1.0
        local ok = true

        if math_abs(du) < 1e-4 then
          if uA > uq + 1e-4 then ok = false end
        else
          local t = (uq - uA) / du
          if du > 0 then
            if t < tHi then tHi = t end
          else
            if t > tLo then tLo = t end
          end
        end

        if ok then
          if math_abs(dEnd) < 1e-4 then
            if uA + lA < uq - 1e-4 then ok = false end
          else
            local t = (uq - (uA + lA)) / dEnd
            if dEnd > 0 then
              if t > tLo then tLo = t end
            else
              if t < tHi then tHi = t end
            end
          end
        end

        if ok and tLo <= tHi + 1e-5 then
          if tLo < 0 then tLo = 0 elseif tLo > 1 then tLo = 1 end
          if tHi < 0 then tHi = 0 elseif tHi > 1 then tHi = 1 end
          local dv = vB - vA
          local v0 = vA + dv * tLo
          local v1 = vA + dv * tHi
          if v0 < vMin then vMin = v0 end
          if v1 < vMin then vMin = v1 end
          if v0 > vMax then vMax = v0 end
          if v1 > vMax then vMax = v1 end
        end
      end
    end

    if vMin > vMax then
      local bestD = math.huge
      local bestV = sv[1]
      for k = 1, total do
        local uk, vk, lk
        if k <= sc then
          uk, vk, lk = su[k], sv[k], sl[k]
        else
          uk, vk, lk = s.liveU, s.liveV, s.liveLen
        end
        local d = 0
        if uq < uk then d = uk - uq
        elseif uq > uk + lk then d = uq - (uk + lk) end
        if d < bestD then
          bestD = d
          bestV = vk
        end
      end
      vMin, vMax = bestV, bestV
    end

    evMin[i] = vMin
    evMax[i] = vMax

    local endMask = 1.0
    if i == 1 or i == STATION_COUNT then
      endMask = 0.0
    elseif i == 2 or i == STATION_COUNT - 1 then
      endMask = 0.35
    end
    local nTop = (math_sin(i * 1.93 + seed * 3.17) * 0.65 + math_sin(i * 4.11 + seed * 1.73) * 0.35) * (hw * 0.14) * endMask
    local nBot = (math_sin(i * 2.17 + seed * 2.41 + 1.4) * 0.65 + math_sin(i * 3.79 + seed * 4.07) * 0.35) * (hw * 0.14) * endMask
    enTop[i] = nTop
    enBot[i] = nBot
  end

  updateScorchWorldBounds(s)
  s.envelopeDirty = false
end

local function ensureScorchMesh()
  if scorchMesh then return scorchMesh end
  if not love or not love.graphics or not love.graphics.newMesh then return nil end
  scorchMesh = love.graphics.newMesh(SCORCH_VERT_COUNT, "strip", "stream")
  return scorchMesh
end

local function drawScorchRibbonStrip(s, reachFrac, topOff, botOff, topR, topG, topB, topA, botR, botG, botB, botA, noiseScaleTop, noiseScaleBot, useMaxTop, useMaxBot, useAddBlend)
  local mesh = ensureScorchMesh()
  if not mesh then return end
  local vgAlpha = vg.getAlpha()
  if vgAlpha <= 0.002 then return end

  local ox, oy = s.originX, s.originY
  local ca, sa = s.ca, s.sa
  local minU = s.minU
  local eu = s.envU
  local evMin = s.envVMin
  local evMax = s.envVMax
  local enTop = s.envNoiseTop
  local enBot = s.envNoiseBot

  local vIdx = 1
  for i = 1, STATION_COUNT do
    local uDraw = minU + (eu[i] - minU) * reachFrac
    local aMul = 1.0
    local taper = 1.0
    if i == 1 or i == STATION_COUNT then
      aMul = 0.0
      taper = 0.68
    elseif i == 2 or i == STATION_COUNT - 1 then
      aMul = 0.85
      taper = 0.84
    end

    local vTopBase = useMaxTop and evMax[i] or evMin[i]
    local nTop = useMaxTop and enBot[i] or enTop[i]
    local vBotBase = useMaxBot and evMax[i] or evMin[i]
    local nBot = useMaxBot and enBot[i] or enTop[i]

    local vTopLocal = vTopBase + (topOff + nTop * noiseScaleTop) * taper
    local vBotLocal = vBotBase + (botOff + nBot * noiseScaleBot) * taper

    local wtx = ox + ca * uDraw - sa * vTopLocal
    local wty = oy + sa * uDraw + ca * vTopLocal
    local stx, sty = vg.transformPoint(wtx, wty)
    local vt = scorchVerts[vIdx]
    vt[1], vt[2] = stx, sty
    vt[5], vt[6], vt[7], vt[8] = topR, topG, topB, topA * aMul * vgAlpha
    vIdx = vIdx + 1

    local wbx = ox + ca * uDraw - sa * vBotLocal
    local wby = oy + sa * uDraw + ca * vBotLocal
    local sbx, sby = vg.transformPoint(wbx, wby)
    local vb = scorchVerts[vIdx]
    vb[1], vb[2] = sbx, sby
    vb[5], vb[6], vb[7], vb[8] = botR, botG, botB, botA * aMul * vgAlpha
    vIdx = vIdx + 1
  end

  mesh:setVertices(scorchVerts)
  local lg = love.graphics
  local prevShader = lg.getShader()
  local prevBlend, prevAlphaBlend = lg.getBlendMode()
  if prevShader then lg.setShader() end
  if useAddBlend then
    lg.setBlendMode("add", "alphamultiply")
  else
    lg.setBlendMode("alpha", "alphamultiply")
  end
  lg.setColor(1, 1, 1, 1)
  lg.draw(mesh)
  if prevShader then lg.setShader(prevShader) end
  lg.setBlendMode(prevBlend, prevAlphaBlend)
end

function M.beginBeamScorch(bx0, by0, angle, length, halfWidth, isEvolved)
  if activeScorchSlot and activeScorchSlot.recording then
    activeScorchSlot.recording = false
    activeScorchSlot.hasLive = false
    activeScorchSlot.postAge = 0
    activeScorchSlot.reachFrac = 1.0
    activeScorchSlot.envelopeDirty = true
  end

  local slot = nil
  local oldestStamp = math.huge
  local oldestSlot = scorchTrails[1]
  for i = 1, MAX_SCORCH_TRAILS do
    local s = scorchTrails[i]
    if not s.active then
      slot = s
      break
    end
    if s.stamp < oldestStamp then
      oldestStamp = s.stamp
      oldestSlot = s
    end
  end
  if not slot then slot = oldestSlot end

  scorchStamp = scorchStamp + 1
  local ang = angle or 0
  local len = length or M.CFG.beamLength
  local hw = halfWidth or M.CFG.beamHalfWidth
  local oy = (by0 or 0) + M.CFG.scorchGroundOffsetY

  slot.active = true
  slot.recording = true
  slot.stamp = scorchStamp
  slot.originX = bx0 or 0
  slot.originY = oy
  slot.angle = ang
  slot.ca = math_cos(ang)
  slot.sa = math_sin(ang)
  slot.length = len
  slot.halfWidth = hw
  slot.isEvolved = not not isEvolved
  slot.activeAge = 0
  slot.postAge = 0
  slot.maxPostLife = M.CFG.scorchPersistFrames
  slot.reachFrac = 0.08
  slot.sampleCount = 1
  slot.samplesU[1] = 0
  slot.samplesV[1] = 0
  slot.samplesLen[1] = len
  slot.liveU = 0
  slot.liveV = 0
  slot.liveLen = len
  slot.hasLive = false
  slot.seed = scorchStamp * 1.6180339 + slot.originX * 0.037 + slot.originY * 0.053
  slot.envelopeDirty = true

  activeScorchSlot = slot
  rebuildScorchEnvelope(slot)
  return slot
end

function M.updateBeamScorch(bx0, by0, length)
  local s = activeScorchSlot
  if not s or not s.active or not s.recording then return end
  local len = length or s.length or M.CFG.beamLength
  local dx = (bx0 or s.originX) - s.originX
  local dy = ((by0 or (s.originY - M.CFG.scorchGroundOffsetY)) + M.CFG.scorchGroundOffsetY) - s.originY
  local u = dx * s.ca + dy * s.sa
  local v = -dx * s.sa + dy * s.ca

  local sc = s.sampleCount
  local lu = s.samplesU[sc]
  local lv = s.samplesV[sc]
  local ddu = u - lu
  local ddv = v - lv
  local distSq = ddu * ddu + ddv * ddv

  if distSq >= SCORCH_SAMPLE_SPACING * SCORCH_SAMPLE_SPACING then
    if sc < MAX_SCORCH_SAMPLES then
      sc = sc + 1
      s.sampleCount = sc
    end
    s.samplesU[sc] = u
    s.samplesV[sc] = v
    s.samplesLen[sc] = len
    s.liveU = u
    s.liveV = v
    s.liveLen = len
    s.hasLive = false
    s.envelopeDirty = true
  else
    local ldu = u - s.liveU
    local ldv = v - s.liveV
    if (ldu * ldu + ldv * ldv) > (1.5 * 1.5) or math_abs(len - s.liveLen) > 0.5 then
      s.liveU = u
      s.liveV = v
      s.liveLen = len
      s.hasLive = true
      s.envelopeDirty = true
    end
  end
end

function M.endBeamScorch()
  local s = activeScorchSlot
  if not s then return end
  if s.recording then
    if s.hasLive then
      local sc = s.sampleCount
      local ldu = s.liveU - s.samplesU[sc]
      local ldv = s.liveV - s.samplesV[sc]
      if (ldu * ldu + ldv * ldv) > (1.5 * 1.5) then
        if sc < MAX_SCORCH_SAMPLES then
          sc = sc + 1
          s.sampleCount = sc
        end
        s.samplesU[sc] = s.liveU
        s.samplesV[sc] = s.liveV
        s.samplesLen[sc] = s.liveLen
      end
    end
    s.recording = false
    s.hasLive = false
    s.postAge = 0
    s.reachFrac = 1.0
    s.envelopeDirty = true
    rebuildScorchEnvelope(s)
  end
  activeScorchSlot = nil
end

function M.clearBeamScorchTrails()
  for i = 1, MAX_SCORCH_TRAILS do
    local s = scorchTrails[i]
    s.active = false
    s.recording = false
    s.hasLive = false
    s.sampleCount = 0
    s.activeAge = 0
    s.postAge = 0
    s.reachFrac = 0
    s.envelopeDirty = false
    s.stamp = 0
  end
  activeScorchSlot = nil
  scorchStamp = 0
end

function M.getActiveScorchTrailCount()
  local cnt = 0
  for i = 1, MAX_SCORCH_TRAILS do
    if scorchTrails[i].active then
      cnt = cnt + 1
    end
  end
  return cnt
end

function M.getScorchTrail(index)
  return scorchTrails[index]
end

local crackShapes = {}
for variant = 0, 7 do
  local nodes = {}
  for i = 0, 5 do
    nodes[#nodes + 1] = -12 + i * 5
    nodes[#nodes + 1] = math_sin(i * 7.13 + variant * 2.7) * 3
  end
  crackShapes[variant + 1] = nodes
end

local trail = {}
for i = 1, 28 do
  trail[i] = { x = 0, y = 0, angle = 0, life = 0, variant = 0 }
end

local bursts = {}
for i = 1, 6 do
  bursts[i] = { x = 0, y = 0, facing = 1, arrival = false, life = 0, maxLife = 0 }
end

local trailCursor = 1
local burstCursor = 1
local lastX, lastY, carry = 0, 0, 0
local tracking = false

local function addBurst(x, y, facing, arrival)
  local b = bursts[burstCursor]
  burstCursor = (burstCursor % #bursts) + 1
  b.x = x
  b.y = y
  b.facing = facing or 1
  b.arrival = arrival or false
  local life = arrival and 54 or 42
  b.life = life
  b.maxLife = life
end

function M.beginIgnisStep(x, y, facing)
  lastX = x
  lastY = y
  carry = 0
  tracking = true
  addBurst(x, y, facing or 1, false)
end

function M.triggerPhoenixIgnition(x, y, facing)
  addBurst(x, y, facing or 1, true)
end

function M.addBeamScorchMark(x, y, angle)
  local mark = trail[trailCursor]
  trailCursor = (trailCursor % #trail) + 1
  mark.x = x
  mark.y = y + 10
  mark.angle = angle or 0
  mark.life = 54
  mark.variant = math_abs(math_floor(x * 0.31 + y * 0.17)) % #crackShapes
end

function M.traceIgnisStep(x, y, finished, facing)
  if not tracking then return end
  local dx = x - lastX
  local dy = y - lastY
  local distance = math_sqrt(dx * dx + dy * dy)
  if distance > 0.001 then
    local angle = math_atan2(dy, dx)
    local offset = SPACING - carry
    local n = 0
    while offset <= distance and n < #trail do
      local mark = trail[trailCursor]
      trailCursor = (trailCursor % #trail) + 1
      mark.x = lastX + dx * offset / distance
      mark.y = lastY + dy * offset / distance + 12
      mark.angle = angle
      mark.life = TRAIL_LIFE
      mark.variant = math_abs(math_floor(mark.x * 0.31 + mark.y * 0.17)) % #crackShapes
      n = n + 1
      offset = offset + SPACING
    end
    carry = (carry + distance) % SPACING
  end
  lastX = x
  lastY = y
  if finished then
    addBurst(x, y, facing or 1, true)
    tracking = false
  end
end

function M.clearIgnisStepEffects()
  for i = 1, #trail do trail[i].life = 0 end
  for i = 1, #bursts do bursts[i].life = 0 end
  trailCursor = 1
  burstCursor = 1
  carry = 0
  tracking = false
  M.clearBeamScorchTrails()
end

function M.updateIgnisStepEffects(dt60)
  for i = 1, #trail do
    local l = trail[i].life - dt60
    trail[i].life = l > 0 and l or 0
  end
  for i = 1, #bursts do
    local l = bursts[i].life - dt60
    bursts[i].life = l > 0 and l or 0
  end
  for i = 1, MAX_SCORCH_TRAILS do
    local s = scorchTrails[i]
    if s.active then
      if s.recording then
        s.activeAge = s.activeAge + dt60
        local rf = s.activeAge / 6
        if rf < 0.08 then rf = 0.08 elseif rf > 1.0 then rf = 1.0 end
        s.reachFrac = rf
      else
        s.reachFrac = 1.0
        s.postAge = s.postAge + dt60
        if s.postAge >= s.maxPostLife then
          s.active = false
          s.postAge = 0
        end
      end
    end
  end
end

local function isVisible(effect, left, right, top, bottom, margin)
  if effect.life <= 0 then return false end
  if left == nil then return true end
  return not (effect.x + margin < left or effect.x - margin > right or effect.y + margin < top or effect.y - margin > bottom)
end

function M.drawIgnisHeatRing(x, y, age, arrival)
  if age < 0 or age >= 20 then return end
  local p = age / 20
  local radius = 8 + math_sin(p * math_pi / 2) * (arrival and 70 or 46)
  vg.push()
  vg.translate(x, y)
  vg.mulAlpha((1 - p) * (1 - p))
  vg.setFillColor("#ff682a33")
  vg.fillEllipse(0, 0, radius, radius * 0.62, 0)
  vg.setStrokeColor("#bf3924")
  vg.setLineWidth(7 * (1 - p) + 1)
  vg.strokeEllipse(0, 0, radius, radius * 0.62, 0)
  vg.setStrokeColor("#ffc06a")
  vg.setLineWidth(2.5 * (1 - p) + 0.5)
  vg.strokeEllipse(0, 0, radius, radius * 0.62, 0)
  vg.pop()
end

local function drawScorchTrails(left, right, top, bottom)
  for i = 1, MAX_SCORCH_TRAILS do
    local s = scorchTrails[i]
    if s.active then
      if s.envelopeDirty then
        rebuildScorchEnvelope(s)
      end
      local visible = true
      if left ~= nil then
        visible = not (s.worldMaxX < left or s.worldMinX > right or s.worldMaxY < top or s.worldMinY > bottom)
      end
      if visible then
        local postFrac = s.recording and 0.0 or math_min(1.0, s.postAge / math_max(1, s.maxPostLife))
        local baseFade = (postFrac <= 0.56) and 1.0 or (1.0 - smoothstep01((postFrac - 0.56) / 0.44))
        if baseFade > 0.004 then
          local heat = s.recording and 1.0 or (1.0 - smoothstep01(postFrac / 0.72))
          local reach = s.reachFrac
          local hw = s.halfWidth

          -- Soft radial origin scorch blending ignition seamlessly into corridor base
          local orx = hw * 1.48
          local ory = hw * 0.96
          vg.push()
          vg.mulAlpha(baseFade)
          scorchOriginGrad.x0, scorchOriginGrad.y0, scorchOriginGrad.r0 = s.originX, s.originY, 2
          scorchOriginGrad.x1, scorchOriginGrad.y1, scorchOriginGrad.r1 = s.originX, s.originY, orx
          vg.setFillGradient(scorchOriginGrad)
          vg.fillEllipse(s.originX, s.originY, orx, ory, 0, 20)
          vg.setFillGradient(nil)
          vg.pop()

          -- Layer 1: Warm carbonized soot bed (3 non-overlapping strips, exact shared seams)
          local sootA = 0.58 * baseFade
          local sootOuter = hw * 1.52
          local sootCore = hw * 0.88
          drawScorchRibbonStrip(s, reach, -sootOuter, -sootCore, 0.075, 0.042, 0.038, 0.0,   0.075, 0.042, 0.038, sootA, 1.10, 0.85, false, false, false)
          drawScorchRibbonStrip(s, reach, -sootCore,   sootCore, 0.075, 0.042, 0.038, sootA, 0.075, 0.042, 0.038, sootA, 0.85, 0.85, false, true,  false)
          drawScorchRibbonStrip(s, reach,  sootCore,  sootOuter, 0.075, 0.042, 0.038, sootA, 0.075, 0.042, 0.038, 0.0,   0.85, 1.10, true,  true,  false)

          -- Layer 2: Deeper charred inner trough (3 non-overlapping strips, exact shared seams)
          local charA = 0.52 * baseFade
          local charOuter = hw * 0.92
          local charCore = hw * 0.42
          drawScorchRibbonStrip(s, reach, -charOuter, -charCore, 0.038, 0.020, 0.022, 0.0,   0.038, 0.020, 0.022, charA, 0.90, 0.65, false, false, false)
          drawScorchRibbonStrip(s, reach, -charCore,   charCore, 0.038, 0.020, 0.022, charA, 0.038, 0.020, 0.022, charA, 0.65, 0.65, false, true,  false)
          drawScorchRibbonStrip(s, reach,  charCore,  charOuter, 0.038, 0.020, 0.022, charA, 0.038, 0.020, 0.022, 0.0,   0.65, 0.90, true,  true,  false)

          -- Layer 3: Cooling incandescent ember core (3 contiguous strips spanning swept envelope cleanly)
          if heat > 0.01 then
            local pulse = 0.88 + 0.12 * math_sin((s.activeAge + s.postAge) * 0.13)
            local er, eg, eb
            if heat >= 0.45 then
              local t = (heat - 0.45) / 0.55
              if s.isEvolved then
                er = 0.96 + (1.00 - 0.96) * t
                eg = 0.24 + (0.50 - 0.24) * t
                eb = 0.12 + (0.20 - 0.12) * t
              else
                er = 0.95 + (1.00 - 0.95) * t
                eg = 0.36 + (0.62 - 0.36) * t
                eb = 0.10 + (0.22 - 0.10) * t
              end
            else
              local t = heat / 0.45
              if s.isEvolved then
                er = 0.52 + (0.96 - 0.52) * t
                eg = 0.07 + (0.24 - 0.07) * t
                eb = 0.06 + (0.12 - 0.06) * t
              else
                er = 0.48 + (0.95 - 0.48) * t
                eg = 0.10 + (0.36 - 0.10) * t
                eb = 0.04 + (0.10 - 0.04) * t
              end
            end
            local emberA = (s.recording and 0.62 or 0.52) * heat * pulse * baseFade
            local emberOuter = hw * (0.48 + 0.22 * heat)
            local emberCore = hw * (0.14 + 0.08 * heat)
            drawScorchRibbonStrip(s, reach, -emberOuter, -emberCore, er, eg, eb, 0.0,    er, eg, eb, emberA, 0.55, 0.25, false, false, false)
            drawScorchRibbonStrip(s, reach, -emberCore,   emberCore, er, eg, eb, emberA, er, eg, eb, emberA, 0.25, 0.25, false, true,  false)
            drawScorchRibbonStrip(s, reach,  emberCore,  emberOuter, er, eg, eb, emberA, er, eg, eb, 0.0,    0.25, 0.55, true,  true,  false)
          end
        end
      end
    end
  end
end

function M.drawIgnisStepGround(left, right, top, bottom)
  drawScorchTrails(left, right, top, bottom)
  for i = 1, #trail do
    local mark = trail[i]
    if isVisible(mark, left, right, top, bottom, 40) then
      local age = TRAIL_LIFE - mark.life
      local fade = math_min(1, mark.life / 30)
      vg.push()
      vg.translate(mark.x, mark.y)
      vg.rotate(mark.angle)
      vg.mulAlpha(fade)
      vg.setFillColor("#23171599")
      vg.fillEllipse(0, 0, 17, 9, 0)
      vg.setLineJoin("round")
      vg.setLineCap("round")
      local nodes = crackShapes[mark.variant + 1]
      local sign = (mark.variant % 2 == 1) and 1 or -1

      local function strokeCrack(color, lw)
        vg.setStrokeColor(color)
        vg.setLineWidth(lw)
        vg.beginPath()
        vg.moveTo(nodes[1], nodes[2])
        for n = 3, #nodes, 2 do
          vg.lineTo(nodes[n], nodes[n + 1])
        end
        vg.moveTo(nodes[5], nodes[6])
        vg.lineTo(nodes[5] + 3, sign * (6 + mark.variant * 0.4))
        vg.lineTo(nodes[5] + 1, sign * (9 + mark.variant * 0.5))
        if mark.variant % 3 == 0 then
          vg.moveTo(nodes[9], nodes[10])
          vg.lineTo(nodes[9] - 3, -sign * 6)
        end
        vg.stroke()
      end

      strokeCrack("#160f13", 4)
      strokeCrack("#ab3624", 2.6)
      vg.mulAlpha(0.75 + math_sin(age * 0.19) * 0.15)
      strokeCrack("#ff963e", 1.2)
      vg.mulAlpha(math_max(0.15, 1 - age / TRAIL_LIFE))
      strokeCrack("#ffe8ab", 0.45)
      vg.pop()
    end
  end
  for i = 1, #bursts do
    local b = bursts[i]
    if isVisible(b, left, right, top, bottom, 100) then
      M.drawIgnisHeatRing(b.x, b.y + 12, b.maxLife - b.life, b.arrival)
    end
  end
end

function M.drawIgnisFlame(x, y, width, height, sway, color)
  vg.setFillColor(color)
  vg.beginPath()
  vg.moveTo(x - width, y)
  vg.bezierCurveTo(x - width, y - height * 0.45, x + sway - width * 0.5, y - height * 0.6, x + sway, y - height)
  vg.bezierCurveTo(x + sway + width * 0.3, y - height * 0.55, x + width, y - height * 0.3, x + width, y)
  vg.quadraticCurveTo(x, y + width * 0.4, x - width, y)
  vg.fill()
end

function M.drawIgnisResidualFire(x, y, radius, fade, t)
  vg.push()
  vg.translate(x, y)
  vg.mulAlpha(fade * 0.65)
  vg.setFillColor("#261619")
  vg.fillEllipse(0, 0, radius, radius * 0.65, 0)
  vg.setStrokeColor("#b64b2b")
  vg.setLineWidth(1.2)
  vg.beginPath()
  for i = 0, 4 do
    local a = i * TAU / 5 + x * 0.01
    vg.moveTo(math_cos(a) * radius * 0.3, math_sin(a) * radius * 0.2)
    vg.lineTo(math_cos(a + 0.2) * radius * 0.55, math_sin(a + 0.2) * radius * 0.38)
    vg.lineTo(math_cos(a) * radius * 0.88, math_sin(a) * radius * 0.58)
  end
  vg.stroke()
  for i = 0, 1 do
    local fx = (i == 1 and 1 or -1) * radius * 0.4
    local fy = math_sin(x + i) * radius * 0.22
    local sway = math_sin(t * 0.17 + x + i * 2) * 3
    local h = (8 + math_sin(t * 0.23 + y + i) * 2) * fade
    M.drawIgnisFlame(fx, fy, 3.5, h, sway, "#ee692f")
    M.drawIgnisFlame(fx, fy, 1.5, h * 0.6, sway * 0.5, "#ffca79")
  end
  vg.pop()
end

local function drawThermalAfterimage(age, facing)
  vg.push()
  vg.scale(facing, 1)
  vg.mulAlpha(math_max(0, 1 - age / 36) * 0.65)
  vg.translate(math_sin(age * 0.31) * 0.7, -age * 0.045)
  vg.setFillColor("#ff883c")
  vg.setStrokeColor("#ffd090")
  vg.setLineWidth(0.8)
  vg.beginPath()
  vg.moveTo(-5, -5)
  vg.lineTo(-16, 17)
  vg.lineTo(-8, 13)
  vg.lineTo(-10, 19)
  vg.lineTo(4, 14)
  vg.lineTo(8, 1)
  vg.lineTo(5, -6)
  vg.closePath()
  vg.fill()
  vg.stroke()
  vg.fillEllipse(0, -10, 6.8, 8, -0.15)
  vg.beginPath()
  vg.moveTo(-7, 16)
  vg.lineTo(-2, -10)
  vg.lineTo(-12, -23)
  vg.stroke()
  vg.fillCircle(-12, -25, 3.5)
  vg.pop()
end

function M.drawIgnisStepBurst(x, y, age, arrival, facing)
  local life = arrival and 54 or 42
  if age < 0 or age >= life then return end
  vg.push()
  vg.translate(x, y)
  if not arrival then
    drawThermalAfterimage(age, facing or 1)
  end
  if arrival then
    for ring = 0, 2 do
      local p = (age - ring * 4) / (life - ring * 4)
      if p >= 0 and p < 1 then
        vg.push()
        vg.mulAlpha(math_sin(math_pi * p) * 0.55)
        vg.setStrokeColor("#171319")
        vg.setLineWidth(6 * (1 - p) + 2)
        vg.beginPath()
        for arc = 0, 4 do
          local a = arc * TAU / 5 + ring * 0.5 + p * 0.25
          local rx = 13 + p * (48 + ring * 4)
          local ry = rx * 0.36
          vg.moveTo(math_cos(a) * rx, 10 - p * 30 + math_sin(a) * ry)
          vg.ellipse(0, 10 - p * 30, rx, ry, 0, a, a + 0.87)
        end
        vg.stroke()
        vg.pop()
      end
    end
  end
  vg.mulAlpha(math_min(1, (life - age) / 20))
  vg.setStrokeColor("#ffbb66")
  vg.setLineWidth(1.1)
  vg.beginPath()
  local count = arrival and 18 or 16
  for i = 0, count - 1 do
    local a = i * 2.39996
    local speed = 1.1 + (i % 4) * 0.3
    local distance = 6 + speed * age * (1 - age / (life * 1.6))
    local px = math_cos(a) * distance
    local py = 10 + math_sin(a) * distance * 0.55 - (arrival and (age * (0.45 + (i % 3) * 0.14)) or 0)
    vg.moveTo(px, py)
    vg.lineTo(px - math_cos(a) * 3, py + (arrival and 2.5 or (-math_sin(a) * 2)))
  end
  vg.stroke()
  vg.pop()
end

function M.drawIgnisStepAir(left, right, top, bottom)
  for i = 1, #trail do
    local mark = trail[i]
    if isVisible(mark, left, right, top, bottom, 40) then
      local age = TRAIL_LIFE - mark.life
      vg.push()
      vg.translate(mark.x, mark.y)
      vg.mulAlpha(math_min(1, mark.life / 36) * 0.8)
      local sway = math_sin(age * 0.24 + (i - 1) * 2.1) * 3
      local height = (9 + math_sin(age * 0.33 + (i - 1)) * 3) * math_min(1, mark.life / 35)
      M.drawIgnisFlame(0, 0, 5, height, sway, "#ed582b")
      M.drawIgnisFlame(0, 0, 2.5, height * 0.65, sway * 0.6, "#ffd17c")
      vg.setFillColor("#ffd9a0")
      local p = ((age + (i - 1) * 7) % 30) / 30
      vg.mulAlpha(math_sin(p * math_pi))
      vg.fillRect(sway * 2, -p * 25, 1.2, 1.8)
      vg.pop()
    end
  end
  for i = 1, #bursts do
    local b = bursts[i]
    if isVisible(b, left, right, top, bottom, 100) then
      M.drawIgnisStepBurst(b.x, b.y, b.maxLife - b.life, b.arrival, b.facing)
    end
  end
end

-- Convex tapered feather plume helper (zero allocations, zero push/pop churn)
local function drawFlamePlume(ox, oy, ang, len, halfW, r, g, b, a)
  local ca, sa = math_cos(ang), math_sin(ang)
  local nx, ny = -sa, ca
  local mx = ox + ca * (len * 0.48)
  local my = oy + sa * (len * 0.48)
  local tx = ox + ca * len
  local ty = oy + sa * len
  plumeQuad[1][1], plumeQuad[1][2] = ox + nx * (halfW * 0.45), oy + ny * (halfW * 0.45)
  plumeQuad[2][1], plumeQuad[2][2] = mx + nx * halfW, my + ny * halfW
  plumeQuad[3][1], plumeQuad[3][2] = tx, ty
  plumeQuad[4][1], plumeQuad[4][2] = mx - nx * (halfW * 0.65), my - ny * (halfW * 0.65)
  vg.setFillColor(r, g, b, a)
  vg.fillPolygon(plumeQuad)
end

local WING_ANGLES = { -0.95, -0.56, -0.18, 0.22 }
local WING_LENGTHS = { 29.0, 26.5, 21.5, 15.0 }
local WING_WIDTHS = { 4.2, 4.0, 3.4, 2.7 }

-- Layered Phoenix flame wings unfurling behind Ignis during Julgamento Solar (local hero space)
function M.drawPhoenixWings(age, totalDuration, bob, tFrame)
  local total = totalDuration or M.CFG.totalDuration
  if age < 0 or age >= total then return end
  bob = bob or 0
  tFrame = tFrame or 0

  local openP
  local alphaMul = 1.0
  if age < M.CFG.ignitionFrames then
    local p = age / M.CFG.ignitionFrames
    local e = 1 - (1 - p) ^ 3
    openP = e * 1.10 - (p > 0.72 and ((p - 0.72) / 0.28) * 0.10 or 0)
    alphaMul = math_min(1, p * 2.2)
  elseif age > total - M.CFG.fadeFrames then
    local f = math_max(0, (total - age) / M.CFG.fadeFrames)
    openP = 0.85 + f * 0.15
    alphaMul = f
  else
    openP = 1.0 + math_sin(tFrame * 0.22) * 0.055
  end

  local flap = math_sin(tFrame * 0.24) * 0.065
  vg.push()
  vg.translate(-1.5, -2.5 + bob)
  vg.mulAlpha(alphaMul)

  for sideIdx = 1, 2 do
    local side = (sideIdx == 1) and -1 or 1
    local sx = (side == -1) and 1.12 or 0.90
    local ox = side * 2.8
    local oy = 0

    for pIdx = 1, 4 do
      local baseAng = WING_ANGLES[pIdx] + flap * (1 + (pIdx - 1) * 0.15)
      local ang = (side == 1) and baseAng or (math_pi - baseAng)
      local len = WING_LENGTHS[pIdx] * openP * sx
      local hw = WING_WIDTHS[pIdx] * (0.6 + openP * 0.4)

      drawFlamePlume(ox, oy, ang, len, hw * 1.15, 143/255, 17/255, 30/255, 0.78)
      drawFlamePlume(ox, oy, ang, len * 0.86, hw * 0.88, 230/255, 92/255, 30/255, 0.88)
      drawFlamePlume(ox, oy, ang, len * 0.68, hw * 0.56, 245/255, 188/255, 56/255, 0.94)
      drawFlamePlume(ox, oy, ang, len * 0.44, hw * 0.25, 1.0, 245/255, 204/255, 0.96)
    end

    -- Subtle diamond ash sparks drifting off wingtips
    for e = 0, 2 do
      local ep = ((tFrame * 0.45 + e * 7 + sideIdx * 5) % 24) / 24
      local refAng = (side == 1) and WING_ANGLES[e + 1] or (math_pi - WING_ANGLES[e + 1])
      local dist = (WING_LENGTHS[e + 1] * 0.78 + ep * 9.0) * openP * sx
      local ex = ox + math_cos(refAng) * dist
      local ey = oy + math_sin(refAng) * dist - ep * 6.0
      local sAlpha = math_sin(ep * math_pi) * 0.9
      if e == 0 then
        vg.setFillColor(1.0, 243/255, 196/255, sAlpha)
      else
        vg.setFillColor(1.0, 174/255, 66/255, sAlpha)
      end
      vg.beginPath()
      vg.moveTo(ex, ey - 1.1); vg.lineTo(ex + 0.65, ey); vg.lineTo(ex, ey + 1.1); vg.lineTo(ex - 0.65, ey)
      vg.closePath()
      vg.fill()
    end
  end
  vg.pop()
end

-- Continuous Solar Plasma Beam (world or preview space, zero per-frame allocations)
function M.drawSolarBeam(originX, originY, angle, length, halfWidth, openScale, tFrame, isEvolved)
  if openScale <= 0.02 or length <= 4 then return end
  tFrame = tFrame or 0
  local wScale = math_max(0.05, math_min(1.25, openScale))
  local hw = halfWidth * wScale
  local segs = 5
  local segLen = length / segs

  vg.push()
  vg.translate(originX, originY)
  vg.rotate(angle)

  -- Muzzle back-bloom
  vg.setFillColor(isEvolved and "#ff4d2e44" or "#ff7a2240")
  vg.fillEllipse(2, 0, hw * 1.15, hw * 1.38, 0, 18)

  -- Layer 1: Outer thermal corona (segmented convex quads with sinusoidal shimmer)
  for s = 0, segs - 1 do
    local x0 = s * segLen
    local x1 = x0 + segLen + 1
    local f0 = s / segs
    local f1 = (s + 1) / segs
    local tip0 = (f0 > 0.88) and (1 - (f0 - 0.88) / 0.12 * 0.45) or 1.0
    local tip1 = (f1 > 0.88) and (1 - (f1 - 0.88) / 0.12 * 0.45) or 1.0
    local w0 = hw * (1.16 + math_sin(tFrame * 0.55 - s * 1.1) * 0.10) * tip0
    local w1 = hw * (1.16 + math_sin(tFrame * 0.55 - (s + 1) * 1.1) * 0.10) * tip1

    beamQuad[1][1], beamQuad[1][2] = x0, -w0
    beamQuad[2][1], beamQuad[2][2] = x1, -w1
    beamQuad[3][1], beamQuad[3][2] = x1, w1
    beamQuad[4][1], beamQuad[4][2] = x0, w0
    vg.setFillColor(isEvolved and 214/255 or 230/255, isEvolved and 48/255 or 92/255, isEvolved and 49/255 or 30/255, 0.36)
    vg.fillPolygon(beamQuad)

    -- Layer 2: Molten solar plasma mantle
    local m0 = hw * (0.68 + math_sin(tFrame * 0.65 - s * 1.4) * 0.08) * tip0
    local m1 = hw * (0.68 + math_sin(tFrame * 0.65 - (s + 1) * 1.4) * 0.08) * tip1
    beamQuad[1][2], beamQuad[2][2], beamQuad[3][2], beamQuad[4][2] = -m0, -m1, m1, m0
    vg.setFillColor(isEvolved and 255/255 or 243/255, isEvolved and 122/255 or 156/255, isEvolved and 51/255 or 18/255, 0.82)
    vg.fillPolygon(beamQuad)

    -- Layer 3: Incandescent white-gold fusion core
    local c0 = hw * (0.31 + math_sin(tFrame * 0.8 - s * 1.8) * 0.04) * tip0
    local c1 = hw * (0.31 + math_sin(tFrame * 0.8 - (s + 1) * 1.8) * 0.04) * tip1
    beamQuad[1][2], beamQuad[2][2], beamQuad[3][2], beamQuad[4][2] = -c0, -c1, c1, c0
    vg.setFillColor(1, 244/255, 196/255, 0.94)
    vg.fillPolygon(beamQuad)

    local i0 = hw * 0.14 * tip0
    local i1 = hw * 0.14 * tip1
    beamQuad[1][2], beamQuad[2][2], beamQuad[3][2], beamQuad[4][2] = -i0, -i1, i1, i0
    vg.setFillColor(1, 1, 1, 0.98)
    vg.fillPolygon(beamQuad)
  end

  -- Rounded radiant tip flare
  vg.setFillColor(1, 159/255, 67/255, 0.55)
  vg.fillEllipse(length, 0, hw * 0.72, hw * 0.62, 0, 14)
  vg.setFillColor(1, 1, 232/255, 0.9)
  vg.fillEllipse(length - 2, 0, hw * 0.35, hw * 0.28, 0, 12)

  -- Layer 4: Solar Ignition Seal at muzzle + 5 sliding elliptical shock rings + streaking sparks
  vg.setFillColor("#fff6d4")
  vg.fillEllipse(4, 0, hw * 0.52, hw * 0.72, 0, 14)
  vg.setStrokeColor(1, 235/255, 150/255, 0.92)
  vg.setLineWidth(math_max(1.2, hw * 0.09))
  vg.strokeEllipse(2, 0, hw * 0.38, hw * 1.15, 0, 20)
  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(math_max(0.8, hw * 0.05))
  vg.strokeEllipse(2, 0, hw * 0.22, hw * 0.85, 0, 18)

  -- 4 rotating cross-rays at muzzle
  local rayRot = tFrame * 0.14
  vg.setStrokeColor(1, 245/255, 200/255, 0.85)
  vg.setLineWidth(math_max(0.9, hw * 0.06))
  vg.beginPath()
  for r = 0, 3 do
    local ra = rayRot + r * (math_pi * 0.5)
    local r0 = hw * 0.35
    local r1 = hw * 1.25
    vg.moveTo(2 + math_cos(ra) * r0 * 0.35, math_sin(ra) * r0)
    vg.lineTo(2 + math_cos(ra) * r1 * 0.35, math_sin(ra) * r1)
  end
  vg.stroke()

  local ringTravel = math_max(20, length - 30)
  for k = 0, 4 do
    local dist = (tFrame * 14 + k * (ringTravel / 5)) % ringTravel
    local rx = 12 + dist
    local prog = dist / ringTravel
    local ringFade = math_sin((1 - prog * 0.7) * math_pi * 0.5) * (1 - prog * 0.45)
    vg.setStrokeColor(1, 232/255, 148/255, ringFade * 0.85)
    vg.setLineWidth(math_max(1.0, hw * 0.085 * (1 - prog * 0.3)))
    vg.strokeEllipse(rx, 0, hw * 0.26, hw * (0.95 + prog * 0.28), 0, 18)
  end

  -- 6 streaking bright diamond sparks along beam flanks
  for k = 0, 5 do
    local sp = ((tFrame * 0.065 + k * 0.17) % 1)
    local sx = 10 + sp * (length - 18)
    local side = (k % 2 == 0) and 1 or -1
    local sy = side * hw * (0.55 + (k % 3) * 0.24) + math_sin(tFrame * 0.3 + k * 2.1) * (hw * 0.14)
    local sFade = math_sin(sp * math_pi)
    vg.setFillColor(1, 248/255, 210/255, sFade * 0.92)
    vg.beginPath()
    vg.moveTo(sx + hw * 0.28, sy)
    vg.lineTo(sx, sy + hw * 0.10)
    vg.lineTo(sx - hw * 0.22, sy)
    vg.lineTo(sx, sy - hw * 0.10)
    vg.closePath()
    vg.fill()
  end

  vg.pop()
end

function M.drawActiveSolarBeam(player, tFrame)
  if not player or (player.ignisBeamTimer or 0) <= 0 then return end
  local maxT = player.ignisBeamMax or M.CFG.totalDuration
  local age = maxT - player.ignisBeamTimer
  local ang = player.ignisBeamAngle or 0
  local sc = player.scale or 1
  local ox = player.x + math_cos(ang) * 16 * sc
  local oy = player.y - 16 * sc + math_sin(ang) * 12 * sc

  if age < M.CFG.ignitionFrames then
    local p = age / M.CFG.ignitionFrames
    local r = (10 + p * 18) * (1 - (p > 0.78 and (p - 0.78) / 0.22 * 0.35 or 0))
    vg.push()
    vg.translate(ox, oy)
    vg.setFillColor(1, 130/255, 40/255, 0.35 + p * 0.3)
    vg.fillCircle(0, 0, r * 1.35, 16)
    vg.setFillColor(1, 224/255, 110/255, 0.85)
    vg.fillCircle(0, 0, r * 0.65, 14)
    vg.setFillColor("#ffffff")
    vg.fillCircle(0, 0, r * 0.30, 10)
    vg.setStrokeColor(1, 240/255, 175/255, 0.8)
    vg.setLineWidth(1.4)
    vg.strokeCircle(0, 0, r * (1.8 - p * 0.9), 20)
    vg.pop()
    return
  end

  local fireAge = age - M.CFG.ignitionFrames
  local openScale = 1.0
  if fireAge < 5 then
    local fp = fireAge / 5
    openScale = 0.2 + fp * 0.95
  elseif age > maxT - M.CFG.fadeFrames then
    openScale = math_max(0, (maxT - age) / M.CFG.fadeFrames)
  end
  M.drawSolarBeam(ox, oy, ang, M.CFG.beamLength, M.CFG.beamHalfWidth, openScale, tFrame, not not player.evolvedStaff)
end

return M
