---@diagnostic disable
local GUI = require("love-gui")
local H = require("love-gui.testing.helpers")
local A = require("love-gui.testing.assertions")

local T = {}

local function key(ctx, k) ctx:keypressed(k, k, false) end

local function logSetup(props)
    local ctx = H.newCtx()
    props = props or {}
    props.x, props.y, props.w, props.h = 10, 10, 200, 100
    local log = ctx:add(GUI.LogView.new(props))
    ctx:update(0)
    return ctx, log
end

local function consoleSetup()
    local ctx = H.newCtx()
    local c = ctx:add(GUI.Console.new({ x = 0, y = 0, w = 300, h = 200 }))
    ctx:update(0)
    return ctx, c
end

T["logview: guarda entradas com nível e divide linhas"] = function()
    local _, log = logSetup()
    log:info("a")
    log:error("b\nc")
    A.eq(#log:getEntries(), 3)
    A.eq(log:getEntries()[2].level, "error")
    A.eq(log:getEntries()[3].text, "c")
    A.eq(log:getText(), "a\nb\nc")
    A.eq(log:getText("error"), "b\nc")
end

T["logview: maxLines descarta as mais antigas"] = function()
    local _, log = logSetup({ maxLines = 3 })
    for i = 1, 5 do log:info("l" .. i) end
    A.eq(#log:getEntries(), 3)
    A.eq(log:getText(), "l3\nl4\nl5")
end

T["logview: emite log e clear esvazia"] = function()
    local _, log = logSetup()
    local c = H.counter(log, "log")
    log:warn("x")
    A.eq(c.n, 1); A.eq(c.last.level, "warn"); A.eq(c.last.count, 1)
    log:clear()
    A.eq(#log:getEntries(), 0)
    A.eq(log:rowCount(), 0)
end

T["logview: autoScroll acompanha o fim, mas respeita quem rolou para cima"] = function()
    local _, log = logSetup()
    for i = 1, 50 do log:info("l" .. i) end
    local maxScroll = log:getContentHeight() - log:getViewHeight()
    A.truthy(maxScroll > 0, "deve haver o que rolar")
    A.truthy(math.abs(log.scroll - maxScroll) < 1, "acompanha o fim")
    log:setScroll(0)
    log:info("novo")
    A.eq(log.scroll, 0)
end

T["console: executa comando registrado com argumentos e aspas"] = function()
    local _, c = consoleSetup()
    local got
    c:register("say", function(args) got = args end)
    c:execute('say a "b c" d')
    A.eq(#got, 3); A.eq(got[2], "b c")
    A.eq(c.log:getEntries()[1].level, "input")
end

T["console: comando desconhecido e erro de Lua viram linhas error"] = function()
    local _, c = consoleSetup()
    c:register("boom", function() error("falhou") end)
    c:execute("nada")
    c:execute("boom")
    local e = c.log:getEntries()
    A.eq(e[2].level, "error")
    A.eq(e[4].level, "error")
    A.truthy(e[4].text:find("falhou", 1, true))
end

T["console: retorno do comando é impresso e help lista comandos"] = function()
    local _, c = consoleSetup()
    c:register("ola", function() return "oi" end, "cumprimenta")
    c:execute("ola")
    A.eq(c.log:getEntries()[2].text, "oi")
    c:execute("help")
    A.truthy(c.log:getText():find("ola - cumprimenta", 1, true))
    c:execute("clear")
    A.eq(#c.log:getEntries(), 0)
end

T["console: Enter envia, limpa o campo e Cima/Baixo percorrem o histórico"] = function()
    local ctx, c = consoleSetup()
    local ran = {}
    c:register("a", function() ran[#ran + 1] = "a" end)
    c:register("b", function() ran[#ran + 1] = "b" end)
    c:focusInput()
    ctx:textinput("a"); key(ctx, "return")
    ctx:textinput("b"); key(ctx, "return")
    A.eq(#ran, 2)
    A.eq(c.input:getText(), "")
    ctx:textinput("rascunho")
    key(ctx, "up"); A.eq(c.input:getText(), "b")
    key(ctx, "up"); A.eq(c.input:getText(), "a")
    key(ctx, "up"); A.eq(c.input:getText(), "a")
    key(ctx, "down"); A.eq(c.input:getText(), "b")
    key(ctx, "down"); A.eq(c.input:getText(), "rascunho")
end

T["console: janela com console e foco no campo"] = function()
    local ctx = H.newCtx({ width = 600, height = 400 })
    local win, c = GUI.Console.window(ctx, { title = "Console" })
    ctx:update(0)
    A.truthy(c.input:isFocused(), "o campo recebe o foco")
    c:print("ok")
    A.eq(c.log:rowCount(), 1)
    win:close()
end

T["log_view: clique direito seleciona a linha e menu de contexto copia/limpa"] = function()
    local clip = ""
    local origSet = love.system and love.system.setClipboardText
    love.system = love.system or {}
    love.system.setClipboardText = function(s) clip = tostring(s or "") end
    local ok, err = pcall(function()
        local ctx = H.newCtx()
        local lv = ctx:add(GUI.LogView.new({ x = 0, y = 0, w = 200, h = 100, multiple = true }))
        lv:info("line one")
        lv:warn("line two")
        ctx:update(0)

        -- Right-click on the first row selects it and opens the context menu
        ctx:mousepressed(10, 5, 2, false, 1)
        ctx:mousereleased(10, 5, 2, false, 1)
        A.eq(lv:getSelectedIndex(), 1)
        local menu = ctx.root.children[#ctx.root.children]
        A.truthy(menu and menu.isOpen)
        for i, it in ipairs(menu.items) do
            if it.text == "Copy" then menu:_choose(menu, i); break end
        end
        A.eq(clip, "line one")

        -- Clear via context menu
        ctx:mousepressed(10, 5, 2, false, 1)
        ctx:mousereleased(10, 5, 2, false, 1)
        menu = ctx.root.children[#ctx.root.children]
        for i, it in ipairs(menu.items) do
            if it.text == "Clear" then menu:_choose(menu, i); break end
        end
        A.eq(lv:rowCount(), 0)
    end)
    love.system.setClipboardText = origSet
    if not ok then error(err, 0) end
end

T["logview: overflow horizontal mantém barras fixas, não quebra linha e recalcula largura"] = function()
    local ctx, g = H.newCtx()
    local lv = GUI.LogView.new({ x = 10, y = 20, w = 150, h = 80, maxLines = 3 })
    -- Logging before attaching to the context still measures once attached
    lv:info(string.rep("palavra_longa ", 10))
    lv:info("curta 1")
    lv:info("curta 2")
    ctx:add(lv)
    ctx:update(0)

    A.truthy(lv.hscrollbar.visible, "barra horizontal aparece para linha longa")
    local hbx, hby = lv.hscrollbar:getGlobalPosition()

    -- Horizontal scroll does not shift the scrollbars' global position or hit-test
    lv:setScrollX(50)
    ctx:draw()
    local hbx2, hby2 = lv.hscrollbar:getGlobalPosition()
    A.eq(hbx2, hbx, "hscrollbar não se desloca com scrollX")
    A.eq(hby2, hby)
    A.eq(lv.hscrollbar.gx, hbx)
    A.eq(ctx:hitTest(hbx + 20, hby + 3), lv.hscrollbar, "hitTest encontra hscrollbar mesmo com scrollX > 0")

    -- Single-line drawing: uses print, never printf word-wrap
    A.eq(H.countCalls(g, "printf"), 0, "LogView não deve usar printf (evita quebra de linha sobrepondo linhas)")
    A.truthy(H.countCalls(g, "print") >= 3)

    -- Evicting the longest line via maxLines recalculates _maxW and hides hscrollbar
    lv:info("curta 3")
    ctx:update(0)
    A.falsy(lv.hscrollbar.visible, "barra horizontal some quando a linha longa é descartada")
    A.eq(lv.scrollX, 0)
end

T["console: redimensionar janela preserva autoScroll no fim e altura do input"] = function()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local win, c = GUI.Console.window(ctx, { title = "Console", w = 400, h = 260 })
    for i = 1, 40 do c:print("linha de teste número " .. i) end
    ctx:update(0)

    local maxScroll = c.log:getContentHeight() - c.log:getViewHeight()
    A.truthy(maxScroll > 0)
    A.truthy(math.abs(c.log.scroll - maxScroll) < 1, "autoScroll acompanha no layout inicial")

    -- Shrink window height: autoScroll stays pinned to the bottom and input keeps its height
    win:setSize(260, 150)
    ctx:update(0)
    maxScroll = c.log:getContentHeight() - c.log:getViewHeight()
    A.truthy(math.abs(c.log.scroll - maxScroll) < 1, "autoScroll continua no fim após encolher a janela")
    A.eq(c.input.h, 26, "campo de entrada não é esmagado")
end

return T
