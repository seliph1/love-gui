---@diagnostic disable
-- Box model: borderWidth, padding and margin on the element.
local Element = require("love-gui.core.element")
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")

local T = {}

local function box(w, h, props)
    props = props or {}
    -- 0/nil = size not declared (the layout can stretch it)
    if w and w ~= 0 and props.w == nil then props.w = w end
    if h and h ~= 0 and props.h == nil then props.h = h end
    return Element.new(props)
end

local function eqb(el, x, y, w, h)
    A.eq(el.x, x, "x"); A.eq(el.y, y, "y"); A.eq(el.w, w, "w"); A.eq(el.h, h, "h")
end

T["caixa: getContentRect desconta borda e padding"] = function()
    local el = box(100, 80, { borderWidth = 2, padding = { left = 4, top = 6, right = 8, bottom = 10 } })
    local x, y, w, h = el:getContentRect()
    A.eq(x, 6); A.eq(y, 8); A.eq(w, 100 - 6 - 10); A.eq(h, 80 - 8 - 12)
    local l, t, r, b = el:getInsets()
    A.eq(l, 6); A.eq(t, 8); A.eq(r, 10); A.eq(b, 12)
end

T["caixa: sem borda e padding o conteúdo é a caixa inteira; nunca negativo"] = function()
    local x, y, w, h = box(50, 40):getContentRect()
    A.eq(x, 0); A.eq(y, 0); A.eq(w, 50); A.eq(h, 40)
    local _, _, w2, h2 = box(10, 10, { padding = 20 }):getContentRect()
    A.eq(w2, 0); A.eq(h2, 0)
end

T["caixa: getGlobalContentRect soma a posição global"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local outer = ctx.root:add(box(200, 200, { x = 30, y = 40 }))
    local inner = outer:add(box(100, 100, { x = 10, y = 5, borderWidth = 3, padding = 2 }))
    local x, y, w, h = inner:getGlobalContentRect()
    A.eq(x, 30 + 10 + 5); A.eq(y, 40 + 5 + 5); A.eq(w, 90); A.eq(h, 90)
end

T["caixa: flex usa borda + padding do elemento e a margem do filho"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local p = ctx.root:add(box(200, 100, { borderWidth = 2, padding = 8 }))
    p:setLayout("flex", { direction = "row", gap = 4 })
    local a = p:add(box(30, 0))
    local b = p:add(box(30, 0, { margin = { left = 6 } }))
    ctx:layout()
    eqb(a, 10, 10, 30, 80)
    eqb(b, 10 + 30 + 4 + 6, 10, 30, 80)
end

T["caixa: padding do elemento vence o padding do engine"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local p = ctx.root:add(box(100, 100, { padding = 5 }))
    p:setLayout("flex", { padding = 20 })
    local c = p:add(box(10, 10))
    ctx:layout()
    A.eq(c.x, 5); A.eq(c.y, 5)
end

T["caixa: el.margin tem precedência sobre layoutProps.margin"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local p = ctx.root:add(box(200, 100))
    p:setLayout("flex")
    local c = p:add(box(20, 0, { margin = 3, layoutProps = { margin = 9 } }))
    ctx:layout()
    A.eq(c.x, 3); A.eq(c.y, 3); A.eq(c.h, 100 - 6)
end

T["caixa: grid usa borda, padding e margem"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local p = ctx.root:add(box(100, 100, { borderWidth = 1, padding = 4 }))
    p:setLayout("grid", { columns = { "1fr" }, rows = { "1fr" } })
    local c = p:add(box(0, 0, { margin = 2 }))
    ctx:layout()
    eqb(c, 7, 7, 100 - 10 - 4, 100 - 10 - 4)
end

T["caixa: âncoras respeitam borda, padding e margem"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local p = ctx.root:add(box(100, 100, { borderWidth = 2, padding = 3 }))
    p:setLayout("anchors")
    local c = p:add(box(0, 0, { margin = 1, layoutProps = { anchors = { left = 0, top = 0, right = 0, bottom = 0 } } }))
    ctx:layout()
    eqb(c, 6, 6, 100 - 10 - 2, 100 - 10 - 2)
end

T["caixa: tamanho automático inclui a borda"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local p = ctx.root:add(box(0, 0, { borderWidth = 2, padding = 3, w = "auto", h = "auto" }))
    p:setLayout("flex")
    p:add(box(20, 10))
    ctx.root:setLayout("flex", { align = "start" })
    ctx:layout()
    A.eq(p.w, 30); A.eq(p.h, 20)
end

T["caixa: setters invalidam o layout"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local p = ctx.root:add(box(100, 100))
    p:setLayout("flex")
    local c = p:add(box(10, 10))
    ctx:layout()
    A.eq(c.x, 0)
    p:setPadding(7)
    ctx:layout()
    A.eq(c.x, 7)
    p:setBorderWidth(1)
    ctx:layout()
    A.eq(c.x, 8)
    c:setMargin(2)
    ctx:layout()
    A.eq(c.x, 10)
end

T["caixa: clipChildren recorta dentro da borda (hit-test e clip efetivo)"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local p = ctx.root:add(box(100, 100, { x = 50, y = 50, clipChildren = true, borderWidth = 10 }))
    local kid = p:add(box(100, 100))
    A.eq(ctx.input:hitTest(100, 100), kid, "centro: filho")
    A.eq(ctx.input:hitTest(55, 100), p, "sobre a borda: o pai, não o filho")
    local x, y, w, h = GUI.Debug.effectiveClip(kid)
    A.eq(x, 60); A.eq(y, 60); A.eq(w, 80); A.eq(h, 80)
end

return T
