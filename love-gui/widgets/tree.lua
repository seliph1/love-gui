-- Tree: árvore rolável (virtualizada) com expansão/recolhimento e seleção única (ou múltipla).
-- Nós: tabelas `{ text = "...", icon = "folder", children = { ... }, expanded = false, enabled = true }`
-- (qualquer outro campo é seu). Props: nodes, indent (estilo `indent`, 16), rowHeight.
-- Eventos: "change" (seleção; `ev.index`), "activate" (duplo clique/Enter),
-- "toggle" (`ev.node`, `ev.expanded`). A seleção é por nó, e sobrevive a expandir/recolher.
-- Teclado: ↑/↓/Home/End/PageUp/PageDown, → expande ou desce ao 1º filho, ← recolhe ou sobe ao pai.
-- Mude a estrutura com setNodes/expand/collapse/... (ou chame `refresh()` após alterar `nodes`).
local prefix = (...):match("^(.*)%.[^.]+$")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de `GUI.Tree.new`.
---@class GUI.TreeProps : GUI.RowViewProps
---@field nodes? GUI.TreeNode[]
---@field indent? number

---Árvore rolável (virtualizada). Eventos `"change"`, `"activate"` e `"toggle"` (`ev.node`, `ev.expanded`).
---@class GUI.Tree : GUI.RowView
---@field new fun(props?: GUI.TreeProps): GUI.Tree
---@field nodes GUI.TreeNode[]
local Tree = RowView:extend()
Tree.styleName = "tree"
Tree.defaultW, Tree.defaultH = 150, 160

function Tree:create(props)
    local el = RowView.create(self, props)
    el.nodes = el.nodes or {}
    el._rows, el._depth, el._parent, el._index = {}, {}, {}, {}
    el:_rebuild()
    return el
end

local function hasChildren(node)
    return node.children ~= nil and #node.children > 0
end

