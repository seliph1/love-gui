-- Window: window with a title bar and a content area, managed by a WindowManager.
-- Props: title, x, y, w, h, minW, minH, maxW, maxH, resizable, closable, minimizable,
-- maximizable, dockable, dock, dockTarget, dockRatio.
--   * `win.titlebar`, `win.content` (Container) and the grips are internal children; `win:add(child)`
--     adds to the content, which is clipped by the window and accepts setLayout.
--   * Clicking anywhere on the window activates it and brings it to the front (the mousedown event
--     must reach the window: a handler that calls stopPropagation() prevents activation).
--   * The active window is only a visual/ordering concept: keyboard focus (ctx.focus) and
--     mouse capture remain independent.
--   * State: "normal" | "maximized" | "minimized" (minimized = title bar only; there is no
--     taskbar). setState/maximize/minimize/restore/toggleMaximize.
--   * Size: minW (default 100), minH (bar + 20), maxW/maxH (no limit) apply to
--     resizing and to setSize in the normal state.
--   * Modal: prop `modal = true` in createWindow, or win:setModal(true/false). A veil (Backdrop)
--     blocks the mouse on the windows behind; only the modal can be activated and it receives focus.
--     Modals stack (the last one created is on top). Closing/destroying restores the previous focus.
--   * Events (do not bubble): "activate", "deactivate", "close" (preventDefault cancels),
--     "statechange" (ev.state), "outsideclick" (click on a modal window's veil),
--     "dock" (ev.side, ev.node, ev.target), "undock" (ev.node).
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")
local Container = require(base .. ".widgets.container")
local Element = require(base .. ".core.element")
local Style = require(base .. ".render.style")
local Titlebar = require(prefix .. ".titlebar")
local Icons = require(base .. ".render.icons")
local Controls = require(prefix .. ".controls")

---Properties of `GUI.Window.new` / `ctx:createWindow`.
---@class GUI.WindowProps : GUI.ElementProps
---@field title? string
---@field icon? string               # icon in the title bar (render/icons.lua)
---@field iconSize? number           # side in px (default: the atlas'; the bar is ~22 px)
---@field minW? number               # default 100
---@field minH? number
---@field maxW? number
---@field maxH? number
---@field resizable? boolean         # default true
---@field closable? boolean          # default true
---@field minimizable? boolean       # default true
---@field maximizable? boolean       # default true
---@field modal? boolean             # only in `createWindow`
---@field dockable? boolean          # default true when manager docking is enabled
---@field alwaysOnTop? boolean       # window stays above normal floating windows
---@field workspace? any             # workspace ID (default: current global workspace or 1)
---@field allWorkspaces? boolean     # if true, window appears in all workspaces regardless
---@field dock? GUI.DockSide         # initial dock side ("left"|"right"|"top"|"bottom"|"center"|"tab")
---@field dockTarget? GUI.Window|GUI.DockNode
---@field dockRatio? number

---@alias GUI.WindowState "normal"|"maximized"|"minimized"

---Window with a title bar and a content area. Events (do not bubble): `"activate"`,
---`"deactivate"`, `"close"` (preventDefault cancels), `"statechange"` (`ev.state`), `"outsideclick"`,
---`"dock"` (`ev.side`, `ev.node`, `ev.target`), `"undock"` (`ev.node`).
---@class GUI.Window : GUI.Widget
---@field new fun(props?: GUI.WindowProps): GUI.Window
---@field title string
---@field icon string|nil
---@field iconSize number|nil
---@field state GUI.WindowState
---@field active boolean
---@field dockable boolean
---@field alwaysOnTop boolean
---@field workspace any
---@field allWorkspaces boolean
---@field _dockNode GUI.DockNode|nil
---@field titlebar GUI.Widget
---@field content GUI.Container       # `win:add(child)` adds here
---@field minButton GUI.Button
---@field maxButton GUI.Button
---@field closeButton GUI.Button
local Window = Widget:extend()
Window.isWindow = true
Window.styleName = "window"
Window.defaultW, Window.defaultH = 300, 200

local MIN_VISIBLE = 40 -- minimum width of the title bar that stays inside the manager's area

local _GUI
local function getGUI()
    if not _GUI then
        _GUI = package.loaded[base .. ".gui"] or package.loaded[base]
    end
    return _GUI
end

function Window:create(props)
    local el = Widget.create(self, props)
    el.title = el.title ~= nil and tostring(el.title) or ""
    el.clipChildren = true
    el.focusScope = true -- Tab/Shift+Tab cycle inside the window
    el.active = false
    el.alwaysOnTop = not not (props and props.alwaysOnTop)
    el.allWorkspaces = not not (props and (props.allWorkspaces or props.all_workspaces or props.sticky))
    if props and props.workspace ~= nil then
        el.workspace = props.workspace
    else
        local G = getGUI()
        el.workspace = (G and G.getWorkspace and G.getWorkspace()) or (G and G.workspace) or 1
    end
    el.state = "normal"
    for _, k in ipairs({ "resizable", "closable", "minimizable", "maximizable", "dockable" }) do
        if el[k] == nil then el[k] = true end
    end

    el.titlebar = Titlebar.new({ window = el })
    el.content = Container.new({ transparent = true })
    Element.add(el, el.titlebar)
    Element.add(el, el.content)

    local function control(kind, action)
        local b = Controls.Button.new({ kind = kind })
        b:on("action", action)
        Element.add(el.titlebar, b)
        return b
    end
    el.minButton = control("minimize", function() el:toggleMinimize() end)
    el.maxButton = control("maximize", function() el:toggleMaximize() end)
    el.closeButton = control("close", function() el:close() end)

    el.grips = {}
    for _, edge in ipairs(Controls.EDGES) do
        local g = Controls.Grip.new({ window = el, edge = edge })
        Element.add(el, g)
        el.grips[edge] = g
    end

    el:_refresh()
    el:setSize(el.w, el.h)
    return el
end

---Adds to the window's content.
---@generic T: GUI.Element
---@param child T
---@param index? integer
---@return T
function Window:add(child, index)
    return self.content:add(child, index)
end

---Sets the content's layout engine (the window itself does not use an engine).
---@overload fun(self: GUI.Window, engine: "flex", opts?: GUI.FlexOptions): self
---@overload fun(self: GUI.Window, engine: "grid", opts?: GUI.GridOptions): self
---@overload fun(self: GUI.Window, engine: "anchors"|"absolute", opts?: table): self
---@overload fun(self: GUI.Window, engine: GUI.Layout|nil): self
---@param engine GUI.Layout|"absolute"|"anchors"|"flex"|"grid"|nil
---@param opts? GUI.FlexOptions|GUI.GridOptions|table  # engine options when `engine` is a name
---@return self
function Window:setLayout(engine, opts)
    self.content:setLayout(engine, opts)
    return self
end

---@param icon string|nil
function Window:setIcon(icon)
    self.icon = icon
end

---@param title any
function Window:setTitle(title)
    self.title = tostring(title)
    self:invalidateLayout()
end

--- Floating bar (style `titlebar.floatOffset`, in px): in the normal floating state only, the bar becomes a
--- centered banner that sticks out `floatOffset` px above the window's top and the buttons sit
--- loose in the top-right corner. Returns the offset (0 = regular bar).
---@return number
function Window:getFloatOffset()
    if self.state ~= "normal" or self:isDocked() then return 0 end
    return self.titlebar:getStyle("floatOffset", 0) or 0
end

---@return GUI.WindowManager|nil
function Window:getManager()
    local p = self.parent
    return p and p.isWindowManager and p --[[@as GUI.WindowManager]] or nil
end

---@return boolean
function Window:isActive()
    return self.active
end

--- Sets whether this window appears in all workspaces regardless.
---@param all boolean
---@return self
function Window:setAllWorkspaces(all)
    self.allWorkspaces = not not all
    return self
end

--- Returns true if this window appears across all workspaces.
---@return boolean
function Window:isAllWorkspaces()
    return not not (self.allWorkspaces or self.all_workspaces or self.sticky or self.workspace == "all" or self.workspace == "*")
end

--- Sets the workspace ID for this window.
---@param ws any
---@return self
function Window:setWorkspace(ws)
    self.workspace = ws
    return self
end

--- Returns the workspace ID for this window.
---@return any
function Window:getWorkspace()
    return self.workspace
end

--- Returns the active global workspace ID.
---@return any
function Window:getGlobalWorkspace()
    local m = self:getManager()
    if m and m.getWorkspace then
        return m:getWorkspace()
    end
    local ctx = self:getContext()
    if ctx and ctx.getWorkspace then
        return ctx:getWorkspace()
    end
    local G = getGUI()
    if G and G.getWorkspace then
        return G.getWorkspace()
    end
    return (G and G.workspace) or 1
end

--- Checks whether this window belongs to the active global workspace or is visible in all workspaces.
---@return boolean
function Window:isInCurrentWorkspace()
    if self:isAllWorkspaces() then
        return true
    end
    local current = self:getGlobalWorkspace()
    return self.workspace == current
end

--- Makes this window the active one and brings it to the front.
function Window:activate()
    if not self:isInCurrentWorkspace() then return end
    local m = self:getManager()
    if m then m:activate(self) end
end

---@return boolean
function Window:isModal()
    return self.modalEntry ~= nil
end

--- Turns modal mode on/off (requires being in a WindowManager).
---@param on boolean
---@return boolean
function Window:setModal(on)
    local m = self:getManager()
    if not m then return false end
    if on then return m:showModal(self) end
    return m:hideModal(self)
end

--- Configures whether this window stays always on top of normal floating windows.
---@param on boolean
---@return self
function Window:setAlwaysOnTop(on)
    self.alwaysOnTop = not not on
    local m = self:getManager()
    if m and m._orderLayers then
        m:_orderLayers()
        if self.active then m:activate(self) end
    end
    return self
end

--- Returns true if the window is always on top.
---@return boolean
function Window:isAlwaysOnTop()
    return not not self.alwaysOnTop
end

--- Returns true if the window belongs to any dock node (either edge-docked or in a floating tab group).
---@return boolean
function Window:isDocked()
    return self._dockNode ~= nil
end

--- Returns true if the window is docked into the manager's split workspace tree (not floating).
---@return boolean
function Window:isEdgeDocked()
    return self._dockNode ~= nil and not self._dockNode.floating
end

---@return GUI.DockNode|nil
function Window:getDockNode()
    return self._dockNode
end

--- Docks this window into `side` (`"left"|"right"|"top"|"bottom"|"center"|"tab"`), optionally relative to `target`.
---@param side? GUI.DockSide
---@param target? GUI.Window|GUI.DockNode
---@param ratio? number
---@return GUI.DockNode|nil
function Window:dock(side, target, ratio)
    local m = self:getManager()
    if not m then return nil end
    return m:dock(self, side, target, ratio)
end

--- Undocks this window from its dock node or floating tab group.
---@param x? number
---@param y? number
---@return boolean undocked
function Window:undock(x, y)
    local m = self:getManager()
    if not m then return false end
    return m:undock(self, x, y)
end

--- Closes the window (destroying it), unless a "close" listener calls preventDefault().
---@return boolean closed
function Window:close()
    if self._destroyed then return false end
    local ev = self:emit("close")
    if ev.defaultPrevented then return false end
    self:destroy()
    return true
end

---------------------------------------------------------------------------
-- Size, position and state
---------------------------------------------------------------------------

---@return number
function Window:getBarHeight()
    return self.titlebar:getStyle("height", 22)
end

--- Effective limits: minW, minH, maxW, maxH (the maximums may be nil).
---@return number minW
---@return number minH
---@return number? maxW
---@return number? maxH
function Window:getLimits()
    local minW = self.minW or 100
    local minH = self.minH or (self:getBarHeight() + 2 * self:getStyle("borderWidth", 0) + 20)
    return minW, minH, self.maxW, self.maxH
end

function Window:_clampSize(w, h)
    local minW, minH, maxW, maxH = self:getLimits()
    if maxW then w = math.min(w, math.max(maxW, minW)) end
    if maxH then h = math.min(h, math.max(maxH, minH)) end
    return math.max(w, minW), math.max(h, minH)
end

--- Like Element:setSize, but respects the limits in the normal state.
---@param w number
---@param h number
function Window:setSize(w, h)
    if self.state == "normal" and not self:isEdgeDocked() then
        w, h = self:_clampSize(w, h)
    end
    Element.setSize(self, w, h)
    if self._dockNode and self._dockNode.floating then
        self._dockNode:syncFromActive(self)
    end
end

---@return boolean
function Window:canMaximize()
    return self.maximizable and self.resizable and not self:isEdgeDocked()
end

--- Desired global position of the top-left corner; keeps part of the title bar visible.
---@param gx number
---@param gy number
function Window:moveToGlobal(gx, gy)
    local p = self.parent
    if not p then return end
    local px, py = p:getGlobalPosition()
    local x, y = gx - px, gy - py
    if p.w > 0 and p.h > 0 then
        local minVisible = math.min(MIN_VISIBLE, self.w)
        x = math.max(minVisible - self.w, math.min(x, p.w - minVisible))
        y = math.max(self:getFloatOffset(), math.min(y, p.h - self.titlebar.h))
    end
    self:setPosition(x, y)
    if self._dockNode and self._dockNode.floating then
        self._dockNode:syncFromActive(self)
    end
end

--- Changes the state. Maximizing fills the whole manager area; minimizing collapses the window to the title
--- bar; "normal" restores the previous rectangle (from a minimized one, only the size).
---@param state GUI.WindowState
function Window:setState(state)
    if state == self.state then return end
    if self:isEdgeDocked() and state ~= "normal" then return end
    if state == "maximized" and not (self:canMaximize() and self.parent) then return end
    if state == "minimized" and not self.minimizable then return end
    if state == "minimized" and self.state == "maximized" then self:setState("normal") end

    local prev = self.state
    if prev == "normal" then
        self._normal = { x = self.x, y = self.y, w = self.w, h = self.h }
    end
    self.state = state
    if state == "normal" then
        local n = self._normal
        if prev ~= "minimized" then self:setPosition(n.x, n.y) end
        Element.setSize(self, n.w, n.h)
    elseif state == "maximized" then
        self:setPosition(0, 0)
        Element.setSize(self, self.parent.w, self.parent.h)
    else
        local bw = self:getStyle("borderWidth", 0)
        Element.setSize(self, self.w, self:getBarHeight() + 2 * bw)
    end
    if self._dockNode and self._dockNode.floating then
        self._dockNode:syncFromActive(self)
    end
    self:_refresh()
    self:emit("statechange", { state = state })
end

function Window:maximize() self:setState("maximized") end

function Window:minimize() self:setState("minimized") end

function Window:restore() self:setState("normal") end

function Window:toggleMaximize()
    self:setState(self.state == "maximized" and "normal" or "maximized")
end

function Window:toggleMinimize()
    self:setState(self.state == "minimized" and "normal" or "minimized")
end

-- Called by the manager when the area changes size.
function Window:_fitToManager()
    local p = self.parent
    if self.state == "maximized" and p then Element.setSize(self, p.w, p.h) end
end

-- Visibility of buttons, grips and content according to state and permissions.
function Window:_refresh()
    local edgeDocked = self:isEdgeDocked()
    local normal = self.state == "normal" and not edgeDocked
    for _, g in pairs(self.grips) do g:setVisible(self.resizable and normal) end
    self.content:setVisible(self.state ~= "minimized")
    self.closeButton:setVisible(self.closable)
    self.minButton:setVisible(self.minimizable and not edgeDocked)
    self.maxButton:setVisible(self:canMaximize())
    self.maxButton.kind = self.state == "maximized" and "restore" or "maximize"
end

---------------------------------------------------------------------------
-- Resizing (called by the grips; global mouse coordinates)
---------------------------------------------------------------------------

function Window:_beginResize(px, py)
    self:activate()
    self._rs = { px = px, py = py, x = self.x, y = self.y, w = self.w, h = self.h }
end

function Window:_resize(edge, px, py)
    local rs = self._rs
    if not rs then return end
    local minW, minH, maxW, maxH = self:getLimits()
    local function clamp(v, lo, hi)
        if hi then v = math.min(v, math.max(hi, lo)) end
        return math.max(v, lo)
    end
    local dx, dy = px - rs.px, py - rs.py
    local x, y, w, h = rs.x, rs.y, rs.w, rs.h

    if edge:find("e") then
        w = clamp(rs.w + dx, minW, maxW)
    elseif edge:find("w") then
        w = clamp(rs.w - dx, minW, maxW)
        x = rs.x + rs.w - w -- the right edge stays still
    end
    if edge:find("s") then
        h = clamp(rs.h + dy, minH, maxH)
    elseif edge:find("n") then
        local p = self.parent
        local top = rs.y + dy
        if p and p.h > 0 then top = math.max(0, top) end -- the bar does not go off the top
        h = clamp(rs.y + rs.h - top, minH, maxH)
        y = rs.y + rs.h - h
    end
    self:setPosition(x, y)
    Element.setSize(self, w, h)
    if self._dockNode and self._dockNode.floating then
        self._dockNode:syncFromActive(self)
    end
end

---------------------------------------------------------------------------
-- Layout and drawing
---------------------------------------------------------------------------

function Window:layoutSelf()
    local bw = self:getStyle("borderWidth", 0)
    local th = self:getBarHeight()
    local w, h = self.w, self.h
    local iw = math.max(0, w - 2 * bw)
    local float = self:getFloatOffset()
    -- clipping: with a floating banner the window lets the children leave through the top (the content clips itself)
    self.clipChildren = float == 0
    -- with a banner, the bar sits above the grips so they do not cover the title (order without invalidating)
    local ch, tb = self.children, self.titlebar
    if float > 0 and ch[#ch] ~= tb then
        table.remove(ch, self:indexOf(tb))
        ch[#ch + 1] = tb
    elseif float == 0 and ch[#ch] == tb then
        table.remove(ch)
        table.insert(ch, 1, tb)
    end
    local bx = iw - 2 -- bar buttons, from right to left: close, maximize, minimize
    local gap = 2
    local bs = math.max(0, th - 2 * gap)
    if float > 0 then
        local pad = self.titlebar:getStyle("padding", 6)
        local tw = self.titlebar:measureText(self.title)
        local is = Icons.size(self.icon)
        if is > 0 then tw = tw + (self.iconSize or is) + (tw > 0 and 4 or 0) end
        local minW = self.titlebar:getStyle("floatMinWidth", 0)
        local bw2 = math.min(iw, math.max(minW, tw + 2 * pad))
        local tx, ty = math.floor((w - bw2) / 2), -float
        self.titlebar:_setBounds(tx, ty, bw2, th)
        self.content:_setBounds(bw, bw + math.max(0, th - float), iw, math.max(0, h - 2 * bw - math.max(0, th - float)))
        -- buttons in window coordinates (y = -float), converted to the bar
        local wx = w - bw - 2
        for _, b in ipairs({ self.closeButton, self.maxButton, self.minButton }) do
            if b.visible then
                wx = wx - bs
                b:_setBounds(wx - tx, gap, bs, bs)
                wx = wx - gap
            end
        end
    else
        self.titlebar:_setBounds(bw, bw, iw, th)
        self.content:_setBounds(bw, bw + th, iw, math.max(0, h - 2 * bw - th))
        -- `titlebar.buttonWidth` (optional): buttons wider than tall (16x14 on Windows)
        local bww = self.titlebar:getStyle("buttonWidth", bs)
        for _, b in ipairs({ self.closeButton, self.maxButton, self.minButton }) do
            if b.visible then
                bx = bx - bww
                b:_setBounds(bx, gap, bww, bs)
                bx = bx - gap
            end
        end
    end

    -- grips: edges of `grip` px and corners of 2 × grip, over the content
    local g = math.max(1, self:getStyle("resizeGrip", 5))
    local c = 2 * g
    local mw, mh = math.max(0, w - 2 * c), math.max(0, h - 2 * c)
    local gr = self.grips
    gr.nw:_setBounds(0, 0, c, c)
    gr.ne:_setBounds(w - c, 0, c, c)
    gr.sw:_setBounds(0, h - c, c, c)
    gr.se:_setBounds(w - c, h - c, c, c)
    gr.n:_setBounds(c, 0, mw, g)
    gr.s:_setBounds(c, h - g, mw, g)
    gr.w:_setBounds(0, c, g, mh)
    gr.e:_setBounds(w - g, c, g, mh)
end

function Window:update(dt)
    if not self:isInCurrentWorkspace() then
        return
    end
    Element.update(self, dt)
end

function Window:draw(r, ox, oy)
    if not self:isInCurrentWorkspace() then
        return
    end
    Element.draw(self, r, ox, oy)
end

function Window:drawSelf(r, x, y)
    if not self:isInCurrentWorkspace() then return end
    Style.drawBackground(self, r, x, y)
end

function Window:handleEvent(ev)
    if not self:isInCurrentWorkspace() then return end
    if ev.type == "mousedown" then self:activate() end
end

function Window:onDestroy()
    local m = self:getManager()
    if m then m:_windowGone(self) end
end

return Window
