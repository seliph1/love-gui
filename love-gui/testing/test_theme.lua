---@diagnostic disable: need-check-nil, missing-parameter, assign-type-mismatch, param-type-mismatch
local GUI = require("love-gui")
local Theme = require("love-gui.render.theme")
local Style = require("love-gui.render.style")
local A = require("love-gui.testing.assertions")

local T = {}
local Element = GUI.Element

local function newGui(theme)
    return GUI.new({ width = 200, height = 200, theme = theme })
end

T["temas embutidos carregam e dark/light herdam os estilos do classic"] = function()
    local classic, dark, light = Theme.find("classic"), Theme.find("dark"), Theme.find("light")
    A.truthy(classic and dark and light)
    A.eq(Theme.find("dark"), dark, "instância é reaproveitada")
    A.eq(dark.styles.button.bg, "@button", "estilo herdado do classic")
    A.eq(dark:get("button", "bg"), dark.colors.button, "token resolvido com as cores do dark")
    A.truthy(dark:get("button", "bg") ~= classic:get("button", "bg"))
    A.eq(classic:metric("radius"), 0)
    A.eq(dark:metric("radius"), 3)
    A.eq(dark:metric("padding"), 6, "métrica não sobrescrita vem do classic")
    A.falsy(Theme.find("inexistente"))
    A.falsy(Theme.find("../main"), "nomes com caminho não saem da pasta de temas")
    A.truthy(Theme.find("win98css"), "pacote descoberto em themes/win98css/theme.lua, sem lista")
end

T["Theme.list: descobre os embutidos na pasta, ordenados, e inclui os registrados"] = function()
    Theme.register("tema_de_teste_list", { colors = {} })
    local names, idx = Theme.list(), {}
    for i, n in ipairs(names) do idx[n] = i end
    for _, n in ipairs({ "classic", "dark", "light", "win98", "win98css", "flat", "cs2d", "tema_de_teste_list" }) do
        A.truthy(idx[n], n)
    end
    A.falsy(idx["theme"], "o manifesto de um pacote não é um tema")
    for i = 2, #names do A.truthy(names[i - 1] < names[i], "ordem alfabética") end
    for _, n in ipairs(names) do A.truthy(Theme.find(n), n .. " carrega") end
end

T["extends: funde em profundidade sem alterar o pai"] = function()
    local parent = { name = "p", colors = { a = { 1, 0, 0 }, b = { 0, 1, 0 } },
        styles = { button = { bg = "@a", hover = { bg = "@b" }, borderWidth = 2 } } }
    local child = Theme.new({ extends = parent, colors = { a = { 0, 0, 1 } },
        styles = { button = { hover = { fg = "@a" } } } })
    A.eq(child:get("button", "bg")[3], 1, "cor sobrescrita")
    A.eq(child:get("button", "borderWidth"), 2, "valor do pai mantido")
    A.eq(child:get("button", "bg", { "hover" })[2], 1, "variante do pai mantida")
    A.eq(child:get("button", "fg", { "hover" })[3], 1, "variante nova do filho")
    A.eq(parent.colors.a[1], 1, "definição do pai intacta")
    A.eq(child.name, "custom")
end

T["extends cíclico ou desconhecido lança erro"] = function()
    A.errors(function() Theme.new({ extends = "nao-existe" }) end, "desconhecido")
    local a = { name = "a" }
    a.extends = a
    A.errors(function() Theme.new(a) end, "cíclica")
end

T["estilo: cadeia extends -> default e variantes de estado"] = function()
    local th = Theme.new({
        colors = { c = { 1, 1, 1 } },
        styles = {
            default = { fg = "@c", pad = 1, hover = { pad = 9 } },
            base = { pad = 2 },
            button = { extends = "base", bg = 5, hover = { bg = 6 } },
        },
    })
    A.eq(th:get("button", "bg"), 5)
    A.eq(th:get("button", "bg", { "hover" }), 6, "variante vence o base")
    A.eq(th:get("button", "pad"), 2, "herdado de base")
    A.eq(th:get("button", "pad", { "hover" }), 2, "o estilo mais específico vence a variante do geral")
    A.eq(th:get("button", "fg")[1], 1, "default ao fim da cadeia")
    A.eq(th:get("desconhecido", "pad", { "hover" }), 9, "nome sem estilo cai em default")
    A.eq(th:get(nil, "pad"), 1)
    A.eq(th:get("button", "nada"), nil)
