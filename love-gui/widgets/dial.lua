-- Dial: circular knob that edits a numeric value by dragging around its center, the keyboard or the wheel.
-- Props: value, min (0), max (1), step (optional; rounds), startAngle (degrees, default 135 = bottom left),
-- sweep (degrees, default 270, max 360), size (side in px, default 48), showValue (boolean), decimals, format (function).
-- Angles are measured clockwise from the +x axis (screen coordinates). "change" event with `ev.value`, only
-- when the value changes. setValue(v, silent).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local rad, deg = math.rad, math.deg
local cos, sin = math.cos, math.sin
local atan2 = math.atan2 or math.atan -- LuaJIT has atan2; Lua 5.3+ folds it into atan(y, x)

---Properties of `GUI.Dial.new`.
---@class GUI.DialProps : GUI.ElementProps
---@field value? number
---@field min? number                 # default 0
---@field max? number                 # default 1
---@field step? number                # rounds the value
---@field startAngle? number          # degrees, clockwise from the +x axis (default 135)
---@field sweep? number               # degrees covered from min to max (default 270, up to 360)
---@field size? number                # requested side in px (default 48)
---@field showValue? boolean          # prints the value in the center (default false)
---@field decimals? number            # decimal places of the printed value (default: from `step`)
---@field format? fun(value: number): string  # custom text for the printed value

---Dial widget (rotary knob). `"change"` event (`ev.value`).
---@class GUI.Dial : GUI.Widget
---@field new fun(props?: GUI.DialProps): GUI.Dial
---@field value number
---@field min number
---@field max number
---@field step number|nil
---@field startAngle number
---@field sweep number
---@field size number
---@field showValue boolean|nil
---@field decimals number|nil
---@field format (fun(value: number): string)|nil
---@field dragging boolean
local Dial = Widget:extend()
Dial.styleName = "dial"

function Dial:create(props)
    local el = Widget.create(self, props)
    el.min, el.max = el.min or 0, el.max or 1
    el.startAngle = el.startAngle or 135
    el.sweep = math.min(math.max(el.sweep or 270, 1), 360)
    el.size = el.size or 48
    el.focusable = true
    el.dragging = false
    el.value = el:_clamp(el.value or el.min)
    return el
end

function Dial:_clamp(v)
    local step = self.step
    if step and step > 0 then v = self.min + math.floor((v - self.min) / step + 0.5) * step end
    return math.min(math.max(v, self.min), self.max)
end

---@param v number
---@param silent? boolean
---@return boolean changed
function Dial:setValue(v, silent)
    v = self:_clamp(v)
    if v == self.value then return false end
    self.value = v
    if not silent then self:emit("change", { value = v }) end
    return true
end

---@return number
function Dial:getValue()
    return self.value
end

---@return number fraction  # 0..1
function Dial:getFraction()
    local range = self.max - self.min
    return range > 0 and (self.value - self.min) / range or 0
end

--- Value under the local point (lx, ly). In the dead zone of the arc it snaps to the nearest end.
---@param lx number
---@param ly number
---@return number
function Dial:_valueAt(lx, ly)
    local dx, dy = lx - self.w / 2, ly - self.h / 2
    if dx == 0 and dy == 0 then return self.value end
    local off = (deg(atan2(dy, dx)) - self.startAngle) % 360
    local f
    if off <= self.sweep then
        f = off / self.sweep
    else
        -- dead zone: closer to the end of the arc (sweep) or to its start (360)?
        f = (off - self.sweep < (360 - self.sweep) / 2) and 1 or 0
    end
    return self.min + f * (self.max - self.min)
end

---@return number w
---@return number h
function Dial:measureSelf()
    return self.size, self.size
end

---@param enabled boolean
function Dial:setEnabled(enabled)
    Widget.setEnabled(self, enabled)
    if not self.enabled then
        self.dragging, self.pressed = false, false
        self:releaseMouse()
    end
end

