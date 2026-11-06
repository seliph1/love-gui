-- Badge: compact tag, chip or count indicator with presets, variants, dots and optional close button.
-- Props: text, count, maxCount (e.g. 99 -> "99+"), kind ("default"|"primary"|"success"|"warning"|"danger"|"info"),
-- variant ("filled"|"subtle"|"outline"), dot, pill, closable, icon, iconSize, color, textColor.
-- Emits "close" when the close button is clicked, and "action" on click if clickable.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Icons = require(base .. ".render.icons")

---Properties of `GUI.Badge.new`.
---@class GUI.BadgeProps : GUI.ElementProps
---@field text? string
---@field count? integer
---@field maxCount? integer
---@field kind? "default"|"primary"|"success"|"warning"|"danger"|"info"
---@field variant? "filled"|"subtle"|"outline"
---@field dot? boolean
---@field pill? boolean               # default true (rounded pill ends)
---@field closable? boolean           # shows a close button (emits "close")
---@field icon? string                # icon name in render/icons.lua
---@field iconSize? number
---@field color? GUI.Color            # custom base color
---@field textColor? GUI.Color        # custom text color
---@field clickable? boolean
---@field onClick? fun(badge: GUI.Badge)

---Compact tag, chip or count badge.
---@class GUI.Badge : GUI.Widget
---@field new fun(props?: GUI.BadgeProps): GUI.Badge
---@field text string|nil
---@field count integer|nil
---@field maxCount integer|nil
---@field kind "default"|"primary"|"success"|"warning"|"danger"|"info"
---@field variant "filled"|"subtle"|"outline"
---@field dot boolean
---@field pill boolean
---@field closable boolean
---@field icon string|nil
---@field iconSize number|nil
---@field color GUI.Color|nil
---@field textColor GUI.Color|nil
---@field clickable boolean
---@field onClick fun(badge: GUI.Badge)|nil
local Badge = Widget:extend()
Badge.styleName = "badge"

local KIND_COLORS = {
    default = { 0.5, 0.5, 0.5, 1 },
    primary = { 0.15, 0.45, 0.85, 1 },
    success = { 0.2, 0.65, 0.3, 1 },
    warning = { 0.85, 0.55, 0.1, 1 },
    danger = { 0.85, 0.25, 0.25, 1 },
    info = { 0.2, 0.5, 0.85, 1 },
}

local WHITE = { 1, 1, 1, 1 }
local BLACK = { 0, 0, 0, 1 }

local function luminance(c)
    return (c[1] or 0) * 0.299 + (c[2] or 0) * 0.587 + (c[3] or 0) * 0.114
end

function Badge:create(props)
    local el = Widget.create(self, props)
    el.kind = el.kind or "default"
    el.variant = el.variant or "filled"
    if el.pill == nil then el.pill = true end
    el.dot = not not el.dot
    el.closable = not not el.closable
    el.clickable = not not (el.clickable or el.onClick)
    el.hittable = el.closable or el.clickable
    el:_updateDisplayText()
    return el
end

function Badge:_updateDisplayText()
    if self.count ~= nil then
        if self.maxCount and self.count > self.maxCount then
            self._cachedDisplayText = tostring(self.maxCount) .. "+"
        else
            self._cachedDisplayText = tostring(self.count)
        end
    elseif self.text ~= nil then
        self._cachedDisplayText = tostring(self.text)
    else
        self._cachedDisplayText = ""
    end
end

---@return string
function Badge:getDisplayText()
    if not self._cachedDisplayText then self:_updateDisplayText() end
    return self._cachedDisplayText
end

---@param text any
function Badge:setText(text)
    self.text = text ~= nil and tostring(text) or nil
    self:_updateDisplayText()
    self:invalidateLayout()
end

---@param count integer|nil
---@param maxCount? integer
function Badge:setCount(count, maxCount)
    self.count = count
    if maxCount ~= nil then self.maxCount = maxCount end
    self:_updateDisplayText()
    self:invalidateLayout()
end

---@param kind "default"|"primary"|"success"|"warning"|"danger"|"info"
function Badge:setKind(kind)
    self.kind = kind or "default"
end

---@param variant "filled"|"subtle"|"outline"
function Badge:setVariant(variant)
    self.variant = variant or "filled"
end

-- Icon side in px (0 without a valid icon).
function Badge:_iconSize()
    if not self.icon then return 0 end
    local n = Icons.size(self.icon)
    if n == 0 then return 0 end
    return self.iconSize or math.min(n, 12)
end

