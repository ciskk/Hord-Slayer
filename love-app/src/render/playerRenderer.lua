-- Player Renderer: Auras, cached 128x128 Orbital Tomes, Kragdor Spinning Axes, Roar Ring, and Hero Model wrapper.
local vg = require("src.render.vg")
local graphicsQuality = require("src.core.graphicsQuality")
local worldPipeline = require("src.render.worldPipeline")
local heroIndex = require("src.render.heroes.index")
local kragdorAxes = require("src.render.kragdorAxes")
local kragdorUlt = require("src.render.kragdorUlt")
local deathAnimation = require("src.render.deathAnimation")

local math_sin = math.sin
local math_cos = math.cos
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local auraGradCache = {}

local function getAuraGradient(isEvolved, radius)
  local quantRadius = math_floor(radius / 8 + 0.5) * 8
  if quantRadius < 8 then quantRadius = 8 end
  local key = (isEvolved and 1 or 0) * 10000 + quantRadius
  if auraGradCache[key] then return auraGradCache[key] end

  local grad
  if isEvolved then
    grad = vg.radialGradient(0, 0, 4, 0, 0, quantRadius, {
      { 0.00, "rgba(255, 245, 200, 0.22)" },
      { 0.20, "rgba(255, 215, 0, 0.14)" },
      { 0.50, "rgba(243, 156, 18, 0.05)" },
      { 0.80, "rgba(241, 196, 15, 0.015)" },
      { 1.00, "rgba(241, 196, 15, 0.00)" }
    })
  else
    grad = vg.radialGradient(0, 0, 4, 0, 0, quantRadius, {
      { 0.00, "rgba(255, 240, 180, 0.16)" },
      { 0.25, "rgba(255, 215, 0, 0.09)" },
      { 0.55, "rgba(241, 196, 15, 0.03)" },
      { 0.85, "rgba(241, 196, 15, 0.008)" },
      { 1.00, "rgba(241, 196, 15, 0.00)" }
    })
  end
  auraGradCache[key] = grad
  return grad
end

local auraCanvasCache = {}
local orbitalRingCache = {}

local function getAuraCanvas(isEvolved)
  local key = isEvolved and 2 or 1
  if auraCanvasCache[key] then return auraCanvasCache[key] end
  local sz = 256
  local cx, cy = 128, 128
  local r = 120
  local c = love.graphics.newCanvas(sz, sz, { msaa = 0, dpiscale = 2 })
  c:setFilter("linear", "linear")
  local lg = love.graphics
  local prevC = lg.getCanvas()
  local prevSh = lg.getShader()
  local prevSx, prevSy, prevSw, prevSh2 = lg.getScissor()
  local prevB, prevA = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setShader()
  lg.setCanvas({ c, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  vg.push()
  vg.setIdentity()
  vg.translate(cx, cy)
  vg.setFillGradient(getAuraGradient(isEvolved, r))
  vg.fillCircle(0, 0, r)
  vg.setFillGradient(nil)
  vg.setStrokeColor(isEvolved and "rgba(241, 196, 15, 0.28)" or "rgba(241, 196, 15, 0.18)")
  vg.setLineWidth(isEvolved and 1.6 or 1.0)
  vg.strokeCircle(0, 0, r)
  local innerRingR = r * (isEvolved and 0.82 or 0.86)
  vg.setStrokeColor(isEvolved and "rgba(255, 215, 0, 0.14)" or "rgba(241, 196, 15, 0.09)")
  vg.setLineWidth(0.8)
  vg.setLineDash({ 3, 9 })
  vg.strokeCircle(0, 0, innerRingR)
  vg.setLineDash(nil)
  vg.pop()
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh2) else lg.setScissor() end
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  auraCanvasCache[key] = c
  return c
end

local function getOrbitalRingCanvas(isEvolved)
  local key = isEvolved and 2 or 1
  if orbitalRingCache[key] then return orbitalRingCache[key] end
  local sz = 220
  local cx, cy = 110, 110
  local orbDist = isEvolved and 88 or 72
  local c = love.graphics.newCanvas(sz, sz, { msaa = 0, dpiscale = 2 })
  c:setFilter("linear", "linear")
  local lg = love.graphics
  local prevC = lg.getCanvas()
  local prevSh = lg.getShader()
  local prevSx, prevSy, prevSw, prevSh2 = lg.getScissor()
  local prevB, prevA = lg.getBlendMode()
  local pr, pg, pb, pa = lg.getColor()
  lg.push("all")
  lg.setScissor()
  lg.setShader()
  lg.setCanvas({ c, stencil = true })
  lg.clear(0, 0, 0, 0)
  lg.origin()
  lg.setBlendMode("alpha", "alphamultiply")
  vg.push()
  vg.setIdentity()
  vg.translate(cx, cy)
  vg.setStrokeColor(isEvolved and "rgba(241, 196, 15, 0.28)" or "rgba(52, 152, 219, 0.20)")
  vg.setLineWidth(isEvolved and 2.2 or 1.4)
  vg.strokeCircle(0, 0, orbDist)
  vg.setStrokeColor(isEvolved and "rgba(243, 156, 18, 0.18)" or "rgba(41, 128, 185, 0.14)")
  vg.setLineWidth(1)
  vg.setLineDash({ 4, 8 })
  vg.strokeCircle(0, 0, orbDist + (isEvolved and 6 or 4))
  vg.setLineDash(nil)
  vg.pop()
  lg.pop()
  if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
  lg.setShader(prevSh)
  if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh2) else lg.setScissor() end
  lg.setBlendMode(prevB, prevA)
  lg.setColor(pr, pg, pb, pa)
  orbitalRingCache[key] = c
  return c
