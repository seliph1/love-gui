---@diagnostic disable
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")

local T = {}

local function near(a, b, eps)
    if math.abs(a - b) > eps then error(("esperado ~%s, obtido %s"):format(b, a), 2) end
end

local function newCtx()
    return GUI.new({ width = 400, height = 300 })
end

local function click(ctx, x, y)
    ctx:mousemoved(x, y, 0, 0)
    ctx:mousepressed(x, y, 1, false, 1)
    ctx:mousereleased(x, y, 1, false, 1)
end

local function counter(el, ev)
    local c = { n = 0 }
    el:on(ev, function(e) c.n = c.n + 1; c.last = e end)
    return c
end

-- Dial -----------------------------------------------------------------------------------------------

-- Dial 100x100 at (10,10): center (60,60). Default arc: starts at 135° (bottom left), sweeps 270°.
local function dial(props)
    local ctx = newCtx()
    props = props or {}
    props.x, props.y, props.w, props.h = 10, 10, 100, 100
    local el = ctx:add(GUI.Dial.new(props))
    ctx:update(0)
    return ctx, el
end

T["dial: valor inicial limitado a [min, max] e arredondado por step"] = function()
    local _, el = dial({ min = 0, max = 10, step = 2, value = 5.2 })
    A.eq(el:getValue(), 6)
    local _, el2 = dial({ min = 0, max = 10, value = 99 })
    A.eq(el2:getValue(), 10)
end

T["dial: setValue emite change so quando muda e respeita silent"] = function()
    local _, el = dial({ min = 0, max = 100, value = 10 })
    local c = counter(el, "change")
    A.truthy(el:setValue(40)); A.eq(c.n, 1); A.eq(c.last.value, 40)
    A.falsy(el:setValue(40)); A.eq(c.n, 1)
    el:setValue(50, true); A.eq(c.n, 1); A.eq(el:getValue(), 50)
    near(el:getFraction(), 0.5, 1e-9)
end

T["dial: arrastar em volta do centro ajusta o valor"] = function()
    local ctx, el = dial({ min = 0, max = 100 })
    -- directly above the center (270°): offset 135° of a 270° sweep -> 50%
    ctx:mousemoved(60, 10, 0, 0)
    ctx:mousepressed(60, 10, 1, false, 1)
    near(el:getValue(), 50, 0.5)
    -- right of the center (0°): offset 225° -> 83.3%
    ctx:mousemoved(110, 60, 0, 0)
    near(el:getValue(), 225 / 270 * 100, 0.5)
    A.truthy(el.dragging)
end

T["dial: zona morta gruda no extremo mais proximo"] = function()
    local ctx, el = dial({ min = 0, max = 100, value = 50 })
    -- straight below the center (90°): offset 315° -> closer to the start (360) than to the end (270)
    ctx:mousemoved(60, 100, 0, 0)
    ctx:mousepressed(60, 100, 1, false, 1)
    A.eq(el:getValue(), 0)
    -- bottom right (45°): offset 270+... = 270 -> exactly the end of the arc
    ctx:mousemoved(110, 110, 0, 0)
    A.eq(el:getValue(), 100)
    ctx:mousereleased(110, 110, 1, false, 1)
    A.falsy(el.dragging)
end

T["dial: teclado (setas, Page, Home/End) e roda com foco"] = function()
    local ctx, el = dial({ min = 0, max = 100, step = 1, value = 50 })
    click(ctx, 60, 10) -- focuses (and sets 50)
    ctx:keypressed("right", "right", false); A.eq(el:getValue(), 51)
    ctx:keypressed("down", "down", false); A.eq(el:getValue(), 50)
    ctx:keypressed("pageup", "pageup", false); A.eq(el:getValue(), 55)
    ctx:keypressed("end", "end", false); A.eq(el:getValue(), 100)
    ctx:keypressed("home", "home", false); A.eq(el:getValue(), 0)
    ctx:wheelmoved(0, 1); A.eq(el:getValue(), 1)
end

T["dial: desabilitado ignora entrada"] = function()
    local ctx, el = dial({ min = 0, max = 100, value = 20, enabled = false })
    click(ctx, 60, 10)
    A.eq(el:getValue(), 20)
