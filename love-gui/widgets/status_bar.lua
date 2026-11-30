-- StatusBar: a row of text segments at the bottom of a window or screen. The first segment is the message area
-- (it takes the free space); the others are usually counters or states with their own width.
--
--   local bar = GUI.StatusBar.new({ layoutProps = { height = 24 }, segments = {
--       { id = "message", text = "Ready" },                         -- the first one grows by default
--       { id = "count", text = "12 elements", width = 110, align = "right" },
--       { id = "mode", text = "Edit", clickable = true, tooltip = "Click to switch" },
--   } })
--   bar:setText("Saved")                  -- the message
--   bar:say("Copied to clipboard", 2)     -- temporary: goes back to "Saved" after 2 s
--   bar:setSegment("count", "13 elements")
--   bar:on("action", function(ev) print("clicked", ev.id) end)
--
-- Props: segments. Segment fields: id, text, icon, width (number; without it the segment fits its text), grow (true or
-- a number: shares the free space), align ("left" default, "center", "right"), clickable, tooltip, minWidth.
-- Without `segments` the bar has one growing segment with the id "message".
-- "action" event (does not bubble) when a clickable segment is clicked (`ev.id`, `ev.segment`).
-- API: setText(text), getText(), say(text [, seconds = 3]), setSegment(id, text), getSegment(id) -> element,
-- addSegment(spec [, index]) -> element, removeSegment(id), getCount().
-- Style `statusbar` (the bar): bg, borderColor, borderWidth, edgePadding (0), `paint`.
-- Style `statussegment`: fg, padding (8), divider (color of the line between segments, false = none), `paint`, hover.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Container = require(prefix .. ".container")
local Tooltip = require(prefix .. ".tooltip")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Icons = require(base .. ".render.icons")

---Segment of a status bar.
---@class GUI.StatusSegment
---@field id? string
---@field text? string
---@field icon? string
---@field width? number
---@field grow? boolean|number
---@field align? GUI.Align
---@field clickable? boolean
---@field tooltip? string
---@field minWidth? number

---One text cell of the bar.
---@class GUI.StatusBarSegment : GUI.Widget
---@field new fun(props?: table): GUI.StatusBarSegment
---@field text string
---@field icon string|nil
---@field align GUI.Align|nil
---@field divider boolean|nil          # draws the separator line on its left edge
---@field _dynamicText? boolean
local Segment = Widget:extend()
Segment.styleName = "statussegment"

function Segment:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    return el
end

---@param text any
function Segment:setText(text)
    self._dynamicText = true
    local s = tostring(text)
    if self.text == s then return end
    self.text = s
    local lp = self.layoutProps
    if not lp or lp.width == "auto" then
        self:invalidateLayout()
    end
end

function Segment:measureSelf()
    local pad = self:getStyle("padding", 8)
    local w, h = self:measureText(self.text)
    local is = self.icon and Icons.size(self.icon) or 0
    if is > 0 then w = w + is + (w > 0 and 4 or 0) end
    return math.max(w + 2 * pad, self.minWidth or 0), math.max(h, is) + 4
end

function Segment:handleEvent(ev)
    if ev.type == "click" and ev.button == 1 and self.clickable then
        local bar = self.parent
        if bar then bar:emit("action", { id = self.id, segment = self }) end
    end
end

function Segment:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local divider = self.divider and self:getStyle("divider")
    if divider then r:rect(x, y + 3, 1, math.max(0, self.h - 6), divider) end
    local pad = self:getStyle("padding", 8)
    local fg = self:getStyle("fg")
    if r:pushClip(x, y, self.w, self.h) then
        r:iconText(self.icon, self.text, x + pad, y, math.max(0, self.w - 2 * pad), self.h, self.align or "left", fg,
            Style.font(self, r), nil, nil, nil, self._dynamicText and self or nil)
    end
    r:popClip()
end

---Properties of `GUI.StatusBar.new`.
---@class GUI.StatusBarProps : GUI.ContainerProps
---@field segments? GUI.StatusSegment[]

