---@diagnostic disable
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}

local function mockImage(w, h)
    return {
        getWidth = function() return w or 32 end,
        getHeight = function() return h or 32 end,
        getDimensions = function() return w or 32, h or 32 end,
        setFilter = function() end,
    }
end

local function mockQuad(x, y, w, h)
    return {
        getViewport = function() return x or 0, y or 0, w or 16, h or 16 end,
    }
end

T["imagebutton: criação e medidas básicas"] = function()
    local ctx = H.newCtx()
    local img = mockImage(32, 32)
    local btn = ctx:add(GUI.ImageButton.new({
        x = 10, y = 10,
        image = img,
        padding = 4,
    }))
    ctx:update(0)
    A.eq(btn.w, 32 + 8)
    A.eq(btn.h, 32 + 8)
    A.falsy(btn.toggle)
    A.falsy(btn.checked)
end

T["imagebutton: clique dispara evento action"] = function()
    local ctx = H.newCtx()
    local img = mockImage(24, 24)
    local btn = ctx:add(GUI.ImageButton.new({
        x = 0, y = 0, w = 40, h = 40,
        image = img,
    }))
    ctx:update(0)

    local actions = 0
    btn:on("action", function(ev)
        actions = actions + 1
        A.falsy(ev.checked)
    end)

    H.click(ctx, 20, 20)
    A.eq(actions, 1)
end

T["imagebutton: teclado Enter e Espaço disparam action"] = function()
    local ctx = H.newCtx()
    local btn = ctx:add(GUI.ImageButton.new({
        x = 0, y = 0, w = 40, h = 40,
        image = mockImage(20, 20),
    }))
    ctx:update(0)
    btn:focus()

    local actions = 0
    btn:on("action", function() actions = actions + 1 end)

    ctx:keypressed("return")
    ctx:keyreleased("return")
    A.eq(actions, 1)

    ctx:keypressed("space")
    ctx:keyreleased("space")
    A.eq(actions, 2)
end

T["imagebutton: modo toggle alterna checked e emite change e action"] = function()
    local ctx = H.newCtx()
    local btn = ctx:add(GUI.ImageButton.new({
        x = 0, y = 0, w = 40, h = 40,
        image = mockImage(24, 24),
        toggle = true,
    }))
    ctx:update(0)

    local changeVal, actionChecked
    btn:on("change", function(ev) changeVal = ev.value end)
    btn:on("action", function(ev) actionChecked = ev.checked end)

    H.click(ctx, 20, 20)
    A.truthy(btn.checked)
    A.truthy(changeVal)
    A.truthy(actionChecked)

    H.click(ctx, 20, 20)
    A.falsy(btn.checked)
    A.falsy(changeVal)
    A.falsy(actionChecked)
end

T["imagebutton: desativado não responde a cliques"] = function()
    local ctx = H.newCtx()
    local btn = ctx:add(GUI.ImageButton.new({
        x = 0, y = 0, w = 40, h = 40,
        image = mockImage(20, 20),
        enabled = false,
    }))
    ctx:update(0)

    local actions = 0
    btn:on("action", function() actions = actions + 1 end)

    H.click(ctx, 20, 20)
    A.eq(actions, 0)
    A.eq(btn:getActiveState(), "disabled")
end

T["imagebutton: resolução de quad e imagens por estado"] = function()
    local ctx = H.newCtx()
    local normalQuad = mockQuad(0, 0, 16, 16)
    local hoverQuad = mockQuad(16, 0, 16, 16)
    local img = mockImage(64, 64)

    local btn = ctx:add(GUI.ImageButton.new({
        x = 0, y = 0, w = 32, h = 32,
        image = img,
        quad = normalQuad,
        quads = { hover = hoverQuad },
        tints = { hover = { 1, 0, 0, 1 } },
    }))
    ctx:update(0)

    local curImg, curQuad, curTint = btn:resolveVisuals()
    A.eq(curImg, img)
    A.eq(curQuad, normalQuad)

    -- Simula hover
    ctx:mousemoved(16, 16, 0, 0)
    curImg, curQuad, curTint = btn:resolveVisuals()
    A.eq(curQuad, hoverQuad)
    A.eq(curTint[1], 1)
    A.eq(curTint[2], 0)
end

T["imagebutton: medida com texto e imagem combinados"] = function()
    local ctx = H.newCtx()
    local btn = ctx:add(GUI.ImageButton.new({
        image = mockImage(20, 20),
        text = "Play",
        textPosition = "right",
        padding = 4,
        iconGap = 6,
    }))
    ctx:update(0)
    local mw, mh = btn:measureSelf()
    -- mock font: 4 letras * 10 = 40px largura, 10px altura
    -- largura = 20 (img) + 6 (gap) + 40 (txt) + 8 (padding) = 74
    A.eq(mw, 20 + 6 + 40 + 8)
    A.eq(mh, 20 + 8)
end

T["imagebutton: desenho no renderer"] = function()
    local ctx, g = H.newCtx()
    local btn = ctx:add(GUI.ImageButton.new({
        x = 0, y = 0, w = 40, h = 40,
        image = mockImage(20, 20),
        text = "Ok",
    }))
    ctx:draw()
    A.truthy(#g.calls > 0)
end

return T

