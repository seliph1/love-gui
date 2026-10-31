-- Menu: menu suspenso / de contexto com submenus, separadores, atalhos (texto) e itens marcados.
--
--   local m = GUI.Menu.new({ items = {
--       { text = "Abrir", shortcut = "Ctrl+O", action = function(item) ... end },
--       { separator = true },
--       { text = "Modo", items = { { text = "Claro", checked = true }, { text = "Escuro" } } },
--       { text = "Sair", enabled = false },
--       { text = "Abrir", icon = "folder" },  -- `icon`: nome em render/icons.lua (substitui o marcador `checked`)
--   } })
--   m:popup(gui, x, y)                       -- abre na posição global (x, y)
--   GUI.Menu.show(gui, items, x, y [, props]) -- atalho: cria e abre (menu de contexto)
--
-- Enquanto aberto, o menu captura o mouse e o teclado: clicar fora (ou Esc) fecha sem repassar o
-- clique; ao fechar, o foco e a captura são devolvidos. Escolher um item chama `item.action(item)`
-- e dispara "select" no menu (`ev.item`, `ev.index`); "close" dispara ao fechar. Teclado:
-- Cima/Baixo/Home/End navegam, Direita abre o submenu, Esquerda volta, Enter/Espaço escolhem,
-- Esc fecha. Props: items, minWidth, maxHeight (padrão: altura da tela; rola com a roda/teclado),
-- itemHeight, outsideMove(menu, x, y) e sideNav(menu, dir) (ganchos usados pela MenuBar). Itens com `enabled = false` e separadores não são escolhidos. Os submenus são filhos
-- do menu pai.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Icons = require(base .. ".render.icons")

local DISABLED_ICON = { 1, 1, 1, 0.45 }

---Propriedades de `GUI.Menu.new`.
---@class GUI.MenuProps : GUI.ElementProps
---@field items? GUI.MenuItem[]
---@field minWidth? number
---@field maxHeight? number            # padrão: altura da tela
---@field itemHeight? number
---@field outsideMove? fun(menu: GUI.Menu, x: number, y: number)  # mouse moveu fora do menu (usado pela MenuBar)
---@field sideNav? fun(menu: GUI.Menu, dir: integer)              # Esquerda/Direita sem submenu (MenuBar)

---Menu suspenso / de contexto com submenus. Eventos `"select"` (`ev.item`, `ev.index`) e `"close"`.
---@class GUI.Menu : GUI.Widget
---@field new fun(props?: GUI.MenuProps): GUI.Menu
---@field items GUI.MenuItem[]
---@field isOpen boolean
local Menu = Widget:extend()
Menu.styleName = "menu"

local SUBMENU_OVERLAP = 2
local SEPARATOR_HEIGHT = 7

function Menu:create(props)
    local el = Widget.create(self, props)
    el.items = el.items or {}
    el.focusable = true
    el.visible = false
    el.highlight = nil
    el.scroll = 0
    el.submenu = nil
    el.isOpen = false
    el._rowY, el._rowH = {}, {}
    el._contentH = 0
    return el
end

local function selectable(item)
    return not item.separator and item.enabled ~= false
end

---------------------------------------------------------------------------
-- Medidas
---------------------------------------------------------------------------

function Menu:_innerHeight()
    return self.h - 2 * self:getStyle("borderWidth", 0)
end

