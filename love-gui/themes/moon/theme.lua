-- "template" theme package: a skeleton for an original pixel-art style.
--
-- The art is one sprite sheet (`sheet.png`) where every UI element has its own delimited cell; the
-- coordinates live in `layout.lua` and the brief for whoever paints the sheet is `SPEC.md`. As shipped, the
-- sheet holds a flat grey wireframe in every cell, so the theme works out of the box; painting the cells
-- (without moving them) is all it takes to give the library a look of its own, with no third-party art.
--
-- To start a new style from this one, copy the folder, rename `name`, and regenerate (README.md).
local pkg = (...):gsub("%.theme$", "")        -- e.g.: "love-gui.themes.template"
local root = pkg:gsub("%.", "/")              -- e.g.: "love-gui/themes/template"
local LIB = root:gsub("/themes/moon$", "") -- e.g.: "love-gui" (the folder may have another name)
local SHEET = root .. "/sheet.png"
local layout = require(pkg .. ".layout")

-- skins[name][state] = { image, region, margins } for every cell of the layout
local skins = {}
for _, c in ipairs(layout.cells) do
    local skin = skins[c.skin]
    if not skin then
        skin = {}
        skins[c.skin] = skin
    end
    skin[c.state] = { image = SHEET, region = { c.x, c.y, c.w, c.h }, margins = c.m, tile = c.tile, center = c.center }
end

return {
    name = "moon",
    requires = { SHEET },
    extends = "classic",

    -- Colors only apply to what has no sprite (text, selections, the widgets listed as "not skinned" in
    -- SPEC.md). Replace them with the palette of the finished art.
    colors = {
        window = { 0.97, 0.94, 0.44 },
        surface = { 0.97, 0.94, 0.44 },
        surfaceAlt = { 0.78, 0.91, 0.66 },
        text = { 0.22, 0.16, 0.06 },
        textDim = { 0.44, 0.31, 0.16 },
        textDisabled = { 0.63, 0.59, 0.51 },
        border = { 0.65, 0.59, 0.18 },
        borderDim = { 0.82, 0.75, 0.35 },
        accent = { 0.19, 0.56, 0.19 },
        accentText = { 0.97, 0.97, 0.85 },
        focus = { 0.97, 0.69, 0.19 },
        selection = { 0.31, 0.69, 0.28 },
        button = { 0.97, 0.94, 0.44 },
        buttonHover = { 1.0, 0.97, 0.56 },
        buttonPressed = { 0.88, 0.82, 0.38 },
    },

    metrics = { fontSize = 16, padding = 8, spacing = 6, titlebarHeight = 24 },

    skins = skins,

    styles = {
        default = { fontPath = LIB .. "/assets/fonts/ark-pixel-10px-monospaced-latin.otf", fontSize=14},
        panel = { skin = "panel" },

        button = { skin = "button", padding = 10, pressedOffset = 1 },
        toolbutton = { skin = "toolbutton", padding = 6, pressedOffset = 1 },
        input = { skin = "input", padding = 6 },
        textarea = { skin = "input", padding = 6 },
        spinbox = { skin = "input", spinSkin = "spin", spinWidth = 14, spinInset = 3 },
        combobox = { skin = "input", arrowSkin = "dropdownArrow", arrowWidth = 20 },
        dropdown = { skin = "button", arrowSkin = "dropdownArrow", arrowWidth = 20 },
        list = { skin = "input", selection = "@selection", selectionText = "@accentText" },

        checkbox = { skin = "checkbox", indicatorSize = 16 },
        radio = { skin = "radio", markCircle = false, indicatorSize = 16 },
        toggle = { skin = "toggle", indicatorSize = 16 },
        slider = {
            trackSkin = "sliderTrack", fillSkin = "sliderFill", thumbSkin = "sliderThumb",
            trackSkinV = "sliderVTrack", fillSkinV = "sliderVFill", thumbSkinV = "sliderVThumb",
            trackHeight = 8, trackWidth = 8, thumbWidth = 16, thumbHeight = 16,
            thumbWidthV = 16, thumbHeightV = 16,
        },
        progress = {
            skin = "progress", fillSkin = "progressFill",
            skinV = "progressV", fillSkinV = "progressVFill",
            fillInset = 2, indicatorSize = 14, indicatorSizeV = 14,
        },
        scrollbar = {
            parts = {
                vertical = { track = "scrollVTrack", thumb = "scrollVThumb", dec = "scrollVDec", inc = "scrollVInc" },
                horizontal = { track = "scrollHTrack", thumb = "scrollHThumb", dec = "scrollHDec", inc = "scrollHInc" },
            },
        },
        tree = { arrowSkin = "treeOpen", arrowCollapsedSkin = "treeClosed" },
        tabs = { bodySkin = "tabBody", tabSkin = "tab", tabHoverSkin = "tabHover", tabActiveSkin = "tabActive" },

        menu = { skin = "popup", borderWidth = 4 },
        menubar = { skin = "menubar" },
        tooltip = { skin = "tooltip", padding = 6 },
        toast = { skin = "toast" },
        toolbar = { skin = "toolbar" },
        statusbar = { skin = "statusbar" },
        inspector = {
            headerBg = "@buttonPressed",
            hover = { headerBg = "@buttonHover" },
        },

        window = { skin = "window", padding = 0, borderWidth = 0 },
        titlebar = { skin = "titlebar", bg = false, fg = "@text", height = "@titlebarHeight", padding = 8,
            checked = { bg = false, fg = "@text" } },
        titlebarButton = {
            skin = false, bg = false, borderWidth = 0, padding = 0, pressedOffset = 0,
            closeSkin = "close", minimizeSkin = "minimize", maximizeSkin = "maximize", restoreSkin = "restore",
        },
    },
}
