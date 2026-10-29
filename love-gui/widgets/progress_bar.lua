-- ProgressBar: barra de progresso. Props: value, min (0), max (1). Não interativa.
-- Sem tamanho pedido usa a altura `indicatorSize` do estilo; a largura vem do layout.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

local ProgressBar = Widget:extend()
ProgressBar.styleName = "progress"

function ProgressBar:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    el.min, el.max = el.min or 0, el.max or 1
    el.value = math.min(math.max(el.value or el.min, el.min), el.max)
    return el
end

function ProgressBar:setValue(v)
    self.value = math.min(math.max(v, self.min), self.max)
end

-- Fração preenchida, de 0 a 1.
function ProgressBar:getFraction()
    local range = self.max - self.min
    if range <= 0 then return 0 end
    return (self.value - self.min) / range
end

function ProgressBar:measureSelf()
    return 0, self:getStyle("indicatorSize", 14)
end

function ProgressBar:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local bw = self:getStyle("borderWidth", 0)
    local fw = (self.w - 2 * bw) * self:getFraction()
    if fw > 0 then
        r:rect(x + bw, y + bw, fw, self.h - 2 * bw, self:getStyle("fill"),
            math.max(0, self:getStyle("radius", 0) - bw))
    end
end

return ProgressBar
