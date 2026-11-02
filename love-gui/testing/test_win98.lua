---@diagnostic disable
-- win98 theme (drawn with code only): `Style.paint` (theme painters), the renderer's neutral
-- primitives (pixel art, gradient) and widget drawing, including the dropdown and the inactive window.
local GUI = require("love-gui")
local Theme = require("love-gui.render.theme")
local Style = require("love-gui.render.style")
local Renderer = require("love-gui.render.renderer")
local Draw = require("love-gui.themes.win98.draw")
local H = require("love-gui.testing.helpers")
local A = require("love-gui.testing.assertions")

local T = {}

-- Draws `fn(gui)` on a real Canvas and returns a function that reads pixel (x, y) as r, g, b, a in 0..255.
local function render(gui, w, h)
    local lg = love.graphics
    local canvas = lg.newCanvas(w, h)
    lg.setCanvas(canvas)
    lg.clear(0, 0, 0, 0)
    gui:draw()
    lg.setCanvas()
    local img = lg.readbackTexture(canvas)
    return function(x, y)
        local r, g, b, a = img:getPixel(x, y)
        return math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5), math.floor(a * 255 + 0.5)
    end
end

local function eqPx(px, x, y, expected, msg)
    local r, g, b = px(x, y)
    local tol = 3
    if math.abs(r - expected[1]) > tol or math.abs(g - expected[2]) > tol or math.abs(b - expected[3]) > tol then
        error(("%s em (%d,%d): esperado %d,%d,%d, obtido %d,%d,%d"):format(msg or "pixel", x, y,
            expected[1], expected[2], expected[3], r, g, b), 2)
    end
end

local HI, LIGHT, SHADOW, DARK = { 255, 255, 255 }, { 223, 223, 223 }, { 128, 128, 128 }, { 10, 10, 10 }

-- 20x16 button at (2, 2) with the `paint` painter (and optional `pressed`) on the win98 theme.
local function paintGui(paint, pressed)
    local gui = GUI.new({ width = 40, height = 40, theme = "win98" })
    local b = gui:add(GUI.Button.new({ x = 2, y = 2, w = 20, h = 16, text = "", style = { paint = paint } }))
    b.pressed = pressed
    return gui
end

---------------------------------------------------------------------------
-- Bevel painters and primitives
---------------------------------------------------------------------------

T["bevel: botão elevado (branco/cinza-claro em cima e à esquerda, preto/cinza embaixo e à direita)"] = function()
    local px = render(paintGui(Draw.raised), 40, 40)
    eqPx(px, 2, 2, HI, "canto superior esquerdo")
    eqPx(px, 10, 2, HI, "linha de cima")
    eqPx(px, 3, 3, LIGHT, "contorno interno de cima")
    eqPx(px, 21, 10, DARK, "borda direita")
    eqPx(px, 10, 17, DARK, "borda de baixo")
    eqPx(px, 20, 16, SHADOW, "contorno interno direito/baixo")
    -- the top-right and bottom-left corners keep the bottom/right color
    eqPx(px, 21, 2, DARK, "canto superior direito")
    eqPx(px, 2, 17, DARK, "canto inferior esquerdo")
end

T["bevel: campo afundado e botão pressionado invertem as cores"] = function()
    local px = render(paintGui(Draw.field), 40, 40)
    eqPx(px, 2, 2, SHADOW, "sunken: topo")
    eqPx(px, 3, 3, DARK, "sunken: interno")
    eqPx(px, 21, 10, HI, "sunken: direita")
    eqPx(px, 20, 10, LIGHT, "sunken: interno direito")
    px = render(paintGui(Draw.button, true), 40, 40)
    eqPx(px, 2, 2, DARK, "pressed: topo")
    eqPx(px, 3, 3, SHADOW, "pressed: interno")
    eqPx(px, 21, 10, HI, "pressed: direita")
end

T["bevel: só a moldura do campo (borderPaint) não preenche o miolo"] = function()
    local px = render(paintGui(Draw.fieldBorder), 40, 40)
    eqPx(px, 2, 2, SHADOW, "moldura")
    local _, _, _, a = px(10, 10)
    A.eq(a, 0, "miolo intocado")
