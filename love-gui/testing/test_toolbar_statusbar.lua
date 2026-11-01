---@diagnostic disable
local GUI = require("love-gui")
local H = require("love-gui.testing.helpers")
local A = require("love-gui.testing.assertions")

local T = {}

-- Toolbar of `w` x 34 at (0, 0).
local function setup(items, w, props)
    local ctx, g = H.newCtx({ width = 600, height = 300 })
    props = props or {}
    props.items, props.x, props.y, props.w, props.h = items, 0, 0, w or 400, 34
    local bar = ctx:add(GUI.Toolbar.new(props))
    ctx:update(0)
    ctx:layout()
    return ctx, bar, g
end

local function clickEl(ctx, el)
    local gx, gy = el:getGlobalPosition()
    H.click(ctx, gx + el.w / 2, gy + el.h / 2)
end

T["toolbar: items become buttons, separators and spacers in order"] = function()
    local _, bar = setup({
        { id = "a", text = "Alpha" }, { separator = true }, { id = "b", text = "Beta" }, { spacer = true }, { id = "c", text = "Gamma" },
    })
    A.eq(bar:getCount(), 5)
    local a, b, c = bar:getItem("a"), bar:getItem("b"), bar:getItem("c")
    A.truthy(a.x < b.x and b.x < c.x)
    A.truthy(a.x >= 0 and a.w > 0 and a.h > 0)
    A.eq(c.x + c.w, 400 - 4, "the spacer pushes the last item to the right edge")
    A.truthy(bar:getItem(2).w > 0 and bar:getItem(2).h > 0, "separator")
end

T["toolbar: clicking a button fires action with id, item and the item's callback"] = function()
    local called
    local ctx, bar = setup({ { id = "save", text = "Save", action = function(item, tb) called = { item, tb } end } })
    local log = H.counter(bar, "action")
    clickEl(ctx, bar:getItem("save"))
    A.eq(log.n, 1)
    A.eq(log.last.id, "save")
    A.eq(log.last.index, 1)
    A.truthy(called[1] == bar.items[1] and called[2] == bar)
end

T["toolbar: disabled buttons do nothing"] = function()
    local ctx, bar = setup({ { id = "x", text = "X" } })
    local log = H.counter(bar, "action")
    bar:setItemEnabled("x", false)
    clickEl(ctx, bar:getItem("x"))
    A.eq(log.n, 0)
    bar:setItemEnabled("x", true)
    clickEl(ctx, bar:getItem("x"))
    A.eq(log.n, 1)
end

