# Getting Started with love-gui

This guide covers installing `love-gui`, understanding requirements, and setting up your first project.

---

## Requirements

- **LÖVE 12.0** or newer (uses LuaJIT bundled with LÖVE).
- Zero external C/native library dependencies.
- Runs on Windows, macOS, Linux, Android, and iOS.

---

## Installation

`love-gui` is distributed as a self-contained folder. Copy the `love-gui/` folder directly into your project root or library subfolder:

```text
my-game/
├── conf.lua
├── main.lua
└── love-gui/           <- place folder here
```

If you place it in a subdirectory (e.g. `libs/love-gui`), simply require the dotted path:
```lua
local GUI = require("libs.love-gui")
```

---

## Minimal Project Setup

### 1. Configure Window in `conf.lua`

Enable resizable windows and set your application title:

```lua
function love.conf(t)
    t.version = "12.0"
    t.window.title = "My love-gui App"
    t.window.resizable = true
    t.window.width = 1024
    t.window.height = 768
end
```

### 2. Integration: The Two Approaches

There are two primary ways to integrate `love-gui` into your `main.lua`:

#### Option A: Quick Setup with `gui:attach()` (Recommended for Tools & Apps)

`gui:attach()` automatically connects all LÖVE callbacks (`update`, `draw`, `resize`, mouse, keyboard, touch, and gamepad):

```lua
local GUI = require("love-gui")
local gui

function love.load()
    love.keyboard.setKeyRepeat(true)
    gui = GUI.new({ theme = "dark" })

    -- Automatically hooks love.update, love.draw, love.mousepressed, etc.
    gui:attach({
        clear = true,       -- Clears screen with the theme's background color
        debugKey = "f12",   -- Press F12 to toggle the UI debug inspector overlay
    })

    -- Create your first window:
    local win = gui:createWindow({
        title = "Welcome",
        x = 60, y = 60, w = 320, h = 180
    })
    win:setLayout("flex", { direction = "column", gap = 10, padding = 14 })

    win:add(GUI.Label.new({ text = "Hello from love-gui!", layoutProps = { height = "auto" } }))
    
    local btn = win:add(GUI.Button.new({ text = "Click Me", icon = "accept", h = 32 }))
    btn:on("action", function()
        GUI.Dialog.alert(gui, { title = "Hello", message = "You clicked the button!" })
    end)
end
```

#### Option B: Manual Event Forwarding (Recommended for Games)

If your game has its own world, camera, and gameplay input handling, forward events manually. Mouse and keyboard functions return `true` if the GUI consumed the event, allowing your game to ignore clicks that hit UI elements:

```lua
local GUI = require("love-gui")
local gui

function love.load()
    love.keyboard.setKeyRepeat(true)
    gui = GUI.new({ theme = "dark" })

    local win = gui:createWindow({ title = "Game HUD", x = 20, y = 20, w = 240, h = 120 })
    win:setLayout("flex", { direction = "column", padding = 10, gap = 6 })
    win:add(GUI.Label.new({ text = "Score: 100", layoutProps = { height = "auto" } }))
end

function love.update(dt)
    gui:update(dt)
    -- update your game state here...
end

function love.draw()
    -- 1. Draw your game world
    love.graphics.clear(0.1, 0.1, 0.12)
    -- drawGameEntities()

    -- 2. Draw GUI on top
    gui:draw()
end

function love.resize(w, h) gui:resize(w, h) end

function love.mousemoved(x, y, dx, dy, istouch)
    gui:mousemoved(x, y, dx, dy, istouch)
end

function love.mousepressed(x, y, button, istouch, presses)
    -- If GUI consumed the click, don't shoot in the game:
    if gui:mousepressed(x, y, button, istouch, presses) then return end
    -- handleGameClick(x, y, button)
end

function love.mousereleased(x, y, button, istouch, presses)
    gui:mousereleased(x, y, button, istouch, presses)
end

function love.wheelmoved(dx, dy)
    gui:wheelmoved(dx, dy)
end

function love.keypressed(key, scancode, isrepeat)
    if gui:keypressed(key, scancode, isrepeat) then return end
    -- handleGameKey(key)
end

function love.keyreleased(key, scancode)
    gui:keyreleased(key, scancode)
end

function love.textinput(text)
    gui:textinput(text)
end
```

---

## Key Development Tips

1. **Always enable `love.keyboard.setKeyRepeat(true)`**: Without this in `love.load()`, Backspace, Delete, and arrow keys will not repeat when held down in text fields.
2. **Auto Sizing**: When placing a `GUI.Label` inside a Flex layout, always specify `layoutProps = { height = "auto" }` so the label automatically measures its font text height.
3. **Debug Mode**: Press `F12` (or call `gui:setDebug(true)`) to inspect bounding boxes, hit testing, dirty regions, and draw stats in real time.

