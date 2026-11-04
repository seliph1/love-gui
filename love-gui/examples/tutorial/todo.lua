local GUI = require("love-gui")

return function(gui)
    local win = gui:createWindow({ title = "Tasks", x = 40, y = 40, w = 320, h = 360, minW = 240, minH = 200 })
    win:setLayout("flex", { direction = "column", padding = 10, gap = 8 })

    -- Top row: text field + button.
    local top = win:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
    top:setLayout("flex", { direction = "row", gap = 6 })
    local input = top:add(GUI.TextInput.new({ placeholder = "New task...", layoutProps = { grow = 1 } }))
    local add = top:add(GUI.Button.new({ text = "Add", layoutProps = { width = 90 } }))

    -- Each item is a table; `getText` says how to display it.
    local list = win:add(GUI.List.new({
        items = {},
        layoutProps = { grow = 1 },
        getText = function(item) return (item.done and "[x] " or "[ ] ") .. item.text end,
    }))

    local bottom = win:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
    bottom:setLayout("flex", { direction = "row", gap = 6, align = "center" })
    local counter = bottom:add(GUI.Label.new({ text = "", layoutProps = { grow = 1 } }))
    local remove = bottom:add(GUI.Button.new({ text = "Remove", layoutProps = { width = 80 } }))

    local function refresh()
        local pending = 0
        for _, item in ipairs(list.items) do
            if not item.done then pending = pending + 1 end
        end
        counter:setText(pending .. " pending of " .. #list.items)
        remove:setEnabled(list:getSelectedIndex() ~= nil)
        list:refresh()
    end

    local function addTask()
        local text = input:getText()
        if text == "" then return end
        list:addItem({ text = text, done = false })
        input:setText("")
        input:focus()
        refresh()
    end

    add:on("action", addTask)
    input:on("submit", addTask)
    list:on("change", refresh)
    list:on("activate", function(ev) -- double click or Enter toggles "done"
        local item = list:getItem(ev.index)
        item.done = not item.done
        refresh()
    end)
    remove:on("action", function()
        list:removeItem(list:getSelectedIndex())
        refresh()
    end)

    for _, t in ipairs({ "Study love-gui", "Build an app" }) do list:addItem({ text = t, done = false }) end
    refresh()
    input:focus()
    return win
end
