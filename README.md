# love-gui

A zero-dependency GUI library for **LÖVE2D** (Lua/LuaJIT) featuring draggable and resizable windows, 30+ widgets, Flex/Grid/Anchor layouts, themes, animations, gamepad navigation, and touch/mobile support.

## Requirements

- **LÖVE 12.0** (LuaJIT)
- No external dependencies

## Quick Start

Copy the `love-gui/` folder into your project and set up the GUI in `main.lua`:

```lua
local GUI = require("love-gui")
local gui

function love.load()
    love.keyboard.setKeyRepeat(true)
    gui = GUI.new({ theme = "dark" })

    local win = gui:createWindow({ title = "Hello", x = 40, y = 40, w = 280, h = 140 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 8 })
    win:add(GUI.Label.new({ text = "First window!", layoutProps = { height = "auto" } }))

    local ok = win:add(GUI.Button.new({ text = "OK", h = 28 }))
    ok:on("action", function() print("clicked") end)
end

function love.update(dt) gui:update(dt) end
function love.draw()
    love.graphics.clear(gui.theme:color("window"))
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

## Running

From the repository root:

```sh
love .                  # Widget gallery (F12 toggles debug mode)
love . tutorial <name>  # Run a tutorial example (omit <name> to list)
love . editor           # Text editor example
love . picker           # Color picker example
love . shader           # Node-based shader editor example
love . builder          # Visual UI builder example
love . --test           # Run automated test suite
love . --bench          # Run performance benchmarks
```

> On Windows, use `lovec.exe` to see terminal output for tests and benchmarks.

## Documentation

- [Getting Started](love-gui/docs/guides/getting-started.md)
- [Tutorial](love-gui/docs/tutorial.md)
- [Documentation Portal](love-gui/docs/README.md)
- [API Reference](love-gui/docs/api/index.md)

## License

See [LICENSE](love-gui/LICENSE) for details.
