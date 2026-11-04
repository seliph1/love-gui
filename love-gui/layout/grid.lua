-- Simple grid of rows and columns.
--
-- Engine options: columns, rows (lists of tracks), gap, colGap, rowGap, padding.
-- Track: number (px), "auto" (largest preferred size of the cells) or "Nfr" (fraction of the
-- remaining space). `columns` defaults to {"1fr"}; rows beyond `rows` are "auto".
-- children's layoutProps: col, row (1-based), colSpan, rowSpan, margin, halign/valign
-- ("stretch" default|"start"|"center"|"end"). Size: `w`/`h`/min/max on the element.
--
-- Children without col/row are placed in the first free cell (reading order, filling
-- holes). Children with span > 1 do not contribute to "auto" tracks. If the container is measured
-- ("auto"), "fr" tracks are worth the largest preferred size of their children.
local prefix = (...):match("^(.*)%.[^.]+$")
local Layout = require(prefix .. ".base")
local C = require(prefix .. ".constraints")

---Grid engine options. Track: number (px), `"auto"` or `"Nfr"`.
---@class GUI.GridOptions
---@field columns? (number|string)[]      # default `{ "1fr" }`
---@field rows? (number|string)[]
---@field gap? number
---@field colGap? number
---@field rowGap? number
---@field padding? GUI.Insets

---Simple grid of rows and columns.
---@class GUI.Grid : GUI.Layout, GUI.GridOptions
---@field new fun(opts?: GUI.GridOptions): GUI.Grid
local Grid = Layout:extend()
local EMPTY = Layout.EMPTY

local function parseTrack(spec)
    if type(spec) == "number" then return "px", spec end
    if spec == "auto" or spec == nil then return "auto", 0 end
    local fr = type(spec) == "string" and spec:match("^([%d%.]+)fr$")
    assert(fr, "grid: invalid track " .. tostring(spec))
    return "fr", tonumber(fr)
end

-- Positions each item at (row, col, rowSpan, colSpan). Returns the number of rows.
local function place(items, ncols)
    local occ, nrows = {}, 0
    -- Fully occupied rows never receive another item: `used[r]` counts the occupied
    -- cells and `firstOpen` is the first row with a vacancy. Without this, each item with no fixed
    -- row would re-examine the grid from the start (quadratic cost).
    local used, firstOpen = {}, 1
    local function free(r, c, rs, cs)
        for rr = r, r + rs - 1 do
            local line = occ[rr]
            if line then
                for cc = c, c + cs - 1 do if line[cc] then return false end end
            end
        end
        return true
    end
    for _, it in ipairs(items) do
        local lp = it.lp
        it.cs = math.max(1, math.min(lp.colSpan or 1, ncols))
        it.rs = math.max(1, lp.rowSpan or 1)
        local r, c
        local lastCol = ncols - it.cs + 1
        local r0 = lp.row or firstOpen
        local rEnd = lp.row or math.huge
        local c0 = lp.col and math.min(lp.col, lastCol) or 1
        local cEnd = lp.col and c0 or lastCol
        local rr = r0
        while rr <= rEnd and not r do
            for cc = c0, cEnd do
                if free(rr, cc, it.rs, it.cs) then r, c = rr, cc; break end
            end
            rr = rr + 1
        end
        r = r or r0 -- fixed position already taken: overlaps
        c = c or c0
        it.row, it.col = r, c
        for y = r, r + it.rs - 1 do
            local line = occ[y]
            if not line then line = {}; occ[y] = line end
            local n = used[y] or 0
            for x = c, c + it.cs - 1 do
                if not line[x] then line[x] = true; n = n + 1 end
            end
            used[y] = n
        end
        while (used[firstOpen] or 0) >= ncols do firstOpen = firstOpen + 1 end
        nrows = math.max(nrows, r + it.rs - 1)
    end
    return nrows
end

-- Size of each track. `avail == nil` => measurement mode (fr = largest preferred).
local function sizeTracks(specs, count, prefs, avail, gap)
    local sizes, frTotal, fixed = {}, 0, gap * math.max(count - 1, 0)
    local kinds, vals = {}, {}
    for i = 1, count do
        kinds[i], vals[i] = parseTrack(specs[i])
        if kinds[i] == "px" then sizes[i] = vals[i]
        elseif kinds[i] == "auto" or not avail then sizes[i] = prefs[i] or 0
        else sizes[i] = 0; frTotal = frTotal + vals[i] end
        if kinds[i] ~= "fr" or not avail then fixed = fixed + sizes[i] end
    end
    if avail and frTotal > 0 then
        local share = math.max(avail - fixed, 0) / frTotal
        for i = 1, count do
            if kinds[i] == "fr" then sizes[i] = share * vals[i] end
        end
    end
    return sizes
