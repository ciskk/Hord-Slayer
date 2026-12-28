-- Post-Processing Pipeline (Stasis Blur, Permanent Vignette, Blood Heartbeat Filter, Freeze Overlay, Victory Fade)
local graphicsQuality = require("src.core.graphicsQuality")
local vg = require("src.render.vg")
local postfx = {}

local CATACLYSM_VIG_STOPS = vg.compileStops({
  { 0.00, "rgba(18, 12, 6, 0)" },
  { 0.48, "rgba(42, 24, 10, 0)" },
  { 0.74, "rgba(74, 46, 18, 0.42)" },
  { 0.90, "rgba(38, 48, 22, 0.76)" },
  { 1.00, "rgba(18, 26, 12, 0.96)" },
})
local cataclysmVigGrad = {
  type = 2, x0 = 0, y0 = 0, r0 = 0, x1 = 0, y1 = 0, r1 = 1.38,
  stopCount = CATACLYSM_VIG_STOPS.stopCount,
  stops = CATACLYSM_VIG_STOPS.stops,
  colors = CATACLYSM_VIG_STOPS.colors,
  stopsId = CATACLYSM_VIG_STOPS.stopsId,
}

local shaders = {
  blur = nil,
  vignette = nil,
  blood = nil,
  freeze = nil,
  victory = nil,
}

local whiteTex = nil
local sceneCanvas = nil
local blurCanvas = nil
local canvasW, canvasH = 0, 0
local captureLogicalW, captureLogicalH = 0, 0
local capturePixelW, capturePixelH = 0, 0
local prevCanvas = nil
local capturingWorld = false
local ready = false

local STASIS_PRESETS = {
  pause    = { radius = 3.5, brightness = 0.75, saturation = 0.72, contrast = 1.18, zoom = 1.012 },
  levelup  = { radius = 3.5, brightness = 0.74, saturation = 0.82, contrast = 1.15, zoom = 1.012 },
  chest    = { radius = 3.5, brightness = 0.72, saturation = 0.85, contrast = 1.18, zoom = 1.012 },
  gameover = { radius = 4.5, brightness = 0.68, saturation = 0.80, contrast = 1.10, zoom = 1.015 },
}

local resVec = { 1280, 720 }
local dirVec = { 0, 0 }

function postfx.init(whitePixel)
  whiteTex = whitePixel
  shaders.blur = love.graphics.newShader("src/render/shaders/blur_stasis.glsl")
  shaders.vignette = love.graphics.newShader("src/render/shaders/vignette.glsl")
  shaders.blood = love.graphics.newShader("src/render/shaders/blood_filter.glsl")
  shaders.freeze = love.graphics.newShader("src/render/shaders/freeze_overlay.glsl")
  shaders.victory = love.graphics.newShader("src/render/shaders/victory_fade.glsl")
  ready = (shaders.blur ~= nil)
    and (shaders.vignette ~= nil)
    and (shaders.blood ~= nil)
    and (shaders.freeze ~= nil)
    and (shaders.victory ~= nil)
  return ready
end

function postfx.isReady()
  return ready
end

function postfx.getShaders()
  return shaders
end

function postfx.getCapturePixelDimensions()
  return capturePixelW, capturePixelH
end

function postfx.hasBlurCanvas()
  return blurCanvas ~= nil
end

function postfx.isCapturingWorld()
  return capturingWorld
end

function postfx.getSceneCanvas()
  return sceneCanvas
end

function postfx.swapSceneCanvas(newCanvas)
  if not sceneCanvas or not newCanvas or newCanvas == sceneCanvas then
    return nil
  end
  local old = sceneCanvas
  sceneCanvas = newCanvas
  return old
end

function postfx.getCaptureLogicalDimensions()
  return captureLogicalW, captureLogicalH
end

function postfx.getCaptureScale()
  return capturePixelW / math.max(1, captureLogicalW), capturePixelH / math.max(1, captureLogicalH)
end

local function releaseCanvases()
  if sceneCanvas then sceneCanvas:release(); sceneCanvas = nil end
  if blurCanvas then blurCanvas:release(); blurCanvas = nil end
  canvasW, canvasH = 0, 0
  capturingWorld = false
end

