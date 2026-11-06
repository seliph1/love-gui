-- Painters of the win98 theme: the drawing of each widget part, with 1-2 px bevels in
-- four system colors (`bevelHi/Light/Shadow/Dark`, defined in the theme). Each function follows the
-- signature of `Style.paint`: fn(el, r, x, y, w, h, st, info). Colors and measures still come
-- from the element's style (`el:getStyle`), so a derived theme changes the look just by swapping
-- colors. It only uses the Renderer's neutral primitives (rect, bitmap, gradient, dotRect).
local pkg = (...):gsub("%.draw$", "")
local Pixmaps = require(pkg .. ".pixmaps")
local Icons = require((pkg:gsub("%.themes%.win98$", "")) .. ".render.icons")

local floor, max, min = math.floor, math.max, math.min

local P = {}

---------------------------------------------------------------------------
-- Chanfros
---------------------------------------------------------------------------

-- Color roles of each kind: outer outline (top/left, bottom/right) and inner. Without the last
-- two, the bevel is 1 px; with `open`, the bottom border is not drawn (tabs).
local KINDS = {
    raised = { "hi", "dark", "light", "shadow" },       -- buttons
    pressed = { "dark", "hi", "shadow", "light" },      -- pressed button
    sunken = { "shadow", "hi", "dark", "light" },       -- fields, lists, tracks
    window = { "light", "dark", "hi", "shadow" },       -- window frame
    etched = { "shadow", "hi", "hi", "shadow" },        -- grupos
    soft = { "shadow", "hi" },                          -- 1 px afundado (progresso)
    tab = { "hi", "dark", "light", "shadow", open = true },
}

local palettes = setmetatable({}, { __mode = "k" })

-- `bevel*` colors of the element's theme, assembled once per theme.
local function palette(el)
    local theme = el:getContext().theme
    local p = palettes[theme]
    if not p then
        p = {
            hi = theme:color("bevelHi"), light = theme:color("bevelLight"),
            shadow = theme:color("bevelShadow"), dark = theme:color("bevelDark"),
        }
        palettes[theme] = p
    end
    return p
end

-- Four outline lines. The top and left ones (tl) do not cover the opposite corner: it keeps
-- the bottom/right color (br), as in Windows.
local function frame(r, x, y, w, h, tl, br, open)
    if w < 1 or h < 1 then return end
    r:rect(x, y, w - 1, 1, tl)
    r:rect(x, y, 1, open and h or h - 1, tl)
    r:rect(x + w - 1, y, 1, h, br)
    if not open then r:rect(x, y + h - 1, w, 1, br) end
end

local function bevel(el, r, kind, x, y, w, h)
    local k, p = KINDS[kind], palette(el)
    frame(r, x, y, w, h, p[k[1]], p[k[2]], k.open)
    if k[3] then frame(r, x + 1, y + 1, w - 2, k.open and h - 1 or h - 2, p[k[3]], p[k[4]], k.open) end
end

-- Fills with the style's `prop` color (default `bg`), if any.
local function fill(el, r, x, y, w, h, prop)
    local c = el:getStyle(prop or "bg")
    if c then r:rect(x, y, w, h, c) end
end

