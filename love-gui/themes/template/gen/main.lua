-- Generator of the "template" theme files, from `layout.lua`:
--   sheet.png  the sprite sheet (a flat wireframe in every cell; `--blank` writes it fully transparent)
--   guide.png  the same sheet enlarged 4x with cell bounds (magenta), 9-patch margins (cyan) and labels
--   SPEC.md    the brief for whoever paints the sheet (tables of cells included)
--
-- Run from the repository root:   love love-gui/themes/template/gen [--blank] [--keep-sheet]
-- `--keep-sheet` leaves sheet.png alone (use it once the art is painted: only guide.png and SPEC.md change).
-- (use lovec.exe on Windows to see the output). Nothing here is loaded by the library itself.
local S = 4 -- guide.png scale

local dir -- themes/template
local L   -- layout

local function fmtMargins(m)
    if type(m) == "table" then
        if m[1] == 0 and m[2] == 0 and m[3] == 0 and m[4] == 0 then return "none" end
        return ("l%d t%d r%d b%d"):format(m[1], m[2], m[3], m[4])
    end
    return m == 0 and "none" or tostring(m)
end

local function fmtTile(t)
    if t == "all" then return "repeats (centre + edges)" end
    return t and "repeats (centre)" or "stretches"
end

local function marginsOf(m)
    if type(m) == "table" then return m[1], m[2], m[3], m[4] end
    return m, m, m, m
end

---------------------------------------------------------------------------
-- Wireframe (placeholder art): flat fills, 1 px outlines, tiny pixel glyphs
---------------------------------------------------------------------------

local ACCENT, ACCENT_DARK = { 0.35, 0.55, 0.9 }, { 0.15, 0.3, 0.6 }
local TONES = {
    button = { fill = { 0.8, 0.8, 0.8 }, line = { 0.2, 0.2, 0.2 } },
    tool = { fill = { 0.8, 0.8, 0.8 }, line = { 0.2, 0.2, 0.2 } },
    field = { fill = { 1, 1, 1 }, line = { 0.25, 0.25, 0.25 } },
    panel = { fill = { 0.78, 0.78, 0.78 }, line = { 0.25, 0.25, 0.25 } },
    bar = { fill = { 0.72, 0.72, 0.72 }, line = { 0.3, 0.3, 0.3 } },
    dark = { fill = { 0.35, 0.35, 0.35 }, line = { 0.15, 0.15, 0.15 } },
    fill = { fill = ACCENT, line = ACCENT_DARK },
}

local PATTERNS = {
    x = { "#.....#", ".#...#.", "..#.#..", "...#...", "..#.#..", ".#...#.", "#.....#" },
    min = { "#######", "#######" },
    max = { "#######", "#######", "#.....#", "#.....#", "#.....#", "#.....#", "#######" },
    restore = { "..#####", "..#####", "..#...#", "#####.#", "#####.#", "#...###", "#...#..", "#####.." },
    check = { "......#", ".....##", "#...##.", "##.##..", ".###...", "..#...." },
    dot = { ".####.", "######", "######", "######", "######", ".####." },
    down = { "#######", ".#####.", "..###..", "...#..." },
    up = { "...#...", "..###..", ".#####.", "#######" },
    left = { "...#", "..##", ".###", "####", ".###", "..##", "...#" },
    right = { "#...", "##..", "###.", "####", "###.", "##..", "#..." },
    fader = { "########" },
}

local function lighten(c, d) return { math.min(1, c[1] + d), math.min(1, c[2] + d), math.min(1, c[3] + d) } end

