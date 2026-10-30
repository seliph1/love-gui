-- Scrollbar: barra de rolagem (trilho + polegar), vertical por padrão.
-- Props: vertical (true), total (tamanho do conteúdo), page (tamanho visível),
--        value (deslocamento, 0..total-page), step (passo da roda, 20).
-- Evento "change" com `ev.value` quando o usuário (ou setValue sem `silent`) muda o valor.
-- Arraste do polegar com captura do mouse; clicar no trilho rola uma página; roda do mouse.
-- Só faz sentido quando total > page (`isScrollable()`); o dono costuma escondê-la senão.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")

local Scrollbar = Widget:extend()
Scrollbar.styleName = "scrollbar"

function Scrollbar:create(props)
    local el = Widget.create(self, props)
    if el.vertical == nil then el.vertical = true end
    el.total, el.page = el.total or 0, el.page or 0
    el.step = el.step or 20
    el.value = 0
    el:setValue(props and props.value or 0, true)
    return el
end

function Scrollbar:getMax()
    return math.max(0, self.total - self.page)
end

function Scrollbar:isScrollable()
    return self.total > self.page and self.page > 0
end

function Scrollbar:setRange(total, page)
    self.total, self.page = total, page
    self:setValue(self.value, true)
end

function Scrollbar:setValue(v, silent)
    v = math.min(math.max(v, 0), self:getMax())
    if v == self.value then return false end
    self.value = v
    if not silent then self:emit("change", { value = v }) end
    return true
end

-- Eixo principal: comprimento do trilho e coordenada local relevante.
function Scrollbar:_length()
    return self.vertical and self.h or self.w
end

-- Posição e comprimento do polegar, em px locais ao longo do eixo.
function Scrollbar:_thumb()
    local len = self:_length()
    local max = self:getMax()
    if max <= 0 or self.total <= 0 then return 0, len end
    local tl = math.max(self:getStyle("minThumb", 16), len * self.page / self.total)
    tl = math.min(tl, len)
    return (len - tl) * (self.value / max), tl
end

function Scrollbar:handleEvent(ev)
    local t = ev.type
    local pos = self.vertical and ev.ly or ev.lx
    if t == "mousedown" and ev.button == 1 then
        local tp, tl = self:_thumb()
        if pos >= tp and pos < tp + tl then
            self.dragging, self.pressed = true, true
            self._grab = pos - tp
            self:captureMouse()
        else
            local dir = pos < tp and -1 or 1 -- trilho: uma página para o lado do clique
            self:setValue(self.value + dir * math.max(self.page - self.step, self.step))
        end
        ev:stopPropagation()
    elseif t == "mousemove" and self.dragging then
        local _, tl = self:_thumb()
        local span = self:_length() - tl
        if span > 0 then
            self:setValue((pos - self._grab) / span * self:getMax())
        end
    elseif t == "mouseup" and ev.button == 1 then
        self.dragging, self.pressed = false, false
        self:releaseMouse()
    elseif t == "wheel" and self:isScrollable() then
        self:setValue(self.value - ev.dy * self.step)
        ev:stopPropagation()
    elseif t == "blur" then
        self.dragging, self.pressed = false, false
    end
end

function Scrollbar:drawSelf(r, x, y)
    local radius = self:getStyle("radius", 0)
    r:rect(x, y, self.w, self.h, self:getStyle("bg"), radius)
    if not self:isScrollable() then return end
    local tp, tl = self:_thumb()
    local inset = 1
    local tx, ty, tw, th
    if self.vertical then
        tx, ty, tw, th = x + inset, y + tp, self.w - 2 * inset, tl
    else
        tx, ty, tw, th = x + tp, y + inset, tl, self.h - 2 * inset
    end
    r:rect(tx, ty, tw, th, self:getStyle("thumb"), radius)
    local bw = self:getStyle("borderWidth", 0)
    if bw > 0 then r:border(tx, ty, tw, th, self:getStyle("borderColor"), bw, radius) end
end

return Scrollbar
