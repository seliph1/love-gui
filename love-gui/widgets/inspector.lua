-- Inspector: property grid that edits the fields of any table (Godot / Unity / Blender style).
--
--   local insp = GUI.Inspector.new({ w = 280, layoutProps = { grow = 1 } })
--   insp:setTarget(player, {
--       { key = "name", type = "string", category = "Identity" },
--       { key = "hp", type = "int", min = 0, max = 100, default = 100, category = "Stats" },
--       { key = "speed", type = "range", min = 0, max = 10, step = 0.1, default = 2, category = "Stats" },
--       { key = "tint", type = "color", category = "Appearance" },
--       { key = "mode", type = "enum", options = { "idle", "walk", "run" } },
--   })
--   insp:on("change", function(ev) print(ev.key, ev.oldValue, "->", ev.value) end)
--
-- Layout: optional title bar, filter box, then the properties grouped in collapsible categories, each row
-- being `label | editor | revert`. The border between label and editor can be dragged. The label of a
-- numeric property is a scrubber: dragging it left/right changes the value (Shift = 10x, Ctrl/Alt = 0.1x).
-- Properties that differ from their `default` are highlighted and get a revert button.
--
-- Props: target, schema (list, or `function(target) -> list`), labelWidth (112), rowHeight (24), searchable
--        (true: filter box), title/subtitle (title bar), emptyText (shown without target or schema).
--
-- Schema: a list of properties; a property with `props` is a group `{ title, open, props = { ... } }`, any
-- other entry is a property that goes to the group named by its `category` ("General" by default).
-- Property fields:
--   key        field of the target; a dotted path ("style.bg") reaches nested tables and creates them on write
--   type       "string" | "text" (multiline) | "number" | "int" | "range" (slider + field) | "bool" | "enum" |
--              "color" | "vec2" | "vec3" | "vec4" | "stringlist" (one item per line) | "info" (read-only text) |
--              "button" / "buttons" (action row) | "custom"; inferred from the current value when omitted
--   label, tooltip, category, readonly, revert (false: no revert button)
--   default    value shown when the field is unset, and the revert target
--   optional   an unset field is `nil`: revert removes the field instead of writing `default`
--   nilValue   editor value that means "unset" (e.g. 0 for a size where 0 = automatic)
--   get, set   `get(target)` / `set(target, value)` replace the path access
--   visible, enabled   `false`, or `function(target) -> boolean`, re-evaluated after every change and `refresh`
--   validate   `function(value, target) -> accepted value | nil, message`; with it text fields commit on Enter/blur
--   onChange   `function(value, target, inspector)` after the field is written
--   number/int/range: min, max, step, decimals, speed (scrub units per pixel); enum: options (as in Dropdown);
--   string: placeholder, maxLength, live (false: commit on Enter/blur); text/stringlist: rows;
--   vecN: components ({ "x", "y" }), labels; info: format(value, target); bool: text;
--   button(s): text/action(target, inspector), or buttons = { { text, action, tooltip, enabled } };
--   custom: build(prop, value, commit, inspector) -> element, update(element, value)
--   Colors (`{ r, g, b [, a] }` or a theme token such as "@accent"): the swatch toggles the R/G/B/A sliders; a double
--   click opens the full `ColorPicker` window.
--
-- Events (do not bubble): "beginedit" (before the first write of an edit: `key`, `prop`, `oldValue`, `object` (the edited table),
-- `gesture`; take the undo snapshot here), "change" (after the write: same fields + `value`, `reset`),
-- "endedit" (the edit gesture is over: drag released, Enter/blur, discrete choice), "invalid" (`validate`
-- refused a value: `key`, `value`, `message`), "toggle" (category opened/closed: `title`, `open`).
-- One drag, one typing session or one wheel burst is one gesture: it shares the `gesture` number.
-- API: setTarget(target [, schema]), setSchema(schema), getTarget(), refresh(), getValue(key),
--      setValue(key, value [, silent]), resetProperty(key), resetAll(), setFilter(text), setHeader(title, subtitle),
--      setLabelWidth(w), setCategoryOpen(title, open), expandAll(), collapseAll(), focusProperty(key).
-- Style (`inspector`): bg, fg, borderColor, borderWidth, headerBg (hover variant too), headerPaint, headerHeight, modified
-- (text color of changed properties), muted, splitter.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local Container = require(prefix .. ".container")
local Label = require(prefix .. ".label")
local Button = require(prefix .. ".button")
local Checkbox = require(prefix .. ".checkbox")
local ColorPicker = require(prefix .. ".color_picker")
local Dropdown = require(prefix .. ".dropdown")
local Slider = require(prefix .. ".slider")
local SpinBox = require(prefix .. ".spinbox")
local TextInput = require(prefix .. ".text_input")
local TextArea = require(prefix .. ".text_area")
local Tooltip = require(prefix .. ".tooltip")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Glyphs = require(base .. ".render.glyphs")

local ROW_PAD = 6         -- horizontal padding of every row
local GAP = 4             -- between label, editor and revert button
local REVERT_W = 18
local MIN_LABEL_W = 48

---Property descriptor of the schema (see the header of the file for every field).
---@class GUI.InspectorProp
---@field key? string
---@field type? string
---@field label? string
---@field category? string
---@field tooltip? string
---@field default? any
---@field optional? boolean
---@field nilValue? any
---@field readonly? boolean
---@field revert? boolean
---@field min? number
---@field max? number
---@field step? number
---@field decimals? integer
---@field options? (string|table)[]
---@field get? fun(target: table): any
---@field set? fun(target: table, value: any)
---@field visible? boolean|fun(target: table): boolean
---@field enabled? boolean|fun(target: table): boolean
---@field validate? fun(value: any, target: table): any, string|nil
---@field onChange? fun(value: any, target: table, inspector: GUI.Inspector)
---@field [string] any

