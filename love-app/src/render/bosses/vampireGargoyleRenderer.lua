-- Exclusive Boss 1 Summon: VAMPIRE_GARGOYLE (Gárgula Vampírica)
-- High-detail procedural GPU vector renderer with 5 distinct visual skins,
-- custom aerial swoop corridor telegraph, claw streaks, shard charge orb & hitflash.

local vg = require("src.render.vg")

local M = {}

local sin = math.sin
local cos = math.cos
local max = math.max
local min = math.min
local PI = math.pi
local TAU = PI * 2

-- 5 distinct carved-gargoyle skins cycled by Boss 1 below 50% HP
M.SKINS = {
  [1] = {
    name = "Sentinela de Obsidiana",
    stone = "#232735", shade = "#131620", trim = "#6b7591",
    wing = "#b32432", vein = "#ff4757", eye = "#ff1744",
    hornStyle = "swept", crestStyle = "diamond",
  },
  [2] = {
    name = "Gárgula de Mármore Manchado",
    stone = "#6f788a", shade = "#3f4656", trim = "#d8c07a",
    wing = "#7d1636", vein = "#ff6b81", eye = "#ff9f43",
    hornStyle = "crown3", crestStyle = "veins",
  },
  [3] = {
    name = "Áspide de Bronze Oxidado",
    stone = "#385752", shade = "#1f3330", trim = "#84b5ad",
    wing = "#c0392b", vein = "#ff7f50", eye = "#ff6348",
    hornStyle = "twisted", crestStyle = "spikes",
  },
  [4] = {
    name = "Quimera de Basalto Rubro",
    stone = "#2e242a", shade = "#181216", trim = "#ff1744",
    wing = "#8f0f26", vein = "#ff3864", eye = "#ff0055",
    hornStyle = "ram", crestStyle = "magma",
  },
  [5] = {
    name = "Serafim de Pedra Pálida",
    stone = "#4c586e", shade = "#283142", trim = "#c084fc",
    wing = "#8e2468", vein = "#f368e0", eye = "#ff9ff3",
    hornStyle = "halo", crestStyle = "serif",
  },
}

local function drawHorns(skin, hy)
  local style = skin.hornStyle
  vg.setStrokeColor("#0b0d14")
  vg.setLineWidth(1.0)
  if style == "swept" then
    for s = -1, 1, 2 do
      vg.setFillColor(skin.shade)
      vg.beginPath()
      vg.moveTo(s * 5, hy - 6)
      vg.quadraticCurveTo(s * 11, hy - 14, s * 16, hy - 10)
      vg.lineTo(s * 9, hy - 3)
      vg.closePath()
      vg.fill(); vg.stroke()
    end
  elseif style == "crown3" then
    local pts = { { -6, -6, -10, -16, -2, -7 }, { -2.2, -7, 0, -19, 2.2, -7 }, { 2, -7, 10, -16, 6, -6 } }
    for i = 1, 3 do
      local p = pts[i]
      vg.setFillColor(i == 2 and skin.trim or skin.shade)
      vg.beginPath()
      vg.moveTo(p[1], hy + p[2]); vg.lineTo(p[3], hy + p[4]); vg.lineTo(p[5], hy + p[6]); vg.closePath()
      vg.fill(); vg.stroke()
    end
  elseif style == "twisted" then
    for s = -1, 1, 2 do
      vg.setFillColor(skin.trim)
      vg.beginPath()
      vg.moveTo(s * 4, hy - 6)
      vg.quadraticCurveTo(s * 14, hy - 11, s * 10, hy - 19)
      vg.quadraticCurveTo(s * 7, hy - 12, s * 1.5, hy - 6)
      vg.closePath()
      vg.fill(); vg.stroke()
    end
  elseif style == "ram" then
    for s = -1, 1, 2 do
      vg.setFillColor(skin.shade)
      vg.beginPath()
      vg.moveTo(s * 5, hy - 6)
      vg.quadraticCurveTo(s * 15, hy - 15, s * 17, hy - 1)
      vg.quadraticCurveTo(s * 12, hy + 5, s * 9, hy - 1)
      vg.quadraticCurveTo(s * 11, hy - 8, s * 4.5, hy - 3)
      vg.closePath()
      vg.fill(); vg.stroke()
    end
  else -- "halo"
    vg.setStrokeColor(skin.trim)
    vg.setLineWidth(1.5)
    vg.strokeEllipse(0, hy - 12, 10.5, 3.0, 0, 18)
    for s = -1, 1, 2 do
      vg.setFillColor(skin.trim)
      vg.beginPath()
      vg.moveTo(s * 5.5, hy - 6); vg.lineTo(s * 8.5, hy - 15); vg.lineTo(s * 2.5, hy - 7); vg.closePath()
      vg.fill()
    end
  end