end

function M.drawPlayerAura(player, frameCount)
  if not player or ((player.auraLvl or 0) <= 0 and not player.evolvedAura) then return end

  local isEvolved = not not player.evolvedAura
  local baseRadius = (isEvolved and 150 or 65) + (player.auraLvl or 0) * 18
  local breathing = math_sin(frameCount * 0.05) * 2.5
  local auraRadius = math_max(10, baseRadius + breathing)
  local px, py = player.x, player.y
  local effA = vg.getAlpha()
  local lg = love.graphics
  local prevShader = lg.getShader()
  local prevBlend, prevAlphaMode = lg.getBlendMode()
  if prevShader then lg.setShader() end

  -- 1-3. Pre-baked Celestial Light Field + Outer Rim + Inner Dashed Rune Ring (1 premultiplied draw)
  local auraC = getAuraCanvas(isEvolved)
  local sc = auraRadius / 120
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(effA, effA, effA, effA)
  lg.draw(auraC, px, py, 0, sc, sc, 128, 128)

  -- Dynamic overlays in native LÖVE calls (zero shader, zero table allocs)
  lg.setBlendMode("alpha", "alphamultiply")
  local cardAngle = frameCount * 0.008
  if isEvolved then
    lg.setColor(1, 235 / 255, 150 / 255, 0.35 * effA)
  else
    lg.setColor(241 / 255, 196 / 255, 15 / 255, 0.25 * effA)
  end
  local dotR = isEvolved and 2.2 or 1.5
  for k = 0, 3 do
    local ang = cardAngle + (k * math_pi * 0.5)
    lg.circle("fill", px + math_cos(ang) * auraRadius, py + math_sin(ang) * auraRadius, dotR, 8)
  end

  -- 4. Purification Tick Wave
  if player.auraTickFlash and player.auraTickFlash > 0.01 then
    local flashProgress = 1 - player.auraTickFlash
    local waveRadius = auraRadius * (0.25 + flashProgress * 0.75)
    local waveAlpha = player.auraTickFlash * (isEvolved and 0.35 or 0.22) * effA
    if isEvolved then
      lg.setColor(1, 235 / 255, 150 / 255, waveAlpha)
    else
      lg.setColor(241 / 255, 196 / 255, 15 / 255, waveAlpha)
    end
    lg.setLineWidth(1.6)
    lg.circle("line", px, py, waveRadius, 40)
  end

  -- 5. Floating Divine Sparks
  local sparkCount = isEvolved and 4 or 2
  local sparkR = isEvolved and 1.4 or 1.0
  for s = 0, sparkCount - 1 do
    local seed = s * 73.13
    local sparkDist = ((frameCount * 0.45 + seed * 19) % (auraRadius * 0.72)) + 14
    local sparkAng = seed + math_sin(frameCount * 0.015 + s) * 0.6
    local sx = px + math_cos(sparkAng) * sparkDist
    local sy = py + math_sin(sparkAng) * sparkDist - ((frameCount * 0.3 + seed) % 18)
    local lifeRatio = sparkDist / (auraRadius * 0.72)
    local sparkAlpha = math_sin(lifeRatio * math_pi) * (isEvolved and 0.32 or 0.20) * effA
    if sparkAlpha > 0.02 then
      if isEvolved then
        lg.setColor(1, 250 / 255, 200 / 255, sparkAlpha)
      else
        lg.setColor(1, 235 / 255, 160 / 255, sparkAlpha)
      end
      lg.circle("fill", sx, sy, sparkR, 8)
    end
  end

  -- 6. Celestial Sanctuary Evolved 8-Point Star Rune
  if isEvolved then
    lg.push()
    lg.translate(px, py)
    lg.rotate(frameCount * 0.003)
    lg.setColor(1, 215 / 255, 0, 0.06 * effA)
    lg.setLineWidth(0.8)
    local starR = auraRadius * 0.38
    lg.polygon("line",
      starR, 0,
      starR * 0.55 * 0.7071, starR * 0.55 * 0.7071,
      0, starR,
      -starR * 0.55 * 0.7071, starR * 0.55 * 0.7071,
      -starR, 0,
      -starR * 0.55 * 0.7071, -starR * 0.55 * 0.7071,
      0, -starR,
      starR * 0.55 * 0.7071, -starR * 0.55 * 0.7071)
    lg.pop()
  end

  lg.setBlendMode(prevBlend, prevAlphaMode)
  if prevShader then lg.setShader(prevShader) end
  lg.setColor(1, 1, 1, 1)
end

local bookSpriteCache = {}

