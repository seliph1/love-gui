-- Pixel-art glyphs for the basic themes: arrows and chevrons drawn with `Renderer:bitmap` ("X" = text color), the
-- same technique as the window buttons' icons. They replace the `> < ^ v` characters, which depend on the font and
-- never line up with the pixel grid. Themes can still override each widget's arrow (`arrowPaint`, `arrowSkin`...).
--
--   Glyphs.draw(r, "down", x, y, w, h, color [, dx, dy])  -- centered in (x, y, w, h)
--   Glyphs.size("down") -> w, h
--
-- Names: "up", "down", "left", "right" (filled triangles), "chevron_left", "chevron_right", "check", "close_small".
local Glyphs = {}

local ROWS = {
    down = {
        "XXXXXXX",
        ".XXXXX.",
        "..XXX..",
        "...X...",
    },
    up = {
        "...X...",
        "..XXX..",
        ".XXXXX.",
        "XXXXXXX",
    },
    right = {
        "X...",
        "XX..",
        "XXX.",
        "XXXX",
        "XXX.",
        "XX..",
        "X...",
    },
    left = {
        "...X",
        "..XX",
        ".XXX",
        "XXXX",
        ".XXX",
        "..XX",
        "...X",
    },
    check = {
        "......X",
        ".....XX",
        "X...XX.",
        "XX.XX..",
        ".XXX...",
        "..X....",
    },
    close_small = {
        "XX...XX",
        ".XX.XX.",
        "..XXX..",
        "...X...",
        "..XXX..",
        ".XX.XX.",
        "XX...XX",
    },
    chevron_right = {
        "XX...",
        ".XX..",
        "..XX.",
        "...XX",
        "..XX.",
        ".XX..",
        "XX...",
    },
    chevron_left = {
        "...XX",
        "..XX.",
        ".XX..",
        "XX...",
        ".XX..",
        "..XX.",
        "...XX",
    },
}

---@param name string
---@return integer w, integer h
function Glyphs.size(name)
    local rows = ROWS[name]
    return rows and #rows[1] or 0, rows and #rows or 0
end

--- Draws glyph `name` centered in (x, y, w, h), displaced by (dx, dy).
---@param r GUI.Renderer
---@param name string
---@param x number
---@param y number
---@param w number
---@param h number
---@param color GUI.Color
---@param dx? number
---@param dy? number
function Glyphs.draw(r, name, x, y, w, h, color, dx, dy)
    local rows = ROWS[name]
    if not rows then return end
    local floor = math.floor -- integer coordinates: fractional positions (scroll, centering) would blur the pixels
    r:mask(floor(x + (w - #rows[1]) / 2) + (dx or 0), floor(y + (h - #rows) / 2) + (dy or 0), rows, color)
end

return Glyphs
