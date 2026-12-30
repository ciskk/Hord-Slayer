-- Preloaded static SFX voice pool (75 WAVs) + throttling + OpenAL lowpass filter modes.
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

-- Windows audio output hot-switch watcher (LuaJIT FFI + OpenAL Soft ALC_SOFT_reopen_device + winmm)
-- Zero background threads: ultra-fast (~0.08ms) main-thread polling every 0.5s + immediate check on focus regain.
local OUTPUT_POLL_INTERVAL = 0.5
local FALLBACK_POLL_INTERVAL = 2.0
local RETRY_COOLDOWN_OK = 0.35
local RETRY_COOLDOWN_FAIL = 0.75

local watcher = {
  initialized = false,
  enabled = false,
  ffi = nil,
  openal = nil,
  winmm = nil,
  reopenFn = nil,
  lastEndpointKey = nil,
  lastDefaultName = nil,
  pollTimer = 0,
  fallbackTimer = 0,
  retryCooldown = 0,
  switchCount = 0,
  waveMapperPtr = nil,
  devIdBuf = nil,
  flagsBuf = nil,
  sizeBuf = nil,
  connBuf = nil,
  endpointBuf = nil,
}

local ALC_CONNECTED = 0x313
local ALC_DEFAULT_ALL_DEVICES_SPECIFIER = 0x1012
local ALC_ALL_DEVICES_SPECIFIER = 0x1013
local DRVM_MAPPER_PREFERRED_GET = 0x2015
local DRV_QUERYFUNCTIONINSTANCEID = 0x0811
local DRV_QUERYFUNCTIONINSTANCEIDSIZE = 0x0812

local function queryWindowsDefaultEndpointKey()
  if not watcher.enabled or not watcher.winmm then return nil end
  local ffi = watcher.ffi
  local winmm = watcher.winmm
  watcher.devIdBuf[0] = 0
  watcher.flagsBuf[0] = 0
  local r0 = winmm.waveOutMessage(
    watcher.waveMapperPtr,
    DRVM_MAPPER_PREFERRED_GET,
    ffi.cast("uintptr_t", watcher.devIdBuf),
    ffi.cast("uintptr_t", watcher.flagsBuf)
  )
  local devId = watcher.devIdBuf[0]
  if r0 ~= 0 or devId == 0xFFFFFFFF then
    return nil
  end
  local devPtr = ffi.cast("void*", ffi.cast("uintptr_t", devId))
  watcher.sizeBuf[0] = 0
  local r1 = winmm.waveOutMessage(
    devPtr,
    DRV_QUERYFUNCTIONINSTANCEIDSIZE,
    ffi.cast("uintptr_t", watcher.sizeBuf),
    0
  )
  local byteSize = tonumber(watcher.sizeBuf[0]) or 0
  if r1 ~= 0 or byteSize <= 2 or byteSize > 4096 then
    return nil
  end
  local buf = watcher.endpointBuf
  if not buf then return nil end
  local r2 = winmm.waveOutMessage(
    devPtr,
    DRV_QUERYFUNCTIONINSTANCEID,
    ffi.cast("uintptr_t", buf),
    byteSize
  )
  if r2 ~= 0 then
    return nil
  end
  return ffi.string(buf, byteSize)
end

local function getOpenAlDefaultName(refresh)
  if not watcher.enabled or not watcher.openal then return nil end
  if refresh then
    watcher.openal.alcGetString(nil, ALC_ALL_DEVICES_SPECIFIER)
  end
  local p = watcher.openal.alcGetString(nil, ALC_DEFAULT_ALL_DEVICES_SPECIFIER)
  if p == nil then return nil end
  return watcher.ffi.string(p)
end

local function getOpenAlActiveName()
  if not watcher.enabled or not watcher.openal then return nil end
  local ctx = watcher.openal.alcGetCurrentContext()
  if ctx == nil then return nil end
  local dev = watcher.openal.alcGetContextsDevice(ctx)
  if dev == nil then return nil end
  local p = watcher.openal.alcGetString(dev, ALC_ALL_DEVICES_SPECIFIER)
  if p == nil then return nil end
  return watcher.ffi.string(p)
end