local function getBookSprite(isEvolved)
  local key = isEvolved and 2 or 1
  if bookSpriteCache[key] then return bookSpriteCache[key] end

  local prevCanvas = love.graphics.getCanvas()
  local off = love.graphics.newCanvas(128, 128, { msaa = 0, dpiscale = 1 })
  off:setFilter("linear", "linear")
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setCanvas({ off, stencil = true })
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setBlendMode("alpha", "alphamultiply")

  vg.push()
  vg.setIdentity()
  vg.scale(2, 2)
  vg.translate(32, 32)

  local bookW = isEvolved and 26 or 22
  local bookH = isEvolved and 18 or 15
  local halfW = bookW / 2
  local halfH = bookH / 2
  local haloRadius = isEvolved and 26 or 20

  local haloGrad = vg.radialGradient(0, 0, 2, 0, 0, haloRadius, {
    { 0, isEvolved and "rgba(241, 196, 15, 0.35)" or "rgba(52, 152, 219, 0.30)" },
    { 1, "rgba(0, 0, 0, 0)" }
  })
  vg.setFillGradient(haloGrad)
  vg.fillCircle(0, 0, haloRadius)

  vg.setFillColor(isEvolved and "#b7791f" or "#1b3a4b")
  vg.beginPath()
  vg.roundRectPath(-halfW - 1, -halfH - 1, bookW + 2, bookH + 2, 2)
  vg.fill()
  vg.setStrokeColor(isEvolved and "#f1c40f" or "#3498db")
  vg.setLineWidth(1)
  vg.stroke()

  local pageGradLeft = vg.linearGradient(-halfW, 0, 0, 0, {
    { 0, "#e8e2d5" },
    { 1, "#fcfbfa" }
  })
  vg.setFillGradient(pageGradLeft)
  vg.beginPath()
  vg.roundRectPath(-halfW, -halfH, halfW - 0.5, bookH, { 2, 0, 0, 2 })
  vg.fill()

  local pageGradRight = vg.linearGradient(0, 0, halfW, 0, {
    { 0, "#fcfbfa" },
    { 1, "#e8e2d5" }
  })
  vg.setFillGradient(pageGradRight)
  vg.beginPath()
  vg.roundRectPath(0.5, -halfH, halfW - 0.5, bookH, { 0, 2, 2, 0 })
  vg.fill()

  vg.setStrokeColor(isEvolved and "rgba(217, 119, 6, 0.45)" or "rgba(41, 128, 185, 0.40)")
  vg.setLineWidth(0.8)
  vg.beginPath()
  vg.moveTo(-halfW + 2, -3); vg.lineTo(-2, -3)
  vg.moveTo(-halfW + 2, 0);  vg.lineTo(-2, 0)
  vg.moveTo(-halfW + 2, 3);  vg.lineTo(-2, 3)
  vg.moveTo(2, -3); vg.lineTo(halfW - 2, -3)
  vg.moveTo(2, 0);  vg.lineTo(halfW - 2, 0)
  vg.moveTo(2, 3);  vg.lineTo(halfW - 2, 3)
  vg.stroke()

  vg.setFillColor(isEvolved and "#78350f" or "#0f172a")
  vg.fillRect(-0.75, -halfH - 1, 1.5, bookH + 2)

  vg.setFillColor(isEvolved and "#fef08a" or "#38bdf8")
  vg.fillRect(-0.75, -4, 1.5, 8)
  vg.fillRect(-3, -2, 6, 1.5)

  vg.setFillColor("#ffffff")
  vg.fillCircle(0, -1.25, 1)

  vg.pop()
  love.graphics.setCanvas(prevCanvas)
  love.graphics.pop()

  bookSpriteCache[key] = off
  return off
end

function M.drawPlayerOrbitals(player)
  if not player or (player.orbitals or 0) <= 0 then return end

  local orbDist = player.evolvedOrbitals and 88 or 72
  local isEvolved = not not player.evolvedOrbitals
  local px, py = player.x, player.y
  local effA = vg.getAlpha()
  local lg = love.graphics
  local prevShader = lg.getShader()
  local prevBlend, prevAlphaMode = lg.getBlendMode()
  if prevShader then lg.setShader() end

  -- Pre-baked solid + outer dashed orbital rings (1 premultiplied draw, zero shader/dash allocs)
  local ringC = getOrbitalRingCanvas(isEvolved)
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(effA, effA, effA, effA)
  lg.draw(ringC, px, py, 0, 1, 1, 110, 110)

  lg.setBlendMode("alpha", "alphamultiply")
  local orbitalAngle = player.orbitalAngle or 0
  if player.orbitals == 3 then
    if isEvolved then
      lg.setColor(241 / 255, 196 / 255, 15 / 255, 0.16 * effA)
    else
      lg.setColor(52 / 255, 152 / 255, 219 / 255, 0.12 * effA)
    end
    lg.setLineWidth(isEvolved and 1.4 or 1.0)
    local a0, a1, a2 = orbitalAngle, orbitalAngle + TAU / 3, orbitalAngle + (TAU * 2) / 3
    lg.polygon("line",
      px + math_cos(a0) * orbDist, py + math_sin(a0) * orbDist,
      px + math_cos(a1) * orbDist, py + math_sin(a1) * orbDist,
      px + math_cos(a2) * orbDist, py + math_sin(a2) * orbDist)
  elseif player.orbitals == 2 then
    if isEvolved then
      lg.setColor(241 / 255, 196 / 255, 15 / 255, 0.14 * effA)
    else
      lg.setColor(52 / 255, 152 / 255, 219 / 255, 0.10 * effA)
    end
    lg.setLineWidth(1.0)
    local a1 = orbitalAngle
    local a2 = orbitalAngle + math_pi
    lg.line(
      px + math_cos(a1) * orbDist, py + math_sin(a1) * orbDist,
      px + math_cos(a2) * orbDist, py + math_sin(a2) * orbDist)
  end

  local bookSprite = getBookSprite(isEvolved)
  local trailLength = isEvolved and 0.36 or 0.22

  -- Draw all trail dots first (alpha), then all books (premultiplied) to minimize blend flips
  for oIdx = 0, player.orbitals - 1 do
    local angle = orbitalAngle + (oIdx * (TAU / player.orbitals))
    for s = 1, 2 do
      local tAngle = angle - (trailLength * (s / 2))
      local tx = px + math_cos(tAngle) * orbDist
      local ty = py + math_sin(tAngle) * orbDist
      local alpha = (1 - s / 2.5) * (isEvolved and 0.30 or 0.20) * effA
      if isEvolved then
        lg.setColor(241 / 255, 196 / 255, 15 / 255, alpha)
      else
        lg.setColor(0, 206 / 255, 201 / 255, alpha)
      end
      lg.circle("fill", tx, ty, (isEvolved and 5.5 or 4.0) * (1 - s / 2.5), 10)
    end
  end

  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(effA, effA, effA, effA)
  for oIdx = 0, player.orbitals - 1 do
    local angle = orbitalAngle + (oIdx * (TAU / player.orbitals))
    local ox = px + math_cos(angle) * orbDist
    local oy = py + math_sin(angle) * orbDist
    lg.draw(bookSprite, ox, oy, angle + math_pi * 0.5, 0.5, 0.5, 64, 64)
  end

  lg.setBlendMode(prevBlend, prevAlphaMode)
  if prevShader then lg.setShader(prevShader) end
  lg.setColor(1, 1, 1, 1)
