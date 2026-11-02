# Widgets and windows

Catalog of all the widgets, the windows and the common conventions. To learn by example, start with the [tutorial](tutorial.md); for the interactive gallery, run `love .` at the repository root.

**Contents:** [Conventions](#common-conventions) · [Catalog](#catalog) · [Icons](#icons) · [Text and editing](#text-and-editing) · [Styles](#theme-styles-used) · [Custom widget](#creating-a-custom-widget) · [Windows](#windows) · [Advanced widgets](#advanced-widgets) · [MenuBar](#menubar) · [FileDialog](#filedialog)

All of them derive from `GUI.Widget` (an `Element` with a per-class constructor). Creation:
`GUI.Button.new({ text = "OK", x = 10, y = 10, w = 80, h = 28 })`; the props are copied onto the object.
All of them accept the `Element` props (`x, y, w, h, visible, enabled, style, layoutProps, ...`).

## Common conventions

- **Style:** each class has a `styleName` (`button`, `checkbox`, ...) resolved by the theme; `el.style = { ... }`
  overrides per instance (precedence in `themes.md`). Visual states: `hover`, `pressed`, `checked`,
  `focused`, `disabled`.
- **Semantic events** (they do not bubble to the parent): `"action"` (Button) and `"change"` with `ev.value`
  (Checkbox, Radio, Toggle, Slider). Register with `el:on("change", fn)`.
- **Disabled:** `setEnabled(false)` — receives no events, so it never fires `action`/`change`; programmatic
  action methods (`activate`, `toggle`) are ignored too. `setChecked`/`setValue` from code keep
  working (with `silent = true` they do not fire `change`).
- **Size:** without `w/h` the widget keeps the requested size (0). Use `layoutProps = { width = "auto", height = "auto" }`
  to measure the content (text + padding). In a column Flex with `align = "stretch"` (the default) the width is stretched.
- **Keyboard:** interactive widgets are `focusable`; Enter/Space activate buttons, Space toggles checkables,
  arrows/Home/End adjust the Slider. Tab/Shift+Tab and shortcuts: [keyboard.md](keyboard.md).

## Catalog

| Widget | Main props | Events / methods |
|---|---|---|
| `Container` | `clipChildren` (default `true`), `transparent`, `overflow`/`overflowX`/`overflowY` (see `layouts.md`) | `setLayout`, `add`, `setOverflow`, `scrollTo`, `scrollIntoView` |
| `Label` | `text`, `align`, `wrap`, `markup` | `setText`, `setMarkup`. Transparent to the mouse. With `markup = true` the text accepts `[color=#f80]..[/color]` (hex `#rgb`/`#rrggbb`/`#rrggbbaa` or a name), nestable; `[[` is a literal `[`; invalid tags stay as text. Color only for now (no bold/italic/links) — see `render/markup.lua` |
| `Separator` | `vertical`, `thickness` (1) | Transparent to the mouse |
| `Button` | `text`, `align`, `icon`, `iconPosition`, `iconSize` | `"action"`, `setText`, `activate()` |
| `Checkbox` | `text`, `checked` | `"change"`, `setChecked(v, silent)`, `toggle()` |
| `Radio` | `text`, `checked`, `group` | Like Checkbox; checking one unchecks its siblings of the same `group`; clicking the checked one does not uncheck it |
| `Toggle` | `text`, `checked` | Like Checkbox (a switch) |
| `Image` | `image` or `path`, `shader` + `uniforms` (table or function; `time` and `size` are automatic), `filter` (`linear`/`nearest`), `region` (`{x,y,w,h}`), `fit` (`stretch`/`contain`/`cover`/`none`), `align` (`center`/`start`/`end`), `tint` | `setImage`, `setRegion`. Default size = the image's (or the `region`'s); `cover` and `none` crop the excess. Transparent to the mouse |
| `ProgressBar` | `value`, `min` (0), `max` (1), `lerp` (smoothing speed; `true` = 8, `nil` = no smoothing), `orientation` (`"horizontal"`/`"vertical"`), `inverted` | `setValue`, `setLerp`, `getFraction()` (uses the smoothed value `shown`). Not interactive |
| `Slider` | `value`, `min` (0), `max` (1), `step`, `orientation` (`"horizontal"`/`"vertical"`), `inverted` | `"change"`, `setValue(v, silent)`. Dragging with mouse capture |
| `Tooltip` | `text`, `delay` (0.5 s) | `Tooltip.attach(target, text, { delay })` |
| `Toast` | `text`, `kind` (`info`/`success`/`warning`/`error`), `duration` (3 s; 0 = until clicked), `position` (`bottom-right`, `top-left`, `top`…), `maxWidth` (320) | `Toast.show(ctx, text, opts)`, `dismiss()`, `"dismiss"`. Fades, stacks by position, pauses under the cursor, disappears on click. Style `toast` (colors per `kind`) |
| `TextInput` | `text`, `placeholder`, `readOnly`, `password`, `maxLength`, `filter` | `"change"` (`ev.text`), `"submit"` (Enter), `getText`, `setText(t, silent)`, `insert`, `selectAll`, `getSelectedText` |
| `TextArea` | Like TextInput + `rows` (4), `wrap` (true) | Enter inserts a line break (no `"submit"`); vertical scrolling (mouse wheel) |
| `CodeEditor` | Like TextInput + `language`, `lexer`, `showLineNumbers` (true), `tabSize` (4), `autoIndent` (true), `highlightCurrentLine` (true) | Syntax highlighting, no line wrapping. `setLanguage`, `getLanguage`, `toggleComment`; Tab/Shift+Tab, Enter with indent, Ctrl+/. See [syntax.md](syntax.md) |
| `SpinBox` | `value`, `min` (0), `max` (100), `step` (1), `decimals` (from `step`) | `"change"` (`ev.value`); `getValue`, `setValue(v, silent)`, `setRange`, `commit` |
| `Dial` | `value`, `min` (0), `max` (1), `step`, `startAngle` (135°), `sweep` (270°, up to 360), `size` (48), `showValue`, `decimals`, `format` (function) | Rotary knob: `"change"` (`ev.value`), `getValue`, `setValue(v, silent)`, `getFraction()`. Drag around the center (the dead zone of the arc snaps to the nearest end), arrows/Page/Home/End and the wheel with focus. Style `dial`: `bg` (track), `fill`, `knob`, `pointer`, `fg`, `ring`, `trackWidth`, `pointerWidth`, `knobGap` |
| `Stepper` | `steps` (strings or `{ text, error }`), `current` (1), `clickable` (`"completed"` default / `"all"` / `false`) | Wizard progress: `"change"` (`ev.index`, `ev.item`), `getCurrent`, `setCurrent(i, silent)`, `next`, `prev`, `isFirst`, `isLast`, `setSteps`. Completed steps get a check mark; clicking (or Left/Right) only goes where `clickable` allows, while the API always can. Style `stepper`: `bg`, `fill`, `fillText`, `fg`, `fgMuted`, `error`, `indicatorSize`, `hoverFill` |
| `Inspector` | `target`, `schema`, `labelWidth` (112), `rowHeight` (24), `searchable` (true), `title`, `subtitle`, `emptyText` | Property grid that edits any table from a schema: categories, filter, typed editors, revert buttons, scrubbable labels (see [Inspector](#inspector)). `"beginedit"`, `"change"` (`ev.key`, `ev.value`, `ev.oldValue`, `ev.object`), `"endedit"`, `"invalid"`, `"toggle"`; `setTarget`, `setSchema`, `refresh`, `getValue`, `setValue`, `resetProperty`, `setFilter`. Style `inspector` |
| `Toolbar` | `items`, `overflow` (true), `itemHeight` | Row of tool buttons, toggles (radio `group`s), separators, spacers and embedded widgets; what does not fit goes into a "more" menu. `"action"` (`ev.id`, `ev.item`), `"change"` for toggles (`ev.checked`); `addItem`, `removeItem`, `setItems`, `getItem`, `setChecked`, `setItemEnabled`. Styles `toolbar`, `toolbutton` (see [Toolbar](#toolbar)) |
| `StatusBar` | `segments` (`{ id, text, width, grow, align, clickable, tooltip }`) | Text segments; the first one is the message. `setText`, `say(text, seconds)` (temporary), `setSegment(id, text)`, `addSegment`; `"action"` (`ev.id`) for clickable ones. Styles `statusbar`, `statussegment` (see [StatusBar](#statusbar)) |
| `ColorPicker` | `color`, `alpha` (true), `fields` (true), `showOld` (true), `palette` | Plane, hue/alpha bars, hex and RGBA fields: `"change"` (`ev.color`, `ev.hex`), `setColor(color, silent)`, `getColor`, `getHex`; `GUI.ColorPicker.show(gui, opts)` opens it in a modal window. Style `colorpicker` (see [ColorPicker](#colorpicker)) |
| `Breadcrumb` | `items` (strings or `{ text }`), `separator` (`"/"`) | Navigation path: `"select"` (`ev.index`, `ev.item`) for earlier items only (the last is the current location); `setItems`, `push`, `pop`, `navigateTo(i)` (truncates). Middle items collapse into `...` when the path does not fit. Left/Right move the focus, Enter/Space select. It never edits `items` by itself. Style `breadcrumb`: `link`, `linkHover`, `currentColor`, `separatorColor`, `itemPadding`, `separatorGap` |

### SpinBox

A numeric field (a `TextInput`) with two buttons on the right. The typed text only becomes a value on confirmation (Enter, losing focus, arrows or buttons): it is converted (accepts a decimal `,`), snapped to `step` from `min` and clamped to `[min, max]`; invalid text goes back to the current value. Up/Down add/subtract `step`, PageUp/PageDown 10 steps, the mouse wheel does the same with focus; the buttons repeat while held and capture the mouse. Style `spinbox` (inherits `input`): `spinWidth`, `spinInset`, `button`, `buttonActive`, `arrow` and, in themes with sprites, `spinSkin` (image of the two stacked buttons). TextInput's text `"change"` is not emitted. No suffix/prefix, no dragging the label to adjust and no `wrap` (wrapping around the limits).

## Icons

`render/icons.lua` (`GUI.Icons`) resolves icons by name in 16×16 sprite atlases: `"accept_button"` (searches the sets in `Icons.order`) or `"set:name"` (`"food:Apple"`). Built-in sets: `fatcow` (Farm-Fresh Web Icons, 3935 icons, CC BY 3.0 — see `CREDITS.md`) and `food`; the indexes are in `assets/icons/*.lua`. `Icons.register(name, { index = table|"module", image = "file.png" })` adds others, `Icons.has/size(ref)` query.

- `Renderer:icon(ref, x, y [, size [, color]])` draws (texture and quads cached per renderer; integer scaling keeps pixel art sharp). Returns `false` if the icon does not exist.
- `Button`: `icon`, `iconPosition = "left"|"right"`, `iconSize`, `setIcon()`; style `iconGap` (4). Without `text` it becomes an icon-only button. When disabled, the icon is semi-transparent.
- `Menu`/`MenuBar` (items): `{ text = "Open", icon = "folder" }`, optional `iconSize`. The icon takes the marker column (which widens by itself) and replaces `checked`.

- `Renderer:iconText(ref, text, x, y, w, h, align, color, font [, size [, gap [, iconColor]]])`: icon + text as an aligned block (without a valid icon, same as `printIn`). It is what the widgets below use; the space between the two is the style `iconGap` (4).
- `Label`: `icon`, `iconSize`, `setIcon()` (ignored with `wrap` or `markup`).
- `List`: `item.icon` (table items) or `getIcon(item)`.
- `Tree`: `node.icon`, after the expand arrow.
- `Table`: a column with `icon = function(row) return "name" end` (per cell) and `headerIcon = "name"` (in the title).
- `Tabs`: `addTab(title, content, index, icon)` and `setTabIcon(i, icon)`; the icon widens the tab. A disabled tab makes the icon semi-transparent.
- `Window`: `icon`/`iconSize` and `setIcon()` in the title bar (the default bar is 22 px; a 16 icon fits).

- `Checkbox`/`Radio`/`Toggle`: `icon`, `iconSize`, `setIcon()`, between the indicator and the text.
- `Dropdown`/`ComboBox`: options `{ text = "Apple", icon = "food:Apple" }`. The `Dropdown` shows the chosen option's icon in the field and in the width measurement; the `ComboBox` (editable field) only shows it in the list.
- `Accordion`: `addSection(title, content, { icon = "folder" })` and `setIcon(i, icon)`.

## Text and editing

`TextInput`/`TextArea` show scrollbars by themselves when the text exceeds the area (horizontal in single-line/no-wrap, vertical in multiline); `scrollbars = false` disables them, `scrollbarButtons = true` turns the arrows on, style `scrollbarSize` (12).

`TextInput`/`TextArea` use `third-party/input.lua` (InputField, MIT) for the caret, mouse selection (drag, double click = word, triple = line), Shift+arrows, Ctrl+arrows (word),
Home/End, Backspace/Delete, Ctrl+Z/Ctrl+Y (history), Ctrl+A and **Ctrl+C/X/V with the system
clipboard**. The widget takes care of the style (style `input`: `bg`, `fg`, `selection`, `placeholder`,
`padding`, `fontSize`), of clipping the content area, of focus and of the blinking caret.

- Call `love.keyboard.setKeyRepeat(true)` so Backspace/arrows repeat when the key is held.
- Unicode: the text is UTF-8 and the caret/Backspace/`maxLength` work per character (code point).
  Combinations of several code points (emoji with modifiers, combining accents) count as several
  characters. There is no bidirectional text rendering.
- System text input: the field calls `love.keyboard.setTextInput(true, x, y, w, h)` when it gains focus and
  `setTextInput(false)` when it loses it (required in LÖVE 12 and opens the virtual keyboard on mobile
  devices). The rectangle tells the OS where to place the IME window; it is sent only on gaining focus, so it
  does not follow the field if the window is moved while the focus stays.
  The composition (pre-edit) itself depends on the OS/LÖVE and has not been tested.
- Mouse and context menu: the left button positions the caret and selects; the right button (or `application` / `Shift+F10`) opens a default context menu (`Undo`, `Redo`, `Cut`, `Copy`, `Paste`, `Delete`, `Select All`, plus `Toggle Comment` in `CodeEditor`). Pass `contextMenu = false` to disable it, or a table/function to replace it. Any `Element` also accepts `contextMenu` (`items`, `Menu` or `fn(el, x, y)`).

## Theme styles used

`checkbox`/`radio`/`toggle` (`bg`, `mark`, `knob`, `indicatorSize`), `slider` (`bg`, `fill`, `thumb`,
`trackHeight`, `thumbWidth`, `thumbHeight`), `progress` (`bg`, `fill`), `separator` (`fg`), `tooltip`, plus
`panel`, `label` and `button`. Defined in `themes/classic.lua`; dark/light inherit them.

## Creating a custom widget

```lua
local MyWidget = GUI.Widget:extend()
MyWidget.styleName = "button"            -- or a new style added to the theme
function MyWidget:measureSelf() return self:measureText(self.text) end -- used by "auto"
function MyWidget:drawSelf(r, x, y)      -- (x, y) global; use r:* and self:getStyle(...)
    GUI.Style.drawBackground(self, r, x, y)
end
function MyWidget:handleEvent(ev) end    -- mouse/keyboard; use self:emit("change", { value = v })
```

The tutorial has a complete, working example (chapter 13, `examples/tutorial/custom_widget.lua`).

## Known limitations

- Tooltip is a child of the root: if the root has a layout engine that repositions children, the tooltip is affected too.
- In the themes with sprites (`sproutlands`), only some parts have a skin; the others use the style's `bg`/border (see [themes.md](themes.md)).
- Visual focus: border color (`focused`) and, after keyboard use, an outline (`focusColor`). See `docs/keyboard.md`.

## Windows

`gui:createWindow({ title, x, y, w, h })` creates a `Window` in the context's `WindowManager`
(`gui:getWindowManager()`, created on first use above the root's current children; whatever is
added to the root later, such as tooltips, sits above the windows).

- `win:add(child)` adds to the content (`win.content`, a clipped Container that accepts
  `setLayout`). `win.titlebar`, the buttons and the grips are internal.
- Visual order = order of the manager's children (last = front). Clicking any part of the
  window activates it and brings it to the front; a handler that calls `stopPropagation()` on `mousedown`
  prevents this.
- The active window, keyboard focus and mouse capture are independent. Activation: `win:activate()`,
  `win:isActive()`, `manager:getActive()`; events `activate`/`deactivate`.
- **Dragging** by the title bar (mouse capture, no jumps); keeps at least 40 px of the bar
  inside the manager's area.
- **Resizing** by 8 invisible grips (edges of `resizeGrip` px, default 5; corners 2×) that
  sit over the content. Limits `minW` (100), `minH` (bar + 20), `maxW`, `maxH`; they also apply to
  `win:setSize` in the normal state. Dragging the west/north edge keeps the opposite side still and the bar
  does not go above `y = 0`. The cursor changes shape over the grips (LÖVE system cursors).
- **States:** `win.state` = `"normal" | "maximized" | "minimized"`; `maximize()`, `minimize()`,
  `restore()`, `toggleMaximize()`, `toggleMinimize()`, `setState(s)`; event `statechange`
  (`ev.state`). Maximized fills the whole manager area and follows it when the screen is resized;
  minimized collapses to the title bar (there is no taskbar). Double-clicking the bar toggles
  maximize/restore. Minimizing a maximized window first goes back to the normal size.
- **Bar buttons:** minimize, maximize/restore and close (`titlebarButton` in the theme). Props
  `closable`, `minimizable`, `maximizable`, `resizable` (default `true`; maximizing requires `resizable`).
- `win:close()` fires `close` (cancelable with `preventDefault()`) and destroys the window; the frontmost
  one left (visible) is activated. `win:destroy()` directly does the same without the event.
- **Modal:** `createWindow({ ..., modal = true })` or `win:setModal(true|false)` /
  `manager:showModal(win)` / `hideModal(win)`; `win:isModal()`, `manager:getModal()`. A `Backdrop`
  (veil `{0,0,0,0.45}`, a child of the manager right below the window) covers the area and blocks
  hover/clicks/wheel on the windows behind; only the modal can be activated and windows created later stay
  behind the veil. Modals stack (the newest is on top; when it closes, the previous one becomes the
  active one again). On opening, focus goes to the modal's first focusable; on closing, it returns to the previous focus.
  A click on the veil fires `outsideclick` on the window (it does not change focus), useful for closing on a click outside.
  Tab already stays inside the window (scope). Popups (Menu, Dropdown, Tooltip) opened from inside the modal
  work, since they sit above the manager. Elements outside the manager (e.g. the demo's `form`,
  a direct child of the root) are **not** blocked.
  The keyboard is not blocked globally either: `ctx.keyboard:bind` shortcuts without `scope` fire
  even with the modal open (use `scope = modal` or test `manager:getModal()` in the callback).
  `GUI.Dialog` ([Dialog](#dialog)) covers the usual confirm, alert and prompt windows; anything else can be built with
  `createWindow({ modal = true })`, as in the tutorial's notepad.
- Styles: `window` (`resizeGrip`), `titlebar` (the active bar uses the `checked` state) and `titlebarButton`.

Limitations: in the themes with sprites the active and the inactive bar may have the same skin (only a
`normal` skin exists for `titlebar`); always-on-top, an internal taskbar and persistence of
position/size do not exist; the title bar buttons are mouse-only (the keyboard operates the
window's content, see [keyboard.md](keyboard.md)).

## Advanced widgets

All of them follow the basic widgets' conventions: `Class.new(props)`, the theme's visual states,
semantic events that do not bubble (`change`, `activate`, ...) and no action when disabled.

### Inspector

Property grid in the style of the Godot, Unity and Blender inspectors: it edits the fields of **any Lua table** from
a schema. Categories collapse, a filter box narrows the rows, every type has its own editor, and properties that
differ from their `default` are highlighted and get a revert button. Dragging the border moves the label column;
dragging the **label of a numeric property** scrubs its value (Shift = 10x, Ctrl/Alt = 0.1x).

```lua
local insp = GUI.Inspector.new({ title = "Crate", layoutProps = { grow = 1 } })
local crate = { name = "Crate", health = 80, tint = { 0.9, 0.6, 0.2 }, pos = { x = 4, y = 7 } }
insp:setTarget(crate, {
    { key = "name", category = "Identity" },
    { key = "health", type = "range", min = 0, max = 100, default = 100, category = "Stats" },
    { key = "tint", type = "color", category = "Appearance" },
    { key = "pos", type = "vec2", category = "Transform" },
    { key = "mode", type = "enum", options = { "idle", "walk", "run" }, default = "idle" },
})
insp:on("beginedit", function(ev) print("snapshot for undo", ev.key) end)
insp:on("change", function(ev) print(ev.key, ev.oldValue, "->", ev.value) end)
```

Props: `target`, `schema` (a list, or `function(target) -> list`), `labelWidth` (112), `rowHeight` (24), `searchable`
(true), `title`/`subtitle` (title bar), `emptyText`, `readOnly`.

**Schema.** A list of properties. An entry with `props` is a group `{ title, open, props = { ... } }`; any other
entry is a property that goes to the group named by its `category` (`"General"` by default). Groups keep the order of
first appearance, and their open/closed state survives `setTarget`. The same schema table keeps its rows when the target
changes (only the values are re-read), so switching between objects of the same kind is cheap.

| Field | Meaning |
|---|---|
| `key` | field of the target; a dotted path (`"style.bg"`) reaches nested tables, creates them on write and removes the ones left empty when the value goes back to `nil` |
| `type` | `string`, `text` (multiline), `number`, `int`, `range` (slider + field), `bool`, `enum`, `color`, `vec2`/`vec3`/`vec4`, `stringlist` (one item per line), `info` (read-only text), `button`/`buttons`, `custom`; inferred from the current value when omitted |
| `label`, `tooltip`, `category` | row label (humanized `key` by default), hint on the label, group |
| `default`, `optional`, `revert` | the value shown when the field is unset and the revert target; `optional = true` means "unset is `nil`" (revert removes the field); `revert = false` hides the button |
| `nilValue` | editor value that means "unset": `nilValue = 0` on a size stores `nil` when the field is 0 |
| `get`, `set` | `get(target)` / `set(target, value)` replace the path access |
| `visible`, `enabled` | `false` or `function(target) -> boolean`, re-evaluated after every change and `refresh` |
| `validate` | `function(value, target) -> accepted value` or `nil, message` (`"invalid"` event; the editor goes back). Text fields with `validate` (or `live = false`) commit on Enter/blur instead of on every key |
| `onChange` | `function(value, target, inspector)` right after the field is written |
| `readonly` | the editor is disabled |
| `min`, `max`, `step`, `decimals`, `speed` | number/int/range/vecN; `speed` = scrub units per pixel |
| `options` | enum, as in `Dropdown` (strings or `{ text, value }`); `placeholder` shows when the value is unset |
| `rows`, `placeholder`, `maxLength`, `live` | text editors |
| `components`, `labels` | vecN: field names (`{ "x", "y" }`) and their captions |
| `format` | info: `format(value, target)` |
| `text`, `action`, `buttons` | bool: caption next to the check box; buttons: `{ { text, action(target, inspector), tooltip, enabled } }` |
| `build`, `update` | custom: `build(prop, value, commit, inspector) -> element` (call `commit(newValue)` to write) and `update(element, value)` |

Colors are `{ r, g, b[, a] }` in 0..1 (alpha omitted when 1) or a theme token (`"@accent"`). The editor shows a swatch and
a hex field (`#RRGGBB`, `#RRGGBBAA` or `@token`); clicking the swatch opens the R/G/B/A sliders.

**Events** (do not bubble; the edited table is `ev.object`, because `ev.target` is the inspector itself):

- `"beginedit"` (`key`, `prop`, `oldValue`, `object`, `gesture`): fires **before** the first write of an edit. This is the
  place to take an undo snapshot.
- `"change"` (`key`, `prop`, `value`, `oldValue`, `object`, `gesture`, `reset`): after the field was written.
- `"endedit"` (`key`, `object`, `gesture`): the gesture is over (mouse released, Enter/blur, a discrete choice).
- `"invalid"` (`key`, `value`, `message`): `validate` refused a value.
- `"toggle"` (`title`, `open`): a category opened or closed.

A whole drag, typing session or burst of wheel/arrow steps is **one gesture** (one `beginedit`, the same `gesture`
number on every `change`), so one Ctrl+Z undoes it. Several fields edited in a row are separate gestures.

API: `setTarget(target [, schema])`, `setSchema(schema)`, `getTarget()`, `refresh()` (re-reads the values into the editors
without events; the field being typed in is left alone, so it can be called after any external change),
`getValue(key)`, `setValue(key, value [, silent])`, `resetProperty(key)`, `resetAll()`, `setFilter(text)`,
`setHeader(title, subtitle)`, `setLabelWidth(w)`, `setCategoryOpen(title, open)`, `isCategoryOpen`, `expandAll`,
`collapseAll`, `focusProperty(key)` (opens its category, clears the filter, scrolls to the row and focuses the editor).

Style `inspector`: `bg`, `fg`, `borderColor`, `borderWidth`, `headerBg` (with `hover`), `headerHeight` (22), `modified`
(label color of changed properties), `muted`, `splitter`. The UI builder (`love . builder`) is built on it: every widget
type has a schema (`UIBuilder.schemaFor`) and every edit is one undo step.

### Toolbar

A row of tool buttons that adapts to the width: items that do not fit move into a "more" menu.

```lua
local bar = GUI.Toolbar.new({ layoutProps = { height = 34 }, items = {
    { id = "new", text = "New", icon = "page_white", shortcut = "Ctrl+N" },
    { id = "save", text = "Save", icon = "disk" },
    { separator = true },
    { id = "edit", text = "Edit", toggle = true, group = "mode", checked = true },
    { id = "play", text = "Play", toggle = true, group = "mode" },
    { spacer = true },
    { widget = GUI.Dropdown.new({ options = { "dark", "light" }, selected = 1, layoutProps = { width = 90 } }) },
} })
bar:on("action", function(ev) print(ev.id) end)
bar:on("change", function(ev) print(ev.id, ev.checked) end) -- toggles only, fired before "action"
```

Props: `items`, `overflow` (true), `itemHeight` (the bar's height minus 8). Item fields: `id`, `text`, `icon`, `tooltip`,
`shortcut` (tooltip and overflow menu), `action(item, toolbar)`, `enabled`, `toggle`, `checked`, `group` (toggles of one
group behave like radio buttons: the checked one stays checked), `width`; `{ separator = true }`, `{ spacer = true }`
(takes the free space) and `{ widget = element }` (kept as it is, with its requested width).
API: `addItem(spec [, index])` (returns the element), `removeItem(idOrIndex)`, `setItems(list)`, `getItem(id)`,
`setChecked(id, checked [, silent])`, `isChecked(id)`, `setItemEnabled(id, enabled)`, `setItemText(id, text)`, `getCount()`.
Left/Right/Home/End move the focus between the buttons and the bar is a single Tab stop. Styles: `toolbar` (`bg`,
`lineColor`, `itemGap`, `edgePadding`, `paint`) and `toolbutton` (`bg`, `fg`, `padding`, `hover`/`pressed`/`checked`
variants, `paint`). A theme that draws buttons with skins can give `toolbutton` its own painter, as `win98` does.

### StatusBar

Text segments at the bottom of a window. The first one is the message area (it takes the free space).

```lua
local bar = GUI.StatusBar.new({ layoutProps = { height = 24 }, segments = {
    { id = "message", text = "Ready" },
    { id = "count", text = "12 elements", width = 110, align = "right" },
    { id = "mode", text = "Edit", clickable = true, tooltip = "Click to switch" },
} })
bar:setText("Saved")                 -- the message
bar:say("Copied to clipboard", 2)    -- temporary: goes back to "Saved" after 2 s
bar:setSegment("count", "13 elements")
bar:on("action", function(ev) print("clicked", ev.id) end)
```

Segment fields: `id`, `text`, `icon`, `width` (without it the segment fits its text), `grow` (`true` or a number),
`align`, `clickable`, `tooltip`, `minWidth`. Without `segments` there is one growing segment with the id `"message"`.
`"action"` (`ev.id`, `ev.segment`) for clickable segments. API: `setText`, `getText`, `say(text [, seconds])`,
`setSegment(id, text)`, `getSegment(id)`, `addSegment(spec [, index])`, `removeSegment(id)`, `getCount()`.
Styles: `statusbar` (`bg`, `lineColor`, `edgePadding`, `paint`) and `statussegment` (`fg`, `padding`, `divider`, `paint`,
`hover`).

### ColorPicker

Saturation/value plane, hue bar, alpha bar, "before" and "after" swatches, hex field, RGB(A) fields and an optional palette.
The plane and the bars are drawn with shaders. The hue is kept when the color becomes gray or black, so dragging the plane
never loses it.

```lua
local picker = GUI.ColorPicker.new({ color = "#e67e22", w = 260, h = 340, palette = { "#e74c3c", "#2ecc71", "#3498db" } })
picker:on("change", function(ev) print(ev.hex, ev.r, ev.g, ev.b, ev.a) end)
picker:setColor({ 0.2, 0.4, 0.6, 1 }, true)   -- silent
GUI.ColorPicker.show(gui, { color = picker:getColor(), onSelect = function(c) picker:setColor(c) end })
```

Props: `color` (`{ r, g, b [, a] }` in 0..1 or hex text), `alpha` (true), `fields` (true), `showOld` (true: clicking the
"before" swatch goes back to it), `palette`. `"change"` (`ev.color`, `ev.r`/`g`/`b`/`a`, `ev.hex`: `#rrggbb`, with the
alpha only when below 1). API: `setColor(color [, silent])`, `getColor()` (a fresh `{ r, g, b, a }`), `getHex([withAlpha])`,
`setOldColor(color)`. `GUI.ColorPicker.show(gui, opts)` opens a modal window with OK/Cancel (`title`, `color`, `alpha`,
`w`, `h`, `modal`, `onChange` live, `onSelect`, `onCancel`) and returns it; the picker is `win.picker`. The parts are
exported for custom pickers (`ColorPicker.Plane`, `.Bar`, `.Swatch`) and the math lives in `render/color.lua`
(`hsvToRgb`, `rgbToHsv`, `rgbToHsl`, `toHex`, `parseHex`, `luminance`, `contrast`). The Inspector's color rows open it
with a double click on the swatch. Style `colorpicker` (`bg`, `borderWidth`, `markLight`, `markDark`, `edge`).

### Dialog

Ready-made modal message windows (`GUI.Dialog`), sized to the message. The default button has the focus (Enter presses
it); Escape and the close button of the title bar count as the button marked `cancel`.

```lua
GUI.Dialog.confirm(gui, { title = "Delete file", message = "This cannot be undone.", confirmText = "Delete",
    danger = true, defaultCancel = true, onConfirm = function() print("deleted") end })
GUI.Dialog.alert(gui, { title = "Saved", message = "The file was saved." })
GUI.Dialog.prompt(gui, { title = "Rename", message = "New name:", text = "untitled",
    validate = function(text) return text ~= "", "The name cannot be empty." end,
    onSubmit = function(text) print(text) end })
GUI.Dialog.show(gui, { title = "Save changes?", message = "...", buttons = {
    { text = "Save", value = "save", default = true }, { text = "Discard", value = "discard" },
    { text = "Cancel", value = "cancel", cancel = true } }, onResult = function(value) print(value) end })
```

`show` takes `title`, `message`, `buttons` (`{ text, value, default, cancel, danger, validate }`), `icon`, `w` (360), `modal`
(true) and `onResult(value)`: the value of the pressed button, or the `cancel` button's value when the window is closed
(`nil` if there is none). `confirm` (`confirmText`, `cancelText`, `danger`, `defaultCancel`, `onConfirm`, `onCancel`,
`onResult(boolean)`), `alert` (`okText`, `onClose`) and `prompt` (`text`, `placeholder`, `validate(text) -> boolean [, message]`,
`onSubmit(text)`, `onCancel`) are built on it. All return the Window, which emits `"result"` (`ev.value`) once;
`win.buttons` lists the buttons and `win.input` is the prompt's field.

### Scrollbar
`GUI.Scrollbar.new({ vertical = true, total, page, value, step, buttons = true })`. `buttons` turns the arrow buttons at the ends on/off (a click scrolls `step`; holding repeats); style `button`, `buttonActive`, `arrow`. `total` = content size,
`page` = visible size, `value` = offset (0..total-page). Thumb dragging with mouse capture, a click on the track scrolls a page, mouse wheel. `change` event (`ev.value`).
`setRange(total, page)`, `setValue(v, silent)`, `isScrollable()`. Style `scrollbar`.

### List, Tree and Table (base `RowView`)
Row widgets with a fixed height (`rowHeight`, style `rowHeight` or font + 4), **virtualized**
(only the visible rows are drawn/queried) and with their own `Scrollbar` that disappears when
everything fits. Mouse wheel, Home/End/PageUp/PageDown, ↑/↓ and Enter work when focused.

- **Selection** by key (not by position): single by default; with `multiple = true`, Ctrl toggles,
  Shift selects a range, Space toggles and Ctrl+A selects everything. `select(i, mode)`
  (`nil|"toggle"|"range"`), `clearSelection()`, `selectAll()`, `getSelectedIndex()`,
  `getSelectedIndices()`, `isSelected(i)`. Items with `enabled = false` are skipped.
- **Events:** `change` (`ev.index`, `ev.indices`) when the selection changes; `activate` (double click or
  Enter, `ev.index`).
- Change the data through the methods (`setItems`, `addItem`, `removeItem`, `setNodes`, `setRows`,
  `addRow`, `removeRow`) or call `refresh()` after editing the tables directly; a selection that
  no longer exists is dropped (with `change`).
- Styles `list` (base), `tree` and `table` (`extends = "list"`): `selection`, `selectionText`,
  `rowHover`, `rowDisabled`, `scrollbarSize`, `indent`, `headerBg`, `headerFg`.

**List** — `items` are strings or `{ text, enabled, ... }`; `getText(item)` and
`renderItem(r, item, i, x, y, w, h, fg)` customize text/drawing. `getItem`, `getSelectedItem`.

**Tree** — `nodes` = `{ text, children, expanded, enabled }`. Clicking the arrow (or → / ←) expands and
collapses; ← on a closed node goes up to the parent; → on an open node goes down to the first child. Selection is per node
(it survives expanding/collapsing; collapsing an ancestor of the selected node moves the selection to it).
`expand/collapse/toggle(node)`, `expandAll()`, `collapseAll()`, `selectNode(node)` (opens the
ancestors), `getSelectedNode()`. `toggle` event (`ev.node`, `ev.expanded`).

**Table** — `columns = { { title, key, width, align, sortable, format } }`, `rows` (tables
indexed by `key`). Columns without `width` share the remaining space. Clicking the header of a
`sortable` column sorts (asc/desc) *without* changing `rows`; the selection follows the row. `sort` event
(`ev.column`, `ev.desc`); `getRow(i)` returns the displayed row (use it with `ev.index`),
`getSelectedRow()`, `sortBy(column, desc)`.

### ListView
A container with vertical scrolling for arbitrary widgets (List is data-oriented; ListView is
widget-oriented). `view:addItem(child)` (= `view.content:add`); `content` is a Container with a column
Flex (props `gap`, `padding`; swap the engine with `view.content:setLayout`). The content height is the
engine's measure. `scrollTo(y)`, `scrollIntoView(child)`; shows a Scrollbar only when it does not fit.

### Menu
A dropdown/context menu with submenus, separators (`{ separator = true }`), shortcuts
(`shortcut`, text only), checked (`checked`) and disabled items.

```lua
GUI.Menu.show(gui, { { text = "Open", action = fn }, { text = "More", items = { ... } } }, x, y)
-- or: local m = GUI.Menu.new({ items = ... }); m:popup(gui, x, y)
```
While open, the menu **captures the mouse and the keyboard**: clicking outside closes it and the click is swallowed
(nothing receives `click`); Esc closes; on closing, focus returns to the previous element and capture is
released. Choosing an item runs `item.action(item)` and fires `select` (`ev.item`, `ev.index`);
`close` always fires on closing. Keyboard: ↑/↓/Home/End, → opens the submenu, ← goes back, Enter/Space
choose. The menu stays inside the screen (flips up/left if there is not enough room) and scrolls with the
wheel/keyboard if it exceeds `maxHeight`. It stays as a child of the root (above everything) while open.
Style `menu` (`checkColumn`, `itemHeight`).

### Dropdown
`GUI.Dropdown.new({ options = {...}, selected = 1, placeholder = "", maxHeight })`; options are
strings or `{ text, value, enabled }`. Click/Enter/Space/Alt+↓ open a `Menu` with the current option
checked; ↑/↓ change the option without opening. `change` event (`ev.index`, `ev.item`, `ev.value`).
`setOptions`, `setSelected(i, silent)`, `getSelected()`, `getSelectedItem()`, `getValue()`,
`open()`, `close()`. Style `dropdown` (`extends = "button"`; inherits the sprite skins).

### ComboBox
`GUI.ComboBox.new({ options = {...}, text = "", maxHeight, ...TextInput props })`: a `TextInput`
with an arrow button that opens a `Menu` of options (strings or `{ text, value, enabled }`). Unlike the
`Dropdown`, the value is the text, so you can type something outside the list. The arrow or ↓ open the list
(with the option equal to the text checked); choosing fills the field. Events: `change` (`ev.text`, also when
choosing), `submit` (Enter) and `select` (`ev.index`, `ev.item`, `ev.value`, only when choosing from the list).
`setOptions`, `getSelected()` (index of the option equal to the text, or nil), `getValue()`, `open()`, `close()`,
`isOpen()`, plus TextInput's `getText/setText`. Style `combobox` (`extends = "input"`;
`arrowWidth`, `button`, `buttonActive`, `arrow`, `arrowPaint`/`arrowSkin`). Limitation: with the list
open the `Menu` captures the keyboard, so you cannot type in it or filter the options while writing.

### Tabs
`tabs:addTab("Title", content)` returns the content element (a transparent Container if
omitted). Each content is a child of `Tabs`, fills the area under the header and only the selected tab's
is visible — all keep their own state. Clicking the header or ←/→/Home/End switches tabs
(disabled ones are skipped). `removeTab(i [, destroy])`, `select(i)`, `getSelected()`,
`getContent(i)`, `setTitle`, `setTabEnabled`, `setTabClosable`, `closeTab`. With `closable = true` each tab gets a × button (style `closeSize`, `closeGap`, `closeHoverBg`; the middle button also closes): event `tabclose` (`ev.index`, cancelable with `preventDefault`; otherwise the tab is removed and the content destroyed). `change` event (`ev.index`). Style `tabs`
(`tabBg`, `tabHoverBg`, `activeBg`, `tabHeight`).

### Carousel
`GUI.Carousel.new({ autoplay = false, interval = 4, loop = true, pauseOnHover = true, indicators = true, arrows = false, duration = 0.35 })`:
a slide presentation. Each `addSlide(el [, index])` is an element the size of the visible area; the
dots (one per slide, at the bottom center) show the position and go to the slide when clicked, and the
slides can be dragged sideways (with resistance at the ends; going past half or a quick fling
switches slides, at most one per gesture). With `autoplay` it advances every `interval` seconds and, at the
end, goes back to the first (`loop`) or stops; it pauses with the mouse over it, during the drag and with
`pause()`, and any manual switch restarts the count. `select(i [, animated])`, `next()`, `prev()`,
`getIndex()`, `getCount()`, `getSlide(i)`, `removeSlide(i [, destroy])`, `play()`, `pause()`. `change`
event (`ev.index`). Keyboard (focused): ←/→/Home/End. The drag does not steal the mouse from buttons or
sliders inside the slide. Style `carousel` (`barHeight`, `dotSize`, `dotGap`, `dotColor`,
`dotActiveColor`, `arrowBg`, `arrowFg`, `bg`). Uses the core's `scrollX` to shift the strip.
Limitations: autoplay goes back to the start by sliding back (no infinite rotation), one slide per
page (no neighbor "peek") and the transition is always horizontal.

### GraphEditor
`GUI.GraphEditor.new({ gridSize = 24, snap = 0, minZoom = 0.25, maxZoom = 2, allowCycles = false, readOnly = false, types, compatible })`:
a node graph editor (like Blender / Shader Graph). Nodes are data, not child elements
(fast with many nodes): `addNode({ id, title, x, y, w = 160, inputs, outputs, color, bodyHeight,
draw })`, with `x/y` in graph coordinates and ports as names or `{ name, type, multi }`.
`draw(r, node, x, y, w, h, zoom)` draws the node's extra body (height `bodyHeight`), in screen pixels.

Links go from an output to an input: `connect(fromId, fromPort, toId, toPort)` returns the link
or `nil, reason` (`"type"`, `"cycle"`, `"exists"`, `"same"`, `"node"`, `"port"`); `canConnect` only
checks. Equal types or `"any"` match (or use `compatible(fromType, toType)`); the port and
link color comes from the type (`types = { texture = { ... } }` overrides). An input accepts one link
(the new one replaces the old one) unless `multi = true`; an output accepts several. Cycles are refused by default.

Mouse: dragging from a port creates the link (from a connected input, it grabs the end and moves it); dragging
the background box-selects (Shift adds); middle or right button moves the view; the wheel zooms at the
cursor; clicking a link selects it; clicking a node brings it to the front and dragging it moves the whole
selection (`snap` rounds the position). Keyboard (focused): Delete/Backspace removes the selection, Ctrl+A
selects all, Home frames the graph. `readOnly = true` keeps only navigation (pan, zoom, selection).

API: `removeNode`, `getNode`, `getNodes`, `getLinks`, `moveNode`, `disconnect(link)`, `select(id [, additive])`,
`selectAll`, `clearSelection`, `getSelection`, `deleteSelection`, `clear`, `setView(panX, panY, zoom)`,
`zoomAt(lx, ly, zoom)`, `fit([padding])`, `screenToGraph`, `graphToScreen`, `nodeHeight(node)`.
Events (they do not bubble): `connect`/`disconnect` (`ev.link`), `nodeadd`/`noderemove` (`ev.node`), `nodemove`
(on release), `select` (`ev.selection`) and `linkrelease` (link released on empty space: `ev.node`, `ev.port`,
`ev.output`, `ev.x`, `ev.y` in the graph — use it to open a node-creation menu). Style `graph` (`bg`,
`gridColor`, `gridMajorColor`, `nodeBg`, `nodeBorder`, `nodeRadius`, `headerBg`, `headerFg`,
`selectedColor`, `boxFill`). Limitations: no grouping/comments or reroute, no minimap, no
undo, no editable fields inside the node (the body is drawing only), single link selection, and the
text disappears at a zoom below 0.45.

### Accordion
`GUI.Accordion.new({ multiple = false, collapsible = true, duration = 0.18, gap = 0 })`: a stack of
collapsible sections; with a single section it works as a *collapsible*. `acc:addSection(title, content
[, { open, height, enabled }])` returns the content (any element), which sits in a clipped body
that opens and closes with a height transition. The body height is `opts.height`, otherwise the measure of the
content's layout engine, otherwise the content's requested height. Without `multiple`, opening a section closes
the others; without `collapsible`, the only open section does not close. `setOpen(i, open [, animated])`,
`toggle(i)`, `isOpen(i)`, `expandAll()` (only with `multiple`), `collapseAll()`, `getSection(i)`,
`getCount()`, `removeSection(i [, destroy])`, `setTitle`, `setSectionEnabled`. `toggle` event
(`ev.index`, `ev.open`) per section that changes. Keyboard (focused): ↑/↓/Home/End move the active header and
Enter/Space toggle (disabled ones are skipped). The height follows the sections: in a parent with an engine use
`layoutProps = { height = "auto" }`; with a fixed `h`, the excess is clipped. Style `accordion`
(`headerHeight`, `headerBg`, `headerHoverBg`, `bodyBg`, `borderWidth`, `borderColor`, `focusColor`).
Limitations: the arrow is made of rectangles (no animated rotation), no internal scrolling when `h` is fixed and the
body is measured again on every layout (cheap for a few sections).

### Markdown
`GUI.Markdown.new({ text = "# Title\n...", baseDir = "docs" })`: a scrollable, selectable viewer for Markdown
(`setText(md)`, `setFile(path)` reading through `love.filesystem`). Supports headings, paragraphs,
**bold**, *italic*, ~~strike~~, `inline code`, links (also bare URLs), nested bullet/ordered/task lists,
block quotes, rules, GFM tables (column alignment, cells that wrap), images (local files; a placeholder when
missing) and fenced code with syntax highlighting (`Syntax.get(lang)`).
- **Links:** clicking one emits `"link"` (`ev.url`); the widget never opens URLs itself.
- **Selection:** drag, double click (word), triple click (line), `Ctrl+A`, `Ctrl+C`, `Esc` to clear;
  `getSelectedText()`, `selectAll()`, `clearSelection()` and a `"select"` event (`ev.text`). Copied text keeps
  paragraph breaks, list markers and tab-separated table cells.
- **Style (`markdown`):** `link`, `codeBg`, `quoteBar`, `rule`, `monoFontPath`, `selection` plus the usual
  `bg`/`fg`/`padding`/`fontSize`.
- **How it draws:** the parser (`render/markdown.lua`) has no LÖVE dependency. Layout runs only when the text, the
  width or the theme changes (a height-only resize does not) and produces flat draw items; drawing visits just the
  viewport, found through vertical bands. Text lines are drawn from `TextBatch`es created on first use and dropped
  when offscreen, always on whole pixels (so glyphs stay sharp); italics shear the batch with `draw`'s `kx`, using a
  `nearest`-filtered copy of the font.
- **Limits:** code lines are clipped, not wrapped; images load from local files only; the selection is cleared when
  the layout changes (resize, theme).
Cost (see `love . --bench markdown`): ~2 ms to lay out 10 KB of Markdown, ~9 ms for 51 KB, ~0.15 ms per frame.

### RichText
`GUI.RichText.new({ text = "[b]Bold[/b] and [color=red]red[/color]", wrap = true, scrollable = true })`: an element
for rendering formatted rich text using BBCode markup.
- **BBCode tags:** `[b]` (bold), `[i]` (italic), `[u]` (underline), `[s]`/`[strike]` (strikethrough),
  `[color=#hex|name]` (custom text color), `[bg=#hex|name]` (text highlight/background), `[size=N]` (font size in px or +/-/em),
  `[font=path|mono]` (custom face or monospace), `[url=link]text[/url]` (interactive link), `[code]` (inline or block code),
  `[img width=N height=N]path[/img]` (inline image), `[icon]name[/icon]` / `[icon=name]` / `[icon size=N]name[/icon]` (inline icon), `[quote=author]` (block quote),
  `[h1]`..`[h6]` (headings), `[list]`..`[/list]` (ordered or bulleted lists with `[*]`), `[align=left|center|right|justify]`,
  `[hr]` (horizontal rule) and `[br]` (hard break). Literal brackets can be escaped with `[[` and `]]`.
- **Standalone Parser:** `GUI.BBCode` (`render/bbcode.lua`) has no LÖVE dependency and provides `parse(text)`, `strip(text)` and `toColored(text, defaultColor)` for direct use with `love.graphics.print`.
- **Links & Interaction:** mouse hover changes cursor to `"hand"`; clicking emits `"link"` (`ev.url`). Right-click offers a context menu to copy the link, copy selected text or select all.
- **Selection:** drag to select, double click (word), triple click (line), `Ctrl+A`, `Ctrl+C`, `Esc` to clear.
- **Sizing:** supports word wrap, auto height measurement (`measureSelf()`), and automatic integrated scrollbar when content exceeds the element's height.
- **Style (`richtext`):** `link`, `codeBg`, `quoteBar`, `rule`, `monoFontPath`, `selection`, `padding`, `lineSpacing`.

### LogView
`GUI.LogView.new({ maxLines = 1000, autoScroll = true, showTime = false, levelColors = {...} })`: a scrollable,
virtualized text log (on top of `RowView`, fixed-height rows, monospaced font). Each entry is
`{ text, level, time }`; text with `\n` becomes several entries. `log(text, level)` (default level `"info"`)
and the shortcuts `info/warn/error/success/debug`; `clear()`, `getEntries()`, `getText(level?)`,
`setMaxLines(n)`, `scrollToEnd()`. Past `maxLines`, the oldest are discarded. With
`autoScroll` the end follows the new lines, unless the user has scrolled up. Colors per
level in `LogView.levelColors` (`warn`, `error`, `success`, `debug`, `input`; `info` uses the
style's color). Selection as in `List`; Ctrl+C copies the selected lines. `log` event (`ev.text`,
`ev.level`, `ev.count`). Style `log` (`extends = "list"`, monospaced font). Limitations: no line wrapping (it scrolls
horizontally; the maximum width only shrinks with `clear()`) and one color per entry.

### Console
`GUI.Console.new({ prompt = "> ", maxLines, maxHistory = 100, showTime, echo = true, placeholder })`: a
`LogView` (`console.log`) plus a command field (`console.input`). Enter echoes the line (level
`"input"`), stores it in the history (↑/↓ walk through it, preserving the draft) and runs it. The first word is
the command; the rest are arguments separated by spaces (quotes group). `register(name, fn, help)`
(`fn(args, console)`; the return value is printed and Lua errors become `error` lines), `unregister`,
`execute(line)`, `print/info/warn/error/success/debug`, `clear()`, `getHistory/setHistory`,
`focusInput()`. Built in: `help` and `clear`. `command` event (`ev.line`, `ev.name`, `ev.args`,
`ev.known`). `GUI.Console.window(gui, { title, x, y, w, h, console = {...} })` creates the window and returns
`(window, console)`. Limitation: no Tab autocompletion.

### Decisions and limitations of the advanced widgets
- Fixed-height rows (needed to virtualize without measuring everything); no variable-height rows.
- Table: no column resizing/reordering; text clipped per column. Horizontal scrolling when the columns exceed the width (wheel with Shift or `dx`, ←/→ arrows; `hscroll = false` disables it; columns without `width` have `minWidth`, default 40). `RowView` offers the `getContentFullWidth()` hook for other subclasses.
- Tabs: when the tabs do not fit, the header gets arrows at the ends and scrolls with the mouse wheel (the selected tab is brought into view); the
  close button per tab is optional (`closable = true`).
- Menu: the menu bar is the `MenuBar` (below); mnemonics through `openByMnemonic`; the items accept `icon`; the
  shortcut (`shortcut`) is only displayed (what runs it is `keyboard:bind`). Only one root menu open at a time.
- No drag selection (rubber band) and no drag and drop.
- The "v"/">" arrows and the item mark use text/squares, not icons (they depend on the theme's font; in the
  win98 theme accented letters such as "Á" do not exist in the font and come out as a square).

## MenuBar

A horizontal bar of menus (`GUI.MenuBar`, style `menubar`). Each entry is `{ text, items, enabled, mnemonic }`;
`items` is a list of `GUI.MenuItem` or a function that returns it (called on every open, useful for
checked items). Clicking a title opens the `Menu` right below (clicking again closes); with a menu open, hovering
another title or using Left/Right switches menus. The previous focus is returned on closing and
clicking the title does not take focus from the field that had it. Events: `open` (`ev.index`) and `close`. API: `setMenus`,
`open(i)`, `close()`, `isOpen()`, `openByMnemonic(key)` (bind it to a shortcut `alt+a`). `Menu` gained the hooks
`outsideMove` and `sideNav`, used by the bar. Limitations: Alt alone does not activate the bar; titles that do not fit
the width are cut off.

## FileDialog

`GUI.FileDialog.show(gui, opts)` opens a modal window for `mode = "open" | "save" | "directory"` and returns the
`Window`, which emits `select` (`ev.path`) or `cancel` (once). Options: `title`, `dir`, `name`, `filters`
(`{ name, patterns }`), `fs`, `onSelect`, `onCancel`, `confirmOverwrite`, `showHidden`, `w`, `h`. Double-clicking
a folder enters it, a file confirms; in "save" the filter's extension (`*.ext`) is appended and
overwriting asks for confirmation. File access goes through an adapter `{ list(dir), exists(path) }`;
`FileDialog.loveFs(root, impl)` is the default (`love.filesystem`, only the data directory and the game folder). For
system folders, write an adapter on top of nativefs/lfs. Pure helpers: `join`, `parent`, `normalize`,
`matches`, `entries`. Limitations: no folder shortcuts, no multiple selection, no folder creation.

## Window Docking (`window/dock.lua`)

Enable docking with `GUI.new({ docking = true })`, `gui:setDocking(true)`, or by passing `dock = "left"|"right"|"top"|"bottom"|"center"|"tab"` when creating a window:

```lua
local gui = GUI.new({ docking = true })
local inspector = gui:createWindow({ title = "Inspector", dock = "left", dockRatio = 0.25 })
local outliner  = gui:createWindow({ title = "Outliner",  dock = "right", dockRatio = 0.25 })
local viewport  = gui:createWindow({ title = "Viewport",  dock = "center" })
local console   = gui:createWindow({ title = "Console",   dock = "tab", dockTarget = inspector })
```

- **Interactive Edge Docking & Splitters:** dragging a dockable window near the outer edges of the manager (`left`, `right`, `top`, `bottom`) or onto the 5-way compass over another window splits the workspace with an interactive `DockSplitter` bar.
- **Automatic Tab Grouping & Tear-Off:** dropping a window onto another window's title bar (or center compass) groups both windows into a shared tab bar (`DockNode`). Clicking tabs switches the active window; dragging tabs horizontally reorders them (`node:moveTab`); dragging a tab vertically out (`> 14` px) tears it off into a standalone floating window.
- **API:** `win:dock(side, target, ratio)`, `win:undock(x, y)`, `win:isDocked()`, `win:isEdgeDocked()`, `win:getDockNode()`. Events: `"dock"`, `"undock"` on `Window`, and `"dockchange"` on `WindowManager`.

## Native Drag & Drop and `love.filedropped` (`core/dnd.lua`)

- **Between Widgets:** call `el:setDraggable(true, { data = ..., type = "item", label = "Sword", icon = "..." })` on any source element and `target:setDropTarget("item")` (accepts `true`, a type string, a list of type strings, or a filter function `fun(data, dragType, source, target): boolean`). Listen to `"drop"` (`ev.data`, `ev.dragType`, `ev.source`, `ev.dropIndex`). Press `Escape` to cancel an active drag.
- **Reordering & Cross-Widget Drops:**
  - `Tabs`: `reorderable = true` (reorders tabs by dragging, emits `"tabmove"`), `allowTabDrop = true` (accepts tabs dragged from another `Tabs` widget), `tabs:moveTab(from, to)`.
  - `List` / `Table` / `Tree`: `reorderable = true` (reorders rows with an insertion line indicator, emits `"rowmove"`), `draggableRows = true` (allows dragging rows out to other widgets), `list:moveItem(from, to)`, `table:moveRow(from, to)`.
- **OS File & Folder Drop (`love.filedropped` / `love.directorydropped`):** `gui:attach()` automatically hooks `love.filedropped` and `love.directorydropped` (or call `gui:filedropped(file, x, y)` / `gui:directorydropped(path, x, y)` directly). Dispatches `"filedrop"` (`ev.file`, `ev.path`, `ev.x`, `ev.y`, `ev.lx`, `ev.ly`) and `"directorydrop"` (`ev.path`), which bubble from the element under the cursor.

