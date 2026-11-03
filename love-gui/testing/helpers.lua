---@diagnostic disable
-- Utilities shared by the widget suites: fake love.graphics, context and clicks.
local GUI = require("love-gui")
local Renderer = require("love-gui.render.renderer")

local H = {}
local unpack = table.unpack or unpack

-- Minimal love.graphics substitute: fonts with width = 10 px per character, height 10.
function H.fakeGfx()
    local g = { calls = {}, color = { 1, 1, 1, 1 }, lineWidth = 1, scissor = nil, font = { name = "default" } }
    local function log(name, ...) g.calls[#g.calls + 1] = { name, ... } end
    function g.getColor() return unpack(g.color) end
    function g.setColor(r, gg, b, a) g.color = { r, gg, b, a } end
    function g.getLineWidth() return g.lineWidth end
    function g.setLineWidth(w) g.lineWidth = w end
    function g.getFont() return g.font end
    function g.getShader() return g.shader end
    function g.setShader(s) g.shader = s end
    function g.setFont(f) g.font = f end
    function g.getScissor() if g.scissor then return unpack(g.scissor) end end
    function g.setScissor(x, y, w, h) g.scissor = x and { x, y, w, h } or nil end
    function g.rectangle(...) log("rectangle", ...) end
    function g.line(...) log("line", ...) end
    function g.circle(...) log("circle", ...) end
    function g.polygon(...) log("polygon", ...) end
    function g.arc(...) log("arc", ...) end
    function g.print(...) log("print", ...) end
    function g.printf(...) log("printf", ...) end
    function g.draw(...) log("draw", ...) end
    function g.newFont()
        return {
            getWidth = function(_, s) return #s * 10 end,
            getHeight = function() return 10 end,
            getBaseline = function() return 8 end,
            getLineHeight = function() return 1 end,
            setFallbacks = function(self, ...) self.fallbacks = { ... } end,
            getWrap = function(_, s, limit)
                local per = math.max(1, math.floor(limit / 10))
                local lines = {}
                for i = 1, math.max(1, #s), per do lines[#lines + 1] = s:sub(i, i + per - 1) end
                return math.min(#s, per) * 10, lines
            end,
        }
    end
    return g
end

function H.newCtx(opts)
    opts = opts or {}
    local g = H.fakeGfx()
    local ctx = GUI.new({ width = opts.width or 400, height = opts.height or 300, theme = opts.theme,
        renderer = Renderer.new({ graphics = g }) })
    return ctx, g
end

function H.counter(el, type)
    local c = { n = 0 }
    el:on(type, function(ev) c.n = c.n + 1; c.last = ev end)
    return c
end

function H.click(ctx, x, y, presses)
    ctx:mousemoved(x, y, 0, 0)
    ctx:mousepressed(x, y, 1, false, presses or 1)
    ctx:mousereleased(x, y, 1, false, presses or 1)
end

-- How many gfx calls with that name were recorded.
function H.countCalls(g, name)
    local n = 0
    for _, c in ipairs(g.calls) do if c[1] == name then n = n + 1 end end
    return n
end

-- Names from `base` plus the packages with art outside the repository (cs2d) that are
-- installed on this computer: without the files, those themes do not show up in `Theme.list()`.
function H.themesWithPacks(base)
    local names = { unpack(base) }
    local listed = {}
    for _, n in ipairs(GUI.Theme.list()) do listed[n] = true end
    for _, pack in ipairs({ "cs2d" }) do
        if listed[pack] then names[#names + 1] = pack end
    end
    return names
end

return H
