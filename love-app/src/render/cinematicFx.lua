-- High-Quality Cinematic Polish Pass (Selective 0.25x Bloom + Volumetric Diagonal God Rays)
-- OpenGL ES & Desktop safe. Strictly no-op in Low/Medium modes and harmonizes automatically
-- with death cinematics, boss phase cinematics, match intro, and stasis modals.

local graphicsQuality = require("src.core.graphicsQuality")
local environment = require("src.render.environment")
local deathAnimation = require("src.render.deathAnimation")

local M = {}

local max = math.max
local min = math.min
local floor = math.floor
local sqrt = math.sqrt

local BIOME_CINEMATIC = {
  CEMETERY  = { rayColor = { 0.62, 0.78, 1.00 }, rayDir = { 0.66, 0.75 }, rayStrength = 0.095, bloomStrength = 0.40, threshold = 0.74, knee = 0.22 },
  VAMPIRE   = { rayColor = { 0.86, 0.44, 0.64 }, rayDir = { 0.72, 0.69 }, rayStrength = 0.080, bloomStrength = 0.44, threshold = 0.72, knee = 0.22 },
  DESERT    = { rayColor = { 1.00, 0.80, 0.44 }, rayDir = { 0.78, 0.62 }, rayStrength = 0.125, bloomStrength = 0.36, threshold = 0.76, knee = 0.20 },
  SANDWORM  = { rayColor = { 1.00, 0.78, 0.42 }, rayDir = { 0.82, 0.57 }, rayStrength = 0.115, bloomStrength = 0.38, threshold = 0.75, knee = 0.20 },
  ASHLANDS  = { rayColor = { 0.96, 0.70, 0.50 }, rayDir = { 0.68, 0.73 }, rayStrength = 0.088, bloomStrength = 0.44, threshold = 0.73, knee = 0.22 },
  MONOLITH  = { rayColor = { 0.80, 0.86, 0.96 }, rayDir = { 0.60, 0.80 }, rayStrength = 0.075, bloomStrength = 0.42, threshold = 0.74, knee = 0.22 },
  HIGHLANDS = { rayColor = { 0.80, 0.90, 1.00 }, rayDir = { 0.62, 0.78 }, rayStrength = 0.105, bloomStrength = 0.38, threshold = 0.75, knee = 0.20 },
  REAPER    = { rayColor = { 0.44, 0.92, 0.96 }, rayDir = { 0.70, 0.71 }, rayStrength = 0.085, bloomStrength = 0.44, threshold = 0.72, knee = 0.22 },
  SANCTUARY = { rayColor = { 0.84, 0.76, 1.00 }, rayDir = { 0.66, 0.75 }, rayStrength = 0.100, bloomStrength = 0.40, threshold = 0.74, knee = 0.22 },
  ABYSS     = { rayColor = { 0.48, 0.74, 1.00 }, rayDir = { 0.50, 0.86 }, rayStrength = 0.055, bloomStrength = 0.48, threshold = 0.70, knee = 0.24 },
}

local SANDWORM_P2_CINEMATIC = { rayColor = { 0.54, 0.88, 0.50 }, rayStrength = 0.082, bloomStrength = 0.45, threshold = 0.71, knee = 0.22 }
local REAPER_P2_CINEMATIC = { rayColor = { 0.84, 0.38, 0.48 }, rayStrength = 0.090, bloomStrength = 0.46, threshold = 0.70, knee = 0.22 }
local REAPER_P3_CINEMATIC = { rayColor = { 0.96, 0.76, 0.42 }, rayStrength = 0.105, bloomStrength = 0.48, threshold = 0.69, knee = 0.22 }

local extractShader = nil
local blurShader = nil
local compShader = nil
local whiteTex = nil
local bloomA = nil
local bloomB = nil
local bloomW, bloomH = 0, 0
local ready = false

-- Zero-alloc shader uniform scratch tables
local dirVec = { 0, 0 }
local rayColorVec = { 0.62, 0.78, 1.00 }
local rayDirVec = { 0.66, 0.75 }

local function getBloomScale()
  return (love and love._os == "Android") and 0.16 or 0.20
end

local function releaseBuffers()
  if bloomA then bloomA:release(); bloomA = nil end
  if bloomB then bloomB:release(); bloomB = nil end
  bloomW, bloomH = 0, 0
end