end

local BARBARIAN_DRAW_MAX = 58
local BARBARIAN_RELEASE_P = 0.60
local axeDrawStateScratch = {}

function M.drawSpinningAxes(player, cCol, frameCount)
  if player and (player.axeDrawTimer or 0) > 0 then
    local drawMax = math_max(1, player.axeDrawMax or BARBARIAN_DRAW_MAX)
    local drawP = math_max(0, math_min(1, 1 - (player.axeDrawTimer / drawMax)))
    if drawP < BARBARIAN_RELEASE_P then
      return
    elseif drawP < 0.86 then
      local spU = (drawP - BARBARIAN_RELEASE_P) / (0.86 - BARBARIAN_RELEASE_P)
      local spE = 1 - (1 - spU) ^ 3
      local fullR = player.axeRadius or 56
      local handR = math_min(fullR, 26.5)
      axeDrawStateScratch.x = player.x
      axeDrawStateScratch.y = player.y
      axeDrawStateScratch.axeCount = player.axeCount
      axeDrawStateScratch.axeRadius = handR + (fullR - handR) * spE
      axeDrawStateScratch.axeScale = player.axeScale
      axeDrawStateScratch.axeAngle = player.axeAngle
      axeDrawStateScratch.berserkTimer = player.berserkTimer
      axeDrawStateScratch.evolvedAxe = player.evolvedAxe
      axeDrawStateScratch.directVector = player.directVector
      axeDrawStateScratch.tFrame = frameCount or 0
      kragdorAxes.draw(axeDrawStateScratch, cCol)
      return
    end
  end
  kragdorAxes.draw(player, cCol)
end

function M.drawPlayerEquipment(player, heroKey, frameCount, matchIntroActive, isDying, isDead, cinemaDimAlpha)
  if matchIntroActive or isDying or isDead then return end
  local dim = (cinemaDimAlpha ~= nil and cinemaDimAlpha < 0.999)
  if dim then
    vg.push()
    vg.mulAlpha(math_max(0, cinemaDimAlpha))
  end
  if heroKey == "BARBARIAN" and (player.berserkTimer or 0) > 0 then
    kragdorUlt.drawRoar(
      player.roarOriginX or player.x,
      player.roarOriginY or player.y,
      kragdorUlt.CFG.duration - player.berserkTimer,
      kragdorUlt.CFG.radius
    )
  end
  M.drawPlayerAura(player, frameCount)
  M.drawPlayerOrbitals(player)
  local charDef = heroIndex.getCharacter(heroKey)
  M.drawSpinningAxes(player, charDef and charDef.color or {}, frameCount)
  if dim then
    vg.pop()
  end
end

local heroStateScratch = {}

