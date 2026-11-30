-- GUI context: owner of the tree root and of the update -> layout -> draw cycle.
local prefix = (...):match("^(.*)%.[^.]+$")
local Element = require(prefix .. ".element")
local Focus = require(prefix .. ".focus")
local Input = require(prefix .. ".input")
local DragDrop = require(prefix .. ".dnd")
local base = prefix:gsub("%.core$", "")
local Renderer = require(base .. ".render.renderer")
local Text = require(base .. ".render.text")
local Theme = require(base .. ".render.theme")
local Animation = require(base .. ".render.animation")
local Keyboard = require(base .. ".accessibility.keyboard")
local Gamepad = require(base .. ".accessibility.gamepad")
local Touch = require(prefix .. ".touch")
local DSL = require(prefix .. ".dsl")
local Debug = require(base .. ".render.debug")
local Stats = require(base .. ".render.stats")
local getLibrary = require(prefix .. ".library")

---Options for `GUI.new`.
---@class GUI.ContextOptions
---@field theme? string|GUI.ThemeDefinition|GUI.Theme   # default "dark"
---@field width? number                   # default: width of the LÖVE window
---@field height? number
---@field renderer? GUI.Renderer
---@field scale? number                   # global UI scale factor (default 1)
---@field docking? boolean|table          # enables window docking on the WindowManager
---@field workspace? any                  # initial active state ID (default `Element.DEFAULT_WORKSPACE`, 1)
---@field fontFallbacks? string|love.Font|(string|love.Font)[]|false
---@field fallbacks? string|love.Font|(string|love.Font)[]|false
---@field defaultFont? string|love.Font
---@field fontPath? string

---GUI instance: owner of the tree root and of the input → update → layout → draw cycle.
---@class GUI.Context
---@field root GUI.Element                # tree root (does not receive the mouse)
---@field theme GUI.Theme
---@field renderer GUI.Renderer|nil       # criado sob demanda (use `getRenderer`)
---@field fontFallbacks? (string|love.Font)[]|nil
---@field focus GUI.Focus
---@field input GUI.Input
---@field dnd GUI.DragDrop
---@field keyboard GUI.Keyboard
---@field gamepad GUI.Gamepad
---@field touch GUI.TouchManager
---@field animator GUI.Animator
---@field needsLayout boolean
---@field scale number
---@field workspace any                   # active state ID (read it with `getWorkspace`, change it with `setWorkspace`)
---@field windowManager GUI.WindowManager|nil
---@field debugOptions table|nil
---@field _toasts GUI.Toast[]|nil
local Context = {}
Context.__index = Context

---@param opts? GUI.ContextOptions
---@return GUI.Context
function Context.new(opts)
    opts = opts or {}
    local scale = (type(opts.scale) == "number" and opts.scale > 0) and opts.scale or 1
    local w, h = opts.width, opts.height
    if (not w or not h) and love and love.graphics then
        local lw, lh = love.graphics.getDimensions()
        w, h = w or lw, h or lh
    end
    if w and scale ~= 1 then w = w / scale end
    if h and scale ~= 1 then h = h / scale end

    local fb = opts.fontFallbacks
    if fb == nil then fb = opts.fallbacks end -- `false` is a valid value: it disables the fallbacks
    if fb == nil then
        local G = getLibrary()
        if G and G.getFontFallbacks then
            fb = G.getFontFallbacks()
        end
    end
    if fb ~= nil then
        fb = Text.normalizeFallbacks(fb)
    end

    ---@class GUI.Context
    local self = setmetatable({
        scale = scale,
        workspace = opts.workspace == nil and Element.DEFAULT_WORKSPACE or opts.workspace,
        fontFallbacks = fb,
        needsLayout = true,
        theme = Theme.resolve(opts.theme or "dark"), -- name, definition or Theme
        renderer = opts.renderer, -- created on demand on the first draw
    }, Context)
    if self.renderer then
        self.renderer.scale = scale
        if fb and not self.renderer:getFontFallbacks() then
            self.renderer:setFontFallbacks(fb)
        end
    end
    self.root = Element.new({ name = "root", w = w or 0, h = h or 0, hittable = false })
    self.root.ctx = self
    self.animator = Animation.new()
    self.focus = Focus.new(self)
    self.input = Input.new(self)
    self.dnd = DragDrop.new(self)
    self.keyboard = Keyboard.new(self)
    self.gamepad = Gamepad.new(self)
    self.touch = Touch.new(self)
    if opts.docking then
        local dockOpts = type(opts.docking) == "table" and opts.docking or nil
        ---@cast dockOpts table|nil
        self:setDocking(true, dockOpts)
    end
    return self