end

local function span(sizes, from, count, gap)
    local s = gap * math.max(count - 1, 0)
    for i = from, from + count - 1 do s = s + (sizes[i] or 0) end
    return s
end

-- Start position of each track (accumulated once; avoids summing from the first one per item).
local function offsets(sizes, count, gap)
    local out, o = {}, 0
    for i = 1, count do
        out[i] = o
        o = o + sizes[i] + gap
    end
    return out
end

local function collect(self, container)
    local items = {}
    for i, el in ipairs(Layout.items(container)) do
        local lp = el.layoutProps or EMPTY
        local ml, mt, mr, mb = Layout.margins(el, lp)
        local pw, ph = el:getPreferredSize()
        items[i] = { el = el, lp = lp, pw = pw + ml + mr, ph = ph + mt + mb,
                     ml = ml, mt = mt, mr = mr, mb = mb, rawW = pw, rawH = ph }
    end
    local ncols = math.max(#(self.columns or EMPTY), 1)
    local nrows = place(items, ncols)
    nrows = math.max(nrows, #(self.rows or EMPTY))
    local colPref, rowPref = {}, {}
    for _, it in ipairs(items) do
        if it.cs == 1 then colPref[it.col] = math.max(colPref[it.col] or 0, it.pw) end
        if it.rs == 1 then rowPref[it.row] = math.max(rowPref[it.row] or 0, it.ph) end
    end
    return items, ncols, nrows, colPref, rowPref
end

local function resolveAlign(a, size, cell, fixedSize)
    -- Returns offset and size inside the cell.
    if a == "stretch" and not fixedSize then return 0, cell end
    if a == "center" then return (cell - size) / 2, size end
    if a == "end" then return cell - size, size end
    return 0, size
end

---@param container GUI.Element
function Grid:apply(container)
    local items, ncols, nrows, colPref, rowPref = collect(self, container)
    if #items == 0 then return end
    local pl, pt, pr, pb = Layout.boxInsets(container, self.padding)
    local cg = self.colGap or self.gap or 0
    local rg = self.rowGap or self.gap or 0
    local cols = sizeTracks(self.columns or { "1fr" }, ncols, colPref, container.w - pl - pr, cg)
    local rows = sizeTracks(self.rows or EMPTY, nrows, rowPref, container.h - pt - pb, rg)

    local colOff, rowOff = offsets(cols, ncols, cg), offsets(rows, nrows, rg)
    for _, it in ipairs(items) do
        local lp = it.lp
        local cx = pl + colOff[it.col]
        local cy = pt + rowOff[it.row]
        local cw = span(cols, it.col, it.cs, cg) - it.ml - it.mr
        local ch = span(rows, it.row, it.rs, rg) - it.mt - it.mb
        local ox, w = resolveAlign(lp.halign or "stretch", it.rawW, cw, it.el:declaredWidth() ~= nil)
        local oy, h = resolveAlign(lp.valign or "stretch", it.rawH, ch, it.el:declaredHeight() ~= nil)
        w, h = math.max(C.width(it.el, w), 0), math.max(C.height(it.el, h), 0)
        Layout.place(it.el, cx + it.ml + ox, cy + it.mt + oy, w, h)
    end
end

---@param container GUI.Element
---@return number w
---@return number h
function Grid:measure(container)
    local _, ncols, nrows, colPref, rowPref = collect(self, container)
    local pl, pt, pr, pb = Layout.boxInsets(container, self.padding)
    local cg = self.colGap or self.gap or 0
    local rg = self.rowGap or self.gap or 0
    local cols = sizeTracks(self.columns or { "1fr" }, ncols, colPref, nil, cg)
    local rows = sizeTracks(self.rows or EMPTY, nrows, rowPref, nil, rg)
    return span(cols, 1, ncols, cg) + pl + pr, span(rows, 1, nrows, rg) + pt + pb
end

return Grid
