# AI Agent Guide: Building Applications with `love-gui`

Welcome! This guide is written specifically for AI agents (and human developers) who want to **build interfaces, tools, and games using `love-gui`**. It provides a rapid, high-density reference for creating windows, composing layouts, using all 35+ widgets, handling events, and theming.

---

## 1. Minimal Application Setup

To use `love-gui`, require `"love-gui"` in your root `main.lua` and forward LÖVE's callbacks:

```lua
local GUI = require("love-gui")
local gui

function love.load()
    love.keyboard.setKeyRepeat(true) -- essential for smooth text field editing
    gui = GUI.new({ theme = "dark" }) -- built-in themes: "dark", "light", "win98", "classic"

    -- Create your windows / UI here
    local win = gui:createWindow({
        title = "My Application",
        x = 50, y = 50, w = 400, h = 300,
        resizable = true,
    })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 8 })

    win:add(GUI.Label.new({ text = "Hello from love-gui!" }))
    local btn = win:add(GUI.Button.new({ text = "Click Me", icon = "star" }))
    btn:on("action", function()
        GUI.Dialog.alert(gui, { title = "Alert", message = "Button was clicked!" })
    end)
end

function love.update(dt) gui:update(dt) end
function love.draw()
    love.graphics.clear(gui.theme:color("window") or { 0.12, 0.12, 0.14 })
    gui:draw()
end
function love.resize(w, h) gui:resize(w, h) end
function love.mousemoved(...) gui:mousemoved(...) end
function love.mousepressed(...) gui:mousepressed(...) end
function love.mousereleased(...) gui:mousereleased(...) end
function love.wheelmoved(...) gui:wheelmoved(...) end
function love.keypressed(...) gui:keypressed(...) end
function love.keyreleased(...) gui:keyreleased(...) end
function love.textinput(...) gui:textinput(...) end
function love.gamepadpressed(...) gui:gamepadpressed(...) end
function love.gamepadreleased(...) gui:gamepadreleased(...) end
function love.gamepadaxis(...) gui:gamepadaxis(...) end
function love.touchpressed(...) gui:touchpressed(...) end
function love.touchmoved(...) gui:touchmoved(...) end
function love.touchreleased(...) gui:touchreleased(...) end
```

> **Convenience helper:** Calling `gui:attach({ clear = true })` in `love.load` automatically hooks all the above LÖVE callbacks for you!

### Writing less code (short forms)

All of these are optional and mix freely with the long forms used in the rest of this guide:

```lua
local Label, Button, Checkbox, TextInput = GUI.Label, GUI.Button, GUI.Checkbox, GUI.TextInput

local win = gui:createWindow { title = "Sign in", w = 300, h = 220 }  -- `Class{...}` == `Class.new({...})`
win:flex { direction = "column", padding = 12, gap = 6 }              -- == win:setLayout("flex", {...}); returns win

local pass = TextInput { password = true, h = 26, on = { submit = function() print("enter") end } }
win:add(                                                              -- several children in one call
    Label("Password", { h = "auto" }),     -- positional: text, props; h = "auto" == layoutProps.height = "auto"
    pass,
    Checkbox("Remember me", true, function(ev) print(ev.value) end),  -- text, checked, "change" listener
    Button("Sign in", function() print("go") end, { grow = 1 })       -- text, "action" listener, props
)
```

- `on = { event = fn }` registers listeners from the constructor (no more `local x = ...; x:on(...)`).
- `grow`, `shrink`, `alignSelf` and `w`/`h = "auto"` go straight in the props instead of `layoutProps = { ... }`.
- Positional forms exist for `Label`, `Button`, `Checkbox`, `Radio` and `Toggle`; everything else takes a props table.
- Repeated patterns are best wrapped in small local helper functions in your app.

---

## 2. Windows, Dialogs & Docking System

### 2.1 Floating & Modal Windows
Create windows via `gui:createWindow(props)`:

