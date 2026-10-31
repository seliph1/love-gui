---@diagnostic disable
-- Widget Image: modos de ajuste, alinhamento, region (atlas), filtro e recorte.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}
local unpack = table.unpack or unpack

local function fakeImage(w, h)
    local img = { filter = nil }
    function img:getWidth() return w end
    function img:getHeight() return h end
    function img:setFilter(a, b) self.filter = { a, b } end
    return img
end

-- Desenha o widget e devolve a última chamada gfx.draw: x, y, escala x/y e o scissor ativo.
local function render(props)
    local ctx, g = H.newCtx()
    local real = g.draw
    local seen
    g.draw = function(img, x, y, rot, sx, sy)
        seen = { x = x, y = y, sx = sx, sy = sy, clip = g.scissor and { unpack(g.scissor) } }
        real(img, x, y, rot, sx, sy)
    end
    props.x, props.y = props.x or 0, props.y or 0
    local el = ctx:add(GUI.Image.new(props))
    ctx:update(0)
    ctx:draw()
    return seen, el, g
end

local function near(a, b) A.truthy(math.abs(a - b) < 1e-6, ("%s != %s"):format(a, b)) end

T["image: stretch preenche a caixa distorcendo"] = function()
    local d = render({ image = fakeImage(40, 20), w = 100, h = 100 })
    near(d.x, 0); near(d.y, 0); near(d.sx, 2.5); near(d.sy, 5)
    A.eq(d.clip, nil) -- sem excesso, sem recorte
end

T["image: contain mantém a proporção e centraliza"] = function()
    local d = render({ image = fakeImage(40, 20), w = 100, h = 100, fit = "contain" })
    near(d.sx, 2.5); near(d.sy, 2.5)
    near(d.x, 0); near(d.y, 25) -- 100x50 centralizado na vertical
end

T["image: align start e end encostam nas bordas"] = function()
    local s = render({ image = fakeImage(40, 20), w = 100, h = 100, fit = "contain", align = "start" })
    near(s.y, 0)
    local e = render({ image = fakeImage(40, 20), w = 100, h = 100, fit = "contain", align = "end" })
    near(e.y, 50)
end

T["image: cover preenche e recorta o excesso"] = function()
    local d = render({ image = fakeImage(40, 20), w = 100, h = 100, fit = "cover" })
    near(d.sx, 5); near(d.sy, 5) -- 200x100 numa caixa 100x100
    near(d.x, -50); near(d.y, 0) -- centralizada: sobra 50 de cada lado
    A.eq(d.clip[1], 0); A.eq(d.clip[3], 100) -- recorte = a caixa
end

T["image: none usa o tamanho original e recorta o que passa"] = function()
    local d = render({ image = fakeImage(200, 50), w = 100, h = 100, fit = "none" })
    near(d.sx, 1); near(d.x, -50); near(d.y, 25)
    A.eq(d.clip[3], 100); A.eq(d.clip[4], 50) -- interseção da caixa com a imagem
end

T["image: region mostra só um trecho do atlas"] = function()
    -- trecho 16x16 em (32, 16) esticado para 64x64: escala 4; a imagem é deslocada por -sx*k
    local d, el = render({ image = fakeImage(128, 64), region = { 32, 16, 16, 16 }, w = 64, h = 64 })
    near(d.sx, 4); near(d.x, -128); near(d.y, -64)
    A.eq(d.clip[3], 64); A.eq(d.clip[4], 64)
    A.eq(el:measureSelf(), 16)
end

T["image: tamanho padrão vem da imagem ou da region"] = function()
    local i = GUI.Image.new({ image = fakeImage(32, 16) })
    A.eq(i.w, 32); A.eq(i.h, 16)
    local r = GUI.Image.new({ image = fakeImage(128, 64), region = { 0, 0, 24, 12 } })
    A.eq(r.w, 24); A.eq(r.h, 12)
end

T["image: filter nearest é aplicado à imagem"] = function()
    local img = fakeImage(8, 8)
    GUI.Image.new({ image = img, filter = "nearest" })
    A.eq(img.filter[1], "nearest"); A.eq(img.filter[2], "nearest")
end

