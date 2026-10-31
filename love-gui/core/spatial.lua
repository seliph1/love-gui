-- Spatial index (grid hash) of an element's children, to draw and hit-test only
-- those that cross a region (the visible area of a scrollable container with many children).
--
-- Stores *indices* into `children` (not the elements), in parent coordinates (content space):
-- `query(x, y, w, h)` returns the indices that may cross the region, without repeats and in
-- ascending order, i.e. in stacking order. The result is cached until the region changes or
-- the index is rebuilt (`rebuild`), and the returned table is reused: do not keep it.
--
-- Children with `layoutIgnore` (e.g. scrollbars) and those that cover many cells go to the
-- "always" list: they enter every query. Invisible children are not indexed.
-- The index is valid for one state of the children: whoever uses it must discard it (or ignore it) while the
-- layout is dirty, since adding/removing/moving children invalidates the parent's layout.
local Spatial = {}
Spatial.__index = Spatial

local floor, max, min = math.floor, math.max, math.min

local LIMIT = 32767            -- cell indices clamped to [-LIMIT, LIMIT]
local STRIDE = 65536
local MAX_CELLS = 64           -- a child that covers more cells than this goes to "always"

---@param cellSize? number
---@return table
function Spatial.new(cellSize)
    return setmetatable({
        cell = cellSize or 64,
        cells = {}, always = {}, nalways = 0,
        out = {}, n = 0, seen = {}, stamp = 0,
        version = 0,
    }, Spatial)
end

local function cellIndex(self, v)
    return min(max(floor(v / self.cell), -LIMIT), LIMIT)
end

local function key(cx, cy)
    return (cy + LIMIT) * STRIDE + (cx + LIMIT)
end

function Spatial:rebuild(children)
    local cells, always, na = {}, {}, 0
    for i = 1, #children do
        local c = children[i]
        if c.layoutIgnore then
            na = na + 1; always[na] = i
        elseif c.visible then
            local x0, x1 = cellIndex(self, c.x), cellIndex(self, c.x + max(c.w, 1) - 1)
            local y0, y1 = cellIndex(self, c.y), cellIndex(self, c.y + max(c.h, 1) - 1)
            if (x1 - x0 + 1) * (y1 - y0 + 1) > MAX_CELLS then
                na = na + 1; always[na] = i
            else
                for cy = y0, y1 do
                    for cx = x0, x1 do
                        local k = key(cx, cy)
                        local list = cells[k]
                        if list then list[#list + 1] = i else cells[k] = { i } end
                    end
                end
            end
        end
    end
    self.cells, self.always, self.nalways = cells, always, na
    self.version = self.version + 1
    self._qx = nil -- invalidates the cache
end

-- Indices of the children that may cross [x, x+w) x [y, y+h): returns (list, count).
function Spatial:query(x, y, w, h)
    if self._qx == x and self._qy == y and self._qw == w and self._qh == h then
        return self.out, self.n
    end
    self._qx, self._qy, self._qw, self._qh = x, y, w, h

    local out, seen = self.out, self.seen
    local stamp = self.stamp + 1
    self.stamp = stamp
    local n = 0
    for k = 1, self.nalways do
        n = n + 1; out[n] = self.always[k]
    end
    local cells = self.cells
    local x0, x1 = cellIndex(self, x), cellIndex(self, x + max(w, 1) - 1)
    local y0, y1 = cellIndex(self, y), cellIndex(self, y + max(h, 1) - 1)
    for cy = y0, y1 do
        for cx = x0, x1 do
            local list = cells[key(cx, cy)]
            if list then
                for k = 1, #list do
                    local i = list[k]
                    if seen[i] ~= stamp then
                        seen[i] = stamp
                        n = n + 1; out[n] = i
                    end
                end
            end
        end
    end
    for k = n + 1, self.n do out[k] = nil end
    self.n = n
    if n > 1 then table.sort(out) end
    return out, n
end

return Spatial
