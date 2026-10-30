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
            hover = { image = tex("button_normal"), margins = 3 }, -- button_hover é a arte afundada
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

        -- ícones inteiros (margens 0): desenhados no tamanho da imagem (Style.drawIcon) ou esticados
        checkbox = {
            normal = { image = tex("checkbox_unchecked"), margins = 0 },
            checked = { image = tex("checkbox_checked"), margins = 0 },
            disabled = { image = tex("checkbox_unchecked_disabled"), margins = 0 },
            disabledChecked = { image = tex("checkbox_checked_disabled"), margins = 0 },
        },
        radio = {
            normal = { image = tex("radio_unchecked"), margins = 0 },
            checked = { image = tex("radio_checked"), margins = 0 },
        },
        spinbox = { normal = { image = tex("spinbox_updown"), margins = 0 } }, -- 2 botões empilhados
        sliderTrack = { normal = { image = tex("hslider_slider"), margins = { 1, 1, 3, 1 } } },
        sliderThumb = { normal = { image = tex("hslider_grabber"), margins = 0 } },
        progressFill = { normal = { image = tex("progress_fill"), margins = 0 } },
        dropdown = { normal = { image = tex("option_button_normal"), margins = { 3, 3, 2, 1 } } },
        dropdownArrow = { normal = { image = tex("option_button_arrow"), margins = 0 } },
        list = { normal = { image = tex("tree_panel"), margins = 3 } },
        treeArrow = { normal = { image = tex("tree_arrow"), margins = 0 } },
        treeArrowCollapsed = { normal = { image = tex("tree_arrow_collapse"), margins = 0 } },
        -- o sprite do botão fechar é o botão inteiro; pressionado reaproveita o do hover
        close = {
            normal = { image = tex("window_close"), margins = 0 },
            hover = { image = tex("window_close_hover"), margins = 0 },
            pressed = { image = tex("window_close_hover"), margins = 0 },
        },
        -- barras de rolagem: trilho, polegar e botões de seta são imagens (o trilho vertical é 16x2)
        vscrollTrack = { normal = { image = tex("vscroll_slider"), margins = 0 } },
        vscrollThumb = { normal = { image = tex("vscroll_grabber"), margins = 2 } },
        vscrollDec = { normal = { image = tex("vscroll_decrement"), margins = 0 } },
        vscrollInc = { normal = { image = tex("vslider_increment"), margins = 0 } },
        hscrollTrack = { normal = { image = tex("hscroll_slider"), margins = 0 } },
        hscrollThumb = { normal = { image = tex("hscroll_grabber"), margins = 2 } },
        hscrollDec = { normal = { image = tex("hscroll_decrement"), margins = 0 } },
        hscrollInc = { normal = { image = tex("hscroll_increment"), margins = 0 } },
    },

    styles = {
        default = { fontPath = root .. "/font/microsoft_sans_serif.ttf" },
        panel = { skin = "panel", padding = 6 },
        button = { skin = "button", padding = 8, hover = { fg = { 0.22, 0.22, 0.22 } } },
        input = { skin = "input", padding = 6 },
        window = { skin = "window", padding = 6, borderWidth = 4 },
        spinbox = { spinSkin = "spinbox", spinWidth = 16, spinInset = 2 },
        checkbox = { skin = "checkbox", indicatorSize = 13 },
        radio = { skin = "radio", indicatorSize = 12 },
        slider = { trackSkin = "sliderTrack", thumbSkin = "sliderThumb", thumbWidth = 11, thumbHeight = 21 },
        progress = { skin = "progress", fillSkin = "progressFill", fillInset = 2, fillTile = true },
        dropdown = { skin = "dropdown", arrowSkin = "dropdownArrow", arrowWidth = 18 },
        list = { skin = "list", scrollbarSize = 16 },
        tree = { arrowSkin = "treeArrow", arrowCollapsedSkin = "treeArrowCollapsed" },
        titlebarButton = { closeSkin = "close" },
        menu = { skin = "popup", borderWidth = 3 },
        tabs = { bodySkin = "panel", tabSkin = "tab" },
        scrollbar = {
            minThumb = 8,
            parts = {
                vertical = { track = "vscrollTrack", thumb = "vscrollThumb", dec = "vscrollDec", inc = "vscrollInc" },
                horizontal = { track = "hscrollTrack", thumb = "hscrollThumb", dec = "hscrollDec", inc = "hscrollInc" },
            },
        },
        -- `checked` (janela ativa) vem do classic com bg sólido; aqui a barra é só a da textura
        titlebar = { bg = false, fg = "@accentText", checked = { bg = false } },
    },
}
