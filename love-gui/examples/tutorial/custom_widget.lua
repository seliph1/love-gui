local GUI = require("love-gui")

-- A new widget: a value bar that is dragged with the mouse.
-- Derive from GUI.Widget and implement the hooks you need.
local Meter = GUI.Widget:extend()
Meter.styleName = "progress" -- reuses the theme's ProgressBar colors

function Meter:create(props)
    local el = GUI.Widget.create(self, props)
    el.value = el.value or 0 -- from 0 to 1
    el.focusable = true
    return el
end

function Meter:setValue(v)
    v = math.max(0, math.min(1, v))
    if v == self.value then return end
    self.value = v
    self:emit("change", { value = v }) -- semantic event: only listeners on this widget receive it
end

-- Mouse events arrive here. `ev.lx` is the x position inside the widget.
function Meter:handleEvent(ev)
    if ev.type == "mousedown" and ev.button == 1 then
        self.dragging = true
        self:captureMouse() -- keeps receiving the mouse even outside the widget's bounds
        self:setValue(ev.lx / self.w)
    elseif ev.type == "mousemove" and self.dragging then
        self:setValue(ev.lx / self.w)
    elseif ev.type == "mouseup" and ev.button == 1 then
        self.dragging = false
        self:releaseMouse()
    end
end

-- Drawing: (x, y) is the global position. Always use the renderer `r`'s methods.
function Meter:drawSelf(r, x, y)
    r:rect(x, y, self.w, self.h, self:getStyle("bg"), 3)
    r:rect(x, y, self.w * self.value, self.h, self:getStyle("fill"), 3)
    r:printIn(math.floor(self.value * 100) .. "%", x, y, self.w, self.h, "center",
        self:getStyle("fg"), r:getFont(14))
end

return function(gui)
    local win = gui:createWindow({ title = "Custom widget", x = 40, y = 40, w = 300, h = 130 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 10 })

    local meter = win:add(Meter.new({ value = 0.35, h = 24 }))
    local label = win:add(GUI.Label.new({ text = "Drag the bar", layoutProps = { height = "auto" } }))
    meter:on("change", function(ev) label:setText(string.format("Value: %.2f", ev.value)) end)

    return win
end
