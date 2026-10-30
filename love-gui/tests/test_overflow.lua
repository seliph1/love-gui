---@diagnostic disable: need-check-nil, undefined-field
-- Container com `overflow`: rolagem, barras, layout sem compressão, hit-test e clipping.
local GUI = require("love-gui.gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.tests.helpers")

local T = {}

-- Container 100x100 em (10, 20) com Flex em coluna e `n` itens `iw` x 30.
local function column(opts, n, iw)
    local ctx, g = H.newCtx()
    opts.x, opts.y, opts.w, opts.h = 10, 20, 100, 100
    local c = ctx:add(GUI.Container.new(opts))
    c:flex({ direction = "column" })
    local items = {}
    for i = 1, n or 5 do
        items[i] = c:add(GUI.Container.new({ w = iw or 150, h = 30, name = "i" .. i }))
    end
    ctx:layout()
    return ctx, c, items, g
end

T["overflow: sem a propriedade, os itens continuam sendo comprimidos"] = function()
    local _, c, items = column({}, 5)
    A.eq(items[1].w, 100)
    A.eq(items[1].h, 20, "5 x 30 em 100 de altura: encolhem")
    A.eq(c.scrollX, nil)
    A.eq(c._barV, nil, "nenhuma barra é criada")
end

T["overflow auto: conteúdo maior mostra as duas barras e não comprime os filhos"] = function()
    local _, c, items = column({ overflow = "auto" }, 5)
    A.truthy(c._barV.visible); A.truthy(c._barH.visible)
    A.eq(c._viewW, 86); A.eq(c._viewH, 86)
    A.eq(c._contentW, 150); A.eq(c._contentH, 150)
    for i, it in ipairs(items) do
        A.eq(it.w, 150); A.eq(it.h, 30); A.eq(it.y, (i - 1) * 30, "posição relativa preservada")
    end
    local rx, ry = c:getScrollRange()
    A.eq(rx, 64); A.eq(ry, 64)
end

T["overflow auto: conteúdo que cabe não mostra barras"] = function()
    local _, c, items = column({ overflow = "auto" }, 2, 50)
    A.falsy(c._barV.visible); A.falsy(c._barH.visible)
    A.eq(items[1].w, 100, "stretch na largura total")
    A.eq(c:scrollTo(0, 50), false)
    A.eq(c.scrollY, 0)
end

T["overflow scroll: barra sempre visível; overflowX/Y por eixo"] = function()
    local _, c = column({ overflow = "scroll" }, 1, 50)
    A.truthy(c._barV.visible); A.truthy(c._barH.visible)
    local _, c2, items2 = column({ overflowY = "auto", overflowX = "hidden" }, 5, 50)
    A.truthy(c2._barV.visible); A.falsy(c2._barH.visible)
    A.eq(items2[1].w, 86, "largura = área visível (sem a barra)")
    A.eq(c2:scrollTo(10, 20), true)
    A.eq(c2.scrollX, 0, "eixo X não rola"); A.eq(c2.scrollY, 20)
end

T["overflow: scrollTo limita ao intervalo e emite 'scroll'"] = function()
    local _, c = column({ overflow = "auto" }, 5)
    local n, last = 0, nil
    c:on("scroll", function(ev) n = n + 1; last = ev end)
    A.truthy(c:scrollTo(0, 1000))
    A.eq(c.scrollY, 64); A.eq(last.y, 64)
    A.falsy(c:scrollTo(nil, 64), "sem mudança não emite")
    c:scrollBy(-1000, -1000)
    A.eq(c.scrollX, 0); A.eq(c.scrollY, 0)
    A.eq(n, 2)
end

T["overflow: hit-test e posição global acompanham a rolagem"] = function()
    local ctx, c, items = column({ overflow = "auto" }, 5)
    A.eq(ctx:hitTest(30, 25), items[1])
    c:scrollTo(0, 60)
    A.eq(ctx:hitTest(30, 25), items[3], "item 3 (y 60..90) sobe para o topo")
    local gx, gy = items[3]:getGlobalPosition()
    A.eq(gx, 10); A.eq(gy, 20)
    c:scrollTo(30, 0)
    gx = items[1]:getGlobalPosition()
    A.eq(gx, -20)
    A.eq(ctx:hitTest(5, 25), nil, "fora do container")
    A.eq(ctx:hitTest(30, 125), nil, "o que rolou para fora do recorte não recebe mouse")
end

