# Step-by-Step Hands-On Tutorial

This tutorial guides you through building practical applications with **love-gui**, starting from a basic window up to full-featured desktop tools.

Every example program in this tutorial is fully implemented, runnable, and covered by automated tests.

You can launch any of these examples directly from the command line:

```text
love . tutorial <name>
# For example:
love . tutorial counter
```

---

## Tutorial Index

1. [Your First Window](#1-hello) — Creating a basic window with a label.
2. [Buttons and State: Counter](#2-counter) — Handling button clicks and dynamic text updates.
3. [Forms and Inputs: Login Screen](#3-login) — Using TextInput for passwords and form submission.
4. [Controls and Sliders: Settings Screen](#4-settings) — Checkboxes, toggles, sliders, and audio controls.
5. [Collections and Lists: Task Manager](#5-todo) — Adding items to a list and handling selections.
6. [Grid Layout: Calculator](#6-calculator) — Arranging buttons in a grid and binding keyboard inputs.
7. [Application Layout: Header, Sidebar and Content](#7-dashboard) — Complex multi-container flexbox layouts.
8. [Menus and Dialogs: Text Editor](#8-notepad) — Menu bars, shortcut keys, and modal confirm dialogs.
9. [Tables and Tabs: Contact Manager](#9-contacts) — Multi-column tables, sorting, and tabbed pages.
10. [Creating Custom Widgets: Color Swatch](#10-custom_widget) — Extending GUI.Widget with custom drawing and events.
11. [Theming and Animations](#11-themes_animation) — Switching palettes and animating element transitions.

---

## 1. hello

### Your First Window

Creating a basic window with a label.

Run from command line: `love . tutorial hello`

```lua
-- file: examples/tutorial/hello.lua
local GUI = require("love-gui")

return function(gui)
    local win = gui:createWindow({ title = "Hello", x = 40, y = 40, w = 280, h = 140 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 8 })

    win:add(GUI.Label.new({ text = "First window with love-gui!", layoutProps = { height = "auto" } }))
    return win
end
```

---

## 2. counter

### Buttons and State: Counter

Handling button clicks and dynamic text updates.

Run from command line: `love . tutorial counter`

```lua
-- file: examples/tutorial/counter.lua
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
```

---

## 3. login

### Forms and Inputs: Login Screen

Using TextInput for passwords and form submission.

Run from command line: `love . tutorial login`

```lua
-- file: examples/tutorial/login.lua
local GUI = require("love-gui")

return function(gui)
    local win = gui:createWindow({ title = "Sign in", x = 40, y = 40, w = 300, h = 270 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 6 })

    win:add(GUI.Label.new({ text = "Username", layoutProps = { height = "auto" } }))
    local user = win:add(GUI.TextInput.new({ placeholder = "your name", h = 26 }))

    win:add(GUI.Label.new({ text = "Password", layoutProps = { height = "auto" } }))
    local pass = win:add(GUI.TextInput.new({ password = true, h = 26 }))

    local remember = win:add(GUI.Checkbox.new({ text = "Remember me", layoutProps = { height = "auto" } }))
    local enter = win:add(GUI.Button.new({ text = "Sign in", h = 30 }))
    local status = win:add(GUI.Label.new({ text = "", wrap = true, layoutProps = { height = "auto" } }))

    local function submit()
        if user:getText() == "" then
            status.style = { fg = { 1, 0.45, 0.45 } }
            status:setText("Enter the username.")
            user:focus()
        elseif pass:getText() ~= "1234" then
            status.style = { fg = { 1, 0.45, 0.45 } }
            status:setText("Wrong password (hint: 1234).")
            pass:selectAll()
            pass:focus()
        else
            status.style = { fg = { 0.45, 1, 0.55 } }
            status:setText("Welcome, " .. user:getText() .. "!")
            GUI.Toast.show(gui, "Signed in" .. (remember.checked and " (remembered)" or ""), { kind = "success" })
        end
    end

    enter:on("action", submit)
    pass:on("submit", submit) -- Enter in the password field also submits
    user:on("submit", function() pass:focus() end)

    user:focus()
    return win
end
```

---

## 4. settings

### Controls and Sliders: Settings Screen

Checkboxes, toggles, sliders, and audio controls.

Run from command line: `love . tutorial settings`

```lua
-- file: examples/tutorial/settings.lua
local GUI = require("love-gui")

return function(gui)
    local win = gui:createWindow({ title = "Settings", x = 40, y = 30, w = 340, h = 440 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 8 })

    local function text(s) return GUI.Label.new({ text = s, layoutProps = { height = "auto" } }) end

    win:add(text("Audio"))
    win:add(GUI.Separator.new())
    local sound = win:add(GUI.Checkbox.new({ text = "Sound on", checked = true, layoutProps = { height = "auto" } }))
    local volumeLabel = win:add(text("Volume: 60"))
    local volume = win:add(GUI.Slider.new({ min = 0, max = 100, step = 5, value = 60, h = 20 }))

    win:add(text("Video"))
    win:add(GUI.Separator.new())
    win:add(GUI.Toggle.new({ text = "Fullscreen", layoutProps = { height = "auto" } }))
    for i, name in ipairs({ "Low", "Medium", "High" }) do
        win:add(GUI.Radio.new({ text = name .. " quality", group = "quality", checked = (i == 2),
            layoutProps = { height = "auto" } }))
    end

    win:add(text("Language"))
    local language = win:add(GUI.Dropdown.new({ options = { "English", "Português", "Español" }, selected = 1, h = 26 }))

    local bar = win:add(GUI.ProgressBar.new({ value = 0, layoutProps = { height = "auto" } }))
    local apply = win:add(GUI.Button.new({ text = "Apply", h = 30 }))

    -- The volume only makes sense with the sound on.
    sound:on("change", function(ev)
        volume:setEnabled(ev.value)
        volumeLabel:setText(ev.value and ("Volume: " .. volume.value) or "Volume: muted")
    end)
    volume:on("change", function(ev) volumeLabel:setText("Volume: " .. ev.value) end)

    apply:on("action", function()
        bar:setValue(1)
        GUI.Toast.show(gui, "Language: " .. language:getValue() .. ", volume " .. volume.value)
    end)
    GUI.Tooltip.attach(apply, "Saves the preferences", { delay = 0.4 })

    return win
end
```

---

## 5. todo

### Collections and Lists: Task Manager

Adding items to a list and handling selections.

Run from command line: `love . tutorial todo`

```lua
-- file: examples/tutorial/todo.lua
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
```

---

## 6. calculator

### Grid Layout: Calculator

Arranging buttons in a grid and binding keyboard inputs.

Run from command line: `love . tutorial calculator`

```lua
-- file: examples/tutorial/calculator.lua
local GUI = require("love-gui")

return function(gui)
    local win = gui:createWindow({ title = "Calculator", x = 40, y = 30, w = 240, h = 330, minW = 200, minH = 280 })
    win:setLayout("flex", { direction = "column", padding = 8, gap = 8 })

    local display = win:add(GUI.TextInput.new({ text = "0", readOnly = true, h = 40 }))

    -- Keypad: a grid of 4 columns and 5 equal rows.
    local keys = win:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } }))
    keys:setLayout("grid", {
        columns = { "1fr", "1fr", "1fr", "1fr" },
        rows = { "1fr", "1fr", "1fr", "1fr", "1fr" },
        gap = 6,
    })

    -- Calculation state: accumulated value, pending operation and the number being typed.
    local acc, op, entry, fresh = 0.0, nil, "0", true

    local function show(text)
        entry = text
        display:setText(text)
    end

    local function format(n) return string.format("%.10g", n) end

    local function calculate()
        local b = tonumber(entry) or 0
        if op == "+" then acc = acc + b
        elseif op == "-" then acc = acc - b
        elseif op == "*" then acc = acc * b
        elseif op == "/" then
            if b == 0 then
                acc, op, fresh = 0, nil, true
                show("Error")
                return false
            end
            acc = acc / b
        else
            acc = b
        end
        show(format(acc))
        return true
    end

    local function digit(d)
        if fresh then show(d) else show(entry == "0" and d or entry .. d) end
        fresh = false
    end

    local function dot()
        if fresh then show("0."); fresh = false
        elseif not entry:find(".", 1, true) then show(entry .. ".") end
    end

    local function operator(o)
        if not fresh and not calculate() then return end
        acc = tonumber(entry) or 0
        op, fresh = o, true
    end

    local function equals()
        if op and not fresh and calculate() then op, fresh = nil, true end
    end

    local function clear()
        acc, op, fresh = 0, nil, true
        show("0")
    end

    local function key(text, action, props)
        props = props or {}
        local b = keys:add(GUI.Button.new({ text = text, layoutProps = { colSpan = props.colSpan } }))
        b:on("action", action)
        return b
    end

    key("C", clear, { colSpan = 3 })
    key("/", function() operator("/") end)
    for _, row in ipairs({ { "7", "8", "9", "*" }, { "4", "5", "6", "-" }, { "1", "2", "3", "+" } }) do
        for _, k in ipairs(row) do
            if k:match("%d") then key(k, function() digit(k) end) else key(k, function() operator(k) end) end
        end
    end
    key("0", function() digit("0") end, { colSpan = 2 })
    key(".", dot)
    key("=", equals)

    -- The digits also work from the keyboard (while the focus is inside this window).
    for d = 0, 9 do
        gui.keyboard:bind(tostring(d), function() digit(tostring(d)) end, { scope = win })
    end
    gui.keyboard:bind("escape", clear, { scope = win })

    return win
end
```

---

## 7. dashboard

### Application Layout: Header, Sidebar and Content

Complex multi-container flexbox layouts.

Run from command line: `love . tutorial dashboard`

```lua
-- file: examples/tutorial/dashboard.lua
local GUI = require("love-gui")

-- Classic application layout: header, sidebar, content and footer.
-- Resize the window: the content takes all the space that is left.
return function(gui)
    local win = gui:createWindow({ title = "Dashboard", x = 30, y = 30, w = 480, h = 320, minW = 320, minH = 200 })
    win:setLayout("flex", { direction = "column", gap = 4, padding = 4 })

    -- Header: fixed height, title on the left and a button on the right.
    local header = win:add(GUI.Container.new({ layoutProps = { height = 36 } }))
    header:setLayout("flex", { direction = "row", gap = 8, padding = 6 })
    header:add(GUI.Label.new({ text = "My application", layoutProps = { grow = 1 } }))
    local quit = header:add(GUI.Button.new({ text = "Quit", layoutProps = { width = 60 } }))
    quit:on("action", function() win:close() end)

    -- Body: fixed-width sidebar + content that grows.
    local body = win:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } }))
    body:setLayout("flex", { direction = "row", gap = 4 })

    local sidebar = body:add(GUI.Container.new({ layoutProps = { width = 120 } }))
    sidebar:setLayout("flex", { direction = "column", gap = 4, padding = 6 })

    local content = body:add(GUI.Container.new({ layoutProps = { grow = 1 } }))
    content:setLayout("flex", { direction = "column", padding = 10 })
    local text = content:add(GUI.Label.new({ text = "", wrap = true, layoutProps = { height = "auto" } }))

    local footer = win:add(GUI.Container.new({ layoutProps = { height = 24 } }))
    footer:setLayout("flex", { direction = "row", padding = { left = 8, right = 8, top = 2, bottom = 2 } })
    local status = footer:add(GUI.Label.new({ text = "Ready", layoutProps = { grow = 1 } }))

    local pages = {
        { "Home", "Welcome! This text wraps by itself when the window gets narrow." },
        { "Profile", "The user's profile would go here." },
        { "Help", "Drag the window's edges to see the layout rearrange itself." },
    }
    for _, page in ipairs(pages) do
        local b = sidebar:add(GUI.Button.new({ text = page[1], h = 28 }))
        b:on("action", function()
            text:setText(page[2])
            status:setText("Page: " .. page[1])
        end)
    end
    text:setText(pages[1][2])

    return win
end
```

---

## 8. notepad

### Menus and Dialogs: Text Editor

Menu bars, shortcut keys, and modal confirm dialogs.

Run from command line: `love . tutorial notepad`

```lua
-- file: examples/tutorial/notepad.lua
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
```

---

## 9. contacts

### Tables and Tabs: Contact Manager

Multi-column tables, sorting, and tabbed pages.

Run from command line: `love . tutorial contacts`

```lua
-- file: examples/tutorial/contacts.lua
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
```

---

## 10. custom_widget

### Creating Custom Widgets: Color Swatch

Extending GUI.Widget with custom drawing and events.

Run from command line: `love . tutorial custom_widget`

```lua
-- file: examples/tutorial/custom_widget.lua
local GUI = require("love-gui")

-- A new widget: a value bar that is dragged with the mouse.
-- Derive from GUI.Widget and implement the hooks you need.
local Meter = GUI.Widget:extend()
Meter.styleName = "progress" -- reuses the theme's ProgressBar colors

function Meter:create(props)
    local el = GUI.Widget.create(self, props)
    el.value = el.value or 0 -- from 0 to 1
    el.focusable = true
    return el
end

function Meter:setValue(v)
    v = math.max(0, math.min(1, v))
    if v == self.value then return end
    self.value = v
    self:emit("change", { value = v }) -- semantic event: only listeners on this widget receive it
end

-- Mouse events arrive here. `ev.lx` is the x position inside the widget.
function Meter:handleEvent(ev)
    if ev.type == "mousedown" and ev.button == 1 then
        self.dragging = true
        self:captureMouse() -- keeps receiving the mouse even outside the widget's bounds
        self:setValue(ev.lx / self.w)
    elseif ev.type == "mousemove" and self.dragging then
        self:setValue(ev.lx / self.w)
    elseif ev.type == "mouseup" and ev.button == 1 then
        self.dragging = false
        self:releaseMouse()
    end
end

-- Drawing: (x, y) is the global position. Always use the renderer `r`'s methods.
function Meter:drawSelf(r, x, y)
    r:rect(x, y, self.w, self.h, self:getStyle("bg"), 3)
    r:rect(x, y, self.w * self.value, self.h, self:getStyle("fill"), 3)
    r:printIn(math.floor(self.value * 100) .. "%", x, y, self.w, self.h, "center",
        self:getStyle("fg"), r:getFont(14))
end

return function(gui)
    local win = gui:createWindow({ title = "Custom widget", x = 40, y = 40, w = 300, h = 130 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 10 })

    local meter = win:add(Meter.new({ value = 0.35, h = 24 }))
    local label = win:add(GUI.Label.new({ text = "Drag the bar", layoutProps = { height = "auto" } }))
    meter:on("change", function(ev) label:setText(string.format("Value: %.2f", ev.value)) end)

    return win
end
```

---

## 11. themes_animation

### Theming and Animations

Switching palettes and animating element transitions.

Run from command line: `love . tutorial themes_animation`

```lua
-- file: examples/tutorial/themes_animation.lua
local GUI = require("love-gui")

-- Switching the theme at runtime and animations.
return function(gui)
    local win = gui:createWindow({ title = "Themes and animation", x = 40, y = 40, w = 360, h = 250 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 8 })

    -- Theme picker: Theme.list() returns only the themes that are available.
    win:add(GUI.Label.new({ text = "Theme", layoutProps = { height = "auto" } }))
    local themes = GUI.Theme.list()
    local picker = win:add(GUI.Dropdown.new({ options = themes, h = 26 }))
    for i, name in ipairs(themes) do
        if name == "dark" then picker:setSelected(i, true) end
    end
    picker:on("change", function(ev) gui:setTheme(ev.value) end)

    -- Track with an "absolute" layout: the children keep x/y, so they can be animated.
    local track = win:add(GUI.Container.new({ layoutProps = { height = 50 } }))
    track:setLayout("absolute")
    local box = track:add(GUI.Container.new({ x = 8, y = 8, w = 34, h = 34 }))

    local go = win:add(GUI.Button.new({ text = "Move the box", h = 28 }))
    local fade = win:add(GUI.Button.new({ text = "Flash the window", h = 28 }))

    local atRight = false
    go:on("action", function()
        atRight = not atRight
        box:animate({ x = atRight and (track.w - 42) or 8 }, { duration = 0.5, easing = "cubicOut" })
    end)

    fade:on("action", function()
        win:animate({ opacity = 0.3 }, {
            duration = 0.25,
            onComplete = function() win:animate({ opacity = 1 }, { duration = 0.25 }) end,
        })
    end)

    return win
end
```

---

## Next Steps

Explore the complete documentation:

- [API Reference Index](api/index.md) — Fast lookup for all 45+ widgets.
- [Layout Engines Guide](guides/layouts.md) — Flex, Grid, Anchors, and Absolute layouts.
- [Events & Input System Guide](guides/events-and-input.md) — Bubbling, capturing, and input handling.
- [Windows & Docking Guide](guides/windows-and-docking.md) — Desktop docking and window management.
- [Theming & Styling Guide](guides/theming-and-styling.md) — Palettes, 9-patch, and custom themes.
