-- Galeria de widgets: barra superior (tema), categorias à esquerda, uma página por assunto e
-- barra de status. Cada página é um Container rolável com "cartões" (um por widget/grupo).
-- Uso: local app = require("love-gui.examples.showcase").build(gui); app:resize(w, h)
local GUI = require("love-gui")

local Showcase = {}

local AUTO = { height = "auto" }

-- Título na cor de destaque do tema (legível em qualquer tema).
local function heading(text, size, props)
    props = props or {}
    props.text = text
    props.layoutProps = props.layoutProps or AUTO
    props.style = { fg = "@accent", fontSize = size }
    return GUI.Label.new(props)
end

local THEMES = { "dark", "light", "classic", "win98", "flat", "cs2d" }

-- ---------------------------------------------------------------------------------------------
-- Construtores de layout

-- Linha horizontal transparente (filhos com altura própria, centralizados na vertical).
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

-- Cartão: painel com título, descrição curta e um corpo em coluna.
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

-- Página rolável (coluna de cartões).
local function page(title, subtitle)
    local p = GUI.Container.new({ transparent = true, overflow = "auto", layoutProps = { grow = 1 }, visible = false })
    p:setLayout("flex", { direction = "column", gap = 12, padding = 14 })
    p:add(heading(title, 20))
    p:add(GUI.Label.new({ text = subtitle, wrap = true, layoutProps = AUTO }))
    return p
end

-- ---------------------------------------------------------------------------------------------

function Showcase.build(gui)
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
    top:add(GUI.Label.new({ text = "Tema", layoutProps = { width = "auto", height = "auto" } }))
    local themeDD = top:add(GUI.Dropdown.new({ options = THEMES, selected = 1, layoutProps = { width = 120, height = "auto" } }))
    themeDD:on("change", function(ev) gui:setTheme(ev.item); say("Tema: " .. ev.item) end)
    app:add(top)

    -- Corpo: categorias | páginas --------------------------------------------------------------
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

    -- Página: Início -------------------------------------------------------------------------
    do
        local p = page("Início", "Biblioteca GUI para LÖVE 12. Escolha uma categoria à esquerda; troque o tema pela barra superior (ou F1–F6) e use F12 para o modo de depuração.")
        local c = card(p, "O que há aqui")
        for _, line in ipairs({
            "Botões e seleção — Button, Checkbox, Radio, Toggle",
            "Entradas — TextInput, TextArea, SpinBox, Slider, Dropdown, ProgressBar",
            "Listas e dados — List, Tree, Table, ListView",
            "Menus e avisos — Menu, Toast, Tooltip, Tabs",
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

    -- Página: Botões e seleção ---------------------------------------------------------------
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

        c = card(p, "Radio", "Itens do mesmo group são exclusivos.")
        r = row(c, 16)
        for i, q in ipairs({ "Baixa", "Média", "Alta" }) do
            local rd = r:add(GUI.Radio.new(autoW({ text = q, group = "quality", checked = i == 2 })))
            rd:on("change", function(ev) if ev.value then say("Qualidade: " .. q) end end)
        end
        addPage(p, "Botões e seleção")
    end

    -- Página: Entradas -----------------------------------------------------------------------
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
        addPage(p, "Entradas")
    end

    -- Página: Listas e dados -----------------------------------------------------------------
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

    -- Página: Menus e avisos -----------------------------------------------------------------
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
        addPage(p, "Menus e avisos")
    end

    -- Página: Layout -------------------------------------------------------------------------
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

        c = card(p, "Overflow", "O conteúdo não é comprimido: o container ganha barras de rolagem.")
        local o = GUI.Container.new({ overflow = "auto", layoutProps = { height = 120 } })
        o:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        for i = 1, 8 do o:add(tile("Linha " .. i .. " (largura fixa 420)", { layoutProps = { width = 420, height = 24 } })) end
        c:add(o)
        addPage(p, "Layout")
    end

    -- Página: Janelas ------------------------------------------------------------------------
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
        addPage(p, "Janelas")
    end

    -- Página: Núcleo -------------------------------------------------------------------------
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

        local s = stage(p, "Arraste com captura", "A caixa continua sendo arrastada mesmo com o mouse fora dela.", 120)
        local drag = box("arraste-me", 20, 20, 150, 60)
        drag:on("mousedown", function(ev)
            drag:captureMouse()
            drag.grabX, drag.grabY = ev.lx, ev.ly
            drag.dragging = true
        end)
        drag:on("mousemove", function(ev)
            if drag.dragging then
                local sx, sy = s:getGlobalPosition()
                drag:setPosition(ev.x - sx - drag.grabX, ev.y - sy - drag.grabY)
            end
        end)
        drag:on("mouseup", function() drag.dragging = false; drag:releaseMouse() end)
        s:add(drag)

        s = stage(p, "Propagação", "O clique no filho também chega ao pai (bubbling).", 130)
        local parent = box("pai", 20, 15, 260, 100)
        local child = box("filho", 20, 40, 120, 40)
        local pc, cc = 0, 0
        parent:on("click", function() pc = pc + 1; parent:setText("pai: " .. pc) end)
        child:on("click", function() cc = cc + 1; child:setText("filho: " .. cc) end)
        parent:add(child)
        s:add(parent)

        s = stage(p, "Clipping aninhado", "O filho maior que o painel é recortado pelas bordas dele.", 130)
        local clip = GUI.Container.new({ x = 20, y = 15, w = 180, h = 100 })
        clip:add(box("filho maior que o painel", 70, 30, 220, 90))
        s:add(clip)
        addPage(p, "Núcleo")
    end

    -- Navegação ------------------------------------------------------------------------------
    nav:setItems(names)
    local function show(i)
        for k, pg in ipairs(pages) do pg.visible = (k == i) end
        stage:invalidateLayout()
    end
    nav:on("change", function(ev) if ev.indices[1] then show(ev.indices[1]); say(names[ev.indices[1]]) end end)
    nav:select(1)
    show(1)

    -- Barra de status ------------------------------------------------------------------------
    local bar = GUI.Container.new({ layoutProps = { height = 24 } })
    bar:setLayout("flex", { direction = "row", gap = 8, padding = { left = 12, top = 3, right = 12, bottom = 3 }, align = "center" })
    status = bar:add(GUI.Label.new({ text = "Pronto", layoutProps = { grow = 1, height = "auto" } }))
    bar:add(GUI.Label.new({ text = "F1–F6 tema · F12 depuração", layoutProps = { width = "auto", height = "auto" },
        style = { fg = "@textDisabled" } }))
    app:add(bar)

    function app:resize(w, h) self:setSize(w, h) end
    -- Mantém o seletor de tema em dia quando o tema muda por fora (teclas F1–F6).
    function app:setTheme(name)
        gui:setTheme(name)
        for i, t in ipairs(THEMES) do if t == name then themeDD:setSelected(i, true) end end
    end
    return app
end

return Showcase
