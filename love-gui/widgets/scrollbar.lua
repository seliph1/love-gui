-- Scrollbar: scroll bar (track + thumb), vertical by default.
-- Props: vertical (true), total (content size), page (visible size),
--        value (offset, 0..total-page), step (wheel step, 20).
-- "change" event with `ev.value` when the user (or setValue without `silent`) changes the value.
-- Thumb dragging with mouse capture; clicking the track scrolls one page; mouse wheel.
-- Arrow buttons at the ends: prop `buttons` (true by default; false hides them). Holding the button repeats.
-- Only makes sense when total > page (`isScrollable()`); the owner usually hides it otherwise.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Style = require(prefix:gsub("%.widgets$", "") .. ".render.style")

local REPEAT_DELAY, REPEAT_INTERVAL = 0.4, 0.05

---Properties of `GUI.Scrollbar.new`.
---@class GUI.ScrollbarProps : GUI.ElementProps
---@field vertical? boolean            # default true
---@field total? number                # content size
---@field page? number                 # visible size
---@field value? number                # deslocamento (0..total-page)
---@field step? number                 # wheel/button step (default 20)
---@field buttons? boolean             # arrow buttons (default true)
---@field line? boolean                # minimal line indicator mode (no buttons, tracks, or thumb skins; non-interactive)

---Scroll bar. `"change"` event (`ev.value`).
---@class GUI.Scrollbar : GUI.Widget
---@field new fun(props?: GUI.ScrollbarProps): GUI.Scrollbar
---@field vertical boolean
---@field total number
---@field page number
---@field value number
---@field step number
---@field buttons boolean
---@field line? boolean
local Scrollbar = Widget:extend()
Scrollbar.styleName = "scrollbar"

function Scrollbar:create(props)
    local el = Widget.create(self, props)
    if el.vertical == nil then el.vertical = true end
    el.total, el.page = el.total or 0, el.page or 0
    el.step = el.step or 20
    if el.line then
        el.buttons = false
        el.hittable = false
    elseif el.buttons == nil then
        el.buttons = true
    end
    el.value = 0
    el:setValue(props and props.value or 0, true)
    return el
end

---@return number
function Scrollbar:getMax()
    return math.max(0, self.total - self.page)
end

---@return boolean
function Scrollbar:isScrollable()
    return self.total > self.page and self.page > 0
end

---@param total number  # content size
---@param page number   # visible size
function Scrollbar:setRange(total, page)
    self.total, self.page = total, page
    self:setValue(self.value, true)
end

---@param v number
---@param silent? boolean
---@return boolean changed
function Scrollbar:setValue(v, silent)
    v = math.min(math.max(v, 0), self:getMax())
    if v == self.value then return false end
    self.value = v
    if not silent then self:emit("change", { value = v }) end
    return true
end

-- Main axis: bar length and relevant local coordinate.
function Scrollbar:_length()
    return self.vertical and self.h or self.w
end

-- Size (along the axis) of each arrow button; 0 if `buttons` is false or there is no room.
function Scrollbar:_buttonSize()
    if not self.buttons then return 0 end
    local thick = self.vertical and self.w or self.h
    return math.min(thick, math.floor(self:_length() / 3))
end

-- Position and length of the thumb, in local px along the axis (inside the track).
function Scrollbar:_thumb()
    local b = self:_buttonSize()
    local len = self:_length() - 2 * b
    local max = self:getMax()
    if max <= 0 or self.total <= 0 then return b, len end
    local tl = math.max(self:getStyle("minThumb", 16), len * self.page / self.total)
    tl = math.min(tl, len)
    return b + (len - tl) * (self.value / max), tl
end

-- Step of a button: -1 (start) or 1 (end).
function Scrollbar:_stepButton(dir)
    self:setValue(self.value + dir * self.step)
end

---@param dt number
function Scrollbar:updateSelf(dt)
    local dir = self._held
    if not dir then return end
    self._holdTime = self._holdTime + dt
    while self._holdTime >= self._holdNext do
        self._holdTime = self._holdTime - self._holdNext
        self._holdNext = REPEAT_INTERVAL
        self:_stepButton(dir)
    end
end

function Scrollbar:_release()
    self.dragging, self.pressed, self._held, self._touchId = false, false, nil, nil
end

function Scrollbar:handleEvent(ev)
    if self.line or not self.hittable then return end
    local t = ev.type
    local pos = self.vertical and ev.ly or ev.lx
    if t == "mousedown" and ev.button == 1 then
        local b = self:_buttonSize()
        local tp, tl = self:_thumb()
        if b > 0 and (pos < b or pos >= self:_length() - b) then
            local dir = pos < b and -1 or 1
            self.pressed, self._held = true, dir
            self._holdTime, self._holdNext = 0, REPEAT_DELAY
            self:captureMouse()
            self:_stepButton(dir)
        elseif pos >= tp and pos < tp + tl then
            self.dragging, self.pressed = true, true
            self._grab = pos - tp
            self:captureMouse()
        else
            local dir = pos < tp and -1 or 1 -- track: one page toward the side of the click
            self:setValue(self.value + dir * math.max(self.page - self.step, self.step))
        end
        ev:stopPropagation()
    elseif t == "mousemove" and self.dragging then
        local _, tl = self:_thumb()
        local b = self:_buttonSize()
        local span = self:_length() - 2 * b - tl
        if span > 0 then
            self:setValue((pos - self._grab - b) / span * self:getMax())
        end
    elseif t == "mouseup" and ev.button == 1 then
        self:_release()
        self:releaseMouse()
    elseif t == "touchpressed" then
        local b = self:_buttonSize()
        local tp, tl = self:_thumb()
        self._touchId = ev.id
        if b > 0 and (pos < b or pos >= self:_length() - b) then
            local dir = pos < b and -1 or 1
            self.pressed, self._held = true, dir
            self._holdTime, self._holdNext = 0, REPEAT_DELAY
            self:_stepButton(dir)
        elseif pos >= tp and pos < tp + tl then
            self.dragging, self.pressed = true, true
            self._grab = pos - tp
        else
            local dir = pos < tp and -1 or 1
            self:setValue(self.value + dir * math.max(self.page - self.step, self.step))
            local _, ntl = self:_thumb()
            self.dragging, self.pressed = true, true
            self._grab = ntl / 2
        end
        ev:stopPropagation()
    elseif t == "touchmoved" and self._touchId == ev.id then
        if self.dragging then
            local _, tl = self:_thumb()
            local b = self:_buttonSize()
            local span = self:_length() - 2 * b - tl
            if span > 0 then
                self:setValue((pos - self._grab - b) / span * self:getMax())
            end
        end
        ev:stopPropagation()
    elseif t == "touchreleased" and self._touchId == ev.id then
        self._touchId = nil
        self:_release()
        ev:stopPropagation()
    elseif t == "wheel" and self:isScrollable() then
        self:setValue(self.value - ev.dy * self.step)
        ev:stopPropagation()
    elseif t == "blur" then
        self:_release()
    end
