-- Clean Boss Subtitle (Inter-Bold #cccccc, no background plate) with Animated Boss Head Portrait
-- Only appears after boss intro / phase / camera animations finish completely.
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
      "“As dunas já tremem... Apófis vos devorará vivos sob as areias...”",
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
  BOSS_5 = {
    name = "Apófis, o Devorador das Dunas",
    color = { 212 / 255, 166 / 255, 86 / 255 },
    quotes = {
      "“O deserto respira sob vossos pés... e a fome das dunas despertou.”",
      "“A CARAPAÇA SE ROMPE! A SERPENTE DO CAOS VOS CONSUMIRÁ!”",
      "“As areias se calam... mas sob as cinzas, o Monólito desperta sua forja...”",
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

local function stripOuterQuotes(s)
  local out = tostring(s or "")
  out = out:gsub("^%s+", ""):gsub("%s+$", "")
  -- Strip leading/trailing curly quotes “ ”
  out = out:gsub("^\226\128\156", ""):gsub("\226\128\157$", "")
  -- Strip leading/trailing French guillemets « »
  out = out:gsub("^\194\171[\194\160%s]*", ""):gsub("[\194\160%s]*\194\187$", "")
  -- Strip leading/trailing straight quotes "
  out = out:gsub('^"', ""):gsub('"$', "")
  out = out:gsub("^%s+", ""):gsub("%s+$", "")
  return out
end

function M.isBossAnimationActive(world, cam)
  if not world then return false end
  if world.phaseCinematic ~= nil then return true end
  local boss = world.currentBoss
  if boss and not boss.dead then
    local st = boss.actionState or ""
    if st == "SPAWN_INTRO" or st == "DEATH_COLLAPSE" or st:find("TRANSITION") then
      return true
    end
    if (boss.titleTimer or 0) > 0 then
      return true
    end
  end
  if cam and cam.cinematic then
    if cam.cinematic.isCinematic or cam.cinematic.returningToPlayer or (cam.cinematic.letterboxProgress or 0) > 0.02 then
      return true
    end
  end
  return false
end

local function activateBark(world, keyOrBossId, eventType, audioMod)
  if not world then return end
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
    local sfxKey = ev.sfx
    if bossKey == "BOSS_1" and eventType == "SPAWN" then
      sfxKey = nil
    elseif bossKey == "BOSS_5" then
      if eventType == "SPAWN" then sfxKey = "worm_breach_roar"
      elseif eventType == "ENRAGE" then sfxKey = "worm_bite_snap" end
    end
    if sfxKey then
      audioMod.play(sfxKey)
    end
  end
end

function M.clear(world)
  if world then
    world.activeBark = nil
    world.pendingBark = nil
  end
end

function M.trigger(world, keyOrBossId, eventType, audioMod, cam)
  if not world then return end
  if world.currentBoss and world.currentBoss.actionState == "DEATH_COLLAPSE" then
    return
  end
  local evType = eventType or "SPAWN"
  if evType ~= "DEFEAT" and evType ~= "MINIBOSS" and M.isBossAnimationActive(world, cam) then
    world.pendingBark = {
      keyOrBossId = keyOrBossId,
      eventType = evType,
    }
    if world.activeBark and world.activeBark.eventType ~= "DEFEAT" and world.activeBark.eventType ~= "MINIBOSS" then
      world.activeBark = nil
    end
    return
  end
  world.pendingBark = nil
  activateBark(world, keyOrBossId, evType, audioMod)
end

function M.update(world, dtSec, cam, audioMod)
  if not world then return end
  if world.currentBoss and world.currentBoss.actionState == "DEATH_COLLAPSE" then
    world.activeBark = nil
    world.pendingBark = nil
    return
  end
  if M.isBossAnimationActive(world, cam) then
    if world.activeBark and world.activeBark.eventType ~= "DEFEAT" and world.activeBark.eventType ~= "MINIBOSS" then
      world.activeBark = nil
    end
    return
  end
  if world.pendingBark then
    local pb = world.pendingBark
    world.pendingBark = nil
    activateBark(world, pb.keyOrBossId, pb.eventType, audioMod)
    return
  end
  if not world.activeBark then return end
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
    if sc[1] > 0.75 and sc[2] > 0.58 and sc[3] > 0.25 and sc[3] < 0.45 then return "BOSS_5" end
  end
  return "MINIBOSS"
end

local function drawDiamond(cx, cy, rx, ry)
  vg.beginPath()
  vg.moveTo(cx, cy - ry)
  vg.lineTo(cx + rx, cy)
  vg.lineTo(cx, cy + ry)
  vg.lineTo(cx - rx, cy)
  vg.closePath()
end

-- Pre-allocated BOSS_5 portrait tables (zero per-frame allocations)
local BOSS5_P1_TUSKS = {
  { -1, -1, 1.0 }, { 1, -1, 1.0 },
  { -1,  1, 0.88 }, { 1,  1, 0.88 },
}
local BOSS5_P2_LOBES = {
  { -1, -1, 0.92 }, { 1, -1, 0.92 },
  { -1,  1, 1.05 }, { 1,  1, 1.05 },
}
local BOSS5_P2_TUSKS = {
  { -1, -1, false }, { 1, -1, false },
  { -1,  1, true  }, { 1,  1, true  },
}

-- Live animated boss head portraits with speaking jaw/mouth oscillation
local function drawAnimatedBossHead(bossKey, cx, cy, r, animT, isEnrage, spCol)
  local bob = sin(animT * 3.8) * 1.8
  local speak = (sin(animT * 11.5) * 0.5 + 0.5)
  local pulse = sin(animT * 5.2) * 0.5 + 0.5
  local hy = cy + bob
  local s = r / 20 -- normalize design space around r = 20

  -- Soft atmospheric aura behind portrait (subtle inside solid black subtitle box)
  vg.setFillColor(spCol[1], spCol[2], spCol[3], 0.08 + pulse * 0.04)
  vg.fillCircle(cx, hy, r * 1.12, 22)
  vg.setFillColor(spCol[1], spCol[2], spCol[3], isEnrage and 0.18 or 0.12)
  vg.fillCircle(cx, hy, r * 0.84, 20)

  vg.push()
  vg.translate(cx, hy)
  vg.scale(s, s)

  if bossKey == "BOSS_1" then
    -- Lorde Vampírico: Imperial lop-eared vampire rabbit portrait (articulated drooping ears, Y-cleft, slit pupils, speaking fangs)
    local furLit = "#f4f6fa"
    local furShade = "#bcc5d4"
    local furShadeSoft = "#cfd6e3"
    local earInner = isEnrage and "#9c1434" or "#6e1e33"
    local earInnerRim = isEnrage and "#e0385e" or "#a33b55"
    local furOutline = "#1e202b"
    local noseCol = isEnrage and "#5e0c22" or "#381220"
    local goldTrim = isEnrage and "#d98a2b" or "#f1c40f"

    vg.push()
    vg.translate(0, 1.4)
    vg.scale(0.70, 0.70)

    -- 1. Articulated 3-hinge lop rabbit ears hugging the slender face (asymmetric breeze + phase lag + speak bounce)
    local L1, L2, L3, L4 = 9.4, 10.6, 9.6, 5.6
    local hw0, hw1, hw2, hw3 = 3.0, 3.9, 4.1, 3.3
    local w1 = sin(animT * 3.8 - 0.55) * 0.06
    local w2 = sin(animT * 3.8 - 1.25) * 0.10
    local w3 = sin(animT * 3.8 - 1.95) * 0.14
    local bz1 = sin(animT * 1.9) * 0.07
    local bz2 = sin(animT * 1.9 - 0.75) * 0.11
    local bz3 = sin(animT * 1.9 - 1.50) * 0.14
    local stShift = isEnrage and 0.08 or 0.0
    local spBounce = speak * 0.08
    for s = -1, 1, 2 do
      local a1 = max(0.42, min(1.05, 0.72 + stShift * 0.6 + s * bz1 + w1 + spBounce * 0.5))
      local a2 = max(a1 - 0.55, min(a1 + 0.32, 0.36 + stShift + s * bz2 + w2 + spBounce))
      local a3 = max(a2 - 0.42, min(a2 + 0.42, 0.24 + stShift * 0.9 + s * bz3 + w3 + spBounce * 1.1))
      local a4 = max(a3 - 0.38, min(a3 + 0.42, 0.30 + stShift * 0.8 + s * bz3 * 1.15 + w3 * 1.15 + spBounce * 1.2))

      local c0x, c0y = s * 7.6, -12.4
      local c1x, c1y = c0x + s * sin(a1) * L1, c0y + cos(a1) * L1
      local c2x, c2y = c1x + s * sin(a2) * L2, c1y + cos(a2) * L2
      local c3x, c3y = c2x + s * sin(a3) * L3, c2y + cos(a3) * L3
      local e4x, e4y = c3x + s * sin(a4) * L4, c3y + cos(a4) * L4

      local na1, na2, na3 = (a1 + a2) * 0.5, (a2 + a3) * 0.5, (a3 + a4) * 0.5
      local nx0, ny0 = s * cos(a1),  -sin(a1)
      local nx1, ny1 = s * cos(na1), -sin(na1)
      local nx2, ny2 = s * cos(na2), -sin(na2)
      local nx3, ny3 = s * cos(na3), -sin(na3)

      local e0ox, e0oy = c0x + nx0 * hw0, c0y + ny0 * hw0
      local e0ix, e0iy = c0x - nx0 * hw0, c0y - ny0 * hw0
      local e1ox, e1oy = c1x + nx1 * hw1, c1y + ny1 * hw1
      local e1ix, e1iy = c1x - nx1 * hw1, c1y - ny1 * hw1
      local e2ox, e2oy = c2x + nx2 * hw2, c2y + ny2 * hw2
      local e2ix, e2iy = c2x - nx2 * hw2, c2y - ny2 * hw2
      local e3ox, e3oy = c3x + nx3 * hw3, c3y + ny3 * hw3
      local e3ix, e3iy = c3x - nx3 * hw3, c3y - ny3 * hw3

      local sh0x, sh0y = e0ox * 0.35 + e0ix * 0.65, e0oy * 0.35 + e0iy * 0.65
      local sh1x, sh1y = e1ox * 0.35 + e1ix * 0.65, e1oy * 0.35 + e1iy * 0.65
      local sh2x, sh2y = e2ox * 0.35 + e2ix * 0.65, e2oy * 0.35 + e2iy * 0.65
      local sh3x, sh3y = e3ox * 0.35 + e3ix * 0.65, e3oy * 0.35 + e3iy * 0.65

      local q0cx, q0cy = (c0x + c1x) * 0.5, (c0y + c1y) * 0.5
      local q0hw = (hw0 + hw1) * 0.5
      local p0ox, p0oy = q0cx + nx0 * (q0hw * 0.48), q0cy + ny0 * (q0hw * 0.48)
      local p0ix, p0iy = q0cx - nx0 * (q0hw * 0.54), q0cy - ny0 * (q0hw * 0.54)
      local p1ox, p1oy = c1x + nx1 * (hw1 * 0.48), c1y + ny1 * (hw1 * 0.48)
      local p1ix, p1iy = c1x - nx1 * (hw1 * 0.54), c1y - ny1 * (hw1 * 0.54)
      local p2ox, p2oy = c2x + nx2 * (hw2 * 0.48), c2y + ny2 * (hw2 * 0.48)
      local p2ix, p2iy = c2x - nx2 * (hw2 * 0.54), c2y - ny2 * (hw2 * 0.54)
      local ptx,  pty  = c2x + (c3x - c2x) * 0.68, c2y + (c3y - c2y) * 0.68

      local cOutX, cOutY = e1ox + (e2ox - e1ox) * 0.28, e1oy + (e2oy - e1oy) * 0.28
      local cInX,  cInY  = e1ix + (e2ix - e1ix) * 0.28, e1iy + (e2iy - e1iy) * 0.28

      vg.setFillColor(furLit)
      vg.beginPath()
      vg.moveTo(e0ox, e0oy); vg.lineTo(e1ox, e1oy); vg.lineTo(e1ix, e1iy); vg.lineTo(e0ix, e0iy); vg.closePath()
      vg.moveTo(e1ox, e1oy); vg.lineTo(e2ox, e2oy); vg.lineTo(e2ix, e2iy); vg.lineTo(e1ix, e1iy); vg.closePath()
      vg.moveTo(e2ox, e2oy); vg.lineTo(e3ox, e3oy); vg.lineTo(e3ix, e3iy); vg.lineTo(e2ix, e2iy); vg.closePath()
      vg.moveTo(e3ox, e3oy); vg.lineTo(e4x, e4y);   vg.lineTo(e3ix, e3iy); vg.closePath()
      vg.fill()

      vg.setFillColor(furShade)
      vg.beginPath()
      vg.moveTo(sh0x, sh0y); vg.lineTo(sh1x, sh1y); vg.lineTo(e1ix, e1iy); vg.lineTo(e0ix, e0iy); vg.closePath()
      vg.moveTo(sh1x, sh1y); vg.lineTo(sh2x, sh2y); vg.lineTo(e2ix, e2iy); vg.lineTo(e1ix, e1iy); vg.closePath()
      vg.moveTo(sh2x, sh2y); vg.lineTo(sh3x, sh3y); vg.lineTo(e3ix, e3iy); vg.lineTo(e2ix, e2iy); vg.closePath()
      vg.moveTo(sh3x, sh3y); vg.lineTo(e4x, e4y);   vg.lineTo(e3ix, e3iy); vg.closePath()
      vg.fill()

      vg.setFillColor(earInner)
      vg.beginPath()
      vg.moveTo(p0ox, p0oy); vg.lineTo(p1ox, p1oy); vg.lineTo(p1ix, p1iy); vg.lineTo(p0ix, p0iy); vg.closePath()
      vg.moveTo(p1ox, p1oy); vg.lineTo(p2ox, p2oy); vg.lineTo(p2ix, p2iy); vg.lineTo(p1ix, p1iy); vg.closePath()
      vg.moveTo(p2ox, p2oy); vg.lineTo(ptx, pty);   vg.lineTo(p2ix, p2iy); vg.closePath()
      vg.fill()

      vg.setStrokeColor(earInnerRim)
      vg.setLineWidth(1.0)
      vg.beginPath()
      vg.moveTo(p0ox, p0oy); vg.lineTo(p1ox, p1oy); vg.lineTo(p2ox, p2oy); vg.lineTo(ptx, pty)
      vg.stroke()

      vg.setStrokeColor(furOutline)
      vg.setLineWidth(1.45)
      vg.beginPath()
      vg.moveTo(e0ox, e0oy); vg.lineTo(e1ox, e1oy); vg.lineTo(e2ox, e2oy); vg.lineTo(e3ox, e3oy)
      vg.lineTo(e4x, e4y); vg.lineTo(e3ix, e3iy); vg.lineTo(e2ix, e2iy); vg.lineTo(e1ix, e1iy); vg.lineTo(e0ix, e0iy)
      vg.stroke()

      vg.setStrokeColor(goldTrim)
      vg.setLineWidth(1.35)
      vg.beginPath()
      vg.moveTo(cOutX, cOutY); vg.lineTo(cInX, cInY)
      vg.stroke()
    end

    -- 2. Faceted slender leporine skull & muzzle (strictly convex decagon)
    vg.setFillColor(furLit)
    vg.beginPath()
    vg.moveTo(0, -14.8); vg.lineTo(9.4, -11.2); vg.lineTo(11.8, -3.2)
    vg.lineTo(8.2, 5.4); vg.lineTo(4.8, 11.4); vg.lineTo(0, 14.6)
    vg.lineTo(-4.8, 11.4); vg.lineTo(-8.2, 5.4); vg.lineTo(-11.8, -3.2); vg.lineTo(-9.4, -11.2)
    vg.closePath()
    vg.fill()

    vg.setFillColor(furShadeSoft)
    vg.beginPath()
    vg.moveTo(-11.8, -3.2); vg.lineTo(-5.2, 2.2); vg.lineTo(-4.8, 11.4); vg.lineTo(-8.2, 5.4); vg.closePath()
    vg.moveTo(11.8, -3.2); vg.lineTo(8.2, 5.4); vg.lineTo(4.8, 11.4); vg.lineTo(5.2, 2.2); vg.closePath()
    vg.fill()

    -- Illuminated muzzle pad
    vg.setFillColor("#ffffff")
    vg.beginPath()
    vg.moveTo(0, 1.8); vg.lineTo(4.0, 4.4); vg.lineTo(3.4, 8.8)
    vg.lineTo(0, 10.6); vg.lineTo(-3.4, 8.8); vg.lineTo(-4.0, 4.4)
    vg.closePath()
    vg.fill()

    -- Crown cast shadow & inner forehead tuft
    vg.setFillColor("rgba(30, 32, 43, 0.28)")
    vg.beginPath()
    vg.moveTo(-8.6, -11.4); vg.lineTo(0, -14.2); vg.lineTo(8.6, -11.4); vg.lineTo(6.2, -9.4); vg.lineTo(-6.2, -9.4)
    vg.closePath()
    vg.fill()
    vg.setFillColor("#dde3ee")
    vg.beginPath()
    vg.moveTo(0, -13.6); vg.lineTo(4.6, -9.4); vg.lineTo(0, -5.2); vg.lineTo(-4.6, -9.4)
    vg.closePath()
    vg.fill()

    vg.setStrokeColor(furOutline)
    vg.setLineWidth(1.5)
    vg.beginPath()
    vg.moveTo(0, -14.8); vg.lineTo(9.4, -11.2); vg.lineTo(11.8, -3.2)
    vg.lineTo(8.2, 5.4); vg.lineTo(4.8, 11.4); vg.lineTo(0, 14.6)
    vg.lineTo(-4.8, 11.4); vg.lineTo(-8.2, 5.4); vg.lineTo(-11.8, -3.2); vg.lineTo(-9.4, -11.2)
    vg.closePath()
    vg.stroke()

    -- 3. Inverted velvet triangle nose & Y-cleft
    vg.setFillColor(noseCol)
    vg.beginPath()
    vg.moveTo(-2.1, 4.9); vg.lineTo(2.1, 4.9); vg.lineTo(0, 7.0); vg.closePath()
    vg.fill()
    vg.setStrokeColor(furOutline); vg.setLineWidth(0.8); vg.stroke()
    vg.setFillColor("#c47a8e")
    vg.fillRect(-0.7, 5.2, 1.4, 0.65)

    -- 4. Imperial gothic crown (2-quad convex diadem + 5 spikes + pulsing ruby)
    local cy = -14
    vg.setFillColor(isEnrage and "#24040c" or "#141416")
    vg.beginPath()
    vg.moveTo(-12, cy); vg.lineTo(0, cy - 2); vg.lineTo(0, cy + 2.2); vg.lineTo(-10, cy + 4); vg.closePath()
    vg.moveTo(0, cy - 2); vg.lineTo(12, cy); vg.lineTo(10, cy + 4); vg.lineTo(0, cy + 2.2); vg.closePath()
    vg.fill()
    vg.setStrokeColor(goldTrim)
    vg.setLineWidth(1.4)
    vg.beginPath()
    vg.moveTo(-12, cy); vg.lineTo(0, cy - 2); vg.lineTo(12, cy)
    vg.lineTo(10, cy + 4); vg.lineTo(0, cy + 2.2); vg.lineTo(-10, cy + 4)
    vg.closePath()
    vg.stroke()

    local spikes = { { -10, 8, -2 }, { -5.5, 13.5, -1 }, { 0, isEnrage and 21 or 18.5, 0 }, { 5.5, 13.5, 1 }, { 10, 8, 2 } }
    for i = 1, 5 do
      local sx, sh, sl = spikes[i][1], spikes[i][2], spikes[i][3]
      local hw = (i == 3 and 2.5) or 2.0
      vg.setFillColor(isEnrage and "#4a1414" or "#2b2b34")
      vg.beginPath()
      vg.moveTo(sx - hw, cy); vg.lineTo(sx + sl, cy - sh); vg.lineTo(sx + hw, cy); vg.closePath()
      vg.fill()
      vg.setStrokeColor(goldTrim)
      vg.setLineWidth(1.1)
      vg.stroke()
    end
    vg.setFillColor(isEnrage and "#ff0037" or "#ff1744")
    vg.fillCircle(0, cy + 1, 2.9 + pulse * 0.5, 12)
    vg.setFillColor(1, 1, 1, 0.92)
    vg.fillRect(-0.9, cy - 0.3, 1.3, 1.3)

    -- 5. Predatory brow, glowing crimson eyes & vertical vampiric slit pupils
    vg.setStrokeColor("#1b1622")
    vg.setLineWidth(1.65)
    vg.beginPath()
    vg.moveTo(-9.6, -3.6); vg.lineTo(-1.8, -1.1)
    vg.moveTo(9.6, -3.6);  vg.lineTo(1.8, -1.1)
    vg.stroke()

    local flare = sin(animT * 7.2) * 1.8
    vg.setStrokeColor(1, isEnrage and 0 or 23 / 255, isEnrage and 85 / 255 or 68 / 255, 0.68)
    vg.setLineWidth(1.75)
    vg.beginPath()
    vg.moveTo(-8.8, -1.8); vg.quadraticCurveTo(-14.2 - flare * 0.6, -7.2, -19.2 - flare, -8.8)
    vg.moveTo(8.8, -1.8);  vg.quadraticCurveTo(14.2 + flare * 0.6, -7.2, 19.2 + flare, -8.8)
    vg.stroke()

    vg.setFillColor(1, isEnrage and 0 or 23 / 255, isEnrage and 85 / 255 or 68 / 255, 1)
    vg.fillEllipse(-5.5, -1, 3.6, 2.05, 0.24, 12)
    vg.fillEllipse(5.5, -1, 3.6, 2.05, -0.24, 12)
    for side = -1, 1, 2 do
      vg.push()
      vg.translate(side * 5.5, -1)
      vg.rotate(-side * 0.24)
      vg.setFillColor("#0a0104")
      vg.fillRect(-0.62, -1.7, 1.24, 3.4)
      vg.setFillColor("#ffffff")
      vg.fillRect(side * 0.45 - 0.45, -1.25, 1.05, 1.05)
      vg.pop()
    end

    -- 6. Speaking dark maw + Y-cleft + crisp vampire fangs
    local mOpen = 1.6 + speak * (isEnrage and 3.0 or 2.2)
    vg.setFillColor("#2b050f")
    vg.fillEllipse(0, 9.3 + mOpen * 0.28, 3.8, mOpen * 0.62, 0, 12)
    vg.setStrokeColor(furOutline)
    vg.setLineWidth(1.05)
    vg.beginPath()
    vg.moveTo(0, 7.0); vg.lineTo(0, 8.7)
    vg.moveTo(-4.0, 9.4); vg.lineTo(0, 8.6); vg.lineTo(4.0, 9.4)
    vg.stroke()
    vg.setFillColor("#ffffff")
    vg.beginPath()
    vg.moveTo(-3.2, 8.9); vg.lineTo(-2.1, 12.8 + mOpen * 0.45); vg.lineTo(-1.1, 9.0); vg.closePath()
    vg.fill()
    vg.setStrokeColor(furOutline); vg.setLineWidth(0.65); vg.stroke()
    vg.setFillColor("#ffffff")
    vg.beginPath()
    vg.moveTo(1.1, 9.0); vg.lineTo(2.1, 12.8 + mOpen * 0.45); vg.lineTo(3.2, 8.9); vg.closePath()
    vg.fill()
    vg.setStrokeColor(furOutline); vg.setLineWidth(0.65); vg.stroke()

    vg.pop()

  elseif bossKey == "BOSS_2" then
    -- Ignis Lithos: reliquary obsidian-plum obelisk hood + gold bevel trim + asymmetric ivory mask + diamond slit eye
    local hoodLit = isEnrage and "#331e2c" or "#3c324a"
    local hoodDark = isEnrage and "#0d0812" or "#15111c"
    local hoodFacet = isEnrage and "#542a36" or "#4d405e"
    local goldTrim = isEnrage and "#f2cf78" or "#cfb067"
    local filCol = isEnrage and (pulse > 0.5 and "#ffd06b" or "#ff5e2b") or goldTrim

    -- Left sunlit obsidian-plum hood plane
    vg.setFillColor(hoodLit)
    vg.beginPath()
    vg.moveTo(0, -19.5); vg.lineTo(-9.0, -11.5); vg.lineTo(-12.2, 8.8)
    vg.lineTo(-5.6, 13.8); vg.lineTo(0, 17.5)
    vg.closePath(); vg.fill()
    -- Right shaded obsidian-plum hood plane
    vg.setFillColor(hoodDark)
    vg.beginPath()
    vg.moveTo(0, -19.5); vg.lineTo(9.0, -11.5); vg.lineTo(12.2, 8.8)
    vg.lineTo(5.6, 13.8); vg.lineTo(0, 17.5)
    vg.closePath(); vg.fill()
    -- Upper-left crown specular facet
    vg.setFillColor(hoodFacet)
    vg.beginPath()
    vg.moveTo(0, -19.5); vg.lineTo(-9.0, -11.5); vg.lineTo(0, -11.0)
    vg.closePath(); vg.fill()

    -- Outer dark ink silhouette + aged-gold bevel outline
    vg.beginPath()
    vg.moveTo(0, -19.5); vg.lineTo(9.0, -11.5); vg.lineTo(12.2, 8.8); vg.lineTo(5.6, 13.8)
    vg.lineTo(0, 17.5); vg.lineTo(-5.6, 13.8); vg.lineTo(-12.2, 8.8); vg.lineTo(-9.0, -11.5)
    vg.closePath()
    vg.setStrokeColor("#0c0912"); vg.setLineWidth(2.0); vg.stroke()
    vg.setStrokeColor(goldTrim); vg.setLineWidth(1.25); vg.stroke()

    -- Vertical center crown ridge + collar filigree chevrons
    vg.setStrokeColor(goldTrim); vg.setLineWidth(1.0)
    vg.beginPath(); vg.moveTo(0, -19.5); vg.lineTo(0, -11.0); vg.stroke()
    vg.setStrokeColor(filCol); vg.setLineWidth(isEnrage and 1.15 or 0.95)
    vg.beginPath()
    vg.moveTo(-11.0, 5.2); vg.lineTo(-7.2, 8.6); vg.lineTo(-5.4, 13.2)
    vg.moveTo(11.0, 5.2);  vg.lineTo(7.2, 8.6);  vg.lineTo(5.4, 13.2)
    vg.stroke()

    -- Asymmetric ivory porcelain mask (right top slopes higher than left)
    vg.setFillColor("#ebe5da")
    vg.beginPath()
    vg.moveTo(-6.8, -5.8); vg.lineTo(4.4, -10.8); vg.lineTo(7.8, 0.2)
    vg.lineTo(4.4, 10.6); vg.lineTo(0, 12.6); vg.lineTo(-4.4, 10.6); vg.lineTo(-7.8, 1.4)
    vg.closePath(); vg.fill()
    -- Right planar shadow bevel on porcelain mask
    vg.setFillColor("#aba090")
    vg.beginPath()
    vg.moveTo(4.4, -10.8); vg.lineTo(7.8, 0.2); vg.lineTo(4.4, 10.6)
    vg.lineTo(0, 12.6); vg.lineTo(1.8, 9.2); vg.lineTo(4.2, 0.2); vg.lineTo(2.8, -7.8)
    vg.closePath(); vg.fill()
    -- Mask crisp ink contour
    vg.setStrokeColor("#261e22"); vg.setLineWidth(1.05)
    vg.beginPath()
    vg.moveTo(-6.8, -5.8); vg.lineTo(4.4, -10.8); vg.lineTo(7.8, 0.2)
    vg.lineTo(4.4, 10.6); vg.lineTo(0, 12.6); vg.lineTo(-4.4, 10.6); vg.lineTo(-7.8, 1.4)
    vg.closePath(); vg.stroke()

    -- Fine vertical cheek grooves (glow amber/crimson when enraged)
    if isEnrage then
      vg.setStrokeColor("#ff5e2b"); vg.setLineWidth(1.35 + speak * 0.4)
      vg.beginPath()
      vg.moveTo(-3.4, 4.0); vg.lineTo(-4.2, 9.8)
      vg.moveTo(3.4, 4.0);  vg.lineTo(4.2, 9.8)
      vg.stroke()
      vg.setStrokeColor("#ffba52"); vg.setLineWidth(0.65); vg.stroke()
    else
      vg.setStrokeColor("#aba090"); vg.setLineWidth(0.95)
      vg.beginPath()
      vg.moveTo(-3.4, 4.0); vg.lineTo(-4.2, 9.8)
      vg.moveTo(3.4, 4.0);  vg.lineTo(4.2, 9.8)
      vg.stroke()
    end

    -- Vertical diamond slit eye pulsing cleanly with speech
    vg.setFillColor(isEnrage and "#b8141a" or "#7a2514")
    drawDiamond(0, 0.2, 2.6 + speak * 0.45, 6.2 + speak * 0.65); vg.fill()
    vg.setFillColor(isEnrage and "#ff3822" or "#f0681e")
    drawDiamond(0, 0.2, 1.85 + speak * 0.35, 4.9 + speak * 0.50); vg.fill()
    vg.setFillColor(isEnrage and "#ffd878" or "#ffba52")
    drawDiamond(0, 0.2, 1.05 + pulse * 0.20 + speak * 0.20, 3.2 + speak * 0.38); vg.fill()
    vg.setFillColor(isEnrage and "#ffffff" or "#fff8e6")
    drawDiamond(0, 0.2, 0.48 + speak * 0.14, 2.1 + speak * 0.35); vg.fill()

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

  elseif bossKey == "BOSS_5" then
    if not isEnrage then
      -- Fase 1: Leviatã Couraçado (bronze neck band, 2 dark spikes, embedded forked spear, cream collar, circular crimson maw & 4 curved ivory tusks)
      local flutter = sin(animT * 6.5) * 1.5
      -- Dark curved cervical spikes tucked behind neck band
      for side = -1, 1, 2 do
        vg.setFillColor("#61381b")
        vg.beginPath()
        vg.moveTo(side * 9.5, -8.5)
        vg.lineTo(side * 15.8, -14.8)
        vg.lineTo(side * 13.0, -3.5)
        vg.closePath(); vg.fill()
        vg.setStrokeColor("#1c0f08"); vg.setLineWidth(1.1); vg.stroke()
      end

      -- Rear bronze-umber cervical band
      vg.setFillColor("#754c2a")
      vg.beginPath()
      vg.moveTo(-13.8, 3.0); vg.lineTo(-11.5, -9.8); vg.lineTo(0, -13.6)
      vg.lineTo(11.5, -9.8); vg.lineTo(13.8, 3.0); vg.lineTo(9.8, 12.2)
      vg.lineTo(0, 14.0); vg.lineTo(-9.8, 12.2); vg.closePath(); vg.fill()
      vg.setFillColor("#4e2f18")
      vg.beginPath()
      vg.moveTo(0, -13.6); vg.lineTo(11.5, -9.8); vg.lineTo(13.8, 3.0)
      vg.lineTo(9.8, 12.2); vg.lineTo(0, 14.0); vg.closePath(); vg.fill()
      vg.setStrokeColor("#1c0f08"); vg.setLineWidth(1.4); vg.stroke()

      -- Embedded wooden spear shaft & forked crimson pennant on right shoulder
      vg.setStrokeColor("#4a2f1d"); vg.setLineWidth(1.8)
      vg.beginPath(); vg.moveTo(7.0, -8.2); vg.lineTo(14.0, -17.8); vg.stroke()
      vg.setFillColor("#ba2b34")
      vg.beginPath()
      vg.moveTo(12.2, -15.8); vg.lineTo(20.0, -14.0 + flutter)
      vg.lineTo(16.6, -12.0 + flutter * 0.6); vg.lineTo(13.2, -12.8); vg.closePath(); vg.fill()
      vg.setFillColor("#961e26")
      vg.beginPath()
      vg.moveTo(13.2, -12.8); vg.lineTo(16.6, -12.0 + flutter * 0.6)
      vg.lineTo(18.6, -9.8 + flutter * 0.8); vg.lineTo(12.6, -10.4); vg.closePath(); vg.fill()
      vg.setStrokeColor("#1c0f08"); vg.setLineWidth(0.95)
      vg.beginPath()
      vg.moveTo(12.2, -15.8); vg.lineTo(20.0, -14.0 + flutter)
      vg.lineTo(16.6, -12.0 + flutter * 0.6); vg.lineTo(18.6, -9.8 + flutter * 0.8)
      vg.lineTo(12.6, -10.4); vg.closePath(); vg.stroke()

      -- Thick cream-ochre anterior collar (lit left, shade right)
      vg.setFillColor("#efd29c")
      vg.fillCircle(0, 0.8, 12.6, 18)
      vg.setFillColor("#cfa061")
      vg.beginPath()
      vg.moveTo(0, -11.8); vg.lineTo(9.0, -8.4); vg.lineTo(12.6, 0.8)
      vg.lineTo(9.0, 9.8); vg.lineTo(0, 13.4); vg.closePath(); vg.fill()
      vg.setFillColor("#9c6c39", 0.72)
      vg.fillEllipse(0, 9.4, 9.2, 3.6, 0, 12)
      vg.setStrokeColor("#1c0f08"); vg.setLineWidth(1.6)
      vg.strokeCircle(0, 0.8, 12.6, 18)

      -- Circular crimson maw with concentric fold & 6 inward ivory teeth
      local mR = 6.2 + speak * 1.9
      vg.setFillColor("#7a3134")
      vg.fillCircle(0, 1.4, mR + 1.8, 16)
      vg.setFillColor("#170909")
      vg.fillCircle(0, 1.4, mR + 0.2, 16)
      vg.setStrokeColor("#a84f53", 0.75); vg.setLineWidth(1.0); vg.strokeCircle(0, 1.4, mR - 0.8, 14)
      vg.setStrokeColor("#1c0f08"); vg.setLineWidth(1.3); vg.strokeCircle(0, 1.4, mR + 1.6, 16)

      vg.setFillColor("#f6efd9")
      for k = 0, 5 do
        local ang = (k / 6) * TAU + 0.26
        local bx1 = cos(ang - 0.18) * (mR + 0.4)
        local by1 = 1.4 + sin(ang - 0.18) * (mR + 0.4)
        local bx2 = cos(ang + 0.18) * (mR + 0.4)
        local by2 = 1.4 + sin(ang + 0.18) * (mR + 0.4)
        local tx = cos(ang) * (mR - 2.6)
        local ty = 1.4 + sin(ang) * (mR - 2.6)
        vg.beginPath(); vg.moveTo(bx1, by1); vg.lineTo(tx, ty); vg.lineTo(bx2, by2); vg.closePath(); vg.fill()
      end

      -- Four colossal curved ivory tusks (diagonal framing, NO star plates, NO eyes)
      local sp = speak * 1.8
      for i = 1, 4 do
        local tk = BOSS5_P1_TUSKS[i]
        local sx, sy, sc = tk[1], tk[2], tk[3]
        local bx = sx * (5.6 + sp * 0.4)
        local by = 1.4 + sy * (5.4 + sp * 0.4)
        local tx = sx * (2.6 - sp * 0.2) * sc + sx * 1.2
        local ty = 1.4 + sy * (1.4 - sp * 0.3)
        vg.setFillColor("#f6efd9")
        vg.beginPath()
        vg.moveTo(bx - sy * 1.6, by + sx * 1.6)
        vg.lineTo(bx + sy * 1.8, by - sx * 1.8)
        vg.lineTo(tx, ty)
        vg.closePath(); vg.fill()
        vg.setFillColor("#cbb794", 0.72)
        vg.beginPath()
        vg.moveTo(bx, by)
        vg.lineTo(bx + sy * 1.8, by - sx * 1.8)
        vg.lineTo(tx, ty)
        vg.closePath(); vg.fill()
        vg.setStrokeColor("#1c0f08"); vg.setLineWidth(1.15)
        vg.beginPath()
        vg.moveTo(bx - sy * 1.6, by + sx * 1.6)
        vg.lineTo(bx + sy * 1.8, by - sx * 1.8)
        vg.lineTo(tx, ty)
        vg.closePath(); vg.stroke()
      end
    else
      -- Fase 2: Devorador Cego Primordial (obsidian chevron collar + emerald crystal + 4 clawed plum mandibular lobes + circular crimson maw; ZERO hood, ZERO eyes)
      local flare = speak * 1.4 + pulse * 0.7
      -- 1. Four fleshy plum-purple mandibular lobes with curved ivory claws (strictly convex quads)
      for i = 1, 4 do
        local lb = BOSS5_P2_LOBES[i]
        local sx, sy, sc = lb[1], lb[2], lb[3]
        local r0x, r0y = sx * 7.8, 1.2 + sy * 6.8
        local m1x, m1y = sx * (13.4 + flare * 0.9) * sc, 1.2 + sy * (11.2 + flare * 0.7) * sc
        local cTx, cTy = sx * (16.4 + flare * 1.1) * sc, 1.2 + sy * (7.2 + flare * 0.4) * sc
        vg.setFillColor("#663646")
        vg.beginPath()
        vg.moveTo(r0x + sx * 2.2, r0y - sy * 2.2)
        vg.lineTo(m1x, m1y - sy * 2.0)
        vg.lineTo(m1x, m1y + sy * 2.2)
        vg.lineTo(r0x - sx * 2.2, r0y + sy * 2.2)
        vg.closePath(); vg.fill()
        vg.setFillColor("#4a2433", 0.78)
        vg.beginPath()
        vg.moveTo(r0x, r0y); vg.lineTo(m1x, m1y)
        vg.lineTo(m1x, m1y + sy * 2.2); vg.lineTo(r0x - sx * 2.2, r0y + sy * 2.2)
        vg.closePath(); vg.fill()
        vg.setStrokeColor("#0d0712"); vg.setLineWidth(1.2)
        vg.beginPath()
        vg.moveTo(r0x + sx * 2.2, r0y - sy * 2.2)
        vg.lineTo(m1x, m1y - sy * 2.0)
        vg.lineTo(m1x, m1y + sy * 2.2)
        vg.lineTo(r0x - sx * 2.2, r0y + sy * 2.2)
        vg.closePath(); vg.stroke()

        -- Curved ivory claw at lobe tip
        vg.setFillColor("#efe7d1")
        vg.beginPath()
        vg.moveTo(m1x, m1y - sy * 1.8)
        vg.lineTo(m1x, m1y + sy * 1.9)
        vg.lineTo(cTx, cTy)
        vg.closePath(); vg.fill()
        vg.setStrokeColor("#0d0712"); vg.setLineWidth(1.0); vg.stroke()
      end

      -- 2. Obsidian-violet chevron dorsal collar plate with gold filigree (2 strictly convex quads)
      vg.setFillColor("#2d1e38")
      vg.fillCircle(0, 0.8, 12.8, 18)
      vg.setFillColor("#422d52")
      vg.beginPath()
      vg.moveTo(-12.4, -2.0); vg.lineTo(-9.0, -9.2); vg.lineTo(0, -13.2); vg.lineTo(0, -5.8)
      vg.closePath(); vg.fill()
      vg.beginPath()
      vg.moveTo(0, -13.2); vg.lineTo(9.0, -9.2); vg.lineTo(12.4, -2.0); vg.lineTo(0, -5.8)
      vg.closePath(); vg.fill()
      vg.setStrokeColor("#f2bc41", 0.94); vg.setLineWidth(1.4)
      vg.beginPath()
      vg.moveTo(-11.4, -2.4); vg.lineTo(0, -6.2); vg.lineTo(11.4, -2.4)
      vg.stroke()
      vg.setStrokeColor("#0d0712"); vg.setLineWidth(1.6)
      vg.strokeCircle(0, 0.8, 12.8, 18)

      -- 3. Single dorsal neon emerald diamond crystal (NO eyes!)
      vg.setFillColor("#0d0712")
      drawDiamond(0, -9.4, 3.8, 4.6); vg.fill()
      vg.setFillColor("#44f05c", 0.88 + pulse * 0.12)
      drawDiamond(0, -9.4, 2.8, 3.5); vg.fill()
      vg.setFillColor("#c8ffcb")
      drawDiamond(0, -9.4, 1.4, 1.8); vg.fill()

      -- 4. Circular crimson maw with 6 inward ivory teeth
      local mR = 6.2 + speak * 1.9
      vg.setFillColor("#6e222c")
      vg.fillCircle(0, 1.8, mR + 1.8, 16)
      vg.setFillColor("#140608")
      vg.fillCircle(0, 1.8, mR + 0.2, 16)
      vg.setStrokeColor("#8f323b", 0.78); vg.setLineWidth(1.0); vg.strokeCircle(0, 1.8, mR - 0.8, 14)
      vg.setStrokeColor("#0d0712"); vg.setLineWidth(1.3); vg.strokeCircle(0, 1.8, mR + 1.6, 16)

      vg.setFillColor("#efe7d1")
      for k = 0, 5 do
        local ang = (k / 6) * TAU + 0.26
        local bx1 = cos(ang - 0.18) * (mR + 0.4)
        local by1 = 1.8 + sin(ang - 0.18) * (mR + 0.4)
        local bx2 = cos(ang + 0.18) * (mR + 0.4)
        local by2 = 1.8 + sin(ang + 0.18) * (mR + 0.4)
        local tx = cos(ang) * (mR - 2.6)
        local ty = 1.8 + sin(ang) * (mR - 2.6)
        vg.beginPath(); vg.moveTo(bx1, by1); vg.lineTo(tx, ty); vg.lineTo(bx2, by2); vg.closePath(); vg.fill()
      end

      -- 5. Four curved ivory primary tusks + neon emerald venom droplets on lower pair
      local sp = speak * 1.6
      for i = 1, 4 do
        local tk = BOSS5_P2_TUSKS[i]
        local sx, sy, hasDrop = tk[1], tk[2], tk[3]
        local bx = sx * (5.4 + sp * 0.4)
        local by = 1.8 + sy * (5.2 + sp * 0.4)
        local tx = sx * (2.5 - sp * 0.2) + sx * 1.0
        local ty = 1.8 + sy * (1.3 - sp * 0.2)
        vg.setFillColor("#efe7d1")
        vg.beginPath()
        vg.moveTo(bx - sy * 1.5, by + sx * 1.5)
        vg.lineTo(bx + sy * 1.7, by - sx * 1.7)
        vg.lineTo(tx, ty)
        vg.closePath(); vg.fill()
        vg.setStrokeColor("#0d0712"); vg.setLineWidth(1.1); vg.stroke()
        if hasDrop then
          vg.setFillColor("#44f05c", 0.94)
          vg.fillCircle(tx, ty + 1.0 + pulse * 0.5, 1.05, 6)
          vg.setFillColor("#c8ffcb")
          vg.fillCircle(tx, ty + 0.8 + pulse * 0.5, 0.45, 5)
        end
      end
    end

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

M.drawAnimatedBossHead = drawAnimatedBossHead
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
  local isEnrage = (bark.eventType == "ENRAGE")
  local animT = (opts and opts.static) and 0.8 or ((love.timer and love.timer.getTime and love.timer.getTime()) or elapsed)

  local quoteFont = theme.font("inter_bold", isMobile and 14 or 17)
  local cleanQuote = stripOuterQuotes(bark.quote or "")

  local headR = isMobile and 17 or 20
  local headGap = isMobile and 10 or 14
  local padH = isMobile and 13 or 18
  local padV = isMobile and 10 or 12
  local maxBoxW = min(viewW - 24, isMobile and 360 or 540)
  local maxTextW = max(120, maxBoxW - padH * 2 - headR * 2 - headGap)

  local _, wrappedLines = quoteFont:getWrap(cleanQuote, maxTextW)
  local lines = (wrappedLines and #wrappedLines > 0) and wrappedLines or { cleanQuote }
  local actualTextW = 0
  for i = 1, #lines do
    local lw = quoteFont:getWidth(lines[i])
    if lw > actualTextW then actualTextW = lw end
  end
  actualTextW = min(maxTextW, max(120, actualTextW))

  local lineH = quoteFont:getHeight()
  local lineStep = floor(lineH * 1.18 + 0.5)
  local quoteH = (#lines - 1) * lineStep + lineH

  local boxW = floor(padH + headR * 2 + headGap + actualTextW + padH + 0.5)
  local boxH = floor(max(headR * 2, quoteH) + padV * 2 + 0.5)

  local bx = floor((viewW - boxW) * 0.5)
  local topY = floor(by + dy)
  local midY = topY + boxH * 0.5
  local headCx = bx + padH + headR
  local textX = floor(bx + padH + headR * 2 + headGap)
  local qy = floor(midY - quoteH * 0.5)

  local lg = love.graphics
  -- 1. Animated Boss Head portrait on the left (no background plate)
  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha)
  drawAnimatedBossHead(bossKey, headCx, midY, headR, animT, isEnrage, spCol)
  vg.setLineDash(nil)
  vg.setFillGradient(nil)
  vg.pop()

  -- 2. Crisp Inter-Bold subtitle text (#cccccc, native kerning) with subtle shadow/outline
  lg.setFont(quoteFont)
  for i = 1, #lines do
    local ly = qy + (i - 1) * lineStep
    local line = lines[i]
    lg.setColor(0, 0, 0, 0.42 * alpha)
    lg.print(line, textX - 1, ly)
    lg.print(line, textX + 1, ly)
    lg.print(line, textX, ly - 1)
    lg.print(line, textX, ly + 1)
    lg.setColor(0, 0, 0, 0.82 * alpha)
    lg.print(line, textX, ly + 2)
    lg.print(line, textX + 1, ly + 2)
    lg.setColor(204 / 255, 204 / 255, 204 / 255, alpha)
    lg.print(line, textX, ly)
  end

  lg.setColor(1, 1, 1, 1)
end

-- Positioned near lower center below the hero, clear of mobile controls
function M.draw(world, _fonts, viewW, isMobile, viewH, cam)
  if not world or not world.activeBark then return end
  local bark = world.activeBark
  if bark.eventType ~= "DEFEAT" and bark.eventType ~= "MINIBOSS" and M.isBossAnimationActive(world, cam) then
    return
  end
  local vh = viewH or (love.graphics and love.graphics.getHeight and love.graphics.getHeight() or 720)
  local by = floor(vh * (isMobile and 0.67 or 0.74))
  M.drawBarkBox(bark, viewW, by, isMobile)
end

return M
