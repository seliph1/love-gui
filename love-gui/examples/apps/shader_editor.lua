-- Editor de shaders por nós: monta um shader de imagem do LÖVE ligando nós num `GraphEditor`
-- (UV, tempo, cores, matemática, ruído, Voronoi, textura...), com pré-visualização ao vivo,
-- inspetor dos valores do nó selecionado, GLSL gerado, exemplos e salvar/abrir.
-- A geração de GLSL está em shader_graph.lua (lógica pura, testada à parte).
-- Uso: local app = require("love-gui.examples.apps.shader_editor").build(gui); app:resize(w, h)
-- Como janela: build(gui, { window = { x = 80, y = 60 } }) cria uma `GUI.Window` e a devolve.
local GUI = require("love-gui")
local SG = require("love-gui.examples.apps.shader_graph")
local Samples = require("love-gui.examples.sample_images")

local Editor = {}
Editor.graph = SG

local DIR = "shaders"
local EXT = ".sg"
local Widget = GUI.Widget

---------------------------------------------------------------------------
-- Pré-visualização
---------------------------------------------------------------------------

local WHITE_IMG
local function canvasImage()
    if not WHITE_IMG then
        local d = love.image.newImageData(2, 2)
        d:mapPixel(function() return 1, 1, 1, 1 end)
        WHITE_IMG = love.graphics.newImage(d)
    end
    return WHITE_IMG
end

local EDGE = { 1, 1, 1, 0.25 }
local BG = { 0.06, 0.06, 0.08, 1 }

---Desenha um shader sobre um retângulo. `setShader(shader, images)`; `images` mapeia uniform -> Image.
---@class ShaderEditor.Preview : GUI.Widget
---@field new fun(props?: table): ShaderEditor.Preview
---@field shader love.Shader|nil
---@field images table<string, love.Image>
---@field time number
---@field playing boolean
local Preview = Widget:extend()
Preview.styleName = "container"
function Preview:create(props)
    local el = Widget.create(self, props)
    el.time, el.playing, el.images = 0, true, {}
    return el
end
function Preview:setShader(shader, images)
    self.shader, self.images = shader, images or {}
end
function Preview:updateSelf(dt)
    if self.playing then self.time = self.time + dt end
end
function Preview:measureSelf() return 0, 200 end
function Preview:drawSelf(r, x, y)
    r:rect(x, y, self.w, self.h, BG)
    local sh = self.shader
    if sh then
        if sh:hasUniform("time") then sh:send("time", self.time) end
        for uniform, img in pairs(self.images) do
            if sh:hasUniform(uniform) then sh:send(uniform, img) end
        end
        r:image(canvasImage(), x, y, self.w, self.h, nil, sh)
    end
    r:border(x, y, self.w, self.h, EDGE, 1)
end

---------------------------------------------------------------------------
-- Aplicativo
---------------------------------------------------------------------------

local AUTO = { width = "auto", height = "auto" }
local SWATCH_EDGE = { 0, 0, 0, 0.6 }
local BODY_TEXT = { 1, 1, 1, 0.85 }

-- Corpo desenhado de alguns nós.
local function swatchBody(r, node, x, y, w, h, z)
    local c = node.data.params.rgb
    r:rect(x + 8 * z, y + 2 * z, w - 16 * z, h - 4 * z, { c[1], c[2], c[3], 1 }, 3 * z)
    r:border(x + 8 * z, y + 2 * z, w - 16 * z, h - 4 * z, SWATCH_EDGE, 1, 3 * z)
end
local function numberBody(r, node, x, y, w, h, z)
    local font = r:getFont(math.max(6, math.floor(13 * z + 0.5)))
    r:printIn(string.format("%.3g", node.data.params.value), x, y, w, h, "center", BODY_TEXT, font)
end

