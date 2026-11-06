-- Markdown: scrollable, selectable viewer for Markdown text (CommonMark + GFM tables, see
-- render/markdown.lua).
--
-- Pipeline: the text is parsed once; layout (redone when the text, the width or the theme changes)
-- turns the blocks into a flat list of draw items plus a list of text lines for selection. Drawing
-- visits only the items in the viewport, found through vertical bands.
--
-- Cost model: layout only measures (word widths are cached per font) and creates plain tables;
-- the `love.graphics.TextBatch`es are built on the first draw of a line and dropped again when the
-- live set grows past `LIVE_CAP` (offscreen ones first). Text is placed on integer pixels (batch
-- offsets included) so glyphs stay sharp. Italics shear the batch around the baseline (`draw`'s kx);
-- faux bold is a second pass 1 px to the right. No transform stack: the renderer's clip is a scissor.
--
-- Selection: mouse drag, double click (word), triple click (line), Ctrl+A, Ctrl+C. Copied text keeps
-- block breaks, list markers and tab-separated table cells.
-- Props: text, baseDir (folder for relative image paths). Style (`markdown`): link, codeBg,
-- quoteBar, rule, monoFontPath, selection plus the usual bg/fg/padding/fontSize/fontPath.
-- API: setText(md), setFile(path), scrollTo(y), getContentHeight(), getSelectedText(), selectAll(),
-- clearSelection(). Events: "link" ({ url }), "select" ({ text }) when the selection changes.
-- Limitations: code lines are clipped, not wrapped; images load from local files only.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Scrollbar = require(prefix .. ".scrollbar")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Parser = require(base .. ".render.markdown")
local Syntax = require(base .. ".syntax")
local utf8 = require("utf8")

---Properties of `GUI.Markdown.new`.
---@class GUI.MarkdownProps : GUI.ElementProps
---@field text? string
---@field baseDir? string               # folder that relative image paths are resolved against

---Markdown viewer. `"link"` event (`ev.url`), `"select"` event (`ev.text`).
---@class GUI.Markdown : GUI.Widget
---@field new fun(props?: GUI.MarkdownProps): GUI.Markdown
---@field text string
---@field baseDir string|nil
local Markdown = Widget:extend()
Markdown.styleName = "markdown"
Markdown.defaultW, Markdown.defaultH = 420, 320
Markdown.touchScroll = true
Markdown.overscrollBounce = true
Markdown.overscrollFactor = 0.20

local HEADING_SCALE = { 2, 1.6, 1.35, 1.15, 1, 0.9 }
local LINE_SPACING = 1.25
local ITALIC_SHEAR = -0.2
local BAND = 256        -- height of the vertical bands used to find the visible items
local TALL = 6          -- items spanning more bands than this are checked every frame instead
local LIVE_CAP = 600    -- text lines holding a TextBatch before the offscreen ones are dropped

local PALETTES = {
    dark = {
        keyword = { 0.78, 0.47, 0.87 }, string = { 0.6, 0.77, 0.47 }, comment = { 0.42, 0.46, 0.52 },
        number = { 0.82, 0.6, 0.4 }, constant = { 0.82, 0.6, 0.4 }, builtin = { 0.9, 0.75, 0.45 },
        ["function"] = { 0.38, 0.69, 0.94 }, type = { 0.9, 0.75, 0.45 }, operator = { 0.55, 0.78, 0.8 },
        property = { 0.88, 0.42, 0.46 }, tag = { 0.88, 0.42, 0.46 }, attr = { 0.82, 0.6, 0.4 },
        punct = { 0.6, 0.62, 0.68 }, escape = { 0.34, 0.71, 0.76 }, meta = { 0.55, 0.5, 0.7 },
    },
    light = {
        keyword = { 0.63, 0.13, 0.58 }, string = { 0.16, 0.5, 0.2 }, comment = { 0.45, 0.5, 0.55 },
        number = { 0.72, 0.36, 0.0 }, constant = { 0.72, 0.36, 0.0 }, builtin = { 0.0, 0.4, 0.6 },
        ["function"] = { 0.1, 0.3, 0.75 }, type = { 0.0, 0.45, 0.5 }, operator = { 0.3, 0.35, 0.4 },
        property = { 0.7, 0.15, 0.2 }, tag = { 0.7, 0.15, 0.2 }, attr = { 0.72, 0.36, 0.0 },
        punct = { 0.4, 0.42, 0.48 }, escape = { 0.0, 0.5, 0.55 }, meta = { 0.45, 0.35, 0.65 },
    },
}

local floor, max, min = math.floor, math.max, math.min
local function round(v) return floor(v + 0.5) end
local function luminance(c) return 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3] end
local function withAlpha(c, a) return { c[1], c[2], c[3], (c[4] or 1) * a } end
local function getTime() return love and love.timer and love.timer.getTime() or 0 end
local function clamp(v, lo, hi) return min(max(v, lo), hi) end
local function rubber(delta, maxStretch, factor)
    local raw = delta * factor
    return raw / (1 + math.abs(raw) / maxStretch)
