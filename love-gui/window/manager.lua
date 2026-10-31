-- WindowManager: owner of the windows' visual order (the last child is the front window) and
-- of the active window. It is transparent to the mouse (hittable = false) and follows its parent's size.
-- Created on demand by `ctx:getWindowManager()` and placed above the root's existing
-- children; elements added to the root later (e.g. tooltips) sit above the windows.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")
local Window = require(prefix .. ".window")
local Backdrop = require(prefix .. ".backdrop")
local Navigation = require(base .. ".accessibility.navigation")

---Owner of the windows' visual order and of the active window (`ctx:getWindowManager()`).
---@class GUI.WindowManager : GUI.Widget
---@field new fun(props?: GUI.ElementProps): GUI.WindowManager
---@field isWindowManager boolean
local Manager = Widget:extend()
Manager.isWindowManager = true

function Manager:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    el.modals = {} -- stack of { win, backdrop, prevFocus }; the last one is the active modal
    return el
end

function Manager:updateSelf()
    local p = self.parent
    if p and (self.w ~= p.w or self.h ~= p.h) then
        self:setSize(p.w, p.h)
        for _, win in ipairs(self.children) do
            if win._fitToManager then win:_fitToManager() end
        end
    end
    for _, m in ipairs(self.modals) do
        m.backdrop.visible = m.win.visible -- hiding the modal window hides the veil
    end
end

--- Creates a window (Window props), adds it on top and activates it.
---@param props? GUI.WindowProps
---@return GUI.Window
function Manager:createWindow(props)
    local win = Window.new(props)
    self:add(win)
    if win.modal then
        win.modal = nil
        self:showModal(win)
    elseif #self.modals > 0 then
        self:_raiseModals() -- new windows do not go over an open modal
    else
        self:activate(win)
    end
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
    local modal = self:getModal()
    if modal and win ~= modal then return false end -- with a modal open, only it can be activated
    win:bringToFront()
    self:_setActive(win)
    return true
end

--- Frontmost visible window, excluding `except`.
---@param except? GUI.Window
---@return GUI.Window|nil
function Manager:getTopWindow(except)
    local ch = self.children
    for i = #ch, 1, -1 do
        if ch[i] ~= except and ch[i].visible and not ch[i].isBackdrop then return ch[i] --[[@as GUI.Window]] end
    end
    return nil
end

-- Called by Window:onDestroy: passes activation to the frontmost window that remains.
function Manager:_windowGone(win)
    self:hideModal(win)
    if self.active == win then
        self.active = nil
        win.active = false
        local nxt = self:getModal() or self:getTopWindow(win)
        if nxt then self:_setActive(nxt) end
    end
end

return Manager
