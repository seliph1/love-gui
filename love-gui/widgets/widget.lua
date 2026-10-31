-- Base dos widgets: Element + construtor por classe e utilitários de texto/eventos.
--
-- Convenções comuns a todos os widgets (ver docs/widgets.md):
--   * `Classe.new(props)` / `Classe:create(props)`; as props são copiadas para o objeto.
--   * `styleName` seleciona o estilo no tema; estados visuais vêm de Style.states
--     (hover, pressed, checked, focused, disabled).
--   * Ação do usuário -> evento semântico que não sobe (`bubbles = false`):
--     "action" (Button), "change" (Checkbox/Radio/Toggle/Slider, com `ev.value`).
--   * Um widget desativado nunca recebe eventos de entrada, logo não dispara ações.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.widgets$", "")
local Element = require(base .. ".core.element")
local Events = require(base .. ".core.events")
local Style = require(base .. ".render.style")

---Base dos widgets: um `Element` com construtor por classe e utilitários de texto/eventos.
---@class GUI.Widget : GUI.Element
---@field new fun(props?: GUI.ElementProps): GUI.Widget
local Widget = Element:extend()

--- Cada subclasse ganha o seu próprio `new` (o herdado de Element criaria um Element puro).
---@generic T
---@param self T
---@return T
function Widget:extend()
    local class = Element.extend(self)
    class.new = function(props) return class:create(props) end
    return class
end
---@param props? GUI.ElementProps
---@return GUI.Widget
Widget.new = function(props) return Widget:create(props) end

--- Fonte do estilo do widget, ou nil se ele não está numa árvore (ainda sem renderer).
---@return love.Font|nil
function Widget:getFont()
    local ctx = self:getContext()
    return ctx and Style.font(self, ctx:getRenderer())
end

--- Largura e altura do texto numa linha, na fonte do estilo (0, 0 sem árvore ou sem texto).
---@param str string|nil
---@return number w
---@return number h
function Widget:measureText(str)
    local font = str and str ~= "" and self:getFont()
    if not font then return 0, 0 end
    ---@cast str string
    return font:getWidth(str), font:getHeight()
end

--- Dispara um evento semântico no próprio widget (não sobe).
---@param type GUI.EventType
---@param fields? table
---@return GUI.Event
function Widget:emit(type, fields)
    fields = fields or {}
    fields.bubbles = false
    return Events.emit(type, self, fields)
end

--- Atribui `self[key]` e invalida o layout se mudou (para propriedades que afetam o tamanho).
---@param key string
---@param value any
---@return boolean changed
function Widget:_set(key, value)
    if self[key] == value then return false end
    self[key] = value
    self:invalidateLayout()
    return true
end

return Widget
