-- Base element of the GUI tree.
--
-- Conventions:
--   * Element.new(props) creates; Subclass = Element:extend() to derive.
--   * Coordinates (x, y) are local to the parent. children[1] is the background, the last is the top.
--   * `scrollX/scrollY` (optional) offset the drawing and hit-testing of the children (see Container).
--   * `childIndex` (optional, core/spatial.lua) restricts drawing and hit-testing to the visible children.
--   * Hooks for subclasses: updateSelf(dt), drawSelf(), layoutSelf(), onDestroy().
--   * remove() only detaches; destroy() detaches and destroys all descendants.
local styleModule = (...):gsub("core%.element$", "render.style")
local Style = require(styleModule)
local Constraints = require((((...):gsub("core%.element$", "layout.constraints"))))
local layoutPrefix = (...):gsub("core%.element$", "layout")
local Layout = require(layoutPrefix .. ".base")
local dslModule = (...):gsub("element$", "dsl")
local _dsl
local function getDSL()
    if not _dsl then _dsl = require(dslModule) end
    return _dsl
end

local DEFAULT_FOCUS_COLOR = { 0.4, 0.6, 1, 1 }

---Properties accepted by `Element.new` / `Class.new` (copied onto the object).
---Widgets extend this class with their own (`GUI.ButtonProps`, ...).
---@class GUI.ElementProps
---@field id? string                      # identifier for declarative lookup (`getById`, `refs`)
---@field x? number
---@field y? number
---@field w? number|"auto"               # "auto" = content size (same as layoutProps.width = "auto")
---@field h? number|"auto"
---@field name? string                    # label for debugging
---@field visible? boolean                # default true
---@field enabled? boolean                # default true; disabled elements receive no events
---@field focusable? boolean              # can receive keyboard focus
---@field hittable? boolean               # takes part in hit-testing (default true)
---@field clipChildren? boolean           # clips the children (drawing and mouse)
---@field opacity? number                 # 0..1, multiplies the alpha of the element and its children
---@field padding? GUI.Insets             # box model (see `getInsets`)
---@field borderWidth? GUI.Insets
---@field margin? GUI.Insets              # applied by the parent's layout
---@field style? GUI.StyleTable           # explicit per-instance style (highest precedence)
---@field styleName? string               # theme style (the class defines the default)
---@field layoutProps? GUI.LayoutProps    # options for the parent's layout engine
---@field grow? number                    # flat form of layoutProps.grow (merged into layoutProps by the constructor)
---@field shrink? number                  # flat form of layoutProps.shrink
---@field alignSelf? string               # flat form of layoutProps.alignSelf
---@field on? table<string, GUI.Listener> # listeners registered by the constructor: `{ action = fn, change = fn }`
---@field layoutIgnore? boolean           # the parent's layout engine ignores this child
---@field focusScope? boolean             # Tab/Shift+Tab cycle inside this element
---@field tabStop? boolean                # false = out of the Tab order
---@field focusRing? boolean              # false = no focus indicator
---@field contextMenu? GUI.ContextMenuSpec # right-click / Menu-key context menu (items, Menu, fn or false)
---@field draggable? boolean|fun(self: GUI.Element, x: number, y: number): any
---@field dragData? any
---@field dragType? string
---@field dragLabel? string
---@field dragIcon? string
---@field dragPreview? GUI.Element|fun(r: GUI.Renderer, x: number, y: number, drag: GUI.DragState)
---@field dropTarget? boolean|string|string[]|fun(data: any, dragType: string, source: GUI.Element, target: GUI.Element, drag: GUI.DragState): boolean
---@field workspace? any                  # state (workspace) ID the element belongs to; nil = every state
---@field allWorkspaces? boolean          # true keeps the element in every state, whatever its `workspace`
---@field [string] any                    # subclass-specific properties

---Base element of the GUI tree. `x, y` are local to the parent; `w, h` is the outer box.
---Optional hooks for subclasses: `updateSelf`, `drawSelf`, `drawOver`, `layoutSelf`,
---`measureSelf`, `handleEvent`, `onDestroy`, `onThemeChanged`.
---@class GUI.Element : GUI.ElementProps
---@field parent GUI.Element|nil
---@field children GUI.Element[]          # [1] is the background, the last is the top
---@field x number
---@field y number
---@field w number
---@field h number
---@field visible boolean
---@field enabled boolean
---@field focusable boolean
---@field hittable boolean
---@field clipChildren boolean
---@field workspace any|nil
---@field allWorkspaces boolean|nil
---@field name string|nil
---@field gx number|nil                   # global position recorded on the last `draw`
---@field gy number|nil
---@field scrollX number|nil              # scroll offset of the children (Container)
---@field scrollY number|nil
---@field childIndex table|nil            # spatial index (core/spatial.lua)
---@field defaultW? number                # class default size when `w` is not given
---@field defaultH? number                # same for `h`
---@field layoutEngine GUI.Layout|nil
---@field ctx GUI.Context|nil             # only on the tree root
---@field super table                     # parent class (in classes derived via `extend`)
---@field updateSelf? fun(self: GUI.Element, dt: number)
---@field drawSelf? fun(self: GUI.Element, r: GUI.Renderer, x: number, y: number)
---@field drawOver? fun(self: GUI.Element, r: GUI.Renderer, x: number, y: number)
---@field layoutSelf? fun(self: GUI.Element)
---@field measureSelf? fun(self: GUI.Element): number, number
---@field handleEvent? fun(self: GUI.Element, ev: GUI.Event)
---@field onDestroy? fun(self: GUI.Element)
---@field onThemeChanged? fun(self: GUI.Element, theme: GUI.Theme)
---@field getContextMenu? fun(self: GUI.Element, x?: number, y?: number): GUI.MenuItem[]|nil
local Element = {}
Element.__index = Element

