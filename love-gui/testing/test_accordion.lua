---@diagnostic disable: need-check-nil, missing-parameter, assign-type-mismatch, param-type-mismatch, undefined-field
-- Accordion: seções recolhíveis, transição de altura, modos exclusivo/múltiplo e teclado.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}

-- Accordion em (10,10) com largura 200; 3 seções com corpo de altura 40 (cabeçalho: 28).
local function setup(props)
    local ctx = H.newCtx()
    props = props or {}
    props.x, props.y, props.w = 10, 10, 200
    local acc = ctx:add(GUI.Accordion.new(props))
    local bodies = {}
    for i = 1, 3 do
        bodies[i] = acc:addSection("Seção " .. i, GUI.Container.new({ transparent = true, h = 40 }),
            { open = props.firstOpen and i == 1 or nil })
    end
    ctx:update(0)
    return ctx, acc, bodies
end

local function settle(ctx) for _ = 1, 30 do ctx:update(0.05) end end

local function click(ctx, x, y)
    ctx:mousemoved(x, y, 0, 0)
    ctx:mousepressed(x, y, 1, false, 1)
    ctx:mousereleased(x, y, 1, false, 1)
end

T["accordion: começa fechado, só com os cabeçalhos"] = function()
    local _, acc, bodies = setup()
    A.eq(acc:getCount(), 3)
    A.eq(acc.sections[1].h, 28)
    A.eq(acc.sections[2].y, 28)
    A.eq(acc.sections[3].y, 56)
    A.eq(acc.h, 84)
    A.truthy(not bodies[1].visible)
    A.truthy(not acc:isOpen(1))
end

T["accordion: seção aberta na criação mostra o corpo"] = function()
    local _, acc, bodies = setup({ firstOpen = true })
    A.truthy(acc:isOpen(1))
    A.truthy(bodies[1].visible)
    A.eq(acc.sections[1].h, 28 + 40)
    A.eq(acc.sections[2].y, 68)
    A.eq(acc.h, 28 + 40 + 28 + 28)
end

T["accordion: setOpen anima a altura e emite toggle"] = function()
    local ctx, acc = setup()
    local got
    acc:on("toggle", function(ev) got = { ev.index, ev.open } end)
    A.truthy(acc:setOpen(2, true))
    A.eq(got[1], 2)
    A.eq(got[2], true)
    ctx:update(0.05)
    local mid = acc.sections[2].h
    A.truthy(mid > 28 and mid < 68, "em transição")
    settle(ctx)
    A.eq(acc.sections[2].h, 68)
    A.eq(acc.sections[3].y, 28 + 68)
    A.truthy(not acc:setOpen(2, true), "já aberta")
end

T["accordion: fechar anima de volta e esconde o corpo"] = function()
    local ctx, acc, bodies = setup({ firstOpen = true })
    acc:setOpen(1, false)
    settle(ctx)
    A.eq(acc.sections[1].h, 28)
    A.truthy(not bodies[1].visible)
    A.eq(acc.h, 84)
end

T["accordion: animated=false é imediato"] = function()
    local ctx, acc, bodies = setup()
    acc:setOpen(3, true, false)
    A.eq(acc.sections[3].t, 1)
    ctx:update(0)
    A.truthy(bodies[3].visible)
    A.eq(acc.h, 28 + 28 + 28 + 40)
end

T["accordion: modo exclusivo fecha as outras; multiple mantém abertas"] = function()
    local ctx, acc = setup()
    acc:setOpen(1, true)
    acc:setOpen(2, true)
    A.truthy(not acc:isOpen(1))
    A.truthy(acc:isOpen(2))
    settle(ctx)
    A.eq(acc.sections[1].h, 28)

    local ctx2, multi = setup({ multiple = true })
    multi:setOpen(1, true)
    multi:setOpen(2, true)
    settle(ctx2)
    A.truthy(multi:isOpen(1) and multi:isOpen(2))
    multi:collapseAll()
    A.truthy(not multi:isOpen(1) and not multi:isOpen(2))
    multi:expandAll()
    A.truthy(multi:isOpen(1) and multi:isOpen(2) and multi:isOpen(3))
end

T["accordion: collapsible=false mantém uma seção aberta"] = function()
    local _, acc = setup({ collapsible = false, firstOpen = true })
    A.truthy(not acc:setOpen(1, false))
    A.truthy(acc:isOpen(1))
    acc:setOpen(2, true)
    A.truthy(acc:isOpen(2) and not acc:isOpen(1))
end

