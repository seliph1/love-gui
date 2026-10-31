---@diagnostic disable
-- Fase 11: navegação por Tab, atalhos e indicador de foco.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")
local Keyboard = require("love-gui.accessibility.keyboard")

local T = {}
local newCtx = H.newCtx

-- Executa fn com as teclas modificadoras `down` (conjunto de nomes) simuladas.
local function withKeys(down, fn)
    local old = Keyboard.isDown
---@diagnostic disable-next-line: duplicate-set-field
    Keyboard.isDown = function(...)
        for _, k in ipairs({ ... }) do if down[k] then return true end end
        return false
    end
    local ok, err = pcall(fn)
    Keyboard.isDown = old
    if not ok then error(err, 0) end
end

local function key(ctx, k) return ctx:keypressed(k, k, false) end

local function form(ctx)
    local a = GUI.Button.new({ x = 0, y = 0, w = 50, h = 20, text = "a" })
    local b = GUI.Button.new({ x = 60, y = 0, w = 50, h = 20, text = "b" })
    local off = GUI.Button.new({ x = 120, y = 0, w = 50, h = 20, text = "off", enabled = false })
    local hidden = GUI.Button.new({ x = 180, y = 0, w = 50, h = 20, text = "hid", visible = false })
    local c = GUI.Button.new({ x = 240, y = 0, w = 50, h = 20, text = "c" })
    for _, el in ipairs({ a, b, off, hidden, c }) do ctx:add(el) end
    ctx:update(0)
    return a, b, c, off, hidden
end

T["Tab percorre os focáveis na ordem, ignora desativados/ocultos e dá a volta"] = function()
    local ctx = newCtx()
    local a, b, c = form(ctx)
    A.truthy(key(ctx, "tab"), "Tab tratado")
    A.eq(ctx.focus.focused, a)
    key(ctx, "tab"); A.eq(ctx.focus.focused, b)
    key(ctx, "tab"); A.eq(ctx.focus.focused, c)
    key(ctx, "tab"); A.eq(ctx.focus.focused, a, "volta ao início")
end

T["Shift+Tab percorre ao contrário"] = function()
    local ctx = newCtx()
    local a, b, c = form(ctx)
    withKeys({ lshift = true }, function()
        key(ctx, "tab"); A.eq(ctx.focus.focused, c, "sem foco: começa pelo último")
        key(ctx, "tab"); A.eq(ctx.focus.focused, b)
        key(ctx, "tab"); A.eq(ctx.focus.focused, a)
        key(ctx, "tab"); A.eq(ctx.focus.focused, c, "dá a volta")
    end)
end

T["tabStop = false tira o elemento da ordem de Tab, mas ele segue focável"] = function()
    local ctx = newCtx()
    local a, b, c = form(ctx)
    b.tabStop = false
    a:focus()
    key(ctx, "tab"); A.eq(ctx.focus.focused, c)
    A.truthy(b:focus())
end

T["sem elementos focáveis, Tab não faz nada"] = function()
    local ctx = newCtx()
    A.falsy(key(ctx, "tab"))
    A.eq(ctx.focus.focused, nil)
end

T["Tab com Ctrl não navega"] = function()
    local ctx = newCtx()
    form(ctx)
    withKeys({ lctrl = true }, function() A.falsy(key(ctx, "tab")) end)
    A.eq(ctx.focus.focused, nil)
end

T["quem consome Tab impede a navegação"] = function()
    local ctx = newCtx()
    local a, b = form(ctx)
    a:focus()
    a:on("keydown", function(ev) if ev.key == "tab" then ev:preventDefault() end end)
    key(ctx, "tab")
    A.eq(ctx.focus.focused, a)
    A.truthy(b)
end

T["Tab circula dentro da janela e começa pela janela ativa"] = function()
    local ctx = newCtx()
    local outside = GUI.Button.new({ x = 0, y = 250, w = 50, h = 20, text = "fora" })
    ctx:add(outside)
    local w1 = ctx:createWindow({ title = "1", x = 10, y = 10, w = 150, h = 100 })
    local w2 = ctx:createWindow({ title = "2", x = 200, y = 10, w = 150, h = 100 })
    local b1 = GUI.Button.new({ x = 0, y = 0, w = 40, h = 20, text = "b1" })
    local b2 = GUI.Button.new({ x = 0, y = 0, w = 40, h = 20, text = "b2" })
    local b3 = GUI.Button.new({ x = 50, y = 0, w = 40, h = 20, text = "b3" })
    w1.content:add(b1); w2.content:add(b2); w2.content:add(b3)
    ctx:update(0)

    w2:activate()
    key(ctx, "tab"); A.eq(ctx.focus.focused, b2, "começa pela janela ativa")
    key(ctx, "tab"); A.eq(ctx.focus.focused, b3)
    key(ctx, "tab"); A.eq(ctx.focus.focused, b2, "não sai da janela")

    b1:focus()
    key(ctx, "tab"); A.eq(ctx.focus.focused, b1, "janela com um só elemento")
end

T["foco destruído ou oculto: Tab recomeça da ordem"] = function()
    local ctx = newCtx()
    local a, b = form(ctx)
    b:focus()
    b:destroy()
    ctx:update(0)
    A.eq(ctx.focus.focused, nil)
    key(ctx, "tab"); A.eq(ctx.focus.focused, a)
