---@diagnostic disable
-- Scrollbar, List, ListView, Tree, Table, Menu, Dropdown and Tabs.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}
local newCtx, counter, click = H.newCtx, H.counter, H.click

local function range(n, prefix)
    local items = {}
    for i = 1, n do items[i] = (prefix or "Item ") .. i end
    return items
end

-- Runs fn with the modifier keys `down` (a set of names) simulated.
local function withKeys(down, fn)
    local old = GUI.RowView.isDown
    GUI.RowView.isDown = function(...)
        for _, k in ipairs({ ... }) do if down[k] then return true end end
        return false
    end
    local ok, err = pcall(fn)
    GUI.RowView.isDown = old
    if not ok then error(err, 0) end
end

local function key(ctx, k) ctx:keypressed(k, k, false) end

-- Scrollbar -----------------------------------------------------------------

T["scrollbar: valor limitado ao intervalo e polegar proporcional"] = function()
    local sb = GUI.Scrollbar.new({ w = 14, h = 100, total = 400, page = 100, buttons = false })
    A.eq(sb:getMax(), 300)
    A.truthy(sb:isScrollable())
    sb:setValue(1000)
    A.eq(sb.value, 300)
    sb:setValue(-5)
    A.eq(sb.value, 0)
    local _, len = sb:_thumb()
    A.eq(len, 25)
    sb:setRange(50, 100)
    A.falsy(sb:isScrollable())
    A.eq(sb.value, 0)
end

T["scrollbar: arraste do polegar com captura e clique no trilho"] = function()
    local ctx = newCtx()
    local sb = ctx:add(GUI.Scrollbar.new({ x = 0, y = 0, w = 14, h = 100, total = 400, page = 100, buttons = false }))
    local c = counter(sb, "change")
    ctx:mousemoved(5, 5, 0, 0)
    ctx:mousepressed(5, 5, 1, false, 1)
    A.eq(ctx.input.captured, sb)
    ctx:mousemoved(5, 55, 0, 50)
    A.eq(sb.value, 200)
    ctx:mousemoved(500, 500, 0, 0) -- capture: keeps working outside the bounds
    A.eq(sb.value, 300)
    ctx:mousereleased(500, 500, 1, false, 1)
    A.eq(ctx.input.captured, nil)
    A.truthy(c.n >= 2)

    sb:setValue(0, true)
    click(ctx, 5, 80) -- below the thumb: one page (page - step)
    A.eq(sb.value, 80)
end

T["scrollbar: botões de seta rolam um passo, repetem ao segurar e podem ser desativados"] = function()
    local ctx = newCtx()
    local sb = ctx:add(GUI.Scrollbar.new({ x = 0, y = 0, w = 14, h = 100, total = 400, page = 100 }))
    A.eq(sb:_buttonSize(), 14)
    local tp, tl = sb:_thumb()
    A.eq(tp, 14)
    A.eq(tl, 18) -- 72 px track * 100/400
    ctx:mousemoved(5, 90, 0, 0)
    ctx:mousepressed(5, 90, 1, false, 1) -- end button
    A.eq(sb.value, 20)
    A.eq(ctx.input.captured, sb)
    ctx:update(0.5) -- goes past the initial delay: repeats
    A.truthy(sb.value > 20)
    ctx:mousereleased(5, 90, 1, false, 1)
    local v = sb.value
    ctx:update(1)
    A.eq(sb.value, v)
    A.eq(ctx.input.captured, nil)
    ctx:mousepressed(5, 5, 1, false, 1) -- start button
    ctx:mousereleased(5, 5, 1, false, 1)
    A.eq(sb.value, v - 20)

    sb:setValue(0, true)
    sb.buttons = false
    A.eq(sb:_buttonSize(), 0)
    click(ctx, 5, 5) -- without buttons, the top is the track/thumb
    A.eq(sb.value, 0)
end

-- List ----------------------------------------------------------------------

T["list: só as linhas visíveis são desenhadas (virtualização)"] = function()
    local ctx, g = newCtx()
    local list = ctx:add(GUI.List.new({ x = 10, y = 10, w = 200, h = 100, items = range(1000) }))
    ctx:update(0)
    A.truthy(list.scrollbar.visible)
    ctx:draw()
    local n = H.countCalls(g, "printf")
    A.truthy(n >= 7 and n <= 9, "desenhou " .. n .. " linhas de texto")

    list:setScroll(14 * 500) -- scrolls to the middle
    for i = #g.calls, 1, -1 do g.calls[i] = nil end
    ctx:draw()
    A.truthy(H.countCalls(g, "printf") <= 9)
    local seen = false
    for _, c in ipairs(g.calls) do if c[1] == "printf" and c[2] == "Item 501" then seen = true end end
    A.truthy(seen, "Item 501 deveria estar visível")
end

T["list: roda do mouse rola; sem excedente não rola"] = function()
    local ctx = newCtx()
    local list = ctx:add(GUI.List.new({ x = 10, y = 10, w = 200, h = 100, items = range(50) }))
    ctx:update(0)
    ctx:mousemoved(50, 50, 0, 0)
    ctx:wheelmoved(0, -1)
    A.eq(list.scroll, 14 * 3)
    ctx:wheelmoved(0, 1000)
    A.eq(list.scroll, 0)
    ctx:wheelmoved(0, -100000)
    A.eq(list.scroll, 50 * 14 - 100)

    local small = ctx:add(GUI.List.new({ x = 250, y = 10, w = 100, h = 100, items = range(3) }))
    ctx:update(0)
    A.falsy(small.scrollbar.visible)
    ctx:mousemoved(260, 20, 0, 0)
    ctx:wheelmoved(0, -1)
    A.eq(small.scroll, 0)
end

