-- ColorPicker: saturation/value plane, hue bar, optional alpha bar, old/new swatches, hex field, RGB(A)
-- fields and an optional palette of ready colors. The plane and the bars are drawn with shaders.
--
--   local picker = GUI.ColorPicker.new({ color = { 0.9, 0.4, 0.1 }, w = 240, h = 330 })
--   picker:on("change", function(ev) print(ev.hex, ev.r, ev.g, ev.b, ev.a) end)
--   GUI.ColorPicker.show(gui, { color = "#336699", onSelect = function(c) print(c[1], c[2], c[3], c[4]) end })
--
-- Props: color (`{ r, g, b [, a] }` in 0..1 or a hex string; default white), alpha (alpha bar and field, true),
--        fields (RGB(A) number fields, true), showOld (the "before" swatch, true; clicking it goes back to it),
--        palette (list of colors shown as swatches).
-- "change" event (`ev.color` = `{ r, g, b, a }`, `ev.r/g/b/a`, `ev.hex` = "#rrggbb", with the alpha only when below 1) when the user or `setColor` changes the color
-- (not with `silent`). The hue is kept when the color becomes gray or black, so dragging the plane never loses it.
-- API: setColor(color [, silent]), getColor() -> { r, g, b, a }, getHex([withAlpha]), setOldColor(color).
-- `GUI.ColorPicker.show(gui, opts)` opens it in a modal window with OK / Cancel and returns the Window:
--   opts: title, color, alpha, w, h, modal (true), onChange(color) (live), onSelect(color), onCancel().
-- The parts are exported for custom pickers: `ColorPicker.Plane` (props hue, s, v; "change" with `ev.s`, `ev.v`),
-- `ColorPicker.Bar` (props value, kind = "hue"|"alpha", rgb; "change" with `ev.value`) and `ColorPicker.Swatch`
-- (props color; "action" with `ev.color`).
-- Style (`colorpicker`): bg, borderColor, borderWidth, markLight / markDark (selection marks), edge (swatch border).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Container = require(prefix .. ".container")
local Label = require(prefix .. ".label")
local Button = require(prefix .. ".button")
local TextInput = require(prefix .. ".text_input")
local SpinBox = require(prefix .. ".spinbox")
local base = prefix:gsub("%.widgets$", "")
local Color = require(base .. ".render.color")

local MARK_DARK, MARK_LIGHT = { 0, 0, 0, 0.9 }, { 1, 1, 1, 1 }
local EDGE_DIM = { 0, 0, 0, 0.5 }

local function clamp01(x) return math.min(math.max(x, 0), 1) end

---------------------------------------------------------------------------
-- Shaders
---------------------------------------------------------------------------

local WHITE_IMG -- white 2x2 image where the shaders draw

local function canvasImage()
    if not WHITE_IMG then
        local d = love.image.newImageData(2, 2)
        d:mapPixel(function() return 1, 1, 1, 1 end)
        WHITE_IMG = love.graphics.newImage(d)
        WHITE_IMG:setFilter("nearest", "nearest")
    end
    return WHITE_IMG
end

local CHECKER_IMG, CHECKER_QUAD
local CHECKER_CELL = 6
local CHECKER_SIZE = CHECKER_CELL * 2

local function getCheckerboard(gfx)
    if not CHECKER_IMG and love and love.image and gfx.newImage and gfx.newQuad then
        local d = love.image.newImageData(CHECKER_SIZE, CHECKER_SIZE)
        d:mapPixel(function(px, py)
            local isLight = (math.floor(px / CHECKER_CELL) + math.floor(py / CHECKER_CELL)) % 2 == 0
            local g = isLight and 0.80 or 0.55
            return g, g, g, 1
        end)
        CHECKER_IMG = gfx.newImage(d)
        CHECKER_IMG:setFilter("nearest", "nearest")
        CHECKER_IMG:setWrap("repeat", "repeat")
        CHECKER_QUAD = gfx.newQuad(0, 0, CHECKER_SIZE, CHECKER_SIZE, CHECKER_SIZE, CHECKER_SIZE)
    end
    return CHECKER_IMG, CHECKER_QUAD
