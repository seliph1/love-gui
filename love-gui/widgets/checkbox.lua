-- Checkbox: caixa marcável com texto. Props: text, checked. Evento "change".
local prefix = (...):match("^(.*)%.[^.]+$")
local Checkable = require(prefix .. ".checkable")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Caixa marcável com texto. Evento `"change"` (`ev.value`).
---@class GUI.Checkbox : GUI.Checkable
---@field new fun(props?: GUI.CheckableProps): GUI.Checkbox
local Checkbox = Checkable:extend()
Checkbox.styleName = "checkbox"

function Checkbox:drawIndicator(r, x, y, size)
    -- `indicatorPaint` (opcional, do tema): desenha a caixa e a marca inteiras
    if Style.paint(self, r, "indicatorPaint", x, y, size, size) then return end
    Style.drawBackground(self, r, x, y, size, size)
    -- a marca é a skin `markSkin` por cima; sem ela, com skin de caixa ela faz parte da imagem
    -- do estado `checked` e sem skin é um quadrado `mark`
    if not self.checked then return end
    if Style.drawIcon(self, r, "markSkin", x, y, size, size) then return end
    if not Style.skin(self) then
        local m = math.max(2, math.floor(size / 4))
        r:rect(x + m, y + m, size - 2 * m, size - 2 * m, self:getStyle("mark"))
    end
end

return Checkbox
