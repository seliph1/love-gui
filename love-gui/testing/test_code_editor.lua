---@diagnostic disable
local GUI = require("love-gui")
local Renderer = require("love-gui.render.renderer")
local A = require("love-gui.testing.assertions")
local Syntax = require("love-gui.syntax")
local Keyboard = require("love-gui.accessibility.keyboard")

local T = {}
local unpack = table.unpack or unpack

-- fake love.graphics with REAL fonts (the InputField measures with Font:getWidth/getWrap).
local function fakeGfx()
    local g = { calls = {}, color = { 1, 1, 1, 1 }, lineWidth = 1, scissor = nil }
    g.font = love.graphics.getFont()
    function g.getColor() return unpack(g.color) end
    function g.setColor(r, gg, b, a) g.color = { r, gg, b, a } end
    function g.getLineWidth() return g.lineWidth end
    function g.setLineWidth(w) g.lineWidth = w end
    function g.getFont() return g.font end
    function g.setFont(f) g.font = f end
    function g.getScissor() if g.scissor then return unpack(g.scissor) end end
    function g.setScissor(x, y, w, h) g.scissor = x and { x, y, w, h } or nil end
    function g.rectangle(...) g.calls[#g.calls + 1] = { "rectangle", ... } end
    function g.print(text, x, y)
        g.calls[#g.calls + 1] = { "print", text, x, y, color = { unpack(g.color) } }
    end
    function g.printf(...) g.calls[#g.calls + 1] = { "printf", ... } end
    function g.draw(...) g.calls[#g.calls + 1] = { "draw", ... } end
    function g.newFont(...) return love.graphics.newFont(...) end
    return g
end

local function setup(props)
    local g = fakeGfx()
    local ctx = GUI.new({ width = 500, height = 400, theme = "dark", renderer = Renderer.new({ graphics = g }) })
    props = props or {}
    props.x, props.y, props.w, props.h = 10, 10, props.w or 400, props.h or 200
    local el = ctx:add(GUI.CodeEditor.new(props))
    ctx:update(0)
    ctx:mousemoved(120, 20, 0, 0)
    ctx:mousepressed(120, 20, 1, false, 1)
    ctx:mousereleased(120, 20, 1, false, 1)
    return ctx, el, g
end

local function key(ctx, k) ctx:keypressed(k, k, false) end

-- Replaces Keyboard.isDown during `fn` (the tests do not depend on the real keyboard).
local function withKeys(down, fn)
    local orig = Keyboard.isDown
    Keyboard.isDown = function(...)
        for _, k in ipairs({ ... }) do if down[k] then return true end end
        return false
    end
    local ok, err = pcall(fn)
    Keyboard.isDown = orig
    if not ok then error(err, 0) end
end

-- "text:kind" list of a line's tokens; also returns the output state.
local function kinds(lexer, line, state)
    local toks, out = lexer.tokenize(line, state)
    local list = {}
    for i = 1, #toks, 3 do list[#list + 1] = line:sub(toks[i], toks[i + 1]) .. ":" .. toks[i + 2] end
    return list, out
end

local function has(list, item)
    for _, v in ipairs(list) do if v == item then return true end end
    return false
end

T["syntax: aliases e linguagem desconhecida"] = function()
    A.eq(Syntax.get("JS").name, "javascript")
    A.eq(Syntax.get("html").name, "xml")
    A.eq(Syntax.get(".jsonc").name, "json")
    A.eq(Syntax.forFile("a/b/main.lua").name, "lua")
    A.eq(Syntax.get("cobol"), nil)
    A.eq(Syntax.get(nil), nil)
end

T["lua: palavras, strings, números, comentários e funções"] = function()
    local list = kinds(Syntax.get("lua"), [[local x = foo("a\"b", 0x1F) -- fim]])
    A.truthy(has(list, "local:keyword"))
    A.truthy(has(list, "foo:function"))
    A.truthy(has(list, [["a\"b":string]]))
    A.truthy(has(list, "0x1F:number"))
    A.truthy(has(list, "-- fim:comment"))
    local fn = kinds(Syntax.get("lua"), "function Nome.metodo(self) return nil end")
    A.truthy(has(fn, "function:keyword") and has(fn, "nil:constant") and has(fn, "self:builtin"))
end

T["lua: comentário e string longos atravessam linhas"] = function()
    local lua = Syntax.get("lua")
    local l1, s1 = kinds(lua, "x = 1 --[==[ abre")
    A.truthy(has(l1, "--[==[ abre:comment"))
    A.eq(s1, "c:2")
    local l2, s2 = kinds(lua, "ainda ]] dentro", s1)
    A.eq(s2, "c:2")
    A.eq(l2[1], "ainda ]] dentro:comment")
    local l3, s3 = kinds(lua, "fecha ]==] y = 2", s2)
    A.eq(s3, nil)
    A.truthy(has(l3, "2:number"))
    local _, s4 = kinds(lua, "s = [[texto")
    A.eq(s4, "s:0")
end

T["javascript: palavras, template multilinha, regex e comentário de bloco"] = function()
    local js = Syntax.get("js")
    local list = kinds(js, "const a = /ab+c/gi.test(`x`); // ok")
    A.truthy(has(list, "const:keyword"))
    A.truthy(has(list, "/ab+c/gi:string"), "regex")
    A.truthy(has(list, "test:function"))
    A.truthy(has(list, "// ok:comment"))
    local div = kinds(js, "y = a / b / c")
    A.falsy(has(div, "/ b /:string"), "divisão não é regex")
    local _, st = kinds(js, "let t = `abre")
    A.eq(st, "t")
    local l2, st2 = kinds(js, "fecha` + 1", st)
    A.eq(st2, nil)
    A.truthy(has(l2, "1:number"))
    local _, st3 = kinds(js, "/* abre")
    A.eq(st3, "c")
    A.eq(select(2, kinds(js, "fecha */", st3)), nil)
end

T["json: chaves são property, valores string/number/constant"] = function()
    local list = kinds(Syntax.get("json"), [[  "nome": "x", "n": -1.5e3, "ok": true, "v": null]])
    A.truthy(has(list, [["nome":property]]))
    A.truthy(has(list, [["x":string]]))
    A.truthy(has(list, "-1.5e3:number"))
    A.truthy(has(list, "true:constant") and has(list, "null:constant"))
end

T["xml: tags, atributos, entidades, comentário e CDATA multilinha"] = function()
    local xml = Syntax.get("xml")
    local list, st = kinds(xml, [[<a href="x" id='y'>t &amp; u</a>]])
    A.eq(st, nil)
    A.truthy(has(list, "a:tag") and has(list, "href:attr"))
    A.truthy(has(list, "&amp;:escape"))
    local _, s1 = kinds(xml, "<!-- abre")
    A.eq(s1, "comment")
    local _, s2 = kinds(xml, "fecha --> <b", s1)
    A.eq(s2, "tag")
    local _, s3 = kinds(xml, '<b attr="aberto')
    A.eq(s3, "attrD")
    local _, s4 = kinds(xml, "<![CDATA[ x")
    A.eq(s4, "cdata")
    local _, s5 = kinds(xml, "<?xml version='1.0'?>")
    A.eq(s5, nil)
end

T["bbcode: tags, atributos, cores e colchetes comuns"] = function()
    local bb = Syntax.get("bbcode")
    local list = kinds(bb, '[b]oi[/b] [color=#ff0000]x[/color] [url="a b"]l[/url] [1] [img w=3]')
    A.truthy(has(list, "b:tag"))
    A.truthy(has(list, "#ff0000:number"))
    A.truthy(has(list, "color:tag"))
    A.truthy(has(list, '"a b":string'))
    A.truthy(has(list, "w:attr"))
    for _, item in ipairs(list) do A.falsy(item == "1:tag", "[1] é texto") end
end

T["CodeEditor: fonte monoespaçada, números de linha e cor por token"] = function()
    local ctx, ed, g = setup({ language = "lua", text = "local a = 1\nlocal b = 2" })
    ctx:draw()
    local font = ed:getFont()
    A.eq(font:getWidth("i"), font:getWidth("W"), "monoespaçada")
    local printed = {}
    for _, c in ipairs(g.calls) do
        if c[1] == "print" and not printed[c[2]] then printed[c[2]] = c end
    end
    A.truthy(printed["1"] and printed["2"], "números de linha")
    A.truthy(printed["local"], "palavra-chave impressa à parte")
    local kw = printed["local"].color
    local num = printed["1"].color
    A.truthy(kw[1] ~= num[1] or kw[2] ~= num[2] or kw[3] ~= num[3], "keyword difere do número de linha")
    -- the "a" without a token uses the text's default color, different from the keyword
    local plain
    for _, c in ipairs(g.calls) do
        if c[1] == "print" and c[2] == " a " then plain = c.color end
    end
    A.truthy(plain and (kw[1] ~= plain[1] or kw[2] ~= plain[2] or kw[3] ~= plain[3]), "texto comum com cor padrão")
end

T["CodeEditor: sem linguagem imprime a linha inteira; sem números não há calha"] = function()
    local ctx, ed, g = setup({ text = "local a = 1", showLineNumbers = false })
    ctx:draw()
    local whole = false
    for _, c in ipairs(g.calls) do
        if c[1] == "print" and c[2] == "local a = 1" then whole = true end
    end
    A.truthy(whole)
    A.eq(ed:_leftInset(), 0)
    A.eq(ed:getLanguage(), nil)
end

T["CodeEditor: setLanguage troca o realce"] = function()
    local ctx, ed = setup({ text = "-- oi" })
    ctx:draw()
    A.eq(ed:_tokens(1), nil)
    ed:setLanguage("lua")
    A.eq(ed:getLanguage(), "lua")
    A.eq(ed:_tokens(1)[3], "comment")
    ed:setLanguage("text")
    A.eq(ed:_tokens(1), nil)
end

T["CodeEditor: edição acima reprocessa o estado das linhas seguintes"] = function()
    local ctx, ed = setup({ language = "lua", text = "a = 1\nb = 2\nc = 3" })
    ctx:draw()
    local function last(i) local t = ed:_tokens(i); return t[#t] end
    A.eq(last(3), "number")
    ed:setText("--[[\nb = 2\nc = 3")
    ctx:draw()
    A.eq(last(3), "comment", "linha 3 virou comentário")
    ed:setText("--[[ x ]]\nb = 2\nc = 3")
    ctx:draw()
    A.eq(last(3), "number", "comentário fechado na linha 1")
end

T["CodeEditor: Tab insere espaços até a próxima coluna múltipla"] = function()
    withKeys({}, function()
        local ctx, ed = setup({ tabSize = 4 })
        ctx:textinput("ab")
        key(ctx, "tab")
        A.eq(ed:getText(), "ab  ")
        key(ctx, "tab")
        A.eq(ed:getText(), "ab      ")
        A.eq(ctx.focus.focused, ed, "Tab não tira o foco")
    end)
end

T["CodeEditor: Tab e Shift+Tab em várias linhas"] = function()
    local ctx, ed = setup({ tabSize = 2, text = "a\nb\n\nc" })
    ed:selectAll()
    withKeys({}, function() key(ctx, "tab") end)
    A.eq(ed:getText(), "  a\n  b\n\n  c")
    withKeys({ lshift = true }, function() key(ctx, "tab") end)
    A.eq(ed:getText(), "a\nb\n\nc")
    withKeys({ lshift = true }, function() key(ctx, "tab") end)
    A.eq(ed:getText(), "a\nb\n\nc", "sem recuo não muda")
end

T["CodeEditor: Enter repete o recuo e entra um nível após abrir bloco"] = function()
    withKeys({}, function()
        local ctx, ed = setup({ language = "lua", tabSize = 4 })
        ed:setText("  x = 1")
        key(ctx, "return")
        A.eq(ed:getText(), "  x = 1\n  ")
        ed:setText("if a then")
        key(ctx, "return")
        A.eq(ed:getText(), "if a then\n    ")
        ed:setText("local t = {")
        key(ctx, "return")
        A.eq(ed:getText(), "local t = {\n    ")
    end)
end

T["CodeEditor: Ctrl+/ comenta e descomenta"] = function()
    local ctx, ed = setup({ language = "lua", text = "  a = 1\n\n  b = 2" })
    ed:selectAll()
    withKeys({ lctrl = true }, function() key(ctx, "/") end)
    A.eq(ed:getText(), "  -- a = 1\n\n  -- b = 2")
    withKeys({ lctrl = true }, function() key(ctx, "/") end)
    A.eq(ed:getText(), "  a = 1\n\n  b = 2")
    local _, plain = setup({ text = "x" })
    A.falsy(plain:toggleComment(), "sem linguagem não comenta")
end

T["CodeEditor: somente leitura não edita"] = function()
    local ctx, ed = setup({ language = "lua", text = "x", readOnly = true })
    withKeys({}, function() key(ctx, "tab") end)
    A.eq(ed:getText(), "x")
end

T["CodeEditor: clique posiciona o cursor descontando a calha"] = function()
    local ctx, ed = setup({ language = "lua", text = "abcdef" })
    local x = 10 + ed:_padding() + ed:_leftInset() + 1
    ctx:mousepressed(x, 20, 1, false, 1)
    ctx:mousereleased(x, 20, 1, false, 1)
    A.eq(ed.field:getCursor(), 0)
end

T["CodeEditor: linhas muito longas não são lexadas"] = function()
    local ctx, ed = setup({ language = "js", text = ("a"):rep(1500) .. "\nlet x" })
    ctx:draw()
    A.eq(#ed:_tokens(1), 0)
    A.eq(ed:_tokens(2)[3], "keyword")
end

T["TextArea/CodeEditor: a roda rola o campo e não o container pai (até o limite)"] = function()
    for _, Class in ipairs({ GUI.TextArea, GUI.CodeEditor }) do
        local g = fakeGfx()
        local ctx = GUI.new({ width = 500, height = 400, renderer = Renderer.new({ graphics = g }) })
        local outer = ctx:add(GUI.Container.new({ x = 0, y = 0, w = 300, h = 150, overflowY = "auto" }))
        outer:flex({ direction = "column" })
        local lines = {}
        for i = 1, 60 do lines[i] = "linha " .. i end
        local ed = outer:add(Class.new({ text = table.concat(lines, "\n"), layoutProps = { height = 100 } }))
        outer:add(GUI.Container.new({ h = 200 })) -- gives the parent something to scroll
        ctx:update(0)
        ctx:draw()
        ctx:mousemoved(20, 20, 0, 0)
        ctx:wheelmoved(0, -1)
        A.truthy(ed.field:getScrollY() > 0, "o campo rolou")
        A.eq(outer.scrollY, 0, "o pai não rolou junto")
        ed.field:setScrollY(0)
        ctx:wheelmoved(0, 1) -- at the top of the field, the wheel goes up to the parent (here also at the limit)
        A.eq(ed.field:getScrollY(), 0)
    end
end

T["CodeEditor: menu de contexto inclui Toggle Comment quando a linguagem tem comentário"] = function()
    local ctx, ed = setup({ language = "lua", text = "x = 1" })
    ctx:mousepressed(60, 20, 2, false, 1)
    ctx:mousereleased(60, 20, 2, false, 1)
    local menu = ctx.root.children[#ctx.root.children]
    A.truthy(menu and menu.isOpen)
    local item, idx
    for i, it in ipairs(menu.items) do
        if it.text == "Toggle Comment" then item, idx = it, i end
    end
    A.truthy(item and item.enabled ~= false)
    menu:_choose(menu, idx)
    do A.eq(ed:getText(), "-- x = 1")
    end
end

return T
