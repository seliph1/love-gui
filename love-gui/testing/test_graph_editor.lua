---@diagnostic disable: need-check-nil, missing-parameter, assign-type-mismatch, param-type-mismatch, undefined-field
-- GraphEditor: modelo (nós/ligações), regras de conexão, seleção, vista e interação com o mouse.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}

local function near(a, b, eps) A.truthy(math.abs(a - b) <= eps, a .. " != " .. b) end

-- Editor em (10,10) 380x280, sem pan e zoom 1. Nó "a" (x=20,y=20) com saída "color"; nó "b"
-- (x=220,y=40) com entrada "color"; nó "c" (x=220,y=160) com entrada "float". Altura dos nós de
-- 1 porta: 24 + 22 + 8 = 54; centro da porta i: y + 24 + (i-0.5)*22.
local function setup(props)
    local ctx = H.newCtx()
    props = props or {}
    props.x, props.y, props.w, props.h = 10, 10, 380, 280
    local ge = ctx:add(GUI.GraphEditor.new(props))
    ge:addNode({ id = "a", title = "A", x = 20, y = 20, outputs = { { name = "out", type = "color" } } })
    ge:addNode({ id = "b", title = "B", x = 220, y = 40, inputs = { { name = "in", type = "color" } } })
    ge:addNode({ id = "c", title = "C", x = 220, y = 160, inputs = { { name = "in", type = "float" } } })
    ctx:update(0)
    return ctx, ge
end

-- Posição global do centro de uma porta.
local function port(ge, id, index, output)
    local n = ge:getNode(id)
    local px, py = ge:_portPos(n, index, output)
    return 10 + px, 10 + py
end

local function drag(ctx, x0, y0, x1, y1)
    ctx:mousemoved(x0, y0, 0, 0)
    ctx:mousepressed(x0, y0, 1, false, 1)
    for i = 1, 6 do ctx:mousemoved(x0 + (x1 - x0) * i / 6, y0 + (y1 - y0) * i / 6, 0, 0) end
    ctx:mousereleased(x1, y1, 1, false, 1)
end

