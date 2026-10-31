-- Window: janela com barra de título e área de conteúdo, gerenciada por um WindowManager.
-- Props: title, x, y, w, h, minW, minH, maxW, maxH, resizable, closable, minimizable,
-- maximizable (os quatro últimos padrão true; maximizar exige resizable).
--   * `win.titlebar`, `win.content` (Container) e as alças são filhos internos; `win:add(child)`
--     adiciona ao conteúdo, que é recortado pela janela e aceita setLayout.
--   * Clicar em qualquer ponto da janela a ativa e a traz para a frente (o evento mousedown
--     precisa chegar à janela: um handler que chame stopPropagation() impede a ativação).
--   * A janela ativa é só um conceito visual/de ordem: o foco de teclado (ctx.focus) e a
--     captura do mouse continuam independentes.
--   * Estado: "normal" | "maximized" | "minimized" (minimizada = só a barra de título; não há
--     barra de tarefas). setState/maximize/minimize/restore/toggleMaximize.
--   * Tamanho: minW (padrão 100), minH (barra + 20), maxW/maxH (sem limite) valem para
--     redimensionamento e para setSize no estado normal.
--   * Modal: prop `modal = true` em createWindow, ou win:setModal(true/false). Um véu (Backdrop)
--     bloqueia o mouse nas janelas de trás; só a modal pode ser ativada e ela recebe o foco.
--     Modais empilham (a última criada fica por cima). Fechar/destruir devolve o foco anterior.
--   * Eventos (não sobem): "activate", "deactivate", "close" (preventDefault cancela),
--     "statechange" (ev.state), "outsideclick" (clique no véu de uma janela modal).
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")
local Container = require(base .. ".widgets.container")
local Element = require(base .. ".core.element")
local Style = require(base .. ".render.style")
local Titlebar = require(prefix .. ".titlebar")
local Icons = require(base .. ".render.icons")
local Controls = require(prefix .. ".controls")

---Propriedades de `GUI.Window.new` / `ctx:createWindow`.
---@class GUI.WindowProps : GUI.ElementProps
---@field title? string
---@field icon? string               # ícone na barra de título (render/icons.lua)
---@field iconSize? number          # lado em px (padrão: o do atlas; a barra tem ~22 px)
---@field minW? number                # padrão 100
---@field minH? number
---@field maxW? number
---@field maxH? number
---@field resizable? boolean          # padrão true
---@field closable? boolean           # padrão true
---@field minimizable? boolean        # padrão true
---@field maximizable? boolean        # padrão true
---@field modal? boolean              # só em `createWindow`

---@alias GUI.WindowState "normal"|"maximized"|"minimized"

---Janela com barra de título e área de conteúdo. Eventos (não sobem): `"activate"`,
---`"deactivate"`, `"close"` (preventDefault cancela), `"statechange"` (`ev.state`), `"outsideclick"`.
---@class GUI.Window : GUI.Widget
---@field new fun(props?: GUI.WindowProps): GUI.Window
---@field title string
---@field icon string|nil
---@field iconSize number|nil
---@field state GUI.WindowState
---@field active boolean
---@field titlebar GUI.Widget
---@field content GUI.Container       # `win:add(child)` adiciona aqui
---@field minButton GUI.Button
---@field maxButton GUI.Button
---@field closeButton GUI.Button
local Window = Widget:extend()
Window.styleName = "window"
Window.defaultW, Window.defaultH = 300, 200

local MIN_VISIBLE = 40 -- largura mínima da barra de título que permanece na área do gerenciador

function Window:create(props)
    local el = Widget.create(self, props)
    el.title = el.title ~= nil and tostring(el.title) or ""
    el.clipChildren = true
    el.focusScope = true -- Tab/Shift+Tab circulam dentro da janela
    el.active = false
    el.state = "normal"
    for _, k in ipairs({ "resizable", "closable", "minimizable", "maximizable" }) do
        if el[k] == nil then el[k] = true end
    end

    el.titlebar = Titlebar.new({ window = el })
    el.content = Container.new({ transparent = true })
    Element.add(el, el.titlebar)
    Element.add(el, el.content)

    local function control(kind, action)
        local b = Controls.Button.new({ kind = kind })
        b:on("action", action)
        Element.add(el.titlebar, b)
        return b
    end
    el.minButton = control("minimize", function() el:toggleMinimize() end)
    el.maxButton = control("maximize", function() el:toggleMaximize() end)
    el.closeButton = control("close", function() el:close() end)

    el.grips = {}
    for _, edge in ipairs(Controls.EDGES) do
        local g = Controls.Grip.new({ window = el, edge = edge })
        Element.add(el, g)
        el.grips[edge] = g
    end

    el:_refresh()
    el:setSize(el.w, el.h)
    return el
