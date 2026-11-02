-- this folder is its own LÖVE project (run on its own), not the repository's conf.lua: hence the duplicate
---@diagnostic disable-next-line: duplicate-set-field
function love.conf(t)
    t.identity = "love-gui-template-gen"
    t.window.title = "template generator"
    t.window.width, t.window.height = 240, 80 -- only needed for a graphics context (guide.png text)
    t.modules.audio = false
    t.modules.sound = false
    t.modules.joystick = false
    t.modules.physics = false
end
