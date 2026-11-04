-- Toggle: on/off switch with optional text. Props: text, checked. "change" event.
local prefix = (...):match("^(.*)%.[^.]+$")
local Checkable = require(prefix .. ".checkable")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---On/off switch. `"change"` event (`ev.value`).
---@class GUI.Toggle : GUI.Checkable
---@overload fun(props?: GUI.CheckableProps): GUI.Toggle
---@overload fun(text: string, checked?: boolean, onChange?: GUI.Listener, props?: GUI.CheckableProps): GUI.Toggle
---@field new fun(props?: GUI.CheckableProps): GUI.Toggle
local Toggle = Checkable:extend()
Toggle.styleName = "toggle"

--- The track is twice the indicator's height.
--- With a skin, the width keeps the image's aspect ratio (uniform scale: no uneven borders).
---@return number
function Toggle:indicatorWidth()
    local size = self:indicatorSize()
    local patch = Style.skin(self)
    if patch then return math.floor(size * patch.sourceWidth / patch.sourceHeight + 0.5) end
    return size * 2
end

function Toggle:drawIndicator(r, x, y, size)
    -- `indicatorPaint` (optional, from the theme): draws the whole track and knob
    if Style.paint(self, r, "indicatorPaint", x, y, self:indicatorWidth(), size) then return end
    -- with a skin, track and knob are part of the image (normal/checked/disabled states)
    if Style.drawSkin(self, r, "skin", x, y, self:indicatorWidth(), size) then return end
    local half = size / 2
    r:rect(x, y, size * 2, size, self:getStyle("bg"), half)
    local bw = self:getStyle("borderWidth", 0)
    if bw > 0 then r:border(x, y, size * 2, size, self:getStyle("borderColor"), bw, half) end
    local m = 2
    local kx = self.checked and (x + size * 2 - size + m) or (x + m)
    r:rect(kx, y + m, size - 2 * m, size - 2 * m, self:getStyle("knob"), half - m)
end

return Toggle
