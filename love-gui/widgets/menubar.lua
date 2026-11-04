-- MenuBar: horizontal bar of dropdown menus (File, Edit, ...).
--
--   local bar = GUI.MenuBar.new({ menus = {
--       { text = "File", items = { { text = "New", shortcut = "Ctrl+N", action = ... }, ... } },
--       { text = "View", items = function() return { ... } end },  -- computed on every open
--   } })
--   bar:setLayoutProps({ height = "auto" })  -- or add it to a column Flex
--
-- Clicking a title opens the menu right below it (clicking again closes). With a menu open,
-- hovering another title switches menus, and Left/Right (with no submenu open)
-- do the same. The open menu is a regular `Menu`: it captures mouse/keyboard and returns focus on close.
-- Mnemonics: `mnemonic = "a"` on the menu and `bar:openByMnemonic(key)` (bind it to a shortcut `alt+a`).
-- Props: menus ({ text, items (list or function), enabled, mnemonic }). Events (do not bubble):
-- "open" (`ev.index`) and "close". API: setMenus, open(i), close(), isOpen().
-- Style (`menubar`): bg, fg, selection, selectionText, padding (horizontal, per title),
-- borderWidth, borderColor (bottom line), rowDisabled.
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

---Properties of `GUI.MenuBar.new`.
---@class GUI.MenuBarProps : GUI.ElementProps
---@field menus? GUI.MenuBarEntry[]

---Menu bar. `"open"` (`ev.index`) and `"close"` events.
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

-- Local x position and width of each title (recomputed only when font or texts change).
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

-- Index of the title under the local position `lx`, or nil.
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
        m:close() -- the "close" listener clears openIndex and emits "close"
    end
end

---Opens menu `i` right below its title (closing the open one first).
---@param i integer
function MenuBar:open(i)
    local entry = self.menus[i]
    if not entry or entry.enabled == false then return end
    if self.openIndex == i then return end
    self:close() -- before opening: the previous focus is restored and captured again by the new menu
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
            ev:preventDefault() -- the open menu already has focus; do not let the default action clear it
        end
    end
end

-- Alt+mnemonic (called by the application's shortcuts, if desired) or straight from the keyboard.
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