-- Recalcula a lista plana das linhas visíveis (nós sob ancestrais expandidos).
function Tree:_rebuild()
    local rows, depth, parent, index = {}, {}, {}, {}
    local function visit(list, d, p)
        for _, node in ipairs(list) do
            rows[#rows + 1] = node
            index[node], depth[node], parent[node] = #rows, d, p
            if node.expanded and hasChildren(node) then visit(node.children, d + 1, node) end
        end
    end
    visit(self.nodes, 0, nil)
    self._rows, self._depth, self._parent, self._index = rows, depth, parent, index
end

function Tree:refresh()
    self:_rebuild()
    RowView.refresh(self)
end

---@param nodes GUI.TreeNode[]|nil
function Tree:setNodes(nodes)
    self.nodes = nodes or {}
    self:refresh()
end

function Tree:rowCount() return #self._rows end
function Tree:rowKey(i) return self._rows[i] end
function Tree:rowIndex(key) return self._index[key] end
function Tree:rowEnabled(i) return self._rows[i].enabled ~= false end

---@param i integer
---@return GUI.TreeNode
function Tree:getNode(i) return self._rows[i] end
---@param node GUI.TreeNode
---@return integer
function Tree:getDepth(node) return self._depth[node] end
---@param node GUI.TreeNode
---@return GUI.TreeNode|nil
function Tree:getParent(node) return self._parent[node] end

---@return GUI.TreeNode|nil
function Tree:getSelectedNode()
    local i = self:getSelectedIndex()
    return i and self._rows[i] or nil
end

---@param node GUI.TreeNode
---@return boolean
function Tree:isExpanded(node)
    return node.expanded == true and hasChildren(node)
end

--- Seleciona `node` (expandindo os ancestrais para ele ficar visível) e o rola para a vista.
---@param node GUI.TreeNode
---@return boolean
function Tree:selectNode(node)
    local chain = {}
    ---@type GUI.TreeNode|nil
    local p = node
    while true do
        -- ancestrais do nó, mesmo recolhidos: busca na estrutura
        p = self:_findParent(p)
        if not p then break end
        chain[#chain + 1] = p
    end
    local changed = false
    for _, a in ipairs(chain) do
        if not a.expanded then a.expanded = true; changed = true end
    end
    if changed then self:refresh() end
    local i = self._index[node]
    if i and self:select(i) then self:ensureVisible(i) return true end
    return false
end

function Tree:_findParent(node)
    local function search(list, parent)
        for _, n in ipairs(list) do
            if n == node then return parent or false end
            if hasChildren(n) then
                local r = search(n.children, n)
                if r ~= nil then return r end
            end
        end
        return nil
    end
    return search(self.nodes, nil) or nil
end

---@param node GUI.TreeNode
---@param expanded boolean
---@return boolean changed
function Tree:setExpanded(node, expanded)
    expanded = expanded and hasChildren(node) or false
    if (node.expanded or false) == expanded then return false end
    node.expanded = expanded
    -- se a linha atual ficará escondida, a seleção passa para o nó recolhido
    local moveTo
    if not expanded then
        local c = self.cursor
        while c do
            c = self._parent[c]
            if c == node then moveTo = node break end
        end
    end
    if moveTo then
        -- troca a seleção antes do refresh, para não emitir um "change" intermediário sem seleção
        self.sel, self.cursor, self.anchor = { [moveTo] = true }, moveTo, moveTo
    end
    self:refresh()
    if moveTo then self:_emitChange() end
    self:emit("toggle", { node = node, expanded = expanded })
    return true
end

---@param node GUI.TreeNode
---@return boolean changed
function Tree:expand(node) return self:setExpanded(node, true) end
---@param node GUI.TreeNode
---@return boolean changed
function Tree:collapse(node) return self:setExpanded(node, false) end
---@param node GUI.TreeNode
---@return boolean changed
function Tree:toggle(node) return self:setExpanded(node, not self:isExpanded(node)) end

local function setAll(list, expanded)
    for _, n in ipairs(list) do
        if hasChildren(n) then
            n.expanded = expanded
            setAll(n.children, expanded)
        end
    end
end

function Tree:expandAll() setAll(self.nodes, true); self:refresh() end

function Tree:collapseAll() setAll(self.nodes, false); self:refresh() end

function Tree:_indent() return self:getStyle("indent", 16) end

-- Clique na seta alterna a expansão sem alterar a seleção.
function Tree:onRowMouseDown(i, ev)
    local node = self._rows[i]
    if not hasChildren(node) then return false end
    local pad = self:getStyle("padding", 6)
    local ax = pad + self._depth[node] * self:_indent()
    if ev.lx >= ax - 2 and ev.lx < ax + self:_indent() then
        self:toggle(node)
        return true
    end
    return false
end

function Tree:onKey(ev, i)
    local key = ev.key
    if not i or (key ~= "left" and key ~= "right") then return false end
    local node = self._rows[i]
    if key == "right" then
        if hasChildren(node) then
            if not self:isExpanded(node) then self:expand(node)
            else self:select(i + 1) self:ensureVisible(i + 1) end
        end
    else
        if self:isExpanded(node) then self:collapse(node)
        elseif self._parent[node] then
            local pi = self._index[self._parent[node]]
            self:select(pi)
            self:ensureVisible(pi)
        end
    end
    return true
end

local arrowInfo = {}

function Tree:drawRow(r, i, x, y, w, h, fg)
    local node = self._rows[i]
    local pad = self:getStyle("padding", 6)
    local indent = self:_indent()
    local nx = x + pad + self._depth[node] * indent
    local font = Style.font(self, r)
    if hasChildren(node) then
        -- setas por imagem (estilo `arrowSkin`/`arrowCollapsedSkin`), com fallback em texto
        local prop = node.expanded and "arrowSkin" or "arrowCollapsedSkin"
        -- painter `arrowPaint` (do tema; info.expanded) ou skin; senão, texto
        arrowInfo.expanded = node.expanded and true or false
        if not Style.paint(self, r, "arrowPaint", nx, y, indent, h, arrowInfo)
            and not Style.drawIcon(self, r, prop, nx, y, indent, h) then
            r:printIn(node.expanded and "v" or ">", nx, y, indent, h, "center", fg, font)
        end
    end
    r:iconText(node.icon, tostring(node.text or ""), nx + indent, y, w - (nx - x) - indent - pad, h, "left", fg,
        font, nil, self:getStyle("iconGap", 4))
end

return Tree
