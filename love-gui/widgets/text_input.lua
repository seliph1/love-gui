-- TextInput: single-line text field on top of third-party/input.lua (InputField).
-- The InputField handles cursor, selection, history (Ctrl+Z/Y), clipboard (Ctrl+C/X/V),
-- word/line navigation and UTF-8; this widget only wires it to events, style and clipping.
--
-- Props: text, placeholder, readOnly, password, maxLength (in characters), filter(text)->text.
-- Events (do not bubble): "change" (`ev.text`, only when the text changes) and "submit" (Enter, single line).
-- API: getText, setText(text, silent), selectAll, getSelectedText, insert(text).
-- Style (`input`): bg, fg, borderColor, borderWidth, padding, fontSize, selection (selection
-- color; gets alpha 0.4), placeholder (placeholder color; default textDisabled).
-- Scrollbars: appear by themselves when the text exceeds the area (horizontal in single-line and
-- without wrapping; vertical in multiline). Prop `scrollbars = false` disables them; `scrollbarButtons`
-- (default false) turns on the arrow buttons; style `scrollbarSize` (default 12).
-- LÖVE only repeats keys with love.keyboard.setKeyRepeat(true) (see README).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Scrollbar = require(prefix .. ".scrollbar")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local InputField = require(base .. ".third-party.input")
local utf8 = require("utf8")

---Properties of `GUI.TextInput.new`.
---@class GUI.TextInputProps : GUI.ElementProps
---@field text? string
---@field placeholder? string
---@field readOnly? boolean
---@field password? boolean
---@field maxLength? integer            # in characters
---@field filter? fun(text: string): string
---@field scrollbars? boolean           # false disables the bars
---@field scrollbarButtons? boolean
---@field wrap? boolean                 # TextArea: false = no wrapping

---Text field on top of `third-party/input.lua`. `"change"` (`ev.text`) and `"submit"` events.
---@class GUI.TextInput : GUI.Widget
---@field new fun(props?: GUI.TextInputProps): GUI.TextInput
---@field field table                   # InputField (third-party/input.lua)
---@field placeholder string|nil
---@field readOnly boolean|nil
---@field password boolean|nil
---@field maxLength integer|nil
---@field multiline boolean
---@field rows integer                  # visible rows used as the preferred height
---@field hbar GUI.Scrollbar|nil
---@field vbar GUI.Scrollbar|nil
local TextInput = Widget:extend()
TextInput.styleName = "input"
TextInput.multiline = false
TextInput.rows = 1 -- visible rows used as the preferred height
TextInput.touchScroll = true
TextInput.overscrollBounce = true
TextInput.overscrollFactor = 0.20

local function getTime()
    return love and love.timer and love.timer.getTime() or 0
end

local function rubber(delta, maxStretch, factor)
    if delta == 0 then return 0 end
    local sign = delta > 0 and 1 or -1
    local d = math.abs(delta)
    local f = factor or 0.20
    local stretch = maxStretch or 80
    return sign * (stretch * (1 - 1 / (1 + (d * f) / stretch)))
end

local BLINK_PERIOD = 1.0
local selColor = { 0, 0, 0, 0.4 } -- reused on every draw

function TextInput:create(props)
    local el = Widget.create(self, props)
    local text = el.text
    el.text = nil -- the text lives in the InputField (getText/setText)
    local kind = "normal"
    if self.multiline then
        kind = el.wrap == false and "multinowrap" or "multiwrap"
    elseif el.password then
        kind = "password"
    end
    el.field = InputField(text or "", kind)
    el.field:setEditable(not el.readOnly)
    if el.maxLength then el.field:setCharacterLimit(el.maxLength) end
    if el.filter then el.field:setFilter(el.filter) end
    el.focusable = true
    if el.focusRing == nil then el.focusRing = false end -- the cursor already indicates focus
    el._lastText = el.field:getText()
    if el.scrollbars ~= false then
        local isLine = not (self.multiline or el.multiline)
        local function bar(vertical, set, line)
            local sb = Scrollbar.new({
                vertical = vertical,
                buttons = (not line and el.scrollbarButtons) and true or false,
                line = line,
            })
            sb.visible = false
            sb:on("change", function(ev) set(el.field, ev.value) end)
            el:add(sb)
            return sb
        end
        el.hbar = bar(false, el.field.setScrollX, isLine)
        el.vbar = bar(true, el.field.setScrollY, false)
    end
    return el
