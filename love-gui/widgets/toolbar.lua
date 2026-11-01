-- Toolbar: a row of tool buttons, separators, flexible spaces and embedded widgets. Buttons can be plain actions,
-- toggles or members of a radio group. When the items do not fit, the last ones move into a "more" menu.
--
--   local bar = GUI.Toolbar.new({ layoutProps = { height = 34 }, items = {
--       { id = "new", text = "New", icon = "page_white", tooltip = "New document", shortcut = "Ctrl+N" },
--       { separator = true },
--       { id = "edit", text = "Edit", toggle = true, group = "mode", checked = true },
--       { id = "play", text = "Play", toggle = true, group = "mode" },
--       { spacer = true },
--       { widget = GUI.Dropdown.new({ options = { "dark", "light" }, selected = 1, layoutProps = { width = 90 } }) },
--   } })
--   bar:on("action", function(ev) print(ev.id) end)
--   bar:on("change", function(ev) print(ev.id, ev.checked) end) -- toggles only
--
-- Props: items, overflow (true: items that do not fit go to a menu), itemHeight (default: the bar's height minus 8).
-- Item fields: id, text, icon, tooltip, shortcut (shown in the tooltip and in the overflow menu), action(item, toolbar),
-- enabled, toggle, checked, group (toggles of the same group behave like radio buttons), width;
-- `{ separator = true }`, `{ spacer = true }` (takes the free space) and `{ widget = element }` (kept as it is).
-- Events (do not bubble): "action" (`ev.id`, `ev.item`, `ev.index`) for every activation, and "change" (`ev.id`, `ev.item`,
-- `ev.checked`) for toggles, fired before "action". Left/Right/Home/End move the focus between the buttons; the bar is a
-- single Tab stop.
-- API: addItem(spec [, index]) -> element, removeItem(idOrIndex), setItems(list), getItem(id) -> element,
-- setChecked(id, checked [, silent]), isChecked(id), setItemEnabled(id, enabled), setItemText(id, text), getCount().
-- Style `toolbar`: bg, borderColor, borderWidth, itemGap (2), edgePadding (4), `paint`.
-- Style `toolbutton` (inherits from `button` for the text): bg, fg, hover/pressed/checked variants, padding.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Button = require(prefix .. ".button")
local Separator = require(prefix .. ".separator")
local Menu = require(prefix .. ".menu")
local Tooltip = require(prefix .. ".tooltip")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Glyphs = require(base .. ".render.glyphs")

local MORE_W = 24
local SEPARATOR_W = 8

---Toolbar item. See the header of the file.
---@class GUI.ToolbarItem
---@field id? string
---@field text? string
---@field icon? string
---@field tooltip? string
---@field shortcut? string
---@field action? fun(item: GUI.ToolbarItem, toolbar: GUI.Toolbar)
---@field enabled? boolean
---@field toggle? boolean
---@field checked? boolean
---@field group? string
---@field width? number
---@field separator? boolean
---@field spacer? boolean
---@field widget? GUI.Element

---Properties of `GUI.Toolbar.new`.
---@class GUI.ToolbarProps : GUI.ElementProps
---@field items? GUI.ToolbarItem[]
---@field overflow? boolean            # default true
---@field itemHeight? number

---Button of a toolbar. A `Button` with the `toolbutton` style and a "checked" state for toggles.
---@class GUI.ToolButton : GUI.Button
---@field item GUI.ToolbarItem
---@field toggle boolean|nil
---@field group string|nil
---@field checked boolean|nil
---@field glyph string|nil            # pixel glyph (render/glyphs.lua) drawn instead of text and icon
local ToolButton = Button:extend()
ToolButton.styleName = "toolbutton"

function ToolButton:measureSelf()
    if self.glyph then return MORE_W, 0 end
    local w, h = Button.measureSelf(self)
    return w, h
end

function ToolButton:drawSelf(r, x, y)
    if not self.glyph then return Button.drawSelf(self, r, x, y) end
    Style.drawBackground(self, r, x, y)
    Glyphs.draw(r, self.glyph, x, y, self.w, self.h, self:getStyle("fg"))
end

---Toolbar. Events `"action"` and `"change"`.
---@class GUI.Toolbar : GUI.Widget
---@field new fun(props?: GUI.ToolbarProps): GUI.Toolbar
---@field overflow boolean
---@field items GUI.ToolbarItem[]
---@field ToolButton GUI.ToolButton
local Toolbar = Widget:extend()
Toolbar.styleName = "toolbar"
Toolbar.defaultW, Toolbar.defaultH = 300, 34
Toolbar.ToolButton = ToolButton

function Toolbar:create(props)
    local el = Widget.create(self, props)
    local items = el.items
    el.items, el._entries, el._byId = {}, {}, {}
    el.overflow = el.overflow ~= false
    el._more = ToolButton.new({ glyph = "down", visible = false, tabStop = false, layoutIgnore = true })
    el._more:on("action", function() el:_openMore() end)
    el._more:on("focus", function() el._cursor = el._more; el:_updateTabStops() end)
    Tooltip.attach(el._more, "More")
    el:add(el._more)
    for _, spec in ipairs(items or {}) do el:addItem(spec) end
    return el
end

-- Width of an entry: explicit `width`, the button's own measure, or the embedded widget's requested width.
local function widthOf(e)
    if e.kind == "separator" then return SEPARATOR_W end
    if e.kind == "spacer" then return 0 end
    if e.spec.width then return e.spec.width end
    local el = e.el
    if e.kind == "button" then return (el:measureSelf()) end
    local lp = el.layoutProps
    if lp and type(lp.width) == "number" then return lp.width end
    if el.w > 0 then return el.w end
    return el.measureSelf and (el:measureSelf()) or 0
end

local function labelOf(item)
    local label = item.tooltip or item.text or ""
    if item.shortcut then label = label .. " (" .. item.shortcut .. ")" end
    return label
end

---Adds an item and returns its element (the button, the embedded widget, or the separator).
---@param spec GUI.ToolbarItem
---@param index? integer
---@return GUI.Element
function Toolbar:addItem(spec, index)
    local entry = { spec = spec }
    ---@type GUI.Element
    local el
    if spec.separator then
        entry.kind = "separator"
        el = Separator.new({ vertical = true, layoutIgnore = true })
    elseif spec.spacer then
        entry.kind = "spacer"
        el = Widget.new({ hittable = false, layoutIgnore = true })
    elseif spec.widget then
        entry.kind = "widget"
        el = spec.widget --[[@as GUI.Element]]
        el.layoutIgnore = true
    else
        entry.kind = "button"
        el = ToolButton.new({ text = spec.text or "", icon = spec.icon, item = spec, toggle = spec.toggle, group = spec.group,
            checked = spec.toggle and spec.checked or nil, enabled = spec.enabled, layoutIgnore = true, tabStop = false })
        if labelOf(spec) ~= "" and (spec.tooltip or spec.shortcut or spec.text == nil or spec.text == "") then
            Tooltip.attach(el, labelOf(spec))
        end
        el:on("action", function() self:_activate(el) end)
        el:on("focus", function() self._cursor = el; self:_updateTabStops() end)
        if spec.toggle and spec.checked and spec.group then self:_uncheckOthers(el) end
    end
    entry.el = el
    if spec.id then self._byId[spec.id] = entry end
    table.insert(self._entries, index or (#self._entries + 1), entry)
    table.insert(self.items, index or (#self.items + 1), spec)
    self:add(el)
    self._more:bringToFront()
    self:invalidateLayout()
    return el
end

---@param idOrIndex string|integer
function Toolbar:removeItem(idOrIndex)
    local entry, i = self:_find(idOrIndex)
    if not entry then return end
    table.remove(self._entries, i)
    table.remove(self.items, i)
    if entry.spec.id then self._byId[entry.spec.id] = nil end
    entry.el:destroy()
    self:invalidateLayout()
end

---Replaces every item.
---@param list GUI.ToolbarItem[]
function Toolbar:setItems(list)
    for i = #self._entries, 1, -1 do self:removeItem(i) end
    for _, spec in ipairs(list or {}) do self:addItem(spec) end
end

---@param idOrIndex string|integer
---@return table|nil entry
---@return integer|nil index
function Toolbar:_find(idOrIndex)
    if type(idOrIndex) == "number" then
        local entry = self._entries[idOrIndex]
        return entry, idOrIndex
    end
    local entry = self._byId[idOrIndex]
    if not entry then return nil end
    for i, e in ipairs(self._entries) do
        if e == entry then return entry, i end
    end
end

---@return integer
function Toolbar:getCount() return #self._entries end

---@param id string|integer
---@return GUI.Element|nil
function Toolbar:getItem(id)
    local entry = self:_find(id)
    return entry and entry.el or nil
end

function Toolbar:_uncheckOthers(btn)
    for _, e in ipairs(self._entries) do
        local other = e.el
        if e.kind == "button" and other ~= btn and other.group == btn.group and other.checked then other.checked = false end
    end
end

---Sets a toggle on or off. Turning a grouped toggle on turns the others of its group off; a grouped toggle cannot be
---turned off directly.
---@param id string|integer
---@param checked boolean
---@param silent? boolean
---@return boolean changed
function Toolbar:setChecked(id, checked, silent)
    local entry, i = self:_find(id)
    if not entry or entry.kind ~= "button" then return false end
    local btn = entry.el
    if not btn.toggle then return false end
    checked = not not checked
    if btn.group and not checked then return false end
    if (btn.checked or false) == checked then return false end
    btn.checked = checked
    if checked and btn.group then self:_uncheckOthers(btn) end
    if not silent then self:emit("change", { id = entry.spec.id, item = entry.spec, index = i, checked = checked }) end
    return true
end

---@param id string|integer
---@return boolean
function Toolbar:isChecked(id)
    local btn = self:getItem(id)
    return btn ~= nil and btn.checked == true
end

---@param id string|integer
---@param enabled boolean
function Toolbar:setItemEnabled(id, enabled)
    local el = self:getItem(id)
    if el then el:setEnabled(enabled) end
end

---@param id string|integer
---@param text string
function Toolbar:setItemText(id, text)
    local el = self:getItem(id)
    if el and el.setText then el:setText(text) end
end

function Toolbar:_activate(btn)
    if not btn:isEnabled() then return end
    local entry, i
    for idx, e in ipairs(self._entries) do
        if e.el == btn then entry, i = e, idx end
    end
    if not entry then return end
    if btn.toggle then
        local wanted = not btn.checked
        if btn.group and not wanted then return end -- radio: clicking the checked one does nothing
        self:setChecked(i, wanted)
    end
    if entry.spec.action then entry.spec.action(entry.spec, self) end
    self:emit("action", { id = entry.spec.id, item = entry.spec, index = i })
end

-- Menu with the items that did not fit.
function Toolbar:_openMore()
    local ctx = self:getContext()
    if not ctx then return end
    local items = {}
    for _, e in ipairs(self._entries) do
        if e.hidden and e.kind ~= "spacer" then
            if e.kind == "separator" then
                items[#items + 1] = { separator = true }
            elseif e.kind == "button" then
                local btn, spec = e.el, e.spec
                items[#items + 1] = { text = spec.text ~= "" and spec.text or (spec.tooltip or spec.id or "?"), icon = spec.icon,
                    shortcut = spec.shortcut, enabled = btn:isEnabled(), checked = btn.toggle and btn.checked or nil,
                    action = function() self:_activate(btn) end }
            end
        end
    end
    while items[1] and items[1].separator do table.remove(items, 1) end
    if #items == 0 then return end
    local gx, gy = self._more:getGlobalPosition()
    Menu.show(ctx, items, gx + self._more.w - 1, gy + self._more.h)
end

function Toolbar:measureSelf()
    local pad = self:getStyle("edgePadding", 4)
    local gap = self:getStyle("itemGap", 2)
    local w = 2 * pad
    for i, e in ipairs(self._entries) do
        w = w + widthOf(e) + (i > 1 and gap or 0)
    end
    return w, self.defaultH
end

function Toolbar:layoutSelf()
    local pad = self:getStyle("edgePadding", 4)
    local gap = self:getStyle("itemGap", 2)
    local itemH = self.itemHeight or math.max(1, self.h - 8)
    local y = math.floor((self.h - itemH) / 2)
    local entries = self._entries

    local widths, total = {}, 0
    for i, e in ipairs(entries) do
        local w = widthOf(e)
        widths[i] = w
        total = total + w + (i > 1 and gap or 0)
        e.hidden = false
    end

    -- Not enough room: hide items from the end (leaving room for the "more" button) until it fits.
    local avail = self.w - 2 * pad
    local last = #entries
    local overflowing = self.overflow and total > avail
    if overflowing then
        avail = avail - MORE_W - gap
        while last > 0 and total > avail do
            entries[last].hidden = true
            total = total - widths[last] - (last > 1 and gap or 0)
            last = last - 1
        end
    end
    -- the visible items must not end with a separator or a spacer
    while overflowing and last > 0 and entries[last].kind ~= "button" and entries[last].kind ~= "widget" do
        entries[last].hidden = true
        total = total - widths[last] - (last > 1 and gap or 0)
        last = last - 1
    end

    local spacers = 0
    for i = 1, last do if entries[i].kind == "spacer" then spacers = spacers + 1 end end
    local extra = (spacers > 0 and not overflowing) and math.max(0, avail - total) / spacers or 0

    local x = pad
    for i, e in ipairs(entries) do
        local el = e.el
        if e.hidden then
            el:setVisible(false)
        else
            el:setVisible(true)
            local w = widths[i] + (e.kind == "spacer" and extra or 0)
            if e.kind == "separator" then
                el:_setBounds(x, y + 3, w, itemH - 6)
            else
                el:_setBounds(x, y, w, itemH)
            end
            x = x + w + gap
        end
    end

    local more = self._more
    more:setVisible(overflowing and last < #entries)
    if more.visible then more:_setBounds(self.w - pad - MORE_W, y, MORE_W, itemH) end
    self:_updateTabStops()
end

-- Roving tab stop: only the current button takes part in the Tab order.
function Toolbar:_buttons()
    local list = {}
    for _, e in ipairs(self._entries) do
        if e.kind == "button" and not e.hidden and e.el:isEnabled() then list[#list + 1] = e.el end
    end
    if self._more.visible then list[#list + 1] = self._more end
    return list
end

function Toolbar:_updateTabStops()
    local list = self:_buttons()
    local cursor = self._cursor
    local found = false
    for _, b in ipairs(list) do if b == cursor then found = true end end
    if not found then cursor = list[1] end
    self._cursor = cursor
    for _, e in ipairs(self._entries) do if e.kind == "button" then e.el.tabStop = (e.el == cursor) end end
    self._more.tabStop = (self._more == cursor)
end

function Toolbar:handleEvent(ev)
    if ev.type == "keydown" and ev.target ~= self then
        local list = self:_buttons()
        local at
        for i, b in ipairs(list) do if b == ev.target then at = i end end
        if not at then return end
        local key, to = ev.key, nil
        if key == "right" then to = at % #list + 1
        elseif key == "left" then to = (at - 2) % #list + 1
        elseif key == "home" then to = 1
        elseif key == "end" then to = #list end
        if to then
            list[to]:focus()
            ev:preventDefault()
        end
    end
end

function Toolbar:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local line = self:getStyle("lineColor")
    if line then r:rect(x, y + self.h - 1, self.w, 1, line) end
end

return Toolbar