end

local function drawCheckerboard(r, x, y, w, h)
    if w <= 0 or h <= 0 then return end
    local gfx = r.gfx
    local img, quad = getCheckerboard(gfx)
    if img and quad then
        quad:setViewport(x % CHECKER_SIZE, y % CHECKER_SIZE, w, h, CHECKER_SIZE, CHECKER_SIZE)
        gfx.setColor(1, 1, 1, r.alpha)
        gfx.draw(img, quad, x, y)
    else
        r:rect(x, y, w, h, { 0.67, 0.67, 0.67 })
    end
end


-- Shared GLSL functions.
local HSV = [[
vec3 hsv2rgb(vec3 c) {
    vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
    return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
]]

local shaders = {}
local function shader(name, body)
    if not shaders[name] then shaders[name] = love.graphics.newShader(HSV .. body) end
    return shaders[name]
end

-- Saturation (x) × value (y, top to bottom) plane for the hue `hue`.
local function svShader()
    return shader("sv", [[
        extern float hue;
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            return vec4(hsv2rgb(vec3(hue, uv.x, 1.0 - uv.y)), 1.0);
        }]])
end

local function hueShader()
    return shader("hue", [[
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            return vec4(hsv2rgb(vec3(uv.x, 1.0, 1.0)), 1.0);
        }]])
end

-- Alpha bar: checkerboard with color `rgb` going from transparent to opaque. `cell` in pixels.
local function alphaShader()
    return shader("alpha", [[
        extern vec3 rgb;
        extern float cell;
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            vec2 c = floor(sc / cell);
            float g = mod(c.x + c.y, 2.0) < 1.0 ? 0.80 : 0.55;
            return vec4(mix(vec3(g), rgb, uv.x), 1.0);
        }]])
end


---------------------------------------------------------------------------
-- Parts: drag base, plane, bar, swatch
---------------------------------------------------------------------------

-- Base of a drag control: captures the mouse and calls `self:pick(lx, ly)`.
---Extra fields of the parts' "action" (Swatch) and "change" (Plane) events.
---@class GUI.ColorPickerEvent : GUI.Event
---@field color number[]
---@field s number
---@field v number

---@class GUI.ColorDrag : GUI.Widget
---@field dragging boolean
---@field pick fun(self: GUI.ColorDrag, lx: number, ly: number)
---@field nudge? fun(self: GUI.ColorDrag, dx: number, dy: number)
local Drag = Widget:extend()
Drag.styleName = "colorpicker"

--- Replaceable in tests.
---@param ... string
---@return boolean
function Drag.isDown(...)
    return love and love.keyboard and love.keyboard.isDown(...) or false
end

function Drag:create(props)
    local el = Widget.create(self, props)
    el.focusable = true
    el.dragging = false
    return el
end

function Drag:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 then
        self.dragging = true
        self:captureMouse()
        self:pick(ev.lx, ev.ly)
    elseif t == "mousemove" and self.dragging then
        self:pick(ev.lx, ev.ly)
    elseif t == "mouseup" and ev.button == 1 then
        self.dragging = false
        self:releaseMouse()
    elseif t == "blur" then
        self.dragging = false
    elseif t == "keydown" and ev.target == self and self.nudge then
        local dx = (ev.key == "right" and 1 or ev.key == "left" and -1 or 0)
        local dy = (ev.key == "down" and 1 or ev.key == "up" and -1 or 0)
        if dx ~= 0 or dy ~= 0 then
            local step = Drag.isDown("lshift", "rshift") and 0.1 or 0.01
            self:nudge(dx * step, dy * step)
            ev:preventDefault()
        end
    end
end

