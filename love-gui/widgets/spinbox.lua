-- SpinBox: campo numérico com botões de incremento/decremento (um TextInput de uma linha).
-- Props: value (min), min (0), max (100), step (1), decimals (derivado de `step` se omitido).
-- Evento "change" com `ev.value` (só quando o valor muda; o "change" de texto do TextInput não
-- é emitido aqui). "submit" (Enter) e `getText()` continuam valendo.
-- O texto digitado só vira valor ao confirmar (Enter, perder o foco, setas/botões): vira número,
-- é ajustado a `step` (a partir de `min`) e limitado a [min, max]; texto inválido volta ao valor atual.
-- Teclado (focado): Cima/Baixo somam/subtraem `step`; PageUp/PageDown, 10 passos; roda do mouse
-- (só com foco) idem. Os botões repetem enquanto pressionados.
-- API: getValue, setValue(v, silent), setRange(min, max), commit().
-- Estilo (`spinbox`, herda de `input`): spinWidth (largura da coluna de botões, 16), spinInset
-- (distância da borda direita, 1), button/buttonActive/arrow/borderColor (sem skin) e `spinSkin`
-- (imagem dos dois botões empilhados, no tamanho original, centralizada na altura).
-- Com `spinSplit = true` os botões ficam um em cada ponta (menos à esquerda, mais à direita),
-- com as skins `spinDecSkin`/`spinIncSkin`; o texto não é reservado: use `padding` >= spinWidth + spinInset.
local prefix = (...):match("^(.*)%.[^.]+$")
local TextInput = require(prefix .. ".text_input")
local Scrollbar = require(prefix .. ".scrollbar")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local REPEAT_DELAY, REPEAT_INTERVAL = 0.4, 0.05

---Propriedades de `GUI.SpinBox.new`.
---@class GUI.SpinBoxProps : GUI.TextInputProps
---@field value? number
---@field min? number                   # padrão 0
---@field max? number                   # padrão 100
---@field step? number                  # padrão 1
---@field decimals? integer

---Campo numérico com botões de incremento. Evento `"change"` (`ev.value`).
---@class GUI.SpinBox : GUI.TextInput
---@field new fun(props?: GUI.SpinBoxProps): GUI.SpinBox
---@field value number
---@field min number
---@field max number
---@field step number
local SpinBox = TextInput:extend()
SpinBox.styleName = "spinbox"

-- Casas decimais de `step` (0.25 -> 2), no máximo 6.
local function decimalsOf(step)
    local frac = string.format("%.6f", step):match("%.(%d+)$") or ""
    return #frac:gsub("0+$", "")
end

-- Só dígitos, separador decimal e sinal; o filtro do InputField devolve true para REMOVER.
local function removeChar(c) return not c:find("^[%d%.,%-+]$") end

function SpinBox:create(props)
    local p = {}
    for k, v in pairs(props or {}) do p[k] = v end
    p.scrollbars, p.text, p.password = false, nil, nil
    local el = TextInput.create(self, p)
    el.min, el.max, el.step = el.min or 0, el.max or 100, el.step or 1
    el.decimals = el.decimals or decimalsOf(el.step)
    el.value = el:_clamp(el.value or el.min)
    el.field:setFilter(removeChar)
    el:_showValue()
    return el
end

---------------------------------------------------------------------------
-- Valor
---------------------------------------------------------------------------

-- Ajusta `v` a `step` (a partir de `min`) e aos limites, sem ruído de ponto flutuante.
function SpinBox:_clamp(v)
    if self.step > 0 then v = self.min + math.floor((v - self.min) / self.step + 0.5) * self.step end
    v = math.min(math.max(v, self.min), self.max)
    return tonumber(string.format("%." .. self.decimals .. "f", v))
end

function SpinBox:_format(v)
    return string.format("%." .. self.decimals .. "f", v)
end

function SpinBox:_showValue()
    TextInput.setText(self, self:_format(self.value), true)
end

---@return number
function SpinBox:getValue() return self.value end

---@param v number
---@param silent? boolean
function SpinBox:setValue(v, silent)
    v = self:_clamp(v)
    local changed = v ~= self.value
    self.value = v
    self:_showValue()
    if changed and not silent then self:emit("change", { value = v }) end
    return changed
end

---@param min number
---@param max number
function SpinBox:setRange(min, max)
    self.min, self.max = min, math.max(min, max)
    self:setValue(self.value)
end

--- Converte o texto digitado em valor (ou volta ao valor atual se não for um número).
---Confirma o texto digitado como valor.
function SpinBox:commit()
    local n = tonumber((self.field:getText():gsub(",", ".")))
    if n then self:setValue(n) else self:_showValue() end
end

---Soma `n` passos ao valor.
---@param n number
function SpinBox:stepBy(n)
    if not self:isEnabled() then return end
    self:commit()
    self:setValue(self.value + n * self.step)
end

-- O texto não gera "change": o evento do SpinBox é o de valor.
function SpinBox:_notify() end