T["accordion: clique no cabeçalho alterna a seção"] = function()
    local ctx, acc = setup()
    click(ctx, 50, 10 + 28 + 10) -- cabeçalho da seção 2
    A.truthy(acc:isOpen(2))
    settle(ctx)
    click(ctx, 50, 10 + 28 + 10)
    A.truthy(not acc:isOpen(2))
    A.eq(acc.cursor, 2)
end

T["accordion: clique no corpo não alterna"] = function()
    local ctx, acc = setup({ firstOpen = true })
    settle(ctx)
    click(ctx, 50, 10 + 28 + 10) -- dentro do corpo da seção 1
    A.truthy(acc:isOpen(1))
end

T["accordion: seção desativada não alterna"] = function()
    local ctx, acc = setup()
    acc:setSectionEnabled(1, false)
    click(ctx, 50, 10 + 10)
    A.truthy(not acc:isOpen(1))
end

T["accordion: teclado move o cabeçalho e alterna"] = function()
    local ctx, acc = setup()
    ctx.focus:set(acc)
    ctx:keypressed("down", "down", false)
    A.eq(acc.cursor, 2)
    ctx:keypressed("return", "return", false)
    A.truthy(acc:isOpen(2))
    ctx:keypressed("end", "end", false)
    A.eq(acc.cursor, 3)
    ctx:keypressed("home", "home", false)
    A.eq(acc.cursor, 1)
    ctx:keypressed("space", "space", false)
    A.truthy(acc:isOpen(1) and not acc:isOpen(2))
end

T["accordion: teclado pula seções desativadas"] = function()
    local ctx, acc = setup()
    acc:setSectionEnabled(2, false)
    ctx.focus:set(acc)
    ctx:keypressed("down", "down", false)
    A.eq(acc.cursor, 3)
end

T["accordion: altura do corpo vem do engine de layout do conteúdo"] = function()
    local ctx = H.newCtx()
    local acc = ctx:add(GUI.Accordion.new({ x = 0, y = 0, w = 200 }))
    local body = acc:addSection("Flex", GUI.Container.new({ transparent = true }), { open = true })
    body:setLayout("flex", { direction = "column", gap = 4, padding = 6 })
    body:add(GUI.Label.new({ text = "a", h = 20, layoutProps = { height = 20 } }))
    body:add(GUI.Label.new({ text = "b", h = 20, layoutProps = { height = 20 } }))
    ctx:update(0)
    A.eq(body.h, 6 + 20 + 4 + 20 + 6)
    A.eq(acc.h, 28 + 56)
end

T["accordion: opts.height tem precedência"] = function()
    local ctx = H.newCtx()
    local acc = ctx:add(GUI.Accordion.new({ x = 0, y = 0, w = 200 }))
    acc:addSection("Fixa", GUI.Container.new({ transparent = true, h = 10 }), { open = true, height = 90 })
    ctx:update(0)
    A.eq(acc.h, 28 + 90)
end

T["accordion: conteúdo cresce com o pai flex (altura auto)"] = function()
    local ctx = H.newCtx()
    local col = ctx:add(GUI.Container.new({ x = 0, y = 0, w = 200, h = 400 }))
    col:setLayout("flex", { direction = "column", gap = 0 })
    local acc = col:add(GUI.Accordion.new({ layoutProps = { height = "auto" } }))
    acc:addSection("A", GUI.Container.new({ transparent = true, h = 40 }))
    ctx:update(0)
    A.eq(acc.h, 28)
    acc:setOpen(1, true, false)
    ctx:update(0)
    A.eq(acc.h, 68)
end

T["accordion: removeSection reempilha e ajusta o cursor"] = function()
    local ctx, acc = setup()
    acc.cursor = 3
    A.truthy(acc:removeSection(2) ~= nil)
    ctx:update(0)
    A.eq(acc:getCount(), 2)
    A.eq(acc.cursor, 3 > 2 and 2 or 3)
    A.eq(acc.h, 56)
    acc:removeSection(1, true)
    ctx:update(0)
    A.eq(acc:getCount(), 1)
    A.eq(acc.h, 28)
end

T["accordion: desenha em classic, dark e light"] = function()
    for _, theme in ipairs({ "classic", "dark", "light" }) do
        local ctx = H.newCtx()
        ctx:setTheme(theme)
        local acc = ctx:add(GUI.Accordion.new({ x = 0, y = 0, w = 200 }))
        acc:addSection("A", GUI.Label.new({ text = "corpo", w = 100, h = 24 }), { open = true })
        acc:addSection("B", GUI.Label.new({ text = "corpo", w = 100, h = 24 }))
        ctx:update(0)
        ctx:draw()
    end
end

return T
