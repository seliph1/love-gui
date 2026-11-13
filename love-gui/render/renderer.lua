-- Renderer: drawing primitives, nested clipping stack and graphics-state control.
--
-- Per-frame use: r:begin() ... r:finish().
--   * begin/finish save and restore the application's color, line width, font and scissor.
--     A scissor already active at begin becomes the outer clip (the GUI never draws outside it).
--   * Before each drawSelf, Element:draw calls r:resetState(): white color, line 1 and the
--     original font — so an element does not inherit what the previous one left configured.
--   * Clipping uses love.graphics.setScissor (axis-aligned rectangles, in
--     screen coordinates). That is why the GUI does not use love.graphics.translate/scale.
local prefix = (...):match("^(.*)%.[^.]+$")
local Text = require(prefix .. ".text")
local Icons = require(prefix .. ".icons")

---Drawing primitives with a clipping stack and graphics-state control.
---Colors are `{ r, g, b [, a] }`; `nil` keeps the current color.
---@class GUI.Renderer
---@field gfx table                   # love.graphics (or a replacement)
---@field text GUI.TextCache
---@field alpha number                # opacidade acumulada (Element.opacity)
---@field focusEl GUI.Element|nil     # element that draws the focus indicator
---@field cx number[]                 # clip stack (parallel arrays)
---@field cy number[]
---@field cw number[]
---@field ch number[]
---@field n integer                   # current stack depth
---@field baseN integer
---@field meshes table|nil            # gradient cache (start color -> end color -> mesh)
---@field saved table|nil
---@field _savedState table
---@field iconCache table            # icon textures and quads (render/icons.lua)
---@field scale number                # global drawing scale (default 1)
---@field maskCache table|nil         # images of `Renderer:mask` (rows -> Image)
---@field maskFlat table|nil          # fallback rows of `Renderer:mask` without images
---@field maskPalette table|nil
---@field textBatches table|nil       # laid-out text (font -> string -> wrap -> align -> batch)
---@field textBatchCount integer|nil
local Renderer = {}
Renderer.__index = Renderer

--- opts.graphics: replacement for love.graphics (for tests).
---@param opts? { graphics?: table, scale?: number, fontFallbacks?: any, fallbacks?: any }
---@return GUI.Renderer
function Renderer.new(opts)
    opts = opts or {}
    local gfx = opts.graphics or love.graphics
    return setmetatable({
        gfx = gfx,
        text = Text.new(gfx, opts.fontFallbacks or opts.fallbacks),
        scale = opts.scale or 1,
        -- clip stack (parallel arrays, no allocation per push)
        cx = {}, cy = {}, cw = {}, ch = {}, n = 0, baseN = 0,
        _savedState = {},
        saved = nil,
        iconCache = {}, -- textures and quads of render/icons.lua
        alpha = 1, -- accumulated opacity (Element.opacity), multiplies the alpha of every color
    }, Renderer)
end

function Renderer:setScale(s)
    self.scale = (type(s) == "number" and s > 0) and s or 1
    return self
end

---------------------------------------------------------------------------
-- Frame cycle and state
---------------------------------------------------------------------------

function Renderer:begin()
    local gfx = self.gfx
    local s = self._savedState
    s.r, s.g, s.b, s.a = gfx.getColor()
    s.lineWidth = gfx.getLineWidth()
    s.font = gfx.getFont()
    s.sx, s.sy, s.sw, s.sh = gfx.getScissor()
    self.saved = s
    self.n, self.baseN = 0, 0
    self.alpha = 1
    local scale = self.scale or 1
    if scale ~= 1 and gfx.push and gfx.scale then
        gfx.push()
        gfx.scale(scale, scale)
        self._scaled = true
    else
        self._scaled = false
    end
    if s.sx then
        local is = 1 / scale
        self.cx[1], self.cy[1], self.cw[1], self.ch[1] = s.sx * is, s.sy * is, s.sw * is, s.sh * is
        self.n, self.baseN = 1, 1
    end
end

function Renderer:finish()
    local s, gfx = self.saved, self.gfx
    if not s then return end
    if self._scaled and gfx.pop then
        gfx.pop()
        self._scaled = false
    end
    gfx.setScissor(s.sx, s.sy, s.sw, s.sh) -- no arguments (nil) disables the scissor
    gfx.setColor(s.r, s.g, s.b, s.a)
    gfx.setLineWidth(s.lineWidth)
    gfx.setFont(s.font)
    self.n, self.baseN, self.saved = 0, 0, nil
