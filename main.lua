local GUI = require("love-gui.gui")

local gui

-- Caixa de demonstração: muda de cor com hover/pressionado/foco e conta cliques.
local Box = GUI.Element:extend()

function Box:drawSelf(r, x, y)
    local c = self.color
    local k = self.pressed and 0.6 or (self.hover and 1.25 or 1)
    r:rect(x, y, self.w, self.h, { c[1] * k, c[2] * k, c[3] * k }, 4)
    if self:isFocused() then r:border(x, y, self.w, self.h, { 1, 1, 0 }, 2, 4) end
    -- texto numa linha, centralizado na vertical; o scissor do pai o corta se vazar
    r:printIn(self.label or self.name or "", x + 6, y, self.w - 12, self.h, "left", { 1, 1, 1 })
end

local function box(name, x, y, w, h, color)
    local b = Box:create({ name = name, x = x, y = y, w = w, h = h, color = color })
    b:on("mouseenter", function() b.hover = true end)
    b:on("mouseleave", function() b.hover = false; end)
    b:on("mousedown", function() b.pressed = true end)
    b:on("mouseup", function() b.pressed = false end)
    return b
end

function love.load(args)
    -- `love . --test` executa a suíte de testes e encerra.
    for _, a in ipairs(args or {}) do
        if a == "--test" then
            local ok = require("love-gui.testing.test_runner").run(require("love-gui.tests"))
            love.event.quit(ok and 0 or 1)
            return
        end
    end

    gui = GUI.new()

    -- Arraste com captura do mouse: continua funcionando fora dos limites.
    local drag = box("arraste-me", 60, 60, 160, 70, { 0.2, 0.3, 0.5 })
    drag:on("mousedown", function(ev)
        drag:captureMouse()
        drag.grabX, drag.grabY = ev.lx, ev.ly
        drag:bringToFront()
    end)
    drag:on("mousemove", function(ev)
        if drag.pressed then
            drag:setPosition(ev.x - drag.grabX, ev.y - drag.grabY)
        end
    end)
    drag:on("mouseup", function() drag:releaseMouse() end)
    gui:add(drag)

    -- Cliques e propagação: o clique no filho também chega ao pai.
    local parent = box("pai (clique)", 300, 60, 220, 140, { 0.3, 0.2, 0.5 })
    local child = box("filho", 20, 50, 100, 60, { 0.5, 0.3, 0.2 })
    local pc, cc = 0, 0
    parent:on("click", function() pc = pc + 1; parent.label = "pai cliques: " .. pc end)
    child:on("click", function() cc = cc + 1; child.label = "filho: " .. cc end)
    parent:add(child)
    gui:add(parent)

    -- Foco e teclado: clique para focar, digite para ver o texto.
    local field = box("campo", 60, 220, 300, 40, { 0.2, 0.4, 0.3 })
    field.focusable = true
    field.text = ""
    field:on("textinput", function(ev) field.text = field.text .. ev.text; field.label = field.text end)
    field:on("keydown", function(ev)
        if ev.key == "backspace" then
            field.text = field.text:sub(1, -2); field.label = field.text
        end
    end)
    gui:add(field)

    -- Clipping aninhado: o filho grande vaza do painel, mas é recortado por ele.
    local panel = box("painel (clipChildren)", 560, 60, 180, 140, { 0.25, 0.25, 0.3 })
    panel.clipChildren = true
    local big = box("filho maior que o painel", 100, 50, 200, 120, { 0.6, 0.2, 0.3 })
    panel:add(big)
    gui:add(panel)

    -- Elemento desativado: bloqueia cliques mas não reage.
    local off = box("desativado", 400, 220, 120, 40, { 0.4, 0.4, 0.4 })
    off.enabled = false
    gui:add(off)
end

function love.update(dt) if gui then gui:update(dt) end end
function love.draw() if gui then gui:draw() end end
function love.resize(w, h) if gui then gui:resize(w, h) end end

function love.mousemoved(...) if gui then gui:mousemoved(...) end end
function love.mousepressed(...) if gui then gui:mousepressed(...) end end
function love.mousereleased(...) if gui then gui:mousereleased(...) end end
function love.wheelmoved(...) if gui then gui:wheelmoved(...) end end
function love.keypressed(...) if gui then gui:keypressed(...) end end
function love.keyreleased(...) if gui then gui:keyreleased(...) end end
function love.textinput(...) if gui then gui:textinput(...) end end
