-- Índice espacial (hash em grade) dos filhos de um elemento, para desenhar e testar o mouse só
-- nos que cruzam uma região (a área visível de um container rolável com muitos filhos).
--
-- Guarda *índices* em `children` (não os elementos), em coordenadas do pai (espaço do conteúdo):
-- `query(x, y, w, h)` devolve os índices que podem cruzar a região, sem repetição e em ordem
-- crescente, ou seja, na ordem de empilhamento. O resultado fica em cache até a região mudar ou
-- o índice ser reconstruído (`rebuild`), e a tabela devolvida é reutilizada: não a guarde.
--
-- Filhos com `layoutIgnore` (ex.: barras de rolagem) e os que cobrem muitas células vão para a
-- lista "sempre": entram em toda consulta. Filhos invisíveis não são indexados.
-- O índice vale para um estado dos filhos: quem o usa deve descartá-lo (ou ignorá-lo) enquanto o
-- layout estiver sujo, já que adicionar/remover/mover filhos invalida o layout do pai.
local Spatial = {}
Spatial.__index = Spatial

local floor, max, min = math.floor, math.max, math.min

local LIMIT = 32767            -- índices de célula limitados a [-LIMIT, LIMIT]
local STRIDE = 65536
local MAX_CELLS = 64           -- filho que cobre mais células que isto vai para "sempre"

---@param cellSize? number
---@return table
function Spatial.new(cellSize)
    return setmetatable({
        cell = cellSize or 64,
        cells = {}, always = {}, nalways = 0,
        out = {}, n = 0, seen = {}, stamp = 0,
        version = 0,
    }, Spatial)
end

local function cellIndex(self, v)
    return min(max(floor(v / self.cell), -LIMIT), LIMIT)
end

local function key(cx, cy)
    return (cy + LIMIT) * STRIDE + (cx + LIMIT)
end

function Spatial:rebuild(children)
    local cells, always, na = {}, {}, 0
    for i = 1, #children do
        local c = children[i]
        if c.layoutIgnore then
            na = na + 1; always[na] = i
        elseif c.visible then
            local x0, x1 = cellIndex(self, c.x), cellIndex(self, c.x + max(c.w, 1) - 1)
            local y0, y1 = cellIndex(self, c.y), cellIndex(self, c.y + max(c.h, 1) - 1)
            if (x1 - x0 + 1) * (y1 - y0 + 1) > MAX_CELLS then
                na = na + 1; always[na] = i
            else
                for cy = y0, y1 do
                    for cx = x0, x1 do
                        local k = key(cx, cy)
                        local list = cells[k]
                        if list then list[#list + 1] = i else cells[k] = { i } end
                    end
                end
            end
        end
    end
    self.cells, self.always, self.nalways = cells, always, na
    self.version = self.version + 1
    self._qx = nil -- invalida o cache
end

-- Índices dos filhos que podem cruzar [x, x+w) x [y, y+h): devolve (lista, quantidade).
function Spatial:query(x, y, w, h)
    if self._qx == x and self._qy == y and self._qw == w and self._qh == h then
        return self.out, self.n
    end
    self._qx, self._qy, self._qw, self._qh = x, y, w, h

    local out, seen = self.out, self.seen
    local stamp = self.stamp + 1
    self.stamp = stamp
    local n = 0
    for k = 1, self.nalways do
        n = n + 1; out[n] = self.always[k]
    end
    local cells = self.cells
    local x0, x1 = cellIndex(self, x), cellIndex(self, x + max(w, 1) - 1)
    local y0, y1 = cellIndex(self, y), cellIndex(self, y + max(h, 1) - 1)
    for cy = y0, y1 do
        for cx = x0, x1 do
            local list = cells[key(cx, cy)]
            if list then
                for k = 1, #list do
                    local i = list[k]
                    if seen[i] ~= stamp then
                        seen[i] = stamp
                        n = n + 1; out[n] = i
                    end
                end
            end
        end
    end
    for k = n + 1, self.n do out[k] = nil end
    self.n = n
    if n > 1 then table.sort(out) end
    return out, n
end

return Spatial
