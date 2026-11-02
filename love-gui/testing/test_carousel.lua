---@diagnostic disable
-- Carousel: draggable slides, indicators, autoplay and keyboard.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}

-- Carousel at (10,10) 300x200 with `n` slides; dot strip: local y 176..200 (center 188).
local function setup(props, n)
    local ctx = H.newCtx()
    props = props or {}
    props.x, props.y, props.w, props.h = 10, 10, 300, 200
    local el = ctx:add(GUI.Carousel.new(props))
    for _ = 1, n or 3 do el:addSlide(GUI.Container.new({ transparent = true })) end
    ctx:update(0)
    return ctx, el
end

local function settle(ctx) for _ = 1, 60 do ctx:update(0.05) end end

local function drag(ctx, x0, x1, y)
    y = y or 100
    ctx:mousemoved(x0, y, 0, 0)
    ctx:mousepressed(x0, y, 1, false, 1)
    local steps = 8
    for i = 1, steps do ctx:mousemoved(x0 + (x1 - x0) * i / steps, y, (x1 - x0) / steps, 0) end
    ctx:mousereleased(x1, y, 1, false, 1)
end

local function click(ctx, x, y)
    ctx:mousemoved(x, y, 0, 0)
    ctx:mousepressed(x, y, 1, false, 1)
    ctx:mousereleased(x, y, 1, false, 1)
end

T["carousel: slides ocupam a área visível, lado a lado"] = function()
    local _, el = setup()
    A.eq(el:getCount(), 3)
    A.eq(el:getSlide(1).w, 300)
    A.eq(el:getSlide(1).h, 200 - 24)
    A.eq(el:getSlide(2).x, 300)
    A.eq(el:getSlide(3).x, 600)
    A.eq(el.scrollX, 0)
end

T["carousel: select anima até o slide e emite change"] = function()
    local ctx, el = setup()
    local got
    el:on("change", function(ev) got = ev.index end)
    A.truthy(el:select(2))
    A.eq(got, 2)
    A.truthy(el.scrollX < 300, "ainda em transição")
    settle(ctx)
    A.eq(el.scrollX, 300)
    A.eq(el:getIndex(), 2)
    A.truthy(not el:select(2), "mesmo slide não muda")
end

T["carousel: select limita ao intervalo e sem animação é imediato"] = function()
    local _, el = setup()
    el:select(99, false)
    A.eq(el:getIndex(), 3)
    A.eq(el.scrollX, 600)
    el:select(-5, false)
    A.eq(el:getIndex(), 1)
    A.eq(el.scrollX, 0)
end

T["carousel: next e prev"] = function()
    local ctx, el = setup()
    el:next() settle(ctx)
    el:next() settle(ctx)
    A.eq(el:getIndex(), 3)
    A.truthy(not el:next(), "no fim não avança")
    el:prev()
    A.eq(el:getIndex(), 2)
end

T["carousel: clicar numa bolinha troca de slide"] = function()
    local ctx, el = setup()
    -- dots at local x 136, 150, 164; center y local 188
    click(ctx, 10 + 164, 10 + 188)
    A.eq(el:getIndex(), 3)
    settle(ctx)
    A.eq(el.scrollX, 600)
end

T["carousel: arrastar mais da metade troca de slide"] = function()
    local ctx, el = setup()
    drag(ctx, 250, 80) -- 170 px to the left
    A.eq(el:getIndex(), 2)
    A.truthy(not el.dragging)
    A.truthy(ctx.input.captured == nil, "captura devolvida")
    settle(ctx)
    A.eq(el.scrollX, 300)
end

T["carousel: arraste curto volta ao mesmo slide"] = function()
    local ctx, el = setup()
    local changed = false
    el:on("change", function() changed = true end)
    drag(ctx, 200, 170) -- 30 px
    A.eq(el:getIndex(), 1)
    A.truthy(not changed)
    settle(ctx)
    A.eq(el.scrollX, 0)
end

