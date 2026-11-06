-- RichText: scrollable, selectable BBCode rich-text viewer/renderer.
-- Inspired by the Markdown widget architecture, with specialized BBCode tags support:
-- [b], [i], [u], [s]/[strike], [color=...], [bg=...], [size=...], [font=...],
-- [url=...]...[/url], [code]...[/code], [img]...[/img], [icon]...[/icon],
-- [align=left|center|right|justify], [center], [right], [left],
-- [quote]...[/quote], [h1]..[h6], [list], [hr], [br].
--
-- Pipeline: the BBCode is parsed into blocks and spans; layout turns blocks into
-- positioned draw items and text lines for selection and hit-testing.
-- Supports integer-pixel placement, faux bold, baseline shear for italics,
-- text highlighting, clickable links with hand cursor, and full clipboard/selection support.

local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Scrollbar = require(prefix .. ".scrollbar")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Parser = require(base .. ".render.bbcode")
local Icons = require(base .. ".render.icons")
local utf8 = require("utf8")

---Properties of `GUI.RichText.new`.
---@class GUI.RichTextProps : GUI.ElementProps
---@field text? string
---@field align? GUI.Align           # default "left"
---@field wrap? boolean              # line wrapping at widget width (default true)
---@field scrollable? boolean        # whether vertical scroll is enabled (default true)
---@field selectable? boolean        # whether text selection is enabled (default true)
---@field lineSpacing? number        # line height multiplier (default 1.25)
---@field baseDir? string            # folder that relative image paths resolve against

---RichText viewer. Dispatches `"link"` event (`ev.url`) and `"select"` event (`ev.text`).
---@class GUI.RichText : GUI.Widget
---@field new fun(props?: GUI.RichTextProps): GUI.RichText
---@field text string
---@field align GUI.Align
---@field wrap boolean
---@field scrollable boolean
---@field selectable boolean
---@field lineSpacing number
---@field baseDir string|nil
local RichText = Widget:extend()
RichText.styleName = "richtext"
RichText.defaultW, RichText.defaultH = 420, 260
RichText.touchScroll = true
RichText.overscrollBounce = true
RichText.overscrollFactor = 0.20

local HEADING_SCALE = { 2.0, 1.6, 1.35, 1.15, 1.0, 0.9 }
local ITALIC_SHEAR = -0.2
local BAND = 256
local TALL = 6
local LIVE_CAP = 600

local floor, max, min = math.floor, math.max, math.min
local function round(v) return floor(v + 0.5) end
local function withAlpha(c, a) return { c[1], c[2], c[3], (c[4] or 1) * a } end
local function getTime() return love and love.timer and love.timer.getTime() or 0 end
local function clamp(v, lo, hi) return min(max(v, lo), hi) end
local function rubber(delta, maxStretch, factor)
    local raw = delta * factor
    return raw / (1 + math.abs(raw) / maxStretch)
end

local function setSystemCursor(name)
    if love and love.mouse and love.mouse.setCursor then
        love.mouse.setCursor(name and love.mouse.getSystemCursor(name) or nil)
    end
end

function RichText:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    el.align = props and props.align or "left"
    el.wrap = (props == nil or props.wrap == nil) and true or (props.wrap and true or false)
    el.scrollable = (props == nil or props.scrollable == nil) and true or (props.scrollable and true or false)
    el.selectable = (props == nil or props.selectable == nil) and true or (props.selectable and true or false)
    el.lineSpacing = props and props.lineSpacing or 1.25
    el.baseDir = props and props.baseDir or nil

    el.focusable = el.selectable
    el.clipChildren = true
    el.scroll = 0
    el._dirty = true
    el._images = {}
    el._wcache = setmetatable({}, { __mode = "k" })
    el._live = {}
    el._frame = 0
    el._finfo = setmetatable({}, { __mode = "k" })
    el._ifonts = setmetatable({}, { __mode = "k" })

    local sb = Scrollbar.new({ vertical = true })
    sb.visible = false
    el.scrollbar = sb
    el:add(sb)
    sb:on("change", function(ev) el.scroll = ev.value end)
    return el
end

---Sets the BBCode text.
---@param text string
function RichText:setText(text)
    local s = tostring(text or "")
    if self.text == s and not self._dirty then return end
    self.text = s
    self._blocks = nil
    self._dirty = true
    self.sel = nil
    self:scrollTo(0)
    self:invalidateLayout()
end

---Returns the raw BBCode string.
---@return string
function RichText:getText()
    return self.text
end

---Returns the plain text without BBCode markup.
---@return string
function RichText:getPlainText()
    return Parser.strip(self.text)
end

---Loads a text file through `love.filesystem`.
---@param path string
---@return boolean ok
function RichText:setFile(path)
    if not (love and love.filesystem and love.filesystem.read) then return false end
    local data = love.filesystem.read(path)
    if not data then return false end
    self.baseDir = path:match("^(.*)/[^/]*$") or ""
    self._images = {}
    self:setText(data)
    return true
end

---Sets default text alignment ("left", "center", "right", "justify").
---@param align GUI.Align
function RichText:setAlign(align)
    if self.align == align then return end
    self.align = align
    self._dirty = true
    self:invalidateLayout()
end

---Sets word wrapping mode.
---@param wrap boolean
function RichText:setWrap(wrap)
    wrap = wrap and true or false
    if self.wrap == wrap then return end
    self.wrap = wrap
    self._dirty = true
    self:invalidateLayout()
end

function RichText:onThemeChanged()
    self._dirty = true
    self._wcache = setmetatable({}, { __mode = "k" })
    self._ifonts = setmetatable({}, { __mode = "k" })
    self:invalidateLayout()
end

---------------------------------------------------------------------------
-- Layout Engine
---------------------------------------------------------------------------

local function fontFor(st, size, fontNameOrPath)
    size = round(size)
    local isMono = fontNameOrPath == "mono"
    local path = isMono and st.monoPath or (fontNameOrPath or st.bodyPath)
    local key = tostring(size) .. ":" .. tostring(path or "")
    local f = st.fonts[key]
    if not f then
        f = st.r:getFont(size, path, st.fallbacks)
        st.fonts[key] = f
        st.finfo[f] = { size = size, path = path }
    end
    return f