---Saturation × value plane. Props: hue (0..1), s, v. "change" event (`ev.s`, `ev.v`).
---@class GUI.ColorPlane : GUI.ColorDrag
---@field new fun(props?: table): GUI.ColorPlane
---@field hue number
---@field s number
---@field v number
---@field set fun(self: GUI.ColorPlane, s: number, v: number, silent?: boolean)
local Plane = Drag:extend()
Plane.defaultW, Plane.defaultH = 240, 240

function Plane:create(props)
    local el = Drag.create(self, props)
    el.hue, el.s, el.v = el.hue or 0, el.s or 1, el.v or 1
    return el
end

function Plane:set(s, v, silent)
    s, v = clamp01(s), clamp01(v)
    if s == self.s and v == self.v then return end
    self.s, self.v = s, v
    if not silent then
        local ev = self._changeEv
        if not ev then ev = {}; self._changeEv = ev end
        ev.s, ev.v = s, v
        self:emit("change", ev)
    end
end

function Plane:pick(lx, ly)
    self:set(lx / math.max(self.w - 1, 1), 1 - ly / math.max(self.h - 1, 1))
end

function Plane:nudge(dx, dy) self:set(self.s + dx, self.v - dy) end
function Plane:measureSelf() return 160, 160 end

function Plane:drawSelf(r, x, y)
    local sh = svShader()
    sh:send("hue", self.hue)
    r:image(canvasImage(), x, y, self.w, self.h, nil, sh)
    local light = self:getStyle("markLight", MARK_LIGHT)
    local px, py = x + self.s * (self.w - 1), y + (1 - self.v) * (self.h - 1)
    r:border(px - 6, py - 6, 12, 12, self.v > 0.5 and self:getStyle("markDark", MARK_DARK) or light, 2, 6)
    if self:isFocused() then r:border(x, y, self.w, self.h, light, 1) end
end

---Horizontal hue bar (value 0..1) or alpha bar (`kind = "alpha"`, with `rgb`). "change" event (`ev.value`).
---@class GUI.ColorBar : GUI.ColorDrag
---@field new fun(props?: table): GUI.ColorBar
---@field value number
---@field kind? "hue"|"alpha"
---@field rgb number[]
---@field set fun(self: GUI.ColorBar, v: number, silent?: boolean)
local Bar = Drag:extend()

function Bar:create(props)
    local el = Drag.create(self, props)
    el.value = el.value or 0
    el.rgb = el.rgb or { 1, 0, 0 }
    return el
end

function Bar:set(v, silent)
    v = clamp01(v)
    if v == self.value then return end
    self.value = v
    if not silent then
        local ev = self._changeEv
        if not ev then ev = {}; self._changeEv = ev end
        ev.value = v
        self:emit("change", ev)
    end
end

function Bar:pick(lx) self:set(lx / math.max(self.w - 1, 1)) end
function Bar:nudge(dx) self:set(self.value + dx) end
function Bar:measureSelf() return 0, 20 end

function Bar:drawSelf(r, x, y)
    if self.kind == "alpha" then
        local sh = alphaShader()
        sh:send("rgb", self.rgb)
        sh:send("cell", 6)
        r:image(canvasImage(), x, y, self.w, self.h, nil, sh)
    else
        r:image(canvasImage(), x, y, self.w, self.h, nil, hueShader())
    end
    local light = self:getStyle("markLight", MARK_LIGHT)
    local px = x + self.value * (self.w - 1)
    r:rect(px - 3, y - 1, 6, self.h + 2, light, 2)
    r:border(px - 3, y - 1, 6, self.h + 2, self:getStyle("markDark", MARK_DARK), 1, 2)
    if self:isFocused() then r:border(x, y, self.w, self.h, light, 1) end
end

