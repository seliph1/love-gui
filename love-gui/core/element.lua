-- Elemento base da árvore da GUI.
--
-- Convenções:
--   * Elemento.new(props) cria; Subclasse = Element:extend() para derivar.
--   * Coordenadas (x, y) são locais ao pai. Filhos[1] é o fundo, o último é o topo.
--   * Hooks para subclasses: updateSelf(dt), drawSelf(), layoutSelf(), onDestroy().
--   * remove() apenas desanexa; destroy() desanexa e destrói todos os descendentes.
local Element = {}
Element.__index = Element

function Element:extend()
    local class = {}
    for k, v in pairs(self) do
        if k:sub(1, 2) == "__" and k ~= "__index" then class[k] = v end
    end
    class.__index = class
    class.super = self
    return setmetatable(class, self)
end

function Element.new(props)
    return Element:create(props)
end

-- Construtor compartilhado: `Classe:create(props)` funciona para qualquer subclasse.
function Element:create(props)
    local el = setmetatable({
        parent = nil,
        children = {},
        x = 0, y = 0, w = 0, h = 0,
        visible = true,
        name = nil,
        _destroyed = false,
        _layoutDirty = true,
    }, self)
    if props then
        for k, v in pairs(props) do el[k] = v end
    end
    return el
end

---------------------------------------------------------------------------
-- Árvore
---------------------------------------------------------------------------

function Element:isDestroyed()
    return self._destroyed
end

function Element:isDescendantOf(other)
    local p = self.parent
    while p do
        if p == other then return true end
        p = p.parent
    end
    return false
end

function Element:getRoot()
    local el = self
    while el.parent do el = el.parent end
    return el
end

function Element:getContext()
    return self:getRoot().ctx
end

function Element:indexOf(child)
    for i, c in ipairs(self.children) do
        if c == child then return i end
    end
    return nil
end

-- Adiciona `child` ao topo (ou na posição `index`). Se já tiver outro pai, é movido.
-- Erros de uso (ciclo, elemento destruído, auto-adição) lançam erro.
function Element:add(child, index)
    assert(type(child) == "table" and child.children, "add: child deve ser um Element")
    assert(not self._destroyed, "add: pai destruído")
    assert(not child._destroyed, "add: child destruído")
    assert(child ~= self, "add: elemento não pode ser filho de si mesmo")
    assert(not self:isDescendantOf(child), "add: ciclo — child é ancestral do pai")

    if child.parent then child.parent:remove(child) end

    local n = #self.children
    if index == nil or index > n then index = n + 1 end
    if index < 1 then index = 1 end
    table.insert(self.children, index, child)
    child.parent = self
    self:invalidateLayout()
    return child
end

-- Desanexa `child` sem destruí-lo. Retorna true se era filho.
function Element:remove(child)
    local i = self:indexOf(child)
    if not i then return false end
    table.remove(self.children, i)
    child.parent = nil
    self:invalidateLayout()
    return true
end

function Element:removeFromParent()
    if self.parent then self.parent:remove(self) end
end

function Element:bringToFront()
    local p = self.parent
    if p and p.children[#p.children] ~= self then p:add(self) end
end

function Element:sendToBack()
    local p = self.parent
    if p and p.children[1] ~= self then p:add(self, 1) end
end

-- Destrói o elemento e todos os descendentes. Idempotente.
function Element:destroy()
    if self._destroyed then return end
    local children = self.children
    while #children > 0 do
        children[#children]:destroy() -- cada filho se desanexa do pai
    end
    if self.onDestroy then self:onDestroy() end
    self:removeFromParent()
    self._destroyed = true
    self.parent = nil
    self.ctx = nil
end

---------------------------------------------------------------------------
-- Geometria
---------------------------------------------------------------------------

function Element:setPosition(x, y)
    if self.x == x and self.y == y then return end
    self.x, self.y = x, y
    -- Posição de um filho não altera o layout do próprio elemento, só o do pai.
    if self.parent then self.parent:invalidateLayout() end
end

function Element:setSize(w, h)
    if self.w == w and self.h == h then return end
    self.w, self.h = w, h
    self:invalidateLayout() -- também sobe até os ancestrais
end

function Element:setVisible(visible)
    visible = not not visible
    if self.visible == visible then return end
    self.visible = visible
    if self.parent then self.parent:invalidateLayout() end
end

-- Posição global (soma dos x/y dos ancestrais).
function Element:getGlobalPosition()
    local gx, gy = self.x, self.y
    local p = self.parent
    while p do
        gx, gy = gx + p.x, gy + p.y
        p = p.parent
    end
    return gx, gy
end

function Element:getGlobalBounds()
    local gx, gy = self:getGlobalPosition()
    return gx, gy, self.w, self.h
end

function Element:toLocal(gx, gy)
    local ox, oy = self:getGlobalPosition()
    return gx - ox, gy - oy
end

function Element:containsGlobalPoint(gx, gy)
    local x, y, w, h = self:getGlobalBounds()
    return gx >= x and gy >= y and gx < x + w and gy < y + h
end

---------------------------------------------------------------------------
-- Layout, atualização e desenho
---------------------------------------------------------------------------

-- Marca este elemento e os ancestrais como precisando de layout.
-- Invariante: todo elemento sujo tem pai sujo, então a subida pode parar cedo.
function Element:invalidateLayout()
    local el = self
    while el and not el._layoutDirty do
        el._layoutDirty = true
        el = el.parent
    end
    -- Mesmo se parou cedo, garante que a raiz avise o contexto.
    local ctx = self:getContext()
    if ctx then ctx.needsLayout = true end
end

function Element:layout()
    if not self._layoutDirty then return end
    self._layoutDirty = false
    if self.layoutSelf then self:layoutSelf() end
    -- layoutSelf pode ter redimensionado/alterado filhos; percorre o estado atual.
    for _, child in ipairs(self.children) do
        child:layout()
    end
end

function Element:update(dt)
    if self.updateSelf then self:updateSelf(dt) end
    -- Itera tolerando que um filho se remova durante o update.
    local children = self.children
    local i = 1
    while i <= #children do
        local child = children[i]
        child:update(dt)
        if children[i] == child then i = i + 1 end
    end
end

function Element:draw()
    if not self.visible then return end
    if self.drawSelf then self:drawSelf() end
    for _, child in ipairs(self.children) do
        child:draw()
    end
end

return Element
