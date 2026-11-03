# Events & Input System Guide

`love-gui` features a unified event dispatch pipeline for mouse, keyboard, gamepad, and touch inputs with event bubbling, mouse capture, and semantic event emissions.

---

## The Event Dispatch Pipeline

When an input callback (such as `love.mousepressed`) occurs:

1. **Hit Testing**: `love-gui` traverses the active element tree from top to bottom (respecting z-index and clipping boundaries) to find the deepest `hittable` element under the cursor (`target`).
2. **Dispatch & Bubbling**: An `Event` object is constructed and dispatched to the `target`. Unless bubbling is cancelled, the event bubbles upwards through its `parent` chain to the root.
3. **Consumption**: If an element handles the event or calls `ev:stopPropagation()`, the event halts bubbling.

```
       Mouse Click on Button inside Panel inside Window
                             │
                             ▼
  Target: Button  ──(bubbles)─►  Panel  ──(bubbles)─►  Window
 (handler runs)                (handler runs)        (handler runs)
```

---

## Event Registration (`on` / `off` / `emit`)

Attach listeners using `element:on(eventType, callback)`:

```lua
local btn = GUI.Button.new({ text = "Click Me" })

-- Listen for the high-level semantic "action" event:
local unbind = btn:on("action", function(ev)
    print("Button activated!")
end)

-- Remove the listener when no longer needed:
btn:off("action", unbind)

-- Custom event emission:
btn:emit("myCustomEvent", { data = 123 })
```

---

## Event Object Structure (`ev`)

All event callbacks receive an `Event` object containing:

| Field | Type | Description |
|---|---|---|
| `type` | `string` | The event name (e.g. `"click"`, `"mousedown"`, `"keydown"`). |
| `target` | `GUI.Element` | The initial element that received the event. |
| `currentTarget`| `GUI.Element` | The element whose listener is currently executing. |
| `x`, `y` | `number` | Screen/global mouse coordinates. |
| `lx`, `ly` | `number` | Local mouse coordinates relative to `currentTarget`. |
| `button` | `number` | Mouse button (1 = left, 2 = right, 3 = middle). |
| `key` | `string` | Keyboard key name (e.g. `"return"`, `"escape"`, `"a"`). |
| `scancode` | `string` | Physical keyboard scancode. |
| `isrepeat` | `boolean` | Whether keypress is repeated from being held. |
| `text` | `string` | UTF-8 text string (for `"textinput"` and text `"change"`). |
| `value` | `any` | Value payload (for semantic `"change"` events). |

### Halting Bubbling

Call `ev:stopPropagation()` to prevent the event from bubbling to parent containers:

```lua
panel:on("mousedown", function(ev)
    ev:stopPropagation() -- Prevents window underneath from catching the mousedown
end)
```

---

## Event Catalog

### 1. Mouse Events

| Event | Description |
|---|---|
| `"mousedown"` | Mouse button pressed down over element. |
| `"mouseup"` | Mouse button released over element. |
| `"mousemove"` | Mouse moved within element boundaries (`ev.dx`, `ev.dy`). |
| `"click"` | Full click cycle completed (mousedown + mouseup on same element). |
| `"dblclick"` | Double click performed within double-click time window. |
| `"contextmenu"` | Right mouse button click or Menu key pressed. |
| `"wheel"` | Mouse wheel scrolled (`ev.dx`, `ev.dy`). |
| `"mouseenter"` | Cursor entered the element's bounding box. |
| `"mouseleave"` | Cursor exited the element's bounding box. |

### 2. Mouse Capturing

When an interactive control (like a `Slider` or `ScrollBar`) is dragged, the mouse might leave the widget's bounds. Mouse capturing ensures all subsequent mouse events continue to route to the widget until released:

```lua
function MySlider:handleEvent(ev)
    if ev.type == "mousedown" and ev.button == 1 then
        self.dragging = true
        self:captureMouse() -- Directs all mousemove/mouseup to self
        return true
    elseif ev.type == "mouseup" and self.dragging then
        self.dragging = false
        self:releaseMouse() -- Restores standard routing
        return true
    end
end
```

### 3. Keyboard Events

Elements with `focusable = true` receive keyboard events when active:

| Event | Description |
|---|---|
| `"keydown"` | Key pressed down. |
| `"keyup"` | Key released. |
| `"textinput"` | Character text received (respects IME and modifier keys). |
| `"focus"` | Element gained keyboard focus. |
| `"blur"` | Element lost keyboard focus. |

### 4. Semantic Events

High-level events emitted by specific widgets:

| Event | Emitting Widgets | Payload |
|---|---|---|
| `"action"` | `Button`, `Badge` (clickable), `Toolbar` | `{}` |
| `"change"` | `Slider`, `Dial`, `Checkbox`, `Radio`, `Toggle`, `SpinBox`, `Dropdown`, `TextInput` | `{ value = ... }` or `{ text = ... }` |
| `"submit"` | `TextInput`, `ComboBox` | `{ text = ... }` |
| `"select"` | `List`, `Table`, `Tree`, `Breadcrumb` | `{ item = ..., index = ... }` |
| `"close"` | `Window`, `Badge` (closable) | `{}` |
| `"toggle"` | `Accordion`, `Tree` | `{ open = boolean }` |

