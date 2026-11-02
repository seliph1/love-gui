-- 9-patch: draws an image at any size by stretching only the center and the edges;
-- the four corners keep their original size.
--
--   local np = NinePatch.new(image, 4)                       -- same margin on all 4 sides
--   local np = NinePatch.new(image, { 4, 3, 4, 5 })          -- left, top, right, bottom
--   local np = NinePatch.new(image, { left = 4, top = 3, right = 4, bottom = 5 },
--                            { region = { 32, 0, 32, 32 } })  -- sub-region of an atlas
--   local np = NinePatch.new(image, 4, { tile = true })      -- repeat the center instead of stretching it
--   np:draw(x, y, w, h)
--
--- Margins are pixels of the source image. If the destination is smaller than the sum of the margins,
--- they shrink proportionally (there are never inverted quads). For pixel art, use
--- image:setFilter("nearest") and integer positions/sizes. By default edges and center are stretched;
--- `tile = true` repeats the center at its original size (the last repetition is cut off), and
--- `tile = "all"` repeats the edges too, along their long axis. Corners never change.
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
---@field tile boolean|string|nil  # nil/false: stretch; true: tile the center; "all": center and edges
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
--- opts.tile: true repeats the center, "all" also the edges (default: stretch everything).
--- opts.center: "fixed" keeps the center at 1:1 scale (centered, not stretched or tiled); false/"none" omits the center.
---@param image love.Image
---@param margins number|number[]|GUI.InsetsTable  # image pixels
---@param opts? { region?: GUI.Rect, graphics?: table, tile?: boolean|string, center?: boolean|string, wrap?: string|table, wrapX?: string, wrapY?: string }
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

    local imgWrapX, imgWrapY
    if image and type(image.getWrap) == "function" then
        pcall(function() imgWrapX, imgWrapY = image:getWrap() end)
    end

    local wrapX, wrapY
    if opts.wrap then
        if type(opts.wrap) == "table" then
            wrapX = opts.wrap[1] or opts.wrap.x
            wrapY = opts.wrap[2] or opts.wrap.y or wrapX
        elseif type(opts.wrap) == "string" then
            wrapX, wrapY = opts.wrap, opts.wrap
        end
    end
    if not wrapX and imgWrapX and (imgWrapX == "repeat" or imgWrapX == "mirroredrepeat") then
        wrapX = imgWrapX
    end
    if not wrapY and imgWrapY and (imgWrapY == "repeat" or imgWrapY == "mirroredrepeat") then
        wrapY = imgWrapY
    end
    wrapX = opts.wrapX or wrapX or "repeat"
    wrapY = opts.wrapY or wrapY or "repeat"

    local tile = opts.tile
    if tile == nil and (imgWrapX == "repeat" or imgWrapX == "mirroredrepeat") then
        tile = true
    end
    local VALID_TILES = { [true] = true, ["all"] = true, ["repeat"] = true, ["mirroredrepeat"] = true }
    assert(not tile or VALID_TILES[tile], "NinePatch: tile must be true, \"all\", \"repeat\" or \"mirroredrepeat\"")
    if tile == "repeat" then
        tile = true
        wrapX, wrapY = "repeat", "repeat"
    elseif tile == "mirroredrepeat" then
        tile = true
        wrapX, wrapY = "mirroredrepeat", "mirroredrepeat"
    end

    -- Source columns/rows: [start, size]. Cells of size 0 are omitted.
    local cols = { { 0, l }, { l, rw - l - r }, { rw - r, r } }
    local rows = { { 0, t }, { t, rh - t - b }, { rh - b, b } }
    local center = opts.center
    assert(center == nil or center == true or center == false or center == "fixed" or center == "none",
        "NinePatch: center must be nil, true, false, \"fixed\" or \"none\"")
    local cells = {}
    for ri = 1, 3 do
        for ci = 1, 3 do
            local c, rr = cols[ci], rows[ri]
            if c[2] > 0 and rr[2] > 0 then
                local isCenter = (ci == 2 and ri == 2)
                if not (isCenter and (center == false or center == "none")) then
                    local qx, qy = rx + c[1], ry + rr[1]
                    local fixed = isCenter and center == "fixed"
                    cells[#cells + 1] = {
                        ci = ci, ri = ri, sw = c[2], sh = rr[2],
                        quad = gfx.newQuad(qx, qy, c[2], rr[2], iw, ih),
                        -- repeat along an axis the cell would otherwise stretch on
                        tileX = not fixed and (tile and ci == 2 and (ri == 2 or tile == "all")) or false,
                        tileY = not fixed and (tile and ri == 2 and (ci == 2 or tile == "all")) or false,
                        fixed = fixed,
                        qx = qx, qy = qy, partial = {}, -- cut-off repetitions, by size (bounded by the cell size)
                    }
                end
            end
        end
    end

    return setmetatable({
        image = image, gfx = gfx, cells = cells, tile = tile or nil, iw = iw, ih = ih,
        left = l, top = t, right = r, bottom = b,
        sourceWidth = rw, sourceHeight = rh,
        wrapX = wrapX, wrapY = wrapY,
    }, NinePatch)
end

--- Returns the texture wrap modes for horizontal and vertical tiling.
---@return string wrapX
---@return string wrapY
function NinePatch:getWrap()
    return self.wrapX, self.wrapY
