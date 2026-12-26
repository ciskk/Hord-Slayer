-- Grim Cyber-Gothic Defeat Modal 1:1 (Game Over)
-- Exact parity with index.html, css/screens/game-over.css & src/ui/modals/gameOverModal.js:
-- Translucent necrotic overlay over blurred arena+HUD, colossal 560px phantom mist backdrop,
-- baked HTML5 SVG death skull w/ glowing golden eyes & levitation, clean thin-line eyebrow,
-- ALL 81 verdicts (0..80), exact HTML5 cascade timings + cubic ease-out count-up (t >= 1.65s),
-- bestiary-backed dossier w/ cyan eye + gold Codex title, 5 icon metrics (2+2+full mobile),
-- Fallen Arsenal w/ 5-pt gold star + weapon icons + inner level pill, Record/Achievements cards,
-- custom diagonal crimson Rebirth button w/ golden phoenix icon & pulsing glow.

local theme = require("src.ui.theme")
local icons = require("src.ui.icons")
local widgets = require("src.ui.widgets")
local modalWidgets = require("src.ui.modals.modalWidgets")
local vg = require("src.render.vg")
local i18n = require("src.core.i18n")
local progression = require("src.systems.progression")
local hordeRenderer = require("src.render.hordeRenderer")

local M = {}
M.VERDICT_COUNT = 81

local max = math.max
local min = math.min
local floor = math.floor
local cos = math.cos
local pi = math.pi

local clock = 0
local openTime = 0
local verdictIdx = 0

-- Precompiled gradients (zero per-frame GC)
local DOSSIER_BG_STOPS = vg.compileStops({
  { 0.0, "rgba(25, 7, 10, 0.82)" },
  { 1.0, "rgba(12, 3, 6, 0.90)" },
})
local ARSENAL_BG_STOPS = vg.compileStops({
  { 0.0, "rgba(20, 6, 9, 0.75)" },
  { 1.0, "rgba(10, 3, 5, 0.85)" },
})
local RECORD_BG_STOPS = vg.compileStops({
  { 0.0, "rgba(35, 26, 15, 0.95)" },
  { 1.0, "rgba(18, 14, 10, 0.98)" },
})
local REBIRTH_BG_STOPS = vg.compileStops({
  { 0.0, "rgba(192, 57, 43, 1.0)" },
  { 0.5, "rgba(139, 0, 0, 1.0)" },
  { 1.0, "rgba(74, 0, 0, 1.0)" },
})
local REBIRTH_HOVER_STOPS = vg.compileStops({
  { 0.0, "rgba(218, 72, 56, 1.0)" },
  { 0.5, "rgba(165, 12, 12, 1.0)" },
  { 1.0, "rgba(96, 8, 8, 1.0)" },
})
local REBIRTH_GLOW_STOPS = vg.compileStops({
  { 0.0, "rgba(255, 255, 255, 0.22)" },
  { 0.7, "rgba(255, 255, 255, 0.0)" },
  { 1.0, "rgba(255, 255, 255, 0.0)" },
})
local EMBLEM_GRAD_STOPS = vg.compileStops({
  { 0.0, "rgba(231, 76, 60, 0.25)" },
  { 1.0, "rgba(10, 2, 4, 0.90)" },
})

local COL_WHITE     = { 1.0, 1.0, 1.0, 1.0 }
local COL_GOLD      = { 241/255, 196/255, 15/255, 1.0 }
local COL_WARM_GOLD = { 255/255, 209/255, 102/255, 1.0 }
local COL_CRIMSON   = { 255/255, 71/255, 87/255, 1.0 }
local COL_BADGE_TXT = { 255/255, 118/255, 117/255, 1.0 }
local COL_MUTED     = { 140/255, 148/255, 168/255, 1.0 }
local COL_LABEL_DIM = { 99/255, 110/255, 114/255, 1.0 }
local COL_TAC_TEXT  = { 200/255, 214/255, 229/255, 1.0 }
local COL_CYAN      = { 0.0, 245/255, 212/255, 1.0 }
local COL_ARS_LBL   = { 164/255, 176/255, 190/255, 1.0 }
local COL_ARS_NAME  = { 203/255, 213/255, 225/255, 1.0 }
local COL_ARS_EVO   = { 254/255, 240/255, 138/255, 1.0 }
local COL_ICON_LT   = { 236/255, 240/255, 241/255, 1.0 }
local COL_REC_TEXT  = { 241/255, 245/255, 249/255, 1.0 }

local function hexToRgb(hex, fbR, fbG, fbB)
  if type(hex) ~= "string" then return fbR or 1, fbG or 0.28, fbB or 0.34 end
  local h = hex:gsub("#", "")
  if #h == 6 then
    local r = tonumber(h:sub(1, 2), 16)
    local g = tonumber(h:sub(3, 4), 16)
    local b = tonumber(h:sub(5, 6), 16)
    if r and g and b then return r / 255, g / 255, b / 255 end
  end
  return fbR or 1, fbG or 0.28, fbB or 0.34
end

local _linDesc = {
  type = 1, x0 = 0, y0 = 0, x1 = 1, y1 = 1, r0 = 0, r1 = 0,
  stopCount = 2, stops = nil, colors = nil, stopsId = 0,
}
local _radDesc = {
  type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1,
  stopCount = 2, stops = nil, colors = nil, stopsId = 0,
}

local function fillRoundedLinearGrad(x, y, w, h, r, x0, y0, x1, y1, comp, alpha)
  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha or 1.0)
  _linDesc.x0, _linDesc.y0, _linDesc.x1, _linDesc.y1 = x0, y0, x1, y1
  _linDesc.stopCount = comp.stopCount
  _linDesc.stops = comp.stops
  _linDesc.colors = comp.colors
  _linDesc.stopsId = comp.stopsId
  vg.setFillGradient(_linDesc)
  vg.roundRect("fill", x, y, w, h, r)
  vg.setFillGradient(nil)
  vg.pop()
end

local function fillRoundedRadialGrad(x, y, w, h, r, cx, cy, rad, comp, alpha)
  vg.push()
  vg.setIdentity()
  vg.setAlpha(alpha or 1.0)
  _radDesc.x0, _radDesc.y0, _radDesc.r0 = cx, cy, 0
  _radDesc.x1, _radDesc.y1, _radDesc.r1 = cx, cy, max(1, rad)
  _radDesc.stopCount = comp.stopCount
  _radDesc.stops = comp.stops
  _radDesc.colors = comp.colors
  _radDesc.stopsId = comp.stopsId
  vg.setFillGradient(_radDesc)
  vg.roundRect("fill", x, y, w, h, r)
  vg.setFillGradient(nil)
  vg.pop()
end

function M.reset(world)
  clock = 0
  openTime = 0
  verdictIdx = floor(love.math.random(0, M.VERDICT_COUNT - 1))
  if world and world.deathSeq then
    world.deathSeq.active = false
  end
end

function M.onOpen()
  clock = 0
  openTime = 0
  verdictIdx = floor(love.math.random(0, M.VERDICT_COUNT - 1))
end

function M.setVerdictIndex(idx)
  verdictIdx = max(0, min(M.VERDICT_COUNT - 1, floor(idx or 0)))
end

function M.setDeterministicTime(t)
  clock = t or 3.0
  openTime = t or 3.0
end

function M.getOverlayAlpha()
  return modalWidgets.easeOutCubic(min(1, max(0, openTime / 1.1)))
