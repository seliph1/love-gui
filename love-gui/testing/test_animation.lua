---@diagnostic disable
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}

local function near(a, b, msg) A.truthy(math.abs(a - b) < 1e-6, (msg or "") .. " esperado " .. b .. ", obtido " .. a) end

T["interpola número com linear e conclui com onComplete uma vez"] = function()
    local ctx = H.newCtx()
    local obj, done = { v = 0 }, 0
    ctx:animate(obj, { v = 10 }, { duration = 1, easing = "linear", onComplete = function() done = done + 1 end })
    ctx:update(0.25); near(obj.v, 2.5)
    ctx:update(0.25); near(obj.v, 5)
    A.eq(done, 0)
    ctx:update(1); near(obj.v, 10, "sem ultrapassar o fim")
    ctx:update(1)
    A.eq(done, 1, "onComplete roda uma vez")
    A.eq(ctx.animator:count(), 0, "tween concluído é removido")
end

T["delay adia o início e duração 0 aplica imediatamente"] = function()
    local ctx = H.newCtx()
    local o = { v = 0 }
    ctx:animate(o, { v = 4 }, { duration = 1, delay = 0.5, easing = "linear" })
    ctx:update(0.4); A.eq(o.v, 0)
    ctx:update(0.6); near(o.v, 2)
    local p = { v = 0 }
    ctx:animate(p, { v = 7 }, { duration = 0 })
    ctx:update(0); A.eq(p.v, 7)
end

T["cores interpolam por componente sem mutar a tabela original"] = function()
    local ctx = H.newCtx()
    local shared = { 0, 0, 0 }
    local o = { bg = shared }
    ctx:animate(o, { bg = { 1, 1, 1, 0.5 } }, { duration = 1, easing = "linear" })
    ctx:update(0.5)
    near(o.bg[1], 0.5); near(o.bg[4], 0.75, "alfa ausente conta como 1")
    A.eq(shared[1], 0, "tabela original intacta")
    ctx:update(1); near(o.bg[4], 0.5)
end

T["cancel mantém o valor atual sem onComplete; finish pula ao fim"] = function()
    local ctx = H.newCtx()
    local a, b, calls = { v = 0 }, { v = 0 }, 0
    local cb = function() calls = calls + 1 end
    local ta = ctx:animate(a, { v = 10 }, { duration = 1, easing = "linear", onComplete = cb })
    local tb = ctx:animate(b, { v = 10 }, { duration = 1, easing = "linear", onComplete = cb })
    ctx:update(0.5)
    ta:cancel(); tb:finish()
    A.eq(b.v, 10); A.eq(calls, 1)
    ctx:update(1)
    near(a.v, 5, "cancelado não avança"); A.eq(calls, 1)
    tb:finish(); A.eq(calls, 1, "finish repetido é inofensivo")
end

T["nova animação da mesma propriedade substitui a anterior"] = function()
    local ctx = H.newCtx()
    local o, first = { v = 0, w = 0 }, 0
    ctx:animate(o, { v = 10, w = 10 }, { duration = 1, easing = "linear", onComplete = function() first = first + 1 end })
    ctx:animate(o, { v = 0 }, { duration = 1, easing = "linear" })
    ctx:update(1)
    near(o.v, 0); near(o.w, 10, "propriedade não substituída segue")
    A.eq(first, 1)
end

T["destruir o elemento descarta suas animações sem callback"] = function()
    local ctx = H.newCtx()
    local el = GUI.Element.new({ w = 10, h = 10 })
    ctx:add(el)
    local called = false
    el:animate({ x = 100 }, { duration = 1, onComplete = function() called = true end })
    A.eq(ctx.animator:count(), 1)
    el:destroy()
    A.eq(ctx.animator:count(), 0)
    ctx:update(2)
    A.falsy(called)
    A.eq(ctx.animator.tweens[1], nil, "sem tarefas órfãs")
end

T["x/y/w/h passam por setPosition/setSize e invalidam o layout"] = function()
    local ctx = H.newCtx()
    local el = GUI.Element.new({ x = 0, y = 0, w = 10, h = 10 })
    ctx:add(el)
    ctx:update(0)
    el:animate({ x = 100, w = 50 }, { duration = 1, easing = "linear" })
    ctx:update(0.5)
    near(el.x, 50); near(el.w, 30); A.eq(el.y, 0)
    A.truthy(ctx.needsLayout or el._layoutDirty == false, "layout tratado no mesmo quadro")
    ctx:update(1)
    A.eq(el.x, 100); A.eq(el.w, 50)
end

T["onComplete pode iniciar outra animação"] = function()
    local ctx = H.newCtx()
    local o = { v = 0 }
    ctx:animate(o, { v = 1 }, { duration = 0.1, easing = "linear", onComplete = function()
        ctx:animate(o, { v = 5 }, { duration = 0.1, easing = "linear" })
    end })
    ctx:update(0.1); near(o.v, 1); A.eq(ctx.animator:count(), 1)
    ctx:update(0.1); near(o.v, 5); A.eq(ctx.animator:count(), 0)
end

T["easing inválido e alvo não numérico são rejeitados"] = function()
    local ctx = H.newCtx()
    A.errors(function() ctx:animate({ v = 0 }, { v = 1 }, { easing = "nada" }) end, "easing")
    A.errors(function() ctx:animate({ v = "a" }, { v = 1 }) end, "numérico")
end

T["easings começam em 0 e terminam em 1"] = function()
    for name, f in pairs(GUI.Animation.easings) do
        near(f(0), 0, name); near(f(1), 1, name)
    end
end

T["opacity multiplica o alfa do elemento e descendentes e é restaurada"] = function()
    local ctx, g = H.newCtx()
    local parent = GUI.Container.new({ x = 0, y = 0, w = 100, h = 100, opacity = 0.5 })
    local child = GUI.Container.new({ x = 0, y = 0, w = 10, h = 10, opacity = 0.5 })
    parent:add(child)
    local sibling = GUI.Container.new({ x = 100, y = 0, w = 10, h = 10 })
    local seen = {}
    for name, el in pairs({ parent = parent, child = child, sibling = sibling }) do
        el.drawSelf = function(_, r) seen[name] = r.alpha end
    end
    ctx:add(parent); ctx:add(sibling)
    ctx:update(0)
    ctx:draw()
    near(seen.parent, 0.5); near(seen.child, 0.25); near(seen.sibling, 1, "irmão não afetado")
    local r = ctx:getRenderer()
    near(r.alpha, 1, "alfa restaurado")
    -- cores desenhadas saem com alfa multiplicado
    r:begin(); r.alpha = 0.5; r:rect(0, 0, 1, 1, { 1, 0, 0, 0.5 }); r:finish()
    near(g.color[4], 1, "finish restaura a cor do chamador")
end

T["opacity 0 não desenha o elemento"] = function()
    local ctx = H.newCtx()
    local el = GUI.Container.new({ w = 10, h = 10, opacity = 0 })
    local drew = false
    el.drawSelf = function() drew = true end
    ctx:add(el); ctx:update(0); ctx:draw()
    A.falsy(drew)
end

return T
