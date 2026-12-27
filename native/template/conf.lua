-- Pluse Studio starter LÖVE 12.x config (portrait mobile)
function love.conf(t)
  t.identity = "pluse-studio-starter"
  t.version = "12.0"
  t.console = false

  t.window.title = "Pluse Studio — Tokyo Night"
  t.window.width = 390
  t.window.height = 844
  t.window.resizable = true
  t.window.highdpi = true
  t.window.minwidth = 320
  t.window.minheight = 480
end
