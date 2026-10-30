-- Flex básico (linha única, sem wrap), inspirado no CSS.
--
-- Opções do engine: direction "row"|"column", gap, padding, justify
-- ("start"|"center"|"end"|"between"|"around"), align ("start"|"center"|"end"|"stretch").
-- layoutProps dos filhos: grow, shrink (padrão 1), alignSelf, margin, width/height
-- (number|"auto"), minW/maxW/minH/maxH.
--
-- Tamanho base no eixo principal = tamanho preferido (el:getPreferredSize()). O espaço livre
-- é dividido por `grow`; se faltar espaço, encolhe por `shrink` * base, respeitando min/max.
-- No eixo cruzado, "stretch" (padrão) só vale se o filho não declara tamanho nesse eixo
-- em layoutProps (number ou "auto").
local prefix = (...):match("^(.*)%.[^.]+$")
local Layout = require(prefix .. ".base")
local C = require(prefix .. ".constraints")

---Opções do engine Flex.
---@class GUI.FlexOptions
---@field direction? "row"|"column"
---@field gap? number
---@field padding? GUI.Insets
---@field justify? "start"|"center"|"end"|"between"|"around"
---@field align? "start"|"center"|"end"|"stretch"

---Flex básico (linha única, sem wrap), inspirado no CSS.
---@class GUI.Flex : GUI.Layout, GUI.FlexOptions
---@field new fun(opts?: GUI.FlexOptions): GUI.Flex
local Flex = Layout:extend()
local EMPTY = Layout.EMPTY

-- Distribui `remaining` (>0 cresce, <0 encolhe) entre os itens, congelando os que
-- batem em min/max e redistribuindo a sobra.
-- `row and a or b` cairia em `b` quando `a` é nil; por isso um seletor explícito.
local function pick(cond, a, b)
    if cond then return a end
    return b
end

local function distribute(items, remaining, growing)
    local active = {}
    for _, it in ipairs(items) do
        it.weight = growing and it.grow or (it.shrink * it.basis)
        if it.weight > 0 then active[#active + 1] = it end
    end
    while #active > 0 and math.abs(remaining) > 1e-6 do
        local sum = 0
        for _, it in ipairs(active) do sum = sum + it.weight end
        if sum <= 0 then break end
        local used, nextActive = 0, {}
        for _, it in ipairs(active) do
            local want = it.size + remaining * it.weight / sum
            local got = C.clamp(want, it.min, it.max)
            used = used + (got - it.size)
            it.size = got
            if got == want then nextActive[#nextActive + 1] = it end
        end
        remaining = remaining - used
        if #nextActive == #active then break end -- ninguém travou: tudo distribuído
        active = nextActive
    end
end

---@param container GUI.Element
function Flex:apply(container)
    local els = Layout.items(container)
    local n = #els
    if n == 0 then return end

    local row = self.direction ~= "column"
    local pl, pt, pr, pb = Layout.boxInsets(container, self.padding)
    local gap = self.gap or 0
    local avail = row and (container.w - pl - pr) or (container.h - pt - pb)
    local crossAvail = row and (container.h - pt - pb) or (container.w - pl - pr)

    local items, used = {}, gap * (n - 1)
    for i, el in ipairs(els) do
        local lp = el.layoutProps or EMPTY
        local ml, mt, mr, mb = Layout.margins(el, lp)
        local pw, ph = el:getPreferredSize()
        local it = {
            el = el, lp = lp,
            basis = row and pw or ph,
            cross = row and ph or pw,
            grow = lp.grow or 0,
            shrink = lp.shrink or 1,
            min = math.max(pick(row, lp.minW, lp.minH) or 0, 0),
            max = pick(row, lp.maxW, lp.maxH),
            mStart = row and ml or mt, mEnd = row and mr or mb,
            cStart = row and mt or ml, cEnd = row and mb or mr,
        }
        it.size = it.basis
        items[i] = it
        used = used + it.basis + it.mStart + it.mEnd
    end

    local free = avail - used
    if free > 0 then distribute(items, free, true)
    elseif free < 0 then distribute(items, free, false) end

    -- Sobra após crescer (ou nenhuma, se houve overflow): alimenta o justify.
    local left = avail - gap * (n - 1)
    for _, it in ipairs(items) do left = left - it.size - it.mStart - it.mEnd end
    left = math.max(left, 0)

    local justify = self.justify or "start"
    local offset, step = 0, gap
    if justify == "center" then offset = left / 2
    elseif justify == "end" then offset = left
    elseif justify == "between" then if n > 1 then step = gap + left / (n - 1) end
    elseif justify == "around" then
        local s = left / n
        offset, step = s / 2, gap + s
    end

    local pos = (row and pl or pt) + offset
    for _, it in ipairs(items) do
        local lp = it.lp
        local align = lp.alignSelf or self.align or "stretch"
        local crossProp = pick(row, lp.height, lp.width)
        local cmin, cmax = pick(row, lp.minH, lp.minW), pick(row, lp.maxH, lp.maxW)
        local csize = it.cross
        if align == "stretch" and crossProp == nil then
            csize = crossAvail - it.cStart - it.cEnd
        end
        csize = math.max(C.clamp(csize, cmin, cmax), 0)

        local cpos = (row and pt or pl) + it.cStart
        if align == "center" then
            cpos = (row and pt or pl) + (crossAvail - csize - it.cStart - it.cEnd) / 2 + it.cStart
        elseif align == "end" then
            cpos = (row and pt or pl) + crossAvail - csize - it.cEnd
        end

        pos = pos + it.mStart
        if row then Layout.place(it.el, pos, cpos, it.size, csize)
        else Layout.place(it.el, cpos, pos, csize, it.size) end
        pos = pos + it.size + it.mEnd + step
    end
end

---@param container GUI.Element
---@return number w
---@return number h
function Flex:measure(container)
    local els = Layout.items(container)
    local row = self.direction ~= "column"
    local pl, pt, pr, pb = Layout.boxInsets(container, self.padding)
    local main, cross = 0, 0
    for _, el in ipairs(els) do
        local lp = el.layoutProps or EMPTY
        local ml, mt, mr, mb = Layout.margins(el, lp)
        local pw, ph = el:getPreferredSize()
        if row then
            main = main + pw + ml + mr
            cross = math.max(cross, ph + mt + mb)
        else
            main = main + ph + mt + mb
            cross = math.max(cross, pw + ml + mr)
        end
    end
    if #els > 1 then main = main + (self.gap or 0) * (#els - 1) end
    if row then return main + pl + pr, cross + pt + pb end
    return cross + pl + pr, main + pt + pb
end

return Flex
