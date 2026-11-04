-- Base of Checkbox/Radio/Toggle: `checked` state, optional text, click/Space toggles.
-- "change" event with `ev.value` (new value). setChecked(v, silent) fires no event
-- when `silent` is true. Subclasses implement drawIndicator(r, x, y, size).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Icons = require(base .. ".render.icons")

local DISABLED_ICON = { 1, 1, 1, 0.45 }

---Properties of Checkbox/Radio/Toggle.
---@class GUI.CheckableProps : GUI.ElementProps
---@field text? string
---@field icon? string               # icon between the indicator and the text (render/icons.lua)
---@field iconSize? number
---@field checked? boolean

---Base of Checkbox/Radio/Toggle. `"change"` event with `ev.value`.
---@class GUI.Checkable : GUI.Widget
---@field text string
---@field icon string|nil
---@field iconSize number|nil
---@field checked boolean
local Checkable = Widget:extend()
-- Short form (Checkbox/Radio/Toggle): `Checkbox("Mute", true, onChange)` = text, checked, "change" listener.
Checkable.positional = { "text", "checked" }
Checkable.positionalEvent = "change"

function Checkable:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    el.checked = not not el.checked
    el.focusable = true
    return el
end

---@param text any
function Checkable:setText(text)
    self:_set("text", tostring(text))
end

---@param icon string|nil
function Checkable:setIcon(icon)
    self:_set("icon", icon)
end

-- Icon side in px (0 without a valid icon).
function Checkable:_iconSize()
    local n = Icons.size(self.icon)
    return n > 0 and (self.iconSize or n) or 0
end

--- Size of the indicator (square/track) and space between it and the text.
---@return number
function Checkable:indicatorSize()
    return self:getStyle("indicatorSize", 14)
end

---@param checked boolean
---@param silent? boolean  # true = no "change" event
---@return boolean changed
function Checkable:setChecked(checked, silent)
    checked = not not checked
    if self.checked == checked then return false end
    self.checked = checked
    if not silent then self:emit("change", { value = checked }) end
    return true
end

--- User action (click/keyboard). Radio overrides it so as not to uncheck.
function Checkable:toggle()
    if self:isEnabled() then self:setChecked(not self.checked) end
end

---@return number w
---@return number h
function Checkable:measureSelf()
    local size, pad = self:indicatorSize(), self:getStyle("padding", 6)
    local tw, th = self:measureText(self.text)
    local iw = self.indicatorWidth and self:indicatorWidth() or size
    local is = self:_iconSize()
    local w = iw + (is > 0 and pad + is or 0) + (tw > 0 and pad + tw or 0)
    return w, math.max(size, th, is)
end

function Checkable:handleEvent(ev)
    local t = ev.type
    if t == "click" and ev.button == 1 then
        self:toggle()
    elseif t == "keydown" and ev.target == self and ev.key == "space" and not ev.isrepeat then
        self:toggle()
        ev:preventDefault()
    end
end

function Checkable:drawSelf(r, x, y)
    local size, pad = self:indicatorSize(), self:getStyle("padding", 6)
    local iw = self.indicatorWidth and self:indicatorWidth() or size
    self:drawIndicator(r, x, y + math.floor((self.h - size) / 2), size)
    local tx = x + iw + pad
    local is = self:_iconSize()
    if is > 0 then
        r:icon(self.icon, tx, y + (self.h - is) / 2, is, not self:isEnabled() and DISABLED_ICON or nil)
        tx = tx + is + pad
    end
    if self.text ~= "" then
        local shadow = not self:isEnabled() and self:getStyle("disabledShadow") or nil
        r:printInShadow(self.text, tx, y, self.w - (tx - x), self.h, "left",
            self:getStyle("fg"), Style.font(self, r), shadow)
    end
end

return Checkable
