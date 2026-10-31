-- Eventos da GUI: objeto de evento e despacho com propagação (bubbling).
--
-- Tipos: mousedown, mouseup, mousemove, click, wheel, mouseenter, mouseleave,
--        keydown, keyup, textinput, focus, blur.
-- Cada nó do caminho target -> raiz executa `el:handleEvent(ev)` (se existir) e depois
-- os listeners registrados com `el:on(tipo, fn)`. `ev:stopPropagation()` impede que o
-- evento suba para o pai; `ev:preventDefault()` cancela a ação padrão da GUI
-- (ex.: mudar o foco em mousedown).
local Events = {}

---Objeto de evento. Os campos presentes dependem de `type` (ver `docs/events.md`).
---@class GUI.Event
---@field type GUI.EventType
---@field target GUI.Element             # elemento de origem do evento
---@field currentTarget GUI.Element      # elemento que está tratando o evento agora
---@field bubbles boolean                # sobe até a raiz (padrão true)
---@field always? boolean                # entrega mesmo a elementos desativados
---@field stopped? boolean               # `stopPropagation()` foi chamado
---@field defaultPrevented? boolean      # `preventDefault()` foi chamado
---@field x? number                      # mouse: posição global
---@field y? number
---@field lx? number                     # mouse: posição local a `currentTarget`
---@field ly? number
---@field dx? number                     # mousemove: deslocamento; wheel: rolagem
---@field dy? number
---@field button? integer                # mousedown/mouseup/click
---@field presses? integer               # cliques consecutivos (2 = duplo clique)
---@field istouch? boolean
---@field key? love.KeyConstant          # keydown/keyup
---@field scancode? love.Scancode
---@field isrepeat? boolean
---@field text? string                   # textinput; "change" de TextInput/TextArea
---@field value? any                     # "change" de Checkbox/Radio/Toggle/Slider/SpinBox/Scrollbar/Dropdown
---@field index? integer                 # "change"/"activate"/"select" de listas, menus, abas e dropdown
---@field indices? integer[]             # "change" de RowView (seleção múltipla)
---@field item? any                      # "select" de Menu; "change" de Dropdown
---@field node? table                    # "toggle" de Tree
---@field expanded? boolean              # "toggle" de Tree
---@field open? boolean                  # "toggle" de Accordion
---@field link? table                    # "connect"/"disconnect" de GraphEditor (`GUI.GraphLink`)
---@field selection? table[]             # "select" de GraphEditor (nós selecionados)
---@field port? integer                  # "linkrelease" de GraphEditor: porta de origem
---@field output? boolean                # "linkrelease" de GraphEditor: a origem é uma saída
---@field column? table                  # "sort" de Table
---@field desc? boolean                  # "sort" de Table
---@field state? string                  # "statechange" de Window
local Event = {}
Event.__index = Event

---Impede que o evento suba para o pai.
function Event:stopPropagation() self.stopped = true end

---Cancela a ação padrão da GUI (ex.: mudar o foco em `mousedown`).
function Event:preventDefault() self.defaultPrevented = true end

--- fields.bubbles = false desativa a subida; fields.always = true entrega mesmo a
--- elementos desativados (usado em mouseleave/blur para resetar o visual).
---@param type GUI.EventType
---@param target GUI.Element
---@param fields? table
---@return GUI.Event
function Events.new(type, target, fields)
    local ev = setmetatable(fields or {}, Event)
    ev.type = type
    ev.target = target
    if ev.bubbles == nil then ev.bubbles = true end
    return ev
end

local function run(el, ev)
    ev.currentTarget = el
    if ev.x then ev.lx, ev.ly = el:toLocal(ev.x, ev.y) end
    if el.handleEvent then el:handleEvent(ev) end
    local list = el._listeners and el._listeners[ev.type]
    if list then
        -- `on` acrescenta e `off` troca a lista (copy-on-write): iterar até n é seguro.
        for i = 1, #list do list[i](ev) end
    end
end

---Entrega o evento ao alvo e, se `bubbles`, aos ancestrais.
---@param ev GUI.Event
---@return GUI.Event
function Events.dispatch(ev)
    local el = ev.target
    if el._destroyed then return ev end
    if not ev.always and not el:isEnabled() then return ev end
    while el do
        if not el._destroyed then run(el, ev) end
        if ev.stopped or not ev.bubbles then break end
        el = el.parent
    end
    return ev
end

---Cria e despacha um evento.
---@param type GUI.EventType
---@param target GUI.Element
---@param fields? table
---@return GUI.Event
function Events.emit(type, target, fields)
    return Events.dispatch(Events.new(type, target, fields))
end

return Events
