---@diagnostic disable
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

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

return T

