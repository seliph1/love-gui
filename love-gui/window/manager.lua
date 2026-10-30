-- WindowManager: dono da ordem visual das janelas (o último filho é a janela da frente) e
-- da janela ativa. É transparente ao mouse (hittable = false) e acompanha o tamanho do pai.
-- Criado sob demanda por `ctx:getWindowManager()` e colocado acima dos filhos da raiz
-- existentes; elementos adicionados à raiz depois (ex.: tooltips) ficam acima das janelas.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")
local Window = require(prefix .. ".window")

local Manager = Widget:extend()
Manager.isWindowManager = true

function Manager:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    return el
end

function Manager:updateSelf()
    local p = self.parent
    if p and (self.w ~= p.w or self.h ~= p.h) then
        self:setSize(p.w, p.h)
        for _, win in ipairs(self.children) do
            if win._fitToManager then win:_fitToManager() end
        end
    end
end

-- Cria uma janela (props de Window), adiciona-a no topo e a ativa.
function Manager:createWindow(props)
    local win = Window.new(props)
    self:add(win)
    self:activate(win)
    return win
end

-- Janela ativa, ou nil.
function Manager:getActive()
    local a = self.active
    if a and (a._destroyed or a.parent ~= self) then
        self.active = nil
        return nil
    end
    return a
end

function Manager:_setActive(win)
    local old = self:getActive()
    if old == win then return end
    self.active = win
    if old then
        old.active = false
        old.titlebar.checked = false
        old:emit("deactivate")
    end
    if win then
        win.active = true
        win.titlebar.checked = true
        win:emit("activate")
    end
end

-- Ativa `win` e a traz para a frente.
function Manager:activate(win)
    if win.parent ~= self or win._destroyed or not win.visible then return false end
    win:bringToFront()
    self:_setActive(win)
    return true
end

-- Janela visível mais à frente, excluindo `except`.
function Manager:getTopWindow(except)
    local ch = self.children
    for i = #ch, 1, -1 do
        if ch[i] ~= except and ch[i].visible then return ch[i] end
    end
    return nil
end

-- Chamado por Window:onDestroy: passa a ativação para a janela mais à frente que restar.
function Manager:_windowGone(win)
    if self.active == win then
        self.active = nil
        win.active = false
        local nxt = self:getTopWindow(win)
        if nxt then self:_setActive(nxt) end
    end
end

return Manager
