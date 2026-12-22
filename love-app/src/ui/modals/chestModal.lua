-- Relicário Arcano 2.0 — Neo-Arcane Chest Opening Modal (MINI_BOSS, BOSS, LEGENDARY_ALTAR)
-- Features: 3 distinct architectural chest monuments, radial-faded conic god-rays + rising motes,
-- Hybrid Widescreen showcase (Desktop 1280x720..1920x1080), safe vertical stack (Mobile 390x844),
-- cached layout/wrapping (zero per-frame allocations), semantic reward tags, dynamic {gold} i18n,
-- accidental-skip/claim guards (deterministic-safe), slot pips, and 2-state chamfered CTA.

local lg = love.graphics
local theme = require("src.ui.theme")
local icons = require("src.ui.icons")
local widgets = require("src.ui.widgets")
local modalWidgets = require("src.ui.modals.modalWidgets")
local i18n = require("src.core.i18n")
local upgradePresentation = require("src.ui.upgradePresentation")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local cos = math.cos
local sin = math.sin
local pi = math.pi
local random = math.random
local TAU = pi * 2

local function rgba(r, g, b, a)
  return { r / 255, g / 255, b / 255, a == nil and 1 or a }
end

-- Reusable polygon scratch buffers (zero per-frame allocations)
local _octa = { 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0 }
local _octaIn = { 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0, 0,0 }
local _cham = { 0,0, 0,0, 0,0, 0,0, 0,0, 0,0 }

-- Common palette
local COL_WHITE   = rgba(255, 255, 255, 1)
local COL_GOLD    = rgba(255, 209, 102, 1)
local COL_CYAN    = rgba(0, 245, 212, 1)
local COL_CRIMSON = rgba(255, 71, 87, 1)
local COL_PURPLE  = rgba(192, 132, 252, 1)
local COL_SLATE   = rgba(184, 199, 220, 1)
local COL_MUTED   = rgba(148, 163, 184, 1)
local COL_DARK    = rgba(6, 9, 16, 1)

-- Deterministic rising motes inside the opened relic chest
local CHEST_MOTES = {}
do
  local seed = 482711
  local function rnd()
    seed = (seed * 1664525 + 1013904223) % 4294967296
    return seed / 4294967296
  end
  for i = 1, 14 do
    CHEST_MOTES[i] = {
      ox = (rnd() - 0.5) * 62,
      drift = (rnd() - 0.5) * 18,
      speed = 0.34 + rnd() * 0.38,
      phase = rnd(),
      size = 1.9 + rnd() * 2.2,
      rise = 46 + rnd() * 42,
    }
  end
end

-- Angular stops for smooth conic god-ray shader
local CONIC_STOPS = {
  MINI_BOSS = {
    outer = {
      {   0, {   0, 245, 212, 0.00 } }, {  28, {   0, 245, 212, 0.24 } },
      {  58, {   0, 245, 212, 0.00 } }, {  92, {  56, 189, 248, 0.26 } },
      { 126, {  56, 189, 248, 0.00 } }, { 164, {   0, 245, 212, 0.24 } },
      { 200, {   0, 245, 212, 0.00 } }, { 238, {  56, 189, 248, 0.26 } },
      { 274, {  56, 189, 248, 0.00 } }, { 314, {   0, 245, 212, 0.24 } },
      { 360, {   0, 245, 212, 0.00 } },
    },
    inner = {
      {   0, {   0, 245, 212, 0.00 } }, {  34, {   0, 245, 212, 0.36 } },
      {  76, {   0, 245, 212, 0.00 } }, { 126, {  56, 189, 248, 0.34 } },
      { 170, {  56, 189, 248, 0.00 } }, { 220, {   0, 245, 212, 0.36 } },
      { 266, {   0, 245, 212, 0.00 } }, { 314, {  56, 189, 248, 0.34 } },
      { 360, {  56, 189, 248, 0.00 } },
    },
  },
  BOSS = {
    outer = {
      {   0, { 255, 209, 102, 0.00 } }, {  28, { 255, 209, 102, 0.28 } },
      {  58, { 255, 209, 102, 0.00 } }, {  92, { 230, 126,  34, 0.24 } },
      { 126, { 230, 126,  34, 0.00 } }, { 164, { 255, 209, 102, 0.28 } },
      { 200, { 255, 209, 102, 0.00 } }, { 238, { 231,  76,  60, 0.22 } },
      { 274, { 231,  76,  60, 0.00 } }, { 314, { 255, 209, 102, 0.28 } },
      { 360, { 255, 209, 102, 0.00 } },
    },
    inner = {
      {   0, { 255, 209, 102, 0.00 } }, {  34, { 255, 209, 102, 0.42 } },
      {  76, { 255, 209, 102, 0.00 } }, { 126, { 241, 196,  15, 0.38 } },
      { 170, { 241, 196,  15, 0.00 } }, { 220, { 231,  76,  60, 0.30 } },
      { 266, { 231,  76,  60, 0.00 } }, { 314, { 255, 209, 102, 0.40 } },
      { 360, { 255, 209, 102, 0.00 } },
    },
  },
  LEGENDARY_ALTAR = {
    outer = {
      {   0, { 255,  56,  56, 0.00 } }, {  28, { 255,  71,  87, 0.32 } },
      {  58, { 255,  56,  56, 0.00 } }, {  92, { 255, 196,  82, 0.20 } },
      { 126, { 255, 196,  82, 0.00 } }, { 164, { 255,  71,  87, 0.32 } },
      { 200, { 255,  56,  56, 0.00 } }, { 238, { 192,  57,  43, 0.28 } },
      { 274, { 192,  57,  43, 0.00 } }, { 314, { 255,  71,  87, 0.32 } },
      { 360, { 255,  56,  56, 0.00 } },
    },
    inner = {
      {   0, { 255,  71,  87, 0.00 } }, {  34, { 255,  71,  87, 0.44 } },
      {  76, { 255,  71,  87, 0.00 } }, { 126, { 255, 209, 102, 0.26 } },
      { 170, { 255, 209, 102, 0.00 } }, { 220, { 255,  56,  56, 0.40 } },
      { 266, { 255,  56,  56, 0.00 } }, { 314, { 255,  71,  87, 0.42 } },
      { 360, { 255,  71,  87, 0.00 } },
    },
  },
}

local TIER_THEMES = {
  MINI_BOSS = {
    backdrop    = "chest_miniboss",
    eyebrowKey  = "match.chest.miniEyebrow",
    titleKey    = "match.chest.mini",
    subKey      = "match.chest.miniSub",
    accent      = rgba(0, 245, 212, 1),
    accentAlt   = rgba(56, 189, 248, 1),
    bodyDark    = rgba(10, 28, 46, 1),
    bodyMid     = rgba(18, 48, 74, 1),
    metal       = rgba(148, 210, 232, 1),
    gem         = rgba(0, 245, 212, 1),
    gemCore     = rgba(224, 255, 250, 1),
    gleam       = rgba(0, 245, 212, 1),
    ctaFill     = rgba(14, 116, 144, 1),
    ctaTop      = rgba(0, 224, 198, 1),
    ctaBorder   = rgba(103, 232, 249, 1),
    ctaText     = rgba(4, 10, 16, 1),
    ctaHotkey   = rgba(4, 10, 16, 0.78),
    moteCol     = rgba(103, 232, 249, 1),
    pulsePeriod = 0,
  },
  BOSS = {
    backdrop    = "chest_boss",
    eyebrowKey  = "match.chest.bossEyebrow",
    titleKey    = "match.chest.boss",
    subKey      = "match.chest.bossSub",
    accent      = rgba(255, 209, 102, 1),
    accentAlt   = rgba(230, 126, 34, 1),
    bodyDark    = rgba(38, 14, 8, 1),
    bodyMid     = rgba(76, 30, 16, 1),
    metal       = rgba(245, 196, 81, 1),
    gem         = rgba(255, 71, 87, 1),
    gemCore     = rgba(255, 220, 168, 1),
    gleam       = rgba(255, 209, 102, 1),
    ctaFill     = rgba(194, 102, 14, 1),
    ctaTop      = rgba(255, 209, 102, 1),
    ctaBorder   = rgba(255, 228, 152, 1),
    ctaText     = rgba(12, 8, 4, 1),
    ctaHotkey   = rgba(12, 8, 4, 0.78),
    moteCol     = rgba(255, 218, 121, 1),
    pulsePeriod = 2.4,
  },
  LEGENDARY_ALTAR = {
    backdrop    = "chest_altar",
    eyebrowKey  = "match.chest.altarEyebrow",
    titleKey    = "match.chest.altar",
    subKey      = "match.chest.altarSub",
    accent      = rgba(255, 71, 87, 1),
    accentAlt   = rgba(255, 209, 102, 1),
    bodyDark    = rgba(26, 6, 14, 1),
    bodyMid     = rgba(64, 14, 24, 1),
    metal       = rgba(255, 92, 108, 1),
    gem         = rgba(255, 23, 68, 1),
    gemCore     = rgba(255, 200, 205, 1),
    gleam       = rgba(255, 82, 82, 1),
    ctaFill     = rgba(145, 20, 34, 1),
    ctaTop      = rgba(235, 64, 82, 1),
    ctaBorder   = rgba(255, 130, 142, 1),
    ctaText     = rgba(255, 255, 255, 1),
    ctaHotkey   = rgba(255, 255, 255, 0.85),
    moteCol     = rgba(255, 120, 120, 1),
    pulsePeriod = 1.8,
  },
}

