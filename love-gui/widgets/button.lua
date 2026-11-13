-- Button: fires "action" on click (left button) or with Enter/Space when focused.
-- Props: text, align, icon (name in render/icons.lua), iconPosition ("left"|"right"), iconSize. `pressed` state while the mouse is held down (with capture).
-- Optional style `glowSkin` (+ `glowColor`, `glowAlpha`, `glowSpeed`): gradient glow that
-- rises and falls gradually (`self.glow`, 0..1) as the mouse enters and leaves the button.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Icons = require(base .. ".render.icons")

---Properties of `GUI.Button.new`.
---@class GUI.ButtonProps : GUI.ElementProps
---@field text? string
---@field align? GUI.Align           # default "center"
---@field icon? string               # icon (render/icons.lua): "name" or "set:name"
---@field iconPosition? "left"|"right"  # default "left"
---@field iconSize? number           # side in px (default: the atlas')

---Button. `"action"` event on click (left button) or with Enter/Space when focused.
---Short form: `Button("Save", onSave)` or `Button("Save", onSave, { icon = "disk" })`.
---@class GUI.Button : GUI.Widget
---@overload fun(props?: GUI.ButtonProps): GUI.Button
---@overload fun(text: string, onAction?: GUI.Listener, props?: GUI.ButtonProps): GUI.Button
---@field new fun(props?: GUI.ButtonProps): GUI.Button
---@field text string
---@field align GUI.Align|nil
---@field icon string|nil
---@field iconPosition "left"|"right"|nil
---@field iconSize number|nil
---@field pressed boolean|nil         # while the mouse is held down
---@field glow number|nil             # 0..1, glow of the `glowSkin` style
local Button = Widget:extend()
Button.styleName = "button"
Button.positional = { "text" }
Button.positionalEvent = "action"

function Button:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    el.focusable = true
    if props then
        if type(props.action) == "function" then
            el:on("action", props.action)
        end
        if type(props.onClick) == "function" then
            el:on("click", props.onClick)
        end
    end
    return el
end

---@param text any
function Button:setText(text)
    self:_set("text", tostring(text))
end

---@param enabled boolean
function Button:setEnabled(enabled)
    Widget.setEnabled(self, enabled)
    if not self.enabled then self:_cancelPress() end
end

---@param icon string|nil
function Button:setIcon(icon)
    self:_set("icon", icon)
end

-- Icon side in px (0 without a valid icon).
function Button:_iconSize()
    if not self.icon then return 0 end
    local n = Icons.size(self.icon)
    if n == 0 then return 0 end
    return self.iconSize or n
end

function Button:_cancelPress()
    self.pressed = false
    self:releaseMouse()
end

--- Fires the action (also useful to trigger the button from code). Ignored if disabled.
function Button:activate()
    if self:isEnabled() then self:emit("action") end
end

local WHITE = { 1, 1, 1 }
local DISABLED_ICON = { 1, 1, 1, 0.45 }
local glowColor = { 1, 1, 1, 1 } -- reused on every draw (avoids allocating per frame)

---@param dt number
function Button:updateSelf(dt)
    local ctx = self.ctx or self:getContext()
    local glow = self.glow or 0
    local active = self.pressed or (ctx ~= nil and ctx.input.hovered == self)
    if glow == 0 and not active then return end
    local want = (active and ctx and self:isEnabled()) and 1 or 0
    if glow == want or not self:getStyle("glowSkin") then return end
    local step = dt * self:getStyle("glowSpeed", 6)
    self.glow = want > glow and math.min(want, glow + step) or math.max(want, glow - step)
end

---@param r GUI.Renderer
---@param x number
---@param y number
function Button:drawGlow(r, x, y)
    local glow = self.glow
    if not glow or glow <= 0 then return end
    local patch = Style.skin(self, "glowSkin")
    if not patch then return end
    local c = self:getStyle("glowColor", WHITE)
    glowColor[1], glowColor[2], glowColor[3] = c[1], c[2], c[3]
    glowColor[4] = (c[4] or 1) * self:getStyle("glowAlpha", 0.4) * glow
    -- with rounded corners the glow goes in 1px so it does not leak out of the tips
    local inset = (self:getStyle("radius", 0) or 0) > 0 and 1 or 0
    r:ninePatch(patch, x + inset, y + inset, self.w - 2 * inset, self.h - 2 * inset, glowColor)
end

---@return number w
---@return number h
function Button:measureSelf()
    local pad = self:getStyle("padding", 6)
    local w, h = self:measureText(self.text)
    local is = self:_iconSize()
    if is > 0 then
        w = w + is + (w > 0 and self:getStyle("iconGap", 4) or 0)
        h = math.max(h, is)
    end
    return w + 2 * pad, h + pad
end

function Button:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 then
        self.pressed = true
        if not ev.istouch then self:captureMouse() end
    elseif t == "mouseup" and ev.button == 1 then
        self.pressed = false
        self:releaseMouse()
    elseif t == "click" and ev.button == 1 then
        self:activate()
    elseif t == "keydown" and ev.target == self and not ev.isrepeat
        and (ev.key == "return" or ev.key == "space" or ev.key == "kpenter") then
        self:activate()
        ev:preventDefault()
    elseif t == "blur" then
        self.pressed = false
    end
end

function Button:drawSelf(r, x, y)
    local enabled, states, nstates, theme = Style.drawBackground(self, r, x, y)
    if self.glow and self.glow > 0 then
        self:drawGlow(r, x, y)
    end
    local resolveWith = Style.resolveWith
    local pad = resolveWith(self, theme, states, nstates, "padding", 6)
    -- `pressedOffset` (px): the text moves down with the button; `disabledShadow`: embossed disabled text
    local off = self.pressed and enabled and resolveWith(self, theme, states, nstates, "pressedOffset", 0) or 0
    local shadow = not enabled and resolveWith(self, theme, states, nstates, "disabledShadow") or nil
    local fg = resolveWith(self, theme, states, nstates, "fg")
    local font = Style.font(self, r, states, nstates, theme)
    local is = self.icon and self:_iconSize() or 0
    if is == 0 then
        r:printInShadow(self.text, x + pad + off, y + off, self.w - 2 * pad, self.h, self.align or "center",
            fg, font, shadow)
        return
    end
    -- icon + text form a block aligned by `align` inside the content area
    local tw = self.text ~= "" and font:getWidth(self.text) or 0
    local gap = tw > 0 and resolveWith(self, theme, states, nstates, "iconGap", 4) or 0
    local block = is + gap + tw
    local inner = self.w - 2 * pad
    local align = self.align or "center"
    local bx = x + pad + off
    if align == "center" then bx = bx + math.max(0, (inner - block) / 2)
    elseif align == "right" then bx = bx + math.max(0, inner - block) end
    local right = self.iconPosition == "right"
    local ix = right and bx + tw + gap or bx
    local tx = right and bx or bx + is + gap
    r:icon(self.icon, ix, y + off + (self.h - is) / 2, is, not enabled and DISABLED_ICON or nil)
    if tw > 0 then
        r:printInShadow(self.text, tx, y + off, tw, self.h, "left", fg, font, shadow)
    end
end

return Button