local function populateHeroState(player, heroKey, frameCount, bullets, matchIntroActive, isDying, isDead, fallProgress, evaporateProgress, showShadow, cinemaStasis)
  local isIntro = not not matchIntroActive
  local deadOrDying = (not not isDying) or (not not isDead)

  local hammerProgress = -1
  local isHammerAttacking = false
  local isStaffCasting = false
  local isSwordAttacking = false
  local recentSwordProg = nil
  local recentPotionProg = nil
  local isThrowingFromBullet = false

  if not isIntro and not deadOrDying and (player.hammerAttackTimer or 0) > 0 then
    local hMax = math_max(1, player.hammerAttackMax or 32)
    hammerProgress = math_max(0, math_min(1, 1 - (player.hammerAttackTimer / hMax)))
    isHammerAttacking = true
  end

  if not isIntro and not deadOrDying and bullets then
    for i = 1, #bullets do
      local b = bullets[i]
      if b.type == "HAMMER_SLAM" and b.life and b.life > 0 then
        isHammerAttacking = true
        if hammerProgress < 0 and b.maxLife and b.maxLife > 0 then
          hammerProgress = math_max(0, math_min(1, 1 - (b.life / b.maxLife)))
        end
      elseif b.type == "STAFF" and b.life and b.life > 48 then
        isStaffCasting = true
      elseif b.type == "SWORD" and b.life then
        local bMax = b.maxLife or 52
        if b.life > 45 then
          isSwordAttacking = true
        end
        if recentSwordProg == nil and b.life > (bMax - 14) then
          local rawB = math_max(0, math_min(1, (bMax - b.life) / 14))
          recentSwordProg = 0.06 + rawB * 0.40
        end
      elseif b.type == "POTION" and b.life then
        if b.life > 18 then
          isThrowingFromBullet = true
        end
        local bMax = b.maxLife or 24
        if recentPotionProg == nil and b.life > (bMax - 10) then
          local rawB = math_max(0, math_min(1, (bMax - b.life) / 10))
          recentPotionProg = 0.36 + rawB * 0.44
        end
      end
    end
  end

  local throwProgress = nil
  if not isIntro and not deadOrDying then
    if (player.potionThrowTimer or 0) > 0 then
      throwProgress = math_max(0, math_min(1, 1 - (player.potionThrowTimer / (player.potionThrowMax or 24))))
    elseif recentPotionProg ~= nil then
      throwProgress = recentPotionProg
    end
  end

  local swordProgress = nil
  if not isIntro and not deadOrDying then
    if (player.swordAttackTimer or 0) > 0 then
      local rawP = math_max(0, math_min(1, 1 - (player.swordAttackTimer / (player.swordAttackMax or 22))))
      if ((player.swordComboHand or 0) % 2) == 0 then
        swordProgress = 0.04 + rawP * 0.44
      else
        swordProgress = 0.52 + rawP * 0.44
      end
    elseif recentSwordProg ~= nil then
      swordProgress = recentSwordProg
    end
  end

  local fp = fallProgress or (isDead and 1.0 or 0)
  local soulPal = (deathAnimation.HERO_SOUL_PALETTES and (deathAnimation.HERO_SOUL_PALETTES[heroKey] or deathAnimation.HERO_SOUL_PALETTES.KNIGHT)) or { primary = "#e74c3c" }

  local hs = heroStateScratch
  hs.x = player.x
  hs.y = player.y
  hs.facing = player.facing or 1
  if heroKey == "BARBARIAN" then
    if isIntro then
      hs.showDorsalAxe = true
      hs.isAxeOrbiting = false
      hs.axeThrowProgress = nil
    elseif (not deadOrDying) and (player.axeDrawTimer or 0) > 0 and (player.axeCount or 0) > 0 then
      local drawMax = math_max(1, player.axeDrawMax or BARBARIAN_DRAW_MAX)
      local drawP = math_max(0, math_min(1, 1 - (player.axeDrawTimer / drawMax)))
      hs.axeThrowProgress = drawP
      hs.showDorsalAxe = (drawP < 0.22)
      hs.isAxeOrbiting = (drawP >= BARBARIAN_RELEASE_P)
    else
      hs.axeThrowProgress = nil
      hs.showDorsalAxe = false
      hs.isAxeOrbiting = (not deadOrDying) and ((player.axeCount or 0) > 0)
    end
  else
    hs.axeThrowProgress = nil
    hs.showDorsalAxe = false
    hs.isAxeOrbiting = (not isIntro) and (not deadOrDying) and ((player.axeCount or 0) > 0)
  end
  hs.axeAngle = player.axeAngle or 0
  hs.showShadow = showShadow
  hs.scale = 1
  hs.isDying = deadOrDying
  hs.fallProgress = fp
  hs.evaporateProgress = evaporateProgress or 0
  hs.soulColor = soulPal.primary
  hs.isMoving = (isIntro or deadOrDying) and false or (not not player.isMoving)
  hs.walkCycle = (isIntro or deadOrDying) and 0 or (player.walkCycle or 0)
  hs.tFrame = (isIntro or deadOrDying) and 0 or frameCount
  hs.berserkTimer = (isIntro or deadOrDying) and 0 or (player.berserkTimer or 0)
  hs.invisTimer = (isIntro or deadOrDying) and 0 or (player.invisTimer or 0)
  hs.dashDuration = (isIntro or deadOrDying) and 0 or (player.dashDuration or 0)
  hs.dashVx = player.dashVx
  hs.dashVy = player.dashVy
  hs.ignisDashDuration = (isIntro or deadOrDying) and 0 or (player.ignisDashDuration or 0)
  hs.ignisDashVx = player.ignisDashVx
  hs.ignisDashVy = player.ignisDashVy
  hs.ignisBeamTimer = (isIntro or deadOrDying) and 0 or (player.ignisBeamTimer or 0)
  hs.ignisBeamMax = player.ignisBeamMax
  hs.ignisBeamAngle = player.ignisBeamAngle or 0
  hs.staffCastTimer = (isIntro or deadOrDying) and 0 or (player.staffCastTimer or 0)
  hs.isPhasing = (isIntro or deadOrDying) and false or (not not player.isPhasing)
  hs.evolvedPotion = player.evolvedPotion
  hs.evolvedAxe = player.evolvedAxe
  hs.evolvedStaff = player.evolvedStaff
  hs.evolvedSword = player.evolvedSword
  local stasis = not not cinemaStasis
  hs.iFrames = (isIntro or deadOrDying or stasis) and 0 or (player.iFrames or 0)
  hs.isRetaliating = (isIntro or deadOrDying or stasis) and false or nil
  hs.isDashing = (isIntro or deadOrDying) and false or nil
  hs.radius = player.radius or 14
  hs.hammerProgress = hammerProgress
  hs.isHammerAttacking = isHammerAttacking
  hs.evolvedHammer = player.evolvedHammer
  hs.isStaffCasting = isStaffCasting
  hs.swordProgress = swordProgress
  hs.isSwordAttacking = (swordProgress ~= nil) or isSwordAttacking
  hs.potionThrowTimer = (isIntro or deadOrDying) and 0 or (player.potionThrowTimer or 0)
  hs.throwProgress = (isIntro or deadOrDying) and nil or throwProgress
  hs.alchemistSkillTimer = (isIntro or deadOrDying) and 0 or (player.alchemistSkillTimer or 0)
  hs.isThrowingPotion = (isIntro or deadOrDying) and false or (((player.potionThrowTimer or 0) > 0) or isThrowingFromBullet)
  hs.isAlchemistSkill = (isIntro or deadOrDying) and false or ((player.alchemistSkillTimer or 0) > 0)
  hs.effectHeadroom = player.effectHeadroom
  return hs
