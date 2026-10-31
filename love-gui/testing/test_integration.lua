---@diagnostic disable
-- Integration tests — windows, widgets, layout, focus, capture and clipping together.
-- Each test uses only the public API (input events and update), like a real application.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}
local auto = { height = "auto" }

local function center(el)
    local x, y, w, h = el:getGlobalBounds()
    return x + w / 2, y + h / 2
end

local function clickEl(ctx, el)
    local x, y = center(el)
    H.click(ctx, x, y)
    ctx:update(0)
end

local function drag(ctx, x1, y1, x2, y2)
    ctx:mousemoved(x1, y1, 0, 0)
    ctx:mousepressed(x1, y1, 1, false, 1)
    ctx:mousemoved(x2, y2, x2 - x1, y2 - y1)
    ctx:mousereleased(x2, y2, 1, false, 1)
    ctx:update(0)
end

-- MVP "Editor" window: label, text field and button in a Flex layout.
local function editorWindow(ctx, props)
    props = props or {}
    local win = ctx:createWindow({ title = "Editor", x = props.x or 40, y = props.y or 40,
        w = props.w or 240, h = props.h or 160 })
    win.content:setLayout(GUI.layout.Flex.new({ direction = "column", gap = 6, padding = 8 }))
    local label = win:add(GUI.Label.new({ text = "Nome:", layoutProps = auto }))
    local input = win:add(GUI.TextInput.new({ layoutProps = auto }))
    local button = win:add(GUI.Button.new({ text = "OK", layoutProps = auto }))
    ctx:update(0)
    return win, label, input, button
end

T["integração: janela do MVP — digitar, clicar, mover e redimensionar"] = function()
    local ctx = H.newCtx({ width = 640, height = 480 })
    local win, _, input, button = editorWindow(ctx)
    local hello
    button:on("action", function() hello = input:getText() end)

    clickEl(ctx, input)
    A.eq(ctx.focus.focused, input)
    for ch in ("Ana"):gmatch(".") do ctx:textinput(ch) end
    A.eq(input:getText(), "Ana")

    clickEl(ctx, button)
    A.eq(hello, "Ana")
    A.eq(ctx.focus.focused, button, "clicar no botão transfere o foco")

    -- Move by the title bar: the content follows, without losing the text.
    local bx, by = center(win.titlebar)
    local ix, iy = input:getGlobalPosition()
    drag(ctx, bx, by, bx + 100, by + 50)
    local ix2, iy2 = input:getGlobalPosition()
    A.eq(ix2 - ix, 100); A.eq(iy2 - iy, 50)
    A.eq(input:getText(), "Ana")

    -- Resize by the east edge: the field (Flex width) follows.
    local w0, iw0 = win.w, input.w
    local ex = win.x + win.w - 2
    drag(ctx, ex, win.y + 80, ex + 60, win.y + 80)
    A.eq(win.w, w0 + 60)
    A.eq(input.w, iw0 + 60)
    A.eq(ctx.input.captured, nil, "captura devolvida após o redimensionamento")
end

T["integração: duas janelas — clique traz à frente e o conteúdo coberto não recebe clique"] = function()
    local ctx = H.newCtx({ width = 640, height = 480 })
    local a, _, _, btnA = editorWindow(ctx, { x = 40, y = 40 })
    local b = editorWindow(ctx, { x = 60, y = 60 }) -- covers part of A
    local count = 0
    btnA:on("action", function() count = count + 1 end)

    local bx, by = center(btnA)
    A.truthy(b:containsGlobalPoint(bx, by), "pré-condição: B cobre o botão de A")
    H.click(ctx, bx, by)
    A.eq(count, 0, "botão coberto não deve receber o clique")

    -- Clicking A's title (uncovered) brings it to the front; now the button responds.
    H.click(ctx, a.x + 6, a.y + 6)
    A.eq(ctx:getWindowManager():getActive(), a)
    H.click(ctx, bx, by)
    A.eq(count, 1)
end

T["integração: clipping — conteúdo fora da janela não recebe cliques"] = function()
    local ctx = H.newCtx({ width = 640, height = 480 })
    local win = ctx:createWindow({ title = "Clip", x = 50, y = 50, w = 150, h = 100 })
    local far = GUI.Button.new({ x = 10, y = 400, w = 80, h = 20, text = "longe" })
    win:add(far)
    ctx:update(0)
    local n = 0
    far:on("action", function() n = n + 1 end)
    local gx, gy = center(far)
    H.click(ctx, gx, gy)
    A.eq(n, 0)
    A.truthy(ctx:hitTest(gx, gy) ~= far)
end

T["integração: Tab fica dentro da janela e pula desativados"] = function()
    local ctx = H.newCtx({ width = 640, height = 480 })
    local outside = ctx:add(GUI.Button.new({ x = 400, y = 10, w = 60, h = 20, text = "fora" }))
    local win, _, input, button = editorWindow(ctx)
    win:add(GUI.Button.new({ text = "off", enabled = false, layoutProps = auto }))
    ctx:update(0)

    clickEl(ctx, input)
    ctx:keypressed("tab", "tab", false)
    A.eq(ctx.focus.focused, button)
    ctx:keypressed("tab", "tab", false) -- wraps around without leaving the window or stopping on the disabled one
    A.eq(ctx.focus.focused, input)
    A.truthy(ctx.focus.focused ~= outside)
