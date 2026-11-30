-- Library entry point: local GUI = require("love-gui")
local base = (...):gsub("%.gui$", "")

-- When the library is installed outside the game (e.g. `<love dir>/lua/love-gui`, found through
-- `package.path`), `love.filesystem` cannot see it, so themes, fonts and art (discovered and loaded through
-- the virtual filesystem) would be missing. Mount its folder at the path `require` uses.
do
    local fs = love and love.filesystem
    local mount = fs and fs.mountFullPath
    local dir
    if package.searchpath then
        dir = package.searchpath(base .. ".gui", package.path)
    end
    dir = dir and dir:gsub("[/\\][^/\\]*$", "")
    local mountpoint = base:gsub("%.", "/")
    if mount and dir and not fs.getInfo(mountpoint .. "/gui.lua", "file") then
        pcall(mount, dir, mountpoint, "read")
    end
end

local Context = require(base .. ".core.context")
local Element = require(base .. ".core.element")
local DragDrop = require(base .. ".core.dnd")
local DSL = require(base .. ".core.dsl")
local JSON = require(base .. ".core.json")
local Theme = require(base .. ".render.theme")
local Style = require(base .. ".render.style")
local Text = require(base .. ".render.text")
local NinePatch = require(base .. ".render.ninepatch")
local Animation = require(base .. ".render.animation")
local Icons = require(base .. ".render.icons")
local Debug = require(base .. ".render.debug")

--- Layout engines: container:setLayout(GUI.layout.Flex.new({ ... })).
---Layout engines: `container:setLayout(GUI.layout.Flex.new({ ... }))`.
---@class GUI.LayoutModule
---@field Layout GUI.Layout
---@field Absolute GUI.Absolute
---@field Anchors GUI.Anchors
---@field Flex GUI.Flex
---@field Grid GUI.Grid
local layout = {
    Layout = require(base .. ".layout.base"),
    Absolute = require(base .. ".layout.absolute"),
    Anchors = require(base .. ".layout.anchors"),
    Flex = require(base .. ".layout.flex"),
    Grid = require(base .. ".layout.grid"),
}

