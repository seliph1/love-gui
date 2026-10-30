-- Radio: marcar um desmarca os outros Radios do mesmo pai com o mesmo `group`.
-- Props: text, checked, group (string; sem grupo, o rádio é independente).
-- Clicar num rádio já marcado não o desmarca. Evento "change" em cada rádio afetado.
local prefix = (...):match("^(.*)%.[^.]+$")
local Checkable = require(prefix .. ".checkable")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de `GUI.Radio.new`.
---@class GUI.RadioProps : GUI.CheckableProps
---@field group? string              # rádios do mesmo pai e grupo se excluem

---Botão de rádio. Evento `"change"` (`ev.value`) em cada rádio afetado.
---@class GUI.Radio : GUI.Checkable
---@field new fun(props?: GUI.RadioProps): GUI.Radio
---@field group string|nil
local Radio = Checkable:extend()
Radio.styleName = "radio"
Radio.isRadio = true

function Radio:setChecked(checked, silent)
    local changed = Checkable.setChecked(self, checked, silent)
    if changed and self.checked and self.group and self.parent then
        for _, sib in ipairs(self.parent.children) do
            if sib ~= self and sib.group == self.group and sib.isRadio then
                Checkable.setChecked(sib, false, silent)
            end
        end
    end
    return changed
end

function Radio:toggle()
    if self:isEnabled() and not self.checked then self:setChecked(true) end
end

function Radio:drawIndicator(r, x, y, size)
    -- `indicatorPaint` (opcional, do tema): desenha o indicador inteiro
    if Style.paint(self, r, "indicatorPaint", x, y, size, size) then return end
    if Style.drawSkin(self, r, "skin", x, y, size, size) then
        -- com skin, a marca é um círculo (cor `mark`) por cima, a menos que a imagem já a traga
        if self.checked and self:getStyle("markCircle", false) then
            local m = math.max(2, math.floor(size / 4))
            r:rect(x + m, y + m, size - 2 * m, size - 2 * m, self:getStyle("mark"), size / 2 - m)
        end
        return
    end
    local half = size / 2
    r:rect(x, y, size, size, self:getStyle("bg"), half)
    local bw = self:getStyle("borderWidth", 0)
    if bw > 0 then r:border(x, y, size, size, self:getStyle("borderColor"), bw, half) end
    if self.checked then
        local m = math.max(2, math.floor(size / 4))
        r:rect(x + m, y + m, size - 2 * m, size - 2 * m, self:getStyle("mark"), half - m)
    end
end

return Radio
