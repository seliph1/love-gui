---@diagnostic disable
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")
local Renderer = require("love-gui.render.renderer")

local T = {}

T["canvas: criação e propriedades básicas"] = function()
    local ctx = H.newCtx()
    local canvas = ctx:add(GUI.Canvas.new({
        x = 10, y = 10, w = 200, h = 150,
        zoomable = true,
        pannable = true,
    }))
    ctx:update(0)
    A.eq(canvas.w, 200)
    A.eq(canvas.h, 150)
    A.eq(canvas.zoom, 1)
    A.eq(canvas.panX, 0)
    A.eq(canvas.panY, 0)
    A.truthy(canvas.zoomable)
    A.truthy(canvas.pannable)
end

T["canvas: conversão de coordenadas locais e mundiais"] = function()
    local ctx = H.newCtx()
    local canvas = ctx:add(GUI.Canvas.new({
        x = 50, y = 50, w = 200, h = 200,
        panX = 20, panY = 30,
        zoom = 2,
    }))
    ctx:update(0)

    -- Local -> World
    -- wx = (lx - panX) / zoom = (100 - 20) / 2 = 40
    -- wy = (ly - panY) / zoom = (150 - 30) / 2 = 60
    local wx, wy = canvas:toWorld(100, 150)
    A.eq(wx, 40)
    A.eq(wy, 60)

    -- World -> Local
    -- lx = wx * zoom + panX = 40 * 2 + 20 = 100
    local lx, ly = canvas:worldToLocal(40, 60)
    A.eq(lx, 100)
    A.eq(ly, 150)

    -- Global -> World: global (150, 200) -> local (100, 150) -> world (40, 60)
    local gwx, gwy = canvas:globalToWorld(150, 200)
    A.eq(gwx, 40)
    A.eq(gwy, 60)
end

T["canvas: zoom e ancoragem"] = function()
    local ctx = H.newCtx()
    local canvas = ctx:add(GUI.Canvas.new({
        x = 0, y = 0, w = 100, h = 100,
        zoomable = true,
        minZoom = 0.5,
        maxZoom = 4.0,
    }))
    ctx:update(0)

    -- Zoom com âncora no centro (50, 50)
    canvas:setZoom(2, 50, 50)
    A.eq(canvas.zoom, 2)
    -- Antes: (50, 50) no mundo era (50, 50).
    -- Depois: wx = (50 - panX) / 2 deve ser 50 => panX = -50
    A.eq(canvas.panX, -50)
    A.eq(canvas.panY, -50)

    -- Clamping aos limites
    canvas:setZoom(10)
    A.eq(canvas.zoom, 4.0)
    canvas:setZoom(0.01)
    A.eq(canvas.zoom, 0.5)

    canvas:resetView()
    A.eq(canvas.zoom, 1)
    A.eq(canvas.panX, 0)
    A.eq(canvas.panY, 0)
end

T["canvas: pan e centralização (centerOn)"] = function()
    local ctx = H.newCtx()
    local canvas = ctx:add(GUI.Canvas.new({
        x = 0, y = 0, w = 200, h = 200,
        zoom = 1,
    }))
    ctx:update(0)

    -- Centralizar no ponto de mundo (1000, 2000)
    canvas:centerOn(1000, 2000)
    -- panX = 200/2 - 1000*1 = -900
    -- panY = 200/2 - 2000*1 = -1900
    A.eq(canvas.panX, -900)
    A.eq(canvas.panY, -1900)
    local wx, wy = canvas:toWorld(100, 100)
    A.eq(wx, 1000)
    A.eq(wy, 2000)
end

