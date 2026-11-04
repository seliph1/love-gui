---@diagnostic disable
local Element = require("love-gui.core.element")
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")

local Flex, Grid, Anchors, Absolute = GUI.layout.Flex, GUI.layout.Grid, GUI.layout.Anchors, GUI.layout.Absolute

local T = {}

-- 0/nil = size not declared (can be stretched). Size keys in `lp` (width/height/minW...) go on the element.
local SIZE = { width = "w", height = "h", minW = "minW", maxW = "maxW", minH = "minH", maxH = "maxH" }
local function box(w, h, lp)
    local props = { w = (w and w ~= 0) and w or nil, h = (h and h ~= 0) and h or nil }
    local rest
    for k, v in pairs(lp or {}) do
        if SIZE[k] then props[SIZE[k]] = v else rest = rest or {}; rest[k] = v end
    end
    props.layoutProps = rest
    return Element.new(props)
end

-- Element with an intrinsic size that is NOT declared (like a class default): the layout may stretch it.
local function soft(w, h, lp)
    local e = box(w, h, lp)
    e._declW, e._declH = nil, nil
    return e
end

local function bounds(el) return { el.x, el.y, el.w, el.h } end

local function eqb(el, x, y, w, h)
    local b = bounds(el)
    A.eq(b[1], x, "x"); A.eq(b[2], y, "y"); A.eq(b[3], w, "w"); A.eq(b[4], h, "h")
end

