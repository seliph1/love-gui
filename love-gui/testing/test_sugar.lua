---@diagnostic disable
-- Constructor shortcuts: call syntax, `on = {...}`, flat layout props, multi-add and positional arguments.
local GUI = require("love-gui")
local H = require("love-gui.testing.helpers")
local A = require("love-gui.testing.assertions")

local T = {}

T["classes are callable with a lone table"] = function()
    local a = GUI.Button { text = "OK" }
    A.eq(a.text, "OK")
    A.eq(getmetatable(a), GUI.Button)
    local b = GUI.Label()
    A.eq(b.text, "")
end

T["on = {...} registers listeners and is not copied onto the element"] = function()
    local n, m = 0, 0
    local b = GUI.Button { text = "x", on = { action = function() n = n + 1 end, click = function() m = m + 1 end } }
    A.eq(type(b.on), "function") -- still the method
    b:activate()
    A.eq(n, 1)
    A.eq(m, 0)
    A.errors(function() GUI.Button { on = { action = "nope" } } end, "must be a function")
end

T["flat grow/shrink/alignSelf merge into layoutProps"] = function()
    local shared = { height = 20, grow = 9 }
    local e = GUI.Label { text = "a", grow = 1, shrink = 0, alignSelf = "center", layoutProps = shared }
    A.eq(e.layoutProps.shrink, 0)
    A.eq(e.layoutProps.alignSelf, "center")
    A.eq(e.layoutProps.height, 20)
    A.eq(e.layoutProps.grow, 9) -- explicit layoutProps wins
    A.eq(e.grow, nil)
    A.eq(shared.shrink, nil) -- shared table untouched
    local f = GUI.Label { text = "b", grow = 2 }
    A.eq(f.layoutProps.grow, 2)
end

T["w/h = 'auto' become layoutProps and keep the size unset"] = function()
    local e = GUI.Label { text = "a", w = "auto", h = "auto" }
    A.eq(e.layoutProps.width, "auto")
    A.eq(e.layoutProps.height, "auto")
    A.eq(e.w, 0)
    A.eq(e.h, 0)
    local f = GUI.Label { text = "a", h = 30 }
    A.eq(f.h, 30)
    A.eq(f.layoutProps, nil)
end

T["sugar lays out like layoutProps"] = function()
    local ctx = H.newCtx()
    local win = ctx:createWindow({ title = "t", x = 0, y = 0, w = 200, h = 200 })
    win:flex { direction = "column" }
    local a = win:add(GUI.Container { h = 20 })
    local b = win:add(GUI.Container { grow = 1 })
    ctx:update(0)
    ctx:draw()
    A.eq(a.h, 20)
    A.truthy(b.h > 20)
end

T["add accepts several children and an array"] = function()
    local p = GUI.Container()
    local a, b, c = GUI.Label(), GUI.Label(), GUI.Label()
    local ra, rb = p:add(a, b)
    A.eq(ra, a)
    A.eq(rb, b)
    A.eq(#p.children, 2)
    local q = GUI.Container()
    q:add({ a, b, c })
    A.eq(#q.children, 3)
    A.eq(q.children[3], c)
    A.eq(a.parent, q)
    A.eq(#p.children, 0)
    A.eq(select("#", q:add({})), 0)
    -- the index form still works
    local d = GUI.Label()
    q:add(d, 1)
    A.eq(q.children[1], d)
end

T["add with several children goes through Window and Context"] = function()
    local ctx = H.newCtx()
    local win = ctx:createWindow({ title = "t", w = 100, h = 100 })
    local a, b = GUI.Label(), GUI.Label()
    win:add(a, b)
    A.eq(a.parent, win.content)
    A.eq(b.parent, win.content)
    local c, d = GUI.Label(), GUI.Label()
    ctx:add(c, d)
    A.eq(c.parent, ctx.root)
    A.eq(d.parent, ctx.root)
end

T["add with several children still validates each child"] = function()
    local p = GUI.Container()
    A.errors(function() p:add(GUI.Label(), p) end, "itself")
    A.errors(function() p:add({ GUI.Label(), "x" }) end, "must be an Element")
end

T["positional Label and Button"] = function()
    local l = GUI.Label("Hello")
    A.eq(l.text, "Hello")
    local l2 = GUI.Label("Hi", { wrap = true, grow = 1 })
    A.eq(l2.text, "Hi")
    A.eq(l2.wrap, true)
    A.eq(l2.layoutProps.grow, 1)
    A.eq(GUI.Label(42).text, "42")

    local n = 0
    local b = GUI.Button("Save", function() n = n + 1 end, { icon = "disk" })
    A.eq(b.text, "Save")
    A.eq(b.icon, "disk")
    b:activate()
    A.eq(n, 1)
    -- `.new` takes the same forms
    A.eq(GUI.Button.new("Go").text, "Go")
    A.eq(GUI.Button.new({ text = "Go" }).text, "Go")
end

T["positional table keeps its own on-listeners"] = function()
    local a, b = 0, 0
    local btn = GUI.Button({ text = "x", on = { action = function() a = a + 1 end, hover = function() end } },
        function() b = b + 1 end)
    btn:activate()
    A.eq(a, 0) -- same event: the positional function replaces the table's
    A.eq(b, 1)
    A.truthy(btn._listeners.hover)
end

T["positional Checkbox/Toggle/Radio"] = function()
    local seen
    local c = GUI.Checkbox("Mute", true, function(ev) seen = ev.value end)
    A.eq(c.text, "Mute")
    A.eq(c.checked, true)
    c:setChecked(false)
    A.eq(seen, false)
    A.eq(GUI.Toggle("Full").checked, false)
    local r = GUI.Radio("Low", false, nil, { group = "q", value = "low" })
    A.eq(r.group, "q")
    A.eq(r.text, "Low")
end

T["positional misuse raises a clear error"] = function()
    A.errors(function() GUI.Label("a", "b") end, "too many positional")
    A.errors(function() GUI.Label("a", function() end) end, "positionalEvent")
    A.errors(function() GUI.Container("a") end, "too many positional")
end

T["instances are still not callable"] = function()
    A.errors(function() local l = GUI.Label(); l() end, "element instance")
end

return T