end

---Adiciona ao conteúdo da janela.
---@generic T: GUI.Element
---@param child T
---@param index? integer
---@return T
function Window:add(child, index)
    return self.content:add(child, index)
end

---Define o engine de layout do conteúdo (a janela em si não usa engine).
---@overload fun(self: GUI.Window, engine: "flex", opts?: GUI.FlexOptions): self
---@overload fun(self: GUI.Window, engine: "grid", opts?: GUI.GridOptions): self
---@overload fun(self: GUI.Window, engine: "anchors"|"absolute", opts?: table): self
---@overload fun(self: GUI.Window, engine: GUI.Layout|nil): self
---@param engine GUI.Layout|"absolute"|"anchors"|"flex"|"grid"|nil
---@param opts? GUI.FlexOptions|GUI.GridOptions|table  # opções do engine quando `engine` é um nome
---@return self
function Window:setLayout(engine, opts)
    self.content:setLayout(engine, opts)
    return self
end

---@param icon string|nil
function Window:setIcon(icon)
    self.icon = icon
end

---@param title any
function Window:setTitle(title)
    self.title = tostring(title)
    self:invalidateLayout()
end

--- Barra flutuante (estilo `titlebar.floatOffset`, em px): só no estado normal, a barra vira um
--- banner centralizado que avança `floatOffset` px para fora do topo da janela e os botões ficam
--- soltos no canto superior direito. Retorna o avanço (0 = barra comum).
---@return number
function Window:getFloatOffset()
    if self.state ~= "normal" then return 0 end
    return self.titlebar:getStyle("floatOffset", 0) or 0
end

---@return GUI.WindowManager|nil
function Window:getManager()
    local p = self.parent
    return p and p.isWindowManager and p --[[@as GUI.WindowManager]] or nil
end

---@return boolean
function Window:isActive()
    return self.active
end

--- Torna esta janela a ativa e a traz para a frente.
function Window:activate()
    local m = self:getManager()
    if m then m:activate(self) end
end

---@return boolean
function Window:isModal()
    return self.modalEntry ~= nil
end

--- Liga/desliga o modo modal (exige estar num WindowManager).
---@param on boolean
---@return boolean
function Window:setModal(on)
    local m = self:getManager()
    if not m then return false end
    if on then return m:showModal(self) end
    return m:hideModal(self)
end

--- Fecha a janela (destruindo-a), a menos que um listener de "close" chame preventDefault().
---@return boolean closed
function Window:close()
    if self._destroyed then return false end
    local ev = self:emit("close")
    if ev.defaultPrevented then return false end
    self:destroy()
    return true
end

---------------------------------------------------------------------------
-- Tamanho, posição e estado
---------------------------------------------------------------------------

---@return number
function Window:getBarHeight()
    return self.titlebar:getStyle("height", 22)
end

--- Limites efetivos: minW, minH, maxW, maxH (os máximos podem ser nil).
---@return number minW
---@return number minH
---@return number? maxW
---@return number? maxH
function Window:getLimits()
    local minW = self.minW or 100
    local minH = self.minH or (self:getBarHeight() + 2 * self:getStyle("borderWidth", 0) + 20)
    return minW, minH, self.maxW, self.maxH
end

function Window:_clampSize(w, h)
    local minW, minH, maxW, maxH = self:getLimits()
    if maxW then w = math.min(w, math.max(maxW, minW)) end
    if maxH then h = math.min(h, math.max(maxH, minH)) end
    return math.max(w, minW), math.max(h, minH)
end

