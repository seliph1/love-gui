---@diagnostic disable
-- Fase 13: modo de depuração (render/debug.lua).
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")
local Debug = require("love-gui.render.debug")

local T = {}

local function scene()
    local ctx, g = H.newCtx({ width = 400, height = 300 })
    local panel = ctx:add(GUI.Container.new({ name = "painel", x = 50, y = 40, w = 100, h = 80, clipChildren = true }))
    local btn = panel:add(GUI.Button.new({ x = 10, y = 10, w = 60, h = 20, text = "ok" }))
    ctx:update(0)
    return ctx, g, panel, btn
end

-- Renderer falso que só registra as bordas e o recorte do overlay.
local function recorder()
    local r = { borders = {}, clips = {} }
    function r:border(x, y, w, h) self.borders[#self.borders + 1] = { x, y, w, h, clip = self.clips[#self.clips] } end
    function r:rect() end
    function r:print() end
    function r:getFont() return { getHeight = function() return 12 end, getWidth = function() return 10 end } end
    function r:pushClip(x, y, w, h) self.clips[#self.clips + 1] = { x, y, w, h }; return w > 0 and h > 0 end
    function r:popClip() self.clips[#self.clips] = nil end
    return r
end

T["debug: contornos acompanham a rolagem e o recorte do container"] = function()
    local ctx = H.newCtx({ width = 400, height = 300 })
    local view = ctx:add(GUI.Container.new({ x = 20, y = 10, w = 100, h = 100, overflow = "auto" }))
    local item = view:add(GUI.Container.new({ name = "item", x = 5, y = 150, w = 50, h = 30 }))
    ctx:update(0)
    view:scrollTo(nil, 50)
    local r = recorder()
    Debug.draw(ctx, r, Debug.options({ info = false, clip = false }))
    local found
    for _, b in ipairs(r.borders) do
        if b[3] == 50 and b[4] == 30 then found = b end
    end
    A.truthy(found, "contorno do item desenhado")
    A.eq(found[1], 20 + 5); A.eq(found[2], 10 + 150 - 50, "y desconta a rolagem")
    A.eq(found.clip[1], 20); A.eq(found.clip[2], 10); A.eq(found.clip[3], 100)
    local gx, gy = item:getGlobalPosition()
    A.eq(found[1], gx); A.eq(found[2], gy, "mesmo lugar que o getGlobalPosition")
    A.eq(#r.clips, 0, "pilha de recorte equilibrada")
end

T["debug: desligado por padrão e sem custo no desenho"] = function()
    local ctx, g = scene()
    A.falsy(ctx:isDebug())
    ctx:draw()
    local plain = #g.calls
    ctx:setDebug(true)
    A.truthy(ctx:isDebug())
    g.calls = {}
    ctx:draw()
    A.truthy(#g.calls > plain, "o overlay adiciona chamadas de desenho")
    ctx:setDebug(false)
    A.falsy(ctx:isDebug())
    g.calls = {}
    ctx:draw()
    A.eq(#g.calls, plain)
end

T["debug: desenhar o overlay não vaza estado gráfico nem altera a árvore"] = function()
    local ctx, g, panel, btn = scene()
    ctx:setDebug(true)
    H.click(ctx, 70, 60)
    local before = Debug.dump(ctx)
    ctx:draw()
    A.eq(g.scissor, nil)
    A.eq(g.lineWidth, 1)
    A.eq(Debug.dump(ctx), before)
    A.eq(btn.parent, panel)
end

T["debug: contornos usam coordenadas globais dos elementos"] = function()
    local ctx, g = scene()
    ctx:setDebug({ info = false, clip = false })
    g.calls = {}
    ctx:draw()
    local found = false
    for _, c in ipairs(g.calls) do
        -- border -> rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1): botão em (60, 50) 60x20.
        if c[1] == "rectangle" and c[2] == "line" and c[3] == 60.5 and c[4] == 50.5 and c[5] == 59 and c[6] == 19 then
            found = true
        end
    end
    A.truthy(found, "contorno do botão em coordenadas globais")
end

T["debug: clip efetivo é a interseção dos ancestrais com clipChildren"] = function()
    local ctx, _, panel, btn = scene()
    local x, y, w, h = Debug.effectiveClip(btn)
    A.eq(x, 50); A.eq(y, 40); A.eq(w, 100); A.eq(h, 80)
    A.eq(Debug.effectiveClip(panel), nil, "o próprio elemento não conta")

    local inner = panel:add(GUI.Container.new({ x = 60, y = 50, w = 100, h = 100, clipChildren = true }))
    local deep = inner:add(GUI.Button.new({ w = 10, h = 10 }))
    local dx, dy, dw, dh = Debug.effectiveClip(deep)
    A.eq(dx, 110); A.eq(dy, 90) -- início do interno
    A.eq(dw, 40); A.eq(dh, 30) -- limitado pelo painel (até x=150, y=120)
    ctx:update(0)
end

T["debug: describe e path identificam o elemento"] = function()
    local _, _, panel, btn = scene()
    local d = Debug.describe(btn)
    A.truthy(d:find("button", 1, true), d)
    A.truthy(d:find("local=(10,10)", 1, true), d)
    A.truthy(d:find("global=(60,50)", 1, true), d)
    A.truthy(d:find("tam=60x20", 1, true), d)
    btn:setEnabled(false)
    A.truthy(Debug.describe(btn):find("desativado", 1, true))
    A.truthy(Debug.describe(panel):find("clip", 1, true))
    local path = Debug.path(btn)
    A.truthy(path:find("painel", 1, true) and path:find("button", 1, true), path)
end

T["debug: dump marca elemento sob o cursor, foco e captura"] = function()
    local ctx, _, panel, btn = scene()
    H.click(ctx, 70, 60) -- sobre o botão
    local dump = Debug.dump(ctx)
    local focusLine, hoverLine
    for line in dump:gmatch("[^\n]+") do
        if line:find("button", 1, true) then focusLine = line end
    end
    A.eq(focusLine:sub(1, 1), "*", "botão focado: " .. tostring(focusLine))
    btn:blur()
    ctx:update(0)
    for line in Debug.dump(ctx):gmatch("[^\n]+") do
        if line:find("button", 1, true) then hoverLine = line end
    end
    A.eq(hoverLine:sub(1, 1), ">")
    panel:captureMouse()
    for line in Debug.dump(ctx):gmatch("[^\n]+") do
        if line:find("painel", 1, true) then A.eq(line:sub(1, 1), "#") end
    end
end

T["debug: painel de informações cita o elemento sob o cursor"] = function()
    local ctx, g = scene()
    ctx:setDebug({ bounds = false, clip = false })
    ctx:mousemoved(70, 60, 0, 0)
    ctx:update(0)
    g.calls = {}
    ctx:draw()
    local text = {}
    for _, c in ipairs(g.calls) do if c[1] == "print" then text[#text + 1] = c[2] end end
    local all = table.concat(text, "\n")
    A.truthy(all:find("sob o cursor", 1, true), all)
    A.truthy(all:find("button", 1, true), all)
    A.truthy(all:find("clip:", 1, true), all)
end

T["debug: sobrevive a elementos destruídos e árvore vazia"] = function()
    local ctx, _, panel = scene()
    ctx:setDebug(true)
    ctx:mousemoved(70, 60, 0, 0)
    ctx:update(0)
    panel:destroy()
    ctx:draw()
    ctx:update(0)
    ctx:draw()
    A.truthy(Debug.dump(ctx):find("element", 1, true))
end

-- Com o love.graphics real: o contorno do foco aparece em verde e o estado do app é restaurado.
T["debug: overlay real desenha o contorno do foco e restaura o estado"] = function()
    local lg = love.graphics
    local canvas = lg.newCanvas(200, 200)
    local gui = GUI.new({ width = 200, height = 200 })
    local btn = gui:add(GUI.Button.new({ x = 20, y = 20, w = 60, h = 30, text = "ok" }))
    btn:focus()
    gui:setDebug({ info = false })

    lg.setCanvas(canvas)
    lg.clear(0, 0, 0, 0)
    lg.setColor(0.2, 0.4, 0.6, 0.8)
    gui:update(0)
    gui:draw()
    local r, _, _, a = lg.getColor()
    local scissor = lg.getScissor()
    lg.setCanvas()
    local img = lg.readbackTexture(canvas)

    local pr, pg, pb = img:getPixel(20, 35) -- borda esquerda (2 px de largura)
    A.truthy(pg > 0.8 and pr < 0.5 and pb < 0.5, ("pixel do contorno de foco: %g,%g,%g"):format(pr, pg, pb))
    A.truthy(math.abs(r - 0.2) < 0.01 and math.abs(a - 0.8) < 0.01, "cor do aplicativo restaurada")
    A.eq(scissor, nil)
end

return T
