---@diagnostic disable
local GUI = require("love-gui")
local Renderer = require("love-gui.render.renderer")
local A = require("love-gui.testing.assertions")

local T = {}
local Flex = GUI.layout.Flex
local unpack = table.unpack or unpack

-- Minimal love.graphics substitute: fonts with width = 10 px per character, height 10.
local function fakeGfx()
    local g = { calls = {}, color = { 1, 1, 1, 1 }, lineWidth = 1, scissor = nil, font = { name = "default" } }
    local function log(name, ...) g.calls[#g.calls + 1] = { name, ... } end
    function g.getColor() return unpack(g.color) end
    function g.setColor(r, gg, b, a) g.color = { r, gg, b, a } end
    function g.getLineWidth() return g.lineWidth end
    function g.setLineWidth(w) g.lineWidth = w end
    function g.getFont() return g.font end
    function g.setFont(f) g.font = f end
    function g.getScissor() if g.scissor then return unpack(g.scissor) end end
    function g.setScissor(x, y, w, h) g.scissor = x and { x, y, w, h } or nil end
    function g.rectangle(...) log("rectangle", ...) end
    function g.print(...) log("print", ...) end
    function g.printf(...) log("printf", ...) end
    function g.draw(...) log("draw", ...) end
    function g.newFont()
        return {
            getWidth = function(_, s) return #s * 10 end,
            getHeight = function() return 10 end,
            getLineHeight = function() return 1 end,
            getWrap = function(_, s, limit)
                local per = math.max(1, math.floor(limit / 10))
                local lines = {}
                for i = 1, math.max(1, #s), per do lines[#lines + 1] = s:sub(i, i + per - 1) end
                return math.min(#s, per) * 10, lines
            end,
        }
    end
    return g
end

local function newCtx(opts)
    opts = opts or {}
    local g = fakeGfx()
    local ctx = GUI.new({ width = opts.width or 400, height = opts.height or 300, theme = opts.theme,
        renderer = Renderer.new({ graphics = g }) })
    return ctx, g
end

local function counter(el, type)
    local c = { n = 0 }
    el:on(type, function(ev) c.n = c.n + 1; c.last = ev end)
    return c
end

local function click(ctx, x, y)
    ctx:mousemoved(x, y, 0, 0)
    ctx:mousepressed(x, y, 1, false, 1)
    ctx:mousereleased(x, y, 1, false, 1)
end

-- Button --------------------------------------------------------------------

T["button: clique dispara action uma vez"] = function()
    local ctx = newCtx()
    local b = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30, text = "OK" }))
    local c = counter(b, "action")
    click(ctx, 20, 20)
    A.eq(c.n, 1)
    A.falsy(b.pressed)
    A.eq(ctx.input.captured, nil)
end

T["button: pressed durante o clique e soltar fora não dispara"] = function()
    local ctx = newCtx()
    local b = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30 }))
    local c = counter(b, "action")
    ctx:mousemoved(20, 20, 0, 0)
    ctx:mousepressed(20, 20, 1, false, 1)
    A.truthy(b.pressed)
    A.eq(ctx.input.captured, b)
    ctx:mousemoved(300, 200, 0, 0)
    ctx:mousereleased(300, 200, 1, false, 1)
    A.eq(c.n, 0)
    A.falsy(b.pressed)
    A.eq(ctx.input.captured, nil)
end

T["button: desativado não executa ação (mouse, teclado e activate)"] = function()
    local ctx = newCtx()
    local b = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30 }))
    local c = counter(b, "action")
    b:setEnabled(false)
    click(ctx, 20, 20)
    b:activate()
    A.eq(c.n, 0)
    A.falsy(b:isFocused())
end

T["button: desativar durante o clique libera a captura"] = function()
    local ctx = newCtx()
    local b = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30 }))
    ctx:mousemoved(20, 20, 0, 0)
    ctx:mousepressed(20, 20, 1, false, 1)
    b:setEnabled(false)
    A.eq(ctx.input.captured, nil)
    A.falsy(b.pressed)
end

