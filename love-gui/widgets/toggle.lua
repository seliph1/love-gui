-- Toggle: interruptor liga/desliga com texto opcional. Props: text, checked. Evento "change".
local prefix = (...):match("^(.*)%.[^.]+$")
local Checkable = require(prefix .. ".checkable")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local Toggle = Checkable:extend()
Toggle.styleName = "toggle"

-- O trilho tem o dobro da altura do indicador.
function Toggle:indicatorWidth()
    return self:indicatorSize() * 2
end

function Toggle:drawIndicator(r, x, y, size)
    -- com skin, trilho e botão fazem parte da imagem (estados normal/checked/disabled)
    if Style.drawSkin(self, r, "skin", x, y, size * 2, size) then return end
    local half = size / 2
    r:rect(x, y, size * 2, size, self:getStyle("bg"), half)
    local bw = self:getStyle("borderWidth", 0)
    if bw > 0 then r:border(x, y, size * 2, size, self:getStyle("borderColor"), bw, half) end
    local m = 2
    local kx = self.checked and (x + size * 2 - size + m) or (x + m)
    r:rect(kx, y + m, size - 2 * m, size - 2 * m, self:getStyle("knob"), half - m)
end

return Toggle
