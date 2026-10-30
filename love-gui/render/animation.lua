-- Animações por interpolação baseada em `dt`.
--
--   local tw = ctx:animate(el, { opacity = 0, x = 200 }, { duration = 0.3, easing = "quadOut" })
--   el:animate({ bg = {1, 0, 0} }, { onComplete = fn })   -- atalho de Element
--
-- Propriedades animáveis: números e cores (arrays de números, interpolados por componente).
-- A animação nunca altera o widget: apenas escreve valores em campos do alvo. Em Elements,
-- x/y passam por setPosition e w/h por setSize (invalidam o layout). Cores são escritas em
-- uma tabela nova do alvo (nunca muda tabelas compartilhadas, como as do tema).
--
--- Ciclo de vida: tween ativo -> completo (onComplete) | cancelado (sem onComplete, valores
--- ficam como estão) | finalizado por :finish() (pula para o fim e chama onComplete).
--- Alvos destruídos são descartados sem callbacks. Uma nova animação da mesma propriedade
--- do mesmo alvo substitui a anterior apenas naquela propriedade.
---@class GUI.Animation
---@field easings table<GUI.EasingName, fun(t: number): number>
local Animation = {}

---------------------------------------------------------------------------
-- Easings: f(t) com t em [0, 1] -> [0, 1] (backOut pode passar de 1)
---------------------------------------------------------------------------

local easings = {
    linear = function(t) return t end,
    quadIn = function(t) return t * t end,
    quadOut = function(t) return t * (2 - t) end,
    quadInOut = function(t)
        if t < 0.5 then return 2 * t * t end
        return -1 + (4 - 2 * t) * t
    end,
    cubicOut = function(t) local u = 1 - t; return 1 - u * u * u end,
    backOut = function(t)
        local c1 = 1.70158
        local u = t - 1
        return 1 + (c1 + 1) * u * u * u + c1 * u * u
    end,
}
Animation.easings = easings

---------------------------------------------------------------------------
-- Tween
---------------------------------------------------------------------------

---Opções de uma animação.
---@class GUI.TweenOptions
---@field duration? number            # segundos (padrão 0.25)
---@field easing? GUI.EasingName|fun(t: number): number   # padrão "quadOut"
---@field delay? number               # segundos
---@field onComplete? fun(target: table)

---Animação em andamento.
---@class GUI.Tween
---@field target table
---@field animator GUI.Animator
---@field props table
---@field duration number
---@field delay number
---@field elapsed number
---@field easing fun(t: number): number
---@field onComplete? fun(target: table)
---@field state "active"|"done"|"cancelled"
local Tween = {}
Tween.__index = Tween

--- Cancela: para onde está, sem onComplete.
function Tween:cancel()
    if self.state == "active" then self.state = "cancelled" end
end

--- Pula para o valor final e chama onComplete (no máximo uma vez).
function Tween:finish()
    if self.state ~= "active" then return end
    self.elapsed = self.duration + self.delay
    self.animator:_step(self, 0)
end

---@return boolean
function Tween:isActive() return self.state == "active" end

local function copyColor(c)
    local o = {}
    for i = 1, #c do o[i] = c[i] end
    return o
end

-- Escreve os valores atuais (t em [0,1] já com easing) no alvo.
local function apply(tw, e)
    local target = tw.target
    local px, py, pw, ph
    for key, info in pairs(tw.props) do
        if info.color then
            local cur, from, to = info.current, info.from, info.to
            for i = 1, #to do cur[i] = from[i] + (to[i] - from[i]) * e end
            target[key] = cur
        else
            local v = info.from + (info.to - info.from) * e
            if key == "x" and target.setPosition then px = v
            elseif key == "y" and target.setPosition then py = v
            elseif key == "w" and target.setSize then pw = v
            elseif key == "h" and target.setSize then ph = v
            else target[key] = v end
        end
    end
    if px or py then target:setPosition(px or target.x, py or target.y) end
    if pw or ph then target:setSize(pw or target.w, ph or target.h) end
end

---------------------------------------------------------------------------
-- Animator
---------------------------------------------------------------------------

