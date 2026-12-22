-- Kael Shadow Phase / Phantom Cloak (ULT) config + world-space & preview cosmetics.
local vg = require("src.render.vg")

local math_sin = math.sin
local math_cos = math.cos
local math_atan2 = math.atan2
local math_sqrt = math.sqrt
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

M.KAEL_ULT = {
  duration = 180,
  entryDuration = 11,
  exitDuration = 16,
  speedMult = 2.0,
  trailSpacing = 18,
  trailLife = 50,
  hitFissureLife = 16
}

local TRAIL_LIFE = M.KAEL_ULT.trailLife
local SPACING = M.KAEL_ULT.trailSpacing
local RIFT_RADIUS = 22

function M.getPhaseProgress(timer, duration)
  duration = duration or M.KAEL_ULT.duration
  if not (timer and timer > 0) then
    return {
      active = false,
      entryProgress = 1,
      exitProgress = 1,
      bodyAlpha = 1.0,
      phaseIntensity = 0,
      isEntering = false,
      isExiting = false
    }
  end

  local age = math_max(0, duration - timer)
  local isEntering = age < M.KAEL_ULT.entryDuration
  local entryProgress = math_min(1, age / M.KAEL_ULT.entryDuration)

  local isExiting = timer < M.KAEL_ULT.exitDuration
  local exitProgress = math_max(0, math_min(1, 1 - timer / M.KAEL_ULT.exitDuration))

  local phaseIntensity = 1.0
  if isEntering then
    phaseIntensity = entryProgress
  elseif isExiting then
    phaseIntensity = math_max(0, timer / M.KAEL_ULT.exitDuration)
  end

  local bodyAlpha = 1.0 - phaseIntensity * 0.52

  return {
    active = true,
    entryProgress = entryProgress,
    exitProgress = exitProgress,
    bodyAlpha = bodyAlpha,
    phaseIntensity = phaseIntensity,
    isEntering = isEntering,
    isExiting = isExiting
  }
end

local trail = {}
for i = 1, 24 do
  trail[i] = { x = 0, y = 0, facing = 1, angle = 0, life = 0, maxLife = TRAIL_LIFE, capeWave = 0 }
end

local ruptures = {}
for i = 1, 6 do
  ruptures[i] = { x = 0, y = 0, facing = 1, isExit = false, life = 0, maxLife = 40 }
end

local hitFissures = {}
for i = 1, 12 do
  hitFissures[i] = { x = 0, y = 0, angle = 0, life = 0, maxLife = M.KAEL_ULT.hitFissureLife }
end

local trailCursor = 1
local ruptureCursor = 1
local hitCursor = 1
local lastX, lastY, carry = 0, 0, 0
local tracking = false

