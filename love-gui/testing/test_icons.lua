---@diagnostic disable
-- Icons: resolution by name, cached atlas/quads, Renderer:icon, Button and Menu with an icon.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}
local Icons = GUI.Icons

-- Context with a fake love.graphics that also creates textures and quads (g.images counts the textures).
local function newCtx()
    local ctx, g = H.newCtx()
    function g.newImage(path)
        g.images = (g.images or 0) + 1
        return { path = path, setFilter = function() end }
    end
    function g.newQuad(x, y, w, h) return { x, y, w, h } end
    return ctx, g
end

-- Draw calls that use a quad (the icon ones): { img, quad, x, y, rot, sx, sy }.
local function iconDraws(g)
    local out = {}
    for _, c in ipairs(g.calls) do
        if c[1] == "draw" and type(c[3]) == "table" then out[#out + 1] = c end
    end
    return out
end

T["icons: resolve nome simples, com conjunto e inexistente"] = function()
    A.truthy(Icons.has("accept_button"))
    A.truthy(Icons.has("fatcow:accept_button"))
    A.truthy(Icons.has("food:Apple"))
    A.falsy(Icons.has("food:accept_button"))
    A.falsy(Icons.has("nao_existe"))
    A.falsy(Icons.has(nil))
    A.eq(Icons.size("accept_button"), 16)
    A.eq(Icons.size("nao_existe"), 0)
end

T["icons: o atlas gerado tem 16 px por ícone dentro da textura"] = function()
    for _, name in ipairs({ "fatcow", "food" }) do
        local set = Icons.getSet(name)
        A.eq(set.size, 16)
        for key, pos in pairs(set.icons) do
            A.truthy(pos[1] + set.size <= set.width and pos[2] + set.size <= set.height, name .. ":" .. key)
        end
    end
end

T["icons: register adiciona um conjunto"] = function()
    Icons.register("meu", { index = { size = 8, width = 16, height = 8, icons = { a = { 8, 0 } } },
        image = "meu.png" })
    A.truthy(Icons.has("meu:a"))
    A.truthy(Icons.has("a"))
    A.eq(Icons.size("a"), 8)
end

T["renderer: icon desenha com quad, cacheia textura e quad"] = function()
    local _, g = newCtx()
    local Renderer = require("love-gui.render.renderer")
    local r = Renderer.new({ graphics = g })
    A.truthy(r:icon("accept_button", 10, 20))
    A.truthy(r:icon("accept_button", 30, 20, 32))
    A.truthy(r:icon("folder", 0, 0))
    A.falsy(r:icon("nao_existe", 0, 0))
    A.eq(g.images, 1) -- one texture for the whole set
    local d = iconDraws(g)
    A.eq(#d, 3)
    A.eq(d[1][4], 10); A.eq(d[1][5], 20); A.eq(d[1][7], 1)
    A.eq(d[2][7], 2) -- 32 px = scale 2 over the 16 icon
    A.eq(d[1][3], d[2][3]) -- same quad reused
    A.eq(d[1][3][1], 64); A.eq(d[1][3][2], 0)
end

T["button: ícone alarga o botão e é desenhado ao lado do texto"] = function()
    local ctx, g = newCtx()
    local plain = ctx:add(GUI.Button.new({ text = "Abrir" }))
    local b = ctx:add(GUI.Button.new({ text = "Abrir", icon = "folder" }))
    ctx:update(0)
    local pw, ph = plain:measureSelf()
    local w, h = b:measureSelf()
    A.eq(w, pw + 16 + 4)
    A.truthy(h >= ph)
    b:setPosition(0, 0); b:setSize(w, 30)
    plain:setPosition(0, 100)
    g.calls = {}
    ctx:draw()
    local d = iconDraws(g)
    A.eq(#d, 1)
    A.truthy(d[1][4] < w / 2, "ícone à esquerda do texto")
    b:_set("iconPosition", "right")
    g.calls = {}
    ctx:draw()
    A.truthy(iconDraws(g)[1][4] > w / 2, "ícone à direita do texto")
end

T["button: só ícone, sem texto; ícone inválido é ignorado"] = function()
    local ctx, g = newCtx()
    local b = ctx:add(GUI.Button.new({ icon = "folder", w = 40, h = 30 }))
    local bad = ctx:add(GUI.Button.new({ text = "x", icon = "nao_existe", y = 50 }))
    ctx:update(0)
    A.eq(b:measureSelf(), 16 + 12)
    local w = bad:measureSelf()
    A.eq(w, 10 + 12) -- as without an icon
    g.calls = {}
    ctx:draw()
    local d = iconDraws(g)
    A.eq(#d, 1)
    A.eq(d[1][4], 12) -- (40 - 16) / 2 centralizado
end

T["button: setIcon troca em tempo de execução"] = function()
    local ctx = newCtx()
    local b = ctx:add(GUI.Button.new({ text = "a" }))
    ctx:update(0)
    local w0 = b:measureSelf()
    b:setIcon("folder")
    A.truthy(b:measureSelf() > w0)
    b:setIcon(nil)
    A.eq(b:measureSelf(), w0)
end

T["menu: itens com ícone alargam a coluna e desenham o ícone"] = function()
    local ctx, g = newCtx()
    local plain = GUI.Menu.new({ items = { { text = "Abrir" } } })
    local m = GUI.Menu.new({ items = { { text = "Abrir", icon = "folder" }, { text = "Sair" } } })
    plain:popup(ctx, 0, 0); m:popup(ctx, 100, 0)
    ctx:update(0)
    A.truthy(m.w > plain.w)
    g.calls = {}
    ctx:draw()
    A.eq(#iconDraws(g), 1)
    m:close()
    plain:close()
end

-- With the real love.graphics: the atlas loads and the quad's crop matches the icon's PNG.
T["renderer: icon real desenha o pixel certo do atlas"] = function()
    local lg = love.graphics
    local Renderer = require("love-gui.render.renderer")
    local canvas = lg.newCanvas(40, 40)
    local r = Renderer.new()
    local set, pos = Icons.resolve("accept_button")
    local atlas = love.image.newImageData(set.image)
    lg.setCanvas(canvas)
    lg.clear(0, 0, 0, 0)
    lg.setColor(1, 1, 1, 1)
    r:icon("accept_button", 8, 8)
    lg.setCanvas()
    local out = lg.readbackTexture(canvas)
    local seen = 0
    for py = 0, 15 do
        for px = 0, 15 do
            local ar, ag, ab, aa = atlas:getPixel(pos[1] + px, pos[2] + py)
            local cr, cg, cb, ca = out:getPixel(8 + px, 8 + py)
            if aa > 0.9 then
                seen = seen + 1
                A.truthy(math.abs(ar - cr) < 0.02 and math.abs(ag - cg) < 0.02 and math.abs(ab - cb) < 0.02,
                    ("pixel %d,%d"):format(px, py))
            end
        end
    end
    A.truthy(seen > 20, "ícone opaco desenhado")
end

-- Draws the tree and returns the drawn icons: { x, y } per call.
local function drawn(ctx, g)
    g.calls = {}
    ctx:update(0)
    ctx:draw()
    return iconDraws(g)
end

T["label: ícone antes do texto alarga a medida; ignorado com wrap"] = function()
    local ctx, g = newCtx()
    local l = ctx:add(GUI.Label.new({ text = "abc", icon = "folder", w = 100, h = 20 }))
    ctx:update(0)
    local w = l:measureSelf()
    A.eq(w, 30 + 16 + 4)
    A.eq(#drawn(ctx, g), 1)
    l:_set("wrap", true)
    A.eq(#drawn(ctx, g), 0)
end

T["list: item.icon e getIcon"] = function()
    local ctx, g = newCtx()
    local l = ctx:add(GUI.List.new({ w = 150, h = 100,
        items = { { text = "a", icon = "folder" }, "b", { text = "c", icon = "nao_existe" } } }))
    A.eq(#drawn(ctx, g), 1)
    l.getIcon = function(item) return "folder" end
    A.eq(#drawn(ctx, g), 3) -- getIcon takes priority and applies to all rows
end

T["tree: ícone do nó fica depois da seta"] = function()
    local ctx, g = newCtx()
    ctx:add(GUI.Tree.new({ w = 200, h = 100, nodes = {
        { text = "pasta", icon = "folder", expanded = true, children = { { text = "arq", icon = "accept_button" } } } } }))
    local d = drawn(ctx, g)
    A.eq(#d, 2)
    A.truthy(d[2][4] > d[1][4], "filho mais à direita (indentado)")
end

T["table: ícone por célula e no cabeçalho"] = function()
    local ctx, g = newCtx()
    ctx:add(GUI.Table.new({ w = 300, h = 100,
        columns = { { key = "name", title = "Nome", width = 150, headerIcon = "folder",
            icon = function(row) return row.icon end }, { key = "n", title = "N" } },
        rows = { { name = "a", n = 1, icon = "accept_button" }, { name = "b", n = 2 } } }))
    A.eq(#drawn(ctx, g), 2) -- header + 1 cell
end

T["tabs: ícone alarga a aba e é desenhado"] = function()
    local ctx, g = newCtx()
    local tabs = ctx:add(GUI.Tabs.new({ w = 300, h = 100 }))
    tabs:addTab("Um")
    tabs:addTab("Dois", nil, nil, "folder")
    ctx:update(0)
    local rects = tabs:_tabRects()
    local w1, w2 = rects[1].w, rects[2].w
    A.eq(#drawn(ctx, g), 1)
    tabs:setTabIcon(1, "folder")
    local r2 = tabs:_tabRects()
    A.eq(r2[1].w, w1 + 20)
    A.eq(r2[2].w, w2)
    A.eq(#drawn(ctx, g), 2)
end

T["window: ícone na barra de título"] = function()
    local ctx, g = newCtx()
    ctx:createWindow({ title = "Doc", icon = "folder", x = 10, y = 10, w = 200, h = 100 })
    A.eq(#drawn(ctx, g), 1)
end

T["checkbox, radio e toggle: ícone entre o indicador e o texto"] = function()
    for _, cls in ipairs({ GUI.Checkbox, GUI.Radio, GUI.Toggle }) do
        local ctx, g = newCtx()
        local plain = ctx:add(cls.new({ text = "abc" }))
        local el = ctx:add(cls.new({ text = "abc", icon = "folder", y = 40 }))
        ctx:update(0)
        local pw = plain:measureSelf()
        A.eq(el:measureSelf(), pw + 6 + 16)
        A.eq(#drawn(ctx, g), 1)
        el:setIcon(nil)
        A.eq(el:measureSelf(), pw)
        A.eq(#drawn(ctx, g), 0)
    end
end

T["dropdown: ícone da opção no campo, na medida e no menu"] = function()
    local ctx, g = newCtx()
    local plain = ctx:add(GUI.Dropdown.new({ options = { "Um", "Dois" } }))
    local d = ctx:add(GUI.Dropdown.new({ y = 40, selected = 1,
        options = { { text = "Um", icon = "folder" }, "Dois" } }))
    ctx:update(0)
    A.eq(d:measureSelf(), plain:measureSelf() + 0) -- "Dois" (40) is already larger than "Um" + icon (20 + 16 + 4 = 40)
    A.eq(#drawn(ctx, g), 1)
    d:open()
    ctx:update(0)
    A.eq(#drawn(ctx, g), 2) -- field + menu item
    d:close()
end

T["combobox: ícone da opção no menu"] = function()
    local ctx, g = newCtx()
    local cb = ctx:add(GUI.ComboBox.new({ options = { { text = "Um", icon = "folder" }, "Dois" } }))
    ctx:update(0)
    cb:open()
    ctx:update(0)
    A.eq(#drawn(ctx, g), 1)
    cb:close()
end

T["accordion: ícone no cabeçalho da seção"] = function()
    local ctx, g = newCtx()
    local acc = ctx:add(GUI.Accordion.new({ w = 300, h = 200 }))
    acc:addSection("Um", GUI.Container.new({ transparent = true }), { icon = "folder" })
    acc:addSection("Dois", GUI.Container.new({ transparent = true }))
    A.eq(#drawn(ctx, g), 1)
    acc:setIcon(2, "picture")
    A.eq(#drawn(ctx, g), 2)
end

T["iconText: an icon taller than the block is scaled to fit it, smaller or explicit ones are not touched"] = function()
    local ctx, g = newCtx()
    local r = ctx.renderer
    local font = g.newFont()
    r:iconText("flat-icons-large:fire", "Fire", 0, 0, 200, 20, "left", nil, font)      -- 96 px icon in a 20 px row
    local d = iconDraws(g)
    A.eq(#d, 1)
    A.truthy(math.abs(d[1][7] - 18 / 96) < 1e-6, "scaled to the row height minus 2")

    g.calls = {}
    r:iconText("accept_button", "Ok", 0, 0, 200, 20, "left", nil, font)                -- 16 px icon: native size
    A.eq(iconDraws(g)[1][7], 1)

    g.calls = {}
    r:iconText("accept_button", "Ok", 0, 0, 200, 14, "left", nil, font)                -- 16 px icon in a compact 14 px row: still native
    A.eq(iconDraws(g)[1][7], 1)

    g.calls = {}
    r:iconText("accept_button", "Ok", 0, 0, 200, 20, "left", nil, font)
    A.eq(iconDraws(g)[1][7], 1)

    g.calls = {}
    r:iconText("flat-icons-large:fire", "Fire", 0, 0, 200, 20, "left", nil, font, 64) -- explicit size wins
    A.truthy(math.abs(iconDraws(g)[1][7] - 64 / 96) < 1e-6)
end

T["list: a large icon is scaled to the row, and the click area matches what is drawn"] = function()
    local ctx, g = newCtx()
    local list = GUI.List.new({ x = 0, y = 0, w = 300, h = 120, items = {
        { text = "Fire", icon = "flat-icons-large:fire" }, { text = "Folder", icon = "folder" } } })
    ctx:add(list)
    ctx:update(0)
    ctx:draw()
    local rh = list:getRowHeight()
    local _, _, w1, h1 = list:getItemIconBounds(1)
    local _, _, w2 = list:getItemIconBounds(2)
    A.eq(w1, rh - 2); A.eq(h1, rh - 2)
    A.eq(w2, 16, "FatCow icons keep their size")
    local drawn = iconDraws(g)
    A.truthy(math.abs(drawn[1][7] * 96 - w1) < 1e-6, "the drawn size is the bounds size")
end

return T
