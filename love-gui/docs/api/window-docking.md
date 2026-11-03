# Windows & Docking API Reference

This document covers floating windows, window management, modal dialogs, and the docking tree system:
- [`GUI.Window`](#guiwindow) — Movable, resizable desktop-style window
- [`GUI.WindowManager`](#guiwindowmanager) — Stacking order, activation, workspaces, and snapping
- [`GUI.Dock`](#guidock) — Edge docking, splitters, tab grouping, and drop previews

---

## `GUI.Window`

A desktop window container with title bar, close/minimize/maximize buttons, resize borders, and content area.

### Constructor Props (`gui:createWindow(props)`)

| Prop | Type | Default | Description |
|---|---|---|---|
| `title` | `string` | `"Window"` | Text displayed in the title bar. |
| `x`, `y` | `number` | Center/Offset | Initial position on the screen. |
| `w`, `h` | `number` | `320`, `200` | Window dimensions in pixels. |
| `minW`, `minH` | `number` | `120`, `60` | Minimum allowed width and height when resizing. |
| `maxW`, `maxH` | `number` | `nil` | Maximum allowed width and height when resizing. |
| `resizable` | `boolean` | `true` | Enables dragging window borders to resize. |
| `movable` | `boolean` | `true` | Enables dragging title bar to move the window. |
| `minimizable` | `boolean` | `true` | Shows minimize button `_` in title bar. |
| `maximizable` | `boolean` | `true` | Shows maximize button `□` in title bar. |
| `closable` | `boolean` | `true` | Shows close button `✕` in title bar. |
| `dockable` | `boolean` | `true` | Allows dragging into edge docks or tab groups. |
| `modal` | `boolean` | `false` | Dim background overlay; blocks events to all windows below. |
| `alwaysOnTop` | `boolean` | `false` | Keeps window pinned above all regular windows. |
| `icon` | `string` | `nil` | Icon name displayed before the title. |
| `iconSize` | `number` | `16` | Icon dimension in pixels. |
| `workspace` | `any` | active state | State ID the window belongs to. `ctx:createWindow` defaults it to the active state; `nil` makes it appear in every state. |
| `allWorkspaces` | `boolean` | `false` | `true` keeps the window in every state. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setTitle(title)` | `(title: string)` | Updates title bar text. |
| `getTitle()` | `() -> string` | Returns current window title. |
| `setIcon(icon)` | `(icon: string\|nil)` | Updates title bar icon. |
| `close()` | `()` | Closes and destroys the window (emits `"close"`). |
| `minimize()` | `()` | Minimizes the window to the bottom task strip. |
| `maximize()` | `()` | Expands window to fill the entire workspace viewport. |
| `restore()` | `()` | Restores window from maximized or minimized state. |
| `toFront()` | `()` | Brings window to the top of the z-order stack and focuses it. |
| `setLayout(engine, opts)` | `(engine: string\|table, opts?: table)` | Configures the layout engine for the window's content body. |
| `add(child)` | `(child: Element) -> child` | Adds an element directly into the window's content area. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"close"` | `{}` | Fired when the window is closed via button or API. |
| `"minimize"`| `{}` | Fired when minimized. |
| `"maximize"`| `{}` | Fired when maximized. |
| `"restore"` | `{}` | Fired when restored to normal bounds. |
| `"move"` | `{ x = number, y = number }` | Fired while dragging the window. |
| `"resize"` | `{ w = number, h = number }` | Fired while resizing the window. |

### Example

```lua
local win = gui:createWindow({
    title = "Asset Inspector",
    icon = "magnifier",
    x = 100, y = 80,
    w = 340, h = 260,
    resizable = true
})
win:setLayout("flex", { direction = "column", gap = 8, padding = 12 })
win:add(GUI.Label.new({ text = "Properties:", layoutProps = { height = "auto" } }))
```

---

## `GUI.WindowManager`

Internal system that tracks and coordinates all windows on a context. Accessible via `gui.windowManager`.

### Features

1. **Stacking & Focus**: Clicking any part of a window brings it to front and activates its focus state.
2. **Snapping**: Windows snap cleanly to screen borders and neighboring window edges when dragged nearby.
3. **Modal Backdrops**: Automatically renders a dimmed backdrop for modal dialogs and blocks input to windows below.
4. **States (workspaces)**: Windows tagged with a `workspace` ID only render, update and interact while that state is active. The same tag works on any element: see [The Workspace System](../guides/architecture-lifecycle.md#the-workspace-system).

---

## `GUI.Dock`

Provides advanced IDE-style docking (similar to Blender, Godot, or VS Code):
- **Edge Docking**: Dragging a window towards the screen borders displays a preview drop zone. Dropping docks the window to the left, right, top, or bottom edge.
- **Splitters**: Interactive dividers (`GUI.DockSplitter`) between docked panes can be dragged to adjust pane width or height.
- **Tab Grouping**: Dropping a window onto another window's center compass zone groups them into a shared tabbed pane.
- **Undocking**: Dragging a docked window's tab title bar pulls it back out into a floating window.

### Enabling Docking

Docking is enabled by default in the window manager. Windows can opt out by setting `dockable = false` in their constructor options:

```lua
local dialog = gui:createWindow({
    title = "Floating Tool",
    dockable = false, -- Will not trigger dock drop zones when moved
    w = 200, h = 150
})
```

