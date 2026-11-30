-- Floating Performance Monitor Window (FPS, GC & LuaJIT CPU Profiler) for love-gui
-- Usage: GUI.PerfMonitor.open(gui) / GUI.PerfMonitor.toggle(gui)
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.widgets$", "")
local CpuProfiler = require(base .. ".core.cpu_profiler")
local Tabs        = require(prefix .. ".tabs")
local Toolbar     = require(prefix .. ".toolbar")
local Container   = require(prefix .. ".container")
local Label       = require(prefix .. ".label")
local Canvas      = require(prefix .. ".canvas")
local Table       = require(prefix .. ".table")

local PerfMonitor = {}

local MAX_HISTORY = 120
local SAMPLE_INTERVAL = 0.08
local LABEL_INTERVAL = 0.20

local FPS_COLOR_GOOD = { 0.30, 0.88, 0.48, 1.0 }
local FPS_FILL_GOOD  = { 0.30, 0.88, 0.48, 0.20 }
local FPS_COLOR_WARN = { 0.95, 0.78, 0.25, 1.0 }
local FPS_FILL_WARN  = { 0.95, 0.78, 0.25, 0.20 }
local FPS_COLOR_BAD  = { 0.95, 0.35, 0.35, 1.0 }
local FPS_FILL_BAD   = { 0.95, 0.35, 0.35, 0.20 }
local GC_COLOR       = { 0.32, 0.72, 0.98, 1.0 }
local GC_FILL        = { 0.32, 0.72, 0.98, 0.22 }
local DC_COLOR       = { 0.96, 0.58, 0.22, 1.0 }
local DC_FILL        = { 0.96, 0.58, 0.22, 0.22 }
local graphPts       = {}
local gpuStatsBuf    = {}
local graphFillMesh  = nil

local function getGraphFillMesh(gfx)
    if not graphFillMesh and gfx and gfx.newMesh then
        graphFillMesh = gfx.newMesh(MAX_HISTORY * 2, "strip", "stream")
    end
    return graphFillMesh
end

local VM_COLORS = {
    N = { 0.30, 0.85, 0.48, 1.0 }, -- Native (JIT)
    C = { 0.32, 0.72, 0.98, 1.0 }, -- C / LOVE
    G = { 0.95, 0.38, 0.38, 1.0 }, -- Garbage Collector
    I = { 0.95, 0.76, 0.26, 1.0 }, -- Interpreted
    J = { 0.74, 0.52, 0.96, 1.0 }, -- JIT Compiler
}
local VM_SHORT_LABELS = {
    N = "Native",
    C = "C/LOVE",
    G = "GC",
    I = "Interp",
    J = "JIT",
}
local profIntervalMs = 1

local stats = {
    fps = 60,
    avgFps = 60,
    minFps = 0,
    maxFps = 0,
    frameMs = 16.67,
    memKB = 0,
    memMB = 0,
    peakKB = 0,
    minKB = 0,
    lastMemKB = 0,
    allocKBs = 0,
    gcCycles = 0,
    lastFreedKB = 0,
    gcRunning = true,
    drawCalls = 0,
    avgDrawCalls = 0,
    minDrawCalls = 0,
    maxDrawCalls = 0,
    batchedDrawCalls = 0,
    canvasSwitches = 0,
    shaderSwitches = 0,
    textureMemory = 0,
    textureMemoryKB = 0,
    images = 0,
    canvases = 0,
    fonts = 0,
    fpsRightText = "60 FPS (16.7 ms)",
    memRightText = "0 KB",
    dcRightText = "0 DC",
    fpsHistory = {},
    memHistory = {},
    drawCallsHistory = {},
    _accumTime = 0,
    _accumFrames = 0,
    _accumAllocKB = 0,
    _accumDrawCalls = 0,
    _sampleTimer = 0,
    _labelTimer = 0,
    _initialized = false,
    _lastRightFps = nil,
    _lastRightMs10 = nil,
    _lastRightMemKey = nil,
    _lastRightDc = nil,
    _lastRightBatched = nil,
}

---@class PerfMonitorView
---@field win GUI.Window
---@field toolbar GUI.Toolbar
---@field fpsLabel GUI.Label
---@field frameMsLabel GUI.Label
---@field memLabel GUI.Label
---@field peakLabel GUI.Label
---@field allocLabel GUI.Label
---@field freedLabel GUI.Label
---@field drawCallsLabel GUI.Label
---@field gpuInfoLabel GUI.Label
---@field canvas GUI.Canvas
---@field tabs? GUI.Tabs
---@field profToolbar? GUI.Toolbar
---@field profStatusLabel? GUI.Label
---@field profVmCanvas? GUI.Canvas
---@field profTable? GUI.Table
---@field profStackLabel? GUI.Label
---@field _lastProfRunning? boolean
---@field _lastFps? integer
---@field _lastAvg10? integer
---@field _lastMinFps? number
---@field _lastMaxFps? number
---@field _lastFrameMs100? integer
---@field _lastMemKBInt? integer
---@field _lastPeakKey? integer
---@field _lastAlloc10? integer
---@field _lastGcRunning? boolean
---@field _lastGcCycles? integer
---@field _lastFreed10? integer
---@field _lastDc? integer
---@field _lastAvgDc? integer
---@field _lastMaxDc? integer
---@field _lastBatchedDc? integer
---@field _lastTexMemKey? integer
---@field _lastCanvasSwitches? integer
---@field _lastShaderSwitches? integer

---@type PerfMonitorView|nil
local activeView = nil

---@return PerfMonitorView|nil
local function getActiveView()
    if activeView and not activeView.win._destroyed then
        return activeView
    end
    return nil
end

