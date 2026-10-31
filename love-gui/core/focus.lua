-- Keyboard focus. (Window focus and mouse capture are separate concepts.)
local prefix = (...):match("^(.*)%.[^.]+$")
local Events = require(prefix .. ".events")

---Keyboard focus of the context.
---@class GUI.Focus
---@field ctx GUI.Context
---@field focused GUI.Element|nil
---@field visible boolean   # the focus indicator only shows after keyboard use
local Focus = {}
Focus.__index = Focus

---@param ctx GUI.Context
---@return GUI.Focus
function Focus.new(ctx)
    -- `visible`: the focus indicator is only drawn after keyboard use (like :focus-visible).
    return setmetatable({ ctx = ctx, focused = nil, visible = false }, Focus)
end

local function canFocus(el)
    return el.focusable and el:isEnabled() and el:isShown()
end
Focus.canFocus = canFocus

--- Returns true if `el` ended up focused (or already was); false if it cannot take focus.
---@param el GUI.Element|nil
---@return boolean
function Focus:set(el)
    if el == self.focused then return true end
    if el and not canFocus(el) then return false end
    local old = self.focused
    self.focused = el
    if old then Events.emit("blur", old, { bubbles = false, always = true }) end
    if el and self.focused == el then Events.emit("focus", el, { bubbles = false }) end
    return true
end

---@return boolean
function Focus:clear()
    return self:set(nil)
end

--- Removes focus if the focused element was removed, hidden, disabled or destroyed.
function Focus:validate()
    local el = self.focused
    if el and not canFocus(el) then self:clear() end
end

return Focus