-- Pixel art centered in (x, y, w, h), with color `color` on the "X" character.
local function glyph(r, rows, x, y, w, h, color, dx, dy)
    r:mask(x + floor((w - #rows[1]) / 2) + (dx or 0), y + floor((h - #rows) / 2) + (dy or 0), rows, color)
end

-- 1 px checkerboard (alternating pixels of c1 and c2) anchored to the screen: scrollbar track.
-- Uses a repeated 2x2 image; without `love.image`/`newQuad` (tests), it fills with the average.
local tiles = setmetatable({}, { __mode = "k" })

local function checker(r, x, y, w, h, c1, c2)
    if w <= 0 or h <= 0 then return end
    local gfx = r.gfx
    local row = tiles[c1]
    if not row then row = setmetatable({}, { __mode = "k" }); tiles[c1] = row end
    local tile = row[c2]
    if tile == nil then
        tile = false
        if love and love.image and gfx.newImage and gfx.newQuad then
            local data = love.image.newImageData(2, 2)
            for py = 0, 1 do
                for px = 0, 1 do
                    local c = (px + py) % 2 == 0 and c1 or c2
                    data:setPixel(px, py, c[1], c[2], c[3], c[4] or 1)
                end
            end
            local image = gfx.newImage(data)
            image:setFilter("nearest", "nearest")
            image:setWrap("repeat", "repeat")
            tile = { image = image, quad = gfx.newQuad(0, 0, 2, 2, 2, 2) }
        end
        row[c2] = tile
    end
    if not tile then
        r:rect(x, y, w, h, { (c1[1] + c2[1]) / 2, (c1[2] + c2[2]) / 2, (c1[3] + c2[3]) / 2 })
        return
    end
    tile.quad:setViewport(x % 2, y % 2, w, h, 2, 2) -- the viewport pins the pattern to the screen pixels
    gfx.setColor(1, 1, 1, r.alpha)
    gfx.draw(tile.image, tile.quad, x, y)
end

---------------------------------------------------------------------------
-- Fundos (`paint`)
---------------------------------------------------------------------------

-- Factory: fill + bevel; `pressedKind` (optional) applies while the button is pressed.
local function box(kind, pressedKind)
    return function(el, r, x, y, w, h, st)
        fill(el, r, x, y, w, h)
        bevel(el, r, (pressedKind and st.pressed) and pressedKind or kind, x, y, w, h)
    end
end

P.button = box("raised", "pressed")
P.raised = box("raised")
P.field = box("sunken")
P.panel = box("etched")
P.window = box("window")
P.progress = box("soft")
P.header = box("raised")

-- only a field's frame (`borderPaint`: redrawn on top of the children)
function P.fieldBorder(el, r, x, y, w, h) bevel(el, r, "sunken", x, y, w, h) end
function P.panelBorder(el, r, x, y, w, h) bevel(el, r, "etched", x, y, w, h) end

-- Title bar: horizontal gradient (blue on the active window, gray on the inactive) and the
-- simulated Windows bold (the text again 1 px to the right; the normal one is drawn by the bar).
function P.titlebar(el, r, x, y, w, h, st)
    local theme = el:getContext().theme
    local from, to = "titleInactiveFrom", "titleInactiveTo"
    if st.checked then from, to = "titleActiveFrom", "titleActiveTo" end
    r:gradient(x, y, w, h, theme:color(from), theme:color(to))
    local win = el.window
    if not win then return end
    local pad = el:getStyle("padding", 6)
    local right = el.w
    for _, c in ipairs(el.children) do
        if c.visible and c.x < right then right = c.x end
    end
    local tx, tw = x + pad + 1, max(0, right - 2 * pad)
    local native = Icons.size(win.icon)
    if native > 0 then -- the text starts after the icon (as in Titlebar:drawSelf)
        local off = (win.iconSize or native) + el:getStyle("iconGap", 4)
        tx, tw = tx + off, max(0, tw - off)
    end
    r:printIn(win.title, tx, y, tw, h, "left", el:getStyle("fg"),
        r:getFont(el:getStyle("fontSize", 14), el:getStyle("fontPath")))
end

---------------------------------------------------------------------------
-- Indicators (`indicatorPaint`): Checkbox, Radio and Toggle
---------------------------------------------------------------------------

function P.checkbox(el, r, x, y, w, h)
    fill(el, r, x, y, w, h)
    bevel(el, r, "sunken", x, y, w, h)
    if el.checked then
        r:mask(x + 2 + floor((w - 4 - 7) / 2), y + 2 + floor((h - 4 - 7) / 2), Pixmaps.check, el:getStyle("mark"))
    end
end

local radioPalettes = setmetatable({}, { __mode = "k" })

local function getRadioPalette(p, bg)
    local byBg = radioPalettes[p]
    if not byBg then
        byBg = setmetatable({}, { __mode = "k" })
        radioPalettes[p] = byBg
    end
    local pal = byBg[bg or false]
    if not pal then
        pal = { g = p.shadow, w = p.hi, k = p.dark, l = p.light, f = bg }
        byBg[bg or false] = pal
    end
    return pal
end

function P.radio(el, r, x, y, w, h)
    local p = palette(el)
    local ox, oy = x + floor((w - 12) / 2), y + floor((h - 12) / 2)
    local pal = getRadioPalette(p, el:getStyle("bg"))
    r:bitmap(ox, oy, Pixmaps.radio, pal)
    if el.checked then r:mask(ox + 4, oy + 4, Pixmaps.radioDot, el:getStyle("mark")) end
end

-- sunken track (`bg`; the style's `checked` swaps the color) and raised knob that slides
function P.toggle(el, r, x, y, w, h)
    fill(el, r, x, y, w, h)
    bevel(el, r, "sunken", x, y, w, h)
    local kw, kh = h - 2, h - 4
    local kx = el.checked and x + w - 2 - kw or x + 2
    fill(el, r, kx, y + 2, kw, kh, "knobBg")
    bevel(el, r, "raised", kx, y + 2, kw, kh)
end

---------------------------------------------------------------------------
-- Dropdown
---------------------------------------------------------------------------

-- sunken field; with focus, the selected text gets the highlight (the `fg` of the style's
-- `focused` state is already the light text)
function P.dropdown(el, r, x, y, w, h, st)
    P.field(el, r, x, y, w, h, st)
    if st.focused and el:getSelectedItem() then
        r:rect(x + 2, y + 2, w - el:getStyle("arrowWidth", 20) - 2, h - 4, el:getStyle("selection"))
    end
end

-- arrow button inside the field; sunken while the list is open
function P.dropdownArrow(el, r, x, y, w, h)
    local bx, by, bw, bh = x, y + 2, w - 2, h - 4
    local open = el:isOpen()
    fill(el, r, bx, by, bw, bh, "arrowBg")
    bevel(el, r, open and "pressed" or "raised", bx, by, bw, bh)
    glyph(r, Pixmaps.arrowDown, bx, by, bw, bh, el:getStyle("fg"), open and 1 or 0, open and 1 or 0)
end

---------------------------------------------------------------------------
-- Slider and ProgressBar
---------------------------------------------------------------------------

function P.sliderTrack(el, r, x, y, w, h)
    x, y = floor(x + 0.5), floor(y + 0.5)
    fill(el, r, x, y, w, h)
    bevel(el, r, "sunken", x, y, w, h)
end

function P.sliderThumb(el, r, x, y, w, h)
    x, y = floor(x + 0.5), floor(y + 0.5)
    fill(el, r, x, y, w, h, "thumb")
    bevel(el, r, "raised", x, y, w, h)
end

-- blocks of `fillBlock` px separated by `fillGap` px; only whole blocks fit
function P.progressFill(el, r, x, y, w, h)
    local block, gap = el:getStyle("fillBlock", 8), el:getStyle("fillGap", 2)
    local color = el:getStyle("fill")
    if el._isVertical and el:_isVertical() then
        local count = floor((h + gap) / (block + gap))
        for k = 0, count - 1 do
            local by
            if el.inverted then
                by = y + k * (block + gap)
            else
                by = (y + h) - (k + 1) * block - k * gap
            end
            r:rect(x, by, w, block, color)
        end
    else
        local count = floor((w + gap) / (block + gap))
        for k = 0, count - 1 do
            local bx
            if el.inverted then
                bx = (x + w) - (k + 1) * block - k * gap
            else
                bx = x + k * (block + gap)
            end
            r:rect(bx, y, block, h, color)
        end
    end
end

---------------------------------------------------------------------------
-- Scrollbar and SpinBox
---------------------------------------------------------------------------

function P.scrollTrack(el, r, x, y, w, h)
    checker(r, x, y, w, h, el:getStyle("bg"), el:getStyle("trackPattern"))
end

-- arrow button; `dir` -1 = start (up/left), 1 = end (down/right)
local function scrollButton(dir)
    return function(el, r, x, y, w, h)
        local scrollable = el:isScrollable()
        local active = scrollable and el.pressed and el._held == dir
        fill(el, r, x, y, w, h, active and "buttonActive" or "button")
        bevel(el, r, active and "pressed" or "raised", x, y, w, h)
        if scrollable then
            local rows
            if el.vertical then rows = dir < 0 and Pixmaps.arrowUp or Pixmaps.arrowDown
            else rows = dir < 0 and Pixmaps.arrowLeft or Pixmaps.arrowRight end
            local off = active and 1 or 0
            glyph(r, rows, x, y, w, h, el:getStyle("arrow"), off, off)
        end
    end
end
P.scrollDec, P.scrollInc = scrollButton(-1), scrollButton(1)

function P.scrollThumb(el, r, x, y, w, h)
    fill(el, r, x, y, w, h, "thumb")
    bevel(el, r, "raised", x, y, w, h)
end

-- the SpinBox's two stacked buttons, inside the field's frame
function P.spin(el, r, x, y, w, h)
    local fb = el:getStyle("borderWidth", 2)
    local total = h - 2 * fb
    local half = floor(total / 2)
    for k = 0, 1 do
        local dir = k == 0 and 1 or -1
        local by, bh = y + fb + k * half, k == 0 and half or total - half
        local active = el.pressed and el._held == dir
        fill(el, r, x, by, w, bh, active and "buttonActive" or "button")
        bevel(el, r, active and "pressed" or "raised", x, by, w, bh)
        local off = active and 1 or 0
        glyph(r, k == 0 and Pixmaps.spinUp or Pixmaps.spinDown, x, by, w, bh, el:getStyle("arrow"), off, off)
    end
end

---------------------------------------------------------------------------
-- Tabs, Table and Tree
---------------------------------------------------------------------------

function P.tabBody(el, r, x, y, w, h)
    fill(el, r, x, y, w, h)
    bevel(el, r, "raised", x, y, w, h)
end

-- info: active, hover, index, minX, maxX. The active tab extends 2 px to the sides (inside the
-- widget) and covers the body's top border; the others end at the body's line.
function P.tab(el, r, x, y, w, h, st, info)
    local hh, bw = el:getHeaderHeight(), el:getStyle("borderWidth", 2)
    local ty, th = y, h
    local bg = el:getStyle("tabBg")
    if info.active then
        local lx, rx = max(x - 2, info.minX), min(x + w + 2, info.maxX)
        x, w, th = lx, rx - lx, hh
        bg = el:getStyle("activeBg") or el:getStyle("bg")
    else
        th = h - bw
        if info.hover then bg = el:getStyle("tabHoverBg", bg) end
    end
    r:rect(x, ty, w, th, bg)
    bevel(el, r, "tab", x, ty, w, th)
    if info.active and st.focused then
        r:dotRect(x + 3, ty + 3, w - 6, th - 6, el:getStyle("focusColor"))
    end
end

function P.tableHeader(el, r, x, y, w, h)
    fill(el, r, x, y, w, h, "headerBg")
    bevel(el, r, "raised", x, y, w, h)
end

-- 9x9 box with "-" (open node) or "+" (closed)
function P.treeArrow(el, r, x, y, w, h, st, info)
    local bx, by = x + floor((w - 9) / 2), y + floor((h - 9) / 2)
    local fg = el:getStyle("fg")
    r:rect(bx, by, 9, 9, el:getStyle("bg"))
    r:border(bx, by, 9, 9, el:getStyle("arrowBoxColor", fg), 1)
    r:rect(bx + 2, by + 4, 5, 1, fg)
    if not info.expanded then r:rect(bx + 4, by + 2, 1, 5, fg) end
end

---------------------------------------------------------------------------
-- Separator, window and focus
---------------------------------------------------------------------------

-- shadow line with the light line right next to it (emboss)
function P.separator(el, r, x, y, w, h)
    local t, fg, hi = el.thickness, el:getStyle("fg"), el:getStyle("highlight")
    if el.vertical then
        local sx = x + max(0, floor((w - t - 1) / 2))
        r:rect(sx, y, t, h, fg)
        r:rect(sx + t, y, 1, h, hi)
    else
        local sy = y + max(0, floor((h - t - 1) / 2))
        r:rect(x, sy, w, t, fg)
        r:rect(x, sy + t, w, 1, hi)
    end
end

-- title bar button icons (el.kind); move down 1 px with the button pressed
function P.windowGlyph(el, r, x, y, w, h)
    local rows = Pixmaps[el.kind]
    if not rows then return end
    local off = el.pressed and 1 or 0
    local fg = el:getStyle("fg")
    local dy = el.kind == "minimize" and (h - 5 - floor((h - #rows) / 2)) or 0 -- the bar stays at the bottom
    glyph(r, rows, x, y, w, h, fg, off, dy + off)
end

-- focus: dotted outline inset by `inset` px
function P.focus(inset)
    return function(el, r, x, y, w, h)
        if w - 2 * inset < 2 or h - 2 * inset < 2 then return end
        r:dotRect(x + inset, y + inset, w - 2 * inset, h - 2 * inset, el:getStyle("focusColor"))
    end
end

function P.noFocus() end

-- Dock splitter: flat face color, like the gap between panes in Windows; while dragged, the
-- classic dithered (checkerboard) bar.
function P.splitter(el, r, x, y, w, h)
    local p = palette(el)
    if el.dragging then
        checker(r, x, y, w, h, p.shadow, el:getStyle("bg"))
    else
        fill(el, r, x, y, w, h)
    end
end

-- Toolbar: flat face with an etched line along the bottom edge.
function P.toolbar(el, r, x, y, w, h)
    fill(el, r, x, y, w, h)
    local p = palette(el)
    r:rect(x, y + h - 2, w, 1, p.shadow)
    r:rect(x, y + h - 1, w, 1, p.hi)
end

-- Toolbar button: flat until the mouse is over it, then raised; sunken while pressed or checked.
function P.toolButton(el, r, x, y, w, h, st)
    if st.disabled then return end
    if st.pressed or st.checked then
        fill(el, r, x, y, w, h, "checkedBg")
        bevel(el, r, "pressed", x, y, w, h)
    elseif st.hover then
        bevel(el, r, "raised", x, y, w, h)
    end
end

-- Status bar segment: the 1 px sunken frame of the Windows status fields.
function P.statusSegment(el, r, x, y, w, h)
    bevel(el, r, "soft", x + 1, y + 1, w - 2, h - 2)
end

-- Accordion: raised button header (sunken while pressed) and a sunken frame around the body.
function P.accordionHeader(el, r, x, y, w, h, st, info)
    fill(el, r, x, y, w, h, "headerBg")
    bevel(el, r, info.pressed and "pressed" or "raised", x, y, w, h)
end

function P.accordionBody(el, r, x, y, w, h)
    bevel(el, r, "sunken", x, y, w, h)
end

return P
