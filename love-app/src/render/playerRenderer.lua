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

function M.drawPlayerAura(player, frameCount)
  if not player or ((player.auraLvl or 0) <= 0 and not player.evolvedAura) then return end

  local isEvolved = not not player.evolvedAura
  local baseRadius = (isEvolved and 150 or 65) + (player.auraLvl or 0) * 18
  local breathing = math_sin(frameCount * 0.05) * 2.5
  local auraRadius = math_max(10, baseRadius + breathing)

  vg.push()
  vg.translate(player.x, player.y)

  -- 1. Celestial Light Field
  vg.setFillGradient(getAuraGradient(isEvolved, auraRadius))
  vg.fillCircle(0, 0, auraRadius)

  -- 2. Outer Thin Rim
  vg.setStrokeColor(isEvolved and "rgba(241, 196, 15, 0.28)" or "rgba(241, 196, 15, 0.18)")
  vg.setLineWidth(isEvolved and 1.6 or 1.0)
  vg.strokeCircle(0, 0, auraRadius)

  -- 3. Inner Dashed Rune Ring & 4 Rotating Cardinal Nodes
  local innerRingR = auraRadius * (isEvolved and 0.82 or 0.86)
  vg.setStrokeColor(isEvolved and "rgba(255, 215, 0, 0.14)" or "rgba(241, 196, 15, 0.09)")
  vg.setLineWidth(0.8)
  vg.setLineDash({ 3, 9 })
  vg.strokeCircle(0, 0, innerRingR)
  vg.setLineDash(nil)

  local cardAngle = frameCount * 0.008
  vg.setFillColor(isEvolved and "rgba(255, 235, 150, 0.35)" or "rgba(241, 196, 15, 0.25)")
  for k = 0, 3 do
    local ang = cardAngle + (k * math_pi / 2)
    vg.fillCircle(math_cos(ang) * auraRadius, math_sin(ang) * auraRadius, isEvolved and 2.2 or 1.5)
  end

  -- 4. Purification Tick Wave
  if player.auraTickFlash and player.auraTickFlash > 0.01 then
    local flashProgress = 1 - player.auraTickFlash
    local waveRadius = auraRadius * (0.25 + flashProgress * 0.75)
    local waveAlpha = player.auraTickFlash * (isEvolved and 0.35 or 0.22)
    if isEvolved then
      vg.setStrokeColor({ 1, 235 / 255, 150 / 255, waveAlpha })
    else
      vg.setStrokeColor({ 241 / 255, 196 / 255, 15 / 255, waveAlpha })
    end
    vg.setLineWidth(1.6)
    vg.strokeCircle(0, 0, waveRadius)
  end

  -- 5. Floating Divine Sparks
  local sparkCount = isEvolved and 4 or 2
  for s = 0, sparkCount - 1 do
    local seed = s * 73.13
    local sparkDist = ((frameCount * 0.45 + seed * 19) % (auraRadius * 0.72)) + 14
    local sparkAng = seed + math_sin(frameCount * 0.015 + s) * 0.6
    local sx = math_cos(sparkAng) * sparkDist
    local sy = math_sin(sparkAng) * sparkDist - ((frameCount * 0.3 + seed) % 18)
    local lifeRatio = sparkDist / (auraRadius * 0.72)
    local sparkAlpha = math_sin(lifeRatio * math_pi) * (isEvolved and 0.32 or 0.20)
    if sparkAlpha > 0.02 then
      if isEvolved then
        vg.setFillColor({ 1, 250 / 255, 200 / 255, sparkAlpha })
      else
        vg.setFillColor({ 1, 235 / 255, 160 / 255, sparkAlpha })
      end
      vg.fillCircle(sx, sy, isEvolved and 1.4 or 1.0)
    end
  end

  -- 6. Celestial Sanctuary Evolved 8-Point Star Rune
  if isEvolved then
    vg.push()
    vg.rotate(frameCount * 0.003)
    vg.setStrokeColor("rgba(255, 215, 0, 0.06)")
    vg.setLineWidth(0.8)
    local starR = auraRadius * 0.38
    vg.beginPath()
    for p = 0, 7 do
      local a1 = p * math_pi / 4
      local sr = (p % 2 == 0) and starR or (starR * 0.55)
      local px = math_cos(a1) * sr
      local py = math_sin(a1) * sr
      if p == 0 then vg.moveTo(px, py) else vg.lineTo(px, py) end
    end
    vg.closePath()
    vg.stroke()
    vg.pop()
  end

  vg.pop()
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

  vg.setStrokeColor(isEvolved and "rgba(241, 196, 15, 0.28)" or "rgba(52, 152, 219, 0.20)")
  vg.setLineWidth(isEvolved and 2.2 or 1.4)
  vg.strokeCircle(player.x, player.y, orbDist)

  vg.setStrokeColor(isEvolved and "rgba(243, 156, 18, 0.18)" or "rgba(41, 128, 185, 0.14)")
  vg.setLineWidth(1)
  vg.setLineDash({ 4, 8 })
  vg.strokeCircle(player.x, player.y, orbDist + (isEvolved and 6 or 4))
  vg.setLineDash(nil)

  local orbitalAngle = player.orbitalAngle or 0
  if player.orbitals == 3 then
    vg.setStrokeColor(isEvolved and "rgba(241, 196, 15, 0.16)" or "rgba(52, 152, 219, 0.12)")
    vg.setLineWidth(isEvolved and 1.4 or 1.0)
    vg.beginPath()
    for oIdx = 0, 2 do
      local a = orbitalAngle + (oIdx * (TAU / 3))
      local bx = player.x + math_cos(a) * orbDist
      local by = player.y + math_sin(a) * orbDist
      if oIdx == 0 then vg.moveTo(bx, by) else vg.lineTo(bx, by) end
    end
    vg.closePath()
    vg.stroke()
  elseif player.orbitals == 2 then
    vg.setStrokeColor(isEvolved and "rgba(241, 196, 15, 0.14)" or "rgba(52, 152, 219, 0.10)")
    vg.setLineWidth(1.0)
    local a1 = orbitalAngle
    local a2 = orbitalAngle + math_pi
    vg.beginPath()
    vg.moveTo(player.x + math_cos(a1) * orbDist, player.y + math_sin(a1) * orbDist)
    vg.lineTo(player.x + math_cos(a2) * orbDist, player.y + math_sin(a2) * orbDist)
    vg.stroke()
  end

  local bookSprite = getBookSprite(isEvolved)
  local trailLength = isEvolved and 0.36 or 0.22

  for oIdx = 0, player.orbitals - 1 do
    local angle = orbitalAngle + (oIdx * (TAU / player.orbitals))
    local ox = player.x + math_cos(angle) * orbDist
    local oy = player.y + math_sin(angle) * orbDist

    for s = 1, 2 do
      local tAngle = angle - (trailLength * (s / 2))
      local tx = player.x + math_cos(tAngle) * orbDist
      local ty = player.y + math_sin(tAngle) * orbDist
      local alpha = (1 - s / 2.5) * (isEvolved and 0.30 or 0.20)
      if isEvolved then
        vg.setFillColor({ 241 / 255, 196 / 255, 15 / 255, alpha })
      else
        vg.setFillColor({ 0, 206 / 255, 201 / 255, alpha })
      end
      vg.fillCircle(tx, ty, (isEvolved and 5.5 or 4.0) * (1 - s / 2.5))
    end

    love.graphics.setShader()
    love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(bookSprite, ox, oy, angle + math_pi * 0.5, 0.5, 0.5, 64, 64)
    love.graphics.setBlendMode("alpha", "alphamultiply")
  end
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
end

