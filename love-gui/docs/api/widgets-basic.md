# Basic & Display Widgets API Reference

This document covers basic visual, informational, and simple interactive widgets:
- [`GUI.Label`](#guilabel) — Static and styled text display
- [`GUI.Button`](#guibutton) — Push button with icons and action events
- [`GUI.ImageButton`](#guiimagebutton) — Button with image/sprite quads, toggle states, and tints
- [`GUI.Badge`](#guibadge) — Status pill, numerical tag, or chip
- [`GUI.Separator`](#guiseparator) — Visual dividing line
- [`GUI.Image`](#guiimage) — Texture rendering with shader and fit options
- [`GUI.ImageViewer`](#guiimageviewer) — Interactive pannable and zoomable image view
- [`GUI.Tooltip`](#guitooltip) — Hover popup tips
- [`GUI.Toast`](#guitoast) — Non-blocking notification banner

---

## `GUI.Label`

Renders text with optional alignment, word wrapping, icon prefix, and color markup tags.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `text` | `string` | `""` | Text string to display. |
| `align` | `string` | `"left"` | Horizontal text alignment: `"left"`, `"center"`, `"right"`. |
| `wrap` | `boolean` | `false` | When `true`, automatically wraps long text to the element's width. |
| `markup` | `boolean` | `false` | Enables BBCode-style color tags: `[color=#ff8800]text[/color]` or `[color=red]text[/color]`. |
| `icon` | `string` | `nil` | Icon name from built-in icon atlas (e.g. `"accept"`, `"folder"`). |
| `iconPosition` | `string` | `"left"` | Position of the icon: `"left"` or `"right"`. |
| `iconSize` | `number` | `16` | Display size of the icon in pixels. |
| `color` | `table` | `nil` | Text color `{ r, g, b, a }` override. Defaults to theme `fg`. |
| `font` | `love.Font` | `nil` | Font override for this label. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setText(text)` | `(text: string)` | Updates the label's text. Triggers layout recalculation if sizing is auto. |
| `getText()` | `() -> string` | Returns the current text string. |
| `setIcon(icon)` | `(icon: string\|nil)` | Changes or clears the icon. |

### Example

```lua
-- Simple auto-height label with color markup
local title = GUI.Label.new({
    text = "Status: [color=#00ff88]ONLINE[/color]",
    markup = true,
    layoutProps = { height = "auto" }
})
```

---

## `GUI.Button`

Standard interactive push button. Emits the `"action"` event on click or Enter/Space press.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `text` | `string` | `""` | Button label text. |
| `icon` | `string` | `nil` | Icon name (e.g. `"disk"`, `"cross"`, `"folder"`). |
| `iconPosition` | `string` | `"left"` | Position of the icon: `"left"` or `"right"`. |
| `iconSize` | `number` | `16` | Icon dimension in pixels. |
| `align` | `string` | `"center"` | Alignment of the button contents: `"left"`, `"center"`, `"right"`. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"action"` | `{}` | Fired when the button is clicked by mouse or activated via keyboard. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setText(text)` | `(text: string)` | Updates the button label. |
| `getText()` | `() -> string` | Returns the button label. |
| `setIcon(icon)` | `(icon: string\|nil)` | Updates the button icon. |
| `activate()` | `()` | Programmatically triggers the button's `"action"` event (if enabled). |

### Example

```lua
local saveBtn = GUI.Button.new({
    text = "Save File",
    icon = "disk",
    w = 120, h = 32
})
saveBtn:on("action", function()
    print("Saving project...")
end)
```

---

## `GUI.ImageButton`

Specialized button displaying a `love.graphics.Image` or `love.graphics.Quad` with per-state visuals, toggle/tool capability, state tints, and optional labels.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `image` | `love.Image\|string` | `nil` | Base image or file path. |
| `quad` | `love.Quad` | `nil` | Base Quad for texture atlas spritesheets. |
| `images` | `table` | `nil` | State images: `{ normal, hover, pressed, disabled, checked }`. |
| `quads` | `table` | `nil` | State quads: `{ normal, hover, pressed, disabled, checked }`. |
| `tints` | `table` | `nil` | State tints: `{ normal, hover, pressed, disabled, checked }`. |
| `tint` | `table` | `{1, 1, 1, 1}` | Base tint color. |
| `filter` | `string` | `nil` | Image filter: `"linear"` or `"nearest"`. |
| `fit` | `string` | `"contain"` | Image fitting mode: `"none"`, `"contain"`, `"cover"`, `"stretch"`. |
| `align` | `string` | `"center"` | Alignment: `"center"`, `"start"`, `"end"`. |
| `toggle` | `boolean` | `false` | When `true`, clicking toggles `checked` state (tool button mode). |
| `checked` | `boolean` | `false` | Initial active/checked state for toggle buttons. |
| `text` | `string` | `""` | Optional text label. |
| `textPosition` | `string` | `"bottom"` | Label position: `"bottom"`, `"right"`, `"top"`, `"left"`. |
| `iconGap` | `number` | `4` | Spacing between image and text in pixels. |
| `transparent` | `boolean` | `false` | When `true`, does not draw default button background/border. |
| `padding` | `number` | `4` | Inner padding in pixels. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"action"` | `{ checked: boolean }` | Fired when activated via click, Enter, or Space. |
| `"change"` | `{ value: boolean }` | Fired when toggle state changes (`toggle = true`). |

### Example

```lua
-- Toggle tool button with sprite
local brushBtn = GUI.ImageButton.new({
    image = brushImage,
    toggle = true,
    checked = true,
    text = "Brush",
    textPosition = "bottom",
    padding = 6
})
brushBtn:on("change", function(ev)
    print("Brush active:", ev.value)
end)
```

---

## `GUI.Badge`

Compact chip, numerical counter, or status pill with presets, colors, and an optional close button.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `text` | `string` | `nil` | Tag label text. |
| `count` | `number` | `nil` | Numerical count. If `maxCount` is set and `count > maxCount`, renders as `"{maxCount}+"`. |
| `maxCount` | `number` | `99` | Maximum number displayed before truncating with a `+`. |
| `kind` | `string` | `"default"` | Color preset: `"default"`, `"primary"`, `"success"`, `"warning"`, `"danger"`, `"info"`. |
| `variant` | `string` | `"filled"` | Visual style: `"filled"`, `"subtle"`, `"outline"`. |
| `dot` | `boolean` | `false` | When `true`, renders as a small circular indicator dot. |
| `pill` | `boolean` | `true` | When `true`, uses fully rounded pill ends. |
| `closable` | `boolean` | `false` | Displays a small `x` close button on the right. |
| `icon` | `string` | `nil` | Icon displayed inside the badge. |
| `color` | `table` | `nil` | Custom background base color `{ r, g, b, a }`. |
| `textColor` | `table` | `nil` | Custom text color `{ r, g, b, a }`. |
| `clickable` | `boolean` | `false` | When `true`, gains hover states and emits `"action"`. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"action"` | `{}` | Fired when clicked (if `clickable = true`). |
| `"close"` | `{}` | Fired when the close icon is clicked. |

### Example

```lua
-- Unread notification badge
local unreadBadge = GUI.Badge.new({
    count = 128,
    maxCount = 99,
    kind = "danger",
    variant = "filled"
}) -- Displays "99+" in a red pill
```

---

## `GUI.Separator`

A horizontal or vertical visual divider line. Transparent to mouse events.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `vertical` | `boolean` | `false` | When `true`, renders as a vertical bar; otherwise horizontal. |
| `thickness` | `number` | `1` | Line thickness in pixels. |

### Example

```lua
-- Horizontal divider in a column Flex layout:
panel:add(GUI.Separator.new({ layoutProps = { width = "100%" } }))
```

---

## `GUI.Image`

Displays a LÖVE texture with scaling, cropping, filtering, and custom shader support.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `image` | `love.Image` | `nil` | Preloaded LÖVE image object. |
| `path` | `string` | `nil` | Filesystem path loaded via `love.graphics.newImage`. |
| `filter` | `string` | `nil` | Texture filter: `"linear"` or `"nearest"` (ideal for pixel art). |
| `region` | `table` | `nil` | Sub-rectangle `{ x, y, w, h }` for sprite sheets or atlases. |
| `fit` | `string` | `"stretch"` | Scaling mode: `"stretch"`, `"contain"`, `"cover"`, `"none"`. |
| `align` | `string` | `"center"` | Alignment inside the element box: `"center"`, `"start"`, `"end"`. |
| `tint` | `table` | `nil` | Color tint `{ r, g, b, a }` applied during drawing. |
| `shader` | `love.Shader` | `nil` | Custom shader applied to this image only. |
| `uniforms` | `table\|function` | `nil` | Shader uniforms sent every frame. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setImage(image)` | `(image: love.Image\|string)` | Replaces the displayed image. |
| `setRegion(rect)` | `(rect: table\|nil)` | Updates the atlas region rectangle `{ x, y, w, h }`. |

### Example

```lua
local portrait = GUI.Image.new({
    path = "assets/hero.png",
    filter = "nearest",
    fit = "contain",
    w = 64, h = 64
})
```

---

## `GUI.ImageViewer`

Extends `GUI.Image` with interactive user controls: wheel zoom, pinch-to-zoom, and mouse drag panning.

### Constructor Props

Inherits all props from `GUI.Image`, plus:

| Prop | Type | Default | Description |
|---|---|---|---|
| `zoomable` | `boolean` | `true` | Enables interactive zooming and dragging. |
| `zoom` | `number` | `1` | Initial zoom multiplier. |
| `minZoom` | `number` | `0.1` | Minimum zoom level. |
| `maxZoom` | `number` | `10.0` | Maximum zoom level. |

### Example

```lua
local viewer = GUI.ImageViewer.new({
    path = "assets/world_map.png",
    w = 600, h = 400
})
```

---

## `GUI.Tooltip`

Popup hint that appears when the user hovers over an element for a specified duration.

### Usage Helper

```lua
-- Attaches a tooltip to any existing element:
GUI.Tooltip.attach(myButton, "Click to save changes (Ctrl+S)", { delay = 0.5 })
```

---

## `GUI.Toast`

Non-blocking floating notification banner that fades in, stacks neatly, and auto-dismisses after a timeout.

### Usage Helper

```lua
GUI.Toast.show(gui, "Settings saved successfully!", {
    kind = "success",        -- "info" | "success" | "warning" | "error"
    duration = 3.0,          -- seconds before auto-dismiss (0 = stay until clicked)
    position = "bottom-right"-- "bottom-right", "bottom-left", "top-right", "top-left", "top", "bottom"
})
```

