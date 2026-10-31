-- Markdown: scrollable viewer for Markdown text (CommonMark subset, see render/markdown.lua).
--
-- The document is parsed once and laid out into a flat list of draw items (y-sorted per block);
-- only the items inside the viewport are drawn. Layout is redone when the text, the width or the
-- theme changes. Text is drawn from one `love.graphics.TextBatch` per (font, style) group per line:
-- italics shear the batch around the baseline (`draw`'s kx), faux bold is a second pass 1 px to the
-- right. No transform stack is used: the renderer's clip is a screen-space scissor.
-- Props: text, baseDir (folder for relative image paths), fontSize/fontPath/monoFontPath (style).
-- Style: link, codeBg, quoteBar, rule (colors), plus the usual bg/fg/padding/borderWidth.
-- API: setText(md), setFile(path), scrollTo(y), getContentHeight().
-- Events: "link" ({ url }) when a link is clicked.
-- Limitations: no tables (shown as plain code), no selection/copy, code lines are clipped, not wrapped.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Scrollbar = require(prefix .. ".scrollbar")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Parser = require(base .. ".render.markdown")
local Syntax = require(base .. ".syntax")

---Properties of `GUI.Markdown.new`.
---@class GUI.MarkdownProps : GUI.ElementProps
---@field text? string
---@field baseDir? string               # folder that relative image paths are resolved against

---Markdown viewer. `"link"` event (`ev.url`).
---@class GUI.Markdown : GUI.Widget
---@field new fun(props?: GUI.MarkdownProps): GUI.Markdown
---@field text string
---@field baseDir string|nil
local Markdown = Widget:extend()
Markdown.styleName = "markdown"
Markdown.defaultW, Markdown.defaultH = 420, 320

local HEADING_SCALE = { 2, 1.6, 1.35, 1.15, 1, 0.9 }
local LINE_SPACING = 1.25
local ITALIC_SHEAR = -0.2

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

local function round(v) return math.floor(v + 0.5) end

local function luminance(c) return 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3] end

local function withAlpha(c, a) return { c[1], c[2], c[3], (c[4] or 1) * a } end

function Markdown:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    el.focusable = true
    el.clipChildren = true
    el.scroll = 0
    el._dirty = true
    el._images = {}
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
    self:invalidateLayout()
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------

-- `st` is the state of one layout pass: renderer, fonts, colors and the output lists.

local function fontFor(st, size, mono)
    return st.r:getFont(round(size), mono and st.monoPath or st.bodyPath)
end

