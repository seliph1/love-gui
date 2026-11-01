---@diagnostic disable
local A = require("love-gui.testing.assertions")
local GUI = require("love-gui")
local BBCode = require("love-gui.render.bbcode")
local Renderer = require("love-gui.render.renderer")
local H = require("love-gui.testing.helpers")

local T = {}

---------------------------------------------------------------------------
-- BBCode Parser Tests
---------------------------------------------------------------------------

T["bbcode: parseColor hex, named and rgb"] = function()
    local cRed = BBCode.parseColor("red")
    A.truthy(cRed)
    A.eq(cRed[1], 1)
    A.eq(cRed[4], 1)

    local cHex = BBCode.parseColor("#ff0000")
    A.truthy(cHex)
    A.eq(cHex[1], 1); A.eq(cHex[2], 0); A.eq(cHex[3], 0); A.eq(cHex[4], 1)

    local cHex3 = BBCode.parseColor("#0f0")
    A.truthy(cHex3)
    A.eq(cHex3[1], 0); A.eq(cHex3[2], 1); A.eq(cHex3[3], 0)

    local cRgb = BBCode.parseColor("rgb(100, 150, 200)")
    A.truthy(cRgb)
    A.truthy(math.abs(cRgb[1] - 100 / 255) < 1e-4)
    A.truthy(math.abs(cRgb[2] - 150 / 255) < 1e-4)
    A.truthy(math.abs(cRgb[3] - 200 / 255) < 1e-4)

    A.eq(BBCode.parseColor("invalid_color_xyz"), nil)
end

T["bbcode: strip tags"] = function()
    local text = "[b]Bold[/b] and [color=#f00]Red[/color] with [url=https://love2d.org]link[/url] and [[escaped]]"
    local stripped = BBCode.strip(text)
    A.eq(stripped, "Bold and Red with link and [escaped]")
end

