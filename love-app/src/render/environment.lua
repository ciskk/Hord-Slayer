-- Environment orchestrator: 8 arenas (7 natural + Abyss), crossfade buffer with stencil, parallax embers & mist.
local naturalTerrain = require("src.render.environment.naturalTerrain")
local abyssArena = require("src.render.environment.abyssArena")
local structureRenderer = require("src.render.environment.structureRenderer")
local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")

local math_min = math.min
local math_max = math.max
local math_floor = math.floor
local math_ceil = math.ceil
local math_sin = math.sin
local math_random = math.random

local environment = {}

local currentTheme = "CEMETERY"
local previousTheme = "CEMETERY"
local transitionProgress = 1.0
local transitionDuration = 150
local lastEnvFrame = 0
local transitionCanvas = nil
local transW, transH = 0, 0

local ambientEmbers = {}
for i = 1, 24 do
  ambientEmbers[i] = {
    x = math_random() * 2000 - 1000,
    y = math_random() * 2000 - 1000,
    r = math_random() * 1.8 + 0.6,
    speed = math_random() * 0.45 + 0.2,
    alpha = math_random() * 0.45 + 0.25
  }
end

local MAX_BLOOD_SPLATS = 110
local bloodSplats = {}
for i = 1, MAX_BLOOD_SPLATS do
  bloodSplats[i] = { x = 0, y = 0, r = 8, cr = 100 / 255, cg = 18 / 255, cb = 18 / 255, ca = 0.45 }
end
local bloodCount = 0
local bloodHead = 1

function environment.clearBloodSplats()
  bloodCount = 0
  bloodHead = 1
end

function environment.getBloodSplatCount()
  return bloodCount
end

function environment.addBloodSplat(x, y, color, activeBoss)
  if currentTheme == "ABYSS" then return end
  if activeBoss and (activeBoss.isFinalBoss or activeBoss.arenaCenterX ~= nil) then
    return
  end
  local idx
  if bloodCount < MAX_BLOOD_SPLATS then
    bloodCount = bloodCount + 1
    idx = ((bloodHead + bloodCount - 2) % MAX_BLOOD_SPLATS) + 1
  else
    idx = bloodHead
    bloodHead = (bloodHead % MAX_BLOOD_SPLATS) + 1
  end
  local b = bloodSplats[idx]
  b.x = (x or 0) + (math_random() - 0.5) * 8
  b.y = (y or 0) + (math_random() - 0.5) * 8
  b.r = math_random() * 7 + 5
  if color then
    local cr, cg, cb, ca = vg.hex(color)
    b.cr, b.cg, b.cb, b.ca = cr, cg, cb, ca
  else
    b.cr, b.cg, b.cb, b.ca = 100 / 255, 18 / 255, 18 / 255, 0.45
  end
end

local palettes = {}

function environment.init(soilShader, whiteImg)
  naturalTerrain.init(soilShader, whiteImg)
  palettes = {}
  for key, a in pairs(naturalTerrain.getAllArenas()) do
    palettes[key] = {
      name = a.name,
      accentR = a.dust[1] / 255,
      accentG = a.dust[2] / 255,
      accentB = a.dust[3] / 255,
      mist = a.mist
    }
  end
  palettes.ABYSS = {
    name = "Horizonte do Vazio",
    accentR = 116 / 255,
    accentG = 185 / 255,
    accentB = 255 / 255,
    mist = "rgba(50, 18, 75, 0.035)"
  }
end

function environment.getTheme()
  return currentTheme
end

function environment.setThemeImmediate(theme)
  local resolved = theme == "ABYSS" and "ABYSS" or naturalTerrain.resolveTheme(theme)
  if not palettes[resolved] then resolved = "CEMETERY" end
  currentTheme = resolved
  previousTheme = resolved
  transitionProgress = 1.0
  if resolved == "ABYSS" then
    environment.clearBloodSplats()
  end
end

