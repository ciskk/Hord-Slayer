-- Compact Lower-Center Floating Boss Subtitle with Animated Boss Head Portrait
-- Non-blocking translucent feather strip (zero heavy card box) matching user option A1.
local vg = require("src.render.vg")
local i18n = require("src.core.i18n")
local theme = require("src.ui.theme")
local vectorIcons = require("src.ui.vectorIcons")

local M = {}

local max = math.max
local min = math.min
local sin = math.sin
local cos = math.cos
local floor = math.floor
local PI = math.pi
local TAU = PI * 2

local BOSS_QUOTES = {
  BOSS_1 = {
    name = "Lorde Vampírico",
    color = { 214 / 255, 48 / 255, 49 / 255 },
    quotes = {
      "“A noite tem sede... e vosso sangue saciará meu trono.”",
      "“A NOITE ME PERTENCE! Rastejai sob minhas asas carmesins!”",
      "“O Monólito... já sente vosso cheiro... a terra vos devorará...”",
    }
  },
  BOSS_2 = {
    name = "Ignis Lithos",
    color = { 230 / 255, 126 / 255, 34 / 255 },
    quotes = {
      "“As placas despertam... silêncio para os ossos da terra.”",
      "“A TERRA REIVINDICA VOSSA CARCAÇA! RUAM!”",
      "“As correntes se romperam... Thanatos vos aguarda além do véu...”",
    }
  },
  BOSS_3 = {
    name = "Thanatos, o Ceifador Supremo",
    color = { 0 / 255, 206 / 255, 201 / 255 },
    quotes = {
      "“Todo pulso se aquieta diante de minha foice.”",
      "“A LÂMINA DO DESTINO NÃO CONHECE MISERICÓRDIA!”",
      "“Eu ceifo apenas a carne... o Soberano consumirá vossa própria existência...”",
    }
  },
  BOSS_4 = {
    name = "Soberano do Abismo",
    color = { 162 / 255, 155 / 255, 254 / 255 },
    quotes = {
      "“Estrelas nascem para morrer. O vácuo é a única verdade eterna.”",
      "“TORNAI-VOS PÓ NO HORIZONTE DE EVENTOS!”",
      "“O Vácuo... jamais poderá... ser extinto...”",
    }
  },
}

local MINIBOSS_QUOTES = {
  CHAOS_HERALD = { name = "Arauto do Caos", quote = "“As fendas do caos já cercam vossos passos!”" },
  BLOOD_GARGOYLE = { name = "Gárgula de Sangue", quote = "“Das alturas rubras, mergulho para rasgar vossa armadura!”" },
  HIGH_OCCULTIST = { name = "Grão-Ocultista", quote = "“O círculo se fecha e os sigilos exigem tributo!”" },
  VOID_PRECURSOR = { name = "Precursor do Vazio", quote = "“A gravidade obedecerá somente ao abismo!”" },
}

local EVENT_TAGS = {
  SPAWN    = { tagKey = "match.bark.spawn",  color = { 1.0, 209 / 255, 102 / 255 }, idx = 1, sfx = "boss" },
  ENRAGE   = { tagKey = "match.bark.enrage", color = { 1.0, 71 / 255, 87 / 255 },   idx = 2, sfx = "hit" },
  DEFEAT   = { tagKey = "match.bark.defeat", color = { 162 / 255, 155 / 255, 254 / 255 }, idx = 3, sfx = "chest_rare" },
  MINIBOSS = { tagKey = "match.bark.mini",   color = { 230 / 255, 126 / 255, 34 / 255 },  idx = 1, sfx = "shoot" },
}

function M.clear(world)
  if world then world.activeBark = nil end
end