---Properties of `GUI.Inspector.new`.
---@class GUI.InspectorProps : GUI.ContainerProps
---@field target? table
---@field schema? table|fun(target: table): table
---@field labelWidth? number          # default 112
---@field rowHeight? number           # default 24
---@field searchable? boolean         # default true
---@field title? string
---@field subtitle? string
---@field emptyText? string

---Property grid. Events `"beginedit"`, `"change"`, `"endedit"`, `"invalid"` and `"toggle"`.
---@class GUI.Inspector : GUI.Container
---@field new fun(props?: GUI.InspectorProps): GUI.Inspector
---@field target table|nil
---@field labelWidth number
---@field rowHeight number
---@field filter string                 # lower-case filter text
local Inspector = Container:extend()
Inspector.styleName = "inspector"

--- Replaceable in tests (like Container.isDown).
---@param ... string  # LÖVE key names
---@return boolean
function Inspector.isDown(...)
    return love and love.keyboard and love.keyboard.isDown(...) or false
end

---------------------------------------------------------------------------
-- Values: copy, comparison, dotted paths, colors
---------------------------------------------------------------------------

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

local function equal(a, b)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-9 end
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function clamp(v, lo, hi) return math.min(math.max(v, lo), hi) end

local function roundTo(v, decimals)
    local m = 10 ^ (decimals or 0)
    return math.floor(v * m + 0.5) / m
end