end

local function widthOf(st, font, str)
    local c = st.wcache[font]
    if not c then c = {}; st.wcache[font] = c end
    local w = c[str]
    if not w then w = font:getWidth(str); c[str] = w end
    return w
end

local function metrics(st, font)
    local m = st.fm[font]
    if not m then
        local baseLine = round(font:getBaseline())
        m = { asc = baseLine, desc = round(font:getHeight()) - baseLine, base = baseLine }
        st.fm[font] = m
    end
    return m
end

local function parseSize(baseSize, sz)
    if type(sz) == "number" then return sz end
    if type(sz) == "string" then
        if sz:match("^%+[0-9%.]+") then
            local diff = tonumber(sz:sub(2)) or 0
            return baseSize + diff
        elseif sz:match("^%-[0-9%.]+") then
            local diff = tonumber(sz:sub(2)) or 0
            return max(6, baseSize - diff)
        elseif sz:match("([0-9%.]+)%s*em$") then
            local scale = tonumber(sz:match("([0-9%.]+)")) or 1
            return round(baseSize * scale)
        else
            local n = tonumber(sz)
            if n then return n end
        end
    end
    return baseSize
end

local function loadImage(self, src)
    local cached = self._images[src]
    if cached ~= nil then return cached or nil end
    ---@type love.Image|false
    local img = false
    if love and love.graphics and love.graphics.newImage and not src:match("^%a[%w+.-]*://") then
        local path = (self.baseDir and self.baseDir ~= "" and (self.baseDir .. "/") or "") .. src
        local ok, res = pcall(love.graphics.newImage, path)
        if ok then img = res end
    end
    self._images[src] = img
    return img or nil
end

