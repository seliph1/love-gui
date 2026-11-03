# Keyboard and accessibility

Code: `accessibility/keyboard.lua` (shortcuts and Tab) and `accessibility/navigation.lua` (focus order).
No setup is needed: just forward `love.keypressed` to `gui:keypressed`.

## Life of a key press

1. `keydown` is dispatched to the focused element (or the root) and bubbles up through the parents.
2. If anyone called `stopPropagation()`/`preventDefault()`, the key is consumed and `gui:keypressed`
   returns `true`.
3. Otherwise the default action runs: first the **shortcuts** (`gui.keyboard`), then **Tab/Shift+Tab**.

That is why a widget always beats a global shortcut (e.g. Ctrl+C in a text field, Enter on a button),
and why an open `Menu`, which consumes every key, does not let focus escape.

## Tab / Shift+Tab

- Order = tree order (depth-first); only `focusable`, enabled and visible elements take part.
  Disabled and hidden ones are skipped. Navigation is circular.
- `el.tabStop = false` takes the element out of the Tab order (it is still focusable by click or
  `el:focus()`).
- **Scope:** the nearest ancestor of the focus with `focusScope = true` — `Window` is already a scope,
  so Tab cycles inside the window. With no focus, it starts at the active window; outside windows, the
  root applies. Shift+Tab with no focus starts at the last element.
- Ctrl/Alt/Gui+Tab do not navigate (they are left to the system/application).
- A widget that wants Tab for itself (e.g. an editor that inserts a tab) calls `ev:preventDefault()`
  on `keydown`.
- API: `GUI.Navigation.order(scope)`, `GUI.Navigation.move(ctx, backwards)`.

## Shortcuts

```lua
local id = gui.keyboard:bind("ctrl+shift+n", function(ev) newFile() end)
gui.keyboard:bind("f5", reload, { repeatable = true })
gui.keyboard:bind("delete", removeSelected, { scope = listWidget }) -- only with focus inside listWidget
gui.keyboard:unbind(id)
```

- Format: modifiers `ctrl`, `shift`, `alt`, `gui` + a LÖVE key, joined with `+`. The modifiers must match
  **exactly** (`ctrl+s` does not fire on Ctrl+Shift+S).
- A callback that returns `false` lets the key go on to the next shortcut (and does not count it as handled).
- Shortcuts fire once per press; `repeatable = true` includes key repeat.
- `bind`/`unbind` inside a callback are safe.
- Modifiers are read from `love.keyboard.isDown` (replaceable in tests: `GUI.Keyboard.isDown`).

## Visual focus

- A 1px outline (style `focusColor`, default the theme's `@focus`) is drawn over the focused element,
  **only after keyboard use** (`ctx.focus.visible`); a mouse click hides it.
- `focusRing = false` on the instance disables the outline (the default in `TextInput`/`TextArea`, which
  have a caret). Override `Element:drawFocusRing(r, x, y)` for a custom look.
- The outline is drawn inside the parent's clipping, right after the element's `drawSelf`.

## Gamepad and Controller Navigation

Code: `accessibility/gamepad.lua` and `accessibility/navigation.lua`.
Forward `love.gamepadpressed`, `love.gamepadreleased` and `love.gamepadaxis` to `gui`, or use `gui:attach()`.

- **D-Pad & Analog Sticks:** Navigates focus spatially across 2D screen positions using a projection cone that prevents perpendicular jumps. When focused on composite/interactive widgets (`Slider`, `List`, `Table`, `Tree`, `Tabs`, `Spinbox`, `Dropdown`, `Menu`), directional input first controls the widget internally (adjusts slider, switches tabs, navigates rows, moves menu highlight) and seamlessly escapes to adjacent elements at boundaries. Elements with `tabStop = false` remain reachable via spatial navigation.
- **Bumpers (LB / RB):** `leftshoulder` and `rightshoulder` switch tabs if inside a `Tabs` widget, or cycle focus sequentially (equivalent to `Shift+Tab` and `Tab`).
- **Right Stick & Triggers:** `rightx`/`righty` and `triggerleft`/`triggerright` smoothly scroll the nearest scrollable container (`Container`, `ListView`, `List`). Configurable via `gui.gamepad.scrollSpeed` (default 500 px/s).
- **Auto-scroll:** Navigating to an element inside a scrollable container automatically scrolls it into view (`scrollIntoView`).
- **Button A:** Triggers action on the focused element (clicks buttons, toggles checkboxes/radios/toggles/accordions, opens dropdowns/comboboxes, activates list/table rows, selects highlighted menu items).
- **Button B:** Back / cancel / closes open menus and dropdown popups first, then active modal dialogs, and finally closable windows.
- **Shortcuts:** `gui.gamepad:bind("y", callback, { scope = el })`.
- **Analog Deadzone & Repeat:** Configurable via `gui.gamepad.deadzone` (default 0.4), `gui.gamepad.repeatDelay` (default 0.35s) and `gui.gamepad.repeatInterval` (default 0.12s).

## Built-in keyboard navigation of the widgets

Buttons/checkables: Enter/Space/kpenter. Slider: arrows/Home/End (horizontal sliders use ←/→; vertical use ↑/↓). List/Tree/Table: arrows, Home/End, PageUp/Down,
Ctrl/Shift. Tabs: arrows/Home/End. Dropdown: arrows, Enter, Alt+Down. ComboBox: Down opens the list (then
the Menu's keys). Menu: arrows, Enter, Esc, ←/→ in submenus.

## Limitations and external dependencies

- The window title bar buttons (close/minimize/maximize) are mouse-only.
- No mnemonics (`&File`), no shortcuts shown in the menus, no numeric `tabIndex`.
- No screen-reader integration (LÖVE does not expose the system accessibility APIs).
- Global operating-system shortcuts and keys reserved by the platform do not reach LÖVE.
