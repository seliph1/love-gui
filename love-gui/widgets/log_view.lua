-- LogView: element that stores lines of text in a log and displays them (scrollable and virtualized).
--
-- Each entry is `{ text, level, time }`. Text with "\n" becomes several entries. The log keeps at
-- most `maxLines` entries (the oldest are discarded). With `autoScroll` (default), the
-- end follows the new lines, unless the user has scrolled up.
-- Props: maxLines (default 1000), autoScroll (default true), showTime ([HH:MM:SS] prefix),
-- levelColors (level -> color table, merged with `LogView.levelColors`).
-- API: log(text, level), info/warn/error/success/debug(text), clear(), getEntries(), getText(),
-- setMaxLines(n), scrollToEnd(). "log" event ({ text, level, count }) on every new entry.
-- Ctrl+C copies the selected lines. Inherits selection, keyboard and scrolling from RowView.
local prefix = (...):match("^(.*)%.[^.]+$")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Properties of `GUI.LogView.new`.
---@class GUI.LogViewProps : GUI.RowViewProps
---@field maxLines? integer              # default 1000
---@field autoScroll? boolean            # default true
---@field showTime? boolean              # prefixo [HH:MM:SS]
---@field levelColors? table<string, GUI.Color>

---@class GUI.LogEntry
---@field text string
---@field level string
---@field time number                    # os.time() of the record
---@field _w? number
---@field _stampedText? string

---Text log with levels (`info`, `warn`, `error`, `success`, `debug`, or any name).
---@class GUI.LogView : GUI.RowView
---@field new fun(props?: GUI.LogViewProps): GUI.LogView
---@field entries GUI.LogEntry[]
---@field maxLines integer
---@field autoScroll boolean
---@field showTime boolean|nil
---@field levelColors table<string, GUI.Color>
local LogView = RowView:extend()
LogView.styleName = "log"
LogView.defaultW, LogView.defaultH = 300, 160

--- Default colors per level; `info` and unknown levels use the style's text color.
LogView.levelColors = {
    warn = { 0.95, 0.7, 0.2 },
    error = { 0.95, 0.35, 0.35 },
    success = { 0.35, 0.8, 0.45 },
    debug = { 0.55, 0.55, 0.6 },
    input = { 0.45, 0.7, 1 },
}

function LogView:create(props)
    local el = RowView.create(self, props)
    el.entries = {}
    el.maxLines = el.maxLines or 1000
    if el.autoScroll == nil then el.autoScroll = true end
    local colors = {}
    for k, v in pairs(LogView.levelColors) do colors[k] = v end
    for k, v in pairs(el.levelColors or {}) do colors[k] = v end
    el.levelColors = colors
    el._maxW = 0
    el._maxWDirty = false
    el._measuredFont = nil
    el._measuredShowTime = el.showTime
    el._following = true
    return el
end

local function stamp(entry)
    return os.date("[%H:%M:%S] ", entry.time)
end

function LogView:_displayText(entry)
    if not self.showTime then return entry.text end
    local s = entry._stampedText
    if not s then
        s = stamp(entry) .. entry.text
        entry._stampedText = s
    end
    return s
end

-- Is it scrolled to the end (or is there nothing to scroll)?
function LogView:_atEnd(noSync)
    if not noSync then self:_syncScroll() end
    return self.scroll >= self:getContentHeight() - self:getViewHeight() - 1
end

function LogView:_onScrollChanged()
    self._following = self:_atEnd(true)
end

---Scrolls to the last line.
function LogView:scrollToEnd()
    self:_syncScroll()
    self:setScroll(math.max(0, self:getContentHeight() - self:getViewHeight()))
    self._following = true
end

function LogView:layoutSelf()
    local follow = self.autoScroll and self._following
    RowView.layoutSelf(self)
    if follow then self:scrollToEnd() end
end

function LogView:onThemeChanged()
    local follow = self.autoScroll and self._following
    self._maxWDirty = true
    self:_syncScroll()
    if follow then self:scrollToEnd() end
end