--- Como Element:setSize, mas respeita os limites no estado normal.
---@param w number
---@param h number
function Window:setSize(w, h)
    if self.state == "normal" then w, h = self:_clampSize(w, h) end
    Element.setSize(self, w, h)
end

---@return boolean
function Window:canMaximize()
    return self.maximizable and self.resizable
end

--- Posição global desejada do canto superior esquerdo; mantém parte da barra de título visível.
---@param gx number
---@param gy number
function Window:moveToGlobal(gx, gy)
    local p = self.parent
    if not p then return end
    local px, py = p:getGlobalPosition()
    local x, y = gx - px, gy - py
    if p.w > 0 and p.h > 0 then
        local minVisible = math.min(MIN_VISIBLE, self.w)
        x = math.max(minVisible - self.w, math.min(x, p.w - minVisible))
        y = math.max(self:getFloatOffset(), math.min(y, p.h - self.titlebar.h))
    end
    self:setPosition(x, y)
end

--- Muda o estado. Maximizar ocupa toda a área do gerenciador; minimizar recolhe a janela à barra
--- de título; "normal" restaura o retângulo anterior (de uma minimizada, só o tamanho).
---@param state GUI.WindowState
function Window:setState(state)
    if state == self.state then return end
    if state == "maximized" and not (self:canMaximize() and self.parent) then return end
    if state == "minimized" and not self.minimizable then return end
    if state == "minimized" and self.state == "maximized" then self:setState("normal") end

    local prev = self.state
    if prev == "normal" then
        self._normal = { x = self.x, y = self.y, w = self.w, h = self.h }
    end
    self.state = state
    if state == "normal" then
        local n = self._normal
        if prev ~= "minimized" then self:setPosition(n.x, n.y) end
        Element.setSize(self, n.w, n.h)
    elseif state == "maximized" then
        self:setPosition(0, 0)
        Element.setSize(self, self.parent.w, self.parent.h)
    else
        local bw = self:getStyle("borderWidth", 0)
        Element.setSize(self, self.w, self:getBarHeight() + 2 * bw)
    end
    self:_refresh()
    self:emit("statechange", { state = state })
end

function Window:maximize() self:setState("maximized") end

function Window:minimize() self:setState("minimized") end

function Window:restore() self:setState("normal") end

function Window:toggleMaximize()
    self:setState(self.state == "maximized" and "normal" or "maximized")
end

function Window:toggleMinimize()
    self:setState(self.state == "minimized" and "normal" or "minimized")
end

-- Chamado pelo gerenciador quando a área muda de tamanho.
function Window:_fitToManager()
    local p = self.parent
    if self.state == "maximized" and p then Element.setSize(self, p.w, p.h) end
end

-- Visibilidade de botões, alças e conteúdo conforme estado e permissões.
function Window:_refresh()
    local normal = self.state == "normal"
    for _, g in pairs(self.grips) do g:setVisible(self.resizable and normal) end
    self.content:setVisible(self.state ~= "minimized")
    self.closeButton:setVisible(self.closable)
    self.minButton:setVisible(self.minimizable)
    self.maxButton:setVisible(self:canMaximize())
    self.maxButton.kind = self.state == "maximized" and "restore" or "maximize"
end

---------------------------------------------------------------------------
-- Redimensionamento (chamado pelas alças; coordenadas globais do mouse)
---------------------------------------------------------------------------

function Window:_beginResize(px, py)
    self:activate()
    self._rs = { px = px, py = py, x = self.x, y = self.y, w = self.w, h = self.h }
end

function Window:_resize(edge, px, py)
    local rs = self._rs
    if not rs then return end
    local minW, minH, maxW, maxH = self:getLimits()
    local function clamp(v, lo, hi)
        if hi then v = math.min(v, math.max(hi, lo)) end
        return math.max(v, lo)
    end
    local dx, dy = px - rs.px, py - rs.py
    local x, y, w, h = rs.x, rs.y, rs.w, rs.h

    if edge:find("e") then
        w = clamp(rs.w + dx, minW, maxW)
    elseif edge:find("w") then
        w = clamp(rs.w - dx, minW, maxW)
        x = rs.x + rs.w - w -- a borda direita fica parada
    end
    if edge:find("s") then
        h = clamp(rs.h + dy, minH, maxH)
    elseif edge:find("n") then
        local p = self.parent
        local top = rs.y + dy
        if p and p.h > 0 then top = math.max(0, top) end -- a barra não sai pelo topo
        h = clamp(rs.y + rs.h - top, minH, maxH)
        y = rs.y + rs.h - h
    end
    self:setPosition(x, y)
    Element.setSize(self, w, h)