T["list: clique seleciona, dispara change; duplo clique ativa"] = function()
    local ctx = newCtx()
    local list = ctx:add(GUI.List.new({ x = 10, y = 10, w = 200, h = 100, items = range(5) }))
    ctx:update(0)
    local ch, act = counter(list, "change"), counter(list, "activate")
    click(ctx, 50, 10 + 14 * 2 + 5)
    A.eq(list:getSelectedIndex(), 3)
    A.eq(list:getSelectedItem(), "Item 3")
    A.eq(ch.n, 1)
    A.eq(ch.last.index, 3)
    A.truthy(list:isFocused())
    click(ctx, 50, 10 + 14 * 2 + 5) -- same row: no new change
    A.eq(ch.n, 1)
    click(ctx, 50, 10 + 14 * 2 + 5, 2)
    A.eq(act.n, 1)
    A.eq(act.last.index, 3)
    click(ctx, 50, 10 + 14 * 4 + 5)
    A.eq(list:getSelectedIndex(), 5)
    A.falsy(list:isSelected(3))
end

T["list: teclado navega, pula desativados e mantém a seleção visível"] = function()
    local ctx = newCtx()
    local items = range(40)
    items[3] = { text = "bloqueado", enabled = false }
    local list = ctx:add(GUI.List.new({ x = 10, y = 10, w = 200, h = 100, items = items }))
    ctx:update(0)
    list:focus()
    key(ctx, "down"); A.eq(list:getSelectedIndex(), 1)
    key(ctx, "down"); A.eq(list:getSelectedIndex(), 2)
    key(ctx, "down"); A.eq(list:getSelectedIndex(), 4, "pulou o item desativado")
    key(ctx, "up"); A.eq(list:getSelectedIndex(), 2)
    key(ctx, "end"); A.eq(list:getSelectedIndex(), 40)
    A.eq(list.scroll, 40 * 14 - 100, "rolou até o fim")
    key(ctx, "home"); A.eq(list:getSelectedIndex(), 1)
    A.eq(list.scroll, 0)
    key(ctx, "pagedown")
    A.truthy(list:getSelectedIndex() > 4)
    local act = counter(list, "activate")
    key(ctx, "return")
    A.eq(act.n, 1)
    click(ctx, 50, 10 + 14 * 2 + 5) -- clicking the disabled one does not select
    A.truthy(list:getSelectedIndex() ~= 3)
end