end

T["token inexistente lança erro e false é valor válido"] = function()
    local th = Theme.new({ styles = { default = { bg = "@falta" }, label = { bg = false } } })
    A.errors(function() th:get("x", "bg") end, "token")
    A.eq(th:get("label", "bg"), false)
end

T["precedência: instância > tema, com estados"] = function()
    local gui = newGui(Theme.new({
        colors = { red = "R", blue = "B" },
        styles = {
            default = { fg = "@red" },
            button = { bg = "@red", hover = { bg = "@blue" }, disabled = { bg = "@blue" } },
        },
    }))
    local el = Element:create({ w = 50, h = 20, styleName = "button" })
    gui:add(el)
    A.eq(el:getStyle("bg"), "R", "valor do tema")
    A.eq(el:getStyle("fg"), "R", "default do tema")
    A.eq(el:getStyle("nada", "fb"), "fb", "fallback")

    gui.input.hovered = el
    A.eq(el:getStyle("bg"), "B", "variante de estado do tema")
    el.style = { bg = "mine" }
    A.eq(el:getStyle("bg"), "mine", "valor explícito vence a variante de estado do tema")
    el.style = { hover = { bg = "@red" } }
    A.eq(el:getStyle("bg"), "R", "variante de estado da instância (com token) vence tudo")
    gui.input.hovered = nil
    A.eq(el:getStyle("bg"), "R", "sem hover, volta ao tema")
end

T["estados ativos e prioridade"] = function()
    local gui = newGui("classic")
    local el = Element:create({ w = 10, h = 10, focusable = true })
    gui:add(el)
    A.eq(table.concat(Style.states(el), ","), "")
    el.pressed, el.checked = true, true
    el:focus()
    gui.input.hovered = el
    A.eq(table.concat(Style.states(el), ","), "pressed,checked,focused,hover")
    el.enabled = false
    A.eq(table.concat(Style.states(el), ","), "disabled,pressed,checked,focused,hover", "desativado vem primeiro")
end

T["elemento fora de uma árvore usa só o estilo da instância"] = function()
    local el = Element:create({ style = { bg = "x" } })
    A.eq(el:getStyle("bg"), "x")
    A.eq(el:getStyle("fg", "fb"), "fb")
end

