-- Pacote de tema "Flat" (sprites UI_Flat_*). Cada arquivo é um sprite avulso de 32x32 (ou
-- maior) com a arte alinhada à base e transparência em cima; `region` recorta a parte opaca
-- e as margens 9-patch são em pixels dessa região.
--
-- ATENÇÃO: os arquivos Button01a_1..4 são degraus de profundidade (altura 28, 29, 31, 32 px).
-- A atribuição aos estados abaixo é uma suposição; troque os números em BUTTON se estiver errada.
local root = (...):gsub("%.theme$", ""):gsub("%.", "/")
local function spr(name) return root .. "/sprites/UI_Flat_" .. name .. ".png" end

-- Região opaca de um botão: o sprite é alinhado à base, o topo transparente tem `top` px.
local function button(file, top)
    return { image = spr(file), region = { 0, top, 32, 32 - top }, margins = { 4, 4, 4, 6 } }
end
local BUTTON = {
    normal = button("Button01a_3", 1),
    hover = button("Button01a_4", 0),
    pressed = button("Button01a_1", 4),
    disabled = button("Button01a_1", 4),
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
        input = { normal = { image = spr("InputField01a"), margins = { 4, 4, 4, 5 } } },
        panel = { normal = { image = spr("Frame01a"), margins = 6 } },
        window = { normal = { image = spr("Frame01a"), margins = 6 } },
        titlebar = { normal = { image = spr("Frame02a"), margins = 6 } },
    },

    styles = {
        panel = { skin = "panel" },
        button = { skin = "button", padding = 10 },
        input = { skin = "input" },
        window = { skin = "window" },
        titlebar = { skin = "titlebar", bg = false },
    },
}
