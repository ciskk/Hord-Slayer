-- Live Upgrade Card Delta Presentation (ports src/i18n/upgradePresentation.js)
-- Runs playerMod.applyUpgradeEffect on an isolated copy of player state to compute before -> after stats.

local i18n = require("src.core.i18n")
local playerMod = require("src.entities.player")

local M = {}

local abs = math.abs
local floor = math.floor

local function roundNum(val)
  if type(val) ~= "number" or val ~= val then return "0" end
  local rounded = floor(val * 100 + 0.5) / 100
  if abs(rounded) < 0.005 then rounded = 0 end
  return i18n.formatNumber(rounded)
end

local function cloneForPreview(state)
  local copy = {}
  for k, v in pairs(state) do
    if k == "weapons" and type(v) == "table" then
      local wl = {}
      for i = 1, #v do
        local w = {}
        for wk, wv in pairs(v[i]) do w[wk] = wv end
        wl[i] = w
      end
      copy.weapons = wl
    elseif k == "destinyPacts" and type(v) == "table" then
      local dp = {}
      for i = 1, #v do dp[i] = v[i] end
      copy.destinyPacts = dp
    else
      copy[k] = v
    end
  end
  copy.weapons = copy.weapons or {}
  copy.destinyPacts = copy.destinyPacts or {}
  return copy
end

local function findW(state, wtype)
  for _, w in ipairs(state.weapons or {}) do
    if w.type == wtype then return w end
  end
  return nil
end

local function unitValue(val, unit)
  local s = roundNum(val)
  if unit == "seconds" then return s .. " s"
  elseif unit == "percent" then return s .. "%"
  elseif unit == "multiplier" then return s .. "×"
  end
  return s
end

function M.formatUpgradeEffect(eff)
  local key, before, after = eff.key, eff.before, eff.after
  local unit = eff.unit or ""
  local mode = eff.mode or "change"
  local valStr
  if mode == "change" then
    valStr = unitValue(before, unit) .. " → " .. unitValue(after, unit)
  elseif mode == "relative" then
    local pct = (after / before - 1) * 100
    valStr = (pct >= 0 and "+" or "−") .. roundNum(abs(pct)) .. "%"
  elseif mode == "value" then
    valStr = unitValue(after, unit)
  else -- amount
    local prefix = (after >= 0) and "+" or "−"
    valStr = prefix .. roundNum(abs(after))
  end
  local prefixW = eff.weaponType and (i18n.t("items." .. eff.weaponType .. ".badge") .. " — ") or ""
  return prefixW .. i18n.t("cards.effect." .. key) .. ": " .. valStr
end