function M.trigger(world, keyOrBossId, eventType, audioMod)
  if not world then return end
  if world.currentBoss and world.currentBoss.actionState == "DEATH_COLLAPSE" then
    return
  end
  local ev = EVENT_TAGS[eventType or "SPAWN"] or EVENT_TAGS.SPAWN
  local speaker, color, quoteText, bossKey, minibossId

  if eventType == "MINIBOSS" then
    local mb = MINIBOSS_QUOTES[keyOrBossId]
    if not mb then return end
    local i18Name = i18n.t("creatures." .. tostring(keyOrBossId) .. ".name")
    speaker = (i18Name ~= "creatures." .. tostring(keyOrBossId) .. ".name") and i18Name or mb.name
    color = { 230 / 255, 126 / 255, 34 / 255 }
    quoteText = mb.quote
    bossKey = "MINIBOSS"
    minibossId = keyOrBossId
  else
    local key = type(keyOrBossId) == "number" and ("BOSS_" .. tostring(keyOrBossId)) or tostring(keyOrBossId)
    local b = BOSS_QUOTES[key]
    if not b then return end
    local i18Name = i18n.t("creatures." .. key .. ".name")
    speaker = (i18Name ~= "creatures." .. key .. ".name") and i18Name or b.name
    color = b.color
    local qKey = "creatures." .. key .. ".quotes." .. tostring((ev.idx or 1) - 1)
    local i18Quote = i18n.t(qKey)
    quoteText = (i18Quote ~= qKey) and i18Quote or (b.quotes[ev.idx] or b.quotes[1])
    bossKey = key
  end

  world.activeBark = {
    bossKey = bossKey,
    minibossId = minibossId,
    eventType = eventType or "SPAWN",
    speaker = speaker,
    speakerColor = color,
    tagKey = ev.tagKey,
    tag = i18n.t(ev.tagKey),
    tagColor = ev.color,
    quote = quoteText,
    timer = 4.2,
    maxTimer = 4.2,
  }
  if audioMod and audioMod.play and ev.sfx then
    audioMod.play(ev.sfx)
  end
end

function M.update(world, dtSec)
  if not world or not world.activeBark then return end
  if world.currentBoss and world.currentBoss.actionState == "DEATH_COLLAPSE" then
    world.activeBark = nil
    return
  end
  world.activeBark.timer = world.activeBark.timer - (dtSec or 0)
  if world.activeBark.timer <= 0 then
    world.activeBark = nil
  end
end

local function inferBossKey(bark)
  if bark.bossKey then return bark.bossKey end
  local sc = bark.speakerColor
  if sc then
    if sc[1] > 0.78 and sc[2] < 0.28 then return "BOSS_1" end
    if sc[1] > 0.80 and sc[2] >= 0.40 and sc[2] <= 0.60 and sc[3] < 0.30 then return "BOSS_2" end
    if sc[1] < 0.15 and sc[2] > 0.70 and sc[3] > 0.70 then return "BOSS_3" end
    if sc[3] > 0.85 and sc[1] > 0.50 then return "BOSS_4" end
  end
  return "MINIBOSS"
end

-- Reusable horizontal feather gradient descriptors (zero per-frame alloc)
local G_WASH = {
  type = 1, x0 = 0, y0 = 0, x1 = 1, y1 = 0, r0 = 0, r1 = 0,
  stopCount = 4,
  stops = { 0.0, 0.18, 0.82, 1.0, 1.0, 1.0, 1.0, 1.0 },
  colors = {
    { 6 / 255, 8 / 255, 14 / 255, 0.0 },
    { 8 / 255, 10 / 255, 18 / 255, 0.68 },
    { 8 / 255, 10 / 255, 18 / 255, 0.62 },
    { 6 / 255, 8 / 255, 14 / 255, 0.0 },
    { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 },
  },
  stopsId = 0,
}

local G_HAIRLINE = {
  type = 1, x0 = 0, y0 = 0, x1 = 1, y1 = 0, r0 = 0, r1 = 0,
  stopCount = 3,
  stops = { 0.0, 0.42, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0 },
  colors = {
    { 1, 1, 1, 0.0 },
    { 1, 1, 1, 0.30 },
    { 1, 1, 1, 0.0 },
    { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 },
  },
  stopsId = 0,
}