T["flex: cabeçalho, conteúdo e rodapé se reorganizam ao redimensionar"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local root = ctx.root
    root:setLayout(Flex.new({ direction = "column" }))
    local header, content, footer = box(0, 30), box(0, 0, { grow = 1 }), box(0, 20)
    root:add(header); root:add(content); root:add(footer)
    ctx:layout()
    eqb(header, 0, 0, 400, 30)
    eqb(content, 0, 30, 400, 250)
    eqb(footer, 0, 280, 400, 20)

    ctx:resize(200, 500)
    ctx:layout()
    eqb(header, 0, 0, 200, 30)
    eqb(content, 0, 30, 200, 450)
    eqb(footer, 0, 480, 200, 20)

    -- Going back to the original size reproduces the result (no drift of the base size).
    ctx:resize(400, 300)
    ctx:layout()
    eqb(content, 0, 30, 400, 250)
end

T["flex: layout não deixa o contexto sujo (sem relayout perpétuo)"] = function()
    local ctx = GUI.new({ width = 100, height = 100 })
    ctx.root:setLayout(Flex.new({}))
    ctx.root:add(box(10, 10, { grow = 1 }))
    ctx:layout()
    A.falsy(ctx.needsLayout)
    A.falsy(ctx.root._layoutDirty)
    ctx:layout()
    A.falsy(ctx.root.children[1]._layoutDirty)
end

T["flex: grow proporcional, gap, padding e margin"] = function()
    local c = box(210, 50)
    c:setLayout(Flex.new({ gap = 10, padding = 5 }))
    local a = box(0, 0, { grow = 1 })
    local b = box(0, 0, { grow = 2, margin = { left = 0, right = 0 } })
    c:add(a); c:add(b)
    c:layout()
    -- available: 210 - 10 (padding) - 10 (gap) = 190 → 63.33 / 126.67
    eqb(a, 5, 5, 63, 40)
    eqb(b, 78, 5, 127, 40)
end

T["flex: shrink respeita o mínimo"] = function()
    local c = box(100, 20)
    c:setLayout(Flex.new({}))
    local a, b = box(80, 0), box(80, 0, { minW = 70 })
    c:add(a); c:add(b)
    c:layout()
    -- 60 short: b locks at 70 (loses 10), a absorbs the rest (50)
    eqb(b, 30, 0, 70, 20)
    eqb(a, 0, 0, 30, 20)
end

T["flex: grow respeita o máximo e redistribui"] = function()
    local c = box(300, 20)
    c:setLayout(Flex.new({}))
    local a, b = box(0, 0, { grow = 1, maxW = 50 }), box(0, 0, { grow = 1 })
    c:add(a); c:add(b)
    c:layout()
    eqb(a, 0, 0, 50, 20)
    eqb(b, 50, 0, 250, 20)
end

T["flex: justify e align"] = function()
    local c = box(100, 100)
    c:setLayout(Flex.new({ justify = "center", align = "center" }))
    local a = box(20, 20)
    c:add(a)
    c:layout()
    eqb(a, 40, 40, 20, 20)

    c:setLayout(Flex.new({ justify = "between", align = "end" }))
    local b = box(10, 10)
    c:add(b)
    c:layout()
    eqb(a, 0, 80, 20, 20)
    eqb(b, 90, 90, 10, 10)
end

T["flex: align stretch não altera quem declara tamanho cruzado"] = function()
    local c = box(100, 100)
    c:setLayout(Flex.new({}))
    local a, b = box(10, 10, { height = 30 }), box(10, 0)
    c:add(a); c:add(b)
    c:layout()
    A.eq(a.h, 30)
    A.eq(b.h, 100)
end

T["flex: filhos invisíveis são ignorados"] = function()
    local c = box(100, 20)
    c:setLayout(Flex.new({}))
    local a, b = box(30, 10), box(30, 10)
    c:add(a); c:add(b)
    a:setVisible(false)
    c:layout()
    A.eq(b.x, 0)
end

T["flex: container vazio e dimensões-limite"] = function()
    local c = box(0, 0)
    c:setLayout(Flex.new({ gap = 5, padding = 3 }))
    c:layout() -- no children: must not fail
    A.eq(#c.children, 0)

    local a = box(50, 50)
    c:add(a) -- 0x0 container: no negative sizes
    c:layout()
    A.truthy(a.w >= 0 and a.h >= 0)
    A.eq(a.h, 50) -- declared height is not squeezed by the cross axis
end

T["auto: container mede o conteúdo e o pai respeita"] = function()
    local root = box(500, 500)
    root:setLayout(Flex.new({ gap = 10 }))
    local inner = box(0, 0, { width = "auto", height = "auto" })
    inner:setLayout(Flex.new({ direction = "column", gap = 2, padding = 4 }))
    inner:add(box(40, 10)); inner:add(box(60, 20))
    local after = box(30, 0)
    root:add(inner); root:add(after)
    root:layout()
    -- inner: width 60+8, height 10+2+20+8 (declared height "auto": does not stretch)
    eqb(inner, 0, 0, 68, 40)
    eqb(after, 78, 0, 30, 500)
end

T["auto: container sem filhos mede só o padding"] = function()
    local c = box(0, 0, { width = "auto", height = "auto" })
    c:setLayout(Flex.new({ padding = 6 }))
    local w, h = c:getPreferredSize()
    A.eq(w, 12); A.eq(h, 12)
end

T["min/max limitam o tamanho preferido"] = function()
    local a = box(10, 10, { minW = 20, maxH = 5 })
    local w, h = a:getPreferredSize()
    A.eq(w, 20); A.eq(h, 5)
    local b = box(0, 0, { width = 100, maxW = 60, minW = 80 })
    A.eq((b:getPreferredSize()), 80) -- minimum wins over the maximum
end

T["grid: colunas fixas, auto e fr, com gap e padding"] = function()
    local c = box(200, 100)
    c:setLayout(Grid.new({ columns = { 50, "auto", "1fr" }, rows = { 20, "1fr" }, gap = 10, padding = 5 }))
    local cells = {}
    for i = 1, 6 do cells[i] = box(i == 2 and 30 or 0, 0) end
    for _, e in ipairs(cells) do c:add(e) end
    c:layout()
    -- columns: 50, 30 (auto), fr = 190 - 80 - 20 = 80 ; rows: 20, fr = 90 - 20 - 10 = 60
    eqb(cells[1], 5, 5, 50, 20)
    eqb(cells[2], 65, 5, 30, 20)
    eqb(cells[3], 105, 5, 90, 20)
    eqb(cells[4], 5, 35, 50, 60)
    eqb(cells[6], 105, 35, 90, 60)
end

T["grid: posição explícita e span"] = function()
    local c = box(100, 100)
    c:setLayout(Grid.new({ columns = { "1fr", "1fr" }, rows = { "1fr", "1fr" } }))
    local wide = box(0, 0, { row = 1, col = 1, colSpan = 2 })
    local low = box(0, 0, { row = 2, col = 2 })
    local auto = box(0, 0)
    c:add(wide); c:add(low); c:add(auto)
    c:layout()
    eqb(wide, 0, 0, 100, 50)
    eqb(low, 50, 50, 50, 50)
    eqb(auto, 0, 50, 50, 50) -- first free cell
end

T["grid: item sem posição preenche buraco deixado por um span"] = function()
    local c = box(30, 20)
    c:setLayout(Grid.new({ columns = { "1fr", "1fr", "1fr" }, rows = { 10, 10 } }))
    local a, wide, b = box(0, 0), box(0, 0, { colSpan = 3 }), box(0, 0)
    c:add(a); c:add(wide); c:add(b)
    c:layout()
    eqb(a, 0, 0, 10, 10)
    eqb(wide, 0, 10, 30, 10) -- does not fit on row 1 (it already has `a`)
    eqb(b, 10, 0, 10, 10)    -- takes the hole on row 1
end

T["grid: muitas células sem posição seguem a ordem de leitura"] = function()
    local cols = {}
    for i = 1, 10 do cols[i] = 10 end
    local c = box(100, 2000)
    c:setLayout(Grid.new({ columns = cols, rows = {}, rowGap = 1 }))
    local cells = {}
    for i = 1, 1000 do cells[i] = box(0, 5); c:add(cells[i]) end
    c:layout()
    eqb(cells[1], 0, 0, 10, 5)
    eqb(cells[10], 90, 0, 10, 5)
    eqb(cells[11], 0, 6, 10, 5)
    eqb(cells[1000], 90, 99 * 6, 10, 5)
end

T["grid: container vazio e alinhamento na célula"] = function()
    local c = box(100, 100)
    c:setLayout(Grid.new({ columns = { "1fr" }, rows = { "1fr" } }))
    c:layout()
    local a = box(20, 10, { halign = "center", valign = "end" })
    c:add(a)
    c:layout()
    eqb(a, 40, 90, 20, 10)
    local w, h = c:getPreferredSize()
    A.eq(w, 100) -- without "auto": requested size
end

T["grid: medição em modo auto"] = function()
    local c = box(0, 0, { width = "auto", height = "auto" })
    c:setLayout(Grid.new({ columns = { "auto", "1fr" }, gap = 4 }))
    c:add(box(10, 5)); c:add(box(20, 8)); c:add(box(10, 12))
    local w, h = c:getPreferredSize()
    A.eq(w, 10 + 4 + 20)
    A.eq(h, 8 + 4 + 12)
end

T["anchors: esticar, ancorar à direita e sem âncora"] = function()
    local c = box(200, 100)
    c:setLayout(Anchors.new({}))
    local stretch = box(0, 0, { anchors = { left = 10, right = 20, top = 5, bottom = 5 } })
    local corner = box(30, 20, { anchors = { right = 4, bottom = 6 } })
    local free = box(15, 15)
    free.x, free.y = 7, 8
    c:add(stretch); c:add(corner); c:add(free)
    c:layout()
    eqb(stretch, 10, 5, 170, 90)
    eqb(corner, 166, 74, 30, 20)
    eqb(free, 7, 8, 15, 15)

    c:setSize(100, 50)
    c:layout()
    eqb(stretch, 10, 5, 70, 40)
    eqb(corner, 66, 24, 30, 20)
end

T["absoluto: mantém posições e mede o envelope"] = function()
    local c = box(100, 100, nil)
    c:setLayout(Absolute.new({}))
    local a = box(10, 10)
    a.x, a.y = 5, 6
    c:add(a)
    c:layout()
    eqb(a, 5, 6, 10, 10)
    local w, h = c.layoutEngine:measure(c)
    A.eq(w, 15); A.eq(h, 16)
end

T["layouts aninhados com clipping: hit-test respeita a caixa calculada"] = function()
    local ctx = GUI.new({ width = 300, height = 200 })
    ctx.root:setLayout(Flex.new({ direction = "column" }))
    local body = box(0, 0, { grow = 1 })
    body.clipChildren = true
    body:setLayout(Grid.new({ columns = { "1fr", "1fr" }, rows = { "1fr" } }))
    local left, right = box(0, 0), box(0, 0)
    body:add(left); body:add(right)
    ctx.root:add(box(0, 40)); ctx.root:add(body)
    ctx:layout()
    eqb(body, 0, 40, 300, 160)
    eqb(left, 0, 0, 150, 160)
    eqb(right, 150, 0, 150, 160)
    A.eq(ctx:hitTest(10, 50), left)
    A.eq(ctx:hitTest(290, 190), right)
end

T["mudar filho invalida o pai e dispara novo layout"] = function()
    local ctx = GUI.new({ width = 100, height = 100 })
    ctx.root:setLayout(Flex.new({ direction = "column" }))
    local a = box(0, 20)
    ctx.root:add(a)
    ctx:layout()
    A.falsy(ctx.needsLayout)
    a:setSize(0, 60)
    A.truthy(ctx.needsLayout)
    local b = box(0, 10)
    ctx.root:add(b)
    ctx:layout()
    eqb(b, 0, 60, 100, 10)
    a:setHeight(25)
    ctx:layout()
    eqb(b, 0, 25, 100, 10)
end

T["flex coluna: altura que depende da largura (tipo Label wrap) sai certa na primeira passada"] = function()
    -- 300 px of text: 1 row of 10 px if it fits in 300+, otherwise one row per 100 px of width.
    local Wrapper = Element:extend()
    function Wrapper:measureSelf()
        if self.w <= 0 then return 0, 0 end
        return self.w, math.ceil(300 / self.w) * 10
    end
    local c = Element.new({ w = 400, h = 200 })
    c:setLayout(Flex.new({ direction = "column" }))
    -- initial narrow and stale w: before the fix the height was measured with it (30 px tall).
    local label = Wrapper:create({ h = "auto" })
    label.w = 100
    c:add(label)
    c:layout()
    eqb(label, 0, 0, 400, 10)
end

T["flex coluna: cartão aninhado com texto que quebra tem largura e altura certas na primeira passada"] = function()
    local Wrapper = Element:extend()
    function Wrapper:measureSelf()
        if self.w <= 0 then return 0, 0 end
        return self.w, math.ceil(300 / self.w) * 10
    end
    local page = Element.new({ w = 400, h = 300 })
    page:setLayout(Flex.new({ direction = "column", padding = 10 }))
    local card = Element.new({ h = "auto" })
    card:setLayout(Flex.new({ direction = "column", padding = 5 }))
    local text = Wrapper:create({ h = "auto" })
    text.w = 100
    local field = box(0, 20)
    card:add(text); card:add(field)
    page:add(card)
    page:layout()
    eqb(card, 10, 10, 380, 40)  -- 5 + 10 (text on 1 line) + 20 + 5
    eqb(text, 5, 5, 370, 10)
    A.eq(field.w, 370, "filho do cartão esticado")
end

T["flex wrap: quebra em linhas com gap e altura por linha"] = function()
    local c = box(100, 200)
    c:setLayout(Flex.new({ wrap = true, gap = 10, align = "start" }))
    local a, b, d, e = box(40, 10), box(40, 20), box(40, 15), box(40, 5)
    c:add(a); c:add(b); c:add(d); c:add(e)
    c:layout()
    -- 40 + 10 + 40 = 90 fits; the third wraps
    eqb(a, 0, 0, 40, 10)
    eqb(b, 50, 0, 40, 20)
    eqb(d, 0, 30, 40, 15)
    eqb(e, 50, 30, 40, 5)
end

T["flex wrap: sem wrap nada muda e com crossGap separado"] = function()
    local c = box(100, 200)
    c:setLayout(Flex.new({ wrap = "wrap", gap = 5, crossGap = 20, align = "start" }))
    local a, b = box(60, 10), box(60, 10)
    c:add(a); c:add(b)
    c:layout()
    eqb(b, 0, 30, 60, 10)

    local n = box(100, 50)
    n:setLayout(Flex.new({ align = "start" }))
    local x, y = box(80, 10), box(80, 10)
    n:add(x); n:add(y)
    n:layout()
    eqb(y, 50, 0, 50, 10) -- shrinks instead of wrapping
end

T["flex wrap: item maior que a linha fica sozinho e encolhe"] = function()
    local c = box(100, 100)
    c:setLayout(Flex.new({ wrap = true, align = "start" }))
    local a, b = box(150, 10), box(30, 10)
    c:add(a); c:add(b)
    c:layout()
    eqb(a, 0, 0, 100, 10)
    eqb(b, 0, 10, 30, 10)
end

T["flex wrap: grow por linha, stretch na linha e column"] = function()
    local c = box(100, 100)
    c:setLayout(Flex.new({ wrap = true }))
    local a, b, d = soft(60, 10, { grow = 1 }), box(30, 20), soft(30, 10, { grow = 1 })
    c:add(a); c:add(b); c:add(d)
    c:layout()
    -- row 1: a(60) + b(30) = 90; a grows 10. d wraps and takes the whole of row 2
    eqb(a, 0, 0, 70, 20) -- stretch to the row's height (20)
    eqb(b, 70, 0, 30, 20)
    eqb(d, 0, 20, 100, 10)

    local col = box(100, 50)
    col:setLayout(Flex.new({ direction = "column", wrap = true, align = "start" }))
    local p, q, r = box(10, 30), box(20, 30), box(15, 10)
    col:add(p); col:add(q); col:add(r)
    col:layout()
    eqb(p, 0, 0, 10, 30)
    eqb(q, 10, 0, 20, 30) -- does not fit under p (60 > 50): new column
    eqb(r, 10, 30, 15, 10)
end

T["flex wrap: alignContent, container vazio e altura automática"] = function()
    local c = box(100, 100)
    c:setLayout(Flex.new({ wrap = true, align = "start", alignContent = "end" }))
    c:layout() -- empty does not wrap
    local a, b = box(60, 10), box(60, 10)
    c:add(a); c:add(b)
    c:layout()
    eqb(a, 0, 80, 60, 10)
    eqb(b, 0, 90, 60, 10)

    local m = box(100, 0)
    m:setLayout(Flex.new({ wrap = true, gap = 4, padding = 2 }))
    m:add(box(60, 10)); m:add(box(60, 10)); m:add(box(30, 10))
    local w, h = m.layoutEngine:measure(m)
    A.eq(w, 98, "largura medida")
    A.eq(h, 2 + 10 + 4 + 10 + 2, "altura: duas linhas") -- 60 | 60+4+30
end

T["atalhos: setLayout por nome e container:flex/grid/anchors/absolute"] = function()
    local el = Element.new({ w = 100, h = 100 })
    A.eq(el:setLayout("flex", { direction = "column", gap = 6 }), el, "encadeável")
    A.truthy(getmetatable(el.layoutEngine) == Flex, "engine Flex")
    A.eq(el.layoutEngine.gap, 6, "opções repassadas")
    el:grid({ columns = 2 })
    A.truthy(getmetatable(el.layoutEngine) == Grid, "engine Grid")
    el:anchors()
    A.truthy(getmetatable(el.layoutEngine) == Anchors, "engine Anchors")
    el:absolute()
    A.truthy(getmetatable(el.layoutEngine) == Absolute, "engine Absolute")
    el:flex({ direction = "row" })
    A.eq(el.layoutEngine.direction, "row")
    A.errors(function() el:setLayout("nope") end, "unknown")
end

T["w/h = \"auto\" na raiz equivale a layoutProps.width/height = \"auto\" (não estica)"] = function()
    local ctx = GUI.new({ width = 400, height = 300 })
    local root = ctx.root
    root:setLayout(Flex.new({ direction = "column" }))
    local a = root:add(Element.new({ w = "auto", h = 10 }))
    local b = root:add(Element.new({ h = 10 }))
    ctx:layout()
    A.eq(a:declaredWidth(), "auto")
    A.eq(a.w, 0, "auto sem conteúdo medido")
    A.eq(b.w, 400, "sem declaração: stretch")
    A.eq(b:declaredWidth(), nil)
end

return T