end

T["bitmap: junta pixels iguais numa linha e ignora '.' e caracteres sem cor"] = function()
    local g = H.fakeGfx()
    local r = Renderer.new({ graphics = g })
    r:bitmap(5, 7, { "XX.XX", "..Y.." }, { X = { 1, 0, 0 } })
    A.eq(H.countCalls(g, "rectangle"), 2, "dois trechos de X; Y não tem cor")
    A.eq(g.calls[1][2], "fill")
    A.eq(g.calls[1][3], 5); A.eq(g.calls[1][4], 7); A.eq(g.calls[1][5], 2); A.eq(g.calls[1][6], 1)
    A.eq(g.calls[2][3], 8)
end

T["mask: without love.image falls back to one rectangle per run of the same row"] = function()
    local g = H.fakeGfx()
    local r = Renderer.new({ graphics = g })
    local rows = { "XX.XX", "..Y.." }
    r:mask(5, 7, rows, { 1, 0, 0 })
    A.eq(H.countCalls(g, "rectangle"), 3, "any non-'.' character is painted")
    A.eq(g.calls[1][3], 5); A.eq(g.calls[1][5], 2)
end

T["mask: real graphics draws a cached image tinted with the color"] = function()
    local Probe = GUI.Element:extend()
    local rows = { "X.X", ".X." }
    local images = {}
    function Probe:drawSelf(r, x, y)
        r:mask(x + 1, y + 1, rows, { 1, 0, 0 })
        r:mask(x + 6, y + 1, rows, { 0, 0, 1 })
        images[#images + 1] = r.maskCache[rows]
    end
    local gui = GUI.new({ width = 12, height = 6 })
    gui:add(Probe:create({ x = 0, y = 0, w = 12, h = 6 }))
    local px = render(gui, 12, 6)
    eqPx(px, 1, 1, { 255, 0, 0 }, "first corner, red")
    eqPx(px, 2, 2, { 255, 0, 0 }, "center")
    eqPx(px, 6, 1, { 0, 0, 255 }, "same rows, blue")
    local _, _, _, a = px(2, 1)
    A.eq(a, 0, "'.' stays transparent")
    A.truthy(images[1], "image cached by rows")
end

T["gradient: sem malha vira faixas de 1 px de c1 a c2"] = function()
    local g = H.fakeGfx()
    local r = Renderer.new({ graphics = g })
    local colors = {}
    function g.rectangle(mode, x, y, w, h) colors[#colors + 1] = { x, g.color[1], g.color[3] } end
    r:gradient(10, 0, 5, 4, { 0, 0, 0 }, { 1, 0, 0.5 })
    A.eq(#colors, 5)
    A.eq(colors[1][2], 0); A.eq(colors[5][2], 1); A.eq(colors[5][3], 0.5)
    A.eq(colors[1][1], 10); A.eq(colors[5][1], 14)
end

T["gradient: com love.graphics real vai de c1 (esquerda) a c2 (direita)"] = function()
    local Probe = GUI.Element:extend()
    local c1, c2 = { 1, 0, 0 }, { 0, 0, 1 }
    function Probe:drawSelf(r, x, y) r:gradient(x, y, self.w, self.h, c1, c2) end
    local gui = GUI.new({ width = 40, height = 40 })
    gui:add(Probe:create({ x = 0, y = 0, w = 40, h = 10 }))
    local px = render(gui, 40, 40)
    local r1, _, b1 = px(1, 5)
    local r2, _, b2 = px(38, 5)
    A.truthy(r1 > 230 and b1 < 25, "esquerda vermelha")
    A.truthy(r2 < 25 and b2 > 230, "direita azul")
end

---------------------------------------------------------------------------
-- Theme
---------------------------------------------------------------------------

T["win98: tema embutido sem skins, com paleta de chanfros e fonte existente"] = function()
    local th = Theme.find("win98")
    A.truthy(th, "tema carrega")
    A.eq(next(th.skins), nil, "nenhuma textura")
    for _, name in ipairs({ "bevelHi", "bevelLight", "bevelShadow", "bevelDark" }) do
        A.truthy(th:color(name), name)
    end
    A.truthy(love.filesystem.getInfo(th:get("default", "fontPath")), "arquivo da fonte")
end

T["win98: o tema declara painters nos estilos e o widget os resolve"] = function()
    local ctx = H.newCtx({ theme = "win98" })
    local b = ctx:add(GUI.Button.new({ x = 0, y = 0, w = 80, h = 23, text = "OK" }))
    A.eq(Style.resolve(b, "paint"), Draw.button)
    A.eq(Style.resolve(b, "borderWidth"), 2, "a moldura do painter ocupa espaço")
    A.eq(Style.inset(b), 2)
    local dd = ctx:add(GUI.Dropdown.new({ options = { "a" }, selected = 1 }))
    A.eq(Style.resolve(dd, "arrowPaint"), Draw.dropdownArrow, "herda de button, mas tem o próprio")
    A.eq(Style.resolve(dd, "paint"), Draw.dropdown)
end

T["Style.paint: sem painter retorna false; com painter passa o estado do elemento"] = function()
    local ctx, g = H.newCtx()
    local b = ctx:add(GUI.Button.new({ x = 0, y = 0, w = 50, h = 20, text = "" }))
    local r = ctx:getRenderer()
    A.eq(Style.paint(b, r, "paint", 0, 0, 10, 10), false, "tema sem painter")
    local got
    b.style = { paint = function(el, rr, x, y, w, h, st, info) got = { el, x, y, w, h, st.pressed, st.hover, info } end }
    b.pressed = true
    A.eq(Style.paint(b, r, "paint", 1, 2, 3, 4, "extra"), true)
    A.eq(got[1], b); A.eq(got[2], 1); A.eq(got[5], 4)
    A.eq(got[6], true, "pressed"); A.eq(got[7], false, "hover"); A.eq(got[8], "extra")
    -- a value that is not a function is not a painter
    b.style = { paint = "bevel" }
    A.eq(Style.paint(b, r, "paint", 0, 0, 1, 1), false)
end

T["Style.drawBackground: o painter substitui bg, skin e borda"] = function()
    local ctx, g = H.newCtx()
    local b = ctx:add(GUI.Button.new({ x = 0, y = 0, w = 50, h = 20, text = "" }))
    local r = ctx:getRenderer()
    local n = 0
    b.style = { paint = function() n = n + 1 end, bg = { 1, 0, 0 }, borderWidth = 3 }
    Style.drawBackground(b, r, 0, 0)
    A.eq(n, 1)
    A.eq(H.countCalls(g, "rectangle"), 0, "nada além do painter")
    -- borderPaint: with a painter and no borderPaint, the frame is not redrawn
    Style.drawBorder(b, r, 0, 0)
    A.eq(H.countCalls(g, "rectangle"), 0)
    local m = 0
    b.style.borderPaint = function() m = m + 1 end
    Style.drawBorder(b, r, 0, 0)
    A.eq(m, 1)
end

T["win98: campos afundados; barra de título em degradê muda com a janela ativa"] = function()
    local ctx = H.newCtx({ theme = "win98" })
    local ti = ctx:add(GUI.TextInput.new({ x = 0, y = 0, w = 100, h = 22 }))
    A.eq(Style.resolve(ti, "paint"), Draw.field)
    A.eq(Style.inset(ti), 2)

    local w1 = ctx:createWindow({ title = "A", x = 0, y = 0, w = 120, h = 80 })
    local w2 = ctx:createWindow({ title = "B", x = 130, y = 0, w = 120, h = 80 })
    w2:activate()
    local th = ctx.theme
    A.eq(Style.resolve(w2.titlebar, "fg"), th:color("accentText"), "ativa")
    A.eq(Style.resolve(w1.titlebar, "fg"), th:color("titleInactiveText"), "inativa")
    w1:activate()
    A.eq(Style.resolve(w1.titlebar, "fg"), th:color("accentText"), "troca ao ativar")
    A.eq(Style.resolve(w2.titlebar, "fg"), th:color("titleInactiveText"))
end

T["win98: janela inativa desenha a barra cinza e a ativa a barra azul"] = function()
    local gui = GUI.new({ width = 300, height = 120, theme = "win98" })
    local w1 = gui:createWindow({ title = "Inativa", x = 4, y = 4, w = 140, h = 100 })
    local w2 = gui:createWindow({ title = "Ativa", x = 152, y = 4, w = 140, h = 100 })
    w2:activate()
    gui:update(0)
    local px = render(gui, 300, 120)
    -- (window x + border 4 + 2, bar y): left end of the gradient
    local r1, g1, b1 = px(4 + 6, 4 + 4 + 8)
    local r2, g2, b2 = px(152 + 6, 4 + 4 + 8)
    A.truthy(math.abs(r1 - g1) < 8 and math.abs(g1 - b1) < 8 and r1 > 100 and r1 < 190, "inativa é cinza, obtido " .. r1 .. "," .. g1 .. "," .. b1)
    A.truthy(b2 > 100 and r2 < 40 and g2 < 40, "ativa é azul-marinho, obtido " .. r2 .. "," .. g2 .. "," .. b2)
    -- window frame: light outer outline on top/left and dark on bottom/right
    eqPx(px, 4, 30, LIGHT, "moldura esquerda")
    eqPx(px, 4 + 139, 30, DARK, "moldura direita")
end

T["win98: dropdown tem campo afundado e botão da seta elevado"] = function()
    local gui = GUI.new({ width = 200, height = 60, theme = "win98" })
    gui:add(GUI.Dropdown.new({ x = 10, y = 10, w = 120, h = 21, options = { "Um", "Dois" }, selected = 1 }))
    gui:update(0)
    local px = render(gui, 200, 60)
    eqPx(px, 10, 10, SHADOW, "campo: topo afundado")
    eqPx(px, 11, 11, DARK, "campo: contorno interno")
    eqPx(px, 129, 20, HI, "campo: direita")
    -- arrow button: 16 px, from x = 130 - 2 - 16 = 112 to 127, y = 12 to 28
    eqPx(px, 112, 12, HI, "seta: brilho em cima/esquerda")
    eqPx(px, 113, 13, LIGHT, "seta: contorno interno")
    eqPx(px, 127, 20, DARK, "seta: sombra à direita")
    eqPx(px, 120, 28, DARK, "seta: sombra embaixo")
    -- the black arrow (7 px wide at the base) is at the button's center
    local r = px(120, 19)
    A.truthy(r < 40, "triângulo da seta")
end

T["win98: marca do checkbox e rádio em pixel art"] = function()
    local gui = GUI.new({ width = 120, height = 60, theme = "win98" })
    gui:add(GUI.Checkbox.new({ x = 4, y = 4, w = 100, h = 16, text = "", checked = true }))
    gui:add(GUI.Radio.new({ x = 4, y = 30, w = 100, h = 16, text = "", checked = true, group = "g" }))
    gui:update(0)
    local px = render(gui, 120, 60)
    -- 13x13 box at (4, 5): the indicator is centered in the 16 px height
    eqPx(px, 4, 5, SHADOW, "caixa afundada")
    eqPx(px, 6, 7, { 255, 255, 255 }, "miolo branco")
    -- 7x7 mark at (7, 8); row 4 of the drawing is "XXXXX.."
    eqPx(px, 7 + 2, 8 + 4, { 0, 0, 0 }, "traço da marca")
    -- radio 12x12 at (4, 32): white core and central black dot
    eqPx(px, 4 + 3, 32 + 3, { 255, 255, 255 }, "miolo do rádio")
    eqPx(px, 4 + 5, 32 + 5, { 0, 0, 0 }, "ponto do rádio")
end

T["win98: todos os widgets desenham sem erro e sem vazar estado gráfico"] = function()
    local ctx, g = H.newCtx({ theme = "win98", width = 500, height = 400 })
    local win = ctx:createWindow({ title = "Tudo", x = 10, y = 10, w = 460, h = 360 })
    win.content:setLayout("flex", { direction = "column", gap = 4, padding = 4 })
    local A_ = { height = "auto", width = "auto" }
    win:add(GUI.Button.new({ text = "b", layoutProps = A_ }))
    win:add(GUI.Checkbox.new({ text = "c", checked = true, layoutProps = A_ }))
    win:add(GUI.Radio.new({ text = "r", checked = true, layoutProps = A_ }))
    win:add(GUI.Toggle.new({ text = "t", checked = true, layoutProps = A_ }))
    win:add(GUI.Slider.new({ value = 0.5, min = 0, max = 1, layoutProps = { height = 22 } }))
    win:add(GUI.ProgressBar.new({ value = 0.5, min = 0, max = 1, layoutProps = { height = 18 } }))
    win:add(GUI.ProgressBar.new({ value = 0.5, min = 0, max = 1, orientation = "vertical", layoutProps = { width = 18, height = 40 } }))
    win:add(GUI.Dropdown.new({ options = { "a", "b" }, selected = 1, layoutProps = A_ }))
    win:add(GUI.SpinBox.new({ value = 1, min = 0, max = 9, layoutProps = A_ }))
    win:add(GUI.TextInput.new({ text = "x", layoutProps = A_ }))
    win:add(GUI.Separator.new({ layoutProps = { height = 2 } }))
    local tabs = GUI.Tabs.new({ layoutProps = { height = 60 } })
    tabs:addTab("A", GUI.Container.new({})); tabs:addTab("B", GUI.Container.new({}))
    win:add(tabs)
    win:add(GUI.List.new({ items = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12" }, layoutProps = { height = 60 } }))
    win:add(GUI.Tree.new({ layoutProps = { height = 60 }, nodes = { { text = "n", expanded = true, children = { { text = "c" } } }, { text = "m", children = { { text = "x" } } } } }))
    win:add(GUI.Table.new({ layoutProps = { height = 60 }, columns = { { title = "A", key = "a" } }, rows = { { a = 1 } } }))
    ctx:update(0)
    ctx:draw()
    A.truthy(H.countCalls(g, "rectangle") > 100, "desenhou")
    A.eq(g.lineWidth, 1, "espessura de linha restaurada")
end

T["win98: barra de progresso vertical desenha blocos empilhados de baixo para cima"] = function()
    local ctx, g = H.newCtx({ theme = "win98", width = 100, height = 100 })
    local pb = ctx:add(GUI.ProgressBar.new({
        x = 10, y = 10, w = 18, h = 50,
        orientation = "vertical",
        value = 0.5, min = 0, max = 1
    }))
    ctx:draw()
    local blocks = {}
    for _, call in ipairs(g.calls) do
        if call[1] == "rectangle" and call[2] == "fill" then
            local rx, ry, rw, rh = call[3], call[4], call[5], call[6]
            if rw == 14 and rh == 8 then
                blocks[#blocks + 1] = ry
            end
        end
    end
    A.eq(#blocks, 2)
    A.eq(blocks[1], 50)
    A.eq(blocks[2], 40)
end

T["win98: botão desativado não altera aparência no hover"] = function()
    local ctx = H.newCtx({ theme = "win98" })
    local b = ctx:add(GUI.Button.new({ x = 10, y = 10, w = 80, h = 24, text = "Disabled", enabled = false }))
    local disabledFg = Style.resolve(b, "fg")
    A.eq(disabledFg, ctx.theme:color("textDisabled"))
    -- Hover cursor over the button
    ctx:mousemoved(20, 20, 0, 0)
    A.eq(ctx.input.hovered, b)
    local states = Style.states(b, ctx)
    A.eq(states[1], "disabled", "disabled continua no topo dos estados")
    local hoveredFg = Style.resolve(b, "fg")
    A.eq(hoveredFg, disabledFg, "fg continua textDisabled mesmo com hover")
end

return T