end

--- Forwarding of the LÖVE callbacks (see core/input.lua).
---@param x number
---@param y number
---@param dx number
---@param dy number
---@param istouch? boolean
---@return boolean consumed
function Context:mousemoved(x, y, dx, dy, istouch)
    local s = self.scale or 1
    if s ~= 1 then x, y, dx, dy = x / s, y / s, dx / s, dy / s end
    return self.input:mousemoved(x, y, dx, dy, istouch)
end
---@param x number
---@param y number
---@param button integer
---@param istouch? boolean
---@param presses? integer
---@return boolean consumed
function Context:mousepressed(x, y, button, istouch, presses)
    local s = self.scale or 1
    if s ~= 1 then x, y = x / s, y / s end
    return self.input:mousepressed(x, y, button, istouch, presses)
end
---@param x number
---@param y number
---@param button integer
---@param istouch? boolean
---@param presses? integer
---@return boolean consumed
function Context:mousereleased(x, y, button, istouch, presses)
    local s = self.scale or 1
    if s ~= 1 then x, y = x / s, y / s end
    return self.input:mousereleased(x, y, button, istouch, presses)
end
---@param dx number
---@param dy number
---@return boolean consumed
function Context:wheelmoved(dx, dy) return self.input:wheelmoved(dx, dy) end
---@param key love.KeyConstant
---@param scancode? love.Scancode
---@param isrepeat? boolean
---@return boolean consumed
function Context:keypressed(key, scancode, isrepeat) return self.input:keypressed(key, scancode, isrepeat) end
---@param key love.KeyConstant
---@param scancode? love.Scancode
---@return boolean consumed
function Context:keyreleased(key, scancode) return self.input:keyreleased(key, scancode) end
---@param text string
---@return boolean consumed
function Context:textinput(text) return self.input:textinput(text) end
--- Gamepad callbacks
function Context:gamepadpressed(joystick, button) return self.gamepad:gamepadpressed(joystick, button) end
function Context:gamepadreleased(joystick, button) return self.gamepad:gamepadreleased(joystick, button) end
function Context:gamepadaxis(joystick, axis, value) return self.gamepad:gamepadaxis(joystick, axis, value) end

--- Touch callbacks
function Context:touchpressed(id, x, y, dx, dy, pressure)
    local s = self.scale or 1
    if s ~= 1 then x, y, dx, dy = x / s, y / s, dx / s, dy / s end
    return self.touch:touchpressed(id, x, y, dx, dy, pressure)
end
function Context:touchmoved(id, x, y, dx, dy, pressure)
    local s = self.scale or 1
    if s ~= 1 then x, y, dx, dy = x / s, y / s, dx / s, dy / s end
    return self.touch:touchmoved(id, x, y, dx, dy, pressure)
end
function Context:touchreleased(id, x, y, dx, dy, pressure)
    local s = self.scale or 1
    if s ~= 1 then x, y, dx, dy = x / s, y / s, dx / s, dy / s end
    return self.touch:touchreleased(id, x, y, dx, dy, pressure)
end

--- OS file / directory drop callbacks (`love.filedropped`, `love.directorydropped`).
---@param file love.DroppedFile|table|string
---@param x? number
---@param y? number
---@return boolean consumed
function Context:filedropped(file, x, y)
    local s = self.scale or 1
    if s ~= 1 and x and y then x, y = x / s, y / s end
    return self.input:filedropped(file, x, y)
