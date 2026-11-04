-- Absolute layout: each child keeps the (x, y) position it has.
-- It only touches the size of children that declare `layoutProps` (width/height number|"auto", min/max).
local prefix = (...):match("^(.*)%.[^.]+$")
local Layout = require(prefix .. ".base")

---Each child keeps the (x, y) position it has.
---@class GUI.Absolute : GUI.Layout
---@field new fun(opts?: table): GUI.Absolute
local Absolute = Layout:extend()

---@param container GUI.Element
function Absolute:apply(container)
    for _, el in ipairs(Layout.items(container)) do
        if el.layoutProps then
            local w, h = el:getPreferredSize()
            el:_setBounds(el.x, el.y, w, h)
        end
    end
end

--- Box that encloses all visible children (starting from the container's origin).
---@param container GUI.Element
---@return number w
---@return number h
function Absolute:measure(container)
    local w, h = 0, 0
    for _, el in ipairs(Layout.items(container)) do
        local pw, ph = el:getPreferredSize()
        w = math.max(w, el.x + pw)
        h = math.max(h, el.y + ph)
    end
    return w, h
end

return Absolute
