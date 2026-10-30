-- Atalhos de teclado configuráveis e tecla Tab.
--
--   local id = ctx.keyboard:bind("ctrl+s", function(ev) save() end)
--   ctx.keyboard:unbind(id)
--
-- Formato: modificadores (`ctrl`, `shift`, `alt`, `gui`) e a tecla do LÖVE, unidos por "+"
-- ("ctrl+shift+n", "f5", "escape"). Os modificadores precisam coincidir exatamente.
-- Atalhos rodam depois do despacho de `keydown`: se o elemento focado (ou um ancestral)
-- consumiu a tecla (stopPropagation/preventDefault), o atalho não dispara. Um atalho
-- global nunca rouba teclas de um campo de texto que as trata (ex.: ctrl+c).
-- `opts.scope = el` limita o atalho a quando o foco está em `el` ou em um descendente;
-- `opts.repeatable = true` também dispara em repetição de tecla.
-- Um callback que retorna `false` deixa a tecla seguir adiante (não é considerada tratada).
local prefix = (...):match("^(.*)%.[^.]+$")
local Navigation = require(prefix .. ".navigation")

---Opções de `Keyboard:bind`.
---@class GUI.KeyBindOptions
---@field scope? GUI.Element       # só dispara com o foco neste elemento ou num descendente
---@field repeatable? boolean      # também dispara em repetição de tecla

---Atalhos de teclado do contexto (`ctx.keyboard`) e ação padrão de Tab.
---@class GUI.Keyboard
---@field ctx GUI.Context
---@field bindings table[]
local Keyboard = {}
Keyboard.__index = Keyboard

--- Substituível em testes: isDown(...) como love.keyboard.isDown.
---@param ... string  # nomes de teclas do LÖVE
---@return boolean
function Keyboard.isDown(...)
    return love and love.keyboard and love.keyboard.isDown(...) or false
end

local MODIFIERS = {
    ctrl = { "lctrl", "rctrl" }, shift = { "lshift", "rshift" },
    alt = { "lalt", "ralt" }, gui = { "lgui", "rgui" },
}
local MOD_ORDER = { "ctrl", "shift", "alt", "gui" }

--- "Ctrl+Shift+N" -> { key = "n", ctrl = true, shift = true }. Erro se não houver tecla.
---@param combo string
---@return { key: string, ctrl?: boolean, shift?: boolean, alt?: boolean, gui?: boolean }
function Keyboard.parse(combo)
    local spec = {}
    for part in tostring(combo):lower():gmatch("[^%+%s]+") do
        if MODIFIERS[part] then spec[part] = true
        elseif part == "control" then spec.ctrl = true
        elseif spec.key then error("atalho inválido: " .. tostring(combo), 3)
        else spec.key = part end
    end
    if not spec.key then error("atalho sem tecla: " .. tostring(combo), 3) end
    return spec
end

---@param ctx GUI.Context
---@return GUI.Keyboard
function Keyboard.new(ctx)
    return setmetatable({ ctx = ctx, bindings = {}, nextId = 0 }, Keyboard)
end

---Registra um atalho (`"ctrl+s"`). Um callback que retorna `false` deixa a tecla seguir.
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

-- Os modificadores pressionados coincidem exatamente com os do atalho?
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

--- Tenta os atalhos para `ev` (evento keydown já despachado). Retorna true se algum tratou.
---@param ev GUI.Event
---@return boolean handled
function Keyboard:trigger(ev)
    local list = self.bindings
    local focused = self.ctx.focus.focused
    -- Copia: um callback pode chamar bind/unbind.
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

--- Ação padrão de teclas não consumidas: atalhos e navegação por Tab.
--- Retorna true se a tecla foi tratada.
---@param ev GUI.Event
function Keyboard:handleDefault(ev)
    if self:trigger(ev) then return true end
    if ev.key == "tab" and not Keyboard.isDown("lctrl", "rctrl", "lalt", "ralt", "lgui", "rgui") then
        local shift = Keyboard.isDown("lshift", "rshift")
        return Navigation.move(self.ctx, shift) ~= nil
    end
    return false
end

return Keyboard