T["bbcode: inline styles parsing"] = function()
    local blocks = BBCode.parse("Hello [b]World[/b], [i]italic[/i], [u]under[/u], [s]strike[/s]!")
    A.eq(#blocks, 1)
    local spans = blocks[1].spans
    A.truthy(#spans >= 5)

    -- find bold span
    local foundB, foundI, foundU, foundS = false, false, false, false
    for _, s in ipairs(spans) do
        if s.text:find("World") and s.bold then foundB = true end
        if s.text:find("italic") and s.italic then foundI = true end
        if s.text:find("under") and s.underline then foundU = true end
        if s.text:find("strike") and s.strike then foundS = true end
    end
    A.truthy(foundB)
    A.truthy(foundI)
    A.truthy(foundU)
    A.truthy(foundS)
end

T["bbcode: nested tags and colors"] = function()
    local blocks = BBCode.parse("[b]outer [color=blue][i]inner[/i][/color] back[/b]")
    A.eq(#blocks, 1)
    local spans = blocks[1].spans
    A.eq(#spans, 3)
    A.truthy(spans[1].bold and not spans[1].italic)
    A.truthy(spans[2].bold and spans[2].italic and spans[2].color)
    A.truthy(spans[3].bold and not spans[3].italic)
end

T["bbcode: background and font size tags"] = function()
    local blocks = BBCode.parse("Text with [bg=#ffff00][size=20]highlight[/size][/bg]")
    A.eq(#blocks, 1)
    local found = false
    for _, s in ipairs(blocks[1].spans) do
        if s.text:find("highlight") then
            found = true
            A.truthy(s.bg)
            A.eq(s.size, 20)
        end
    end
    A.truthy(found)
end

T["bbcode: links and urls"] = function()
    local blocks = BBCode.parse("Visit [url=https://love2d.org]LÖVE website[/url] or [url]https://github.com[/url]")
    A.eq(#blocks, 1)
    local link1, link2 = nil, nil
    for _, s in ipairs(blocks[1].spans) do
        if s.text:find("LÖVE website") then link1 = s.link end
        if s.text:find("https://github.com") then link2 = s.link end
    end
    A.eq(link1, "https://love2d.org")
    A.eq(link2, "https://github.com")
end

T["bbcode: blocks (quote, list, heading, hr, code)"] = function()
    local md = "[h1]Heading 1[/h1]\n[quote=Author]Quote text[/quote]\n[list][*]Item 1[*]Item 2[/list]\n[hr]\n[code]\nlocal x = 1\n[/code]"
    local blocks = BBCode.parse(md)
    A.truthy(#blocks >= 5)
    A.eq(blocks[1].type, "heading")
    A.eq(blocks[1].level, 1)

    A.eq(blocks[2].type, "quote")
    A.eq(blocks[2].author, "Author")

    A.eq(blocks[3].type, "list")
    A.eq(#blocks[3].items, 2)

    A.eq(blocks[4].type, "hr")

    A.eq(blocks[5].type, "code")
    A.truthy(blocks[5].text:find("local x = 1"))
end

T["bbcode: toColored array for love graphics"] = function()
    local t = BBCode.toColored("Plain [color=red]Red[/color]")
    A.truthy(type(t) == "table")
    A.truthy(#t >= 4)
    A.truthy(t[2]:find("Plain"))
    A.truthy(t[4]:find("Red"))
end

---------------------------------------------------------------------------
-- RichText Widget Tests
---------------------------------------------------------------------------

local function setupWidget(props)
    local g = H.fakeGfx()
    g.newFont = love.graphics.newFont
    g.newTextBatch = love.graphics.newTextBatch
    g.draw = function(...) g.calls[#g.calls + 1] = { "draw", ... } end
    local ctx = GUI.new({ width = 500, height = 400, renderer = Renderer.new({ graphics = g }) })
    props = props or {}
    props.x = props.x or 0
    props.y = props.y or 0
    props.w = props.w or 300
    props.h = props.h or 150
    local rt = ctx:add(GUI.RichText.new(props))
    ctx:update(0)
    return ctx, rt, g
end

T["richtext: creates widget and gets text / plain text"] = function()
    local _, rt = setupWidget({ text = "Hello [b]Rich[/b] Text!" })
    A.eq(rt:getText(), "Hello [b]Rich[/b] Text!")
    A.eq(rt:getPlainText(), "Hello Rich Text!")
end

T["richtext: layout, wrapping and measureSelf"] = function()
    local _, rt = setupWidget({
        text = "This is a long sentence with several words that will definitely wrap across multiple lines when formatted with word wrap enabled.",
        w = 120,
        h = 200,
        wrap = true,
    })
    local w, h = rt:measureSelf()
    A.truthy(w > 0)
    A.truthy(h > 30) -- wrapped height must be multiple lines
end

T["richtext: auto scrollbar on overflow"] = function()
    local longText = "[h1]Big Title[/h1]\n" .. ("A long line of rich text words with [b]bold[/b] and [i]italics[/i].\n"):rep(20)
    local _, rt = setupWidget({ text = longText, w = 250, h = 100 })
    A.truthy(rt:getContentHeight() > 100)
    A.truthy(rt.scrollbar.visible)
    rt:scrollTo(50)
    A.truthy(rt:getScroll() > 0)
end

T["richtext: link clicking emits event"] = function()
    local _, rt = setupWidget({
        text = "Click [url=https://antigravity.dev]Antigravity[/url] now!",
        w = 300,
        h = 100,
    })
    local clickedUrl = nil
    rt:on("link", function(ev) clickedUrl = ev.url end)

    -- Force sync layout
    rt:_syncLayout()
    A.truthy(#rt._links > 0)
    local link = rt._links[1]
    A.eq(link.url, "https://antigravity.dev")

    -- Simulate mousedown over link
    rt:handleEvent({
        type = "mousedown",
        button = 1,
        lx = link.x + link.w / 2,
        ly = link.y + link.h / 2,
        presses = 1,
    })
    A.eq(clickedUrl, "https://antigravity.dev")
end

T["richtext: text selection and copy"] = function()
    local _, rt = setupWidget({
        text = "Hello beautiful world of love GUI",
        w = 300,
        h = 100,
    })
    rt:selectAll()
    local sel = rt:getSelectedText()
    A.truthy(sel:find("Hello beautiful world"))

    rt:clearSelection()
    A.eq(rt:getSelectedText(), "")
end

T["richtext: DSL build integration"] = function()
    local tree = GUI.build({
        type = "richtext",
        id = "myRichText",
        text = "Built via [b]DSL[/b]!",
        w = 200,
        h = 80,
    })
    A.truthy(tree)
    A.truthy(tree.styleName == "richtext")
    A.eq(tree:getPlainText(), "Built via DSL!")
end

return T