---Appends to the log. `text` may have several lines.
---@param text any
---@param level? string  # default "info"
function LogView:log(text, level)
    level = level or "info"
    local follow = self.autoScroll and (self._following or self:_atEnd())
    local now, added = os.time(), 0
    local font = self:getFont()
    if not font or self._measuredFont ~= font or self._measuredShowTime ~= self.showTime then
        self._maxWDirty = true
    end
    for line in (tostring(text) .. "\n"):gmatch("(.-)\r?\n") do
        local entry = { text = line, level = level, time = now }
        self.entries[#self.entries + 1] = entry
        added = added + 1
        if font and not self._maxWDirty then
            local w = font:getWidth(self:_displayText(entry))
            entry._w = w
            if w > self._maxW then self._maxW = w end
        end
    end
    -- discards the excess at once (one table.move instead of one remove(1) per line)
    local excess = #self.entries - self.maxLines
    if excess > 0 then
        local n = #self.entries
        if not self._maxWDirty then
            for i = 1, excess do
                local ew = self.entries[i]._w
                if not ew or ew >= self._maxW then
                    self._maxWDirty = true
                    break
                end
            end
        end
        table.move(self.entries, excess + 1, n, 1)
        for i = n - excess + 1, n do self.entries[i] = nil end
        -- selection is by index (default key): it follows the shift
        local sel = {}
        for k in pairs(self.sel) do
            if type(k) == "number" and k > excess then sel[k - excess] = true end
        end
        self.sel, self.cursor, self.anchor = sel, nil, nil
    end
    self:refresh()
    if follow then self:scrollToEnd() end
    self:emit("log", { text = tostring(text), level = level, count = #self.entries })
end

---@param text any
function LogView:info(text) self:log(text, "info") end
---@param text any
function LogView:warn(text) self:log(text, "warn") end
---@param text any
function LogView:error(text) self:log(text, "error") end
---@param text any
function LogView:success(text) self:log(text, "success") end
---@param text any
function LogView:debug(text) self:log(text, "debug") end

---Clears all entries.
function LogView:clear()
    self.entries = {}
    self._maxW = 0
    self._maxWDirty = false
    self._following = true
    self.sel, self.cursor, self.anchor = {}, nil, nil
    self:refresh()
    self.scroll = 0
    self.scrollX = 0
end

---@param n integer
function LogView:setMaxLines(n)
    self.maxLines = math.max(1, n)
    if #self.entries > self.maxLines then
        local keep = {}
        for i = #self.entries - self.maxLines + 1, #self.entries do keep[#keep + 1] = self.entries[i] end
        self.entries = keep
        self._maxWDirty = true
        self.sel, self.cursor, self.anchor = {}, nil, nil
        self:refresh()
    end
end

---@return GUI.LogEntry[]
function LogView:getEntries() return self.entries end

---Log text (one entry per line), without the time prefix.
---@param level? string  # only that level
---@return string
function LogView:getText(level)
    local out = {}
    for _, e in ipairs(self.entries) do
        if not level or e.level == level then out[#out + 1] = e.text end
    end
    return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- RowView hooks
---------------------------------------------------------------------------

function LogView:rowCount() return #self.entries end

function LogView:getContentFullWidth()
    if #self.entries == 0 then return nil end
    local font = self:getFont()
    if font and (self._maxWDirty or self._measuredFont ~= font or self._measuredShowTime ~= self.showTime) then
        local maxW = 0
        for _, entry in ipairs(self.entries) do
            local w = font:getWidth(self:_displayText(entry))
            entry._w = w
            if w > maxW then maxW = w end
        end
        self._maxW = maxW
        self._maxWDirty = false
        self._measuredFont = font
        self._measuredShowTime = self.showTime
    end
    if self._maxW <= 0 then return nil end
    local pad = math.max(self:getStyle("padding", 6), Style.inset(self))
    return self._maxW + 2 * pad
end

---Copies the selected log lines to the system clipboard.
function LogView:copy()
    local lines = {}
    for _, i in ipairs(self:getSelectedIndices()) do
        lines[#lines + 1] = self:_displayText(self.entries[i])
    end
    if #lines > 0 and love and love.system and love.system.setClipboardText then
        love.system.setClipboardText(table.concat(lines, "\n"))
    end
end

---@return GUI.MenuItem[]
function LogView:getContextMenu()
    local hasSel = #self:getSelectedIndices() > 0
    local hasEntries = #self.entries > 0
    local items = {
        { text = "Copy", shortcut = "Ctrl+C", enabled = hasSel, action = function() self:copy() end },
    }
    if self.multiple then
        items[#items + 1] = { text = "Select All", shortcut = "Ctrl+A", enabled = hasEntries, action = function() self:selectAll() end }
    end
    items[#items + 1] = { separator = true }
    items[#items + 1] = { text = "Clear", enabled = hasEntries, action = function() self:clear() end }
    return items
end

function LogView:onKey(ev)
    if ev.key == "c" and RowView.isDown("lctrl", "rctrl") then
        self:copy()
        return true
    end
end

function LogView:drawRow(r, i, x, y, w, h, fg)
    local entry = self.entries[i]
    local color = fg
    if not self:isSelected(i) then color = self.levelColors[entry.level] or fg end
    local pad = self:getStyle("padding", 6)
    local font = Style.font(self, r) or r.gfx.getFont()
    local ty = y + (h - font:getHeight()) / 2
    r:print(self:_displayText(entry), x + pad, ty, color, font)
end

return LogView
