-- Button: dispara "action" ao clicar (botão esquerdo) ou com Enter/Espaço quando focado.
-- Props: text, align. Estado `pressed` enquanto o mouse está pressionado (com captura).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local Button = Widget:extend()
Button.styleName = "button"

function Button:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    el.focusable = true
    return el
end

function Button:setText(text)
    self:_set("text", tostring(text))
end

function Button:setEnabled(enabled)
    Widget.setEnabled(self, enabled)
    if not self.enabled then self:_cancelPress() end
end

function Button:_cancelPress()
    self.pressed = false
    self:releaseMouse()
end

-- Dispara a ação (também útil para acionar o botão por código). Ignorado se desativado.
function Button:activate()
    if self:isEnabled() then self:emit("action") end
end

function Button:measureSelf()
    local pad = self:getStyle("padding", 6)
    local w, h = self:measureText(self.text)
    return w + 2 * pad, h + pad
end

function Button:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 then
        self.pressed = true
        self:captureMouse()
    elseif t == "mouseup" and ev.button == 1 then
        self.pressed = false
        self:releaseMouse()
    elseif t == "click" and ev.button == 1 then
        self:activate()
    elseif t == "keydown" and ev.target == self and not ev.isrepeat
        and (ev.key == "return" or ev.key == "space") then
        self:activate()
        ev:preventDefault()
    elseif t == "blur" then
        self.pressed = false
    end
end

function Button:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local pad = self:getStyle("padding", 6)
    r:printIn(self.text, x + pad, y, self.w - 2 * pad, self.h, self.align or "center",
        self:getStyle("fg"), Style.font(self, r))
end

return Button
