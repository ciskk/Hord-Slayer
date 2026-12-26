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
    if bossKey == "BOSS_5" then
      if eventType == "SPAWN" then sfxKey = "worm_breach_roar"
      elseif eventType == "ENRAGE" then sfxKey = "worm_bite_snap" end
    end
    audioMod.play(sfxKey)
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
      -- Fase 1: Leviatã Couraçado (blind sandstone dome + embedded spear pennant + 4 radial jaw plates)
      local flutter = sin(animT * 6.5) * 1.6
      -- Rear armored collar segment
      vg.setFillColor("#6e5331")
      vg.beginPath()
      vg.moveTo(-13.5, 4); vg.quadraticCurveTo(-15.5, -9, -4, -13)
      vg.lineTo(9, -11.5); vg.quadraticCurveTo(14.5, -3, 13.5, 7)
      vg.lineTo(0, 13.5); vg.closePath(); vg.fill()
      vg.setStrokeColor("#1a120a"); vg.setLineWidth(1.4); vg.stroke()

      -- Embedded broken spear shaft & fluttering crimson pennant on right shoulder
      vg.setStrokeColor("#593a22"); vg.setLineWidth(1.6)
      vg.beginPath(); vg.moveTo(6.5, -8.5); vg.lineTo(13.5, -18.5); vg.stroke()
      vg.setFillColor("#9e222b")
      vg.beginPath()
      vg.moveTo(12.2, -16.8); vg.quadraticCurveTo(17.5, -15.5 + flutter * 0.5, 19.8, -11.5 + flutter)
      vg.lineTo(14.5, -11.8 + flutter * 0.4); vg.closePath(); vg.fill()
      vg.setStrokeColor("#1a120a"); vg.setLineWidth(0.9); vg.stroke()

      -- Blind sandstone-bone dome (lit left, shaded right, no eyes)
      vg.setFillColor("#d8c298")
      vg.beginPath()
      vg.moveTo(0, -14.5); vg.quadraticCurveTo(-12.5, -12.5, -14.0, 0.5)
      vg.quadraticCurveTo(-12.0, 11.5, 0, 13.5); vg.closePath(); vg.fill()
      vg.setFillColor("#8c6d43")
      vg.beginPath()
      vg.moveTo(0, -14.5); vg.quadraticCurveTo(12.5, -12.5, 14.0, 0.5)
      vg.quadraticCurveTo(12.0, 11.5, 0, 13.5); vg.closePath(); vg.fill()
      vg.beginPath()
      vg.moveTo(0, -14.5); vg.quadraticCurveTo(12.5, -12.5, 14.0, 0.5)
      vg.quadraticCurveTo(12.0, 11.5, 0, 13.5)
      vg.quadraticCurveTo(-12.0, 11.5, -14.0, 0.5)
      vg.quadraticCurveTo(-12.5, -12.5, 0, -14.5); vg.closePath()
      vg.setStrokeColor("#1a120a"); vg.setLineWidth(1.6); vg.stroke()

      -- Overlapping chisel-carved dorsal armor seams
      vg.setStrokeColor("#594123"); vg.setLineWidth(1.0)
      vg.beginPath()
      vg.moveTo(-10.5, -7.8); vg.quadraticCurveTo(0, -11.2, 10.5, -7.8)
      vg.moveTo(-12.0, -3.0); vg.quadraticCurveTo(0, -6.2, 12.0, -3.0)
      vg.moveTo(0, -14.2); vg.lineTo(0, -6.0)
      vg.stroke()

      -- Abyssal mouth cavity
      local mR = 4.2 + speak * 2.2
      vg.setFillColor("#260c0f")
      vg.fillCircle(0, 2.2, mR + 1.8, 16)
      vg.setStrokeColor("#54181e"); vg.setLineWidth(1.3); vg.strokeCircle(0, 2.2, mR + 0.5, 14)

      -- Inner fangs around cavity
      vg.setFillColor("#f4ead4")
      for k = 0, 5 do
        local ang = (k / 6) * TAU + 0.25
        local bx1 = cos(ang - 0.16) * (mR + 1.4)
        local by1 = 2.2 + sin(ang - 0.16) * (mR + 1.4)
        local bx2 = cos(ang + 0.16) * (mR + 1.4)
        local by2 = 2.2 + sin(ang + 0.16) * (mR + 1.4)
        local tx = cos(ang) * (mR - 1.8)
        local ty = 2.2 + sin(ang) * (mR - 1.8)
        vg.beginPath(); vg.moveTo(bx1, by1); vg.lineTo(tx, ty); vg.lineTo(bx2, by2); vg.closePath(); vg.fill()
      end

      -- 4 radial articulating jaw plates
      local openOff = 1.6 + speak * 3.8
      for k = 0, 3 do
        local ang = k * (PI * 0.5) - PI * 0.5
        local dx, dy = cos(ang), sin(ang)
        local px, py = -dy, dx
        local baseD = 3.8 + openOff * 0.72
        local tipD = 11.4 + openOff * 0.92
        vg.beginPath()
        vg.moveTo(dx * baseD + px * 3.4, 2.2 + dy * baseD + py * 3.4)
        vg.quadraticCurveTo(dx * ((baseD + tipD) * 0.55) + px * 2.5, 2.2 + dy * ((baseD + tipD) * 0.55) + py * 2.5, dx * tipD, 2.2 + dy * tipD)
        vg.quadraticCurveTo(dx * ((baseD + tipD) * 0.55) - px * 2.5, 2.2 + dy * ((baseD + tipD) * 0.55) - py * 2.5, dx * baseD - px * 3.4, 2.2 + dy * baseD - py * 3.4)
        vg.closePath()
        vg.setFillColor((k == 0 or k == 3) and "#efe2c4" or "#c8ad7f"); vg.fill()
        vg.setStrokeColor("#1a120a"); vg.setLineWidth(1.25); vg.stroke()
      end
    else
      -- Fase 2: Apófis, a Serpente do Caos (flared bony cobra hood + 6 acid-gold eyes + 4 hooked jaws + chelicerae)
      local flare = 1.0 + speak * 0.08 + pulse * 0.04
      -- Flared abyssal-chitin cobra hood
      vg.setFillColor("#1f1419")
      vg.beginPath()
      vg.moveTo(0, -15.5)
      vg.quadraticCurveTo(-18.5 * flare, -11.5, -17.5 * flare, 4.5)
      vg.quadraticCurveTo(-12.5, 13.5, 0, 14.5)
      vg.quadraticCurveTo(12.5, 13.5, 17.5 * flare, 4.5)
      vg.quadraticCurveTo(18.5 * flare, -11.5, 0, -15.5)
      vg.closePath(); vg.fill()
      vg.setStrokeColor("#0b0608"); vg.setLineWidth(1.6); vg.stroke()

      -- Pale bone hood ribs + pulsing acid-gold bile veins
      vg.setStrokeColor("#dfd0af"); vg.setLineWidth(1.3)
      vg.beginPath()
      vg.moveTo(-4.5, -10.5); vg.quadraticCurveTo(-14.5 * flare, -5.5, -13.5 * flare, 5.2)
      vg.moveTo(4.5, -10.5);  vg.quadraticCurveTo(14.5 * flare, -5.5, 13.5 * flare, 5.2)
      vg.moveTo(-5.8, -5.0);  vg.quadraticCurveTo(-12.8 * flare, 0.5, -10.0, 9.8)
      vg.moveTo(5.8, -5.0);   vg.quadraticCurveTo(12.8 * flare, 0.5, 10.0, 9.8)
      vg.stroke()

      vg.setStrokeColor(200/255, 245/255, 96/255, 0.55 + pulse * 0.40); vg.setLineWidth(0.9)
      vg.beginPath()
      vg.moveTo(-6.2, -8.5); vg.quadraticCurveTo(-12.2 * flare, -2.5, -11.8 * flare, 6.2)
      vg.moveTo(6.2, -8.5);  vg.quadraticCurveTo(12.2 * flare, -2.5, 11.8 * flare, 6.2)
      vg.stroke()

      -- Curved temporal horns
      for _, side in ipairs({ -1, 1 }) do
        vg.beginPath()
        vg.moveTo(side * 5.2, -11.0)
        vg.quadraticCurveTo(side * 12.2, -17.5, side * 14.2, -13.0)
        vg.quadraticCurveTo(side * 9.8, -12.2, side * 6.8, -8.0)
        vg.closePath()
        vg.setFillColor("#dfd0af"); vg.fill()
        vg.setStrokeColor("#130a0e"); vg.setLineWidth(1.0); vg.stroke()
      end

      -- Narrow viper skull (lit left, dark right)
      vg.setFillColor("#2c1b22")
      vg.beginPath()
      vg.moveTo(0, -14.2); vg.lineTo(-7.8, -6.5); vg.lineTo(-6.8, 3.8); vg.lineTo(0, 7.6); vg.closePath(); vg.fill()
      vg.setFillColor("#130a0e")
      vg.beginPath()
      vg.moveTo(0, -14.2); vg.lineTo(7.8, -6.5); vg.lineTo(6.8, 3.8); vg.lineTo(0, 7.6); vg.closePath(); vg.fill()
      vg.beginPath()
      vg.moveTo(0, -14.2); vg.lineTo(7.8, -6.5); vg.lineTo(6.8, 3.8); vg.lineTo(0, 7.6)
      vg.lineTo(-6.8, 3.8); vg.lineTo(-7.8, -6.5); vg.closePath()
      vg.setStrokeColor("#dfd0af"); vg.setLineWidth(0.95); vg.stroke()

      -- Dorsal bone ridge
      vg.setStrokeColor(200/255, 245/255, 96/255, 0.72 + pulse * 0.25); vg.setLineWidth(1.1)
      vg.beginPath(); vg.moveTo(0, -13.6); vg.lineTo(0, -3.5); vg.stroke()

      -- 6 acid-gold viper eyes (3 slanted V pairs)
      local eyes = {
        { -2.7, -2.8, 1.85 }, { 2.7, -2.8, 1.85 },
        { -5.0, -5.2, 1.45 }, { 5.0, -5.2, 1.45 },
        { -6.5, -7.8, 1.15 }, { 6.5, -7.8, 1.15 },
      }
      for i = 1, 6 do
        local ex, ey, er = eyes[i][1], eyes[i][2], eyes[i][3]
        vg.setFillColor(200/255, 245/255, 96/255, 0.85 + pulse * 0.15)
        vg.fillCircle(ex, ey, er, 10)
        vg.setFillColor("#fffde0")
        vg.fillCircle(ex - er * 0.25, ey - er * 0.25, er * 0.42, 8)
      end

      -- Abyssal throat & 2 dripping bile chelicerae
      local jOpen = 1.6 + speak * 3.8
      vg.setFillColor("#1a090e")
      vg.fillCircle(0, 6.2 + jOpen * 0.25, 4.4 + jOpen * 0.35, 14)

      for _, side in ipairs({ -1, 1 }) do
        local tipY = 8.4 + jOpen * 0.55
        vg.setFillColor("#dfd0af")
        vg.beginPath()
        vg.moveTo(side * 1.4, 4.2); vg.lineTo(side * 3.2, 4.8); vg.lineTo(side * 2.0, tipY); vg.closePath(); vg.fill()
        vg.setFillColor(200/255, 245/255, 96/255, 0.95)
        vg.fillCircle(side * 2.0, tipY + 0.8 + (pulse * 0.9), 1.05, 8)

        -- Outer upper hooked jaw
        vg.beginPath()
        vg.moveTo(side * 4.2, 3.2)
        vg.quadraticCurveTo(side * (9.5 + jOpen * 0.8), 6.2, side * (8.2 + jOpen * 0.65), 11.8 + jOpen * 0.35)
        vg.quadraticCurveTo(side * (5.6 + jOpen * 0.45), 9.0, side * 3.4, 5.4)
        vg.closePath()
        vg.setFillColor("#f0e4c8"); vg.fill()
        vg.setStrokeColor("#0b0608"); vg.setLineWidth(1.1); vg.stroke()

        -- Outer lower hooked jaw
        vg.beginPath()
        vg.moveTo(side * 2.6, 6.6 + jOpen * 0.4)
        vg.quadraticCurveTo(side * (5.8 + jOpen * 0.4), 10.6 + jOpen * 0.6, side * (4.0 + jOpen * 0.25), 13.8 + jOpen * 0.55)
        vg.quadraticCurveTo(side * 2.2, 11.2 + jOpen * 0.45, side * 1.6, 7.6 + jOpen * 0.4)
        vg.closePath()
        vg.setFillColor("#c9b896"); vg.fill()
        vg.setStrokeColor("#0b0608"); vg.setLineWidth(1.0); vg.stroke()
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

-- Draw clean Inter-Bold subtitle (no background plate) with animated boss head icon on the left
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