T["troca de tema: mesma interface, novos valores, hooks e relayout"] = function()
    local gui = newGui("dark")
    A.eq(gui.theme.name, "dark")
    local el = Element:create({ w = 10, h = 10, styleName = "button" })
    local child = Element:create({ w = 5, h = 5 })
    el:add(child)
    gui:add(el)
    gui:layout()
    A.falsy(gui.needsLayout)

    local seen = {}
    function child:onThemeChanged(theme) seen[#seen + 1] = theme.name end

    local before = el:getStyle("bg")
    A.eq(gui:setTheme("light").name, "light")
    local after = el:getStyle("bg")
    A.truthy(before ~= after, "cor do botão mudou")
    A.eq(after, Theme.find("light").colors.button)
    A.eq(seen[1], "light", "hook de elemento chamado")
    A.truthy(gui.needsLayout and el._layoutDirty and child._layoutDirty, "relayout de toda a árvore")

    gui:setTheme({ name = "inline", styles = { button = { bg = "inline" } } })
    A.eq(el:getStyle("bg"), "inline")
    A.errors(function() gui:setTheme("nao-existe") end, "desconhecido")
end

T["registerTheme e tema padrão"] = function()
    GUI.registerTheme("meu", { extends = "dark", colors = { text = { 1, 0, 0 } } })
    local gui = newGui("meu")
    A.eq(gui.theme:get("label", "fg")[2], 0)
    A.eq(gui.theme:get("button", "bg"), Theme.find("dark").colors.button, "herda do dark")
    A.eq(GUI.new({ width = 1, height = 1 }).theme.name, "dark", "padrão é o tema escuro")
end

T["Style.font usa fontSize/fontPath do estilo e o cache do renderer"] = function()
    local gui = newGui(Theme.new({ styles = { default = { fontSize = 20 } } }))
    local el = Element:create({})
    gui:add(el)
    local asked
    local r = { getFont = function(_, size, path) asked = { size, path }; return "font" end }
    A.eq(Style.font(el, r), "font")
    A.eq(asked[1], 20)
    A.eq(asked[2], nil)
end

-- Skins (temas com sprites) --------------------------------------------------------

local function fakeImage() return { getWidth = function() return 20 end, getHeight = function() return 20 end } end

-- Troca o carregador de imagens por um que registra os caminhos; devolve (lista, restaurar).
local function stubLoader()
    local loaded, orig = {}, Theme.loadImage
    Theme.loadImage = function(path) loaded[#loaded + 1] = path; return fakeImage() end
    return loaded, function() Theme.loadImage = orig end
end

local skinTheme = function()
    return Theme.new({
        skins = { button = {
            normal = { image = "n.png", margins = 2 },
            hover = { image = "h.png", margins = 2 },
        } },
        styles = { button = { skin = "button" } },
    }) end

T["skin: escolhe a imagem pelo estado, cai em normal e usa cache"] = function()
    local loaded, restore = stubLoader()
    local ok, err = pcall(function()
        local th = skinTheme()
        local n = th:getSkin("button", {})
        A.eq(loaded[1], "n.png")
        A.eq(th:getSkin("button", { "hover" }) ~= n, true)
        A.eq(th:getSkin("button", { "pressed", "focused" }), n, "sem skin do estado: normal")
        A.eq(th:getSkin("button", { "pressed", "hover" }) ~= n, true, "usa o primeiro estado que tem skin")
        A.eq(th:getSkin("button", {}), n, "cache")
        A.eq(#loaded, 2, "cada imagem carregada uma vez")
        A.eq(th:getSkin("nada", {}), nil)
        th:clearSkinCache()
        th:getSkin("button", {})
        A.eq(#loaded, 3, "cache limpo")
    end)
    restore()
    if not ok then error(err, 0) end
end

T["skin: desativado + marcado usa disabledChecked, senão a prioridade normal"] = function()
    local _, restore = stubLoader()
    local ok, err = pcall(function()
        local th = Theme.new({ skins = { box = {
            normal = { image = "n.png", margins = 0 },
            checked = { image = "c.png", margins = 0 },
            disabled = { image = "d.png", margins = 0 },
            disabledChecked = { image = "dc.png", margins = 0 },
        } } })
        local dc = th:getSkin("box", { "disabled", "checked" })
        A.truthy(dc ~= th:getSkin("box", { "disabled" }), "combinação tem skin própria")
        A.truthy(dc ~= th:getSkin("box", { "checked" }))
        A.eq(th:getSkin("box", { "disabled" }), th:getSkin("box", { "disabled", "hover" }))
        th.skins.box.disabledChecked = nil
        th:clearSkinCache()
        A.eq(th:getSkin("box", { "disabled", "checked" }), th:getSkin("box", { "disabled" }),
            "sem a combinação, disabled vence checked")
    end)
    restore()
    if not ok then error(err, 0) end
end

T["Style.drawSkin e drawIcon: esticada ou no tamanho original centralizada; false sem skin"] = function()
    local _, restore = stubLoader()
    local ok, err = pcall(function()
        local calls = {}
        local r = { ninePatch = function(_, np, x, y, w, h) calls[#calls + 1] = { x, y, w, h } end }
        local gui = newGui(Theme.new({
            skins = { ico = { normal = { image = "i.png", margins = 0 } } }, -- imagem falsa 20x20
            styles = { part = { iconSkin = "ico" }, bare = {} },
        }))
        local el = Element:create({ w = 40, h = 30, styleName = "part" })
        gui:add(el)
        A.eq(Style.drawSkin(el, r, "iconSkin", 1, 2, 40, 30), true)
        A.eq(calls[1][3], 40); A.eq(calls[1][4], 30)
        A.eq(Style.drawIcon(el, r, "iconSkin", 10, 10, 40, 30), true)
        A.eq(calls[2][1], 20); A.eq(calls[2][2], 15); A.eq(calls[2][3], 20); A.eq(calls[2][4], 20)
        local bare = Element:create({ w = 40, h = 30, styleName = "bare" })
        gui:add(bare)
        A.eq(Style.drawSkin(bare, r, "iconSkin", 0, 0, 5, 5), false)
        A.eq(Style.drawIcon(bare, r, "iconSkin", 0, 0, 5, 5), false)
        A.eq(#calls, 2, "sem skin nada é desenhado")
    end)
    restore()
    if not ok then error(err, 0) end
end

T["Style.drawBackground: skin se houver, senão bg e borda"] = function()
    local _, restore = stubLoader()
    local ok, err = pcall(function()
        local calls = {}
        local r = {
            ninePatch = function(_, np, x, y, w, h) calls[#calls + 1] = { "skin", x, y, w, h } end,
            rect = function(_, x, y, w, h, c, radius) calls[#calls + 1] = { "rect", c, radius } end,
            border = function(_, x, y, w, h, c, bw) calls[#calls + 1] = { "border", c, bw } end,
        }
        local gui = newGui(Theme.new({
            colors = { c = "C" },
            skins = { b = { normal = { image = "n.png", margins = 2 } } },
            styles = { skinned = { skin = "b" }, flat = { bg = "@c", borderWidth = 2, borderColor = "BC", radius = 3 },
                       none = { bg = false } },
        }))
        local function draw(styleName)
            calls = {}
            local el = Element:create({ w = 30, h = 10, styleName = styleName })
            gui:add(el)
            Style.drawBackground(el, r, 5, 6)
            return calls
        end
        local c = draw("skinned")
        A.eq(#c, 1); A.eq(c[1][1], "skin"); A.eq(c[1][4], 30)
        c = draw("flat")
        A.eq(c[1][1], "rect"); A.eq(c[1][2], "C"); A.eq(c[1][3], 3)
        A.eq(c[2][1], "border"); A.eq(c[2][3], 2)
        A.eq(#draw("none"), 0, "bg=false e sem borda: nada")
    end)
    restore()
    if not ok then error(err, 0) end
end

T["Toggle: com skin desenha trilho+botão como imagem do estado; sem skin, retângulos"] = function()
    local _, restore = stubLoader()
    local ok, err = pcall(function()
        local Toggle = require("love-gui.widgets.toggle")
        local calls = {}
        local r = {
            ninePatch = function(_, np, x, y, w, h) calls[#calls + 1] = { "skin", np, w, h } end,
            rect = function() calls[#calls + 1] = { "rect" } end,
            border = function() end,
        }
        local gui = newGui(Theme.new({
            skins = { tg = { normal = { image = "n.png", margins = 0 }, checked = { image = "c.png", margins = 0 } } },
            styles = { toggle = { skin = "tg", indicatorSize = 18 } },
        }))
        local t = Toggle.new({ text = "x" })
        gui:add(t)
        t:drawIndicator(r, 0, 0, 18)
        A.eq(#calls, 1); A.eq(calls[1][1], "skin"); A.eq(calls[1][3], t:indicatorWidth(), "largura segue a proporção da imagem (20x20 falsa)"); A.eq(calls[1][3], 18); A.eq(calls[1][4], 18)
        local off = calls[1][2]
        t:setChecked(true)
        calls = {}
        t:drawIndicator(r, 0, 0, 18)
        A.truthy(calls[1][2] ~= off, "estado checked usa outra imagem")
        local plain = newGui(Theme.new({ styles = { toggle = {} } }))
        local t2 = Toggle.new({ text = "y" })
        plain:add(t2)
        calls = {}
        t2:drawIndicator(r, 0, 0, 18)
        A.eq(calls[1][1], "rect")
    end)
    restore()
    if not ok then error(err, 0) end
end

T["flat: skins do atlas compartilham uma textura por sheet e cada região é válida"] = function()
    local th = Theme.new(require("love-gui.themes.flat.theme"))
    local loads, orig = 0, Theme.loadImage
    Theme.loadImage = function(path) loads = loads + 1; return orig(path) end
    local ok, err = pcall(function()
        for name in pairs(th.skins) do A.truthy(th:getSkin(name), name) end
        A.truthy(loads <= 2, "no máximo 2 texturas (estática e animada), carregou " .. loads)
    end)
    Theme.loadImage = orig
    if not ok then error(err, 0) end
end

T["pacotes win98 e flat: carregam, caminhos corretos e todas as skins válidas"] = function()
    for _, name in ipairs({ "win98", "flat" }) do
        local th = Theme.find(name)
        A.truthy(th, name)
        A.eq(th.styles.button.skin, "button", name .. ": estilo herda e define a skin")
        A.truthy(th.styles.label, name .. ": herdou os estilos do classic")
        local count = 0
        for skinName, skin in pairs(th.skins) do
            for state, spec in pairs(skin) do
                local compound = state == "disabledChecked" -- desativado + marcado
                A.truthy(Theme.isState[state] or state == "normal" or compound,
                    name .. "." .. skinName .. ": estado inválido " .. state)
                A.truthy(spec.image:find("^love%-gui/themes/" .. name .. "/"), "caminho do pacote: " .. spec.image)
                A.truthy(love.filesystem.getInfo(spec.image), "arquivo existe: " .. spec.image)
                -- NinePatch valida margens e região contra a imagem real
                local states = compound and { "disabled", "checked" } or { state ~= "normal" and state or nil }
                local np = th:getSkin(skinName, states)
                A.truthy(np, name .. "." .. skinName .. "." .. state)
                count = count + 1
            end
        end
        A.truthy(count > 5, name .. ": skins suficientes")
        if th.styles.default.fontPath then
            A.truthy(love.filesystem.getInfo(th.styles.default.fontPath), "fonte existe")
        end
    end
end

T["cs2d: pacote carrega, skins com máscara e arquivos existem"] = function()
    local th = Theme.find("cs2d")
    A.truthy(th, "cs2d")
    A.truthy(th.styles.label, "herdou os estilos do classic")
    A.truthy(th:metric("radius") == 0 and th.styles.window.radius > 0, "janela arredondada")
    A.truthy(th:color("window")[4] < 1, "janela translúcida")
    local masks, orig = {}, Theme.loadImage
    Theme.loadImage = function(path, mask) masks[#masks + 1] = mask and path or false; return orig(path, mask) end
    local ok, err = pcall(function()
        for skinName, skin in pairs(th.skins) do
            for state, spec in pairs(skin) do
                A.truthy(spec.image:find("^love%-gui/themes/cs2d/"), "caminho do pacote: " .. spec.image)
                A.truthy(love.filesystem.getInfo(spec.image), "arquivo existe: " .. spec.image)
                A.truthy(spec.mask, skinName .. ": BMPs em cinza sobre preto usam máscara")
                A.truthy(th:getSkin(skinName, { state ~= "normal" and state or nil }), skinName)
            end
        end
        A.truthy(#masks > 0, "o carregador recebeu mask")
    end)
    Theme.loadImage = orig
    if not ok then error(err, 0) end
end

T["cs2d: brilho do botão sobe e desce gradualmente com o mouse"] = function()
    local gui = newGui("cs2d")
    local b = gui:add(GUI.Button.new({ text = "ok", x = 10, y = 10, w = 60, h = 20 }))
    gui:update(0)
    A.eq(b.glow, nil, "sem hover não há brilho")
    gui:mousemoved(20, 20, 0, 0)
    gui:update(0.05)
    A.truthy(b.glow > 0 and b.glow < 1, "sobe aos poucos, glow=" .. tostring(b.glow))
    local partial = b.glow
    gui:update(0.05)
    A.truthy(b.glow > partial, "continua subindo")
    gui:update(5)
    A.eq(b.glow, 1, "satura em 1")
    gui:mousemoved(150, 150, 0, 0)
    gui:update(0.05)
    A.truthy(b.glow > 0 and b.glow < 1, "desce aos poucos")
    gui:update(5)
    A.eq(b.glow, 0)
    -- desativado não acende; tema sem `glowSkin` (classic) nunca anima
    b:setEnabled(false)
    gui:mousemoved(20, 20, 0, 0)
    gui:update(1)
    A.eq(b.glow, 0, "desativado não acende")
    local plain = newGui("classic")
    local pb = plain:add(GUI.Button.new({ text = "ok", x = 10, y = 10, w = 60, h = 20 }))
    plain:mousemoved(20, 20, 0, 0)
    plain:update(1)
    A.eq(pb.glow, nil, "classic não tem brilho")
    -- o desenho do brilho não falha com a imagem real
    gui:mousemoved(150, 150, 0, 0)
    b:setEnabled(true)
    gui:mousemoved(20, 20, 0, 0)
    gui:update(1)
    gui:draw()
end

return T
