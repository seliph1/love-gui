local GUI = require("love-gui.gui")

local gui

local Box = GUI.Element:extend()

function Box:drawSelf()
    local x, y = self:getGlobalPosition()
    love.graphics.setColor(self.color)
    love.graphics.rectangle("fill", x, y, self.w, self.h)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(self.name or "", x + 6, y + 6)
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
    local outer = Box:create({ name = "pai", x = 60, y = 60, w = 300, h = 200, color = { 0.2, 0.3, 0.5 } })
    outer:add(Box:create({ name = "filho", x = 30, y = 50, w = 120, h = 80, color = { 0.5, 0.3, 0.2 } }))
    gui:add(outer)
end

function love.update(dt) if gui then gui:update(dt) end end
function love.draw() if gui then gui:draw() end end
function love.resize(w, h) if gui then gui:resize(w, h) end end
