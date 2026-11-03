-- Tabs: tabs with independent content. Each tab has a title and a content element (a child
-- of Tabs, filling the area below the header); only the selected tab's one is visible, but all
-- keep their own state (typed text, scroll, ...).
--
--   local tabs = GUI.Tabs.new({ x = 10, y = 10, w = 300, h = 200 })
--   local general = tabs:addTab("Geral", GUI.Container.new({ transparent = true }))
--   tabs:addTab("Advanced")                -- without content: creates a transparent Container
--   general:add(GUI.Label.new({ ... }))
--
-- Props: tabHeight (the 1st added tab is selected), closable (× button on every tab;
-- per tab: setTabClosable), reorderable (drag tabs to reorder), allowTabDrop (accept tabs from other Tabs).
-- Events: "change" with `ev.index`; "tabclose" with `ev.index`, fired on clicking the × (or with the
-- middle button) — cancelable with preventDefault; "tabmove" with `ev.from, ev.to, ev.index`.
-- API: addTab(title, content, index, icon) -> content, removeTab(i [, destroy]) -> content,
--      moveTab(from, to) -> boolean, select(i), getSelected(), getContent(i), setTitle(i, title),
--      setTabIcon(i, icon), setTabEnabled(i, enabled), setTabClosable(i, closable|nil), closeTab(i) -> boolean,
--      scrollHeader(delta).
-- Keyboard (focused): Left/Right/Home/End switch tabs. When the tabs do not fit the width,
-- arrows appear at the ends of the header; the mouse wheel over it also scrolls, and the
-- selected tab is brought into view.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Container = require(prefix .. ".container")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local DEFAULT_ACCENT = { 0.25, 0.46, 0.85, 1 }
local DEFAULT_CLOSE_HOVER = { 1, 1, 1, 0.18 }
local Glyphs = require(base .. ".render.glyphs")
local Icons = require(base .. ".render.icons")

---Properties of `GUI.Tabs.new`.
---@class GUI.TabsProps : GUI.ElementProps
---@field tabHeight? number
---@field closable? boolean       # shows a × button on each tab (default false)
---@field reorderable? boolean    # allows dragging tabs to reorder them (default false)
---@field allowTabDrop? boolean   # allows dropping tabs dragged from another Tabs widget (default false)
---@field tabs? (string|{ title?: string, text?: string, content?: GUI.Element, icon?: string })[]

---Tabs with independent content. `"change"`, `"tabclose"`, `"tabmove"` events.
---@class GUI.Tabs : GUI.Widget
---@field new fun(props?: GUI.TabsProps): GUI.Tabs
---@field selected integer|nil
---@field reorderable boolean|nil
---@field allowTabDrop boolean|nil
local Tabs = Widget:extend()
Tabs.styleName = "tabs"
Tabs.defaultW, Tabs.defaultH = 300, 200
local CLOSE_SIZE = 14 -- side of the × button, in px (style `closeSize`)
local ARROW_STEP = 80 -- px scrolled per click on a header arrow

function Tabs:create(props)
    local initTabs = props and props.tabs
    local el = Widget.create(self, props)
    el.focusable = true
    el.tabs = {} -- { title, content, enabled }
    el.selected = nil -- only addTab/select set the current tab
    el.headerScroll = 0 -- px; only used when the tabs do not fit the width
    if type(initTabs) == "table" then
        for _, t in ipairs(initTabs) do
            if type(t) == "string" then
                el:addTab(t)
            elseif type(t) == "table" then
                el:addTab(t.title or t.text or "", t.content, nil, t.icon)
            end
        end
    end
    return el
end

---@return number
function Tabs:getHeaderHeight()
    local h = self.tabHeight or self:getStyle("tabHeight")
    if h then return h end
    local _, fh = self:measureText("Mg")
    return fh + 2 * self:getStyle("padding", 6) - 2
end

---@param i integer
---@return GUI.Element|nil
function Tabs:getContent(i)
    local t = self.tabs[i]
    return t and t.content or nil
end

