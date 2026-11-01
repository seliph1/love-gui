-- Color math shared by the ColorPicker widget, the color picker app and the Inspector: HSV/HSL conversions,
-- hex text and WCAG contrast. Pure functions; components are in 0..1 (hue too).
--
--   Color.hsvToRgb(h, s, v) -> r, g, b        Color.rgbToHsv(r, g, b) -> h, s, v
--   Color.rgbToHsl(r, g, b) -> h, s, l        Color.toHex(r, g, b [, a, withAlpha]) -> "#rrggbb[aa]"
--   Color.parseHex("#f80") -> r, g, b, a|nil  Color.luminance(r, g, b), Color.contrast(l1, l2)
local Color = {}

---@param h number
---@param s number
---@param v number
---@return number r
---@return number g
---@return number b
function Color.hsvToRgb(h, s, v)
    h = (h % 1) * 6
    local i = math.floor(h)
    local f = h - i
    local p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    i = i % 6
    if i == 0 then return v, t, p
    elseif i == 1 then return q, v, p
    elseif i == 2 then return p, v, t
    elseif i == 3 then return p, q, v
    elseif i == 4 then return t, p, v
    else return v, p, q end
end

---@param r number
---@param g number
---@param b number
---@return number h
---@return number s
---@return number v
function Color.rgbToHsv(r, g, b)
    local max, min = math.max(r, g, b), math.min(r, g, b)
    local d = max - min
    local h = 0
    if d > 0 then
        if max == r then h = ((g - b) / d) % 6
        elseif max == g then h = (b - r) / d + 2
        else h = (r - g) / d + 4 end
        h = h / 6
    end
    return h, max == 0 and 0 or d / max, max
end

---@param r number
---@param g number
---@param b number
---@return number h
---@return number s
---@return number l
function Color.rgbToHsl(r, g, b)
    local max, min = math.max(r, g, b), math.min(r, g, b)
    local l = (max + min) / 2
    local d = max - min
    if d == 0 then return 0, 0, l end
    local h = Color.rgbToHsv(r, g, b)
    return h, d / (1 - math.abs(2 * l - 1)), l
end

--- 0..1 component to a 0..255 integer.
---@param x number
---@return integer
function Color.byte(x) return math.floor(math.min(math.max(x, 0), 1) * 255 + 0.5) end

---@param r number
---@param g number
---@param b number
---@param a? number
---@param withAlpha? boolean
---@return string  # "#rrggbb", or "#rrggbbaa" if `withAlpha`
function Color.toHex(r, g, b, a, withAlpha)
    local byte = Color.byte
    local s = string.format("#%02x%02x%02x", byte(r), byte(g), byte(b))
    if withAlpha then s = s .. string.format("%02x", byte(a or 1)) end
    return s
end

---Accepts "#rgb", "#rrggbb", "#rrggbbaa" (the # is optional). Returns r, g, b, a or nil.
---@param str string
---@return number|nil r
---@return number|nil g
---@return number|nil b
---@return number|nil a
function Color.parseHex(str)
    local h = (str or ""):match("^%s*#?(%x+)%s*$")
    if not h then return nil end
    if #h == 3 then h = h:gsub(".", "%0%0") end
    if #h ~= 6 and #h ~= 8 then return nil end
    local function c(i) return tonumber(h:sub(i, i + 1), 16) / 255 end
    return c(1), c(3), c(5), #h == 8 and c(7) or 1
end

local function lin(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end

---Relative luminance (WCAG).
---@param r number
---@param g number
---@param b number
---@return number
function Color.luminance(r, g, b)
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end

---Contrast ratio (WCAG) between two luminances.
---@param l1 number
---@param l2 number
---@return number
function Color.contrast(l1, l2)
    if l1 < l2 then l1, l2 = l2, l1 end
    return (l1 + 0.05) / (l2 + 0.05)
end

return Color