function M.onLowMemory()
  if heroSpriteCanvas then
    heroSpriteCanvas:release()
    heroSpriteCanvas = nil
  end
  M.invalidateHeroCache()
end

function M.getOrBakeHeroCanvas(player, heroKey, frameCount, bullets, matchIntroActive, isDying, isDead, fallProgress, evaporateProgress, cinemaStasis)
  if not player or isDying or isDead or matchIntroActive
    or (fallProgress or 0) > 0 or (evaporateProgress or 0) > 0 then
    return nil, 0, 0
  end

  local dpi = graphicsQuality.isLowQuality() and 1 or 2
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

  local hs = populateHeroState(player, heroKey, frameCount, bullets, false, false, false, 0, 0, false, cinemaStasis)
  local animTick = math_floor(frameCount or 0)
  local facing = hs.facing or 1
  local moving = hs.isMoving == true
  local walkQ = moving and math_floor((hs.walkCycle or 0) * 16) or 0
  local stasis = not not cinemaStasis

  local flags =
      (hs.evolvedHammer and 1 or 0)
    + (hs.evolvedSword and 2 or 0)
    + (hs.evolvedStaff and 4 or 0)
    + (hs.evolvedPotion and 8 or 0)
    + (hs.evolvedAxe and 16 or 0)
    + (hs.evolvedAura and 32 or 0)
    + (hs.evolvedOrbitals and 64 or 0)
    + (hs.isHammerAttacking and 128 or 0)
    + (hs.isStaffCasting and 256 or 0)
    + (hs.isSwordAttacking and 512 or 0)
    + (hs.isThrowingPotion and 1024 or 0)
    + (hs.isAlchemistSkill and 2048 or 0)
    + (hs.isDashing and 4096 or 0)
    + (hs.isPhasing and 8192 or 0)
    + (hs.isBerserk and 16384 or 0)
    + (((hs.ignisBeamTimer or 0) > 0) and 32768 or 0)
    + (hs.isRetaliating and 65536 or 0)
    + (((player.axeCount or 0) > 0) and 131072 or 0)

  local tHash =
      math_floor((player.axeDrawTimer or 0) * 2) * 31
    + math_floor((player.hammerAttackTimer or 0) * 2) * 17
    + math_floor((player.swordAttackTimer or 0) * 2) * 13
    + math_floor((player.potionThrowTimer or 0) * 2) * 7
    + math_floor((player.staffCastTimer or 0) * 2) * 5
    + math_floor(player.ignisBeamTimer or 0) * 3
    + math_floor((player.ignisBeamAngle or 0) * 20) * 29
    + math_floor((player.axeAngle or 0) * 10) * 23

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

  return heroSpriteCanvas, HERO_ANCHOR_X, HERO_ANCHOR_Y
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
    local hc, ax, ay = M.getOrBakeHeroCanvas(player, heroKey, frameCount, bullets, false, false, false, 0, 0, stasis)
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
      lg.draw(hc, tx, ty, 0, 1, 1, ax, ay)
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