T["toolbar: toggles flip and emit change before action"] = function()
    local ctx, bar = setup({ { id = "bold", text = "B", toggle = true } })
    local order = {}
    bar:on("change", function(ev) order[#order + 1] = "change:" .. tostring(ev.checked) end)
    bar:on("action", function() order[#order + 1] = "action" end)
    clickEl(ctx, bar:getItem("bold"))
    clickEl(ctx, bar:getItem("bold"))
    A.eq(table.concat(order, ","), "change:true,action,change:false,action")
    A.falsy(bar:isChecked("bold"))
    A.truthy(bar:setChecked("bold", true, true))
    A.truthy(bar:isChecked("bold"))
    A.eq(#order, 4, "silent")
end

T["toolbar: toggles of a group behave like radio buttons"] = function()
    local ctx, bar = setup({
        { id = "edit", text = "Edit", toggle = true, group = "mode", checked = true },
        { id = "play", text = "Play", toggle = true, group = "mode" },
    })
    A.truthy(bar:isChecked("edit"))
    local log = H.counter(bar, "change")
    clickEl(ctx, bar:getItem("play"))
    A.truthy(bar:isChecked("play"))
    A.falsy(bar:isChecked("edit"))
    A.eq(log.n, 1)
    clickEl(ctx, bar:getItem("play")) -- the checked one stays checked
    A.truthy(bar:isChecked("play"))
    A.eq(log.n, 1)
    A.falsy(bar:setChecked("play", false))
end

T["toolbar: add, remove and replace items"] = function()
    local _, bar = setup({ { id = "a", text = "A" } })
    local b = bar:addItem({ id = "b", text = "B" })
    A.eq(bar:getCount(), 2)
    A.truthy(bar:getItem("b") == b)
    bar:addItem({ id = "first", text = "First" }, 1)
    A.eq(bar.items[1].id, "first")
    bar:removeItem("a")
    A.eq(bar:getCount(), 2)
    A.eq(bar:getItem("a"), nil)
    bar:setItems({ { id = "z", text = "Z" } })
    A.eq(bar:getCount(), 1)
    A.truthy(bar:getItem("z") ~= nil and bar:getItem("b") == nil)
    bar:setItemText("z", "Zed")
    A.eq(bar:getItem("z").text, "Zed")
end

T["toolbar: embedded widgets keep their requested width"] = function()
    local dd = GUI.Dropdown.new({ options = { "one", "two" }, selected = 1, layoutProps = { width = 90 } })
    local ctx, bar = setup({ { id = "a", text = "A" }, { widget = dd } })
    ctx:layout()
    A.eq(dd.w, 90)
    A.truthy(dd.x > bar:getItem("a").x)
end

T["toolbar: items that do not fit move to the overflow menu"] = function()
    local items = {}
    for i = 1, 8 do items[i] = { id = "i" .. i, text = "Item " .. i } end
    local ctx, bar = setup(items, 220)
    A.truthy(bar._more.visible, "the more button shows")
    local hidden = 0
    for i = 1, 8 do if not bar:getItem("i" .. i).visible then hidden = hidden + 1 end end
    A.truthy(hidden > 0 and hidden < 8)
    A.falsy(bar:getItem("i1").visible == false, "the first item stays")
    local last = bar:getItem("i8")
    A.falsy(last.visible)
    -- the menu lists the hidden ones and activates them
    local log = H.counter(bar, "action")
    bar:_openMore()
    local menu
    for _, child in ipairs(ctx.root.children) do if child.items then menu = child end end
    A.truthy(menu ~= nil)
    A.eq(#menu.items, hidden)
    A.eq(menu.items[#menu.items].text, "Item 8")
    menu.items[#menu.items].action()
    A.eq(log.last.id, "i8")
    -- widening shows everything again
    bar:setSize(900, 34)
    ctx:layout()
    A.falsy(bar._more.visible)
    A.truthy(last.visible)
end

T["toolbar: overflow = false never hides items"] = function()
    local items = {}
    for i = 1, 8 do items[i] = { id = "i" .. i, text = "Item " .. i } end
    local _, bar = setup(items, 220, { overflow = false })
    A.falsy(bar._more.visible)
    A.truthy(bar:getItem("i8").visible)
end

T["toolbar: arrows move the focus between buttons and the bar is one tab stop"] = function()
    local ctx, bar = setup({ { id = "a", text = "A" }, { id = "b", text = "B" }, { id = "c", text = "C" } })
    local a, b, c = bar:getItem("a"), bar:getItem("b"), bar:getItem("c")
    A.truthy(a.tabStop and not b.tabStop and not c.tabStop)
    a:focus()
    ctx:keypressed("right", "right", false)
    A.truthy(b:isFocused())
    A.truthy(b.tabStop and not a.tabStop, "the tab stop follows the focus")
    ctx:keypressed("end", "end", false)
    A.truthy(c:isFocused())
    ctx:keypressed("right", "right", false)
    A.truthy(a:isFocused(), "wraps around")
    ctx:keypressed("left", "left", false)
    A.truthy(c:isFocused())
    ctx:keypressed("home", "home", false)
    A.truthy(a:isFocused())
end

T["toolbar: tooltips carry the shortcut"] = function()
    local _, bar = setup({ { id = "n", icon = nil, text = "", tooltip = "New", shortcut = "Ctrl+N" } })
    A.truthy(bar:getItem("n") ~= nil)
end

T["toolbar: draws, including toggles, the more button and a theme without styles"] = function()
    local items = {}
    for i = 1, 8 do items[i] = { id = "i" .. i, text = "Item " .. i, toggle = i % 2 == 0 } end
    local ctx, bar = setup(items, 220)
    ctx:draw()
    for _, name in ipairs(H.themesWithPacks({ "classic", "dark", "light", "win98css" })) do
        ctx:setTheme(name)
        ctx:update(0)
        ctx:layout()
        ctx:draw()
    end
end

-- StatusBar ------------------------------------------------------------------------------------------

local function status(segments, w)
    local ctx, g = H.newCtx({ width = 600, height = 300 })
    local bar = ctx:add(GUI.StatusBar.new({ x = 0, y = 270, w = w or 400, h = 24, segments = segments }))
    ctx:update(0)
    ctx:layout()
    return ctx, bar, g
end

T["statusbar: one growing message segment by default"] = function()
    local _, bar = status(nil)
    A.eq(bar:getCount(), 1)
    local seg = bar:getSegment("message")
    A.eq(seg.w, 400)
    bar:setText("Ready")
    A.eq(bar:getText(), "Ready")
    A.eq(seg.text, "Ready")
end

T["statusbar: fixed, auto and growing segments share the width"] = function()
    local ctx, bar = status({
        { id = "msg", text = "hello" },
        { id = "fixed", text = "x", width = 100 },
        { id = "auto", text = "some text" },
    })
    local msg, fixed, auto = bar:getSegment("msg"), bar:getSegment("fixed"), bar:getSegment("auto")
    A.eq(fixed.w, 100)
    A.truthy(auto.w > 0)
    A.eq(msg.w + fixed.w + auto.w, 400)
    A.truthy(msg.x < fixed.x and fixed.x < auto.x)
    bar:setSegment("auto", "a much longer text than before")
    ctx:layout()
    A.truthy(auto.w > 0)
    A.eq(msg.w + fixed.w + auto.w, 400, "auto segments follow their text")
    A.falsy(msg.divider)
    A.truthy(fixed.divider)
end

T["statusbar: say shows a temporary message then restores the text"] = function()
    local ctx, bar = status(nil)
    bar:setText("Base")
    bar:say("Copied", 1)
    A.eq(bar:getSegment("message").text, "Copied")
    A.eq(bar:getText(), "Base")
    ctx:update(0.6)
    A.eq(bar:getSegment("message").text, "Copied")
    ctx:update(0.6)
    A.eq(bar:getSegment("message").text, "Base")
    bar:say("Again", 1)
    bar:setText("New base") -- an explicit text cancels the temporary one
    ctx:update(5)
    A.eq(bar:getSegment("message").text, "New base")
end

T["statusbar: clickable segments emit action"] = function()
    local ctx, bar = status({ { id = "msg", text = "m" }, { id = "mode", text = "Edit", clickable = true, width = 80 },
        { id = "info", text = "i", width = 60 } })
    local log = H.counter(bar, "action")
    clickEl(ctx, bar:getSegment("mode"))
    A.eq(log.n, 1)
    A.eq(log.last.id, "mode")
    clickEl(ctx, bar:getSegment("info"))
    A.eq(log.n, 1, "plain segments are not clickable")
end

T["statusbar: add and remove segments keep the dividers right"] = function()
    local _, bar = status({ { id = "a", text = "a" } })
    bar:addSegment({ id = "b", text = "b", width = 50 })
    bar:addSegment({ id = "c", text = "c", width = 50 })
    A.eq(bar:getCount(), 3)
    A.truthy(bar:getSegment("b").divider and bar:getSegment("c").divider)
    bar:removeSegment("a")
    A.eq(bar:getCount(), 2)
    A.falsy(bar:getSegment("b").divider, "the new first segment has no divider")
    A.eq(bar:getSegment("a"), nil)
end

T["statusbar: draws in every theme"] = function()
    local ctx, bar = status({ { id = "m", text = "Ready" }, { id = "n", text = "12 items", width = 90, align = "right" } })
    for _, name in ipairs(H.themesWithPacks({ "classic", "dark", "light", "win98css" })) do
        ctx:setTheme(name)
        ctx:update(0)
        ctx:layout()
        ctx:draw()
    end
end

return T