end

---@return boolean
function TextInput:isMultiline()
    return self.field:isMultiline()
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

---@return string
function TextInput:getText() return self.field:getText() end

---@param text string
---@param silent? boolean  # true = no "change" event
function TextInput:setText(text, silent)
    self.field:setText(text)
    self.field:setSelection(self.field:getTextLength(), self.field:getTextLength())
    self:_notify(silent)
end

---Inserts text at the cursor position (ignored if disabled or read-only).
---@param text string
function TextInput:insert(text)
    if not self:isEnabled() or self.readOnly then return end
    self.field:insert(text)
    self:_notify()
end

function TextInput:selectAll() self.field:selectAll() end
---@return string
function TextInput:getSelectedText() return self.field:getSelectedText() end

---@return number x
---@return number y
function TextInput:getScroll()
    return self.field:getScroll()
end

---@param x? number
---@param y? number
function TextInput:scrollTo(x, y)
    self:_sync()
    local maxX, maxY = self.field:getScrollLimits()
    if x then
        x = math.max(0, math.min(maxX, x))
        self.field.scrollX = x
        if self.hbar then self.hbar:setValue(x, true) end
    end
    if y then
        y = math.max(0, math.min(maxY, y))
        self.field.scrollY = y
        if self.vbar then self.vbar:setValue(y, true) end
    end
end

---@param on boolean
function TextInput:setReadOnly(on)
    self.readOnly = on and true or false
    self.field:setEditable(not self.readOnly)
end

---@param text string|nil
function TextInput:setPlaceholder(text) self.placeholder = text end

---@return boolean
function TextInput:canUndo()
    return self:isEnabled() and not self.readOnly and not self.password
        and (self.field.editHistoryIndex or 1) > 1
end

---@return boolean
function TextInput:canRedo()
    local f = self.field
    return self:isEnabled() and not self.readOnly and not self.password
        and (f.editHistoryIndex or 1) < #(f.editHistory or {})
end

function TextInput:_stepHistory(offset)
    local f = self.field
    f.editHistoryGroup = nil
    f.editHistoryIndex = f.editHistoryIndex + offset
    local state = f.editHistory[f.editHistoryIndex]
    if state then
        f.text = state.text
        f.cursorPosition = state.cursorPosition
        f.selectionStart = state.selectionStart
        f.selectionEnd = state.selectionEnd
        f.navigationTargetX = nil
    end
    f:resetBlinking()
    f:scrollToCursor()
    self:_notify()
end

---Reverts the last edit (Ctrl+Z). Returns true if it changed the state.
---@return boolean
function TextInput:undo()
    if not self:canUndo() then return false end
    self:_stepHistory(-1)
    return true
end

---Reapplies an undone edit (Ctrl+Y / Ctrl+Shift+Z). Returns true if it changed the state.
---@return boolean
function TextInput:redo()
    if not self:canRedo() then return false end
    self:_stepHistory(1)
    return true
end

---Copies the selected text to the system clipboard (ignored on password fields).
function TextInput:copy()
    if self.password then return end
    local text = self.field:getSelectedVisibleText()
    if text ~= "" and love and love.system and love.system.setClipboardText then
        love.system.setClipboardText(text)
        self.field:resetBlinking()
    end
end

---Cuts the selected text to the system clipboard (ignored if disabled, read-only or password).
function TextInput:cut()
    if not self:isEnabled() or self.readOnly or self.password then return end
    local text = self.field:getSelectedVisibleText()
    if text == "" then return end
    if love and love.system and love.system.setClipboardText then
        love.system.setClipboardText(text)
    end
    self.field:insert("")
    self:_notify()
end

---Pastes text from the system clipboard at the cursor (ignored if disabled or read-only).
function TextInput:paste()
    if not self:isEnabled() or self.readOnly then return end
    local text = love and love.system and love.system.getClipboardText and love.system.getClipboardText() or ""
    if text == "" then return end
    local filter = self.field:getFilter()
    if filter then
        text = text:gsub(utf8.charpattern, function(c)
            if filter(c) then return "" end
        end)
    end
    if text ~= "" then
        self.field:insert(text)
        self:_notify()
    end
end

---Deletes the selected text (ignored if disabled, read-only or nothing is selected).
function TextInput:deleteSelection()
    if not self:isEnabled() or self.readOnly then return end
    local a, b = self.field:getSelection()
    if a == b then return end
    self.field:insert("")
    self:_notify()
