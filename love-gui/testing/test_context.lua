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

return T