end

function Renderer:resetState()
    local gfx, s = self.gfx, self.saved
    gfx.setColor(1, 1, 1, self.alpha)
    gfx.setLineWidth(1)
    if s then gfx.setFont(s.font) end
end

---------------------------------------------------------------------------
-- Clipping aninhado
---------------------------------------------------------------------------

--- Pushes the clip (x, y, w, h) intersected with the current clip and activates it.
--- Returns false if the intersection is empty (nothing will be drawn). Every pushClip must
--- have a matching popClip, even when it returns false.
---Pushes a clip (intersection with the current one). Returns false if the result is empty
---(call `popClip` anyway).
---@param x number
---@param y number
---@param w number
---@param h number
---@return boolean visible
function Renderer:pushClip(x, y, w, h)
    local n = self.n
    if n > 0 then
        local px, py = self.cx[n], self.cy[n]
        local x2 = math.min(x + w, px + self.cw[n])
        local y2 = math.min(y + h, py + self.ch[n])
        x, y = math.max(x, px), math.max(y, py)
        w, h = x2 - x, y2 - y
    end
    local empty = w <= 0 or h <= 0
    if empty then w, h = 0, 0 end
    n = n + 1
    self.n = n
    self.cx[n], self.cy[n], self.cw[n], self.ch[n] = x, y, w, h
    local s = self.scale or 1
    if s == 1 then
        self.gfx.setScissor(x, y, w, h)
    else
        self.gfx.setScissor(math.floor(x * s), math.floor(y * s), math.ceil(w * s), math.ceil(h * s))
    end
    return not empty
end

function Renderer:popClip()
    local n = self.n
    if n <= self.baseN then return end
    n = n - 1
    self.n = n
    if n > 0 then
        local s = self.scale or 1
        local x, y, w, h = self.cx[n], self.cy[n], self.cw[n], self.ch[n]
        if s == 1 then
            self.gfx.setScissor(x, y, w, h)
        else
            self.gfx.setScissor(math.floor(x * s), math.floor(y * s), math.ceil(w * s), math.ceil(h * s))
        end
    else
        self.gfx.setScissor()
    end
end

--- Current clip: x, y, w, h — or nil if there is no clip.
---@return number? x
---@return number? y
---@return number? w
---@return number? h
function Renderer:getClip()
    local n = self.n
    if n == 0 then return nil end
    return self.cx[n], self.cy[n], self.cw[n], self.ch[n]
end

--- Does the rectangle touch the visible region? Rectangles with no area are never discarded.
---@param x number
---@param y number
---@param w number
---@param h number
---@return boolean
function Renderer:isVisible(x, y, w, h)
    local n = self.n
    if n == 0 or w <= 0 or h <= 0 then return true end
    local px, py = self.cx[n], self.cy[n]
    return x < px + self.cw[n] and x + w > px and y < py + self.ch[n] and y + h > py
end

--- Runs `draw` with `target` as the render target, cleared and isolated from the frame in progress:
--- empty clip stack, no scissor or shader, full opacity, default blending and only the renderer scale
--- as the transform. Clips pushed inside `draw` are relative to the target. Everything is restored
--- afterwards. The result has premultiplied alpha: draw it with the "premultiplied" alpha mode.
---@param target love.Canvas
---@param draw fun()
function Renderer:renderTo(target, draw)
    local gfx = self.gfx
    local cx, cy, cw, ch = self.cx, self.cy, self.cw, self.ch
    local n, baseN, alpha = self.n, self.baseN, self.alpha
    self.cx, self.cy, self.cw, self.ch = {}, {}, {}, {}
    self.n, self.baseN, self.alpha = 0, 0, 1

    gfx.push("all")
    gfx.setCanvas(target)
    gfx.origin()
    gfx.setScissor()
    gfx.setShader()
    gfx.setBlendMode("alpha")
    gfx.clear(0, 0, 0, 0)
    local scale = self.scale or 1
    if scale ~= 1 then gfx.scale(scale, scale) end
    self:resetState()
    draw()
    gfx.pop()

    self.cx, self.cy, self.cw, self.ch = cx, cy, cw, ch
    self.n, self.baseN, self.alpha = n, baseN, alpha
