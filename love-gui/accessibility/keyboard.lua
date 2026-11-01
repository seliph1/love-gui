-- Configurable keyboard shortcuts and the Tab key.
--
--   local id = ctx.keyboard:bind("ctrl+s", function(ev) save() end)
--   ctx.keyboard:unbind(id)
--
-- Format: modifiers (`ctrl`, `shift`, `alt`, `gui`) and the LÖVE key, joined by "+"
-- ("ctrl+shift+n", "f5", "escape"). Modifiers must match exactly.
-- Shortcuts run after `keydown` is dispatched: if the focused element (or an ancestor)
-- consumed the key (stopPropagation/preventDefault), the shortcut does not fire. A global
-- shortcut never steals keys from a text field that handles them (e.g. ctrl+c).
-- `opts.scope = el` restricts the shortcut to when focus is in `el` or one of its descendants;
-- `opts.repeatable = true` also fires on key repeat.
-- A callback that returns `false` lets the key continue (it is not considered handled).
local prefix = (...):match("^(.*)%.[^.]+$")
local Navigation = require(prefix .. ".navigation")

---Options for `Keyboard:bind`.
---@class GUI.KeyBindOptions
---@field scope? GUI.Element       # only fires with focus on this element or a descendant
---@field repeatable? boolean      # also fires on key repeat

---Context keyboard shortcuts (`ctx.keyboard`) and the default Tab action.
---@class GUI.Keyboard
---@field ctx GUI.Context
---@field bindings table[]
local Keyboard = {}
Keyboard.__index = Keyboard

--- Replaceable in tests: isDown(...) like love.keyboard.isDown.
---@param ... string  # LÖVE key names
---@return boolean
function Keyboard.isDown(...)
    return love and love.keyboard and love.keyboard.isDown(...) or false
end

local MODIFIERS = {
    ctrl = { "lctrl", "rctrl" }, shift = { "lshift", "rshift" },
    alt = { "lalt", "ralt" }, gui = { "lgui", "rgui" },
}
local MOD_ORDER = { "ctrl", "shift", "alt", "gui" }

--- "Ctrl+Shift+N" -> { key = "n", ctrl = true, shift = true }. Errors if there is no key.
---@param combo string
---@return { key: string, ctrl?: boolean, shift?: boolean, alt?: boolean, gui?: boolean }
function Keyboard.parse(combo)
    local spec = {}
    for part in tostring(combo):lower():gmatch("[^%+%s]+") do
        if MODIFIERS[part] then spec[part] = true
        elseif part == "control" then spec.ctrl = true
        elseif spec.key then error("invalid shortcut: " .. tostring(combo), 3)
        else spec.key = part end
    end
    if not spec.key then error("shortcut without a key: " .. tostring(combo), 3) end
    return spec
end

---@param ctx GUI.Context
---@return GUI.Keyboard
function Keyboard.new(ctx)
    return setmetatable({ ctx = ctx, bindings = {}, nextId = 0 }, Keyboard)
end

---Registers a shortcut (`"ctrl+s"`). A callback that returns `false` lets the key continue.
---@param combo string
---@param fn fun(ev: GUI.Event): boolean?
---@param opts? GUI.KeyBindOptions
---@return integer id
function Keyboard:bind(combo, fn, opts)
    self.nextId = self.nextId + 1
    local b = { id = self.nextId, spec = Keyboard.parse(combo), fn = fn }
    if opts then b.scope, b.repeatable = opts.scope, opts.repeatable end
    self.bindings[#self.bindings + 1] = b
    return b.id
end

---@param id integer
---@return boolean removed
function Keyboard:unbind(id)
    for i, b in ipairs(self.bindings) do
        if b.id == id then table.remove(self.bindings, i) return true end
    end
    return false
end

function Keyboard:clear()
    self.bindings = {}
end

-- Do the pressed modifiers match the shortcut's exactly?
local function modifiersMatch(spec)
    for _, name in ipairs(MOD_ORDER) do
        local keys = MODIFIERS[name]
        local down = Keyboard.isDown(keys[1], keys[2])
        if (down and true or false) ~= (spec[name] or false) then return false end
    end
    return true
end

local function inScope(scope, focused)
    if not scope then return true end
    local el = focused
    while el do
        if el == scope then return true end
        el = el.parent
    end
    return false
end

--- Tries the shortcuts for `ev` (a keydown event already dispatched). Returns true if one handled it.
---@param ev GUI.Event
---@return boolean handled
function Keyboard:trigger(ev)
    local list = self.bindings
    local focused = self.ctx.focus.focused
    -- Copy: a callback may call bind/unbind.
    local snapshot = {}
    for i = 1, #list do snapshot[i] = list[i] end
    for _, b in ipairs(snapshot) do
        if b.spec.key == ev.key and (not ev.isrepeat or b.repeatable)
            and (not b.scope or not b.scope._destroyed) and inScope(b.scope, focused)
            and modifiersMatch(b.spec) then
            if b.fn(ev) ~= false then return true end
        end
    end
    return false
end

--- Default action for unconsumed keys: shortcuts and Tab navigation.
--- Returns true if the key was handled.
---@param ev GUI.Event
function Keyboard:handleDefault(ev)
    if self:trigger(ev) then return true end
    if ev.key == "tab" and not Keyboard.isDown("lctrl", "rctrl", "lalt", "ralt", "lgui", "rgui") then
        local shift = Keyboard.isDown("lshift", "rshift")
        return Navigation.move(self.ctx, shift) ~= nil
    end
    if ev.key == "application"
        or (ev.key == "f10" and Keyboard.isDown("lshift", "rshift")
            and not Keyboard.isDown("lctrl", "rctrl", "lalt", "ralt", "lgui", "rgui")) then
        return self.ctx.input:openContextMenu(self.ctx.focus.focused or self.ctx.root)
    end
    return false
end

return Keyboard
