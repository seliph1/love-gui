-- Pacote de tema "Flat" (sprites UI_Flat_*). A arte vem de duas spritesheets (atlas): uma
-- textura estática e uma animada (só os botões). `atlas.lua` guarda o retângulo de cada
-- sprite; aqui `sprite(nome, margens)` monta a skin e as margens 9-patch são em pixels do sprite.
-- Todas as skins de uma mesma sheet compartilham a textura (cache de imagens do tema).
--
-- ATENÇÃO: Button01a_1..4 são degraus de profundidade (altura 28, 29, 31, 32 px).
-- A atribuição aos estados abaixo é uma suposição; troque os números em BUTTON se estiver errada.
local module = (...):gsub("%.theme$", "")
local root = module:gsub("%.", "/")
local atlas = require(module .. ".atlas")
local SHEET = root .. "/sprites/Spritesheet_UI_Flat.png"
local SHEET_ANIMATED = root .. "/sprites/Spritesheet_UI_Flat_Animated.png"

local function sprite(name, margins)
    local rect = assert(atlas.static[name], "sprite fora do atlas: " .. name)
    return { image = SHEET, region = rect, margins = margins }
end
local function animated(name, margins)
    local rect = assert(atlas.animated[name], "sprite fora do atlas animado: " .. name)
    return { image = SHEET_ANIMATED, region = rect, margins = margins }
end

local BUTTON_MARGINS = { 4, 4, 4, 6 }
local BUTTON = {
    normal = animated("Button01a_3", BUTTON_MARGINS),
    hover = animated("Button01a_4", BUTTON_MARGINS),
    pressed = animated("Button01a_1", BUTTON_MARGINS),
    disabled = animated("Button01a_1", BUTTON_MARGINS),
}

return {
    name = "flat",
    extends = "classic",

    colors = {
        window = { 0.68, 0.71, 0.76 },
        surface = { 0.68, 0.71, 0.76 },
        text = { 0.1, 0.08, 0.1 },
        textDisabled = { 0.45, 0.47, 0.52 },
        accent = { 0.15, 0.47, 0.9 },
        accentText = { 1, 1, 1 },
    },

    metrics = { padding = 8 },

    skins = {
        button = BUTTON,
        input = { normal = sprite("InputField01a", { 4, 4, 4, 5 }) },
        panel = { normal = sprite("Frame01a", 6) },
        window = { normal = sprite("Frame02a", 6) },
        -- banner; o mesmo sprite com a janela ativa ou não
        titlebar = { normal = sprite("Banner03a", { 8, 5, 8, 5 }) },
        textarea = { normal = sprite("InputField02a", { 4, 4, 4, 5 }) },
        spinDec = { normal = sprite("ButtonMinus01a", 0) },
        spinInc = { normal = sprite("ButtonPlus01a", 0) },
        sliderFill = { normal = sprite("BarFill01e", 0) },
        popup = { normal = sprite("InputField01a", { 4, 4, 4, 5 }) },
        tab = { normal = animated("Button01a_3", BUTTON_MARGINS) },

        -- caixas 10x10 (indicatorSize 20 = escala 2x, pixels inteiros); a marca faz parte da imagem
        -- caixa: botão vazio por baixo e, marcada, o ícone `markSkin` por cima
        checkbox = {
            normal = animated("Button01a_1", BUTTON_MARGINS),
            disabled = animated("Button01a_1", BUTTON_MARGINS),
        },
        checkMark = { normal = sprite("IconCheck01b", 0) },
        -- rádio: botão redondo vazio; o círculo da marca é desenhado pelo widget
        radio = {
            normal = animated("Button02a_1", BUTTON_MARGINS),
            disabled = animated("Button02a_1", BUTTON_MARGINS),
        },
        toggle = { -- 16x9: indicatorSize 18 -> 32x18 (escala 2x, largura pela proporção)
            normal = sprite("ToggleOff03a", 0),
            checked = sprite("ToggleOn03a", 0),
        },
        sliderTrack = { normal = sprite("Bar01a", { 4, 4, 4, 4 }) },
        sliderThumb = { normal = animated("Button01a_3", BUTTON_MARGINS) },
        progress = { normal = sprite("Bar05a", 4) },
        progressFill = { normal = sprite("BarFill01a", 0) },
        dropdownArrow = { normal = sprite("IconDropdown01a", 0) },
        -- o sprite do botão fechar é o botão inteiro (17x16)
        close = { normal = sprite("ButtonCross01a", 0) },
    },

    styles = {
        panel = { skin = "panel" },
        button = { skin = "button", padding = 10 },
        input = { skin = "input" },
        window = { skin = "window", padding = 6, borderWidth = 6 },
        titlebar = { skin = "titlebar", bg = false, fg = "@text", height = 24, padding = 16,
                    floatOffset = 10, floatMinWidth = 96 },
        textarea = { skin = "textarea" },
        spinbox = { skin = "input", spinSplit = true, spinDecSkin = "spinDec", spinIncSkin = "spinInc",
                    spinWidth = 12, spinInset = 4, padding = 20 },
        checkbox = { skin = "checkbox", markSkin = "checkMark", indicatorSize = 20 },
        radio = { skin = "radio", markCircle = true, indicatorSize = 20 },
        toggle = { skin = "toggle", indicatorSize = 18 },
        slider = { trackSkin = "sliderTrack", thumbSkin = "sliderThumb", trackHeight = 8, fillSkin = "sliderFill", fillInset = 2, thumbWidth = 14, thumbHeight = 22 },
        progress = { skin = "progress", fillSkin = "progressFill", fillInset = 4, indicatorSize = 18 },
        dropdown = { skin = "input", arrowSkin = "dropdownArrow", arrowWidth = 22 },
        combobox = { skin = "input", arrowSkin = "dropdownArrow", arrowWidth = 22 },
        list = { skin = "input" },
        menu = { skin = "popup", borderWidth = 4 },
        tabs = { bodySkin = "panel", tabSkin = "tab" },
        titlebarButton = { closeSkin = "close" },
    },
}
