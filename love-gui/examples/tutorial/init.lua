-- Tutorial examples (docs/tutorial.md), in the order they appear.
-- `love . tutorial <name>` opens one of them; with no name, it lists the available ones.
-- Each module returns `function(gui) ... return window end`.
local base = (...)

local names = {
    "hello", "counter", "login", "settings", "todo", "calculator",
    "dashboard", "notepad", "contacts", "custom_widget", "themes_animation",
}

local Tutorial = { names = names }

---Loads the example `name` (a function that receives the context and builds the interface).
---@param name string
---@return fun(gui: GUI.Context): GUI.Window
function Tutorial.load(name)
    for _, n in ipairs(names) do
        if n == name then return require(base .. "." .. name) end
    end
    error("unknown example: " .. tostring(name) .. " (available: " .. table.concat(names, ", ") .. ")", 2)
end

return Tutorial
