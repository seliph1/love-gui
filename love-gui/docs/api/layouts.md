# Layouts API Reference

Layout engines automatically calculate the positions and sizes of an element's children. Apply a layout engine to any container or window using:

```lua
container:setLayout("flex", { direction = "column", gap = 8, padding = 12 })
-- or by passing an instance:
container:setLayout(GUI.layout.Flex.new({ direction = "column", gap = 8 }))
```

---

## `GUI.layout.Flex`

A flexible box layout engine inspired by CSS Flexbox. Positions children sequentially along a main axis (row or column) and handles wrapping, alignment, and proportional growth.

### Container Configuration (`opts`)

| Option | Type | Default | Description |
|---|---|---|---|
| `direction` | `string` | `"row"` | Main layout axis: `"row"` (horizontal) or `"column"` (vertical). |
| `gap` | `number` | `0` | Spacing in pixels between consecutive children. |
| `padding` | `number\|table` | `0` | Inner padding. Can be a single number (all sides) or `{ left, top, right, bottom }`. |
| `wrap` | `boolean` | `false` | When `true`, children that exceed container width/height wrap onto the next line. |
| `align` | `string` | `"stretch"` | Cross-axis alignment for children: `"start"`, `"center"`, `"end"`, `"stretch"`. |
| `justify` | `string` | `"start"` | Main-axis distribution: `"start"`, `"center"`, `"end"`, `"space-between"`, `"space-around"`, `"space-evenly"`. |

### Child Layout Directives (`child.layoutProps`)

| Directive | Type | Default | Description |
|---|---|---|---|
| `grow` | `number` | `0` | Proportional factor to expand and fill available main-axis space. |
| `shrink` | `number` | `1` | Proportional factor to shrink when children overflow available space. |
| `basis` | `number\|string`| `"auto"` | Initial main-axis size before growing or shrinking. Can be a pixel number or `"auto"`. |
| `alignSelf` | `string` | `nil` | Overrides the container's `align` for this specific child (`"start"`, `"center"`, `"end"`, `"stretch"`). |
| `width` | `number\|string`| `nil` | Exact width or `"auto"` (measures content text and padding). |
| `height` | `number\|string`| `nil` | Exact height or `"auto"` (measures content text and padding). |
| `minWidth`, `maxWidth` | `number` | `nil` | Min and max bounds constraints on width. |
| `minHeight`, `maxHeight`| `number` | `nil` | Min and max bounds constraints on height. |

### Example

```lua
local panel = GUI.Container.new({ w = 400, h = 300 })
panel:setLayout("flex", { direction = "column", gap = 10, padding = 16 })

-- Auto-height label
panel:add(GUI.Label.new({ text = "Header Title", layoutProps = { height = "auto" } }))

-- Flexible content container that expands to fill remaining space
local content = panel:add(GUI.Container.new({ layoutProps = { grow = 1 } }))

-- Row of action buttons aligned to the right
local buttonRow = panel:add(GUI.Container.new({ layoutProps = { height = 32 } }))
buttonRow:setLayout("flex", { direction = "row", justify = "end", gap = 8 })
buttonRow:add(GUI.Button.new({ text = "Cancel", w = 80 }))
buttonRow:add(GUI.Button.new({ text = "Save", w = 80 }))
```

---

## `GUI.layout.Grid`

Arranges children in rows and columns based on specified column and row definitions.

### Container Configuration (`opts`)

| Option | Type | Default | Description |
|---|---|---|---|
| `columns` | `table\|number`| `1` | Array of column definitions (e.g. `{ 100, "1fr", "2fr", "auto" }`) or a number of equal columns. |
| `rows` | `table\|number`| `1` | Array of row definitions or number of rows. |
| `gap` | `number` | `0` | Uniform horizontal and vertical gap between cells. |
| `gapX`, `gapY` | `number` | `0` | Explicit horizontal and vertical gaps between cells. |
| `padding` | `number\|table` | `0` | Inner padding around the grid boundary. |

