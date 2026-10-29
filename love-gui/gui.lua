-- Ponto de entrada da biblioteca: local GUI = require("love-gui.gui")
local base = (...):gsub("%.gui$", "")

local Context = require(base .. ".core.context")
local Element = require(base .. ".core.element")

local GUI = {
    _VERSION = "0.0.1",
    Element = Element,
}

-- Cria uma instância (contexto) da GUI.
function GUI.new(opts)
    return Context.new(opts)
end

return GUI
