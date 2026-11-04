# love-gui

A GUI library for LÖVE2D (Lua/LuaJIT): draggable and resizable windows, more than 30 widgets (buttons, text fields, lists, tables, trees, tabs, menus, a code editor…), Flex/Grid/anchor layouts, themes, animations, gamepad spatial navigation, and touch/mobile support with inertial scroll and gestures, with no external dependencies.

Status: **1.0.2**, stable production release. All features are fully implemented, benchmarked, and covered by automated test suites (`love . --test`). Guidelines for AI agents working in this repository are available in `AGENTS.md` at the repository root; historical logs are archived in `archive/AGENTS.md`.

**Where to start:** [getting started](docs/guides/getting-started.md) → [tutorial](docs/tutorial.md) (11 ready programs) → [documentation portal](docs/README.md) → [API Reference](docs/api/index.md).

## Requirements

- LÖVE 12.0 (LuaJIT). No external dependencies.

## Usage

Copy the `love-gui/` folder into your project and create the GUI in `love.load`. This is the minimum for a
working window (the tutorial explains each part):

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

Custom widgets derive from `GUI.Widget:extend()` (or `GUI.Element:extend()`) and implement `drawSelf`, `updateSelf`, `layoutSelf`, `handleEvent` and/or `onDestroy` (chapter 13 of the tutorial).

## Running

At the repository root (where `main.lua` and `conf.lua` are):

```
love .                      # widget gallery (F12 turns on debug mode, docs/testing.md)
love . tutorial <name>      # tutorial examples (examples/tutorial/); with no name, lists the available ones
love . editor               # text editor (examples/apps/text_editor.lua)
love . picker               # color picker (examples/apps/color_picker.lua)
love . shader               # node-based shader editor (examples/apps/shader_editor.lua)
love . builder              # visual UI editor with an element inspector (examples/apps/ui_builder.lua)
love . --test               # tests (exits with code 0 if everything passes)
love . --bench              # layout/update/hit-test/draw benchmark (docs/performance.md)
```

On Windows, use `lovec.exe` to see the tests' output in the terminal.

## Structure

