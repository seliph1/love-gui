-- Basic flex (with optional wrap), inspired by CSS.
--
-- Engine options: direction "row"|"column", gap, padding, justify
-- ("start"|"center"|"end"|"between"|"around"), align ("start"|"center"|"end"|"stretch"),
-- wrap (true|"wrap"), crossGap and alignContent ("start"|"center"|"end"|"stretch", only with wrap).
-- children's layoutProps: grow, shrink (default 1), alignSelf, margin.
-- The size itself is `w`/`h` + minW/maxW/minH/maxH on the element (like CSS width/min-width), not in layoutProps.
--
-- Base size on the main axis = preferred size (el:getPreferredSize()). Free space
-- is divided by `grow`; if there is not enough space, it shrinks by `shrink` * base, respecting min/max.
-- On the cross axis, "stretch" (default) only applies if the child does not declare a size on that axis
-- (`w`/`h` on the element; number or "auto").
local prefix = (...):match("^(.*)%.[^.]+$")
local Layout = require(prefix .. ".base")
local C = require(prefix .. ".constraints")

---Flex engine options.
---@class GUI.FlexOptions
---@field direction? "row"|"column"
---@field gap? number
---@field padding? GUI.Insets
---@field justify? "start"|"center"|"end"|"between"|"around"
---@field align? "start"|"center"|"end"|"stretch"
---@field wrap? boolean|"nowrap"|"wrap" breaks into new rows (or columns) when it does not fit
---@field crossGap? number space between rows with wrap (default: `gap`)
---@field alignContent? "start"|"center"|"end"|"stretch" position of the rows on the cross axis (wrap)

---Basic flex (with optional wrap), inspired by CSS.
---@class GUI.Flex : GUI.Layout, GUI.FlexOptions
---@field new fun(opts?: GUI.FlexOptions): GUI.Flex
local Flex = Layout:extend()
local EMPTY = Layout.EMPTY

-- ---------------------------------------------------------------------------
-- Pools and scratch tables to eliminate GC allocations during layout
-- ---------------------------------------------------------------------------

local itemPool = {}
local itemPoolN = 0

local function acquireItem()
    if itemPoolN > 0 then
        local it = itemPool[itemPoolN]
        itemPool[itemPoolN] = nil
        itemPoolN = itemPoolN - 1
        return it
    end
    return {}
end

local function releaseItems(items, count)
    for i = 1, count do
        local it = items[i]
        items[i] = nil
        if it then
            it.el = nil
            it.lp = nil
            itemPoolN = itemPoolN + 1
            itemPool[itemPoolN] = it
        end
    end
end

local arrayPool = {}
local arrayPoolN = 0

local function acquireArray()
    if arrayPoolN > 0 then
        local arr = arrayPool[arrayPoolN]
        arrayPool[arrayPoolN] = nil
        arrayPoolN = arrayPoolN - 1
        return arr
    end
    return {}
end

local function releaseArray(arr)
    for i = 1, #arr do arr[i] = nil end
    arrayPoolN = arrayPoolN + 1
    arrayPool[arrayPoolN] = arr
end

local scratchActive = {}
local scratchNext = {}

-- Distributes `remaining` (>0 grows, <0 shrinks) among the items, freezing those that
-- hit min/max and redistributing the leftover.
-- `row and a or b` would fall to `b` when `a` is nil; hence an explicit selector.
local function pick(cond, a, b)
    if cond then return a end
    return b
end

local function distribute(items, remaining, growing)
    local active = scratchActive
    local activeN = 0
    for _, it in ipairs(items) do
        it.weight = growing and it.grow or (it.shrink * it.basis)
        if it.weight > 0 then
            activeN = activeN + 1
            active[activeN] = it
        end
    end
    for i = activeN + 1, #active do active[i] = nil end

    while activeN > 0 and math.abs(remaining) > 1e-6 do
        local sum = 0
        for i = 1, activeN do sum = sum + active[i].weight end
        if sum <= 0 then break end

        local used = 0
        local nextActive = (active == scratchActive) and scratchNext or scratchActive
        local nextN = 0

        for i = 1, activeN do
            local it = active[i]
            local want = it.size + remaining * it.weight / sum
            local got = C.clamp(want, it.min, it.max)
            used = used + (got - it.size)
            it.size = got
            if got == want then
                nextN = nextN + 1
                nextActive[nextN] = it
            end
        end
        for i = nextN + 1, #nextActive do nextActive[i] = nil end

        remaining = remaining - used
        if nextN == activeN then break end
        active, activeN = nextActive, nextN
    end

    for i = 1, #scratchActive do scratchActive[i] = nil end
    for i = 1, #scratchNext do scratchNext[i] = nil end