---Derives a subclass (`local Button = Widget:extend()`).
---@generic T
---@param self T
---@return T
function Element:extend()
    local class = {}
    for k, v in pairs(self) do
        if k:sub(1, 2) == "__" and k ~= "__index" then class[k] = v end
    end
    class.__index = class
    class.super = self
    return setmetatable(class, self)
end

---@param props? GUI.ElementProps
---@return GUI.Element
function Element.new(props)
    return Element:create(props)
end

-- Classes are callable: `GUI.Button({ text = "OK" })` is the same as `GUI.Button.new({ text = "OK" })`,
-- and since Lua drops the parentheses around a lone table, `GUI.Button{ text = "OK" }` works too.
--
-- Positional form: a class that declares `positional = { "text", ... }` also accepts its leading props as
-- plain arguments, e.g. `GUI.Label("Hello")` or `GUI.Button("Save", onSave, { icon = "disk" })`:
--   * non-table, non-function arguments fill `positional` in order (nil skips a slot);
--   * a function becomes the listener of the event named by `positionalEvent` (e.g. "action");
--   * a table is merged as regular props (its `on` table is merged too).
-- Later arguments win over earlier ones.
-- `extend` copies `__` keys, so every subclass inherits `__call`; `positional`/`positionalEvent` are
-- inherited through the class chain.
local function positionalProps(class, ...)
    local names, event = class.positional, class.positionalEvent
    local props, slot = {}, 1
    for i = 1, select("#", ...) do
        local a = select(i, ...)
        local t = type(a)
        if t == "table" then
            for k, v in pairs(a) do
                if k == "on" and type(v) == "table" then
                    props.on = props.on or {}
                    for evType, fn in pairs(v) do props.on[evType] = fn end
                else
                    props[k] = v
                end
            end
        elseif t == "function" then
            if not event then
                error("positional function argument: this class does not declare `positionalEvent`", 3)
            end
            props.on = props.on or {}
            props.on[event] = a
        elseif a == nil then
            -- nil skips a prop slot (or stands in for an omitted listener)
            if names and names[slot] then slot = slot + 1 end
        else
            local name = names and names[slot]
            if not name then error("too many positional arguments for this class", 3) end
            slot = slot + 1
            if name == "text" and t == "number" then a = tostring(a) end
            props[name] = a
        end
    end
    return props
end

function Element.__call(class, a, ...)
    -- instances inherit `__call` through their metatable; only classes (`__index == self`) may construct
    if rawget(class, "__index") ~= class then error("attempt to call an element instance", 2) end
    if select("#", ...) == 0 and (a == nil or type(a) == "table") then
        return class:create(a) -- plain `Class(props)` / `Class()`
    end
    return class:create(positionalProps(class, a, ...))
end
setmetatable(Element, { __call = Element.__call })

-- Constructor sugar (handled in `Element:create`, never copied onto the element):
--   on = { action = fn, ... }          registers listeners
--   grow / shrink / alignSelf          flat flex child options (merged into `layoutProps`)
--   w = "auto" / h = "auto"            content size (same as layoutProps.width/height = "auto")
local FLAT_LAYOUT_KEYS = { grow = true, shrink = true, alignSelf = true }