end

T["integração: dropdown dentro de janela — abre, escolhe e devolve foco/captura"] = function()
    local ctx = H.newCtx({ width = 640, height = 480 })
    local win = ctx:createWindow({ title = "Opções", x = 40, y = 40, w = 260, h = 200 })
    win.content:setLayout(GUI.layout.Flex.new({ direction = "column", gap = 6, padding = 8 }))
    local dd = win:add(GUI.Dropdown.new({ options = { "A", "B", "C" }, selected = 1, layoutProps = auto }))
    ctx:update(0)
    local changed
    dd:on("change", function(ev) changed = ev.item end)

    clickEl(ctx, dd)
    A.truthy(dd:isOpen())
    A.eq(ctx.input.captured, dd.menu, "menu aberto captura o mouse")

    local menu = dd.menu
    local mx, my = menu:getGlobalPosition()
    H.click(ctx, mx + 10, my + menu:getStyle("borderWidth", 0) + menu._rowY[3] + menu._rowH[3] / 2)
    ctx:update(0)
    A.eq(changed, "C")
    A.falsy(dd:isOpen())
    A.eq(ctx.input.captured, nil, "captura devolvida ao fechar")
    A.eq(ctx.focus.focused, dd, "foco volta ao dropdown")
end

T["integração: menu aberto engole clique fora e não deixa captura presa"] = function()
    local ctx = H.newCtx({ width = 640, height = 480 })
    local _, _, _, button = editorWindow(ctx)
    local n = 0
    button:on("action", function() n = n + 1 end)
    local menu = GUI.Menu.show(ctx, { { text = "Um" }, { text = "Dois" } }, 400, 300)
    A.eq(ctx.input.captured, menu)

    clickEl(ctx, button) -- outside the menu: closes without triggering the button
    A.eq(n, 0)
    A.falsy(menu.isOpen)
    A.eq(ctx.input.captured, nil)
    clickEl(ctx, button)
    A.eq(n, 1, "depois de fechar, o botão volta a funcionar")
end

T["integração: fechar janela destrói widgets e libera foco, hover e captura"] = function()
    local ctx = H.newCtx({ width = 640, height = 480 })
    local win, _, input = editorWindow(ctx)
    clickEl(ctx, input)
    A.eq(ctx.focus.focused, input)
    A.eq(ctx.input.hovered, input)

    win:close()
    ctx:update(0)
    A.truthy(win:isDestroyed())
    A.truthy(input:isDestroyed())
    A.eq(ctx.focus.focused, nil)
    A.eq(ctx.input.hovered, nil)
    A.eq(ctx.input.captured, nil)
    A.eq(#ctx:getWindowManager().children, 0)
    A.eq(ctx:getWindowManager():getActive(), nil)
    ctx:textinput("x") -- events after destruction do not break anything
    ctx:keypressed("tab", "tab", false)
end

T["integração: troca de tema com janelas abertas mantém estado e desenha"] = function()
    local ctx, g = H.newCtx({ width = 640, height = 480 })
    local _, _, input = editorWindow(ctx)
    input:setText("persistente")
    for _, theme in ipairs({ "classic", "light", "dark" }) do
        ctx:setTheme(theme)
        ctx:update(0)
        g.calls = {}
        ctx:draw()
        A.truthy(#g.calls > 0, "desenhou em " .. theme)
        A.eq(input:getText(), "persistente")
        A.eq(g.scissor, nil, "scissor restaurado em " .. theme)
    end
end

T["integração: abas com lista virtualizada numa janela que encolhe"] = function()
    local ctx = H.newCtx({ width = 640, height = 480 })
    local win = ctx:createWindow({ title = "Abas", x = 20, y = 20, w = 300, h = 240 })
    win.content:setLayout(GUI.layout.Flex.new({ direction = "column", gap = 6, padding = 8 }))
    local tabs = win:add(GUI.Tabs.new({ layoutProps = { grow = 1 } }))
    local items = {}
    for i = 1, 500 do items[i] = "Item " .. i end
    local list = tabs:addTab("Lista", GUI.List.new({ items = items }))
    local other = tabs:addTab("Outra", GUI.Container.new({ transparent = true }))
    local btn = other:add(GUI.Button.new({ x = 5, y = 5, w = 80, h = 24, text = "ok" }))
    ctx:update(0)

    local x, y = center(list)
    ctx:mousemoved(x, y, 0, 0)
    ctx:wheelmoved(0, -5)
    ctx:update(0)
    A.truthy(list.scroll > 0, "a roda rolou a lista")

    tabs:select(2)
    ctx:update(0)
    local n = 0
    btn:on("action", function() n = n + 1 end)
    clickEl(ctx, btn)
    A.eq(n, 1)

    -- Shrinking the window to the minimum breaks neither layout nor drawing.
    local ex, ey = win.x + win.w - 2, win.y + 100
    drag(ctx, ex, ey, ex - 1000, ey)
    A.truthy(win.w >= 1)
    ctx:draw()
end

return T