end

---------------------------------------------------------------------------
-- Layout e desenho
---------------------------------------------------------------------------

function Window:layoutSelf()
    local bw = self:getStyle("borderWidth", 0)
    local th = self:getBarHeight()
    local w, h = self.w, self.h
    local iw = math.max(0, w - 2 * bw)
    local float = self:getFloatOffset()
    -- clipping: com banner flutuante a janela deixa os filhos saírem do topo (o conteúdo recorta a si mesmo)
    self.clipChildren = float == 0
    -- com banner, a barra fica acima das alças para que elas não cubram o título (ordem sem invalidar)
    local ch, tb = self.children, self.titlebar
    if float > 0 and ch[#ch] ~= tb then
        table.remove(ch, self:indexOf(tb))
        ch[#ch + 1] = tb
    elseif float == 0 and ch[#ch] == tb then
        table.remove(ch)
        table.insert(ch, 1, tb)
    end
    local bx = iw - 2 -- botões da barra, da direita para a esquerda: fechar, maximizar, minimizar
    local gap = 2
    local bs = math.max(0, th - 2 * gap)
    if float > 0 then
        local pad = self.titlebar:getStyle("padding", 6)
        local tw = self.titlebar:measureText(self.title)
        local is = Icons.size(self.icon)
        if is > 0 then tw = tw + (self.iconSize or is) + (tw > 0 and 4 or 0) end
        local minW = self.titlebar:getStyle("floatMinWidth", 0)
        local bw2 = math.min(iw, math.max(minW, tw + 2 * pad))
        local tx, ty = math.floor((w - bw2) / 2), -float
        self.titlebar:_setBounds(tx, ty, bw2, th)
        self.content:_setBounds(bw, bw + math.max(0, th - float), iw, math.max(0, h - 2 * bw - math.max(0, th - float)))
        -- botões em coordenadas da janela (y = -float), convertidos para a barra
        local wx = w - bw - 2
        for _, b in ipairs({ self.closeButton, self.maxButton, self.minButton }) do
            if b.visible then
                wx = wx - bs
                b:_setBounds(wx - tx, gap, bs, bs)
                wx = wx - gap
            end
        end
    else
        self.titlebar:_setBounds(bw, bw, iw, th)
        self.content:_setBounds(bw, bw + th, iw, math.max(0, h - 2 * bw - th))
        -- `titlebar.buttonWidth` (opcional): botões mais largos que altos (16x14 no Windows)
        local bww = self.titlebar:getStyle("buttonWidth", bs)
        for _, b in ipairs({ self.closeButton, self.maxButton, self.minButton }) do
            if b.visible then
                bx = bx - bww
                b:_setBounds(bx, gap, bww, bs)
                bx = bx - gap
            end
        end
    end

    -- alças: bordas de `grip` px e cantos de 2 × grip, sobre o conteúdo
    local g = math.max(1, self:getStyle("resizeGrip", 5))
    local c = 2 * g
    local mw, mh = math.max(0, w - 2 * c), math.max(0, h - 2 * c)
    local gr = self.grips
    gr.nw:_setBounds(0, 0, c, c)
    gr.ne:_setBounds(w - c, 0, c, c)
    gr.sw:_setBounds(0, h - c, c, c)
    gr.se:_setBounds(w - c, h - c, c, c)
    gr.n:_setBounds(c, 0, mw, g)
    gr.s:_setBounds(c, h - g, mw, g)
    gr.w:_setBounds(0, c, g, mh)
    gr.e:_setBounds(w - g, c, g, mh)
end

function Window:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
end

function Window:handleEvent(ev)
    if ev.type == "mousedown" then self:activate() end
end

function Window:onDestroy()
    local m = self:getManager()
    if m then m:_windowGone(self) end
end

return Window
