-- Stepper: wizard progress indicator. A row of numbered circles joined by connectors, each with a label below.
-- Props: steps (list of strings or `{ text, error }`), current (1-based, default 1), clickable
-- ("completed" | "all" | false; default "completed": only steps up to the current one can be clicked).
-- Steps before `current` are completed (check mark); a step with `error = true` is drawn in the error color.
-- "change" event with `ev.index` and `ev.item` when the current step changes (click, keyboard or code).
-- API: setCurrent(i, silent), getCurrent(), next(), prev(), setSteps(steps), isFirst(), isLast().
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local scratchLine = { 0, 0, 0, 0 }

---A step of the `Stepper`: just the label or a table.
---@alias GUI.StepperStep string|{ text: string, error?: boolean }

---Properties of `GUI.Stepper.new`.
---@class GUI.StepperProps : GUI.ElementProps
---@field steps? GUI.StepperStep[]
---@field current? integer                  # 1-based (default 1)
---@field clickable? "completed"|"all"|false # which steps react to the mouse/keyboard (default "completed")

---Stepper widget (wizard progress). `"change"` event (`ev.index`, `ev.item`).
---@class GUI.Stepper : GUI.Widget
---@field new fun(props?: GUI.StepperProps): GUI.Stepper
---@field steps GUI.StepperStep[]
---@field current integer
---@field clickable "completed"|"all"|false
local Stepper = Widget:extend()
Stepper.styleName = "stepper"

function Stepper:create(props)
    local el = Widget.create(self, props)
    el.steps = el.steps or {}
    if el.clickable == nil then el.clickable = "completed" end
    el.focusable = el.clickable ~= false
    el.current = math.min(math.max(el.current or 1, 1), math.max(#el.steps, 1))
    return el
end

local function textOf(step)
    return type(step) == "table" and step.text or tostring(step)
end

---@param steps GUI.StepperStep[]
function Stepper:setSteps(steps)
    self.steps = steps or {}
    self.current = math.min(math.max(self.current, 1), math.max(#self.steps, 1))
    self:invalidateLayout()
end

---@return integer
function Stepper:getCurrent()
    return self.current
end

---@return boolean
function Stepper:isFirst() return self.current <= 1 end

---@return boolean
function Stepper:isLast() return self.current >= #self.steps end

--- Makes step `index` the current one (clamped to the range). Emits `"change"` unless `silent`.
---@param index integer
---@param silent? boolean
---@return boolean changed
function Stepper:setCurrent(index, silent)
    index = math.min(math.max(math.floor(index), 1), math.max(#self.steps, 1))
    if index == self.current then return false end
    self.current = index
    if not silent then self:emit("change", { index = index, item = self.steps[index] }) end
    return true
end

---@return boolean changed
function Stepper:next() return self:setCurrent(self.current + 1) end

---@return boolean changed
function Stepper:prev() return self:setCurrent(self.current - 1) end

-- Can the user (mouse/keyboard) go to step `i`?
function Stepper:_canGo(i)
    if not self.clickable or not self:isEnabled() then return false end
    return self.clickable == "all" or i <= self.current
end

-- Index of the step under the local x coordinate (nil outside).
function Stepper:_stepAt(lx)
    local n = #self.steps
    if n == 0 or lx < 0 or lx >= self.w then return nil end
    return math.floor(lx / (self.w / n)) + 1
end

function Stepper:_indicator()
    return self:getStyle("indicatorSize", 24)
end

---@return number w
---@return number h
function Stepper:measureSelf()
    local _, th = self:measureText("Ag")
    return 0, self:_indicator() + self:getStyle("labelGap", 6) + th
end

function Stepper:handleEvent(ev)
    local t = ev.type
    if t == "click" and ev.button == 1 then
        local i = self:_stepAt(self:toLocal(ev.x, ev.y))
        if i and self:_canGo(i) then self:setCurrent(i) end
    elseif t == "keydown" and ev.target == self then
        local key = ev.key
        if key == "left" and self:_canGo(self.current - 1) then
            self:prev(); ev:preventDefault()
        elseif key == "right" and self:_canGo(self.current + 1) then
            self:next(); ev:preventDefault()
        end
    end
end

function Stepper:drawSelf(r, x, y)
    local n = #self.steps
    if n == 0 then return end
    local ctx = self.ctx or self:getContext()
    local font = Style.font(self, r)
    local d = self:_indicator()
    local colW = self.w / n
    local cy = y + d / 2
    local gap = self:getStyle("connectorGap", 4)
    local lineW = self:getStyle("connectorWidth", 2)
    local focused = ctx and ctx.focus.focused == self
    local hover
    if ctx and ctx.input.hovered == self and self.gx then
        hover = self:_stepAt(ctx.input.mx - self.gx)
    end
    local disabled = not self:isEnabled()

    for i = 1, n - 1 do
        local x0 = x + colW * (i - 0.5) + d / 2 + gap
        local x1 = x + colW * (i + 0.5) - d / 2 - gap
        if x1 > x0 then
            scratchLine[1], scratchLine[2], scratchLine[3], scratchLine[4] = x0, cy, x1, cy
            r:line(scratchLine, i < self.current and self:getStyle("fill") or self:getStyle("bg"), lineW)
        end
    end

    for i, step in ipairs(self.steps) do
        local cx = x + colW * (i - 0.5)
        local isError = type(step) == "table" and step.error
        local done, active = i < self.current, i == self.current
        local fillC, fgC
        if isError then
            fillC, fgC = self:getStyle("error"), self:getStyle("fillText")
        elseif done or active then
            fillC, fgC = self:getStyle("fill"), self:getStyle("fillText")
        else
            fillC, fgC = self:getStyle("bg"), self:getStyle("fg")
        end
        if disabled then fillC = self:getStyle("disabledFill", fillC) end
        if hover == i and self:_canGo(i) and not active then fillC = self:getStyle("hoverFill", fillC) end
        r:circle(cx, cy, d / 2, fillC)
        local bw = self:getStyle("borderWidth", 0)
        if bw > 0 then r:circle(cx, cy, d / 2, self:getStyle("borderColor"), bw) end
        if focused and active then r:circle(cx, cy, d / 2 + 2, self:getStyle("ring", self:getStyle("borderColor")), 1) end

        if isError then
            r:printIn("!", cx - d / 2, cy - d / 2, d, d, "center", fgC, font)
        elseif done then
            -- check mark
            local s = d / 2
            r:line({ cx - s * 0.45, cy, cx - s * 0.1, cy + s * 0.35, cx + s * 0.5, cy - s * 0.35 }, fgC, 2)
        else
            r:printIn(tostring(i), cx - d / 2, cy - d / 2, d, d, "center", fgC, font)
        end

        local labelC = (active or done) and self:getStyle("fg") or self:getStyle("fgMuted", self:getStyle("fg"))
        if isError then labelC = self:getStyle("error") end
        r:printIn(textOf(step), x + colW * (i - 1), y + d + self:getStyle("labelGap", 6), colW,
            self.h - d - self:getStyle("labelGap", 6), "center", labelC, font)
    end
end

return Stepper