T["button: Enter e Espaço ativam quando focado; outras teclas não"] = function()
    local ctx = newCtx()
    local b = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30 }))
    local c = counter(b, "action")
    ctx:keypressed("return", "return", false)
    A.eq(c.n, 0, "sem foco")
    b:focus()
    ctx:keypressed("return", "return", false)
    ctx:keypressed("space", "space", false)
    ctx:keypressed("a", "a", false)
    ctx:keypressed("return", "return", true) -- repeat ignored
    A.eq(c.n, 2)
end

T["button: botão direito não dispara action"] = function()
    local ctx = newCtx()
    local b = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30 }))
    local c = counter(b, "action")
    ctx:mousemoved(20, 20, 0, 0)
    ctx:mousepressed(20, 20, 2, false, 1)
    ctx:mousereleased(20, 20, 2, false, 1)
    A.eq(c.n, 0)
end

T["button: action não sobe para o pai"] = function()
    local ctx = newCtx()
    local panel = ctx:add(GUI.Container.new({ w = 200, h = 100 }))
    local b = panel:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30 }))
    local pc = counter(panel, "action")
    local bc = counter(b, "action")
    click(ctx, 20, 20)
    A.eq(bc.n, 1)
    A.eq(pc.n, 0)
end

-- Label / measurement ------------------------------------------------------------

T["label: tamanho automático e setText invalida o layout"] = function()
    local ctx = newCtx()
    ctx.root:setLayout(Flex.new({ direction = "column", align = "start" }))
    local l = ctx:add(GUI.Label.new({ text = "abc", layoutProps = { width = "auto", height = "auto" } }))
    ctx:layout()
    A.eq(l.w, 30); A.eq(l.h, 10)
    l:setText("abcdef")
    A.truthy(ctx.needsLayout)
    ctx:layout()
    A.eq(l.w, 60)

    -- relayout = false suppresses invalidation
    l:setText("abcdefghi", false)
    A.falsy(ctx.needsLayout)
end

T["label: setText inteligente nao invalida layout se dimensoes sao fixas ou iguais"] = function()
    local ctx = newCtx()
    ctx.root:setLayout(Flex.new({ direction = "column", align = "start" }))
    local fixed = ctx:add(GUI.Label.new({ text = "10", layoutProps = { width = 40, height = 20 } }))
    ctx:layout()
    ctx.needsLayout = false

    -- Fixed dimensions: text changes without triggering layout
    fixed:setText("999")
    A.falsy(ctx.needsLayout)

    -- Same measured length with auto: "abc" -> "xyz" (both 30px on mock 10px/char font)
    local auto = ctx:add(GUI.Label.new({ text = "abc", layoutProps = { width = "auto", height = "auto" } }))
    ctx:layout()
    ctx.needsLayout = false
    auto:setText("xyz")
    A.falsy(ctx.needsLayout)
end

T["label: transparente ao mouse"] = function()
    local ctx = newCtx()
    local panel = ctx:add(GUI.Container.new({ w = 100, h = 100 }))
    panel:add(GUI.Label.new({ text = "x", w = 100, h = 20 }))
    A.eq(ctx:hitTest(5, 5), panel)
end

T["button: tamanho automático = texto + padding"] = function()
    local ctx = newCtx()
    ctx.root:setLayout(GUI.layout.Absolute.new())
    local b = ctx:add(GUI.Button.new({ text = "OK", layoutProps = { width = "auto", height = "auto" } }))
    ctx:layout()
    local pad = b:getStyle("padding", 6)
    A.eq(b.w, 20 + 2 * pad)
    A.eq(b.h, 10 + pad)
end

-- Checkbox / Radio / Toggle ----------------------------------------------------

T["checkbox: clique alterna e dispara change com o valor"] = function()
    local ctx = newCtx()
    local cb = ctx:add(GUI.Checkbox.new({ x = 0, y = 0, w = 100, h = 20, text = "Opção" }))
    local c = counter(cb, "change")
    click(ctx, 5, 5)
    A.eq(cb.checked, true); A.eq(c.last.value, true)
    click(ctx, 5, 5)
    A.eq(cb.checked, false); A.eq(c.last.value, false)
    A.eq(c.n, 2)
