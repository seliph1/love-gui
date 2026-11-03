-- Dropdown: selection field that opens a Menu with the options.
-- Props: options (strings or `{ text = "...", value = ..., enabled = false, icon = "name" }`), selected (index),
--        placeholder (text with no selection), maxHeight (menu height; scrolls if exceeded).
-- "change" event with `ev.index`, `ev.item`, `ev.value` when the choice changes.
-- Keyboard (focused): Enter/Space/Alt+Down open; Up/Down change the option without opening.
-- API: setOptions, setSelected(i, silent), getSelected(), getSelectedItem(), getValue(), open(), close().
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Menu = require(prefix .. ".menu")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Glyphs = require(base .. ".render.glyphs")
local Icons = require(base .. ".render.icons")

---Properties of `GUI.Dropdown.new`.
---@class GUI.DropdownProps : GUI.ElementProps
---@field options? (string|{ text?: string, value?: any, enabled?: boolean, icon?: string })[]
---@field selected? integer
---@field placeholder? string
---@field maxHeight? number

---Selection field that opens a Menu. `"change"` event (`ev.index`, `ev.item`, `ev.value`).
---@class GUI.Dropdown : GUI.Widget
---@field new fun(props?: GUI.DropdownProps): GUI.Dropdown
---@field options (string|table)[]
---@field selected integer|nil
---@field placeholder string
local Dropdown = Widget:extend()
Dropdown.styleName = "dropdown"

function Dropdown:create(props)
    local el = Widget.create(self, props)
    el.options = el.options or {}
    el.focusable = true
    el.placeholder = el.placeholder or ""
    if el.selected and not el.options[el.selected] then el.selected = nil end
    return el
end

local function optionText(opt)
    if type(opt) == "table" then return tostring(opt.text or opt.value or "") end
    return tostring(opt)
end

local function optionIcon(opt)
    return type(opt) == "table" and opt.icon or nil
end

local function optionEnabled(opt)
    return not (type(opt) == "table" and opt.enabled == false)
end

---@param options (string|table)[]|nil
function Dropdown:setOptions(options)
    self:close()
    self.options = options or {}
    if self.selected and not self.options[self.selected] then self.selected = nil end
    self:invalidateLayout()
end

---@return integer|nil
function Dropdown:getSelected() return self.selected end

---@return string|table|nil
function Dropdown:getSelectedItem()
    return self.selected and self.options[self.selected] or nil
end

---@return any
function Dropdown:getValue()
    local opt = self:getSelectedItem()
    if type(opt) == "table" then
        if opt.value ~= nil then return opt.value end
        return opt.text
    end
    return opt
end

---@param i integer|nil
---@param silent? boolean
---@return boolean changed
function Dropdown:setSelected(i, silent)
    if i ~= nil and (not self.options[i] or not optionEnabled(self.options[i])) then return false end
    if i == self.selected then return false end
    self.selected = i
    if not silent then
        self:emit("change", { index = i, item = self:getSelectedItem(), value = self:getValue() })
    end
    return true
end

---@return number w
---@return number h
function Dropdown:measureSelf()
    local pad = self:getStyle("padding", 6)
    local w, h = 0, 0
    for _, opt in ipairs(self.options) do
        local tw, th = self:measureText(optionText(opt))
        local is = Icons.size(optionIcon(opt))
        if is > 0 then tw = tw + is + (tw > 0 and self:getStyle("iconGap", 4) or 0) end
        w, h = math.max(w, tw), math.max(h, th, is)
    end
    if h == 0 then
        local _tw
        _tw, h = self:measureText("Mg")
    end
    return w + 2 * pad + self:getStyle("arrowWidth", 20), h + pad
end

---@return boolean
function Dropdown:isOpen()
    return self.menu ~= nil and self.menu.isOpen
end

function Dropdown:open()
    local ctx = self:getContext()
    if not ctx or self:isOpen() or not self:isEnabled() or #self.options == 0 then return end
    local items = {}
    for i, opt in ipairs(self.options) do
        items[i] = {
            text = optionText(opt),
            icon = optionIcon(opt),
            enabled = optionEnabled(opt),
            checked = i == self.selected,
            action = function() self:setSelected(i) end,
        }
    end
    local gx, gy = self:getGlobalPosition()
    local menu = Menu.new({ items = items, minWidth = self.w, maxHeight = self.maxHeight })
    self.menu = menu
    menu:popup(ctx, gx, gy + self.h)
    -- highlights the current option
    if self.selected then
        menu.highlight = self.selected
        menu:_ensureVisible(self.selected)
    end
    menu:on("close", function() if self.menu == menu then self.menu = nil end end)
end

function Dropdown:close()
    if self.menu then self.menu:close() end
end

--- Action for keyboard / gamepad: toggles the dropdown menu open or closed.
function Dropdown:activate()
    if not self:isEnabled() then return end
    if self:isOpen() then
        self:close()
    else
        self:open()
    end
end

function Dropdown:onDestroy()
    self:close()
end

---@param enabled boolean
function Dropdown:setEnabled(enabled)
    Widget.setEnabled(self, enabled)
    if not self.enabled then self:close() end
end

function Dropdown:_step(dir)
    local n = #self.options
    local i = self.selected or (dir > 0 and 0 or n + 1)
    while true do
        i = i + dir
        if i < 1 or i > n then return false end
        if optionEnabled(self.options[i]) then
            self:setSelected(i)
            return true
        end
    end
end

function Dropdown:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 then
        self:focus() -- before opening: the open menu is the one that keeps focus
        self:open()
        ev:preventDefault()
    elseif t == "keydown" and ev.target == self then
        local key = ev.key
        if key == "return" or key == "space" or key == "kpenter"
            or (key == "down" and RowView.isDown("lalt", "ralt")) then
            self:open()
            ev:preventDefault()
        elseif key == "down" or (key == "right" and not self:isOpen()) then
            if self:_step(1) then ev:preventDefault() end
        elseif key == "up" or (key == "left" and not self:isOpen()) then
            if self:_step(-1) then ev:preventDefault() end
        end
    end
end

function Dropdown:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local pad = self:getStyle("padding", 6)
    local arrow = self:getStyle("arrowWidth", 20)
    local font = Style.font(self, r)
    local opt = self:getSelectedItem()
    local text, color = optionText(opt or ""), self:getStyle("fg")
    if not opt then text, color = self.placeholder, self:getStyle("placeholder", color) end
    if r:pushClip(x, y, self.w - arrow, self.h) then
        r:iconText(opt and optionIcon(opt), text, x + pad, y, self.w - arrow - pad, self.h, "left", color, font,
            nil, self:getStyle("iconGap", 4))
    end
    r:popClip()
    -- `arrowPaint` (from the theme) or `arrowSkin` (image): button with the arrow, on the right
    if Style.paint(self, r, "arrowPaint", x + self.w - arrow, y, arrow, self.h) then return end
    if Style.drawIcon(self, r, "arrowSkin", x + self.w - arrow - 2, y, arrow, self.h) then return end
    local open = self:isOpen()
    local glyph = open and self:getStyle("arrowTextOpen") or self:getStyle("arrowText")
    if glyph then
        r:printIn(glyph, x + self.w - arrow, y, arrow, self.h, "center", self:getStyle("fg"), font)
    else
        Glyphs.draw(r, open and "up" or "down", x + self.w - arrow, y, arrow, self.h, self:getStyle("fg"))
    end
end

return Dropdown