T["canvas: eventos de mouse locais e mundiais"] = function()
    local ctx = H.newCtx()
    local canvas = ctx:add(GUI.Canvas.new({
        x = 10, y = 20, w = 100, h = 100,
        panX = 0, panY = 0, zoom = 1,
    }))
    ctx:update(0)

    local downEvent, upEvent, moveEvent
    canvas:on("canvasdown", function(ev) downEvent = ev end)
    canvas:on("canvasup", function(ev) upEvent = ev end)
    canvas:on("canvasmove", function(ev) moveEvent = ev end)

    ctx:mousemoved(30, 40, 0, 0)
    ctx:mousepressed(30, 40, 1, false, 1)
    A.truthy(downEvent)
    A.eq(downEvent.lx, 20)
    A.eq(downEvent.ly, 20)
    A.eq(downEvent.wx, 20)
    A.eq(downEvent.wy, 20)

    ctx:mousemoved(35, 45, 5, 5)
    A.truthy(moveEvent)
    A.eq(moveEvent.lx, 25)
    A.eq(moveEvent.ly, 25)

    ctx:mousereleased(35, 45, 1, false, 1)
    A.truthy(upEvent)
    A.eq(upEvent.lx, 25)
end

T["canvas: roda do mouse faz zoom quando zoomable"] = function()
    local ctx = H.newCtx()
    local canvas = ctx:add(GUI.Canvas.new({
        x = 0, y = 0, w = 100, h = 100,
        zoomable = true,
        zoomStep = 1.2,
    }))
    ctx:update(0)

    ctx:mousemoved(50, 50, 0, 0)
    ctx:wheelmoved(0, 1) -- roda para cima = zoom in
    A.truthy(canvas.zoom > 1)

    ctx:wheelmoved(0, -1) -- roda para baixo = zoom out
    A.truthy(canvas.zoom <= 1.01)
end

T["canvas: arraste de pan com botão configurado"] = function()
    local ctx = H.newCtx()
    local canvas = ctx:add(GUI.Canvas.new({
        x = 0, y = 0, w = 100, h = 100,
        pannable = true,
        panButton = 3,
    }))
    ctx:update(0)

    -- Clique botão do meio e arraste
    ctx:mousemoved(20, 20, 0, 0)
    ctx:mousepressed(20, 20, 3, false, 1)
    ctx:mousemoved(50, 60, 30, 40)
    ctx:mousereleased(50, 60, 3, false, 1)

    A.eq(canvas.panX, 30)
    A.eq(canvas.panY, 40)
end