end

T["checkbox: setChecked silencioso, Espaço alterna e desativado ignora"] = function()
    local ctx = newCtx()
    local cb = ctx:add(GUI.Checkbox.new({ w = 100, h = 20 }))
    local c = counter(cb, "change")
    cb:setChecked(true, true)
    A.eq(c.n, 0)
    cb:focus()
    ctx:keypressed("space", "space", false)
    A.eq(cb.checked, false)
    cb:setEnabled(false)
    click(ctx, 5, 5)
    cb:toggle()
    A.eq(cb.checked, false)
    A.eq(c.n, 1)
end

T["radio: exclusivo dentro do grupo e do mesmo pai"] = function()
    local ctx = newCtx()
    local p1 = ctx:add(GUI.Container.new({ w = 100, h = 100 }))
    local p2 = ctx:add(GUI.Container.new({ x = 200, w = 100, h = 100 }))
    local a = p1:add(GUI.Radio.new({ group = "g", y = 0, w = 100, h = 20 }))
    local b = p1:add(GUI.Radio.new({ group = "g", y = 30, w = 100, h = 20 }))
    local other = p1:add(GUI.Radio.new({ group = "h", y = 60, w = 100, h = 20 }))
    local foreign = p2:add(GUI.Radio.new({ group = "g", y = 0, w = 100, h = 20 }))
    foreign:setChecked(true)
    other:setChecked(true)
    click(ctx, 5, 5)
    A.truthy(a.checked)
    click(ctx, 5, 35)
    A.truthy(b.checked); A.falsy(a.checked)
    A.truthy(other.checked); A.truthy(foreign.checked)
    click(ctx, 5, 35) -- clicking the checked one does not uncheck it
    A.truthy(b.checked)
end

T["toggle: alterna e usa estilo checked"] = function()
    local ctx = newCtx()
    local t = ctx:add(GUI.Toggle.new({ w = 100, h = 20 }))
    local off = t:getStyle("bg")
    click(ctx, 5, 5)
    A.truthy(t.checked)
    A.truthy(t:getStyle("bg") ~= off)
end

-- Slider / ProgressBar ---------------------------------------------------------

T["slider: arraste com captura, limites e change só quando muda"] = function()
    local ctx = newCtx()
    local s = ctx:add(GUI.Slider.new({ x = 0, y = 0, w = 112, h = 20, min = 0, max = 100 }))
    local c = counter(s, "change")
    ctx:mousemoved(6, 10, 0, 0)
    ctx:mousepressed(6, 10, 1, false, 1) -- thumb center at the left end
    A.eq(s.value, 0)
    A.eq(ctx.input.captured, s)
    ctx:mousemoved(56, 10, 0, 0) -- (56 - 6) / 100 = 50%
    A.eq(s.value, 50)
    ctx:mousemoved(500, 400, 0, 0) -- outside, keeps dragging and clamps to the maximum
    A.eq(s.value, 100)
    ctx:mousereleased(500, 400, 1, false, 1)
    A.eq(ctx.input.captured, nil)
    A.eq(c.n, 2)
    ctx:mousemoved(300, 10, 0, 0)
    A.eq(s.value, 100, "sem arraste não muda")
end

T["slider: step arredonda e teclado ajusta"] = function()
    local ctx = newCtx()
    local s = ctx:add(GUI.Slider.new({ w = 112, h = 20, min = 0, max = 10, step = 2, value = 3.2 }))
    A.eq(s.value, 4)
    s:focus()
    ctx:keypressed("right", "right", false)
    A.eq(s.value, 6)
    ctx:keypressed("home", "home", false)
    A.eq(s.value, 0)
    ctx:keypressed("left", "left", false)
    A.eq(s.value, 0)
    ctx:keypressed("end", "end", false)
    A.eq(s.value, 10)
end

T["slider: desativado ignora o mouse"] = function()
    local ctx = newCtx()
    local s = ctx:add(GUI.Slider.new({ w = 112, h = 20 }))
    s:setEnabled(false)
    ctx:mousemoved(100, 10, 0, 0)
    ctx:mousepressed(100, 10, 1, false, 1)
    A.eq(s.value, 0)
    A.eq(ctx.input.captured, nil)
