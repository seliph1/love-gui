-- Breadcrumb: path of clickable items (e.g. "Home / Projects / love-gui"). The last item is the current location
-- and is not clickable. When the path does not fit, the middle items collapse into an "..." (the first and the
-- last ones stay visible, as do as many of the final items as fit).
-- Props: items (list of strings or `{ text }`), separator (default "/").
-- "select" event with `ev.index` and `ev.item` when a non-current item is activated (click, or Enter/Space on
-- the keyboard-focused one; Left/Right move the focus between items). The widget does not change `items` by
-- itself: use `navigateTo(index)` (truncates the path) or `setItems` in the handler.
-- API: setItems(items), push(item), pop(), navigateTo(index).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---An item of the `Breadcrumb`: just the label or a table.
---@alias GUI.BreadcrumbItem string|{ text: string }

---Properties of `GUI.Breadcrumb.new`.
---@class GUI.BreadcrumbProps : GUI.ElementProps
---@field items? GUI.BreadcrumbItem[]
---@field separator? string          # drawn between the items (default "/")

---Breadcrumb widget (navigation path). `"select"` event (`ev.index`, `ev.item`).
---@class GUI.Breadcrumb : GUI.Widget
---@field new fun(props?: GUI.BreadcrumbProps): GUI.Breadcrumb
---@field items GUI.BreadcrumbItem[]
---@field separator string
---@field focusIndex integer|nil     # item with keyboard focus (while the widget is focused)
local Breadcrumb = Widget:extend()
Breadcrumb.styleName = "breadcrumb"

local ELLIPSIS = "..."

function Breadcrumb:create(props)
    local el = Widget.create(self, props)
    el.items = el.items or {}
    el.separator = el.separator or "/"
    el.focusable = true
    return el
end

local function textOf(item)
    return type(item) == "table" and item.text or tostring(item)
end

---@param items GUI.BreadcrumbItem[]
function Breadcrumb:setItems(items)
    self.items = items or {}
    self.focusIndex = nil
    self:invalidateLayout()
end

