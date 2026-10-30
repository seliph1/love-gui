---@diagnostic disable: need-check-nil, missing-parameter, assign-type-mismatch, param-type-mismatch
local Element = require("love-gui.core.element")
local A = require("love-gui.testing.assertions")

local T = {}

T["add/remove mantém pai e filhos consistentes"] = function()
    local p, c = Element.new(), Element.new()
    p:add(c)
    A.eq(c.parent, p)
    A.eq(p.children[1], c)
    A.truthy(p:remove(c))
    A.eq(c.parent, nil)
    A.eq(#p.children, 0)
    A.falsy(p:remove(c))
end

T["add move filho entre pais"] = function()
    local a, b, c = Element.new(), Element.new(), Element.new()
    a:add(c)
    b:add(c)
    A.eq(#a.children, 0)
    A.eq(c.parent, b)
end

T["rejeita ciclos"] = function()
    local a, b, c = Element.new(), Element.new(), Element.new()
    a:add(b); b:add(c)
    A.errors(function() a:add(a) end, "si mesmo")
    A.errors(function() c:add(a) end, "ciclo")
    A.errors(function() b:add(a) end, "ciclo")
    A.eq(a.parent, nil)
end

T["ordem: bringToFront/sendToBack/index"] = function()
    local p = Element.new()
    local a, b, c = Element.new(), Element.new(), Element.new()
    p:add(a); p:add(b); p:add(c)
    a:bringToFront()
    A.eq(p.children[3], a)
    A.eq(#p.children, 3)
    a:sendToBack()
    A.eq(p.children[1], a)
    p:add(Element.new(), 2)
    A.eq(#p.children, 4)
end

T["destroy é recursivo, desanexa e é idempotente"] = function()
    local p, c, g = Element.new(), Element.new(), Element.new()
    p:add(c); c:add(g)
    local destroyed = {}
    for _, e in ipairs({ p, c, g }) do
        e.onDestroy = function(self) destroyed[#destroyed + 1] = self end
    end
    c:destroy()
    A.truthy(c:isDestroyed()); A.truthy(g:isDestroyed())
    A.eq(#p.children, 0)
    A.eq(c.parent, nil)
    A.eq(#destroyed, 2)
    c:destroy()
    A.eq(#destroyed, 2)
    A.errors(function() p:add(c) end, "destruído")
end

T["coordenadas globais somam ancestrais"] = function()
    local a = Element.new({ x = 10, y = 20 })
    local b = Element.new({ x = 5, y = 5, w = 10, h = 10 })
    a:add(b)
    local gx, gy = b:getGlobalPosition()
    A.eq(gx, 15); A.eq(gy, 25)
    A.truthy(b:containsGlobalPoint(15, 25))
    A.falsy(b:containsGlobalPoint(25, 25))
    local lx, ly = b:toLocal(17, 27)
    A.eq(lx, 2); A.eq(ly, 2)
end

T["draw respeita visibilidade e ordem; update tolera remoção"] = function()
    local log = {}
    local Probe = Element:extend()
    function Probe:drawSelf() log[#log + 1] = self.name end
    local p = Probe:create({ name = "p" })
    local a, b = Probe:create({ name = "a" }), Probe:create({ name = "b" })
    p:add(a); p:add(b)
    p:draw()
    A.eq(table.concat(log, ","), "p,a,b")
    a:setVisible(false)
    log = {}
    p:draw()
    A.eq(table.concat(log, ","), "p,b")

    local updated = 0
    local Self = Element:extend()
    function Self:updateSelf() updated = updated + 1; self:removeFromParent() end
    local q = Element.new()
    q:add(Self:create()); q:add(Self:create())
    q:update(0)
    A.eq(updated, 2)
end

return T