end

function Markdown:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    el.focusable = true
    el.clipChildren = true
    el.scroll = 0
    el._dirty = true
    el._images = {}
    el._wcache = setmetatable({}, { __mode = "k" }) -- font -> word -> width (survives relayouts)
    el._live = {}
    el._frame = 0
    el._finfo = setmetatable({}, { __mode = "k" })  -- font -> { size, path }
    el._ifonts = setmetatable({}, { __mode = "k" }) -- font -> same face with `nearest` filtering (italics)
    local sb = Scrollbar.new({ vertical = true })
    sb.visible = false
    el.scrollbar = sb
    el:add(sb)
    sb:on("change", function(ev) el.scroll = ev.value end)
    return el
end

---Replaces the document.
---@param text string
function Markdown:setText(text)
    self.text = tostring(text or "")
    self._blocks = nil
    self._dirty = true
    self.sel = nil
    self:scrollTo(0)
    self:invalidateLayout()
end

---Loads a `.md` file through `love.filesystem`; relative images resolve against its folder.
---@param path string
---@return boolean ok
function Markdown:setFile(path)
    local data = love.filesystem.read(path)
    if not data then return false end
    self.baseDir = path:match("^(.*)/[^/]*$") or ""
    self._images = {}
    self:setText(data)
    return true
end

function Markdown:onThemeChanged()
    self._dirty = true
    self._wcache = setmetatable({}, { __mode = "k" })
    self._ifonts = setmetatable({}, { __mode = "k" })
    self:invalidateLayout()
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------

-- `st` is the state of one layout pass: renderer, fonts, colors and the output lists.

local function fontFor(st, size, mono)
    size = round(size)
    local key = size * 2 + (mono and 1 or 0)
    local f = st.fonts[key]
    if not f then
        local path = mono and st.monoPath or st.bodyPath
        f = st.r:getFont(size, path, st.fallbacks)
        st.fonts[key] = f
        st.finfo[f] = { size = size, path = path }
    end
    return f
end

-- Width of `str` in `font`, cached.
local function widthOf(st, font, str)
    local c = st.wcache[font]
    if not c then c = {}; st.wcache[font] = c end
    local w = c[str]
    if not w then w = font:getWidth(str); c[str] = w end
    return w
end

-- Rounded baseline/descent of a font (integers keep the lines on whole pixels).
local function metrics(st, font)
    local m = st.fm[font]
    if not m then
        local base = round(font:getBaseline())
        m = { asc = base, desc = round(font:getHeight()) - base, base = base }
        st.fm[font] = m
    end
    return m
end