Column/Row sizing tokens:
- `100` (number): Fixed pixel dimension.
- `"1fr"`, `"2fr"`: Fractional proportion of remaining space.
- `"auto"`: Fits the largest child in that column/row.

### Child Layout Directives (`child.layoutProps`)

| Directive | Type | Default | Description |
|---|---|---|---|
| `column` | `number` | Next available | Starting 1-based column index. |
| `row` | `number` | Next available | Starting 1-based row index. |
| `columnSpan`| `number` | `1` | Number of columns to span across. |
| `rowSpan` | `number` | `1` | Number of rows to span across. |

### Example

```lua
local grid = GUI.Container.new({ w = 320, h = 240 })
grid:setLayout("grid", {
    columns = { "1fr", "1fr", "1fr" },
    rows = { 40, "1fr" },
    gap = 8,
    padding = 10
})

-- Span 3 columns across row 1
grid:add(GUI.Label.new({
    text = "Grid Dashboard",
    layoutProps = { column = 1, row = 1, columnSpan = 3 }
}))

grid:add(GUI.Button.new({ text = "Col 1", layoutProps = { column = 1, row = 2 } }))
grid:add(GUI.Button.new({ text = "Col 2", layoutProps = { column = 2, row = 2 } }))
grid:add(GUI.Button.new({ text = "Col 3", layoutProps = { column = 3, row = 2 } }))
```

---

## `GUI.layout.Anchors`

Pins children to parent boundaries using fractional anchors (0.0 = left/top, 1.0 = right/bottom) plus pixel offsets.

### Child Layout Directives (`child.layoutProps`)

| Directive | Type | Default | Description |
|---|---|---|---|
| `anchorLeft` | `number` | `0` | Anchor proportion for the left edge (0.0 to 1.0). |
| `anchorTop` | `number` | `0` | Anchor proportion for the top edge (0.0 to 1.0). |
| `anchorRight`| `number` | `0` | Anchor proportion for the right edge (0.0 to 1.0). |
| `anchorBottom`| `number`| `0` | Anchor proportion for the bottom edge (0.0 to 1.0). |
| `offsetLeft` | `number` | `0` | Pixel offset from left anchor. |
| `offsetTop` | `number` | `0` | Pixel offset from top anchor. |
| `offsetRight`| `number` | `0` | Pixel offset from right anchor. |
| `offsetBottom`| `number`| `0` | Pixel offset from bottom anchor. |

### Example

```lua
local panel = GUI.Container.new({ w = 500, h = 400 })
panel:setLayout("anchors")

-- Centered box with fixed size:
panel:add(GUI.Container.new({
    layoutProps = {
        anchorLeft = 0.5, anchorRight = 0.5,
        anchorTop = 0.5, anchorBottom = 0.5,
        offsetLeft = -150, offsetRight = 150,
        offsetTop = -100, offsetBottom = 100,
    }
}))
```

---

## `GUI.layout.Absolute`

Default fallback layout. Children retain their manual `x, y, w, h` coordinates without automatic repositioning.

---

## Overflow & Scrollbars

Any `GUI.Container` or `GUI.Window` supports automated scrolling when content exceeds its bounds.

| Container Property | Values | Description |
|---|---|---|
| `overflow` | `"hidden"`, `"scroll"`, `"auto"` | Sets horizontal and vertical overflow mode. |
| `overflowX` | `"hidden"`, `"scroll"`, `"auto"` | Sets horizontal overflow mode. |
| `overflowY` | `"hidden"`, `"scroll"`, `"auto"` | Sets vertical overflow mode. |

- `"auto"`: Scrollbars appear automatically only when children exceed the container dimensions.
- `"scroll"`: Scrollbars are always visible.
- `"hidden"`: Excess content is clipped with no scrolling.

### Scroll Programmatic Methods

```lua
container:scrollTo(x, y)          -- Scrolls content to exact pixel offset
container:scrollIntoView(child)   -- Ensures the given child element is visible
```

