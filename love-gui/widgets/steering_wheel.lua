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
-- Look: neutral translucent white, independent of the theme: a faint plate with range ticks along the top, and a ringed
-- wheel with grip marks, three tapered spokes, an outlined hub and a blue mark at the top that turns with it.
-- `style` keys (optional): plate, plateBorder, tick, rim, rimBorder, grip, spoke, hub, mark, outlineWidth.
local prefix = (...):match("^(.*)%.[^.]+$")
local TouchControl = require(prefix .. ".touch_control")

local sqrt, atan2, deg, rad = math.sqrt, math.atan2 or math.atan, math.deg, math.rad
local cos, sin = math.cos, math.sin
local min, max = math.min, math.max

-- Default colors and a scratch line (module-level: drawing allocates no tables).
local PLATE, PLATE_BORDER, TICK = { 1, 1, 1, 0.08 }, { 1, 1, 1, 0.3 }, { 1, 1, 1, 0.45 }
local RIM, RIM_BORDER, GRIP = { 1, 1, 1, 0.2 }, { 1, 1, 1, 0.4 }, { 1, 1, 1, 0.22 }
local SPOKE, HUB, MARK = { 1, 1, 1, 0.22 }, { 1, 1, 1, 0.3 }, { 0.3, 0.55, 1, 1 }
local TICKS, GRIPS = 7, 24
local LINE = { 0, 0, 0, 0 }
local TRI = { 0, 0, 0, 0, 0, 0 }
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

-- Radial segment from radius `r0` to `r1` at angle `a`.
local function radial(r, cx, cy, a, r0, r1, color, width)
    local c, s = cos(a), sin(a)
    LINE[1], LINE[2], LINE[3], LINE[4] = cx + c * r0, cy + s * r0, cx + c * r1, cy + s * r1
    r:line(LINE, color, width)
end

-- One tapered spoke pointing along angle `a`: from the hub circle (radius `rh`, where the spoke is `w0` to each side) out to
-- `r1` (`w1` to each side). The inner edge follows the hub circle. Drawn as a triangle fan around the middle of the outer
-- edge (the shape is star-shaped from there), as a mesh when the graphics module has one.
local ARC = 6
local fan = {}
for i = 1, ARC + 5 do fan[i] = { 0, 0 } end

-- Writes vertex `i` of the fan at (`u`, `v`) in the spoke's frame (origin cx, cy; axis ux, uy). Module-level, so drawing
-- creates no closures.
local function put(i, cx, cy, ux, uy, u, v)
    local p = fan[i]
    p[1], p[2] = cx + ux * u - uy * v, cy + uy * u + ux * v
end

local function spokeMesh(self, r, cx, cy, a, rh, w0, r1, w1, color)
    local ux, uy = cos(a), sin(a)
    local n = ARC + 5
    put(1, cx, cy, ux, uy, r1, 0)
    put(2, cx, cy, ux, uy, r1, w1)
    put(3, cx, cy, ux, uy, r1, -w1)
    local phi = math.asin(w0 / rh)
    for i = 0, ARC do
        local t = -phi + 2 * phi * i / ARC
        put(4 + i, cx, cy, ux, uy, rh * cos(t), rh * sin(t))
    end
    put(n, cx, cy, ux, uy, r1, w1) -- close the fan
    local gfx = r.gfx
    if gfx.newMesh then
        local mesh = self._mesh
        if not mesh then
            mesh = gfx.newMesh(ARC + 5, "fan", "stream")
            self._mesh = mesh
        end
        mesh:setVertices(fan)
        gfx.setColor(color[1], color[2], color[3], (color[4] or 1) * r.alpha)
        gfx.draw(mesh)
    else
        for i = 2, n - 1 do
            TRI[1], TRI[2], TRI[3], TRI[4], TRI[5], TRI[6] = fan[1][1], fan[1][2], fan[i][1], fan[i][2], fan[i + 1][1], fan[i + 1][2]
            r:polygon(TRI, color)
        end
    end
end

function SteeringWheel:drawSelf(r, x, y)
    local cx, cy = x + self.w / 2, y + self.h / 2
    local R = min(self.w, self.h) / 2
    local ow = self:look("outlineWidth", 2)
    local bw = ow * 0.6
    local th = rad(self.angle)

    -- static plate with range ticks along the top: the wheel can turn from the first tick to the last one
    r:circle(cx, cy, R, self:look("plate", PLATE))
    r:circle(cx, cy, R - 1, self:look("plateBorder", PLATE_BORDER), ow)
    local tick = self:look("tick", TICK)
    local span = rad(min(self.maxAngle, 180))
    for k = 0, TICKS - 1 do
        local a = -math.pi / 2 - span + span * 2 * k / (TICKS - 1)
        radial(r, cx, cy, a, R * 0.9, R * 0.96, tick, bw)
    end

    -- the wheel itself: a ring with grip marks that turns with the finger
    local Rw = R * 0.8
    local rimW = R * 0.13
    r:circle(cx, cy, Rw - rimW / 2, self:look("rim", RIM), rimW)
    local edge = self:look("rimBorder", RIM_BORDER)
    r:circle(cx, cy, Rw, edge, bw)
    r:circle(cx, cy, Rw - rimW, edge, bw)
    local grip = self:look("grip", GRIP)
    for k = 0, GRIPS - 1 do
        radial(r, cx, cy, th + k * 2 * math.pi / GRIPS, Rw - rimW * 0.8, Rw - rimW * 0.2, grip, bw)
    end

    -- three tapered spokes (left, right, down) so the wheel reads as turning
    -- Each spoke is one mesh that stops exactly at the hub circle, so translucent colors never overlap.
    local spoke = self:look("spoke", SPOKE)
    local rh = R * 0.25
    for k = 0, 2 do
        spokeMesh(self, r, cx, cy, th + k * math.pi / 2, rh, R * 0.15, Rw - rimW, R * 0.09, spoke) -- right, down, left
    end

    -- hub with an outline; the icon stays upright
    r:circle(cx, cy, rh, self:look("hub", HUB))
    r:circle(cx, cy, rh, edge, bw)
    self:drawIcon(r, self.icon, cx, cy, self.iconSize or R * 0.4, self.iconColor or ICON)

    -- accent mark at the top of the rim (it brightens while held)
    local mark = self:look("mark", MARK)
    radial(r, cx, cy, th - math.pi / 2, Rw - rimW * 1.05, Rw + rimW * 0.05, mark, rimW * 0.55)
end

return SteeringWheel