function environment.transitionTo(newTheme, duration, cam, tFrame)
  local resolved = newTheme == "ABYSS" and "ABYSS" or naturalTerrain.resolveTheme(newTheme)
  if not palettes[resolved] or resolved == currentTheme then return end
  previousTheme = currentTheme
  currentTheme = resolved
  transitionProgress = 0.0
  transitionDuration = math_max(30, duration or 150)
  lastEnvFrame = tFrame or 0
  if resolved == "ABYSS" then
    environment.clearBloodSplats()
  elseif cam then
    naturalTerrain.prefetchTheme(resolved, cam.x, cam.y, cam.camViewW, cam.camViewH)
  end
end

function environment.reset(cam, tFrame)
  previousTheme = "CEMETERY"
  currentTheme = "CEMETERY"
  transitionProgress = 1.0
  transitionDuration = 150
  lastEnvFrame = tFrame or 0
  environment.clearBloodSplats()
  naturalTerrain.clearCache("CEMETERY")
  abyssArena.reset()
  if transitionCanvas then
    transitionCanvas:release()
    transitionCanvas = nil
    transW, transH = 0, 0
  end
  if cam then
    naturalTerrain.warmup("CEMETERY", cam)
  end
end

function environment.warmup(theme, cam)
  naturalTerrain.warmup(theme, cam)
end

function environment.setBudgetUnlimited(flag)
  naturalTerrain.setBudgetUnlimited(flag)
  structureRenderer.setBudgetUnlimited(flag)
end

function environment.prewarmThemeStep(theme, cam, chunkBudget, structBudget)
  naturalTerrain.prewarmNextThemeStep(theme, cam, chunkBudget or 1)
  structureRenderer.prewarmThemeStep(theme, cam, structBudget or 2)
end

local NO_BUILD_OPTS = { noBuild = true }

local function renderArena(theme, cam, tFrame, player, activeBoss, opts)
  if theme == "ABYSS" then
    abyssArena.render(cam, tFrame, player, activeBoss)
  else
    naturalTerrain.render(theme, cam, opts)
  end
end

local function renderIncomingArena(theme, opacity, cam, tFrame, player, activeBoss)
  local w = math_ceil(cam.camViewW) + 4
  local h = math_ceil(cam.camViewH) + 4
  if not transitionCanvas or transW ~= w or transH ~= h then
    if transitionCanvas then transitionCanvas:release() end
    transitionCanvas = love.graphics.newCanvas(w, h, { msaa = 0, dpiscale = 1 })
    transitionCanvas:setFilter("linear", "linear")
    transW, transH = w, h
  end

  local x = math_floor(cam.x) - 2
  local y = math_floor(cam.y) - 2

  local prevCanvas = love.graphics.getCanvas()
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  if theme == "ABYSS" then
    love.graphics.setCanvas({ transitionCanvas, stencil = true })
  else
    love.graphics.setCanvas(transitionCanvas)
  end
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.translate(-x, -y)
  renderArena(theme, cam, tFrame, player, activeBoss)
  love.graphics.setCanvas(prevCanvas)
  love.graphics.pop()

  love.graphics.setBlendMode("alpha", "premultiplied")
  love.graphics.setColor(opacity, opacity, opacity, opacity)
  love.graphics.draw(transitionCanvas, x, y)
  love.graphics.setBlendMode("alpha", "alphamultiply")
end

