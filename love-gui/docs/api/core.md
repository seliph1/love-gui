# Core API Reference

The Core API provides the fundamental foundations of `love-gui`: the main library module, the context instance that owns the element tree, the base `Element` class that all widgets inherit from, and the global drag-and-drop coordinator.

---

## `GUI` Module

The entry point returned by `local GUI = require("love-gui")`.

### Functions & Fields

| Member | Signature / Type | Description |
|---|---|---|
| `_VERSION` | `string` | Version identifier (e.g. `"1.0.3"`). |
| `new(opts)` | `(opts?: table) -> GUI.Context` | Creates a new GUI Context instance. `opts.theme` sets the theme name (`"dark"`, `"light"`, `"win98"`, `"moon"`). |
| `build(spec, opts)` | `(spec: table\|string, opts?: table) -> Element, table` | Compiles a declarative DSL tree into instantiated elements and returns the root element plus a map of elements by their `id`. |
| `loadLayout(path, opts)` | `(path: string, opts?: table) -> Element, table` | Loads a declarative layout file (Lua or JSON) from the virtual filesystem. |
| `fromJSON(jsonStr, opts)` | `(jsonStr: string, opts?: table) -> Element, table` | Parses a JSON layout string into an instantiated element hierarchy. |
| `registerComponent(name, fn)` | `(name: string, fn: function\|table)` | Registers a custom component for use in declarative layouts. |
| `unregisterComponent(name)` | `(name: string)` | Unregisters a custom component. |
| `setFontFallbacks(...)` | `(...: string\|love.Font)` | Configures default global font fallbacks for missing glyphs (e.g., CJK, symbols). |
| `getFontFallbacks()` | `() -> table` | Returns the current global font fallback list. |
| `registerTheme(name, def)` | `(name: string, def: table)` | Registers a custom theme definition globally. |

---

## `GUI.Context`

The root context that manages lifecycle, rendering, input routing, and window management. Created via `GUI.new(opts)`.

### Constructor Options (`opts`)

| Option | Type | Default | Description |
|---|---|---|---|
| `theme` | `string` | `"dark"` | Active theme name (`"dark"`, `"light"`, `"win98"`, `"classic"`, `"moon"`). |
| `font` | `love.Font` | `nil` | Default font override. If `nil`, the theme's default font is used. |
| `fontFallbacks` | `table` | `nil` | List of fallback fonts to use when a glyph is missing in the primary font. |
| `w`, `h` | `number` | Window dimensions | Initial viewport dimensions (defaults to `love.graphics.getDimensions()`). |

### Lifecycle & Convenience Methods

| Method | Signature | Description |
|---|---|---|
| `attach(opts)` | `(opts?: table) -> self` | Automatically hooks all necessary `love.*` callbacks (`update`, `draw`, `resize`, mouse, keyboard, touch, gamepad). `opts.debugKey` (e.g. `"f12"`) toggles the debug overlay; `opts.clear = true` clears the screen with the theme's window color. |
| `update(dt)` | `(dt: number)` | Advances animations, processes layout passes, updates tooltips and toasts. |
| `draw()` | `()` | Renders the element tree, active windows, toasts, tooltips, and modal overlays. |
| `resize(w, h)` | `(w: number, h: number)` | Updates the GUI viewport size and triggers layout recalculation. |

### Element & Window Methods

| Method | Signature | Description |
|---|---|---|
| `add(child)` | `(child: GUI.Element) -> child` | Adds a child element to the root context tree. |
| `remove(child)` | `(child: GUI.Element) -> child` | Removes a child element from the root context tree. |
| `createWindow(opts)` | `(opts: table) -> GUI.Window` | Creates and registers a new managed draggable window. |
| `getWindows()` | `() -> table<GUI.Window>` | Returns the array of all managed windows in the window manager. |
| `getActiveWindow()` | `() -> GUI.Window\|nil` | Returns the currently focused window, if any. |
| `setWorkspace(id)` | `(id: any)` | Switches the active state. Elements and windows tagged with another `workspace` stop being drawn, updated and hit-tested; focus and hover follow. `nil` means the default state (`1`). |
| `getWorkspace()` | `() -> any` | Returns the active state ID (default `1`). |
| `setTheme(name)` | `(name: string)` | Switches the current theme in real-time. |
| `setDebug(enabled)` | `(enabled: boolean)` | Toggles the debug visualization overlay. |

