---@diagnostic disable
-- FileDialog.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")
local FD = GUI.FileDialog

local T = {}

local function memfs(files)
    local fs = { files = files }
    function fs.getInfo(path)
        if fs.files[path] then return { type = "file" } end
        for k in pairs(fs.files) do if k:sub(1, #path + 1) == path .. "/" then return { type = "directory" } end end
    end
    function fs.getDirectoryItems(dir)
        local out, seen = {}, {}
        for k in pairs(fs.files) do
            local n = dir == "" and k:match("^([^/]+)") or k:match("^" .. dir .. "/([^/]+)")
            if n and not seen[n] then seen[n] = true; out[#out + 1] = n end
        end
        return out
    end
    return fs
end

T["filedialog: caminhos e filtros"] = function()
    A.eq(FD.join("", "a"), "a"); A.eq(FD.join("x/y", "a"), "x/y/a")
    A.eq(FD.parent("x/y/a"), "x/y"); A.eq(FD.parent("a"), ""); A.eq(FD.parent(""), "")
    A.eq(FD.normalize("/a/./b/../c/"), "a/c"); A.eq(FD.normalize("../.."), "")
    A.truthy(FD.matches("Foto.PNG", { "*.png", "*.jpg" }))
    A.truthy(not FD.matches("foto.gif", { "*.png" }))
    A.truthy(FD.matches("qualquer", { "*" }))
    A.truthy(FD.matches("a.b", nil))
    A.truthy(not FD.matches("axb", { "a.b" })) -- ponto é literal
    local fs = FD.loveFs("raiz", memfs({ ["raiz/z.txt"] = "", ["raiz/B.md"] = "", ["raiz/sub/a.txt"] = "",
        ["raiz/.oculto"] = "", ["raiz/img.png"] = "" }))
    local names = {}
    for i, e in ipairs(FD.entries(fs, "", { "*.txt", "*.md" })) do names[i] = e.name end
    A.eq(table.concat(names, ","), "sub,B.md,z.txt")
    A.eq(#FD.entries(fs, "", nil, true), 5)
    A.eq(#FD.entries(fs, "", nil, false, true), 1) -- só pastas
    A.eq(fs.exists("sub"), "directory"); A.eq(fs.exists("z.txt"), "file"); A.eq(fs.exists("nada"), nil)
end

-- Localiza a lista, os campos de texto e os botões do diálogo.
local function parts(win)
    local function find(cls)
        local out = {}
        local function walk(e)
            for _, c in ipairs(e.children) do
                if getmetatable(c) == cls then out[#out + 1] = c end
                walk(c)
            end
        end
        walk(win)
        return out
    end
    local buttons = find(GUI.Button)
    local function btn(text) for _, b in ipairs(buttons) do if b.text == text then return b end end end
    return { list = find(GUI.List)[1], inputs = find(GUI.TextInput), btn = btn }
end

T["filedialog: navega, seleciona arquivo e confirma"] = function()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local fs = FD.loveFs("", memfs({ ["a/b.txt"] = "", ["a/c.md"] = "", ["z.txt"] = "" }))
    local picked
    local win = FD.show(ctx, { mode = "open", fs = fs, onSelect = function(p) picked = p end })
    ctx:update(0)
    local p = parts(win)
    A.eq(#p.list.items, 2)                  -- a/ e z.txt
    A.eq(p.list.items[1].text, "a/")
    p.list:emit("activate", { index = 1 })  -- entra em a/
    A.eq(p.inputs[1]:getText(), "/a")
    A.eq(#p.list.items, 2)
    p.list:select(1)                        -- b.txt preenche o nome
    A.eq(p.inputs[2]:getText(), "b.txt")
    p.btn("Abrir"):emit("action")
    A.eq(picked, "a/b.txt")
    A.truthy(win._destroyed)
end

T["filedialog: cancelar e arquivo inexistente"] = function()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local fs = FD.loveFs("", memfs({ ["z.txt"] = "" }))
    local cancelled, picked = 0, nil
    local win = FD.show(ctx, { fs = fs, onCancel = function() cancelled = cancelled + 1 end,
        onSelect = function(p) picked = p end })
    ctx:update(0)
    local p = parts(win)
    p.inputs[2]:setText("nada.txt", true)
    p.btn("Abrir"):emit("action")
    A.eq(picked, nil)
    A.truthy(not win._destroyed)
    win:close()
    A.eq(cancelled, 1)
    A.eq(picked, nil)
end

T["filedialog: salvar acrescenta extensão e confirma sobrescrita"] = function()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local fs = FD.loveFs("", memfs({ ["nota.txt"] = "" }))
    local picked
    local win = FD.show(ctx, { mode = "save", fs = fs, onSelect = function(p) picked = p end,
        filters = { { name = "Texto", patterns = { "*.txt" } } } })
    ctx:update(0)
    local p = parts(win)
    p.inputs[2]:setText("novo", true)
    p.btn("Salvar"):emit("action")
    A.eq(picked, "novo.txt")

    picked = nil
    local win2 = FD.show(ctx, { mode = "save", fs = fs, onSelect = function(pp) picked = pp end })
    ctx:update(0)
    local q = parts(win2)
    q.inputs[2]:setText("nota.txt", true)
    q.btn("Salvar"):emit("action")
    A.eq(picked, nil) -- pediu confirmação
    local confirm
    for _, w in ipairs(ctx:getWindowManager().children) do
        if w ~= win2 and w.title == "Substituir arquivo" then confirm = w end
    end
    A.truthy(confirm)
    parts(confirm).btn("Substituir"):emit("action")
    A.eq(picked, "nota.txt")
end

T["filedialog: modo pasta"] = function()
    local ctx = H.newCtx({ width = 800, height = 600 })
    local fs = FD.loveFs("", memfs({ ["a/b.txt"] = "", ["z.txt"] = "" }))
    local picked
    local win = FD.show(ctx, { mode = "directory", fs = fs, onSelect = function(p) picked = p end })
    ctx:update(0)
    local p = parts(win)
    A.eq(#p.list.items, 1) -- só a/
    p.btn("Escolher"):emit("action")
    A.eq(picked, "") -- nada selecionado: pasta atual
end

return T
