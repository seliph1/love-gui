-- Tabs: abas com conteúdo independente. Cada aba tem um título e um elemento de conteúdo (filho
-- de Tabs, ocupando a área abaixo do cabeçalho); só o da aba selecionada fica visível, mas todos
-- mantêm o próprio estado (texto digitado, rolagem, ...).
--
--   local tabs = GUI.Tabs.new({ x = 10, y = 10, w = 300, h = 200 })
--   local general = tabs:addTab("Geral", GUI.Container.new({ transparent = true }))
--   tabs:addTab("Avançado")                -- sem conteúdo: cria um Container transparente
--   general:add(GUI.Label.new({ ... }))
--
-- Props: tabHeight (a 1ª aba adicionada fica selecionada), closable (botão × em todas as abas;
-- por aba: setTabClosable). Eventos: "change" com `ev.index`; "tabclose" com `ev.index`, disparado
-- ao clicar no × (ou com o botão do meio) — cancelável com preventDefault; se não for cancelado a
-- aba é removida e o conteúdo destruído.
-- API: addTab(title, content, index, icon) -> content, removeTab(i [, destroy]) -> content,
--      select(i), getSelected(), getContent(i), setTitle(i, title), setTabIcon(i, icon), setTabEnabled(i, enabled),
--      setTabClosable(i, closable|nil), closeTab(i) -> boolean.
--      scrollHeader(delta).
-- Teclado (focado): Esquerda/Direita/Home/End trocam de aba. Quando as abas não cabem na largura,
-- surgem setas nas pontas do cabeçalho; a roda do mouse sobre ele também rola, e a aba
-- selecionada é trazida para a vista.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Container = require(prefix .. ".container")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Icons = require(base .. ".render.icons")

---Propriedades de `GUI.Tabs.new`.
---@class GUI.TabsProps : GUI.ElementProps
---@field tabHeight? number
---@field closable? boolean  # mostra um botão × em cada aba (padrão false)

---Abas com conteúdo independente. Evento `"change"` (`ev.index`).
---@class GUI.Tabs : GUI.Widget
---@field new fun(props?: GUI.TabsProps): GUI.Tabs
---@field selected integer|nil
local Tabs = Widget:extend()
Tabs.styleName = "tabs"
Tabs.defaultW, Tabs.defaultH = 300, 200
local CLOSE_SIZE = 14 -- lado do botão ×, em px (estilo `closeSize`)
local ARROW_STEP = 80 -- px rolados por clique numa seta do cabeçalho

function Tabs:create(props)
    local el = Widget.create(self, props)
    el.focusable = true
    el.tabs = {} -- { title, content, enabled }
    el.selected = nil -- só addTab/select definem a aba atual
    el.headerScroll = 0 -- px; só usado quando as abas não cabem na largura
    return el
end

---@return number
function Tabs:getHeaderHeight()
    local h = self.tabHeight or self:getStyle("tabHeight")
    if h then return h end
    local _, fh = self:measureText("Mg")
    return fh + 2 * self:getStyle("padding", 6) - 2
end

---@param i integer
---@return GUI.Element|nil
function Tabs:getContent(i)
    local t = self.tabs[i]
    return t and t.content or nil
end

---@return integer|nil
function Tabs:getSelected() return self.selected end

