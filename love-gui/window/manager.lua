-- WindowManager: owner of the windows' visual order (the last child is the front window) and
-- of the active window. It is transparent to the mouse (hittable = false) and follows its parent's size.
-- Created on demand by `ctx:getWindowManager()` and placed above the root's existing
-- children; elements added to the root later (e.g. tooltips) sit above the windows.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")
local Window = require(prefix .. ".window")
local Backdrop = require(prefix .. ".backdrop")
local Dock = require(prefix .. ".dock")
local Navigation = require(base .. ".accessibility.navigation")

---Owner of the windows' visual order, docking workspace, and active window (`ctx:getWindowManager()`).
---@class GUI.WindowManager : GUI.Widget
---@field new fun(props?: GUI.ElementProps): GUI.WindowManager
---@field isWindowManager boolean
---@field docking boolean
---@field dockRoot GUI.DockNode
local Manager = Widget:extend()
Manager.isWindowManager = true

function Manager:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    el.workspace = props and props.workspace or nil
    el.modals = {} -- stack of { win, backdrop, prevFocus }; the last one is the active modal
    el.docking = el.docking or false
    el.dockRoot = Dock.Node.new({ kind = "empty", manager = el })
    el._draggingWindow = nil
    el._dockZone = nil
    return el
end

--- Returns the active workspace ID.
---@return any
function Manager:getWorkspace()
    if self.workspace ~= nil then
        return self.workspace
    end
    local ctx = self:getContext()
    if ctx and ctx.workspace ~= nil then
        return ctx.workspace
    end
    local G = package.loaded[base .. ".gui"] or package.loaded[base]
    if G and G.getWorkspace then return G.getWorkspace() end
    return (G and G.workspace) or 1
end

--- Sets the active workspace ID.
---@param id any
---@return self
function Manager:setWorkspace(id)
    if self.workspace == id then return self end
    self.workspace = id
    local ctx = self:getContext()
    if ctx then ctx.workspace = id end

    local act = self:getActive()
    if act and act.isInCurrentWorkspace and not act:isInCurrentWorkspace() then
        self:_setActive(nil)
        local nxt = self:getModal() or self:getTopWindow()
        if nxt then
            self:activate(nxt)
        end
    end

    if ctx then
        ctx.needsLayout = true
        if ctx.focus and ctx.focus.focused and not ctx.focus.focused:isShown() then
            ctx.focus:clear()
        end
    end
    return self
end

--- Enables or disables interactive window docking on this manager.
---@param enabled? boolean
---@param opts? table
---@return self
function Manager:setDocking(enabled, opts)
    self.docking = (enabled ~= false)
    if type(opts) == "table" then
        self.dockOptions = opts
    end
    return self
end

--- Docks `win` into `side` (`"left"|"right"|"top"|"bottom"|"center"|"tab"`), optionally relative to `target`
--- (another `Window` or `DockNode`) with split `ratio` (`0.1..0.9`).
---@param win GUI.Window
---@param side? GUI.DockSide
---@param target? GUI.Window|GUI.DockNode
---@param ratio? number
---@return GUI.DockNode|nil
function Manager:dock(win, side, target, ratio)
    return Dock.dockWindow(self, win, side, target, ratio)
end

--- Undocks `win` from its dock node or floating tab group and restores it as a standalone floating window.
---@param win GUI.Window
---@param x? number
---@param y? number
---@return boolean undocked
function Manager:undock(win, x, y)
    return Dock.undockWindow(self, win, x, y)
end

function Manager:_layoutDock()
    if self.dockRoot and self.dockRoot:hasWindows() then
        Dock.layout(self)
    end
end

