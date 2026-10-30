-- MenuBar: barra horizontal de menus suspensos (Arquivo, Editar, ...).
--
--   local bar = GUI.MenuBar.new({ menus = {
--       { text = "Arquivo", items = { { text = "Novo", shortcut = "Ctrl+N", action = ... }, ... } },
--       { text = "Exibir", items = function() return { ... } end },  -- calculado a cada abertura
--   } })
--   bar:setLayoutProps({ height = "auto" })  -- ou adicione num Flex em coluna
--
-- Clicar num título abre o menu logo abaixo dele (clicar de novo fecha). Com um menu aberto,
-- passar o mouse sobre outro título troca de menu, e Esquerda/Direita (sem submenu aberto)
-- fazem o mesmo. O menu aberto é um `Menu` comum: captura mouse/teclado e devolve o foco ao fechar.
-- Mnemônicos: `mnemonic = "a"` no menu e `bar:openByMnemonic(key)` (ligue a um atalho `alt+a`).
-- Props: menus ({ text, items (lista ou função), enabled, mnemonic }). Eventos (não sobem):
-- "open" (`ev.index`) e "close". API: setMenus, open(i), close(), isOpen().
-- Estilo (`menubar`): bg, fg, selection, selectionText, padding (horizontal de cada título),
-- borderWidth, borderColor (linha inferior), rowDisabled.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Menu = require(prefix .. ".menu")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---@class GUI.MenuBarEntry
---@field text string
---@field items GUI.MenuItem[]|fun(): GUI.MenuItem[]
---@field enabled? boolean
---@field mnemonic? string

---Propriedades de `GUI.MenuBar.new`.
---@class GUI.MenuBarProps : GUI.ElementProps
---@field menus? GUI.MenuBarEntry[]

---Barra de menus. Eventos `"open"` (`ev.index`) e `"close"`.
---@class GUI.MenuBar : GUI.Widget
---@field new fun(props?: GUI.MenuBarProps): GUI.MenuBar
---@field menus GUI.MenuBarEntry[]
---@field openIndex integer|nil
---@field hoverIndex integer|nil
local MenuBar = Widget:extend()
MenuBar.styleName = "menubar"

function MenuBar:create(props)
    local el = Widget.create(self, props)
    el.menus = el.menus or {}
    el.focusable = false
    el._xs, el._ws = {}, {}
    return el
end

---@param menus GUI.MenuBarEntry[]
function MenuBar:setMenus(menus)
    self:close()
    self.menus = menus
    self:invalidateLayout()
end

function MenuBar:_pad() return self:getStyle("padding", 10) end

---@return number w
---@return number h
function MenuBar:measureSelf()
    local pad = self:_pad()
    local w = 0
    for _, m in ipairs(self.menus) do w = w + (self:measureText(m.text)) + 2 * pad end
    local _, th = self:measureText("Mg")
    return w, th + 8
end

-- Posição x local e largura de cada título (recalcula só quando fonte ou textos mudam).
function MenuBar:_fit()
    local pad = self:_pad()
    local x = 0
    for i, m in ipairs(self.menus) do
        local w = self:measureText(m.text) + 2 * pad
        self._xs[i], self._ws[i] = x, w
        x = x + w
    end
    for i = #self.menus + 1, #self._xs do self._xs[i], self._ws[i] = nil, nil end
end

-- Índice do título sob a posição local `lx`, ou nil.
function MenuBar:_titleAt(lx, ly)
    if ly < 0 or ly >= self.h then return nil end
    self:_fit()
    for i = 1, #self.menus do
        if lx >= self._xs[i] and lx < self._xs[i] + self._ws[i] then
            return self.menus[i].enabled ~= false and i or nil
        end
    end
    return nil
end

---@return boolean
function MenuBar:isOpen() return self.openIndex ~= nil end

function MenuBar:close()
    local m = self._menu
    if m then
        self._menu = nil
        m:close() -- o listener "close" limpa openIndex e emite "close"
    end
end

---Abre o menu `i` logo abaixo do seu título (fecha o aberto antes).
---@param i integer
function MenuBar:open(i)
    local entry = self.menus[i]
    if not entry or entry.enabled == false then return end
    if self.openIndex == i then return end
    self:close() -- antes de abrir: o foco anterior é restaurado e capturado de novo pelo novo menu
    self:_fit()
    local items = entry.items
    if type(items) == "function" then items = items() end
    local gx, gy = self:getGlobalPosition()
    local menu = Menu.new({
        items = items,
        outsideMove = function(_, x, y)
            local lx, ly = self:toLocal(x, y)
            local j = self:_titleAt(lx, ly)
            if j and j ~= self.openIndex then self:open(j) end
        end,
        sideNav = function(_, dir)
            local n, j = #self.menus, self.openIndex
            for _ = 1, n do
                j = (j - 1 + dir) % n + 1
                if self.menus[j].enabled ~= false then self:open(j) return end
            end
        end,
    })
    menu:on("close", function()
        if self._menu == menu then self._menu = nil end
        if self._menu == nil and self.openIndex == i then
            self.openIndex = nil
            self:emit("close")
        end
    end)
    self._menu = menu
    self.openIndex = i
    menu:popup(self, gx + self._xs[i], gy + self.h)
    self:emit("open", { index = i })
end

function MenuBar:handleEvent(ev)
    local t = ev.type
    if t == "mousemove" then
        self.hoverIndex = self:_titleAt(ev.lx, ev.ly)
    elseif t == "mouseleave" then
        self.hoverIndex = nil
    elseif t == "mousedown" and ev.button == 1 then
        local i = self:_titleAt(ev.lx, ev.ly)
        if i then
            self:open(i)
            ev:preventDefault() -- o menu aberto já tem o foco; não deixa a ação padrão limpá-lo
        end
    end
end

-- Alt+mnemônico (chamado pelos atalhos do aplicativo, se desejado) ou direto pelo teclado.
---@param key string
---@return boolean handled
function MenuBar:openByMnemonic(key)
    for i, m in ipairs(self.menus) do
        if m.mnemonic and m.mnemonic:lower() == key:lower() and m.enabled ~= false then
            self:open(i)
            return true
        end
    end
    return false
end

function MenuBar:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local bw = self:getStyle("borderWidth", 0)
    if bw > 0 then r:rect(x, y + self.h - bw, self.w, bw, self:getStyle("borderColor")) end
    self:_fit()
    local fg = self:getStyle("fg")
    local disabledFg = self:getStyle("rowDisabled", fg)
    local selBg, selFg = self:getStyle("selection"), self:getStyle("selectionText", fg)
    local font = Style.font(self, r)
    for i, m in ipairs(self.menus) do
        local tx, tw = x + self._xs[i], self._ws[i]
        local active = self.openIndex == i or (self.hoverIndex == i and m.enabled ~= false)
        local color = m.enabled == false and disabledFg or fg
        if active then
            r:rect(tx, y, tw, self.h - bw, selBg)
            color = selFg
        end
        r:printIn(m.text, tx, y, tw, self.h - bw, "center", color, font)
    end
end

function MenuBar:onDestroy()
    if self._menu then self:close() end
end

return MenuBar