end

--- Sets the texture wrap modes ("repeat", "mirroredrepeat", "clamp", "clamptozero").
---@param wrapX string
---@param wrapY? string
---@return self
function NinePatch:setWrap(wrapX, wrapY)
    self.wrapX = wrapX or "repeat"
    self.wrapY = wrapY or self.wrapX
    for _, cell in ipairs(self.cells) do
        cell.tex = nil
        cell.texQuad = nil
    end
    return self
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
local HASH_MULTIPLIER = 4096 -- assumes sub-quad dimension fits within 4096 px

-- Quad of the cell cut to pw x ph source pixels (the last repetition of a tiled cell); cached by size.
local function partialQuad(self, cell, pw, ph)
    if pw == cell.sw and ph == cell.sh then return cell.quad end
    local key = pw * HASH_MULTIPLIER + ph
    local quad = cell.partial[key]
    if not quad then
        quad = self.gfx.newQuad(cell.qx, cell.qy, pw, ph, self.iw, self.ih)
        cell.partial[key] = quad
    end
    return quad
end

-- Copies the cell into its own small canvas with `wrap = repeat`: a quad larger than that texture then
-- repeats it, so a whole tiled area is ONE draw call instead of one per repetition (an atlas region cannot
-- repeat by itself). Done once, on first use. Returns nil when the graphics backend cannot (tests, errors):
-- the caller then draws repetition by repetition.
local function tileTexture(self, cell)
    local tex = cell.tex
    if tex ~= nil then return tex or nil end
    cell.tex = false
    local gfx = self.gfx
    if not (gfx.newCanvas and gfx.push and gfx.pop and gfx.setCanvas and gfx.setBlendMode) then return nil end
    local ok, canvas = pcall(function()
        local c = gfx.newCanvas(cell.sw, cell.sh)
        c:setFilter("nearest", "nearest")
        c:setWrap(self.wrapX or "repeat", self.wrapY or "repeat")
        gfx.push("all") -- keeps canvas, shader, scissor, blend mode and color of the frame being drawn
        local done, err = pcall(function()
            gfx.setCanvas(c)
            gfx.origin()
            gfx.setScissor()
            gfx.setShader()
            gfx.setColor(1, 1, 1, 1)
            gfx.setBlendMode("replace", "premultiplied") -- copy the texels as they are, alpha included
            gfx.clear(0, 0, 0, 0)
            gfx.draw(self.image, cell.quad, 0, 0)
        end)
        gfx.pop()
        if not done then error(err) end
        return c
    end)
    if not ok then return nil end
    cell.tex = canvas
    cell.texQuad = gfx.newQuad(0, 0, cell.sw, cell.sh, cell.sw, cell.sh) -- viewport changed on every draw
    return canvas
end

-- A cell repeated at its original size along the axes it tiles (and stretched along the other).
-- The remainder is cut to whole pixels.
local function drawTiled(self, gfx, cell, x, y, cw, ch)
    local sw, sh = cell.sw, cell.sh
    local tex = tileTexture(self, cell)
    if tex then
        local pw = cell.tileX and math.floor(cw) or sw
        local ph = cell.tileY and math.floor(ch) or sh
        if pw <= 0 or ph <= 0 then return end
        cell.texQuad:setViewport(0, 0, pw, ph, sw, sh)
        gfx.draw(tex, cell.texQuad, x, y, 0, cell.tileX and 1 or cw / sw, cell.tileY and 1 or ch / sh)
        return
    end
    local stepX, stepY = cell.tileX and sw or cw, cell.tileY and sh or ch
    local sx, sy = cell.tileX and 1 or cw / sw, cell.tileY and 1 or ch / sh
    local oy = 0
    while oy < ch do
        local ph = math.min(stepY, ch - oy)
        if cell.tileY then ph = math.floor(ph) end
        if ph <= 0 then break end
        local ox = 0
        while ox < cw do
            local pw = math.min(stepX, cw - ox)
            if cell.tileX then pw = math.floor(pw) end
            if pw <= 0 then break end
            local quad = partialQuad(self, cell, cell.tileX and pw or sw, cell.tileY and ph or sh)
            gfx.draw(self.image, quad, x + ox, y + oy, 0, sx, sy)
            ox = ox + stepX
        end
        oy = oy + stepY
    end
end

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
            if cell.fixed then
                local sx = cw < cell.sw and (cw / cell.sw) or 1
                local sy = ch < cell.sh and (ch / cell.sh) or 1
                local scale = math.min(sx, sy)
                local drawW = cell.sw * scale
                local drawH = cell.sh * scale
                local cx = dx[cell.ci] + math.floor((cw - drawW) / 2)
                local cy = dy[cell.ri] + math.floor((ch - drawH) / 2)
                gfx.draw(image, cell.quad, cx, cy, 0, scale, scale)
            elseif cell.tileX or cell.tileY then
                drawTiled(self, gfx, cell, dx[cell.ci], dy[cell.ri], cw, ch)
            else
                gfx.draw(image, cell.quad, dx[cell.ci], dy[cell.ri], 0, cw / cell.sw, ch / cell.sh)
            end
        end
    end
end

return NinePatch
