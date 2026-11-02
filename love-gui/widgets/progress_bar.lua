-- ProgressBar: progress bar. Props: value, min (0), max (1), orientation ("horizontal"|"vertical", default "horizontal"), inverted (boolean).
-- Not interactive.
-- `lerp` (optional): speed of the fill's smoothing toward `value` (true = 8; higher = faster).
-- Without `lerp` the fill follows `value` instantly. `shown` is the drawn value.
-- Without a requested size it uses the style's `indicatorSize` (or `indicatorSizeV`) along its cross-axis; length comes from the layout.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Properties of `GUI.ProgressBar.new`.
---@class GUI.ProgressBarProps : GUI.ElementProps
---@field value? number
---@field min? number                 # default 0
---@field max? number                 # default 1
---@field lerp? number|boolean        # smooths the fill (true = 8)
---@field orientation? GUI.Orientation # default "horizontal"
---@field inverted? boolean           # default false (vertical: false = bottom is min; horizontal: false = left is min)

---Progress bar (not interactive).
---@class GUI.ProgressBar : GUI.Widget
---@field new fun(props?: GUI.ProgressBarProps): GUI.ProgressBar
---@field value number
---@field min number
---@field max number
---@field shown number                # drawn value (differs from `value` with `lerp`)
---@field lerp number|boolean|nil
---@field orientation GUI.Orientation
---@field inverted boolean
local ProgressBar = Widget:extend()
ProgressBar.styleName = "progress"

function ProgressBar:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    el.min, el.max = el.min or 0, el.max or 1
    el.orientation = el.orientation or "horizontal"
    el.inverted = el.inverted or false
    el.value = math.min(math.max(el.value or el.min, el.min), el.max)
    el.shown = el.value
    return el
end

function ProgressBar:_isVertical()
    return self.orientation == "vertical"
end

---@param speed number|boolean|nil
function ProgressBar:setLerp(speed)
    self.lerp = speed
    if not speed then self.shown = self.value end
end

---@param dt number
function ProgressBar:updateSelf(dt)
    local speed = self.lerp
    if not speed or self.shown == self.value then return end
    if speed == true then speed = 8 end
    self.shown = self.shown + (self.value - self.shown) * (1 - math.exp(-speed * dt))
    if math.abs(self.value - self.shown) < (self.max - self.min) * 1e-3 then self.shown = self.value end
end

---@param v number
function ProgressBar:setValue(v)
    self.value = math.min(math.max(v, self.min), self.max)
end

--- Filled fraction, from 0 to 1.
---@return number fraction  # 0..1
function ProgressBar:getFraction()
    local range = self.max - self.min
    if range <= 0 then return 0 end
    return ((self.lerp and self.shown or self.value) - self.min) / range
end

---@return number w
---@return number h
function ProgressBar:measureSelf()
    if self:_isVertical() then
        return self:getStyle("indicatorSizeV", self:getStyle("indicatorSize", 14)), 0
    end
    return 0, self:getStyle("indicatorSize", 14)
end

function ProgressBar:drawSelf(r, x, y)
    local isVert = self:_isVertical()
    local drawnBg = false
    if isVert and not Style.hasOwnBackground(self) then
        drawnBg = Style.paint(self, r, "paintV", x, y, self.w, self.h)
            or Style.drawSkin(self, r, "skinV", x, y, self.w, self.h)
    end
    if not drawnBg then
        Style.drawBackground(self, r, x, y)
    end

    local frac = self:getFraction()
    if frac <= 0 then return end

    -- `fillSkin` (optional) draws the fill with an image, inset `fillInset` px
    local bw = isVert
        and self:getStyle("fillInsetV", self:getStyle("fillInset", self:getStyle("borderWidth", 0)))
        or self:getStyle("fillInset", self:getStyle("borderWidth", 0))

    local fx, fy, fw, fh
    if isVert then
        local span = self.h - 2 * bw
        local fl = math.floor(span * frac + 0.5)
        if fl <= 0 then return end
        fw = self.w - 2 * bw
        fh = fl
        fx = x + bw
        if self.inverted then
            fy = y + bw
        else
            fy = (y + self.h - bw) - fh
        end
    else
        local span = self.w - 2 * bw
        local fl = math.floor(span * frac + 0.5)
        if fl <= 0 then return end
        fw = fl
        fh = self.h - 2 * bw
        fy = y + bw
        if self.inverted then
            fx = (x + self.w - bw) - fw
        else
            fx = x + bw
        end
    end

    if isVert then
        if Style.paint(self, r, "fillPaintV", fx, fy, fw, fh)
            or Style.paint(self, r, "fillPaint", fx, fy, fw, fh) then
            return
        end
    else
        if Style.paint(self, r, "fillPaint", fx, fy, fw, fh) then
            return
        end
    end

    local patch = isVert
        and (Style.skin(self, "fillSkinV") or Style.skin(self, "fillSkin"))
        or Style.skin(self, "fillSkin")

    if not patch then
        r:rect(fx, fy, fw, fh, self:getStyle("fill"), math.max(0, self:getStyle("radius", 0) - bw))
    elseif self:getStyle(isVert and "fillTileV" or "fillTile", self:getStyle("fillTile", false)) then
        if isVert then
            local th = patch.sourceHeight
            if r:pushClip(fx, fy, fw, fh) then
                if self.inverted then
                    for ty = y + bw, fy + fh - 1, th do
                        r:ninePatch(patch, fx, ty, fw, th)
                    end
                else
                    for ty = (y + self.h - bw) - th, fy - th, -th do
                        r:ninePatch(patch, fx, ty, fw, th)
                    end
                end
            end
            r:popClip()
        else
            -- tiles the image at its original size and clips at the value (Windows 98 blocks)
            local tw = patch.sourceWidth
            if r:pushClip(fx, fy, fw, fh) then
                if self.inverted then
                    for tx = (x + self.w - bw) - tw, fx - tw, -tw do
                        r:ninePatch(patch, tx, fy, tw, fh)
                    end
                else
                    for tx = fx, fx + fw - 1, tw do
                        r:ninePatch(patch, tx, fy, tw, fh)
                    end
                end
            end
            r:popClip()
        end
    else
        r:ninePatch(patch, fx, fy, fw, fh)
    end
end

return ProgressBar