---@param item GUI.BreadcrumbItem
function Breadcrumb:push(item)
    self.items[#self.items + 1] = item
    self:invalidateLayout()
end

---@return GUI.BreadcrumbItem|nil item  # the removed item
function Breadcrumb:pop()
    local item = table.remove(self.items)
    if self.focusIndex and self.focusIndex >= #self.items then self.focusIndex = nil end
    self:invalidateLayout()
    return item
end

--- Drops every item after `index`, making it the current location. Does not emit anything.
---@param index integer
function Breadcrumb:navigateTo(index)
    for i = #self.items, index + 1, -1 do self.items[i] = nil end
    self.focusIndex = nil
    self:invalidateLayout()
end

-- Horizontal metrics: pad around each item, width of the separator cell.
function Breadcrumb:_metrics()
    local pad = self:getStyle("itemPadding", 4)
    local sepW = self:measureText(self.separator) + 2 * self:getStyle("separatorGap", 4)
    return pad, sepW
end

-- Layout of the visible items: list of `{ index, x, w, text }` (x relative to the widget; index = 0 for the
-- collapsed "..." cell) and the total width. Collapses middle items while the path is wider than the widget.
function Breadcrumb:_buildLayout(items, n, pad, sepW)
    local widths = {}
    for i = 1, n do widths[i] = self:measureText(textOf(items[i])) + 2 * pad end
    local ellW = self:measureText(ELLIPSIS) + 2 * pad

    local function total(first)
        -- first item + (ellipsis if collapsed) + items `first..n`
        local w, count = widths[1] or 0, 1
        if first > 2 then w, count = w + ellW, count + 1 end
        for i = math.max(first, 2), n do w, count = w + widths[i], count + 1 end
        return w + sepW * (count - 1)
    end

    local first = 2
    if n > 2 and self.w > 0 then
        while first < n and total(first) > self.w do first = first + 1 end
    end

    local cells, x = {}, 0
    local function add(index, w, text)
        if #cells > 0 then x = x + sepW end
        cells[#cells + 1] = { index = index, x = x, w = w, text = text }
        x = x + w
    end
    if n >= 1 then add(1, widths[1], textOf(items[1])) end
    if first > 2 then add(0, ellW, ELLIPSIS) end
    for i = math.max(first, 2), n do add(i, widths[i], textOf(items[i])) end
    return cells, x
end

-- The layout is rebuilt only when its inputs change (items and their texts, widget width, metrics); drawing
-- and hit-testing call this every frame, and rebuilding allocated several tables and closures each time.
function Breadcrumb:_layout()
    local items, n = self.items, #self.items
    local pad, sepW = self:_metrics()
    local c = self._layoutCache
    local valid = c and c.items == items and c.n == n and c.w == self.w and c.pad == pad and c.sepW == sepW
    if valid then
        local texts = c.texts
        for i = 1, n do
            if texts[i] ~= textOf(items[i]) then valid = false; break end
        end
    end
    if not valid then
        local texts = {}
        for i = 1, n do texts[i] = textOf(items[i]) end
        local cells, total = self:_buildLayout(items, n, pad, sepW)
        c = { items = items, n = n, w = self.w, pad = pad, sepW = sepW, texts = texts, cells = cells, total = total }
        self._layoutCache = c
    end
    return c.cells, c.total, pad, sepW
end

---@return number w
---@return number h
function Breadcrumb:measureSelf()
    local _, th = self:measureText("Ag")
    local pad = self:getStyle("itemPadding", 4)
    local saved = self.w
    self.w = 0 -- natural width: no collapsing
    local _, total = self:_layout()
    self.w = saved
    return total, th + pad
end

-- Index of the item under the local x (nil on separators, the collapsed cell or outside).
function Breadcrumb:_itemAt(lx)
    for _, c in ipairs((self:_layout())) do
        if c.index > 0 and lx >= c.x and lx < c.x + c.w then return c.index end
    end
end

function Breadcrumb:_activate(index)
    if index and index < #self.items and self:isEnabled() then
        self:emit("select", { index = index, item = self.items[index] })
    end
end

-- Next visible, non-current item from `from` in direction `dir` (+1/-1).
function Breadcrumb:_stepFocus(from, dir)
    local i = from + dir
    while i >= 1 and i < #self.items do
        for _, c in ipairs((self:_layout())) do
            if c.index == i then return i end
        end
        i = i + dir
    end
    return from
end

function Breadcrumb:handleEvent(ev)
    local t = ev.type
    if t == "click" and ev.button == 1 then
        local lx = self:toLocal(ev.x, ev.y)
        local i = self:_itemAt(lx)
        if i then self.focusIndex = i; self:_activate(i) end
    elseif t == "blur" then
        self.focusIndex = nil
    elseif t == "keydown" and ev.target == self then
        local key, n = ev.key, #self.items
        if n < 2 then return end
        if key == "left" or key == "right" then
            local dir = key == "left" and -1 or 1
            self.focusIndex = self.focusIndex and self:_stepFocus(self.focusIndex, dir)
                or (dir < 0 and self:_stepFocus(n, -1) or 1)
            ev:preventDefault()
        elseif (key == "return" or key == "space") and not ev.isrepeat then
            self:_activate(self.focusIndex or (n - 1))
            ev:preventDefault()
        end
    end
end

function Breadcrumb:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local n = #self.items
    if n == 0 then return end
    local ctx = self.ctx or self:getContext()
    local font = Style.font(self, r)
    local cells, _, pad, sepW = self:_layout()
    local enabled = self:isEnabled()
    local hover
    if enabled and ctx and ctx.input.hovered == self and self.gx then hover = self:_itemAt(ctx.input.mx - self.gx) end
    local focused = ctx and ctx.focus.focused == self
    local lineH = font:getHeight()
    local ty = y + (self.h - lineH) / 2

    for k, c in ipairs(cells) do
        if k > 1 then
            r:printIn(self.separator, x + c.x - sepW, y, sepW, self.h, "center", self:getStyle("separatorColor"), font)
        end
        local current = c.index == n
        local color = self:getStyle("fg")
        if not enabled then color = self:getStyle("fgDisabled", color)
        elseif current then color = self:getStyle("currentColor", color)
        elseif c.index == 0 then color = self:getStyle("separatorColor", color)
        elseif hover == c.index then color = self:getStyle("linkHover", self:getStyle("link", color))
        else color = self:getStyle("link", color) end
        r:print(c.text, x + c.x + pad, ty, color, font)
        -- underline: hovered link or keyboard-focused item
        if c.index > 0 and not current and ((hover == c.index) or (focused and self.focusIndex == c.index)) then
            r:rect(x + c.x + pad, ty + lineH, c.w - 2 * pad, 1, color)
        end
    end
end

return Breadcrumb
