-- Table: tabela rolável (virtualizada) com cabeçalho fixo, colunas e seleção de linhas.
-- Props: columns = { { title = "Nome", key = "name", width = 120, align = "left", sortable = true,
--                      format = fn(value, row) }, ... }
--        rows = { { name = "x", ... }, ... }  (tabelas indexadas pela `key` da coluna;
--        `key` pode ser número para linhas-array), rowHeight, headerHeight.
-- `width`: número em px; sem `width`, as colunas restantes dividem o espaço que sobra.
-- Clicar no cabeçalho de uma coluna `sortable` ordena (asc → desc → asc ...), sem alterar `rows`;
-- a seleção é por linha (objeto), então acompanha a ordenação. Evento "sort" (`ev.column`, `ev.desc`),
-- além de "change" e "activate" (`ev.index` é a posição exibida; use `getRow(i)`).
-- Colunas sem `width` têm largura mínima `minWidth` (40). Se as colunas somam mais que a largura
-- visível, aparece uma barra de rolagem horizontal (o cabeçalho rola junto; `hscroll = false` a
-- desativa e o excesso é recortado). O texto de cada célula é recortado na coluna. Mude os dados com
-- setRows/addRow/removeRow (ou `refresh()` após alterar `rows`).
local prefix = (...):match("^(.*)%.[^.]+$")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de `GUI.Table.new`.
---@class GUI.TableProps : GUI.RowViewProps
---@field columns? GUI.TableColumn[]
---@field rows? table[]                 # linhas indexadas pela `key` de cada coluna
---@field headerHeight? number

---Tabela rolável (virtualizada) com cabeçalho, colunas e ordenação. Eventos `"change"`,
---`"activate"` e `"sort"` (`ev.column`, `ev.desc`).
---@class GUI.Table : GUI.RowView
---@field new fun(props?: GUI.TableProps): GUI.Table
---@field columns GUI.TableColumn[]
---@field rows table[]
local Table = RowView:extend()
Table.styleName = "table"
Table.defaultW, Table.defaultH = 300, 160

function Table:create(props)
    local el = RowView.create(self, props)
    el.columns = el.columns or {}
    el.rows = el.rows or {}
    el.sortColumn, el.sortDesc = nil, false
    el._order, el._index = {}, {}
    el:_reorder()
    return el
end

-- Recalcula a ordem de exibição (índices de `rows`) e o mapa linha -> posição exibida.
function Table:_reorder()
    local order = {}
    for i = 1, #self.rows do order[i] = i end
    local col = self.sortColumn
    if col then
        local rows, key, desc = self.rows, col.key, self.sortDesc
        table.sort(order, function(a, b)
            local va, vb = rows[a][key], rows[b][key]
            if va == vb then return a < b end -- estável
            local lt
            if type(va) == type(vb) and (type(va) == "number" or type(va) == "string") then
                lt = va < vb
            else
                lt = tostring(va) < tostring(vb)
            end
            if desc then return not lt end
            return lt
        end)
    end
    local index = {}
    for pos, ri in ipairs(order) do index[self.rows[ri]] = pos end
    self._order, self._index = order, index
end

function Table:refresh()
    self:_reorder()
    RowView.refresh(self)
end

---@param rows table[]|nil
function Table:setRows(rows)
    self.rows = rows or {}
    self:refresh()
end