local function formatMem(kb)
    kb = tonumber(kb) or 0
    if kb >= 1024 then
        return string.format("%.2f MB (%d KB)", kb / 1024, math.floor(kb + 0.5))
    end
    return string.format("%.1f KB", kb)
end

local function formatMemShort(kb)
    kb = tonumber(kb) or 0
    if kb >= 1024 then
        return string.format("%.2f MB", kb / 1024)
    end
    return string.format("%.0f KB", kb)
end

local function pushHistory(list, value)
    list[#list + 1] = value
    local excess = #list - MAX_HISTORY
    if excess > 0 then
        local n = #list
        table.move(list, excess + 1, n, 1)
        for i = n - excess + 1, n do
            list[i] = nil
        end
    end
end

local function checkGcRunning()
    local ok, running = pcall(collectgarbage, "isrunning")
    if ok and type(running) == "boolean" then
        return running
    end
    return stats.gcRunning
end

--- Capture love.graphics.getStats() at the end of a frame draw pass (before love.graphics.present resets counters).
function PerfMonitor.captureGpuStats()
    if not (love and love.graphics and love.graphics.getStats) then return end
    local gs = love.graphics.getStats(gpuStatsBuf) or gpuStatsBuf
    local dc = gs.drawcalls or 0
    stats.drawCalls = dc
    stats.batchedDrawCalls = gs.drawcallsbatched or 0
    stats.canvasSwitches = gs.canvasswitches or 0
    stats.shaderSwitches = gs.shaderswitches or 0
    stats.textureMemory = gs.texturememory or 0
    stats.textureMemoryKB = stats.textureMemory / 1024
    stats.images = gs.images or 0
    stats.canvases = gs.canvases or 0
    stats.fonts = gs.fonts or 0
    if dc > 0 then
        if stats.minDrawCalls <= 0 or dc < stats.minDrawCalls then
            stats.minDrawCalls = dc
        end
        if dc > stats.maxDrawCalls then
            stats.maxDrawCalls = dc
        end
    end
end

local function ensureInitialized()
    if stats._initialized then return end
    stats._initialized = true
    local mem = collectgarbage("count")
    local curFps = (love and love.timer and love.timer.getFPS and love.timer.getFPS()) or 60
    if curFps <= 0 then curFps = 60 end
    stats.fps = curFps
    stats.avgFps = curFps
    stats.minFps = curFps
    stats.maxFps = curFps
    stats.frameMs = 1000 / math.max(1, curFps)
    stats.memKB = mem
    stats.memMB = mem / 1024
    stats.peakKB = mem
    stats.minKB = mem
    stats.lastMemKB = mem
    stats.gcRunning = checkGcRunning()
    PerfMonitor.captureGpuStats()
    stats.avgDrawCalls = stats.drawCalls
    stats.minDrawCalls = stats.drawCalls
    stats.maxDrawCalls = stats.drawCalls
    if #stats.fpsHistory == 0 then
        for _ = 1, 2 do
            pushHistory(stats.fpsHistory, stats.fps)
            pushHistory(stats.memHistory, stats.memKB)
            pushHistory(stats.drawCallsHistory, stats.drawCalls)
        end
    end
end

local function refreshLabels()
    stats.gcRunning = checkGcRunning()

    local fpsInt = math.floor(stats.fps + 0.5)
    local frameMs10 = math.floor(stats.frameMs * 10 + 0.5)
    if stats._lastRightFps ~= fpsInt or stats._lastRightMs10 ~= frameMs10 then
        stats._lastRightFps = fpsInt
        stats._lastRightMs10 = frameMs10
        stats.fpsRightText = string.format("%d FPS (%.1f ms)", fpsInt, stats.frameMs)
    end

    local memShortKey = stats.memKB >= 1024 and math.floor((stats.memKB / 1024) * 100 + 0.5) or -math.floor(stats.memKB + 0.5)
    if stats._lastRightMemKey ~= memShortKey then
        stats._lastRightMemKey = memShortKey
        stats.memRightText = formatMemShort(stats.memKB)
    end

    local dcInt = math.floor(stats.drawCalls + 0.5)
    local batchedInt = math.floor(stats.batchedDrawCalls + 0.5)
    if stats._lastRightDc ~= dcInt or stats._lastRightBatched ~= batchedInt then
        stats._lastRightDc = dcInt
        stats._lastRightBatched = batchedInt
        if batchedInt > 0 then
            stats.dcRightText = string.format("%d DC (Batch: %d)", dcInt, batchedInt)
        else
            stats.dcRightText = string.format("%d DC", dcInt)
        end
    end

    local view = getActiveView()
    if not view then
        stats.lastMemKB = collectgarbage("count")
        return
    end

    local minFps = stats.minFps > 0 and stats.minFps or stats.fps
    local maxFps = stats.maxFps > 0 and stats.maxFps or stats.fps
    local avgFps10 = math.floor(stats.avgFps * 10 + 0.5)
    if view._lastFps ~= fpsInt or view._lastAvg10 ~= avgFps10 or view._lastMinFps ~= minFps or view._lastMaxFps ~= maxFps then
        view._lastFps = fpsInt
        view._lastAvg10 = avgFps10
        view._lastMinFps = minFps
        view._lastMaxFps = maxFps
        view.fpsLabel:setText(
            string.format("FPS: %d  (Méd: %.1f | Min: %d / Máx: %d)", fpsInt, stats.avgFps, minFps, maxFps),
            false
        )
    end

    local frameMs100 = math.floor(stats.frameMs * 100 + 0.5)
    if view._lastFrameMs100 ~= frameMs100 then
        view._lastFrameMs100 = frameMs100
        view.frameMsLabel:setText(string.format("%.2f ms/frame", stats.frameMs), false)
    end

    local memKBInt = math.floor(stats.memKB + 0.5)
    if view._lastMemKBInt ~= memKBInt then
        view._lastMemKBInt = memKBInt
        if stats.memKB >= 1024 then
            view.memLabel:setText(string.format("Memória GC: %.2f MB (%d KB)", stats.memKB / 1024, memKBInt), false)
        else
            view.memLabel:setText(string.format("Memória GC: %.1f KB", stats.memKB), false)
        end
    end

    local peakKey = stats.peakKB >= 1024 and math.floor((stats.peakKB / 1024) * 100 + 0.5) or -math.floor(stats.peakKB + 0.5)
    if view._lastPeakKey ~= peakKey then
        view._lastPeakKey = peakKey
        if stats.peakKB >= 1024 then
            view.peakLabel:setText(string.format("Pico: %.2f MB", stats.peakKB / 1024), false)
        else
            view.peakLabel:setText(string.format("Pico: %.0f KB", stats.peakKB), false)
        end
    end

    local alloc10 = math.floor(stats.allocKBs * 10 + 0.5)
    if view._lastAlloc10 ~= alloc10 or view._lastGcRunning ~= stats.gcRunning then
        view._lastAlloc10 = alloc10
        local gcStateStr = stats.gcRunning and "Ativo" or "Pausado"
        view.allocLabel:setText(
            string.format("Taxa Aloc.: +%.1f KB/s  •  GC: %s", stats.allocKBs, gcStateStr),
            false
        )
    end

    local freed10 = math.floor(stats.lastFreedKB * 10 + 0.5)
    if view._lastGcCycles ~= stats.gcCycles or view._lastFreed10 ~= freed10 then
        view._lastGcCycles = stats.gcCycles
        view._lastFreed10 = freed10
        view.freedLabel:setText(
            string.format("Ciclos GC: %d (-%.1f KB)", stats.gcCycles, stats.lastFreedKB),
            false
        )
    end

    local avgDcInt = math.floor(stats.avgDrawCalls + 0.5)
    local maxDcInt = math.floor(stats.maxDrawCalls + 0.5)
    if view.drawCallsLabel and (view._lastDc ~= dcInt or view._lastAvgDc ~= avgDcInt or view._lastMaxDc ~= maxDcInt or view._lastBatchedDc ~= batchedInt) then
        view._lastDc = dcInt
        view._lastAvgDc = avgDcInt
        view._lastMaxDc = maxDcInt
        view._lastBatchedDc = batchedInt
        view.drawCallsLabel:setText(
            string.format("Draw Calls: %d  (Méd: %d | Pico: %d | Batch: %d)", dcInt, avgDcInt, maxDcInt, batchedInt),
            false
        )
    end

    local texMemKey = stats.textureMemoryKB >= 1024 and math.floor((stats.textureMemoryKB / 1024) * 100 + 0.5) or -math.floor(stats.textureMemoryKB + 0.5)
    if view.gpuInfoLabel and (view._lastTexMemKey ~= texMemKey or view._lastCanvasSwitches ~= stats.canvasSwitches or view._lastShaderSwitches ~= stats.shaderSwitches) then
        view._lastTexMemKey = texMemKey
        view._lastCanvasSwitches = stats.canvasSwitches
        view._lastShaderSwitches = stats.shaderSwitches
        view.gpuInfoLabel:setText(
            string.format("VRAM: %s • Cnv: %d / Shd: %d", formatMemShort(stats.textureMemoryKB), stats.canvasSwitches, stats.shaderSwitches),
            false
        )
    end

    if view.toolbar and view._lastGcRunning ~= stats.gcRunning then
        view._lastGcRunning = stats.gcRunning
        view.toolbar:setChecked("gc_toggle", stats.gcRunning)
        view.toolbar:setItemText("gc_toggle", stats.gcRunning and "GC: ON" or "GC: OFF")
    else
        view._lastGcRunning = stats.gcRunning
    end

    if view.canvas then
        view.canvas:redraw()
    end
    stats.lastMemKB = collectgarbage("count")
end

local function updateStackDetail(view)
    if not view or not view.profStackLabel then return end
    local tbl = view.profTable
    local sel = tbl and tbl.getSelectedRow and tbl:getSelectedRow() or nil
    if not sel or not sel.topStacks or #sel.topStacks == 0 then
        view.profStackLabel:setText("Selecione uma função na tabela para ver os principais call stacks.", false)
        return
    end
    local lines = {}
    local limit = math.min(3, #sel.topStacks)
    for i = 1, limit do
        local st = sel.topStacks[i]
        lines[#lines + 1] = string.format("%.1f%% (%d): %s", st.pct, st.samples, st.path)
    end
    view.profStackLabel:setText(table.concat(lines, "\n"), false)
end

local function refreshProfilerStatusOnly(view)
    view = view or getActiveView()
    if not view or not view.profStatusLabel then return end
    local st = CpuProfiler.getStatus()
    if st.running then
        if st.durationSec then
            view.profStatusLabel:setText(
                string.format("Gravando... %.1fs / %.1fs (%d amostras)", st.elapsedSec, st.durationSec, st.totalSamples),
                false
            )
        else
            view.profStatusLabel:setText(
                string.format("Gravando... %.1fs (%d amostras)", st.elapsedSec, st.totalSamples),
                false
            )
        end
    end
end

local function refreshProfilerView(view)
    view = view or getActiveView()
    if not view or not view.profStatusLabel then return end

    local st = CpuProfiler.getStatus()
    local res = CpuProfiler.getResults()

    if view.profToolbar then
        local running = st.running
        if view._lastProfRunning ~= running then
            view._lastProfRunning = running
            view.profToolbar:setChecked("prof_toggle", running)
            view.profToolbar:setItemText("prof_toggle", running and "Parar" or "Gravar")
        end
        view.profToolbar:setItemText("prof_interval", tostring(profIntervalMs) .. "ms")
    end

    if not st.available then
        view.profStatusLabel:setText("jit.profile indisponível neste runtime.", false)
    elseif st.running then
        if st.durationSec then
            view.profStatusLabel:setText(
                string.format("Gravando... %.1fs / %.1fs (%d amostras)", st.elapsedSec, st.durationSec, st.totalSamples),
                false
            )
        else
            view.profStatusLabel:setText(
                string.format("Gravando... %.1fs (%d amostras)", st.elapsedSec, st.totalSamples),
                false
            )
        end
    elseif res.totalSamples > 0 then
        view.profStatusLabel:setText(
            string.format("Concluído: %d amostras em %.2fs (%d funções)", res.totalSamples, res.elapsedSec or 0, #res.functions),
            false
        )
    else
        view.profStatusLabel:setText("Pronto. Clique em Gravar ou Capturar 3s.", false)
    end

    if view.profTable then
        view.profTable:setRows(res.functions or {})
    end
    if view.profVmCanvas then
        view.profVmCanvas:redraw()
    end
    updateStackDetail(view)
end

local function drawVmBreakdownBar(gfx, font, cw, ch, res)
    if cw <= 8 or ch <= 8 then return end
    local prevFont = gfx.getFont()
    if font then gfx.setFont(font) end

    local barH = 12
    local barY = 2
    gfx.setColor(0.11, 0.13, 0.17, 0.95)
    gfx.rectangle("fill", 0, barY, cw, barH, 3, 3)

    local total = res and res.totalSamples or 0
    local order = CpuProfiler.getVmMeta()
    if total > 0 and res.vmStates then
        local x = 0
        for _, code in ipairs(order) do
            local vm = res.vmStates[code]
            if vm and vm.samples > 0 then
                local segW = (vm.samples / total) * cw
                if segW > 0.5 then
                    local c = VM_COLORS[code] or { 0.6, 0.6, 0.6, 1.0 }
                    gfx.setColor(c[1], c[2], c[3], c[4])
                    gfx.rectangle("fill", x, barY, segW, barH)
                    x = x + segW
                end
            end
        end
    end

    gfx.setColor(0.28, 0.32, 0.40, 0.90)
    gfx.setLineWidth(1)
    gfx.rectangle("line", 0.5, barY + 0.5, cw - 1, barH - 1, 3, 3)

    -- Legend row below the bar
    local legY = barY + barH + 3
    local legX = 0
    for _, code in ipairs(order) do
        local vm = res and res.vmStates and res.vmStates[code]
        local pct = vm and vm.pct or 0
        if pct >= 0.1 or total == 0 then
            local c = VM_COLORS[code] or { 0.6, 0.6, 0.6, 1.0 }
            gfx.setColor(c[1], c[2], c[3], 1.0)
            gfx.rectangle("fill", legX, legY + 3, 7, 7, 1, 1)
            local label = string.format("%s %.0f%%", VM_SHORT_LABELS[code] or code, pct)
            gfx.setColor(0.16, 0.18, 0.22, 1.0)
            gfx.print(label, legX + 10, legY)
            legX = legX + (font and font:getWidth(label) or (#label * 6)) + 18
            if legX > cw - 40 then break end
        end
    end

    if prevFont then gfx.setFont(prevFont) end
    gfx.setColor(1, 1, 1, 1)
end

--- Update FPS and Garbage Collector metrics.
---@param dt number
function PerfMonitor.update(dt)
    ensureInitialized()
    dt = tonumber(dt) or 0

    local mem = collectgarbage("count")
    local deltaMem = mem - stats.lastMemKB
    if deltaMem > 0 then
        stats._accumAllocKB = stats._accumAllocKB + deltaMem
    elseif deltaMem < -1.0 then
        stats.gcCycles = stats.gcCycles + 1
        stats.lastFreedKB = -deltaMem
    end
    stats.lastMemKB = mem
    stats.memKB = mem
    stats.memMB = mem / 1024
    if mem > stats.peakKB then stats.peakKB = mem end
    if stats.minKB <= 0 or mem < stats.minKB then stats.minKB = mem end

    if dt > 0 then
        local curFps = (love and love.timer and love.timer.getFPS and love.timer.getFPS()) or 0
        if curFps <= 0 then
            curFps = math.floor((1 / dt) + 0.5)
        end
        stats.fps = curFps
        stats.frameMs = dt * 1000
        if stats.minFps <= 0 or curFps < stats.minFps then stats.minFps = curFps end
        if curFps > stats.maxFps then stats.maxFps = curFps end

        stats._accumTime = stats._accumTime + dt
        stats._accumFrames = stats._accumFrames + 1
        stats._accumDrawCalls = stats._accumDrawCalls + stats.drawCalls
        stats._sampleTimer = stats._sampleTimer + dt
        stats._labelTimer = stats._labelTimer + dt

        if stats._sampleTimer >= SAMPLE_INTERVAL then
            stats._sampleTimer = stats._sampleTimer % SAMPLE_INTERVAL
            pushHistory(stats.fpsHistory, stats.fps)
            pushHistory(stats.memHistory, stats.memKB)
            pushHistory(stats.drawCallsHistory, stats.drawCalls)
        end

        if stats._accumTime >= LABEL_INTERVAL then
            stats.avgFps = stats._accumFrames / stats._accumTime
            stats.allocKBs = stats._accumAllocKB / stats._accumTime
            stats.avgDrawCalls = stats._accumDrawCalls / math.max(1, stats._accumFrames)
            stats._accumTime = 0
            stats._accumFrames = 0
            stats._accumAllocKB = 0
            stats._accumDrawCalls = 0
        end

        if stats._labelTimer >= LABEL_INTERVAL then
            stats._labelTimer = 0
            refreshLabels()
        end
    else
        refreshLabels()
    end
end

--- Force an immediate full garbage collection cycle and record freed memory.
---@param notifyGui? GUI.Context
---@return number freedKB, number currentKB
function PerfMonitor.collectGarbage(notifyGui)
    ensureInitialized()
    local beforeKB = collectgarbage("count")
    collectgarbage("collect")
    local afterKB = collectgarbage("count")
    local freedKB = math.max(0, beforeKB - afterKB)

    stats.memKB = afterKB
    stats.memMB = afterKB / 1024
    stats.lastMemKB = afterKB
    if afterKB < stats.minKB or stats.minKB <= 0 then
        stats.minKB = afterKB
    end
    stats.gcCycles = stats.gcCycles + 1
    stats.lastFreedKB = freedKB
    pushHistory(stats.memHistory, afterKB)
    pushHistory(stats.fpsHistory, stats.fps)
    pushHistory(stats.drawCallsHistory, stats.drawCalls)
    refreshLabels()

    if notifyGui and notifyGui.toast then
        notifyGui:toast({
            text = string.format("Garbage Collector executado: -%.1f KB liberados (Atual: %s)", freedKB, formatMemShort(afterKB)),
            kind = "success",
        })
    end

    return freedKB, afterKB
end

--- Pause or resume automatic Lua Garbage Collector.
---@param running boolean
---@return boolean
function PerfMonitor.setGcRunning(running)
    ensureInitialized()
    if running then
        collectgarbage("restart")
        stats.gcRunning = true
    else
        collectgarbage("stop")
        stats.gcRunning = false
    end
    refreshLabels()
    return stats.gcRunning
end

--- Reset peak/min metrics and graph history.
function PerfMonitor.resetStats()
    ensureInitialized()
    local mem = collectgarbage("count")
    local curFps = (love and love.timer and love.timer.getFPS and love.timer.getFPS()) or stats.fps or 60
    if curFps <= 0 then curFps = 60 end

    stats.fps = curFps
    stats.avgFps = curFps
    stats.minFps = curFps
    stats.maxFps = curFps
    stats.memKB = mem
    stats.memMB = mem / 1024
    stats.peakKB = mem
    stats.minKB = mem
    stats.lastMemKB = mem
    stats.allocKBs = 0
    stats.gcCycles = 0
    stats.lastFreedKB = 0
    PerfMonitor.captureGpuStats()
    stats.avgDrawCalls = stats.drawCalls
    stats.minDrawCalls = stats.drawCalls
    stats.maxDrawCalls = stats.drawCalls
    stats._accumTime = 0
    stats._accumFrames = 0
    stats._accumAllocKB = 0
    stats._accumDrawCalls = 0
    stats.fpsHistory = { curFps, curFps }
    stats.memHistory = { mem, mem }
    stats.drawCallsHistory = { stats.drawCalls, stats.drawCalls }
    refreshLabels()
end

--- Format a single-line summary of current FPS and GC metrics.
---@return string
function PerfMonitor.formatSummary()
    ensureInitialized()
    local mem = collectgarbage("count")
    stats.memKB = mem
    stats.memMB = mem / 1024
    local gcState = checkGcRunning() and "ON" or "OFF"
    return string.format(
        "%d FPS (%.2f ms) | Draw Calls: %d (Pico: %d, Batch: %d, VRAM: %s) | GC: %s | Pico: %s | Aloc: +%.1f KB/s | Auto-GC: %s",
        stats.fps,
        stats.frameMs,
        stats.drawCalls,
        stats.maxDrawCalls,
        stats.batchedDrawCalls,
        formatMemShort(stats.textureMemoryKB),
        formatMem(stats.memKB),
        formatMemShort(stats.peakKB),
        stats.allocKBs,
        gcState
    )
end

--- Return current performance statistics table.
---@return table
function PerfMonitor.getStats()
    ensureInitialized()
    return stats
end

--- Return true if the floating performance window is currently open.
---@return boolean
function PerfMonitor.isOpen()
    local view = getActiveView()
    return view ~= nil and view.win.visible
end

--- Return the floating GUI.Window instance if open.
---@return GUI.Window|nil
function PerfMonitor.getWindow()
    local view = getActiveView()
    return view and view.win or nil
end

--- Close the floating performance monitor window if open.
function PerfMonitor.close()
    local view = getActiveView()
    if view then
        view.win:close()
        activeView = nil
    end
end

local function drawGraphBand(gfx, font, x, y, w, h, history, minVal, maxVal, refVal, lineColor, fillColor, titleText, rightText)
    -- Band background
    gfx.setColor(0.09, 0.10, 0.13, 0.95)
    gfx.rectangle("fill", x, y, w, h, 4, 4)

    -- Subtle horizontal grid lines
    gfx.setColor(0.20, 0.22, 0.28, 0.55)
    gfx.setLineWidth(1)
    gfx.line(x + 1, y + math.floor(h * 0.33), x + w - 1, y + math.floor(h * 0.33))
    gfx.line(x + 1, y + math.floor(h * 0.66), x + w - 1, y + math.floor(h * 0.66))

    local padTop = 16
    local padBottom = 4
    local plotH = math.max(8, h - padTop - padBottom)
    local plotY = y + padTop
    local range = math.max(0.001, maxVal - minVal)

    -- Reference line (e.g. 60 FPS)
    if refVal and refVal >= minVal and refVal <= maxVal then
        local normRef = (refVal - minVal) / range
        local refY = math.floor(plotY + plotH * (1 - normRef) + 0.5)
        gfx.setColor(0.45, 0.85, 0.55, 0.35)
        gfx.line(x + 2, refY, x + w - 2, refY)
    end

    -- Plot history polyline & area fill
    local count = #history
    if count >= 2 and w > 8 then
        local pts = graphPts
        local stepX = (w - 6) / math.max(1, MAX_HISTORY - 1)
        local startX = x + 3 + (MAX_HISTORY - count) * stepX
        local bottomY = plotY + plotH
        local nPts = count * 2
        local mesh = getGraphFillMesh(gfx)
        local fr, fg, fb = fillColor[1], fillColor[2], fillColor[3]
        local faTop = fillColor[4] or 0.24
        local faBot = faTop * 0.15

        for i = 1, count do
            local val = history[i]
            local clamped = math.max(minVal, math.min(maxVal, val))
            local norm = (clamped - minVal) / range
            local px = startX + (i - 1) * stepX
            local py = plotY + plotH * (1 - norm)
            local idx = (i - 1) * 2 + 1
            pts[idx] = px
            pts[idx + 1] = py
            if mesh then
                mesh:setVertex(idx, px, py, 0, 0, fr, fg, fb, faTop)
                mesh:setVertex(idx + 1, px, bottomY, 0, 0, fr, fg, fb, faBot)
            end
        end
        for i = nPts + 1, #pts do
            pts[i] = nil
        end

        -- Translucent area fill under curve via single Triangle Strip Mesh draw call
        if mesh then
            mesh:setDrawRange(1, nPts)
            gfx.setColor(1, 1, 1, 1)
            gfx.draw(mesh)
        end

        -- Curve line
        gfx.setColor(lineColor[1], lineColor[2], lineColor[3], lineColor[4] or 1)
        gfx.setLineWidth(1.6)
        gfx.line(pts)
        gfx.setLineWidth(1)
    end

    -- Border
    gfx.setColor(0.26, 0.29, 0.36, 0.85)
    gfx.rectangle("line", x, y, w, h, 4, 4)

    -- Header captions
    if font then
        gfx.setFont(font)
        gfx.setColor(0.85, 0.88, 0.94, 0.95)
        gfx.print(titleText or "", x + 6, y + 2)
        if rightText and rightText ~= "" then
            local tw = font:getWidth(rightText)
            gfx.setColor(lineColor[1], lineColor[2], lineColor[3], 1)
            gfx.print(rightText, x + w - tw - 6, y + 2)
        end
    end
end

--- Open (or focus) the floating Performance Monitor window (FPS & GC + CPU Profiler).
---@param gui GUI.Context
---@param opts? { x?: number, y?: number, w?: number, h?: number, tab?: "fps"|"cpu" }
---@return GUI.Window
function PerfMonitor.open(gui, opts)
    opts = opts or {}
    ensureInitialized()

    local existing = getActiveView()
    if existing then
        existing.win:setVisible(true)
        if existing.win.state == "minimized" then
            existing.win:restore()
        end
        existing.win:activate()
        if opts.tab == "cpu" and existing.tabs then
            existing.tabs:select(2)
        elseif opts.tab == "fps" and existing.tabs then
            existing.tabs:select(1)
        end
        refreshLabels()
        refreshProfilerView(existing)
        return existing.win
    end

    local screenW, screenH = 1280, 720
    if love and love.graphics and love.graphics.getDimensions then
        screenW, screenH = love.graphics.getDimensions()
    end

    local winW = opts.w or 470
    local winH = opts.h or 410
    local winX = opts.x or math.max(16, screenW - winW - 20)
    local winY = opts.y or 66

    local mgr = gui:getWindowManager()
    mgr:bringToFront()

    local win = gui:createWindow({
        title = "Monitor de Performance",
        icon = "chart_curve",
        x = winX,
        y = winY,
        w = winW,
        h = winH,
        minW = 340,
        minH = 290,
        dockable = false,
        alwaysOnTop = true,
        allWorkspaces = true,
        closable = true,
        minimizable = true,
        maximizable = true,
        resizable = true,
    })
    win:setLayout("flex", { direction = "column", gap = 0, padding = { top = 4, bottom = 6, left = 6, right = 6 } })

    local tabs = win:add(Tabs.new({
        layoutProps = { grow = 1 },
    }))

    -- Tab 1: FPS & GC
    local fpsTab = tabs:addTab("FPS & GC", Container.new({ transparent = true }), nil, "chart_curve")
    fpsTab:setLayout("flex", { direction = "column", gap = 5, padding = { top = 6, bottom = 2, left = 2, right = 2 } })

    local toolbar = fpsTab:add(Toolbar.new({
        h = 28,
        overflow = false,
        layoutProps = { height = 28, shrink = 0 },
        items = {
            {
                id = "gc_collect",
                text = "Coletar GC",
                icon = "bin_recycle",
                tooltip = "Executar collectgarbage('collect') agora",
                action = function()
                    PerfMonitor.collectGarbage(gui)
                end,
            },
            {
                id = "gc_toggle",
                text = stats.gcRunning and "GC: ON" or "GC: OFF",
                icon = "cog",
                toggle = true,
                checked = stats.gcRunning,
                tooltip = "Ativar / Pausar o Garbage Collector automático do Lua",
                action = function(item, bar)
                    local enabled = bar:isChecked(item.id)
                    PerfMonitor.setGcRunning(enabled)
                end,
            },
            { spacer = true },
            {
                id = "reset_stats",
                text = "Resetar",
                icon = "arrow_refresh",
                tooltip = "Resetar picos, mínimos e histórico do gráfico",
                action = function()
                    PerfMonitor.resetStats()
                end,
            },
        },
    }))

    local metricsBox = fpsTab:add(Container.new({
        transparent = true,
        layoutProps = { height = 83, shrink = 0 },
    }))
    metricsBox:setLayout("flex", { direction = "column", gap = 2 })

    -- Row 1: FPS & Frame Time
    local row1 = metricsBox:add(Container.new({
        transparent = true,
        layoutProps = { height = 19, shrink = 0 },
    }))
    row1:setLayout("flex", { direction = "row", gap = 4, align = "center" })

    local fpsLabel = row1:add(Label.new({
        text = "FPS: 60",
        style = { bold = true },
        layoutProps = { grow = 1, height = 19 },
    }))

    local frameMsLabel = row1:add(Label.new({
        text = "16.67 ms/frame",
        align = "right",
        layoutProps = { width = 105, height = 19 },
    }))

    -- Row 2: Lua Memory (GC) & Peak
    local row2 = metricsBox:add(Container.new({
        transparent = true,
        layoutProps = { height = 19, shrink = 0 },
    }))
    row2:setLayout("flex", { direction = "row", gap = 4, align = "center" })

    local memLabel = row2:add(Label.new({
        text = "Memória GC: 0 KB",
        layoutProps = { grow = 1, height = 19 },
    }))

    local peakLabel = row2:add(Label.new({
        text = "Pico: 0 KB",
        align = "right",
        layoutProps = { width = 105, height = 19 },
    }))

    -- Row 3: Allocation Rate & GC Cycles
    local row3 = metricsBox:add(Container.new({
        transparent = true,
        layoutProps = { height = 19, shrink = 0 },
    }))
    row3:setLayout("flex", { direction = "row", gap = 4, align = "center" })

    local allocLabel = row3:add(Label.new({
        text = "Taxa Aloc.: +0.0 KB/s  •  GC: Ativo",
        layoutProps = { grow = 1, height = 19 },
    }))

    local freedLabel = row3:add(Label.new({
        text = "Ciclos GC: 0 (-0.0 KB)",
        align = "right",
        layoutProps = { width = 130, height = 19 },
    }))

    -- Row 4: Draw Calls & GPU Stats
    local row4 = metricsBox:add(Container.new({
        transparent = true,
        layoutProps = { height = 19, shrink = 0 },
    }))
    row4:setLayout("flex", { direction = "row", gap = 4, align = "center" })

    local drawCallsLabel = row4:add(Label.new({
        text = "Draw Calls: 0  (Méd: 0 | Pico: 0 | Batch: 0)",
        layoutProps = { grow = 1, height = 19 },
    }))

    local gpuInfoLabel = row4:add(Label.new({
        text = "VRAM: 0 KB • Cnv: 0 / Shd: 0",
        align = "right",
        layoutProps = { width = 165, height = 19 },
    }))

    -- Real-time FPS, Draw Calls & GC Memory History Canvas
    local canvas = fpsTab:add(Canvas.new({
        clip = true,
        focusable = false,
        layoutProps = { grow = 1 },
    }))

    canvas.onDraw = function(_, r, cw, ch)
        if cw <= 4 or ch <= 4 then return end
        local gfx = love.graphics
        local font = r and r.getFont and r:getFont(11) or gfx.getFont()
        local prevFont = gfx.getFont()

        local gap = 4
        local usableH = math.max(12, ch - gap * 2)
        local topH = math.floor(usableH / 3)
        local midH = math.floor((usableH - topH) * 0.5)
        local botH = usableH - topH - midH

        -- 1. Top Band: FPS History
        local maxFpsScale = math.max(70, (stats.maxFps or 60) + 10)
        local fpsColor, fpsFill
        if stats.fps >= 55 then
            fpsColor, fpsFill = FPS_COLOR_GOOD, FPS_FILL_GOOD
        elseif stats.fps >= 30 then
            fpsColor, fpsFill = FPS_COLOR_WARN, FPS_FILL_WARN
        else
            fpsColor, fpsFill = FPS_COLOR_BAD, FPS_FILL_BAD
        end
        drawGraphBand(
            gfx,
            font,
            0,
            0,
            cw,
            topH,
            stats.fpsHistory,
            0,
            maxFpsScale,
            60,
            fpsColor,
            fpsFill,
            "Histórico FPS (Ref: 60)",
            stats.fpsRightText
        )

        -- 2. Middle Band: Draw Calls History
        local maxDcScale = math.max(20, math.ceil((stats.maxDrawCalls or 10) * 1.25))
        drawGraphBand(
            gfx,
            font,
            0,
            topH + gap,
            cw,
            midH,
            stats.drawCallsHistory,
            0,
            maxDcScale,
            nil,
            DC_COLOR,
            DC_FILL,
            "Draw Calls / GPU",
            stats.dcRightText
        )

        -- 3. Bottom Band: GC Memory History
        local minMem = math.max(0, (stats.minKB or 0) * 0.85)
        local maxMem = math.max(minMem + 64, (stats.peakKB or 1024) * 1.10)
        drawGraphBand(
            gfx,
            font,
            0,
            topH + midH + gap * 2,
            cw,
            botH,
            stats.memHistory,
            minMem,
            maxMem,
            nil,
            GC_COLOR,
            GC_FILL,
            "Memória Lua / Garbage Collector",
            stats.memRightText
        )

        if prevFont then
            gfx.setFont(prevFont)
        end
        gfx.setColor(1, 1, 1, 1)
    end

    -- Tab 2: CPU Profiler (LuaJIT jit.profile)
    local cpuTab = tabs:addTab("CPU Profiler", Container.new({ transparent = true }), nil, "cog")
    cpuTab:setLayout("flex", { direction = "column", gap = 5, padding = { top = 6, bottom = 2, left = 2, right = 2 } })

    local profToolbar = cpuTab:add(Toolbar.new({
        h = 28,
        overflow = false,
        layoutProps = { height = 28, shrink = 0 },
        items = {
            {
                id = "prof_toggle",
                text = CpuProfiler.isRunning() and "Parar" or "Gravar",
                icon = "control_play_blue",
                toggle = true,
                checked = CpuProfiler.isRunning(),
                tooltip = "Iniciar ou parar amostragem contínua de CPU",
                action = function()
                    if CpuProfiler.isRunning() then
                        CpuProfiler.stop()
                    else
                        local okStart, err = CpuProfiler.start({ intervalMs = profIntervalMs })
                        if not okStart and gui and gui.toast then
                            gui:toast({ text = err or "Erro ao iniciar profiler", kind = "error" })
                        end
                    end
                    refreshProfilerView()
                end,
            },
            {
                id = "prof_capture3s",
                text = "Capturar 3s",
                icon = "time",
                tooltip = "Gravar amostras por 3 segundos e exibir ranking",
                action = function()
                    local okStart, err = CpuProfiler.start({ intervalMs = profIntervalMs, durationSec = 3 })
                    if not okStart and gui and gui.toast then
                        gui:toast({ text = err or "Erro ao iniciar profiler", kind = "error" })
                    end
                    refreshProfilerView()
                end,
            },
            {
                id = "prof_interval",
                text = tostring(profIntervalMs) .. "ms",
                icon = "cog",
                tooltip = "Alternar intervalo de amostragem (1ms / 5ms)",
                action = function()
                    profIntervalMs = (profIntervalMs == 1) and 5 or 1
                    refreshProfilerView()
                end,
            },
            { spacer = true },
            {
                id = "prof_copy",
                text = "Copiar",
                icon = "page_copy",
                tooltip = "Copiar relatório do CPU Profiler para a área de transferência",
                action = function()
                    if love and love.system and love.system.setClipboardText then
                        love.system.setClipboardText(CpuProfiler.formatTextReport(25))
                        if gui and gui.toast then
                            gui:toast({ text = "Relatório copiado!", kind = "info" })
                        end
                    end
                end,
            },
            {
                id = "prof_clear",
                text = "Limpar",
                icon = "arrow_refresh",
                tooltip = "Limpar amostras coletadas",
                action = function()
                    if CpuProfiler.isRunning() then
                        CpuProfiler.stop()
                    end
                    CpuProfiler.clear()
                    refreshProfilerView()
                end,
            },
        },
    }))

    local profStatusLabel = cpuTab:add(Label.new({
        text = "Pronto. Clique em Gravar ou Capturar 3s.",
        layoutProps = { height = 18, shrink = 0 },
    }))

    local profVmCanvas = cpuTab:add(Canvas.new({
        clip = true,
        focusable = false,
        layoutProps = { height = 32, shrink = 0 },
    }))
    profVmCanvas.onDraw = function(_, r, cw, ch)
        local gfx = love.graphics
        local font = r and r.getFont and r:getFont(10) or gfx.getFont()
        drawVmBreakdownBar(gfx, font, cw, ch, CpuProfiler.getResults())
    end

    local profTable = cpuTab:add(Table.new({
        layoutProps = { grow = 1 },
        rowHeight = 20,
        columns = {
            { title = "Função", key = "name", width = 135, sortable = true },
            { title = "Local", key = "location", sortable = true },
            {
                title = "Self %",
                key = "selfPct",
                width = 56,
                align = "right",
                sortable = true,
                format = function(v)
                    return string.format("%.1f%%", tonumber(v) or 0)
                end,
            },
            {
                title = "Tot %",
                key = "totalPct",
                width = 54,
                align = "right",
                sortable = true,
                format = function(v)
                    return string.format("%.1f%%", tonumber(v) or 0)
                end,
            },
            { title = "Amost.", key = "selfSamples", width = 54, align = "right", sortable = true },
            { title = "VM", key = "vm", width = 34, align = "center", sortable = true },
        },
        rows = {},
    }))

    local profStackLabel = cpuTab:add(Label.new({
        text = "Selecione uma função na tabela para ver os principais call stacks.",
        wrap = true,
        layoutProps = { height = 46, shrink = 0 },
    }))

    profTable:on("change", function()
        updateStackDetail(activeView)
    end)

    win.updateSelf = function(_, dt)
        PerfMonitor.update(dt)
        local didUpdate, didFinish = CpuProfiler.update(dt)
        if didUpdate then
            refreshProfilerView(activeView)
        elseif CpuProfiler.isRunning() then
            refreshProfilerStatusOnly(activeView)
        end
        if didFinish and gui and gui.toast then
            local st = CpuProfiler.getStatus()
            gui:toast({ text = string.format("CPU Profile concluído (%d amostras)", st.totalSamples), kind = "info" })
        end
    end

    activeView = {
        win = win,
        tabs = tabs,
        toolbar = toolbar,
        fpsLabel = fpsLabel,
        frameMsLabel = frameMsLabel,
        memLabel = memLabel,
        peakLabel = peakLabel,
        allocLabel = allocLabel,
        freedLabel = freedLabel,
        drawCallsLabel = drawCallsLabel,
        gpuInfoLabel = gpuInfoLabel,
        canvas = canvas,
        profToolbar = profToolbar,
        profStatusLabel = profStatusLabel,
        profVmCanvas = profVmCanvas,
        profTable = profTable,
        profStackLabel = profStackLabel,
    }

    win:on("close", function()
        if CpuProfiler.isRunning() then
            CpuProfiler.stop()
        end
        activeView = nil
    end)

    if opts.tab == "cpu" then
        tabs:select(2)
    end

    refreshLabels()
    refreshProfilerView(activeView)
    return win
end

--- Refresh the CPU Profiler UI if the window is currently open.
function PerfMonitor.refreshProfiler()
    refreshProfilerView(getActiveView())
end

--- Toggle the floating FPS & Garbage Collector window.
---@param gui GUI.Context
---@param opts? table
---@return boolean isOpenNow
function PerfMonitor.toggle(gui, opts)
    local view = getActiveView()
    if view and view.win.visible then
        PerfMonitor.close()
        return false
    end
    PerfMonitor.open(gui, opts)
    return true
end

return PerfMonitor
