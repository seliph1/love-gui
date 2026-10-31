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
local Icons = require(prefix .. ".icons")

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
---@field meshes table|nil            # cache de degradês (cor inicial -> cor final -> malha)
---@field saved table|nil
---@field iconCache table            # texturas e quads de ícones (render/icons.lua)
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
        iconCache = {}, -- texturas e quads de render/icons.lua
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

--- Polilinha pelos pontos `{ x1, y1, x2, y2, ... }` (ao menos dois pontos) com espessura `width`.
---@param points number[]
---@param color? GUI.Color
---@param width? number
function Renderer:line(points, color, width)
    if #points < 4 then return end
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    gfx.setLineWidth(width or 1)
    gfx.line(points)
end

--- Círculo preenchido de raio `radius` centrado em (cx, cy); com `lineWidth`, só o contorno.
---@param cx number
---@param cy number
---@param radius number
---@param color? GUI.Color
---@param lineWidth? number
function Renderer:circle(cx, cy, radius, color, lineWidth)
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    if lineWidth then
        gfx.setLineWidth(lineWidth)
        gfx.circle("line", cx, cy, radius)
    else
        gfx.circle("fill", cx, cy, radius)
    end
end

---------------------------------------------------------------------------
-- Pixel art, degradê e contornos tracejados (primitivas neutras, usadas pelos temas)
---------------------------------------------------------------------------

--- Pixel art: `rows` é uma lista de strings; cada caractere (exceto ".") escolhe a cor
--- `palette[char]`. Sequências do mesmo caractere viram um único retângulo. (x, y) é o canto
--- superior esquerdo; use coordenadas inteiras.
---@param x number
---@param y number
---@param rows string[]
---@param palette table<string, GUI.Color>
function Renderer:bitmap(x, y, rows, palette)
    local gfx, a = self.gfx, self.alpha
    for ry = 1, #rows do
        local row, n = rows[ry], #rows[ry]
        local i = 1
        while i <= n do
            local ch = row:sub(i, i)
            local j = i
            while j < n and row:sub(j + 1, j + 1) == ch do j = j + 1 end
            local c = ch ~= "." and palette[ch]
            if c then
                setColor(gfx, c, a)
                gfx.rectangle("fill", x + i - 1, y + ry - 1, j - i + 1, 1)
            end
            i = j + 1
        end
    end
end

--- Contorno tracejado de 1 px (pixels alternados), por dentro de (x, y, w, h): indicador de foco
--- do Windows. Alterna a partir do canto superior esquerdo.
---@param x number
---@param y number
---@param w number
---@param h number
---@param color? GUI.Color
function Renderer:dotRect(x, y, w, h, color)
    local gfx = self.gfx
    setColor(gfx, color, self.alpha)
    for i = 0, w - 1, 2 do
        gfx.rectangle("fill", x + i, y, 1, 1)
        gfx.rectangle("fill", x + i, y + h - 1, 1, 1)
    end
    for j = 2, h - 2, 2 do
        gfx.rectangle("fill", x, y + j, 1, 1)
        gfx.rectangle("fill", x + w - 1, y + j, 1, 1)
    end
end

local function lerp(a, b, t) return a + (b - a) * t end

