-- GUI events: event object and dispatch with propagation (bubbling).
--
-- Types: mousedown, mouseup, mousemove, click, contextmenu, wheel, mouseenter, mouseleave,
--        keydown, keyup, textinput, focus, blur, filedrop, directorydrop,
--        dragstart, dragmove, dragenter, dragover, dragleave, drop, dragend.
-- Each node on the target -> root path runs `el:handleEvent(ev)` (if present) and then
-- the listeners registered with `el:on(type, fn)`. `ev:stopPropagation()` stops the
-- event from going up to the parent; `ev:preventDefault()` cancels the GUI's default action
-- (e.g. changing focus on mousedown).
local Events = {}

---Event object. The fields present depend on `type` (see `docs/events.md`).
---@class GUI.Event
---@field type GUI.EventType
---@field target GUI.Element             # element where the event originated
---@field currentTarget GUI.Element      # element currently handling the event
---@field bubbles boolean                # goes up to the root (default true)
---@field always? boolean                # delivered even to disabled elements
---@field stopped? boolean               # `stopPropagation()` was called
---@field defaultPrevented? boolean      # `preventDefault()` was called
---@field x? number                      # mouse: global position
---@field y? number
---@field lx? number                     # mouse: position local to `currentTarget`
---@field ly? number
---@field dx? number                     # mousemove: deslocamento; wheel: rolagem
---@field dy? number
---@field scale? number                  # pinch gesture: scale factor
---@field button? integer                # mousedown/mouseup/click
---@field presses? integer               # cliques consecutivos (2 = duplo clique)
---@field istouch? boolean
---@field axis? string                   # `gamepadaxis`: axis name ("leftx", "lefty", "rightx", ...); the position is in `value`
---@field id? any                        # touch identifier (`touchpressed`/`touchmoved`/`touchreleased`)
---@field key? love.KeyConstant|string # keydown/keyup; Inspector events: the edited property
---@field scancode? love.Scancode
---@field isrepeat? boolean
---@field text? string                   # textinput; "change" of TextInput/TextArea; "select" of Markdown (selected text)
---@field url? string                    # "link" of Markdown
---@field value? any                     # "change" of Checkbox/Radio/Toggle/Slider/Dial/SpinBox/Scrollbar/Dropdown
---@field oldValue? any                  # "beginedit"/"change" of Inspector
---@field object? table                  # Inspector events: the edited table
---@field gesture? integer               # Inspector events: edit gesture number
---@field message? string                # "invalid" of Inspector
---@field reset? boolean                 # "change" of Inspector caused by a revert
---@field title? string                  # "toggle" of Inspector: category
---@field color? number[]               # "change" of ColorPicker (`{ r, g, b, a }`); "action" of a color swatch
---@field hex? string                   # "change" of ColorPicker: "#rrggbb" (alpha only when below 1)
---@field r? number                     # "change" of ColorPicker: components in 0..1
---@field g? number
---@field b? number
---@field a? number
---@field s? number                     # "change" of the color plane: saturation and value in 0..1
---@field v? number
---@field checked? boolean              # "change" of Toolbar toggles
---@field index? integer                 # "change"/"activate"/"select" of lists, menus, tabs, dropdown, Stepper and Breadcrumb
---@field indices? integer[]             # "change" of RowView (multiple selection)
---@field item? any                      # "select" of Menu and Breadcrumb; "change" of Dropdown and Stepper
---@field node? table                    # "toggle" of Tree; "dock"/"undock" of Window (`GUI.DockNode`)
---@field expanded? boolean              # "toggle" of Tree
---@field open? boolean                  # "toggle" of Accordion
---@field link? table                    # "connect"/"disconnect" of GraphEditor (`GUI.GraphLink`)
---@field selection? table[]             # "select" of GraphEditor (selected nodes)
---@field port? integer                  # "linkrelease" of GraphEditor: source port
---@field output? boolean                # "linkrelease" of GraphEditor: the source is an output
---@field column? table                  # "sort" of Table
---@field desc? boolean                  # "sort" of Table
---@field state? string                  # "statechange" of Window
---@field data? any                      # Drag & Drop payload (`dragstart`/`dragmove`/`dragenter`/`dragover`/`dragleave`/`drop`/`dragend`)
---@field dragType? string               # Drag & Drop payload type
---@field source? GUI.Element            # Drag & Drop source element
---@field dropTarget? GUI.Element        # Drag & Drop resolved drop target
---@field dropIndex? integer             # Drag & Drop insertion index on target (`Tabs`/`List`/`Table`)
---@field accepted? boolean              # `dragend`: whether the drop was accepted
---@field canceled? boolean              # `dragend`: whether the drag was canceled
---@field from? integer                  # `tabmove`/`rowmove`: original 1-based index
---@field to? integer                    # `tabmove`/`rowmove`: new 1-based index
---@field tab? table                     # `tabmove` of Tabs
---@field file? love.DroppedFile|table|string # `filedrop` (`love.filedropped`)
---@field path? string                   # `filedrop` / `directorydrop`
---@field side? GUI.DockSide             # `dock` of Window
---@field icon? string                   # "iconclick" of List/Tree
---@field parent? table                  # "nodemove" of Tree
---@field zoom? number                   # "canvaszoom" of Canvas: current zoom scale factor
---@field panX? number                   # "canvaspan" / "canvaszoom" of Canvas: horizontal pan offset
---@field panY? number                   # "canvaspan" / "canvaszoom" of Canvas: vertical pan offset
---@field wx? number                     # "canvasdown" / "canvasup" / "canvasmove" / "canvaswheel": world X coordinate
---@field wy? number                     # "canvasdown" / "canvasup" / "canvasmove" / "canvaswheel": world Y coordinate
---@field vx? number                     # touch controls (Joystick/DPad/AimButton): horizontal direction, -1..1
---@field vy? number                     # touch controls: vertical direction, -1..1 (y grows down)
---@field magnitude? number              # touch controls (Joystick/AimButton): distance from the center, 0..1
---@field angle? number                  # "change" of Joystick/AimButton: radians; of SteeringWheel: degrees
---@field dir? string                    # "change" of DPad: direction name, nil when neutral
---@field aimed? boolean                 # "aim"/"cast" of AimButton: the finger was dragged to aim
local Event = {}
Event.__index = Event

---Stops the event from going up to the parent.
function Event:stopPropagation() self.stopped = true end

---Cancels the GUI's default action (e.g. changing focus on `mousedown`).
function Event:preventDefault() self.defaultPrevented = true end

--- fields.bubbles = false disables going up; fields.always = true delivers even to
--- disabled elements (used in mouseleave/blur to reset the visuals).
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
        -- `on` appends and `off` replaces the list (copy-on-write): iterating up to n is safe.
        for i = 1, #list do list[i](ev) end
    end
end

---Delivers the event to the target and, if `bubbles`, to the ancestors.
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

---Creates and dispatches an event.
---@param type GUI.EventType
---@param target GUI.Element
---@param fields? table
---@return GUI.Event
function Events.emit(type, target, fields)
    return Events.dispatch(Events.new(type, target, fields))
end

return Events