### Input Callbacks

Forward these directly from LÖVE if you do not use `gui:attach()`:
- `gui:mousemoved(x, y, dx, dy, istouch)` (returns `boolean` consumed)
- `gui:mousepressed(x, y, button, istouch, presses)` (returns `boolean` consumed)
- `gui:mousereleased(x, y, button, istouch, presses)` (returns `boolean` consumed)
- `gui:wheelmoved(dx, dy)` (returns `boolean` consumed)
- `gui:keypressed(key, scancode, isrepeat)` (returns `boolean` consumed)
- `gui:keyreleased(key, scancode)` (returns `boolean` consumed)
- `gui:textinput(text)` (returns `boolean` consumed)
- `gui:gamepadpressed(joystick, button)`
- `gui:gamepadreleased(joystick, button)`
- `gui:gamepadaxis(joystick, axis, value)`
- `gui:touchpressed(id, x, y, dx, dy, pressure)`
- `gui:touchmoved(id, x, y, dx, dy, pressure)`
- `gui:touchreleased(id, x, y, dx, dy, pressure)`

---

## `GUI.Element`

The base class for all visual components, containers, and widgets in `love-gui`.

### Constructor

```lua
local el = GUI.Element.new({
    x = 10, y = 10, w = 200, h = 40,
    visible = true,
    enabled = true,
    focusable = true,
})
```

### Short Forms (less code)

Every class is callable, and Lua lets you drop the parentheses around a lone table:

```lua
GUI.Button.new({ text = "Save" })   -- long form
GUI.Button({ text = "Save" })       -- same
GUI.Button { text = "Save" }        -- same, no parentheses
```

Constructor props that are not copied onto the element but interpreted by `Element:create`:

| Prop | Meaning |
|---|---|
| `on = { action = fn, change = fn }` | Registers listeners (same as calling `el:on(event, fn)` for each). |
| `grow`, `shrink`, `alignSelf` | Flat form of the flex child options. Merged into `layoutProps` (an explicit entry in `layoutProps` wins; the table you pass is never mutated). |
| `w = "auto"`, `h = "auto"` | Content size; same as `layoutProps = { width = "auto" }` / `{ height = "auto" }`. |

Classes that declare `positional` also take their leading props as plain arguments:

```lua
GUI.Label("Username", { h = "auto" })                  -- text, props
GUI.Button("Save", onSave, { icon = "disk" })          -- text, "action" listener, props
GUI.Checkbox("Mute", true, function(ev) print(ev.value) end) -- text, checked, "change" listener
```

`Label` takes `text`; `Button` takes `text` + an `"action"` listener; `Checkbox`, `Radio` and `Toggle` take `text`, `checked` + a `"change"` listener. Any trailing table is merged as regular props; `nil` skips a slot. A custom class opts in with `MyWidget.positional = { "text" }` and (optionally) `MyWidget.positionalEvent = "action"`.

Layout shortcuts return `self`: `win:flex { direction = "column", gap = 6 }` is `win:setLayout("flex", { ... })` (also `:grid`, `:anchors`, `:absolute`).

### Core Properties

