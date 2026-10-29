-- Contexto da GUI: dono da raiz da árvore e do ciclo update -> layout -> draw.
local prefix = (...):match("^(.*)%.[^.]+$")
local Element = require(prefix .. ".element")

local Context = {}
Context.__index = Context

function Context.new(opts)
    opts = opts or {}
    local w, h = opts.width, opts.height
    if (not w or not h) and love and love.graphics then
        local lw, lh = love.graphics.getDimensions()
        w, h = w or lw, h or lh
    end

    local self = setmetatable({
        needsLayout = true,
        theme = opts.theme,
    }, Context)
    self.root = Element.new({ name = "root", w = w or 0, h = h or 0 })
    self.root.ctx = self
    return self
end

function Context:resize(w, h)
    self.root:setSize(w, h)
end

function Context:add(child, index)
    return self.root:add(child, index)
end

function Context:update(dt)
    self.root:update(dt)
    self:layout()
end

-- Recalcula apenas se algo foi invalidado.
function Context:layout()
    if not self.needsLayout then return end
    self.needsLayout = false
    self.root:layout()
end

function Context:draw()
    self.root:draw()
end

function Context:destroy()
    self.root:destroy()
end

return Context
