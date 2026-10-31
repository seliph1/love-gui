-- Carousel: apresentação de slides (estilo SwipeView + PageIndicator do Qt). Cada slide é um
-- elemento (filho do Carousel) do tamanho da área visível; uma faixa de indicadores (bolinhas) fica
-- embaixo, no centro, e os slides podem ser arrastados para o lado.
--
--   local show = GUI.Carousel.new({ x = 10, y = 10, w = 360, h = 220, autoplay = true, interval = 4 })
--   local first = show:addSlide(GUI.Container.new({ transparent = true }))
--   show:addSlide(GUI.Image.new({ path = "foto.png" }))
--   show:on("change", function(ev) print(ev.index) end)
--
-- Props: autoplay (padrão false), interval (s entre slides, 4), loop (o autoplay volta ao 1º ao
--        chegar no fim, true), pauseOnHover (true), indicators (true), arrows (false),
--        duration (s da transição, 0.35), dragThreshold (px antes de começar o arraste, 6).
-- API: addSlide(el [, index]) -> el, removeSlide(i [, destroy]), getSlide(i), getCount(),
--      select(i [, animated]), next(), prev(), getIndex(), play(), pause()/stop().
-- Evento "change" (`ev.index`) quando o slide atual muda. Teclado (focado): ←/→/Home/End.
-- Arrastar: segue o mouse (com resistência nas pontas) e, ao soltar, vai para o slide mais próximo;
-- um arremesso rápido também troca de slide. O arraste não rouba o mouse de widgets dentro do slide
-- que já o capturaram (botões, sliders). O autoplay pausa com o mouse em cima, durante o arraste e
-- com `pause()`.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")

---Propriedades de `GUI.Carousel.new`.
---@class GUI.CarouselProps : GUI.ElementProps
---@field autoplay? boolean
---@field interval? number
---@field loop? boolean
---@field pauseOnHover? boolean
---@field indicators? boolean
---@field arrows? boolean
---@field duration? number
---@field dragThreshold? number

---Apresentação de slides arrastável com indicadores e autoplay. Evento `"change"` (`ev.index`).
---@class GUI.Carousel : GUI.Widget
---@field new fun(props?: GUI.CarouselProps): GUI.Carousel
---@field slides GUI.Element[]
---@field index integer
local Carousel = Widget:extend()
Carousel.styleName = "carousel"
Carousel.defaultW, Carousel.defaultH = 320, 200

local FLICK = 400 -- px/s: arremesso que basta para trocar de slide
local ARROW = 28  -- lado do botão de seta

function Carousel:create(props)
    local el = Widget.create(self, props)
    el.focusable = true
    el.clipChildren = true
    el.slides = {}
    el.index = 1
    el.scrollX = 0
    if el.autoplay == nil then el.autoplay = false end
    if el.loop == nil then el.loop = true end
    if el.pauseOnHover == nil then el.pauseOnHover = true end
    if el.indicators == nil then el.indicators = true end
    el.interval = el.interval or 4
    el.duration = el.duration or 0.35
    el.dragThreshold = el.dragThreshold or 6
    el._timer = 0
    el._clock = 0 -- segundos de `update`, usado para medir a velocidade do arraste
    el._paused = false
    return el
end

---@return integer
function Carousel:getCount() return #self.slides end

---@return integer
function Carousel:getIndex() return self.index end

---@param i integer
---@return GUI.Element|nil
function Carousel:getSlide(i) return self.slides[i] end

-- Altura da faixa de indicadores (0 sem indicadores ou com um só slide).
function Carousel:_barHeight()
    if not self.indicators or #self.slides < 2 then return 0 end
    return self:getStyle("barHeight", 24)
end

-- Largura de uma página = largura da área dos slides.
function Carousel:_pageW() return math.max(1, self.w) end