end

---------------------------------------------------------------------------
-- Primitives. `color` = { r, g, b [, a] }; nil keeps the current color.
---------------------------------------------------------------------------

local WHITE = { 1, 1, 1 }

local function setColor(gfx, c, alpha)
    if c then gfx.setColor(c[1], c[2], c[3], (c[4] or 1) * alpha) end
end

---@param x number
---@param y number
---@param w number
---@param h number
---@param color? GUI.Color
---@param radius? number
function Renderer:rect(x, y, w, h, color, radius)
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    gfx.rectangle("fill", x, y, w, h, radius, radius)
end

--- Border drawn inward from (x, y, w, h), with `width` thickness (default 1).
---@param x number
---@param y number
---@param w number
---@param h number
---@param color? GUI.Color
---@param width? number
---@param radius? number
function Renderer:border(x, y, w, h, color, width, radius)
    local gfx = self.gfx
    width = width or 1
    local half = width / 2
    setColor(gfx, color, self.alpha)
    gfx.setLineWidth(width)
    gfx.rectangle("line", x + half, y + half, w - width, h - width, radius, radius)
end

--- Polyline through the points `{ x1, y1, x2, y2, ... }` (at least two points) with thickness `width`.
---@param points number[]
---@param color? GUI.Color
---@param width? number
function Renderer:line(points, color, width)
    if #points < 4 then return end
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    gfx.setLineWidth(width or 1)
    gfx.line(points)
end

--- Filled circle of radius `radius` centered at (cx, cy); with `lineWidth`, outline only.
---@param cx number
---@param cy number
---@param radius number
---@param color? GUI.Color
---@param lineWidth? number
function Renderer:circle(cx, cy, radius, color, lineWidth)
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    if lineWidth then
        gfx.setLineWidth(lineWidth)
        gfx.circle("line", cx, cy, radius)
    else
        gfx.circle("fill", cx, cy, radius)
    end
end

--- Filled polygon through vertices `{ x1, y1, x2, y2, ... }`; with `lineWidth`, outline only.
---@param points number[]
---@param color? GUI.Color
---@param lineWidth? number
function Renderer:polygon(points, color, lineWidth)
    if #points < 6 then return end
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    if lineWidth then
        gfx.setLineWidth(lineWidth)
        gfx.polygon("line", points)
    else
        gfx.polygon("fill", points)
    end
end

--- Filled arc (pie or open); with `lineWidth`, outline only.
---@param cx number
---@param cy number
---@param radius number
---@param a1 number
---@param a2 number
---@param color? GUI.Color
---@param lineWidth? number
---@param arctype? "pie"|"open"|"closed"
function Renderer:arc(cx, cy, radius, a1, a2, color, lineWidth, arctype)
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    if lineWidth then
        gfx.setLineWidth(lineWidth)
        gfx.arc("line", arctype or "open", cx, cy, radius, a1, a2)
    else
        gfx.arc("fill", arctype or "pie", cx, cy, radius, a1, a2)
    end
end

---------------------------------------------------------------------------
-- Pixel art, gradients and dashed outlines (neutral primitives, used by the themes)
---------------------------------------------------------------------------

local bitmapRunsCache = setmetatable({}, { __mode = "k" })

