-- List: scrollable (virtualized) list of items with single or multiple selection (`multiple = true`).
-- Items: strings or tables `{ text = "...", enabled = false, ... }` (any other field is yours).
-- Props: items, rowHeight, reorderable, draggableRows, getText(item) (text of an item),
-- getIcon(item) (icon; default: item.icon), getIconColor(item, fg) (icon tint; default: none, e.g. return fg for white flat icons), renderItem(r, item, i, x, y, w, h, fg) (custom row drawing).
-- Uses RowView's events/selection ("change", "activate", "rowmove").
-- Change the items with setItems/addItem/removeItem/moveItem (or call `refresh()` after changing `items`).
local prefix = (...):match("^(.*)%.[^.]+$")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Icons = require(base .. ".render.icons")

---Properties of `GUI.List.new`.
---@class GUI.ListProps : GUI.RowViewProps
---@field items? (string|table)[]       # strings or `{ text = "...", enabled = false, ... }`
---@field getText? fun(item: any): any
---@field getIcon? fun(item: any): string|nil
---@field getIconColor? fun(item: any, fg: GUI.Color): GUI.Color|nil
---@field renderItem? fun(r: GUI.Renderer, item: any, i: integer, x: number, y: number, w: number, h: number, fg: GUI.Color)
---@field onIconClick? fun(self: GUI.List, item: any, i: integer, ev: table): boolean?
---@field onItemIconClick? fun(self: GUI.List, item: any, i: integer, ev: table): boolean?
---@field selectOnIconClick? boolean

---Scrollable (virtualized) list with single or multiple selection.
---@class GUI.List : GUI.RowView
---@field new fun(props?: GUI.ListProps): GUI.List
---@field items (string|table)[]
---@field getText fun(item: any): any|nil
---@field getIcon fun(item: any): string|nil|nil
---@field getIconColor fun(item: any, fg: GUI.Color): GUI.Color|nil|nil
---@field renderItem fun(r: GUI.Renderer, item: any, i: integer, x: number, y: number, w: number, h: number, fg: GUI.Color)|nil
---@field onIconClick? fun(self: GUI.List, item: any, i: integer, ev: table): boolean?
---@field onItemIconClick? fun(self: GUI.List, item: any, i: integer, ev: table): boolean?
---@field selectOnIconClick? boolean
local List = RowView:extend()
List.styleName = "list"
List.defaultW, List.defaultH = 150, 120

function List:create(props)
    local el = RowView.create(self, props)
    el.items = el.items or {}
    if el.reorderable == nil then el.reorderable = true end
    return el
end

---@param items (string|table)[]|nil
function List:setItems(items)
    self.items = items or {}
    self:refresh()
end

