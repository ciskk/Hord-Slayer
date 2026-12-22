local function parseArgValue(prefix)
  if type(arg) ~= "table" then return nil end
  for _, v in ipairs(arg) do
    if type(v) == "string" and v:sub(1, #prefix) == prefix then
      return v:sub(#prefix + 1)
    end
  end
  return nil
end

function love.conf(t)
  local w, h = 1280, 720
  local res = parseArgValue("--res=")
  if res then
    local rw, rh = res:match("^(%d+)x(%d+)$")
    if rw and rh then
      w = tonumber(rw)
      h = tonumber(rh)
    end
  end
  local isQa = parseArgValue("--qa=") ~= nil

  t.identity = "HordSlayer"
  t.version = "11.5"
  t.console = false

  t.window.title = "Hord Slayer"
  t.window.icon = "assets/images/app_icon.png"
  t.window.width = w
  t.window.height = h
  t.window.minwidth = 360
  t.window.minheight = 520
  t.window.resizable = true
  t.window.fullscreen = (love._os == "Android")
  t.window.fullscreentype = "desktop"
  t.window.vsync = 0
  t.window.msaa = 4
  t.window.highdpi = not isQa
  t.window.stencil = true
  t.window.usedpiscale = not isQa
end
