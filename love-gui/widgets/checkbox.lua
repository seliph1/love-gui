-- Checkbox: checkable box with text. Props: text, checked. "change" event.
local prefix = (...):match("^(.*)%.[^.]+$")
local Checkable = require(prefix .. ".checkable")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Checkable box with text. `"change"` event (`ev.value`).
---@class GUI.Checkbox : GUI.Checkable
---@overload fun(props?: GUI.CheckableProps): GUI.Checkbox
---@overload fun(text: string, checked?: boolean, onChange?: GUI.Listener, props?: GUI.CheckableProps): GUI.Checkbox
---@field new fun(props?: GUI.CheckableProps): GUI.Checkbox
local Checkbox = Checkable:extend()
Checkbox.styleName = "checkbox"

function Checkbox:drawIndicator(r, x, y, size)
    -- `indicatorPaint` (optional, from the theme): draws the whole box and mark
    if Style.paint(self, r, "indicatorPaint", x, y, size, size) then return end
    Style.drawBackground(self, r, x, y, size, size)
    -- the mark is the `markSkin` skin on top; without it, with a box skin it is part of the image
    -- of the `checked` state and without a skin it is a `mark` square
    if not self.checked then return end
    if Style.drawIcon(self, r, "markSkin", x, y, size, size) then return end
    if not Style.skin(self) then
        local m = math.max(2, math.floor(size / 4))
        r:rect(x + m, y + m, size - 2 * m, size - 2 * m, self:getStyle("mark"))
    end
end

return Checkbox
