---@diagnostic disable
local NinePatch = require("love-gui.render.ninepatch")
local Renderer = require("love-gui.render.renderer")
local A = require("love-gui.testing.assertions")

local T = {}

local function fakeImage(w, h)
    return { getWidth = function() return w end, getHeight = function() return h end }
end

local function fakeGfx()
    local g = { draws = {} }
    function g.newQuad(x, y, w, h, iw, ih) return { x = x, y = y, w = w, h = h, iw = iw, ih = ih } end
    function g.draw(img, quad, x, y, rot, sx, sy)
        g.draws[#g.draws + 1] = { quad = quad, x = x, y = y, sx = sx, sy = sy }
    end
    g.getColor = function() return 1, 1, 1, 1 end
    g.setColor = function(...) g.color = { ... } end
    return g
end

T["9 quads: cantos fixos, bordas e centro esticados"] = function()
    local g = fakeGfx()
    local np = NinePatch.new(fakeImage(30, 30), { 5, 4, 5, 6 }, { graphics = g })
    np:draw(100, 200, 80, 60)
    A.eq(#g.draws, 9)
    local byQuad = {}
    for _, d in ipairs(g.draws) do byQuad[d.quad.x .. "," .. d.quad.y] = d end
    local tl, c, br = byQuad["0,0"], byQuad["5,4"], byQuad["25,24"]
    A.eq(tl.x, 100); A.eq(tl.y, 200); A.eq(tl.sx, 1); A.eq(tl.sy, 1)
    A.eq(c.x, 105); A.eq(c.y, 204)
    A.eq(c.sx, 70 / 20, "centro: 80 - 5 - 5 = 70 de 20 px de origem")
    A.eq(c.sy, 50 / 20, "centro: 60 - 4 - 6 = 50 de 20 px de origem")
    A.eq(br.x, 175); A.eq(br.y, 254); A.eq(br.sx, 1)
    A.eq(tl.quad.iw, 30, "quads referenciam o tamanho da imagem")
end

T["margens aceitam número, nomeadas e região de atlas"] = function()
    local g = fakeGfx()
    local a = NinePatch.new(fakeImage(20, 20), 3, { graphics = g })
    A.eq(table.concat({ a:getMargins() }, ","), "3,3,3,3")
    local b = NinePatch.new(fakeImage(20, 20), { left = 1, top = 2, right = 3, bottom = 4 }, { graphics = g })
    A.eq(table.concat({ b:getMargins() }, ","), "1,2,3,4")
    A.eq(table.concat({ b:getMinSize() }, ","), "4,6")

    local atlas = NinePatch.new(fakeImage(100, 50), 2, { graphics = g, region = { 60, 10, 20, 20 } })
    atlas:draw(0, 0, 20, 20)
    local first = g.draws[1].quad
    A.eq(first.x, 60); A.eq(first.y, 10)
    A.errors(function() NinePatch.new(fakeImage(10, 10), 6, { graphics = g }) end, "margins")
    A.errors(function() NinePatch.new(fakeImage(10, 10), 1, { graphics = g, region = { 5, 5, 10, 10 } }) end, "region")
end

T["margem zero omite células; destino menor encolhe as margens"] = function()
    local g = fakeGfx()
    local bar = NinePatch.new(fakeImage(16, 8), { 4, 0, 4, 0 }, { graphics = g })
    bar:draw(0, 0, 40, 8)
    A.eq(#g.draws, 3, "só três faixas horizontais")

    g.draws = {}
    local np = NinePatch.new(fakeImage(20, 20), { 8, 8, 8, 8 }, { graphics = g })
    np:draw(0, 0, 8, 20) -- width smaller than 16: horizontal margins become 4 each
    for _, d in ipairs(g.draws) do
        A.truthy(d.sx * d.quad.w <= 4 + 1e-9, "nenhuma coluna passa de 4 px")
    end
    A.eq(#g.draws, 6, "coluna central sumiu")
    g.draws = {}
    np:draw(0, 0, 0, 10)
    A.eq(#g.draws, 0, "tamanho vazio não desenha")
end

T["Renderer:ninePatch usa o gfx do renderer e aplica a cor"] = function()
    local g = fakeGfx()
    local np = NinePatch.new(fakeImage(9, 9), 3, { graphics = g })
    local r = Renderer.new({ graphics = g })
    r:ninePatch(np, 0, 0, 30, 30, { 1, 0, 0 })
    A.eq(g.color[1], 1); A.eq(g.color[2], 0)
    A.eq(#g.draws, 9)
end

-- Integration: real 6x6 image (colored corners), stretched to 30x30.
T["integração: pixels reais — cantos preservados, centro esticado"] = function()
    local lg = love.graphics
    local data = love.image.newImageData(6, 6)
    data:mapPixel(function(x, y)
        if x < 2 and y < 2 then return 1, 0, 0, 1 end   -- top-left corner: red
        if x >= 4 and y >= 4 then return 0, 0, 1, 1 end -- bottom-right corner: blue
        return 0, 1, 0, 1                               -- resto: verde
    end)
    local img = lg.newImage(data)
    img:setFilter("nearest", "nearest")
    local np = NinePatch.new(img, 2)
    local canvas = lg.newCanvas(40, 40)
    lg.setCanvas(canvas)
    lg.clear(0, 0, 0, 0)
    lg.setColor(1, 1, 1, 1)
    np:draw(5, 5, 30, 30)
    lg.setCanvas()
    local out = lg.readbackTexture(canvas)
    local function name(x, y)
        local r, _, b, a = out:getPixel(x, y)
        if a < 0.5 then return "empty" end
        return r > 0.5 and "red" or (b > 0.5 and "blue" or "green")
    end
    A.eq(name(5, 5), "red"); A.eq(name(6, 6), "red")
    A.eq(name(7, 7), "green", "canto de 2 px não cresceu")
    A.eq(name(20, 20), "green", "centro")
    A.eq(name(34, 34), "blue"); A.eq(name(32, 32), "green")
    A.eq(name(4, 4), "empty"); A.eq(name(36, 36), "empty")
end

T["tile = true repete o centro no tamanho original e corta a última repetição"] = function()
    local g = fakeGfx()
    local np = NinePatch.new(fakeImage(30, 30), 5, { graphics = g, tile = true })
    np:draw(100, 200, 80, 60) -- centro de destino: 70 x 50, origem 20 x 20
    local center = {}
    for _, d in ipairs(g.draws) do
        if d.quad.x == 5 and d.quad.y == 5 then center[#center + 1] = d end
    end
    A.eq(#center, 4 * 3, "3 repetições inteiras + 1 cortada em cada eixo")
    A.eq(#g.draws, 12 + 8, "os 8 vizinhos continuam esticados")
    for _, d in ipairs(center) do A.eq(d.sx, 1); A.eq(d.sy, 1, "sem escala") end
    local widths = {}
    for _, d in ipairs(center) do widths[d.quad.w] = true end
    A.truthy(widths[20] and widths[10], "quads de 20 px e o resto de 10 px")
    local last = center[#center]
    A.eq(last.x, 105 + 60); A.eq(last.y, 205 + 40)
    -- mesmo tamanho: nada a repetir
    g.draws = {}
    np:draw(0, 0, 30, 30)
    A.eq(#g.draws, 9)
end

T["tile = \"all\" repete as bordas ao longo do eixo longo; cantos nunca"] = function()
    local g = fakeGfx()
    local np = NinePatch.new(fakeImage(30, 30), 5, { graphics = g, tile = "all" })
    np:draw(0, 0, 80, 60)
    local top, corner = 0, 0
    for _, d in ipairs(g.draws) do
        if d.quad.x == 5 and d.quad.y == 0 then top = top + 1; A.eq(d.sy, 1) end
        if d.quad.x == 0 and d.quad.y == 0 then corner = corner + 1 end
    end
    A.eq(top, 4, "borda de cima: 70 px em tiles de 20")
    A.eq(corner, 1)
    A.errors(function() NinePatch.new(fakeImage(30, 30), 5, { graphics = g, tile = "x" }) end, "tile")
end

T["tile: quads cortados são reaproveitados entre desenhos"] = function()
    local g = fakeGfx()
    local made = 0
    local newQuad = g.newQuad
    g.newQuad = function(...) made = made + 1; return newQuad(...) end
    local np = NinePatch.new(fakeImage(30, 30), 5, { graphics = g, tile = true })
    np:draw(0, 0, 80, 60)
    local after = made
    np:draw(0, 0, 80, 60)
    A.eq(made, after, "o segundo desenho não cria quads")
end

return T