---Color swatch over a checkerboard. Props: color `{ r, g, b, a }`. "action" event on click (`ev.color`).
---@class GUI.ColorSwatch : GUI.Widget
---@field new fun(props?: table): GUI.ColorSwatch
---@field color number[]
local Swatch = Widget:extend()
Swatch.styleName = "colorpicker"

function Swatch:create(props)
    local el = Widget.create(self, props)
    el.color = el.color or { 0, 0, 0, 1 }
    el.focusable = true
    return el
end

function Swatch:measureSelf() return 28, 28 end

function Swatch:handleEvent(ev)
    if ev.type == "click" and ev.button == 1 then
        self:emit("action", { color = self.color })
    elseif ev.type == "keydown" and ev.target == self and (ev.key == "return" or ev.key == "space") then
        self:emit("action", { color = self.color })
        ev:preventDefault()
    end
end

function Swatch:drawSelf(r, x, y)
    local c = self.color
    local a = c[4] or 1
    if a < 1 then
        drawCheckerboard(r, x, y, self.w, self.h)
    end
    r:rect(x, y, self.w, self.h, c)
    local ctx = self:getContext()
    local hot = (ctx and ctx.input.hovered == self) or self:isFocused()
    r:border(x, y, self.w, self.h, hot and self:getStyle("markLight", MARK_LIGHT) or self:getStyle("edge", EDGE_DIM), hot and 2 or 1)
end

---------------------------------------------------------------------------
-- ColorPicker
---------------------------------------------------------------------------

---Properties of `GUI.ColorPicker.new`.
---@class GUI.ColorPickerProps : GUI.ContainerProps
---@field color? number[]|string      # `{ r, g, b [, a] }` in 0..1 or a hex string (default white)
---@field alpha? boolean              # alpha bar and field (default true)
---@field fields? boolean             # RGB(A) number fields (default true)
---@field showOld? boolean            # the "before" swatch (default true)
---@field palette? (number[]|string)[] # ready colors shown as swatches

---Color picker. `"change"` event (`ev.color`, `ev.r`, `ev.g`, `ev.b`, `ev.a`, `ev.hex`).
---@class GUI.ColorPicker : GUI.Container
---@field new fun(props?: GUI.ColorPickerProps): GUI.ColorPicker
---@field plane GUI.ColorPlane
---@field hueBar GUI.ColorBar
---@field alphaBar GUI.ColorBar|nil
---@field newSwatch GUI.ColorSwatch
---@field oldSwatch GUI.ColorSwatch|nil
---@field hexInput GUI.TextInput
---@field Plane GUI.ColorPlane
---@field Bar GUI.ColorBar
---@field Swatch GUI.ColorSwatch
local ColorPicker = Container:extend()
ColorPicker.styleName = "colorpicker"
ColorPicker.defaultW, ColorPicker.defaultH = 240, 330
ColorPicker.Plane, ColorPicker.Bar, ColorPicker.Swatch = Plane, Bar, Swatch

local CHANNELS = { "R", "G", "B", "A" }

-- `{ r, g, b, a }` from a table or hex text; nil when it is not a color.
local function toRgba(color)
    if type(color) == "string" then
        local r, g, b, a = Color.parseHex(color)
        return r and { r, g, b, a } or nil
    elseif type(color) == "table" then
        return { clamp01(color[1] or 0), clamp01(color[2] or 0), clamp01(color[3] or 0), clamp01(color[4] or 1) }
    end
end

