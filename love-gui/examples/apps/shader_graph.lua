-- Shader graph: node library, type inference and GLSL generation (pure logic, without
-- widgets; the visual editor is in shader_editor.lua).
--
-- Model (the same one the GraphEditor stores): each node has `id`, `data = { kind, params, values }` and
-- links are { fromNode, fromPort, toNode, toPort }. `compile(nodes, links)` walks the graph
-- from the "output" node and returns the code of a LÖVE image shader.
--
-- Port types: "float", "vec2", "vec3", "color" (vec3 with another color on the port) and "any" (generic:
-- a node's "any" inputs get promoted to the largest linked type; a float becomes vec2/vec3 by
-- replication). A vec2 never becomes vec3 (and vice versa); vec3 and color are interchangeable.
local SG = {}

local RANK = { float = 1, vec2 = 2, vec3 = 3, color = 3 }
local GLSL_TYPE = { float = "float", vec2 = "vec2", vec3 = "vec3", color = "vec3" }

SG.typeColors = {
    float = { 0.64, 0.64, 0.64 },
    vec2 = { 0.45, 0.62, 0.95 },
    vec3 = { 0.45, 0.45, 0.95 },
    color = { 0.90, 0.78, 0.25 },
    any = { 0.62, 0.62, 0.66 },
}

---Can an output of type `from` be linked to an input of type `to`?
---@param from string
---@param to string
---@return boolean
function SG.convertible(from, to)
    if to == "any" or from == "any" or from == to then return true end
    if from == "float" then return true end
    return RANK[from] == 3 and RANK[to] == 3
end

---------------------------------------------------------------------------
-- Supporting GLSL functions (included only when some node uses them)
---------------------------------------------------------------------------

local HELPERS = {
    -- sine-free hashes (D. Hoskins): stable at large coordinates
    hash = { code = [[
float sg_hash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}]] },
    hash2 = { code = [[
vec2 sg_hash2(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}]] },
    noise = { needs = { "hash" }, code = [[
float sg_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(sg_hash(i), sg_hash(i + vec2(1.0, 0.0)), f.x),
               mix(sg_hash(i + vec2(0.0, 1.0)), sg_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}]] },
    fbm = { needs = { "noise" }, code = [[
float sg_fbm(vec2 p, int octaves) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 8; i++) {
        if (i >= octaves) break;
        v += a * sg_noise(p);
        p = p * 2.0 + vec2(17.0, 31.0);
        a *= 0.5;
    }
    return v / (1.0 - pow(0.5, float(octaves)));
}]] },
    voronoi = { needs = { "hash2" }, code = [[
float sg_voronoi(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    float d = 8.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 g = vec2(float(x), float(y));
            vec2 o = sg_hash2(i + g);
            d = min(d, length(g + o - f));
        }
    }
    return d;
}]] },
    rotate = { code = [[
vec2 sg_rotate(vec2 p, float a, vec2 c) {
    float s = sin(a);
    float k = cos(a);
    p -= c;
    return vec2(p.x * k - p.y * s, p.x * s + p.y * k) + c;
}]] },
    hsv = { code = [[
vec3 sg_hsv(float h, float s, float v) {
    vec3 p = abs(fract(vec3(h) + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
    return v * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), s);
}]] },
}
local HELPER_ORDER = { "hash", "hash2", "noise", "fbm", "voronoi", "rotate", "hsv" }

