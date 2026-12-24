-- Layered World Rendering Pipeline Orchestrator (Base -> Lit Scene -> Emissive)
-- Coordinates optional High-quality passes (silhouette shadows & dynamic lighting/bloom)
-- with strict OpenGL/vg state isolation and zero cost in Low/Medium modes.

local graphicsQuality = require("src.core.graphicsQuality")
local vg = require("src.render.vg")
local postfx = require("src.render.postfx")

local M = {}

local groundShadowsPassFn = nil
local lightingPassFn = nil
local postWorldPassFn = nil
local resizeCallbacks = {}
local lowMemoryCallbacks = {}

local stats = {
  groundShadowsRan = false,
  lightingRan = false,
  postWorldRan = false,
}

function M.setGroundShadowsPass(fn)
  groundShadowsPassFn = fn
end

function M.getGroundShadowsPass()
  return groundShadowsPassFn
end

function M.hasGroundShadowsPass()
  return groundShadowsPassFn ~= nil
end

function M.setLightingPass(fn)
  lightingPassFn = fn
end

function M.getLightingPass()
  return lightingPassFn
end

function M.hasLightingPass()
  return lightingPassFn ~= nil
end

function M.setPostWorldPass(fn)
  postWorldPassFn = fn
end

function M.getPostWorldPass()
  return postWorldPassFn
end

function M.hasPostWorldPass()
  return postWorldPassFn ~= nil
end

function M.registerLifecycle(resizeFn, lowMemFn)
  if resizeFn then
    local found = false
    for i = 1, #resizeCallbacks do
      if resizeCallbacks[i] == resizeFn then
        found = true
        break
      end
    end
    if not found then
      resizeCallbacks[#resizeCallbacks + 1] = resizeFn
    end
  end
  if lowMemFn then
    local found = false
    for i = 1, #lowMemoryCallbacks do
      if lowMemoryCallbacks[i] == lowMemFn then
        found = true
        break
      end
    end
    if not found then
      lowMemoryCallbacks[#lowMemoryCallbacks + 1] = lowMemFn
    end
  end
end

function M.beginWorldFrame()
  stats.groundShadowsRan = false
  stats.lightingRan = false
  stats.postWorldRan = false
end

function M.getLastFrameStats()
  return stats
end

local function runIsolatedPass(fn, world, player, cam, frameCount)
  local lg = love.graphics
  local prevCanvas = lg.getCanvas()
  local prevShader = lg.getShader()
  local prevBlend, prevAlphaMode = lg.getBlendMode()
  local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
  local pr, pg, pb, pa = lg.getColor()
  local prevLw = lg.getLineWidth()
  local beforeSceneCanvas = (postfx.isCapturingWorld and postfx.isCapturingWorld()) and postfx.getSceneCanvas() or nil

  lg.push("all")
  vg.reset()
  local ok, err = pcall(fn, world, player, cam, frameCount, postfx)
  lg.pop()

  local restoreCanvas = prevCanvas
  if beforeSceneCanvas and prevCanvas == beforeSceneCanvas and postfx.isCapturingWorld() then
    restoreCanvas = postfx.getSceneCanvas()
  end
  lg.setCanvas(restoreCanvas and { restoreCanvas, stencil = true } or nil)
  lg.setShader(prevShader)
  lg.setBlendMode(prevBlend, prevAlphaMode)
  if prevSx then
    lg.setScissor(prevSx, prevSy, prevSw, prevSh)
  else
    lg.setScissor()
  end
  lg.setColor(pr, pg, pb, pa)
  lg.setLineWidth(prevLw)
  vg.reset()

  if not ok then
    error(err, 2)
  end
end

function M.runGroundShadowsPass(world, player, cam, frameCount)
  if not groundShadowsPassFn or graphicsQuality.getShadowMode() ~= "silhouette" then
    return false
  end
  runIsolatedPass(groundShadowsPassFn, world, player, cam, frameCount)
  stats.groundShadowsRan = true
  return true
end

function M.runLightingPass(world, player, cam, frameCount)
  if not lightingPassFn or not graphicsQuality.isDynamicLightingEnabled() then
    return false
  end
  runIsolatedPass(lightingPassFn, world, player, cam, frameCount)
  stats.lightingRan = true
  return true
end

function M.runPostWorldPass(world, player, cam, frameCount)
  if not postWorldPassFn or (not graphicsQuality.isBloomEnabled() and not graphicsQuality.isGodRaysEnabled()) then
    return false
  end
  runIsolatedPass(postWorldPassFn, world, player, cam, frameCount)
  stats.postWorldRan = true
  return true
end

function M.resize(w, h)
  for i = 1, #resizeCallbacks do
    resizeCallbacks[i](w, h)
  end
end

function M.onLowMemory()
  for i = 1, #lowMemoryCallbacks do
    lowMemoryCallbacks[i]()
  end
end

return M
