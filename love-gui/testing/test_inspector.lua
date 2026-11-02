---@diagnostic disable
local GUI = require("love-gui")
local H = require("love-gui.testing.helpers")
local A = require("love-gui.testing.assertions")
local Inspector = GUI.Inspector

local T = {}

-- Inspector 320x400 at (0,0) over a fresh context; `schema`/`target` as in `setTarget`.
local function setup(target, schema, props)
    local ctx, g = H.newCtx({ width = 400, height = 500 })
    props = props or {}
    props.w, props.h = props.w or 320, props.h or 400
    local insp = ctx:add(GUI.Inspector.new(props))
    insp:setTarget(target, schema)
    ctx:update(0)
    ctx:layout()
    return ctx, insp, g
end

local function events(insp, names)
    local log = {}
    for _, n in ipairs(names or { "beginedit", "change", "endedit", "invalid", "toggle" }) do
        insp:on(n, function(ev) log[#log + 1] = { type = n, key = ev.key, value = ev.value, oldValue = ev.oldValue,
            gesture = ev.gesture, reset = ev.reset, title = ev.title, open = ev.open, message = ev.message } end)
    end
    return log
end

local function count(log, type)
    local n = 0
    for _, e in ipairs(log) do if e.type == type then n = n + 1 end end
    return n
end

local function input(insp, key, i) return insp._byKey[key].inputs[i or 1] end

