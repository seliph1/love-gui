-- ProgressBar: progress bar. Props: value, min (0), max (1). Not interactive.
-- `lerp` (optional): speed of the fill's smoothing toward `value` (true = 8; higher = faster).
-- Without `lerp` the fill follows `value` instantly. `shown` is the drawn value.
-- Without a requested size it uses the style's `indicatorSize` height; the width comes from the layout.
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

---Progress bar (not interactive).
---@class GUI.ProgressBar : GUI.Widget
---@field new fun(props?: GUI.ProgressBarProps): GUI.ProgressBar
---@field value number
---@field min number
---@field max number
---@field shown number                # drawn value (differs from `value` with `lerp`)
---@field lerp number|boolean|nil
local ProgressBar = Widget:extend()
ProgressBar.styleName = "progress"

function ProgressBar:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    el.min, el.max = el.min or 0, el.max or 1
    el.value = math.min(math.max(el.value or el.min, el.min), el.max)
    el.shown = el.value
    return el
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
    return 0, self:getStyle("indicatorSize", 14)
end

function ProgressBar:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    -- `fillSkin` (optional) draws the fill with an image, inset `fillInset` px
    local bw = self:getStyle("fillInset", self:getStyle("borderWidth", 0))
    local fw = (self.w - 2 * bw) * self:getFraction()
    if fw <= 0 then return end
    local fx, fy, fh = x + bw, y + bw, self.h - 2 * bw
    if Style.paint(self, r, "fillPaint", fx, fy, fw, fh) then return end -- theme painter
    local patch = Style.skin(self, "fillSkin")
    if not patch then
        r:rect(fx, fy, fw, fh, self:getStyle("fill"), math.max(0, self:getStyle("radius", 0) - bw))
    elseif self:getStyle("fillTile", false) then
        -- tiles the image at its original size and clips at the value (Windows 98 blocks)
        local tw = patch.sourceWidth
        if r:pushClip(fx, fy, fw, fh) then
            for tx = fx, fx + fw - 1, tw do r:ninePatch(patch, tx, fy, tw, fh) end
        end
        r:popClip()
    else
        r:ninePatch(patch, fx, fy, fw, fh)
    end
end

return ProgressBar
