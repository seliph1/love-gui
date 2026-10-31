-- Widget gallery: top bar (theme), categories on the left, one page per topic and
-- status bar. Each page is a scrollable Container with "cards" (one per widget/group).
-- Use: local app = require("love-gui.examples.showcase").build(gui); app:resize(w, h)
local GUI = require("love-gui")
local Samples = require("love-gui.examples.sample_images")
local Shaders = require("love-gui.examples.sample_shaders")
local Stats = require("love-gui.render.stats")

local Showcase = {}

local AUTO = { height = "auto" }

-- Title in the theme's accent color (readable in any theme).
local function heading(text, size, props)
    props = props or {}
    props.text = text
    props.layoutProps = props.layoutProps or AUTO
    props.style = { fg = "@heading", fontSize = size }
    return GUI.Label.new(props)
end

-- Stage of the "Box model" example: a Container that paints the box layers (devtools style).
local BoxStage = GUI.Container:extend()
BoxStage.colors = {
    border = { 0.95, 0.80, 0.25 }, padding = { 0.35, 0.80, 0.40 },
    content = { 0.30, 0.55, 0.95 }, margin = { 0.95, 0.55, 0.20 },
}

local function fill(r, x, y, w, h, c, a)
    if w > 0 and h > 0 then r:rect(x, y, w, h, { c[1], c[2], c[3], a }) end
end

-- Frame with thicknesses l, t, rt, b inside the rectangle (x, y, w, h).
local function frame(r, x, y, w, h, l, t, rt, b, c, a)
    fill(r, x, y, w, t, c, a)
    fill(r, x, y + h - b, w, b, c, a)
    fill(r, x, y + t, l, h - t - b, c, a)
    fill(r, x + w - rt, y + t, rt, h - t - b, c, a)
end

function BoxStage:drawSelf(r, x, y)
    GUI.Container.drawSelf(self, r, x, y)
    local C = BoxStage.colors
    local bw, pad = self.borderWidth or 0, self.padding or 0
    frame(r, x, y, self.w, self.h, bw, bw, bw, bw, C.border, 0.75)
    frame(r, x + bw, y + bw, self.w - 2 * bw, self.h - 2 * bw, pad, pad, pad, pad, C.padding, 0.35)
    local cx, cy, cw, ch = self:getContentRect()
    fill(r, x + cx, y + cy, cw, ch, C.content, 0.18)
    local b, m = self.itemB, self.itemB.margin or 0
    frame(r, x + b.x - m, y + b.y - m, b.w + 2 * m, b.h + 2 * m, m, m, m, m, C.margin, 0.55)
end

-- Shows the measures computed by the layout (updates only when they change).
function BoxStage:updateSelf()
    local _, _, cw, ch = self:getContentRect()
    local b = self.itemB
    local text = string.format("caixa %d×%d · conteúdo %d×%d · item B: x=%d y=%d %d×%d",
        self.w, self.h, cw, ch, b.x, b.y, b.w, b.h)
    if text ~= self._readoutText then
        self._readoutText = text
        self.readout:setText(text)
    end
end

-- ---------------------------------------------------------------------------------------------
-- Layout builders

-- Transparent horizontal row (children with their own height, vertically centered).
local function row(parent, gap)
    local r = GUI.Container.new({ transparent = true, layoutProps = AUTO })
    r:setLayout("flex", { direction = "row", gap = gap or 8, align = "center" })
    parent:add(r)
    return r
end

local function autoW(props)
    props.layoutProps = { width = "auto", height = "auto" }
    return props
end

-- Card: panel with a title, short description and a column body.
local function card(parent, title, hint)
    local c = GUI.Container.new({ layoutProps = AUTO })
    c:setLayout("flex", { direction = "column", gap = 8, padding = 12 })
    c:add(heading(title))
    if hint then
        c:add(GUI.Label.new({ text = hint, wrap = true, layoutProps = AUTO, style = { fg = "@textDisabled" } }))
    end
    c:add(GUI.Separator.new())
    parent:add(c)
    return c
end

-- Scrollable page (column of cards).
local function page(title, subtitle)
    local p = GUI.Container.new({ transparent = true, overflow = "auto", layoutProps = { grow = 1 }, visible = false })
    p:setLayout("flex", { direction = "column", gap = 12, padding = 14 })
    p:add(heading(title, 20))
    p:add(GUI.Label.new({ text = subtitle, wrap = true, layoutProps = AUTO }))
    return p
end

-- ---------------------------------------------------------------------------------------------