T["image: sem imagem não desenha e não é atingida pelo mouse"] = function()
    local d, el = render({ w = 10, h = 10 })
    A.eq(d, nil)
    A.falsy(el.hittable)
end

-- Shaders -----------------------------------------------------------------------

local function fakeShader(uniforms)
    local sh = { sent = {} }
    function sh:hasUniform(name) return uniforms[name] == true end
    function sh:send(name, value) self.sent[name] = value end
    return sh
end

-- Desenha com gfx falso que registra getShader/setShader; devolve a sequência de chamadas.
local function renderWithShader(props, dt)
    local ctx, g = H.newCtx()
    local order = {}
    local current = "app"
    g.getShader = function() return current end
    g.setShader = function(sh) current = sh; order[#order + 1] = sh end
    local real = g.draw
    g.draw = function(...) order[#order + 1] = "draw:" .. tostring(current == props.shader); real(...) end
    props.x, props.y = 0, 0
    local el = ctx:add(GUI.Image.new(props))
    ctx:update(dt or 0)
    ctx:draw()
    return order, el, current
end

T["image: shader vale só durante o desenho e o anterior é restaurado"] = function()
    local sh = fakeShader({})
    local order, _, after = renderWithShader({ image = fakeImage(8, 8), w = 16, h = 16, shader = sh })
    A.eq(order[1], sh); A.eq(order[2], "draw:true"); A.eq(order[3], "app")
    A.eq(after, "app")
end

T["image: sem shader não mexe no estado de shader"] = function()
    local order = renderWithShader({ image = fakeImage(8, 8), w = 16, h = 16 })
    A.eq(#order, 1); A.eq(order[1], "draw:false")
end

T["image: envia time, size e uniforms ao shader"] = function()
    local sh = fakeShader({ time = true, size = true, amount = true })
    local _, el = renderWithShader({ image = fakeImage(8, 8), w = 30, h = 20, shader = sh,
        uniforms = { amount = 0.5, ausente = 1 } }, 0.25)
    A.eq(sh.sent.time, 0.25)
    A.eq(sh.sent.size[1], 30); A.eq(sh.sent.size[2], 20)
    A.eq(sh.sent.amount, 0.5)
    A.eq(sh.sent.ausente, nil) -- uniforms que o shader não declara são ignorados
    A.eq(el.time, 0.25)
end

T["image: uniforms como função recebe o shader e o elemento"] = function()
    local sh = fakeShader({})
    local got
    renderWithShader({ image = fakeImage(8, 8), w = 8, h = 8, shader = sh,
        uniforms = function(s, e) got = { s, e } end })
    A.eq(got[1], sh)
    A.truthy(got[2].shader == sh)
end

-- Com o love.graphics real: o shader é compilado, altera os pixels só da imagem e é restaurado.
T["image: shader real altera os pixels e não vaza para o resto"] = function()
    local lg = love.graphics
    local ok, shader = pcall(lg.newShader, [[
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            vec4 p = Texel(tex, uv) * color;
            return vec4(p.g, p.r, p.b, p.a); // troca vermelho e verde
        }
    ]])
    A.truthy(ok, tostring(shader))
    local data = love.image.newImageData(4, 4)
    data:mapPixel(function() return 1, 0, 0, 1 end) -- vermelho puro
    local img = lg.newImage(data)
    img:setFilter("nearest", "nearest")

    local canvas = lg.newCanvas(100, 40)
    local gui = GUI.new({ width = 100, height = 40 })
    gui:add(GUI.Image.new({ x = 0, y = 0, w = 40, h = 40, image = img }))
    gui:add(GUI.Image.new({ x = 50, y = 0, w = 40, h = 40, image = img, shader = shader }))
    lg.setCanvas(canvas)
    lg.clear(0, 0, 0, 0)
    gui:update(0)
    gui:draw()
    local restored = lg.getShader()
    lg.setCanvas()
    local out = lg.readbackTexture(canvas)

    local r1, g1 = out:getPixel(20, 20)
    local r2, g2 = out:getPixel(70, 20)
    A.truthy(r1 > 0.9 and g1 < 0.1, "imagem sem shader continua vermelha")
    A.truthy(g2 > 0.9 and r2 < 0.1, "imagem com shader ficou verde")
    A.eq(restored, nil)
end

return T
