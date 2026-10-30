-- Contexto da GUI: dono da raiz da árvore e do ciclo update -> layout -> draw.
local prefix = (...):match("^(.*)%.[^.]+$")
local Element = require(prefix .. ".element")
local Focus = require(prefix .. ".focus")
local Input = require(prefix .. ".input")
local base = prefix:gsub("%.core$", "")
local Renderer = require(base .. ".render.renderer")
local Theme = require(base .. ".render.theme")
local Animation = require(base .. ".render.animation")
local Keyboard = require(base .. ".accessibility.keyboard")
local Debug = require(base .. ".render.debug")
local Stats = require(base .. ".render.stats")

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
        theme = Theme.resolve(opts.theme or "dark"), -- nome, definição ou Theme
        renderer = opts.renderer, -- criado sob demanda no primeiro draw
    }, Context)
    self.root = Element.new({ name = "root", w = w or 0, h = h or 0, hittable = false })
    self.root.ctx = self
    self.animator = Animation.new()
    self.focus = Focus.new(self)
    self.input = Input.new(self)
    self.keyboard = Keyboard.new(self)
    return self
end

-- Encaminhamento dos callbacks do LÖVE (ver core/input.lua).
function Context:mousemoved(...) return self.input:mousemoved(...) end
function Context:mousepressed(...) return self.input:mousepressed(...) end
function Context:mousereleased(...) return self.input:mousereleased(...) end
function Context:wheelmoved(...) return self.input:wheelmoved(...) end
function Context:keypressed(...) return self.input:keypressed(...) end
function Context:keyreleased(...) return self.input:keyreleased(...) end
function Context:textinput(...) return self.input:textinput(...) end

function Context:hitTest(x, y)
    return self.input:hitTest(x, y)
end

function Context:resize(w, h)
    self.root:setSize(w, h)
end

-- Troca o tema (nome registrado, definição ou Theme). Os elementos são relayoutados e
-- recebem `onThemeChanged(theme)` (se definido), para descartar caches dependentes do tema.
function Context:setTheme(theme)
    theme = Theme.resolve(theme)
    if theme == self.theme then return theme end
    self.theme = theme
    local function visit(el)
        el._layoutDirty = true -- métricas podem mudar tamanhos; preserva o invariante filho⇒pai
        if el.onThemeChanged then el:onThemeChanged(theme) end
        for _, child in ipairs(el.children) do visit(child) end
    end
    visit(self.root)
    self.needsLayout = true
    return theme
end

function Context:add(child, index)
    return self.root:add(child, index)
end

-- Gerenciador de janelas (criado no primeiro uso, acima dos filhos atuais da raiz).
function Context:getWindowManager()
    local m = self.windowManager
    if not m then
        m = require(base .. ".window.manager").new({
            name = "windows", w = self.root.w, h = self.root.h,
        })
        self.root:add(m)
        self.windowManager = m
    end
    return m
end

-- Atalho para ctx:getWindowManager():createWindow(props).
function Context:createWindow(props)
    return self:getWindowManager():createWindow(props)
end

-- Anima campos numéricos/cores de `target` (ver render/animation.lua). Retorna o Tween.
function Context:animate(target, props, opts)
    return self.animator:to(target, props, opts)
end

-- Ordem do quadro: entrada -> update dos elementos -> animações -> layout -> (draw).
-- As animações rodam antes do layout para que mudanças de geometria valham no mesmo quadro.
function Context:update(dt)
    if self.debugOptions and self.debugOptions.stats then
        local stats = self.debugStats
        if not stats then stats = Stats.new(); self.debugStats = stats end
        stats:tick(dt)
    end
    self.input:update()
    self.root:update(dt)
    self.animator:update(dt)
    self:layout()
end

-- Recalcula apenas se algo foi invalidado.
function Context:layout()
    if not self.needsLayout then return end
    self.needsLayout = false
    self.root:layout()
end

-- Renderer do contexto (criado sob demanda; também serve à medição de texto dos widgets).
function Context:getRenderer()
    local r = self.renderer
    if not r then
        r = Renderer.new()
        self.renderer = r
    end
    return r
end

function Context:draw()
    local r = self:getRenderer()
    r:begin()
    local focus = self.focus
    r.focusEl = focus.visible and focus.focused or nil -- ver Element:draw
    self.root:draw(r, 0, 0)
    r.focusEl = nil
    if self.debugOptions then
        r:resetState()
        Debug.draw(self, r, self.debugOptions)
    end
    r:finish()
end

-- Liga/desliga o overlay de depuração (ver render/debug.lua). `v`: true, false ou tabela de opções.
function Context:setDebug(v)
    self.debugOptions = Debug.options(v)
end

function Context:isDebug()
    return self.debugOptions ~= nil
end

function Context:destroy()
    self.animator:cancelAll()
    self.root:destroy()
    if self.renderer then self.renderer.text:clear() end
end

return Context
