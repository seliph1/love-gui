-- Renderer: primitivas de desenho, pilha de clipping aninhado e controle do estado gráfico.
--
-- Uso por quadro: r:begin() ... r:finish().
--   * begin/finish salvam e restauram cor, espessura de linha, fonte e scissor do aplicativo.
--     Um scissor já ativo no begin vira o recorte externo (a GUI nunca desenha fora dele).
--   * Antes de cada drawSelf, Element:draw chama r:resetState(): cor branca, linha 1 e a
--     fonte original — assim um elemento não herda o que o anterior deixou configurado.
--   * O recorte usa love.graphics.setScissor (retângulos alinhados aos eixos, em
--     coordenadas de tela). Por isso a GUI não usa love.graphics.translate/scale.
local prefix = (...):match("^(.*)%.[^.]+$")
local Text = require(prefix .. ".text")

---Primitivas de desenho com pilha de clipping e controle do estado gráfico.
---Cores são `{ r, g, b [, a] }`; `nil` mantém a cor atual.
---@class GUI.Renderer
---@field gfx table                   # love.graphics (ou substituto)
---@field text GUI.TextCache
---@field alpha number                # opacidade acumulada (Element.opacity)
---@field focusEl GUI.Element|nil     # elemento que desenha o indicador de foco
---@field cx number[]                 # pilha de recortes (arrays paralelos)
---@field cy number[]
---@field cw number[]
---@field ch number[]
---@field n integer                   # profundidade atual da pilha
---@field baseN integer
---@field saved table|nil
local Renderer = {}
Renderer.__index = Renderer

--- opts.graphics: substituto de love.graphics (para testes).
---@param opts? { graphics?: table }
---@return GUI.Renderer
function Renderer.new(opts)
    opts = opts or {}
    local gfx = opts.graphics or love.graphics
    return setmetatable({
        gfx = gfx,
        text = Text.new(gfx),
        -- pilha de recortes (arrays paralelos, sem alocar por push)
        cx = {}, cy = {}, cw = {}, ch = {}, n = 0, baseN = 0,
        saved = nil,
        alpha = 1, -- opacidade acumulada (Element.opacity), multiplica o alfa de toda cor
    }, Renderer)
end

---------------------------------------------------------------------------
-- Ciclo do quadro e estado
---------------------------------------------------------------------------

function Renderer:begin()
    local gfx = self.gfx
    local s = {}
    s.r, s.g, s.b, s.a = gfx.getColor()
    s.lineWidth = gfx.getLineWidth()
    s.font = gfx.getFont()
    s.sx, s.sy, s.sw, s.sh = gfx.getScissor()
    self.saved = s
    self.n, self.baseN = 0, 0
    self.alpha = 1
    if s.sx then
        self.cx[1], self.cy[1], self.cw[1], self.ch[1] = s.sx, s.sy, s.sw, s.sh
        self.n, self.baseN = 1, 1
    end
end

function Renderer:finish()
    local s, gfx = self.saved, self.gfx
    if not s then return end
    gfx.setScissor(s.sx, s.sy, s.sw, s.sh) -- sem argumentos (nil) desativa o scissor
    gfx.setColor(s.r, s.g, s.b, s.a)
    gfx.setLineWidth(s.lineWidth)
    gfx.setFont(s.font)
    self.n, self.baseN, self.saved = 0, 0, nil
end

function Renderer:resetState()
    local gfx, s = self.gfx, self.saved
    gfx.setColor(1, 1, 1, self.alpha)
    gfx.setLineWidth(1)
    if s then gfx.setFont(s.font) end
end

---------------------------------------------------------------------------
-- Clipping aninhado
---------------------------------------------------------------------------

--- Empilha o recorte (x, y, w, h) interseccionado com o recorte atual e o ativa.
--- Retorna false se a interseção é vazia (nada será desenhado). Todo pushClip deve
--- ter um popClip correspondente, mesmo quando retorna false.
---Empilha um recorte (interseção com o atual). Retorna false se o resultado é vazio
---(chame `popClip` mesmo assim).
---@param x number
---@param y number
---@param w number
---@param h number
---@return boolean visible
function Renderer:pushClip(x, y, w, h)
    local n = self.n
    if n > 0 then
        local px, py = self.cx[n], self.cy[n]
        local x2 = math.min(x + w, px + self.cw[n])
        local y2 = math.min(y + h, py + self.ch[n])
        x, y = math.max(x, px), math.max(y, py)
        w, h = x2 - x, y2 - y
    end
    local empty = w <= 0 or h <= 0
    if empty then w, h = 0, 0 end
    n = n + 1
    self.n = n
    self.cx[n], self.cy[n], self.cw[n], self.ch[n] = x, y, w, h
    self.gfx.setScissor(x, y, w, h)
    return not empty
end

function Renderer:popClip()
    local n = self.n
    if n <= self.baseN then return end
    n = n - 1
    self.n = n
    if n > 0 then
        self.gfx.setScissor(self.cx[n], self.cy[n], self.cw[n], self.ch[n])
    else
        self.gfx.setScissor()
    end
end

