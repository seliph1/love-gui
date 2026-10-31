-- ListView: container with vertical scrolling for arbitrary widgets (the counterpart of List, which
-- is data-oriented). Children go in `view.content` (a Container with a column Flex by
-- default; change it with `view.content:setLayout(...)`); the content height is the engine's measure
-- (or the bottom of the lowest child if there is no engine). Shows a Scrollbar when it does not fit.
-- Use `view:addItem(child)` (= `content:add`). Props: gap (4), padding (0).
-- scrollTo(y), scrollIntoView(child).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Container = require(prefix .. ".container")
local Scrollbar = require(prefix .. ".scrollbar")
local base = prefix:gsub("%.widgets$", "")
local Flex = require(base .. ".layout.flex")
local Style = require(base .. ".render.style")

---Properties of `GUI.ListView.new`.
---@class GUI.ListViewProps : GUI.ElementProps
---@field gap? number                  # default 4
---@field padding? GUI.Insets

---Container with vertical scrolling for arbitrary widgets (children in `view.content`).
---@class GUI.ListView : GUI.Widget
---@field new fun(props?: GUI.ListViewProps): GUI.ListView
---@field content GUI.Container
---@field scrollbar GUI.Scrollbar
---@field scroll number
local ListView = Widget:extend()
ListView.styleName = "list"
ListView.defaultW, ListView.defaultH = 150, 120

function ListView:create(props)
    local el = Widget.create(self, props)
    el.clipChildren = true
    el.scroll = 0
    el.content = Container.new({ transparent = true, clipChildren = false, hittable = false })
    el.content:setLayout(Flex.new({ direction = "column", gap = el.gap or 4, padding = el.padding or 0 }))
    el:add(el.content)
    local sb = Scrollbar.new({ vertical = true })
    sb.visible = false
    el.scrollbar = sb
    el:add(sb)
    sb:on("change", function(ev) el:scrollTo(ev.value, true) end)
    return el
end

---@generic T: GUI.Element
---@param child T
---@param index? integer
---@return T
function ListView:addItem(child, index)
    return self.content:add(child, index)
end

---@return number
function ListView:getContentHeight()
    local content = self.content
    if content.layoutEngine then
        local _, h = content.layoutEngine:measure(content)
        return h
    end
    local bottom = 0
    for _, c in ipairs(content.children) do
        if c.visible then bottom = math.max(bottom, c.y + c.h) end
    end
    return bottom
end

---@param y number
---@param fromBar? boolean
function ListView:scrollTo(y, fromBar)
    local max = math.max(0, self:getContentHeight() - self.h)
    y = math.min(math.max(y, 0), max)
    if y == self.scroll then return end
    self.scroll = y
    if not fromBar then self.scrollbar:setValue(y, true) end
    self.content.y = -y
end

---@param child GUI.Element
function ListView:scrollIntoView(child)
    local top = child.y
    if top < self.scroll then
        self:scrollTo(top)
    elseif top + child.h > self.scroll + self.h then
        self:scrollTo(top + child.h - self.h)
    end
end

function ListView:layoutSelf()
    local contentH = self:getContentHeight()
    local scrollable = contentH > self.h and self.h > 0
    local size = self:getStyle("scrollbarSize", 14)
    local sb = self.scrollbar
    local bw = Style.inset(self)
    sb.visible = scrollable
    sb.step = 40
    sb:_setBounds(self.w - size - bw, bw, size, math.max(0, self.h - 2 * bw))
    sb:setRange(contentH, self.h)
    self.scroll = math.min(self.scroll, math.max(0, contentH - self.h))
    sb:setValue(self.scroll, true)
    local cw = self.w - (scrollable and size + bw or 0)
    self.content:_setBounds(0, -self.scroll, cw, math.max(contentH, self.h))
end

function ListView:handleEvent(ev)
    if ev.type == "wheel" and self.scrollbar.visible then
        self:scrollTo(self.scroll - ev.dy * self.scrollbar.step)
        ev:stopPropagation()
    end
end

-- The items fill the whole area and would cover the border: it is redrawn on top of them.
function ListView:drawOver(r, x, y)
    Style.drawBorder(self, r, x, y)
end

function ListView:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
end

return ListView
