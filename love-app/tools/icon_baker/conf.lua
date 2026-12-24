-- Hord Slayer app icon baker (dev tool; staged and run by bake_icon.ps1).
function love.conf(t)
  t.identity = "HordSlayerIconBaker"
  t.version = "11.5"
  t.console = true
  t.window.title = "Hord Slayer Icon Baker"
  t.window.width = 320
  t.window.height = 240
  t.window.stencil = true
  t.window.highdpi = false
  t.window.usedpiscale = false
  t.modules.audio = false
  t.modules.sound = false
  t.modules.joystick = false
  t.modules.physics = false
end
