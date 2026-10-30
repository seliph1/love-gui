local GUI = require("love-gui.gui")

local gui

-- Caixa de demonstração: toda a aparência vem do tema (estilo "button" + estados).
-- F1..F5 trocam entre classic, dark, light, win98, flat e cs2d (F6) sem tocar no código dos elementos.
local Box = GUI.Element:extend()
Box.styleName = "button"

function Box:drawSelf(r, x, y)
    GUI.Style.drawBackground(self, r, x, y) -- skin do tema, ou bg/borda
    local pad = self:getStyle("padding", 6)
    -- texto numa linha, centralizado na vertical; o scissor do pai o corta se vazar
    r:printIn(self.label or self.name or "", x + pad, y, self.w - 2 * pad, self.h, "left",
        self:getStyle("fg"), GUI.Style.font(self, r))
end

local function box(name, x, y, w, h)
    local b = Box:create({ name = name, x = x, y = y, w = w, h = h })
    b:on("mousedown", function() b.pressed = true end)
    b:on("mouseup", function() b.pressed = false end)
    return b
end

function love.load(args)
    love.keyboard.setKeyRepeat(true) -- necessário para repetir Backspace/setas nos campos de texto
    -- `love . --test` executa a suíte de testes e encerra.
    for _, a in ipairs(args or {}) do
        if a == "--test" then
            local ok = require("love-gui.testing.test_runner").run(require("love-gui.tests"))
            love.event.quit(ok and 0 or 1)
            return
        elseif a == "--bench" then
            -- `love . --bench [filtro]` mede layout/update/hit-test/draw (ver docs/performance.md).
            local filter
            for i, v in ipairs(args) do if v == "--bench" then filter = args[i + 1] end end
            require("love-gui.testing.benchmark").run({ filter = filter })
            love.event.quit(0)
            return
        end
    end

    gui = GUI.new()

    -- Arraste com captura do mouse: continua funcionando fora dos limites.
    local drag = box("arraste-me", 60, 60, 160, 70)
    drag:on("mousedown", function(ev)
        drag:captureMouse()
        drag.grabX, drag.grabY = ev.lx, ev.ly
        drag:bringToFront()
    end)
    drag:on("mousemove", function(ev)
        if drag.pressed then
            drag:setPosition(ev.x - drag.grabX, ev.y - drag.grabY)
        end
    end)
    drag:on("mouseup", function() drag:releaseMouse() end)
    gui:add(drag)

    -- Cliques e propagação: o clique no filho também chega ao pai.
    local parent = box("pai (clique)", 300, 60, 220, 140)
    local child = box("filho", 20, 50, 100, 60)
    local pc, cc = 0, 0
    parent:on("click", function() pc = pc + 1; parent.label = "pai cliques: " .. pc end)
    child:on("click", function() cc = cc + 1; child.label = "filho: " .. cc end)
    parent:add(child)
    gui:add(parent)

    -- Foco e teclado: clique para focar, digite para ver o texto.
    local field = box("campo", 60, 220, 300, 40)
    field.focusable = true
    field.text = ""
    field:on("textinput", function(ev) field.text = field.text .. ev.text; field.label = field.text end)
    field:on("keydown", function(ev)
        if ev.key == "backspace" then
            field.text = field.text:sub(1, -2); field.label = field.text
        end
    end)
    gui:add(field)

    -- Clipping aninhado: o filho grande vaza do painel, mas é recortado por ele.
    local panel = box("painel (clipChildren)", 560, 60, 180, 140)
    panel.clipChildren = true
    local big = box("filho maior que o painel", 100, 50, 200, 120)
    panel:add(big)
    gui:add(panel)

    -- Elemento desativado: bloqueia cliques mas não reage.
    local off = box("desativado", 400, 220, 120, 40)
    off.enabled = false
    gui:add(off)

    -- Formulário de configurações com os widgets da Fase 6 (layout Flex em coluna).
    local form = GUI.Container.new({ x = 60, y = 290, w = 300, h = 290 })
    form:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
    local auto = { height = "auto" }
    form:add(GUI.Label.new({ text = "Configurações", layoutProps = auto }))
    form:add(GUI.Separator.new())
    local sound = form:add(GUI.Checkbox.new({ text = "Som ligado", checked = true, layoutProps = auto }))
    form:add(GUI.Radio.new({ text = "Qualidade baixa", group = "q", layoutProps = auto }))
    form:add(GUI.Radio.new({ text = "Qualidade alta", group = "q", checked = true, layoutProps = auto }))
    form:add(GUI.Toggle.new({ text = "Tela cheia", layoutProps = auto }))
    local volume = form:add(GUI.Slider.new({ min = 0, max = 100, step = 1, value = 40, layoutProps = auto }))
    local bar = form:add(GUI.ProgressBar.new({ max = 100, value = 40, layoutProps = auto , lerp = true}))
    local apply = form:add(GUI.Button.new({ text = "Aplicar", layoutProps = auto }))
    volume:on("change", function(ev) bar:setValue(ev.value) end)
    apply:on("action", function()
        apply:setText("Aplicado!")
        GUI.Toast.show(gui, "Configurações salvas (volume " .. math.floor(volume.value) .. ")", { kind = "success" })
    end)
    sound:on("change", function(ev)
        volume:setEnabled(ev.value)
        GUI.Toast.show(gui, ev.value and "Som ligado" or "Som desligado", { kind = ev.value and "info" or "warning", duration = 2 })
    end)
    GUI.Tooltip.attach(apply, "Salva as configurações")
    gui:add(form)
    
    -- Janelas (Fase 7): arraste pela barra de título; clique para trazer para a frente.
    local w1 = gui:createWindow({ title = "Propriedades", x = 420, y = 300, w = 260, h = 170 })
    w1.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
    w1:add(GUI.Label.new({ text = "Janela arrastável", layoutProps = auto }))
    w1:add(GUI.Slider.new({ min = 0, max = 100, value = 30, layoutProps = auto }))
    local closeBtn = w1:add(GUI.Button.new({ text = "Fechar", layoutProps = auto }))
    closeBtn:on("action", function() w1:close() end)
    local modalBtn = w1:add(GUI.Button.new({ text = "Abrir modal", layoutProps = auto }))
    modalBtn:on("action", function()
        local dlg = gui:createWindow({ title = "Confirmar", x = 360, y = 220, w = 240, h = 120,
            modal = true, resizable = false, minimizable = false, maximizable = false })
        dlg.content:setLayout("flex", { direction = "column", gap = 8, padding = 10 })
        dlg:add(GUI.Label.new({ text = "Esta janela é modal.", layoutProps = auto }))
        local ok = dlg:add(GUI.Button.new({ text = "OK", layoutProps = auto }))
        ok:on("action", function() dlg:close() end)
        dlg:on("outsideclick", function() dlg:close() end)
    end)
    gui:createWindow({ title = "Outra janela", x = 520, y = 360, w = 240, h = 150 })
        :add(GUI.Label.new({ text = "Sobreposta", x = 8, y = 8, w = 200, h = 20 }))

    -- overflow (como no CSS): ao reduzir a janela o conteúdo não é comprimido, ganha barras de rolagem.
    local ov = gui:createWindow({ title = "Overflow", x = 40, y = 420, w = 260, h = 140 })
    ov.content:setOverflow("auto")
    ov.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
    for i = 1, 6 do
        ov:add(GUI.Button.new({ text = "Botão " .. i .. " (largura fixa 320)", layoutProps = { width = 320, height = 24 } }))
    end

    -- Demonstração do MVP (Fase 8): campo de texto, área multilinha e botão numa janela.
    local ed = gui:createWindow({ title = "Editor", x = 760, y = 40, w = 300, h = 260 })
    ed.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
    local greeting = ed:add(GUI.Label.new({ text = "Digite seu nome:", layoutProps = auto }))
    local name = ed:add(GUI.TextInput.new({ placeholder = "Nome", layoutProps = auto }))
    local notes = ed:add(GUI.TextArea.new({ placeholder = "Anotações (Ctrl+C/V funciona)", rows = 4,
        layoutProps = { height = "auto" } }))
    local hello = ed:add(GUI.Button.new({ text = "Cumprimentar", layoutProps = auto }))
    local function greet() greeting:setText(#name:getText() > 0 and ("Olá, " .. name:getText() .. "!") or "Digite seu nome:") end
    hello:on("action", greet)
    name:on("submit", greet)
    notes:setText("Linha 1\nLinha 2")

    -- Widgets avançados (Fase 9): abas com lista, árvore e tabela; dropdown; menu de contexto.
    local adv = gui:createWindow({ title = "Componentes", x = 120, y = 40, w = 440, h = 330 })
    adv.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
    local status = adv:add(GUI.Label.new({ text = "Selecione algo", layoutProps = auto }))
    local tabs = adv:add(GUI.Tabs.new({ layoutProps = { grow = 1 } }))

    local items = {}
    for i = 1, 200 do items[i] = "Item " .. i end
    items[3] = { text = "Item 3 (desativado)", enabled = false }
    local list = tabs:addTab("Lista", GUI.List.new({ items = items, multiple = true }))
    list:on("change", function(ev) status:setText(#ev.indices .. " itens selecionados") end)
    list:on("activate", function(ev) status:setText("Ativado: " .. list:getItem(ev.index)) end)

    local tree = tabs:addTab("Árvore", GUI.Tree.new({ nodes = {
        { text = "src", expanded = true, children = {
            { text = "core", children = { { text = "element.lua" }, { text = "input.lua" } } },
            { text = "widgets", children = { { text = "list.lua" }, { text = "tree.lua" } } },
        } },
        { text = "docs", children = { { text = "widgets.md" } } },
        { text = "main.lua" },
    } }))
    tree:on("change", function()
        local node = tree:getSelectedNode()
        if node then status:setText("Nó: " .. node.text) end
    end)

    local people = {}
    for i = 1, 40 do people[i] = { name = "Pessoa " .. i, age = 18 + (i * 7) % 50, city = ({ "Rio", "Lima", "Oslo" })[i % 3 + 1] } end
    tabs:addTab("Tabela", GUI.Table.new({
        columns = {
            { title = "Nome", key = "name", width = 140, sortable = true },
            { title = "Idade", key = "age", width = 70, align = "right", sortable = true },
            { title = "Cidade", key = "city", sortable = true },
        },
        rows = people,
    }))

    local misc = tabs:addTab("Misto", GUI.Container.new({ transparent = true }))
    misc:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
    local dd = misc:add(GUI.Dropdown.new({ options = { "Claro", "Escuro", "Clássico" }, selected = 2,
        layoutProps = auto }))
    dd:on("change", function(ev) status:setText("Tema: " .. ev.item) end)
    local spin = misc:add(GUI.SpinBox.new({ value = 10, min = 0, max = 50, step = 1, layoutProps = auto }))
    spin:on("change", function(ev) status:setText("Quantidade: " .. ev.value) end)
    local spinf = misc:add(GUI.SpinBox.new({ value = 1.5, min = 0, max = 5, step = 0.25, layoutProps = auto }))
    spinf:on("change", function(ev) status:setText(("Escala: %.2f"):format(ev.value)) end)
    local ctxBtn = misc:add(GUI.Button.new({ text = "Menu (clique ou botão direito)", layoutProps = auto }))
    local function openMenu(x, y)
        GUI.Menu.show(gui, {
            { text = "Novo", shortcut = "Ctrl+N", action = function() status:setText("Novo") end },
            { text = "Abrir recente", items = {
                { text = "projeto.lua", action = function() status:setText("projeto.lua") end },
                { text = "notas.txt", action = function() status:setText("notas.txt") end },
            } },
            { separator = true },
            { text = "Modo compacto", checked = true },
            { text = "Desativado", enabled = false },
        }, x, y)
    end
    ctxBtn:on("action", function() local bx, by = ctxBtn:getGlobalPosition(); openMenu(bx, by + ctxBtn.h) end)
    misc:on("mousedown", function(ev) if ev.button == 2 then openMenu(ev.x, ev.y) end end)
    local lv = misc:add(GUI.ListView.new({ layoutProps = { grow = 1 } }))
    for i = 1, 8 do lv:addItem(GUI.Checkbox.new({ text = "Opção rolável " .. i, h = 20 })) end
end

function love.update(dt) if gui then gui:update(dt) end end
function love.draw()
    if not gui then return end
    love.graphics.clear(gui.theme:color("window"))
    gui:draw()

    local fps = love.timer.getFPS()
    love.graphics.print(fps, 20, 20)
end

local themeKeys = { f1 = "classic", f2 = "dark", f3 = "light", f4 = "win98", f5 = "flat", f6 = "cs2d" }
function love.resize(w, h) if gui then gui:resize(w, h) end end

function love.mousemoved(...) if gui then gui:mousemoved(...) end end
function love.mousepressed(...) if gui then gui:mousepressed(...) end end
function love.mousereleased(...) if gui then gui:mousereleased(...) end end
function love.wheelmoved(...) if gui then gui:wheelmoved(...) end end
function love.keypressed(key, ...)
    if gui and themeKeys[key] then gui:setTheme(themeKeys[key]) end
    if gui and key == "f12" then gui:setDebug(not gui:isDebug()) end -- modo de depuração
    if gui then gui:keypressed(key, ...) end
end
function love.keyreleased(...) if gui then gui:keyreleased(...) end end
function love.textinput(...) if gui then gui:textinput(...) end end
