---@diagnostic disable
local GUI = require("love-gui")
local Renderer = require("love-gui.render.renderer")
local A = require("love-gui.testing.assertions")

local T = {}
local unpack = table.unpack or unpack

-- fake love.graphics with real fonts (the InputField measures text with Font).
local function fakeGfx()
    local g = { color = { 1, 1, 1, 1 }, lineWidth = 1, scissor = nil }
    g.font = love.graphics.getFont()
    function g.getColor() return unpack(g.color) end
    function g.setColor(r, gg, b, a) g.color = { r, gg, b, a } end
    function g.getLineWidth() return g.lineWidth end
    function g.setLineWidth(w) g.lineWidth = w end
    function g.getFont() return g.font end
    function g.setFont(f) g.font = f end
    function g.getScissor() if g.scissor then return unpack(g.scissor) end end
    function g.setScissor(x, y, w, h) g.scissor = x and { x, y, w, h } or nil end
    function g.rectangle() end
    function g.print() end
    function g.printf() end
    function g.draw() end
    function g.newFont(...) return love.graphics.newFont(...) end
    return g
end

-- SpinBox at (10,10) 120x24, focused by a click on the text. Buttons: x 113..129; up y 10..22.
local function setup(props)
    local ctx = GUI.new({ width = 400, height = 300, renderer = Renderer.new({ graphics = fakeGfx() }) })
    props = props or {}
    props.x, props.y, props.w, props.h = 10, 10, 120, 24
    local el = ctx:add(GUI.SpinBox.new(props))
    ctx:update(0)
    ctx:mousemoved(20, 20, 0, 0)
    ctx:mousepressed(20, 20, 1, false, 1)
    ctx:mousereleased(20, 20, 1, false, 1)
    return ctx, el
end

local function key(ctx, k) ctx:keypressed(k, k, false) end

local function changes(el)
    local c = { n = 0 }
    el:on("change", function(ev) c.n = c.n + 1; c.value = ev.value end)
    return c
end

local function click(ctx, x, y)
    ctx:mousemoved(x, y, 0, 0)
    ctx:mousepressed(x, y, 1, false, 1)
    ctx:mousereleased(x, y, 1, false, 1)
end

T["spinbox: valor inicial formatado, limitado e com casas decimais vindas do step"] = function()
    local _, a = setup({ value = 5 })
    A.eq(a:getValue(), 5); A.eq(a:getText(), "5")
    local _, b = setup({ value = 500, max = 10 })
    A.eq(b:getValue(), 10)
    local _, c = setup({ value = 1, step = 0.25 })
    A.eq(c:getText(), "1.00")
    local _, d = setup({})
    A.eq(d:getValue(), 0, "sem value, começa em min")
end

T["spinbox: Cima/Baixo/PageUp somam o passo e param nos limites"] = function()
    local ctx, el = setup({ value = 4, min = 0, max = 12, step = 2 })
    local c = changes(el)
    key(ctx, "up"); A.eq(el:getValue(), 6); A.eq(el:getText(), "6")
    key(ctx, "down"); key(ctx, "down"); A.eq(el:getValue(), 2)
    A.eq(c.n, 3); A.eq(c.value, 2)
    key(ctx, "pageup"); A.eq(el:getValue(), 12, "limita em max")
    key(ctx, "up"); A.eq(c.n, 4, "sem mudança, sem evento")
    key(ctx, "pagedown"); A.eq(el:getValue(), 0, "limita em min")
end

T["spinbox: digitar filtra caracteres e Enter confirma normalizado"] = function()
    local ctx, el = setup({ value = 5, max = 50 })
    local c = changes(el)
    el:selectAll()
    ctx:textinput("4a2")
    A.eq(el:getText(), "42", "letras são removidas")
    A.eq(c.n, 0, "digitar sozinho não muda o valor")
    key(ctx, "return")
    A.eq(el:getValue(), 42); A.eq(c.value, 42)
    el:selectAll(); ctx:textinput("900"); key(ctx, "return")
    A.eq(el:getValue(), 50, "acima de max é limitado"); A.eq(el:getText(), "50")
end