function ColorPicker:create(props)
    local el = Container.create(self, props)
    local initial = toRgba(el.color) or { 1, 1, 1, 1 }
    el.color = nil
    el._hue, el._sat, el._val, el._alpha = 0, 0, 1, 1
    el.alpha = el.alpha ~= false
    el:setLayout("flex", { direction = "column", gap = 6, padding = 8 })

    el.plane = el:add(Plane.new({ layoutProps = { grow = 1, minH = 80 } }))
    el.hueBar = el:add(Bar.new({ layoutProps = { height = 20 } }))
    if el.alpha then el.alphaBar = el:add(Bar.new({ kind = "alpha", layoutProps = { height = 20 } })) end
    local function row(height)
        local line = el:add(Container.new({ transparent = true, layoutProps = { height = height } }))
        line:setLayout("flex", { direction = "row", gap = 4, align = "center" })
        return line
    end

    local preview = row(28)
    el.newSwatch = preview:add(Swatch.new({ layoutProps = { grow = 1, height = 28 } }))
    if el.showOld ~= false then
        el.oldSwatch = preview:add(Swatch.new({ layoutProps = { grow = 1, height = 28 } }))
        el.oldSwatch:on("action", function(ev) el:setColor(ev.color) end)
    end
    el.hexInput = preview:add(TextInput.new({ layoutProps = { width = 92, height = 26 } }))
    local function commitHex()
        local c = toRgba(el.hexInput:getText())
        if c then el:setColor(c) else el:_sync() end
    end
    el.hexInput:on("submit", commitHex)
    el.hexInput:on("blur", commitHex)

    el.channelFields = {}
    if el.fields ~= false then
        local line = row(26)
        for i = 1, el.alpha and 4 or 3 do
            line:add(Label.new({ text = CHANNELS[i], align = "center", layoutProps = { width = 9, height = 26 }, style = { fg = "@textDisabled" } }))
            local field = line:add(SpinBox.new({ min = 0, max = 255, step = 1, style = { padding = 2 }, layoutProps = { grow = 1, height = 26 } }))
            field:on("change", function(ev)
                local c = el:getColor()
                c[i] = ev.value / 255
                el:setColor(c)
            end)
            el.channelFields[i] = field
        end
    end

    if el.palette and #el.palette > 0 then
        local line = row(22)
        for _, color in ipairs(el.palette) do
            local sw = line:add(Swatch.new({ color = toRgba(color) or { 0, 0, 0, 1 }, layoutProps = { width = 22, height = 22 } }))
            sw:on("action", function(ev) el:setColor(ev.color) end)
        end
    end

    el.plane:on("change", function(ev) el._sat, el._val = ev.s, ev.v; el:_changed() end)
    el.hueBar:on("change", function(ev) el._hue = ev.value; el:_changed() end)
    if el.alphaBar then el.alphaBar:on("change", function(ev) el._alpha = ev.value; el:_changed() end) end

    el:setColor(initial, true)
    el:setOldColor(initial)
    return el
end

-- Pushes the stored HSVA into every part, without events. The hex field is left alone while it has focus.
function ColorPicker:_sync()
    local r, g, b = Color.hsvToRgb(self._hue, self._sat, self._val)
    local a = self._alpha
    self.plane.hue = self._hue
    self.plane:set(self._sat, self._val, true)
    self.hueBar:set(self._hue, true)
    if self.alphaBar then
        local rgb = self.alphaBar.rgb
        if not rgb then rgb = {}; self.alphaBar.rgb = rgb end
        rgb[1], rgb[2], rgb[3] = r, g, b
        self.alphaBar:set(a, true)
    end
    local sc = self.newSwatch.color
    if not sc then sc = {}; self.newSwatch.color = sc end
    sc[1], sc[2], sc[3], sc[4] = r, g, b, a
    if not self.hexInput:isFocused() then
        local hex = Color.toHex(r, g, b, a, self.alpha and a < 1)
        if self.hexInput:getText() ~= hex then
            self.hexInput:setText(hex, true)
        end
    end
    local ch = self.channelFields
    if ch and #ch > 0 then
        if not ch[1]:isFocused() then ch[1]:setValue(Color.byte(r), true) end
        if not ch[2]:isFocused() then ch[2]:setValue(Color.byte(g), true) end
        if not ch[3]:isFocused() then ch[3]:setValue(Color.byte(b), true) end
        if ch[4] and not ch[4]:isFocused() then ch[4]:setValue(Color.byte(a), true) end
    end