-- Calcula as dimensões a partir dos itens (exige estar numa árvore: usa a fonte do estilo).
function Menu:_fit()
    local pad = self:getStyle("padding", 6)
    local check = self:getStyle("checkColumn", 18)
    for _, item in ipairs(self.items) do -- itens com ícone alargam a coluna do marcador
        local is = item.icon and Icons.size(item.icon) or 0
        if is > 0 then check = math.max(check, (item.iconSize or is) + 4) end
    end
    self._col = check
    local bw = self:getStyle("borderWidth", 0)
    local _, fh = self:measureText("Mg")
    local ih = self.itemHeight or self:getStyle("itemHeight") or (fh + 6)
    local w, y = math.max(0, (self.minWidth or 0) - 2 * bw), 0
    for i, item in ipairs(self.items) do
        local rh = item.separator and SEPARATOR_HEIGHT or ih
        self._rowY[i], self._rowH[i] = y, rh
        y = y + rh
        if not item.separator then
            local tw = self:measureText(item.text or "")
            local extra = 0
            if item.shortcut then extra = 24 + self:measureText(item.shortcut) end
            if item.items then extra = math.max(extra, 16) end
            w = math.max(w, tw + extra + check + 2 * pad)
        end
    end
    self._contentH = y
    local ctx = self:getContext()
    local maxH = self.maxHeight or (ctx and ctx.root.h - 8) or y + 2 * bw
    self:setSize(w + 2 * bw, math.max(0, math.min(y + 2 * bw, maxH)))
    self.scroll = math.min(self.scroll, math.max(0, y - self:_innerHeight()))
end

function Menu:_itemAt(ly)
    local v = ly - self:getStyle("borderWidth", 0) + self.scroll
    if v < 0 then return nil end
    for i = 1, #self.items do
        local y = self._rowY[i]
        if v >= y and v < y + self._rowH[i] then return i end
    end
    return nil
end

function Menu:_ensureVisible(i)
    local top, bottom = self._rowY[i], self._rowY[i] + self._rowH[i]
    local inner = self:_innerHeight()
    if top < self.scroll then self.scroll = top
    elseif bottom > self.scroll + inner then self.scroll = bottom - inner end
end

---------------------------------------------------------------------------
-- Abrir / fechar
---------------------------------------------------------------------------

--- Abre o menu em (x, y) globais, mantendo-o dentro da tela (vira para cima se faltar espaço).
--- `gui` é o contexto da GUI (ou qualquer elemento já numa árvore).
---Abre o menu na posição global (x, y).
---@param gui GUI.Context|GUI.Element  # contexto ou qualquer elemento da árvore
---@param x number
---@param y number
function Menu:popup(gui, x, y)
    local ctx = gui.root and gui or gui:getContext()
    assert(ctx, "Menu:popup: contexto da GUI necessário")
    if self.isOpen then self:close() end
    local root = ctx.root
    root:add(self) -- por último: desenhado e testado acima de tudo
    self:_fit()
    if x + self.w > root.w then x = math.max(0, root.w - self.w) end
    if y + self.h > root.h then
        y = (y - self.h >= 0) and (y - self.h) or math.max(0, root.h - self.h)
    end
    self:setPosition(x, y)
    self.visible = true
    self.isOpen = true
    self.highlight = nil
    self._prevFocus = ctx.focus.focused
    self:focus()
    self:captureMouse()
    return self
end

--- Cria e abre um menu de contexto. `props` opcional (minWidth, maxHeight, ...).
---Cria e abre um menu (atalho para menus de contexto).
---@param gui GUI.Context|GUI.Element
---@param items GUI.MenuItem[]
---@param x number
---@param y number
---@param props? GUI.MenuProps
---@return GUI.Menu
function Menu.show(gui, items, x, y, props)
    local p = { items = items }
    for k, v in pairs(props or {}) do p[k] = v end
    return Menu.new(p):popup(gui, x, y)
end

function Menu:_closeSub()
    local sub = self.submenu
    if sub then
        sub:_closeSub()
        self:remove(sub)
        self.submenu = nil
    end
end

function Menu:close()
    if not self.isOpen then return end
    self.isOpen = false
    self:_closeSub()
    local ctx = self:getContext()
    self:releaseMouse()
    if ctx then
        local prev = self._prevFocus
        self._prevFocus = nil
        if ctx.focus.focused == self then
            if not (prev and not prev._destroyed and ctx.focus:set(prev)) then ctx.focus:clear() end
        end
    end
    self.visible = false
    self:removeFromParent()
    self:emit("close")
end