function Badge:measureSelf()
    local font = self:getFont()
    local fh = font and font:getHeight() or 12
    local padH = self:getStyle("paddingH", 6)
    local padV = self:getStyle("paddingV", 2)
    local h = fh + 2 * padV

    local text = self:getDisplayText()
    local tw = (text ~= "" and font) and font:getWidth(text) or 0
    local is = self:_iconSize()
    local dotSize = self.dot and 6 or 0
    local closeSize = self.closable and 10 or 0
    local gap = 4

    local w = 2 * padH + tw
    if is > 0 then w = w + is + (tw > 0 and gap or 0) end
    if dotSize > 0 then w = w + dotSize + (tw > 0 and gap or 0) end
    if closeSize > 0 then w = w + closeSize + (tw > 0 and gap or 0) end

    -- dot only badge
    if text == "" and is == 0 and not self.closable and self.dot then
        return dotSize + 6, dotSize + 6
    end

    return math.max(h, w), math.max(16, h)
end

local function baseColor(self)
    if self.color then return self.color end
    local fromStyle = self:getStyle(self.kind or "default")
    if fromStyle then return fromStyle end
    return KIND_COLORS[self.kind] or KIND_COLORS.default
end

function Badge:drawSelf(r, x, y)
    local w, h = self.w, self.h
    local base = baseColor(self)
    local variant = self.variant or "filled"
    local radius = self.pill and math.floor(h / 2) or self:getStyle("radius", 3)

    local bg, border, fg
    if variant == "outline" then
        bg = nil
        border = base
        fg = self.textColor or base
    elseif variant == "subtle" then
        local sbg = self._subtleBg
        if not sbg then sbg = {}; self._subtleBg = sbg end
        sbg[1], sbg[2], sbg[3], sbg[4] = base[1], base[2], base[3], 0.18
        local sbd = self._subtleBorder
        if not sbd then sbd = {}; self._subtleBorder = sbd end
        sbd[1], sbd[2], sbd[3], sbd[4] = base[1], base[2], base[3], 0.35
        bg = sbg
        border = sbd
        fg = self.textColor or base
    else -- filled
        bg = base
        border = nil
        fg = self.textColor or (luminance(base) > 0.65 and BLACK or WHITE)
    end

    if bg then r:rect(x, y, w, h, bg, radius) end
    if border then r:border(x, y, w, h, border, 1, radius) end

    local font = self:getFont()
    local text = self:getDisplayText()
    local padH = self:getStyle("paddingH", 6)
    local is = self:_iconSize()
    local dotSize = self.dot and 6 or 0
    local closeSize = self.closable and 10 or 0
    local gap = 4

    -- Content layout
    local cx = x + padH
    if self.dot then
        local dotColor = variant == "filled" and (luminance(base) > 0.65 and BLACK or WHITE) or base
        local dy = y + math.floor((h - dotSize) / 2)
        r:rect(cx, dy, dotSize, dotSize, dotColor, math.floor(dotSize / 2))
        cx = cx + dotSize + (text ~= "" and gap or 0)
    end

    if is > 0 then
        local iy = y + math.floor((h - is) / 2)
        r:icon(self.icon, cx, iy, is, fg)
        cx = cx + is + (text ~= "" and gap or 0)
    end

    if text ~= "" and font then
        local tw = font:getWidth(text)
        r:printIn(text, cx, y, tw, h, "left", fg, font)
        cx = cx + tw + (self.closable and gap or 0)
    end

    if self.closable then
        local cy = y + math.floor((h - closeSize) / 2)
        local hover = self._hoverClose
        local closeCol = self._closeCol
        if not closeCol then closeCol = {}; self._closeCol = closeCol end
        closeCol[1], closeCol[2], closeCol[3], closeCol[4] = fg[1], fg[2], fg[3], hover and 1 or 0.6
        r:printIn("×", cx, y - 1, closeSize, h, "center", closeCol, font)
    end
end

function Badge:handleEvent(ev)
    local t = ev.type
    if self.closable then
        local inClose = ev.lx and (ev.lx >= self.w - 18 and ev.lx <= self.w)
        if t == "mousemove" then
            self._hoverClose = inClose
        elseif t == "mouseleave" then
            self._hoverClose = false
        elseif t == "click" and ev.button == 1 and inClose then
            self:emit("close")
            self:destroy()
            ev:stopPropagation()
            return
        end
    end

    if t == "click" and ev.button == 1 then
        self:emit("action")
        if self.onClick then self:onClick() end
    end
end

return Badge