local function drawWireframe(data, cell)
    local W, H = data:getDimensions()
    local function px(x, y, c)
        if x >= 0 and y >= 0 and x < W and y < H then data:setPixel(x, y, c[1], c[2], c[3], c[4] or 1) end
    end
    local tone = TONES[cell.tone]
    local state = cell.state
    local x0, y0, w, h = cell.x, cell.y, cell.w, cell.h
    local checkedLike = state == "checked" or state == "disabledChecked"
    local disabled = state == "disabled" or state == "disabledChecked"

    if tone then
        local fill, line = tone.fill, tone.line
        if state == "hover" then fill = lighten(fill, 0.08)
        elseif state == "pressed" then fill = lighten(fill, -0.15)
        elseif state == "focused" then line = ACCENT
        elseif disabled then fill, line = lighten(fill, 0.08), { 0.55, 0.55, 0.55 } end
        if cell.tone == "tool" and state == "normal" then fill, line = nil, nil end -- flat until hovered
        if (cell.tone == "tool" and checkedLike) or (cell.skin == "titlebar" and state == "checked") then fill = ACCENT end
        if cell.skin == "toggle" and checkedLike then fill = disabled and { 0.6, 0.7, 0.85 } or ACCENT end

        local cx, cy = x0 + w / 2, y0 + h / 2
        local function inside(x, y)
            if x < x0 or y < y0 or x >= x0 + w or y >= y0 + h then return false end
            if cell.shape == "circle" then
                local dx, dy = (x + 0.5 - cx) / (w / 2), (y + 0.5 - cy) / (h / 2)
                return dx * dx + dy * dy <= 1
            end
            -- 1 px rounded corners on anything big enough to take them
            if w >= 8 and h >= 8 and cell.tone ~= "bar" then
                local lx, ly = x - x0, y - y0
                if (lx == 0 or lx == w - 1) and (ly == 0 or ly == h - 1) then return false end
            end
            return true
        end
        for y = y0, y0 + h - 1 do
            for x = x0, x0 + w - 1 do
                if inside(x, y) then
                    local edge = not (inside(x - 1, y) and inside(x + 1, y) and inside(x, y - 1) and inside(x, y + 1))
                    -- the active tab opens into the body: no bottom line
                    if cell.skin == "tabActive" and y == y0 + h - 1 then edge = false end
                    local c = edge and line or fill
                    if c then px(x, y, c) end
                end
            end
        end
    end

    local function pattern(name, rx, ry, rw, rh, color)
        local rows = PATTERNS[name]
        local ox = rx + math.floor((rw - #rows[1]) / 2)
        local oy = ry + math.floor((rh - #rows) / 2)
        for j, row in ipairs(rows) do
            for i = 1, #row do
                if row:sub(i, i) == "#" then px(ox + i - 1, oy + j - 1, color) end
            end
        end
    end

    local ink = disabled and { 0.55, 0.55, 0.55 } or { 0.1, 0.1, 0.1 }
    if (cell.skin == "toggle") then
        local k = h - 6
        local kx = checkedLike and (x0 + w - 3 - k) or (x0 + 3)
        local knob = checkedLike and { 1, 1, 1 } or ink
        for y = y0 + 3, y0 + 3 + k - 1 do for x = kx, kx + k - 1 do px(x, y, knob) end end
    elseif cell.glyph == "spin" then
        pattern("up", x0, y0, w, h / 2, ink)
        pattern("down", x0, y0 + h / 2, w, h / 2, ink)
    elseif cell.glyph then
        local on = true
        if cell.glyphOn then
            on = false
            for _, s in ipairs(cell.glyphOn) do if s == state then on = true end end
        end
        if on then pattern(cell.glyph, x0, y0, w, h, ink) end
    end
end

---------------------------------------------------------------------------
-- Guide
---------------------------------------------------------------------------

local function drawGuide(sheetData)
    local cv = love.graphics.newCanvas(L.width * S, L.height * S)
    love.graphics.setCanvas(cv)
    love.graphics.clear(0.16, 0.16, 0.18, 1)
    -- checkerboard behind each cell so transparency is visible
    for _, c in ipairs(L.cells) do
        for by = 0, c.h - 1, 2 do
            for bx = 0, c.w - 1, 2 do
                local v = ((bx + by) / 2) % 2 == 0 and 0.3 or 0.36
                love.graphics.setColor(v, v, v)
                love.graphics.rectangle("fill", (c.x + bx) * S, (c.y + by) * S,
                    math.min(2, c.w - bx) * S, math.min(2, c.h - by) * S)
            end
        end
    end
    local img = love.graphics.newImage(sheetData)
    img:setFilter("nearest", "nearest")
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(img, 0, 0, 0, S, S)

    local titleFont, labelFont = love.graphics.newFont(18), love.graphics.newFont(9)
    for _, row in ipairs(L.rows) do
        love.graphics.setFont(titleFont)
        love.graphics.setColor(1, 0.85, 0.3)
        love.graphics.print(row.title, 8 * S, row.y * S + 4)
    end
    for _, c in ipairs(L.cells) do
        love.graphics.setFont(labelFont)
        love.graphics.setColor(0.9, 0.9, 0.9)
        local ml, mt, mr, mb = marginsOf(c.m)
        love.graphics.print(("%s\n%s\n%dx%d  m %s%s"):format(c.skin, c.state, c.w, c.h,
            (fmtMargins(c.m):gsub("[lrtb]", "")), c.tile and "  TILE" or ""),
            c.x * S, (c.y - L.labelH) * S + 1)
        love.graphics.setLineWidth(1)
        love.graphics.setColor(0, 0.9, 0.9, 0.9)
        local X, Y, Wd, Ht = c.x * S, c.y * S, c.w * S, c.h * S
        if ml > 0 then love.graphics.line(X + ml * S, Y, X + ml * S, Y + Ht) end
        if mr > 0 then love.graphics.line(X + Wd - mr * S, Y, X + Wd - mr * S, Y + Ht) end
        if mt > 0 then love.graphics.line(X, Y + mt * S, X + Wd, Y + mt * S) end
        if mb > 0 then love.graphics.line(X, Y + Ht - mb * S, X + Wd, Y + Ht - mb * S) end
        love.graphics.setColor(1, 0.2, 0.8)
        love.graphics.rectangle("line", X - 0.5, Y - 0.5, Wd + 1, Ht + 1)
    end
    love.graphics.setCanvas()
    return love.graphics.readbackTexture and love.graphics.readbackTexture(cv) or cv:newImageData() -- 12.x / 11.x
end

---------------------------------------------------------------------------
-- SPEC.md
---------------------------------------------------------------------------

local HEADER = [[
# Art brief: pixel-art UI sprite sheet

This is the brief for painting the **`sheet.png`** of the `template` theme of love-gui (a Lua GUI library for
LÖVE). The library already knows where every element lives on the sheet; **the job is to paint inside the
cells, nothing else.** Open `guide.png` (same sheet at 4x, with every cell labelled, its bounds in magenta and
its 9-patch margins in cyan) next to `sheet.png` while working.

## Style brief (filled in by whoever requests the art)

| | |
|---|---|
| Mood / genre | _TODO: e.g. cozy farm sim, sci-fi terminal, dungeon crawler_ |
| Palette | _TODO: 8-16 colours as hex, or "free choice, max N colours"_ |
| Outline | _TODO: e.g. 1 px dark outline on everything / selective outline / none_ |
| Light source | _TODO: e.g. top-left, so raised parts are lighter on top/left_ |
| Shapes | _TODO: square / 1 px rounded corners / chamfered_ |
| References | _TODO: links or images_ |

Everything must be **original art**: do not trace, recolour or copy a commercial or licensed UI pack. The point of
this theme is to be free of third-party sprites.

## Hard rules

1. **PNG, RGBA, exactly the size of the current `sheet.png` (]] .. "%dx%d" .. [[ px).** Do not resize, crop or move anything.
2. **Paint only inside the cells.** The coordinates in the tables below are exact (`x, y` = top-left, `w x h` =
   size, in pixels, origin at the top-left of the sheet). The bands between cells (titles, labels) and the cell
   gaps stay fully transparent.
3. **Pixel art, 1:1.** No anti-aliasing, no blur, no half-transparent edge pixels (unless that is the style), no
   scaling or rotation of a drawing. The engine draws sprites with nearest-neighbour filtering.
4. **Every pixel of a cell is yours:** a cell that is not fully opaque is allowed (rounded corners, flat tool
   buttons), but then the transparent pixels must be deliberate.
5. **Keep the states of one skin consistent:** same silhouette, same size; only colours/shading/offset change.
   `normal` is the reference; `hover` slightly lighter/brighter; `pressed` darker or shifted down; `disabled`
   desaturated and low contrast; `focused` has a clearly visible highlight (the keyboard-focus indication);
   `checked` is the "on" look.
6. **Legible at 1x.** A user will see this at real size (no zoom): details smaller than a pixel group do not exist.
7. **Text sits on top.** Anything text is drawn over (buttons, fields, tabs, menus, bars) must keep its centre
   calm and contrasted against the text colours chosen in the palette (see "Palette" below).

## How the 9-patch cells work

Most cells are *stretched* to the size of the widget. A cell with margins `l t r b` is cut by four lines:

```
 <- l ->|                 |<- r ->
 +------+-----------------+------+  ---
 |corner|   top edge      |corner|   t
 +------+-----------------+------+  ---
 | left |     centre      | right|
 | edge |   (stretched)   | edge |
 +------+-----------------+------+  ---
 |corner|   bottom edge   |corner|   b
 +------+-----------------+------+  ---
```

* **Corners** (margin x margin) are drawn as-is. Put all non-repeating detail here.
* **Edges** are stretched along one axis, the **centre** along both: they must look right when stretched, so
  keep them to flat colours, simple gradients (hard-stepped) or 1 px lines. No unique detail.
* Cells marked **repeats** in the `fill` column are *tiled* instead of stretched: the centre (and, for
  "centre + edges", the edges along their long side) is repeated at its original size, with the last copy cut
  off. Those areas must **join seamlessly** left-right and top-bottom (texture, dither, brick, scanlines...).
* Margin `none` means the cell is **not** stretched on that side (fixed-size icons such as checkboxes and arrows).
* The cyan lines in `guide.png` are those cut lines. The margins are part of the design: if a drawing cannot be
  cut at the proposed margin, say so and propose another instead of drawing past the line.

## Palette to hand back

The widgets that have **no sprite** (see below) and all text are coloured by theme tokens in `theme.lua`
(`colors = {...}`). Hand back the finished palette as hex so they can be set to match the art:

`window`, `surface` (panel colour), `surfaceAlt` (field colour), `text`, `textDim`, `textDisabled`, `border`,
`borderDim`, `accent` (selection / progress / links), `accentText` (text on the accent), `focus`, `selection`,
`button`, `buttonHover`, `buttonPressed`.

## Cells

Rows run top to bottom as on the sheet. `margins` are in pixels.
]]

local FOOTER = [[

## Widgets without sprites

These do not read any cell. They are drawn with flat colours taken from the palette tokens above, so they will
follow the art once the palette is set: Inspector, ColorPicker, Accordion, Breadcrumb, Stepper, Dial, Carousel,
GraphEditor, Separator, dock splitters, the focus ring around other widgets, list/menu row selection, table
headers, text selection, tab close buttons, and the minimise/maximise glyph when no window-button cells are used.
Scrollbars only support one image per part (no hover/pressed variants).

## Acceptance checklist

- [ ] Same dimensions as the original sheet; nothing painted outside a cell.
- [ ] Every cell is filled; every state of every skin is present and consistent.
- [ ] 9-patch cells survive being stretched (try 3x the size in an image editor with nearest-neighbour).
- [ ] Palette handed back as hex for the tokens listed above.
- [ ] Checked/on states are obvious without relying on colour alone (shape or position changes too).
- [ ] No third-party art was used as a base.
]]

local function writeSpec(path)
    local out = { HEADER:format(L.width, L.height) }
    for _, row in ipairs(L.rows) do
        out[#out + 1] = ("\n### %s\n\n**Used by:** %s\n\n%s\n\n"):format(row.title, row.use, row.note)
        out[#out + 1] = "| skin | state | x | y | w | h | margins | fill |\n|---|---|---|---|---|---|---|---|\n"
        for _, c in ipairs(row.cells) do
            out[#out + 1] = ("| `%s` | `%s` | %d | %d | %d | %d | %s | %s |\n"):format(
                c.skin, c.state, c.x, c.y, c.w, c.h, fmtMargins(c.m), fmtTile(c.tile))
        end
    end
    out[#out + 1] = FOOTER
    local f = assert(io.open(path, "wb"))
    f:write(table.concat(out))
    f:close()
end

local function writePng(path, imageData)
    local f = assert(io.open(path, "wb"))
    f:write(imageData:encode("png"):getString())
    f:close()
end

---------------------------------------------------------------------------

-- this folder is its own LÖVE project (run on its own), not the library's main.lua: hence the duplicate
---@diagnostic disable-next-line: duplicate-set-field
function love.load(args)
    local blank, keepSheet = false, false
    for _, a in ipairs(args or {}) do
        if a == "--blank" then blank = true elseif a == "--keep-sheet" then keepSheet = true end
    end

    dir = (love.filesystem.getSource():gsub("\\", "/"):gsub("/gen/?$", ""))
    L = assert(dofile(dir .. "/layout.lua"))

    local wire = love.image.newImageData(L.width, L.height)
    for _, c in ipairs(L.cells) do drawWireframe(wire, c) end

    if keepSheet then
        print("sheet.png left untouched (--keep-sheet)")
    else
        writePng(dir .. "/sheet.png", blank and love.image.newImageData(L.width, L.height) or wire)
    end
    writePng(dir .. "/guide.png", drawGuide(wire))
    writeSpec(dir .. "/SPEC.md")

    print(("template: %d cells, sheet %dx%d%s"):format(#L.cells, L.width, L.height, blank and " (blank)" or ""))
    love.event.quit(0)
end
