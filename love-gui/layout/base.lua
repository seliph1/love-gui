-- Interface comum dos mecanismos de layout.
--
-- Um engine é atribuído a um container com `container:setLayout(engine)` e implementa:
--   engine:apply(container)    posiciona/dimensiona os filhos visíveis (x, y, w, h)
--   engine:measure(container)  tamanho de conteúdo desejado (inclui padding), usado por "auto"
--
-- Configuração do container fica no engine (padding, gap...); configuração de cada filho
-- fica em `child.layoutProps` (ver docs/layouts.md). Alterar o engine depois de atribuído
-- exige `container:invalidateLayout()`.
local Layout = {}
Layout.__index = Layout

local function copy(t)
    local c = {}
    if t then for k, v in pairs(t) do c[k] = v end end
    return c
end

-- Layout:extend() deriva um engine; Classe.new(opts) copia `opts` para a instância.
function Layout:extend()
    local class = {}
    class.__index = class
    class.super = self
    class.new = function(opts) return setmetatable(copy(opts), class) end
    return setmetatable(class, self)
end

Layout.new = function(opts) return setmetatable(copy(opts), Layout) end

function Layout:apply() error("layout: apply não implementado") end
function Layout:measure() return 0, 0 end

---------------------------------------------------------------------------
-- Utilitários compartilhados pelos engines
---------------------------------------------------------------------------

local EMPTY = {}
Layout.EMPTY = EMPTY

-- Número (todos os lados) ou {left, top, right, bottom}; ausentes valem 0.
function Layout.insets(v)
    if not v then return 0, 0, 0, 0 end
    if type(v) == "number" then return v, v, v, v end
    return v.left or 0, v.top or 0, v.right or 0, v.bottom or 0
end

-- Espaço reservado dentro do container antes dos filhos: borda (`container.borderWidth`) +
-- padding. O `padding` do elemento tem precedência sobre `fallback` (o `padding` do engine).
-- Retorna left, top, right, bottom.
function Layout.boxInsets(container, fallback)
    local bl, bt, br, bb = Layout.insets(container.borderWidth)
    local pad = container.padding
    if pad == nil then pad = fallback end
    local pl, pt, pr, pb = Layout.insets(pad)
    return bl + pl, bt + pt, br + pr, bb + pb
end

-- Margem externa do filho: `el.margin` tem precedência sobre `layoutProps.margin`.
function Layout.margins(el, lp)
    local m = el.margin
    if m == nil then m = lp and lp.margin end
    return Layout.insets(m)
end

-- Filhos que participam do layout (visíveis e sem `layoutIgnore`), na ordem da árvore.
function Layout.items(container)
    local items = {}
    for _, child in ipairs(container.children) do
        if child.visible and not child.layoutIgnore then items[#items + 1] = child end
    end
    return items
end

local function round(v) return math.floor(v + 0.5) end

-- Aplica a caixa ao filho, arredondando as bordas (não as larguras) para não abrir
-- frestas de 1px entre vizinhos.
function Layout.place(el, x, y, w, h)
    local x1, y1 = round(x), round(y)
    local x2, y2 = round(x + math.max(w, 0)), round(y + math.max(h, 0))
    el:_setBounds(x1, y1, x2 - x1, y2 - y1)
end

return Layout