---@param title string
---@param content? GUI.Element  # padrão: Container transparente
---@param index? integer
---@param icon? string  # ícone antes do título (render/icons.lua)
---@return GUI.Element content
function Tabs:addTab(title, content, index, icon)
    content = content or Container.new({ transparent = true })
    index = index or (#self.tabs + 1)
    table.insert(self.tabs, index, { title = tostring(title), content = content, enabled = true, icon = icon })
    self:add(content)
    content:setVisible(false)
    if self.selected and index <= self.selected then self.selected = self.selected + 1 end
    if not self.selected then self:select(index) end
    self:invalidateLayout()
    return content
end

---@param i integer
---@param destroy? boolean
---@return GUI.Element|nil content
function Tabs:removeTab(i, destroy)
    local t = self.tabs[i]
    if not t then return nil end
    table.remove(self.tabs, i)
    local content = t.content
    if destroy then content:destroy() else self:remove(content) end
    if self.selected == i then
        self.selected = nil
        local n = #self.tabs
        local j = i
        while j <= n and not self.tabs[j].enabled do j = j + 1 end -- próxima habilitada...
        if j > n then
            j = math.min(i, n)
            while j >= 1 and not self.tabs[j].enabled do j = j - 1 end -- ...ou a anterior
        end
        if j >= 1 then self:select(j) end
    elseif self.selected and i < self.selected then
        self.selected = self.selected - 1
    end
    self:invalidateLayout()
    return not destroy and content or nil
end

---@param i integer
---@param closable boolean|nil  # nil volta a seguir a prop `closable` do Tabs
function Tabs:setTabClosable(i, closable)
    if self.tabs[i] then
        self.tabs[i].closable = closable
        self:invalidateLayout()
    end
end

---Pede o fechamento da aba: emite "tabclose" (cancelável) e, se não cancelado, remove a aba
---destruindo o conteúdo.
---@param i integer
---@return boolean closed
function Tabs:closeTab(i)
    if not self.tabs[i] then return false end
    local ev = self:emit("tabclose", { index = i })
    if ev.defaultPrevented or not self.tabs[i] then return false end
    self:removeTab(i, true)
    return true
end

function Tabs:_isClosable(t)
    if t.closable ~= nil then return t.closable end
    return self.closable == true
end

---@param i integer
---@param icon string|nil  # ícone de render/icons.lua
function Tabs:setTabIcon(i, icon)
    if self.tabs[i] then
        self.tabs[i].icon = icon
        self:invalidateLayout()
    end
end

---@param i integer
---@param title string
function Tabs:setTitle(i, title)
    if self.tabs[i] then
        self.tabs[i].title = tostring(title)
        self:invalidateLayout()
    end
end

---@param i integer
---@param enabled boolean
function Tabs:setTabEnabled(i, enabled)
    local t = self.tabs[i]
    if not t then return end
    t.enabled = not not enabled
    if not t.enabled and self.selected == i then
        for j = i + 1, #self.tabs do
            if self.tabs[j].enabled then self:select(j) return end
        end
        for j = i - 1, 1, -1 do
            if self.tabs[j].enabled then self:select(j) return end
        end
    end
end

---@param i integer
function Tabs:select(i)
    local t = self.tabs[i]
    if not t or not t.enabled or i == self.selected then return false end
    local old = self.selected and self.tabs[self.selected]
    if old then old.content:setVisible(false) end
    self.selected = i
    self._revealPending = true
    t.content:setVisible(true)
    self:invalidateLayout()
    self:emit("change", { index = i })
    return true
end

-- Retângulos locais (x, w) de cada aba no cabeçalho, já deslocados pela rolagem. O segundo
-- retorno descreve a janela visível: `over` (as abas não cabem), `btn` (largura de cada botão de
-- seta), `viewW`, `max` (rolagem máxima) e `scroll` (rolagem atual, limitada a [0, max]).
function Tabs:_tabRects()
    -- Chamado várias vezes por quadro (desenho, hover, clique): reaproveita as tabelas e só
    -- remede o título quando ele, a fonte ou o padding mudam. As tabelas retornadas são
    -- reutilizadas na chamada seguinte; não guarde referências a elas.
    local pad = self:getStyle("padding", 6)
    local font = self:getFont()
    local rects = self._rects
    if not rects then
        rects = {}
        self._rects = rects
        self._m = {}
    end
    local n, total = #self.tabs, 0
    for i = 1, n do
        local t = self.tabs[i]
        local cw = self:_isClosable(t) and (self:getStyle("closeSize", CLOSE_SIZE) + self:getStyle("closeGap", 4)) or 0
        if t.tw == nil or t.twTitle ~= t.title or t.twFont ~= font or t.twPad ~= pad or t.twIcon ~= t.icon
            or t.twClose ~= cw then
            local tw = self:measureText(t.title)
            local is = Icons.size(t.icon)
            if is > 0 then tw = tw + is + (tw > 0 and self:getStyle("iconGap", 4) or 0) end
            t.tw = tw + 2 * pad + cw
            t.cw = cw
            t.twTitle, t.twFont, t.twPad, t.twIcon, t.twClose = t.title, font, pad, t.icon, cw
        end
        local rc = rects[i]
        if not rc then rc = {} rects[i] = rc end
        rc.x, rc.w = total, t.tw
        total = total + t.tw
    end
    for i = #rects, n + 1, -1 do rects[i] = nil end
    local over = total > self.w
    local btn = over and math.min(self:getHeaderHeight(), self.w / 4) or 0
    local viewW = self.w - 2 * btn
    local max = math.max(0, total - viewW)
    local scroll = math.max(0, math.min(self.headerScroll, max))
    self.headerScroll = scroll
    for i = 1, n do rects[i].x = rects[i].x + btn - scroll end
    local m = self._m
    m.over, m.btn, m.viewW, m.max, m.scroll = over, btn, viewW, max, scroll
    return rects, m
end

---Rola o cabeçalho (em px) até a aba `i` ficar inteira na janela visível.
---@param i integer
function Tabs:_reveal(i)
    local rects, m = self:_tabRects()
    local rc = rects[i]
    if not (rc and m.over) then return end
    if rc.x < m.btn then
        self.headerScroll = m.scroll - (m.btn - rc.x)
    elseif rc.x + rc.w > m.btn + m.viewW then
        self.headerScroll = m.scroll + (rc.x + rc.w - m.btn - m.viewW)
    end
end

---@param delta number  # px; negativo rola para a esquerda
function Tabs:scrollHeader(delta)
    local _, m = self:_tabRects()
    self.headerScroll = math.max(0, math.min(m.scroll + delta, m.max))
end

function Tabs:_tabAt(lx)
    local rects, m = self:_tabRects()
    if m.over and (lx < m.btn or lx >= m.btn + m.viewW) then return nil end
    for i, rc in ipairs(rects) do
        if lx >= rc.x and lx < rc.x + rc.w then return i end
    end
    return nil
end

-- Retângulo local (x, w) do botão × da aba `i`, ou nil se a aba não tem botão.
function Tabs:_closeRect(i)
    local rects = self:_tabRects()
    local rc, t = rects[i], self.tabs[i]
    if not (rc and t and t.cw and t.cw > 0) then return nil end
    local size = self:getStyle("closeSize", CLOSE_SIZE)
    return rc.x + rc.w - self:getStyle("padding", 6) / 2 - size, size
end

function Tabs:_closeAt(lx, ly, i)
    local cx, size = self:_closeRect(i)
    if not cx then return false end
    local hh = self:getHeaderHeight()
    local cy = (hh - size) / 2 + 1
    return lx >= cx and lx < cx + size and ly >= cy and ly < cy + size
end

function Tabs:layoutSelf()
    if self._revealPending and self.selected then
        self._revealPending = false
        self:_reveal(self.selected)
    end
    self:_tabRects() -- limita a rolagem ao novo tamanho/títulos
    local hh = self:getHeaderHeight()
    local bw = self:getStyle("borderWidth", 0)
    local cw, ch = math.max(0, self.w - 2 * bw), math.max(0, self.h - hh - bw)
    for _, t in ipairs(self.tabs) do
        t.content:_setBounds(bw, hh, cw, ch)
    end
end

function Tabs:handleEvent(ev)
    local t = ev.type
    if t == "wheel" and ev.target == self then
        local _, m = self:_tabRects()
        if m.over and ev.ly and ev.ly < self:getHeaderHeight() then
            self:scrollHeader(-ev.dy * 40)
            ev:stopPropagation()
        end
        return
    end
    if t == "wheel" or ev.target ~= self then return end
    if t == "mousedown" and ev.button == 1 then
        if ev.ly < self:getHeaderHeight() then
            local _, m = self:_tabRects()
            if m.over and ev.lx < m.btn then
                self:scrollHeader(-ARROW_STEP)
            elseif m.over and ev.lx >= m.btn + m.viewW then
                self:scrollHeader(ARROW_STEP)
            else
                local i = self:_tabAt(ev.lx)
                if i and self:_closeAt(ev.lx, ev.ly, i) then
                    self:closeTab(i)
                elseif i then
                    self:select(i)
                end
            end
        end
    elseif t == "mousedown" and ev.button == 3 then
        local i = ev.ly < self:getHeaderHeight() and self:_tabAt(ev.lx)
        if i and self:_isClosable(self.tabs[i]) then self:closeTab(i) end
    elseif t == "keydown" then
        local key, n, sel = ev.key, #self.tabs, self.selected
        if not sel then return end
        local function go(from, dir)
            local i = from
            while i >= 1 and i <= n do
                if self.tabs[i].enabled then self:select(i) return end
                i = i + dir
            end
        end
        if key == "left" then go(sel - 1, -1)
        elseif key == "right" then go(sel + 1, 1)
        elseif key == "home" then go(1, 1)
        elseif key == "end" then go(n, -1)
        else return end
        ev:preventDefault()
    end
end

local function drawArrow(r, x, y, w, h, label, color, bg, border, bw, radius, font)
    r:rect(x, y, w, h, bg, radius)
    if bw > 0 then r:border(x, y, w, h, border, bw, radius) end
    r:printIn(label, x, y, w, h, "center", color, font)
end

local DISABLED_ICON = { 1, 1, 1, 0.45 }
local tabInfo = {} -- reaproveitada a cada aba desenhada (só vale durante o painter)

function Tabs:drawSelf(r, x, y)
    local hh = self:getHeaderHeight()
    local bw = self:getStyle("borderWidth", 1)
    local radius = self:getStyle("radius", 0)
    local border = self:getStyle("borderColor")
    local fg, disabledFg = self:getStyle("fg"), self:getStyle("rowDisabled")
    local tabBg, activeBg = self:getStyle("tabBg"), self:getStyle("activeBg") or self:getStyle("bg")
    local hoverBg = self:getStyle("tabHoverBg", tabBg)
    local font = Style.font(self, r)

    -- corpo (abaixo do cabeçalho)
    -- painters/skins opcionais: `body` (corpo) e `tab` (abas; a ativa avança 2 px sobre o corpo).
    -- O painter da aba recebe `info` = { active, hover, index, minX, maxX } (minX/maxX: limites do widget)
    local skinned = Style.skin(self, "tabSkin") ~= nil
    if not Style.paint(self, r, "bodyPaint", x, y + hh - bw, self.w, self.h - hh + bw)
        and not Style.drawSkin(self, r, "bodySkin", x, y + hh - bw, self.w, self.h - hh + bw) then
        r:rect(x, y + hh - bw, self.w, self.h - hh + bw, self:getStyle("bg"), radius)
        if bw > 0 then r:border(x, y + hh - bw, self.w, self.h - hh + bw, border, bw, radius) end
    end

    local hover, hoverClose
    local ctx = self:getContext()
    if ctx and ctx.input.hovered == self and self.gy and ctx.input.my - self.gy < hh then
        hover = self:_tabAt(ctx.input.mx - self.gx)
        hoverClose = hover and self:_closeAt(ctx.input.mx - self.gx, ctx.input.my - self.gy, hover)
    end
    local rects, m = self:_tabRects()
    local clipped = true
    if m.over then
        clipped = r:pushClip(x + m.btn, y, m.viewW, hh + 2)
    end
    for i, rc in ipairs(rects) do
        if clipped and rc.x < self.w and rc.x + rc.w > 0 then
            local active = i == self.selected
            local tx, ty = x + rc.x, y + (active and 0 or 2)
            local th = hh - (active and 0 or 2)
            local bg = active and activeBg or (i == hover and hoverBg or tabBg)
            local painted = false
            tabInfo.active, tabInfo.hover, tabInfo.index = active, i == hover, i
            tabInfo.minX, tabInfo.maxX = x, x + self.w
            if Style.paint(self, r, "tabPaint", tx, ty, rc.w, th, tabInfo) then
                painted = true
            elseif skinned then
                Style.drawSkin(self, r, "tabSkin", tx, ty, rc.w, th + (active and 2 or 0))
            else
                r:rect(tx, ty, rc.w, th, bg, radius)
                if bw > 0 then r:border(tx, ty, rc.w, th, border, bw, radius) end
                if active then r:rect(tx + bw, y + hh - bw, rc.w - 2 * bw, bw, activeBg) end -- une à aba ao corpo
            end
            if active and self:isFocused() and not painted then
                r:border(tx + 2, ty + 2, rc.w - 4, th - 4, self:getStyle("focusColor", border), 1)
            end
            local color = self.tabs[i].enabled and fg or disabledFg
            if r:pushClip(tx, ty, math.min(rc.w, self.w - rc.x), th) then
                r:iconText(self.tabs[i].icon, self.tabs[i].title, tx, ty, rc.w - (self.tabs[i].cw or 0), th, "center",
                    color, font, nil, self:getStyle("iconGap", 4), not self.tabs[i].enabled and DISABLED_ICON or nil)
            end
            r:popClip()
            local cx, csize = self:_closeRect(i)
            if cx and csize then
                local cy = y + (hh - csize) / 2 + 1
                if i == hoverClose and self.tabs[i].enabled then
                    r:rect(x + cx, cy, csize, csize, self:getStyle("closeHoverBg", { 1, 1, 1, 0.18 }), 2)
                end
                r:printIn("×", x + cx, cy, csize, csize, "center", color, font)
            end
        end
    end
    if m.over then
        r:popClip()
        -- setas nas pontas; a do lado sem mais abas fica esmaecida
        drawArrow(r, x, y + 2, m.btn, hh - 2, "<", m.scroll > 0 and fg or disabledFg, tabBg, border, bw, radius, font)
        drawArrow(r, x + self.w - m.btn, y + 2, m.btn, hh - 2, ">", m.scroll < m.max and fg or disabledFg, tabBg, border, bw, radius, font)
    end
end

return Tabs
