---@diagnostic disable
-- Example apps (examples/apps): pure logic and basic interaction.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")
local Editor = require("love-gui.examples.apps.text_editor")
local Picker = require("love-gui.examples.apps.color_picker")
local UIBuilder = require("love-gui.examples.apps.ui_builder")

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
    A.truthy(ed.textarea:getText():find("Welcome", 1, true))
    A.eq(ed.doc.name, "welcome.txt"); A.eq(ed.doc.dirty, false)
    ed.textarea:setText("novo texto")
    A.eq(ed.doc.dirty, true)
    A.truthy(ed.save("a.txt"))
    A.eq(fs.files["documents/a.txt"], "novo texto")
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
    A.eq(ew.title:find("welcome") ~= nil, true)
    A.truthy(ew.editor.textarea:getText():find("Welcome", 1, true))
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

T["builder: manipulacao de arvore de nos (find, add, remove, duplicate, move)"] = function()
    local doc = UIBuilder.createDefaultDoc()
    A.truthy(doc.id == "root_panel")

    -- findNode
    local node, parent = UIBuilder.findNode(doc, "title_lbl")
    A.truthy(node ~= nil)
    A.eq(node.type, "Label")
    A.eq(parent.id, "root_panel")

    -- addNode
    local ok, newId = UIBuilder.addNode(doc, "btn_row", { type = "Button", text = "Extra" })
    A.truthy(ok)
    A.truthy(newId ~= nil)
    local added = UIBuilder.findNode(doc, newId)
    A.truthy(added ~= nil)
    A.eq(added.text, "Extra")

    -- duplicateNode
    local clone = UIBuilder.duplicateNode(doc, newId)
    A.truthy(clone ~= nil)
    A.truthy(clone.id ~= newId)
    A.eq(clone.text, "Extra")

    -- moveNode
    local btnRow = UIBuilder.findNode(doc, "btn_row")
    local lastIdx = #btnRow.children
    A.eq(btnRow.children[lastIdx].id, clone.id)
    A.truthy(UIBuilder.moveNode(doc, clone.id, -1))
    A.eq(btnRow.children[lastIdx - 1].id, clone.id)

    -- removeNode
    A.truthy(UIBuilder.removeNode(doc, clone.id))
    A.truthy(UIBuilder.findNode(doc, clone.id) == nil)
    A.falsy(UIBuilder.removeNode(doc, "root_panel"), "cannot remove root")
end