end

T["slider: vertical arraste, limites e orientacao padrao"] = function()
    local ctx = newCtx()
    local s = ctx:add(GUI.Slider.new({ x = 0, y = 0, w = 20, h = 112, orientation = "vertical", min = 0, max = 100 }))
    local c = counter(s, "change")
    A.eq(s.orientation, "vertical")
    local tw, th = s:measureSelf()
    A.eq(tw, 18)
    A.eq(th, 0)

    -- Bottom is min (0): y = 112 - 6 = 106
    ctx:mousemoved(10, 106, 0, 0)
    ctx:mousepressed(10, 106, 1, false, 1)
    A.eq(s.value, 0)
    A.eq(ctx.input.captured, s)

    -- Middle is 50%: y = 56
    ctx:mousemoved(10, 56, 0, 0)
    A.eq(s.value, 50)

    -- Top is max (100%): y = 6
    ctx:mousemoved(10, 6, 0, 0)
    A.eq(s.value, 100)

    -- Past top clamps to max
    ctx:mousemoved(10, -50, 0, 0)
    A.eq(s.value, 100)

    ctx:mousereleased(10, -50, 1, false, 1)
    A.eq(ctx.input.captured, nil)

    -- Keyboard navigation
    s:focus()
    ctx:keypressed("down", "down", false)
    A.eq(s.value, 95)
    ctx:keypressed("up", "up", false)
    A.eq(s.value, 100)
    ctx:keypressed("home", "home", false)
    A.eq(s.value, 0)
    ctx:keypressed("end", "end", false)
    A.eq(s.value, 100)
end

T["slider: vertical invertido"] = function()
    local ctx = newCtx()
    local s = ctx:add(GUI.Slider.new({ x = 0, y = 0, w = 20, h = 112, orientation = "vertical", inverted = true, min = 0, max = 100 }))
    -- Inverted: Top is min (0): y = 6
    ctx:mousemoved(10, 6, 0, 0)
    ctx:mousepressed(10, 6, 1, false, 1)
    A.eq(s.value, 0)

    -- Bottom is max (100%): y = 106
    ctx:mousemoved(10, 106, 0, 0)
    A.eq(s.value, 100)
    ctx:mousereleased(10, 106, 1, false, 1)
end

T["slider: vertical resolve estilos e skins verticais V"] = function()
    local ctx = newCtx()
    local s = ctx:add(GUI.Slider.new({
        orientation = "vertical",
        style = {
            thumbWidthV = 20,
            thumbHeightV = 10,
            trackSkinV = "customVTrack",
            fillSkinV = "customVFill",
            thumbSkinV = "customVThumb",
        }
    }))
    local tw, th = s:_thumbSize()
    A.eq(tw, 20)
    A.eq(th, 10)
    A.eq(s:getStyle("trackSkinV"), "customVTrack")
    A.eq(s:getStyle("fillSkinV"), "customVFill")
    A.eq(s:getStyle("thumbSkinV"), "customVThumb")
end

T["progressbar: valor limitado e fração"] = function()
    local p = GUI.ProgressBar.new({ min = 10, max = 20, value = 15 })
    A.eq(p:getFraction(), 0.5)
    p:setValue(99); A.eq(p.value, 20)
    p:setValue(-5); A.eq(p.value, 10)
    A.eq(GUI.ProgressBar.new({ value = 3 }).value, 1)
end