end

function M.update(dt)
  local d = dt or 0.016
  clock = clock + d
  openTime = openTime + d
end

local function countUpValue(target, startAt, duration)
  local raw = (openTime - startAt) / max(0.001, duration)
  if raw >= 1 then return target end
  if raw <= 0 then return 0 end
  return floor(target * modalWidgets.easeOutCubic(raw) + 0.5)
end

-- Exact HTML5 .death-eyebrow: fading 1px gold line + gold Cinzel text + fading 1px gold line (NO diamonds)
local function drawHtmlEyebrow(cx, y, maxW, text, fontSize, alpha)
  local a = alpha or 1
  local f = theme.font("cinzel", fontSize, 700)
  local tr = (fontSize >= 11) and 3.4 or 2.2
  local txtW = theme.measureTrackedText(text, f, tr)
  local gap = 12
  local totalW = min(maxW, 420)
  local lineW = max(18, (totalW - txtW - gap * 2) * 0.5)
  local lineY = y + f:getHeight() * 0.5
  local leftX = cx - txtW * 0.5 - gap - lineW
  local rightX = cx + txtW * 0.5 + gap

  -- Fading horizontal gold lines (6 smooth segments per side)
  local segs = 6
  love.graphics.setLineWidth(1.0)
  for s = 0, segs - 1 do
    local t0 = s / segs
    local t1 = (s + 1) / segs
    local mid = (t0 + t1) * 0.5
    love.graphics.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.50 * mid * a)
    love.graphics.line(leftX + lineW * t0, lineY, leftX + lineW * t1, lineY)
    love.graphics.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.50 * (1 - mid) * a)
    love.graphics.line(rightX + lineW * t0, lineY, rightX + lineW * t1, lineY)
  end

  local glowCol = { COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.45 * a }
  theme.drawShadowedText(text, cx - txtW * 0.5 - 24, y, txtW + 48, f, { COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], a }, "center", {
    dropShadow = { dx = 0, dy = 1, alpha = 0.75, color = { 0, 0, 0 } },
    glow = { color = glowCol, radius = 2.0, alpha = 0.25, passes = 4 },
    tracking = tr,
  })
  return f:getHeight()
end

-- Exact HTML5 killer glyphs matching resolveDeathTacticsAndIcon in gameOverModal.js
local function drawKillerGlyph(kind, cx, cy, sz, colHex, alpha)
  local a = alpha or 1
  local r, g, b = hexToRgb(colHex, 1.0, 0.28, 0.34)
  if kind == "boss_crown" then
    icons.drawUi("boss_crown", cx, cy, sz * 1.15, COL_WARM_GOLD[1], COL_WARM_GOLD[2], COL_WARM_GOLD[3], a)
  elseif kind == "MINIBOSS_SKULL" then
    icons.drawUi("skull", cx, cy, sz * 1.08, 230/255, 126/255, 34/255, a)
  elseif kind == "BAT" then
    vg.push(); vg.setIdentity(); vg.translate(cx, cy); vg.scale(sz / 24, sz / 24); vg.translate(-12, -12)
    vg.setAlpha(a); vg.setFillColor(r, g, b, 1)
    vg.beginPath()
    vg.moveTo(12, 5); vg.lineTo(5, 7); vg.lineTo(1, 6); vg.lineTo(3, 12); vg.lineTo(8, 16)
    vg.lineTo(12, 14); vg.lineTo(16, 16); vg.lineTo(21, 12); vg.lineTo(23, 6); vg.lineTo(19, 7)
    vg.closePath(); vg.fill()
    vg.setFillColor(0.06, 0.02, 0.03, 1)
    vg.fillCircle(9.8, 10.6, 1.35, 10); vg.fillCircle(14.2, 10.6, 1.35, 10)
    vg.pop()
  elseif kind == "GOLEM" then
    vg.push(); vg.setIdentity(); vg.translate(cx, cy); vg.scale(sz / 24, sz / 24); vg.translate(-12, -12)
    vg.setAlpha(a); vg.setFillColor(r, g, b, 1)
    vg.roundRect("fill", 3, 4, 18, 16, 2)
    vg.setFillColor(0.06, 0.02, 0.03, 1)
    vg.beginPath(); vg.moveTo(7, 7); vg.lineTo(12, 10.5); vg.lineTo(17, 7); vg.lineTo(17, 9); vg.lineTo(12, 12.2); vg.lineTo(7, 9); vg.closePath(); vg.fill()
    vg.fillCircle(12, 16, 2.8, 14)
    vg.pop()
  elseif kind == "EXPLODER" then
    vg.push(); vg.setIdentity(); vg.translate(cx, cy); vg.scale(sz / 24, sz / 24); vg.translate(-12, -12)
    vg.setAlpha(a); vg.setFillColor(r, g, b, 1)
    vg.fillCircle(12, 12, 10, 22)
    vg.setFillColor(0.06, 0.02, 0.03, 1)
    vg.fillRect(11, 7, 2, 5.5); vg.fillRect(11, 14.5, 2, 2.2)
    vg.pop()
  elseif kind == "SHOOTER" or kind == "PROJECTILE" then
    local cr, cg, cb = r, g, b
    if kind == "PROJECTILE" then cr, cg, cb = 155/255, 89/255, 182/255 end
    vg.push(); vg.setIdentity(); vg.translate(cx, cy); vg.scale(sz / 24, sz / 24); vg.translate(-12, -12)
    vg.setAlpha(a); vg.setStrokeColor(cr, cg, cb, 1); vg.setFillColor(cr, cg, cb, 1); vg.setLineWidth(2)
    vg.strokeCircle(12, 12, 8, 22); vg.fillCircle(12, 12, 3.2, 12)
    vg.beginPath()
    vg.moveTo(12, 2); vg.lineTo(12, 6); vg.moveTo(12, 18); vg.lineTo(12, 22)
    vg.moveTo(2, 12); vg.lineTo(6, 12); vg.moveTo(18, 12); vg.lineTo(22, 12)
    vg.stroke()
    vg.pop()
  elseif kind == "SHIELDED" then
    vg.push(); vg.setIdentity(); vg.translate(cx, cy); vg.scale(sz / 24, sz / 24); vg.translate(-12, -12)
    vg.setAlpha(a); vg.setFillColor(r, g, b, 1)
    vg.beginPath(); vg.moveTo(12, 2); vg.lineTo(4, 5); vg.lineTo(4, 12); vg.lineTo(12, 22); vg.lineTo(20, 12); vg.lineTo(20, 5); vg.closePath(); vg.fill()
    vg.setFillColor(0.06, 0.02, 0.03, 1); vg.fillCircle(12, 11.5, 3.6, 14)
    vg.pop()
  elseif kind == "HAZARD" then
    vg.push(); vg.setIdentity(); vg.translate(cx, cy); vg.scale(sz / 24, sz / 24); vg.translate(-12, -12)
    vg.setAlpha(a); vg.setFillColor(231/255, 76/255, 60/255, 1)
    vg.beginPath(); vg.moveTo(12, 2); vg.lineTo(23, 21); vg.lineTo(1, 21); vg.closePath(); vg.fill()
    vg.setFillColor(0.06, 0.02, 0.03, 1); vg.fillRect(11, 9.5, 2, 5); vg.fillRect(11, 16, 2, 2.2)
    vg.pop()
  else
    icons.drawUi("skull", cx, cy, sz * 1.08, r, g, b, a)
  end
