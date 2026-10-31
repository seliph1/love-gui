-- Pacote de tema "Sprout Lands" (Cup Nooble, UI pack gratuito): painéis e botões em tons de
-- areia com borda marrom, campos claros e marcadores de pixel art.
--
-- A ARTE NÃO FAZ PARTE DO REPOSITÓRIO: a licença do pack proíbe redistribuir (mesmo modificado)
-- e uso comercial. Esta pasta só versiona `theme.lua`; os PNGs ficam no disco local,
-- ignorados pelo git (ver .gitignore e CREDITS.md). Sem os arquivos, o tema não carrega.
-- Coloque o pack em `themes/sproutlands/` mantendo os nomes originais ("Sprite sheets/", "fonts/").
--
-- `rect(x, y, w, h, margens)` monta uma skin 9-patch a partir de um trecho da sheet principal
-- (`Sprite sheet for Basic Pack.png`); as coordenadas vêm da própria imagem. Nos botões, a
-- coluna 1 é o estado normal (com a sombra de 2 px embaixo), a 2 é mais clara (hover) e a 3 mais
-- escura (pressionado): é uma suposição pela aparência, o pack não documenta os estados.
local root = (...):gsub("%.theme$", ""):gsub("%.", "/") -- ex.: "love-gui/themes/sproutlands"
local SHEET = root .. "/Sprite sheets/Sprite sheet for Basic Pack.png"
local MENU = root .. "/Sprite sheets/Setting menu.png"

local function rect(x, y, w, h, margins)
    return { image = SHEET, region = { x, y, w, h }, margins = margins or 0 }
end

local BTN = { 8, 8, 8, 8 }
local BTN_DEEP = { 8, 8, 8, 10 } -- o sprite normal tem 2 px de sombra embaixo

return {
    name = "sproutlands",
    requires = { SHEET, MENU },
    extends = "classic",

    colors = {
        window = { 0.863, 0.725, 0.541 },        -- #dcb98a
        surface = { 0.91, 0.812, 0.651 },        -- #e8cfa6
        surfaceAlt = { 0.984, 0.984, 0.965 },    -- #fbfbf6 (campos)
        text = { 0.36, 0.24, 0.2 },              -- marrom escuro
        textDim = { 0.5, 0.35, 0.29 },
        textDisabled = { 0.62, 0.5, 0.43 },
        border = { 0.667, 0.475, 0.349 },        -- #aa7959
        borderDim = { 0.565, 0.384, 0.365 },     -- #90625d
        accent = { 0.74, 0.82, 0.4 },            -- verde do pack
        heading = { 0.3, 0.5, 0.2 },             -- verde escuro: o accent é claro demais para texto
        accentText = { 0.36, 0.24, 0.2 },
        focus = { 0.36, 0.24, 0.2 },
        selection = { 0.91, 0.812, 0.651 },
        button = { 0.91, 0.812, 0.651 },
        buttonHover = { 0.953, 0.898, 0.761 },
        buttonPressed = { 0.863, 0.725, 0.541 },
    },

    metrics = { fontSize = 18, padding = 8, spacing = 6, titlebarHeight = 26 },

    skins = {
        button = {
            normal = rect(11, 59, 26, 28, BTN_DEEP),
            hover = rect(59, 59, 26, 26, BTN),
            pressed = rect(107, 59, 26, 26, BTN),
            disabled = rect(107, 11, 26, 26, BTN),
        },
        input = { normal = rect(59, 11, 26, 26, 8) },
        panel = { normal = rect(59, 59, 26, 26, 8) },
        popup = { normal = rect(59, 59, 26, 26, 8) },
        window = { normal = { image = MENU, region = { 139, 12, 106, 122 }, margins = 8 } },
        tab = {
            normal = rect(11, 59, 26, 28, BTN_DEEP),
            hover = rect(59, 59, 26, 26, BTN),
            pressed = rect(107, 59, 26, 26, BTN),
        },

        -- caixa 18x19 vazia; marcada, o `checkMark` é desenhado por cima
        checkbox = { normal = rect(519, 7, 18, 19, 0) },
        checkMark = { normal = rect(242, 67, 12, 11, 0) },
        radio = { normal = rect(311, 5, 18, 20, 0) },
        toggle = {
            normal = rect(434, 103, 28, 18, 0),
            checked = rect(434, 71, 28, 18, 0),
        },
        sliderTrack = { normal = rect(480, 5, 16, 7, 3) },
        sliderThumb = { normal = rect(445, 7, 17, 18, 0) },
        progress = { normal = rect(480, 5, 16, 7, 3) },
        dropdownArrow = { normal = rect(291, 52, 10, 9, 0) },
        close = { normal = rect(243, 82, 10, 12, 0) },
    },

    styles = {
        default = { fontPath = "love-gui/assets/fonts/Jersey10-Regular.ttf" },
        panel = { skin = "panel" },
        -- fonte do pack é larga: com 18 px os rótulos das portas quebram; cabeçalhos coloridos pedem texto claro
        graph = { fontSize = 14, headerFg = { 1, 1, 1 } },
        button = { skin = "button", padding = 10, pressedOffset = 1 },
        input = { skin = "input", padding = 6 },
        textarea = { skin = "input", padding = 6 },
        window = { skin = "window", padding = 6, borderWidth = 6 },
        titlebar = {
            bg = false, fg = "@text", height = "@titlebarHeight", padding = 10,
            checked = { bg = false, fg = "@text" },
        },
        titlebarButton = { closeSkin = "close", bg = false, borderWidth = 0, padding = 0 },
        checkbox = { skin = "checkbox", markSkin = "checkMark", indicatorSize = 18 },
        radio = { skin = "radio", markCircle = true, indicatorSize = 18 },
        toggle = { skin = "toggle", indicatorSize = 18 },
        slider = {
            trackSkin = "sliderTrack", thumbSkin = "sliderThumb",
            trackHeight = 7, fill = "@accent", thumbWidth = 17, thumbHeight = 18,
        },
        progress = { skin = "progress", fill = "@accent", fillInset = 2, indicatorSize = 14 },
        spinbox = { skin = "input" },
        dropdown = { skin = "input", arrowSkin = "dropdownArrow", arrowWidth = 22 },
        combobox = { skin = "input", arrowSkin = "dropdownArrow", arrowWidth = 22 },
        list = { skin = "input", selection = "@selection", selectionText = "@text" },
        menu = { skin = "popup", borderWidth = 4 },
        tabs = { bodySkin = "panel", tabSkin = "tab" },
    },
}
