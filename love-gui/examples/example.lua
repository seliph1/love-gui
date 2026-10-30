local GUI = require ("love-gui")
local example = {}

example.window = GUI.Window.new({
    name = "Exemplo",
    title = "Exemplo",
    w = 300, h = 300,
})

local button = GUI.Button.new({
    name = "button",
    text = "Texto",
}):add(example.window)


function example.build(context)
    context:add(example.window)
end

return example