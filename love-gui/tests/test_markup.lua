---@diagnostic disable: need-check-nil
local GUI = require("love-gui.gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.tests.helpers")
local Markup = require("love-gui.render.markup")

local T = {}

T["markup: cor hex, nome e texto puro"] = function()
    local segs, plain = Markup.parse("a[color=#f00]b[/color]c[color=blue]d[/color]")
    A.eq(plain, "abcd")
    A.eq(#segs, 4)
    A.eq(segs[1].color, nil)
    A.eq(segs[2].color[1], 1); A.eq(segs[2].color[2], 0)
    A.eq(segs[4].color[3], 1)
    local c = Markup.parseColor("#ff880080")
    A.truthy(math.abs(c[4] - 128 / 255) < 1e-6)
end

T["markup: aninhamento volta à cor anterior"] = function()
    local segs = Markup.parse("[color=red]a[color=blue]b[/color]c[/color]d")
    A.eq(segs[2].color[3], 1)
    A.eq(segs[3].color[1], 1)  -- voltou ao vermelho
    A.eq(segs[4].color, nil)
end

T["markup: tags inválidas e escape ficam literais"] = function()
    local _, p1 = Markup.parse("x [b]y[/b] [color=nope]z")
    A.eq(p1, "x [b]y[/b] [color=nope]z")
    local _, p2 = Markup.parse("a[[b]")
    A.eq(p2, "a[b]")
    local _, p3 = Markup.parse("a[/color]b")
    A.eq(p3, "a[/color]b")
    local _, p4 = Markup.parse("[color=red]aberto")
    A.eq(p4, "aberto")
end

T["markup: toColored usa a cor padrão nos trechos sem cor"] = function()
    local def = { 1, 1, 1, 1 }
    local out = Markup.toColored(Markup.parse("a[color=red]b[/color]"), def)
    A.eq(out[1], def); A.eq(out[2], "a"); A.eq(out[4], "b")
    A.eq(Markup.toColored({}, def)[2], "")
end

T["label: markup mede o texto sem tags e desenha com tabela colorida"] = function()
    local ctx, g = H.newCtx()
    ctx.root:setLayout(GUI.layout.Flex.new({ direction = "column", align = "start" }))
    local l = ctx:add(GUI.Label.new({ text = "ab[color=red]cd[/color]", markup = true,
        layoutProps = { width = "auto", height = "auto" } }))
    ctx:layout()
    A.eq(l.w, 40)
    ctx:draw()
    local found
    for _, c in ipairs(g.calls) do
        if c[1] == "printf" and type(c[2]) == "table" then found = c[2] end
    end
    A.truthy(found)
    A.eq(found[2], "ab"); A.eq(found[4], "cd")
    l:setText("[color=red]x[/color]")
    ctx:layout()
    A.eq(l.w, 10)
end

return T