end
---@param path string
---@param x? number
---@param y? number
---@return boolean consumed
function Context:directorydropped(path, x, y)
    local s = self.scale or 1
    if s ~= 1 and x and y then x, y = x / s, y / s end
    return self.input:directorydropped(path, x, y)
end

---Topmost element under the global position (x, y), or nil.
---@param x number
---@param y number
---@return GUI.Element|nil
function Context:hitTest(x, y)
    local s = self.scale or 1
    if s ~= 1 then x, y = x / s, y / s end
    return self.input:hitTest(x, y)
end

---Resizes the root (call it in `love.resize`).
---@param w number
---@param h number
function Context:resize(w, h)
    local s = self.scale or 1
    self.root:setSize(w / s, h / s)
end

--- Sets the global UI scale factor (e.g. 1.5, 2.0). Scales input coordinates and drawing.
---@param scale number
---@return self
function Context:setScale(scale)
    scale = (type(scale) == "number" and scale > 0) and scale or 1
    if self.scale == scale then return self end
    self.scale = scale
    if self.renderer then self.renderer.scale = scale end
    if love and love.graphics and love.graphics.getDimensions then
        local lw, lh = love.graphics.getDimensions()
        self:resize(lw, lh)
    else
        self.needsLayout = true
    end
    return self
end

--- Returns the current global UI scale factor.
---@return number
function Context:getScale()
    return self.scale or 1
end

---Options for `Context:attach`.
---@class GUI.AttachOptions
---@field target? table                   # table that receives the callbacks (default: `love`)
---@field debugKey? string                # key that toggles the debug overlay (e.g. "f12")
---@field clear? boolean|string           # clear the screen before drawing: true = theme color "window", or a color token
---@field onResize? fun(w: number, h: number)  # extra resize hook (e.g. to re-layout the app)
---@field emulateTouch? boolean|string    # true or "alt": emulates touch while holding Alt; "always": all left-clicks emulate touch
---@field emulateTouchKey? string         # key that toggles touch emulation on/off (e.g. "f11")

local ATTACH_INPUT = { "mousepressed", "wheelmoved", "keypressed", "textinput", "gamepadpressed", "touchpressed", "filedropped", "directorydropped" } -- consumable: skip the previous callback
local ATTACH_PASSIVE = { "mousemoved", "mousereleased", "keyreleased", "gamepadreleased", "gamepadaxis", "touchmoved", "touchreleased" }          -- always forwarded

