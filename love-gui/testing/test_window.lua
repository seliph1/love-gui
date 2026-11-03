---@diagnostic disable
local GUI = require("love-gui")
local Renderer = require("love-gui.render.renderer")
local A = require("love-gui.testing.assertions")

local T = {}
local unpack = table.unpack or unpack

-- Minimal love.graphics substitute (10 px per character fonts).
local function fakeGfx()
    local g = { color = { 1, 1, 1, 1 }, lineWidth = 1, scissor = nil, font = { name = "default" } }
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
    function g.newFont()
        return {
            getWidth = function(_, s) return #s * 10 end,
            getHeight = function() return 10 end,
            getLineHeight = function() return 1 end,
            getWrap = function(_, s) return #s * 10, { s } end,
        }
    end
    return g
end

local function newCtx(theme)
    return GUI.new({ width = 400, height = 300, theme = theme,
        renderer = Renderer.new({ graphics = fakeGfx() }) })
end

local function press(ctx, x, y)
    ctx:mousemoved(x, y, 0, 0)
    ctx:mousepressed(x, y, 1, false, 1)
end
local function release(ctx, x, y) ctx:mousereleased(x, y, 1, false, 1) end

T["window: criação ativa a janela e a põe na frente"] = function()
    local ctx = newCtx()
    local a = ctx:createWindow({ title = "A", x = 10, y = 10, w = 150, h = 100 })
    local b = ctx:createWindow({ title = "B", x = 60, y = 40, w = 150, h = 100 })
    local m = ctx:getWindowManager()
    A.eq(m:getActive(), b)
    A.truthy(b.active)
    A.falsy(a.active)
    A.eq(m.children[#m.children], b)
    A.truthy(b.titlebar.checked)
    A.falsy(a.titlebar.checked)
end

T["window: layout posiciona barra de título e conteúdo"] = function()
    local ctx = newCtx()
    local w = ctx:createWindow({ x = 10, y = 10, w = 150, h = 100 })
    ctx:update(0)
    local bw = w.titlebar.x -- theme border width
    A.eq(w.titlebar.h, 22)
    A.eq(w.titlebar.w, 150 - 2 * bw)
    A.eq(w.content.y, bw + 22)
    A.eq(w.content.h, 100 - 2 * bw - 22)
end

T["window: clique traz a janela de trás para a frente"] = function()
    local ctx = newCtx()
    local a = ctx:createWindow({ x = 10, y = 10, w = 150, h = 100 })
    local b = ctx:createWindow({ x = 60, y = 40, w = 150, h = 100 })
    ctx:update(0)
    -- (20, 60) is only over A; (100, 80) is in the overlap, where B (the front one) wins
    A.eq(ctx:hitTest(100, 80), b.content)
    press(ctx, 20, 60); release(ctx, 20, 60)
    local m = ctx:getWindowManager()
    A.eq(m:getActive(), a)
    A.eq(m.children[#m.children], a)
    A.eq(ctx:hitTest(100, 80), a.content)
    A.falsy(b.active)
end

T["window: eventos activate e deactivate"] = function()
    local ctx = newCtx()
    local a = ctx:createWindow({ x = 10, y = 10, w = 100, h = 100 })
    local b = ctx:createWindow({ x = 200, y = 10, w = 100, h = 100 })
    local log = {}
    a:on("activate", function() log[#log + 1] = "a+" end)
    a:on("deactivate", function() log[#log + 1] = "a-" end)
    ctx:update(0)
    press(ctx, 20, 60); release(ctx, 20, 60)
    press(ctx, 210, 60); release(ctx, 210, 60)
    A.eq(table.concat(log, ","), "a+,a-")
    A.eq(ctx:getWindowManager():getActive(), b)
end

T["window: arraste pela barra de título sem saltos, com captura"] = function()
    local ctx = newCtx()
    local w = ctx:createWindow({ x = 50, y = 50, w = 150, h = 100 })
    ctx:update(0)
    press(ctx, 80, 60) -- title bar; offset (30, 10)
    A.eq(ctx.input.captured, w.titlebar)
    ctx:mousemoved(100, 90, 20, 30)
    A.eq(w.x, 70); A.eq(w.y, 80)
    ctx:mousemoved(380, 250, 0, 0) -- outside the window: capture keeps the drag going
    A.eq(w.x, 350); A.eq(w.y, 240)
    release(ctx, 380, 250)
    A.eq(ctx.input.captured, nil)
    ctx:mousemoved(10, 10, 0, 0)
    A.eq(w.x, 350) -- stopped dragging
end

T["window: arraste mantém a barra de título dentro da área"] = function()
    local ctx = newCtx()
    local w = ctx:createWindow({ x = 100, y = 100, w = 150, h = 100 })
    ctx:update(0)
    press(ctx, 120, 110)
    ctx:mousemoved(-500, -500, 0, 0)
    A.eq(w.y, 0)
    A.eq(w.x, 40 - 150)
    ctx:mousemoved(9000, 9000, 0, 0)
    A.eq(w.y, 300 - w.titlebar.h)
    A.eq(w.x, 400 - 40)
    release(ctx, 9000, 9000)
end

T["window: arrastar o conteúdo não move a janela"] = function()
    local ctx = newCtx()
    local w = ctx:createWindow({ x = 50, y = 50, w = 150, h = 100 })
    ctx:update(0)
    press(ctx, 80, 120)
    ctx:mousemoved(120, 160, 40, 40)
    release(ctx, 120, 160)
    A.eq(w.x, 50); A.eq(w.y, 50)
end

T["window: widgets no conteúdo recebem cliques e ativam a janela"] = function()
    local ctx = newCtx()
    local a = ctx:createWindow({ x = 10, y = 10, w = 200, h = 150 })
    local b = ctx:createWindow({ x = 220, y = 10, w = 150, h = 100 })
    local btn = a:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30, text = "OK" }))
    local n = 0
    btn:on("action", function() n = n + 1 end)
    ctx:update(0)
    A.eq(btn.parent, a.content)
    A.eq(ctx:getWindowManager():getActive(), b)
    local gx, gy = btn:getGlobalPosition()
    press(ctx, gx + 5, gy + 5); release(ctx, gx + 5, gy + 5)
    A.eq(n, 1)
    A.eq(ctx:getWindowManager():getActive(), a)
end

T["window: conteúdo fora da janela é recortado no hit-test"] = function()
    local ctx = newCtx()
    local a = ctx:createWindow({ x = 10, y = 10, w = 100, h = 80 })
    local btn = a:add(GUI.Button.new({ x = 60, y = 10, w = 100, h = 30, text = "OK" }))
    ctx:update(0)
    local gx, gy = btn:getGlobalPosition()
    A.eq(ctx:hitTest(gx + 5, gy + 5), btn)
    A.eq(ctx:hitTest(gx + 95, gy + 5), nil) -- part of the button outside the window
end

T["window: close dispara evento, destrói e reativa a anterior"] = function()
    local ctx = newCtx()
    local a = ctx:createWindow({ x = 10, y = 10, w = 100, h = 100 })
    local b = ctx:createWindow({ x = 120, y = 10, w = 100, h = 100 })
    local m = ctx:getWindowManager()
    local closed = 0
    b:on("close", function() closed = closed + 1 end)
    A.truthy(b:close())
    A.eq(closed, 1)
    A.truthy(b:isDestroyed())
    A.eq(m:getActive(), a)
    A.truthy(a.active)
    A.eq(#m.children, 1)
end

T["window: close pode ser cancelado"] = function()
    local ctx = newCtx()
    local w = ctx:createWindow({ x = 10, y = 10, w = 100, h = 100 })
    w:on("close", function(ev) ev:preventDefault() end)
    A.falsy(w:close())
    A.falsy(w:isDestroyed())
    A.eq(ctx:getWindowManager():getActive(), w)
end

T["window: destruir direto limpa captura, hover e janela ativa"] = function()
    local ctx = newCtx()
    local w = ctx:createWindow({ x = 50, y = 50, w = 150, h = 100 })
    local btn = w:add(GUI.Button.new({ x = 5, y = 5, w = 60, h = 30 }))
    ctx:update(0)
    press(ctx, 80, 60) -- starts the drag (capture)
    A.eq(ctx.input.captured, w.titlebar)
    w:destroy()
    A.eq(ctx.input.captured, nil)
    A.eq(ctx.input.hovered, nil)
    A.eq(ctx:getWindowManager():getActive(), nil)
    A.truthy(btn:isDestroyed())
    ctx:mousemoved(90, 70, 0, 0) -- must not fail
    release(ctx, 90, 70)
end

T["window: janela oculta não é reativada ao fechar outra"] = function()
    local ctx = newCtx()
    local a = ctx:createWindow({ x = 10, y = 10, w = 100, h = 100 })
    local b = ctx:createWindow({ x = 120, y = 10, w = 100, h = 100 })
    local c = ctx:createWindow({ x = 230, y = 10, w = 100, h = 100 })
    b:setVisible(false)
    c:close()
    A.eq(ctx:getWindowManager():getActive(), a)
end

T["window: gerenciador acompanha o redimensionamento e não bloqueia cliques"] = function()
    local ctx = newCtx()
    ctx:createWindow({ x = 10, y = 10, w = 50, h = 50 })
    local m = ctx:getWindowManager()
    local below = ctx:add(GUI.Button.new({ x = 300, y = 200, w = 50, h = 30 }))
    ctx:update(0)
    A.eq(ctx:hitTest(310, 210), below)
    ctx:resize(800, 600)
    ctx:update(0)
    A.eq(m.w, 800); A.eq(m.h, 600)
end

T["window: desenha em todos os temas"] = function()
    for _, theme in ipairs({ "classic", "dark", "light" }) do
        local ctx = newCtx(theme)
        local a = ctx:createWindow({ title = "Janela A", x = 10, y = 10, w = 150, h = 100 })
        ctx:createWindow({ title = "Janela B", x = 60, y = 40, w = 150, h = 100 })
        a:add(GUI.Label.new({ text = "olá", x = 4, y = 4, w = 40, h = 14 }))
        ctx:update(0)
        ctx:draw()
    end
end

T["window: desenha o fundo opaco da janela"] = function()
    local g = fakeGfx()
    local rects = {}
    g.rectangle = function(mode, x, y, w, h) rects[#rects + 1] = { mode, x, y, w, h } end
    local ctx = GUI.new({ width = 400, height = 300, theme = "dark", renderer = Renderer.new({ graphics = g }) })
    ctx:createWindow({ x = 10, y = 20, w = 150, h = 100 })
    ctx:update(0)
    ctx:draw()
    local found = false
    for _, r in ipairs(rects) do
        if r[1] == "fill" and r[2] == 10 and r[3] == 20 and r[4] == 150 and r[5] == 100 then found = true end
    end
    A.truthy(found, "fundo da janela não foi desenhado")
end

T["window: barra de título muda de cor entre ativa e inativa"] = function()
    local ctx = newCtx("dark")
    local a = ctx:createWindow({ x = 10, y = 10, w = 100, h = 100 })
    local b = ctx:createWindow({ x = 120, y = 10, w = 100, h = 100 })
    local ca, cb = a.titlebar:getStyle("bg"), b.titlebar:getStyle("bg")
    A.truthy(ca[1] ~= cb[1] or ca[2] ~= cb[2] or ca[3] ~= cb[3])
end

-- Resizing, limits, states and buttons ---------------------------------

local function newWin(props)
    local ctx = newCtx()
    props = props or {}
    props.x, props.y, props.w, props.h = props.x or 50, props.y or 50, props.w or 150, props.h or 100
    local w = ctx:createWindow(props)
    ctx:update(0)
    return ctx, w
end

local function drag(ctx, x1, y1, x2, y2)
    press(ctx, x1, y1)
    ctx:mousemoved(x2, y2, 0, 0)
    release(ctx, x2, y2)
    ctx:update(0) -- the layout (grips) is redone every frame
end

T["window: redimensiona pela borda direita e inferior, sem saltos"] = function()
    local ctx, w = newWin()
    drag(ctx, 198, 100, 230, 100) -- east edge
    A.eq(w.w, 182); A.eq(w.x, 50)
    drag(ctx, 100, 148, 100, 120) -- south edge (y = 50 + 100 - 2)
    A.eq(w.h, 72)
    A.eq(ctx.input.captured, nil)
end

T["window: borda esquerda e superior mantêm o lado oposto parado"] = function()
    local ctx, w = newWin({ x = 100, y = 100 })
    drag(ctx, 102, 150, 82, 150) -- west edge, 20 px to the left
    A.eq(w.x, 80); A.eq(w.w, 170)
    drag(ctx, 150, 102, 150, 90) -- north edge, 12 px up
    A.eq(w.y, 88); A.eq(w.h, 112)
end

T["window: canto sudeste altera largura e altura"] = function()
    local ctx, w = newWin()
    drag(ctx, 197, 147, 217, 177)
    A.eq(w.w, 170); A.eq(w.h, 130)
    A.eq(w.x, 50); A.eq(w.y, 50)
end

T["window: respeita tamanhos mínimo e máximo"] = function()
    local ctx, w = newWin({ minW = 120, minH = 60, maxW = 200, maxH = 150 })
    drag(ctx, 198, 100, 700, 100)
    A.eq(w.w, 200)
    drag(ctx, 248, 100, -500, 100)
    A.eq(w.w, 120)
    -- left with minimum: the right edge does not move
    local right = w.x + w.w
    drag(ctx, w.x + 2, 100, w.x + 400, 100)
    A.eq(w.x + w.w, right)
    A.eq(w.w, 120)
    w:setSize(500, 500)
    A.eq(w.w, 200); A.eq(w.h, 150)
    w:setSize(10, 10)
    A.eq(w.w, 120); A.eq(w.h, 60)
end

T["window: topo não passa de y = 0 ao redimensionar"] = function()
    local ctx, w = newWin({ y = 30 })
    drag(ctx, 100, 32, 100, -200)
    A.eq(w.y, 0)
    A.eq(w.y + w.h, 130)
end

T["window: redimensionamento continua com o mouse fora e atualiza layout"] = function()
    local ctx, w = newWin()
    press(ctx, 198, 100)
    ctx:mousemoved(390, 100, 0, 0)
    ctx:update(0)
    A.eq(w.w, 342)
    A.eq(w.titlebar.w, 342 - 2 * w.titlebar.x)
    A.eq(w.grips.e.x, 337)
    release(ctx, 390, 100)
end

T["window: resizable = false remove as alças"] = function()
    local ctx, w = newWin({ resizable = false })
    A.falsy(w.grips.e.visible)
    A.falsy(w.maxButton.visible)
    drag(ctx, 198, 100, 230, 100)
    A.eq(w.w, 150)
end

T["window: botão fechar fecha a janela"] = function()
    local ctx, w = newWin()
    local gx, gy = w.closeButton:getGlobalPosition()
    A.truthy(w.closeButton.visible)
    press(ctx, gx + 8, gy + 8); release(ctx, gx + 8, gy + 8)
    A.truthy(w:isDestroyed())
    A.eq(ctx.input.captured, nil)
    A.eq(#ctx:getWindowManager().children, 0)
end

T["window: closable = false esconde o botão e a janela não fecha pelo clique"] = function()
    local ctx, w = newWin({ closable = false })
    ctx:update(0)
    A.falsy(w.closeButton.visible)
    A.falsy(w:isDestroyed())
end

T["window: maximizar, restaurar e duplo clique na barra"] = function()
    local ctx, w = newWin()
    local states = {}
    w:on("statechange", function(ev) states[#states + 1] = ev.state end)
    local gx, gy = w.maxButton:getGlobalPosition()
    press(ctx, gx + 8, gy + 8); release(ctx, gx + 8, gy + 8)
    ctx:update(0)
    A.eq(w.state, "maximized")
    A.eq(w.x, 0); A.eq(w.y, 0); A.eq(w.w, 400); A.eq(w.h, 300)
    A.eq(w.maxButton.kind, "restore")
    A.falsy(w.grips.e.visible)
    -- dragging the bar of a maximized window does not move it
    drag(ctx, 100, 10, 200, 100)
    A.eq(w.x, 0)
    -- double click on the bar restores
    ctx:mousemoved(100, 10, 0, 0)
    ctx:mousepressed(100, 10, 1, false, 2)
    ctx:mousereleased(100, 10, 1, false, 2)
    A.eq(w.state, "normal")
    A.eq(w.x, 50); A.eq(w.y, 50); A.eq(w.w, 150); A.eq(w.h, 100)
    A.eq(table.concat(states, ","), "maximized,normal")
end

T["window: janela maximizada acompanha o redimensionamento da tela"] = function()
    local ctx, w = newWin()
    w:maximize()
    ctx:resize(640, 480)
    ctx:update(0)
    A.eq(w.w, 640); A.eq(w.h, 480)
    w:restore()
    A.eq(w.w, 150)
end

T["window: minimizar recolhe à barra e restaura o tamanho"] = function()
    local ctx, w = newWin()
    local btn = w:add(GUI.Button.new({ x = 5, y = 5, w = 50, h = 20 }))
    w:minimize()
    ctx:update(0)
    A.eq(w.state, "minimized")
    A.eq(w.h, w:getBarHeight() + 2 * w:getStyle("borderWidth", 0))
    A.falsy(w.content.visible)
    A.eq(ctx:hitTest(60, 90), nil) -- where the content used to be
    A.falsy(w.grips.s.visible)
    w:toggleMinimize()
    A.eq(w.state, "normal")
    A.eq(w.h, 100); A.eq(w.w, 150)
    A.truthy(w.content.visible)
    A.truthy(btn:isShown())
end

T["window: minimizar de maximizada volta ao normal antes de recolher"] = function()
    local ctx, w = newWin()
    w:maximize()
    w:minimize()
    A.eq(w.state, "minimized")
    A.eq(w.x, 50); A.eq(w.w, 150)
    w:restore()
    A.eq(w.h, 100)
end

T["window: botões da barra não iniciam o arraste da janela"] = function()
    local ctx, w = newWin()
    local gx, gy = w.minButton:getGlobalPosition()
    press(ctx, gx + 8, gy + 8)
    ctx:mousemoved(gx + 100, gy + 100, 0, 0)
    release(ctx, gx + 100, gy + 100)
    A.eq(w.x, 50); A.eq(w.y, 50)
end

T["window: clique numa alça ativa a janela de trás"] = function()
    local ctx = newCtx()
    local a = ctx:createWindow({ x = 10, y = 10, w = 150, h = 100 })
    ctx:createWindow({ x = 200, y = 10, w = 150, h = 100 })
    ctx:update(0)
    drag(ctx, 158, 60, 160, 60) -- east edge of A
    A.eq(ctx:getWindowManager():getActive(), a)
end

T["window: desenha estados e botões em todos os temas"] = function()
    for _, theme in ipairs({ "classic", "dark", "light" }) do
        local ctx = newCtx(theme)
        local a = ctx:createWindow({ title = "A", x = 10, y = 10, w = 150, h = 100 })
        local b = ctx:createWindow({ title = "B", x = 60, y = 40, w = 150, h = 100 })
        b:maximize(); ctx:update(0); ctx:draw()
        b:minimize(); ctx:update(0); ctx:draw()
        a:minimize(); ctx:update(0); ctx:draw()
    end
end

T["modal: véu bloqueia janelas de trás e só a modal é ativa"] = function()
    local ctx = newCtx()
    local a = ctx:createWindow({ x = 10, y = 10, w = 150, h = 100 })
    local d = ctx:createWindow({ title = "Dialogo", x = 200, y = 100, w = 150, h = 100, modal = true })
    ctx:update(0)
    local m = ctx:getWindowManager()
    A.truthy(d:isModal())
    A.eq(m:getModal(), d)
    A.eq(m:getActive(), d)
    A.eq(m.children[#m.children], d)
    A.truthy(ctx:hitTest(20, 60).isBackdrop, "clique sobre A acerta o véu")
    A.eq(ctx:hitTest(210, 150), d.content)
    press(ctx, 20, 60); release(ctx, 20, 60)
    A.eq(m:getActive(), d, "A não é ativada")
    A.falsy(a:activate() or m:activate(a))
    -- a window created with the modal open stays behind the veil
    local c = ctx:createWindow({ x = 10, y = 150, w = 100, h = 100 })
    ctx:update(0)
    A.eq(m.children[#m.children], d)
    A.eq(m:getActive(), d)
    A.truthy(ctx:hitTest(20, 200).isBackdrop)
    c:destroy()
end

T["modal: foco entra na janela e volta ao fechar; outsideclick"] = function()
    local ctx = newCtx()
    local a = ctx:createWindow({ x = 10, y = 10, w = 150, h = 100 })
    local before = a:add(GUI.Button.new({ text = "A", x = 0, y = 0, w = 50, h = 20 }))
    before:focus()
    local d = ctx:createWindow({ x = 200, y = 100, w = 150, h = 100 })
    local ok = d:add(GUI.Button.new({ text = "OK", x = 0, y = 0, w = 50, h = 20 }))
    d:setModal(true)
    ctx:update(0)
    A.eq(ctx.focus.focused, ok)
    local clicks = 0
    d:on("outsideclick", function() clicks = clicks + 1 end)
    press(ctx, 20, 60); release(ctx, 20, 60)
    A.eq(clicks, 1)
    A.eq(ctx.focus.focused, ok, "clicar no véu não tira o foco")
    d:close()
    ctx:update(0)
    A.eq(ctx.focus.focused, before)
    local m = ctx:getWindowManager()
    A.eq(#m.modals, 0)
    A.eq(m:getActive(), a)
    A.falsy(ctx:hitTest(20, 60).isBackdrop)
    for _, ch in ipairs(m.children) do A.falsy(ch.isBackdrop, "véu removido") end
end

T["modal: empilhadas, a de cima é a ativa e ao fechar volta a anterior"] = function()
    local ctx = newCtx()
    local d1 = ctx:createWindow({ x = 10, y = 10, w = 150, h = 100, modal = true })
    local d2 = ctx:createWindow({ x = 100, y = 60, w = 150, h = 100, modal = true })
    ctx:update(0)
    local m = ctx:getWindowManager()
    A.eq(m:getModal(), d2)
    A.eq(m.children[#m.children], d2)
    A.truthy(m.children[#m.children - 1].isBackdrop)
    A.falsy(m:activate(d1))
    d2:close()
    A.eq(m:getModal(), d1)
    A.eq(m:getActive(), d1)
    d1:setModal(false)
    A.eq(m:getModal(), nil)
    A.truthy(d1.parent == m, "continua aberta")
end

T["padrões: janela, botão e lista sem tamanho informado"] = function()
    local ctx = newCtx()
    local w = ctx:createWindow({ title = "X" })
    A.eq(w.w, 300)
    A.eq(w.h, 200)
    local small = ctx:createWindow({ w = 120 })
    A.eq(small.w, 120)
    A.eq(small.h, 200)

    local btn = w:add(GUI.Button.new({ text = "Texto" }))
    local list = w:add(GUI.List.new({ x = 0, y = 40 }))
    local fixed = w:add(GUI.Button.new({ text = "Texto", w = 90, h = 30 }))
    ctx:update(0)
    A.truthy(btn.w > 0 and btn.h > 0, "botão usa o tamanho do conteúdo")
    A.eq(list.w, 150)
    A.eq(list.h, 120)
    A.eq(fixed.w, 90)
    A.eq(fixed.h, 30)
end

T["window: setLayout organiza os filhos do conteúdo"] = function()
    local ctx = newCtx()
    local w = ctx:createWindow({ x = 10, y = 10, w = 300, h = 200 })
    A.eq(w:setLayout("flex", { direction = "row", gap = 6, padding = 8 }), w)
    A.falsy(w.layoutEngine, "a janela em si não ganha engine")
    A.truthy(w.content.layoutEngine)
    local a = w:add(GUI.Button.new({ text = "A", w = 50, h = 20 }))
    local b = w:add(GUI.Button.new({ text = "B", w = 50, h = 20 }))
    ctx:update(0)
    A.eq(a.x, 8)
    A.eq(b.x, 8 + 50 + 6)
    A.eq(a.y, b.y)
end

T["window: alwaysOnTop mantém a janela acima de janelas normais"] = function()
    local ctx = newCtx()
    local wNormal1 = ctx:createWindow({ title = "Normal 1", x = 10, y = 10, w = 150, h = 100 })
    local wTop = ctx:createWindow({ title = "Always On Top", x = 30, y = 30, w = 150, h = 100, alwaysOnTop = true })
    local wNormal2 = ctx:createWindow({ title = "Normal 2", x = 50, y = 50, w = 150, h = 100 })

    A.truthy(wTop:isAlwaysOnTop())
    A.falsy(wNormal1:isAlwaysOnTop())
    A.falsy(wNormal2:isAlwaysOnTop())

    local mgr = ctx:getWindowManager()
    local idxTop = mgr:indexOf(wTop)
    local idxN1 = mgr:indexOf(wNormal1)
    local idxN2 = mgr:indexOf(wNormal2)
    A.truthy(idxTop > idxN1, "wTop acima de wNormal1")
    A.truthy(idxTop > idxN2, "wTop acima de wNormal2 mesmo sendo criada depois")

    -- Activating wNormal1 brings it to the top of normal windows, but still below wTop
    press(ctx, 25, 25)
    release(ctx, 25, 25)
    A.eq(mgr:getActive(), wNormal1)
    idxTop = mgr:indexOf(wTop)
    idxN1 = mgr:indexOf(wNormal1)
    idxN2 = mgr:indexOf(wNormal2)
    A.truthy(idxN1 > idxN2, "wNormal1 subiu acima de wNormal2")
    A.truthy(idxTop > idxN1, "wTop continua acima de wNormal1")

    -- Switching alwaysOnTop dynamically
    wNormal1:setAlwaysOnTop(true)
    A.truthy(wNormal1:isAlwaysOnTop())
    idxTop = mgr:indexOf(wTop)
    idxN1 = mgr:indexOf(wNormal1)
    A.truthy(idxN1 > idxTop, "wNormal1 agora no topo é maior que wTop")
end

T["window: workspace inicial e herança do estado global"] = function()
    local ctx = newCtx()
    A.eq(ctx:getWorkspace(), 1)
    local w1 = ctx:createWindow({ title = "W1", x = 10, y = 10, w = 150, h = 100 })
    A.eq(w1:getWorkspace(), 1)
    A.truthy(w1:isInCurrentWorkspace())

    local w2 = ctx:createWindow({ title = "W2", x = 20, y = 20, w = 150, h = 100, workspace = 2 })
    A.eq(w2:getWorkspace(), 2)
    A.falsy(w2:isInCurrentWorkspace())

    ctx:setWorkspace(2)
    A.eq(ctx:getWorkspace(), 2)
    A.falsy(w1:isInCurrentWorkspace())
    A.truthy(w2:isInCurrentWorkspace())

    local w3 = ctx:createWindow({ title = "W3", x = 30, y = 30, w = 150, h = 100 })
    A.eq(w3:getWorkspace(), 2)
    A.truthy(w3:isInCurrentWorkspace())
end

T["window: janela de outro workspace não desenha e não atualiza"] = function()
    local ctx = newCtx()
    local wA = ctx:createWindow({ title = "WA", x = 10, y = 10, w = 150, h = 100, workspace = 1 })
    local wB = ctx:createWindow({ title = "WB", x = 60, y = 40, w = 150, h = 100, workspace = 2 })

    local countA, countB = 0, 0
    local drawA, drawB = 0, 0

    local childA = GUI.Widget.new()
    function childA:updateSelf() countA = countA + 1 end
    function childA:drawSelf() drawA = drawA + 1 end
    wA:add(childA)

    local childB = GUI.Widget.new()
    function childB:updateSelf() countB = countB + 1 end
    function childB:drawSelf() drawB = drawB + 1 end
    wB:add(childB)

    -- In workspace 1: only WA should update and draw
    ctx:update(0.016)
    ctx:draw()

    A.truthy(countA > 0, "childA deve atualizar no workspace 1")
    A.eq(countB, 0, "childB NÃO deve atualizar no workspace 1")
    A.truthy(drawA > 0, "childA deve desenhar no workspace 1")
    A.eq(drawB, 0, "childB NÃO deve desenhar no workspace 1")

    -- Switch to workspace 2: only WB should update and draw
    local prevCountA = countA
    local prevDrawA = drawA
    ctx:setWorkspace(2)

    ctx:update(0.016)
    ctx:draw()

    A.eq(countA, prevCountA, "childA NÃO deve atualizar no workspace 2")
    A.truthy(countB > 0, "childB deve atualizar no workspace 2")
    A.eq(drawA, prevDrawA, "childA NÃO deve desenhar no workspace 2")
    A.truthy(drawB > 0, "childB deve desenhar no workspace 2")
end

T["window: propriedade allWorkspaces aparece em todos os workspaces independente"] = function()
    local ctx = newCtx()
    local wPinned = ctx:createWindow({
        title = "Pinned", x = 10, y = 10, w = 150, h = 100,
        allWorkspaces = true,
    })
    A.truthy(wPinned:isAllWorkspaces())
    A.truthy(wPinned.allWorkspaces)

    local updates = 0
    local draws = 0
    local c = GUI.Widget.new()
    function c:updateSelf() updates = updates + 1 end
    function c:drawSelf() draws = draws + 1 end
    wPinned:add(c)

    -- Test across workspaces 1, 2, "editor", and 99
    local wsList = { 1, 2, "editor", 99 }
    for _, ws in ipairs(wsList) do
        ctx:setWorkspace(ws)
        A.truthy(wPinned:isInCurrentWorkspace(), "deve estar presente no workspace " .. tostring(ws))
        local uBefore = updates
        local dBefore = draws
        ctx:update(0.016)
        ctx:draw()
        A.truthy(updates > uBefore, "deve atualizar no workspace " .. tostring(ws))
        A.truthy(draws > dBefore, "deve desenhar no workspace " .. tostring(ws))
    end

    -- Disabling allWorkspaces makes it bound to its assigned workspace
    wPinned:setAllWorkspaces(false)
    A.falsy(wPinned:isAllWorkspaces())
    wPinned:setWorkspace(2)

    ctx:setWorkspace(1)
    A.falsy(wPinned:isInCurrentWorkspace())

    ctx:setWorkspace(2)
    A.truthy(wPinned:isInCurrentWorkspace())
end

T["window: ativação e hitTest respeitam workspaces"] = function()
    local ctx = newCtx()
    local wA = ctx:createWindow({ title = "A", x = 10, y = 10, w = 150, h = 100, workspace = 1 })
    local wB = ctx:createWindow({ title = "B", x = 10, y = 10, w = 150, h = 100, workspace = 2 })
    local mgr = ctx:getWindowManager()

    -- Workspace 1: WA is active; WB is not in workspace and cannot be hit
    ctx:setWorkspace(1)
    ctx:update(0)
    A.eq(mgr:getActive(), wA)
    A.falsy(mgr:activate(wB)) -- cannot activate window of inactive workspace
    A.eq(ctx:hitTest(20, 20), wA.titlebar)

    -- Switch to Workspace 2: WB is active; WA cannot be hit
    ctx:setWorkspace(2)
    ctx:update(0)
    A.eq(mgr:getActive(), wB)
    A.falsy(mgr:activate(wA))
    A.eq(ctx:hitTest(20, 20), wB.titlebar)
end

T["element: elementos no root sem janela podem usar workspace"] = function()
    local ctx = newCtx()
    -- Element without workspace: global by default
    local defaultElem = ctx:add(GUI.Button.new({ x = 0, y = 0, w = 50, h = 30 }))
    -- Element explicit to workspace 1
    local elem1 = ctx:add(GUI.Button.new({ x = 60, y = 0, w = 50, h = 30, workspace = 1 }))
    -- Element explicit to workspace 2
    local elem2 = ctx:add(GUI.Button.new({ x = 120, y = 0, w = 50, h = 30, workspace = 2 }))

    local countDef, count1, count2 = 0, 0, 0
    function defaultElem:updateSelf() countDef = countDef + 1 end
    function elem1:updateSelf() count1 = count1 + 1 end
    function elem2:updateSelf() count2 = count2 + 1 end

    -- In Workspace 1: defaultElem and elem1 update and are hitable
    ctx:setWorkspace(1)
    ctx:update(0.016)
    A.truthy(countDef > 0)
    A.truthy(count1 > 0)
    A.eq(count2, 0)
    A.eq(ctx:hitTest(10, 10), defaultElem)
    A.eq(ctx:hitTest(70, 10), elem1)
    A.falsy(ctx:hitTest(130, 10))

    -- In Workspace 2: defaultElem and elem2 update and are hitable
    ctx:setWorkspace(2)
    local prevCount1 = count1
    ctx:update(0.016)
    A.truthy(countDef > 1)
    A.eq(count1, prevCount1)
    A.truthy(count2 > 0)
    A.eq(ctx:hitTest(10, 10), defaultElem)
    A.falsy(ctx:hitTest(70, 10))
    A.eq(ctx:hitTest(130, 10), elem2)
end

T["workspace: o estado ativo mora só no contexto"] = function()
    local ctx = newCtx()
    A.eq(GUI.workspace, nil)
    A.eq(GUI.setWorkspace, nil)
    ctx:setWorkspace("menu")
    A.eq(ctx:getWorkspace(), "menu")
    A.eq(ctx:getWindowManager():getWorkspace(), "menu")
    ctx:getWindowManager():setWorkspace("game")
    A.eq(ctx:getWorkspace(), "game")
    ctx:setWorkspace(nil)
    A.eq(ctx:getWorkspace(), 1)
    A.eq(GUI.new({ workspace = false }):getWorkspace(), false)
end

T["workspace: janela e elemento comum seguem a mesma regra"] = function()
    local ctx = newCtx()
    local win = ctx:createWindow({ title = "W", w = 100, h = 80 })
    local tagged = ctx:add(GUI.Button.new({ w = 40, h = 20, workspace = "other" }))
    local loose = ctx:add(GUI.Button.new({ w = 40, h = 20 }))
    A.eq(win:getWorkspace(), 1) -- windows get the state active at creation
    A.eq(loose:getWorkspace(), nil) -- elements belong to every state
    A.truthy(win:isInCurrentWorkspace())
    A.falsy(tagged:isInCurrentWorkspace())
    A.truthy(loose:isInCurrentWorkspace())
    ctx:setWorkspace("other")
    A.falsy(win:isInCurrentWorkspace())
    A.truthy(tagged:isInCurrentWorkspace())
    A.truthy(loose:isInCurrentWorkspace())
    -- Window no longer overrides what Element already does
    A.eq(rawget(GUI.Window, "isInCurrentWorkspace"), nil)
    A.eq(rawget(GUI.Window, "isAllWorkspaces"), nil)
end

T["workspace: só allWorkspaces vale para todos os estados, sem apelidos nem IDs reservados"] = function()
    local ctx = newCtx()
    local everywhere = ctx:add(GUI.Button.new({ w = 40, h = 20, workspace = "a", allWorkspaces = true }))
    local sticky = ctx:add(GUI.Button.new({ w = 40, h = 20, workspace = "a", sticky = true }))
    local all = ctx:add(GUI.Button.new({ w = 40, h = 20, workspace = "all" }))
    local star = ctx:add(GUI.Button.new({ w = 40, h = 20, workspace = "*" }))
    ctx:setWorkspace("b")
    A.truthy(everywhere:isInCurrentWorkspace())
    A.falsy(sticky:isInCurrentWorkspace())
    A.falsy(all:isInCurrentWorkspace())
    A.falsy(star:isInCurrentWorkspace())
    ctx:setWorkspace("all")
    A.truthy(all:isInCurrentWorkspace())
end

T["workspace: trocar de estado limpa foco, hover e captura sem WindowManager"] = function()
    local ctx = newCtx()
    local a = ctx:add(GUI.Button.new({ x = 0, y = 0, w = 60, h = 30, workspace = 1 }))
    local b = ctx:add(GUI.Button.new({ x = 100, y = 0, w = 60, h = 30, workspace = 2 }))
    A.eq(ctx.windowManager, nil)
    ctx:mousemoved(10, 10, 0, 0)
    ctx.focus:set(a)
    A.truthy(ctx.input.hovered == a)
    A.truthy(ctx.focus.focused == a)
    ctx:setWorkspace(2)
    A.eq(ctx.focus.focused, nil) -- immediately, not on the next update
    A.eq(ctx.input.hovered, nil)
    A.truthy(ctx.needsLayout)
    ctx:mousemoved(110, 10, 0, 0)
    A.truthy(ctx.input.hovered == b)
end

T["workspace: a janela ativa muda de estado junto com o contexto"] = function()
    local ctx = newCtx()
    local wA = ctx:createWindow({ title = "A", x = 10, y = 10, w = 100, h = 80, workspace = 1 })
    local wB = ctx:createWindow({ title = "B", x = 10, y = 10, w = 100, h = 80, workspace = 2 })
    local mgr = ctx:getWindowManager()
    A.truthy(mgr:getActive() == wA)
    ctx:setWorkspace(2)
    A.truthy(mgr:getActive() == wB)
    mgr:setWorkspace(1)
    A.eq(ctx:getWorkspace(), 1)
    A.truthy(mgr:getActive() == wA)
end

return T
