-- Locates the library's root module (`GUI`) without assuming the folder name it was installed under.
-- Returns a function that gives the loaded module, or nil while it is still loading.
local base = (...):gsub("%.core%.library$", "")

---@return GUI|nil
return function()
    return package.loaded[base .. ".gui"] or package.loaded[base]
end