--- Shared constructor: `Class:create(props)` works for any subclass.
---@generic T
---@param self T
---@param props? table
---@return T
function Element:create(props)
    local el = setmetatable({
        parent = nil,
        children = {},
        x = 0, y = 0, w = 0, h = 0,
        visible = true,
        enabled = true,       -- disabled: receives no events but still blocks clicks
        focusable = false,    -- can receive keyboard focus
        hittable = true,      -- takes part in hit-testing
        clipChildren = false, -- children outside this element's bounds do not receive the mouse
        name = nil,
        _destroyed = false,
        _layoutDirty = true,
        _childrenDirty = true,
    }, self)
    -- Class default size (`defaultW/defaultH`) when `w`/`h` are not given.
    ---@type GUI.Element
    local class = self
    local givenW, givenH = props and props.w, props and props.h
    if givenW == "auto" then givenW = nil end
    if givenH == "auto" then givenH = nil end
    if class.defaultW and not givenW then el.w = class.defaultW end
    if class.defaultH and not givenH then el.h = class.defaultH end
    local handlers, flatLayout
    if props then
        for k, v in pairs(props) do
            if k == "on" and type(v) == "table" then
                handlers = v
            elseif FLAT_LAYOUT_KEYS[k] then
                flatLayout = flatLayout or {}
                flatLayout[k] = v
            elseif (k == "w" or k == "h") and v == "auto" then
                flatLayout = flatLayout or {}
                flatLayout[k == "w" and "width" or "height"] = "auto"
            else
                el[k] = v
            end
        end
    end
    if flatLayout then
        -- new table: `props.layoutProps` may be shared between elements; an explicit entry there wins
        local merged = {}
        for k, v in pairs(flatLayout) do merged[k] = v end
        local given = props and props.layoutProps
        if given then for k, v in pairs(given) do merged[k] = v end end
        el.layoutProps = merged
    end
    -- Size not given on a widget that can measure itself: uses the content size.
    el._autoW = not givenW and class.measureSelf ~= nil and class.defaultW == nil
    el._autoH = not givenH and class.measureSelf ~= nil and class.defaultH == nil
    -- Requested size (not affected by layout); basis of the preferred size.
    el._prefW, el._prefH = el.w, el.h
    if handlers then
        for evType, fn in pairs(handlers) do
            assert(type(fn) == "function", "constructor `on." .. tostring(evType) .. "` must be a function")
            el:on(evType, fn)
        end
    end
    return el
end

---------------------------------------------------------------------------
-- Tree
---------------------------------------------------------------------------

---@return boolean
function Element:isDestroyed()
    return self._destroyed
end

---@param other GUI.Element
---@return boolean
function Element:isDescendantOf(other)
    local p = self.parent
    while p do
        if p == other then return true end
        p = p.parent
    end
    return false
end

---Root of the tree the element belongs to.
---@return GUI.Element
function Element:getRoot()
    local el = self
    while el.parent do el = el.parent --[[@as GUI.Element]] end
    return el
end

local function setCtx(el, ctx)
    el.ctx = ctx
    local children = el.children
    for i = 1, #children do
        setCtx(children[i], ctx)
    end
end

---GUI context (nil if the element is outside a tree attached to a context).
---@return GUI.Context|nil
function Element:getContext()
    local ctx = self.ctx
    if ctx then return ctx end
    ctx = self:getRoot().ctx
    if ctx then self.ctx = ctx end
    return ctx
end

---Position of `child` in `children`, or nil.
---@param child GUI.Element
---@return integer|nil
function Element:indexOf(child)
    local children = self.children
    for i = 1, #children do
        if children[i] == child then return i end
    end
    return nil
end

local unpack = table.unpack or unpack

--- True when `add` received several children (`add(a, b, c)`) or a plain array of them (`add({ a, b, c })`).
--- Overrides of `add` call it first and delegate to `addAll`.
---@param child any
---@param index any
---@return boolean
function Element.isMultiAdd(child, index)
    if type(index) == "table" then return true end
    return type(child) == "table" and child.children == nil and getmetatable(child) == nil
end

