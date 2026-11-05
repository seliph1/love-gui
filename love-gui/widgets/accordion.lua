-- Accordion: stack of collapsible sections. Each section has a clickable header (title + arrow) and a
-- body (any element) that opens and closes with a height transition. With a single section it works
-- as a "collapsible".
--
--   local acc = GUI.Accordion.new({ w = 300, layoutProps = { height = "auto" } })
--   local body = acc:addSection("Geral", GUI.Container.new({ transparent = true }), { open = true })
--   body:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
--   acc:addSection("Advanced", GUI.Label.new({ text = "...", h = 24 }))
--   acc:on("toggle", function(ev) print(ev.index, ev.open) end)
--
-- Props: multiple (several sections open at once, default false: opening one closes the others),
--        collapsible (allows closing the only open section, default true), duration (transition seconds,
--        0.18; 0 = instant), gap (px between sections, 0).
-- addSection(title, content [, { open, height, enabled }]) -> content. The body height is
--   `opts.height`, otherwise the content's layout engine measure, otherwise `content.h`.
-- API: removeSection(i [, destroy]), getSection(i) -> content, getCount(), setOpen(i, open [, animated]),
--      toggle(i), isOpen(i), expandAll(), collapseAll(), setTitle(i, text), setSectionEnabled(i, enabled).
-- "toggle" event (`ev.index`, `ev.open`) per section that opens or closes. Keyboard (focused): ↑/↓ move the
-- active header, Home/End, Enter/Space toggle.
-- The Accordion's height follows the sections (use `layoutProps = { height = "auto" }` in a parent with an
-- engine); with a fixed `h`, the excess is clipped.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local DISABLED_ICON = { 1, 1, 1, 0.45 }

---Properties of `GUI.Accordion.new`.
---@class GUI.AccordionProps : GUI.ElementProps
---@field multiple? boolean
---@field collapsible? boolean
---@field duration? number
---@field gap? number

---Options of `Accordion:addSection`.
---@class GUI.AccordionSectionOpts
---@field open? boolean
---@field height? number
---@field enabled? boolean
---@field icon? string               # icon before the title (render/icons.lua)

---Internal section: header + body, clipped at the animated height.
---@class GUI.AccordionSection : GUI.Widget
---@field title string
---@field icon string|nil
---@field content GUI.Element
---@field open boolean
---@field t number                    # 0 (fechada) a 1 (aberta), animado
---@field height number|nil
local Section = Widget:extend()
Section.styleName = "accordion"

local headerInfo = {} -- reused to prevent per-frame allocations during draw

local function ease(t) return t * t * (3 - 2 * t) end

function Section:create(props)
    local el = Widget.create(self, props)
    el.clipChildren = true
    el.open = el.open and true or false
    el.t = el.open and 1 or 0
    return el
end

function Section:getHeaderHeight() return self:getStyle("headerHeight", 28) end

function Section:updateSelf(dt)
    local target = self.open and 1 or 0
    if self.t == target then return end
    local acc = self.parent
    local duration = acc and acc.duration or 0
    local step = duration > 0 and dt / duration or 1
    self.t = target > self.t and math.min(target, self.t + step) or math.max(target, self.t - step)
    if acc then acc:invalidateLayout() end
end

function Section:handleEvent(ev)
    local acc = self.parent
    if not acc or ev.target ~= self or ev.button ~= 1 then return end
    local _, gy = self:getGlobalPosition()
    if ev.y - gy >= self:getHeaderHeight() then return end
    if ev.type == "mousedown" then
        acc.cursor = acc:indexOfSection(self) or acc.cursor
    elseif ev.type == "click" and self:isEnabled() then
        acc:toggle(acc:indexOfSection(self))
    end
end

-- Arrow made of rectangles: points right (closed) or down (open).
local function chevron(r, cx, cy, open, color)
    local k = 4
    for i = 0, k - 1 do
        local half = k - i
        if open then r:rect(cx - half, cy - 2 + i, half * 2, 1, color)
        else r:rect(cx - 2 + i, cy - half, 1, half * 2, color) end
    end
end