T["carousel: um arremesso rápido troca de slide mesmo com pouco deslocamento"] = function()
    local ctx, el = setup()
    ctx:mousemoved(200, 100, 0, 0)
    ctx:mousepressed(200, 100, 1, false, 1)
    for i = 1, 5 do
        ctx:update(0.01)
        ctx:mousemoved(200 - i * 10, 100, -10, 0) -- 1000 px/s
    end
    ctx:mousereleased(150, 100, 1, false, 1)
    A.eq(el:getIndex(), 2)
end

T["carousel: arrastar para a direita volta ao slide anterior"] = function()
    local ctx, el = setup()
    el:select(3, false)
    drag(ctx, 60, 240)
    A.eq(el:getIndex(), 2)
    settle(ctx)
    A.eq(el.scrollX, 300)
end

T["carousel: arraste no primeiro slide tem resistência e não passa do início"] = function()
    local ctx, el = setup()
    ctx:mousemoved(100, 100, 0, 0)
    ctx:mousepressed(100, 100, 1, false, 1)
    ctx:mousemoved(250, 100, 150, 0)
    A.truthy(el.dragging)
    A.truthy(el.scrollX < 0 and el.scrollX > -150, "elástico: menos que o movimento")
    ctx:mousereleased(250, 100, 1, false, 1)
    A.eq(el:getIndex(), 1)
    settle(ctx)
    A.eq(el.scrollX, 0)
end

T["carousel: não rouba o mouse de um botão dentro do slide"] = function()
    local ctx, el = setup()
    local btn = el:getSlide(1):add(GUI.Button.new({ x = 20, y = 20, w = 80, h = 30, text = "ok" }))
    local actions = 0
    btn:on("action", function() actions = actions + 1 end)
    ctx:update(0)
    ctx:mousemoved(10 + 40, 10 + 35, 0, 0)
    ctx:mousepressed(10 + 40, 10 + 35, 1, false, 1)
    ctx:mousemoved(10 + 200, 10 + 35, 160, 0)
    A.truthy(not el.dragging, "o botão capturou primeiro")
    ctx:mousereleased(10 + 200, 10 + 35, 1, false, 1)
    click(ctx, 10 + 40, 10 + 35)
    A.eq(actions, 1)
    A.eq(el:getIndex(), 1)
end

T["carousel: slide fora da vista não recebe cliques"] = function()
    local ctx, el = setup()
    local btn = el:getSlide(2):add(GUI.Button.new({ x = 20, y = 20, w = 80, h = 30, text = "x" }))
    local actions = 0
    btn:on("action", function() actions = actions + 1 end)
    ctx:update(0)
    click(ctx, 10 + 40, 10 + 35)
    A.eq(actions, 0)
    el:select(2, false)
    ctx:update(0)
    click(ctx, 10 + 40, 10 + 35)
    A.eq(actions, 1)
end

T["carousel: teclado"] = function()
    local ctx, el = setup()
    ctx.focus:set(el)
    ctx:keypressed("right", "right", false)
    A.eq(el:getIndex(), 2)
    ctx:keypressed("end", "end", false)
    A.eq(el:getIndex(), 3)
    ctx:keypressed("home", "home", false)
    A.eq(el:getIndex(), 1)
    ctx:keypressed("left", "left", false)
    A.eq(el:getIndex(), 1)
end

T["carousel: autoplay avança e volta ao início"] = function()
    local ctx, el = setup({ autoplay = true, interval = 1, duration = 0.1 })
    ctx:mousemoved(390, 290, 0, 0) -- cursor outside
    ctx:update(1.05) ctx:update(0.2) -- advances and ends the transition
    A.eq(el:getIndex(), 2)
    ctx:update(1.05) ctx:update(0.2)
    A.eq(el:getIndex(), 3)
    ctx:update(1.05) ctx:update(0.2)
    A.eq(el:getIndex(), 1, "loop volta ao primeiro")
end

T["carousel: autoplay sem loop para no último"] = function()
    local ctx, el = setup({ autoplay = true, interval = 1, duration = 0, loop = false })
    ctx:mousemoved(390, 290, 0, 0)
    for _ = 1, 6 do ctx:update(1.05) end
    A.eq(el:getIndex(), 3)
end

