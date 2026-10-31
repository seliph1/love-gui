---@diagnostic disable
local GUI = require("love-gui")
local Renderer = require("love-gui.render.renderer")
local A = require("love-gui.testing.assertions")

local T = {}
local unpack = table.unpack or unpack
local utf8 = require("utf8")

-- love.graphics substitute that records drawing, but with REAL fonts: the InputField
-- measures text with Font:getWidth/getKerning/getWrap.
local function fakeGfx()
    local g = { calls = {}, color = { 1, 1, 1, 1 }, lineWidth = 1, scissor = nil }
    g.font = love.graphics.getFont()
    local function log(name, ...) g.calls[#g.calls + 1] = { name, ... } end
    function g.getColor() return unpack(g.color) end
    function g.setColor(r, gg, b, a) g.color = { r, gg, b, a } end
    function g.getLineWidth() return g.lineWidth end
    function g.setLineWidth(w) g.lineWidth = w end
    function g.getFont() return g.font end
    function g.setFont(f) g.font = f end
    function g.getScissor() if g.scissor then return unpack(g.scissor) end end
    function g.setScissor(x, y, w, h) g.scissor = x and { x, y, w, h } or nil end
    function g.rectangle(...) log("rectangle", ...) end
    function g.print(...) log("print", ...) end
    function g.printf(...) log("printf", ...) end
    function g.draw(...) log("draw", ...) end
    function g.newFont(...) return love.graphics.newFont(...) end
    return g
end

local function newCtx()
    local g = fakeGfx()
    local ctx = GUI.new({ width = 400, height = 300, renderer = Renderer.new({ graphics = g }) })
    return ctx, g
end

local function setup(Class, props)
    local ctx, g = newCtx()
    props = props or {}
    props.x, props.y, props.w, props.h = props.x or 10, props.y or 10, props.w or 120, props.h or 24
    local el = ctx:add(Class.new(props))
    ctx:update(0)
    ctx:mousemoved(20, 20, 0, 0)
    ctx:mousepressed(20, 20, 1, false, 1)
    ctx:mousereleased(20, 20, 1, false, 1)
    return ctx, el, g
end

local function type_(ctx, s) ctx:textinput(s) end
local function key(ctx, k) ctx:keypressed(k, k, false) end

local function changes(el)
    local c = { n = 0 }
    el:on("change", function(ev) c.n = c.n + 1; c.text = ev.text end)
    return c
end

local function printed(g)
    local out = {}
    for _, c in ipairs(g.calls) do
        if c[1] == "print" then out[#out + 1] = c[2] end
    end
    return out
end

T["text_input: clique foca e digitar edita o texto"] = function()
    local ctx, el = setup(GUI.TextInput)
    A.eq(ctx.focus.focused, el)
    local c = changes(el)
    type_(ctx, "ola")
    A.eq(el:getText(), "ola")
    A.eq(c.text, "ola")
    key(ctx, "backspace")
    A.eq(el:getText(), "ol")
    A.eq(c.n, 2) -- one textinput + one backspace
end

T["text_input: unicode apaga por caractere, não por byte"] = function()
    local ctx, el = setup(GUI.TextInput)
    type_(ctx, "aç")
    A.eq(el:getText(), "aç")
    key(ctx, "backspace")
    A.eq(el:getText(), "a")
    type_(ctx, "é")
    key(ctx, "left")
    key(ctx, "delete")
    A.eq(el:getText(), "a")
end

T["text_input: selecionar tudo e digitar substitui"] = function()
    local ctx, el = setup(GUI.TextInput, { text = "abc" })
    el:selectAll()
    A.eq(el:getSelectedText(), "abc")
    type_(ctx, "z")
    A.eq(el:getText(), "z")
end

T["text_input: setas, home e end movem o cursor"] = function()
    local ctx, el = setup(GUI.TextInput, { text = "abc" })
    key(ctx, "home")
    type_(ctx, "1")
    key(ctx, "end")
    type_(ctx, "2")
    A.eq(el:getText(), "1abc2")
end

T["text_input: clique no começo posiciona o cursor ali"] = function()
    local ctx, el = setup(GUI.TextInput, { text = "abc" })
    ctx:mousemoved(11, 20, 0, 0) -- far to the left of the content
    ctx:mousepressed(11, 20, 1, false, 1)
    ctx:mousereleased(11, 20, 1, false, 1)
    type_(ctx, "X")
    A.eq(el:getText(), "Xabc")
end

T["text_input: arrastar seleciona e captura o mouse fora dos limites"] = function()
    local ctx, el = setup(GUI.TextInput, { text = "abcdef" })
    ctx:mousemoved(11, 20, 0, 0)
    ctx:mousepressed(11, 20, 1, false, 1)
    A.eq(ctx.input.captured, el)
    ctx:mousemoved(300, 200, 0, 0) -- far outside the field
    ctx:mousereleased(300, 200, 1, false, 1)
    A.eq(el:getSelectedText(), "abcdef")
    A.eq(ctx.input.captured, nil)
end

T["text_input: Enter dispara submit; sem quebra de linha"] = function()
    local ctx, el = setup(GUI.TextInput, { text = "ok" })
    local got
    el:on("submit", function(ev) got = ev.text end)
    key(ctx, "return")
    A.eq(got, "ok")
    A.eq(el:getText(), "ok")
end

T["text_input: readOnly e desativado não editam"] = function()
    local ctx, el = setup(GUI.TextInput, { text = "fixo", readOnly = true })
    type_(ctx, "x")
    key(ctx, "backspace")
    A.eq(el:getText(), "fixo")

    local ctx2, el2 = setup(GUI.TextInput, { text = "d" })
    el2:setEnabled(false)
    type_(ctx2, "x")
    A.eq(el2:getText(), "d")
end

T["text_input: maxLength limita em caracteres"] = function()
    local ctx, el = setup(GUI.TextInput, { maxLength = 3 })
    type_(ctx, "ççççç")
    A.eq(el:getText(), "ççç")
end

T["text_input: setText silencioso não dispara change"] = function()
    local _, el = setup(GUI.TextInput)
    local c = changes(el)
    el:setText("a", true)
    A.eq(c.n, 0)
    el:setText("b")
    A.eq(c.n, 1)
    A.eq(el:getText(), "b")
end

T["text_input: sem foco não recebe texto; remoção limpa o foco"] = function()
    local ctx, el = setup(GUI.TextInput)
    el:removeFromParent()
    type_(ctx, "x")
    A.eq(el:getText(), "")
    A.eq(ctx.focus.focused, nil)
end

T["text_input: placeholder só com campo vazio"] = function()
    local ctx, el, g = setup(GUI.TextInput, { placeholder = "nome" })
    ctx:draw()
    A.eq(printed(g)[1], "nome")
    type_(ctx, "x")
    g.calls = {}
    ctx:draw()
    A.eq(printed(g)[1], "x")
end

T["text_input: texto longo fica dentro do clipping e o cursor rola"] = function()
    local ctx, el, g = setup(GUI.TextInput, { w = 60 })
    type_(ctx, string.rep("w", 40))
    ctx:draw()
    local cw = 60 - 2 * el:getStyle("padding", 6)
    local font = el:getFont()
    A.truthy(font:getWidth(el:getText()) > cw)
    local kx = el.field:getCursorLayout()
    A.truthy(kx <= cw and kx >= 0)
    -- the scissor stayed restricted to the content area while the text was drawn
    A.falsy(g.scissor)
end

T["password: texto real preservado, desenho ofuscado"] = function()
    local ctx, el, g = setup(GUI.TextInput, { password = true })
    type_(ctx, "segredo")
    A.eq(el:getText(), "segredo")
    ctx:draw()
    for _, s in ipairs(printed(g)) do A.falsy(s:find("segredo", 1, true)) end
end

T["text_area: Enter insere quebra de linha e quebra palavras longas"] = function()
    local ctx, el = setup(GUI.TextArea, { w = 100, h = 80 })
    local submitted = false
    el:on("submit", function() submitted = true end)
    type_(ctx, "a")
    key(ctx, "return")
    type_(ctx, "b")
    A.eq(el:getText(), "a\nb")
    A.falsy(submitted)
    type_(ctx, string.rep("m", 40))
    ctx:draw()
    A.truthy(el.field:getVisibleLineCount() >= 3)
end

T["text_input: dentro de uma janela segue a janela ao mover"] = function()
    local ctx, g = newCtx()
    local win = ctx:createWindow({ title = "t", x = 50, y = 50, w = 200, h = 120 })
    local el = win:add(GUI.TextInput.new({ x = 10, y = 10, w = 120, h = 24 }))
    ctx:update(0)
    local gx, gy = el:getGlobalPosition()
    ctx:mousemoved(gx + 5, gy + 5, 0, 0)
    ctx:mousepressed(gx + 5, gy + 5, 1, false, 1)
    ctx:mousereleased(gx + 5, gy + 5, 1, false, 1)
    A.eq(ctx.focus.focused, el)
    type_(ctx, "hi")
    ctx:draw()
    A.eq(el:getText(), "hi")
    A.truthy(#printed(g) >= 1)
end

T["text_input: texto do sistema só fica ligado enquanto há foco"] = function()
    local calls = {}
    local orig = love.keyboard.setTextInput
---@diagnostic disable-next-line: duplicate-set-field
    love.keyboard.setTextInput = function(on, ...) calls[#calls + 1] = on end
    local ok, err = pcall(function()
        local ctx, el = setup(GUI.TextInput)
        A.eq(calls[#calls], true)
        local other = ctx:add(GUI.Button.new({ x = 200, y = 200, w = 50, h = 20 }))
        ctx:mousemoved(210, 210, 0, 0)
        ctx:mousepressed(210, 210, 1, false, 1)
        ctx:mousereleased(210, 210, 1, false, 1)
        A.eq(ctx.focus.focused, other)
        A.eq(calls[#calls], false)
    end)
    love.keyboard.setTextInput = orig
    if not ok then error(err, 0) end
end

T["scrollbars: campo de linha única mostra a horizontal só quando o texto excede"] = function()
    local ctx = newCtx()
    local ti = ctx:add(GUI.TextInput.new({ x = 0, y = 0, w = 100, h = 28, text = "curto" }))
    ctx:draw()
    A.falsy(ti.hbar.visible)
    ti:setText(string.rep("texto longo ", 20))
    ctx:draw()
    A.truthy(ti.hbar.visible)
    A.falsy(ti.vbar.visible)
    A.truthy(ti.hbar.total > ti.hbar.page)
    ti.hbar:setValue(50)
    A.eq(ti.field:getScrollX(), 50)
    ti:setText("x")
    ctx:draw()
    A.falsy(ti.hbar.visible)
end

T["scrollbars: TextArea mostra a vertical e scrollbars=false desativa"] = function()
    local ctx = newCtx()
    local text = string.rep("linha\n", 30)
    local ta = ctx:add(GUI.TextArea.new({ x = 0, y = 0, w = 120, h = 60, text = text }))
    local off = ctx:add(GUI.TextArea.new({ x = 0, y = 100, w = 120, h = 60, scrollbars = false, text = text }))
    ctx:draw()
    A.truthy(ta.vbar.visible)
    A.falsy(ta.hbar.visible)
    ta.vbar:setValue(40)
    A.eq(ta.field:getScrollY(), 40)
    A.eq(off.vbar, nil)
end

T["text_input: linha longa com acentos desenha só um trecho válido em UTF-8"] = function()
    local ctx, el, g = setup(GUI.TextInput, { w = 200 })
    el:setText(("ação não é à toa — "):rep(300))
    for _, k in ipairs({ "end", "home", "end" }) do
        key(ctx, k)
        g.calls = {}
        ctx:draw() -- a cut in the middle of a character would make getWidth fail
        for _, line in ipairs(printed(g)) do
            A.truthy(utf8.len(line) ~= nil, "trecho impresso é UTF-8 válido")
            A.truthy(#line < 2000, "não imprime a linha inteira")
        end
    end
end

return T