T["overflow: desenho usa a origem deslocada e as barras ficam fixas"] = function()
    local ctx, c, items = column({ overflow = "auto" }, 5)
    local vx, vy = c._barV:getGlobalPosition()
    c:scrollTo(20, 60)
    ctx:draw()
    A.eq(items[3].gx, -10); A.eq(items[3].gy, 20)
    local wx, wy = c._barV:getGlobalPosition()
    A.eq(wx, vx); A.eq(wy, vy)
    A.eq(c._barV.gx, vx)
    A.eq(c.children[#c.children], c._barH, "barras no topo")
end

T["overflow: barras ficam no topo mesmo com filhos adicionados depois"] = function()
    local ctx, c = column({ overflow = "auto" }, 5)
    local extra = c:add(GUI.Container.new({ w = 10, h = 10 }))
    ctx:layout()
    A.eq(c.children[#c.children - 1], c._barV)
    A.eq(c.children[#c.children], c._barH)
    A.truthy(c:indexOf(extra) < c:indexOf(c._barV))
end

T["overflow: roda do mouse rola, Shift+roda rola na horizontal e o limite deixa subir"] = function()
    local ctx, c = column({ overflow = "auto" }, 5)
    ctx:mousemoved(30, 40, 0, 0)
    ctx:wheelmoved(0, -1)
    A.eq(c.scrollY, 40)
    ctx:wheelmoved(0, 1)
    A.eq(c.scrollY, 0)

    local old = GUI.Container.isDown
    GUI.Container.isDown = function(k) return k == "lshift" end
    ctx:wheelmoved(0, -1)
    GUI.Container.isDown = old
    A.eq(c.scrollX, 40); A.eq(c.scrollY, 0)

    -- Rolagem aninhada: no limite do interno, o externo rola.
    local ctx2 = H.newCtx()
    local outer = ctx2:add(GUI.Container.new({ x = 0, y = 0, w = 100, h = 100, overflowY = "auto" }))
    outer:flex({ direction = "column" })
    local inner = outer:add(GUI.Container.new({ overflowY = "auto", layoutProps = { height = 60 } }))
    inner:flex({ direction = "column" })
    for _ = 1, 3 do inner:add(GUI.Container.new({ h = 30 })) end
    outer:add(GUI.Container.new({ h = 80 }))
    ctx2:layout()
    ctx2:mousemoved(10, 10, 0, 0)
    ctx2:wheelmoved(0, -1)
    A.eq(inner.scrollY, 30, "interno rola primeiro (conteúdo 90, visível 60)")
    A.eq(outer.scrollY, 0)
    ctx2:wheelmoved(0, -1)
    A.eq(inner.scrollY, 30, "interno no limite")
    A.eq(outer.scrollY, 40, "o externo assume")
end

T["overflow: alterar o valor da barra rola o conteúdo"] = function()
    local _, c, items = column({ overflow = "auto" }, 5)
    c._barV:setValue(40)
    A.eq(c.scrollY, 40)
    c._barH:setValue(10)
    A.eq(c.scrollX, 10)
    A.eq(items[1].x, 0, "o layout não é alterado pela rolagem")
end

T["overflow: scrollIntoView mostra o item inteiro"] = function()
    local _, c, items = column({ overflow = "auto" }, 5)
    c:scrollIntoView(items[5]) -- y 120..150, visível 86
    A.eq(c.scrollY, 64)
    c:scrollIntoView(items[1])
    A.eq(c.scrollY, 0)
    c:scrollIntoView(items[3]) -- 60..90 passa de 86 por 4
    A.eq(c.scrollY, 4)
    A.falsy(c:scrollIntoView(GUI.Container.new({})), "fora do container")
end

T["overflow: redimensionar para caber remove barras e zera a rolagem"] = function()
    local ctx, c, items = column({ overflow = "auto" }, 5)
    c:scrollTo(30, 50)
    c:setSize(300, 300)
    ctx:layout()
    A.falsy(c._barV.visible); A.falsy(c._barH.visible)
    A.eq(c.scrollX, 0); A.eq(c.scrollY, 0)
    A.eq(items[1].w, 300, "volta a esticar")
    c:setSize(100, 100)
    ctx:layout()
    A.truthy(c._barV.visible)
end

T["overflow: sem engine, o conteúdo é a caixa dos filhos"] = function()
    local ctx = H.newCtx()
    local c = ctx:add(GUI.Container.new({ x = 0, y = 0, w = 100, h = 100, overflow = "auto" }))
    c:add(GUI.Container.new({ x = 200, y = 300, w = 50, h = 40 }))
    ctx:layout()
    A.eq(c._contentW, 250); A.eq(c._contentH, 340)
    A.truthy(c._barV.visible and c._barH.visible)
    c:scrollTo(1000, 1000)
    A.eq(c.scrollX, 250 - 86); A.eq(c.scrollY, 340 - 86)
end

T["overflow: container vazio ou sem tamanho não quebra"] = function()
    local ctx = H.newCtx()
    local c = ctx:add(GUI.Container.new({ w = 0, h = 0, overflow = "auto" }))
    c:flex({})
    ctx:layout()
    A.falsy(c._barV.visible)
    local d = ctx:add(GUI.Container.new({ w = 50, h = 50, overflow = "scroll" }))
    ctx:layout()
    A.truthy(d._barV.visible)
end

T["overflow: desligar com setOverflow volta ao layout normal"] = function()
    local ctx, c, items = column({ overflow = "auto" }, 5)
    c:scrollTo(10, 10)
    c:setOverflow("visible")
    ctx:layout()
    A.eq(c.scrollX, nil)
    A.falsy(c._barV.visible)
    A.eq(items[1].w, 100)
end

return T
