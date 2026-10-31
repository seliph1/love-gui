---@diagnostic disable
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")

local T = {}

T["layout só roda quando invalidado"] = function()
    local gui = GUI.new({ width = 100, height = 100 })
    local runs = 0
    local El = GUI.Element:extend()
    function El:layoutSelf() runs = runs + 1 end
    local el = El:create()
    gui:add(el)
    gui:update(0)
    A.eq(runs, 1)
    gui:update(0)
    A.eq(runs, 1, "sem mudanças não recalcula")
    el:setSize(10, 10)
    gui:update(0)
    A.eq(runs, 2)
end

T["invalidação propaga até a raiz em subárvore aninhada"] = function()
    local gui = GUI.new({ width = 100, height = 100 })
    local a, b = GUI.Element.new(), GUI.Element.new()
    gui:add(a); a:add(b)
    gui:update(0)
    A.falsy(gui.needsLayout)
    b:setSize(5, 5)
    A.truthy(gui.needsLayout)
    A.truthy(gui.root._layoutDirty)
end

T["destroy do contexto destrói a árvore"] = function()
    local gui = GUI.new({ width = 10, height = 10 })
    local el = GUI.Element.new()
    gui:add(el)
    gui:destroy()
    A.truthy(el:isDestroyed())
end

T["attach chains the previous callbacks and detach restores them"] = function()
    local gui = GUI.new({ width = 100, height = 100 })
    local calls = {}
    local target = {
        update = function(dt) calls[#calls + 1] = "prev.update" end,
        keypressed = function(key) calls[#calls + 1] = "prev.key:" .. key end,
    }
    local prevUpdate = target.update
    local seen = {}
    function gui:update(dt) seen[#seen + 1] = "update" end
    function gui:keypressed(key) seen[#seen + 1] = key; return key == "x" end -- "x" is consumed
    local detach = gui:attach({ target = target, debugKey = "f12" })

    target.update(0.1)
    A.eq(seen[1], "update")
    A.eq(calls[1], "prev.update", "the previous callback still runs")

    target.keypressed("a")
    A.eq(calls[2], "prev.key:a")
    target.keypressed("x")
    A.eq(#calls, 2, "a consumed key does not reach the previous callback")

    A.falsy(gui:isDebug())
    target.keypressed("f12")
    A.truthy(gui:isDebug(), "debugKey toggles the overlay")

    detach()
    A.eq(target.update, prevUpdate, "detach restores the previous callback")
    A.eq(target.textinput, nil)
end

return T
