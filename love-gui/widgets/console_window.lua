-- Dockable Developer Console Window & Global print() Capture for love-gui
-- Captures all global print() calls and displays them inside a dockable love-gui window
-- with filtering, timestamps, copy, clear, Lua REPL, FPS/GC and CPU Profiler commands.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.widgets$", "")
local Console     = require(prefix .. ".console")
local Toolbar     = require(prefix .. ".toolbar")
local TextInput   = require(prefix .. ".text_input")
local Label       = require(prefix .. ".label")
local PerfMonitor = require(prefix .. ".perf_monitor")
local CpuProfiler = require(base .. ".core.cpu_profiler")

local ConsoleManager = {
    perfMonitor = PerfMonitor,
}

local MAX_ENTRIES = 2000

local rawPrint = nil
local installed = false
local insidePrint = false
local entries = {}

---@class ConsoleView
---@field win GUI.Window
---@field toolbar GUI.Toolbar
---@field console GUI.Console
---@field rawLog? fun(self: GUI.LogView, text: string, level?: string)
---@field filterInput GUI.TextInput
---@field countLabel GUI.Label
---@field filterText string

---@type ConsoleView|nil
local activeView = nil

---@return ConsoleView|nil
local function getActiveView()
    if activeView and not activeView.win._destroyed then
        return activeView
    end
    return nil
end

