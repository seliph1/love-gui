-- Native Gamepad / Joystick navigation and control.
--
-- Supports:
--   - D-Pad (dpup, dpdown, dpleft, dpright) and analog stick (leftx, lefty) for spatial focus navigation
--   - Button A for action (activating buttons, toggling checkboxes/radios, clicking)
--   - Button B for back / cancel / closing modal windows and menus
--   - Configurable repeat rate, deadzone and custom button bindings (ctx.gamepad:bind("y", fn))
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.accessibility$", "")
local Navigation = require(prefix .. ".navigation")
local Events = require(base .. ".core.events")

---@class GUI.Gamepad
---@field ctx GUI.Context
---@field enabled boolean
---@field deadzone number
---@field repeatDelay number
---@field repeatInterval number
---@field bindings table[]
---@field nextId integer
local Gamepad = {}
Gamepad.__index = Gamepad

---@param ctx GUI.Context
---@return GUI.Gamepad
function Gamepad.new(ctx)
    return setmetatable({
        ctx = ctx,
        enabled = true,
        deadzone = 0.4,
        repeatDelay = 0.35,
        repeatInterval = 0.12,
        bindings = {},
        nextId = 0,
        _heldDir = nil,
        _heldTimer = 0,
        _isAxis = false,
        _axisX = 0,
        _axisY = 0,
    }, Gamepad)
end

--- Registers a button shortcut (e.g. "a", "b", "x", "y", "start", "back").
---@param button love.GamepadButton
---@param fn fun(ev: GUI.Event): boolean?
---@param opts? table
---@return integer id
function Gamepad:bind(button, fn, opts)
    self.nextId = self.nextId + 1
    local b = { id = self.nextId, button = button, fn = fn }
    if opts then b.scope = opts.scope end
    self.bindings[#self.bindings + 1] = b
    return b.id
end

---@param id integer
---@return boolean
function Gamepad:unbind(id)
    for i, b in ipairs(self.bindings) do
        if b.id == id then
            table.remove(self.bindings, i)
            return true
        end
    end
    return false
end

function Gamepad:clear()
    self.bindings = {}
end

local function targetElement(ctx)
    return ctx.focus.focused or ctx.root
end

---@param dt number
function Gamepad:update(dt)
    if not self.enabled then return end

    if self._heldDir then
        self._heldTimer = self._heldTimer + dt
        if self._heldTimer >= self.repeatDelay then
            Navigation.moveDirection(self.ctx, self._heldDir)
            self._heldTimer = self._heldTimer - self.repeatInterval
        end
    end
end

--- Handles gamepad button press.
---@param joystick any
---@param button love.GamepadButton
---@return boolean consumed
function Gamepad:gamepadpressed(joystick, button)
    if not self.enabled then return false end
    self.ctx.focus.visible = true

    local target = targetElement(self.ctx)
    local ev = Events.emit("gamepadpressed", target, { button = button, joystick = joystick })
    if ev.stopped or ev.defaultPrevented then return true end

    -- Custom bindings
    for _, b in ipairs(self.bindings) do
        if b.button == button then
            local inScope = true
            if b.scope then
                local el = self.ctx.focus.focused
                inScope = false
                while el do
                    if el == b.scope then inScope = true break end
                    el = el.parent
                end
            end
            if inScope and b.fn(ev) ~= false then return true end
        end
    end

    -- D-Pad spatial navigation
    local dirMap = {
        dpup = "up",
        dpdown = "down",
        dpleft = "left",
        dpright = "right",
    }
    local dir = dirMap[button]
    if dir then
        self._heldDir = dir
        self._heldTimer = 0
        self._isAxis = false
        return Navigation.moveDirection(self.ctx, dir) ~= nil
    end

    -- Button A: action / trigger
    if button == "a" then
        local focused = self.ctx.focus.focused
        if focused and focused:isEnabled() then
            if type(focused.activate) == "function" then
                focused:activate()
                return true
            elseif type(focused.toggle) == "function" then
                focused:toggle()
                return true
            else
                local x, y = focused:getGlobalPosition()
                Events.emit("click", focused, { button = 1, x = x + focused.w * 0.5, y = y + focused.h * 0.5 })
                return true
            end
        end
        return false
    end

    -- Button B: back / close modal / cancel
    if button == "b" then
        -- 1. Active modal window
        local wm = self.ctx.windowManager
        if wm then
            local modal = wm:getModal()
            if modal and modal:isShown() then
                modal:close()
                return true
            end
            -- 2. Active closable window
            local activeWin = wm.active
            if activeWin and activeWin:isShown() and activeWin.closable then
                activeWin:close()
                return true
            end
        end

        -- 3. Emit cancel on focused or root
        local cancelEv = Events.emit("cancel", target, { button = button, joystick = joystick })
        return cancelEv.stopped or cancelEv.defaultPrevented or false
    end

    return false
end

--- Handles gamepad button release.
---@param joystick any
---@param button love.GamepadButton
---@return boolean consumed
function Gamepad:gamepadreleased(joystick, button)
    if not self.enabled then return false end

    local dirMap = {
        dpup = "up",
        dpdown = "down",
        dpleft = "left",
        dpright = "right",
    }
    if dirMap[button] and self._heldDir == dirMap[button] and not self._isAxis then
        self._heldDir = nil
    end

    local target = targetElement(self.ctx)
    local ev = Events.emit("gamepadreleased", target, { button = button, joystick = joystick })
    return ev.stopped or ev.defaultPrevented or false
end

--- Handles gamepad analog stick movement.
---@param joystick any
---@param axis love.GamepadAxis
---@param value number
---@return boolean consumed
function Gamepad:gamepadaxis(joystick, axis, value)
    if not self.enabled then return false end

    if axis == "leftx" then
        self._axisX = value
    elseif axis == "lefty" then
        self._axisY = value
    else
        return false
    end

    local ax, ay = self._axisX, self._axisY
    local dz = self.deadzone
    local len = math.sqrt(ax * ax + ay * ay)

    if len < dz then
        if self._isAxis then
            self._heldDir = nil
            self._isAxis = false
        end
        return false
    end

    self.ctx.focus.visible = true

    local dir
    if math.abs(ax) > math.abs(ay) then
        dir = ax > 0 and "right" or "left"
    else
        dir = ay > 0 and "down" or "up"
    end

    if dir ~= self._heldDir then
        self._heldDir = dir
        self._heldTimer = 0
        self._isAxis = true
        return Navigation.moveDirection(self.ctx, dir) ~= nil
    end

    return true
end

return Gamepad

