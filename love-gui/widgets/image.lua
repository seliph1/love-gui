-- Image: desenha uma imagem do LÖVE. Transparente ao mouse.
-- Props: image (Image do LÖVE) ou path (carregado com love.graphics.newImage), filter
-- ("linear" | "nearest", aplicado à imagem; use "nearest" em pixel art), region ({ x, y, w, h }:
-- trecho da imagem a mostrar, útil com atlas), fit, align, tint (cor).
-- fit: "stretch" (padrão, preenche distorcendo), "contain" (cabe inteira, mantém proporção),
-- "cover" (preenche mantendo proporção e recorta o excesso), "none" (tamanho original).
-- align: "center" (padrão) | "start" | "end" — posição quando a imagem não preenche a caixa
-- (contain/none) ou qual parte sobra no recorte (cover/none), nos dois eixos.
-- shader (Shader do LÖVE aplicado só a esta imagem; o anterior é restaurado) e uniforms (tabela
-- { nome = valor } ou função (shader, el)) enviados a cada desenho. Se o shader declara os uniforms
-- `time` (segundos desde a criação) e `size` ({ w, h } do widget), eles são enviados sozinhos.
-- Sem tamanho pedido, usa o tamanho da imagem (ou da region).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")

---Propriedades de `GUI.Image.new`.
---@class GUI.ImageProps : GUI.ElementProps
---@field image? love.Image
---@field path? string                # carregado com `love.graphics.newImage`
---@field filter? "linear"|"nearest"
---@field region? GUI.Rect            # `{ x, y, w, h }` da imagem (atlas)
---@field fit? "stretch"|"contain"|"cover"|"none"
---@field align? "center"|"start"|"end"
---@field tint? GUI.Color
---@field shader? love.Shader
---@field uniforms? table<string, any>|fun(shader: love.Shader, el: GUI.Image)

---Desenha uma imagem do LÖVE. Transparente ao mouse.
---@class GUI.Image : GUI.Widget
---@field new fun(props?: GUI.ImageProps): GUI.Image
---@field image love.Image|nil
---@field path string|nil
---@field filter "linear"|"nearest"|nil
---@field region GUI.Rect|nil
---@field fit "stretch"|"contain"|"cover"|"none"
---@field align "center"|"start"|"end"
---@field tint GUI.Color|nil
---@field shader love.Shader|nil
---@field uniforms table<string, any>|fun(shader: love.Shader, el: GUI.Image)|nil
local Image = Widget:extend()

local function load(path, filter)
    local img = love.graphics.newImage(path)
    if filter then img:setFilter(filter, filter) end
    return img
end

function Image:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    el.fit = el.fit or "stretch"
    el.align = el.align or "center"
    if el.path and not el.image then el.image = load(el.path, el.filter) end
    if el.image and el.filter and not el.path then el.image:setFilter(el.filter, el.filter) end
    if el.image and el.w == 0 and el.h == 0 then
        el:setSize(self.measureSelf(el))
    end
    return el
end

---@param shader love.Shader|nil
---@param uniforms? table<string, any>|fun(shader: love.Shader, el: GUI.Image)
function Image:setShader(shader, uniforms)
    self.shader = shader
    if uniforms ~= nil then self.uniforms = uniforms end
end

---@param dt number
function Image:updateSelf(dt)
    if self.shader then self.time = (self.time or 0) + dt end
end

-- Envia uniforms ao shader e devolve-o (nil se não há shader).
function Image:_prepareShader()
    local sh = self.shader
    if not sh then return nil end
    if sh:hasUniform("time") then sh:send("time", self.time or 0) end
    if sh:hasUniform("size") then sh:send("size", { self.w, self.h }) end
    local u = self.uniforms
    if type(u) == "function" then
        u(sh, self)
    elseif u then
        for name, value in pairs(u) do
            if sh:hasUniform(name) then sh:send(name, value) end
        end
    end
    return sh
end

---@param image love.Image|nil
function Image:setImage(image)
    self.image = image
    self:invalidateLayout()
end

---@param region GUI.Rect|nil
function Image:setRegion(region)
    self.region = region
    self:invalidateLayout()
end

---@return number w
---@return number h
function Image:measureSelf()
    local img = self.image
    if not img then return 0, 0 end
    local rg = self.region
    if rg then return rg[3], rg[4] end
    return img:getWidth(), img:getHeight()
end

-- Posição de um trecho de tamanho `size` numa caixa de tamanho `box`, segundo `align`.
local function place(box, size, align)
    if align == "start" then return 0 end
    if align == "end" then return box - size end
    return (box - size) / 2
end

function Image:drawSelf(r, x, y)
    local img = self.image
    if not img then return end
    local iw, ih = img:getWidth(), img:getHeight()
    local rg = self.region
    local sx, sy, sw, sh = 0, 0, iw, ih
    if rg then sx, sy, sw, sh = rg[1], rg[2], rg[3], rg[4] end
    if sw <= 0 or sh <= 0 then return end
    local shader = self:_prepareShader()

    local fit, bw, bh = self.fit, self.w, self.h
    local kx, ky -- escala em cada eixo
    if fit == "contain" then kx = math.min(bw / sw, bh / sh); ky = kx
    elseif fit == "cover" then kx = math.max(bw / sw, bh / sh); ky = kx
    elseif fit == "none" then kx, ky = 1, 1
    else kx, ky = bw / sw, bh / sh end

    local dw, dh = sw * kx, sh * ky -- tamanho do trecho na tela
    local dx, dy = x + place(bw, dw, self.align), y + place(bh, dh, self.align)
    -- a imagem inteira é desenhada deslocada para que o trecho caia em (dx, dy)
    local ix, iy = dx - sx * kx, dy - sy * ky
    local overflow = dw > bw or dh > bh
    if not overflow and not rg then
        r:image(img, ix, iy, iw * kx, ih * ky, self.tint, shader)
        return
    end
    -- trecho/excesso: recorta à interseção da caixa com o trecho
    local cx, cy = math.max(x, dx), math.max(y, dy)
    local cw, ch = math.min(x + bw, dx + dw) - cx, math.min(y + bh, dy + dh) - cy
    if r:pushClip(cx, cy, cw, ch) then
        r:image(img, ix, iy, iw * kx, ih * ky, self.tint, shader)
    end
    r:popClip()
end

return Image
