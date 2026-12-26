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

-- Self-contained Phase 7 matrix certification test (avoids adding LuaJIT upvalues to main.lua)
function M.runPhase7CertificationTest(worldPipeline, postfx, shadowSystem, lightingSystem, cinematicFx)
  local lg = love.graphics
  local vg = require("src.render.vg")
  local environment = require("src.render.environment")
  local worldMod = require("src.state.world")
  local playerMod = require("src.entities.player")

  local prevRes = M.getResolution()
  local prevVis = M.getVisualQuality()
  local prevC = lg.getCanvas()
  local testC = nil

  local ok, err = pcall(function()
    -- 1. Total independence of Resolution x Visual Quality axes
    local resModes = { "performance", "native", "high" }
    local visModes = { "low", "medium", "high" }
    for _, vm in ipairs(visModes) do
      M.setVisualQuality(vm)
      for _, rm in ipairs(resModes) do
        M.setResolution(rm)
        assert(M.getVisualQuality() == vm, "setResolution mutated visualQuality: expected " .. vm .. " got " .. tostring(M.getVisualQuality()))
      end
    end
    for _, rm in ipairs(resModes) do
      M.setResolution(rm)
      for _, vm in ipairs(visModes) do
        M.setVisualQuality(vm)
        assert(M.getResolution() == rm, "setVisualQuality mutated resolution: expected " .. rm .. " got " .. tostring(M.getResolution()))
      end
    end

    -- 2. Exact semantic flags for Low / Medium / High
    M.setVisualQuality("low")
    assert(M.getShadowMode() == "none", "low shadowMode must be none")
    assert(M.isBloodPuddlesEnabled() == false, "low blood puddles must be false")
    assert(M.isMobShadowsEnabled() == false, "low mob shadows must be false")
    assert(M.isStructureShadowsEnabled() == false, "low structure shadows must be false")
    assert(M.isGroundCracksEnabled() == false, "low ground cracks must be false")
    assert(M.isDeathResidueEnabled() == false, "low death residue must be false")
    assert(M.isSurfaceDetailsEnabled() == false, "low surface details must be false")
    assert(M.isStasisBlurEnabled() == false, "low stasis blur must be false")
    assert(M.isDynamicLightingEnabled() == false, "low dynamic lighting must be false")
    assert(M.isBloomEnabled() == false, "low bloom must be false")
    assert(M.isGodRaysEnabled() == false, "low god rays must be false")

    M.setVisualQuality("medium")
    assert(M.getShadowMode() == "ellipse", "medium shadowMode must be ellipse")
    assert(M.isBloodPuddlesEnabled() == true, "medium blood puddles must be true")
    assert(M.isStasisBlurEnabled() == true, "medium stasis blur must be true")
    assert(M.isDynamicLightingEnabled() == false, "medium dynamic lighting must be false")
    assert(M.isBloomEnabled() == false, "medium bloom must be false")
    assert(M.isGodRaysEnabled() == false, "medium god rays must be false")

    M.setVisualQuality("high")
    assert(M.getShadowMode() == "silhouette", "high shadowMode must be silhouette")
    assert(M.isBloodPuddlesEnabled() == true, "high blood puddles must be true")
    assert(M.isStasisBlurEnabled() == true, "high stasis blur must be true")
    assert(M.isDynamicLightingEnabled() == true, "high dynamic lighting must be true")
    assert(M.isBloomEnabled() == true, "high bloom must be true")
    assert(M.isGodRaysEnabled() == true, "high god rays must be true")

    -- 3. Live transitions low -> medium -> high -> low -> high -> medium across all 8 biomes
    testC = lg.newCanvas(640, 360, { msaa = 0, dpiscale = 1 })
    local qCam = {
      x = -320, y = -180, viewW = 640, viewH = 360, camViewW = 640, camViewH = 360, zoom = 1.0, baseZoom = 1.0,
      cinematic = {},
      setZoom = function() end,
      getLatchedRenderOffset = function() return 320, 180 end,
      applyLatchedWorldTransform = function() lg.push(); lg.translate(320, 180) end,
      popWorldTransform = function() lg.pop() end,
    }
    playerMod.reset("KNIGHT")
    local tw = worldMod.new({ arenaTheme = "CEMETERY", sandboxMode = true })

    local function runFrame(mode, biome)
      environment.setThemeImmediate(biome)
      tw.arenaTheme = biome
      lg.setCanvas({ testC, stencil = true })
      lg.clear(0, 0, 0, 1)
      local cap = postfx.beginWorldCapture(640, 360, true)
      if mode == "high" then
        assert(cap == true, "high must capture world for " .. biome)
      end
      local gs = worldPipeline.runGroundShadowsPass(tw, playerMod.player, qCam, 30)
      local lp = worldPipeline.runLightingPass(tw, playerMod.player, qCam, 30)
      local pw = worldPipeline.runPostWorldPass(tw, playerMod.player, qCam, 30)
      if mode == "high" then
        assert(gs == true and lp == true and pw == true, "high must execute all 3 passes for " .. biome)
        assert(shadowSystem.hasShadowCanvas(), "high must allocate shadowMapCanvas for " .. biome)
        assert(lightingSystem.hasLightCanvas(), "high must allocate lightCanvas for " .. biome)
        assert(cinematicFx.hasBloomCanvases(), "high must allocate bloom canvases for " .. biome)
      else
        assert(gs == false and lp == false and pw == false, mode .. " must skip all 3 high passes")
        assert(not shadowSystem.hasShadowCanvas(), mode .. " must not allocate shadowMapCanvas")
        assert(not lightingSystem.hasLightCanvas(), mode .. " must not allocate lightCanvas")
        assert(not cinematicFx.hasBloomCanvases(), mode .. " must not allocate bloom canvases")
      end
      assert(lg.getShader() == nil, "Shader leak in " .. mode .. "/" .. biome)
      local bm = lg.getBlendMode()
      assert(bm == "alpha", "Blend leak in " .. mode .. "/" .. biome .. ": " .. tostring(bm))
      assert(math.abs(vg.getAlpha() - 1) < 1e-4, "vg alpha leak in " .. mode .. "/" .. biome)
      if cap then
        postfx.endWorldCaptureAndDraw(640, 360, nil)
      end
      assert(lg.getShader() == nil, "Shader leak after endWorldCaptureAndDraw in " .. mode .. "/" .. biome)
    end

    M.setResolution("native")
    M.setVisualQuality("low")
    runFrame("low", "CEMETERY")

    M.setVisualQuality("medium")
    runFrame("medium", "CEMETERY")

    M.setVisualQuality("high")
    environment.addBloodSplat(10, 10, "#ff0000", nil)
    local allBiomes = { "CEMETERY", "VAMPIRE", "DESERT", "SANDWORM", "ASHLANDS", "MONOLITH", "HIGHLANDS", "REAPER", "SANCTUARY", "ABYSS" }
    for _, b in ipairs(allBiomes) do
      runFrame("high", b)
    end

    -- High -> Low live toggle must release High buffers and clear blood puddles
    M.setVisualQuality("low")
    assert(not shadowSystem.hasShadowCanvas(), "high->low must release shadowMapCanvas")
    assert(not lightingSystem.hasLightCanvas(), "high->low must release lightCanvas")
    assert(not cinematicFx.hasBloomCanvases(), "high->low must release bloom canvases")
    assert(environment.getBloodSplatCount() == 0, "high->low must clear blood puddles")
    runFrame("low", "DESERT")

    M.setVisualQuality("high")
    runFrame("high", "MONOLITH")

    M.setVisualQuality("medium")
    runFrame("medium", "CEMETERY")
  end)

  lg.setShader()
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  vg.reset()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  if testC then testC:release() end
  M.setResolution(prevRes)
  M.setVisualQuality(prevVis)
  environment.setThemeImmediate("CEMETERY")
  postfx.onLowMemory()
  worldPipeline.onLowMemory()
  if not ok then
    print("[UNIT PHASE7 MATRIX ERR]", tostring(err))
  end
  return ok
end

return M
