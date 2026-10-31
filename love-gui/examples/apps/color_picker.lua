-- Seletor de cores: plano saturação/valor + barras de matiz e alfa (widgets próprios desenhados
-- com shader), sliders RGB/HSV, campo hexadecimal, formatos copiáveis, harmonias, contraste WCAG
-- e uma paleta de cores guardadas.
-- Uso: local app = require("love-gui.examples.apps.color_picker").build(gui); app:resize(w, h)
-- Como janela: build(gui, { window = { x = 80, y = 60 } }) cria uma `GUI.Window` e a devolve.
local GUI = require("love-gui")

local Picker = {}

---------------------------------------------------------------------------
-- Conversões de cor (puras, testáveis). Componentes em 0..1; h em 0..1.
---------------------------------------------------------------------------

---@return number r, number g, number b
function Picker.hsvToRgb(h, s, v)
    h = (h % 1) * 6
    local i = math.floor(h)
    local f = h - i
    local p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    i = i % 6
    if i == 0 then return v, t, p
    elseif i == 1 then return q, v, p
    elseif i == 2 then return p, v, t
    elseif i == 3 then return p, q, v
    elseif i == 4 then return t, p, v
    else return v, p, q end
end

---@return number h, number s, number v
function Picker.rgbToHsv(r, g, b)
    local max, min = math.max(r, g, b), math.min(r, g, b)
    local d = max - min
    local h = 0
    if d > 0 then
        if max == r then h = ((g - b) / d) % 6
        elseif max == g then h = (b - r) / d + 2
        else h = (r - g) / d + 4 end
        h = h / 6
    end
    return h, max == 0 and 0 or d / max, max
end

---@return number h, number s, number l
function Picker.rgbToHsl(r, g, b)
    local max, min = math.max(r, g, b), math.min(r, g, b)
    local l = (max + min) / 2
    local d = max - min
    if d == 0 then return 0, 0, l end
    local h = Picker.rgbToHsv(r, g, b)
    return h, d / (1 - math.abs(2 * l - 1)), l
end

local function byte(x) return math.floor(math.min(math.max(x, 0), 1) * 255 + 0.5) end

---@return string  # "#rrggbb" ou "#rrggbbaa" se `withAlpha`
function Picker.toHex(r, g, b, a, withAlpha)
    local s = string.format("#%02x%02x%02x", byte(r), byte(g), byte(b))
    if withAlpha then s = s .. string.format("%02x", byte(a or 1)) end
    return s
end

