-- AimButton: ability button you aim by dragging, like the skills of a mobile MOBA. Press it, drag away from the center
-- to aim (an aim ring, a line and a dot show where) and lift the finger to cast. A quick tap, or a lift inside the
-- deadzone, casts without aiming (`aimed = false`: the game picks the target, e.g. the nearest enemy).
--
-- Extends `GUI.TouchButton` (text, icon, size and cooldown work the same; here the cooldown starts when the ability
-- is cast, not when the finger lands). Disabling or hiding the button while it is held cancels the aim without casting.
-- Props: aimRadius (px of drag for full range, default 90), deadzone (0..1 fraction of aimRadius that is not an aim,
-- default 0.15).
-- State: vx, vy (-1..1 direction scaled by the range; y grows DOWN), magnitude (0..1, the range), angle (radians,
-- `atan2(vy, vx)`), aiming (an aim is in progress, i.e. the finger is past the deadzone).
-- Events:
--   "press"                                       the finger landed
--   "aim"  ({ vx, vy, magnitude, angle, distance, aimed })  the aim changed (`distance` = magnitude * aimRadius, in px)
--   "cast" ({ vx, vy, magnitude, angle, distance, aimed })  the finger lifted: use these to throw the ability
--   "cancel"                                      the aim was cancelled (control disabled/hidden), nothing cast
--   "release"                                     the finger lifted (after "cast" or "cancel")
--   plus "blocked" and "ready" as in `TouchButton`.
-- Look: like `TouchButton` (icon, iconSize, iconColor and its style keys work the same), plus the style keys
-- aimRing, aimLine and aimDot.
local prefix = (...):match("^(.*)%.[^.]+$")
local TouchButton = require(prefix .. ".touch_button")

local sqrt, atan2 = math.sqrt, math.atan2 or math.atan
local min = math.min

-- Default colors and a scratch line (module-level: drawing allocates no tables).
local RING, LINE_C, DOT = { 1, 1, 1, 0.25 }, { 1, 1, 1, 0.6 }, { 1, 1, 1, 0.9 }
local LINE = { 0, 0, 0, 0 }

---Properties of `GUI.AimButton.new`.
---@class GUI.AimButtonProps : GUI.TouchButtonProps
---@field aimRadius? number
---@field deadzone? number

---Ability button aimed by dragging. `"aim"`, `"cast"` and `"cancel"` events.
---@class GUI.AimButton : GUI.TouchButton
---@field new fun(props?: GUI.AimButtonProps): GUI.AimButton
---@field aimRadius number
---@field deadzone number
---@field vx number
---@field vy number
---@field magnitude number
---@field angle number
---@field aiming boolean
local AimButton = TouchButton:extend()

function AimButton:create(props)
    local el = TouchButton.create(self, props)
    el.aimRadius = el.aimRadius or 90
    el.deadzone = min(math.max(el.deadzone or 0.15, 0), 0.99)
    el.vx, el.vy, el.magnitude, el.angle = 0, 0, 0, 0
    el.aiming = false
    el._kx, el._ky = 0, 0 -- dot offset from the center of the button, in px (clamped to the ring)
    return el
end

function AimButton:_fields()
    return {
        vx = self.vx, vy = self.vy, magnitude = self.magnitude, angle = self.angle,
        distance = self.magnitude * self.aimRadius, aimed = self.aiming,
    }
end

-- Recomputes the aim from the pointer at the local point (lx, ly); emits "aim" when it changed.
function AimButton:_aim(lx, ly)
    local dx, dy = lx - self.w / 2, ly - self.h / 2
    local dist = sqrt(dx * dx + dy * dy)
    local m = min(dist / self.aimRadius, 1)
    local vx, vy, mag, ang = 0, 0, 0, self.angle
    if dist > 0 then
        ang = atan2(dy, dx)
        local k = min(dist, self.aimRadius)
        self._kx, self._ky = dx / dist * k, dy / dist * k
        if m > self.deadzone then
            mag = (m - self.deadzone) / (1 - self.deadzone)
            vx, vy = math.cos(ang) * mag, math.sin(ang) * mag
        end
    else
        self._kx, self._ky = 0, 0
    end
    local changed = vx ~= self.vx or vy ~= self.vy
    self.vx, self.vy, self.magnitude, self.angle = vx, vy, mag, ang
    self.aiming = mag > 0
    if changed then self:emit("aim", self:_fields()) end
end

function AimButton:onPointerDown(id, lx, ly, gx, gy)
    if not self:_canPress(lx, ly) then return false end
    self.pressed = true
    self.vx, self.vy, self.magnitude, self.aiming = 0, 0, 0, false
    self._kx, self._ky = 0, 0
    self:emit("press", { x = gx, y = gy })
    return true
end

function AimButton:onPointerMove(id, lx, ly)
    self:_aim(lx, ly)
end

function AimButton:onPointerUp(id, lx, ly, gx, gy, cancelled)
    self.pressed = false
    local fields = self:_fields()
    self.vx, self.vy, self.magnitude, self.aiming = 0, 0, 0, false
    self._kx, self._ky = 0, 0
    if cancelled then
        self:emit("cancel", {})
    else
        self:emit("cast", fields)
        if self.cooldown and self.cooldown > 0 then self:startCooldown() end
    end
    self:emit("release", { x = gx, y = gy, inside = false, cancelled = cancelled })
end

function AimButton:drawSelf(r, x, y)
    local cx, cy = x + self.w / 2, y + self.h / 2
    if self.pressed then
        r:circle(cx, cy, self.aimRadius, self:look("aimRing", RING), self:look("outlineWidth", 2))
        if self.aiming or self._kx ~= 0 or self._ky ~= 0 then
            LINE[1], LINE[2], LINE[3], LINE[4] = cx, cy, cx + self._kx, cy + self._ky
            r:line(LINE, self:look("aimLine", LINE_C), 3)
            r:circle(cx + self._kx, cy + self._ky, 9, self:look("aimDot", DOT))
        end
    end
    self:drawFace(r, cx, cy, min(self.w, self.h) / 2)
end

return AimButton
