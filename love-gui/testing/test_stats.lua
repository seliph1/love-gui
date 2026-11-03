---@diagnostic disable
-- render/stats.lua: FPS, frame time, memory and allocation.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")
local Stats = require("love-gui.render.stats")

local T = {}

T["stats: FPS e tempo de quadro são a média da janela"] = function()
    local s = Stats.new({ interval = 0.5 })
    for _ = 1, 31 do s:tick(1 / 60) end -- goes past 0.5 s and closes the window
    A.truthy(math.abs(s.fps - 60) < 0.01, "fps " .. s.fps)
    A.truthy(math.abs(s.frameMs - 1000 / 60) < 0.01)
end

T["stats: sem janela fechada os valores ficam em zero"] = function()
    local s = Stats.new({ interval = 1 })
    s:tick(0.1)
    A.eq(s.fps, 0)
    A.truthy(s.memKB > 0, "memória lida a cada tick")
end

T["stats: alocação soma só aumentos de memória"] = function()
    collectgarbage("collect")
    local s = Stats.new({ interval = 0.1 })
    local keep = {}
    for i = 1, 2000 do keep[i] = { i } end -- allocates a lot between two ticks
    s:tick(0.1)
    A.truthy(s.allocKBs > 0, "alocação detectada")
    A.truthy(#keep == 2000)
end

T["stats: format traz FPS, ms, memória e KB/s"] = function()
    local s = Stats.new()
    s.fps, s.frameMs, s.memKB, s.allocKBs = 59.6, 16.8, 2048, 120
    A.eq(s:format(), "60 FPS · 16.8 ms · 2.0 MB · +120 KB/s")
    s.memKB = 512
    A.truthy(s:format():find("512 KB", 1, true))
end

T["debug: o painel mostra as estatísticas quando stats está ligado"] = function()
    local ctx, g = H.newCtx({ width = 400, height = 300 })
    ctx:setDebug(true)
    for _ = 1, 40 do ctx:update(1 / 60) end
    A.truthy(ctx.debugStats, "estatísticas criadas com o debug ligado")
    local seen
    local r = ctx:getRenderer()
    local print0 = r.print
    r.print = function(self, str, ...)
        if type(str) == "string" and str:find("FPS", 1, true) then seen = str end
        return print0(self, str, ...)
    end
    ctx:draw()
    A.truthy(seen, "linha de FPS desenhada")

    ctx:setDebug({ stats = false })
    ctx.debugStats = nil
    ctx:update(1 / 60)
    A.falsy(ctx.debugStats, "stats desligado não mede")
    A.truthy(g)
end

return T