local function ensureBloomBuffers(pw, ph)
  local sc = getBloomScale()
  local bw = max(32, floor(max(1, pw) * sc + 0.5))
  local bh = max(32, floor(max(1, ph) * sc + 0.5))
  if bloomA and bloomB and bloomW == bw and bloomH == bh then
    return bw, bh
  end
  releaseBuffers()
  bloomA = love.graphics.newCanvas(bw, bh, { msaa = 0, dpiscale = 1 })
  bloomA:setFilter("linear", "linear")
  bloomA:setWrap("clamp", "clamp")
  bloomB = love.graphics.newCanvas(bw, bh, { msaa = 0, dpiscale = 1 })
  bloomB:setFilter("linear", "linear")
  bloomB:setWrap("clamp", "clamp")
  bloomW, bloomH = bw, bh
  return bw, bh
end

function M.init(whitePixel)
  whiteTex = whitePixel
  extractShader = love.graphics.newShader("src/render/shaders/bloom_extract.glsl")
  blurShader = love.graphics.newShader("src/render/shaders/bloom_blur.glsl")
  compShader = love.graphics.newShader("src/render/shaders/cinematic_composite.glsl")
  ready = (extractShader ~= nil and blurShader ~= nil and compShader ~= nil and whiteTex ~= nil)
  return ready
end

function M.isReady()
  return ready
end

function M.hasBloomCanvases()
  return (bloomA ~= nil) and (bloomB ~= nil)
end

function M.getBiomeProfile(theme)
  return BIOME_CINEMATIC[theme] or BIOME_CINEMATIC.CEMETERY
end

function M.getActiveParams(world)
  local prevTheme, curTheme, prog = environment.getTransitionState()
  local pA = BIOME_CINEMATIC[prevTheme] or BIOME_CINEMATIC.CEMETERY
  local pB = BIOME_CINEMATIC[curTheme] or BIOME_CINEMATIC.CEMETERY
  local t = (prog ~= nil) and max(0, min(1, prog)) or 1.0
  t = t * t * (3 - 2 * t)
  local rr = pA.rayColor[1] + (pB.rayColor[1] - pA.rayColor[1]) * t
  local rg = pA.rayColor[2] + (pB.rayColor[2] - pA.rayColor[2]) * t
  local rb = pA.rayColor[3] + (pB.rayColor[3] - pA.rayColor[3]) * t
  local dx = pA.rayDir[1] + (pB.rayDir[1] - pA.rayDir[1]) * t
  local dy = pA.rayDir[2] + (pB.rayDir[2] - pA.rayDir[2]) * t
  local dLen = sqrt(dx * dx + dy * dy)
  if dLen > 0.001 then
    dx, dy = dx / dLen, dy / dLen
  else
    dx, dy = 0.66, 0.75
  end
  local rayStrength = pA.rayStrength + (pB.rayStrength - pA.rayStrength) * t
  local bloomStrength = pA.bloomStrength + (pB.bloomStrength - pA.bloomStrength) * t
  local threshold = pA.threshold + (pB.threshold - pA.threshold) * t
  local knee = pA.knee + (pB.knee - pA.knee) * t

  local swWeight = 0.0
  if curTheme == "SANDWORM" and prevTheme == "SANDWORM" then
    swWeight = 1.0
  elseif curTheme == "SANDWORM" then
    swWeight = t
  elseif prevTheme == "SANDWORM" then
    swWeight = 1.0 - t
  end
  if swWeight > 0.001 and world then
    local boss = world.currentBoss
    if boss and not boss.dead and boss.bossId == 5 then
      local m = boss.morphProgress
      if m == nil then m = (boss.phase == 2 or boss.isEnraged) and 1.0 or 0.0 end
      m = max(0, min(1, m))
      if boss.actionState == "DEATH_COLLAPSE" then
        local dp = max(0, min(1, boss.deathProgress or 0))
        if dp > 0.60 then
          local u = min(1, (dp - 0.60) / 0.25)
          m = m * (1.0 - u * u * (3 - 2 * u))
        end
      end
      local pm = m * m * (3 - 2 * m) * swWeight
      if pm > 0.001 then
        local c2 = SANDWORM_P2_CINEMATIC
        rr = rr + (c2.rayColor[1] - rr) * pm
        rg = rg + (c2.rayColor[2] - rg) * pm
        rb = rb + (c2.rayColor[3] - rb) * pm
        rayStrength = rayStrength + (c2.rayStrength - rayStrength) * pm
        bloomStrength = bloomStrength + (c2.bloomStrength - bloomStrength) * pm
        threshold = threshold + (c2.threshold - threshold) * pm
        knee = knee + (c2.knee - knee) * pm
      end
    end
  end

  local reaperWeight = 0.0
  if curTheme == "REAPER" and prevTheme == "REAPER" then
    reaperWeight = 1.0
  elseif curTheme == "REAPER" then
    reaperWeight = t
  elseif prevTheme == "REAPER" then
    reaperWeight = 1.0 - t
  end
  if reaperWeight > 0.001 and world then
    local boss = world.currentBoss
    if boss and not boss.dead and boss.bossId == 3 then
      local rw2, rw3 = 0.0, 0.0
      local pc = boss.phaseCinematic
      if boss.isPhase3 then
        rw3 = 1.0
      elseif pc and pc.phase == 3 then
        rw3 = max(0, min(1, pc.morphProgress or 0))
        rw2 = boss.isEnraged and (1.0 - rw3) or 0.0
      elseif boss.isEnraged then
        rw2 = 1.0
      elseif pc and pc.phase == 2 then
        rw2 = max(0, min(1, pc.morphProgress or 0))
      end
      if boss.actionState == "DEATH_COLLAPSE" then
        local dp = max(0, min(1, boss.deathProgress or 0))
        if dp > 0.65 then
          local u = min(1, (dp - 0.65) / 0.30)
          local fade = 1.0 - u * u * (3 - 2 * u)
          rw2 = rw2 * fade
          rw3 = rw3 * fade
        end
      end
      local pm2 = rw2 * rw2 * (3 - 2 * rw2) * reaperWeight
      local pm3 = rw3 * rw3 * (3 - 2 * rw3) * reaperWeight
      if pm2 > 0.001 then
        local c2 = REAPER_P2_CINEMATIC
        rr = rr + (c2.rayColor[1] - rr) * pm2
        rg = rg + (c2.rayColor[2] - rg) * pm2
        rb = rb + (c2.rayColor[3] - rb) * pm2
        rayStrength = rayStrength + (c2.rayStrength - rayStrength) * pm2
        bloomStrength = bloomStrength + (c2.bloomStrength - bloomStrength) * pm2
        threshold = threshold + (c2.threshold - threshold) * pm2
        knee = knee + (c2.knee - knee) * pm2
      end
      if pm3 > 0.001 then
        local c3 = REAPER_P3_CINEMATIC
        rr = rr + (c3.rayColor[1] - rr) * pm3
        rg = rg + (c3.rayColor[2] - rg) * pm3
        rb = rb + (c3.rayColor[3] - rb) * pm3
        rayStrength = rayStrength + (c3.rayStrength - rayStrength) * pm3
        bloomStrength = bloomStrength + (c3.bloomStrength - bloomStrength) * pm3
        threshold = threshold + (c3.threshold - threshold) * pm3
        knee = knee + (c3.knee - knee) * pm3
      end
    end
  end

  return rr, rg, rb, dx, dy, rayStrength, bloomStrength, threshold, knee