T["list: seleção múltipla com Ctrl, Shift e Ctrl+A"] = function()
    local ctx = newCtx()
    local list = ctx:add(GUI.List.new({ x = 10, y = 10, w = 200, h = 100, items = range(6), multiple = true }))
    ctx:update(0)
    local function row(i) return 10 + 14 * (i - 1) + 5 end
    click(ctx, 50, row(2))
    withKeys({ lctrl = true }, function() click(ctx, 50, row(4)) end)
    A.eq(table.concat(list:getSelectedIndices(), ","), "2,4")
    withKeys({ lctrl = true }, function() click(ctx, 50, row(2)) end)
    A.eq(table.concat(list:getSelectedIndices(), ","), "4")
    click(ctx, 50, row(1))
    withKeys({ lshift = true }, function() click(ctx, 50, row(3)) end)
    A.eq(table.concat(list:getSelectedIndices(), ","), "1,2,3")
    list:focus()
    withKeys({ lctrl = true }, function() key(ctx, "a") end)
    A.eq(#list:getSelectedIndices(), 6)
    list:clearSelection()
    A.eq(#list:getSelectedIndices(), 0)
end

T["list: setItems/removeItem descartam seleção inválida"] = function()
    local ctx = newCtx()
    local list = ctx:add(GUI.List.new({ x = 0, y = 0, w = 200, h = 100, items = range(5) }))
    ctx:update(0)
    list:select(5)
    local ch = counter(list, "change")
    list:removeItem(5)
    A.eq(list:getSelectedIndex(), nil)
    A.eq(ch.n, 1)
    list:select(2)
    list:setItems({ "a" })
    A.eq(list:getSelectedIndex(), nil)
    A.eq(list:rowCount(), 1)
end

T["list: desativada ignora mouse e teclado"] = function()
    local ctx = newCtx()
    local list = ctx:add(GUI.List.new({ x = 0, y = 0, w = 200, h = 100, items = range(5) }))
    ctx:update(0)
    list:setEnabled(false)
    click(ctx, 50, 20)
    list:focus()
    key(ctx, "down")
    A.eq(list:getSelectedIndex(), nil)
end

T["list: clique no ícone dispara callbacks e evento iconclick"] = function()
    local ctx = newCtx()
    local clickedItem, clickedList, clickedEvent = nil, nil, nil
    local items = {
        {
            text = "Doc",
            icon = "folder",
            onIconClick = function(item, i, list, ev)
                clickedItem = { item = item, index = i }
            end,
        },
        { text = "Sem icone" },
        { text = "Foto", icon = "picture" },
    }
    local list = ctx:add(GUI.List.new({
        x = 0, y = 0, w = 200, h = 100,
        items = items,
        onIconClick = function(self, item, i, ev)
            clickedList = { item = item, index = i }
        end,
    }))
    list:on("iconclick", function(ev)
        clickedEvent = ev
    end)
    ctx:update(0)

    -- Item 1 tem ícone "folder"
    local ix, iy, iw, ih = list:getItemIconBounds(1)
    A.truthy(ix ~= nil and iw > 0)
    A.truthy(list:isIconHit(1, ix + 2, iy + 2))
    A.falsy(list:isIconHit(1, ix + iw + 20, iy + 2))

    -- Clica exatamente no ícone do item 1
    click(ctx, ix + 4, iy + 4)
    A.truthy(clickedItem ~= nil and clickedItem.index == 1)
    A.truthy(clickedList ~= nil and clickedList.index == 1)
    A.truthy(clickedEvent ~= nil and clickedEvent.index == 1 and clickedEvent.icon == "folder")
    A.eq(list:getSelectedIndex(), nil, "clique no ícone tratado não deve selecionar o item por padrão")

    -- Clica no texto do item 1 (fora do ícone): deve selecionar
    click(ctx, ix + iw + 30, iy + 4)
    A.eq(list:getSelectedIndex(), 1, "clique no texto seleciona a linha")

    -- Clica no ícone do item 3 (que só tem handler na lista e no evento)
    local ix3, iy3 = list:getItemIconBounds(3)
    click(ctx, ix3 + 4, iy3 + 4)
    A.truthy(clickedList ~= nil and clickedList.index == 3)
    A.truthy(clickedEvent ~= nil and clickedEvent.index == 3 and clickedEvent.icon == "picture")
    -- A seleção não mudou para 3 porque o ícone foi tratado
    A.eq(list:getSelectedIndex(), 1)

    -- Teste selectOnIconClick = true
    list.selectOnIconClick = true
    click(ctx, ix3 + 4, iy3 + 4)
    A.eq(list:getSelectedIndex(), 3, "com selectOnIconClick=true, a linha também é selecionada")
end

-- ListView ------------------------------------------------------------------

T["listview: rola widgets arbitrários e o hit-test acompanha"] = function()
    local ctx = newCtx()
    local lv = ctx:add(GUI.ListView.new({ x = 0, y = 0, w = 200, h = 100 }))
    local buttons = {}
    for i = 1, 10 do
        buttons[i] = lv:addItem(GUI.Button.new({ text = "B" .. i, h = 30 }))
    end
    ctx:update(0)
    A.truthy(lv.scrollbar.visible)
    A.eq(lv:getContentHeight(), 10 * 30 + 9 * 4)
    A.eq(buttons[1].y, 0)
    local c = counter(buttons[5], "action")
    ctx:mousemoved(50, 50, 0, 0)
    ctx:wheelmoved(0, -1)
    A.eq(lv.scroll, 40)
    ctx:update(0)
    A.eq(lv.content.y, -40)
    -- B5 occupies y = 136..166 in the content -> screen 96..126, but the view ends at 100
    click(ctx, 20, 98)
    A.eq(c.n, 1)
    lv:scrollIntoView(buttons[10])
    A.eq(lv.scroll, lv:getContentHeight() - 100)
    ctx:wheelmoved(0, 1000)
    A.eq(lv.scroll, 0)
end

T["listview: conteúdo que cabe não mostra barra nem rola"] = function()
    local ctx = newCtx()
    local lv = ctx:add(GUI.ListView.new({ x = 0, y = 0, w = 200, h = 100 }))
    lv:addItem(GUI.Button.new({ text = "um", h = 30 }))
    ctx:update(0)
    A.falsy(lv.scrollbar.visible)
    ctx:mousemoved(20, 10, 0, 0)
    ctx:wheelmoved(0, -1)
    A.eq(lv.scroll, 0)
    A.eq(lv.content.w, 200)
end

-- Tree ----------------------------------------------------------------------

local function sampleTree()
    local B, C = { text = "B" }, { text = "C" }
    local Aa = { text = "A", children = { B, C } }
    local D = { text = "D" }
    return { Aa, D }, Aa, B, C, D
end

T["tree: expandir/recolher pela seta e pelo teclado"] = function()
    local ctx = newCtx()
    local nodes, Aa, B, _, D = sampleTree()
    local tree = ctx:add(GUI.Tree.new({ x = 0, y = 0, w = 200, h = 100, nodes = nodes }))
    ctx:update(0)
    A.eq(tree:rowCount(), 2)
    local tg = counter(tree, "toggle")
    click(ctx, 10, 7) -- arrow of node A
    A.eq(tree:rowCount(), 4)
    A.truthy(Aa.expanded)
    A.eq(tg.n, 1)
    A.eq(tg.last.node, Aa)
    A.eq(tree:getSelectedIndex(), nil, "clicar na seta não seleciona")

    click(ctx, 100, 7) -- text of A: selects
    A.eq(tree:getSelectedNode(), Aa)
    key(ctx, "right") -- already expanded: goes down to the first child
    A.eq(tree:getSelectedNode(), B)
    key(ctx, "left") -- child: goes up to the parent
    A.eq(tree:getSelectedNode(), Aa)
    key(ctx, "left") -- recolhe
    A.falsy(Aa.expanded)
    A.eq(tree:rowCount(), 2)
    key(ctx, "right") -- expande
    A.truthy(Aa.expanded)
    key(ctx, "down"); key(ctx, "down"); key(ctx, "down")
    A.eq(tree:getSelectedNode(), D)
end

T["tree: seleção sobrevive a expandir; recolher o ancestral a move para ele"] = function()
    local ctx = newCtx()
    local nodes, Aa, B, _, D = sampleTree()
    local tree = ctx:add(GUI.Tree.new({ x = 0, y = 0, w = 200, h = 100, nodes = nodes }))
    ctx:update(0)
    tree:select(2) -- D
    A.eq(tree:getSelectedNode(), D)
    tree:expand(Aa)
    A.eq(tree:getSelectedNode(), D)
    A.eq(tree:getSelectedIndex(), 4)
    tree:selectNode(B)
    local ch = counter(tree, "change")
    tree:collapse(Aa)
    A.eq(tree:getSelectedNode(), Aa)
    A.eq(ch.n, 1, "um único change, já com a seleção movida")
    A.eq(ch.last.index, 1)
    tree:selectNode(B) -- expands ancestors to reveal
    A.truthy(Aa.expanded)
    A.eq(tree:getSelectedNode(), B)
    tree:collapseAll()
    A.eq(tree:rowCount(), 2)
    tree:expandAll()
    A.eq(tree:rowCount(), 4)
end

T["tree: desenha só as linhas visíveis"] = function()
    local ctx, g = newCtx()
    local nodes = {}
    for i = 1, 500 do nodes[i] = { text = "N" .. i, children = { { text = "f" .. i } } } end
    local tree = ctx:add(GUI.Tree.new({ x = 0, y = 0, w = 200, h = 100, nodes = nodes }))
    ctx:update(0)
    ctx:draw()
    A.truthy(H.countCalls(g, "printf") <= 20)
    A.truthy(tree.scrollbar.visible)
end

T["tree: clique no ícone do nó dispara callbacks e evento iconclick"] = function()
    local ctx = newCtx()
    local nodeClicked, treeClicked, eventClicked = nil, nil, nil
    local nodeA = {
        text = "Pasta",
        icon = "folder",
        onIconClick = function(n, i, t, ev)
            nodeClicked = n
        end,
    }
    local nodeB = { text = "Arquivo", icon = "file" }
    local tree = ctx:add(GUI.Tree.new({
        x = 0, y = 0, w = 200, h = 100,
        nodes = { nodeA, nodeB },
        onIconClick = function(self, n, i, ev)
            treeClicked = n
        end,
    }))
    tree:on("iconclick", function(ev)
        eventClicked = ev
    end)
    ctx:update(0)

    local ix, iy, iw, ih = tree:getNodeIconBounds(1)
    A.truthy(ix ~= nil and iw > 0)
    A.truthy(tree:isIconHit(1, ix + 2, iy + 2))

    -- Clica no ícone do nó A
    click(ctx, ix + 4, iy + 4)
    A.eq(nodeClicked, nodeA)
    A.eq(treeClicked, nodeA)
    A.truthy(eventClicked ~= nil and eventClicked.icon == "folder")
    A.eq(tree:getSelectedIndex(), nil, "clique no ícone não seleciona por padrão")

    -- Clica no texto do nó A: deve selecionar
    click(ctx, ix + iw + 30, iy + 4)
    A.eq(tree:getSelectedNode(), nodeA)
end

T["tree: moveNode e moveRow programáticos reordenam e disparam eventos"] = function()
    local ctx = newCtx()
    local child1 = { text = "C1" }
    local child2 = { text = "C2" }
    local parent1 = { text = "P1", expanded = true, children = { child1, child2 } }
    local parent2 = { text = "P2" }
    local tree = ctx:add(GUI.Tree.new({
        x = 0, y = 0, w = 200, h = 100,
        nodes = { parent1, parent2 },
    }))
    ctx:update(0)

    local nodeMoveEv, rowMoveEv = nil, nil
    tree:on("nodemove", function(ev) nodeMoveEv = ev end)
    tree:on("rowmove", function(ev) rowMoveEv = ev end)

    -- Move child2 para o início dos filhos de parent1
    local ok = tree:moveNode(child2, parent1, 1)
    A.truthy(ok)
    A.eq(parent1.children[1], child2)
    A.eq(parent1.children[2], child1)
    A.truthy(nodeMoveEv ~= nil and nodeMoveEv.node == child2)
    A.truthy(rowMoveEv ~= nil and rowMoveEv.node == child2)

    -- Move child1 para dentro de parent2
    ok = tree:moveNode(child1, parent2, 1)
    A.truthy(ok)
    A.truthy(parent2.expanded)
    A.eq(parent2.children[1], child1)
    A.eq(#parent1.children, 1)

    -- moveRow
    -- Visible rows agora:
    -- 1: P1
    -- 2: C2
    -- 3: P2
    -- 4: C1
    A.eq(tree:rowCount(), 4)
    ok = tree:moveRow(1, 3) -- P1 vai após P2
    A.truthy(ok)
    A.eq(tree.nodes[1], parent2)
    A.eq(tree.nodes[2], parent1)
end

-- Table ---------------------------------------------------------------------

local function sampleTable()
    return {
        columns = {
            { title = "Nome", key = "name", width = 100, sortable = true },
            { title = "Idade", key = "age", sortable = true },
        },
        rows = {
            { name = "Carla", age = 30 },
            { name = "Ana", age = 41 },
            { name = "Bruno", age = 25 },
        },
    }
end

T["table: larguras fixas e flexíveis"] = function()
    local ctx = newCtx()
    local p = sampleTable()
    p.x, p.y, p.w, p.h = 0, 0, 300, 120
    local tbl = ctx:add(GUI.Table.new(p))
    ctx:update(0)
    local w = tbl:getColumnWidths()
    A.eq(w[1], 100)
    A.eq(w[2], 200)
    A.eq(tbl:headerHeight(), 18)
end

T["table: clicar no cabeçalho ordena; seleção acompanha a linha"] = function()
    local ctx = newCtx()
    local p = sampleTable()
    p.x, p.y, p.w, p.h = 0, 0, 300, 120
    local tbl = ctx:add(GUI.Table.new(p))
    ctx:update(0)
    local sorts = counter(tbl, "sort")
    click(ctx, 10, 40) -- header 18 + row 2 (32..46): Ana
    A.eq(tbl:getSelectedRow().name, "Ana")
    click(ctx, 10, 5) -- sorts by "Nome" asc
    A.eq(sorts.n, 1)
    A.eq(tbl:getRow(1).name, "Ana")
    A.eq(tbl:getRow(2).name, "Bruno")
    A.eq(tbl:getRow(3).name, "Carla")
    A.eq(tbl:getSelectedRow().name, "Ana", "a seleção segue a linha")
    A.eq(tbl:getSelectedIndex(), 1)
    click(ctx, 10, 5) -- desc
    A.eq(tbl:getRow(1).name, "Carla")
    A.truthy(sorts.last.desc)
    A.eq(tbl:getSelectedIndex(), 3)
    click(ctx, 150, 5) -- Idade asc
    A.eq(tbl:getRow(1).age, 25)
    A.eq(p.rows[1].name, "Carla", "rows originais não são reordenadas")
end

T["table: ordenação numérica e estável; coluna sem sortable ignora o clique"] = function()
    local ctx = newCtx()
    local tbl = ctx:add(GUI.Table.new({ x = 0, y = 0, w = 300, h = 120,
        columns = { { title = "n", key = "n", width = 100 }, { title = "k", key = "k", sortable = true } },
        rows = { { n = 1, k = 10 }, { n = 2, k = 9 }, { n = 3, k = 10 }, { n = 4, k = 100 } } }))
    ctx:update(0)
    click(ctx, 10, 5)
    A.eq(tbl.sortColumn, nil)
    click(ctx, 150, 5)
    local order = {}
    for i = 1, 4 do order[i] = tbl:getRow(i).n end
    A.eq(table.concat(order, ","), "2,1,3,4")
end

T["table: addRow/removeRow e desenho com cabeçalho"] = function()
    local ctx, g = newCtx()
    local p = sampleTable()
    p.x, p.y, p.w, p.h = 0, 0, 300, 120
    local tbl = ctx:add(GUI.Table.new(p))
    ctx:update(0)
    tbl:addRow({ name = "Davi", age = 19 })
    A.eq(tbl:rowCount(), 4)
    tbl:removeRow(1)
    A.eq(tbl:rowCount(), 3)
    ctx:draw()
    local titles = 0
    for _, c in ipairs(g.calls) do if c[1] == "printf" and c[2] == "Nome" then titles = titles + 1 end end
    A.eq(titles, 1)
end

T["table: redimensionar coluna arrastando a divisória"] = function()
    local ctx = newCtx()
    local p = sampleTable()
    p.x, p.y, p.w, p.h = 0, 0, 300, 120
    local tbl = ctx:add(GUI.Table.new(p))
    ctx:update(0)

    local resizedEvent
    tbl:on("columnresize", function(ev) resizedEvent = ev end)

    A.truthy(tbl:isResizableColumns())
    A.eq(tbl:_dividerAt(100), 1)
    A.eq(tbl:_dividerAt(99), 1)
    A.eq(tbl:_dividerAt(102), 1)
    A.falsy(tbl:_dividerAt(50), "longe da divisória não é divisor")

    ctx:mousemoved(100, 10, 0, 0)
    ctx:mousepressed(100, 10, 1, false, 1)
    A.truthy(tbl._resizingCol == 1)
    ctx:mousemoved(140, 10, 40, 0)
    A.eq(tbl.columns[1].width, 140)
    A.truthy(resizedEvent)
    A.eq(resizedEvent.width, 140)
    A.eq(resizedEvent.index, 1)

    ctx:mousereleased(140, 10, 1, false, 1)
    A.falsy(tbl._resizingCol)

    local reorderCalled = 0
    local origReorder = tbl._reorder
    tbl._reorder = function(self) reorderCalled = reorderCalled + 1; return origReorder(self) end
    ctx:mousemoved(140, 10, 0, 0)
    ctx:mousepressed(140, 10, 1, false, 1)
    ctx:mousemoved(160, 10, 20, 0)
    A.eq(tbl.columns[1].width, 160)
    A.eq(reorderCalled, 0, "redimensionar coluna nao deve reordenar as linhas")
    ctx:mousereleased(160, 10, 1, false, 1)

    click(ctx, 50, 10)
    A.eq(tbl.sortColumn, tbl.columns[1], "clicar no miolo do cabeçalho ordena")

    tbl:setResizableColumns(false)
    A.falsy(tbl:isResizableColumns())
    A.falsy(tbl:_dividerAt(140))
end

-- Menu ----------------------------------------------------------------------

local function menuItems(log)
    return {
        { text = "A", action = function() log[#log + 1] = "A" end },
        { separator = true },
        { text = "B", shortcut = "Ctrl+B", action = function() log[#log + 1] = "B" end },
        { text = "C", enabled = false, action = function() log[#log + 1] = "C" end },
    }
end

T["menu: abre com captura e foco; escolher item executa e devolve tudo"] = function()
    local ctx = newCtx()
    local field = ctx:add(GUI.Button.new({ x = 300, y = 200, w = 60, h = 20 }))
    field:focus()
    local log = {}
    local menu = GUI.Menu.show(ctx, menuItems(log), 10, 10)
    local sel, closed = counter(menu, "select"), counter(menu, "close")
    A.truthy(menu.isOpen)
    A.eq(ctx.input.captured, menu)
    A.eq(ctx.focus.focused, menu)
    A.eq(menu.parent, ctx.root)
    A.eq(menu.h, 16 + 7 + 16 + 16 + 2) -- items + separator + border
    click(ctx, 15, 10 + 1 + 16 + 7 + 8) -- item B
    A.eq(log[1], "B")
    A.eq(#log, 1)
    A.eq(sel.n, 1)
    A.eq(sel.last.index, 3)
    A.eq(closed.n, 1)
    A.falsy(menu.isOpen)
    A.eq(menu.parent, nil)
    A.eq(ctx.input.captured, nil)
    A.eq(ctx.focus.focused, field, "foco devolvido")
end

T["menu: separador e item desativado não são escolhidos"] = function()
    local ctx = newCtx()
    local log = {}
    local menu = GUI.Menu.show(ctx, menuItems(log), 10, 10)
    click(ctx, 15, 10 + 1 + 16 + 3) -- separador
    click(ctx, 15, 10 + 1 + 16 + 7 + 16 + 8) -- C (desativado)
    A.eq(#log, 0)
    A.truthy(menu.isOpen)
    menu:close()
end

T["menu: clicar fora fecha e engole o clique"] = function()
    local ctx = newCtx()
    local btn = ctx:add(GUI.Button.new({ x = 300, y = 200, w = 60, h = 20 }))
    local c = counter(btn, "action")
    local menu = GUI.Menu.show(ctx, menuItems({}), 10, 10)
    click(ctx, 310, 210)
    A.falsy(menu.isOpen)
    A.eq(c.n, 0, "o botão sob o clique não reage")
    A.eq(ctx.input.captured, nil)
    click(ctx, 310, 210)
    A.eq(c.n, 1)
end

T["menu: teclado navega, pula separadores/desativados, Enter escolhe, Esc fecha"] = function()
    local ctx = newCtx()
    local log = {}
    local menu = GUI.Menu.show(ctx, menuItems(log), 10, 10)
    key(ctx, "down"); A.eq(menu.highlight, 1)
    key(ctx, "down"); A.eq(menu.highlight, 3, "pulou o separador")
    key(ctx, "down"); A.eq(menu.highlight, 1, "pulou o desativado e deu a volta")
    key(ctx, "up"); A.eq(menu.highlight, 3)
    key(ctx, "return")
    A.eq(log[1], "B")
    A.falsy(menu.isOpen)
    menu = GUI.Menu.show(ctx, menuItems(log), 10, 10)
    key(ctx, "escape")
    A.falsy(menu.isOpen)
    A.eq(#log, 1)
    A.eq(ctx.input.captured, nil)
end

T["menu: submenu abre ao passar o mouse e fecha junto com o pai"] = function()
    local ctx = newCtx()
    local log = {}
    local menu = GUI.Menu.show(ctx, {
        { text = "Um" },
        { text = "Sub", items = { { text = "S1", action = function() log[#log + 1] = "S1" end }, { text = "S2" } } },
    }, 10, 10)
    A.eq(menu.submenu, nil)
    ctx:mousemoved(20, 10 + 1 + 16 + 8, 0, 0) -- item "Sub"
    A.truthy(menu.submenu)
    local sub = menu.submenu
    A.eq(sub.parent, menu)
    local sx, sy = sub:getGlobalPosition()
    A.truthy(sx >= menu.x + menu.w - 4)
    ctx:mousemoved(20, 15, 0, 0) -- back to item "Um": the submenu closes
    A.eq(menu.submenu, nil)
    ctx:mousemoved(20, 10 + 1 + 16 + 8, 0, 0)
    sub = menu.submenu
    sx, sy = sub:getGlobalPosition()
    click(ctx, sx + 10, sy + 1 + 8) -- S1
    A.eq(log[1], "S1")
    A.falsy(menu.isOpen)
    A.eq(menu.submenu, nil)
end

T["menu: submenu por teclado (direita/esquerda)"] = function()
    local ctx = newCtx()
    local log = {}
    local menu = GUI.Menu.show(ctx, {
        { text = "Sub", items = { { text = "S1", action = function() log[#log + 1] = "S1" end } } },
    }, 10, 10)
    key(ctx, "down")
    key(ctx, "right")
    A.truthy(menu.submenu)
    A.eq(menu.submenu.highlight, 1)
    key(ctx, "left")
    A.eq(menu.submenu, nil)
    key(ctx, "right")
    key(ctx, "return")
    A.eq(log[1], "S1")
    A.falsy(menu.isOpen)
end

T["menu: fica dentro da tela e rola quando passa de maxHeight"] = function()
    local ctx = newCtx({ width = 200, height = 100 })
    local menu = GUI.Menu.show(ctx, { { text = "larga demais" }, { text = "b" } }, 190, 90)
    A.truthy(menu.x + menu.w <= 200)
    A.truthy(menu.y + menu.h <= 100, ("y=%s h=%s"):format(menu.y, menu.h))
    menu:close()

    local big = GUI.Menu.show(ctx, range(50), 0, 0, { maxHeight = 80 })
    A.eq(big.h, 80)
    ctx:mousemoved(10, 10, 0, 0)
    ctx:wheelmoved(0, -1)
    A.truthy(big.scroll > 0)
    key(ctx, "end")
    A.eq(big.highlight, 50)
    A.eq(big.scroll, big._contentH - big:_innerHeight())
    big:close()
end

T["menu: destruir aberto não deixa captura ou foco presos"] = function()
    local ctx = newCtx()
    local menu = GUI.Menu.show(ctx, menuItems({}), 10, 10)
    menu:destroy()
    A.eq(ctx.input.captured, nil)
    A.eq(ctx.focus.focused, nil)
    ctx:mousemoved(5, 5, 0, 0) -- does not blow up
end

-- Dropdown ------------------------------------------------------------------

T["dropdown: clique abre o menu, escolher muda o valor e devolve o foco"] = function()
    local ctx = newCtx()
    local dd = ctx:add(GUI.Dropdown.new({ x = 10, y = 10, w = 100, h = 24,
        options = { "Um", { text = "Dois", value = 2 }, "Três" } }))
    ctx:update(0)
    local ch = counter(dd, "change")
    click(ctx, 20, 20)
    A.truthy(dd:isOpen())
    A.eq(dd.menu.y, 34)
    A.eq(dd.menu.w, 100)
    A.eq(ctx.focus.focused, dd.menu)
    click(ctx, 20, 34 + 1 + 16 + 8) -- "Dois"
    A.falsy(dd:isOpen())
    A.eq(dd:getSelected(), 2)
    A.eq(dd:getValue(), 2)
    A.eq(ch.n, 1)
    A.eq(ch.last.index, 2)
    A.eq(ctx.focus.focused, dd)
    A.eq(ctx.input.captured, nil)
    -- reopening with the keyboard highlights the current option; Esc does not change it
    key(ctx, "return")
    A.truthy(dd:isOpen())
    A.eq(dd.menu.highlight, 2)
    key(ctx, "escape")
    A.falsy(dd:isOpen())
    A.eq(dd:getSelected(), 2)
    A.eq(ch.n, 1)
end

T["dropdown: setas trocam a opção sem abrir; desativado não abre"] = function()
    local ctx = newCtx()
    local dd = ctx:add(GUI.Dropdown.new({ x = 10, y = 10, w = 100, h = 24,
        options = { "Um", { text = "X", enabled = false }, "Três" } }))
    ctx:update(0)
    dd:focus()
    key(ctx, "down"); A.eq(dd:getSelected(), 1)
    key(ctx, "down"); A.eq(dd:getSelected(), 3, "pulou a desativada")
    key(ctx, "down"); A.eq(dd:getSelected(), 3)
    key(ctx, "up"); A.eq(dd:getSelected(), 1)
    A.falsy(dd:isOpen())
    dd:setEnabled(false)
    click(ctx, 20, 20)
    A.falsy(dd:isOpen())
    A.falsy(dd:setSelected(2), "opção desativada não é selecionável")
end

T["dropdown: destruir com o menu aberto limpa tudo"] = function()
    local ctx = newCtx()
    local dd = ctx:add(GUI.Dropdown.new({ x = 10, y = 10, w = 100, h = 24, options = { "a", "b" } }))
    ctx:update(0)
    click(ctx, 20, 20)
    A.truthy(dd:isOpen())
    local menu = dd.menu
    dd:destroy()
    A.falsy(menu.isOpen)
    A.eq(menu.parent, nil)
    A.eq(ctx.input.captured, nil)
end

-- Tabs ----------------------------------------------------------------------

T["tabs: só o conteúdo da aba selecionada fica visível e o clique troca"] = function()
    local ctx = newCtx()
    local tabs = ctx:add(GUI.Tabs.new({ x = 0, y = 0, w = 300, h = 200 }))
    local c1 = tabs:addTab("A", GUI.Container.new({ transparent = true }))
    local c2 = tabs:addTab("B")
    ctx:update(0)
    A.eq(tabs:getSelected(), 1)
    A.truthy(c1.visible)
    A.falsy(c2.visible)
    A.eq(c1.y, tabs:getHeaderHeight())
    A.eq(c1.h, 200 - tabs:getHeaderHeight() - 1)
    local ch = counter(tabs, "change")
    click(ctx, 30, 5) -- tab B (each tab: 10 + 12 = 22 px)
    A.eq(tabs:getSelected(), 2)
    A.falsy(c1.visible)
    A.truthy(c2.visible)
    A.eq(ch.n, 1)
    A.eq(ch.last.index, 2)
    click(ctx, 30, 5) -- already selected: no new change
    A.eq(ch.n, 1)
    click(ctx, 200, 5) -- empty space in the header
    A.eq(tabs:getSelected(), 2)
end

T["tabs: conteúdo independente mantém o estado ao trocar de aba"] = function()
    local ctx = newCtx()
    local tabs = ctx:add(GUI.Tabs.new({ x = 0, y = 0, w = 300, h = 200 }))
    local c1 = tabs:addTab("A")
    tabs:addTab("B")
    local input = c1:add(GUI.TextInput.new({ x = 5, y = 5, w = 100, h = 24 }))
    ctx:update(0)
    input:focus()
    ctx:textinput("o"); ctx:textinput("i")
    A.eq(input:getText(), "oi")
    tabs:select(2)
    ctx:update(0)
    A.falsy(input:isFocused(), "foco não fica em elemento oculto")
    ctx:textinput("x") -- does not go to the hidden field
    tabs:select(1)
    A.eq(input:getText(), "oi")
end

T["tabs: teclado, aba desativada e remoção"] = function()
    local ctx = newCtx()
    local tabs = ctx:add(GUI.Tabs.new({ x = 0, y = 0, w = 300, h = 200 }))
    tabs:addTab("A"); tabs:addTab("B"); tabs:addTab("C")
    ctx:update(0)
    tabs:setTabEnabled(2, false)
    tabs:focus()
    key(ctx, "right"); A.eq(tabs:getSelected(), 3, "pulou a desativada")
    key(ctx, "right"); A.eq(tabs:getSelected(), 3)
    key(ctx, "left"); A.eq(tabs:getSelected(), 1)
    key(ctx, "end"); A.eq(tabs:getSelected(), 3)
    key(ctx, "home"); A.eq(tabs:getSelected(), 1)
    click(ctx, 30, 5) -- clicking the disabled one does not switch
    A.eq(tabs:getSelected(), 1)

    local content = tabs:getContent(1)
    local removed = tabs:removeTab(1)
    A.eq(removed, content)
    A.eq(content.parent, nil)
    A.eq(#tabs.tabs, 2)
    A.eq(tabs:getSelected(), 2, "passa para uma aba habilitada")
    A.truthy(tabs:getContent(2).visible)
    tabs:removeTab(2, true)
    A.eq(tabs:getSelected(), nil, "só restou uma aba desativada")
end

T["tabs: botão × fecha a aba (cancelável) e o botão do meio também"] = function()
    local ctx = newCtx()
    local tabs = ctx:add(GUI.Tabs.new({ x = 0, y = 0, w = 300, h = 200, closable = true }))
    tabs:addTab("A"); tabs:addTab("B"); tabs:addTab("C")
    ctx:update(0)
    local cx, size = tabs:_closeRect(2)
    A.truthy(cx)
    local cy = tabs:getHeaderHeight() / 2
    local ev = counter(tabs, "tabclose")
    click(ctx, cx + size / 2, cy)
    A.eq(ev.n, 1)
    A.eq(ev.last.index, 2)
    A.eq(#tabs.tabs, 2, "aba removida")
    A.eq(tabs:getSelected(), 1, "o × não seleciona a aba")

    tabs:on("tabclose", function(e) e:preventDefault() end)
    A.falsy(tabs:closeTab(1))
    A.eq(#tabs.tabs, 2, "cancelado")

    tabs:setTabClosable(1, false)
    A.eq(tabs:_closeRect(1), nil, "sem botão nessa aba")
end

T["tabs: muitas abas rolam o cabeçalho (setas, roda e aba selecionada)"] = function()
    local ctx = newCtx()
    local tabs = ctx:add(GUI.Tabs.new({ x = 0, y = 0, w = 200, h = 100 }))
    for i = 1, 20 do tabs:addTab("T" .. i) end
    ctx:update(0)
    local rects, m = tabs:_tabRects()
    A.truthy(m.over)
    A.eq(m.scroll, 0)
    A.truthy(rects[20].x > tabs.w, "última aba fora da vista")
    click(ctx, 5, 5) -- left arrow with no room to scroll
    A.eq(tabs:getSelected(), 1, "seta não seleciona aba")
    click(ctx, 200 - 5, 5) -- right arrow
    A.truthy(tabs.headerScroll > 0)
    local before = tabs.headerScroll
    ctx:mousemoved(100, 5, 0, 0)
    ctx:wheelmoved(0, -1)
    A.truthy(tabs.headerScroll > before, "roda rola o cabeçalho")
    ctx:wheelmoved(0, -1000)
    local _, m2 = tabs:_tabRects()
    A.eq(m2.scroll, m2.max, "rolagem limitada ao máximo")
    tabs:select(20)
    ctx:update(0)
    local r2, m3 = tabs:_tabRects()
    A.truthy(r2[20].x + r2[20].w <= m3.btn + m3.viewW + 0.001, "aba 20 traz-se para a vista")
    tabs:select(1)
    ctx:update(0)
    local r3, m4 = tabs:_tabRects()
    A.truthy(r3[1].x >= m4.btn - 0.001, "aba 1 traz-se de volta para a vista")
    A.eq(tabs:_tabAt(1), nil, "área da seta não é aba")
end

-- Integration ----------------------------------------------------------------

T["integração: lista dentro de uma janela respeita o clipping"] = function()
    local ctx, g = newCtx({ width = 600, height = 400 })
    local win = ctx:createWindow({ title = "W", x = 20, y = 20, w = 300, h = 200 })
    local list = win:add(GUI.List.new({ x = 0, y = 0, w = 280, h = 160, items = range(100) }))
    ctx:update(0)
    ctx:mousemoved(100, 100, 0, 0)
    ctx:wheelmoved(0, -1)
    A.truthy(list.scroll > 0)
    click(ctx, 100, 20 + 200 + 20) -- outside the window
    A.eq(list:getSelectedIndex(), nil)
    ctx:draw()
    A.truthy(H.countCalls(g, "printf") > 5)
end

T["integração: todos os widgets desenham nos temas classic, dark e light"] = function()
    for _, theme in ipairs({ "classic", "dark", "light" }) do
        local ctx, g = newCtx({ theme = theme, width = 700, height = 400 })
        local nodes = sampleTree()
        ctx:add(GUI.List.new({ x = 0, y = 0, w = 100, h = 80, items = range(20) }))
        ctx:add(GUI.Tree.new({ x = 110, y = 0, w = 100, h = 80, nodes = nodes }))
        local p = sampleTable()
        p.x, p.y, p.w, p.h = 220, 0, 200, 80
        ctx:add(GUI.Table.new(p))
        local tabs = ctx:add(GUI.Tabs.new({ x = 0, y = 100, w = 200, h = 100 }))
        tabs:addTab("Um"); tabs:addTab("Dois")
        ctx:add(GUI.Dropdown.new({ x = 220, y = 100, w = 100, h = 24, options = { "a", "b" }, selected = 1 }))
        local lv = ctx:add(GUI.ListView.new({ x = 330, y = 100, w = 100, h = 80 }))
        lv:addItem(GUI.Label.new({ text = "x", h = 20 }))
        GUI.Menu.show(ctx, menuItems({}), 450, 100)
        ctx:update(0)
        ctx:draw()
        A.truthy(#g.calls > 30, theme)
    end
end

T["table: rolagem horizontal quando as colunas excedem a largura"] = function()
    local ctx, g = newCtx()
    local rows = {}
    for n = 1, 5 do rows[n] = { a = "a" .. n, b = "b" .. n, c = n } end
    local tb = ctx:add(GUI.Table.new({ x = 0, y = 0, w = 200, h = 120, rows = rows, columns = {
        { title = "A", key = "a", width = 150, sortable = true },
        { title = "B", key = "b", width = 150 },
        { title = "C", key = "c" },
    } }))
    ctx:update(0)
    ctx:draw()
    A.truthy(tb.hscrollbar.visible)
    A.falsy(tb.scrollbar.visible)
    A.eq(tb:getContentFullWidth(), 340)
    A.eq(tb.hscrollbar.total, 340)
    A.eq(tb.hscrollbar.page, 200)
    A.eq(tb:getViewHeight(), 120 - tb:headerHeight() - tb.hscrollbar.h)

    tb.hscrollbar:setValue(100)
    A.eq(tb.scrollX, 100)
    -- the click on the header accounts for the offset: local x=60 -> 160 in the content = column B
    A.eq(tb:_columnAt(60 + tb.scrollX).key, "b")
    tb:setScrollX(9999)
    A.eq(tb.scrollX, 140)

    tb.hscroll = false
    tb:refresh()
    ctx:update(0)
    A.falsy(tb.hscrollbar.visible)
    A.eq(tb.scrollX, 0)
end

T["table: barras vertical e horizontal convivem sem se sobrepor"] = function()
    local ctx = newCtx()
    local rows = {}
    for n = 1, 50 do rows[n] = { a = "x" .. n } end
    local tb = ctx:add(GUI.Table.new({ x = 0, y = 0, w = 200, h = 120, rows = rows, columns = {
        { title = "A", key = "a", width = 400 },
    } }))
    ctx:update(0)
    ctx:draw()
    A.truthy(tb.scrollbar.visible and tb.hscrollbar.visible)
    local bw = GUI.Style.inset(tb)
    A.truthy(bw > 0, "a tabela tem moldura")
    A.eq(tb.hscrollbar.w, 200 - tb.scrollbar.w - 2 * bw)
    A.eq(tb.scrollbar.y + tb.scrollbar.h, tb.hscrollbar.y, "a vertical termina onde a horizontal começa")
    -- the bars stay inside the frame: they do not cover the parent's border
    A.eq(tb.scrollbar.x + tb.scrollbar.w, tb.w - bw)
    A.eq(tb.hscrollbar.y + tb.hscrollbar.h, tb.h - bw)
end

T["table: o cabeçalho é recortado pela moldura e não cobre a borda"] = function()
    local ctx = newCtx()
    local tb = ctx:add(GUI.Table.new({ x = 10, y = 10, w = 200, h = 120, rows = { { a = 1 } },
        columns = { { title = "A", key = "a" } } }))
    ctx:update(0)
    local bw = GUI.Style.inset(tb)
    A.truthy(bw > 0)
    local clips, r = {}, ctx:getRenderer()
    local orig = r.pushClip
    r.pushClip = function(self, x, y, w, h) clips[#clips + 1] = { x, y, w, h }; return orig(self, x, y, w, h) end
    local ok, err = pcall(function() ctx:draw() end)
    r.pushClip = orig
    if not ok then error(err, 0) end
    local found
    for _, c in ipairs(clips) do
        if c[1] == 10 + bw and c[2] == 10 + bw then found = c; break end
    end
    A.truthy(found, "recorte do cabeçalho começa dentro da moldura")
    A.eq(found[3], tb.w - 2 * bw, "o cabeçalho vai até a borda direita")
end

T["list: a barra de rolagem não cobre a borda"] = function()
    local ctx = newCtx()
    local items = {}
    for n = 1, 50 do items[n] = "item " .. n end
    local l = ctx:add(GUI.List.new({ x = 0, y = 0, w = 120, h = 80, items = items }))
    ctx:update(0)
    local bw = GUI.Style.inset(l)
    A.truthy(bw > 0)
    local sb = l.scrollbar
    A.truthy(sb.visible)
    A.eq(sb.x + sb.w, l.w - bw)
    A.eq(sb.y, bw)
    A.eq(sb.y + sb.h, l.h - bw)
end

return T
