-- Tema clássico: cinza de desktop, cantos retos. É também a base dos temas dark e light,
-- que só trocam cores/métricas: os estilos abaixo referenciam tokens ("@nome").
return {
    name = "classic",

    colors = {
        window = { 0.75, 0.75, 0.75 },
        surface = { 0.75, 0.75, 0.75 },
        surfaceAlt = { 1, 1, 1 },
        text = { 0, 0, 0 },
        textDisabled = { 0.5, 0.5, 0.5 },
        border = { 0.25, 0.25, 0.25 },
        button = { 0.75, 0.75, 0.75 },
        buttonHover = { 0.82, 0.82, 0.82 },
        buttonPressed = { 0.62, 0.62, 0.62 },
        accent = { 0, 0, 0.5 },
        accentText = { 1, 1, 1 },
        focus = { 0, 0, 0.5 },
    },

    metrics = {
        fontSize = 14,
        padding = 6,
        spacing = 4,
        borderWidth = 1,
        radius = 0,
        titlebarHeight = 22,
    },

    styles = {
        default = {
            bg = "@surface",
            fg = "@text",
            borderColor = "@border",
            borderWidth = 0,
            radius = "@radius",
            padding = "@padding",
            fontSize = "@fontSize",
            disabled = { fg = "@textDisabled" },
        },
        panel = { bg = "@surface", borderWidth = "@borderWidth" },
        label = { bg = false },
        button = {
            bg = "@button",
            borderWidth = "@borderWidth",
            hover = { bg = "@buttonHover" },
            pressed = { bg = "@buttonPressed" },
            focused = { borderColor = "@focus" },
            disabled = { bg = "@button" },
        },
        input = {
            bg = "@surfaceAlt",
            borderWidth = "@borderWidth",
            focused = { borderColor = "@focus" },
        },
        window = { bg = "@window", borderWidth = "@borderWidth" },
        titlebar = { bg = "@accent", fg = "@accentText", height = "@titlebarHeight" },
    },
}