```lua
local win = gui:createWindow({
    title = "Tool Panel",
    x = 100, y = 80, w = 320, h = 240,
    resizable = true,     -- default true
    minimizable = true,   -- default true
    maximizable = true,   -- default true
    closable = true,      -- default true
    alwaysOnTop = false,  -- keeps window above normal floating windows
    dockable = true,      -- enables drag-and-drop docking
    workspace = 1,        -- state ID (default: the state active when the window is created)
    allWorkspaces = false, -- true makes the window appear in every state
})
```

- **States (workspaces):** Switch the active state with `gui:setWorkspace(id)` / `gui:getWorkspace()` (stored only in the context). Any element or window tagged with `workspace = id` is drawn, updated and hit-tested only while that state is active (its children follow it). Elements with no tag belong to every state; windows get the state active at creation. Set `allWorkspaces = true` (or `setAllWorkspaces(true)`) to keep one in every state.
- **Modal Windows:** Set `modal = true` in props or call `gui:getWindowManager():showModal(win)`. A modal blocks interaction with windows behind it until closed.
- **Pre-built Dialogs (`GUI.Dialog`):**
  ```lua
  -- Alert:
  GUI.Dialog.alert(gui, { title = "Notice", message = "Operation completed successfully." })

  -- Confirm:
  GUI.Dialog.confirm(gui, {
      title = "Delete File?",
      message = "Are you sure you want to permanently delete this?",
      onConfirm = function() print("Deleted!") end,
  })

  -- Prompt:
  GUI.Dialog.prompt(gui, {
      title = "Rename",
      message = "Enter new name:",
      value = "document.txt",
      onSubmit = function(val) print("New name:", val) end,
  })
  ```

### 2.2 Docking & Splitting (IDE / Blender / VS Code style)
`love-gui` has a built-in binary split docking engine (`DockNode`):

```lua
local mgr = gui:getWindowManager()
mgr:setDocking(true) -- enables docking workspace and drop-zone compasses

-- Dock window to an edge ("left", "right", "top", "bottom", "center", or "tab"):
local leftWin = gui:createWindow({ title = "Hierarchy", dock = "left", dockRatio = 0.25 })
local centerWin = gui:createWindow({ title = "Scene View", dock = "center" })
local rightWin = gui:createWindow({ title = "Inspector", dock = "right", dockRatio = 0.3 })

-- Tab grouping: dock another window into the same node as a tab:
local consoleWin = gui:createWindow({ title = "Console", dock = "tab", dockTarget = centerWin })
```

---

## 3. Layout Engines: Arranging Elements Cleanly

Set the layout of any `Window` or `Container` with `el:setLayout(engineName, options)`:

### 3.1 Flexbox Layout (`"flex"`) — Most Common
Arranges children in rows or columns with optional wrapping and gap.

```lua
container:setLayout("flex", {
    direction = "row",        -- "row" or "column" (default "column")
    gap = 8,                  -- space between items in px
    crossGap = 8,             -- gap between wrapped lines
    padding = 10,             -- container inner padding
    align = "stretch",        -- cross-axis: "start", "center", "end", "stretch"
    justify = "start",        -- main-axis: "start", "center", "end", "space-between", "space-around"
    wrap = false,             -- true allows items to wrap into multiple lines
})

-- Child properties inside flex (`layoutProps`):
container:add(GUI.TextInput.new({
    layoutProps = {
        grow = 1,             -- expands to fill remaining space
        shrink = 1,           -- allows shrinking below natural size
        width = "auto",       -- or explicit number in px
        height = 28,
        align = "center",     -- per-item cross-axis alignment override
    }
}))
```

### 3.2 CSS-like Grid Layout (`"grid"`)
Arranges children in a defined grid of rows and columns.

```lua
container:setLayout("grid", {
    columns = { 100, "1fr", 60 }, -- explicit px, "1fr" fractional, or "auto"
    rows = { 30, "1fr" },
    gap = 6,
    padding = 8,
})

-- Child placement:
container:add(widget, { column = 1, row = 1, colSpan = 2 })
```

### 3.3 Anchors Layout (`"anchors"`)
Pins children relative to container edges or center.

```lua
container:setLayout("anchors")
container:add(widget, {
    left = 10, right = 10,    -- stretches horizontally with 10px margins
    bottom = 10, height = 32, -- pinned to bottom
})
```

