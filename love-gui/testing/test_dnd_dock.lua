---@diagnostic disable
local GUI = require("love-gui")
local Renderer = require("love-gui.render.renderer")
local A = require("love-gui.testing.assertions")

local T = {}
local unpack = table.unpack or unpack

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
    function g.polygon() end
    function g.line() end
    function g.circle() end
    function g.print() end
    function g.printf() end
    function g.draw() end
    function g.newFont()
        return {
            getWidth = function(_, s) return #tostring(s) * 8 end,
            getHeight = function() return 12 end,
            getLineHeight = function() return 1 end,
            getWrap = function(_, s) return #tostring(s) * 8, { tostring(s) } end,
        }
    end
    return g
end

local function newCtx(opts)
    opts = opts or {}
    return GUI.new({
        width = opts.width or 800,
        height = opts.height or 600,
        theme = opts.theme,
        docking = opts.docking,
        renderer = Renderer.new({ graphics = fakeGfx() }),
    })
end

local function press(ctx, x, y, button)
    ctx:mousemoved(x, y, 0, 0)
    ctx:mousepressed(x, y, button or 1, false, 1)
end

local function move(ctx, x, y)
    ctx:mousemoved(x, y, 0, 0)
end

local function release(ctx, x, y, button)
    ctx:mousereleased(x, y, button or 1, false, 1)
end

---------------------------------------------------------------------------
-- 1. Native Drag & Drop between widgets
---------------------------------------------------------------------------

