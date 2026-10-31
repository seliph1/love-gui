-- 9-patch: draws an image at any size by stretching only the center and the edges;
-- the four corners keep their original size.
--
--   local np = NinePatch.new(image, 4)                       -- same margin on all 4 sides
--   local np = NinePatch.new(image, { 4, 3, 4, 5 })          -- left, top, right, bottom
--   local np = NinePatch.new(image, { left = 4, top = 3, right = 4, bottom = 5 },
--                            { region = { 32, 0, 32, 32 } })  -- sub-region of an atlas
--   np:draw(x, y, w, h)
--
--- Margins are pixels of the source image. If the destination is smaller than the sum of the margins,
--- they shrink proportionally (there are never inverted quads). For pixel art, use
--- image:setFilter("nearest") and integer positions/sizes. No tiling mode: edges
--- and center are stretched.
---Image drawable at any size by stretching only the center and the edges.
---@class GUI.NinePatch
---@field left number
---@field top number
---@field right number
---@field bottom number
---@field sourceWidth number
---@field sourceHeight number
---@field image love.Image
---@field gfx table
---@field cells table
local NinePatch = {}
NinePatch.__index = NinePatch

local function readMargins(m)
    if type(m) == "number" then return m, m, m, m end
    assert(type(m) == "table", "NinePatch: margins must be a number or a table")
    if m.left or m.top or m.right or m.bottom then
        return m.left or 0, m.top or 0, m.right or 0, m.bottom or 0
    end
    return m[1] or 0, m[2] or 0, m[3] or 0, m[4] or 0
end

--- opts.region = {x, y, w, h}: sub-rectangle of the image (default: the whole image).
--- opts.graphics: replacement for love.graphics (for tests).
---@param image love.Image
---@param margins number|number[]|GUI.InsetsTable  # image pixels
---@param opts? { region?: GUI.Rect, graphics?: table }
---@return GUI.NinePatch
function NinePatch.new(image, margins, opts)
    opts = opts or {}
    local gfx = opts.graphics or love.graphics
    local iw, ih = image:getWidth(), image:getHeight()
    local rx, ry, rw, rh = 0, 0, iw, ih
    if opts.region then rx, ry, rw, rh = opts.region[1], opts.region[2], opts.region[3], opts.region[4] end
    assert(rx >= 0 and ry >= 0 and rw > 0 and rh > 0 and rx + rw <= iw and ry + rh <= ih,
        "NinePatch: region outside the image")

    local l, t, r, b = readMargins(margins)
    assert(l >= 0 and t >= 0 and r >= 0 and b >= 0, "NinePatch: negative margins")
    assert(l + r <= rw and t + b <= rh, "NinePatch: margins larger than the image")

    -- Source columns/rows: [start, size]. Cells of size 0 are omitted.
    local cols = { { 0, l }, { l, rw - l - r }, { rw - r, r } }
    local rows = { { 0, t }, { t, rh - t - b }, { rh - b, b } }
    local cells = {}
    for ri = 1, 3 do
        for ci = 1, 3 do
            local c, rr = cols[ci], rows[ri]
            if c[2] > 0 and rr[2] > 0 then
                cells[#cells + 1] = {
                    ci = ci, ri = ri, sw = c[2], sh = rr[2],
                    quad = gfx.newQuad(rx + c[1], ry + rr[1], c[2], rr[2], iw, ih),
                }
            end
        end
    end

    return setmetatable({
        image = image, gfx = gfx, cells = cells,
        left = l, top = t, right = r, bottom = b,
        sourceWidth = rw, sourceHeight = rh,
    }, NinePatch)
end

--- Minimum size at which the margins do not yet shrink.
---@return number w
---@return number h
function NinePatch:getMinSize()
    return self.left + self.right, self.top + self.bottom
end

---@return number left
---@return number top
---@return number right
---@return number bottom
function NinePatch:getMargins()
    return self.left, self.top, self.right, self.bottom
end

-- Splits `total` into (start, middle, end) given the sizes `a` and `c` of the ends.
local function split(total, a, c)
    local sum = a + c
    if total >= sum then return a, total - sum, c end
    if sum == 0 then return 0, total, 0 end
    local k = total / sum -- shrinks the ends proportionally; the middle disappears
    return a * k, 0, c * k
end

local DX, DW, DY, DH = {}, {}, {}, {}

--- Draws at (x, y, w, h). `gfx` optional (default: the constructor's). The current color
--- love.graphics (setColor) modulates the image.
---@param x number
---@param y number
---@param w number
---@param h number
---@param gfx? table
function NinePatch:draw(x, y, w, h, gfx)
    if w <= 0 or h <= 0 then return end
    gfx = gfx or self.gfx
    local image = self.image
    local c1, c2, c3 = split(w, self.left, self.right)
    local r1, r2, r3 = split(h, self.top, self.bottom)
    -- reused buffers: draw is not reentrant and runs hundreds of times per frame
    local dx, dw, dy, dh = DX, DW, DY, DH
    dx[1], dx[2], dx[3] = x, x + c1, x + c1 + c2
    dw[1], dw[2], dw[3] = c1, c2, c3
    dy[1], dy[2], dy[3] = y, y + r1, y + r1 + r2
    dh[1], dh[2], dh[3] = r1, r2, r3
    for _, cell in ipairs(self.cells) do
        local cw, ch = dw[cell.ci], dh[cell.ri]
        if cw > 0 and ch > 0 then
            gfx.draw(image, cell.quad, dx[cell.ci], dy[cell.ri], 0, cw / cell.sw, ch / cell.sh)
        end
    end
end

return NinePatch
