-- Unified procedural hero dispatcher (KNIGHT, BARBARIAN, ALCHEMIST, MAGE, ROGUE).
local vg = require("src.render.vg")
local json = require("src.core.json")

local roland = require("src.render.heroes.roland")
local kragdor = require("src.render.heroes.kragdor")
local valeria = require("src.render.heroes.valeria")
local ignis = require("src.render.heroes.ignis")
local kael = require("src.render.heroes.kael")

local math_sin = math.sin
local math_abs = math.abs
local math_min = math.min
local math_pi = math.pi

local M = {
  roland = roland,
  kragdor = kragdor,
  valeria = valeria,
  ignis = ignis,
  kael = kael
}

local charDefs = nil
local function getCharacters()
  if not charDefs then
    local raw = love.filesystem.read("assets/data/characters.json")
    charDefs = json.decode(raw)
  end
  return charDefs
end

function M.getCharacter(heroKey)
  local chars = getCharacters()
  return chars[heroKey] or chars.KNIGHT
end

local heroOptionsScratch = {}

function M.renderHeroModel(heroKey, state, charDefOverride)
  state = state or {}
  local charDef = charDefOverride or M.getCharacter(heroKey)

  local x = state.x or 0
  local y = state.y or 0
  local facing = (state.facing ~= nil) and state.facing or 1
  local scale = (state.scale ~= nil) and state.scale or 1
  local isMoving = not not state.isMoving
  local walkCycle = state.walkCycle or 0
  local tFrame = (state.tFrame ~= nil) and state.tFrame or (state.frameCount or 0)
  local berserkTimer = state.berserkTimer or 0
  local invisTimer = state.invisTimer or 0
  local radius = state.radius or 14
  local dashDuration = state.dashDuration or 0
  local ignisDashDuration = state.ignisDashDuration or 0
  local staffCastTimer = state.staffCastTimer or 0
  local potionThrowTimer = state.potionThrowTimer or 0
  local alchemistSkillTimer = state.alchemistSkillTimer or 0
  local iFrames = state.iFrames or 0

  local isRetaliating = (state.isRetaliating ~= nil) and state.isRetaliating or (iFrames > 12)
  local hammerProgress
  if state.hammerProgress ~= nil then
    hammerProgress = state.hammerProgress
  else
    hammerProgress = state.isHammerAttacking and 0.45 or -1
  end
  local isHammerAttacking = hammerProgress >= 0 and hammerProgress <= 1.0
  local evolvedHammer = not not (state.evolvedHammer or state.isEvolvedHammer)
  local isBerserk = (state.isBerserk ~= nil) and state.isBerserk or (berserkTimer > 0)
  local fluidColor = state.fluidColor or (state.evolvedPotion and "#a29bfe" or "#9b59b6")
  local isCasting = (state.isCasting ~= nil) and state.isCasting or (staffCastTimer > 0 or not not state.isStaffCasting)
  local isPhasing = (state.isPhasing ~= nil) and state.isPhasing or (invisTimer > 0 or not not state.isPhasing)
  local isAttacking = not not state.isSwordAttacking
  local isThrowing = (state.isThrowing ~= nil) and state.isThrowing or (potionThrowTimer > 0 or not not state.isThrowingPotion)
  local isAlchemistSkill = (state.isAlchemistSkill ~= nil) and state.isAlchemistSkill or (alchemistSkillTimer > 0)
  local isAlchemistCombat = not not state.isAlchemistCombat
  local isDashing = (state.isDashing ~= nil) and state.isDashing or (dashDuration > 0 or ignisDashDuration > 0)

  local isDying = not not state.isDying
  local fallProgress = state.fallProgress or 0

  vg.push()
  vg.translate(x, y)

  -- Detached ground shadow (stretches when lying prostrate)
  if state.showShadow ~= false then
    local shadowStretch = isDying and (1.0 + fallProgress * 0.75) or 1.0
    vg.setFillColor("rgba(0, 0, 0, 0.45)")
    vg.fillEllipse(0, 15 + (isDying and (fallProgress * 2) or 0), 14 * shadowStretch, 6 * (isDying and (1 - fallProgress * 0.2) or 1), 0)
  end

  vg.scale(facing * scale, scale)

  if isDying then
    local fallAngle = fallProgress * (math_pi * 0.44) * -1
    local sinkY = fallProgress * 12
    local squishY = 1.0 - (fallProgress * 0.32)
    vg.translate(0, sinkY)
    vg.rotate(fallAngle)
    vg.scale(1.0, squishY)
    local evaporateProgress = state.evaporateProgress or 0
    if evaporateProgress > 0 and state.soulColor then
      local glowP = math_min(1.0, evaporateProgress * 1.5)
      vg.push()
      vg.setFillColor(state.soulColor)
      vg.mulAlpha(0.14 * glowP)
      vg.fillEllipse(0, 1, 20, 22, 0, 18)
      vg.mulAlpha(0.24 / 0.14)
      vg.fillEllipse(0, 1, 13, 15, 0, 16)
      vg.pop()
    end
  end

  if (berserkTimer > 0 or isBerserk) and heroKey ~= "BARBARIAN" then
    local bPulse = math_sin(tFrame * 0.3) * 4
    local r = radius + 10 + bPulse
    vg.setFillColor("rgba(230, 126, 34, 0.22)")
    vg.fillCircle(0, 2, r)
    vg.setStrokeColor("rgba(231, 76, 60, 0.8)")
    vg.setLineWidth(3.5)
    vg.strokeCircle(0, 2, r)
  end

  if invisTimer > 0 and heroKey ~= "ROGUE" then
    vg.setAlpha(0.45)
  end

  local bob = isDying and 0 or (isMoving and (math_sin(walkCycle * 2) * 2.5) or (math_sin(tFrame * 0.05) * 0.8))
  local legSwing = isDying and 0 or (isMoving and (math_sin(walkCycle) * 5.5) or 0)
  local capeWave = isDying and 0 or (isMoving and (math_sin(walkCycle) * 4) or (math_sin(tFrame * 0.08) * 1.5))

  local heroOptions = heroOptionsScratch
  heroOptions.bob = bob
  heroOptions.legSwing = legSwing
  heroOptions.capeWave = capeWave
  heroOptions.tFrame = tFrame
  heroOptions.isMoving = isMoving
  heroOptions.walkCycle = walkCycle
  heroOptions.scale = scale
  heroOptions.facing = facing
  heroOptions.radius = radius
  heroOptions.isDashing = isDashing
  heroOptions.isRetaliating = isRetaliating
  heroOptions.isHammerAttacking = isHammerAttacking
  heroOptions.evolvedHammer = evolvedHammer
  heroOptions.hammerProgress = hammerProgress
  heroOptions.isBerserk = isBerserk
  heroOptions.berserkTimer = berserkTimer
  heroOptions.isAxeOrbiting = not not state.isAxeOrbiting
  heroOptions.axeThrowProgress = state.axeThrowProgress
  heroOptions.axeAngle = state.axeAngle or 0
  heroOptions.isThrowing = isThrowing
  heroOptions.throwProgress = state.throwProgress
  heroOptions.isAlchemistSkill = isAlchemistSkill
  heroOptions.isAlchemistCombat = isAlchemistCombat
  heroOptions.alchemistSkillTimer = alchemistSkillTimer
  heroOptions.fluidColor = fluidColor
  heroOptions.isCasting = isCasting
  heroOptions.staffCastTimer = staffCastTimer
  heroOptions.castProgress = state.castProgress
  heroOptions.ignisBeamTimer = state.ignisBeamTimer or 0
  heroOptions.ignisBeamMax = state.ignisBeamMax
  heroOptions.ignisBeamAngle = state.ignisBeamAngle or 0
  heroOptions.isPhasing = isPhasing
  heroOptions.isAttacking = isAttacking
  heroOptions.swordProgress = state.swordProgress
  heroOptions.invisTimer = invisTimer

  if heroKey == "KNIGHT" then
    roland.draw(charDef, state, heroOptions)
  elseif heroKey == "BARBARIAN" then
    kragdor.draw(charDef, state, heroOptions)
  elseif heroKey == "ALCHEMIST" then
    valeria.draw(charDef, state, heroOptions)
  elseif heroKey == "MAGE" then
    ignis.draw(charDef, state, heroOptions)
  elseif heroKey == "ROGUE" then
    kael.draw(charDef, state, heroOptions)
  else
    vg.setFillColor((charDef.color and charDef.color.cape) or "#7f8c8d")
    vg.beginPath()
    vg.moveTo(-4, -2 + bob)
    vg.lineTo(-12 - math_abs(capeWave), 13 + bob)
    vg.lineTo(-2, 14 + bob)
    vg.lineTo(2, -2 + bob)
    vg.closePath()
    vg.fill()

    vg.setFillColor("#1e1b18")
    vg.fillRect(-6 - legSwing * 0.4, 7 + bob, 4, 7)
    vg.fillRect(2 + legSwing * 0.4, 7 + bob, 4, 7)

    vg.setFillColor((charDef.color and charDef.color.armor) or "#95a5a6")
    vg.fillRect(-8, -4 + bob, 16, 12)
  end

  vg.pop()
end

return M
