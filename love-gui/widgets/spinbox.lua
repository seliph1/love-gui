-- SpinBox: numeric field with increment/decrement buttons (a single-line TextInput).
-- Props: value (min), min (0), max (100), step (1), decimals (derived from `step` if omitted).
-- "change" event with `ev.value` (only when the value changes; TextInput's text "change" is
-- not emitted here). "submit" (Enter) and `getText()` still work.
-- The typed text only becomes a value on confirmation (Enter, losing focus, arrows/buttons): it becomes a number,
-- is snapped to `step` (from `min`) and clamped to [min, max]; invalid text reverts to the current value.
-- Keyboard (focused): Up/Down add/subtract `step`; PageUp/PageDown, 10 steps; mouse wheel
-- (only with focus) likewise. The buttons repeat while pressed.
-- API: getValue, setValue(v, silent), setRange(min, max), commit().
-- Style (`spinbox`, inherits from `input`): spinWidth (width of the button column, 16), spinInset
-- (distance from the right edge, 1), button/buttonActive/arrow/borderColor (no skin) and `spinSkin`
-- (image of the two stacked buttons, at original size, centered in height).
-- With `spinSplit = true` the buttons sit one at each end (minus on the left, plus on the right),
-- with the skins `spinDecSkin`/`spinIncSkin`; the text is not reserved: use `padding` >= spinWidth + spinInset.
local prefix = (...):match("^(.*)%.[^.]+$")
local TextInput = require(prefix .. ".text_input")
local Scrollbar = require(prefix .. ".scrollbar")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local REPEAT_DELAY, REPEAT_INTERVAL = 0.4, 0.05
local STATE_EMPTY = {}
local STATE_DISABLED = { "disabled" }
local STATE_PRESSED = { "pressed" }
local STATE_HOVER = { "hover" }

---Properties of `GUI.SpinBox.new`.
---@class GUI.SpinBoxProps : GUI.TextInputProps
---@field value? number
---@field min? number                   # default 0
---@field max? number                   # default 100
---@field step? number                  # default 1
---@field decimals? integer

---Numeric field with increment buttons. `"change"` event (`ev.value`).
---@class GUI.SpinBox : GUI.TextInput
---@field new fun(props?: GUI.SpinBoxProps): GUI.SpinBox
---@field value number
---@field min number
---@field max number
---@field step number
local SpinBox = TextInput:extend()
SpinBox.styleName = "spinbox"

-- Decimal places of `step` (0.25 -> 2), at most 6.
local function decimalsOf(step)
    local frac = string.format("%.6f", step):match("%.(%d+)$") or ""
    return #frac:gsub("0+$", "")
end

-- Only digits, decimal separator and sign; the InputField filter returns true to REMOVE.
local function removeChar(c) return not c:find("^[%d%.,%-+]$") end

function SpinBox:create(props)
    local p = {}
    for k, v in pairs(props or {}) do p[k] = v end
    p.scrollbars, p.text, p.password = false, nil, nil
    local el = TextInput.create(self, p)
    el.min, el.max, el.step = el.min or 0, el.max or 100, el.step or 1
    el.decimals = el.decimals or decimalsOf(el.step)
    el._fmt = "%." .. el.decimals .. "f"
    el.field:setFilter(removeChar)
    el.field:setMaxHistory(1)
    el.field:clearHistory()
    el.value = el:_clamp(el.value or el.min)
    el:_showValue()
    return el
end

function SpinBox:canUndo() return false end
function SpinBox:canRedo() return false end

---------------------------------------------------------------------------
-- Value
---------------------------------------------------------------------------

-- Snaps `v` to `step` (from `min`) and to the limits, without floating-point noise.
function SpinBox:_clamp(v)
    if self.step > 0 then v = self.min + math.floor((v - self.min) / self.step + 0.5) * self.step end
    v = math.min(math.max(v, self.min), self.max)
    if self.decimals == 0 then return math.floor(v + (v >= 0 and 0.5 or -0.5)) end
    return tonumber(string.format(self._fmt or ("%." .. self.decimals .. "f"), v))