T["inspector: groups properties by category and builds one row each"] = function()
    local _, insp = setup({ name = "A", hp = 10, tint = { 1, 0, 0 } }, {
        { key = "name", category = "Identity" },
        { key = "hp", type = "int", category = "Stats" },
        { key = "tint", type = "color", category = "Stats" },
    })
    A.eq(#insp._groups, 2)
    A.eq(insp._groups[1].title, "Identity")
    A.eq(#insp._groups[2].rows, 2)
    A.eq(insp._byKey.name.kind, "string") -- inferred from the value
    A.eq(insp._byKey.hp.cell.text, "Hp")
    A.eq(input(insp, "name"):getText(), "A")
    A.eq(input(insp, "hp"):getValue(), 10)
end

T["inspector: explicit groups and humanized labels"] = function()
    local _, insp = setup({ readOnlyFlag = true }, {
        { title = "Flags", open = false, props = { { key = "readOnlyFlag", type = "bool" } } },
    })
    A.eq(insp._byKey.readOnlyFlag.cell.text, "Read Only Flag")
    A.falsy(insp:isCategoryOpen("Flags"))
    A.falsy(insp._byKey.readOnlyFlag.el.visible)
    insp:setCategoryOpen("Flags", true)
    A.truthy(insp._byKey.readOnlyFlag.el.visible)
end

T["inspector: editing writes the target and emits beginedit/change once per gesture"] = function()
    local target = { hp = 10, name = "x" }
    local ctx, insp = setup(target, { { key = "hp", type = "int", min = 0, max = 100 } })
    local log = events(insp)
    local ed = input(insp, "hp")
    ed:setValue(20)
    ed:setValue(30)
    A.eq(target.hp, 30)
    A.eq(count(log, "beginedit"), 1)
    A.eq(count(log, "change"), 2)
    A.eq(log[1].type, "beginedit")
    A.eq(log[1].oldValue, 10)
    A.eq(log[3].oldValue, 20)
    A.eq(log[2].gesture, log[3].gesture)
    -- releasing the mouse closes the gesture; the next edit opens another one
    ctx:mousemoved(10, 380, 0, 0)
    ctx:mousepressed(10, 380, 1, false, 1)
    ctx:mousereleased(10, 380, 1, false, 1)
    A.eq(count(log, "endedit"), 1)
    ed:setValue(40)
    A.eq(count(log, "beginedit"), 2)
    A.truthy(log[#log].gesture > log[2].gesture)
end

T["inspector: dotted paths create nested tables and prune them on reset"] = function()
    local target = {}
    local _, insp = setup(target, { { key = "layoutProps.grow", type = "int", optional = true, nilValue = 0, min = 0, max = 9 } })
    local ed = input(insp, "layoutProps.grow")
    ed:setValue(2)
    A.eq(target.layoutProps.grow, 2)
    A.truthy(insp._byKey["layoutProps.grow"].cell.modified)
    A.truthy(insp._byKey["layoutProps.grow"].revert.hittable)
    A.truthy(insp:resetProperty("layoutProps.grow"))
    A.eq(target.layoutProps, nil)
    A.falsy(insp._byKey["layoutProps.grow"].cell.modified)
    A.eq(ed:getValue(), 0)
end

T["inspector: nilValue stores nil"] = function()
    local target = { w = 120 }
    local _, insp = setup(target, { { key = "w", type = "int", min = 0, max = 500, nilValue = 0, optional = true } })
    A.eq(input(insp, "w"):getValue(), 120)
    input(insp, "w"):setValue(0)
    A.eq(target.w, nil)
end

T["inspector: default highlights, reset writes the default (or removes when optional)"] = function()
    local target = { hp = 50, tag = "x" }
    local _, insp = setup(target, {
        { key = "hp", type = "int", default = 100 },
        { key = "tag", type = "string", default = "none", optional = true },
        { key = "free", type = "string" },
    })
    local log = events(insp, { "change" })
    A.truthy(insp._byKey.hp.cell.modified)
    A.truthy(insp._byKey.tag.cell.modified)
    A.falsy(insp._byKey.free.cell.modified)
    A.truthy(insp:resetProperty("hp"))
    A.eq(target.hp, 100)
    A.truthy(log[1].reset)
    insp:resetProperty("tag")
    A.eq(target.tag, nil)
    A.falsy(insp._byKey.tag.cell.modified)
    A.eq(input(insp, "tag"):getText(), "none") -- the unset field shows the default
    target.hp = 7
    insp:refresh()
    insp:resetAll()
    A.eq(target.hp, 100)
end

T["inspector: clicking the revert button resets the property"] = function()
    local target = { hp = 50 }
    local ctx, insp = setup(target, { { key = "hp", type = "int", default = 100 } })
    local row = insp._byKey.hp
    local gx, gy = row.revert:getGlobalPosition()
    H.click(ctx, gx + 9, gy + 9)
    A.eq(target.hp, 100)
end

T["inspector: validate refuses values and restores the editor"] = function()
    local target = { id = "a" }
    local _, insp = setup(target, { {
        key = "id", validate = function(v)
            if v:find("%s") then return nil, "no spaces" end
            return v
        end,
    } })
    local log = events(insp)
    local ed = input(insp, "id")
    ed:setText("b c")
    ed:emit("submit", { text = "b c" })
    A.eq(target.id, "a")
    A.eq(count(log, "invalid"), 1)
    A.eq(log[1].message, "no spaces")
    A.eq(ed:getText(), "a")
    -- validated fields only commit on Enter/blur
    ed:setText("ok")
    ed:emit("change", { text = "ok" })
    A.eq(target.id, "a")
    ed:emit("submit", { text = "ok" })
    A.eq(target.id, "ok")
end

T["inspector: text fields without validate commit while typing"] = function()
    local target = { name = "a" }
    local _, insp = setup(target, { { key = "name" } })
    input(insp, "name"):emit("change", { text = "abc" })
    A.eq(target.name, "abc")
end

T["inspector: filter hides rows and categories that do not match"] = function()
    local _, insp = setup({ alpha = 1, beta = 2, gamma = 3 }, {
        { key = "alpha", type = "int", category = "One" },
        { key = "beta", type = "int", category = "Two" },
        { key = "gamma", type = "int", category = "Two" },
    })
    insp:setFilter("bet")
    A.falsy(insp._byKey.alpha.el.visible)
    A.truthy(insp._byKey.beta.el.visible)
    A.falsy(insp._byKey.gamma.el.visible)
    A.falsy(insp._groups[1].header.visible)
    A.truthy(insp._groups[2].header.visible)
    insp:setFilter("two") -- the category name matches: all its rows show
    A.truthy(insp._byKey.gamma.el.visible)
    A.falsy(insp._byKey.alpha.el.visible)
    insp:setFilter("")
    A.truthy(insp._byKey.alpha.el.visible)
    -- typing in the filter box
    local ctx = insp:getContext()
    insp.search:setText("gam")
    A.truthy(insp._byKey.gamma.el.visible)
    A.falsy(insp._byKey.beta.el.visible)
end

T["inspector: clicking a category header collapses it and emits toggle"] = function()
    local ctx, insp = setup({ a = 1, b = 2 }, {
        { key = "a", type = "int", category = "One" },
        { key = "b", type = "int", category = "Two" },
    })
    local log = events(insp, { "toggle" })
    local header = insp._groups[1].header
    local gx, gy = header:getGlobalPosition()
    H.click(ctx, gx + 30, gy + 5)
    A.falsy(insp:isCategoryOpen("One"))
    A.falsy(insp._byKey.a.el.visible)
    A.truthy(insp._byKey.b.el.visible)
    A.eq(log[1].title, "One")
    A.falsy(log[1].open)
    insp:expandAll()
    A.truthy(insp._byKey.a.el.visible)
    insp:collapseAll()
    A.falsy(insp._byKey.b.el.visible)
    -- while filtering, collapsed categories still show their matches
    insp:setFilter("a")
    A.truthy(insp._byKey.a.el.visible)
end

T["inspector: visible and enabled functions follow the target"] = function()
    local target = { mode = "a", extra = 1 }
    local _, insp = setup(target, {
        { key = "mode", type = "enum", options = { "a", "b" } },
        { key = "extra", type = "int", visible = function(t) return t.mode == "b" end,
            enabled = function(t) return t.extra < 5 end },
    })
    A.falsy(insp._byKey.extra.el.visible)
    local dd = input(insp, "mode")
    dd:setSelected(2)
    A.eq(target.mode, "b")
    A.truthy(insp._byKey.extra.el.visible)
    A.truthy(input(insp, "extra"):isEnabled())
    insp:setValue("extra", 9)
    A.falsy(input(insp, "extra"):isEnabled())
end

T["inspector: enum, bool and vector editors"] = function()
    local target = { mode = "walk", on = false, pos = { x = 1, y = 2 } }
    local _, insp = setup(target, {
        { key = "mode", type = "enum", options = { "idle", "walk", { text = "Run", value = "run" } } },
        { key = "on", type = "bool" },
        { key = "pos", type = "vec2" },
    })
    local dd = input(insp, "mode")
    A.eq(dd:getSelected(), 2)
    dd:setSelected(3)
    A.eq(target.mode, "run")
    input(insp, "on"):setChecked(true)
    A.eq(target.on, true)
    local old = target.pos
    input(insp, "pos", 2):setValue(9)
    A.eq(target.pos.y, 9)
    A.eq(target.pos.x, 1)
    A.eq(old.y, 2, "the previous table is not mutated")
    A.eq(input(insp, "pos", 1):getValue(), 1)
end

T["inspector: color editor parses hex, tokens and rejects garbage"] = function()
    local target = { bg = { 1, 0, 0 } }
    local _, insp = setup(target, { { key = "bg", type = "color", optional = true } })
    local hex = input(insp, "bg", #insp._byKey.bg.inputs)
    A.eq(hex:getText(), "#FF0000")
    hex:setText("#00ff0080", true)
    hex:emit("submit", { text = "#00ff0080" })
    A.eq(target.bg[2], 1)
    A.eq(target.bg[1], 0)
    A.truthy(math.abs(target.bg[4] - 128 / 255) < 1e-9)
    hex:setText("@accent", true)
    hex:emit("submit", { text = "@accent" })
    A.eq(target.bg, "@accent")
    A.eq(hex:getText(), "@accent")
    hex:setText("nonsense", true)
    hex:emit("submit", { text = "nonsense" })
    A.eq(target.bg, "@accent")
    A.eq(hex:getText(), "@accent", "invalid text goes back to the stored color")
    local sw = insp._byKey.bg.el.children[1].children[2].children[1]
    A.truthy(sw.color[4] == 1)
end

T["inspector: color channel sliders write the color; swatch toggles the channels"] = function()
    local target = { bg = { 0, 0, 0 } }
    local ctx, insp = setup(target, { { key = "bg", type = "color" } })
    local row = insp._byKey.bg
    A.falsy(row.extra.visible)
    local line = row.el.children[1]
    local swatch = line.children[2].children[1]
    local gx, gy = swatch:getGlobalPosition()
    H.click(ctx, gx + 5, gy + 5)
    A.truthy(row.extra.visible)
    -- inputs: R slider, R field, G slider, ... then the hex field
    row.inputs[3]:setValue(128 / 255) -- green
    A.truthy(math.abs(target.bg[2] - 128 / 255) < 1e-9)
    A.eq(target.bg[4], nil)
    row.inputs[8]:setValue(128) -- alpha, 0..255 field
    A.truthy(math.abs(target.bg[4] - 128 / 255) < 1e-9)
    ctx:update(0)
    ctx:layout()
    ctx:draw() -- expanded rows draw without errors
end

T["inspector: double-clicking the swatch opens the color picker window"] = function()
    local target = { bg = { 1, 0, 0 } }
    local ctx, insp = setup(target, { { key = "bg", type = "color" } })
    local row = insp._byKey.bg
    local swatch = row.el.children[1].children[2].children[1]
    swatch:emit("click", { button = 1, presses = 2 })
    A.falsy(row.extra.visible, "the channels are not left open by the double click")
    local win
    for _, w in ipairs(ctx.windowManager.children) do if w.picker then win = w end end
    A.truthy(win ~= nil)
    win.picker:setColor("#00ff00")
    A.eq(target.bg[2], 1)
    A.eq(target.bg[1], 0)
    -- Cancel puts the old color back
    win.content.children[#win.content.children].children[1]:activate()
    A.eq(target.bg[1], 1)
    A.eq(target.bg[2], 0)
end

T["inspector: stringlist edits a list one item per line"] = function()
    local target = { items = { "a", "b" } }
    local _, insp = setup(target, { { key = "items", type = "stringlist" } })
    local ed = input(insp, "items")
    A.eq(ed:getText(), "a\nb")
    ed:emit("change", { text = "a\nb\nc\n\n" })
    A.eq(#target.items, 3)
    A.eq(target.items[3], "c")
end

T["inspector: scrubbing the label changes numbers; Shift is faster, range clamps"] = function()
    local target = { v = 10 }
    local ctx, insp = setup(target, { { key = "v", type = "int", min = 0, max = 15, step = 1 } })
    local log = events(insp)
    local cell = insp._byKey.v.cell
    local gx, gy = cell:getGlobalPosition()
    ctx:mousemoved(gx + 20, gy + 10, 0, 0)
    ctx:mousepressed(gx + 20, gy + 10, 1, false, 1)
    ctx:mousemoved(gx + 23, gy + 10, 3, 0)
    A.eq(target.v, 13)
    ctx:mousemoved(gx + 33, gy + 10, 10, 0)
    A.eq(target.v, 15, "clamped to max")
    A.eq(input(insp, "v"):getValue(), 15, "the editor follows")
    ctx:mousemoved(gx + 20, gy + 10, -13, 0)
    A.eq(target.v, 2)
    ctx:mousereleased(gx + 20, gy + 10, 1, false, 1)
    A.eq(count(log, "beginedit"), 1, "a whole drag is one gesture")
    A.eq(count(log, "endedit"), 1)
    local old = Inspector.isDown
    Inspector.isDown = function(a) return a == "lshift" end
    ctx:mousepressed(gx + 20, gy + 10, 1, false, 1)
    ctx:mousemoved(gx + 21, gy + 10, 1, 0)
    Inspector.isDown = old
    ctx:mousereleased(gx + 21, gy + 10, 1, false, 1)
    A.eq(target.v, 12)
end

T["inspector: dragging the border resizes the label column"] = function()
    local ctx, insp = setup({ v = 1 }, { { key = "v", type = "int" } })
    local before = insp.labelWidth
    local gx, gy = insp.splitter:getGlobalPosition()
    ctx:mousemoved(gx + 2, gy + 30, 0, 0)
    ctx:mousepressed(gx + 2, gy + 30, 1, false, 1)
    ctx:mousemoved(gx + 42, gy + 30, 40, 0)
    ctx:mousereleased(gx + 42, gy + 30, 1, false, 1)
    A.eq(insp.labelWidth, before + 40)
    ctx:layout()
    A.eq(insp._byKey.v.cell.w, before + 40)
    insp:setLabelWidth(5)
    A.eq(insp.labelWidth, 48)
end

T["inspector: refresh reads external changes, setValue goes through the edit path"] = function()
    local target = { hp = 1 }
    local _, insp = setup(target, { { key = "hp", type = "int", min = 0, max = 100 } })
    target.hp = 42
    insp:refresh()
    A.eq(input(insp, "hp"):getValue(), 42)
    local log = events(insp)
    A.truthy(insp:setValue("hp", 5))
    A.eq(target.hp, 5)
    A.eq(count(log, "change"), 1)
    A.eq(count(log, "endedit"), 1)
    A.truthy(insp:setValue("hp", 6, true))
    A.eq(target.hp, 6)
    A.eq(count(log, "change"), 1, "silent")
    A.eq(input(insp, "hp"):getValue(), 6)
    A.eq(insp:getValue("hp"), 6)
end

T["inspector: same schema keeps the rows, schema functions re-run per target"] = function()
    local schema = { { key = "hp", type = "int" } }
    local _, insp = setup({ hp = 1 }, schema)
    local row = insp._byKey.hp
    insp:setTarget({ hp = 9 }, schema)
    A.truthy(insp._byKey.hp == row)
    A.eq(input(insp, "hp"):getValue(), 9)

    local calls = 0
    insp:setTarget({ kind = "a" }, function(t) calls = calls + 1; return { { key = t.kind } } end)
    A.eq(calls, 1)
    A.truthy(insp._byKey.a ~= nil)
    insp:setTarget({ kind = "b" })
    A.eq(calls, 2)
    A.truthy(insp._byKey.b ~= nil and insp._byKey.a == nil)
end

T["inspector: no target shows the empty text and hides the splitter"] = function()
    local _, insp = setup(nil, nil, { emptyText = "Select something" })
    A.truthy(insp.empty.visible)
    A.eq(insp.empty.text, "Select something")
    A.falsy(insp.splitter.visible)
    insp:setTarget({ a = 1 }, { { key = "a" } })
    A.falsy(insp.empty.visible)
    A.truthy(insp.splitter.visible)
    insp:setTarget(nil)
    A.truthy(insp.empty.visible)
    A.eq(#insp._rows, 0)
end

T["inspector: buttons rows call their action with the target"] = function()
    local target = { n = 0 }
    local got
    local ctx, insp = setup(target, {
        { type = "buttons", category = "Actions", buttons = {
            { text = "Add", action = function(t, i) got = { t, i }; t.n = t.n + 1 end },
            { text = "Off", enabled = function(t) return false end, action = function() error("disabled") end },
        } },
    })
    local row = insp._rows[1]
    A.falsy(row.buttons[2].el:isEnabled())
    local gx, gy = row.buttons[1].el:getGlobalPosition()
    H.click(ctx, gx + 4, gy + 4)
    A.eq(target.n, 1)
    A.truthy(got[1] == target and got[2] == insp)
end

T["inspector: custom editors, get/set functions, info rows and readonly"] = function()
    local target = { secret = 3 }
    local built
    local _, insp = setup(target, {
        { key = "secret", type = "number", get = function(t) return t.secret * 2 end, set = function(t, v) t.secret = v / 2 end },
        { key = "computed", type = "info", get = function(t) return t.secret + 100 end, format = function(v) return "=" .. v end },
        { key = "locked", type = "string", readonly = true, get = function() return "L" end },
        { key = "mine", type = "custom", get = function() return 7 end, build = function(p, value, commit)
            built = commit
            return GUI.Label.new({ text = tostring(value), layoutProps = { grow = 1 } })
        end, update = function(el, v) el:setText("v" .. v) end },
    })
    A.eq(input(insp, "secret"):getValue(), 6)
    input(insp, "secret"):setValue(10)
    A.eq(target.secret, 5)
    insp:refresh()
    A.eq(insp._byKey.computed.el.children[2].text, "=105")
    A.falsy(input(insp, "locked"):isEnabled())
    A.falsy(insp:setValue("locked", "x"))
    A.truthy(built ~= nil)
    A.eq(insp._byKey.mine.el.children[2].text, "v7")
end

T["inspector: unknown types and keyless properties fail loudly"] = function()
    A.errors(function() setup({}, { { key = "a", type = "nope" } }) end, "unknown property type")
    A.errors(function() setup({}, { { type = "string" } }) end, "without `key`")
end

T["inspector: title bar, draw smoke test and DSL"] = function()
    local ctx, insp, g = setup({ a = 1, c = { 1, 1, 1 }, e = "x", v = { x = 1, y = 2, z = 3 } }, {
        { key = "a", type = "range", min = 0, max = 10, default = 3 },
        { key = "c", type = "color", category = "Look" },
        { key = "e", type = "enum", options = { "x", "y" }, category = "Look" },
        { key = "v", type = "vec3", category = "Look" },
    }, { title = "Thing", subtitle = "#1" })
    A.truthy(insp.titleBar.visible)
    insp:setHeader(nil)
    A.falsy(insp.titleBar.visible)
    ctx:update(0)
    ctx:layout()
    ctx:draw()
    A.truthy(H.countCalls(g, "print") + H.countCalls(g, "printf") > 0)

    local root, refs = GUI.build({ type = "Inspector", id = "insp", w = 200, h = 200, target = { a = 1 },
        schema = { { key = "a", type = "int" } } })
    A.truthy(refs.insp ~= nil and refs.insp._byKey.a ~= nil)
end

T["inspector: header and body stay inside the outer border"] = function()
    local ctx, insp = setup({ a = 1 }, { { key = "a", type = "int", category = "Stats" } })
    local bw = insp.borderWidth or 1
    A.truthy(bw > 0)
    A.truthy(insp.body.x >= bw)
    A.truthy(insp.body.x + insp.body.w <= insp.w - bw)
    local header = insp._groups[1].header
    A.eq(header.w, insp.body.w)
    A.truthy(header.w <= insp.w - 2 * bw)
end

T["inspector: drawOver redraws border"] = function()
    local ctx, insp = setup({ a = 1 }, { { key = "a", type = "int" } })
    ctx:draw()
    A.truthy(insp.drawOver ~= nil)
end

return T
