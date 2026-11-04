-- TouchPad: free-look area for touch games. Dragging a finger on it reports movement deltas (camera / aim),
-- like the right half of the screen in a mobile shooter. Invisible by default.
--
-- Props: sensitivity (multiplier on the deltas, default 1), invertY (default false), inertia (decay rate in 1/s: after
-- the finger lifts the movement keeps going and fades out; 0 = off, default 0), tapTime (max seconds of a tap,
-- default 0.25), tapSlop (max px a tap may travel, default 10), showArea (tint the whole area, default false),
-- showTouch (ring under the finger, default true).
-- Events:
--   "lookstart" ({ x, y })           the finger landed
--   "look"      ({ dx, dy, x, y })   movement in px (already scaled by `sensitivity`, y flipped by `invertY`);
--                                    inertia frames after the release are also "look" events
--   "lookend"   ({ x, y })           the finger lifted
--   "tap"       ({ x, y })           a short press that barely moved
-- API: isActive(), cancel().
-- Look: neutral translucent white, independent of the theme. `style` keys (optional): area, touch.
local prefix = (...):match("^(.*)%.[^.]+$")
local TouchControl = require(prefix .. ".touch_control")

local sqrt, exp = math.sqrt, math.exp

local AREA, TOUCH = { 1, 1, 1, 0.06 }, { 1, 1, 1, 0.35 } -- default colors (module-level: no per-frame tables)

---Properties of `GUI.TouchPad.new`.
---@class GUI.TouchPadProps : GUI.ElementProps
---@field sensitivity? number
---@field invertY? boolean
---@field inertia? number
---@field tapTime? number
---@field tapSlop? number
---@field showArea? boolean
---@field showTouch? boolean

---Free-look touch area. `"lookstart"`, `"look"`, `"lookend"` and `"tap"` events.
---@class GUI.TouchPad : GUI.TouchControl
---@field new fun(props?: GUI.TouchPadProps): GUI.TouchPad
---@field sensitivity number
---@field invertY boolean
---@field inertia number
---@field tapTime number
---@field tapSlop number
---@field showArea boolean
---@field showTouch boolean
local TouchPad = TouchControl:extend()
TouchPad.styleName = "touchpad"

local STOP_SPEED = 5 -- px/s under which the inertia stops

function TouchPad:create(props)
    local el = TouchControl.create(self, props)
    el.sensitivity = el.sensitivity or 1
    el.inertia = el.inertia or 0
    el.tapTime = el.tapTime or 0.25
    el.tapSlop = el.tapSlop or 10
    if el.showTouch == nil then el.showTouch = true end
    el._time = 0
    el._accX, el._accY = 0, 0     -- movement since the last update, to estimate the speed
    el._vx, el._vy = 0, 0         -- px/s, smoothed
    el._tx, el._ty = 0, 0         -- last pointer position (local), for the touch ring
    return el
end

function TouchPad:onPointerDown(id, lx, ly, gx, gy)
    self._downTime = self._time
    self._travel = 0
    self._vx, self._vy, self._accX, self._accY = 0, 0, 0, 0
    self._tx, self._ty = lx, ly
    self.pressed = true
    self:emit("lookstart", { x = gx, y = gy })
    return true
end

function TouchPad:onPointerMove(id, lx, ly, gx, gy, dx, dy)
    self._tx, self._ty = lx, ly
    self._travel = self._travel + sqrt(dx * dx + dy * dy)
    dx = dx * self.sensitivity
    dy = dy * self.sensitivity * (self.invertY and -1 or 1)
    self._accX, self._accY = self._accX + dx, self._accY + dy
    if dx ~= 0 or dy ~= 0 then
        self:emit("look", { dx = dx, dy = dy, x = gx, y = gy })
    end
end

function TouchPad:onPointerUp(id, lx, ly, gx, gy, cancelled)
    self.pressed = false
    if cancelled then self._vx, self._vy = 0, 0 end
    if not cancelled and self._travel <= self.tapSlop and (self._time - self._downTime) <= self.tapTime then
        self:emit("tap", { x = gx, y = gy })
    end
    self:emit("lookend", { x = gx, y = gy })
end

function TouchPad:updateSelf(dt)
    self._time = self._time + dt
    if dt <= 0 then return end
    if self._ptr ~= nil then
        -- speed estimate while dragging (smoothed so a pause before the release does not read as a stop)
        self._vx = self._vx * 0.5 + (self._accX / dt) * 0.5
        self._vy = self._vy * 0.5 + (self._accY / dt) * 0.5
        self._accX, self._accY = 0, 0
    elseif self.inertia > 0 and (self._vx ~= 0 or self._vy ~= 0) then
        local f = exp(-self.inertia * dt)
        self._vx, self._vy = self._vx * f, self._vy * f
        if sqrt(self._vx * self._vx + self._vy * self._vy) < STOP_SPEED then
            self._vx, self._vy = 0, 0
        else
            local gx, gy = self:getGlobalPosition()
            self:emit("look", { dx = self._vx * dt, dy = self._vy * dt, x = gx + self._tx, y = gy + self._ty })
        end
    end
end

function TouchPad:drawSelf(r, x, y)
    if self.showArea then
        r:rect(x, y, self.w, self.h, self:look("area", AREA), self:look("radius", 0))
    end
    if self.showTouch and self._ptr ~= nil then
        r:circle(x + self._tx, y + self._ty, 28, self:look("touch", TOUCH), 2)
    end
end

return TouchPad