---Gerenciador de tweens do contexto (`ctx.animator`).
---@class GUI.Animator
---@field tweens GUI.Tween[]
local Animator = {}
Animator.__index = Animator

---@return GUI.Animator
function Animation.new()
    return setmetatable({ tweens = {} }, Animator)
end

local function readValue(target, key)
    local v = target[key]
    if v == nil and key == "opacity" then return 1 end
    return v
end

--- Cria uma animação de `target` para os valores finais em `props`.
--- opts: duration (s, padrão 0.25), easing (nome ou função, padrão "quadOut"),
--- delay (s), onComplete(target).
---@param target table
---@param props table<string, number|GUI.Color>
---@param opts? GUI.TweenOptions
---@return GUI.Tween
function Animator:to(target, props, opts)
    assert(type(target) == "table", "animate: alvo inválido")
    opts = opts or {}
    local easingOpt = opts.easing or "quadOut"
    local easing
    if type(easingOpt) == "string" then
        easing = assert(easings[easingOpt], "animate: easing desconhecido: " .. easingOpt)
    else
        easing = easingOpt
    end
    local tw = setmetatable({
        animator = self, target = target, props = {}, state = "active",
        duration = math.max(0, opts.duration or 0.25), delay = opts.delay or 0,
        elapsed = 0, easing = easing, onComplete = opts.onComplete,
    }, Tween)

    -- Substitui, nos tweens existentes do alvo, as propriedades que este assume.
    for _, other in ipairs(self.tweens) do
        if other.target == target and other.state == "active" then
            for key in pairs(props) do other.props[key] = nil end
            if next(other.props) == nil then other.state = "cancelled" end
        end
    end

    for key, to in pairs(props) do
        if type(to) == "table" then
            local from = target[key]
            assert(type(from) == "table", "animate: '" .. key .. "' não é uma cor no alvo")
            local start = copyColor(from)
            -- cor sem alfa -> com alfa: assume 1 no componente que falta
            if #to > #start then for i = #start + 1, #to do start[i] = 1 end end
            tw.props[key] = { color = true, from = start, to = copyColor(to), current = {} }
        else
            local from = readValue(target, key)
            assert(type(from) == "number", "animate: '" .. key .. "' não é numérico no alvo")
            tw.props[key] = { from = from, to = to }
        end
    end
    self.tweens[#self.tweens + 1] = tw
    return tw
end

-- Avança um tween (e o conclui, chamando onComplete, quando o tempo acaba).
function Animator:_step(tw, dt)
    local target = tw.target
    if target._destroyed then tw.state = "cancelled"; return end
    tw.elapsed = tw.elapsed + dt
    local t = tw.elapsed - tw.delay
    if t < 0 then return end
    local done = tw.duration <= 0 or t >= tw.duration
    apply(tw, done and 1 or tw.easing(t / tw.duration))
    if done then
        tw.state = "done"
        if tw.onComplete then tw.onComplete(target) end
    end
end

---@param dt number
function Animator:update(dt)
    local list = self.tweens
    -- Callbacks podem criar animações (anexadas ao fim); `n` fixa o que roda neste quadro.
    local n = #list
    for i = 1, n do
        local tw = list[i]
        if tw.state == "active" then self:_step(tw, dt) end
    end
    local j = 0
    for i = 1, #list do
        local tw = list[i]
        if tw.state == "active" then
            j = j + 1
            list[j] = tw
        end
    end
    for i = #list, j + 1, -1 do list[i] = nil end
end

--- Cancela (sem callbacks) todas as animações de `target`; usado ao destruir elementos.
---@param target table
function Animator:cancelTarget(target)
    for _, tw in ipairs(self.tweens) do
        if tw.target == target and tw.state == "active" then tw.state = "cancelled" end
    end
end

function Animator:cancelAll()
    for _, tw in ipairs(self.tweens) do
        if tw.state == "active" then tw.state = "cancelled" end
    end
end

---@return integer
function Animator:count()
    local c = 0
    for _, tw in ipairs(self.tweens) do
        if tw.state == "active" then c = c + 1 end
    end
    return c
end

Animation.Animator = Animator
Animation.Tween = Tween
return Animation
