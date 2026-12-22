-- Preloaded static SFX voice pool (71 WAVs) + throttling + OpenAL lowpass filter modes.
local json = require("src.core.json")

local audio = {}

local FREQUENT_SFX = {
  hit = true, crit = true, kill = true, shoot = true,
  blade_hit = true, fire_hit = true, hammer_hit = true, axe_cleave = true,
  gem_0 = true, gem_1 = true, gem_2 = true, gem_3 = true,
  gem_4 = true, gem_5 = true, gem_6 = true, gem_7 = true
}

local FILTER_PARAMS = {
  normal = nil,
  stasis = { type = "lowpass", volume = 1.0, highgain = 0.08 },
  death  = { type = "lowpass", volume = 1.0, highgain = 0.02 },
  vacuum = { type = "lowpass", volume = 1.0, highgain = 0.05 }
}

local pools = {}
local cooldowns = {}
local lastPlayTime = {}
local loadedCount = 0
local masterVolume = 1.0
local muted = false
local filterMode = "normal"
local vacuumTimer = 0
local gemStreak = 0
local lastGemTime = -10
local srcFilterCache = {}

local NO_JITTER_SFX = {
  gem = true, card_hover = true, card_select = true, click = true,
  chest_fanfare = true, chest_rare = true, evolution = true, victory = true,
  stasis_enter = true, stasis_exit = true, chest = true,
  altar_stone_thud = true
}

local function shouldJitter(key)
  if NO_JITTER_SFX[key] then return false end
  if type(key) == "string" and (key:sub(1, 6) == "altar_" or key:sub(1, 4) == "gem_") then
    return false
  end
  return true
end

local function applyFilterToVoice(src, mode)
  if srcFilterCache[src] == mode then return end
  srcFilterCache[src] = mode
  local spec = FILTER_PARAMS[mode]
  if spec then
    pcall(src.setFilter, src, spec)
  else
    pcall(src.setFilter, src)
  end
end

function audio.init()
  pools = {}
  loadedCount = 0
  srcFilterCache = {}

  local rawCd = love.filesystem.read("assets/data/sfx_cooldowns.json")
  if rawCd then
    local parsed = json.decode(rawCd)
    cooldowns = parsed.cooldowns or {}
  end

  local files = love.filesystem.getDirectoryItems("assets/audio/sfx")
  table.sort(files)
  for _, fname in ipairs(files) do
    local key = fname:match("^(.+)%.wav$")
    if key then
      local okData, sdata = pcall(love.sound.newSoundData, "assets/audio/sfx/" .. fname)
      if okData and sdata then
        local voiceCount = FREQUENT_SFX[key] and 4 or 2
        local voices = {}
        for i = 1, voiceCount do
          local okSrc, src = pcall(love.audio.newSource, sdata, "static")
          if okSrc and src then
            src:setVolume(masterVolume)
            voices[#voices + 1] = src
          end
        end
        if #voices > 0 then
          pools[key] = { voices = voices, cursor = 1 }
          loadedCount = loadedCount + 1
        end
      end
    end
  end
end

function audio.getLoadedCount()
  return loadedCount
end

function audio.setVolume(vol)
  masterVolume = math.max(0, math.min(1, tonumber(vol) or 1.0))
  love.audio.setVolume(muted and 0 or masterVolume)
end

function audio.getVolume()
  return masterVolume
end

function audio.setMuted(flag)
  muted = not not flag
  love.audio.setVolume(muted and 0 or masterVolume)
end

function audio.isMuted()
  return muted
end

function audio.toggleMute()
  audio.setMuted(not muted)
  return muted
end

function audio.resetGemStreak()
  gemStreak = 0
  lastGemTime = -10
end

function audio.setFilterMode(mode)
  if mode ~= "normal" and mode ~= "stasis" and mode ~= "death" and mode ~= "vacuum" then
    mode = "normal"
  end
  if filterMode == mode then return end
  filterMode = mode
  for _, pool in pairs(pools) do
    for _, src in ipairs(pool.voices) do
      applyFilterToVoice(src, mode)
    end
  end
end

function audio.getFilterMode()
  return filterMode
end

function audio.triggerVacuum(durationSec)
  vacuumTimer = durationSec or 0.08
  audio.setFilterMode("vacuum")
end

function audio.update(dtSec)
  if vacuumTimer > 0 then
    vacuumTimer = vacuumTimer - dtSec
    if vacuumTimer <= 0 then
      vacuumTimer = 0
      if filterMode == "vacuum" then
        audio.setFilterMode("normal")
      end
    end
  end
end

function audio.play(key, volumeMult, opts)
  if muted or masterVolume <= 0 then return false end
  opts = opts or {}

  local resolvedLookup = (key == "click") and "card_hover" or key
  local nowMs = love.timer.getTime() * 1000
  local cd = cooldowns[resolvedLookup]
  if cd and cd > 0 then
    local prev = lastPlayTime[resolvedLookup] or -1e9
    if (nowMs - prev) < cd then
      return false
    end
    lastPlayTime[resolvedLookup] = nowMs
  end

  local resolvedKey = resolvedLookup
  if resolvedLookup == "gem" then
    local nowSec = love.timer.getTime()
    if (nowSec - lastGemTime) < 0.75 then
      gemStreak = math.min(7, gemStreak + 1)
    else
      gemStreak = 0
    end
    lastGemTime = nowSec
    resolvedKey = "gem_" .. gemStreak
  end

  local pool = pools[resolvedKey]
  if not pool then return false end

  local idx = pool.cursor
  pool.cursor = (idx % #pool.voices) + 1
  local src = pool.voices[idx]

  src:stop()
  src:setVolume(math.max(0, math.min(1, volumeMult or 1.0)))
  if opts.noJitter or not shouldJitter(resolvedKey) then
    src:setPitch(1.0)
  else
    src:setPitch(0.93 + love.math.random() * 0.14)
  end
  applyFilterToVoice(src, filterMode)
  src:play()
  return true
end

function audio.playAltarDissolve(heroKey)
  local k = tostring(heroKey or "knight"):lower()
  if k == "berserker" then k = "barbarian" end
  return audio.play("altar_dissolve_" .. k, 0.9, { noJitter = true })
end

function audio.playAltarMaterialize(heroKey)
  local k = tostring(heroKey or "knight"):lower()
  if k == "berserker" then k = "barbarian" end
  return audio.play("altar_materialize_" .. k, 0.95, { noJitter = true })
end

return audio
