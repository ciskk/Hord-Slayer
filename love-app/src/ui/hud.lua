-- love-app/src/ui/hud.lua
-- 1:1 Gothic Combat HUD (Desktop 1280x720 + Mobile Portrait 390x844 + Mobile Landscape Short 844x390)
-- 12-Point Sculpted Bronze Medallions, HP/XP Ghost Bars w/ 9 pips/spark/shimmer,
-- Boss HUD w/ 4-stop theme gradients, 45° hatching, spark corona, hit-flash & diamond phase notches,
-- Floating Context Row, Blood Altar HUD (ACTIVE 2.0x / WARNING / COMPLETED / FAILED),
-- Mobile Blood Altar 76x76 Touch Button (hidden on Desktop), and 5-Hero Diegetic ULT Medallion.

local vg = require("src.render.vg")
local vectorIcons = require("src.ui.vectorIcons")
local theme = require("src.ui.theme")
local widgets = require("src.ui.widgets")
local i18n = require("src.core.i18n")
local progression = require("src.systems.progression")
local graphicsQuality = require("src.core.graphicsQuality")
local ultButtonRenderer = require("src.render.ultButtonRenderer")
local waves = require("src.systems.waves")
local apophisIntro = require("src.render.bosses.apophisIntro")
local vampireLordIntro = require("src.render.bosses.vampireLordIntro")
local supremeReaperIntro = require("src.render.bosses.supremeReaperIntro")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local cos = math.cos
local sin = math.sin
local sqrt = math.sqrt
local PI = math.pi
local TAU = PI * 2

local ultFlareTimer = 0
local ultBurstTimer = 0
local clock = 0

local HERO_READY_SFX = {
  KNIGHT    = "holy_ready",
  MAGE      = "fire_ready",
  ROGUE     = "void_ready",
  BARBARIAN = "blood_ready",
  ALCHEMIST = "alchemic_ready",
}

local BOSS_BORDER_HEX = {
  [1] = { 214/255,  48/255,  49/255 }, -- Crimson
  [2] = { 230/255, 126/255,  34/255 }, -- Magma
  [3] = {   0/255, 206/255, 201/255 }, -- Cyan
  [4] = { 224/255,  86/255, 253/255 }, -- Void
  [5] = { 212/255, 166/255,  86/255 }, -- Sandworm Ochre-Gold
}

-- 12-point sunburst bronze medallion vertices (normalized radius=1, matches index.html:96)
local MED_OUTER_R = 1.0
local MED_INNER_R = 0.78
local MED_STAR_PTS = {}
local MED_STAR_VERTS = {}
for i = 0, 23 do
  local a = -PI * 0.5 + (i / 24) * TAU
  local r = (i % 2 == 0) and MED_OUTER_R or MED_INNER_R
  MED_STAR_PTS[i + 1] = { cos(a) * r, sin(a) * r }
  MED_STAR_VERTS[i * 2 + 1] = cos(a) * r
  MED_STAR_VERTS[i * 2 + 2] = sin(a) * r
end

local D_4_4 = { 4, 4 }
local D_2_3 = { 2, 3 }

-- Static color & option tables (zero per-frame GC)
local COL_SHADOW_92   = { 0, 0, 0, 0.92 }
local COL_HP_LBL      = { 241/255, 238/255, 235/255, 0.96 }
local COL_XP_LBL      = { 241/255, 238/255, 235/255, 0.95 }
local COL_LBL_MUTED   = { 185/255, 180/255, 168/255, 0.95 }
local COL_WAVE_TXT    = { 234/255, 220/255, 189/255, 0.98 }
local COL_BOSS_NAME         = { 236/255, 213/255, 178/255, 1 }
local COL_BOSS_ENRAGED      = { 1, 149/255, 138/255, 1 }
local COL_BOSS_TAG_SUBMERGED= { 232/255, 197/255, 136/255, 1 }
local COL_BOSS_TAG_EXPOSED  = { 200/255, 245/255,  96/255, 1 }
local COL_BOSS_TAG_SHIELD   = { 158/255, 214/255, 240/255, 1 }
local COL_BOSS_TAG_VULN     = { 255/255, 209/255, 102/255, 1 }
local COL_LVL_VAL     = { 164/255, 225/255, 232/255 }
local COL_KILLS_VAL   = { 242/255, 217/255, 214/255 }
local COL_GOLD_VAL    = { 234/255, 210/255, 155/255 }
local COL_TIME_VAL    = { 1, 234/255, 167/255 }
local OPT_SILENT      = { silent = true }
local EMPTY_OPTS      = {}
local numFmtCache     = {
  lang = nil,
  level = nil, levelStr = "1",
  kills = nil, killsStr = "0",
  gold = nil, goldStr = "0",
  sec = nil, secStr = "00:00",
  bossRem = nil, bossRemStr = "00:00",
  hpCur = nil, hpMax = nil, hpStr = "0 / 0",
  xpCur = nil, xpMax = nil, xpStr = "0 / 20",
  waveRaw = nil, waveFont = nil, waveMaxW = nil, waveStr = "",
}
local medOptsScratch  = {}
local curOnPauseClick = nil
local curOnUltTap     = nil
local function dispatchPauseClick()
  if curOnPauseClick then curOnPauseClick() end
end
local function dispatchUltTap()
  if curOnUltTap then curOnUltTap() end
end

local BOSS_SHORT_KEYS = {
  [1] = "match.canvas.vampire",
  [2] = "match.canvas.monolith",
  [3] = "match.canvas.reaper",
  [4] = "match.canvas.sovereign",
  [5] = "match.canvas.sandworm",
}

local hudTextLang = nil
local hudTxt = { bossNames = {}, bossShortNames = {} }
local function getHudTextCache()
  local lang = i18n.getLanguage and i18n.getLanguage() or "pt-BR"
  if hudTextLang ~= lang then
    hudTextLang = lang
    hudTxt.health = theme.utf8Upper(i18n.t("match.hud.health"))
    hudTxt.xp = theme.utf8Upper(i18n.t("match.hud.xp"))
    hudTxt.boss = theme.utf8Upper(i18n.t("match.common.boss")) .. " "
    hudTxt.openChest = theme.utf8Upper(i18n.t("match.hud.openChest"))
    hudTxt.levelShort = theme.utf8Upper(i18n.t("match.hud.levelShort"))
    hudTxt.kills = theme.utf8Upper(i18n.t("match.hud.kills"))
    hudTxt.gold = theme.utf8Upper(i18n.t("match.hud.gold"))
    hudTxt.altarTitle = theme.utf8Upper(i18n.t("match.hud.altarTitle"))
    hudTxt.tagSubmerged = "  [" .. theme.utf8Upper(i18n.t("match.hud.bossSubmerged")) .. "]"
    hudTxt.tagShieldLbl = theme.utf8Upper(i18n.t("match.hud.bossShield"))
    hudTxt.tagVulnerable = "  [" .. theme.utf8Upper(i18n.t("match.hud.bossVulnerable")) .. "]"
    hudTxt.tagExposedLbl = theme.utf8Upper(i18n.t("match.hud.bossExposed"))
    for bid = 1, 5 do
      local nKey = "creatures.BOSS_" .. bid .. ".name"
      local nVal = i18n.t(nKey)
      hudTxt.bossNames[bid] = (nVal and nVal ~= nKey) and theme.utf8Upper(nVal) or ""
      local sKey = BOSS_SHORT_KEYS[bid]
      local sVal = sKey and i18n.t(sKey) or nil
      hudTxt.bossShortNames[bid] = (sVal and sVal ~= sKey) and theme.utf8Upper(sVal) or ""
    end
  end
  return hudTxt
end

function M.getLocalizedBossName(boss, useShort)
  local ht = getHudTextCache()
  local bid = boss and boss.bossId
  if bid and bid >= 1 and bid <= 5 then
    local nm = useShort and ht.bossShortNames[bid] or ht.bossNames[bid]
    if nm and nm ~= "" then return nm end
  end
  local fb = boss and (useShort and boss.bannerTitle or boss.title or boss.name) or "BOSS"
  return theme.utf8Upper(fb)
end

-- =========================================================================
-- PRE-COMPILED STATIC GRADIENTS (Zero GC)
-- =========================================================================

local G_BRONZE_SPIKE = vg.linearGradientCompiled(-18, -18, 18, 18, vg.compileStops({
  { 0.00, "#ffeaa7" }, { 0.35, "#d49a1d" }, { 0.70, "#7a4f07" }, { 1.00, "#2a1801" },
}))
local G_BRONZE_RIM = vg.linearGradientCompiled(0, -14, 0, 14, vg.compileStops({
  { 0.00, "#2a1801" }, { 0.50, "#6e4608" }, { 1.00, "#e6a110" },
}))

local G_HP_GHOST = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, "#d35400" }, { 1.00, "#f39c12" },
}))
local G_HP_FILL = vg.linearGradientCompiled(0, 0, 0, 24, vg.compileStops({
  { 0.00, "#bc555a" }, { 1.00, "#7b293b" },
}))
local G_XP_FILL = vg.linearGradientCompiled(0, 0, 0, 24, vg.compileStops({
  { 0.00, "#438f9e" }, { 1.00, "#215969" },
}))
local G_XP_QUEUED = vg.linearGradientCompiled(0, 0, 0, 24, vg.compileStops({
  { 0.00, "#ffeaa7" }, { 0.45, "#f1c40f" }, { 1.00, "#e67e22" },
}))
local G_BAR_GLOSS = vg.linearGradientCompiled(0, 0, 0, 10, vg.compileStops({
  { 0.00, { 1, 1, 1, 0.22 } }, { 0.80, { 1, 1, 1, 0.04 } }, { 1.00, { 1, 1, 1, 0.0 } },
}))
local G_SHIMMER = vg.linearGradientCompiled(0, 0, 120, 0, vg.compileStops({
  { 0.00, { 1, 1, 1, 0.0 } }, { 0.50, { 1, 1, 1, 0.28 } }, { 1.00, { 1, 1, 1, 0.0 } },
}))

-- Boss 4-stop themed fill gradients (hud.css:1068-1124)
local G_BOSS_GHOST = vg.linearGradientCompiled(0, 0, 0, 14, vg.compileStops({
  { 0.00, "#ffeaa7" }, { 0.35, "#f39c12" }, { 0.75, "#d35400" }, { 1.00, "#b33939" },
}))
local G_BOSS_FILL = {
  [1] = vg.linearGradientCompiled(0, 0, 0, 14, vg.compileStops({
    { 0.00, "#ff7675" }, { 0.30, "#d63031" }, { 0.70, "#850c0c" }, { 1.00, "#3a0000" },
  })),
  [2] = vg.linearGradientCompiled(0, 0, 0, 14, vg.compileStops({
    { 0.00, "#f39c12" }, { 0.30, "#d35400" }, { 0.70, "#a32c02" }, { 1.00, "#480f00" },
  })),
  [3] = vg.linearGradientCompiled(0, 0, 0, 14, vg.compileStops({
    { 0.00, "#81ecec" }, { 0.30, "#00cec9" }, { 0.70, "#0984e3" }, { 1.00, "#04254b" },
  })),
  [4] = vg.linearGradientCompiled(0, 0, 0, 14, vg.compileStops({
    { 0.00, "#f368e0" }, { 0.30, "#8e44ad" }, { 0.70, "#48146e" }, { 1.00, "#1e0533" },
  })),
  [5] = vg.linearGradientCompiled(0, 0, 0, 14, vg.compileStops({
    { 0.00, "#f5dc99" }, { 0.30, "#d4a656" }, { 0.70, "#8c5f24" }, { 1.00, "#3b2209" },
  })),
}
local G_BOSS_ENRAGED = vg.linearGradientCompiled(0, 0, 0, 14, vg.compileStops({
  { 0.00, "#ffd32a" }, { 0.25, "#ff3f34" }, { 0.65, "#d63031" }, { 1.00, "#660505" },
}))
local G_BOSS_SPARK = vg.linearGradientCompiled(0, 0, 8, 0, vg.compileStops({
  { 0.00, { 1, 1, 1, 0.0 } }, { 0.65, { 1, 0.92, 0.68, 0.72 } }, { 1.00, { 1, 1, 1, 0.98 } },
}))
local G_BOSS_FLASH = vg.radialGradient(0, 0, 0, 0, 0, 120, {
  { 0.00, { 1, 1, 1, 0.65 } }, { 0.80, { 1, 1, 1, 0.0 } },
})
G_BOSS_FLASH.stopsId = nil

