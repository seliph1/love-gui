-- SteeringWheel: on-screen steering wheel for racing and driving games. Put a finger on it and turn: the wheel rotates
-- with the finger (it follows how far the finger has turned around the center, not where it is), up to `maxAngle` on
-- each side. When the finger lifts the wheel springs back to the center.
--
-- Props:
--   size         side in px (default 160).
--   maxAngle     degrees the wheel can turn to each side (default 90).
--   autoCenter   spring back to the center when released (default true).
--   returnSpeed  how fast it springs back, in full turns of the range per second (default 4); 0 = instantly.
-- State: value (-1 full left .. 1 full right), angle (degrees, positive = clockwise).
-- Events: "press", "change" ({ value, angle }) and "release" ({ value, angle }).
-- API: setAngle(deg, silent), setValue(v, silent), getValue(), getAngle().
--   icon       optional icon on the hub (a name from `render/icons.lua`; it stays upright), iconSize (px, default 0.4 * the radius),
--              iconColor.
-- Look: neutral translucent white, independent of the theme. `style` keys (optional): rim, spoke, hub, mark.
local prefix = (...):match("^(.*)%.[^.]+$")
local TouchControl = require(prefix .. ".touch_control")

local sqrt, atan2, deg, rad = math.sqrt, math.atan2 or math.atan, math.deg, math.rad
local cos, sin = math.cos, math.sin
local min, max = math.min, math.max

-- Default colors and a scratch line (module-level: drawing allocates no tables).
local RIM, SPOKE, HUB, MARK = { 1, 1, 1, 0.3 }, { 1, 1, 1, 0.3 }, { 1, 1, 1, 0.45 }, { 1, 0.55, 0.3, 0.95 }
local LINE = { 0, 0, 0, 0 }
local ICON = { 1, 1, 1, 0.95 }

---Properties of `GUI.SteeringWheel.new`.
---@class GUI.SteeringWheelProps : GUI.ElementProps
---@field size? number
---@field maxAngle? number
---@field autoCenter? boolean
---@field returnSpeed? number
---@field icon? string          # icon drawn on the hub
---@field iconSize? number
---@field iconColor? GUI.Color

---Steering wheel. `"press"`, `"change"` (`ev.value`, `ev.angle`) and `"release"` events.
---@class GUI.SteeringWheel : GUI.TouchControl
---@field new fun(props?: GUI.SteeringWheelProps): GUI.SteeringWheel
---@field size number
---@field maxAngle number
---@field autoCenter boolean
---@field returnSpeed number
---@field value number
---@field angle number
local SteeringWheel = TouchControl:extend()
SteeringWheel.styleName = "steeringwheel"

function SteeringWheel:create(props)
    local el = TouchControl.create(self, props)
    el.size = el.size or 160
    el.maxAngle = el.maxAngle or 90
    if el.autoCenter == nil then el.autoCenter = true end
    el.returnSpeed = el.returnSpeed or 4
    el.angle, el.value = 0, 0
    el.pressed = false
    el._fa = nil -- angle of the finger around the center on the previous event
    return el
end

---@return number w
---@return number h
function SteeringWheel:measureSelf()
    return self.size, self.size
end

---@return number
function SteeringWheel:getValue()
    return self.value
end

---@return number
function SteeringWheel:getAngle()
    return self.angle
end

---@param degrees number
---@param silent? boolean
---@return boolean changed
function SteeringWheel:setAngle(degrees, silent)
    degrees = min(max(degrees, -self.maxAngle), self.maxAngle)
    if degrees == self.angle then return false end
    self.angle = degrees
    self.value = degrees / self.maxAngle
    if not silent then self:emit("change", { value = self.value, angle = self.angle }) end
    return true
end

---@param v number  # -1..1
---@param silent? boolean
---@return boolean changed
function SteeringWheel:setValue(v, silent)
    return self:setAngle(v * self.maxAngle, silent)
end

-- Angle of the local point around the center of the wheel in degrees, or nil too close to the center to tell.
function SteeringWheel:_fingerAngle(lx, ly)
    local dx, dy = lx - self.w / 2, ly - self.h / 2
    if sqrt(dx * dx + dy * dy) < 6 then return nil end
    return deg(atan2(dy, dx))
end

function SteeringWheel:onPointerDown(id, lx, ly)
    self.pressed = true
    self._fa = self:_fingerAngle(lx, ly)
    self:emit("press", { value = self.value, angle = self.angle })
    return true
end

function SteeringWheel:onPointerMove(id, lx, ly)
    local a = self:_fingerAngle(lx, ly)
    if not a then return end
    if self._fa then
        local delta = (a - self._fa + 180) % 360 - 180 -- shortest way around, so crossing -180/180 does not jump
        self:setAngle(self.angle + delta)
    end
    self._fa = a
end

function SteeringWheel:onPointerUp()
    self.pressed = false
    self._fa = nil
    self:emit("release", { value = self.value, angle = self.angle })
    if self.autoCenter and self.returnSpeed <= 0 then self:setAngle(0) end
end

function SteeringWheel:updateSelf(dt)
    if self._ptr ~= nil or not self.autoCenter or self.angle == 0 then return end
    local step = self.returnSpeed * self.maxAngle * dt
    if step <= 0 or math.abs(self.angle) <= step then
        self:setAngle(0)
    else
        self:setAngle(self.angle + (self.angle > 0 and -step or step))
    end
end

function SteeringWheel:drawSelf(r, x, y)
    local cx, cy = x + self.w / 2, y + self.h / 2
    local R = min(self.w, self.h) / 2
    local rimW = R * 0.12
    local rim = self:look("rim", RIM)
    local th = rad(self.angle)

    r:circle(cx, cy, R - rimW / 2, rim, rimW)
    -- three spokes (left, right, down) so the wheel reads as turning, and a mark at the top of the rim
    local spoke = self:look("spoke", SPOKE)
    for k = 0, 2 do
        local a = th + k * math.pi / 2 -- right, down, left
        LINE[1], LINE[2] = cx, cy
        LINE[3], LINE[4] = cx + cos(a) * (R - rimW), cy + sin(a) * (R - rimW)
        r:line(LINE, spoke, rimW * 0.9)
    end
    r:circle(cx, cy, R * 0.22, self:look("hub", HUB))
    self:drawIcon(r, self.icon, cx, cy, self.iconSize or R * 0.4, self.iconColor or ICON)
    local top = th - math.pi / 2
    LINE[1], LINE[2] = cx + cos(top) * (R - rimW * 1.6), cy + sin(top) * (R - rimW * 1.6)
    LINE[3], LINE[4] = cx + cos(top) * R, cy + sin(top) * R
    r:line(LINE, self:look("mark", MARK), rimW * 0.8)
end

return SteeringWheel
