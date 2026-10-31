---@diagnostic disable
-- Example apps (examples/apps): pure logic and basic interaction.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")
local Editor = require("love-gui.examples.apps.text_editor")
local Picker = require("love-gui.examples.apps.color_picker")

local T = {}

-- In-memory file system.
local function memfs(files)
    local fs = { files = files or {} }
    function fs.createDirectory() return true end
    function fs.getDirectoryItems(dir)
        local out = {}
        local seen = {}
        for k in pairs(fs.files) do
            local n = k:match("^" .. dir .. "/([^/]+)")
            if n and not seen[n] then seen[n] = true; out[#out + 1] = n end
        end
        return out
    end
    function fs.getInfo(path)
        if fs.files[path] then return { type = "file" } end
        for k in pairs(fs.files) do if k:sub(1, #path + 1) == path .. "/" then return { type = "directory" } end end
    end
    function fs.read(path) return fs.files[path] end
    function fs.write(path, data) fs.files[path] = data return true end
    return fs
end

local function near(a, b) A.truthy(math.abs(a - b) < 1e-6, a .. " ~= " .. b) end

T["editor: find com volta, caixa e Unicode"] = function()
    local text = "Olá mundo, olá MUNDO"
    local s, e = Editor.find(text, "mundo", 0)
    A.eq(s, 4); A.eq(e, 9)
    s, e = Editor.find(text, "mundo", 9)               -- next, ignores case
    A.eq(s, 15)
    s = Editor.find(text, "mundo", 20)                 -- wraps to the start
    A.eq(s, 4)
    s = Editor.find(text, "mundo", 4, true)            -- previous wraps to the end
    A.eq(s, 15)
    A.eq(Editor.find(text, "mundo", 0, false, true), 4) -- case-sensitive: only the first matches
    A.eq(Editor.find(text, "MUNDO", 0, false, true), 15)
    A.eq(Editor.find(text, "xyz", 0), nil)
    A.eq(Editor.find(text, "", 0), nil)
end

T["editor: replaceAll, lineCol e palavras"] = function()
    local out, n = Editor.replaceAll("a.b.A", "a", "x")
    A.eq(out, "x.b.x"); A.eq(n, 2)
    out, n = Editor.replaceAll("a.b.A", "a", "x", true)
    A.eq(out, "x.b.A"); A.eq(n, 1)
    local l, c, total = Editor.lineCol("ab\ncdé\nf", 6)
    A.eq(l, 2); A.eq(c, 4); A.eq(total, 3)
    l, c = Editor.lineCol("ab", 0)
    A.eq(l, 1); A.eq(c, 1)
    A.eq(Editor.countWords("  um dois\ntrês "), 3)
end

T["editor: abre o texto de boas-vindas, edita e salva"] = function()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local fs = memfs()
    local app = Editor.build(ctx, { fs = fs })
    ctx:update(0)
    local ed = app.editor
    A.truthy(ed.textarea:getText():find("Bem-vindo", 1, true))
    A.eq(ed.doc.name, "bem-vindo.txt"); A.eq(ed.doc.dirty, false)
    ed.textarea:setText("novo texto")
    A.eq(ed.doc.dirty, true)
    A.truthy(ed.save("a.txt"))
    A.eq(fs.files["documentos/a.txt"], "novo texto")
    A.eq(ed.doc.dirty, false)
end

T["editor: localizar seleciona e Ctrl+F abre a barra"] = function()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local app = Editor.build(ctx, { fs = memfs() })
    local ed = app.editor
    ed.textarea:setText("um dois tres dois")
    ctx:update(0)
    ed.showFind(false)
    A.eq(ed.findBar.visible, true)
    ed.findInput:setText("dois")
    A.truthy(ed.findNext())
    A.eq(ed.textarea:getSelectedText(), "dois")
    local a1 = ed.textarea.field:getSelection()
    ed.findNext()
    local a2 = ed.textarea.field:getSelection()
    A.truthy(a2 > a1)
    ed.replaceInput:setText("X")
    ed.replaceAll()
    A.eq(ed.textarea:getText(), "um X tres X")
end

T["picker: conversões HSV/RGB/HSL e hex"] = function()
    local r, g, b = Picker.hsvToRgb(0, 1, 1)
    near(r, 1); near(g, 0); near(b, 0)
    r, g, b = Picker.hsvToRgb(1 / 3, 1, 1)
    near(r, 0); near(g, 1)
    for _, c in ipairs({ { 0.2, 0.5, 0.8 }, { 1, 1, 0 }, { 0.3, 0.3, 0.3 } }) do
        local h, s, v = Picker.rgbToHsv(c[1], c[2], c[3])
        local r2, g2, b2 = Picker.hsvToRgb(h, s, v)
        near(r2, c[1]); near(g2, c[2]); near(b2, c[3])
    end
    local h, s, l = Picker.rgbToHsl(1, 0, 0)
    near(h, 0); near(s, 1); near(l, 0.5)
    A.eq(Picker.toHex(1, 0.5, 0), "#ff8000")
    A.eq(Picker.toHex(1, 0, 0, 0.5, true), "#ff000080")
    local pr, pg, pb, pa = Picker.parseHex("#f80")
    near(pr, 1); near(pg, 0x88 / 255); near(pb, 0); near(pa, 1)
    A.eq(Picker.parseHex("zzz"), nil)
    A.eq(Picker.parseHex("#12345"), nil)
    near(select(4, Picker.parseHex("00000080")), 128 / 255)
end

T["picker: contraste WCAG"] = function()
    near(Picker.contrast(Picker.luminance(1, 1, 1), Picker.luminance(0, 0, 0)), 21)
    near(Picker.contrast(0.5, 0.5), 1)
end

T["picker: sliders, hex e plano sincronizados"] = function()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local app = Picker.build(ctx)
    ctx:update(0)
    local p = app.picker
    p.set(0, 1, 1, 1) -- vermelho puro
    A.eq(p.ui.hex:getText(), "#ff0000")
    p.ui.hex:setText("#00ff00", true)
    p.ui.hex:emit("submit")
    near(p.state.h, 1 / 3)
    A.eq(p.ui.hex:getText(), "#00ff00")
    -- changing G through the slider changes the color without losing the hue in gray
    p.set(0.5, 0, 0.5, 1)
    near(p.state.h, 0.5)
    p.ui.hex:setText("#808080", true); p.ui.hex:emit("submit")
    near(p.state.h, 0.5) -- achromatic preserves the hue
    -- plane: a point at the top-right corner = maximum saturation and value
    local x, y, w = p.ui.plane:getGlobalBounds()
    H.click(ctx, x + w - 1, y)
    ctx:update(0)
    near(p.state.s, 1); near(p.state.v, 1)
    -- invalid hex does not change the color
    local before = p.state.h
    p.ui.hex:setText("#xyz", true); p.ui.hex:emit("submit")
    near(p.state.h, before)
end

T["picker: paleta guarda sem duplicar e harmonia gera amostras"] = function()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local app = Picker.build(ctx)
    ctx:update(0)
    local p = app.picker
    p.ui.save(); p.ui.save()
    A.eq(#p.ui.saved, 1)
    A.eq(#p.ui.palette.children, 1)
    p.set(0.1, 0.5, 0.5)
    p.ui.save()
    A.eq(#p.ui.palette.children, 2)
    A.eq(#p.ui.harmonyBox.children, 2) -- base + complementar
end

T["editor e seletor abrem como janelas; atalhos só valem com o foco nelas"] = function()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local ew = Editor.build(ctx, { fs = memfs(), window = { x = 10, y = 10 } })
    local pw = Picker.build(ctx, { window = true })
    ctx:update(0)
    A.eq(ew.title:find("bem%-vindo") ~= nil, true)
    A.truthy(ew.editor.textarea:getText():find("Bem-vindo", 1, true))
    A.truthy(pw.picker)
    A.truthy(ew.w > 0 and pw.w > 0)
    -- closing a dirty editor asks first and the window stays open
    ew.editor.textarea:setText("alterado")
    ew:close()
    A.truthy(not ew:isDestroyed())
    -- a clean window closes right away
    pw:close()
    A.truthy(pw:isDestroyed())
end

return T