end

local function drawChestCrest(skin, torsoY, fc)
  local pulse = sin(fc * 0.16) * 0.5 + 0.5
  local st = skin.crestStyle
  if st == "diamond" then
    vg.setFillColor(skin.eye)
    vg.beginPath()
    vg.moveTo(0, torsoY - 5); vg.lineTo(4, torsoY); vg.lineTo(0, torsoY + 6); vg.lineTo(-4, torsoY); vg.closePath()
    vg.fill()
    vg.setStrokeColor(skin.trim); vg.setLineWidth(0.9); vg.stroke()
  elseif st == "veins" then
    vg.setStrokeColor(skin.vein); vg.setLineWidth(1.1)
    vg.beginPath()
    vg.moveTo(-6, torsoY - 4); vg.lineTo(0, torsoY + 1); vg.lineTo(6, torsoY - 4)
    vg.moveTo(0, torsoY + 1); vg.lineTo(-4, torsoY + 7)
    vg.moveTo(0, torsoY + 1); vg.lineTo(4, torsoY + 7)
    vg.stroke()
  elseif st == "spikes" then
    vg.setFillColor(skin.trim)
    for i = -1, 1 do
      local ox = i * 4.5
      vg.beginPath()
      vg.moveTo(ox - 1.6, torsoY - 1); vg.lineTo(ox, torsoY + 6); vg.lineTo(ox + 1.6, torsoY - 1); vg.closePath()
      vg.fill()
    end
  elseif st == "magma" then
    vg.setStrokeColor(skin.eye); vg.setLineWidth(1.3 + pulse * 0.5)
    vg.beginPath()
    vg.moveTo(-7, torsoY - 5); vg.lineTo(-1, torsoY); vg.lineTo(7, torsoY - 4)
    vg.moveTo(-1, torsoY); vg.lineTo(1, torsoY + 7)
    vg.stroke()
  else -- "serif"
    vg.setStrokeColor(skin.trim); vg.setLineWidth(1.2)
    vg.strokeCircle(0, torsoY, 4.2, 12)
    vg.setFillColor(skin.eye)
    vg.fillCircle(0, torsoY, 1.8 + pulse * 0.5, 8)
  end
end

local function drawWing(skin, side, flap, span)
  vg.push()
  vg.scale(side, 1)
  local ex = -16 * span
  local ey = -11 * span + flap * 0.9
  local t1x, t1y = -31 * span, -16 * span + flap * 1.25
  local t2x, t2y = -28 * span, -1 * span + flap * 0.95
  local t3x, t3y = -20 * span, 11 * span + flap * 0.55

  -- Crimson wing membrane
  vg.setFillColor(skin.wing)
  vg.beginPath()
  vg.moveTo(-6, -3)
  vg.lineTo(ex, ey)
  vg.lineTo(t1x, t1y)
  vg.quadraticCurveTo(t1x + 5, (t1y + t2y) * 0.5, t2x, t2y)
  vg.quadraticCurveTo(t2x + 5, (t2y + t3y) * 0.5, t3x, t3y)
  vg.quadraticCurveTo(t3x + 6, t3y - 2, -6, 6)
  vg.closePath()
  vg.fill()

  -- Glowing veins
  vg.setStrokeColor(skin.vein)
  vg.setLineWidth(1.0)
  vg.beginPath()
  vg.moveTo(ex, ey); vg.lineTo(t1x, t1y)
  vg.moveTo(ex, ey); vg.lineTo(t2x, t2y)
  vg.moveTo(ex * 0.65, ey * 0.65); vg.lineTo(t3x, t3y)
  vg.stroke()

  -- Sculpted stone wing-bone edge
  vg.setStrokeColor(skin.stone)
  vg.setLineWidth(2.6)
  vg.beginPath()
  vg.moveTo(-6, -3); vg.lineTo(ex, ey); vg.lineTo(t1x, t1y)
  vg.stroke()
  vg.setStrokeColor("#0b0d14")
  vg.setLineWidth(0.9)
  vg.stroke()

  -- Wing-tip claw spike
  vg.setFillColor(skin.trim)
  vg.beginPath()
  vg.moveTo(ex - 1, ey - 1); vg.lineTo(ex - 4, ey - 7); vg.lineTo(ex + 3, ey - 2); vg.closePath()
  vg.fill()
  vg.pop()
end

