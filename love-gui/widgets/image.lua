-- Image: desenha uma imagem do LÖVE. Props: image, fit ("stretch" padrão | "contain" | "none"),
-- tint (cor). Sem tamanho pedido, usa o tamanho da imagem. Transparente ao mouse.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")

local Image = Widget:extend()

function Image:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    el.fit = el.fit or "stretch"
    if el.image and el.w == 0 and el.h == 0 then
        el:setSize(el.image:getWidth(), el.image:getHeight())
    end
    return el
end

function Image:setImage(image)
    self.image = image
    self:invalidateLayout()
end

function Image:measureSelf()
    local img = self.image
    if not img then return 0, 0 end
    return img:getWidth(), img:getHeight()
end

function Image:drawSelf(r, x, y)
    local img = self.image
    if not img then return end
    local iw, ih = img:getWidth(), img:getHeight()
    if self.fit == "none" then
        r:image(img, x, y, nil, nil, self.tint)
    elseif self.fit == "contain" then
        local s = math.min(self.w / iw, self.h / ih)
        local w, h = iw * s, ih * s
        r:image(img, x + (self.w - w) / 2, y + (self.h - h) / 2, w, h, self.tint)
    else
        r:image(img, x, y, self.w, self.h, self.tint)
    end
end

return Image
