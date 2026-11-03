---@diagnostic disable
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}

local function createMenu(props)
    local items = {
        { id = "sword", text = "Espada" },
        { id = "shield", text = "Escudo" },
        { id = "potion", text = "Poção" },
        { id = "bow", text = "Arco" },
    }
    props = props or {}
    props.items = props.items or items
    props.x = props.x or 50
    props.y = props.y or 50
    props.innerRadius = props.innerRadius or 30
    props.outerRadius = props.outerRadius or 100
    props.startAngle = props.startAngle or -90
    props.sweep = props.sweep or 360
    return GUI.RadialMenu.new(props)
end

T["radialmenu: criação e fatias angulares"] = function()
    local menu = createMenu()
    A.eq(#menu.items, 4)
    A.eq(menu.innerRadius, 30)
    A.eq(menu.outerRadius, 100)

    -- Com 4 itens e sweep 360, cada arco tem 90 graus
    -- Item 1: -90 a 0 (topo para direita)
    -- Item 2: 0 a 90 (direita para baixo)
    -- Item 3: 90 a 180 (baixo para esquerda)
    -- Item 4: 180 a 270 / -90 (esquerda para topo)
    local s1 = menu:getSlice(1)
    A.truthy(math.abs(s1.degMid - (-45)) < 1)

    local s2 = menu:getSlice(2)
    A.truthy(math.abs(s2.degMid - 45) < 1)
end

T["radialmenu: getSliceUnder detecta centro, fatias e fora"] = function()
    local menu = createMenu()
    local cx, cy = menu.w / 2, menu.h / 2

    -- Centro dentro do raio interno (30px) -> hub central (0)
    A.eq(menu:getSliceUnder(cx, cy), 0)
    A.eq(menu:getSliceUnder(cx + 10, cy + 10), 0)

    -- Ponto no quadrante superior direito (distância 60px) -> item 1
    A.eq(menu:getSliceUnder(cx + 40, cy - 40), 1)

    -- Ponto no quadrante inferior direito -> item 2
    A.eq(menu:getSliceUnder(cx + 40, cy + 40), 2)

    -- Ponto no quadrante inferior esquerdo -> item 3
    A.eq(menu:getSliceUnder(cx - 40, cy + 40), 3)

    -- Ponto no quadrante superior esquerdo -> item 4
    A.eq(menu:getSliceUnder(cx - 40, cy - 40), 4)

    -- Ponto muito distante (fora do outerRadius) -> nil
    A.falsy(menu:getSliceUnder(cx + 250, cy))
end

T["radialmenu: seleção com clique de mouse"] = function()
    local ctx = H.newCtx()
    local menu = ctx:add(createMenu({ x = 0, y = 0 }))
    ctx:update(0)

    local cx, cy = menu.w / 2, menu.h / 2
    local selectedItem, selectedIdx

    menu:on("select", function(ev)
        selectedItem = ev.item
        selectedIdx = ev.index
    end)

    -- Clique no setor do item 1 (topo-direita)
    ctx:mousemoved(cx + 50, cy - 50, 0, 0)
    ctx:mousepressed(cx + 50, cy - 50, 1, false, 1)
    ctx:mousereleased(cx + 50, cy - 50, 1, false, 1)

    A.eq(selectedIdx, 1)
    A.truthy(selectedItem)
    A.eq(selectedItem.id, "sword")
end

T["radialmenu: navegação por teclado (setas e números)"] = function()
    local ctx = H.newCtx()
    local menu = ctx:add(createMenu({ x = 0, y = 0, closeOnSelect = false }))
    ctx:update(0)
    menu:focus()

    -- Pressionar tecla '2' seleciona item 2
    local gotIdx
    menu:on("select", function(ev) gotIdx = ev.index end)

    ctx:keypressed("2")
    A.eq(gotIdx, 2)

    -- Pressionar seta para baixo destaca item apontando para baixo (item 2 ou 3)
    ctx:keypressed("down")
    A.truthy(menu.highlight == 2 or menu.highlight == 3)

    -- Enter ativa o item destacado
    gotIdx = nil
    ctx:keypressed("return")
    A.truthy(gotIdx ~= nil)
end

T["radialmenu: popup abre com backdrop modal e fecha com Escape ou clique fora"] = function()
    local ctx = H.newCtx()
    local menu = createMenu()
    menu:popup(ctx, 150, 150)
    ctx:update(0)

    A.truthy(menu.isOpen)
    A.truthy(menu._backdrop)

    -- Pressionar escape fecha o menu e remove o backdrop
    ctx:keypressed("escape")
    A.falsy(menu.isOpen)
    A.falsy(menu.parent)
end

T["radialmenu: navegação com analógico do gamepad seleciona diagonalmente item 5 (magic)"] = function()
    local ctx = H.newCtx()
    local menu = ctx:add(GUI.RadialMenu.new({
        items = {
            { id = "sword", text = "Sword" },
            { id = "shield", text = "Shield" },
            { id = "potion", text = "Potion" },
            { id = "bow", text = "Bow" },
            { id = "magic", text = "Magic" },
        },
        closeOnSelect = false,
    }))
    ctx:update(0)
    menu:focus()

    -- Simula movimento do analógico para o quadrante superior-esquerdo (stickX = -0.7, stickY = -0.7)
    -- Cada eixo vem em um callback separado
    ctx:gamepadaxis(nil, "leftx", -0.7)
    ctx:gamepadaxis(nil, "lefty", -0.7)

    -- Item 5 ("magic") fica no quadrante superior-esquerdo (-126 graus / 234 graus)
    A.eq(menu.highlight, 5)

    -- Pressionar botão A confirma a seleção de Magic
    local selectedItem
    menu:on("select", function(ev) selectedItem = ev.item end)
    ctx:gamepadpressed(nil, "a")
    A.truthy(selectedItem)
    A.eq(selectedItem.id, "magic")
end

T["radialmenu: d-pad e shoulder bumpers no gamepad"] = function()
    local ctx = H.newCtx()
    local menu = ctx:add(GUI.RadialMenu.new({
        items = {
            { id = "1", text = "Item 1" },
            { id = "2", text = "Item 2" },
            { id = "3", text = "Item 3" },
            { id = "4", text = "Item 4" },
        },
        closeOnSelect = false,
    }))
    ctx:update(0)
    menu:focus()

    -- Bumpers alternam sequencialmente
    ctx:gamepadpressed(nil, "rightshoulder")
    A.eq(menu.highlight, 1)
    ctx:gamepadpressed(nil, "rightshoulder")
    A.eq(menu.highlight, 2)
    ctx:gamepadpressed(nil, "leftshoulder")
    A.eq(menu.highlight, 1)
end

T["radialmenu: desenho no renderer"] = function()
    local ctx, g = H.newCtx()
    local menu = ctx:add(createMenu({ x = 0, y = 0 }))
    ctx:draw()
    A.truthy(#g.calls > 0)
end

return T