local function drawGargoyleBody(skin, fc, seed, flap, span, eyeAlpha, hitFlashAlpha)
  local ea = eyeAlpha or 1.0
  local sd = seed or 0

  -- Whipping spined stone tail
  local tailSway = sin(fc * 0.20 + sd) * 5
  vg.setStrokeColor(skin.shade)
  vg.setLineWidth(3.2)
  vg.beginPath()
  vg.moveTo(-4, 10)
  vg.quadraticCurveTo(-13, 19 + tailSway * 0.4, -20, 14 + tailSway)
  vg.stroke()
  vg.setFillColor(skin.trim)
  vg.beginPath()
  vg.moveTo(-20, 14 + tailSway); vg.lineTo(-26, 10 + tailSway); vg.lineTo(-22, 19 + tailSway); vg.closePath()
  vg.fill()

  -- Twin articulated bat wings
  drawWing(skin, -1, flap, span)
  drawWing(skin, 1, flap, span)

  -- Tucked stone talons
  vg.setFillColor(skin.shade)
  for s = -1, 1, 2 do
    vg.beginPath()
    vg.moveTo(s * 5, 11); vg.lineTo(s * 9, 18); vg.lineTo(s * 4, 16); vg.closePath()
    vg.fill()
  end

  -- Sculpted stone torso
  vg.setFillColor(skin.stone)
  vg.beginPath()
  vg.moveTo(-10, -7); vg.lineTo(10, -7); vg.lineTo(12, 2); vg.lineTo(6, 12); vg.lineTo(-6, 12); vg.lineTo(-12, 2); vg.closePath()
  vg.fill()
  vg.setStrokeColor("#0b0d14")
  vg.setLineWidth(1.4)
  vg.stroke()

  -- Skin-specific chest crest
  drawChestCrest(skin, 2, fc)

  -- Broad carved shoulders & clawed forearms
  for s = -1, 1, 2 do
    vg.setFillColor(skin.shade)
    vg.beginPath()
    vg.moveTo(s * 9, -8); vg.lineTo(s * 16, -4); vg.lineTo(s * 14, 5); vg.lineTo(s * 8, 2); vg.closePath()
    vg.fill()
    vg.setStrokeColor(skin.trim)
    vg.setLineWidth(0.9)
    vg.stroke()
    -- Claws
    vg.setStrokeColor(skin.vein)
    vg.setLineWidth(1.3)
    vg.beginPath()
    vg.moveTo(s * 14, 5); vg.lineTo(s * 18, 10)
    vg.moveTo(s * 11, 5); vg.lineTo(s * 14, 11)
    vg.stroke()
  end

  -- Horned carved gargoyle head
  local hy = -12
  drawHorns(skin, hy)
  vg.setFillColor(skin.stone)
  vg.beginPath()
  vg.moveTo(0, hy - 7); vg.lineTo(8, hy - 2); vg.lineTo(6.5, hy + 5); vg.lineTo(0, hy + 7.5); vg.lineTo(-6.5, hy + 5); vg.lineTo(-8, hy - 2); vg.closePath()
  vg.fill()
  vg.setStrokeColor("#0b0d14")
  vg.setLineWidth(1.2)
  vg.stroke()

  -- Glowing eye slits (fade out on death)
  if ea > 0.02 then
    vg.push()
    vg.mulAlpha(ea)
    vg.setFillColor(skin.eye)
    vg.fillEllipse(-3.2, hy - 0.5, 2.3, 1.3, 0.25, 8)
    vg.fillEllipse(3.2, hy - 0.5, 2.3, 1.3, -0.25, 8)
    vg.setFillColor(1, 1, 1, 0.9)
    vg.fillRect(-3.0, hy - 1.0, 1.0, 0.9)
    vg.fillRect(2.4, hy - 1.0, 1.0, 0.9)
    vg.pop()
  end

  -- Bright white hit-flash silhouette overlay
  if hitFlashAlpha and hitFlashAlpha > 0.01 then
    vg.setFillColor(1, 1, 1, hitFlashAlpha)
    vg.fillEllipse(0, -1, 16, 17, 0, 16)
  end
end