end

---Default right-click context menu items.
---@return GUI.MenuItem[]
function TextInput:getContextMenu()
    local a, b = self.field:getSelection()
    local hasSel = a < b
    local editable = self:isEnabled() and not self.readOnly
    local canCopy = hasSel and not self.password
    local clip = love and love.system and love.system.getClipboardText and love.system.getClipboardText() or ""
    return {
        { text = "Undo", shortcut = "Ctrl+Z", enabled = self:canUndo(), action = function() self:undo() end },
        { text = "Redo", shortcut = "Ctrl+Y", enabled = self:canRedo(), action = function() self:redo() end },
        { separator = true },
        { text = "Cut", shortcut = "Ctrl+X", enabled = editable and canCopy, action = function() self:cut() end },
        { text = "Copy", shortcut = "Ctrl+C", enabled = canCopy, action = function() self:copy() end },
        { text = "Paste", shortcut = "Ctrl+V", enabled = editable and clip ~= "", action = function() self:paste() end },
        { text = "Delete", shortcut = "Del", enabled = editable and hasSel, action = function() self:deleteSelection() end },
        { separator = true },
        { text = "Select All", shortcut = "Ctrl+A", enabled = self.field:getTextLength() > 0, action = function() self:selectAll() end },
    }
end

function TextInput:_contextMenuPosition()
    local font, ox, oy = self:_sync()
    local gx, gy = self:getGlobalPosition()
    if font and ox and oy then
        local kx, ky, kh = self.field:getCursorLayout()
        return gx + ox + kx, gy + oy + ky + kh
    end
    return gx + 8, gy + self.h
end

-- Fires "change" if the text changed since the last notification.
function TextInput:_notify(silent)
    local text = self.field:getText()
    if text == self._lastText then return end
    self._lastText = text
    if not silent then self:emit("change", { text = text }) end
end

---------------------------------------------------------------------------
-- Geometria
---------------------------------------------------------------------------

function TextInput:_padding()
    return self:getStyle("padding", 6)
end

-- Width (px) reserved to the right of the editing area by derived widgets (e.g. SpinBox).
function TextInput:_rightInset() return 0 end

-- Width (px) reserved to the left of the editing area by derived widgets (e.g. CodeEditor).
function TextInput:_leftInset() return 0 end

-- Syncs the InputField's font and editing area with the current style and size.
-- Returns the font, the content offset (ox, oy) and its width/height.
function TextInput:_sync()
    local font = self:getFont()
    if not font then return nil end
    local pad = self:_padding()
    local field = self.field
    field:setFont(font)
    local left = self:_leftInset()
    local baseCw = math.max(self.w - 2 * pad - left - self:_rightInset(), 0)
    local baseCh = math.max(self.h - 2 * pad, 0)
    local oy = pad
    local multi = self:isMultiline()
    if not multi then
        oy = (self.h - font:getHeight()) / 2
        baseCh = font:getHeight()
    end
    local cw, ch = baseCw, baseCh
    local hbar, vbar = self.hbar, self.vbar
    if not (hbar and vbar) then
        field:setDimensions(cw, ch)
        return font, pad + left, oy, cw, ch
    end

    -- Decides which bars are needed (converges in up to 3 steps). The vertical one takes width
    -- from the content and the horizontal one takes height (in single-line it overlaps). Starts from the state
    -- of the previous frame: changing the width forces redoing the line wrapping of the whole text,
    -- so always restarting without bars cost two wraps per frame. A vertical bar
    -- that stops being needed at the narrow width is not needed at the wide one either (fewer lines).
    local size = self:getStyle("scrollbarSize", 12)
    local bw = Style.inset(self)
    local cut = math.max(size + bw - pad, 0) + 2
    local wraps = field.type == "multiwrap"
    local showV, showH = self._showV or false, self._showH or false
    local tw, th = 0, 0
    for _ = 1, 3 do
        cw = baseCw - (showV and cut or 0)
        ch = baseCh - (showH and multi and cut or 0)
        field:setDimensions(math.max(cw, 0), math.max(ch, 0))
        tw, th = field:getTextDimensions()
        local v = multi and th > ch
        local h = not wraps and tw > cw
        if v == showV and h == showH then break end
        showV, showH = v, h
    end
    self._showV, self._showH = showV, showH
    cw, ch = math.max(cw, 0), math.max(ch, 0)

    local w, h = self.w, self.h
    vbar.visible, hbar.visible = showV, showH
    if showV then
        -- inside the frame: the bars do not cover the field's border
        vbar:_setBounds(w - size - bw, bw, size, math.max(0, h - 2 * bw - (showH and multi and size or 0)))
        vbar.step = font:getHeight() * 3
        vbar:setRange(th, ch)
        vbar:setValue(field:getScrollY(), true)
    end
    if showH then
        local lineMode = hbar.line
        local hSize = lineMode and self:getStyle("scrollbarLineHeight", 2) or size
        local hX = lineMode and (pad + left) or bw
        local hY = lineMode and (h - hSize - bw) or (h - size - bw)
        local hW = lineMode and math.max(0, cw) or math.max(0, w - 2 * bw - (showV and size or 0))
        hbar:_setBounds(hX, hY, hW, hSize)
        hbar.step = font:getHeight() * 2
        hbar:setRange(tw, cw)
        hbar:setValue(field:getScrollX(), true)
    end
    return font, pad + left, oy, cw, ch
