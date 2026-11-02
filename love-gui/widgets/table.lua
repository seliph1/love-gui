-- Table: scrollable (virtualized) table with a fixed header, columns and row selection.
-- Props: columns = { { title = "Name", key = "name", width = 120, align = "left", sortable = true,
--                      format = fn(value, row) }, ... }
--        rows = { { name = "x", ... }, ... }  (tables indexed by the column's `key`;
--        `key` may be a number for array rows), rowHeight, headerHeight, reorderable, draggableRows.
-- `width`: number in px; without `width`, the remaining columns share the leftover space.
-- Clicking the header of a `sortable` column sorts (asc → desc → asc ...), without changing `rows`;
-- selection is per row (object), so it follows the sorting. "sort" event (`ev.column`, `ev.desc`),
-- plus "change", "activate" (`ev.index` is the displayed position; use `getRow(i)`) and "rowmove".
-- Columns without `width` have a minimum width `minWidth` (40). If the columns add up to more than the
-- visible width, a horizontal scrollbar appears (the header scrolls along; `hscroll = false`
-- disables it and the excess is clipped). Each cell's text is clipped to the column. Change the data with
-- setRows/addRow/removeRow/moveRow (or `refresh()` after changing `rows`).
local prefix = (...):match("^(.*)%.[^.]+$")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Glyphs = require(base .. ".render.glyphs")

---Properties of `GUI.Table.new`.
---@class GUI.TableProps : GUI.RowViewProps
---@field columns? GUI.TableColumn[]
---@field rows? table[]                 # rows indexed by each column's `key`
---@field headerHeight? number
---@field resizableColumns? boolean     # default true

---Scrollable (virtualized) table with header, columns, sorting, and resizable columns.
---Events: `"change"`, `"activate"`, `"sort"` (`ev.column`, `ev.desc`), `"rowmove"`,
---and `"columnresize"` (`ev.column`, `ev.width`, `ev.index`).
---@class GUI.Table : GUI.RowView
---@field new fun(props?: GUI.TableProps): GUI.Table
---@field columns GUI.TableColumn[]
---@field rows table[]
---@field resizableColumns boolean
local Table = RowView:extend()
Table.styleName = "table"
Table.defaultW, Table.defaultH = 300, 160

function Table:create(props)
    local el = RowView.create(self, props)
    el.columns = el.columns or {}
    el.rows = el.rows or {}
    el.resizableColumns = props == nil or props.resizableColumns == nil or not not props.resizableColumns
    el.sortColumn, el.sortDesc = nil, false
    el._order, el._index = {}, {}
    el._cachedColWidths = nil
    el:_reorder()
    return el
end

-- Recomputes the display order (indices of `rows`) and the row -> displayed position map.
function Table:_reorder()
    local order = {}
    for i = 1, #self.rows do order[i] = i end
    local col = self.sortColumn
    if col then
        local rows, key, desc = self.rows, col.key, self.sortDesc
        table.sort(order, function(a, b)
            local va, vb = rows[a][key], rows[b][key]
            if va == vb then return a < b end -- stable
            local lt
            if type(va) == type(vb) and (type(va) == "number" or type(va) == "string") then
                lt = va < vb
            else
                lt = tostring(va) < tostring(vb)
            end
            if desc then return not lt end
            return lt
        end)
    end
    local index = {}
    for pos, ri in ipairs(order) do index[self.rows[ri]] = pos end
    self._order, self._index = order, index
end

function Table:refresh()
    self._cachedColWidths = nil
    self:_reorder()
    RowView.refresh(self)
end

---@param rows table[]|nil
function Table:setRows(rows)
    self.rows = rows or {}
    self:refresh()
end

