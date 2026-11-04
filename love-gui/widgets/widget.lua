-- Widget base: Element + per-class constructor and text/event utilities.
--
-- Conventions common to all widgets (see docs/widgets.md):
--   * `Class.new(props)` / `Class:create(props)`; props are copied onto the object.
--   * `styleName` selects the style in the theme; visual states come from Style.states
--     (hover, pressed, checked, focused, disabled).
--   * User action -> semantic event that does not bubble (`bubbles = false`):
--     "action" (Button), "change" (Checkbox/Radio/Toggle/Slider, with `ev.value`).
--   * A disabled widget never receives input events, so it never fires actions.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.widgets$", "")
local Element = require(base .. ".core.element")
local Events = require(base .. ".core.events")
local Style = require(base .. ".render.style")

---Widget base: an `Element` with a per-class constructor and text/event utilities.
---@class GUI.Widget : GUI.Element
---@field new fun(props?: GUI.ElementProps): GUI.Widget
local Widget = Element:extend()

--- Each subclass gets its own `new` (the one inherited from Element would create a plain Element).
---@generic T
---@param self T
---@return T
function Widget:extend()
    local class = Element.extend(self)
    -- goes through `__call`, so `Class.new("text", fn)` accepts the same positional form as `Class("text", fn)`
    class.new = function(...) return class(...) end
    return class
end
---@type fun(props?: GUI.ElementProps): GUI.Widget
Widget.new = function(...) return Widget(...) end

--- Style font of the widget, or nil if it is not in a tree (no renderer yet).
---@return love.Font|nil
function Widget:getFont()
    local ctx = self:getContext()
    return ctx and Style.font(self, ctx:getRenderer())
end

--- Width and height of the text on one line, in the style font (0, 0 without a tree or without text).
---@param str string|nil
---@return number w
---@return number h
function Widget:measureText(str)
    local font = str and str ~= "" and self:getFont()
    if not font then return 0, 0 end
    ---@cast str string
    return font:getWidth(str), font:getHeight()
end

--- Fires a semantic event on the widget itself (does not bubble).
---@param type GUI.EventType
---@param fields? table
---@return GUI.Event
function Widget:emit(type, fields)
    fields = fields or {}
    fields.bubbles = false
    return Events.emit(type, self, fields)
end

--- Assigns `self[key]` and invalidates the layout if it changed (for properties that affect the size).
---@param key string
---@param value any
---@return boolean changed
function Widget:_set(key, value)
    if self[key] == value then return false end
    self[key] = value
    self:invalidateLayout()
    return true
end

return Widget