function M.draw(e, frameCount, alpha)
  if not e or e.dead then return end
  local fc = frameCount or 0
  local aMul = alpha or 1.0
  local variant = ((tonumber(e.gargoyleVariant) or 1) - 1) % 5 + 1
  local skin = M.SKINS[variant]
  local elevZ = e.elevZ or 18
  local st = e.gargoyleState or "ORBIT"
  local emerge = (e.emergeTimer or 0)
  local emDur = max(1, e.emergeDuration or 42)
  local emP = (emerge > 0) and (1 - emerge / emDur) or 1
  local scale = (emerge > 0) and (0.38 + 0.62 * emP) or 1.0

  vg.push()
  vg.mulAlpha(aMul)

  -- 1. Ground telegraphs & streaks (world space, NOT elevated)
  if st == "SWOOP_WINDUP" then
    local ang = e.swoopAngle or e.aimAngle or 0
    local wMax = max(1, e.swoopWindupMax or 34)
    local p = min(1, max(0, 1 - (e.gargoyleTimer or 0) / wMax))
    local len = 165
    local halfW = 11
    vg.push()
    vg.translate(e.x, e.y)
    vg.rotate(ang)
    -- Sleek crimson swoop corridor (NOT red melee cone)
    vg.setFillColor(255 / 255, 23 / 255, 68 / 255, 0.14)
    vg.fillRect(0, -halfW, len, halfW * 2)
    vg.setFillColor(255 / 255, 23 / 255, 68 / 255, 0.25 + p * 0.35)
    vg.fillRect(0, -halfW, len * p, halfW * 2)
    vg.setStrokeColor(255 / 255, 71 / 255, 87 / 255, 0.85)
    vg.setLineWidth(1.3)
    vg.strokeRect(0, -halfW, len, halfW * 2)
    -- Sharp tip chevron
    vg.beginPath()
    vg.moveTo(len - 10, -halfW - 4); vg.lineTo(len + 6, 0); vg.lineTo(len - 10, halfW + 4)
    vg.stroke()
    vg.pop()
  elseif st == "SWOOP_DASH" then
    local ang = e.swoopAngle or e.aimAngle or 0
    vg.push()
    vg.translate(e.x, e.y - elevZ * 0.7)
    vg.rotate(ang)
    vg.setStrokeColor(1, 23 / 255, 68 / 255, 0.72)
    vg.setLineWidth(2.6)
    vg.beginPath()
    vg.moveTo(-48, -9); vg.lineTo(-4, -5)
    vg.moveTo(-54, 0);  vg.lineTo(0, 0)
    vg.moveTo(-48, 9);  vg.lineTo(-4, 5)
    vg.stroke()
    vg.setStrokeColor(1, 1, 1, 0.8)
    vg.setLineWidth(1.1)
    vg.beginPath()
    vg.moveTo(-30, -7); vg.lineTo(-2, -4)
    vg.moveTo(-30, 7);  vg.lineTo(-2, 4)
    vg.stroke()
    vg.pop()
  end

  if emerge > 0 then
    vg.setStrokeColor(1, 23 / 255, 68 / 255, (1 - emP) * 0.85)
    vg.setLineWidth(2.0)
    vg.strokeEllipse(e.x, e.y + 4, 24 + emP * 14, 12 + emP * 6, 0, 20)
  end

  -- 2. Elevated body transform
  local facing = e.facing or 1
  local bob = sin(fc * 0.14 + (e.seed or 0)) * 2.5
  local flapFreq = (st == "SWOOP_WINDUP" or st == "SWOOP_DASH") and 0.44 or 0.24
  local flap = sin(fc * flapFreq + (e.seed or 0)) * ((st == "SWOOP_DASH") and 8 or 11)
  local span = (st == "SWOOP_WINDUP") and 1.15 or ((st == "SWOOP_DASH") and 0.82 or 1.0)
  local tilt = (st == "SWOOP_DASH") and 0.26 or ((st == "SWOOP_WINDUP") and -0.18 or 0)

  vg.push()
  vg.translate(e.x, e.y - elevZ + bob)
  vg.scale(facing * scale, scale)
  if tilt ~= 0 then vg.rotate(tilt) end

  drawGargoyleBody(skin, fc, e.seed or 0, flap, span, 1.0, 0)

  -- Blood Shard Charge Orb (SHARD_WINDUP)
  if st == "SHARD_WINDUP" then
    local wMax = max(1, e.shardWindupMax or 28)
    local p = min(1, max(0, 1 - (e.gargoyleTimer or 0) / wMax))
    local orbR = 3.5 + p * 5.0
    vg.setFillColor(1, 23 / 255, 68 / 255, 0.45 + p * 0.4)
    vg.fillCircle(0, 2, orbR * 1.5, 14)
    vg.setFillColor(1, 1, 1, 0.95)
    vg.fillCircle(0, 2, orbR * 0.55, 10)
    for k = 0, 2 do
      local ka = fc * 0.18 + k * (TAU / 3)
      local d = (1 - p * 0.6) * 14
      vg.setFillColor(skin.vein)
      vg.fillCircle(cos(ka) * d, 2 + sin(ka) * d * 0.65, 1.6, 6)
    end
  end

  -- Bright white hit-flash silhouette overlay
  if (e.hitFlash or 0) > 0 then
    vg.setFillColor(1, 1, 1, 0.62)
    vg.fillEllipse(0, -1, 16, 17, 0, 16)
  end

  vg.pop()
  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

