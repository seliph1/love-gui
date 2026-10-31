-- Container: box with an optional background that groups children (use setLayout to organize them).
-- Props: clipChildren (default true), transparent (no background/border).
--
-- Scrolling (`overflow`, as in CSS): "visible" (default), "hidden" (clips), "auto" (bar only
-- when the content does not fit) or "scroll" (bar always). `overflowX`/`overflowY` override
-- `overflow` per axis. The layout engine receives the size of the *content* on the scrollable axis
-- (max(engine measure, visible area)), so the children are not squeezed: they keep their relative
-- positions and the container scrolls. Without an engine, the content is the box that encloses the children.
-- Scrolling is `scrollX/scrollY` (an offset the core applies to the drawing and hit-testing of the
-- children); `add` keeps working normally. The bars are internal children with
-- `layoutIgnore`, kept on top. "scroll" event ({ x, y }) when the scroll changes.
-- API: setOverflow(x, y), scrollTo(x, y), scrollBy(dx, dy), scrollIntoView(el), getScrollRange().
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Element = require(base .. ".core.element")
local Style = require(base .. ".render.style")
local Scrollbar = require(prefix .. ".scrollbar")
local Spatial = require(base .. ".core.spatial")

---Properties of `GUI.Container.new`.
---@class GUI.ContainerProps : GUI.ElementProps
---@field transparent? boolean         # no background/border
---@field overflow? GUI.Overflow       # scrolling on both axes (default "visible")
---@field overflowX? GUI.Overflow
---@field overflowY? GUI.Overflow

---@alias GUI.Overflow "visible"|"hidden"|"auto"|"scroll"

---Box with an optional background that groups children. With `overflow`, scrolls the content (`"scroll"` event).
---@class GUI.Container : GUI.Widget
---@field new fun(props?: GUI.ContainerProps): GUI.Container
---@field transparent boolean|nil
---@field overflow GUI.Overflow|nil
---@field overflowX GUI.Overflow|nil
---@field overflowY GUI.Overflow|nil
---@field indexThreshold integer       # number of children from which a scrollable container indexes its children
local Container = Widget:extend()
Container.styleName = "panel"

local WHEEL_STEP = 40
-- From this many children, a scrollable container indexes its children (core/spatial.lua) to
-- draw and hit-test only those that cross the visible area.
Container.indexThreshold = 64

--- Replaceable in tests (like RowView.isDown).
---@param ... string  # LÖVE key names
---@return boolean
function Container.isDown(...)
    return love and love.keyboard and love.keyboard.isDown(...) or false
end

local function scrolls(mode) return mode == "auto" or mode == "scroll" end

function Container:create(props)
    local el = Widget.create(self, props)
    if props == nil or props.clipChildren == nil then el.clipChildren = true end
    el._viewW, el._viewH, el._contentW, el._contentH = 0, 0, 0, 0
    if el.overflow or el.overflowX or el.overflowY then el:setOverflow() end
    return el
end

--- Effective modes (x, y). Without arguments, it only reapplies the current props.
---@param x? GUI.Overflow  # nil only reapplies the current props
---@param y? GUI.Overflow  # default: same as `x`
---@return self
function Container:setOverflow(x, y)
    if x ~= nil then
        self.overflow = nil
        self.overflowX, self.overflowY = x, y == nil and x or y
    end
    local mx, my = self:getOverflow()
    if mx ~= "visible" or my ~= "visible" then self.clipChildren = true end
    self:invalidateLayout()
    return self
end

---@return GUI.Overflow x
---@return GUI.Overflow y
function Container:getOverflow()
    local o = self.overflow or "visible"
    return self.overflowX or o, self.overflowY or o
end

---------------------------------------------------------------------------
-- Rolagem
---------------------------------------------------------------------------

---@return number maxX
---@return number maxY
function Container:getScrollRange()
    return math.max(0, self._contentW - self._viewW), math.max(0, self._contentH - self._viewH)
end

local function clamp(v, lo, hi) return math.min(math.max(v, lo), hi) end

--- Scrolls to (x, y) (nil keeps the axis). Returns true if something changed.
---@param x? number  # nil keeps the axis
---@param y? number
---@return boolean changed
function Container:scrollTo(x, y)
    local maxX, maxY = self:getScrollRange()
    local mx, my = self:getOverflow()
    local nx = scrolls(mx) and clamp(x or self.scrollX or 0, 0, maxX) or 0
    local ny = scrolls(my) and clamp(y or self.scrollY or 0, 0, maxY) or 0
    if nx == (self.scrollX or 0) and ny == (self.scrollY or 0) then return false end
    self.scrollX, self.scrollY = nx, ny
    self:_placeBars()
    self:emit("scroll", { x = nx, y = ny })
    return true
end

---@param dx? number
---@param dy? number
---@return boolean changed
function Container:scrollBy(dx, dy)
    return self:scrollTo((self.scrollX or 0) + (dx or 0), (self.scrollY or 0) + (dy or 0))
end

--- Scrolls the minimum to bring `el` (a descendant) fully into view, if it fits.
---@param el GUI.Element  # descendente
---@return boolean changed
function Container:scrollIntoView(el)
    local x, y, p = el.x, el.y, el.parent
    while p and p ~= self do
        x, y = x + p.x, y + p.y
        p = p.parent
    end
    if p ~= self then return false end
    local sx, sy = self.scrollX or 0, self.scrollY or 0
    local nx, ny = sx, sy
    if x < sx then nx = x elseif x + el.w > sx + self._viewW then nx = x + el.w - self._viewW end
    if y < sy then ny = y elseif y + el.h > sy + self._viewH then ny = y + el.h - self._viewH end
    return self:scrollTo(nx, ny)
