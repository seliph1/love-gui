---@diagnostic disable
local GUI = require("love-gui")
local Renderer = require("love-gui.render.renderer")
local A = require("love-gui.testing.assertions")

local T = {}
local Element = GUI.Element
local unpack = table.unpack or unpack

-- love.graphics substitute that records the state and the calls.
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
    function g.setScissor(x, y, w, h)
        g.scissor = x and { x, y, w, h } or nil
    end
    function g.rectangle(...) log("rectangle", ...) end
    function g.print(...) log("print", ...) end
    function g.printf(...) log("printf", ...) end
    function g.draw(...) log("draw", ...) end
    g.fontsCreated = 0
    function g.newFont(a, b)
        g.fontsCreated = g.fontsCreated + 1
        local size = type(a) == "number" and a or b
        return {
            size = size,
            getWidth = function(self, s) return #s * self.size end,
            getHeight = function(self) return self.size end,
            getLineHeight = function() return 1 end,
            getWrap = function(self, s, limit)
                local per = math.max(1, math.floor(limit / self.size))
                local lines = {}
                for i = 1, math.max(1, #s), per do lines[#lines + 1] = s:sub(i, i + per - 1) end
                return math.min(#s, per) * self.size, lines
            end,
        }
    end
    return g
end

local function eqScissor(g, x, y, w, h)
    A.truthy(g.scissor, "scissor deveria estar ativo")
    A.eq(table.concat(g.scissor, ","), table.concat({ x, y, w, h }, ","))
end

-- Clipping ------------------------------------------------------------------

T["clipping aninhado interseciona e restaura"] = function()
    local g = fakeGfx()
    local r = Renderer.new({ graphics = g })
    r:begin()
    A.truthy(r:pushClip(0, 0, 100, 100))
    eqScissor(g, 0, 0, 100, 100)
    A.truthy(r:pushClip(50, 50, 100, 100))
    eqScissor(g, 50, 50, 50, 50)
    A.truthy(r:pushClip(60, 0, 10, 200))
    eqScissor(g, 60, 50, 10, 50)
    r:popClip(); eqScissor(g, 50, 50, 50, 50)
    r:popClip(); eqScissor(g, 0, 0, 100, 100)
    r:popClip(); A.eq(g.scissor, nil, "sem recortes, scissor desativado")
    r:finish()
end

T["interseção vazia retorna false e zera o scissor"] = function()
    local g = fakeGfx()
    local r = Renderer.new({ graphics = g })
    r:begin()
    r:pushClip(0, 0, 10, 10)
    A.falsy(r:pushClip(20, 20, 10, 10))
    eqScissor(g, 20, 20, 0, 0)
    r:popClip(); r:popClip()
    r:finish()
end

T["scissor do aplicativo é o recorte externo e é restaurado"] = function()
    local g = fakeGfx()
    g.scissor = { 10, 10, 50, 50 }
    local r = Renderer.new({ graphics = g })
    r:begin()
    r:pushClip(0, 0, 100, 100)
    eqScissor(g, 10, 10, 50, 50)
    r:popClip()
    r:popClip() -- extra: never goes below the application's clip
    eqScissor(g, 10, 10, 50, 50)
    r:pushClip(0, 0, 20, 20)
    r:finish()
    eqScissor(g, 10, 10, 50, 50)
end

T["isVisible: culling contra o recorte atual"] = function()
    local g = fakeGfx()
    local r = Renderer.new({ graphics = g })
    r:begin()
    A.truthy(r:isVisible(-1000, -1000, 5, 5), "sem recorte, tudo é visível")
    r:pushClip(0, 0, 100, 100)
    A.truthy(r:isVisible(90, 90, 50, 50))
    A.falsy(r:isVisible(100, 0, 10, 10), "encostar na borda não conta")
    A.falsy(r:isVisible(-20, 0, 20, 10))
    A.truthy(r:isVisible(500, 500, 0, 0), "sem área nunca é descartado")
    r:finish()
end

-- Graphics state -----------------------------------------------------------

T["estado gráfico não vaza entre elementos nem para o aplicativo"] = function()
    local g = fakeGfx()
    g.color = { 0.1, 0.2, 0.3, 0.4 }
    g.lineWidth = 3
    local r = Renderer.new({ graphics = g })

    local seen = {}
    local Leaky = Element:extend()
    function Leaky:drawSelf()
        seen[#seen + 1] = { g.color[1], g.color[4], g.lineWidth, g.font.name }
        g.setColor(1, 0, 0, 0.5); g.setLineWidth(9); g.setFont({ name = "outra" })
    end
    local root = Leaky:create({ w = 100, h = 100 })
    root:add(Leaky:create({ w = 10, h = 10 }))
    r:begin()
    root:draw(r, 0, 0)
    r:finish()
    A.eq(#seen, 2)
    for _, s in ipairs(seen) do
        A.eq(s[1], 1); A.eq(s[2], 1); A.eq(s[3], 1); A.eq(s[4], "default")
    end
    A.eq(g.color[1], 0.1); A.eq(g.color[4], 0.4)
    A.eq(g.lineWidth, 3)
    A.eq(g.font.name, "default")
end

-- Tree ---------------------------------------------------------------------

T["clipChildren recorta filhos, em coordenadas globais e aninhado"] = function()
    local g = fakeGfx()
    local r = Renderer.new({ graphics = g })
    local clips = {}
    local Probe = Element:extend()
    function Probe:drawSelf() clips[self.name] = g.scissor and table.concat(g.scissor, ",") or "none" end

    local outer = Probe:create({ name = "outer", x = 100, y = 100, w = 200, h = 100, clipChildren = true })
    local inner = Probe:create({ name = "inner", x = 150, y = 0, w = 100, h = 50, clipChildren = true })
    local leaf = Probe:create({ name = "leaf", x = -10, y = 10, w = 500, h = 10 })
    outer:add(inner); inner:add(leaf)

    r:begin()
    outer:draw(r, 0, 0)
    r:finish()
    A.eq(clips.outer, "none", "o próprio elemento não é recortado por si")
    A.eq(clips.inner, "100,100,200,100")
    A.eq(clips.leaf, "250,100,50,50", "interseção de outer e inner")
    A.eq(g.scissor, nil)
end

T["elemento fora do recorte é descartado, mas filhos dentro dele são desenhados"] = function()
    local g = fakeGfx()
    local r = Renderer.new({ graphics = g })
    local drawn = {}
    local Probe = Element:extend()
    function Probe:drawSelf() drawn[#drawn + 1] = self.name end

    local clip = Probe:create({ name = "clip", w = 100, h = 100, clipChildren = true })
    local out = Probe:create({ name = "out", x = 200, y = 0, w = 10, h = 10 })
    local back = Probe:create({ name = "back", x = -190, y = 0, w = 10, h = 10 })
    out:add(back) -- global 10,0: inside the clip
    clip:add(out)
    r:begin(); clip:draw(r, 0, 0); r:finish()
    A.eq(table.concat(drawn, ","), "clip,back")
end

T["recorte vazio pula a subárvore e mantém a pilha balanceada"] = function()
    local g = fakeGfx()
    local r = Renderer.new({ graphics = g })
    local drawn = {}
    local Probe = Element:extend()
    function Probe:drawSelf() drawn[#drawn + 1] = self.name end
    local a = Probe:create({ name = "a", w = 100, h = 100, clipChildren = true })
    local b = Probe:create({ name = "b", x = 200, y = 200, w = 50, h = 50, clipChildren = true })
    b:add(Probe:create({ name = "c", w = 10, h = 10 }))
    a:add(b)
    r:begin(); a:draw(r, 0, 0)
    A.eq(r.n, 0, "pilha balanceada")
    r:finish()
    A.eq(table.concat(drawn, ","), "a")
end

T["Element:draw guarda posição global e funciona sem renderer"] = function()
    local p = Element:create({ x = 10, y = 20, w = 100, h = 100 })
    local c = Element:create({ x = 5, y = 5, w = 10, h = 10 })
    p:add(c)
    p:draw()
    A.eq(c.gx, 15); A.eq(c.gy, 25)
end

T["Context:draw usa begin/finish do renderer"] = function()
    local g = fakeGfx()
    local gui = GUI.new({ width = 100, height = 100, renderer = Renderer.new({ graphics = g }) })
    local Probe = Element:extend()
    local seenScissor
    function Probe:drawSelf() seenScissor = g.scissor end
    gui:add(Probe:create({ w = 50, h = 50 }))
    g.scissor = { 1, 2, 3, 4 }
    gui:draw()
    A.eq(table.concat(seenScissor, ","), "1,2,3,4")
    eqScissor(g, 1, 2, 3, 4)
end

-- Integration with the real love.graphics: draws on a Canvas and checks the pixels.
T["integração: clipping real recorta pixels e restaura o estado"] = function()
    local lg = love.graphics
    local canvas = lg.newCanvas(100, 100)
    local Fill = Element:extend()
    function Fill:drawSelf(r, gx, gy) r:rect(gx, gy, self.w, self.h, self.color) end

    local gui = GUI.new({ width = 100, height = 100 })
    local clip = Fill:create({ x = 10, y = 10, w = 40, h = 40, color = { 0, 0, 1 }, clipChildren = true })
    local big = Fill:create({ x = -10, y = -10, w = 200, h = 200, color = { 1, 0, 0 } })
    clip:add(big)
    gui:add(clip)

    lg.setCanvas(canvas)
    lg.clear(0, 0, 0, 0)
    lg.setColor(0.2, 0.4, 0.6, 0.8)
    gui:draw()
    local r, _, _, a = lg.getColor()
    local scissor = lg.getScissor()
    lg.setCanvas()
    local img = lg.readbackTexture(canvas)

    local function px(x, y)
        local pr, _, pb, pa = img:getPixel(x, y)
        return pr > 0.5 and pa > 0.5 and "red" or (pb > 0.5 and pa > 0.5 and "blue" or "empty")
    end
    A.eq(px(30, 30), "red", "dentro do recorte")
    A.eq(px(55, 30), "empty", "filho vazando à direita foi cortado")
    A.eq(px(30, 55), "empty", "filho vazando abaixo foi cortado")
    A.eq(px(5, 5), "empty", "fora do pai")
    A.truthy(math.abs(r - 0.2) < 0.01 and math.abs(a - 0.8) < 0.01, "cor do aplicativo restaurada")
    A.eq(scissor, nil, "scissor restaurado")
end

-- Primitives and text -----------------------------------------------------------

T["primitivas: rect, border (inset), texto e imagem"] = function()
    local g = fakeGfx()
    local r = Renderer.new({ graphics = g })
    r:begin()
    r:rect(1, 2, 30, 40, { 0.5, 0.5, 0.5 }, 4)
    A.eq(g.calls[1][1], "rectangle"); A.eq(g.calls[1][2], "fill"); A.eq(g.calls[1][7], 4)
    A.eq(g.color[4], 1, "alfa padrão 1")
    r:border(0, 0, 20, 10, { 1, 1, 1 }, 2)
    local c = g.calls[2]
    A.eq(c[2], "line"); A.eq(c[3], 1); A.eq(c[4], 1); A.eq(c[5], 18); A.eq(c[6], 8)
    A.eq(g.lineWidth, 2)
    local font = r:getFont(10)
    r:printIn("ab", 0, 0, 100, 30, "center", nil, font)
    c = g.calls[3]
    A.eq(c[1], "print"); A.eq(c[3], 40, "centralizado na horizontal: (100-20)/2"); A.eq(c[4], 10, "centralizado na vertical: (30-10)/2")
    local img = { getWidth = function() return 10 end, getHeight = function() return 20 end }
    r:image(img, 0, 0, 20, 20)
    c = g.calls[4]
    A.eq(c[1], "draw"); A.eq(c[6], 2); A.eq(c[7], 1)
    r:finish()
end

T["cache de fontes reutiliza instâncias e mede texto"] = function()
    local g = fakeGfx()
    local r = Renderer.new({ graphics = g })
    local a, b, c = r:getFont(12), r:getFont(12), r:getFont(16)
    A.eq(a, b)
    A.truthy(a ~= c)
    A.eq(g.fontsCreated, 2)
    local w, h = r.text.measure(a, "abc")
    A.eq(w, 36); A.eq(h, 12)
    local _, wh = r.text.measureWrapped(a, "abcdef", 24)
    A.eq(wh, 36, "3 linhas de 2 caracteres")
    r.text:clear()
    r:getFont(12)
    A.eq(g.fontsCreated, 3)
end

-- Third-party libraries -------------------------------------------------------

T["third-party/bump carrega e responde a point/rect query"] = function()
    local bump = require("love-gui.third-party.bump")
    local world = bump.newWorld(64)
    local a, b = {}, {}
    world:add(a, 0, 0, 100, 100)
    world:add(b, 50, 50, 100, 100)
    local _, len = world:queryPoint(75, 75)
    A.eq(len, 2)
    local items
    items, len = world:queryPoint(10, 10)
    A.eq(len, 1); A.eq(items[1], a)
    local _, n = world:queryRect(120, 120, 10, 10)
    A.eq(n, 1)
end

T["third-party/input (InputField) edita texto"] = function()
    local InputField = require("love-gui.third-party.input")
    local field = InputField("ola")
    field:setDimensions(200, 30)
    field:setFont(love.graphics.newFont(14))
    field:setCursor(3)
    field:textinput("!")
    A.eq(field:getText(), "ola!")
    field:selectAll()
    field:textinput("x")
    A.eq(field:getText(), "x")
end

T["texto é desenhado em coordenadas inteiras"] = function()
    local g = fakeGfx()
    local r = Renderer.new({ graphics = g })
    r:begin()
    r:print("ab", 10.4, 20.5)
    r:printBox("ab", 3.7, 4.2, 50, "left")
    local font = r:getFont(10)
    r:printIn("abc", 0.3, 0.3, 51, 25, "center", nil, font) -- fractional remainder
    r:printIn("abc", 0, 0, 51, 25, "right", nil, font)
    r:printIn("abcdefgh", 0.3, 0.3, 51, 25, "center", nil, font) -- does not fit: printf
    r:finish()
    for _, c in ipairs(g.calls) do
        if c[1] == "print" or c[1] == "printf" then
            A.eq(c[3], math.floor(c[3]), c[1] .. " x inteiro")
            A.eq(c[4], math.floor(c[4]), c[1] .. " y inteiro")
        end
    end
    A.eq(g.calls[1][3], 10); A.eq(g.calls[1][4], 21)
end

T["text: plain strings are laid out once and reused (real love.graphics)"] = function()
    local r = Renderer.new()
    local font = r:getFont(12)
    r:print("hello", 1, 1, nil, font)
    r:print("hello", 5, 5, nil, font)
    r:printBox("hello world", 1, 1, 40, "left", nil, font)
    r:printBox("hello world", 9, 9, 40, "left", nil, font)
    A.eq(r.textBatchCount, 2, "one batch for print and one for printBox")
    r:printBox("hello world", 1, 1, 60, "left", nil, font)
    A.eq(r.textBatchCount, 3, "another wrap limit is another layout")
    r:print({ { 1, 0, 0 }, "colored" }, 1, 1, nil, font)
    A.eq(r.textBatchCount, 3, "colored text tables are not cached")
end

return T