-- Procedural crumbling stone death animation using vg ONLY (matches 5 carved-stone skins).
local DEATH_CHIPS = {
  { ang = -2.4, dist = 16, w = 5.5, h = 4.0, spin = -2.6, col = "stone" },
  { ang = -1.1, dist = 19, w = 4.5, h = 3.4, spin =  3.1, col = "trim"  },
  { ang = -0.3, dist = 22, w = 6.0, h = 4.2, spin =  2.2, col = "shade" },
  { ang =  0.7, dist = 15, w = 5.0, h = 3.6, spin = -3.4, col = "stone" },
  { ang =  2.3, dist = 18, w = 4.8, h = 3.2, spin =  2.8, col = "shade" },
}

function M.drawDying(de, t, mobAlpha)
  if not de then return end
  local tc = max(0, min(1, t or 0))
  local collapse = max(0, min(1, (tc - 0.14) / 0.64))
  local bodyFade = max(0, 1 - max(0, (tc - 0.75) / 0.25))
  local finalAlpha = bodyFade * (mobAlpha or 1.0)
  if finalAlpha <= 0.005 then return end

  local variant = ((tonumber(de.gargoyleVariant) or 1) - 1) % 5 + 1
  local skin = M.SKINS[variant]
  local jumpFade = max(0, 1 - tc / 0.35)
  local dropY = de.y - (de.deathJumpZ or 0) * jumpFade

  vg.push()
  vg.mulAlpha(finalAlpha)
  vg.translate(de.x, dropY)
  vg.scale(de.facing or 1, 1)
  if de.rot and de.rot ~= 0 then vg.rotate(de.rot) end

  -- Crumble collapse transform (matching enemyDeaths "crumble")
  vg.translate(0, (de.radius or 18) * collapse * 0.65)
  vg.rotate(-collapse * 0.28)
  vg.scale(1 + collapse * 0.15, max(0.16, 1 - collapse * 0.78))

  local flap = -8 + collapse * 15
  local span = max(0.55, 1.0 - collapse * 0.35)
  local eyeAlpha = max(0, 1 - tc * 3.5)
  local flashAlpha = (tc < 0.12) and 0.65 or 0
  drawGargoyleBody(skin, 0, de.seed or 0, flap, span, eyeAlpha, flashAlpha)

  -- Jagged stone fracture cracks & bursting stone chips
  if collapse > 0.12 then
    local crackA = min(1, (collapse - 0.12) / 0.4)
    vg.push()
    vg.mulAlpha(crackA)
    vg.setStrokeColor("#0b0d14")
    vg.setLineWidth(1.5)
    vg.beginPath()
    vg.moveTo(-6, -16); vg.lineTo(-1, -10); vg.lineTo(3, -5); vg.lineTo(-2, 4); vg.lineTo(4, 11)
    vg.moveTo(-10, -2); vg.lineTo(-2, 1); vg.lineTo(8, -4)
    vg.stroke()
    vg.setStrokeColor(skin.vein)
    vg.setLineWidth(0.85)
    vg.beginPath()
    vg.moveTo(-5, -15); vg.lineTo(-1, -10); vg.lineTo(2, -5); vg.lineTo(-2, 4)
    vg.stroke()
    vg.pop()

    for i = 1, #DEATH_CHIPS do
      local ch = DEATH_CHIPS[i]
      local d = collapse * ch.dist
      local cx = cos(ch.ang) * d
      local cy = sin(ch.ang) * d * 0.65 - sin(collapse * PI) * 8 + collapse * collapse * 10
      vg.push()
      vg.translate(cx, cy)
      vg.rotate(collapse * ch.spin)
      vg.setFillColor(skin[ch.col] or skin.stone)
      vg.beginPath()
      vg.moveTo(-ch.w * 0.5, -ch.h * 0.4)
      vg.lineTo(ch.w * 0.45, -ch.h * 0.5)
      vg.lineTo(ch.w * 0.55, ch.h * 0.35)
      vg.lineTo(-ch.w * 0.35, ch.h * 0.5)
      vg.closePath()
      vg.fill()
      vg.setStrokeColor("#0b0d14")
      vg.setLineWidth(0.8)
      vg.stroke()
      vg.pop()
    end
  end

  vg.pop()
  love.graphics.setColor(1, 1, 1, 1)
end

return M
