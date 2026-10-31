-- Ícones: atlas de sprites de tamanho fixo, resolvidos por nome.
--   Icons.has("accept_button")      -- existe?
--   Icons.size("accept_button")     -- lado do ícone no atlas (16)
--   r:icon("accept_button", x, y [, size [, color]])   -- desenha (Renderer)
-- Referência: "nome" procura nos conjuntos em `Icons.order`; "conjunto:nome" escolhe o conjunto.
-- Conjuntos embutidos: "fatcow" (Farm-Fresh, CC BY 3.0 — veja CREDITS.md) e "food".
-- `Icons.register(nome, { index = tabela | "módulo", image = "caminho.png" })` adiciona outros;
-- o índice tem o formato de assets/icons/*.lua (`size`, `icons = { nome = { x, y } }`).
-- Textura e quads ficam em cache por Renderer (`Renderer.iconCache`); o índice é carregado sob demanda.
local base = (...):gsub("%.render%.icons$", "")
local dir = base:gsub("%.", "/") .. "/assets/icons/"

---@class GUI.IconSet
---@field name string
---@field image string                 # caminho do PNG (love.filesystem)
---@field size integer                 # lado de cada ícone no atlas
---@field width integer
---@field height integer
---@field icons table<string, integer[]>

---@class GUI.Icons
---@field order string[]               # ordem de busca para nomes sem conjunto
local Icons = { order = { "fatcow", "food" } }

---@type table<string, { index: table|string, image: string }>
local registry = {
    fatcow = { index = base .. ".assets.icons.fatcow", image = dir .. "fatcow.png" },
    food = { index = base .. ".assets.icons.food", image = dir .. "food.png" },
}
---@type table<string, GUI.IconSet>
local loaded = {}

---@param name string
---@param def { index: table|string, image: string }
function Icons.register(name, def)
    assert(type(name) == "string" and name ~= "", "Icons.register: nome inválido")
    assert(def and def.index and def.image, "Icons.register: precisa de index e image")
    registry[name] = def
    loaded[name] = nil
    local known = false
    for _, n in ipairs(Icons.order) do if n == name then known = true end end
    if not known then Icons.order[#Icons.order + 1] = name end
end

---@param name string
---@return GUI.IconSet|nil
function Icons.getSet(name)
    local set = loaded[name]
    if set then return set end
    local def = registry[name]
    if not def then return nil end
    local idx = def.index
    if type(idx) == "string" then idx = require(idx) end
    set = { name = name, image = def.image, size = idx.size, width = idx.width, height = idx.height,
        icons = idx.icons }
    loaded[name] = set
    return set
end

--- Resolve uma referência. Devolve o conjunto, a posição `{ x, y }` e o nome canônico (`conjunto:nome`).
---@param ref any
---@return GUI.IconSet|nil set
---@return integer[]|nil pos
---@return string|nil key
function Icons.resolve(ref)
    if type(ref) ~= "string" or ref == "" then return nil end
    local setName, name = ref:match("^([^:]+):(.+)$")
    if setName then
        local set = Icons.getSet(setName)
        local pos = set and set.icons[name]
        if pos then return set, pos, setName .. ":" .. name end
        return nil
    end
    for _, n in ipairs(Icons.order) do
        local set = Icons.getSet(n)
        local pos = set and set.icons[ref]
        if pos then return set, pos, n .. ":" .. ref end
    end
    return nil
end

---@param ref any
---@return boolean
function Icons.has(ref)
    return Icons.resolve(ref) ~= nil
end

--- Lado do ícone no atlas (0 se não existir).
---@param ref any
---@return integer
function Icons.size(ref)
    local set = Icons.resolve(ref)
    return set and set.size or 0
end

--- Textura e quad de um ícone para o `gfx` dado (cache em `cache`, tabela do Renderer).
---@param cache table
---@param gfx table
---@param ref any
---@return love.Image|nil image
---@return love.Quad|nil quad
---@return integer|nil size
function Icons.drawable(cache, gfx, ref)
    local set, pos, key = Icons.resolve(ref)
    if not set then return nil end
    ---@cast pos -nil
    ---@cast key -nil
    local img = cache[set.name]
    if not img then
        img = gfx.newImage(set.image)
        if img.setFilter then img:setFilter("nearest", "nearest") end
        cache[set.name] = img
    end
    local quad = cache[key]
    if not quad then
        quad = gfx.newQuad(pos[1], pos[2], set.size, set.size, set.width, set.height)
        cache[key] = quad
    end
    return img, quad, set.size
end

return Icons
