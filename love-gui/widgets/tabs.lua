-- Tabs: abas com conteúdo independente. Cada aba tem um título e um elemento de conteúdo (filho
-- de Tabs, ocupando a área abaixo do cabeçalho); só o da aba selecionada fica visível, mas todos
-- mantêm o próprio estado (texto digitado, rolagem, ...).
--
--   local tabs = GUI.Tabs.new({ x = 10, y = 10, w = 300, h = 200 })
--   local general = tabs:addTab("Geral", GUI.Container.new({ transparent = true }))
--   tabs:addTab("Avançado")                -- sem conteúdo: cria um Container transparente
--   general:add(GUI.Label.new({ ... }))
--
-- Props: tabHeight (a 1ª aba adicionada fica selecionada). Evento "change" com `ev.index`.
-- API: addTab(title, content, index) -> content, removeTab(i [, destroy]) -> content,
--      select(i), getSelected(), getContent(i), setTitle(i, title), setTabEnabled(i, enabled).
-- Teclado (focado): Esquerda/Direita/Home/End trocam de aba. Abas que não cabem na largura são
-- cortadas (sem botões de rolagem do cabeçalho).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Container = require(prefix .. ".container")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de `GUI.Tabs.new`.
---@class GUI.TabsProps : GUI.ElementProps
---@field tabHeight? number

---Abas com conteúdo independente. Evento `"change"` (`ev.index`).
---@class GUI.Tabs : GUI.Widget
---@field new fun(props?: GUI.TabsProps): GUI.Tabs
---@field selected integer|nil
local Tabs = Widget:extend()
Tabs.styleName = "tabs"
Tabs.defaultW, Tabs.defaultH = 300, 200

function Tabs:create(props)
    local el = Widget.create(self, props)
    el.focusable = true
    el.tabs = {} -- { title, content, enabled }
    el.selected = nil -- só addTab/select definem a aba atual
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
---@return GUI.Element content
function Tabs:addTab(title, content, index)
    content = content or Container.new({ transparent = true })
    index = index or (#self.tabs + 1)
    table.insert(self.tabs, index, { title = tostring(title), content = content, enabled = true })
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
    t.content:setVisible(true)
    self:invalidateLayout()
    self:emit("change", { index = i })
    return true
end

-- Retângulos locais (x, w) de cada aba no cabeçalho.
function Tabs:_tabRects()
    local pad = self:getStyle("padding", 6)
    local rects, x = {}, 0
    for i, t in ipairs(self.tabs) do
        local w = self:measureText(t.title) + 2 * pad
        rects[i] = { x = x, w = w }
        x = x + w
    end
    return rects
end

function Tabs:_tabAt(lx)
    for i, rc in ipairs(self:_tabRects()) do
        if lx >= rc.x and lx < rc.x + rc.w then return i end
    end
    return nil
end

function Tabs:layoutSelf()
    local hh = self:getHeaderHeight()
    local bw = self:getStyle("borderWidth", 0)
    local cw, ch = math.max(0, self.w - 2 * bw), math.max(0, self.h - hh - bw)
    for _, t in ipairs(self.tabs) do
        t.content:_setBounds(bw, hh, cw, ch)
    end
end

function Tabs:handleEvent(ev)
    local t = ev.type
    if ev.target ~= self then return end
    if t == "mousedown" and ev.button == 1 then
        if ev.ly < self:getHeaderHeight() then
            local i = self:_tabAt(ev.lx)
            if i then self:select(i) end
        end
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
    -- skins opcionais: `bodySkin` (corpo) e `tabSkin` (abas; a ativa avança 2 px sobre o corpo)
    local skinned = Style.skin(self, "tabSkin") ~= nil
    if not Style.drawSkin(self, r, "bodySkin", x, y + hh - bw, self.w, self.h - hh + bw) then
        r:rect(x, y + hh - bw, self.w, self.h - hh + bw, self:getStyle("bg"), radius)
        if bw > 0 then r:border(x, y + hh - bw, self.w, self.h - hh + bw, border, bw, radius) end
    end

    local hover
    local ctx = self:getContext()
    if ctx and ctx.input.hovered == self and self.gy and ctx.input.my - self.gy < hh then
        hover = self:_tabAt(ctx.input.mx - self.gx)
    end
    for i, rc in ipairs(self:_tabRects()) do
        if rc.x < self.w then
            local active = i == self.selected
            local tx, ty = x + rc.x, y + (active and 0 or 2)
            local th = hh - (active and 0 or 2)
            local bg = active and activeBg or (i == hover and hoverBg or tabBg)
            if skinned then
                Style.drawSkin(self, r, "tabSkin", tx, ty, rc.w, th + (active and 2 or 0))
            else
                r:rect(tx, ty, rc.w, th, bg, radius)
                if bw > 0 then r:border(tx, ty, rc.w, th, border, bw, radius) end
                if active then r:rect(tx + bw, y + hh - bw, rc.w - 2 * bw, bw, activeBg) end -- une à aba ao corpo
            end
            if active and self:isFocused() then
                r:border(tx + 2, ty + 2, rc.w - 4, th - 4, self:getStyle("focusColor", border), 1)
            end
            local color = self.tabs[i].enabled and fg or disabledFg
            if r:pushClip(tx, ty, math.min(rc.w, self.w - rc.x), th) then
                r:printIn(self.tabs[i].title, tx, ty, rc.w, th, "center", color, font)
            end
            r:popClip()
        end
    end
end

return Tabs
