-- Editor de texto: barra de menus, TextArea, localizar/substituir, abrir/salvar (love.filesystem),
-- zoom, quebra de linha, tema e barra de status (linha, coluna, palavras).
-- Uso: local app = require("love-gui.examples.apps.text_editor").build(gui); app:resize(w, h)
-- Como janela: build(gui, { window = { x = 80, y = 60 } }) cria uma `GUI.Window` (atalhos valem só
-- com o foco dentro dela; fechar com alterações pergunta antes) e devolve a janela.
-- Atalhos: Ctrl+N/O/S, Ctrl+Shift+S, Ctrl+F (localizar), Ctrl+H (substituir), F3 / Shift+F3,
-- Ctrl+= / Ctrl+- / Ctrl+0 (zoom), Esc fecha a barra de busca.
local GUI = require("love-gui")
local utf8 = require("utf8")

local Editor = {}

local DIR = "documentos"
local WELCOME = "bem-vindo.txt"
local WELCOME_TEXT = [[Bem-vindo ao editor do love-gui!

Este editor é feito só com widgets da biblioteca: Menu, TextArea, TextInput,
Checkbox, Button, List e janelas modais.

Experimente:
  • Ctrl+F para localizar e Ctrl+H para substituir
  • Ctrl+S para salvar (os arquivos ficam na pasta de dados do LÖVE)
  • Exibir > Quebra de linha, e Ctrl+= / Ctrl+- para o zoom
  • Cortar/copiar/colar e Ctrl+Z / Ctrl+Y funcionam no campo
]]

local AUTO = { width = "auto", height = "auto" }
local GROW = { grow = 1, height = "auto" }

---------------------------------------------------------------------------
-- Funções de texto (puras, testáveis)
---------------------------------------------------------------------------

-- Posição (caracteres, 0 = antes do 1º) de um índice em bytes.
local function charPos(text, bytePos)
    return utf8.len(text, 1, bytePos - 1) or (bytePos - 1)
end

