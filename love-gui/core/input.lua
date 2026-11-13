-- Input: translates LÖVE callbacks into GUI events.
-- Handles hit-testing, hover, press/click, mouse capture and routing of
-- the keyboard to the focused element.
local prefix = (...):match("^(.*)%.[^.]+$")
local Events = require(prefix .. ".events")
local Focus = require(prefix .. ".focus")
local base = prefix:gsub("%.core$", "")

---Translator of the LÖVE callbacks into GUI events.
---@class GUI.Input
---@field ctx GUI.Context
---@field hovered GUI.Element|nil     # element under the cursor
---@field captured GUI.Element|nil    # element that receives all the mouse input
---@field mx number|nil               # last cursor position
---@field my number|nil
---@field pressed table<integer, GUI.Element>  # button -> element it was pressed on
---@field _clicks table<integer, table>        # button -> last press (position, multi-click offset)
---@field _moveEv GUI.Event
---@field _enterEv GUI.Event
---@field _leaveEv GUI.Event
local Input = {}
Input.__index = Input

---@param ctx GUI.Context
---@return GUI.Input
function Input.new(ctx)
    return setmetatable({
        ctx = ctx,
        hovered = nil,   -- element under the cursor (nil if only the root/nothing)
        captured = nil,  -- element that receives the mouse regardless of position
        pressed = {},    -- button -> element it was pressed on
        _clicks = {},    -- button -> { x, y, offset, presses } of the last press (multi-click tracking)
        mx = nil, my = nil,
        _moveEv = Events.new("mousemove", nil, { bubbles = true }),
        _enterEv = Events.new("mouseenter", nil, { bubbles = false }),
        _leaveEv = Events.new("mouseleave", nil, { bubbles = false, always = true }),
    }, Input)
end

-- Max distance (px) between two presses for them to count as a double/triple click.
local MULTI_CLICK_RADIUS = 4

--- LÖVE's `presses` counts consecutive clicks by time only. A press far from the previous one
--- restarts the sequence at 1 (and later presses of that same run are counted from there).
---@return integer|nil presses
function Input:_pressCount(x, y, button, presses)
    local st = self._clicks[button]
    if not st then st = { offset = 0 }; self._clicks[button] = st end
    if presses then
        if presses <= 1 then
            st.offset = 0
        elseif st.x then
            local dx, dy = x - st.x, y - st.y
            if dx * dx + dy * dy > MULTI_CLICK_RADIUS * MULTI_CLICK_RADIUS then
                st.offset = presses - 1
            end
        end
        presses = math.max(1, presses - st.offset)
    end
    st.x, st.y, st.presses = x, y, presses
    return presses
end

---------------------------------------------------------------------------
-- Hit-testing
---------------------------------------------------------------------------

-- ox, oy: global origin of the parent. Top children (end of the list) have priority.
local function hit(el, px, py, ox, oy)
    if not el.visible then return nil end
    if el.workspace ~= nil and not el:isInCurrentWorkspace() then return nil end
    local ex, ey = ox + el.x, oy + el.y
    local inside = px >= ex and py >= ey and px < ex + el.w and py < ey + el.h
    if el.clipChildren then
        if not inside then return nil end
        if el.borderWidth then -- children only receive the mouse inside the border
            local l, t, w, h = el:getClipRect()
            if px < ex + l or py < ey + t or px >= ex + l + w or py >= ey + t + h then
                return el.hittable and el or nil
            end
        end
    end
    local ch = el.children
    local sx = not el._fixedChildren and (el.scrollX or 0) or 0
    local sy = not el._fixedChildren and (el.scrollY or 0) or 0
    local cx, cy = ex - sx, ey - sy
    local index = el.childIndex
    if index and not el._layoutDirty then
        local list, n = index:query(sx, sy, el.w, el.h)
        for k = n, 1, -1 do
            local r = hit(ch[list[k]], px, py, cx, cy)
            if r then return r end
        end
    else
        for i = #ch, 1, -1 do
            local r = hit(ch[i], px, py, cx, cy)
            if r then return r end
        end
    end
    if inside and el.hittable then return el end
    return nil
end