---------------------------------------------------------------------------
-- Node library
---------------------------------------------------------------------------
-- Input: { name, type, default, min, max }
--   default: number (replicated according to the type), table {r,g,b}/{x,y} or "uv" (pixel coordinate).
-- Output:  { name, type } ("any" = the node's generic type).
-- param:   { key, label, kind = "float"|"color"|"int"|"choice", default, min, max, options }
-- emit(a, p, ctx): `a[i]` is the expression of input i (already converted); `p` are the parameters;
--   returns an expression (one output) or a list of expressions (one per output).
--   ctx.gen = generic type, ctx.use("helper"), ctx.needTime(), ctx.texture(index) -> uniform.

local CATEGORY_COLORS = {
    ["Entrada"] = { 0.55, 0.38, 0.12 },
    ["Matemática"] = { 0.18, 0.45, 0.32 },
    ["Vetor"] = { 0.2, 0.4, 0.62 },
    ["Padrões"] = { 0.45, 0.28, 0.58 },
    ["Cor"] = { 0.62, 0.38, 0.18 },
    ["Saída"] = { 0.6, 0.2, 0.25 },
}
SG.categories = { "Entrada", "Matemática", "Vetor", "Padrões", "Cor", "Saída" }

SG.textures = { "Teste", "Sprite", "Atlas" } -- names; the images are created by the editor

local function F(name, default, min, max) return { name = name, type = "float", default = default, min = min or -10, max = max or 10 } end
local function G(name, default, min, max) return { name = name, type = "any", default = default, min = min or -10, max = max or 10 } end
local UV = { name = "UV", type = "vec2", default = "uv" }

local function binary(op)
    return function(a) return "(" .. a[1] .. " " .. op .. " " .. a[2] .. ")" end
end
local function call(fn)
    return function(a) return fn .. "(" .. table.concat(a, ", ") .. ")" end
end

---@type table<string, table>
local N = {}
SG.nodes = N

-- Entrada
N.uv = { title = "UV", category = "Entrada", outputs = { { name = "UV", type = "vec2" } },
    emit = function() return "uv" end }
N.time = { title = "Tempo", category = "Entrada", outputs = { { name = "Segundos", type = "float" } },
    emit = function(_, _, ctx) ctx.needTime() return "time" end }
N.number = { title = "Número", category = "Entrada", outputs = { { name = "Valor", type = "float" } },
    params = { { key = "value", label = "Valor", kind = "float", default = 1, min = -10, max = 10 } },
    emit = function(_, p, ctx) return ctx.num(p.value) end }
N.color = { title = "Cor", category = "Entrada", outputs = { { name = "RGB", type = "color" } },
    params = { { key = "rgb", label = "Cor", kind = "color", default = { 0.95, 0.55, 0.2 } } },
    emit = function(_, p, ctx) return ctx.vec3(p.rgb) end }
N.texture = { title = "Textura", category = "Entrada",
    inputs = { UV },
    outputs = { { name = "RGB", type = "color" }, { name = "Alfa", type = "float" } },
    params = { { key = "image", label = "Imagem", kind = "choice", default = 1, options = SG.textures } },
    emit = function(a, p, ctx)
        local u = ctx.texture(p.image)
        return { "Texel(" .. u .. ", " .. a[1] .. ").rgb", "Texel(" .. u .. ", " .. a[1] .. ").a" }
    end }

-- Math
N.add = { title = "Somar", category = "Matemática", inputs = { G("A", 0), G("B", 0) },
    outputs = { { name = "Resultado", type = "any" } }, emit = binary("+") }
N.sub = { title = "Subtrair", category = "Matemática", inputs = { G("A", 0), G("B", 0) },
    outputs = { { name = "Resultado", type = "any" } }, emit = binary("-") }
N.mul = { title = "Multiplicar", category = "Matemática", inputs = { G("A", 1), G("B", 1) },
    outputs = { { name = "Resultado", type = "any" } }, emit = binary("*") }
N.div = { title = "Dividir", category = "Matemática", inputs = { G("A", 1), G("B", 2) },
    outputs = { { name = "Resultado", type = "any" } }, emit = binary("/") }
N.mix = { title = "Misturar", category = "Matemática",
    inputs = { G("A", 0, 0, 1), G("B", 1, 0, 1), F("Fator", 0.5, 0, 1) },
    outputs = { { name = "Resultado", type = "any" } }, emit = call("mix") }
N.sin = { title = "Seno", category = "Matemática", inputs = { G("X", 0, -10, 10) },
    outputs = { { name = "Resultado", type = "any" } }, emit = call("sin") }
N.cos = { title = "Cosseno", category = "Matemática", inputs = { G("X", 0, -10, 10) },
    outputs = { { name = "Resultado", type = "any" } }, emit = call("cos") }
N.abs = { title = "Absoluto", category = "Matemática", inputs = { G("X", 0) },
    outputs = { { name = "Resultado", type = "any" } }, emit = call("abs") }
N.fract = { title = "Fração", category = "Matemática", inputs = { G("X", 0) },
    outputs = { { name = "Resultado", type = "any" } }, emit = call("fract") }
N.floor = { title = "Arredondar", category = "Matemática", inputs = { G("X", 0) },
    outputs = { { name = "Resultado", type = "any" } }, emit = call("floor") }
N.pow = { title = "Potência", category = "Matemática", inputs = { G("Base", 0.5, 0, 1), F("Expoente", 2, 0, 8) },
    outputs = { { name = "Resultado", type = "any" } },
    emit = function(a) return "pow(max(" .. a[1] .. ", 0.0), " .. a[2] .. ")" end }
N.smoothstep = { title = "Suavizar", category = "Matemática",
    inputs = { F("De", 0, 0, 1), F("Até", 1, 0, 1), G("X", 0.5, 0, 1) },
    outputs = { { name = "Resultado", type = "any" } }, emit = call("smoothstep") }
N.step = { title = "Degrau", category = "Matemática", inputs = { F("Limite", 0.5, 0, 1), G("X", 0.5, 0, 1) },
    outputs = { { name = "Resultado", type = "any" } }, emit = call("step") }

-- Vetor
N.combine2 = { title = "Combinar XY", category = "Vetor", inputs = { F("X", 0), F("Y", 0) },
    outputs = { { name = "Vetor", type = "vec2" } }, emit = call("vec2") }
N.combine3 = { title = "Combinar RGB", category = "Vetor", inputs = { F("R", 0, 0, 1), F("G", 0, 0, 1), F("B", 0, 0, 1) },
    outputs = { { name = "Cor", type = "color" } }, emit = call("vec3") }
N.split = { title = "Separar", category = "Vetor", inputs = { G("Vetor", 0) },
    outputs = { { name = "X", type = "float" }, { name = "Y", type = "float" }, { name = "Z", type = "float" } },
    emit = function(a, _, ctx)
        local rank = RANK[ctx.gen]
        if rank == 1 then return { a[1], "0.0", "0.0" } end
        return { a[1] .. ".x", a[1] .. ".y", rank >= 3 and (a[1] .. ".z") or "0.0" }
    end }
N.length = { title = "Comprimento", category = "Vetor", inputs = { G("Vetor", 0) },
    outputs = { { name = "Valor", type = "float" } }, emit = call("length") }
N.distance = { title = "Distância", category = "Vetor", inputs = { G("A", 0, 0, 1), G("B", 0.5, 0, 1) },
    outputs = { { name = "Valor", type = "float" } }, emit = call("distance") }
N.rotate = { title = "Rotacionar", category = "Vetor",
    inputs = { UV, F("Ângulo", 0, -6.2832, 6.2832), { name = "Centro", type = "vec2", default = { 0.5, 0.5 }, min = 0, max = 1 } },
    outputs = { { name = "UV", type = "vec2" } },
    emit = function(a, _, ctx) ctx.use("rotate") return "sg_rotate(" .. a[1] .. ", " .. a[2] .. ", " .. a[3] .. ")" end }

-- Patterns
N.noise = { title = "Ruído", category = "Padrões", inputs = { UV, F("Escala", 5, 0.1, 50) },
    outputs = { { name = "Valor", type = "float" } },
    params = { { key = "octaves", label = "Oitavas", kind = "int", default = 4, min = 1, max = 8 } },
    emit = function(a, p, ctx)
        local oct = math.floor(p.octaves or 4)
        if oct <= 1 then
            ctx.use("noise")
            return "sg_noise(" .. a[1] .. " * " .. a[2] .. ")"
        end
        ctx.use("fbm")
        return "sg_fbm(" .. a[1] .. " * " .. a[2] .. ", " .. oct .. ")"
    end }
N.voronoi = { title = "Voronoi", category = "Padrões", inputs = { UV, F("Escala", 6, 0.1, 50) },
    outputs = { { name = "Distância", type = "float" } },
    emit = function(a, _, ctx) ctx.use("voronoi") return "sg_voronoi(" .. a[1] .. " * " .. a[2] .. ")" end }
N.checker = { title = "Xadrez", category = "Padrões", inputs = { UV, F("Escala", 8, 1, 64) },
    outputs = { { name = "Valor", type = "float" } },
    emit = function(a)
        return "mod(floor(" .. a[1] .. ".x * " .. a[2] .. ") + floor(" .. a[1] .. ".y * " .. a[2] .. "), 2.0)"
    end }

-- Color
N.hsv = { title = "HSV", category = "Cor", inputs = { F("Matiz", 0.6, 0, 1), F("Saturação", 0.7, 0, 1), F("Valor", 1, 0, 1) },
    outputs = { { name = "Cor", type = "color" } },
    emit = function(a, _, ctx) ctx.use("hsv") return "sg_hsv(" .. a[1] .. ", " .. a[2] .. ", " .. a[3] .. ")" end }
N.luma = { title = "Cinza", category = "Cor", inputs = { { name = "Cor", type = "color", default = { 1, 1, 1 }, min = 0, max = 1 } },
    outputs = { { name = "Valor", type = "float" } },
    emit = function(a) return "dot(" .. a[1] .. ", vec3(0.299, 0.587, 0.114))" end }
N.invert = { title = "Inverter", category = "Cor", inputs = { { name = "Cor", type = "color", default = { 0, 0, 0 }, min = 0, max = 1 } },
    outputs = { { name = "Cor", type = "color" } },
    emit = function(a) return "(vec3(1.0) - " .. a[1] .. ")" end }

-- Output
N.output = { title = "Saída", category = "Saída",
    inputs = { { name = "Cor", type = "color", default = { 0, 0, 0 }, min = 0, max = 1 }, F("Alfa", 1, 0, 1) },
    unique = true }

for kind, def in pairs(N) do
    def.kind = kind
    def.inputs = def.inputs or {}
    def.outputs = def.outputs or {}
    def.params = def.params or {}
    def.color = CATEGORY_COLORS[def.category]
end

---Output type of a "gen" node (or fixed) -> list of types per port.
---@param def table
---@param gen string
---@return string[]
local function outputTypes(def, gen)
    local out = {}
    for i, o in ipairs(def.outputs) do out[i] = o.type == "any" and gen or o.type end
    return out
end

---------------------------------------------------------------------------
-- Node data
---------------------------------------------------------------------------

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end
SG.copy = copy

---Initial data (parameters at the default values) of a node of type `kind`.
---@param kind string
---@return { kind: string, params: table, values: table }
function SG.newData(kind)
    local def = assert(N[kind], "nó desconhecido: " .. tostring(kind))
    local params = {}
    for _, p in ipairs(def.params) do params[p.key] = copy(p.default) end
    return { kind = kind, params = params, values = {} }
end

---Definition for `GraphEditor:addNode` (ports, color and data).
---@param kind string
---@param extra? table  # fields that override (id, x, y...)
---@return table
function SG.nodeDef(kind, extra)
    local def = assert(N[kind], "nó desconhecido: " .. tostring(kind))
    local inputs, outputs = {}, {}
    for i, p in ipairs(def.inputs) do inputs[i] = { name = p.name, type = p.type } end
    for i, p in ipairs(def.outputs) do outputs[i] = { name = p.name, type = p.type } end
    local d = { title = def.title, color = def.color, inputs = inputs, outputs = outputs, w = 150, data = SG.newData(kind) }
    for k, v in pairs(extra or {}) do d[k] = v end
    return d
end

---Value of an unlinked input: the node's (if changed) or the definition's default.
---@param data table
---@param i integer
---@return any
function SG.inputValue(data, i)
    local v = data.values and data.values[i]
    if v == nil then v = N[data.kind].inputs[i].default end
    return v
end

---------------------------------------------------------------------------
-- Compilation
---------------------------------------------------------------------------

local function num(v)
    v = tonumber(v) or 0
    local s = string.format("%.6g", v)
    if not s:find("[%.eEn]") then s = s .. ".0" end
    if v < 0 then s = "(" .. s .. ")" end
    return s
end

local function vecLiteral(glslType, v)
    if type(v) == "table" then
        local n = glslType == "vec2" and 2 or 3
        local parts = {}
        for i = 1, n do parts[i] = num(v[i] or v[#v] or 0) end
        return glslType .. "(" .. table.concat(parts, ", ") .. ")"
    end
    return glslType .. "(" .. num(v) .. ")"
end

-- Converts `expr` from `from` to `to`; returns the expression or nil.
local function convert(expr, from, to)
    if to == from or (RANK[from] == 3 and RANK[to] == 3) then return expr end
    if from == "float" then return GLSL_TYPE[to] .. "(" .. expr .. ")" end
    return nil
end

-- Expression of an input's default value, converted to `to`.
local function defaultExpr(v, to)
    if v == "uv" then return convert("uv", "vec2", to) or "uv" end
    if to == "float" then return num(type(v) == "table" and v[1] or v) end
    return vecLiteral(GLSL_TYPE[to], v)
end

local function varName(order, port) return "n" .. order .. "_" .. port end

local function nodeLabel(node)
    local def = N[node.data.kind]
    return (def and def.title or "?") .. " (" .. tostring(node.id) .. ")"
end

---@class ShaderGraph.Result
---@field ok boolean
---@field code string|nil
---@field errors { node: string|nil, message: string }[]
---@field types table<string, string[]>   # inferred output types, per node
---@field textures { uniform: string, index: integer }[]
---@field usesTime boolean
---@field glslError string|nil

---Compiles the graph into GLSL. Does not change `nodes`/`links`.
---@param nodes table[]
---@param links table[]
---@return ShaderGraph.Result
function SG.compile(nodes, links)
    local res = { ok = false, errors = {}, types = {}, textures = {}, usesTime = false }
    local function fail(node, msg) res.errors[#res.errors + 1] = { node = node and node.id or nil, message = msg } end

    local byId = {}
    for _, n in ipairs(nodes) do byId[n.id] = n end
    local out
    for _, n in ipairs(nodes) do
        if n.data and n.data.kind == "output" then out = out or n end
    end
    if not out then
        fail(nil, "Falta o nó Saída")
        return res
    end

    -- link feeding each input
    local incoming = {}
    for _, l in ipairs(links) do
        incoming[l.toNode] = incoming[l.toNode] or {}
        incoming[l.toNode][l.toPort] = l
    end

    local order, orderOf, state = {}, {}, {}
    local lines, helpers = {}, {}
    local usesTime = false
    local texUsed = {}

    local ctx = { num = num }
    function ctx.use(name) helpers[name] = true end
    function ctx.needTime() usesTime = true end
    function ctx.vec3(c) return vecLiteral("vec3", c) end
    function ctx.texture(index)
        index = math.max(1, math.floor(tonumber(index) or 1))
        if not texUsed[index] then
            texUsed[index] = true
            res.textures[#res.textures + 1] = { uniform = "tex" .. index, index = index }
        end
        return "tex" .. index
    end

    local visit
    function visit(node)
        if state[node.id] == "done" then return true end
        if state[node.id] == "busy" then fail(node, "Ciclo no grafo em " .. nodeLabel(node)) return false end
        state[node.id] = "busy"
        local def = N[node.data.kind]
        if not def then
            fail(node, "Tipo de nó desconhecido: " .. tostring(node.data.kind))
            return false
        end

        -- 1. resolve the inputs (compile the sources first)
        local ins = {} -- { expr, type, linked }
        local ok = true
        for i = 1, #def.inputs do
            local l = incoming[node.id] and incoming[node.id][i]
            local src = l and byId[l.fromNode]
            if src and visit(src) then
                local sdef = N[src.data.kind]
                local stype = res.types[src.id][l.fromPort]
                if sdef.outputs[l.fromPort] and stype then
                    ins[i] = { expr = varName(orderOf[src.id], l.fromPort), type = stype, linked = true }
                else
                    fail(node, nodeLabel(node) .. ": ligação para uma porta inexistente")
                    ok = false
                end
            elseif src then
                ok = false
            end
        end
        if not ok then state[node.id] = nil return false end

        -- 2. generic type = the largest type linked to the "any" inputs
        local gen, genRank = "float", 1
        for i, port in ipairs(def.inputs) do
            local x = ins[i]
            if port.type == "any" and x then
                local rank = RANK[x.type]
                -- the largest type wins; between vec3 and color, color
                if rank > genRank or (rank == genRank and rank == 3 and x.type == "color") then
                    gen, genRank = x.type, rank
                end
            end
        end
        if def.kind == "output" then gen = "color" end

        -- 3. convert each input to the port's type
        local args = {}
        for i, port in ipairs(def.inputs) do
            local target = port.type == "any" and gen or port.type
            local x = ins[i]
            if x then
                local e = convert(x.expr, x.type, target)
                if not e then
                    fail(node, string.format("%s, entrada %s: %s não converte em %s", nodeLabel(node), port.name, x.type, target))
                    ok = false
                    e = x.expr
                end
                args[i] = e
            else
                args[i] = defaultExpr(SG.inputValue(node.data, i), target)
            end
        end

        res.types[node.id] = outputTypes(def, gen)
        state[node.id] = "done"
        order[#order + 1] = node
        orderOf[node.id] = #order
        if def.kind == "output" then
            res.finalColor, res.finalAlpha = args[1], args[2]
            return ok
        end

        -- 4. emit the outputs
        ctx.gen = gen
        local exprs = def.emit(args, node.data.params or {}, ctx)
        if type(exprs) == "string" then exprs = { exprs } end
        for i = 1, #def.outputs do
            local t = res.types[node.id][i]
            lines[#lines + 1] = string.format("    %s %s = %s;", GLSL_TYPE[t], varName(orderOf[node.id], i), exprs[i])
        end
        return ok
    end

    local okAll = visit(out)
    if not okAll or #res.errors > 0 then return res end

    -- header
    local head = {}
    if usesTime then head[#head + 1] = "extern float time;" end
    table.sort(res.textures, function(a, b) return a.index < b.index end)
    for _, t in ipairs(res.textures) do head[#head + 1] = "extern Image " .. t.uniform .. ";" end
    -- helpers in dependency order
    local want = {}
    local function need(name)
        if want[name] then return end
        want[name] = true
        for _, dep in ipairs(HELPERS[name].needs or {}) do need(dep) end
    end
    for name in pairs(helpers) do need(name) end
    for _, name in ipairs(HELPER_ORDER) do
        if want[name] then head[#head + 1] = HELPERS[name].code end
    end

    local body = {}
    body[#body + 1] = "vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {"
    for _, l in ipairs(lines) do body[#body + 1] = l end
    body[#body + 1] = string.format("    return vec4(%s, %s);", res.finalColor, res.finalAlpha)
    body[#body + 1] = "}"

    res.code = (#head > 0 and (table.concat(head, "\n") .. "\n\n") or "") .. table.concat(body, "\n") .. "\n"
    res.usesTime = usesTime
    res.ok = true
    return res
end

---------------------------------------------------------------------------
-- Exemplos
---------------------------------------------------------------------------
-- { name, nodes = { { id, kind, x, y, params?, values? } }, links = { { from, port, to, port } } }

SG.presets = {
    { name = "Degradê",
      nodes = {
          { id = "uv", kind = "uv", x = 0, y = 40 },
          { id = "split", kind = "split", x = 190, y = 40 },
          { id = "a", kind = "color", x = 190, y = 190, params = { rgb = { 0.1, 0.2, 0.8 } } },
          { id = "b", kind = "color", x = 190, y = 280, params = { rgb = { 0.95, 0.4, 0.2 } } },
          { id = "mix", kind = "mix", x = 400, y = 120 },
          { id = "out", kind = "output", x = 610, y = 120 },
      },
      links = { { "uv", 1, "split", 1 }, { "split", 2, "mix", 3 }, { "a", 1, "mix", 1 }, { "b", 1, "mix", 2 }, { "mix", 1, "out", 1 } } },
    { name = "Anéis pulsantes",
      nodes = {
          { id = "uv", kind = "uv", x = 0, y = 20 },
          { id = "dist", kind = "distance", x = 190, y = 20 },
          { id = "scale", kind = "mul", x = 380, y = 20, values = { nil, 40 } },
          { id = "t", kind = "time", x = 190, y = 230 },
          { id = "tm", kind = "mul", x = 380, y = 230, values = { nil, 4 } },
          { id = "sub", kind = "sub", x = 570, y = 100 },
          { id = "sin", kind = "sin", x = 760, y = 100 },
          { id = "ss", kind = "smoothstep", x = 950, y = 100, values = { -0.4, 0.4 } },
          { id = "a", kind = "color", x = 950, y = 300, params = { rgb = { 0.05, 0.05, 0.2 } } },
          { id = "b", kind = "color", x = 950, y = 390, params = { rgb = { 0.3, 0.9, 0.85 } } },
          { id = "mix", kind = "mix", x = 1140, y = 160 },
          { id = "out", kind = "output", x = 1330, y = 160 },
      },
      links = { { "uv", 1, "dist", 1 }, { "dist", 1, "scale", 1 }, { "t", 1, "tm", 1 }, { "scale", 1, "sub", 1 },
          { "tm", 1, "sub", 2 }, { "sub", 1, "sin", 1 }, { "sin", 1, "ss", 3 }, { "ss", 1, "mix", 3 },
          { "a", 1, "mix", 1 }, { "b", 1, "mix", 2 }, { "mix", 1, "out", 1 } } },
    { name = "Nuvens",
      nodes = {
          { id = "uv", kind = "uv", x = 0, y = 20 },
          { id = "t", kind = "time", x = 0, y = 190 },
          { id = "tm", kind = "mul", x = 190, y = 190, values = { nil, 0.15 } },
          { id = "move", kind = "combine2", x = 380, y = 190 },
          { id = "add", kind = "add", x = 570, y = 60 },
          { id = "noise", kind = "noise", x = 760, y = 60, values = { nil, 3 } },
          { id = "a", kind = "color", x = 760, y = 270, params = { rgb = { 0.12, 0.3, 0.7 } } },
          { id = "b", kind = "color", x = 760, y = 360, params = { rgb = { 1, 1, 1 } } },
          { id = "mix", kind = "mix", x = 950, y = 130 },
          { id = "out", kind = "output", x = 1140, y = 130 },
      },
      links = { { "t", 1, "tm", 1 }, { "tm", 1, "move", 1 }, { "uv", 1, "add", 1 }, { "move", 1, "add", 2 },
          { "add", 1, "noise", 1 }, { "noise", 1, "mix", 3 }, { "a", 1, "mix", 1 }, { "b", 1, "mix", 2 },
          { "mix", 1, "out", 1 } } },
    { name = "Células",
      nodes = {
          { id = "uv", kind = "uv", x = 0, y = 40 },
          { id = "vor", kind = "voronoi", x = 190, y = 40, values = { nil, 7 } },
          { id = "hsv", kind = "hsv", x = 400, y = 40, values = { nil, 0.55, 1 } },
          { id = "mul", kind = "mul", x = 590, y = 40 },
          { id = "out", kind = "output", x = 780, y = 40 },
      },
      links = { { "uv", 1, "vor", 1 }, { "vor", 1, "hsv", 1 }, { "hsv", 1, "mul", 1 }, { "vor", 1, "mul", 2 }, { "mul", 1, "out", 1 } } },
    { name = "Textura girando",
      nodes = {
          { id = "uv", kind = "uv", x = 0, y = 40 },
          { id = "t", kind = "time", x = 0, y = 230 },
          { id = "rot", kind = "rotate", x = 190, y = 100 },
          { id = "tex", kind = "texture", x = 400, y = 100 },
          { id = "inv", kind = "invert", x = 590, y = 100 },
          { id = "out", kind = "output", x = 780, y = 100 },
      },
      links = { { "uv", 1, "rot", 1 }, { "t", 1, "rot", 2 }, { "rot", 1, "tex", 1 }, { "tex", 1, "inv", 1 }, { "inv", 1, "out", 1 } } },
}

---------------------------------------------------------------------------
-- Salvar / abrir
---------------------------------------------------------------------------

local function encodeValue(v, indent)
    local t = type(v)
    if t == "number" then return string.format("%.10g", v)
    elseif t == "string" then return string.format("%q", v)
    elseif t == "boolean" then return tostring(v)
    elseif t == "table" then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b)
            if type(a) == type(b) then return a < b end
            return type(a) == "number"
        end)
        local parts, pad = {}, indent .. "  "
        for _, k in ipairs(keys) do
            local key = type(k) == "number" and ("[" .. k .. "]") or (k:match("^[%a_][%w_]*$") and k or ("[" .. string.format("%q", k) .. "]"))
            parts[#parts + 1] = pad .. key .. " = " .. encodeValue(v[k], pad)
        end
        if #parts == 0 then return "{}" end
        return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
    end
    error("valor não serializável: " .. t)
end

---Lua text (loadable with `SG.decode`) of the graph: positions, parameters, values and links.
---@param nodes table[]
---@param links table[]
---@return string
function SG.encode(nodes, links)
    local out = { nodes = {}, links = {} }
    for i, n in ipairs(nodes) do
        out.nodes[i] = { id = n.id, kind = n.data.kind, x = n.x, y = n.y, params = n.data.params, values = n.data.values }
    end
    for i, l in ipairs(links) do
        out.links[i] = { l.fromNode, l.fromPort, l.toNode, l.toPort }
    end
    return "return " .. encodeValue(out, "") .. "\n"
end

---Reads the text from `SG.encode` (without running code beyond a literal table).
---@param text string
---@return { nodes: table[], links: table[] }|nil graph
---@return string|nil err
function SG.decode(text)
    local chunk, err = load(text, "grafo", "t", {})
    if not chunk then return nil, err end
    local ok, g = pcall(chunk)
    if not ok or type(g) ~= "table" or type(g.nodes) ~= "table" or type(g.links) ~= "table" then
        return nil, "arquivo de grafo inválido"
    end
    for _, n in ipairs(g.nodes) do
        if type(n) ~= "table" or not N[n.kind] then return nil, "nó desconhecido: " .. tostring(type(n) == "table" and n.kind or n) end
    end
    return g
end

return SG
