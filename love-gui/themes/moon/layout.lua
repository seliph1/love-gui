-- Sprite sheet layout of the "template" theme: the single source of truth for every cell.
--
-- `theme.lua` reads this file to build the skins; `gen/` reads it to draw `sheet.png` (the blank sheet),
-- `guide.png` (annotated copy) and `SPEC.md` (the brief for whoever paints it). To move or add a cell, edit
-- it here and run the generator again (see README.md): nothing else holds coordinates.
--
-- A cell is one image of one skin state: `skin` + `state` is the key theme.lua registers, `w`/`h` is its
-- size in sheet pixels (1 sheet pixel = 1 screen pixel), `m` the 9-patch margins (number or
-- { left, top, right, bottom }; the corners keep their size and the rest stretches). `tile` makes the
-- centre repeat instead of stretching (`true`), or the edges too (`"all"`): see NinePatch.
-- Cells are placed automatically, row after row; every row has a title band and a label band above it.
local WIDTH = 512
local MARGIN = 8     -- sheet border
local GAP = 6        -- between cells of a row
local MIN_PITCH = 30 -- narrow cells still get this much room so their label fits in the guide
local TITLE_H = 12   -- row title band
local LABEL_H = 10   -- cell label band
local ROW_GAP = 8

-- cells of the same size/margins for a list of states
local function states(skin, list, w, h, m, extra)
    local out = {}
    for _, state in ipairs(list) do
        local c = { skin = skin, state = state, w = w, h = h, m = m }
        for k, v in pairs(extra or {}) do c[k] = v end
        out[#out + 1] = c
    end
    return out
end

local function join(...)
    local out = {}
    for _, list in ipairs({ ... }) do
        for _, c in ipairs(list) do out[#out + 1] = c end
    end
    return out
end

local BTN = { "normal", "hover", "pressed", "disabled", "focused" }
local CHECK = { "normal", "hover", "checked", "disabled", "disabledChecked" }

-- Row order is the order on the sheet. `use` says who draws the skin (for the spec).
local rows = {
    {
        title = "Button",
        use = "Button, Dropdown (body), and every widget that inherits the `button` style.",
        note = "Raised, interactive look. `pressed` is drawn 1 px lower by the theme (pressedOffset), so keep the content centred.",
        cells = states("button", BTN, 24, 24, 8, { tone = "button", tile = "all" }),
    },
    {
        title = "Tool button",
        use = "Toolbar buttons (toggle buttons use `checked`).",
        note = "Usually flat: `normal` may be fully transparent so the toolbar shows through; hover/pressed/checked add the frame.",
        cells = states("toolbutton", { "normal", "hover", "pressed", "checked", "disabled", "focused" }, 24, 24, 2, { tone = "tool", tile = "all"}),
    },
    {
        title = "Text field",
        use = "TextInput, TextArea, CodeEditor, ComboBox, SpinBox, and the frame of List / Tree / Table / Log / Markdown.",
        note = "Sunken look. The inside must stay calm (flat light or dark): text is drawn on top of it.",
        cells = states("input", { "normal", "focused", "disabled" }, 20, 20, 2, { tone = "field", tile = "all" }),
    },
    {
        title = "Surfaces",
        use = "panel: Container/Panel. popup: Menu, dropdown list, context menu. tooltip: Tooltip. toast: Toast. window: window body.",
        note = "Neutral backgrounds that hold other widgets: avoid strong texture near the centre, content is placed over it.",
        cells = join(
            states("panel", { "normal" }, 24, 24, 8, { tone = "panel", tile = "all" }),
            states("popup", { "normal" }, 24, 24, 8, { tone = "panel", tile = "all" }),
            states("tooltip", { "normal" }, 16, 16, 0, { tone = "panel", tile = "all" }),
            states("toast", { "normal" }, 24, 24, 8, { tone = "panel" , tile = "all"}),
            states("window", { "normal" }, 24, 24, 8, { tone = "panel", tile = "all" })
        ),
    },
    {
        title = "Bars",
        use = "toolbar: Toolbar. statusbar: StatusBar. menubar: MenuBar. titlebar: window title bar (`checked` = active window).",
        note = "Bars are wider than the cell: the centre and edges REPEAT (tile) across the whole bar, so they must join seamlessly.",
        cells = join(
            states("toolbar", { "normal" }, 24, 24, 8, { tone = "bar", tile = "all" }),
            states("statusbar", { "normal" }, 24, 24, 8, { tone = "bar", tile = "all" }),
            states("menubar", { "normal" }, 24, 24, 8, { tone = "bar", tile = "all" }),
            states("titlebar", { "normal", "checked" }, 24, 24, 8, { tone = "bar", tile = "all" })
        ),
    },
    {
        title = "Window buttons",
        use = "Title bar buttons, drawn at their original size (no stretching).",
        note = "Each image includes its own background AND its icon. Window buttons are 16 x 14 px.",
        cells = join(
            states("close", { "normal", "hover", "pressed" }, 16, 14, 0, { glyph = "x", tone = "button" }),
            states("minimize", { "normal", "hover", "pressed" }, 16, 14, 0, { glyph = "min", tone = "button" }),
            states("maximize", { "normal", "hover", "pressed" }, 16, 14, 0, { glyph = "max", tone = "button" }),
            states("restore", { "normal", "hover", "pressed" }, 16, 14, 0, { glyph = "restore", tone = "button" })
        ),
    },
    {
        title = "Tabs",
        use = "Tabs: each tab header and the body below. The active tab is stretched 2 px down so it joins the body.",
        note = "`tabActive` must blend into `tabBody`'s top edge (no bottom border). Bottom margin is 0: the tab opens into the body.",
        cells = join(
            states("tab", { "normal" }, 24, 24, { 8, 8, 8, 3 }, { tone = "button" , tile = "all"}),
            states("tabHover", { "normal" }, 24, 24, { 8, 8, 8, 3 }, { tone = "button" , tile = "all"}),
            states("tabActive", { "normal" }, 24, 24, { 8, 8, 8, 0 }, { tone = "panel" , tile = "all"}),
            states("tabBody", { "normal" }, 24, 24, 8, { tone = "panel", tile = "all" })
        ),
    },
    {
        title = "Checkbox",
        use = "Checkbox, drawn 16 x 16 at its original size.",
        note = "The tick is part of the `checked` images (and of `disabledChecked`). `normal`/`hover`/`disabled` are the empty box.",
        cells = states("checkbox", CHECK, 16, 16, 0, { tone = "field", glyph = "check", glyphOn = { "checked", "disabledChecked" } }),
    },
    {
        title = "Radio",
        use = "Radio, 16 x 16.",
        note = "Same states as the checkbox; the dot is part of the checked images.",
        cells = states("radio", CHECK, 16, 16, 0, { tone = "field", shape = "circle", glyph = "dot", glyphOn = { "checked", "disabledChecked" } }),
    },
    {
        title = "Toggle (switch)",
        use = "Toggle, 32 x 16. Width follows this aspect ratio, so the height is fixed at 16.",
        note = "Track AND knob are in the image: `normal` = off (knob left), `checked` = on (knob right).",
        cells = states("toggle", CHECK, 32, 16, 0, { tone = "field", glyph = "knob", glyphOn = { "checked", "disabledChecked" } }),
    },
    {
        title = "Slider (horizontal)",
        use = "Slider (horizontal): track, the filled part, and the handle.",
        note = "Track and fill are 8 x 8 and stretch horizontally. Shading runs top-to-bottom. The handle is drawn at 16 x 16.",
        cells = join(
            states("sliderTrack", { "normal", "disabled" }, 8, 8, 3, { tone = "dark" }),
            states("sliderFill", { "normal", "disabled" }, 8, 8, 3, { tone = "fill" }),
            states("sliderThumb", { "normal", "hover", "pressed", "disabled" }, 16, 16, 0, { tone = "button" })
        ),
    },
    {
        title = "Slider (vertical)",
        use = "Slider (vertical): track, the filled part, and the handle.",
        note = "Track and fill are 8 x 8 and stretch vertically. Shading runs left-to-right across the 8 px width. The handle is drawn at 16 x 16.",
        cells = join(
            states("sliderVTrack", { "normal", "disabled" }, 8, 8, 3, { tone = "dark" }),
            states("sliderVFill", { "normal", "disabled" }, 8, 8, 3, { tone = "fill" }),
            states("sliderVThumb", { "normal", "hover", "pressed", "disabled" }, 16, 16, 0, { tone = "button" })
        ),
    },
    {
        title = "Progress bar (horizontal)",
        use = "ProgressBar (horizontal): the trough and the fill (inset 2 px inside the trough).",
        note = "The fill stretches horizontally; keep its left and right ends inside the 2 px margins.",
        cells = join(
            states("progress", { "normal", "disabled" }, 24, 14, 4, { tone = "dark" }),
            states("progressFill", { "normal", "disabled" }, 7, 7, 0, { tone = "fill", tile = true })
        ),
    },
    {
        title = "Progress bar (vertical)",
        use = "ProgressBar (vertical): the trough and the fill (inset 2 px inside the trough).",
        note = "The fill stretches vertically; keep its top and bottom ends inside the 2 px margins.",
        cells = join(
            states("progressV", { "normal", "disabled" }, 14, 24, 4, { tone = "dark" }),
            states("progressVFill", { "normal", "disabled" }, 7, 7, 0, { tone = "fill", tile = true })
        ),
    },
    {
        title = "Arrows and spinner",
        use = "dropdownArrow: arrow button of Dropdown/ComboBox. spin: the two stacked SpinBox buttons (up above, down below). treeOpen/treeClosed: Tree node arrows.",
        note = "Drawn at original size on top of the field: include the button background if you want one. The `spin` cell is 14 x 22: upper half = up, lower half = down.",
        cells = join(
            states("dropdownArrow", { "normal", "hover", "pressed", "disabled" }, 16, 16, 0, { glyph = "down", tone = "button" }),
            states("spin", { "normal", "hover", "pressed", "disabled" }, 14, 22, 0, { glyph = "spin", tone = "button" }),
            states("treeOpen", { "normal" }, 12, 12, 0, { glyph = "down", tone = "none" }),
            states("treeClosed", { "normal" }, 12, 12, 0, { glyph = "right", tone = "none" })
        ),
    },
    {
        title = "Scrollbar, vertical",
        use = "Scrollbar (vertical). One image per part, no states. The bar is 16 px wide.",
        note = "The track repeats along its length (tile) and the thumb stretches (margins top/bottom only). Thumb min length is its two margins. The arrow buttons are 16 x 16.",
        cells = join(
            states("scrollVTrack", { "normal" }, 16, 16, 0, { tone = "dark"}),
            states("scrollVThumb", { "normal" }, 16, 16, 2, { tone = "button" }),
            states("scrollVDec", { "normal" }, 16, 16, 0, { glyph = "up", tone = "button" }),
            states("scrollVInc", { "normal" }, 16, 16, 0, { glyph = "down", tone = "button" })
        ),
    },
    {
        title = "Scrollbar, horizontal",
        use = "Scrollbar (horizontal). Same as the vertical one, rotated.",
        note = "The track repeats along its length (tile) and the thumb stretches (margins left/right only).",
        cells = join(
            states("scrollHTrack", { "normal" }, 16, 16, 0, { tone = "dark"}),
            states("scrollHThumb", { "normal" }, 16, 16, 2, { tone = "button" }),
            states("scrollHDec", { "normal" }, 16, 16, 0, { glyph = "left", tone = "button" }),
            states("scrollHInc", { "normal" }, 16, 16, 0, { glyph = "right", tone = "button" })
        ),
    },
}

-- Placement. Everything is integer: sprites must start on whole pixels.
local cells, y = {}, MARGIN
for _, row in ipairs(rows) do
    row.y = y
    y = y + TITLE_H + LABEL_H
    local x, tallest = MARGIN, 0
    for _, c in ipairs(row.cells) do
        c.x, c.y, c.row = x, y, row
        local mw, mh = c.m, c.m
        if type(c.m) == "table" then mw, mh = c.m[1] + c.m[3], c.m[2] + c.m[4] else mw, mh = c.m * 2, c.m * 2 end
        assert(mw <= c.w and mh <= c.h, ("%s.%s: margins do not fit in %dx%d"):format(c.skin, c.state, c.w, c.h))
        x = x + math.max(c.w, MIN_PITCH) + GAP
        tallest = math.max(tallest, c.h)
        cells[#cells + 1] = c
    end
    assert(x - GAP + MARGIN <= WIDTH, "row too wide: " .. row.title)
    y = y + tallest + ROW_GAP
end

local HEIGHT = math.ceil((y + MARGIN - ROW_GAP) / 16) * 16

return {
    width = WIDTH,
    height = HEIGHT,
    titleH = TITLE_H,
    labelH = LABEL_H,
    rows = rows,
    cells = cells,
}