T["builder: serializacao para Lua e JSON com round-trip"] = function()
    local doc = UIBuilder.createDefaultDoc()

    -- JSON serialization and parsing
    local jsonStr = UIBuilder.toJSON(doc)
    A.truthy(jsonStr:find('"type": "Container"') ~= nil)
    local roundtrip, err = UIBuilder.fromJSON(jsonStr)
    A.truthy(err == nil)
    A.eq(roundtrip.id, doc.id)
    A.eq(roundtrip.type, doc.type)
    A.eq(#roundtrip.children, #doc.children)

    -- Lua serialization
    local luaStr = UIBuilder.toLua(doc)
    A.truthy(luaStr:find('type = "Container"') ~= nil)
    local fn = load("return " .. luaStr)
    A.truthy(fn ~= nil, "valid lua syntax")
    local loadedTable = fn()
    A.eq(loadedTable.id, doc.id)
    A.eq(loadedTable.type, doc.type)
end

T["builder: construcao da aplicacao e modo janela"] = function()
    local ctx = H.newCtx({ width = 1000, height = 700 })
    local app = UIBuilder.build(ctx)
    ctx:update(0)
    ctx:layout()
    ctx:draw()
    A.truthy(app.builder ~= nil)
    A.eq(app.builder.getSelectedId(), "root_panel")

    -- Select child node
    app.builder.selectNode("name_input")
    A.eq(app.builder.getSelectedId(), "name_input")

    -- Resize
    app:resize(1200, 800)
    A.eq(app.w, 1200)
    A.eq(app.h, 800)

    -- Windowed mode
    local winCtx = H.newCtx({ width = 1000, height = 700 })
    local win = UIBuilder.build(winCtx, { window = { x = 20, y = 20, w = 800, h = 600 } })
    winCtx:update(0)
    winCtx:layout()
    winCtx:draw()
    A.truthy(win.builder ~= nil)
    A.eq(win.title, "love-gui UI Builder")
    win:close()
    A.truthy(win:isDestroyed())
end

T["builder: adicao de widget, selecao e atalhos de teclado"] = function()
    local ctx = H.newCtx({ width = 1000, height = 700 })
    local app = UIBuilder.build(ctx)
    ctx:update(0)
    ctx:layout()

    local initialCount = #app.builder.getDoc().children
    local newNode, newId = UIBuilder.addNode(app.builder.getDoc(), "root_panel", { type = "Button", text = "AddedBtn" })
    app.builder.rebuildPreview()
    A.eq(#app.builder.getDoc().children, initialCount + 1)
    app.builder.selectNode(newId)
    A.eq(app.builder.getSelectedId(), newId)

    -- Keyboard shortcuts: Ctrl+P toggles mode, Ctrl+Z / Ctrl+Y
    ctx.keyboard:trigger("ctrl+p")
    ctx.keyboard:trigger("ctrl+p")
    ctx.keyboard:trigger("ctrl+z")
    ctx.keyboard:trigger("ctrl+y")
end

T["builder: schema per widget type with palette defaults"] = function()
    local slider = UIBuilder.schemaFor("Slider")
    local byKey = {}
    for _, p in ipairs(slider) do byKey[p.key] = p end
    A.truthy(byKey.orientation and byKey.min and byKey["style.bg"] and byKey.id)
    A.falsy(byKey.text, "a Slider has no text")
    A.eq(UIBuilder.schemaFor("Button")[4].default, "New Button")
    local box = UIBuilder.schemaFor("HBox")
    local dir
    for _, p in ipairs(box) do if p.key == "direction" then dir = p end end
    A.eq(dir.default, "row")
    local node = { type = "HBox", id = "r" }
    dir.set(node, "column")
    A.eq(node.layout.direction, "column")
    A.eq(dir.get({ type = "HBox" }), "row")
end

T["builder: inspector edits the selected node, one undo step per gesture"] = function()
    local ctx = H.newCtx({ width = 1000, height = 700 })
    local app = UIBuilder.build(ctx)
    ctx:update(0)
    ctx:layout()
    local b = app.builder
    b.selectNode("btn_submit")
    local insp = b.inspector
    A.eq(insp:getTarget().id, "btn_submit")

    local function node() return UIBuilder.findNode(b.getDoc(), "btn_submit") end
    local text = insp._byKey.text.inputs[1]
    A.eq(text:getText(), "Save & Apply")
    text:emit("change", { text = "Sa" })
    text:emit("change", { text = "Save" })
    A.eq(node().text, "Save")
    A.eq(b.getRefs().btn_submit.text, "Save", "the preview follows without a rebuild")

    insp._byKey["layoutProps.grow"].inputs[1]:setValue(3)
    A.eq(node().layoutProps.grow, 3)

    b.undo() -- undoes the grow edit only
    A.eq(node().layoutProps.grow, 1)
    A.eq(node().text, "Save")
    b.undo() -- and the whole typing session at once
    A.eq(node().text, "Save & Apply")
    A.eq(insp:getTarget(), node(), "the inspector follows the restored document")
    b.redo()
    A.eq(node().text, "Save")
end

T["builder: the toolbar switches between edit and interactive mode"] = function()
    local ctx = H.newCtx({ width = 1000, height = 700 })
    local app = UIBuilder.build(ctx)
    ctx:update(0)
    ctx:layout()
    local toolbar
    for _, child in ipairs(app.children) do if child.addItem then toolbar = child end end
    A.truthy(toolbar:isChecked("edit"))
    toolbar:setChecked("preview", true)
    A.falsy(toolbar:isChecked("edit"))
    A.truthy(toolbar:isChecked("preview"))
    toolbar:getItem("undo"):activate()
    toolbar:getItem("redo"):activate()
    toolbar:getItem("code"):activate()
    local modal = false
    for _, w in ipairs(ctx.windowManager.children) do if w.title == "Export UI Code" then modal = true end end
    A.truthy(modal, "Code / Export opens its window")
end

T["builder: inspector renames ids with validation"] = function()
    local ctx = H.newCtx({ width = 1000, height = 700 })
    local app = UIBuilder.build(ctx)
    ctx:update(0)
    ctx:layout()
    local b = app.builder
    b.selectNode("btn_submit")
    local id = b.inspector._byKey.id.inputs[1]
    id:setText("name_input", true)
    id:emit("submit", { text = "name_input" })
    A.eq(b.getSelectedId(), "btn_submit", "duplicate ids are refused")
    id:setText(" save btn ", true)
    id:emit("submit", { text = " save btn " })
    A.eq(b.getSelectedId(), "savebtn")
    A.truthy(UIBuilder.findNode(b.getDoc(), "savebtn"))
    A.falsy(UIBuilder.findNode(b.getDoc(), "btn_submit"))
    A.eq(b.inspector.titleBar.subtitle, "#savebtn")
end

T["builder: inspector actions duplicate and delete the selection"] = function()
    local ctx = H.newCtx({ width = 1000, height = 700 })
    local app = UIBuilder.build(ctx)
    ctx:update(0)
    ctx:layout()
    local b = app.builder
    local insp = b.inspector
    local function action(name)
        local row = insp._rows[#insp._rows]
        for _, btn in ipairs(row.buttons) do
            if btn.el.text == name then return btn.el end
        end
    end
    A.falsy(action("Delete"):isEnabled(), "the root cannot be deleted")

    b.selectNode("btn_cancel")
    local before = #UIBuilder.findNode(b.getDoc(), "btn_row").children
    action("Duplicate"):emit("action")
    A.eq(#UIBuilder.findNode(b.getDoc(), "btn_row").children, before + 1)
    A.truthy(b.getSelectedId() ~= "btn_cancel", "the clone gets the selection")

    action("Delete"):emit("action")
    A.eq(#UIBuilder.findNode(b.getDoc(), "btn_row").children, before)
    A.eq(b.getSelectedId(), "btn_row", "the parent gets the selection")
    b.undo()
    A.eq(#UIBuilder.findNode(b.getDoc(), "btn_row").children, before + 1)
end

T["builder: expanded palette categories and new widget schemas"] = function()
    -- Palette categories and item counts
    local cats = {}
    local totalItems = 0
    for _, c in ipairs(UIBuilder.PALETTE) do
        cats[c.category] = #c.items
        totalItems = totalItems + #c.items
    end
    A.truthy(cats["Containers & Layout"] and cats["Containers & Layout"] >= 7)
    A.truthy(cats["Basic Controls"] and cats["Basic Controls"] >= 10)
    A.truthy(cats["Text & Input"] and cats["Text & Input"] >= 5)
    A.truthy(cats["Data & Selection"] and cats["Data & Selection"] >= 6)
    A.truthy(totalItems >= 35)

    -- New schemas
    local dial = UIBuilder.schemaFor("Dial")
    local dialKeys = {}
    for _, p in ipairs(dial) do dialKeys[p.key] = p end
    A.truthy(dialKeys.value and dialKeys.min and dialKeys.max and dialKeys.step and dialKeys.showValue)

    local stepper = UIBuilder.schemaFor("Stepper")
    local stepperKeys = {}
    for _, p in ipairs(stepper) do stepperKeys[p.key] = p end
    A.truthy(stepperKeys.value and stepperKeys.min and stepperKeys.max and stepperKeys.step)

    local badge = UIBuilder.schemaFor("Badge")
    local badgeKeys = {}
    for _, p in ipairs(badge) do badgeKeys[p.key] = p end
    A.truthy(badgeKeys.text and badgeKeys.variant)

    local code = UIBuilder.schemaFor("CodeEditor")
    local codeKeys = {}
    for _, p in ipairs(code) do codeKeys[p.key] = p end
    A.truthy(codeKeys.text and codeKeys.language and codeKeys.readOnly)

    local combo = UIBuilder.schemaFor("ComboBox")
    local comboKeys = {}
    for _, p in ipairs(combo) do comboKeys[p.key] = p end
    A.truthy(comboKeys.value and comboKeys.options)
end

T["builder: grid, anchors and absolute layout schemas and presets"] = function()
    -- Container schema includes layoutType
    local panelSchema = UIBuilder.schemaFor("Panel")
    local byKey = {}
    for _, p in ipairs(panelSchema) do byKey[p.key] = p end
    A.truthy(byKey.layoutType, "container schema has layoutType")
    A.truthy(byKey.gridColumns, "container schema has gridColumns")
    A.truthy(byKey.gridRows, "container schema has gridRows")
    A.truthy(byKey["layoutProps.col"], "has grid col child prop")
    A.truthy(byKey["layoutProps.anchors.left"], "has anchor left child prop")
    A.truthy(byKey.x and byKey.y, "has position x and y")

    -- Track parsing on gridColumns and gridRows
    local testNode = { type = "Container", id = "test_grid", layout = { type = "grid" } }
    byKey.gridColumns.set(testNode, "100, 1fr, 2fr")
    A.eq(#testNode.layout.columns, 3)
    A.eq(testNode.layout.columns[1], 100)
    A.eq(testNode.layout.columns[2], "1fr")
    A.eq(testNode.layout.columns[3], "2fr")
    A.eq(byKey.gridColumns.get(testNode), "100, 1fr, 2fr")

    byKey.gridRows.set(testNode, "32, auto")
    A.eq(#testNode.layout.rows, 2)
    A.eq(testNode.layout.rows[1], 32)
    A.eq(testNode.layout.rows[2], "auto")
    A.eq(byKey.gridRows.get(testNode), "32, auto")

    -- Presets build cleanly
    local presetMap = {}
    for _, p in ipairs(UIBuilder.PRESETS) do presetMap[p.name] = p.spec end
    A.truthy(presetMap["Grid Dashboard"])
    A.truthy(presetMap["Anchored HUD"])
    A.truthy(presetMap["Absolute Canvas"])

    local elGrid, refsGrid = GUI.build(presetMap["Grid Dashboard"])
    A.truthy(elGrid and refsGrid.cpu_bar and refsGrid.tasks_list)

    local elAnchors, refsAnchors = GUI.build(presetMap["Anchored HUD"])
    A.truthy(elAnchors and refsAnchors.player_hud and refsAnchors.bottom_bar)

    local elAbs, refsAbs = GUI.build(presetMap["Absolute Canvas"])
    A.truthy(elAbs and refsAbs.abs_btn1 and refsAbs.abs_dial)
    A.eq(refsAbs.abs_btn1.x, 20)
    A.eq(refsAbs.abs_btn1.y, 50)
end

T["builder: addNode supports absolute coordinates and grid layout"] = function()
    local doc = {
        type = "Container", id = "root_abs", w = 600, h = 400,
        layout = { type = "absolute" },
        children = {}
    }

    local ok, id1 = UIBuilder.addNode(doc, "root_abs", { type = "Button", text = "First" })
    A.truthy(ok)
    local n1 = UIBuilder.findNode(doc, id1)
    A.truthy(n1.x ~= nil and n1.y ~= nil, "absolute container assigns x and y")
    A.truthy(n1.w ~= nil and n1.h ~= nil, "absolute container assigns w and h")

    local ok2, id2 = UIBuilder.addNode(doc, "root_abs", { type = "Button", text = "Second" })
    A.truthy(ok2)
    local n2 = UIBuilder.findNode(doc, id2)
    A.truthy(n2.x ~= n1.x or n2.y ~= n1.y, "consecutive nodes are offset")

    -- Add grid inside doc
    local okG, gridId = UIBuilder.addNode(doc, "root_abs", {
        type = "Container",
        layout = { type = "grid", columns = { "1fr", "1fr" }, gap = 8 },
        children = {}
    })
    A.truthy(okG)
    local okCh, chId = UIBuilder.addNode(doc, gridId, { type = "Label", text = "In Grid", layoutProps = { col = 1, row = 1 } })
    A.truthy(okCh)
    local gNode = UIBuilder.findNode(doc, gridId)
    A.eq(#gNode.children, 1)
    A.eq(gNode.children[1].id, chId)

    local built = GUI.build(doc)
    A.truthy(built ~= nil)
end

T["builder: live template switching and palette filtering in application"] = function()
    local ctx = H.newCtx({ width = 1100, height = 750 })
    local app = UIBuilder.build(ctx)
    ctx:update(0)
    ctx:layout()
    ctx:draw()

    local b = app.builder

    -- Find template dropdown
    local templateDD
    for _, child in ipairs(app.children) do
        if child.children then
            for _, c in ipairs(child.children) do
                if c.options and #c.options >= 5 then
                    templateDD = c
                    break
                end
            end
        end
    end
    A.truthy(templateDD, "found template dropdown")

    local function selectPreset(name)
        for i, opt in ipairs(templateDD.options) do
            if opt == name then
                templateDD:setSelected(i)
                break
            end
        end
    end

    -- Switch to Grid Dashboard
    selectPreset("Grid Dashboard")
    A.eq(b.getDoc().id, "grid_dashboard")
    A.eq(b.getSelectedId(), "grid_dashboard")
    ctx:update(0)
    ctx:layout()
    ctx:draw()

    -- Switch to Anchored HUD
    selectPreset("Anchored HUD")
    A.eq(b.getDoc().id, "anchors_hud")
    ctx:update(0)
    ctx:layout()
    ctx:draw()

    -- Switch to Absolute Canvas
    selectPreset("Absolute Canvas")
    A.eq(b.getDoc().id, "absolute_canvas")
    ctx:update(0)
    ctx:layout()
    ctx:draw()

    -- Select an element in Absolute Canvas
    b.selectNode("abs_btn1")
    A.eq(b.getSelectedId(), "abs_btn1")
    local insp = b.inspector
    A.truthy(insp._byKey.x, "abs_btn1 has x in inspector")
    A.truthy(insp._byKey.y, "abs_btn1 has y in inspector")

    -- Find the palette filter input
    local filterInput
    for _, child in ipairs(app.children) do
        if child.children then
            for _, c in ipairs(child.children) do
                if c.children then
                    for _, sub in ipairs(c.children) do
                        if sub.placeholder == "Filter widgets..." then
                            filterInput = sub
                            break
                        end
                    end
                end
            end
        end
    end
    A.truthy(filterInput, "found palette filter input")

    -- Test filtering
    filterInput:emit("change", { text = "slider" })
    ctx:update(0)
    filterInput:emit("change", { text = "" })
    ctx:update(0)
end

T["showcase: reordenar lista de navegação mantém página correta"] = function()
    local ctx = H.newCtx({ width = 1000, height = 700 })
    local app = require("love-gui.examples.showcase").build(ctx)
    ctx:update(0)

    local nav
    for _, child in ipairs(app.children) do
        if child.children then
            for _, c in ipairs(child.children) do
                if c.styleName == "list" then
                    nav = c
                    break
                end
            end
        end
    end
    A.truthy(nav, "lista de navegação encontrada")

    local total = #nav.items
    local lastName = nav.items[total]
    nav:moveRow(total, 1)

    nav:select(1)
    ctx:update(0)

    local stage = nav.parent.children[2]
    local visibleCount = 0
    local visiblePageTitle
    for _, pg in ipairs(stage.children) do
        if pg.visible then
            visibleCount = visibleCount + 1
            visiblePageTitle = pg.children[1] and pg.children[1].text
        end
    end
    A.eq(visibleCount, 1)
    A.eq(visiblePageTitle, lastName)
end

return T