end

function SpinBox:_format(v)
    return string.format(self._fmt or ("%." .. self.decimals .. "f"), v)
end

function SpinBox:_showValue()
    TextInput.setText(self, self:_format(self.value), true)
end

---@return number
function SpinBox:getValue() return self.value end

---@param v number
---@param silent? boolean
function SpinBox:setValue(v, silent)
    v = self:_clamp(v)
    if v == self.value then return false end
    self.value = v
    self:_showValue()
    if not silent then self:emit("change", { value = v }) end
    return true
end

---@param min number
---@param max number
function SpinBox:setRange(min, max)
    self.min, self.max = min, math.max(min, max)
    self:setValue(self.value)
end

--- Converts the typed text into a value (or goes back to the current value if it is not a number).
---Commits the typed text as the value.
function SpinBox:commit()
    local n = tonumber((self.field:getText():gsub(",", ".")))
    if n then
        if not self:setValue(n) then self:_showValue() end
    else
        self:_showValue()
    end
end

---Adds `n` steps to the value.
---@param n number
function SpinBox:stepBy(n)
    if not self:isEnabled() then return end
    self:commit()
    self:setValue(self.value + n * self.step)
end

-- The text does not produce "change": the SpinBox's event is the value one.
function SpinBox:_notify() end

---------------------------------------------------------------------------
-- Button geometry
---------------------------------------------------------------------------

function SpinBox:_spinWidth() return self:getStyle("spinWidth", 16) end
function SpinBox:_spinInset() return self:getStyle("spinInset", 1) end

function SpinBox:_split() return self:getStyle("spinSplit", false) end

function SpinBox:_rightInset()
    if self:_split() then return 0 end
    return self:_spinWidth() + self:_spinInset()
end

-- Button direction at local (lx, ly): 1 (increase), -1 (decrease) or nil outside the buttons.
function SpinBox:_buttonAt(lx, ly)
    if self:_split() then
        local sw, inset = self:_spinWidth(), self:_spinInset()
        if lx >= inset and lx < inset + sw then return -1 end
        if lx >= self.w - sw - inset and lx < self.w - inset then return 1 end
        return nil
    end
    if lx < self.w - self:_rightInset() or lx >= self.w - self:_spinInset() then return nil end
    return ly < self.h / 2 and 1 or -1
end

---------------------------------------------------------------------------
-- Eventos
---------------------------------------------------------------------------

---@param dt number
function SpinBox:updateSelf(dt)
    TextInput.updateSelf(self, dt)
    local dir = self._held
    if not dir then return end
    self._holdTime = self._holdTime + dt
    while self._holdTime >= self._holdNext do
        self._holdTime = self._holdTime - self._holdNext
        self._holdNext = REPEAT_INTERVAL
        self:stepBy(dir)
    end
end

function SpinBox:_release()
    if not self._held then return false end
    self._held, self.pressed = nil, false
    self:releaseMouse()
    return true
end

---@param enabled boolean
function SpinBox:setEnabled(enabled)
    TextInput.setEnabled(self, enabled)
    if not self.enabled then self:_release() end
end

function SpinBox:handleEvent(ev)
    local t = ev.type
    if ev.target ~= self then return TextInput.handleEvent(self, ev) end
    if t == "mousedown" and ev.button == 1 then
        local dir = self:_buttonAt(ev.lx, ev.ly)
        if dir then
            if not self:isEnabled() then return end
            self:focus()
            self._held, self.pressed = dir, true
            self._holdTime, self._holdNext = 0, REPEAT_DELAY
            self:captureMouse()
            self:stepBy(dir)
            ev:preventDefault()
            return
        end
    elseif t == "mousemove" and self._held then
        return
    elseif t == "mouseup" and ev.button == 1 and self:_release() then
        return
    elseif t == "wheel" and self:isFocused() then
        if ev.dy ~= 0 then self:stepBy(ev.dy > 0 and 1 or -1) end
        ev:preventDefault()
        ev:stopPropagation() -- the wheel adjusts the value; it does not scroll the parent
        return
    elseif t == "keydown" then
        local key = ev.key
        if key == "up" or key == "down" then
            self:stepBy(key == "up" and 1 or -1)
            ev:preventDefault()
            return
        elseif key == "pageup" or key == "pagedown" then
            self:stepBy(key == "pageup" and 10 or -10)
            ev:preventDefault()
            return
        elseif key == "return" or key == "kpenter" then
            self:commit() -- before "submit", which then already sees the normalized text
        end
    elseif t == "blur" then
        self:_release()
        self:commit()
    end
    TextInput.handleEvent(self, ev)