-- Blood Altar HUD gradients (hud.css:1680-1873)
local G_ALTAR_BG = vg.linearGradientCompiled(0, 0, 0, 28, vg.compileStops({
  { 0.00, "#2a0b10" }, { 0.50, "#120406" }, { 1.00, "#080203" },
}))
local G_ALTAR_FILL_NORM = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, "#c0392b" }, { 1.00, "#ff3838" },
}))
local G_ALTAR_FILL_WARN = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, "#ff1744" }, { 1.00, "#ff5252" },
}))
local G_ALTAR_FILL_GOLD = vg.linearGradientCompiled(0, 0, 100, 0, vg.compileStops({
  { 0.00, "#f39c12" }, { 1.00, "#ffd166" },
}))

-- Mobile Blood Altar Touch Button gradients (index.html:2049-2058)
local G_ALTAR_TOUCH_BG = vg.radialGradientCompiled(0, 0, 0, 0, 0, 31, vg.compileStops({
  { 0.00, "#2c080d" }, { 0.70, "#150406" }, { 1.00, "#090203" },
}))
local G_ALTAR_TOUCH_HALO = vg.radialGradient(0, 0, 6, 0, 0, 48, {
  { 0.00, { 1, 40/255, 40/255, 0.45 } },
  { 0.50, { 180/255, 20/255, 20/255, 0.20 } },
  { 1.00, { 0, 0, 0, 0.0 } },
})
G_ALTAR_TOUCH_HALO.stopsId = nil

-- Responsive layout mode helper
function M.getLayoutMode(viewW, viewH)
  if viewW > viewH and viewH <= 520 then
    return "landscape_short"
  elseif viewW <= 760 or viewH > viewW then
    return "portrait"
  end
  return "desktop"
end

-- =========================================================================
-- UPDATE & STATE
-- =========================================================================

function M.update(world, player, dt, audioMod)
  clock = clock + (dt or 0.016)
  if not world or not player then
    ultButtonRenderer.update(dt or 0.016, nil)
    return
  end

  ultButtonRenderer.update(dt or 0.016, player)

  -- HP ghost bar + damage micro-shake
  if not world.hpGhost or world.hpGhost < player.hp then
    world.hpGhost = player.hp
    world.hpGhostDelay = 0
  elseif world.hpGhost > player.hp then
    if (world.prevHpSnap or player.hp) > player.hp then
      world.hpShakeTimer = 0.16
      world.hpGhostDelay = (player.hp <= 0) and 0.20 or 0.34
    end
    if (world.hpGhostDelay or 0) > 0 then
      world.hpGhostDelay = world.hpGhostDelay - dt
    else
      local rate = (player.hp <= 0) and max(150, player.maxHp * 1.5) or max(60, player.maxHp * 0.45)
      world.hpGhost = max(player.hp, world.hpGhost - rate * dt)
    end
  end
  world.prevHpSnap = player.hp
  if (world.hpShakeTimer or 0) > 0 then
    world.hpShakeTimer = max(0, world.hpShakeTimer - dt)
  end
  if (world.xpQueuedPulseTimer or 0) > 0 then
    world.xpQueuedPulseTimer = max(0, world.xpQueuedPulseTimer - dt)
  end

  -- Boss ghost bar + hit-flash
  local boss = world.currentBoss
  if world.bossMode and boss and not boss.dead then
    if not world.bossHpGhost or world.bossHpGhost < boss.hp then
      world.bossHpGhost = boss.hp
      world.bossHpGhostDelay = 0
    elseif world.bossHpGhost > boss.hp then
      if (world.prevBossHpSnap or boss.hp) > boss.hp + 0.5 then
        world.bossHitShakeTimer = 0.15
        world.bossHitFlashTimer = 0.15
        world.bossHpGhostDelay = 0.30
      end
      if (world.bossHpGhostDelay or 0) > 0 then
        world.bossHpGhostDelay = world.bossHpGhostDelay - dt
      else
        world.bossHpGhost = max(boss.hp, world.bossHpGhost - (boss.maxHp or 100) * 0.45 * dt)
      end
    end
    world.prevBossHpSnap = boss.hp
    if (world.bossHitShakeTimer or 0) > 0 then
      world.bossHitShakeTimer = max(0, world.bossHitShakeTimer - dt)
    end
    if (world.bossHitFlashTimer or 0) > 0 then
      world.bossHitFlashTimer = max(0, world.bossHitFlashTimer - dt)
    end
  end

  -- ULT ready flare & SFX on cooldown completion
  local isReady = (player.skillCd or 0) <= 0
  if isReady and world.ultReadyPrev == false then
    world.ultReadyFlareTimer = 0.70
    if audioMod and audioMod.play then
      local sfx = HERO_READY_SFX[player.characterKey or "KNIGHT"] or "holy_ready"
      audioMod.play(sfx, 0.85, { noJitter = true })
    end
  end
  world.ultReadyPrev = isReady
  if (world.ultReadyFlareTimer or 0) > 0 then
    world.ultReadyFlareTimer = max(0, world.ultReadyFlareTimer - dt)
  end
  if (world.ultBurstTimer or 0) > 0 then
    world.ultBurstTimer = max(0, world.ultBurstTimer - dt)
  end
  ultBurstTimer = world.ultBurstTimer or 0
end

function M.triggerUltBurst(world, heroKey)
  if world then world.ultBurstTimer = 0.45 end
  ultBurstTimer = 0.45
  ultButtonRenderer.triggerBurst(heroKey)
end

-- =========================================================================
-- 12-POINT SCULPTED BRONZE MEDALLION (index.html:95-199) + 2x Offscreen Cache
-- =========================================================================

local medallionCache = {}
local hudIconCache = {}

-- Zero-shader gradient Meshes for HP/XP bar fills, gloss & shimmer
local barGradMesh = nil
local barGradVerts = {
  { 0, 0, 0, 0, 1, 1, 1, 1 },
  { 0, 0, 0, 0, 1, 1, 1, 1 },
  { 0, 0, 0, 0, 1, 1, 1, 1 },
  { 0, 0, 0, 0, 1, 1, 1, 1 },
}
local shimmerMesh = nil
local shimmerVerts = {
  { 0, 0, 0, 0, 1, 1, 1, 0 },
  { 0, 0, 0, 0, 1, 1, 1, 0 },
  { 0, 0, 0, 0, 1, 1, 1, 0.28 },
  { 0, 0, 0, 0, 1, 1, 1, 0.28 },
  { 0, 0, 0, 0, 1, 1, 1, 0 },
  { 0, 0, 0, 0, 1, 1, 1, 0 },
}

local function drawVGradRect(x, y, w, h, r0, g0, b0, a0, r1, g1, b1, a1)
  if w <= 0 or h <= 0 then return end
  if not barGradMesh then barGradMesh = love.graphics.newMesh(4, "fan", "stream") end
  local v = barGradVerts
  v[1][1], v[1][2] = x, y
  v[1][5], v[1][6], v[1][7], v[1][8] = r0, g0, b0, a0
  v[2][1], v[2][2] = x + w, y
  v[2][5], v[2][6], v[2][7], v[2][8] = r0, g0, b0, a0
  v[3][1], v[3][2] = x + w, y + h
  v[3][5], v[3][6], v[3][7], v[3][8] = r1, g1, b1, a1
  v[4][1], v[4][2] = x, y + h
  v[4][5], v[4][6], v[4][7], v[4][8] = r1, g1, b1, a1
  barGradMesh:setVertices(v)
  love.graphics.setShader()
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(barGradMesh)
end

local function drawHGradRect(x, y, w, h, r0, g0, b0, a0, r1, g1, b1, a1)
  if w <= 0 or h <= 0 then return end
  if not barGradMesh then barGradMesh = love.graphics.newMesh(4, "fan", "stream") end
  local v = barGradVerts
  v[1][1], v[1][2] = x, y
  v[1][5], v[1][6], v[1][7], v[1][8] = r0, g0, b0, a0
  v[2][1], v[2][2] = x + w, y
  v[2][5], v[2][6], v[2][7], v[2][8] = r1, g1, b1, a1
  v[3][1], v[3][2] = x + w, y + h
  v[3][5], v[3][6], v[3][7], v[3][8] = r1, g1, b1, a1
  v[4][1], v[4][2] = x, y + h
  v[4][5], v[4][6], v[4][7], v[4][8] = r0, g0, b0, a0
  barGradMesh:setVertices(v)
  love.graphics.setShader()
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(barGradMesh)
end

local function drawShimmerRect(x, y, w, h, alphaMul)
  if w <= 0 or h <= 0 then return end
  if not shimmerMesh then shimmerMesh = love.graphics.newMesh(6, "strip", "stream") end
  local v = shimmerVerts
  local mid = x + w * 0.5
  local aMid = 0.28 * (alphaMul or 1)
  v[1][1], v[1][2] = x, y;         v[1][8] = 0
  v[2][1], v[2][2] = x, y + h;     v[2][8] = 0
  v[3][1], v[3][2] = mid, y;       v[3][8] = aMid
  v[4][1], v[4][2] = mid, y + h;   v[4][8] = aMid
  v[5][1], v[5][2] = x + w, y;     v[5][8] = 0
  v[6][1], v[6][2] = x + w, y + h; v[6][8] = 0
  shimmerMesh:setVertices(v)
  love.graphics.setShader()
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(shimmerMesh)
end