function Section:drawSelf(r, x, y)
    local hh, w = self:getHeaderHeight(), self.w
    local ctx = self:getContext()
    local hover = ctx ~= nil and ctx.input.hovered == self and self:isEnabled()
        and ctx.input.my - (self.gy or 0) < hh
    local pressed = self.pressed and ctx ~= nil and ctx.input.my - (self.gy or 0) < hh and self:isEnabled()
    local body = self:getStyle("bodyBg")
    if body and self.h > hh then r:rect(x, y + hh, w, self.h - hh, body) end
    -- `headerPaint` (theme): draws the whole header (e.g. a bevelled button); otherwise a flat `headerBg`
    headerInfo.open = self.open
    headerInfo.hover = hover
    headerInfo.pressed = pressed
    if not Style.paint(self, r, "headerPaint", x, y, w, hh, headerInfo) then
        local bg = self:getStyle("headerBg")
        if hover then bg = self:getStyle("headerHoverBg", bg) end
        if bg then r:rect(x, y, w, hh, bg) end
    end

    local fg = self:isEnabled() and self:getStyle("fg") or self:getStyle("rowDisabled", self:getStyle("fg"))
    local off = pressed and self:getStyle("pressedOffset", 0) or 0
    x, y = x + off, y + off
    chevron(r, x + 14, y + hh / 2, self.t > 0.5, fg)
    if r:pushClip(x + 28, y, math.max(0, w - 36), hh) then
        r:iconText(self.icon, self.title, x + 28, y, math.max(0, w - 36), hh, "left", fg, Style.font(self, r),
            nil, self:getStyle("iconGap", 4), not self:isEnabled() and DISABLED_ICON or nil)
    end
    r:popClip()
end

function Section:drawOver(r, x, y)
    local bw = self:getStyle("borderWidth", 1)
    local border = self:getStyle("borderColor")
    local hh = self:getHeaderHeight()
    -- `borderPaint` (theme): frame of the body only (the header paints its own)
    if Style.resolve(self, "borderPaint") then
        if self.h > hh then Style.paint(self, r, "borderPaint", x, y + hh, self.w, self.h - hh) end
    elseif bw > 0 and border then
        if self.h > hh then r:rect(x, y + hh - bw, self.w, bw, border) end -- separates header and body
        r:border(x, y, self.w, self.h, border, bw)
    end
    local acc = self.parent
    if acc and acc:isFocused() and acc.sections[acc.cursor] == self then
        local ctx = self:getContext()
        if ctx and ctx.focus.visible and self.w > 6 and hh > 6 then
            if not Style.paint(self, r, "focusPaint", x, y, self.w, hh) then
                r:border(x + 2, y + 2, self.w - 4, hh - 4, self:getStyle("focusColor", border), 1)
            end
        end
    end
end

---------------------------------------------------------------------------
-- Accordion
---------------------------------------------------------------------------

---Stack of collapsible sections. `"toggle"` event (`ev.index`, `ev.open`).
---@class GUI.Accordion : GUI.Widget
---@field new fun(props?: GUI.AccordionProps): GUI.Accordion
---@field sections GUI.AccordionSection[]
---@field cursor integer              # active header for the keyboard
---@field multiple boolean
---@field collapsible boolean
---@field duration number
---@field gap number
local Accordion = Widget:extend()
Accordion.styleName = "accordion"

function Accordion:create(props)
    local el = Widget.create(self, props)
    el.focusable = true
    el.focusRing = false -- the indicator is drawn on the active header
    el.clipChildren = true
    el.sections = {}
    el.cursor = 1
    if el.multiple == nil then el.multiple = false end
    if el.collapsible == nil then el.collapsible = true end
    el.duration = el.duration or 0.18
    el.gap = el.gap or 0
    return el
end

---@return integer
function Accordion:getCount() return #self.sections end

---@param section GUI.AccordionSection
---@return integer|nil
function Accordion:indexOfSection(section)
    for i, s in ipairs(self.sections) do
        if s == section then return i end
    end
    return nil
end

---@param i integer
---@return GUI.Element|nil content
function Accordion:getSection(i)
    local s = self.sections[i]
    return s and s.content or nil
end

---@param title string
---@param content GUI.Element
---@param opts? GUI.AccordionSectionOpts
---@return GUI.Element content
function Accordion:addSection(title, content, opts)
    opts = opts or {}
    local section = Section.new({
        title = tostring(title), content = content, open = opts.open, height = opts.height,
        enabled = opts.enabled, icon = opts.icon,
    })
    self:add(section)
    section:add(content)
    content.visible = section.open
    table.insert(self.sections, section)
    if section.open and not self.multiple then
        for _, other in ipairs(self.sections) do
            if other ~= section then other.open, other.t = false, 0 end
        end
    end
    self:invalidateLayout()
    return content
end