end

function SpinBox:onDestroy()
    TextInput.onDestroy(self)
    self:_release()
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function buttonStates(self, dir, hoveredBtn)
    if not self:isEnabled() then return STATE_DISABLED end
    if self.pressed and self._held == dir then return STATE_PRESSED end
    if not self.pressed and hoveredBtn == dir then return STATE_HOVER end
    return STATE_EMPTY
end

function SpinBox:drawSelf(r, x, y)
    TextInput.drawSelf(self, r, x, y)
    local sw, inset = self:_spinWidth(), self:_spinInset()
    local ctx = self:getContext()
    local hoveredBtn
    if ctx and ctx.input.hovered == self and self:isEnabled() and ctx.input.mx and ctx.input.my then
        local lx, ly = self:toLocal(ctx.input.mx, ctx.input.my)
        hoveredBtn = self:_buttonAt(lx, ly)
    end

    if self:_split() then
        Style.drawIcon(self, r, "spinDecSkin", x + inset, y, sw, self.h, buttonStates(self, -1, hoveredBtn))
        Style.drawIcon(self, r, "spinIncSkin", x + self.w - sw - inset, y, sw, self.h, buttonStates(self, 1, hoveredBtn))
        return
    end

    local bx = x + self.w - sw - inset
    -- `spinPaint` (from the theme) or `spinSkin` (image): the two stacked buttons
    if Style.paint(self, r, "spinPaint", bx, y, sw, self.h) then return end

    local upStates = buttonStates(self, 1, hoveredBtn)
    local downStates = buttonStates(self, -1, hoveredBtn)
    local patchUp = Style.skin(self, "spinSkin", upStates)
    local patchDown = Style.skin(self, "spinSkin", downStates)
    if patchUp and patchDown then
        local iw, ih = patchUp.sourceWidth, patchUp.sourceHeight
        local ix = bx + math.floor((sw - iw) / 2)
        local iy = y + math.floor((self.h - ih) / 2)
        local half = math.floor(ih / 2)
        if patchUp == patchDown then
            r:ninePatch(patchUp, ix, iy, iw, ih)
        else
            if r:pushClip(ix, iy, iw, half) then
                r:ninePatch(patchUp, ix, iy, iw, ih)
            end
            r:popClip()
            if r:pushClip(ix, iy + half, iw, ih - half) then
                r:ninePatch(patchDown, ix, iy, iw, ih)
            end
            r:popClip()
        end
        return
    end

    local half = math.floor(self.h / 2)
    local arrow, bwid = self:getStyle("arrow"), self:getStyle("borderWidth", 0)
    for k = 0, 1 do
        local dir = k == 0 and 1 or -1
        local by, bh = y + k * half, k == 0 and half or self.h - half
        local active = self.pressed and self._held == dir
        local bg = active and "buttonActive" or (hoveredBtn == dir and "buttonHover" or "button")
        r:rect(bx, by, sw, bh, self:getStyle(bg))
        if bwid > 0 then r:border(bx, by, sw, bh, self:getStyle("borderColor"), bwid) end
        -- Scrollbar.drawArrow: -1 points up, 1 points down
        if arrow then Scrollbar.drawArrow(r, bx, by, sw, bh, true, -dir, arrow) end
    end
end

return SpinBox
