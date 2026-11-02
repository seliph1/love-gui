-- "Windows 98" theme drawn with code only: no textures or skins, like the CSS recreations
-- (98.css). The drawing of each part (1-2 px bevels in four system colors, title bar
-- gradient, pixel art for the mark, the radio and the window icons) lives in `draw.lua` and
-- `pixmaps.lua`, in this folder; the styles below only connect each part to its painter
-- (`paint`, `arrowPaint`, `trackPaint`... see `Style.paint`) and give colors and measures.
-- Swapping the `bevel*` colors (or inheriting from this theme) gives the classic Windows schemes.
-- The font (Roboto, in assets/fonts) is the only file dependency outside the folder.
local pkg = (...):gsub("%.theme$", "")                       -- e.g.: "love-gui.themes.win98"
local libRoot = pkg:gsub("%.themes%.win98$", ""):gsub("%.", "/") -- e.g.: "love-gui"
local font = libRoot .. "/assets/fonts/Roboto-Regular.ttf"
local P = require(pkg .. ".draw")

local FACE = { 0.753, 0.753, 0.753 }       -- #c0c0c0
local WHITE = { 1, 1, 1 }
local BLACK = { 0, 0, 0 }

return {
    name = "win98",
    extends = "classic",

    colors = {
        window = FACE,
        surface = FACE,
        surfaceAlt = WHITE,
        text = BLACK,
        textDisabled = { 0.5, 0.5, 0.5 },   -- #808080
        border = { 0.04, 0.04, 0.04 },
        button = FACE,
        buttonHover = FACE,                 -- Windows 98 does not highlight the button on hover
        buttonPressed = FACE,
        accent = { 0, 0, 0.5 },             -- #000080
        accentText = WHITE,
        focus = BLACK,

        -- chanfros
        bevelHi = WHITE,
        bevelLight = { 0.875, 0.875, 0.875 },   -- #dfdfdf
        bevelShadow = { 0.5, 0.5, 0.5 },        -- #808080
        bevelDark = { 0.04, 0.04, 0.04 },       -- #0a0a0a

        -- title bar: active and inactive window
        titleActiveFrom = { 0, 0, 0.5 },                    -- #000080
        titleActiveTo = { 0.063, 0.518, 0.816 },            -- #1084d0
        titleInactiveFrom = { 0.5, 0.5, 0.5 },              -- #808080
        titleInactiveTo = { 0.71, 0.71, 0.71 },             -- #b5b5b5
        titleInactiveText = FACE,

        tooltipBg = { 1, 1, 0.882 },                        -- #ffffe1
    },

    metrics = { fontSize = 12, padding = 6, spacing = 6, borderWidth = 2, titlebarHeight = 18 },

    styles = {
        default = {
            fontPath = font,
            disabledShadow = "@bevelHi",    -- embossed disabled text
            focusPaint = P.focus(2),        -- foco pontilhado
        },

        -- grouping: "engraved" frame
        panel = { bg = "@surface", paint = P.panel, borderPaint = P.panelBorder, borderWidth = 2 },

        button = {
            paint = P.button, borderWidth = 2, padding = 8,
            pressedOffset = 1,
            focusPaint = P.focus(4),
            disabled = { fg = "@textDisabled" },
        },

        input = { paint = P.field, borderWidth = 2, padding = 4, focused = { borderColor = "@border" } },
        spinbox = {
            spinWidth = 16, spinInset = 2, spinPaint = P.spin,
            buttonActive = "@surface", arrow = "@text",
        },

        combobox = { arrowWidth = 18, arrowBg = "@surface", arrowPaint = P.dropdownArrow },

        checkbox = {
            indicatorPaint = P.checkbox, indicatorSize = 13, mark = "@text",
            hover = { bg = "@surfaceAlt" },
            focusPaint = P.focus(0),
            disabled = { mark = "@textDisabled", bg = "@surface" },
        },
        radio = {
            indicatorPaint = P.radio, indicatorSize = 12, mark = "@text",
            hover = { bg = "@surfaceAlt" },
        },
        toggle = {
            indicatorPaint = P.toggle, knobBg = "@surface", bg = "@surfaceAlt",
            indicatorSize = 14, checked = { bg = "@accent" },
            disabled = { bg = "@surface", knobBg = "@surface" },
        },

        slider = {
            trackHeight = 4, thumbWidth = 11, thumbHeight = 21, bg = "@surface", thumb = "@surface",
            trackPaint = P.sliderTrack, thumbPaint = P.sliderThumb,
        },
        progress = {
            bg = "@surface", paint = P.progress, borderWidth = 1, indicatorSize = 18,
            fillPaint = P.progressFill, fillInset = 2, fillBlock = 8, fillGap = 2,
        },

        scrollbar = {
            bg = "@surfaceAlt", trackPattern = "@surface", thumb = "@surface",
            button = "@surface", buttonActive = "@surface", arrow = "@text",
            trackPaint = P.scrollTrack, decPaint = P.scrollDec, incPaint = P.scrollInc, thumbPaint = P.scrollThumb,
            borderWidth = 0, minThumb = 8,
        },

        list = {
            paint = P.field, borderPaint = P.fieldBorder, borderWidth = 2, scrollbarSize = 16,
            rowHover = "@surfaceAlt", selection = "@accent", selectionText = "@accentText",
            focusPaint = P.noFocus,
        },
        tree = { arrowPaint = P.treeArrow, arrowBoxColor = "@bevelShadow" },
        table = { headerBg = "@surface", headerPaint = P.tableHeader, headerFg = "@text" },

        menu = { paint = P.raised, borderWidth = 2, bg = "@surface" },
        menubar = { bg = "@surface", borderWidth = 0 },

        dropdown = {
            paint = P.dropdown, borderWidth = 2, bg = "@surfaceAlt", padding = 4, arrowWidth = 18,
            arrowBg = "@surface", arrowPaint = P.dropdownArrow, selection = "@accent",
            focusPaint = P.noFocus,
            focused = { fg = "@accentText" },
        },

        tabs = {
            bg = "@surface", borderWidth = 2, bodyPaint = P.tabBody, tabPaint = P.tab,
            tabBg = "@surface", tabHoverBg = "@surface", activeBg = "@surface",
            focusColor = "@focus", focusPaint = P.noFocus,
        },

        splitter = { bg = "@surface", paint = P.splitter },
        toolbar = { bg = "@surface", paint = P.toolbar, lineColor = false, edgePadding = 2 },
        toolbutton = { paint = P.toolButton, padding = 6, pressedOffset = 1, checkedBg = "@bevelLight", focusPaint = P.focus(4),
            checked = { fg = "@text" } },
        statusbar = { bg = "@surface", lineColor = false, edgePadding = 2 },
        statussegment = { paint = P.statusSegment, divider = false, padding = 6, hover = { bg = false } },
        colorpicker = { bg = "@surface", paint = P.panel, borderWidth = 2, markDark = "@bevelDark", edge = "@bevelDark" },
        inspector = { bg = "@surface", headerBg = "@surface", headerPaint = P.accordionHeader, headerHeight = 22,
            hover = { headerBg = "@surface" } },
        accordion = {
            headerHeight = 24, headerBg = "@surface", bodyBg = "@surface", borderWidth = 2,
            headerPaint = P.accordionHeader, borderPaint = P.accordionBody,
            pressedOffset = 1, focusPaint = P.focus(4),
        },

        separator = { fg = "@bevelShadow", highlight = "@bevelHi", paint = P.separator },
        tooltip = { bg = "@tooltipBg", borderWidth = 1, borderColor = "@bevelDark" },

        window = { bg = "@window", paint = P.window, borderWidth = 4 },
        titlebarButton = { paint = P.button, padding = 0, glyphPaint = P.windowGlyph },
        titlebar = {
            padding = 3, height = "@titlebarHeight", buttonWidth = 16,
            bg = false, paint = P.titlebar, fg = "@titleInactiveText",
            checked = { fg = "@accentText" }, -- active window
        },
    },
}
