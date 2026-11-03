-- Slider: numeric value by dragging (with mouse capture) or keyboard arrows.
-- Props: value, min (0), max (1), step (optional; rounds), orientation ("horizontal"|"vertical", default "horizontal"), inverted (boolean).
-- "change" event with `ev.value`, only when the value changes. setValue(v, silent).
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Properties of `GUI.Slider.new`.
---@class GUI.SliderProps : GUI.ElementProps
---@field value? number
---@field min? number                 # default 0
---@field max? number                 # default 1
---@field step? number                # rounds the value
---@field orientation? GUI.Orientation # default "horizontal"
---@field inverted? boolean           # default false (vertical: false = bottom is min; horizontal: false = left is min)

---Slider widget (horizontal or vertical). `"change"` event (`ev.value`).
---@class GUI.Slider : GUI.Widget
---@field new fun(props?: GUI.SliderProps): GUI.Slider
---@field value number
---@field min number
---@field max number
---@field step number|nil
---@field orientation GUI.Orientation
---@field inverted boolean
---@field dragging boolean
local Slider = Widget:extend()
Slider.styleName = "slider"

function Slider:create(props)
    local el = Widget.create(self, props)
    el.min, el.max = el.min or 0, el.max or 1
    el.orientation = el.orientation or "horizontal"
    el.inverted = el.inverted or false
    el.focusable = true
    el.dragging = false
    el.value = el:_clamp(el.value or el.min)
    return el
end

function Slider:_isVertical()
    return self.orientation == "vertical"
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

---Returns the width and height of the thumb `tw, th`.
---@return number tw
---@return number th
function Slider:_thumbSize()
    if self:_isVertical() then
        local tw = (self.style and (self.style.thumbWidthV or self.style.thumbWidth))
            or self:getStyle("thumbWidthV", self:getStyle("thumbHeight", 18))
        local th = (self.style and (self.style.thumbHeightV or self.style.thumbHeight))
            or self:getStyle("thumbHeightV", self:getStyle("thumbWidth", 12))
        return tw, th
    end
    local tw = self:getStyle("thumbWidth", 12)
    local th = self:getStyle("thumbHeight", 18)
    return tw, th
end

function Slider:_thumbWidth()
    local tw = self:_thumbSize()
    return tw
end

-- Value corresponding to local coordinate `pos` (lx for horizontal, ly for vertical).
-- The thumb's center follows the cursor.
function Slider:_valueAt(pos)
    local isVert = self:_isVertical()
    local tw, th = self:_thumbSize()
    local span = isVert and (self.h - th) or (self.w - tw)
    if span <= 0 then return self.min end

    local f
    if isVert then
        if self.inverted then
            f = (pos - th / 2) / span
        else
            f = (self.h - th / 2 - pos) / span
        end
    else
        if self.inverted then
            f = (self.w - tw / 2 - pos) / span
        else
            f = (pos - tw / 2) / span
        end
    end

    f = math.min(math.max(f, 0), 1)
    return self.min + f * (self.max - self.min)
end

---@return number w
---@return number h
function Slider:measureSelf()
    if self:_isVertical() then
        local tw = self:_thumbSize()
        return tw, 0
    end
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
    local isVert = self:_isVertical()
    local pos = isVert and ev.ly or ev.lx

    if t == "mousedown" and ev.button == 1 then
        self.dragging, self.pressed = true, true
        self:captureMouse()
        self:setValue(self:_valueAt(pos))
    elseif t == "mousemove" and self.dragging then
        self:setValue(self:_valueAt(pos))
    elseif t == "mouseup" and ev.button == 1 then
        self.dragging, self.pressed = false, false
        self:releaseMouse()
    elseif t == "blur" then
        self.dragging, self.pressed = false, false
    elseif t == "keydown" and ev.target == self then
        local inc = self.step or (self.max - self.min) / 20
        local key, v = ev.key, nil
        local isVert = self:_isVertical()
        if isVert then
            if key == "down" then v = self.value - inc
            elseif key == "up" then v = self.value + inc
            end
        else
            if key == "left" then v = self.value - inc
            elseif key == "right" then v = self.value + inc
            end
        end
        if key == "home" then v = self.min
        elseif key == "end" then v = self.max end
        if v then self:setValue(v); ev:preventDefault() end
    end
end

