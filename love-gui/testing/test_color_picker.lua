---@diagnostic disable
local GUI = require("love-gui")
local H = require("love-gui.testing.helpers")
local A = require("love-gui.testing.assertions")
local Color = require("love-gui.render.color")

local T = {}

local function near(a, b, eps)
    if math.abs(a - b) > (eps or 1e-6) then error(("expected ~%s, got %s"):format(b, a), 2) end
end

local function setup(props)
    local ctx, g = H.newCtx({ width = 500, height = 600 })
    props = props or {}
    props.x, props.y, props.w, props.h = 10, 10, props.w or 260, props.h or 360
    local picker = ctx:add(GUI.ColorPicker.new(props))
    ctx:update(0)
    ctx:layout()
    return ctx, picker, g
end

T["color: conversions between RGB, HSV, HSL and hex"] = function()
    local r, g, b = Color.hsvToRgb(0, 1, 1)
    A.eq(r, 1); A.eq(g, 0); A.eq(b, 0)
    local h, s, v = Color.rgbToHsv(0, 1, 0)
    near(h, 1 / 3); A.eq(s, 1); A.eq(v, 1)
    near(select(3, Color.rgbToHsl(1, 0, 0)), 0.5)
    A.eq(Color.toHex(1, 0.5, 0), "#ff8000")
    A.eq(Color.toHex(1, 0, 0, 0.5, true), "#ff000080")
    local pr, pg, pb, pa = Color.parseHex("#f80")
    near(pr, 1); near(pg, 0x88 / 255); near(pb, 0); A.eq(pa, 1)
    A.eq(Color.parseHex("nope"), nil)
    A.eq(Color.parseHex("#12345"), nil)
    near(Color.contrast(Color.luminance(1, 1, 1), Color.luminance(0, 0, 0)), 21)
    A.eq(Color.byte(2), 255)
    A.eq(Color.byte(-1), 0)
end

T["colorpicker: setColor and getColor round-trip, hex and tables"] = function()
    local _, p = setup({ color = { 0.2, 0.4, 0.6 } })
    local c = p:getColor()
    near(c[1], 0.2); near(c[2], 0.4); near(c[3], 0.6); A.eq(c[4], 1)
    A.eq(p:getHex(), "#336699")
    A.truthy(p:setColor("#ff0000"))
    near(p:getColor()[1], 1); near(p:getColor()[2], 0)
    A.falsy(p:setColor("#ff0000"), "same color: no change")
    A.falsy(p:setColor("garbage"))
    A.truthy(p:setColor({ 0, 0, 1, 0.5 }))
    A.eq(p:getHex(), "#0000ff80", "alpha shows in the hex only when below 1")
    A.eq(p:getHex(true), "#0000ff80")
end

T["colorpicker: change event carries the color; silent changes do not"] = function()
    local _, p = setup({ color = "#000000" })
    local log = H.counter(p, "change")
    p:setColor("#00ff00")
    A.eq(log.n, 1)
    A.eq(log.last.hex, "#00ff00")
    near(log.last.g, 1)
    A.eq(log.last.color[4], 1)
    p:setColor("#0000ff", true)
    A.eq(log.n, 1)
    A.eq(p:getHex(), "#0000ff")
end

T["colorpicker: the hue survives gray and black"] = function()
    local _, p = setup({ color = "#ff0000" })
    p:setColor("#336699")
    local hue = p._hue
    p:setColor("#808080")
    A.eq(p._hue, hue, "gray keeps the last hue")
    p:setColor("#000000")
    A.eq(p._hue, hue)
    A.eq(p.plane.hue, hue)
end

