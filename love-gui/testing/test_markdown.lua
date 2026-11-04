---@diagnostic disable
local A = require("love-gui.testing.assertions")
local Markdown = require("love-gui.render.markdown")

local T = {}

local function plain(spans)
    local t = {}
    for _, s in ipairs(spans) do t[#t + 1] = s.text end
    return table.concat(t)
end

T["markdown: headings and paragraphs"] = function()
    local b = Markdown.parse("# Title\n\nfirst line\nsecond line\n\n###### six")
    A.eq(#b, 3)
    A.eq(b[1].type, "heading"); A.eq(b[1].level, 1); A.eq(plain(b[1].spans), "Title")
    A.eq(b[2].type, "paragraph"); A.eq(plain(b[2].spans), "first line second line")
    A.eq(b[3].level, 6)
end

T["markdown: inline styles"] = function()
    local s = Markdown.parseInline("a **b** *c* ~~d~~ `e`")
    A.eq(plain(s), "a b c d e")
    A.truthy(s[2].bold); A.truthy(s[4].italic); A.truthy(s[6].strike); A.truthy(s[8].code)
    A.falsy(s[1].bold)
end

T["markdown: nested emphasis"] = function()
    local s = Markdown.parseInline("*a **b** c*")
    A.eq(#s, 3)
    A.truthy(s[1].italic and not s[1].bold)
    A.truthy(s[2].italic and s[2].bold)
    A.truthy(s[3].italic and not s[3].bold)
end

T["markdown: triple emphasis is bold italic"] = function()
    local s = Markdown.parseInline("x ***both*** y")
    A.eq(plain(s), "x both y")
    A.truthy(s[2].bold and s[2].italic)
end

T["markdown: snake_case and lone markers stay literal"] = function()
    A.eq(plain(Markdown.parseInline("snake_case_name and 2 * 3 * 4")), "snake_case_name and 2 * 3 * 4")
    A.eq(plain(Markdown.parseInline("**open")), "**open")
    A.eq(plain(Markdown.parseInline([[\*not\*]])), "*not*")
end

T["markdown: links, images and autolinks"] = function()
    local s = Markdown.parseInline("see [the **docs**](http://x.io/a) and https://y.io/b.")
    A.eq(plain(s), "see the docs and https://y.io/b.")
    A.eq(s[2].link, "http://x.io/a"); A.truthy(s[3].bold and s[3].link)
    A.eq(s[5].link, "https://y.io/b")
    local img = Markdown.parse("![logo](a/b.png)")
    A.eq(img[1].type, "image"); A.eq(img[1].src, "a/b.png"); A.eq(img[1].alt, "logo")
end

T["markdown: hard break"] = function()
    local s = Markdown.parseInline("a  \nb")
    A.eq(plain(s), "a\nb")
end

T["markdown: fenced code keeps content and lang"] = function()
    local b = Markdown.parse("```lua\nlocal x = 1\n\n# not a heading\n```\nafter")
    A.eq(b[1].type, "code"); A.eq(b[1].lang, "lua"); A.eq(b[1].text, "local x = 1\n\n# not a heading")
    A.eq(b[2].type, "paragraph")
end

T["markdown: quote with nested blocks"] = function()
    local b = Markdown.parse("> # T\n> text\n>\n> - item")
    A.eq(b[1].type, "quote")
    A.eq(b[1].blocks[1].type, "heading")
    A.eq(b[1].blocks[2].type, "paragraph")
    A.eq(b[1].blocks[3].type, "list")
end

T["markdown: lists (nested, ordered, tasks)"] = function()
    local b = Markdown.parse("- a\n- b\n  - b1\n  - b2\n- [x] done\n- [ ] todo\n\n3. x\n4. y")
    A.eq(b[1].type, "list"); A.falsy(b[1].ordered); A.eq(#b[1].items, 4)
    A.eq(b[1].items[2].blocks[2].type, "list"); A.eq(#b[1].items[2].blocks[2].items, 2)
    A.eq(b[1].items[3].task, "checked"); A.eq(b[1].items[4].task, "unchecked")
    A.truthy(b[2].ordered); A.eq(b[2].start, 3); A.eq(#b[2].items, 2)
end

T["markdown: horizontal rule"] = function()
    A.eq(Markdown.parse("---")[1].type, "hr")
    A.eq(Markdown.parse("a\n\n***\n\nb")[2].type, "hr")
end

T["markdown: tables with alignment, escaped pipes and ragged rows"] = function()
    local b = Markdown.parse("| a | **b** | c |\n|:--|:-:|--:|\n| 1 | x \\| y |\n| 2 | 3 | 4 | 5 |\n\nafter")
    A.eq(b[1].type, "table")
    A.eq(#b[1].header, 3)
    A.eq(b[1].aligns[1], "left"); A.eq(b[1].aligns[2], "center"); A.eq(b[1].aligns[3], "right")
    A.truthy(b[1].header[2][1].bold)
    A.eq(#b[1].rows, 2)
    A.eq(plain(b[1].rows[1][2]), "x | y")
    A.eq(#b[1].rows[1], 3); A.eq(plain(b[1].rows[1][3]), "") -- missing cell
    A.eq(#b[1].rows[2], 3)                                    -- extra cell dropped
    A.eq(b[2].type, "paragraph")
end

T["markdown: table needs a matching delimiter row"] = function()
    local b = Markdown.parse("| a | b |\n|---|\n| 1 | 2 |")
    A.eq(b[1].type, "paragraph")
end

T["markdown: empty input and CRLF"] = function()
    A.eq(#Markdown.parse(""), 0)
    A.eq(#Markdown.parse("a\r\n\r\nb"), 2)
end


---------------------------------------------------------------------------
-- Lexer (syntax/markdown.lua)
---------------------------------------------------------------------------

local Syntax = require("love-gui.syntax")

-- "text:kind" list of a line's tokens, and the state after it
local function kinds(line, state)
    local toks, out = Syntax.get("md").tokenize(line, state)
    local list = {}
    for i = 1, #toks, 3 do list[#list + 1] = line:sub(toks[i], toks[i + 1]) .. ":" .. toks[i + 2] end
    return list, out
end

local function has(list, item)
    for _, v in ipairs(list) do if v == item then return true end end
    return false
end

T["markdown lexer: registered under md and markdown"] = function()
    A.eq(Syntax.get("md").name, "markdown")
    A.eq(Syntax.get("Markdown").name, "markdown")
    A.eq(Syntax.forFile("README.md").name, "markdown")
end

T["markdown lexer: headings, rules and quotes"] = function()
    local h = kinds("## Title with `code`")
    A.truthy(has(h, "##:punct") and has(h, " Title with :keyword") and has(h, "`code`:string"))
    A.truthy(has(kinds("---"), "---:comment"))
    local q = kinds("> quoted **bold**")
    A.truthy(has(q, ">:operator") and has(q, "**bold**:builtin"))
    A.eq(#kinds("#notaheading"), 0)
end

T["markdown lexer: inline spans"] = function()
    local l = kinds("a **b** *c* ~~d~~ `e` \\* [t](http://x.io) ![i](p.png) https://y.io/z.")
    A.truthy(has(l, "**b**:builtin") and has(l, "*c*:constant") and has(l, "~~d~~:comment"))
    A.truthy(has(l, "`e`:string") and has(l, "\\*:escape"))
    A.truthy(has(l, "t:function") and has(l, "http://x.io:meta") and has(l, "p.png:meta"))
    A.truthy(has(l, "https://y.io/z:meta"))
    A.eq(#kinds("snake_case_name and 2 * 3 * 4"), 0)
end

T["markdown lexer: lists, tasks and tables"] = function()
    local b = kinds("  - [x] done *it*")
    A.truthy(has(b, "-:operator") and has(b, "[x]:constant") and has(b, "*it*:constant"))
    A.truthy(has(kinds("12. item"), "12.:operator"))
    local pipes = 0
    for _, v in ipairs(kinds("| a | `b` |")) do if v == "|:punct" then pipes = pipes + 1 end end
    A.eq(pipes, 3)
    A.truthy(has(kinds("|:--|--:|"), "|:--|--:|:punct"))
end

T["markdown lexer: fenced code uses the language lexer and closes"] = function()
    local open, s1 = kinds("```lua")
    A.truthy(has(open, "```:punct") and has(open, "lua:type"))
    A.truthy(s1 ~= nil)
    local code, s2 = kinds("local x = 1 -- c", s1)
    A.truthy(has(code, "local:keyword") and has(code, "-- c:comment"))
    A.eq(s2, s1)                                    -- still inside the fence
    local text = kinds("# not a heading here", s1)
    A.falsy(has(text, "#:punct"))
    local close, s4 = kinds("```", s1)
    A.truthy(has(close, "```:punct"))
    A.eq(s4, nil)
    -- a longer fence is not closed by a shorter one; unknown languages stay uncolored
    local _, long = kinds("````text")
    local mid, s5 = kinds("```", long)
    A.eq(#mid, 0); A.eq(s5, long)
end

T["markdown lexer: lua block comment state survives inside a fence"] = function()
    local _, s1 = kinds("```lua")
    local _, s2 = kinds("--[[ open", s1)
    local l, s3 = kinds("still comment ]] x", s2)
    A.truthy(s3 ~= nil)
    A.truthy(#l >= 1)
    local _, s4 = kinds("```", s3)
    A.eq(s4, nil)
end

---------------------------------------------------------------------------
-- Widget (real fonts

---------------------------------------------------------------------------
-- Widget (real fonts and TextBatches, recording gfx)
---------------------------------------------------------------------------

local GUI = require("love-gui")
local Renderer = require("love-gui.render.renderer")
local H = require("love-gui.testing.helpers")

local function setup(text, w, h)
    local g = H.fakeGfx()
    g.newFont = love.graphics.newFont
    g.newTextBatch = love.graphics.newTextBatch
    g.draw = function(...) g.calls[#g.calls + 1] = { "draw", ... } end
    local ctx = GUI.new({ width = 400, height = 300, renderer = Renderer.new({ graphics = g }) })
    local md = ctx:add(GUI.Markdown.new({ x = 0, y = 0, w = w or 300, h = h or 120, text = text }))
    ctx:update(0)
    return ctx, md, g
end

local LONG = "# Title\n\n" .. ("word "):rep(80) .. "\n\n- a\n- b\n\n```lua\nlocal x = 1\n```\n"

T["markdown widget: lays out blocks and shows the scrollbar when it overflows"] = function()
    local _, md = setup(LONG)
    A.truthy(md:getContentHeight() > 120)
    A.truthy(md.scrollbar.visible)
    local _, short = setup("hi", 300, 200)
    A.falsy(short.scrollbar.visible)
end

T["markdown widget: narrower width wraps into more lines"] = function()
    local _, md = setup(("word "):rep(60), 400, 400)
    local wide = md:getContentHeight()
    md:setSize(160, 400)
    A.truthy(md:getContentHeight() > wide)
end

T["markdown widget: scroll is clamped and setText resets it"] = function()
    local _, md = setup(LONG)
    md:scrollTo(1e6)
    A.eq(md.scroll, md:getContentHeight() - (md.h - 2 * 1))
    md:setText("# other")
    A.eq(md.scroll, 0)
end

T["markdown widget: clicking a link emits \"link\" with the url"] = function()
    local ctx, md = setup("see [docs](http://x.io) now", 300, 120)
    local c = H.counter(md, "link")
    md:getContentHeight()
    local l = md._links[1]
    A.truthy(l)
    H.click(ctx, md.x + l.x + 2, md.y + l.y + 2)
    A.eq(c.n, 1)
    A.eq(c.last.url, "http://x.io")
    H.click(ctx, md.x + 250, md.y + 100) -- empty area
    A.eq(c.n, 1)
end

T["markdown widget: draws only what is in the viewport"] = function()
    local ctx, md, g = setup(("para\n\n"):rep(200), 300, 100)
    g.calls = {}
    ctx:draw()
    local top = H.countCalls(g, "draw")
    A.truthy(top > 0 and top < 100) -- not one draw per paragraph of the whole document
end

-- text line (selection record) whose tokens contain `word`, and that token
local function findLine(md, word)
    for _, ln in ipairs(md._lines) do
        for _, tk in ipairs(ln.toks) do
            if tk.text:find(word, 1, true) then return ln, tk end
        end
    end
end

local TABLE = "| name | value |\n|:--|--:|\n| alpha | 1 |\n| beta | **2** |\n"

T["markdown widget: tables lay out as a grid of cells"] = function()
    local _, md = setup(TABLE, 300, 200)
    md:getContentHeight()
    local a, b = findLine(md, "alpha"), findLine(md, "1")
    A.truthy(a and b)
    A.eq(a.y, b.y)                       -- same row
    A.truthy(b.x + (select(2, findLine(md, "1")).x) > a.x) -- 2nd column is to the right
    local h, r1 = findLine(md, "name"), a
    A.truthy(r1.y > h.y)                 -- rows go down
    local ctxH = md:getContentHeight()
    A.truthy(ctxH > 3 * 14)
end

T["markdown widget: a table wider than the view shrinks its columns and wraps cells"] = function()
    local long = "| a | b |\n|---|---|\n| " .. ("word "):rep(30) .. " | x |\n"
    local _, md = setup(long, 220, 400)
    md:getContentHeight()
    local rows = 0
    for _, ln in ipairs(md._lines) do if ln.toks[1].text == "word" then rows = rows + 1 end end
    A.truthy(rows > 1)                   -- wrapped inside the cell
    for _, ln in ipairs(md._lines) do    -- never past the widget width
        A.truthy(ln.x + ln.toks[#ln.toks].x + ln.toks[#ln.toks].w <= 220 + 1)
    end
end

T["markdown widget: select all copies text with block breaks, markers and tabs"] = function()
    local _, md = setup("# Title\n\npara one\n\n- item a\n- item b\n\n" .. TABLE, 300, 300)
    md:selectAll()
    A.eq(md:getSelectedText(), "Title\n\npara one\n\n- item a\n- item b\n\nname\tvalue\nalpha\t1\nbeta\t2")
end

T["markdown widget: wrapped lines are copied as one paragraph"] = function()
    local _, md = setup(("word "):rep(60), 200, 300)
    md:selectAll()
    A.eq(md:getSelectedText(), ("word "):rep(59) .. "word")
end

T["markdown widget: mouse drag selects, double click selects a word"] = function()
    local ctx, md = setup("first line here\n\nsecond line there", 300, 200)
    md:getContentHeight()
    local l1, t1 = findLine(md, "first")
    local l2, t2 = findLine(md, "there")
    local x1, y1 = md.x + l1.x + t1.x + 1, md.y + l1.y + l1.h / 2
    local x2, y2 = md.x + l2.x + t2.x + t2.w + 20, md.y + l2.y + l2.h / 2
    ctx:mousemoved(x1, y1, 0, 0); ctx:mousepressed(x1, y1, 1, false, 1)
    ctx:mousemoved(x2, y2, 0, 0); ctx:mousereleased(x2, y2, 1, false, 1)
    A.eq(md:getSelectedText(), "first line here\n\nsecond line there")

    local sel = H.counter(md, "select")
    local lx, ly = md.x + l2.x + l2.toks[1].x + 4, md.y + l2.y + l2.h / 2
    H.click(ctx, lx, ly, 1)
    H.click(ctx, lx, ly, 2)
    A.eq(md:getSelectedText(), "second")
    A.truthy(sel.n >= 1)
    md:clearSelection()
    A.eq(md:getSelectedText(), "")
end

T["markdown widget: a click without dragging leaves no selection"] = function()
    local ctx, md = setup("hello world", 300, 100)
    md:getContentHeight()
    local l, t = findLine(md, "hello")
    H.click(ctx, md.x + l.x + t.x + 3, md.y + l.y + 3)
    A.eq(md:getSelectedText(), "")
    A.falsy(md:_range())
end

T["markdown widget: a height-only resize does not re-lay out"] = function()
    local _, md = setup("# T\n\ntext", 300, 200)
    md:getContentHeight()
    local builds, build = 0, md._build
    md._build = function(...) builds = builds + 1; return build(...) end
    md:setSize(300, 260)
    md:getContentHeight()
    A.eq(builds, 0)
    md:setSize(280, 260)                 -- a width change does
    md:getContentHeight()
    A.truthy(builds >= 1)
end

T["markdown widget: offscreen text batches are released"] = function()
    local ctx, md, g = setup(("para\n\n"):rep(1500), 300, 120)
    for step = 0, 40 do
        md:scrollTo(step * (md:getContentHeight() / 40))
        ctx:draw()
    end
    A.truthy(#md._live <= 700, "live batches: " .. #md._live) -- LIVE_CAP plus what is on screen
end

T["markdown widget: context menu copies selection, selects all and copies link URL"] = function()
    local clip = ""
    local origSet = love.system and love.system.setClipboardText
    love.system = love.system or {}
    love.system.setClipboardText = function(s) clip = tostring(s or "") end
    local ok, err = pcall(function()
        local ctx, md = setup("See [site](https://love2d.org) now", 300, 120)
        md:getContentHeight()
        local link = md._links[1]
        A.truthy(link)
        local lx, ly = md.x + link.x + 2, md.y + link.y + 2

        -- Right-click over the link includes "Copy Link"
        ctx:mousepressed(lx, ly, 2, false, 1)
        ctx:mousereleased(lx, ly, 2, false, 1)
        local menu = ctx.root.children[#ctx.root.children]
        A.truthy(menu and menu.isOpen)
        A.eq(menu.items[1].text, "Copy Link")
        menu:_choose(menu, 1)
        A.eq(clip, "https://love2d.org")

        -- Select All and Copy via context menu
        ctx:mousepressed(md.x + 2, md.y + 2, 2, false, 1)
        ctx:mousereleased(md.x + 2, md.y + 2, 2, false, 1)
        menu = ctx.root.children[#ctx.root.children]
        for i, it in ipairs(menu.items) do
            if it.text == "Select All" then menu:_choose(menu, i); break end
        end
        A.eq(md:getSelectedText(), "See site now")

        ctx:mousepressed(md.x + 2, md.y + 2, 2, false, 1)
        ctx:mousereleased(md.x + 2, md.y + 2, 2, false, 1)
        menu = ctx.root.children[#ctx.root.children]
        for i, it in ipairs(menu.items) do
            if it.text == "Copy" then menu:_choose(menu, i); break end
        end
        A.eq(clip, "See site now")
    end)
    love.system.setClipboardText = origSet
    if not ok then error(err, 0) end
end

return T
