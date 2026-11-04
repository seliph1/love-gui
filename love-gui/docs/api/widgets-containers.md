# Containers & Structural Widgets API Reference

This document covers layout containers, virtualized row presenters, scrollbars, and multi-view controllers:
- [`GUI.Container`](#guicontainer) — Base panel with layout, clipping, and scrolling
- [`GUI.RowView`](#guirowview) — Virtualized high-performance row container
- [`GUI.Scrollbar`](#guiscrollbar) — Standalone or embedded scrollbar control
- [`GUI.Accordion`](#guiaccordion) — Collapsible accordion panels with animations
- [`GUI.Carousel`](#guicarousel) — Slide presentation view with touch swiping
- [`GUI.Tabs`](#guitabs) — Tabbed multi-page view container

---

## `GUI.Container`

The foundational container for organizing child elements, applying layout engines, and managing clipping and scrolling.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `clipChildren` | `boolean` | `true` | Scissor clips child rendering to the container bounds. |
| `transparent` | `boolean` | `false` | When `true`, does not paint a background rectangle. |
| `overflow` | `string` | `"hidden"` | Overflow scrolling mode: `"hidden"`, `"scroll"`, `"auto"`. |
| `overflowX` | `string` | `"hidden"` | Horizontal overflow mode. |
| `overflowY` | `string` | `"hidden"` | Vertical overflow mode. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setLayout(engine, opts)` | `(engine: string\|table, opts?: table)` | Applies a layout engine (`"flex"`, `"grid"`, `"anchors"`, `"absolute"`). |
| `add(child)` | `(child: Element) -> child` | Appends a child element. |
| `remove(child)` | `(child: Element) -> child` | Removes a child element. |
| `scrollTo(x, y)` | `(x: number, y: number)` | Scrolls internal viewport to pixel coordinates. |
| `scrollIntoView(child)` | `(child: Element)` | Scrolls until the specified child is within view. |

### Example

```lua
local scrollBox = GUI.Container.new({
    w = 300, h = 200,
    overflowY = "auto"
})
scrollBox:setLayout("flex", { direction = "column", gap = 8 })
for i = 1, 50 do
    scrollBox:add(GUI.Label.new({ text = "Item " .. i, layoutProps = { height = 24 } }))
end
```

---

## `GUI.RowView`

A high-performance virtualized row presenter. Only instantiates and renders elements that are currently visible within the scrolling viewport, allowing smooth display of 10,000+ items.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `rowHeight` | `number` | `28` | Fixed height of each row in pixels. |
| `items` | `table` | `{}` | Array of item data tables or strings. |
| `renderRow` | `function` | `nil` | Factory function `fn(item, index, rowElement)` to populate row UI. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setItems(items)` | `(items: table)` | Updates the data item list and refreshes visible rows. |
| `scrollToRow(idx)` | `(idx: number)` | Scrolls immediately to bring row index into view. |

---

## `GUI.Scrollbar`

Custom scrollbar component for manual scroll binding or custom controls.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `orientation` | `string` | `"vertical"` | `"vertical"` or `"horizontal"`. |
| `value` | `number` | `0` | Current scroll offset. |
| `min` | `number` | `0` | Minimum scroll value. |
| `max` | `number` | `100` | Maximum scroll value. |
| `visibleRange`| `number` | `20` | Size of the visible viewport (determines thumb size). |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ value = number }` | Fired when the scrollbar value changes. |

---

## `GUI.Accordion`

A stack of collapsible sections with animated expand/collapse headers.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `multiple` | `boolean` | `false` | When `false`, opening one section automatically collapses others. |
| `collapsible`| `boolean` | `true` | Allows collapsing all sections so none are open. |
| `duration` | `number` | `0.18` | Animation duration in seconds (0 = instant). |
| `gap` | `number` | `0` | Pixel gap between section blocks. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `addSection(title, content, opts)` | `(title: string, content: Element, opts?: table) -> Element` | Adds a new collapsible section. `opts: { open, height, icon }`. |
| `removeSection(idx, destroy)` | `(idx: number, destroy?: boolean)` | Removes section at 1-based index. |
| `setOpen(idx, open, animated)` | `(idx: number, open: boolean, animated?: boolean)` | Opens or closes section. |
| `toggle(idx)` | `(idx: number)` | Toggles open/closed state. |
| `isOpen(idx)` | `(idx: number) -> boolean` | Returns true if the section is expanded. |
| `expandAll()` | `()` | Expands all sections (if `multiple = true`). |
| `collapseAll()`| `()` | Collapses all sections. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"toggle"` | `{ index = number, open = boolean }` | Fired when a section opens or closes. |

### Example

```lua
local acc = GUI.Accordion.new({ w = 320, layoutProps = { height = "auto" } })

local general = acc:addSection("General Settings", GUI.Container.new({ transparent = true }), { open = true })
general:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
general:add(GUI.Checkbox.new({ text = "Auto-save on exit" }))

local audio = acc:addSection("Audio", GUI.Container.new({ transparent = true }))
audio:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
audio:add(GUI.Slider.new({ value = 0.7, h = 20 }))
```

---

## `GUI.Carousel`

Slide presentation container with touch flick swiping, bottom indicator dots, navigation arrows, and optional autoplay.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `autoplay` | `boolean` | `false` | Automatically cycles through slides. |
| `interval` | `number` | `4.0` | Seconds between autoplay transitions. |
| `loop` | `boolean` | `true` | Loops back to the first slide upon reaching the end. |
| `indicators` | `boolean` | `true` | Shows dot page indicators at the bottom. |
| `arrows` | `boolean` | `false` | Displays left/right navigation arrow buttons. |
| `duration` | `number` | `0.35` | Slide transition duration in seconds. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `addSlide(el, idx)` | `(el: Element, idx?: number) -> Element` | Adds an element as a slide. |
| `removeSlide(idx, destroy)`| `(idx: number, destroy?: boolean)` | Removes slide at index. |
| `select(idx, animated)` | `(idx: number, animated?: boolean)` | Navigates to the specified slide. |
| `next()` | `()` | Advances to next slide. |
| `prev()` | `()` | Returns to previous slide. |
| `getIndex()` | `() -> number` | Returns the current slide index. |
| `play()` | `()` | Starts autoplay. |
| `pause()` | `()` | Pauses autoplay. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ index = number }` | Fired when active slide index changes. |

---

## `GUI.Tabs`

Multi-page tabbed interface with tab headers, closable tabs, icons, and keyboard arrow navigation.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `tabPosition` | `string` | `"top"` | Tab bar position: `"top"` or `"bottom"`. |
| `closable` | `boolean` | `false` | Shows a close `x` button on each tab by default. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `addTab(title, content, idx, icon)`| `(title: string, content: Element, idx?: number, icon?: string) -> Element` | Adds a tab with title and content. |
| `removeTab(idx, destroy)` | `(idx: number, destroy?: boolean)` | Removes tab at index. |
| `selectTab(idx)` | `(idx: number)` | Switches active tab. |
| `getTab(idx)` | `(idx: number) -> Element` | Returns content element of tab. |
| `getCurrentIndex()` | `() -> number` | Returns currently active tab index. |
| `setTabTitle(idx, title)` | `(idx: number, title: string)` | Updates tab title text. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ index = number, title = string }` | Fired when user selects a different tab. |
| `"tabclose"`| `{ index = number }` | Fired when a tab's close button is clicked. |

### Example

```lua
local tabs = GUI.Tabs.new({ w = 400, h = 300 })

local codeTab = GUI.Container.new({ transparent = true })
codeTab:add(GUI.Label.new({ text = "Code view..." }))
tabs:addTab("Editor", codeTab, nil, "page_white_code")

local previewTab = GUI.Container.new({ transparent = true })
previewTab:add(GUI.Label.new({ text = "Preview output..." }))
tabs:addTab("Preview", previewTab, nil, "eye")
```

