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
Container.touchScroll = true
Container.overscrollBounce = true
Container.overscrollFactor = 0.20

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

function Container:updateSelf(dt)
    if self._touchScroll or not self._isBouncing then return end

    local mx, my = self:getOverflow()
    local maxX, maxY = self:getScrollRange()
    local canX, canY = scrolls(mx), scrolls(my)
    local canScrollX = canX and maxX > 0
    local canScrollY = canY and maxY > 0
    local moved = false
    local k_spring = 320
    local c_damping = 36
    local friction = 0.95

    if canScrollY then
        local sy = self.scrollY or 0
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
            end
            moved = true
        elseif sy > maxY then
            vy = vy * math.pow(0.80, dt * 60)
            local force = -k_spring * (sy - maxY) - c_damping * vy
            vy = vy + force * dt
            local nsy = sy + vy * dt
            if nsy <= maxY or (math.abs(nsy - maxY) < 0.5 and math.abs(vy) < 15) then
                sy, vy = maxY, 0
            else
                sy = nsy
            end
            moved = true
        else
            if math.abs(vy) > 5 then
                local decay = math.pow(friction, dt * 60)
                vy = vy * decay
                sy = sy + vy * dt
                moved = true
            else
                vy = 0
            end
        end
        self.scrollY = sy
        self._scrollVelocityY = vy
    else
        if (self.scrollY or 0) ~= 0 then
            self.scrollY = 0
            moved = true
        end
        self._scrollVelocityY = 0
    end

    if canScrollX then
        local sx = self.scrollX or 0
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
            end
            moved = true
        elseif sx > maxX then
            vx = vx * math.pow(0.80, dt * 60)
            local force = -k_spring * (sx - maxX) - c_damping * vx
            vx = vx + force * dt
            local nsx = sx + vx * dt
            if nsx <= maxX or (math.abs(nsx - maxX) < 0.5 and math.abs(vx) < 15) then
                sx, vx = maxX, 0
            else
                sx = nsx
            end
            moved = true
        else
            if math.abs(vx) > 5 then
                local decay = math.pow(friction, dt * 60)
                vx = vx * decay
                sx = sx + vx * dt
                moved = true
            else
                vx = 0
            end
        end
        self.scrollX = sx
        self._scrollVelocityX = vx
    else
        if (self.scrollX or 0) ~= 0 then
            self.scrollX = 0
            moved = true
        end
        self._scrollVelocityX = 0
    end

    if moved then
        self:_placeBars()
        self:emit("scroll", { x = self.scrollX or 0, y = self.scrollY or 0 })
    end

    local atRestY = not canScrollY or ((self.scrollY or 0) >= 0 and (self.scrollY or 0) <= maxY and math.abs(self._scrollVelocityY or 0) <= 5)
    local atRestX = not canScrollX or ((self.scrollX or 0) >= 0 and (self.scrollX or 0) <= maxX and math.abs(self._scrollVelocityX or 0) <= 5)
    if atRestX and atRestY then
        self._isBouncing = false
        self._scrollVelocityX = 0
        self._scrollVelocityY = 0
        self.scrollX = canScrollX and clamp(self.scrollX or 0, 0, maxX) or 0
        self.scrollY = canScrollY and clamp(self.scrollY or 0, 0, maxY) or 0
        self:_placeBars()
    end
end

local function getTime()
    return love and love.timer and love.timer.getTime() or 0
end

local function rubber(delta, maxStretch, factor)
    local raw = delta * factor
    return raw / (1 + math.abs(raw) / maxStretch)
end

