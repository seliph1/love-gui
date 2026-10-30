-- Glifos em pixel art do tema win98css, desenhados por `Renderer:bitmap` (sem imagens): cada linha
-- é uma string e cada caractere escolhe uma cor da paleta passada ao desenhar; "." é transparente.
return {
    -- marca de seleção, 7x7 ("X" = cor da marca)
    check = {
        "......X",
        ".....XX",
        "X...XXX",
        "XX.XXX.",
        "XXXXX..",
        ".XXX...",
        "..X....",
    },

    -- rádio 12x12: g = sombra externa, w = brilho externo, k = sombra interna, l = brilho interno,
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
    -- ponto do rádio marcado (4x4, desenhado em (4, 4) do rádio)
    radioDot = {
        ".XX.",
        "XXXX",
        "XXXX",
        ".XX.",
    },

    -- botões da barra de título ("X" = cor do glifo)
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

    -- setas (triângulos) dos botões de rolagem, do dropdown e do spin
    arrowUp = { "...X...", "..XXX..", ".XXXXX.", "XXXXXXX" },
    arrowDown = { "XXXXXXX", ".XXXXX.", "..XXX..", "...X..." },
    arrowLeft = { "...X", "..XX", ".XXX", "XXXX", ".XXX", "..XX", "...X" },
    arrowRight = { "X...", "XX..", "XXX.", "XXXX", "XXX.", "XX..", "X..." },
    spinUp = { "..X..", ".XXX.", "XXXXX" },
    spinDown = { "XXXXX", ".XXX.", "..X.." },
}
