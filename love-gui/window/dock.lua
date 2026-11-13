-- Window Docking System: binary split tree (DockNode) for edge/workspace docking,
-- automatic tab grouping (both docked and floating), interactive splitters, and
-- visual drop-zone previews (Blender / Godot / VS Code style).
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")
local Element = require(base .. ".core.element")
local Style = require(base .. ".render.style")

local Dock = {}

local SPLIT_SIZE = 5       -- thickness of the splitter bar in px
local EDGE_MARGIN = 24     -- distance from screen borders to trigger root edge docking
local COMPASS_SIZE = 26    -- size of each dock compass indicator box
local MIN_NODE_SIZE = 60   -- minimum width/height of a split branch in px

local function setCursor(name)
    if not (love and love.mouse and love.mouse.setCursor) then return end
    pcall(function()
        love.mouse.setCursor(name and love.mouse.getSystemCursor(name) or nil)
    end)
end

---------------------------------------------------------------------------
-- DockSplitter: interactive divider between two split DockNodes
---------------------------------------------------------------------------

---@class GUI.DockSplitter : GUI.Widget
---@field manager GUI.WindowManager
---@field node GUI.DockNode
local DockSplitter = Widget:extend()
DockSplitter.styleName = "splitter"
DockSplitter.isDockSplitter = true

function DockSplitter:create(props)
    local el = Widget.create(self, props)
    el.focusable = false
    -- Ensure workspace is non-nil so Element:draw, update and hit-testing always evaluate isInCurrentWorkspace
    el.workspace = el.workspace or "dock_splitter"
    return el
end

local function nodeHasWsWindow(n)
    if not n then return false end
    if n.kind == "tabs" then
        for _, w in ipairs(n.windows) do
            if not w._destroyed and w:isInCurrentWorkspace() then return true end
        end
        return false
    elseif n.kind == "split" then
        return nodeHasWsWindow(n.first) or nodeHasWsWindow(n.second)
    end
    return false
end

--- A dock splitter is only active in workspaces where both split sides have visible windows.
function DockSplitter:isInCurrentWorkspace()
    local node = self.node
    if not node or node.kind ~= "split" then return false end
    return nodeHasWsWindow(node.first) and nodeHasWsWindow(node.second)
end

function DockSplitter:handleEvent(ev)
    if not self:isInCurrentWorkspace() then return end
    local t = ev.type
    local node = self.node
    if not node or node.kind ~= "split" then return end
    local horiz = node.direction == "horizontal"
    if t == "mousedown" and ev.button == 1 then
        self.dragging = true
        self._startX, self._startY = ev.x, ev.y
        self._startRatio = node.ratio
        self:captureMouse()
        ev:stopPropagation()
    elseif t == "mousemove" and self.dragging then
        local total = horiz and (node.w - SPLIT_SIZE) or (node.h - SPLIT_SIZE)
        if total > 0 then
            local delta = horiz and (ev.x - self._startX) or (ev.y - self._startY)
            local minRatio = math.min(0.45, MIN_NODE_SIZE / math.max(1, total))
            local r = self._startRatio + delta / total
            node.ratio = math.max(minRatio, math.min(1 - minRatio, r))
            if self.manager then
                self.manager:_layoutDock()
                self.manager:emit("dockchange")
            end
        end
    elseif t == "mouseup" and ev.button == 1 and self.dragging then
        self.dragging = false
        self:releaseMouse()
        if not self:containsGlobalPoint(ev.x, ev.y) then setCursor(nil) end
    elseif t == "mouseenter" then
        setCursor(horiz and "sizewe" or "sizens")
    elseif t == "mouseleave" and not self.dragging then
        setCursor(nil)
    end
end

function DockSplitter:drawSelf(r, x, y)
    -- `paint` (theme): the theme draws the bar itself (e.g. flat face color instead of the border line)
    if Style.paint(self, r, "paint", x, y, self.w, self.h) then return end
    local ctx = self:getContext()
    local theme = ctx and ctx.theme
    local hovered = self.dragging or (ctx and ctx.input.hovered == self)
    local color
    if hovered then
        color = (theme and theme:color("accent")) or { 0.25, 0.46, 0.85, 1 }
    else
        color = (theme and theme:color("border")) or { 0.28, 0.3, 0.35, 1 }
    end
    r:rect(x, y, self.w, self.h, color)
