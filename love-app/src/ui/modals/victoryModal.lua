-- Divine Apotheosis Victory Modal 1:1
-- 24-ray rotating golden sunburst, winged crown (+-12° wings Desktop), unified chamfered Rank+Spoils panel
-- (laurel arcs, 5 filled+hollow stars, rank.titleKey), clean 5-metric strip with vertical dividers,
-- Consecrated Arsenal w/ evolved weapon names + PASSIVES strip, collapsible .victory-honors bar, 3 CTAs.

local theme = require("src.ui.theme")
local icons = require("src.ui.icons")
local widgets = require("src.ui.widgets")
local modalWidgets = require("src.ui.modals.modalWidgets")
local i18n = require("src.core.i18n")
local progression = require("src.systems.progression")
local waves = require("src.systems.waves")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor

local clock = 0
local openTime = 0
local honorsOpen = false

function M.reset()
  clock = 0
  openTime = 0
  honorsOpen = false
end

function M.setDeterministicTime(t)
  clock = t or 2.5
  openTime = t or 2.5
end

function M.setHonorsOpen(v)
  honorsOpen = (v == true)
end

function M.isHonorsOpen()
  return honorsOpen
end

function M.update(dt)
  local d = dt or 0.016
  clock = clock + d
  openTime = openTime + d
end