--- Topmost element in visual order under (x, y) in global coordinates, or nil.
---@param x number
---@param y number
---@return GUI.Element|nil
function Input:hitTest(x, y)
    return hit(self.ctx.root, x, y, 0, 0)
end

---------------------------------------------------------------------------
-- Estado
---------------------------------------------------------------------------

---@param el GUI.Element|nil
function Input:setHover(el)
    local old = self.hovered
    if el == old then return end
    self.hovered = el
    local x, y = self.mx, self.my
    if old and not old._destroyed then
        local ev = self._leaveEv
        ev.target, ev.currentTarget = old, nil
        ev.x, ev.y, ev.lx, ev.ly = x, y, nil, nil
        ev.stopped, ev.defaultPrevented = nil, nil
        Events.dispatch(ev)
    end
    if el then
        local ev = self._enterEv
        ev.target, ev.currentTarget = el, nil
        ev.x, ev.y, ev.lx, ev.ly = x, y, nil, nil
        ev.stopped, ev.defaultPrevented = nil, nil
        Events.dispatch(ev)
    end
end

---@param el GUI.Element
---@return boolean
function Input:capture(el)
    if not el:isShown() then return false end
    self.captured = el
    return true
end

---@param el GUI.Element
function Input:release(el)
    if el == nil or self.captured == el then self.captured = nil end
end

--- Drops references to removed, hidden or destroyed elements.
function Input:validate()
    local h = self.hovered
    if h and not h:isShown() then self:setHover(nil) end
    local c = self.captured
    if c and not c:isShown() then self.captured = nil end
    for button, el in pairs(self.pressed) do
        if not el:isShown() then self.pressed[button] = nil end
    end
    if self.ctx.dnd then self.ctx.dnd:validate() end
    self.ctx.focus:validate()
end

--- Called by Element:destroy before the element is marked as destroyed.
---@param el GUI.Element
function Input:forget(el)
    if self.hovered == el then self:setHover(nil) end
    if self.captured == el then self.captured = nil end
    for button, p in pairs(self.pressed) do
        if p == el then self.pressed[button] = nil end
    end
    if self.ctx.dnd then self.ctx.dnd:forget(el) end
    if self.ctx.focus.focused == el then self.ctx.focus:clear() end
end

--- Per frame: keeps hover correct even if the interface changed under a stationary cursor.
function Input:update()
    self:validate()
    if self.mx then self:setHover(self:hitTest(self.mx, self.my)) end
end

--- Emits "contextmenu" on `target` and, unless `preventDefault()` was called (or a listener
--- already captured the mouse), opens the nearest `contextMenu` / `getContextMenu` along the
--- target -> root path. Returns true if the event was handled or a menu opened.
---@param target GUI.Element
---@param x? number
---@param y? number
---@return boolean opened
function Input:openContextMenu(target, x, y)
    if not target or target._destroyed or not target:isEnabled() then return false end
    if not x or not y then
        if target._contextMenuPosition then
            x, y = target:_contextMenuPosition()
        else
            local gx, gy = target:getGlobalPosition()
            x = gx + math.min(16, target.w * 0.5)
            y = gy + math.min(16, target.h * 0.5)
        end
    end
    local prevCaptured = self.captured
    local ev = Events.emit("contextmenu", target, { x = x, y = y, button = 2 })
    if ev.defaultPrevented or self.captured ~= prevCaptured then return true end

    local el = target
    while el do
        if not el._destroyed and el:isEnabled() then
            local cm = el.contextMenu
            if cm == false then return false end
            local items
            if type(cm) == "function" then
                items = cm(el, x, y)
            elseif type(cm) == "table" then
                items = cm
            elseif el.getContextMenu then
                items = el:getContextMenu(x, y)
            end
            if type(items) == "table" then
                if type(items.popup) == "function" then
                    items:popup(self.ctx, x, y)
                    return true
                elseif #items > 0 then
                    local Menu = require(base .. ".widgets.menu")
                    Menu.show(self.ctx, items, x, y)
                    return true
                end
            end
        end
        el = el.parent
    end
    return false
end

---------------------------------------------------------------------------
-- Mouse
---------------------------------------------------------------------------

