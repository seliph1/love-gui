-- Checkbox: caixa marcável com texto. Props: text, checked. Evento "change".
local prefix = (...):match("^(.*)%.[^.]+$")
local Checkable = require(prefix .. ".checkable")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local Checkbox = Checkable:extend()
Checkbox.styleName = "checkbox"

function Checkbox:drawIndicator(r, x, y, size)
    Style.drawBackground(self, r, x, y, size, size)
    -- com skin, a marca faz parte da imagem do estado `checked`
    if self.checked and not Style.skin(self) then
        local m = math.max(2, math.floor(size / 4))
        r:rect(x + m, y + m, size - 2 * m, size - 2 * m, self:getStyle("mark"))
    end
end

return Checkbox