function Showcase.build(gui)
    local THEMES = GUI.Theme.list()
    local current = 1
    for i, t in ipairs(THEMES) do if t == gui.theme.name then current = i end end
    local app = GUI.Container.new({ transparent = true, w = gui.root.w, h = gui.root.h })
    app:setLayout("flex", { direction = "column", gap = 0 })
    gui:add(app)

    local status
    local function say(text) if status then status:setText(text) end end

    -- Barra superior -------------------------------------------------------------------------
    local top = GUI.Container.new({ layoutProps = { height = 40 } })
    top:setLayout("flex", { direction = "row", gap = 8, padding = { left = 12, top = 6, right = 12, bottom = 6 }, align = "center" })
    top:add(heading("love-gui", nil, { layoutProps = { width = "auto", height = "auto" } }))
    top:add(GUI.Label.new({ text = "galeria de widgets", layoutProps = { grow = 1, height = "auto" },
        style = { fg = "@textDisabled" } }))
    local win = love.window
    if win and win.getVSync and win.setVSync then
        local vs = top:add(GUI.Checkbox.new({ text = "VSync", checked = win.getVSync() ~= 0,
            layoutProps = { width = "auto", height = "auto" } }))
        vs:on("change", function(ev)
            win.setVSync(ev.value and 1 or 0)
            say("VSync: " .. (ev.value and "ligado" or "desligado"))
        end)
    end
    top:add(GUI.Label.new({ text = "Tema", layoutProps = { width = "auto", height = "auto" } }))
    local themeDD = top:add(GUI.Dropdown.new({ options = THEMES, selected = current, layoutProps = { width = 120, height = "auto" } }))
    themeDD:on("change", function(ev) gui:setTheme(ev.item); say("Tema: " .. ev.item) end)
    app:add(top)

    -- Body: categories | pages --------------------------------------------------------------
    local body = GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } })
    body:setLayout("flex", { direction = "row", gap = 0 })
    app:add(body)

    local pages, names = {}, {}
    local nav = GUI.List.new({ layoutProps = { width = 180 } })
    body:add(nav)
    local stage = GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } })
    stage:setLayout("flex", { direction = "row" })
    body:add(stage)

    local function addPage(p, label)
        pages[#pages + 1] = p
        names[#names + 1] = label
        stage:add(p)
    end

    -- Page: Home -----------------------------------------------------------------------------
    do
        local p = page("Início", "Biblioteca GUI para LÖVE 12. Escolha uma categoria à esquerda; troque o tema pela barra superior e use F12 para o modo de depuração.")
        local c = card(p, "O que há aqui")
        for _, line in ipairs({
            "Botões e seleção — Button, Checkbox, Radio, Toggle",
            "Entradas — TextInput, TextArea, SpinBox, Slider, Dropdown, ProgressBar",
            "Listas e dados — List, Tree, Table, ListView",
            "Menus e avisos — Menu, Toast, Tooltip, Tabs",
            "Imagens — Image com stretch/contain/cover/none, align, region (atlas), filter e tint",
            "Layout — Flex, Grid, Âncoras, overflow com rolagem",
            "Janelas — arraste, redimensionamento, modal, milhares de filhos",
            "Núcleo — captura do mouse, propagação, clipping, foco",
        }) do
            c:add(GUI.Label.new({ text = line, layoutProps = AUTO }))
        end
        local k = card(p, "Teclado", "Tab / Shift+Tab navegam entre os controles; Enter e Espaço ativam; setas ajustam sliders, listas e menus.")
        local r = row(k)
        r:add(GUI.Button.new(autoW({ text = "Experimente Tab" })))
        r:add(GUI.Checkbox.new(autoW({ text = "e Espaço" })))
        addPage(p, "Início")
    end

    -- Page: Buttons and selection ------------------------------------------------------------
    do
        local p = page("Botões e seleção", "Controles de ação e de escolha. Todos têm estados normal, hover, pressionado, foco e desativado.")

        local c = card(p, "Button", "Evento \"action\" por clique, Enter ou Espaço. Desativado não dispara nada.")
        local r = row(c)
        local clicks = 0
        local b = r:add(GUI.Button.new(autoW({ text = "Clique-me" })))
        b:on("action", function() clicks = clicks + 1; b:setText("Cliques: " .. clicks); say("Button: " .. clicks .. " cliques") end)
        r:add(GUI.Button.new(autoW({ text = "Desativado", enabled = false })))
        local tip = r:add(GUI.Button.new(autoW({ text = "Com tooltip" })))
        GUI.Tooltip.attach(tip, "Fique parado sobre o botão")

        c = card(p, "Checkbox e Toggle", "Evento \"change\" com ev.value.")
        r = row(c, 16)
        local cb = r:add(GUI.Checkbox.new(autoW({ text = "Marcado", checked = true })))
        cb:on("change", function(ev) say("Checkbox: " .. tostring(ev.value)) end)
        r:add(GUI.Checkbox.new(autoW({ text = "Desmarcado" })))
        r:add(GUI.Checkbox.new(autoW({ text = "Desativado", enabled = false, checked = true })))
        r = row(c, 16)
        local tg = r:add(GUI.Toggle.new(autoW({ text = "Tela cheia" })))
        tg:on("change", function(ev) say("Toggle: " .. (ev.value and "ligado" or "desligado")) end)
        r:add(GUI.Toggle.new(autoW({ text = "Ligado", checked = true })))
        r:add(GUI.Toggle.new(autoW({ text = "Desativado", enabled = false })))

        c = card(p, "Radio", "Itens do mesmo group são exclusivos; grupos diferentes não se afetam.")
        r = row(c, 16)
        for i, q in ipairs({ "Baixa", "Média", "Alta" }) do
            local rd = r:add(GUI.Radio.new(autoW({ text = q, group = "quality", checked = i == 2 })))
            rd:on("change", function(ev) if ev.value then say("Qualidade: " .. q) end end)
        end
        -- Second group, independent from the first
        r = row(c, 16)
        for i, d in ipairs({ "Fácil", "Normal", "Difícil", "Pesadelo" }) do
            local rd = r:add(GUI.Radio.new(autoW({ text = d, group = "difficulty", checked = i == 1 })))
            rd:on("change", function(ev) if ev.value then say("Dificuldade: " .. d) end end)
        end
        -- Third group, with a disabled option and no initial selection
        r = row(c, 16)
        for _, s in ipairs({ "Pequeno", "Médio", "Grande" }) do
            local rd = r:add(GUI.Radio.new(autoW({ text = s, group = "size" })))
            rd:on("change", function(ev) if ev.value then say("Tamanho: " .. s) end end)
        end
        r:add(GUI.Radio.new(autoW({ text = "Gigante (indisponível)", group = "size", enabled = false })))
        addPage(p, "Botões e seleção")
    end

    -- Page: Inputs ---------------------------------------------------------------------------
    do
        local p = page("Entradas", "Texto, números e valores contínuos.")

        local c = card(p, "TextInput", "Cursor, seleção por mouse/teclado, Ctrl+C/X/V/Z/Y. Enter dispara \"submit\".")
        local echo = GUI.Label.new({ text = "Digite e tecle Enter", layoutProps = AUTO, style = { fg = "@textDisabled" } })
        local name = c:add(GUI.TextInput.new({ placeholder = "Nome", layoutProps = AUTO }))
        name:on("submit", function() echo:setText("Enviado: " .. name:getText()); say("Submit: " .. name:getText()) end)
        c:add(GUI.TextInput.new({ placeholder = "Senha", password = true, layoutProps = AUTO }))
        c:add(GUI.TextInput.new({ text = "Somente leitura", readOnly = true, layoutProps = AUTO }))
        c:add(GUI.TextInput.new({ placeholder = "Máximo 8 caracteres", maxLength = 8, layoutProps = AUTO }))
        c:add(echo)

        c = card(p, "TextArea", "Multilinha com quebra automática e rolagem.")
        local ta = c:add(GUI.TextArea.new({ rows = 5, placeholder = "Anotações...", layoutProps = AUTO }))
        ta:setText("Primeira linha\nSegunda linha com texto longo o bastante para forçar a quebra automática dentro da área.\nTerceira linha")

        c = card(p, "CodeEditor", "Realce de sintaxe (Lua, JavaScript, JSON, XML/HTML, BBCode), números de linha, Tab/Shift+Tab, Enter com recuo e Ctrl+/ para comentar.")
        local SAMPLES = {
            Lua = { "lua", 'local function fib(n)\n    if n < 2 then return n end -- caso base\n    return fib(n - 1) + fib(n - 2)\nend\n\n--[[ bloco\n   de comentário ]]\nprint("fib(10) =", fib(10), 0xFF)' },
            JavaScript = { "js", 'const soma = (a, b) => a + b;\nconst re = /ab+c/gi;\n\n/* comentário\n   de bloco */\nclass Ponto {\n    constructor(x, y) { this.x = x; this.y = y; }\n}\nconsole.log(`soma: ${soma(1, 2)}`, new Ponto(1, 2));' },
            JSON = { "json", '{\n    "nome": "love-gui",\n    "versao": 1.5,\n    "ativo": true,\n    "tags": ["gui", "love2d"],\n    "licenca": null\n}' },
            XML = { "xml", '<?xml version="1.0"?>\n<!-- lista -->\n<itens total="2">\n    <item id="1">Caf&eacute;</item>\n    <item id="2"><![CDATA[a < b]]></item>\n</itens>' },
            BBCode = { "bbcode", '[b]Negrito[/b] e [i]itálico[/i]\n[color=#ff8800]laranja[/color] [url=https://love2d.org]link[/url]\n[img w=32 h=32]res://icone.png[/img]' },
        }
        local ORDER = { "Lua", "JavaScript", "JSON", "XML", "BBCode" }
        local code = GUI.CodeEditor.new({ language = "lua", rows = 10, layoutProps = AUTO })
        local langDD = c:add(GUI.Dropdown.new({ options = ORDER, selected = 1, layoutProps = { width = 140, height = "auto" } }))
        c:add(code)
        code:setText(SAMPLES.Lua[2], true)
        langDD:on("change", function(ev)
            local sample = SAMPLES[ev.item]
            code:setLanguage(sample[1])
            code:setText(sample[2], true)
            say("Linguagem: " .. ev.item)
        end)

        c = card(p, "SpinBox e Slider", "Valores numéricos com limites e passo.")
        local r = row(c, 12)
        r:add(GUI.Label.new(autoW({ text = "Inteiro" })))
        r:add(GUI.SpinBox.new({ value = 10, min = 0, max = 50, step = 1, layoutProps = { width = 110, height = "auto" } }))
        r:add(GUI.Label.new(autoW({ text = "Decimal" })))
        r:add(GUI.SpinBox.new({ value = 1.5, min = 0, max = 5, step = 0.25, layoutProps = { width = 110, height = "auto" } }))
        local bar = GUI.ProgressBar.new({ max = 100, value = 40, lerp = true, layoutProps = AUTO })
        local sl = c:add(GUI.Slider.new({ min = 0, max = 100, step = 1, value = 40, layoutProps = AUTO }))
        sl:on("change", function(ev) bar:setValue(ev.value); say("Slider: " .. math.floor(ev.value)) end)
        c:add(GUI.Label.new({ text = "ProgressBar acompanha o slider (com suavização)", layoutProps = AUTO,
            style = { fg = "@textDisabled" } }))
        c:add(bar)
        c:add(GUI.Slider.new({ min = 0, max = 100, value = 70, enabled = false, layoutProps = AUTO }))

        c = card(p, "Dropdown")
        local dd = c:add(GUI.Dropdown.new({ options = { "Português", "English", "Español", "日本語" }, selected = 1,
            layoutProps = AUTO }))
        dd:on("change", function(ev) say("Idioma: " .. ev.item) end)

        c = card(p, "ComboBox", "Campo editável com lista de sugestões: dá para digitar um valor fora da lista.")
        local cb = c:add(GUI.ComboBox.new({ options = { "Vermelho", "Verde", "Azul", "Amarelo" },
            placeholder = "Cor...", layoutProps = AUTO }))
        cb:on("select", function(ev) say("Cor escolhida: " .. ev.item) end)
        cb:on("submit", function(ev) say("Cor digitada: " .. ev.text) end)
        addPage(p, "Entradas")
    end

    -- Page: Lists and data -------------------------------------------------------------------
    do
        local p = page("Listas e dados", "Widgets de linhas com altura fixa e virtualização: só as linhas visíveis são desenhadas.")

        local c = card(p, "List", "Seleção múltipla (Ctrl/Shift/Ctrl+A) com 100 mil itens. Duplo clique ou Enter ativa.")
        local items = {}
        for i = 1, 100000 do items[i] = "Item " .. i end
        items[3] = { text = "Item 3 (desativado)", enabled = false }
        local list = c:add(GUI.List.new({ items = items, multiple = true, layoutProps = { height = 150 } }))
        list:on("change", function(ev) say(#ev.indices .. " itens selecionados") end)
        list:on("activate", function(ev) say("Ativado: " .. tostring(list:getItem(ev.index))) end)

        c = card(p, "Tree", "As setas direita/esquerda expandem e recolhem; a seleção é por nó.")
        local tree = c:add(GUI.Tree.new({ layoutProps = { height = 160 }, nodes = {
            { text = "love-gui", expanded = true, children = {
                { text = "core", expanded = true, children = { { text = "element.lua" }, { text = "input.lua" } } },
                { text = "widgets", children = { { text = "list.lua" }, { text = "tree.lua" }, { text = "table.lua" } } },
                { text = "themes", children = { { text = "dark.lua" }, { text = "light.lua" } } },
            } },
            { text = "main.lua" },
        } }))
        tree:on("change", function() local n = tree:getSelectedNode(); if n then say("Nó: " .. n.text) end end)

        c = card(p, "Table", "Clique no cabeçalho para ordenar (50 mil linhas).")
        local rows, cities = {}, { "Rio", "Lima", "Oslo", "Kyoto" }
        for i = 1, 50000 do rows[i] = { name = "Pessoa " .. i, age = 18 + (i * 7) % 50, city = cities[i % 4 + 1] } end
        c:add(GUI.Table.new({
            layoutProps = { height = 180 },
            columns = {
                { title = "Nome", key = "name", width = 160, sortable = true },
                { title = "Idade", key = "age", width = 80, align = "right", sortable = true },
                { title = "Cidade", key = "city", sortable = true },
            },
            rows = rows,
        }))

        c = card(p, "ListView", "Rolagem de widgets arbitrários.")
        local lv = c:add(GUI.ListView.new({ layoutProps = { height = 130 } }))
        for i = 1, 12 do lv:addItem(GUI.Checkbox.new({ text = "Opção rolável " .. i, h = 22 })) end
        addPage(p, "Listas e dados")
    end

    -- Page: Menus and notices ----------------------------------------------------------------
    do
        local p = page("Menus e avisos", "Popups, notificações e organização em abas.")

        local c = card(p, "Menu", "Submenus, atalhos, itens marcados e desativados. Também abre com o botão direito nesta área.")
        local function openMenu(x, y)
            GUI.Menu.show(gui, {
                { text = "Novo", shortcut = "Ctrl+N", action = function() say("Menu: Novo") end },
                { text = "Abrir recente", items = {
                    { text = "projeto.lua", action = function() say("Menu: projeto.lua") end },
                    { text = "notas.txt", action = function() say("Menu: notas.txt") end },
                } },
                { separator = true },
                { text = "Modo compacto", checked = true },
                { text = "Desativado", enabled = false },
            }, x, y)
        end
        local mb = c:add(GUI.Button.new(autoW({ text = "Abrir menu" })))
        mb:on("action", function() local bx, by = mb:getGlobalPosition(); openMenu(bx, by + mb.h) end)
        c:on("mousedown", function(ev) if ev.button == 2 then openMenu(ev.x, ev.y) end end)

        c = card(p, "Toast", "Notificações temporárias; somem sozinhas, ao clicar, e pausam sob o cursor.")
        local r = row(c)
        for _, kind in ipairs({ "info", "success", "warning", "error" }) do
            local tb = r:add(GUI.Button.new(autoW({ text = kind })))
            tb:on("action", function() GUI.Toast.show(gui, "Aviso do tipo " .. kind, { kind = kind }) end)
        end
        local pos = r:add(GUI.Button.new(autoW({ text = "topo" })))
        pos:on("action", function() GUI.Toast.show(gui, "Toast no topo", { position = "top" }) end)

        c = card(p, "Tabs", "Cada aba tem conteúdo independente.")
        local tabs = c:add(GUI.Tabs.new({ layoutProps = { height = 130 } }))
        local t1 = tabs:addTab("Geral", GUI.Container.new({ transparent = true }))
        t1:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        t1:add(GUI.Checkbox.new({ text = "Opção da aba Geral", layoutProps = AUTO }))
        t1:add(GUI.Button.new({ text = "Botão", layoutProps = AUTO }))
        local t2 = tabs:addTab("Avançado", GUI.Container.new({ transparent = true }))
        t2:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        t2:add(GUI.Toggle.new({ text = "Modo experimental", layoutProps = AUTO }))
        tabs:addTab("Sobre", GUI.Label.new({ text = "  love-gui", x = 0, y = 0, w = 200, h = 24 }))
        tabs:addTab("Desativada", GUI.Container.new({ transparent = true }))
        tabs:setTabEnabled(4, false)
        tabs:on("change", function(ev) say("Aba: " .. tostring(ev.index or tabs:getSelected())) end)

        c = card(p, "Carousel", "Arraste os cartões para o lado, use as bolinhas ou espere: passa sozinho a cada 3 s (pausa com o mouse em cima).")
        local show = c:add(GUI.Carousel.new({ autoplay = true, interval = 3, arrows = true, layoutProps = { height = 160 } }))
        local slideColors = { { 0.8, 0.3, 0.3 }, { 0.3, 0.6, 0.35 }, { 0.3, 0.45, 0.8 }, { 0.75, 0.6, 0.2 } }
        for i, col in ipairs(slideColors) do
            local s = show:addSlide(GUI.Container.new({ style = { bg = col, borderWidth = 0 } }))
            s:setLayout("flex", { direction = "column", gap = 6, padding = 12, align = "center", justify = "center" })
            s:add(GUI.Label.new({ text = "Slide " .. i, layoutProps = AUTO, style = { fg = { 1, 1, 1 } } }))
            if i == 2 then
                s:add(GUI.Button.new({ text = "Botão no slide", layoutProps = AUTO }))
            end
        end
        show:on("change", function(ev) say("Slide: " .. ev.index) end)

        c = card(p, "Accordion", "Seções recolhíveis: abrir uma fecha as outras (use multiple = true para manter várias abertas). Com uma só seção vira um collapsible. Teclado: ↑/↓, Enter/Espaço.")
        local acc = c:add(GUI.Accordion.new({ layoutProps = AUTO }))
        local general = acc:addSection("Geral", GUI.Container.new({ transparent = true }), { open = true })
        general:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        general:add(GUI.Checkbox.new({ text = "Iniciar com o sistema", layoutProps = AUTO }))
        general:add(GUI.Toggle.new({ text = "Notificações", layoutProps = AUTO }))
        local look = acc:addSection("Aparência", GUI.Container.new({ transparent = true }))
        look:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        look:add(GUI.Label.new({ text = "Brilho", layoutProps = AUTO }))
        look:add(GUI.Slider.new({ value = 0.6, layoutProps = AUTO }))
        acc:addSection("Sobre", GUI.Label.new({ text = "  love-gui", h = 24 }))
        acc:addSection("Bloqueada", GUI.Container.new({ transparent = true, h = 20 }), { enabled = false })
        acc:on("toggle", function(ev) say("Seção " .. ev.index .. (ev.open and " aberta" or " fechada")) end)

        local single = c:add(GUI.Accordion.new({ layoutProps = AUTO }))
        local more = single:addSection("Mais detalhes (collapsible)", GUI.Container.new({ transparent = true }))
        more:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        more:add(GUI.Label.new({ text = "Conteúdo que aparece e some.", layoutProps = AUTO }))

        c = card(p, "Tabs fecháveis", "closable = true põe um × em cada aba (ou o botão do meio). O evento tabclose pode ser cancelado; a aba \"Fixa\" não tem o botão.")
        local closable = c:add(GUI.Tabs.new({ closable = true, layoutProps = { height = 110 } }))
        local docCount = 0
        local function newDoc()
            docCount = docCount + 1
            local body = closable:addTab("Documento " .. docCount, GUI.Container.new({ transparent = true }))
            body:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            body:add(GUI.Label.new({ text = "Conteúdo do documento " .. docCount, layoutProps = AUTO }))
            closable:select(#closable.tabs)
        end
        newDoc(); newDoc(); newDoc()
        closable:addTab("Fixa", GUI.Label.new({ text = "  Esta aba não pode ser fechada.", x = 0, y = 0, w = 240, h = 24 }))
        closable:setTabClosable(#closable.tabs, false)
        closable:on("tabclose", function(ev) say("Fechando a aba " .. ev.index) end)
        local newBtn = c:add(GUI.Button.new({ text = "Nova aba", icon = "add", layoutProps = AUTO }))
        newBtn:on("action", newDoc)

        c = card(p, "Tabs com muitas abas","Quando não cabem, o cabeçalho ganha setas e rola com a roda do mouse; a aba selecionada vem para a vista.")
        local many = c:add(GUI.Tabs.new({ layoutProps = { height = 110 } }))
        local names = { "Arquivo", "Editar", "Exibir", "Inserir", "Formatar", "Ferramentas", "Janela",
            "Ajuda", "Projeto", "Depurar", "Compilar", "Extensões", "Terminal", "Saída" }
        for i, name in ipairs(names) do
            local body = many:addTab(name, GUI.Container.new({ transparent = true }))
            body:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            body:add(GUI.Label.new({ text = ("Conteúdo da aba %d de %d: %s"):format(i, #names, name), layoutProps = AUTO }))
        end
        local jump = c:add(GUI.Button.new({ text = "Ir para a última aba", layoutProps = AUTO }))
        jump:on("action", function() many:select(#names) end)
        addPage(p, "Menus e avisos")
    end

    -- Page: Layout ---------------------------------------------------------------------------
    do
        local p = page("Layout", "Flex, Grid, âncoras e rolagem. Redimensione a janela para ver os containers se reorganizarem.")

        local function tile(text, props)
            props = props or {}
            props.text = text
            props.align = "center"
            return GUI.Button.new(props)
        end

        local c = card(p, "Flex", "Cabeçalho fixo, conteúdo que cresce (grow = 1) e rodapé.")
        local f = GUI.Container.new({ layoutProps = { height = 150 } })
        f:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        f:add(tile("Cabeçalho", { layoutProps = { height = 28 } }))
        local mid = GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } })
        mid:setLayout("flex", { direction = "row", gap = 6 })
        mid:add(tile("grow 1", { layoutProps = { grow = 1 } }))
        mid:add(tile("grow 2", { layoutProps = { grow = 2 } }))
        mid:add(tile("fixo 80", { layoutProps = { width = 80 } }))
        f:add(mid)
        f:add(tile("Rodapé", { layoutProps = { height = 28 } }))
        c:add(f)

        c = card(p, "Flex — justify", "start / center / end / between / around.")
        for _, j in ipairs({ "start", "center", "end", "between", "around" }) do
            local strip = GUI.Container.new({ transparent = true, layoutProps = { height = 26 } })
            strip:setLayout("flex", { direction = "row", gap = 6, justify = j })
            for i = 1, 3 do strip:add(tile(j .. " " .. i, { layoutProps = { width = 90 } })) end
            c:add(strip)
        end

        c = card(p, "Flex — wrap", "Com wrap = true os itens que não cabem descem para a linha seguinte. "
            .. "Mude a largura do container, o gap entre linhas e o alignContent.")
        local tags = GUI.Container.new({ layoutProps = { width = 420, height = 130 } })
        tags:setLayout("flex", { wrap = true, gap = 6, padding = 8, align = "start" })
        local tagWords = { "lua", "love2d", "layout", "flex", "wrap", "grid", "janelas", "temas", "texto", "árvore", "tabela", "menu" }
        local function addTag()
            local n = #tags.children + 1
            local word = tagWords[(n - 1) % #tagWords + 1]
            tags:add(tile(word, { layoutProps = { width = 40 + #word * 8, height = 24 } }))
        end
        for _ = 1, 9 do addTag() end

        local wrapRow = row(c, 8)
        wrapRow:add(GUI.Label.new({ text = "largura", layoutProps = { width = 70, height = "auto" } }))
        local wLabel = GUI.Label.new({ text = "420", layoutProps = { width = 36, height = "auto" } })
        local wSlider = wrapRow:add(GUI.Slider.new({ min = 100, max = 700, step = 10, value = 420,
            layoutProps = { grow = 1, height = "auto" } }))
        wrapRow:add(wLabel)
        wSlider:on("change", function(ev)
            local v = math.floor(ev.value + 0.5)
            wLabel:setText(tostring(v))
            tags:setLayoutProps({ width = v, height = 130 })
        end)

        local gapRow = row(c, 8)
        gapRow:add(GUI.Label.new({ text = "crossGap", layoutProps = { width = 70, height = "auto" } }))
        local gLabel = GUI.Label.new({ text = "6", layoutProps = { width = 36, height = "auto" } })
        local gSlider = gapRow:add(GUI.Slider.new({ min = 0, max = 30, step = 1, value = 6,
            layoutProps = { grow = 1, height = "auto" } }))
        gapRow:add(gLabel)
        gSlider:on("change", function(ev)
            local v = math.floor(ev.value + 0.5)
            gLabel:setText(tostring(v))
            tags.layoutEngine.crossGap = v
            tags:invalidateLayout()
        end)

        local optRow = row(c, 8)
        local acDD = optRow:add(GUI.Dropdown.new({ options = { "start", "center", "end", "stretch" }, selected = 1,
            layoutProps = { width = 120, height = "auto" } }))
        acDD:on("change", function(ev)
            tags.layoutEngine.alignContent = ev.item
            tags:invalidateLayout()
        end)
        optRow:add(GUI.Label.new({ text = "alignContent", layoutProps = { width = "auto", height = "auto" } }))
        local addBtn = optRow:add(GUI.Button.new({ text = "Adicionar tag", layoutProps = { width = "auto", height = "auto" } }))
        addBtn:on("click", function() addTag(); say("Tags: " .. #tags.children) end)
        c:add(tags)

        c = card(p, "Grid", "Colunas fixas e fr; células ocupam várias colunas (colSpan).")
        local g = GUI.Container.new({ layoutProps = { height = 150 } })
        g:setLayout("grid", { columns = { 90, "1fr", "1fr" }, rows = { "1fr", "1fr", "1fr" }, gap = 6, padding = 8 })
        for i = 1, 6 do g:add(tile("Célula " .. i)) end
        g:add(tile("colSpan 2", { layoutProps = { colSpan = 2 } }))
        c:add(g)

        c = card(p, "Âncoras", "Distância fixa às bordas; com duas âncoras opostas o filho estica.")
        local a = GUI.Container.new({ layoutProps = { height = 110 } })
        a:setLayout("anchors", {})
        a:add(tile("esquerda + direita", { layoutProps = { height = 26, anchors = { left = 8, right = 8, top = 8 } } }))
        a:add(tile("canto inferior direito", { layoutProps = { width = 150, height = 26, anchors = { right = 8, bottom = 8 } } }))
        a:add(tile("inferior esquerdo", { layoutProps = { width = 130, height = 26, anchors = { left = 8, bottom = 8 } } }))
        c:add(a)

        c = card(p, "Modelo de caixa", "Mude borda, padding, gap e a margem do item B: o layout se refaz na hora. "
            .. "As cores mostram cada camada (borda, padding, conteúdo e margem).")
        local boxStage = BoxStage.new({ layoutProps = { height = 200 }, borderWidth = 4, padding = 12 })
        boxStage:setLayout("flex", { direction = "row", gap = 8 })
        boxStage:add(tile("A", { layoutProps = { grow = 1 } }))
        local itemB = boxStage:add(tile("B", { layoutProps = { grow = 1 }, margin = 10 }))
        boxStage:add(tile("C", { layoutProps = { grow = 1 } }))
        boxStage.itemB = itemB
        boxStage.readout = GUI.Label.new({ text = "", layoutProps = AUTO, style = { fg = "@textDisabled" } })

        local legend = row(c, 14)
        for _, e in ipairs({ { "borda", BoxStage.colors.border }, { "padding", BoxStage.colors.padding },
                { "conteúdo", BoxStage.colors.content }, { "margem do B", BoxStage.colors.margin } }) do
            legend:add(GUI.Label.new({ text = e[1], layoutProps = { width = "auto", height = "auto" },
                style = { fg = { e[2][1], e[2][2], e[2][3], 1 } } }))
        end
        c:add(boxStage)
        c:add(boxStage.readout)

        local resets = {}
        local function control(name, min, max, value, apply)
            local r = row(c, 8)
            r:add(GUI.Label.new({ text = name, layoutProps = { width = 130, height = "auto" } }))
            local valueLabel = GUI.Label.new({ text = "", layoutProps = { width = 36, height = "auto" } })
            local sl = r:add(GUI.Slider.new({ min = min, max = max, step = 1, value = value,
                layoutProps = { grow = 1, height = "auto" } }))
            r:add(valueLabel)
            sl:on("change", function(ev)
                local v = math.floor(ev.value + 0.5)
                valueLabel:setText(tostring(v))
                apply(v)
            end)
            valueLabel:setText(tostring(value))
            resets[#resets + 1] = function() sl:setValue(value) end
        end
        control("borderWidth", 0, 16, 4, function(v) boxStage:setBorderWidth(v) end)
        control("padding", 0, 40, 12, function(v) boxStage:setPadding(v) end)
        control("gap", 0, 30, 8, function(v) boxStage.layoutEngine.gap = v; boxStage:invalidateLayout() end)
        control("margin do item B", 0, 30, 10, function(v) itemB:setMargin(v) end)

        local r = row(c, 8)
        local dirDD = r:add(GUI.Dropdown.new({ options = { "row", "column" }, selected = 1,
            layoutProps = { width = 120, height = "auto" } }))
        dirDD:on("change", function(ev)
            boxStage.layoutEngine.direction = ev.item
            boxStage:invalidateLayout()
        end)
        r:add(GUI.Label.new({ text = "direction do Flex", layoutProps = { width = "auto", height = "auto" } }))
        local reset = r:add(GUI.Button.new({ text = "Redefinir", layoutProps = { width = "auto", height = "auto" } }))
        reset:on("click", function()
            for _, fn in ipairs(resets) do fn() end
            dirDD:setSelected(1, true)
            boxStage.layoutEngine.direction = "row"
            boxStage:invalidateLayout()
            say("Modelo de caixa redefinido")
        end)

        c = card(p, "Overflow", "O conteúdo não é comprimido: o container ganha barras de rolagem.")
        local o = GUI.Container.new({ overflow = "auto", layoutProps = { height = 120 } })
        o:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        for i = 1, 8 do o:add(tile("Linha " .. i .. " (largura fixa 420)", { layoutProps = { width = 420, height = 24 } })) end
        c:add(o)
        addPage(p, "Layout")
    end

    -- Page: Images ---------------------------------------------------------------------------
    do
        local p = page("Imagens", "Widget Image: modos de ajuste, alinhamento, trechos de atlas, filtro e tint.")
        local test, atlas = Samples.test(), Samples.atlas()
        local ok, logo = pcall(love.graphics.newImage, "love-gui/examples/cs2d1024px.png")

        -- Labeled column: the image inside a fixed box (the border shows the widget's limits).
        -- Returns the Image widget.
        local function sample(parent, label, props, w, h)
            local col = GUI.Container.new({ transparent = true, layoutProps = { width = w + 4, height = "auto" } })
            col:setLayout("flex", { direction = "column", gap = 4, align = "center" })
            local frame = GUI.Container.new({ layoutProps = { width = w + 4, height = h + 4 } })
            frame:setLayout("anchors", {})
            props.layoutProps = { anchors = { left = 2, right = 2, top = 2, bottom = 2 } }
            local img = frame:add(GUI.Image.new(props))
            col:add(frame)
            col:add(GUI.Label.new({ text = label, align = "center", layoutProps = { width = "auto", height = "auto" },
                style = { fg = "@textDisabled" } }))
            parent:add(col)
            return img
        end
        local function samples(parent, gap)
            local r = GUI.Container.new({ transparent = true, layoutProps = AUTO })
            r:setLayout("flex", { direction = "row", gap = gap, align = "start" })
            parent:add(r)
            return r
        end

        local c = card(p, "fit", "A mesma imagem 160×80 numa caixa 110×110. As marcas coloridas dos cantos mostram o que é recortado.")
        local r = samples(c, 10)
        for _, fit in ipairs({ "stretch", "contain", "cover", "none" }) do
            sample(r, fit, { image = test, fit = fit }, 110, 110)
        end

        c = card(p, "align", "Em contain a imagem encosta numa borda; em cover escolhe qual parte do recorte permanece.")
        r = samples(c, 10)
        for _, a in ipairs({ "start", "center", "end" }) do
            sample(r, "contain / " .. a, { image = test, fit = "contain", align = a }, 110, 110)
        end
        for _, a in ipairs({ "start", "end" }) do
            sample(r, "cover / " .. a, { image = test, fit = "cover", align = a }, 110, 110)
        end

        c = card(p, "filter", "Pixel art 8×8 ampliada 12×: nearest preserva os pixels, linear os borra.")
        r = samples(c, 16)
        sample(r, "linear", { image = Samples.sprite() }, 96, 96)
        sample(r, "nearest", { image = Samples.sprite(), filter = "nearest" }, 96, 96)
        sample(r, "nearest, 1:1", { image = Samples.sprite(), filter = "nearest", fit = "none" }, 96, 96)

        c = card(p, "region", "Cada ícone do atlas 64×16 é uma região 16×16, ampliada 4×.")
        r = samples(c, 12)
        atlas:setFilter("nearest", "nearest")
        for i, name in ipairs({ "círculo", "losango", "quadrado", "triângulo" }) do
            sample(r, name, { image = atlas, region = { (i - 1) * 16, 0, 16, 16 } }, 64, 64)
        end
        sample(r, "atlas inteiro", { image = atlas, fit = "contain" }, 128, 64)

        c = card(p, "tint e opacidade", "tint multiplica a cor da imagem; a opacidade do elemento vem do slider.")
        r = samples(c, 12)
        local images = {}
        local tints = { { nil, "original" }, { { 1, 0.5, 0.5 }, "vermelho" }, { { 0.5, 1, 0.6 }, "verde" },
            { { 0.6, 0.7, 1 }, "azul" }, { { 0.4, 0.4, 0.4 }, "escurecida" } }
        for _, t in ipairs(tints) do
            images[#images + 1] = sample(r, t[2], { image = ok and logo or test, fit = "contain", tint = t[1] }, 80, 80)
        end
        local sl = c:add(GUI.Slider.new({ min = 0, max = 1, step = 0.05, value = 1, layoutProps = AUTO }))
        sl:on("change", function(ev)
            for _, im in ipairs(images) do im.opacity = ev.value end
            say(("Opacidade: %d%%"):format(ev.value * 100))
        end)

        c = card(p, "shader", "Shader aplicado só à imagem (o anterior é restaurado). Os uniforms amount e time vão por conta do widget; o slider muda amount.")
        local shaded = {}
        local base = ok and logo or test
        r = samples(c, 10)
        sample(r, "sem shader", { image = base, fit = "contain" }, 90, 90)
        local failed
        for _, name in ipairs(Shaders.names) do
            local sh, err = Shaders.get(name)
            if sh then
                local uniforms = { amount = 1 }
                shaded[#shaded + 1] = { img = sample(r, name, { image = base, fit = "contain", shader = sh,
                    uniforms = uniforms }, 90, 90), uniforms = uniforms }
            else
                failed = (failed and failed .. "; " or "") .. name .. ": " .. tostring(err)
            end
        end
        if failed then
            c:add(GUI.Label.new({ text = "Falha ao compilar: " .. failed, wrap = true, layoutProps = AUTO,
                style = { fg = "@accent" } }))
        end
        local row2 = row(c, 10)
        row2:add(GUI.Label.new(autoW({ text = "amount" })))
        local amt = row2:add(GUI.Slider.new({ min = 0, max = 1, step = 0.01, value = 1, layoutProps = { grow = 1, height = "auto" } }))
        amt:on("change", function(ev)
            for _, s in ipairs(shaded) do s.uniforms.amount = ev.value end
            say(("Shader amount: %.2f"):format(ev.value))
        end)

        c = card(p, "shader + region + cover", "O shader também vale com trechos de atlas e recortes; aqui o atlas com ondulação e a imagem com cover e mosaico.")
        r = samples(c, 12)
        local wave, pix = Shaders.get("wave"), Shaders.get("pixelate")
        sample(r, "região + wave", { image = atlas, region = { 0, 0, 16, 16 }, shader = wave, uniforms = { amount = 1 } }, 80, 80)
        sample(r, "atlas + pulse", { image = atlas, fit = "contain", shader = Shaders.get("pulse"), uniforms = { amount = 1 } }, 128, 64)
        sample(r, "cover + pixelate", { image = test, fit = "cover", shader = pix, uniforms = { amount = 0.9 } }, 110, 80)
        sample(r, "tint + sepia", { image = base, fit = "contain", tint = { 1, 0.9, 0.8 }, shader = Shaders.get("sepia"),
            uniforms = { amount = 1 } }, 80, 80)
        addPage(p, "Imagens")
    end

    -- Page: Icons ----------------------------------------------------------------------------
    do
        local p = page("Ícones", "Ícones 16×16 por nome: icon = \"folder\" ou \"food:Apple\". Créditos: Farm-Fresh Web Icons (CC BY 3.0) e Pixel Food (CC0).")

        local c = card(p, "Navegador", "Digite para filtrar os 4 mil ícones (lista virtualizada). Selecione um para ver ampliado e copiar o nome com Ctrl+C no campo.")
        local all = {}
        for name in pairs(GUI.Icons.getSet("fatcow").icons) do all[#all + 1] = name end
        table.sort(all)
        for name in pairs(GUI.Icons.getSet("food").icons) do all[#all + 1] = "food:" .. name end
        local shown = all
        local search = c:add(GUI.TextInput.new({ placeholder = "Filtrar (ex.: folder, arrow, food:)", layoutProps = AUTO }))
        local big = GUI.Label.new({ text = "(nenhum selecionado)", icon = "folder", iconSize = 64, layoutProps = AUTO })
        local list = GUI.List.new({ items = all, layoutProps = { height = 200 },
            getIcon = function(item) return item end })
        c:add(list)
        c:add(big)
        search:on("change", function(ev)
            local q, out = ev.text:lower(), {}
            for _, name in ipairs(all) do
                if q == "" or name:lower():find(q, 1, true) then out[#out + 1] = name end
            end
            shown = out
            list:setItems(out)
            say(#out .. " ícones")
        end)
        list:on("change", function(ev)
            local name = shown[ev.indices[1]]
            if name then
                big:setIcon(name)
                big:setText(name)
                say("Ícone: " .. name)
            end
        end)

        c = card(p, "Button", "icon, iconPosition (left/right) e iconSize. Sem texto vira botão só de ícone; desativado esmaece o ícone.")
        local r = row(c)
        r:add(GUI.Button.new(autoW({ text = "Abrir", icon = "folder" })))
        r:add(GUI.Button.new(autoW({ text = "Próximo", icon = "arrow_right", iconPosition = "right" })))
        r:add(GUI.Button.new(autoW({ text = "Maçã", icon = "food:Apple", iconSize = 32 })))
        r:add(GUI.Button.new(autoW({ icon = "diskette" })))
        r:add(GUI.Button.new(autoW({ icon = "cross" })))
        r:add(GUI.Button.new(autoW({ text = "Desativado", icon = "lock", enabled = false })))

        c = card(p, "Label", "icon antes do texto (ignorado com wrap ou markup).")
        r = row(c, 16)
        r:add(GUI.Label.new(autoW({ text = "Aviso", icon = "error" })))
        r:add(GUI.Label.new(autoW({ text = "Informação", icon = "information" })))
        r:add(GUI.Label.new(autoW({ text = "Pronto", icon = "accept_button" })))

        c = card(p, "Tabs", "addTab(título, conteúdo, índice, ícone) ou setTabIcon(i, ícone).")
        local tabs = c:add(GUI.Tabs.new({ layoutProps = { height = 90 } }))
        tabs:addTab("Arquivos", nil, nil, "folder")
        tabs:addTab("Imagens", nil, nil, "picture")
        tabs:addTab("Música", nil, nil, "music")
        tabs:addTab("Bloqueada", nil, nil, "lock")
        tabs:setTabEnabled(4, false)

        c = card(p, "List, Tree e Table", "List: item.icon ou getIcon; Tree: node.icon; Table: col.icon(row) e headerIcon.")
        r = row(c, 12)
        r.layoutProps = { height = 170 }
        r:add(GUI.List.new({ layoutProps = { width = 130, height = 160 }, items = {
            { text = "Documentos", icon = "folder" }, { text = "Imagens", icon = "picture" },
            { text = "Música", icon = "music" }, { text = "Vídeos", icon = "film" }, { text = "Sem ícone" } } }))
        r:add(GUI.Tree.new({ layoutProps = { width = 170, height = 160 }, nodes = {
            { text = "projeto", icon = "folder", expanded = true, children = {
                { text = "main.lua", icon = "page_white_code" }, { text = "leia-me.txt", icon = "page_white_text" },
                { text = "assets", icon = "folder", children = { { text = "logo.png", icon = "picture" } } } } } } }))
        r:add(GUI.Table.new({ layoutProps = { width = 260, height = 160 },
            columns = {
                { title = "Item", key = "name", width = 140, headerIcon = "tag",
                    icon = function(row) return row.icon end },
                { title = "Qtd", key = "qty", align = "right" },
            },
            rows = { { name = "Maçã", qty = 3, icon = "food:Apple" }, { name = "Pão", qty = 2, icon = "food:Bread" },
                { name = "Cerveja", qty = 6, icon = "food:Beer" }, { name = "Sem ícone", qty = 1 } } }))

        c = card(p, "Checkbox, Radio, Toggle, Dropdown, ComboBox e Accordion", "icon fica entre o indicador e o texto; nas opções de Dropdown/ComboBox ({ text, icon }) aparece no campo (Dropdown) e na lista; no Accordion, em addSection(..., { icon = ... }).")
        r = row(c, 16)
        r:add(GUI.Checkbox.new(autoW({ text = "Salvar", icon = "diskette", checked = true })))
        r:add(GUI.Radio.new(autoW({ text = "Rede", icon = "server", group = "ico", checked = true })))
        r:add(GUI.Radio.new(autoW({ text = "Disco", icon = "drive", group = "ico" })))
        r:add(GUI.Toggle.new(autoW({ text = "Bloqueio", icon = "lock" })))
        r:add(GUI.Checkbox.new(autoW({ text = "Desativado", icon = "cross", enabled = false })))
        r = row(c, 12)
        local opts = { { text = "Maçã", icon = "food:Apple" }, { text = "Pão", icon = "food:Bread" },
            { text = "Cerveja", icon = "food:Beer" } }
        r:add(GUI.Dropdown.new({ options = opts, selected = 1, layoutProps = { width = 160, height = "auto" } }))
        r:add(GUI.ComboBox.new({ options = opts, text = "Maçã", layoutProps = { width = 160, height = "auto" } }))
        local acc = c:add(GUI.Accordion.new({ multiple = true, layoutProps = { height = "auto" } }))
        acc:addSection("Arquivos", GUI.Label.new({ text = "  conteúdo", h = 24 }), { icon = "folder", open = true })
        acc:addSection("Imagens", GUI.Label.new({ text = "  conteúdo", h = 24 }), { icon = "picture" })
        acc:addSection("Bloqueada", GUI.Label.new({ text = "  conteúdo", h = 24 }), { icon = "lock", enabled = false })

        c = card(p, "Menu e Window", "Itens de menu com icon (a coluna do marcador alarga sozinha); janelas com icon na barra de título.")
        r = row(c)
        local mb = r:add(GUI.Button.new(autoW({ text = "Menu com ícones", icon = "application_form" })))
        mb:on("action", function()
            local bx, by = mb:getGlobalPosition()
            GUI.Menu.show(gui, {
                { text = "Novo", icon = "page_white", shortcut = "Ctrl+N", action = function() say("Menu: Novo") end },
                { text = "Abrir", icon = "folder", shortcut = "Ctrl+O", action = function() say("Menu: Abrir") end },
                { text = "Salvar", icon = "diskette", shortcut = "Ctrl+S", action = function() say("Menu: Salvar") end },
                { separator = true },
                { text = "Sem ícone", checked = true },
                { text = "Desativado", icon = "lock", enabled = false },
            }, bx, by + mb.h)
        end)
        local wn = 0
        local wb = r:add(GUI.Button.new(autoW({ text = "Janela com ícone", icon = "application" })))
        wb:on("action", function()
            wn = wn + 1
            local win = gui:createWindow({ title = "Janela " .. wn, icon = "folder_page", x = 280 + wn * 24 % 200,
                y = 140 + wn * 24 % 160, w = 260, h = 140 })
            win:add(GUI.Label.new({ text = "O ícone fica na barra de título.", icon = "information", layoutProps = AUTO }))
        end)
        addPage(p, "Ícones")
    end

    -- Page: Graphs ---------------------------------------------------------------------------
    do
        local p = page("Grafos de nós", "GraphEditor: nós com portas, ligações em curva, pan e zoom (estilo Blender / Shader Graph).")
        local c = card(p, "GraphEditor", "Arraste de uma porta a outra para ligar (só tipos compatíveis; sem ciclos). Arraste o fundo para selecionar em caixa (Shift soma); botão do meio ou direito move a vista; a roda dá zoom. Delete remove; Ctrl+A seleciona tudo; Home enquadra. Soltar uma ligação no vazio cria um nó.")
        local ge = c:add(GUI.GraphEditor.new({ snap = 4, layoutProps = { height = 360 } }))

        -- Body of a node that shows a color sample.
        local function swatch(col)
            return function(r, _, x, y, w, h, z)
                r:rect(x + 8 * z, y + 2 * z, w - 16 * z, h - 4 * z, col, 3 * z)
            end
        end
        ge:addNode({ id = "color", title = "Cor", x = 30, y = 40, color = { 0.65, 0.5, 0.1 },
            outputs = { { name = "RGB", type = "color" } }, bodyHeight = 26, draw = swatch({ 0.95, 0.55, 0.2 }) })
        ge:addNode({ id = "tex", title = "Textura", x = 30, y = 190, color = { 0.7, 0.4, 0.15 },
            outputs = { { name = "RGB", type = "color" }, { name = "Alfa", type = "float" } } })
        ge:addNode({ id = "mix", title = "Misturar", x = 270, y = 80, color = { 0.2, 0.5, 0.35 },
            inputs = { { name = "A", type = "color" }, { name = "B", type = "color" }, { name = "Fator", type = "float" } },
            outputs = { { name = "Resultado", type = "color" } } })
        ge:addNode({ id = "out", title = "Saída", x = 520, y = 110, color = { 0.6, 0.2, 0.25 },
            inputs = { { name = "Cor", type = "color" }, { name = "Opacidade", type = "float" } } })
        ge:connect("color", 1, "mix", 1)
        ge:connect("tex", 1, "mix", 2)
        ge:connect("tex", 2, "mix", 3)
        ge:connect("mix", 1, "out", 1)

        local count = 0
        ge:on("connect", function(ev) say("Ligou " .. ev.link.fromNode .. " → " .. ev.link.toNode) end)
        ge:on("disconnect", function(ev) say("Desligou " .. ev.link.fromNode .. " → " .. ev.link.toNode) end)
        ge:on("select", function(ev) say(#ev.selection .. " nó(s) selecionado(s)") end)
        ge:on("linkrelease", function(ev)
            count = count + 1
            local node = ge:addNode({ title = "Nó " .. count, x = ev.x, y = ev.y,
                inputs = { { name = "Entrada", type = "any" } }, outputs = { { name = "Saída", type = "any" } } })
            local ok = false
            if ev.output then ok = ge:connect(ev.node.id, ev.port, node.id, 1) ~= nil
            else ok = ge:connect(node.id, 1, ev.node.id, ev.port) ~= nil end
            say(ok and "Nó criado e ligado" or "Nó criado")
        end)
        addPage(p, "Grafos")
    end

    -- Page: Windows --------------------------------------------------------------------------
    do
        local p = page("Janelas", "Janelas independentes: arraste pela barra, redimensione pelas bordas, clique para trazer à frente.")
        local n = 0

        local c = card(p, "Janela comum", "Cada clique abre uma nova janela com campo de texto, área multilinha e botão.")
        local open = c:add(GUI.Button.new(autoW({ text = "Nova janela" })))
        open:on("action", function()
            n = n + 1
            local ed = gui:createWindow({ title = "Editor " .. n, x = 260 + n * 24 % 200, y = 120 + n * 24 % 160, w = 320, h = 280 })
            ed.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            local greeting = ed:add(GUI.Label.new({ text = "Digite seu nome:", layoutProps = AUTO }))
            local name = ed:add(GUI.TextInput.new({ placeholder = "Nome", layoutProps = AUTO }))
            ed:add(GUI.TextArea.new({ placeholder = "Anotações", rows = 4, layoutProps = AUTO }))
            local hello = ed:add(GUI.Button.new({ text = "Cumprimentar", layoutProps = AUTO }))
            local function greet()
                local t = name:getText()
                greeting:setText(#t > 0 and ("Olá, " .. t .. "!") or "Digite seu nome:")
            end
            hello:on("action", greet)
            name:on("submit", greet)
        end)

        c = card(p, "Aplicativos", "Programas completos feitos só com widgets da biblioteca (examples/apps/): cada clique abre uma janela nova.")
        local apps = 0
        local function openApp(module)
            apps = apps + 1
            local off = (apps - 1) % 6 * 28
            require("love-gui.examples.apps." .. module).build(gui, { window = { x = 90 + off, y = 40 + off } })
        end
        local ab = c:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
        ab:setLayout("flex", { direction = "row", gap = 8 })
        local editorBtn = ab:add(GUI.Button.new(autoW({ text = "Editor de texto" })))
        editorBtn:on("action", function() openApp("text_editor") end)
        local pickerBtn = ab:add(GUI.Button.new(autoW({ text = "Seletor de cores" })))
        pickerBtn:on("action", function() openApp("color_picker") end)
        local shaderBtn = ab:add(GUI.Button.new(autoW({ text = "Editor de shaders" })))
        shaderBtn:on("action", function() openApp("shader_editor") end)

        c = card(p, "Janela modal", "Um véu bloqueia o resto; Esc/clique fora ou OK fecham.")
        local mb = c:add(GUI.Button.new(autoW({ text = "Abrir modal" })))
        mb:on("action", function()
            local dlg = gui:createWindow({ title = "Confirmar", x = 360, y = 220, w = 260, h = 130,
                modal = true, resizable = false, minimizable = false, maximizable = false })
            dlg.content:setLayout("flex", { direction = "column", gap = 8, padding = 10 })
            dlg:add(GUI.Label.new({ text = "Esta janela é modal.", layoutProps = AUTO }))
            local ok = dlg:add(GUI.Button.new({ text = "OK", layoutProps = AUTO }))
            ok:on("action", function() dlg:close() end)
            dlg:on("outsideclick", function() dlg:close() end)
        end)

        c = card(p, "Diálogo de arquivos", "GUI.FileDialog.show: abrir, salvar (com filtro e confirmação de sobrescrita) e escolher pasta, sobre love.filesystem.")
        local fr = c:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
        fr:setLayout("flex", { direction = "row", gap = 8 })
        local filters = { { name = "Texto", patterns = { "*.txt", "*.md" } }, { name = "Lua", patterns = { "*.lua" } },
            { name = "Todos", patterns = { "*" } } }
        local function fileBtn(text, mode, extra)
            local b = fr:add(GUI.Button.new(autoW({ text = text })))
            b:on("action", function()
                local opts = { mode = mode, filters = filters,
                    onSelect = function(path) say(mode .. ": /" .. path) end,
                    onCancel = function() say(mode .. ": cancelado") end }
                for k, v in pairs(extra or {}) do opts[k] = v end
                GUI.FileDialog.show(gui, opts)
            end)
        end
        fileBtn("Abrir...", "open")
        fileBtn("Salvar como...", "save", { name = "nota.txt" })
        fileBtn("Escolher pasta...", "directory")

        c = card(p, "Milhares de filhos", "5 mil botões num container rolável: desenho e mouse só no que está visível.")
        local mb2 = c:add(GUI.Button.new(autoW({ text = "Abrir janela" })))
        mb2:on("action", function()
            local w = gui:createWindow({ title = "Milhares de filhos", x = 200, y = 100, w = 440, h = 300 })
            w.content:setLayout("flex", { direction = "column", gap = 4, padding = 4 })
            local info = w:add(GUI.Label.new({ text = "Role e clique num botão", layoutProps = AUTO }))
            local panel = w:add(GUI.Container.new({ overflow = "auto", layoutProps = { grow = 1 } }))
            local COUNT, COLS = 5000, 12
            for i = 1, COUNT do
                local b = GUI.Button.new({ text = tostring(i), w = 56, h = 22,
                    x = ((i - 1) % COLS) * 60, y = math.floor((i - 1) / COLS) * 26 })
                b:on("action", function() info:setText("Botão " .. i .. " de " .. COUNT) end)
                panel:add(b)
            end
        end)

        c = card(p, "Console", "GUI.Console.window: LogView + campo de comando com histórico (↑/↓). Experimente help, echo, log, tema e clear.")
        local cb = c:add(GUI.Button.new(autoW({ text = "Abrir console" })))
        cb:on("action", function()
            local _, con = GUI.Console.window(gui, { title = "Console", x = 120, y = 90 })
            con:info("Digite help para ver os comandos.")
            con:register("echo", function(args) return table.concat(args, " ") end, "ecoa os argumentos")
            con:register("log", function(args)
                local level = args[1] or "info"
                con:print(table.concat(args, " ", 2), level)
            end, "log <nível> <texto> (info, warn, error, success, debug)")
            con:register("tema", function(args)
                if not args[1] then return "uso: tema <nome>" end
                gui:setTheme(args[1])
            end, "troca o tema")
        end)
        addPage(p, "Janelas")
    end

    -- Page: Core -----------------------------------------------------------------------------
    do
        local p = page("Núcleo", "Comportamentos do sistema de elementos: captura do mouse, propagação de eventos, clipping e foco.")

        local function box(name, x, y, w, h)
            local b = GUI.Button.new({ text = name, x = x, y = y, w = w, h = h })
            return b
        end
        local function stage(parent, title, hint, height)
            local c = card(parent, title, hint)
            local s = GUI.Container.new({ layoutProps = { height = height } })
            c:add(s)
            return s
        end

        local dragStage = stage(p, "Arraste com captura", "A caixa continua sendo arrastada mesmo com o mouse fora dela.", 120)
        local drag = box("arraste-me", 20, 20, 150, 60)
        drag:on("mousedown", function(ev)
            drag:captureMouse()
            drag.grabX, drag.grabY = ev.lx, ev.ly
            drag.dragging = true
        end)
        drag:on("mousemove", function(ev)
            if drag.dragging then
                local sx, sy = dragStage:getGlobalPosition()
                -- The stage clips the children: without a limit, the box would vanish when going past the edge
                -- (the mouse stays captured, only the box is restricted to the stage).
                local nx = math.max(0, math.min(dragStage.w - drag.w, ev.x - sx - drag.grabX))
                local ny = math.max(0, math.min(dragStage.h - drag.h, ev.y - sy - drag.grabY))
                drag:setPosition(nx, ny)
            end
        end)
        drag:on("mouseup", function() drag.dragging = false; drag:releaseMouse() end)
        dragStage:add(drag)

        local bubbleStage = stage(p, "Propagação", "O clique no filho também chega ao pai (bubbling).", 130)
        -- The parent's text stays vertically centered; the child takes only the bottom half
        -- (and the parent's text on the right) so one does not cover the other.
        local parent = box("pai", 20, 10, 260, 110)
        parent.align = "right"
        local child = box("filho", 10, 60, 120, 40)
        local pc, cc = 0, 0
        parent:on("click", function() pc = pc + 1; parent:setText("pai: " .. pc) end)
        child:on("click", function() cc = cc + 1; child:setText("filho: " .. cc) end)
        parent:add(child)
        bubbleStage:add(parent)

        local clipStage = stage(p, "Clipping aninhado", "O filho maior que o painel é recortado pelas bordas dele.", 130)
        local clip = GUI.Container.new({ x = 20, y = 15, w = 180, h = 100 })
        local big = box("filho maior que o painel", 70, 30, 220, 90)
        big.align = "left" -- the start of the text stays visible; the end is cut off by the panel
        clip:add(big)
        clipStage:add(clip)
        addPage(p, "Núcleo")
    end

    -- Navigation -----------------------------------------------------------------------------
    nav:setItems(names)
    local function show(i)
        for k, pg in ipairs(pages) do pg.visible = (k == i) end
        stage:invalidateLayout()
    end
    nav:on("change", function(ev) if ev.indices[1] then show(ev.indices[1]); say(names[ev.indices[1]]) end end)
    nav:select(1)
    show(1)

    -- Status bar -----------------------------------------------------------------------------
    local bar = GUI.Container.new({ layoutProps = { height = 24 } })
    bar:setLayout("flex", { direction = "row", gap = 8, padding = { left = 12, top = 3, right = 12, bottom = 3 }, align = "center" })
    status = bar:add(GUI.Label.new({ text = "Pronto", layoutProps = { grow = 1, height = "auto" } }))
    -- FPS and GC memory (render/stats.lua); fixed width so the text does not shift the rest of the bar.
    local perf = bar:add(GUI.Label.new({ text = "", align = "right", layoutProps = { width = 330, height = "auto" },
        style = { fg = "@textDisabled" } }))
    local stats = Stats.new()
    function perf:updateSelf(dt)
        stats:tick(dt)
        local text = stats:format()
        -- Fixed width and one line: the new text does not change the layout. `setText` would invalidate the whole
        -- tree (relayout of hundreds of KB) on every update of the meter, skewing the reading.
        self.text = text
    end
    bar:add(GUI.Label.new({ text = "F12 depuração", layoutProps = { width = "auto", height = "auto" },
        style = { fg = "@textDisabled" } }))
    app:add(bar)

    function app:resize(w, h) self:setSize(w, h) end
    return app
end

return Showcase