-- All mouse handlers return true if there was a GUI element under the cursor
-- (useful for the game to decide whether to ignore the click).

---@param x number
---@param y number
---@param dx number
---@param dy number
---@param istouch? boolean
---@return boolean consumed
function Input:mousemoved(x, y, dx, dy, istouch)
    self:validate()
    self.mx, self.my = x, y
    local h = self:hitTest(x, y)
    self:setHover(h)

    if istouch and self.pressed[1] then
        local st = self._clicks[1]
        if st and st.x and st.y then
            local mx, my = x - st.x, y - st.y
            if (mx * mx + my * my) > 36 then
                local el = self.pressed[1]
                if not el.dragging then
                    self.pressed[1] = nil
                    if self.captured == el then self.captured = nil end
                    Events.emit("mouseup", el, {
                        x = x, y = y, button = 1, istouch = true, cancelled = true
                    })
                end
            end
        end
    end

    local target = self.captured or h or self.ctx.root
    local ev = self._moveEv
    ev.target, ev.currentTarget = target, nil
    ev.x, ev.y, ev.lx, ev.ly = x, y, nil, nil
    ev.dx, ev.dy, ev.istouch = dx, dy, istouch
    ev.stopped, ev.defaultPrevented = nil, nil
    Events.dispatch(ev)
    if self.ctx.dnd and self.ctx.dnd:mousemoved(x, y, dx, dy) then
        return true
    end
    return h ~= nil
end

---@param x number
---@param y number
---@param button integer
---@param istouch? boolean
---@param presses? integer
---@return boolean consumed
function Input:mousepressed(x, y, button, istouch, presses)
    self:validate()
    presses = self:_pressCount(x, y, button, presses)
    self.mx, self.my = x, y
    local h = self:hitTest(x, y)
    self:setHover(h)
    self.pressed[button] = h
    self.ctx.focus.visible = false -- mouse focus does not show the indicator
    local prevCaptured = self.captured
    local prevFocused = self.ctx.focus.focused

    local target = self.captured or h or self.ctx.root
    local ev = Events.emit("mousedown", target, {
        x = x, y = y, button = button, istouch = istouch, presses = presses,
    })

    if not ev.defaultPrevented then
        -- Default action: focuses the nearest focusable ancestor; otherwise clears focus.
        if self.ctx.focus.focused == prevFocused then
            local f = h
            while f and not Focus.canFocus(f) do f = f.parent end
            if f then self.ctx.focus:set(f) else self.ctx.focus:clear() end
        end
        if button == 1 and prevCaptured == nil and self.ctx.dnd and not self.ctx.dnd:isActive() then
            self.ctx.dnd:prepare(h, x, y)
        elseif button == 2 and self.captured == prevCaptured then
            self:openContextMenu(target, x, y)
        end
    end
    return h ~= nil
end

---@param x number
---@param y number
---@param button integer
---@param istouch? boolean
---@param presses? integer
---@return boolean consumed
function Input:mousereleased(x, y, button, istouch, presses)
    self:validate()
    local st = self._clicks[button]
    if st and st.presses then presses = st.presses end -- same count as the matching press
    self.mx, self.my = x, y
    local h = self:hitTest(x, y)
    self:setHover(h)
    local pressedOn = self.pressed[button]
    self.pressed[button] = nil

    local target = self.captured or h or self.ctx.root
    Events.emit("mouseup", target, {
        x = x, y = y, button = button, istouch = istouch, presses = presses,
    })

    local wasDragging = false
    if button == 1 and self.ctx.dnd then
        if self.ctx.dnd:isActive() then
            wasDragging = true
            self.ctx.dnd:finish(x, y)
        else
            self.ctx.dnd.pending = nil
        end
    end

    -- Click = release over the same element it was pressed on (unless it was a drag & drop).
    if not wasDragging and h and pressedOn == h and not h._destroyed then
        Events.emit("click", h, { x = x, y = y, button = button, presses = presses })
    end
    return wasDragging or h ~= nil
end

