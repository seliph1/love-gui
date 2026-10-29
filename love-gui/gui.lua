-- Ponto de entrada da biblioteca: local GUI = require("love-gui.gui")
local base = (...):gsub("%.gui$", "")

local Context = require(base .. ".core.context")
local Element = require(base .. ".core.element")
local Theme = require(base .. ".render.theme")
local Style = require(base .. ".render.style")
local NinePatch = require(base .. ".render.ninepatch")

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
    Theme = Theme,
    Style = Style,
    NinePatch = NinePatch,
}

-- Registra um tema por nome para uso em GUI.new({ theme = nome }) / gui:setTheme(nome).
GUI.registerTheme = Theme.register

-- Cria uma instância (contexto) da GUI.
function GUI.new(opts)
    return Context.new(opts)
end

return GUI
