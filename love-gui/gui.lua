-- Ponto de entrada da biblioteca: local GUI = require("love-gui.gui")
local base = (...):gsub("%.gui$", "")

local Context = require(base .. ".core.context")
local Element = require(base .. ".core.element")
local Theme = require(base .. ".render.theme")
local Style = require(base .. ".render.style")
local NinePatch = require(base .. ".render.ninepatch")
local Animation = require(base .. ".render.animation")
local Debug = require(base .. ".render.debug")

-- Engines de layout: container:setLayout(GUI.layout.Flex.new({ ... })).
local layout = {
    Layout = require(base .. ".layout.base"),
    Absolute = require(base .. ".layout.absolute"),
    Anchors = require(base .. ".layout.anchors"),
    Flex = require(base .. ".layout.flex"),
    Grid = require(base .. ".layout.grid"),
}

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
    -- Widgets avançados (Fase 9).
    Scrollbar = require(base .. ".widgets.scrollbar"),
    RowView = require(base .. ".widgets.rows"),
    List = require(base .. ".widgets.list"),
    ListView = require(base .. ".widgets.list_view"),
    Tree = require(base .. ".widgets.tree"),
    Table = require(base .. ".widgets.table"),
    Menu = require(base .. ".widgets.menu"),
    Dropdown = require(base .. ".widgets.dropdown"),
    Tabs = require(base .. ".widgets.tabs"),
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
    Debug = Debug, -- gui:setDebug(true); Debug.dump(gui)
}

-- Registra um tema por nome para uso em GUI.new({ theme = nome }) / gui:setTheme(nome).
GUI.registerTheme = Theme.register

-- Cria uma instância (contexto) da GUI.
function GUI.new(opts)
    return Context.new(opts)
end

return GUI