---@param el GUI.Element
---@param index? integer
---@return GUI.Element
function Carousel:addSlide(el, index)
    index = index or (#self.slides + 1)
    table.insert(self.slides, index, el)
    self:add(el)
    if index <= self.index and #self.slides > 1 then self.index = self.index + 1 end
    self:invalidateLayout()
    return el
end

---@param i integer
---@param destroy? boolean
---@return GUI.Element|nil
function Carousel:removeSlide(i, destroy)
    local el = self.slides[i]
    if not el then return nil end
    table.remove(self.slides, i)
    if destroy then el:destroy() else self:remove(el) end
    if i < self.index then self.index = self.index - 1 end
    self.index = math.max(1, math.min(self.index, #self.slides))
    self:_cancelTween()
    self:invalidateLayout()
    return not destroy and el or nil
end

function Carousel:_cancelTween()
    if self._tween then self._tween:cancel() self._tween = nil end
end

function Carousel:layoutSelf()
    local pw, bar = self:_pageW(), self:_barHeight()
    local sh = math.max(0, self.h - bar)
    for i, s in ipairs(self.slides) do
        s:_setBounds((i - 1) * pw, 0, pw, sh)
    end
    -- sem animação nem arraste em curso, recoloca a faixa no slide atual (ex.: ao redimensionar)
    if not self._tween and not self.dragging then
        self.scrollX = (self.index - 1) * pw
    end
end

-- Posição atual da faixa em unidades de slide (0 = primeiro).
function Carousel:_pos() return (self.scrollX or 0) / self:_pageW() end

---@param i integer
---@param animated? boolean  # padrão true
---@return boolean changed
function Carousel:select(i, animated)
    local n = #self.slides
    if n == 0 then return false end
    i = math.max(1, math.min(n, math.floor(i)))
    local changed = i ~= self.index
    self.index = i
    self._timer = 0
    self:_cancelTween()
    local target = (i - 1) * self:_pageW()
    if animated == false or not self:getContext() or self.duration <= 0 then
        self.scrollX = target
    else
        self._tween = self:animate({ scrollX = target }, {
            duration = self.duration,
            easing = "quadOut",
            onComplete = function() self._tween = nil end,
        })
    end
    if changed then self:emit("change", { index = i }) end
    return changed
end

function Carousel:next() return self:select(self.index + 1) end
function Carousel:prev() return self:select(self.index - 1) end

function Carousel:play() self._paused = false self._timer = 0 end
function Carousel:pause() self._paused = true end
Carousel.stop = Carousel.pause

---------------------------------------------------------------------------
-- Autoplay
---------------------------------------------------------------------------

function Carousel:_hovering()
    local ctx = self:getContext()
    if not ctx then return false end
    local gx, gy = self:getGlobalPosition()
    local mx, my = ctx.input.mx, ctx.input.my
    return mx ~= nil and mx >= gx and mx < gx + self.w and my >= gy and my < gy + self.h
end

function Carousel:updateSelf(dt)
    self._clock = self._clock + dt
    if not self.autoplay or self._paused or self.dragging or self._press then return end
    local n = #self.slides
    if n < 2 or self._tween then return end
    if self.pauseOnHover and self:_hovering() then
        self._timer = 0
        return
    end
    self._timer = self._timer + dt
    if self._timer >= self.interval then
        if self.index < n then self:select(self.index + 1)
        elseif self.loop then self:select(1)
        else self._timer = 0 end
    end
end

---------------------------------------------------------------------------
-- Entrada
---------------------------------------------------------------------------

-- Retângulos (locais) das bolinhas: devolve x do primeiro centro, espaçamento, y do centro, raio.
function Carousel:_dotMetrics()
    local n = #self.slides
    local r = self:getStyle("dotSize", 5)
    local gap = self:getStyle("dotGap", 10)
    local bar = self:_barHeight()
    local total = (n - 1) * gap
    return (self.w - total) / 2, gap, self.h - bar / 2, r
end

function Carousel:_dotAt(lx, ly)
    if self:_barHeight() == 0 then return nil end
    local x0, gap, cy, r = self:_dotMetrics()
    local half = math.max(r + 3, gap / 2)
    if math.abs(ly - cy) > math.max(half, self:_barHeight() / 2) then return nil end
    for i = 1, #self.slides do
        if math.abs(lx - (x0 + (i - 1) * gap)) <= half then return i end
    end
    return nil
end

function Carousel:_arrowAt(lx, ly)
    if not self.arrows or #self.slides < 2 then return nil end
    local cy = (self.h - self:_barHeight()) / 2
    if math.abs(ly - cy) > ARROW / 2 then return nil end
    if lx >= 4 and lx < 4 + ARROW then return -1 end
    if lx >= self.w - 4 - ARROW and lx < self.w - 4 then return 1 end
    return nil
end

-- Arraste elástico: além das pontas a faixa anda só uma fração do movimento.
local function rubber(pos, max)
    if pos < 0 then return pos * 0.35 end
    if pos > max then return max + (pos - max) * 0.35 end
    return pos
end

function Carousel:_endDrag(velocity)
    local n = #self.slides
    self.dragging, self._press = false, nil
    self:releaseMouse()
    local from, pos = self._dragFrom, self:_pos()
    local target = math.floor(pos + 0.5) + 1
    if velocity and math.abs(velocity) > FLICK then
        -- velocity > 0: o ponteiro foi para a direita, então volta um slide
        target = (velocity > 0 and math.floor(pos) or math.ceil(pos)) + 1
    end
    target = math.max(from - 1, math.min(from + 1, target)) -- no máximo um slide por gesto
    self.index = from -- para `select` detectar a troca e animar a partir da posição solta
    self:select(math.max(1, math.min(n, target)))
end

function Carousel:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 then
        local gx, gy = self:getGlobalPosition()
        local lx, ly = ev.x - gx, ev.y - gy
        local dot = self:_dotAt(lx, ly)
        if dot then
            self:select(dot)
            ev:preventDefault()
            return
        end
        local arrow = self:_arrowAt(lx, ly)
        if arrow then
            self:select(self.index + arrow)
            ev:preventDefault()
            return
        end
        if #self.slides > 1 and ly < self.h - self:_barHeight() then
            self._press = { x = ev.x, startScroll = self.scrollX or 0, x1 = ev.x, t1 = false, v = 0 }
        end
    elseif t == "mousemove" then
        local p = self._press
        if not p then return end
        local ctx = self:getContext()
        if not self.dragging then
            if math.abs(ev.x - p.x) < self.dragThreshold then return end
            local cap = ctx and ctx.input.captured
            if cap and cap ~= self then self._press = nil return end -- um widget interno já capturou
            self:_cancelTween()
            self.dragging = true
            self._dragFrom = math.floor(self:_pos() + 0.5) + 1
            self:captureMouse()
        end
        local pw, n = self:_pageW(), #self.slides
        local raw = (p.startScroll - (ev.x - p.x)) / pw
        self.scrollX = rubber(raw, n - 1) * pw
        -- velocidade suavizada (px/s) a partir dos deslocamentos recentes
        local now = self._clock
        if p.t1 and now > p.t1 then
            local inst = (ev.x - p.x1) / (now - p.t1)
            p.v = p.v * 0.6 + inst * 0.4
        end
        p.x1, p.t1 = ev.x, now
        ev:preventDefault()
    elseif t == "mouseup" and ev.button == 1 then
        if self.dragging then
            local v = self._press and self._press.v or 0
            self:_endDrag(v)
        end
        self._press = nil
    elseif t == "blur" and self.dragging then
        self:_endDrag(0)
    elseif t == "keydown" and ev.target == self then
        local key = ev.key
        if key == "left" then self:select(self.index - 1)
        elseif key == "right" then self:select(self.index + 1)
        elseif key == "home" then self:select(1)
        elseif key == "end" then self:select(#self.slides)
        else return end
        ev:preventDefault()
    end
end

---------------------------------------------------------------------------
-- Desenho
---------------------------------------------------------------------------

local function drawArrow(self, r, x, y, dir)
    local radius = ARROW / 2
    r:rect(x, y, ARROW, ARROW, self:getStyle("arrowBg"), radius)
    r:printIn(dir < 0 and "<" or ">", x, y, ARROW, ARROW, "center", self:getStyle("arrowFg"), self:getFont())
end

function Carousel:drawSelf(r, x, y)
    local bg = self:getStyle("bg")
    if bg then r:rect(x, y, self.w, self.h, bg, self:getStyle("radius", 0)) end
end

function Carousel:drawOver(r, x, y)
    local n = #self.slides
    if n < 2 then return end
    if self.arrows then
        local cy = y + (self.h - self:_barHeight()) / 2 - ARROW / 2
        if self.index > 1 or self.loop then drawArrow(self, r, x + 4, cy, -1) end
        if self.index < n or self.loop then drawArrow(self, r, x + self.w - 4 - ARROW, cy, 1) end
    end
    if self:_barHeight() == 0 then return end
    local x0, gap, cy, dr = self:_dotMetrics()
    local pos = self:_pos()
    local off, on = self:getStyle("dotColor"), self:getStyle("dotActiveColor")
    for i = 1, n do
        -- a bolinha acende gradualmente conforme a faixa passa por ela
        local k = math.max(0, 1 - math.abs(pos - (i - 1)))
        local size = dr + k * 1.5
        r:rect(x + x0 + (i - 1) * gap - size, y + cy - size, size * 2, size * 2, k > 0.5 and on or off, size)
    end
end

return Carousel