end

-- Positions a row (already measured items) on the main and cross axes.
-- `cstart`/`csize`: start and size of the row on the cross axis.
function Flex:placeLine(line, row, mainStart, avail, cstart, csize)
    local n = #line
    local gap = self.gap or 0
    local used = gap * (n - 1)
    for _, it in ipairs(line) do used = used + it.basis + it.mStart + it.mEnd end

    local free = avail - used
    if free > 0 then distribute(line, free, true)
    elseif free < 0 then distribute(line, free, false) end

    -- Leftover after growing (or none, if there was overflow): feeds justify.
    local left = avail - gap * (n - 1)
    for _, it in ipairs(line) do left = left - it.size - it.mStart - it.mEnd end
    left = math.max(left, 0)

    local justify = self.justify or "start"
    local offset, step = 0, gap
    if justify == "center" then offset = left / 2
    elseif justify == "end" then offset = left
    elseif justify == "between" then if n > 1 then step = gap + left / (n - 1) end
    elseif justify == "around" then
        local s = left / n
        offset, step = s / 2, gap + s
    end

    local pos = mainStart + offset
    for _, it in ipairs(line) do
        local lp = it.lp
        local align = lp.alignSelf or self.align or "stretch"
        local crossProp = pick(row, it.el:declaredHeight(), it.el:declaredWidth())
        local cmin, cmax = pick(row, it.el.minH, it.el.minW), pick(row, it.el.maxH, it.el.maxW)
        local s = it.cross
        if align == "stretch" and crossProp == nil then
            s = csize - it.cStart - it.cEnd
        end
        s = math.max(C.clamp(s, cmin, cmax), 0)

        local cpos = cstart + it.cStart
        if align == "center" then
            cpos = cstart + (csize - s - it.cStart - it.cEnd) / 2 + it.cStart
        elseif align == "end" then
            cpos = cstart + csize - s - it.cEnd
        end

        pos = pos + it.mStart
        if row then Layout.place(it.el, pos, cpos, it.size, s)
        else Layout.place(it.el, cpos, pos, s, it.size) end
        pos = pos + it.size + it.mEnd + step
    end
end

-- Measures the children (base on the main axis, size on the cross axis, margins).
-- `stretchW`: available cross width in a column. Items that will be stretched receive that
-- width before measuring, so that the content height that depends on it (Label with `wrap`)
-- already comes out right on the first pass, and not only on the next relayout (the width is restored afterwards).
local function buildItems(els, row, stretchW, align, out)
    local items = out or acquireArray()
    for i, el in ipairs(els) do
        local lp = el.layoutProps or EMPTY
        local ml, mt, mr, mb = Layout.margins(el, lp)
        local oldW
        if stretchW and stretchW > 0 and el:declaredWidth() == nil and (lp.alignSelf or align or "stretch") == "stretch" then
            oldW, el.w = el.w, math.max(stretchW - ml - mr, 0)
        end
        local pw, ph = el:getPreferredSize()
        -- Only during measurement: `place` needs to see the size change to invalidate the item's layout.
        if oldW then el.w = oldW end
        local it = acquireItem()
        it.el = el
        it.lp = lp
        it.basis = row and pw or ph
        it.cross = row and ph or pw
        it.grow = lp.grow or 0
        it.shrink = lp.shrink or 1
        it.min = math.max(pick(row, el.minW, el.minH) or 0, 0)
        it.max = pick(row, el.maxW, el.maxH)
        it.mStart = row and ml or mt
        it.mEnd = row and mr or mb
        it.cStart = row and mt or ml
        it.cEnd = row and mb or mr
        it.size = it.basis
        items[i] = it
    end
    for i = #els + 1, #items do items[i] = nil end
    return items