local function drawDiamond(cx, cy, rx, ry)
  vg.beginPath()
  vg.moveTo(cx, cy - ry)
  vg.lineTo(cx + rx, cy)
  vg.lineTo(cx, cy + ry)
  vg.lineTo(cx - rx, cy)
  vg.closePath()
end

-- Live animated boss head portraits with speaking jaw/mouth oscillation
local function drawAnimatedBossHead(bossKey, cx, cy, r, animT, isEnrage, spCol)
  local bob = sin(animT * 3.8) * 1.8
  local speak = (sin(animT * 11.5) * 0.5 + 0.5)
  local pulse = sin(animT * 5.2) * 0.5 + 0.5
  local hy = cy + bob
  local s = r / 20 -- normalize design space around r = 20

  -- Soft atmospheric aura behind portrait (NO heavy solid frame)
  vg.setFillColor(spCol[1], spCol[2], spCol[3], 0.14 + pulse * 0.08)
  vg.fillCircle(cx, hy, r * 1.18, 22)
  vg.setFillColor(spCol[1], spCol[2], spCol[3], isEnrage and 0.28 or 0.18)
  vg.fillCircle(cx, hy, r * 0.86, 20)

  vg.push()
  vg.translate(cx, hy)
  vg.scale(s, s)

  if bossKey == "BOSS_1" then
    -- Lorde Vampírico: swaying platinum hair + pale faceted face + 5-spike crown + animated fangs/mouth
    local hairSway = sin(animT * 4.4) * 2.2
    -- Rear locks
    vg.setFillColor(223 / 255, 228 / 255, 234 / 255, 1)
    vg.beginPath()
    vg.moveTo(-8, -9)
    vg.quadraticCurveTo(-18 + hairSway, -2, -21 + hairSway * 1.2, 14)
    vg.lineTo(-12, 8)
    vg.lineTo(-6, -4)
    vg.closePath()
    vg.fill()

    vg.beginPath()
    vg.moveTo(8, -9)
    vg.quadraticCurveTo(18 - hairSway, -2, 21 - hairSway * 1.2, 14)
    vg.lineTo(12, 8)
    vg.lineTo(6, -4)
    vg.closePath()
    vg.fill()

    -- Pale aristocratic face
    vg.setFillColor(236 / 255, 240 / 255, 241 / 255, 1)
    vg.beginPath()
    vg.moveTo(0, -10)
    vg.lineTo(10, -2)
    vg.lineTo(7, 10)
    vg.lineTo(0, 14)
    vg.lineTo(-7, 10)
    vg.lineTo(-10, -2)
    vg.closePath()
    vg.fill()
    vg.setStrokeColor(47 / 255, 53 / 255, 66 / 255, 0.95)
    vg.setLineWidth(1.2)
    vg.stroke()

    -- Jaw shadow
    vg.setFillColor(47 / 255, 53 / 255, 66 / 255, 0.22)
    vg.beginPath()
    vg.moveTo(-7, 10); vg.lineTo(0, 14); vg.lineTo(7, 10); vg.lineTo(0, 9.5); vg.closePath()
    vg.fill()

    -- Frontal platinum bangs
    vg.setFillColor(245 / 255, 246 / 255, 250 / 255, 1)
    vg.beginPath()
    vg.moveTo(-10, -9); vg.lineTo(3, -3); vg.lineTo(-2, -1); vg.lineTo(-11, -5); vg.closePath()
    vg.fill()
    vg.beginPath()
    vg.moveTo(10, -9); vg.lineTo(-1, -4); vg.lineTo(2, -1.5); vg.lineTo(11, -5.5); vg.closePath()
    vg.fill()

    -- 5-spike imperial gothic crown + pulsing ruby
    local goldR, goldG, goldB = isEnrage and 1 or 241 / 255, isEnrage and 71 / 255 or 196 / 255, isEnrage and 87 / 255 or 15 / 255
    vg.setFillColor(20 / 255, 16 / 255, 22 / 255, 1)
    vg.beginPath()
    vg.moveTo(-10, -9); vg.lineTo(0, -11); vg.lineTo(10, -9); vg.lineTo(8, -6); vg.lineTo(-8, -6); vg.closePath()
    vg.fill()
    vg.setStrokeColor(goldR, goldG, goldB, 1)
    vg.setLineWidth(1.0)
    vg.stroke()

    local spikes = { { -8, 6, -1.5 }, { -4, 9, -0.8 }, { 0, 12.5, 0 }, { 4, 9, 0.8 }, { 8, 6, 1.5 } }
    for i = 1, 5 do
      local sx, sh, sl = spikes[i][1], spikes[i][2], spikes[i][3]
      vg.setFillColor(isEnrage and 90 / 255 or 42 / 255, isEnrage and 10 / 255 or 40 / 255, isEnrage and 24 / 255 or 50 / 255, 1)
      vg.beginPath()
      vg.moveTo(sx - 2, -9); vg.lineTo(sx + sl, -9 - sh); vg.lineTo(sx + 2, -9); vg.closePath()
      vg.fill()
      vg.setStrokeColor(goldR, goldG, goldB, 0.95)
      vg.setLineWidth(0.9)
      vg.stroke()
    end
    vg.setFillColor(1, 23 / 255, 68 / 255, 1)
    vg.fillCircle(0, -8.5, 2.0 + pulse * 0.5, 10)
    vg.setFillColor(1, 1, 1, 0.9)
    vg.fillRect(-0.6, -9.3, 1.1, 1.1)

    -- Glowing crimson eyes + drifting smoke wisps
    local flare = sin(animT * 7.2) * 1.8
    vg.setStrokeColor(1, isEnrage and 0 or 23 / 255, isEnrage and 85 / 255 or 68 / 255, 0.65)
    vg.setLineWidth(1.4)
    vg.beginPath()
    vg.moveTo(-4.5, -0.5); vg.quadraticCurveTo(-11, -5 - flare * 0.4, -15 - flare, -2.5)
    vg.moveTo(4.5, -0.5);  vg.quadraticCurveTo(11, -5 - flare * 0.4, 15 + flare, -2.5)
    vg.stroke()

    vg.setFillColor(1, isEnrage and 0 or 23 / 255, isEnrage and 85 / 255 or 68 / 255, 1)
    vg.fillEllipse(-4.5, -0.5, 2.9, 1.7, 0.18, 10)
    vg.fillEllipse(4.5, -0.5, 2.9, 1.7, -0.18, 10)
    vg.setFillColor(1, 1, 1, 1)
    vg.fillRect(-4.1, -1.3, 1.1, 1.1)
    vg.fillRect(4.3, -1.3, 1.1, 1.1)

    -- Speaking mouth + animated vampire fangs
    local mOpen = 1.4 + speak * (isEnrage and 3.4 or 2.5)
    vg.setFillColor(46 / 255, 6 / 255, 16 / 255, 1)
    vg.fillEllipse(0, 7.6 + mOpen * 0.18, 4.2, mOpen * 0.55, 0, 12)
    vg.setFillColor(1, 1, 1, 1)
    vg.beginPath()
    vg.moveTo(-3.2, 7.1 - mOpen * 0.12); vg.lineTo(-2.1, 9.6 + mOpen * 0.22); vg.lineTo(-1.1, 7.1 - mOpen * 0.12); vg.closePath()
    vg.fill()
    vg.beginPath()
    vg.moveTo(1.1, 7.1 - mOpen * 0.12); vg.lineTo(2.1, 9.6 + mOpen * 0.22); vg.lineTo(3.2, 7.1 - mOpen * 0.12); vg.closePath()
    vg.fill()

  elseif bossKey == "BOSS_2" then
    -- Ignis Lithos: cracked basalt monolith head + breathing magma veins
    vg.setFillColor(38 / 255, 34 / 255, 42 / 255, 1)
    vg.beginPath()
    vg.moveTo(-9, -15); vg.lineTo(9, -15); vg.lineTo(14, -6); vg.lineTo(12, 10)
    vg.lineTo(0, 15); vg.lineTo(-12, 10); vg.lineTo(-14, -6); vg.closePath()
    vg.fill()
    vg.setStrokeColor(230 / 255, 126 / 255, 34 / 255, 0.8 + pulse * 0.2)
    vg.setLineWidth(1.3)
    vg.stroke()

    -- Glowing magma cracks
    vg.setStrokeColor(1, 162 / 255, 42 / 255, 0.72 + speak * 0.28)
    vg.setLineWidth(1.5)
    vg.beginPath()
    vg.moveTo(-8, -12); vg.lineTo(-2, -3); vg.lineTo(7, -10)
    vg.moveTo(-2, -3); vg.lineTo(0, 10)
    vg.moveTo(-10, 4); vg.lineTo(-2, 1); vg.lineTo(10, 5)
    vg.stroke()

    -- Furnace eyes & jaw slit
    vg.setFillColor(1, 224 / 255, 110 / 255, 1)
    vg.fillEllipse(-5.5, -1.5, 3.2, 1.8, 0.22, 10)
    vg.fillEllipse(5.5, -1.5, 3.2, 1.8, -0.22, 10)
    vg.fillRect(-5.5, 6.2, 11, 1.4 + speak * 2.4)

  elseif bossKey == "BOSS_3" then
    -- Thanatos: hooded spectral cowl + skull with articulating jawbone
    vg.setFillColor(16 / 255, 22 / 255, 32 / 255, 1)
    vg.beginPath()
    vg.moveTo(0, -18); vg.lineTo(16, -4); vg.lineTo(14, 14); vg.lineTo(0, 16); vg.lineTo(-14, 14); vg.lineTo(-16, -4); vg.closePath()
    vg.fill()
    vg.setStrokeColor(0, 206 / 255, 201 / 255, 0.78)
    vg.setLineWidth(1.2)
    vg.stroke()

    -- Cranium
    vg.setFillColor(224 / 255, 232 / 255, 235 / 255, 1)
    vg.fillEllipse(0, -2, 8.8, 9.2, 0, 16)
    -- Articulating jawbone
    local jawY = 7.5 + speak * 2.6
    vg.setFillColor(200 / 255, 212 / 255, 218 / 255, 1)
    vg.fillRect(-5.2, jawY, 10.4, 4.2)
    -- Dark sockets + glowing cyan eyes
    vg.setFillColor(10 / 255, 14 / 255, 20 / 255, 1)
    vg.fillEllipse(-3.6, -2.2, 2.7, 2.2, 0, 10)
    vg.fillEllipse(3.6, -2.2, 2.7, 2.2, 0, 10)
    vg.setFillColor(110 / 255, 1, 248 / 255, 0.85 + pulse * 0.15)
    vg.fillCircle(-3.6, -2.2, 1.3 + pulse * 0.3, 8)
    vg.fillCircle(3.6, -2.2, 1.3 + pulse * 0.3, 8)
    vg.setFillColor(10 / 255, 14 / 255, 20 / 255, 1)
    vg.beginPath()
    vg.moveTo(0, 0.8); vg.lineTo(-1.5, 3.6); vg.lineTo(1.5, 3.6); vg.closePath()
    vg.fill()

  elseif bossKey == "BOSS_4" then
    -- Soberano do Abismo: tilted rotating eclipse ring + dark void orb + breathing slit eye
    vg.push()
    vg.rotate(-0.35 + sin(animT * 1.4) * 0.12)
    vg.setStrokeColor(195 / 255, 185 / 255, 1, 0.92)
    vg.setLineWidth(1.5)
    vg.strokeEllipse(0, 0, 17.5, 5.2, 0, 22)
    vg.pop()

    vg.setFillColor(20 / 255, 10 / 255, 38 / 255, 1)
    vg.fillCircle(0, 0, 11.2, 18)
    vg.setStrokeColor(162 / 255, 155 / 255, 254 / 255, 0.95)
    vg.setLineWidth(1.3)
    vg.strokeCircle(0, 0, 11.2, 18)

    local irisH = 6.2 + speak * 2.4
    vg.setFillColor(232 / 255, 67 / 255, 147 / 255, 0.55 + pulse * 0.35)
    drawDiamond(0, 0, 5.6, irisH * 0.72)
    vg.fill()
    vg.setFillColor(245 / 255, 240 / 255, 1, 1)
    drawDiamond(0, 0, 1.8 + pulse * 0.8, irisH)
    vg.fill()

  else
    -- Miniboss: forged skull with glowing amber eyes
    vg.setFillColor(spCol[1], spCol[2], spCol[3], 0.28)
    vg.fillCircle(0, 0, 13 + pulse * 2, 16)
    vectorIcons.drawNavIcon("skull", 0, 0, 22, { 0.98, 0.93, 0.86 }, 1)
    vg.setFillColor(1, 180 / 255, 65 / 255, 0.8 + pulse * 0.2)
    vg.fillCircle(-3.2, -1.5, 1.5, 8)
    vg.fillCircle(3.2, -1.5, 1.5, 8)
  end

  vg.pop()
