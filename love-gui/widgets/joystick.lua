-- Joystick: virtual analog stick for touch games.
--
-- Props:
--   mode       "fixed" (default): the stick sits in the middle of the widget and the knob moves from there;
--              "floating": the widget is a touch area (make it as big as you like) and the stick appears where the
--              finger lands, hiding again when it lifts.
--   radius     travel of the knob in px (default 60, or half the smaller side when the widget has a size).
--   knobRadius radius of the knob (default 0.45 * radius).
--   deadzone   0..1 fraction of the radius that reads as zero (default 0.1); the rest is rescaled to 0..1.
--   follow     dynamic stick (default false): when the finger goes past the radius the base is dragged along, so the
--              finger always stays on the edge of the circle and the stick never "runs out" of travel. The base returns
--              to its place on release. Works in both modes.
-- State: vx, vy (-1..1; x grows to the right and y DOWN, like the screen), magnitude (0..1),
-- angle (radians, `atan2(vy, vx)`, kept after release), active.
-- Events: "press", "change" (when the vector changes; also back to 0 on release) and "release",
-- all with `ev.vx`, `ev.vy`, `ev.magnitude`, `ev.angle`.
-- API: getVector() -> vx, vy; getAngle(); getMagnitude(); isActive(); cancel().
--   icon       optional icon on the knob (a name from `render/icons.lua`), iconSize (px, default 1.1 * knob radius), iconColor.
-- Look: neutral translucent white, independent of the theme. `style` keys (optional): base, baseBorder, knob, knobActive,
-- knobBorder, outlineWidth.
local prefix = (...):match("^(.*)%.[^.]+$")
local TouchControl = require(prefix .. ".touch_control")

local sqrt, atan2 = math.sqrt, math.atan2 or math.atan
local min, max = math.min, math.max

-- Default colors (module-level: drawing allocates no tables).
local BASE, BASE_BORDER = { 1, 1, 1, 0.12 }, { 1, 1, 1, 0.4 }
local KNOB, KNOB_ACTIVE, KNOB_BORDER = { 1, 1, 1, 0.35 }, { 1, 1, 1, 0.6 }, { 1, 1, 1, 0.7 }
local ICON = { 1, 1, 1, 0.95 }

---Properties of `GUI.Joystick.new`.
---@class GUI.JoystickProps : GUI.ElementProps
---@field mode? "fixed"|"floating"   # default "fixed"
---@field radius? number             # travel of the knob in px
---@field knobRadius? number         # default 0.45 * radius
---@field deadzone? number           # 0..1 (default 0.1)
---@field follow? boolean            # dynamic stick: the base follows a finger that goes past the radius
---@field icon? string               # icon drawn on the knob
---@field iconSize? number
---@field iconColor? GUI.Color

---Virtual analog stick. `"press"`, `"change"` and `"release"` events (`ev.vx`, `ev.vy`, `ev.magnitude`, `ev.angle`).
---@class GUI.Joystick : GUI.TouchControl
---@field new fun(props?: GUI.JoystickProps): GUI.Joystick
---@field mode "fixed"|"floating"
---@field radius number|nil
---@field knobRadius number|nil
---@field deadzone number
---@field vx number
---@field vy number
---@field magnitude number
---@field angle number
local Joystick = TouchControl:extend()
Joystick.styleName = "joystick"

function Joystick:create(props)
    local el = TouchControl.create(self, props)
    el.mode = el.mode or "fixed"
    el.deadzone = min(max(el.deadzone or 0.1, 0), 0.99)
    el.vx, el.vy, el.magnitude, el.angle = 0, 0, 0, 0
    el._bx, el._by = 0, 0     -- center of the stick (local)
    el._kx, el._ky = 0, 0     -- knob offset from the center, in px
    el.pressed = false
    return el
end

---@return number w
---@return number h
function Joystick:measureSelf()
    local d = (self.radius or 60) * 2
    return d, d
end

--- Travel radius of the knob in px.
---@return number
function Joystick:getRadius()
    return self.radius or max(min(self.w, self.h) / 2, 1)
end

---@return number vx
---@return number vy
function Joystick:getVector()
    return self.vx, self.vy
end

---@return number
function Joystick:getAngle()
    return self.angle
end

---@return number
function Joystick:getMagnitude()
    return self.magnitude
end

function Joystick:_fields()
    return { vx = self.vx, vy = self.vy, magnitude = self.magnitude, angle = self.angle }
end

-- Recomputes the vector from the pointer at the local point (lx, ly); emits "change" when it moved.
function Joystick:_track(lx, ly)
    local radius = self:getRadius()
    local dx, dy = lx - self._bx, ly - self._by
    local dist = sqrt(dx * dx + dy * dy)
    if self.follow and dist > radius then
        -- dynamic stick: the base is dragged along so the finger stays on the edge of the circle
        local k = (dist - radius) / dist
        self._bx, self._by = self._bx + dx * k, self._by + dy * k
        dx, dy = lx - self._bx, ly - self._by
        dist = sqrt(dx * dx + dy * dy)
    end
    local vx, vy, mag, ang = 0, 0, 0, self.angle
    if dist > 0 then
        ang = atan2(dy, dx)
        local m = min(dist / radius, 1)
        self._kx, self._ky = dx / dist * min(dist, radius), dy / dist * min(dist, radius)
        if m > self.deadzone then
            mag = (m - self.deadzone) / (1 - self.deadzone)
            vx, vy = math.cos(ang) * mag, math.sin(ang) * mag
        end
    else
        self._kx, self._ky = 0, 0
    end
    local changed = vx ~= self.vx or vy ~= self.vy
    self.vx, self.vy, self.magnitude, self.angle = vx, vy, mag, ang
    if changed then self:emit("change", self:_fields()) end
end

function Joystick:onPointerDown(id, lx, ly)
    if self.mode == "floating" then
        self._bx, self._by = lx, ly
    else
        self._bx, self._by = self.w / 2, self.h / 2
    end
    self.pressed = true
    self._kx, self._ky = 0, 0
    self:emit("press", self:_fields())
    self:_track(lx, ly)
    return true
end

function Joystick:onPointerMove(id, lx, ly)
    self:_track(lx, ly)
end

function Joystick:onPointerUp()
    self.pressed = false
    self._kx, self._ky = 0, 0
    local changed = self.vx ~= 0 or self.vy ~= 0
    self.vx, self.vy, self.magnitude = 0, 0, 0
    if changed then self:emit("change", self:_fields()) end
    self:emit("release", self:_fields())
end

function Joystick:drawSelf(r, x, y)
    local floating = self.mode == "floating"
    if floating and not self.pressed then return end
    local radius = self:getRadius()
    local cx, cy
    if self.pressed then
        cx, cy = x + self._bx, y + self._by -- follows the finger in floating mode and with `follow`
    else
        cx, cy = x + self.w / 2, y + self.h / 2
    end
    r:circle(cx, cy, radius, self:look("base", BASE))
    local bw = self:look("outlineWidth", 2)
    r:circle(cx, cy, radius - 1, self:look("baseBorder", BASE_BORDER), bw)

    local kr = self.knobRadius or radius * 0.45
    local knob = self.pressed and self:look("knobActive", KNOB_ACTIVE) or self:look("knob", KNOB)
    r:circle(cx + self._kx, cy + self._ky, kr, knob)
    r:circle(cx + self._kx, cy + self._ky, kr - 1, self:look("knobBorder", KNOB_BORDER), bw)
    self:drawIcon(r, self.icon, cx + self._kx, cy + self._ky, self.iconSize or kr * 1.1, self.iconColor or ICON)
end

return Joystick