---Hooks the context into the LÖVE callbacks (`love.update`, `love.draw`, `love.resize`, mouse, wheel, keyboard,
---text input and file drop), chaining any callback already defined: the GUI runs first and the previous one still runs
---(for press/key/wheel/text/filedrop events only when the GUI did not consume the event). `draw` runs the previous
---callback and then draws the GUI on top. Call `detach` (returned function / `Context:detach`) to restore them.
---@param opts? GUI.AttachOptions
---@return fun() detach
function Context:attach(opts)
    opts = opts or {}
    if self._detach then self._detach() end
    local target = opts.target or love
    local saved, gui = {}, self

    local emulatingTouch = false
    local touchToggle = false
    local isPinch = false

    local function shouldEmulateTouch()
        if not opts.emulateTouch and not opts.emulateTouchKey then return false end
        if touchToggle then return true end
        if opts.emulateTouch == "always" then return true end
        if opts.emulateTouch then
            local lk = love and love.keyboard
            if lk and lk.isDown and (lk.isDown("lalt") or lk.isDown("ralt")) then
                return true
            end
        end
        return false
    end

    local function hook(name, make)
        saved[name] = { target[name] }
        local previous = target[name]
        target[name] = make(previous)
    end

    for _, name in ipairs(ATTACH_INPUT) do
        hook(name, function(previous)
            return function(...)
                if name == "keypressed" then
                    local key = ...
                    if opts.debugKey and key == opts.debugKey then
                        gui:setDebug(not gui:isDebug())
                    end
                    if opts.emulateTouchKey and key == opts.emulateTouchKey then
                        touchToggle = not touchToggle
                    end
                elseif name == "mousepressed" then
                    local x, y, button, istouch = ...
                    if button == 1 and not istouch and shouldEmulateTouch() then
                        emulatingTouch = true
                        local lk = love and love.keyboard
                        isPinch = lk and lk.isDown and (lk.isDown("lshift") or lk.isDown("rshift"))
                        if isPinch then
                            local lg = love and love.graphics
                            local cx = (lg and lg.getWidth() or 800) / 2
                            local cy = (lg and lg.getHeight() or 600) / 2
                            gui:touchpressed(1, cx, cy, 0, 0, 1)
                            gui:touchpressed(2, x, y, 0, 0, 1)
                        else
                            gui:touchpressed("emulated_touch", x, y, 0, 0, 1)
                            gui:mousepressed(x, y, 1, true, 1)
                        end
                        return true
                    end
                end
                local consumed = gui[name](gui, ...)
                if previous and not consumed then return previous(...) end
                return consumed
            end
        end)
    end
    for _, name in ipairs(ATTACH_PASSIVE) do
        hook(name, function(previous)
            return function(...)
                if name == "mousemoved" then
                    local x, y, dx, dy, istouch = ...
                    if emulatingTouch and not istouch then
                        if isPinch then
                            gui:touchmoved(2, x, y, dx, dy, 1)
                        else
                            gui:touchmoved("emulated_touch", x, y, dx, dy, 1)
                            gui:mousemoved(x, y, dx, dy, true)
                        end
                        return
                    end
                elseif name == "mousereleased" then
                    local x, y, button, istouch = ...
                    if emulatingTouch and button == 1 and not istouch then
                        emulatingTouch = false
                        if isPinch then
                            isPinch = false
                            local lg = love and love.graphics
                            local cx = (lg and lg.getWidth() or 800) / 2
                            local cy = (lg and lg.getHeight() or 600) / 2
                            gui:touchreleased(1, cx, cy, 0, 0, 1)
                            gui:touchreleased(2, x, y, 0, 0, 1)
                        else
                            gui:touchreleased("emulated_touch", x, y, 0, 0, 1)
                            gui:mousereleased(x, y, 1, true, 1)
                        end
                        return
                    end
                end
                gui[name](gui, ...)
                if previous then return previous(...) end
            end
        end)
    end
    hook("update", function(previous)
        return function(dt)
            gui:update(dt)
            if previous then return previous(dt) end
        end
    end)
    hook("resize", function(previous)
        return function(w, h)
            gui:resize(w, h)
            if opts.onResize then opts.onResize(w, h) end
            if previous then return previous(w, h) end
        end
    end)
    hook("draw", function(previous)
        return function(...)
            if opts.clear then
                local token = opts.clear == true and "window" or opts.clear --[[@as string]]
                local c = gui.theme:color(token)
                if c then love.graphics.clear(c) end
            end
            if previous then previous(...) end
            gui:draw()
        end
    end)

    local function detach()
        for name, s in pairs(saved) do target[name] = s[1] end
        if gui._detach == detach then gui._detach = nil end
    end
    self._detach = detach
    return detach
end

---Undoes `attach` (no-op if not attached).
function Context:detach()
    if self._detach then self._detach() end
end

--- Switches the theme (registered name, definition or Theme). Elements are re-laid out and
--- receive `onThemeChanged(theme)` (if defined), so they can drop theme-dependent caches.
---@param theme string|GUI.ThemeDefinition|GUI.Theme
---@return GUI.Theme
function Context:setTheme(theme)
    theme = Theme.resolve(theme)
    if theme == self.theme then return theme end
    self.theme = theme
    local function visit(el)
        el._layoutDirty = true -- metrics may change sizes; preserves the child⇒parent invariant
        if el.onThemeChanged then el:onThemeChanged(theme) end
        for _, child in ipairs(el.children) do visit(child) end
    end
    visit(self.root)
    self.needsLayout = true
    return theme