---------------------------------------------------------------------------
-- Geometria dos botões
---------------------------------------------------------------------------

function SpinBox:_spinWidth() return self:getStyle("spinWidth", 16) end
function SpinBox:_spinInset() return self:getStyle("spinInset", 1) end

function SpinBox:_split() return self:getStyle("spinSplit", false) end

function SpinBox:_rightInset()
    if self:_split() then return 0 end
    return self:_spinWidth() + self:_spinInset()
end

-- Direção do botão em (lx, ly) locais: 1 (aumentar), -1 (diminuir) ou nil fora dos botões.
function SpinBox:_buttonAt(lx, ly)
    if self:_split() then
        local sw, inset = self:_spinWidth(), self:_spinInset()
        if lx >= inset and lx < inset + sw then return -1 end
        if lx >= self.w - sw - inset and lx < self.w - inset then return 1 end
        return nil
    end
    if lx < self.w - self:_rightInset() or lx >= self.w - self:_spinInset() then return nil end
    return ly < self.h / 2 and 1 or -1
end

---------------------------------------------------------------------------
-- Eventos
---------------------------------------------------------------------------

---@param dt number
function SpinBox:updateSelf(dt)
    TextInput.updateSelf(self, dt)
    local dir = self._held
    if not dir then return end
    self._holdTime = self._holdTime + dt
    while self._holdTime >= self._holdNext do
        self._holdTime = self._holdTime - self._holdNext
        self._holdNext = REPEAT_INTERVAL
        self:stepBy(dir)
    end
end

function SpinBox:_release()
    if not self._held then return false end
    self._held, self.pressed = nil, false
    self:releaseMouse()
    return true
end

---@param enabled boolean
function SpinBox:setEnabled(enabled)
    TextInput.setEnabled(self, enabled)
    if not self.enabled then self:_release() end
end

function SpinBox:handleEvent(ev)
    local t = ev.type
    if ev.target ~= self then return TextInput.handleEvent(self, ev) end
    if t == "mousedown" and ev.button == 1 then
        local dir = self:_buttonAt(ev.lx, ev.ly)
        if dir then
            if not self:isEnabled() then return end
            self:focus()
            self._held, self.pressed = dir, true
            self._holdTime, self._holdNext = 0, REPEAT_DELAY
            self:captureMouse()
            self:stepBy(dir)
            ev:preventDefault()
            return
        end
    elseif t == "mousemove" and self._held then
        return
    elseif t == "mouseup" and ev.button == 1 and self:_release() then
        return
    elseif t == "wheel" and self:isFocused() then
        if ev.dy ~= 0 then self:stepBy(ev.dy > 0 and 1 or -1) end
        ev:preventDefault()
        ev:stopPropagation() -- a roda ajusta o valor; não rola o pai
        return
    elseif t == "keydown" then
        local key = ev.key
        if key == "up" or key == "down" then
            self:stepBy(key == "up" and 1 or -1)
            ev:preventDefault()
            return
        elseif key == "pageup" or key == "pagedown" then
            self:stepBy(key == "pageup" and 10 or -10)
            ev:preventDefault()
            return
        elseif key == "return" or key == "kpenter" then
            self:commit() -- antes de "submit", que então já vê o texto normalizado
        end
    elseif t == "blur" then
        self:_release()
        self:commit()
    end
    TextInput.handleEvent(self, ev)
end

function SpinBox:onDestroy()
    TextInput.onDestroy(self)
    self:_release()
end

---------------------------------------------------------------------------
-- Desenho
---------------------------------------------------------------------------

function SpinBox:drawSelf(r, x, y)
    TextInput.drawSelf(self, r, x, y)
    local sw, inset = self:_spinWidth(), self:_spinInset()
    if self:_split() then
        Style.drawIcon(self, r, "spinDecSkin", x + inset, y, sw, self.h)
        Style.drawIcon(self, r, "spinIncSkin", x + self.w - sw - inset, y, sw, self.h)
        return
    end
    local bx = x + self.w - sw - inset
    -- `spinPaint` (do tema) ou `spinSkin` (imagem): os dois botões empilhados
    if Style.paint(self, r, "spinPaint", bx, y, sw, self.h) then return end
    if Style.drawIcon(self, r, "spinSkin", bx, y, sw, self.h) then return end

    local half = math.floor(self.h / 2)
    local arrow, bwid = self:getStyle("arrow"), self:getStyle("borderWidth", 0)
    for k = 0, 1 do
        local dir = k == 0 and 1 or -1
        local by, bh = y + k * half, k == 0 and half or self.h - half
        local active = self.pressed and self._held == dir
        r:rect(bx, by, sw, bh, self:getStyle(active and "buttonActive" or "button"))
        if bwid > 0 then r:border(bx, by, sw, bh, self:getStyle("borderColor"), bwid) end
        -- Scrollbar.drawArrow: -1 aponta para cima, 1 para baixo
        if arrow then Scrollbar.drawArrow(r, bx, by, sw, bh, true, -dir, arrow) end
    end
end

return SpinBox
