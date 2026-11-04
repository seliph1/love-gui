-- Radio: checking one unchecks the other Radios of the same parent with the same `group`.
-- Props: text, checked, group (string; without a group, the radio is independent).
-- Clicking an already checked radio does not uncheck it. "change" event on each affected radio.
local prefix = (...):match("^(.*)%.[^.]+$")
local Checkable = require(prefix .. ".checkable")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Properties of `GUI.Radio.new`.
---@class GUI.RadioProps : GUI.CheckableProps
---@field group? string              # radios of the same parent and group exclude each other

---Radio button. `"change"` event (`ev.value`) on each affected radio.
---@class GUI.Radio : GUI.Checkable
---@overload fun(props?: GUI.RadioProps): GUI.Radio
---@overload fun(text: string, checked?: boolean, onChange?: GUI.Listener, props?: GUI.RadioProps): GUI.Radio
---@field new fun(props?: GUI.RadioProps): GUI.Radio
---@field group string|nil
local Radio = Checkable:extend()
Radio.styleName = "radio"
Radio.isRadio = true

function Radio:setChecked(checked, silent)
    local changed = Checkable.setChecked(self, checked, silent)
    if changed and self.checked and self.group and self.parent then
        for _, sib in ipairs(self.parent.children) do
            if sib ~= self and sib.group == self.group and sib.isRadio then
                Checkable.setChecked(sib, false, silent)
            end
        end
    end
    return changed
end

function Radio:toggle()
    if self:isEnabled() and not self.checked then self:setChecked(true) end
end

function Radio:drawIndicator(r, x, y, size)
    -- `indicatorPaint` (optional, from the theme): draws the whole indicator
    if Style.paint(self, r, "indicatorPaint", x, y, size, size) then return end
    if Style.drawSkin(self, r, "skin", x, y, size, size) then
        -- with a skin, the mark is a circle (`mark` color) on top, unless the image already includes it
        if self.checked and self:getStyle("markCircle", false) then
            local m = math.max(2, math.floor(size / 4))
            r:rect(x + m, y + m, size - 2 * m, size - 2 * m, self:getStyle("mark"), size / 2 - m)
        end
        return
    end
    local half = size / 2
    r:rect(x, y, size, size, self:getStyle("bg"), half)
    local bw = self:getStyle("borderWidth", 0)
    if bw > 0 then r:border(x, y, size, size, self:getStyle("borderColor"), bw, half) end
    if self.checked then
        local m = math.max(2, math.floor(size / 4))
        r:rect(x + m, y + m, size - 2 * m, size - 2 * m, self:getStyle("mark"), half - m)
    end
end

return Radio
