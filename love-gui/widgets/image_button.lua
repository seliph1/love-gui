-- ImageButton: button displaying an image, sprite, or Quad with state support.
--
-- Supports dedicated images or quads per state (normal, hover, pressed, disabled, checked),
-- optional state tints, toggle behavior (checkbox/tool button style), and text labels.
-- Props: image, quad, images, quads, tints, tint, filter, fit, align, toggle, checked, text,
-- textPosition ("bottom"|"right"|"top"|"left"), iconGap, transparent, padding.
-- Events: "action" ({ checked }), "change" ({ value }) when toggle is true.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Properties of `GUI.ImageButton.new`.
---@class GUI.ImageButtonProps : GUI.ElementProps
---@field image? love.Image|string
---@field quad? love.Quad
---@field images? table<string, love.Image|string>
---@field quads? table<string, love.Quad>
---@field tints? table<string, GUI.Color>
---@field tint? GUI.Color
---@field filter? "linear"|"nearest"
---@field fit? "none"|"contain"|"cover"|"stretch"
---@field align? "center"|"start"|"end"
---@field toggle? boolean
---@field checked? boolean
---@field text? string
---@field textPosition? "bottom"|"right"|"top"|"left"
---@field iconGap? number
---@field transparent? boolean
---@field padding? number
---@field shader? love.Shader
---@field uniforms? table<string, any>

---Button with image/quad states. `"action"` and `"change"` events.
---@class GUI.ImageButton : GUI.Widget
---@field new fun(props?: GUI.ImageButtonProps): GUI.ImageButton
---@field image love.Image|nil
---@field quad love.Quad|nil
---@field images table<string, love.Image>
---@field quads table<string, love.Quad>
---@field tints table<string, GUI.Color>
---@field tint GUI.Color|nil
---@field filter "linear"|"nearest"|nil
---@field fit "none"|"contain"|"cover"|"stretch"
---@field align "center"|"start"|"end"
---@field toggle boolean
---@field checked boolean
---@field text string
---@field textPosition "bottom"|"right"|"top"|"left"
---@field iconGap number
---@field transparent boolean
---@field pressed boolean|nil
local ImageButton = Widget:extend()
ImageButton.styleName = "imagebutton"

local WHITE = { 1, 1, 1, 1 }
local DISABLED_TINT = { 1, 1, 1, 0.45 }

local function loadImage(src, filter)
    if not src then return nil end
    if type(src) == "string" then
        if love and love.graphics and love.graphics.newImage then
            local ok, img = pcall(love.graphics.newImage, src)
            if ok and img then
                if filter then img:setFilter(filter, filter) end
                return img
            end
        end
        return nil
    end
    if filter and src.setFilter then src:setFilter(filter, filter) end
    return src
end

function ImageButton:create(props)
    local el = Widget.create(self, props)
    el.focusable = true
    el.text = el.text or ""
    el.fit = el.fit or "contain"
    el.align = el.align or "center"
    el.textPosition = el.textPosition or "bottom"
    el.iconGap = el.iconGap or 4
    el.toggle = not not el.toggle
    el.checked = not not el.checked
    el.transparent = not not el.transparent

    local filter = el.filter
    local imgs = {}
    if el.images then
        for k, v in pairs(el.images) do
            imgs[k] = loadImage(v, filter)
        end
    end
    el.images = imgs
    el.quads = el.quads or {}
    el.tints = el.tints or {}

    if el.image then
        el.image = loadImage(el.image, filter)
        if not el.images.normal then el.images.normal = el.image end
    elseif el.images.normal then
        el.image = el.images.normal
    end

    if el.quad and not el.quads.normal then
        el.quads.normal = el.quad
    elseif el.quads.normal then
        el.quad = el.quads.normal
    end

    if el.w == 0 and el.h == 0 then
        local mw, mh = el:measureSelf()
        if mw > 0 and mh > 0 then
            el:setSize(mw, mh)
        end
    end

    return el
end