---@param gui GUI.Context
---@param opts? { window?: table|boolean, fs?: table }
function Editor.build(gui, opts)
    local win
    local app = GUI.Container.new({ transparent = true, w = gui.root.w, h = gui.root.h })
    app:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
    if opts and opts.window then
        local props = type(opts.window) == "table" and opts.window or {}
        win = gui:createWindow({ title = props.title or "Editor de shaders", x = props.x or 60, y = props.y or 30,
            w = props.w or 1120, h = props.h or 660, minW = 760, minH = 460 })
        win.content:setLayout("flex", { direction = "column" })
        app.layoutProps = { grow = 1 }
        win:add(app)
    else
        gui:add(app)
    end

    local fs = (opts and opts.fs) or love.filesystem
    local ui = {}
    local ge
    local dirty = true
    ---@type integer|false
    local pendingFit = 0 -- pendingFit: quadros até o layout existir
    local lastCode, lastResult
    local placed = 0
    local imageCache = {}

    local function say(text, kind) GUI.Toast.show(gui, text, { kind = kind or "info", duration = 1.6 }) end

    ---------------------------------------------------------------- barra de ferramentas
    local bar = app:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
    bar:setLayout("flex", { direction = "row", gap = 6, align = "center" })
    ui.examples = bar:add(GUI.Button.new({ text = "Exemplos", icon = "folder", layoutProps = { width = 110 } }))
    ui.new = bar:add(GUI.Button.new({ text = "Novo", icon = "page", layoutProps = { width = 70 } }))
    ui.open = bar:add(GUI.Button.new({ text = "Abrir", layoutProps = { width = 70 } }))
    ui.save = bar:add(GUI.Button.new({ text = "Salvar", layoutProps = { width = 70 } }))
    ui.copy = bar:add(GUI.Button.new({ text = "Copiar GLSL", layoutProps = { width = 110 } }))
    ui.fit = bar:add(GUI.Button.new({ text = "Enquadrar", layoutProps = { width = 90 } }))
    ui.play = bar:add(GUI.Checkbox.new({ text = "Animar", checked = true, layoutProps = { width = 80, height = "auto" } }))
    ui.status = bar:add(GUI.Label.new({ text = "", align = "right", layoutProps = { grow = 1, height = "auto" } }))

    ---------------------------------------------------------------- corpo
    local body = app:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } }))
    body:setLayout("flex", { direction = "row", gap = 8, align = "stretch" })

    -- paleta de nós
    local paletteBox = body:add(GUI.Container.new({ transparent = true, overflow = "auto", layoutProps = { width = 170 } }))
    paletteBox:setLayout("flex", { direction = "column" })
    ui.palette = paletteBox:add(GUI.Accordion.new({ multiple = true, layoutProps = { height = "auto" } }))

    -- grafo
    ge = body:add(GUI.GraphEditor.new({ snap = 4, compatible = SG.convertible, types = SG.typeColors,
        layoutProps = { grow = 1 } }))
    ui.graph = ge

    -- painel lateral: pré-visualização + abas
    local side = body:add(GUI.Container.new({ transparent = true, layoutProps = { width = 310 } }))
    side:setLayout("flex", { direction = "column", gap = 8 })
    ui.preview = side:add(Preview.new({ layoutProps = { height = 250 } }))
    local tabs = side:add(GUI.Tabs.new({ layoutProps = { grow = 1 } }))
    ui.tabs = tabs
    ui.inspector = tabs:addTab("Propriedades", GUI.Container.new({ transparent = true, overflow = "auto" }))
    ui.inspector:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
    ui.code = tabs:addTab("GLSL", GUI.CodeEditor.new({ language = "glsl", readOnly = true }))

    ---------------------------------------------------------------- nós
    ---@return GUI.GraphNode
    local function addNode(kind, x, y, id)
        local def = SG.nodeDef(kind, { x = x, y = y, id = id })
        if kind == "color" then def.bodyHeight, def.draw = 24, swatchBody
        elseif kind == "number" then def.bodyHeight, def.draw = 22, numberBody end
        return ge:addNode(def)
    end

    -- Posição de um nó novo: centro da vista, em escada para não empilhar.
    local function viewSpot()
        local z = ge.zoom
        local x = (ge.w / 2 - ge.panX) / z - 75 + (placed % 6) * 22
        local y = (ge.h / 2 - ge.panY) / z - 40 + (placed % 6) * 22
        placed = placed + 1
        return x, y
    end

    local function findOutput()
        for _, n in ipairs(ge.nodes) do if n.data.kind == "output" then return n end end
    end

    local function addFromPalette(kind)
        if SG.nodes[kind].unique and findOutput() then
            ge:select(findOutput().id)
            say("Só pode haver um nó Saída")
            return
        end
        local x, y = viewSpot()
        local n = addNode(kind, x, y)
        ge:select(n.id)
        gui.focus:set(ge)
    end

    -- paleta: uma seção por categoria
    local kindsByCategory = {}
    for kind, def in pairs(SG.nodes) do
        local list = kindsByCategory[def.category] or {}
        kindsByCategory[def.category] = list
        list[#list + 1] = kind
    end
    for _, list in pairs(kindsByCategory) do
        table.sort(list, function(a, b) return SG.nodes[a].title < SG.nodes[b].title end)
    end
    for i, cat in ipairs(SG.categories) do
        local list = kindsByCategory[cat] or {}
        local box = GUI.Container.new({ transparent = true })
        box:setLayout("flex", { direction = "column", gap = 3, padding = 4 })
        for _, kind in ipairs(list) do
            local b = box:add(GUI.Button.new({ text = SG.nodes[kind].title, layoutProps = { height = 24 } }))
            b:on("action", function() addFromPalette(kind) end)
        end
        ui.palette:addSection(cat, box, { open = i <= 2 })
    end

    ---------------------------------------------------------------- inspetor
    local function fmt(v) return string.format("%.2f", v) end

    local function sliderRow(parent, label, min, max, step, value, format, onChange)
        local row = parent:add(GUI.Container.new({ transparent = true, layoutProps = { height = 20 } }))
        row:setLayout("flex", { direction = "row", gap = 6, align = "center" })
        row:add(GUI.Label.new({ text = label, layoutProps = { width = 70, height = "auto" } }))
        local sl = row:add(GUI.Slider.new({ min = min, max = max, step = step, value = value,
            layoutProps = { grow = 1, height = "auto" } }))
        local val = row:add(GUI.Label.new({ text = format(value), align = "right", layoutProps = { width = 40, height = "auto" } }))
        sl:on("change", function(ev)
            val:setText(format(ev.value))
            onChange(ev.value)
        end)
        return sl
    end

    local function heading(text)
        return ui.inspector:add(GUI.Label.new({ text = text, layoutProps = AUTO }))
    end

    local function linkedInput(node, i)
        for _, l in ipairs(ge.links) do
            if l.toNode == node.id and l.toPort == i then return true end
        end
        return false
    end

    local COMPONENTS = { vec2 = { "x", "y" }, vec3 = { "r", "g", "b" }, color = { "r", "g", "b" } }

    local function refreshInspector()
        -- as barras de rolagem do container (overflow) também são filhos: ficam
        for i = #ui.inspector.children, 1, -1 do
            local c = ui.inspector.children[i]
            if c ~= ui.inspector._barV and c ~= ui.inspector._barH then c:destroy() end
        end
        local sel = ge:getSelection()
        if #sel ~= 1 then
            heading(#sel == 0 and "Selecione um nó para editar seus valores." or (#sel .. " nós selecionados."))
            return
        end
        local node = sel[1]
        local def = SG.nodes[node.data.kind]
        heading(def.title .. "  (" .. def.category .. ")")

        for _, p in ipairs(def.params) do
            local value = node.data.params[p.key]
            if p.kind == "float" or p.kind == "int" then
                sliderRow(ui.inspector, p.label, p.min, p.max, p.kind == "int" and 1 or 0.01, value,
                    p.kind == "int" and function(v) return string.format("%d", v) end or fmt,
                    function(v) node.data.params[p.key] = v; dirty = true end)
            elseif p.kind == "color" then
                for c, name in ipairs({ "R", "G", "B" }) do
                    sliderRow(ui.inspector, p.label .. " " .. name, 0, 255, 1, math.floor(value[c] * 255 + 0.5),
                        function(v) return string.format("%d", v) end,
                        function(v) value[c] = v / 255; dirty = true end)
                end
            elseif p.kind == "choice" then
                local row = ui.inspector:add(GUI.Container.new({ transparent = true, layoutProps = { height = 24 } }))
                row:setLayout("flex", { direction = "row", gap = 6, align = "center" })
                row:add(GUI.Label.new({ text = p.label, layoutProps = { width = 70, height = "auto" } }))
                local dd = row:add(GUI.Dropdown.new({ options = p.options, selected = value, layoutProps = { grow = 1 } }))
                dd:on("change", function(ev) node.data.params[p.key] = ev.index; dirty = true end)
            end
        end

        local header
        for i, port in ipairs(def.inputs) do
            local d = SG.inputValue(node.data, i)
            if d ~= "uv" then
                if not header then
                    header = true
                    heading("Entradas sem ligação")
                end
                if linkedInput(node, i) then
                    ui.inspector:add(GUI.Label.new({ text = port.name .. ": ligada", layoutProps = AUTO }))
                elseif type(d) == "table" then
                    local names = COMPONENTS[port.type] or COMPONENTS.color
                    local current = SG.copy(d)
                    for c = 1, #current do
                        sliderRow(ui.inspector, port.name .. "." .. names[c], port.min or 0, port.max or 1, 0.01, current[c], fmt,
                            function(v)
                                current[c] = v
                                node.data.values[i] = SG.copy(current)
                                dirty = true
                            end)
                    end
                else
                    sliderRow(ui.inspector, port.name, port.min or -10, port.max or 10, 0.01, d, fmt,
                        function(v) node.data.values[i] = v; dirty = true end)
                end
            end
        end
    end

    ---------------------------------------------------------------- compilação
    local function getImage(index)
        if not imageCache[index] then
            local img = (index == 2 and Samples.sprite()) or (index == 3 and Samples.atlas()) or Samples.test()
            img:setWrap("repeat", "repeat")
            if index == 2 then img:setFilter("nearest", "nearest") end
            imageCache[index] = img
        end
        return imageCache[index]
    end

    local function setStatus(text) ui.status:setText(text) end

    local function recompile()
        dirty = false
        ---@type ShaderGraph.Result
        local res = SG.compile(ge.nodes, ge.links)
        lastResult = res

        -- os tipos genéricos inferidos pintam as portas e as ligações
        for _, n in ipairs(ge.nodes) do
            local types = res.types[n.id]
            if types then
                for i, t in ipairs(types) do
                    if n.outputs[i] then n.outputs[i].type = t end
                end
            end
        end

        if not res.ok then
            setStatus("Erro: " .. (res.errors[1] and res.errors[1].message or "?"))
            return res
        end
        if res.code == lastCode then
            setStatus(string.format("Shader compilado · %d nós", #ge.nodes))
            return res
        end
        local ok, shader = pcall(love.graphics.newShader, res.code)
        if not ok then
            local msg = tostring(shader):gsub("^Error:%s*", ""):match("[^\n]+\n?[^\n]*") or tostring(shader)
            setStatus("Erro do GLSL: " .. msg:gsub("\n", " "))
            res.ok, res.glslError = false, msg
            return res
        end
        lastCode = res.code
        local images = {}
        for _, t in ipairs(res.textures) do images[t.uniform] = getImage(t.index) end
        ui.preview:setShader(shader, images)
        ui.code:setText(res.code, true)
        setStatus(string.format("Shader compilado · %d nós", #ge.nodes))
        return res
    end

    ---------------------------------------------------------------- grafo
    local function clearGraph()
        ge:clear()
        lastCode = nil
        dirty = true
    end

    ---@param g { nodes: table[], links: table[] }
    local function loadGraph(g)
        clearGraph()
        for _, s in ipairs(g.nodes) do
            local n = addNode(s.kind, s.x or 0, s.y or 0, s.id)
            for k, v in pairs(s.params or {}) do n.data.params[k] = SG.copy(v) end
            for k, v in pairs(s.values or {}) do n.data.values[k] = SG.copy(v) end
        end
        for _, l in ipairs(g.links) do ge:connect(l[1], l[2], l[3], l[4]) end
        ge:clearSelection()
        pendingFit, dirty = 0, true
    end

    local function newGraph()
        clearGraph()
        addNode("output", 200, 100, "out")
        ge:clearSelection()
        pendingFit = 0
    end

    for _, ev in ipairs({ "connect", "disconnect", "nodeadd", "noderemove" }) do
        ge:on(ev, function()
            dirty = true
            if ev == "connect" or ev == "disconnect" then refreshInspector() end
        end)
    end
    ge:on("select", function() refreshInspector() end)
    ge:on("noderemove", function() refreshInspector() end)

    -- Soltar uma ligação no vazio abre um menu com os nós que têm uma porta compatível.
    ge:on("linkrelease", function(ev)
        local src = ev.node
        if not src then return end
        local port = (ev.output and src.outputs or src.inputs)[ev.port]
        local groups = {}
        for _, cat in ipairs(SG.categories) do
            local items = {}
            for _, kind in ipairs(kindsByCategory[cat] or {}) do
                local def = SG.nodes[kind]
                local list = ev.output and def.inputs or def.outputs
                local pick
                for i, p in ipairs(list) do
                    local ok = ev.output and SG.convertible(port.type, p.type) or (not ev.output and SG.convertible(p.type, port.type))
                    if ok then pick = i break end
                end
                if pick and port and not (def.unique and findOutput()) then
                    items[#items + 1] = { text = def.title, action = function()
                        local n
                        if ev.output then
                            n = addNode(kind, ev.x + 20, ev.y - 12)
                            if n then ge:connect(src.id, ev.port, n.id, pick) end
                        else
                            n = addNode(kind, ev.x - 170, ev.y - 12)
                            if n then ge:connect(n.id, pick, src.id, ev.port) end
                        end
                        if n then ge:select(n.id) end
                    end }
                end
            end
            if #items > 0 then groups[#groups + 1] = { text = cat, items = items } end
        end
        if #groups == 0 then return end
        local gx, gy = ge:graphToScreen(ev.x, ev.y)
        GUI.Menu.show(gui, groups, gx, gy)
    end)

    ---------------------------------------------------------------- botões
    ui.examples:on("action", function()
        local items = {}
        for _, preset in ipairs(SG.presets) do
            items[#items + 1] = { text = preset.name, action = function() loadGraph(preset) end }
        end
        local gx, gy = ui.examples:getGlobalPosition()
        GUI.Menu.show(gui, items, gx, gy + ui.examples.h)
    end)
    ui.new:on("action", newGraph)
    ui.fit:on("action", function() ge:fit() end)
    ui.play:on("change", function(ev) ui.preview.playing = ev.value end)
    ui.copy:on("action", function()
        if lastCode then
            love.system.setClipboardText(lastCode)
            say("GLSL copiado")
        else
            say("Não há shader válido para copiar", "error")
        end
    end)

    local FILTERS = {
        { name = "Grafo de shader (*" .. EXT .. ")", patterns = { "*" .. EXT } },
        { name = "Todos os arquivos", patterns = { "*" } },
    }
    fs.createDirectory(DIR)
    local dialogFs = GUI.FileDialog.loveFs(DIR, fs)

    local function saveTo(path)
        if not path:lower():find(EXT .. "$", 1) then path = path .. EXT end
        local ok = fs.write(DIR .. "/" .. path, SG.encode(ge.nodes, ge.links))
        say(ok and ("Salvo: " .. path) or "Não foi possível salvar", ok and "info" or "error")
    end
    local function openFrom(path)
        local text = fs.read(DIR .. "/" .. path)
        local g, err = SG.decode(text or "")
        if not g then say("Não foi possível abrir: " .. tostring(err), "error") return end
        loadGraph(g)
        say("Aberto: " .. path)
    end
    local function saveAs()
        GUI.FileDialog.show(gui, { mode = "save", fs = dialogFs, filters = FILTERS, name = "shader" .. EXT, onSelect = saveTo })
    end
    local function openDialog()
        GUI.FileDialog.show(gui, { mode = "open", fs = dialogFs, filters = FILTERS, onSelect = openFrom })
    end
    ui.save:on("action", saveAs)
    ui.open:on("action", openDialog)
    gui.keyboard:bind("ctrl+s", saveAs, { scope = win })
    gui.keyboard:bind("ctrl+o", openDialog, { scope = win })

    ---------------------------------------------------------------- ciclo
    function app:updateSelf()
        -- o enquadramento precisa do tamanho final do grafo: espera um quadro de layout
        if pendingFit then
            pendingFit = pendingFit + 1
            if pendingFit >= 2 then ge:fit() pendingFit = false end
        end
        if dirty then recompile() end
    end

    loadGraph(SG.presets[1])
    refreshInspector()

    local api = {
        graph = ge, ui = ui, preview = ui.preview, compile = recompile, loadGraph = loadGraph,
        newGraph = newGraph, addNode = addNode, refreshInspector = refreshInspector,
        result = function() return lastResult end, code = function() return lastCode end,
        save = saveTo, open = openFrom, dir = DIR,
    }
    app.shaderEditor = api
    if win then
        win.shaderEditor = api
        return win
    end
    function app:resize(w, h) self:setSize(w, h) end
    return app
end

return Editor
