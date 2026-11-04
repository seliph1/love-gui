-- TouchControl: base class of the on-screen game controls (Joystick, TouchButton, TouchPad, TouchSlider, ...).
--
-- It turns the two input paths into one pointer model so a subclass only implements three hooks:
--   * touch events (`touchpressed` / `touchmoved` / `touchreleased`): every finger is tracked by its id, so several
--     controls can be used at the same time (joystick with the left thumb, buttons with the right one);
--   * mouse events (button 1, captured while pressed): lets you test the controls on a desktop.
--     Mouse events synthesized from a touch (`istouch`) are ignored, so a finger is never handled twice.
-- A control follows a single pointer at a time; extra fingers that land on it are ignored.
-- The controls stop propagation of the events they handle (a scrolling parent does not steal the drag) and
-- prevent the default action (they never take keyboard focus away from a text field).
--
-- Hooks (all receive the local and the global position of the pointer):
--   onPointerDown(id, lx, ly, gx, gy) -> boolean   # return true to accept the pointer
--   onPointerMove(id, lx, ly, gx, gy, dx, dy)      # dx, dy: movement since the previous event, in global px
--   onPointerUp(id, lx, ly, gx, gy, cancelled)
-- API: isActive(), getPointer(), cancel().
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")

---@class GUI.TouchControl : GUI.Widget
---@field new fun(props?: GUI.ElementProps): GUI.TouchControl
---@field pressed boolean
local TouchControl = Widget:extend()

function TouchControl:create(props)
    local el = Widget.create(self, props)
    el._ptr = nil
    el._lastGx, el._lastGy = 0, 0
    return el
end

--- Hook: a pointer went down inside the control. Return true to accept it.
function TouchControl:onPointerDown(id, lx, ly, gx, gy) return false end
--- Hook: the accepted pointer moved.
function TouchControl:onPointerMove(id, lx, ly, gx, gy, dx, dy) end
--- Hook: the accepted pointer was released (`cancelled`: it was taken away, see `cancel`).
function TouchControl:onPointerUp(id, lx, ly, gx, gy, cancelled) end

--- True while a pointer (finger or mouse) is held on the control.
---@return boolean
function TouchControl:isActive()
    return self._ptr ~= nil
end

--- Id of the pointer being tracked (touch id, or "mouse"), or nil.
---@return any
function TouchControl:getPointer()
    return self._ptr
end

function TouchControl:_down(id, gx, gy)
    if self._ptr ~= nil then return false end
    self._ptr = id
    self._lastGx, self._lastGy = gx, gy
    local lx, ly = self:toLocal(gx, gy)
    if self:onPointerDown(id, lx, ly, gx, gy) then return true end
    if self._ptr == id then self._ptr = nil end
    return false
end

function TouchControl:_move(gx, gy)
    local id = self._ptr
    if id == nil then return end
    local dx, dy = gx - self._lastGx, gy - self._lastGy
    self._lastGx, self._lastGy = gx, gy
    local lx, ly = self:toLocal(gx, gy)
    self:onPointerMove(id, lx, ly, gx, gy, dx, dy)
end

function TouchControl:_up(gx, gy, cancelled)
    local id = self._ptr
    if id == nil then return end
    self._ptr = nil
    if id == "mouse" then self:releaseMouse() end
    self._lastGx, self._lastGy = gx, gy
    local lx, ly = self:toLocal(gx, gy)
    self:onPointerUp(id, lx, ly, gx, gy, cancelled or false)
end

--- Drops the pointer being tracked as if it had been released (the subclass sees `cancelled = true`).
--- Used when the control is disabled or hidden while a finger is on it.
function TouchControl:cancel()
    if self._ptr == nil then return end
    self._cancelling = true
    self:_up(self._lastGx, self._lastGy, true)
    self._cancelling = false
end

-- While cancelling, the control may already be disabled (that is why it is being cancelled), and a disabled element
-- gets no events: deliver them anyway so the game still hears "release"/"cancel" and can drop what the finger started.
function TouchControl:emit(type, fields)
    fields = fields or {}
    if self._cancelling then fields.always = true end
    return Widget.emit(self, type, fields)
end

---@param enabled boolean
function TouchControl:setEnabled(enabled)
    Widget.setEnabled(self, enabled)
    if not self:isEnabled() then self:cancel() end
end

---@param visible boolean
function TouchControl:setVisible(visible)
    Widget.setVisible(self, visible)
    if not self.visible then self:cancel() end
end

function TouchControl:handleEvent(ev)
    local t = ev.type
    if t == "touchpressed" then
        self:_down(ev.id, ev.x, ev.y)
        ev:stopPropagation()
        ev:preventDefault()
    elseif t == "touchmoved" then
        if self._ptr == ev.id then self:_move(ev.x, ev.y) end
        ev:stopPropagation()
    elseif t == "touchreleased" then
        if self._ptr == ev.id then self:_up(ev.x, ev.y, false) end
        ev:stopPropagation()
    elseif t == "mousedown" then
        if ev.istouch then
            ev:stopPropagation()
            ev:preventDefault()
        elseif ev.button == 1 then
            if self:_down("mouse", ev.x, ev.y) then self:captureMouse() end
            ev:stopPropagation()
            ev:preventDefault()
        end
    elseif t == "mousemove" then
        if not ev.istouch and self._ptr == "mouse" then self:_move(ev.x, ev.y) end
    elseif t == "mouseup" then
        if ev.istouch then
            ev:stopPropagation()
        elseif ev.button == 1 and self._ptr == "mouse" then
            self:_up(ev.x, ev.y, false)
            ev:stopPropagation()
        end
    end
end

return TouchControl
