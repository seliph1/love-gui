-- TouchButton: round on-screen action button for touch games (jump, fire, ability, ...), with an optional cooldown.
--
-- Props: text, icon, size (side in px, default 64), cooldown (seconds; when > 0 every press starts it),
-- showCooldownText (default true).
-- Events: "press" ({ x, y }) when the finger lands, "release" ({ x, y, inside, cancelled }) when it lifts,
-- "action" when it lifts still inside the button (a tap), "blocked" when pressed while cooling down,
-- "ready" when a cooldown ends.
-- Cooldown: the button ignores presses until it ends and a dark pie sweeps away clockwise with the time left.
-- API: isDown(), startCooldown(seconds?), resetCooldown(), isCoolingDown(), getCooldown() (seconds left),
-- getCooldownFraction() (1 = just started, 0 = ready).
-- Style keys (all optional, fall back to translucent defaults): face, facePressed, outline, fg, shade, shadeText.
-- A press outside the circle (in a corner of the bounding box) is ignored.
local prefix = (...):match("^(.*)%.[^.]+$")
local TouchControl = require(prefix .. ".touch_control")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Icons = require(base .. ".render.icons")

local pi = math.pi

-- Default colors: module-level so drawing allocates no tables (a fallback literal per `getStyle` call is garbage every frame).
local FACE, FACE_PRESSED, OUTLINE = { 1, 1, 1, 0.2 }, { 1, 1, 1, 0.5 }, { 1, 1, 1, 0.55 }
local FG, SHADE, SHADE_TEXT = { 1, 1, 1, 0.95 }, { 0, 0, 0, 0.55 }, { 1, 1, 1, 1 }

---Properties of `GUI.TouchButton.new`.
---@class GUI.TouchButtonProps : GUI.ElementProps
---@field text? string
---@field icon? string
---@field size? number                 # side in px (default 64)
---@field cooldown? number             # seconds; every press starts it
---@field showCooldownText? boolean    # default true

---Round touch button. `"press"`, `"release"`, `"action"`, `"blocked"` and `"ready"` events.
---@class GUI.TouchButton : GUI.TouchControl
---@field new fun(props?: GUI.TouchButtonProps): GUI.TouchButton
---@field text string|nil
---@field icon string|nil
---@field size number
---@field cooldown number|nil
---@field showCooldownText boolean
local TouchButton = TouchControl:extend()
TouchButton.styleName = "touchbutton"

function TouchButton:create(props)
    local el = TouchControl.create(self, props)
    el.size = el.size or 64
    if el.showCooldownText == nil then el.showCooldownText = true end
    el.pressed = false
    el._cd, el._cdTotal = 0, 0
    return el
end

---@return number w
---@return number h
function TouchButton:measureSelf()
    return self.size, self.size
end

---@return boolean
function TouchButton:isDown()
    return self.pressed
end

---@return boolean
function TouchButton:isCoolingDown()
    return self._cd > 0
end

--- Seconds left of the cooldown (0 when ready).
---@return number
function TouchButton:getCooldown()
    return self._cd
end

--- 1 right after the cooldown starts, falling to 0 when ready.
---@return number
function TouchButton:getCooldownFraction()
    if self._cd <= 0 or self._cdTotal <= 0 then return 0 end
    return math.min(self._cd / self._cdTotal, 1)
end

--- Starts the cooldown (default: the `cooldown` prop). While it runs the button ignores presses.
---@param seconds? number
function TouchButton:startCooldown(seconds)
    seconds = seconds or self.cooldown or 0
    if seconds <= 0 then return end
    self._cd, self._cdTotal = seconds, seconds
end

--- Clears the cooldown at once, without the "ready" event.
function TouchButton:resetCooldown()
    self._cd, self._cdTotal = 0, 0
end

function TouchButton:updateSelf(dt)
    if self._cd > 0 then
        self._cd = self._cd - dt
        if self._cd <= 0 then
            self._cd, self._cdTotal = 0, 0
            self:emit("ready", {})
        end
    end
end

-- Can a pointer at the local point (lx, ly) press the button now? Emits "blocked" while cooling down.
function TouchButton:_canPress(lx, ly)
    local r = math.min(self.w, self.h) / 2
    local dx, dy = lx - self.w / 2, ly - self.h / 2
    if dx * dx + dy * dy > r * r then return false end
    if self._cd > 0 then
        self:emit("blocked", {})
        return false
    end
    return true
end

function TouchButton:onPointerDown(id, lx, ly, gx, gy)
    if not self:_canPress(lx, ly) then return false end
    self.pressed = true
    self:emit("press", { x = gx, y = gy })
    if self.cooldown and self.cooldown > 0 then self:startCooldown() end
    return true
end

function TouchButton:_inside(lx, ly)
    local r = math.min(self.w, self.h) / 2
    local dx, dy = lx - self.w / 2, ly - self.h / 2
    return dx * dx + dy * dy <= r * r
end

function TouchButton:onPointerUp(id, lx, ly, gx, gy, cancelled)
    self.pressed = false
    local inside = not cancelled and self:_inside(lx, ly)
    self:emit("release", { x = gx, y = gy, inside = inside, cancelled = cancelled })
    if inside then self:emit("action", { x = gx, y = gy }) end
end

-- Text of the remaining cooldown: one decimal under 10 s, whole seconds above.
local function cooldownText(left)
    if left < 10 then return string.format("%.1f", left) end
    return tostring(math.ceil(left))
end

--- Draws the disc, the icon/text and the cooldown pie centered at (cx, cy).
function TouchButton:drawFace(r, cx, cy, radius)
    local face = self.pressed and self:getStyle("facePressed", FACE_PRESSED) or self:getStyle("face", FACE)
    r:circle(cx, cy, radius, face)
    r:circle(cx, cy, radius - 1, self:getStyle("outline", OUTLINE), 2)

    local isz = self.icon and Icons.size(self.icon) or 0
    if isz and isz > 0 then
        r:icon(self.icon, cx - isz / 2, cy - isz / 2, isz)
    elseif self.text and self.text ~= "" then
        r:printIn(self.text, cx - radius, cy - radius, radius * 2, radius * 2, "center",
            self:getStyle("fg", FG), Style.font(self, r))
    end

    if self._cd > 0 then
        local frac = self:getCooldownFraction()
        r:arc(cx, cy, radius, -pi / 2, -pi / 2 + 2 * pi * frac, self:getStyle("shade", SHADE))
        if self.showCooldownText then
            r:printIn(cooldownText(self._cd), cx - radius, cy - radius, radius * 2, radius * 2, "center",
                self:getStyle("shadeText", SHADE_TEXT), Style.font(self, r))
        end
    end
end

function TouchButton:drawSelf(r, x, y)
    local radius = math.min(self.w, self.h) / 2
    self:drawFace(r, x + self.w / 2, y + self.h / 2, radius)
end

return TouchButton