function Container:handleEvent(ev)
    local t = ev.type
    local mx, my = self:getOverflow()
    local canX, canY = scrolls(mx), scrolls(my)

    if t == "wheel" then
        local dx, dy = (ev.dx or 0) * WHEEL_STEP, -(ev.dy or 0) * WHEEL_STEP
        if dy ~= 0 and canX and (not canY or Container.isDown("lshift", "rshift")) then
            dx, dy = dy, 0
        end
        local moved = false
        if dx ~= 0 and canX then moved = self:scrollBy(dx, 0) end
        if dy ~= 0 and canY then moved = self:scrollBy(0, dy) or moved end
        if moved then ev:stopPropagation() end
        return
    end

    if not self.touchScroll and self.touchScroll ~= nil then return end

    local maxX, maxY = self:getScrollRange()
    local canScrollX = canX and maxX > 0
    local canScrollY = canY and maxY > 0

    if t == "touchpressed" and (canScrollX or canScrollY) then
        self._scrollVelocityX = 0
        self._scrollVelocityY = 0
        self._isBouncing = false
        local now = getTime()
        self._touchScroll = {
            id = ev.id,
            startX = ev.x,
            startY = ev.y,
            startScrollX = self.scrollX or 0,
            startScrollY = self.scrollY or 0,
            samples = { { x = ev.x, y = ev.y, time = now } },
            active = false,
        }
    elseif t == "touchmoved" and self._touchScroll and self._touchScroll.id == ev.id then
        local ts = self._touchScroll
        local dx = ev.x - ts.startX
        local dy = ev.y - ts.startY
        if not ts.active then
            local movedX = canScrollX and math.abs(dx) > 6
            local movedY = canScrollY and math.abs(dy) > 6
            if movedX or movedY then
                ts.active = true
            end
        end

        if ts.active then
            local now = getTime()
            ts.samples[#ts.samples + 1] = { x = ev.x, y = ev.y, time = now }
            while #ts.samples > 1 and (now - ts.samples[1].time) > 0.15 do
                table.remove(ts.samples, 1)
            end

            local factor = self.overscrollFactor or Container.overscrollFactor or 0.20
            local changed = false

            if canScrollX then
                local targetX = ts.startScrollX - dx
                if self.overscrollBounce ~= false then
                    local maxStretch = math.min(80, math.max(30, (self._viewW or 100) * 0.20))
                    if targetX < 0 then
                        targetX = rubber(targetX, maxStretch, factor)
                    elseif targetX > maxX then
                        targetX = maxX + rubber(targetX - maxX, maxStretch, factor)
                    end
                else
                    targetX = clamp(targetX, 0, maxX)
                end
                if targetX ~= (self.scrollX or 0) then
                    self.scrollX = targetX
                    changed = true
                end
            else
                if (self.scrollX or 0) ~= 0 then
                    self.scrollX = 0
                    changed = true
                end
            end

            if canScrollY then
                local targetY = ts.startScrollY - dy
                if self.overscrollBounce ~= false then
                    local maxStretch = math.min(80, math.max(30, (self._viewH or 100) * 0.20))
                    if targetY < 0 then
                        targetY = rubber(targetY, maxStretch, factor)
                    elseif targetY > maxY then
                        targetY = maxY + rubber(targetY - maxY, maxStretch, factor)
                    end
                else
                    targetY = clamp(targetY, 0, maxY)
                end
                if targetY ~= (self.scrollY or 0) then
                    self.scrollY = targetY
                    changed = true
                end
            else
                if (self.scrollY or 0) ~= 0 then
                    self.scrollY = 0
                    changed = true
                end
            end

            if changed then
                self:_placeBars()
                self:emit("scroll", { x = self.scrollX or 0, y = self.scrollY or 0 })
            end
            ev:stopPropagation()
        end
    elseif t == "touchreleased" and self._touchScroll and self._touchScroll.id == ev.id then
        local ts = self._touchScroll
        self._touchScroll = nil
        if ts.active then
            local samples = ts.samples
            local vx, vy = 0, 0
            if #samples >= 2 then
                local first = samples[1]
                local last = samples[#samples]
                local dt = last.time - first.time
                if dt > 0.005 and dt < 0.3 then
                    if canScrollX then vx = -(last.x - first.x) / dt end
                    if canScrollY then vy = -(last.y - first.y) / dt end
                end
            end
            local maxV = 2400
            if not canScrollX or ((self.scrollX or 0) < 0 and vx < 0) or ((self.scrollX or 0) > maxX and vx > 0) then
                vx = 0
            end
            if not canScrollY or ((self.scrollY or 0) < 0 and vy < 0) or ((self.scrollY or 0) > maxY and vy > 0) then
                vy = 0
            end
            self._scrollVelocityX = clamp(vx, -maxV, maxV)
            self._scrollVelocityY = clamp(vy, -maxV, maxV)
            self._isBouncing = true
            ev:stopPropagation()
        end
    end
end

---------------------------------------------------------------------------
-- Bars (internal children) and layout
---------------------------------------------------------------------------

function Container:_ensureBars()
    if self._barV then return end
    local wasDirty = self._layoutDirty
    local ctx = self.ctx or self:getContext()
    local ctxWasDirty = ctx and ctx.needsLayout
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
    if not wasDirty then
        self._layoutDirty = false
        if ctx and not ctxWasDirty then ctx.needsLayout = false end
    end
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
function Container:add(child, index, ...)
    ---@diagnostic disable-next-line: param-type-mismatch
    if Element.isMultiAdd(child, index) then return self:addAll(child, index, ...) end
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
    local children = self.children
    for i = 1, #children do
        local c = children[i]
        if c.visible and not c.layoutIgnore then
            local r, b = c.x + c.w, c.y + c.h
            if r > w then w = r end
            if b > h then h = b end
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
        self._measuredW, self._measuredH = nil, nil
        return Element.applyLayout(self)
    end
    self:_ensureBars()

    local engine = self.layoutEngine
    local childrenDirty = self._childrenDirty
    self._childrenDirty = false
    local mw, mh
    if engine then
        mw, mh = engine:measure(self)
    elseif childrenDirty or not self._measuredW then
        -- No engine: ensure auto-sized children are measured before computing bounds.
        local children = self.children
        for i = 1, #children do
            local child = children[i]
            if (child._autoW or child._autoH) and child.visible and not child.layoutIgnore then
                local cw, ch = child:getPreferredSize()
                child:_setBounds(child.x, child.y, cw, ch)
            end
        end
        mw, mh = childBounds(self)
        self._measuredW, self._measuredH = mw, mh
    else
        mw, mh = self._measuredW, self._measuredH
    end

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
    if not self._isBouncing and not self._touchScroll then
        self.scrollX = canX and clamp(self.scrollX or 0, 0, maxX) or nil
        self.scrollY = canY and clamp(self.scrollY or 0, 0, maxY) or nil
    end
    self:_placeBars()
    -- Index of the already-positioned children (in content coordinates); scrolling only changes the query.
    if #self.children >= Container.indexThreshold then
        local index = self.childIndex
        if not index then
            index = Spatial.new(128)
            self.childIndex = index
            index:rebuild(self.children)
        elseif engine or childrenDirty then
            index:rebuild(self.children)
        end
    else
        self.childIndex = nil
    end
end

function Container:drawSelf(r, x, y)
    if not self.transparent then Style.drawBackground(self, r, x, y) end
end

return Container