end

-- =========================================================================
-- SHARED 2x HiDPI 60Hz HERO SPRITE CACHE (world draw + silhouette shadow)
-- Zero-GC scalar key tracking; blits in 1 GPU draw call per frame!
-- =========================================================================
local HERO_CANVAS_W = 160
local HERO_CANVAS_H = 160
local HERO_ANCHOR_X = 80
local HERO_ANCHOR_Y = 92
local heroSpriteCanvas = nil
local HERO_ATLAS_COLS = 4
local HERO_ATLAS_ROWS = 5
local HERO_ATLAS_W = HERO_CANVAS_W * HERO_ATLAS_COLS
local HERO_ATLAS_H = HERO_CANVAS_H * HERO_ATLAS_ROWS
local heroPoseAtlas = nil
local atlasQuads = {}
local atlasCellBaked = {}
local atlasHero = nil
local atlasDpi = -1
local atlasStaticMask = -1

for idx = 0, (HERO_ATLAS_COLS * HERO_ATLAS_ROWS) - 1 do
  local col = idx % HERO_ATLAS_COLS
  local row = math_floor(idx / HERO_ATLAS_COLS)
  atlasQuads[idx] = love.graphics.newQuad(col * HERO_CANVAS_W, row * HERO_CANVAS_H, HERO_CANVAS_W, HERO_CANVAS_H, HERO_ATLAS_W, HERO_ATLAS_H)
  atlasCellBaked[idx] = false
end

local function clearAtlasCells()
  for idx = 0, (HERO_ATLAS_COLS * HERO_ATLAS_ROWS) - 1 do
    atlasCellBaked[idx] = false
  end
end

local lastKeyHero = nil
local lastKeyDpi = -1
local lastKeyTick = -1
local lastKeyFacing = 0
local lastKeyMoving = false
local lastKeyWalkQ = -1
local lastKeyFlags = -1
local lastKeyTimersHash = -1
local lastKeyCinemaStasis = false

function M.invalidateHeroCache()
  lastKeyHero = nil
  lastKeyTick = -1
  atlasHero = nil
  atlasStaticMask = -1
  clearAtlasCells()
end

function M.onLowMemory()
  if heroSpriteCanvas then
    heroSpriteCanvas:release()
    heroSpriteCanvas = nil
  end
  if heroPoseAtlas then
    heroPoseAtlas:release()
    heroPoseAtlas = nil
  end
  for k, c in pairs(auraCanvasCache) do
    c:release()
    auraCanvasCache[k] = nil
  end
  for k, c in pairs(orbitalRingCache) do
    c:release()
    orbitalRingCache[k] = nil
  end
  M.invalidateHeroCache()
end

