# love-gui API Reference

Welcome to the **love-gui API Reference**. This documentation provides a comprehensive, fast-lookup catalog of every module, class, layout engine, and widget in `love-gui`.

Each entry documents:
- **Constructor signature** and options
- **Properties table** with types, defaults, and descriptions
- **Methods table** with signatures and return values
- **Events emitted** with payload structures
- **Theming & Style keys**
- **Ready-to-use code examples**

---

## Quick Navigation Index

### 1. Core Architecture
- [Core API Reference](core.md)
  - [`GUI`](core.md#gui-module) — Library entry point, helpers, workspace state, font fallbacks
  - [`GUI.Context`](core.md#guicontext) — GUI instance, lifecycle (`update`, `draw`, `attach`), input routing
  - [`GUI.Element`](core.md#guielement) — Base element class, hierarchy, bounds, events, styles, layout
  - [`GUI.DragDrop`](core.md#guidragdrop) — Global drag-and-drop system

### 2. Layout Engines
- [Layouts Reference](layouts.md)
  - [`GUI.layout.Flex`](layouts.md#guilayoutflex) — Flexbox layout (direction, wrap, align, justify, gap)
  - [`GUI.layout.Grid`](layouts.md#guilayoutgrid) — Grid layout (columns, rows, cell spans, gaps)
  - [`GUI.layout.Anchors`](layouts.md#guilayoutanchors) — Relative edge anchors and proportional offsets
  - [`GUI.layout.Absolute`](layouts.md#guilayoutabsolute) — Direct pixel coordinate positioning

### 3. Basic & Display Widgets
- [Basic Widgets Reference](widgets-basic.md)
  - [`GUI.Label`](widgets-basic.md#guilabel) — Text label with alignment, wrap, icons, and inline markup
  - [`GUI.Button`](widgets-basic.md#guibutton) — Push button with icons, alignment, and action events
  - [`GUI.ImageButton`](widgets-basic.md#guiimagebutton) — Button with image/sprite quads, toggle states, and tints
  - [`GUI.Badge`](widgets-basic.md#guibadge) — Status pill, numerical counter, and notification tags
  - [`GUI.Separator`](widgets-basic.md#guiseparator) — Horizontal or vertical divider line
  - [`GUI.Image`](widgets-basic.md#guiimage) — Texture rendering with scaling modes, quads, and custom shaders
  - [`GUI.ImageViewer`](widgets-basic.md#guiimageviewer) — Interactive pannable and zoomable image canvas
  - [`GUI.Tooltip`](widgets-basic.md#guitooltip) — Hover popup tooltips with delay and auto-positioning
  - [`GUI.Toast`](widgets-basic.md#guitoast) — Non-blocking notification banners with auto-dismiss

### 4. Input & Control Widgets
- [Input Widgets Reference](widgets-inputs.md)
  - [`GUI.TextInput`](widgets-inputs.md#guitextinput) — Single-line text input with selection, clipboard, and filter
  - [`GUI.TextArea`](widgets-inputs.md#guitextarea) — Multi-line text editor with scrollbars and word wrapping
  - [`GUI.SpinBox`](widgets-inputs.md#guispinbox) — Numeric input with step buttons, keyboard step, and clamping
  - [`GUI.Slider`](widgets-inputs.md#guislider) — Linear continuous/stepped value slider (horizontal/vertical)
  - [`GUI.Dial`](widgets-inputs.md#guidial) — Circular rotary knob with angle limits, deadzones, and drag
  - [`GUI.Checkbox`](widgets-inputs.md#guicheckbox) — Boolean toggle check box with label and icon
  - [`GUI.Radio`](widgets-inputs.md#guiradio) — Mutually exclusive radio buttons with group assignment
  - [`GUI.Toggle`](widgets-inputs.md#guitoggle) — Animated switch toggle button
  - [`GUI.Stepper`](widgets-inputs.md#guistepper) — Multi-step progress wizard with clickability policies
  - [`GUI.ColorPicker`](widgets-inputs.md#guicolorpicker) — Full-featured color picker with hue/alpha bars, palette, and hex

### 5. Containers & Organization
- [Containers Reference](widgets-containers.md)
  - [`GUI.Container`](widgets-containers.md#guicontainer) — Base panel container with clipping, background, and scrolling
  - [`GUI.RowView`](widgets-containers.md#guirowview) — Virtualized high-performance row container for large item sets
  - [`GUI.Scrollbar`](widgets-containers.md#guiscrollbar) — Standalone or embedded scrollbar with thumb dragging
  - [`GUI.Accordion`](widgets-containers.md#guiaccordion) — Collapsible accordion panels with animations
  - [`GUI.Carousel`](widgets-containers.md#guicarousel) — Slide pagination container with swipe and page dots
  - [`GUI.Tabs`](widgets-containers.md#guitabs) — Tabbed multi-view container with closable tabs and icons

### 6. Data & Collections
- [Data Widgets Reference](widgets-data.md)
  - [`GUI.List`](widgets-data.md#guilist) — Single or multi-select item list with keyboard navigation
  - [`GUI.ListView`](widgets-data.md#guilistview) — Templated list with custom item renderers
  - [`GUI.Tree`](widgets-data.md#guitree) — Hierarchical node tree with expand/collapse, icons, and selection
  - [`GUI.Table`](widgets-data.md#guitable) — Multi-column data grid with resizable columns, sorting, and cell renderers
  - [`GUI.Inspector`](widgets-data.md#guiinspector) — Schema-driven property grid with type-specific editors
  - [`GUI.LogView`](widgets-data.md#guilogview) — Auto-scrolling terminal/log viewer with log levels and timestamps
  - [`GUI.Breadcrumb`](widgets-data.md#guibreadcrumb) — Navigation trail with middle item collapsing (`...`)

### 7. Menus & Toolbars
- [Menus Reference](widgets-menus.md)
  - [`GUI.Menu`](widgets-menus.md#guimenu) — Popup context menu with submenus, shortcuts, checks, and icons
  - [`GUI.RadialMenu`](widgets-menus.md#guiradialmenu) — Circular pie menu for rapid mouse, gamepad, and keyboard selection
  - [`GUI.MenuBar`](widgets-menus.md#guimenubar) — Top application menu bar with keyboard Alt activation
  - [`GUI.Dropdown`](widgets-menus.md#guidropdown) — Popdown selection menu for picking from a list of options
  - [`GUI.ComboBox`](widgets-menus.md#guicombobox) — Editable text input with autocomplete dropdown list
  - [`GUI.Toolbar`](widgets-menus.md#guitoolbar) — Horizontal/vertical tool button bar with overflow dropdown
  - [`GUI.StatusBar`](widgets-menus.md#guistatusbar) — Bottom status bar with segments and temporary messages

### 8. Advanced & Specialized
- [Advanced Widgets Reference](widgets-advanced.md)
  - [`GUI.CodeEditor`](widgets-advanced.md#guicodeeditor) — Syntax-highlighting code editor with line numbers and indentation
  - [`GUI.Syntax`](widgets-advanced.md#guisyntax) — Syntax lexers (Lua, JSON, etc.) and custom lexer registration
  - [`GUI.Markdown`](widgets-advanced.md#guimarkdown) — Document viewer rendering GitHub Flavored Markdown
  - [`GUI.RichText`](widgets-advanced.md#guirichtext) — Rich styled text container with inline BBCode tags
  - [`GUI.Canvas`](widgets-advanced.md#guicanvas) — Free-form drawing area with pan, zoom, and coordinate transforms
  - [`GUI.GraphEditor`](widgets-advanced.md#guigrapheditor) — Node graph editor with draggable nodes, pins, and bezier links
  - [`GUI.Console`](widgets-advanced.md#guiconsole) — In-game developer console with history, commands, and output
  - [`GUI.Dialog`](widgets-advanced.md#guidialog) — Modal dialogs (`alert`, `confirm`, `prompt`, `custom`)
  - [`GUI.FileDialog`](widgets-advanced.md#guifiledialog) — Open/Save filesystem browser dialog

### 9. Windowing & Docking
- [Window & Docking Reference](window-docking.md)
  - [`GUI.Window`](window-docking.md#guiwindow) — Movable, resizable desktop window with title bar and buttons
  - [`GUI.WindowManager`](window-docking.md#guiwindowmanager) — Manager for window stacking, focus, snapping, and workspaces
  - [`GUI.Dock`](window-docking.md#guidock) — Docking layout manager with splitters, edge docking, and tabbed docks

### 10. Touch Controls (mobile games)
- [Touch Control Widgets Reference](widgets-touch.md)
  - [`GUI.TouchControls`](widgets-touch.md#guitouchcontrols) — Overlay that anchors the controls to the screen corners and safe area
  - [`GUI.Joystick`](widgets-touch.md#guijoystick) — Fixed or floating virtual analog stick
  - [`GUI.TouchButton`](widgets-touch.md#guitouchbutton) — Round action button with cooldown
  - [`GUI.ButtonCluster`](widgets-touch.md#guibuttoncluster) — Diamond of up to four buttons, multi-touch
  - [`GUI.TouchPad`](widgets-touch.md#guitouchpad) — Free-look / aim area with sensitivity and inertia
  - [`GUI.TouchSlider`](widgets-touch.md#guitouchslider) — Large throttle-style slider with spring-back
  - [`GUI.RadialButton`](widgets-touch.md#guiradialbutton) — Hold, drag and release radial menu
  - [`GUI.DPad`](widgets-touch.md#guidpad) — Directional cross with 4 or 8 directions
  - [`GUI.AimButton`](widgets-touch.md#guiaimbutton) — Ability button aimed by dragging (MOBA style)
  - [`GUI.SteeringWheel`](widgets-touch.md#guisteeringwheel) — Steering wheel that springs back to the center

