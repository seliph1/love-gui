-- Slider: valor numérico por arraste (com captura do mouse) ou setas do teclado.
-- Props: value, min (0), max (1), step (opcional; arredonda). Somente horizontal.
-- Evento "change" com `ev.value`, só quando o valor muda. setValue(v, silent).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Propriedades de `GUI.Slider.new`.
---@class GUI.SliderProps : GUI.ElementProps
---@field value? number
---@field min? number                 # padrão 0
---@field max? number                 # padrão 1
---@field step? number                # arredonda o valor

---Controle deslizante horizontal. Evento `"change"` (`ev.value`).
---@class GUI.Slider : GUI.Widget
---@field new fun(props?: GUI.SliderProps): GUI.Slider
---@field value number
---@field min number
---@field max number
---@field step number|nil
---@field dragging boolean
local Slider = Widget:extend()
Slider.styleName = "slider"

function Slider:create(props)
    local el = Widget.create(self, props)
    el.min, el.max = el.min or 0, el.max or 1
    el.focusable = true
    el.dragging = false
    el.value = el:_clamp(el.value or el.min)
    return el
end

function Slider:_clamp(v)
    local step = self.step
    if step and step > 0 then v = self.min + math.floor((v - self.min) / step + 0.5) * step end
    return math.min(math.max(v, self.min), self.max)
end

---@param v number
---@param silent? boolean
---@return boolean changed
function Slider:setValue(v, silent)
    v = self:_clamp(v)
    if v == self.value then return false end
    self.value = v
    if not silent then self:emit("change", { value = v }) end
    return true
end

---@return number fraction  # 0..1
function Slider:getFraction()
    local range = self.max - self.min
    return range > 0 and (self.value - self.min) / range or 0
end

function Slider:_thumbWidth()
    return self:getStyle("thumbWidth", 12)
end

-- Valor correspondente à posição local `lx` (o centro do polegar acompanha o cursor).
function Slider:_valueAt(lx)
    local tw = self:_thumbWidth()
    local span = self.w - tw
    if span <= 0 then return self.min end
    local f = math.min(math.max((lx - tw / 2) / span, 0), 1)
    return self.min + f * (self.max - self.min)
end

---@return number w
---@return number h
function Slider:measureSelf()
    return 0, self:getStyle("thumbHeight", 18)
end

---@param enabled boolean
function Slider:setEnabled(enabled)
    Widget.setEnabled(self, enabled)
    if not self.enabled then
        self.dragging, self.pressed = false, false
        self:releaseMouse()
    end
end

function Slider:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 then
        self.dragging, self.pressed = true, true
        self:captureMouse()
        self:setValue(self:_valueAt(ev.lx))
    elseif t == "mousemove" and self.dragging then
        self:setValue(self:_valueAt(ev.lx))
    elseif t == "mouseup" and ev.button == 1 then
        self.dragging, self.pressed = false, false
        self:releaseMouse()
    elseif t == "blur" then
        self.dragging, self.pressed = false, false
    elseif t == "keydown" and ev.target == self then
        local inc = self.step or (self.max - self.min) / 20
        local key, v = ev.key, nil
        if key == "left" or key == "down" then v = self.value - inc
        elseif key == "right" or key == "up" then v = self.value + inc
        elseif key == "home" then v = self.min
        elseif key == "end" then v = self.max end
        if v then self:setValue(v); ev:preventDefault() end
    end
end

function Slider:drawSelf(r, x, y)
    local th, tw = self:getStyle("trackHeight", 4), self:_thumbWidth()
    local ph = self:getStyle("thumbHeight", 18)
    local radius = self:getStyle("radius", 0)
    local ty = y + (self.h - th) / 2
    local px = x + (self.w - tw) * self:getFraction()
    local py = y + (self.h - ph) / 2
    -- painters/skins `track`/`fill`/`thumb` (opcionais) substituem trilho+preenchimento e polegar
    if Style.paint(self, r, "trackPaint", x, ty, self.w, th) or Style.drawSkin(self, r, "trackSkin", x, ty, self.w, th) then
        -- `fillSkin` (opcional) desenha o preenchimento sobre a trilha, recuado `fillInset` px
        local inset = self:getStyle("fillInset", 0)
        local fw = px - x + tw / 2 - inset
        if fw > 0 and not Style.paint(self, r, "fillPaint", x + inset, ty + inset, fw, th - 2 * inset) then
            Style.drawSkin(self, r, "fillSkin", x + inset, ty + inset, fw, th - 2 * inset)
        end
    else
        r:rect(x, ty, self.w, th, self:getStyle("bg"), radius)
        r:rect(x, ty, px - x + tw / 2, th, self:getStyle("fill"), radius)
    end
    if Style.paint(self, r, "thumbPaint", px, py, tw, ph) or Style.drawSkin(self, r, "thumbSkin", px, py, tw, ph) then return end
    r:rect(px, py, tw, ph, self:getStyle("thumb"), radius)
    local bw = self:getStyle("borderWidth", 0)
    if bw > 0 then r:border(px, py, tw, ph, self:getStyle("borderColor"), bw, radius) end
end

return Slider