T["carousel: autoplay pausa com o mouse em cima e com pause()"] = function()
    local ctx, el = setup({ autoplay = true, interval = 1, duration = 0 })
    ctx:mousemoved(100, 100, 0, 0) -- on top
    for _ = 1, 5 do ctx:update(1.05) end
    A.eq(el:getIndex(), 1)
    ctx:mousemoved(390, 290, 0, 0)
    el:pause()
    for _ = 1, 5 do ctx:update(1.05) end
    A.eq(el:getIndex(), 1)
    el:play()
    ctx:update(1.05)
    A.eq(el:getIndex(), 2)
end

T["carousel: autoplay pausa quando invisivel ou dentro de container invisivel"] = function()
    local ctx, el = setup({ autoplay = true, interval = 1, duration = 0 })
    ctx:mousemoved(390, 290, 0, 0)
    el:setVisible(false)
    for _ = 1, 5 do ctx:update(1.05) end
    A.eq(el:getIndex(), 1, "nao avanca quando el.visible == false")
    el:setVisible(true)
    ctx:update(1.05)
    A.eq(el:getIndex(), 2, "avanca ao voltar a ser visivel")

    local parent = ctx:add(GUI.Container.new({ x = 0, y = 0, w = 400, h = 300, visible = false }))
    local child = parent:add(GUI.Carousel.new({ x = 10, y = 10, w = 300, h = 200, autoplay = true, interval = 1, duration = 0 }))
    for _ = 1, 3 do child:addSlide(GUI.Container.new({ transparent = true })) end
    ctx:update(0)
    for _ = 1, 5 do ctx:update(1.05) end
    A.eq(child:getIndex(), 1, "nao avanca quando o ancestral esta invisivel")
    parent:setVisible(true)
    ctx:update(1.05)
    A.eq(child:getIndex(), 2, "avanca apos o ancestral ficar visivel")
end

T["carousel: interação manual reinicia o contador do autoplay"] = function()
    local ctx, el = setup({ autoplay = true, interval = 1, duration = 0 })
    ctx:mousemoved(390, 290, 0, 0)
    ctx:update(0.9)
    el:select(1)
    ctx:update(0.9)
    A.eq(el:getIndex(), 1)
    ctx:update(0.2)
    A.eq(el:getIndex(), 2)
end

T["carousel: redimensionar recoloca a faixa no slide atual"] = function()
    local ctx, el = setup()
    el:select(3, false)
    el:setSize(400, 200)
    ctx:update(0)
    A.eq(el:getSlide(3).x, 800)
    A.eq(el.scrollX, 800)
end

T["carousel: remover slide ajusta o índice"] = function()
    local ctx, el = setup()
    el:select(3, false)
    el:removeSlide(3, true)
    A.eq(el:getCount(), 2)
    A.eq(el:getIndex(), 2)
    el:removeSlide(1)
    ctx:update(0)
    A.eq(el:getIndex(), 1)
    A.eq(el.scrollX, 0)
end

T["carousel: com um só slide não há indicadores nem arraste"] = function()
    local ctx, el = setup(nil, 1)
    A.eq(el:getSlide(1).h, 200)
    drag(ctx, 250, 50)
    A.eq(el:getIndex(), 1)
    A.eq(el.scrollX, 0)
end

T["carousel: vazio não quebra"] = function()
    local ctx, el = setup({ autoplay = true }, 0)
    ctx:update(10)
    A.truthy(not el:select(1))
    ctx:draw()
end

T["carousel: destruir durante a transição não deixa tween órfão"] = function()
    local ctx, el = setup()
    el:select(3)
    el:destroy()
    ctx:update(1)
    A.truthy(#ctx.root.children == 0)
end

T["carousel: desenha com setas e em todos os temas"] = function()
    local ctx, el = setup({ arrows = true })
    ctx:draw()
    for _, name in ipairs(H.themesWithPacks({ "dark", "light", "win98css" })) do
        ctx:setTheme(name)
        ctx:update(0)
        ctx:draw()
    end
    click(ctx, 10 + 300 - 4 - 14, 10 + 88) -- right arrow
    A.eq(el:getIndex(), 2)
end

return T