end

local function resolveKillerPresentation(k)
  local kid = k.id or "ZOMBIE"
  local cat = k.category or "HORDE"
  local entry = progression.getBestiaryEntry and progression.getBestiaryEntry(kid) or nil

  local title = k.name or i18n.t("match.death.horde")
  local subtitle = nil
  local tactic = nil
  local colorHex = k.color or (cat == "BOSS" and "#8e44ad" or (cat == "MINIBOSS" and "#e67e22" or "#ff4757"))
  local threatText = nil
  local catLabel = nil
  local glyphKind = "skull"

  if entry then
    local nameKey = "creatures." .. kid .. ".name"
    local nm = i18n.t(nameKey)
    if nm and nm ~= nameKey then
      title = k.isElite and (nm .. " (Elite)") or nm
    end
    local subKey = "creatures." .. kid .. ".title"
    local sb = i18n.t(subKey)
    if sb and sb ~= subKey then subtitle = sb end
    local tacKey = "creatures." .. kid .. ".tactics"
    local tc = i18n.t(tacKey)
    if tc and tc ~= tacKey then tactic = tc end
    if entry.color and entry.color ~= "" then colorHex = entry.color end
    local th = entry.threat or ((entry.category == "BOSS") and 5 or ((entry.category == "MINIBOSS") and 4 or 3))
    threatText = i18n.t("match.death.threat", { number = th })
    if entry.category == "BOSS" then
      catLabel = i18n.t("match.death.boss")
      glyphKind = "boss_crown"
    elseif entry.category == "MINIBOSS" then
      catLabel = i18n.t("match.death.mini")
      glyphKind = "MINIBOSS_SKULL"
    else
      catLabel = i18n.t("match.death.abomination")
      if kid == "BAT" then glyphKind = "BAT"
      elseif kid == "GOLEM" then glyphKind = "GOLEM"
      elseif kid == "EXPLODER" then glyphKind = "EXPLODER"
      elseif kid == "SHOOTER" or kid == "SNIPER_CULTIST" then glyphKind = "SHOOTER"
      elseif kid == "SHIELDED" or kid == "PHALANX_LEADER" then glyphKind = "SHIELDED"
      else glyphKind = "skull" end
    end
  else
    if kid == "VAMPIRE_GARGOYLE" then
      title = k.isElite and "Gárgula Vampírica (Elite)" or "Gárgula Vampírica"
      subtitle = "Sentinela Alada do Lorde"
      catLabel = i18n.t("match.death.abomination")
      threatText = i18n.t("match.death.threat", { number = 3 })
      colorHex = "#ff4757"
      tactic = "Esquive dos mergulhos rasantes e dos fragmentos de sangue disparados em arco. Elimine as gárgulas rapidamente para não ser encurralado durante a fúria do Lorde."
      glyphKind = "BAT"
    elseif cat == "BOSS" then
      catLabel = i18n.t("match.death.boss")
      threatText = i18n.t("match.death.apocalypse")
      subtitle = i18n.t("match.death.sovereign")
      tactic = i18n.t("match.death.tipBoss")
      glyphKind = "boss_crown"
    elseif cat == "MINIBOSS" then
      catLabel = i18n.t("match.death.mini")
      threatText = i18n.t("match.death.devastating")
      subtitle = i18n.t("match.death.terror")
      tactic = i18n.t("match.death.tipMini")
      glyphKind = "MINIBOSS_SKULL"
    elseif cat == "PROJECTILE" then
      catLabel = i18n.t("match.death.projectile")
      threatText = i18n.t("match.death.ranged")
      subtitle = i18n.t("match.death.spawn")
      tactic = i18n.t("match.death.tipProjectile")
      glyphKind = "PROJECTILE"
    elseif cat == "HAZARD" then
      catLabel = i18n.t("match.death.hazard")
      threatText = i18n.t("match.death.dot")
      subtitle = i18n.t("match.death.spawn")
      tactic = i18n.t("match.death.tipHazard")
      glyphKind = "HAZARD"
    else
      catLabel = i18n.t("match.death.abomination")
      threatText = i18n.t("match.death.swarm")
      subtitle = i18n.t("match.death.spawn")
      tactic = i18n.t("match.death.tipHorde")
      glyphKind = "skull"
    end
  end

  if not tactic or tactic == "" then
    tactic = i18n.t("match.death.tipHorde")
  end

  local rawAtk = tostring(k.attackSource or "MELEE")
  local atkLabel = (rawAtk:upper() == "MELEE") and i18n.t("match.death.melee") or rawAtk:upper()

  return title, subtitle, tactic, catLabel, threatText, glyphKind, colorHex, atkLabel
end