T["canvas: chamada de onDraw durante o desenho"] = function()
    local ctx, g = H.newCtx()
    local drawn = 0
    local canvas = ctx:add(GUI.Canvas.new({
        x = 0, y = 0, w = 100, h = 100,
        checkerboard = true,
        onDraw = function(self, r, w, h)
            drawn = drawn + 1
            r:rect(0, 0, w, h, { 1, 0, 0, 1 })
        end,
    }))
    ctx:draw()
    A.eq(drawn, 1)
    A.truthy(#g.calls > 0)
end

T["canvas: focusable é true por padrão e respeita false"] = function()
    A.eq(GUI.Canvas.new({}).focusable, true)
    A.eq(GUI.Canvas.new().focusable, true)
    A.eq(GUI.Canvas.new({ focusable = false }).focusable, false)
end

-- Adds to the fake graphics what the Canvas needs: transforms, render targets and a state stack.
local function withCanvasSupport(g)
    local stack = {}
    g.translates, g.targets, g.created = {}, {}, 0
    g.blend, g.alphaMode = "alpha", "alphamultiply"
    function g.push(mode)
        stack[#stack + 1] = mode == "all" and { scissor = g.scissor, color = g.color, canvas = g.canvas } or false
    end
    function g.pop()
        local saved = table.remove(stack)
        if saved then g.scissor, g.color, g.canvas = saved.scissor, saved.color, saved.canvas end
    end
    function g.translate(x, y) g.translates[#g.translates + 1] = { x, y } end
    function g.scale() end
    function g.origin() end
    function g.clear() end
    function g.setCanvas(c) g.canvas = c; g.targets[#g.targets + 1] = c end
    function g.getBlendMode() return g.blend, g.alphaMode end
    function g.setBlendMode(mode, alphaMode) g.blend, g.alphaMode = mode, alphaMode or "alphamultiply" end
    function g.newCanvas(w, h)
        g.created = g.created + 1
        return { w = w, h = h, release = function(self) self.released = true end }
    end
    return g
end

T["canvas: origem de onDraw é o widget com ou sem pan"] = function()
    local ctx, g = H.newCtx()
    withCanvasSupport(g)
    local canvas = ctx:add(GUI.Canvas.new({ x = 30, y = 40, w = 100, h = 100, onDraw = function() end }))
    ctx:draw()
    A.eq(g.translates[1][1], 30)
    A.eq(g.translates[1][2], 40)

    canvas:setPan(5, 7)
    ctx:draw()
    A.eq(g.translates[2][1], 35)
    A.eq(g.translates[2][2], 47)
end

T["canvas: onDraw não herda a cor deixada pelo fundo"] = function()
    local ctx, g = H.newCtx()
    withCanvasSupport(g)
    local seen
    ctx:add(GUI.Canvas.new({ x = 0, y = 0, w = 50, h = 50, clearColor = { 0.2, 0.3, 0.4, 1 },
        onDraw = function() seen = g.color end }))
    ctx:draw()
    A.eq(seen[1], 1)
    A.eq(seen[2], 1)
    A.eq(seen[3], 1)
end

T["canvas: pushClip e popClip ficam pareados com recorte vazio"] = function()
    local g = withCanvasSupport(H.fakeGfx())
    local r = Renderer.new({ graphics = g })
    local canvas = GUI.Canvas.new({ w = 50, h = 50 })
    r:begin()
    r:pushClip(0, 0, 10, 10)
    canvas:drawSelf(r, 100, 100) -- completely outside the clip
    A.eq(r.n, 1)
    r:popClip()
    r:finish()
end

T["canvas: cache só redesenha quando sujo e aceita largura fracionária"] = function()
    local ctx, g = H.newCtx()
    withCanvasSupport(g)
    local drawn = 0
    local canvas = ctx:add(GUI.Canvas.new({ x = 0, y = 0, w = 100.5, h = 50, useCanvas = true,
        onDraw = function() drawn = drawn + 1 end }))
    ctx:draw()
    ctx:draw()
    A.eq(g.created, 1)
    A.eq(drawn, 1)

    canvas:redraw()
    ctx:draw()
    A.eq(g.created, 1)
    A.eq(drawn, 2)

    local old = canvas._canvas
    canvas:setSize(200, 50)
    ctx:draw()
    A.eq(g.created, 2)
    A.eq(drawn, 3)
    A.truthy(old.released)
end

T["renderer: renderTo isola o recorte, a opacidade e o scissor do quadro"] = function()
    local g = withCanvasSupport(H.fakeGfx())
    local r = Renderer.new({ graphics = g })
    local target = g.newCanvas(10, 10)
    r:begin()
    r:pushClip(10, 20, 30, 40)
    r.alpha = 0.5
    local ran = false
    r:renderTo(target, function()
        ran = true
        A.eq(g.canvas, target)
        A.eq(g.scissor, nil)
        A.eq(r.alpha, 1)
        A.eq(r:getClip(), nil)
        r:pushClip(1, 2, 3, 4) -- must not overwrite the clip of the frame
        r:popClip()
    end)
    A.truthy(ran)
    A.eq(g.canvas, nil)
    A.eq(r.alpha, 0.5)
    local x, y, w, h = r:getClip()
    A.eq(x, 10); A.eq(y, 20); A.eq(w, 30); A.eq(h, 40)
    A.eq(g.scissor[1], 10)
    r:finish()
end

-- Tests below check real pixels, so they only run with a working love.graphics.
local function hasRealGraphics()
    local gfx = love and love.graphics
    return gfx and gfx.isActive and gfx.isActive() and gfx.newCanvas ~= nil
end

local SCREEN_W, SCREEN_H = 400, 300
local BLACK_BG = { bg = { 0, 0, 0, 1 }, borderWidth = 0 }

-- Draws a Canvas with `props` onto black and returns a function that reads a screen pixel.
local function renderPixels(props, scale)
    local gfx = love.graphics
    local gui = GUI.new({ width = SCREEN_W, height = SCREEN_H, scale = scale })
    local merged = { x = 100, y = 100, w = 200, h = 100, style = BLACK_BG }
    for k, v in pairs(props) do merged[k] = v end
    gui.root:add(GUI.Canvas.new(merged))
    gui:update(0)
    local target = gfx.newCanvas(SCREEN_W, SCREEN_H)
    gfx.push("all")
    gfx.origin()
    gfx.setScissor()
    gfx.setCanvas(target)
    gfx.clear(0, 0, 0, 1)
    gui:draw()
    gfx.pop()
    local data = gfx.readbackTexture and gfx.readbackTexture(target) or target:newImageData()
    return function(x, y) return data:getPixel(x, y) end
end

local function assertPixel(read, x, y, er, eg, eb)
    local pr, pg, pb = read(x, y)
    local tol = 0.02
    local label = ("pixel (%d, %d) = (%.2f, %.2f, %.2f), expected (%.2f, %.2f, %.2f)"):format(x, y, pr, pg, pb, er, eg, eb)
    A.truthy(math.abs(pr - er) < tol and math.abs(pg - eg) < tol and math.abs(pb - eb) < tol, label)
end

local function fillWhite(_, r, w, h) r:rect(0, 0, w, h, { 1, 1, 1, 1 }) end

T["canvas (pixels): desenho direto sem pan aparece dentro do widget"] = function()
    if not hasRealGraphics() then return end
    local read = renderPixels({ onDraw = fillWhite })
    assertPixel(read, 200, 150, 1, 1, 1)
    assertPixel(read, 50, 50, 0, 0, 0)
end

T["canvas (pixels): pan desloca o conteúdo sem mudar a origem"] = function()
    if not hasRealGraphics() then return end
    local read = renderPixels({ panX = 10, onDraw = fillWhite })
    assertPixel(read, 105, 150, 0, 0, 0)
    assertPixel(read, 115, 150, 1, 1, 1)
end

T["canvas (pixels): useCanvas com clip mostra o conteúdo inteiro"] = function()
    if not hasRealGraphics() then return end
    local read = renderPixels({ useCanvas = true, onDraw = fillWhite })
    assertPixel(read, 105, 105, 1, 1, 1)
    assertPixel(read, 200, 150, 1, 1, 1)
    assertPixel(read, 295, 195, 1, 1, 1)
    assertPixel(read, 305, 150, 0, 0, 0)
end

T["canvas (pixels): useCanvas não tinge o conteúdo"] = function()
    if not hasRealGraphics() then return end
    local read = renderPixels({ useCanvas = true, clip = false, onDraw = fillWhite })
    assertPixel(read, 200, 150, 1, 1, 1)
end

T["canvas (pixels): useCanvas não aplica o alfa do conteúdo duas vezes"] = function()
    if not hasRealGraphics() then return end
    local read = renderPixels({ useCanvas = true,
        onDraw = function(_, r, w, h) r:rect(0, 0, w, h, { 1, 0, 0, 0.5 }) end })
    assertPixel(read, 200, 150, 0.5, 0, 0)
end

T["canvas (pixels): useCanvas não aplica a opacidade duas vezes"] = function()
    if not hasRealGraphics() then return end
    local read = renderPixels({ useCanvas = true, opacity = 0.5, onDraw = fillWhite })
    assertPixel(read, 200, 150, 0.5, 0.5, 0.5)
end

T["canvas (pixels): useCanvas respeita a escala global"] = function()
    if not hasRealGraphics() then return end
    local read = renderPixels({ x = 20, y = 20, w = 100, h = 50, useCanvas = true, onDraw = fillWhite }, 2)
    assertPixel(read, 45, 45, 1, 1, 1)
    assertPixel(read, 235, 135, 1, 1, 1)
    assertPixel(read, 245, 135, 0, 0, 0)
end

return T