---@param dx number
---@param dy number
---@return boolean consumed
function Input:wheelmoved(dx, dy)
    self:validate()
    local x, y = self.mx, self.my
    if not x and love and love.mouse then x, y = love.mouse.getPosition() end
    x, y = x or 0, y or 0
    local h = self:hitTest(x, y)
    local target = self.captured or h or self.ctx.root
    Events.emit("wheel", target, { x = x, y = y, dx = dx, dy = dy })
    return h ~= nil
end

---------------------------------------------------------------------------
-- Keyboard (goes to the focused element; with no focus, to the root)
---------------------------------------------------------------------------

---@return GUI.Element
function Input:keyTarget()
    return self.ctx.focus.focused or self.ctx.root
end

--- Returns true if some handler consumed the event (stopPropagation/preventDefault).
---@param key love.KeyConstant
---@param scancode? love.Scancode
---@param isrepeat? boolean
---@return boolean consumed
function Input:keypressed(key, scancode, isrepeat)
    self:validate()
    if key == "escape" and self.ctx.dnd and self.ctx.dnd:isActive() then
        self.ctx.dnd:cancel()
        return true
    end
    self.ctx.focus.visible = true -- keyboard in use: show the focus indicator
    local ev = Events.emit("keydown", self:keyTarget(), { key = key, scancode = scancode, isrepeat = isrepeat })
    if ev.stopped or ev.defaultPrevented then return true end
    -- Default action: registered shortcuts and Tab/Shift+Tab (accessibility/keyboard.lua).
    return self.ctx.keyboard:handleDefault(ev)
end

---@param key love.KeyConstant
---@param scancode? love.Scancode
---@return boolean consumed
function Input:keyreleased(key, scancode)
    self:validate()
    local ev = Events.emit("keyup", self:keyTarget(), { key = key, scancode = scancode })
    return ev.stopped or ev.defaultPrevented or false
end

---@param text string
---@return boolean consumed
function Input:textinput(text)
    self:validate()
    local ev = Events.emit("textinput", self:keyTarget(), { text = text })
    return ev.stopped or ev.defaultPrevented or false
end

---------------------------------------------------------------------------
-- OS File & Directory Drop (love.filedropped / love.directorydropped)
---------------------------------------------------------------------------

--- Handles `love.filedropped(file)`. Dispatches `"filedrop"` (bubbles) on the element under `(x, y)`
--- (or the root if none), with `ev.file`, `ev.path` (filename string) and `ev.x, ev.y`.
---@param file love.DroppedFile|table|string
---@param x? number
---@param y? number
---@return boolean consumed
function Input:filedropped(file, x, y)
    self:validate()
    if not x or not y then
        x, y = self.mx, self.my
        if not x and love and love.mouse and love.mouse.getPosition then
            x, y = love.mouse.getPosition()
        end
        x, y = x or 0, y or 0
    else
        self.mx, self.my = x, y
    end
    local h = self:hitTest(x, y)
    self:setHover(h)
    local path
    if type(file) == "string" then
        path = file
    elseif (type(file) == "table" or type(file) == "userdata") and type(file.getFilename) == "function" then
        local ok, res = pcall(file.getFilename, file)
        if ok then path = res end
    elseif type(file) == "table" then
        path = file.path or file.filename or file.name
    end
    local target = h or self.ctx.root
    local ev = Events.emit("filedrop", target, {
        x = x, y = y, file = file, path = path,
    })
    return ev.stopped or ev.defaultPrevented or h ~= nil
end

--- Handles `love.directorydropped(path)`. Dispatches `"directorydrop"` (bubbles) on the element under `(x, y)`.
---@param path string
---@param x? number
---@param y? number
---@return boolean consumed
function Input:directorydropped(path, x, y)
    self:validate()
    if not x or not y then
        x, y = self.mx, self.my
        if not x and love and love.mouse and love.mouse.getPosition then
            x, y = love.mouse.getPosition()
        end
        x, y = x or 0, y or 0
    else
        self.mx, self.my = x, y
    end
    local h = self:hitTest(x, y)
    self:setHover(h)
    local target = h or self.ctx.root
    local ev = Events.emit("directorydrop", target, {
        x = x, y = y, path = path,
    })
    return ev.stopped or ev.defaultPrevented or h ~= nil
end

return Input