-- Splits spans into word tokens (with metrics) and hard breaks.
local function tokenize(st, spans, size, bold)
    local toks, pending, n = {}, false, 0
    for si = 1, #spans do
        local s = spans[si]
        if s.brk then
            n = n + 1; toks[n] = { brk = true }
            pending = false
        else
            local mono = s.code
            local font = fontFor(st, mono and size * 0.9 or size, mono)
            local isBold, isItalic = s.bold or bold, s.italic
            local text = s.image and ("[" .. (s.text ~= "" and s.text or "image") .. "]") or s.text
            local special = (s.code or s.link or s.strike) and true or nil
            local first = true
            -- the style table is shared by every token of the span (tokens stay small: much less garbage)
            local style = { font = font, bold = isBold, italic = isItalic, strike = s.strike, code = s.code,
                link = s.link, special = special }
            local extra = isBold and 1 or 0
            for space, word in text:gmatch("(%s*)(%S+)") do
                n = n + 1
                toks[n] = { text = word, s = style, space = (#space > 0) or (first and pending),
                    w = widthOf(st, font, word) + extra }
                first = false
            end
            pending = text:match("%s$") ~= nil
        end
    end
    return toks
end

---------------------------------------------------------------------------
-- Drawing of items (shared functions: items are plain tables, no closure per item)
---------------------------------------------------------------------------

-- Same face as `font` with nearest filtering: at 1:1 and whole pixels it is identical to the shared
-- (linear) font, but a sheared glyph stays crisp instead of being smeared by bilinear sampling.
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

-- Builds the TextBatches of a text line: one per (font, bold, italic) group, tokens on whole pixels.
local function buildGroups(it, r)
    local gfx = r.gfx
    local groups, byKey = {}, {}
    local fg, linkColor, baseY = it.fg, it.linkColor, it.baseY
    for _, t in ipairs(it.toks) do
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
        g.tb:add({ t.s.link and linkColor or fg, t.text }, round(t.x), baseY - round(t.s.font:getBaseline()))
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
            if d.kind == "rect" then r:rect(px + d.x - 2, py + d.y, d.w + 4, d.h, d.color, 3)
            else r:rect(px + d.x, py + d.y, d.w, d.h, d.color) end
        end
    end
    local groups = it.groups or buildGroups(it, r)
    g.setColor(1, 1, 1, r.alpha)
    local by = it.baseY
    for i = 1, #groups do
        local grp = groups[i]
        if grp.italic then
            -- shear around the baseline so the text leans without drifting sideways
            g.draw(grp.tb, px, py + by, 0, 1, 1, 0, by, ITALIC_SHEAR, 0)
            if grp.bold then g.draw(grp.tb, px + 1, py + by, 0, 1, 1, 0, by, ITALIC_SHEAR, 0) end
        else
            g.draw(grp.tb, px, py)
            if grp.bold then g.draw(grp.tb, px + 1, py) end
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
        -- first draw: lex + build the batch
        local font = it.font
        local lexer = Syntax.get(it.lang)
        local tb = r.gfx.newTextBatch(font)
        local state
        for i, line in ipairs(it.rows) do
            local out = {}
            if lexer and #line <= 1000 then
                local toks
                toks, state = lexer.tokenize(line, state)
                local pos = 1
                for k = 1, #toks, 3 do
                    local s, e, kind = toks[k], toks[k + 1], toks[k + 2]
                    if s > pos then out[#out + 1] = it.fg; out[#out + 1] = line:sub(pos, s - 1) end
                    out[#out + 1] = it.palette[kind] or it.fg
                    out[#out + 1] = line:sub(s, e)
                    pos = e + 1
                end
                if pos <= #line then out[#out + 1] = it.fg; out[#out + 1] = line:sub(pos) end
            else
                out = { it.fg, line }
            end
            tb:add(out, 0, (i - 1) * it.lh + it.dy)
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

local function drawBorderBox(it, r, ox, oy)
    local px, py = round(ox + it.x), round(oy + it.y)
    for _, ry in ipairs(it.rowYs) do r:rect(px, py + ry, it.w, 1, it.color) end
    for _, cx in ipairs(it.colXs) do r:rect(px + cx, py, 1, it.h, it.color) end
    r:rect(px + it.w - 1, py, 1, it.h, it.color)
    r:rect(px, py + it.h - 1, it.w, 1, it.color)
end

local function drawBullet(it, r, ox, oy)
    local px, py = ox + it.x, oy + it.cy
    local fg, kind = it.fg, it.kind
    if kind == "task" then
        local s = it.size
        local bx, by = round(px - s - 2), round(py - s / 2)
        r:border(bx, by, s, s, fg, 1, 2)
        if it.checked then
            r:line({ bx + 3, by + s / 2, bx + s * 0.42, by + s - 4, bx + s - 3, by + 3 }, fg, 2)
        end
    elseif kind == "number" then
        r:print(it.label, round(px - it.labelW), round(py - it.font:getHeight() / 2), fg, it.font)
    elseif kind == 0 then r:circle(round(px - 4), round(py), 3, fg)
    elseif kind == 1 then r:circle(round(px - 4), round(py), 3, fg, 1)
    else r:rect(round(px - 7), round(py - 3), 6, 6, fg) end
end

local function drawImage(it, r, ox, oy)
    local px, py = round(ox + it.x), round(oy + it.y)
    if it.img then
        r:image(it.img, px, py, it.dw, it.h)
    else
        r:rect(px, py, it.w, it.h, it.bg, 4)
        r:printIn(it.label, px, py, it.w, it.h, "center", it.fg, it.font)
    end
end

---------------------------------------------------------------------------
-- Text lines
---------------------------------------------------------------------------

-- Emits one finished line of tokens (positions in `line[i].x` are relative to `x`). Returns its height.
local function emitLine(st, line, x, y, avail, align)
    local asc, desc, special = 0, 0, false
    local last = line[#line]
    for i = 1, #line do
        local t = line[i]
        local m = metrics(st, t.s.font)
        if m.asc > asc then asc = m.asc end
        if m.desc > desc then desc = m.desc end
        if t.s.special then special = true end
    end
    local lineH = max(1, round((asc + desc) * LINE_SPACING))
    local baseY = floor((lineH - (asc + desc)) / 2) + asc -- whole pixels

    if align and align ~= "left" and avail then
        local free = avail - (last.x + last.w)
        local shift = align == "center" and floor(free / 2) or free
        if shift > 0 then for i = 1, #line do line[i].x = line[i].x + shift end end
    end

    local decos
    if special then
        decos = {}
        local open = {} -- name -> decoration that is still growing (a run of tokens shares one)
        for i = 1, #line do
            local t = line[i]
            local active = {}
            if t.s.code then active.code = true end
            if t.s.link then active["link:" .. t.s.link] = true end
            if t.s.strike then active.strike = true end
            for name in pairs(open) do if not active[name] then open[name] = nil end end
            for name in pairs(active) do
                local d = open[name]
                if d then
                    d.w = t.x + t.w - d.x
                else
                    if name == "code" then
                        d = { kind = "rect", y = baseY - asc - 1, h = asc + desc + 2, color = st.codeBg }
                    elseif name == "strike" then
                        d = { kind = "line", y = round(baseY - asc * 0.32), h = 1, color = st.fg }
                    else
                        d = { kind = "line", y = baseY + 2, h = 1, color = st.linkColor, url = t.s.link }
                    end
                    d.x, d.w = t.x, t.w
                    open[name] = d
                    decos[#decos + 1] = d
                end
            end
        end
        for _, d in ipairs(decos) do
            if d.url then st.links[#st.links + 1] = { x = x + d.x, y = y, w = d.w, h = lineH, url = d.url } end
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

-- Flow layout of inline spans in a column [x, x + w). Returns the new y and the first line's height.
local function layoutSpans(st, spans, x, w, y, size, bold, align)
    local toks = tokenize(st, spans, size, bold)
    local line, cx, firstH, n = {}, 0, nil, 0
    local function flush()
        if n == 0 then return end
        local h = emitLine(st, line, x, y, w, align)
        firstH = firstH or h
        y, line, cx, n = y + h, {}, 0, 0
        st.sep = " " -- the next line continues the paragraph
    end
    for i = 1, #toks do
        local t = toks[i]
        if t.brk then
            flush()
            st.sep = "\n"
        else
            local sp = (n > 0 and t.space) and widthOf(st, t.s.font, " ") or 0
            if n > 0 and cx + sp + t.w > w then flush(); sp = 0 end
            t.x = cx + sp
            cx = t.x + t.w
            n = n + 1
            line[n] = t
        end
    end
    flush()
    return y, firstH or round(fontFor(st, size):getHeight() * LINE_SPACING)
end

local layoutBlocks

local function layoutCode(st, block, x, w, y)
    st.prefix = nil
    local pad = round(st.size * 0.6)
    local font = fontFor(st, st.size * 0.9, true)
    local lh = round(font:getHeight() * 1.2)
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
        rows = rows, lang = block.lang, fg = st.fg, bg = st.codeBg, palette = st.palette, live = st.live,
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
        if i > 1 then st.sep = "\n" end -- the first item keeps the separator of the block before the list
        st.prefix = item.task and (item.task == "checked" and "[x] " or "[ ] ") or (number and (number .. " ") or "- ")
        local y1, firstH = layoutBlocks(st, item.blocks, x + indent, w - indent, y, st.fg, depth + 1, true)
        local bullet = { draw = drawBullet, y = y0, h = firstH, cy = y0 + firstH / 2, fg = st.fg, size = round(size * 0.85) }
        bullet.x = x + indent - round(size * 0.55)
        if item.task then bullet.kind, bullet.checked = "task", item.task == "checked"
        elseif number then bullet.kind, bullet.label, bullet.font, bullet.labelW = "number", number, font, widthOf(st, font, number)
        else bullet.kind = depth % 3 end
        st.items[#st.items + 1] = bullet
        y = y0 + max(firstH, y1 - y0) + (i < #block.items and round(size * 0.3) or 0)
    end
    return y
end

local function loadImage(self, src)
    local cached = self._images[src]
    if cached ~= nil then return cached or nil end
    ---@type love.Image|false
    local img = false
    if not src:match("^%a[%w+.-]*://") then
        local path = (self.baseDir and self.baseDir ~= "" and (self.baseDir .. "/") or "") .. src
        local ok, res = pcall(love.graphics.newImage, path)
        if ok then img = res end
    end
    self._images[src] = img
    return img or nil
end

local function layoutImage(st, block, x, w, y)
    local img = loadImage(st.self, block.src)
    local h, dw
    if img then
        local iw, ih = img:getDimensions()
        local scale = min(1, w / iw)
        dw, h = round(iw * scale), round(ih * scale)
    else
        h = round(st.size * 2.2)
    end
    st.items[#st.items + 1] = {
        draw = drawImage, x = x, y = y, w = w, h = h, dw = dw, img = img, bg = st.codeBg,
        fg = withAlpha(st.fg, 0.6), font = fontFor(st, st.size),
        label = "[" .. (block.alt ~= "" and block.alt or block.src) .. "]",
    }
    return y + h
end

-- Natural (one-line) and minimum (longest word) widths of a cell.
local function measureCell(st, spans, size, bold)
    local natural, minimum, n = 0, 0, 0
    for _, t in ipairs(tokenize(st, spans, size, bold)) do
        if not t.brk then
            natural = natural + t.w + ((n > 0 and t.space) and widthOf(st, t.s.font, " ") or 0)
            if t.w > minimum then minimum = t.w end
            n = n + 1
        end
    end
    return natural, minimum
end

local function layoutTable(st, block, x, w, y)
    st.prefix = nil
    local size = st.size
    local cpx, cpy = round(size * 0.6), round(size * 0.3)
    local ncols = #block.header
    local allRows = { block.header }
    for _, row in ipairs(block.rows) do allRows[#allRows + 1] = row end

    -- column widths: natural when it fits; otherwise minimums first, then the rest by need
    local nat, mn = {}, {}
    for c = 1, ncols do nat[c], mn[c] = 0, 0 end
    for ri, row in ipairs(allRows) do
        for c = 1, ncols do
            local a, b = measureCell(st, row[c] or {}, size, ri == 1)
            if a > nat[c] then nat[c] = a end
            if b > mn[c] then mn[c] = b end
        end
    end
    local sumNat, sumMin = 0, 0
    for c = 1, ncols do
        nat[c], mn[c] = nat[c] + 2 * cpx, mn[c] + 2 * cpx
        sumNat, sumMin = sumNat + nat[c], sumMin + mn[c]
    end
    local widths = {}
    if sumNat <= w then
        for c = 1, ncols do widths[c] = nat[c] end
    elseif sumMin >= w then
        for c = 1, ncols do widths[c] = mn[c] end -- does not fit even at minimum: overflows to the right
    else
        local extra, need = w - sumMin, sumNat - sumMin
        for c = 1, ncols do widths[c] = mn[c] + floor(extra * (nat[c] - mn[c]) / need) end
    end
    local tableW, colXs, cx = 0, {}, 0
    for c = 1, ncols do
        if c > 1 then colXs[#colXs + 1] = cx end
        cx = cx + widths[c]
    end
    tableW = cx

    local rowYs, ty = {}, y
    local lineH = round((fontFor(st, size):getHeight()) * LINE_SPACING)
    for ri, row in ipairs(allRows) do
        if ri > 1 then rowYs[#rowYs + 1] = ty - y end
        local bg
        if ri == 1 then bg = withAlpha(st.fg, 0.12) elseif ri % 2 == 1 then bg = withAlpha(st.fg, 0.05) end
        local bgItem
        if bg then
            bgItem = { draw = drawRect, x = x, y = ty, w = tableW, h = 0, color = bg }
            st.items[#st.items + 1] = bgItem
        end
        local rowEnd, colX = ty + lineH + 2 * cpy, 0
        for c = 1, ncols do
            st.sep = c > 1 and "\t" or (ri > 1 and "\n" or st.sep)
            local ey = layoutSpans(st, row[c] or {}, x + colX + cpx, widths[c] - 2 * cpx, ty + cpy, size, ri == 1,
                block.aligns[c])
            rowEnd = max(rowEnd, ey + cpy)
            colX = colX + widths[c]
        end
        if bgItem then bgItem.h = rowEnd - ty end
        ty = rowEnd
    end
    st.items[#st.items + 1] = {
        draw = drawBorderBox, x = x, y = y, w = tableW, h = ty - y, rowYs = rowYs, colXs = colXs, color = st.rule,
    }
    return ty
end

-- Lays out `blocks` in the column [x, x + w) starting at y. Returns the new y (without the trailing
-- block gap) and the height of the first line. `tight` shrinks the gaps (list items).
layoutBlocks = function(st, blocks, x, w, y, fg, depth, tight)
    local gap = round(st.size * 0.8)
    local firstH
    local savedFg = st.fg
    st.fg = fg
    for i, block in ipairs(blocks) do
        local t = block.type
        local y0 = y
        if i > 1 then st.sep = tight and "\n" or "\n\n" end
        if t == "paragraph" then
            local fh
            y, fh = layoutSpans(st, block.spans, x, w, y, st.size)
            firstH = firstH or fh
        elseif t == "heading" then
            local size = st.size * HEADING_SCALE[block.level]
            local fh
            y, fh = layoutSpans(st, block.spans, x, w, y, size, true)
            firstH = firstH or fh
            if block.level <= 2 then
                local ry = y + 3
                st.items[#st.items + 1] = { draw = drawRect, x = x, y = ry, w = w, h = 1, color = st.rule }
                y = ry + 3
            end
        elseif t == "code" then
            y = layoutCode(st, block, x, w, y)
            firstH = firstH or round(st.size * LINE_SPACING)
        elseif t == "table" then
            y = layoutTable(st, block, x, w, y)
            firstH = firstH or round(st.size * LINE_SPACING)
        elseif t == "quote" then
            local inset = round(st.size * 1.1)
            local fh
            y, fh = layoutBlocks(st, block.blocks, x + inset, w - inset, y, withAlpha(fg, 0.72), depth + 1)
            firstH = firstH or fh
            st.items[#st.items + 1] = { draw = drawRect, x = x, y = y0, w = 3, h = y - y0, color = st.quoteBar }
        elseif t == "list" then
            y = layoutList(st, block, x, w, y, depth)
            firstH = firstH or round(st.size * LINE_SPACING)
        elseif t == "hr" then
            local ry = y + round(gap / 2)
            st.items[#st.items + 1] = { draw = drawRect, x = x, y = ry, w = w, h = 2, color = st.rule }
            y = ry + 2
            firstH = firstH or 2
        elseif t == "image" then
            y = layoutImage(st, block, x, w, y)
            firstH = firstH or (y - y0)
        end
        if i < #blocks then y = y + (tight and round(st.size * 0.4) or gap) end
    end
    st.fg = savedFg
    return y, firstH or round(st.size * LINE_SPACING)
end

-- Builds the item list for total width `w`.
function Markdown:_build(r, w)
    if not self._blocks then self._blocks = Parser.parse(self.text) end
    local pad = self:getStyle("padding", 10)
    local bg = self:getStyle("bg")
    local fg = self:getStyle("fg") or { 1, 1, 1, 1 }
    local dark = not (type(bg) == "table") or luminance(bg) < 0.5
    local linkColor = self:getStyle("link") or { 0.3, 0.55, 1 }
    self._live = {} -- batches of the previous layout are garbage now
    local st = {
        r = r, self = self, items = {}, links = {}, lines = {}, live = self._live,
        fonts = {}, fm = {}, wcache = self._wcache, finfo = self._finfo, ifonts = self._ifonts, sep = "", prefix = nil,
        size = self:getStyle("fontSize", 14),
        bodyPath = self:getStyle("fontPath"),
        monoPath = self:getStyle("monoFontPath") or self:getStyle("fontPath"),
        fallbacks = self:getStyle("fontFallbacks") or self:getStyle("fallbackFonts"),
        fg = fg, linkColor = linkColor,
        codeBg = self:getStyle("codeBg") or withAlpha(fg, 0.1),
        quoteBar = self:getStyle("quoteBar") or withAlpha(fg, 0.35),
        rule = self:getStyle("rule") or withAlpha(fg, 0.25),
        palette = dark and PALETTES.dark or PALETTES.light,
    }
    local y = layoutBlocks(st, self._blocks, pad, max(20, w - 2 * pad), pad, fg, 0)
    self._items, self._links, self._lines, self._contentH = st.items, st.links, st.lines, y + pad
    self._selColor = withAlpha(self:getStyle("selection") or linkColor, 0.4)
    self._linkColor = linkColor
    self._sorted = nil
    self.sel = nil -- line indices belong to the previous layout

    -- vertical bands: which items intersect each BAND px slice (in draw order)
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

-- Makes sure the layout matches the current size, deciding whether the scrollbar is needed.
-- A no-op unless the text, the width or the theme changed. A pure height change only re-lays out
-- when the scrollbar appears or disappears (it takes width from the text).
function Markdown:_syncLayout()
    local ctx = self:getContext()
    if not ctx then return end
    local sameW = self._kw == self.w and not self._dirty
    if sameW and self._kh == self.h then return end
    local bw = Style.inset(self)
    local size = self:getStyle("scrollbarSize", 14)
    local viewH = max(0, self.h - 2 * bw)
    local needBar = sameW and self._contentH > viewH and viewH > 0
    if not sameW or needBar ~= (self._barW ~= nil) then
        -- The bar steals width from the text, so the guess matters: start from the previous state and
        -- only lay out a second time when the guess was wrong (the common case is a single pass).
        local r, inner = ctx:getRenderer(), self.w - 2 * bw
        if self._barW then
            self:_build(r, inner - size)
            if self._contentH <= viewH or viewH <= 0 then self:_build(r, inner); self._barW = nil end
        else
            self:_build(r, inner)
            if self._contentH > viewH and viewH > 0 then self:_build(r, inner - size); self._barW = size end
        end
    end
    self._kw, self._kh, self._dirty, self._bw = self.w, self.h, false, bw
    local sb = self.scrollbar
    sb.visible = self._barW ~= nil
    sb:_setBounds(self.w - size - bw, bw, size, viewH)
    sb.step = round(self:getStyle("fontSize", 14) * LINE_SPACING * 3)
    sb:setRange(self._contentH, viewH)
    sb:setValue(self.scroll, true)
    if not self._isBouncing and not self._touch then
        self.scroll = sb.value
    end
end

function Markdown:layoutSelf()
    self:_syncLayout()
end

---@return number
function Markdown:getContentHeight()
    self:_syncLayout()
    return self._contentH or 0
end

---@param y number
function Markdown:scrollTo(y)
    self:_syncLayout()
    self.scrollbar:setValue(y, true)
    self.scroll = self.scrollbar.value
end

---------------------------------------------------------------------------
-- Selection
---------------------------------------------------------------------------

-- Plain text of a line and the character index where each token starts (computed on demand).
local function ensureText(line)
    if line.text then return end
    local parts, ci = {}, 0
    for i, t in ipairs(line.toks) do
        if i > 1 and t.space then parts[#parts + 1] = " "; ci = ci + 1 end
        t.ci = ci
        t.n = utf8.len(t.text) or #t.text
        parts[#parts + 1] = t.text
        ci = ci + t.n
    end
    line.text, line.len = table.concat(parts), ci
end

-- Substring of `s` by character range (0-based start, count).
local function usub(s, from, to)
    local b0 = utf8.offset(s, from + 1) or (#s + 1)
    local b1 = (utf8.offset(s, to + 1) or (#s + 1)) - 1
    return s:sub(b0, b1)
end

-- x (relative to the line origin) of the boundary before character `ch`.
local function charX(line, ch)
    ensureText(line)
    local toks = line.toks
    local prev
    for i = 1, #toks do
        local t = toks[i]
        if ch < t.ci then return prev and (prev.x + prev.w) or t.x end -- on the space before `t`
        if ch <= t.ci + t.n then
            if ch == t.ci then return t.x end
            return t.x + t.s.font:getWidth(usub(t.text, 0, ch - t.ci))
        end
        prev = t
    end
    return prev and (prev.x + prev.w) or 0
end

-- Character boundary nearest to x (relative to the line origin).
local function xChar(line, lx)
    ensureText(line)
    local toks = line.toks
    local prev
    for i = 1, #toks do
        local t = toks[i]
        if lx < t.x then -- in the gap before `t`
            if not prev then return 0 end
            return (lx - (prev.x + prev.w) < t.x - lx) and (prev.ci + prev.n) or t.ci
        end
        if lx < t.x + t.w then
            local best, bestD = t.ci, math.huge
            for k = 0, t.n do
                local d = math.abs(t.x + t.s.font:getWidth(usub(t.text, 0, k)) - lx)
                if d < bestD then best, bestD = t.ci + k, d else break end
            end
            return best
        end
        prev = t
    end
    return line.len
end

local function lineRight(line)
    local last = line.toks[#line.toks]
    return last and (last.x + last.w) or 0
end

-- Lines sorted by y then x, for hit testing (table cells share a y).
function Markdown:_sortedLines()
    if self._sorted then return self._sorted end
    local s, maxH = {}, 1
    for i, l in ipairs(self._lines or {}) do s[i] = l; if l.h > maxH then maxH = l.h end end
    table.sort(s, function(a, b) if a.y ~= b.y then return a.y < b.y end return a.x < b.x end)
    self._sorted, self._maxLineH = s, maxH
    return s
end

-- Selection position under the content point (lx, cy): { line = index, ch = boundary } or nil.
function Markdown:_posAt(lx, cy)
    local s = self:_sortedLines()
    if #s == 0 then return nil end
    -- first line that could still contain cy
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
    -- in a gap: the nearest line above (the first one when the point is above everything)
    local line = best or lastAbove or s[max(1, lo - 1)]
    local ch = xChar(line, lx - line.x)
    return { line = line.idx, ch = ch }
end

local function posLess(a, b) return a.line < b.line or (a.line == b.line and a.ch < b.ch) end

-- Ordered selection range { from, to } or nil when empty.
function Markdown:_range()
    local sel = self.sel
    if not sel or not sel.a or not sel.b then return nil end
    if sel.a.line == sel.b.line and sel.a.ch == sel.b.ch then return nil end
    if posLess(sel.b, sel.a) then return sel.b, sel.a end
    return sel.a, sel.b
end

---@return string
function Markdown:getSelectedText()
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

function Markdown:_selectionChanged()
    self:emit("select", { text = self:getSelectedText() })
end

function Markdown:selectAll()
    self:_syncLayout()
    local n = #(self._lines or {})
    if n == 0 then return end
    local last = self._lines[n]
    ensureText(last)
    self.sel = { a = { line = 1, ch = 0 }, b = { line = n, ch = last.len } }
    self:_selectionChanged()
end

function Markdown:clearSelection()
    if self.sel then self.sel = nil; self:_selectionChanged() end
end

---Copies the selected text to the system clipboard.
function Markdown:copy()
    local text = self:getSelectedText()
    if text ~= "" and love and love.system and love.system.setClipboardText then
        love.system.setClipboardText(text)
    end
end

---@param x? number
---@param y? number
---@return GUI.MenuItem[]
function Markdown:getContextMenu(x, y)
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

local function isWordChar(c) return c > 127 or (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95 end

-- Selects the word (or the whole line) at a position.
function Markdown:_selectAround(pos, wholeLine)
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
-- Input
---------------------------------------------------------------------------

function Markdown:_linkAt(lx, ly)
    local cy = ly + self.scroll
    for _, l in ipairs(self._links or {}) do
        if lx >= l.x and lx < l.x + l.w and cy >= l.y and cy < l.y + l.h then return l end
    end
end

-- Moves the selection focus to the mouse (kept in `_mx/_my`, local coordinates).
function Markdown:_dragTo()
    local pos = self:_posAt(self._mx, self._my + self.scroll)
    if pos and self.sel then
        self.sel.b = pos
        self:_selectionChanged()
    end
end

function Markdown:updateSelf(dt)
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
    return love.keyboard and love.keyboard.isDown("lctrl", "rctrl")
end

function Markdown:handleEvent(ev)
    local t = ev.type
    if t == "wheel" then
        local sb = self.scrollbar
        if (ev.dy or 0) ~= 0 and sb.visible then
            sb:setValue(sb.value - ev.dy * sb.step, true)
            self.scroll = sb.value
            ev:stopPropagation()
            if self._drag then self:_dragTo() end
        end
    elseif ev.target ~= self then
        return -- scrollbar events are handled by the scrollbar itself
    elseif t == "mousedown" and ev.button == 1 and not ev.istouch then
        self:_syncLayout()
        local l = self:_linkAt(ev.lx, ev.ly)
        if l then
            self:emit("link", { url = l.url })
            return
        end
        local pos = self:_posAt(ev.lx, ev.ly + self.scroll)
        if not pos then return end
        local presses = ev.presses or 1
        if presses >= 3 then self:_selectAround(pos, true)
        elseif presses == 2 then self:_selectAround(pos, false)
        else self.sel = { a = pos, b = { line = pos.line, ch = pos.ch } } end
        self._drag, self._mx, self._my = presses == 1, ev.lx, ev.ly
        if self._drag then self:captureMouse() end
        self:_selectionChanged()
    elseif t == "mousemove" and self._drag then
        self._mx, self._my = ev.lx, ev.ly
        self:_dragTo()
    elseif t == "mouseup" and ev.button == 1 and self._drag then
        self._drag = false
        self:releaseMouse()
        if not self:_range() then self.sel = nil end
    elseif t == "touchpressed" then
        if self.touchScroll ~= false then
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

            local factor = self.overscrollFactor or Markdown.overscrollFactor or 0.20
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
            self.scrollbar:setValue(targetY, true)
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
    elseif t == "keydown" then
        local key, handled = ev.key, true
        local page = self.scrollbar.page
        if ctrlDown() and key == "c" then
            local text = self:getSelectedText()
            if text ~= "" and love.system and love.system.setClipboardText then love.system.setClipboardText(text) end
        elseif ctrlDown() and key == "a" then self:selectAll()
        elseif key == "escape" and self.sel then self:clearSelection()
        elseif key == "down" then self:scrollTo(self.scroll + self.scrollbar.step / 3)
        elseif key == "up" then self:scrollTo(self.scroll - self.scrollbar.step / 3)
        elseif key == "pagedown" then self:scrollTo(self.scroll + page * 0.9)
        elseif key == "pageup" then self:scrollTo(self.scroll - page * 0.9)
        elseif key == "home" then self:scrollTo(0)
        elseif key == "end" then self:scrollTo(math.huge)
        else handled = false end
        if handled then ev:preventDefault() end
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

-- Highlight rectangles of the selection that are inside the viewport.
function Markdown:_drawSelection(r, ox, oy, top, bottom)
    local from, to = self:_range()
    if not (from and to) then return end
    local color = self._selColor
    for i = from.line, to.line do
        local l = self._lines[i]
        if l.y + l.h >= top and l.y <= bottom then
            local x0 = (i == from.line) and charX(l, from.ch) or (l.toks[1] and l.toks[1].x or 0)
            local x1
            if i == to.line then
                x1 = charX(l, to.ch)
            else
                x1 = lineRight(l) + (l.maxX and 0 or 4) -- a little extra on lines that continue
            end
            if l.maxX then x1 = min(x1, l.maxX - l.x) end
            if x1 > x0 then r:rect(round(ox + l.x + x0), round(oy + l.y), round(x1 - x0), l.h, color) end
        end
    end
end

function Markdown:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    self:_syncLayout()
    local items = self._items
    if not items then return end
    local bw = self._bw
    local viewH = max(0, self.h - 2 * bw)
    local viewW = self.w - 2 * bw - (self._barW or 0)
    if r:pushClip(x + bw, y + bw, viewW, viewH) then
        local ox, oy = x, y - self.scroll
        local top, bottom = self.scroll, self.scroll + viewH
        r.gfx.setColor(1, 1, 1, r.alpha)
        local f = self._frame + 1
        self._frame = f
        local tall = self._tall
        for i = 1, #tall do
            local it = tall[i]
            if it.y + it.h >= top and it.y <= bottom then it.draw(it, r, ox, oy) end
        end
        local bands = self._bands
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
        -- drop the batches of lines that are not on screen once too many are alive
        local live = self._live
        if #live > LIVE_CAP then
            local n, total = 0, #live
            for i = 1, total do
                local it = live[i]
                if it._f == f then n = n + 1; live[n] = it else it.groups, it.tb = nil, nil end
            end
            for i = n + 1, total do live[i] = nil end
        end

        self:_drawSelection(r, ox, oy, top, bottom)

        -- hover feedback on links
        local ctx = self:getContext()
        if ctx and ctx.input.hovered == self and self.gx and ctx.input.mx and not self._drag then
            local l = self:_linkAt(ctx.input.mx - self.gx, ctx.input.my - self.gy)
            if l then r:rect(ox + l.x, oy + l.y, l.w, l.h, withAlpha(self._linkColor, 0.16), 2) end
        end
    end
    r:popClip()
end

return Markdown