end

T["dial: showValue, format e desenho sem erro nos temas embutidos"] = function()
    for _, theme in ipairs({ "classic", "dark", "light" }) do
        local ctx = GUI.new({ width = 200, height = 200, theme = theme })
        local d = ctx:add(GUI.Dial.new({ x = 10, y = 10, w = 80, h = 80, value = 0.4, showValue = true }))
        ctx:add(GUI.Dial.new({ x = 100, y = 10, w = 80, h = 80, sweep = 360, startAngle = -90, value = 1,
            showValue = true, format = function(v) return "x" .. v end }))
        ctx:update(0)
        ctx:draw()
        A.eq(d:_text(), "0.40")
    end
end

-- Stepper --------------------------------------------------------------------------------------------

-- Stepper 400x60 at (0,0), 4 steps: columns of 100px.
local function stepper(props)
    local ctx = newCtx()
    props = props or {}
    props.steps = props.steps or { "A", "B", "C", "D" }
    props.x, props.y, props.w, props.h = 0, 0, 400, 60
    local el = ctx:add(GUI.Stepper.new(props))
    ctx:update(0)
    return ctx, el
end

T["stepper: current comeca em 1, e limitado ao numero de passos"] = function()
    local _, el = stepper()
    A.eq(el:getCurrent(), 1)
    A.truthy(el:isFirst()); A.falsy(el:isLast())
    local _, el2 = stepper({ current = 99 })
    A.eq(el2:getCurrent(), 4); A.truthy(el2:isLast())
end

T["stepper: next/prev/setCurrent emitem change com index e item"] = function()
    local _, el = stepper()
    local c = counter(el, "change")
    A.truthy(el:next()); A.eq(c.n, 1); A.eq(c.last.index, 2); A.eq(c.last.item, "B")
    A.truthy(el:prev()); A.eq(el:getCurrent(), 1)
    A.falsy(el:prev()); A.eq(c.n, 2) -- already at the first step: no change
    el:setCurrent(3, true); A.eq(c.n, 2); A.eq(el:getCurrent(), 3)
    el:setCurrent(50); A.eq(el:getCurrent(), 4)
end

T["stepper: clickable='completed' so volta; 'all' vai para qualquer passo; false ignora"] = function()
    local ctx, el = stepper({ current = 2 })
    click(ctx, 350, 10)           -- step 4 (future): ignored
    A.eq(el:getCurrent(), 2)
    click(ctx, 50, 10)            -- step 1 (completed)
    A.eq(el:getCurrent(), 1)

    local ctx2, free = stepper({ clickable = "all" })
    click(ctx2, 350, 10)
    A.eq(free:getCurrent(), 4)

    local ctx3, fixed = stepper({ clickable = false, current = 3 })
    click(ctx3, 50, 10)
    A.eq(fixed:getCurrent(), 3)
    A.falsy(fixed.focusable)
end

T["stepper: setas do teclado respeitam clickable"] = function()
    local ctx, el = stepper({ current = 2 })
    click(ctx, 150, 10) -- focuses on the current step (still 2)
    ctx:keypressed("right", "right", false); A.eq(el:getCurrent(), 2) -- cannot jump ahead
    ctx:keypressed("left", "left", false); A.eq(el:getCurrent(), 1)
end

T["stepper: setSteps reajusta current; desenha com passo de erro sem falhar"] = function()
    local ctx, el = stepper({ current = 4, steps = { "A", { text = "B", error = true }, "C", "D" } })
    ctx:draw()
    el:setSteps({ "A", "B" })
    A.eq(el:getCurrent(), 2)
    el:setSteps({})
    ctx:update(0); ctx:draw()
    for _, theme in ipairs({ "classic", "dark", "light" }) do
        local c = GUI.new({ width = 200, height = 100, theme = theme })
        c:add(GUI.Stepper.new({ x = 0, y = 0, w = 200, h = 50, steps = { "A", "B", "C" }, current = 2 }))
        c:update(0); c:draw()
    end
end

-- Breadcrumb -----------------------------------------------------------------------------------------

