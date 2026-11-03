-- Menu: dropdown / context menu with submenus, separators, shortcuts (text) and checked items.
--
--   local m = GUI.Menu.new({ items = {
--       { text = "Open", shortcut = "Ctrl+O", action = function(item) ... end },
--       { separator = true },
--       { text = "Mode", items = { { text = "Light", checked = true }, { text = "Dark" } } },
--       { text = "Quit", enabled = false },
--       { text = "Open", icon = "folder" },  -- `icon`: name in render/icons.lua (replaces the `checked` marker)
--   } })
--   m:popup(gui, x, y)                       -- opens at the global position (x, y)
--   GUI.Menu.show(gui, items, x, y [, props]) -- shortcut: creates and opens (context menu)
--
-- While open, the menu captures the mouse and the keyboard: clicking outside (or Esc) closes it without passing the
-- click through; on closing, focus and capture are returned. Choosing an item calls `item.action(item)`
-- and fires "select" on the menu (`ev.item`, `ev.index`); "close" fires on closing. Keyboard:
-- Up/Down/Home/End navigate, Right opens the submenu, Left goes back, Enter/Space choose,
-- Esc closes. Props: items, minWidth, maxHeight (default: screen height; scrolls with the wheel/keyboard),
-- itemHeight, outsideMove(menu, x, y) and sideNav(menu, dir) (hooks used by the MenuBar). Items with `enabled = false` and separators cannot be chosen. Submenus are children
-- of the parent menu.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Glyphs = require(base .. ".render.glyphs")
local Icons = require(base .. ".render.icons")

local DISABLED_ICON = { 1, 1, 1, 0.45 }

---Properties of `GUI.Menu.new`.
---@class GUI.MenuProps : GUI.ElementProps
---@field items? GUI.MenuItem[]
---@field minWidth? number
---@field maxHeight? number            # default: screen height
---@field itemHeight? number
---@field outsideMove? fun(menu: GUI.Menu, x: number, y: number)  # mouse moved outside the menu (used by the MenuBar)
---@field sideNav? fun(menu: GUI.Menu, dir: integer)              # Left/Right without a submenu (MenuBar)

---Dropdown / context menu with submenus. `"select"` (`ev.item`, `ev.index`) and `"close"` events.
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

-- Computes the dimensions from the items (requires being in a tree: uses the style's font).
function Menu:_fit()
    local pad = self:getStyle("padding", 6)
    local check = self:getStyle("checkColumn", 18)
    for _, item in ipairs(self.items) do -- items with an icon widen the marker column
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

--- Opens the menu at global (x, y), keeping it inside the screen (flips upward if there is not enough room).
--- `gui` is the GUI context (or any element already in a tree).
---Opens the menu at the global position (x, y).
---@param gui GUI.Context|GUI.Element  # context or any element of the tree
---@param x number
---@param y number
function Menu:popup(gui, x, y)
    local ctx = gui.root and gui or gui:getContext()
    assert(ctx, "Menu:popup: a GUI context is required")
    if self.isOpen then self:close() end
    local root = ctx.root
    root:add(self) -- last: drawn and tested above everything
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

--- Creates and opens a context menu. Optional `props` (minWidth, maxHeight, ...).
---Creates and opens a menu (shortcut for context menus).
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
    if gx + sx + sub.w > root.w then sx = -sub.w + SUBMENU_OVERLAP end -- no room on the right
    local sy = bw + self._rowY[i] - self.scroll
    if gy + sy + sub.h > root.h then sy = math.max(-gy, root.h - gy - sub.h) end
    sub:setPosition(sx, sy)
    return sub
end

---------------------------------------------------------------------------
-- Input (everything is handled by the root menu, which has focus and capture)
---------------------------------------------------------------------------

-- Deepest menu open under the global point (x, y) and the item index, or nil.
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

-- Highlights item `i` of this menu. With `open` (mouse), opens the item's submenu; always closes
-- a submenu open on another item.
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
        if i < 1 then i = n elseif i > n then i = 1 end -- wraps around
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

-- Chooses item `i` of `menu`: opens the submenu, or closes everything and runs the action.
function Menu:_choose(menu, i)
    local item = menu.items[i]
    if not (item and selectable(item)) then return end
    if item.items then menu:_setHighlight(i, true); return end
    self:close()
    if item.action then item.action(item) end
    self:emit("select", { item = item, index = i })
end

--- Action for keyboard / gamepad: triggers the currently highlighted menu item.
function Menu:activate()
    local cur = self:_deepest()
    if cur and cur.highlight then
        self:_choose(cur, cur.highlight)
        return true
    end
    return false
end

function Menu:handleEvent(ev)
    if self.parentMenu or not self.isOpen then return end -- only the open root handles events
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
            -- click outside: closes and swallows the click (no "click" on what was underneath)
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
-- Drawing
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
                        Glyphs.draw(r, "check", x + bw + pad, ry, check - pad, rh, color)
                    end
                    r:printIn(item.text or "", x + bw + pad + check, ry, iw - check - 2 * pad, rh,
                        "left", color, font)
                    if item.items then
                        local gw = Glyphs.size("right")
                        Glyphs.draw(r, "right", x + bw + iw - pad - gw, ry, gw, rh, color)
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
