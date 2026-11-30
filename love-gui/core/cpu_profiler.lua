-- LuaJIT Sampling CPU Profiler wrapper for RPG Engine
-- Uses the built-in C module `jit.profile` (available in LÖVE2D desktop builds).
local okProfile, jitProfile = pcall(require, "jit.profile")

local CpuProfiler = {}

local DEFAULT_INTERVAL_MS = 1
local DEFAULT_DEPTH = 8
local LIVE_REFRESH_INTERVAL = 1.0

local state = {
    running = false,
    intervalMs = DEFAULT_INTERVAL_MS,
    depth = DEFAULT_DEPTH,
    durationSec = nil,
    elapsedSec = 0,
    liveRefreshAccum = 0,
    dirty = false,
    totalSamples = 0,
    rawStacks = {}, -- [vmstate .. "\0" .. stackStr] = count
    vmCounts = {},  -- [vmstate] = count
    results = nil,
}

local VM_ORDER = { "N", "C", "G", "I", "J" }
local VM_LABELS = {
    N = "Native (JIT)",
    C = "C / LÖVE",
    G = "Garbage Collector",
    I = "Interpretado",
    J = "Compilador JIT",
}

--- Check whether LuaJIT's `jit.profile` module is available.
---@return boolean
function CpuProfiler.isAvailable()
    return okProfile and jitProfile ~= nil
end

--- Return whether the profiler is currently recording samples.
---@return boolean
function CpuProfiler.isRunning()
    return state.running
end

--- Return metadata about the current profiler session.
---@return table
function CpuProfiler.getStatus()
    return {
        available = CpuProfiler.isAvailable(),
        running = state.running,
        intervalMs = state.intervalMs,
        durationSec = state.durationSec,
        elapsedSec = state.elapsedSec,
        totalSamples = state.totalSamples,
        hasResults = state.totalSamples > 0,
    }
end

--- Return human-readable VM state metadata.
---@return string[] order, table<string, string> labels
function CpuProfiler.getVmMeta()
    return VM_ORDER, VM_LABELS
end

--- Parse a single frame line produced by `dumpstack(thread, "f\tl\n", depth)`.
---@param line string
---@return string name, string location
local function parseFrameLine(line)
    local name, loc = line:match("^(.-)\t(.*)$")
    if not name then
        name = line
        loc = ""
    end
    if name == "" then
        name = "[anonymous]"
    end
    if loc == "" then
        loc = "[C]"
    end
    return name, loc
end