local pathCache = {}
local function splitPath(key)
    local parts = pathCache[key]
    if not parts then
        parts = {}
        for part in tostring(key):gmatch("[^.]+") do parts[#parts + 1] = part end
        pathCache[key] = parts
    end
    return parts
end

local function getPath(obj, key)
    local cur = obj
    for _, part in ipairs(splitPath(key)) do
        if type(cur) ~= "table" then return nil end
        cur = cur[part]
    end
    return cur
end

-- Writes `v` at the path, creating the intermediate tables; writing nil also removes the tables left empty.
local function setPath(obj, key, v)
    local parts = splitPath(key)
    local n, cur, trail = #parts, obj, {}
    for i = 1, n - 1 do
        local nxt = cur[parts[i]]
        if type(nxt) ~= "table" then
            if v == nil then return end
            nxt = {}
            cur[parts[i]] = nxt
        end
        trail[i] = cur
        cur = nxt
    end
    cur[parts[n]] = v
    if v == nil then
        for i = n - 1, 1, -1 do
            if next(trail[i][parts[i]]) ~= nil then break end
            trail[i][parts[i]] = nil
        end
    end
end

local function humanize(key)
    local last = tostring(key):match("([^.]+)$") or tostring(key)
    last = last:gsub("_", " "):gsub("(%l)(%u)", "%1 %2")
    return (last:gsub("^%l", string.upper))
end

local function hex2(v) return string.format("%02X", clamp(math.floor(v * 255 + 0.5), 0, 255)) end

-- "#RRGGBB" / "#RRGGBBAA" for a color table; theme tokens ("@accent") stay as they are.
local function colorText(c)
    if type(c) == "string" then return c end
    if type(c) ~= "table" then return "" end
    local s = "#" .. hex2(c[1] or 0) .. hex2(c[2] or 0) .. hex2(c[3] or 0)
    if (c[4] or 1) < 1 then s = s .. hex2(c[4]) end
    return s
end

-- Color table (alpha omitted when 1) or token string from user text; nil when it is not a color.
local function parseColor(text)
    text = text:match("^%s*(.-)%s*$")
    if text:match("^@[%w_]+$") then return text end
    local h = text:match("^#?(%x+)$")
    if not h then return nil end
    if #h == 3 then h = h:gsub(".", "%0%0") end
    if #h ~= 6 and #h ~= 8 then return nil end
    local c = {}
    for i = 1, #h, 2 do c[#c + 1] = tonumber(h:sub(i, i + 1), 16) / 255 end
    if c[4] and c[4] >= 1 then c[4] = nil end
    return c
end

local function listToText(list)
    if type(list) ~= "table" then return "" end
    local out = {}
    for i, item in ipairs(list) do out[i] = tostring(item) end
    return table.concat(out, "\n")
end

local function textToList(text)
    local out = {}
    for line in (text .. "\n"):gmatch("(.-)\n") do out[#out + 1] = line end
    while #out > 0 and out[#out] == "" do out[#out] = nil end
    return out
end

---------------------------------------------------------------------------
-- Parts: category header, label cell, revert button, swatch, splitter, title bar
---------------------------------------------------------------------------

local Header = Widget:extend()
Header.styleName = "inspector"

local headerInfo = {} -- reused to prevent per-frame allocations during draw

function Header:handleEvent(ev)
    if ev.type == "click" and ev.button == 1 and self:isEnabled() then
        self.inspector:setCategoryOpen(self.group.title, not self.inspector:isCategoryOpen(self.group.title))
    end
end

function Header:drawSelf(r, x, y)
    local fg = self:getStyle("fg")
    local open = self.inspector:isCategoryOpen(self.group.title)
    local ctx = self:getContext()
    local hover = ctx ~= nil and ctx.input.hovered == self
    local pressed = not not self.pressed
    headerInfo.open = open
    headerInfo.hover = hover
    headerInfo.pressed = pressed
    -- `headerPaint` (theme) draws the whole header; otherwise a flat `headerBg`
    if not Style.paint(self, r, "headerPaint", x, y, self.w, self.h, headerInfo) then
        local bg = self:getStyle("headerBg")
        if bg then r:rect(x, y, self.w, self.h, bg) end
        local border = self:getStyle("borderColor")
        if border then r:rect(x, y + self.h - 1, self.w, 1, border) end
    end
    Glyphs.draw(r, open and "down" or "right", x + 4, y, 14, self.h, fg)
    if r:pushClip(x + 22, y, math.max(0, self.w - 26), self.h) then
        r:printIn(self.group.title, x + 22, y, self.w - 26, self.h, "left", fg, Style.font(self, r))
    end
    r:popClip()
end

local Cell = Widget:extend()
Cell.styleName = "inspector"

function Cell:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    return el
end

function Cell:handleEvent(ev)
    local row, insp = self.row, self.inspector
    if not row.scrub then return end
    local t = ev.type
    if t == "mousedown" and ev.button == 1 then
        self.scrubbing = true
        self._v = tonumber(insp:_display(row.prop)) or 0
        self:captureMouse()
    elseif t == "mousemove" and self.scrubbing then
        local s = row.scrub
        local mult = (Inspector.isDown("lshift", "rshift") and 10) or (Inspector.isDown("lctrl", "rctrl", "lalt", "ralt") and 0.1) or 1
        self._v = clamp(self._v + (ev.dx or 0) * s.speed * mult, s.min, s.max)
        local v = clamp(roundTo(math.floor(self._v / s.step + 0.5) * s.step, s.decimals), s.min, s.max)
        if insp:_commit(row, v) then row.set(v) end
    elseif t == "mouseup" and ev.button == 1 and self.scrubbing then
        self.scrubbing = false
        self:releaseMouse()
        insp:_endGesture()
    end
end

function Cell:drawSelf(r, x, y)
    local color = self.modified and self:getStyle("modified", self:getStyle("focusColor")) or self:getStyle("fg")
    if r:pushClip(x, y, self.w, self.h) then
        r:printIn(self.text, x + 8, y, self.w - 8, self.h, "left", color, Style.font(self, r))
    end
    r:popClip()
end

local Revert = Widget:extend()
Revert.styleName = "inspector"

function Revert:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    return el
end

function Revert:handleEvent(ev)
    if ev.type == "click" and ev.button == 1 then self.inspector:resetProperty(self.row.key) end
end

-- Counterclockwise arrow ("X" = color), drawn like the glyphs of render/glyphs.lua.
local UNDO = {
    "..X......",
    ".XX......",
    "XXXXXXXX.",
    ".XX....XX",
    "..X.....X",
    "........X",
    ".......XX",
    "..XXXXXX.",
}

function Revert:drawSelf(r, x, y)
    if not self.hittable then return end
    local ctx = self:getContext()
    local hover = ctx ~= nil and ctx.input.hovered == self
    local color = hover and self:getStyle("modified", self:getStyle("fg")) or self:getStyle("fg")
    r:mask(math.floor(x + (self.w - #UNDO[1]) / 2), math.floor(y + (self.h - #UNDO) / 2), UNDO, color)
end

local SWATCH_LIGHT = { 0.8, 0.8, 0.8, 1 }
local SWATCH_DARK = { 0.55, 0.55, 0.55, 1 }
local SWATCH_TRANSPARENT = { 0, 0, 0, 0 }

local Swatch = Widget:extend()
Swatch.styleName = "inspector"

function Swatch:drawSelf(r, x, y)
    local w, h = self.w, self.h
    -- checkerboard shows the alpha channel through the color
    local cell = 5
    for cy = 0, math.ceil(h / cell) - 1 do
        for cx = 0, math.ceil(w / cell) - 1 do
            local color = (cx + cy) % 2 == 0 and SWATCH_LIGHT or SWATCH_DARK
            r:rect(x + cx * cell, y + cy * cell, math.min(cell, w - cx * cell), math.min(cell, h - cy * cell), color)
        end
    end
    r:rect(x, y, w, h, self.color or SWATCH_TRANSPARENT)
    r:border(x, y, w, h, self:getStyle("borderColor"), 1)
end

local Splitter = Widget:extend()
Splitter.styleName = "inspector"

function Splitter:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 then
        self.dragging = true
        self._x0, self._w0 = ev.x, self.inspector.labelWidth
        self:captureMouse()
        ev:stopPropagation()
    elseif t == "mousemove" and self.dragging then
        self.inspector:setLabelWidth(self._w0 + ev.x - self._x0)
    elseif t == "mouseup" and self.dragging then
        self.dragging = false
        self:releaseMouse()
    end
end

function Splitter:drawSelf(r, x, y)
    local ctx = self:getContext()
    local active = self.dragging or (ctx ~= nil and ctx.input.hovered == self)
    local color = active and self:getStyle("modified", self:getStyle("focusColor")) or self:getStyle("splitter", self:getStyle("borderColor"))
    local insp = self.inspector
    local sx = x + math.floor(self.w / 2)
    local sw = active and 2 or 1
    local b = insp and insp.body
    if not b or not insp._rows or #insp._rows == 0 then
        r:rect(sx, y, sw, self.h, color)
        return
    end

    local by = b.gy or y
    local bh = b.h
    if r:pushClip(sx, by, sw, bh) then
        local scrollY = b.scrollY or 0
        local rows = insp._rows
        for i = 1, #rows do
            local row = rows[i]
            local el = row.el
            if el and el.visible and not row.noCell then
                local line = row.line or el
                local ry = line.gy or (by + el.y - scrollY)
                local rh = line.h
                if ry + rh > by and ry < by + bh then
                    r:rect(sx, ry, sw, rh, color)
                end
            end
        end
    end
    r:popClip()
end

local TitleBar = Widget:extend()
TitleBar.styleName = "inspector"

function TitleBar:drawSelf(r, x, y)
    local font = Style.font(self, r)
    local fg = self:getStyle("fg")
    local tw = font:getWidth(self.title or "")
    if r:pushClip(x, y, self.w, self.h) then
        r:printIn(self.title or "", x + ROW_PAD, y, self.w - 2 * ROW_PAD, self.h, "left", fg, font)
        if self.subtitle and self.subtitle ~= "" then
            r:printIn(self.subtitle, x + ROW_PAD + tw + 8, y, math.max(0, self.w - tw - 2 * ROW_PAD - 8), self.h, "left",
                self:getStyle("muted", fg), font)
        end
    end
    r:popClip()
    r:rect(x, y + self.h - 1, self.w, 1, self:getStyle("borderColor"))
end

---------------------------------------------------------------------------
-- Editors: `function(inspector, row) -> element`. They fill `row.set(value)` (silent update of the
-- widgets), `row.inputs` (focusable widgets), and optionally `row.scrub`, `row.height` and `row.extra`.
---------------------------------------------------------------------------

local EDITORS = {}

local function fieldHeight(self) return self.rowHeight - 4 end

local function numberSpec(self, p)
    local isInt = p.type == "int"
    local step = p.step or (isInt and 1 or 0.1)
    local decimals = p.decimals
    if decimals == nil then
        decimals = isInt and 0 or #((string.format("%.6f", step):match("%.(%d+)$") or ""):gsub("0+$", ""))
    end
    local lo, hi = p.min or -1e6, p.max or 1e6
    local speed = p.speed or step
    if p.min and p.max and (hi - lo) / step > 1000 then speed = p.speed or (hi - lo) / 500 end
    return { min = lo, max = hi, step = step, decimals = decimals, speed = speed }
end

local function endOnBlur(self, el)
    el:on("blur", function() self:_endGesture() end)
    el:on("submit", function() self:_endGesture() end)
end

function EDITORS.string(self, row)
    local p = row.prop
    local deferred = p.validate ~= nil or p.live == false
    local ed = TextInput.new({ placeholder = p.placeholder, maxLength = p.maxLength, layoutProps = { grow = 1, height = fieldHeight(self) } })
    local pending = false
    ed:on("change", function(ev)
        if deferred then pending = true else self:_commit(row, ev.text) end
    end)
    ed:on("submit", function(ev)
        pending = false
        self:_commit(row, ev.text)
        self:_endGesture()
    end)
    ed:on("blur", function()
        if pending then
            pending = false
            self:_commit(row, ed:getText())
        end
        self:_endGesture()
    end)
    row.inputs = { ed }
    row.set = function(v)
        ed:setText(v == nil and "" or tostring(v), true)
        pending = false
    end
    return ed
end

function EDITORS.text(self, row)
    local p = row.prop
    local rows = p.rows or 3
    local ed = TextArea.new({ rows = rows, placeholder = p.placeholder, layoutProps = { grow = 1, height = rows * 16 + 8 } })
    ed:on("change", function(ev) self:_commit(row, ev.text) end)
    ed:on("blur", function() self:_endGesture() end)
    row.height, row.tall, row.inputs = rows * 16 + 12, true, { ed }
    row.set = function(v) ed:setText(v == nil and "" or tostring(v), true) end
    return ed
end

function EDITORS.stringlist(self, row)
    local p = row.prop
    local rows = p.rows or 4
    local ed = TextArea.new({ rows = rows, wrap = false, placeholder = p.placeholder or "One item per line",
        layoutProps = { grow = 1, height = rows * 16 + 8 } })
    ed:on("change", function(ev) self:_commit(row, textToList(ev.text)) end)
    ed:on("blur", function() self:_endGesture() end)
    row.height, row.tall, row.inputs = rows * 16 + 12, true, { ed }
    row.set = function(v)
        if equal(textToList(ed:getText()), v or {}) then return end -- keeps blank lines while typing
        ed:setText(listToText(v), true)
    end
    return ed
end

function EDITORS.number(self, row)
    local spec = numberSpec(self, row.prop)
    local ed = SpinBox.new({ min = spec.min, max = spec.max, step = spec.step, decimals = spec.decimals,
        value = clamp(0, spec.min, spec.max), layoutProps = { grow = 1, height = fieldHeight(self) } })
    ed:on("change", function(ev) self:_commit(row, roundTo(ev.value, spec.decimals)) end)
    endOnBlur(self, ed)
    row.inputs, row.scrub = { ed }, spec
    row.set = function(v) ed:setValue(tonumber(v) or clamp(0, spec.min, spec.max), true) end
    return ed
end
EDITORS.int = EDITORS.number

function EDITORS.range(self, row)
    local p = row.prop
    local spec = numberSpec(self, p)
    spec.min, spec.max = p.min or 0, p.max or 1
    local box = Container.new({ transparent = true, layoutProps = { grow = 1, height = fieldHeight(self) } })
    box:setLayout("flex", { direction = "row", gap = GAP, align = "center" })
    local slider = box:add(Slider.new({ min = spec.min, max = spec.max, step = spec.step, layoutProps = { grow = 1, height = fieldHeight(self) } }))
    local field = box:add(SpinBox.new({ min = spec.min, max = spec.max, step = spec.step, decimals = spec.decimals,
        layoutProps = { width = 64, height = fieldHeight(self) } }))
    slider:on("change", function(ev)
        field:setValue(ev.value, true)
        self:_commit(row, roundTo(ev.value, spec.decimals))
    end)
    field:on("change", function(ev)
        slider:setValue(ev.value, true)
        self:_commit(row, roundTo(ev.value, spec.decimals))
    end)
    endOnBlur(self, field)
    row.inputs, row.scrub = { slider, field }, spec
    row.set = function(v)
        v = tonumber(v) or spec.min
        slider:setValue(v, true)
        field:setValue(v, true)
    end
    return box
end

function EDITORS.bool(self, row)
    local ed = Checkbox.new({ text = row.prop.text or "", layoutProps = { grow = 1, height = fieldHeight(self) } })
    ed:on("change", function(ev)
        self:_commit(row, ev.value)
        self:_endGesture()
    end)
    row.inputs = { ed }
    row.set = function(v) ed:setChecked(v == true, true) end
    return ed
end

function EDITORS.enum(self, row)
    local p = row.prop
    local ed = Dropdown.new({ options = p.options or {}, placeholder = p.placeholder or "", layoutProps = { grow = 1, height = fieldHeight(self) } })
    ed:on("change", function(ev)
        self:_commit(row, ev.value)
        self:_endGesture()
    end)
    row.inputs = { ed }
    row.set = function(v)
        for i, opt in ipairs(ed.options) do
            local ov = opt
            if type(opt) == "table" then
                ov = opt.value
                if ov == nil then ov = opt.text end
            end
            if equal(ov, v) then ed:setSelected(i, true) return end
        end
        ed:setSelected(nil, true)
    end
    return ed
end

local CHANNELS = { "R", "G", "B", "A" }

function EDITORS.color(self, row)
    local H = fieldHeight(self)
    local box = Container.new({ transparent = true, layoutProps = { grow = 1, height = H } })
    box:setLayout("flex", { direction = "row", gap = GAP, align = "center" })
    local swatch = box:add(Swatch.new({ hittable = true, layoutProps = { width = 30, height = H - 2 } }))
    local hex = box:add(TextInput.new({ placeholder = "#RRGGBB or @token", layoutProps = { grow = 1, height = H } }))

    local extra = Container.new({ transparent = true, visible = false, layoutProps = { height = "auto" } })
    extra:setLayout("flex", { direction = "column", gap = 2, padding = { left = ROW_PAD + 8, right = ROW_PAD + REVERT_W + GAP, top = 2, bottom = 4 } })
    local sliders, fields = {}, {}
    local function channels(c) return { c[1] or 0, c[2] or 0, c[3] or 0, c[4] or 1 } end
    for i, name in ipairs(CHANNELS) do
        local line = extra:add(Container.new({ transparent = true, layoutProps = { height = H } }))
        line:setLayout("flex", { direction = "row", gap = GAP, align = "center" })
        line:add(Label.new({ text = name, layoutProps = { width = 12, height = H }, style = { fg = "@textDisabled" } }))
        sliders[i] = line:add(Slider.new({ min = 0, max = 1, step = 1 / 255, layoutProps = { grow = 1, height = H } }))
        fields[i] = line:add(SpinBox.new({ min = 0, max = 255, step = 1, layoutProps = { width = 56, height = H } }))
        local function apply(v)
            local c = channels(self:_resolveColor(self:_display(row.prop)))
            c[i] = v
            if c[4] >= 1 then c[4] = nil end
            self:_commit(row, c)
            row.set(self:_display(row.prop))
        end
        sliders[i]:on("change", function(ev) apply(ev.value) end)
        fields[i]:on("change", function(ev) apply(ev.value / 255) end)
        endOnBlur(self, fields[i])
        row.inputs[#row.inputs + 1] = sliders[i]
        row.inputs[#row.inputs + 1] = fields[i]
    end

    local function commitText()
        local c = parseColor(hex:getText())
        if c ~= nil then self:_commit(row, c) end
        row.set(self:_display(row.prop))
    end
    hex:on("submit", function() commitText(); self:_endGesture() end)
    hex:on("blur", function() commitText(); self:_endGesture() end)
    local function toggleChannels()
        self._colorOpen[row.key] = not self._colorOpen[row.key] or nil
        extra:setVisible(self._colorOpen[row.key] == true)
    end
    swatch:on("click", function(ev)
        if ev.button ~= 1 then return end
        toggleChannels()
        if (ev.presses or 1) < 2 then return end
        -- double click: the full picker in a window; Cancel puts the old color back
        toggleChannels()
        local ctx = self:getContext()
        if not ctx or row.prop.readonly then return end
        local original = copy(self:_raw(row.prop))
        local function write(color)
            local out = { color[1], color[2], color[3], color[4] }
            if out[4] >= 1 then out[4] = nil end
            self:_commit(row, out)
            row.set(self:_display(row.prop))
        end
        ColorPicker.show(ctx, { title = row.cell.text, color = self:_resolveColor(self:_display(row.prop)),
            onChange = write, onSelect = function() self:_endGesture() end,
            onCancel = function()
                self:_commit(row, original)
                row.set(self:_display(row.prop))
                self:_endGesture()
            end })
    end)

    row.inputs[#row.inputs + 1] = hex
    row.extra = extra
    extra.visible = self._colorOpen[row.key] == true
    row.set = function(v)
        local c = self:_resolveColor(v)
        swatch.color = c
        hex:setText(colorText(v), true)
        for i = 1, 4 do
            sliders[i]:setValue(c[i], true)
            fields[i]:setValue(math.floor(c[i] * 255 + 0.5), true)
        end
    end
    return box
end

local function vector(n)
    return function(self, row)
        local p = row.prop
        local comps = p.components or { "x", "y", "z", "w" }
        local H = fieldHeight(self)
        local spec = numberSpec(self, p)
        local box = Container.new({ transparent = true, layoutProps = { grow = 1, height = H } })
        box:setLayout("flex", { direction = "row", gap = 2, align = "center" })
        local fields = {}
        for i = 1, math.min(n, #comps) do
            local name = comps[i]
            local label = (p.labels and p.labels[i]) or name:sub(1, 1):upper()
            box:add(Label.new({ text = label, layoutProps = { width = 10 + 4 * (#label - 1), height = H }, style = { fg = "@textDisabled" } }))
            fields[i] = box:add(SpinBox.new({ min = spec.min, max = spec.max, step = spec.step, decimals = spec.decimals,
                layoutProps = { grow = 1, height = H } }))
            fields[i]:on("change", function(ev)
                local cur = copy(self:_display(p)) or {}
                if type(cur) ~= "table" then cur = {} end
                cur[name] = roundTo(ev.value, spec.decimals)
                self:_commit(row, cur)
            end)
            endOnBlur(self, fields[i])
            row.inputs[#row.inputs + 1] = fields[i]
        end
        row.set = function(v)
            for i, f in ipairs(fields) do f:setValue(type(v) == "table" and tonumber(v[comps[i]]) or 0, true) end
        end
        return box
    end
end
EDITORS.vec2, EDITORS.vec3, EDITORS.vec4 = vector(2), vector(3), vector(4)

function EDITORS.info(self, row)
    local p = row.prop
    local label = Label.new({ layoutProps = { grow = 1, height = fieldHeight(self) }, style = { fg = "@textDisabled" } })
    row.noRevert = true
    row.set = function(v)
        local text = p.format and p.format(v, self.target) or (v == nil and "" or tostring(v))
        label:setText(text)
    end
    return label
end

function EDITORS.buttons(self, row)
    local p = row.prop
    local specs = p.buttons or { { text = p.text or p.label, action = p.action, tooltip = p.tooltip, enabled = p.enabled } }
    local box = Container.new({ transparent = true, layoutProps = { grow = 1, height = fieldHeight(self) + 2 } })
    box:setLayout("flex", { direction = "row", gap = GAP })
    row.noValue, row.noCell, row.buttons = true, true, {}
    for i, spec in ipairs(specs) do
        local b = box:add(Button.new({ text = spec.text or "", layoutProps = { grow = 1, height = fieldHeight(self) + 2 } }))
        if spec.tooltip then Tooltip.attach(b, spec.tooltip) end
        b:on("action", function()
            if spec.action then spec.action(self.target, self) end
        end)
        row.buttons[i] = { el = b, enabled = spec.enabled }
    end
    return box
end
EDITORS.button = EDITORS.buttons

function EDITORS.custom(self, row)
    local p = row.prop
    local el = p.build(p, self:_display(p), function(v) return self:_commit(row, v) end, self)
    row.set = function(v) if p.update then p.update(el, v) end end
    return el
end

---------------------------------------------------------------------------
-- Inspector
---------------------------------------------------------------------------

function Inspector:create(props)
    local el = Container.create(self, props)
    local target, schema = el.target, el.schema
    el.target, el.schema = nil, nil
    el._customBorderWidth = props and props.borderWidth
    el.labelWidth = el.labelWidth or 112
    el.rowHeight = el.rowHeight or 24
    el.filter = ""
    el._groups, el._rows, el._byKey, el._parts = {}, {}, {}, {}
    el._collapsed, el._colorOpen = {}, {}
    el._gesture, el._gestureOpen = 0, false
    el:setLayout("flex", { direction = "column", gap = 0 })

    el.titleBar = el:add(TitleBar.new({ title = el.title, subtitle = el.subtitle, visible = el.title ~= nil, layoutProps = { height = 26 } }))
    if el.searchable ~= false then
        el.search = el:add(TextInput.new({ placeholder = "Filter properties", margin = 4, layoutProps = { height = 24 } }))
        el.search:on("change", function(ev)
            el.filter = ev.text:lower()
            el:_applyState()
        end)
        el.search:on("keydown", function(ev)
            if ev.key == "escape" and el.search:getText() ~= "" then el:setFilter("") end
        end)
    end
    el.body = el:add(Container.new({ transparent = true, overflow = "auto", layoutProps = { grow = 1 } }))
    el.body:setLayout("flex", { direction = "column", gap = 0 })
    el.empty = el.body:add(Label.new({ text = el.emptyText or "Nothing to inspect.", wrap = true, align = "center",
        layoutProps = { height = "auto" }, margin = 12, style = { fg = "@textDisabled" } }))
    el.splitter = el:add(Splitter.new({ inspector = el, layoutIgnore = true, visible = false }))

    el:setTarget(target, schema)
    return el
end

-- Groups the schema entries by category, keeping the order of first appearance.
local function normalize(schema)
    local groups, byTitle = {}, {}
    local function group(title, open)
        local g = byTitle[title]
        if not g then
            g = { title = title, props = {}, open = open }
            byTitle[title] = g
            groups[#groups + 1] = g
        end
        return g
    end
    local function add(g, prop)
        assert(type(prop) == "table", "Inspector: schema entries must be tables")
        local p = prop
        if p.key == nil and p.id ~= nil then p = setmetatable({ key = p.id }, { __index = prop }) end
        g.props[#g.props + 1] = p
    end
    for _, item in ipairs(schema or {}) do
        if item.props then
            local g = group(item.title or item.category or "General", item.open)
            for _, p in ipairs(item.props) do add(g, p) end
        else
            add(group(item.category or "General"), item)
        end
    end
    return groups
end

function Inspector:_clear()
    for _, part in ipairs(self._parts) do
        if not part._destroyed then part:destroy() end
    end
    self._groups, self._rows, self._byKey, self._parts = {}, {}, {}, {}
end

function Inspector:_buildRow(group, prop)
    local kind = prop.type
    if kind == nil then
        local v = self.target and getPath(self.target, prop.key)
        if prop.buttons or prop.action then kind = "buttons"
        else
            local t = type(v)
            kind = t == "boolean" and "bool" or t == "number" and "number" or t == "string" and "string" or "info"
        end
    end
    local editorFn = EDITORS[kind]
    assert(editorFn, "Inspector: unknown property type '" .. tostring(kind) .. "'")
    if prop.key == nil and kind ~= "buttons" and kind ~= "button" then error("Inspector: property without `key`", 0) end

    local row = { prop = prop, key = prop.key, group = group, inputs = {}, kind = kind }
    local editor = editorFn(self, row)
    local H = self.rowHeight
    local height = row.height or H

    local line = Container.new({ transparent = true, layoutProps = { height = height } })
    line:setLayout("flex", { direction = "row", gap = GAP, align = row.tall and "start" or "center",
        padding = { left = ROW_PAD, right = ROW_PAD, top = row.tall and 2 or 0, bottom = row.tall and 2 or 0 } })
    if not row.noCell then
        row.cell = line:add(Cell.new({ row = row, inspector = self, text = prop.label or humanize(prop.key),
            layoutProps = { width = self.labelWidth, height = H } }))
        if prop.tooltip then Tooltip.attach(row.cell, prop.tooltip, { delay = 0.6 }) end
    end
    line:add(editor)
    if not row.noCell then
        row.revert = line:add(Revert.new({ row = row, inspector = self, layoutProps = { width = REVERT_W, height = H } }))
    end

    row.line = line
    row.el = line
    if row.extra then
        local outer = Container.new({ transparent = true, layoutProps = { height = "auto" } })
        outer:setLayout("flex", { direction = "column", gap = 0 })
        outer:add(line)
        outer:add(row.extra)
        row.el = outer
    end
    self.body:add(row.el)
    self._parts[#self._parts + 1] = row.el
    self._rows[#self._rows + 1] = row
    group.rows[#group.rows + 1] = row
    if prop.key ~= nil then self._byKey[prop.key] = row end
end

function Inspector:_build(schema)
    self:_clear()
    for _, g in ipairs(normalize(schema)) do
        if g.open == false and self._collapsed[g.title] == nil then self._collapsed[g.title] = true end
        g.rows = {}
        g.header = self.body:add(Header.new({ inspector = self, group = g,
            layoutProps = { height = self:getStyle("headerHeight", 22) } }))
        self._parts[#self._parts + 1] = g.header
        self._groups[#self._groups + 1] = g
        for _, prop in ipairs(g.props) do self:_buildRow(g, prop) end
    end
    self.splitter.visible = #self._rows > 0
    self:invalidateLayout()
end

---Sets the schema (see the file header) and rebuilds the rows.
---@param schema table|fun(target: table): table
function Inspector:setSchema(schema)
    self._schemaSrc = schema
    local list = type(schema) == "function" and self.target and schema(self.target) or (type(schema) == "table" and schema) or nil
    if list == self._schema and list ~= nil then return self:refresh() end
    self._schema = list
    self._gestureOpen = false
    self:_build(list)
    self:refresh()
end

---Sets the edited table. A schema given here replaces the current one; a schema function is re-run for the new
---target. The same schema table keeps its rows (only the values are refreshed).
---@param target table|nil
---@param schema? table|fun(target: table): table
function Inspector:setTarget(target, schema)
    self:_endGesture()
    if target ~= self.target then
        self._colorOpen = {} -- expanded color channels belong to the object they were opened for
        for _, row in ipairs(self._rows) do
            if row.extra then row.extra:setVisible(false) end
        end
    end
    self.target = target
    if schema ~= nil then self._schemaSrc = schema end
    if target == nil then
        self._schema = nil
        self:_build(nil)
        self:refresh()
        return
    end
    self:setSchema(self._schemaSrc)
end

---@return table|nil
function Inspector:getTarget() return self.target end

---Sets the title bar text (nil hides it).
---@param title string|nil
---@param subtitle? string
function Inspector:setHeader(title, subtitle)
    self.titleBar.title, self.titleBar.subtitle = title, subtitle
    self.titleBar:setVisible(title ~= nil)
end

-- Stored value (nil = unset).
function Inspector:_raw(prop)
    if not self.target then return nil end
    if prop.get then return prop.get(self.target) end
    return getPath(self.target, prop.key)
end

-- Value shown by the editor: stored, else `default`, else `nilValue`.
function Inspector:_display(prop)
    local v = self:_raw(prop)
    if v == nil then v = prop.default end
    if v == nil then v = prop.nilValue end
    return v
end

function Inspector:_resolveColor(v)
    if type(v) == "table" then return { v[1] or 0, v[2] or 0, v[3] or 0, v[4] or 1 } end
    if type(v) == "string" and v:sub(1, 1) == "@" then
        local ctx = self:getContext()
        local c = ctx and ctx.theme:color(v:sub(2))
        if c then return { c[1] or 0, c[2] or 0, c[3] or 0, c[4] or 1 } end
    end
    return { 0, 0, 0, 0 }
end

function Inspector:_isModified(prop)
    if prop.revert == false or prop.readonly then return false end
    local def = prop.default
    if def == nil and not prop.optional then return false end
    local raw = self:_raw(prop)
    if raw == nil then return false end
    return not equal(raw, def)
end

function Inspector:_endGesture()
    if not self._gestureOpen then return end
    self._gestureOpen = false
    self:emit("endedit", { key = self._gestureKey, object = self.target, gesture = self._gesture })
end

-- Writes `v` into the target (the editor already shows it). Returns true if the field changed.
function Inspector:_commit(row, v)
    local prop = row.prop
    if prop.readonly or self._syncing or not self.target then return false end
    if prop.nilValue ~= nil and equal(v, prop.nilValue) then v = nil end
    if v ~= nil and prop.validate then
        local accepted, message = prop.validate(v, self.target)
        if accepted == nil then
            self:emit("invalid", { key = row.key, prop = prop, value = v, message = message, object = self.target })
            if row.set then row.set(self:_display(prop)) end
            return false
        end
        v = accepted
    end
    local old = self:_raw(prop)
    if equal(old, v) then return false end
    if not self._gestureOpen or self._gestureKey ~= row.key then
        self:_endGesture()
        self._gesture, self._gestureOpen, self._gestureKey = self._gesture + 1, true, row.key
        self:emit("beginedit", { key = row.key, prop = prop, oldValue = copy(old), object = self.target, gesture = self._gesture })
    end
    if prop.set then prop.set(self.target, v) else setPath(self.target, prop.key, v) end
    if prop.onChange then prop.onChange(v, self.target, self) end
    self:emit("change", { key = row.key, prop = prop, value = v, oldValue = old, object = self.target,
        gesture = self._gesture, reset = self._resetting })
    self:_updateRow(row)
    self:_applyState()
    return true
end

function Inspector:_updateRow(row)
    if not row.revert then return end
    local modified = self:_isModified(row.prop)
    row.cell.modified = modified
    row.revert.hittable = modified
end

-- Visibility (filter, collapsed categories, `visible`), enabled state and revert buttons.
function Inspector:_applyState()
    local target, filter = self.target, self.filter
    for _, g in ipairs(self._groups) do
        local any = false
        local titleHit = filter ~= "" and g.title:lower():find(filter, 1, true) ~= nil
        local open = filter ~= "" or self:isCategoryOpen(g.title)
        for _, row in ipairs(g.rows) do
            local p = row.prop
            local show = true
            if p.visible ~= nil then
                if type(p.visible) == "function" then show = p.visible(target) ~= false else show = p.visible ~= false end
            end
            if show and filter ~= "" and not titleHit then
                local label = (p.label or humanize(p.key or "")):lower()
                show = label:find(filter, 1, true) ~= nil or tostring(p.key):lower():find(filter, 1, true) ~= nil
            end
            if show then any = true end
            row.el:setVisible(show and open)

            local enabled = not self.readOnly and not p.readonly
            if enabled and p.enabled ~= nil then
                if type(p.enabled) == "function" then enabled = p.enabled(target) ~= false else enabled = p.enabled ~= false end
            end
            for _, input in ipairs(row.inputs) do
                if input:isEnabled() ~= enabled then input:setEnabled(enabled) end
            end
            if row.cell and row.cell:isEnabled() ~= enabled then row.cell:setEnabled(enabled) end
            if row.buttons then
                for _, b in ipairs(row.buttons) do
                    local on = enabled
                    if on and type(b.enabled) == "function" then on = b.enabled(target) ~= false end
                    if b.el:isEnabled() ~= on then b.el:setEnabled(on) end
                end
            end
        end
        g.header:setVisible(any)
    end
    local hasRows = #self._rows > 0
    self.empty:setVisible(not hasRows)
    self.empty:setText(self.target == nil and (self.emptyText or "Nothing to inspect.") or "This object has no properties.")
end

---Re-reads every value from the target into the editors (no events). The field being edited is left alone.
function Inspector:refresh()
    self._syncing = true
    for _, row in ipairs(self._rows) do
        if row.set and not row.noValue then
            local active = false
            for _, input in ipairs(row.inputs) do
                if input:isFocused() then active = true break end
            end
            if not active then row.set(self:_display(row.prop)) end
        end
        self:_updateRow(row)
    end
    self._syncing = false
    self:_applyState()
end

---@param key string
---@return any
function Inspector:getValue(key)
    local row = self._byKey[key]
    if row then return self:_display(row.prop) end
    return self.target and getPath(self.target, key) or nil
end

---Writes a property from code. Without `silent` it goes through the same path as an edit (events, `validate`).
---@param key string
---@param value any
---@param silent? boolean
---@return boolean changed
function Inspector:setValue(key, value, silent)
    local row = self._byKey[key]
    if not row or not self.target then return false end
    local changed
    if silent then
        changed = not equal(self:_raw(row.prop), value)
        if changed then
            if row.prop.set then row.prop.set(self.target, value) else setPath(self.target, row.prop.key, value) end
        end
    else
        changed = self:_commit(row, value)
        self:_endGesture()
    end
    if row.set then
        self._syncing = true
        row.set(self:_display(row.prop))
        self._syncing = false
    end
    self:_updateRow(row)
    self:_applyState()
    return changed
end

---Goes back to `default` (or removes the field when the property is `optional`).
---@param key string
---@return boolean changed
function Inspector:resetProperty(key)
    local row = self._byKey[key]
    if not row or row.prop.readonly or row.noRevert then return false end
    local prop = row.prop
    local value = prop.default
    if prop.optional then value = nil end
    self._resetting = true
    local changed = self:_commit(row, value)
    self._resetting = nil
    self:_endGesture()
    if row.set then
        self._syncing = true
        row.set(self:_display(prop))
        self._syncing = false
    end
    return changed
end

---Resets every modified property.
function Inspector:resetAll()
    for _, row in ipairs(self._rows) do
        if row.prop.key ~= nil and self:_isModified(row.prop) then self:resetProperty(row.key) end
    end
end

---Filters the rows by label, key or category name (empty text shows everything).
---@param text string
function Inspector:setFilter(text)
    text = text or ""
    if self.search then self.search:setText(text, true) end
    self.filter = text:lower()
    self:_applyState()
end

---@param title string
---@return boolean
function Inspector:isCategoryOpen(title)
    return not self._collapsed[title]
end

---@param title string
---@param open boolean
function Inspector:setCategoryOpen(title, open)
    if self:isCategoryOpen(title) == open then return end
    self._collapsed[title] = (not open) or nil
    self:_applyState()
    self:emit("toggle", { title = title, open = open })
end

function Inspector:expandAll()
    for _, g in ipairs(self._groups) do self:setCategoryOpen(g.title, true) end
end

function Inspector:collapseAll()
    for _, g in ipairs(self._groups) do self:setCategoryOpen(g.title, false) end
end

---Opens the category of `key`, clears the filter, scrolls to the row and focuses its editor.
---@param key string
---@return boolean found
function Inspector:focusProperty(key)
    local row = self._byKey[key]
    if not row then return false end
    if self.filter ~= "" then self:setFilter("") end
    self:setCategoryOpen(row.group.title, true)
    local ctx = self:getContext()
    if ctx then ctx:layout() end
    self.body:scrollIntoView(row.el)
    if row.inputs[1] then row.inputs[1]:focus() end
    return true
end

---@param w number
function Inspector:setLabelWidth(w)
    w = clamp(math.floor(w), MIN_LABEL_W, math.max(MIN_LABEL_W, self.w - 90))
    if w == self.labelWidth then return end
    self.labelWidth = w
    for _, row in ipairs(self._rows) do
        if row.cell then row.cell:setLayoutProps({ width = w }) end
    end
    self:invalidateLayout()
end

function Inspector:applyLayout()
    self.borderWidth = self._customBorderWidth or Style.inset(self)
    return Container.applyLayout(self)
end

function Inspector:drawOver(r, x, y)
    Style.drawBorder(self, r, x, y)
end

function Inspector:layoutSelf()
    local b = self.body
    self.splitter:_setBounds(b.x + ROW_PAD + self.labelWidth, b.y, GAP, b.h)
end

function Inspector:handleEvent(ev)
    -- bubbles up from the editors: the mouse button ended a drag, a spin or a click
    if ev.type == "mouseup" then self:_endGesture() end
end

return Inspector