-- Splits spans into word tokens (with metrics) and hard breaks.
local function tokenize(st, spans, size, bold)
    local toks, pending = {}, false
    for _, s in ipairs(spans) do
        if s.brk then
            toks[#toks + 1] = { brk = true }
            pending = false
        else
            local mono = s.code
            local font = fontFor(st, mono and size * 0.9 or size, mono)
            local isBold, isItalic = s.bold or bold, s.italic
            local text = s.image and ("[" .. (s.text ~= "" and s.text or "image") .. "]") or s.text
            local first = true
            for space, word in text:gmatch("(%s*)(%S+)") do
                toks[#toks + 1] = {
                    text = word, font = font, bold = isBold, italic = isItalic, strike = s.strike,
                    code = s.code, link = s.link, space = (#space > 0) or (first and pending),
                    w = font:getWidth(word) + (isBold and 1 or 0),
                }
                first = false
            end
            pending = text:match("%s$") ~= nil
        end
    end
    return toks
end

-- Emits the draw item (and link hit boxes) of one finished line of tokens.
local function emitLine(st, line, x, y)
    local asc, desc = 0, 0
    for _, t in ipairs(line) do
        local b = t.font:getBaseline()
        asc, desc = math.max(asc, b), math.max(desc, t.font:getHeight() - b)
    end
    local lineH = math.max(1, round((asc + desc) * LINE_SPACING))
    local baseY = (lineH - (asc + desc)) / 2 + asc -- baseline, relative to the top of the line
    local gfx = st.r.gfx

    local groups, order, decos = {}, {}, {}
    local open = {} -- decoration/hit box that is still growing, by name: a run of tokens shares one
    -- Starts or extends the run `name` over token `t` (spaces between tokens are included).
    local function run(name, t, make)
        local d = open[name]
        if d then
            d.w = t.x + t.w - d.x
        else
            d = make()
            d.x, d.w = t.x, t.w
            open[name] = d
        end
        return d
    end
    for _, t in ipairs(line) do
        local key = tostring(t.font) .. (t.bold and "b" or "") .. (t.italic and "i" or "")
        local g = groups[key]
        if not g then
            g = { tb = gfx.newTextBatch(t.font), bold = t.bold, italic = t.italic }
            groups[key] = g
            order[#order + 1] = g
        end
        g.tb:add({ t.link and st.linkColor or st.fg, t.text }, t.x, baseY - t.font:getBaseline())

        local active = {}
        if t.code then active.code = true end
        if t.link then active["link:" .. t.link] = true end
        if t.strike then active.strike = true end
        for name in pairs(open) do
            if not active[name] then open[name] = nil end
        end
        if t.code then
            local d = run("code", t, function()
                local d = { kind = "rect", y = baseY - asc - 1, h = asc + desc + 2, color = st.codeBg }
                decos[#decos + 1] = d
                return d
            end)
            d.padded = true
        end
        if t.link then
            run("link:" .. t.link, t, function()
                local d = { kind = "line", y = baseY + 2, h = 1, color = st.linkColor, url = t.link }
                decos[#decos + 1] = d
                return d
            end)
        end
        if t.strike then
            run("strike", t, function()
                local d = { kind = "line", y = baseY - asc * 0.32, h = 1, color = st.fg }
                decos[#decos + 1] = d
                return d
            end)
        end
    end
    -- link hit boxes = the underline runs, in content coordinates
    for _, d in ipairs(decos) do
        if d.url then
            st.links[#st.links + 1] = { x = x + d.x, y = y, w = d.w, h = lineH, url = d.url }
        end
    end

    st.items[#st.items + 1] = {
        y = y, h = lineH,
        draw = function(r, ox, oy)
            local g = r.gfx
            local px, py = round(ox + x), round(oy + y)
            for _, d in ipairs(decos) do
                if d.kind == "rect" then r:rect(px + d.x - 2, py + d.y, d.w + 4, d.h, d.color, 3)
                else r:rect(px + d.x, py + round(d.y), d.w, d.h, d.color) end
            end
            g.setColor(1, 1, 1, r.alpha)
            for _, grp in ipairs(order) do
                if grp.italic then
                    -- shear around the baseline so the text leans without drifting sideways
                    g.draw(grp.tb, px, py + round(baseY), 0, 1, 1, 0, round(baseY), ITALIC_SHEAR, 0)
                    if grp.bold then g.draw(grp.tb, px + 1, py + round(baseY), 0, 1, 1, 0, round(baseY), ITALIC_SHEAR, 0) end
                else
                    g.draw(grp.tb, px, py)
                    if grp.bold then g.draw(grp.tb, px + 1, py) end
                end
            end
        end,
    }
    return lineH
end

-- Flow layout of inline spans in a column [x, x + w). Returns the new y and the first line's height.
local function layoutSpans(st, spans, x, w, y, size, bold)
    local toks = tokenize(st, spans, size, bold)
    local line, cx, first = {}, 0, nil
    local function flush()
        if #line == 0 then return end
        local h = emitLine(st, line, x, y)
        first = first or h
        y, line, cx = y + h, {}, 0
    end
    for _, t in ipairs(toks) do
        if t.brk then
            flush()
        else
            local sp = (#line > 0 and t.space) and t.font:getWidth(" ") or 0
            if #line > 0 and cx + sp + t.w > w then flush(); sp = 0 end
            t.x = cx + sp
            cx = t.x + t.w
            line[#line + 1] = t
        end
    end
    flush()
    return y, first or round(fontFor(st, size):getHeight() * LINE_SPACING)
end

local layoutBlocks

local function highlight(st, lang, code)
    local lexer = Syntax.get(lang)
    local lines = {}
    local state
    for line in (code .. "\n"):gmatch("(.-)\n") do
        local out = {}
        if lexer and #line <= 1000 then
            local toks
            toks, state = lexer.tokenize(line, state)
            local pos = 1
            for i = 1, #toks, 3 do
                local s, e, kind = toks[i], toks[i + 1], toks[i + 2]
                if s > pos then out[#out + 1] = st.fg; out[#out + 1] = line:sub(pos, s - 1) end
                out[#out + 1] = st.palette[kind] or st.fg
                out[#out + 1] = line:sub(s, e)
                pos = e + 1
            end
            if pos <= #line then out[#out + 1] = st.fg; out[#out + 1] = line:sub(pos) end
        else
            out = { st.fg, line }
        end
        lines[#lines + 1] = out
    end
    return lines
end

local function layoutCode(st, block, x, w, y)
    local pad = round(st.size * 0.6)
    local font = fontFor(st, st.size * 0.9, true)
    local lh = round(font:getHeight() * 1.2)
    local lines = highlight(st, block.lang, block.text)
    local tb = st.r.gfx.newTextBatch(font)
    for i, colored in ipairs(lines) do
        tb:add(colored, 0, (i - 1) * lh + round((lh - font:getHeight()) / 2))
    end
    local h = #lines * lh + 2 * pad
    st.items[#st.items + 1] = {
        y = y, h = h,
        draw = function(r, ox, oy)
            local px, py = round(ox + x), round(oy + y)
            r:rect(px, py, w, h, st.codeBg, 4)
            if r:pushClip(px + pad, py, w - 2 * pad, h) then
                r.gfx.setColor(1, 1, 1, r.alpha)
                r.gfx.draw(tb, px + pad, py + pad)
            end
            r:popClip()
        end,
    }
    return y + h
end

local function layoutList(st, block, x, w, y, depth)
    local size = st.size
    local indent = round(size * 1.8)
    for i, item in ipairs(block.items) do
        local y0 = y
        local y1, firstH = layoutBlocks(st, item.blocks, x + indent, w - indent, y, st.fg, depth + 1, true)
        local cy = y0 + firstH / 2
        local mx = x + indent - round(size * 0.55)
        local marker, fg = nil, st.fg
        if block.ordered then marker = (block.start + i - 1) .. "." end
        local font = fontFor(st, size)
        local item_y, item_h = y0, math.max(firstH, y1 - y0)
        st.items[#st.items + 1] = {
            y = item_y, h = firstH,
            draw = function(r, ox, oy)
                local px, py = ox + mx, oy + cy
                if item.task then
                    local s = round(size * 0.85)
                    local bx, by = round(px - s - 2), round(py - s / 2)
                    r:border(bx, by, s, s, fg, 1, 2)
                    if item.task == "checked" then
                        r:line({ bx + 3, by + s / 2, bx + s * 0.42, by + s - 4, bx + s - 3, by + 3 }, fg, 2)
                    end
                elseif marker then
                    r:print(marker, px - font:getWidth(marker), py - font:getHeight() / 2, fg, font)
                elseif depth % 3 == 0 then
                    r:circle(px - 4, py, 3, fg)
                elseif depth % 3 == 1 then
                    r:circle(px - 4, py, 3, fg, 1)
                else
                    r:rect(px - 7, py - 3, 6, 6, fg)
                end
            end,
        }
        y = y0 + item_h + (i < #block.items and round(size * 0.3) or 0)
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
    local h, dw, dh
    if img then
        local iw, ih = img:getDimensions()
        local scale = math.min(1, w / iw)
        dw, dh = round(iw * scale), round(ih * scale)
        h = dh
    else
        h = round(st.size * 2.2)
    end
    local font = fontFor(st, st.size)
    st.items[#st.items + 1] = {
        y = y, h = h,
        draw = function(r, ox, oy)
            local px, py = round(ox + x), round(oy + y)
            if img then
                r:image(img, px, py, dw, dh)
            else
                r:rect(px, py, w, h, st.codeBg, 4)
                r:printIn("[" .. (block.alt ~= "" and block.alt or block.src) .. "]", px, py, w, h, "center",
                    withAlpha(st.fg, 0.6), font)
            end
        end,
    }
    return y + h
end

-- Lays out `blocks` in the column [x, x + w) starting at y. Returns the new y (without the trailing
-- block gap) and the height of the first line. `tight` suppresses the gaps (list items).
layoutBlocks = function(st, blocks, x, w, y, fg, depth, tight)
    local gap = round(st.size * 0.8)
    local firstH
    local savedFg = st.fg
    st.fg = fg
    for i, block in ipairs(blocks) do
        local t = block.type
        local y0 = y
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
                st.items[#st.items + 1] = {
                    y = ry, h = 1,
                    draw = function(r, ox, oy) r:rect(round(ox + x), round(oy + ry), w, 1, st.rule) end,
                }
                y = ry + 1 + 2
            end
        elseif t == "code" then
            y = layoutCode(st, block, x, w, y)
            firstH = firstH or round(st.size * LINE_SPACING)
        elseif t == "quote" then
            local inset = round(st.size * 1.1)
            local fh
            y, fh = layoutBlocks(st, block.blocks, x + inset, w - inset, y, withAlpha(fg, 0.72), depth + 1)
            firstH = firstH or fh
            local qy, qh = y0, y - y0
            st.items[#st.items + 1] = {
                y = qy, h = qh,
                draw = function(r, ox, oy) r:rect(round(ox + x), round(oy + qy), 3, qh, st.quoteBar) end,
            }
        elseif t == "list" then
            y = layoutList(st, block, x, w, y, depth)
            firstH = firstH or round(st.size * LINE_SPACING)
        elseif t == "hr" then
            local ry = y + round(gap / 2)
            st.items[#st.items + 1] = {
                y = ry, h = 2,
                draw = function(r, ox, oy) r:rect(round(ox + x), round(oy + ry), w, 2, st.rule) end,
            }
            y = ry + 2
            firstH = firstH or 2
        elseif t == "image" then
            y = layoutImage(st, block, x, w, y)
            firstH = firstH or (y - y0)
        end
        if i < #blocks and not tight then y = y + gap
        elseif i < #blocks and tight then y = y + round(st.size * 0.4) end
    end
    st.fg = savedFg
    return y, firstH or round(st.size * LINE_SPACING)
end

-- Builds the item list for column width `w` (total width, minus padding).
function Markdown:_build(r, w)
    if not self._blocks then self._blocks = Parser.parse(self.text) end
    local pad = self:getStyle("padding", 10)
    local bg = self:getStyle("bg")
    local fg = self:getStyle("fg") or { 1, 1, 1, 1 }
    local dark = not (type(bg) == "table") or luminance(bg) < 0.5
    local st = {
        r = r, self = self, items = {}, links = {},
        size = self:getStyle("fontSize", 14),
        bodyPath = self:getStyle("fontPath"),
        monoPath = self:getStyle("monoFontPath") or self:getStyle("fontPath"),
        fg = fg,
        linkColor = self:getStyle("link") or { 0.3, 0.55, 1 },
        codeBg = self:getStyle("codeBg") or withAlpha(fg, 0.1),
        quoteBar = self:getStyle("quoteBar") or withAlpha(fg, 0.35),
        rule = self:getStyle("rule") or withAlpha(fg, 0.25),
        palette = dark and PALETTES.dark or PALETTES.light,
    }
    local y = layoutBlocks(st, self._blocks, pad, math.max(20, w - 2 * pad), pad, fg, 0)
    self._items, self._links, self._contentH = st.items, st.links, y + pad
end

-- Makes sure the layout matches the current width, deciding whether the scrollbar is needed.
function Markdown:_syncLayout()
    local ctx = self:getContext()
    if not ctx then return end
    local r = ctx:getRenderer()
    local bw = Style.inset(self)
    local size = self:getStyle("scrollbarSize", 14)
    local inner = self.w - 2 * bw
    local viewH = math.max(0, self.h - 2 * bw)
    local key = self.w .. "x" .. self.h
    if self._dirty or self._key ~= key then
        self:_build(r, inner)
        self._barW = nil
        if self._contentH > viewH and viewH > 0 then -- bar steals width: wrap again
            self:_build(r, inner - size)
            self._barW = size
        end
        self._key, self._dirty = key, false
    end
    local sb = self.scrollbar
    sb.visible = self._barW ~= nil
    sb:_setBounds(self.w - size - bw, bw, size, viewH)
    sb.step = round(self:getStyle("fontSize", 14) * LINE_SPACING * 3)
    sb:setRange(self._contentH, viewH)
    sb:setValue(self.scroll, true)
    self.scroll = sb.value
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
-- Input
---------------------------------------------------------------------------

function Markdown:_linkAt(lx, ly)
    local cy = ly + self.scroll
    for _, l in ipairs(self._links or {}) do
        if lx >= l.x and lx < l.x + l.w and cy >= l.y and cy < l.y + l.h then return l end
    end
end

function Markdown:handleEvent(ev)
    local t = ev.type
    if t == "wheel" then
        local sb = self.scrollbar
        if (ev.dy or 0) ~= 0 and sb.visible then
            sb:setValue(sb.value - ev.dy * sb.step, true)
            self.scroll = sb.value
            ev:stopPropagation()
        end
    elseif ev.target ~= self then
        return -- scrollbar events are handled by the scrollbar itself
    elseif t == "mousedown" and ev.button == 1 then
        local l = self:_linkAt(ev.lx, ev.ly)
        if l then self:emit("link", { url = l.url }) end
    elseif t == "keydown" then
        local page = self.scrollbar.page
        local key, handled = ev.key, true
        if key == "down" then self:scrollTo(self.scroll + self.scrollbar.step / 3)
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

function Markdown:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    self:_syncLayout()
    local items = self._items
    if not items then return end
    local bw = Style.inset(self)
    local viewH = math.max(0, self.h - 2 * bw)
    local viewW = self.w - 2 * bw - (self._barW or 0)
    if r:pushClip(x + bw, y + bw, viewW, viewH) then
        local ox, oy = x, y - self.scroll
        local top, bottom = self.scroll, self.scroll + viewH
        for _, it in ipairs(items) do
            if it.y + it.h >= top and it.y <= bottom then
                r.gfx.setColor(1, 1, 1, r.alpha)
                it.draw(r, ox, oy)
            end
        end
        -- hover feedback on links
        local ctx = self:getContext()
        if ctx and ctx.input.hovered == self and self.gx and ctx.input.mx then
            local l = self:_linkAt(ctx.input.mx - self.gx, ctx.input.my - self.gy)
            if l then r:rect(ox + l.x, oy + l.y, l.w, l.h, withAlpha(self:getStyle("link") or { 0.3, 0.55, 1 }, 0.16), 2) end
        end
    end
    r:popClip()
end

return Markdown
