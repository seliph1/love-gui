-- Tree: scrollable (virtualized) tree with expand/collapse and single (or multiple) selection.
-- Nodes: tables `{ text = "...", icon = "folder", children = { ... }, expanded = false, enabled = true }`
-- (any other field is yours). Props: nodes, indent (style `indent`, 16), rowHeight, reorderable, draggableRows.
-- Events: "change" (selection; `ev.index`), "activate" (double click/Enter),
-- "toggle" (`ev.node`, `ev.expanded`), "nodemove" (`ev.node`, `ev.parent`, `ev.index`, `ev.from`, `ev.to`),
-- "rowmove" (`ev.from`, `ev.to`, `ev.index`, `ev.node`), and "iconclick" (`ev.node`, `ev.index`, `ev.icon`).
-- Selection is per node, and survives expanding/collapsing.
-- Keyboard: ↑/↓/Home/End/PageUp/PageDown, → expands or goes down to the 1st child, ← collapses or goes up to the parent.
-- Change the structure with setNodes/expand/collapse/... (or call `refresh()` after changing `nodes`).
local prefix = (...):match("^(.*)%.[^.]+$")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Glyphs = require(base .. ".render.glyphs")
local Icons = require(base .. ".render.icons")

local DEFAULT_ACCENT = { 0.25, 0.46, 0.85, 1 }

---Properties of `GUI.Tree.new`.
---@class GUI.TreeProps : GUI.RowViewProps
---@field nodes? GUI.TreeNode[]
---@field indent? number
---@field reorderable? boolean
---@field allowNodeDrop? boolean
---@field onIconClick? fun(self: GUI.Tree, node: GUI.TreeNode, i: integer, ev: table): boolean?
---@field onNodeIconClick? fun(self: GUI.Tree, node: GUI.TreeNode, i: integer, ev: table): boolean?
---@field selectOnIconClick? boolean

---Scrollable (virtualized) tree. `"change"`, `"activate"`, `"toggle"`, `"nodemove"`, `"rowmove"`, `"iconclick"` events.
---@class GUI.Tree : GUI.RowView
---@field new fun(props?: GUI.TreeProps): GUI.Tree
---@field nodes GUI.TreeNode[]
---@field reorderable boolean|nil
---@field allowNodeDrop boolean|nil
---@field onIconClick? fun(self: GUI.Tree, node: GUI.TreeNode, i: integer, ev: table): boolean?
---@field onNodeIconClick? fun(self: GUI.Tree, node: GUI.TreeNode, i: integer, ev: table): boolean?
---@field selectOnIconClick? boolean
local Tree = RowView:extend()
Tree.styleName = "tree"
Tree.defaultW, Tree.defaultH = 150, 160

function Tree:create(props)
    local el = RowView.create(self, props)
    el.nodes = el.nodes or {}
    if el.reorderable == nil then el.reorderable = true end
    el._rows, el._depth, el._parent, el._index = {}, {}, {}, {}
    el:_rebuild()
    return el
end

local function hasChildren(node)
    return node.children ~= nil and #node.children > 0
end

-- Recomputes the flat list of visible rows (nodes under expanded ancestors).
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

function Tree:rowDragData(i)
    local node = self._rows[i]
    return node, node and tostring(node.text or "") or "", node and node.icon or nil
end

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

--- Selects `node` (expanding the ancestors so it becomes visible) and scrolls it into view.
---@param node GUI.TreeNode
---@return boolean
function Tree:selectNode(node)
    local chain = {}
    ---@type GUI.TreeNode|nil
    local p = node
    while true do
        -- ancestors of the node, even collapsed ones: searches the structure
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

--- Checks whether `potentialAncestor` is an ancestor of `node`.
---@param node GUI.TreeNode|nil
---@param potentialAncestor GUI.TreeNode|nil
---@return boolean
function Tree:isDescendantOf(node, potentialAncestor)
    if not node or not potentialAncestor then return false end
    local p = self._parent[node] or self:_findParent(node)
    while p do
        if p == potentialAncestor then return true end
        p = self._parent[p] or self:_findParent(p)
    end
    return false
end