function Slider:drawSelf(r, x, y)
    local isVert = self:_isVertical()
    local tw, th = self:_thumbSize()
    local radius = self:getStyle("radius", 0)
    local frac = self:getFraction()

    if isVert then
        local trkW = (self.style and (self.style.trackWidthV or self.style.trackWidth))
            or self:getStyle("trackWidthV", self:getStyle("trackWidth", self:getStyle("trackHeight", 4)))
        local tx = math.floor(x + (self.w - trkW) / 2 + 0.5)
        local px = math.floor(x + (self.w - tw) / 2 + 0.5)
        local py
        if self.inverted then
            py = math.floor(y + (self.h - th) * frac + 0.5)
        else
            py = math.floor(y + (self.h - th) * (1 - frac) + 0.5)
        end

        local fh, fy
        if self.inverted then
            fy = y
            fh = (py + math.floor(th / 2)) - y
        else
            fy = py + math.floor(th / 2)
            fh = (y + self.h) - fy
        end

        if Style.paint(self, r, "trackPaintV", tx, y, trkW, self.h)
            or Style.paint(self, r, "trackPaint", tx, y, trkW, self.h)
            or Style.drawSkin(self, r, "trackSkinV", tx, y, trkW, self.h)
            or Style.drawSkin(self, r, "trackSkin", tx, y, trkW, self.h) then
            local inset = self:getStyle("fillInsetV", self:getStyle("fillInset", 0))
            local fillH = fh - inset
            if fillH > 0 and not (Style.paint(self, r, "fillPaintV", tx + inset, fy + inset, trkW - 2 * inset, fillH)
                    or Style.paint(self, r, "fillPaint", tx + inset, fy + inset, trkW - 2 * inset, fillH)) then
                if not Style.drawSkin(self, r, "fillSkinV", tx + inset, fy + inset, trkW - 2 * inset, fillH) then
                    Style.drawSkin(self, r, "fillSkin", tx + inset, fy + inset, trkW - 2 * inset, fillH)
                end
            end
        else
            r:rect(tx, y, trkW, self.h, self:getStyle("bg"), radius)
            if fh > 0 then
                r:rect(tx, fy, trkW, fh, self:getStyle("fill"), radius)
            end
        end

        if not (Style.paint(self, r, "thumbPaintV", px, py, tw, th)
            or Style.paint(self, r, "thumbPaint", px, py, tw, th)
            or Style.drawSkin(self, r, "thumbSkinV", px, py, tw, th)
            or Style.drawSkin(self, r, "thumbSkin", px, py, tw, th)) then
            r:rect(px, py, tw, th, self:getStyle("thumb"), radius)
            local bw = self:getStyle("borderWidth", 0)
            if bw > 0 then r:border(px, py, tw, th, self:getStyle("borderColor"), bw, radius) end
        end
    else
        local trkH = self:getStyle("trackHeight", 4)
        local ph = th
        local ty = math.floor(y + (self.h - trkH) / 2 + 0.5)
        local px
        if self.inverted then
            px = math.floor(x + (self.w - tw) * (1 - frac) + 0.5)
        else
            px = math.floor(x + (self.w - tw) * frac + 0.5)
        end
        local py = math.floor(y + (self.h - ph) / 2 + 0.5)

        local fw, fx
        if self.inverted then
            fx = px + math.floor(tw / 2)
            fw = (x + self.w) - fx
        else
            fx = x
            fw = (px + math.floor(tw / 2)) - x
        end

        if Style.paint(self, r, "trackPaint", x, ty, self.w, trkH) or Style.drawSkin(self, r, "trackSkin", x, ty, self.w, trkH) then
            local inset = self:getStyle("fillInset", 0)
            local fillW = fw - inset
            if fillW > 0 and not Style.paint(self, r, "fillPaint", fx + inset, ty + inset, fillW, trkH - 2 * inset) then
                Style.drawSkin(self, r, "fillSkin", fx + inset, ty + inset, fillW, trkH - 2 * inset)
            end
        else
            r:rect(x, ty, self.w, trkH, self:getStyle("bg"), radius)
            if fw > 0 then
                r:rect(fx, ty, fw, trkH, self:getStyle("fill"), radius)
            end
        end

        if not (Style.paint(self, r, "thumbPaint", px, py, tw, ph) or Style.drawSkin(self, r, "thumbSkin", px, py, tw, ph)) then
            r:rect(px, py, tw, ph, self:getStyle("thumb"), radius)
            local bw = self:getStyle("borderWidth", 0)
            if bw > 0 then r:border(px, py, tw, ph, self:getStyle("borderColor"), bw, radius) end
        end
    end
end

return Slider
