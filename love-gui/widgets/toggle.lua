-- Toggle: interruptor liga/desliga com texto opcional. Props: text, checked. Evento "change".
local prefix = (...):match("^(.*)%.[^.]+$")
local Checkable = require(prefix .. ".checkable")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Interruptor liga/desliga. Evento `"change"` (`ev.value`).
---@class GUI.Toggle : GUI.Checkable
---@field new fun(props?: GUI.CheckableProps): GUI.Toggle
local Toggle = Checkable:extend()
Toggle.styleName = "toggle"

--- O trilho tem o dobro da altura do indicador.
--- Com skin, a largura mantém a proporção da imagem (escala uniforme: sem bordas desiguais).
---@return number
function Toggle:indicatorWidth()
    local size = self:indicatorSize()
    local patch = Style.skin(self)
    if patch then return math.floor(size * patch.sourceWidth / patch.sourceHeight + 0.5) end
    return size * 2
end

function Toggle:drawIndicator(r, x, y, size)
    -- `indicatorPaint` (opcional, do tema): desenha o trilho e o botão inteiros
    if Style.paint(self, r, "indicatorPaint", x, y, self:indicatorWidth(), size) then return end
    -- com skin, trilho e botão fazem parte da imagem (estados normal/checked/disabled)
    if Style.drawSkin(self, r, "skin", x, y, self:indicatorWidth(), size) then return end
    local half = size / 2
    r:rect(x, y, size * 2, size, self:getStyle("bg"), half)
    local bw = self:getStyle("borderWidth", 0)
    if bw > 0 then r:border(x, y, size * 2, size, self:getStyle("borderColor"), bw, half) end
    local m = 2
    local kx = self.checked and (x + size * 2 - size + m) or (x + m)
    r:rect(kx, y + m, size - 2 * m, size - 2 * m, self:getStyle("knob"), half - m)
end

return Toggle
