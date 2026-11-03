# Menus & Toolbars API Reference

This document covers contextual menus, menu bars, selection dropdowns, toolbars, and status indicators:
- [`GUI.Menu`](#guimenu) — Popup context menu with submenus, checks, and icons
- [`GUI.RadialMenu`](#guiradialmenu) — Circular pie menu for rapid mouse, gamepad, and keyboard selection
- [`GUI.MenuBar`](#guimenubar) — Top application menu bar with keyboard Alt activation
- [`GUI.Dropdown`](#guidropdown) — Popdown selection menu
- [`GUI.ComboBox`](#guicombobox) — Editable text input combined with dropdown list
- [`GUI.Toolbar`](#guitoolbar) — Horizontal/vertical tool button strip with overflow
- [`GUI.StatusBar`](#guistatusbar) — Bottom status bar with text segments

---

## `GUI.Menu`

Floating popup menu with nested submenus, checkable items, shortcut badges, and icons.

### Menu Item Specification

Items in `items` are tables:
```lua
{
    text = "Save",
    action = function() ... end,
    icon = "disk",
    shortcut = "Ctrl+S",
    enabled = true,
    checked = false,      -- boolean for toggle checks
    submenu = { ... },    -- nested array of items
    separator = false     -- set true for a divider line
}
```

### Methods

| Method | Signature | Description |
|---|---|---|
| `popup(x, y)` | `(x: number, y: number)` | Displays the menu at global screen coordinates, clamped within screen borders. |
| `close()` | `()` | Closes the menu and any open submenus. |
| `setItems(items)` | `(items: table)` | Replaces the menu items. |

### Example

```lua
local menu = GUI.Menu.new({
    items = {
        { text = "Undo", shortcut = "Ctrl+Z", action = function() ... end },
        { text = "Redo", shortcut = "Ctrl+Y", action = function() ... end },
        { separator = true },
        { text = "Cut", shortcut = "Ctrl+X" },
        { text = "Copy", shortcut = "Ctrl+C" },
        { text = "Paste", shortcut = "Ctrl+V" },
    }
})

-- Open on right-click anywhere on an element:
myElement:on("contextmenu", function(ev)
    menu:popup(ev.x, ev.y)
end)
```

---

## `GUI.RadialMenu`

Circular pie menu divided into sectors for quick selection with mouse, keyboard (arrows or numbers 1..N), or gamepad analog sticks.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `items` | `table[]` | `{}` | Array of item tables: `{ id, text, icon, iconSize, color, enabled, action }`. |
| `innerRadius` | `number` | `36` | Radius of the center hub hole in pixels. |
| `outerRadius` | `number` | `115` | Outer radius of the wheel in pixels. |
| `startAngle` | `number` | `-90` | Starting angle in degrees (-90 = 12 o'clock, top). |
| `sweep` | `number` | `360` | Total angle covered in degrees. |
| `sliceGap` | `number` | `2` | Angular gap between slices in degrees. |
| `deadzone` | `number` | `innerRadius` | Distance from center below which no slice is selected. |
| `centerText` | `string` | `nil` | Label for center hub. If `nil`, shows the hovered item's text. |
| `centerIcon` | `string` | `nil` | Icon name for center hub. |
| `centerAction` | `function` | `nil` | Callback when clicking the center hub. |
| `closeOnSelect` | `boolean` | `true` | When `true`, automatically closes upon selection. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `popup(gui, x, y)` | `(gui: GUI.Context, x: number, y: number)` | Opens centered at screen coordinates `(x, y)` with a modal backdrop. |
| `close()` | `()` | Closes the menu and removes modal backdrop. |
| `selectItem(index)` | `(index: integer)` | Activates the specified item and closes. |
| `highlightItem(index)` | `(index: integer\|nil)` | Highlights a slice. |
| `GUI.RadialMenu.show(...)` | `(gui, items, x, y, props)` | Static helper that creates and pops up immediately. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"select"` | `{ item: table, index: integer }` | Fired when an item is selected. |
| `"change"` | `{ item: table\|nil, index: integer\|nil }` | Fired when the hovered slice changes. |
| `"close"` | `{ index: integer\|nil }` | Fired when the menu closes. |

### Example

```lua
GUI.RadialMenu.show(gui, {
    { id = "sword", text = "Sword", icon = "food:Apple", action = function(it) print("Equipped:", it.text) end },
    { id = "shield", text = "Shield", icon = "food:Fish" },
    { id = "potion", text = "Potion", icon = "food:Bread" },
    { id = "bow", text = "Bow", icon = "food:Mushroom" },
}, 400, 300)
```

---

## `GUI.MenuBar`

Top-level application menu bar with Alt keyboard navigation and cascading submenus.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `items` | `table` | `{}` | Top-level items: `{ { text = "File", menu = { ... } }, { text = "Edit", menu = { ... } } }`. |

### Example

```lua
local menuBar = GUI.MenuBar.new({
    items = {
        {
            text = "File",
            menu = {
                { text = "New", shortcut = "Ctrl+N", action = newFile },
                { text = "Open...", shortcut = "Ctrl+O", action = openFile },
                { separator = true },
                { text = "Exit", action = function() love.event.quit() end }
            }
        },
        {
            text = "Help",
            menu = {
                { text = "About", action = showAbout }
            }
        }
    }
})
```

---

## `GUI.Dropdown`

Selection field that displays the current choice and opens a dropdown `Menu` upon clicking.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `options` | `table` | `{}` | Array of strings or tables `{ text, value, icon, enabled }`. |
| `selected` | `number` | `nil` | Currently selected 1-based index. |
| `placeholder` | `string` | `""` | Ghost text when no option is selected. |
| `maxHeight` | `number` | `200` | Maximum height of the popup menu before scrolling. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ index = number, item = any, value = any }` | Fired when selection changes. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setSelected(idx, silent)` | `(idx: number, silent?: boolean)` | Changes selected option index. |
| `getSelected()` | `() -> number\|nil` | Returns selected option index. |
| `getValue()` | `() -> any` | Returns selected item value. |
| `setOptions(opts)` | `(opts: table)` | Updates available options. |

### Example

```lua
local drop = GUI.Dropdown.new({
    options = { "Easy", "Medium", "Hard", "Nightmare" },
    selected = 2,
    w = 140, h = 28
})
drop:on("change", function(ev)
    print("Difficulty changed to:", ev.item)
end)
```

---

## `GUI.ComboBox`

Editable text input combined with an autocomplete dropdown menu.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `options` | `table` | `{}` | Preset choices. |
| `text` | `string` | `""` | Current text value. |
| `filter` | `boolean` | `true` | When `true`, typing filters the dropdown list. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ text = string }` | Fired when input text changes. |
| `"select"` | `{ index = number, item = any }` | Fired when an option is selected from dropdown. |

---

## `GUI.Toolbar`

Horizontal or vertical strip of tool buttons, checkable toggles, separators, and custom controls with an automatic overflow dropdown menu for items that don't fit.

### Item Specification

```lua
{
    id = "save",
    icon = "disk",
    tooltip = "Save File (Ctrl+S)",
    action = function() ... end,
    checkable = false,
    checked = false,
    group = "tool",        -- for radio-like exclusivity
}
```

### Methods

| Method | Signature | Description |
|---|---|---|
| `addItem(item)` | `(item: table)` | Appends a tool item. |
| `removeItem(id)`| `(id: string)` | Removes item by ID. |
| `setChecked(id, checked)` | `(id: string, checked: boolean)` | Sets checked state for toggle items. |

---

## `GUI.StatusBar`

Bottom information bar partitioned into distinct text segments with temporary message support.

### Segment Specification

```lua
{
    id = "coords",
    text = "Ln 12, Col 4",
    width = 100,            -- fixed px width, or nil to grow
    grow = 0,               -- flex grow factor
    align = "right",        -- text alignment
    clickable = false,      -- emits "action" on click
    tooltip = "Cursor position"
}
```

### Methods

| Method | Signature | Description |
|---|---|---|
| `setText(text)` | `(text: string)` | Sets the primary status text on the first segment. |
| `say(text, seconds)` | `(text: string, seconds?: number)` | Displays temporary message, reverting back after timeout. |
| `setSegment(id, text)`| `(id: string, text: string)` | Updates text for the specified segment ID. |
| `addSegment(seg)` | `(seg: table)` | Appends a new segment. |

