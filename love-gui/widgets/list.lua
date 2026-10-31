-- List: lista rolável (virtualizada) de itens com seleção única ou múltipla (`multiple = true`).
-- Itens: strings ou tabelas `{ text = "...", enabled = false, ... }` (qualquer outro campo é seu).
-- Props: items, rowHeight, getText(item) (texto de um item), getIcon(item) (ícone; padrão: item.icon), renderItem(r, item, i, x, y, w, h, fg)
-- (desenho próprio da linha). Usa os eventos/seleção de RowView ("change", "activate").
-- Mude os itens com setItems/addItem/removeItem (ou chame `refresh()` após alterar `items`).
local prefix = (...):match("^(.*)%.[^.]+$")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de `GUI.List.new`.
---@class GUI.ListProps : GUI.RowViewProps
---@field items? (string|table)[]       # strings ou `{ text = "...", enabled = false, ... }`
---@field getText? fun(item: any): any
---@field renderItem? fun(r: GUI.Renderer, item: any, i: integer, x: number, y: number, w: number, h: number, fg: GUI.Color)

---Lista rolável (virtualizada) com seleção única ou múltipla.
---@class GUI.List : GUI.RowView
---@field new fun(props?: GUI.ListProps): GUI.List
---@field items (string|table)[]
---@field getText fun(item: any): any|nil
---@field renderItem fun(r: GUI.Renderer, item: any, i: integer, x: number, y: number, w: number, h: number, fg: GUI.Color)|nil
local List = RowView:extend()
List.styleName = "list"
List.defaultW, List.defaultH = 150, 120

function List:create(props)
    local el = RowView.create(self, props)
    el.items = el.items or {}
    return el
end

---@param items (string|table)[]|nil
function List:setItems(items)
    self.items = items or {}
    self:refresh()
end

---@param item string|table
---@param index? integer
function List:addItem(item, index)
    table.insert(self.items, index or (#self.items + 1), item)
    self:refresh()
end

---@param index integer
---@return string|table item
function List:removeItem(index)
    local item = table.remove(self.items, index)
    self:refresh()
    return item
end

---@param i integer
---@return string|table|nil
function List:getItem(i) return self.items[i] end

---@return string|table|nil
function List:getSelectedItem()
    local i = self:getSelectedIndex()
    return i and self.items[i] or nil
end

function List:rowCount() return #self.items end

function List:rowEnabled(i)
    local item = self.items[i]
    return not (type(item) == "table" and item.enabled == false)
end

---@param item string|table
---@return string
function List:getItemText(item)
    if self.getText then return tostring(self.getText(item)) end
    if type(item) == "table" then return tostring(item.text or "") end
    return tostring(item)
end

--- Ícone de um item: `getIcon(item)` se existir, senão o campo `icon` de itens-tabela.
---@param item string|table
---@return string|nil
function List:getItemIcon(item)
    if self.getIcon then return self.getIcon(item) end
    if type(item) == "table" then return item.icon end
    return nil
end

function List:drawRow(r, i, x, y, w, h, fg)
    local item = self.items[i]
    if self.renderItem then
        self.renderItem(r, item, i, x, y, w, h, fg)
        return
    end
    local pad = self:getStyle("padding", 6)
    r:iconText(self:getItemIcon(item), self:getItemText(item), x + pad, y, w - 2 * pad, h, "left", fg,
        Style.font(self, r), nil, self:getStyle("iconGap", 4))
end

return List