end

---@return number w
---@return number h
function TextInput:measureSelf()
    local pad = self:_padding()
    local _, h = self:measureText("Mg")
    return 0, h * self.rows + 2 * pad
end

function TextInput:layoutSelf()
    self:_sync()
end

---------------------------------------------------------------------------
-- Eventos
---------------------------------------------------------------------------

---@param enabled boolean
function TextInput:setEnabled(enabled)
    Widget.setEnabled(self, enabled)
    if not self.enabled then
        self._touch = nil
        self.field:releaseMouse()
        self:releaseMouse()
    end
end

---@param dt number
function TextInput:updateSelf(dt)
    self.field:update(dt)

    if (self._scrollVelocityX and math.abs(self._scrollVelocityX) > 5)
        or (self._scrollVelocityY and math.abs(self._scrollVelocityY) > 5)
        or self._isBouncing then
        if not self._touch then
            local maxX, maxY = self.field:getScrollLimits()
            local k_spring = 320
            local c_damping = 36
            local friction = 0.95
            local stillMoving = false

            -- Vertical spring/inertia
            local sy = self.field.scrollY or 0
            local vy = self._scrollVelocityY or 0
            if sy < 0 then
                vy = vy * math.pow(0.80, dt * 60)
                local force = -k_spring * sy - c_damping * vy
                vy = vy + force * dt
                local nsy = sy + vy * dt
                if nsy >= 0 or (math.abs(nsy) < 0.5 and math.abs(vy) < 15) then
                    sy, vy = 0, 0
                else
                    sy = nsy
                    stillMoving = true
                end
            elseif sy > maxY then
                vy = vy * math.pow(0.80, dt * 60)
                local force = -k_spring * (sy - maxY) - c_damping * vy
                vy = vy + force * dt
                local nsy = sy + vy * dt
                if nsy <= maxY or (math.abs(nsy - maxY) < 0.5 and math.abs(vy) < 15) then
                    sy, vy = maxY, 0
                else
                    sy = nsy
                    stillMoving = true
                end
            else
                if math.abs(vy) > 5 then
                    vy = vy * math.pow(friction, dt * 60)
                    sy = sy + vy * dt
                    stillMoving = true
                else
                    vy = 0
                end
            end
            self.field.scrollY = sy
            self._scrollVelocityY = vy
            if self.vbar then self.vbar:setValue(math.max(0, math.min(maxY, sy)), true) end

            -- Horizontal spring/inertia
            local sx = self.field.scrollX or 0
            local vx = self._scrollVelocityX or 0
            if sx < 0 then
                vx = vx * math.pow(0.80, dt * 60)
                local force = -k_spring * sx - c_damping * vx
                vx = vx + force * dt
                local nsx = sx + vx * dt
                if nsx >= 0 or (math.abs(nsx) < 0.5 and math.abs(vx) < 15) then
                    sx, vx = 0, 0
                else
                    sx = nsx
                    stillMoving = true
                end
            elseif sx > maxX then
                vx = vx * math.pow(0.80, dt * 60)
                local force = -k_spring * (sx - maxX) - c_damping * vx
                vx = vx + force * dt
                local nsx = sx + vx * dt
                if nsx <= maxX or (math.abs(nsx - maxX) < 0.5 and math.abs(vx) < 15) then
                    sx, vx = maxX, 0
                else
                    sx = nsx
                    stillMoving = true
                end
            else
                if math.abs(vx) > 5 then
                    vx = vx * math.pow(friction, dt * 60)
                    sx = sx + vx * dt
                    stillMoving = true
                else
                    vx = 0
                end
            end
            self.field.scrollX = sx
            self._scrollVelocityX = vx
            if self.hbar then self.hbar:setValue(math.max(0, math.min(maxX, sx)), true) end

            self._isBouncing = stillMoving
        end
    end
