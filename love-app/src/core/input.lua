-- Keyboard SOCD (Last-Input-Priority), Mouse cursor tracking, and Touch/Mouse-drag Virtual Joystick.
local math_sqrt = math.sqrt
local math_min = math.min
local math_max = math.max

local input = {
  x = 0,
  y = 0,
  cursor = {
    active = false,
    x = 0,
    y = 0,
    lastMovedTime = 0
  },
  stick = {
    active = false,
    mode = "floating", -- "floating" | "dynamic"
    id = nil,
    startX = 0,
    startY = 0,
    curX = 0,
    curY = 0,
    radius = 48,
    normMag = 0,
    isSaturated = false,
    justSaturated = false
  }
}

local activeKeys = {}
local horizStack = {}
local vertStack = {}
local onSkillTrigger = nil

local DIR_MAP = {
  a = { axis = "h", dir = "left" },
  left = { axis = "h", dir = "left" },
  d = { axis = "h", dir = "right" },
  right = { axis = "h", dir = "right" },
  w = { axis = "v", dir = "up" },
  up = { axis = "v", dir = "up" },
  s = { axis = "v", dir = "down" },
  down = { axis = "v", dir = "down" }
}

local function removeFromStack(stack, val)
  for i = #stack, 1, -1 do
    if stack[i] == val then
      table.remove(stack, i)
    end
  end
end

local function updateKeyboardVector()
  if input.stick.active then return end
  local kx, ky = 0, 0
  if #horizStack > 0 then
    kx = (horizStack[#horizStack] == "right") and 1 or -1
  end
  if #vertStack > 0 then
    ky = (vertStack[#vertStack] == "down") and 1 or -1
  end
  if kx ~= 0 and ky ~= 0 then
    local inv = 1 / math_sqrt(2)
    input.x = kx * inv
    input.y = ky * inv
  else
    input.x = kx
    input.y = ky
  end
end

function input.setSkillCallback(fn)
  onSkillTrigger = fn
end

function input.setJoystickMode(mode)
  if mode == "dynamic" or mode == "floating" then
    input.stick.mode = mode
  end
end

function input.getJoystickMode()
  return input.stick.mode or "floating"
end

function input.toggleJoystickMode()
  input.stick.mode = (input.stick.mode == "floating") and "dynamic" or "floating"
  return input.stick.mode
end

function input.resetSoft()
  local s = input.stick
  s.active = false
  s.id = nil
  s.normMag = 0
  s.isSaturated = false
  s.justSaturated = false
  updateKeyboardVector()
end

function input.reset()
  activeKeys = {}
  horizStack = {}
  vertStack = {}
  input.x = 0
  input.y = 0
  input.resetSoft()
end

function input.keypressed(key)
  activeKeys[key] = true
  local m = DIR_MAP[key]
  if m then
    local stack = (m.axis == "h") and horizStack or vertStack
    removeFromStack(stack, m.dir)
    stack[#stack + 1] = m.dir
    updateKeyboardVector()
    return true
  end
  if key == "space" or key == "e" then
    if onSkillTrigger then
      onSkillTrigger({ ignoreCursor = true })
    end
    return true
  end
  return false
end

function input.keyreleased(key)
  activeKeys[key] = nil
  local m = DIR_MAP[key]
  if m then
    local stack = (m.axis == "h") and horizStack or vertStack
    removeFromStack(stack, m.dir)
    updateKeyboardVector()
    return true
  end
  return false
end

function input.mousemoved(x, y)
  input.cursor.x = x
  input.cursor.y = y
  input.cursor.active = true
  input.cursor.lastMovedTime = love.timer.getTime()
  if input.stick.active and input.stick.id == "mouse1" then
    input.updateStick(x, y)
  end
end

function input.mousepressed(x, y, button)
  input.cursor.x = x
  input.cursor.y = y
  input.cursor.active = true
  input.cursor.lastMovedTime = love.timer.getTime()

  if button == 2 then
    if onSkillTrigger then
      onSkillTrigger({ cursorX = x, cursorY = y })
    end
    return
  end

  if button == 1 then
    local w = love.graphics.getWidth()
    if x <= w * 0.58 and not input.stick.active then
      input.beginStick("mouse1", x, y)
    end
  end
end

function input.mousereleased(x, y, button)
  if button == 1 and input.stick.active and input.stick.id == "mouse1" then
    input.endStick()
  end
end

function input.touchpressed(id, x, y)
  local w = love.graphics.getWidth()
  if x <= w * 0.58 and not input.stick.active then
    input.beginStick(id, x, y)
  end
end

function input.touchmoved(id, x, y)
  if input.stick.active and input.stick.id == id then
    input.updateStick(x, y)
  end
end

function input.touchreleased(id, x, y)
  if input.stick.active and input.stick.id == id then
    input.endStick()
  end
end

function input.beginStick(id, x, y)
  local s = input.stick
  s.active = true
  s.id = id
  s.startX = x
  s.startY = y
  s.curX = x
  s.curY = y
  s.normMag = 0
  s.isSaturated = false
  s.justSaturated = false
  input.x = 0
  input.y = 0
end

function input.updateStick(tx, ty)
  local s = input.stick
  if not s.active then return end
  local dx = tx - s.startX
  local dy = ty - s.startY
  local dist = math_sqrt(dx * dx + dy * dy)
  local r = s.radius

  if s.mode == "floating" then
    if dist > r then
      local ux, uy = dx / dist, dy / dist
      s.startX = tx - ux * r
      s.startY = ty - uy * r
      dx = ux * r
      dy = uy * r
      dist = r
    end
    s.curX = tx
    s.curY = ty
  else
    -- Dynamic: anchor stays fixed, visual knob clamps to radius, normMag reads raw dist
    if dist > r then
      local ux, uy = dx / dist, dy / dist
      s.curX = s.startX + ux * r
      s.curY = s.startY + uy * r
    else
      s.curX = tx
      s.curY = ty
    end
  end

  local innerDead = r * 0.12
  local outerSat = r * 0.88
  local wasSat = s.isSaturated

  if dist < innerDead then
    s.normMag = 0
    s.isSaturated = false
    s.justSaturated = false
    input.x = 0
    input.y = 0
  else
    local rawNorm = math_min(1.0, (dist - innerDead) / math_max(1, outerSat - innerDead))
    local curved = rawNorm ^ 1.15
    s.normMag = curved
    s.isSaturated = rawNorm >= 0.99
    s.justSaturated = (not wasSat) and s.isSaturated
    local ux, uy = dx / dist, dy / dist
    input.x = ux * curved
    input.y = uy * curved
  end
end

function input.endStick()
  local s = input.stick
  s.active = false
  s.id = nil
  s.normMag = 0
  s.isSaturated = false
  s.justSaturated = false
  input.x = 0
  input.y = 0
  updateKeyboardVector()
end

function input.isKeyDown(k)
  return activeKeys[k] == true
end

return input