function M.draw(world, player, playerMod, viewW, viewH, onRebirth)
  if not world or not world.isGameOver then return end
  local lg = love.graphics
  local isMobile = (viewW <= 640)
  local isNarrow = (viewW <= 420)
  local eq = playerMod.getPauseEquipment(player)

  -- Translucent necrotic overlay (fades in over 1.1s over blurred arena + HUD)
  local overlayA = M.getOverlayAlpha()
  modalWidgets.drawModalBackdrop(viewW, viewH, "gameover", overlayA)
  modalWidgets.drawDeathPhantomBackdrop(viewW, viewH, clock, overlayA)

  local padX = isMobile and 14 or 24
  local boxW = isMobile and (viewW - padX * 2) or min(740, viewW - padX * 2)
  local boxX = (viewW - boxW) * 0.5
  local cx = viewW * 0.5

  -- Measure section heights matching CSS clamp() sizes, with gentle auto-fit on short viewports
  local skullSz = isMobile and max(88, min(114, viewW * 0.25)) or max(112, min(142, viewW * 0.11))
  local verdictStr = modalWidgets.upperPt(i18n.t("match.death.verdict." .. tostring(verdictIdx)))
  local vFontSz = isMobile and (isNarrow and 18 or 20) or 30
  local vFont = theme.font("deco", vFontSz, 900)
  local vMaxW = min(viewW - 36, 740)
  local _, vLines = vFont:getWrap(verdictStr, vMaxW)
  local vLineCount = max(1, min(3, #vLines))
  local vLineH = floor(vFontSz * 1.18 + 0.5)
  local vBlockH = vLineCount * vLineH

  local k = world.killerInfo or { id = "ZOMBIE", name = "A Horda do Abismo", category = "HORDE", attackSource = "MELEE", damage = 32, pctHp = 40 }
  local killerTitle, killerSub, tacticTxt, catLabel, threatText, glyphKind, killerColorHex, atkLabel = resolveKillerPresentation(k)
  local kR, kG, kB = hexToRgb(killerColorHex, 231/255, 76/255, 60/255)

  -- Two-band Dossier Card measurements:
  -- Band 1: Animated killer preview square (left) + crisp identity metadata (right, even on mobile)
  -- Band 2: Full-width Codex Tactic box (large legible advice text, zero truncation)
  local pedSz = isNarrow and 76 or (isMobile and 84 or 104)
  local dosPadX = isMobile and 14 or 20
  local dosPadY = isMobile and 12 or 14
  local idGapX = isMobile and 12 or 18
  local idColX = boxX + dosPadX + pedSz + idGapX
  local idColW = max(120, boxX + boxW - dosPadX - idColX)
  local bandGap = isMobile and 10 or 12

  local fBadge = theme.font("cinzel", isMobile and 9.5 or 10, 800)
  local fThr = theme.font("outfit", isMobile and 10 or 11, 700)
  local fExec = theme.font("outfit", isMobile and 9.5 or 10.5, 600)
  local fKName = theme.font("cinzel", isNarrow and 17.5 or (isMobile and 19 or 23), 800)
  local fSub = theme.font("italic", isMobile and 11.5 or 12.5, 600)
  local fMeta = theme.font("outfit", isMobile and 10 or 11, 700)
  local fVal = theme.font("outfit", isMobile and 11 or 12, 700)
  local fDmg = theme.font("outfit", isMobile and 11 or 12, 800)
  local dmgStr = i18n.t("match.death.damage", { amount = floor(k.damage or 0), percent = floor(k.pctHp or 0) })
  local sepTxt = "  •  "
  local atkSegW = fMeta:getWidth("GOLPE FATAL ") + fVal:getWidth(atkLabel)
  local dmgSegW = fMeta:getWidth("DANO LETAL ") + fDmg:getWidth(dmgStr)
  local metaSingleW = atkSegW + fMeta:getWidth(sepTxt) + dmgSegW
  local metaTwoLine = (metaSingleW > idColW)
  local metaRowH = metaTwoLine and (isMobile and 32 or 35) or (isMobile and 17 or 19)

  local badgeH = 20
  local _, kNameLines = fKName:getWrap(killerTitle, idColW)
  local kNameLineH = floor(fKName:getHeight() * 1.06 + 0.5)
  local kNameH = max(isMobile and 22 or 27, max(1, #kNameLines) * kNameLineH)
  local kSubH = 0
  if killerSub and killerSub ~= "" then
    local _, kSubLines = fSub:getWrap(killerSub, idColW)
    kSubH = max(isMobile and 16 or 18, max(1, #kSubLines) * floor(fSub:getHeight() * 1.08 + 0.5))
  end
  local idBlockH = badgeH + 6 + 14 + kNameH + kSubH + 3 + metaRowH
  local band1H = max(pedSz, idBlockH)

  -- Full-width Codex advice box (NEVER shrinks font during auto-fit!)
  local tacW = boxW - dosPadX * 2
  local tacFont = theme.font("outfit", isMobile and 13.5 or 15, 400)
  local tacLineH = floor(tacFont:getHeight() * 1.22 + 0.5)
  local _, tacLines = tacFont:getWrap(tacticTxt, max(100, tacW - 28))
  local tacLineCount = max(1, #tacLines)
  local tacHeaderH = isMobile and 27 or 29
  local tacPadBot = isMobile and 8 or 10
  local tacBoxH = tacHeaderH + tacLineCount * tacLineH + tacPadBot
  local dosH = dosPadY * 2 + band1H + bandGap + tacBoxH

  local metricsH = isMobile and (50 * 2 + 6 + 40) or 58
  local hasWeapons = (eq.weapons and #eq.weapons > 0)
  local arsH = hasWeapons and (isMobile and 58 or 38) or 0

  local res = world.runResult
  local hasRecord = (res and res.isNewRecord == true)
  local newAchList = (res and res.newlyUnlocked) or {}
  local hasAch = (#newAchList > 0)
  local fRecBody = theme.font("outfit", isMobile and 11.5 or 12, 400)
  local recBodyTxt = hasRecord and i18n.t("match.results.recordScore", { number = i18n.formatNumber(res.score or 0) }) or ""
  local recLineCount = 1
  if hasRecord then
    local _, rWrapped = fRecBody:getWrap(recBodyTxt, max(40, boxW - 28))
    recLineCount = max(1, #rWrapped)
  end
  local recCardH = hasRecord and (25 + recLineCount * (isMobile and 15.5 or 16.5) + 9) or 0
  local achLinesCount = min(3, #newAchList)
  local fAchTitleMeasure = theme.font("outfit", isMobile and 11.5 or 12, 700)
  local fAchDescMeasure = theme.font("outfit", isMobile and 11.5 or 12, 400)
  local achRowHeights = {}
  local achTotalTextH = 0
  for ai = 1, achLinesCount do
    local a = newAchList[ai]
    local aTitle = i18n.t("achievements." .. a.id .. ".title") .. ": "
    local aDesc = i18n.t("achievements." .. a.id .. ".description")
    local twA = fAchTitleMeasure:getWidth(aTitle)
    local _, wrapped = fAchDescMeasure:getWrap(aDesc, max(40, boxW - 28 - twA))
    local nLines = max(1, #wrapped)
    local rh = nLines * (isMobile and 15.5 or 16.5)
    achRowHeights[ai] = rh
    achTotalTextH = achTotalTextH + rh + ((ai > 1) and 3 or 0)
  end
  local achCardH = hasAch and (27 + achTotalTextH + 9) or 0
  local honorsGap = (hasRecord and hasAch) and 6 or 0
  local honorsTotalH = recCardH + honorsGap + achCardH

  local btnH = isMobile and 46 or 48
  local gap = isMobile and 9 or 10
  local eyebrowH = isMobile and 14 or 15
  local skullGap = 6

  local availH = viewH - (isMobile and 16 or 18)
  local gapCount = 3 + (arsH > 0 and 1 or 0) + (honorsTotalH > 0 and 1 or 0)
  local fixedH = eyebrowH + 4 + vBlockH + metricsH + arsH + honorsTotalH + btnH
  local rawTotal = (skullSz + skullGap) + dosH + fixedH + gap * gapCount

  local drawSkullSz = skullSz
  local drawGap = gap
  local drawDosPadY = dosPadY
  local drawBandGap = bandGap
  local drawDosH = dosH
  if rawTotal > availH then
    local deficit = rawTotal - availH
    -- 1. Gently tighten inter-section gaps (down to 6px)
    local maxGapCut = max(0, (gap - 6) * gapCount)
    local gapCut = min(deficit, maxGapCut)
    drawGap = max(6, gap - gapCut / gapCount)
    deficit = deficit - gapCut
    -- 2. Smoothly scale skull down (72px desktop / 68px mobile floor)
    if deficit > 0 then
      local minSkull = isMobile and 68 or 72
      local skullCut = min(deficit, max(0, skullSz - minSkull))
      drawSkullSz = floor(skullSz - skullCut)
      deficit = deficit - skullCut
    end
    -- 3. Trim dossier vertical padding & band gap (NEVER shrink tacFont or tacBoxH!)
    if deficit > 0 then
      local minPadY = isMobile and 8 or 9
      local padCut = min(deficit, max(0, (dosPadY - minPadY) * 2))
      drawDosPadY = dosPadY - padCut * 0.5
      deficit = deficit - padCut
    end
    if deficit > 0 then
      local minBg = 8
      local bgCut = min(deficit, max(0, bandGap - minBg))
      drawBandGap = bandGap - bgCut
      deficit = deficit - bgCut
    end
    -- 4. Step down verdict title font modestly if still overflowing (e.g. BOSS_3 399-char tactic + honors)
    if deficit > 0 then
      local minVF = isMobile and 15 or 23
      while deficit > 0 and vFontSz > minVF do
        local prevBH = vBlockH
        vFontSz = vFontSz - 1
        vFont = theme.font("deco", vFontSz, 900)
        _, vLines = vFont:getWrap(verdictStr, vMaxW)
        vLineCount = max(1, min(3, #vLines))
        vLineH = floor(vFontSz * 1.18 + 0.5)
        vBlockH = vLineCount * vLineH
        deficit = deficit - max(0, prevBH - vBlockH)
      end
    end
    drawDosH = drawDosPadY * 2 + band1H + drawBandGap + tacBoxH
  end

  local totalFitted = (drawSkullSz + skullGap) + eyebrowH + 4 + vBlockH + drawGap + drawDosH + drawGap + metricsH
    + (arsH > 0 and (drawGap + arsH) or 0)
    + (honorsTotalH > 0 and (drawGap + honorsTotalH) or 0)
    + drawGap + btnH
  local curY = max(isMobile and 8 or 9, (viewH - totalFitted) * 0.5)

  -- Header Group (.death-header-group: delay 0.35s, dur 1.1s)
  local hA, hDy = modalWidgets.cascade(openTime, 0.35, 1.10, 14)
  if hA > 0.005 then
    local skullCY = curY + hDy + drawSkullSz * 0.5
    modalWidgets.drawDeathSigil(cx, skullCY, drawSkullSz, clock, hA)
    local eyY = curY + hDy + drawSkullSz + skullGap
    drawHtmlEyebrow(cx, eyY, boxW, "SENTENÇA DAS PROFUNDEZAS", isMobile and 9.5 or 11, hA)
    local titleY = eyY + eyebrowH + 4
    for li = 1, vLineCount do
      theme.drawShadowedText(vLines[li], cx - vMaxW * 0.5, titleY + (li - 1) * vLineH, vMaxW, vFont, { 1.0, 1.0, 1.0, hA }, "center", {
        dropShadow = { dx = 2, dy = 3, alpha = 0.95, color = { 0, 0, 0 } },
        glow = { color = { 231/255, 76/255, 60/255 }, radius = 4.2, alpha = 0.52, passes = 8 },
        tracking = isMobile and 1.0 or 2.0,
      })
    end
  end
  curY = curY + drawSkullSz + skullGap + eyebrowH + 4 + vBlockH + drawGap

  -- Cause of Death Dossier Card (.death-cause-dossier: delay 0.85s, dur 0.95s)
  local dA, dDy = modalWidgets.cascade(openTime, 0.85, 0.95, 12)
  local dY = curY + dDy
  if dA > 0.005 then
    -- Outer dark drop shadow
    lg.setColor(0, 0, 0, 0.50 * dA)
    lg.rectangle("fill", boxX - 2, dY + 8, boxW + 4, drawDosH, 12, 12)
    -- Diagonal dark-crimson card fill
    fillRoundedLinearGrad(boxX, dY, boxW, drawDosH, 12, boxX, dY, boxX + boxW, dY + drawDosH, DOSSIER_BG_STOPS, dA)
    -- Subtle crimson glow & border
    lg.setColor(231/255, 76/255, 60/255, 0.14 * dA)
    lg.setLineWidth(3.0)
    lg.rectangle("line", boxX, dY, boxW, drawDosH, 12, 12)
    lg.setColor(231/255, 76/255, 60/255, 0.35 * dA)
    lg.setLineWidth(1.0)
    lg.rectangle("line", boxX, dY, boxW, drawDosH, 12, 12)

    -- Band 1 Left: Animated Attacking Killer Preview Square (.cause-killer-emblem)
    local pedX = boxX + dosPadX
    local pedY = dY + drawDosPadY + (band1H - pedSz) * 0.5
    local pedRad = isMobile and 10 or 12
    -- Outer tinted glow matching killerColor
    lg.setColor(kR, kG, kB, 0.22 * dA)
    lg.setLineWidth(4.0)
    lg.rectangle("line", pedX - 1, pedY - 1, pedSz + 2, pedSz + 2, pedRad, pedRad)
    fillRoundedRadialGrad(pedX, pedY, pedSz, pedSz, pedRad, pedX + pedSz * 0.5, pedY + pedSz * 0.5, pedSz * 0.72, EMBLEM_GRAD_STOPS, dA)

    -- Subtle inner arena floor ellipse
    lg.setColor(kR, kG, kB, 0.14 * dA)
    lg.ellipse("fill", pedX + pedSz * 0.5, pedY + pedSz * 0.78, pedSz * 0.36, pedSz * 0.11, 20)
    lg.setColor(kR, kG, kB, 0.28 * dA)
    lg.setLineWidth(1.0)
    lg.ellipse("line", pedX + pedSz * 0.5, pedY + pedSz * 0.78, pedSz * 0.36, pedSz * 0.11, 20)

    -- Clipped live stationary attacking creature (falls back to static glyph only for pure hazards)
    local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
    local clipped = theme.setSafeScissor(pedX + 2, pedY + 2, pedSz - 4, pedSz - 4)
    local drewMob = false
    if clipped then
      drewMob = hordeRenderer.drawAttackingPreviewCreature(k.id, {
        category = k.category,
        isElite = k.isElite,
        variant = k.variant,
        gargoyleVariant = k.gargoyleVariant,
        color = killerColorHex,
      }, pedX + pedSz * 0.5, pedY + pedSz * 0.5, pedSz, clock, dA)
    end
    if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
    if not drewMob then
      drawKillerGlyph(glyphKind, pedX + pedSz * 0.5, pedY + pedSz * 0.5, pedSz * 0.46, killerColorHex, dA)
    end

    -- Crisp killer-colored border drawn cleanly ON TOP after releasing scissor
    lg.setColor(kR, kG, kB, 0.68 * dA)
    lg.setLineWidth(1.5)
    lg.rectangle("line", pedX, pedY, pedSz, pedSz, pedRad, pedRad)

    -- Band 1 Right: Killer Identity Metadata
    local tx = idColX
    local tw = idColW
    local rowY = dY + drawDosPadY + (band1H - idBlockH) * 0.5

    -- Category sharp badge (4px radius) + warning triangle + threat text
    local catUp = modalWidgets.upperPt(catLabel)
    local bw = fBadge:getWidth(catUp) + 14
    local thrUp = modalWidgets.upperPt(threatText)
    lg.setColor(231/255, 76/255, 60/255, 0.20 * dA)
    lg.rectangle("fill", tx, rowY, bw, badgeH, 4, 4)
    lg.setColor(231/255, 76/255, 60/255, 0.55 * dA)
    lg.setLineWidth(1.0)
    lg.rectangle("line", tx, rowY, bw, badgeH, 4, 4)
    lg.setFont(fBadge)
    lg.setColor(COL_BADGE_TXT[1], COL_BADGE_TXT[2], COL_BADGE_TXT[3], dA)
    lg.printf(catUp, tx, rowY + (badgeH - fBadge:getHeight()) * 0.5, bw, "center")
    local thrIcX = tx + bw + 14
    if thrIcX + 10 + fThr:getWidth(thrUp) <= tx + tw + 2 then
      icons.drawUi("warning", thrIcX, rowY + badgeH * 0.5, 13, 243/255, 156/255, 18/255, dA)
      lg.setFont(fThr)
      lg.setColor(COL_WARM_GOLD[1], COL_WARM_GOLD[2], COL_WARM_GOLD[3], dA)
      lg.print(thrUp, thrIcX + 9, rowY + (badgeH - fThr:getHeight()) * 0.5)
    end
    rowY = rowY + badgeH + 6

    -- EXECUTADO POR + Killer Name + Italic Title
    theme.drawTrackedText("EXECUTADO POR", tx, rowY, tw, fExec, { COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], dA }, "left", 1.2)
    rowY = rowY + 14

    theme.drawShadowedText(killerTitle, tx, rowY, tw, fKName, { 1, 1, 1, dA }, "left", {
      dropShadow = { dx = 0, dy = 1.5, alpha = 0.85, color = { 0, 0, 0 } },
      glow = { color = { 231/255, 76/255, 60/255 }, radius = 2.6, alpha = 0.35, passes = 4 },
    })
    rowY = rowY + kNameH

    if killerSub and killerSub ~= "" then
      lg.setFont(fSub)
      lg.setColor(COL_WARM_GOLD[1], COL_WARM_GOLD[2], COL_WARM_GOLD[3], 0.92 * dA)
      lg.printf(killerSub, tx, rowY, tw, "left")
      rowY = rowY + kSubH
    end
    rowY = rowY + 3

    -- Fatal attack & lethal damage (1 line if fits, clean 2-line wrap otherwise — never shrinks!)
    local mx = tx
    lg.setFont(fMeta); lg.setColor(COL_LABEL_DIM[1], COL_LABEL_DIM[2], COL_LABEL_DIM[3], dA)
    lg.print("GOLPE FATAL ", mx, rowY + 1)
    mx = mx + fMeta:getWidth("GOLPE FATAL ")
    lg.setFont(fVal); lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], dA)
    lg.print(atkLabel, mx, rowY)
    if metaTwoLine then
      local rowY2 = rowY + (isMobile and 16 or 17.5)
      lg.setFont(fMeta); lg.setColor(COL_LABEL_DIM[1], COL_LABEL_DIM[2], COL_LABEL_DIM[3], dA)
      lg.print("DANO LETAL ", tx, rowY2 + 1)
      lg.setFont(fDmg); lg.setColor(COL_CRIMSON[1], COL_CRIMSON[2], COL_CRIMSON[3], dA)
      lg.print(dmgStr, tx + fMeta:getWidth("DANO LETAL "), rowY2)
    else
      mx = mx + fVal:getWidth(atkLabel)
      lg.setFont(fMeta); lg.setColor(74/255, 21/255, 27/255, dA)
      lg.print(sepTxt, mx, rowY + 1)
      mx = mx + fMeta:getWidth(sepTxt)
      lg.setFont(fMeta); lg.setColor(COL_LABEL_DIM[1], COL_LABEL_DIM[2], COL_LABEL_DIM[3], dA)
      lg.print("DANO LETAL ", mx, rowY + 1)
      mx = mx + fMeta:getWidth("DANO LETAL ")
      lg.setFont(fDmg); lg.setColor(COL_CRIMSON[1], COL_CRIMSON[2], COL_CRIMSON[3], dA)
      lg.print(dmgStr, mx, rowY)
    end

    -- Band 2: Full-width Codex Tactic Box (large crisp text, zero truncation)
    local tacX = boxX + dosPadX
    local tacY = dY + drawDosPadY + band1H + drawBandGap
    lg.setColor(0, 0, 0, 0.48 * dA)
    lg.rectangle("fill", tacX, tacY, tacW, tacBoxH, 0, 6)
    lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], dA)
    lg.rectangle("fill", tacX, tacY, 3.0, tacBoxH)
    icons.drawUi("eye", tacX + 18, tacY + tacHeaderH * 0.52, isMobile and 15 or 17, COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], dA)
    local fTacTitle = theme.font("cinzel", isMobile and 10.5 or 11.5, 800)
    theme.drawTrackedText(modalWidgets.upperPt(i18n.t("match.results.tactic")), tacX + 32, tacY + (tacHeaderH - fTacTitle:getHeight()) * 0.52, tacW - 42, fTacTitle, { COL_WARM_GOLD[1], COL_WARM_GOLD[2], COL_WARM_GOLD[3], dA }, "left", 1.1)
    lg.setFont(tacFont)
    lg.setColor(224/255, 234/255, 245/255, 0.98 * dA)
    for li = 1, tacLineCount do
      lg.print(tacLines[li], tacX + 14, tacY + tacHeaderH + (li - 1) * tacLineH)
    end
  end
  curY = curY + drawDosH + drawGap

  -- 5 Metrics Stream (.death-metrics-stream: delay 1.35s, dur 0.90s, count-up starts at 1.65s)
  local mA, mDy = modalWidgets.cascade(openTime, 1.35, 0.90, 10)
  local mY = curY + mDy
  if mA > 0.005 then
    local shownKills = countUpValue(world.kills or 0, 1.65, 0.85)
    local shownSouls = countUpValue(progression.getGold() or 0, 1.65, 1.00)
    local metrics = {
      { lbl = i18n.t("match.results.survival"), val = theme.formatClock(world.seconds or 0), col = COL_WHITE,   icon = "timer",       icCol = COL_WARM_GOLD, glow = nil },
      { lbl = i18n.t("match.results.horde"),    val = i18n.t("contentUI.wave", { value1 = world.waveLevel or 1 }), col = COL_WHITE, icon = "wave_swords", icCol = COL_GOLD, glow = nil },
      { lbl = i18n.t("match.results.kills"),    val = i18n.formatNumber(shownKills), col = COL_CRIMSON, icon = "skull", icCol = COL_CRIMSON, glow = COL_CRIMSON },
      { lbl = i18n.t("match.results.power"),    val = i18n.t("match.pause.level", { number = player.level or 1 }), col = COL_WHITE, icon = "sparkle", icCol = COL_GOLD, glow = nil },
      { lbl = i18n.t("match.results.souls"),    val = i18n.formatNumber(shownSouls), col = COL_GOLD, icon = "soul_coin", icCol = COL_GOLD, glow = COL_GOLD },
    }
    local fLbl = theme.font("outfit", 10, 700)
    local fVal = theme.font("outfit", isMobile and 15.5 or 17, 800)

    local function drawPillCard(mx, my, mw, mh, m, horizontal)
      local hov = false
      if not isMobile then
        local px, py = love.mouse.getPosition()
        hov = (px >= mx and px <= mx + mw and py >= my and py <= my + mh)
      end
      local lift = hov and -2 or 0
      local py0 = my + lift
      lg.setColor(0, 0, 0, 0.40 * mA)
      lg.rectangle("fill", mx, py0 + 4, mw, mh, 8, 8)
      lg.setColor(18/255, 7/255, 10/255, 0.72 * mA)
      lg.rectangle("fill", mx, py0, mw, mh, 8, 8)
      -- Subtle top glass highlight line
      lg.setColor(1, 1, 1, 0.05 * mA)
      lg.line(mx + 8, py0 + 1, mx + mw - 8, py0 + 1)
      if hov then
        lg.setColor(231/255, 76/255, 60/255, 0.45 * mA)
      else
        lg.setColor(1, 1, 1, 0.08 * mA)
      end
      lg.setLineWidth(1.0)
      lg.rectangle("line", mx, py0, mw, mh, 8, 8)

      local lblUp = modalWidgets.upperPt(m.lbl)
      local icSz = 12
      if horizontal then
        icons.drawUi(m.icon, mx + 18, py0 + mh * 0.5, icSz, m.icCol[1], m.icCol[2], m.icCol[3], mA)
        lg.setFont(fLbl)
        lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], mA)
        lg.print(lblUp, mx + 29, py0 + (mh - fLbl:getHeight()) * 0.5)
        if m.glow then
          theme.drawShadowedText(m.val, mx, py0 + (mh - fVal:getHeight()) * 0.5, mw - 14, fVal, { m.col[1], m.col[2], m.col[3], mA }, "right", {
            glow = { color = m.glow, radius = 2.4, alpha = 0.28, passes = 4 },
          })
        else
          lg.setFont(fVal); lg.setColor(m.col[1], m.col[2], m.col[3], mA)
          lg.printf(m.val, mx, py0 + (mh - fVal:getHeight()) * 0.5, mw - 14, "right")
        end
      else
        local hdrW = icSz + 4 + theme.measureTrackedText(lblUp, fLbl, 0.7)
        local hx = mx + (mw - hdrW) * 0.5
        icons.drawUi(m.icon, hx + icSz * 0.5, py0 + 15, icSz, m.icCol[1], m.icCol[2], m.icCol[3], mA)
        theme.drawTrackedText(lblUp, hx + icSz + 4, py0 + 9, nil, fLbl, { COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], mA }, "left", 0.7)
        if m.glow then
          theme.drawShadowedText(m.val, mx + 4, py0 + 25, mw - 8, fVal, { m.col[1], m.col[2], m.col[3], mA }, "center", {
            glow = { color = m.glow, radius = 2.4, alpha = 0.28, passes = 4 },
          })
        else
          lg.setFont(fVal); lg.setColor(m.col[1], m.col[2], m.col[3], mA)
          lg.printf(m.val, mx + 4, py0 + 25, mw - 8, "center")
        end
      end
    end

    if isMobile then
      -- 1:1 mobile grid: 2x2 balanced + full-width horizontal ALMAS pill
      local mGap = 6
      local mw = (boxW - mGap) * 0.5
      for idx = 1, 4 do
        local ci = (idx - 1) % 2
        local ri = floor((idx - 1) / 2)
        drawPillCard(boxX + ci * (mw + mGap), mY + ri * (50 + mGap), mw, 50, metrics[idx], false)
      end
      drawPillCard(boxX, mY + (50 + mGap) * 2, boxW, 40, metrics[5], true)
    else
      local mGap = 8
      local mw = (boxW - 4 * mGap) / 5
      for idx = 1, 5 do
        drawPillCard(boxX + (idx - 1) * (mw + mGap), mY, mw, 58, metrics[idx], false)
      end
    end
  end
  curY = curY + metricsH + drawGap

  -- Fallen Arsenal Strip (.death-arsenal-container: delay 1.45s, dur 0.85s)
  if hasWeapons then
    local aA, aDy = modalWidgets.cascade(openTime, 1.45, 0.85, 10)
    local aY = curY + aDy
    if aA > 0.005 then
      fillRoundedLinearGrad(boxX, aY, boxW, arsH, 8, boxX, aY, boxX + boxW, aY + arsH, ARSENAL_BG_STOPS, aA)
      lg.setColor(231/255, 76/255, 60/255, 0.25 * aA)
      lg.setLineWidth(1.0)
      lg.rectangle("line", boxX, aY, boxW, arsH, 8, 8)

      local fArsHdr = theme.font("cinzel", 10, 800)
      local arsLbl = modalWidgets.upperPt(i18n.t("match.results.fallenArsenal"))
      if isMobile then
        local hdrW = 12 + 6 + theme.measureTrackedText(arsLbl, fArsHdr, 1.1)
        local hx = cx - hdrW * 0.5
        modalWidgets.drawStar5(hx + 6, aY + 14, 5.5, true, COL_WARM_GOLD, aA)
        theme.drawTrackedText(arsLbl, hx + 18, aY + 9, nil, fArsHdr, { COL_ARS_LBL[1], COL_ARS_LBL[2], COL_ARS_LBL[3], aA }, "left", 1.1)
      else
        modalWidgets.drawStar5(boxX + 18, aY + arsH * 0.5, 5.5, true, COL_WARM_GOLD, aA)
        theme.drawTrackedText(arsLbl, boxX + 30, aY + (arsH - fArsHdr:getHeight()) * 0.5, nil, fArsHdr, { COL_ARS_LBL[1], COL_ARS_LBL[2], COL_ARS_LBL[3], aA }, "left", 1.1)
      end

      local fChipName = theme.font("outfit", isMobile and 10 or 11, 600)
      local fChipLvl = theme.font("outfit", isMobile and 9 or 9.5, 800)
      local chipH = isMobile and 23 or 25
      local chipGap = isMobile and 4 or 6

      local chips = {}
      local totalChipsW = 0
      for idx = 1, #eq.weapons do
        local wItem = eq.weapons[idx]
        local wName = modalWidgets.resolveWeaponDisplayName(wItem, i18n.t("items." .. theme.itemKey(wItem.type) .. ".name"))
        local lvlTxt = wItem.evolved and "★" or i18n.t("match.pause.level", { number = wItem.level or 1 })
        local nameW = fChipName:getWidth(wName)
        local lvlW = fChipLvl:getWidth(lvlTxt) + 8
        local cw = 8 + 13 + 5 + nameW + 5 + lvlW + 6
        chips[idx] = { item = wItem, name = wName, lvlTxt = lvlTxt, nameW = nameW, lvlW = lvlW, cw = cw }
        totalChipsW = totalChipsW + cw + ((idx > 1) and chipGap or 0)
      end

      local drawChipX = isMobile and (cx - totalChipsW * 0.5) or (boxX + boxW - 12 - totalChipsW)
      local drawChipY = isMobile and (aY + 28) or (aY + (arsH - chipH) * 0.5)
      for idx = 1, #chips do
        local ch = chips[idx]
        local evo = not not ch.item.evolved
        if drawChipX + ch.cw <= boxX + boxW - 6 then
          if evo then
            lg.setColor(241/255, 196/255, 15/255, 0.16 * aA)
            lg.rectangle("fill", drawChipX, drawChipY, ch.cw, chipH, 6, 6)
            lg.setColor(241/255, 196/255, 15/255, 0.55 * aA)
          else
            lg.setColor(1, 1, 1, 0.04 * aA)
            lg.rectangle("fill", drawChipX, drawChipY, ch.cw, chipH, 6, 6)
            lg.setColor(1, 1, 1, 0.12 * aA)
          end
          lg.setLineWidth(1.0)
          lg.rectangle("line", drawChipX, drawChipY, ch.cw, chipH, 6, 6)

          local icCol = evo and COL_WARM_GOLD or COL_ICON_LT
          icons.drawUi(ch.item.type, drawChipX + 8 + 6.5, drawChipY + chipH * 0.5, 13, icCol[1], icCol[2], icCol[3], aA)

          local nmCol = evo and COL_ARS_EVO or COL_ARS_NAME
          lg.setFont(fChipName)
          lg.setColor(nmCol[1], nmCol[2], nmCol[3], aA)
          lg.print(ch.name, drawChipX + 26, drawChipY + (chipH - fChipName:getHeight()) * 0.5)

          local lx = drawChipX + 26 + ch.nameW + 5
          local ly = drawChipY + 3.5
          local lh = chipH - 7
          lg.setColor(evo and (241/255) or 0, evo and (196/255) or 0, evo and (15/255) or 0, (evo and 0.35 or 0.45) * aA)
          lg.rectangle("fill", lx, ly, ch.lvlW, lh, 3, 3)
          lg.setFont(fChipLvl)
          lg.setColor(evo and 1 or COL_WARM_GOLD[1], evo and 1 or COL_WARM_GOLD[2], evo and 1 or COL_WARM_GOLD[3], aA)
          lg.printf(ch.lvlTxt, lx, ly + (lh - fChipLvl:getHeight()) * 0.5, ch.lvlW, "center")
        end
        drawChipX = drawChipX + ch.cw + chipGap
      end
    end
    curY = curY + arsH + drawGap
  end

  -- Record & Unlocked Achievements Cards (delay 1.60s, dur 0.85s)
  if honorsTotalH > 0 then
    local rA, rDy = modalWidgets.cascade(openTime, 1.60, 0.85, 10)
    local hY = curY + rDy
    if rA > 0.005 then
      if hasRecord then
        fillRoundedLinearGrad(boxX, hY, boxW, recCardH, 8, boxX, hY, boxX + boxW, hY + recCardH, RECORD_BG_STOPS, rA)
        lg.setColor(241/255, 196/255, 15/255, 0.60 * rA)
        lg.setLineWidth(1.0)
        lg.rectangle("line", boxX, hY, boxW, recCardH, 8, 8)
        icons.drawUi("boss_crown", boxX + 20, hY + 15, 12, COL_WARM_GOLD[1], COL_WARM_GOLD[2], COL_WARM_GOLD[3], rA)
        local fRecH = theme.font("cinzel", isMobile and 10 or 10.5, 800)
        theme.drawTrackedText(modalWidgets.upperPt(i18n.t("match.results.recordSimple")), boxX + 31, hY + 9, boxW - 44, fRecH, { COL_WARM_GOLD[1], COL_WARM_GOLD[2], COL_WARM_GOLD[3], rA }, "left", 1.0)
        lg.setFont(fRecBody)
        lg.setColor(COL_REC_TEXT[1], COL_REC_TEXT[2], COL_REC_TEXT[3], rA)
        lg.printf(recBodyTxt, boxX + 14, hY + 25, boxW - 28, "left")
        hY = hY + recCardH + honorsGap
      end
      if hasAch then
        lg.setColor(0, 245/255, 212/255, 0.08 * rA)
        lg.rectangle("fill", boxX, hY, boxW, achCardH, 8, 8)
        lg.setColor(0, 245/255, 212/255, 0.45 * rA)
        lg.setLineWidth(1.0)
        lg.rectangle("line", boxX, hY, boxW, achCardH, 8, 8)
        icons.drawUi("sparkle", boxX + 20, hY + 15, 12, COL_WARM_GOLD[1], COL_WARM_GOLD[2], COL_WARM_GOLD[3], rA)
        local fAchH = theme.font("cinzel", isMobile and 10 or 10.5, 800)
        theme.drawTrackedText(modalWidgets.upperPt(i18n.t("match.results.unlocked")), boxX + 31, hY + 9, boxW - 44, fAchH, { COL_WARM_GOLD[1], COL_WARM_GOLD[2], COL_WARM_GOLD[3], rA }, "left", 1.0)
        local ly = hY + 27
        for ai = 1, achLinesCount do
          local a = newAchList[ai]
          local aTitle = i18n.t("achievements." .. a.id .. ".title") .. ": "
          local aDesc = i18n.t("achievements." .. a.id .. ".description")
          lg.setFont(fAchTitleMeasure)
          lg.setColor(COL_CYAN[1], COL_CYAN[2], COL_CYAN[3], rA)
          lg.print(aTitle, boxX + 14, ly)
          local twA = fAchTitleMeasure:getWidth(aTitle)
          lg.setFont(fAchDescMeasure)
          lg.printf(aDesc, boxX + 14 + twA, ly, max(40, boxW - 28 - twA), "left")
          ly = ly + achRowHeights[ai] + 3
        end
      end
    end
    curY = curY + honorsTotalH + drawGap
  end

  -- Rebirth Button (.btn-death-rebirth-v2: delay 1.75s, dur 0.85s)
  local bA, bDy = modalWidgets.cascade(openTime, 1.75, 0.85, 8)
  if bA > 0.005 then
    local btnW = isMobile and boxW or 360
    local btnX = cx - btnW * 0.5
    local btnY = curY + bDy
    local hit = widgets.registerRect("death_rebirth", btnX, btnY, btnW, btnH, onRebirth)
    local hov = hit.hovered and not isMobile
    local press = hit.pressed
    local drawY = btnY + (press and 1 or (hov and -2 or 0))

    -- Outer crimson glow
    lg.setColor(231/255, 76/255, 60/255, (hov and 0.42 or 0.28) * bA)
    lg.rectangle("fill", btnX - 4, drawY - 3, btnW + 8, btnH + 8, 12, 12)
    lg.setColor(0, 0, 0, 0.50 * bA)
    lg.rectangle("fill", btnX, drawY + 5, btnW, btnH, 8, 8)

    fillRoundedLinearGrad(btnX, drawY, btnW, btnH, 8, btnX, drawY, btnX + btnW, drawY + btnH, hov and REBIRTH_HOVER_STOPS or REBIRTH_BG_STOPS, bA)

    -- Pulsing inner glow (.rebirth-glow-pulse: 2.5s period)
    local pulse = 0.5 - 0.5 * cos(clock * (pi * 2 / 2.5))
    fillRoundedRadialGrad(btnX, drawY, btnW, btnH, 8, cx, drawY + btnH * 0.5, btnW * 0.42, REBIRTH_GLOW_STOPS, (0.30 + 0.50 * pulse) * bA)

    -- Top specular highlight rim
    lg.setColor(1, 1, 1, 0.30 * bA)
    lg.setLineWidth(1.0)
    lg.line(btnX + 8, drawY + 1.5, btnX + btnW - 8, drawY + 1.5)

    -- 1.5px bright crimson border
    lg.setColor(COL_CRIMSON[1], COL_CRIMSON[2], COL_CRIMSON[3], bA)
    lg.setLineWidth(1.5)
    lg.rectangle("line", btnX, drawY, btnW, btnH, 8, 8)

    -- Golden phoenix icon + RENASCER NO ALTAR + desktop-only hotkey hint
    local fBtn = theme.font("cinzel", isMobile and 13 or 14, 800)
    local btnTxt = modalWidgets.upperPt(i18n.t("match.results.rebirth"))
    local txtW = theme.measureTrackedText(btnTxt, fBtn, 2.0)
    local icSz = 16
    local contentW = icSz + 8 + txtW
    local startX = cx - contentW * 0.5
    local showHint = (not isMobile and viewW > 768)
    local contentY = showHint and (drawY + 7) or (drawY + (btnH - fBtn:getHeight()) * 0.5)

    icons.drawUi("phoenix", startX + icSz * 0.5, contentY + fBtn:getHeight() * 0.5, icSz, COL_WARM_GOLD[1], COL_WARM_GOLD[2], COL_WARM_GOLD[3], bA)
    theme.drawTrackedText(btnTxt, startX + icSz + 8, contentY, nil, fBtn, { 1, 1, 1, bA }, "left", 2.0)

    if showHint then
      local fHint = theme.font("outfit", 9.0, 600)
      local hintTxt = i18n.t("match.common.keys")
      if not hintTxt or hintTxt == "match.common.keys" then hintTxt = "[ ESPAÇO / ENTER ]" end
      theme.drawTrackedText(hintTxt, btnX, drawY + btnH - 16, btnW, fHint, { COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.90 * bA }, "center", 1.0)
    end
  end
  lg.setColor(1, 1, 1, 1)
end

return M
