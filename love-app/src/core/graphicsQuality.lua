-- Graphics Quality & Resolution Presets
-- Two independent axes:
--   1. Resolution ("performance" | "native" | "high") — controls DPR / screen supersampling.
--   2. Visual Quality ("low" | "medium" | "high") — controls blood puddles, shadows, lighting, bloom & VFX caps.

local M = {}

local RESOLUTION_MODES = {
  performance = { chunkDpiBase = 1.0 },
  native = { chunkDpiBase = 1.5 },
  high = { chunkDpiBase = 2.0 },
}

local VISUAL_PRESETS = {
  low = {
    chunkDpiCap = 1.0,
    cacheLimit = 48,
    maxParticles = 55,
    maxDamageTexts = 20,
    maxDyingAnims = 10,
    maxTelegraphs = 3,
    ambientEmbers = 0,
    enableMobShadows = false,
    enableStructureShadows = false,
    shadowMode = "none",
    enableBloodPuddles = false,
    enableGroundCracks = false,
    enableDeathResidue = false,
    enableSurfaceDetails = false,
    enableSimpleEffects = true,
    enableStasisBlur = false,
    enableGodRays = false,
    enableDynamicLighting = false,
    enableBloom = false,
    enableAbyssExtras = false,
    enableCrossfade = false,
    enableStatusSparks = false,
  },
  medium = {
    chunkDpiCap = 2.0,
    cacheLimit = 128,
    maxParticles = 250,
    maxDamageTexts = 45,
    maxDyingAnims = 48,
    maxTelegraphs = 6,
    ambientEmbers = 24,
    enableMobShadows = true,
    enableStructureShadows = true,
    shadowMode = "ellipse",
    enableBloodPuddles = true,
    enableGroundCracks = true,
    enableDeathResidue = true,
    enableSurfaceDetails = true,
    enableSimpleEffects = false,
    enableStasisBlur = true,
    enableGodRays = false,
    enableDynamicLighting = false,
    enableBloom = false,
    enableAbyssExtras = true,
    enableCrossfade = true,
    enableStatusSparks = true,
  },
  high = {
    chunkDpiCap = 2.0,
    cacheLimit = 128,
    maxParticles = 250,
    maxDamageTexts = 45,
    maxDyingAnims = 48,
    maxTelegraphs = 6,
    ambientEmbers = 24,
    enableMobShadows = true,
    enableStructureShadows = true,
    shadowMode = "silhouette",
    enableBloodPuddles = true,
    enableGroundCracks = true,
    enableDeathResidue = true,
    enableSurfaceDetails = true,
    enableSimpleEffects = false,
    enableStasisBlur = true,
    enableGodRays = true,
    enableDynamicLighting = true,
    enableBloom = true,
    enableAbyssExtras = true,
    enableCrossfade = true,
    enableStatusSparks = true,
  },
}

local currentResolution = "native"
local currentVisual = "medium"
local currentVisualCfg = VISUAL_PRESETS.medium
local onChangeCb = nil

function M.setOnChange(fn)
  onChangeCb = fn
end

function M.setResolution(mode)
  local prev = currentResolution
  if RESOLUTION_MODES[mode] then
    currentResolution = mode
  else
    currentResolution = "native"
  end
  if currentResolution ~= prev and onChangeCb then
    onChangeCb("resolution", currentResolution, prev)
  end
  return currentResolution
end

function M.getResolution()
  return currentResolution
end

-- Backward-compatible aliases (resolution axis only)
function M.set(mode)
  return M.setResolution(mode)
end

function M.get()
  return M.getResolution()
end

function M.setVisualQuality(mode)
  local prev = currentVisual
  if VISUAL_PRESETS[mode] then
    currentVisual = mode
    currentVisualCfg = VISUAL_PRESETS[mode]
  else
    currentVisual = "medium"
    currentVisualCfg = VISUAL_PRESETS.medium
  end
  if currentVisual ~= prev and onChangeCb then
    onChangeCb("visual", currentVisual, prev)
  end
  return currentVisualCfg
end

function M.getVisualQuality()
  return currentVisual
end

function M.visual()
  return currentVisualCfg
end

function M.config()
  return currentVisualCfg
end

function M.isLowQuality()
  return currentVisual == "low"
end

function M.isMediumQuality()
  return currentVisual == "medium"
end

function M.isHighQuality()
  return currentVisual == "high"
end

function M.isPerformance()
  return currentVisual == "low"
end

function M.getChunkDpi()
  local resCfg = RESOLUTION_MODES[currentResolution] or RESOLUTION_MODES.native
  return math.min(resCfg.chunkDpiBase, currentVisualCfg.chunkDpiCap)
end

function M.getMaxParticles()
  return currentVisualCfg.maxParticles
end

function M.getMaxDamageTexts()
  return currentVisualCfg.maxDamageTexts
end

function M.getMaxDying()
  return currentVisualCfg.maxDyingAnims
end

function M.getShadowMode()
  return currentVisualCfg.shadowMode
end

function M.isMobShadowsEnabled()
  return currentVisualCfg.enableMobShadows
end

function M.isStructureShadowsEnabled()
  return currentVisualCfg.enableStructureShadows
end

function M.isBloodPuddlesEnabled()
  return currentVisualCfg.enableBloodPuddles
end

function M.isGroundCracksEnabled()
  return currentVisualCfg.enableGroundCracks
end

function M.isDeathResidueEnabled()
  return currentVisualCfg.enableDeathResidue
end

function M.isSurfaceDetailsEnabled()
  return currentVisualCfg.enableSurfaceDetails
end

function M.isSimpleEffectsEnabled()
  return currentVisualCfg.enableSimpleEffects
end

function M.isStasisBlurEnabled()
  return currentVisualCfg.enableStasisBlur
end

function M.isGodRaysEnabled()
  return currentVisualCfg.enableGodRays
end

function M.isDynamicLightingEnabled()
  return currentVisualCfg.enableDynamicLighting
end

function M.isBloomEnabled()
  return currentVisualCfg.enableBloom
end

function M.resolveTargetDpr(mode, dprOverride)
  local m = mode or currentResolution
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
  local targetDpr = M.resolveTargetDpr(currentResolution, dprOverride)
  return targetDpr
end

function M.getRenderDimensions(viewW, viewH, dprOverride)
  local w = math.max(1, math.floor((viewW or 1280) + 0.5))
  local h = math.max(1, math.floor((viewH or 720) + 0.5))
  local targetDpr, nativeDpr = M.resolveTargetDpr(currentResolution, dprOverride)
  local rw = math.max(1, math.floor(w * targetDpr + 0.5))
  local rh = math.max(1, math.floor(h * targetDpr + 0.5))
  return rw, rh, targetDpr, nativeDpr
end

return M