end

-- Splits the items into rows. Without wrap (or unknown avail) there is a single row.
-- An item that does not fit alone goes on its own row.
local function splitLines(items, avail, gap, wrap)
    if not wrap then
        local lines = acquireArray()
        lines[1] = items
        return lines
    end
    local lines = acquireArray()
    local line = acquireArray()
    local used = 0
    for _, it in ipairs(items) do
        local size = it.basis + it.mStart + it.mEnd
        if #line > 0 and used + gap + size > avail then
            lines[#lines + 1] = line
            line = acquireArray()
            used = 0
        end
        used = used + (#line > 0 and gap or 0) + size
        line[#line + 1] = it
    end
    if #line > 0 then lines[#lines + 1] = line
    else releaseArray(line) end
    return lines
end

local function lineCross(line)
    local c = 0
    for _, it in ipairs(line) do c = math.max(c, it.cross + it.cStart + it.cEnd) end
    return c
end

---@param container GUI.Element
function Flex:apply(container)
    local els = Layout.items(container, acquireArray())
    local nEls = #els
    if nEls == 0 then
        releaseArray(els)
        return
    end

    local row = self.direction ~= "column"
    local pl, pt, pr, pb = Layout.boxInsets(container, self.padding)
    local gap = self.gap or 0
    local avail = row and (container.w - pl - pr) or (container.h - pt - pb)
    local crossAvail = row and (container.h - pt - pb) or (container.w - pl - pr)
    local mainStart, crossStart = row and pl or pt, row and pt or pl

    local items = buildItems(els, row, not row and crossAvail or nil, self.align, acquireArray())
    local wrap = self.wrap == true or self.wrap == "wrap"
    if not wrap then
        self:placeLine(items, row, mainStart, avail, crossStart, crossAvail)
        releaseItems(items, nEls)
        releaseArray(items)
        releaseArray(els)
        return
    end

    local lines = splitLines(items, avail, gap, true)
    local crossGap = self.crossGap or gap
    local sizes, total = acquireArray(), crossGap * (#lines - 1)
    for i, line in ipairs(lines) do
        sizes[i] = lineCross(line)
        total = total + sizes[i]
    end

    local extra = math.max(crossAvail - total, 0)
    local content = self.alignContent or "start"
    local pos, add = crossStart, 0
    if content == "center" then pos = pos + extra / 2
    elseif content == "end" then pos = pos + extra
    elseif content == "stretch" then add = extra / #lines end

    for i, line in ipairs(lines) do
        local size = sizes[i] + add
        self:placeLine(line, row, mainStart, avail, pos, size)
        pos = pos + size + crossGap
        releaseArray(line)
    end
    releaseArray(sizes)
    releaseArray(lines)
    releaseItems(items, nEls)
    releaseArray(items)
    releaseArray(els)
end

---@param container GUI.Element
---@return number w
---@return number h
function Flex:measure(container)
    local els = Layout.items(container, acquireArray())
    local nEls = #els
    local row = self.direction ~= "column"
    local pl, pt, pr, pb = Layout.boxInsets(container, self.padding)
    local gap = self.gap or 0
    local items = buildItems(els, row, not row and (container.w - pl - pr) or nil, self.align, acquireArray())

    local wrap = self.wrap == true or self.wrap == "wrap"
    -- With wrap, the main space is the container's current size (if already known).
    local avail = row and (container.w - pl - pr) or (container.h - pt - pb)
    if wrap and avail <= 0 then wrap = false end

    local lines = splitLines(items, avail, gap, wrap)
    local main, cross = 0, 0
    for _, line in ipairs(lines) do
        local m = gap * math.max(#line - 1, 0)
        for _, it in ipairs(line) do m = m + it.basis + it.mStart + it.mEnd end
        main = math.max(main, m)
        cross = cross + lineCross(line)
        if wrap then releaseArray(line) end
    end
    if #lines > 1 then cross = cross + (self.crossGap or gap) * (#lines - 1) end
    releaseArray(lines)
    releaseItems(items, nEls)
    releaseArray(items)
    releaseArray(els)

    if row then return main + pl + pr, cross + pt + pb end
    return cross + pl + pr, main + pt + pb
end

return Flex
