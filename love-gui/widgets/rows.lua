-- RowView: base de widgets de linhas roláveis e virtualizadas (List, Tree, Table).
--
-- Todas as linhas têm a mesma altura (`rowHeight`, ou estilo `rowHeight`, ou altura da fonte + 4),
-- então só as linhas visíveis são desenhadas/consultadas: custo por quadro proporcional ao que
-- cabe na tela, não ao total. A rolagem usa uma Scrollbar vertical filha (some se tudo cabe).
-- Rolagem horizontal: se `getContentFullWidth()` (hook; nil por padrão) excede a largura visível,
-- aparece uma Scrollbar horizontal (`hscrollbar`, `scrollX`). `hscroll = false` a desativa.
--
-- Seleção por *chave* (`rowKey(i)`), para sobreviver a reordenação/expansão: por padrão a chave é o
-- índice; Tree e Table usam o próprio nó/linha. Props: `multiple` (seleção múltipla: Ctrl alterna,
-- Shift seleciona intervalo, Ctrl+A tudo).
-- Eventos: "change" (seleção mudou; `ev.index`, `ev.indices`) e "activate" (duplo clique ou Enter;
-- `ev.index`).
--
-- Hooks das subclasses: rowCount(), drawRow(r, i, x, y, w, h, fg), e opcionalmente rowKey(i),
-- rowIndex(key), rowEnabled(i), headerHeight(), drawHeader(r, x, y, w, h), onHeaderClick(lx, ev),
-- onRowMouseDown(i, ev) (retorne true para tratar o clique sem selecionar), onKey(ev, i).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Scrollbar = require(prefix .. ".scrollbar")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de List/Tree/Table.
---@class GUI.RowViewProps : GUI.ElementProps
---@field multiple? boolean            # seleção múltipla (Ctrl alterna, Shift intervalo)
---@field rowHeight? number
---@field hscroll? boolean             # false = sem rolagem horizontal

---Base de widgets de linhas roláveis e virtualizadas. Eventos `"change"` (`ev.index`,
---`ev.indices`) e `"activate"` (`ev.index`).
---@class GUI.RowView : GUI.Widget
---@field new fun(props?: GUI.RowViewProps): GUI.RowView
---@field multiple boolean
---@field rowHeight number|nil
---@field scroll number                # deslocamento vertical (px)
---@field scrollX number               # deslocamento horizontal (px)
---@field scrollbar GUI.Scrollbar
---@field hscrollbar GUI.Scrollbar
---@field onHeaderClick? fun(self: GUI.RowView, lx: number, ev: GUI.Event)
---@field onRowMouseDown? fun(self: GUI.RowView, i: integer, ev: GUI.Event): boolean?
---@field onKey? fun(self: GUI.RowView, ev: GUI.Event, i: integer|nil): boolean?
local RowView = Widget:extend()
RowView.styleName = "list"

--- Teclas modificadoras; substituível em testes.
---@param ... string  # nomes de teclas do LÖVE
---@return boolean
function RowView.isDown(...)
    return love and love.keyboard and love.keyboard.isDown(...) or false
end

local function ctrlDown() return RowView.isDown("lctrl", "rctrl") end
local function shiftDown() return RowView.isDown("lshift", "rshift") end

function RowView:create(props)
    local el = Widget.create(self, props)
    el.focusable = true
    el.clipChildren = true
    el.scroll = 0
    el.sel = {}      -- chave -> true
    el.anchor = nil  -- chave de origem da seleção por intervalo
    el.cursor = nil  -- chave da linha atual (a "principal")
    el.multiple = el.multiple and true or false
    local sb = Scrollbar.new({ vertical = true })
    sb.visible = false
    el.scrollbar = sb
    el:add(sb)
    sb:on("change", function(ev) el.scroll = ev.value end)
    el.scrollX = 0
    local hb = Scrollbar.new({ vertical = false })
    hb.visible = false
    el.hscrollbar = hb
    el:add(hb)
    hb:on("change", function(ev) el.scrollX = ev.value end)
    return el
end

---------------------------------------------------------------------------
-- Hooks padrão
---------------------------------------------------------------------------

---Hook: número de linhas.
---@return integer
function RowView:rowCount() return 0 end
---Hook: chave estável da linha `i` (padrão: o índice).
---@param i integer
---@return any
function RowView:rowKey(i) return i end
---Hook: índice atual da linha com a chave `key`, ou nil.
---@param key any
---@return integer|nil
function RowView:rowIndex(key)
    if type(key) == "number" and key >= 1 and key <= self:rowCount() then return key end
    return nil