end

---Shortcut for `ctx.root:add`.
---@generic T: GUI.Element
---@param child T
---@param index? integer
---@return T
function Context:add(child, index, ...)
    return self.root:add(child, index, ...)
end

--- Window manager (created on first use, above the root's current children).
---@return GUI.WindowManager
function Context:getWindowManager()
    local m = self.windowManager
    if not m then
        m = require(base .. ".window.manager").new({
            name = "windows", w = self.root.w, h = self.root.h,
        })
        self.root:add(m)
        self.windowManager = m
    end
    return m
end

--- Returns the active state ID (the only place it is stored).
---@return any
function Context:getWorkspace()
    return self.workspace
end

--- Switches the active state: elements and windows tagged with another `workspace` stop being drawn,
--- updated and hit-tested, and those tagged with this one (or with none) come back. `nil` means the default
--- state (`Element.DEFAULT_WORKSPACE`). Focus, hover and the window manager's active window follow.
---@param id any
---@return self
function Context:setWorkspace(id)
    if id == nil then id = Element.DEFAULT_WORKSPACE end
    if self.workspace == id then return self end
    self.workspace = id
    if self.windowManager then self.windowManager:_onWorkspaceChanged() end
    self.input:validate() -- drops focus, hover, capture and drags that ended up hidden
    self.needsLayout = true
    return self
end

--- Enables or configures window docking on the context's WindowManager.
---@param enabled boolean
---@param opts? table
---@return GUI.WindowManager
function Context:setDocking(enabled, opts)
    local m = self:getWindowManager()
    if m.setDocking then m:setDocking(enabled, opts) end
    return m
end

--- Shortcut for ctx:getWindowManager():createWindow(props).
---@param props? GUI.WindowProps
---@return GUI.Window
function Context:createWindow(props)
    return self:getWindowManager():createWindow(props)
end

--- Shows a temporary notification toast in the corner of the screen.
--- Accepts either `ctx:toast(text, opts)` or `ctx:toast({ text = "...", ... })`.
---@param text string|table
---@param opts? GUI.ToastOptions
---@return GUI.Toast
function Context:toast(text, opts)
    local Toast = getLibrary().Toast
    if type(text) == "table" then
        opts = text
        text = opts.text or ""
    end
    return Toast.show(self, text, opts)
end

--- Builds a GUI subtree from a declarative Lua table (or JSON string) and attaches it to this context.
---@param spec GUI.NodeSpec|GUI.NodeSpec[]|string
---@param opts? GUI.BuildOptions
---@return GUI.Element root
---@return table<string, GUI.Element> refs
function Context:build(spec, opts)
    local o = {}
    if type(opts) == "table" then
        for k, v in pairs(opts) do o[k] = v end
    end
    o.context = self
    return DSL.build(spec, o)
end

--- Parses a JSON / JSONC string and builds the GUI subtree in this context.
---@param jsonStr string
---@param opts? GUI.BuildOptions
---@return GUI.Element root
---@return table<string, GUI.Element> refs
function Context:fromJSON(jsonStr, opts)
    local o = {}
    if type(opts) == "table" then
        for k, v in pairs(opts) do o[k] = v end
    end
    o.context = self
    return DSL.fromJSON(jsonStr, o)
end

--- Loads a declarative layout file (`.lua`, `.json`, or `.jsonc`) into this context.
---@param path string
---@param opts? GUI.BuildOptions
---@return GUI.Element root
---@return table<string, GUI.Element> refs
function Context:loadLayout(path, opts)
    local o = {}
    if type(opts) == "table" then
        for k, v in pairs(opts) do o[k] = v end
    end
    o.context = self
    return DSL.load(path, o)
end

Context.load = Context.loadLayout

--- Finds the first element in this context with `id` (or `name`) equal to `id`.
---@param id string
---@return GUI.Element|nil
function Context:getById(id)
    return DSL.getById(self.root, id)
end

Context.findById = Context.getById

--- Finds the first element in this context matching `selector` (`"#id"`, `".class"`, `"Button"`, or `fn(el)`).
---@param selector string|fun(el: GUI.Element): boolean
---@return GUI.Element|nil
function Context:query(selector)
    return DSL.query(self.root, selector)
end

--- Finds all elements in this context matching `selector`.
---@param selector string|fun(el: GUI.Element): boolean
---@return GUI.Element[]
function Context:queryAll(selector)
    return DSL.queryAll(self.root, selector)
end

--- Collects the current values of all interactive or bound elements in this context.
---@return table<string, any>
function Context:getValues()
    return DSL.getValues(self.root)
end

--- Updates elements in this context matching keys in `values` (`bind`, `id`, `name`, or radio `group`).
---@param values table<string, any>
---@param silent? boolean  # default true
---@return self
function Context:setValues(values, silent)
    DSL.setValues(self.root, values, silent)
    return self
end

--- Animates numeric/color fields of `target` (see render/animation.lua). Returns the Tween.
---@param target table
---@param props table<string, number|GUI.Color>
---@param opts? GUI.TweenOptions
---@return GUI.Tween
function Context:animate(target, props, opts)
    return self.animator:to(target, props, opts)
end

--- Frame order: input -> element update -> animations -> layout -> (draw).
--- Animations run before layout so geometry changes take effect in the same frame.
---@param dt number
function Context:update(dt)
    if self.debugOptions and self.debugOptions.stats then
        local stats = self.debugStats
        if not stats then stats = Stats.new(); self.debugStats = stats end
        stats:tick(dt)
    end
    self.input:update()
    self.gamepad:update(dt)
    self.touch:update(dt)
    self.root:update(dt)
    self.animator:update(dt)
    self:layout()
end

--- Recomputes only if something was invalidated.
function Context:layout()
    if not self.needsLayout then return end
    self.needsLayout = false
    self.root:layout()
end

--- The context's renderer (created on demand; also used for the widgets' text measurement).
---@return GUI.Renderer
function Context:getRenderer()
    local r = self.renderer
    if not r then
        r = Renderer.new({ scale = self.scale, fontFallbacks = self.fontFallbacks })
        self.renderer = r
    else
        r.scale = self.scale or 1
        if self.fontFallbacks and not r:getFontFallbacks() then
            r:setFontFallbacks(self.fontFallbacks)
        end
    end
    return r