T["spinbox: texto inválido volta ao valor atual ao perder o foco"] = function()
    local ctx, el = setup({ value = 7 })
    el:selectAll(); ctx:textinput("-")
    A.eq(el:getText(), "-")
    el:blur()
    A.eq(el:getValue(), 7); A.eq(el:getText(), "7")
end

T["spinbox: vírgula decimal e passo fracionário sem ruído de ponto flutuante"] = function()
    local ctx, el = setup({ value = 0, max = 1, step = 0.1 })
    key(ctx, "up"); key(ctx, "up"); key(ctx, "up")
    A.eq(el:getValue(), 0.3); A.eq(el:getText(), "0.3")
    el:selectAll(); ctx:textinput("0,7"); key(ctx, "return")
    A.eq(el:getValue(), 0.7)
end

T["spinbox: botões do mouse, repetição ao segurar e captura"] = function()
    local ctx, el = setup({ value = 5 })
    click(ctx, 120, 15) -- up button
    A.eq(el:getValue(), 6)
    click(ctx, 120, 28) -- down button
    A.eq(el:getValue(), 5)
    ctx:mousemoved(120, 15, 0, 0)
    ctx:mousepressed(120, 15, 1, false, 1)
    A.eq(el:getValue(), 6)
    A.eq(ctx.input.captured, el, "segurar captura o mouse")
    ctx:update(0.5) -- goes past the delay and repeats
    A.truthy(el:getValue() > 7, "repete enquanto pressionado")
    ctx:mousereleased(300, 200, 1, false, 1) -- released outside the widget
    local v = el:getValue()
    ctx:update(1)
    A.eq(el:getValue(), v, "parou de repetir")
    A.eq(ctx.input.captured, nil)
end

T["spinbox: desativado não muda; roda só com foco"] = function()
    local ctx, el = setup({ value = 5 })
    ctx:wheelmoved(0, 1)
    A.eq(el:getValue(), 6, "com foco, a roda soma")
    ctx:wheelmoved(0, -1)
    A.eq(el:getValue(), 5)
    el:setEnabled(false)
    click(ctx, 120, 15)
    key(ctx, "up")
    A.eq(el:getValue(), 5, "desativado ignora botões e teclado")
end

T["spinbox: setValue silencioso e setRange reajustam o valor"] = function()
    local _, el = setup({ value = 5 })
    local c = changes(el)
    el:setValue(8, true)
    A.eq(el:getValue(), 8); A.eq(c.n, 0)
    el:setRange(0, 6)
    A.eq(el:getValue(), 6); A.eq(c.n, 1)
end

T["spinbox: desenha (com e sem skin) sem erro, nos temas embutidos"] = function()
    for _, theme in ipairs(require("love-gui.testing.helpers").themesWithPacks({ "classic", "dark" })) do
        local ctx = GUI.new({ width = 200, height = 100, theme = theme })
        ctx:add(GUI.SpinBox.new({ x = 10, y = 10, w = 120, h = 24, value = 3 }))
        ctx:update(0)
        ctx:draw()
    end
end

T["spinbox: moon botões individuais ao pressionar up ou down"] = function()
    local ctx = GUI.new({ width = 200, height = 100, theme = "moon" })
    local el = ctx:add(GUI.SpinBox.new({ x = 10, y = 10, w = 120, h = 24, value = 5 }))
    ctx:update(0)
    -- Click up button
    ctx:mousemoved(120, 15, 0, 0)
    ctx:mousepressed(120, 15, 1, false, 1)
    A.eq(el._held, 1)
    A.truthy(el.pressed)
    ctx:draw()
    ctx:mousereleased(120, 15, 1, false, 1)
    A.eq(el._held, nil)
    A.falsy(el.pressed)
    -- Click down button
    ctx:mousemoved(120, 28, 0, 0)
    ctx:mousepressed(120, 28, 1, false, 1)
    A.eq(el._held, -1)
    A.truthy(el.pressed)
    ctx:draw()
    ctx:mousereleased(120, 28, 1, false, 1)
    A.eq(el._held, nil)
    A.falsy(el.pressed)
end

return T
