-- Foco de teclado. (Foco de janela e captura do mouse são conceitos separados.)
local prefix = (...):match("^(.*)%.[^.]+$")
local Events = require(prefix .. ".events")

---Foco de teclado do contexto.
---@class GUI.Focus
---@field ctx GUI.Context
---@field focused GUI.Element|nil
---@field visible boolean   # o indicador de foco só aparece após uso do teclado
local Focus = {}
Focus.__index = Focus

---@param ctx GUI.Context
---@return GUI.Focus
function Focus.new(ctx)
    -- `visible`: o indicador de foco só é desenhado após uso do teclado (como :focus-visible).
    return setmetatable({ ctx = ctx, focused = nil, visible = false }, Focus)
end

local function canFocus(el)
    return el.focusable and el:isEnabled() and el:isShown()
end
Focus.canFocus = canFocus

--- Retorna true se `el` ficou focado (ou já estava); false se não pode receber foco.
---@param el GUI.Element|nil
---@return boolean
function Focus:set(el)
    if el == self.focused then return true end
    if el and not canFocus(el) then return false end
    local old = self.focused
    self.focused = el
    if old then Events.emit("blur", old, { bubbles = false, always = true }) end
    if el and self.focused == el then Events.emit("focus", el, { bubbles = false }) end
    return true
end

---@return boolean
function Focus:clear()
    return self:set(nil)
end

--- Remove o foco se o elemento focado foi removido, escondido, desativado ou destruído.
function Focus:validate()
    local el = self.focused
    if el and not canFocus(el) then self:clear() end
end

return Focus
