# Advanced & Specialized Widgets API Reference

This document covers high-level specialized widgets:
- [`GUI.CodeEditor`](#guicodeeditor) — Syntax-highlighting code editor
- [`GUI.Syntax`](#guisyntax) — Syntax lexers and tokenizer registration
- [`GUI.Markdown`](#guimarkdown) — Document viewer rendering GitHub Flavored Markdown
- [`GUI.RichText`](#guirichtext) — Formatted text block with BBCode tags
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