local function renderAtmosphere(theme, opacity, cam, tFrame)
  if opacity <= 0.005 then return end
  local q = graphicsQuality.config()
  local pal = palettes[theme] or palettes.CEMETERY
  local abyss = (theme == "ABYSS")
  local desert = (theme == "DESERT")
  local maxEmbers = q.ambientEmbers or 0
  local count = abyss and math_min(#ambientEmbers, maxEmbers) or math_min(16, maxEmbers)
  local camX, camY = cam.x, cam.y
  local camW, camH = math_max(1, cam.camViewW), math_max(1, cam.camViewH)

  vg.reset()
  for i = 1, count do
    local s = ambientEmbers[i]
    local floatY = s.y - tFrame * 0.3 * s.speed
    local sway = math_sin(tFrame * 0.03 + s.y) * 8
    local drift = abyss and sway or (tFrame * (desert and 0.65 or 0.15) * s.speed)
    local sx = (((s.x + drift) - camX * s.speed) % camW + camW) % camW
    local sy = ((floatY - camY * s.speed) % camH + camH) % camH
    local pulse = math_sin(tFrame * 0.05 + s.x) * 0.35 + 0.65
    local a = s.alpha * pulse * (abyss and 1 or 0.3) * opacity
    vg.setFillColor(pal.accentR, pal.accentG, pal.accentB, a)
    if desert then
      vg.fillEllipse(camX + sx, camY + sy, s.r * 2.2, s.r * 0.35, -0.18, 10)
    else
      vg.fillCircle(camX + sx, camY + sy, s.r * (abyss and 1.5 or 0.7), 10)
    end
  end

  local mr, mg, mb, ma = vg.hex(pal.mist, opacity)
  vg.setFillColor(mr, mg, mb, ma)
  vg.fillRect(camX, camY, camW, camH)
end

function environment.renderForeground(cam, player)
  if not cam then return end
  if transitionProgress < 1 and graphicsQuality.config().enableCrossfade then
    local t = transitionProgress * transitionProgress * (3 - 2 * transitionProgress)
    if previousTheme ~= "ABYSS" then
      naturalTerrain.drawForegroundCanopies(previousTheme, cam, player, 1 - t)
    end
    if currentTheme ~= "ABYSS" then
      naturalTerrain.drawForegroundCanopies(currentTheme, cam, player, t)
    end
  else
    if currentTheme ~= "ABYSS" then
      naturalTerrain.drawForegroundCanopies(currentTheme, cam, player, 1.0)
    end
  end
end

function environment.clearStructureCache()
  structureRenderer.clearCache()
end

function environment.render(cam, tFrame, player, activeBoss)
  local elapsed = math_max(0, math_min(6, tFrame - lastEnvFrame))
  lastEnvFrame = tFrame
  transitionProgress = math_min(1, transitionProgress + elapsed / transitionDuration)
  local t = transitionProgress * transitionProgress * (3 - 2 * transitionProgress)

  local isCrossfading = (transitionProgress < 1 and graphicsQuality.config().enableCrossfade)
  naturalTerrain.beginFrame(isCrossfading and 1 or 2)
  if isCrossfading then
    renderArena(previousTheme, cam, tFrame, player, activeBoss, NO_BUILD_OPTS)
    structureRenderer.drawGroundShadows(previousTheme, cam, 1 - t)
    renderIncomingArena(currentTheme, t, cam, tFrame, player, activeBoss)
    structureRenderer.drawGroundShadows(currentTheme, cam, t)
  else
    transitionProgress = 1
    if transitionCanvas then
      transitionCanvas:release()
      transitionCanvas = nil
      transW, transH = 0, 0
    end
    renderArena(currentTheme, cam, tFrame, player, activeBoss)
    structureRenderer.drawGroundShadows(currentTheme, cam, 1.0)
  end
  naturalTerrain.endFrame()

  if bloodCount > 0 and not (currentTheme == "ABYSS" and transitionProgress >= 1) then
    local left = cam.x - 32
    local right = cam.x + cam.camViewW + 32
    local top = cam.y - 32
    local bottom = cam.y + cam.camViewH + 32
    local alphaMul = (currentTheme == "ABYSS" and transitionProgress < 1) and (1 - t) or 1
    love.graphics.setShader()
    love.graphics.setBlendMode("alpha", "alphamultiply")
    for i = 0, bloodCount - 1 do
      local b = bloodSplats[((bloodHead - 1 + i) % MAX_BLOOD_SPLATS) + 1]
      if b.x >= left and b.x <= right and b.y >= top and b.y <= bottom then
        love.graphics.setColor(b.cr, b.cg, b.cb, b.ca * alphaMul)
        love.graphics.circle("fill", b.x, b.y, b.r, 18)
      end
    end
  end

  if transitionProgress < 1 then
    renderAtmosphere(previousTheme, 1 - t, cam, tFrame)
    renderAtmosphere(currentTheme, t, cam, tFrame)
  else
    renderAtmosphere(currentTheme, 1, cam, tFrame)
  end
end

return environment
