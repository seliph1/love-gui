-- Pacote de tema "Windows 98" (arte de Godot-Window-98-Theme, ver LICENSE desta pasta).
-- Estrutura clássica (herdada de classic) + skins 9-patch. As margens vêm do theme.tres
-- original (margin_* de cada StyleBoxTexture); `region` seria usado se a arte fosse atlas.
local root = (...):gsub("%.theme$", ""):gsub("%.", "/") -- ex.: "love-gui/themes/win98"
local function tex(name) return root .. "/textures/" .. name .. ".png" end

return {
    name = "win98",
    extends = "classic",

    colors = {
        window = { 0.75, 0.75, 0.75 },
        surface = { 0.75, 0.75, 0.75 },
        text = { 0, 0, 0 },
        textDisabled = { 0.5, 0.5, 0.5 },
        accent = { 0, 0, 0.5 },
        accentText = { 1, 1, 1 },
    },

    -- A barra azul da textura `window` ocupa y = 4..21 (18 px) e começa em x = 4: por isso a
    -- barra de título tem 18 px e a borda da janela (deslocamento do conteúdo) 4 px.
    metrics = { fontSize = 11, padding = 6, titlebarHeight = 18 },

    skins = {
        button = {
            normal = { image = tex("button_normal"), margins = 3 },
            hover = { image = tex("button_hover"), margins = 3 },
            pressed = { image = tex("button_hover"), margins = 3 },
            focused = { image = tex("button_focus"), margins = { 3, 3, 4, 4 } },
            disabled = { image = tex("button_normal"), margins = 3 },
        },
        input = { normal = { image = tex("line_edit"), margins = 3 } },
        panel = { normal = { image = tex("panel_container"), margins = 3 } },
        popup = { normal = { image = tex("popup_menu_panel"), margins = 3 } },
        tab = { normal = { image = tex("tab"), margins = 3 } },
        progress = { normal = { image = tex("progress_background"), margins = { 3, 2, 3, 2 } } },
        -- a barra de título azul faz parte da imagem (24 px de topo)
        window = { normal = { image = tex("window"), margins = { 6, 24, 6, 4 } } },
    },

    styles = {
        default = { fontPath = root .. "/font/microsoft_sans_serif.ttf" },
        panel = { skin = "panel", padding = 6 },
        button = { skin = "button", padding = 8, hover = { fg = { 0.22, 0.22, 0.22 } } },
        input = { skin = "input", padding = 6 },
        window = { skin = "window", padding = 6, borderWidth = 4 },
        -- `checked` (janela ativa) vem do classic com bg sólido; aqui a barra é só a da textura
        titlebar = { bg = false, fg = "@accentText", checked = { bg = false } },
    },
}