---@param row table
---@param index? integer
function Table:addRow(row, index)
    table.insert(self.rows, index or (#self.rows + 1), row)
    self:refresh()
end

---@param index integer
---@return table|nil row
function Table:removeRow(index)
    local row = table.remove(self.rows, index)
    self:refresh()
    return row
end

---Moves displayed row `from` to `to` (`1..#self.rows`), materializing any active sort order and emitting `"rowmove"`.
---@param from integer
---@param to integer
---@return boolean moved
function Table:moveRow(from, to)
    local n = #self.rows
    if not from or not to or from < 1 or from > n then return false end
    to = math.max(1, math.min(to, n))
    if from == to then return false end
    if self.sortColumn then
        local ordered = {}
        for i = 1, n do ordered[i] = self.rows[self._order[i]] end
        self.rows = ordered
        self.sortColumn, self.sortDesc = nil, false
    end
    local row = table.remove(self.rows, from)
    table.insert(self.rows, to, row)
    self:refresh()
    self:emit("rowmove", { from = from, to = to, index = to, row = row })
    return true
end

---@param columns GUI.TableColumn[]
function Table:setColumns(columns)
    self.columns = columns or {}
    if self.sortColumn then
        local still = false
        for _, c in ipairs(self.columns) do if c == self.sortColumn then still = true end end
        if not still then self.sortColumn = nil end
    end
    self:refresh()
end

--- Row displayed at position `i` (after sorting).
---Row displayed at position `i` (respects sorting).
---@param i integer
---@return table|nil
function Table:getRow(i)
    local ri = self._order[i]
    return ri and self.rows[ri] or nil
end

---@return table|nil
function Table:getSelectedRow()
    local i = self:getSelectedIndex()
    return i and self:getRow(i) or nil
end

--- Sorts by `column` (table from self.columns) or clears sorting with nil.
---@param column GUI.TableColumn|nil  # column of `columns`; nil removes sorting
---@param desc? boolean
function Table:sortBy(column, desc)
    self.sortColumn, self.sortDesc = column, column ~= nil and desc == true
    self:refresh()
    if column then self:emit("sort", { column = column, desc = self.sortDesc }) end
end

function Table:rowCount() return #self.rows end
function Table:rowKey(i) return self.rows[self._order[i]] end
function Table:rowIndex(key) return self._index[key] end

local function cellText(col, row)
    local v = row[col.key]
    if col.format then v = col.format(v, row) end
    return v == nil and "" or tostring(v)
end

function Table:rowDragData(i)
    local row = self:getRow(i)
    local col = self.columns[1]
    local label = (row and col) and cellText(col, row) or tostring(i)
    local icon = (row and col and col.icon) and col.icon(row) or (row and row.icon) or nil
    return row, label, icon
end

function Table:headerHeight()
    return self.headerH or self:getStyle("headerHeight") or (self:getRowHeight() + 4)
end

Table.getHeaderHeight = Table.headerHeight

--- Column widths (px) for the current content width.
---@return number[]
function Table:getColumnWidths()
    local cw = self:getContentWidth()
    if self._cachedColWidths and self._cachedColWidthsW == cw then
        return self._cachedColWidths
    end
    local widths, fixed, flex = {}, 0, 0
    for i, c in ipairs(self.columns) do
        if c.width then widths[i] = c.width; fixed = fixed + c.width else flex = flex + 1 end
    end
    local share = flex > 0 and (cw - fixed) / flex or 0
    for i, c in ipairs(self.columns) do
        if not c.width then widths[i] = math.max(share, c.minWidth or 40) end
    end
    self._cachedColWidths = widths
    self._cachedColWidthsW = cw
    return widths
end

-- Sum of the column widths with the minimum space of the flexible ones (for horizontal scrolling).
function Table:getContentFullWidth()
    local total = 0
    for _, c in ipairs(self.columns) do total = total + (c.width or c.minWidth or 40) end
    return total
end

function Table:_columnAt(lx)
    local x = 0
    for i, w in ipairs(self:getColumnWidths()) do
        if lx >= x and lx < x + w then return self.columns[i] end
        x = x + w
    end
    return nil
end

function Table:onHeaderClick(lx)
    local col = self:_columnAt(lx)
    if not (col and col.sortable) then return end
    if self.sortColumn == col then
        self:sortBy(col, not self.sortDesc)
    else
        self:sortBy(col, false)
    end
end

local headerInfo = {} -- column `index` and `sorted`, for the header painter

function Table:drawHeader(r, x, y, w, h)
    local bg = self:getStyle("headerBg")
    if bg then r:rect(x, y, w, h, bg) end
    local anyPainted = false -- with `headerPaint` (from the theme) each title is painted by it, without dividers
    local fg = self:getStyle("headerFg", self:getStyle("fg"))
    local pad = self:getStyle("padding", 6)
    local font = Style.font(self, r)
    local border = self:getStyle("borderColor")
    local cx = x
    for i, cwid in ipairs(self:getColumnWidths()) do
        local col = self.columns[i]
        headerInfo.index, headerInfo.sorted = i, col == self.sortColumn
        local title = tostring(col.title or "")
        local painted = Style.paint(self, r, "headerPaint", cx, y, cwid, h, headerInfo)
        anyPainted = anyPainted or painted
        local gw = headerInfo.sorted and Glyphs.size("down") + 4 or 0 -- room for the sort arrow, on the right
        if r:pushClip(cx, y, cwid, h) then
            r:iconText(col.headerIcon, title, cx + pad, y, math.max(0, cwid - 2 * pad - gw), h, col.align or "left", fg,
                font, nil, self:getStyle("iconGap", 4))
            if headerInfo.sorted then
                local aw = Glyphs.size("down")
                Glyphs.draw(r, self.sortDesc and "down" or "up", cx + cwid - pad - aw, y, aw, h, fg)
            end
        end
        r:popClip()
        if not painted and i < #self.columns then r:rect(cx + cwid - 1, y + 2, 1, h - 4, border) end
        cx = cx + cwid
    end
    if not anyPainted then r:rect(x, y + h - 1, w, 1, border) end
end

function Table:drawRow(r, i, x, y, w, h, fg)
    local row = self.rows[self._order[i]]
    local pad = self:getStyle("padding", 6)
    local font = Style.font(self, r)
    local cx = x
    for ci, cwid in ipairs(self:getColumnWidths()) do
        local col = self.columns[ci]
        if r:pushClip(cx, y, cwid, h) then
            local icon = col.icon and col.icon(row)
            r:iconText(icon, cellText(col, row), cx + pad, y, cwid - 2 * pad, h, col.align or "left", fg, font,
                nil, self:getStyle("iconGap", 4))
        end
        r:popClip()
        cx = cx + cwid
    end
end

local function setCursor(name)
    if not (love and love.mouse and love.mouse.setCursor) then return end
    pcall(function()
        love.mouse.setCursor(name and love.mouse.getSystemCursor(name) or nil)
    end)
end

--- Returns column index `i` if `lx` is within resize distance (4px) of the right boundary of column `i`.
---@param lx number
---@return integer|nil
function Table:_dividerAt(lx)
    if self.resizableColumns == false then return nil end
    local widths = self:getColumnWidths()
    local x = -self.scrollX
    local threshold = 4
    for i = 1, #self.columns do
        x = x + widths[i]
        local col = self.columns[i]
        if col.resizable ~= false then
            if math.abs(lx - x) <= threshold then
                return i
            end
        end
    end
    return nil
end

--- Enables or disables column resizing.
---@param resizable boolean
---@return self
function Table:setResizableColumns(resizable)
    self.resizableColumns = resizable ~= false
    if not self.resizableColumns and self._resizingCol then
        self._resizingCol = nil
        self:releaseMouse()
        setCursor(nil)
    end
    return self
end

---@return boolean
function Table:isResizableColumns()
    return self.resizableColumns ~= false
end

function Table:handleEvent(ev)
    local t = ev.type
    if self.resizableColumns ~= false and self:isEnabled() then
        if self._resizingCol then
            if t == "mousemove" then
                local dx = ev.x - self._resizeStartX
                local ci = self._resizingCol
                local col = self.columns[ci]
                local minW = col.minWidth or 20
                local newW = math.max(minW, math.floor(self._resizeStartWidth + dx))
                if col.width ~= newW then
                    col.width = newW
                    self._cachedColWidths = nil
                    self:_syncScroll()
                    self:emit("columnresize", { column = col, width = newW, index = ci })
                end
                setCursor("sizewe")
                return
            elseif t == "mouseup" and ev.button == 1 then
                self._resizingCol = nil
                self:releaseMouse()
                if not (ev.ly >= 0 and ev.ly <= self:headerHeight() and self:_dividerAt(ev.lx)) then
                    setCursor(nil)
                end
                return
            end
        end

        if t == "mousedown" and ev.button == 1 and ev.target == self then
            if ev.ly >= 0 and ev.ly <= self:headerHeight() then
                local divCol = self:_dividerAt(ev.lx)
                if divCol then
                    self._resizingCol = divCol
                    self._resizeStartX = ev.x
                    local widths = self:getColumnWidths()
                    self._resizeStartWidth = widths[divCol]
                    self:captureMouse()
                    setCursor("sizewe")
                    return
                end
            end
        elseif t == "mousemove" and not self._resizingCol and ev.target == self then
            if ev.ly >= 0 and ev.ly <= self:headerHeight() and self:_dividerAt(ev.lx) then
                setCursor("sizewe")
                self._cursorSet = true
            elseif self._cursorSet then
                setCursor(nil)
                self._cursorSet = false
            end
        elseif t == "mouseleave" then
            if not self._resizingCol and self._cursorSet then
                setCursor(nil)
                self._cursorSet = false
            end
        end
    end

    return RowView.handleEvent(self, ev)
end

function Table:onDestroy()
    if self._cursorSet or self._resizingCol then
        setCursor(nil)
        self._cursorSet = false
        self._resizingCol = nil
    end
    if RowView.onDestroy then RowView.onDestroy(self) end
end

return Table