local function crumb(props)
    local ctx = newCtx()
    props = props or {}
    props.items = props.items or { "Home", "Projects", "App" }
    props.x, props.y, props.w, props.h = 0, 0, props.w or 400, 24
    local el = ctx:add(GUI.Breadcrumb.new(props))
    ctx:update(0)
    return ctx, el
end

T["breadcrumb: clicar num item anterior emite select; o atual nao"] = function()
    local ctx, el = crumb()
    local c = counter(el, "select")
    local cells = el:_layout()
    local home = cells[1]
    click(ctx, home.x + home.w / 2, 10)
    A.eq(c.n, 1); A.eq(c.last.index, 1); A.eq(c.last.item, "Home")
    local last = cells[#cells]
    click(ctx, last.x + last.w / 2, 10)
    A.eq(c.n, 1)
end

T["breadcrumb: push, pop e navigateTo alteram o caminho"] = function()
    local _, el = crumb()
    el:push("File")
    A.eq(#el.items, 4)
    A.eq(el:pop(), "File")
    el:navigateTo(1)
    A.eq(#el.items, 1); A.eq(el.items[1], "Home")
    el:setItems({ "a", "b" })
    A.eq(#el.items, 2)
end

T["breadcrumb: colapsa os itens do meio quando nao cabe"] = function()
    local items = { "Home", "Projects", "love-gui", "widgets", "examples", "showcase.lua" }
    local _, wide = crumb({ items = items, w = 2000 })
    local cells = wide:_layout()
    A.eq(#cells, 6)

    local _, narrow = crumb({ items = items, w = 200 })
    local cells2 = narrow:_layout()
    A.truthy(#cells2 < 6)
    A.eq(cells2[1].index, 1)                  -- first stays
    A.eq(cells2[2].index, 0)                  -- collapsed cell
    A.eq(cells2[#cells2].index, 6)            -- current stays
    local last = cells2[#cells2]
    A.truthy(last.x + last.w <= 200 + 0.5)
end

T["breadcrumb: teclado (Left/Right movem o foco, Enter ativa)"] = function()
    local ctx, el = crumb({ items = { "A", "B", "C", "D" } })
    local c = counter(el, "select")
    el:focus()
    ctx:keypressed("right", "right", false); A.eq(el.focusIndex, 1)
    ctx:keypressed("right", "right", false); A.eq(el.focusIndex, 2)
    ctx:keypressed("return", "return", false)
    A.eq(c.n, 1); A.eq(c.last.index, 2); A.eq(c.last.item, "B")
    ctx:keypressed("right", "right", false); A.eq(el.focusIndex, 3)
    ctx:keypressed("right", "right", false); A.eq(el.focusIndex, 3) -- the current item (4) is not selectable
    ctx:keypressed("left", "left", false); A.eq(el.focusIndex, 2)
end

T["breadcrumb: desenha sem erro nos temas embutidos e sem itens"] = function()
    for _, theme in ipairs({ "classic", "dark", "light" }) do
        local ctx = GUI.new({ width = 300, height = 100, theme = theme })
        ctx:add(GUI.Breadcrumb.new({ x = 0, y = 0, w = 300, h = 24, items = { "A", "B", { text = "C" } } }))
        ctx:add(GUI.Breadcrumb.new({ x = 0, y = 40, w = 300, h = 24 }))
        ctx:update(0); ctx:draw()
    end
end

-- DSL -------------------------------------------------------------------------------------------------

T["dsl: Dial, Stepper e Breadcrumb sao criados pelo nome do tipo"] = function()
    local ctx = newCtx()
    local root = ctx:build({
        type = "Container", w = 300, h = 200,
        children = {
            { type = "Dial", id = "d", min = 0, max = 10, value = 4 },
            { type = "Stepper", id = "s", steps = { "A", "B" }, current = 2 },
            { type = "Breadcrumb", id = "b", items = { "x", "y" } },
        },
    })
    A.truthy(root)
    local found = 0
    for _, el in ipairs(root.children or {}) do
        if el.styleName == "dial" or el.styleName == "stepper" or el.styleName == "breadcrumb" then found = found + 1 end
    end
    A.eq(found, 3)
end

return T