local function initOutputWatcher()
  if watcher.initialized then return end
  watcher.initialized = true
  if not love.system or love.system.getOS() ~= "Windows" then return end

  local okLoad, ffi = pcall(require, "ffi")
  if not okLoad or not ffi then return end

  local okDef = pcall(ffi.cdef, [[
    typedef struct HS_ALCdevice HS_ALCdevice;
    typedef struct HS_ALCcontext HS_ALCcontext;
    typedef signed char HS_ALCboolean;
    typedef int HS_ALCint;
    typedef int HS_ALCenum;

    HS_ALCcontext* alcGetCurrentContext(void);
    HS_ALCdevice*  alcGetContextsDevice(HS_ALCcontext* context);
    HS_ALCboolean  alcIsExtensionPresent(HS_ALCdevice* device, const char* extname);
    void*          alcGetProcAddress(HS_ALCdevice* device, const char* funcname);
    const char*    alcGetString(HS_ALCdevice* device, HS_ALCenum param);
    void           alcGetIntegerv(HS_ALCdevice* device, HS_ALCenum param, int size, HS_ALCint* values);

    typedef HS_ALCboolean (*HS_PFN_alcReopenDeviceSOFT)(HS_ALCdevice* device, const char* deviceName, const HS_ALCint* attribs);

    unsigned int waveOutMessage(void* hwo, unsigned int uMsg, uintptr_t dw1, uintptr_t dw2);
  ]])
  if not okDef then return end

  local okAl, openal = pcall(ffi.load, "OpenAL32")
  if not okAl or not openal then return end

  local ctx = openal.alcGetCurrentContext()
  if ctx == nil then return end
  local dev = openal.alcGetContextsDevice(ctx)
  if dev == nil then return end

  if openal.alcIsExtensionPresent(dev, "ALC_SOFT_reopen_device") == 0 then
    return
  end
  local proc = openal.alcGetProcAddress(dev, "alcReopenDeviceSOFT")
  if proc == nil then return end

  local okWinmm, winmm = pcall(ffi.load, "winmm")

  watcher.ffi = ffi
  watcher.openal = openal
  watcher.winmm = (okWinmm and winmm) or nil
  watcher.reopenFn = ffi.cast("HS_PFN_alcReopenDeviceSOFT", proc)
  watcher.waveMapperPtr = ffi.cast("void*", ffi.cast("uintptr_t", 0xFFFFFFFF))
  watcher.devIdBuf = ffi.new("unsigned long[1]")
  watcher.flagsBuf = ffi.new("unsigned long[1]")
  watcher.sizeBuf = ffi.new("unsigned long[1]")
  watcher.connBuf = ffi.new("HS_ALCint[1]")
  watcher.endpointBuf = ffi.new("uint8_t[4096]")
  watcher.enabled = true

  watcher.lastEndpointKey = queryWindowsDefaultEndpointKey()
  watcher.lastDefaultName = getOpenAlDefaultName(false)
end

local function reopenDefaultOutputDevice()
  if not watcher.enabled or not watcher.openal or not watcher.reopenFn then return false end
  local openal = watcher.openal
  local ctx = openal.alcGetCurrentContext()
  if ctx == nil then return false end
  local dev = openal.alcGetContextsDevice(ctx)
  if dev == nil then return false end

  -- Refresh OpenAL Soft's WASAPI endpoint list before reopening.
  openal.alcGetString(nil, ALC_ALL_DEVICES_SPECIFIER)

  local ok = (watcher.reopenFn(dev, nil, nil) ~= 0)
  if not ok then
    local defPtr = openal.alcGetString(nil, ALC_DEFAULT_ALL_DEVICES_SPECIFIER)
    if defPtr ~= nil then
      ok = (watcher.reopenFn(dev, defPtr, nil) ~= 0)
    end
  end

  if ok then
    watcher.switchCount = watcher.switchCount + 1
    pcall(love.audio.setVolume, muted and 0 or masterVolume)
    srcFilterCache = {}
    if filterMode ~= "normal" then
      for _, pool in pairs(pools) do
        for _, src in ipairs(pool.voices) do
          applyFilterToVoice(src, filterMode)
        end
      end
    end
  end
  return ok
end