--- Sets an image for a specific state or default.
---@param img love.Image|string|nil
---@param state? string # "normal", "hover", "pressed", "disabled", "checked"
function ImageButton:setImage(img, state)
    local loaded = loadImage(img, self.filter)
    state = state or "normal"
    self.images[state] = loaded
    if state == "normal" then self.image = loaded end
    self:invalidateLayout()
end

--- Sets a quad for a specific state or default.
---@param quad love.Quad|nil
---@param state? string # "normal", "hover", "pressed", "disabled", "checked"
function ImageButton:setQuad(quad, state)
    state = state or "normal"
    self.quads[state] = quad
    if state == "normal" then self.quad = quad end
    self:invalidateLayout()
end

--- Sets tint color for a state.
---@param color GUI.Color|nil
---@param state? string
function ImageButton:setTint(color, state)
    if state then
        self.tints[state] = color
    else
        self.tint = color
    end
end

---@param checked boolean
---@param silent? boolean
---@return boolean changed
function ImageButton:setChecked(checked, silent)
    checked = not not checked
    if self.checked == checked then return false end
    self.checked = checked
    if not silent then
        self:emit("change", { value = checked })
    end
    return true
end

--- Toggles checked state.
---@param silent? boolean
function ImageButton:toggleState(silent)
    return self:setChecked(not self.checked, silent)
end

---@param text string
function ImageButton:setText(text)
    self:_set("text", tostring(text or ""))
end

--- Fires button action.
function ImageButton:activate()
    if not self:isEnabled() then return end
    if self.toggle then
        self:setChecked(not self.checked)
    end
    self:emit("action", { checked = self.checked })
end

--- Returns the active visual state string.
---@return string
function ImageButton:getActiveState()
    if not self:isEnabled() then return "disabled" end
    if self.pressed then return "pressed" end
    if self.checked then return "checked" end
    local ctx = self.ctx or self:getContext()
    if ctx and ctx.input and ctx.input.hovered == self then return "hover" end
    return "normal"
end

--- Resolves the drawable image, quad, and tint for current state.
---@return love.Image|nil img
---@return love.Quad|nil quad
---@return GUI.Color tint
function ImageButton:resolveVisuals()
    local state = self:getActiveState()
    local img = self.images[state] or self.images.normal or self.image
    local quad = self.quads[state] or self.quads.normal or self.quad
    local enabled = self:isEnabled()

    local tint = self.tints[state]
        or (state == "checked" and self.tints.normal)
        or self.tint
        or (not enabled and DISABLED_TINT or WHITE)

    return img, quad, tint
end

-- Natural dimensions of the image / quad.
function ImageButton:_naturalSize()
    local img, quad = self:resolveVisuals()
    if quad then
        local _, _, qw, qh = quad:getViewport()
        return qw, qh
    elseif img and img.getDimensions then
        return img:getDimensions()
    end
    return 0, 0
end

---@return number w
---@return number h
function ImageButton:measureSelf()
    local pad = self:getStyle("padding", 4)
    local iw, ih = self:_naturalSize()
    local tw, th = self:measureText(self.text)
    local gap = (tw > 0 and iw > 0) and self.iconGap or 0

    local pos = self.textPosition
    local w, h = 0, 0
    if tw == 0 and th == 0 then
        w, h = iw, ih
    elseif iw == 0 and ih == 0 then
        w, h = tw, th
    elseif pos == "left" or pos == "right" then
        w = iw + gap + tw
        h = math.max(ih, th)
    else -- "top" or "bottom"
        w = math.max(iw, tw)
        h = ih + gap + th
    end

    return w + 2 * pad, h + 2 * pad
end

function ImageButton:handleEvent(ev)
    local t = ev.type
    if t == "mousedown" and ev.button == 1 then
        self.pressed = true
        if not ev.istouch then self:captureMouse() end
    elseif t == "mouseup" and ev.button == 1 then
        self.pressed = false
        self:releaseMouse()
    elseif t == "click" and ev.button == 1 then
        self:activate()
    elseif t == "keydown" and ev.target == self and not ev.isrepeat
        and (ev.key == "return" or ev.key == "space" or ev.key == "kpenter") then
        self:activate()
        ev:preventDefault()
    elseif t == "blur" then
        self.pressed = false
    end