function M.draw(world, player, playerMod, viewW, viewH, onPlayAgain, onSpendTalents, onMenu)
  if not world or not (world.victoryOverlay or world.isVictory) then return end
  local lg = love.graphics
  local C = theme.C
  local isMobile = (viewW < 680)
  local eq = playerMod.getPauseEquipment(player)

  local res = world.runResult or {
    victoryBonus = floor(1500 * (player.goldMultiplier or 1.0) + 0.5),
    runGold = floor(world.goldEarned or 0),
    achievementGold = 0,
    totalGoldAwarded = floor(world.goldEarned or 0) + floor(1500 * (player.goldMultiplier or 1.0) + 0.5),
    victoryRank = progression.evaluateVictory({ kills = world.kills or 0, seconds = world.seconds or 600, evolvedCount = 0 }),
    newlyUnlocked = {},
    isNewRecord = false,
  }
  local rank = res.victoryRank or progression.evaluateVictory({ kills = world.kills or 0, seconds = world.seconds or 600, evolvedCount = 0 })
  local rankTitleKey = rank.titleKey or (rank.grade == "S+" and "match.rank.Splus" or (rank.grade == "S" and "match.rank.S" or (rank.grade == "A+" and "match.rank.Aplus" or "match.rank.A")))
  local rankTitle = i18n.t(rankTitleKey):upper()

  -- Offscreen-cached golden dusk victory backdrop
  modalWidgets.drawModalBackdrop(viewW, viewH, "victory")

  local pad = isMobile and 14 or 28
  local boxW = min(780, viewW - pad * 2)
  local boxX = (viewW - boxW) * 0.5
  local cx = viewW * 0.5

  local hAlpha, hDy = modalWidgets.cascade(openTime, 0.0, 0.42, 12)
  local curY = (isMobile and 12 or 22) + hDy

  -- 1) Rotating 24-ray Sunburst + Winged Crown Sigil
  local crownSz = isMobile and 48 or 72
  modalWidgets.drawVictorySigil(cx, curY + crownSz * 0.5, crownSz, isMobile, clock, hAlpha)
  curY = curY + crownSz + (isMobile and 6 or 12)

  -- Eyebrow + Title + Subtitle
  theme.drawEyebrow(i18n.t("match.results.dawn"):upper(), boxX, curY, boxW, C.astroGold, clock, {
    align = "center", fontSize = isMobile and 9 or 10, tracking = 2.0, lineW = isMobile and 32 or 52
  })
  curY = curY + 15
  theme.drawShadowedText(i18n.t("match.results.victory"):upper(), boxX, curY, boxW, theme.font("deco", isMobile and 22 or 31, 900), { 1.0, 0.96, 0.84, hAlpha }, "center", {
    preset = "goldTitle", tracking = 1.3
  })
  curY = curY + (isMobile and 28 or 37)
  lg.setFont(theme.font("outfit", isMobile and 10 or 11))
  lg.setColor(C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], 0.88 * hAlpha)
  lg.printf(i18n.t("match.results.victorySub"), boxX, curY, boxW, "center")
  curY = curY + (isMobile and 20 or 26)

  -- 2) Unified Chamfered Hero Panel: Performance Grade (Left) | Spoils Ledger (Right)
  local cAlpha, cDy = modalWidgets.cascade(openTime, 0.14, 0.42, 14)
  local pY = curY + cDy
  local heroH = isMobile and 256 or 178
  modalWidgets.drawOctagonPanel(boxX, pY, boxW, heroH, 10, { 0.06, 0.065, 0.115, 0.95 * cAlpha }, { 0.72, 0.62, 0.42, 0.48 * cAlpha }, 1.2, 0.05 * cAlpha)

  local leftW = isMobile and boxW or floor(boxW * 0.30)
  local rx = isMobile and boxX or (boxX + leftW)
  local rightW = isMobile and boxW or (boxW - leftW)
  local ry = isMobile and (pY + 108) or pY
  local rr, rg, rb = theme.hexToRgb(rank.color or "#ffe2a0", 1)

  if isMobile then
    lg.setColor(1.0, 0.82, 0.38, 0.18 * cAlpha)
    lg.line(boxX + 18, ry, boxX + boxW - 18, ry)
  else
    -- Vertical divider between Rank & Spoils
    lg.setColor(1.0, 0.82, 0.38, 0.18 * cAlpha)
    lg.line(rx, pY + 18, rx, pY + heroH - 18)
  end

  -- Left: Rank Grade + Laurel Arcs + 5 filled/hollow Stars + rank.titleKey + score
  lg.setFont(theme.font("cinzel", 8.5))
  lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.95 * cAlpha)
  lg.printf(i18n.t("match.results.performance"):upper(), boxX, pY + (isMobile and 8 or 24), leftW, "center")

  local gradeCY = pY + (isMobile and 42 or 78)
  modalWidgets.drawLaurelArcs(boxX + leftW * 0.5, gradeCY + 4, isMobile and 28 or 38, { 0.96, 0.82, 0.44 }, cAlpha)
  lg.setFont(theme.font("deco", isMobile and 28 or 38))
  lg.setColor(rr, rg, rb, cAlpha)
  lg.printf(tostring(rank.grade or "S+"), boxX, gradeCY - (isMobile and 17 or 23), leftW, "center")

  -- 5 Stars (filled + hollow)
  local starCount = max(0, min(5, floor(rank.stars or 4)))
  local starSpacing = 14
  local starY = pY + (isMobile and 68 or 116)
  local sStartX = boxX + leftW * 0.5 - (4 * starSpacing) * 0.5
  for s = 1, 5 do
    modalWidgets.drawStar5(sStartX + (s - 1) * starSpacing, starY, 5.2, s <= starCount, C.astroGold, cAlpha)
  end

  lg.setFont(theme.font("cinzel", 9.5))
  lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], cAlpha)
  lg.printf(rankTitle, boxX + 6, starY + 12, leftW - 12, "center")

  lg.setFont(theme.font("outfit", 11))
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], cAlpha)
  lg.printf(tostring(rank.score or 100) .. " " .. i18n.t("match.results.points"), boxX + 6, starY + 26, leftW - 12, "center")

  -- Right: Spoils Ledger
  local spHdrY = isMobile and (ry + 10) or (ry + 16)
  local spPillY = isMobile and (ry + 7) or (ry + 12)
  local spLineY = isMobile and (ry + 30) or (ry + 36)
  local spRowStartY = isMobile and (ry + 38) or (ry + 45)
  local spRowStep = isMobile and 18 or 20
  local divY = isMobile and (ry + 96) or (ry + 110)

  lg.setFont(theme.font("cinzel", 9.5))
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], cAlpha)
  lg.print(i18n.t("match.results.spoils"):upper(), rx + 22, spHdrY)
  local pillW = theme.font("cinzel", 7.5):getWidth(i18n.t("match.results.thisRun"):upper()) + 16
  modalWidgets.drawPill(rx + rightW - pillW - 22, spPillY, i18n.t("match.results.thisRun"):upper(), theme.font("cinzel", 7.5),
    { 0.04, 0.14, 0.16, 0.90 }, { C.cyan[1], C.cyan[2], C.cyan[3], 0.45 }, C.cyan, 8, 3.5, cAlpha)

  lg.setColor(1, 1, 1, 0.08 * cAlpha)
  lg.line(rx + 22, spLineY, rx + rightW - 22, spLineY)

  local rows = {
    { lbl = i18n.t("match.results.collected"), val = "+" .. i18n.formatNumber(res.runGold or 0), col = C.textSecondary, vcol = C.textPrimary },
    { lbl = i18n.t("match.results.bonus"),     val = "+" .. i18n.formatNumber(res.achievementGold or 0), col = C.textSecondary, vcol = C.textPrimary },
    { lbl = i18n.t("match.results.triumph"),   val = "+" .. i18n.formatNumber(res.victoryBonus or 1500), col = C.astroGold, vcol = C.astroGold },
  }
  local fRow = theme.font("outfit", 11)
  for idx, r in ipairs(rows) do
    local yRow = spRowStartY + (idx - 1) * spRowStep
    lg.setFont(fRow)
    lg.setColor(r.col[1], r.col[2], r.col[3], 0.95 * cAlpha)
    lg.print(r.lbl, rx + 22, yRow)
    lg.setColor(r.vcol[1], r.vcol[2], r.vcol[3], cAlpha)
    lg.printf(r.val, rx + 22, yRow, rightW - 44, "right")
  end

  lg.setColor(1.0, 0.82, 0.38, 0.25 * cAlpha)
  lg.line(rx + 22, divY, rx + rightW - 22, divY)

  lg.setFont(theme.font("cinzel", 9.5))
  lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 0.92 * cAlpha)
  lg.print(i18n.t("match.results.earned"):upper(), rx + 22, divY + (isMobile and 11 or 14))

  local earnedTxt = i18n.t("match.results.soulsEarned", { number = i18n.formatNumber(res.totalGoldAwarded or 0) })
  lg.setFont(theme.font("deco", isMobile and 17 or 21))
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], cAlpha)
  lg.printf(earnedTxt, rx + 22, divY + (isMobile and 5 or 8), rightW - 44, "right")

  lg.setFont(theme.font("outfit", 9.5))
  lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.92 * cAlpha)
  lg.print(i18n.t("match.results.balance"), rx + 22, divY + (isMobile and 32 or 38))
  lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 0.92 * cAlpha)
  lg.printf(i18n.formatNumber(progression.getGold() or 0), rx + 22, divY + (isMobile and 32 or 38), rightW - 44, "right")

  curY = curY + heroH + (isMobile and 10 or 14)

  -- 3) Clean 5-Metric Strip (5 cols Desktop; 3+2 rows Mobile)
  local mH = isMobile and 92 or 54
  lg.setColor(0.045, 0.048, 0.088, 0.92 * cAlpha)
  lg.rectangle("fill", boxX, curY, boxW, mH, 8, 8)
  lg.setColor(0.32, 0.30, 0.40, 0.42 * cAlpha)
  lg.rectangle("line", boxX, curY, boxW, mH, 8, 8)
  local totalBosses = waves.getTotalBossCount()
  local bossesDef = 0
  for i = 1, totalBosses do
    if world.bossesDefeatedThisRun and world.bossesDefeatedThisRun[i] then bossesDef = bossesDef + 1 end
  end
  if bossesDef == 0 and world.isVictory then bossesDef = totalBosses end
  local metrics = {
    { lbl = i18n.t("match.results.survival"), val = theme.formatClock(world.seconds or 0), col = C.textPrimary },
    { lbl = i18n.t("match.results.horde"),    val = i18n.t("contentUI.wave", { value1 = world.waveLevel or 10 }), col = C.astroGold, star = true },
    { lbl = i18n.t("match.results.kills"),    val = i18n.formatNumber(world.kills or 0), col = C.crimsonBright },
    { lbl = i18n.t("match.results.power"),    val = i18n.t("match.pause.level", { number = player.level or 1 }), col = C.textPrimary },
    { lbl = i18n.t("match.results.bosses"),   val = (bossesDef >= totalBosses) and i18n.t("match.results.purged") or (tostring(bossesDef) .. " / " .. tostring(totalBosses)), col = C.astroGold },
  }
  if isMobile then
    local rowH = 46
    lg.setColor(1, 1, 1, 0.08 * cAlpha)
    lg.line(boxX + 12, curY + rowH, boxX + boxW - 12, curY + rowH)
    local mwTop = boxW / 3
    for idx = 1, 3 do
      local m = metrics[idx]
      local mx = boxX + (idx - 1) * mwTop
      if idx > 1 then
        lg.setColor(1, 1, 1, 0.08 * cAlpha)
        lg.line(mx, curY + 10, mx, curY + rowH - 10)
      end
      lg.setFont(theme.font("cinzel", 7.8))
      lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.92 * cAlpha)
      lg.printf(m.lbl:upper(), mx + 4, curY + 8, mwTop - 8, "center")
      local vf = theme.font("outfit", 14)
      lg.setFont(vf)
      lg.setColor(m.col[1], m.col[2], m.col[3], cAlpha)
      lg.printf(m.val, mx + 4, curY + 21, mwTop - 8, "center")
      if m.star then
        local tw = vf:getWidth(m.val)
        modalWidgets.drawStar5(mx + mwTop * 0.5 + tw * 0.5 + 8, curY + 29, 4.4, true, C.astroGold, cAlpha)
      end
    end
    local mwBot = boxW / 2
    local row2Y = curY + rowH
    for idx = 4, 5 do
      local m = metrics[idx]
      local colIdx = idx - 4
      local mx = boxX + colIdx * mwBot
      if colIdx > 0 then
        lg.setColor(1, 1, 1, 0.08 * cAlpha)
        lg.line(mx, row2Y + 10, mx, row2Y + rowH - 10)
      end
      lg.setFont(theme.font("cinzel", 7.8))
      lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.92 * cAlpha)
      lg.printf(m.lbl:upper(), mx + 4, row2Y + 8, mwBot - 8, "center")
      local vf = theme.font("outfit", m.val:len() > 9 and 12.5 or 14)
      lg.setFont(vf)
      lg.setColor(m.col[1], m.col[2], m.col[3], cAlpha)
      lg.printf(m.val, mx + 4, row2Y + 22, mwBot - 8, "center")
    end
  else
    local mw = boxW / #metrics
    for idx, m in ipairs(metrics) do
      local mx = boxX + (idx - 1) * mw
      if idx > 1 then
        lg.setColor(1, 1, 1, 0.08 * cAlpha)
        lg.line(mx, curY + 12, mx, curY + mH - 12)
      end
      lg.setFont(theme.font("cinzel", 7.8))
      lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.92 * cAlpha)
      lg.printf(m.lbl:upper(), mx + 4, curY + 11, mw - 8, "center")
      lg.setFont(theme.font("outfit", m.val:len() > 9 and 11.5 or 14.5))
      lg.setColor(m.col[1], m.col[2], m.col[3], cAlpha)
      lg.printf(m.val, mx + 4, curY + 26, mw - 8, "center")
      if m.star then
        local tw = theme.font("outfit", 14.5):getWidth(m.val)
        modalWidgets.drawStar5(mx + mw * 0.5 + tw * 0.5 + 9, curY + 34, 4.8, true, C.astroGold, cAlpha)
      end
    end
  end
  curY = curY + mH + (isMobile and 10 or 14)

  -- 4) Consecrated Arsenal (with evolved weapon names + PASSIVES strip!)
  local evoCount = 0
  for _, wItem in ipairs(eq.weapons) do
    if wItem.evolved then evoCount = evoCount + 1 end
  end
  local visW = isMobile and min(2, #eq.weapons) or min(max(2, #eq.weapons), #eq.weapons)
  local arsH
  if isMobile then
    arsH = 38 + (visW > 0 and (visW * 44 + (visW - 1) * 6) or 0) + (#eq.passives > 0 and 28 or 10)
  else
    arsH = 98 + (#eq.passives > 0 and 24 or 0)
  end
  lg.setColor(0.045, 0.048, 0.088, 0.92 * cAlpha)
  lg.rectangle("fill", boxX, curY, boxW, arsH, 9, 9)
  lg.setColor(0.32, 0.30, 0.40, 0.45 * cAlpha)
  lg.rectangle("line", boxX, curY, boxW, arsH, 9, 9)

  local hk = player.characterKey or "KNIGHT"
  local heroName = modalWidgets.resolveHeroDisplayName(hk, playerMod)
  lg.setFont(theme.font("cinzel", 9.5))
  lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], cAlpha)
  lg.print(i18n.t("match.results.arsenal"):upper(), boxX + 16, curY + 12)
  lg.setFont(theme.font("outfit", 9.5))
  lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 0.92 * cAlpha)
  lg.print(heroName .. "  •  " .. i18n.t("match.pause.level", { number = player.level or 1 }), boxX + 16 + theme.font("cinzel", 9.5):getWidth(i18n.t("match.results.arsenal"):upper()) + 12, curY + 12)

  if evoCount > 0 then
    local eKey = (evoCount == 1) and "match.results.evolvedCount.one" or "match.results.evolvedCount.other"
    local eTxt = i18n.t(eKey, { count = evoCount })
    local ew = theme.font("outfit", 9.5):getWidth(eTxt) + 18
    modalWidgets.drawPill(boxX + boxW - ew - 16, curY + 9, eTxt, theme.font("outfit", 9.5),
      { 0.14, 0.11, 0.22, 0.92 }, { C.amethystLight[1], C.amethystLight[2], C.amethystLight[3], 0.42 }, C.textPrimary, 9, 3.5, cAlpha)
  end

  -- Weapon Cards (evolved-aware names; 1-column stack on Mobile, row on Desktop)
  local wTop = curY + 38
  if visW > 0 then
    local cols = isMobile and 1 or max(2, #eq.weapons)
    local cardH = isMobile and 44 or 48
    local ww = isMobile and (boxW - 32) or ((boxW - 32 - (min(cols, #eq.weapons) - 1) * 10) / min(cols, #eq.weapons))
    for idx = 1, visW do
      local wItem = eq.weapons[idx]
      local wx = isMobile and (boxX + 16) or (boxX + 16 + (idx - 1) * (ww + 10))
      local wy = isMobile and (wTop + (idx - 1) * (cardH + 6)) or wTop
      local bc = wItem.evolved and C.astroGold or C.cyan
      local icKey = wItem.evolved and ("evolved_" .. tostring(wItem.type):lower()) or tostring(wItem.type):lower()
      local icBoxOff = isMobile and 8 or 10
      lg.setColor(0.055, 0.058, 0.10, 0.96 * cAlpha)
      lg.rectangle("fill", wx, wy, ww, cardH, 7, 7)
      lg.setColor(bc[1], bc[2], bc[3], wItem.evolved and 0.65 or 0.40)
      lg.rectangle("line", wx, wy, ww, cardH, 7, 7)
      lg.setColor(0.03, 0.04, 0.07, 0.92 * cAlpha)
      lg.rectangle("fill", wx + 10, wy + icBoxOff, 28, 28, 6, 6)
      lg.setColor(bc[1], bc[2], bc[3], 0.45 * cAlpha)
      lg.rectangle("line", wx + 10, wy + icBoxOff, 28, 28, 6, 6)
      icons.drawCard(icKey, wx + 24, wy + icBoxOff + 14, 22, 1, 1, 1, cAlpha)

      local wName = wItem.evolved
        and i18n.t("evolutions.evolved_" .. tostring(wItem.type):lower() .. ".name")
        or modalWidgets.resolveWeaponDisplayName(wItem, i18n.t("items." .. theme.itemKey(wItem.type) .. ".name"))
      lg.setFont(theme.font("cinzel", 10.5))
      lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], cAlpha)
      lg.print(wName, wx + 46, wy + (isMobile and 7 or 9))
      lg.setFont(theme.font("outfit", 9))
      if wItem.evolved then
        lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], cAlpha)
        lg.print("Nv. MAX", wx + 46, wy + (isMobile and 23 or 25))
        modalWidgets.drawStar5(wx + 94, wy + (isMobile and 28 or 30), 3.8, true, C.astroGold, cAlpha)
        lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], cAlpha)
        lg.print(i18n.t("match.results.evolved"):upper(), wx + 102, wy + (isMobile and 23 or 25))
      else
        lg.setColor(C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], cAlpha)
        lg.print("Nv. " .. tostring(wItem.level or 1), wx + 46, wy + (isMobile and 23 or 25))
      end
    end
  end

  -- Restored Passives Strip
  if #eq.passives > 0 then
    local py = isMobile and (wTop + (visW > 0 and (visW * 44 + (visW - 1) * 6) or 0) + 6) or (wTop + 56)
    local px = boxX + 16
    local fPas = theme.font("outfit", 9)
    for _, ps in ipairs(eq.passives) do
      local pTxt = i18n.t("items." .. ps.id .. ".name")
      lg.setFont(fPas)
      local pw = fPas:getWidth(pTxt) + 16
      if px + pw <= boxX + boxW - 16 then
        lg.setColor(0.08, 0.085, 0.14, 0.90 * cAlpha)
        lg.rectangle("fill", px, py, pw, 20, 4, 4)
        lg.setColor(0.32, 0.36, 0.48, 0.45 * cAlpha)
        lg.rectangle("line", px, py, pw, 20, 4, 4)
        lg.setColor(C.textSecondary[1], C.textSecondary[2], C.textSecondary[3], 0.95 * cAlpha)
        lg.printf(pTxt, px, py + 4, pw, "center")
        px = px + pw + 6
      end
    end
  end

  curY = curY + arsH + 12

  -- 5) Collapsible .victory-honors Bar
  local unlocks = res.newlyUnlocked or {}
  local hasHonors = res.isNewRecord or (#unlocks > 0)
  if hasHonors then
    local hBarH = honorsOpen and (34 + min(3, #unlocks) * 18 + (res.isNewRecord and 18 or 0)) or 30
    local hHit = widgets.registerRect("vic_honors_toggle", boxX, curY, boxW, 30, function()
      honorsOpen = not honorsOpen
    end)
    lg.setColor(hHit.hovered and 0.09 or 0.055, hHit.hovered and 0.08 or 0.05, 0.09, 0.90 * cAlpha)
    lg.rectangle("fill", boxX, curY, boxW, hBarH, 6, 6)
    lg.setColor(0.38, 0.34, 0.42, 0.45 * cAlpha)
    lg.rectangle("line", boxX, curY, boxW, hBarH, 6, 6)

    local parts = {}
    if res.isNewRecord then parts[#parts + 1] = i18n.t("match.results.personal") end
    if #unlocks > 0 then
      local uKey = (#unlocks == 1) and "match.results.unlockCount.one" or "match.results.unlockCount.other"
      parts[#parts + 1] = i18n.t(uKey, { count = #unlocks })
    end
    lg.setFont(theme.font("outfit", 10))
    lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], cAlpha)
    lg.print("+  " .. table.concat(parts, "  •  "), boxX + 12, curY + 8)
    lg.setFont(theme.font("cinzel", 8.5))
    lg.setColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], cAlpha)
    lg.printf(i18n.t("match.results.view"):upper() .. (honorsOpen and " −" or " +"), boxX + 12, curY + 9, boxW - 24, "right")

    if honorsOpen then
      local ly = curY + 32
      if res.isNewRecord then
        lg.setFont(theme.font("outfit", 9.5))
        lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], cAlpha)
        lg.print("• " .. i18n.t("match.results.recordScore", { number = i18n.formatNumber(res.score or 0) }), boxX + 16, ly)
        ly = ly + 17
      end
      for i = 1, min(3, #unlocks) do
        local a = unlocks[i]
        lg.setFont(theme.font("outfit", 9.5))
        lg.setColor(C.cyan[1], C.cyan[2], C.cyan[3], cAlpha)
        lg.print("• " .. i18n.t("achievements." .. a.id .. ".title") .. " (+" .. tostring(a.rewardGold or 0) .. ")", boxX + 16, ly)
        ly = ly + 17
      end
    end
    curY = curY + hBarH + 12
  end

  -- 6) 3 Action Buttons (1.2fr | 1.2fr | 1fr Desktop; 1+2 Mobile)
  local lockReady = (world.victoryInputLockTimer or 0) <= 0
  if isMobile then
    local footY = max(curY + 4, viewH - 102)
    widgets.drawButton("vic_again", boxX, footY, boxW, 44, i18n.t("match.results.again"):upper(), "primary_gold", onPlayAgain, {
      disabled = not lockReady, shape = "rounded", radius = 8, fontSize = 11.5
    })
    local hw = (boxW - 8) * 0.5
    widgets.drawButton("vic_talents", boxX, footY + 50, hw, 40, i18n.t("match.results.spend"):upper(), "amethyst", onSpendTalents, { fontSize = 9.5 })
    widgets.drawButton("vic_menu", boxX + hw + 8, footY + 50, hw, 40, i18n.t("match.results.heroes"):upper(), "ghost", onMenu, { fontSize = 9.5 })
  else
    local footY = max(curY + 4, viewH - 64)
    local bGap = 12
    local totalFr = 3.4
    local b1W = floor((boxW - bGap * 2) * (1.2 / totalFr))
    local b2W = floor((boxW - bGap * 2) * (1.2 / totalFr))
    local b3W = boxW - b1W - b2W - bGap * 2

    -- Play Again (gold w/ [ ESPAÇO / ENTER ] stacked cleanly on second line)
    local pHit = widgets.registerRect("vic_again", boxX, footY, b1W, 46, lockReady and onPlayAgain or nil)
    local aMul = lockReady and 1.0 or 0.52
    lg.setColor(pHit.hovered and 1.0 or 0.96, pHit.hovered and 0.88 or 0.80, pHit.hovered and 0.42 or 0.30, 0.98 * aMul)
    lg.rectangle("fill", boxX, footY, b1W, 46, 8, 8)
    lg.setColor(1, 1, 1, 0.16 * aMul)
    lg.rectangle("fill", boxX + 2, footY + 2, b1W - 4, 20, 7, 7)
    lg.setColor(1.0, 0.92, 0.58, 0.92 * aMul)
    lg.setLineWidth(1.2)
    lg.rectangle("line", boxX, footY, b1W, 46, 8, 8)
    lg.setFont(theme.font("cinzel", 11))
    lg.setColor(0.14, 0.09, 0.02, 1.0 * aMul)
    lg.printf(modalWidgets.upperPt(i18n.t("match.results.again")), boxX + 8, footY + 8, b1W - 16, "center")
    lg.setFont(theme.font("mono", 8.5))
    lg.setColor(0.22, 0.14, 0.03, 0.85 * aMul)
    lg.printf("[ ESPAÇO / ENTER ]", boxX + 8, footY + 26, b1W - 16, "center")
    -- Spend at Astrolabe (amethyst w/ subtext "+X almas")
    local tHit = widgets.registerRect("vic_talents", boxX + b1W + bGap, footY, b2W, 46, onSpendTalents)
    lg.setColor(tHit.hovered and 0.25 or 0.19, tHit.hovered and 0.13 or 0.09, tHit.hovered and 0.36 or 0.28, 0.96)
    lg.rectangle("fill", boxX + b1W + bGap, footY, b2W, 46, 8, 8)
    lg.setColor(0.68, 0.38, 0.96, tHit.hovered and 0.98 or 0.65)
    lg.setLineWidth(1.2)
    lg.rectangle("line", boxX + b1W + bGap, footY, b2W, 46, 8, 8)
    lg.setFont(theme.font("cinzel", 10.5))
    lg.setColor(C.textPrimary[1], C.textPrimary[2], C.textPrimary[3], 1)
    lg.printf(i18n.t("match.results.spend"):upper(), boxX + b1W + bGap + 8, footY + 9, b2W - 16, "center")
    lg.setFont(theme.font("outfit", 9.5))
    lg.setColor(C.astroGold[1], C.astroGold[2], C.astroGold[3], 0.95)
    lg.printf("+" .. i18n.formatNumber(res.totalGoldAwarded or 0) .. " almas", boxX + b1W + bGap + 8, footY + 26, b2W - 16, "center")

    -- Altar de Heróis
    widgets.drawButton("vic_menu", boxX + b1W + b2W + bGap * 2, footY, b3W, 46, i18n.t("match.results.heroes"):upper(), "ghost", onMenu, {
      shape = "rounded", radius = 8, fontSize = 10.5
    })
  end
end

return M