--- Adds several children on top, in order: `parent:add(a, b, c)` or `parent:add({ a, b, c })`.
--- Goes through `add`, so subclass overrides apply. Returns the children.
---@generic T: GUI.Element
---@param first T|T[]
---@param ... T
---@return T ...
function Element:addAll(first, ...)
    local list
    ---@diagnostic disable-next-line: undefined-field
    if type(first) == "table" and first.children == nil and getmetatable(first) == nil then
        list = first
    else
        list = { first, ... }
    end
    for i = 1, #list do self:add(list[i]) end
    return unpack(list, 1, #list)
end

--- Adds `child` on top (or at position `index`). If it already has another parent, it is moved.
--- Usage errors (cycle, destroyed element, self-add) raise an error.
--- Several children at once: `add(a, b, c)` or `add({ a, b, c })` (appended in order; returns all of them).
---@generic T: GUI.Element
---@param child T
---@param index? integer  # position (default: top)
---@param ... GUI.Element  # more children (multi-add form)
---@return T child
function Element:add(child, index, ...)
    ---@diagnostic disable-next-line: param-type-mismatch
    if Element.isMultiAdd(child, index) then return self:addAll(child, index, ...) end
    assert(type(child) == "table" and child.children, "add: child must be an Element")
    assert(not self._destroyed, "add: parent is destroyed")
    assert(not child._destroyed, "add: child is destroyed")
    assert(child ~= self, "add: an element cannot be a child of itself")
    assert(not self:isDescendantOf(child), "add: cycle — child is an ancestor of the parent")

    if child.parent then child.parent:remove(child) end

    local n = #self.children
    if index == nil or index > n then index = n + 1 end
    if index < 1 then index = 1 end
    table.insert(self.children, index, child)
    child.parent = self
    local ctx = self.ctx or self:getRoot().ctx
    if child.ctx ~= ctx then setCtx(child, ctx) end
    self:invalidateLayout()
    return child
end

--- Detaches `child` without destroying it. Returns true if it was a child.
---@param child GUI.Element
---@return boolean removed
function Element:remove(child)
    local i = self:indexOf(child)
    if not i then return false end
    table.remove(self.children, i)
    child.parent = nil
    if child.ctx ~= nil then setCtx(child, nil) end
    self:invalidateLayout()
    return true
end

function Element:removeFromParent()
    if self.parent then self.parent:remove(self) end
end

---Moves the element to the top among its siblings.
function Element:bringToFront()
    local p = self.parent
    if p and p.children[#p.children] ~= self then p:add(self) end
end

---Moves the element to the bottom among its siblings.
function Element:sendToBack()
    local p = self.parent
    if p and p.children[1] ~= self then p:add(self, 1) end
end

--- Animates properties of this element (see render/animation.lua). Requires a context.
---@param props table<string, number|GUI.Color>
---@param opts? GUI.TweenOptions
---@return GUI.Tween
function Element:animate(props, opts)
    local ctx = self:getContext()
    assert(ctx, "animate: element is outside a context")
    return ctx.animator:to(self, props, opts)
end

-- Destroys the element and all descendants. Idempotent.
function Element:destroy()
    if self._destroyed then return end
    local ctx = self:getContext()
    if ctx then
        ctx.input:forget(self) -- hover/capture/focus, with the element still alive
        ctx.animator:cancelTarget(self)
    end
    local children = self.children
    while #children > 0 do
        children[#children]:destroy() -- each child detaches itself from its parent
    end
    if self.onDestroy then self:onDestroy() end
    self:removeFromParent()
    self._destroyed = true
    self._listeners = nil
    self.parent = nil
    self.ctx = nil
end

---------------------------------------------------------------------------
-- Interaction state, events, focus and capture
---------------------------------------------------------------------------

-- States ("workspaces"): `ctx:setWorkspace(id)` picks the active state. An element tagged with another
-- state (`workspace = id`) is not drawn, updated, hit-tested or focused, and neither are its children.
-- Without a tag (or with `allWorkspaces = true`) it belongs to every state. The active state lives only in
-- the Context (`ctx:getWorkspace()`).

--- State that a context starts in, and that an element outside any tree is compared against.
Element.DEFAULT_WORKSPACE = 1

--- Sets the state ID this element belongs to (nil: every state).
---@param ws any
---@return self
function Element:setWorkspace(ws)
    self.workspace = ws
    return self
end

--- Returns the state ID this element belongs to (nil: every state).
---@return any
function Element:getWorkspace()
    return self.workspace
end

--- Sets whether this element stays visible in every state.
---@param all boolean
---@return self
function Element:setAllWorkspaces(all)
    self.allWorkspaces = not not all
    return self
end

--- Returns true if this element stays visible in every state.
---@return boolean
function Element:isAllWorkspaces()
    return self.allWorkspaces == true
end

--- Returns the context's active state ID.
---@return any
function Element:getGlobalWorkspace()
    local ctx = self:getContext()
    if ctx then return ctx:getWorkspace() end
    return Element.DEFAULT_WORKSPACE
end

--- Checks whether this element belongs to the active state.
---@return boolean
function Element:isInCurrentWorkspace()
    if self.workspace == nil or self.allWorkspaces == true then
        return true
    end
    return self.workspace == self:getGlobalWorkspace()
end

--- Visible (it and all its ancestors) and attached to a tree with a context.
---@return boolean
function Element:isShown()
    if self._destroyed then return false end
    local el = self
    while true do
        if not el.visible then return false end
        if el.workspace ~= nil and not el:isInCurrentWorkspace() then return false end
        if not el.parent then return el.ctx ~= nil end
        el = el.parent
    end
end

--- Actually enabled: it and all its ancestors.
---@return boolean
function Element:isEnabled()
    local el = self
    while el do
        if not el.enabled then return false end
        el = el.parent
    end
    return true
end

---@param enabled boolean
function Element:setEnabled(enabled)
    self.enabled = not not enabled
end

---Sets the context menu (`items`, `Menu`, `fn(el, x, y)` or `false` to disable the default menu).
---@param menu GUI.ContextMenuSpec|nil
function Element:setContextMenu(menu)
    self.contextMenu = menu
end

---Configures whether the element can be dragged (and optional drag metadata).
---@param draggable boolean|fun(self: GUI.Element, x: number, y: number): any
---@param opts? GUI.DragOptions
---@return self
function Element:setDraggable(draggable, opts)
    self.draggable = draggable
    if opts then
        if opts.data ~= nil then self.dragData = opts.data end
        if opts.type or opts.dragType then self.dragType = opts.type or opts.dragType end
        if opts.label or opts.text then self.dragLabel = opts.label or opts.text end
        if opts.icon ~= nil then self.dragIcon = opts.icon end
        if opts.preview ~= nil then self.dragPreview = opts.preview end
    end
    return self
end

---Configures whether the element accepts drops (`true`, `false`, type string, list of types, or predicate function).
---@param dropTarget boolean|string|string[]|fun(data: any, dragType: string, source: GUI.Element, target: GUI.Element, drag: GUI.DragState): boolean
---@return self
function Element:setDropTarget(dropTarget)
    self.dropTarget = dropTarget
    return self
end

---Starts a drag & drop session immediately from this element.
---@param opts? GUI.DragOptions
---@param x? number
---@param y? number
---@return boolean started
function Element:beginDrag(opts, x, y)
    local ctx = self:getContext()
    return ctx ~= nil and ctx.dnd ~= nil and ctx.dnd:begin(self, opts, x, y) or false
end

--- Registers a listener. Returns `fn` (useful for `off`).
---@param type GUI.EventType
---@param fn GUI.Listener
---@return GUI.Listener fn
function Element:on(type, fn)
    assert(not self._destroyed, "on: element is destroyed")
    local ls = self._listeners
    if not ls then ls = {}; self._listeners = ls end
    local list = ls[type]
    if not list then list = {}; ls[type] = list end
    list[#list + 1] = fn
    return fn
end

---Removes a listener registered with `on`.
---@param type GUI.EventType
---@param fn GUI.Listener
---@return boolean removed
function Element:off(type, fn)
    local ls = self._listeners
    local list = ls and ls[type]
    if not list then return false end
    for i, f in ipairs(list) do
        if f == fn then
            -- copy-on-write: a dispatch in progress keeps iterating the old list
            local new = {}
            for j, g in ipairs(list) do
                if j ~= i then new[#new + 1] = g end
            end
            ls[type] = new
            return true
        end
    end
    return false
end

---Gives the element keyboard focus.
---@return boolean focused
function Element:focus()
    local ctx = self:getContext()
    return ctx ~= nil and ctx.focus:set(self)
end

---Removes focus if it is this element.
function Element:blur()
    local ctx = self:getContext()
    if ctx and ctx.focus.focused == self then ctx.focus:clear() end
end

---@return boolean
function Element:isFocused()
    local ctx = self:getContext()
    return ctx ~= nil and ctx.focus.focused == self
end

--- Sends all mouse input to this element until releaseMouse() (dragging, resizing).
---@return boolean captured
function Element:captureMouse()
    local ctx = self:getContext()
    return ctx ~= nil and ctx.input:capture(self)
end

function Element:releaseMouse()
    local ctx = self:getContext()
    if ctx then ctx.input:release(self) end
end

---------------------------------------------------------------------------
-- Geometria
---------------------------------------------------------------------------

---Sets the local position.
---@param x number
---@param y number
function Element:setPosition(x, y)
    if self.x == x and self.y == y then return end
    self.x, self.y = x, y
    -- A child's position does not change the element's own layout, only the parent's.
    if self.parent then self.parent:invalidateLayout() end
end

--- Sets the requested size. Layouts may overwrite w/h, but the request is preserved
--- in _prefW/_prefH (always use setSize, do not assign `el.w` directly).
---@param w number
---@param h number
function Element:setSize(w, h)
    self._prefW, self._prefH = w, h
    if self.w == w and self.h == h then return end
    self.w, self.h = w, h
    self:invalidateLayout() -- also goes up to the ancestors
end

--- Internal use by layouts: applies the computed box without changing the requested size and
--- without invalidating the ancestors (the parent is in the middle of its own layout). If the size
--- changed, the element becomes dirty to redo its children's layout in the same pass.
---@param x number
---@param y number
---@param w number
---@param h number
function Element:_setBounds(x, y, w, h)
    self.x, self.y = x, y
    if self.w ~= w or self.h ~= h then
        self.w, self.h = w, h
        self._layoutDirty = true
    end
end

---@param visible boolean
function Element:setVisible(visible)
    visible = not not visible
    if self.visible == visible then return end
    self.visible = visible
    if self.parent then self.parent:invalidateLayout() end
end

--- Global position (sum of the ancestors' x/y, minus the scroll offset `scrollX/scrollY`
--- of each parent: a parent scrolled to (sx, sy) draws and tests its children shifted by (-sx, -sy)).
---@return number gx
---@return number gy
function Element:getGlobalPosition()
    local gx, gy = self.x, self.y
    local p = self.parent
    while p do
        if p._fixedChildren then
            gx, gy = gx + p.x, gy + p.y
        else
            gx, gy = gx + p.x - (p.scrollX or 0), gy + p.y - (p.scrollY or 0)
        end
        p = p.parent
    end
    return gx, gy
end

---@return number gx
---@return number gy
---@return number w
---@return number h
function Element:getGlobalBounds()
    local gx, gy = self:getGlobalPosition()
    return gx, gy, self.w, self.h
end

---Converts a global position to this element's local coordinates.
---@param gx number
---@param gy number
---@return number lx
---@return number ly
function Element:toLocal(gx, gy)
    local ox, oy = self:getGlobalPosition()
    return gx - ox, gy - oy
end

---@param gx number
---@param gy number
---@return boolean
function Element:containsGlobalPoint(gx, gy)
    local x, y, w, h = self:getGlobalBounds()
    return gx >= x and gy >= y and gx < x + w and gy < y + h
end

---------------------------------------------------------------------------
-- Box model
--
-- `w/h` is always the outer box (like `box-sizing: border-box`). From outside in:
-- margin (outside w/h, applied by the parent's layout), border, padding, content.
--   borderWidth, padding, margin: a number (all sides) or { left, top, right, bottom }.
-- The element's `borderWidth` and `padding` shrink the content area used by the engines and the
-- clipping of the children; without them (nil) nothing changes. Theme-only values take no space.
---------------------------------------------------------------------------

local function setBox(self, key, value, parentToo)
    if self[key] == value then return self end
    self[key] = value
    self:invalidateLayout()
    if parentToo and self.parent then self.parent:invalidateLayout() end
    return self
end

---@param v GUI.Insets|nil
---@return self
function Element:setPadding(v) return setBox(self, "padding", v) end
---@param v GUI.Insets|nil
---@return self
function Element:setBorderWidth(v) return setBox(self, "borderWidth", v) end
---@param v GUI.Insets|nil
---@return self
function Element:setMargin(v) return setBox(self, "margin", v, true) end

--- Border + padding spaces: left, top, right, bottom.
---@return number left
---@return number top
---@return number right
---@return number bottom
function Element:getInsets()
    return Layout.boxInsets(self)
end

--- Content area in local coordinates: x, y, w, h (w/h never negative).
---@return number x
---@return number y
---@return number w
---@return number h
function Element:getContentRect()
    local l, t, r, b = Layout.boxInsets(self)
    return l, t, math.max(self.w - l - r, 0), math.max(self.h - t - b, 0)
end

---Content area in global coordinates.
---@return number x
---@return number y
---@return number w
---@return number h
function Element:getGlobalContentRect()
    local gx, gy = self:getGlobalPosition()
    local x, y, w, h = self:getContentRect()
    return gx + x, gy + y, w, h
end

--- (Local) rectangle that clips the children when `clipChildren`: inside the border, including the padding.
---@return number x
---@return number y
---@return number w
---@return number h
function Element:getClipRect()
    local l, t, r, b = Layout.insets(self.borderWidth)
    return l, t, math.max(self.w - l - r, 0), math.max(self.h - t - b, 0)
end

---------------------------------------------------------------------------
-- Style (see render/style.lua for precedence)
---------------------------------------------------------------------------

--- Resolved value of the style property `prop` (instance > theme > `fallback`).
---@param prop string
---@param fallback? any
---@return any
function Element:getStyle(prop, fallback)
    return Style.resolve(self, prop, fallback)
end

---------------------------------------------------------------------------
-- Layout, update and drawing
---------------------------------------------------------------------------

-- Marks this element and its ancestors as needing layout.
-- Invariant: every dirty element has a dirty parent, so the climb can stop early.
function Element:invalidateLayout()
    local el = self
    while el and not (el._layoutDirty and el._childrenDirty) do
        el._layoutDirty = true
        el._childrenDirty = true
        el = el.parent
    end
    -- Even if it stopped early, make sure the root notifies the context.
    local ctx = self.ctx or self:getContext()
    if ctx then ctx.needsLayout = true end
end

-- Engines reachable by name in setLayout("flex", opts) (loaded on demand).
local layoutNames = {
    absolute = "absolute", anchors = "anchors", flex = "flex", grid = "grid",
}

--- Sets the layout engine of the children (layout/*.lua); nil goes back to manual positioning.
--- Accepts a ready engine (`GUI.layout.Flex.new{...}`) or the name + options:
--- setLayout("flex", { direction = "column", gap = 6 }).
---@overload fun(self: GUI.Element, engine: "flex", opts?: GUI.FlexOptions): self
---@overload fun(self: GUI.Element, engine: "grid", opts?: GUI.GridOptions): self
---@overload fun(self: GUI.Element, engine: "anchors"|"absolute", opts?: table): self
---@overload fun(self: GUI.Element, engine: GUI.Layout|nil): self
---@param engine GUI.Layout|"absolute"|"anchors"|"flex"|"grid"|nil
---@param opts? GUI.FlexOptions|GUI.GridOptions|table  # engine options when `engine` is a name
---@return self
function Element:setLayout(engine, opts)
    if type(engine) == "string" then
        local name = layoutNames[engine]
        if not name then
            error("unknown layout engine: '" .. engine .. "'", 2)
        end
        local cls = require(layoutPrefix .. "." .. name)
        engine = cls.new(opts)
    end
    self.layoutEngine = engine
    self:invalidateLayout()
    return self
end

--- Shortcuts: container:flex({ direction = "column" }) == setLayout("flex", {...}).
---@param opts? GUI.FlexOptions
---@return self
function Element:flex(opts) return self:setLayout("flex", opts) end
---@param opts? GUI.GridOptions
---@return self
function Element:grid(opts) return self:setLayout("grid", opts) end
---@param opts? table
---@return self
function Element:anchors(opts) return self:setLayout("anchors", opts) end
---@param opts? table
---@return self
function Element:absolute(opts) return self:setLayout("absolute", opts) end

--- Merges `props` into layoutProps (child options for the parent's engine; nil removes the key).
---@param props GUI.LayoutProps
function Element:setLayoutProps(props)
    local lp = self.layoutProps
    if not lp then lp = {}; self.layoutProps = lp end
    for k, v in pairs(props) do lp[k] = v end
    self:invalidateLayout()
    if self.parent then self.parent:invalidateLayout() end
end

--- Size wanted by the layout: layoutProps.width/height (number or "auto" = content size via
--- measureSelf()/engine), otherwise the requested size; clamped by min/max.
---@return number w
---@return number h
function Element:getPreferredSize()
    local lp = self.layoutProps
    local w, h = self._prefW, self._prefH
    if (self._autoW and w == 0) or (self._autoH and h == 0) then
        local cw, ch = 0, 0
        if self.measureSelf then cw, ch = self:measureSelf()
        elseif self.layoutEngine then cw, ch = self.layoutEngine:measure(self) end
        if self._autoW and w == 0 then w = cw end
        if self._autoH and h == 0 then h = ch end
    end
    if lp then
        local aw, ah = lp.width, lp.height
        if type(aw) == "number" then w = aw end
        if type(ah) == "number" then h = ah end
        if aw == "auto" or ah == "auto" then
            local cw, ch = 0, 0
            if self.measureSelf then cw, ch = self:measureSelf()
            elseif self.layoutEngine then cw, ch = self.layoutEngine:measure(self) end
            if aw == "auto" then w = cw end
            if ah == "auto" then h = ch end
        end
        local C = Constraints
        w, h = C.width(self, w), C.height(self, h)
    end
    return w, h
end

-- Applies the layout engine to the children. Container overrides it for `overflow`.
function Element:applyLayout()
    self._childrenDirty = false
    if self.layoutEngine then
        self.layoutEngine:apply(self)
        return
    end
    -- No engine: children without a given size get the content size.
    local children = self.children
    for i = 1, #children do
        local child = children[i]
        if (child._autoW or child._autoH) and child.visible and not child.layoutIgnore then
            local w, h = child:getPreferredSize()
            child:_setBounds(child.x, child.y, w, h)
        end
    end
end

---Redoes the layout of this element and of the dirty descendants.
function Element:layout()
    if not self._layoutDirty then return end
    self._layoutDirty = false
    self:applyLayout()
    if self.layoutSelf then self:layoutSelf() end
    -- layoutSelf may have resized/changed children; walk the current state.
    local children = self.children
    for i = 1, #children do
        local child = children[i]
        if child._layoutDirty then child:layout() end
    end
end

---@param dt number
function Element:update(dt)
    if not self.visible and not self._timer then return end
    if self.workspace ~= nil and not self:isInCurrentWorkspace() then return end
    if self.updateSelf then self:updateSelf(dt) end
    local children = self.children
    local index = self.childIndex
    if index and not self._layoutDirty then
        local list, n = index:query(self.scrollX or 0, self.scrollY or 0, self.w, self.h)
        for k = 1, n do
            local child = children[list[k]]
            if child and (child.visible or child._timer) then
                -- Leaf shortcut: no children and no workspace tag, so nothing else to do.
                if child.workspace == nil and #child.children == 0 then
                    if child.updateSelf then child:updateSelf(dt) end
                else
                    child:update(dt)
                end
            end
            if self._layoutDirty then break end
        end
        return
    end
    -- Iterates tolerating a child removing itself during the update.
    local i = 1
    while i <= #children do
        local child = children[i]
        if child.visible or child._timer then
            if child.workspace == nil and #child.children == 0 then
                if child.updateSelf then child:updateSelf(dt) end
            else
                child:update(dt)
            end
        end
        if children[i] == child then i = i + 1 end
    end
end

--- Visual focus indicator: 1px outline inside the element (style `focusColor`).
--- Can be disabled per instance with `focusRing = false` (e.g. text fields, which have a caret).
---@param r GUI.Renderer
---@param x number
---@param y number
function Element:drawFocusRing(r, x, y)
    -- `focusPaint` (optional, from the theme): painter that draws the indicator instead of the default
    local paint = self:getStyle("focusPaint")
    if type(paint) == "function" then
        paint(self, r, x, y, self.w, self.h)
        return
    end
    if self.w < 6 or self.h < 6 then return end
    local color = self:getStyle("focusColor", DEFAULT_FOCUS_COLOR)
    r:border(x + 2, y + 2, self.w - 4, self.h - 4, color, 1, 0)
end

--- r: Renderer (optional — without it there is no clipping or graphics-state control);
--- ox, oy: global origin of the parent. Stores the global position in self.gx/self.gy.
--- drawSelf(r, gx, gy) draws inside (gx, gy, self.w, self.h).
---@param r GUI.Renderer  # may be nil in tests (no clipping or state control)
---@param ox? number
---@param oy? number
function Element:draw(r, ox, oy)
    if not self.visible then return end
    if self.workspace ~= nil and not self:isInCurrentWorkspace() then return end
    local gx, gy = (ox or 0) + self.x, (oy or 0) + self.y
    self.gx, self.gy = gx, gy

    -- `opacity` (0..1, default 1) multiplies the alpha of this element and its descendants.
    local prevAlpha
    local opacity = self.opacity
    if r and opacity and opacity < 1 then
        if opacity <= 0 then return end
        prevAlpha = r.alpha
        r.alpha = prevAlpha * opacity
    end

    if self.drawSelf and (not r or r:isVisible(gx, gy, self.w, self.h)) then
        if r then r:resetState() end
        self:drawSelf(r, gx, gy)
        if r and r.focusEl == self and self.focusRing ~= false then
            self:drawFocusRing(r, gx, gy)
        end
    end

    local clipped = r and self.clipChildren
    local pushed
    if clipped then
        if self.borderWidth then
            local cx0, cy0, cw0, ch0 = self:getClipRect()
            pushed = r:pushClip(gx + cx0, gy + cy0, cw0, ch0)
        else
            pushed = r:pushClip(gx, gy, self.w, self.h)
        end
    end
    if clipped and not pushed then
        r:popClip() -- empty clip: nothing of the children would be visible
        if prevAlpha then r.alpha = prevAlpha end
        return
    end
    local sx = not self._fixedChildren and (self.scrollX or 0) or 0
    local sy = not self._fixedChildren and (self.scrollY or 0) or 0
    local cx, cy = gx - sx, gy - sy
    local index = self.childIndex
    if index and not self._layoutDirty then
        -- `childIndex` (core/spatial.lua): only the children that cross the visible area, in order
        local children = self.children
        local list, n = index:query(sx, sy, self.w, self.h)
        for k = 1, n do children[list[k]]:draw(r, cx, cy) end
    else
        for _, child in ipairs(self.children) do
            child:draw(r, cx, cy)
        end
    end
    if clipped then r:popClip() end
    -- `drawOver(r, gx, gy)` (optional): draws on top of the children (e.g. a border covered by them)
    if self.drawOver and (not r or r:isVisible(gx, gy, self.w, self.h)) then
        if r then r:resetState() end
        self:drawOver(r, gx, gy)
    end
    if prevAlpha then r.alpha = prevAlpha end
end

---------------------------------------------------------------------------
-- Declarative DSL, queries and form values (see core/dsl.lua)
---------------------------------------------------------------------------

---Builds declarative child element(s) from a Lua table or JSON string and adds them to this element.
---@param spec GUI.NodeSpec|GUI.NodeSpec[]|string
---@param opts? GUI.BuildOptions
---@return GUI.Element root
---@return table<string, GUI.Element> refs
function Element:build(spec, opts)
    local o = {}
    if type(opts) == "table" then
        for k, v in pairs(opts) do o[k] = v end
    end
    o.parent = o.parent or self
    o.context = o.context or self:getContext()
    return getDSL().build(spec, o)
end

---Loads a layout file (`.lua`, `.json`, `.jsonc`) and adds the built element(s) to this element.
---@param path string
---@param opts? GUI.BuildOptions
---@return GUI.Element root
---@return table<string, GUI.Element> refs
function Element:loadLayout(path, opts)
    local o = {}
    if type(opts) == "table" then
        for k, v in pairs(opts) do o[k] = v end
    end
    o.parent = o.parent or self
    o.context = o.context or self:getContext()
    return getDSL().load(path, o)
end

---Finds the first element in this subtree with `id` (or `name`) equal to `id`.
---@param id string
---@return GUI.Element|nil
function Element:getById(id)
    return getDSL().getById(self, id)
end

Element.findById = Element.getById

---Finds the first element in this subtree matching `selector` (`"#id"`, `".class"`, `"Button"`, or `fn(el)`).
---@param selector string|fun(el: GUI.Element): boolean
---@return GUI.Element|nil
function Element:query(selector)
    return getDSL().query(self, selector)
end

---Finds all elements in this subtree matching `selector`.
---@param selector string|fun(el: GUI.Element): boolean
---@return GUI.Element[]
function Element:queryAll(selector)
    return getDSL().queryAll(self, selector)
end

---Collects the current values of all interactive or bound elements in this subtree.
---@return table<string, any>
function Element:getValues()
    return getDSL().getValues(self)
end

---Updates elements in this subtree matching keys in `values` (`bind`, `id`, `name`, or radio `group`).
---@param values table<string, any>
---@param silent? boolean  # default true
---@return self
function Element:setValues(values, silent)
    getDSL().setValues(self, values, silent)
    return self
end

return Element
