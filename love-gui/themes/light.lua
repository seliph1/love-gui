-- Light theme: classic's styles, with light colors and slightly rounded corners.
return {
    name = "light",
    extends = "classic",

    colors = {
        window = { 0.96, 0.96, 0.97 },
        surface = { 0.92, 0.93, 0.94 },
        surfaceAlt = { 1, 1, 1 },
        text = { 0.1, 0.11, 0.13 },
        textDisabled = { 0.58, 0.6, 0.63 },
        border = { 0.72, 0.74, 0.78 },
        button = { 0.86, 0.88, 0.91 },
        buttonHover = { 0.8, 0.84, 0.9 },
        buttonPressed = { 0.72, 0.76, 0.84 },
        accent = { 0.2, 0.45, 0.9 },
        accentText = { 1, 1, 1 },
        focus = { 0.2, 0.45, 0.9 },
    },

    metrics = { radius = 3 },

    styles = {
        tooltip = { bg = { 1.0, 0.92, 0.84 }, borderColor = { 0.95, 0.83, 0.71, 1.0 } },
    }
}
