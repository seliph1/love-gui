# love-gui Documentation Portal

Welcome to the **love-gui** documentation wiki. `love-gui` is a high-performance, dependency-free GUI library designed specifically for **LÖVE 12.0** (Lua/LuaJIT), featuring draggable and resizable windows, IDE-style docking, 45+ widgets, Flex/Grid/Anchor layouts, customizable themes, gamepad spatial navigation, and mobile multi-touch support.

---

## Where to Start?

| Your Goal | Recommended Starting Point |
|---|---|
| **First time using love-gui?** | Follow the [Getting Started Guide](guides/getting-started.md) to set up your project. |
| **Want to learn by example?** | Check out the [Hands-On Tutorial](tutorial.md) with 11 complete, runnable programs. |
| **Looking up a widget or method?** | Jump straight to the [API Reference Index](api/index.md) or the [Widget Matrix](#master-widget-matrix) below. |
| **Designing complex UI layouts?** | Read the [Layout Engines Guide](guides/layouts.md) for Flexbox, Grid, and Anchors. |
| **Building a desktop app / tool?** | Explore [Windows & Docking Guide](guides/windows-and-docking.md). |
| **Styling and custom themes?** | See the [Theming & Styling Guide](guides/theming-and-styling.md). |
| **Extending with your own widgets?** | Learn in the [Creating Custom Widgets Guide](guides/custom-widgets.md). |

---

## Documentation Structure

```
love-gui/docs/
├── README.md                          <- You are here (Wiki Portal & Master Index)
├── tutorial.md                        <- 11 Step-by-step runnable example programs
│
├── guides/                            <- Topic Guides & Concepts
│   ├── getting-started.md             <- Installation, minimal setup, love callbacks
│   ├── architecture-lifecycle.md      <- Core architecture, Element tree, layout & draw phases
│   ├── layouts.md                     <- Flex, Grid, Anchors, Absolute, auto sizing, scrolling
│   ├── events-and-input.md            <- Mouse, keyboard, gamepad, touch gestures, bubbling
│   ├── windows-and-docking.md         <- Windows, WindowManager, Docking system, Modal Dialogs
│   ├── theming-and-styling.md         <- Themes, Style overrides, 9-Patch, Sprite Skins
│   ├── declarative-ui.md              <- Declarative UI DSL, JSON layout loading, templates
│   ├── keyboard-gamepad-touch.md      <- Focus navigation, shortcuts, Gamepad & Touch
│   ├── custom-widgets.md              <- Subclassing Widget, custom painting, event handling
│   └── testing-and-debug.md           <- Debug overlay (F12), inspector, unit tests, benchmarks
│
└── api/                               <- Fast-Lookup API Reference
    ├── index.md                       <- Master API Reference Index
    ├── core.md                        <- GUI module, Context, Element, DragDrop, Workspaces
    ├── layouts.md                     <- Flex, Grid, Anchors, Absolute specifications & props
    ├── widgets-basic.md               <- Label, Button, Badge, Separator, Image, ImageViewer, Tooltip, Toast
    ├── widgets-inputs.md              <- TextInput, TextArea, SpinBox, Slider, Dial, Checkbox, Radio, Toggle, Stepper, ColorPicker
    ├── widgets-containers.md          <- Container, RowView, Scrollbar, Accordion, Carousel, Tabs
    ├── widgets-data.md                <- List, ListView, Tree, Table, Inspector, LogView, Breadcrumb
    ├── widgets-menus.md               <- Menu, MenuBar, Dropdown, ComboBox, Toolbar, StatusBar
    ├── widgets-touch.md               <- TouchControls, Joystick, TouchButton, ButtonCluster, TouchPad, TouchSlider, RadialButton, DPad, AimButton, SteeringWheel
    ├── widgets-advanced.md            <- CodeEditor, Syntax, Markdown, RichText, GraphEditor, Console, Dialog, FileDialog
    └── window-docking.md              <- Window, WindowManager, Dock specifications
```

---

## Master Widget Matrix

Use this matrix for instant lookup of any widget in the library:

| Widget | Category | Primary Props | Key Events | API Link |
|---|---|---|---|---|
| `Label` | Basic | `text`, `align`, `wrap`, `markup`, `icon` | — | [API](api/widgets-basic.md#guilabel) |
| `Button` | Basic | `text`, `icon`, `iconPosition`, `align` | `"action"` | [API](api/widgets-basic.md#guibutton) |
| `Badge` | Basic | `text`, `count`, `maxCount`, `kind`, `variant` | `"action"`, `"close"` | [API](api/widgets-basic.md#guibadge) |
| `Separator` | Basic | `vertical`, `thickness` | — | [API](api/widgets-basic.md#guiseparator) |
| `Image` | Basic | `image`, `path`, `fit`, `align`, `shader` | — | [API](api/widgets-basic.md#guiimage) |
| `ImageViewer` | Basic | `image`, `path`, `zoom`, `minZoom`, `maxZoom` | — | [API](api/widgets-basic.md#guiimageviewer) |
| `Tooltip` | Basic | `text`, `delay` | — | [API](api/widgets-basic.md#guitooltip) |
| `Toast` | Basic | `text`, `kind`, `duration`, `position` | `"dismiss"` | [API](api/widgets-basic.md#guitoast) |
| `TextInput` | Input | `text`, `placeholder`, `password`, `filter` | `"change"`, `"submit"` | [API](api/widgets-inputs.md#guitextinput) |
| `TextArea` | Input | `text`, `rows`, `wrap` | `"change"` | [API](api/widgets-inputs.md#guitextarea) |
| `SpinBox` | Input | `value`, `min`, `max`, `step` | `"change"` | [API](api/widgets-inputs.md#guispinbox) |
| `Slider` | Input | `value`, `min`, `max`, `step`, `orientation` | `"change"` | [API](api/widgets-inputs.md#guislider) |
| `Dial` | Input | `value`, `min`, `max`, `sweep`, `showValue` | `"change"` | [API](api/widgets-inputs.md#guidial) |
| `Checkbox` | Input | `text`, `checked`, `icon` | `"change"` | [API](api/widgets-inputs.md#guicheckbox) |
| `Radio` | Input | `text`, `checked`, `group` | `"change"` | [API](api/widgets-inputs.md#guiradio) |
| `Toggle` | Input | `text`, `checked` | `"change"` | [API](api/widgets-inputs.md#guitoggle) |
| `Stepper` | Input | `steps`, `current`, `clickable` | `"change"` | [API](api/widgets-inputs.md#guistepper) |
| `ColorPicker` | Input | `color`, `alpha`, `fields`, `palette` | `"change"` | [API](api/widgets-inputs.md#guicolorpicker) |
| `Container` | Container | `clipChildren`, `overflow`, `overflowY` | — | [API](api/widgets-containers.md#guicontainer) |
| `RowView` | Container | `items`, `rowHeight`, `renderRow` | — | [API](api/widgets-containers.md#guirowview) |
| `Scrollbar` | Container | `orientation`, `value`, `min`, `max` | `"change"` | [API](api/widgets-containers.md#guiscrollbar) |
| `Accordion` | Container | `multiple`, `collapsible`, `duration` | `"toggle"` | [API](api/widgets-containers.md#guiaccordion) |
| `Carousel` | Container | `autoplay`, `interval`, `indicators` | `"change"` | [API](api/widgets-containers.md#guicarousel) |
| `Tabs` | Container | `tabPosition`, `closable` | `"change"`, `"tabclose"` | [API](api/widgets-containers.md#guitabs) |
| `List` | Data | `items`, `selectedIndex`, `multiSelect` | `"change"`, `"activate"` | [API](api/widgets-data.md#guilist) |
| `ListView` | Data | `items`, `itemHeight`, `renderItem` | `"change"` | [API](api/widgets-data.md#guilistview) |
| `Tree` | Data | `nodes`, `itemHeight` | `"change"`, `"nodetoggle"` | [API](api/widgets-data.md#guitree) |
| `Table` | Data | `columns`, `rows`, `sortable`, `resizable` | `"change"`, `"sort"` | [API](api/widgets-data.md#guitable) |
| `Inspector` | Data | `target`, `schema`, `searchable` | `"change"` | [API](api/widgets-data.md#guiinspector) |
| `LogView` | Data | `maxLines`, `autoScroll` | — | [API](api/widgets-data.md#guilogview) |
| `Breadcrumb` | Data | `items`, `separator` | `"select"` | [API](api/widgets-data.md#guibreadcrumb) |
| `Menu` | Menu | `items` | `"action"` | [API](api/widgets-menus.md#guimenu) |
| `MenuBar` | Menu | `items` | `"action"` | [API](api/widgets-menus.md#guimenubar) |
| `Dropdown` | Menu | `options`, `selected`, `placeholder` | `"change"` | [API](api/widgets-menus.md#guidropdown) |
| `ComboBox` | Menu | `options`, `text`, `filter` | `"change"`, `"select"` | [API](api/widgets-menus.md#guicombobox) |
| `Toolbar` | Menu | `items`, `overflow` | `"action"`, `"change"` | [API](api/widgets-menus.md#guitoolbar) |
| `StatusBar` | Menu | `segments` | `"action"` | [API](api/widgets-menus.md#guistatusbar) |
| `CodeEditor` | Advanced | `language`, `showLineNumbers`, `autoIndent` | `"change"` | [API](api/widgets-advanced.md#guicodeeditor) |
| `Markdown` | Advanced | `text`, `file` | — | [API](api/widgets-advanced.md#guimarkdown) |
| `RichText` | Advanced | `text`, `wrap` | — | [API](api/widgets-advanced.md#guirichtext) |
| `GraphEditor` | Advanced | `nodes`, `connections` | — | [API](api/widgets-advanced.md#guigrapheditor) |
| `Console` | Advanced | `prompt`, `maxHistory` | — | [API](api/widgets-advanced.md#guiconsole) |
| `TouchControls` | Touch | `margin`, `safeArea`, `opacity` | — | [API](api/widgets-touch.md#guitouchcontrols) |
| `Joystick` | Touch | `mode`, `radius`, `deadzone` | `"change"`, `"press"`, `"release"` | [API](api/widgets-touch.md#guijoystick) |
| `TouchButton` | Touch | `text`, `icon`, `size`, `cooldown` | `"press"`, `"release"`, `"action"` | [API](api/widgets-touch.md#guitouchbutton) |
| `ButtonCluster` | Touch | `buttons`, `size`, `buttonRadius` | `"press"`, `"release"`, `"action"` | [API](api/widgets-touch.md#guibuttoncluster) |
| `TouchPad` | Touch | `sensitivity`, `inertia`, `invertY` | `"look"`, `"tap"` | [API](api/widgets-touch.md#guitouchpad) |
| `TouchSlider` | Touch | `value`, `orientation`, `returnTo` | `"change"` | [API](api/widgets-touch.md#guitouchslider) |
| `RadialButton` | Touch | `items`, `holdTime`, `anchor`, `radial` | `"select"`, `"cancel"` | [API](api/widgets-touch.md#guiradialbutton) |
| `DPad` | Touch | `directions`, `size`, `deadzone` | `"change"`, `"press"`, `"release"` | [API](api/widgets-touch.md#guidpad) |
| `AimButton` | Touch | `aimRadius`, `deadzone`, `cooldown` | `"aim"`, `"cast"`, `"cancel"` | [API](api/widgets-touch.md#guiaimbutton) |
| `SteeringWheel` | Touch | `maxAngle`, `autoCenter`, `returnSpeed` | `"change"` | [API](api/widgets-touch.md#guisteeringwheel) |
| `Dialog` | Advanced | `title`, `message`, `buttons`, `modal` | `"result"` | [API](api/widgets-advanced.md#guidialog) |
| `FileDialog` | Advanced | `mode`, `filters`, `directory` | `"select"` | [API](api/widgets-advanced.md#guifiledialog) |
| `Window` | Window | `title`, `resizable`, `dockable`, `modal` | `"close"`, `"move"` | [API](api/window-docking.md#guiwindow) |
| `Dock` | Window | Edge docking, splitters, tab grouping | — | [API](api/window-docking.md#guidock) |

---

## 30-Second Quickstart

```lua
local GUI = require("love-gui")
local gui

function love.load()
    love.keyboard.setKeyRepeat(true)
    gui = GUI.new({ theme = "dark" })
    gui:attach({ clear = true, debugKey = "f12" })

    local win = gui:createWindow({
        title = "My App",
        x = 50, y = 50, w = 320, h = 200
    })
    win:setLayout("flex", { direction = "column", gap = 8, padding = 12 })

    win:add(GUI.Label.new({ text = "Welcome to love-gui!", layoutProps = { height = "auto" } }))
    
    local btn = win:add(GUI.Button.new({ text = "Click Me", h = 30 }))
    btn:on("action", function()
        GUI.Dialog.alert(gui, { title = "Alert", message = "Action triggered!" })
    end)
end
```

---

## Running repository examples

From the repository root:

```text
love .                      # interactive widget showcase gallery
love . tutorial <name>      # run tutorial app (e.g. counter, notepad, calculator)
love . editor               # full-featured text editor application
love . picker               # color picker application
love . shader               # node-based visual shader editor
love . builder              # visual UI layout builder with inspector
love . --test               # run automated test suite
love . --bench              # run layout and rendering benchmarks
```