end
---Hook: a linha `i` pode ser selecionada?
---@param i integer
---@return boolean
function RowView:rowEnabled(i) return true end
---Hook: altura do cabeçalho (0 = sem).
---@return number
function RowView:headerHeight() return 0 end
--- Largura total do conteúdo em px (para rolagem horizontal), ou nil se sempre cabe.
---@return number|nil
function RowView:getContentFullWidth() return nil end
---Hook: desenha a linha `i`.
---@param r GUI.Renderer
---@param i integer
---@param x number
---@param y number
---@param w number
---@param h number
---@param fg GUI.Color
function RowView:drawRow(r, i, x, y, w, h, fg) end

---------------------------------------------------------------------------
-- Geometria e rolagem
---------------------------------------------------------------------------

---@return number
function RowView:getRowHeight()
    local rh = self.rowHeight or self:getStyle("rowHeight")
    if rh then return rh end
    local font = self:getFont()
    return (font and font:getHeight() or 14) + 4
end

--- Altura da área de linhas (sem o cabeçalho).
---@return number
function RowView:getViewHeight()
    local hb = self.hscrollbar
    return math.max(0, self.h - self:headerHeight() - (hb.visible and hb.h or 0))
end

--- Largura disponível para as linhas (desconta a barra de rolagem, se visível).
---@return number
function RowView:getContentWidth()
    local sb = self.scrollbar
    return self.w - (sb.visible and sb.w or 0)
end

---@return number
function RowView:getContentHeight()
    return self:rowCount() * self:getRowHeight()
end

-- Ajusta as Scrollbars ao conteúdo atual e sincroniza `scroll`/`scrollX`. Decide quais barras
-- aparecem (uma toma espaço da outra; só crescem, converge em até 3 passos).
function RowView:_syncScroll()
    local sb, hb = self.scrollbar, self.hscrollbar
    local size = self:getStyle("scrollbarSize", 14)
    local bw = Style.inset(self)
    local hh = self:headerHeight()
    local contentH = self:getContentHeight()
    local fullW = self.hscroll ~= false and self:getContentFullWidth() or 0
    local showV, showH = false, false
    local viewW, viewH = self.w, math.max(0, self.h - hh)
    for _ = 1, 3 do
        viewW = self.w - (showV and size or 0)
        viewH = math.max(0, self.h - hh - (showH and size or 0))
        local v = contentH > viewH and viewH > 0
        local h = fullW > viewW and viewW > 0
        if (not v or showV) and (not h or showH) then break end
        showV, showH = showV or v, showH or h
    end
    sb.visible, hb.visible = showV, showH
    sb.step = self:getRowHeight() * 3
    -- as barras ficam dentro da moldura (não cobrem a borda do pai)
    local top = math.max(hh, bw)
    local bottom = self.h - bw - (showH and size or 0)
    sb:_setBounds(self.w - size - bw, top, size, math.max(0, bottom - top))
    sb:setRange(contentH, viewH)
    sb:setValue(self.scroll, true)
    self.scroll = sb.value
    hb.step = 40
    hb:_setBounds(bw, self.h - size - bw, math.max(0, self.w - bw - (showV and size or 0) - bw), size)
    hb:setRange(fullW, viewW)
    hb:setValue(self.scrollX, true)
    self.scrollX = hb.value
end

function RowView:layoutSelf()
    self:_syncScroll()
end

--- Deve ser chamado quando as linhas mudam (as subclasses já o fazem em seus setters).
--- Descarta da seleção o que não existe mais.
function RowView:refresh()
    self:invalidateLayout()
    self:_syncScroll()
    local changed = false
    for key in pairs(self.sel) do
        if not self:rowIndex(key) then self.sel[key] = nil; changed = true end
    end
    if self.cursor and not self:rowIndex(self.cursor) then self.cursor = nil end
    if self.anchor and not self:rowIndex(self.anchor) then self.anchor = nil end
    if changed then self:_emitChange() end
end

---@param v number
function RowView:setScroll(v)
    self:_syncScroll()
    self.scrollbar:setValue(v, true)
    self.scroll = self.scrollbar.value
end

---@param v number
function RowView:setScrollX(v)
    self:_syncScroll()
    self.hscrollbar:setValue(v, true)
    self.scrollX = self.hscrollbar.value
end

---Rola o mínimo para deixar a linha `i` visível.
---@param i integer
function RowView:ensureVisible(i)
    self:_syncScroll()
    local rh, viewH = self:getRowHeight(), self:getViewHeight()
    local top = (i - 1) * rh
    if top < self.scroll then
        self:setScroll(top)
    elseif top + rh > self.scroll + viewH then
        self:setScroll(top + rh - viewH)
    end
