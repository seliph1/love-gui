# Keyboard, Gamepad & Touch Guide

`love-gui` provides first-class support for desktop keyboard navigation, controller/gamepad spatial navigation, and mobile multi-touch gestures.

---

## 1. Keyboard Navigation & Focus

Any widget with `focusable = true` participates in keyboard focus:

- **Tab**: Moves focus forward to the next interactive control.
- **Shift + Tab**: Moves focus backward to the previous interactive control.
- **Enter / Space**: Activates buttons, checkboxes, and toggles.
- **Arrow Keys / Home / End / PageUp / PageDown**: Navigates lists, trees, sliders, and spinboxes.
- **Escape**: Closes popups, dropdown menus, and cancels modal dialogs.

### Programmatic Focus

```lua
myInput:focus()   -- Sets keyboard focus
myInput:blur()    -- Clears keyboard focus
```

---

## 2. Keyboard Shortcuts (`gui.keyboard:bind`)

Register global application shortcuts:

```lua
-- Bind Ctrl+S to save:
gui.keyboard:bind("ctrl+s", function()
    saveDocument()
end)

-- Bind Ctrl+Shift+Z or Ctrl+Y to redo:
gui.keyboard:bind("ctrl+y", redoAction)
gui.keyboard:bind("ctrl+shift+z", redoAction)

-- Unbind a shortcut:
gui.keyboard:unbind("ctrl+s")
```

Supported modifier keys in combinations: `ctrl+`, `alt+`, `shift+`, `gui+` (Command on macOS, Windows key on Windows).

---

## 3. Gamepad & Controller Navigation

`love-gui` includes a spatial navigation index and controller bindings for seamless console, Steam Deck, or gamepad UI control.

### Default Gamepad Mappings

| Control | Action |
|---|---|
| **D-Pad / Left Stick** | 2D Spatial navigation: moves focus to the nearest element in that direction. |
| **L1 / LB (Left Bumper)** | Previous focusable element in tab order. |
| **R1 / RB (Right Bumper)** | Next focusable element in tab order. |
| **Right Stick** | Analog scrolling: smoothly scrolls the focused or hovered scrollable container. |
| **Button A** | Activates the focused button/control (equivalent to Enter). |
| **Button B** | Back / Cancel / Dismiss active modal or menu (equivalent to Escape). |

### Forwarding Gamepad Events

If not using `gui:attach()`, forward LÖVE gamepad callbacks:

```lua
function love.gamepadpressed(joystick, button)
    gui:gamepadpressed(joystick, button)
end

function love.gamepadreleased(joystick, button)
    gui:gamepadreleased(joystick, button)
end

function love.gamepadaxis(joystick, axis, value)
    gui:gamepadaxis(joystick, axis, value)
end
```

---

## 4. Mobile & Multi-Touch Support

`love-gui` supports mobile touchscreens (Android & iOS):

### Inertial / Kinetic Scrolling

Swiping on any scrollable container or list accelerates content with momentum and decelerates smoothly with natural friction upon release.

### Pinch-to-Zoom

Widgets like `GUI.ImageViewer` track two-finger touch pinch gestures to zoom smoothly in and out around the focal midpoint.

### Virtual Keyboard & IME Integration

When a `GUI.TextInput` or `GUI.CodeEditor` receives focus:
1. It automatically invokes `love.keyboard.setTextInput(true, x, y, w, h)`.
2. This signals the OS to open the virtual software keyboard on mobile devices.
3. The specified bounding box coordinates position the native IME candidate window directly beneath the text cursor.
4. When focus leaves the input field, `love.keyboard.setTextInput(false)` is automatically called to dismiss the keyboard.