---Aceita "#rgb", "#rrggbb", "#rrggbbaa" (o # é opcional). Retorna r, g, b, a ou nil.
---@param str string
---@return number|nil r, number|nil g, number|nil b, number|nil a
function Picker.parseHex(str)
    local h = (str or ""):match("^%s*#?(%x+)%s*$")
    if not h then return nil end
    if #h == 3 then h = h:gsub(".", "%0%0") end
    if #h ~= 6 and #h ~= 8 then return nil end
    local function c(i) return tonumber(h:sub(i, i + 1), 16) / 255 end
    return c(1), c(3), c(5), #h == 8 and c(7) or 1
end

local function lin(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end

---Luminância relativa (WCAG).
function Picker.luminance(r, g, b)
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end

---Razão de contraste (WCAG) entre duas luminâncias.
function Picker.contrast(l1, l2)
    if l1 < l2 then l1, l2 = l2, l1 end
    return (l1 + 0.05) / (l2 + 0.05)
end

---Esquemas de harmonia: lista de deslocamentos de matiz em graus.
Picker.harmonies = {
    { name = "Complementar", offsets = { 180 } },
    { name = "Análoga", offsets = { -30, 30 } },
    { name = "Tríade", offsets = { 120, 240 } },
    { name = "Complementar dividida", offsets = { 150, 210 } },
    { name = "Tétrade", offsets = { 90, 180, 270 } },
}

---------------------------------------------------------------------------
-- Widgets próprios
---------------------------------------------------------------------------

local Widget = GUI.Widget
local WHITE_IMG -- imagem 2x2 branca onde os shaders desenham

local function canvasImage()
    if not WHITE_IMG then
        local d = love.image.newImageData(2, 2)
        d:mapPixel(function() return 1, 1, 1, 1 end)
        WHITE_IMG = love.graphics.newImage(d)
        WHITE_IMG:setFilter("nearest", "nearest")
    end
    return WHITE_IMG
end

-- Funções GLSL compartilhadas.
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

-- Plano saturação (x) × valor (y, de cima para baixo) para o matiz `hue`.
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

-- Barra de alfa: xadrez com a cor `rgb` indo de transparente a opaca. `cell` em pixels.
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

local function checkerShader()
    return shader("checker", [[
        extern vec4 rgba;
        extern float cell;
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            vec2 c = floor(sc / cell);
            float g = mod(c.x + c.y, 2.0) < 1.0 ? 0.80 : 0.55;
            return vec4(mix(vec3(g), rgba.rgb, rgba.a), 1.0);
        }]])
end

local MARK_DARK, MARK_LIGHT = { 0, 0, 0, 0.9 }, { 1, 1, 1, 1 }
local EDGE_DIM = { 0, 0, 0, 0.5 }

-- Base de um controle por arraste: captura o mouse e chama `self:pick(lx, ly)`.
---Campos extras dos eventos "action" (Swatch) e "change" (SVPlane) deste arquivo.
---@class Picker.Event : GUI.Event
---@field color number[]
---@field s number
---@field v number

---@class Picker.Drag : GUI.Widget
---@field dragging boolean
---@field pick fun(self: Picker.Drag, lx: number, ly: number)
---@field nudge? fun(self: Picker.Drag, dx: number, dy: number)
local Drag = Widget:extend()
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
            local step = love.keyboard.isDown("lshift", "rshift") and 0.1 or 0.01
            self:nudge(dx * step, dy * step)
            ev:preventDefault()
        end
    end
end

local function clamp01(x) return math.min(math.max(x, 0), 1) end

---Plano saturação × valor. Props: hue (0..1), s, v. Evento "change" (`ev.s`, `ev.v`).
---@class Picker.SVPlane : Picker.Drag
---@field new fun(props?: table): Picker.SVPlane
---@field hue number
---@field s number
---@field v number
---@field set fun(self: Picker.SVPlane, s: number, v: number, silent?: boolean)
local SVPlane = Drag:extend()
SVPlane.styleName = "container"
SVPlane.defaultW, SVPlane.defaultH = 240, 240
function SVPlane:create(props)
    local el = Drag.create(self, props)
    el.hue, el.s, el.v = el.hue or 0, el.s or 1, el.v or 1
    return el
end
function SVPlane:set(s, v, silent)
    s, v = clamp01(s), clamp01(v)
    if s == self.s and v == self.v then return end
    self.s, self.v = s, v
    if not silent then self:emit("change", { s = s, v = v }) end
end
function SVPlane:pick(lx, ly)
    self:set(lx / math.max(self.w - 1, 1), 1 - ly / math.max(self.h - 1, 1))
end
function SVPlane:nudge(dx, dy) self:set(self.s + dx, self.v - dy) end
function SVPlane:measureSelf() return 160, 160 end
function SVPlane:drawSelf(r, x, y)
    local sh = svShader()
    sh:send("hue", self.hue)
    r:image(canvasImage(), x, y, self.w, self.h, nil, sh)
    local px, py = x + self.s * (self.w - 1), y + (1 - self.v) * (self.h - 1)
    local mark = self.v > 0.5 and MARK_DARK or MARK_LIGHT
    r:border(px - 6, py - 6, 12, 12, mark, 2, 6)
    if self:isFocused() then r:border(x, y, self.w, self.h, MARK_LIGHT, 1) end
end

---Barra horizontal de matiz (value 0..1) ou de alfa (kind = "alpha", com `rgb`).
---@class Picker.Bar : Picker.Drag
---@field new fun(props?: table): Picker.Bar
---@field value number
---@field kind? "hue"|"alpha"
---@field rgb number[]
---@field set fun(self: Picker.Bar, v: number, silent?: boolean)
local Bar = Drag:extend()
Bar.styleName = "container"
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
    if not silent then self:emit("change", { value = v }) end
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
    local px = x + self.value * (self.w - 1)
    r:rect(px - 3, y - 1, 6, self.h + 2, MARK_LIGHT, 2)
    r:border(px - 3, y - 1, 6, self.h + 2, MARK_DARK, 1, 2)
    if self:isFocused() then r:border(x, y, self.w, self.h, MARK_LIGHT, 1) end
end

---Amostra de cor. Props: color {r,g,b,a}, selectable. Evento "action" ao clicar.
---@class Picker.Swatch : GUI.Widget
---@field new fun(props?: table): Picker.Swatch
---@field color number[]
local Swatch = Widget:extend()
Swatch.styleName = "container"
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
    local sh = checkerShader()
    local rgba = self._rgba
    if not rgba then rgba = {}; self._rgba = rgba end -- reaproveitada: evita uma tabela por quadro
    rgba[1], rgba[2], rgba[3], rgba[4] = c[1], c[2], c[3], c[4] or 1
    sh:send("rgba", rgba)
    sh:send("cell", 6)
    r:image(canvasImage(), x, y, self.w, self.h, nil, sh)
    local ctx = self:getContext()
    local hot = (ctx and ctx.input.hovered == self) or self:isFocused()
    r:border(x, y, self.w, self.h, hot and MARK_LIGHT or EDGE_DIM, hot and 2 or 1)
end

---------------------------------------------------------------------------
-- Aplicativo
---------------------------------------------------------------------------

local AUTO = { width = "auto", height = "auto" }

---@param gui GUI.Context
---@param opts? { window?: table|boolean }  # `window`: props da janela
function Picker.build(gui, opts)
    local win
    local app = GUI.Container.new({ transparent = true, w = gui.root.w, h = gui.root.h })
    app:setLayout("flex", { direction = "row", gap = 12, padding = 12 })
    if opts and opts.window then
        local props = type(opts.window) == "table" and opts.window or {}
        win = gui:createWindow({ title = props.title or "Seletor de cores", x = props.x or 100, y = props.y or 40,
            w = props.w or 800, h = props.h or 520, minW = 560, minH = 420 })
        win.content:setLayout("flex", { direction = "column" })
        app.layoutProps = { grow = 1 }
        win:add(app)
    else
        gui:add(app)
    end

    -- Estado: HSV + alfa são a fonte da verdade (preserva o matiz quando s = 0 ou v = 0).
    local c = { h = 0.58, s = 0.65, v = 0.9, a = 1 }
    local initial = { 0, 0, 0, 1 } -- cor "anterior" (para comparar)
    local updating = false
    local ui = {}

    local function rgb() return Picker.hsvToRgb(c.h, c.s, c.v) end
    local function say(text, kind) GUI.Toast.show(gui, text, { kind = kind or "info", duration = 1.5 }) end

    ---------------------------------------------------------------- coluna esquerda
    local left = app:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 3 } }))
    left:setLayout("flex", { direction = "column", gap = 10 })
    ui.plane = left:add(SVPlane.new({ layoutProps = { grow = 1 } }))
    ui.hue = left:add(Bar.new({ layoutProps = { height = 22 } }))
    ui.alpha = left:add(Bar.new({ kind = "alpha", layoutProps = { height = 22 } }))

    -- Comparação nova × anterior
    local cmp = left:add(GUI.Container.new({ transparent = true, layoutProps = { height = 44 } }))
    cmp:setLayout("flex", { direction = "row", gap = 0, align = "stretch" })
    ui.newSwatch = cmp:add(Swatch.new({ layoutProps = { grow = 1 } }))
    ui.oldSwatch = cmp:add(Swatch.new({ layoutProps = { grow = 1 } }))
    ui.oldSwatch:on("action", function(ev)
        ---@cast ev Picker.Event
        local h, s, v = Picker.rgbToHsv(ev.color[1], ev.color[2], ev.color[3])
        ui.set(h, s, v, ev.color[4])
    end)

    ---------------------------------------------------------------- coluna direita
    local right = app:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 2 } }))
    right:setLayout("flex", { direction = "column", gap = 6 })

    -- Sliders com rótulo e valor
    local sliders = {}
    local function sliderRow(key, label, max, fmt, apply)
        local row = right:add(GUI.Container.new({ transparent = true, layoutProps = { height = 20 } }))
        row:setLayout("flex", { direction = "row", gap = 6, align = "center" })
        row:add(GUI.Label.new({ text = label, layoutProps = { width = 18, height = "auto" } }))
        local sl = row:add(GUI.Slider.new({ min = 0, max = max, step = 1, layoutProps = { grow = 1, height = "auto" } }))
        local val = row:add(GUI.Label.new({ text = "0", align = "right", layoutProps = { width = 40, height = "auto" } }))
        sl:on("change", function(ev) if not updating then apply(ev.value) end end)
        sliders[key] = { slider = sl, label = val, fmt = fmt }
    end
    local function fromRgb(idx)
        return function(value)
            local rgbv = { rgb() }
            rgbv[idx] = value / 255
            local h, s, v = Picker.rgbToHsv(rgbv[1], rgbv[2], rgbv[3])
            -- preserva o matiz quando a cor fica acromática
            if s == 0 or v == 0 then h = c.h end
            ui.set(h, s, v)
        end
    end
    sliderRow("r", "R", 255, "%d", fromRgb(1))
    sliderRow("g", "G", 255, "%d", fromRgb(2))
    sliderRow("b", "B", 255, "%d", fromRgb(3))
    sliderRow("h", "H", 360, "%d°", function(x) ui.set(x / 360, c.s, c.v) end)
    sliderRow("s", "S", 100, "%d%%", function(x) ui.set(c.h, x / 100, c.v) end)
    sliderRow("v", "V", 100, "%d%%", function(x) ui.set(c.h, c.s, x / 100) end)
    sliderRow("a", "A", 100, "%d%%", function(x) ui.set(c.h, c.s, c.v, x / 100) end)

    -- Hexadecimal
    local hexRow = right:add(GUI.Container.new({ transparent = true, layoutProps = { height = 26 } }))
    hexRow:setLayout("flex", { direction = "row", gap = 6, align = "center" })
    hexRow:add(GUI.Label.new({ text = "Hex", layoutProps = { width = 30, height = "auto" } }))
    ui.hex = hexRow:add(GUI.TextInput.new({ maxLength = 9, layoutProps = { grow = 1 } }))
    local function applyHex()
        local r, g, b, a = Picker.parseHex(ui.hex:getText())
        if not r then say("Hex inválido", "error") ui.refresh() return end
        local h, s, v = Picker.rgbToHsv(r, g, b)
        if s == 0 or v == 0 then h = c.h end
        ui.set(h, s, v, a)
    end
    ui.hex:on("submit", applyHex)
    ui.hex:on("blur", applyHex)

    -- Formatos copiáveis
    ui.formats = {}
    local function formatRow(label, build)
        local row = right:add(GUI.Container.new({ transparent = true, layoutProps = { height = 24 } }))
        row:setLayout("flex", { direction = "row", gap = 6, align = "center" })
        row:add(GUI.Label.new({ text = label, layoutProps = { width = 44, height = "auto" } }))
        local field = row:add(GUI.TextInput.new({ readOnly = true, layoutProps = { grow = 1 } }))
        local copy = row:add(GUI.Button.new({ text = "Copiar", layoutProps = { width = 64 } }))
        copy:on("action", function()
            love.system.setClipboardText(field:getText())
            say("Copiado: " .. field:getText())
        end)
        ui.formats[#ui.formats + 1] = { field = field, build = build }
    end
    formatRow("CSS", function()
        local r, g, b = rgb()
        if c.a < 1 then return string.format("rgba(%d, %d, %d, %.2f)", byte(r), byte(g), byte(b), c.a) end
        return string.format("rgb(%d, %d, %d)", byte(r), byte(g), byte(b))
    end)
    formatRow("HSL", function()
        local h, s, l = Picker.rgbToHsl(rgb())
        return string.format("hsl(%d, %d%%, %d%%)", math.floor(h * 360 + 0.5), math.floor(s * 100 + 0.5), math.floor(l * 100 + 0.5))
    end)
    formatRow("LÖVE", function()
        local r, g, b = rgb()
        return string.format("{ %.3f, %.3f, %.3f, %.2f }", r, g, b, c.a)
    end)

    -- Contraste
    ui.contrast = right:add(GUI.Label.new({ text = "", wrap = true, markup = true, layoutProps = { height = "auto" } }))

    -- Harmonias
    local harmRow = right:add(GUI.Container.new({ transparent = true, layoutProps = { height = 26 } }))
    harmRow:setLayout("flex", { direction = "row", gap = 6, align = "center" })
    harmRow:add(GUI.Label.new({ text = "Harmonia", layoutProps = { width = 64, height = "auto" } }))
    local opts = {}
    for i, hm in ipairs(Picker.harmonies) do opts[i] = hm.name end
    ui.harmony = harmRow:add(GUI.Dropdown.new({ options = opts, selected = 1, layoutProps = { grow = 1 } }))
    ui.harmony:on("change", function() ui.refresh() end)
    ui.harmonyBox = right:add(GUI.Container.new({ transparent = true, layoutProps = { height = 30 } }))
    ui.harmonyBox:setLayout("flex", { direction = "row", gap = 4, align = "stretch" })

    -- Paleta
    local palHead = right:add(GUI.Container.new({ transparent = true, layoutProps = { height = 26 } }))
    palHead:setLayout("flex", { direction = "row", gap = 6, align = "stretch" })
    palHead:add(GUI.Label.new({ text = "Paleta", layoutProps = { grow = 1, height = "auto" } }))
    local add = palHead:add(GUI.Button.new({ text = "+ Guardar", layoutProps = { width = 90 } }))
    local clear = palHead:add(GUI.Button.new({ text = "Limpar", layoutProps = { width = 70 } }))
    ui.palette = right:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } }))
    ui.palette:setLayout("flex", { direction = "row", wrap = true, gap = 4, crossGap = 4, align = "start" })
    ui.saved = {}

    local function paletteSwatch(color)
        local sw = Swatch.new({ color = color, w = 28, h = 28, layoutProps = { width = 28, height = 28 } })
        sw:on("action", function(ev)
            ---@cast ev Picker.Event
            local h, s, v = Picker.rgbToHsv(ev.color[1], ev.color[2], ev.color[3])
            ui.set(h, s, v, ev.color[4])
        end)
        return ui.palette:add(sw)
    end
    function ui.save()
        local r, g, b = rgb()
        local color = { r, g, b, c.a }
        for _, s in ipairs(ui.saved) do
            if math.abs(s[1] - r) + math.abs(s[2] - g) + math.abs(s[3] - b) + math.abs(s[4] - c.a) < 1e-6 then
                say("Já está na paleta") return
            end
        end
        ui.saved[#ui.saved + 1] = color
        paletteSwatch(color)
    end
    add:on("action", ui.save)
    clear:on("action", function()
        ui.saved = {}
        for i = #ui.palette.children, 1, -1 do ui.palette.children[i]:destroy() end
    end)

    -- Atalhos
    gui.keyboard:bind("ctrl+s", ui.save, { scope = win })
    gui.keyboard:bind("ctrl+c", function()
        if gui.focus.focused and gui.focus.focused.field then return false end -- deixa o campo copiar
        love.system.setClipboardText(Picker.toHex(rgb()) .. (c.a < 1 and string.format("%02x", byte(c.a)) or ""))
        say("Hex copiado")
    end, { scope = win })

    ---------------------------------------------------------------- sincronização
    -- Atualiza todos os controles a partir de `c` (sem disparar eventos).
    function ui.refresh()
        updating = true
        local r, g, b = rgb()
        ui.plane.hue = c.h
        ui.plane:set(c.s, c.v, true)
        ui.hue:set(c.h, true)
        ui.alpha.rgb = { r, g, b }
        ui.alpha:set(c.a, true)
        ui.newSwatch.color = { r, g, b, c.a }
        ui.oldSwatch.color = initial

        local vals = { r = byte(r), g = byte(g), b = byte(b), h = math.floor(c.h * 360 + 0.5) % 361,
            s = math.floor(c.s * 100 + 0.5), v = math.floor(c.v * 100 + 0.5), a = math.floor(c.a * 100 + 0.5) }
        for key, sl in pairs(sliders) do
            sl.slider:setValue(vals[key], true)
            sl.label.text = string.format(sl.fmt, vals[key]) -- largura fixa: sem relayout
        end
        local hex = Picker.toHex(r, g, b, c.a, c.a < 1)
        if ui.hex:getText() ~= hex and not ui.hex:isFocused() then ui.hex:setText(hex, true) end
        for _, f in ipairs(ui.formats) do f.field:setText(f.build(), true) end

        -- contraste com branco e preto
        local lum = Picker.luminance(r, g, b)
        local function grade(ratio)
            return ratio >= 7 and "AAA" or ratio >= 4.5 and "AA" or ratio >= 3 and "AA grande" or "falha"
        end
        local cw, cb = Picker.contrast(lum, 1), Picker.contrast(lum, 0)
        ui.contrast:setMarkup(true)
        ui.contrast:setText(string.format("Contraste: branco %.2f (%s) · preto %.2f (%s)", cw, grade(cw), cb, grade(cb)))

        -- harmonias
        local hm = Picker.harmonies[ui.harmony:getSelected() or 1]
        for i = #ui.harmonyBox.children, 1, -1 do ui.harmonyBox.children[i]:destroy() end
        local function add(h)
            local hr, hg, hb = Picker.hsvToRgb(h, c.s, c.v)
            local sw = Swatch.new({ color = { hr, hg, hb, 1 }, layoutProps = { grow = 1 } })
            sw:on("action", function(ev)
                ui.set(h % 1, c.s, c.v)
            end)
            ui.harmonyBox:add(sw)
        end
        add(c.h)
        for _, off in ipairs(hm.offsets) do add(c.h + off / 360) end
        updating = false
    end

    ---@param h number
    ---@param s number
    ---@param v number
    ---@param a? number
    function ui.set(h, s, v, a)
        c.h, c.s, c.v = h % 1, clamp01(s), clamp01(v)
        if a then c.a = clamp01(a) end
        ui.refresh()
    end

    ui.plane:on("change", function(ev)
        ---@cast ev Picker.Event
        if not updating then ui.set(c.h, ev.s, ev.v) end
    end)
    ui.hue:on("change", function(ev) if not updating then ui.set(ev.value, c.s, c.v) end end)
    ui.alpha:on("change", function(ev) if not updating then ui.set(c.h, c.s, c.v, ev.value) end end)

    -- Cor "anterior" = a cor inicial; ao guardar na paleta ela não muda.
    initial = { rgb() }
    initial[4] = c.a
    ui.refresh()

    app.picker = { state = c, ui = ui, set = ui.set, rgb = rgb }
    if win then
        win.picker = app.picker
        return win
    end
    function app:resize(w, h) self:setSize(w, h) end
    return app
end

return Picker
