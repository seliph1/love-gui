-- Common interface of the layout mechanisms.
--
-- An engine is assigned to a container with `container:setLayout(engine)` and implements:
--   engine:apply(container)    positions/sizes the visible children (x, y, w, h)
--   engine:measure(container)  desired content size (includes padding), used by "auto"
--
--- Container configuration lives in the engine (padding, gap...); each child's configuration
--- lives in `child.layoutProps` (see docs/layouts.md). Changing the engine after it is assigned
--- requires `container:invalidateLayout()`.
---Layout engine: assigned to a container with `container:setLayout(engine)`.
---@class GUI.Layout
---@field new fun(opts?: table): GUI.Layout
---@field super GUI.Layout|nil
---@field padding GUI.Insets|nil
---@field gap number|nil
local Layout = {}
Layout.__index = Layout

local function copy(t)
    local c = {}
    if t then for k, v in pairs(t) do c[k] = v end end
    return c
end

--- Layout:extend() derives an engine; Class.new(opts) copies `opts` onto the instance.
---@generic T
---@param self T
---@return T
function Layout:extend()
    local class = {}
    class.__index = class
    class.super = self
    class.new = function(opts) return setmetatable(copy(opts), class) end
    return setmetatable(class, self)
end

Layout.new = function(opts) return setmetatable(copy(opts), Layout) end

---Positions/sizes the container's visible children.
---@param container GUI.Element
function Layout:apply(container) error("layout: apply is not implemented") end
---Desired content size (includes padding).
---@param container GUI.Element
---@return number w
---@return number h
function Layout:measure(container) return 0, 0 end

---------------------------------------------------------------------------
-- Utilities shared by the engines
---------------------------------------------------------------------------

local EMPTY = {}
Layout.EMPTY = EMPTY

--- Number (all sides) or {left, top, right, bottom}; missing ones are 0.
---@param v GUI.Insets|nil
---@return number left
---@return number top
---@return number right
---@return number bottom
function Layout.insets(v)
    if not v then return 0, 0, 0, 0 end
    if type(v) == "number" then return v, v, v, v end
    return v.left or 0, v.top or 0, v.right or 0, v.bottom or 0
end

--- Space reserved inside the container before the children: border (`container.borderWidth`) +
--- padding. The element's `padding` takes precedence over `fallback` (the engine's `padding`).
--- Returns left, top, right, bottom.
---@param container GUI.Element
---@param fallback? GUI.Insets
---@return number left
---@return number top
---@return number right
---@return number bottom
function Layout.boxInsets(container, fallback)
    local bl, bt, br, bb = Layout.insets(container.borderWidth)
    local pad = container.padding
    if pad == nil then pad = fallback end
    local pl, pt, pr, pb = Layout.insets(pad)
    return bl + pl, bt + pt, br + pr, bb + pb
end

--- The child's outer margin: `el.margin` takes precedence over `layoutProps.margin`.
---@param el GUI.Element
---@param lp? GUI.LayoutProps
---@return number left
---@return number top
---@return number right
---@return number bottom
function Layout.margins(el, lp)
    local m = el.margin
    if m == nil then m = lp and lp.margin end
    return Layout.insets(m)
end

--- Children that take part in the layout (visible and without `layoutIgnore`), in tree order.
---@param container GUI.Element
---@param out? GUI.Element[]
---@return GUI.Element[]
function Layout.items(container, out)
    local items = out or {}
    local n = 0
    for _, child in ipairs(container.children) do
        if child.visible and not child.layoutIgnore then
            n = n + 1
            items[n] = child
        end
    end
    for i = n + 1, #items do items[i] = nil end
    return items
end

local function round(v) return math.floor(v + 0.5) end

--- Applies the box to the child, rounding the edges (not the widths) so as not to open
--- 1px gaps between neighbors.
---@param el GUI.Element
---@param x number
---@param y number
---@param w number
---@param h number
function Layout.place(el, x, y, w, h)
    local x1, y1 = round(x), round(y)
    local x2, y2 = round(x + math.max(w, 0)), round(y + math.max(h, 0))
    el:_setBounds(x1, y1, x2 - x1, y2 - y1)
end

return Layout