T["graph: addNode normaliza portas e gera id"] = function()
    local _, ge = setup()
    local n = ge:addNode({ title = "X", inputs = { "a", { name = "b", type = "int" } } })
    A.truthy(n.id ~= nil)
    A.eq(n.inputs[1].name, "a")
    A.eq(n.inputs[1].type, "any")
    A.eq(n.inputs[2].type, "int")
    A.eq(#ge:getNodes(), 4)
    A.truthy(not pcall(ge.addNode, ge, { id = "a" }), "id repetido é erro")
end

T["graph: connect cria ligação e emite connect"] = function()
    local _, ge = setup()
    local got
    ge:on("connect", function(ev) got = ev.link end)
    local link = ge:connect("a", 1, "b", 1)
    A.truthy(link)
    A.eq(got, link)
    A.eq(#ge:getLinks(), 1)
end

T["graph: tipos incompatíveis, repetida e mesmo nó são recusados"] = function()
    local _, ge = setup()
    local ok, why = ge:canConnect("a", 1, "c", 1)
    A.truthy(not ok)
    A.eq(why, "type")
    A.truthy(ge:connect("a", 1, "b", 1))
    local _, why2 = ge:canConnect("a", 1, "b", 1)
    A.eq(why2, "exists")
    ge:addNode({ id = "d", inputs = { "i" }, outputs = { "o" } })
    local _, why3 = ge:canConnect("d", 1, "d", 1)
    A.eq(why3, "same")
    local _, why4 = ge:canConnect("zz", 1, "b", 1)
    A.eq(why4, "node")
end

T["graph: tipo 'any' liga com qualquer um e compatible personaliza"] = function()
    local _, ge = setup()
    ge:addNode({ id = "any", outputs = { "o" } })
    A.truthy(ge:connect("any", 1, "c", 1))
    local _, ge2 = setup({ compatible = function() return false end })
    A.truthy(not ge2:canConnect("a", 1, "b", 1))
end

T["graph: uma entrada aceita uma ligação e a nova substitui a antiga"] = function()
    local _, ge = setup()
    ge:addNode({ id = "a2", outputs = { { name = "o", type = "color" } } })
    local removed = 0
    ge:on("disconnect", function() removed = removed + 1 end)
    ge:connect("a", 1, "b", 1)
    ge:connect("a2", 1, "b", 1)
    A.eq(#ge:getLinks(), 1)
    A.eq(ge:getLinks()[1].fromNode, "a2")
    A.eq(removed, 1)
end

T["graph: entrada multi aceita várias ligações e a saída também"] = function()
    local _, ge = setup()
    ge:addNode({ id = "m", inputs = { { name = "i", type = "color", multi = true } } })
    ge:addNode({ id = "a2", outputs = { { name = "o", type = "color" } } })
    ge:connect("a", 1, "m", 1)
    ge:connect("a2", 1, "m", 1)
    ge:connect("a", 1, "b", 1)
    A.eq(#ge:getLinks(), 3)
end

T["graph: ciclos são recusados, a menos que allowCycles"] = function()
    local _, ge = setup()
    ge:addNode({ id = "p", inputs = { "i" }, outputs = { "o" } })
    ge:addNode({ id = "q", inputs = { "i" }, outputs = { "o" } })
    A.truthy(ge:connect("p", 1, "q", 1))
    local ok, why = ge:canConnect("q", 1, "p", 1)
    A.truthy(not ok)
    A.eq(why, "cycle")
    local _, ge2 = setup({ allowCycles = true })
    ge2:addNode({ id = "p", inputs = { "i" }, outputs = { "o" } })
    ge2:addNode({ id = "q", inputs = { "i" }, outputs = { "o" } })
    ge2:connect("p", 1, "q", 1)
    A.truthy(ge2:connect("q", 1, "p", 1))
end

T["graph: removeNode remove as ligações dele"] = function()
    local _, ge = setup()
    ge:connect("a", 1, "b", 1)
    local ev
    ge:on("noderemove", function(e) ev = e.node end)
    A.truthy(ge:removeNode("a"))
    A.eq(ev.id, "a")
    A.eq(#ge:getLinks(), 0)
    A.eq(ge:getNode("a"), nil)
    A.truthy(not ge:removeNode("a"))
end

T["graph: arrastar uma saída até uma entrada compatível liga"] = function()
    local ctx, ge = setup()
    local x0, y0 = port(ge, "a", 1, true)
    local x1, y1 = port(ge, "b", 1, false)
    drag(ctx, x0, y0, x1, y1)
    A.eq(#ge:getLinks(), 1)
    A.eq(ge:getLinks()[1].toNode, "b")
    A.eq(ctx.input.captured, nil, "captura devolvida")
end

T["graph: arrastar de uma entrada até uma saída também liga"] = function()
    local ctx, ge = setup()
    local x0, y0 = port(ge, "b", 1, false)
    local x1, y1 = port(ge, "a", 1, true)
    drag(ctx, x0, y0, x1, y1)
    A.eq(#ge:getLinks(), 1)
    A.eq(ge:getLinks()[1].fromNode, "a")
end

T["graph: soltar numa porta incompatível não liga"] = function()
    local ctx, ge = setup()
    local x0, y0 = port(ge, "a", 1, true)
    local x1, y1 = port(ge, "c", 1, false)
    drag(ctx, x0, y0, x1, y1)
    A.eq(#ge:getLinks(), 0)
end

T["graph: soltar no vazio emite linkrelease com a posição no grafo"] = function()
    local ctx, ge = setup()
    local got
    ge:on("linkrelease", function(ev) got = ev end)
    local x0, y0 = port(ge, "a", 1, true)
    drag(ctx, x0, y0, 150, 250)
    A.truthy(got)
    A.eq(got.node.id, "a")
    A.eq(got.output, true)
    A.eq(got.x, 140)
    A.eq(got.y, 240)
    A.eq(#ge:getLinks(), 0)
end

T["graph: pegar a ponta de uma entrada ligada a desliga e permite religar"] = function()
    local ctx, ge = setup()
    ge:addNode({ id = "b2", inputs = { { name = "in", type = "color" } }, x = 220, y = 200 })
    ge:connect("a", 1, "b", 1)
    local x0, y0 = port(ge, "b", 1, false)
    local x1, y1 = port(ge, "b2", 1, false)
    drag(ctx, x0, y0, x1, y1)
    A.eq(#ge:getLinks(), 1)
    A.eq(ge:getLinks()[1].toNode, "b2")
end

T["graph: arrastar um nó o move e emite nodemove"] = function()
    local ctx, ge = setup()
    local moved = H.counter(ge, "nodemove")
    drag(ctx, 10 + 60, 10 + 30, 10 + 100, 10 + 70) -- cabeçalho de A
    local a = ge:getNode("a")
    A.eq(a.x, 60)
    A.eq(a.y, 60)
    A.eq(moved.n, 1)
    A.truthy(a.selected)
end

T["graph: snap arredonda o arraste"] = function()
    local ctx, ge = setup({ snap = 20 })
    drag(ctx, 10 + 60, 10 + 30, 10 + 67, 10 + 39)
    local a = ge:getNode("a")
    A.eq(a.x % 20, 0)
    A.eq(a.y % 20, 0)
end

T["graph: arrastar com vários nós selecionados move todos"] = function()
    local ctx, ge = setup()
    ge:select("a")
    ge:select("b", true)
    drag(ctx, 10 + 60, 10 + 30, 10 + 80, 10 + 50)
    A.eq(ge:getNode("a").x, 40)
    A.eq(ge:getNode("b").x, 240)
    A.eq(ge:getNode("c").x, 220)
end

T["graph: clicar traz o nó para a frente"] = function()
    local ctx, ge = setup()
    H.click(ctx, 10 + 60, 10 + 30)
    A.eq(ge:getNodes()[#ge:getNodes()].id, "a")
end

T["graph: seleção em caixa e Shift soma"] = function()
    local ctx, ge = setup()
    local sel = H.counter(ge, "select")
    drag(ctx, 15, 15, 150, 120) -- só pega A
    A.eq(#ge:getSelection(), 1)
    A.eq(ge:getSelection()[1].id, "a")
    A.truthy(sel.n >= 1)
    drag(ctx, 15, 200, 380, 285) -- pega C; sem Shift troca a seleção
    A.eq(#ge:getSelection(), 1)
    A.eq(ge:getSelection()[1].id, "c")
end

T["graph: clicar no vazio limpa a seleção"] = function()
    local ctx, ge = setup()
    ge:selectAll()
    A.eq(#ge:getSelection(), 3)
    H.click(ctx, 12, 280)
    A.eq(#ge:getSelection(), 0)
end

T["graph: clicar numa ligação a seleciona e Delete a remove"] = function()
    local ctx, ge = setup()
    ge:connect("a", 1, "b", 1)
    local x0, y0 = port(ge, "a", 1, true)
    local x1, y1 = port(ge, "b", 1, false)
    H.click(ctx, (x0 + x1) / 2, (y0 + y1) / 2)
    A.truthy(ge._selLink, "ligação selecionada")
    ctx.focus:set(ge)
    ctx:keypressed("delete", "delete", false)
    A.eq(#ge:getLinks(), 0)
end

T["graph: Delete remove os nós selecionados com suas ligações"] = function()
    local ctx, ge = setup()
    ge:connect("a", 1, "b", 1)
    ge:select("b")
    ctx.focus:set(ge)
    ctx:keypressed("delete", "delete", false)
    A.eq(ge:getNode("b"), nil)
    A.eq(#ge:getLinks(), 0)
end

T["graph: clicar no editor dá o foco do teclado (Delete e Home funcionam sem forçar foco)"] = function()
    local ctx, ge = setup()
    ge:connect("a", 1, "b", 1)
    H.click(ctx, 10 + 60, 10 + 30) -- clique no cabeçalho de A
    A.eq(ctx.focus.focused, ge)
    ctx:keypressed("delete", "delete", false)
    A.eq(ge:getNode("a"), nil)
    A.eq(#ge:getLinks(), 0)
    ge:setView(500, 500, 1)
    H.click(ctx, 12, 280) -- clique no fundo também foca
    A.eq(ctx.focus.focused, ge)
    ctx:keypressed("home", "home", false)
    A.truthy(ge.panX < 500 and ge.panY < 500, "Home enquadrou o grafo")
    -- pan e arraste de ligação também focam
    ctx.focus:clear()
    ctx:mousemoved(200, 250, 0, 0)
    ctx:mousepressed(200, 250, 3, false, 1)
    ctx:mousereleased(200, 250, 3, false, 1)
    A.eq(ctx.focus.focused, ge)
end

T["graph: readOnly não liga, não move e não apaga"] = function()
    local ctx, ge = setup({ readOnly = true })
    local x0, y0 = port(ge, "a", 1, true)
    local x1, y1 = port(ge, "b", 1, false)
    drag(ctx, x0, y0, x1, y1)
    A.eq(#ge:getLinks(), 0)
    drag(ctx, 10 + 60, 10 + 30, 10 + 100, 10 + 70)
    A.eq(ge:getNode("a").x, 20)
    A.eq(ge:deleteSelection(), 0)
end

T["graph: botão do meio arrasta a vista"] = function()
    local ctx, ge = setup()
    ctx:mousemoved(200, 250, 0, 0)
    ctx:mousepressed(200, 250, 3, false, 1)
    ctx:mousemoved(230, 240, 30, -10)
    ctx:mousereleased(230, 240, 3, false, 1)
    A.eq(ge.panX, 30)
    A.eq(ge.panY, -10)
    A.eq(ge:getNode("a").x, 20, "o nó não muda, só a vista")
end

T["graph: a roda dá zoom mantendo o ponto sob o cursor"] = function()
    local ctx, ge = setup()
    local bx, by = ge:screenToGraph(110, 110)
    ctx:mousemoved(110, 110, 0, 0)
    ctx:wheelmoved(0, 1)
    A.truthy(ge.zoom > 1)
    local ax, ay = ge:screenToGraph(110, 110)
    near(ax, bx, 1e-6)
    near(ay, by, 1e-6)
end

T["graph: zoom respeita minZoom e maxZoom"] = function()
    local _, ge = setup()
    ge:zoomAt(0, 0, 100)
    A.eq(ge.zoom, 2)
    ge:zoomAt(0, 0, 0.0001)
    A.eq(ge.zoom, 0.25)
end

T["graph: com zoom as portas continuam acertáveis"] = function()
    local ctx, ge = setup()
    ge:setView(30, 20, 0.5)
    local x0, y0 = port(ge, "a", 1, true)
    local x1, y1 = port(ge, "b", 1, false)
    drag(ctx, x0, y0, x1, y1)
    A.eq(#ge:getLinks(), 1)
end

T["graph: screenToGraph e graphToScreen são inversas"] = function()
    local _, ge = setup()
    ge:setView(33, -12, 1.5)
    local sx, sy = ge:graphToScreen(70, 80)
    local gx, gy = ge:screenToGraph(sx, sy)
    near(gx, 70, 1e-6)
    near(gy, 80, 1e-6)
end

T["graph: fit enquadra todos os nós na área"] = function()
    local _, ge = setup()
    ge:addNode({ id = "far", x = 600, y = 400 })
    ge:fit(20)
    for _, n in ipairs(ge:getNodes()) do
        local sx, sy, sw, sh = ge:_rect(n)
        A.truthy(sx >= 19 and sy >= 19 and sx + sw <= ge.w - 19 and sy + sh <= ge.h - 19, n.id)
    end
end

T["graph: fit com grafo vazio não quebra"] = function()
    local _, ge = setup()
    ge:clear()
    ge:fit()
    A.eq(#ge:getNodes(), 0)
end

T["graph: destruir durante um arraste devolve a captura"] = function()
    local ctx, ge = setup()
    local x0, y0 = port(ge, "a", 1, true)
    ctx:mousemoved(x0, y0, 0, 0)
    ctx:mousepressed(x0, y0, 1, false, 1)
    A.eq(ctx.input.captured, ge)
    ge:destroy()
    A.eq(ctx.input.captured, nil)
end

T["graph: desenha nós, ligações e a ligação em arraste"] = function()
    local ctx, ge = setup()
    local g = select(2, H.newCtx())
    ge:connect("a", 1, "b", 1)
    local x0, y0 = port(ge, "a", 1, true)
    ctx:mousemoved(x0, y0, 0, 0)
    ctx:mousepressed(x0, y0, 1, false, 1)
    ctx:mousemoved(x0 + 40, y0 + 40, 0, 0)
    local r = ctx:getRenderer()
    r:begin()
    ctx:draw()
    r:finish()
    A.truthy(H.countCalls(r.gfx, "line") >= 2, "ligação existente + ligação em arraste")
    A.truthy(H.countCalls(r.gfx, "circle") >= 6, "duas portas de cada lado")
    A.eq(g ~= nil, true)
end

T["graph: desenha em todos os temas e com zoom pequeno sem texto"] = function()
    for _, theme in ipairs({ "classic", "dark", "light" }) do
        local ctx = H.newCtx({ theme = theme })
        local ge = ctx:add(GUI.GraphEditor.new({ x = 0, y = 0, w = 300, h = 200 }))
        ge:addNode({ id = "a", title = "A", outputs = { "o" } })
        ge:addNode({ id = "b", title = "B", x = 200, y = 20, inputs = { "i" }, draw = function() end })
        ge:connect("a", 1, "b", 1)
        local r = ctx:getRenderer()
        for _, z in ipairs({ 1, 0.3 }) do
            ge:setView(0, 0, z)
            r:begin()
            ctx:draw()
            r:finish()
        end
        A.eq(r.n, 0, "pilha de recortes vazia no tema " .. theme)
    end
end

T["graph: node.draw recebe a área do corpo"] = function()
    local ctx, ge = setup()
    local got
    ge:addNode({ id = "body", x = 40, y = 100, inputs = { "i" }, bodyHeight = 30,
        draw = function(_, n, x, y, w, h, z) got = { n = n, x = x, y = y, w = w, h = h, z = z } end })
    local r = ctx:getRenderer()
    r:begin()
    ctx:draw()
    r:finish()
    A.truthy(got)
    A.eq(got.n.id, "body")
    A.eq(got.h, 30)
    A.eq(got.w, 160)
    A.eq(got.y, 10 + 100 + 24 + 22)
end

return T
