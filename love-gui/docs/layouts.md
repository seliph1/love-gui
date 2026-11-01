# Layouts

Without an engine, children keep their `x, y, w, h` as defined (manual positioning). A container can be
given an engine that computes the box of the visible children:

```lua
local GUI = require("love-gui")
local Flex = GUI.layout.Flex

panel:setLayout(Flex.new({ direction = "column", gap = 6, padding = 8 }))
panel:add(header)                                   -- its own height (h = 30)
panel:add(content); content:setLayoutProps({ grow = 1 })
panel:add(footer)
```

Equivalent shortcuts (the engine is created with `Engine.new(opts)`; `setLayout` returns the element
itself): `panel:setLayout("flex", { ... })` or `panel:flex({ ... })`. The accepted names are
`"flex"`, `"grid"`, `"anchors"` and `"absolute"` (also `panel:grid{}`, `panel:anchors{}`,
`panel:absolute{}`); custom engines are still passed as an object.

The **container**'s configuration lives in the engine; each **child**'s configuration lives in
`child.layoutProps` (or `child:setLayoutProps{...}`, which invalidates the layout). After changing
engine fields, call `container:invalidateLayout()`.

## Size

- `el:setSize(w, h)` sets the **requested** size. The layout may overwrite `el.w/h`, but the request
  is preserved (`_prefW/_prefH`), so resizing the parent back reproduces the same result. **Use
  `setSize`, do not assign `el.w` directly.**
- `layoutProps.width/height`: a number (fixed) or `"auto"` (measures the content: the element's
  `measureSelf()` or `engine:measure`, including padding).
- `minW/maxW/minH/maxH`: limits; if they conflict, the minimum wins.
- `el:getPreferredSize()` returns the desired size, already clamped.
- Invisible children do not take part. Positions and borders are rounded to whole pixels (by the
  edges, so there are no gaps between neighbors).

## Engines

| Engine | Use |
|---|---|
| `Absolute` | Keeps `x, y`; only adjusts the size of those with `layoutProps`. Measures the envelope of the children. |
| `Anchors` | `layoutProps.anchors = {left, top, right, bottom}` (px to the edge). Two opposite anchors stretch; one keeps the size; none keeps the position. Option `padding`. |
| `Flex` | Options: `direction` (`"row"`/`"column"`), `gap`, `padding`, `justify` (`start/center/end/between/around`), `align` (`start/center/end/stretch`, default `stretch`), `wrap` (`true`/`"wrap"`: breaks into new rows, or columns in `column`, when the child does not fit; default no wrap), `crossGap` (space between rows, default `gap`) and `alignContent` (`start/center/end/stretch`, position of the rows on the cross axis, default `start`). With `wrap`, `grow`/`shrink`/`justify` apply per row and `align` acts inside the row's height; a child larger than the row stays alone and shrinks. With an automatic height, the container measures the rows using the current width. Child: `grow`, `shrink` (default 1), `alignSelf`, `margin`. |
| `Grid` | Options: `columns`, `rows`, `gap`/`colGap`/`rowGap`, `padding`. Tracks: number, `"auto"`, `"Nfr"`. Child: `col`, `row`, `colSpan`, `rowSpan`, `halign`/`valign`, `margin`. |

`padding` and `margin` accept a number or `{left, top, right, bottom}`.

## Box model

