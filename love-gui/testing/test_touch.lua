---@diagnostic disable
-- Tests for Touch, Multi-touch, Pinch-to-zoom and Inertial Scroll with Overscroll Bounce.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}
local newCtx = H.newCtx

local function near(a, b, tol)
    tol = tol or 1e-4
    A.truthy(math.abs(a - b) <= tol, ("%s != %s (tol %s)"):format(a, b, tol))
end

T["touch: rastreamento de toques múltiplos e eventos básicos"] = function()
    local ctx = newCtx()
    local log = {}
    local b1 = GUI.Button.new({ x = 10, y = 10, w = 80, h = 40, text = "B1" })
    local b2 = GUI.Button.new({ x = 100, y = 10, w = 80, h = 40, text = "B2" })
    b1:on("touchpressed", function(ev) log[#log + 1] = "b1:" .. ev.id end)
    b2:on("touchpressed", function(ev) log[#log + 1] = "b2:" .. ev.id end)
    ctx:add(b1); ctx:add(b2)
    ctx:update(0)

    -- Touch on B1 with finger 1
    ctx:touchpressed("finger1", 20, 20, 0, 0, 1)
    A.eq(ctx.touch.count, 1)

    -- Touch on B2 with finger 2
    ctx:touchpressed("finger2", 120, 20, 0, 0, 1)
    A.eq(ctx.touch.count, 2)
    A.eq(table.concat(log, ","), "b1:finger1,b2:finger2")

    ctx:touchreleased("finger1", 20, 20, 0, 0, 1)
    A.eq(ctx.touch.count, 1)
    ctx:touchreleased("finger2", 120, 20, 0, 0, 1)
    A.eq(ctx.touch.count, 0)
end

T["touch: dois toques geram evento de pinch com fator de escala"] = function()
    local ctx = newCtx()
    local pinchData = nil
    local p = GUI.Container.new({ x = 0, y = 0, w = 300, h = 300 })
    p:on("pinch", function(ev) pinchData = ev end)
    ctx:add(p)
    ctx:update(0)

    -- Touch finger 1 at (100, 150) and finger 2 at (200, 150) -> dist = 100
    ctx:touchpressed(1, 100, 150, 0, 0)
    ctx:touchpressed(2, 200, 150, 0, 0)

    -- Move fingers apart: finger 1 at (80, 150), finger 2 at (220, 150) -> dist = 140
    ctx:touchmoved(1, 80, 150, -20, 0)
    ctx:touchmoved(2, 220, 150, 20, 0)

    A.truthy(pinchData, "evento pinch disparado")
    A.truthy(pinchData.scale > 1, "scale reflete ampliação")
    near(pinchData.factor, 1.4, 0.05)

    ctx:touchreleased(1, 80, 150, 0, 0)
    ctx:touchreleased(2, 220, 150, 0, 0)
end

T["touch: pinch-to-zoom no GraphEditor altera o zoom e o pan"] = function()
    local ctx = newCtx()
    local ge = GUI.GraphEditor.new({ x = 0, y = 0, w = 400, h = 300 })
    ctx:add(ge)
    ctx:update(0)

    local initialZoom = ge.zoom

    -- Simulate two touches pinching outward on the GraphEditor
    ctx:touchpressed(1, 150, 150, 0, 0)
    ctx:touchpressed(2, 250, 150, 0, 0)

    ctx:touchmoved(1, 100, 150, -50, 0)
    ctx:touchmoved(2, 300, 150, 50, 0)

    A.truthy(ge.zoom > initialZoom, "zoom do GraphEditor aumentou com pinch")

    ctx:touchreleased(1, 100, 150, 0, 0)
    ctx:touchreleased(2, 300, 150, 0, 0)
end

T["touch: Image com zoomable suporta pinch-to-zoom, pan e duplo-toque"] = function()
    local ctx = newCtx()
    local img = GUI.ImageViewer.new({ x = 0, y = 0, w = 200, h = 200 })
    ctx:add(img)
    ctx:update(0)

    A.eq(img.zoom, 1)

    -- Pinch zoom
    ctx:touchpressed(1, 80, 100, 0, 0)
    ctx:touchpressed(2, 120, 100, 0, 0)
    ctx:touchmoved(1, 60, 100, -20, 0)
    ctx:touchmoved(2, 140, 100, 20, 0)

    A.truthy(img.zoom > 1.5, "zoom da imagem aumentou com pinch")

    ctx:touchreleased(1, 60, 100, 0, 0)
    ctx:touchreleased(2, 140, 100, 0, 0)

    -- Reset zoom
    img:resetZoom()
    A.eq(img.zoom, 1)

    -- Double-click / double-tap toggles zoom
    ctx:mousepressed(100, 100, 1, true, 2)
    A.truthy(img.zoom >= 2.0, "duplo-toque ativa zoom de 2x")

    ctx:mousepressed(100, 100, 1, true, 2)
    A.eq(img.zoom, 1, "segundo duplo-toque reseta zoom")
end

T["touch: rolagem com o dedo no Container atualiza o scroll"] = function()
    local ctx = newCtx()
    local c = GUI.Container.new({ x = 0, y = 0, w = 200, h = 200, overflow = "auto" })
    local inner = GUI.Button.new({ x = 0, y = 0, w = 200, h = 600 })
    c:add(inner)
    ctx:add(c)
    ctx:update(0)

    A.eq(c.scrollY or 0, 0)

    -- Touch down at (100, 150)
    ctx:touchpressed(1, 100, 150, 0, 0)

    -- Drag finger up to (100, 50) -> delta = -100px -> scroll down by 100px
    ctx:touchmoved(1, 100, 50, 0, -100)

    A.truthy((c.scrollY or 0) > 0, "Container rolou com o arrasto do dedo")
    near(c.scrollY or 0, 100, 2)

    ctx:touchreleased(1, 100, 50, 0, 0)
end

T["touch: overscroll bounce com resistência e retorno elástico"] = function()
    local ctx = newCtx()
    local c = GUI.Container.new({ x = 0, y = 0, w = 200, h = 200, overflow = "auto" })
    local inner = GUI.Button.new({ x = 0, y = 0, w = 200, h = 600 })
    c:add(inner)
    ctx:add(c)
    ctx:update(0)

    A.eq(c.scrollY or 0, 0)

    -- Touch down and drag down beyond the top limit (overscroll)
    ctx:touchpressed(1, 100, 50, 0, 0)
    -- Finger moves down by 80px (dragging down at top edge)
    ctx:touchmoved(1, 100, 130, 0, 80)

    -- Resistance was applied: scrollY is negative (overscroll)
    A.truthy((c.scrollY or 0) < 0, "overscroll negativo permitido com resistência elástica")
    A.truthy((c.scrollY or 0) > -20, "elasticidade calibrada e sem exagero")
    near(c.scrollY or 0, -11.2, 1)

    -- Release touch: initiates spring bounce-back
    ctx:touchreleased(1, 100, 130, 0, 0)

    -- Over subsequent frames, spring pulls scrollY back to 0
    for _ = 1, 40 do
        ctx:update(0.016)
    end

    near(c.scrollY or 0, 0, 0.5, "mola elástica recuperou a rolagem de volta ao limite 0")
end

T["touch: rolagem horizontal com o dedo e overscroll bounce horizontal"] = function()
    local ctx = newCtx()
    local c = GUI.Container.new({ x = 0, y = 0, w = 100, h = 100, overflow = "auto" })
    local inner = GUI.Button.new({ x = 0, y = 0, w = 500, h = 100 })
    c:add(inner)
    ctx:add(c)
    ctx:update(0)

    A.eq(c.scrollX or 0, 0)

    -- Drag finger left -> scrolls right
    ctx:touchpressed(1, 80, 50, 0, 0)
    ctx:touchmoved(1, 20, 50, -60, 0)
    A.truthy((c.scrollX or 0) > 0, "Container rolou horizontalmente com o dedo")
    near(c.scrollX or 0, 60, 2)
    ctx:touchreleased(1, 20, 50, 0, 0)

    -- Drag finger right at left edge -> horizontal overscroll
    ctx:touchpressed(1, 20, 50, 0, 0)
    ctx:touchmoved(1, 100, 50, 80, 0)
    ctx:touchreleased(1, 100, 50, 0, 0)

    for _ = 1, 40 do
        ctx:update(0.016)
    end
    near(c.scrollX or 0, 0, 0.5, "mola horizontal recuperou scrollX de volta ao limite 0")
end

T["touch: Container com overscrollBounce = false restringe rigidamente ao intervalo"] = function()
    local ctx = newCtx()
    local c = GUI.Container.new({ x = 0, y = 0, w = 200, h = 200, overflow = "auto" })
    c.overscrollBounce = false
    local inner = GUI.Button.new({ x = 0, y = 0, w = 200, h = 600 })
    c:add(inner)
    ctx:add(c)
    ctx:update(0)

    ctx:touchpressed(1, 100, 50, 0, 0)
    ctx:touchmoved(1, 100, 150, 0, 100) -- drag down past top
    A.eq(c.scrollY or 0, 0, "sem bounce, scrollY fica rigidamente clamped em 0")
    ctx:touchreleased(1, 100, 150, 0, 0)
end

T["touch: não ocorre rolagem nem elasticidade em eixos sem transbordamento"] = function()
    local ctx = newCtx()
    -- Container vertical (maxX == 0, maxY > 0)
    local c = GUI.Container.new({ x = 0, y = 0, w = 200, h = 200, overflow = "auto" })
    local inner = GUI.Button.new({ x = 0, y = 0, w = 180, h = 600 })
    c:add(inner)
    ctx:add(c)
    ctx:update(0)

    local maxX, maxY = c:getScrollRange()
    A.eq(maxX, 0, "maxX é 0")
    A.truthy(maxY > 0, "maxY > 0")

    -- Arrastar horizontalmente para a direita e para a esquerda
    ctx:touchpressed(1, 100, 100, 0, 0)
    ctx:touchmoved(1, 160, 100, 60, 0)
    A.eq(c.scrollX or 0, 0, "scrollX permanece 0 ao arrastar para a direita")

    ctx:touchmoved(1, 20, 100, -80, 0)
    A.eq(c.scrollX or 0, 0, "scrollX permanece 0 ao arrastar para a esquerda")

    -- Arrastar diagonalmente: apenas Y deve se mover
    ctx:touchmoved(1, 40, 50, 0, -50)
    A.eq(c.scrollX or 0, 0, "scrollX permanece 0 em movimento diagonal")
    A.truthy((c.scrollY or 0) > 0, "scrollY rolou com o componente vertical")
    ctx:touchreleased(1, 40, 50, 0, 0)

    -- Container horizontal (maxX > 0, maxY == 0)
    local c2 = GUI.Container.new({ x = 0, y = 0, w = 150, h = 150, overflow = "auto" })
    local inner2 = GUI.Button.new({ x = 0, y = 0, w = 500, h = 130 })
    c2:add(inner2)
    ctx:add(c2)
    ctx:update(0)

    ctx:touchpressed(2, 50, 50, 0, 0)
    ctx:touchmoved(2, 50, 120, 0, 70)
    A.eq(c2.scrollY or 0, 0, "scrollY permanece 0 em container apenas horizontal")
    ctx:touchreleased(2, 50, 120, 0, 0)
end

T["touch: container sem nenhum transbordamento propaga toque para o pai"] = function()
    local ctx = newCtx()
    -- Pai com rolagem vertical
    local parent = GUI.Container.new({ x = 0, y = 0, w = 300, h = 300, overflow = "auto" })
    -- Filho com overflow = "auto", mas cujo conteúdo cabe inteiramente (maxX == 0, maxY == 0)
    local child = GUI.Container.new({ x = 10, y = 10, w = 280, h = 100, overflow = "auto" })
    local leaf = GUI.Button.new({ x = 0, y = 0, w = 200, h = 80 })
    child:add(leaf)
    parent:add(child)
    -- Conteúdo adicional no pai para torná-lo rolável
    local spacer = GUI.Button.new({ x = 0, y = 150, w = 280, h = 600 })
    parent:add(spacer)
    ctx:add(parent)
    ctx:update(0)

    -- Toque no filho (que não transborda) e arrasta para cima (-100px)
    ctx:touchpressed(1, 50, 50, 0, 0)
    ctx:touchmoved(1, 50, -50, 0, -100)
    ctx:touchreleased(1, 50, -50, 0, 0)

    A.eq(child.scrollY or 0, 0, "filho que não transborda não rolou nem oscilou")
    A.truthy((parent.scrollY or 0) > 0, "pai rolou através do bubbling do evento touch")
end

T["touch: scrollbar pode ser arrastada diretamente com o dedo"] = function()
    local ctx = newCtx()
    local sb = GUI.Scrollbar.new({ x = 50, y = 10, w = 20, h = 200, vertical = true })
    sb:setRange(600, 200)
    ctx:add(sb)
    ctx:update(0)

    A.eq(sb.value, 0)

    -- Toque na posição do polegar (thumb) e arrasto para baixo
    local tp, tl = sb:_thumb()
    local thumbCenterY = sb.y + tp + tl / 2
    ctx:touchpressed(1, sb.x + 10, thumbCenterY, 0, 0)
    A.truthy(sb.dragging, "scrollbar começou a ser arrastada por toque")

    ctx:touchmoved(1, sb.x + 10, thumbCenterY + 40, 0, 40)
    A.truthy(sb.value > 0, "valor da scrollbar aumentou ao arrastar com o dedo")

    ctx:touchreleased(1, sb.x + 10, thumbCenterY + 40, 0, 0)
    A.falsy(sb.dragging, "arrasto de toque finalizado")
end

T["touch: Markdown rola com arrasto de toque e não seleciona texto acidentalmente"] = function()
    local ctx = newCtx()
    local text = ("# Titulo\n\nParagrafo longo de texto explicativo para teste de rolagem.\n\n"):rep(15)
    local md = GUI.Markdown.new({ x = 10, y = 10, w = 300, h = 200, text = text })
    ctx:add(md)
    ctx:update(0)

    A.eq(md.scroll, 0)
    A.truthy(md.scrollbar.visible, "scrollbar visivel no Markdown longo")

    -- Toque e arraste para cima (-80px)
    ctx:touchpressed(1, 100, 150, 0, 0)
    ctx:touchmoved(1, 100, 70, 0, -80)

    A.truthy(md.scroll > 0, "Markdown rolou com o gesto de toque")
    A.falsy(md.sel, "arrasto de toque não gerou seleção acidental de texto")

    -- Solta e verifica se o toque foi finalizado
    ctx:touchreleased(1, 100, 70, 0, 0)
end

T["touch: Markdown tap em link dispara evento sem iniciar rolagem"] = function()
    local ctx = newCtx()
    local md = GUI.Markdown.new({ x = 0, y = 0, w = 300, h = 200, text = "Visite [Google](https://google.com) agora." })
    local clickedUrl = nil
    md:on("link", function(ev) clickedUrl = ev.url end)
    ctx:add(md)
    ctx:update(0)

    local l = md._links[1]
    A.truthy(l, "link encontrado")

    -- Tap (sem movimento) sobre o link
    local linkX = md.x + l.x + 4
    local linkY = md.y + l.y + 4
    ctx:touchpressed(1, linkX, linkY, 0, 0)
    ctx:touchreleased(1, linkX, linkY, 0, 0)

    A.eq(clickedUrl, "https://google.com", "tap disparou o evento de link")
    A.eq(md.scroll, 0, "scroll permaneceu inalterado")
end

T["touch: RichText suporta rolagem por toque e retorno elastico"] = function()
    local ctx = newCtx()
    local text = ("[b]Titulo[/b]\n[color=#ff0000]Linha de texto explicativo[/color]\n\n"):rep(20)
    local rt = GUI.RichText.new({ x = 10, y = 10, w = 300, h = 180, text = text })
    ctx:add(rt)
    ctx:update(0)

    A.eq(rt.scroll, 0)
    A.truthy(rt.scrollbar.visible, "scrollbar do RichText ativa")

    -- Arraste para cima: rola o conteúdo
    ctx:touchpressed(1, 100, 120, 0, 0)
    ctx:touchmoved(1, 100, 60, 0, -60)
    A.truthy(rt.scroll > 0, "RichText rolou com toque")
    ctx:touchreleased(1, 100, 60, 0, 0)

    -- Arraste para baixo no topo: overscroll elástico
    rt:scrollTo(0)
    ctx:touchpressed(2, 100, 50, 0, 0)
    ctx:touchmoved(2, 100, 120, 0, 70)
    A.truthy(rt.scroll < 0, "RichText permitiu overscroll elástico negativo")
    ctx:touchreleased(2, 100, 120, 0, 0)

    for _ = 1, 40 do
        ctx:update(0.016)
    end
    near(rt.scroll, 0, 0.5, "mola recuperou scroll de volta ao limite 0")
end


T["touch: TextInput tap com o dedo foca e posiciona o cursor"] = function()
    local ctx = newCtx()
    local input = GUI.TextInput.new({ x = 10, y = 10, w = 200, h = 30, text = "Hello World" })
    ctx:add(input)
    ctx:update(0)

    A.falsy(input:isFocused(), "inicialmente não focado")

    -- Toque rápido (sem arrasto) no meio do texto
    ctx:touchpressed(1, 50, 25, 0, 0)
    ctx:touchreleased(1, 50, 25, 0, 0)

    A.truthy(input:isFocused(), "TextInput focado após o toque")
    A.truthy(input.field.cursorPosition > 0, "cursor foi posicionado no campo")
end

T["touch: TextInput rolagem horizontal com toque e overscroll elástico"] = function()
    local ctx = newCtx()
    -- Texto longo que excede a largura do campo de 100px
    local input = GUI.TextInput.new({ x = 10, y = 10, w = 100, h = 30, text = "Este é um texto bastante longo para teste de rolagem horizontal com o dedo" })
    ctx:add(input)
    ctx:update(0)
    ctx:draw()

    local maxX, maxY = input.field:getScrollLimits()
    A.truthy(maxX > 0, "campo possui overflow horizontal")

    -- Arrastar para a esquerda: rola para a direita (scrollX aumenta)
    ctx:touchpressed(1, 80, 25, 0, 0)
    ctx:touchmoved(1, 20, 25, -60, 0)
    A.truthy(input.field.scrollX > 0, "TextInput rolou horizontalmente com o dedo")
    ctx:touchreleased(1, 20, 25, 0, 0)

    -- Arrastar para a direita no início: overscroll elástico negativo
    input:scrollTo(0, 0)
    ctx:touchpressed(2, 20, 25, 0, 0)
    ctx:touchmoved(2, 90, 25, 70, 0)
    A.truthy(input.field.scrollX < 0, "overscroll negativo permitido com resistência elástica")
    ctx:touchreleased(2, 90, 25, 0, 0)

    for _ = 1, 40 do
        ctx:update(0.016)
    end
    near(input.field.scrollX, 0, 0.5, "mola recuperou scrollX de volta ao limite 0")
end

T["touch: TextInput sem transbordamento vertical propaga arrasto para o container pai"] = function()
    local ctx = newCtx()
    local parent = GUI.Container.new({ x = 0, y = 0, w = 300, h = 200, overflow = "auto" })
    local input = GUI.TextInput.new({ x = 10, y = 10, w = 200, h = 30, text = "Texto curto" })
    parent:add(input)
    local spacer = GUI.Button.new({ x = 10, y = 50, w = 200, h = 600 })
    parent:add(spacer)
    ctx:add(parent)
    ctx:update(0)

    A.eq(parent.scrollY or 0, 0)

    -- Dedo toca no TextInput (que não rola verticalmente) e arrasta para cima (-80px)
    ctx:touchpressed(1, 50, 25, 0, 0)
    ctx:touchmoved(1, 50, -55, 0, -80)
    ctx:touchreleased(1, 50, -55, 0, 0)

    A.truthy((parent.scrollY or 0) > 0, "container pai rolou porque o TextInput propagou o gesto vertical")
end

T["touch: TextArea suporta rolagem vertical por toque e overscroll elástico"] = function()
    local ctx = newCtx()
    local longText = ("Linha de texto para teste de área multiline.\n"):rep(25)
    local area = GUI.TextArea.new({ x = 10, y = 10, w = 250, h = 120, text = longText })
    ctx:add(area)
    ctx:update(0)
    ctx:draw()

    local maxX, maxY = area.field:getScrollLimits()
    A.truthy(maxY > 0, "TextArea possui overflow vertical")

    -- Arrastar para cima: scrollY aumenta
    ctx:touchpressed(1, 100, 100, 0, 0)
    ctx:touchmoved(1, 100, 40, 0, -60)
    A.truthy(area.field.scrollY > 0, "TextArea rolou verticalmente com o dedo")
    ctx:touchreleased(1, 100, 40, 0, 0)

    -- Arrastar para baixo no topo: overscroll negativo
    area:scrollTo(0, 0)
    ctx:touchpressed(2, 100, 30, 0, 0)
    ctx:touchmoved(2, 100, 100, 0, 70)
    A.truthy(area.field.scrollY < 0, "TextArea permitiu overscroll elástico vertical")
    ctx:touchreleased(2, 100, 100, 0, 0)

    for _ = 1, 40 do
        ctx:update(0.016)
    end
    near(area.field.scrollY, 0, 0.5, "mola recuperou scrollY de volta ao limite 0")
end

T["touch: simulação de toque via Context attach (emulateTouch e emulateTouchKey)"] = function()
    local ctx = newCtx()
    local target = {}
    local receivedTouches = {}
    ctx.touchpressed = function(self, id, x, y, dx, dy, pressure)
        receivedTouches[#receivedTouches + 1] = { type = "pressed", id = id, x = x, y = y }
        return true
    end

    local detach = ctx:attach({
        target = target,
        emulateTouch = true,
        emulateTouchKey = "f11",
    })

    -- 1. Clique normal de mouse sem Alt e sem toggle: não deve emular toque
    target.mousepressed(50, 50, 1, false)
    A.eq(#receivedTouches, 0, "clique normal não emula touch")

    -- 2. Pressionar a tecla de atalho F11: ativa o modo de emulação de toque permanente
    target.keypressed("f11")
    target.mousepressed(60, 70, 1, false)
    A.eq(#receivedTouches, 1, "com F11 ativado, mousepressed emulou touchpressed")
    A.eq(receivedTouches[1].x, 60)
    A.eq(receivedTouches[1].y, 70)

    -- 3. Pressionar F11 novamente desativa
    target.keypressed("f11")
    target.mousepressed(80, 90, 1, false)
    A.eq(#receivedTouches, 1, "com F11 desativado, volta a não emular touch")

    detach()
end


T["touch: clique esquerdo em modo touch (tap) ativa Button e arrasto cancela clique"] = function()
    local ctx = newCtx()
    local target = {}
    local detach = ctx:attach({
        target = target,
        emulateTouch = true,
        emulateTouchKey = "f11",
    })

    local btn = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 100, h = 30, text = "OK" }))
    local clicked = false
    btn:on("action", function() clicked = true end)
    ctx:update(0)

    -- Ativa modo touch via F11
    target.keypressed("f11")

    -- 1. Tap (clique rápido sem arrasto) no botão
    target.mousepressed(50, 25, 1, false)
    A.truthy(btn.pressed, "botão fica visualmente pressionado no toque")
    target.mousereleased(50, 25, 1, false)
    A.falsy(btn.pressed, "botão é liberado")
    A.truthy(clicked, "ação do botão disparada com clique esquerdo em modo touch")

    -- 2. Arrasto no botão dentro de um container com scroll
    clicked = false
    local container = ctx:add(GUI.Container.new({ x = 0, y = 100, w = 200, h = 150, overflow = "auto" }))
    local innerBtn = container:add(GUI.Button.new({ x = 10, y = 10, w = 180, h = 40, text = "Item" }))
    local spacer = container:add(GUI.Button.new({ x = 10, y = 60, w = 180, h = 500 }))
    local innerClicked = false
    innerBtn:on("action", function() innerClicked = true end)
    ctx:update(0)

    -- Toque no innerBtn e arrasto vertical > 6px para rolar o container
    target.mousepressed(50, 120, 1, false)
    target.mousemoved(50, 70, 0, -50, false)
    A.falsy(innerBtn.pressed, "pressão no botão é cancelada ao iniciar o arrasto de rolagem")
    target.mousereleased(50, 70, 1, false)

    A.falsy(innerClicked, "arrasto de rolagem não disparou o clique no botão")
    A.truthy((container.scrollY or 0) > 0, "container rolou com o arrasto em modo touch")

    detach()
end


T["touch: Checkbox, Tabs e Slider funcionam corretamente com clique e arrasto no modo touch"] = function()
    local ctx = newCtx()
    local target = {}
    local detach = ctx:attach({
        target = target,
        emulateTouch = true,
        emulateTouchKey = "f11",
    })

    -- 1. Checkbox
    local cb = ctx:add(GUI.Checkbox.new({ x = 10, y = 10, w = 120, h = 24, text = "Opção", checked = false }))
    ctx:update(0)
    target.keypressed("f11") -- ativa touch mode

    -- Tap no Checkbox
    target.mousepressed(30, 20, 1, false)
    target.mousereleased(30, 20, 1, false)
    A.truthy(cb.checked, "Checkbox alternou para marcado com clique no modo touch")

    -- 2. Tabs
    local tabs = ctx:add(GUI.Tabs.new({ x = 10, y = 50, w = 200, h = 100 }))
    tabs:addTab("A")
    tabs:addTab("B")
    ctx:update(0)
    A.eq(tabs:getSelected(), 1)

    -- Tap na aba B (que fica à direita da aba A)
    -- Aba A tem largura aprox 40px, aba B começa em torno de x=50+
    target.mousepressed(40, 60, 1, false)
    target.mousereleased(40, 60, 1, false)
    A.eq(tabs:getSelected(), 2, "Aba B selecionada com clique no modo touch")

    -- 3. Slider (arrasto)
    local slider = ctx:add(GUI.Slider.new({ x = 10, y = 160, w = 100, h = 20, min = 0, max = 100, value = 0 }))
    ctx:update(0)

    -- Pressiona no início do slider e arrasta para a metade (x=60)
    target.mousepressed(15, 170, 1, false)
    target.mousemoved(60, 170, 45, 0, false)
    A.truthy(slider.value > 30, "Slider arrastado e valor alterado no modo touch")
    target.mousereleased(60, 170, 1, false)

    detach()
end

return T
