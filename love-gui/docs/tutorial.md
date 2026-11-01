# Tutorial: from zero to your first application

This tutorial teaches you to build programs with **love-gui**, step by step, even if you have never made a
graphical interface before. Each chapter presents a **complete** program (counter, login form, task list,
calculator, notepad…) and explains what every part does.

You need:

- [LÖVE 12.0](https://love2d.org) installed (the library uses LuaJIT);
- basic Lua knowledge: variables, functions, tables and `for`.

> **Every program in this tutorial is ready and tested** in `love-gui/examples/tutorial/`.
> To see any of them running without copying anything, run this at the root of this repository:
> `love . tutorial counter` (replace `counter` with the example's name; with no name, the command lists them all).
> The code shown here is exactly the files' code: the test suite (`love . --test`) checks that.

## Contents

**Part 1 — Getting started**
1. [Installation and minimal project](#1-installation-and-minimal-project)
2. [Your first window](#2-your-first-window)
3. [How the library works](#3-how-the-library-works)

**Part 2 — Building applications**

4. [Buttons, events and layout: a counter](#4-buttons-events-and-layout-a-counter)
5. [Text fields: a login form](#5-text-fields-a-login-form)
6. [Options and values: a settings screen](#6-options-and-values-a-settings-screen)
7. [Lists: a task app](#7-lists-a-task-app)
8. [Grid and keyboard: a calculator](#8-grid-and-keyboard-a-calculator)
9. [Application layout: header, sidebar and footer](#9-application-layout-header-sidebar-and-footer)
10. [Menus, dialogs and shortcuts: a notepad](#10-menus-dialogs-and-shortcuts-a-notepad)
11. [Tabs, tables and forms: a contact book](#11-tabs-tables-and-forms-a-contact-book)

**Part 3 — Customization**

12. [Themes, styles and animations](#12-themes-styles-and-animations)
13. [Creating your own widget](#13-creating-your-own-widget)

**Part 4 — Quick reference**

14. [Widget guide: which one to use?](#14-widget-guide-which-one-to-use)
15. [Layout: summary](#15-layout-summary)
16. [Keyboard and focus](#16-keyboard-and-focus)
17. [Debugging and testing](#17-debugging-and-testing)
18. [Common mistakes](#18-common-mistakes)
19. [Editor autocomplete](#19-editor-autocomplete)
20. [Organizing a larger application](#20-organizing-a-larger-application)

---

# Part 1 — Getting started

## 1. Installation and minimal project

Copy the `love-gui/` folder to the root of your LÖVE project:

```text
my-app/
├── conf.lua
├── main.lua
└── love-gui/
```

`conf.lua` asks for LÖVE 12.0 and makes the window resizable:

```lua
function love.conf(t)
    t.version = "12.0"
    t.window.title = "My app"
    t.window.resizable = true
end
```

`main.lua` is a **fixed skeleton**: it creates the GUI and forwards LÖVE's events (mouse, keyboard,
text) to it. You write this once and almost never touch it again:

```lua
local GUI = require("love-gui")
local gui

function love.load()
    love.keyboard.setKeyRepeat(true)   -- repeats Backspace and arrows when the key is held
    gui = GUI.new({ theme = "dark" })  -- the context: holds the tree of elements

    -- >>> Your app's interface goes here <<<
end

function love.update(dt) gui:update(dt) end

function love.draw()
    love.graphics.clear(gui.theme:color("window"))   -- background in the theme's color
    gui:draw()
end

function love.resize(w, h) gui:resize(w, h) end

function love.mousemoved(x, y, dx, dy, istouch) gui:mousemoved(x, y, dx, dy, istouch) end
function love.mousepressed(x, y, button, istouch, presses) gui:mousepressed(x, y, button, istouch, presses) end
function love.mousereleased(x, y, button, istouch, presses) gui:mousereleased(x, y, button, istouch, presses) end
function love.wheelmoved(dx, dy) gui:wheelmoved(dx, dy) end
function love.keypressed(key, scancode, isrepeat) gui:keypressed(key, scancode, isrepeat) end
function love.keyreleased(key, scancode) gui:keyreleased(key, scancode) end
function love.textinput(text) gui:textinput(text) end
```

Each example in this tutorial is a file that returns **a function that receives `gui` and builds the
interface**. To use one, save it next to `main.lua` (for example `hello.lua`) and call it in `love.load`:

```lua
    require("hello")(gui)
```

> The mouse handlers return `true` when there was a GUI element under the cursor. If your game also
> reacts to clicks, ignore them when the GUI consumed them:
> `if gui:mousepressed(x, y, b) then return end`.

## 2. Your first window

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

Run it (`love .`) and you already have a real window: drag it by the title bar, resize it by the
edges, minimize it, maximize it (also by double-clicking the bar) and close it.

Line by line:

- `gui:createWindow({...})` creates a window. `x, y` is the position, `w, h` the size in pixels.
- `win:setLayout("flex", {...})` says the window's children will be arranged in a **column**, with
  `padding` (inner margin) and `gap` (space between children).
- `win:add(widget)` puts a widget inside the window. Every widget is created with `GUI.Type.new({ props })`.
- `layoutProps = { height = "auto" }` asks the layout: "measure the content and use that height". Without it,
  the label would have height 0 and **would not show up** (see [chapter 18](#18-common-mistakes)).

## 3. How the library works

Four ideas explain almost everything.

**1. Everything is a tree of elements.** Window → containers → widgets. `parent:add(child)` inserts at the end
(the last child is on top). `child:destroy()` removes and destroys the element and its descendants.

```lua
parent:add(child)        -- adds (moves it, if it already had another parent)
parent:remove(child)     -- only detaches
child:destroy()          -- detaches and destroys
child:bringToFront()
```

Adding an element to itself or to a descendant raises an error: the tree never has cycles.

**2. Props in the constructor, methods afterwards.** Every widget accepts the element props (`x`, `y`, `w`, `h`,
`visible`, `enabled`, `padding`, `margin`, `style`, `layoutProps`…) plus its own:

```lua
local b = GUI.Button.new({ x = 10, y = 10, w = 120, h = 28, text = "Save", enabled = false })
b:setText("Write")       -- changing later: use the setters (setText, setSize, setVisible, setEnabled...)
```

Always use the setters: they tell the tree to recompute the layout. Assigning `el.w = 100` directly
does not tell it.

**3. Events say what the user did.** Register a function with `element:on("type", function)`:

```lua
button:on("action", function() print("clicked!") end)
slider:on("change", function(ev) print("value:", ev.value) end)
```

**4. The frame has a fixed order:** input → `update` → animations → layout → `draw`. The layout is only
recomputed when something invalidates it; idle screens cost almost nothing.

**Coordinates.** `x, y` are **relative to the parent**. `w, h` is the outer box (it includes border and padding).
For the position on the screen: `el:getGlobalPosition()`.

---

# Part 2 — Building applications

## 4. Buttons, events and layout: a counter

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

**Flex layout.** It is the engine you will use the most. `direction = "column"` stacks the children; `"row"`
puts them side by side. To say how each child takes up space, use `layoutProps`:

| `layoutProps` | Meaning |
|---|---|
| `height = 30` / `width = 90` | fixed size on the axis (in pixels) |
| `height = "auto"` | measure the content (text + padding) |
| `grow = 1` | share the space that is left over (two children with `grow = 1` end up equal) |

Here the `row` has a fixed height (30) and its three buttons have `grow = 1`, so they share the width.

**Containers.** `GUI.Container.new({ transparent = true })` is an invisible box used only to group
and arrange widgets (without `transparent` it draws a panel).

**Button events.** `"action"` fires when the button is clicked (or activated with Enter/Space). The
callback runs and, afterwards, you update the interface with `setText`, `setEnabled`… The `-1` button is
disabled when the counter is zero: disabled widgets receive no clicks and perform no actions.

## 5. Text fields: a login form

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

What is new:

- **`GUI.TextInput`** is the single-line field: `placeholder` (hint text), `password = true`,
  `maxLength`, `readOnly`. Read: `input:getText()`. Write: `input:setText("...")`.
- Field events: `"change"` (on every edit; `ev.text`) and `"submit"` (Enter).
- `widget:focus()` moves keyboard focus; `input:selectAll()` selects the text.
- `label.style = { fg = {r, g, b} }` changes the text color of that label only (colors go from 0 to 1).
- `GUI.Toast.show(gui, "message", { kind = "success" })` shows a temporary notice in the corner of the screen
  (`kind`: `info`, `success`, `warning`, `error`).
- Caret, mouse selection, Ctrl+C/X/V and Ctrl+Z/Y already work, accents (UTF-8) included.

`GUI.TextArea` is the multiline field (with scrolling and automatic line wrapping); `GUI.SpinBox` is a
numeric field with up/down buttons.

## 6. Options and values: a settings screen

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

| Widget | What for | Event | Value |
|---|---|---|---|
| `Checkbox` | independent on/off | `change` | `ev.value` (boolean) |
| `Toggle` | same, switch look | `change` | `ev.value` |
| `Radio` | one option among several; same `group` = exclusive | `change` | `ev.value` |
| `Slider` | a number in a range (`min`, `max`, `step`) | `change` | `ev.value` |
| `Dropdown` | choosing from a drop-down list | `change` | `ev.index`, `ev.value` |
| `ProgressBar` | progress (display only) | — | `setValue(0..1)` |

Tips:

- Read the current state at any time: `checkbox.checked`, `slider.value`, `dropdown:getValue()`.
- Change it from code with `setChecked(v)` / `setValue(v)`. They also fire `change`; pass `true`
  as the last argument (`setValue(30, true)`) to update **without** firing the event.
- `GUI.Tooltip.attach(widget, "text")` shows a hint when the mouse rests on the widget.
- `GUI.Separator.new()` is a dividing line.

## 7. Lists: a task app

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

- **`GUI.List`** shows a column of items and is **virtualized**: only the visible rows are drawn,
  so lists with thousands of items are as light as small ones.
- Items can be text (`"Apple"`) or tables like here. In that case `getText(item)` says how to display each
  one. After changing an item directly, call `list:refresh()`.
- Events: `"change"` (the selection changed; `ev.index`, `ev.indices`) and `"activate"` (double click or Enter).
- Methods: `addItem`, `removeItem(i)`, `setItems`, `getItem(i)`, `getSelectedIndex()`. With
  `multiple = true`, Ctrl/Shift select several.
- The list grows with the window because it has `grow = 1` in the Flex column.

## 8. Grid and keyboard: a calculator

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

**Grid layout.** It arranges the children in rows and columns. `columns = { "1fr", "1fr", "1fr", "1fr" }` creates
4 equal columns (`fr` = fraction of the free space; there are also pixels, such as `90`, and `"auto"`). Children
take the next free cell, in the order they were added; `colSpan = 3` makes the `C` button
take 3 columns.

**State separate from the interface.** The variables `acc`, `op`, `entry` and `fresh` hold the calculation; the buttons
only call functions (`digit`, `operator`, `equals`) that update the state and the display. This habit makes
any application easier to maintain.

**Keyboard shortcuts.** `gui.keyboard:bind("5", function, { scope = win })` binds a key to a function.
With `scope`, the shortcut only applies when the focus is inside that window. Combinations use `+`:
`"ctrl+s"`, `"ctrl+shift+n"`, `"f5"`.

## 9. Application layout: header, sidebar and footer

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

This is the skeleton of most applications. Two nested Flex layouts:

```text
window (column)
├── header      fixed height 36           (row: the title grows, the button is fixed)
├── body        grow = 1 (takes the rest) (row)
│   ├── sidebar  fixed width 120
│   └── content  grow = 1
└── footer      fixed height 24
```

**Try it:** run `love . tutorial dashboard` and drag the window's edge. The header and footer keep their
height, the sidebar keeps its width and only the content stretches, with the text wrapping by itself.

Points of attention:

- `padding = { left = 8, right = 8, top = 2, bottom = 2 }`: `padding` and `margin` accept a number or a
  table per side.
- `win:close()` closes and destroys the window.
- [Chapter 15](#15-layout-summary) summarizes the Flex, Grid and anchors options.

## 10. Menus, dialogs and shortcuts: a notepad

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

This program brings together several pieces of a real application:

- **`GUI.MenuBar`:** menu bar. Each menu has `text` and `items`; each item has `text`, `action`,
  `shortcut` (just a text displayed beside it, like `"Ctrl+S"`; what **makes** the shortcut work is
  `keyboard:bind`), `separator = true` for a line and `items = {...}` for submenus.
  Context menus (right click) use `GUI.Menu.show(gui, items, x, y)`.
- **Modal dialog:** `createWindow({ modal = true, ... })`. A dark veil blocks the windows behind; focus
  goes into the dialog and returns when it closes. The `"outsideclick"` event fires if the user clicks on the
  veil.
- **Preventing the close:** the window's `"close"` event is cancelable. `ev:preventDefault()` keeps the
  window open; here we use that to ask before discarding changes. The `forceClose` variable
  avoids asking again when the user answers "Yes".
- **Files:** `love.filesystem.write/read/getInfo` save in LÖVE's data folder. To pick files through a window
  use `GUI.FileDialog.show` (`docs/widgets.md`).
- **Silent events:** `area:setText(text, true)` changes the text without firing `"change"`, so opening a
  file does not mark the document as modified.
- **`gui:setTheme("light")`** switches the theme of all windows at runtime.

## 11. Tabs, tables and forms: a contact book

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

- **`GUI.Tabs`:** `tabs:addTab("Title")` returns that tab's `Container`; each tab keeps its own
  state (typed text, scroll) even when hidden. `tabs:select(i)` switches tabs from code; the `"change"`
  event notifies when the user switches.
- **`GUI.Table`:** `columns` defines the title (`title`), the field (`key`), `width`, `align` and `sortable`; `rows` are
  plain tables indexed by `key`. Clicking the header of a `sortable` column sorts without changing
  `rows`. `getSelectedRow()` returns the selected row **as displayed** (it may be sorted); that is why
  the removal looks for the row in `contacts.rows` before calling `removeRow(i)`.
- **Grid as a form:** two columns, a 90 px one for labels and a `"1fr"` one that stretches. The button
  uses `layoutProps = { col = 2 }` to sit in the second column.
- **`GUI.Tree`** (trees) follows the same model as `List` and `Table`:

  ```lua
  local tree = GUI.Tree.new({
      nodes = {
          { text = "src", expanded = true, children = { { text = "main.lua" }, { text = "gui.lua" } } },
          { text = "README.md" },
      },
      w = 200, h = 140,
  })
  tree:on("toggle", function(ev) print(ev.node.text, ev.expanded) end)
  ```

---

# Part 3 — Customization

## 12. Themes, styles and animations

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

### Themes

`gui:setTheme("light")` switches the theme of the whole interface without changing the widgets' code. Built-in
themes: `classic`, `dark`, `light` and `win98css`; `sproutlands` shows up if the art files are
installed. `GUI.Theme.list()` returns the available ones (it is what the picker above uses).

To create your own theme, derive from another and swap only what you want:

```lua
GUI.registerTheme("ocean", {
    extends = "dark",
    colors = { accent = { 0.2, 0.7, 0.9 }, window = { 0.05, 0.1, 0.15 } },
    styles = {
        button = { bg = "@accent", hover = { bg = { 0.3, 0.8, 1 } } },
    },
})
gui:setTheme("ocean")
```

### Style of a specific widget

Properties in `el.style` apply only to that widget and beat the theme's. The states (`hover`,
`pressed`, `checked`, `focused`, `disabled`) have sub-tables. Texts like `"@accent"` point to theme
colors.

```lua
local danger = GUI.Button.new({
    text = "Delete",
    style = {
        bg = { 0.7, 0.15, 0.15 },
        hover = { bg = { 0.85, 0.2, 0.2 } },   -- only with the mouse over it
    },
})
```

Precedence (highest first): `el.style[state]` → `el.style` → theme → default value. Details in
`docs/themes.md`.

### Animations

`el:animate({ field = finalValue, ... }, options)` takes numeric fields (and colors) from the current value to the
final one. Options: `duration` (seconds), `delay`, `easing`, `onComplete`.

```lua
el:animate({ opacity = 0, x = 200 }, { duration = 0.3, easing = "quadOut",
    onComplete = function() el:destroy() end })

local tween = el:animate({ x = 400 }, { duration = 2 })
tween:cancel()   -- stops where it is, without onComplete
tween:finish()   -- jumps to the end and calls onComplete
```

Easings: `linear`, `quadIn`, `quadOut`, `quadInOut`, `cubicOut`, `backOut` (or a function `f(t)`).
**Note:** an automatic layout (Flex, Grid) repositions the children and overwrites animated `x`/`y`/`w`/`h`.
That is why the example animates the box inside a container with an `"absolute"` layout. Animating
`opacity` and colors works anywhere. Animations of destroyed elements are cancelled by themselves.

## 13. Creating your own widget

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

A widget is a class that derives from `GUI.Widget`. You implement only the **hooks** you need:

| Hook | When it is called |
|---|---|
| `drawSelf(r, x, y)` | draw inside `(x, y, self.w, self.h)`; `x, y` are global |
| `updateSelf(dt)` | every frame |
| `measureSelf()` | content size (used by `width/height = "auto"`) |
| `layoutSelf()` | after the size changed |
| `handleEvent(ev)` | every event that reaches the widget (mouse, keyboard, focus…) |
| `onDestroy()` | cleanup |

Golden rules:

- **Draw only with the renderer `r`** (`r:rect`, `r:border`, `r:printIn`, `r:image`, `r:line`, `r:circle`…). It
  handles clipping and restores the graphics state. Do not use `love.graphics.translate/scale/rotate`
  inside `drawSelf`.
- **Use the theme:** `self:getStyle("bg")`, `getStyle("fg")`… and pick an existing `styleName`
  (`"button"`, `"progress"`, `"panel"`…) to inherit the colors.
- `self:emit("change", { value = v })` fires a **semantic event** that only reaches whoever registered
  `on("change", ...)` on this widget.
- To receive the mouse even outside the widget (drags), use `self:captureMouse()` in `mousedown` and
  `self:releaseMouse()` in `mouseup`.
- Call the setters (or `self:invalidateLayout()`) when a property changes the widget's size.

---

# Part 4 — Quick reference

## 14. Widget guide: which one to use?

| I need… | Use |
|---|---|
| Group and arrange | `Container`, `Window`, `Tabs`, `Accordion` |
| Show text | `Label` (`wrap = true` wraps lines; `markup = true` accepts `[color=#f80]…[/color]`) |
| Show an image | `Image` (`path` or `image`; `fit = "contain"/"cover"/"stretch"`) |
| An action | `Button` (optional `icon`) |
| Yes/no | `Checkbox`, `Toggle` |
| One among a few | `Radio` (same `group`), `Dropdown` |
| A number | `Slider`, `SpinBox` |
| Short / long text | `TextInput` / `TextArea` |
| Text with suggestions | `ComboBox` |
| Source code | `CodeEditor` (syntax highlighting and line numbers) |
| List of items | `List` (data), `ListView` (any widgets) |
| Hierarchy | `Tree` |
| Data in columns | `Table` |
| Menus | `MenuBar`, `Menu` (context) |
| Choose a file | `FileDialog` |
| Notices | `Toast`, `Tooltip` |
| Progress | `ProgressBar` |
| Log/console | `LogView`, `Console` |
| Presentation/collapsing | `Carousel`, `Accordion` |
| Node graph | `GraphEditor` |

All props, methods and events of each one are in `docs/widgets.md`. To see them all working,
run the gallery: `love .` at the repository root.

**Most used semantic events:**

| Widget | Event | Fields |
|---|---|---|
| `Button` | `action` | — |
| `Checkbox`, `Radio`, `Toggle` | `change` | `ev.value` (boolean) |
| `Slider`, `SpinBox`, `Scrollbar` | `change` | `ev.value` (number) |
| `TextInput`, `TextArea` | `change`, `submit` | `ev.text` |
| `List`, `Tree`, `Table` | `change`, `activate` | `ev.index`, `ev.indices` |
| `Dropdown` | `change` | `ev.index`, `ev.item`, `ev.value` |
| `Tabs` | `change` | `ev.index` |
| `Window` | `close`, `statechange`, `activate` | `ev.state` |

**Input events** (they bubble up to the root, as in HTML): `mousedown`, `mouseup`, `mousemove`,
`click`, `wheel`, `mouseenter`, `mouseleave`, `keydown`, `keyup`, `textinput`, `focus`, `blur`.
The event has `ev.type`, `ev.target`, `ev.x/ev.y` (global), `ev.lx/ev.ly` (local to the element),
`ev.button`, `ev.key`. `ev:stopPropagation()` stops it from going up to the parent and `ev:preventDefault()` cancels the
GUI's default action. See `docs/events.md`.

```lua
panel:on("mousedown", function(ev)
    if ev.button == 2 then   -- right button: context menu
        GUI.Menu.show(gui, {
            { text = "Copy", shortcut = "Ctrl+C", action = function() print("copy") end },
            { separator = true },
            { text = "Mode", items = { { text = "Light", checked = true }, { text = "Dark" } } },
            { text = "Delete", enabled = false },
        }, ev.x, ev.y)
    end
end)
```

## 15. Layout: summary

Without an engine, the children stay at the `x, y` you define. To arrange them automatically, choose an engine
on the **container** with `container:setLayout(name, options)` and adjust each **child** with `layoutProps`.

| Engine | Container options | Child's `layoutProps` |
|---|---|---|
| `"flex"` | `direction` (`"row"`/`"column"`), `gap`, `padding`, `justify` (`start`, `center`, `end`, `between`, `around`), `align` (`start`, `center`, `end`, `stretch`), `wrap` | `grow`, `shrink`, `alignSelf`, `width`, `height` |
| `"grid"` | `columns`, `rows` (pixels, `"auto"` or `"Nfr"`), `gap`, `padding` | `col`, `row`, `colSpan`, `rowSpan`, `halign`, `valign` |
| `"anchors"` | — | `anchors = { left, top, right, bottom }` (distance from the edges) |
| `"absolute"` | — | uses the child's `x, y, w, h` |

Common to all children: `width`/`height` (number or `"auto"`), `minW`, `maxW`, `minH`, `maxH`, `margin`.

```lua
-- Anchors: a button always 8 px from the bottom-right corner.
area:setLayout("anchors")
area:add(GUI.Button.new({ text = "Corner", w = 80, h = 24,
    layoutProps = { anchors = { right = 8, bottom = 8 } } }))
```

With two opposite anchors (`left` + `right`) the child stretches horizontally.

**Scrolling.** `GUI.Container.new({ overflow = "auto" })` shows bars only when the content exceeds the
size (`"scroll"` always, `"hidden"` only clips). From code: `scrollTo(x, y)`, `scrollBy(dx, dy)`,
`scrollIntoView(el)`.

```lua
local scroller = GUI.Container.new({ w = 240, h = 160, overflow = "auto" })
scroller:setLayout("flex", { direction = "column", gap = 4 })
for i = 1, 50 do
    scroller:add(GUI.Label.new({ text = "Line " .. i, layoutProps = { height = "auto" } }))
end
```

All the details (box model, `wrap`, limits, advanced grid) are in `docs/layouts.md`.

## 16. Keyboard and focus

- **Tab / Shift+Tab** walk through the `focusable` widgets, in order, without leaving the active window. To exclude a
  widget from the order: `tabStop = false`. Disabled widgets are skipped.
- Buttons activate with **Enter/Space**; lists, menus, tabs and sliders respond to the arrows.
- The focus outline only appears after the keyboard has been used.
- **Focus, active window and mouse capture are different things:** focus receives the keys, the active
  window is the one in front and capture makes a widget keep receiving the mouse during a drag.

```lua
local id = gui.keyboard:bind("ctrl+s", function(ev) print("save") end)
gui.keyboard:bind("f5", reload, { repeatable = false })
gui.keyboard:bind("ctrl+enter", send, { scope = editorWindow })  -- only with focus inside editorWindow
gui.keyboard:unbind(id)
```

Modifiers (`ctrl`, `shift`, `alt`, `gui`) must match exactly. If the callback returns `false`, the key
goes on. Shortcuts do not steal keys from a text field that handles them (like
`ctrl+c`). Details in `docs/keyboard.md`.

## 17. Debugging and testing

- **Debug overlay:** `gui:setDebug(true)` shows the bounds of every element, the element under the
  cursor, the effective clip, focus, capture and FPS/memory. In `love .` at the repository root, **F12**
  toggles it.
- **Tree as text:** `print(GUI.Debug.dump(gui))` (`*` focus, `>` hover, `#` capture).
- **Testing your app:** build the interface in a context, simulate events and check the result, as the
  `love-gui/testing/test_tutorial.lua` file does for this tutorial's examples (`ctx:mousepressed(...)`,
  `ctx:update(0)`, `label.text`…). Run the repository's suite with `love . --test`
  (`lovec.exe` on Windows to see the output). See `docs/testing.md`.
- **Measuring performance:** `love . --bench`.

## 18. Common mistakes

| Symptom | Cause and fix |
|---|---|
| The widget **does not show up** | It ended up with size 0. Give it `w`/`h`, or `layoutProps = { height = "auto" }`, or `grow = 1`. |
| Everything at position (0, 0) | You forgot to call `setLayout("flex", ...)` on the container, or the children have the same `x, y`. |
| Nothing responds to clicks | You did not forward `love.mousepressed` etc. to `gui` (chapter 1). |
| Backspace/arrows do not repeat | `love.keyboard.setKeyRepeat(true)` is missing in `love.load`. |
| You set `el.w = 100` and nothing changed | Use `el:setSize(w, h)`: the setters notify the tree. |
| A Flex child in a column does not stretch in height | In a column, a fixed `height` comes from `h` or `layoutProps.height`; use `grow = 1` to take the rest. |
| The `x`/`y` animation "snaps back" by itself | An automatic layout overwrites the position; animate inside an `"absolute"` container or animate `opacity`/colors. |
| `change` fires when I only update the value | Pass `true` at the end: `setValue(v, true)`. |
| "unknown example" error | `love . tutorial <name>` only accepts the names in `examples/tutorial/init.lua`. |
| A theme does not show up in the list | Packages with art (`sproutlands`) only show up if the files are on disk; check `GUI.Theme.list()`. |

## 19. Editor autocomplete

The library is annotated for the Lua Language Server (the **Lua** extension for VSCode). Configure LÖVE's
addon in your project's `.vscode/settings.json`:

```json
{
    "Lua.runtime.version": "LuaJIT",
    "Lua.workspace.library": ["${3rd}/love2d/library"]
}
```

You get suggested props in the constructors, chained return types (`gui:createWindow` returns `GUI.Window`;
`win:add(w)` returns the type of `w`) and documentation on hover. Details in `docs/editor.md`.

## 20. Organizing a larger application

1. **One function per screen.** Each window or panel is a `build(gui)` function (like the examples), in its
   own file, that returns the window. `main.lua` only calls them.
2. **State outside the widgets.** Keep the data in Lua tables; the widgets only display it. Events
   change the state and a `refresh()` function updates the interface (like `refresh` in the task app).
3. **Reuse pieces.** A function that creates and returns a group of widgets (for example, a "form row": label + field)
   avoids repetition.
4. **Repeated widgets become a class.** If you copy the same drawing in several places, create a widget
   (chapter 13).
5. **Test without opening the window.** As the test file shows, you can simulate clicks and check the
   result in an in-memory context.

## Next steps

- `love .` opens the gallery with all the widgets in all the themes.
- Larger ready-made applications to study: `love . editor` (text editor with menus, search and
  dialogs), `love . picker` (color picker with custom widgets) and `love . shader` (node-based shader
  editor). The code is in `love-gui/examples/apps/`.
- `docs/widgets.md`: all the props, methods and events of each widget.
- `docs/architecture.md`: design decisions (events, focus versus capture, coordinates).
- `docs/faq.md`: frequently asked questions and solutions to common problems.