end

--- Sets default font fallbacks for this context.
---@param ... any
---@return self
function Context:setFontFallbacks(...)
    local fb = Text.normalizeFallbacks(...)
    self.fontFallbacks = fb
    if self.renderer then
        self.renderer:setFontFallbacks(fb)
    end
    return self
end

--- Returns default font fallbacks for this context.
---@return (string|love.Font)[]|nil
function Context:getFontFallbacks()
    if self.renderer then
        return self.renderer:getFontFallbacks()
    end
    return self.fontFallbacks
end

function Context:draw()
    local r = self:getRenderer()
    r:begin()
    local focus = self.focus
    r.focusEl = focus.visible and focus.focused or nil -- see Element:draw
    self.root:draw(r, 0, 0)
    r.focusEl = nil
    if self.dnd and self.dnd:isActive() then
        self.dnd:draw(r)
    end
    if self.debugOptions then
        r:resetState()
        Debug.draw(self, r, self.debugOptions)
    end
    r:finish()
    local G = getLibrary()
    if G and G.PerfMonitor and G.PerfMonitor.captureGpuStats then
        G.PerfMonitor.captureGpuStats()
    end
end

--- Turns the debug overlay on/off (see render/debug.lua). `v`: true, false or an options table.
---@param v boolean|table
function Context:setDebug(v)
    self.debugOptions = Debug.options(v)
end

---@return boolean
function Context:isDebug()
    return self.debugOptions ~= nil
end

function Context:destroy()
    if self.dnd then self.dnd:cancel() end
    self.animator:cancelAll()
    self.root:destroy()
    if self.renderer then self.renderer.text:clear() end
end

return Context