--- Degradê horizontal de `c1` (esquerda) a `c2` (direita). Usa uma malha em cache (uma por
--- par de cores) quando o `love.graphics` a oferece; senão, faixas de 1 px.
---@param x number
---@param y number
---@param w number
---@param h number
---@param c1 GUI.Color
---@param c2 GUI.Color
function Renderer:gradient(x, y, w, h, c1, c2)
    if w <= 0 or h <= 0 then return end
    local gfx, a = self.gfx, self.alpha
    if gfx.newMesh then
        local cache = self.meshes
        if not cache then cache = {}; self.meshes = cache end
        local row = cache[c1]
        if not row then row = {}; cache[c1] = row end
        local mesh = row[c2]
        if not mesh then
            local a1, a2 = c1[4] or 1, c2[4] or 1
            mesh = gfx.newMesh({
                { 0, 0, 0, 0, c1[1], c1[2], c1[3], a1 }, { 0, 1, 0, 1, c1[1], c1[2], c1[3], a1 },
                { 1, 0, 1, 0, c2[1], c2[2], c2[3], a2 }, { 1, 1, 1, 1, c2[1], c2[2], c2[3], a2 },
            }, "strip", "static")
            row[c2] = mesh
        end
        gfx.setColor(1, 1, 1, a)
        gfx.draw(mesh, x, y, 0, w, h)
        return
    end
    local steps = math.max(1, math.floor(w))
    for i = 0, steps - 1 do
        local t = steps > 1 and i / (steps - 1) or 0
        gfx.setColor(lerp(c1[1], c2[1], t), lerp(c1[2], c2[2], t), lerp(c1[3], c2[3], t),
            lerp(c1[4] or 1, c2[4] or 1, t) * a)
        gfx.rectangle("fill", x + i, y, 1, h)
    end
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

--- Como `printIn`, mas com a sombra clara deslocada 1 px para baixo e à direita (texto
--- desativado em relevo do Windows) quando `shadow` é dado.
---@param str string
---@param x number
---@param y number
---@param w number
---@param h number
---@param align? GUI.Align
---@param color? GUI.Color
---@param font? love.Font
---@param shadow? GUI.Color|false
function Renderer:printInShadow(str, x, y, w, h, align, color, font, shadow)
    if shadow then self:printIn(str, x + 1, y + 1, w, h, align, shadow, font) end
    self:printIn(str, x, y, w, h, align, color, font)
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

--- Ícone de render/icons.lua por nome (`"nome"` ou `"conjunto:nome"`), com lado `size` (padrão: o do atlas).
--- Devolve false se o ícone não existe. `color` tinge o ícone (padrão: sem tingir).
---@param ref string
---@param x number
---@param y number
---@param size? number
---@param color? GUI.Color
---@return boolean drawn
function Renderer:icon(ref, x, y, size, color)
    local gfx = self.gfx
    local img, quad, native = Icons.drawable(self.iconCache, gfx, ref)
    if not img then return false end
    setColor(gfx, color or WHITE, self.alpha)
    local s = size and size / native or 1
    gfx.draw(img, quad, math.floor(x + 0.5), math.floor(y + 0.5), 0, s, s)
    return true
end

--- Ícone seguido de texto, como um bloco alinhado por `align` dentro de (x, y, w, h). Sem ícone válido
--- é o mesmo que `printIn`. Se o bloco não cabe, encosta à esquerda e o texto é recortado em `w`.
--- `size` (padrão: o do atlas) e `gap` (padrão 4) em px.
---@param ref string|nil
---@param str string
---@param x number
---@param y number
---@param w number
---@param h number
---@param align? GUI.Align
---@param color? GUI.Color
---@param font? love.Font
---@param size? number
---@param gap? number
---@param iconColor? GUI.Color
function Renderer:iconText(ref, str, x, y, w, h, align, color, font, size, gap, iconColor)
    local native = Icons.size(ref)
    if native == 0 then return self:printIn(str, x, y, w, h, align, color, font) end
    ---@cast ref string # `native ~= 0` só ocorre com um ícone resolvido
    local is = size or native
    font = font or self.gfx.getFont()
    local tw = str ~= "" and font:getWidth(str) or 0
    gap = tw > 0 and (gap or 4) or 0
    local free = w - (is + gap + tw)
    local bx = x
    if free > 0 then
        if align == "center" then bx = x + free / 2 elseif align == "right" then bx = x + free end
    end
    self:icon(ref, bx, y + (h - is) / 2, is, iconColor)
    if tw > 0 then
        self:printIn(str, bx + is + gap, y, math.max(0, x + w - (bx + is + gap)), h, "left", color, font)
    end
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
