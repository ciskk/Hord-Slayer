-- Kragdor Orbiting Axes: 4 cached 256x256 GPU sprite variants for gameplay,
-- crisp direct-vector mode for monumental Altar preview, and tapered crescent cut smear.
local vg = require("src.render.vg")
local kragdorAxe = require("src.render.heroes.kragdorAxe")

local math_cos = math.cos
local math_sin = math.sin
local math_min = math.min
local math_max = math.max
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local AXE_BASE_RADIUS = 56
local AXE_SPIN_DIRECTION = -1
local SMEAR_STEPS = 8
local PIVOT_X = 144 -- 36 * 4 in 256x256 sprite cache (fits blade -19, spur +8, tip -18, pommel +25)
local PIVOT_Y = 96  -- 24 * 4

local spriteCache = {}
local smearQuad = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
local axeDrawOpts = {}

local function getAxeSprite(cCol, isEvolved, isBerserk)
  local key = (isEvolved and "1" or "0") .. "_" .. (isBerserk and "1" or "0")
  if spriteCache[key] then return spriteCache[key] end

  local canvas = love.graphics.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
  canvas:setFilter("linear", "linear")
  local prevCanvas = love.graphics.getCanvas()
  local prevSx, prevSy, prevSw, prevSh = love.graphics.getScissor()
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha", "alphamultiply")
  love.graphics.setCanvas({ canvas, stencil = true })
  love.graphics.clear(0, 0, 0, 0)
  vg.push()
  vg.setIdentity()
  vg.scale(4, 4)
  vg.translate(PIVOT_X / 4, PIVOT_Y / 4)
  axeDrawOpts.isEvolved = isEvolved
  axeDrawOpts.isBerserk = isBerserk
  axeDrawOpts.isDetailed = false
  axeDrawOpts.runePulse = 0.75
  kragdorAxe.draw(cCol, axeDrawOpts)
  vg.pop()
  love.graphics.setCanvas(prevCanvas and { prevCanvas, stencil = true } or nil)
  love.graphics.pop()
  if prevSx then
    love.graphics.setScissor(prevSx, prevSy, prevSw, prevSh)
  else
    love.graphics.setScissor()
  end

  spriteCache[key] = canvas
  return canvas
end

local function drawTaperedSmear(cx, cy, r, angle, trailLength, aScale, isEvolved, isBerserk)
  local outerR = r + 13.2 * aScale
  local bandW = math_min(r * 0.55, (isBerserk and 19.5 or (isEvolved and 21.0 or 16.5)) * aScale)
  local coreW = bandW * 0.24

  local rOut, gOut, bOut, maxA
  local rCor, gCor, bCor
  if isBerserk then
    rOut, gOut, bOut, maxA = 231 / 255, 76 / 255, 60 / 255, 0.72
    rCor, gCor, bCor = 1.0, 232 / 255, 178 / 255
  elseif isEvolved then
    rOut, gOut, bOut, maxA = 243 / 255, 130 / 255, 24 / 255, 0.68
    rCor, gCor, bCor = 1.0, 245 / 255, 198 / 255
  else
    rOut, gOut, bOut, maxA = 236 / 255, 192 / 255, 92 / 255, 0.48
    rCor, gCor, bCor = 1.0, 250 / 255, 224 / 255
  end

  local dir = AXE_SPIN_DIRECTION
  local leadAngle = angle - dir * 0.06
  for s = 0, SMEAR_STEPS - 1 do
    local f0 = s / SMEAR_STEPS
    local f1 = (s + 1) / SMEAR_STEPS
    local a0 = leadAngle - dir * trailLength * (1 - f0)
    local a1 = leadAngle - dir * trailLength * (1 - f1)
    local c0, s0 = math_cos(a0), math_sin(a0)
    local c1, s1 = math_cos(a1), math_sin(a1)

    local w0 = bandW * (f0 ^ 0.85)
    local w1 = bandW * (f1 ^ 0.85)
    local segA = maxA * (f1 ^ 1.35)

    -- Pass 1: Tapered crescent outer wash anchored to outer blade edge
    smearQuad[1][1], smearQuad[1][2] = cx + c0 * outerR, cy + s0 * outerR
    smearQuad[2][1], smearQuad[2][2] = cx + c1 * outerR, cy + s1 * outerR
    smearQuad[3][1], smearQuad[3][2] = cx + c1 * (outerR - w1), cy + s1 * (outerR - w1)
    smearQuad[4][1], smearQuad[4][2] = cx + c0 * (outerR - w0), cy + s0 * (outerR - w0)
    vg.setFillColor(rOut, gOut, bOut, segA)
    vg.fillPolygon(smearQuad)

    -- Pass 2: Crisp cutting-edge ivory/gold core strip
    local cw0 = coreW * (f0 ^ 0.75)
    local cw1 = coreW * (f1 ^ 0.75)
    smearQuad[3][1], smearQuad[3][2] = cx + c1 * (outerR - cw1), cy + s1 * (outerR - cw1)
    smearQuad[4][1], smearQuad[4][2] = cx + c0 * (outerR - cw0), cy + s0 * (outerR - cw0)
    vg.setFillColor(rCor, gCor, bCor, math_min(0.95, segA * 1.25))
    vg.fillPolygon(smearQuad)
  end
