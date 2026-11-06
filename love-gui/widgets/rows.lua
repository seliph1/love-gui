-- RowView: base of scrollable, virtualized row widgets (List, Tree, Table).
--
-- All rows have the same height (`rowHeight`, or style `rowHeight`, or font height + 4),
-- so only the visible rows are drawn/queried: cost per frame proportional to what
-- fits on screen, not to the total. Scrolling uses a child vertical Scrollbar (hidden if everything fits).
-- Horizontal scrolling: if `getContentFullWidth()` (hook; nil by default) exceeds the visible width,
-- a horizontal Scrollbar appears (`hscrollbar`, `scrollX`). `hscroll = false` disables it.
--
-- Selection by *key* (`rowKey(i)`), to survive reordering/expansion: by default the key is the
-- index; Tree and Table use the node/row itself. Props: `multiple` (multiple selection: Ctrl toggles,
-- Shift selects a range, Ctrl+A everything), `reorderable` (drag rows to reorder), `draggableRows`
-- (drag rows as payloads to other widgets).
-- Events: "change" (selection changed; `ev.index`, `ev.indices`), "activate" (double click or Enter;
-- `ev.index`) and "rowmove" (`ev.from`, `ev.to`, `ev.index`).
--
-- Subclass hooks: rowCount(), drawRow(r, i, x, y, w, h, fg), and optionally rowKey(i),
-- rowIndex(key), rowEnabled(i), headerHeight(), drawHeader(r, x, y, w, h), onHeaderClick(lx, ev),
-- onRowMouseDown(i, ev) (return true to handle the click without selecting), onKey(ev, i),
-- rowDragData(i), moveRow(from, to).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Scrollbar = require(prefix .. ".scrollbar")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local DEFAULT_ACCENT = { 0.25, 0.46, 0.85, 1 }

---Properties of List/Tree/Table.
---@class GUI.RowViewProps : GUI.ElementProps
---@field multiple? boolean            # multiple selection (Ctrl toggles, Shift range)
---@field rowHeight? number
---@field hscroll? boolean             # false = no horizontal scrolling
---@field reorderable? boolean         # allows dragging rows to reorder them within the widget
---@field draggableRows? boolean       # allows dragging rows out of the widget

---Base of scrollable, virtualized row widgets. `"change"`, `"activate"` and `"rowmove"` events.
---@class GUI.RowView : GUI.Widget
---@field new fun(props?: GUI.RowViewProps): GUI.RowView
---@field multiple boolean
---@field rowHeight number|nil
---@field reorderable boolean|nil
---@field draggableRows boolean|nil
---@field scroll number                # deslocamento vertical (px)
---@field scrollX number               # deslocamento horizontal (px)
---@field scrollbar GUI.Scrollbar
---@field hscrollbar GUI.Scrollbar
---@field onHeaderClick? fun(self: GUI.RowView, lx: number, ev: GUI.Event)
---@field onRowMouseDown? fun(self: GUI.RowView, i: integer, ev: GUI.Event): boolean?
---@field onKey? fun(self: GUI.RowView, ev: GUI.Event, i: integer|nil): boolean?
---@field moveRow? fun(self: GUI.RowView, from: integer, to: integer): boolean
local RowView = Widget:extend()
RowView.styleName = "list"
RowView._fixedChildren = true

--- Modifier keys; replaceable in tests.
---@param ... string  # LÖVE key names
---@return boolean
function RowView.isDown(...)
    return love and love.keyboard and love.keyboard.isDown(...) or false
end

local function ctrlDown() return RowView.isDown("lctrl", "rctrl") end
local function shiftDown() return RowView.isDown("lshift", "rshift") end

function RowView:create(props)
    local el = Widget.create(self, props)
    el.focusable = true
    el.clipChildren = true
    el.scroll = 0
    el.sel = {}      -- chave -> true
    el.anchor = nil  -- origin key of the range selection
    el.cursor = nil  -- key of the current row (the "main" one)
    el.multiple = el.multiple and true or false
    local sb = Scrollbar.new({ vertical = true })
    sb.visible = false
    el.scrollbar = sb
    el:add(sb)
    sb:on("change", function(ev)
        el.scroll = ev.value
        if el._onScrollChanged then el:_onScrollChanged() end
    end)
    el.scrollX = 0
    local hb = Scrollbar.new({ vertical = false })
    hb.visible = false
    el.hscrollbar = hb
    el:add(hb)
    hb:on("change", function(ev) el.scrollX = ev.value end)
    return el