end

function DockSplitter:onDestroy()
    if self.dragging then setCursor(nil) end
end

Dock.Splitter = DockSplitter

---------------------------------------------------------------------------
-- DockNode: node in the dock tree or a floating tab group
---------------------------------------------------------------------------

---@alias GUI.DockSide "left"|"right"|"top"|"bottom"|"center"|"tab"

---A node in the dock tree (`kind = "empty" | "tabs" | "split"`) or a floating tab group (`floating = true`).
---@class GUI.DockNode
---@field kind "empty"|"tabs"|"split"
---@field manager GUI.WindowManager
---@field parent GUI.DockNode|nil
---@field floating boolean
---@field x number
---@field y number
---@field w number
---@field h number
---@field windows GUI.Window[]
---@field active integer|nil
---@field direction "horizontal"|"vertical"|nil
---@field ratio number|nil
---@field first GUI.DockNode|nil
---@field second GUI.DockNode|nil
---@field splitter GUI.DockSplitter|nil
---@field headerScroll number
local DockNode = {}
DockNode.__index = DockNode

---@param props? table
---@return GUI.DockNode
function DockNode.new(props)
    ---@type GUI.DockNode
    local self = setmetatable({
        kind = "empty",
        manager = nil,
        parent = nil,
        floating = false,
        x = 0, y = 0, w = 0, h = 0,
        windows = {},
        active = nil,
        direction = nil,
        ratio = 0.5,
        first = nil,
        second = nil,
        splitter = nil,
        headerScroll = 0,
    }, DockNode)
    if props then
        for k, v in pairs(props) do self[k] = v end
    end
    return self
end

---@return GUI.Window|nil
function DockNode:getActiveWindow()
    return self.active and self.windows[self.active] or nil
end

---@param win GUI.Window
---@return integer|nil
function DockNode:indexOf(win)
    for i, w in ipairs(self.windows) do
        if w == win then return i end
    end
    return nil
end