---@param i integer
---@param destroy? boolean
---@return GUI.Element|nil content  # the removed content (nil if destroyed)
function Accordion:removeSection(i, destroy)
    local section = self.sections[i]
    if not section then return nil end
    table.remove(self.sections, i)
    local content = section.content
    if destroy then
        section:destroy()
    else
        section:remove(content)
        self:remove(section)
        section:destroy()
    end
    self.cursor = math.max(1, math.min(self.cursor, #self.sections))
    self:invalidateLayout()
    return not destroy and content or nil
end

---@param i integer
---@return boolean
function Accordion:isOpen(i)
    local s = self.sections[i]
    return s ~= nil and s.open
end

local function apply(self, section, open, animated)
    if section.open == open then return false end
    section.open = open
    if animated == false or self.duration <= 0 or not self:getContext() then
        section.t = open and 1 or 0
    end
    local index = self:indexOfSection(section)
    self:invalidateLayout()
    self:emit("toggle", { index = index, open = open })
    return true
end

--- Opens or closes section `i`. Without `multiple`, opening one closes the others; without `collapsible`, the only
--- open section does not close. Returns true if something changed.
---@param i integer
---@param open boolean
---@param animated? boolean  # default true
---@return boolean changed
function Accordion:setOpen(i, open, animated)
    local section = self.sections[i]
    if not section or section.open == open then return false end
    if open then
        if not self.multiple then
            for _, other in ipairs(self.sections) do
                if other ~= section then apply(self, other, false, animated) end
            end
        end
    elseif not self.collapsible then
        local others = false
        for _, other in ipairs(self.sections) do
            if other ~= section and other.open then others = true end
        end
        if not others then return false end
    end
    return apply(self, section, open, animated)
end

---@param i? integer
---@param animated? boolean
---@return boolean changed
function Accordion:toggle(i, animated)
    i = i or self.cursor
    local section = self.sections[i]
    if not section then return false end
    return self:setOpen(i, not section.open, animated)
end

--- Action for keyboard / gamepad: toggles the cursor section open or closed.
function Accordion:activate()
    return self:toggle(self.cursor)
end

--- Opens all sections (only with `multiple`).
function Accordion:expandAll(animated)
    if not self.multiple then return end
    for i = 1, #self.sections do self:setOpen(i, true, animated) end
end

function Accordion:collapseAll(animated)
    for i = 1, #self.sections do
        local s = self.sections[i]
        if s.open then apply(self, s, false, animated) end
    end
end

---@param i integer
---@param icon string|nil
function Accordion:setIcon(i, icon)
    if self.sections[i] then self.sections[i].icon = icon end
end

---@param i integer
---@param text string
function Accordion:setTitle(i, text)
    local s = self.sections[i]
    if s then s.title = tostring(text) end
end

---@param i integer
---@param enabled boolean
function Accordion:setSectionEnabled(i, enabled)
    local s = self.sections[i]
    if s then s:setEnabled(enabled) end
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------

-- Natural height of the section's body.
function Accordion:_bodyHeight(section)
    if section.height then return section.height end
    local c = section.content
    if c.layoutEngine then
        -- measuring allocates; during the transition the layout runs every frame, so the measure is cached
        -- while the width and the content do not change (any change dirties the content)
        if section._bodyH and section._bodyW == self.w and not c._layoutDirty then
            return section._bodyH
        end
        local ow = c.w
        c.w = self.w
        local _, h = c.layoutEngine:measure(c)
        c.w = ow
        section._bodyH, section._bodyW = h, self.w
        return h
    end
    local _, h = c:getPreferredSize() -- requested size (not the current one, which the closed section zeroes)
    return h
end

-- Stacks the sections at the transition's current height; returns the total height.
function Accordion:_stack(place)
    local y, w = 0, self.w
    for _, s in ipairs(self.sections) do
        local hh = s:getHeaderHeight()
        local bh = (s.t > 0 or s.open) and self:_bodyHeight(s) or 0
        local h = hh + math.floor(bh * ease(s.t) + 0.5)
        if place then
            s:_setBounds(0, y, w, h)
            local bw = s:getStyle("borderWidth", 1)
            s.content:_setBounds(bw, hh, math.max(0, w - 2 * bw), bh)
            s.content.visible = s.t > 0
        end
        y = y + h + self.gap
    end
    return math.max(0, y - self.gap)
end

function Accordion:layoutSelf() self:_stack(true) end

function Accordion:measureSelf()
    local w = 120
    for _, s in ipairs(self.sections) do
        w = math.max(w, s.content.w + 2)
    end
    return w, self:_stack(false)
end

---------------------------------------------------------------------------
-- Teclado
---------------------------------------------------------------------------

function Accordion:handleEvent(ev)
    if ev.type ~= "keydown" or ev.target ~= self then return end
    local n, key = #self.sections, ev.key
    if n == 0 then return end
    local function go(from, dir)
        local i = from
        while i >= 1 and i <= n do
            if self.sections[i]:isEnabled() then self.cursor = i return end
            i = i + dir
        end
    end
    if key == "up" then go(self.cursor - 1, -1)
    elseif key == "down" then go(self.cursor + 1, 1)
    elseif key == "home" then go(1, 1)
    elseif key == "end" then go(n, -1)
    elseif (key == "return" or key == "space") and not ev.isrepeat then
        local s = self.sections[self.cursor]
        if s and s:isEnabled() then self:toggle(self.cursor) end
    else
        return
    end
    ev:preventDefault()
end

return Accordion
