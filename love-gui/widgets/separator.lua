-- Separator: linha fina horizontal (padrão) ou vertical. Props: vertical, thickness.
-- Sem tamanho pedido, ocupa `thickness` no eixo curto e estica no outro via layout.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Style = require(prefix:gsub("%.widgets$", "") .. ".render.style")

---Propriedades de `GUI.Separator.new`.
---@class GUI.SeparatorProps : GUI.ElementProps
---@field vertical? boolean
---@field thickness? number          # padrão 1

---Linha fina horizontal (padrão) ou vertical.
---@class GUI.Separator : GUI.Widget
---@field new fun(props?: GUI.SeparatorProps): GUI.Separator
---@field vertical boolean|nil
---@field thickness number
local Separator = Widget:extend()
Separator.styleName = "separator"

function Separator:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    el.thickness = el.thickness or 1
    if el.vertical then
        if el.w == 0 then el:setSize(el.thickness, el.h) end
    elseif el.h == 0 then
        el:setSize(el.w, el.thickness)
    end
    return el
end

function Separator:drawSelf(r, x, y)
    if Style.paint(self, r, "paint", x, y, self.w, self.h) then return end -- painter do tema
    local color = self:getStyle("fg")
    if self.vertical then
        r:rect(x + (self.w - self.thickness) / 2, y, self.thickness, self.h, color)
    else
        r:rect(x, y + (self.h - self.thickness) / 2, self.w, self.thickness, color)
    end
end

return Separator