end

function Container:handleEvent(ev)
    if ev.type ~= "wheel" then return end
    local mx, my = self:getOverflow()
    local dx, dy = (ev.dx or 0) * WHEEL_STEP, -(ev.dy or 0) * WHEEL_STEP -- scroll deltas
    -- Shift+wheel (or only the X axis exists): the vertical wheel scrolls horizontally
    if dy ~= 0 and scrolls(mx) and (not scrolls(my) or Container.isDown("lshift", "rshift")) then
        dx, dy = dy, 0
    end
    local moved = false
    if dx ~= 0 and scrolls(mx) then moved = self:scrollBy(dx, 0) end
    if dy ~= 0 and scrolls(my) then moved = self:scrollBy(0, dy) or moved end
    if moved then ev:stopPropagation() end -- at the limit, the wheel goes up to the scrollable parent
end

---------------------------------------------------------------------------
-- Bars (internal children) and layout
---------------------------------------------------------------------------

function Container:_ensureBars()
    if self._barV then return end
    local function make(vertical, axis)
        local bar = Scrollbar.new({ vertical = vertical, layoutIgnore = true, step = WHEEL_STEP })
        bar.visible = false
        bar:on("change", function(ev)
            if axis == "x" then self:scrollTo(ev.value, nil) else self:scrollTo(nil, ev.value) end
        end)
        Element.add(self, bar)
        return bar
    end
    self._barV, self._barH = make(true, "y"), make(false, "x")
end

-- Bars are children and therefore shifted by the scroll: compensate in x/y so they stay fixed.
function Container:_placeBars()
    local v, h = self._barV, self._barH
    if not v then return end
    local sx, sy = self.scrollX or 0, self.scrollY or 0
    local size = self._barSize
    v:_setBounds(self.w - size + sx, sy, size, self._viewH)
    h:_setBounds(sx, self.h - size + sy, self._viewW, size)
    v:setRange(self._contentH, self._viewH); v:setValue(sy, true)
    h:setRange(self._contentW, self._viewW); h:setValue(sx, true)
end

--- Children added after the bars would end up on top of them.
---@generic T: GUI.Element
---@param child T
---@param index? integer
---@return T child
function Container:add(child, index)
    Widget.add(self, child, index)
    local v, h = self._barV, self._barH
    if v and child ~= v and child ~= h then
        local n = #self.children
        if self.children[n] ~= h or self.children[n - 1] ~= v then
            Element.add(self, v); Element.add(self, h)
        end
    end
    return child
end

-- Box that encloses the children that take part in the layout (no engine).
local function childBounds(self)
    local w, h = 0, 0
    for _, c in ipairs(self.children) do
        if c.visible and not c.layoutIgnore then
            w, h = math.max(w, c.x + c.w), math.max(h, c.y + c.h)
        end
    end
    return w, h
end

function Container:applyLayout()
    local mx, my = self:getOverflow()
    local canX, canY = scrolls(mx), scrolls(my)
    if not canX and not canY then
        if self._barV then self._barV.visible, self._barH.visible = false, false end
        self._viewW, self._viewH, self._contentW, self._contentH = self.w, self.h, self.w, self.h
        self.scrollX, self.scrollY = nil, nil
        self.childIndex = nil
        return Element.applyLayout(self)
    end
    self:_ensureBars()

    local engine = self.layoutEngine
    local mw, mh
    if engine then mw, mh = engine:measure(self) else mw, mh = childBounds(self) end

    local size = self:getStyle("scrollbarSize", 14)
    local vw, vh = self.w, self.h
    local showX, showY = mx == "scroll", my == "scroll"
    if vw > 0 and vh > 0 then -- each bar takes space from the other axis: iterate until it stabilizes
        for _ = 1, 2 do
            if my == "auto" then showY = mh > vh - (showX and size or 0) end
            if mx == "auto" then showX = mw > vw - (showY and size or 0) end
        end
    end
    local aw, ah = vw - (showY and size or 0), vh - (showX and size or 0)
    local cw, ch = canX and math.max(mw, aw) or aw, canY and math.max(mh, ah) or ah

    if engine then
        local ow, oh = self.w, self.h
        self.w, self.h = cw, ch -- the engine positions at the content size
        local ok, err = pcall(engine.apply, engine, self)
        self.w, self.h = ow, oh
        if not ok then error(err, 0) end
    end

    self._viewW, self._viewH, self._contentW, self._contentH = aw, ah, cw, ch
    self._barSize = size
    self._barV.visible, self._barH.visible = showY, showX
    local maxX, maxY = self:getScrollRange()
    self.scrollX = canX and clamp(self.scrollX or 0, 0, maxX) or nil
    self.scrollY = canY and clamp(self.scrollY or 0, 0, maxY) or nil
    self:_placeBars()
    -- Index of the already-positioned children (in content coordinates); scrolling only changes the query.
    if #self.children >= Container.indexThreshold then
        local index = self.childIndex or Spatial.new(128)
        self.childIndex = index
        index:rebuild(self.children)
    else
        self.childIndex = nil
    end
end

function Container:drawSelf(r, x, y)
    if not self.transparent then Style.drawBackground(self, r, x, y) end
end

return Container
