# Input & Control Widgets API Reference

This document covers interactive controls for capturing user input:
- [`GUI.TextInput`](#guitextinput) — Single-line text input field
- [`GUI.TextArea`](#guitextarea) — Multi-line text editor with scrolling
- [`GUI.SpinBox`](#guispinbox) — Stepped numeric input field
- [`GUI.Slider`](#guislider) — Continuous or stepped value slider
- [`GUI.Dial`](#guidial) — Rotary knob control
- [`GUI.Checkbox`](#guicheckbox) — Two-state check box
- [`GUI.Radio`](#guiradio) — Mutually exclusive option selector
- [`GUI.Toggle`](#guitoggle) — Animated switch toggle
- [`GUI.Stepper`](#guistepper) — Multi-step wizard indicator
- [`GUI.ColorPicker`](#guicolorpicker) — Visual color selection dialog & widget

---

## `GUI.TextInput`

Single-line text input field supporting selection, clipboard shortcuts (Ctrl+C/X/V), undo/redo (Ctrl+Z/Y), character filtering, and IME virtual keyboards.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `text` | `string` | `""` | Current input text. |
| `placeholder` | `string` | `""` | Ghost placeholder text shown when the field is empty. |
| `password` | `boolean` | `false` | Masks input with bullet characters `•`. |
| `readOnly` | `boolean` | `false` | Allows selection and copying, but disallows editing. |
| `maxLength` | `number` | `nil` | Maximum number of UTF-8 characters allowed. |
| `filter` | `function\|string`| `nil` | Validation filter. Function `fn(char) -> bool` or regex pattern. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ text = string }` | Fired on every keystroke that modifies text. |
| `"submit"` | `{ text = string }` | Fired when the user presses Enter while focused. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `getText()` | `() -> string` | Returns the current text string. |
| `setText(str, silent)`| `(str: string, silent?: boolean)` | Sets the text. If `silent = true`, suppresses the `"change"` event. |
| `insert(str)` | `(str: string)` | Inserts text at the current caret position. |
| `selectAll()` | `()` | Selects all text in the field. |
| `getSelectedText()` | `() -> string` | Returns the currently selected substring. |

### Example

```lua
local input = GUI.TextInput.new({
    placeholder = "Enter your username...",
    maxLength = 24,
    w = 220, h = 32
})
input:on("submit", function(ev)
    print("Submitted username:", ev.text)
end)
```

---

## `GUI.TextArea`

Multi-line text editor supporting line wrapping, vertical scrollbars, and multi-line selection.

### Constructor Props

Inherits from `GUI.TextInput`, plus:

| Prop | Type | Default | Description |
|---|---|---|---|
| `rows` | `number` | `4` | Default vertical row count used for auto-height sizing. |
| `wrap` | `boolean` | `true` | When `true`, lines wrap at the field boundary. |

*Note: In `TextArea`, pressing Enter inserts a newline rather than emitting `"submit"`.*

### Example

```lua
local notes = GUI.TextArea.new({
    placeholder = "Type your notes here...",
    w = 300, h = 120
})
```

---

## `GUI.SpinBox`

A numeric input field with increment/decrement stepper buttons on the right. Clamps input between `min` and `max` and snaps to `step`.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `value` | `number` | `0` | Current numeric value. |
| `min` | `number` | `0` | Minimum allowed value. |
| `max` | `number` | `100` | Maximum allowed value. |
| `step` | `number` | `1` | Increment step per click or arrow key press. |
| `decimals` | `number` | Inferred | Decimal places to display (defaults to decimals in `step`). |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ value = number }` | Fired when the value changes upon confirmation. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `getValue()` | `() -> number` | Returns the current numeric value. |
| `setValue(val, silent)`| `(val: number, silent?: boolean)` | Updates the value, clamped to `[min, max]`. |
| `setRange(min, max, step)`| `(min: number, max: number, step?: number)` | Updates bounds and step. |

### Example

```lua
local spin = GUI.SpinBox.new({
    value = 50,
    min = 0, max = 100, step = 5,
    w = 120, h = 28
})
spin:on("change", function(ev)
    print("New spinbox value:", ev.value)
end)
```

---

## `GUI.Slider`

A linear continuous or stepped value slider supporting horizontal or vertical orientation.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `value` | `number` | `0` | Current value between `min` and `max`. |
| `min` | `number` | `0` | Minimum value. |
| `max` | `number` | `1` | Maximum value. |
| `step` | `number` | `nil` | If set, snaps the thumb to discrete intervals. |
| `orientation` | `string` | `"horizontal"` | Axis: `"horizontal"` or `"vertical"`. |
| `inverted` | `boolean` | `false` | Reverses the direction of min/max values. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ value = number }` | Fired whenever the value changes via dragging or keyboard arrows. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `getValue()` | `() -> number` | Returns the current slider value. |
| `setValue(val, silent)`| `(val: number, silent?: boolean)` | Updates the value. |
| `getFraction()` | `() -> number` | Returns value normalized between `0.0` and `1.0`. |

### Example

```lua
local volumeSlider = GUI.Slider.new({
    value = 0.8,
    min = 0, max = 1,
    w = 160, h = 20
})
volumeSlider:on("change", function(ev)
    audioSource:setVolume(ev.value)
end)
```

---

## `GUI.Dial`

A rotary knob for adjusting numeric values by circular dragging, mouse wheel, or arrow keys.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `value` | `number` | `0` | Initial numeric value. |
| `min` | `number` | `0` | Minimum value. |
| `max` | `number` | `1` | Maximum value. |
| `step` | `number` | `nil` | Snapping step interval. |
| `startAngle` | `number` | `135` | Starting angle in degrees (clockwise from +x axis). |
| `sweep` | `number` | `270` | Angular arc span in degrees (up to 360). |
| `size` | `number` | `48` | Diameter in pixels. |
| `showValue` | `boolean` | `false` | Displays numerical text inside the knob center. |
| `format` | `function` | `nil` | Formatter function `fn(val) -> string` for displayed value. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ value = number }` | Fired when value changes. |

### Example

```lua
local panKnob = GUI.Dial.new({
    value = 0,
    min = -1, max = 1,
    size = 48,
    showValue = true
})
```

---

## `GUI.Checkbox`

Standard checkable box with a label and optional icon.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `text` | `string` | `""` | Label text alongside the box. |
| `checked` | `boolean` | `false` | Initial check state. |
| `icon` | `string` | `nil` | Optional icon placed next to text. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ value = boolean }` | Fired when checked state toggles. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `setChecked(checked, silent)` | `(checked: boolean, silent?: boolean)` | Sets the check state. |
| `isChecked()` | `() -> boolean` | Returns true if checked. |
| `toggle()` | `()` | Flips the checked state. |

### Example

```lua
local cb = GUI.Checkbox.new({ text = "Enable VSync", checked = true })
cb:on("change", function(ev)
    love.window.setVSync(ev.value and 1 or 0)
end)
```

---

## `GUI.Radio`

Mutually exclusive radio selector button. Selecting one radio button automatically unchecks any siblings with the same `group` name.

### Constructor Props

Inherits from `GUI.Checkbox`, plus:

| Prop | Type | Default | Description |
|---|---|---|---|
| `group` | `string` | `"default"` | Group identifier string for mutual exclusivity. |

### Example

```lua
panel:add(GUI.Radio.new({ text = "Low Quality", group = "gfx", checked = false }))
panel:add(GUI.Radio.new({ text = "Medium Quality", group = "gfx", checked = true }))
panel:add(GUI.Radio.new({ text = "High Quality", group = "gfx", checked = false }))
```

---

## `GUI.Toggle`

An animated iOS-style switch toggle button.

### Constructor Props

Same API and events as `GUI.Checkbox` (`text`, `checked`, `"change"`).

### Example

```lua
local toggle = GUI.Toggle.new({ text = "Dark Mode", checked = true })
toggle:on("change", function(ev)
    gui:setTheme(ev.value and "dark" or "light")
end)
```

---

## `GUI.Stepper`

A step progress wizard showing a horizontal sequence of milestones. Completed steps show checkmarks.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `steps` | `table` | `{}` | Array of step titles (strings or `{ text, error }`). |
| `current` | `number` | `1` | 1-based index of the currently active step. |
| `clickable` | `string\|boolean`| `"completed"` | Allowed step navigation: `"completed"` (default), `"all"`, or `false`. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ index = number, item = any }` | Fired when active step changes. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `getCurrent()` | `() -> number` | Returns the current 1-based step index. |
| `setCurrent(idx, silent)`| `(idx: number, silent?: boolean)` | Changes the active step. |
| `next()` | `() -> boolean` | Advances to the next step. |
| `prev()` | `() -> boolean` | Moves back to the previous step. |

---

## `GUI.ColorPicker`

Full-featured color selection palette with saturation/value plane, hue/alpha sliders, RGB/Hex text inputs, and a swatch history.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `color` | `table` | `{ 1, 1, 1, 1 }` | Current color `{ r, g, b, a }` (0.0 to 1.0). |
| `alpha` | `boolean` | `true` | Whether the alpha slider and field are enabled. |
| `fields` | `boolean` | `true` | Shows numeric RGB/Hex text fields. |
| `showOld` | `boolean` | `true` | Shows comparison swatch of old vs new color. |
| `palette` | `table` | `nil` | Array of preset color swatches. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"change"` | `{ color = table, hex = string }` | Fired when the color is modified. |

### Static Modal Helper

```lua
GUI.ColorPicker.show(gui, {
    color = { 0.2, 0.6, 1.0, 1 },
    onConfirm = function(color)
        print("Picked color:", color[1], color[2], color[3])
    end
})
```