local function addRupture(x, y, facing, isExit)
  local r = ruptures[ruptureCursor]
  ruptureCursor = (ruptureCursor % #ruptures) + 1
  r.x = x
  r.y = y
  r.facing = facing or 1
  r.isExit = isExit or false
  local life = isExit and 28 or 36
  r.life = life
  r.maxLife = life
end

function M.beginKaelPhase(x, y, facing)
  lastX = x
  lastY = y
  carry = 0
  tracking = true
  addRupture(x, y, facing or 1, false)
end

function M.traceKaelPhase(x, y, finished, facing, isMoving)
  if not tracking then return end
  local dx = x - lastX
  local dy = y - lastY
  local distance = math_sqrt(dx * dx + dy * dy)

  if distance > 0.001 and isMoving then
    local angle = math_atan2(dy, dx)
    local offset = SPACING - carry
    local n = 0
    while offset <= distance and n < #trail do
      local echo = trail[trailCursor]
      trailCursor = (trailCursor % #trail) + 1
      echo.x = lastX + dx * offset / distance
      echo.y = lastY + dy * offset / distance
      echo.facing = facing or 1
      echo.angle = angle
      echo.life = TRAIL_LIFE
      echo.maxLife = TRAIL_LIFE
      echo.capeWave = math_sin(offset * 0.15) * 3
      n = n + 1
      offset = offset + SPACING
    end
    carry = (carry + distance) % SPACING
  end

  lastX = x
  lastY = y

  if finished then
    addRupture(x, y, facing or 1, true)
    tracking = false
  end
end

function M.addKaelHitFissure(x, y, angle)
  local hf = hitFissures[hitCursor]
  hitCursor = (hitCursor % #hitFissures) + 1
  hf.x = x
  hf.y = y
  hf.angle = angle or (math.random() * 0.8 - 0.4)
  hf.life = M.KAEL_ULT.hitFissureLife
  hf.maxLife = M.KAEL_ULT.hitFissureLife
end

function M.clearKaelPhaseEffects()
  for i = 1, #trail do trail[i].life = 0 end
  for i = 1, #ruptures do ruptures[i].life = 0 end
  for i = 1, #hitFissures do hitFissures[i].life = 0 end
  trailCursor = 1
  ruptureCursor = 1
  hitCursor = 1
  carry = 0
  tracking = false
end

function M.updateKaelPhaseEffects(dt60)
  for i = 1, #trail do
    local l = trail[i].life - dt60
    trail[i].life = l > 0 and l or 0
  end
  for i = 1, #ruptures do
    local l = ruptures[i].life - dt60
    ruptures[i].life = l > 0 and l or 0
  end
  for i = 1, #hitFissures do
    local l = hitFissures[i].life - dt60
    hitFissures[i].life = l > 0 and l or 0
  end
end

local function isEffectVisible(effect, left, right, top, bottom, margin)
  if effect.life <= 0 then return false end
  if left == nil then return true end
  return not (effect.x + margin < left or effect.x - margin > right or effect.y + margin < top or effect.y - margin > bottom)
end

function M.drawKaelGroundRift(x, y, age, maxLife, scale, isExit)
  scale = scale or 1
  local p = math_max(0, math_min(1, age / maxLife))
  local fade = isExit and (1 - p) or math_min(1, (maxLife - age) / 12)
  local open = isExit and (1 - p) or math_sin(math_min(1, age / 8) * math_pi * 0.5)
  local rx = (RIFT_RADIUS + 4) * open
  local ry = 8 * open
  if rx < 0.5 then return end

  vg.push()
  vg.translate(x, y + 14 * scale)
  vg.scale(scale, scale * 0.42)

  local glow = vg.radialGradient(0, 0, math_min(2, rx * 0.25), 0, 0, rx, {
    { 0.0, "#0a0714ee" },
    { 0.55, "#24143caa" },
    { 0.85, "#7c3aed44" },
    { 1.0, "#00000000" }
  })
  vg.setFillGradient(glow)
  vg.fillEllipse(0, 0, rx, ry, 0)

  local function buildSealCrack()
    vg.beginPath()
    vg.moveTo(-rx * 0.95, 0)
    vg.lineTo(-rx * 0.25, -ry * 0.45)
    vg.lineTo(0, 0)
    vg.lineTo(rx * 0.25, ry * 0.45)
    vg.lineTo(rx * 0.95, 0)
  end

  vg.setStrokeColor("#090710")
  vg.setLineWidth(3.2)
  buildSealCrack()
  vg.stroke()

  vg.setStrokeColor("#a855f7")
  vg.setLineWidth(1.6)
  vg.stroke()

  vg.setStrokeColor("#38bdf8")
  vg.setLineWidth(0.7)
  vg.stroke()

  vg.setStrokeColor({ 192 / 255, 132 / 255, 252 / 255, 0.45 * fade })
  vg.setLineWidth(0.8)
  vg.strokeEllipse(0, 0, rx * 0.75, ry * 0.75, age * 0.03)

  vg.pop()
end

function M.drawKaelPhaseGround(left, right, top, bottom)
  for i = 1, #ruptures do
    local r = ruptures[i]
    if isEffectVisible(r, left, right, top, bottom, 50) then
      M.drawKaelGroundRift(r.x, r.y, r.maxLife - r.life, r.maxLife, 1, r.isExit)
    end
  end

  for i = 1, #trail do
    local echo = trail[i]
    if isEffectVisible(echo, left, right, top, bottom, 35) then
      local fade = math_min(1, echo.life / 25)
      vg.push()
      vg.translate(echo.x, echo.y + 13)
      vg.scale(1, 0.36)
      vg.mulAlpha(fade * 0.35)
      vg.setFillColor("#4a1570")
      vg.fillEllipse(0, 0, 11, 6, echo.angle)
      vg.setStrokeColor("#38bdf8")
      vg.setLineWidth(0.8)
      vg.beginPath()
      vg.moveTo(-6, 0)
      vg.lineTo(6, 0)
      vg.stroke()
      vg.pop()
    end
  end
end

local function drawKaelEchoSilhouette(echo)
  local age = echo.maxLife - echo.life
  local fade = math_min(1, echo.life / 22)

  vg.push()
  vg.translate(echo.x, echo.y)
  vg.scale(echo.facing, 1)
  vg.mulAlpha(fade * 0.65)
  vg.translate(0, -age * 0.08)

  local cW = echo.capeWave or 0
  vg.setFillColor("#0f0c1b")
  vg.beginPath()
  vg.moveTo(-3, -3)
  vg.lineTo(1, -3)
  vg.lineTo(-2, 7)
  vg.lineTo(-5 - cW * 0.3, 17)
  vg.lineTo(-8 - cW * 0.6, 19)
  vg.lineTo(-12 - cW * 0.8, 16)
  vg.lineTo(-14 - cW * 1.0, 11)
  vg.lineTo(-6, -1)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#7c3aed")
  vg.setLineWidth(1.0)
  vg.stroke()

  vg.setFillColor("#171426")
  vg.beginPath()
  vg.moveTo(-5, -4)
  vg.lineTo(4, -4)
  vg.lineTo(3, 5)
  vg.lineTo(-4, 5)
  vg.closePath()
  vg.fill()

  vg.setFillColor("#0c0a14")
  vg.fillRect(-4.5, 6, 3.2, 7)
  vg.fillRect(0.5, 6, 3.2, 7)

  vg.setFillColor("#1f1830")
  vg.beginPath()
  vg.moveTo(-5.5, -4)
  vg.quadraticCurveTo(-7.5, -11, -4.5, -16.5)
  vg.quadraticCurveTo(-1.0, -18.5, 1.8, -17.5)
  vg.quadraticCurveTo(5.2, -16.5, 6.8, -12.5)
  vg.lineTo(4.8, -11.5)
  vg.quadraticCurveTo(5.5, -6.5, 3.8, -3.5)
  vg.closePath()
  vg.fill()
  vg.setStrokeColor("#a855f7")
  vg.setLineWidth(0.9)
  vg.stroke()

  vg.setFillColor("#08060e")
  vg.beginPath()
  vg.moveTo(5.0, -11.5)
  vg.quadraticCurveTo(0.5, -13.5, -1.8, -9.5)
  vg.quadraticCurveTo(-1.0, -5.5, 1.5, -4.5)
  vg.quadraticCurveTo(4.2, -5.0, 4.8, -8.0)
  vg.closePath()
  vg.fill()

  vg.setStrokeColor("#9333ea")
  vg.setLineWidth(1.2)
  vg.beginPath()
  vg.moveTo(-7, -11)
  vg.lineTo(1, 1)
  vg.moveTo(2, -10)
  vg.lineTo(-6, 2)
  vg.stroke()

  vg.setFillColor("#ffffff")
  vg.fillRect(-7.5, -11.5, 1.4, 1.4)
  vg.fillRect(1.5, -10.5, 1.4, 1.4)

  local filamentProg = (age * 0.08) % 1
  vg.setFillColor("#38bdf8")
  vg.fillRect(-4 + math_sin(age * 0.3) * 2, 4 - filamentProg * 18, 1.2, 2.0)
  vg.setFillColor("#f3e8ff")
  vg.fillRect(-8 + math_cos(age * 0.25) * 2, 10 - filamentProg * 14, 1.0, 1.8)

  vg.pop()
end

local function drawKaelRuptureBurst(r)
  local age = r.maxLife - r.life
  local p = age / r.maxLife
  local fade = 1 - p

  vg.push()
  vg.translate(r.x, r.y)
  vg.mulAlpha(fade)

  local radius = 8 + math_sin(p * math_pi * 0.5) * (r.isExit and 32 or 46)
  vg.push()
  vg.scale(1, 0.45)
  vg.setStrokeColor(r.isExit and "rgba(168, 85, 247, 0.8)" or "rgba(56, 189, 248, 0.8)")
  vg.setLineWidth(4 * fade + 1)
  vg.strokeEllipse(0, 0, radius, radius * 0.65, 0)

  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(1.2 * fade)
  vg.strokeEllipse(0, 0, radius * 0.7, radius * 0.45, 0)
  vg.pop()

  local shardCount = r.isExit and 8 or 12
  vg.setStrokeColor("#c084fc")
  vg.setLineWidth(1.2)
  vg.beginPath()
  for i = 0, shardCount - 1 do
    local a = i * (TAU / shardCount) + 0.2
    local dist = 6 + p * 34 * (0.8 + (i % 3) * 0.2)
    local sx = math_cos(a) * dist
    local sy = math_sin(a) * dist * 0.7 - (1 - fade) * 6
    vg.moveTo(sx, sy)
    vg.lineTo(sx - math_cos(a) * 3, sy - math_sin(a) * 2)
  end
  vg.stroke()

  vg.pop()
end

local function drawKaelHitFissure(hf)
  local p = (hf.maxLife - hf.life) / hf.maxLife
  local fade = 1 - p
  local len = 12 * (1 - p * 0.3)

  vg.push()
  vg.translate(hf.x, hf.y)
  vg.rotate(hf.angle)
  vg.mulAlpha(fade)

  vg.setStrokeColor("#ffffff")
  vg.setLineWidth(2.0 * fade + 0.5)
  vg.beginPath()
  vg.moveTo(-len, 0)
  vg.lineTo(len, 0)
  vg.stroke()

  vg.setStrokeColor("#a855f7")
  vg.setLineWidth(4.5 * fade)
  vg.stroke()

  vg.setFillColor("#38bdf8")
  vg.beginPath()
  vg.moveTo(0, -3 * fade)
  vg.lineTo(2 * fade, 0)
  vg.lineTo(0, 3 * fade)
  vg.lineTo(-2 * fade, 0)
  vg.closePath()
  vg.fill()

  vg.pop()
end

function M.drawKaelPhaseAir(left, right, top, bottom)
  for i = 1, #trail do
    local echo = trail[i]
    if isEffectVisible(echo, left, right, top, bottom, 50) then
      drawKaelEchoSilhouette(echo)
    end
  end
  for i = 1, #ruptures do
    local r = ruptures[i]
    if isEffectVisible(r, left, right, top, bottom, 60) then
      drawKaelRuptureBurst(r)
    end
  end
  for i = 1, #hitFissures do
    local hf = hitFissures[i]
    if isEffectVisible(hf, left, right, top, bottom, 30) then
      drawKaelHitFissure(hf)
    end
  end
end

function M.drawKaelPreviewStage(cx, cy, heroScale, previewSkillAge, facing)
  facing = facing or 1
  local duration = M.KAEL_ULT.duration
  local totalCycle = duration + 36
  local age = previewSkillAge % totalCycle
  if age >= duration + 10 then return end

  M.drawKaelGroundRift(cx, cy, age, duration, heroScale * 0.42, age > duration - 16)

  if age < 26 then
    local burstFade = math_max(0, 1 - age / 26)
    vg.push()
    vg.translate(cx, cy)
    vg.scale(heroScale * 0.5, heroScale * 0.25)
    vg.setStrokeColor({ 168 / 255, 85 / 255, 247 / 255, burstFade * 0.8 })
    vg.setLineWidth(3.5)
    vg.beginPath()
    vg.ellipse(0, 10, 18 + age * 1.2, 8 + age * 0.5, 0, 0, TAU)
    vg.stroke()

    vg.setStrokeColor({ 56 / 255, 189 / 255, 248 / 255, burstFade * 0.9 })
    vg.setLineWidth(1.2)
    vg.stroke()
    vg.pop()
  end

  if age >= 10 and age < duration - 10 then
    local echoPulse = math_sin(age * 0.12)
    for e = 1, 2 do
      local eDist = e * 14 * echoPulse * facing
      local eAlpha = 0.28 / e
      vg.push()
      vg.translate(cx - eDist, cy + math_sin(age * 0.15 + e) * 2)
      vg.scale(facing * 0.88, 0.88)
      vg.mulAlpha(eAlpha)
      vg.setFillColor("#171426")
      vg.beginPath()
      vg.moveTo(-3, -3)
      vg.lineTo(-10, 14)
      vg.lineTo(-4, 11)
      vg.lineTo(-6, 16)
      vg.lineTo(4, 12)
      vg.lineTo(3, -3)
      vg.closePath()
      vg.fill()
      vg.setStrokeColor("#c084fc")
      vg.setLineWidth(0.8)
      vg.stroke()
      vg.pop()
    end
  end
end

return M