---Adds `win` to this `"tabs"` node and selects it.
---@param win GUI.Window
---@param index? integer
function DockNode:addWindow(win, index)
    self.kind = "tabs"
    index = index or (#self.windows + 1)
    index = math.max(1, math.min(index, #self.windows + 1))
    table.insert(self.windows, index, win)
    win._dockNode = self
    self:selectTab(index)
end

---Selects tab `index` (`1..#self.windows`), showing its window and hiding the other tabs in the group.
---@param index integer
---@return GUI.Window|nil
function DockNode:selectTab(index)
    local n = #self.windows
    if n == 0 then
        self.active = nil
        return nil
    end
    index = math.max(1, math.min(index, n))
    self.active = index
    local activeWin = self.windows[index]
    for i, w in ipairs(self.windows) do
        if not w._destroyed then
            local isAct = (i == index)
            if self.w > 0 and self.h > 0 then
                w:_setBounds(self.x, self.y, self.w, self.h)
            end
            w.visible = isAct
            w:_refresh()
            w:invalidateLayout()
        end
    end
    if self.manager and activeWin and not activeWin._destroyed then
        self.manager:activate(activeWin)
    end
    return activeWin
end

---Reorders tab `from` to `to` within `self.windows`.
---@param from integer
---@param to integer
---@return boolean moved
function DockNode:moveTab(from, to)
    local n = #self.windows
    if not from or not to or from < 1 or from > n then return false end
    to = math.max(1, math.min(to, n))
    if from == to then return false end
    local actWin = self:getActiveWindow()
    local w = table.remove(self.windows, from)
    table.insert(self.windows, to, w)
    if actWin then
        self.active = self:indexOf(actWin)
    end
    if actWin and not actWin._destroyed then
        actWin:invalidateLayout()
    end
    if self.manager then
        self.manager:emit("dockchange")
    end
    return true
end

---Updates the floating group's bounds when its active window is moved or resized.
---@param win GUI.Window
function DockNode:syncFromActive(win)
    if not self.floating then return end
    self.x, self.y, self.w, self.h = win.x, win.y, win.w, win.h
    for _, w in ipairs(self.windows) do
        if w ~= win and not w._destroyed then
            w:_setBounds(self.x, self.y, self.w, self.h)
        end
    end
end

-- Copies all fields of `other` into `self` (used when splitting or collapsing a node in-place).
function DockNode:_copyFrom(other)
    self.kind = other.kind
    self.windows = other.windows
    self.active = other.active
    self.direction = other.direction
    self.ratio = other.ratio
    self.first = other.first
    self.second = other.second
    self.splitter = other.splitter
    self.headerScroll = other.headerScroll or 0
    for _, w in ipairs(self.windows) do
        w._dockNode = self
    end
    if self.first then self.first.parent = self end
    if self.second then self.second.parent = self end
    if self.splitter then self.splitter.node = self end
end

---@return boolean hasDockedWindows
function DockNode:hasWindows()
    if self.kind == "tabs" then return #self.windows > 0 end
    if self.kind == "split" then
        return (self.first and self.first:hasWindows()) or (self.second and self.second:hasWindows()) or false
    end
    return false
end

---@return GUI.DockNode|nil
function DockNode:findEmpty()
    if self.kind == "empty" then return self end
    if self.kind == "split" then
        return (self.first and self.first:findEmpty()) or (self.second and self.second:findEmpty())
    end
    return nil
end

---@return GUI.DockNode|nil
function DockNode:findFirstTabs()
    if self.kind == "tabs" then return self end
    if self.kind == "split" then
        return (self.first and self.first:findFirstTabs()) or (self.second and self.second:findFirstTabs())
    end
    return nil
end

Dock.Node = DockNode

---------------------------------------------------------------------------
-- Tree layout & manipulation helpers (attached to WindowManager)
---------------------------------------------------------------------------

-- Recursively positions dock nodes and their windows/splitters inside `(x, y, w, h)`.
local function layoutNode(node, x, y, w, h)
    if not node then return end
    node.x, node.y, node.w, node.h = x, y, w, h
    if node.kind == "split" then
        local horiz = node.direction == "horizontal"
        local sp = SPLIT_SIZE
        if horiz then
            local avail = math.max(0, w - sp)
            local w1 = math.floor(avail * node.ratio)
            local w2 = avail - w1
            if node.splitter then
                node.splitter.visible = true
                node.splitter:_setBounds(x + w1, y, sp, h)
            end
            layoutNode(node.first, x, y, w1, h)
            layoutNode(node.second, x + w1 + sp, y, w2, h)
        else
            local avail = math.max(0, h - sp)
            local h1 = math.floor(avail * node.ratio)
            local h2 = avail - h1
            if node.splitter then
                node.splitter.visible = true
                node.splitter:_setBounds(x, y + h1, w, sp)
            end
            layoutNode(node.first, x, y, w, h1)
            layoutNode(node.second, x, y + h1 + sp, w, h2)
        end
    elseif node.kind == "tabs" then
        local n = #node.windows
        if n > 0 then
            node.active = math.max(1, math.min(node.active or 1, n))
            for i, win in ipairs(node.windows) do
                if not win._destroyed then
                    local isAct = (i == node.active)
                    local changed = (win.visible ~= isAct or win.x ~= x or win.y ~= y or win.w ~= w or win.h ~= h)
                    win.visible = isAct
                    win:_setBounds(x, y, w, h)
                    if changed or win._layoutDirty then
                        win:_refresh()
                        win._layoutDirty = true
                        win:layout()
                    end
                end
            end
        end
    end
end

local function getDockArea(manager)
    local opt = manager.dockOptions or {}
    local x = opt.x or opt.left or 0
    local y = opt.y or opt.top or 0
    local w = opt.w or (manager.w - x - (opt.right or 0))
    local h = opt.h or (manager.h - y - (opt.bottom or 0))
    return x, y, math.max(0, w), math.max(0, h)
end

function Dock.layout(manager)
    if not manager.dockRoot then return end
    local x, y, w, h = getDockArea(manager)
    layoutNode(manager.dockRoot, x, y, w, h)
end

-- Splits `node` so a new leaf containing `win` sits on `side` ("left"|"right"|"top"|"bottom").
local function splitNode(manager, node, win, side, ratio)
    local existing = DockNode.new({ manager = manager, parent = node })
    existing:_copyFrom(node)

    local newLeaf = DockNode.new({
        kind = "tabs",
        manager = manager,
        parent = node,
    })

    local horiz = (side == "left" or side == "right")
    local defaultRatio = (existing.kind == "empty") and 0.28 or 0.5
    local r = ratio or defaultRatio
    r = math.max(0.1, math.min(0.9, r))

    node.kind = "split"
    node.windows = {}
    node.active = nil
    node.direction = horiz and "horizontal" or "vertical"

    if side == "left" or side == "top" then
        node.first = newLeaf
        node.second = existing
        node.ratio = r
    else
        node.first = existing
        node.second = newLeaf
        node.ratio = 1 - r
    end

    -- The splitter dynamically checks active windows on both sides via isInCurrentWorkspace.
    local splitter = DockSplitter.new({ manager = manager, node = node,
        workspace = win.workspace or "dock_splitter" })
    node.splitter = splitter
    Element.add(manager, splitter, 1)

    newLeaf:addWindow(win)
    return newLeaf
end

-- Removes `win` from its current `DockNode` without restoring floating bounds yet.
function Dock.detachWindow(manager, win)
    local node = win._dockNode
    if not node then return nil end
    local idx = node:indexOf(win)
    if idx then table.remove(node.windows, idx) end
    win._dockNode = nil

    if node.floating then
        if #node.windows == 1 then
            -- Dissolve single-window floating tab group back into a regular floating window.
            local rem = node.windows[1]
            node.windows = {}
            rem._dockNode = nil
            if not rem._destroyed then
                rem.visible = true
                rem:_setBounds(node.x, node.y, node.w, node.h)
                rem:_refresh()
                rem:invalidateLayout()
                if manager.active == win then manager:activate(rem) end
            end
        elseif #node.windows > 1 then
            if node.active and node.active > #node.windows then
                node.active = #node.windows
            end
            node:selectTab(node.active or 1)
        end
        return node
    end

    -- Edge/tree DockNode:
    if #node.windows > 0 then
        if node.active and idx and idx <= node.active then
            node.active = math.max(1, math.min(node.active, #node.windows))
        end
        node:selectTab(node.active or 1)
    else
        -- Collapse empty leaf in the dock tree.
        local p = node.parent
        if not p then
            node.kind = "empty"
            node.active = nil
        else
            local sibling = (p.first == node) and p.second or p.first
            if p.splitter and not p.splitter._destroyed then
                p.splitter:destroy()
            end
            p.splitter = nil
            if sibling then
                p:_copyFrom(sibling)
            else
                p.kind = "empty"
                p.windows = {}
                p.active = nil
                p.first, p.second = nil, nil
            end
            -- If collapsing left a split of two empty nodes, collapse that too.
            local cur = p
            while cur and cur.kind == "split" and cur.first and cur.second
                and cur.first.kind == "empty" and cur.second.kind == "empty" do
                if cur.splitter and not cur.splitter._destroyed then
                    cur.splitter:destroy()
                end
                cur.splitter = nil
                cur.kind = "empty"
                cur.first, cur.second = nil, nil
                cur = cur.parent
            end
        end
    end
    return node
end

---Docks `win` into `side` (`"left"|"right"|"top"|"bottom"|"center"|"tab"`), optionally relative to `target`
---(another `Window` or `DockNode`) with split `ratio` (`0.1..0.9`).
---@param manager GUI.WindowManager
---@param win GUI.Window
---@param side? GUI.DockSide
---@param target? GUI.Window|GUI.DockNode
---@param ratio? number
---@return GUI.DockNode|nil
function Dock.dockWindow(manager, win, side, target, ratio)
    if not win or win._destroyed or win.parent ~= manager then return nil end
    side = side or "left"
    manager:setDocking(true)

    if target == win then target = nil end

    -- Save normal floating bounds before the window is first docked.
    if not win:isDocked() then
        if win.state ~= "normal" then win:setState("normal") end
        win._dockNormal = { x = win.x, y = win.y, w = win.w, h = win.h }
    end

    Dock.detachWindow(manager, win)

    local root = manager.dockRoot
    local resultNode

    -- Resolve target Window -> DockNode when appropriate.
    local targetWin = (type(target) == "table" and target.titlebar) and target --[[@as GUI.Window]] or nil
    local targetNode = (type(target) == "table" and target.kind) and target --[[@as GUI.DockNode]]
        or (targetWin and targetWin._dockNode) or nil

    if side == "tab" or (side == "center" and (targetWin or (targetNode and targetNode.kind == "tabs"))) then
        if targetNode then
            targetNode:addWindow(win)
            resultNode = targetNode
        elseif targetWin and not targetWin._destroyed then
            -- Group two floating windows into a floating tabbed group.
            if targetWin.state ~= "normal" then targetWin:setState("normal") end
            targetWin._dockNormal = targetWin._dockNormal or {
                x = targetWin.x, y = targetWin.y, w = targetWin.w, h = targetWin.h,
            }
            local grp = DockNode.new({
                kind = "tabs",
                floating = true,
                manager = manager,
                x = targetWin.x, y = targetWin.y, w = targetWin.w, h = targetWin.h,
            })
            grp:addWindow(targetWin)
            grp:addWindow(win)
            resultNode = grp
        else
            local leaf = root:findFirstTabs() or root:findEmpty() or root
            leaf:addWindow(win)
            resultNode = leaf
        end
    elseif side == "center" then
        local node = targetNode or root:findEmpty() or root:findFirstTabs() or root
        if node.kind == "empty" or node.kind == "tabs" then
            node:addWindow(win)
            resultNode = node
        else
            resultNode = splitNode(manager, node, win, "right", ratio or 0.5)
        end
    else
        -- side is "left" | "right" | "top" | "bottom"
        if targetWin and not targetNode then
            -- Target was a standalone floating window: dock targetWin into center/empty first, then split it.
            local baseNode = root:findEmpty() or root
            if baseNode.kind == "empty" then
                targetWin._dockNormal = targetWin._dockNormal or {
                    x = targetWin.x, y = targetWin.y, w = targetWin.w, h = targetWin.h,
                }
                baseNode:addWindow(targetWin)
                targetNode = baseNode
            end
        end
        local nodeToSplit = (targetNode and not targetNode.floating and targetNode) or nil
        if not nodeToSplit then
            -- Docking to the screen's outer edge: split the empty central workspace (or root).
            nodeToSplit = root:findEmpty() or root
        end
        if nodeToSplit.kind == "empty" and not ratio and nodeToSplit == root and side == "center" then
            nodeToSplit:addWindow(win)
            resultNode = nodeToSplit
        else
            resultNode = splitNode(manager, nodeToSplit, win, side, ratio)
        end
    end

    Dock.layout(manager)
    manager:_orderDockLayer()
    manager:activate(win)
    win:emit("dock", { side = side, node = resultNode, target = target })
    manager:emit("dockchange")
    return resultNode
end

---Undocks `win` from its `DockNode` or floating tab group and restores it as a standalone floating window.
---@param manager GUI.WindowManager
---@param win GUI.Window
---@param x? number
---@param y? number
---@return boolean undocked
function Dock.undockWindow(manager, win, x, y)
    if not win or not win._dockNode then return false end
    local oldNode = Dock.detachWindow(manager, win)
    if not win._destroyed then
        local n = win._dockNormal
        local w = (n and n.w) or win.w
        local h = (n and n.h) or win.h
        local nx = x ~= nil and x or (n and n.x) or win.x
        local ny = y ~= nil and y or (n and n.y) or win.y
        win.visible = true
        win:setPosition(nx, ny)
        Element.setSize(win, w, h)
        win:_refresh()
        win:invalidateLayout()
    end
    Dock.layout(manager)
    manager:_orderDockLayer()
    if not win._destroyed then
        manager:activate(win)
        win:emit("undock", { node = oldNode })
    end
    manager:emit("dockchange")
    return true
end

---------------------------------------------------------------------------
-- Interactive Drop-Zone Detection & Overlay Drawing
---------------------------------------------------------------------------

-- Finds the topmost visible dockable window at local manager coords `(lx, ly)`, excluding ` dragWin`.
local function findTargetWindow(manager, dragWin, lx, ly)
    local ch = manager.children
    local dragNode = dragWin._dockNode
    for i = #ch, 1, -1 do
        local c = ch[i]
        if c ~= dragWin and c.visible and not c.isBackdrop and not c.isDockSplitter and c.titlebar then
            if not (c.isInCurrentWorkspace and not c:isInCurrentWorkspace()) then
                ---@cast c GUI.Window
                if c.dockable ~= false and not c:isModal() and (not dragNode or c._dockNode ~= dragNode) then
                    if lx >= c.x and ly >= c.y and lx < c.x + c.w and ly < c.y + c.h then
                        return c
                    end
                end
            end
        end
    end
    return nil
end

---Computes the drop zone at global `(gx, gy)` while dragging `dragWin`, or nil if over no zone.
---@param manager GUI.WindowManager
---@param dragWin GUI.Window
---@param gx number
---@param gy number
---@return table|nil zone
function Dock.detectDropZone(manager, dragWin, gx, gy)
    if not manager.docking or dragWin.dockable == false or dragWin:isModal() then return nil end
    local lx, ly = manager:toLocal(gx, gy)
    local dx, dy, dw, dh = getDockArea(manager)
    if lx < dx or ly < dy or lx >= dx + dw or ly >= dy + dh then return nil end

    -- 1. Screen outer edges: dock to root ("left", "right", "top", "bottom").
    if lx < dx + EDGE_MARGIN then
        local pw = math.floor(dw * 0.28)
        return { side = "left", target = nil, rect = { x = dx, y = dy, w = pw, h = dh } }
    elseif lx >= dx + dw - EDGE_MARGIN then
        local pw = math.floor(dw * 0.28)
        return { side = "right", target = nil, rect = { x = dx + dw - pw, y = dy, w = pw, h = dh } }
    elseif ly < dy + EDGE_MARGIN then
        local ph = math.floor(dh * 0.28)
        return { side = "top", target = nil, rect = { x = dx, y = dy, w = dw, h = ph } }
    elseif ly >= dy + dh - EDGE_MARGIN then
        local ph = math.floor(dh * 0.28)
        return { side = "bottom", target = nil, rect = { x = dx, y = dy + dh - ph, w = dw, h = ph } }
    end

    -- 2. Target window under cursor (tab grouping or panel split).
    local targetWin = findTargetWindow(manager, dragWin, lx, ly)
    if targetWin then
        local tx, ty, tw, th = targetWin.x, targetWin.y, targetWin.w, targetWin.h
        local barH = targetWin:getBarHeight() + targetWin:getStyle("borderWidth", 0)
        -- Hovering over the titlebar/tab-bar -> group as a tab!
        if ly >= ty and ly < ty + barH + 4 then
            return { side = "tab", target = targetWin, rect = { x = tx, y = ty, w = tw, h = th } }
        end
        -- Compass in the center of the target window:
        local cx, cy = tx + tw * 0.5, ty + barH + (th - barH) * 0.5
        local hs = COMPASS_SIZE * 0.5
        local step = COMPASS_SIZE + 4
        if math.abs(lx - cx) <= hs and math.abs(ly - cy) <= hs then
            return { side = "tab", target = targetWin, rect = { x = tx, y = ty, w = tw, h = th } }
        elseif math.abs(lx - (cx - step)) <= hs and math.abs(ly - cy) <= hs then
            return { side = "left", target = targetWin, rect = { x = tx, y = ty, w = math.floor(tw * 0.5), h = th } }
        elseif math.abs(lx - (cx + step)) <= hs and math.abs(ly - cy) <= hs then
            local hw = math.floor(tw * 0.5)
            return { side = "right", target = targetWin, rect = { x = tx + hw, y = ty, w = tw - hw, h = th } }
        elseif math.abs(lx - cx) <= hs and math.abs(ly - (cy - step)) <= hs then
            return { side = "top", target = targetWin, rect = { x = tx, y = ty, w = tw, h = math.floor(th * 0.5) } }
        elseif math.abs(lx - cx) <= hs and math.abs(ly - (cy + step)) <= hs then
            local hh = math.floor(th * 0.5)
            return { side = "bottom", target = targetWin, rect = { x = tx, y = ty + hh, w = tw, h = th - hh } }
        end
    end

    -- 3. Center of an empty dock workspace node:
    local empty = manager.dockRoot and manager.dockRoot:findEmpty()
    if empty and manager.dockRoot:hasWindows() and empty.w > 0 and empty.h > 0 then
        if lx >= empty.x and ly >= empty.y and lx < empty.x + empty.w and ly < empty.y + empty.h then
            local cx, cy = empty.x + empty.w * 0.5, empty.y + empty.h * 0.5
            if math.abs(lx - cx) <= COMPASS_SIZE and math.abs(ly - cy) <= COMPASS_SIZE then
                return {
                    side = "center",
                    target = empty,
                    rect = { x = empty.x, y = empty.y, w = empty.w, h = empty.h },
                }
            end
        end
    end

    return nil
end

local function drawGuideBox(r, x, y, size, active, accent, bg, border)
    local fill = active and { accent[1], accent[2], accent[3], 0.85 } or { bg[1], bg[2], bg[3], 0.82 }
    r:rect(x, y, size, size, fill, 3)
    r:border(x, y, size, size, active and accent or border, 1, 3)
end

---Draws dock guides and the drop-zone preview overlay while dragging a dockable window.
---@param manager GUI.WindowManager
---@param r GUI.Renderer
---@param ox number
---@param oy number
function Dock.drawOverlay(manager, r, ox, oy)
    local dragWin = manager._draggingWindow
    if not dragWin or not manager.docking or dragWin.dockable == false then return end

    local ctx = manager:getContext()
    local theme = ctx and ctx.theme
    local accent = (theme and theme:color("accent")) or { 0.25, 0.46, 0.85, 1 }
    local bg = (theme and theme:color("surfaceAlt")) or { 0.14, 0.15, 0.18, 1 }
    local border = (theme and theme:color("border")) or { 0.35, 0.37, 0.42, 1 }

    local zone = manager._dockZone
    -- 1. Preview rectangle of the active drop zone.
    if zone and zone.rect then
        local rc = zone.rect
        r:rect(ox + rc.x, oy + rc.y, rc.w, rc.h, { accent[1], accent[2], accent[3], 0.26 })
        r:border(ox + rc.x, oy + rc.y, rc.w, rc.h, { accent[1], accent[2], accent[3], 0.9 }, 2, 0)
    end

    -- 2. Outer edge guide pills.
    local s = COMPASS_SIZE
    local hs = math.floor(s * 0.5)
    local dx, dy, dw, dh = getDockArea(manager)
    drawGuideBox(r, ox + dx + 4, oy + dy + math.floor(dh * 0.5) - hs, s, zone and not zone.target and zone.side == "left", accent, bg, border)
    drawGuideBox(r, ox + dx + dw - s - 4, oy + dy + math.floor(dh * 0.5) - hs, s, zone and not zone.target and zone.side == "right", accent, bg, border)
    drawGuideBox(r, ox + dx + math.floor(dw * 0.5) - hs, oy + dy + 4, s, zone and not zone.target and zone.side == "top", accent, bg, border)
    drawGuideBox(r, ox + dx + math.floor(dw * 0.5) - hs, oy + dy + dh - s - 4, s, zone and not zone.target and zone.side == "bottom", accent, bg, border)

    -- 3. Compass over the hovered target window (if any).
    local mx, my = ctx and ctx.input.mx, ctx and ctx.input.my
    if mx and my then
        local lx, ly = manager:toLocal(mx, my)
        local targetWin = findTargetWindow(manager, dragWin, lx, ly)
        if targetWin then
            local barH = targetWin:getBarHeight() + targetWin:getStyle("borderWidth", 0)
            local cx = ox + math.floor(targetWin.x + targetWin.w * 0.5)
            local cy = oy + math.floor(targetWin.y + barH + (targetWin.h - barH) * 0.5)
            local step = s + 4
            local isT = zone and zone.target == targetWin
            drawGuideBox(r, cx - hs, cy - hs, s, isT and zone.side == "tab", accent, bg, border)
            drawGuideBox(r, cx - hs - step, cy - hs, s, isT and zone.side == "left", accent, bg, border)
            drawGuideBox(r, cx - hs + step, cy - hs, s, isT and zone.side == "right", accent, bg, border)
            drawGuideBox(r, cx - hs, cy - hs - step, s, isT and zone.side == "top", accent, bg, border)
            drawGuideBox(r, cx - hs, cy - hs + step, s, isT and zone.side == "bottom", accent, bg, border)
        end
    end
end

return Dock
