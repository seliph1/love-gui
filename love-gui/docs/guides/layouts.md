# Layout Engines Guide

`love-gui` includes four layout engines to automate the arrangement and sizing of child elements. This guide explains how each engine works and demonstrates common UI patterns.

---

## 1. Flex Layout (`GUI.layout.Flex`)

The Flex engine is inspired by CSS Flexbox. It arranges elements sequentially along a primary axis (**row** or **column**) and distributes extra space or wraps lines.

### Setting up a Flex Container

```lua
container:setLayout("flex", {
    direction = "column", -- "row" (horizontal) or "column" (vertical)
    gap = 8,              -- spacing between consecutive children in pixels
    padding = 12,         -- inner margin (or { left=10, top=12, right=10, bottom=12 })
    wrap = false,         -- wraps children onto new lines if space runs out
    align = "stretch",    -- cross-axis alignment: "stretch", "start", "center", "end"
    justify = "start",    -- main-axis distribution: "start", "center", "end", "space-between", "space-around"
})
```

### Directives on Children (`child.layoutProps`)

| Property | Description | Example |
|---|---|---|
| `grow` | Proportional growth factor to take up unused space along the main axis. | `layoutProps = { grow = 1 }` |
| `shrink` | Proportional shrink factor when elements overflow. | `layoutProps = { shrink = 0 }` |
| `basis` | Initial base size before growing or shrinking (`number` or `"auto"`). | `layoutProps = { basis = 100 }` |
| `alignSelf` | Overrides the container's `align` for this specific child. | `layoutProps = { alignSelf = "center" }` |

### Sizing (`w`, `h`, `minW`, `maxW`, `minH`, `maxH`) — like CSS

Size is a property **of the element**, not of its parent, so it is written on the element (same as CSS `width`/`height`/`min-width`...). `layoutProps` only holds what depends on the parent's engine (`grow`, `shrink`, `alignSelf`, `margin`, `col`, `row`, `anchors`...). Putting `width`/`height`/`minW`... in `layoutProps` is an error.

| Written on the element | Meaning | CSS |
|---|---|---|
| `w = 120` | Declared width in pixels. On the cross axis it is **not stretched**; on the flex main axis it is the base size (`grow`/`shrink` still apply). | `width: 120px` |
| `w = "auto"` | Fits the content. Not stretched. | `width: fit-content` |
| *(nothing)* | Class default / measured size. Stretched on the cross axis (`align = "stretch"`). | `width: auto` |
| `minW`, `maxW`, `minH`, `maxH` | Limits (the minimum wins). | `min-width`... |

To change a size later use `el:setWidth(v)`, `el:setHeight(v)` or `el:setSize(w, h)` (`nil` returns to "not declared"); do not assign `el.w` directly, because the layout overwrites it with the computed size.

### Auto Sizing (`w = "auto"` / `h = "auto"`)

Widgets containing text (such as `GUI.Label` or `GUI.Button`) or children with dynamic dimensions use `"auto"` sizing to measure their actual content:

```lua
-- Label that automatically sizes its height to fit the text:
panel:add(GUI.Label.new({
    text = "This label automatically computes its required height.",
    wrap = true,
    h = "auto"
}))
```

---

## 2. Grid Layout (`GUI.layout.Grid`)

The Grid engine arranges elements into distinct rows and columns, ideal for forms, dashboards, and calculators.

### Setting up a Grid Container

```lua
container:setLayout("grid", {
    columns = { 100, "1fr", "2fr" }, -- 100px fixed, 1 fraction, 2 fractions
    rows = { 32, "auto", "1fr" },
    gap = 8,                          -- uniform gap between cells
    padding = 10                      -- inner padding
})
```

Column and row unit tokens:
- `number`: Exact pixels (e.g. `120`).
- `"1fr"`, `"2fr"`: Fractional sharing of remaining space after fixed columns.
- `"auto"`: Fits the largest child placed in that column or row.

### Placing Children in the Grid

Children can declare their cell coordinates and spans via `layoutProps`:

```lua
grid:add(GUI.Label.new({
    text = "Span 2 columns",
    layoutProps = { column = 1, row = 1, columnSpan = 2 }
}))

grid:add(GUI.Button.new({
    text = "Cell 3, 1",
    layoutProps = { column = 3, row = 1 }
}))
```

If `column` or `row` is omitted, the grid auto-places the child into the next empty cell from left to right, top to bottom.

---

## 3. Anchors Layout (`GUI.layout.Anchors`)

Pins child elements to the container's edges using fractional anchors (`0.0` to `1.0`) combined with pixel offsets. Ideal for responsive HUD overlays, toolbars pinned to corners, or dialog buttons.

```lua
container:setLayout("anchors")

-- Centered modal panel (300x200):
local box = container:add(GUI.Container.new({
    layoutProps = {
        anchorLeft = 0.5, anchorRight = 0.5,
        anchorTop = 0.5, anchorBottom = 0.5,
        offsetLeft = -150, offsetRight = 150,
        offsetTop = -100, offsetBottom = 100
    }
}))

-- Bottom-right pinned action button:
container:add(GUI.Button.new({
    text = "Settings",
    layoutProps = {
        anchorLeft = 1.0, anchorRight = 1.0,
        anchorTop = 1.0, anchorBottom = 1.0,
        offsetLeft = -110, offsetRight = -10,
        offsetTop = -42, offsetBottom = -10
    }
}))
```

---

## 4. Absolute Layout (`GUI.layout.Absolute`)

The default fallback layout. Children use their manual `x`, `y`, `w`, and `h` properties directly.

---

## 5. Scrolling & Overflow

Any container with a layout engine can enable automated scrolling when its children exceed the visible boundary:

```lua
local scrollPanel = GUI.Container.new({
    w = 320, h = 240,
    overflowY = "auto", -- "auto" (shows scrollbar only when needed) or "scroll" (always)
    clipChildren = true
})
scrollPanel:setLayout("flex", { direction = "column", gap = 8, padding = 10 })
```

Programmatic scroll controls:
- `container:scrollTo(x, y)`: Scrolls to exact pixel position.
- `container:scrollIntoView(child)`: Scrolls until the child element is visible on screen.

---

## Common UI Patterns

### Pattern A: Standard Application Layout (Header + Content + Footer)

```lua
local app = GUI.Container.new({ w = 800, h = 600 })
app:setLayout("flex", { direction = "column" })

-- Top Header
local header = app:add(GUI.Container.new({ h = 40 }))
header:setLayout("flex", { direction = "row", align = "center", padding = 8 })
header:add(GUI.Label.new({ text = "My Application", w = "auto" }))

-- Middle Content Area (grows to fill all available space)
local content = app:add(GUI.Container.new({
    layoutProps = { grow = 1 },
    overflowY = "auto"
}))

-- Bottom Status Bar
local footer = app:add(GUI.StatusBar.new({ h = 24 }))
```

### Pattern B: Sidebar + Main Content

```lua
local mainView = GUI.Container.new({ w = 800, h = 500 })
mainView:setLayout("flex", { direction = "row" })

-- Left Sidebar (fixed 200px width)
local sidebar = mainView:add(GUI.Container.new({ w = 200 }))

-- Right Main Area (expands with grow = 1)
local workspace = mainView:add(GUI.Container.new({ layoutProps = { grow = 1 } }))
```

