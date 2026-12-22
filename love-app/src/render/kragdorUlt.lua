-- Kragdor ULT visuals: Ancestral Roar wave, Fury Aura, Enemy Affliction & Roar Pose.
local vg = require("src.render.vg")

local math_cos = math.cos
local math_sin = math.sin
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {
  CFG = {
    duration = 240,
    radius = 220,
    stunDuration = 90,
    vulnerableDuration = 180,
    waveDuration = 48,
    poseDuration = 36
  }
}

function M.getRoarPose(berserkTimer)
  if not (berserkTimer and berserkTimer > 0) then return 0 end
  local age = M.CFG.duration - berserkTimer
  if age < 0 or age >= M.CFG.poseDuration then return 0 end
  local p = age / M.CFG.poseDuration
  if p < 0.22 then return p / 0.22 end
  if p < 0.68 then return 1 end
  return 1 - (p - 0.68) / 0.32
end

local function drawAncestralSeal(x, y, size, alpha)
  vg.push()
  vg.translate(x, y)
  vg.scale(size, size)
  vg.mulAlpha(alpha)
  vg.setLineJoin("round")
  vg.setStrokeColor("#f5c786")
  vg.setFillColor(101/255, 24/255, 24/255, 0.42)
  vg.setLineWidth(0.85)
  vg.beginPath()
  vg.moveTo(-6, -4); vg.lineTo(-12, -11); vg.lineTo(-10, -3)
  vg.lineTo(-6, 0); vg.lineTo(-4, 7); vg.lineTo(0, 11)
  vg.lineTo(4, 7); vg.lineTo(6, 0); vg.lineTo(10, -3)
  vg.lineTo(12, -11); vg.lineTo(6, -4); vg.lineTo(0, -6)
  vg.closePath()
  vg.fill()
  vg.stroke()

  vg.setStrokeColor("#fff0ce")
  vg.setLineWidth(1.25)
  vg.beginPath()
  vg.moveTo(-6, -1); vg.lineTo(-2, 1)
  vg.moveTo(6, -1); vg.lineTo(2, 1)
  vg.moveTo(-3, 4); vg.lineTo(-2, 8)
  vg.moveTo(3, 4); vg.lineTo(2, 8)
  vg.stroke()
  vg.pop()
end

function M.drawRoar(x, y, age, radius)
  radius = radius or M.CFG.radius
  if age < 0 or age >= M.CFG.waveDuration then return end
  local life = age / M.CFG.waveDuration
  vg.push()
  vg.translate(x, y)
  vg.setLineJoin("round")

  for wave = 0, 1 do
    local p = math_max(0, math_min(1, (age - wave * 7) / (M.CFG.waveDuration - 7)))
    if age >= wave * 7 and p < 1 then
      local r = radius * (0.10 + 0.90 * (1 - (1 - p) ^ 2))
      local alpha = ((1 - p) ^ 1.2) * (wave == 1 and 0.5 or 0.85)
      vg.beginPath()
      for i = 0, 64 do
        local a = i / 64 * TAU
        local ripple = math_sin(a * 12 + age * 0.20) * (1 - p) * radius * 0.012
        local px = math_cos(a) * (r + ripple)
        local py = math_sin(a) * (r + ripple)
        if i == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
      end
      vg.closePath()
      vg.setStrokeColor(160/255, 42/255, 32/255, alpha * 0.4)
      vg.setLineWidth(11 * (1 - p) + 2)
      vg.stroke()
      vg.setStrokeColor(1, 207/255, 145/255, alpha)
      vg.setLineWidth(2.2 * (1 - p) + 0.6)
      vg.stroke()
    end
  end

  local expansion = 1 - (1 - life) ^ 3
  for i = 0, 11 do
    local a = i * TAU / 12 + 0.12
    local d = radius * (0.16 + expansion * 0.74)
    vg.push()
    vg.rotate(a)
    vg.setStrokeColor(242/255, 126/255, 76/255, (1 - life) * 0.55)
    vg.setLineWidth(1.4)
    vg.polyline({ { d * 0.55, 0 }, { d * 0.72, -3 }, { d * 0.82, 2 }, { d, 0 } })
    vg.setFillColor(1, 225/255, 173/255, (1 - life) * 0.8)
    vg.fillRect(d, -1.3, 3 + (i % 3), 2.6)
    vg.pop()
  end

  local runeAlpha = math_sin(math_pi * life) * 0.65
  for i = 0, 7 do
    local a = i * TAU / 8
    vg.push()
    vg.translate(math_cos(a) * radius * 0.9, math_sin(a) * radius * 0.9)
    vg.rotate(a + math_pi * 0.5)
    vg.setStrokeColor(248/255, 197/255, 119/255, runeAlpha)
    vg.setLineWidth(1.4)
    vg.beginPath()
    vg.moveTo(0, -5); vg.lineTo(0, 5)
    vg.moveTo(-4, -3); vg.lineTo(0, 0); vg.lineTo(4, -3)
    vg.stroke()
    vg.pop()
  end
  vg.pop()
end