T["colorpicker: alpha = false pins alpha to 1 and hides the bar"] = function()
    local _, p = setup({ color = { 1, 0, 0, 0.3 }, alpha = false })
    A.eq(p.alphaBar, nil)
    A.eq(p:getColor()[4], 1)
    p:setColor({ 0, 1, 0, 0.2 })
    A.eq(p:getColor()[4], 1)
    A.eq(#p.channelFields, 3)
end

T["colorpicker: dragging the plane and the bars edits the color"] = function()
    local ctx, p = setup({ color = "#ff0000", alpha = true })
    local log = H.counter(p, "change")
    local gx, gy = p.plane:getGlobalPosition()
    -- top-right corner: full saturation and value
    ctx:mousemoved(gx + p.plane.w - 1, gy, 0, 0)
    ctx:mousepressed(gx + p.plane.w - 1, gy, 1, false, 1)
    near(p._sat, 1); near(p._val, 1)
    -- bottom-left corner: value 0
    ctx:mousemoved(gx, gy + p.plane.h - 1, 0, 0)
    near(p._val, 0)
    ctx:mousereleased(gx, gy + p.plane.h - 1, 1, false, 1)
    A.truthy(log.n >= 1)
    A.eq(p:getHex(), "#000000")

    local hx, hy = p.hueBar:getGlobalPosition()
    H.click(ctx, hx + p.hueBar.w / 2, hy + 5)
    near(p._hue, 0.5, 0.01)
    local ax, ay = p.alphaBar:getGlobalPosition()
    H.click(ctx, ax + 1, ay + 5)
    near(p._alpha, 0, 0.02)
end

T["colorpicker: keyboard nudges the plane"] = function()
    local ctx, p = setup({ color = "#808080" })
    p:setColor({ 0.5, 0.25, 0.25 })
    local s0 = p._sat
    p.plane:focus()
    ctx:keypressed("right", "right", false)
    near(p._sat, s0 + 0.01, 1e-9)
end

T["colorpicker: hex field and RGB fields edit the color"] = function()
    local _, p = setup({ color = "#000000" })
    p.hexInput:setText("#102030", true)
    p.hexInput:emit("submit", { text = "#102030" })
    A.eq(p:getHex(), "#102030")
    p.channelFields[1]:setValue(255)
    A.eq(p:getHex(), "#ff2030")
    p.channelFields[4]:setValue(128)
    near(p:getColor()[4], 128 / 255)
    p.hexInput:setText("oops", true)
    p.hexInput:emit("submit", { text = "oops" })
    A.eq(p.hexInput:getText(), "#ff203080", "invalid text goes back to the current color")
end

T["colorpicker: old swatch goes back, palette swatches pick"] = function()
    local ctx, p = setup({ color = "#112233", palette = { "#ff0000", { 0, 1, 0 } } })
    p:setColor("#abcdef")
    local sx, sy = p.oldSwatch:getGlobalPosition()
    H.click(ctx, sx + 5, sy + 5)
    A.eq(p:getHex(), "#112233")
    local line = p.children[#p.children]
    local first = line.children[1]
    local gx, gy = first:getGlobalPosition()
    H.click(ctx, gx + 5, gy + 5)
    A.eq(p:getHex(), "#ff0000")
    p:setOldColor("#00ff00")
    near(p.oldSwatch.color[2], 1)
end

T["colorpicker: show opens a modal window; OK selects, Cancel and Esc cancel"] = function()
    local ctx = H.newCtx({ width = 500, height = 600 })
    local picked, cancelled, live
    local win = GUI.ColorPicker.show(ctx, { color = "#ff0000", onSelect = function(c) picked = c end,
        onCancel = function() cancelled = (cancelled or 0) + 1 end, onChange = function(c) live = c end })
    ctx:update(0)
    ctx:layout()
    A.truthy(win.picker ~= nil)
    win.picker:setColor("#00ff00")
    near(live[2], 1)
    local ok = win.content.children[#win.content.children].children[2]
    ok:activate()
    near(picked[2], 1)
    A.eq(cancelled, nil)
    A.truthy(win:isDestroyed())

    local win2 = GUI.ColorPicker.show(ctx, { onCancel = function() cancelled = (cancelled or 0) + 1 end })
    ctx:update(0)
    win2.content.children[#win2.content.children].children[1]:activate()
    A.eq(cancelled, 1)
    local win3 = GUI.ColorPicker.show(ctx, { onCancel = function() cancelled = (cancelled or 0) + 1 end })
    win3:close()
    A.eq(cancelled, 2, "closing the window cancels")
end

T["colorpicker: draws in every theme"] = function()
    local ctx, p = setup({ color = { 0.3, 0.6, 0.9, 0.8 }, palette = { "#f00", "#0f0" } })
    for _, name in ipairs(H.themesWithPacks({ "classic", "dark", "light", "win98css" })) do
        ctx:setTheme(name)
        ctx:update(0)
        ctx:layout()
        ctx:draw()
    end
end

T["colorpicker: DSL and the inspector-style color table"] = function()
    local _, refs = GUI.build({ type = "ColorPicker", id = "cp", w = 240, h = 330, color = "#336699" })
    A.eq(refs.cp:getHex(), "#336699")
end

return T