| Property | Type | Default | Description |
|---|---|---|---|
| `x`, `y` | `number` | `0` | Position in parent coordinates (or screen coordinates if root). |
| `w`, `h` | `number` | `0` | Width and height of the element in pixels. |
| `visible` | `boolean` | `true` | If `false`, the element and its children are hidden and receive no events. |
| `enabled` | `boolean` | `true` | If `false`, the element is disabled, ignores interactive events, and renders in a muted state. |
| `focusable` | `boolean` | `false` | Whether the element can gain keyboard/gamepad focus via Tab or click. |
| `hittable` | `boolean` | `true` | Whether the element participates in mouse hit-testing. |
| `clipChildren` | `boolean` | `false` | When `true`, scissors rendering to the element's bounding rectangle. |
| `layoutProps` | `table` | `{}` | Directives consumed by the parent's layout engine (e.g. `grow`, `width = "auto"`, `gap`). |
| `style` | `table` | `nil` | Per-instance style overrides applied on top of the theme's class styling. |
| `workspace` | `any` | `nil` | State ID the element belongs to. When set, the element (and its children) is only drawn, updated and hit-tested while that state is active. `nil` means every state. |
| `allWorkspaces` | `boolean` | `false` | `true` keeps the element in every state, whatever its `workspace`. |
| `contextMenu` | `table\|function` | `nil` | Context menu spec or generator function invoked on right-click. |

### Hierarchy Methods

| Method | Signature | Description |
|---|---|---|
| `add(child)` | `(child: GUI.Element) -> child` | Appends a child to this element and sets `child.parent = self`. |
| `add(a, b, c)` / `add({ a, b, c })` | `(...GUI.Element) -> a, b, c` | Appends several children in order and returns all of them. Also works on `Window` and `Context`. |
| `add(child, index)` | `(child: GUI.Element, index: integer) -> child` | Inserts the child at a position. |
| `remove(child)` | `(child: GUI.Element) -> child` | Removes a child from this element. |
| `destroy()` | `()` | Destroys the element, triggers `onDestroy` lifecycle hooks, and cleans up children. |
| `getChildren()` | `() -> table<GUI.Element>` | Returns the array of child elements. |
| `getRoot()` | `() -> GUI.Context\|nil` | Resolves the root Context instance this element belongs to. |

### Layout & Sizing Methods

| Method | Signature | Description |
|---|---|---|
| `setLayout(engine, opts)` | `(engine: string\|table, opts?: table)` | Sets the layout engine (`"flex"`, `"grid"`, `"anchors"`, `"absolute"`). |
| `invalidateLayout()` | `()` | Marks this element and ancestors as dirty, scheduling a layout recalculation. |
| `getBounds()` | `() -> number, number, number, number` | Returns `x, y, w, h` in parent coordinates. |
| `getAbsoluteBounds()` | `() -> number, number, number, number` | Returns `x, y, w, h` transformed into screen/global coordinates. |
| `toLocal(gx, gy)` | `(gx: number, gy: number) -> lx, ly` | Converts global screen coordinates to local element coordinates. |
| `toGlobal(lx, ly)` | `(lx: number, ly: number) -> gx, gy` | Converts local element coordinates to global screen coordinates. |

### Event Handling Methods

| Method | Signature | Description |
|---|---|---|
| `on(event, handler)` | `(event: string, handler: function) -> function` | Registers an event listener. Returns the handler function for unbinding. |
| `off(event, handler)` | `(event: string, handler: function)` | Unregisters an event listener. |
| `emit(event, data)` | `(event: string, data?: table)` | Emits an event on this element. |
| `focus()` | `()` | Sets keyboard focus to this element. |
| `blur()` | `()` | Removes keyboard focus from this element. |
| `captureMouse()` | `()` | Directs all subsequent mouse input to this element until released. |
| `releaseMouse()` | `()` | Releases an active mouse capture. |

---

## `GUI.DragDrop`

The global drag-and-drop coordinator.

### Methods

| Method | Signature | Description |
|---|---|---|
| `start(source, payload, visual)` | `(source: Element, payload: any, visual?: function\|Element)` | Initiates a drag operation with the given source element and data payload. |
| `isDragging()` | `() -> boolean` | Returns whether a drag operation is currently in progress. |
| `getPayload()` | `() -> any` | Returns the payload data of the active drag operation. |
| `cancel()` | `()` | Aborts the active drag operation without dropping. |

### Drag Events

- `"dragstart"`: Emitted on the source element when dragging begins.
- `"dragenter"`: Emitted on potential target elements when the drag enters their bounds.
- `"dragleave"`: Emitted on target elements when the drag leaves their bounds.
- `"dragdrop"`: Emitted on the target element when the mouse is released over it.

