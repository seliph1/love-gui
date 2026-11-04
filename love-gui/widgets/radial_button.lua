-- RadialButton: touch button that opens a radial (pie) menu while it is held, like the weapon wheel of a mobile game.
-- Hold the button, drag toward a slice and lift the finger to choose it; lift over the center hub, or cancel
-- by any other means, to pick nothing. A quick tap (shorter than `holdTime`) is a normal "action" instead.
--
-- Extends `GUI.TouchButton` (text, icon, size, cooldown, ... work the same; here the cooldown starts after a choice).
-- Props:
--   items      slices, as in `GUI.RadialMenu` ({ id, text, icon, color, enabled, action }).
--   holdTime   seconds the finger must stay down before the wheel opens (default 0.15; 0 = opens on press).
--   anchor     where the wheel is centered: "touch" (default, where the finger landed) or "button".
--   radial     extra `GUI.RadialMenu` props (innerRadius, outerRadius, startAngle, sweep, sliceGap, ...).
-- The slice is picked by direction only: dragging farther than the outer radius keeps it selected.
-- Events: "press", "open" (the wheel appeared), "change" ({ item, index } highlighted slice), "select" ({ item, index }),
-- "cancel" (lifted without a choice), "release", "action" (a tap), "blocked", "ready".
-- API: isMenuOpen(), getMenu() -> GUI.RadialMenu|nil.
local prefix = (...):match("^(.*)%.[^.]+$")
local TouchButton = require(prefix .. ".touch_button")
local RadialMenu = require(prefix .. ".radial_menu")

---Properties of `GUI.RadialButton.new`.
---@class GUI.RadialButtonProps : GUI.TouchButtonProps
---@field items? GUI.RadialMenuItem[]
---@field holdTime? number
---@field anchor? "touch"|"button"
---@field radial? GUI.RadialMenuProps

---Touch button with a hold-and-drag radial menu.
---@class GUI.RadialButton : GUI.TouchButton
---@field new fun(props?: GUI.RadialButtonProps): GUI.RadialButton
---@field items GUI.RadialMenuItem[]
---@field holdTime number
---@field anchor "touch"|"button"
---@field radial GUI.RadialMenuProps
local RadialButton = TouchButton:extend()

function RadialButton:create(props)
    local el = TouchButton.create(self, props)
    el.items = el.items or {}
    if el.holdTime == nil then el.holdTime = 0.15 end
    el.anchor = el.anchor or "touch"
    el._menu = nil
    el._held = 0
    return el
end

---@return boolean
function RadialButton:isMenuOpen()
    return self._menu ~= nil
end

---@return GUI.RadialMenu|nil
function RadialButton:getMenu()
    return self._menu
end

-- Opens the wheel centered on (gx, gy) and starts following the finger.
function RadialButton:_openMenu(gx, gy)
    local ctx = self:getContext()
    if self._menu or not ctx then return end
    local mprops = {}
    for k, v in pairs(self.radial or {}) do mprops[k] = v end
    mprops.items = self.items
    local menu = RadialMenu.new(mprops)
    menu._holdDriven = true
    menu:on("select", function(ev) self:emit("select", { item = ev.item, index = ev.index }) end)
    menu:on("change", function(ev) self:emit("change", { item = ev.item, index = ev.index }) end)
    self._menu = menu
    menu:popup(ctx, gx, gy)
    self:emit("open", {})
    self:_follow(self._lastGx, self._lastGy)
end

-- Highlights the slice in the direction of the finger.
function RadialButton:_follow(gx, gy)
    local menu = self._menu
    if not menu then return end
    local lx, ly = menu:toLocal(gx, gy)
    menu:highlightItem(menu:getSliceUnder(lx, ly, true))
end

function RadialButton:onPointerDown(id, lx, ly, gx, gy)
    if not self:_canPress(lx, ly) then return false end
    self.pressed = true
    self._held = 0
    self._downGx, self._downGy = gx, gy
    self:emit("press", { x = gx, y = gy })
    if self.holdTime <= 0 then self:_openMenu(self:_menuCenter()) end
    return true
end

function RadialButton:_menuCenter()
    if self.anchor == "button" then
        local gx, gy = self:getGlobalPosition()
        return gx + self.w / 2, gy + self.h / 2
    end
    return self._downGx, self._downGy
end

function RadialButton:onPointerMove(id, lx, ly, gx, gy)
    self:_follow(gx, gy)
end

function RadialButton:onPointerUp(id, lx, ly, gx, gy, cancelled)
    local menu = self._menu
    if not menu then
        TouchButton.onPointerUp(self, id, lx, ly, gx, gy, cancelled)
        return
    end
    self._menu = nil
    self.pressed = false
    local index = menu.highlight
    local item = index and index > 0 and menu.items[index] or nil
    if item and item.enabled ~= false and not cancelled then
        menu:selectItem(index) -- runs the item's action and emits "select" (forwarded)
        if self.cooldown and self.cooldown > 0 then self:startCooldown() end
    else
        self:emit("cancel", {})
    end
    menu:close()
    self:emit("release", { x = gx, y = gy, inside = false, cancelled = cancelled })
end

function RadialButton:updateSelf(dt)
    TouchButton.updateSelf(self, dt)
    if self._ptr ~= nil and not self._menu then
        self._held = self._held + dt
        if self._held >= self.holdTime then self:_openMenu(self:_menuCenter()) end
    end
end

return RadialButton
