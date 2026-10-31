-- LogView: elemento que armazena linhas de texto num log e as exibe (rolável e virtualizado).
--
-- Cada entrada é `{ text, level, time }`. Texto com "\n" vira várias entradas. O log guarda no
-- máximo `maxLines` entradas (as mais antigas são descartadas). Com `autoScroll` (padrão), o
-- final acompanha as novas linhas, a menos que o usuário tenha rolado para cima.
-- Props: maxLines (padrão 1000), autoScroll (padrão true), showTime (prefixo [HH:MM:SS]),
-- levelColors (tabela nível -> cor, mesclada com `LogView.levelColors`).
-- API: log(text, level), info/warn/error/success/debug(text), clear(), getEntries(), getText(),
-- setMaxLines(n), scrollToEnd(). Evento "log" ({ text, level, count }) a cada entrada nova.
-- Ctrl+C copia as linhas selecionadas. Herda seleção, teclado e rolagem de RowView.
local prefix = (...):match("^(.*)%.[^.]+$")
local RowView = require(prefix .. ".rows")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de `GUI.LogView.new`.
---@class GUI.LogViewProps : GUI.RowViewProps
---@field maxLines? integer              # padrão 1000
---@field autoScroll? boolean            # padrão true
---@field showTime? boolean              # prefixo [HH:MM:SS]
---@field levelColors? table<string, GUI.Color>

---@class GUI.LogEntry
---@field text string
---@field level string
---@field time number                    # os.time() do registro

---Log de texto com níveis (`info`, `warn`, `error`, `success`, `debug`, ou qualquer nome).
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

--- Cores padrão por nível; `info` e níveis desconhecidos usam a cor de texto do estilo.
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
    el._maxW = 0 -- maior largura de linha vista (só cresce; zera em clear)
    return el
end

local function stamp(entry)
    return os.date("[%H:%M:%S] ", entry.time)
end

function LogView:_displayText(entry)
    return self.showTime and (stamp(entry) .. entry.text) or entry.text
end

-- Está rolado até o fim (ou não há o que rolar)?
function LogView:_atEnd()
    self:_syncScroll()
    return self.scroll >= self:getContentHeight() - self:getViewHeight() - 1
end

---Rola até a última linha.
function LogView:scrollToEnd()
    self:_syncScroll()
    self:setScroll(math.max(0, self:getContentHeight() - self:getViewHeight()))
end

---Acrescenta ao log. `text` pode ter várias linhas.
---@param text any
---@param level? string  # padrão "info"
function LogView:log(text, level)
    level = level or "info"
    local follow = self.autoScroll and self:_atEnd()
    local now, added = os.time(), 0
    local font = self:getFont()
    for line in (tostring(text) .. "\n"):gmatch("(.-)\r?\n") do
        local entry = { text = line, level = level, time = now }
        self.entries[#self.entries + 1] = entry
        added = added + 1
        if font then
            local w = font:getWidth(self:_displayText(entry))
            if w > self._maxW then self._maxW = w end
        end
    end
    -- descarta o excesso de uma vez (um table.move em vez de um remove(1) por linha)
    local excess = #self.entries - self.maxLines
    if excess > 0 then
        local n = #self.entries
        table.move(self.entries, excess + 1, n, 1)
        for i = n - excess + 1, n do self.entries[i] = nil end
        -- a seleção é por índice (chave padrão): acompanha o deslocamento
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

---Apaga todas as entradas.
function LogView:clear()
    self.entries = {}
    self._maxW = 0
    self.sel, self.cursor, self.anchor = {}, nil, nil
    self:refresh()
    self.scroll = 0
end

---@param n integer
function LogView:setMaxLines(n)
    self.maxLines = math.max(1, n)
    if #self.entries > self.maxLines then
        local keep = {}
        for i = #self.entries - self.maxLines + 1, #self.entries do keep[#keep + 1] = self.entries[i] end
        self.entries = keep
        self.sel, self.cursor, self.anchor = {}, nil, nil
        self:refresh()
    end
end

---@return GUI.LogEntry[]
function LogView:getEntries() return self.entries end

---Texto do log (uma entrada por linha), sem o prefixo de hora.
---@param level? string  # só desse nível
---@return string
function LogView:getText(level)
    local out = {}
    for _, e in ipairs(self.entries) do
        if not level or e.level == level then out[#out + 1] = e.text end
    end
    return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- Hooks de RowView
---------------------------------------------------------------------------

function LogView:rowCount() return #self.entries end

function LogView:getContentFullWidth()
    if self._maxW <= 0 then return nil end
    return self._maxW + 2 * self:getStyle("padding", 6)
end

function LogView:onKey(ev)
    if ev.key == "c" and RowView.isDown("lctrl", "rctrl") then
        local lines = {}
        for _, i in ipairs(self:getSelectedIndices()) do
            lines[#lines + 1] = self:_displayText(self.entries[i])
        end
        if #lines > 0 and love and love.system and love.system.setClipboardText then
            love.system.setClipboardText(table.concat(lines, "\n"))
        end
        return true
    end
end

function LogView:drawRow(r, i, x, y, w, h, fg)
    local entry = self.entries[i]
    local color = fg
    if not self:isSelected(i) then color = self.levelColors[entry.level] or fg end
    local pad = self:getStyle("padding", 6)
    r:printIn(self:_displayText(entry), x + pad, y, w - 2 * pad, h, "left", color, Style.font(self, r))
end

return LogView
