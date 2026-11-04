# Advanced & Specialized Widgets API Reference

This document covers high-level specialized widgets:
- [`GUI.CodeEditor`](#guicodeeditor) — Syntax-highlighting code editor
- [`GUI.Syntax`](#guisyntax) — Syntax lexers and tokenizer registration
- [`GUI.Markdown`](#guimarkdown) — Document viewer rendering GitHub Flavored Markdown
- [`GUI.RichText`](#guirichtext) — Formatted text block with BBCode tags
- [`GUI.Canvas`](#guicanvas) — Free-form drawing area with pan, zoom, and coordinate transforms
- [`GUI.GraphEditor`](#guigrapheditor) — Node graph editor with bezier connection cables
- [`GUI.Console`](#guiconsole) — In-game developer console with command evaluation
- [`GUI.Dialog`](#guidialog) — Modal message dialogs (`alert`, `confirm`, `prompt`, `show`)
- [`GUI.FileDialog`](#guifiledialog) — Filesystem file browser dialog

---

## `GUI.CodeEditor`

A full-featured code editor with syntax highlighting, line numbers gutter, smart auto-indentation, and comment toggling. Built on top of `TextInput`.

### Constructor Props

Inherits from `GUI.TextInput`, plus:

| Prop | Type | Default | Description |
|---|---|---|---|
| `language` | `string` | `nil` | Language name or alias: `"lua"`, `"js"`, `"json"`, `"xml"`, `"html"`, `"bbcode"`. |
| `lexer` | `GUI.Lexer` | `nil` | Custom lexer instance (overrides `language`). |
| `showLineNumbers`| `boolean`| `true` | Displays gutter on the left with line numbers. |
| `tabSize` | `number` | `4` | Indentation spaces per tab press (inserts spaces, not `\t`). |
| `autoIndent` | `boolean` | `true` | Pressing Enter matches previous indentation and indents inside blocks (`{`, `then`, etc.). |
| `highlightCurrentLine`| `boolean`| `true` | Highlights the background of the active caret line. |

*Note: Line wrapping (`wrap`) is permanently disabled in `CodeEditor` to ensure line-number alignment.*

### Keyboard Shortcuts

- `Tab` / `Shift+Tab`: Indent or unindent selected lines.
- `Enter`: Newline with auto-indent.
- `Ctrl+/`: Comment or uncomment selected lines (using language comment token).

### Methods

| Method | Signature | Description |
|---|---|---|
| `setLanguage(lang)` | `(lang: string)` | Switches active language syntax highlighting. |
| `getLanguage()` | `() -> string\|nil` | Returns active language name. |
| `toggleComment()` | `()` | Toggles comments on the current cursor line or selection. |

### Example

```lua
local editor = GUI.CodeEditor.new({
    language = "lua",
    text = "-- Welcome to love-gui\nlocal x = 42\nprint(x)\n",
    w = 500, h = 300
})
```

---

## `GUI.Syntax`

Syntax highlighting engine managing language lexers.

### Methods

| Method | Signature | Description |
|---|---|---|
| `get(name)` | `(name: string) -> GUI.Lexer\|nil` | Retrieves a registered lexer by language name or file extension. |
| `register(name, lexer)` | `(name: string, lexer: table)` | Registers a custom lexer. |

---

## `GUI.Markdown`

A formatted document viewer that parses and renders GitHub Flavored Markdown (GFM) directly within LÖVE: headers, bold, italics, code blocks, bulleted and numbered lists, blockquotes, horizontal rules, and hyperlinks.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `text` | `string` | `""` | Markdown text string to parse and render. |
| `file` | `string` | `nil` | Path to a markdown file in the virtual filesystem. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setText(md)` | `(md: string)` | Parses and displays new Markdown content. |
| `setFile(path)`| `(path: string) -> boolean` | Reads file from filesystem and renders it. Returns `false` on read failure. |

### Example

```lua
local docView = GUI.Markdown.new({
    w = 600, h = 400,
    file = "docs/README.md"
})
```

---

## `GUI.RichText`

Formatted text block rendering text styled with BBCode formatting tags: `[b]bold[/b]`, `[i]italic[/i]`, `[color=#ff0088]colored text[/color]`, `[size=18]large[/size]`.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `text` | `string` | `""` | BBCode formatted text. |
| `wrap` | `boolean` | `true` | Wraps text at element boundary. |

---

## `GUI.Canvas`

A versatile custom drawing surface and viewport with coordinate translation, pan, zoom, transparency checkerboard, and mouse/touch event forwarding.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `onDraw` | `fun(self, r, w, h)` | `nil` | Drawing callback function. Receives the `Renderer` and widget dimensions. Draws in world coordinates (see below). |
| `onUpdate` | `fun(self, dt)` | `nil` | Per-frame update hook. |
| `useCanvas` | `boolean` | `false` | When `true`, caches drawing into an internal `love.graphics.Canvas` and only re-renders on `redraw()`, `setPan`, `setZoom`, `resetView` or a size change. |
| `clearColor` | `table` | `nil` | Background clear color `{ r, g, b, a }`. |
| `checkerboard` | `boolean` | `false` | Draws a pixel transparency checkerboard grid behind content. |
| `checkerSize` | `number` | `8` | Size of checker squares in pixels. |
| `clip` | `boolean` | `true` | Scissor clips drawing to the widget bounds. |
| `zoomable` | `boolean` | `false` | Enables mouse wheel zoom and `+` / `-` keys. |
| `zoom` | `number` | `1.0` | Initial zoom magnification scale. |
| `minZoom` | `number` | `0.1` | Minimum allowed zoom level. |
| `maxZoom` | `number` | `10.0` | Maximum allowed zoom level. |
| `zoomStep` | `number` | `1.15` | Zoom multiplier factor per mouse wheel tick. |
| `pannable` | `boolean` | `false` | Enables viewport translation/panning. |
| `panX`, `panY` | `number` | `0, 0` | Viewport translation offset in pixels. |
| `panButton` | `integer` | `3` | Mouse button used for dragging viewport (3 = middle mouse button). |
| `dragPan` | `boolean` | `true` | Enables click-and-drag panning. Holding Space + Left Click also pans. |

### Drawing Coordinates

Inside `onDraw`, `(0, 0)` is the world origin: the widget's top-left corner in the default view. Pan and zoom move that origin, so the same drawing code works in every view and with or without `useCanvas`.

`r:pushClip`, `r:getClip` and `r:isVisible` do not follow pan and zoom. Without `useCanvas` they use screen coordinates, which `worldToGlobal` provides at zoom 1. With `useCanvas` they are relative to the widget, ignoring pan and zoom.

### Methods

| Method | Signature | Description |
|---|---|---|
| `toWorld(lx, ly)` | `(lx, ly) -> wx, wy` | Converts widget local coordinates to canvas world coordinates. |
| `worldToLocal(wx, wy)` | `(wx, wy) -> lx, ly` | Converts canvas world coordinates to widget local coordinates. |
| `globalToWorld(gx, gy)` | `(gx, gy) -> wx, wy` | Converts global window screen coordinates to canvas world coordinates. |
| `worldToGlobal(wx, wy)` | `(wx, wy) -> gx, gy` | Converts canvas world coordinates to global window screen coordinates. |
| `setZoom(zoom, ax?, ay?)` | `(zoom, ax?, ay?)` | Sets zoom level, optionally anchored at a local point. |
| `zoomAt(factor, ax?, ay?)` | `(factor, ax?, ay?)` | Multiplies zoom by a factor anchored at `(ax, ay)`. |
| `setPan(panX, panY)` | `(panX, panY)` | Sets pan translation offset. |
| `centerOn(wx, wy)` | `(wx, wy)` | Centers viewport on world coordinates `(wx, wy)`. |
| `resetView()` | `()` | Resets zoom to 1.0 and pan to (0, 0). |
| `redraw()` | `()` | Marks cached canvas dirty for redrawing when `useCanvas = true`. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"canvasdown"` | `{ lx, ly, wx, wy, button, istouch }` | Mouse button pressed over canvas. |
| `"canvasup"` | `{ lx, ly, wx, wy, button, istouch }` | Mouse button released. |
| `"canvasmove"` | `{ lx, ly, wx, wy, dx, dy, istouch }` | Mouse moved over canvas. |
| `"canvaswheel"` | `{ dx, dy, zoom, wx, wy }` | Mouse wheel scrolled. |
| `"canvaszoom"` | `{ zoom, panX, panY }` | Zoom level changed. |
| `"canvaspan"` | `{ panX, panY }` | Pan offset changed. |

### Example

```lua
local canvas = GUI.Canvas.new({
    w = 400, h = 300,
    checkerboard = true,
    zoomable = true,
    pannable = true,
    onDraw = function(self, r, w, h)
        r:rect(10, 10, 100, 100, { 0.2, 0.6, 1, 1 })
    end
})
```

---

## `GUI.GraphEditor`

Interactive visual node graph canvas. Supports dragging nodes, creating input/output connection pins, and drawing cubic bezier link curves between pins.

### Methods

| Method | Signature | Description |
|---|---|---|
| `addNode(opts)` | `(opts: table) -> table` | Creates a node on the canvas. `opts: { id, title, x, y, inputs, outputs }`. |
| `removeNode(id)` | `(id: string)` | Deletes a node and disconnects its pins. |
| `connect(fromNode, fromPin, toNode, toPin)` | `(fromNode: string, fromPin: string, toNode: string, toPin: string)` | Creates a link cable between two pins. |
| `disconnect(linkId)`| `(linkId: any)` | Removes a connection link. |

---

## `GUI.Console`

In-game developer terminal window with command evaluation, auto-completion, command history (Up/Down arrows), and output buffering.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `prompt` | `string` | `"> "` | Input prompt prefix string. |
| `maxHistory` | `number` | `100` | Command history line limit. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `registerCommand(name, desc, fn)` | `(name: string, desc: string, fn: function)` | Adds a console command. |
| `print(...)` | `(...)` | Prints formatted text to the console output buffer. |
| `clear()` | `()` | Clears console output. |

---

## `GUI.Dialog`

Convenience factory for opening pre-built, theme-styled modal dialog windows that block interaction with the rest of the application.

### `GUI.Dialog.alert(gui, opts)`
Displays an informational popup with an "OK" button.
```lua
GUI.Dialog.alert(gui, {
    title = "Saved",
    message = "Your settings have been saved successfully.",
    onClose = function() print("Closed") end
})
```

### `GUI.Dialog.confirm(gui, opts)`
Displays a confirmation prompt with "Confirm" and "Cancel" buttons.
```lua
GUI.Dialog.confirm(gui, {
    title = "Delete File",
    message = "Are you sure you want to delete this asset? This cannot be undone.",
    confirmText = "Delete",
    danger = true, -- Styles confirm button in danger red
    onConfirm = function()
        print("Confirmed deletion")
    end,
    onCancel = function()
        print("Cancelled")
    end
})
```

### `GUI.Dialog.prompt(gui, opts)`
Displays a dialog with a text input field.
```lua
GUI.Dialog.prompt(gui, {
    title = "New Folder",
    message = "Enter folder name:",
    text = "Untitled Folder",
    validate = function(str)
        if str == "" then return false, "Name cannot be empty!" end
        return true
    end,
    onSubmit = function(name)
        print("Created folder:", name)
    end
})
```

---

## `GUI.FileDialog`

A modal or embedded filesystem browser dialog for opening or saving files with directory tree navigation, file extension filtering, and path validation.

### Constructor Options / Helper

```lua
GUI.FileDialog.show(gui, {
    mode = "open", -- "open" or "save"
    title = "Select Texture",
    filters = { "*.png", "*.jpg", "*.dds" },
    directory = "assets/textures",
    onSelect = function(filepath)
        print("Selected file:", filepath)
    end
})
```

### Looks: minimal and rich

By default the dialog is minimal: a text-only list (folders end in `/`) and an `Up` button. Pass `rich = true`
for a richer look; behavior, events and every other option are identical.

```lua
GUI.FileDialog.show(gui, { mode = "open", rich = true, filters = { { name = "All", patterns = { "*" } } } })
```

`rich = true` adds:

- an icon per file type (folders, images, code, audio, archives, ...), via `GUI.FileDialog.iconFor(name, isDir)`;
- file sizes on the right of each row, when the filesystem adapter reports `size` (the default `loveFs` does);
- icon buttons with tooltips (up one folder, refresh) and icons on the Cancel/confirm buttons and the title bar;
- a summary line ("3 folders, 5 files", "Empty folder", or the selected file's name and size).

Helpers: `GUI.FileDialog.iconFor(name, isDir) -> iconName` and `GUI.FileDialog.formatSize(bytes) -> "1.5 KB"`.

