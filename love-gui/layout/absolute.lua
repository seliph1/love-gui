-- Layout absoluto: cada filho mantém a posição (x, y) que tem.
-- Só mexe no tamanho de quem declara `layoutProps` (width/height number|"auto", min/max).
local prefix = (...):match("^(.*)%.[^.]+$")
local Layout = require(prefix .. ".base")

---Cada filho mantém a posição (x, y) que tem.
---@class GUI.Absolute : GUI.Layout
---@field new fun(opts?: table): GUI.Absolute
local Absolute = Layout:extend()

---@param container GUI.Element
function Absolute:apply(container)
    for _, el in ipairs(Layout.items(container)) do
        if el.layoutProps then
            local w, h = el:getPreferredSize()
            el:_setBounds(el.x, el.y, w, h)
        end
    end
end

--- Caixa que envolve todos os filhos visíveis (a partir da origem do container).
---@param container GUI.Element
---@return number w
---@return number h
function Absolute:measure(container)
    local w, h = 0, 0
    for _, el in ipairs(Layout.items(container)) do
        local pw, ph = el:getPreferredSize()
        w = math.max(w, el.x + pw)
        h = math.max(h, el.y + ph)
    end
    return w, h
end

return Absolute
