-- Color picker: saturation/value plane + hue and alpha bars (custom widgets drawn
-- with shaders), RGB/HSV sliders, hex field, copyable formats, harmonies, WCAG contrast
-- and a palette of saved colors.
-- Use: local app = require("love-gui.examples.apps.color_picker").build(gui); app:resize(w, h)
-- As a window: build(gui, { window = { x = 80, y = 60 } }) creates a `GUI.Window` and returns it.
local GUI = require("love-gui")
local Color = require("love-gui.render.color")

local Picker = {}

---------------------------------------------------------------------------
-- Color conversions (pure, testable): see render/color.lua. Components in 0..1; h in 0..1.
---------------------------------------------------------------------------

Picker.hsvToRgb, Picker.rgbToHsv, Picker.rgbToHsl = Color.hsvToRgb, Color.rgbToHsv, Color.rgbToHsl
Picker.toHex, Picker.parseHex = Color.toHex, Color.parseHex
Picker.luminance, Picker.contrast = Color.luminance, Color.contrast

local byte = Color.byte

---Harmony schemes: list of hue offsets in degrees.
Picker.harmonies = {
    { name = "Complementary", offsets = { 180 } },
    { name = "Analogous", offsets = { -30, 30 } },
    { name = "Triad", offsets = { 120, 240 } },
    { name = "Split complementary", offsets = { 150, 210 } },
    { name = "Tetrad", offsets = { 90, 180, 270 } },
}

---------------------------------------------------------------------------
-- Parts (widgets/color_picker.lua)
---------------------------------------------------------------------------

local SVPlane, Bar, Swatch = GUI.ColorPicker.Plane, GUI.ColorPicker.Bar, GUI.ColorPicker.Swatch
local function clamp01(x) return math.min(math.max(x, 0), 1) end

---------------------------------------------------------------------------
-- Application
---------------------------------------------------------------------------

local AUTO = { width = "auto", height = "auto" }