- `gui.lua`, `init.lua` — entry point (`GUI.new`, exported widgets and layouts; `require("love-gui")`).
- `core/` — `element.lua` (tree), `context.lua` (root and life cycle), `events.lua`, `input.lua`, `focus.lua`, `spatial.lua` (spatial index).
- `render/` — `renderer.lua` (primitives, clipping, graphics state), `text.lua` (fonts and measurement), `theme.lua`/`style.lua` (themes and styles), `ninepatch.lua`, `animation.lua`, `icons.lua`, `debug.lua`, `stats.lua`, `markup.lua`.
- `layout/` — engines `absolute`, `anchors`, `flex`, `grid` (`docs/guides/layouts.md`).
- `widgets/` — all the widgets (catalog in `docs/api/index.md`); `window/` — `WindowManager`, `Window`, title bar, buttons and grips.
- `accessibility/` — shortcuts, Tab navigation, gamepad and touch (`docs/guides/keyboard-gamepad-touch.md`).
- `themes/` — `classic`, `dark`, `light`, `win98/`, `template/`, `moon/` (and optional packages with sprites; a local `cs2d/` stays out of git); see `CREDITS.md` and `docs/guides/theming-and-styling.md`.
- `assets/` — fonts and icons (`fatcow`, `food`, `flat-icons`, `flat-icons-large`); `third-party/` — `input.lua` (InputField) and `bump.lua`; `meta/` — types for the editor.
- `examples/` — `showcase.lua` (gallery), `tutorial/` (the tutorial's 11 programs) and `apps/` (text editor, color picker, shader editor, UI builder).
- `testing/` — runner, assertions, `benchmark.lua` and the suites (list in `testing/init.lua`).
- `docs/` — documentation wiki (portal in [docs/README.md](docs/README.md)): [Guides](docs/guides/getting-started.md), [Tutorial](docs/tutorial.md), [API Reference](docs/api/index.md).

## Input and events

Forward LÖVE's callbacks to `gui` (`mousemoved`, `mousepressed`, `mousereleased`, `wheelmoved`, `keypressed`, `keyreleased`, `textinput`; see `main.lua`). The mouse ones return `true` if there was a GUI element under the cursor.

```lua
local b = GUI.Element.new({ x = 10, y = 10, w = 100, h = 40, focusable = true })
b:on("click", function(ev) print("clicked at", ev.lx, ev.ly) end)
b:on("keydown", function(ev) if ev.key == "return" then ev:stopPropagation() end end)
gui:add(b)
```

Events: `mousedown mouseup mousemove click contextmenu wheel mouseenter mouseleave keydown keyup textinput focus blur`. Element properties: `enabled`, `focusable`, `hittable`, `clipChildren`, `contextMenu`. Mouse capture: `el:captureMouse()` / `el:releaseMouse()`. Details in `docs/guides/events-and-input.md`.

## Drawing

`drawSelf(r, gx, gy)` receives the `Renderer` and the global position:

```lua
local Panel = GUI.Element:extend()
function Panel:drawSelf(r, x, y)
    r:rect(x, y, self.w, self.h, { 0.15, 0.15, 0.18 }, 4)
    r:border(x, y, self.w, self.h, { 0.4, 0.4, 0.5 })
    r:printIn("Title", x + 8, y, self.w - 16, 28, "left", { 1, 1, 1 }, r:getFont(14))
end
```

`clipChildren = true` clips the children to the element's bounds (nested). The GUI draws in global coordinates and does not use `love.graphics.translate/scale/rotate`. See `docs/guides/architecture-lifecycle.md` and `third-party/` (InputField and bump).

## API reference

A summary of the public API (version `1.0.2`). Full documentation is available in the [API Reference](docs/api/index.md). Common conventions:

- Constructors: `GUI.Widget.new({ ...props })` or, equivalently, `GUI.Widget({ ...props })`, with a table of properties. `x, y` are local to the parent and `w, h` is the outer box (border included).
- Setters (`setText`, `setValue`, ...) invalidate the layout when they need to. Value ones accept `silent = true` so as not to fire the event.
- Changes fire semantic events (`change`, `action`, `select`, ...), registered with `el:on(type, fn)` (`docs/guides/events-and-input.md`).

### The `GUI` module

| Member | Description |
|---|---|
| `GUI.new(opts)` | Creates a context. `opts`: `theme` (name, definition or `Theme`; default `"dark"`), `width`, `height` (default: the LÖVE window), `renderer` |
| `GUI._VERSION` | Library version |
| `GUI.registerTheme(name, def)` | Registers a theme for `GUI.new({ theme = name })` and `gui:setTheme(name)` |
| `GUI.Theme.list()`, `GUI.Theme.find(name)` | Names of available themes; `find` explains which files an incomplete package lacks |
| `GUI.layout.Absolute/Anchors/Flex/Grid` | Layout engines |
| `GUI.Element`, `GUI.Widget` | Bases for custom widgets (`Element:extend()`) |
| `GUI.Keyboard`, `GUI.Navigation` | Shortcuts and Tab navigation |
| `GUI.Animation`, `GUI.Icons`, `GUI.Style`, `GUI.NinePatch`, `GUI.Debug`, `GUI.Syntax` | Animations (`Animation.easings`), icons by name, styles, 9-patch, debugging and syntax highlighting |
| `GUI.DSL`, `GUI.JSON`, `GUI.build`, `GUI.loadLayout`, `GUI.fromJSON`, `GUI.registerComponent` | Declarative UI builder, layout loader (`.lua` / `.json`), JSON/JSONC codec and reusable components |

### Context (`gui = GUI.new(...)`)

| Member | Description |
|---|---|
| `gui:update(dt)`, `gui:draw()` | Cycle: input → update → animations → layout → draw |
| `gui:resize(w, h)` | Resizes the root (call it in `love.resize`) |
| `gui:setScale(scale)`, `gui:getScale()` | Global UI scaling factor (scales inputs, scissors and drawing) |
| `gui:mousemoved`, `mousepressed`, `mousereleased`, `wheelmoved`, `keypressed`, `keyreleased`, `textinput` | Forward LÖVE's callbacks (same arguments). They return `true` if the GUI consumed the event |
| `gui:add(el, index?)` | Appends an element to the root |
| `gui:build(spec, opts?)`, `gui:loadLayout(path, opts?)`, `gui:fromJSON(str, opts?)` | Declarative UI builder and layout loader (returns `root, refs`; see `docs/layouts.md`) |
| `gui:getById(id)`, `gui:query(sel)`, `gui:queryAll(sel)`, `gui:getValues()`, `gui:setValues(vals)` | Tree queries and form/state value helpers |
| `gui:createWindow(props)`, `gui:getWindowManager()` | Windows (see below) |
| `gui:setTheme(theme)` | Switches the theme of the whole tree |
| `gui:animate(target, props, opts)` | Animates numeric fields and colors of an element (`opts`: `duration`, `delay`, `easing`, `onComplete`) |
| `gui:hitTest(x, y)` | Element under a global point |
| `gui:setDebug(true \| options)`, `gui:isDebug()` | Debug overlay |
| `gui:getRenderer()` | The renderer in use (for custom widgets) |
| `gui:destroy()` | Destroys the tree |
| `gui.root`, `gui.theme`, `gui.keyboard`, `gui.focus` | Tree root, current theme, shortcuts and focus |

### Element (base of all widgets)

**Constructor properties:** `x y w h`, `name`, `visible`, `enabled`, `focusable`, `hittable`, `clipChildren`, `opacity`, `padding` / `borderWidth` / `margin` (number or `{ left, top, right, bottom }`), `style`, `styleName`, `layoutProps`, `layoutIgnore`, `focusScope`, `tabStop`, `focusRing`, `contextMenu`.

| Group | Methods |
|---|---|
| Tree | `add(child, index?)`, `remove(child)`, `removeFromParent()`, `destroy()`, `bringToFront()`, `sendToBack()`, `indexOf(child)`, `isDescendantOf(el)`, `getRoot()`, `getContext()`, `isDestroyed()` |
| State | `setVisible(v)`, `isShown()`, `setEnabled(v)`, `isEnabled()` |
| Geometry | `setPosition(x, y)`, `setSize(w, h)`, `getGlobalPosition()`, `getGlobalBounds()`, `toLocal(gx, gy)`, `containsGlobalPoint(gx, gy)`, `getInsets()`, `getContentRect()`, `getGlobalContentRect()`, `getClipRect()` |
| Box | `setPadding`, `setBorderWidth`, `setMargin` |
| Events | `on(type, fn)` (returns `fn`), `off(type, fn)`, `setContextMenu(menu)` |
| Focus and mouse | `focus()`, `blur()`, `isFocused()`, `captureMouse()`, `releaseMouse()` |
| Layout | `setLayout("flex" \| "grid" \| "anchors" \| "absolute" \| engine, opts)` (shortcuts `flex`, `grid`, `anchors`, `absolute`), `setLayoutProps(props)`, `getPreferredSize()`, `invalidateLayout()` |
| Style and animation | `getStyle(prop, fallback)`, `animate(props, opts)` |

**Hooks for subclasses:** `updateSelf(dt)`, `drawSelf(r, x, y)`, `drawOver`, `layoutSelf`, `measureSelf`, `handleEvent(ev)`, `getContextMenu(x, y)`, `onDestroy`, `onThemeChanged`.

### Layout

`container:setLayout("flex", opts)` on the parent and `layoutProps = { ... }` on the child (`docs/layouts.md`).

| Engine | Container options | Child's `layoutProps` |
|---|---|---|
| `flex` | `direction` (`row`/`column`), `gap`, `padding`, `justify`, `align`, `wrap`, `crossGap`, `alignContent` | `grow`, `shrink`, `alignSelf` |
| `grid` | `columns`, `rows` (px, `"auto"`, `"1fr"`), `gap`, `colGap`, `rowGap`, `padding` | `col`, `row`, `colSpan`, `rowSpan`, `halign`, `valign` |
| `anchors` | — | `anchors = { left, top, right, bottom }` (px) |
| `absolute` | — | uses the child's `x`, `y`, `w`, `h` |

Common to all: `width` and `height` (number or `"auto"`), `minW`, `maxW`, `minH`, `maxH`, `margin`.

### Widgets

Main properties (besides `Element`'s), methods and events of each widget.

| Widget | Properties | Methods | Events |
|---|---|---|---|
| `Container` | `transparent`, `overflow`, `overflowX`, `overflowY` (`visible`, `hidden`, `auto`, `scroll`) | `setOverflow`, `scrollTo`, `scrollBy`, `scrollIntoView`, `getScrollRange` | `scroll` |
| `Label` | `text`, `align`, `wrap`, `markup`, `icon`, `iconSize` | `setText`, `setIcon`, `setMarkup` | — |
| `Badge` | `text`, `count`, `maxCount`, `kind`, `variant`, `dot`, `pill`, `closable`, `icon` | `setText`, `setCount`, `setKind`, `setVariant` | `close`, `action` |
| `Separator` | `vertical`, `thickness` | — | — |
| `Button` | `text`, `align`, `icon`, `iconPosition`, `iconSize` | `setText`, `setIcon` | `action` |
| `ImageButton` | `image`, `quad`, `images`, `quads`, `tints`, `tint`, `toggle`, `checked`, `text`, `textPosition`, `transparent`, `padding` | `setImage`, `setQuad`, `setChecked(v, silent)`, `toggleState`, `setText` | `action` (`ev.checked`), `change` (`ev.value`) |
| `Checkbox`, `Radio`, `Toggle` | `text`, `icon`, `checked`; `Radio`: `group` | `setChecked(v, silent)`, `toggle`, `setText`, `setIcon` | `change` (`ev.value`) |
| `Slider` | `value`, `min`, `max`, `step` | `setValue(v, silent)`, `getFraction` | `change` |
| `ProgressBar` | `value`, `min`, `max`, `lerp` | `setValue`, `setLerp`, `getFraction` | — |
| `Image` | `image`, `path`, `filter`, `region`, `fit`, `align`, `tint`, `shader`, `uniforms` | `setShader` | — |
| `Tooltip` | `text`, `delay`, `target` | — | — |
| `Toast` | — | `GUI.Toast.show(gui, text, { kind, duration, position, maxWidth })`, `dismiss` | `dismiss` |
| `TextInput` | `text`, `placeholder`, `readOnly`, `password`, `maxLength`, `filter` | `getText`, `setText(t, silent)`, `selectAll`, `getSelectedText`, `insert`, `cut`, `copy`, `paste`, `deleteSelection`, `undo`, `redo`, `canUndo`, `canRedo`, `setReadOnly`, `setPlaceholder` | `change`, `submit` |
| `TextArea`, `CodeEditor` | like `TextInput`; `CodeEditor`: `language`, `lexer`, `showLineNumbers`, `tabSize`, `autoIndent` | like `TextInput` | `change` |
| `SpinBox` | `value`, `min`, `max`, `step`, `decimals` | `getValue`, `setValue(v, silent)`, `setRange` | `change` |
| `Dropdown`, `ComboBox` | `options` (`string` or `{ text, value, enabled, icon }`), `selected`, `placeholder`, `maxHeight` | `setOptions`, `setSelected(i, silent)`, `getSelected`, `getValue`, `open`, `close` | `change`; `ComboBox` also `select`, `submit` |
| `List` | `items`, `multiple`, `rowHeight`, `getText`, `renderItem` | `setItems`, `addItem`, `removeItem`, `getItem`, `getSelectedItem` | `change`, `activate` |
| `Tree` | `nodes` (`{ text, children, icon }`), `indent` | `setNodes`, `selectNode`, `getSelectedNode`, `setExpanded`, `toggle` | `change`, `toggle`, `activate` |
| `Table` | `columns`, `rows`, `headerHeight`, `resizableColumns` | `setRows`, `addRow`, `removeRow`, `setColumns`, `getRow`, `getSelectedRow`, `setResizableColumns` | `change`, `sort`, `activate`, `columnresize` |
| `ListView` | `gap`, `padding` (scrollable container of any widgets) | `add` (inherited) | `scroll` |
| `Tabs` | `tabHeight`, `closable` | `addTab(title, content, index?, icon?)`, `removeTab`, `select`, `getSelected`, `getContent`, `setTitle`, `setTabIcon`, `setTabEnabled`, `closeTab` | `change`, `tabclose` |
| `Menu` | `items` (`{ text, shortcut, action, separator, enabled, checked, items }`), `minWidth`, `maxHeight` | `GUI.Menu.show(gui, items, x, y)`, `close` | `select`, `close` |
| `RadialMenu` | `items`, `innerRadius`, `outerRadius`, `startAngle`, `sweep`, `sliceGap`, `centerText`, `centerAction`, `closeOnSelect` | `GUI.RadialMenu.show(gui, items, x, y, props)`, `popup(gui, x, y)`, `close`, `selectItem(i)`, `getSlice(i)` | `select`, `change`, `close` |
| `MenuBar` | `menus` | `setMenus`, `openByMnemonic(key)`, `isOpen`, `close` | `open`, `close` |
| `Accordion` | `multiple`, `collapsible`, `duration`, `gap` | `addSection(title, content, opts?)`, `setOpen(i, open, animated?)`, `toggle`, `expandAll`, `collapseAll`, `removeSection` | `toggle` |
| `Toolbar` | `items`, `overflow`, `itemHeight` | `addItem`, `removeItem`, `setItems`, `getItem`, `setChecked`, `setItemEnabled` | `action`, `change` |
| `StatusBar` | `segments` | `setText`, `say(text, seconds)`, `setSegment`, `addSegment`, `getSegment` | `action` |
| `ColorPicker` | `color`, `alpha`, `fields`, `showOld`, `palette` | `setColor`, `getColor`, `getHex`, `GUI.ColorPicker.show(gui, opts)` | `change` |
| `Inspector` | `target`, `schema`, `labelWidth`, `rowHeight`, `searchable`, `title` | `setTarget`, `setSchema`, `refresh`, `getValue`, `setValue`, `resetProperty`, `setFilter` | `beginedit`, `change`, `endedit`, `invalid`, `toggle` |
| `Carousel` | `autoplay`, `interval`, `loop`, `pauseOnHover`, `indicators`, `arrows` | `select(i, animated?)`, `next`, `prev`, `pause` | `change` |
| `LogView` | `maxLines`, `autoScroll`, `showTime` | — | `log` |
| `Console` | like `LogView`, plus `prompt`, `maxHistory`, `echo` | `register(name, fn, help)`, `GUI.Console.window(gui, props)` | `command` |
| `Canvas` | `onDraw`, `onUpdate`, `useCanvas`, `clearColor`, `checkerboard`, `zoomable`, `pannable`, `zoom`, `panX`, `panY` | `toWorld`, `worldToLocal`, `globalToWorld`, `worldToGlobal`, `setZoom`, `setPan`, `centerOn`, `resetView`, `redraw` | `canvasdown`, `canvasup`, `canvasmove`, `canvaswheel`, `canvaszoom`, `canvaspan` |
| `GraphEditor` | `gridSize`, `snap`, `minZoom`, `maxZoom`, `allowCycles`, `readOnly`, `types`, `compatible` | nodes and links as data (`docs/widgets.md`) | `connect`, `disconnect`, `select`, `nodeadd`, `nodemove`, `noderemove`, `linkrelease` |
| `GUI.Dialog.confirm / alert / prompt / show(gui, opts)` | `title`, `message`, `confirmText`, `cancelText`, `danger`, `validate`, `buttons`, `onConfirm`, `onCancel`, `onSubmit`, `onResult` | returns the dialog's `Window` | `result` (on the window) |
| `GUI.FileDialog.show(gui, opts)` | `mode` (`open`, `save`, `directory`), `title`, `dir`, `name`, `filters`, `fs`, `confirmOverwrite`, `showHidden`, `rich` (icons, sizes, icon buttons; default `false`), `onSelect(path)`, `onCancel()` | returns the dialog's `Window` | — |

`List`, `Tree` and `Table` inherit from `RowView` (fixed-height, virtualized rows) and share `select(i)`, `selectAll`, `clearSelection`, `getSelectedIndex`, `getSelectedIndices`, `setScroll`.

### Windows

`gui:createWindow(props)` returns a `GUI.Window`. Properties: `title`, `icon`, `x y w h`, `minW minH maxW maxH`, `resizable`, `closable`, `minimizable`, `maximizable`, `modal`, `alwaysOnTop`, `workspace`, `allWorkspaces`. Use `win:add(widget)` (goes to the content area) and `win:setLayout(...)`.

| Method | Description |
|---|---|
| `setTitle(t)`, `setIcon(i)` | Title bar |
| `setState("normal" \| "maximized" \| "minimized")`, `maximize()`, `minimize()`, `restore()`, `toggleMaximize()`, `toggleMinimize()` | State |
| `setModal(on)`, `isModal()` | Modal (a veil that blocks the windows behind) |
| `setAlwaysOnTop(on)`, `isAlwaysOnTop()` | Always on top of normal floating windows |
| `setWorkspace(ws)`, `getWorkspace()` | Sets or gets the state ID the window belongs to (inherited from `Element`) |
| `setAllWorkspaces(on)`, `isAllWorkspaces()` | Appears in every state regardless of the active one |
| `isInCurrentWorkspace()` | Returns `true` if the window belongs to the active state |
| `close()` | Closes; the `close` event is cancelable with `ev:preventDefault()` |

Window events: `close`, `statechange` (`ev.state`), `outsideclick` (modal). The `WindowManager` (`gui:getWindowManager()`) fires `activate` and `deactivate` and offers `showModal`, `hideModal` and `getModal`.

### Keyboard

```lua
local id = gui.keyboard:bind("ctrl+s", function(ev) save() end, { scope = win, repeatable = false })
gui.keyboard:unbind(id)
```

Tab and Shift+Tab walk through the elements with `focusable` (tree order, circular, bounded by `focusScope`). `tabStop = false` takes an element out of the order. See `docs/guides/keyboard-gamepad-touch.md`.

### Animations

```lua
el:animate({ x = 300, opacity = 0.5 }, { duration = 0.3, easing = "cubicOut", delay = 0, onComplete = fn })
```

Easings: `linear`, `quadIn`, `quadOut`, `quadInOut`, `cubicOut`, `backOut`. Animations of destroyed elements are cancelled.

### Themes and styles

`GUI.new({ theme = ... })`, `gui:setTheme(name)`, `GUI.registerTheme(name, def)`, `GUI.Theme.list()`. Theme colors and metrics are referenced by `"@token"` in styles (`bg = "@surface"`). Explicit `el.style` properties beat the theme style's (`el.styleName`). See `docs/guides/theming-and-styling.md`.

### Custom widgets

```lua
local Meter = GUI.Element:extend()
function Meter:drawSelf(r, x, y)            -- r: Renderer; x, y: global position
    r:rect(x, y, self.w, self.h, self:getStyle("bg"))
    r:rect(x, y, self.w * self.value, self.h, self:getStyle("fg"))
end
local m = Meter:create({ w = 120, h = 12, value = 0.5 })
```

Build subclasses with `Class:create(props)`: `Element.new` always creates a plain `Element`. The hooks are listed under "Element". See `docs/guides/custom-widgets.md`.

## Themes and windows

```lua
local gui = GUI.new({ theme = "dark" })      -- classic | dark | light | win98 | moon | your own definition
gui:setTheme("light")                        -- switches the theme of the whole interface
local win = gui:createWindow({ title = "Editor", x = 40, y = 40, w = 320, h = 220, minW = 160 })
win:on("close", function(ev) --[[ ev:preventDefault() cancels ]] end)
```

`GUI.Theme.list()` returns the available themes (packages with art only show up if the files are on disk). Details in [docs/guides/theming-and-styling.md](docs/guides/theming-and-styling.md) and [docs/guides/windows-and-docking.md](docs/guides/windows-and-docking.md). In the gallery (`love .`), the picker in the top bar switches the theme.

## License

MIT for the code (`LICENSE`). Third-party fonts, icons and libraries have their own licenses, in `CREDITS.md`.

## Credits

Icons from the Farm-Fresh Web Icons package (FatCow, CC BY 3.0), Pixel Food (Henry Software, CC0) and the Mobile Controls flat icons (Kenney, CC0) — see [CREDITS.md](CREDITS.md).
