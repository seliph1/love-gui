-- ComboBox: editable text field with an arrow button that opens a Menu of suggestions (a TextInput).
-- Unlike Dropdown, the value is the text: you can type something outside the list.
-- Props: those of TextInput plus options (strings or `{ text = "...", value = ..., enabled = false }`)
--        and maxHeight (menu height; scrolls if exceeded).
-- Events: "change" (`ev.text`, as in TextInput; also when an option is chosen), "submit" (Enter) and
-- "select" (`ev.index`, `ev.item`, `ev.value`) only when an option is chosen from the list.
-- Keyboard (focused): Down/Alt+Down open the list; inside it the Menu keys apply (Enter chooses,
-- Esc closes and returns focus to the field). While the list is open the Menu captures the keyboard, so
-- you cannot type in it: close it to keep editing.
-- API: setOptions, getSelected() (index of the option equal to the text, or nil), getValue(), open(), close(),
-- isOpen(); getText/setText/selectAll come from TextInput.
-- Style (`combobox`, inherits from `input`): arrowWidth (button width, 20), button/buttonActive/arrow/
-- borderColor (no skin), `arrowPaint` (from the theme) or `arrowSkin` (image) for the button, or just the symbol
-- `arrowText`/`arrowTextOpen` (as in Dropdown).
local prefix = (...):match("^(.*)%.[^.]+$")
local TextInput = require(prefix .. ".text_input")
local Menu = require(prefix .. ".menu")
local Scrollbar = require(prefix .. ".scrollbar")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Properties of `GUI.ComboBox.new`.
---@class GUI.ComboBoxProps : GUI.TextInputProps
---@field options? (string|{ text?: string, value?: any, enabled?: boolean, icon?: string })[]
---@field maxHeight? number

---Editable field with a list of options. `"change"` (`ev.text`) and `"select"` (`ev.index`, `ev.item`, `ev.value`) events.
---@class GUI.ComboBox : GUI.TextInput
---@field new fun(props?: GUI.ComboBoxProps): GUI.ComboBox
---@field options (string|table)[]
---@field maxHeight number|nil
local ComboBox = TextInput:extend()
ComboBox.styleName = "combobox"

local function optionText(opt)
    if type(opt) == "table" then return tostring(opt.text or opt.value or "") end
    return tostring(opt)
end

local function optionEnabled(opt)
    return not (type(opt) == "table" and opt.enabled == false)
end

function ComboBox:create(props)
    local p = {}
    for k, v in pairs(props or {}) do p[k] = v end
    p.scrollbars, p.password = false, nil
    local el = TextInput.create(self, p)
    el.field:setMaxHistory(1)
    el.field:clearHistory()
    el.options = el.options or {}
    return el
end

---------------------------------------------------------------------------
-- Options
---------------------------------------------------------------------------

---@param options (string|table)[]|nil
function ComboBox:setOptions(options)
    self:close()
    self.options = options or {}
end

---Index of the first option whose text equals the field's, or nil.
---@return integer|nil
function ComboBox:getSelected()
    local text = self.field:getText()
    for i, opt in ipairs(self.options) do
        if optionText(opt) == text then return i end
    end
    return nil
end

---Value of the option equal to the text (`value`, or the text); with no match, the typed text itself.
---@return any
function ComboBox:getValue()
    local opt = self.options[self:getSelected() or 0]
    if type(opt) == "table" and opt.value ~= nil then return opt.value end
    return self.field:getText()
end

---------------------------------------------------------------------------
-- List
---------------------------------------------------------------------------

---@return boolean
function ComboBox:isOpen()
    return self.menu ~= nil and self.menu.isOpen
end

function ComboBox:open()
    local ctx = self:getContext()
    if not ctx or self:isOpen() or not self:isEnabled() or self.readOnly or #self.options == 0 then return end
    local current = self:getSelected()
    local items = {}
    for i, opt in ipairs(self.options) do
        items[i] = {
            text = optionText(opt),
            icon = type(opt) == "table" and opt.icon or nil,
            enabled = optionEnabled(opt),
            checked = i == current,
            action = function() self:_pick(i) end,
        }
    end
    local gx, gy = self:getGlobalPosition()
    local menu = Menu.new({ items = items, minWidth = self.w, maxHeight = self.maxHeight })
    self.menu = menu
    menu:popup(ctx, gx, gy + self.h)
    if current then
        menu.highlight = current
        menu:_ensureVisible(current)
    end
    menu:on("close", function() if self.menu == menu then self.menu = nil end end)
end

function ComboBox:close()
    if self.menu then self.menu:close() end
end

--- Action for keyboard / gamepad: toggles the dropdown list open or closed.
function ComboBox:activate()
    if not self:isEnabled() or self.readOnly then return end
    if self:isOpen() then
        self:close()
    else
        self:open()
    end
end

-- Chooses option `i`: changes the text ("change" if it changed) and notifies with "select".
function ComboBox:_pick(i)
    local opt = self.options[i]
    if not opt then return end
    self:setText(optionText(opt))
    local value = optionText(opt)
    if type(opt) == "table" and opt.value ~= nil then value = opt.value end
    self:emit("select", { index = i, item = opt, value = value })
end

function ComboBox:onDestroy()
    TextInput.onDestroy(self)
    self:close()
end

---@param enabled boolean
function ComboBox:setEnabled(enabled)
    TextInput.setEnabled(self, enabled)
    if not self.enabled then self:close() end
end

---------------------------------------------------------------------------
-- Geometry and events
---------------------------------------------------------------------------

function ComboBox:_arrowWidth() return self:getStyle("arrowWidth", 20) end

function ComboBox:_rightInset() return self:_arrowWidth() end

function ComboBox:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 and ev.target == self
        and ev.lx >= self.w - self:_arrowWidth() then
        self:focus() -- before opening: the open list is the one that keeps focus
        self:open()
        ev:preventDefault()
        return
    elseif t == "keydown" and ev.target == self and ev.key == "down"
        and not RowView.isDown("lshift", "rshift", "lctrl", "rctrl") then
        self:open()
        ev:preventDefault()
        return
    end
    TextInput.handleEvent(self, ev)
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

function ComboBox:drawSelf(r, x, y)
    TextInput.drawSelf(self, r, x, y)
    local aw = self:_arrowWidth()
    local bx = x + self.w - aw
    -- `arrowPaint` (from the theme) or `arrowSkin` (image): the button with the arrow, on the right
    if Style.paint(self, r, "arrowPaint", bx, y, aw, self.h) then return end
    if Style.drawIcon(self, r, "arrowSkin", bx - 2, y, aw, self.h) then return end

    local open = self:isOpen()
    local glyph = open and self:getStyle("arrowTextOpen") or self:getStyle("arrowText")
    if glyph then -- theme without a button: only the symbol (e.g. cs2d)
        r:printIn(glyph, bx, y, aw, self.h, "center", self:getStyle("fg"), Style.font(self, r))
        return
    end

    local bw = self:getStyle("borderWidth", 0)
    local by, bh = y + bw, self.h - 2 * bw
    r:rect(bx - bw, by, aw, bh, self:getStyle(open and "buttonActive" or "button"))
    if bw > 0 then r:border(bx - bw, by, aw, bh, self:getStyle("borderColor"), 1) end
    local arrow = self:getStyle("arrow") or self:getStyle("fg")
    Scrollbar.drawArrow(r, bx - bw, by, aw, bh, true, 1, arrow)
end

return ComboBox
