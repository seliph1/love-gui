-- Âncoras: `child.layoutProps.anchors = { left, top, right, bottom }` fixa a distância (px)
-- do filho às bordas do container. Com duas âncoras opostas (left+right / top+bottom) o filho
-- estica; com uma só, mantém o tamanho preferido; sem âncora no eixo, a posição não muda.
local prefix = (...):match("^(.*)%.[^.]+$")
local Layout = require(prefix .. ".base")
local Absolute = require(prefix .. ".absolute")
local C = require(prefix .. ".constraints")

---Fixa a distância dos filhos às bordas do container (`layoutProps.anchors`).
---@class GUI.Anchors : GUI.Absolute
---@field new fun(opts?: table): GUI.Anchors
local Anchors = Absolute:extend()

-- Resolve um eixo: devolve posição e tamanho.
local function axis(start, stop, size, pos, length)
    if start and stop then return start, length - start - stop end
    if stop then return length - stop - size, size end
    if start then return start, size end
    return pos, size
end

---@param container GUI.Element
function Anchors:apply(container)
    local pl, pt, pr, pb = Layout.boxInsets(container, self.padding)
    local cw, ch = container.w - pl - pr, container.h - pt - pb
    for _, el in ipairs(Layout.items(container)) do
        local a = el.layoutProps and el.layoutProps.anchors
        local pw, ph = el:getPreferredSize()
        if a then
            -- a margem do filho afasta o elemento de cada âncora declarada
            local ml, mt, mr, mb = Layout.margins(el, el.layoutProps)
            local al, at = a.left and a.left + ml, a.top and a.top + mt
            local ar, ab = a.right and a.right + mr, a.bottom and a.bottom + mb
            local x, w = axis(al, ar, pw, el.x - pl, cw)
            local y, h = axis(at, ab, ph, el.y - pt, ch)
            w, h = C.width(el, math.max(w, 0)), C.height(el, math.max(h, 0))
            if ar and not al then x = cw - ar - w end
            if ab and not at then y = ch - ab - h end
            Layout.place(el, pl + x, pt + y, w, h)
        elseif el.layoutProps then
            el:_setBounds(el.x, el.y, pw, ph)
        end
    end
end

return Anchors
