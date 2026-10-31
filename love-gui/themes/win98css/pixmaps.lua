-- Pixel-art glyphs of the win98css theme, drawn by `Renderer:bitmap` (no images): each row
-- is a string and each character picks a color from the palette passed when drawing; "." is transparent.
return {
    -- check mark, 7x7 ("X" = mark color)
    check = {
        "......X",
        ".....XX",
        "X...XXX",
        "XX.XXX.",
        "XXXXX..",
        ".XXX...",
        "..X....",
    },

    -- radio 12x12: g = outer shadow, w = outer highlight, k = inner shadow, l = inner highlight,
    -- f = miolo
    radio = {
        "....gggg....",
        "..ggkkkkww..",
        ".gkkffffllw.",
        ".gkfffffflw.",
        "gkfffffffflw",
        "gkfffffffflw",
        "gkfffffffflw",
        "gkfffffffflw",
        ".gkfffffflw.",
        ".wllffffllw.",
        "..wwllllww..",
        "....wwww....",
    },
    -- dot of the checked radio (4x4, drawn at (4, 4) of the radio)
    radioDot = {
        ".XX.",
        "XXXX",
        "XXXX",
        ".XX.",
    },

    -- title bar buttons ("X" = glyph color)
    close = {
        "XX....XX",
        "XXX..XXX",
        ".XXXXXX.",
        "..XXXX..",
        ".XXXXXX.",
        "XXX..XXX",
        "XX....XX",
    },
    minimize = { "XXXXXX", "XXXXXX" },
    maximize = {
        "XXXXXXXXX",
        "XXXXXXXXX",
        "X.......X",
        "X.......X",
        "X.......X",
        "X.......X",
        "X.......X",
        "X.......X",
        "XXXXXXXXX",
    },
    restore = {
        "..XXXXXX",
        "..XXXXXX",
        "..X....X",
        "XXXXXX.X",
        "XXXXXX.X",
        "X....XXX",
        "X....X..",
        "X....X..",
        "XXXXXX..",
    },

    -- arrows (triangles) of the scroll buttons, dropdown and spin
    arrowUp = { "...X...", "..XXX..", ".XXXXX.", "XXXXXXX" },
    arrowDown = { "XXXXXXX", ".XXXXX.", "..XXX..", "...X..." },
    arrowLeft = { "...X", "..XX", ".XXX", "XXXX", ".XXX", "..XX", "...X" },
    arrowRight = { "X...", "XX..", "XXX.", "XXXX", "XXX.", "XX..", "X..." },
    spinUp = { "..X..", ".XXX.", "XXXXX" },
    spinDown = { "XXXXX", ".XXX.", "..X.." },
}