end

-- Draw compact lower-center translucent floating subtitle + animated boss head (Option A1)
function M.drawBarkBox(bark, viewW, by, isMobile, opts)
  if not bark then return end
  local maxT = max(0.01, bark.maxTimer or 4.2)
  local timer = bark.timer or maxT
  local elapsed = maxT - timer
  local alpha, dy = 1, 0
  if not (opts and opts.static) then
    if elapsed < 0.34 then
      local t = elapsed / 0.34
      local e = 1 - ((1 - t) ^ 3)
      alpha = e
      dy = 10 * (1 - e)
    elseif timer < 0.36 then
      local e = max(0, min(1, timer / 0.36))
      alpha = e
      dy = 8 * (1 - e)
    end
  end
  if alpha <= 0.005 then return end

  local bossKey = inferBossKey(bark)
  local spCol = bark.speakerColor or { 1, 71 / 255, 87 / 255 }
  local tc = bark.tagColor or { 1.0, 209 / 255, 102 / 255 }
  local isEnrage = (bark.eventType == "ENRAGE")
  local animT = (opts and opts.static) and 0.8 or ((love.timer and love.timer.getTime and love.timer.getTime()) or elapsed)

  local headR = isMobile and 17 or 21
  local headGap = isMobile and 10 or 14
  local boxW = min(viewW - 28, isMobile and 340 or 500)
  local sidePad = isMobile and 14 or 22
  local textXOff = sidePad + headR * 2 + headGap
  local textW = max(120, boxW - textXOff - sidePad)

  local speakerText = (bark.speaker or ""):upper()
  local tagText = (bark.tagKey and i18n.t(bark.tagKey) or bark.tag or ""):upper()
  local headerFont = theme.font("cinzel", isMobile and 8.5 or 9.5, 900)
  local tagFont = theme.font("outfit", isMobile and 8.0 or 8.8, 800)
  local headerH = max(headerFont:getHeight(), tagFont:getHeight())

  local quoteFont = theme.font("italic", isMobile and 11.5 or 13, 400)
  local _, wrappedLines = quoteFont:getWrap(bark.quote or "", textW)
  local lineCount = max(1, wrappedLines and #wrappedLines or 1)
  local lineStep = quoteFont:getHeight() * 1.15
  local quoteH = lineCount * lineStep

  local innerH = max(headR * 2, headerH + 3 + quoteH)
  local padV = isMobile and 7 or 8
  local boxH = innerH + padV * 2

  local cx = viewW * 0.5
  local bx = cx - boxW * 0.5
  local topY = by + dy
  local midY = topY + boxH * 0.5
  local headCx = bx + sidePad + headR
  local textX = bx + textXOff
  local textTopY = midY - (headerH + 3 + quoteH) * 0.5

  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)

  -- 1. Soft horizontal translucent feather wash (no heavy box border)
  G_WASH.x0, G_WASH.y0, G_WASH.x1, G_WASH.y1 = bx - 22, midY, bx + boxW + 22, midY
  G_WASH.colors[2][4] = 0.64
  G_WASH.colors[3][4] = 0.56
  vg.setFillGradient(G_WASH)
  vg.fillRect(bx - 22, topY, boxW + 44, boxH)
  vg.setFillGradient(nil)

  -- Whisper-thin top & bottom hairline glow fading cleanly at both sides
  G_HAIRLINE.x0, G_HAIRLINE.y0, G_HAIRLINE.x1, G_HAIRLINE.y1 = bx, topY, bx + boxW, topY
  local hc = G_HAIRLINE.colors[2]
  hc[1], hc[2], hc[3], hc[4] = spCol[1], spCol[2], spCol[3], 0.34
  vg.setFillGradient(G_HAIRLINE)
  vg.fillRect(bx, topY, boxW, 1.0)
  vg.fillRect(bx, topY + boxH - 1.0, boxW, 1.0)
  vg.setFillGradient(nil)

  -- 2. Animated Boss Head portrait on the left
  drawAnimatedBossHead(bossKey, headCx, midY, headR, animT, isEnrage, spCol)

  vg.setLineDash(nil)
  vg.setFillGradient(nil)
  vg.pop()

  -- 3. Compact text pass: small [Name  •  State] line + italic quote
  local lg = love.graphics
  local spTrack = 0.8
  local spW = theme.measureTrackedText(speakerText, headerFont, spTrack)
  local sepText = "  •  "
  local sepW = headerFont:getWidth(sepText)
  local headerY = textTopY
  theme.drawTrackedText(speakerText, textX, headerY + 1, nil, headerFont, { 0, 0, 0, 0.90 * alpha }, "left", spTrack)
  theme.drawTrackedText(speakerText, textX, headerY, nil, headerFont, { spCol[1], spCol[2], spCol[3], alpha }, "left", spTrack)

  local tagX = textX + spW + sepW
  if tagX + tagFont:getWidth(tagText) <= bx + boxW - sidePad + 8 then
    lg.setFont(headerFont)
    lg.setColor(0.75, 0.78, 0.85, 0.55 * alpha)
    lg.print(sepText, textX + spW, headerY)
    theme.drawTrackedText(tagText, tagX, headerY + 1, nil, tagFont, { 0, 0, 0, 0.88 * alpha }, "left", 0.5)
    theme.drawTrackedText(tagText, tagX, headerY, nil, tagFont, { tc[1], tc[2], tc[3], 0.96 * alpha }, "left", 0.5)
  end

  local qy = textTopY + headerH + 3
  local lines = (wrappedLines and #wrappedLines > 0) and wrappedLines or { bark.quote or "" }
  local shCol = { 0, 0, 0, 0.94 * alpha }
  local mnCol = { 245 / 255, 243 / 255, 236 / 255, alpha }
  for i = 1, #lines do
    local ly = qy + (i - 1) * lineStep
    theme.drawTrackedText(lines[i], textX, ly + 1.2, textW, quoteFont, shCol, "left", 0.2)
    theme.drawTrackedText(lines[i], textX, ly, textW, quoteFont, mnCol, "left", 0.2)
  end

  lg.setColor(1, 1, 1, 1)
end

-- Positioned near screen center, slightly below the hero (~68%–72% height)
function M.draw(world, _fonts, viewW, isMobile, viewH)
  if not world or not world.activeBark then return end
  local vh = viewH or (love.graphics and love.graphics.getHeight and love.graphics.getHeight() or 720)
  local by = floor(vh * (isMobile and 0.68 or 0.72))
  M.drawBarkBox(world.activeBark, viewW, by, isMobile)
end

return M
