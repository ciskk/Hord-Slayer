-- Environment orchestrator: 8 arenas (7 natural + Abyss), crossfade buffer with stencil, parallax embers & mist.
local naturalTerrain = require("src.render.environment.naturalTerrain")
local abyssArena = require("src.render.environment.abyssArena")
local structureRenderer = require("src.render.environment.structureRenderer")
local bloodPuddles = require("src.render.environment.bloodPuddles")
local arenaObstacles = require("src.world.arenaObstacles")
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
local sandwormWindPhase = 0
local lastWindFrame = nil
local transitionCanvas = nil
local transW, transH = 0, 0

local function getSandwormPhase2Morph(activeBoss)
  if not activeBoss or activeBoss.dead or activeBoss.bossId ~= 5 then return 0.0 end
  local m = activeBoss.morphProgress
  if m == nil then
    m = (activeBoss.phase == 2 or activeBoss.isEnraged) and 1.0 or 0.0
  end
  if m <= 0.001 then return 0.0 end
  if m > 1.0 then m = 1.0 end
  if activeBoss.actionState == "DEATH_COLLAPSE" then
    local dp = activeBoss.deathProgress or 0.0
    if dp > 0.60 then
      local u = math_min(1.0, (dp - 0.60) / 0.25)
      m = m * (1.0 - u * u * (3 - 2 * u))
    end
  end
  return m
end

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

local emberTex = nil
local emberBatch = nil
local function ensureEmberBatch()
  if emberBatch then return emberBatch end
  local lg = love.graphics
  local c = lg.newCanvas(16, 16, { msaa = 0, dpiscale = 2 })
  c:setFilter("linear", "linear")
  local prevC = lg.getCanvas()
  local prevSh = lg.getShader()
  local prevB, prevA = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setShader()
  lg.setCanvas(c)
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(1, 1, 1, 1)
  lg.circle("fill", 8, 8, 6, 14)
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  emberTex = c
  emberBatch = lg.newSpriteBatch(emberTex, 64, "stream")
  return emberBatch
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

function environment.getActiveStructureDrawState(fallbackTheme)
  local cur = currentTheme or fallbackTheme
  local prev = previousTheme
  local isCrossfading = (transitionProgress < 1 and prev ~= cur and graphicsQuality.config().enableCrossfade)
  local t = isCrossfading and (transitionProgress * transitionProgress * (3 - 2 * transitionProgress)) or 1.0
  if cur and arenaObstacles.isThemeEnabled(cur) then
    if isCrossfading and prev and not arenaObstacles.isThemeEnabled(prev) then
      return cur, t
    end
    return cur, 1.0
  elseif isCrossfading and prev and arenaObstacles.isThemeEnabled(prev) then
    local a = 1.0 - t
    if a > 0.005 then
      return prev, a
    end
  end
  return nil, 0.0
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
  if tFrame ~= nil then
    lastEnvFrame = tFrame
  end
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

function environment.setTransitionProgress(p, tFrame)
  transitionProgress = math_max(0, math_min(1, p or 1))
  if tFrame ~= nil then
    lastEnvFrame = tFrame
  end
end

function environment.reset(cam, tFrame)
  previousTheme = "CEMETERY"
  currentTheme = "CEMETERY"
  transitionProgress = 1.0
  transitionDuration = 150
  lastEnvFrame = tFrame or 0
  sandwormWindPhase = 0
  lastWindFrame = nil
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