### 3.4 Box Model
Every element supports border-box geometry:
```lua
el.padding = 8               -- or { left = 8, top = 4, right = 8, bottom = 4 }
el.margin = 4                -- spacing consumed by layout engines
el.borderWidth = 1           -- outer border thickness
```

---

## 4. Complete Widget Catalog & Usage

All widgets are created with `GUI.<WidgetName>.new(props)` and added to a container via `parent:add(widget)`.

### 4.1 Buttons & Toggles
```lua
-- Standard Button:
local btn = win:add(GUI.Button.new({
    text = "Save",
    icon = "disk",           -- built-in icon name
    tooltip = "Save project (Ctrl+S)",
    h = 28,
}))
btn:on("action", function() saveProject() end)

-- Checkbox:
local cb = win:add(GUI.Checkbox.new({
    text = "Enable Shadows",
    checked = true,
}))
cb:on("change", function(ev) print("Checked:", ev.value) end)

-- Radio Buttons (grouped by parent or radioGroup name):
win:add(GUI.Radio.new({ text = "Low", group = "quality", value = "low" }))
win:add(GUI.Radio.new({ text = "High", group = "quality", value = "high", checked = true }))

-- Toggle Switch:
local sw = win:add(GUI.Toggle.new({ checked = false, text = "Fullscreen" }))
sw:on("change", function(ev) setFullscreen(ev.value) end)
```

### 4.2 Text Inputs & Code Editor
```lua
-- Single-line Text Input:
local input = win:add(GUI.TextInput.new({
    text = "",
    placeholder = "Enter username...",
    h = 28,
}))
input:on("submit", function(ev) print("User pressed Enter:", ev.value) end)

-- Numeric SpinBox:
local spin = win:add(GUI.SpinBox.new({
    value = 50, min = 0, max = 100, step = 5,
}))
spin:on("change", function(ev) print("Value:", ev.value) end)

-- Multi-line TextArea:
local area = win:add(GUI.TextArea.new({
    text = "Multiple lines\nof text...",
    wrap = true,
    h = 100,
}))

-- Code Editor (with line numbers and syntax highlighting):
local editor = win:add(GUI.CodeEditor.new({
    text = "function love.update(dt)\n    -- code here\nend",
    syntax = "lua",         -- "lua", "javascript", "json", "xml", "glsl", "bbcode"
    showLineNumbers = true,
    layoutProps = { grow = 1 },
}))
```

### 4.3 Lists, Tables & Tree Views (Virtualized for 100,000+ items)
```lua
-- Virtualized List:
local list = win:add(GUI.List.new({
    items = { "Item 1", "Item 2", "Item 3", "Item 4" },
    selected = 1,
    h = 120,
}))
list:on("select", function(ev) print("Selected index:", ev.index, ev.item) end)

-- Table / Data Grid (sortable columns):
local tbl = win:add(GUI.Table.new({
    columns = {
        { id = "name", header = "File Name", width = 160, sortable = true },
        { id = "size", header = "Size (KB)", width = 80, align = "right", sortable = true },
    },
    rows = {
        { name = "player.png", size = 128 },
        { name = "level1.lua", size = 14 },
    },
    h = 150,
}))
tbl:on("select", function(ev) print("Row selected:", ev.row.name) end)

-- Hierarchical Tree:
local tree = win:add(GUI.Tree.new({
    nodes = {
        {
            text = "Root Folder", icon = "folder", expanded = true,
            children = {
                { text = "sprite.png", icon = "image" },
                { text = "sound.wav", icon = "sound" },
            }
        }
    },
    h = 150,
}))
tree:on("select", function(ev) print("Clicked node:", ev.node.text) end)
```

