-- Entrada: traduz callbacks do LÖVE em eventos da GUI.
-- Cuida de hit-testing, hover, pressionamento/clique, captura do mouse e roteamento
-- do teclado para o elemento focado.
local prefix = (...):match("^(.*)%.[^.]+$")
local Events = require(prefix .. ".events")
local Focus = require(prefix .. ".focus")

---Tradutor dos callbacks do LÖVE em eventos da GUI.
---@class GUI.Input
---@field ctx GUI.Context
---@field hovered GUI.Element|nil     # elemento sob o cursor
---@field captured GUI.Element|nil    # elemento que recebe todo o mouse
---@field mx number|nil               # última posição do cursor
---@field my number|nil
---@field pressed table<integer, GUI.Element>  # botão -> elemento sobre o qual foi pressionado
local Input = {}
Input.__index = Input

---@param ctx GUI.Context
---@return GUI.Input
function Input.new(ctx)
    return setmetatable({
        ctx = ctx,
        hovered = nil,   -- elemento sob o cursor (nil se só a raiz/nada)
        captured = nil,  -- elemento que recebe o mouse independentemente da posição
        pressed = {},    -- botão -> elemento sobre o qual foi pressionado
        mx = nil, my = nil,
    }, Input)
end

---------------------------------------------------------------------------
-- Hit-testing
---------------------------------------------------------------------------

-- ox, oy: origem global do pai. Filhos de cima (fim da lista) têm prioridade.
local function hit(el, px, py, ox, oy)
    if not el.visible then return nil end
    local ex, ey = ox + el.x, oy + el.y
    local inside = px >= ex and py >= ey and px < ex + el.w and py < ey + el.h
    if el.clipChildren then
        if not inside then return nil end
        if el.borderWidth then -- filhos só recebem o mouse dentro da borda
            local l, t, w, h = el:getClipRect()
            if px < ex + l or py < ey + t or px >= ex + l + w or py >= ey + t + h then
                return el.hittable and el or nil
            end
        end
    end
    local ch = el.children
    local sx, sy = el.scrollX or 0, el.scrollY or 0
    local cx, cy = ex - sx, ey - sy
    local index = el.childIndex
    if index and not el._layoutDirty then
        local list, n = index:query(sx, sy, el.w, el.h)
        for k = n, 1, -1 do
            local r = hit(ch[list[k]], px, py, cx, cy)
            if r then return r end
        end
    else
        for i = #ch, 1, -1 do
            local r = hit(ch[i], px, py, cx, cy)
            if r then return r end
        end
    end
    if inside and el.hittable then return el end
    return nil
end

--- Elemento mais alto na ordem visual sob (x, y) em coordenadas globais, ou nil.
---@param x number
---@param y number
---@return GUI.Element|nil
function Input:hitTest(x, y)
    return hit(self.ctx.root, x, y, 0, 0)
end

---------------------------------------------------------------------------
-- Estado
---------------------------------------------------------------------------

---@param el GUI.Element|nil
function Input:setHover(el)
    local old = self.hovered
    if el == old then return end
    self.hovered = el
    local x, y = self.mx, self.my
    if old and not old._destroyed then
        Events.emit("mouseleave", old, { x = x, y = y, bubbles = false, always = true })
    end
    if el then
        Events.emit("mouseenter", el, { x = x, y = y, bubbles = false })
    end
end

---@param el GUI.Element
---@return boolean
function Input:capture(el)
    if not el:isShown() then return false end
    self.captured = el
    return true
end

---@param el GUI.Element
function Input:release(el)
    if el == nil or self.captured == el then self.captured = nil end
end

--- Descarta referências a elementos removidos, escondidos ou destruídos.
function Input:validate()
    local h = self.hovered
    if h and not h:isShown() then self:setHover(nil) end
    local c = self.captured
    if c and not c:isShown() then self.captured = nil end
    for button, el in pairs(self.pressed) do
        if not el:isShown() then self.pressed[button] = nil end
    end
    self.ctx.focus:validate()
end

--- Chamado por Element:destroy antes de o elemento ser marcado como destruído.
---@param el GUI.Element
function Input:forget(el)
    if self.hovered == el then self:setHover(nil) end
    if self.captured == el then self.captured = nil end
    for button, p in pairs(self.pressed) do
        if p == el then self.pressed[button] = nil end
    end
    if self.ctx.focus.focused == el then self.ctx.focus:clear() end
end

--- Por quadro: mantém o hover correto mesmo se a interface mudou sob o cursor parado.
function Input:update()
    self:validate()
    if self.mx then self:setHover(self:hitTest(self.mx, self.my)) end
