-- Image: draws a LÖVE image. Transparent to the mouse.
-- Props: image (LÖVE Image) or path (loaded with love.graphics.newImage), filter
-- ("linear" | "nearest", applied to the image; use "nearest" for pixel art), region ({ x, y, w, h }:
-- part of the image to show, useful with atlases), fit, align, tint (color).
-- fit: "stretch" (default, fills while distorting), "contain" (fits whole, keeps aspect ratio),
-- "cover" (fills keeping aspect ratio and crops the excess), "none" (original size).
-- align: "center" (default) | "start" | "end" — position when the image does not fill the box
-- (contain/none) or which part is left over in the crop (cover/none), on both axes.
-- shader (LÖVE Shader applied only to this image; the previous one is restored) and uniforms (table
-- { name = value } or function (shader, el)) sent on every draw. If the shader declares the uniforms
-- `time` (seconds since creation) and `size` ({ w, h } of the widget), they are sent automatically.
-- Without a requested size, it uses the image's size (or the region's).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")

---Properties of `GUI.Image.new`.
---@class GUI.ImageProps : GUI.ElementProps
---@field image? love.Image
---@field path? string                # loaded with `love.graphics.newImage`
---@field filter? "linear"|"nearest"
---@field region? GUI.Rect            # `{ x, y, w, h }` of the image (atlas)
---@field fit? "stretch"|"contain"|"cover"|"none"
---@field align? "center"|"start"|"end"
---@field tint? GUI.Color
---@field shader? love.Shader
---@field uniforms? table<string, any>|fun(shader: love.Shader, el: GUI.Image)
---@field zoomable? boolean
---@field zoom? number
---@field minZoom? number
---@field maxZoom? number
---@field panX? number
---@field panY? number

---Draws a LÖVE image. Transparent to the mouse.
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
    el.fit = el.fit or "stretch"
    el.align = el.align or "center"
    if el.zoomable then
        el.hittable = true
        el.zoom = el.zoom or 1
        el.minZoom = el.minZoom or 0.5
        el.maxZoom = el.maxZoom or 5.0
        el.panX = el.panX or 0
        el.panY = el.panY or 0
    else
        el.hittable = false
    end
    if el.path and not el.image then el.image = load(el.path, el.filter) end
    if el.image and el.filter and not el.path then el.image:setFilter(el.filter, el.filter) end
    if el.image and el.w == 0 and el.h == 0 then
        el:setIntrinsicSize(self.measureSelf(el))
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

-- Sends uniforms to the shader and returns it (nil if there is no shader).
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

---@param zoom number
---@param cx? number
---@param cy? number
function Image:setZoom(zoom, cx, cy)
    local oldZ = self.zoom or 1
    local newZ = math.min(math.max(zoom, self.minZoom or 0.5), self.maxZoom or 5.0)
    if cx and cy then
        local ratio = newZ / oldZ
        self.panX = (self.panX or 0) - (cx - self.w * 0.5) * (ratio - 1)
        self.panY = (self.panY or 0) - (cy - self.h * 0.5) * (ratio - 1)
    end
    self.zoom = newZ
end

function Image:resetZoom()
    self.zoom = 1
    self.panX = 0
    self.panY = 0
end

function Image:handleEvent(ev)
    if not self.zoomable then return end
    local t = ev.type

    if t == "pinch" then
        self:setZoom((self.zoom or 1) * (ev.scale or 1), ev.lx, ev.ly)
        if ev.dx or ev.dy then
            self.panX = (self.panX or 0) + (ev.dx or 0)
            self.panY = (self.panY or 0) + (ev.dy or 0)
        end
        ev:stopPropagation()
    elseif t == "wheel" then
        self:setZoom((self.zoom or 1) * (1.1 ^ (ev.dy or 0)), ev.lx, ev.ly)
        ev:stopPropagation()
    elseif t == "mousedown" and ev.button == 1 then
        if ev.presses == 2 then
            if (self.zoom or 1) > 1.05 then
                self:resetZoom()
            else
                self:setZoom(2.0, ev.lx, ev.ly)
            end
        end
        self._dragPan = {
            startX = ev.x,
            startY = ev.y,
            startPanX = self.panX or 0,
            startPanY = self.panY or 0,
        }
        self:captureMouse()
    elseif t == "mousemove" and self._dragPan then
        self.panX = self._dragPan.startPanX + (ev.x - self._dragPan.startX)
        self.panY = self._dragPan.startPanY + (ev.y - self._dragPan.startY)
    elseif t == "mouseup" and ev.button == 1 and self._dragPan then
        self._dragPan = nil
        self:releaseMouse()
    end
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

-- Position of a span of size `size` in a box of size `box`, according to `align`.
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
    local kx, ky -- scale on each axis
    if fit == "contain" then kx = math.min(bw / sw, bh / sh); ky = kx
    elseif fit == "cover" then kx = math.max(bw / sw, bh / sh); ky = kx
    elseif fit == "none" then kx, ky = 1, 1
    else kx, ky = bw / sw, bh / sh end

    local z = (self.zoomable and self.zoom) and self.zoom or 1
    kx, ky = kx * z, ky * z
    local dw, dh = sw * kx, sh * ky -- size of the span on screen
    local px = (self.zoomable and self.panX) and self.panX or 0
    local py = (self.zoomable and self.panY) and self.panY or 0
    local dx, dy = x + place(bw, dw, self.align) + px, y + place(bh, dh, self.align) + py
    -- the whole image is drawn shifted so the span lands at (dx, dy)
    local ix, iy = dx - sx * kx, dy - sy * ky
    local overflow = dw > bw or dh > bh or z ~= 1 or px ~= 0 or py ~= 0
    if not overflow and not rg then
        r:image(img, ix, iy, iw * kx, ih * ky, self.tint, shader)
        return
    end
    -- span/excess: clips to the intersection of the box and the span
    local cx, cy = math.max(x, dx), math.max(y, dy)
    local cw, ch = math.min(x + bw, dx + dw) - cx, math.min(y + bh, dy + dh) - cy
    if r:pushClip(cx, cy, cw, ch) then
        r:image(img, ix, iy, iw * kx, ih * ky, self.tint, shader)
    end
    r:popClip()
end

return Image
