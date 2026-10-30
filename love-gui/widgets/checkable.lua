-- Base de Checkbox/Radio/Toggle: estado `checked`, texto opcional, clique/Espaço alterna.
-- Evento "change" com `ev.value` (novo valor). setChecked(v, silent) não dispara evento
-- quando `silent` é verdadeiro. Subclasses implementam drawIndicator(r, x, y, size).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de Checkbox/Radio/Toggle.
---@class GUI.CheckableProps : GUI.ElementProps
---@field text? string
---@field checked? boolean

---Base de Checkbox/Radio/Toggle. Evento `"change"` com `ev.value`.
---@class GUI.Checkable : GUI.Widget
---@field text string
---@field checked boolean
local Checkable = Widget:extend()

function Checkable:create(props)
    local el = Widget.create(self, props)
    el.text = el.text or ""
    el.checked = not not el.checked
    el.focusable = true
    return el
end

---@param text any
function Checkable:setText(text)
    self:_set("text", tostring(text))
end

--- Tamanho do indicador (quadrado/trilho) e espaço entre ele e o texto.
---@return number
function Checkable:indicatorSize()
    return self:getStyle("indicatorSize", 14)
end

---@param checked boolean
---@param silent? boolean  # true = sem evento "change"
---@return boolean changed
function Checkable:setChecked(checked, silent)
    checked = not not checked
    if self.checked == checked then return false end
    self.checked = checked
    if not silent then self:emit("change", { value = checked }) end
    return true
end

--- Ação do usuário (clique/teclado). Radio sobrescreve para não desmarcar.
function Checkable:toggle()
    if self:isEnabled() then self:setChecked(not self.checked) end
end

---@return number w
---@return number h
function Checkable:measureSelf()
    local size, pad = self:indicatorSize(), self:getStyle("padding", 6)
    local tw, th = self:measureText(self.text)
    local iw = self.indicatorWidth and self:indicatorWidth() or size
    local w = iw + (tw > 0 and pad + tw or 0)
    return w, math.max(size, th)
end

function Checkable:handleEvent(ev)
    local t = ev.type
    if t == "click" and ev.button == 1 then
        self:toggle()
    elseif t == "keydown" and ev.target == self and ev.key == "space" and not ev.isrepeat then
        self:toggle()
        ev:preventDefault()
    end
end

function Checkable:drawSelf(r, x, y)
    local size, pad = self:indicatorSize(), self:getStyle("padding", 6)
    local iw = self.indicatorWidth and self:indicatorWidth() or size
    self:drawIndicator(r, x, y + math.floor((self.h - size) / 2), size)
    if self.text ~= "" then
        local tx = x + iw + pad
        local shadow = not self:isEnabled() and self:getStyle("disabledShadow") or nil
        r:printInShadow(self.text, tx, y, self.w - (tx - x), self.h, "left",
            self:getStyle("fg"), Style.font(self, r), shadow)
    end
end

return Checkable
