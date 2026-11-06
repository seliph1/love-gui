# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versioning follows
[SemVer](https://semver.org/).

## [Unreleased]

## [1.1.0] - 2026-11-05

### Added
- Touch emulation for mouse input in `Context:attach` (`emulateTouch` and `emulateTouchKey` options): allows testing touch controls and multi-touch gestures on desktop using the mouse without requiring a touchscreen.
  - Holding Alt during mouse down emulates touch events (`opts.emulateTouch = true` or `"alt"`), or unconditionally with `"always"`.
  - Configurable toggle shortcut (e.g. `emulateTouchKey = "f11"`).
  - Holding Shift during mouse press/drag simulates a two-finger pinch gesture centered on the screen.
- Native touch scrolling with inertial momentum and rubber-band overscroll bounce physics across scrollable widgets:
  - `TextInput`: vertical and horizontal touch drag scrolling, flick velocity, spring-back bounce, plus multi-tap gesture detection (single tap to focus and place cursor, double tap to select word, triple tap to select line).
  - `Container`: inertial touch scrolling and bounce physics.
  - `Markdown` and `RichText`: touch scrolling and overscroll bounce support.
  - `Scrollbar`: touch interaction handling.
- Inspector benchmark suite (`testing/benchmark.lua`): measures creation, update, hit-test, and draw passes for complex property grids and deeply nested element trees.
- Touch gesture and control test suite: added comprehensive automated test cases in `testing/test_touch.lua` (covering touch scroll, rubber-band overscroll physics, momentum velocity, multi-tap selection, and pinch zoom).
- Event type annotations: documented touch control event fields (`vx`, `vy`, `magnitude`, `angle`, `dir`, `aimed`) in `core/events.lua` for Joystick, DPad, AimButton, and SteeringWheel.
- Icon registry: added optional `filter` field in icon definitions (e.g. `"linear"` for flat vector icons).

### Changed
- `GUI.SteeringWheel`: redesigned visuals with a static outer plate, range ticks, grip marks, hub outline, and non-overlapping fan mesh spokes.
- Zero-allocation rendering and GC optimizations:
  - `Renderer:bitmap`: parses row spans with byte checks and caches runs per pixmap, eliminating per-frame string allocations in pixel-art themes.
  - `Badge`: cached display text and subtle/close color tables during drawing.
  - `CodeEditor`: static syntax style key mapping and cached gutter colors.
  - `SpinBox`: cached format strings, static button state tables, and clamped history size.
  - `Accordion`: reused header paint state table during draw passes.
  - `win98` theme: memoized radio button palette tables.
- Showcase: improved layout wrapping for shaders and overlay options on narrower windows; updated touch controls page.

### Fixed
- Text font cache: initialized sub-tables for `self.byPath` and fixed LuaCATS type annotations in `render/text.lua`.
- Color picker: fixed readout label width and avoided unnecessary text reflow on color updates.

## [1.0.3] - 2026-11-04

### Changed
- Workspaces (states) now live only in the `Context`: `ctx:getWorkspace()` / `ctx:setWorkspace(id)`. `Window` no longer re-implements the logic: it inherits it from `Element`, so windows and plain elements behave the same way. `ctx:setWorkspace` also drops focus, hover and drags that end up hidden at once, with or without a window manager.
- `Window.new` no longer tags the window with a default state; `ctx:createWindow` still does (the state active at creation).
- `Renderer:iconText` (and so List, Table, Tree, Tabs, Dropdown, ...) scales an icon that overflows its row by more than 4 px to `h - 2`, and `List:getItemIconBounds` follows, so large icon sets fit in rows. Icons of 16 px are not touched, even in compact rows.
- `GUI.DPad` has a new look: a round plate with four chamfered, outlined keys around a hub, lit keys for the held direction and a dot that points where the thumb is. The style keys changed (`plate`, `plateBorder`, `armBorder`, `hub`, `thumb` were added).

### Removed
- `GUI.workspace`, `GUI.getWorkspace()` and `GUI.setWorkspace()`: a module-wide state that no context read. Use `gui:setWorkspace(id)`.
- The aliases `sticky` and `all_workspaces`, and the reserved IDs `"all"` and `"*"`. Use `allWorkspaces = true`; every other value is now a valid state ID.

### Added
- Shorter widget code (all optional, the long forms keep working): `on = { event = fn }` registers listeners from any constructor; `grow` / `shrink` / `alignSelf` and `w = "auto"` / `h = "auto"` are accepted as flat props (merged into `layoutProps` without mutating a shared table); `add(a, b, c)` and `add({ a, b, c })` append several children at once (also on `Window` and `Context`); `Label("text")`, `Button("text", onAction, props)`, `Checkbox` / `Radio` / `Toggle("text", checked, onChange, props)` positional constructors, also via `Class.new(...)`. Custom classes opt in with `Class.positional` / `Class.positionalEvent`.
- `Renderer:renderTo(canvas, fn)`: draws into a canvas isolated from the clip and opacity of the current frame.
- `GUI.FileDialog.show` option `rich = true`: file-type icons, file sizes, icon buttons with tooltips (up, refresh), icons on the title bar and buttons, and a summary line. The default look is unchanged. New helpers `FileDialog.iconFor(name, isDir)` and `FileDialog.formatSize(bytes)`; `loveFs` now reports `size` for files.
- On-screen touch controls for mobile games, all multi-touch (each finger drives its own control) and also usable with the mouse: `GUI.Joystick` (fixed or floating, deadzone, `vx`/`vy`/`magnitude`/`angle`), `GUI.TouchButton` (press/release/action, cooldown with a sweeping pie), `GUI.ButtonCluster` (up to four buttons in a diamond), `GUI.TouchPad` (free-look deltas, sensitivity, `invertY`, inertia, taps), `GUI.TouchSlider` (vertical or horizontal, spring-back with `returnTo`), `GUI.RadialButton` (hold, drag toward a slice and release to choose, built on `GUI.RadialMenu`) and `GUI.TouchControls` (overlay that fills the screen, anchors controls to the corners with `place`, respects the safe area, `show`/`hide`/`setOpacity`). The shared `GUI.TouchControl` base turns touch and mouse into one pointer model for custom controls. All are available in the DSL. See `docs/api/widgets-touch.md`.
- Showcase: new "Touch controls" page with a small game stage driven by the joystick, look pad, face buttons, radial wheel and throttle slider, plus overlay options (floating stick, show/hide, opacity).
- More touch controls: `GUI.DPad` (4 or 8 directions, slide the finger to change direction, `isDown`), `GUI.AimButton` (MOBA-style ability: drag to aim, lift to cast, a tap casts without aiming, cooldown starts on cast) and `GUI.SteeringWheel` (turns with the finger up to `maxAngle`, springs back, `value` -1..1). `GUI.Joystick` gained `follow = true`: a dynamic stick whose base is dragged along by a finger that goes past the radius.
- Icons on the touch controls: `icon` / `iconSize` / `iconColor` on `TouchButton` (and so `AimButton`, `RadialButton` and the buttons of `ButtonCluster`), the `Joystick` knob, the `TouchSlider` thumb and the `SteeringWheel` hub; the `DPad` takes `icon` (turned to point along each key) or `icons = { up, right, down, left }` in place of its arrows. An unknown icon falls back to the text. The controls keep a neutral translucent look that ignores the theme (override with `style`), and a disabled control is drawn faded.
- Icon packs `flat-x` (96 px) and `flat` (48 px): the Kenney "Mobile Controls" flat icons (CC0), 42 each (`fire`, `sword`, `crosshair`, `steering_wheel`, `button_a`, ...), credited in `CREDITS.md`. Icon sets can ask for linear filtering (`filter = "linear"` in the index or in `Icons.register`); the flat sets do, the old ones keep `nearest`.
- `Renderer:icon(ref, x, y, size, color, rotation)`: optional `rotation` (radians) turns the icon around its center.
- Showcase: the Icons page browser now lists the flat sets (`flat-x:`, `flat:`), previews them on a dark panel (they are white).
- `GUI.RadialMenu:getSliceUnder(lx, ly, anyDistance)`: with `anyDistance` it also matches beyond the outer radius (selection by direction only).

### Fixed
- `GUI.TouchButton` with a `cooldown`: the label and the countdown were printed over each other. While cooling down only the time left is shown (an icon stays, dimmed under the pie).
- Touch controls: disabling a control while a finger is on it now still delivers its `"release"`/`"cancel"` event (a disabled element gets no events, so the game never heard the finger leave).
- `GUI.RadialMenu` no longer allocates tables on every frame while drawing (slice angles, sector vertices and default colors are reused): the garbage of an open menu dropped from about 4 KB to almost nothing per frame.
- `GUI.Canvas`: `onDraw` now always draws relative to the widget. It used to draw relative to the screen while pan was 0 and zoom was 1, so the content was usually invisible.
- `GUI.Canvas`: `useCanvas` no longer cuts the content with the widget's clip, tints it with the last color, or applies alpha and opacity twice, and it now follows the global UI scale.
- `GUI.Canvas`: fractional sizes no longer recreate the cached canvas on every frame.
- `GUI.Canvas`: `focusable = false` is now respected.
- `GUI.Canvas`: `drawSelf` now always pairs `pushClip` with `popClip`.

## [1.0.2] - 2026-11-03

### Added
- `GUI.Canvas`: Custom drawing area and viewport with pan, zoom, checkerboard background, and coordinate transforms (`toWorld`, `worldToLocal`, `globalToWorld`, `worldToGlobal`, `setZoom`, `zoomAt`, `setPan`, `centerOn`, `resetView`, `redraw`).
- `GUI.RadialMenu`: Circular pie menu with slice highlighting, mouse/gamepad/keyboard control, sectors with gap/angles, and modal popup support.
- `GUI.ImageButton`: Button displaying Image or Quad with per-state textures, tints, toggle behavior, and label layout.
- Gamepad analog navigation improvements for diagonal stick angle resolution and radial slice selection.

### Fixed
- Fixed showcase sidebar list reordering to synchronize page order on `rowmove` events.
- Fixed gamepad axis routing and stop-propagation in `RadialMenu`.

## [1.0.1] - 2026-11-02

### Added
- Window Workspace System (`love-gui/window/window.lua`, `love-gui/window/manager.lua`, `love-gui/core/context.lua`):
  - Global workspace state on `GUI` (`GUI.workspace`, `GUI.getWorkspace()`, `GUI.setWorkspace(id)`), `Context` (`ctx:getWorkspace()`, `ctx:setWorkspace(id)`), and `WindowManager` (`mgr:getWorkspace()`, `mgr:setWorkspace(id)`).
  - Windows check their workspace ID (`win.workspace` / `win:getWorkspace()`) against the active global workspace.
  - Windows that do not belong to the active global workspace do not draw anything on screen and do not update (`win:update` and `win:draw` skip execution).
  - Window property `allWorkspaces = true` (or `win:setAllWorkspaces(true)` / `win:isAllWorkspaces()`) to make a window appear in all workspaces unconditionally.
  - Hit testing, modal backdrops, and window activation automatically respect active workspaces.

## [1.0.0] - 2026-11-02

Production release (`GUI._VERSION = "1.0.0"`). All planned features, extensive widget suite, docking system,
drag-and-drop, DSL/JSON layout loader, gamepad/touch accessibility, full test coverage, and documentation are complete.

### Added
- Window Docking System (`window/dock.lua`): binary split tree (`DockNode`), automatic tab grouping,
  interactive splitters, and drop-zone previews (Blender / Godot / VS Code style).
- Native Drag & Drop (`core/dnd.lua`): arbitrary payloads between elements, drag badges, drop target highlighting,
  and reordering within widgets.
- Declarative UI DSL and layout loader (`core/dsl.lua`, `core/json.lua`): `GUI.build`, `GUI.loadLayout`, `GUI.fromJSON`,
  custom components (`GUI.registerComponent`), two-way state binding, and selector queries (`getById`, `query`, `queryAll`).
- Gamepad spatial navigation (`accessibility/gamepad.lua`) and touch gestures (`core/touch.lua`).
- Theme package `template` (`themes/template/`): a sprite-sheet skeleton for an original pixel-art style, with one
  delimited cell per skin state (`layout.lua`), a wireframe `sheet.png`, an annotated `guide.png` and an art brief
  (`SPEC.md`), all generated by `gen/` (LÖVE). New optional style properties: `minimizeSkin`, `maximizeSkin`,
  `restoreSkin` (window buttons) and `tabActiveSkin`, `tabHoverSkin` (tabs).
- 9-patch tiling: `NinePatch` option `tile = true` (repeat the centre at its original size) or `"all"` (edges too),
  also available as the `tile` field of a skin spec.
- Widgets: `Dial` (rotary knob), `Stepper` (wizard progress) and `Breadcrumb` (navigation path with collapsing), with the
  `dial`, `stepper` and `breadcrumb` styles in the `classic` theme (inherited by the others), DSL support,
  tests and a demo on the gallery's Inputs page.
- Widget `Inspector`: a property grid (Godot / Unity / Blender style) that edits any table from a schema. Collapsible
  categories, filter box, draggable label column, scrubbable numeric labels, typed editors (string, text, number, int,
  range, bool, enum, color with channel sliders and theme tokens, vec2-4, string list, buttons, custom), dotted key paths,
  defaults with revert buttons, `validate`, dynamic `visible`/`enabled`, and `beginedit`/`change`/`endedit` events that
  group a whole drag or typing session into one undo step. `inspector` style in the `classic` theme, DSL support, tests
  and a gallery card.
- Widgets: `Toolbar` (buttons, toggles, radio groups, separators, spacers and embedded widgets, with an overflow menu and arrow-key
  navigation), `StatusBar` (segments with width, alignment and click, temporary messages with `say`) and `ColorPicker` (shader plane,
  hue/alpha bars, hex and RGBA fields, old/new swatches, palette, and `ColorPicker.show` as a modal window). The color math moved to
  `render/color.lua`, and the color picker app now uses the widget.
- `GUI.Dialog`: `confirm`, `alert`, `prompt` and `show` modal windows sized to the message, with default/cancel buttons, Enter/Esc and
  validation. Styles `toolbar`, `toolbutton`, `statusbar`, `statussegment` and `colorpicker` in `classic` (inherited by the others) and
  specific looks in `win98` (bevelled toolbar buttons and status fields, raised `inspector` headers) and `cs2d`; DSL support, tests and
  a gallery page ("Bars and dialogs").

### Changed
- UI builder (`love . builder`): the properties tab is now an `Inspector` driven by a schema per widget type
  (`UIBuilder.schemaFor`): identity with validated ids, per-type properties with defaults taken from the palette,
  container layout, size and flex, background/text colors, opacity, enabled/visible/tooltip and the Duplicate/Delete/Up/Down
  actions. One undo step per edit gesture; `app.builder` also exposes `inspector`, `undo`, `redo` and `getRefs`. Its toolbar and
  status bar are now the `Toolbar` and `StatusBar` widgets, and the toolbar labels no longer use symbols missing from the font.
- The gallery's bottom bar is a `StatusBar`.

## [0.0.1] - 2026-10-31

First version (`GUI._VERSION = "0.0.1"`). The public API may still change.

### Added
- Core: context, element tree, life cycle (input → update → animations → layout → draw), events with
  propagation, keyboard focus and mouse capture.
- Rendering: renderer with nested clipping, text with a font cache, 9-patch, painters.
- Themes: `classic`, `dark`, `light`, `win98` (code only) and packages with sprites (packages with external art like `cs2d` only show up in `Theme.list()` if the files are on disk; manifest with `requires`).
- Layouts: absolute, Flex (with `wrap`), Grid and anchors; box model (border, padding, margin);
  `overflow` with scrolling and a spatial index for many children.
- Widgets: Container, Label, Separator, Button, Checkbox, Radio, Toggle, Image (with shaders),
  ProgressBar, Slider, Tooltip, TextInput, TextArea, CodeEditor, SpinBox, ComboBox, Dropdown, List,
  ListView, Tree, Table, Tabs, Scrollbar, Menu, MenuBar, FileDialog, LogView, Console, Markdown, Carousel,
  Accordion, GraphEditor.
- Windows: manager, dragging, resizing, minimize/maximize, modal windows.
- Animations, keyboard navigation (Tab, shortcuts), icons (FatCow, Pixel Food), syntax highlighting.
- Tooling: debug mode, performance statistics, benchmark (`love . --bench`),
  test suite (`love . --test`), LuaCATS annotations.
- Examples: widget gallery, text editor, color picker, node-based shader editor and 11
  tutorial programs (`examples/tutorial/`, `love . tutorial <name>`) covered by tests.
- Documentation: tutorial written from scratch (installation, 11 complete applications, themes, custom
  widget, common mistakes), `docs/getting_started.md`, `docs/faq.md`, an index in `docs/README.md`,
  the API reference in the README and decisions 32 to 39 in `docs/architecture.md`.

### Changed
- The user-facing text of the gallery, the example apps and the library's runtime strings (errors, FileDialog, Console, debug overlay) is in English too.
- Code comments, type annotations and all documentation are in English. The original project plan
  and progress log were archived, in their original language (Portuguese), as `archive/AGENTS.md`.
- Documentation without phase labels; `docs/widgets.md` and `docs/architecture.md` updated (MenuBar, closable
  tabs, icons, themes with sprites, real pending items).
- The benchmark's output labels and scenario names are in English.
- Theme color `heading` (the gallery's headings), falling back to `accent`.
- Theme `win98`: the MS Sans Serif font (proprietary) was replaced by Roboto.
- The test runner pins `love.keyboard.isDown` to `false`, so that Shift/Ctrl held down
  during the suite do not change the result of the Tab and shortcut tests.

### Fixed
- Column Flex: items stretched horizontally (such as `Label` with `wrap`) were measured with the old width on the first pass and got extra height until the next relayout; now `apply` and `measure` measure with the final width.
- An explicit `bg` in `el.style` now beats the theme's skin and painter for the element's background
  (before, in themes with sprites, the theme's panel covered the chosen color, e.g. on the gallery's
  Carousel slides).

### Removed
- Theme `flat` (`UI_Flat_*` sprites, of unknown origin and license).
- Theme `win98` with Godot sprites (replaced by `win98`).
- Font `microsoft_sans_serif.ttf`.