end

function ColorPicker:_changed()
    self:_sync()
    local r, g, b = Color.hsvToRgb(self._hue, self._sat, self._val)
    local a = self._alpha
    local hex = Color.toHex(r, g, b, a, self.alpha and a < 1)
    local c = { r, g, b, a }
    self:emit("change", { color = c, r = r, g = g, b = b, a = a, hex = hex })
end

---Sets the color (`{ r, g, b [, a] }` in 0..1 or hex text). Returns false for invalid text or no change.
---@param color number[]|string
---@param silent? boolean
---@return boolean changed
function ColorPicker:setColor(color, silent)
    local c = toRgba(color)
    if not c then return false end
    local h, s, v = Color.rgbToHsv(c[1], c[2], c[3])
    if s == 0 or v == 0 then h = self._hue end -- gray/black: the hue is meaningless, keep the last one
    local a = self.alpha and c[4] or 1
    if h == self._hue and s == self._sat and v == self._val and a == self._alpha then
        self:_sync()
        return false
    end
    self._hue, self._sat, self._val, self._alpha = h, s, v, a
    if silent then self:_sync() else self:_changed() end
    return true
end

---@return number[] color  # `{ r, g, b, a }`
function ColorPicker:getColor()
    local r, g, b = Color.hsvToRgb(self._hue, self._sat, self._val)
    return { r, g, b, self._alpha }
end

---@param withAlpha? boolean  # default: only when the alpha is below 1
---@return string
function ColorPicker:getHex(withAlpha)
    local c = self:getColor()
    return Color.toHex(c[1], c[2], c[3], c[4], withAlpha or c[4] < 1)
end

---Sets the color of the "before" swatch (the one a click goes back to).
---@param color number[]|string
function ColorPicker:setOldColor(color)
    local c = toRgba(color)
    if c and self.oldSwatch then self.oldSwatch.color = c end
end

---Opens a color picker in a modal window with OK / Cancel and returns the Window.
---@param gui GUI.Context
---@param opts? { title?: string, color?: number[]|string, alpha?: boolean, w?: number, h?: number, modal?: boolean, onChange?: fun(color: number[]), onSelect?: fun(color: number[]), onCancel?: fun() }
---@return GUI.Window
function ColorPicker.show(gui, opts)
    opts = opts or {}
    local w, h = opts.w or 300, opts.h or 460
    local win = gui:createWindow({ title = opts.title or "Pick a color", w = w, h = h, modal = opts.modal ~= false,
        minW = 240, minH = 380, minimizable = false, maximizable = false,
        x = math.floor((gui.root.w - w) / 2), y = math.floor((gui.root.h - h) / 3) })
    win.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
    local picker = win:add(ColorPicker.new({ color = opts.color, alpha = opts.alpha, transparent = true, layoutProps = { grow = 1 } }))
    win.picker = picker

    local bottom = win:add(Container.new({ transparent = true, layoutProps = { height = 28 } }))
    bottom:setLayout("flex", { direction = "row", gap = 6, justify = "end" })
    local cancel = bottom:add(Button.new({ text = "Cancel", layoutProps = { width = 90 } }))
    local ok = bottom:add(Button.new({ text = "OK", layoutProps = { width = 90 } }))

    local done = false
    if opts.onChange then picker:on("change", function(ev) opts.onChange(ev.color) end) end
    ok:on("action", function()
        done = true
        local c = picker:getColor()
        win:emit("select", { color = c })
        win:close()
        if opts.onSelect then opts.onSelect(c) end
    end)
    cancel:on("action", function() win:close() end)
    win:on("close", function()
        if done then return end
        done = true
        if opts.onCancel then opts.onCancel() end
    end)
    win:on("keydown", function(ev)
        if ev.key == "escape" and not ev.defaultPrevented then win:close() end
    end)
    return win
end

return ColorPicker
