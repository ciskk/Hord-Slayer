-- Graphics Quality Presets ("native" | "high" | "performance")
-- Controls offscreen canvas DPI scaling, particle caps, shadows, god-rays & abyss decorative layers.

local M = {}

local PRESETS = {
  native = {
    chunkDpi = 1.5,
    cacheLimit = 128,
    maxParticles = 250,
    maxDamageTexts = 45,
    maxDyingAnims = 48,
    maxTelegraphs = 6,
    ambientEmbers = 24,
    enableMobShadows = true,
    enableGodRays = true,
    enableAbyssExtras = true,
    enableCrossfade = true,
    enableStatusSparks = true,
  },
  high = {
    chunkDpi = 2.0,
    cacheLimit = 128,
    maxParticles = 250,
    maxDamageTexts = 45,
    maxDyingAnims = 48,
    maxTelegraphs = 6,
    ambientEmbers = 24,
    enableMobShadows = true,
    enableGodRays = true,
    enableAbyssExtras = true,
    enableCrossfade = true,
    enableStatusSparks = true,
  },
  performance = {
    chunkDpi = 1,
    cacheLimit = 48,
    maxParticles = 55,
    maxDamageTexts = 18,
    maxDyingAnims = 14,
    maxTelegraphs = 3,
    ambientEmbers = 0,
    enableMobShadows = false,
    enableGodRays = false,
    enableAbyssExtras = false,
    enableCrossfade = false,
    enableStatusSparks = false,
  },
}

local currentMode = "native"
local currentCfg = PRESETS.native
local onChangeCb = nil

function M.setOnChange(fn)
  onChangeCb = fn
end

function M.set(mode)
  local prev = currentMode
  if PRESETS[mode] then
    currentMode = mode
    currentCfg = PRESETS[mode]
  else
    currentMode = "native"
    currentCfg = PRESETS.native
  end
  if currentMode ~= prev and onChangeCb then
    onChangeCb(currentMode, prev)
  end
  return currentCfg
end

function M.get()
  return currentMode
end

function M.config()
  return currentCfg
end

function M.isPerformance()
  return currentMode == "performance"
end

function M.getChunkDpi()
  return currentCfg.chunkDpi
end

function M.getMaxParticles()
  return currentCfg.maxParticles
end

function M.getMaxDamageTexts()
  return currentCfg.maxDamageTexts
end

function M.getMaxDying()
  return currentCfg.maxDyingAnims
end

function M.isGodRaysEnabled()
  return currentCfg.enableGodRays
end

function M.resolveTargetDpr(mode, dprOverride)
  local m = mode or currentMode
  local nativeDpr = 1.0
  if dprOverride ~= nil then
    nativeDpr = math.max(1.0, dprOverride)
  elseif love and love.window and love.window.getDPIScale then
    nativeDpr = math.max(1.0, love.window.getDPIScale() or 1.0)
  end
  local isMobile = (love and love._os == "Android") or false
  local targetDpr = nativeDpr
  if m == "performance" then
    if isMobile then
      targetDpr = math.min(nativeDpr, 1.0)
    else
      targetDpr = math.floor(nativeDpr * 0.80 * 100 + 0.5) / 100
    end
  elseif m == "high" then
    if isMobile then
      targetDpr = math.min(nativeDpr, 2.0)
    else
      targetDpr = math.min(2.0, math.floor(nativeDpr * 1.25 * 100 + 0.5) / 100)
    end
  end
  return targetDpr, nativeDpr
end

function M.getScaleFactor(dprOverride)
  local targetDpr = M.resolveTargetDpr(currentMode, dprOverride)
  return targetDpr
end

function M.getRenderDimensions(viewW, viewH, dprOverride)
  local w = math.max(1, math.floor((viewW or 1280) + 0.5))
  local h = math.max(1, math.floor((viewH or 720) + 0.5))
  local targetDpr, nativeDpr = M.resolveTargetDpr(currentMode, dprOverride)
  local rw = math.max(1, math.floor(w * targetDpr + 0.5))
  local rh = math.max(1, math.floor(h * targetDpr + 0.5))
  return rw, rh, targetDpr, nativeDpr
end

return M
