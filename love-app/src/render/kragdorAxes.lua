-- Kragdor Orbiting Axes with 4 cached 256x256 GPU sprite variants + counterclockwise cut arc.
local vg = require("src.render.vg")
local kragdorAxe = require("src.render.heroes.kragdorAxe")

local math_cos = math.cos
local math_sin = math.sin
local math_pi = math.pi
local TAU = math_pi * 2

local M = {}

local AXE_BASE_RADIUS = 56
local AXE_SPIN_DIRECTION = -1
local spriteCache = {}

local function getAxeSprite(cCol, isEvolved, isBerserk)
  local key = (isEvolved and "1" or "0") .. "_" .. (isBerserk and "1" or "0")
  if spriteCache[key] then return spriteCache[key] end

  local canvas = love.graphics.newCanvas(256, 256, { msaa = 0, dpiscale = 1 })
  canvas:setFilter("linear", "linear")
  local prevCanvas = love.graphics.getCanvas()
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  vg.push()
  vg.setIdentity()
  vg.scale(4, 4)
  vg.translate(32, 24)
  kragdorAxe.draw(cCol, { isEvolved = isEvolved, isBerserk = isBerserk })
  vg.pop()
  love.graphics.setCanvas(prevCanvas)
  love.graphics.pop()

  spriteCache[key] = canvas
  return canvas
end

function M.draw(state, cCol)
  local count = state.axeCount or 0
  if count <= 0 then return end
  local r = state.axeRadius or AXE_BASE_RADIUS
  local isBerserk = (state.berserkTimer or 0) > 0
  local isEvolved = state.evolvedAxe == true
  local axeAngle = state.axeAngle or 0

  -- 1. Orbital guide ring
  if isEvolved then
    vg.setStrokeColor(230/255, 126/255, 34/255, 0.45)
    vg.setLineWidth(3.0)
  elseif isBerserk then
    vg.setStrokeColor(231/255, 76/255, 60/255, 0.40)
    vg.setLineWidth(2.5)
  else
    vg.setStrokeColor(241/255, 196/255, 15/255, 0.22)
    vg.setLineWidth(1.8)
  end
  vg.strokeCircle(state.x, state.y, r, 40)

  local sprite = getAxeSprite(cCol, isEvolved, isBerserk)
  local aScale = state.axeScale or 1.0

  for i = 0, count - 1 do
    local angle = axeAngle + i * (TAU / count)
    local ax = state.x + math_cos(angle) * r
    local ay = state.y + math_sin(angle) * r

    local trailLength = isBerserk and 0.65 or (isEvolved and 0.52 or 0.38)
    local ribbonStart = angle - AXE_SPIN_DIRECTION * trailLength
    if isBerserk then
      vg.setStrokeColor(231/255, 76/255, 60/255, 0.70)
      vg.setLineWidth(4.0)
    elseif isEvolved then
      vg.setStrokeColor(243/255, 156/255, 18/255, 0.65)
      vg.setLineWidth(4.5)
    else
      vg.setStrokeColor(241/255, 196/255, 15/255, 0.45)
      vg.setLineWidth(3.0)
    end
    vg.beginPath()
    vg.arc(state.x, state.y, r + 2, ribbonStart, angle, AXE_SPIN_DIRECTION < 0, 18)
    vg.stroke()

    love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(sprite, ax, ay, angle + math_pi * 0.5, (64 / 256) * aScale, (64 / 256) * aScale, 128, 96)
    love.graphics.setBlendMode("alpha", "alphamultiply")
  end
end

return M
