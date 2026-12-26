-- Environment orchestrator: 8 arenas (7 natural + Abyss), crossfade buffer with stencil, parallax embers & mist.
local naturalTerrain = require("src.render.environment.naturalTerrain")
local abyssArena = require("src.render.environment.abyssArena")
local structureRenderer = require("src.render.environment.structureRenderer")
local bloodPuddles = require("src.render.environment.bloodPuddles")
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

function environment.clearBloodSplats()
  bloodPuddles.clear()
end

function environment.getBloodSplatCount()
  return bloodPuddles.getCount()
end

function environment.getBloodVariantCount()
  return bloodPuddles.getVariantCount()
end

function environment.resolveEnemyBloodType(baseType, opts)
  return bloodPuddles.resolveEnemyBloodType(baseType, opts)
end

function environment.updateBloodSplats(dt)
  bloodPuddles.update(dt)
end

function environment.addBloodSplat(x, y, color, activeBoss, opts)
  if not graphicsQuality.isBloodPuddlesEnabled() then return end
  if currentTheme == "ABYSS" then return end
  if activeBoss and (activeBoss.isFinalBoss or activeBoss.arenaCenterX ~= nil) then
    return
  end
  bloodPuddles.add(x, y, color, opts)
end

local palettes = {}

function environment.init(soilShader, whiteImg)
  naturalTerrain.init(soilShader, whiteImg)
  bloodPuddles.init(whiteImg)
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

function environment.getTransitionState()
  return previousTheme, currentTheme, transitionProgress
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

function environment.advanceTransition(dt60)
  if transitionProgress < 1 and (dt60 or 0) > 0 then
    transitionProgress = math_min(1, transitionProgress + dt60 / math_max(1, transitionDuration))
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
  local sandworm = (theme == "SANDWORM")
  local ashlands = (theme == "ASHLANDS")
  local maxEmbers = q.ambientEmbers or 0
  local count = abyss and math_min(#ambientEmbers, maxEmbers) or (sandworm and math_min(20, maxEmbers) or (ashlands and math_min(22, maxEmbers) or math_min(16, maxEmbers)))
  local camX, camY = cam.x, cam.y
  local camW, camH = math_max(1, cam.camViewW), math_max(1, cam.camViewH)

  vg.reset()
  for i = 1, count do
    local s = ambientEmbers[i]
    local isAshFlake = ashlands and (i % 2 == 0)
    local isAshEmber = ashlands and (i % 2 == 1)
    local floatY = isAshFlake and (s.y + tFrame * 0.26 * s.speed)
      or (isAshEmber and (s.y - tFrame * 0.45 * s.speed) or (s.y - tFrame * 0.3 * s.speed))
    local sway = math_sin(tFrame * 0.03 + s.y) * 8
    local drift = (abyss or ashlands) and sway or (tFrame * (sandworm and 1.15 or (desert and 0.65 or 0.15)) * s.speed)
    local sx = (((s.x + drift) - camX * s.speed) % camW + camW) % camW
    local sy = ((floatY - camY * s.speed) % camH + camH) % camH
    local pulse = math_sin(tFrame * 0.05 + s.x) * 0.35 + 0.65
    if isAshFlake then
      local a = s.alpha * pulse * 0.46 * opacity
      vg.setFillColor(0.78, 0.75, 0.72, a)
      vg.fillCircle(camX + sx, camY + sy, s.r * 0.85, 8)
    elseif isAshEmber then
      local a = s.alpha * pulse * 0.62 * opacity
      vg.setFillColor(1.0, 0.56, 0.22, a)
      vg.fillCircle(camX + sx, camY + sy, s.r * 0.9, 8)
    else
      local baseMult = abyss and 1 or (sandworm and 0.42 or 0.3)
      local a = s.alpha * pulse * baseMult * opacity
      vg.setFillColor(pal.accentR, pal.accentG, pal.accentB, a)
      if sandworm then
        vg.fillEllipse(camX + sx, camY + sy, s.r * 2.8, s.r * 0.36, -0.22, 10)
      elseif desert then
        vg.fillEllipse(camX + sx, camY + sy, s.r * 2.2, s.r * 0.35, -0.18, 10)
      else
        vg.fillCircle(camX + sx, camY + sy, s.r * (abyss and 1.5 or 0.7), 10)
      end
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

  if graphicsQuality.isBloodPuddlesEnabled() and bloodPuddles.getCount() > 0 and not (currentTheme == "ABYSS" and transitionProgress >= 1) then
    local alphaMul = (currentTheme == "ABYSS" and transitionProgress < 1) and (1 - t) or 1
    bloodPuddles.render(cam, alphaMul)
  end

  if transitionProgress < 1 then
    renderAtmosphere(previousTheme, 1 - t, cam, tFrame)
    renderAtmosphere(currentTheme, t, cam, tFrame)
  else
    renderAtmosphere(currentTheme, 1, cam, tFrame)
  end
end

return environment