T["progressbar: orientação vertical e preenchimento"] = function()
    local p = GUI.ProgressBar.new()
    A.eq(p.orientation, "horizontal")
    A.eq(p.inverted, false)
    A.eq(p:_isVertical(), false)
    local w, h = p:measureSelf()
    A.eq(w, 0)
    A.eq(h, 14)

    local pv = GUI.ProgressBar.new({ orientation = "vertical", value = 0.5 })
    A.eq(pv.orientation, "vertical")
    A.eq(pv.inverted, false)
    A.eq(pv:_isVertical(), true)
    local vw, vh = pv:measureSelf()
    A.eq(vw, 14)
    A.eq(vh, 0)

    local ctx, g = newCtx()
    local bar = ctx:add(GUI.ProgressBar.new({
        x = 0, y = 0, w = 20, h = 100,
        orientation = "vertical",
        value = 0.4,
        style = {
            borderWidth = 0,
            fillInset = 0,
            fill = { 0, 1, 0, 1 },
        }
    }))
    ctx:draw()
    local foundFill = false
    for _, call in ipairs(g.calls) do
        if call[1] == "rectangle" and call[2] == "fill" then
            local rx, ry, rw, rh = call[3], call[4], call[5], call[6]
            if rw == 20 and rh == 40 and ry == 60 then
                foundFill = true
            end
        end
    end
    A.truthy(foundFill)

    g.calls = {}
    bar.inverted = true
    ctx:draw()
    local foundInverted = false
    for _, call in ipairs(g.calls) do
        if call[1] == "rectangle" and call[2] == "fill" then
            local rx, ry, rw, rh = call[3], call[4], call[5], call[6]
            if rw == 20 and rh == 40 and ry == 0 then
                foundInverted = true
            end
        end
    end
    A.truthy(foundInverted)
end

T["progressbar: vertical resolve estilos e skins verticais V"] = function()
    local ctx = newCtx()
    local p = ctx:add(GUI.ProgressBar.new({
        orientation = "vertical",
        style = {
            indicatorSizeV = 18,
            fillInsetV = 3,
            skinV = "customVProgress",
            fillSkinV = "customVProgressFill",
        }
    }))
    local w, h = p:measureSelf()
    A.eq(w, 18)
    A.eq(h, 0)
    A.eq(p:getStyle("skinV"), "customVProgress")
    A.eq(p:getStyle("fillSkinV"), "customVProgressFill")
    A.eq(p:getStyle("fillInsetV"), 3)
end

-- Container / Separator / Image --------------------------------------------------

T["container: recorta filhos por padrão"] = function()
    local ctx = newCtx()
    local c = ctx:add(GUI.Container.new({ w = 50, h = 50 }))
    c:add(GUI.Container.new({ x = 40, w = 100, h = 10 }))
    A.eq(ctx:hitTest(60, 5), nil)
    A.eq(ctx:hitTest(45, 5), c.children[1])
    A.eq(GUI.Container.new({ clipChildren = false }).clipChildren, false)
end

T["separator e image: espessura e tamanho da imagem"] = function()
    A.eq(GUI.Separator.new({ w = 80 }).h, 1)
    A.eq(GUI.Separator.new({ h = 80, vertical = true }).w, 1)
    local img = { getWidth = function() return 32 end, getHeight = function() return 16 end }
    local i = GUI.Image.new({ image = img })
    A.eq(i.w, 32); A.eq(i.h, 16)
end

-- Tooltip ------------------------------------------------------------------------

