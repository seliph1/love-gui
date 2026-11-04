-- ButtonCluster: group of up to four round action buttons in a diamond, like the face buttons of a gamepad.
--
-- Props:
--   buttons       list of button specs: { id, text, icon, position, cooldown, ... }. Every spec field except `position`
--                 becomes a `GUI.TouchButton` prop (text, icon, cooldown, showCooldownText, style, enabled, ...).
--                 `position` is "top" | "right" | "bottom" | "left"; specs without one take the free positions in
--                 the order bottom, right, left, top.
--   size          side of the whole cluster in px (default 150).
--   buttonRadius  radius of each button (default 0.2 * size).
-- Each finger drives its own button, so several can be held at once. The cluster itself takes no touches:
-- the gaps between the buttons fall through to whatever is underneath (e.g. a look pad).
-- Events (on the cluster; `ev.item` is the spec, `ev.index` its place in `buttons`): "press", "release", "action",
-- "blocked", "ready".
-- API: getButton(idOrIndex) -> GUI.TouchButton, isDown(idOrIndex).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local TouchButton = require(prefix .. ".touch_button")

local DEFAULT_ORDER = { "bottom", "right", "left", "top" }
local OFFSETS = { top = { 0, -1 }, right = { 1, 0 }, bottom = { 0, 1 }, left = { -1, 0 } }
local FORWARDED = { "press", "release", "action", "blocked", "ready" }

---@class GUI.ButtonClusterItem : GUI.TouchButtonProps
---@field id? string
---@field position? "top"|"right"|"bottom"|"left"

---Properties of `GUI.ButtonCluster.new`.
---@class GUI.ButtonClusterProps : GUI.ElementProps
---@field buttons? GUI.ButtonClusterItem[]
---@field size? number
---@field buttonRadius? number

---Diamond of up to four touch buttons. Forwards `"press"`, `"release"`, `"action"`, `"blocked"` and `"ready"`.
---@class GUI.ButtonCluster : GUI.Widget
---@field new fun(props?: GUI.ButtonClusterProps): GUI.ButtonCluster
---@field buttons GUI.ButtonClusterItem[]
---@field size number
---@field buttonRadius number|nil
local ButtonCluster = Widget:extend()

function ButtonCluster:create(props)
    local el = Widget.create(self, props)
    el.size = el.size or 150
    el.hittable = false
    el.buttons = el.buttons or {}
    el._controls = {}

    local taken = {}
    for _, spec in ipairs(el.buttons) do
        if spec.position then taken[spec.position] = true end
    end
    local nextFree = 1
    for index, spec in ipairs(el.buttons) do
        assert(index <= 4, "ButtonCluster: at most four buttons")
        if not spec.position then
            while taken[DEFAULT_ORDER[nextFree]] do nextFree = nextFree + 1 end
            spec.position = DEFAULT_ORDER[nextFree]
            taken[spec.position] = true
        end
        assert(OFFSETS[spec.position], "ButtonCluster: unknown position '" .. tostring(spec.position) .. "'")

        local bprops = { w = 1, h = 1 }
        for k, v in pairs(spec) do
            if k ~= "position" then bprops[k] = v end
        end
        local control = TouchButton.new(bprops)
        for _, evType in ipairs(FORWARDED) do
            control:on(evType, function(ev)
                el:emit(evType, { item = spec, index = index, x = ev.x, y = ev.y, inside = ev.inside, cancelled = ev.cancelled,
                    always = ev.cancelled or nil }) -- a cancel caused by disabling the cluster must still arrive
            end)
        end
        el._controls[index] = control
        el:add(control)
    end
    return el
end

---@return number w
---@return number h
function ButtonCluster:measureSelf()
    return self.size, self.size
end

-- Index of the button with the given id, or the number itself.
function ButtonCluster:_indexOf(idOrIndex)
    if type(idOrIndex) == "number" then return idOrIndex end
    for i, spec in ipairs(self.buttons) do
        if spec.id == idOrIndex then return i end
    end
end

---@param idOrIndex string|integer
---@return GUI.TouchButton|nil
function ButtonCluster:getButton(idOrIndex)
    local i = self:_indexOf(idOrIndex)
    return i and self._controls[i] or nil
end

---@param idOrIndex string|integer
---@return boolean
function ButtonCluster:isDown(idOrIndex)
    local b = self:getButton(idOrIndex)
    return b ~= nil and b:isDown()
end

function ButtonCluster:layoutSelf()
    local side = math.min(self.w, self.h)
    local br = self.buttonRadius or side * 0.2
    local reach = side / 2 - br
    local cx, cy = self.w / 2, self.h / 2
    for index, spec in ipairs(self.buttons) do
        local off = OFFSETS[spec.position]
        self._controls[index]:_setBounds(cx + off[1] * reach - br, cy + off[2] * reach - br, br * 2, br * 2)
    end
end

return ButtonCluster
