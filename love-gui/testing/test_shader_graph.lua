---@diagnostic disable
-- Shader editor (examples/apps): graph compiler, examples, save/open and interface.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")
local SG = require("love-gui.examples.apps.shader_graph")
local Editor = require("love-gui.examples.apps.shader_editor")

local T = {}

-- Builds { nodes, links } in the GraphEditor's format from a compact list.
local function build(spec)
    local nodes, links = {}, {}
    for _, s in ipairs(spec.nodes) do
        local data = SG.newData(s.kind)
        for k, v in pairs(s.params or {}) do data.params[k] = v end
        for k, v in pairs(s.values or {}) do data.values[k] = v end
        local def = SG.nodeDef(s.kind)
        nodes[#nodes + 1] = { id = s.id, x = s.x or 0, y = s.y or 0, data = data, inputs = def.inputs, outputs = def.outputs }
    end
    for _, l in ipairs(spec.links or {}) do
        links[#links + 1] = { fromNode = l[1], fromPort = l[2], toNode = l[3], toPort = l[4] }
    end
    return nodes, links
end

local function compile(spec)
    local nodes, links = build(spec)
    return SG.compile(nodes, links), nodes, links
end

T["shader: sem nó de saída é erro"] = function()
    local res = compile({ nodes = { { id = "a", kind = "uv" } } })
    A.eq(res.ok, false)
    A.truthy(res.errors[1].message:find("Output", 1, true))
end

T["shader: saída sem ligações usa os valores padrão"] = function()
    local res = compile({ nodes = { { id = "o", kind = "output" } } })
    A.truthy(res.ok, res.errors[1] and res.errors[1].message)
    A.truthy(res.code:find("return vec4(vec3(0.0, 0.0, 0.0), 1.0);", 1, true), res.code)
end

T["shader: cor constante e alfa ligados"] = function()
    local res = compile({
        nodes = { { id = "c", kind = "color", params = { rgb = { 1, 0.5, 0 } } }, { id = "n", kind = "number", params = { value = 0.25 } },
            { id = "o", kind = "output" } },
        links = { { "c", 1, "o", 1 }, { "n", 1, "o", 2 } },
    })
    A.truthy(res.ok)
    A.truthy(res.code:find("vec3 n1_1 = vec3(1.0, 0.5, 0.0);", 1, true), res.code)
    A.truthy(res.code:find("float n2_1 = 0.25;", 1, true), res.code)
    A.truthy(res.code:find("return vec4(n1_1, n2_1);", 1, true), res.code)
end

T["shader: números negativos entram entre parênteses"] = function()
    local res = compile({
        nodes = { { id = "n", kind = "number", params = { value = -2 } }, { id = "o", kind = "output" } },
        links = { { "n", 1, "o", 2 } },
    })
    A.truthy(res.code:find("float n1_1 = (-2.0);", 1, true), res.code)
end

T["shader: tipo genérico sobe ao maior tipo ligado e float vira vetor"] = function()
    local res, nodes = compile({
        nodes = { { id = "uv", kind = "uv" }, { id = "t", kind = "time" }, { id = "add", kind = "add" },
            { id = "split", kind = "split" }, { id = "o", kind = "output" } },
        links = { { "uv", 1, "add", 1 }, { "t", 1, "add", 2 }, { "add", 1, "split", 1 }, { "split", 1, "o", 2 } },
    })
    A.truthy(res.ok, res.errors[1] and res.errors[1].message)
    A.eq(res.types.add[1], "vec2")
    A.truthy(res.code:find("vec2 n3_1 = (n1_1 + vec2(n2_1));", 1, true), res.code)
    A.truthy(res.code:find("float n4_1 = n3_1.x;", 1, true), res.code)
    A.eq(res.usesTime, true)
    A.truthy(res.code:find("extern float time;", 1, true))
end

T["shader: sem nenhuma ligação o genérico é float"] = function()
    local res = compile({ nodes = { { id = "m", kind = "mul" }, { id = "o", kind = "output" } }, links = { { "m", 1, "o", 2 } } })
    A.truthy(res.ok)
    A.eq(res.types.m[1], "float")
end

T["shader: vec2 e vec3 não se misturam"] = function()
    local res = compile({
        nodes = { { id = "uv", kind = "uv" }, { id = "c", kind = "color" }, { id = "add", kind = "add" }, { id = "o", kind = "output" } },
        links = { { "c", 1, "add", 1 }, { "uv", 1, "add", 2 }, { "add", 1, "o", 1 } },
    })
    A.eq(res.ok, false)
    A.eq(res.errors[1].node, "add")
end

T["shader: vec2 não liga em cor e vetor não vira float"] = function()
    local res = compile({
        nodes = { { id = "uv", kind = "uv" }, { id = "o", kind = "output" } },
        links = { { "uv", 1, "o", 1 } },
    })
    A.eq(res.ok, false)
    A.eq(res.errors[1].node, "o")
    res = compile({
        nodes = { { id = "uv", kind = "uv" }, { id = "o", kind = "output" } },
        links = { { "uv", 1, "o", 2 } },
    })
    A.eq(res.ok, false)
end

T["shader: ciclo é detectado"] = function()
    local res = compile({
        nodes = { { id = "a", kind = "add" }, { id = "b", kind = "add" }, { id = "o", kind = "output" } },
        links = { { "a", 1, "b", 1 }, { "b", 1, "a", 1 }, { "b", 1, "o", 2 } },
    })
    A.eq(res.ok, false)
    A.truthy(res.errors[1].message:find("Cycle", 1, true), res.errors[1].message)
end

T["shader: só o que alimenta a saída é emitido"] = function()
    local res = compile({
        nodes = { { id = "n1", kind = "number", params = { value = 7 } }, { id = "n2", kind = "number", params = { value = 3 } },
            { id = "o", kind = "output" } },
        links = { { "n1", 1, "o", 2 } },
    })
    A.truthy(res.ok)
    A.truthy(res.code:find("7.0", 1, true))
    A.eq(res.code:find("3.0", 1, true), nil)
end

T["shader: uma saída reaproveitada por duas entradas é emitida uma vez"] = function()
    local res = compile({
        nodes = { { id = "t", kind = "time" }, { id = "mul", kind = "mul" }, { id = "o", kind = "output" } },
        links = { { "t", 1, "mul", 1 }, { "t", 1, "mul", 2 }, { "mul", 1, "o", 2 } },
    })
    local _, count = res.code:gsub("float n1_1 = time;", "")
    A.eq(count, 1)
end

T["shader: ruído com uma oitava usa o ruído simples; ajudantes entram em ordem"] = function()
    local res = compile({
        nodes = { { id = "n", kind = "noise", params = { octaves = 1 } }, { id = "o", kind = "output" } },
        links = { { "n", 1, "o", 2 } },
    })
    A.truthy(res.code:find("sg_noise(uv * 5.0)", 1, true), res.code)
    A.eq(res.code:find("sg_fbm", 1, true), nil)
    res = compile({
        nodes = { { id = "n", kind = "noise", params = { octaves = 5 } }, { id = "o", kind = "output" } },
        links = { { "n", 1, "o", 2 } },
    })
    A.truthy(res.code:find("sg_fbm(uv * 5.0, 5)", 1, true), res.code)
    local hash, noise, fbm = res.code:find("float sg_hash", 1, true), res.code:find("float sg_noise", 1, true), res.code:find("float sg_fbm", 1, true)
    A.truthy(hash < noise and noise < fbm, "dependências fora de ordem")
end

T["shader: textura declara o uniform e informa o índice"] = function()
    local res = compile({
        nodes = { { id = "t", kind = "texture", params = { image = 2 } }, { id = "o", kind = "output" } },
        links = { { "t", 1, "o", 1 }, { "t", 2, "o", 2 } },
    })
    A.truthy(res.ok)
    A.eq(#res.textures, 1)
    A.eq(res.textures[1].uniform, "tex2"); A.eq(res.textures[1].index, 2)
    A.truthy(res.code:find("extern Image tex2;", 1, true))
end

T["shader: convertible"] = function()
    A.truthy(SG.convertible("float", "vec2"))
    A.truthy(SG.convertible("vec3", "color"))
    A.truthy(SG.convertible("color", "any"))
    A.eq(SG.convertible("vec2", "vec3"), false)
    A.eq(SG.convertible("vec3", "float"), false)
end

T["shader: salvar e abrir devolve o mesmo grafo"] = function()
    local preset = SG.presets[2]
    local nodes, links = build(preset)
    local text = SG.encode(nodes, links)
    local g, err = SG.decode(text)
    A.truthy(g, err)
    A.eq(#g.nodes, #nodes); A.eq(#g.links, #links)
    -- rebuilds and compiles: the GLSL must be identical
    local nodes2, links2 = build({ nodes = g.nodes, links = g.links })
    A.eq(SG.compile(nodes2, links2).code, SG.compile(nodes, links).code)
end

T["shader: abrir rejeita lixo e não executa código"] = function()
    A.eq((SG.decode("isto não é lua")), nil)
    A.eq((SG.decode("return { nodes = {}, links = {}, x = os.exit() }")), nil) -- empty environment: os is nil
    A.eq((SG.decode("return { nodes = { { kind = 'inexistente' } }, links = {} }")), nil)
    A.eq((SG.decode("return 42")), nil)
end

-- With the real love.graphics: every example and every node generates GLSL that LÖVE accepts.
T["shader: os exemplos compilam no LÖVE"] = function()
    for _, preset in ipairs(SG.presets) do
        local res = compile(preset)
        A.truthy(res.ok, preset.name .. ": " .. tostring(res.errors[1] and res.errors[1].message))
        local ok, err = pcall(love.graphics.newShader, res.code)
        A.truthy(ok, preset.name .. ": " .. tostring(err) .. "\n" .. res.code)
    end
end

T["shader: cada tipo de nó gera GLSL válido no LÖVE"] = function()
    for kind, def in pairs(SG.nodes) do
        if kind ~= "output" then
            local links = {}
            local port = 1
            -- connects the first output that fits: float -> alpha; otherwise color
            local out = def.outputs[1]
            local nodes = { { id = "x", kind = kind }, { id = "o", kind = "output" } }
            local t = out.type == "any" and "float" or out.type
            if t == "float" then links[1] = { "x", 1, "o", 2 }
            elseif t == "vec2" then
                -- vec2 does not connect to the output: goes through "Separar" (split)
                nodes[#nodes + 1] = { id = "s", kind = "split" }
                links = { { "x", 1, "s", 1 }, { "s", 1, "o", 2 } }
            else links[1] = { "x", 1, "o", 1 } end
            local res = compile({ nodes = nodes, links = links })
            A.truthy(res.ok, kind .. ": " .. tostring(res.errors[1] and res.errors[1].message))
            local ok, err = pcall(love.graphics.newShader, res.code)
            A.truthy(ok, kind .. ": " .. tostring(err) .. "\n" .. res.code)
        end
    end
end

---------------------------------------------------------------------------
-- Editor interface
---------------------------------------------------------------------------

local function memfs()
    local fs = { files = {} }
    function fs.createDirectory() return true end
    function fs.getDirectoryItems(dir)
        local out, seen = {}, {}
        for k in pairs(fs.files) do
            local n = k:match("^" .. dir .. "/([^/]+)")
            if n and not seen[n] then seen[n] = true; out[#out + 1] = n end
        end
        return out
    end
    function fs.getInfo(path) if fs.files[path] then return { type = "file" } end end
    function fs.read(path) return fs.files[path] end
    function fs.write(path, data) fs.files[path] = data return true end
    return fs
end

local function newApp(opts)
    local ctx = H.newCtx({ width = 1200, height = 700 })
    local app = Editor.build(ctx, opts or { fs = memfs() })
    ctx:update(0)
    return ctx, app, app.shaderEditor
end

local function sliders(root)
    local out = {}
    local function collect(el)
        if el.min and el.max and el.setValue then out[#out + 1] = el end
        for _, c in ipairs(el.children) do collect(c) end
    end
    collect(root)
    return out
end

T["editor: abre o primeiro exemplo já compilado e com a pré-visualização"] = function()
    local _, _, ed = newApp()
    A.truthy(ed.result().ok, ed.result().errors[1] and ed.result().errors[1].message)
    A.truthy(ed.preview.shader, "sem shader na pré-visualização")
    A.truthy(ed.code():find("vec4 effect", 1, true))
    A.truthy(ed.ui.code:getText():find("vec4 effect", 1, true))
    A.truthy(ed.ui.status.text:find("compiled", 1, true))
end

T["editor: cada exemplo abre e compila"] = function()
    local ctx, _, ed = newApp()
    for _, preset in ipairs(SG.presets) do
        ed.loadGraph(preset)
        ctx:update(0)
        A.truthy(ed.result().ok, preset.name .. ": " .. tostring(ed.ui.status.text))
        A.eq(#ed.graph.nodes, #preset.nodes)
    end
end

T["editor: o inspetor lista os parâmetros e mexer neles muda o GLSL"] = function()
    local ctx, _, ed = newApp()
    ed.graph:select("a") -- Blue color of the "Gradient" example
    local list = sliders(ed.ui.inspector)
    A.eq(#list, 3) -- R, G, B
    local before = ed.code()
    list[1]:setValue(255) -- red at maximum
    ctx:update(0)
    A.truthy(ed.code() ~= before, "o GLSL não mudou")
    A.truthy(ed.code():find("vec3(1.0, 0.2", 1, true), ed.code())
end

T["editor: entradas sem ligação aparecem no inspetor e valem no GLSL"] = function()
    local ctx, _, ed = newApp()
    ed.newGraph()
    ctx:update(0)
    local n = ed.addNode("mul", 0, 0, "m")
    ed.graph:connect("m", 1, "out", 2)
    ed.graph:select("m")
    ctx:update(0)
    local list = sliders(ed.ui.inspector)
    A.eq(#list, 2) -- A e B
    list[2]:setValue(3)
    ctx:update(0)
    A.truthy(ed.code():find("(1.0 * 3.0)", 1, true), ed.code())
    A.eq(n.data.values[2], 3)
end

T["editor: tipos incompatíveis não ligam; o inferido pinta a porta"] = function()
    local ctx, _, ed = newApp()
    ed.newGraph()
    ed.addNode("uv", 0, 0, "uv")
    local link, reason = ed.graph:connect("uv", 1, "out", 1) -- vec2 into color
    A.eq(link, nil); A.eq(reason, "type")
    ed.addNode("add", 0, 0, "add")
    ed.graph:connect("uv", 1, "add", 1)
    ed.graph:connect("add", 1, "out", 2) -- the generic becomes vec2: it does not fit alpha (float)
    ctx:update(0)
    A.eq(ed.graph:getNode("add").outputs[1].type, "vec2")
    A.eq(ed.result().ok, false)
    A.truthy(ed.ui.status.text:find("Error", 1, true))
end

T["editor: sem nó Saída mostra o erro e mantém o último shader"] = function()
    local ctx, _, ed = newApp()
    local shader = ed.preview.shader
    ed.graph:removeNode("out")
    ctx:update(0)
    A.eq(ed.result().ok, false)
    A.truthy(ed.ui.status.text:find("Output", 1, true))
    A.truthy(ed.preview.shader == shader)
end

T["editor: Novo deixa só a saída e compila"] = function()
    local ctx, _, ed = newApp()
    ed.ui.new:emit("action")
    ctx:update(0)
    A.eq(#ed.graph.nodes, 1)
    A.truthy(ed.result().ok)
    A.truthy(ed.code():find("vec3(0.0, 0.0, 0.0)", 1, true), ed.code())
end

T["editor: salvar e abrir restauram nós, valores e ligações"] = function()
    local fs = memfs()
    local ctx, _, ed = newApp({ fs = fs })
    ed.graph:getNode("a").data.params.rgb[1] = 0.5
    ed.graph:getNode("mix").data.values[1] = 0.25
    ctx:update(0)
    ed.compile()
    local code = ed.code()
    ed.save("teste")
    A.truthy(fs.files["shaders/teste.sg"], "não gravou com a extensão")
    ed.newGraph()
    ctx:update(0)
    A.truthy(ed.code() ~= code)
    ed.open("teste.sg")
    ctx:update(0)
    A.eq(ed.code(), code)
    A.eq(#ed.graph.links, #SG.presets[1].links)
end

T["editor: abrir arquivo inválido não mexe no grafo"] = function()
    local fs = memfs()
    local ctx, _, ed = newApp({ fs = fs })
    fs.files["shaders/ruim.sg"] = "return { nodes = 1 }"
    local count = #ed.graph.nodes
    ed.open("ruim.sg")
    ctx:update(0)
    A.eq(#ed.graph.nodes, count)
end

T["editor: botão da paleta só deixa um nó Saída"] = function()
    local ctx, _, ed = newApp()
    local n = #ed.graph.nodes
    local function find(el, text)
        if el.text == text and el.emit and #el.children == 0 then return el end
        for _, c in ipairs(el.children) do
            local f = find(c, text)
            if f then return f end
        end
    end
    local pal = ed.ui.palette
    pal:expandAll(false)
    ctx:update(0)
    local btn = find(pal, "Sine")
    A.truthy(btn, "botão Seno não encontrado")
    btn:emit("action")
    A.eq(#ed.graph.nodes, n + 1)
    local out = find(pal, "Output")
    A.truthy(out)
    out:emit("action")
    A.eq(#ed.graph.nodes, n + 1) -- an output already exists
end

T["editor: soltar a ligação no vazio abre o menu de nós compatíveis"] = function()
    local ctx, _, ed = newApp()
    ed.newGraph()
    ed.addNode("uv", 0, 0, "uv")
    ctx:update(0)
    local function menus()
        local out = {}
        for _, c in ipairs(ctx.root.children) do if c.items and c.popup then out[#out + 1] = c end end
        return out
    end
    A.eq(#menus(), 0)
    ed.graph:emit("linkrelease", { node = ed.graph:getNode("uv"), port = 1, output = true, x = 100, y = 100 })
    local m = menus()
    A.eq(#m, 1)
    local titles = {}
    for _, g in ipairs(m[1].items) do titles[g.text] = g.items end
    A.truthy(titles["Patterns"], "faltou a categoria Padrões (UV cabe em Ruído)")
    A.eq(titles["Output"], nil) -- vec2 does not fit the output's inputs
    local noise
    for _, it in ipairs(titles["Patterns"]) do if it.text == "Noise" then noise = it end end
    noise.action(noise)
    A.eq(#ed.graph.links, 1)
    A.eq(ed.graph.links[1].fromNode, "uv")
end

T["editor: abre como janela"] = function()
    local ctx = H.newCtx({ width = 1200, height = 700 })
    local win = Editor.build(ctx, { fs = memfs(), window = { x = 10, y = 10 } })
    ctx:update(0)
    A.truthy(win.shaderEditor)
    A.truthy(win.w > 0)
    A.truthy(win.shaderEditor.result().ok)
end

T["glsl: o lexer reconhece palavras, tipos, números e comentários"] = function()
    local Syntax = require("love-gui.syntax")
    local lexer = Syntax.get("glsl")
    A.truthy(lexer)
    local lines = Syntax.tokenize(lexer, "extern float time; // x\nvec3 c = mix(a, b, 0.5);\n/* a\nb */ return c;")
    local function kinds(toks)
        local k = {}
        for i = 1, #toks, 3 do k[#k + 1] = toks[i + 2] end
        return table.concat(k, ",")
    end
    A.eq(kinds(lines[1]), "keyword,type,operator,comment")
    A.eq(kinds(lines[2]), "type,operator,builtin,operator,operator,number,operator")
    A.eq(kinds(lines[3]), "comment")
    A.eq(kinds(lines[4]), "comment,keyword,operator")
end

return T
