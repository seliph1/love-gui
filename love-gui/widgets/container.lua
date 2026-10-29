-- Container: caixa com fundo opcional que agrupa filhos (use setLayout para organizá-los).
-- Props: clipChildren (padrão true), transparent (sem fundo/borda).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local Container = Widget:extend()
Container.styleName = "panel"

function Container:create(props)
    local el = Widget.create(self, props)
    if props == nil or props.clipChildren == nil then el.clipChildren = true end
    return el
end

function Container:drawSelf(r, x, y)
    if not self.transparent then Style.drawBackground(self, r, x, y) end
end

return Container