local function getRuns(rows)
    local cached = bitmapRunsCache[rows]
    if cached then return cached end
    cached = {}
    for ry = 1, #rows do
        local row = rows[ry]
        local n = #row
        local i = 1
        while i <= n do
            local b = row:byte(i)
            local j = i
            while j < n and row:byte(j + 1) == b do j = j + 1 end
            if b ~= 46 then -- '.'
                cached[#cached + 1] = { i - 1, ry - 1, j - i + 1, string.char(b) }
            end
            i = j + 1
        end
    end
    bitmapRunsCache[rows] = cached
    return cached
end

--- Pixel art: `rows` is a list of strings; each character (except ".") picks the color
--- `palette[char]`. Runs of the same character become a single rectangle. (x, y) is the corner
--- superior esquerdo; use coordenadas inteiras.
---@param x number
---@param y number
---@param rows string[]
---@param palette table<string, GUI.Color>
function Renderer:bitmap(x, y, rows, palette)
    local gfx, a = self.gfx, self.alpha
    local runs = getRuns(rows)
    for k = 1, #runs do
        local span = runs[k]
        local c = palette[span[4]]
        if c then
            setColor(gfx, c, a)
            gfx.rectangle("fill", x + span[1], y + span[2], span[3], 1)
        end
    end
end

-- Pixel art in one color (every character except "." is painted): the rows become a white image once
-- (cached per `rows` table, so keep them in a module-level constant) and are drawn tinted, a single draw
-- call and the color stays free (text, disabled, selected...). Without `love.image` (tests), falls back to `bitmap`.
local function maskImage(self, rows)
    local cache = self.maskCache
    if not cache then cache = setmetatable({}, { __mode = "k" }); self.maskCache = cache end
    local img = cache[rows]
    if img == nil then
        img = false
        local gfx = self.gfx
        if love and love.image and gfx.newImage then
            local w = 0
            for i = 1, #rows do w = math.max(w, #rows[i]) end
            local data = love.image.newImageData(w, #rows)
            for ry = 1, #rows do
                local row = rows[ry]
                for rx = 1, #row do
                    if row:sub(rx, rx) ~= "." then data:setPixel(rx - 1, ry - 1, 1, 1, 1, 1) end
                end
            end
            img = gfx.newImage(data)
            img:setFilter("nearest", "nearest")
        end
        cache[rows] = img
    end
    return img
end

--- Single-color pixel art: like `bitmap`, but every character except "." takes `color`, and it is drawn
--- from a cached image. `rows` should be a constant table (it is the cache key). Use integer coordinates.
---@param x number
---@param y number
---@param rows string[]
---@param color GUI.Color
function Renderer:mask(x, y, rows, color)
    local img = maskImage(self, rows)
    if not img then
        local pal = self.maskPalette
        if not pal then pal = { X = false }; self.maskPalette = pal end
        pal.X = color
        local flats = self.maskFlat
        if not flats then flats = setmetatable({}, { __mode = "k" }); self.maskFlat = flats end
        local flat = flats[rows]
        if not flat then -- every non-"." character is painted with the "X" key
            flat = {}
            for i = 1, #rows do flat[i] = rows[i]:gsub("[^.]", "X") end
            flats[rows] = flat
        end
        return self:bitmap(x, y, flat, pal)
    end
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    gfx.draw(img, x, y)
end

--- 1 px dashed outline (alternating pixels), inside (x, y, w, h): the Windows focus indicator.
--- Alternates starting from the top-left corner.
---@param x number
---@param y number
---@param w number
---@param h number
---@param color? GUI.Color
function Renderer:dotRect(x, y, w, h, color)
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    for i = 0, w - 1, 2 do
        gfx.rectangle("fill", x + i, y, 1, 1)
        gfx.rectangle("fill", x + i, y + h - 1, 1, 1)
    end
    for j = 2, h - 2, 2 do
        gfx.rectangle("fill", x, y + j, 1, 1)
        gfx.rectangle("fill", x + w - 1, y + j, 1, 1)
    end
end

local function lerp(a, b, t) return a + (b - a) * t end

--- Horizontal gradient from `c1` (left) to `c2` (right). Uses a cached mesh (one per
--- color pair) when `love.graphics` offers it; otherwise, 1 px strips.
---@param x number
---@param y number
---@param w number
---@param h number
---@param c1 GUI.Color
---@param c2 GUI.Color
function Renderer:gradient(x, y, w, h, c1, c2)
    if w <= 0 or h <= 0 then return end
    local gfx, a = self.gfx, self.alpha
    if gfx.newMesh then
        local cache = self.meshes
        if not cache then cache = {}; self.meshes = cache end
        local row = cache[c1]
        if not row then row = {}; cache[c1] = row end
        local mesh = row[c2]
        if not mesh then
            local a1, a2 = c1[4] or 1, c2[4] or 1
            mesh = gfx.newMesh({
                { 0, 0, 0, 0, c1[1], c1[2], c1[3], a1 }, { 0, 1, 0, 1, c1[1], c1[2], c1[3], a1 },
                { 1, 0, 1, 0, c2[1], c2[2], c2[3], a2 }, { 1, 1, 1, 1, c2[1], c2[2], c2[3], a2 },
            }, "strip", "static")
            row[c2] = mesh
        end
        gfx.setColor(1, 1, 1, a)
        gfx.draw(mesh, x, y, 0, w, h)
        return
    end
    local steps = math.max(1, math.floor(w))
    for i = 0, steps - 1 do
        local t = steps > 1 and i / (steps - 1) or 0
        gfx.setColor(lerp(c1[1], c2[1], t), lerp(c1[2], c2[2], t), lerp(c1[3], c2[3], t),
            lerp(c1[4] or 1, c2[4] or 1, t) * a)
        gfx.rectangle("fill", x + i, y, 1, h)
    end
end

---@param size number
---@param path? string
---@param fallbacks? string|love.Font|(string|love.Font)[]|false
---@return love.Font
function Renderer:getFont(size, path, fallbacks)
    return self.text:getFont(size, path, fallbacks)
end

--- Sets default font fallbacks for this renderer's text cache.
---@param ... any
---@return self
function Renderer:setFontFallbacks(...)
    self._themeFonts = nil
    self.text:setFallbacks(...)
    return self
end

--- Returns default font fallbacks for this renderer's text cache.
---@return (string|love.Font)[]|nil
function Renderer:getFontFallbacks()
    return self.text:getFallbacks()
end

-- Text is always drawn at integer pixels: fractional positions blur the font.
local function snap(v) return math.floor(v + 0.5) end

-- `love.graphics.print/printf` shape and lay out the text again on every call, which was the biggest cost of a
-- frame full of labels. Plain strings are laid out once into a text batch (LÖVE 12 `newTextBatch`, 11 `newText`)
-- and drawn from the cache: font -> string -> wrap limit -> align. Unbounded growth (changing text) is cut by
-- dropping the whole cache once it passes `TEXT_CACHE_MAX` entries; the visible text is laid out again next frame.
local TEXT_CACHE_MAX = 2000

local function cachedText(self, font, str, wrap, align, owner)
    local gfx = self.gfx
    local new = gfx.newTextBatch or gfx.newText
    if not new or not font then return nil end
    if owner then
        local batch = owner._textBatch
        if not batch or owner._textBatchFont ~= font then
            batch = new(font)
            owner._textBatch = batch
            owner._textBatchFont = font
            owner._textBatchFh = font:getHeight()
            owner._textBatchStr = nil
            owner._textBatchWrap = nil
            owner._textBatchAlign = nil
        end
        if not wrap then
            if owner._textBatchStr ~= str or owner._textBatchWrap ~= nil then
                batch:set(str)
                owner._textBatchStr = str
                owner._textBatchWrap = nil
                owner._textBatchW = (batch.getWidth and batch:getWidth()) or font:getWidth(str)
            end
            return batch, owner._textBatchW, owner._textBatchFh
        else
            if owner._textBatchStr ~= str or owner._textBatchWrap ~= wrap or owner._textBatchAlign ~= align then
                batch:setf(str, wrap, align)
                owner._textBatchStr = str
                owner._textBatchWrap = wrap
                owner._textBatchAlign = align
            end
            return batch, nil, owner._textBatchFh
        end
    end
    local cache = self.textBatches
    if not cache or self.textBatchCount > TEXT_CACHE_MAX then
        cache = setmetatable({}, { __mode = "k" })
        self.textBatches, self.textBatchCount = cache, 0
    end
    local byStr = cache[font]
    if not byStr then
        byStr = { _fh = font:getHeight() }
        cache[font] = byStr
    end
    local byWrap = byStr[str]
    if not byWrap then byWrap = {}; byStr[str] = byWrap end
    if not wrap then
        local batch = byWrap._batch
        if not batch then
            batch = new(font)
            batch:set(str)
            byWrap._batch = batch
            byWrap._w = (batch.getWidth and batch:getWidth()) or font:getWidth(str)
            self.textBatchCount = self.textBatchCount + 1
        end
        return batch, byWrap._w, byStr._fh
    end
    local byAlign = byWrap[wrap]
    if not byAlign then byAlign = {}; byWrap[wrap] = byAlign end
    local batch = byAlign[align]
    if not batch then
        batch = new(font)
        batch:setf(str, wrap, align)
        byAlign[align] = batch
        self.textBatchCount = self.textBatchCount + 1
    end
    return batch, nil, byStr._fh
end

function Renderer:print(str, x, y, color, font, owner)
    local gfx = self.gfx
    if font then gfx.setFont(font) end
    setColor(gfx, color, self.alpha)
    local batch = type(str) == "string" and cachedText(self, font or gfx.getFont(), str, nil, "left", owner)
    if batch then gfx.draw(batch, snap(x), snap(y)) else gfx.print(str, snap(x), snap(y)) end
end

--- Aligned text ("left" | "center" | "right") in a box of width `w`, with line wrapping.
---@param str string|table
---@param x number
---@param y number
---@param w number
---@param align? GUI.Align
---@param color? GUI.Color
---@param font? love.Font
---@param owner? table
function Renderer:printBox(str, x, y, w, align, color, font, owner)
    local gfx = self.gfx
    if font then gfx.setFont(font) end
    setColor(gfx, color, self.alpha)
    align = align or "left"
    local batch = type(str) == "string" and cachedText(self, font or gfx.getFont(), str, w, align, owner)
    if batch then gfx.draw(batch, snap(x), snap(y)) else gfx.printf(str, snap(x), snap(y), w, align) end
end

--- Like `printIn`, but with the light shadow offset 1 px down and to the right (Windows'
--- embossed disabled text) when `shadow` is given.
---@param str string
---@param x number
---@param y number
---@param w number
---@param h number
---@param align? GUI.Align
---@param color? GUI.Color
---@param font? love.Font
---@param shadow? GUI.Color|false
function Renderer:printInShadow(str, x, y, w, h, align, color, font, shadow)
    if shadow then self:printIn(str, x + 1, y + 1, w, h, align, shadow, font) end
    self:printIn(str, x, y, w, h, align, color, font)
end

--- Single-line text aligned horizontally and centered vertically in (x, y, w, h).
---@param str string
---@param x number
---@param y number
---@param w number
---@param h number
---@param align? GUI.Align
---@param color? GUI.Color
---@param font? love.Font
---@param owner? table
function Renderer:printIn(str, x, y, w, h, align, color, font, owner)
    local gfx = self.gfx
    font = font or gfx.getFont()
    if type(str) == "string" then
        if owner then
            local tw = owner._textBatchW
            local fh = owner._textBatchFh
            if owner._textBatchFont ~= font or owner._textBatchStr ~= str or not tw or not fh then
                tw = font:getWidth(str)
                fh = font:getHeight()
                owner._textBatchW = tw
                owner._textBatchFh = fh
            end
            local ty = y + (h - fh) * 0.5
            if tw <= w then
                local batch = cachedText(self, font, str, nil, "left", owner)
                if batch then
                    local tx = x
                    if align == "center" then
                        tx = x + (w - tw) * 0.5
                    elseif align == "right" then
                        tx = x + w - tw
                    end
                    if font then gfx.setFont(font) end
                    setColor(gfx, color, self.alpha)
                    gfx.draw(batch, snap(tx), snap(ty))
                    return
                end
            else
                return self:printBox(str, x, ty, w, align, color, font, owner)
            end
        end
        local batch, tw, fh = cachedText(self, font, str, nil, "left", owner)
        if batch then
            local ty = y + (h - fh) * 0.5
            if tw <= w then
                local tx = x
                if align == "center" then
                    tx = x + (w - tw) * 0.5
                elseif align == "right" then
                    tx = x + w - tw
                end
                if font then gfx.setFont(font) end
                setColor(gfx, color, self.alpha)
                gfx.draw(batch, snap(tx), snap(ty))
                return
            end
            return self:printBox(str, x, ty, w, align, color, font, owner)
        end
    end
    local ty = y + (h - font:getHeight()) / 2
    -- Centered/right-aligned and fitting in the box: computes the integer x here (printf would leave
    -- the fractional remainder to LÖVE).
    if align == "center" or align == "right" then
        local tw = font:getWidth(str)
        if tw <= w then
            local tx = align == "center" and x + (w - tw) / 2 or x + w - tw
            return self:print(str, tx, ty, color, font, owner)
        end
    end
    self:printBox(str, x, ty, w, align, color, font, owner)
end

--- Image stretched to (w, h); without w/h it uses the original size.
--- `shader` (optional): LÖVE Shader used for this draw only; the previous shader is restored.
---@param img love.Image|love.Canvas
---@param x number
---@param y number
---@param w? number
---@param h? number
---@param color? GUI.Color
---@param shader? love.Shader
function Renderer:image(img, x, y, w, h, color, shader)
    local gfx = self.gfx
    local prev
    if shader then
        prev = gfx.getShader()
        gfx.setShader(shader)
    end
    setColor(gfx, color, self.alpha)
    if w and h then
        gfx.draw(img, x, y, 0, w / img:getWidth(), h / img:getHeight())
    else
        gfx.draw(img, x, y)
    end
    if shader then gfx.setShader(prev) end
end

--- Image with Quad scaled to (w, h); without w/h it uses the Quad's viewport size.
---@param img love.Image|love.Texture
---@param quad love.Quad
---@param x number
---@param y number
---@param w? number
---@param h? number
---@param color? GUI.Color
---@param shader? love.Shader
function Renderer:drawQuad(img, quad, x, y, w, h, color, shader)
    local gfx = self.gfx
    local prev
    if shader then
        prev = gfx.getShader()
        gfx.setShader(shader)
    end
    setColor(gfx, color, self.alpha)
    local _, _, qw, qh = quad:getViewport()
    if w and h then
        gfx.draw(img, quad, x, y, 0, w / qw, h / qh)
    else
        gfx.draw(img, quad, x, y)
    end
    if shader then gfx.setShader(prev) end
end

--- Icon from render/icons.lua by name (`"name"` or `"set:name"`), with side `size` (default: the atlas').
--- Returns false if the icon does not exist. `color` tints the icon (default: no tint). `rotation` (radians,
--- clockwise) turns it around its center.
---@param ref string
---@param x number
---@param y number
---@param size? number
---@param color? GUI.Color
---@param rotation? number
---@return boolean drawn
function Renderer:icon(ref, x, y, size, color, rotation)
    local gfx = self.gfx
    local img, quad, native = Icons.drawable(self.iconCache, gfx, ref)
    if not img then return false end
    setColor(gfx, color or WHITE, self.alpha)
    local s = size and size / native or 1
    if rotation and rotation ~= 0 then
        local half = native / 2
        gfx.draw(img, quad, x + native * s / 2, y + native * s / 2, rotation, s, s, half, half)
    else
        gfx.draw(img, quad, math.floor(x + 0.5), math.floor(y + 0.5), 0, s, s)
    end
    return true
end

--- Icon followed by text, as a block aligned by `align` inside (x, y, w, h). Without a valid icon
--- it is the same as `printIn`. If the block does not fit, it hugs the left and the text is clipped to `w`.
--- `size` (default: the atlas', except that an icon that overflows the block by more than 4 px is scaled to `h - 2`, so
--- large icon sets fit in rows; a 16 px icon in a compact row keeps its size) and `gap` (default 4) in px.
---@param ref string|nil
---@param str string
---@param x number
---@param y number
---@param w number
---@param h number
---@param align? GUI.Align
---@param color? GUI.Color
---@param font? love.Font
---@param size? number
---@param gap? number
---@param iconColor? GUI.Color
function Renderer:iconText(ref, str, x, y, w, h, align, color, font, size, gap, iconColor, owner)
    local native = Icons.size(ref)
    if native == 0 then return self:printIn(str, x, y, w, h, align, color, font, owner) end
    ---@cast ref string # `native ~= 0` only happens with a resolved icon
    local is = size or native
    if not size and is > h + 4 then is = math.max(h - 2, 1) end -- a large icon in a small row: scale it to fit
    font = font or self.gfx.getFont()
    local tw = str ~= "" and font:getWidth(str) or 0
    gap = tw > 0 and (gap or 4) or 0
    local free = w - (is + gap + tw)
    local bx = x
    if free > 0 then
        if align == "center" then bx = x + free / 2 elseif align == "right" then bx = x + free end
    end
    self:icon(ref, bx, y + (h - is) / 2, is, iconColor)
    if tw > 0 then
        self:printIn(str, bx + is + gap, y, math.max(0, x + w - (bx + is + gap)), h, "left", color, font, owner)
    end
end

--- 9-patch (render/ninepatch.lua) stretched to (x, y, w, h).
---@param np GUI.NinePatch
---@param x number
---@param y number
---@param w number
---@param h number
---@param color? GUI.Color
function Renderer:ninePatch(np, x, y, w, h, color)
    local gfx = self.gfx
    setColor(gfx, color or WHITE, self.alpha) -- without a color, the image comes out as is (it does not inherit the previous color)
    np:draw(x, y, w, h, gfx)
end

return Renderer