### 4.4 Menus, Bars & Navigation
```lua
-- MenuBar (top of application):
local menubar = win:add(GUI.MenuBar.new({
    items = {
        {
            text = "File",
            children = {
                { text = "New", icon = "page_white", action = function() ... end },
                { text = "Open...", icon = "folder", action = function() ... end },
                { separator = true },
                { text = "Exit", action = function() love.event.quit() end },
            }
        },
        {
            text = "Edit",
            children = {
                { text = "Undo", shortcut = "Ctrl+Z", action = function() ... end },
                { text = "Redo", shortcut = "Ctrl+Y", action = function() ... end },
            }
        }
    }
}))

-- Toolbar (with action buttons, separators, spacers):
local toolbar = win:add(GUI.Toolbar.new({
    items = {
        { id = "new", icon = "page_white", tooltip = "New File" },
        { id = "save", icon = "disk", tooltip = "Save File" },
        { separator = true },
        { spacer = true }, -- pushes subsequent items to the right
        { id = "search", icon = "find", tooltip = "Find" },
    }
}))
toolbar:on("action", function(ev) print("Toolbar button:", ev.id) end)

-- StatusBar (bottom segments with messages):
local status = win:add(GUI.StatusBar.new({
    segments = {
        { id = "main", text = "Ready", grow = 1 },
        { id = "pos", text = "Ln 1, Col 1", width = 100 },
        { id = "encoding", text = "UTF-8", width = 80 },
    }
}))
status:say("Saved successfully!", 3.0) -- temporary toast message for 3 seconds

-- Tabs:
local tabs = win:add(GUI.Tabs.new({ closable = true, h = 200 }))
local tab1 = tabs:addTab("Editor", GUI.Label.new({ text = "Editor Content" }), "page_white")
local tab2 = tabs:addTab("Assets", GUI.Label.new({ text = "Assets Content" }), "folder")

-- Dropdown / ComboBox:
local dd = win:add(GUI.Dropdown.new({
    items = { "Low", "Medium", "High", "Ultra" },
    selected = 2,
}))
dd:on("select", function(ev) print("Chosen:", ev.item) end)

-- Breadcrumb navigation:
local bc = win:add(GUI.Breadcrumb.new({
    items = { { id = "home", text = "Project" }, { id = "src", text = "src" }, { id = "ui", text = "gui.lua" } }
}))
bc:on("select", function(ev) print("Navigated to:", ev.item.id) end)
```

### 4.5 Inspector / Property Grid (Unity / Godot style)
The `Inspector` widget edits arbitrary tables based on a declarative schema:

```lua
local myData = { name = "Player", speed = 120, active = true, color = { 1, 0, 0, 1 } }

local inspector = win:add(GUI.Inspector.new({
    target = myData,
    schema = {
        {
            category = "General",
            fields = {
                { key = "name", label = "Entity Name", type = "string" },
                { key = "active", label = "Is Active", type = "bool" },
            }
        },
        {
            category = "Movement",
            fields = {
                { key = "speed", label = "Speed", type = "number", min = 0, max = 500, step = 10 },
                { key = "color", label = "Tint", type = "color" },
            }
        }
    }
}))
inspector:on("change", function(ev)
    print("Field updated:", ev.key, "New value:", ev.value)
end)
```