--- Recorte atual: x, y, w, h — ou nil se não há recorte.
---@return number? x
---@return number? y
---@return number? w
---@return number? h
function Renderer:getClip()
    local n = self.n
    if n == 0 then return nil end
    return self.cx[n], self.cy[n], self.cw[n], self.ch[n]
end

--- O retângulo toca a região visível? Retângulos sem área nunca são descartados.
---@param x number
---@param y number
---@param w number
---@param h number
---@return boolean
function Renderer:isVisible(x, y, w, h)
    local n = self.n
    if n == 0 or w <= 0 or h <= 0 then return true end
    local px, py = self.cx[n], self.cy[n]
    return x < px + self.cw[n] and x + w > px and y < py + self.ch[n] and y + h > py
end

---------------------------------------------------------------------------
-- Primitivas. `color` = { r, g, b [, a] }; nil mantém a cor atual.
---------------------------------------------------------------------------

local WHITE = { 1, 1, 1 }

local function setColor(gfx, c, alpha)
    if c then gfx.setColor(c[1], c[2], c[3], (c[4] or 1) * alpha) end
end

---@param x number
---@param y number
---@param w number
---@param h number
---@param color? GUI.Color
---@param radius? number
function Renderer:rect(x, y, w, h, color, radius)
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    gfx.rectangle("fill", x, y, w, h, radius, radius)
end

--- Borda desenhada para dentro de (x, y, w, h), com `width` de espessura (padrão 1).
---@param x number
---@param y number
---@param w number
---@param h number
---@param color? GUI.Color
---@param width? number
---@param radius? number
function Renderer:border(x, y, w, h, color, width, radius)
    local gfx = self.gfx
    width = width or 1
    local half = width / 2
    setColor(gfx, color, self.alpha)
    gfx.setLineWidth(width)
    gfx.rectangle("line", x + half, y + half, w - width, h - width, radius, radius)
end

---@param size number
---@param path? string
---@return love.Font
function Renderer:getFont(size, path)
    return self.text:getFont(size, path)
end

-- Texto é sempre desenhado em pixels inteiros: posições fracionárias deixam a fonte borrada.
local function snap(v) return math.floor(v + 0.5) end

---@param str string|table
---@param x number
---@param y number
---@param color? GUI.Color
---@param font? love.Font
function Renderer:print(str, x, y, color, font)
    local gfx = self.gfx
    if font then gfx.setFont(font) end
    setColor(gfx, color, self.alpha)
    gfx.print(str, snap(x), snap(y))
end

--- Texto alinhado ("left" | "center" | "right") numa caixa de largura `w`, com quebra de linha.
---@param str string|table
---@param x number
---@param y number
---@param w number
---@param align? GUI.Align
---@param color? GUI.Color
---@param font? love.Font
function Renderer:printBox(str, x, y, w, align, color, font)
    local gfx = self.gfx
    if font then gfx.setFont(font) end
    setColor(gfx, color, self.alpha)
    gfx.printf(str, snap(x), snap(y), w, align or "left")
end

--- Texto de uma linha alinhado horizontalmente e centralizado na vertical em (x, y, w, h).
---@param str string
---@param x number
---@param y number
---@param w number
---@param h number
---@param align? GUI.Align
---@param color? GUI.Color
---@param font? love.Font
function Renderer:printIn(str, x, y, w, h, align, color, font)
    local gfx = self.gfx
    font = font or gfx.getFont()
    local ty = y + (h - font:getHeight()) / 2
    -- Centralizado/à direita e cabendo na caixa: calcula o x inteiro aqui (printf deixaria
    -- a sobra fracionária para o LÖVE).
    if align == "center" or align == "right" then
        local tw = font:getWidth(str)
        if tw <= w then
            local tx = align == "center" and x + (w - tw) / 2 or x + w - tw
            return self:print(str, tx, ty, color, font)
        end
    end
    self:printBox(str, x, ty, w, align, color, font)
end

--- Imagem esticada para (w, h); sem w/h usa o tamanho original.
--- `shader` (opcional): Shader do LÖVE usado só neste desenho; o shader anterior é restaurado.
---@param img love.Image|love.Canvas
---@param x number
---@param y number
---@param w? number
---@param h? number
---@param color? GUI.Color
---@param shader? love.Shader
function Renderer:image(img, x, y, w, h, color, shader)
    local gfx = self.gfx
    local prev
    if shader then
        prev = gfx.getShader()
        gfx.setShader(shader)
    end
    setColor(gfx, color, self.alpha)
    if w and h then
        gfx.draw(img, x, y, 0, w / img:getWidth(), h / img:getHeight())
    else
        gfx.draw(img, x, y)
    end
    if shader then gfx.setShader(prev) end
end

--- 9-patch (render/ninepatch.lua) esticado para (x, y, w, h).
---@param np GUI.NinePatch
---@param x number
---@param y number
---@param w number
---@param h number
---@param color? GUI.Color
function Renderer:ninePatch(np, x, y, w, h, color)
    local gfx = self.gfx
    setColor(gfx, color or WHITE, self.alpha) -- sem cor, a imagem sai como é (não herda a cor anterior)
    np:draw(x, y, w, h, gfx)
end

return Renderer