An element's `w`/`h` is always the outer box (like `box-sizing: border-box`; there is no `content-box`).
From outside in: **margin** (outside `w/h`, applied by the parent's layout), **border**, **padding**, **content**.

| Property | Where | Effect |
|---|---|---|
| `borderWidth` | element | Reserves space inside the container and clips the children (`clipChildren`, hit-test) inside the border. It is also the drawn `borderWidth` (instance style precedence). |
| `padding` | element | Space between the border and the children. It takes precedence over the engine's `padding` (which still works as a shortcut). |
| `margin` | element | Outer space; takes precedence over `layoutProps.margin`. Applies in Flex, Grid and Anchors (pushes the child away from each declared anchor); ignored in Absolute. |

API: `el:setPadding(v)`, `el:setBorderWidth(v)`, `el:setMargin(v)` (they invalidate the layout),
`el:getInsets()` (border + padding), `el:getContentRect()` / `el:getGlobalContentRect()` and `el:getClipRect()`.
The engines' `measure`/`"auto"` size include border and padding.

Limitations: borders and paddings that come only from the theme (`styles.panel.borderWidth`) still take no
space (only values set on the element enter the layout, so as not to change existing interfaces); no margin
collapsing; with scrollable `overflow` the bars sit over the border; widgets with internal style padding
(Button, Dropdown...) expect a numeric `padding`.

### Flex

The base size on the main axis is the preferred one. Leftover space is divided by `grow`; missing
space shrinks by `shrink × base`; min/max lock the item and the difference is redistributed.
On the cross axis, `stretch` only applies if the child does **not** declare a size on that axis in
`layoutProps` (a constructor `w`/`h` does not prevent stretching — declare `layoutProps.height = n`,
or use `align = "start"`).

### Grid

Children without `col/row` take the first free cell (reading order, filling holes). Rows beyond `rows`
are `"auto"`. Limitations: spans > 1 do not contribute to `"auto"` tracks; in measurement mode
(`"auto"` on the container), `fr` tracks are worth the largest preferred size of the children.

## Scrolling (`overflow`)

Equivalent to CSS's `overflow`, on a `Container` (including `win.content`): `overflow =
"visible" | "hidden" | "auto" | "scroll"`, with `overflowX`/`overflowY` per axis and
`container:setOverflow(x, y)` after creation. With `"auto"`/`"scroll"` the layout engine receives the
size of the **content** on the scrollable axis, `max(engine:measure(), visible area)`; so the children
are not compressed by Flex's `shrink`: they keep their size and relative position and the container
gains bars (`auto`: only if it does not fit; each bar takes space from the other axis). Without an
engine, the content is the box that encloses the children. `"hidden"` only clips; `"visible"` is the
default (the `Container` still clips through `clipChildren`).

- Scrolling is `scrollX/scrollY`, an offset the core applies to the global position, drawing and
  hit-testing of the children (`Element:getGlobalPosition`, `draw`, `Input:hitTest`). Any element can
  use it; the `Container` computes and clamps the values. Scrolling does not invalidate the layout.
- API: `scrollTo(x, y)`, `scrollBy(dx, dy)`, `scrollIntoView(el)`, `getScrollRange()`; event
  `"scroll"` (`ev.x`, `ev.y`).
- Wheel: vertical; `Shift`+wheel (or a container with only the X axis) scrolls horizontally. At the
  limit, the event goes up to the scrollable parent.
- The bars are internal children (`_barV`, `_barH`) with `layoutIgnore = true`, kept on top.
  `layoutIgnore` works for any child: the engine ignores it (like `position: absolute`).
- Many children: with `Container.indexThreshold` (64) children or more, the container indexes the
  children (`core/spatial.lua`, grid hash, rebuilt on every layout) and draws and hit-tests only those
  that cross the visible area, keeping the stacking order. While the layout is dirty (a child moved/added/
  removed), it falls back to the full walk, so it is always correct; changing `x/y/w/h` directly, without
  `setPosition/setSize`, does not invalidate and leaves the index stale until the next layout. `update`
  is not filtered. Measurements in `docs/performance.md`.
- Limitations: the bars sit over the container's border (no inset); Tab focus does not scroll to the
  element by itself (use `scrollIntoView`); `List`/`Tree`/`Table`/`ListView` keep their own (virtualized)
  scrolling.

## Cycle and invalidation

`Element:layout()` applies the engine and then `layoutSelf()`, top-down, only on dirty elements. The
engines use `Element:_setBounds`, which does **not** invalidate the ancestors (the parent is in the
middle of its own layout) and only dirties the child if its size changed — this avoids a perpetual
relayout. `setSize`, `add/remove`, `setVisible`, `setLayout` and `setLayoutProps` invalidate.

## Declarative DSL and Layout Loader (`core/dsl.lua`)

Screens and widget trees can be declared as pure Lua tables or loaded from `.lua`, `.json`, or `.jsonc`
files, separating screen structure from game logic:

```lua
local GUI = require("love-gui")
local gui = GUI.new({ theme = "dark" })

local state = { username = "Player1", volume = 0.8, fullscreen = true }

local win, refs = gui:build({
    "Window",
    id = "settingsWin",
    title = "Settings",
    w = 320, h = 240,
    layout = "vbox",
    padding = 12,
    gap = 8,
    shortcuts = { ["ctrl+s"] = "onSave" },
    { "Label", text = "Profile & Audio", h = "auto" },
    { "TextInput", id = "userInput", bind = "username", h = 26 },
    { "Slider", id = "volSlider", bind = "volume", min = 0, max = 1, h = 24 },
    { "Checkbox", id = "fsCheck", bind = "fullscreen", text = "Fullscreen", h = 22 },
    {
        type = "HBox",
        gap = 8, h = 30,
        children = {
            { "Button", id = "saveBtn", text = "Save", class = "primary", grow = 1, onAction = "onSave" },
            { "Button", text = "Reset", w = 80, onAction = "onReset" },
        },
    },
}, {
    state = state,
    handlers = {
        onSave = function(ev, el, r)
            print("Saved:", state.username, state.volume, state.fullscreen)
        end,
        onReset = function(ev, el, r)
            r.settingsWin:setValues({ username = "Default", volume = 0.5, fullscreen = false })
        end,
    },
})
```

### Main features

- **Entry points:** `gui:build(spec, opts)`, `gui:fromJSON(jsonStr, opts)`, `gui:loadLayout(path, opts)` (or `Element:build`, `Element:loadLayout`, `GUI.build`, `GUI.fromJSON`, `GUI.loadLayout`).
- **Shorthand structural types:** `"VBox"` / `"Column"`, `"HBox"` / `"Row"`, `"Grid"`, `"Panel"` / `"Box"`, `"ScrollBox"` / `"ScrollView"`, `"Spacer"`, and `"Include"` (`{ type = "Include", src = "sub.json" }`).
- **Layout shorthands:** `layout = "vbox" | "hbox" | "row" | "column" | "flex" | "grid" | "anchors" | "absolute"` or a table `{ type = "flex", direction = "column", gap = 8 }`. Child `layoutProps` keys (`grow`, `shrink`, `alignSelf`, `col`, `row`, `colSpan`, `rowSpan`, `anchors`, `w = "auto"`, `h = "auto"`) can be written directly on the node.
- **Event binding:** `onAction = "handlerName"` (or function), `on = { click = "handlerName" }`, or `events = { ... }`. Resolved against `opts.handlers`, `opts.controller` (called as `controller:fn(ev, el, refs)`), or functions in `opts`.
- **Two-way state binding (`bind`):** `bind = "key"` or `bind = "nested.path"` initializes the widget from `opts.state` and updates `opts.state` whenever the widget emits `"change"`. Batch read/write via `el:getValues()` and `el:setValues(tbl, silent)`.
- **Queries:** `el:getById("id")` (or `refs.id`) and CSS-like selectors `el:query("#id")`, `el:query(".class")`, `el:query("Button.primary")`, `el:queryAll("#panel Button")`.
- **Custom components:** `GUI.registerComponent(name, fnOrTemplateTable)`.

## Pending

Spans on `auto` tracks, relative (fractional) anchors, negative margins.
