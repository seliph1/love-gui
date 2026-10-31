---@diagnostic disable: need-check-nil, missing-parameter, assign-type-mismatch, param-type-mismatch, undefined-field
local GUI = require("love-gui")
local Renderer = require("love-gui.render.renderer")
local A = require("love-gui.testing.assertions")

local T = {}
local unpack = table.unpack or unpack

-- love.graphics falso com fontes reais (o InputField mede texto com Font).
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

local OPTIONS = { "Vermelho", "Verde", { text = "Azul", value = "blue" }, { text = "Cinza", enabled = false } }

-- ComboBox em (10,10) 160x24. Botão da seta: x 150..170.
local function setup(props)
    local ctx = GUI.new({ width = 400, height = 300, renderer = Renderer.new({ graphics = fakeGfx() }) })
    props = props or {}
    props.x, props.y, props.w, props.h = 10, 10, 160, 24
    props.options = props.options or OPTIONS
    local el = ctx:add(GUI.ComboBox.new(props))
    ctx:update(0)
    return ctx, el
end

local function key(ctx, k) ctx:keypressed(k, k, false) end

local function click(ctx, x, y)
    ctx:mousemoved(x, y, 0, 0)
    ctx:mousepressed(x, y, 1, false, 1)
    ctx:mousereleased(x, y, 1, false, 1)
end

T["combobox: digitar edita o texto e emite change"] = function()
    local ctx, el = setup()
    local n, last = 0, nil
    el:on("change", function(ev) n = n + 1; last = ev.text end)
    click(ctx, 30, 20)
    ctx:textinput("Ro")
    A.eq(el:getText(), "Ro"); A.eq(n, 1); A.eq(last, "Ro")
    A.eq(el:getSelected(), nil)
    A.eq(el:getValue(), "Ro")
end

T["combobox: clicar na seta abre a lista e escolher com o teclado preenche o texto"] = function()
    local ctx, el = setup()
    local changes, picked = 0, nil
    el:on("change", function() changes = changes + 1 end)
    el:on("select", function(ev) picked = ev end)
    click(ctx, 160, 20)
    A.truthy(el:isOpen(), "a lista deve abrir")
    A.truthy(ctx.focus.focused == el.menu, "o menu fica com o foco")
    key(ctx, "down"); key(ctx, "down"); key(ctx, "down")
    key(ctx, "return")
    A.falsy(el:isOpen(), "escolher fecha a lista")
    A.eq(el:getText(), "Azul")
    A.eq(changes, 1)
    A.eq(picked.index, 3); A.eq(picked.value, "blue")
    A.eq(el:getSelected(), 3); A.eq(el:getValue(), "blue")
    A.truthy(ctx.focus.focused == el, "o foco volta ao campo")
end

T["combobox: Esc fecha sem alterar o texto e devolve o foco"] = function()
    local ctx, el = setup({ text = "abc" })
    click(ctx, 30, 20)
    key(ctx, "down")
    A.truthy(el:isOpen(), "Baixo abre a lista")
    key(ctx, "escape")
    A.falsy(el:isOpen())
    A.eq(el:getText(), "abc")
    A.truthy(ctx.focus.focused == el)
end

T["combobox: a lista realça a opção igual ao texto atual"] = function()
    local ctx, el = setup({ text = "Verde" })
    click(ctx, 160, 20)
    A.eq(el.menu.highlight, 2)
    A.truthy(el.menu.items[2].checked, "opção atual marcada")
end

T["combobox: opções desativadas não são escolhidas; clicar fora fecha"] = function()
    local ctx, el = setup()
    click(ctx, 160, 20)
    key(ctx, "up") -- dá a volta: pula a opção desativada e cai em "Azul"
    A.eq(el.menu.highlight, 3)
    click(ctx, 300, 250)
    A.falsy(el:isOpen(), "clique fora fecha")
    A.eq(el:getText(), "")
    A.truthy(ctx.focus.focused == el, "o foco volta ao campo")
end

T["combobox: desativado, somente leitura ou sem opções não abre"] = function()
    local ctx, el = setup({ enabled = false })
    el:open(); A.falsy(el:isOpen())
    local _, ro = setup({ readOnly = true })
    ro:open(); A.falsy(ro:isOpen())
    local _, empty = setup({ options = {} })
    empty:open(); A.falsy(empty:isOpen())
end

T["combobox: destruir ou desativar com a lista aberta a fecha"] = function()
    local ctx, el = setup()
    el:open()
    A.truthy(el:isOpen())
    el:setEnabled(false)
    A.falsy(el:isOpen())
    A.truthy(#ctx.root.children == 1, "o menu sai da árvore")
    el:setEnabled(true)
    el:open()
    el:destroy()
    A.truthy(#ctx.root.children == 0, "nada sobra na árvore")
end

T["combobox: desenha em todos os temas e herda o estilo de input"] = function()
    local ctx, el = setup()
    ctx:draw()
    A.eq(el:getStyle("arrowWidth"), 20)
    A.eq(el:getStyle("borderWidth") ~= nil, true)
    for _, name in ipairs({ "dark", "light", "win98css", "flat", "cs2d" }) do
        ctx:setTheme(name)
        ctx:update(0)
        ctx:draw()
    end
end

return T