function Menu:_openSub(i)
    local item = self.items[i]
    local sub = self.submenu
    if sub and sub.ownerIndex == i then return sub end
    self:_closeSub()
    if not (item and item.items and selectable(item)) then return nil end
    sub = Menu.new({ items = item.items, parentMenu = self, ownerIndex = i,
        maxHeight = self.maxHeight, itemHeight = self.itemHeight })
    sub.visible = true
    sub.isOpen = true
    self:add(sub)
    self.submenu = sub
    sub:_fit()
    local bw = self:getStyle("borderWidth", 0)
    local gx, gy = self:getGlobalPosition()
    local root = self:getContext().root
    local sx = self.w - SUBMENU_OVERLAP
    if gx + sx + sub.w > root.w then sx = -sub.w + SUBMENU_OVERLAP end -- sem espaço à direita
    local sy = bw + self._rowY[i] - self.scroll
    if gy + sy + sub.h > root.h then sy = math.max(-gy, root.h - gy - sub.h) end
    sub:setPosition(sx, sy)
    return sub
end

---------------------------------------------------------------------------
-- Entrada (tudo é tratado pelo menu raiz, que tem foco e captura)
---------------------------------------------------------------------------

-- Menu mais profundo aberto sob o ponto global (x, y) e o índice do item, ou nil.
function Menu:_pick(x, y)
    local chain, m = {}, self
    while m do chain[#chain + 1] = m; m = m.submenu end
    for k = #chain, 1, -1 do
        local menu = chain[k]
        if menu:containsGlobalPoint(x, y) then
            local _, ly = menu:toLocal(x, y)
            return menu, menu:_itemAt(ly)
        end
    end
    return nil
end

function Menu:_deepest()
    local m = self
    while m.submenu do m = m.submenu end
    return m
end

-- Destaca o item `i` deste menu. Com `open` (mouse), abre o submenu do item; sempre fecha
-- um submenu aberto de outro item.
function Menu:_setHighlight(i, open)
    ---@type GUI.MenuItem|nil
    local item = i and self.items[i] or nil
    if item and not selectable(item) then item = nil; i = nil end
    self.highlight = i
    if item and item.items and open then self:_openSub(i) else
        local sub = self.submenu
        if sub and sub.ownerIndex ~= i then self:_closeSub() end
    end
end

function Menu:_move(dir)
    local n = #self.items
    local i = self.highlight or (dir > 0 and 0 or n + 1)
    for _ = 1, n do
        i = i + dir
        if i < 1 then i = n elseif i > n then i = 1 end -- dá a volta
        if selectable(self.items[i]) then
            self:_setHighlight(i)
            self:_ensureVisible(i)
            return
        end
    end
end

function Menu:_edge(first)
    local n = #self.items
    for k = 1, n do
        local i = first and k or (n + 1 - k)
        if selectable(self.items[i]) then
            self:_setHighlight(i)
            self:_ensureVisible(i)
            return
        end
    end
end

-- Escolhe o item `i` de `menu`: abre o submenu, ou fecha tudo e executa a ação.
function Menu:_choose(menu, i)
    local item = menu.items[i]
    if not (item and selectable(item)) then return end
    if item.items then menu:_setHighlight(i, true); return end
    self:close()
    if item.action then item.action(item) end
    self:emit("select", { item = item, index = i })
end

function Menu:handleEvent(ev)
    if self.parentMenu or not self.isOpen then return end -- só o raiz aberto trata eventos
    local t = ev.type
    if t == "mousemove" then
        local m, i = self:_pick(ev.x, ev.y)
        if m and m.highlight ~= i then m:_setHighlight(i, true) end
        if not m and self.outsideMove then self.outsideMove(self, ev.x, ev.y) end
    elseif t == "mousedown" then
        local m, i = self:_pick(ev.x, ev.y)
        self._pressedInside = m ~= nil
        if m then
            m:_setHighlight(i, true)
        else
            -- clique fora: fecha e engole o clique (sem "click" no que estava embaixo)
            local ctx = self:getContext()
            if ctx then ctx.input.pressed[ev.button] = nil end
            self:close()
        end
        ev:preventDefault()
        ev:stopPropagation()
    elseif t == "mouseup" then
        local m, i = self:_pick(ev.x, ev.y)
        if self._pressedInside and m and i and ev.button == 1 then self:_choose(m, i) end
        self._pressedInside = false
    elseif t == "wheel" then
        local m = self:_pick(ev.x, ev.y) or self
        local max = math.max(0, m._contentH - m:_innerHeight())
        if max > 0 then
            m.scroll = math.min(math.max(m.scroll - ev.dy * 3 * (m._rowH[1] or 20), 0), max)
        end
        ev:stopPropagation()
    elseif t == "keydown" then
        local key, cur = ev.key, self:_deepest()
        if key == "down" then cur:_move(1)
        elseif key == "up" then cur:_move(-1)
        elseif key == "home" then cur:_edge(true)
        elseif key == "end" then cur:_edge(false)
        elseif key == "right" then
            local i = cur.highlight
            if i and cur.items[i].items then
                local sub = cur:_openSub(i)
                if sub then sub:_edge(true) end
            elseif self.sideNav then
                self.sideNav(self, 1)
            end
        elseif key == "left" then
            if cur.parentMenu then cur.parentMenu:_closeSub()
            elseif self.sideNav then self.sideNav(self, -1) end
        elseif key == "return" or key == "kpenter" or key == "space" then
            if cur.highlight then self:_choose(cur, cur.highlight) end
        elseif key == "escape" then
            if cur.parentMenu then cur.parentMenu:_closeSub() else self:close() end
        end
        ev:preventDefault()
        ev:stopPropagation()
    end
end

---------------------------------------------------------------------------
-- Desenho
---------------------------------------------------------------------------

function Menu:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local bw = self:getStyle("borderWidth", 0)
    local pad = self:getStyle("padding", 6)
    local check = self._col or self:getStyle("checkColumn", 18)
    local fg = self:getStyle("fg")
    local disabledFg = self:getStyle("rowDisabled", fg)
    local selBg, selFg = self:getStyle("selection"), self:getStyle("selectionText", fg)
    local sepColor = self:getStyle("borderColor")
    local font = Style.font(self, r)
    local iw = self.w - 2 * bw
    local top = y + bw - self.scroll
    if r:pushClip(x + bw, y + bw, iw, self:_innerHeight()) then
        for i, item in ipairs(self.items) do
            local ry, rh = top + self._rowY[i], self._rowH[i]
            if ry + rh > y and ry < y + self.h then
                if item.separator then
                    r:rect(x + bw + pad, ry + math.floor(rh / 2), iw - 2 * pad, 1, sepColor)
                else
                    local color = fg
                    if item.enabled == false then
                        color = disabledFg
                    elseif i == self.highlight then
                        r:rect(x + bw, ry, iw, rh, selBg)
                        color = selFg
                    end
                    local is = item.icon and Icons.size(item.icon) or 0
                    if is > 0 then
                        is = item.iconSize or is
                        r:icon(item.icon, x + bw + pad + (check - is) / 2, ry + (rh - is) / 2, is,
                            item.enabled == false and DISABLED_ICON or nil)
                    elseif item.checked then
                        local s = math.floor(rh / 3)
                        r:rect(x + bw + pad + (check - pad - s) / 2, ry + (rh - s) / 2, s, s, color)
                    end
                    r:printIn(item.text or "", x + bw + pad + check, ry, iw - check - 2 * pad, rh,
                        "left", color, font)
                    if item.items then
                        r:printIn(">", x + bw, ry, iw - pad, rh, "right", color, font)
                    elseif item.shortcut then
                        r:printIn(item.shortcut, x + bw, ry, iw - pad, rh, "right", color, font)
                    end
                end
            end
        end
    end
    r:popClip()
end

return Menu