---Status bar. `"action"` event for clickable segments.
---@class GUI.StatusBar : GUI.Container
---@field new fun(props?: GUI.StatusBarProps): GUI.StatusBar
local StatusBar = Container:extend()
StatusBar.styleName = "statusbar"
StatusBar.defaultW, StatusBar.defaultH = 300, 24

function StatusBar:create(props)
    local el = Container.create(self, props)
    local segments = el.segments
    el.segments = nil
    el._list, el._byId = {}, {}
    el._base = ""
    local pad = el:getStyle("edgePadding", 0)
    el:setLayout("flex", { direction = "row", gap = 0, align = "stretch", padding = pad })
    for _, spec in ipairs(segments or { { id = "message", grow = true } }) do el:addSegment(spec) end
    return el
end

---Adds a segment at the end (or at `index`) and returns its element.
---@param spec GUI.StatusSegment
---@param index? integer
---@return GUI.StatusBarSegment
function StatusBar:addSegment(spec, index)
    local grow = spec.grow
    if grow == nil and #self._list == 0 and spec.width == nil then grow = true end
    local lp = { height = "auto" }
    if spec.width then lp.width = spec.width elseif not grow then lp.width = "auto" end
    if grow then lp.grow = grow == true and 1 or grow end
    local seg = Segment.new({ id = spec.id, text = spec.text or "", icon = spec.icon, align = spec.align,
        clickable = spec.clickable, minWidth = spec.minWidth, hittable = spec.clickable == true or spec.tooltip ~= nil,
        divider = #self._list > 0, layoutProps = lp })
    if spec.tooltip then Tooltip.attach(seg, spec.tooltip) end
    table.insert(self._list, index or (#self._list + 1), seg)
    if spec.id then self._byId[spec.id] = seg end
    if spec.id and #self._list == 1 then self._base = seg.text end
    self:add(seg, index)
    for i, s in ipairs(self._list) do s.divider = i > 1 end
    self:invalidateLayout()
    return seg
end

---@param id string
function StatusBar:removeSegment(id)
    local seg = self._byId[id]
    if not seg then return end
    for i, s in ipairs(self._list) do
        if s == seg then table.remove(self._list, i) break end
    end
    self._byId[id] = nil
    seg:destroy()
    for i, s in ipairs(self._list) do s.divider = i > 1 end
    self:invalidateLayout()
end

---@return integer
function StatusBar:getCount() return #self._list end

---@param id string
---@return GUI.StatusBarSegment|nil
function StatusBar:getSegment(id) return self._byId[id] end

---Sets the text of a segment.
---@param id string
---@param text any
function StatusBar:setSegment(id, text)
    local seg = self._byId[id]
    if not seg then return end
    seg:setText(text)
    if seg == self._list[1] then self._base, self._sayLeft = seg.text, nil end
end

---Sets the message (the first segment).
---@param text any
function StatusBar:setText(text)
    local seg = self._list[1]
    if not seg then return end
    seg:setText(text)
    self._base, self._sayLeft = seg.text, nil
end

---@return string
function StatusBar:getText()
    return self._base
end

---Shows a temporary message that goes back to the previous text after `seconds`.
---@param text any
---@param seconds? number  # default 3
function StatusBar:say(text, seconds)
    local seg = self._list[1]
    if not seg then return end
    seg:setText(text)
    self._sayLeft = seconds or 3
end

function StatusBar:drawSelf(r, x, y)
    Container.drawSelf(self, r, x, y)
    local line = self:getStyle("lineColor")
    if line then r:rect(x, y, self.w, 1, line) end
end

function StatusBar:updateSelf(dt)
    local left = self._sayLeft
    if not left then return end
    left = left - dt
    if left <= 0 then
        self._sayLeft = nil
        if self._list[1] then self._list[1]:setText(self._base) end
    else
        self._sayLeft = left
    end
end

return StatusBar