end

-- Computes fitted box (dx, dy, dw, dh) inside available area (ax, ay, aw, ah).
local function fitBox(fit, align, nw, nh, ax, ay, aw, ah)
    if nw <= 0 or nh <= 0 or aw <= 0 or ah <= 0 then
        return ax, ay, 0, 0
    end
    local dw, dh = nw, nh
    if fit == "stretch" then
        dw, dh = aw, ah
    elseif fit == "contain" or fit == "cover" then
        local scale = (fit == "contain")
            and math.min(aw / nw, ah / nh)
            or math.max(aw / nw, ah / nh)
        dw, dh = math.floor(nw * scale + 0.5), math.floor(nh * scale + 0.5)
    end

    local dx = ax
    if align == "center" then
        dx = ax + math.floor((aw - dw) / 2)
    elseif align == "end" then
        dx = ax + aw - dw
    end

    local dy = ay + math.floor((ah - dh) / 2)
    return dx, dy, dw, dh
end

function ImageButton:drawSelf(r, x, y)
    if not self.transparent then
        Style.drawBackground(self, r, x, y)
    end

    local pad = self:getStyle("padding", 4)
    local off = (self.pressed and self:isEnabled()) and self:getStyle("pressedOffset", 1) or 0
    local ax, ay = x + pad + off, y + pad + off
    local aw, ah = self.w - 2 * pad, self.h - 2 * pad
    if aw <= 0 or ah <= 0 then return end

    local img, quad, tint = self:resolveVisuals()
    local nw, nh = 0, 0
    if quad then
        local _, _, qw, qh = quad:getViewport()
        nw, nh = qw, qh
    elseif img and img.getDimensions then
        nw, nh = img:getDimensions()
    end

    local tw, th = self:measureText(self.text)
    local font = Style.font(self, r)
    local fg = self:getStyle("fg")
    local pos = self.textPosition
    local gap = (tw > 0 and nw > 0) and self.iconGap or 0

    local imgBoxX, imgBoxY, imgBoxW, imgBoxH = ax, ay, aw, ah
    local textBoxX, textBoxY, textBoxW, textBoxH = ax, ay, aw, ah

    if tw > 0 and nw > 0 then
        if pos == "bottom" then
            imgBoxH = math.max(0, ah - th - gap)
            textBoxY = ay + imgBoxH + gap
            textBoxH = th
        elseif pos == "top" then
            textBoxH = th
            imgBoxY = ay + th + gap
            imgBoxH = math.max(0, ah - th - gap)
        elseif pos == "right" then
            imgBoxW = math.max(0, aw - tw - gap)
            textBoxX = ax + imgBoxW + gap
            textBoxW = tw
        elseif pos == "left" then
            textBoxW = tw
            imgBoxX = ax + tw + gap
            imgBoxW = math.max(0, aw - tw - gap)
        end
    end

    -- Draw image / quad
    if img and nw > 0 and nh > 0 then
        local dx, dy, dw, dh = fitBox(self.fit, self.align, nw, nh, imgBoxX, imgBoxY, imgBoxW, imgBoxH)
        if dw > 0 and dh > 0 then
            if quad and r.drawQuad then
                r:drawQuad(img, quad, dx, dy, dw, dh, tint, self.shader)
            elseif r.image then
                r:image(img, dx, dy, dw, dh, tint, self.shader)
            end
        end
    end

    -- Draw text
    if tw > 0 and textBoxW > 0 and textBoxH > 0 then
        local shadow = not self:isEnabled() and self:getStyle("disabledShadow") or nil
        r:printInShadow(self.text, textBoxX, textBoxY, textBoxW, textBoxH, "center", fg, font, shadow)
    end
end

return ImageButton

