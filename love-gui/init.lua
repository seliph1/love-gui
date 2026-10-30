-- Permite `require("love-gui")` (o require procura `?/init.lua`); devolve o mesmo módulo de gui.lua.
---@type GUI
local GUI = require((...) .. ".gui")
return GUI