end

---------------------------------------------------------------------------
-- Default hooks
---------------------------------------------------------------------------

---Hook: number of rows.
---@return integer
function RowView:rowCount() return 0 end
---Hook: stable key of row `i` (default: the index).
---@param i integer
---@return any
function RowView:rowKey(i) return i end
---Hook: current index of the row with key `key`, or nil.
---@param key any
---@return integer|nil
function RowView:rowIndex(key)
    if type(key) == "number" and key >= 1 and key <= self:rowCount() then return key end
    return nil
end
---Hook: can row `i` be selected?
---@param i integer
---@return boolean
function RowView:rowEnabled(i) return true end
---Hook: header height (0 = none).
---@return number
function RowView:headerHeight() return 0 end
--- Total content width in px (for horizontal scrolling), or nil if it always fits.
---@return number|nil
function RowView:getContentFullWidth() return nil end
---Hook: draws row `i`.
---@param r GUI.Renderer
---@param i integer
---@param x number
---@param y number
---@param w number
---@param h number
---@param fg GUI.Color
function RowView:drawRow(r, i, x, y, w, h, fg) end

---Hook: returns `(data, label, icon)` for dragging row `i`.
---@param i integer
---@return any data
---@return string label
---@return string|nil icon
function RowView:rowDragData(i)
    local k = self:rowKey(i)
    return k, tostring(k), nil
end

---------------------------------------------------------------------------
-- Geometry and scrolling
---------------------------------------------------------------------------

---@return number
function RowView:getRowHeight()
    local rh = self.rowHeight or self:getStyle("rowHeight")
    if rh then return rh end
    local font = self:getFont()
    return (font and font:getHeight() or 14) + 4
end

--- Height of the rows area (without the header).
---@return number
function RowView:getViewHeight()
    local hb = self.hscrollbar
    return math.max(0, self.h - self:headerHeight() - (hb.visible and hb.h or 0))
end

--- Width available for the rows (minus the scrollbar, if visible).
---@return number
function RowView:getContentWidth()
    local sb = self.scrollbar
    return self.w - (sb.visible and sb.w or 0)
end

---@return number
function RowView:getContentHeight()
    return self:rowCount() * self:getRowHeight()
end