function M.drawFury(timer, tFrame, bob, headroom)
  if not (timer and timer > 0) then return end
  headroom = headroom or math.huge
  local age = M.CFG.duration - timer
  local fade = math_min(1, timer / 30)
  local burst = math_max(0, 1 - age / M.CFG.waveDuration)
  vg.push()
  vg.mulAlpha(fade)

  if burst > 0 then
    local size = 2.0 + (1 - burst) * 0.5
    local y = math_max(-12 - (1 - burst) * 9 + bob, -headroom + size * 11)
    drawAncestralSeal(0, y, size, burst * 0.8)
  end

  vg.setStrokeColor(210/255, 64/255, 44/255, 0.65)
  vg.setLineWidth(1.3)
  vg.strokeEllipse(0, 15 + bob, 21, 6, 0, 32)

  vg.setStrokeColor(1, 201/255, 126/255, 0.85)
  vg.setLineWidth(0.7)
  for i = 0, 2 do
    local a = -tFrame * 0.035 + i * TAU / 3
    vg.beginPath()
    vg.ellipse(0, 15 + bob, 23, 7, 0, a, a + 0.65, false, 12)
    vg.stroke()
  end

  for i = 0, 7 do
    local p = ((age * 0.024 + i / 8) % 1 + 1) % 1
    local side = (i % 2 ~= 0) and 1 or -1
    local x = side * (15 + math_sin(i * 2.4 + p * 3) * 3)
    local y = 12 - p * 40 + bob
    vg.setStrokeColor(1, (115 + p * 90) / 255, 100 / 255, math_sin(p * math_pi) * 0.7)
    vg.setLineWidth(0.8)
    vg.polyline({ { x, y + 4 }, { x - side, y } })
  end
  vg.pop()
end

local ancestralSealSprite = nil

local function getAncestralSealSprite()
  if ancestralSealSprite then return ancestralSealSprite end
  local prevCanvas = love.graphics.getCanvas()
  local off = love.graphics.newCanvas(128, 128, { msaa = 0, dpiscale = 1 })
  off:setFilter("linear", "linear")
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setCanvas(off)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setBlendMode("alpha", "alphamultiply")

  vg.push()
  vg.setIdentity()
  vg.translate(64, 64)
  vg.scale(4, 4)
  drawAncestralSeal(0, 0, 1.0, 1.0)
  vg.pop()

  love.graphics.setCanvas(prevCanvas)
  love.graphics.pop()
  ancestralSealSprite = off
  return off
end

function M.drawAffliction(e, tFrame, ox, oy, alphaMul)
  if not (e.roarMarkTimer and e.roarMarkTimer > 0 and e.isVulnerable and e.vulnerableTimer and e.vulnerableTimer > 0) then return end
  local aMul = alphaMul or 1.0
  local x = ox or 0
  local y = oy or 0
  local lg = love.graphics
  local age = M.CFG.vulnerableDuration - e.roarMarkTimer
  local fade = math_min(1, e.roarMarkTimer / 24, e.vulnerableTimer / 24) * aMul
  local r = (e.radius or 14) + 5

  lg.setLineJoin("miter")
  if age < 22 then
    local p = age / 22
    lg.setColor(1, 220/255, 160/255, (1 - p) * fade)
    lg.setLineWidth(2 * (1 - p) + 0.5)
    local r0 = r + p * 10
    local r1 = r + 6 + p * 18
    for i = 0, 5 do
      local a = i * TAU / 6
      local ca, sa = math_cos(a), math_sin(a)
      lg.line(x + ca * r0, y + sa * r0, x + ca * r1, y + sa * r1)
    end
  end

  lg.setColor(241/255, 113/255, 78/255, (0.65 + math_sin(tFrame * 0.10) * 0.15) * fade)
  lg.setLineWidth(1.6)
  for _, side in ipairs({ -1, 1 }) do
    for i = 0, 2 do
      lg.line(x + side * (r + 1 + i * 2), y - 7 + i * 4, x + side * (r - 2 + i * 2), y - 2 + i * 4)
    end
  end

  local markerY = y - r * 1.35 - ((e.isElite or e.isMiniBoss) and 19 or 9)
  local sa = fade * 0.9
  local sealScale = 0.48 / 4
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(sa, sa, sa, sa)
  lg.draw(getAncestralSealSprite(), x, markerY, 0, sealScale, sealScale, 64, 64)
  lg.setBlendMode("alpha", "alphamultiply")

  if e.stunTimer and e.stunTimer > 0 then
    lg.setColor(1, 218/255, 158/255, 0.7 * fade)
    lg.setLineWidth(0.9)
    lg.ellipse("line", x, markerY, 11, 4, 20)
    lg.setColor(1, 240/255, 203/255, fade)
    for i = 0, 2 do
      local a = tFrame * 0.13 + i * TAU / 3
      lg.rectangle("fill", x + math_cos(a) * 11 - 1, markerY + math_sin(a) * 4 - 1, 2, 2)
    end
  end

  lg.setLineWidth(1)
  lg.setColor(1, 1, 1, 1)
end

return M