---@param gui GUI.Context
---@param opts? { window?: table|boolean }  # `window`: window props
function Picker.build(gui, opts)
    local win
    local app = GUI.Container.new({ transparent = true, w = gui.root.w, h = gui.root.h })
    app:setLayout("flex", { direction = "row", gap = 12, padding = 12 })
    if opts and opts.window then
        local props = type(opts.window) == "table" and opts.window or {}
        win = gui:createWindow({ title = props.title or "Color picker", x = props.x or 100, y = props.y or 40,
            w = props.w or 800, h = props.h or 520, minW = 560, minH = 420 })
        win.content:setLayout("flex", { direction = "column" })
        app.layoutProps = { grow = 1 }
        win:add(app)
    else
        gui:add(app)
    end

    -- State: HSV + alpha are the source of truth (preserves the hue when s = 0 or v = 0).
    local c = { h = 0.58, s = 0.65, v = 0.9, a = 1 }
    local initial = { 0, 0, 0, 1 } -- "previous" color (to compare)
    local updating = false
    local ui = {}

    local function rgb() return Picker.hsvToRgb(c.h, c.s, c.v) end
    local function say(text, kind) GUI.Toast.show(gui, text, { kind = kind or "info", duration = 1.5 }) end

    ---------------------------------------------------------------- left column
    local left = app:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 3 } }))
    left:setLayout("flex", { direction = "column", gap = 10 })
    ui.plane = left:add(SVPlane.new({ layoutProps = { grow = 1 } }))
    ui.hue = left:add(Bar.new({ layoutProps = { height = 22 } }))
    ui.alpha = left:add(Bar.new({ kind = "alpha", layoutProps = { height = 22 } }))

    -- New × previous comparison
    local cmp = left:add(GUI.Container.new({ transparent = true, layoutProps = { height = 44 } }))
    cmp:setLayout("flex", { direction = "row", gap = 0, align = "stretch" })
    ui.newSwatch = cmp:add(Swatch.new({ layoutProps = { grow = 1 } }))
    ui.oldSwatch = cmp:add(Swatch.new({ layoutProps = { grow = 1 } }))
    ui.oldSwatch:on("action", function(ev)
        local h, s, v = Picker.rgbToHsv(ev.color[1], ev.color[2], ev.color[3])
        ui.set(h, s, v, ev.color[4])
    end)

    ---------------------------------------------------------------- right column
    local right = app:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 2 } }))
    right:setLayout("flex", { direction = "column", gap = 6 })

    -- Sliders with label and value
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
            -- preserves the hue when the color becomes achromatic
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
        if not (r and g and b) then say("Invalid hex", "error") ui.refresh() return end
        local h, s, v = Picker.rgbToHsv(r, g, b)
        if s == 0 or v == 0 then h = c.h end
        ui.set(h, s, v, a)
    end
    ui.hex:on("submit", applyHex)
    ui.hex:on("blur", applyHex)

    -- Copyable formats
    ui.formats = {}
    local function formatRow(label, build)
        local row = right:add(GUI.Container.new({ transparent = true, layoutProps = { height = 24 } }))
        row:setLayout("flex", { direction = "row", gap = 6, align = "center" })
        row:add(GUI.Label.new({ text = label, layoutProps = { width = 44, height = "auto" } }))
        local field = row:add(GUI.TextInput.new({ readOnly = true, layoutProps = { grow = 1 } }))
        local copy = row:add(GUI.Button.new({ text = "Copy", layoutProps = { width = 64 } }))
        copy:on("action", function()
            love.system.setClipboardText(field:getText())
            say("Copied: " .. field:getText())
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

    -- Contrast
    ui.contrast = right:add(GUI.Label.new({ text = "", wrap = true, markup = true, layoutProps = { height = "auto" } }))

    -- Harmonies
    local harmRow = right:add(GUI.Container.new({ transparent = true, layoutProps = { height = 26 } }))
    harmRow:setLayout("flex", { direction = "row", gap = 6, align = "center" })
    harmRow:add(GUI.Label.new({ text = "Harmony", layoutProps = { width = 64, height = "auto" } }))
    local opts = {}
    for i, hm in ipairs(Picker.harmonies) do opts[i] = hm.name end
    ui.harmony = harmRow:add(GUI.Dropdown.new({ options = opts, selected = 1, layoutProps = { grow = 1 } }))
    ui.harmony:on("change", function() ui.refresh() end)
    ui.harmonyBox = right:add(GUI.Container.new({ transparent = true, layoutProps = { height = 30 } }))
    ui.harmonyBox:setLayout("flex", { direction = "row", gap = 4, align = "stretch" })

    -- Palette
    local palHead = right:add(GUI.Container.new({ transparent = true, layoutProps = { height = 26 } }))
    palHead:setLayout("flex", { direction = "row", gap = 6, align = "stretch" })
    palHead:add(GUI.Label.new({ text = "Palette", layoutProps = { grow = 1, height = "auto" } }))
    local add = palHead:add(GUI.Button.new({ text = "+ Save", layoutProps = { width = 90 } }))
    local clear = palHead:add(GUI.Button.new({ text = "Clear", layoutProps = { width = 70 } }))
    ui.palette = right:add(GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } }))
    ui.palette:setLayout("flex", { direction = "row", wrap = true, gap = 4, crossGap = 4, align = "start" })
    ui.saved = {}

    local function paletteSwatch(color)
        local sw = Swatch.new({ color = color, w = 28, h = 28, layoutProps = { width = 28, height = 28 } })
        sw:on("action", function(ev)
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
                say("Already in the palette") return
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

    -- Shortcuts
    gui.keyboard:bind("ctrl+s", ui.save, { scope = win })
    gui.keyboard:bind("ctrl+c", function()
        if gui.focus.focused and gui.focus.focused.field then return false end -- lets the field copy
        love.system.setClipboardText(Picker.toHex(rgb()) .. (c.a < 1 and string.format("%02x", byte(c.a)) or ""))
        say("Hex copied")
    end, { scope = win })

    ---------------------------------------------------------------- synchronization
    -- Updates all the controls from `c` (without firing events).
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
            sl.label.text = string.format(sl.fmt, vals[key]) -- fixed width: no relayout
        end
        local hex = Picker.toHex(r, g, b, c.a, c.a < 1)
        if ui.hex:getText() ~= hex and not ui.hex:isFocused() then ui.hex:setText(hex, true) end
        for _, f in ipairs(ui.formats) do f.field:setText(f.build(), true) end

        -- contrast with white and black
        local lum = Picker.luminance(r, g, b)
        local function grade(ratio)
            return ratio >= 7 and "AAA" or ratio >= 4.5 and "AA" or ratio >= 3 and "AA large" or "fail"
        end
        local cw, cb = Picker.contrast(lum, 1), Picker.contrast(lum, 0)
        ui.contrast:setMarkup(true)
        ui.contrast:setText(string.format("Contrast: white %.2f (%s) · black %.2f (%s)", cw, grade(cw), cb, grade(cb)))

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
        if not updating then ui.set(c.h, ev.s, ev.v) end
    end)
    ui.hue:on("change", function(ev) if not updating then ui.set(ev.value, c.s, c.v) end end)
    ui.alpha:on("change", function(ev) if not updating then ui.set(c.h, c.s, c.v, ev.value) end end)

    -- "Previous" color = the initial color; it does not change when saving to the palette.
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