-- Splits spans into tokens with font, dimensions and style
local function tokenize(st, spans, defaultSize, defaultBold, defaultAlign)
    local toks, pending, n = {}, false, 0
    for si = 1, #spans do
        local s = spans[si]
        if s.brk then
            n = n + 1; toks[n] = { brk = true }
            pending = false
        elseif s.image then
            local img = loadImage(st.self, s.image)
            local iw, ih = 0, 0
            if img then
                iw, ih = img:getDimensions()
            end
            local targetW = s.imageW or (iw > 0 and iw or defaultSize)
            local targetH = s.imageH or (ih > 0 and ih or defaultSize)
            if s.imageW and not s.imageH and iw > 0 then
                targetH = round(ih * (s.imageW / iw))
            elseif s.imageH and not s.imageW and ih > 0 then
                targetW = round(iw * (s.imageH / ih))
            end
            local style = { image = s.image, img = img, w = targetW, h = targetH, link = s.link, special = true }
            n = n + 1
            toks[n] = { text = "[" .. s.image .. "]", s = style, w = targetW, h = targetH, isImage = true }
            pending = false
        elseif s.icon then
            local nativeSize = Icons.size(s.icon)
            local isz = s.iconSize or (nativeSize > 0 and nativeSize or round(defaultSize))
            local style = { icon = s.icon, size = isz, link = s.link, color = s.color, special = true }
            n = n + 1
            toks[n] = { text = " ", s = style, w = isz, h = isz, isIcon = true }
            pending = false
        else
            local size = parseSize(defaultSize, s.size)
            local font = fontFor(st, s.code and size * 0.9 or size, s.code and "mono" or s.font)
            local isBold = s.bold or defaultBold
            local isItalic = s.italic
            local special = (s.code or s.link or s.strike or s.underline or s.bg or s.color) and true or nil
            local style = {
                font = font,
                bold = isBold,
                italic = isItalic,
                underline = s.underline,
                strike = s.strike,
                code = s.code,
                link = s.link,
                color = s.color,
                bg = s.bg,
                special = special,
            }
            local extra = isBold and 1 or 0
            local first = true
            local text = s.text or ""
            for space, word in text:gmatch("(%s*)(%S+)") do
                n = n + 1
                toks[n] = {
                    text = word,
                    s = style,
                    space = (#space > 0) or (first and pending),
                    w = widthOf(st, font, word) + extra,
                }
                first = false
            end
            pending = text:match("%s$") ~= nil
        end
    end
    return toks
end

---------------------------------------------------------------------------
-- Drawing Items
---------------------------------------------------------------------------

local function italicFont(it, r, font)
    local v = it.ifonts[font]
    if not v then
        local info = it.finfo[font]
        v = info.path and r.gfx.newFont(info.path, info.size) or r.gfx.newFont(info.size)
        v:setFilter("nearest", "nearest")
        it.ifonts[font] = v
    end
    return v
end

local function buildGroups(it, r)
    local gfx = r.gfx
    local groups, byKey = {}, {}
    local defaultFg, linkColor, baseY = it.fg, it.linkColor, it.baseY
    for _, t in ipairs(it.toks) do
        if not t.isImage and not t.isIcon then
            local key = t.s.font
            local sub = byKey[key]
            if not sub then sub = {}; byKey[key] = sub end
            local k2 = (t.s.bold and 1 or 0) + (t.s.italic and 2 or 0)
            local g = sub[k2]
            if not g then
                g = { tb = gfx.newTextBatch(t.s.italic and italicFont(it, r, t.s.font) or t.s.font), bold = t.s.bold, italic = t.s.italic }
                sub[k2] = g
                groups[#groups + 1] = g
            end
            local fg = t.s.color or (t.s.link and linkColor or defaultFg)
            g.tb:add({ fg, t.text }, round(t.x), baseY - round(t.s.font:getBaseline()))
        end
    end
    it.groups = groups
    local live = it.live
    live[#live + 1] = it
    return groups
end

local function drawText(it, r, ox, oy)
    local g = r.gfx
    local px, py = round(ox + it.x), round(oy + it.y)
    local decos = it.decos
    if decos then
        for i = 1, #decos do
            local d = decos[i]
            if d.kind == "rect" then
                r:rect(px + d.x - 2, py + d.y, d.w + 4, d.h, d.color, d.radius or 3)
            else
                r:rect(px + d.x, py + d.y, d.w, d.h, d.color)
            end
        end
    end
    local groups = it.groups or buildGroups(it, r)
    g.setColor(1, 1, 1, r.alpha)
    local by = it.baseY
    for i = 1, #groups do
        local grp = groups[i]
        if grp.italic then
            g.draw(grp.tb, px, py + by, 0, 1, 1, 0, by, ITALIC_SHEAR, 0)
            if grp.bold then g.draw(grp.tb, px + 1, py + by, 0, 1, 1, 0, by, ITALIC_SHEAR, 0) end
        else
            g.draw(grp.tb, px, py)
            if grp.bold then g.draw(grp.tb, px + 1, py) end
        end
    end
    -- Draw embedded images & icons
    for _, t in ipairs(it.toks) do
        if t.isImage then
            local tx, ty = round(px + t.x), round(py + it.baseY - (t.h or 16))
            if t.s.img then
                r:image(t.s.img, tx, ty, t.w, t.h)
            else
                r:rect(tx, ty, t.w, t.h, withAlpha(it.fg, 0.15), 3)
                r:print(t.text, tx + 2, ty + 2, it.fg)
            end
        elseif t.isIcon then
            local tx, ty = round(px + t.x), round(py + it.baseY - (t.h or 16))
            r:icon(t.s.icon, tx, ty, t.s.size, t.s.color)
        end
    end
end

local function drawRect(it, r, ox, oy)
    r:rect(round(ox + it.x), round(oy + it.y), it.w, it.h, it.color, it.radius)
end

local function drawCode(it, r, ox, oy)
    local px, py = round(ox + it.x), round(oy + it.y)
    r:rect(px, py, it.w, it.h, it.bg, 4)
    if not it.tb then
        local font = it.font
        local tb = r.gfx.newTextBatch(font)
        for i, line in ipairs(it.rows) do
            tb:add({ it.fg, line }, 0, (i - 1) * it.lh + it.dy)
        end
        it.tb = tb
        local live = it.live
        live[#live + 1] = it
    end
    if r:pushClip(px + it.pad, py, it.w - 2 * it.pad, it.h) then
        r.gfx.setColor(1, 1, 1, r.alpha)
        r.gfx.draw(it.tb, px + it.pad, py + it.pad)
    end
    r:popClip()
end

local function drawBullet(it, r, ox, oy)
    local px, py = ox + it.x, oy + it.cy
    local fg, kind = it.fg, it.kind
    if kind == "number" then
        r:print(it.label, round(px - it.labelW), round(py - it.font:getHeight() / 2), fg, it.font)
    elseif kind == 0 then
        r:circle(round(px - 4), round(py), 3, fg)
    elseif kind == 1 then
        r:circle(round(px - 4), round(py), 3, fg, 1)
    else
        r:rect(round(px - 7), round(py - 3), 6, 6, fg)
    end
end

---------------------------------------------------------------------------
-- Text Lines & Line Emission
---------------------------------------------------------------------------

local function emitLine(st, line, x, y, avail, align)
    local asc, desc, special = 0, 0, false
    local last = line[#line]
    for i = 1, #line do
        local t = line[i]
        if t.isImage or t.isIcon then
            local h = t.h or 16
            if h > asc then asc = h end
            special = true
        else
            local m = metrics(st, t.s.font)
            if m.asc > asc then asc = m.asc end
            if m.desc > desc then desc = m.desc end
            if t.s.special then special = true end
        end
    end
    local lineH = max(1, round((asc + desc) * st.lineSpacing))
    local baseY = floor((lineH - (asc + desc)) / 2) + asc

    if align and align ~= "left" and avail and last then
        local totalW = last.x + last.w
        local free = avail - totalW
        if align == "center" then
            local shift = floor(free / 2)
            if shift > 0 then for i = 1, #line do line[i].x = line[i].x + shift end end
        elseif align == "right" then
            local shift = free
            if shift > 0 then for i = 1, #line do line[i].x = line[i].x + shift end end
        elseif align == "justify" and #line > 1 and free > 0 then
            local gapCount = #line - 1
            local perGap = free / gapCount
            for i = 2, #line do
                line[i].x = round(line[i].x + (i - 1) * perGap)
            end
        end
    end

    local decos
    if special then
        decos = {}
        local open = {}
        for i = 1, #line do
            local t = line[i]
            local active = {}
            if t.s.code then active.code = true end
            if t.s.bg then active["bg:" .. tostring(t.s.bg)] = { bg = t.s.bg } end
            if t.s.link then active["link:" .. tostring(t.s.link)] = { link = t.s.link } end
            if t.s.strike then active.strike = true end
            if t.s.underline then active.underline = true end

            for name in pairs(open) do
                if not active[name] then open[name] = nil end
            end

            for name, meta in pairs(active) do
                local d = open[name]
                if d then
                    d.w = t.x + t.w - d.x
                else
                    if name == "code" then
                        d = { kind = "rect", y = baseY - asc - 1, h = asc + desc + 2, color = st.codeBg, radius = 3 }
                    elseif name:sub(1, 3) == "bg:" then
                        d = { kind = "rect", y = baseY - asc, h = asc + desc, color = meta.bg, radius = 2 }
                    elseif name == "strike" then
                        d = { kind = "line", y = round(baseY - asc * 0.35), h = 1, color = t.s.color or st.fg }
                    elseif name == "underline" then
                        d = { kind = "line", y = baseY + 2, h = 1, color = t.s.color or st.fg }
                    else -- link underline
                        d = { kind = "line", y = baseY + 2, h = 1, color = st.linkColor, url = meta.link }
                    end
                    d.x, d.w = t.x, t.w
                    open[name] = d
                    decos[#decos + 1] = d
                end
            end
        end
        for _, d in ipairs(decos) do
            if d.url then
                st.links[#st.links + 1] = { x = x + d.x, y = y, w = d.w, h = lineH, url = d.url }
            end
        end
    end

    local it = {
        draw = drawText, x = x, y = y, h = lineH, baseY = baseY, toks = line, decos = decos,
        fg = st.fg, linkColor = st.linkColor, live = st.live, sep = st.sep, prefix = st.prefix,
        finfo = st.finfo, ifonts = st.ifonts,
    }
    st.prefix = nil
    local lines = st.lines
    it.idx = #lines + 1
    lines[it.idx] = it
    st.items[#st.items + 1] = it
    return lineH
end

local function layoutSpans(st, spans, x, w, y, size, bold, align)
    local toks = tokenize(st, spans, size, bold, align)
    local line, cx, firstH, n = {}, 0, nil, 0
    local wrap = st.self.wrap

    local function flush()
        if n == 0 then return end
        local h = emitLine(st, line, x, y, w, align)
        firstH = firstH or h
        y, line, cx, n = y + h, {}, 0, 0
        st.sep = " "
    end

    for i = 1, #toks do
        local t = toks[i]
        if t.brk then
            flush()
            st.sep = "\n"
        else
            local sp = 0
            if n > 0 and t.space and not t.isImage and not t.isIcon then
                sp = widthOf(st, t.s.font, " ")
            end
            if wrap and n > 0 and cx + sp + t.w > w then
                flush()
                sp = 0
            end
            t.x = cx + sp
            cx = t.x + t.w
            n = n + 1
            line[n] = t
        end
    end
    flush()
    return y, firstH or round(fontFor(st, size):getHeight() * st.lineSpacing)
end

local layoutBlocks

local function layoutCode(st, block, x, w, y)
    st.prefix = nil
    local pad = round(st.size * 0.6)
    local font = fontFor(st, st.size * 0.9, "mono")
    local lh = round(font:getHeight() * 1.25)
    local dy = round((lh - font:getHeight()) / 2)
    local rows = {}
    for line in (block.text .. "\n"):gmatch("(.-)\n") do rows[#rows + 1] = line end
    local h = #rows * lh + 2 * pad
    local sep = st.sep
    for i, line in ipairs(rows) do
        local rec = {
            x = x + pad, y = y + pad + (i - 1) * lh, h = lh, maxX = x + w - pad,
            sep = i == 1 and sep or "\n", text = line, len = utf8.len(line) or #line,
        }
        rec.toks = { { text = line, s = { font = font }, x = 0, w = widthOf(st, font, line), ci = 0, n = rec.len } }
        rec.idx = #st.lines + 1
        st.lines[rec.idx] = rec
    end
    st.items[#st.items + 1] = {
        draw = drawCode, x = x, y = y, w = w, h = h, pad = pad, lh = lh, dy = dy, font = font,
        rows = rows, lang = block.lang, fg = st.fg, bg = st.codeBg, live = st.live,
    }
    return y + h
end

local function layoutList(st, block, x, w, y, depth)
    local size = st.size
    local indent = round(size * 1.8)
    local font = fontFor(st, size)
    for i, item in ipairs(block.items) do
        local y0 = y
        local number = block.ordered and (block.start + i - 1) .. "." or nil
        if i > 1 then st.sep = "\n" end
        st.prefix = number and (number .. " ") or "• "
        local y1, firstH = layoutBlocks(st, item.blocks, x + indent, w - indent, y, st.fg, depth + 1, true)
        local bullet = { draw = drawBullet, y = y0, h = firstH, cy = y0 + firstH / 2, fg = st.fg, size = round(size * 0.85) }
        bullet.x = x + indent - round(size * 0.55)
        if number then
            bullet.kind, bullet.label, bullet.font, bullet.labelW = "number", number, font, widthOf(st, font, number)
        else
            bullet.kind = depth % 3
        end
        st.items[#st.items + 1] = bullet
        y = y0 + max(firstH, y1 - y0) + (i < #block.items and round(size * 0.3) or 0)
    end
    return y
end

layoutBlocks = function(st, blocks, x, w, y, fg, depth, tight)
    local gap = round(st.size * 0.7)
    local firstH = nil
    local savedFg = st.fg
    st.fg = fg

    for i = 1, #blocks do
        local block = blocks[i]
        local t = block.type
        local y0 = y
        if i > 1 then st.sep = "\n\n" end

        if t == "paragraph" then
            local align = block.align or st.self.align or "left"
            local fh
            y, fh = layoutSpans(st, block.spans or {}, x, w, y, st.size, false, align)
            firstH = firstH or fh
        elseif t == "heading" then
            local scale = HEADING_SCALE[block.level] or 1.0
            local hSize = round(st.size * scale)
            local fh
            y, fh = layoutSpans(st, block.spans or {}, x, w, y, hSize, true, "left")
            firstH = firstH or fh
            if block.level <= 2 then
                local ry = y + 3
                st.items[#st.items + 1] = { draw = drawRect, x = x, y = ry, w = w, h = 1, color = st.rule }
                y = ry + 3
            end
        elseif t == "code" then
            y = layoutCode(st, block, x, w, y)
            firstH = firstH or round(st.size * st.lineSpacing)
        elseif t == "quote" then
            local inset = round(st.size * 1.2)
            local fh
            y, fh = layoutBlocks(st, block.blocks, x + inset, w - inset, y, withAlpha(fg, 0.75), depth + 1)
            firstH = firstH or fh
            st.items[#st.items + 1] = { draw = drawRect, x = x, y = y0, w = 3, h = y - y0, color = st.quoteBar }
        elseif t == "list" then
            y = layoutList(st, block, x, w, y, depth)
            firstH = firstH or round(st.size * st.lineSpacing)
        elseif t == "hr" then
            local ry = y + round(gap / 2)
            st.items[#st.items + 1] = { draw = drawRect, x = x, y = ry, w = w, h = 1, color = st.rule }
            y = ry + 2
            firstH = firstH or 2
        end

        if i < #blocks then
            y = y + (tight and round(st.size * 0.3) or gap)
        end
    end
    st.fg = savedFg
    return y, firstH or round(st.size * st.lineSpacing)
end

function RichText:_build(r, w)
    if not self._blocks then self._blocks = Parser.parse(self.text) end
    local pad = self:getStyle("padding", 4)
    local fg = self:getStyle("fg") or { 1, 1, 1, 1 }
    local linkColor = self:getStyle("link") or { 0.35, 0.55, 1, 1 }
    self._live = {}
    local st = {
        r = r,
        self = self,
        items = {},
        links = {},
        lines = {},
        live = self._live,
        fonts = {},
        fm = {},
        wcache = self._wcache,
        finfo = self._finfo,
        ifonts = self._ifonts,
        sep = "",
        prefix = nil,
        size = self:getStyle("fontSize", 14),
        lineSpacing = self.lineSpacing or 1.25,
        bodyPath = self:getStyle("fontPath"),
        monoPath = self:getStyle("monoFontPath") or self:getStyle("fontPath"),
        fallbacks = self:getStyle("fontFallbacks") or self:getStyle("fallbackFonts"),
        fg = fg,
        linkColor = linkColor,
        codeBg = self:getStyle("codeBg") or withAlpha(fg, 0.12),
        quoteBar = self:getStyle("quoteBar") or withAlpha(fg, 0.35),
        rule = self:getStyle("rule") or withAlpha(fg, 0.25),
    }

    local targetW = max(10, w - 2 * pad)
    local y = layoutBlocks(st, self._blocks, pad, targetW, pad, fg, 0)
    self._items = st.items
    self._links = st.links
    self._lines = st.lines
    self._contentH = y + pad
    self._selColor = withAlpha(self:getStyle("selection") or linkColor, 0.4)
    self._linkColor = linkColor
    self._sorted = nil
    self.sel = nil

    -- Vertical bands for viewport pruning
    local bands, tall = {}, {}
    for _, it in ipairs(st.items) do
        local b0, b1 = floor(it.y / BAND) + 1, floor((it.y + it.h) / BAND) + 1
        if b1 - b0 > TALL then
            tall[#tall + 1] = it
        else
            for b = b0, b1 do
                local list = bands[b]
                if not list then list = {}; bands[b] = list end
                list[#list + 1] = it
            end
        end
    end
    self._bands, self._tall = bands, tall
end

function RichText:_syncLayout()
    local ctx = self:getContext()
    if not ctx then return end
    local sameW = self._kw == self.w and not self._dirty
    if sameW and self._kh == self.h then return end

    local bw = Style.inset(self)
    local size = self:getStyle("scrollbarSize", 14)
    local viewH = max(0, self.h - 2 * bw)
    local canScroll = self.scrollable and viewH > 0
    local needBar = canScroll and sameW and self._contentH and self._contentH > viewH

    if not sameW or needBar ~= (self._barW ~= nil) then
        local r, inner = ctx:getRenderer(), max(10, self.w - 2 * bw)
        if canScroll and self._barW then
            self:_build(r, inner - size)
            if self._contentH <= viewH or viewH <= 0 then
                self:_build(r, inner)
                self._barW = nil
            end
        else
            self:_build(r, inner)
            if canScroll and self._contentH > viewH and viewH > 0 then
                self:_build(r, inner - size)
                self._barW = size
            end
        end
    end

    self._kw, self._kh, self._dirty, self._bw = self.w, self.h, false, bw
    local sb = self.scrollbar
    local showBar = self.scrollable and self._barW ~= nil
    sb.visible = showBar
    if showBar then
        sb:_setBounds(self.w - size - bw, bw, size, viewH)
        sb.step = round(self:getStyle("fontSize", 14) * self.lineSpacing * 3)
        sb:setRange(self._contentH, viewH)
        sb:setValue(self.scroll, true)
        if not self._isBouncing and not self._touch then
            self.scroll = sb.value
        end
    else
        self.scroll = 0
    end
end

function RichText:layoutSelf()
    self:_syncLayout()
end

---@return number w
---@return number h
function RichText:measureSelf()
    local ctx = self:getContext()
    local r = ctx and ctx:getRenderer()
    if not r then
        local rendererModule = require(base .. ".render.renderer")
        r = rendererModule
    end

    local pad = self:getStyle("padding", 4)
    local availW = self.w > 0 and self.w or (self.layoutProps and tonumber(self.layoutProps.width) or 0)
    if availW > 0 then
        self:_build(r, availW)
        return availW, self._contentH or (2 * pad + 16)
    else
        -- Unbounded width: lay out wide and return natural extents
        self:_build(r, 10000)
        local maxW = 0
        for _, it in ipairs(self._items or {}) do
            if it.toks then
                for _, t in ipairs(it.toks) do
                    local rx = it.x + t.x + t.w
                    if rx > maxW then maxW = rx end
                end
            elseif it.w then
                local rx = it.x + it.w
                if rx > maxW then maxW = rx end
            end
        end
        return maxW + 2 * pad, self._contentH or (2 * pad + 16)
    end
end

---@return number
function RichText:getContentHeight()
    self:_syncLayout()
    return self._contentH or 0
end

---@return number
function RichText:getContentWidth()
    return self._kw or self.w
end

---@param y number
function RichText:scrollTo(y)
    self:_syncLayout()
    if self.scrollbar and self.scrollbar.visible then
        self.scrollbar:setValue(y, true)
        self.scroll = self.scrollbar.value
    else
        self.scroll = 0
    end
end

---@return number
function RichText:getScroll()
    return self.scroll
end

---------------------------------------------------------------------------
-- Text Selection
---------------------------------------------------------------------------

local function ensureText(line)
    if line.text then return end
    local parts, ci = {}, 0
    for i, t in ipairs(line.toks) do
        if i > 1 and t.space and not t.isImage and not t.isIcon then
            parts[#parts + 1] = " "; ci = ci + 1
        end
        t.ci = ci
        t.n = utf8.len(t.text) or #t.text
        parts[#parts + 1] = t.text
        ci = ci + t.n
    end
    line.text, line.len = table.concat(parts), ci
end

local function usub(s, from, to)
    local b0 = utf8.offset(s, from + 1) or (#s + 1)
    local b1 = (utf8.offset(s, to + 1) or (#s + 1)) - 1
    return s:sub(b0, b1)
end

local function charX(line, ch)
    ensureText(line)
    local toks = line.toks
    local prev
    for i = 1, #toks do
        local t = toks[i]
        if ch < t.ci then return prev and (prev.x + prev.w) or t.x end
        if ch <= t.ci + t.n then
            if ch == t.ci then return t.x end
            if t.s and t.s.font then
                return t.x + t.s.font:getWidth(usub(t.text, 0, ch - t.ci))
            else
                return t.x + t.w
            end
        end
        prev = t
    end
    return prev and (prev.x + prev.w) or 0
end

local function xChar(line, lx)
    ensureText(line)
    local toks = line.toks
    local prev
    for i = 1, #toks do
        local t = toks[i]
        if lx < t.x then
            if not prev then return 0 end
            return (lx - (prev.x + prev.w) < t.x - lx) and (prev.ci + prev.n) or t.ci
        end
        if lx < t.x + t.w then
            if t.s and t.s.font then
                local best, bestD = t.ci, math.huge
                for k = 0, t.n do
                    local d = math.abs(t.x + t.s.font:getWidth(usub(t.text, 0, k)) - lx)
                    if d < bestD then best, bestD = t.ci + k, d else break end
                end
                return best
            else
                return lx < t.x + t.w / 2 and t.ci or (t.ci + t.n)
            end
        end
        prev = t
    end
    return line.len
end

local function lineRight(line)
    local last = line.toks[#line.toks]
    return last and (last.x + last.w) or 0
end

function RichText:_sortedLines()
    if self._sorted then return self._sorted end
    local s, maxH = {}, 1
    for i, l in ipairs(self._lines or {}) do
        s[i] = l
        if l.h > maxH then maxH = l.h end
    end
    table.sort(s, function(a, b)
        if a.y ~= b.y then return a.y < b.y end
        return a.x < b.x
    end)
    self._sorted, self._maxLineH = s, maxH
    return s
end

function RichText:_posAt(lx, cy)
    local s = self:_sortedLines()
    if #s == 0 then return nil end
    local lo, hi = 1, #s + 1
    local from = cy - self._maxLineH
    while lo < hi do
        local mid = floor((lo + hi) / 2)
        if s[mid].y < from then lo = mid + 1 else hi = mid end
    end
    local best, bestDx, lastAbove
    for i = lo, #s do
        local l = s[i]
        if l.y > cy then break end
        if cy < l.y + l.h then
            local x0 = l.x + (l.toks[1] and l.toks[1].x or 0)
            local x1 = l.x + lineRight(l)
            local dx = lx < x0 and x0 - lx or (lx > x1 and lx - x1 or 0)
            if not bestDx or dx < bestDx then best, bestDx = l, dx end
        end
        lastAbove = l
    end
    local line = best or lastAbove or s[max(1, lo - 1)]
    local ch = xChar(line, lx - line.x)
    return { line = line.idx, ch = ch }
end

local function posLess(a, b)
    return a.line < b.line or (a.line == b.line and a.ch < b.ch)
end

function RichText:_range()
    local sel = self.sel
    if not sel or not sel.a or not sel.b then return nil end
    if sel.a.line == sel.b.line and sel.a.ch == sel.b.ch then return nil end
    if posLess(sel.b, sel.a) then return sel.b, sel.a end
    return sel.a, sel.b
end

---@return string
function RichText:getSelectedText()
    local from, to = self:_range()
    if not (from and to) then return "" end
    local out = {}
    for i = from.line, to.line do
        local l = self._lines[i]
        ensureText(l)
        local c0 = i == from.line and from.ch or 0
        local c1 = i == to.line and to.ch or l.len
        local piece = usub(l.text, c0, c1)
        if c0 == 0 and l.prefix and from.line ~= to.line then piece = l.prefix .. piece end
        out[#out + 1] = (i > from.line) and (l.sep .. piece) or piece
    end
    return table.concat(out)
end

function RichText:_selectionChanged()
    self:emit("select", { text = self:getSelectedText() })
end

function RichText:selectAll()
    self:_syncLayout()
    local n = #(self._lines or {})
    if n == 0 then return end
    local last = self._lines[n]
    ensureText(last)
    self.sel = { a = { line = 1, ch = 0 }, b = { line = n, ch = last.len } }
    self:_selectionChanged()
end

function RichText:clearSelection()
    if self.sel then
        self.sel = nil
        self:_selectionChanged()
    end
end

function RichText:copy()
    local text = self:getSelectedText()
    if text ~= "" and love and love.system and love.system.setClipboardText then
        love.system.setClipboardText(text)
    end
end

local function isWordChar(c)
    return c > 127 or (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95
end

function RichText:_selectAround(pos, wholeLine)
    local l = self._lines[pos.line]
    ensureText(l)
    local a, b = 0, l.len
    if not wholeLine then
        local chars = {}
        for _, c in utf8.codes(l.text) do chars[#chars + 1] = c end
        local i = min(max(pos.ch + 1, 1), #chars)
        if #chars > 0 then
            local wc = isWordChar(chars[i])
            a, b = i - 1, i
            while a > 0 and isWordChar(chars[a]) == wc do a = a - 1 end
            while b < #chars and isWordChar(chars[b + 1]) == wc do b = b + 1 end
        end
    end
    self.sel = { a = { line = pos.line, ch = a }, b = { line = pos.line, ch = b } }
end

---------------------------------------------------------------------------
-- Input & Mouse Handling
---------------------------------------------------------------------------

function RichText:_linkAt(lx, ly)
    local cy = ly + self.scroll
    for _, l in ipairs(self._links or {}) do
        if lx >= l.x and lx < l.x + l.w and cy >= l.y and cy < l.y + l.h then return l end
    end
end

function RichText:_dragTo()
    local pos = self:_posAt(self._mx, self._my + self.scroll)
    if pos and self.sel then
        self.sel.b = pos
        self:_selectionChanged()
    end
end

function RichText:updateSelf(dt)
    if self._scrollVelocity and (math.abs(self._scrollVelocity) > 5 or self._isBouncing) and not self._touch then
        local max = self.scrollbar and self.scrollbar:getMax() or 0
        local sy = self.scroll or 0
        local vy = self._scrollVelocity or 0
        local k_spring = 320
        local c_damping = 36
        local friction = 0.95

        if sy < 0 then
            vy = vy * math.pow(0.80, dt * 60)
            local force = -k_spring * sy - c_damping * vy
            vy = vy + force * dt
            local nsy = sy + vy * dt
            if nsy >= 0 or (math.abs(nsy) < 0.5 and math.abs(vy) < 15) then
                sy, vy = 0, 0
                self._isBouncing = false
            else
                sy = nsy
                self._isBouncing = true
            end
        elseif sy > max then
            vy = vy * math.pow(0.80, dt * 60)
            local force = -k_spring * (sy - max) - c_damping * vy
            vy = vy + force * dt
            local nsy = sy + vy * dt
            if nsy <= max or (math.abs(nsy - max) < 0.5 and math.abs(vy) < 15) then
                sy, vy = max, 0
                self._isBouncing = false
            else
                sy = nsy
                self._isBouncing = true
            end
        else
            if math.abs(vy) > 5 then
                local decay = math.pow(friction, dt * 60)
                vy = vy * decay
                sy = sy + vy * dt
                if sy < 0 or sy > max then
                    self._isBouncing = true
                end
            else
                vy = 0
                self._isBouncing = false
            end
        end

        self.scroll = sy
        self._scrollVelocity = vy
        if self.scrollbar then self.scrollbar:setValue(sy, true) end
    end

    if not self._drag then return end
    local bw = self._bw or 0
    local over = 0
    if self._my < bw then over = self._my - bw
    elseif self._my > self.h - bw then over = self._my - (self.h - bw) end
    if over ~= 0 then
        self:scrollTo(self.scroll + over * 12 * dt + (over < 0 and -1 or 1))
        self:_dragTo()
    end
end

local function ctrlDown()
    return love and love.keyboard and love.keyboard.isDown("lctrl", "rctrl")
end

function RichText:handleEvent(ev)
    local t = ev.type
    if t == "wheel" then
        local sb = self.scrollbar
        if (ev.dy or 0) ~= 0 and sb and sb.visible then
            sb:setValue(sb.value - ev.dy * sb.step, true)
            self.scroll = sb.value
            ev:stopPropagation()
            if self._drag then self:_dragTo() end
        end
    elseif ev.target and ev.target ~= self then
        return
    elseif t == "mousemove" then
        if self._drag then
            self._mx, self._my = ev.lx, ev.ly
            self:_dragTo()
        else
            local l = self:_linkAt(ev.lx, ev.ly)
            if l then
                setSystemCursor("hand")
            else
                setSystemCursor(nil)
            end
        end
    elseif t == "mouseout" then
        setSystemCursor(nil)
    elseif t == "mousedown" and ev.button == 1 and not ev.istouch then
        self:_syncLayout()
        local l = self:_linkAt(ev.lx, ev.ly)
        if l then
            self:emit("link", { url = l.url })
            return
        end
        if not self.selectable then return end
        local pos = self:_posAt(ev.lx, ev.ly + self.scroll)
        if not pos then return end
        local presses = ev.presses or 1
        if presses >= 3 then self:_selectAround(pos, true)
        elseif presses == 2 then self:_selectAround(pos, false)
        else self.sel = { a = pos, b = { line = pos.line, ch = pos.ch } } end
        self._drag, self._mx, self._my = presses == 1, ev.lx, ev.ly
        if self._drag then self:captureMouse() end
        self:_selectionChanged()
    elseif t == "mouseup" and ev.button == 1 and self._drag then
        self._drag = false
        self:releaseMouse()
        if not self:_range() then self.sel = nil end
    elseif t == "touchpressed" then
        if self.touchScroll ~= false and self.scrollable ~= false then
            local maxScroll = self.scrollbar and self.scrollbar:getMax() or 0
            local hasLink = self:_linkAt(ev.lx, ev.ly) ~= nil
            if maxScroll > 0 or hasLink then
                self._scrollVelocity = 0
                self._isBouncing = false
                local now = getTime()
                self._touch = {
                    id = ev.id,
                    startX = ev.x,
                    startY = ev.y,
                    startLx = ev.lx,
                    startLy = ev.ly,
                    startScroll = self.scroll or 0,
                    samples = { { y = ev.y, time = now } },
                    scrolling = false,
                }
            end
        end
    elseif t == "touchmoved" and self._touch and self._touch.id == ev.id then
        local ts = self._touch
        local dy = ev.y - ts.startY
        local dx = ev.x - ts.startX
        local maxScroll = self.scrollbar and self.scrollbar:getMax() or 0

        if not ts.scrolling and maxScroll > 0 then
            if math.abs(dy) > 6 and math.abs(dy) > math.abs(dx) then
                ts.scrolling = true
                if self._drag then
                    self._drag = false
                    self:releaseMouse()
                end
                self.sel = nil
            end
        end

        if ts.scrolling then
            local now = getTime()
            ts.samples[#ts.samples + 1] = { y = ev.y, time = now }
            while #ts.samples > 1 and (now - ts.samples[1].time) > 0.15 do
                table.remove(ts.samples, 1)
            end

            local factor = self.overscrollFactor or RichText.overscrollFactor or 0.20
            local targetY = ts.startScroll - dy
            if self.overscrollBounce ~= false then
                local maxStretch = math.min(80, math.max(30, (self.h or 100) * 0.20))
                if targetY < 0 then
                    targetY = rubber(targetY, maxStretch, factor)
                elseif targetY > maxScroll then
                    targetY = maxScroll + rubber(targetY - maxScroll, maxStretch, factor)
                end
            else
                targetY = clamp(targetY, 0, maxScroll)
            end
            if self.scrollbar and self.scrollbar.visible then self.scrollbar:setValue(targetY, true) end
            self.scroll = targetY
            ev:stopPropagation()
        elseif maxScroll == 0 and (math.abs(dy) > 6 or math.abs(dx) > 6) then
            self._touch = nil
        end
    elseif t == "touchreleased" and self._touch and self._touch.id == ev.id then
        local ts = self._touch
        self._touch = nil
        if ts.scrolling then
            local samples = ts.samples
            local vy = 0
            if #samples >= 2 then
                local first = samples[1]
                local last = samples[#samples]
                local dt = last.time - first.time
                if dt > 0.005 and dt < 0.3 then
                    vy = -(last.y - first.y) / dt
                end
            end
            local maxV = 2400
            local maxScroll = self.scrollbar and self.scrollbar:getMax() or 0
            if (self.scroll or 0) < 0 and vy < 0 then
                vy = 0
            elseif (self.scroll or 0) > maxScroll and vy > 0 then
                vy = 0
            end
            self._scrollVelocity = clamp(vy, -maxV, maxV)
            self._isBouncing = true
            ev:stopPropagation()
        else
            local l = self:_linkAt(ts.startLx, ts.startLy)
            if l then
                self:emit("link", { url = l.url })
                ev:stopPropagation()
            elseif self.sel then
                self:clearSelection()
            end
        end
    elseif t == "keydown" and self.selectable then
        local key, handled = ev.key, true
        local page = self.scrollbar.page
        if ctrlDown() and key == "c" then
            self:copy()
        elseif ctrlDown() and key == "a" then
            self:selectAll()
        elseif key == "escape" and self.sel then
            self:clearSelection()
        elseif key == "down" then
            self:scrollTo(self.scroll + self.scrollbar.step / 3)
        elseif key == "up" then
            self:scrollTo(self.scroll - self.scrollbar.step / 3)
        elseif key == "pagedown" then
            self:scrollTo(self.scroll + page * 0.9)
        elseif key == "pageup" then
            self:scrollTo(self.scroll - page * 0.9)
        elseif key == "home" then
            self:scrollTo(0)
        elseif key == "end" then
            self:scrollTo(math.huge)
        else
            handled = false
        end
        if handled then ev:preventDefault() end
    end
end

---@param x? number
---@param y? number
---@return GUI.MenuItem[]
function RichText:getContextMenu(x, y)
    self:_syncLayout()
    local hasSel = self:getSelectedText() ~= ""
    local items = {}
    if x and y then
        local lx, ly = self:toLocal(x, y)
        local l = self:_linkAt(lx, ly)
        if l and l.url and l.url ~= "" then
            items[#items + 1] = {
                text = "Copy Link",
                action = function()
                    if love and love.system and love.system.setClipboardText then
                        love.system.setClipboardText(l.url)
                    end
                end,
            }
            items[#items + 1] = { separator = true }
        end
    end
    items[#items + 1] = { text = "Copy", shortcut = "Ctrl+C", enabled = hasSel, action = function() self:copy() end }
    items[#items + 1] = { text = "Select All", shortcut = "Ctrl+A", enabled = #(self._lines or {}) > 0, action = function() self:selectAll() end }
    return items
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

function RichText:_drawSelection(r, ox, oy, top, bottom)
    local from, to = self:_range()
    if not (from and to) then return end
    local color = self._selColor
    for i = from.line, to.line do
        local l = self._lines[i]
        if l.y + l.h >= top and l.y <= bottom then
            local x0 = (i == from.line) and charX(l, from.ch) or (l.toks[1] and l.toks[1].x or 0)
            local x1 = (i == to.line) and charX(l, to.ch) or (lineRight(l) + (l.maxX and 0 or 4))
            if l.maxX then x1 = min(x1, l.maxX - l.x) end
            if x1 > x0 then
                r:rect(round(ox + l.x + x0), round(oy + l.y), round(x1 - x0), l.h, color)
            end
        end
    end
end

function RichText:drawSelf(r, x, y)
    if Style.resolve(self, "bg") then Style.drawBackground(self, r, x, y) end
    self:_syncLayout()
    local items = self._items
    if not items then return end

    local bw = self._bw or 0
    local viewH = max(0, self.h - 2 * bw)
    local viewW = self.w - 2 * bw - (self._barW or 0)

    if r:pushClip(x + bw, y + bw, viewW, viewH) then
        local ox, oy = x, y - self.scroll
        local top, bottom = self.scroll, self.scroll + viewH
        r.gfx.setColor(1, 1, 1, r.alpha)
        local f = self._frame + 1
        self._frame = f

        local tall = self._tall or {}
        for i = 1, #tall do
            local it = tall[i]
            if it.y + it.h >= top and it.y <= bottom then it.draw(it, r, ox, oy) end
        end

        local bands = self._bands or {}
        for b = max(1, floor(top / BAND) + 1), floor(bottom / BAND) + 1 do
            local list = bands[b]
            if list then
                for k = 1, #list do
                    local it = list[k]
                    if it._f ~= f then
                        it._f = f
                        if it.y + it.h >= top and it.y <= bottom then it.draw(it, r, ox, oy) end
                    end
                end
            end
        end

        local live = self._live
        if #live > LIVE_CAP then
            local n, total = 0, #live
            for i = 1, total do
                local it = live[i]
                if it._f == f then n = n + 1; live[n] = it else it.groups, it.tb = nil, nil end
            end
            for i = n + 1, total do live[i] = nil end
        end

        if self.selectable then
            self:_drawSelection(r, ox, oy, top, bottom)
        end

        -- Hover feedback on links
        local ctx = self:getContext()
        if ctx and ctx.input.hovered == self and self.gx and ctx.input.mx and not self._drag then
            local l = self:_linkAt(ctx.input.mx - self.gx, ctx.input.my - self.gy)
            if l then r:rect(ox + l.x, oy + l.y, l.w, l.h, withAlpha(self._linkColor, 0.16), 2) end
        end
    end
    r:popClip()
end

return RichText