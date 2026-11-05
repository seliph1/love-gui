-- TouchSlider: big finger-friendly slider for touch games (throttle, zoom, brake pedal). The thumb jumps under the
-- finger and follows it.
--
-- Props:
--   orientation  "vertical" (default; the maximum is at the top) or "horizontal".
--   value, min (0), max (1)
--   returnTo     value the slider springs back to when the finger lifts (nil = it stays where it was left).
--                Use 0.5 with `min = 0, max = 1` (or 0 with `min = -1, max = 1`) for a self-centering stick axis.
--   returnSpeed  how fast it springs back, in ranges per second (default 4); 0 = instantly.
--   length, thickness  size of the long and short side in px (default 160 x 48).
-- Events: "press", "change" ({ value }), "release".
-- API: setValue(v, silent), getValue(), getFraction().
--   icon       optional icon on the thumb (a name from `render/icons.lua`), iconSize (px, default 0.6 * the thumb), iconColor.
-- Look: neutral translucent white, independent of the theme. `style` keys (optional): track, fill, thumb, thumbActive,
-- thumbBorder.
local prefix = (...):match("^(.*)%.[^.]+$")
local TouchControl = require(prefix .. ".touch_control")

local min, max = math.min, math.max

-- Default colors (module-level: drawing allocates no tables).
local TRACK, FILL = { 1, 1, 1, 0.18 }, { 1, 1, 1, 0.45 }
local THUMB, THUMB_ACTIVE, THUMB_BORDER = { 1, 1, 1, 0.45 }, { 1, 1, 1, 0.7 }, { 1, 1, 1, 0.7 }
local ICON = { 1, 1, 1, 0.95 }

---Properties of `GUI.TouchSlider.new`.
---@class GUI.TouchSliderProps : GUI.ElementProps
---@field orientation? "vertical"|"horizontal"
---@field value? number
---@field min? number                  # default 0
---@field max? number                  # default 1
---@field returnTo? number             # spring-back value
---@field returnSpeed? number          # ranges per second (default 4; 0 = instant)
---@field length? number               # default 160
---@field thickness? number            # default 48
---@field icon? string                 # icon drawn on the thumb
---@field iconSize? number
---@field iconColor? GUI.Color

---Large touch slider. `"press"`, `"change"` (`ev.value`) and `"release"` events.
---@class GUI.TouchSlider : GUI.TouchControl
---@field new fun(props?: GUI.TouchSliderProps): GUI.TouchSlider
---@field orientation "vertical"|"horizontal"
---@field value number
---@field min number
---@field max number
---@field returnTo number|nil
---@field returnSpeed number
---@field length number
---@field thickness number
local TouchSlider = TouchControl:extend()
TouchSlider.styleName = "touchslider"

function TouchSlider:create(props)
    local el = TouchControl.create(self, props)
    el.orientation = el.orientation or "vertical"
    el.min, el.max = el.min or 0, el.max or 1
    el.returnSpeed = el.returnSpeed or 4
    el.length = el.length or 160
    el.thickness = el.thickness or 48
    el.value = min(max(el.value or el.min, el.min), el.max)
    el.pressed = false
    return el
end

---@return number w
---@return number h
function TouchSlider:measureSelf()
    if self.orientation == "horizontal" then return self.length, self.thickness end
    return self.thickness, self.length
end

---@return number
function TouchSlider:getValue()
    return self.value
end

---@return number fraction  # 0..1
function TouchSlider:getFraction()
    local range = self.max - self.min
    return range > 0 and (self.value - self.min) / range or 0
end

---@param v number
---@param silent? boolean
---@return boolean changed
function TouchSlider:setValue(v, silent)
    v = min(max(v, self.min), self.max)
    if v == self.value then return false end
    self.value = v
    if not silent then self:emit("change", { value = v }) end
    return true
end

-- Half the thumb diameter: the travel of the thumb center is the track minus this on both ends.
function TouchSlider:_thumbRadius()
    return self.thickness * 0.5
end

-- Value under the local point (lx, ly).
function TouchSlider:_valueAt(lx, ly)
    local pad = self:_thumbRadius()
    local f
    if self.orientation == "horizontal" then
        f = (lx - pad) / max(self.w - 2 * pad, 1)
    else
        f = 1 - (ly - pad) / max(self.h - 2 * pad, 1)
    end
    return self.min + min(max(f, 0), 1) * (self.max - self.min)
end

function TouchSlider:onPointerDown(id, lx, ly)
    self.pressed = true
    self:emit("press", { value = self.value })
    self:setValue(self:_valueAt(lx, ly))
    return true
end

function TouchSlider:onPointerMove(id, lx, ly)
    self:setValue(self:_valueAt(lx, ly))
end

function TouchSlider:onPointerUp()
    self.pressed = false
    self:emit("release", { value = self.value })
    if self.returnTo and self.returnSpeed <= 0 then self:setValue(self.returnTo) end
end

function TouchSlider:updateSelf(dt)
    local target = self.returnTo
    if self._ptr ~= nil or not target or self.value == target then return end
    local step = self.returnSpeed * (self.max - self.min) * dt
    if step <= 0 or math.abs(target - self.value) <= step then
        self:setValue(target)
    else
        self:setValue(self.value + (target > self.value and step or -step))
    end
end

function TouchSlider:drawSelf(r, x, y)
    local horizontal = self.orientation == "horizontal"
    local pad = self:_thumbRadius()
    local trackT = self.thickness * 0.35
    local f = self:getFraction()

    -- positions along the long axis: `a` is the thumb center, `b` the start of the fill (the rest value)
    local len = (horizontal and self.w or self.h) - 2 * pad
    local a = pad + (horizontal and f or 1 - f) * len
    local restFrac = 0
    local rest = self.returnTo
    if rest and self.max > self.min then
        restFrac = (min(max(rest, self.min), self.max) - self.min) / (self.max - self.min)
    end
    local b = pad + (horizontal and restFrac or 1 - restFrac) * len
    local lo, hi = min(a, b), max(a, b)

    if horizontal then
        local cy = y + self.h / 2
        r:rect(x + pad, cy - trackT / 2, len, trackT, self:look("track", TRACK), trackT / 2)
        if hi - lo >= 1 then
            r:rect(x + lo, cy - trackT / 2, hi - lo, trackT, self:look("fill", FILL), trackT / 2)
        end
        r:circle(x + a, cy, pad, self.pressed and self:look("thumbActive", THUMB_ACTIVE)
            or self:look("thumb", THUMB))
        r:circle(x + a, cy, pad - 1, self:look("thumbBorder", THUMB_BORDER), 2)
        self:drawIcon(r, self.icon, x + a, cy, self.iconSize or pad * 1.2, self.iconColor or ICON)
    else
        local cx = x + self.w / 2
        r:rect(cx - trackT / 2, y + pad, trackT, len, self:look("track", TRACK), trackT / 2)
        if hi - lo >= 1 then
            r:rect(cx - trackT / 2, y + lo, trackT, hi - lo, self:look("fill", FILL), trackT / 2)
        end
        r:circle(cx, y + a, pad, self.pressed and self:look("thumbActive", THUMB_ACTIVE)
            or self:look("thumb", THUMB))
        r:circle(cx, y + a, pad - 1, self:look("thumbBorder", THUMB_BORDER), 2)
        self:drawIcon(r, self.icon, cx, y + a, self.iconSize or pad * 1.2, self.iconColor or ICON)
    end
end

return TouchSlider
