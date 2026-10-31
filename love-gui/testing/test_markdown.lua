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

T["markdown: hr and table fallback"] = function()
    local b = Markdown.parse("---\n\n| a | b |\n|---|---|\n| 1 | 2 |")
    A.eq(b[1].type, "hr")
    A.eq(b[2].type, "code")
end

T["markdown: empty input and CRLF"] = function()
    A.eq(#Markdown.parse(""), 0)
    A.eq(#Markdown.parse("a\r\n\r\nb"), 2)
end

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

return T
