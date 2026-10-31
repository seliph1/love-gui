-- Title bar of a window: draws the title and moves the window when dragged (left button).
-- Dragging uses mouse capture and a fixed offset between the cursor and the window (no jumps).
-- Double click toggles maximize/restore. `checked` marks the active window (the "checked" state
-- of the "titlebar" style). The control buttons are children of the bar.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")
local Style = require(base .. ".render.style")

local Titlebar = Widget:extend()
Titlebar.styleName = "titlebar"

function Titlebar:handleEvent(ev)
    local t, win = ev.type, self.window
    if not win then return end
    if t == "mousedown" and ev.button == 1 and ev.target == self then
        if ev.presses == 2 and win:canMaximize() then
            win:toggleMaximize()
            return
        end
        if win.state == "maximized" then return end
        local gx, gy = win:getGlobalPosition()
        self._grabX, self._grabY = ev.x - gx, ev.y - gy
        self.dragging = true
        self:captureMouse()
    elseif t == "mousemove" and self.dragging then
        win:moveToGlobal(ev.x - self._grabX, ev.y - self._grabY)
    elseif t == "mouseup" and ev.button == 1 and self.dragging then
        self.dragging = false
        self:releaseMouse()
    end
end

function Titlebar:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local pad = self:getStyle("padding", 6)
    if self.window and self.window:getFloatOffset() > 0 then -- banner: centered text, buttons outside it
        r:iconText(self.window.icon, self.window.title, x + pad, y, math.max(0, self.w - 2 * pad), self.h,
            "center", self:getStyle("fg"), Style.font(self, r), self.window.iconSize, self:getStyle("iconGap", 4))
        return
    end
    local right = self.w
    for _, c in ipairs(self.children) do
        if c.visible and c.x < right then right = c.x end
    end
    local win = self.window
    r:iconText(win and win.icon, win and win.title or "", x + pad, y, math.max(0, right - 2 * pad),
        self.h, "left", self:getStyle("fg"), Style.font(self, r), win and win.iconSize, self:getStyle("iconGap", 4))
end

return Titlebar