--- Moves `node` into `targetParent` (nil = root `self.nodes`) at `targetIndex` (1-based; nil = append).
---@param node GUI.TreeNode
---@param targetParent? GUI.TreeNode|nil
---@param targetIndex? integer|nil
---@return boolean moved
function Tree:moveNode(node, targetParent, targetIndex)
    if not node then return false end
    if node == targetParent or (targetParent and self:isDescendantOf(targetParent, node)) then
        return false
    end

    local oldParent = self._parent[node] or self:_findParent(node)
    ---@type GUI.TreeNode[]
    local oldList = (oldParent and oldParent.children) or self.nodes
    ---@cast oldList -nil
    local oldIdx = nil
    for idx, n in ipairs(oldList) do
        if n == node then oldIdx = idx; break end
    end
    if not oldIdx then return false end

    ---@type GUI.TreeNode[]
    local targetList = self.nodes
    if targetParent then
        if not targetParent.children then targetParent.children = {} end
        targetList = targetParent.children --[[@as GUI.TreeNode[] ]]
    end
    ---@cast targetList -nil

    local fromRow = self._index[node]
    table.remove(oldList --[[@as table]], oldIdx)

    local ins = targetIndex or (#targetList + 1)
    if oldList == targetList and targetIndex and targetIndex > oldIdx then
        ins = ins - 1
    end
    ins = math.max(1, math.min(ins, #targetList + 1))
    table.insert(targetList --[[@as table]], ins, node)

    if targetParent then
        targetParent.expanded = true
    end

    self:refresh()
    local toRow = self._index[node]

    self:emit("nodemove", {
        node = node,
        oldParent = oldParent,
        parent = targetParent,
        index = ins,
        from = fromRow,
        to = toRow,
    })
    self:emit("rowmove", {
        from = fromRow,
        to = toRow,
        index = toRow,
        node = node,
    })
    return true
end

--- Moves the node at visible row `from` to position of visible row `to`.
---@param from integer
---@param to integer
---@return boolean moved
function Tree:moveRow(from, to)
    local node = self._rows[from]
    if not node or from == to then return false end
    local n = self:rowCount()
    if to > n then
        return self:moveNode(node, nil, #self.nodes + 1)
    end
    local targetNode = self._rows[to]
    if not targetNode then return false end
    local targetParent = self._parent[targetNode] or self:_findParent(targetNode)
    ---@type GUI.TreeNode[]
    local targetList = (targetParent and targetParent.children) or self.nodes
    ---@cast targetList -nil
    local targetIdx = nil
    for idx, item in ipairs(targetList) do
        if item == targetNode then targetIdx = idx; break end
    end
    if not targetIdx then return false end
    if from < to then
        targetIdx = targetIdx + 1
    end
    return self:moveNode(node, targetParent, targetIdx)
end

---------------------------------------------------------------------------
-- Drag & Drop (hierarchical tree reordering and drop targeting)
---------------------------------------------------------------------------

function Tree:_getDropInfo(lx, ly, drag)
    if self.scrollbar.visible and lx >= self.scrollbar.x then return nil end
    if self.hscrollbar.visible and ly >= self.hscrollbar.y then return nil end
    local hh = self:headerHeight()
    if ly < hh then return nil end

    local sourceNode = drag and drag.data
    if not sourceNode and drag and drag.source == self and drag.sourceIndex then
        sourceNode = self._rows[drag.sourceIndex]
    end

    local n = self:rowCount()
    if n == 0 then
        return { mode = "into_root", parent = nil, index = 1, row = 1 }
    end

    local rh = self:getRowHeight()
    local rowI = self:rowAt(ly)
    if not rowI then
        if ly >= hh then
            -- Below all rows in empty space: drop at end of root list
            return { mode = "after_all", parent = nil, index = #self.nodes + 1, row = n + 1 }
        end
        return nil
    end

    local targetNode = self._rows[rowI]
    if not targetNode then return nil end

    -- Cannot drop onto self or onto a descendant
    if sourceNode and (targetNode == sourceNode or self:isDescendantOf(targetNode, sourceNode)) then
        return nil
    end

    local ry = hh + (rowI - 1) * rh - self.scroll
    local offsetY = ly - ry
    local ratio = offsetY / rh

    if ratio < 0.25 then
        -- Drop before targetNode
        local parent = self._parent[targetNode] or self:_findParent(targetNode)
        ---@type GUI.TreeNode[]
        local list = (parent and parent.children) or self.nodes
        ---@cast list -nil
        local idx = 1
        for k, v in ipairs(list) do
            if v == targetNode then idx = k; break end
        end
        return { mode = "before", node = targetNode, parent = parent, index = idx, row = rowI }
    elseif ratio > 0.75 then
        -- Drop after targetNode
        if targetNode.expanded and hasChildren(targetNode) then
            return { mode = "into", node = targetNode, parent = targetNode, index = 1, row = rowI }
        else
            local parent = self._parent[targetNode] or self:_findParent(targetNode)
            ---@type GUI.TreeNode[]
            local list = (parent and parent.children) or self.nodes
            ---@cast list -nil
            local idx = #list
            for k, v in ipairs(list) do
                if v == targetNode then idx = k; break end
            end
            return { mode = "after", node = targetNode, parent = parent, index = idx + 1, row = rowI }
        end
    else
        -- Drop INTO targetNode
        local list = targetNode.children or {}
        ---@cast list -nil
        return { mode = "into", node = targetNode, parent = targetNode, index = #list + 1, row = rowI }
    end
end

function Tree:canDrop(drag, gx, gy)
    local dtype = self.dragType or "row"
    if (self.reorderable or self.allowNodeDrop) and drag.type == dtype then
        local lx, ly = self:toLocal(gx, gy)
        local info = self:_getDropInfo(lx, ly, drag)
        return info ~= nil
    end
    return nil
end

function Tree:getDropIndex(lx, ly, drag)
    local info = self:_getDropInfo(lx, ly, drag)
    self._dropInfo = info
    return info and info.row or nil
end

function Tree:onDrop(drag, gx, gy)
    local dtype = self.dragType or "row"
    if (self.reorderable or self.allowNodeDrop) and drag.type == dtype and drag.sourceIndex then
        local lx, ly = self:toLocal(gx, gy)
        local info = self._dropInfo or self:_getDropInfo(lx, ly, drag)
        self._dropInfo = nil
        if not info then return false end
        local sourceNode = drag.data or (drag.source and drag.source._rows and drag.source._rows[drag.sourceIndex])
        if not sourceNode then return false end
        return self:moveNode(sourceNode, info.parent, info.index)
    end
end

function Tree:drawDropIndicator(r, drag)
    local lx, ly = self:toLocal(drag.x, drag.y)
    local info = self._dropInfo or self:_getDropInfo(lx, ly, drag)
    if not info then return end

    local gx, gy = self:getGlobalPosition()
    local hh = self:headerHeight()
    local rh = self:getRowHeight()
    local cw = self:getContentWidth()
    local bw = Style.inset(self)
    local pad = self:getStyle("padding", 6)
    local indent = self:_indent()
    local accent = self:getStyle("focusColor", DEFAULT_ACCENT)

    if info.mode == "into" and info.row and not (info.index == 1 and info.node and info.node.expanded and hasChildren(info.node)) then
        local ry = gy + hh + (info.row - 1) * rh - self.scroll
        local viewH = self:getViewHeight()
        if ry + rh >= gy + hh and ry <= gy + hh + viewH then
            r:rect(gx + bw, ry, cw - 2 * bw, rh, { accent[1], accent[2], accent[3], 0.25 })
            r:border(gx + bw, ry, cw - 2 * bw, rh, accent, 1)
        end
    else
        local lineRow = info.row or (self:rowCount() + 1)
        if info.mode == "after" and info.row then lineRow = info.row + 1 end
        if info.mode == "after_all" then lineRow = self:rowCount() + 1 end
        if info.mode == "into" and info.index == 1 and info.row then lineRow = info.row + 1 end
        local iy = gy + hh + (lineRow - 1) * rh - self.scroll
        local minY = gy + hh
        local maxY = gy + hh + self:getViewHeight() - 2
        iy = math.max(minY, math.min(maxY, iy))

        local depth = 0
        if info.parent then
            depth = (self._depth[info.parent] or 0) + 1
        end
        local ix = gx + pad + depth * indent
        local iw = (gx + cw - bw) - ix
        r:rect(ix, math.floor(iy) - 1, math.max(20, iw), 2, accent)
    end
end

---@param node GUI.TreeNode
---@param expanded boolean
---@return boolean changed
function Tree:setExpanded(node, expanded)
    expanded = expanded and hasChildren(node) or false
    if (node.expanded or false) == expanded then return false end
    node.expanded = expanded
    -- if the current row will be hidden, the selection moves to the collapsed node
    local moveTo
    if not expanded then
        local c = self.cursor
        while c do
            c = self._parent[c]
            if c == node then moveTo = node break end
        end
    end
    if moveTo then
        -- changes the selection before the refresh, so as not to emit an intermediate "change" with no selection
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

--- Returns local bounding box `(x, y, w, h)` of the icon for row `i`, or nil if row has no icon.
---@param i integer
---@return number|nil x
---@return number|nil y
---@return number|nil w
---@return number|nil h
function Tree:getNodeIconBounds(i)
    local node = self._rows[i]
    if not node or not node.icon then return nil end
    local is = Icons.size(node.icon)
    if is == 0 then is = self:getStyle("iconSize", 16) end
    local pad = self:getStyle("padding", 6)
    local indent = self:_indent()
    local hh = self:headerHeight()
    local rh = self:getRowHeight()
    local nx = pad + (self._depth[node] or 0) * indent - self.scrollX
    local ix = nx + indent
    local iy = hh + (i - 1) * rh - self.scroll + (rh - is) / 2
    return ix, iy, is, is
end

--- Checks whether local coordinates `(lx, ly)` hit row `i`'s icon.
---@param i integer
---@param lx number
---@param ly number
---@return boolean
function Tree:isIconHit(i, lx, ly)
    local ix, iy, iw, ih = self:getNodeIconBounds(i)
    if not ix then return false end
    local m = 2
    return lx >= ix - m and lx <= ix + iw + m and ly >= iy - m and ly <= iy + ih + m
end

-- Clicking the arrow toggles expansion; clicking the icon triggers icon callbacks.
function Tree:onRowMouseDown(i, ev)
    local node = self._rows[i]
    local pad = self:getStyle("padding", 6)
    local indent = self:_indent()
    local ax = pad + (self._depth[node] or 0) * indent - self.scrollX
    if hasChildren(node) and ev.lx >= ax - 2 and ev.lx < ax + indent then
        self:toggle(node)
        return true
    end

    if self:isIconHit(i, ev.lx, ev.ly) then
        local evData = {
            target = self,
            node = node,
            index = i,
            icon = node.icon,
            button = ev.button,
            lx = ev.lx,
            ly = ev.ly,
            x = ev.x,
            y = ev.y,
        }
        local handled = false
        local resNode, resTree
        if type(node.onIconClick) == "function" then
            resNode = node.onIconClick(node, i, self, evData)
            handled = true
        elseif type(node.onClickIcon) == "function" then
            resNode = node.onClickIcon(node, i, self, evData)
            handled = true
        end
        if type(self.onIconClick) == "function" then
            resTree = self:onIconClick(node, i, evData)
            handled = true
        elseif type(self.onNodeIconClick) == "function" then
            resTree = self:onNodeIconClick(node, i, evData)
            handled = true
        end
        local iconEv = self:emit("iconclick", evData)
        local hasListeners = self._listeners and self._listeners.iconclick and #self._listeners.iconclick > 0
        if iconEv.defaultPrevented or handled or hasListeners then
            local ctx = self:getContext()
            if ctx and ctx.dnd and ctx.dnd.pending and ctx.dnd.pending.source == self then
                ctx.dnd.pending = nil
            end
            if resNode == false or resTree == false or self.selectOnIconClick == true then
                return false
            end
            return true
        end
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
        -- image arrows (style `arrowSkin`/`arrowCollapsedSkin`), with a text fallback
        local prop = node.expanded and "arrowSkin" or "arrowCollapsedSkin"
        -- `arrowPaint` painter (from the theme; info.expanded) or skin; otherwise, text
        arrowInfo.expanded = node.expanded and true or false
        if not Style.paint(self, r, "arrowPaint", nx, y, indent, h, arrowInfo)
            and not Style.drawIcon(self, r, prop, nx, y, indent, h) then
            Glyphs.draw(r, node.expanded and "down" or "right", nx, y, indent, h, fg)
        end
    end
    r:iconText(node.icon, tostring(node.text or ""), nx + indent, y, w - (nx - x) - indent - pad, h, "left", fg,
        font, nil, self:getStyle("iconGap", 4))
end

return Tree
