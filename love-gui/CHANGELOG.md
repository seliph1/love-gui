# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versioning follows
[SemVer](https://semver.org/): while the version is `0.x`, the public API may change between minor
versions, and every incompatible change is recorded here.

## [Unreleased]

### Added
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
  specific looks in `win98css` (bevelled toolbar buttons and status fields, raised `inspector` headers) and `cs2d`; DSL support, tests and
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
- Themes: `classic`, `dark`, `light`, `win98css` (code only) and packages with sprites `sproutlands` and `cs2d` (the art is not distributed and `cs2d` is not even versioned: the theme only
  shows up in `Theme.list()` if the files are on disk; manifest with `requires`).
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
- Theme color `heading` (the gallery's headings), falling back to `accent`; `sproutlands` defines a dark green and adjusts the `graph` style (font 14, white header).
- Theme `win98css`: the MS Sans Serif font (proprietary) was replaced by Roboto.
- The test runner pins `love.keyboard.isDown` to `false`, so that Shift/Ctrl held down
  during the suite do not change the result of the Tab and shortcut tests.

### Fixed
- Theme `sproutlands`: the font path was hard-coded to the folder name `love-gui`; now it is derived
  from the theme's location and works with the folder renamed (`require("libs.ui")`).
- Column Flex: items stretched horizontally (such as `Label` with `wrap`) were measured with the old width on the first pass and got extra height until the next relayout; now `apply` and `measure` measure with the final width.
- An explicit `bg` in `el.style` now beats the theme's skin and painter for the element's background
  (before, in themes with sprites, the theme's panel covered the chosen color, e.g. on the gallery's
  Carousel slides).

### Removed
- Theme `flat` (`UI_Flat_*` sprites, of unknown origin and license).
- Theme `win98` with Godot sprites (replaced by `win98css`).
- Font `microsoft_sans_serif.ttf`.