### 4.6 Specialized Widgets
- **`ColorPicker`:** Color wheel, HSV/RGB sliders, hex input, palette swatches (`GUI.ColorPicker.show(gui, callback)` opens it as a modal dialog).
- **`FileDialog`:** Browse and select files with filters (`GUI.FileDialog.show(gui, { mode = "open", filter = { "*.png", "*.jpg" }, onSelect = fn })`).
- **`GraphEditor`:** Visual node graph (Blender/Shader Graph style) with custom draggable nodes, typed ports, and Bézier link connections.
- **`Accordion` / `Collapsible`:** Expandable and collapsible sections with smooth animation.
- **`Carousel`:** Slideshow presentation with swipe, drag, and dots.
- **Touch controls (mobile games):** `GUI.TouchControls` is a transparent overlay that anchors controls to the screen corners/safe area (`controls:place(widget, "bottomleft")`). Inside it: `GUI.Joystick` (`mode = "fixed"|"floating"`; `"change"` gives `ev.vx`, `ev.vy`, `ev.magnitude`, `ev.angle`, y grows down), `GUI.TouchButton` (`"press"`/`"release"`/`"action"`, `cooldown`), `GUI.ButtonCluster` (up to four buttons, `ev.item.id`), `GUI.TouchPad` (`"look"` deltas, `inertia`), `GUI.TouchSlider` (`returnTo` springs back) and `GUI.RadialButton` (hold, drag, release; `"select"`), `GUI.DPad` (4/8 directions, `ev.dir`/`ev.vx`/`ev.vy`), `GUI.AimButton` (drag to aim, lift to cast; `"cast"` has `vx`, `vy`, `magnitude`, `aimed`) and `GUI.SteeringWheel` (`ev.value` -1..1, springs back). `Joystick` also takes `follow = true` (dynamic stick). They follow one finger each (multi-touch) and also answer to the mouse. Their look is neutral translucent white, independent of the theme (override per instance with `style = {...}`); buttons, the joystick knob, d-pad keys, slider thumb and wheel hub take `icon`/`iconSize`/`iconColor`. See `docs/api/widgets-touch.md`.
- **`Toast`:** Floating notification popups (`gui:toast({ text = "Saved!", kind = "success" })`).
- **`Container` with Scrolling:**
  ```lua
  local scrollBox = win:add(GUI.Container.new({
      overflow = "auto", -- "auto", "scroll", "hidden", or "visible"
      layoutProps = { grow = 1 },
  }))
  scrollBox:setLayout("flex", { direction = "column", gap = 4 })
  ```

---

## 5. Declarative UI (DSL) & JSON Layouts

In addition to the imperative object API, you can define complete interfaces declaratively using Lua tables or JSON.

### 5.1 Declarative DSL (`GUI.build`)
```lua
local root, refs = gui:build({
    type = "Window",
    id = "settingsWin",
    title = "Preferences",
    w = 340, h = 260,
    layout = "VBox", -- shorthand for Flex column
    gap = 10,
    padding = 12,
    children = {
        { type = "Label", text = "Audio Volume:" },
        { type = "Slider", id = "volSlider", value = 80, min = 0, max = 100 },
        { type = "Checkbox", id = "muteCheck", text = "Mute audio" },
        {
            type = "HBox", -- shorthand for Flex row
            gap = 8,
            children = {
                { type = "Spacer" },
                { type = "Button", id = "cancelBtn", text = "Cancel" },
                { type = "Button", id = "saveBtn", text = "Save", icon = "accept" },
            }
        }
    }
})

-- Access widgets by id directly through refs:
refs.volSlider:on("change", function(ev) print("Volume:", ev.value) end)
refs.saveBtn:on("action", function() print("Saved!") end)
```

---

## 6. Event Handling & Keyboard Shortcuts

### 6.1 Registering Listeners
Use `el:on(eventType, callback)`:

```lua
-- Common events:
-- "click", "action", "change", "select", "submit", "mousedown", "mouseup", "mousemove"
-- "mouseenter", "mouseleave", "focus", "blur", "keydown", "keyup"

button:on("action", function(ev) ... end)
slider:on("change", function(ev) print(ev.value) end)
input:on("keydown", function(ev)
    if ev.key == "return" then
        ev:stopPropagation() -- prevents bubbling
    end
end)
```

### 6.2 Keyboard Shortcuts
Bind global or window-scoped keyboard shortcuts:

```lua
-- Global shortcut:
gui.keyboard:bind("ctrl+s", function()
    saveDocument()
    return true -- consumed
end)

-- Window-scoped shortcut (only triggers when window has focus):
gui.keyboard:bind("delete", function()
    deleteSelection()
end, { scope = myWindow })
```

---

## 7. Theming, Styles & Icons

### 7.1 Switching Themes
```lua
gui:setTheme("dark")     -- default modern dark theme
gui:setTheme("light")    -- clean light theme
gui:setTheme("win98")    -- authentic retro Windows 98 aesthetic with code painters
gui:setTheme("moon")     -- high-contrast indigo theme
```

### 7.2 Customizing Element Styles
Override style properties directly on any widget instance:

```lua
myButton.style = {
    bg = { 0.15, 0.5, 0.8 },        -- background color {r, g, b, a}
    color = { 1, 1, 1 },            -- text/foreground color
    borderRadius = 6,               -- corner radius
    borderWidth = 1,
    borderColor = { 0.3, 0.7, 1.0 },
    hover = {
        bg = { 0.2, 0.6, 0.95 },
    },
    pressed = {
        bg = { 0.1, 0.4, 0.7 },
    }
}
```

### 7.3 Using Icons
Over 4,000 icons from the FatCow and Pixel Food atlases are built-in, plus the Kenney flat icons (`flat-icons-large:` 96 px and `flat-icons:` 48 px, 42 icons each, made for touch controls and game UI: `fire`, `sword`, `crosshair`, `steering_wheel`, `button_a`, ...):
```lua
GUI.Button.new({ text = "Download", icon = "disk" })
GUI.Button.new({ text = "Food Item", icon = "food:apple" })
GUI.TouchButton.new({ icon = "flat-icons-large:fire" })   -- a bare name that FatCow also has finds FatCow first
```
Pass `icon = "<name>"` to buttons, tabs, tree nodes, list items, menus, and window title bars.

---

## 8. Concrete Architecture Example: Pro IDE / Editor Layout

Here is a ready-to-copy blueprint for creating a full professional application workspace with a menu bar, tool bar, left tree dock, center code editor, right inspector dock, and bottom status bar:

```lua
local GUI = require("love-gui")
local gui

function love.load()
    love.keyboard.setKeyRepeat(true)
    gui = GUI.new({ theme = "dark" })
    local mgr = gui:getWindowManager()
    mgr:setDocking(true)

    -- Top Container for MenuBar & Toolbar
    local topPanel = gui:add(GUI.Container.new({ x = 0, y = 0, h = 60 }))
    topPanel:setLayout("anchors")
    topPanel.layoutProps = { left = 0, right = 0, top = 0, height = 60 }

    local menubar = topPanel:add(GUI.MenuBar.new({
        items = {
            { text = "File", children = { { text = "Save", shortcut = "Ctrl+S" } } },
            { text = "Help", children = { { text = "About" } } },
        }
    }))
    local toolbar = topPanel:add(GUI.Toolbar.new({
        y = 26,
        items = {
            { id = "play", icon = "control_play", tooltip = "Run (F5)" },
            { id = "stop", icon = "control_stop", tooltip = "Stop" },
            { separator = true },
            { id = "save", icon = "disk", tooltip = "Save All" },
        }
    }))

    -- Docked Windows
    local hierarchy = gui:createWindow({
        title = "Files", dock = "left", dockRatio = 0.22,
    })
    hierarchy:setLayout("flex", { direction = "column" })
    hierarchy:add(GUI.Tree.new({
        layoutProps = { grow = 1 },
        nodes = { { text = "main.lua", icon = "page_white_code" } }
    }))

    local editorWin = gui:createWindow({
        title = "main.lua", dock = "center",
    })
    editorWin:setLayout("flex", { direction = "column" })
    editorWin:add(GUI.CodeEditor.new({
        text = "print('Hello World!')",
        syntax = "lua",
        layoutProps = { grow = 1 },
    }))

    local inspectorWin = gui:createWindow({
        title = "Inspector", dock = "right", dockRatio = 0.28,
    })
    inspectorWin:setLayout("flex", { direction = "column" })
    inspectorWin:add(GUI.Inspector.new({
        layoutProps = { grow = 1 },
        target = { title = "My Project", version = "1.0.0" },
        schema = {
            { category = "Metadata", fields = { { key = "title", type = "string" }, { key = "version", type = "string" } } }
        }
    }))

    -- Bottom Status Bar
    local status = gui:add(GUI.StatusBar.new({
        segments = {
            { id = "status", text = "Ready", grow = 1 },
            { id = "fps", text = "60 FPS", width = 80 },
        }
    }))
    status.layoutProps = { left = 0, right = 0, bottom = 0, height = 24 }
end

function love.update(dt) gui:update(dt) end
function love.draw() gui:draw() end
```

Use this guide as your instant cheatsheet when building any UI with `love-gui`!
