# Getting started

A short guide to put the library in a LÖVE project and see the first window. To learn to build
applications, follow the [tutorial](tutorial.md) afterwards.

## Requirements

- **LÖVE 12.0** (the library uses LuaJIT, which already comes with LÖVE). There are no other dependencies.
- It works on any operating system supported by LÖVE.

## Installation

The library is just a folder. Copy `love-gui/` into your project:

```text
my-app/
├── conf.lua
├── main.lua
└── love-gui/        <- the library
```

There is no installer or `rockspec`. To update, replace the folder.

**Another name or location.** The folder may have any name and be in any subfolder; only the `require`
changes (use the dotted path). For example, in `libs/ui/`:

```lua
local GUI = require("libs.ui")
```

(This repository's examples use `require("love-gui")`.)

## Minimal project

`conf.lua`:

```lua
function love.conf(t)
    t.version = "12.0"
    t.window.title = "My app"
    t.window.resizable = true
end
```

`main.lua`:

```lua
local GUI = require("love-gui")
local gui

function love.load()
    love.keyboard.setKeyRepeat(true)   -- Backspace and arrows repeat in text fields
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

function love.mousemoved(x, y, dx, dy, istouch) gui:mousemoved(x, y, dx, dy, istouch) end
function love.mousepressed(x, y, button, istouch, presses) gui:mousepressed(x, y, button, istouch, presses) end
function love.mousereleased(x, y, button, istouch, presses) gui:mousereleased(x, y, button, istouch, presses) end
function love.wheelmoved(dx, dy) gui:wheelmoved(dx, dy) end
function love.keypressed(key, scancode, isrepeat) gui:keypressed(key, scancode, isrepeat) end
function love.keyreleased(key, scancode) gui:keyreleased(key, scancode) end
function love.textinput(text) gui:textinput(text) end
```

Run with `love .` inside the project folder. The window can be dragged by the title bar, resized by
the edges and minimized, maximized or closed.

The last callbacks only forward LÖVE's input to the GUI. The mouse ones return `true` when the GUI was
under the cursor; use that to make your game ignore the click.

### Less boilerplate: `gui:attach`

Instead of writing all those callbacks, hook the context into LÖVE once:

```lua
gui = GUI.new({ theme = "dark" })
gui:attach({ clear = true, debugKey = "f12" })
```

`attach` wraps `love.update`, `love.draw`, `love.resize` and the mouse, wheel, keyboard and text
callbacks, **chaining** any you already defined: the GUI runs first, then yours (press/key/wheel/text
callbacks of yours are skipped when the GUI consumed the event). `draw` runs yours first and the GUI on top.
Options: `clear` (`true` or a theme color token), `debugKey`, `onResize(w, h)` and `target` (table to hook
instead of `love`). `gui:detach()` restores the previous callbacks.

### Installing the library outside the project

The library may live somewhere `require` finds, e.g. `<love dir>/lua/love-gui` next to `love.exe`. LÖVE's
virtual filesystem does not see that folder, so `require("love-gui")` mounts it automatically (LÖVE 12,
`love.filesystem.mountFullPath`); this is what lets themes, fonts and art load from there.

## Seeing this repository's examples

At the repository root (where `main.lua` and `conf.lua` are):

| Command | What it opens |
|---|---|
| `love .` | Gallery with all the widgets, pages by category and a theme picker |
| `love . tutorial` | Lists the tutorial examples |
| `love . tutorial counter` | One tutorial example (change the name) |
| `love . editor` | Full text editor (menus, find/replace, open/save) |
| `love . picker` | Color picker with custom widgets |
| `love . shader` | Node-based shader editor |
| `love . --test` | Test suite (exit code 0 if everything passes) |
| `love . --bench` | Benchmark of layout, update, hit-test and drawing |

In the gallery, **F12** turns on debug mode. On Windows, use `lovec.exe` instead of `love.exe` to see the
terminal output (tests and benchmark).

## Distributing your application

A LÖVE application is a `.love` file, a ZIP with `main.lua` at the root of the zip (not inside a
folder). Compress the project's contents, including the library folder:

```text
my-app.love
├── conf.lua
├── main.lua
└── love-gui/
```

Run it with `love my-app.love`. To create executables, see LÖVE's distribution guide
(<https://love2d.org/wiki/Game_Distribution>). The library reads its own fonts, icons and images with
`love.filesystem`, so it works inside the `.love` with no adjustments.

You can **leave out of the package** whatever you do not use: `love-gui/testing/` (tests and benchmark),
`love-gui/examples/`, `love-gui/docs/` and the theme packages your app does not use (`win98css/`,
`sproutlands/`, `cs2d/`). Keep `themes/classic.lua`, the base of the other themes. A removed theme simply
stops showing up in `GUI.Theme.list()`.

## License and credits

The code is MIT (`LICENSE`). The fonts, icons and `third-party/` files have their own credits and
licenses, listed in `CREDITS.md`. Keep that file when distributing. The `sproutlands` theme package uses art
that **is not redistributed with the library** (the author's license); without the files, the theme simply
does not show up in the list.

## Version

`GUI._VERSION` reports the version (`0.0.1`). The project follows SemVer, but while it is `0.x` the public
API may change between versions: check `CHANGELOG.md` when updating.

## Next steps

- [Tutorial](tutorial.md): from the counter to the calculator, the notepad and a custom widget.
- [Widgets](widgets.md), [Layouts](layouts.md), [Events](events.md), [Themes](themes.md).
- [Frequently asked questions](faq.md).