local function getCachedHudIcon(key, size, col)
  local cacheKey = key .. ":" .. tostring(floor(size + 0.5))
  local c = hudIconCache[cacheKey]
  if c then return c end
  local lg = love.graphics
  local dim = 32
  c = lg.newCanvas(dim, dim, { msaa = 0 })
  c:setFilter("linear", "linear")
  local prevC = lg.getCanvas()
  local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
  local prevBlend, prevAlpha = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setCanvas({ c, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  vg.push()
  vg.setIdentity()
  vg.translate(dim * 0.5, dim * 0.5)
  vg.scale(2, 2)
  if key == "skull" or key == "horned_skull" then
    vectorIcons.drawNavIcon(key, 0, 0, size, col, 1)
  elseif key == "gold_gem" then
    vg.setFillColor(col[1], col[2], col[3], 1)
    vg.beginPath(); vg.moveTo(0, -6.2); vg.lineTo(4.5, 0); vg.lineTo(0, 6.2); vg.lineTo(-4.5, 0); vg.closePath(); vg.fill()
    vg.setStrokeColor(1, 240/255, 190/255, 0.85)
    vg.setLineWidth(0.9); vg.stroke()
  elseif key == "clock" then
    vg.setStrokeColor(col[1], col[2], col[3], 0.95)
    vg.setLineWidth(1.5)
    vg.strokeCircle(0, 0, 5.5, 14)
    vg.beginPath(); vg.moveTo(0, -3); vg.lineTo(0, 0); vg.lineTo(2.2, 1.5); vg.stroke()
  elseif key == "crossed_swords" then
    vg.setStrokeColor(col[1], col[2], col[3], 0.85)
    vg.setLineWidth(1.5)
    vg.setLineCap("round")
    vg.beginPath(); vg.moveTo(-4, -4); vg.lineTo(4, 4); vg.stroke()
    vg.beginPath(); vg.moveTo(4, -4); vg.lineTo(-4, 4); vg.stroke()
    vg.beginPath(); vg.moveTo(-4, 1); vg.lineTo(-1, 4); vg.stroke()
    vg.beginPath(); vg.moveTo(4, 1); vg.lineTo(1, 4); vg.stroke()
  end
  vg.pop()
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
  lg.setBlendMode(prevBlend, prevAlpha)
  lg.setColor(pr, pg, pb, pa)
  hudIconCache[cacheKey] = c
  return c
end

function M.clearMedallionCache()
  for k, entry in pairs(medallionCache) do
    if entry.canvas then entry.canvas:release() end
    medallionCache[k] = nil
  end
  for k, c in pairs(hudIconCache) do
    if c then c:release() end
    hudIconCache[k] = nil
  end
end

local function drawDiamond(cx, cy, rx, ry)
  vg.beginPath()
  vg.moveTo(cx, cy - ry)
  vg.lineTo(cx + rx, cy)
  vg.lineTo(cx, cy + ry)
  vg.lineTo(cx - rx, cy)
  vg.closePath()
end

local function drawHeartGlyph(cx, cy, s, r, g, b, a)
  vg.push()
  vg.translate(cx, cy + s * 0.06)
  vg.setFillColor(r, g, b, a)
  -- Two overlapping convex upper lobes + lower triangular apex (zero triangulation risk!)
  vg.fillCircle(-s * 0.30, -s * 0.22, s * 0.34, 14)
  vg.fillCircle( s * 0.30, -s * 0.22, s * 0.34, 14)
  vg.beginPath()
  vg.moveTo(-s * 0.60, -s * 0.06)
  vg.lineTo( s * 0.60, -s * 0.06)
  vg.lineTo(0, s * 0.66)
  vg.closePath()
  vg.fill()
  vg.pop()
end

local function drawFourPointStar(cx, cy, rOuter, rInner)
  drawDiamond(cx, cy, rOuter, rInner); vg.fill()
  drawDiamond(cx, cy, rInner, rOuter); vg.fill()
end

local function getCachedMedallion(kind, radius)
  local rKey = floor(radius * 2 + 0.5)
  local cacheKey = tostring(kind) .. ":" .. tostring(rKey)
  local entry = medallionCache[cacheKey]
  if entry then return entry end

  local lg = love.graphics
  local r = rKey * 0.5
  local half = math.ceil(r + 4)
  local cw = half * 4 -- 2x supersampled
  local ch = half * 4
  local canvas = lg.newCanvas(cw, ch, { msaa = 0 })
  canvas:setFilter("linear", "linear")

  local prevC = lg.getCanvas()
  local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
  local prevBlend, prevAlphaMode = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()

  lg.push("all")
  lg.setScissor()
  lg.setCanvas({ canvas, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")

  vg.push()
  vg.setIdentity()
  vg.translate(cw * 0.5, ch * 0.5)
  vg.scale(2, 2)

  -- Soft drop shadow beneath medallion
  vg.setFillColor(0, 0, 0, 0.42)
  vg.fillCircle(0, 2, r * 0.92, 20)

  -- 12-point sunburst bronze star (12 convex quads from origin -> zero triangulation bugs)
  vg.push()
  vg.scale(r, r)
  G_BRONZE_SPIKE.x0, G_BRONZE_SPIKE.y0 = -1, -1
  G_BRONZE_SPIKE.x1, G_BRONZE_SPIKE.y1 = 1, 1
  vg.setFillGradient(G_BRONZE_SPIKE)
  for i = 0, 11 do
    local p0 = MED_STAR_PTS[i * 2 + 1]
    local p1 = MED_STAR_PTS[i * 2 + 2]
    local p2 = MED_STAR_PTS[((i * 2 + 2) % 24) + 1]
    vg.beginPath()
    vg.moveTo(0, 0)
    vg.lineTo(p0[1], p0[2])
    vg.lineTo(p1[1], p1[2])
    vg.lineTo(p2[1], p2[2])
    vg.closePath()
    vg.fill()
  end
  vg.setFillGradient(nil)

  -- Crisp dark outline around all 12 points
  vg.setStrokeColor(26/255, 15/255, 2/255, 0.95)
  vg.setLineWidth(1.2 / max(8, r))
  vg.beginPath()
  vg.moveTo(MED_STAR_VERTS[1], MED_STAR_VERTS[2])
  for i = 3, #MED_STAR_VERTS, 2 do
    vg.lineTo(MED_STAR_VERTS[i], MED_STAR_VERTS[i + 1])
  end
  vg.closePath()
  vg.stroke()
  vg.pop()

  -- Inner bronze rim ring (r = 14/19) + inner disc (r = 11.5/19)
  local rRim = r * (14 / 19)
  local rInner = r * (11.5 / 19)
  vg.setFillColor(8/255, 10/255, 16/255, 1)
  vg.fillCircle(0, 0, rRim, 24)
  G_BRONZE_RIM.y0, G_BRONZE_RIM.y1 = -rRim, rRim
  vg.setStrokeGradient(G_BRONZE_RIM)
  vg.setLineWidth(max(1.2, r * 0.085))
  vg.strokeCircle(0, 0, rRim, 24)
  vg.setStrokeGradient(nil)

  if kind == "boss" then
    vg.setFillColor(20/255, 7/255, 24/255, 1)
  else
    vg.setFillColor(10/255, 13/255, 22/255, 1)
  end
  vg.fillCircle(0, 0, rInner, 22)

  -- Center static glyph
  if kind == "heart" then
    drawHeartGlyph(0, 0, r * 0.64, 1, 56/255, 56/255, 1)
  elseif kind == "xp_star" then
    vg.setFillColor(0, 229/255, 1, 0.25)
    drawFourPointStar(0, 0, r * 0.56, r * 0.16)
    vg.setFillColor(0, 229/255, 1, 1)
    drawFourPointStar(0, 0, r * 0.44, r * 0.13)
  elseif kind == "pause" then
    local bw = r * (3.0 / 19)
    local bh = r * (13.0 / 19)
    local off = r * (3.5 / 19)
    G_BRONZE_SPIKE.x0, G_BRONZE_SPIKE.y0 = -off, -bh * 0.5
    G_BRONZE_SPIKE.x1, G_BRONZE_SPIKE.y1 = off, bh * 0.5
    vg.setFillGradient(G_BRONZE_SPIKE)
    vg.roundRect("fill", -off - bw * 0.5, -bh * 0.5, bw, bh, 0.8)
    vg.roundRect("fill",  off - bw * 0.5, -bh * 0.5, bw, bh, 0.8)
    vg.setFillGradient(nil)
    vg.setStrokeColor(42/255, 24/255, 1/255, 0.9)
    vg.setLineWidth(0.6)
    vg.roundRect("line", -off - bw * 0.5, -bh * 0.5, bw, bh, 0.8)
    vg.roundRect("line",  off - bw * 0.5, -bh * 0.5, bw, bh, 0.8)
  elseif kind == "boss" then
    local icSz = r * 0.94
    vectorIcons.drawNavIcon("horned_skull", 0, 0, icSz, nil, 1)
  end

  vg.pop()
  lg.pop()

  if prevC then
    lg.setCanvas({ prevC, stencil = true })
  else
    lg.setCanvas()
  end
  if prevSx then
    lg.setScissor(prevSx, prevSy, prevSw, prevSh)
  else
    lg.setScissor()
  end
  lg.setBlendMode(prevBlend, prevAlphaMode)
  lg.setColor(pr, pg, pb, pa)

  entry = { canvas = canvas, half = half, ox = cw * 0.5, oy = ch * 0.5 }
  medallionCache[cacheKey] = entry
  return entry
end

function M.drawBronzeMedallion(cx, cy, radius, kind, opts)
  opts = opts or {}
  local t = opts.t or clock
  local wobble = 0
  local scaleM = 1.0
  if kind == "boss" and opts.enraged then
    wobble = sin(t * 7.8) * 0.052 -- ~3deg enraged shake
    scaleM = 1.05
  end

  -- Urgent / enraged ambient glow halo (drawn live)
  if (kind == "heart" and opts.critical) or (kind == "xp_star" and opts.queued) or (kind == "boss" and opts.enraged) then
    local lg = love.graphics
    lg.push()
    lg.translate(cx, cy)
    if wobble ~= 0 then lg.rotate(wobble) end
    if scaleM ~= 1.0 then lg.scale(scaleM, scaleM) end
    if kind == "heart" and opts.critical then
      lg.setColor(1, 56/255, 56/255, 0.24 + 0.16 * sin(t * 7))
      lg.circle("fill", 0, 0, radius + 5, 22)
    elseif kind == "xp_star" and opts.queued then
      lg.setColor(241/255, 196/255, 15/255, 0.28 + 0.16 * sin(t * 7))
      lg.circle("fill", 0, 0, radius + 5, 22)
    elseif kind == "boss" and opts.enraged then
      lg.setColor(1, 56/255, 56/255, 0.30 + 0.18 * sin(t * 8))
      lg.circle("fill", 0, 0, radius + 6, 24)
    end
    lg.pop()
  end

  -- Blit 2x supersampled cached medallion
  local lg = love.graphics
  local entry = getCachedMedallion(kind, radius)
  local prevBlend, prevAlphaMode = lg.getBlendMode()
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(1, 1, 1, 1)
  lg.draw(entry.canvas, cx, cy, wobble, 0.5 * scaleM, 0.5 * scaleM, entry.ox, entry.oy)
  lg.setBlendMode(prevBlend, prevAlphaMode)

  -- Dynamic Boss pulsing red eyes overlay
  if kind == "boss" then
    local icSz = radius * 0.94
    local ep = 0.5 + 0.5 * sin(t * 3.5)
    lg.push()
    lg.translate(cx, cy)
    if wobble ~= 0 then lg.rotate(wobble) end
    if scaleM ~= 1.0 then lg.scale(scaleM, scaleM) end
    lg.setColor(1, 23/255 + ep * 0.36, 68/255 + ep * 0.18, 0.85)
    lg.circle("fill", -icSz * 0.115, -icSz * 0.02, icSz * 0.068, 8)
    lg.circle("fill",  icSz * 0.115, -icSz * 0.02, icSz * 0.068, 8)
    lg.pop()
  end
  lg.setColor(1, 1, 1, 1)
end

-- =========================================================================
-- BAR RENDERERS (HP, XP, BOSS) — 1:1 hud-layout.css + hud.css
-- =========================================================================

local pipMesh = nil
local pipVerts = {}
for i = 1, 108 do
  pipVerts[i] = { 0, 0, 0, 0, 1, 1, 1, 1 }
end

local function drawNinePips(bx, by, bw, bh, alpha)
  local a = alpha or 0.35
  local lg = love.graphics
  if not pipMesh then
    pipMesh = lg.newMesh(108, "triangles", "stream")
  end
  local y0, y1 = by + 1, by + bh - 1
  local darkA = 0.55 * a
  local litA = 0.18 * a
  local vi = 1
  for p = 1, 9 do
    local px = bx + bw * p * 0.1
    -- Dark 1px bar (2 tris)
    local x0, x1 = px - 0.5, px + 0.5
    local v = pipVerts[vi]; v[1], v[2], v[5], v[6], v[7], v[8] = x0, y0, 0, 0, 0, darkA
    v = pipVerts[vi + 1]; v[1], v[2], v[5], v[6], v[7], v[8] = x1, y0, 0, 0, 0, darkA
    v = pipVerts[vi + 2]; v[1], v[2], v[5], v[6], v[7], v[8] = x1, y1, 0, 0, 0, darkA
    v = pipVerts[vi + 3]; v[1], v[2], v[5], v[6], v[7], v[8] = x0, y0, 0, 0, 0, darkA
    v = pipVerts[vi + 4]; v[1], v[2], v[5], v[6], v[7], v[8] = x1, y1, 0, 0, 0, darkA
    v = pipVerts[vi + 5]; v[1], v[2], v[5], v[6], v[7], v[8] = x0, y1, 0, 0, 0, darkA
    vi = vi + 6
    -- Lit 1px highlight bar (2 tris)
    local lx0, lx1 = px + 0.5, px + 1.5
    v = pipVerts[vi]; v[1], v[2], v[5], v[6], v[7], v[8] = lx0, y0, 1, 1, 1, litA
    v = pipVerts[vi + 1]; v[1], v[2], v[5], v[6], v[7], v[8] = lx1, y0, 1, 1, 1, litA
    v = pipVerts[vi + 2]; v[1], v[2], v[5], v[6], v[7], v[8] = lx1, y1, 1, 1, 1, litA
    v = pipVerts[vi + 3]; v[1], v[2], v[5], v[6], v[7], v[8] = lx0, y0, 1, 1, 1, litA
    v = pipVerts[vi + 4]; v[1], v[2], v[5], v[6], v[7], v[8] = lx1, y1, 1, 1, 1, litA
    v = pipVerts[vi + 5]; v[1], v[2], v[5], v[6], v[7], v[8] = lx0, y1, 1, 1, 1, litA
    vi = vi + 6
  end
  pipMesh:setVertices(pipVerts)
  lg.setColor(1, 1, 1, 1)
  lg.draw(pipMesh)
end

function M.drawHpBar(x, y, w, world, player, mode, opts)
  opts = opts or EMPTY_OPTS
  local isCompact = (mode == "landscape_short")
  local medR = isCompact and 14 or 17
  local gap = isCompact and 6 or 8
  local bh = isCompact and 22 or 24
  local rowH = isCompact and 32 or 38
  local shakeX = ((world.hpShakeTimer or 0) > 0) and sin(clock * 90) * 2.5 or 0
  local bx = x + medR * 2 + gap + shakeX
  local bw = max(40, w - (medR * 2 + gap))
  local by = y + (rowH - bh) * 0.5

  local hp = max(0, player.hp or 0)
  local maxHp = max(1, player.maxHp or 1)
  local ratio = max(0, min(1, hp / maxHp))
  local gRatio = max(ratio, min(1, (world.hpGhost or hp) / maxHp))
  local critical = (ratio <= 0.30 and hp > 0)

  medOptsScratch.critical = critical
  medOptsScratch.queued = nil
  medOptsScratch.enraged = nil
  medOptsScratch.t = opts.t or clock
  M.drawBronzeMedallion(x + medR + shakeX, y + rowH * 0.5, medR, "heart", medOptsScratch)

  local lg = love.graphics
  lg.setShader()

  if critical then
    lg.setColor(1, 56/255, 56/255, 0.18 + 0.12 * sin(clock * 7))
    lg.rectangle("fill", bx - 2, by - 2, bw + 4, bh + 4, 6, 6)
  end

  -- Dark recessed track
  lg.setColor(7/255, 11/255, 17/255, 0.98)
  lg.rectangle("fill", bx, by, bw, bh, 4, 4)

  -- Ghost damage bar (zero gradient.glsl!)
  if gRatio > ratio + 0.002 then
    local gw = max(2, (bw - 2) * gRatio)
    drawHGradRect(bx + 1, by + 1, gw, bh - 2, 211/255, 84/255, 0, 1, 243/255, 156/255, 18/255, 1)
  end

  -- Active HP fill (zero gradient.glsl!)
  if ratio > 0 then
    local fw = max(2, (bw - 2) * ratio)
    drawVGradRect(bx + 1, by + 1, fw, bh - 2, 188/255, 85/255, 90/255, 1, 123/255, 41/255, 59/255, 1)

    -- Leading fill-spark (2px crisp white edge)
    if ratio > 0.02 and ratio < 0.995 then
      lg.setColor(1, 1, 1, 0.65)
      lg.rectangle("fill", bx + fw - 1, by + 1, 2, bh - 2)
    end
  end

  -- Top glass gloss (42% height, zero gradient.glsl!)
  drawVGradRect(bx + 1, by + 1, bw - 2, (bh - 2) * 0.42, 1, 1, 1, 0.22, 1, 1, 1, 0.0)

  drawNinePips(bx, by, bw, bh, 0.45)

  -- Outer bronze/critical border
  if critical then
    lg.setColor(1, 56/255, 56/255, 0.65 + 0.35 * sin(clock * 7))
    lg.setLineWidth(1.6)
  else
    lg.setColor(184/255, 152/255, 99/255, 0.38)
    lg.setLineWidth(1.0)
  end
  lg.rectangle("line", bx, by, bw, bh, 4, 4)
  lg.setLineWidth(1.0)

  -- Left label + right readout with dark shadows
  local lf = theme.font("outfit", 9, 600)
  local lbl = getHudTextCache().health
  local ly = by + (bh - lf:getHeight()) * 0.5
  theme.drawTrackedTextShadowed(lbl, bx + 10, ly, nil, lf, COL_HP_LBL, "left", 1.4, 0.92)

  local vf = theme.font("outfit", 12, 600)
  local hpCurInt, hpMaxInt = floor(hp + 0.5), floor(maxHp + 0.5)
  if numFmtCache.hpCur ~= hpCurInt or numFmtCache.hpMax ~= hpMaxInt then
    numFmtCache.hpCur, numFmtCache.hpMax = hpCurInt, hpMaxInt
    numFmtCache.hpStr = tostring(hpCurInt) .. " / " .. tostring(hpMaxInt)
  end
  local hpTxt = numFmtCache.hpStr
  local vy = by + (bh - vf:getHeight()) * 0.5
  lg.setFont(vf)
  lg.setColor(0, 0, 0, 0.92)
  lg.printf(hpTxt, bx, vy + 1, bw - 9, "right")
  lg.setColor(241/255, 242/255, 246/255, 0.98)
  lg.printf(hpTxt, bx, vy, bw - 9, "right")
  lg.setColor(1, 1, 1, 1)
end

function M.drawXpBar(x, y, w, world, player, mode, opts)
  opts = opts or EMPTY_OPTS
  local isCompact = (mode == "landscape_short")
  local medR = isCompact and 14 or 17
  local gap = isCompact and 6 or 8
  local bh = isCompact and 22 or 24
  local rowH = isCompact and 32 or 38
  local bx = x + medR * 2 + gap
  local bw = max(40, w - (medR * 2 + gap))
  local by = y + (rowH - bh) * 0.5

  local xp = max(0, player.xp or 0)
  local nextXp = max(1, player.nextXp or 20)
  local ratio = max(0, min(1, xp / nextXp))
  local queued = (world.xpQueuedPulseTimer or 0) > 0 or (world.pendingLevelUps or 0) > 0
  local t = opts.t or clock

  medOptsScratch.critical = nil
  medOptsScratch.queued = queued
  medOptsScratch.enraged = nil
  medOptsScratch.t = t
  M.drawBronzeMedallion(x + medR, y + rowH * 0.5, medR, "xp_star", medOptsScratch)

  local lg = love.graphics
  lg.setShader()

  lg.setColor(7/255, 11/255, 17/255, 0.98)
  lg.rectangle("fill", bx, by, bw, bh, 4, 4)

  if ratio > 0 then
    local fw = max(2, (bw - 2) * ratio)
    if queued then
      drawVGradRect(bx + 1, by + 1, fw, bh - 2, 1, 234/255, 167/255, 1, 230/255, 126/255, 34/255, 1)
    else
      drawVGradRect(bx + 1, by + 1, fw, bh - 2, 67/255, 143/255, 158/255, 1, 33/255, 89/255, 105/255, 1)
    end

    -- Scissored animated aetherShimmer wave (zero gradient.glsl!)
    if fw > 16 then
      local psx, psy, psw, psh = lg.getScissor()
      lg.intersectScissor(floor(bx + 1), floor(by + 1), max(1, floor(fw + 0.5)), max(1, floor(bh - 2)))
      local prog = (t / 2.4) % 1
      local sw = max(48, fw * 0.55)
      local sx = bx - sw + prog * (fw + sw * 2)
      drawShimmerRect(sx, by + 1, sw, bh - 2, 0.32)
      if psx then lg.setScissor(psx, psy, psw, psh) else lg.setScissor() end
    end

    if ratio > 0.02 and ratio < 0.995 then
      lg.setColor(1, 1, 1, 0.65)
      lg.rectangle("fill", bx + fw - 1, by + 1, 2, bh - 2)
    end
  end

  drawVGradRect(bx + 1, by + 1, bw - 2, (bh - 2) * 0.42, 1, 1, 1, 0.22, 1, 1, 1, 0.0)

  drawNinePips(bx, by, bw, bh, 0.45)

  lg.setColor(184/255, 152/255, 99/255, 0.36)
  lg.setLineWidth(1.0)
  lg.rectangle("line", bx, by, bw, bh, 4, 4)

  local lf = theme.font("outfit", 9, 600)
  local lbl = getHudTextCache().xp
  local ly = by + (bh - lf:getHeight()) * 0.5
  theme.drawTrackedTextShadowed(lbl, bx + 10, ly, nil, lf, COL_XP_LBL, "left", 1.4, 0.92)

  local vf = theme.font("outfit", 12, 600)
  local xpCurInt, xpMaxInt = floor(xp), floor(nextXp)
  if numFmtCache.xpCur ~= xpCurInt or numFmtCache.xpMax ~= xpMaxInt then
    numFmtCache.xpCur, numFmtCache.xpMax = xpCurInt, xpMaxInt
    numFmtCache.xpStr = tostring(xpCurInt) .. " / " .. tostring(xpMaxInt)
  end
  local xpTxt = numFmtCache.xpStr
  local vy = by + (bh - vf:getHeight()) * 0.5
  lg.setFont(vf)
  lg.setColor(0, 0, 0, 0.92)
  lg.printf(xpTxt, bx, vy + 1, bw - 9, "right")
  lg.setColor(241/255, 242/255, 246/255, 0.98)
  lg.printf(xpTxt, bx, vy, bw - 9, "right")
  lg.setColor(1, 1, 1, 1)
end

function M.drawBossBar(x, y, w, world, boss, mode, opts)
  opts = opts or EMPTY_OPTS
  local bid = max(1, boss.bossId or 1)
  local isCompact = (mode == "landscape_short")
  local isPortrait = (mode == "portrait")
  local topRowH = isCompact and 17 or 20
  local barH = isCompact and 10 or 12
  local shakeX = ((world.bossHitShakeTimer or 0) > 0) and sin(clock * 110) * 2.5 or 0
  local bx = x + shakeX
  local bw = max(40, w)
  local barY = y + topRowH + 3
  local t = opts.t or clock

  local maxHp = max(1, boss.maxHp or 1)
  local hp = max(0, boss.hp or 0)
  local hpPct = max(0, min(1, hp / maxHp))
  local gPct = max(hpPct, min(1, (world.bossHpGhost or hp) / maxHp))
  local enraged = not not boss.isEnraged

  local ht = getHudTextCache()

  -- Top header row: Name + optional status | Raw HP + %
  local lg = love.graphics
  local pctTxt = tostring(floor(hpPct * 100 + 0.5)) .. "%"
  local pf = theme.font("outfit", 12, 700)
  local pctW = pf:getWidth(pctTxt)
  local py = y + (topRowH - pf:getHeight()) * 0.5
  lg.setFont(pf)
  lg.setColor(0, 0, 0, 0.92)
  lg.printf(pctTxt, bx, py + 1, bw, "right")
  lg.setColor(242/255, 206/255, 193/255, 1)
  lg.printf(pctTxt, bx, py, bw, "right")

  local rawW = 0
  if not isPortrait and not isCompact then
    local rawTxt = i18n.formatNumber(floor(hp + 0.5)) .. " / " .. i18n.formatNumber(floor(maxHp + 0.5)) .. " HP"
    local rf = theme.font("outfit", 10, 700)
    rawW = rf:getWidth(rawTxt)
    local ry = y + (topRowH - rf:getHeight()) * 0.5 + 0.5
    lg.setFont(rf)
    lg.setColor(0, 0, 0, 0.92)
    lg.printf(rawTxt, bx, ry + 1, bw - pctW - 8, "right")
    lg.setColor(186/255, 183/255, 181/255, 1)
    lg.printf(rawTxt, bx, ry, bw - pctW - 8, "right")
  end

  local st = boss.actionState or ""
  local isSub
  if st == "SPAWN_INTRO" then
    isSub = (boss.isSubmerged == true)
    if isSub and bid == 5 and (boss.introDuration or 0) > 0 and boss.introTimer ~= nil then
      local act, classicP = apophisIntro.getBossActInfo(boss)
      if act >= 2 or classicP >= 0.25 then isSub = false end
    end
  else
    isSub = (boss.isSubmerged == true)
      or st == "SUBTERRANEAN" or st == "BURROW_DIVE" or st == "BURROW_CHASE"
      or st == "BREACH_WINDUP" or st == "CATACLYSM_BREACH_WINDUP" or st == "CATACLYSM_BURROW_REPOSITION"
  end
  local tagStr = ""
  local tagCol = nil
  if isSub then
    tagStr = ht.tagSubmerged
    tagCol = COL_BOSS_TAG_SUBMERGED
  elseif (boss.damageMitigation or 0) > 0 then
    tagStr = "  [" .. ht.tagShieldLbl .. " " .. floor(boss.damageMitigation * 100 + 0.5) .. "%]"
    tagCol = COL_BOSS_TAG_SHIELD
  elseif boss.isVulnerable then
    tagStr = ht.tagVulnerable
    tagCol = COL_BOSS_TAG_VULN
  elseif boss.isExposed or (boss.damageTakenMult or 1.0) > 1.05 then
    local expPct = floor((max(1.05, boss.damageTakenMult or 1.35) - 1.0) * 100 + 0.5)
    if boss.isExposed and expPct < 5 then expPct = 35 end
    tagStr = "  [" .. ht.tagExposedLbl .. " +" .. expPct .. "%]"
    tagCol = COL_BOSS_TAG_EXPOSED
  end

  local availTitleW = max(36, bw - pctW - ((not isPortrait and not isCompact) and (rawW + 24) or 28))
  local baseTitle = M.getLocalizedBossName(boss, false)
  local nfSize = (isPortrait or isCompact) and 10 or 11
  local nf = theme.font("cinzel", nfSize, 700)
  if theme.measureTrackedText(baseTitle .. tagStr, nf, 0.6) > availTitleW then
    local shortTitle = M.getLocalizedBossName(boss, true)
    if shortTitle and shortTitle ~= "" then
      baseTitle = shortTitle
    end
    while nfSize > 8.5 and theme.measureTrackedText(baseTitle .. tagStr, nf, 0.6) > availTitleW do
      nfSize = nfSize - 0.5
      nf = theme.font("cinzel", nfSize, 700)
    end
  end
  local ny = y + (topRowH - nf:getHeight()) * 0.5
  local nameCol = enraged and COL_BOSS_ENRAGED or COL_BOSS_NAME
  theme.drawTrackedTextShadowed(baseTitle, bx, ny, nil, nf, nameCol, "left", 0.6, 0.92)
  if tagStr ~= "" then
    local tagX = bx + theme.measureTrackedText(baseTitle, nf, 0.6)
    theme.drawTrackedTextShadowed(tagStr, tagX, ny, nil, nf, tagCol or nameCol, "left", 0.6, 0.92)
  end

  -- Bottom boss HP bar bezel
  vg.push()
  vg.setIdentity()

  local bc = BOSS_BORDER_HEX[bid] or BOSS_BORDER_HEX[1]
  if enraged then
    local p = 0.5 + 0.5 * sin(t * 8.4)
    vg.setFillColor(1, 71/255, 87/255, 0.22 + p * 0.14)
    vg.roundRect("fill", bx - 2, barY - 2, bw + 4, barH + 4, 5)
  end

  vg.setFillColor(6/255, 8/255, 16/255, 0.98)
  vg.roundRect("fill", bx, barY, bw, barH, 3)

  -- Ghost damage bar
  if gPct > hpPct + 0.002 then
    local gw = max(2, (bw - 2) * gPct)
    G_BOSS_GHOST.y0, G_BOSS_GHOST.y1 = barY + 1, barY + barH - 1
    vg.setFillGradient(G_BOSS_GHOST)
    vg.roundRect("fill", bx + 1, barY + 1, gw, barH - 2, 2)
    vg.setFillGradient(nil)
  end

  -- Active 4-stop themed fill + 45° diagonal hatching + animated shimmer sweep
  if hpPct > 0 then
    local fw = max(2, (bw - 2) * hpPct)
    local fillGrad = enraged and G_BOSS_ENRAGED or (G_BOSS_FILL[bid] or G_BOSS_FILL[1])
    fillGrad.y0, fillGrad.y1 = barY + 1, barY + barH - 1
    vg.setFillGradient(fillGrad)
    vg.roundRect("fill", bx + 1, barY + 1, fw, barH - 2, 2)
    vg.setFillGradient(nil)

    if fw > 8 then
      local lg = love.graphics
      local psx, psy, psw, psh = lg.getScissor()
      lg.intersectScissor(floor(bx + 1), floor(barY + 1), max(1, floor(fw + 0.5)), max(1, floor(barH - 2)))
      -- 45° diagonal hatching pattern (boss-fill-pattern) via direct lg.line
      lg.setColor(1, 1, 1, 0.11)
      lg.setLineWidth(3.0)
      for hx = bx - barH, bx + fw + barH, 14 do
        lg.line(hx, barY + barH, hx + barH, barY)
      end
      lg.setLineWidth(1.0)
      lg.setColor(1, 1, 1, 1)
      -- Animated shimmer wave (bossFillSheen 2.4s)
      local prog = (t / 2.4) % 1
      local sw = max(60, bw * 0.35)
      local sx = bx - sw + prog * (fw + sw * 2)
      G_SHIMMER.x0, G_SHIMMER.x1 = sx, sx + sw
      vg.setFillGradient(G_SHIMMER)
      vg.setAlpha(0.32)
      vg.fillRect(sx, barY + 1, sw, barH - 2)
      vg.setFillGradient(nil)
      vg.setAlpha(1.0)
      if psx then lg.setScissor(psx, psy, psw, psh) else lg.setScissor() end
    end

    -- Leading spark corona (boss-spark)
    if hpPct > 0.01 and hpPct < 0.995 then
      local sx = bx + 1 + fw
      G_BOSS_SPARK.x0, G_BOSS_SPARK.x1 = sx - 8, sx
      vg.setFillGradient(G_BOSS_SPARK)
      vg.fillRect(sx - 8, barY + 1, 8, barH - 2)
      vg.setFillGradient(nil)
      vg.setFillColor(1, 1, 1, 0.92)
      vg.fillRect(sx - 1.5, barY + 1, 2.2, barH - 2)
    end
  end

  -- Top 42% specular glass gloss
  G_BAR_GLOSS.y0, G_BAR_GLOSS.y1 = barY + 1, barY + 1 + (barH - 2) * 0.44
  vg.setFillGradient(G_BAR_GLOSS)
  vg.fillRect(bx + 1, barY + 1, bw - 2, (barH - 2) * 0.44)
  vg.setFillGradient(nil)

  -- Hit-flash white radial overlay on damage
  local hf = opts.forceHitFlash or (world.bossHitFlashTimer or 0)
  if hf > 0 then
    local fa = min(1, hf / 0.15)
    G_BOSS_FLASH.x0, G_BOSS_FLASH.y0 = bx + bw * 0.5, barY + barH * 0.5
    G_BOSS_FLASH.x1, G_BOSS_FLASH.y1 = bx + bw * 0.5, barY + barH * 0.5
    G_BOSS_FLASH.r1 = bw * 0.55
    G_BOSS_FLASH.colors[1][4] = 0.62 * fa
    vg.setFillGradient(G_BOSS_FLASH)
    vg.fillRect(bx, barY, bw, barH)
    vg.setFillGradient(nil)
  end

  -- Bezel border
  if enraged then
    local p = 0.5 + 0.5 * sin(t * 8.4)
    vg.setStrokeColor(192/255 + p * (63/255), 57/255 + p * (14/255), 43/255 + p * (44/255), 1)
    vg.setLineWidth(1.6)
  else
    vg.setStrokeColor(bc[1], bc[2], bc[3], 0.92)
    vg.setLineWidth(1.5)
  end
  vg.roundRect("line", bx, barY, bw, barH, 3)

  -- 3 Phase Diamond Notches at 25%, 50%, 75%
  for _, frac in ipairs({ 0.25, 0.50, 0.75 }) do
    local nx = bx + bw * frac
    local ncy = barY + barH * 0.5
    local alive = hpPct >= frac
    vg.setStrokeColor(14/255, 8/255, 2/255, 0.92)
    vg.setLineWidth(2.0)
    vg.beginPath(); vg.moveTo(nx, barY); vg.lineTo(nx, barY + barH); vg.stroke()
    vg.setStrokeColor(1, 234/255, 167/255, 0.45)
    vg.setLineWidth(0.8)
    vg.beginPath(); vg.moveTo(nx + 1, barY); vg.lineTo(nx + 1, barY + barH); vg.stroke()

    if alive then
      vg.setFillColor(241/255, 196/255, 15/255, 1)
      drawDiamond(nx, ncy, 3.6, 3.6); vg.fill()
      vg.setStrokeColor(1, 234/255, 167/255, 0.95)
      vg.setLineWidth(0.9); vg.stroke()
    else
      vg.setFillColor(45/255, 52/255, 54/255, 0.65)
      drawDiamond(nx, ncy, 3.2, 3.2); vg.fill()
      vg.setStrokeColor(99/255, 110/255, 114/255, 0.65)
      vg.setLineWidth(0.8); vg.stroke()
    end
  end

  vg.pop()
  lg.setColor(1, 1, 1, 1)
end

-- =========================================================================
-- BLOOD ALTAR HUD (hud.css:1674-1878) + MOBILE TOUCH BUTTON (index.html:2045)
-- =========================================================================

local function stripHtmlTags(s)
  return tostring(s or ""):gsub("<[^>]+>", "")
end

function M.drawBloodAltarHud(world, viewW, y, mode, opts)
  opts = opts or {}
  local altar = opts.altar or (world and world.activeBloodAltar)
  if not altar then return end
  local st = altar.state
  if st ~= "ACTIVE" and st ~= "COMPLETED" and st ~= "FAILED" then return end

  local t = opts.t or clock
  local isCompact = (mode == "landscape_short")
  local isWarn = (st == "ACTIVE") and not not altar.isWarning
  local isClimax = (st == "ACTIVE") and ((altar.timer or 0) <= 3.0) and not isWarn
  local isDone = (st == "COMPLETED")
  local isFail = (st == "FAILED")

  local maxT = max(0.01, altar.maxTimer or 10.0)
  local timerVal = (st == "ACTIVE") and max(0, altar.timer or 0) or 0
  local pct = isDone and 1.0 or (isFail and 0.0 or max(0, min(1, timerVal / maxT)))
  local timerStr = string.format("%.1fs", timerVal)

  local titleFont = theme.font("cinzel", isCompact and 9.5 or 10.5, 800)
  local pillFont = theme.font("outfit", 8.5, 800)
  local timerFont = theme.font("mono", isCompact and 12 or 13.5, 700)
  local timerW = max(44, timerFont:getWidth(timerStr))

  local leftW = 0
  local statusTxt = ""
  local statusCol = { 1, 56/255, 56/255 }
  local statusIcon = "warning"
  local titleStr = i18n.t("match.hud.altarTitle"):upper()
  local titleW = theme.measureTrackedText(titleStr, titleFont, 1.0)
  local pillW = pillFont:getWidth("2.0x") + 10

  if isWarn then
    statusTxt = stripHtmlTags(i18n.t("match.altar.outOfBounds", { time = string.format("%.1f", max(0, altar.outOfCircleGrace or 0)) })):upper()
    statusCol = { 1, 56/255, 56/255 }
    statusIcon = "warning"
    leftW = 13 + 5 + titleFont:getWidth(statusTxt)
  elseif isDone then
    statusTxt = i18n.t("match.altar.fulfilled"):upper()
    statusCol = { 1, 209/255, 102/255 }
    statusIcon = "souls_star"
    leftW = 13 + 5 + titleFont:getWidth(statusTxt)
  elseif isFail then
    statusTxt = i18n.t("match.altar.broken"):upper()
    statusCol = { 224/255, 86/255, 253/255 }
    statusIcon = "close"
    leftW = 13 + 5 + titleFont:getWidth(statusTxt)
  else
    leftW = 13 + 6 + titleW + 6 + pillW
  end

  local padX = 14
  local boxW = min(viewW - 24, max(210, padX * 2 + leftW + 14 + 13 + 5 + timerW))
  local boxH = isCompact and 26 or 28
  local bx = (viewW - boxW) * 0.5
  local scaleP = 1.0
  if isWarn and not opts.static then
    scaleP = 1.0 + 0.015 * (0.5 + 0.5 * sin(t * 9))
  end

  local bdrR, bdrG, bdrB, bdrA = 1, 56/255, 56/255, 0.72
  if isDone then bdrR, bdrG, bdrB, bdrA = 1, 209/255, 102/255, 0.92
  elseif isFail then bdrR, bdrG, bdrB, bdrA = 224/255, 86/255, 253/255, 0.92
  elseif isWarn then bdrR, bdrG, bdrB, bdrA = 1, 23/255, 68/255, 1.0 end

  vg.push()
  vg.setIdentity()
  vg.translate(bx + boxW * 0.5, y + boxH * 0.5)
  if scaleP ~= 1.0 then vg.scale(scaleP, scaleP) end
  vg.translate(-(bx + boxW * 0.5), -(y + boxH * 0.5))

  -- Outer glow shadow
  vg.setFillColor(bdrR, bdrG, bdrB, isWarn and 0.30 or 0.16)
  vg.roundRect("fill", bx - 3, y - 2, boxW + 6, boxH + 4, 8)

  -- Dark crimson vertical gradient body
  G_ALTAR_BG.y0, G_ALTAR_BG.y1 = y, y + boxH
  vg.setFillGradient(G_ALTAR_BG)
  vg.roundRect("fill", bx, y, boxW, boxH, 6)
  vg.setFillGradient(nil)

  -- Subtle glass top edge highlight
  vg.setStrokeColor(1, 120/255, 120/255, 0.28)
  vg.setLineWidth(1.0)
  vg.beginPath(); vg.moveTo(bx + 6, y + 1); vg.lineTo(bx + boxW - 6, y + 1); vg.stroke()

  -- Left icon / badge
  local midY = y + (boxH - 2.5) * 0.5
  local lx = bx + padX
  if isWarn or isDone or isFail then
    vectorIcons.drawNavIcon(statusIcon, lx + 6, midY, 12, statusCol, 1)
  else
    vectorIcons.drawNavIcon("blood_drop", lx + 6, midY, 13, { 1, 56/255, 56/255 }, 1)
    -- 2.0x danger modifier pill
    local px = lx + 13 + 6 + titleW + 6
    local py = midY - 7
    vg.setFillColor(1, 56/255, 56/255, 0.16)
    vg.roundRect("fill", px, py, pillW, 14, 3)
    vg.setStrokeColor(1, 56/255, 56/255, 0.48)
    vg.setLineWidth(1.0)
    vg.roundRect("line", px, py, pillW, 14, 3)
  end

  -- Stopwatch icon on right
  local sx = bx + boxW - padX - timerW - 5 - 6.5
  vectorIcons.drawNavIcon("stopwatch", sx, midY, 12, { 1, 107/255, 107/255 }, 1)

  -- Embedded 2.5px bottom progress bar + animated altarSheen sweep
  local barY = y + boxH - 3.0
  vg.setFillColor(0, 0, 0, 0.72)
  vg.fillRect(bx + 2, barY, boxW - 4, 2.5)
  if pct > 0.002 then
    local fw = max(2, (boxW - 4) * pct)
    local fg = isWarn and G_ALTAR_FILL_WARN or ((isDone or isClimax) and G_ALTAR_FILL_GOLD or G_ALTAR_FILL_NORM)
    fg.x0, fg.x1 = bx + 2, bx + 2 + fw
    vg.setFillGradient(fg)
    vg.fillRect(bx + 2, barY, fw, 2.5)
    vg.setFillGradient(nil)

    vg.clip(function()
      vg.fillRect(bx + 2, barY, fw, 2.5)
    end, function()
      local prog = (t / 2.2) % 1
      local sw = max(36, fw * 0.45)
      local shx = bx - sw + prog * (fw + sw * 2)
      G_SHIMMER.x0, G_SHIMMER.x1 = shx, shx + sw
      vg.setFillGradient(G_SHIMMER)
      vg.setAlpha(0.45)
      vg.fillRect(shx, barY, sw, 2.5)
      vg.setFillGradient(nil)
      vg.setAlpha(1.0)
    end)
  end

  -- Crisp state-colored border
  vg.setStrokeColor(bdrR, bdrG, bdrB, bdrA)
  vg.setLineWidth(1.4)
  vg.roundRect("line", bx, y, boxW, boxH, 6)
  vg.pop()

  -- Text pass
  local lg = love.graphics
  if isWarn or isDone or isFail then
    local sy = midY - titleFont:getHeight() * 0.5
    lg.setFont(titleFont)
    lg.setColor(0, 0, 0, 0.85)
    lg.print(statusTxt, lx + 18, sy + 1)
    lg.setColor(statusCol[1], statusCol[2], statusCol[3], 1)
    lg.print(statusTxt, lx + 18, sy)
  else
    local ty = midY - titleFont:getHeight() * 0.5
    theme.drawTrackedTextShadowed(titleStr, lx + 19, ty, nil, titleFont, { 1, 139/255, 139/255, 1 }, "left", 1.0, 0.85)
    local px = lx + 19 + titleW + 6
    lg.setFont(pillFont)
    lg.setColor(1, 118/255, 117/255, 1)
    lg.printf("2.0x", px, midY - pillFont:getHeight() * 0.5, pillW, "center")
  end

  local tmy = midY - timerFont:getHeight() * 0.5
  lg.setFont(timerFont)
  lg.setColor(0, 0, 0, 0.92)
  lg.printf(timerStr, bx + boxW - padX - timerW, tmy + 1, timerW, "right")
  if isClimax then
    lg.setColor(1, 209/255, 102/255, 1)
  else
    lg.setColor(1, 1, 1, 1)
  end
  lg.printf(timerStr, bx + boxW - padX - timerW, tmy, timerW, "right")
  lg.setColor(1, 1, 1, 1)
end

-- Mobile 76x76 / 68x68 Blood Altar Hold Channel Button (index.html:2045-2083)
function M.drawMobileAltarTouchButton(cx, cy, r, progress, isChanneling, t)
  t = t or clock
  local prog = max(0, min(1, progress or 0))
  local pulse = 0.5 + 0.5 * sin(t * (isChanneling and 9.0 or 2.8))
  local sc = isChanneling and 0.95 or 1.0
  local nsc = r / 38

  vg.push()
  vg.setIdentity()
  vg.translate(cx, cy)
  vg.scale(nsc * sc, nsc * sc)

  -- Outer pulsing crimson radial halo
  local hr = 48 * (0.94 + pulse * (isChanneling and 0.24 or 0.14))
  G_ALTAR_TOUCH_HALO.r1 = hr
  G_ALTAR_TOUCH_HALO.colors[1][4] = isChanneling and 0.68 or 0.45
  vg.setFillGradient(G_ALTAR_TOUCH_HALO)
  vg.fillCircle(0, 0, hr, 30)
  vg.setFillGradient(nil)

  -- Outer dashed runic circle (r = 35)
  vg.setStrokeColor(1, 56/255, 56/255, 0.26)
  vg.setLineWidth(1.5)
  vg.setLineDash(D_4_4)
  vg.strokeCircle(0, 0, 35, 36)
  vg.setLineDash(nil)

  -- Pedestal disc (r = 31)
  vg.setFillGradient(G_ALTAR_TOUCH_BG)
  vg.fillCircle(0, 0, 31, 34)
  vg.setFillGradient(nil)
  vg.setStrokeColor(1, 56/255, 56/255, 0.45)
  vg.setLineWidth(4.0)
  vg.strokeCircle(0, 0, 31, 34)

  -- Inner dashed guide (r = 26)
  vg.setStrokeColor(1, 90/255, 90/255, 0.24)
  vg.setLineWidth(1.2)
  vg.setLineDash(D_2_3)
  vg.strokeCircle(0, 0, 26, 30)
  vg.setLineDash(nil)

  -- Channel progress arc (5px glowing crimson from -PI/2)
  if prog > 0.004 then
    vg.setStrokeColor(1, 56/255, 56/255, 0.36)
    vg.setLineWidth(9.0)
    vg.setLineCap("round")
    vg.beginPath()
    vg.arc(0, 0, 31, -PI * 0.5, -PI * 0.5 + TAU * prog, false, 36)
    vg.stroke()
    vg.setStrokeColor(1, 118/255, 117/255, 0.98)
    vg.setLineWidth(4.8)
    vg.beginPath()
    vg.arc(0, 0, 31, -PI * 0.5, -PI * 0.5 + TAU * prog, false, 36)
    vg.stroke()
  end

  -- Center blood drop icon
  local dCol = isChanneling and { 1, 234/255, 167/255 } or { 1, 77/255, 77/255 }
  vectorIcons.drawNavIcon("blood_drop", 0, -10, isChanneling and 21 or 18, dCol, 1)

  -- Pulsing dot under icon
  vg.setFillColor(1, 56/255, 56/255, 0.72 + 0.28 * sin(t * 7))
  vg.fillCircle(0, -1, 2.2, 10)
  vg.pop()

  -- Typography: PACTO / SEGURE 1s
  local lg = love.graphics
  local bf = theme.font("deco", max(7, floor(8 * nsc)), 700)
  local badgeTxt = i18n.t("match.altar.touchBadge"):upper()
  theme.drawTrackedText(badgeTxt, cx - r, cy + 4 * nsc, r * 2, bf, { 1, 209/255, 102/255, 1 }, "center", 1.1)

  local lf = theme.font("outfit", max(7, floor(8.5 * nsc)), 700)
  local holdRaw = stripHtmlTags(i18n.t("match.altar.touchHold", { time = "1s" })):upper()
  local pre, tok = holdRaw:match("^(.-)(1S)$")
  local ty = cy + 14 * nsc
  lg.setFont(lf)
  if pre and tok then
    local fullW = lf:getWidth(holdRaw)
    local sx = cx - fullW * 0.5
    lg.setColor(0, 0, 0, 0.92); lg.print(holdRaw, sx, ty + 1)
    lg.setColor(1, 1, 1, 0.96); lg.print(pre, sx, ty)
    local tc = isChanneling and { 1, 209/255, 102/255, 1 } or { 1, 118/255, 117/255, 1 }
    lg.setColor(tc[1], tc[2], tc[3], 1); lg.print(tok, sx + lf:getWidth(pre), ty)
  else
    lg.setColor(0, 0, 0, 0.92); lg.printf(holdRaw, cx - r, ty + 1, r * 2, "center")
    lg.setColor(1, 1, 1, 0.96); lg.printf(holdRaw, cx - r, ty, r * 2, "center")
  end
  lg.setColor(1, 1, 1, 1)
end

-- =========================================================================
-- CONTEXT ROW (Floating boss timer + wave/biome — NO dark pill box!)
-- =========================================================================

local function truncateToWidth(str, font, maxW)
  if font:getWidth(str) <= maxW then return str end
  local ell = "..."
  local out = str
  while #out > 3 and font:getWidth(out .. ell) > maxW do
    out = out:sub(1, #out - 1)
  end
  return out .. ell
end

local function drawContextRow(world, viewW, ctxY, mode, opts, altarActive)
  local lg = love.graphics
  local C = theme.C
  local isPortrait = (mode == "portrait")
  local isCompact = (mode == "landscape_short")
  local nextBossRem = opts.nextBossRemaining
  local showBossTimer = (nextBossRem ~= nil) and ((world.bossesDefeated or 0) < (opts.totalBosses or waves.getTotalBossCount()))
  local showWave = not altarActive

  if not showBossTimer and not showWave then return end

  local rowH = isCompact and 20 or 22
  local midY = ctxY + rowH * 0.5
  local font = theme.font("cinzel", (isPortrait or isCompact) and 9 or 10, 700)
  local tFont = theme.font("outfit", isPortrait and 11 or (isCompact and 12 or 13.5), 600)
  local lFont = theme.font("outfit", isCompact and 8 or 9, 600)

  local ht = getHudTextCache()
  local bossIconSz = isPortrait and 11 or 13
  local bossLbl = (not isPortrait) and ht.boss or ""
  local bossTimeStr = ""
  if showBossTimer then
    local remInt = floor(nextBossRem)
    if numFmtCache.bossRem ~= remInt then
      numFmtCache.bossRem = remInt
      numFmtCache.bossRemStr = theme.formatClock(remInt)
    end
    bossTimeStr = numFmtCache.bossRemStr
  end
  local bossW = 0
  if showBossTimer then
    bossW = bossIconSz + 5 + ((bossLbl ~= "") and (lFont:getWidth(bossLbl) + 2) or 0) + tFont:getWidth(bossTimeStr)
  end

  local waveName = opts.waveName or ("ONDA " .. tostring(world.waveLevel or 1))
  local arenaName = opts.arenaName or tostring(world.arenaTheme or "CEMETERY")
  local rawWave = (world.waitingForBossChest and not world.chestModal) and ht.openChest or (waveName .. "  •  " .. arenaName)
  local gap = (showBossTimer and showWave) and (isPortrait and 8 or 14) or 0
  local maxWaveW = max(80, viewW - (isPortrait and 28 or 80) - bossW - gap - 20)
  local waveStr = ""
  if showWave then
    if numFmtCache.waveRaw ~= rawWave or numFmtCache.waveFont ~= font or numFmtCache.waveMaxW ~= maxWaveW then
      numFmtCache.waveRaw = rawWave
      numFmtCache.waveFont = font
      numFmtCache.waveMaxW = maxWaveW
      numFmtCache.waveStr = truncateToWidth(rawWave, font, maxWaveW)
    end
    waveStr = numFmtCache.waveStr
  end
  local waveW = showWave and (16 + theme.measureTrackedText(waveStr, font, 0.55)) or 0

  local totalW = bossW + gap + waveW
  local curX = (viewW - totalW) * 0.5

  if showBossTimer then
    local urgent = nextBossRem <= 10 and nextBossRem > 0
    local hIc = getCachedHudIcon("horned_skull", bossIconSz, nil)
    local prevB, prevA = lg.getBlendMode()
    lg.setShader()
    lg.setBlendMode("alpha", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    lg.draw(hIc, curX + bossIconSz * 0.5, midY, 0, 0.5, 0.5, 16, 16)
    lg.setBlendMode(prevB, prevA)
    curX = curX + bossIconSz + 5
    if bossLbl ~= "" then
      local ly = midY - lFont:getHeight() * 0.5
      theme.drawTrackedTextShadowed(bossLbl, curX, ly, nil, lFont, COL_LBL_MUTED, "left", 0.9, 0.92)
      curX = curX + theme.measureTrackedText(bossLbl, lFont, 0.9) + 2
    end
    local ty = midY - tFont:getHeight() * 0.5
    lg.setFont(tFont)
    lg.setColor(0, 0, 0, 0.92)
    lg.print(bossTimeStr, curX + 1, ty + 1)
    if urgent then
      local up = 0.5 + 0.5 * sin(clock * 8)
      lg.setColor(1, 0.25 + up * 0.35, 0.25 + up * 0.35, 1)
    else
      lg.setColor(230/255, 181/255, 174/255, 1)
    end
    lg.print(bossTimeStr, curX, ty)
    curX = curX + tFont:getWidth(bossTimeStr) + gap
  end

  if showWave then
    local swIc = getCachedHudIcon("crossed_swords", 12, C.gold)
    local prevB, prevA = lg.getBlendMode()
    lg.setShader()
    lg.setBlendMode("alpha", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    lg.draw(swIc, curX + 6, midY, 0, 0.5, 0.5, 16, 16)
    lg.setBlendMode(prevB, prevA)
    local wy = midY - font:getHeight() * 0.5
    theme.drawTrackedTextShadowed(waveStr, curX + 16, wy, nil, font, COL_WAVE_TXT, "left", 0.55, 0.92)
  end
  lg.setColor(1, 1, 1, 1)
end

-- =========================================================================
-- ULT MEDALLION PLACEMENT
-- =========================================================================

local function getUltLayout(viewW, viewH, mode, safe)
  if mode == "portrait" then
    local r = 38
    return viewW - max(18, safe.right) - r, viewH - max(24, safe.bottom, viewH * 0.145) - r, r
  elseif mode == "landscape_short" then
    local r = 31
    return viewW - max(18, safe.right) - r, viewH - max(16, safe.bottom, viewH * 0.15) - r, r
  end
  local r = 36
  return viewW - max(28, safe.right) - r, viewH - max(32, safe.bottom) - r, r
end

local function drawUltMedallion(viewW, viewH, player, mode, safe, onUltTap)
  local cx, cy, r = getUltLayout(viewW, viewH, mode, safe)
  curOnUltTap = onUltTap
  widgets.registerRect("hud_ult_btn", cx - r - 6, cy - r - 6, (r + 6) * 2, (r + 6) * 2, dispatchUltTap, OPT_SILENT)
  ultButtonRenderer.draw(cx, cy, r, player, mode, clock, ultFlareTimer, ultBurstTimer)
end

-- =========================================================================
-- MASTER DRAW (with optional matchIntro fade canvas)
-- =========================================================================

local hudFadeCanvas = nil
local hudFadeW, hudFadeH = 0, 0

local function drawMetaStat(mx, my, iconKind, iconCol, lbl, valStr, valCol, showLbl, numSz, lblSz)
  local lg = love.graphics
  local xCur = mx
  if iconKind then
    local key = (iconKind == "gold") and "gold_gem" or iconKind
    local ic = getCachedHudIcon(key, 14, iconCol)
    local prevB, prevA = lg.getBlendMode()
    lg.setShader()
    lg.setBlendMode("alpha", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    lg.draw(ic, xCur + 7, my, 0, 0.5, 0.5, 16, 16)
    lg.setBlendMode(prevB, prevA)
    xCur = xCur + 18
  end
  if showLbl and lbl and lbl ~= "" then
    local lf = theme.font("outfit", lblSz, 600)
    local ly = my - lf:getHeight() * 0.5
    theme.drawTrackedTextShadowed(lbl, xCur, ly, nil, lf, COL_LBL_MUTED, "left", 1.0, 0.92)
    xCur = xCur + theme.measureTrackedText(lbl, lf, 1.0) + 5
  end
  local vf = theme.font("outfit", numSz, 600)
  local vy = my - vf:getHeight() * 0.5
  lg.setFont(vf)
  lg.setColor(0, 0, 0, 0.92)
  lg.print(valStr, xCur + 1, vy + 1)
  lg.setColor(valCol[1], valCol[2], valCol[3], 1)
  lg.print(valStr, xCur, vy)
  return xCur + vf:getWidth(valStr)
end

local function drawHudInner(world, player, viewW, viewH, opts)
  local lg = love.graphics
  local C = theme.C
  local mode = opts.forceMode or M.getLayoutMode(viewW, viewH)
  local isPortrait = (mode == "portrait")
  local isCompact = (mode == "landscape_short")
  ultFlareTimer = world.ultReadyFlareTimer or 0
  local safe = opts.forceSafe or theme.getSafeInsets()

  -- Low-HP crimson pulse / Slow freeze edge vignette
  local hpRatio = (player.hp or 0) / max(1, player.maxHp or 1)
  if hpRatio <= 0.30 and (player.hp or 0) > 0 then
    local a = (0.14 + 0.10 * sin(clock * 6)) * (1 - hpRatio / 0.30)
    lg.setColor(0.85, 0.06, 0.10, a)
    lg.setLineWidth(14)
    lg.rectangle("line", 0, 0, viewW, viewH)
    lg.setLineWidth(1)
  elseif (player.slowTimer or 0) > 0 then
    lg.setColor(0.25, 0.78, 0.98, 0.16)
    lg.setLineWidth(10)
    lg.rectangle("line", 0, 0, viewW, viewH)
    lg.setLineWidth(1)
  end

  local totalGold = progression.getGold() + (world.goldEarned or 0)
  local boss = world.currentBoss
  local bossActive = world.bossMode and boss and not boss.dead
  local showBossBar = M.shouldShowBossBar(world)
  local altar = world.activeBloodAltar
  local altarActive = altar and (altar.state == "ACTIVE" or altar.state == "COMPLETED" or altar.state == "FAILED")
  local waveBannerActive = world.waveAnnouncement and (world.waveAnnouncement.timer or 0) > 0

  local maxContainer = isPortrait and 540 or (isCompact and 920 or 1100)
  local sidePad = isPortrait and 16 or (isCompact and 24 or 40)
  local containerW = min(viewW - sidePad, maxContainer)
  local startX = (viewW - containerW) * 0.5
  local topY = max(isPortrait and 8 or (isCompact and 6 or 16), safe.top + 2)
  local ctxY = 0

  local ht = getHudTextCache()
  local curLang = hudTextLang
  if numFmtCache.lang ~= curLang then
    numFmtCache.lang = curLang
    numFmtCache.kills = nil
    numFmtCache.gold = nil
  end
  local lvlVal = player.level or 1
  if numFmtCache.level ~= lvlVal then
    numFmtCache.level = lvlVal
    numFmtCache.levelStr = tostring(lvlVal)
  end
  local killsVal = world.kills or 0
  if numFmtCache.kills ~= killsVal then
    numFmtCache.kills = killsVal
    numFmtCache.killsStr = i18n.formatNumber(killsVal)
  end
  if numFmtCache.gold ~= totalGold then
    numFmtCache.gold = totalGold
    numFmtCache.goldStr = i18n.formatNumber(totalGold)
  end
  local secVal = floor(world.seconds or 0)
  if numFmtCache.sec ~= secVal then
    numFmtCache.sec = secVal
    numFmtCache.secStr = theme.formatClock(secVal)
  end
  curOnPauseClick = opts.onPauseClick
  if not isPortrait then
    -- DESKTOP & LANDSCAPE SHORT (2-column grid matching hud-layout.css:13-22, 225-246)
    local leftW = isCompact and 226 or 264
    local colGap = isCompact and 12 or 20
    local rowH = isCompact and 32 or 38
    local rowGap = isCompact and 4 or 6
    local rightX = startX + leftW + colGap
    local rightW = containerW - leftW - colGap
    local numSz = isCompact and 12 or 14
    local lblSz = isCompact and 8 or 9
    local showStatLbl = not isCompact

    -- Left Row 1: NV | Kills | Gold
    local r1Mid = topY + rowH * 0.5
    local nx = drawMetaStat(startX, r1Mid, nil, nil, ht.levelShort, numFmtCache.levelStr, COL_LVL_VAL, true, numSz, lblSz)
    local kx = drawMetaStat(nx + (isCompact and 10 or 14), r1Mid, "skull", C.crimsonBright, ht.kills, numFmtCache.killsStr, COL_KILLS_VAL, showStatLbl, numSz, lblSz)
    drawMetaStat(kx + (isCompact and 10 or 14), r1Mid, "gold", C.gold, ht.gold, numFmtCache.goldStr, COL_GOLD_VAL, showStatLbl, numSz, lblSz)

    -- Left Row 2: Timer + Pause Medallion
    local r2Y = topY + rowH + rowGap
    local r2Mid = r2Y + rowH * 0.5
    local tx = drawMetaStat(startX, r2Mid, "clock", COL_TIME_VAL, nil, numFmtCache.secStr, COL_TIME_VAL, false, numSz, lblSz)
    local px, py = tx + (isCompact and 26 or 30), r2Mid
    local pHit = widgets.registerRect("hud_pause_btn", px - 22, py - 22, 44, 44, dispatchPauseClick)
    medOptsScratch.critical = nil
    medOptsScratch.queued = nil
    medOptsScratch.enraged = nil
    medOptsScratch.t = clock
    M.drawBronzeMedallion(px, py, pHit.hovered and 15.5 or 14.5, "pause", medOptsScratch)
    if not isCompact then
      local ef = theme.font("outfit", 8, 700)
      lg.setFont(ef)
      lg.setColor(0, 0, 0, 0.92); lg.printf("ESC", px - 16, py + 15, 32, "center")
      lg.setColor(197/255, 182/255, 142/255, 0.95); lg.printf("ESC", px - 16, py + 14, 32, "center")
    end

    -- Right Column: HP + (Boss HUD or XP)
    M.drawHpBar(rightX, topY, rightW, world, player, mode)
    if showBossBar then
      M.drawBossBar(rightX, r2Y, rightW, world, boss, mode)
    else
      M.drawXpBar(rightX, r2Y, rightW, world, player, mode)
    end
    ctxY = r2Y + rowH + (isCompact and 4 or 8)
  else
    -- MOBILE PORTRAIT (390x844 matching hud-layout.css:193-218)
    local row1H = 32
    local r1Mid = topY + row1H * 0.5
    local nx = drawMetaStat(startX, r1Mid, nil, nil, ht.levelShort, numFmtCache.levelStr, COL_LVL_VAL, true, 12, 9)
    local kx = drawMetaStat(nx + 10, r1Mid, "skull", C.crimsonBright, nil, numFmtCache.killsStr, COL_KILLS_VAL, false, 12, 9)
    drawMetaStat(kx + 10, r1Mid, "gold", C.gold, nil, numFmtCache.goldStr, COL_GOLD_VAL, false, 12, 9)

    local px, py = startX + containerW - 18, r1Mid
    local timeStr = numFmtCache.secStr
    local tf = theme.font("outfit", 12, 600)
    local tW = tf:getWidth(timeStr)
    drawMetaStat(px - 22 - tW - 22, r1Mid, "clock", COL_TIME_VAL, nil, timeStr, COL_TIME_VAL, false, 12, 9)

    widgets.registerRect("hud_pause_btn_m", px - 22, py - 22, 44, 44, dispatchPauseClick)
    medOptsScratch.critical = nil
    medOptsScratch.queued = nil
    medOptsScratch.enraged = nil
    medOptsScratch.t = clock
    M.drawBronzeMedallion(px, py, 14.5, "pause", medOptsScratch)

    local hpY = topY + row1H + 4
    local xpY = hpY + 41
    M.drawHpBar(startX, hpY, containerW, world, player, mode)
    if showBossBar then
      M.drawBossBar(startX, xpY, containerW, world, boss, mode)
    else
      M.drawXpBar(startX, xpY, containerW, world, player, mode)
    end
    ctxY = xpY + 42
  end

  -- Floating Context Row (Boss countdown + Wave/Biome) — Desktop, Portrait & Landscape Short
  if not bossActive and not waveBannerActive and (not world.activeBark or (world.activeBark.timer or 0) <= 0) then
    drawContextRow(world, viewW, ctxY, mode, opts, altarActive)
  end

  -- Compact Blood Altar HUD Banner (ACTIVE / WARNING / COMPLETED / FAILED)
  if not bossActive and altarActive then
    local ay = ctxY + (isCompact and 18 or 24)
    M.drawBloodAltarHud(world, viewW, ay, mode)
  end

  -- Bottom-Right 5-Hero Diegetic ULT Medallion
  drawUltMedallion(viewW, viewH, player, mode, safe, opts.onUltTap)

  -- Mobile Blood Altar Touch Button (HIDDEN on Desktop!)
  if (mode ~= "desktop" or opts.forceMobileAltarBtn) and altar and altar.state == "SPAWNED" then
    local dx, dy = player.x - altar.x, player.y - altar.y
    if sqrt(dx * dx + dy * dy) <= (altar.interactRadius or 65) then
      local br = isCompact and 34 or (isPortrait and 37 or 38)
      local bx = viewW - max(isCompact and 14 or 12, safe.right) - br
      local by = viewH * 0.5
      local reg = widgets.registerRect("hud_altar_hold", bx - br, by - br, br * 2, br * 2, nil, { silent = true })
      if opts.onAltarHoldUpdate then opts.onAltarHoldUpdate(reg.pressed) end
      local prog = max(0, min(1, (altar.channelProgress or altar.holdProgress or 0) / max(0.01, altar.channelDuration or altar.holdDuration or 1.0)))
      M.drawMobileAltarTouchButton(bx, by, br, prog, reg.pressed or prog > 0, clock)
    end
  end

  -- Optional F3 Performance Telemetry Overlay
  if world.showPerfOverlay then
    local tx = viewW - 198
    local ty = isPortrait and (ctxY + 26) or (viewH - 172)
    theme.drawChamferedPanel(tx, ty, 186, 66, 5, { 0.03, 0.04, 0.08, 0.85 }, { 0, 0.96, 0.83, 0.35 }, 1)
    lg.setFont(theme.font("outfit", 10.5))
    lg.setColor(0, 0.96, 0.83, 0.95)
    lg.print(string.format("%d FPS  •  Mobs: %d", love.timer.getFPS(), #(world.enemies or {})), tx + 10, ty + 8)
    lg.setColor(0.8, 0.85, 0.92, 0.85)
    lg.print(string.format("Pcts: %d  •  Lua: %d KB", #(world.bullets or {}) + #(world.enemyBullets or {}), floor(collectgarbage("count"))), tx + 10, ty + 26)
    lg.setColor(0.95, 0.82, 0.42, 0.92)
    lg.print(string.format("Qual: %s  •  Res: %s", tostring(graphicsQuality.getVisualQuality()):upper(), tostring(graphicsQuality.getResolution()):upper()), tx + 10, ty + 44)
  end
end

function M.shouldShowBossBar(world)
  local boss = world and world.currentBoss
  if not (world and world.bossMode and boss and not boss.dead) then
    return false
  end
  if boss.bossId == 5 and boss.actionState == "SPAWN_INTRO" and apophisIntro.isBossBarHidden(boss) then
    return false
  end
  if boss.bossId == 1 and boss.actionState == "SPAWN_INTRO" and vampireLordIntro.isBossBarHidden(boss) then
    return false
  end
  if boss.bossId == 3 and boss.actionState == "SPAWN_INTRO" and supremeReaperIntro.isBossBarHidden(boss) then
    return false
  end
  return true
end

function M.draw(world, player, viewW, viewH, opts)
  opts = opts or EMPTY_OPTS
  if not world or not player then return end
  if world.isGameOver or world.isVictory or world.victoryOverlay then return end
  local hudAlpha = opts.hudAlpha
  if hudAlpha == nil then
    hudAlpha = (opts.cam and opts.cam.getMatchIntroHudAlpha) and opts.cam.getMatchIntroHudAlpha() or 1.0
  end
  if hudAlpha <= 0.005 then return end

  if hudAlpha >= 0.999 then
    drawHudInner(world, player, viewW, viewH, opts)
    return
  end

  local lg = love.graphics
  local cw, ch = max(1, floor(viewW)), max(1, floor(viewH))
  if (not hudFadeCanvas) or hudFadeW ~= cw or hudFadeH ~= ch then
    hudFadeCanvas = lg.newCanvas(cw, ch)
    hudFadeW, hudFadeH = cw, ch
  end
  local prevCanvas = lg.getCanvas()
  lg.setCanvas({ hudFadeCanvas, stencil = true })
  lg.clear(0, 0, 0, 0)
  drawHudInner(world, player, viewW, viewH, opts)
  if prevCanvas then
    lg.setCanvas({ prevCanvas, stencil = true })
  else
    lg.setCanvas()
  end
  lg.setColor(1, 1, 1, hudAlpha)
  lg.draw(hudFadeCanvas, 0, 0)
  lg.setColor(1, 1, 1, 1)
end

-- Hidden on Desktop; returns hit inside right-middle mobile circle when SPAWNED & in range
function M.isPointInAltarButton(x, y, viewW, viewH, world, player)
  local mode = M.getLayoutMode(viewW, viewH)
  if mode == "desktop" then return false end
  local altar = world and world.activeBloodAltar
  if not altar or altar.state ~= "SPAWNED" or not player then return false end
  local dx, dy = player.x - altar.x, player.y - altar.y
  local maxDist = altar.interactRadius or 65
  if (dx * dx + dy * dy) > maxDist * maxDist then return false end
  local safe = theme.getSafeInsets()
  local br = (mode == "landscape_short") and 34 or 37
  local bx = viewW - max((mode == "landscape_short") and 14 or 12, safe.right) - br
  local by = viewH * 0.5
  return (x - bx) * (x - bx) + (y - by) * (y - by) <= br * br
end

return M