---Library entry point: `local GUI = require("love-gui")`.
---@class GUI
---@field _VERSION string
---@field layout GUI.LayoutModule
---@field Element GUI.Element
---@field DragDrop GUI.DragDrop
---@field DSL GUI.DSL
---@field JSON GUI.JSON
---@field build fun(spec: GUI.NodeSpec|GUI.NodeSpec[]|string, opts?: GUI.BuildOptions|table<string, function>): GUI.Element, table<string, GUI.Element>
---@field loadLayout fun(path: string, opts?: GUI.BuildOptions|table<string, function>): GUI.Element, table<string, GUI.Element>
---@field load fun(path: string, opts?: GUI.BuildOptions|table<string, function>): GUI.Element, table<string, GUI.Element>
---@field fromJSON fun(jsonStr: string, opts?: GUI.BuildOptions|table<string, function>): GUI.Element, table<string, GUI.Element>
---@field registerComponent fun(name: string, component: function|table)
---@field unregisterComponent fun(name: string)
---@field Widget GUI.Widget
---@field Container GUI.Container
---@field Label GUI.Label
---@field Badge GUI.Badge
---@field Separator GUI.Separator
---@field Button GUI.Button
---@field ImageButton GUI.ImageButton
---@field Checkbox GUI.Checkbox
---@field Radio GUI.Radio
---@field Toggle GUI.Toggle
---@field Image GUI.Image
---@field ImageViewer GUI.ImageViewer
---@field ProgressBar GUI.ProgressBar
---@field Slider GUI.Slider
---@field Dial GUI.Dial
---@field Stepper GUI.Stepper
---@field Breadcrumb GUI.Breadcrumb
---@field Inspector GUI.Inspector
---@field ColorPicker GUI.ColorPicker
---@field Toolbar GUI.Toolbar
---@field StatusBar GUI.StatusBar
---@field Tooltip GUI.Tooltip
---@field Toast GUI.Toast
---@field TextInput GUI.TextInput
---@field SpinBox GUI.SpinBox
---@field TextArea GUI.TextArea
---@field CodeEditor GUI.CodeEditor
---@field Syntax GUI.Syntax
---@field Scrollbar GUI.Scrollbar
---@field RowView GUI.RowView
---@field List GUI.List
---@field ListView GUI.ListView
---@field Tree GUI.Tree
---@field Table GUI.Table
---@field Menu GUI.Menu
---@field RadialMenu GUI.RadialMenu
---@field TouchControl GUI.TouchControl
---@field TouchControls GUI.TouchControls
---@field Joystick GUI.Joystick
---@field TouchButton GUI.TouchButton
---@field ButtonCluster GUI.ButtonCluster
---@field TouchPad GUI.TouchPad
---@field TouchSlider GUI.TouchSlider
---@field RadialButton GUI.RadialButton
---@field DPad GUI.DPad
---@field AimButton GUI.AimButton
---@field SteeringWheel GUI.SteeringWheel
---@field Dropdown GUI.Dropdown
---@field ComboBox GUI.ComboBox
---@field MenuBar GUI.MenuBar
---@field FileDialog GUI.FileDialogModule
---@field Dialog GUI.DialogModule
---@field Tabs GUI.Tabs
---@field Carousel GUI.Carousel
---@field GraphEditor GUI.GraphEditor
---@field Accordion GUI.Accordion
---@field LogView GUI.LogView
---@field Markdown GUI.Markdown
---@field RichText GUI.RichText
---@field BBCode table
---@field Console GUI.Console
---@field Canvas GUI.Canvas
---@field Window GUI.Window
---@field WindowManager GUI.WindowManager
---@field Dock table
---@field Keyboard GUI.Keyboard
---@field Gamepad GUI.Gamepad
---@field Touch GUI.TouchManager
---@field Navigation table
---@field Theme GUI.Theme
---@field Style table
---@field Text table
---@field NinePatch GUI.NinePatch
---@field Animation GUI.Animation
---@field Icons GUI.Icons
---@field Debug table
---@field CpuProfiler table
---@field PerfMonitor table
---@field ConsoleWindow table
---@field registerTheme fun(name: string, def: GUI.ThemeDefinition|GUI.Theme)
---@field fontFallbacks? (string|love.Font)[]|nil
---@field setFontFallbacks fun(...)
---@field getFontFallbacks fun(): ((string|love.Font)[]|nil)
local GUI = {
    layout = layout,
    _VERSION = "1.1.0",
    Element = Element,
    DragDrop = DragDrop,
    DSL = DSL,
    JSON = JSON,
    build = DSL.build,
    loadLayout = DSL.load,
    load = DSL.load,
    fromJSON = DSL.fromJSON,
    registerComponent = DSL.registerComponent,
    unregisterComponent = DSL.unregisterComponent,
    -- Widgets (Fase 6): GUI.Button.new({ text = "OK" }).
    Widget = require(base .. ".widgets.widget"),
    Container = require(base .. ".widgets.container"),
    Label = require(base .. ".widgets.label"),
    Badge = require(base .. ".widgets.badge"),
    Separator = require(base .. ".widgets.separator"),
    Button = require(base .. ".widgets.button"),
    ImageButton = require(base .. ".widgets.image_button"),
    Checkbox = require(base .. ".widgets.checkbox"),
    Radio = require(base .. ".widgets.radio"),
    Toggle = require(base .. ".widgets.toggle"),
    Image = require(base .. ".widgets.image"),
    ImageViewer = require(base .. ".widgets.image_viewer"),
    ProgressBar = require(base .. ".widgets.progress_bar"),
    Slider = require(base .. ".widgets.slider"),
    Dial = require(base .. ".widgets.dial"),
    Stepper = require(base .. ".widgets.stepper"),
    Breadcrumb = require(base .. ".widgets.breadcrumb"),
    Inspector = require(base .. ".widgets.inspector"),
    ColorPicker = require(base .. ".widgets.color_picker"),
    Toolbar = require(base .. ".widgets.toolbar"),
    StatusBar = require(base .. ".widgets.status_bar"),
    Tooltip = require(base .. ".widgets.tooltip"),
    Toast = require(base .. ".widgets.toast"),
    -- Text.
    TextInput = require(base .. ".widgets.text_input"),
    SpinBox = require(base .. ".widgets.spinbox"),
    TextArea = require(base .. ".widgets.text_area"),
    CodeEditor = require(base .. ".widgets.code_editor"),
    Syntax = require(base .. ".syntax"),
    -- Advanced widgets.
    Scrollbar = require(base .. ".widgets.scrollbar"),
    RowView = require(base .. ".widgets.rows"),
    List = require(base .. ".widgets.list"),
    ListView = require(base .. ".widgets.list_view"),
    Tree = require(base .. ".widgets.tree"),
    Table = require(base .. ".widgets.table"),
    Menu = require(base .. ".widgets.menu"),
    RadialMenu = require(base .. ".widgets.radial_menu"),
    -- On-screen touch controls (mobile games).
    TouchControl = require(base .. ".widgets.touch_control"),
    TouchControls = require(base .. ".widgets.touch_controls"),
    Joystick = require(base .. ".widgets.joystick"),
    TouchButton = require(base .. ".widgets.touch_button"),
    ButtonCluster = require(base .. ".widgets.button_cluster"),
    TouchPad = require(base .. ".widgets.touch_pad"),
    TouchSlider = require(base .. ".widgets.touch_slider"),
    RadialButton = require(base .. ".widgets.radial_button"),
    DPad = require(base .. ".widgets.dpad"),
    AimButton = require(base .. ".widgets.aim_button"),
    SteeringWheel = require(base .. ".widgets.steering_wheel"),
    Dropdown = require(base .. ".widgets.dropdown"),
    ComboBox = require(base .. ".widgets.combobox"),
    MenuBar = require(base .. ".widgets.menubar"),
    FileDialog = require(base .. ".widgets.file_dialog"),
    Dialog = require(base .. ".widgets.dialog"),
    Tabs = require(base .. ".widgets.tabs"),
    Carousel = require(base .. ".widgets.carousel"),
    GraphEditor = require(base .. ".widgets.graph_editor"),
    Accordion = require(base .. ".widgets.accordion"),
    LogView = require(base .. ".widgets.log_view"),
    Markdown = require(base .. ".widgets.markdown"),
    RichText = require(base .. ".widgets.rich_text"),
    BBCode = require(base .. ".render.bbcode"),
    Console = require(base .. ".widgets.console"),
    Canvas = require(base .. ".widgets.canvas"),
    -- Windows: gui:createWindow({ title = "Editor", x = 40, y = 40, w = 300, h = 200 }).
    Window = require(base .. ".window.window"),
    WindowManager = require(base .. ".window.manager"),
    Dock = require(base .. ".window.dock"),
    -- Keyboard: gui.keyboard:bind("ctrl+s", fn); Tab/Shift+Tab work automatically.
    Keyboard = require(base .. ".accessibility.keyboard"),
    Gamepad = require(base .. ".accessibility.gamepad"),
    Touch = require(base .. ".core.touch"),
    Navigation = require(base .. ".accessibility.navigation"),
    Theme = Theme,
    Style = Style,
    Text = Text,
    NinePatch = NinePatch,
    Animation = Animation, -- Animation.easings
    Icons = Icons,
    Debug = Debug, -- gui:setDebug(true); Debug.dump(gui)
    CpuProfiler = require(base .. ".core.cpu_profiler"),
    PerfMonitor = require(base .. ".widgets.perf_monitor"),
    ConsoleWindow = require(base .. ".widgets.console_window"),
}

-- Global default font fallbacks
GUI.fontFallbacks = nil

--- Sets global default font fallbacks.
---@param ... any
function GUI.setFontFallbacks(...)
    GUI.fontFallbacks = Text.normalizeFallbacks(...)
end

--- Returns global default font fallbacks.
---@return (string|love.Font)[]|nil
function GUI.getFontFallbacks()
    return GUI.fontFallbacks
end

-- Registers a theme by name for use in GUI.new({ theme = name }) / gui:setTheme(name).
GUI.registerTheme = Theme.register

--- Creates a GUI instance (context).
---Creates a GUI instance (context).
---@param opts? GUI.ContextOptions
---@return GUI.Context
function GUI.new(opts)
    return Context.new(opts)
end

return GUI
