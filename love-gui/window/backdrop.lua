-- Backdrop: veil that sits right below a modal window. It covers the whole manager area, so
-- the windows behind stop receiving hover/clicks/wheel. Clicking it does not change focus and
-- fires "outsideclick" on the modal window (e.g. to close it). Props: color ({r,g,b,a}).
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")

local Backdrop = Widget:extend()
Backdrop.isBackdrop = true

function Backdrop:create(props)
    local el = Widget.create(self, props)
    el.color = el.color or { 0, 0, 0, 0.45 }
    return el
end

function Backdrop:drawSelf(r, x, y)
    r:rect(x, y, self.w, self.h, self.color)
end

function Backdrop:handleEvent(ev)
    if ev.type == "mousedown" then
        ev:preventDefault() -- does not take focus away from inside the modal window
        local win = self.window
        if win and not win._destroyed then win:emit("outsideclick", { x = ev.x, y = ev.y }) end
    end
end

-- Follows the manager's size (called by it, as for maximized windows).
function Backdrop:_fitToManager()
    local p = self.parent
    if p then self:setSize(p.w, p.h) end
end

return Backdrop
