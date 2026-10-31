-- Estatísticas de desempenho: FPS, tempo de quadro, memória do Lua (GC) e taxa de alocação.
--
--   local stats = Stats.new()      -- opcional: { interval = 0.5 } (janela de média, em segundos)
--   stats:tick(dt)                 -- uma vez por quadro (love.update)
--   stats.fps, stats.frameMs       -- médias da última janela
--   stats.memKB                    -- collectgarbage("count"), atualizado a cada tick
--   stats.allocKBs                 -- alocação aproximada (KB/s) na última janela
--   stats:format()                 -- "60 FPS · 16.7 ms · 12.3 MB · +340 KB/s"
--
--- A taxa de alocação soma só os aumentos de memória entre quadros: quando o coletor roda no
--- meio de um quadro, o que ele liberou não é descontado nem contado, então é um piso, não exato.
---Estatísticas de desempenho (FPS, tempo de quadro, memória do Lua e alocação).
---@class GUI.Stats
---@field fps number
---@field frameMs number
---@field memKB number
---@field allocKBs number
---@field interval number   # segundos de cada janela de média
local Stats = {}
Stats.__index = Stats

---@param opts? { interval?: number }
---@return GUI.Stats
function Stats.new(opts)
    return setmetatable({
        interval = opts and opts.interval or 0.5,
        fps = 0, frameMs = 0,
        memKB = collectgarbage("count"), allocKBs = 0,
        _time = 0, _frames = 0, _alloc = 0, _last = collectgarbage("count"),
    }, Stats)
end

---@param dt number
function Stats:tick(dt)
    local mem = collectgarbage("count")
    local grew = mem - self._last
    if grew > 0 then self._alloc = self._alloc + grew end
    self._last = mem
    self.memKB = mem

    self._time = self._time + dt
    self._frames = self._frames + 1
    if self._time >= self.interval then
        self.fps = self._frames / self._time
        self.frameMs = self._time / self._frames * 1000
        self.allocKBs = self._alloc / self._time
        self._time, self._frames, self._alloc = 0, 0, 0
    end
end

---@return string
function Stats:format()
    local mem = self.memKB
    local memText = mem >= 1024 and ("%.1f MB"):format(mem / 1024) or ("%d KB"):format(mem)
    if self.fps == 0 then return ("-- FPS · -- ms · %s · +-- KB/s"):format(memText) end -- janela ainda aberta
    return ("%d FPS · %.1f ms · %s · +%d KB/s"):format(self.fps + 0.5, self.frameMs, memText, self.allocKBs)
end

return Stats