end

T["Menu aberto consome Tab: o foco não escapa"] = function()
    local ctx = newCtx()
    local a = form(ctx)
    a:focus()
    local menu = GUI.Menu.show(ctx, { "x", "y" }, 10, 10)
    A.eq(ctx.focus.focused, menu)
    A.truthy(key(ctx, "tab"))
    A.eq(ctx.focus.focused, menu, "o foco fica no menu")
end

-- Atalhos -------------------------------------------------------------------

T["parse reconhece modificadores e tecla"] = function()
    local s = Keyboard.parse("Ctrl+Shift+N")
    A.eq(s.key, "n"); A.truthy(s.ctrl); A.truthy(s.shift); A.falsy(s.alt)
    A.eq(Keyboard.parse("f5").key, "f5")
    A.falsy(pcall(Keyboard.parse, "ctrl+"))
    A.falsy(pcall(Keyboard.parse, "a+b"))
end

T["atalho dispara com os modificadores exatos"] = function()
    local ctx = newCtx()
    local n = 0
    ctx.keyboard:bind("ctrl+s", function() n = n + 1 end)
    key(ctx, "s"); A.eq(n, 0, "sem Ctrl")
    withKeys({ lctrl = true }, function()
        A.truthy(key(ctx, "s")); A.eq(n, 1)
        ctx:keypressed("s", "s", true); A.eq(n, 1, "repetição ignorada")
    end)
    withKeys({ lctrl = true, lshift = true }, function() key(ctx, "s"); A.eq(n, 1, "Shift extra") end)
end

T["atalho com repeatable dispara em repetição"] = function()
    local ctx = newCtx()
    local n = 0
    ctx.keyboard:bind("f5", function() n = n + 1 end, { repeatable = true })
    ctx:keypressed("f5", "f5", true)
    A.eq(n, 1)
end

T["unbind remove o atalho"] = function()
    local ctx = newCtx()
    local n = 0
    local id = ctx.keyboard:bind("f1", function() n = n + 1 end)
    key(ctx, "f1"); A.eq(n, 1)
    A.truthy(ctx.keyboard:unbind(id))
    A.falsy(ctx.keyboard:unbind(id))
    key(ctx, "f1"); A.eq(n, 1)
end

T["elemento focado que consome a tecla vence o atalho"] = function()
    local ctx = newCtx()
    local a = form(ctx)
    local n = 0
    ctx.keyboard:bind("return", function() n = n + 1 end)
    a:focus()
    key(ctx, "return") -- Button trata Enter
    A.eq(n, 0)
    ctx.focus:clear()
    key(ctx, "return")
    A.eq(n, 1)
end

T["atalho com scope só vale com o foco dentro do escopo"] = function()
    local ctx = newCtx()
    local a, b = form(ctx)
    local n = 0
    ctx.keyboard:bind("f2", function() n = n + 1 end, { scope = a })
    key(ctx, "f2"); A.eq(n, 0)
    b:focus(); key(ctx, "f2"); A.eq(n, 0)
    a:focus(); key(ctx, "f2"); A.eq(n, 1)
end

T["callback que retorna false deixa a tecla passar"] = function()
    local ctx = newCtx()
    local order = {}
    ctx.keyboard:bind("f3", function() order[#order + 1] = "um"; return false end)
    ctx.keyboard:bind("f3", function() order[#order + 1] = "dois" end)
    A.truthy(key(ctx, "f3"))
    A.eq(table.concat(order, ","), "um,dois")
end

T["bind/unbind dentro de um callback é seguro"] = function()
    local ctx = newCtx()
    local id
    id = ctx.keyboard:bind("f4", function() ctx.keyboard:unbind(id); ctx.keyboard:bind("f6", function() end) end)
    key(ctx, "f4")
    A.eq(#ctx.keyboard.bindings, 1)
end

-- Indicador de foco ---------------------------------------------------------

local function borders(g)
    return H.countCalls(g, "rectangle")
end

T["indicador de foco só aparece após uso do teclado"] = function()
    local ctx, g = newCtx({ theme = "dark" })
    local a = form(ctx)
    H.click(ctx, 10, 10) -- foca `a` por mouse
    A.eq(ctx.focus.focused, a)
    A.falsy(ctx.focus.visible)
    ctx:update(0)
    g.calls = {}; ctx:draw()
    local without = borders(g)

    key(ctx, "tab") -- teclado em uso
    A.truthy(ctx.focus.visible)
    g.calls = {}; ctx:draw()
    A.truthy(borders(g) > without, "contorno extra desenhado")

    ctx.focus.focused.focusRing = false
    g.calls = {}; ctx:draw()
    A.eq(borders(g), without, "focusRing = false desativa")

    ctx:mousepressed(10, 10, 1, false, 1)
    ctx:mousereleased(10, 10, 1, false, 1)
    A.falsy(ctx.focus.visible, "clique esconde o indicador")
end

T["TextInput não desenha o contorno (tem cursor)"] = function()
    local ctx = newCtx()
    local input = GUI.TextInput.new({ x = 0, y = 0, w = 100, h = 24 })
    ctx:add(input)
    A.eq(input.focusRing, false)
end

return T
