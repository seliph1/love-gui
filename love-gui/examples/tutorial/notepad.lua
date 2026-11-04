local GUI = require("love-gui")
local utf8 = require("utf8")

-- A complete notepad: menu bar, text area, status bar,
-- keyboard shortcuts, a notice (Toast) and a modal confirmation dialog.
return function(gui)
    local FILE = "note.txt" -- saved in LÖVE's data folder (love.filesystem)
    local modified, forceClose = false, false

    local win = gui:createWindow({ title = "Notepad", x = 30, y = 30, w = 520, h = 360, minW = 320, minH = 200 })
    win:setLayout("flex", { direction = "column" })

    local menubar = win:add(GUI.MenuBar.new({ layoutProps = { height = "auto" } }))
    local area = win:add(GUI.TextArea.new({ layoutProps = { grow = 1 } }))
    local status = win:add(GUI.Label.new({ margin = 4, layoutProps = { height = "auto" } }))

    local function updateStatus()
        local text = area:getText()
        local lines = 1
        for _ in text:gmatch("\n") do lines = lines + 1 end
        status:setText(string.format("%s%s    Lines: %d    Characters: %d",
            modified and "* " or "", FILE, lines, utf8.len(text) or #text))
    end

    area:on("change", function() modified = true; updateStatus() end)

    -- Modal "Yes/No" dialog: blocks the other windows until it is answered.
    local function confirm(message, onYes)
        local w, h = 300, 120
        local dlg = gui:createWindow({
            title = "Confirm", modal = true, resizable = false, minimizable = false, maximizable = false,
            x = math.floor((gui.root.w - w) / 2), y = math.floor((gui.root.h - h) / 2), w = w, h = h,
        })
        dlg:setLayout("flex", { direction = "column", padding = 12, gap = 12 })
        dlg:add(GUI.Label.new({ text = message, wrap = true, layoutProps = { height = "auto" } }))

        local row = dlg:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
        row:setLayout("flex", { direction = "row", gap = 8, justify = "end" })
        local no = row:add(GUI.Button.new({ text = "No", layoutProps = { width = 80 } }))
        local yes = row:add(GUI.Button.new({ text = "Yes", layoutProps = { width = 80 } }))
        yes:on("action", function() dlg:close(); onYes() end)
        no:on("action", function() dlg:close() end)
        dlg:on("outsideclick", function() dlg:close() end) -- click on the dark veil
        yes:focus()
    end

    local function save()
        love.filesystem.write(FILE, area:getText())
        modified = false
        updateStatus()
        GUI.Toast.show(gui, "Saved to " .. FILE, { kind = "success" })
    end

    local function open()
        local info = love.filesystem.getInfo(FILE)
        if not info then
            GUI.Toast.show(gui, FILE .. " does not exist yet", { kind = "warning" })
            return
        end
        area:setText(love.filesystem.read(FILE), true) -- true = without firing "change"
        modified = false
        updateStatus()
    end

    local function new()
        local function clear()
            area:setText("", true)
            modified = false
            updateStatus()
        end
        if modified then confirm("Discard the changes?", clear) else clear() end
    end

    menubar:setMenus({
        { text = "File", mnemonic = "f", items = {
            { text = "New", shortcut = "Ctrl+N", action = new },
            { text = "Open", shortcut = "Ctrl+O", action = open },
            { text = "Save", shortcut = "Ctrl+S", action = save },
            { separator = true },
            { text = "Quit", action = function() win:close() end },
        } },
        { text = "Edit", items = {
            { text = "Select all", shortcut = "Ctrl+A", action = function() area:selectAll(); area:focus() end },
        } },
        { text = "Theme", items = {
            { text = "Dark", action = function() gui:setTheme("dark") end },
            { text = "Light", action = function() gui:setTheme("light") end },
        } },
    })

    -- Shortcuts: they only apply when the focus is inside this window (scope).
    gui.keyboard:bind("ctrl+s", save, { scope = win })
    gui.keyboard:bind("ctrl+o", open, { scope = win })
    gui.keyboard:bind("ctrl+n", new, { scope = win })

    -- Closing the window with changes asks first: preventDefault() cancels the closing.
    win:on("close", function(ev)
        if modified and not forceClose then
            ev:preventDefault()
            confirm("There are unsaved changes. Quit anyway?", function()
                forceClose = true
                win:close()
            end)
        end
    end)

    updateStatus()
    area:focus()
    return win
end
