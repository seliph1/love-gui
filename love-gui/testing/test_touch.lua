---@diagnostic disable
-- Tests for Touch, Multi-touch, Pinch-to-zoom and Inertial Scroll with Overscroll Bounce.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}
local newCtx = H.newCtx

local function near(a, b, tol)
    tol = tol or 1e-4
    A.truthy(math.abs(a - b) <= tol, ("%s != %s (tol %s)"):format(a, b, tol))
end

T["touch: rastreamento de toques múltiplos e eventos básicos"] = function()
    local ctx = newCtx()
    local log = {}
    local b1 = GUI.Button.new({ x = 10, y = 10, w = 80, h = 40, text = "B1" })
    local b2 = GUI.Button.new({ x = 100, y = 10, w = 80, h = 40, text = "B2" })
    b1:on("touchpressed", function(ev) log[#log + 1] = "b1:" .. ev.id end)
    b2:on("touchpressed", function(ev) log[#log + 1] = "b2:" .. ev.id end)
    ctx:add(b1); ctx:add(b2)
    ctx:update(0)

    -- Touch on B1 with finger 1
    ctx:touchpressed("finger1", 20, 20, 0, 0, 1)
    A.eq(ctx.touch.count, 1)

    -- Touch on B2 with finger 2
    ctx:touchpressed("finger2", 120, 20, 0, 0, 1)
    A.eq(ctx.touch.count, 2)
    A.eq(table.concat(log, ","), "b1:finger1,b2:finger2")

    ctx:touchreleased("finger1", 20, 20, 0, 0, 1)
    A.eq(ctx.touch.count, 1)
    ctx:touchreleased("finger2", 120, 20, 0, 0, 1)
    A.eq(ctx.touch.count, 0)
end

T["touch: dois toques geram evento de pinch com fator de escala"] = function()
    local ctx = newCtx()
    local pinchData = nil
    local p = GUI.Container.new({ x = 0, y = 0, w = 300, h = 300 })
    p:on("pinch", function(ev) pinchData = ev end)
    ctx:add(p)
    ctx:update(0)

    -- Touch finger 1 at (100, 150) and finger 2 at (200, 150) -> dist = 100
    ctx:touchpressed(1, 100, 150, 0, 0)
    ctx:touchpressed(2, 200, 150, 0, 0)

    -- Move fingers apart: finger 1 at (80, 150), finger 2 at (220, 150) -> dist = 140
    ctx:touchmoved(1, 80, 150, -20, 0)
    ctx:touchmoved(2, 220, 150, 20, 0)

    A.truthy(pinchData, "evento pinch disparado")
    A.truthy(pinchData.scale > 1, "scale reflete ampliação")
    near(pinchData.factor, 1.4, 0.05)

    ctx:touchreleased(1, 80, 150, 0, 0)
    ctx:touchreleased(2, 220, 150, 0, 0)
end

T["touch: pinch-to-zoom no GraphEditor altera o zoom e o pan"] = function()
    local ctx = newCtx()
    local ge = GUI.GraphEditor.new({ x = 0, y = 0, w = 400, h = 300 })
    ctx:add(ge)
    ctx:update(0)

    local initialZoom = ge.zoom

    -- Simulate two touches pinching outward on the GraphEditor
    ctx:touchpressed(1, 150, 150, 0, 0)
    ctx:touchpressed(2, 250, 150, 0, 0)

    ctx:touchmoved(1, 100, 150, -50, 0)
    ctx:touchmoved(2, 300, 150, 50, 0)

    A.truthy(ge.zoom > initialZoom, "zoom do GraphEditor aumentou com pinch")

    ctx:touchreleased(1, 100, 150, 0, 0)
    ctx:touchreleased(2, 300, 150, 0, 0)
end

T["touch: Image com zoomable suporta pinch-to-zoom, pan e duplo-toque"] = function()
    local ctx = newCtx()
    local img = GUI.ImageViewer.new({ x = 0, y = 0, w = 200, h = 200 })
    ctx:add(img)
    ctx:update(0)

    A.eq(img.zoom, 1)

    -- Pinch zoom
    ctx:touchpressed(1, 80, 100, 0, 0)
    ctx:touchpressed(2, 120, 100, 0, 0)
    ctx:touchmoved(1, 60, 100, -20, 0)
    ctx:touchmoved(2, 140, 100, 20, 0)

    A.truthy(img.zoom > 1.5, "zoom da imagem aumentou com pinch")

    ctx:touchreleased(1, 60, 100, 0, 0)
    ctx:touchreleased(2, 140, 100, 0, 0)

    -- Reset zoom
    img:resetZoom()
    A.eq(img.zoom, 1)

    -- Double-click / double-tap toggles zoom
    ctx:mousepressed(100, 100, 1, true, 2)
    A.truthy(img.zoom >= 2.0, "duplo-toque ativa zoom de 2x")

    ctx:mousepressed(100, 100, 1, true, 2)
    A.eq(img.zoom, 1, "segundo duplo-toque reseta zoom")
end

T["touch: rolagem com o dedo no Container atualiza o scroll"] = function()
    local ctx = newCtx()
    local c = GUI.Container.new({ x = 0, y = 0, w = 200, h = 200, overflow = "auto" })
    local inner = GUI.Button.new({ x = 0, y = 0, w = 200, h = 600 })
    c:add(inner)
    ctx:add(c)
    ctx:update(0)

    A.eq(c.scrollY or 0, 0)

    -- Touch down at (100, 150)
    ctx:touchpressed(1, 100, 150, 0, 0)

    -- Drag finger up to (100, 50) -> delta = -100px -> scroll down by 100px
    ctx:touchmoved(1, 100, 50, 0, -100)

    A.truthy((c.scrollY or 0) > 0, "Container rolou com o arrasto do dedo")
    near(c.scrollY or 0, 100, 2)

    ctx:touchreleased(1, 100, 50, 0, 0)
end

T["touch: overscroll bounce com resistência e retorno elástico"] = function()
    local ctx = newCtx()
    local c = GUI.Container.new({ x = 0, y = 0, w = 200, h = 200, overflow = "auto" })
    local inner = GUI.Button.new({ x = 0, y = 0, w = 200, h = 600 })
    c:add(inner)
    ctx:add(c)
    ctx:update(0)

    A.eq(c.scrollY or 0, 0)

    -- Touch down and drag down beyond the top limit (overscroll)
    ctx:touchpressed(1, 100, 50, 0, 0)
    -- Finger moves down by 80px (dragging down at top edge)
    ctx:touchmoved(1, 100, 130, 0, 80)

    -- Resistance was applied: scrollY is negative (overscroll)
    A.truthy((c.scrollY or 0) < 0, "overscroll negativo permitido com resistência elástica")
    near(c.scrollY or 0, -80 * 0.35, 2)

    -- Release touch: initiates spring bounce-back
    ctx:touchreleased(1, 100, 130, 0, 0)

    -- Over subsequent frames, spring pulls scrollY back to 0
    for _ = 1, 40 do
        ctx:update(0.016)
    end

    near(c.scrollY or 0, 0, 0.5, "mola elástica recuperou a rolagem de volta ao limite 0")
end

T["touch: rolagem horizontal com o dedo e overscroll bounce horizontal"] = function()
    local ctx = newCtx()
    local c = GUI.Container.new({ x = 0, y = 0, w = 100, h = 100, overflow = "auto" })
    local inner = GUI.Button.new({ x = 0, y = 0, w = 500, h = 100 })
    c:add(inner)
    ctx:add(c)
    ctx:update(0)

    A.eq(c.scrollX or 0, 0)

    -- Drag finger left -> scrolls right
    ctx:touchpressed(1, 80, 50, 0, 0)
    ctx:touchmoved(1, 20, 50, -60, 0)
    A.truthy((c.scrollX or 0) > 0, "Container rolou horizontalmente com o dedo")
    near(c.scrollX or 0, 60, 2)
    ctx:touchreleased(1, 20, 50, 0, 0)

    -- Drag finger right at left edge -> horizontal overscroll
    ctx:touchpressed(1, 20, 50, 0, 0)
    ctx:touchmoved(1, 100, 50, 80, 0)
    ctx:touchreleased(1, 100, 50, 0, 0)

    for _ = 1, 40 do
        ctx:update(0.016)
    end
    near(c.scrollX or 0, 0, 0.5, "mola horizontal recuperou scrollX de volta ao limite 0")
end

T["touch: Container com overscrollBounce = false restringe rigidamente ao intervalo"] = function()
    local ctx = newCtx()
    local c = GUI.Container.new({ x = 0, y = 0, w = 200, h = 200, overflow = "auto" })
    c.overscrollBounce = false
    local inner = GUI.Button.new({ x = 0, y = 0, w = 200, h = 600 })
    c:add(inner)
    ctx:add(c)
    ctx:update(0)

    ctx:touchpressed(1, 100, 50, 0, 0)
    ctx:touchmoved(1, 100, 150, 0, 100) -- drag down past top
    A.eq(c.scrollY or 0, 0, "sem bounce, scrollY fica rigidamente clamped em 0")
    ctx:touchreleased(1, 100, 150, 0, 0)
end

return T
