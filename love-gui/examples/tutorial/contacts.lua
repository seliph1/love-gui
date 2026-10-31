local GUI = require("love-gui")

-- Tabs, a sortable table and a grid form.
return function(gui)
    local win = gui:createWindow({ title = "Contacts", x = 30, y = 30, w = 440, h = 320, minW = 340, minH = 240 })
    win:setLayout("flex", { direction = "column", padding = 6 })

    local tabs = win:add(GUI.Tabs.new({ layoutProps = { grow = 1 } }))

    -- Tab 1: table + button. addTab returns the tab's Container.
    local listTab = tabs:addTab("Contacts")
    listTab:setLayout("flex", { direction = "column", padding = 6, gap = 6 })
    local contacts = listTab:add(GUI.Table.new({
        columns = {
            { title = "Name", key = "name", sortable = true },
            { title = "E-mail", key = "email", sortable = true },
            { title = "Age", key = "age", width = 60, align = "right", sortable = true },
        },
        rows = {
            { name = "Ana", email = "ana@example.com", age = 31 },
            { name = "Ben", email = "ben@example.com", age = 25 },
            { name = "Carla", email = "carla@example.com", age = 42 },
        },
        layoutProps = { grow = 1 },
    }))
    local remove = listTab:add(GUI.Button.new({ text = "Remove selected", enabled = false, h = 28 }))

    contacts:on("change", function() remove:setEnabled(contacts:getSelectedRow() ~= nil) end)
    remove:on("action", function()
        local row = contacts:getSelectedRow() -- the displayed row (the table may be sorted)
        for i, r in ipairs(contacts.rows) do
            if r == row then contacts:removeRow(i); break end
        end
    end)

    -- Tab 2: grid form (2 columns: a 90 px label + a field that stretches).
    local formTab = tabs:addTab("New contact")
    formTab:setLayout("grid", { columns = { 90, "1fr" }, gap = 8, padding = 12 })
    formTab:add(GUI.Label.new({ text = "Name" }))
    local name = formTab:add(GUI.TextInput.new({ h = 26 }))
    formTab:add(GUI.Label.new({ text = "E-mail" }))
    local email = formTab:add(GUI.TextInput.new({ h = 26 }))
    formTab:add(GUI.Label.new({ text = "Age" }))
    local age = formTab:add(GUI.SpinBox.new({ min = 0, max = 120, value = 30, h = 26 }))
    local add = formTab:add(GUI.Button.new({ text = "Add", h = 28, layoutProps = { col = 2 } }))

    add:on("action", function()
        if name:getText() == "" then
            GUI.Toast.show(gui, "Enter the name", { kind = "warning" })
            name:focus()
            return
        end
        contacts:addRow({ name = name:getText(), email = email:getText(), age = age:getValue() })
        name:setText("")
        email:setText("")
        tabs:select(1) -- back to the list
        GUI.Toast.show(gui, "Contact added", { kind = "success" })
    end)

    return win
end