T["tooltip: aparece após o atraso, some ao sair e é destruído com o alvo"] = function()
    local ctx = newCtx()
    local b = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 30 }))
    local tip = GUI.Tooltip.attach(b, "dica", { delay = 0.5 })
    ctx:mousemoved(20, 20, 0, 0)
    ctx:update(0.2)
    A.falsy(tip.visible)
    ctx:update(0.4)
    A.truthy(tip.visible)
    A.eq(tip.w, 40 + 2 * tip:getStyle("padding", 6))
    A.eq(ctx.root.children[#ctx.root.children], tip)
    ctx:mousemoved(300, 200, 0, 0)
    A.falsy(tip.visible)
    ctx:mousemoved(20, 20, 0, 0)
    click(ctx, 20, 20) -- clicking hides it and cancels the delay
    ctx:update(1)
    A.falsy(tip.visible)
    b:destroy()
    ctx:update(0.1)
    A.truthy(tip:isDestroyed())
end

-- Toast ----------------------------------------------------------------------------

T["toast: aparece, empilha, expira com fade e some ao clicar"] = function()
    local ctx = newCtx()
    local a = GUI.Toast.show(ctx, "um", { duration = 1, position = "top-left" })
    local b = GUI.Toast.show(ctx, "dois", { duration = 0, position = "top-left" })
    A.eq(a.x, 12); A.eq(a.y, 12)
    A.eq(b.y, a.y + a.h + b.gap)
    A.eq(ctx.root.children[#ctx.root.children], b)
    ctx:update(0.3)
    A.eq(a.opacity, 1)
    local dismissed = false
    a:on("dismiss", function() dismissed = true end)
    ctx:update(1)
    A.truthy(dismissed)
    ctx:update(0.5) -- end of the fade
    A.truthy(a:isDestroyed())
    ctx:update(0.1)
    A.eq(b.y, 12) -- reacomoda
    click(ctx, b.x + 5, b.y + 5)
    ctx:update(0.5)
    A.truthy(b:isDestroyed())
    A.eq(#ctx._toasts, 0)
end

-- Themes and drawing ------------------------------------------------------------------

local function buildForm(ctx)
    local form = ctx:add(GUI.Container.new({ w = 300, h = 260 }))
    form:setLayout(Flex.new({ direction = "column", gap = 4, padding = 6 }))
    local lp = { height = "auto" }
    form:add(GUI.Label.new({ text = "Configurações", layoutProps = lp }))
    form:add(GUI.Separator.new({}))
    form:add(GUI.Checkbox.new({ text = "Som", checked = true, layoutProps = lp }))
    form:add(GUI.Radio.new({ text = "A", group = "g", checked = true, layoutProps = lp }))
    form:add(GUI.Toggle.new({ text = "Modo", layoutProps = lp }))
    form:add(GUI.Slider.new({ value = 0.5, layoutProps = { height = "auto" } }))
    form:add(GUI.ProgressBar.new({ value = 0.3, layoutProps = { height = "auto" } }))
    form:add(GUI.Button.new({ text = "OK", layoutProps = lp }))
    return form
end

T["formulário de configurações: layout e desenho em todos os temas"] = function()
    for _, theme in ipairs({ "classic", "dark", "light" }) do
        local ctx, g = newCtx({ theme = theme })
        local form = buildForm(ctx)
        ctx:layout()
        local prevBottom = 0
        for _, child in ipairs(form.children) do
            A.truthy(child.h > 0, theme .. ": filho sem altura")
            A.truthy(child.y >= prevBottom, theme .. ": filhos sobrepostos")
            A.eq(child.w, 288, "largura esticada")
            prevBottom = child.y + child.h
        end
        ctx:draw()
        A.truthy(#g.calls > 10, theme)
        A.eq(g.scissor, nil, "scissor restaurado")
    end
end

T["trocar de tema não exige alterar widgets"] = function()
    local ctx = newCtx({ theme = "dark" })
    local b = ctx:add(GUI.Button.new({ w = 50, h = 20 }))
    local dark = b:getStyle("bg")
    ctx:setTheme("light")
    A.truthy(b:getStyle("bg") ~= dark)
    local explicit = { 1, 0, 0 }
    b.style = { bg = explicit }
    A.eq(b:getStyle("bg"), explicit)
end

T["badge: presets, variantes, contagem e eventos"] = function()
    local ctx, g = newCtx()
    local b1 = ctx:add(GUI.Badge.new({ text = "New", kind = "primary" }))
    A.eq(b1:getDisplayText(), "New")
    A.truthy(b1.pill)

    local b2 = ctx:add(GUI.Badge.new({ count = 120, maxCount = 99, kind = "danger", variant = "outline" }))
    A.eq(b2:getDisplayText(), "99+")
    A.eq(b2.variant, "outline")

    local b3 = ctx:add(GUI.Badge.new({ dot = true, text = "Online", kind = "success", variant = "subtle" }))
    A.truthy(b3.dot)

    local closed = false
    local b4 = ctx:add(GUI.Badge.new({ text = "Tag", closable = true, x = 10, y = 10, w = 60, h = 20 }))
    b4:on("close", function() closed = true end)
    click(ctx, 65, 20)
    A.truthy(closed, "clique no fechar do badge disparou evento close")

    ctx:layout()
    ctx:draw()
    A.truthy(#g.calls > 0, "badge desenhou")
end

return T
