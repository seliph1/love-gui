function love.conf(t)
    t.identity = "love-gui"
    t.version = "12.0"
    t.window.title = "love-gui"
    t.window.width = 960
    t.window.height = 600
    t.window.vsync = 1
    t.window.resizable = true
    t.modules.physics = false
    t.modules.joystick = true
    t.modules.touch = true
end