local function renderAtmosphere(theme, opacity, cam, tFrame, activeBoss)
  if opacity <= 0.005 then return end
  local q = graphicsQuality.config()
  local pal = palettes[theme] or palettes.CEMETERY
  local abyss = (theme == "ABYSS")
  local desert = (theme == "DESERT")
  local sandworm = (theme == "SANDWORM")
  local ashlands = (theme == "ASHLANDS")
  local sandwormP2 = sandworm and getSandwormPhase2Morph(activeBoss) or 0
  local windT = (sandwormP2 > 0.25) and math_min(1, (sandwormP2 - 0.25) / 0.75) or 0
  local sandwormWindSpeed = 1.15 + (2.1 - 1.15) * windT
  if sandworm and activeBoss and not activeBoss.dead and activeBoss.bossId == 5 and activeBoss.actionState == "DEATH_COLLAPSE" then
    local dInt = (activeBoss.deathStorm and activeBoss.deathStorm.intensity) or 0
    sandwormWindSpeed = sandwormWindSpeed + 2.4 * dInt
  end
  if sandworm then
    if lastWindFrame == nil or tFrame < lastWindFrame or (tFrame - lastWindFrame) > 60 then
      sandwormWindPhase = tFrame * sandwormWindSpeed
    elseif tFrame > lastWindFrame then
      local df = math_min(6, tFrame - lastWindFrame)
      sandwormWindPhase = sandwormWindPhase + df * sandwormWindSpeed
    end
    lastWindFrame = tFrame
  end
  local maxEmbers = q.ambientEmbers or 0
  local count = abyss and math_min(#ambientEmbers, maxEmbers) or (sandworm and math_min(20, maxEmbers) or (ashlands and math_min(22, maxEmbers) or math_min(16, maxEmbers)))
  local camX, camY = cam.x, cam.y
  local camW, camH = math_max(1, cam.camViewW), math_max(1, cam.camViewH)
  local lg = love.graphics
  local prevSh = lg.getShader()
  local prevB, prevA = lg.getBlendMode()
  if prevSh then lg.setShader() end

  if count > 0 then
    local eb = ensureEmberBatch()
    eb:clear()
    for i = 1, count do
      local s = ambientEmbers[i]
      local isAshFlake = ashlands and (i % 2 == 0)
      local isAshEmber = ashlands and (i % 2 == 1)
      local isSandEmerald = sandworm and (windT > 0) and (i % 4 == 0)
      local floatY = isAshFlake and (s.y + tFrame * 0.26 * s.speed)
        or (isAshEmber and (s.y - tFrame * 0.45 * s.speed)
        or (isSandEmerald and (s.y - tFrame * (0.3 + 0.32 * windT) * s.speed + math_sin(tFrame * 0.045 + s.x) * 4.0 * windT)
        or (s.y - tFrame * 0.3 * s.speed)))
      local sway = math_sin(tFrame * 0.03 + s.y) * 8
      local drift = (abyss or ashlands) and sway or (sandworm and (sandwormWindPhase * s.speed) or (tFrame * (desert and 0.65 or 0.15) * s.speed))
      local sx = camX + (((s.x + drift) - camX * s.speed) % camW + camW) % camW
      local sy = camY + ((floatY - camY * s.speed) % camH + camH) % camH
      local pulse = math_sin(tFrame * 0.05 + s.x) * 0.35 + 0.65
      if isAshFlake then
        local a = s.alpha * pulse * 0.46 * opacity
        local sc = (s.r * 0.85) / 6
        eb:setColor(0.78 * a, 0.75 * a, 0.72 * a, a)
        eb:add(sx, sy, 0, sc, sc, 8, 8)
      elseif isAshEmber then
        local a = s.alpha * pulse * 0.62 * opacity
        local sc = (s.r * 0.9) / 6
        eb:setColor(1.0 * a, 0.56 * a, 0.22 * a, a)
        eb:add(sx, sy, 0, sc, sc, 8, 8)
      elseif isSandEmerald then
        local a = s.alpha * pulse * (0.42 + 0.34 * windT) * opacity
        local er = pal.accentR + (0.267 - pal.accentR) * windT
        local eg = pal.accentG + (0.941 - pal.accentG) * windT
        local eb2 = pal.accentB + (0.361 - pal.accentB) * windT
        eb:setColor(er * a, eg * a, eb2 * a, a)
        eb:add(sx, sy, -0.24, (s.r * (2.5 + 0.8 * windT)) / 6, (s.r * 0.44) / 6, 8, 8)
        local a2 = a * 0.62 * windT
        local sc2 = math_max(0.65, s.r * 0.52) / 6
        eb:setColor(0.76 * a2, 1.0 * a2, 0.82 * a2, a2)
        eb:add(sx, sy, 0, sc2, sc2, 8, 8)
      else
        local baseMult = abyss and 1 or (sandworm and (0.42 + 0.12 * windT) or 0.3)
        local a = s.alpha * pulse * baseMult * opacity
        if sandworm and windT > 0 then
          local dr = pal.accentR * (1 - 0.18 * windT)
          local dg = pal.accentG * (1 - 0.14 * windT)
          local db = pal.accentB * (1 - 0.22 * windT)
          eb:setColor(dr * a, dg * a, db * a, a)
          eb:add(sx, sy, -0.22 - 0.04 * windT, (s.r * (2.8 + 0.7 * windT)) / 6, (s.r * 0.36) / 6, 8, 8)
        else
          eb:setColor(pal.accentR * a, pal.accentG * a, pal.accentB * a, a)
          if sandworm then
            eb:add(sx, sy, -0.22, (s.r * 2.8) / 6, (s.r * 0.36) / 6, 8, 8)
          elseif desert then
            eb:add(sx, sy, -0.18, (s.r * 2.2) / 6, (s.r * 0.35) / 6, 8, 8)
          else
            local sc = (s.r * (abyss and 1.5 or 0.7)) / 6
            eb:add(sx, sy, 0, sc, sc, 8, 8)
          end
        end
      end
    end
    if eb:getCount() > 0 then
      lg.setBlendMode("alpha", "premultiplied")
      lg.setColor(1, 1, 1, 1)
      lg.draw(eb)
    end
  end

  local mr, mg, mb, ma = vg.hex(pal.mist, opacity)
  if sandworm and sandwormP2 > 0.001 then
    local pm = sandwormP2 * sandwormP2 * (3 - 2 * sandwormP2)
    if graphicsQuality.isDynamicLightingEnabled() then
      mr = mr + (0.34 - mr) * pm
      mg = mg + (0.50 - mg) * pm
      mb = mb + (0.28 - mb) * pm
      ma = ma + (0.055 * opacity - ma) * pm
    else
      mr = mr + (0.11 - mr) * pm
      mg = mg + (0.16 - mg) * pm
      mb = mb + (0.10 - mb) * pm
      ma = ma + (0.22 * opacity - ma) * pm
    end
  end
  lg.setBlendMode("alpha", "alphamultiply")
  lg.setColor(mr, mg, mb, ma)
  lg.rectangle("fill", camX, camY, camW, camH)
  lg.setBlendMode(prevB, prevA)
  if prevSh then lg.setShader(prevSh) end
  lg.setColor(1, 1, 1, 1)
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
    renderAtmosphere(previousTheme, 1 - t, cam, tFrame, activeBoss)
    renderAtmosphere(currentTheme, t, cam, tFrame, activeBoss)
  else
    renderAtmosphere(currentTheme, 1, cam, tFrame, activeBoss)
  end
end

return environment
