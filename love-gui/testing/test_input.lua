---@diagnostic disable
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")

local T = {}
local Element = GUI.Element

local function setup()
    local gui = GUI.new({ width = 400, height = 300 })
    local function box(name, x, y, w, h, parent, props)
        local el = Element:create({ name = name, x = x, y = y, w = w, h = h })
        if props then for k, v in pairs(props) do el[k] = v end end
        ;(parent or gui):add(el)
        return el
    end
    return gui, box
end

local function recorder(el, types, log)
    for _, t in ipairs(types) do
        el:on(t, function(ev) log[#log + 1] = el.name .. ":" .. ev.type end)
    end
end

local function clear(t) for i = #t, 1, -1 do t[i] = nil end end

-- Hit-testing ---------------------------------------------------------------

T["hit-test respeita ordem visual, visibilidade, hittable e clip"] = function()
    local gui, box = setup()
    local back = box("back", 0, 0, 100, 100)
    local front = box("front", 50, 50, 100, 100)
    A.eq(gui:hitTest(10, 10), back)
    A.eq(gui:hitTest(60, 60), front, "o último filho fica por cima")
    A.eq(gui:hitTest(300, 250), nil)
    front:setVisible(false)
    A.eq(gui:hitTest(60, 60), back)
    front:setVisible(true)
    front.hittable = false
    A.eq(gui:hitTest(60, 60), back, "hittable=false é transparente ao mouse")

    local clip = box("clip", 200, 0, 50, 50, nil, { clipChildren = true })
    local overflow = box("overflow", 40, 0, 50, 50, clip) -- leaves the parent
    A.eq(gui:hitTest(245, 10), overflow)
    A.eq(gui:hitTest(275, 10), nil, "parte fora do clip não recebe")
    clip.clipChildren = false
    A.eq(gui:hitTest(275, 10), overflow)
end

-- Hover, bubbling, click --------------------------------------------------

T["hover dispara mouseenter/mouseleave sem bubbling"] = function()
    local gui, box = setup()
    local parent = box("parent", 0, 0, 200, 200)
    local child = box("child", 10, 10, 50, 50, parent)
    local log = {}
    recorder(parent, { "mouseenter", "mouseleave" }, log)
    recorder(child, { "mouseenter", "mouseleave" }, log)
    gui:mousemoved(20, 20, 0, 0)
    gui:mousemoved(100, 100, 0, 0)
    gui:mousemoved(300, 250, 0, 0)
    A.eq(table.concat(log, ","), "child:mouseenter,child:mouseleave,parent:mouseenter,parent:mouseleave")
end

T["mousedown/click sobem até a raiz e podem ser interrompidos"] = function()
    local gui, box = setup()
    local parent = box("parent", 0, 0, 200, 200)
    local child = box("child", 10, 10, 50, 50, parent)
    local log = {}
    recorder(parent, { "mousedown", "click" }, log)
    recorder(child, { "mousedown", "click" }, log)
    child:on("click", function(ev) if ev.button == 2 then ev:stopPropagation() end end)
    gui:mousepressed(20, 20, 1)
    gui:mousereleased(20, 20, 1)
    A.eq(table.concat(log, ","), "child:mousedown,parent:mousedown,child:click,parent:click")
    clear(log)
    gui:mousepressed(20, 20, 2); gui:mousereleased(20, 20, 2)
    A.eq(table.concat(log, ","), "child:mousedown,parent:mousedown,child:click")
end

T["lx/ly são locais ao elemento atual"] = function()
    local gui, box = setup()
    local parent = box("parent", 100, 100, 100, 100)
    local child = box("child", 10, 10, 50, 50, parent)
    local seen = {}
    child:on("mousedown", function(ev) seen.child = { ev.lx, ev.ly } end)
    parent:on("mousedown", function(ev) seen.parent = { ev.lx, ev.ly } end)
    gui:mousepressed(115, 120, 1)
    A.eq(seen.child[1], 5); A.eq(seen.child[2], 10)
    A.eq(seen.parent[1], 15); A.eq(seen.parent[2], 20)
end

T["clique exige soltar sobre o mesmo elemento"] = function()
    local gui, box = setup()
    local a = box("a", 0, 0, 50, 50)
    local b = box("b", 100, 0, 50, 50)
    local clicks = 0
    a:on("click", function() clicks = clicks + 1 end)
    b:on("click", function() clicks = clicks + 1 end)
    gui:mousepressed(10, 10, 1)
    gui:mousereleased(110, 10, 1)
    A.eq(clicks, 0)
    gui:mousepressed(10, 10, 1)
    gui:mousereleased(10, 10, 1)
    A.eq(clicks, 1)
end

T["multi-click: a press far from the previous one restarts the count"] = function()
    local gui, box = setup()
    local a = box("a", 0, 0, 200, 200)
    local seen = {}
    a:on("mousedown", function(ev) seen[#seen + 1] = ev.presses end)
    local function click(x, y, n)
        gui:mousepressed(x, y, 1, false, n); gui:mousereleased(x, y, 1, false, n)
    end
    click(10, 10, 1)
    click(100, 100, 2) -- LÖVE says 2 (time only), but it is another spot
    click(101, 100, 3) -- same spot as the previous one: second click of the new sequence
    click(101, 100, 4)
    click(50, 50, 5)
    click(50, 50, 1)   -- timeout: LÖVE restarts at 1
    click(50, 50, 2)
    A.eq(table.concat(seen, ","), "1,1,2,3,1,1,2")
end

T["elementos cobertos não recebem cliques"] = function()
    local gui, box = setup()
    local under = box("under", 0, 0, 100, 100)
    local over = box("over", 0, 0, 100, 100)
    local log = {}
    recorder(under, { "mousedown" }, log)
    recorder(over, { "mousedown" }, log)
    A.truthy(gui:mousepressed(10, 10, 1))
    A.eq(table.concat(log, ","), "over:mousedown")
    A.falsy(gui:mousepressed(300, 250, 1), "fora de qualquer elemento retorna false")
end

-- Captura -------------------------------------------------------------------

T["captura entrega mouse fora dos limites até ser liberada"] = function()
    local gui, box = setup()
    local drag = box("drag", 0, 0, 50, 50)
    local other = box("other", 200, 200, 50, 50)
    local log = {}
    recorder(drag, { "mousemove", "mouseup" }, log)
    recorder(other, { "mousemove", "mouseup" }, log)
    gui:mousepressed(10, 10, 1)
    A.truthy(drag:captureMouse())
    gui:mousemoved(220, 220, 0, 0)
    gui:mousereleased(220, 220, 1)
    A.eq(table.concat(log, ","), "drag:mousemove,drag:mouseup")
    drag:releaseMouse()
    clear(log)
    gui:mousemoved(220, 220, 1, 1)
    A.eq(table.concat(log, ","), "other:mousemove")
end

T["captura é liberada ao destruir ou esconder o elemento"] = function()
    local gui, box = setup()
    local a = box("a", 0, 0, 50, 50)
    local b = box("b", 100, 0, 50, 50)
    a:captureMouse()
    a:destroy()
    A.eq(gui.input.captured, nil)
    b:captureMouse()
    b:setVisible(false)
    gui:mousemoved(5, 5, 0, 0)
    A.eq(gui.input.captured, nil)
end

-- Foco ----------------------------------------------------------------------

T["clicar foca o ancestral focável; clicar no vazio limpa"] = function()
    local gui, box = setup()
    local field = box("field", 0, 0, 100, 100, nil, { focusable = true })
    local inner = box("inner", 10, 10, 20, 20, field)
    local other = box("other", 200, 0, 50, 50, nil, { focusable = true })
    local log = {}
    recorder(field, { "focus", "blur" }, log)
    recorder(other, { "focus", "blur" }, log)

    gui:mousepressed(15, 15, 1)
    A.eq(gui.focus.focused, field, "foco sobe do filho não focável")
    gui:mousepressed(210, 10, 1)
    A.eq(gui.focus.focused, other)
    gui:mousepressed(350, 250, 1)
    A.eq(gui.focus.focused, nil)
    A.eq(table.concat(log, ","), "field:focus,field:blur,other:focus,other:blur")
end

T["preventDefault em mousedown cancela a mudança de foco"] = function()
    local gui, box = setup()
    local field = box("field", 0, 0, 100, 100, nil, { focusable = true })
    field:on("mousedown", function(ev) ev:preventDefault() end)
    gui:mousepressed(10, 10, 1)
    A.eq(gui.focus.focused, nil)
end

T["foco não permanece em elemento removido, escondido, desativado ou destruído"] = function()
    local gui, box = setup()
    local function focused(name)
        local el = box(name, 0, 0, 50, 50, nil, { focusable = true })
        A.truthy(el:focus())
        return el
    end
    local el = focused("a"); gui.root:remove(el); gui:update(0)
    A.eq(gui.focus.focused, nil, "removido")
    el = focused("b"); el:setVisible(false); gui:update(0)
    A.eq(gui.focus.focused, nil, "escondido")
    el = focused("c"); el:setEnabled(false); gui:update(0)
    A.eq(gui.focus.focused, nil, "desativado")
    el = focused("d"); local blurred = false
    el:on("blur", function() blurred = true end)
    el:destroy()
    A.eq(gui.focus.focused, nil, "destruído")
    A.truthy(blurred)
end

T["elemento desativado ou não focável não recebe foco"] = function()
    local gui, box = setup()
    local off = box("off", 0, 0, 50, 50, nil, { focusable = true, enabled = false })
    local plain = box("plain", 100, 0, 50, 50)
    A.falsy(off:focus())
    A.falsy(plain:focus())
    A.eq(gui.focus.focused, nil)
end

-- Teclado -------------------------------------------------------------------

T["teclado vai para o focado, ou para a raiz sem foco"] = function()
    local gui, box = setup()
    local field = box("field", 0, 0, 50, 50, nil, { focusable = true })
    local log = {}
    recorder(field, { "keydown", "textinput", "keyup" }, log)
    recorder(gui.root, { "keydown" }, log)
    gui:keypressed("a", "a", false)
    A.eq(table.concat(log, ","), "root:keydown")
    field:focus()
    clear(log)
    gui:keypressed("a", "a", false)
    gui:textinput("a")
    gui:keyreleased("a", "a")
    A.eq(table.concat(log, ","), "field:keydown,root:keydown,field:textinput,field:keyup")
    field:on("keydown", function(ev) ev:stopPropagation() end)
    A.truthy(gui:keypressed("b", "b", false), "retorna true quando consumido")
end

-- Disabled and destroyed ----------------------------------------------------

T["desativado não recebe eventos mas bloqueia o que está embaixo"] = function()
    local gui, box = setup()
    local under = box("under", 0, 0, 100, 100)
    local off = box("off", 0, 0, 100, 100, nil, { enabled = false })
    local child = box("child", 0, 0, 10, 10, off)
    local log = {}
    recorder(under, { "click" }, log)
    recorder(off, { "click" }, log)
    recorder(child, { "click" }, log)
    gui:mousepressed(5, 5, 1); gui:mousereleased(5, 5, 1)
    A.eq(#log, 0, "filho de desativado também é desativado")
end

T["destruído deixa de receber eventos e é esquecido pela entrada"] = function()
    local gui, box = setup()
    local el = box("el", 0, 0, 100, 100)
    local count = 0
    el:on("mousemove", function() count = count + 1 end)
    gui:mousemoved(10, 10, 0, 0)
    A.eq(gui.input.hovered, el)
    el:destroy()
    A.eq(gui.input.hovered, nil)
    gui:mousemoved(20, 20, 0, 0)
    A.eq(count, 1)
    A.eq(el._listeners, nil)
end

T["off durante o despacho não pula listeners"] = function()
    local gui, box = setup()
    local el = box("el", 0, 0, 100, 100)
    local calls = {}
    local first
    first = el:on("click", function() calls[#calls + 1] = 1; el:off("click", first) end)
    el:on("click", function() calls[#calls + 1] = 2 end)
    gui:mousepressed(5, 5, 1); gui:mousereleased(5, 5, 1)
    A.eq(table.concat(calls, ","), "1,2")
    gui:mousepressed(5, 5, 1); gui:mousereleased(5, 5, 1)
    A.eq(table.concat(calls, ","), "1,2,2")
end

T["hover é atualizado por quadro quando a interface muda sob o cursor"] = function()
    local gui, box = setup()
    local el = box("el", 0, 0, 100, 100)
    gui:mousemoved(300, 250, 0, 0)
    A.eq(gui.input.hovered, nil)
    el:setSize(400, 300)
    gui:update(0)
    A.eq(gui.input.hovered, el)
end

return T
