-- Image: desenha uma imagem do LÖVE. Transparente ao mouse.
-- Props: image (Image do LÖVE) ou path (carregado com love.graphics.newImage), filter
-- ("linear" | "nearest", aplicado à imagem; use "nearest" em pixel art), region ({ x, y, w, h }:
-- trecho da imagem a mostrar, útil com atlas), fit, align, tint (cor).
-- fit: "stretch" (padrão, preenche distorcendo), "contain" (cabe inteira, mantém proporção),
-- "cover" (preenche mantendo proporção e recorta o excesso), "none" (tamanho original).
-- align: "center" (padrão) | "start" | "end" — posição quando a imagem não preenche a caixa
-- (contain/none) ou qual parte sobra no recorte (cover/none), nos dois eixos.
-- Sem tamanho pedido, usa o tamanho da imagem (ou da region).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")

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

function Image:setImage(image)
    self.image = image
    self:invalidateLayout()
end

function Image:setRegion(region)
    self.region = region
    self:invalidateLayout()
end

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
        r:image(img, ix, iy, iw * kx, ih * ky, self.tint)
        return
    end
    -- trecho/excesso: recorta à interseção da caixa com o trecho
    local cx, cy = math.max(x, dx), math.max(y, dy)
    local cw, ch = math.min(x + bw, dx + dw) - cx, math.min(y + bh, dy + dh) - cy
    if r:pushClip(cx, cy, cw, ch) then
        r:image(img, ix, iy, iw * kx, ih * ky, self.tint)
    end
    r:popClip()
end

return Image