-- =============================================================================
-- GEOMETRY & CONIC SHADER (SMOOTH RADIAL FALLOFF — NO HARD DISC EDGE!)
-- =============================================================================

local function buildOcta(buf, x, y, w, h, cut)
  local c = min(cut, min(w, h) * 0.35)
  buf[1],  buf[2]  = x + c,     y
  buf[3],  buf[4]  = x + w - c, y
  buf[5],  buf[6]  = x + w,     y + c
  buf[7],  buf[8]  = x + w,     y + h - c
  buf[9],  buf[10] = x + w - c, y + h
  buf[11], buf[12] = x + c,     y + h
  buf[13], buf[14] = x,         y + h - c
  buf[15], buf[16] = x,         y + c
end

local function buildChamfer(buf, x, y, w, h, cut)
  local c = min(cut, min(w, h) * 0.38)
  buf[1],  buf[2]  = x + c,     y
  buf[3],  buf[4]  = x + w,     y
  buf[5],  buf[6]  = x + w,     y + h - c
  buf[7],  buf[8]  = x + w - c, y + h
  buf[9],  buf[10] = x,         y + h
  buf[11], buf[12] = x,         y + c
end

local function drawDiamond(cx, cy, r, col, alpha)
  lg.setColor(col[1], col[2], col[3], alpha or col[4] or 1)
  lg.polygon("fill", cx, cy - r, cx + r, cy, cx, cy + r, cx - r, cy)
end

local function drawCornerTicks(x, y, w, h, cut, col, alpha)
  local len = max(5, cut * 0.7)
  lg.setColor(col[1], col[2], col[3], alpha)
  lg.setLineWidth(1.1)
  lg.line(x + cut, y + 3, x + cut + len, y + 3)
  lg.line(x + w - cut - len, y + 3, x + w - cut, y + 3)
  lg.line(x + cut, y + h - 3, x + cut + len, y + h - 3)
  lg.line(x + w - cut - len, y + h - 3, x + w - cut, y + h - 3)
  lg.setLineWidth(1)
end

local _conicShader = nil
local _conicShaderTried = false
local _conicMesh = nil
local _conicLuts = {}

local CONIC_SHADER_SRC = [[
extern Image lut;
extern float angleOffset;
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
  vec2 p = uv - vec2(0.5);
  float r = length(p);
  float outerFade = 1.0 - smoothstep(0.08, 0.50, r);
  float coreFade = smoothstep(0.01, 0.14, r);
  float mask = outerFade * outerFade * coreFade;
  float a = atan(p.x, -p.y);
  float u = fract(a / 6.28318530718 - angleOffset);
  vec4 c = Texel(lut, vec2(u, 0.5));
  return vec4(c.rgb, c.a * mask) * color;
}
]]

local function ensureConicResources()
  if _conicShaderTried then return _conicShader, _conicMesh end
  _conicShaderTried = true
  if not love or not love.image or not lg.newShader or not lg.newMesh then
    return nil, nil
  end
  local okS, sh = pcall(lg.newShader, CONIC_SHADER_SRC)
  if not okS or not sh then return nil, nil end
  local okM, mesh = pcall(lg.newMesh, {
    { -0.5, -0.5, 0, 0, 1, 1, 1, 1 },
    {  0.5, -0.5, 1, 0, 1, 1, 1, 1 },
    {  0.5,  0.5, 1, 1, 1, 1, 1, 1 },
    { -0.5,  0.5, 0, 1, 1, 1, 1, 1 },
  }, "fan", "static")
  if not okM or not mesh then return nil, nil end
  _conicShader = sh
  _conicMesh = mesh
  return sh, mesh
end

local function sampleConicStops(stops, deg)
  local n = #stops
  local i = 1
  while i < n and deg > stops[i + 1][1] do i = i + 1 end
  local s0 = stops[i]
  local s1 = stops[min(n, i + 1)]
  local span = s1[1] - s0[1]
  local f = (span > 0.0001) and max(0, min(1, (deg - s0[1]) / span)) or 0
  local c0, c1 = s0[2], s1[2]
  local a0, a1 = c0[4], c1[4]
  local pr = (c0[1] / 255) * a0 * (1 - f) + (c1[1] / 255) * a1 * f
  local pg = (c0[2] / 255) * a0 * (1 - f) + (c1[2] / 255) * a1 * f
  local pb = (c0[3] / 255) * a0 * (1 - f) + (c1[3] / 255) * a1 * f
  local a = a0 * (1 - f) + a1 * f
  if a > 0.0001 then
    return pr / a, pg / a, pb / a, a
  end
  local ref = (a0 >= a1) and c0 or c1
  return ref[1] / 255, ref[2] / 255, ref[3] / 255, 0
end

local function getConicLut(tier, layer)
  local key = tier .. "_" .. layer
  if _conicLuts[key] then return _conicLuts[key] end
  local stopsTbl = CONIC_STOPS[tier] or CONIC_STOPS.BOSS
  local stops = stopsTbl[layer]
  local w = 256
  local data = love.image.newImageData(w, 1)
  for x = 0, w - 1 do
    local r, g, b, a = sampleConicStops(stops, (x / w) * 360)
    data:setPixel(x, 0, r, g, b, a)
  end
  local img = lg.newImage(data)
  img:setWrap("repeat", "clamp")
  img:setFilter("linear", "linear")
  data:release()
  _conicLuts[key] = img
  return img
end

-- =============================================================================
-- REWARD GENERATION & SEMANTIC CLASSIFICATION
-- =============================================================================

local function resolveRewardKind(rw)
  if rw.rewardKind then return rw.rewardKind end
  local id = tostring(rw.id or "")
  if rw.isEvolution == true or id:sub(1, 8) == "evolved_" then return "evolution" end
  if id == "blood_tribute" then return "blood_tribute" end
  if rw.isTransmute == true or id == "soul_transmutation" then return "transmute" end
  if id == "blessing" then return "fortune" end
  return "upgrade"
end