end

function M.resize(_w, _h)
  releaseBuffers()
end

function M.onLowMemory()
  releaseBuffers()
end

function M.render(world, _player, cam, frameCount, postfx)
  if not ready or not world or not postfx or not postfx.isCapturingWorld or not postfx.isCapturingWorld() then
    return
  end
  local curScene = postfx.getSceneCanvas()
  if not curScene then return end

  local doBloom = graphicsQuality.isBloomEnabled()
  local doRays = graphicsQuality.isGodRaysEnabled()
  if not doBloom and not doRays then return end

  local lg = love.graphics
  local pw, ph = postfx.getCapturePixelDimensions()
  local rr, rg, rb, dx, dy, rayStrength, bloomStrength, threshold, knee = M.getActiveParams(world)

  -- Harmonize rays & bloom with cinematics and stasis modals
  local rayScale = 1.0
  local bloomScale = 1.0
  if deathAnimation.isActive(world) or world.isGameOver then
    rayScale = rayScale * 0.25
    bloomScale = bloomScale * 0.85
  end
  if world.phaseCinematic ~= nil then
    rayScale = rayScale * 0.35
    bloomScale = bloomScale * 1.15
  end
  if world.isPaused or world.isLevelUpOpen or world.chestModal ~= nil then
    rayScale = rayScale * 0.45
    bloomScale = bloomScale * 0.75
  end
  if cam and cam.matchIntro and cam.matchIntro.active then
    rayScale = rayScale * 1.15
  end
  local b5 = world.currentBoss
  if b5 and not b5.dead and b5.bossId == 5 and b5.actionState == "DEATH_COLLAPSE" and b5.deathStorm and b5.deathStorm.active then
    local ds = b5.deathStorm
    local stInt = max(0, min(1, ds.intensity or 0))
    local glowBoost = max(ds.lightningFrac or 0, (ds.ashBlend or 0) * 0.6)
    rayScale = rayScale * (1.0 - 0.70 * stInt)
    bloomScale = bloomScale * (1.0 + 0.16 * glowBoost)
  elseif b5 and not b5.dead and b5.bossId == 2 and b5.actionState == "DEATH_COLLAPSE" and b5.deathMist and b5.deathMist.active then
    local dm = b5.deathMist
    local mInt = max(0, min(1, dm.intensity or 0))
    local cold = max(0, min(1, dm.coldBlend or 0))
    rayScale = rayScale * (1.0 - 0.72 * mInt)
    bloomScale = bloomScale * (1.0 + 0.10 * mInt * (1.0 - 0.35 * cold))
  end

  local bw, bh
  if doBloom then
    bw, bh = ensureBloomBuffers(pw, ph)

    lg.push("all")
    lg.origin()
    lg.setColor(1, 1, 1, 1)
    lg.setBlendMode("replace", "alphamultiply")

    -- Pass 1: Selective chroma-weighted extract -> bloomA
    lg.setCanvas(bloomA)
    lg.clear(0, 0, 0, 1)
    lg.setShader(extractShader)
    extractShader:send("u_threshold", threshold)
    extractShader:send("u_knee", knee)
    lg.draw(curScene, 0, 0, 0, bw / max(1, pw), bh / max(1, ph))

    -- Pass 2: Horizontal separable Gaussian blur -> bloomB
    lg.setCanvas(bloomB)
    lg.clear(0, 0, 0, 1)
    lg.setShader(blurShader)
    dirVec[1], dirVec[2] = 1.35 / bw, 0
    blurShader:send("u_dir", dirVec)
    lg.draw(bloomA, 0, 0)

    -- Pass 3: Vertical separable Gaussian blur -> bloomA
    lg.setCanvas(bloomA)
    lg.clear(0, 0, 0, 1)
    dirVec[1], dirVec[2] = 0, 1.35 / bh
    blurShader:send("u_dir", dirVec)
    lg.draw(bloomB, 0, 0)

    lg.setShader()
    lg.pop()
  end

  -- Final Pass: Add bloom + volumetric diagonal god rays onto sceneCanvas (zero swap)
  local src = doBloom and bloomA or whiteTex
  local srcW = doBloom and bw or 1
  local srcH = doBloom and bh or 1
  rayColorVec[1], rayColorVec[2], rayColorVec[3] = rr, rg, rb
  rayDirVec[1], rayDirVec[2] = dx, dy

  lg.push("all")
  lg.setCanvas(curScene)
  lg.origin()
  lg.setBlendMode("add", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  lg.setShader(compShader)
  compShader:send("u_enableBloom", doBloom and 1.0 or 0.0)
  compShader:send("u_bloomStrength", bloomStrength * bloomScale)
  compShader:send("u_enableRays", doRays and 1.0 or 0.0)
  compShader:send("u_rayColor", rayColorVec)
  compShader:send("u_rayDir", rayDirVec)
  compShader:send("u_rayStrength", rayStrength * rayScale)
  compShader:send("u_time", (frameCount or 0) / 60.0)
  lg.draw(src, 0, 0, 0, pw / max(1, srcW), ph / max(1, srcH))
  lg.setShader()
  lg.pop()
end

-- Self-contained unit smoke test (avoids adding LuaJIT upvalues to main.lua)
function M.runUnitTest(worldPipeline, graphicsQualityArg, postfx)
  local lg = love.graphics
  local worldMod = require("src.state.world")
  local playerMod = require("src.entities.player")
  local ls = require("src.render.lightingSystem")
  local vg = require("src.render.vg")
  local prevC = lg.getCanvas()
  local testC = nil
  local ok, err = pcall(function()
    assert(ready == true, "cinematicFx must be initialized and ready")
    local expected = { "CEMETERY", "VAMPIRE", "DESERT", "SANDWORM", "ASHLANDS", "MONOLITH", "HIGHLANDS", "REAPER", "SANCTUARY", "ABYSS" }
    for _, t in ipairs(expected) do
      local prof = BIOME_CINEMATIC[t]
      assert(prof and prof.rayColor and prof.rayDir and prof.rayStrength and prof.bloomStrength and prof.threshold and prof.knee, "Missing cinematic profile for biome " .. t)
    end
    environment.setThemeImmediate("SANDWORM")
    local wSw = { currentBoss = { bossId = 5, phase = 1, morphProgress = 0.0, dead = false } }
    local swR1, swG1 = M.getActiveParams(wSw)
    assert(swR1 > swG1, "SANDWORM F1 god rays must be golden (r > g)")
    wSw.currentBoss.phase = 2; wSw.currentBoss.morphProgress = 1.0
    local swR2, swG2 = M.getActiveParams(wSw)
    assert(swG2 > swR2, "SANDWORM F2 god rays must shift emerald-ochre (g > r)")

    environment.setThemeImmediate("REAPER")
    local wRp = { currentBoss = { bossId = 3, isEnraged = false, isPhase3 = false, dead = false } }
    local rpR1, _, rpB1 = M.getActiveParams(wRp)
    assert(rpB1 > rpR1, "REAPER P1 god rays must be cyan-cool (b > r)")
    wRp.currentBoss.isEnraged = true
    local rpR2, _, rpB2 = M.getActiveParams(wRp)
    assert(rpR2 > rpB2, "REAPER P2 god rays must shift crimson (r > b)")
    wRp.currentBoss.isPhase3 = true
    local rpR3, rpG3, rpB3 = M.getActiveParams(wRp)
    assert(rpR3 > rpG3 and rpG3 > rpB3, "REAPER P3 god rays must shift antique gold (r > g > b)")

    local qCam = {
      x = -320, y = -180, viewW = 640, viewH = 360, camViewW = 640, camViewH = 360, zoom = 1.0, baseZoom = 1.0,
      cinematic = {},
      setZoom = function() end,
      getLatchedRenderOffset = function() return 320, 180 end,
    }
    local dw = worldMod.new({ arenaTheme = "DESERT", sandboxMode = true })
    playerMod.reset("MAGE")

    -- Verify strict no-op in Low and Medium without allocating bloom canvases
    graphicsQualityArg.setVisualQuality("low")
    M.onLowMemory()
    assert(worldPipeline.runPostWorldPass(dw, playerMod.player, qCam, 30) == false, "low must skip postWorldPass")
    assert(not M.hasBloomCanvases(), "low must not allocate bloom canvases")

    graphicsQualityArg.setVisualQuality("medium")
    assert(worldPipeline.runPostWorldPass(dw, playerMod.player, qCam, 30) == false, "medium must skip postWorldPass")
    assert(not M.hasBloomCanvases(), "medium must not allocate bloom canvases")

    -- High mode full pipeline verification
    testC = lg.newCanvas(640, 360, { msaa = 0, dpiscale = 1 })
    graphicsQualityArg.setVisualQuality("high")
    environment.setThemeImmediate("DESERT")
    ls.addImpactFlash(20, -10, 120, 1.0, 0.84, 0.34, 0.50, 10)

    lg.setCanvas({ testC, stencil = true })
    lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for DESERT")
    assert(worldPipeline.runLightingPass(dw, playerMod.player, qCam, 30) == true, "DESERT lighting pass must run")
    assert(worldPipeline.runPostWorldPass(dw, playerMod.player, qCam, 30) == true, "DESERT postWorldPass must run")
    assert(M.hasBloomCanvases(), "high must allocate bloom canvases")
    assert(lg.getShader() == nil, "Shader leak after DESERT postWorldPass")
    local bm1 = lg.getBlendMode()
    assert(bm1 == "alpha", "Blend leak after DESERT postWorldPass: " .. tostring(bm1))
    postfx.endWorldCaptureAndDraw(640, 360, nil)

    -- Vampire death/pause stasis harmony
    local vw = worldMod.new({ arenaTheme = "VAMPIRE", sandboxMode = true })
    vw.isPaused = true
    deathAnimation.start(vw, playerMod.player, qCam, nil)
    environment.setThemeImmediate("VAMPIRE")
    lg.setCanvas({ testC, stencil = true })
    lg.clear(0, 0, 0, 1)
    assert(postfx.beginWorldCapture(640, 360, true) == true, "High capture must begin for VAMPIRE")
    assert(worldPipeline.runLightingPass(vw, playerMod.player, qCam, 60) == true, "VAMPIRE lighting pass must run")
    assert(worldPipeline.runPostWorldPass(vw, playerMod.player, qCam, 60) == true, "VAMPIRE postWorldPass must run")
    postfx.endWorldCaptureAndDraw(640, 360, "pause")
    assert(lg.getShader() == nil and math.abs(vg.getAlpha() - 1) < 1e-4, "State leak after VAMPIRE stasis blur")
  end)
  lg.setShader()
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  vg.reset()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  if testC then testC:release() end
  postfx.onLowMemory()
  ls.onLowMemory()
  M.onLowMemory()
  assert(not M.hasBloomCanvases(), "bloom canvases must be released on lowMemory")
  graphicsQualityArg.setVisualQuality("medium")
  environment.setThemeImmediate("CEMETERY")
  if not ok then print("[UNIT PHASE6 CINEMATIC ERR]", tostring(err)) end
  return ok
end

return M
