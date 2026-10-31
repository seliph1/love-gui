-- Flex básico (com wrap opcional), inspirado no CSS.
--
-- Opções do engine: direction "row"|"column", gap, padding, justify
-- ("start"|"center"|"end"|"between"|"around"), align ("start"|"center"|"end"|"stretch"),
-- wrap (true|"wrap"), crossGap e alignContent ("start"|"center"|"end"|"stretch", só com wrap).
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
---@field wrap? boolean|"nowrap"|"wrap" quebra em novas linhas (ou colunas) quando não couber
---@field crossGap? number espaço entre linhas com wrap (padrão: `gap`)
---@field alignContent? "start"|"center"|"end"|"stretch" posição das linhas no eixo cruzado (wrap)

---Flex básico (com wrap opcional), inspirado no CSS.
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

-- Posiciona uma linha (itens já medidos) no eixo principal e cruzado.
-- `cstart`/`csize`: início e tamanho da linha no eixo cruzado.
function Flex:placeLine(line, row, mainStart, avail, cstart, csize)
    local n = #line
    local gap = self.gap or 0
    local used = gap * (n - 1)
    for _, it in ipairs(line) do used = used + it.basis + it.mStart + it.mEnd end

    local free = avail - used
    if free > 0 then distribute(line, free, true)
    elseif free < 0 then distribute(line, free, false) end

    -- Sobra após crescer (ou nenhuma, se houve overflow): alimenta o justify.
    local left = avail - gap * (n - 1)
    for _, it in ipairs(line) do left = left - it.size - it.mStart - it.mEnd end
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

    local pos = mainStart + offset
    for _, it in ipairs(line) do
        local lp = it.lp
        local align = lp.alignSelf or self.align or "stretch"
        local crossProp = pick(row, lp.height, lp.width)
        local cmin, cmax = pick(row, lp.minH, lp.minW), pick(row, lp.maxH, lp.maxW)
        local s = it.cross
        if align == "stretch" and crossProp == nil then
            s = csize - it.cStart - it.cEnd
        end
        s = math.max(C.clamp(s, cmin, cmax), 0)

        local cpos = cstart + it.cStart
        if align == "center" then
            cpos = cstart + (csize - s - it.cStart - it.cEnd) / 2 + it.cStart
        elseif align == "end" then
            cpos = cstart + csize - s - it.cEnd
        end

        pos = pos + it.mStart
        if row then Layout.place(it.el, pos, cpos, it.size, s)
        else Layout.place(it.el, cpos, pos, s, it.size) end
        pos = pos + it.size + it.mEnd + step
    end
end

-- Mede os filhos (base no eixo principal, tamanho no cruzado, margens).
-- `stretchW`: largura cruzada disponível numa coluna. Itens que serão esticados recebem essa
-- largura antes de medir, para que a altura de conteúdo que depende dela (Label com `wrap`)
-- já saia certa na primeira passada, e não só no relayout seguinte (a largura é restaurada depois).
local function buildItems(els, row, stretchW, align)
    local items = {}
    for i, el in ipairs(els) do
        local lp = el.layoutProps or EMPTY
        local ml, mt, mr, mb = Layout.margins(el, lp)
        local oldW
        if stretchW and stretchW > 0 and lp.width == nil and (lp.alignSelf or align or "stretch") == "stretch" then
            oldW, el.w = el.w, math.max(stretchW - ml - mr, 0)
        end
        local pw, ph = el:getPreferredSize()
        -- Só durante a medição: `place` precisa ver a mudança de tamanho para invalidar o layout do item.
        if oldW then el.w = oldW end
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
    end
    return items
end

-- Divide os itens em linhas. Sem wrap (ou avail desconhecido) há uma única linha.
-- Um item que não cabe sozinho fica numa linha própria.
local function splitLines(items, avail, gap, wrap)
    if not wrap then return { items } end
    local lines, line, used = {}, {}, 0
    for _, it in ipairs(items) do
        local size = it.basis + it.mStart + it.mEnd
        if #line > 0 and used + gap + size > avail then
            lines[#lines + 1] = line
            line, used = {}, 0
        end
        used = used + (#line > 0 and gap or 0) + size
        line[#line + 1] = it
    end
    if #line > 0 then lines[#lines + 1] = line end
    return lines
end

local function lineCross(line)
    local c = 0
    for _, it in ipairs(line) do c = math.max(c, it.cross + it.cStart + it.cEnd) end
    return c
end

---@param container GUI.Element
function Flex:apply(container)
    local els = Layout.items(container)
    if #els == 0 then return end

    local row = self.direction ~= "column"
    local pl, pt, pr, pb = Layout.boxInsets(container, self.padding)
    local gap = self.gap or 0
    local avail = row and (container.w - pl - pr) or (container.h - pt - pb)
    local crossAvail = row and (container.h - pt - pb) or (container.w - pl - pr)
    local mainStart, crossStart = row and pl or pt, row and pt or pl

    local items = buildItems(els, row, not row and crossAvail or nil, self.align)
    local wrap = self.wrap == true or self.wrap == "wrap"
    if not wrap then
        self:placeLine(items, row, mainStart, avail, crossStart, crossAvail)
        return
    end

    local lines = splitLines(items, avail, gap, true)
    local crossGap = self.crossGap or gap
    local sizes, total = {}, crossGap * (#lines - 1)
    for i, line in ipairs(lines) do
        sizes[i] = lineCross(line)
        total = total + sizes[i]
    end

    local extra = math.max(crossAvail - total, 0)
    local content = self.alignContent or "start"
    local pos, add = crossStart, 0
    if content == "center" then pos = pos + extra / 2
    elseif content == "end" then pos = pos + extra
    elseif content == "stretch" then add = extra / #lines end

    for i, line in ipairs(lines) do
        local size = sizes[i] + add
        self:placeLine(line, row, mainStart, avail, pos, size)
        pos = pos + size + crossGap
    end
end

---@param container GUI.Element
---@return number w
---@return number h
function Flex:measure(container)
    local els = Layout.items(container)
    local row = self.direction ~= "column"
    local pl, pt, pr, pb = Layout.boxInsets(container, self.padding)
    local gap = self.gap or 0
    local items = buildItems(els, row, not row and (container.w - pl - pr) or nil, self.align)

    local wrap = self.wrap == true or self.wrap == "wrap"
    -- Com wrap, o espaço principal é o tamanho atual do container (se já conhecido).
    local avail = row and (container.w - pl - pr) or (container.h - pt - pb)
    if wrap and avail <= 0 then wrap = false end

    local lines = splitLines(items, avail, gap, wrap)
    local main, cross = 0, 0
    for _, line in ipairs(lines) do
        local m = gap * math.max(#line - 1, 0)
        for _, it in ipairs(line) do m = m + it.basis + it.mStart + it.mEnd end
        main = math.max(main, m)
        cross = cross + lineCross(line)
    end
    if #lines > 1 then cross = cross + (self.crossGap or gap) * (#lines - 1) end
    if row then return main + pl + pr, cross + pt + pb end
    return cross + pl + pr, main + pt + pb
end

return Flex