-- Adjusts the Scrollbars to the current content and syncs `scroll`/`scrollX`. Decides which bars
-- appear (one takes space from the other; they only grow, converges in up to 3 steps).
function RowView:_syncScroll()
    local sb, hb = self.scrollbar, self.hscrollbar
    local size = self:getStyle("scrollbarSize", 14)
    local bw = Style.inset(self)
    local hh = self:headerHeight()
    local contentH = self:getContentHeight()
    local fullW = self.hscroll ~= false and self:getContentFullWidth() or 0
    local showV, showH = false, false
    local viewW, viewH = self.w, math.max(0, self.h - hh)
    for _ = 1, 3 do
        viewW = self.w - (showV and size or 0)
        viewH = math.max(0, self.h - hh - (showH and size or 0))
        local v = contentH > viewH and viewH > 0
        local h = fullW > viewW and viewW > 0
        if (not v or showV) and (not h or showH) then break end
        showV, showH = showV or v, showH or h
    end
    sb.visible, hb.visible = showV, showH
    sb.step = self:getRowHeight() * 3
    -- the bars stay inside the frame (they do not cover the parent's border)
    local top = math.max(hh, bw)
    local bottom = self.h - bw - (showH and size or 0)
    sb:_setBounds(self.w - size - bw, top, size, math.max(0, bottom - top))
    sb:setRange(contentH, viewH)
    sb:setValue(self.scroll, true)
    self.scroll = sb.value
    hb.step = 40
    hb:_setBounds(bw, self.h - size - bw, math.max(0, self.w - bw - (showV and size or 0) - bw), size)
    hb:setRange(fullW, viewW)
    hb:setValue(self.scrollX, true)
    self.scrollX = hb.value
end

function RowView:layoutSelf()
    self:_syncScroll()
end

--- Must be called when the rows change (subclasses already do it in their setters).
--- Drops from the selection whatever no longer exists.
function RowView:refresh()
    self:invalidateLayout()
    self:_syncScroll()
    local changed = false
    for key in pairs(self.sel) do
        if not self:rowIndex(key) then self.sel[key] = nil; changed = true end
    end
    if self.cursor and not self:rowIndex(self.cursor) then self.cursor = nil end
    if self.anchor and not self:rowIndex(self.anchor) then self.anchor = nil end
    if changed then self:_emitChange() end
end

---@param v number
function RowView:setScroll(v)
    self:_syncScroll()
    self.scrollbar:setValue(v, true)
    self.scroll = self.scrollbar.value
    if self._onScrollChanged then self:_onScrollChanged() end
end

---@param v number
function RowView:setScrollX(v)
    self:_syncScroll()
    self.hscrollbar:setValue(v, true)
    self.scrollX = self.hscrollbar.value
end

---Scrolls the minimum to make row `i` visible.
---@param i integer
function RowView:ensureVisible(i)
    self:_syncScroll()
    local rh, viewH = self:getRowHeight(), self:getViewHeight()
    local top = (i - 1) * rh
    if top < self.scroll then
        self:setScroll(top)
    elseif top + rh > self.scroll + viewH then
        self:setScroll(top + rh - viewH)
    end
end

--- Index of the row at local position `ly` (relative to the widget's top), or nil.
---@param ly number
---@return integer|nil
function RowView:rowAt(ly)
    local hh = self:headerHeight()
    if ly < hh or ly >= hh + self:getViewHeight() then return nil end
    local i = math.floor((ly - hh + self.scroll) / self:getRowHeight()) + 1
    if i >= 1 and i <= self:rowCount() then return i end
    return nil
end

---------------------------------------------------------------------------
-- Drag & Drop (row dragging, reordering, and drop index calculation)
---------------------------------------------------------------------------

function RowView:getDragData(gx, gy)
    if not (self.reorderable or self.draggableRows or self.draggable) then return nil end
    local lx, ly = self:toLocal(gx, gy)
    if self.scrollbar.visible and lx >= self.scrollbar.x then return nil end
    if self.hscrollbar.visible and ly >= self.hscrollbar.y then return nil end
    local i = self:rowAt(ly)
    if not i or not self:rowEnabled(i) then return nil end
    local data, label, icon = self:rowDragData(i)
    return {
        type = self.dragType or "row",
        data = data,
        sourceIndex = i,
        label = label,
        icon = icon,
    }
end

function RowView:canDrop(drag, gx, gy)
    local dtype = self.dragType or "row"
    if self.reorderable and drag.source == self and drag.type == dtype then
        return true
    end
    return nil
end

function RowView:getDropIndex(_, ly, drag)
    local n = self:rowCount()
    if n == 0 then return 1 end
    local hh = self:headerHeight()
    local rh = self:getRowHeight()
    local relY = math.max(0, ly - hh + self.scroll)
    if drag and drag.source == self and self.reorderable then
        return math.max(1, math.min(n, math.floor(relY / rh) + 1))
    end
    return math.max(1, math.min(n + 1, math.floor(relY / rh + 0.5) + 1))
end

function RowView:onDrop(drag, gx, gy)
    local dtype = self.dragType or "row"
    if self.reorderable and drag.source == self and drag.type == dtype and drag.sourceIndex and self.moveRow then
        local lx, ly = self:toLocal(gx, gy)
        local to = drag.dropIndex or self:getDropIndex(lx, ly, drag)
        self:moveRow(drag.sourceIndex, to)
        return true
    end
end

function RowView:drawDropIndicator(r, drag)
    local gx, gy = self:getGlobalPosition()
    local hh = self:headerHeight()
    local rh = self:getRowHeight()
    local cw = self:getContentWidth()
    local bw = Style.inset(self)
    local idx = drag.dropIndex or (self:rowCount() + 1)
    local lineI = idx
    if drag.source == self and drag.sourceIndex and idx > drag.sourceIndex then
        lineI = idx + 1
    end
    local iy = gy + hh + (lineI - 1) * rh - self.scroll
    local minY, maxY = gy + hh, gy + hh + self:getViewHeight() - 2
    iy = math.max(minY, math.min(maxY, iy))
    local accent = self:getStyle("focusColor", DEFAULT_ACCENT)
    r:rect(gx + bw, math.floor(iy) - 1, cw - 2 * bw, 2, accent)
end

---------------------------------------------------------------------------
-- Selection
---------------------------------------------------------------------------

---@param i integer
---@return boolean
function RowView:isSelected(i)
    return self.sel[self:rowKey(i)] == true
end

--- Index of the current row (cursor), or nil.
---@return integer|nil
function RowView:getSelectedIndex()
    local c = self.cursor
    return c ~= nil and self.sel[c] and self:rowIndex(c) or nil
end

--- Selected indices in ascending order.
---@return integer[]
function RowView:getSelectedIndices()
    local list = {}
    for key in pairs(self.sel) do
        local i = self:rowIndex(key)
        if i then list[#list + 1] = i end
    end
    table.sort(list)
    return list
end

function RowView:_emitChange()
    self:emit("change", { index = self:getSelectedIndex(), indices = self:getSelectedIndices() })
end

local function sameSet(a, b)
    for k in pairs(a) do if not b[k] then return false end end
    for k in pairs(b) do if not a[k] then return false end end
    return true
end

--- Selects row `i`. mode: nil/"set" (only it), "toggle" (toggles, `multiple` only),
--- "range" (from the anchor to it, `multiple` only). Ignores invalid or disabled rows.
---@param i integer
---@param mode? "set"|"toggle"|"range"
---@return boolean
function RowView:select(i, mode)
    if not i or i < 1 or i > self:rowCount() or not self:rowEnabled(i) then return false end
    local key = self:rowKey(i)
    local old = self.sel
    local new
    if not self.multiple then mode = nil end
    if mode == "toggle" then
        new = {}
        for k in pairs(old) do new[k] = true end
        if new[key] then new[key] = nil else new[key] = true end
        self.anchor = key
    elseif mode == "range" and self.anchor and self:rowIndex(self.anchor) then
        local a, b = self:rowIndex(self.anchor), i
        if a > b then a, b = b, a end
        new = {}
        for j = a, b do
            if self:rowEnabled(j) then new[self:rowKey(j)] = true end
        end
    else
        new = { [key] = true }
        self.anchor = key
    end
    self.cursor = key
    self.sel = new
    if not sameSet(old, new) then self:_emitChange() end
    return true
end

function RowView:clearSelection()
    if next(self.sel) == nil then return end
    self.sel, self.cursor, self.anchor = {}, nil, nil
    self:_emitChange()
end

function RowView:selectAll()
    if not self.multiple then return end
    local new = {}
    for i = 1, self:rowCount() do
        if self:rowEnabled(i) then new[self:rowKey(i)] = true end
    end
    if not sameSet(self.sel, new) then
        self.sel = new
        self:_emitChange()
    end
end

---@param i integer|nil
function RowView:activate(i)
    i = i or self:getSelectedIndex()
    if i and self:rowEnabled(i) then self:emit("activate", { index = i }) end
end

---------------------------------------------------------------------------
-- Entrada
---------------------------------------------------------------------------

function RowView:_clickSelect(i, ev)
    local mode
    if ctrlDown() then mode = "toggle" elseif shiftDown() then mode = "range" end
    self:select(i, mode)
end

-- First enabled row from `from` walking in `dir` (±1), or nil.
function RowView:_firstEnabled(from, dir)
    local n = self:rowCount()
    local i = from
    while i >= 1 and i <= n do
        if self:rowEnabled(i) then return i end
        i = i + dir
    end
    return nil
end

-- Moves the selection by `delta` rows (or to the absolute index if `absolute`).
-- Returns true if selection changed or was initialized, false if at boundary.
function RowView:_navigate(delta, absolute)
    local n = self:rowCount()
    if n == 0 then return false end
    local cur = self:getSelectedIndex()
    local target
    if absolute then target = delta
    elseif cur then target = cur + delta
    else target = delta > 0 and 1 or n end
    target = math.min(math.max(target, 1), n)
    local dir = (absolute and (delta == 1 and 1 or -1)) or (delta >= 0 and 1 or -1)
    local i = self:_firstEnabled(target, dir) or self:_firstEnabled(target, -dir)
    if i and i ~= cur then
        self:select(i, shiftDown() and "range" or nil)
        self:ensureVisible(i)
        return true
    elseif i and not cur then
        self:select(i, shiftDown() and "range" or nil)
        self:ensureVisible(i)
        return true
    end
    return false
end

function RowView:handleEvent(ev)
    local t = ev.type
    if t == "wheel" then
        local dx, dy = ev.dx or 0, ev.dy or 0
        local sb, hb = self.scrollbar, self.hscrollbar
        if dx == 0 and dy ~= 0 and hb.visible and (shiftDown() or not sb.visible) then
            dx, dy = -dy, 0
        end
        if dy ~= 0 and sb.visible then
            sb:setValue(sb.value - dy * sb.step, true)
            self.scroll = sb.value
            if self._onScrollChanged then self:_onScrollChanged() end
            ev:stopPropagation()
        end
        if dx ~= 0 and hb.visible then
            hb:setValue(hb.value + dx * hb.step, true)
            self.scrollX = hb.value
            ev:stopPropagation()
        end
    elseif ev.target ~= self then
        return -- children's events (the Scrollbar handles its own)
    elseif (t == "mousedown" and (ev.button == 1 or ev.button == 2))
        and ((self.scrollbar.visible and ev.lx >= self.scrollbar.x)
          or (self.hscrollbar.visible and ev.ly >= self.hscrollbar.y)) then
        return
    elseif t == "mousedown" and ev.button == 1 then
        if ev.ly < self:headerHeight() then
            if self.onHeaderClick then self:onHeaderClick(ev.lx + self.scrollX, ev) end
            return
        end
        local i = self:rowAt(ev.ly)
        if not i then return end
        if self.onRowMouseDown and self:onRowMouseDown(i, ev) then return end
        self:_clickSelect(i, ev)
        if (ev.presses or 1) == 2 then self:activate(i) end
    elseif t == "mousedown" and ev.button == 2 then
        local i = self:rowAt(ev.ly)
        if i and not self:isSelected(i) then self:select(i) end
    elseif t == "keydown" then
        local key = ev.key
        local page = math.max(1, math.floor(self:getViewHeight() / self:getRowHeight()) - 1)
        local handled = true
        if self.onKey and self:onKey(ev, self:getSelectedIndex()) then
            -- handled by the subclass
        elseif key == "up" then handled = (self:_navigate(-1) == true)
        elseif key == "down" then handled = (self:_navigate(1) == true)
        elseif key == "pageup" then self:_navigate(-page)
        elseif key == "pagedown" then self:_navigate(page)
        elseif key == "home" then self:_navigate(1, true)
        elseif key == "end" then self:_navigate(self:rowCount(), true)
        elseif (key == "left" or key == "right") and self.hscrollbar.visible then
            self:setScrollX(self.scrollX + (key == "left" and -1 or 1) * self.hscrollbar.step)
        elseif key == "return" or key == "kpenter" then self:activate(self:getSelectedIndex())
        elseif key == "space" and self.multiple then
            local i = self:getSelectedIndex()
            if i then self:select(i, "toggle") end
        elseif key == "a" and self.multiple and ctrlDown() then self:selectAll()
        else handled = false end
        if handled then ev:preventDefault() end
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

-- Row under the mouse cursor (only if the mouse is over this widget), or nil.
function RowView:_hoverRow()
    local ctx = self:getContext()
    if not (ctx and ctx.input.hovered == self and self.gy) then return nil end
    return self:rowAt(ctx.input.my - self.gy)
end

function RowView:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local hh = self:headerHeight()
    local cw = self:getContentWidth()
    local ox = x - self.scrollX
    local rowW = math.max(cw, self:getContentFullWidth() or 0)
    local bw = Style.inset(self)
    if hh > 0 then
        -- clipped by the frame (does not cover the border) and extended to the right edge, on top
        -- of the vertical scrollbar area, which starts below it
        local extra = self.w - cw
        if r:pushClip(x + bw, y + bw, self.w - 2 * bw, hh - bw) then
            self:drawHeader(r, ox, y, rowW + extra, hh)
        end
        r:popClip()
    end

    local rh, n = self:getRowHeight(), self:rowCount()
    local viewH = self:getViewHeight()
    local vy = y + hh
    local clipTop = y + math.max(hh, bw)
    local clipBottom = vy + viewH - bw
    if r:pushClip(x + bw, clipTop, cw - 2 * bw, clipBottom - clipTop) then
        local first = math.floor(self.scroll / rh) + 1
        local last = math.min(n, math.ceil((self.scroll + viewH) / rh))
        local hover = self:_hoverRow()
        local fg = self:getStyle("fg")
        local selBg, selFg = self:getStyle("selection"), self:getStyle("selectionText", fg)
        local hoverBg = self:getStyle("rowHover")
        local disabledFg = self:getStyle("rowDisabled", fg)
        for i = first, last do
            local ry = vy + (i - 1) * rh - self.scroll
            local color = fg
            if not self:rowEnabled(i) then
                color = disabledFg
            elseif self:isSelected(i) then
                r:rect(ox, ry, rowW, rh, selBg)
                color = selFg
            elseif i == hover and hoverBg then
                r:rect(ox, ry, rowW, rh, hoverBg)
            end
            self:drawRow(r, i, ox, ry, rowW, rh, color)
        end
    end
    r:popClip()
end

return RowView
