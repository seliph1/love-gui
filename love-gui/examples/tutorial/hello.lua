local GUI = require("love-gui")

return function(gui)
    local win = gui:createWindow({ title = "Hello", x = 40, y = 40, w = 280, h = 140 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 8 })

    win:add(GUI.Label.new({ text = "First window with love-gui!", layoutProps = { height = "auto" } }))
    return win
end