--- Aggregate raw stack samples into structured VM breakdown and function rankings.
---@return table
local function rebuildResults()
    local total = state.totalSamples
    local vmStates = {}
    for _, code in ipairs(VM_ORDER) do
        local cnt = state.vmCounts[code] or 0
        vmStates[code] = {
            code = code,
            label = VM_LABELS[code] or code,
            samples = cnt,
            pct = total > 0 and (cnt * 100 / total) or 0,
        }
    end
    for code, cnt in pairs(state.vmCounts) do
        if not vmStates[code] then
            vmStates[code] = {
                code = code,
                label = VM_LABELS[code] or code,
                samples = cnt,
                pct = total > 0 and (cnt * 100 / total) or 0,
            }
        end
    end

    local fnMap = {}
    for rawKey, count in pairs(state.rawStacks) do
        local sep = rawKey:find("\0", 1, true)
        local vm = sep and rawKey:sub(1, sep - 1) or "?"
        local stackStr = sep and rawKey:sub(sep + 1) or rawKey

        local seenInStack = {}
        local stackParts = {}
        local frameIdx = 0

        for line in stackStr:gmatch("[^\n]+") do
            frameIdx = frameIdx + 1
            local name, loc = parseFrameLine(line)
            local fnKey = name .. "\0" .. loc
            stackParts[#stackParts + 1] = name .. " (" .. loc .. ")"

            local entry = fnMap[fnKey]
            if not entry then
                entry = {
                    key = fnKey,
                    name = name,
                    location = loc,
                    selfSamples = 0,
                    totalSamples = 0,
                    vmCounts = {},
                    stacks = {},
                }
                fnMap[fnKey] = entry
            end

            if frameIdx == 1 then
                entry.selfSamples = entry.selfSamples + count
                entry.vmCounts[vm] = (entry.vmCounts[vm] or 0) + count
            end

            if not seenInStack[fnKey] then
                seenInStack[fnKey] = true
                entry.totalSamples = entry.totalSamples + count
            end
        end

        -- Attach full call path to the top-of-stack function
        if frameIdx >= 1 then
            local firstLine = stackStr:match("^([^\n]+)")
            if firstLine then
                local topName, topLoc = parseFrameLine(firstLine)
                local topEntry = fnMap[topName .. "\0" .. topLoc]
                if topEntry then
                    local pathStr = table.concat(stackParts, "  <-  ")
                    topEntry.stacks[pathStr] = (topEntry.stacks[pathStr] or 0) + count
                end
            end
        end
    end

    local functions = {}
    for _, entry in pairs(fnMap) do
        local topVm = "N"
        local topVmCnt = -1
        for vm, cnt in pairs(entry.vmCounts) do
            if cnt > topVmCnt then
                topVmCnt = cnt
                topVm = vm
            end
        end
        if topVmCnt < 0 then
            topVm = "-"
        end

        local topStacks = {}
        for pathStr, cnt in pairs(entry.stacks) do
            topStacks[#topStacks + 1] = {
                path = pathStr,
                samples = cnt,
                pct = total > 0 and (cnt * 100 / total) or 0,
            }
        end
        table.sort(topStacks, function(a, b)
            return a.samples > b.samples
        end)
        while #topStacks > 5 do
            table.remove(topStacks)
        end

        functions[#functions + 1] = {
            key = entry.key,
            name = entry.name,
            location = entry.location,
            selfSamples = entry.selfSamples,
            selfPct = total > 0 and (entry.selfSamples * 100 / total) or 0,
            totalSamples = entry.totalSamples,
            totalPct = total > 0 and (entry.totalSamples * 100 / total) or 0,
            vm = topVm,
            topStacks = topStacks,
        }
    end

    table.sort(functions, function(a, b)
        if a.selfSamples ~= b.selfSamples then
            return a.selfSamples > b.selfSamples
        end
        if a.totalSamples ~= b.totalSamples then
            return a.totalSamples > b.totalSamples
        end
        return a.name < b.name
    end)

    state.results = {
        totalSamples = total,
        elapsedSec = state.elapsedSec,
        intervalMs = state.intervalMs,
        vmStates = vmStates,
        functions = functions,
    }
    state.dirty = false
    return state.results
end

--- Clear all collected samples and results.
function CpuProfiler.clear()
    state.rawStacks = {}
    state.vmCounts = {}
    state.totalSamples = 0
    state.elapsedSec = 0
    state.liveRefreshAccum = 0
    state.dirty = false
    state.results = nil
end

--- Start sampling CPU profile.
---@param opts? { intervalMs?: number, durationSec?: number|nil, depth?: number, keepExisting?: boolean }
---@return boolean started, string? err
function CpuProfiler.start(opts)
    if not CpuProfiler.isAvailable() then
        return false, "jit.profile indisponível neste runtime."
    end
    if state.running then
        CpuProfiler.stop()
    end

    opts = opts or {}
    if not opts.keepExisting then
        CpuProfiler.clear()
    end

    local intervalMs = math.max(1, math.floor(tonumber(opts.intervalMs) or DEFAULT_INTERVAL_MS))
    local depth = math.max(1, math.min(32, math.floor(tonumber(opts.depth) or DEFAULT_DEPTH)))
    local durationSec = tonumber(opts.durationSec)
    if durationSec and durationSec <= 0 then
        durationSec = nil
    end

    state.intervalMs = intervalMs
    state.depth = depth
    state.durationSec = durationSec
    state.elapsedSec = 0
    state.liveRefreshAccum = 0
    state.running = true
    state.dirty = false

    local rawStacks = state.rawStacks
    local vmCounts = state.vmCounts
    local mode = "fi" .. tostring(intervalMs)

    jitProfile.start(mode, function(thread, count, vmstate)
        local stack = jitProfile.dumpstack(thread, "f\tl\n", depth)
        local key = vmstate .. "\0" .. stack
        rawStacks[key] = (rawStacks[key] or 0) + count
        vmCounts[vmstate] = (vmCounts[vmstate] or 0) + count
        state.totalSamples = state.totalSamples + count
        state.dirty = true
    end)

    return true
end

--- Stop sampling and return aggregated results.
---@return table|nil results
function CpuProfiler.stop()
    if not state.running then
        return state.results
    end
    if okProfile and jitProfile then
        jitProfile.stop()
    end
    state.running = false
    state.durationSec = nil
    return rebuildResults()
end

--- Advance profiler timers; automatically stops timed captures and refreshes live results.
---@param dt number
---@return boolean didUpdateResults, boolean didFinishTimedCapture
function CpuProfiler.update(dt)
    if not state.running then
        return false, false
    end
    dt = tonumber(dt) or 0
    if dt > 0 then
        state.elapsedSec = state.elapsedSec + dt
        state.liveRefreshAccum = state.liveRefreshAccum + dt
    end

    if state.durationSec and state.elapsedSec >= state.durationSec then
        CpuProfiler.stop()
        return true, true
    end

    if state.dirty and state.liveRefreshAccum >= LIVE_REFRESH_INTERVAL then
        state.liveRefreshAccum = 0
        rebuildResults()
        return true, false
    end

    return false, false
end

local EMPTY_RESULTS = {
    totalSamples = 0,
    elapsedSec = 0,
    intervalMs = DEFAULT_INTERVAL_MS,
    vmStates = {},
    functions = {},
}

--- Return the latest aggregated results without forcing a mid-frame rebuild while recording.
---@param forceRebuild? boolean
---@return table
function CpuProfiler.getResults(forceRebuild)
    if forceRebuild or (not state.running and (state.dirty or not state.results)) then
        return rebuildResults()
    end
    return state.results or EMPTY_RESULTS
end

--- Format a human-readable text summary for console or clipboard.
---@param limit? integer
---@return string
function CpuProfiler.formatTextReport(limit)
    local res = CpuProfiler.getResults()
    limit = math.max(1, math.floor(tonumber(limit) or 15))

    if res.totalSamples <= 0 then
        return string.format("CPU Profiler: nenhuma amostra coletada (%.2fs).", res.elapsedSec or 0)
    end

    local lines = {}
    lines[#lines + 1] = string.format(
        "=== CPU Profiler (%d amostras em %.2fs | intervalo: %dms) ===",
        res.totalSamples,
        res.elapsedSec or 0,
        res.intervalMs or DEFAULT_INTERVAL_MS
    )

    local vmParts = {}
    for _, code in ipairs(VM_ORDER) do
        local vm = res.vmStates[code]
        if vm and vm.samples > 0 then
            vmParts[#vmParts + 1] = string.format("%s: %.1f%% (%d)", vm.label, vm.pct, vm.samples)
        end
    end
    if #vmParts > 0 then
        lines[#lines + 1] = "VM States: " .. table.concat(vmParts, " | ")
    end

    lines[#lines + 1] = string.format("%-6s %-6s %-7s %-4s %-28s %s", "Self%", "Tot%", "Amost.", "VM", "Funcao", "Local")
    local count = math.min(limit, #res.functions)
    for i = 1, count do
        local fn = res.functions[i]
        lines[#lines + 1] = string.format(
            "%5.1f%% %5.1f%% %7d %-4s %-28s %s",
            fn.selfPct,
            fn.totalPct,
            fn.selfSamples,
            fn.vm,
            fn.name:sub(1, 28),
            fn.location
        )
    end

    return table.concat(lines, "\n")
end

return CpuProfiler
