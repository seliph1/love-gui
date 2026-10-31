-- Ponto de entrada da biblioteca: local GUI = require("love-gui")
local base = (...):gsub("%.gui$", "")

local Context = require(base .. ".core.context")
local Element = require(base .. ".core.element")
local Theme = require(base .. ".render.theme")
local Style = require(base .. ".render.style")
local NinePatch = require(base .. ".render.ninepatch")
local Animation = require(base .. ".render.animation")
local Icons = require(base .. ".render.icons")
local Debug = require(base .. ".render.debug")

--- Engines de layout: container:setLayout(GUI.layout.Flex.new({ ... })).
---Engines de layout: `container:setLayout(GUI.layout.Flex.new({ ... }))`.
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

---Ponto de entrada da biblioteca: `local GUI = require("love-gui")`.
---@class GUI
---@field _VERSION string
---@field layout GUI.LayoutModule
---@field Element GUI.Element
---@field Widget GUI.Widget
---@field Container GUI.Container
---@field Label GUI.Label
---@field Separator GUI.Separator
---@field Button GUI.Button
---@field Checkbox GUI.Checkbox
---@field Radio GUI.Radio
---@field Toggle GUI.Toggle
---@field Image GUI.Image
---@field ProgressBar GUI.ProgressBar
---@field Slider GUI.Slider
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
---@field Dropdown GUI.Dropdown
---@field ComboBox GUI.ComboBox
---@field MenuBar GUI.MenuBar
---@field FileDialog GUI.FileDialogModule
---@field Tabs GUI.Tabs
---@field Carousel GUI.Carousel
---@field GraphEditor GUI.GraphEditor
---@field Accordion GUI.Accordion
---@field LogView GUI.LogView
---@field Console GUI.Console
---@field Window GUI.Window
---@field WindowManager GUI.WindowManager
---@field Keyboard GUI.Keyboard
---@field Navigation table
---@field Theme GUI.Theme
---@field Style table
---@field NinePatch GUI.NinePatch
---@field Animation GUI.Animation
---@field Icons GUI.Icons
---@field Debug table
---@field registerTheme fun(name: string, def: GUI.ThemeDefinition|GUI.Theme)
local GUI = {
    layout = layout,
    _VERSION = "0.0.1",
    Element = Element,
    -- Widgets (Fase 6): GUI.Button.new({ text = "OK" }).
    Widget = require(base .. ".widgets.widget"),
    Container = require(base .. ".widgets.container"),
    Label = require(base .. ".widgets.label"),
    Separator = require(base .. ".widgets.separator"),
    Button = require(base .. ".widgets.button"),
    Checkbox = require(base .. ".widgets.checkbox"),
    Radio = require(base .. ".widgets.radio"),
    Toggle = require(base .. ".widgets.toggle"),
    Image = require(base .. ".widgets.image"),
    ProgressBar = require(base .. ".widgets.progress_bar"),
    Slider = require(base .. ".widgets.slider"),
    Tooltip = require(base .. ".widgets.tooltip"),
    Toast = require(base .. ".widgets.toast"),
    -- Texto (Fase 8).
    TextInput = require(base .. ".widgets.text_input"),
    SpinBox = require(base .. ".widgets.spinbox"),
    TextArea = require(base .. ".widgets.text_area"),
    CodeEditor = require(base .. ".widgets.code_editor"),
    Syntax = require(base .. ".syntax"),
    -- Widgets avançados (Fase 9).
    Scrollbar = require(base .. ".widgets.scrollbar"),
    RowView = require(base .. ".widgets.rows"),
    List = require(base .. ".widgets.list"),
    ListView = require(base .. ".widgets.list_view"),
    Tree = require(base .. ".widgets.tree"),
    Table = require(base .. ".widgets.table"),
    Menu = require(base .. ".widgets.menu"),
    Dropdown = require(base .. ".widgets.dropdown"),
    ComboBox = require(base .. ".widgets.combobox"),
    MenuBar = require(base .. ".widgets.menubar"),
    FileDialog = require(base .. ".widgets.file_dialog"),
    Tabs = require(base .. ".widgets.tabs"),
    Carousel = require(base .. ".widgets.carousel"),
    GraphEditor = require(base .. ".widgets.graph_editor"),
    Accordion = require(base .. ".widgets.accordion"),
    LogView = require(base .. ".widgets.log_view"),
    Console = require(base .. ".widgets.console"),
    -- Janelas (Fase 7): gui:createWindow({ title = "Editor", x = 40, y = 40, w = 300, h = 200 }).
    Window = require(base .. ".window.window"),
    WindowManager = require(base .. ".window.manager"),
    -- Teclado (Fase 11): gui.keyboard:bind("ctrl+s", fn); Tab/Shift+Tab automáticos.
    Keyboard = require(base .. ".accessibility.keyboard"),
    Navigation = require(base .. ".accessibility.navigation"),
    Theme = Theme,
    Style = Style,
    NinePatch = NinePatch,
    Animation = Animation, -- Animation.easings
    Icons = Icons,
    Debug = Debug, -- gui:setDebug(true); Debug.dump(gui)
}

-- Registra um tema por nome para uso em GUI.new({ theme = nome }) / gui:setTheme(nome).
GUI.registerTheme = Theme.register

--- Cria uma instância (contexto) da GUI.
---Cria uma instância (contexto) da GUI.
---@param opts? GUI.ContextOptions
---@return GUI.Context
function GUI.new(opts)
    return Context.new(opts)
end

return GUI