local function sanitizeUtf8(s)
    if type(s) ~= "string" then s = tostring(s) end
    if not s:find("[%z\128-\255]") then
        return s
    end
    local out = {}
    local i, len = 1, #s
    while i <= len do
        local b1 = s:byte(i)
        if b1 == 0 then
            out[#out + 1] = "\\0"
            i = i + 1
        elseif b1 < 128 then
            local j = s:find("[%z\128-\255]", i)
            if j then
                out[#out + 1] = s:sub(i, j - 1)
                i = j
            else
                out[#out + 1] = s:sub(i)
                break
            end
        elseif b1 >= 0xC2 and b1 <= 0xDF and i + 1 <= len then
            local b2 = s:byte(i + 1)
            if b2 >= 0x80 and b2 <= 0xBF then
                out[#out + 1] = s:sub(i, i + 1)
                i = i + 2
            else
                out[#out + 1] = string.format("\\x%02X", b1)
                i = i + 1
            end
        elseif b1 >= 0xE0 and b1 <= 0xEF and i + 2 <= len then
            local b2, b3 = s:byte(i + 1, i + 2)
            local valid2 = (b1 == 0xE0 and b2 >= 0xA0 and b2 <= 0xBF)
                or (b1 == 0xED and b2 >= 0x80 and b2 <= 0x9F)
                or (b1 ~= 0xE0 and b1 ~= 0xED and b2 >= 0x80 and b2 <= 0xBF)
            if valid2 and b3 >= 0x80 and b3 <= 0xBF then
                out[#out + 1] = s:sub(i, i + 2)
                i = i + 3
            else
                out[#out + 1] = string.format("\\x%02X", b1)
                i = i + 1
            end
        elseif b1 >= 0xF0 and b1 <= 0xF4 and i + 3 <= len then
            local b2, b3, b4 = s:byte(i + 1, i + 3)
            local valid2 = (b1 == 0xF0 and b2 >= 0x90 and b2 <= 0xBF)
                or (b1 == 0xF4 and b2 >= 0x80 and b2 <= 0x8F)
                or (b1 >= 0xF1 and b1 <= 0xF3 and b2 >= 0x80 and b2 <= 0xBF)
            if valid2 and b3 >= 0x80 and b3 <= 0xBF and b4 >= 0x80 and b4 <= 0xBF then
                out[#out + 1] = s:sub(i, i + 3)
                i = i + 4
            else
                out[#out + 1] = string.format("\\x%02X", b1)
                i = i + 1
            end
        else
            out[#out + 1] = string.format("\\x%02X", b1)
            i = i + 1
        end
    end
    return table.concat(out)
end

local function formatArgs(...)
    local n = select("#", ...)
    if n == 0 then return "" end
    local parts = {}
    for i = 1, n do
        parts[i] = tostring(select(i, ...))
    end
    return sanitizeUtf8(table.concat(parts, "\t"))
end

local function matchesFilter(entry, query)
    if not query or query == "" then return true end
    return entry.text:lower():find(query, 1, true) ~= nil
end

local function updateCountLabel()
    if not activeView or activeView.win._destroyed then return end
    local total = #entries
    local shown = #activeView.console.log.entries
    local text
    if activeView.filterText ~= "" then
        text = string.format("%d / %d linhas", shown, total)
    elseif total == 1 then
        text = "1 linha"
    else
        text = string.format("%d linhas", total)
    end
    activeView.countLabel:setText(text)
end

local function appendToLogView(logView, entry)
    local follow = logView.autoScroll and (logView._following or logView:_atEnd())
    local rawLog = activeView and activeView.rawLog or logView.log
    rawLog(logView, entry.text, entry.level)
    local last = logView.entries[#logView.entries]
    if last then
        last.time = entry.time
    end
    if follow then
        logView:scrollToEnd()
    end
end

local function pushEntry(text, level, timestamp)
    local entry = {
        text = text,
        level = level or "info",
        time = timestamp or os.time(),
    }
    entries[#entries + 1] = entry
    local excess = #entries - MAX_ENTRIES
    if excess > 0 then
        local n = #entries
        table.move(entries, excess + 1, n, 1)
        for i = n - excess + 1, n do
            entries[i] = nil
        end
    end

    if activeView then
        if activeView.win._destroyed then
            activeView = nil
        elseif matchesFilter(entry, activeView.filterText) then
            appendToLogView(activeView.console.log, entry)
            updateCountLabel()
        else
            updateCountLabel()
        end
    end
end

local function rebuildLogView()
    if not activeView or activeView.win._destroyed then return end
    local logView = activeView.console.log
    local follow = logView.autoScroll and (logView._following or logView:_atEnd())
    logView:clear()

    local query = activeView.filterText
    local font = logView:getFont()
    local list = logView.entries
    local maxW = 0

    for _, entry in ipairs(entries) do
        if matchesFilter(entry, query) then
            local item = { text = entry.text, level = entry.level, time = entry.time }
            list[#list + 1] = item
            if font then
                local w = font:getWidth(logView:_displayText(item))
                item._w = w
                if w > maxW then maxW = w end
            end
        end
    end

    logView._maxW = maxW
    if font then
        logView._maxWDirty = false
        logView._measuredFont = font
    else
        logView._maxWDirty = true
    end
    logView._measuredShowTime = logView.showTime
    logView:refresh()
    if follow then
        logView:scrollToEnd()
    end
    updateCountLabel()
end

local function copyVisibleLogs(gui)
    if not activeView or activeView.win._destroyed then return end
    local text = activeView.console.log:getText()
    if love and love.system and love.system.setClipboardText then
        love.system.setClipboardText(text)
        if gui and gui.toast then
            gui:toast({ text = "Logs copiados para a área de transferência!", kind = "success" })
        end
    end
end

local function evalLuaSnippet(code)
    local loadFn = loadstring or load
    local chunk, err = loadFn("return " .. code)
    if not chunk then
        chunk, err = loadFn(code)
    end
    if not chunk then
        return false, err
    end

    local function pack(ok, ...)
        return ok, select("#", ...), { ... }
    end
    local ok, count, results = pack(pcall(chunk))
    if not ok then
        return false, results[1]
    end

    if count == 0 then
        return true, nil
    end

    local okSerpent, serpent = pcall(require, "lib.serpent")
    local formatted = {}
    for i = 1, count do
        local v = results[i]
        if type(v) == "table" and okSerpent and serpent and serpent.line then
            formatted[i] = serpent.line(v, { comment = false })
        else
            formatted[i] = tostring(v)
        end
    end
    return true, table.concat(formatted, "\t")
end

--- Install global print() interceptor (idempotent).
--- Always forwards output to the original print() as well.
function ConsoleManager.install()
    if installed then return end
    rawPrint = _G.print
    installed = true

    _G.print = function(...)
        if rawPrint then
            rawPrint(...)
        end
        if insidePrint then return end
        insidePrint = true
        local ok, msg = pcall(formatArgs, ...)
        if ok then
            local now = os.time()
            for line in (msg .. "\n"):gmatch("(.-)\r?\n") do
                pushEntry(line, "info", now)
            end
        end
        insidePrint = false
    end
end

--- Restore the original global print() function.
function ConsoleManager.uninstall()
    if not installed then return end
    _G.print = rawPrint
    installed = false
end

--- Clear all captured print() entries and the visible console log.
function ConsoleManager.clear()
    entries = {}
    if activeView and not activeView.win._destroyed then
        activeView.console:clear()
        updateCountLabel()
    end
end

--- Return captured log entries.
---@return { text: string, level: string, time: number }[]
function ConsoleManager.getEntries()
    return entries
end

--- Return all captured log lines joined with newlines.
---@return string
function ConsoleManager.getText()
    local out = {}
    for i = 1, #entries do
        out[i] = entries[i].text
    end
    return table.concat(out, "\n")
end

--- Return true if the console window currently exists and is not destroyed.
---@return boolean
function ConsoleManager.isOpen()
    return getActiveView() ~= nil
end

--- Return the active console window if open.
---@return GUI.Window|nil
function ConsoleManager.getWindow()
    local view = getActiveView()
    return view and view.win or nil
end

--- Return the active GUI.Console widget if open.
---@return GUI.Console|nil
function ConsoleManager.getConsole()
    local view = getActiveView()
    return view and view.console or nil
end

--- Execute a console command line directly.
---@param line string
---@param gui? GUI.Context
function ConsoleManager.execute(line, gui)
    local view = getActiveView()
    if not view and gui then
        ConsoleManager.open(gui)
        view = getActiveView()
    end
    if view and view.console then
        view.console:execute(line)
    end
end

local function handlePerfCommand(gui, args)
    local sub = args and args[1] and tostring(args[1]):lower() or ""
    if sub == "on" or sub == "open" or sub == "show" or sub == "1" then
        PerfMonitor.open(gui)
        _G.print("[Performance] Janela flutuante de FPS & GC aberta — " .. PerfMonitor.formatSummary())
    elseif sub == "off" or sub == "close" or sub == "hide" or sub == "0" then
        PerfMonitor.close()
        _G.print("[Performance] Janela flutuante de FPS & GC fechada.")
    elseif sub == "collect" or sub == "run" or sub == "clean" then
        local freedKB, afterKB = PerfMonitor.collectGarbage(gui)
        _G.print(string.format(
            "[GC] Coleta de lixo executada: -%.1f KB liberados (Memória atual: %.1f KB / %.2f MB)",
            freedKB,
            afterKB,
            afterKB / 1024
        ))
    elseif sub == "stop" or sub == "pause" then
        PerfMonitor.setGcRunning(false)
        _G.print("[GC] Garbage Collector automático pausado.")
    elseif sub == "restart" or sub == "start" or sub == "resume" then
        PerfMonitor.setGcRunning(true)
        _G.print("[GC] Garbage Collector automático retomado.")
    elseif sub == "step" then
        local stepSize = tonumber(args[2]) or 100
        local completed = collectgarbage("step", stepSize)
        PerfMonitor.update(0)
        _G.print(string.format(
            "[GC] Passo de coleta (%d KB) executado (ciclo completo: %s) — %s",
            stepSize,
            tostring(completed),
            PerfMonitor.formatSummary()
        ))
    elseif sub == "reset" then
        PerfMonitor.resetStats()
        _G.print("[Performance] Estatísticas e histórico de FPS & GC resetados.")
    elseif sub == "info" or sub == "status" or sub == "count" then
        _G.print("[Performance] " .. PerfMonitor.formatSummary())
    else
        local opened = PerfMonitor.toggle(gui)
        if opened then
            _G.print("[Performance] Janela flutuante de FPS & GC aberta — " .. PerfMonitor.formatSummary())
        else
            _G.print("[Performance] Janela flutuante de FPS & GC fechada.")
        end
    end
end

local function handleProfCommand(gui, args)
    local sub = args and args[1] and tostring(args[1]):lower() or ""
    if sub == "start" or sub == "rec" or sub == "record" then
        local duration = tonumber(args[2])
        local intervalMs = tonumber(args[3]) or 1
        local okStart, err = CpuProfiler.start({ intervalMs = intervalMs, durationSec = duration })
        if not okStart then
            _G.print("[Profiler] Erro: " .. tostring(err))
            return
        end
        if duration then
            _G.print(string.format("[Profiler] Capturando CPU por %.1fs (intervalo: %dms)...", duration, intervalMs))
        else
            _G.print(string.format("[Profiler] Captura contínua iniciada (intervalo: %dms). Use 'prof stop' para encerrar.", intervalMs))
        end
        PerfMonitor.refreshProfiler()
    elseif sub == "stop" then
        CpuProfiler.stop()
        PerfMonitor.refreshProfiler()
        _G.print(CpuProfiler.formatTextReport(15))
    elseif sub == "report" or sub == "dump" or sub == "info" or sub == "status" then
        local limit = tonumber(args[2]) or 15
        _G.print(CpuProfiler.formatTextReport(limit))
    elseif sub == "clear" or sub == "reset" then
        if CpuProfiler.isRunning() then
            CpuProfiler.stop()
        end
        CpuProfiler.clear()
        PerfMonitor.refreshProfiler()
        _G.print("[Profiler] Amostras limpas.")
    elseif sub == "ui" or sub == "open" or sub == "show" then
        PerfMonitor.open(gui, { tab = "cpu" })
        _G.print("[Profiler] Aba CPU Profiler aberta.")
    else
        PerfMonitor.open(gui, { tab = "cpu" })
        _G.print("[Profiler] Uso: prof [start [seg] [ms] | stop | report [N] | clear | ui]")
    end
end

--- Close the console window if open.
function ConsoleManager.close()
    local view = getActiveView()
    if view then
        view.win:close()
    end
end

--- Open (or focus/activate) the Console window.
---@param gui GUI.Context
---@param opts? { title?: string, icon?: string, dock?: string, dockTarget?: GUI.Window, dockRatio?: number, dockable?: boolean, workspace?: any, allWorkspaces?: boolean, focusInput?: boolean }
---@return GUI.Window
function ConsoleManager.open(gui, opts)
    opts = opts or {}
    ConsoleManager.install()

    local existing = getActiveView()
    if existing then
        local win = existing.win
        if win._dockNode and win._dockNode.indexOf then
            local idx = win._dockNode:indexOf(win)
            if idx then
                win._dockNode:selectTab(idx)
            end
        end
        win:activate()
        if opts.focusInput then
            existing.console:focusInput()
        end
        return win
    end

    local screenW, screenH = love.graphics.getDimensions()
    local winW = math.min(760, screenW - 60)
    local winH = math.min(260, math.floor(screenH * 0.34))

    local winProps = {
        title = opts.title or "Console",
        icon = opts.icon or "application_osx_terminal",
        workspace = opts.workspace,
        allWorkspaces = opts.allWorkspaces,
        dockable = opts.dockable ~= false,
        closable = true,
        minimizable = true,
        maximizable = true,
        resizable = true,
        minW = 320,
        minH = 140,
        w = winW,
        h = winH,
        x = math.floor((screenW - winW) / 2),
        y = math.max(64, screenH - winH - 36),
    }

    if opts.dock and (not opts.dockTarget or (not opts.dockTarget._destroyed and opts.dockTarget:isEdgeDocked())) then
        winProps.dock = opts.dock
        winProps.dockTarget = opts.dockTarget
        winProps.dockRatio = opts.dockRatio or 0.24
    end

    local win = gui:createWindow(winProps)
    win:setLayout("flex", { direction = "column", gap = 0 })

    local filterInput = TextInput.new({
        placeholder = "Filtrar print()...",
        w = 180,
        h = 22,
    })

    local countLabel = Label.new({
        text = "0 linhas",
        align = "right",
        layoutProps = { width = 96 },
    })

    local toolbar = win:add(Toolbar.new({
        h = 30,
        overflow = true,
        layoutProps = { height = 30, shrink = 0 },
        items = {
            {
                id = "clear",
                text = "Limpar",
                icon = "broom",
                tooltip = "Limpar saída do console",
                action = function()
                    ConsoleManager.clear()
                end,
            },
            {
                id = "copy",
                text = "Copiar",
                icon = "page_copy",
                tooltip = "Copiar logs visíveis",
                action = function()
                    copyVisibleLogs(gui)
                end,
            },
            { separator = true },
            {
                id = "show_time",
                text = "Hora",
                icon = "time",
                toggle = true,
                checked = true,
                tooltip = "Exibir horário [HH:MM:SS]",
                action = function(item, bar)
                    if not activeView or activeView.win._destroyed then return end
                    local logView = activeView.console.log
                    local follow = logView.autoScroll and (logView._following or logView:_atEnd())
                    logView.showTime = bar:isChecked(item.id)
                    logView._maxWDirty = true
                    logView:refresh()
                    if follow then logView:scrollToEnd() end
                end,
            },
            {
                id = "auto_scroll",
                text = "Auto-scroll",
                icon = "arrow_down",
                toggle = true,
                checked = true,
                tooltip = "Rolar automaticamente para novas mensagens",
                action = function(item, bar)
                    if not activeView or activeView.win._destroyed then return end
                    local logView = activeView.console.log
                    local enabled = bar:isChecked(item.id)
                    logView.autoScroll = enabled
                    if enabled then
                        logView:scrollToEnd()
                    end
                end,
            },
            { spacer = true },
            { widget = filterInput },
            { widget = countLabel },
        },
    }))

    local console = win:add(Console.new({
        maxLines = MAX_ENTRIES,
        showTime = true,
        placeholder = "Comando (help, clear, fps, gc, print <texto>, lua <código>)",
        layoutProps = { grow = 1 },
    }))

    console:register("clear", function()
        ConsoleManager.clear()
    end, "limpa todos os logs capturados")

    console:register("copy", function()
        copyVisibleLogs(gui)
    end, "copia os logs visíveis para a área de transferência")

    console:register("print", function(args)
        _G.print(table.concat(args, " "))
    end, "envia uma mensagem para print()")

    console:register("lua", function(args)
        local code = table.concat(args, " ")
        if code == "" then
            return "Uso: lua <código>"
        end
        local ok, out = evalLuaSnippet(code)
        if not ok then
            console:error(sanitizeUtf8(tostring(out)))
        elseif out ~= nil then
            _G.print(out)
        end
    end, "executa código Lua")

    console:register("fps", function(args)
        handlePerfCommand(gui, args)
    end, "abre/alterna a janela flutuante de FPS e Garbage Collector (fps [on|off|reset|info])")

    console:register("gc", function(args)
        handlePerfCommand(gui, args)
    end, "abre/alterna a janela flutuante de FPS & GC ou controla o coletor (gc [on|off|collect|stop|restart|step|info])")

    console:register("perf", function(args)
        handlePerfCommand(gui, args)
    end, "abre/alterna a janela flutuante de medição de FPS e Garbage Collector")

    console:register("stats", function(args)
        handlePerfCommand(gui, args)
    end, "abre/alterna a janela flutuante de estatísticas de FPS e Garbage Collector")

    console:register("prof", function(args)
        handleProfCommand(gui, args)
    end, "controla o CPU Profiler LuaJIT (prof [start [seg]|stop|report|clear|ui])")

    console:register("profiler", function(args)
        handleProfCommand(gui, args)
    end, "alias para 'prof'")

    local logView = console.log
    local rawLog = logView.log
    logView.log = function(_, text, level)
        pushEntry(sanitizeUtf8(tostring(text or "")), level or "info")
    end

    activeView = {
        win = win,
        toolbar = toolbar,
        console = console,
        rawLog = rawLog,
        filterInput = filterInput,
        countLabel = countLabel,
        filterText = "",
    }

    filterInput:on("change", function(ev)
        if not activeView or activeView.win._destroyed then return end
        local val = (ev and (ev.value or ev.text)) or filterInput:getText() or ""
        activeView.filterText = val:lower()
        rebuildLogView()
    end)

    win:on("close", function()
        activeView = nil
    end)

    rebuildLogView()

    if opts.focusInput then
        console:focusInput()
    end

    return win
end

--- Toggle the Console window (closes if visible, opens/selects tab if closed or hidden).
---@param gui GUI.Context
---@param opts? table
---@return boolean isOpenNow
function ConsoleManager.toggle(gui, opts)
    local view = getActiveView()
    if view and view.win.visible then
        ConsoleManager.close()
        return false
    end
    opts = opts or {}
    if opts.focusInput == nil then
        opts.focusInput = true
    end
    ConsoleManager.open(gui, opts)
    return true
end

return ConsoleManager