function M.getOrBakeHeroCanvas(player, heroKey, frameCount, bullets, matchIntroActive, isDying, isDead, fallProgress, evaporateProgress, cinemaStasis)
  if not player or isDying or isDead or matchIntroActive
    or (fallProgress or 0) > 0 or (evaporateProgress or 0) > 0 then
    return nil, 0, 0, nil, 1
  end

  local dpi = graphicsQuality.isLowQuality() and 1 or 2
  local hs = populateHeroState(player, heroKey, frameCount, bullets, false, false, false, 0, 0, false, cinemaStasis)
  local facing = (hs.facing and hs.facing < 0) and -1 or 1
  local moving = hs.isMoving == true
  local stasis = not not cinemaStasis

  local staticMask =
      (hs.evolvedHammer and 1 or 0)
    + (hs.evolvedSword and 2 or 0)
    + (hs.evolvedStaff and 4 or 0)
    + (hs.evolvedPotion and 8 or 0)
    + (hs.evolvedAxe and 16 or 0)
    + (hs.evolvedAura and 32 or 0)
    + (hs.evolvedOrbitals and 64 or 0)
    + (((player.axeCount or 0) > 0) and 128 or 0)

  local hasTransientPose = stasis or ((hs.berserkTimer or 0) > 0) or ((hs.invisTimer or 0) > 0)
  if not hasTransientPose then
    if heroKey == "MAGE" then
      hasTransientPose = ((hs.ignisBeamTimer or 0) > 0) or ((hs.ignisDashDuration or 0) > 0)
    elseif heroKey == "KNIGHT" then
      hasTransientPose = hs.isHammerAttacking or ((hs.hammerAttackTimer or 0) > 0) or ((hs.dashDuration or 0) > 0) or hs.isRetaliating or ((hs.iFrames or 0) > 12)
    elseif heroKey == "ROGUE" then
      hasTransientPose = hs.isSwordAttacking or ((hs.swordAttackTimer or 0) > 0) or hs.isPhasing
    elseif heroKey == "BARBARIAN" then
      hasTransientPose = hs.isBerserk or ((player.axeDrawTimer or 0) > 0)
    elseif heroKey == "ALCHEMIST" then
      hasTransientPose = hs.isThrowingPotion or ((hs.potionThrowTimer or 0) > 0) or hs.isAlchemistSkill or ((hs.alchemistSkillTimer or 0) > 0)
    end
  end

  -- Fast Path: 4x5 pose atlas (0..11 walk, 12..15 idle, 16..19 MAGE staff-casting walk)
  if not hasTransientPose then
    if heroPoseAtlas and atlasDpi ~= dpi then
      heroPoseAtlas:release()
      heroPoseAtlas = nil
      atlasHero = nil
    end
    if not heroPoseAtlas then
      heroPoseAtlas = love.graphics.newCanvas(HERO_ATLAS_W, HERO_ATLAS_H, { msaa = 0, dpiscale = dpi })
      heroPoseAtlas:setFilter("linear", "linear")
      atlasDpi = dpi
      atlasHero = nil
    end
    if atlasHero ~= heroKey or atlasStaticMask ~= staticMask then
      atlasHero = heroKey
      atlasStaticMask = staticMask
      clearAtlasCells()
    end

    local isMageCast = (heroKey == "MAGE") and (hs.isStaffCasting or ((hs.staffCastTimer or 0) > 0))
    local cellIdx
    if isMageCast then
      local wc = (hs.walkCycle or 0) % TAU
      cellIdx = 16 + (math_floor((wc / TAU) * 4) % 4)
    elseif moving then
      local wc = (hs.walkCycle or 0) % TAU
      cellIdx = math_floor((wc / TAU) * 12) % 12
    else
      cellIdx = 12 + (math_floor((frameCount or 0) / 8) % 4)
    end

    if not atlasCellBaked[cellIdx] then
      local col = cellIdx % HERO_ATLAS_COLS
      local row = math_floor(cellIdx / HERO_ATLAS_COLS)
      local ox = col * HERO_CANVAS_W
      local oy = row * HERO_CANVAS_H
      local lg = love.graphics
      local prevC = lg.getCanvas()
      local prevShader = lg.getShader()
      local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
      local prevBlend, prevAlphaMode = lg.getBlendMode()
      local pr, pg, pb, pa = lg.getColor()

      lg.push("all")
      lg.setShader()
      lg.setCanvas({ heroPoseAtlas, stencil = true })
      lg.origin()
      lg.setScissor(ox, oy, HERO_CANVAS_W, HERO_CANVAS_H)
      lg.clear(0, 0, 0, 0)
      lg.setBlendMode("alpha", "alphamultiply")

      vg.push()
      vg.setIdentity()
      hs.x = ox + HERO_ANCHOR_X
      hs.y = oy + HERO_ANCHOR_Y
      hs.facing = 1
      hs.showShadow = false
      -- Explicitly clear cross-hero attack states so atlas cells stay pristine
      hs.isHammerAttacking = false
      hs.hammerAttackTimer = 0
      hs.isSwordAttacking = false
      hs.swordAttackTimer = 0
      hs.isThrowingPotion = false
      hs.potionThrowTimer = 0
      hs.isAlchemistSkill = false
      hs.alchemistSkillTimer = 0
      if cellIdx >= 16 then
        hs.isMoving = true
        hs.isStaffCasting = true
        hs.staffCastTimer = 10
        hs.walkCycle = ((cellIdx - 16 + 0.5) / 4) * TAU
        hs.frameCount = (cellIdx - 16) * 4
      elseif cellIdx < 12 then
        hs.isMoving = true
        hs.isStaffCasting = false
        hs.staffCastTimer = 0
        hs.walkCycle = ((cellIdx + 0.5) / 12) * TAU
        hs.frameCount = cellIdx * 4
      else
        hs.isMoving = false
        hs.isStaffCasting = false
        hs.staffCastTimer = 0
        hs.walkCycle = 0
        hs.frameCount = (cellIdx - 12) * 8
      end
      hs.tFrame = hs.frameCount
      heroIndex.renderHeroModel(heroKey, hs)
      vg.pop()

      lg.pop()
      if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
      lg.setShader(prevShader)
      if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
      lg.setBlendMode(prevBlend, prevAlphaMode)
      lg.setColor(pr, pg, pb, pa)
      atlasCellBaked[cellIdx] = true
    end

    return heroPoseAtlas, HERO_ANCHOR_X, HERO_ANCHOR_Y, atlasQuads[cellIdx], facing
  end

  -- Dynamic 30Hz Fallback Path for transient attacks/casts/dashes/stasis
  if heroSpriteCanvas and lastKeyDpi ~= dpi then
    heroSpriteCanvas:release()
    heroSpriteCanvas = nil
    lastKeyHero = nil
  end
  if not heroSpriteCanvas then
    heroSpriteCanvas = love.graphics.newCanvas(HERO_CANVAS_W, HERO_CANVAS_H, { msaa = 0, dpiscale = dpi })
    heroSpriteCanvas:setFilter("linear", "linear")
    lastKeyDpi = dpi
    lastKeyHero = nil
  end

  local animTick = math_floor((frameCount or 0) * 0.5)
  local walkQ = moving and math_floor((hs.walkCycle or 0) * 3) or 0

  local flags = staticMask
    + (hs.isHammerAttacking and 256 or 0)
    + (hs.isStaffCasting and 512 or 0)
    + (hs.isSwordAttacking and 1024 or 0)
    + (hs.isThrowingPotion and 2048 or 0)
    + (hs.isAlchemistSkill and 4096 or 0)
    + (hs.isDashing and 8192 or 0)
    + (hs.isPhasing and 16384 or 0)
    + (hs.isBerserk and 32768 or 0)
    + (((hs.ignisBeamTimer or 0) > 0) and 65536 or 0)
    + (hs.isRetaliating and 131072 or 0)

  local tHash =
      math_floor((player.axeDrawTimer or 0) * 0.5) * 31
    + math_floor((player.hammerAttackTimer or 0) * 0.5) * 17
    + math_floor((player.swordAttackTimer or 0) * 0.5) * 13
    + math_floor((player.potionThrowTimer or 0) * 0.5) * 7
    + math_floor((player.staffCastTimer or 0) * 0.5) * 5
    + math_floor((player.ignisBeamTimer or 0) * 0.5) * 3
    + math_floor((player.ignisBeamAngle or 0) * 10) * 29
    + math_floor((player.axeAngle or 0) * 6) * 23

  if lastKeyHero ~= heroKey or lastKeyTick ~= animTick or lastKeyFacing ~= facing
    or lastKeyMoving ~= moving or lastKeyWalkQ ~= walkQ or lastKeyFlags ~= flags
    or lastKeyTimersHash ~= tHash or lastKeyCinemaStasis ~= stasis then
    local lg = love.graphics
    local prevC = lg.getCanvas()
    local prevShader = lg.getShader()
    local prevSx, prevSy, prevSw, prevSh = lg.getScissor()
    local prevBlend, prevAlphaMode = lg.getBlendMode()
    local pr, pg, pb, pa = lg.getColor()

    lg.push("all")
    lg.setScissor()
    lg.setShader()
    lg.setCanvas({ heroSpriteCanvas, stencil = true })
    lg.clear(0, 0, 0, 0)
    lg.origin()
    lg.setBlendMode("alpha", "alphamultiply")

    vg.push()
    vg.setIdentity()
    hs.x = HERO_ANCHOR_X
    hs.y = HERO_ANCHOR_Y
    hs.showShadow = false
    hs.frameCount = animTick * 2
    hs.tFrame = hs.frameCount
    heroIndex.renderHeroModel(heroKey, hs)
    vg.pop()

    lg.pop()
    if prevC then lg.setCanvas({ prevC, stencil = true }) else lg.setCanvas() end
    lg.setShader(prevShader)
    if prevSx then lg.setScissor(prevSx, prevSy, prevSw, prevSh) else lg.setScissor() end
    lg.setBlendMode(prevBlend, prevAlphaMode)
    lg.setColor(pr, pg, pb, pa)

    lastKeyHero = heroKey
    lastKeyTick = animTick
    lastKeyFacing = facing
    lastKeyMoving = moving
    lastKeyWalkQ = walkQ
    lastKeyFlags = flags
    lastKeyTimersHash = tHash
    lastKeyCinemaStasis = stasis
  end

  return heroSpriteCanvas, HERO_ANCHOR_X, HERO_ANCHOR_Y, nil, 1