end

--- Índice da linha na posição local `ly` (relativa ao topo do widget), ou nil.
---@param ly number
---@return integer|nil
function RowView:rowAt(ly)
    local hh = self:headerHeight()
    if ly < hh then return nil end
    local i = math.floor((ly - hh + self.scroll) / self:getRowHeight()) + 1
    if i >= 1 and i <= self:rowCount() then return i end
    return nil
end

---------------------------------------------------------------------------
-- Seleção
---------------------------------------------------------------------------

---@param i integer
---@return boolean
function RowView:isSelected(i)
    return self.sel[self:rowKey(i)] == true
end

--- Índice da linha atual (cursor), ou nil.
---@return integer|nil
function RowView:getSelectedIndex()
    local c = self.cursor
    return c ~= nil and self.sel[c] and self:rowIndex(c) or nil
end

--- Índices selecionados em ordem crescente.
---@return integer[]
function RowView:getSelectedIndices()
    local list = {}
    for key in pairs(self.sel) do
        local i = self:rowIndex(key)
        if i then list[#list + 1] = i end
    end
    table.sort(list)
    return list
end

function RowView:_emitChange()
    self:emit("change", { index = self:getSelectedIndex(), indices = self:getSelectedIndices() })
end

local function sameSet(a, b)
    for k in pairs(a) do if not b[k] then return false end end
    for k in pairs(b) do if not a[k] then return false end end
    return true
end

--- Seleciona a linha `i`. mode: nil/"set" (só ela), "toggle" (alterna, só `multiple`),
--- "range" (da âncora até ela, só `multiple`). Ignora linhas inválidas ou desativadas.
---@param i integer
---@param mode? "set"|"toggle"|"range"
---@return boolean
function RowView:select(i, mode)
    if not i or i < 1 or i > self:rowCount() or not self:rowEnabled(i) then return false end
    local key = self:rowKey(i)
    local old = self.sel
    local new
    if not self.multiple then mode = nil end
    if mode == "toggle" then
        new = {}
        for k in pairs(old) do new[k] = true end
        if new[key] then new[key] = nil else new[key] = true end
        self.anchor = key
    elseif mode == "range" and self.anchor and self:rowIndex(self.anchor) then
        local a, b = self:rowIndex(self.anchor), i
        if a > b then a, b = b, a end
        new = {}
        for j = a, b do
            if self:rowEnabled(j) then new[self:rowKey(j)] = true end
        end
    else
        new = { [key] = true }
        self.anchor = key
    end
    self.cursor = key
    self.sel = new
    if not sameSet(old, new) then self:_emitChange() end
    return true
end

function RowView:clearSelection()
    if next(self.sel) == nil then return end
    self.sel, self.cursor, self.anchor = {}, nil, nil
    self:_emitChange()
end

function RowView:selectAll()
    if not self.multiple then return end
    local new = {}
    for i = 1, self:rowCount() do
        if self:rowEnabled(i) then new[self:rowKey(i)] = true end
    end
    if not sameSet(self.sel, new) then
        self.sel = new
        self:_emitChange()
    end
end

---@param i integer|nil
function RowView:activate(i)
    if i and self:rowEnabled(i) then self:emit("activate", { index = i }) end
end

---------------------------------------------------------------------------
-- Entrada
---------------------------------------------------------------------------

function RowView:_clickSelect(i, ev)
    local mode
    if ctrlDown() then mode = "toggle" elseif shiftDown() then mode = "range" end
    self:select(i, mode)
end

-- Primeira linha habilitada a partir de `from` andando em `dir` (±1), ou nil.
function RowView:_firstEnabled(from, dir)
    local n = self:rowCount()
    local i = from
    while i >= 1 and i <= n do
        if self:rowEnabled(i) then return i end
        i = i + dir
    end
    return nil
end

-- Move a seleção por `delta` linhas (ou para o índice absoluto se `absolute`).
function RowView:_navigate(delta, absolute)
    local n = self:rowCount()
    if n == 0 then return end
    local cur = self:getSelectedIndex()
    local target
    if absolute then target = delta
    elseif cur then target = cur + delta
    else target = delta > 0 and 1 or n end
    target = math.min(math.max(target, 1), n)
    local dir = (absolute and (delta == 1 and 1 or -1)) or (delta >= 0 and 1 or -1)
    local i = self:_firstEnabled(target, dir) or self:_firstEnabled(target, -dir)
    if i then
        self:select(i, shiftDown() and "range" or nil)
        self:ensureVisible(i)
    end
end

function RowView:handleEvent(ev)
    local t = ev.type
    if t == "wheel" then
        local dx, dy = ev.dx or 0, ev.dy or 0
        if dx == 0 and shiftDown() then dx, dy = -dy, 0 end
        local sb, hb = self.scrollbar, self.hscrollbar
        if dy ~= 0 and sb.visible then
            sb:setValue(sb.value - dy * sb.step, true)
            self.scroll = sb.value
            ev:stopPropagation()
        elseif dx ~= 0 and hb.visible then
            hb:setValue(hb.value + dx * hb.step, true)
            self.scrollX = hb.value
            ev:stopPropagation()
        end
    elseif ev.target ~= self then
        return -- eventos dos filhos (a Scrollbar cuida dos seus)
    elseif t == "mousedown" and ev.button == 1 then
        if ev.ly < self:headerHeight() then
            if self.onHeaderClick then self:onHeaderClick(ev.lx + self.scrollX, ev) end
            return
        end
        local i = self:rowAt(ev.ly)
        if not i then return end
        if self.onRowMouseDown and self:onRowMouseDown(i, ev) then return end
        self:_clickSelect(i, ev)
        if (ev.presses or 1) == 2 then self:activate(i) end
    elseif t == "keydown" then
        local key = ev.key
        local page = math.max(1, math.floor(self:getViewHeight() / self:getRowHeight()) - 1)
        local handled = true
        if self.onKey and self:onKey(ev, self:getSelectedIndex()) then
            -- tratado pela subclasse
        elseif key == "up" then self:_navigate(-1)
        elseif key == "down" then self:_navigate(1)
        elseif key == "pageup" then self:_navigate(-page)
        elseif key == "pagedown" then self:_navigate(page)
        elseif key == "home" then self:_navigate(1, true)
        elseif key == "end" then self:_navigate(self:rowCount(), true)
        elseif (key == "left" or key == "right") and self.hscrollbar.visible then
            self:setScrollX(self.scrollX + (key == "left" and -1 or 1) * self.hscrollbar.step)
        elseif key == "return" or key == "kpenter" then self:activate(self:getSelectedIndex())
        elseif key == "space" and self.multiple then
            local i = self:getSelectedIndex()
            if i then self:select(i, "toggle") end
        elseif key == "a" and self.multiple and ctrlDown() then self:selectAll()
        else handled = false end
        if handled then ev:preventDefault() end
    end
end

---------------------------------------------------------------------------
-- Desenho
---------------------------------------------------------------------------

-- Linha sob o cursor do mouse (só se o mouse está sobre este widget), ou nil.
function RowView:_hoverRow()
    local ctx = self:getContext()
    if not (ctx and ctx.input.hovered == self and self.gy) then return nil end
    return self:rowAt(ctx.input.my - self.gy)
end

function RowView:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local hh = self:headerHeight()
    local cw = self:getContentWidth()
    local ox = x - self.scrollX
    local rowW = math.max(cw, self:getContentFullWidth() or 0)
    local bw = Style.inset(self)
    if hh > 0 then
        -- recortado pela moldura (não cobre a borda) e estendido até a borda direita, por cima
        -- da área da barra de rolagem vertical, que começa abaixo dele
        local extra = self.w - cw
        if r:pushClip(x + bw, y + bw, self.w - 2 * bw, hh - bw) then
            self:drawHeader(r, ox, y, rowW + extra, hh)
        end
        r:popClip()
    end

    local rh, n = self:getRowHeight(), self:rowCount()
    local viewH = self:getViewHeight()
    local vy = y + hh
    if r:pushClip(x + bw, vy, cw - 2 * bw, viewH - bw) then
        local first = math.floor(self.scroll / rh) + 1
        local last = math.min(n, math.ceil((self.scroll + viewH) / rh))
        local hover = self:_hoverRow()
        local fg = self:getStyle("fg")
        local selBg, selFg = self:getStyle("selection"), self:getStyle("selectionText", fg)
        local hoverBg = self:getStyle("rowHover")
        local disabledFg = self:getStyle("rowDisabled", fg)
        for i = first, last do
            local ry = vy + (i - 1) * rh - self.scroll
            local color = fg
            if not self:rowEnabled(i) then
                color = disabledFg
            elseif self:isSelected(i) then
                r:rect(ox, ry, rowW, rh, selBg)
                color = selFg
            elseif i == hover and hoverBg then
                r:rect(ox, ry, rowW, rh, hoverBg)
            end
            self:drawRow(r, i, ox, ry, rowW, rh, color)
        end
    end
    r:popClip()
end

return RowView
