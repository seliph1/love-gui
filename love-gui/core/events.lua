-- Eventos da GUI: objeto de evento e despacho com propagação (bubbling).
--
-- Tipos: mousedown, mouseup, mousemove, click, wheel, mouseenter, mouseleave,
--        keydown, keyup, textinput, focus, blur.
-- Cada nó do caminho target -> raiz executa `el:handleEvent(ev)` (se existir) e depois
-- os listeners registrados com `el:on(tipo, fn)`. `ev:stopPropagation()` impede que o
-- evento suba para o pai; `ev:preventDefault()` cancela a ação padrão da GUI
-- (ex.: mudar o foco em mousedown).
local Events = {}

local Event = {}
Event.__index = Event

function Event:stopPropagation() self.stopped = true end
function Event:preventDefault() self.defaultPrevented = true end

-- fields.bubbles = false desativa a subida; fields.always = true entrega mesmo a
-- elementos desativados (usado em mouseleave/blur para resetar o visual).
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

function Events.emit(type, target, fields)
    return Events.dispatch(Events.new(type, target, fields))
end

return Events
