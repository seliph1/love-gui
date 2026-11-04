local GUI = require("love-gui")

return function(gui)
    local count = 0

    local win = gui:createWindow({ title = "Counter", x = 40, y = 40, w = 260, h = 150 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 10 })

    local label = win:add(GUI.Label.new({
        text = "Clicks: 0", align = "center", layoutProps = { height = "auto" },
    }))

    -- One row with three buttons that share the width equally (grow = 1).
    local row = win:add(GUI.Container.new({ transparent = true, layoutProps = { height = 30 } }))
    row:setLayout("flex", { direction = "row", gap = 8 })
    local minus = row:add(GUI.Button.new({ text = "-1", layoutProps = { grow = 1 } }))
    local reset = row:add(GUI.Button.new({ text = "Reset", layoutProps = { grow = 1 } }))
    local plus = row:add(GUI.Button.new({ text = "+1", layoutProps = { grow = 1 } }))

    local function refresh()
        label:setText("Clicks: " .. count)
        minus:setEnabled(count > 0) -- a disabled button receives no clicks
    end

    minus:on("action", function() count = count - 1; refresh() end)
    plus:on("action", function() count = count + 1; refresh() end)
    reset:on("action", function() count = 0; refresh() end)
    refresh()

    return win
end