function Dial:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 then
        self.dragging, self.pressed = true, true
        self:captureMouse()
        self:setValue(self:_valueAt(ev.lx, ev.ly))
    elseif t == "mousemove" and self.dragging then
        self:setValue(self:_valueAt(ev.lx, ev.ly))
    elseif t == "mouseup" and ev.button == 1 then
        self.dragging, self.pressed = false, false
        self:releaseMouse()
    elseif t == "blur" then
        self.dragging, self.pressed = false, false
    elseif t == "wheel" and self:isFocused() then
        if ev.dy ~= 0 then
            local inc = self.step or (self.max - self.min) / 20
            self:setValue(self.value + (ev.dy > 0 and inc or -inc))
        end
        ev:preventDefault()
        ev:stopPropagation() -- the wheel turns the dial; it does not scroll the parent
    elseif t == "keydown" and ev.target == self then
        local inc = self.step or (self.max - self.min) / 20
        local key, v = ev.key, nil
        if key == "left" or key == "down" then v = self.value - inc
        elseif key == "right" or key == "up" then v = self.value + inc
        elseif key == "pagedown" then v = self.value - 5 * inc
        elseif key == "pageup" then v = self.value + 5 * inc
        elseif key == "home" then v = self.min
        elseif key == "end" then v = self.max end
        if v then self:setValue(v); ev:preventDefault() end
    end
end

-- Fills `pts` with the polyline approximating the arc `a0..a1` (radians) of radius `rr` centered at (cx, cy).
-- The buffer is reused between frames (a new table per arc per frame was most of the widget's garbage); entries
-- left over from a longer previous arc are cleared so `#pts` stays exact.
local function arcPoints(pts, cx, cy, rr, a0, a1)
    local segs = math.max(2, math.ceil(math.abs(a1 - a0) / rad(8)))
    local n = 0
    for i = 0, segs do
        local a = a0 + (a1 - a0) * i / segs
        pts[n + 1] = cx + rr * cos(a)
        pts[n + 2] = cy + rr * sin(a)
        n = n + 2
    end
    for i = #pts, n + 1, -1 do pts[i] = nil end
    return pts
end

-- Text printed in the center: `format(value)` or the value with `decimals` places.
function Dial:_text()
    if self.format then return self.format(self.value) end
    local d = self.decimals
    if not d then d = (self.step and self.step % 1 == 0) and 0 or 2 end
    return string.format("%." .. d .. "f", self.value)
end

function Dial:drawSelf(r, x, y)
    local ctx = self.ctx or self:getContext()
    local side = math.min(self.w, self.h)
    local cx, cy = x + self.w / 2, y + self.h / 2
    local tw = self:getStyle("trackWidth", 5)
    local outer = side / 2 - 1
    local arcR = outer - tw / 2
    local a0 = rad(self.startAngle)
    local frac = self:getFraction()
    local aVal = a0 + rad(self.sweep) * frac

    local bufs = self._bufs
    if not bufs then bufs = { {}, {}, {} }; self._bufs = bufs end
    r:line(arcPoints(bufs[1], cx, cy, arcR, a0, a0 + rad(self.sweep)), self:getStyle("bg"), tw)
    if frac > 0 then
        r:line(arcPoints(bufs[2], cx, cy, arcR, a0, aVal), self:getStyle("fill"), tw)
    end

    local knobR = math.max(2, arcR - tw / 2 - self:getStyle("knobGap", 3))
    r:circle(cx, cy, knobR, self:getStyle("knob"))
    local bw = self:getStyle("borderWidth", 0)
    if bw > 0 then r:circle(cx, cy, knobR, self:getStyle("borderColor"), bw) end
    if ctx and ctx.focus.focused == self then
        r:circle(cx, cy, outer + 0.5, self:getStyle("ring", self:getStyle("borderColor")), 1)
    end

    -- pointer from near the center (or the value text) to the edge of the knob
    local inner = self.showValue and knobR * 0.62 or knobR * 0.25
    local ptr = bufs[3]
    ptr[1], ptr[2] = cx + inner * cos(aVal), cy + inner * sin(aVal)
    ptr[3], ptr[4] = cx + (knobR - 2) * cos(aVal), cy + (knobR - 2) * sin(aVal)
    r:line(ptr, self:getStyle("pointer"), self:getStyle("pointerWidth", 2))

    if self.showValue then
        r:printIn(self:_text(), cx - knobR, cy - knobR, knobR * 2, knobR * 2, "center", self:getStyle("fg"),
            Style.font(self, r))
    end
end

return Dial