---@return integer|nil
function Tabs:getSelected() return self.selected end

---@param title string
---@param content? GUI.Element  # default: transparent Container
---@param index? integer
---@param icon? string  # icon before the title (render/icons.lua)
---@return GUI.Element content
function Tabs:addTab(title, content, index, icon)
    content = content or Container.new({ transparent = true })
    index = index or (#self.tabs + 1)
    table.insert(self.tabs, index, { title = tostring(title), content = content, enabled = true, icon = icon })
    self:add(content)
    content:setVisible(false)
    if self.selected and index <= self.selected then self.selected = self.selected + 1 end
    if not self.selected then self:select(index) end
    self:invalidateLayout()
    return content
end

---@param i integer
---@param destroy? boolean
---@return GUI.Element|nil content
function Tabs:removeTab(i, destroy)
    local t = self.tabs[i]
    if not t then return nil end
    table.remove(self.tabs, i)
    local content = t.content
    if destroy then content:destroy() else self:remove(content) end
    if self.selected == i then
        self.selected = nil
        local n = #self.tabs
        local j = i
        while j <= n and not self.tabs[j].enabled do j = j + 1 end -- next enabled one...
        if j > n then
            j = math.min(i, n)
            while j >= 1 and not self.tabs[j].enabled do j = j - 1 end -- ...or the previous one
        end
        if j >= 1 then self:select(j) end
    elseif self.selected and i < self.selected then
        self.selected = self.selected - 1
    end
    self:invalidateLayout()
    return not destroy and content or nil
end

---Moves tab `from` to index `to` (`1..#self.tabs`), preserving the active selection.
---@param from integer
---@param to integer
---@return boolean moved
function Tabs:moveTab(from, to)
    local n = #self.tabs
    if not from or not to or from < 1 or from > n then return false end
    to = math.max(1, math.min(to, n))
    if from == to then return false end
    local selTab = self.selected and self.tabs[self.selected]
    local t = table.remove(self.tabs, from)
    table.insert(self.tabs, to, t)
    if selTab then
        for i, tab in ipairs(self.tabs) do
            if tab == selTab then self.selected = i; break end
        end
    end
    self._revealPending = true
    self:invalidateLayout()
    self:emit("tabmove", { from = from, to = to, index = to })
    return true
end

---@param i integer
---@param closable boolean|nil  # nil goes back to following the Tabs' `closable` prop
function Tabs:setTabClosable(i, closable)
    if self.tabs[i] then
        self.tabs[i].closable = closable
        self:invalidateLayout()
    end
end

---Requests closing the tab: emits "tabclose" (cancelable) and, if not canceled, removes the tab
---destroying the content.
---@param i integer
---@return boolean closed
function Tabs:closeTab(i)
    if not self.tabs[i] then return false end
    local ev = self:emit("tabclose", { index = i })
    if ev.defaultPrevented or not self.tabs[i] then return false end
    self:removeTab(i, true)
    return true
end

function Tabs:_isClosable(t)
    if t.closable ~= nil then return t.closable end
    return self.closable == true
end

---@param i integer
---@param icon string|nil  # icon from render/icons.lua
function Tabs:setTabIcon(i, icon)
    if self.tabs[i] then
        self.tabs[i].icon = icon
        self:invalidateLayout()
    end
end

---@param i integer
---@param title string
function Tabs:setTitle(i, title)
    if self.tabs[i] then
        self.tabs[i].title = tostring(title)
        self:invalidateLayout()
    end
end

---@param i integer
---@param enabled boolean
function Tabs:setTabEnabled(i, enabled)
    local t = self.tabs[i]
    if not t then return end
    t.enabled = not not enabled
    if not t.enabled and self.selected == i then
        for j = i + 1, #self.tabs do
            if self.tabs[j].enabled then self:select(j) return end
        end
        for j = i - 1, 1, -1 do
            if self.tabs[j].enabled then self:select(j) return end
        end
    end
end

---@param i integer
function Tabs:select(i)
    local t = self.tabs[i]
    if not t or not t.enabled or i == self.selected then return false end
    local old = self.selected and self.tabs[self.selected]
    if old then old.content:setVisible(false) end
    self.selected = i
    self._revealPending = true
    t.content:setVisible(true)
    self:invalidateLayout()
    self:emit("change", { index = i })
    return true
end

--- Selects the next enabled tab (or previous, if `delta < 0`).
---@param delta? integer  # default 1
---@param wrap? boolean   # default true
---@return boolean changed
function Tabs:step(delta, wrap)
    delta = delta or 1
    local n = #self.tabs
    if n == 0 then return false end
    local sel = self.selected or (delta > 0 and 0 or n + 1)
    local dir = delta > 0 and 1 or -1
    local count = math.abs(delta)
    local cur = sel
    for _ = 1, count do
        local found = false
        for k = 1, n do
            local nextIdx = cur + k * dir
            if wrap ~= false then
                nextIdx = (nextIdx - 1) % n + 1
            end
            if nextIdx >= 1 and nextIdx <= n and self.tabs[nextIdx].enabled then
                cur = nextIdx
                found = true
                break
            end
        end
        if not found then break end
    end
    if cur ~= self.selected and cur >= 1 and cur <= n then
        return self:select(cur)
    end
    return false
end

-- Local rectangles (x, w) of each tab in the header, already shifted by scrolling. The second
-- return describes the visible window: `over` (the tabs do not fit), `btn` (width of each
-- arrow button), `viewW`, `max` (maximum scroll) and `scroll` (current scroll, clamped to [0, max]).
function Tabs:_tabRects()
    -- Called several times per frame (drawing, hover, click): reuses the tables and only
    -- re-measures the title when it, the font or the padding change. The returned tables are
    -- reused on the next call; do not keep references to them.
    local pad = self:getStyle("padding", 6)
    local font = self:getFont()
    local rects = self._rects
    if not rects then
        rects = {}
        self._rects = rects
        self._spans = rects
        self._m = {}
    end
    local n, total = #self.tabs, 0
    for i = 1, n do
        local t = self.tabs[i]
        local cw = self:_isClosable(t) and (self:getStyle("closeSize", CLOSE_SIZE) + self:getStyle("closeGap", 4)) or 0
        if t.tw == nil or t.twTitle ~= t.title or t.twFont ~= font or t.twPad ~= pad or t.twIcon ~= t.icon
            or t.twClose ~= cw then
            local tw = self:measureText(t.title)
            local is = Icons.size(t.icon)
            if is > 0 then tw = tw + is + (tw > 0 and self:getStyle("iconGap", 4) or 0) end
            t.tw = tw + 2 * pad + cw
            t.cw = cw
            t.twTitle, t.twFont, t.twPad, t.twIcon, t.twClose = t.title, font, pad, t.icon, cw
        end
        local rc = rects[i]
        if not rc then rc = {} rects[i] = rc end
        rc.x, rc.w = total, t.tw
        total = total + t.tw
    end
    for i = #rects, n + 1, -1 do rects[i] = nil end
    local over = total > self.w
    local btn = over and math.min(self:getHeaderHeight(), self.w / 4) or 0
    local viewW = self.w - 2 * btn
    local max = math.max(0, total - viewW)
    local scroll = math.max(0, math.min(self.headerScroll, max))
    self.headerScroll = scroll
    for i = 1, n do rects[i].x = rects[i].x + btn - scroll end
    local m = self._m
    m.over, m.btn, m.viewW, m.max, m.scroll = over, btn, viewW, max, scroll
    return rects, m
end

---Scrolls the header (in px) until tab `i` is fully inside the visible window.
---@param i integer
function Tabs:_reveal(i)
    local rects, m = self:_tabRects()
    local rc = rects[i]
    if not (rc and m.over) then return end
    if rc.x < m.btn then
        self.headerScroll = m.scroll - (m.btn - rc.x)
    elseif rc.x + rc.w > m.btn + m.viewW then
        self.headerScroll = m.scroll + (rc.x + rc.w - m.btn - m.viewW)
    end
end

---@param delta number  # px; negative scrolls left
function Tabs:scrollHeader(delta)
    local _, m = self:_tabRects()
    self.headerScroll = math.max(0, math.min(m.scroll + delta, m.max))
end

function Tabs:_tabAt(lx)
    local rects, m = self:_tabRects()
    if m.over and (lx < m.btn or lx >= m.btn + m.viewW) then return nil end
    for i, rc in ipairs(rects) do
        if lx >= rc.x and lx < rc.x + rc.w then return i end
    end
    return nil
end

-- Local rectangle (x, w) of tab `i`'s × button, or nil if the tab has no button.
function Tabs:_closeRect(i)
    local rects = self:_tabRects()
    local rc, t = rects[i], self.tabs[i]
    if not (rc and t and t.cw and t.cw > 0) then return nil end
    local size = self:getStyle("closeSize", CLOSE_SIZE)
    return rc.x + rc.w - self:getStyle("padding", 6) / 2 - size, size
end

function Tabs:_closeAt(lx, ly, i)
    local cx, size = self:_closeRect(i)
    if not cx then return false end
    local hh = self:getHeaderHeight()
    local cy = (hh - size) / 2 + 1
    return lx >= cx and lx < cx + size and ly >= cy and ly < cy + size
end

---------------------------------------------------------------------------
-- Drag & Drop (tab reordering & cross-widget tab transfer)
---------------------------------------------------------------------------

function Tabs:getDragData(gx, gy)
    if not (self.reorderable or self.draggable) then return nil end
    local lx, ly = self:toLocal(gx, gy)
    if ly >= self:getHeaderHeight() then return nil end
    local i = self:_tabAt(lx)
    if not i or not self.tabs[i] or not self.tabs[i].enabled then return nil end
    if self:_closeAt(lx, ly, i) then return nil end
    local t = self.tabs[i]
    return {
        type = self.dragType or "tab",
        data = t,
        sourceIndex = i,
        label = t.title,
        icon = t.icon,
    }
end

function Tabs:canDrop(drag, gx, gy)
    local dtype = self.dragType or "tab"
    if self.reorderable and drag.source == self and drag.type == dtype then
        return true
    end
    if self.allowTabDrop and drag.type == dtype and drag.source and drag.source.tabs then
        return true
    end
    return nil
end

function Tabs:getDropIndex(lx, _, drag)
    local rects = self:_tabRects()
    local n = #rects
    if n == 0 then return 1 end
    for i, rc in ipairs(rects) do
        if lx < rc.x + rc.w * 0.5 then return i end
    end
    if drag and drag.source == self then return n end
    return n + 1
end

function Tabs:onDrop(drag, gx, gy)
    local dtype = self.dragType or "tab"
    if drag.type ~= dtype then return end
    local idx = drag.dropIndex or self:getDropIndex(self:toLocal(gx, gy))
    if drag.source == self and self.reorderable and drag.sourceIndex then
        self:moveTab(drag.sourceIndex, idx)
        return true
    elseif self.allowTabDrop and drag.source and drag.source ~= self and drag.source.tabs and drag.sourceIndex then
        local src = drag.source --[[@as GUI.Tabs]]
        local t = src.tabs[drag.sourceIndex]
        if t then
            local content = src:removeTab(drag.sourceIndex, false)
            if content then
                local ins = math.max(1, math.min(idx, #self.tabs + 1))
                self:addTab(t.title, content, ins, t.icon)
                self:setTabClosable(ins, t.closable)
                self:select(ins)
                self:emit("tabmove", { from = drag.sourceIndex, to = ins, index = ins, source = src })
                return true
            end
        end
    end
end

function Tabs:drawDropIndicator(r, drag)
    local gx, gy = self:getGlobalPosition()
    local hh = self:getHeaderHeight()
    local rects = self:_tabRects()
    local idx = drag.dropIndex or 1
    local ix
    if #rects == 0 then
        ix = gx + 2
    elseif idx <= #rects then
        local rc = rects[idx]
        if drag.source == self and drag.sourceIndex and idx > drag.sourceIndex then
            ix = gx + rc.x + rc.w
        else
            ix = gx + rc.x
        end
    else
        local rc = rects[#rects]
        ix = gx + rc.x + rc.w
    end
    local accent = self:getStyle("focusColor", DEFAULT_ACCENT)
    r:rect(math.floor(ix) - 1, gy + 1, 3, hh - 2, accent)
end

function Tabs:layoutSelf()
    if self._revealPending and self.selected then
        self._revealPending = false
        self:_reveal(self.selected)
    end
    self:_tabRects() -- clamps the scroll to the new size/titles
    local hh = self:getHeaderHeight()
    local bw = self:getStyle("borderWidth", 0)
    local cw, ch = math.max(0, self.w - 2 * bw), math.max(0, self.h - hh - bw)
    for _, t in ipairs(self.tabs) do
        t.content:_setBounds(bw, hh, cw, ch)
    end
end

function Tabs:handleEvent(ev)
    local t = ev.type
    if t == "wheel" and ev.target == self then
        local _, m = self:_tabRects()
        if m.over and ev.ly and ev.ly < self:getHeaderHeight() then
            self:scrollHeader(-ev.dy * 40)
            ev:stopPropagation()
        end
        return
    end
    if t == "wheel" or ev.target ~= self then return end
    if t == "mousedown" and ev.button == 1 then
        if ev.ly < self:getHeaderHeight() then
            local _, m = self:_tabRects()
            if m.over and ev.lx < m.btn then
                self:scrollHeader(-ARROW_STEP)
            elseif m.over and ev.lx >= m.btn + m.viewW then
                self:scrollHeader(ARROW_STEP)
            else
                local i = self:_tabAt(ev.lx)
                if i and self:_closeAt(ev.lx, ev.ly, i) then
                    self:closeTab(i)
                elseif i then
                    self:select(i)
                end
            end
        end
    elseif t == "mousedown" and ev.button == 3 then
        local i = ev.ly < self:getHeaderHeight() and self:_tabAt(ev.lx)
        if i and self:_isClosable(self.tabs[i]) then self:closeTab(i) end
    elseif t == "keydown" then
        local key, n, sel = ev.key, #self.tabs, self.selected
        if not sel then return end
        local function go(from, dir)
            local i = from
            while i >= 1 and i <= n do
                if self.tabs[i].enabled then self:select(i) return true end
                i = i + dir
            end
            return false
        end
        local handled = false
        if key == "left" then handled = go(sel - 1, -1)
        elseif key == "right" then handled = go(sel + 1, 1)
        elseif key == "home" then handled = go(1, 1)
        elseif key == "end" then handled = go(n, -1)
        else return end
        if handled then ev:preventDefault() end
    end
end

local function drawArrow(r, x, y, w, h, glyph, color, bg, border, bw, radius)
    r:rect(x, y, w, h, bg, radius)
    if bw > 0 then r:border(x, y, w, h, border, bw, radius) end
    Glyphs.draw(r, glyph, x, y, w, h, color)
end

local DISABLED_ICON = { 1, 1, 1, 0.45 }
local tabInfo = {} -- reused for each drawn tab (only valid during the painter)

function Tabs:drawSelf(r, x, y)
    local hh = self:getHeaderHeight()
    local bw = self:getStyle("borderWidth", 1)
    local radius = self:getStyle("radius", 0)
    local border = self:getStyle("borderColor")
    local fg, disabledFg = self:getStyle("fg"), self:getStyle("rowDisabled")
    local tabBg, activeBg = self:getStyle("tabBg"), self:getStyle("activeBg") or self:getStyle("bg")
    local hoverBg = self:getStyle("tabHoverBg", tabBg)
    local font = Style.font(self, r)

    -- body (below the header)
    -- optional painters/skins: `body` (body) and `tab` (tabs; the active one extends 2 px over the body).
    -- The tab painter receives `info` = { active, hover, index, minX, maxX } (minX/maxX: the widget's limits)
    local skinned = Style.skin(self, "tabSkin") ~= nil
    if not Style.paint(self, r, "bodyPaint", x, y + hh - bw, self.w, self.h - hh + bw)
        and not Style.drawSkin(self, r, "bodySkin", x, y + hh - bw, self.w, self.h - hh + bw) then
        r:rect(x, y + hh - bw, self.w, self.h - hh + bw, self:getStyle("bg"), radius)
        if bw > 0 then r:border(x, y + hh - bw, self.w, self.h - hh + bw, border, bw, radius) end
    end

    local hover, hoverClose
    local ctx = self:getContext()
    if ctx and ctx.input.hovered == self and self.gy and ctx.input.my - self.gy < hh then
        hover = self:_tabAt(ctx.input.mx - self.gx)
        hoverClose = hover and self:_closeAt(ctx.input.mx - self.gx, ctx.input.my - self.gy, hover)
    end
    local rects, m = self:_tabRects()
    local clipped = true
    if m.over then
        clipped = r:pushClip(x + m.btn, y, m.viewW, hh + 2)
    end
    for i, rc in ipairs(rects) do
        if clipped and rc.x < self.w and rc.x + rc.w > 0 then
            local active = i == self.selected
            local tx, ty = x + rc.x, y + (active and 0 or 2)
            local th = hh - (active and 0 or 2)
            local bg = active and activeBg or (i == hover and hoverBg or tabBg)
            local painted = false
            tabInfo.active, tabInfo.hover, tabInfo.index = active, i == hover, i
            tabInfo.minX, tabInfo.maxX = x, x + self.w
            if Style.paint(self, r, "tabPaint", tx, ty, rc.w, th, tabInfo) then
                painted = true
            elseif skinned then
                -- `tabActiveSkin` / `tabHoverSkin` (optional) replace `tabSkin` for the active / hovered tab
                local prop = (active and "tabActiveSkin") or (i == hover and "tabHoverSkin") or nil
                if not (prop and Style.drawSkin(self, r, prop, tx, ty, rc.w, th + (active and 2 or 0))) then
                    Style.drawSkin(self, r, "tabSkin", tx, ty, rc.w, th + (active and 2 or 0))
                end
            else
                r:rect(tx, ty, rc.w, th, bg, radius)
                if bw > 0 then r:border(tx, ty, rc.w, th, border, bw, radius) end
                if active then r:rect(tx + bw, y + hh - bw, rc.w - 2 * bw, bw, activeBg) end -- joins the tab to the body
            end
            if active and self:isFocused() and not painted then
                r:border(tx + 2, ty + 2, rc.w - 4, th - 4, self:getStyle("focusColor", border), 1)
            end
            local color = self.tabs[i].enabled and fg or disabledFg
            if r:pushClip(tx, ty, math.min(rc.w, self.w - rc.x), th) then
                r:iconText(self.tabs[i].icon, self.tabs[i].title, tx, ty, rc.w - (self.tabs[i].cw or 0), th, "center",
                    color, font, nil, self:getStyle("iconGap", 4), not self.tabs[i].enabled and DISABLED_ICON or nil)
            end
            r:popClip()
            local cx, csize = self:_closeRect(i)
            if cx and csize then
                local cy = y + (hh - csize) / 2 + 1
                if i == hoverClose and self.tabs[i].enabled then
                    r:rect(x + cx, cy, csize, csize, self:getStyle("closeHoverBg", DEFAULT_CLOSE_HOVER), 2)
                end
                Glyphs.draw(r, "close_small", x + cx, cy, csize, csize, color)
            end
        end
    end
    if m.over then
        r:popClip()
        -- arrows at the ends; the one on the side with no more tabs is dimmed
        drawArrow(r, x, y + 2, m.btn, hh - 2, "left", m.scroll > 0 and fg or disabledFg, tabBg, border, bw, radius)
        drawArrow(r, x + self.w - m.btn, y + 2, m.btn, hh - 2, "right", m.scroll < m.max and fg or disabledFg, tabBg, border, bw, radius)
    end
end

return Tabs