T["dnd: arrastar e soltar entre widgets com eventos completos e supressão de click"] = function()
    local ctx = newCtx()
    local src = GUI.Button.new({ x = 20, y = 20, w = 80, h = 40, text = "Espada" })
    src:setDraggable(true, { data = { id = "sword", qty = 1 }, type = "item", label = "Espada" })

    local dst = GUI.Container.new({ x = 200, y = 20, w = 100, h = 80 })
    dst:setDropTarget("item")

    ctx:add(src)
    ctx:add(dst)
    ctx:update(0)

    local log = {}
    local clicked = false
    src:on("click", function() clicked = true end)
    src:on("dragstart", function(ev) log[#log + 1] = "start:" .. ev.data.id end)
    src:on("dragend", function(ev)
        log[#log + 1] = "end:" .. tostring(ev.accepted) .. ":" .. tostring(ev.canceled)
    end)
    dst:on("dragenter", function(ev) log[#log + 1] = "enter:" .. ev.dragType end)
    dst:on("dragover", function() log[#log + 1] = "over" end)
    dst:on("dragleave", function() log[#log + 1] = "leave" end)
    dst:on("drop", function(ev) log[#log + 1] = "drop:" .. ev.data.id end)

    press(ctx, 40, 35)
    -- Movimento abaixo do threshold (5 px) não inicia drag
    move(ctx, 42, 36)
    A.falsy(ctx.dnd:isActive())

    -- Movimento acima do threshold inicia drag
    move(ctx, 60, 40)
    A.truthy(ctx.dnd:isActive())

    -- Entra no alvo, sai e entra novamente
    move(ctx, 230, 50)
    A.eq(ctx.dnd.over, dst)
    ctx:draw() -- exercita dnd:draw(r) com preview e highlight
    move(ctx, 350, 50)
    A.eq(ctx.dnd.over, nil)
    move(ctx, 240, 55)
    A.eq(ctx.dnd.over, dst)

    release(ctx, 240, 55)
    A.falsy(ctx.dnd:isActive())
    A.falsy(clicked)
    A.eq(table.concat(log, ","), "start:sword,enter:item,over,leave,enter:item,over,drop:sword,end:true:false")
end

T["dnd: filtro de tipo de dropTarget (string, lista, função) e cancelamento com Escape"] = function()
    local ctx = newCtx()
    local src = GUI.Button.new({ x = 10, y = 10, w = 60, h = 30, text = "Gem" })
    src:setDraggable(true, { data = { rarity = "epic" }, type = "gem" })

    local onlyWeapon = GUI.Container.new({ x = 100, y = 10, w = 60, h = 60 })
    onlyWeapon:setDropTarget("weapon")

    local multiTarget = GUI.Container.new({ x = 180, y = 10, w = 60, h = 60 })
    multiTarget:setDropTarget({ "potion", "gem" })

    local fnTarget = GUI.Container.new({ x = 260, y = 10, w = 60, h = 60 })
    fnTarget:setDropTarget(function(data, dtype)
        return dtype == "gem" and data.rarity == "epic"
    end)

    ctx:add(src); ctx:add(onlyWeapon); ctx:add(multiTarget); ctx:add(fnTarget)
    ctx:update(0)

    local droppedOn = nil
    onlyWeapon:on("drop", function() droppedOn = "weapon" end)
    multiTarget:on("drop", function() droppedOn = "multi" end)
    fnTarget:on("drop", function() droppedOn = "fn" end)

    -- Tentando soltar em onlyWeapon -> rejeitado
    press(ctx, 25, 20)
    move(ctx, 130, 30)
    A.eq(ctx.dnd.over, nil)
    release(ctx, 130, 30)
    A.eq(droppedOn, nil)

    -- Arrastando sobre multiTarget mas cancelando com Escape
    local endEvent = nil
    src:on("dragend", function(ev) endEvent = ev end)
    press(ctx, 25, 20)
    move(ctx, 200, 30)
    A.eq(ctx.dnd.over, multiTarget)
    ctx:keypressed("escape")
    A.falsy(ctx.dnd:isActive())
    A.eq(droppedOn, nil)
    A.truthy(endEvent and endEvent.canceled)
    A.falsy(endEvent and endEvent.accepted)

    -- Soltando em fnTarget -> aceito
    press(ctx, 25, 20)
    move(ctx, 280, 30)
    A.eq(ctx.dnd.over, fnTarget)
    release(ctx, 280, 30)
    A.eq(droppedOn, "fn")
    A.truthy(endEvent and endEvent.accepted)
end

T["dnd: reordenação de abas em Tabs e transferência entre dois Tabs"] = function()
    local ctx = newCtx()
    local tabsA = GUI.Tabs.new({
        x = 10, y = 10, w = 300, h = 150,
        reorderable = true,
        allowTabDrop = true,
        tabs = {
            { title = "Cena" },
            { title = "Script" },
            { title = "Shader" },
        },
    })
    local tabsB = GUI.Tabs.new({
        x = 340, y = 10, w = 300, h = 150,
        reorderable = true,
        allowTabDrop = true,
        tabs = {
            { title = "Console" },
        },
    })
    ctx:add(tabsA)
    ctx:add(tabsB)
    ctx:update(0)

    local movedFrom, movedTo
    tabsA:on("tabmove", function(ev) movedFrom, movedTo = ev.from, ev.to end)

    -- Arrasta a primeira aba ("Cena") para o fim de tabsA
    local s1 = tabsA._spans[1]
    local s3 = tabsA._spans[3]
    press(ctx, 10 + s1.x + 10, 20)
    move(ctx, 10 + s3.x + s3.w, 20)
    ctx:draw()
    release(ctx, 10 + s3.x + s3.w, 20)

    A.eq(movedFrom, 1)
    A.eq(movedTo, 3)
    A.eq(tabsA.tabs[1].title, "Script")
    A.eq(tabsA.tabs[2].title, "Shader")
    A.eq(tabsA.tabs[3].title, "Cena")

    -- Agora arrasta a primeira aba de tabsA ("Script") e solta em tabsB
    ctx:update(0)
    local sa = tabsA._spans[1]
    press(ctx, 10 + sa.x + 10, 20)
    move(ctx, 360, 20)
    release(ctx, 360, 20)

    A.eq(#tabsA.tabs, 2)
    A.eq(#tabsB.tabs, 2)
    A.eq(tabsB.tabs[1].title, "Script")
    A.eq(tabsB.tabs[2].title, "Console")
end

T["dnd: reordenação de itens em List e transferência entre listas"] = function()
    local ctx = newCtx()
    local listA = GUI.List.new({
        x = 10, y = 10, w = 180, h = 160,
        reorderable = true,
        items = { " Ferro", " Ouro", " Cristal", " Diamante" },
    })
    local listB = GUI.List.new({
        x = 220, y = 10, w = 180, h = 160,
        dropTarget = "row",
        items = { " Mochila" },
    })
    listB:on("drop", function(ev)
        if ev.data and ev.source == listA then
            table.remove(listA.items, ev.sourceIndex)
            listA:setItems(listA.items)
            table.insert(listB.items, ev.dropIndex or (#listB.items + 1), ev.data)
            listB:setItems(listB.items)
        end
    end)

    ctx:add(listA)
    ctx:add(listB)
    ctx:update(0)

    -- Reordena item 1 (" Ferro") para posição 3 dentro de listA
    local rh = listA:getRowHeight()
    press(ctx, 40, 10 + math.floor(rh * 0.5))
    move(ctx, 40, 10 + math.floor(rh * 2.8))
    ctx:draw()
    release(ctx, 40, 10 + math.floor(rh * 2.8))

    A.eq(listA.items[1], " Ouro")
    A.eq(listA.items[2], " Cristal")
    A.eq(listA.items[3], " Ferro")

    -- Arrasta item 1 (" Ouro") de listA para listB
    press(ctx, 40, 10 + math.floor(rh * 0.5))
    move(ctx, 260, 10 + math.floor(rh * 1.5))
    release(ctx, 260, 10 + math.floor(rh * 1.5))

    A.eq(#listA.items, 3)
    A.eq(#listB.items, 2)
    A.eq(listB.items[2], " Ouro")
end

T["dnd: reordenação de linhas em Table"] = function()
    local ctx = newCtx()
    local tbl = GUI.Table.new({
        x = 10, y = 10, w = 300, h = 180,
        reorderable = true,
        columns = {
            { title = "Nome", key = "name" },
            { title = "Pontos", key = "score" },
        },
        rows = {
            { name = "Alice", score = 10 },
            { name = "Bruno", score = 20 },
            { name = "Carla", score = 30 },
        },
    })
    ctx:add(tbl)
    ctx:update(0)

    local hh = tbl:getHeaderHeight()
    local rh = tbl:getRowHeight()
    -- Arrasta linha 3 ("Carla") para o topo (linha 1)
    press(ctx, 50, 10 + hh + math.floor(rh * 2.5))
    move(ctx, 50, 10 + hh + 2)
    ctx:draw()
    release(ctx, 50, 10 + hh + 2)

    A.eq(tbl.rows[1].name, "Carla")
    A.eq(tbl.rows[2].name, "Alice")
    A.eq(tbl.rows[3].name, "Bruno")
end

T["dnd: reordenação de nós em Tree"] = function()
    local ctx = newCtx()
    local tree = GUI.Tree.new({
        x = 10, y = 10, w = 200, h = 180,
        nodes = {
            { text = "Root 1", children = { { text = "Child 1.1" }, { text = "Child 1.2" } } },
            { text = "Root 2" },
            { text = "Root 3" },
        },
    })
    ctx:add(tree)
    ctx:update(0)

    -- Por padrão Root 1 não está expandido, então linhas visíveis:
    -- 1: Root 1, 2: Root 2, 3: Root 3
    A.eq(tree:rowCount(), 3)

    local rh = tree:getRowHeight()
    -- Reordena Root 3 para antes de Root 1 (arrasta linha 3 para o topo da linha 1)
    press(ctx, 50, 10 + math.floor(rh * 2.5))
    move(ctx, 50, 10 + math.floor(rh * 0.1))
    ctx:draw()
    release(ctx, 50, 10 + math.floor(rh * 0.1))

    A.eq(tree.nodes[1].text, "Root 3")
    A.eq(tree.nodes[2].text, "Root 1")
    A.eq(tree.nodes[3].text, "Root 2")

    -- Expande Root 1
    tree:expand(tree.nodes[2])
    A.eq(tree:rowCount(), 5)
    -- Linhas visíveis:
    -- 1: Root 3
    -- 2: Root 1
    -- 3: Child 1.1
    -- 4: Child 1.2
    -- 5: Root 2

    -- Arrasta Child 1.2 (linha 4) para antes de Child 1.1 (linha 3, topo)
    press(ctx, 50, 10 + math.floor(rh * 3.5))
    move(ctx, 50, 10 + math.floor(rh * 2.1))
    ctx:draw()
    release(ctx, 50, 10 + math.floor(rh * 2.1))

    A.eq(tree.nodes[2].children[1].text, "Child 1.2")
    A.eq(tree.nodes[2].children[2].text, "Child 1.1")

    -- Move Root 2 (linha 5) para dentro de Root 3 (linha 1, meio da linha)
    press(ctx, 50, 10 + math.floor(rh * 4.5))
    move(ctx, 50, 10 + math.floor(rh * 0.5))
    ctx:draw()
    release(ctx, 50, 10 + math.floor(rh * 0.5))

    A.eq(#tree.nodes, 2)
    A.truthy(tree.nodes[1].expanded)
    A.eq(tree.nodes[1].children[1].text, "Root 2")

    -- Não permite soltar Root 1 em um de seus próprios descendentes
    -- Root 1 é agora linha 3, Child 1.2 é linha 4
    local child12 = tree.nodes[2].children[1]
    local childCountBefore = child12.children and #child12.children or 0
    press(ctx, 50, 10 + math.floor(rh * 2.5)) -- Root 1
    move(ctx, 50, 10 + math.floor(rh * 3.5)) -- Child 1.2 (meio)
    A.falsy(ctx.dnd.active.validTarget, "não deve aceitar drop em descendente")
    release(ctx, 50, 10 + math.floor(rh * 3.5))
    A.eq(child12.children and #child12.children or 0, childCountBefore)
end

T["dnd: reordenação em List respeita reorderable = false"] = function()
    local ctx = newCtx()
    local list = GUI.List.new({
        x = 10, y = 10, w = 150, h = 100,
        reorderable = false,
        items = { "A", "B", "C" },
    })
    ctx:add(list)
    ctx:update(0)

    local rh = list:getRowHeight()
    press(ctx, 30, 10 + math.floor(rh * 0.5))
    move(ctx, 30, 10 + math.floor(rh * 2.5))
    A.falsy(ctx.dnd:isActive(), "com reorderable=false não deve iniciar drag")
    release(ctx, 30, 10 + math.floor(rh * 2.5))

    A.eq(list.items[1], "A")
    A.eq(list.items[2], "B")
    A.eq(list.items[3], "C")
end

---------------------------------------------------------------------------
-- 2. love.filedropped & love.directorydropped integration
---------------------------------------------------------------------------

T["filedrop: love.filedropped e love.directorydropped despacham eventos no elemento sob o cursor"] = function()
    local ctx = newCtx()
    local panel = GUI.Container.new({ x = 50, y = 50, w = 200, h = 150 })
    local list = GUI.List.new({ x = 10, y = 10, w = 180, h = 130, items = {} })
    panel:add(list)
    ctx:add(panel)
    ctx:update(0)

    local droppedFiles = {}
    local droppedDirs = {}
    local panelBubbled = false

    list:on("filedrop", function(ev)
        droppedFiles[#droppedFiles + 1] = { path = ev.path, lx = ev.lx, ly = ev.ly }
    end)
    panel:on("filedrop", function() panelBubbled = true end)
    panel:on("directorydrop", function(ev)
        droppedDirs[#droppedDirs + 1] = ev.path
    end)

    -- Objeto estilo love.DroppedFile com getFilename()
    local fakeFile = {
        getFilename = function() return "C:\\Projetos\\sprite.png" end,
    }
    -- Simula posição do cursor em (100, 100) e chama love.filedropped via attach
    local fakeLove = {}
    ctx:attach({ target = fakeLove })
    fakeLove.mousemoved(100, 100, 0, 0)
    local consumed = fakeLove.filedropped(fakeFile)
    A.truthy(consumed)
    A.eq(#droppedFiles, 1)
    A.eq(droppedFiles[1].path, "C:\\Projetos\\sprite.png")
    A.eq(droppedFiles[1].lx, 40)
    A.eq(droppedFiles[1].ly, 40)
    A.truthy(panelBubbled)

    -- Simula directorydropped com coordenadas explícitas
    local dirConsumed = fakeLove.directorydropped("C:\\Projetos\\assets", 80, 80)
    A.truthy(dirConsumed)
    A.eq(#droppedDirs, 1)
    A.eq(droppedDirs[1], "C:\\Projetos\\assets")
    ctx:detach()
end

---------------------------------------------------------------------------
-- 3. Window Docking System
---------------------------------------------------------------------------

T["dock: acoplamento nas bordas (left, right, bottom, center) e redimensionamento por DockSplitter"] = function()
    local ctx = newCtx({ width = 800, height = 600, docking = true })
    local wLeft = ctx:createWindow({ title = "Inspector", dock = "left", dockRatio = 0.25 })
    local wRight = ctx:createWindow({ title = "Outliner", dock = "right", dockRatio = 0.25 })
    local wCenter = ctx:createWindow({ title = "Viewport", dock = "center" })
    ctx:update(0)

    A.truthy(wLeft:isEdgeDocked())
    A.truthy(wRight:isEdgeDocked())
    A.truthy(wCenter:isEdgeDocked())
    A.eq(wLeft.x, 0)
    A.eq(wLeft.y, 0)
    A.eq(wLeft.h, 600)
    A.truthy(wLeft.w > 180 and wLeft.w < 210)
    A.truthy(wCenter.x > wLeft.w)
    A.truthy(wRight.x > wCenter.x)

    -- Encontra o primeiro DockSplitter e arrasta para a direita (+80 px)
    local m = ctx:getWindowManager()
    local splitter = m.dockRoot.splitter
    A.truthy(splitter and splitter.isDockSplitter)
    local oldLeftW = wLeft.w
    local sx = splitter.x + 2
    press(ctx, sx, 300)
    move(ctx, sx + 80, 300)
    release(ctx, sx + 80, 300)

    A.truthy(wLeft.w > oldLeftW + 60)
end

T["dock: arrastar janela flutuante até a borda da tela acopla automaticamente"] = function()
    local ctx = newCtx({ width = 800, height = 600, docking = true })
    local win = ctx:createWindow({ title = "Tools", x = 250, y = 150, w = 240, h = 180 })
    ctx:update(0)
    A.falsy(win:isDocked())

    -- Arrasta pela barra de título até a borda esquerda (x = 8)
    press(ctx, 300, 160)
    move(ctx, 8, 300)
    local m = ctx:getWindowManager()
    A.truthy(m._dockZone and m._dockZone.side == "left")
    ctx:draw() -- exercita Dock.drawOverlay
    release(ctx, 8, 300)

    A.truthy(win:isEdgeDocked())
    A.eq(win.x, 0)
    A.eq(win.y, 0)
    A.eq(win.h, 600)
end

T["dock: agrupamento automático em abas ao arrastar sobre outra janela, troca, reordenação e tear-off"] = function()
    local ctx = newCtx({ width = 800, height = 600, docking = true })
    local winA = ctx:createWindow({ title = "Console", x = 100, y = 100, w = 320, h = 220 })
    local winB = ctx:createWindow({ title = "Logs", x = 460, y = 100, w = 300, h = 200 })
    ctx:update(0)

    -- Arrasta winB sobre a barra de título de winA (em x=200, y=110) para agrupar em abas
    press(ctx, 520, 110)
    move(ctx, 200, 110)
    local m = ctx:getWindowManager()
    A.truthy(m._dockZone and m._dockZone.side == "tab" and m._dockZone.target == winA)
    release(ctx, 200, 110)

    local node = winA:getDockNode()
    A.truthy(node ~= nil)
    A.eq(node, winB:getDockNode())
    A.eq(#node.windows, 2)
    A.eq(node:getActiveWindow(), winB)
    A.truthy(winB.visible)
    A.falsy(winA.visible)
    ctx:draw() -- desenha as abas no Titlebar

    -- Clica na primeira aba ("Console") para ativar winA
    local spans = winB.titlebar:_tabSpans()
    A.truthy(spans and #spans == 2)
    local tab1Center = winB.x + winB.titlebar.x + spans[1].x + math.floor(spans[1].w * 0.4)
    local tabY = winB.y + winB.titlebar.y + 10
    press(ctx, tab1Center, tabY)
    release(ctx, tab1Center, tabY)

    A.eq(node:getActiveWindow(), winA)
    A.truthy(winA.visible)
    A.falsy(winB.visible)

    -- Reordena a aba 1 para a posição 2 arrastando horizontalmente na barra de abas
    local spans2 = winA.titlebar:_tabSpans()
    local tab2Center = winA.x + winA.titlebar.x + spans2[2].x + math.floor(spans2[2].w * 0.6)
    press(ctx, tab1Center, tabY)
    move(ctx, tab2Center, tabY)
    release(ctx, tab2Center, tabY)
    A.eq(node.windows[1], winB)
    A.eq(node.windows[2], winA)

    -- Destaca (tear-off / undock) winA puxando a aba verticalmente para fora (> 14 px)
    local spans3 = winA.titlebar:_tabSpans()
    local curTabX = winA.x + winA.titlebar.x + spans3[2].x + 20
    press(ctx, curTabX, tabY)
    move(ctx, 420, tabY + 80)
    release(ctx, 420, tabY + 80)

    A.falsy(winA:isDocked())
    A.falsy(winB:isDocked()) -- grupo flutuante com 1 única janela restante se dissolve em janela normal
    A.truthy(winA.visible)
    A.truthy(winB.visible)
end

T["dock: fechar janela acoplada colapsa o nó e remove o splitter"] = function()
    local ctx = newCtx({ width = 800, height = 600, docking = true })
    local w1 = ctx:createWindow({ title = "Left", dock = "left" })
    local w2 = ctx:createWindow({ title = "Center", dock = "center" })
    ctx:update(0)

    local m = ctx:getWindowManager()
    A.eq(m.dockRoot.kind, "split")
    w1:close()
    ctx:update(0)

    A.eq(m.dockRoot.kind, "tabs")
    A.eq(m.dockRoot:getActiveWindow(), w2)
    A.eq(w2.x, 0)
    A.eq(w2.w, 800)
end

return T