function audio.checkOutputDevice(force)
  if not watcher.enabled then return false end
  if watcher.retryCooldown > 0 then return false end

  local openal = watcher.openal
  local ctx = openal.alcGetCurrentContext()
  if ctx == nil then return false end
  local dev = openal.alcGetContextsDevice(ctx)
  if dev == nil then return false end

  local epKey = queryWindowsDefaultEndpointKey()
  watcher.connBuf[0] = 1
  openal.alcGetIntegerv(dev, ALC_CONNECTED, 1, watcher.connBuf)
  local disconnected = (watcher.connBuf[0] == 0)

  local shouldSwitch = false
  local newDefaultName = watcher.lastDefaultName

  if epKey ~= nil then
    if epKey ~= watcher.lastEndpointKey then
      shouldSwitch = true
    elseif disconnected then
      shouldSwitch = true
    end
  elseif watcher.lastEndpointKey == nil then
    -- Fallback when winmm endpoint query is unavailable: compare OpenAL default name
    -- on explicit focus check or every FALLBACK_POLL_INTERVAL seconds.
    if force or watcher.fallbackTimer >= FALLBACK_POLL_INTERVAL then
      watcher.fallbackTimer = 0
      newDefaultName = getOpenAlDefaultName(true)
      if disconnected or (newDefaultName ~= nil and newDefaultName ~= watcher.lastDefaultName) then
        shouldSwitch = true
      end
    end
  elseif disconnected then
    shouldSwitch = true
  end

  if not shouldSwitch then return false end

  local ok = reopenDefaultOutputDevice()
  if ok then
    watcher.lastEndpointKey = epKey
    watcher.lastDefaultName = getOpenAlDefaultName(false) or newDefaultName
    watcher.retryCooldown = RETRY_COOLDOWN_OK
  else
    -- Keep lastEndpointKey unchanged so transient Windows/Bluetooth handoffs retry automatically.
    watcher.retryCooldown = RETRY_COOLDOWN_FAIL
  end
  return ok
end

function audio.getOutputWatcherStatus()
  return {
    enabled = watcher.enabled,
    activeDeviceName = getOpenAlActiveName(),
    defaultDeviceName = getOpenAlDefaultName(false),
    hasEndpointKey = watcher.lastEndpointKey ~= nil,
    switchCount = watcher.switchCount,
  }
end

local NO_JITTER_SFX = {
  gem = true, card_hover = true, card_select = true, click = true,
  chest_fanfare = true, chest_rare = true, evolution = true, victory = true,
  stasis_enter = true, stasis_exit = true, chest = true,
  altar_stone_thud = true
}

local function shouldJitter(key)
  if NO_JITTER_SFX[key] then return false end
  if type(key) == "string" and (key:sub(1, 6) == "altar_" or key:sub(1, 4) == "gem_" or key:sub(1, 5) == "vamp_" or key:sub(1, 11) == "worm_death_" or key:sub(1, 9) == "monolith_") then
    return false
  end
  return true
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

  pcall(initOutputWatcher)
end

function audio.getLoadedCount()
  return loadedCount
end

function audio.hasSfx(key)
  return key ~= nil and pools[key] ~= nil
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
  local dt = dtSec or 0
  if vacuumTimer > 0 then
    vacuumTimer = vacuumTimer - dt
    if vacuumTimer <= 0 then
      vacuumTimer = 0
      if filterMode == "vacuum" then
        audio.setFilterMode("normal")
      end
    end
  end

  if watcher.enabled then
    if watcher.retryCooldown > 0 then
      watcher.retryCooldown = math.max(0, watcher.retryCooldown - dt)
    end
    watcher.fallbackTimer = watcher.fallbackTimer + dt
    watcher.pollTimer = watcher.pollTimer + dt
    if watcher.pollTimer >= OUTPUT_POLL_INTERVAL then
      watcher.pollTimer = 0
      pcall(audio.checkOutputDevice, false)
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
  local basePitch = tonumber(opts.pitch) or 1.0
  if opts.noJitter or not shouldJitter(resolvedKey) then
    src:setPitch(basePitch)
  else
    src:setPitch(basePitch * (0.93 + love.math.random() * 0.14))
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
