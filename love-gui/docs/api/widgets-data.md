# Data & Collections Widgets API Reference

This document covers data presentation widgets for lists, hierarchical trees, grids, logs, and navigation trails:
- [`GUI.List`](#guilist) — Single or multi-selection text list
- [`GUI.ListView`](#guilistview) — Templated custom item list
- [`GUI.Tree`](#guitree) — Hierarchical node tree with icons
- [`GUI.Table`](#guitable) — Virtualized data grid with sorting and resizable columns
- [`GUI.Inspector`](#guiinspector) — Schema-driven property grid editor
- [`GUI.LogView`](#guilogview) — Auto-scrolling terminal/log viewer
- [`GUI.Breadcrumb`](#guibreadcrumb) — Path navigation trail with item collapsing

---

## `GUI.List`

Scrollable list of items supporting single and multi-selection, keyboard navigation, and custom stringification or icons.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `items` | `table` | `{}` | Array of item strings or tables. |
| `selectedIndex`| `number`| `nil` | Initially selected 1-based index. |
| `multiSelect` | `boolean` | `false` | Enables selecting multiple items with Ctrl/Shift (`multiple` alias). |
| `itemHeight` | `number` | `24` | Height of each list row in pixels (`rowHeight` alias). |
| `reorderable` | `boolean` | `true` | Allows reordering items within the list using drag & drop. |
| `onIconClick` | `function` | `nil` | Callback `fn(self, item, index, ev)` invoked when clicking a row icon. |
| `selectOnIconClick` | `boolean` | `false` | If true, clicking an icon also selects the row even when handled. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ index = number, item = any }` | Fired when the active selection changes. |
| `"activate"`| `{ index = number, item = any }` | Fired on double click or Enter press. |
| `"rowmove"` | `{ from = number, to = number, index = number, item = any }` | Fired when a row is reordered via drag & drop or `moveItem`. |
| `"iconclick"` | `{ item = any, index = number, icon = string, button = number }` | Fired when clicking an item's icon. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setItems(items)` | `(items: table)` | Replaces the list items. |
| `getItems()` | `() -> table` | Returns the array of items. |
| `select(idx)` | `(idx: number\|nil)` | Sets the selected item index. |
| `getSelectedIndex()`| `() -> number\|nil` | Returns the currently selected index. |
| `getSelectedItem()` | `() -> any\|nil` | Returns the selected item object or string. |

### Example

```lua
local list = GUI.List.new({
    items = { "Inventory", "Skills", "Quest Log", "Options" },
    selectedIndex = 1,
    w = 160, h = 140
})
list:on("change", function(ev)
    print("Selected:", ev.item)
end)
```

---

## `GUI.ListView`

A templated list where each item row is rendered via a custom template function rather than plain text.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `items` | `table` | `{}` | Array of data items. |
| `itemHeight` | `number` | `32` | Fixed row height. |
| `renderItem` | `function` | `nil` | Factory `fn(item, index, rowEl)` to build the row contents. |

---

## `GUI.Tree`

Hierarchical node tree with expandable branches, leaf icons, and selection.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `nodes` | `table` | `{}` | Tree data structure: `{ { text = "Root", children = { ... }, icon = "folder" } }`. |
| `itemHeight` | `number` | `22` | Height per row (`rowHeight` alias). |
| `indent` | `number` | `16` | Indentation per hierarchy level. |
| `reorderable` | `boolean` | `true` | Allows dragging nodes to reorder siblings or move into folders. |
| `onIconClick` | `function` | `nil` | Callback `fn(self, node, index, ev)` invoked when clicking a node icon. |
| `selectOnIconClick` | `boolean` | `false` | If true, clicking an icon also selects the row even when handled. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ index = number }` | Fired when selected node changes. |
| `"toggle"` | `{ node = table, expanded = boolean }` | Fired when a branch is expanded or collapsed. |
| `"nodemove"` | `{ node = table, parent = table\|nil, index = number, from = number, to = number }` | Fired when a node is moved. |
| `"rowmove"` | `{ from = number, to = number, index = number, node = table }` | Fired when visible tree rows move. |
| `"iconclick"` | `{ node = table, index = number, icon = string, button = number }` | Fired when clicking a node's icon. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setNodes(nodes)` | `(nodes: table)` | Replaces the root node hierarchy. |
| `getSelectedNode()`| `() -> table\|nil` | Returns the selected node table. |
| `selectNode(node)` | `(node: table\|nil)` | Selects the given node. |
| `moveNode(node, targetParent, targetIndex)` | `(node: table, targetParent?: table, targetIndex?: number) -> boolean` | Moves node to new parent and index. |
| `moveRow(from, to)` | `(from: number, to: number) -> boolean` | Moves visible row `from` to position `to`. |
| `expand(node)` | `(node: table) -> boolean` | Expands the given node. |
| `collapse(node)` | `(node: table) -> boolean` | Collapses the given node. |
| `toggle(node)` | `(node: table) -> boolean` | Toggles the given node's expansion state. |
| `expandAll()` | `()` | Expands all nodes in the tree. |
| `collapseAll()` | `()` | Collapses all nodes in the tree. |

### Example

```lua
local tree = GUI.Tree.new({
    w = 220, h = 300,
    nodes = {
        {
            text = "src",
            icon = "folder",
            open = true,
            children = {
                { text = "main.lua", icon = "page_white_code" },
                { text = "conf.lua", icon = "page_white_code" },
            }
        },
        { text = "assets", icon = "folder" }
    }
})
```

---

## `GUI.Table`

Virtualized data grid with fixed headers, sorting by clicking columns, draggable column resizing, and row selection.

### Column Definition Table

Each column in `columns` is configured as:
- `title` (`string`): Header title text.
- `key` (`string|number`): Property name in each row table to read cell value from.
- `width` (`number|nil`): Width in pixels (columns without width share leftover space).
- `align` (`"left"|"center"|"right"`): Cell text alignment.
- `sortable` (`boolean`): Allows clicking the header to sort ascending/descending.
- `format` (`function`): Optional cell formatter `fn(val, row) -> string`.
- `icon` (`string|function`): Icon name or generator `fn(row) -> string`.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `columns` | `table` | `{}` | Array of column definition tables. |
| `rows` | `table` | `{}` | Array of row tables. |
| `rowHeight` | `number` | `24` | Height of each data row in pixels. |
| `headerHeight` | `number` | `26` | Height of the column header bar. |
| `resizableColumns`| `boolean`| `true` | Enables dragging column borders to resize. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ index = number, row = table }` | Fired when selected row changes. |
| `"sort"` | `{ column = table, desc = boolean }`| Fired when user sorts by a column. |
| `"columnresize"`| `{ column = table, width = number, index = number }` | Fired when a column is resized. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setRows(rows)` | `(rows: table)` | Replaces all row data. |
| `addRow(row)` | `(row: table)` | Appends a row. |
| `removeRow(idx)` | `(idx: number)` | Removes row at index. |
| `getSelectedRow()` | `() -> table\|nil` | Returns the selected row data table. |

### Example

```lua
local tbl = GUI.Table.new({
    w = 400, h = 200,
    columns = {
        { title = "File", key = "name", width = 180, sortable = true },
        { title = "Size", key = "size", width = 90, align = "right", sortable = true },
        { title = "Type", key = "ext", sortable = true }
    },
    rows = {
        { name = "hero.png", size = "128 KB", ext = "PNG" },
        { name = "theme.lua", size = "14 KB", ext = "Lua" },
        { name = "level1.json", size = "42 KB", ext = "JSON" },
    }
})
```

---

## `GUI.Inspector`

Schema-driven property editor for viewing and live-editing any Lua table. Automatically builds typed editors (numbers, booleans, colors, enums, strings) with search filtering and revert buttons.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `target` | `table` | `{}` | Object/table being inspected and edited. |
| `schema` | `table` | `{}` | Schema definition describing fields and types. |
| `labelWidth` | `number` | `112` | Width of the left property label column. |
| `searchable` | `boolean` | `true` | Shows search filter bar at the top. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ key = string, value = any, oldValue = any, object = table }` | Fired whenever a property is edited. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setTarget(obj)` | `(obj: table)` | Switches target object and refreshes editors. |
| `setSchema(schema)`| `(schema: table)` | Replaces schema definition. |
| `refresh()` | `()` | Syncs editor controls to match current values on target. |

---

## `GUI.LogView`

Scrolling terminal log console with automatic scrolling, timestamps, and color-coded log levels (`info`, `warn`, `error`).

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `maxLines` | `number` | `1000` | Maximum history line buffer before pruning oldest lines. |
| `autoScroll` | `boolean` | `true` | Automatically scrolls to bottom when new messages arrive. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `append(msg, level)`| `(msg: string, level?: "info"|"warn"|"error")` | Appends a log line. |
| `clear()` | `()` | Clears all log history. |

---

## `GUI.Breadcrumb`

Path navigation bar representing hierarchical location. When the path exceeds available width, intermediate items collapse into `...`.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `items` | `table` | `{}` | Array of string path segments. |
| `separator` | `string` | `"/"` | Separator character or string between segments. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"select"` | `{ index = number, item = string }` | Fired when an ancestor item is clicked. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `push(segment)` | `(segment: string)` | Appends a segment to the path. |
| `pop()` | `() -> string\|nil` | Removes and returns the last segment. |
| `navigateTo(idx)` | `(idx: number)` | Truncates path up to index `idx`. |
| `setItems(items)` | `(items: table)` | Replaces all path segments. |