end

---------------------------------------------------------------------------
-- Mouse
---------------------------------------------------------------------------

-- Todos os handlers de mouse retornam true se havia um elemento da GUI sob o cursor
-- (útil para o jogo decidir se deve ignorar o clique).

---@param x number
---@param y number
---@param dx number
---@param dy number
---@param istouch? boolean
---@return boolean consumed
function Input:mousemoved(x, y, dx, dy, istouch)
    self:validate()
    self.mx, self.my = x, y
    local h = self:hitTest(x, y)
    self:setHover(h)
    local target = self.captured or h or self.ctx.root
    Events.emit("mousemove", target, { x = x, y = y, dx = dx, dy = dy, istouch = istouch })
    return h ~= nil
end

---@param x number
---@param y number
---@param button integer
---@param istouch? boolean
---@param presses? integer
---@return boolean consumed
function Input:mousepressed(x, y, button, istouch, presses)
    self:validate()
    self.mx, self.my = x, y
    local h = self:hitTest(x, y)
    self:setHover(h)
    self.pressed[button] = h
    self.ctx.focus.visible = false -- foco por mouse não exibe o indicador

    local target = self.captured or h or self.ctx.root
    local ev = Events.emit("mousedown", target, {
        x = x, y = y, button = button, istouch = istouch, presses = presses,
    })

    if not ev.defaultPrevented then
        -- Ação padrão: foca o ancestral focável mais próximo; senão limpa o foco.
        local f = h
        while f and not Focus.canFocus(f) do f = f.parent end
        if f then self.ctx.focus:set(f) else self.ctx.focus:clear() end
    end
    return h ~= nil
end

---@param x number
---@param y number
---@param button integer
---@param istouch? boolean
---@param presses? integer
---@return boolean consumed
function Input:mousereleased(x, y, button, istouch, presses)
    self:validate()
    self.mx, self.my = x, y
    local h = self:hitTest(x, y)
    self:setHover(h)
    local pressedOn = self.pressed[button]
    self.pressed[button] = nil

    local target = self.captured or h or self.ctx.root
    Events.emit("mouseup", target, {
        x = x, y = y, button = button, istouch = istouch, presses = presses,
    })

    -- Clique = soltar sobre o mesmo elemento em que foi pressionado.
    if h and pressedOn == h and not h._destroyed then
        Events.emit("click", h, { x = x, y = y, button = button, presses = presses })
    end
    return h ~= nil
end

---@param dx number
---@param dy number
---@return boolean consumed
function Input:wheelmoved(dx, dy)
    self:validate()
    local x, y = self.mx, self.my
    if not x and love and love.mouse then x, y = love.mouse.getPosition() end
    x, y = x or 0, y or 0
    local h = self:hitTest(x, y)
    local target = self.captured or h or self.ctx.root
    Events.emit("wheel", target, { x = x, y = y, dx = dx, dy = dy })
    return h ~= nil
end

---------------------------------------------------------------------------
-- Teclado (vai para o elemento focado; sem foco, para a raiz)
---------------------------------------------------------------------------

---@return GUI.Element
function Input:keyTarget()
    return self.ctx.focus.focused or self.ctx.root
end

--- Retorna true se algum handler consumiu o evento (stopPropagation/preventDefault).
---@param key love.KeyConstant
---@param scancode? love.Scancode
---@param isrepeat? boolean
---@return boolean consumed
function Input:keypressed(key, scancode, isrepeat)
    self:validate()
    self.ctx.focus.visible = true -- teclado em uso: mostra o indicador de foco
    local ev = Events.emit("keydown", self:keyTarget(), { key = key, scancode = scancode, isrepeat = isrepeat })
    if ev.stopped or ev.defaultPrevented then return true end
    -- Ação padrão: atalhos registrados e Tab/Shift+Tab (accessibility/keyboard.lua).
    return self.ctx.keyboard:handleDefault(ev)
end

---@param key love.KeyConstant
---@param scancode? love.Scancode
---@return boolean consumed
function Input:keyreleased(key, scancode)
    self:validate()
    local ev = Events.emit("keyup", self:keyTarget(), { key = key, scancode = scancode })
    return ev.stopped or ev.defaultPrevented or false
end

---@param text string
---@return boolean consumed
function Input:textinput(text)
    self:validate()
    local ev = Events.emit("textinput", self:keyTarget(), { text = text })
    return ev.stopped or ev.defaultPrevented or false
end

return Input