---@param item string|table
---@param index? integer
function List:addItem(item, index)
    table.insert(self.items, index or (#self.items + 1), item)
    self:refresh()
end

---@param index integer
---@return string|table item
function List:removeItem(index)
    local item = table.remove(self.items, index)
    self:refresh()
    return item
end

local function remapIndex(idx, from, to)
    if type(idx) ~= "number" then return idx end
    if idx == from then return to end
    if from < to and idx > from and idx <= to then return idx - 1 end
    if from > to and idx >= to and idx < from then return idx + 1 end
    return idx
end

---Moves the item at `from` to `to` (`1..#self.items`), keeping selection in sync and emitting `"rowmove"`.
---@param from integer
---@param to integer
---@return boolean moved
function List:moveItem(from, to)
    local n = #self.items
    if not from or not to or from < 1 or from > n then return false end
    to = math.max(1, math.min(to, n))
    if from == to then return false end
    local item = table.remove(self.items, from)
    table.insert(self.items, to, item)
    local newSel = {}
    for k in pairs(self.sel) do
        newSel[remapIndex(k, from, to)] = true
    end
    self.sel = newSel
    if self.cursor then self.cursor = remapIndex(self.cursor, from, to) end
    if self.anchor then self.anchor = remapIndex(self.anchor, from, to) end
    self:invalidateLayout()
    self:_syncScroll()
    self:emit("rowmove", { from = from, to = to, index = to, item = item })
    return true
end

List.moveRow = List.moveItem

---@param i integer
---@return string|table|nil
function List:getItem(i) return self.items[i] end

---@return string|table|nil
function List:getSelectedItem()
    local i = self:getSelectedIndex()
    return i and self.items[i] or nil
end

function List:rowCount() return #self.items end

function List:rowEnabled(i)
    local item = self.items[i]
    return not (type(item) == "table" and item.enabled == false)
end

---@param item string|table
---@return string
function List:getItemText(item)
    if self.getText then return tostring(self.getText(item)) end
    if type(item) == "table" then return tostring(item.text or "") end
    return tostring(item)
end

--- Icon of an item: `getIcon(item)` if it exists, otherwise the `icon` field of table items.
---@param item string|table
---@return string|nil
function List:getItemIcon(item)
    if self.getIcon then return self.getIcon(item) end
    if type(item) == "table" then return item.icon end
    return nil
end

function List:rowDragData(i)
    local item = self.items[i]
    return item, self:getItemText(item), self:getItemIcon(item)
end

--- Returns the local bounding box `(x, y, w, h)` of the icon for row `i`, or nil if row has no icon.
---@param i integer
---@return number|nil x
---@return number|nil y
---@return number|nil w
---@return number|nil h
function List:getItemIconBounds(i)
    local item = self.items[i]
    if not item then return nil end
    local icon = self:getItemIcon(item)
    if not icon then return nil end
    local is = Icons.size(icon)
    if is == 0 then is = self:getStyle("iconSize", 16) end
    local pad = self:getStyle("padding", 6)
    local hh = self:headerHeight()
    local rh = self:getRowHeight()
    if is > rh + 4 then is = math.max(rh - 2, 1) end -- the same fit as `Renderer:iconText`, so clicks hit what is drawn
    local x = pad - self.scrollX
    local y = hh + (i - 1) * rh - self.scroll + (rh - is) / 2
    return x, y, is, is
end

--- Checks whether local coordinates `(lx, ly)` hit row `i`'s icon.
---@param i integer
---@param lx number
---@param ly number
---@return boolean
function List:isIconHit(i, lx, ly)
    local ix, iy, iw, ih = self:getItemIconBounds(i)
    if not ix then return false end
    local m = 2
    return lx >= ix - m and lx <= ix + iw + m and ly >= iy - m and ly <= iy + ih + m
end

function List:onRowMouseDown(i, ev)
    if self:isIconHit(i, ev.lx, ev.ly) then
        local item = self.items[i]
        local icon = self:getItemIcon(item)
        local evData = {
            target = self,
            item = item,
            index = i,
            icon = icon,
            button = ev.button,
            lx = ev.lx,
            ly = ev.ly,
            x = ev.x,
            y = ev.y,
        }
        local handled = false
        local resItem, resList
        if type(item) == "table" and type(item.onIconClick) == "function" then
            resItem = item.onIconClick(item, i, self, evData)
            handled = true
        elseif type(item) == "table" and type(item.onClickIcon) == "function" then
            resItem = item.onClickIcon(item, i, self, evData)
            handled = true
        end
        if type(self.onIconClick) == "function" then
            resList = self:onIconClick(item, i, evData)
            handled = true
        elseif type(self.onItemIconClick) == "function" then
            resList = self:onItemIconClick(item, i, evData)
            handled = true
        end
        local iconEv = self:emit("iconclick", evData)
        local hasListeners = self._listeners and self._listeners.iconclick and #self._listeners.iconclick > 0
        if iconEv.defaultPrevented or handled or hasListeners then
            local ctx = self:getContext()
            if ctx and ctx.dnd and ctx.dnd.pending and ctx.dnd.pending.source == self then
                ctx.dnd.pending = nil
            end
            if resItem == false or resList == false or self.selectOnIconClick == true then
                return false
            end
            return true
        end
    end
    return false
end

function List:drawRow(r, i, x, y, w, h, fg)
    local item = self.items[i]
    if self.renderItem then
        self.renderItem(r, item, i, x, y, w, h, fg)
        return
    end
    local pad = self:getStyle("padding", 6)
    r:iconText(self:getItemIcon(item), self:getItemText(item), x + pad, y, w - 2 * pad, h, "left", fg,
        Style.font(self, r), nil, self:getStyle("iconGap", 4), self.getIconColor and self.getIconColor(item, fg) or nil)
end

return List
