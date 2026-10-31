-- Allows `require("love-gui")` (require looks for `?/init.lua`); returns the same module as gui.lua.
---@type GUI
local GUI = require((...) .. ".gui")
return GUI