---Acha `needle` em `text` a partir da posição em caracteres `from` (0 = início), com volta ao
---início/fim. Retorna início e fim (em caracteres, para setSelection) ou nil.
---@param text string
---@param needle string
---@param from integer
---@param backward? boolean
---@param matchCase? boolean
---@return integer|nil from
---@return integer|nil to
function Editor.find(text, needle, from, backward, matchCase)
    if needle == "" then return nil end
    if not matchCase then text, needle = text:lower(), needle:lower() end -- só ASCII: preserva bytes
    local nlen = utf8.len(needle) or #needle
    local function hit(s) return charPos(text, s), charPos(text, s) + nlen end
    if not backward then
        local startByte = utf8.offset(text, from + 1) or (#text + 1)
        local s = text:find(needle, startByte, true) or text:find(needle, 1, true)
        if s then return hit(s) end
    else
        -- último achado que termina antes de `from`
        local limit = utf8.offset(text, from + 1) or (#text + 1)
        local last, lastAny, init = nil, nil, 1
        while true do
            local s = text:find(needle, init, true)
            if not s then break end
            lastAny = s
            if s + #needle <= limit then last = s end
            init = s + 1
        end
        local s = last or lastAny
        if s then return hit(s) end
    end
    return nil
end

---Troca todas as ocorrências (sem distinguir caixa se `matchCase` for falso). Retorna texto e contagem.
---@param text string
---@param needle string
---@param repl string
---@param matchCase? boolean
---@return string text
---@return integer count
function Editor.replaceAll(text, needle, repl, matchCase)
    if needle == "" then return text, 0 end
    local hay = matchCase and text or text:lower()
    local nd = matchCase and needle or needle:lower()
    local out, init, count = {}, 1, 0
    while true do
        local s = hay:find(nd, init, true)
        if not s then break end
        out[#out + 1] = text:sub(init, s - 1)
        out[#out + 1] = repl
        init = s + #nd
        count = count + 1
    end
    out[#out + 1] = text:sub(init)
    return table.concat(out), count
end

---Linha, coluna (base 1) de uma posição em caracteres, e quantidade de linhas.
---@param text string
---@param pos integer
---@return integer line
---@return integer col
---@return integer lines
function Editor.lineCol(text, pos)
    local byte = (utf8.offset(text, pos + 1) or (#text + 1)) - 1
    local line, lineStart = 1, 1
    for s in text:sub(1, byte):gmatch("()\n") do line, lineStart = line + 1, s + 1 end
    local col = (utf8.len(text, lineStart, byte) or (byte - lineStart + 1)) + 1
    local _, nl = text:gsub("\n", "")
    return line, col, nl + 1
end

---@param text string
---@return integer
function Editor.countWords(text)
    local n = 0
    for _ in text:gmatch("%S+") do n = n + 1 end
    return n
end

---------------------------------------------------------------------------
-- Aplicativo
---------------------------------------------------------------------------

---@param gui GUI.Context
---@param opts? { fs?: table, window?: table|boolean }  # `fs` substitui love.filesystem (testes); `window`: props da janela
function Editor.build(gui, opts)
    local fs = (opts and opts.fs) or love.filesystem
    fs.createDirectory(DIR)
    if #fs.getDirectoryItems(DIR) == 0 then fs.write(DIR .. "/" .. WELCOME, WELCOME_TEXT) end

    local win
    local app = GUI.Container.new({ transparent = true, w = gui.root.w, h = gui.root.h })
    app:setLayout("flex", { direction = "column" })
    if opts and opts.window then
        local props = type(opts.window) == "table" and opts.window or {}
        win = gui:createWindow({ title = props.title or "Editor de texto", x = props.x or 80, y = props.y or 60,
            w = props.w or 680, h = props.h or 460, minW = 360, minH = 240 })
        win.content:setLayout("flex", { direction = "column" })
        app.layoutProps = { grow = 1 }
        win:add(app)
    else
        gui:add(app)
    end

    local doc = { name = nil, dirty = false } -- name: nil = sem título
    local fontSize = 14
    local ta, status, info, findBar -- definidos abaixo
    local matchCase = false

    local function say(text, kind) GUI.Toast.show(gui, text, { kind = kind or "info", duration = 2 }) end

    local function refreshTitle()
        local label = (doc.name or "sem título") .. (doc.dirty and " •" or "")
        if win then win:setTitle(label .. " — Editor")
        elseif love.window and love.window.setTitle then love.window.setTitle(label .. " — Editor") end
        if status then status:setText(label) end
    end

    local function setDirty(on)
        if doc.dirty == on then return end
        doc.dirty = on
        refreshTitle()
    end

    ---------------------------------------------------------------- arquivos
    local function path(name) return DIR .. "/" .. name end

    local function load(name)
        local data, err = fs.read(path(name))
        if not data then say("Não foi possível abrir: " .. tostring(err), "error") return end
        data = data:gsub("\r\n", "\n")
        ta:setText(data, true)
        ta.field:setSelection(0, 0)
        ta.field:clearHistory()
        doc.name, doc.dirty = name, false
        refreshTitle()
        ta:focus()
    end

    local function save(name)
        local ok, err = fs.write(path(name), ta:getText())
        if not ok then say("Falha ao salvar: " .. tostring(err), "error") return false end
        doc.name = name
        setDirty(false)
        refreshTitle()
        say("Salvo: " .. name, "success")
        return true
    end

    -- Janela modal com um corpo em coluna; devolve a janela e o conteúdo.
    local function dialog(title, w, h)
        local win = gui:createWindow({ title = title, w = w, h = h, modal = true, resizable = false,
            minimizable = false, maximizable = false,
            x = math.floor((gui.root.w - w) / 2), y = math.floor((gui.root.h - h) / 3) })
        win.content:setLayout("flex", { direction = "column", gap = 8, padding = 10 })
        win:on("outsideclick", function() win:close() end)
        return win
    end

    local function buttonRow(win, buttons)
        local row = win:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
        row:setLayout("flex", { direction = "row", gap = 6, justify = "end" })
        for _, b in ipairs(buttons) do
            local btn = row:add(GUI.Button.new({ text = b.text, layoutProps = { width = 90, height = "auto" } }))
            btn:on("action", b.action)
        end
        return row
    end

    local FILTERS = {
        { name = "Texto (*.txt, *.md)", patterns = { "*.txt", "*.md" } },
        { name = "Todos os arquivos", patterns = { "*" } },
    }
    local dialogFs = GUI.FileDialog.loveFs(DIR, fs)

    local function saveAs(after)
        GUI.FileDialog.show(gui, { mode = "save", fs = dialogFs, filters = FILTERS,
            dir = doc.name and GUI.FileDialog.parent(doc.name) or "", name = doc.name and doc.name:match("[^/]+$") or "",
            onSelect = function(path) if save(path) and after then after() end end })
    end

    local function saveCurrent(after)
        if doc.name then
            if save(doc.name) and after then after() end
        else
            saveAs(after)
        end
    end

    -- Executa `go` depois de resolver alterações não salvas.
    local function guard(go)
        if not doc.dirty then go() return end
        local win = dialog("Alterações não salvas", 340, 130)
        win:add(GUI.Label.new({ text = "Salvar as alterações de " .. (doc.name or "sem título") .. "?",
            wrap = true, layoutProps = { grow = 1 } }))
        buttonRow(win, {
            { text = "Cancelar", action = function() win:close() end },
            { text = "Descartar", action = function() win:close() go() end },
            { text = "Salvar", action = function() win:close() saveCurrent(go) end },
        })
    end

    local function newDoc()
        guard(function()
            ta:setText("", true)
            ta.field:clearHistory()
            doc.name, doc.dirty = nil, false
            refreshTitle()
            ta:focus()
        end)
    end

    local function openDoc()
        guard(function()
            GUI.FileDialog.show(gui, { mode = "open", fs = dialogFs, filters = FILTERS,
                dir = doc.name and GUI.FileDialog.parent(doc.name) or "",
                onSelect = load })
        end)
    end

    ---------------------------------------------------------------- localizar
    local findInput, replInput, matchBox

    local function cursorPos()
        local a, b = ta.field:getSelection()
        return a, b
    end

    local function findNext(backward)
        local needle = findInput:getText()
        if needle == "" then findInput:focus() return false end
        local a, b = cursorPos()
        local s, e = Editor.find(ta:getText(), needle, backward and a or b, backward, matchCase)
        if not s then info:setText("Não encontrado") return false end
        ta.field:setSelection(s, e, "left")
        info:setText("")
        ta:focus()
        return true
    end

    local function replaceOne()
        local a, b = cursorPos()
        local needle = findInput:getText()
        if a ~= b then
            local sel = ta:getSelectedText()
            if (matchCase and sel or sel:lower()) == (matchCase and needle or needle:lower()) then
                ta:insert(replInput:getText())
            end
        end
        findNext()
    end

    local function replaceAll()
        local text, n = Editor.replaceAll(ta:getText(), findInput:getText(), replInput:getText(), matchCase)
        if n > 0 then
            ta:setText(text)
            info:setText(n .. " substituição(ões)")
        else
            info:setText("Não encontrado")
        end
    end

    local function showFind(replace)
        findBar.visible = true
        replInput.visible, findBar.replaceRow.visible = replace, replace
        findBar.replaceRow.layoutProps = { height = replace and "auto" or 0 }
        local sel = ta:getSelectedText()
        if sel ~= "" and not sel:find("\n") then findInput:setText(sel, true) end
        app:invalidateLayout()
        findInput:focus()
        findInput.field:selectAll()
    end

    local function hideFind()
        if not findBar.visible then return end
        findBar.visible = false
        app:invalidateLayout()
        ta:focus()
    end

    ---------------------------------------------------------------- zoom
    local function setZoom(size)
        fontSize = math.max(8, math.min(40, size))
        ta.style = ta.style or {}
        ta.style.fontSize = fontSize
        ta:invalidateLayout()
        say("Zoom: " .. fontSize .. " px")
    end

    ---------------------------------------------------------------- interface
    -- Barra de menus
    local THEMES = { "dark", "light", "classic", "win98", "win98css", "flat", "cs2d" }

    -- Atalhos: numa janela, só valem com o foco dentro dela.
    local function bind(combo, fn, o)
        o = o or {}
        o.scope = win
        gui.keyboard:bind(combo, fn, o)
    end

    local menus = {}
    local function menu(text, mnemonic, items) menus[#menus + 1] = { text = text, mnemonic = mnemonic, items = items } end

    menu("Arquivo", "a", function()
        return {
            { text = "Novo", shortcut = "Ctrl+N", action = newDoc },
            { text = "Abrir...", shortcut = "Ctrl+O", action = openDoc },
            { separator = true },
            { text = "Salvar", shortcut = "Ctrl+S", action = function() saveCurrent() end },
            { text = "Salvar como...", shortcut = "Ctrl+Shift+S", action = function() saveAs() end },
            { separator = true },
            { text = "Sair", action = function() guard(function() if win then win:close() else love.event.quit() end end) end },
        }
    end)
    menu("Editar", "e", function()
        return {
            { text = "Selecionar tudo", shortcut = "Ctrl+A", action = function() ta:focus() ta:selectAll() end },
            { separator = true },
            { text = "Localizar...", shortcut = "Ctrl+F", action = function() showFind(false) end },
            { text = "Substituir...", shortcut = "Ctrl+H", action = function() showFind(true) end },
            { text = "Localizar próximo", shortcut = "F3", action = function() findNext() end },
            { text = "Localizar anterior", shortcut = "Shift+F3", action = function() findNext(true) end },
        }
    end)
    menu("Exibir", "x", function()
        local items = {
            { text = "Quebra de linha", checked = ta.field:getType() == "multiwrap", action = function()
                ta.field:setType(ta.field:getType() == "multiwrap" and "multinowrap" or "multiwrap")
                ta:invalidateLayout()
            end },
            { text = "Aumentar zoom", shortcut = "Ctrl+=", action = function() setZoom(fontSize + 2) end },
            { text = "Diminuir zoom", shortcut = "Ctrl+-", action = function() setZoom(fontSize - 2) end },
            { text = "Zoom padrão", shortcut = "Ctrl+0", action = function() setZoom(14) end },
            { separator = true },
        }
        local sub = {}
        for _, name in ipairs(THEMES) do
            sub[#sub + 1] = { text = name, checked = gui.theme.name == name, action = function() gui:setTheme(name) end }
        end
        items[#items + 1] = { text = "Tema", items = sub }
        return items
    end)

    local menubar = app:add(GUI.MenuBar.new({ menus = menus, layoutProps = { height = "auto" } }))
    for _, m in ipairs(menus) do
        bind("alt+" .. m.mnemonic, function() menubar:openByMnemonic(m.mnemonic) end)
    end

    -- Barra de busca (oculta até Ctrl+F / Ctrl+H)
    findBar = app:add(GUI.Container.new({ visible = false, layoutProps = { height = "auto" } }))
    findBar:setLayout("flex", { direction = "column", gap = 4, padding = 6 })
    local row1 = findBar:add(GUI.Container.new({ transparent = true, layoutProps = { height = 26 } }))
    row1:setLayout("flex", { direction = "row", gap = 6, align = "center" })
    row1:add(GUI.Label.new({ text = "Localizar", layoutProps = { width = 70, height = "auto" } }))
    findInput = row1:add(GUI.TextInput.new({ placeholder = "texto", layoutProps = { grow = 1 } }))
    local prev = row1:add(GUI.Button.new({ text = "Anterior", layoutProps = { width = 80 } }))
    local nextB = row1:add(GUI.Button.new({ text = "Próximo", layoutProps = { width = 80 } }))
    matchBox = row1:add(GUI.Checkbox.new({ text = "Aa", layoutProps = { width = 50, height = "auto" } }))
    info = row1:add(GUI.Label.new({ text = "", layoutProps = { width = 150, height = "auto" }, style = { fg = "@textDisabled" } }))
    local closeB = row1:add(GUI.Button.new({ text = "×", layoutProps = { width = 26 } }))

    local row2 = findBar:add(GUI.Container.new({ transparent = true, visible = false, layoutProps = { height = 26 } }))
    row2:setLayout("flex", { direction = "row", gap = 6, align = "center" })
    findBar.replaceRow = row2
    row2:add(GUI.Label.new({ text = "Substituir", layoutProps = { width = 70, height = "auto" } }))
    replInput = row2:add(GUI.TextInput.new({ placeholder = "por", layoutProps = { grow = 1 } }))
    local rep1 = row2:add(GUI.Button.new({ text = "Substituir", layoutProps = { width = 80 } }))
    local repAll = row2:add(GUI.Button.new({ text = "Todos", layoutProps = { width = 80 } }))

    prev:on("action", function() findNext(true) end)
    nextB:on("action", function() findNext() end)
    matchBox:on("change", function(ev) matchCase = ev.value end)
    closeB:on("action", hideFind)
    findInput:on("submit", function() findNext() end)
    findInput:on("change", function() info:setText("") end)
    rep1:on("action", replaceOne)
    repAll:on("action", replaceAll)

    -- Área de edição
    ta = app:add(GUI.TextArea.new({ placeholder = "Comece a digitar...", layoutProps = { grow = 1 },
        style = { fontSize = fontSize } }))
    ta:on("change", function() setDirty(true) end)

    -- Barra de status
    local bar = app:add(GUI.Container.new({ layoutProps = { height = 24 } }))
    bar:setLayout("flex", { direction = "row", gap = 12, padding = { left = 10, top = 3, right = 10, bottom = 3 }, align = "center" })
    status = bar:add(GUI.Label.new({ text = "", layoutProps = GROW }))
    local pos = bar:add(GUI.Label.new({ text = "", align = "right", layoutProps = { width = 330, height = "auto" },
        style = { fg = "@textDisabled" } }))

    -- Posição do cursor e contagens (só recalcula quando algo mudou).
    local lastText, lastCursor
    function pos:updateSelf()
        local text = ta:getText()
        local _, cursor = ta.field:getSelection()
        local a = ta.field:getSelection()
        if text == lastText and a == lastCursor and cursor == self._lastEnd then return end
        lastText, lastCursor, self._lastEnd = text, a, cursor
        local line, col, lines = Editor.lineCol(text, ta.field.cursorPosition or cursor)
        local sel = cursor - a
        self.text = string.format("Ln %d, Col %d · %d linhas · %d palavras · %d car.%s",
            line, col, lines, Editor.countWords(text), utf8.len(text) or #text,
            sel > 0 and (" · " .. sel .. " sel.") or "")
    end

    -- Atalhos
    bind("ctrl+n", newDoc)
    bind("ctrl+o", openDoc)
    bind("ctrl+s", function() saveCurrent() end)
    bind("ctrl+shift+s", function() saveAs() end)
    bind("ctrl+f", function() showFind(false) end)
    bind("ctrl+h", function() showFind(true) end)
    bind("f3", function() findNext() end, { repeatable = true })
    bind("shift+f3", function() findNext(true) end, { repeatable = true })
    bind("ctrl+=", function() setZoom(fontSize + 2) end, { repeatable = true })
    bind("ctrl+-", function() setZoom(fontSize - 2) end, { repeatable = true })
    bind("ctrl+0", function() setZoom(14) end)
    bind("escape", function() if findBar.visible then hideFind() else return false end end)

    load(WELCOME)
    app.editor = { textarea = ta, doc = doc, findInput = findInput, replaceInput = replInput,
        findBar = findBar, load = load, save = save, saveAs = saveAs, newDoc = newDoc,
        findNext = findNext, replaceAll = replaceAll, openDoc = openDoc, showFind = showFind, setZoom = setZoom }
    if win then
        -- fechar com alterações não salvas: pergunta primeiro
        win:on("close", function(ev)
            if not doc.dirty then return end
            ev:preventDefault()
            guard(function() doc.dirty = false; win:close() end)
        end)
        win.editor = app.editor
        return win
    end
    function app:resize(w, h) self:setSize(w, h) end
    function app:setTheme(name) gui:setTheme(name) end
    return app
end

return Editor
