-- Button: dispara "action" ao clicar (botão esquerdo) ou com Enter/Espaço quando focado.
-- Props: text, align. Estado `pressed` enquanto o mouse está pressionado (com captura).
-- Estilo opcional `glowSkin` (+ `glowColor`, `glowAlpha`, `glowSpeed`): brilho em degradê que
-- sobe e desce gradualmente (`self.glow`, 0..1) conforme o mouse entra e sai do botão.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de `GUI.Button.new`.
---@class GUI.ButtonProps : GUI.ElementProps
---@field text? string
---@field align? GUI.Align           # padrão "center"

---Botão. Evento `"action"` ao clicar (botão esquerdo) ou com Enter/Espaço quando focado.
---@class GUI.Button : GUI.Widget
---@field new fun(props?: GUI.ButtonProps): GUI.Button
---@field text string
---@field align GUI.Align|nil
---@field pressed boolean|nil         # enquanto o mouse está pressionado
---@field glow number|nil             # 0..1, brilho do estilo `glowSkin`
local Button = Widget:extend()
Button.styleName = "button"

function Button:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    el.focusable = true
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

function Button:_cancelPress()
    self.pressed = false
    self:releaseMouse()
end

--- Dispara a ação (também útil para acionar o botão por código). Ignorado se desativado.
function Button:activate()
    if self:isEnabled() then self:emit("action") end
end

local WHITE = { 1, 1, 1 }
local glowColor = { 1, 1, 1, 1 } -- reaproveitada em todo desenho (evita alocar por quadro)

---@param dt number
function Button:updateSelf(dt)
    local ctx = self:getContext()
    local want = 0
    if ctx and self:isEnabled() and (self.pressed or ctx.input.hovered == self) then want = 1 end
    local glow = self.glow or 0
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
    r:ninePatch(patch, x, y, self.w, self.h, glowColor)
end

---@return number w
---@return number h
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
    self:drawGlow(r, x, y)
    local pad = self:getStyle("padding", 6)
    -- `pressedOffset` (px): o texto desce junto com o botão; `disabledShadow`: relevo do texto desativado
    local off = self.pressed and self:isEnabled() and self:getStyle("pressedOffset", 0) or 0
    local shadow = not self:isEnabled() and self:getStyle("disabledShadow") or nil
    r:printInShadow(self.text, x + pad + off, y + off, self.w - 2 * pad, self.h, self.align or "center",
        self:getStyle("fg"), Style.font(self, r), shadow)
end

return Button
