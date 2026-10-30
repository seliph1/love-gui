-- Backdrop: véu que fica logo abaixo de uma janela modal. Cobre toda a área do gerenciador, então
-- as janelas de trás deixam de receber hover/cliques/roda. Clicar nele não altera o foco e
-- dispara "outsideclick" na janela modal (ex.: para fechá-la). Props: color ({r,g,b,a}).
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")

local Backdrop = Widget:extend()
Backdrop.isBackdrop = true

function Backdrop:create(props)
    local el = Widget.create(self, props)
    el.color = el.color or { 0, 0, 0, 0.45 }
    return el
end

function Backdrop:drawSelf(r, x, y)
    r:rect(x, y, self.w, self.h, self.color)
end

function Backdrop:handleEvent(ev)
    if ev.type == "mousedown" then
        ev:preventDefault() -- não tira o foco de dentro da janela modal
        local win = self.window
        if win and not win._destroyed then win:emit("outsideclick", { x = ev.x, y = ev.y }) end
    end
end

-- Acompanha o tamanho do gerenciador (chamado por ele, como nas janelas maximizadas).
function Backdrop:_fitToManager()
    local p = self.parent
    if p then self:setSize(p.w, p.h) end
end

return Backdrop