local function buildRewards(player, playerMod, tier, progressionMod, audioMod, opts)
  if opts and opts.deterministicRewards then
    return opts.deterministicRewards, opts.transmuted == true
  end

  local rewards = {}

  if tier == "BOSS" or tier == "LEGENDARY_ALTAR" then
    local ready = playerMod.getReadyEvolutions(player)
    if #ready > 0 then
      local evoId = ready[1]
      rewards[#rewards + 1] = {
        id = evoId,
        iconKey = evoId,
        rewardKind = "evolution",
        title = i18n.t("evolutions." .. evoId .. ".name"),
        badge = i18n.t("match.chest.evolvedTag"),
        subLabel = i18n.t("match.chest.evolution"),
        desc = i18n.t("evolutions." .. evoId .. ".description"),
        isLegendary = true,
        isEvolution = true,
        apply = function()
          playerMod.applyEvolutionById(evoId, player)
          if progressionMod and progressionMod.recordRunProgress then
            progressionMod.recordRunProgress({ evolution = true }, audioMod)
          end
        end
      }
    end
  end

  local count = (tier == "MINI_BOSS") and ((random() < 0.25) and 2 or 1) or 2
  local picked = playerMod.generateUpgradeChoices(player, count, { allowDestiny = false, excludeHeal = (tier == "LEGENDARY_ALTAR") })
  for _, c in ipairs(picked) do
    local cid = c.id
    local pres = upgradePresentation.getUpgradePresentation(cid, player)
    local deltaLines = {}
    for _, eff in ipairs(pres.effects or {}) do
      if eff.text and eff.text ~= "" then
        deltaLines[#deltaLines + 1] = eff.text
      end
    end
    rewards[#rewards + 1] = {
      id = cid,
      iconKey = cid,
      rewardKind = "upgrade",
      title = i18n.t("upgrades." .. cid .. ".title"),
      badge = i18n.t("upgrades." .. cid .. ".badge"),
      deltaLines = deltaLines,
      desc = i18n.t("upgrades." .. cid .. ".description"),
      isLegendary = false,
      hasLiveDelta = (#deltaLines > 0),
      apply = function()
        playerMod.applyUpgradeEffect(cid, player)
      end
    }
  end

  if tier == "LEGENDARY_ALTAR" then
    local tributeGold = floor(40 * (player.goldMultiplier or 1.0) + 0.5)
    rewards[#rewards + 1] = {
      id = "blood_tribute",
      iconKey = "blood_tribute",
      rewardKind = "blood_tribute",
      title = i18n.t("match.chest.tribute"),
      badge = i18n.t("match.chest.bloodGift"),
      deltaLines = { i18n.t("match.chest.tributeStat", { gold = tributeGold }) },
      desc = i18n.t("match.chest.tributeDesc", { gold = tributeGold }),
      isLegendary = true,
      hasLiveDelta = true,
      apply = function(world)
        player.hp = player.maxHp
        if world then world.goldEarned = (world.goldEarned or 0) + tributeGold end
      end
    }
  elseif #rewards == 0 then
    local fg = floor(25 * (player.goldMultiplier or 1.0) + 0.5)
    rewards[#rewards + 1] = {
      id = "blessing",
      iconKey = "blessing",
      rewardKind = "fortune",
      title = i18n.t("match.chest.fortune"),
      badge = i18n.t("match.chest.fortuneBadge"),
      deltaLines = { i18n.t("match.chest.fortuneStat", { gold = fg }) },
      desc = i18n.t("match.chest.fortuneDesc", { gold = fg }),
      isLegendary = false,
      hasLiveDelta = true,
      apply = function(world)
        player.hp = min(player.maxHp, player.hp + 100)
        if world then world.goldEarned = (world.goldEarned or 0) + fg end
      end
    }
  end

  -- Cosmic Transmutation Keystone (includes REAL upgrade deltas + localized bonus souls!)
  local transmuteTriggered = false
  if (player.doubleChestChance or 0) > 0 and random() < player.doubleChestChance then
    transmuteTriggered = true
    local extra = playerMod.generateUpgradeChoices(player, 1, { allowDestiny = false, excludeHeal = true })
    if extra[1] then
      local cid = extra[1].id
      local pres = upgradePresentation.getUpgradePresentation(cid, player)
      local bonusGold = floor(25 * (player.goldMultiplier or 1.0) + 0.5)
      local deltaLines = {}
      for _, eff in ipairs(pres.effects or {}) do
        if eff.text and eff.text ~= "" then
          deltaLines[#deltaLines + 1] = eff.text
        end
      end
      deltaLines[#deltaLines + 1] = i18n.t("match.chest.bonusSouls", { gold = bonusGold })
      rewards[#rewards + 1] = {
        id = cid,
        iconKey = cid,
        rewardKind = "transmute",
        isTransmute = true,
        title = i18n.t("upgrades." .. cid .. ".title"),
        badge = i18n.t("match.chest.astral"),
        deltaLines = deltaLines,
        desc = i18n.t("upgrades." .. cid .. ".description"),
        isLegendary = false,
        hasLiveDelta = true,
        apply = function(world)
          playerMod.applyUpgradeEffect(cid, player)
          if world then world.goldEarned = (world.goldEarned or 0) + bonusGold end
        end
      }
    else
      local bonusSouls = floor(40 * (player.goldMultiplier or 1.0) + 0.5)
      rewards[#rewards + 1] = {
        id = "soul_transmutation",
        iconKey = "soul_transmutation",
        rewardKind = "transmute",
        isTransmute = true,
        title = i18n.t("match.chest.souls"),
        badge = i18n.t("match.chest.astral"),
        deltaLines = { i18n.t("match.chest.soulsStat", { gold = bonusSouls }) },
        desc = i18n.t("match.chest.soulsDesc", { gold = bonusSouls }),
        isLegendary = false,
        hasLiveDelta = true,
        apply = function(world)
          if world then world.goldEarned = (world.goldEarned or 0) + bonusSouls end
        end
      }
    end
  end

  return rewards, transmuteTriggered
end

-- =============================================================================
-- LIFECYCLE, ANTI-SKIP GUARD & AUDIO
-- =============================================================================

local function finishClose(world, state, audioMod, cam)
  if state.tier == "BOSS" and state.onBossChestCollected then
    state.onBossChestCollected(world, state.worldMod)
    if cam and cam.triggerShake then cam.triggerShake(8) end
    if audioMod and audioMod.play then audioMod.play("level", 0.9, { noJitter = true }) end
  end
  world.chestModal = nil
  world.postScreenSlowMoTimer = 18
end

function M.open(world, player, playerMod, tier, audioMod, cam, progressionMod, onBossChestCollected, worldMod, opts)
  if not world or world.chestModal then return end
  tier = (tier == "BOSS" or tier == "LEGENDARY_ALTAR") and tier or "MINI_BOSS"

  local rewards, transmuted = buildRewards(player, playerMod, tier, progressionMod, audioMod, opts)
  if not (opts and opts.skipStats) and progressionMod and progressionMod.recordRunProgress then
    progressionMod.recordRunProgress({ chestOpened = true }, audioMod)
  end
  if audioMod and audioMod.play then
    audioMod.play("chest_fanfare", 1.0, { noJitter = true })
  end

  world.chestModal = {
    tier = tier,
    t = 0,
    openAnim = 0,
    opened = false,
    revealedCount = 0,
    revealTimes = {},
    nextRevealAt = 0.42,
    allRevealed = false,
    closing = false,
    closeTimer = 0,
    closeAudio = nil,
    closeCam = nil,
    inputGuard = 0.28,
    claimGuard = 0,
    deterministic = false,
    transmuted = transmuted,
    rewards = rewards,
    onBossChestCollected = onBossChestCollected,
    worldMod = worldMod,
    _cache = nil,
  }
end

function M.setDeterministicTime(world, t, revealedCount, allRevealed, lockRevealing)
  local state = world and world.chestModal
  if not state then return end
  state.deterministic = true
  state.inputGuard = 0
  state.claimGuard = 0
  state.t = t or 1.4
  state.opened = state.t >= 0.42
  state.openAnim = state.opened and min(1, (state.t - 0.42) / 0.65) or 0
  state.closing = false
  state.closeTimer = 0
  if revealedCount ~= nil then
    state.revealedCount = min(#state.rewards, max(0, revealedCount))
  end
  state.revealTimes = state.revealTimes or {}
  for i = 1, state.revealedCount do
    state.revealTimes[i] = state.t - 1.0
  end
  if allRevealed ~= nil then
    state.allRevealed = allRevealed
  else
    state.allRevealed = (state.revealedCount >= #state.rewards)
  end
  state.lockRevealingPreview = (lockRevealing == true)
  state._cache = nil
end

local function revealNext(world, state, audioMod, cam)
  local idx = state.revealedCount + 1
  local rw = state.rewards[idx]
  if not rw then
    state.allRevealed = true
    if not state.deterministic then state.claimGuard = 0.22 end
    return
  end
  state.revealedCount = idx
  state.revealTimes = state.revealTimes or {}
  state.revealTimes[idx] = state.t
  if rw.apply then rw.apply(world) end

  local kind = resolveRewardKind(rw)
  if kind == "evolution" then
    if audioMod and audioMod.play then audioMod.play("evolution", 1.0, { noJitter = true }) end
    if cam and cam.triggerShake then cam.triggerShake(14) end
    state.nextRevealAt = state.t + 0.50
  elseif kind == "blood_tribute" or kind == "transmute" then
    if audioMod and audioMod.play then audioMod.play("chest_rare", 0.95, { noJitter = true }) end
    if cam and cam.triggerShake then cam.triggerShake(10) end
    state.nextRevealAt = state.t + 0.42
  else
    if audioMod and audioMod.play then audioMod.play("card_select", 0.88, { noJitter = true }) end
    state.nextRevealAt = state.t + 0.34
  end
  if state.revealedCount >= #state.rewards then
    state.allRevealed = true
    if not state.deterministic then state.claimGuard = 0.22 end
  end
end

function M.fastForwardOrClaim(world, audioMod, cam, opts)
  local state = world and world.chestModal
  if not state or state.closing then return end
  local bypass = state.deterministic or (opts and opts.bypassGuard)

  if not state.allRevealed then
    if not bypass and (state.inputGuard or 0) > 0 then return end
    state.opened = true
    state.openAnim = 1
    state.revealTimes = state.revealTimes or {}
    local instant = opts and opts.instant
    while state.revealedCount < #state.rewards do
      local idx = state.revealedCount + 1
      state.revealedCount = idx
      state.revealTimes[idx] = instant and (state.t - 1.0) or state.t
      if state.rewards[idx] and state.rewards[idx].apply then
        state.rewards[idx].apply(world)
      end
    end
    state.allRevealed = true
    if not bypass then state.claimGuard = 0.25 end
    if audioMod and audioMod.play then audioMod.play("chest_rare", 0.82, { noJitter = true }) end
    if cam and cam.triggerShake then cam.triggerShake(state.tier == "MINI_BOSS" and 4 or 8) end
    return
  end

  if not bypass and (state.claimGuard or 0) > 0 then return end
  if audioMod and audioMod.play and not (opts and opts.immediate) then
    audioMod.play("click", 0.75, { noJitter = true })
  end
  if opts and opts.immediate then
    finishClose(world, state, audioMod, cam)
    return
  end
  state.closing = true
  state.closeTimer = 0
  state.closeAudio = audioMod
  state.closeCam = cam
end

function M.update(world, dt, audioMod, cam)
  local state = world and world.chestModal
  if not state then return end
  local d = dt or 0.016
  if state.closing then
    state.closeTimer = (state.closeTimer or 0) + d
    if state.closeTimer >= 0.22 then
      finishClose(world, state, audioMod or state.closeAudio, cam or state.closeCam)
    end
    return
  end
  if (state.inputGuard or 0) > 0 then state.inputGuard = max(0, state.inputGuard - d) end
  if (state.claimGuard or 0) > 0 then state.claimGuard = max(0, state.claimGuard - d) end
  state.t = state.t + d
  if not state.opened and state.t >= 0.42 then
    state.opened = true
    if cam and cam.triggerShake then cam.triggerShake(state.tier == "MINI_BOSS" and 6 or 10) end
  end
  if state.opened then
    state.openAnim = min(1, (state.openAnim or 0) + d / 0.65)
  end
  if state.opened and not state.allRevealed and not state.lockRevealingPreview and state.t >= state.nextRevealAt then
    revealNext(world, state, audioMod, cam)
  end
end

-- =============================================================================
-- 3 DISTINCT NEO-ARCANE CHEST MONUMENTS + SOFT GOD-RAYS + RISING MOTES
-- =============================================================================

local function sampleRumble(t)
  local p = (t % 0.4) / 0.4
  if p < 0.25 then
    local f = p / 0.25
    return -2 * f, 1 * f, (-1.5 * f) * pi / 180
  elseif p < 0.5 then
    local f = (p - 0.25) / 0.25
    return -2 + 4 * f, 1 - 2 * f, (-1.5 + 3.0 * f) * pi / 180
  elseif p < 0.75 then
    local f = (p - 0.5) / 0.25
    return 2 - 3.5 * f, -1, (1.5 - 2.5 * f) * pi / 180
  end
  local f = (p - 0.75) / 0.25
  return -1.5 + 1.5 * f, -1 + 1 * f, (-1.0 + 1.0 * f) * pi / 180
end

local function drawGodRaysAndMotes(cx, cy, tier, th, scale, opened, openAnim, t, modalAlpha)
  local outerDia = floor(270 * scale)
  local innerDia = floor(195 * scale)
  local outerScale = 1.0 - 0.04 * cos(t * TAU / 20.0)
  local innerScale = 1.0 + 0.04 * cos(t * TAU / 13.0)
  local openBoost = opened and (0.55 + 0.45 * (openAnim or 1)) or 0.40

  -- Smooth radial-faded conic god-rays (ZERO hard circular disc edge!)
  local sh, mesh = ensureConicResources()
  if sh and mesh then
    local prevShader = lg.getShader()
    local prevBlend, prevAlphaMode = lg.getBlendMode()
    lg.setBlendMode("alpha", "alphamultiply")
    lg.setShader(sh)

    sh:send("lut", getConicLut(tier, "outer"))
    sh:send("angleOffset", t / 22.0)
    lg.setColor(1, 1, 1, 0.75 * openBoost * modalAlpha)
    local oSz = outerDia * outerScale
    lg.draw(mesh, cx, cy, 0, oSz, oSz)

    sh:send("lut", getConicLut(tier, "inner"))
    sh:send("angleOffset", 0.5 - t / 14.0)
    lg.setColor(1, 1, 1, 0.90 * openBoost * modalAlpha)
    local iSz = innerDia * innerScale
    lg.draw(mesh, cx, cy, 0, iSz, iSz)

    lg.setShader(prevShader)
    lg.setBlendMode(prevBlend, prevAlphaMode)
    lg.setColor(1, 1, 1, 1)
  end

  -- Soft concentric aura glow behind chest (very low alpha, smooth falloff)
  local gl = th.gleam
  local gp = 0.5 - 0.5 * cos(t * pi / 2.6)
  local aBase = (0.045 + 0.03 * gp) * openBoost * modalAlpha
  for i = 1, 4 do
    local r = (34 + i * 22) * scale
    lg.setColor(gl[1], gl[2], gl[3], aBase * (1.2 - i * 0.24))
    lg.ellipse("fill", cx, cy, r, r * 0.72, 24)
  end

  -- Deterministic rising sparks/runes when lid is open
  if opened and (openAnim or 0) > 0.05 then
    local ma = (openAnim or 1) * modalAlpha
    local mc = th.moteCol
    for i = 1, #CHEST_MOTES do
      local m = CHEST_MOTES[i]
      local p = (t * m.speed + m.phase) % 1.0
      local fade = sin(p * pi)
      local mx = cx + (m.ox + m.drift * p) * scale
      local my = cy - (10 + p * m.rise) * scale
      drawDiamond(mx, my, m.size * (0.6 + 0.5 * fade) * scale, mc, fade * 0.85 * ma)
    end
  end
end

local function drawChestMonument(cx, cy, tier, th, scale, opened, openAnim, t, modalAlpha)
  local isMini = (tier == "MINI_BOSS")
  local isAltar = (tier == "LEGENDARY_ALTAR")
  local baseW = floor((isMini and 68 or 82) * scale)
  local baseH = floor((isMini and 34 or 38) * scale)
  local lidW = floor((isMini and 76 or 90) * scale)
  local lidH = floor((isMini and 20 or 23) * scale)
  local baseTop = floor(-baseH * 0.22)
  local baseLeft = -baseW * 0.5
  local cut = floor((isMini and 7 or 8) * scale)

  local rx, ry, rot = 0, 0, 0
  local ease = 0
  local levY = 0
  if opened then
    ease = modalWidgets.easeElasticLid(openAnim or 1)
    levY = -4 * scale * (0.5 - 0.5 * cos(max(0, t - 0.42) * pi / 3.0))
  else
    rx, ry, rot = sampleRumble(t)
  end

  lg.push()
  lg.translate(cx + rx, cy + ry + levY)
  if rot ~= 0 then lg.rotate(rot) end

  -- Ground shadow
  lg.setColor(0, 0, 0, 0.44 * modalAlpha)
  lg.ellipse("fill", 0, baseTop + baseH + 7 * scale, baseW * 0.56, 7 * scale, 22)

  -- Base chamfered reliquary box
  buildChamfer(_cham, baseLeft, baseTop, baseW, baseH, cut)
  lg.setColor(th.bodyDark[1], th.bodyDark[2], th.bodyDark[3], 0.98 * modalAlpha)
  lg.polygon("fill", _cham)

  -- Tier-specific architectural base bands
  local mc = th.metal
  if isMini then
    -- Sapphire Reliquary: diagonal facet sheen + thin cyan inner pillars
    lg.setColor(th.accent[1], th.accent[2], th.accent[3], 0.16 * modalAlpha)
    lg.polygon("fill", baseLeft + cut, baseTop, baseLeft + baseW * 0.34, baseTop, baseLeft + baseW * 0.20, baseTop + baseH, baseLeft, baseTop + baseH - cut)
    lg.setColor(mc[1], mc[2], mc[3], 0.55 * modalAlpha)
    lg.rectangle("fill", baseLeft + 9 * scale, baseTop + 3, 2 * scale, baseH - 7)
    lg.rectangle("fill", baseLeft + baseW - 11 * scale, baseTop + 3, 2 * scale, baseH - 7)
  elseif isAltar then
    -- Altar Blood Chest: dark crimson ritual side pillars + runic notches
    lg.setColor(th.accent[1], th.accent[2], th.accent[3], 0.24 * modalAlpha)
    lg.rectangle("fill", baseLeft + 6 * scale, baseTop + 2, 7 * scale, baseH - 5)
    lg.rectangle("fill", baseLeft + baseW - 13 * scale, baseTop + 2, 7 * scale, baseH - 5)
    lg.setColor(th.accentAlt[1], th.accentAlt[2], th.accentAlt[3], 0.55 * modalAlpha)
    drawDiamond(baseLeft + 9.5 * scale, baseTop + baseH * 0.52, 3.2 * scale, th.accentAlt, 0.72 * modalAlpha)
    drawDiamond(baseLeft + baseW - 9.5 * scale, baseTop + baseH * 0.52, 3.2 * scale, th.accentAlt, 0.72 * modalAlpha)
  else
    -- Sovereign Sarcophagus: forged vertical golden iron bands + rivets
    lg.setColor(mc[1], mc[2], mc[3], 0.28 * modalAlpha)
    lg.rectangle("fill", baseLeft + 9 * scale, baseTop + 1, 7 * scale, baseH - 2)
    lg.rectangle("fill", baseLeft + baseW - 16 * scale, baseTop + 1, 7 * scale, baseH - 2)
    lg.setColor(mc[1], mc[2], mc[3], 0.85 * modalAlpha)
    lg.circle("fill", baseLeft + 12.5 * scale, baseTop + baseH - 8 * scale, 1.5 * scale)
    lg.circle("fill", baseLeft + baseW - 12.5 * scale, baseTop + baseH - 8 * scale, 1.5 * scale)
  end

  -- Inner glow spilling from opened cavity
  if opened then
    local glA = (0.36 + 0.16 * sin(t * 2.8)) * min(1, ease) * modalAlpha
    local gl = th.gleam
    lg.setColor(gl[1], gl[2], gl[3], glA)
    lg.ellipse("fill", 0, baseTop + 3 * scale, baseW * 0.44, 11 * scale, 22)
    lg.setColor(1, 1, 1, glA * 0.65)
    lg.ellipse("fill", 0, baseTop + 2 * scale, baseW * 0.28, 6 * scale, 18)
  end

  -- Base outer border
  lg.setColor(th.accent[1], th.accent[2], th.accent[3], 0.92 * modalAlpha)
  lg.setLineWidth(isMini and 1.5 or 1.8)
  lg.polygon("line", _cham)
  lg.setLineWidth(1)

  -- Center lock emblem + pulsing faceted gem
  local lockS = floor((isMini and 17 or 21) * scale)
  local lY = baseTop + floor(12 * scale)
  buildOcta(_octa, -lockS * 0.5, lY - lockS * 0.5, lockS, lockS, floor(4 * scale))
  lg.setColor(10 / 255, 8 / 255, 14 / 255, 0.98 * modalAlpha)
  lg.polygon("fill", _octa)
  lg.setColor(mc[1], mc[2], mc[3], 0.95 * modalAlpha)
  lg.setLineWidth(1.4)
  lg.polygon("line", _octa)
  lg.setLineWidth(1)

  local gp = (th.pulsePeriod > 0) and (0.5 - 0.5 * cos(t * pi / th.pulsePeriod)) or 0.5
  local gR = (isMini and 4.2 or 5.0) * scale * (0.9 + 0.18 * gp)
  drawDiamond(0, lY, gR * 1.45, th.gem, (0.30 + 0.25 * gp) * modalAlpha)
  drawDiamond(0, lY, gR, th.gem, (0.85 + 0.15 * gp) * modalAlpha)
  drawDiamond(0, lY - gR * 0.22, gR * 0.42, th.gemCore, 0.92 * modalAlpha)

  -- Articulated Lid (hinged at baseTop, lifts & tilts open)
  local lidLift = -16 * scale * ease
  local lidScX = 1.0 + 0.05 * ease
  local lidScY = max(0.42, (1.0 - 0.34 * max(0, min(1.2, ease))) * (1.0 + 0.04 * ease))
  lg.push()
  lg.translate(0, baseTop + 2 * scale + lidLift)
  lg.scale(lidScX, lidScY)

  local ll = -lidW * 0.5
  local lt = -lidH
  buildChamfer(_cham, ll, lt, lidW, lidH, floor(7 * scale))
  lg.setColor(th.bodyMid[1], th.bodyMid[2], th.bodyMid[3], 0.99 * modalAlpha)
  lg.polygon("fill", _cham)
  -- Top metallic highlight band
  lg.setColor(1, 1, 1, 0.18 * modalAlpha)
  lg.line(ll + 8 * scale, lt + 2 * scale, ll + lidW - 6 * scale, lt + 2 * scale)
  lg.setColor(th.accent[1], th.accent[2], th.accent[3], 0.95 * modalAlpha)
  lg.setLineWidth(isMini and 1.6 or 1.9)
  lg.polygon("line", _cham)
  lg.setLineWidth(1)

  -- Tier-specific lid crown silhouette!
  if isMini then
    -- Faceted sapphire ridge crest
    lg.setColor(th.accent[1], th.accent[2], th.accent[3], 0.85 * modalAlpha)
    lg.polygon("fill", -10 * scale, lt, 0, lt - 7 * scale, 10 * scale, lt)
    drawDiamond(0, lt - 1 * scale, 4.5 * scale, th.gemCore, 0.95 * modalAlpha)
  elseif isAltar then
    -- Gothic blood altar horns / spires on lid corners
    local hW = 10 * scale
    local hH = 12 * scale
    lg.setColor(th.bodyMid[1], th.bodyMid[2], th.bodyMid[3], 0.98 * modalAlpha)
    lg.polygon("fill", ll + 4 * scale, lt, ll - 2 * scale, lt - hH, ll + 4 * scale + hW, lt)
    lg.polygon("fill", ll + lidW - 4 * scale, lt, ll + lidW + 2 * scale, lt - hH, ll + lidW - 4 * scale - hW, lt)
    lg.setColor(th.accent[1], th.accent[2], th.accent[3], 0.95 * modalAlpha)
    lg.setLineWidth(1.4)
    lg.line(ll + 4 * scale, lt, ll - 2 * scale, lt - hH, ll + 4 * scale + hW, lt)
    lg.line(ll + lidW - 4 * scale, lt, ll + lidW + 2 * scale, lt - hH, ll + lidW - 4 * scale - hW, lt)
    drawDiamond(0, lt - 1 * scale, 5.2 * scale, th.accentAlt, 0.95 * modalAlpha)
    lg.setLineWidth(1)
  else
    -- Sovereign 3-point imperial crown crest
    local cTop = lt - 10 * scale
    lg.setColor(th.metal[1], th.metal[2], th.metal[3], 0.95 * modalAlpha)
    lg.polygon("fill",
      -17 * scale, lt,
      -19 * scale, lt - 7 * scale,
      -8 * scale, lt - 3 * scale,
      0, cTop,
      8 * scale, lt - 3 * scale,
      19 * scale, lt - 7 * scale,
      17 * scale, lt
    )
    drawDiamond(0, lt - 4 * scale, 2.8 * scale, th.gem, 0.95 * modalAlpha)
  end

  lg.pop()
  lg.pop()
end

-- =============================================================================
-- LAYOUT CACHE (ZERO PER-FRAME WRAPPING / ALLOCATIONS!)
-- =============================================================================

local function resolveCardStyle(rw, th)
  local kind = resolveRewardKind(rw)
  if kind == "evolution" then
    return kind, COL_GOLD, COL_GOLD, rgba(36, 24, 12, 0.96), i18n.t("match.chest.legendary"), rw.badge or i18n.t("match.chest.evolvedTag")
  elseif kind == "blood_tribute" then
    return kind, COL_CRIMSON, COL_GOLD, rgba(34, 10, 18, 0.96), i18n.t("match.chest.tributeTag"), rw.badge or i18n.t("match.chest.bloodGift")
  elseif kind == "transmute" then
    return kind, COL_PURPLE, COL_CYAN, rgba(24, 14, 38, 0.96), i18n.t("match.chest.astralTag"), rw.badge or i18n.t("match.chest.astral")
  elseif kind == "fortune" then
    return kind, COL_GOLD, COL_GOLD, rgba(22, 20, 14, 0.96), nil, rw.badge or i18n.t("match.chest.fortuneBadge")
  end
  return kind, th.accent, COL_GOLD, rgba(11, 15, 27, 0.96), nil, rw.badge or i18n.t("match.chest.upgrade")
end

local function wrapLines(font, text, maxW, maxLines)
  local out = {}
  local s = tostring(text or "")
  if s == "" then return out end
  local _, wrapped = font:getWrap(s, max(24, maxW))
  local lim = maxLines and min(maxLines, #wrapped) or #wrapped
  for i = 1, lim do out[i] = wrapped[i] end
  return out
end

local function measureCardEntry(rw, th, w, isHero, isMobile, S, fonts)
  local kind, borderCol, deltaCol, fillCol, tagText, badgeText = resolveCardStyle(rw, th)
  local padX = isMobile and 12 or floor((isHero and 18 or 14) * S)
  local padY = isMobile and 10 or floor((isHero and 14 or 12) * S)
  local pedSz = isMobile and 42 or floor((isHero and 54 or 42) * S)
  local txOff = padX + pedSz + (isMobile and 11 or floor(14 * S))
  local tw = w - txOff - padX
  local fullW = w - padX * 2

  local tagRowH = isMobile and 15 or ((tagText ~= nil or badgeText ~= "") and 15 or 0)
  local titleStr = theme.utf8Upper(tostring(rw.title or ""))
  local tFont = isHero and fonts.heroTitle or fonts.cardTitle
  local tLines = wrapLines(tFont, titleStr, tw, 2)
  local tLineH = floor(tFont:getHeight() * 1.12 + 0.5)

  local dLines = rw.deltaLines or {}
  if #dLines == 0 and rw.hasLiveDelta and rw.desc and rw.desc ~= "" then
    dLines = { rw.desc }
  end
  local deltaShow = min(isHero and 2 or 3, #dLines)
  local deltaLineH = floor(fonts.stat:getHeight() * 1.18 + 0.5)
  local deltaH = (deltaShow > 0) and (deltaShow * deltaLineH + 6) or 0

  local descW = isMobile and fullW or tw
  local descLines = wrapLines(fonts.desc, rw.desc or "", descW, isMobile and 3 or 3)
  local descLineH = floor(fonts.desc:getHeight() * 1.18 + 0.5)

  local h
  if isMobile then
    local topBlock = max(pedSz, #tLines * tLineH + 2)
    h = padY + tagRowH + 5 + topBlock + (deltaH > 0 and (6 + deltaH) or 0) + (#descLines > 0 and (5 + #descLines * descLineH) or 0) + padY
  else
    local bodyH = tagRowH + 4 + #tLines * tLineH + (deltaH > 0 and (6 + deltaH) or 0) + (#descLines > 0 and (5 + #descLines * descLineH) or 0)
    h = padY * 2 + max(pedSz + 6, bodyH)
  end
  h = max(isHero and floor(96 * S) or floor(80 * S), h)

  return {
    rw = rw, kind = kind, isHero = isHero,
    borderCol = borderCol, deltaCol = deltaCol, fillCol = fillCol,
    tagText = tagText and theme.utf8Upper(tagText) or nil,
    badgeText = theme.utf8Upper(tostring(badgeText or "")),
    tFont = tFont, tLines = tLines, tLineH = tLineH,
    dLines = dLines, deltaShow = deltaShow, deltaLineH = deltaLineH, deltaH = deltaH,
    descLines = descLines, descLineH = descLineH,
    padX = padX, padY = padY, pedSz = pedSz, txOff = txOff, tw = tw, fullW = fullW,
    x = 0, y = 0, w = w, h = h,
  }
end

local function getOrBuildCache(state, th, viewW, viewH)
  local lang = i18n.getLanguage and i18n.getLanguage() or "pt-BR"
  local key = table.concat({ tostring(viewW), tostring(viewH), lang, tostring(#state.rewards), state.transmuted and "T" or "n" }, "|")
  if state._cache and state._cache.key == key then
    return state._cache
  end

  local isMobile = (viewW < 680)
  local S = isMobile and 1.0 or max(0.94, min(1.24, min(viewW / 1280, viewH / 720)))
  local fonts = {
    eye       = theme.font("cinzel", isMobile and 9 or max(10, floor(10.5 * S + 0.5)), 800),
    title     = theme.font("deco", isMobile and max(19, min(22, floor(viewW * 0.052))) or floor(31 * S + 0.5), 900),
    sub       = theme.font("outfit", isMobile and 10.5 or max(11.5, floor(12 * S + 0.5)), 400),
    txTag     = theme.font("cinzel", isMobile and 8.5 or 9.5, 800),
    heroTitle = theme.font("cinzel", isMobile and 13 or floor(15.5 * S + 0.5), 800),
    cardTitle = theme.font("cinzel", isMobile and 12.5 or floor(13.5 * S + 0.5), 800),
    tag       = theme.font("cinzel", isMobile and 8 or 8.5, 800),
    badge     = theme.font("outfit", isMobile and 8.5 or 9, 700),
    stat      = theme.font("outfit", isMobile and 10 or max(10.5, floor(11 * S + 0.5)), 800),
    desc      = theme.font("outfit", isMobile and 9.8 or max(10, floor(10.5 * S + 0.5)), 400),
    btn       = theme.font("cinzel", isMobile and 11.5 or floor(12.5 * S + 0.5), 800),
    hk        = theme.font("outfit", isMobile and 9 or 9.5, 800),
    note      = theme.font("outfit", isMobile and 9 or 9.5, 400),
  }

  local titleStr = theme.utf8Upper(i18n.t(th.titleKey))
  local titleMaxW = isMobile and (viewW - 28) or floor(820 * S)
  local titleLines = wrapLines(fonts.title, titleStr, titleMaxW, 2)
  local titleLineH = floor(fonts.title:getHeight() * 1.12 + 0.5)

  local subMaxW = isMobile and (viewW - 36) or floor(680 * S)
  local subLines = wrapLines(fonts.sub, i18n.t(th.subKey), subMaxW, 2)
  local subLineH = floor(fonts.sub:getHeight() * 1.22 + 0.5)

  local n = #state.rewards
  local cardGap = isMobile and 8 or floor(12 * S)
  local cards = {}
  local rewardsTotalH = 0
  local stageW

  if isMobile then
    stageW = min(366, viewW - 24)
    local cy = 0
    for i = 1, n do
      local c = measureCardEntry(state.rewards[i], th, stageW, false, true, S, fonts)
      c.x = -stageW * 0.5
      c.y = cy
      cards[i] = c
      cy = cy + c.h + cardGap
    end
    rewardsTotalH = max(72, cy - cardGap)
  else
    -- Hybrid Widescreen Showcase!
    local heroIdx = nil
    if n >= 2 then
      for i = 1, n do
        if resolveRewardKind(state.rewards[i]) == "evolution" then heroIdx = i; break end
      end
      if not heroIdx and n >= 3 then
        for i = 1, n do
          if resolveRewardKind(state.rewards[i]) == "blood_tribute" then heroIdx = i; break end
        end
      end
    end

    if heroIdx then
      stageW = floor(min(viewW * 0.88, 760 * S))
      local hc = measureCardEntry(state.rewards[heroIdx], th, stageW, true, false, S, fonts)
      hc.x = -stageW * 0.5
      hc.y = 0
      cards[heroIdx] = hc

      local rest = {}
      for i = 1, n do
        if i ~= heroIdx then rest[#rest + 1] = i end
      end
      local cols = max(1, #rest)
      local colW = floor((stageW - cardGap * (cols - 1)) / cols)
      local maxRowH = 0
      for k = 1, #rest do
        local ri = rest[k]
        local c = measureCardEntry(state.rewards[ri], th, colW, false, false, S, fonts)
        c.x = -stageW * 0.5 + (k - 1) * (colW + cardGap)
        c.y = hc.h + cardGap
        cards[ri] = c
        if c.h > maxRowH then maxRowH = c.h end
      end
      for k = 1, #rest do cards[rest[k]].h = maxRowH end
      rewardsTotalH = hc.h + cardGap + maxRowH
    elseif n == 1 then
      stageW = floor(min(viewW * 0.82, 540 * S))
      local c = measureCardEntry(state.rewards[1], th, stageW, true, false, S, fonts)
      c.x = -stageW * 0.5
      c.y = 0
      cards[1] = c
      rewardsTotalH = c.h
    else
      local cols = min(3, n)
      stageW = floor(min(viewW * 0.88, (cols == 2 and 720 or 860) * S))
      local colW = floor((stageW - cardGap * (cols - 1)) / cols)
      local maxRowH = 0
      for i = 1, n do
        local c = measureCardEntry(state.rewards[i], th, colW, false, false, S, fonts)
        c.x = -stageW * 0.5 + (i - 1) * (colW + cardGap)
        c.y = 0
        cards[i] = c
        if c.h > maxRowH then maxRowH = c.h end
      end
      for i = 1, n do cards[i].h = maxRowH end
      rewardsTotalH = maxRowH
    end
  end

  local relicH = isMobile and 94 or floor(118 * S)
  local gap = isMobile and 7 or floor(10 * S)
  local txH = state.transmuted and (isMobile and 22 or 24) or 0
  local pipsH = (n > 1) and 12 or 0
  local btnW = isMobile and stageW or min(stageW, floor(460 * S))
  local btnH = isMobile and 42 or floor(42 * S)
  local noteH = fonts.note:getHeight()

  local headerH = fonts.eye:getHeight() + 3 + #titleLines * titleLineH + 3 + #subLines * subLineH
    + (txH > 0 and (5 + txH) or 0) + (pipsH > 0 and (6 + pipsH) or 0)
  local stageH = relicH + gap + headerH + (gap + 4) + rewardsTotalH + (gap + 4) + btnH + 6 + noteH

  local cache = {
    key = key, isMobile = isMobile, S = S, fonts = fonts,
    titleLines = titleLines, titleLineH = titleLineH,
    subLines = subLines, subLineH = subLineH, subMaxW = subMaxW,
    txH = txH, pipsH = pipsH,
    stageW = stageW, relicH = relicH, gap = gap,
    cards = cards, rewardsTotalH = rewardsTotalH,
    btnW = btnW, btnH = btnH, noteH = noteH, stageH = stageH,
  }
  state._cache = cache
  return cache
end

-- =============================================================================
-- DRAWING HELPERS (NATIVE CHAMFERED POLYGONS — FAST & NEO-ARCANE 2.0)
-- =============================================================================

local function drawEyebrow(text, y, maxW, font, col, alpha)
  local txtW = theme.measureTrackedText(text, font, 1.8)
  local lineW = max(14, min(68, (maxW - txtW) * 0.5 - 12))
  local midY = y + font:getHeight() * 0.5
  if lineW > 8 then
    local lx = -txtW * 0.5 - 10
    local rx = txtW * 0.5 + 10
    lg.setColor(col[1], col[2], col[3], 0.45 * alpha)
    lg.setLineWidth(1.0)
    lg.line(lx - lineW, midY, lx, midY)
    lg.line(rx, midY, rx + lineW, midY)
    drawDiamond(lx - 1, midY, 2.2, col, 0.85 * alpha)
    drawDiamond(rx + 1, midY, 2.2, col, 0.85 * alpha)
  end
  theme.drawTrackedText(text, -txtW * 0.5, y, nil, font, { col[1], col[2], col[3], alpha }, "left", 1.8)
end

local function drawSlotPips(y, cards, revealedCount, alpha)
  local n = #cards
  local r = 3.8
  local gap = 11
  local totalW = (n - 1) * gap
  local sx = -totalW * 0.5
  for i = 1, n do
    local px = sx + (i - 1) * gap
    local c = cards[i]
    if i <= revealedCount then
      drawDiamond(px, y, r + 0.6, c.borderCol, alpha)
      drawDiamond(px, y, r * 0.45, COL_WHITE, 0.90 * alpha)
    else
      lg.setColor(1, 1, 1, 0.25 * alpha)
      lg.setLineWidth(1.0)
      lg.polygon("line", px, y - r, px + r, y, px, y + r, px - r, y)
    end
  end
end

local function drawRewardCard(c, revP, isMobile, fonts, alpha)
  local cardA = revP * alpha
  local dy = 12 * (1 - revP)
  local x, y, w, h = c.x, c.y + dy, c.w, c.h
  local cut = isMobile and 8 or 10
  local bc = c.borderCol
  local fc = c.fillCol
  local isSpecial = (c.kind == "evolution" or c.kind == "blood_tribute" or c.kind == "transmute")

  -- Ground shadow
  buildOcta(_octa, x, y + 5, w, h, cut)
  lg.setColor(0, 0, 0, 0.46 * cardA)
  lg.polygon("fill", _octa)

  -- Main chamfered obsidian body
  buildOcta(_octa, x, y, w, h, cut)
  lg.setColor(fc[1], fc[2], fc[3], fc[4] * cardA)
  lg.polygon("fill", _octa)

  -- Subtle upper rarity tint band
  local washH = floor(h * 0.40)
  local wc = min(cut, washH * 0.45)
  lg.setColor(bc[1], bc[2], bc[3], (isSpecial and 0.14 or 0.06) * cardA)
  lg.polygon("fill", x + wc, y, x + w - wc, y, x + w, y + wc, x + w, y + washH, x, y + washH, x, y + wc)

  -- Inset hairline + border + luminous top rail
  buildOcta(_octaIn, x + 3.5, y + 3.5, w - 7, h - 7, max(4, cut - 3))
  lg.setColor(1, 1, 1, 0.055 * cardA)
  lg.polygon("line", _octaIn)

  lg.setColor(bc[1], bc[2], bc[3], (isSpecial and 0.85 or 0.40) * cardA)
  lg.setLineWidth(isSpecial and 1.5 or 1.1)
  lg.polygon("line", _octa)

  lg.setColor(bc[1], bc[2], bc[3], (isSpecial and 1.0 or 0.72) * cardA)
  lg.setLineWidth(isSpecial and 2.5 or 1.9)
  lg.line(x + cut + 1, y + 1.2, x + w - cut - 1, y + 1.2)
  lg.setLineWidth(1)
  drawCornerTicks(x, y, w, h, cut, bc, (isSpecial and 0.50 or 0.25) * cardA)

  -- Micro header row (left: semantic tag / right: badge) — ZERO collision with title!
  local hy = y + c.padY
  if c.tagText then
    drawDiamond(x + c.padX + 3, hy + 6.5, 2.8, bc, cardA)
    theme.drawTrackedText(c.tagText, x + c.padX + 9, hy + 1, nil, fonts.tag, { bc[1], bc[2], bc[3], cardA }, "left", 0.9)
  elseif c.kind == "fortune" then
    drawDiamond(x + c.padX + 3, hy + 6.5, 2.5, COL_GOLD, cardA)
    theme.drawTrackedText(theme.utf8Upper(i18n.t("match.chest.fortuneBadge")), x + c.padX + 9, hy + 1, nil, fonts.tag, { COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], cardA }, "left", 0.8)
  end
  if c.badgeText ~= "" then
    lg.setFont(fonts.badge)
    lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.92 * cardA)
    lg.printf(c.badgeText, x + c.padX, hy + 1, c.fullW, "right")
  end

  local rowTop = hy + ((c.tagText or c.badgeText ~= "") and 17 or 0)

  -- Octagonal HD icon pedestal
  local pedCX = x + c.padX + c.pedSz * 0.5
  local pedCY = isMobile and (rowTop + max(c.pedSz, #c.tLines * c.tLineH) * 0.5) or (rowTop + c.pedSz * 0.5 + 2)
  local pHalf = c.pedSz * 0.5
  buildOcta(_octa, pedCX - pHalf, pedCY - pHalf, c.pedSz, c.pedSz, max(5, floor(c.pedSz * 0.19)))
  lg.setColor(COL_DARK[1], COL_DARK[2], COL_DARK[3], 0.96 * cardA)
  lg.polygon("fill", _octa)
  lg.setColor(bc[1], bc[2], bc[3], (isSpecial and 0.78 or 0.42) * cardA)
  lg.setLineWidth(1.3)
  lg.polygon("line", _octa)
  lg.setLineWidth(1)
  icons.drawCard(c.rw.iconKey, pedCX, pedCY, floor(c.pedSz * 0.72), 1, 1, 1, cardA)

  -- Title (uses full text column width `c.tw`, safe wrap!)
  local tx = x + c.txOff
  local ty = isMobile and (pedCY - (#c.tLines * c.tLineH) * 0.5) or rowTop
  lg.setFont(c.tFont)
  local tc = isSpecial and bc or COL_WHITE
  lg.setColor(tc[1], tc[2], tc[3], cardA)
  for li = 1, #c.tLines do
    lg.print(c.tLines[li], tx, ty + (li - 1) * c.tLineH)
  end

  -- Delta ledger & description
  local dx = isMobile and (x + c.padX) or tx
  local dw = isMobile and c.fullW or c.tw
  local curY = isMobile and (rowTop + max(c.pedSz, #c.tLines * c.tLineH) + 6) or (ty + #c.tLines * c.tLineH + 5)

  if c.deltaShow > 0 then
    buildChamfer(_cham, dx, curY, dw, c.deltaH, 4)
    lg.setColor(5 / 255, 8 / 255, 16 / 255, 0.85 * cardA)
    lg.polygon("fill", _cham)
    lg.setColor(c.deltaCol[1], c.deltaCol[2], c.deltaCol[3], 0.25 * cardA)
    lg.polygon("line", _cham)
    lg.setColor(c.deltaCol[1], c.deltaCol[2], c.deltaCol[3], 0.90 * cardA)
    lg.rectangle("fill", dx + 1, curY + 3, 2.2, max(4, c.deltaH - 6))
    for i = 1, c.deltaShow do
      modalWidgets.drawEffectTextWithArrow(fonts.stat, c.dLines[i], dx + 8, curY + 3 + (i - 1) * c.deltaLineH, dw - 12, "left", c.deltaCol, c.deltaCol, cardA)
    end
    curY = curY + c.deltaH + 5
  end

  if #c.descLines > 0 then
    lg.setFont(fonts.desc)
    lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.90 * cardA)
    for i = 1, #c.descLines do
      lg.print(c.descLines[i], dx, curY + (i - 1) * c.descLineH)
    end
  end
end

local function drawCtaButton(btnLeft, btnY, btnW, btnH, th, isReady, isMobile, fonts, t, hitHovered, alpha)
  local hov = hitHovered and true or false
  local by = btnY + (hov and -1.5 or 0)
  local cut = 7

  buildChamfer(_cham, btnLeft, by, btnW, btnH, cut)
  if isReady then
    -- Crisp metallic chamfered CTA on tier palette (no muddy neon halo!)
    lg.setColor(th.ctaFill[1], th.ctaFill[2], th.ctaFill[3], 0.98 * alpha)
    lg.polygon("fill", _cham)
    lg.setColor(th.ctaTop[1], th.ctaTop[2], th.ctaTop[3], (hov and 0.95 or 0.78) * alpha)
    local hh = floor(btnH * 0.56)
    lg.polygon("fill", btnLeft + cut, by, btnLeft + btnW, by, btnLeft + btnW, by + hh, btnLeft, by + hh, btnLeft, by + cut)
    if hov then
      lg.setColor(1, 1, 1, 0.14 * alpha)
      lg.polygon("fill", _cham)
    end
    -- Subtle diagonal sheen
    local shP = (t % 3.2) / 3.2
    if shP < 0.45 then
      local sx = btnLeft + (btnW * (shP / 0.45)) - 26
      local x0 = max(btnLeft + 4, sx)
      local x1 = min(btnLeft + btnW - 4, sx + 26)
      if x1 > x0 then
        lg.setColor(1, 1, 1, 0.14 * alpha)
        lg.rectangle("fill", x0, by + 2, x1 - x0, btnH - 4)
      end
    end
    lg.setColor(th.ctaBorder[1], th.ctaBorder[2], th.ctaBorder[3], alpha)
    lg.setLineWidth(hov and 1.8 or 1.4)
    lg.polygon("line", _cham)
  else
    -- Clear, interactive SKIP REVEAL state (obsidian + tier border, NOT greyed out!)
    lg.setColor(12 / 255, 16 / 255, 28 / 255, 0.92 * alpha)
    lg.polygon("fill", _cham)
    lg.setColor(th.accent[1], th.accent[2], th.accent[3], (hov and 0.92 or 0.62) * alpha)
    lg.setLineWidth(1.3)
    lg.polygon("line", _cham)
  end
  lg.setLineWidth(1)

  local lbl = theme.utf8Upper(i18n.t(isReady and "match.chest.claim" or "match.chest.skipReveal"))
  local hkStr = isReady and i18n.t("match.common.keys") or "[ ESPAÇO ]"
  local tc = isReady and th.ctaText or th.accent
  local hkc = isReady and th.ctaHotkey or COL_MUTED
  local btnCY = by + btnH * 0.5
  local lblW = theme.measureTrackedText(lbl, fonts.btn, 1.0)

  if isMobile then
    local totalW = 14 + lblW
    local ix = btnLeft + (btnW - totalW) * 0.5
    drawDiamond(ix + 4, btnCY, 3.6, tc, alpha)
    theme.drawTrackedText(lbl, ix + 14, btnCY - fonts.btn:getHeight() * 0.5 + 0.5, nil, fonts.btn, { tc[1], tc[2], tc[3], alpha }, "left", 1.0)
  else
    local padX = 16
    drawDiamond(btnLeft + padX + 4, btnCY, 3.8, tc, alpha)
    theme.drawTrackedText(lbl, btnLeft + padX + 14, btnCY - fonts.btn:getHeight() * 0.5 + 0.5, nil, fonts.btn, { tc[1], tc[2], tc[3], alpha }, "left", 1.0)
    local hkW = fonts.hk:getWidth(hkStr)
    lg.setFont(fonts.hk)
    lg.setColor(hkc[1], hkc[2], hkc[3], (hkc[4] or 1) * alpha)
    lg.print(hkStr, btnLeft + btnW - padX - hkW, btnCY - fonts.hk:getHeight() * 0.5)
  end
end

-- =============================================================================
-- MAIN DRAW ENTRYPOINT
-- =============================================================================

function M.draw(world, viewW, viewH, audioMod, cam)
  local state = world and world.chestModal
  if not state then return end
  local th = TIER_THEMES[state.tier] or TIER_THEMES.BOSS
  local t = state.t or 0
  local openP = modalWidgets.easeOutCubic(min(1, t / 0.28))
  local closeP = state.closing and (1 - min(1, (state.closeTimer or 0) / 0.22)) or 1
  local modalAlpha = max(0, min(1, openP * closeP))
  local modalScale = 0.98 + 0.02 * modalAlpha

  -- 1) Tier-specific atmospheric backdrop over blur_stasis.glsl
  modalWidgets.drawModalBackdrop(viewW, viewH, th.backdrop, modalAlpha)

  local C = getOrBuildCache(state, th, viewW, viewH)
  local fonts = C.fonts
  local maxStageH = viewH - 22
  local fitScale = (C.stageH > maxStageH) and max(0.72, maxStageH / C.stageH) or 1.0
  local stageScale = modalScale * fitScale
  local cx = viewW * 0.5
  local cy = viewH * 0.5

  local function toScreenRect(lx, ly, lw, lh)
    return cx + lx * stageScale, cy + ly * stageScale, lw * stageScale, lh * stageScale
  end

  lg.push()
  lg.translate(cx, cy)
  lg.scale(stageScale, stageScale)

  local curY = -C.stageH * 0.5

  -- 2) Monument stage: soft radial-faded conic god-rays + rising motes + distinct 3-tier chest
  local monCY = curY + C.relicH * 0.5
  drawGodRaysAndMotes(0, monCY, state.tier, th, C.S * (C.isMobile and 0.86 or 1.0), state.opened, state.openAnim or 0, t, modalAlpha)
  drawChestMonument(0, monCY + (C.isMobile and 8 or 10), state.tier, th, C.S * (C.isMobile and 0.88 or 1.05), state.opened, state.openAnim or 0, t, modalAlpha)
  curY = curY + C.relicH + C.gap

  -- 3) Header (Eyebrow + Monumental Title + Safe Wrapped Subtitle + Transmute Badge + Slot Pips)
  drawEyebrow(theme.utf8Upper(i18n.t(th.eyebrowKey)), curY, min(viewW - 24, floor(560 * C.S)), fonts.eye, th.accent, modalAlpha)
  curY = curY + fonts.eye:getHeight() + 3

  for li = 1, #C.titleLines do
    theme.drawShadowedText(C.titleLines[li], -C.stageW * 0.65, curY + (li - 1) * C.titleLineH, C.stageW * 1.30, fonts.title, { 1, 1, 1, modalAlpha }, "center", {
      tracking = C.isMobile and 1.4 or (2.5 * C.S),
      dropShadow = { dx = 2, dy = 3, alpha = 0.90 },
      glow = { color = th.accent, radius = 3.0, alpha = 0.36, passes = 4 },
    })
  end
  curY = curY + #C.titleLines * C.titleLineH + 3

  lg.setFont(fonts.sub)
  lg.setColor(COL_SLATE[1], COL_SLATE[2], COL_SLATE[3], 0.92 * modalAlpha)
  for li = 1, #C.subLines do
    lg.printf(C.subLines[li], -C.subMaxW * 0.5, curY + (li - 1) * C.subLineH, C.subMaxW, "center")
  end
  curY = curY + #C.subLines * C.subLineH

  if C.txH > 0 then
    curY = curY + 5
    local txLbl = theme.utf8Upper(i18n.t("match.chest.transmute"))
    local txW = min(C.stageW, theme.measureTrackedText(txLbl, fonts.txTag, 1.0) + 28)
    buildChamfer(_cham, -txW * 0.5, curY, txW, C.txH, 5)
    lg.setColor(255 / 255, 209 / 255, 102 / 255, 0.16 * modalAlpha)
    lg.polygon("fill", _cham)
    lg.setColor(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 0.72 * modalAlpha)
    lg.polygon("line", _cham)
    drawDiamond(-txW * 0.5 + 11, curY + C.txH * 0.5, 2.8, COL_GOLD, modalAlpha)
    theme.drawTrackedText(txLbl, -txW * 0.5 + 18, curY + (C.txH - fonts.txTag:getHeight()) * 0.5 + 0.5, nil, fonts.txTag, { COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], modalAlpha }, "left", 1.0)
    curY = curY + C.txH
  end

  if C.pipsH > 0 then
    curY = curY + 6
    drawSlotPips(curY + C.pipsH * 0.5, C.cards, state.revealedCount, modalAlpha)
    curY = curY + C.pipsH
  end
  curY = curY + C.gap + 4

  -- 4) Reward Cards (Passive — zero misleading click-hover lift!)
  local revealTimes = state.revealTimes or {}
  lg.push()
  lg.translate(0, curY)
  for idx = 1, state.revealedCount do
    local c = C.cards[idx]
    if c then
      local revealAt = revealTimes[idx] or (t - 1.0)
      local revP = modalWidgets.easeOutCubic(min(1, max(0, (t - revealAt) / 0.32)))
      drawRewardCard(c, revP, C.isMobile, fonts, modalAlpha)
    end
  end
  lg.pop()
  curY = curY + C.rewardsTotalH + C.gap + 4

  -- 5) 2-State Chamfered CTA Button
  local btnLeft = -C.btnW * 0.5
  local sbX, sbY, sbW, sbH = toScreenRect(btnLeft, curY, C.btnW, C.btnH)
  local hit = widgets.registerRect("chest_claim_btn", sbX, sbY, sbW, sbH, function()
    if not state.closing then
      M.fastForwardOrClaim(world, audioMod, cam)
    end
  end)
  drawCtaButton(btnLeft, curY, C.btnW, C.btnH, th, state.allRevealed == true, C.isMobile, fonts, t, hit.hovered, modalAlpha)
  curY = curY + C.btnH + 6

  -- 6) Subtle clarity note: all relics are granted automatically
  lg.setFont(fonts.note)
  lg.setColor(COL_MUTED[1], COL_MUTED[2], COL_MUTED[3], 0.72 * modalAlpha)
  lg.printf(i18n.t("match.chest.allGranted"), -C.stageW * 0.5, curY, C.stageW, "center")

  lg.pop()
  lg.setColor(1, 1, 1, 1)
end

return M
