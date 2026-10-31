-- Animations by `dt`-based interpolation.
--
--   local tw = ctx:animate(el, { opacity = 0, x = 200 }, { duration = 0.3, easing = "quadOut" })
--   el:animate({ bg = {1, 0, 0} }, { onComplete = fn })   -- Element shortcut
--
-- Animatable properties: numbers and colors (arrays of numbers, interpolated per component).
-- An animation never changes the widget: it only writes values into fields of the target. On Elements,
-- x/y go through setPosition and w/h through setSize (they invalidate the layout). Colors are written into
-- a new table on the target (shared tables, such as the theme's, are never changed).
--
--- Lifecycle: active tween -> complete (onComplete) | cancelled (no onComplete, values
--- stay as they are) | finished by :finish() (jumps to the end and calls onComplete).
--- Destroyed targets are discarded without callbacks. A new animation of the same property
--- of the same target replaces the previous one for that property only.
---@class GUI.Animation
---@field easings table<GUI.EasingName, fun(t: number): number>
local Animation = {}

---------------------------------------------------------------------------
-- Easings: f(t) with t in [0, 1] -> [0, 1] (backOut may exceed 1)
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

---Options of an animation.
---@class GUI.TweenOptions
---@field duration? number            # seconds (default 0.25)
---@field easing? GUI.EasingName|fun(t: number): number   # default "quadOut"
---@field delay? number               # segundos
---@field onComplete? fun(target: table)

---Running animation.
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

--- Cancels: stops where it is, without onComplete.
function Tween:cancel()
    if self.state == "active" then self.state = "cancelled" end
end

--- Jumps to the final value and calls onComplete (at most once).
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

-- Writes the current values (t in [0,1] already eased) to the target.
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

---Tween manager of the context (`ctx.animator`).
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

--- Creates an animation of `target` to the final values in `props`.
--- opts: duration (s, default 0.25), easing (name or function, default "quadOut"),
--- delay (s), onComplete(target).
---@param target table
---@param props table<string, number|GUI.Color>
---@param opts? GUI.TweenOptions
---@return GUI.Tween
function Animator:to(target, props, opts)
    assert(type(target) == "table", "animate: invalid target")
    opts = opts or {}
    local easingOpt = opts.easing or "quadOut"
    local easing
    if type(easingOpt) == "string" then
        easing = assert(easings[easingOpt], "animate: unknown easing: " .. easingOpt)
    else
        easing = easingOpt
    end
    local tw = setmetatable({
        animator = self, target = target, props = {}, state = "active",
        duration = math.max(0, opts.duration or 0.25), delay = opts.delay or 0,
        elapsed = 0, easing = easing, onComplete = opts.onComplete,
    }, Tween)

    -- In the target's existing tweens, replaces the properties that this one takes over.
    for _, other in ipairs(self.tweens) do
        if other.target == target and other.state == "active" then
            for key in pairs(props) do other.props[key] = nil end
            if next(other.props) == nil then other.state = "cancelled" end
        end
    end

    for key, to in pairs(props) do
        if type(to) == "table" then
            local from = target[key]
            assert(type(from) == "table", "animate: '" .. key .. "' is not a color on the target")
            local start = copyColor(from)
            -- color without alpha -> with alpha: assumes 1 for the missing component
            if #to > #start then for i = #start + 1, #to do start[i] = 1 end end
            tw.props[key] = { color = true, from = start, to = copyColor(to), current = {} }
        else
            local from = readValue(target, key)
            assert(type(from) == "number", "animate: '" .. key .. "' is not numeric on the target")
            tw.props[key] = { from = from, to = to }
        end
    end
    self.tweens[#self.tweens + 1] = tw
    return tw
end

-- Advances a tween (and completes it, calling onComplete, when time runs out).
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
    -- Callbacks may create animations (appended at the end); `n` fixes what runs in this frame.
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

--- Cancels (without callbacks) all animations of `target`; used when destroying elements.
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