local function ensureCanvases(rw, rh, needBlur)
  rw = math.max(1, math.floor(rw))
  rh = math.max(1, math.floor(rh))
  if sceneCanvas and canvasW == rw and canvasH == rh then
    if needBlur and not blurCanvas then
      blurCanvas = love.graphics.newCanvas(rw, rh, { msaa = 0, dpiscale = 1 })
      blurCanvas:setFilter("linear", "linear")
    end
    return true
  end
  releaseCanvases()
  sceneCanvas = love.graphics.newCanvas(rw, rh, { msaa = 0, dpiscale = 1 })
  sceneCanvas:setFilter("linear", "linear")
  if needBlur then
    blurCanvas = love.graphics.newCanvas(rw, rh, { msaa = 0, dpiscale = 1 })
    blurCanvas:setFilter("linear", "linear")
  end
  canvasW, canvasH = rw, rh
  return true
end

function postfx.resize(w, h)
  if sceneCanvas then
    local rw, rh = graphicsQuality.getRenderDimensions(w, h)
    if canvasW ~= rw or canvasH ~= rh then
      releaseCanvases()
    end
  end
end

function postfx.onLowMemory()
  releaseCanvases()
end

function postfx.beginWorldCapture(w, h, forceCapture)
  local needBlur = (forceCapture ~= false) and graphicsQuality.isStasisBlurEnabled()
  local needLighting = graphicsQuality.isDynamicLightingEnabled()
  local rw, rh, targetDpr, nativeDpr = graphicsQuality.getRenderDimensions(w, h)
  local needsScale = math.abs(targetDpr - nativeDpr) > 0.01
  if not needBlur and not needsScale and not needLighting then
    return false
  end
  if needBlur and not ready then
    return false
  end
  if not ensureCanvases(rw, rh, needBlur) then
    return false
  end
  prevCanvas = love.graphics.getCanvas()
  captureLogicalW, captureLogicalH = w, h
  capturePixelW, capturePixelH = rw, rh
  capturingWorld = true
  love.graphics.push("all")
  love.graphics.setCanvas({ sceneCanvas, stencil = true })
  love.graphics.clear(0, 0, 0, 1)
  love.graphics.origin()
  love.graphics.scale(rw / math.max(1, w), rh / math.max(1, h))
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setColor(1, 1, 1, 1)
  return true
end

function postfx.endWorldCaptureAndDraw(w, h, presetName)
  if not sceneCanvas then return end
  local lw = (w and w > 0) and w or captureLogicalW
  local lh = (h and h > 0) and h or captureLogicalH
  local pw = math.max(1, capturePixelW)
  local ph = math.max(1, capturePixelH)
  local sx = lw / pw
  local sy = lh / ph

  love.graphics.pop()
  love.graphics.setCanvas(prevCanvas and { prevCanvas, stencil = true } or nil)
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.setBlendMode("replace", "alphamultiply")

  if presetName == nil or not graphicsQuality.isStasisBlurEnabled() then
    love.graphics.setShader()
    love.graphics.draw(sceneCanvas, 0, 0, 0, sx, sy)
  else
    if not ready then
      love.graphics.setShader()
      love.graphics.draw(sceneCanvas, 0, 0, 0, sx, sy)
    else
      if not blurCanvas then
        blurCanvas = love.graphics.newCanvas(pw, ph, { msaa = 0, dpiscale = 1 })
        blurCanvas:setFilter("linear", "linear")
      end
      local p = STASIS_PRESETS[presetName] or STASIS_PRESETS.pause
      local s = shaders.blur

      -- Pass 1: Horizontal separable blur -> blurCanvas
      love.graphics.setCanvas(blurCanvas)
      love.graphics.clear(0, 0, 0, 1)
      dirVec[1], dirVec[2] = 1 / pw, 0
      s:send("u_dir", dirVec)
      s:send("u_radius", p.radius)
      s:send("u_isFinal", 0.0)
      s:send("u_zoom", 1.0)
      s:send("u_brightness", 1.0)
      s:send("u_saturation", 1.0)
      s:send("u_contrast", 1.0)
      love.graphics.setShader(s)
      love.graphics.draw(sceneCanvas, 0, 0)

      -- Pass 2: Vertical separable blur + zoom + CSS color grading -> target canvas/screen
      love.graphics.setCanvas(prevCanvas and { prevCanvas, stencil = true } or nil)
      dirVec[1], dirVec[2] = 0, 1 / ph
      s:send("u_dir", dirVec)
      s:send("u_radius", p.radius)
      s:send("u_isFinal", 1.0)
      s:send("u_zoom", p.zoom)
      s:send("u_brightness", p.brightness)
      s:send("u_saturation", p.saturation)
      s:send("u_contrast", p.contrast)
      love.graphics.draw(blurCanvas, 0, 0, 0, sx, sy)
      love.graphics.setShader()
    end
  end

  love.graphics.pop()
  love.graphics.setCanvas(prevCanvas and { prevCanvas, stencil = true } or nil)
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setColor(1, 1, 1, 1)
  prevCanvas = nil
  capturingWorld = false