---@param row table
---@param index? integer
function Table:addRow(row, index)
    table.insert(self.rows, index or (#self.rows + 1), row)
    self:refresh()
end

---@param index integer
---@return table|nil row
function Table:removeRow(index)
    local row = table.remove(self.rows, index)
    self:refresh()
    return row
end

---@param columns GUI.TableColumn[]
function Table:setColumns(columns)
    self.columns = columns or {}
    if self.sortColumn then
        local still = false
        for _, c in ipairs(self.columns) do if c == self.sortColumn then still = true end end
        if not still then self.sortColumn = nil end
    end
    self:refresh()
end

--- Linha exibida na posição `i` (após a ordenação).
---Linha exibida na posição `i` (respeita a ordenação).
---@param i integer
---@return table|nil
function Table:getRow(i)
    local ri = self._order[i]
    return ri and self.rows[ri] or nil
end

---@return table|nil
function Table:getSelectedRow()
    local i = self:getSelectedIndex()
    return i and self:getRow(i) or nil
end

--- Ordena por `column` (tabela de self.columns) ou limpa a ordenação com nil.
---@param column GUI.TableColumn|nil  # coluna de `columns`; nil remove a ordenação
---@param desc? boolean
function Table:sortBy(column, desc)
    self.sortColumn, self.sortDesc = column, column ~= nil and desc == true
    self:refresh()
    if column then self:emit("sort", { column = column, desc = self.sortDesc }) end
end

function Table:rowCount() return #self.rows end
function Table:rowKey(i) return self.rows[self._order[i]] end
function Table:rowIndex(key) return self._index[key] end

function Table:headerHeight()
    return self.headerH or self:getStyle("headerHeight") or (self:getRowHeight() + 4)
end

--- Larguras das colunas (px) para a largura de conteúdo atual.
---@return number[]
function Table:getColumnWidths()
    local cw = self:getContentWidth()
    local widths, fixed, flex = {}, 0, 0
    for i, c in ipairs(self.columns) do
        if c.width then widths[i] = c.width; fixed = fixed + c.width else flex = flex + 1 end
    end
    local share = flex > 0 and (cw - fixed) / flex or 0
    for i, c in ipairs(self.columns) do
        if not c.width then widths[i] = math.max(share, c.minWidth or 40) end
    end
    return widths
end

-- Soma das larguras das colunas com o espaço mínimo das flexíveis (para a rolagem horizontal).
function Table:getContentFullWidth()
    local total = 0
    for _, c in ipairs(self.columns) do total = total + (c.width or c.minWidth or 40) end
    return total
end

function Table:_columnAt(lx)
    local x = 0
    for i, w in ipairs(self:getColumnWidths()) do
        if lx >= x and lx < x + w then return self.columns[i] end
        x = x + w
    end
    return nil
end

function Table:onHeaderClick(lx)
    local col = self:_columnAt(lx)
    if not (col and col.sortable) then return end
    if self.sortColumn == col then
        self:sortBy(col, not self.sortDesc)
    else
        self:sortBy(col, false)
    end
end

local function cellText(col, row)
    local v = row[col.key]
    if col.format then v = col.format(v, row) end
    return v == nil and "" or tostring(v)
end

local headerInfo = {} -- `index` e `sorted` da coluna, para o painter do cabeçalho

function Table:drawHeader(r, x, y, w, h)
    local bg = self:getStyle("headerBg")
    if bg then r:rect(x, y, w, h, bg) end
    local anyPainted = false -- com `headerPaint` (do tema) cada título é pintado por ele, sem divisórias
    local fg = self:getStyle("headerFg", self:getStyle("fg"))
    local pad = self:getStyle("padding", 6)
    local font = Style.font(self, r)
    local border = self:getStyle("borderColor")
    local cx = x
    for i, cwid in ipairs(self:getColumnWidths()) do
        local col = self.columns[i]
        headerInfo.index, headerInfo.sorted = i, col == self.sortColumn
        local title = tostring(col.title or "")
        if col == self.sortColumn then title = title .. (self.sortDesc and " v" or " ^") end
        local painted = Style.paint(self, r, "headerPaint", cx, y, cwid, h, headerInfo)
        anyPainted = anyPainted or painted
        if r:pushClip(cx, y, cwid, h) then
            r:iconText(col.headerIcon, title, cx + pad, y, cwid - 2 * pad, h, col.align or "left", fg, font,
                nil, self:getStyle("iconGap", 4))
        end
        r:popClip()
        if not painted and i < #self.columns then r:rect(cx + cwid - 1, y + 2, 1, h - 4, border) end
        cx = cx + cwid
    end
    if not anyPainted then r:rect(x, y + h - 1, w, 1, border) end
end

function Table:drawRow(r, i, x, y, w, h, fg)
    local row = self.rows[self._order[i]]
    local pad = self:getStyle("padding", 6)
    local font = Style.font(self, r)
    local cx = x
    for ci, cwid in ipairs(self:getColumnWidths()) do
        local col = self.columns[ci]
        if r:pushClip(cx, y, cwid, h) then
            local icon = col.icon and col.icon(row)
            r:iconText(icon, cellText(col, row), cx + pad, y, cwid - 2 * pad, h, col.align or "left", fg, font,
                nil, self:getStyle("iconGap", 4))
        end
        r:popClip()
        cx = cx + cwid
    end
end

return Table