end

-- Arrow made of rectangles (the renderer has no polygons): `dir` = -1 (start) or 1 (end).
local function drawArrow(r, x, y, w, h, vertical, dir, color)
    local size = math.max(2, math.floor(math.min(w, h) / 4))
    local cx, cy = x + w / 2, y + h / 2
    for i = 0, size - 1 do
        local n = (size - 1 - i) -- 0 at the tip
        local len = 2 * (dir < 0 and i or n) + 1
        local off = (i - (size - 1) / 2)
        if vertical then
            r:rect(math.floor(cx - len / 2), math.floor(cy + off), len, 1, color)
        else
            r:rect(math.floor(cx + off), math.floor(cy - len / 2), 1, len, color)
        end
    end
end

-- Skins per orientation (style `parts`, see docs/themes.md): `track`, `thumb`, `dec` and `inc`,
-- each the name of a theme skin. Without `parts`, the bar is drawn with colors.
function Scrollbar:_parts()
    local parts = self:getStyle("parts")
    return parts and parts[self.vertical and "vertical" or "horizontal"]
end

-- Skin `part` stretched to (x, y, w, h); false if the theme does not define it.
local function drawPart(self, r, parts, part, x, y, w, h)
    -- theme painter (`trackPaint`, `decPaint`, `incPaint`, `thumbPaint`) beats the skin
    if Style.paint(self, r, part .. "Paint", x, y, w, h) then return true end
    local name = parts and parts[part]
    local theme = self:getContext().theme
    local patch = name and theme:getSkin(name)
    if not patch then return false end
    r:ninePatch(patch, x, y, w, h)
    return true
end

Scrollbar.drawArrow = drawArrow -- reused by other widgets (e.g. SpinBox)

function Scrollbar:drawSelf(r, x, y)
    if self.line then
        if not self:isScrollable() then return end
        local tp, tl = self:_thumb()
        local color = self:getStyle("scrollbarLineColor")
            or (self.parent and self.parent:getStyle("scrollbarLineColor"))
            or self:getStyle("accent")
            or self:getStyle("fg")
        local radius = self:getStyle("radius", 0)
        if self.vertical then
            r:rect(x, y + tp, self.w, tl, color, radius)
        else
            r:rect(x + tp, y, tl, self.h, color, radius)
        end
        return
    end
    local radius = self:getStyle("radius", 0)
    local parts = self:_parts()
    if not drawPart(self, r, parts, "track", x, y, self.w, self.h) then
        r:rect(x, y, self.w, self.h, self:getStyle("bg"), radius)
    end
    local scrollable = self:isScrollable()
    local b = self:_buttonSize()
    local arrow = self:getStyle("arrow")
    if b > 0 then
        local len = self:_length()
        for k = 0, 1 do
            local dir = k == 0 and -1 or 1
            local at = k == 0 and 0 or len - b
            local bx, by, bw, bh = x, y, self.w, self.h
            if self.vertical then by, bh = y + at, b else bx, bw = x + at, b end
            if not drawPart(self, r, parts, k == 0 and "dec" or "inc", bx, by, bw, bh) then
                local active = scrollable and self.pressed and self._held == dir
                r:rect(bx, by, bw, bh, self:getStyle(active and "buttonActive" or "button"), radius)
                local bwid = self:getStyle("borderWidth", 0)
                if bwid > 0 then r:border(bx, by, bw, bh, self:getStyle("borderColor"), bwid, radius) end
                if scrollable and arrow then drawArrow(r, bx, by, bw, bh, self.vertical, dir, arrow) end
            end
        end
    end
    if not scrollable then return end
    local tp, tl = self:_thumb()
    local inset = (parts or self:getStyle("thumbPaint")) and 0 or 1
    local tx, ty, tw, th
    if self.vertical then
        tx, ty, tw, th = x + inset, y + tp, self.w - 2 * inset, tl
    else
        tx, ty, tw, th = x + tp, y + inset, tl, self.h - 2 * inset
    end
    if drawPart(self, r, parts, "thumb", tx, ty, tw, th) then return end
    r:rect(tx, ty, tw, th, self:getStyle("thumb"), radius)
    local bw = self:getStyle("borderWidth", 0)
    if bw > 0 then r:border(tx, ty, tw, th, self:getStyle("borderColor"), bw, radius) end
end

return Scrollbar