end

function TextInput:handleEvent(ev)
    local t, field = ev.type, self.field
    if ev.target ~= self and (t == "mousedown" or t == "mousemove" or t == "mouseup" or t == "wheel"
        or t == "touchpressed" or t == "touchmoved" or t == "touchreleased") then
        return -- scrollbar events (they handle their own)
    end
    if t == "mousedown" and ev.button == 1 and not ev.istouch then
        local _, ox, oy = self:_sync()
        self:captureMouse()
        if ox then field:mousepressed(ev.lx - ox, ev.ly - oy, 1, ev.presses) end
    elseif t == "mousedown" and ev.button == 2 and not ev.istouch then
        local _, ox, oy = self:_sync()
        if ox then
            local info = field:getInfoAtCoords(ev.lx - ox, ev.ly - oy)
            local a, b = field:getSelection()
            if info.cursorPosition < a or info.cursorPosition > b then
                field:setCursor(info.cursorPosition)
            end
        end
    elseif t == "mousemove" and field:isBusy() and not ev.istouch then
        local _, ox, oy = self:_sync()
        if ox then field:mousemoved(ev.lx - ox, ev.ly - oy) end
    elseif t == "mouseup" and ev.button == 1 and not ev.istouch then
        local _, ox, oy = self:_sync()
        if ox then field:mousereleased(ev.lx - ox, ev.ly - oy, 1) end
        self:releaseMouse()
    elseif t == "touchpressed" then
        if self.touchScroll ~= false then
            self:_sync()
            local maxX, maxY = field:getScrollLimits()
            local canScrollX = maxX > 0
            local canScrollY = self:isMultiline() and maxY > 0
            self._scrollVelocityX = 0
            self._scrollVelocityY = 0
            self._isBouncing = false
            local now = getTime()
            self._touch = {
                id = ev.id,
                startX = ev.x,
                startY = ev.y,
                startLx = ev.lx,
                startLy = ev.ly,
                startScrollX = field.scrollX or 0,
                startScrollY = field.scrollY or 0,
                samples = { { x = ev.x, y = ev.y, time = now } },
                scrolling = false,
                canScrollX = canScrollX,
                canScrollY = canScrollY,
            }
        end
    elseif t == "touchmoved" and self._touch and self._touch.id == ev.id then
        local ts = self._touch
        local dx = ev.x - ts.startX
        local dy = ev.y - ts.startY
        local absDx = math.abs(dx)
        local absDy = math.abs(dy)

        if not ts.scrolling then
            if absDx > 6 or absDy > 6 then
                local wantX = absDx > absDy
                local canScroll = (wantX and ts.canScrollX) or (not wantX and ts.canScrollY) or (ts.canScrollX and ts.canScrollY)
                if canScroll then
                    ts.scrolling = true
                else
                    -- Cannot scroll in the movement direction; release touch to allow bubbling to parent Container
                    self._touch = nil
                    return
                end
            end
        end

        if ts.scrolling then
            local now = getTime()
            ts.samples[#ts.samples + 1] = { x = ev.x, y = ev.y, time = now }
            while #ts.samples > 1 and (now - ts.samples[1].time) > 0.15 do
                table.remove(ts.samples, 1)
            end

            local maxX, maxY = field:getScrollLimits()
            local bounce = self.overscrollBounce ~= false
            local factor = self.overscrollFactor or 0.20

            if ts.canScrollX then
                local targetX = ts.startScrollX - dx
                if bounce then
                    if targetX < 0 then
                        targetX = -rubber(-targetX, 80, factor)
                    elseif targetX > maxX then
                        targetX = maxX + rubber(targetX - maxX, 80, factor)
                    end
                else
                    targetX = math.max(0, math.min(maxX, targetX))
                end
                field.scrollX = targetX
                if self.hbar then self.hbar:setValue(math.max(0, math.min(maxX, targetX)), true) end
            end

            if ts.canScrollY then
                local targetY = ts.startScrollY - dy
                if bounce then
                    if targetY < 0 then
                        targetY = -rubber(-targetY, 80, factor)
                    elseif targetY > maxY then
                        targetY = maxY + rubber(targetY - maxY, 80, factor)
                    end
                else
                    targetY = math.max(0, math.min(maxY, targetY))
                end
                field.scrollY = targetY
                if self.vbar then self.vbar:setValue(math.max(0, math.min(maxY, targetY)), true) end
            end

            ev:stopPropagation()
        end
    elseif t == "touchreleased" and self._touch and self._touch.id == ev.id then
        local ts = self._touch
        self._touch = nil
        if ts.scrolling then
            local samples = ts.samples
            local vx, vy = 0, 0
            if #samples >= 2 then
                local first = samples[1]
                local last = samples[#samples]
                local dt = last.time - first.time
                if dt > 0.005 and dt < 0.3 then
                    if ts.canScrollX then vx = -(last.x - first.x) / dt end
                    if ts.canScrollY then vy = -(last.y - first.y) / dt end
                end
            end
            local maxX, maxY = field:getScrollLimits()
            local maxV = 2400
            local sx = field.scrollX or 0
            local sy = field.scrollY or 0
            if not ts.canScrollX or (sx < 0 and vx < 0) or (sx > maxX and vx > 0) then
                vx = 0
            else
                vx = math.max(-maxV, math.min(maxV, vx))
            end
            if not ts.canScrollY or (sy < 0 and vy < 0) or (sy > maxY and vy > 0) then
                vy = 0
            else
                vy = math.max(-maxV, math.min(maxV, vy))
            end
            self._scrollVelocityX = vx
            self._scrollVelocityY = vy
            self._isBouncing = true
            ev:stopPropagation()
        else
            -- Tap: focus and place cursor
            self:focus()
            local _, ox, oy = self:_sync()
            if ox then
                local now = getTime()
                local pressCount = 1
                if self._lastTapTime and (now - self._lastTapTime) < 0.35 then
                    local tdx = ts.startLx - (self._lastTapLx or 0)
                    local tdy = ts.startLy - (self._lastTapLy or 0)
                    if (tdx * tdx + tdy * tdy) < 200 then
                        pressCount = ((self._lastTapCount or 1) % 3) + 1
                    end
                end
                self._lastTapTime = now
                self._lastTapCount = pressCount
                self._lastTapLx = ts.startLx
                self._lastTapLy = ts.startLy

                field:mousepressed(ts.startLx - ox, ts.startLy - oy, 1, pressCount)
                field:mousereleased(ts.startLx - ox, ts.startLy - oy, 1)
            end
            ev:stopPropagation()
        end
    elseif t == "wheel" then
        -- scrolled: the event belongs to the field (without this the parent Container would scroll too); at the limit, it goes up
        if field:wheelmoved(ev.dx, ev.dy) then ev:preventDefault(); ev:stopPropagation() end
    elseif t == "keydown" and ev.target == self then
        self:_sync()
        local handled = field:keypressed(ev.key, ev.isrepeat)
        if not self:isMultiline() and not ev.isrepeat and (ev.key == "return" or ev.key == "kpenter") then
            self:emit("submit", { text = field:getText() })
            handled = true
        end
        if handled then ev:preventDefault() end
        self:_notify()
    elseif t == "textinput" and ev.target == self then
        self:_sync()
        field:textinput(ev.text)
        ev:preventDefault()
        self:_notify()
    elseif t == "focus" then
        self:_setSystemTextInput(true)
    elseif t == "blur" then
        self._touch = nil
        field:releaseMouse()
        self:_setSystemTextInput(false)
    end
end

-- LÖVE only delivers love.textinput when text input is enabled (on mobile devices,
-- this also opens the virtual keyboard): turns on when gaining focus and off when losing it. The field's
-- rectangle tells the OS where to place the IME candidate window.
function TextInput:_setSystemTextInput(on)
    local kb = love and love.keyboard
    if not (kb and kb.setTextInput) then return end
    if on then
        local gx, gy = self:getGlobalPosition()
        kb.setTextInput(true, gx, gy, self.w, self.h)
    else
        kb.setTextInput(false)
    end
end

function TextInput:onDestroy()
    if self:getContext() and self:getContext().focus.focused == self then
        self:_setSystemTextInput(false)
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local LONG_LINE = 256 -- bytes; shorter lines are printed whole

-- On long lines, printing the whole line generates the vertices of all glyphs every frame
-- even if only a strip fits in the field. Returns the span that intersects [0, cw] and its x.
-- The span's position is measured over the prefix (no kerning between the prefix and the span, which
-- may shift the start by a fraction of a pixel). `lx` is the line's x relative to the field.
-- Last byte of the character containing byte `i` (cutting at bytes would break UTF-8).
local function charEnd(line, i)
    local nextByte = utf8.offset(line, 2, utf8.offset(line, 0, i))
    return nextByte and nextByte - 1 or #line
end

local function visibleSlice(font, line, lx, cw)
    local n = #line
    if n <= LONG_LINE then return line, lx end
    if lx >= cw then return "", lx end
    -- average width per byte, from a sample of the beginning, to estimate where the visible strip starts
    local sample = charEnd(line, 128)
    local avg = math.max(font:getWidth(line:sub(1, sample)) / sample, 0.5)
    local first = 1
    if lx < 0 then
        first = math.max(1, math.floor(-lx / avg) - 32)
        first = utf8.offset(line, 0, first) -- start of the character containing the byte
        -- steps back while the prefix already goes past the start of the visible area
        while first > 1 and font:getWidth(line:sub(1, first - 1)) > -lx do
            first = utf8.offset(line, 0, math.max(first - 32, 1))
        end
    end
    local px = lx + (first > 1 and font:getWidth(line:sub(1, first - 1)) or 0)
    local want = cw - px
    local count = math.ceil(want / avg) + 64
    local last
    repeat
        last = charEnd(line, math.min(n, first + count))
        if last >= n or font:getWidth(line:sub(first, last)) >= want then break end
        count = count * 2
    until false
    return line:sub(first, last), px
end

-- Drawing hooks for derived widgets. Global coordinates of the editing area (cx, cy, cw, ch).
-- `_drawUnder` runs inside the clipping, before the selection; `_drawOver`, after the clipping, with the
-- widget's rectangle; `_drawLine` prints a visible line (`lx`/`ly` relative to the editing area).
function TextInput:_drawUnder(r, font, cx, cy, cw, ch) end
function TextInput:_drawOver(r, font, x, y, cy, ch) end

function TextInput:_drawLine(r, font, index, line, lx, ly, cx, cy, cw, fg)
    local part, px = visibleSlice(font, line, lx, cw)
    if part ~= "" then r:print(part, cx + px, cy + ly, fg, font) end
end

function TextInput:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local font, ox, oy, cw, ch = self:_sync()
    if not (font and ox and oy and cw and ch) or cw <= 0 or ch <= 0 then return end
    local field = self.field
    local focusNode = self:getContext().focus.focused
    local focused = focusNode == self
    local activeSelection = focused or (focusNode ~= nil and focusNode._prevFocus == self)
    local fg = self:getStyle("fg")

    local cx, cy = x + ox, y + oy
    local visible = r:pushClip(cx, cy, cw, ch)
    if visible then
        self:_drawUnder(r, font, cx, cy, cw, ch)
        if activeSelection and self:isEnabled() then
            local sel = self:getStyle("selection") or self:getStyle("fg")
            selColor[1], selColor[2], selColor[3] = sel[1], sel[2], sel[3]
            for _, sx, sy, sw, sh in field:eachSelectionOptimized() do
                r:rect(cx + sx, cy + sy, sw, sh, selColor)
            end
        end

        if field:getTextLength() == 0 then
            local ph = self.placeholder
            if ph and ph ~= "" then
                r:print(ph, cx, cy, self:getStyle("placeholder") or self:getStyle("fg"), font)
            end
        else
            for i, line, lx, ly in field:eachVisibleLine() do
                self:_drawLine(r, font, i, line, lx, ly, cx, cy, cw, fg)
            end
        end

        if focused and self:isEnabled() and not self.readOnly
            and field:getBlinkPhase() % BLINK_PERIOD < BLINK_PERIOD / 2 then
            local kx, ky, kh = field:getCursorLayout()
            r:rect(cx + kx, cy + ky, 1, kh, fg)
        end
    end
    r:popClip()
    self:_drawOver(r, font, x, y, cy, ch)
end

return TextInput