end

function M.drawPlayerSilhouetteBody(player, heroKey, frameCount, bullets, matchIntroActive, isDying, isDead, fallProgress, evaporateProgress)
  if not player then return end
  local hs = populateHeroState(player, heroKey, frameCount, bullets, matchIntroActive, isDying, isDead, fallProgress, evaporateProgress, false)
  vg.push()
  heroIndex.renderHeroModel(heroKey, hs)
  vg.pop()
end

function M.drawPlayerCharacter(player, heroKey, frameCount, bullets, matchIntroActive, isDying, isDead, fallProgress, evaporateProgress, cinemaStasis)
  local isIntro = not not matchIntroActive
  local deadOrDying = (not not isDying) or (not not isDead)
  local stasis = not not cinemaStasis

  local isRoaring = heroKey == "BARBARIAN" and (player.berserkTimer or 0) > (kragdorUlt.CFG.duration - kragdorUlt.CFG.poseDuration)
  local isHolyCharge = heroKey == "KNIGHT" and (player.dashDuration or 0) > 0
  local isFireStep = heroKey == "MAGE" and ((player.ignisDashDuration or 0) > 0 or (player.ignisBeamTimer or 0) > 0)
  local isInvulnBlink = (not isIntro) and (not deadOrDying) and (not stasis) and (not isRoaring) and (not isHolyCharge) and (not isFireStep)
    and ((player.iFrames or 0) > 0) and (math_floor(player.iFrames / 4) % 2 == 0)

  local useSil = (graphicsQuality.getShadowMode() == "silhouette") and worldPipeline.hasGroundShadowsPass()
  local showShadow = graphicsQuality.isMobShadowsEnabled() and (not useSil)

  if not isIntro and not deadOrDying then
    local hc, ax, ay, quad, flipX = M.getOrBakeHeroCanvas(player, heroKey, frameCount, bullets, false, false, false, 0, 0, stasis)
    if hc then
      local lg = love.graphics
      local effA = vg.getAlpha() * (isInvulnBlink and 0.35 or 1.0)
      local tx, ty = vg.transformPoint(player.x, player.y)
      local prevShader = lg.getShader()
      local prevBlend, prevAlphaMode = lg.getBlendMode()
      if prevShader then lg.setShader() end
      if showShadow then
        lg.setBlendMode("alpha", "alphamultiply")
        lg.setColor(0, 0, 0, 0.45 * effA)
        lg.ellipse("fill", tx, ty + 15, 14, 6, 20)
      end
      lg.setBlendMode("alpha", "premultiplied")
      lg.setColor(effA, effA, effA, effA)
      if quad then
        lg.draw(hc, quad, tx, ty, 0, flipX or 1, 1, ax, ay)
      else
        lg.draw(hc, tx, ty, 0, 1, 1, ax, ay)
      end
      lg.setBlendMode(prevBlend, prevAlphaMode)
      if prevShader then lg.setShader(prevShader) end
      lg.setColor(1, 1, 1, 1)
      return
    end
  end

  vg.push()
  if isInvulnBlink then
    vg.setAlpha(0.35)
  end

  local hs = populateHeroState(player, heroKey, frameCount, bullets, matchIntroActive, isDying, isDead, fallProgress, evaporateProgress, showShadow, stasis)
  heroIndex.renderHeroModel(heroKey, hs)

  vg.pop()
end

return M