end

function postfx.drawStasisDimFallback(w, h, presetName)
  if presetName == nil or graphicsQuality.isStasisBlurEnabled() then return end
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setColor(4 / 255, 6 / 255, 14 / 255, 0.32)
  love.graphics.rectangle("fill", 0, 0, w, h)
  love.graphics.setColor(1, 1, 1, 1)
end

function postfx.drawSandstormOverlay(w, h, stormAlpha, boltFrac)
  local sa = math.max(0, math.min(1, stormAlpha or 0))
  local bf = math.max(0, math.min(1, boltFrac or 0))
  if sa <= 0.005 and bf <= 0.005 then return end
  vg.reset()
  vg.push()
  if sa > 0.005 then
    vg.push()
    vg.setAlpha(0.24 * sa)
    vg.translate(w * 0.5, h * 0.5)
    vg.scale(math.max(1, w * 0.5), math.max(1, h * 0.5))
    vg.setFillGradient(cataclysmVigGrad)
    vg.fillRect(-1, -1, 2, 2)
    vg.setFillGradient(nil)
    vg.pop()
  end
  if bf > 0.01 then
    vg.setFillColor(0.38, 0.98, 0.54, (bf * bf) * 0.14)
    vg.fillRect(0, 0, w, h)
  end
  vg.pop()
  vg.reset()
  love.graphics.setColor(1, 1, 1, 1)
end

function postfx.drawVignette(w, h, intensity)
  if not ready or not whiteTex then return end
  local pw, ph = love.graphics.getPixelDimensions()
  resVec[1], resVec[2] = pw, ph
  local s = shaders.vignette
  s:send("u_res", resVec)
  s:send("u_intensity", intensity or 1.0)
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setShader(s)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(whiteTex, 0, 0, 0, w, h)
  love.graphics.setShader()
end

function postfx.drawFreezeOverlay(w, h, alpha, timeSec)
  if not ready or not whiteTex or not alpha or alpha <= 0.005 then return end
  local pw, ph = love.graphics.getPixelDimensions()
  resVec[1], resVec[2] = pw, ph
  local s = shaders.freeze
  s:send("u_res", resVec)
  s:send("u_alpha", math.max(0, math.min(1, alpha)))
  s:send("u_time", timeSec or 0)
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setShader(s)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(whiteTex, 0, 0, 0, w, h)
  love.graphics.setShader()
end

function postfx.drawBloodFilter(w, h, opacity, timeSec)
  if not ready or not whiteTex or not opacity or opacity <= 0.005 then return end
  local pw, ph = love.graphics.getPixelDimensions()
  resVec[1], resVec[2] = pw, ph
  local s = shaders.blood
  s:send("u_res", resVec)
  s:send("u_opacity", math.max(0, math.min(1, opacity)))
  s:send("u_time", timeSec or 0)
  love.graphics.setBlendMode("multiply", "premultiplied")
  love.graphics.setShader(s)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(whiteTex, 0, 0, 0, w, h)
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha", "alphamultiply")
end

function postfx.drawVictoryFade(w, h, progress)
  if not ready or not whiteTex or not progress or progress <= 0.005 then return end
  local s = shaders.victory
  s:send("u_progress", math.max(0, math.min(1, progress)))
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setShader(s)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(whiteTex, 0, 0, 0, w, h)
  love.graphics.setShader()
end

return postfx