function M.getUpgradePresentation(id, state)
  if not state then
    return { effects = {}, progress = "", summary = "" }
  end
  local nextState = cloneForPreview(state)
  playerMod.applyUpgradeEffect(id, nextState)

  local effects = {}
  local function change(key, before, after, unit, kind)
    if type(before) ~= "number" or type(after) ~= "number" then return end
    effects[#effects + 1] = { kind = kind or "bonus", key = key, before = before, after = after, unit = unit or "" }
  end
  local function relative(key, before, after, kind)
    if type(before) ~= "number" or before <= 0 then return end
    effects[#effects + 1] = { kind = kind or "bonus", key = key, before = before, after = after, mode = "relative" }
  end
  local function directValue(key, after, unit, kind)
    if type(after) ~= "number" then return end
    effects[#effects + 1] = { kind = kind or "bonus", key = key, after = after, unit = unit or "", mode = "value" }
  end
  local function wDamage(wtype)
    local b = (findW(state, wtype) or {}).damageMult or 1.0
    local a = (findW(nextState, wtype) or {}).damageMult or 1.0
    relative("weaponDamage", b, a)
  end
  local function counts(key, before, after, maxVal)
    change(key, before, after)
    return i18n.t("cards.limit", { value = roundNum(maxVal) })
  end
  local function cooldowns()
    for _, w in ipairs(state.weapons or {}) do
      local nw = findW(nextState, w.type)
      if nw then
        change("weaponCooldown", (w.cooldown or 30) / 60, (nw.cooldown or 30) / 60, "seconds")
        if #(state.weapons or {}) > 1 and #effects > 0 then
          effects[#effects].weaponType = w.type
        end
      end
    end
  end

  local progress = ""
  local isNewUnlock = false
  local levelCurrent, levelNext, levelMax = nil, nil, nil
  if id == "axe_speed" then
    relative("rotation", state.axeSpinSpeed or 0.085, nextState.axeSpinSpeed or 0.085)
    relative("weaponDamage", state.axeDamageMult or 1.0, nextState.axeDamageMult or 1.0)
  elseif id == "axe_extra" then
    local bLvl = state.axeCount or 0
    local aLvl = nextState.axeCount or 0
    levelCurrent, levelNext, levelMax = bLvl, aLvl, 3
    isNewUnlock = (bLvl == 0)
    if isNewUnlock then
      directValue("axes", aLvl)
      progress = i18n.t("cards.limit", { value = roundNum(3) })
    else
      progress = counts("axes", bLvl, aLvl, 3)
    end
  elseif id == "axe_radius" then
    change("radius", state.axeRadius or 56, nextState.axeRadius or 56)
    relative("weaponDamage", state.axeDamageMult or 1.0, nextState.axeDamageMult or 1.0)
    progress = i18n.t("cards.limit", { value = "120" })
  elseif id == "potion_volley" then
    local bw = (findW(state, "POTION") or {}).count or 1
    local aw = (findW(nextState, "POTION") or {}).count or 1
    levelCurrent, levelNext, levelMax = bw, aw, 4
    progress = counts("flasks", bw, aw, 4)
  elseif id == "potion_potency" then
    wDamage("POTION")
    change("poolRadius", playerMod.potionRadius(findW(state, "POTION"), state.evolvedPotion), playerMod.potionRadius(findW(nextState, "POTION"), nextState.evolvedPotion))
  elseif id == "staff_projectiles" then
    local bw = (findW(state, "STAFF") or {}).count or 1
    local aw = (findW(nextState, "STAFF") or {}).count or 1
    levelCurrent, levelNext, levelMax = bw, aw, 5
    progress = counts("spheres", bw, aw, 5)
  elseif id == "staff_pierce" then
    change("pierce", 2 + (state.staffPierceBonus or 0), 2 + (nextState.staffPierceBonus or 0))
    wDamage("STAFF")
    progress = i18n.t("cards.limit", { value = "5" })
  elseif id == "sword_extra" then
    local bw = (findW(state, "SWORD") or {}).count or 1
    local aw = (findW(nextState, "SWORD") or {}).count or 1
    levelCurrent, levelNext, levelMax = bw, aw, 5
    progress = counts("swords", bw, aw, 5)
  elseif id == "sword_speed" then
    relative("flightSpeed", playerMod.swordFlightSpeed(findW(state, "SWORD"), state.evolvedSword), playerMod.swordFlightSpeed(findW(nextState, "SWORD"), nextState.evolvedSword))
    wDamage("SWORD")
  elseif id == "hammer_crush" then
    local bc = (findW(state, "HAMMER") or {}).count or 1
    local ac = (findW(nextState, "HAMMER") or {}).count or 1
    levelCurrent, levelNext, levelMax = bc, ac, 4
    change("reach", 78 + (bc - 1) * 12, 78 + (ac - 1) * 12)
    wDamage("HAMMER")
    progress = i18n.t("cards.level", { current = bc, next = ac, max = 4 })
  elseif id == "hammer_impact" then
    wDamage("HAMMER")
  elseif id == "frost_passive" then
    change("slowChance", (state.slowChance or 0) * 100, (nextState.slowChance or 0) * 100, "percent")
    change("slowDuration", 2.5 + (state.slowDurationBonus or 0), 2.5 + (nextState.slowDurationBonus or 0), "seconds")
  elseif id == "dmg" then
    change("globalDamage", state.damage or 25, nextState.damage or 25)
  elseif id == "haste" then
    local improved = false
    for _, w in ipairs(state.weapons or {}) do
      local nw = findW(nextState, w.type)
      if nw and (nw.cooldown or 30) < (w.cooldown or 30) then improved = true; break end
    end
    if improved then
      cooldowns()
    else
      for _, w in ipairs(state.weapons or {}) do wDamage(w.type) end
    end
  elseif id == "ult_cooldown" then
    change("ultimateCooldown", (state.skillMaxCd or 420) / 60, (nextState.skillMaxCd or 420) / 60, "seconds")
  elseif id == "wings" then
    relative("movement", state.baseSpeed or 3.2, nextState.baseSpeed or 3.2)
  elseif id == "crit" then
    change("critChance", (state.critChance or 0.1) * 100, (nextState.critChance or 0.1) * 100, "percent")
    change("critDamage", state.critMult or 1.5, nextState.critMult or 1.5, "multiplier")
  elseif id == "magnet" then
    change("collection", state.magnet or 65, nextState.magnet or 65)
  elseif id == "aura" then
    local bLvl = state.auraLvl or 0
    local aLvl = nextState.auraLvl or 0
    levelCurrent, levelNext, levelMax = bLvl, aLvl, 5
    isNewUnlock = (bLvl == 0)
    if isNewUnlock then
      directValue("radius", 65 + aLvl * 18)
      directValue("pulseDamage", (state.damage or 25) * 0.45 * aLvl)
    else
      change("radius", 65 + bLvl * 18, 65 + aLvl * 18)
      change("pulseDamage", (state.damage or 25) * 0.45 * bLvl, (state.damage or 25) * 0.45 * aLvl)
    end
    progress = i18n.t("cards.level", { current = bLvl, next = aLvl, max = 5 })
  elseif id == "orbitals" then
    local bLvl = state.orbitals or 0
    local aLvl = nextState.orbitals or 0
    levelCurrent, levelNext, levelMax = bLvl, aLvl, 3
    isNewUnlock = (bLvl == 0)
    if isNewUnlock then
      directValue("bibles", aLvl)
      progress = i18n.t("cards.limit", { value = roundNum(3) })
    else
      progress = counts("bibles", bLvl, aLvl, 3)
    end
  elseif id == "armor" or id == "destiny_titan" then
    change("maxHealth", state.maxHp or 120, nextState.maxHp or 120)
    change("health", state.hp or 120, nextState.hp or 120)
    if id == "destiny_titan" then
      relative("movement", state.baseSpeed or 3.2, nextState.baseSpeed or 3.2, "penalty")
    end
  elseif id == "heal" or id == "blessing" then
    change("health", state.hp or 120, nextState.hp or 120)
    if id == "blessing" then
      effects[#effects + 1] = { kind = "bonus", key = "gold", mode = "amount", after = floor(15 * (state.goldMultiplier or 1.0) + 0.5) }
    end
  elseif id == "destiny_berserker" then
    change("globalDamage", state.damage or 25, nextState.damage or 25)
    change("maxHealth", state.maxHp or 120, nextState.maxHp or 120, "", "penalty")
  elseif id == "destiny_arcane_frenzy" then
    cooldowns()
    relative("invulnerability", state.iFramesDurationMult or 1.0, nextState.iFramesDurationMult or 0.5, "penalty")
    relative("damageTaken", state.damageTakenMultiplier or 1.0, nextState.damageTakenMultiplier or 1.25, "penalty")
  elseif id == "destiny_midas" then
    change("goldGain", state.goldMultiplier or 1.0, nextState.goldMultiplier or 2.0, "multiplier")
    change("collection", state.magnet or 65, nextState.magnet or 215)
    relative("damageTaken", state.damageTakenMultiplier or 1.0, nextState.damageTakenMultiplier or 1.30, "penalty")
  elseif id == "destiny_executioner" then
    change("critChance", (state.critChance or 0.15) * 100, (nextState.critChance or 0.50) * 100, "percent")
    change("critDamage", state.critMult or 1.5, nextState.critMult or 2.2, "multiplier")
    relative("nonCritDamage", state.nonCritDamageMult or 1.0, nextState.nonCritDamageMult or 0.60, "penalty")
  elseif id == "destiny_spectral" then
    relative("movement", state.baseSpeed or 3.2, nextState.baseSpeed or 3.2)
    relative("itemHealing", state.healingMultiplier or 1.0, nextState.healingMultiplier or 0.40, "penalty")
  elseif id == "destiny_temporal_rift" then
    change("ultimateCooldown", (state.skillMaxCd or 420) / 60, (nextState.skillMaxCd or 252) / 60, "seconds")
    change("globalDamage", state.damage or 25, nextState.damage or 25, "", "penalty")
  end

  local lines = {}
  for _, eff in ipairs(effects) do
    eff.text = M.formatUpgradeEffect(eff)
    lines[#lines + 1] = eff.text
  end
  return {
    effects = effects,
    progress = progress,
    summary = table.concat(lines, "\n"),
    isNewUnlock = isNewUnlock,
    levelCurrent = levelCurrent,
    levelNext = levelNext,
    levelMax = levelMax,
  }
end

return M