-- Keeps edge-docked windows, splitters, normal floating windows, alwaysOnTop windows, and modals in correct order.
function Manager:_orderLayers()
    local ch = self.children
    if #ch <= 1 then return end
    local docked, splitters, normal, onTop = {}, {}, {}, {}
    for i = 1, #ch do
        local c = ch[i]
        if c.isBackdrop then
            -- handled by _raiseModals
        elseif c.isDockSplitter then
            splitters[#splitters + 1] = c
        elseif c.isEdgeDocked and c:isEdgeDocked() then
            docked[#docked + 1] = c
        elseif c.isWindow and c.alwaysOnTop then
            onTop[#onTop + 1] = c
        else
            normal[#normal + 1] = c
        end
    end
    local idx = 0
    for i = 1, #docked do idx = idx + 1; ch[idx] = docked[i] end
    for i = 1, #splitters do idx = idx + 1; ch[idx] = splitters[i] end
    for i = 1, #normal do idx = idx + 1; ch[idx] = normal[i] end
    for i = 1, #onTop do idx = idx + 1; ch[idx] = onTop[i] end
    for i = idx + 1, #ch do ch[i] = nil end
    if #self.modals > 0 then
        self:_raiseModals()
    end
end

Manager._orderDockLayer = Manager._orderLayers

function Manager:updateSelf()
    local p = self.parent
    if p and (self.w ~= p.w or self.h ~= p.h) then
        self:setSize(p.w, p.h)
        for _, win in ipairs(self.children) do
            if win._fitToManager then win:_fitToManager() end
        end
        self:_layoutDock()
    end
    for _, m in ipairs(self.modals) do
        local wsActive = not m.win.isInCurrentWorkspace or m.win:isInCurrentWorkspace()
        m.backdrop.visible = m.win.visible and wsActive -- hiding the modal window hides the veil
    end
end

function Manager:layoutSelf()
    local p = self.parent
    if p and (self.w ~= p.w or self.h ~= p.h) then
        self.w, self.h = p.w, p.h
        for _, win in ipairs(self.children) do
            if win._fitToManager then win:_fitToManager() end
        end
    end
    self:_layoutDock()
end

function Manager:drawOver(r, x, y)
    if self._draggingWindow and self.docking then
        Dock.drawOverlay(self, r, x, y)
    end
end

--- Creates a window (Window props), adds it on top and activates it.
---@param props? GUI.WindowProps
---@return GUI.Window
function Manager:createWindow(props)
    local dockSide = props and props.dock or nil
    local dockTarget = props and props.dockTarget or nil
    local dockRatio = props and props.dockRatio or nil
    if props and (props.dockable or dockSide) then
        self:setDocking(true)
    end
    local winProps = props
    if props and props.workspace == nil then
        winProps = {}
        for k, v in pairs(props) do winProps[k] = v end
        winProps.workspace = self:getWorkspace()
    elseif not props then
        winProps = { workspace = self:getWorkspace() }
    end
    local win = Window.new(winProps)
    self:add(win)
    if dockSide then
        self:dock(win, dockSide, dockTarget, dockRatio)
    elseif win.modal then
        win.modal = nil
        self:showModal(win)
    elseif #self.modals > 0 then
        self:_raiseModals() -- new windows do not go over an open modal
    else
        self:activate(win)
    end
    self:_orderLayers()
    return win
end

--- Topmost open modal, or nil.
---@return GUI.Window|nil
function Manager:getModal()
    local top = self.modals[#self.modals]
    return top and top.win or nil
end

function Manager:_raiseModals()
    for _, m in ipairs(self.modals) do
        self:add(m.backdrop)
        self:add(m.win)
    end
end

--- Makes `win` modal: a veil blocks the mouse on the windows behind, the window goes to the front,
--- becomes active and receives keyboard focus (the previous focus returns when it stops being modal).
--- Extra window events: "outsideclick" (click on the veil).
---@param win GUI.Window
---@return boolean
function Manager:showModal(win)
    if win.parent ~= self or win._destroyed or win.modalEntry then return false end
    if win.isInCurrentWorkspace and not win:isInCurrentWorkspace() then return false end
    if win:isDocked() then self:undock(win) end
    local backdrop = Backdrop.new({ window = win, w = self.w, h = self.h })
    local ctx = self:getContext()
    local entry = { win = win, backdrop = backdrop, prevFocus = ctx and ctx.focus.focused }
    self.modals[#self.modals + 1] = entry
    win.modalEntry = entry
    win.visible = true
    self:_raiseModals()
    self:activate(win)
    if ctx then
        local list = Navigation.order(win)
        if not ctx.focus:set(list[1]) then ctx.focus:clear() end
    end
    return true
end

--- Removes the modal nature of `win` (the window stays open). Returns true if it was modal.
---@param win GUI.Window
---@return boolean
function Manager:hideModal(win)
    local entry = win.modalEntry
    if not entry then return false end
    win.modalEntry = nil
    for i, m in ipairs(self.modals) do
        if m == entry then table.remove(self.modals, i) break end
    end
    entry.backdrop:destroy()
    local ctx = self:getContext()
    local prev = entry.prevFocus
    if ctx and not win._destroyed and ctx.focus.focused and ctx.focus.focused:isDescendantOf(win) then
        if not (prev and not prev._destroyed and ctx.focus:set(prev)) then ctx.focus:clear() end
    elseif ctx and ctx.focus.focused == nil and prev and not prev._destroyed then
        ctx.focus:set(prev)
    end
    return true
end

--- Active window, or nil.
---@return GUI.Window|nil
function Manager:getActive()
    local a = self.active
    if a and (a._destroyed or a.parent ~= self) then
        self.active = nil
        return nil
    end
    return a
end

function Manager:_setActive(win)
    local old = self:getActive()
    if old == win then return end
    self.active = win
    if old then
        old.active = false
        old.titlebar.checked = false
        old:emit("deactivate")
    end
    if win then
        win.active = true
        win.titlebar.checked = true
        win:emit("activate")
    end
end

--- Activates `win` and brings it to the front.
---@param win GUI.Window
function Manager:activate(win)
    if win.parent ~= self or win._destroyed or not win.visible then return false end
    if win.isInCurrentWorkspace and not win:isInCurrentWorkspace() then return false end
    local modal = self:getModal()
    if modal and win ~= modal then return false end -- with a modal open, only it can be activated
    if win:isEdgeDocked() then
        self:_orderLayers()
    elseif win._dockNode and win._dockNode.floating then
        for _, w in ipairs(win._dockNode.windows) do
            if w ~= win and not w._destroyed then w:bringToFront() end
        end
        win:bringToFront()
        self:_orderLayers()
    else
        win:bringToFront()
        self:_orderLayers()
    end
    self:_setActive(win)
    return true
end

--- Frontmost visible window, excluding `except`.
---@param except? GUI.Window
---@return GUI.Window|nil
function Manager:getTopWindow(except)
    local ch = self.children
    for i = #ch, 1, -1 do
        local c = ch[i]
        if c ~= except and c.visible and not c.isBackdrop and not c.isDockSplitter then
            if not (c.isInCurrentWorkspace and not c:isInCurrentWorkspace()) then
                return c --[[@as GUI.Window]]
            end
        end
    end
    return nil
end


-- Called by Window:onDestroy: detaches from any dock node and passes activation to the frontmost remaining window.
function Manager:_windowGone(win)
    self:hideModal(win)
    if self._draggingWindow == win then
        self._draggingWindow = nil
        self._dockZone = nil
    end
    if win._dockNode then
        Dock.detachWindow(self, win)
        self:_layoutDock()
        self:_orderDockLayer()
    end
    if self.active == win then
        self.active = nil
        win.active = false
        local nxt = self:getModal() or self:getTopWindow(win)
        if nxt then self:_setActive(nxt) end
    end
end

return Manager