end

function M.draw(state, cCol)
  local count = state.axeCount or 0
  if count <= 0 then return end
  local r = state.axeRadius or AXE_BASE_RADIUS
  local isBerserk = (state.berserkTimer or 0) > 0
  local isEvolved = state.evolvedAxe == true
  local axeAngle = state.axeAngle or 0
  local aScale = state.axeScale or 1.0
  local useDirect = (state.directVector == true) or (aScale >= 1.5)
  local tFrame = state.tFrame or 0
  local runePulse = isBerserk and (0.65 + 0.35 * math_sin(tFrame * 0.24)) or (0.5 + 0.2 * math_sin(tFrame * 0.08))

  vg.push()

  -- 1. Orbital guide ring scaled smoothly with axe scale
  local ringW = math_max(1.0, math_min(2.4, aScale * 0.38))
  if isEvolved then
    vg.setStrokeColor(230 / 255, 126 / 255, 34 / 255, 0.40)
    vg.setLineWidth(ringW * 1.3)
  elseif isBerserk then
    vg.setStrokeColor(231 / 255, 76 / 255, 60 / 255, 0.36)
    vg.setLineWidth(ringW * 1.2)
  else
    vg.setStrokeColor(241 / 255, 196 / 255, 15 / 255, 0.22)
    vg.setLineWidth(ringW)
  end
  vg.strokeCircle(state.x, state.y, r, 48)

  local trailLength = isBerserk and 0.72 or (isEvolved and 0.56 or 0.44)
  local sprite = (not useDirect) and getAxeSprite(cCol, isEvolved, isBerserk) or nil

  axeDrawOpts.isEvolved = isEvolved
  axeDrawOpts.isBerserk = isBerserk
  axeDrawOpts.isDetailed = useDirect
  axeDrawOpts.runePulse = runePulse

  for i = 0, count - 1 do
    local angle = axeAngle + i * (TAU / count)
    local ax = state.x + math_cos(angle) * r
    local ay = state.y + math_sin(angle) * r

    drawTaperedSmear(state.x, state.y, r, angle, trailLength, aScale, isEvolved, isBerserk)

    if useDirect then
      vg.push()
      vg.translate(ax, ay)
      vg.rotate(angle + math_pi * 0.5)
      vg.scale(aScale, aScale)
      kragdorAxe.draw(cCol, axeDrawOpts)
      vg.pop()
    else
      love.graphics.setShader()
      love.graphics.setBlendMode("alpha", "premultiplied")
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(sprite, ax, ay, angle + math_pi * 0.5, (64 / 256) * aScale, (64 / 256) * aScale, PIVOT_X, PIVOT_Y)
      love.graphics.setBlendMode("alpha", "alphamultiply")
    end
  end

  vg.pop()
end

return M
